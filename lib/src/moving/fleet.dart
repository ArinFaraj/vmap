import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Alignment;
import 'package:latlong2/latlong.dart' show LatLng;

import '../camera/mercator.dart';
import '../camera/view.dart';
import '../gpu/gpu_buffers.dart' show framesInFlight;
import '../gpu/gpu_shim/gpu.dart' as gpu;
import '../gpu/make_texture.dart';
import '../platform.dart' show imagePixels;
import '../render/custom_layer.dart';
import '../terrain/terrain.dart' show Terrain, perMetreAt;
import 'ground_block.dart';
import 'map_layer.dart';
import 'places.dart';
import 'things.dart';

/// A picture a [VmapFleet] draws its things with.
class VmapFleetIcon {
  /// An [image] drawn [width] logical pixels wide, pointing up where the thing
  /// heads north. The fleet does not dispose of it.
  VmapFleetIcon.image(
    ui.Image this._image, {
    required double width,
    this.stands = false,
    this.anchor = Alignment.center,
  }) : _draw = null,
       _pixelRatio = 1,
       size = ui.Size(width, width * _image.height / _image.width);

  /// An icon [size] logical pixels large that [draw] paints, pointing up where
  /// the thing heads north.
  VmapFleetIcon.drawn(
    this.size,
    void Function(ui.Canvas canvas, ui.Size size) this._draw, {
    this.stands = false,
    this.anchor = Alignment.center,
    this._pixelRatio = 3,
  }) : _image = null;

  /// An arrowhead in white, for a colour of each thing's own to show in.
  static final VmapFleetIcon arrow = VmapFleetIcon.drawn(
    const ui.Size(26, 26),
    (canvas, size) {
      final w = size.width, h = size.height;
      final shape = ui.Path()
        ..moveTo(w * .5, h * .12)
        ..lineTo(w * .84, h * .84)
        ..lineTo(w * .5, h * .68)
        ..lineTo(w * .16, h * .84)
        ..close();
      canvas
        ..drawPath(
          shape,
          ui.Paint()
            ..color = const ui.Color(0x66000000)
            ..style = ui.PaintingStyle.stroke
            ..strokeJoin = ui.StrokeJoin.round
            ..strokeWidth = 3.5,
        )
        ..drawPath(
          shape,
          ui.Paint()
            ..color = const ui.Color(0xFFFFFFFF)
            ..strokeJoin = ui.StrokeJoin.round,
        );
    },
  );

  final ui.Image? _image;
  final void Function(ui.Canvas canvas, ui.Size size)? _draw;
  final double _pixelRatio;

  /// Its size in logical pixels, for a thing at the middle of the map.
  final ui.Size size;

  /// Whether it stands upright and faces the screen, as a pin does, where it
  /// otherwise lies on the ground and turns with the thing's heading.
  final bool stands;

  /// The point of the picture that is at the thing's place.
  final Alignment anchor;

  int get _width => _image?.width ?? (size.width * _pixelRatio).ceil();
  int get _height => _image?.height ?? (size.height * _pixelRatio).ceil();

  void _paint(ui.Canvas canvas, double x, double y) {
    if (_image case final image?) {
      canvas.drawImage(image, ui.Offset(x, y), ui.Paint());
      return;
    }
    canvas
      ..save()
      ..translate(x, y)
      ..scale(_width / size.width, _height / size.height);
    _draw!(canvas, size);
    canvas.restore();
  }
}

