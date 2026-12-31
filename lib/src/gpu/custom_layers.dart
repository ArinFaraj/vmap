import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:vector_math/vector_math_64.dart' show Vector3;

import '../moving/map_layer.dart';
import '../render/custom_layer.dart';
import '../render/map_renderer.dart';
import '../style/look.dart';
import '../style/style_model.dart';
import 'frame_layers.dart';
import 'gpu_device.dart';
import 'gpu_map_pass.dart';
import 'gpu_shim/gpu.dart' as gpu;
import 'pass_target.dart';
import 'pixel_texture.dart';

/// The app's own layers as the renderer holds them: loaded when they first
/// come, and unloaded when they leave or the GPU's context is lost.
class CustomLayers {
  final Map<VmapCustomLayer, _State> _held = Map.identity();

  /// When those that failed are loaded again, as the device may only have
  /// refused them for want of memory.
  final Map<VmapCustomLayer, Retry> _retries = Map.identity();
  final Set<Timer> _again = {};

  void Function(Object error)? _fail;

  /// Whether a layer is still loading, or warmed up in this frame.
  bool get loading => _warms || _held.values.contains(_State.loading);
  bool _warms = false;

  /// What layers warm up in, there while one does.
  PassTarget? _small;

  /// Whether any of [layers] is drawn as the app draws it, with edges only a
  /// multisampled pass smooths. The map's own smooth theirs.
  static bool needSamples(List<VmapCustomLayer> layers) =>
      layers.any((layer) => layer is! MapLayer && layer.needsSamples);

  /// Readies the layers of [f], or gives null when none is to be drawn. One
  /// that finishes loading later tells [onReady].
  CustomDraws? begin(
    RenderFrame f,
    GpuDevice device,
    Float64List clip, {
    required bool sampled,
    bool multisamples = false,
    required void Function() onReady,
  }) {
    _warms = false;
    if (f.custom.isEmpty && _held.isEmpty) return null;
    _fail = device.fail;
    final wanted = Set<VmapCustomLayer>.identity()..addAll(f.custom);
    for (final layer in [..._held.keys]) {
      if (!wanted.contains(layer)) {
        _unload(layer);
        _retries.remove(layer);
      }
    }
    _onReady = onReady;
    for (final MapEntry(key: layer, value: retry) in _retries.entries) {
      if (_held[layer] == _State.failed && retry.due) {
        _unload(layer, quietly: true);
      }
    }
    for (final layer in wanted) {
      if (!_held.containsKey(layer)) _load(layer, device, onReady);
    }
    final ready = [
      for (final layer in wanted)
        if (_held[layer] == _State.ready) layer,
    ];
    if (ready.isEmpty) return null;
    final (x, y, z) = f.sheet.light.direction(f.view.bearing);
    final light = f.sheet.light;
    final (sun, sky, ground) = _lightOf(f.sheet);
    final frame = VmapCustomFrame(
      view: f.view,
      origin: f.origin,
      clip: clip,
      terrain: f.terrain,
      emplace: device.host.emplace,
      pixelRatio: f.devicePixelRatio,
      sampleCount: sampled ? 4 : 1,
      warmUp: (draw) => _warmUp(device, draw, multisamples: multisamples),
      colorFormat: device.color,
      sunDirection: Vector3(x, -y, z)..normalize(),
      sunColor: ui.Color.from(
        alpha: 1,
        red: light.color.r,
        green: light.color.g,
        blue: light.color.b,
      ),
      sunIntensity: light.intensity,
      buildings: f.sheet.extrusions.any(f.shows),
      // Raised ground hides things too, whatever stands on it.
      hiding:
          f.terrain != null ||
              f.sheet.extrusions.any((e) => f.shows(e) && !f.looksAfter(e))
          ? 1
          : MapLook.hides(f.standing),
      sunLight: sun,
      skyLight: sky,
      groundLight: ground,
    );
    final draws = CustomDraws._(this, device, frame, ready, f.sheet);
    _warms = ready.any((layer) => !layer.isWarm);
    if (!_warms) _small = null;
    for (final layer in ready) {
      _guard(layer, device, () => layer.prepare(frame));
    }
    return draws;
  }

  void _warmUp(
    GpuDevice device,
    void Function(gpu.RenderPass pass) draw, {
    required bool multisamples,
  }) {
    final target = _small ??= device.smallTarget();
    // On OpenGL ES a program is the same whatever the samples, and Android's
    // emulator can give samples this small the size of others.
    for (final sampled in [false, if (multisamples && !GpuDevice.gles) true]) {
      final commands = gpu.gpuContext.createCommandBuffer();
      final pass = target.begin(commands, multisample: sampled);
      MapPass.readyForCustom(pass);
      draw(pass);
      commands.submit();
    }
  }

