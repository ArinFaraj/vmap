import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:vector_math/vector_math_64.dart' show Matrix4, Vector3;

import '../camera/globe.dart';
import '../camera/mercator.dart';
import '../camera/view.dart';
import '../gpu/gpu_shim/gpu.dart' as gpu;
import '../terrain/terrain.dart';

/// Something of the app's own drawn with Flutter GPU in the map's render
/// pass, among the style's layers and against the depth of its buildings and
/// raised ground.
///
/// Make one and keep it, in a `State` for example: the map knows a layer by
/// identity, and a new object each build would load again each time. A layer
/// belongs to one map at a time. Where the canvas draws the map the layer is
/// missing, and the map's `onError` is told so.
abstract class VmapCustomLayer {
  /// A layer drawn below the style's layer [before], and drawn again when
  /// [repaint] tells its listeners.
  VmapCustomLayer({this.before, this.repaint});

  /// The id of the style layer this one is drawn under. Null, or an id the
  /// style lacks, puts it over the buildings and under the labels, which is
  /// the place for anything solid: depth sorts it with the buildings.
  ///
  /// Raised ground and the globe wear the style's flat layers as a texture,
  /// so there every custom layer is drawn over them.
  final String? before;

  /// Asks for a frame when it notifies, as `CustomPainter.repaint` does. A
  /// map at rest draws nothing, so a layer that moves needs one: an
  /// `Animation`, or a `ValueNotifier` with the place of a vehicle.
  final Listenable? repaint;

  /// Whether what it draws now needs a multisampled pass for smooth edges.
  /// The whole map is drawn multisampled then, where the device can, so a
  /// layer with nothing in view says no. It may be known only once [prepare]
  /// has run: the frame after is multisampled.
  bool get needsSamples => true;

  /// Whether [prepare] has nothing left to do with [VmapCustomFrame.warmUp].
  /// The map draws on until it has, so a layer can be done before something
  /// of it comes into view.
  bool get isWarm => true;

  /// Makes the layer's pipelines, buffers and textures. The layer is not
  /// drawn until this is done. Called again after [unload] when a browser
  /// took its WebGL context back, and all that was made in it, and a few times
  /// when the layer threw, as a GPU short of memory refuses it what it asks.
  FutureOr<void> load() {}

  /// Draws what [draw] samples, into textures of the layer's own, before the
  /// map's pass begins.
  void prepare(VmapCustomFrame frame) {}

  /// Draws the layer into [pass], the map's own.
  ///
  /// The pass starts with nothing bound, depth tested and written, colours
  /// premultiplied and blended over the map, and both sides of a triangle
  /// drawn. What is changed is put back afterwards. The stencil holds the
  /// map's tiles: a layer may not write it.
  ///
  /// While tiles fade in a frame is drawn twice and mixed, and this is called
  /// for each, so it must not count frames.
  void draw(VmapCustomFrame frame, gpu.RenderPass pass);

  /// Lets go of what [load] made: the layer left the map, or the GPU was
  /// lost.
  void unload() {}
}

/// The frame a [VmapCustomLayer] is drawn in.
class VmapCustomFrame {
  /// The frame as the renderer draws it. For the engine and for tests.
  @internal
  VmapCustomFrame({
    required this._view,
    required this._origin,
    required this._clip,
    required this._emplace,
    required this.pixelRatio,
    required this.sampleCount,
    this._warmUp,
    required this.colorFormat,
    required this.sunDirection,
    required this.sunColor,
    required this.sunIntensity,
    required this.sunLight,
    required this.skyLight,
    required this.groundLight,
    this._terrain,
    this.buildings = true,
    this._hiding = 1,
  });

  final MapView _view;
  final ui.Offset _origin;
  final Float64List _clip;
  final Terrain? _terrain;
  final gpu.BufferView Function(ByteData bytes) _emplace;

  /// What the map's own layers draw with.
  @internal
  MapView get view => _view;
  @internal
  ui.Offset get origin => _origin;
  @internal
  Float64List get clip => _clip;
  @internal
  Terrain? get terrain => _terrain;

  /// Whether the style shows buildings that stand.
  @internal
  final bool buildings;

  /// How opaque a thing is behind them that is [opaque] behind buildings of
  /// their full height.
  @internal
  double behindBuildings(double opaque) =>
      1 - (1 - opaque.clamp(0.0, 1.0)) * _hiding;
  final double _hiding;

  /// The map's size in logical pixels, and how many of the screen's pixels
  /// each is wide.
  ui.Size get size => ui.Size(_view.width, _view.height);
  final double pixelRatio;

  /// The camera's zoom, its bearing and its pitch in degrees.
  double get zoom => _view.zoom;
  double get bearing => _view.bearing;
  double get pitch => _view.pitch;