/// Thousands of things that move over the map, such as vehicles, ships or
/// aircraft, each told apart by an id of the app's own.
///
/// ```dart
/// final buses = VmapFleet<String>();
/// // For every position that comes in, one a second:
/// buses.move(id, place, heading: heading, over: const Duration(seconds: 1));
/// ```
///
/// All of them are one draw. A thing told to [move] over a while glides there
/// on the GPU: nothing is worked out or sent for it until it is told again.
///
/// Make one and keep it, and give it to the map with its other custom layers.
/// The canvas renderer does not draw it.
class VmapFleet<T extends Object> extends MapLayer {
  /// A fleet drawn with [icons], under the style layer [before] or over the
  /// buildings and under the labels. [behindBuildings] is how opaque a thing is
  /// where a building hides it: with many of them the buildings are best left
  /// to hide them. Buildings of the built in styles that are still low, far
  /// out or on a map hardly tilted, hide less.
  VmapFleet({
    List<VmapFleetIcon>? icons,
    double behindBuildings = 0,
    super.before,
  }) : _behind = behindBuildings,
       icons = List.unmodifiable(icons ?? [VmapFleetIcon.arrow]) {
    if (this.icons.isEmpty || this.icons.length > 64) {
      throw ArgumentError.value(icons, 'icons', 'must be from 1 to 64');
    }
  }

  /// The pictures of the fleet, which [move] names by their place here.
  final List<VmapFleetIcon> icons;

  final Things _things = Things();
  final Map<T, int> _index = {};
  final List<T> _ids = [];

  int get length => _ids.length;
  Iterable<T> get ids => _ids;
  bool contains(T id) => _index.containsKey(id);

  double _behind;
  double get behindBuildings => _behind;
  set behindBuildings(double value) {
    _behind = value;
    changed();
  }

  /// Moves the thing [id] to [place] and turns it to [heading], degrees
  /// clockwise from north, evenly [over] a while. Give the time until the next
  /// position is due and it never stands still in between. One told to move
  /// again on its way goes on from where it is. A heading that is not a number,
  /// as some position sources give at rest, is as one left out.
  ///
  /// A thing not seen before appears at [place]. What is left out stays as it
  /// was: [icon], one of [icons]; its [scale]; its [opacity]; and the [color]
  /// its picture is multiplied by, which a white picture shows as it is.
  void move(
    T id,
    LatLng place, {
    double? heading,
    Duration over = Duration.zero,
    int? icon,
    double? scale,
    double? opacity,
    ui.Color? color,
  }) {
    _check(icon);
    final x = worldX(place.longitude), y = worldY(place.latitude);
    var i = _index[id];
    var takes = over.inMicroseconds / 1e6;
    if (i == null) {
      i = _index[id] = _things.add(x - x.floorToDouble(), y);
      _ids.add(id);
      takes = 0;
    }
    final known = heading != null && heading.isFinite;
    _things.send(i, x, y, known ? heading : null, takes);
    _paint(i, icon, scale, opacity, color);
    changed();
  }

  /// Changes how the thing [id] looks and leaves it on its way. Nothing
  /// happens when there is none.
  void restyle(
    T id, {
    int? icon,
    double? scale,
    double? opacity,
    ui.Color? color,
  }) {
    _check(icon);
    final i = _index[id];
    if (i == null) return;
    _paint(i, icon, scale, opacity, color);
    changed();
  }

  void _check(int? icon) {
    if (icon != null) RangeError.checkValidIndex(icon, icons, 'icon');
  }

  void _paint(
    int i,
    int? icon,
    double? scale,
    double? opacity,
    ui.Color? color,
  ) {
    if (icon == null && scale == null && opacity == null && color == null) {
      return;
    }
    int byte(double v) => (v * 255).round().clamp(0, 255);
    _things.paint(
      i,
      picture: icon,
      size: scale,
      opacity: opacity,
      color: color == null
          ? null
          : byte(color.r) + byte(color.g) * 256 + byte(color.b) * 65536,
    );
  }

  /// Takes the thing [id] off the map, and says whether there was one.
  bool remove(T id) {
    final i = _index.remove(id);
    if (i == null) return false;
    final from = _things.remove(i);
    final last = _ids.removeLast();
    if (from != i) {
      _ids[i] = last;
      _index[last] = i;
    }
    changed();
    return true;
  }

  void clear() {
    _things.clear();
    _index.clear();
    _ids.clear();
    changed();
  }

