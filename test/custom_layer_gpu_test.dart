@Tags(['gpu'])
library;

import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart' hide Retry;
import 'package:latlong2/latlong.dart';
import 'package:vector_math/vector_math_64.dart';
import 'package:vmap/src/camera/mercator.dart';
import 'package:vmap/src/camera/view.dart';
import 'package:vmap/src/gpu/gpu_buffers.dart';
import 'package:vmap/src/gpu/gpu_device.dart';
import 'package:vmap/src/gpu/gpu_map.dart';
import 'package:vmap/src/gpu/gpu_shim/gpu.dart' as gpu;
import 'package:vmap/src/gpu/pixel_texture.dart' show Retry;
import 'package:vmap/src/render/custom_layer.dart';
import 'package:vmap/src/render/map_renderer.dart';
import 'package:vmap/src/stats.dart';
import 'package:vmap/src/style/expr.dart';
import 'package:vmap/src/style/style_model.dart';
import 'package:vmap/src/style/style.dart';
import 'package:vmap/src/tiles/tile_builder.dart';
import 'package:vmap/src/tiles/tile_id.dart';
import 'package:vmap/src/tiles/tiles.dart';
import 'package:vmap/vmap.dart' show VmapEngine;

import 'support/gpu.dart';
import 'support/mvt_fixture.dart' show polygon, tile;

const _tile = TileId(14, 6553, 6553);
const _side = 256;

/// The place [x], [y] of 4096 across the tile.
LatLng _place(double x, double y) => LatLng(
  latitudeAt((_tile.y + y / 4096) / (1 << _tile.z)),
  ((_tile.x + x / 4096) / (1 << _tile.z) - 0.5) * 360,
);

/// Cuts an upright pane out of the map: what it covers is left clear.
class _Pane extends VmapCustomLayer {
  _Pane(
    this.at, {
    super.before,
    super.repaint,
    this.loaded,
    this.fails = false,
    this.refusals = 0,
    this.clings = false,
  });

  final LatLng at;
  final Future<void>? loaded;
  final bool fails, clings;
  int refusals;
  int loads = 0, unloads = 0, draws = 0, samples = 0;
  ui.Offset middle = ui.Offset.zero;
  List<Vector3> lights = const [];
  late gpu.RenderPipeline _pipeline;
  late gpu.UniformSlot _matrix;
  late gpu.BufferView _corners;

  @override
  FutureOr<void> load() {
    loads++;
    if (loaded case final loaded?) return loaded.then((_) => _make());
    _make();
  }

  void _make() {
    final vertex = shaders['StencilVertex']!;
    _pipeline = gpu.gpuContext.createRenderPipeline(
      vertex,
      shaders['StencilFragment']!,
    );
    _matrix = vertex.getUniformSlot('FrameInfo');
    final bytes = Float32List.fromList([
      for (final (x, y) in const [
        (-5.0, 0.0),
        (5.0, 0.0),
        (5.0, 20.0),
        (-5.0, 0.0),
        (5.0, 20.0),
        (-5.0, 20.0),
      ]) ...[x, y],
    ]).buffer.asByteData();
    _corners = gpu.BufferView(
      gpu.gpuContext.createDeviceBufferWithCopy(bytes),
      offsetInBytes: 0,
      lengthInBytes: bytes.lengthInBytes,
    );
  }

  static late gpu.ShaderLibrary shaders;

  @override
  void draw(VmapCustomFrame frame, gpu.RenderPass pass) {
    draws++;
    samples = frame.sampleCount;
    lights = [frame.sunLight, frame.skyLight, frame.groundLight];
    if (fails) throw StateError('a layer of the app');
    if (refusals > 0) {
      refusals--;
      throw StateError('refused');
    }
    final upright = frame.matrixAt(at)!
      ..multiply(Matrix4(1, 0, 0, 0, 0, 0, 1, 0, 0, 1, 0, 0, 0, 0, 0, 1));
    final p = upright.transform(Vector4(0, 10, 0, 1));
    middle = ui.Offset(
      (p.x / p.w + 1) / 2 * frame.size.width,
      (1 - p.y / p.w) / 2 * frame.size.height,
    );
    pass
      ..bindPipeline(_pipeline)
      ..setColorBlendEnable(false)
      ..bindVertexBuffer(_corners)
      ..bindUniform(
        _matrix,
        frame.uniform(
          Float32List.fromList(upright.storage).buffer.asByteData(),
        ),
      )
      ..draw(6);
  }