  /// The style's own light, or MapLibre's as it falls on a white building:
  /// all of the light's colour on a face square on to it, and what its
  /// intensity leaves on one turned away.
  static (Vector3, Vector3, Vector3) _lightOf(StyleSheet sheet) {
    if (sheet.look case final look?) {
      return (
        Vector3.array(look.sun),
        Vector3.array(look.sky),
        Vector3.array(look.bounce),
      );
    }
    double linear(double part) => math.pow(part, 2.2).toDouble();
    final light = sheet.light, color = light.color;
    final full = Vector3(linear(color.r), linear(color.g), linear(color.b));
    final shade = full * linear(1 - light.intensity);
    return (full - shade, shade, shade.clone());
  }

  void _load(VmapCustomLayer layer, GpuDevice device, void Function() ready) {
    void loaded() => _held[layer] = _State.ready;
    void failed(Object error) {
      _failed(layer, device, error);
    }

    _held[layer] = _State.loading;
    if (layer is MapLayer) layer.device = device;
    try {
      final loading = layer.load();
      if (loading is! Future<void>) return loaded();
      final token = _tokens[layer] = Object();
      bool current() => identical(_tokens[layer], token);
      loading.then(
        (_) {
          if (!current()) {
            if (!_held.containsKey(layer)) _letGo(layer);
            return;
          }
          loaded();
          ready();
        },
        onError: (Object error) {
          if (current()) failed(error);
        },
      );
    } catch (error) {
      failed(error);
    }
  }

  void Function()? _onReady;

  /// Leaves [layer] out until it is loaded again, and reports the first of
  /// its failures.
  void _failed(VmapCustomLayer layer, GpuDevice device, Object error) {
    _held[layer] = _State.failed;
    final retry = _retries[layer] ??= Retry();
    if (retry.refused()) device.fail(error);
    if (retry.wait case final wait?) {
      late final Timer again;
      again = Timer(wait, () {
        _again.remove(again);
        _onReady?.call();
      });
      _again.add(again);
    }
  }

  /// Which load of each layer counts: one that was unloaded meanwhile lets go
  /// of what it made as it ends, unless the layer is back by then.
  final Expando<Object> _tokens = Expando();

  void _unload(VmapCustomLayer layer, {bool quietly = false}) {
    _tokens[layer] = null;
    if (_held.remove(layer) != _State.loading) _letGo(layer, quietly: quietly);
  }

  /// One that failed to load may lack what it would let go of, and throw: the
  /// map draws on all the same.
  void _letGo(VmapCustomLayer layer, {bool quietly = false}) {
    try {
      layer.unload();
    } catch (error) {
      if (!quietly) _fail?.call(error);
    }
  }

  /// Runs [draw]. A layer that throws is reported once, and the map goes on
  /// without it.
  void _guard(VmapCustomLayer layer, GpuDevice device, void Function() draw) {
    if (_held[layer] != _State.ready) return;
    try {
      draw();
    } catch (error) {
      _failed(layer, device, error);
    }
  }

  void clear() {
    for (final again in _again) {
      again.cancel();
    }
    _again.clear();
    [..._held.keys].forEach(_unload);
    _retries.clear();
    _small = null;
  }
}

enum _State { loading, ready, failed }

/// One frame's custom layers, by where in the style they are drawn.
class CustomDraws {
  CustomDraws._(
    this._layers,
    this._device,
    this._frame,
    this._ready,
    StyleSheet sheet,
  ) {
    for (final layer in _ready) {
      (_at[_placeOf(layer.before, sheet)] ??= []).add(layer);
    }
  }

  final CustomLayers _layers;
  final GpuDevice _device;
  final VmapCustomFrame _frame;
  final List<VmapCustomLayer> _ready;

  /// The layers under each of the style's paint layers, by its index, and
  /// under the labels at [top].
  final Map<int, List<VmapCustomLayer>> _at = {};

  static const top = -1;

  static int _placeOf(String? before, StyleSheet sheet) {
    if (before == null) return top;
    final at = sheet.layers.indexWhere((l) => l.id == before);
    return sheet.aboveLabels >= 0 && at >= sheet.aboveLabels ? top : at;
  }

  /// Whether a layer moves on by itself and wants another frame.
  bool get moving => _ready.any((layer) => layer is MapLayer && layer.moving);

  /// The layers that lie on the ground, for a texture laid over raised ground.
  Iterable<LaidLayer> get laid => _ready.whereType<LaidLayer>();

  /// Whether a layer is drawn at [place].
  bool holds(int place) => _at.containsKey(place);

  /// Draws the layers at [place] over what [layers] holds so far.
  void drawAt(int place, FrameLayers layers) {
    final here = _at[place];
    if (here == null) return;
    layers.flush();
    for (final layer in here) {
      layers.each(
        (into) => _layers._guard(
          layer,
          _device,
          () => into.drawCustom(layer, _frame),
        ),
      );
    }
  }

  /// Draws every layer, for ground that wears the style's flat layers.
  void drawAll(FrameLayers layers) {
    for (final place in _at.keys.toList()..sort(_topLast)) {
      drawAt(place, layers);
    }
  }

  static int _topLast(int a, int b) => a == top
      ? 1
      : b == top
      ? -1
      : a - b;
}