  /// The samples a pixel of the map's pass has, 1 or 4, and its colour
  /// format. Flutter GPU fits a pipeline to both by itself.
  final int sampleCount;
  final gpu.PixelFormat colorFormat;

  /// Where the style's light comes from, of length one and in the axes of
  /// [matrixAt]; its colour; and how strong it is, from 0 to 1.
  final Vector3 sunDirection;
  final ui.Color sunColor;
  final double sunIntensity;

  /// The light the map's buildings stand in, linear red, green and blue: what
  /// the sun throws on a face square on to it, what comes from the sky on one
  /// that looks up, and what the ground throws back on one that looks down.
  ///
  /// A colour, made linear and multiplied by these, looks as a building of
  /// that colour does, by day and by night.
  final Vector3 sunLight, skyLight, groundLight;

  final void Function(void Function(gpu.RenderPass pass) draw)? _warmUp;

  /// Has [draw] draw where nobody sees it, into a pass that begins as the
  /// map's own does: once for each number of samples a frame can have.
  ///
  /// A GPU compiles a pipeline the first time it is drawn with in a state, and
  /// the frame that does waits for it. Call this from
  /// [VmapCustomLayer.prepare], for a pipeline or two a frame with
  /// [VmapCustomLayer.isWarm] false meanwhile, and draw nothing on the map
  /// until all are made: a map that moves by then does not stutter.
  void warmUp(void Function(gpu.RenderPass pass) draw) => _warmUp?.call(draw);

  /// How high the ground stands at [place] as it is drawn, in metres above
  /// the height the camera looks at. Zero on flat ground.
  double groundAt(LatLng place) {
    final terrain = _terrain;
    if (terrain == null) return 0;
    return terrain.at(
      worldX(place.longitude),
      worldY(place.latitude),
      _view.zoom.floor(),
    );
  }

  /// From metres around [place] to the map's clip space: x to the east, y to
  /// the north and z up from the ground there, or from [height] metres over
  /// it. Null where the globe hides the place.
  ///
  /// Multiply it with a model's own matrix, and hand the product to the
  /// vertex shader.
  Matrix4? matrixAt(LatLng place, {double height = 0}) {
    final view = _view;
    final mx = worldX(place.longitude), my = worldY(place.latitude);
    final globe = view.globe;
    final up = groundAt(place) + height;
    if (globe != null && !_faces(globe, mx, my, _terrain == null ? 0 : up)) {
      return null;
    }
    final flat = _flat(mx, my, up, place.latitude);
    if (globe == null) return flat;
    final round = _round(globe, mx, my, up);
    final amount = globe.transition;
    if (amount >= 0.999) return round;
    final a = flat.storage, b = round.storage;
    for (var i = 0; i < 16; i++) {
      a[i] += (b[i] - a[i]) * amount;
    }
    return flat;
  }

  static bool _faces(Globe globe, double mx, double my, double up) {
    final (x, y, z) = Globe.surface(mx, my);
    final lift = 1 + up / Globe.earthRadius;
    return globe.faces(x * lift, y * lift, z * lift);
  }

  Matrix4 _flat(double mx, double my, double up, double latitude) {
    final view = _view, world = view.worldSize;
    final copy = view.globe == null ? (view.centerX - mx).roundToDouble() : 0.0;
    final metre =
        world / (earthCircumference * math.cos(latitude * math.pi / 180));
    return Matrix4.fromFloat64List(Float64List.fromList(_clip))
      ..translateByDouble(
        (mx + copy) * world - _origin.dx,
        my * world - _origin.dy,
        up * perMetreAt(view),
        1,
      )
      ..scaleByDouble(metre, -metre, metre, 1);
  }

  Matrix4 _round(Globe globe, double mx, double my, double up) {
    const radius = Globe.earthRadius;
    final (x, y, z) = Globe.surface(mx, my);
    final lng = mx * 2 * math.pi + math.pi;
    final sin = math.sin(lng), cos = math.cos(lng);
    final level = math.sqrt(1 - y * y);
    final lift = 1 + up / radius;
    const m = 1 / radius;
    final unit = 1 / _view.cameraToCenterDistance;
    final clip = Matrix4.zero();
    for (var i = 0; i < 16; i++) {
      clip.storage[i] = globe.matrix[i] * unit;
    }
    return clip..multiply(
      Matrix4(
        cos * m,
        0,
        -sin * m,
        0, //
        -sin * y * m,
        level * m,
        -cos * y * m,
        0,
        x * m,
        y * m,
        z * m,
        0,
        x * lift,
        y * lift,
        z * lift,
        1,
      ),
    );
  }

  /// Hands [bytes], one uniform block laid out as std140, to the GPU for this
  /// frame, for `RenderPass.bindUniform`. The memory is the map's and is used
  /// again a few frames later.
  gpu.BufferView uniform(ByteData bytes) => _emplace(bytes);
}