  /// Where the thing [id] was in the last frame, on its way or arrived; null
  /// when there is none.
  LatLng? placeOf(T id) {
    final i = _index[id];
    return i == null ? null : placeAtWorld(_things.xOf(i), _things.yOf(i));
  }

  /// Which way it faced then, in degrees clockwise from north.
  double? headingOf(T id) {
    final i = _index[id];
    return i == null ? null : _things.headingOf(i);
  }

  MapView? _view;
  Terrain? _terrain;

  /// The thing drawn nearest [point] of the map in the last frame, in logical
  /// pixels, within its picture or [slop] pixels of it; null when there is
  /// none. One hidden by a building counts too.
  T? at(ui.Offset point, {double slop = 8}) {
    final view = _view;
    if (view == null) return null;
    final world = view.worldSize, high = perMetreAt(view);
    T? found;
    var best = double.infinity;
    for (var i = 0; i < _things.count; i++) {
      if (_things.opacityOf(i) <= 0) continue;
      final icon = icons[_things.pictureOf(i)];
      final x = Places.nearest(_things.xOf(i), view.centerX);
      final y = _things.yOf(i);
      final up = _terrain?.at(x - x.floorToDouble(), y, view.zoom.floor()) ?? 0;
      if (view.globe case final globe?) {
        globe.projectTo(x, y);
        if (!globe.outFaces) continue;
      }
      view.projectAt(x * world, y * world, up * high);
      if (view.outDepth <= 0.02) continue;
      final size = _things.sizeOf(i);
      final ratio = icon.stands ? 0.5 + 0.5 / view.outDepth : 1 / view.outDepth;
      var middle = ui.Offset(view.outX, view.outY);
      if (icon.stands) {
        middle -= icon.anchor.alongSize(icon.size) * size * ratio;
        middle += icon.size.center(ui.Offset.zero) * size * ratio;
      }
      final off = (middle - point).distance;
      if (off > icon.size.longestSide / 2 * size * ratio + slop) continue;
      if (off >= best) continue;
      best = off;
      found = _ids[i];
    }
    return found;
  }

  final FrameClock _clock = FrameClock();

  @override
  @internal
  bool get moving => _things.moving && _seen;
  bool _seen = true;

  gpu.Texture? _atlas;
  gpu.BufferView? _shapes;
  Object? _loading;

  @override
  @internal
  Future<void> load() async {
    final loading = _loading = Object();
    device.moving.thing;
    const gap = 2;
    final places = <ui.Offset>[];
    final widest = icons.fold(0, (w, icon) => math.max(w, icon._width));
    final row = math.max(512, widest + 2 * gap);
    var x = gap, y = gap, tall = 0;
    for (final icon in icons) {
      if (x + icon._width + gap > row) {
        x = gap;
        y += tall + gap;
        tall = 0;
      }
      places.add(ui.Offset(x.toDouble(), y.toDouble()));
      x += icon._width + gap;
      tall = math.max(tall, icon._height);
    }
    final height = y + tall + gap;
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    for (final (i, icon) in icons.indexed) {
      icon._paint(canvas, places[i].dx, places[i].dy);
    }
    final picture = recorder.endRecording();
    final image = await picture.toImage(row, height);
    picture.dispose();
    final pixels = await imagePixels(image);
    image.dispose();
    if (pixels == null) throw StateError('the pictures of a fleet are lost');
    if (!identical(loading, _loading)) return;
    _atlas = makeTexture(
      gpu.StorageMode.hostVisible,
      row,
      height,
      format: gpu.PixelFormat.r8g8b8a8UNormInt,
    )..overwrite(pixels);
    final shapes = Float32List(64 * 2 * 4);
    for (final (i, icon) in icons.indexed) {
      shapes.setAll(i * 8, [
        places[i].dx / row,
        places[i].dy / height,
        icon._width / row,
        icon._height / height,
        icon.stands ? -icon.size.width : icon.size.width,
        icon.size.height,
        (icon.anchor.x + 1) / 2,
        (icon.anchor.y + 1) / 2,
      ]);
    }
    final buffer = gpu.createUniformBuffer(shapes.lengthInBytes);
    gpu.writeGeometryData(buffer, shapes, destinationOffsetInBytes: 0);
    _shapes = gpu.BufferView(
      buffer,
      offsetInBytes: 0,
      lengthInBytes: shapes.lengthInBytes,
    );
  }