  @override
  void unload() {
    unloads++;
    if (clings) throw StateError('nothing to let go of');
  }
}

StyleSheet _sheet(List<Map<String, Object?>> layers) => StyleSheet.compile({
  'version': 8,
  'sources': {
    'mine': {
      'type': 'vector',
      'tiles': ['http://127.0.0.1:1/{z}/{x}/{y}'],
    },
  },
  'layers': [
    for (final layer in layers) {'source': 'mine', ...layer},
  ],
});

const _fields = [
  {
    'id': 'field',
    'type': 'fill',
    'source-layer': 'field',
    'paint': {'fill-color': '#008000'},
  },
  {
    'id': 'park',
    'type': 'fill',
    'source-layer': 'field',
    'paint': {'fill-color': '#800000'},
  },
];

const _buildings = {
  'id': 'building-3d',
  'type': 'fill-extrusion',
  'source-layer': 'building',
  'paint': {'fill-extrusion-height': 40},
};

class _Map {
  _Map(this.sheet, {bool multisample = false}) {
    map = GpuMap.withShaders(_Pane.shaders, heap, multisample: multisample);
  }

  static Future<void> setUp() async => _Pane.shaders = (await gpuDevice()).$1;

  final StyleSheet sheet;
  final GpuHeap heap = GpuHeap();
  late final GpuMap map;

  Future<ByteData> paint(List<VmapCustomLayer> custom, {int frames = 4}) async {
    final view = MapView(
      centerX: (_tile.x + 0.5) / (1 << _tile.z),
      centerY: (_tile.y + 0.5) / (1 << _tile.z),
      zoom: 16,
      width: _side.toDouble(),
      height: _side.toDouble(),
      pitch: 50,
    );
    final world = view.worldSize, span = world / (1 << _tile.z);
    const all = [0, 0, 4096, 0, 4096, 4096, 0, 4096];
    const block = [1900, 1900, 2200, 1900, 2200, 2200, 1900, 2200];
    final built = TileBuilder(sheet, gpu: true).build(
      sheet.extrusions.isEmpty
          ? tile('field', [
              (polygon, const {}, [all]),
            ])
          : tile('building', [
              (polygon, const {}, [block]),
            ]),
      _tile.z,
    );
    final loaded = _loaded ??= LoadedTile(_tile, built, sheet);
    final clock = Stopwatch()..start();
    while (!map.makeReady(loaded, 1, clock, 1 << 40)) {}
    final frame = RenderFrame(
      view: view,
      origin: ui.Offset(view.centerX * world, view.centerY * world),
      sheet: sheet,
      fallback: const [[]],
      ideal: [
        [TileDraw(loaded, -span / 2, -span / 2, span)],
      ],
      context: EvalContext()..zoom = 16,
      styleZoom: 16,
      devicePixelRatio: 1,
      stats: VmapStats(),
      states: const [null],
      labelsVisible: false,
      custom: custom,
    );
    late ui.Image image;
    for (var i = 0; i < frames; i++) {
      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);
      waiting = await paintAfterGpu(map, heap, canvas, frame);
      map.presentUntil(canvas, sheet.runs.length);
      image = await recorder.endRecording().toImage(_side, _side);
    }
    return (await image.toByteData())!;
  }

  LoadedTile? _loaded;
  bool waiting = false;
}

/// A pane that takes two frames to warm up, and draws only once it is warm.
class _Slow extends _Pane {
  _Slow(super.at);

  int steps = 0, passes = 0;
  bool _isReady = false;

  @override
  bool get isWarm => steps == 2;

  @override
  void prepare(VmapCustomFrame frame) {
    if (isWarm) {
      _isReady = true;
    } else {
      steps++;
      frame.warmUp((pass) {
        passes++;
        super.draw(frame, pass);
      });
    }
  }

  @override
  void draw(VmapCustomFrame frame, gpu.RenderPass pass) {
    if (_isReady) super.draw(frame, pass);
  }
}

/// A pane that knows only once it is readied whether it is in view.
class _Standing extends _Pane {
  _Standing(super.at);

  bool stands = false, _isIn = false;

  @override
  bool get needsSamples => _isIn;

  @override
  void prepare(VmapCustomFrame frame) => _isIn = stands;

  @override
  void draw(VmapCustomFrame frame, gpu.RenderPass pass) {
    samples = frame.sampleCount;
    if (_isIn) super.draw(frame, pass);
  }
}