  final _Copies _records = _Copies(), _heights = _Copies();
  final GroundBlock _block = GroundBlock();
  final List<gpu.BufferView> _draws = [];
  gpu.BufferView? _what, _ground;
  bool _hidden = false;

  @override
  @internal
  void prepare(VmapCustomFrame frame) {
    drawn();
    final view = _view = frame.view;
    final terrain = _terrain = frame.terrain;
    final things = _things..settle(_clock.read());
    _draws.clear();
    final count = things.count;
    if (count == 0) return;
    _what = _records.send(
      things.records,
      Things.floats,
      count,
      changed: things.allChanged ? null : things.changed,
    );
    things
      ..allChanged = false
      ..changed.clear();
    _ground = _lift(view, terrain);
    final behind = frame.behindBuildings(_behind);
    _hidden = frame.buildings && behind > 0;
    _block
      ..own[0] = behind
      ..own[1] = perMetreAt(view)
      ..own[2] = terrain?.centre ?? 0
      ..write(
        view,
        frame.origin,
        frame.clip,
        1 / frame.pixelRatio,
        seconds: things.seconds,
        raised: terrain != null,
      );
    _seen = true;
    if (view.globe != null) {
      _seen = !things.moving || things.goesOver(null);
      _draws.add(device.host.emplace(_block.bytes));
      return;
    }
    final ground = groundInView(view).inflate(64 / view.worldSize);
    _seen = !things.moving || things.goesOver(terrain == null ? ground : null);
    final over = things.crossed ? 0.5 : 0.0;
    for (final world in worldsOf(ground, -over, 1 + over)) {
      _block.world(view, world);
      _draws.add(device.host.emplace(_block.bytes));
    }
  }

  /// The height of the ground under each thing, in metres above the sea, and
  /// the place each was looked up at. One looked up is good until the thing is
  /// half a pixel on or [_ups] changes.
  Float32List _high = Float32List(0);
  Float64List _highAt = Float64List(0);
  Object? _ups;
  final Set<int> _risen = {};

  gpu.BufferView _lift(MapView view, Terrain? terrain) {
    final count = _things.count;
    final zoom = view.zoom.floor();
    final ups = terrain == null
        ? null
        : (
            terrain.heights,
            terrain.heights.version,
            terrain.exaggeration,
            terrain.zoomFor(zoom),
          );
    final room = _things.records.length ~/ Things.floats;
    final all = room != _high.length || ups != _ups;
    if (all) {
      _ups = ups;
      _high = Float32List(room);
      _highAt = Float64List(terrain == null ? 0 : room * 2)
        ..fillRange(0, terrain == null ? 0 : room * 2, double.infinity);
    }
    _risen.clear();
    if (terrain != null) {
      final near = 0.5 / view.worldSize;
      for (var i = 0; i < count; i++) {
        final x = _things.xOf(i), y = _things.yOf(i);
        if ((x - _highAt[2 * i]).abs() < near &&
            (y - _highAt[2 * i + 1]).abs() < near) {
          continue;
        }
        _highAt
          ..[2 * i] = x
          ..[2 * i + 1] = y;
        _high[i] = terrain.at(x - x.floorToDouble(), y, zoom) + terrain.centre;
        _risen.add(i);
      }
    }
    // All there is room for, as one added on flat ground is not looked up.
    return _heights.send(_high, 1, room, changed: all ? null : _risen);
  }

  @override
  @internal
  void draw(VmapCustomFrame frame, gpu.RenderPass pass) {
    if (_draws.isEmpty) return;
    final moving = device.moving;
    pass
      ..setDepthWriteEnable(false)
      ..bindPipeline(moving.thing)
      ..bindUniform(moving.thingIcons, _shapes!)
      ..bindTexture(
        moving.thingAtlas,
        _atlas!,
        sampler: gpu.SamplerOptions(
          minFilter: gpu.MinMagFilter.linear,
          magFilter: gpu.MinMagFilter.linear,
        ),
      )
      ..bindVertexBuffer(_what!, slot: 1)
      ..bindVertexBuffer(_ground!, slot: 2);
    for (var part = _hidden ? 1 : 0; part >= 0; part--) {
      pass
        ..setDepthCompareOperation(
          part == 1
              ? gpu.CompareFunction.greater
              : gpu.CompareFunction.lessEqual,
        )
        ..bindVertexBuffer(moving.thingQuad(part));
      for (final block in _draws) {
        pass
          ..bindUniform(moving.thingFrame, block)
          ..draw(6, instanceCount: _things.count);
      }
    }
  }

  @override
  @internal
  void unload() {
    _loading = _atlas = _shapes = _what = _ground = null;
    _high = Float32List(0);
    _ups = null;
    _records.letGo();
    _heights.letGo();
  }
}

/// A list the GPU reads while the next frame's is written: a buffer for each
/// frame in flight, each written only where the list changed since it was last
/// that buffer's turn.
class _Copies {
  final List<gpu.DeviceBuffer> _buffers = [];

  /// Of each buffer, the items it holds an older state of.
  final List<Uint8List> _stale = [];
  int _items = 0, _at = 0;

  /// The items not changed that are written with those around them, where two
  /// writes would cost more. A write is a call to the browser on the web.
  static const _gap = kIsWeb ? 64 : 8;

  /// The first [count] of [data]'s items of [floats] floats, of which those in
  /// [changed] are new since the last time, or all with null.
  gpu.BufferView send(
    Float32List data,
    int floats,
    int count, {
    Iterable<int>? changed,
  }) {
    final items = data.length ~/ floats;
    if (items != _items) {
      letGo();
      _items = items;
    }
    if (changed == null || changed.isNotEmpty || _buffers.isEmpty) {
      for (final stale in _stale) {
        if (changed == null) {
          stale.fillRange(0, items, 1);
        } else {
          for (final i in changed) {
            stale[i] = 1;
          }
        }
      }
      if (_buffers.length < framesInFlight) {
        _at = _buffers.length;
        _buffers.add(gpu.createGeometryBuffers(items * floats * 4, 0).vertex);
        _stale.add(Uint8List(items)..fillRange(0, items, 1));
      } else {
        _at = (_at + 1) % framesInFlight;
      }
      _write(_buffers[_at], _stale[_at], data, floats, count);
    }
    return gpu.BufferView(
      _buffers[_at],
      offsetInBytes: 0,
      lengthInBytes: count * floats * 4,
    );
  }

  static void _write(
    gpu.DeviceBuffer buffer,
    Uint8List stale,
    Float32List data,
    int floats,
    int count,
  ) {
    var from = -1, last = -1;
    void send() {
      if (from < 0) return;
      gpu.writeGeometryData(
        buffer,
        Float32List.sublistView(data, from * floats, (last + 1) * floats),
        destinationOffsetInBytes: from * floats * 4,
      );
    }

    for (var i = 0; i < count; i++) {
      if (stale[i] == 0) continue;
      stale[i] = 0;
      if (from < 0 || i - last > _gap) {
        send();
        from = i;
      }
      last = i;
    }
    send();
  }

  void letGo() {
    _buffers
      ..forEach(gpu.releaseGeometryBuffer)
      ..clear();
    _stale.clear();
    _items = _at = 0;
  }
}