int _at(ByteData pixels, ui.Offset at) =>
    pixels.getUint32((at.dy.floor() * _side + at.dx.floor()) * 4);

void main() {
  for (final multisample in [false, true]) {
    test(
      'a layer is hidden by the building before it and hides the one behind it'
      '${multisample ? ', multisampled' : ''}',
      skip: gpuSkip,
      () async {
        await _Map.setUp();
        final map = _Map(_sheet(const [_buildings]), multisample: multisample);
        addTearDown(map.map.dispose);
        final front = _Pane(_place(2050, 2206));
        final behind = _Pane(_place(2050, 1890));
        final plain = await map.paint(const []);
        final cut = await map.paint([front, behind]);
        expect(_at(plain, front.middle) & 0xFF, 255);
        expect(_at(plain, behind.middle) & 0xFF, 255);
        expect(_at(cut, front.middle) & 0xFF, 0, reason: 'in front');
        expect(_at(cut, behind.middle), _at(plain, behind.middle));
        expect(front.samples, multisample ? 4 : 1);
      },
    );
  }

  test(
    'a layer warms up out of sight, for each number of samples, and the map '
    'draws on until it is warm',
    skip: gpuSkip,
    () async {
      await _Map.setUp();
      for (final multisample in [false, true]) {
        final map = _Map(_sheet(_fields), multisample: multisample);
        addTearDown(map.map.dispose);
        final plain = await map.paint(const [], frames: 6);
        expect(map.waiting, isFalse);
        final pane = _Slow(_place(2050, 2100));
        await map.paint([pane], frames: 1);
        final warming = await map.paint([pane], frames: 1);
        expect(map.waiting, isTrue);
        expect(pane.passes, multisample && !GpuDevice.gles ? 4 : 2);
        expect(warming.buffer.asUint8List(), plain.buffer.asUint8List());
        final after = await map.paint([pane], frames: 2);
        expect(map.waiting, isFalse);
        expect(_at(after, pane.middle) & 0xFF, 0);
      }
    },
  );

  test(
    'a layer is told the light the buildings stand in',
    skip: gpuSkip,
    () async {
      await _Map.setUp();
      Future<List<double>> lightOf(StyleSheet sheet) async {
        final map = _Map(sheet);
        addTearDown(map.map.dispose);
        final pane = _Pane(_place(2050, 2100));
        await map.paint([pane]);
        return [for (final light in pane.lights) light.x];
      }

      final [sun, sky, ground] = await lightOf(_sheet(_fields));
      expect(sky, closeTo(0.218, 0.001), reason: 'half of white, linear');
      expect([sun + sky, ground], [1, sky]);
      final [day, _, _] = await lightOf(
        StyleSheet.compile(VmapStyle.light.document!),
      );
      final [night, _, _] = await lightOf(
        StyleSheet.compile(VmapStyle.dark.document!),
      );
      expect(day, greaterThan(night * 10));
    },
  );

  test(
    'a layer comes before the style layer it names, or over them all',
    skip: gpuSkip,
    () async {
      await _Map.setUp();
      final map = _Map(_sheet(_fields));
      addTearDown(map.map.dispose);
      const red = 0x800000FF;
      final (a, b) = (_place(1950, 2100), _place(2150, 2100));

      final below = _Pane(a, before: 'field'), over = _Pane(b);
      var pixels = await map.paint([below, over]);
      expect(_at(pixels, below.middle), red);
      expect(_at(pixels, over.middle), 0);

      final under = _Pane(a, before: 'park');
      final lost = _Pane(b, before: 'no such layer');
      pixels = await map.paint([under, lost]);
      expect(_at(pixels, under.middle), red);
      expect(_at(pixels, lost.middle), 0);
      expect(_at(pixels, const ui.Offset(128, 250)), red);
      expect([below.unloads, over.unloads], [1, 1]);
      expect([under.unloads, lost.unloads], [0, 0]);
    },
  );

  test(
    'a layer is loaded once, waited for, and let go when it leaves',
    skip: gpuSkip,
    () async {
      await _Map.setUp();
      final map = _Map(_sheet(_fields));
      addTearDown(map.map.dispose);
      var asked = 0;
      map.map.onNeedsFrame = () => asked++;
      final gate = Completer<void>();
      final pane = _Pane(_place(2050, 2100), loaded: gate.future);
      await map.paint([pane]);
      expect([pane.loads, pane.draws], [1, 0]);
      expect(map.waiting, isTrue);

      asked = 0;
      gate.complete();
      await Future<void>.delayed(Duration.zero);
      expect(asked, greaterThan(0));
      expect(_at(await map.paint([pane]), pane.middle), 0);
      expect([pane.loads, pane.unloads], [1, 0]);
      expect(map.waiting, isFalse);

      expect(_at(await map.paint(const []), pane.middle), isNot(0));
      expect(pane.unloads, 1);

      final early = Completer<void>();
      final left = _Pane(_place(2050, 2100), loaded: early.future);
      await map.paint([left]);
      await map.paint(const []);
      expect(left.unloads, 0);
      early.complete();
      await Future<void>.delayed(Duration.zero);
      expect([left.unloads, left.draws], [1, 0]);

      final slow = Completer<void>();
      final back = _Pane(_place(2050, 2100), loaded: slow.future);
      await map.paint([back]);
      await map.paint(const []);
      await map.paint([back]);
      slow.complete();
      await Future<void>.delayed(Duration.zero);
      await map.paint([back]);
      expect([back.loads, back.unloads], [2, 0]);
      expect(back.draws, greaterThan(0));

      await map.paint([pane]);
      expect(pane.loads, 2);
      map.map.dispose();
      expect(pane.unloads, 2);
    },
  );

  test(
    'a layer that throws is reported once and the map goes on without it',
    skip: gpuSkip,
    () async {
      await _Map.setUp();
      final map = _Map(_sheet(_fields));
      addTearDown(map.map.dispose);
      final errors = <Object>[];
      map.map.onFailure = errors.add;
      final bad = _Pane(_place(1950, 2100), fails: true, clings: true);
      final good = _Pane(_place(2150, 2100));
      final pixels = await map.paint([bad, good]);
      expect(errors, hasLength(1));
      expect(bad.draws, 1);
      expect(_at(pixels, good.middle), 0);
      expect(_at(pixels, const ui.Offset(128, 250)), 0x800000FF);
      expect(_at(await map.paint([good]), good.middle), 0);
      expect(bad.unloads, 1);
    },
  );

  test('a layer the GPU refused something comes back', skip: gpuSkip, () async {
    await _Map.setUp();
    final first = Retry.first;
    Retry.first = const Duration(milliseconds: 20);
    addTearDown(() => Retry.first = first);
    final map = _Map(_sheet(_fields));
    addTearDown(map.map.dispose);
    final errors = <Object>[];
    var asked = 0;
    map.map
      ..onFailure = errors.add
      ..onNeedsFrame = () => asked++;
    final pane = _Pane(_place(2050, 2100), refusals: 2);
    await map.paint([pane]);
    await Future<void>.delayed(const Duration(milliseconds: 60));
    expect(asked, greaterThan(0));
    while (pane.refusals > 0 || pane.loads < 3) {
      await map.paint([pane]);
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    expect(_at(await map.paint([pane]), pane.middle), 0);
    expect(errors, hasLength(1));
    expect([pane.loads, pane.unloads], [3, 2]);
  });

  test(
    'the map is multisampled only while a layer needs it',
    skip: gpuSkip,
    () async {
      await _Map.setUp();
      final map = _Map(_sheet(_fields), multisample: true);
      addTearDown(map.map.dispose);
      final layer = _Standing(_place(2050, 2100));
      await map.paint([layer], frames: 6);
      expect(layer.samples, 1);
      expect(map.waiting, isFalse);

      layer.stands = true;
      await map.paint([layer], frames: 1);
      expect(layer.samples, 1);
      expect(map.waiting, isTrue, reason: 'a frame with smooth edges follows');
      await map.paint([layer], frames: 1);
      expect(layer.samples, 4);
      expect(map.waiting, isFalse);

      layer.stands = false;
      await map.paint([layer], frames: 2);
      expect(layer.samples, 1);
    },
  );

  test('a layer that says it moved asks for a frame', skip: gpuSkip, () async {
    await _Map.setUp();
    final moved = ValueNotifier(0);
    addTearDown(moved.dispose);
    final engine = VmapEngine();
    var asked = 0;
    engine.addListener(() => asked++);
    final pane = _Pane(_place(2050, 2100), repaint: moved);
    engine.customLayers = [pane];
    asked = 0;
    moved.value++;
    expect(asked, 1);
    engine.customLayers = const [];
    asked = 0;
    moved.value++;
    expect(asked, 0);
    engine.customLayers = [pane];
    engine.dispose();
    moved.value++;
  });
}
