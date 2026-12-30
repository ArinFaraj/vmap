import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/engine.dart' show VmapEngineClock;
import 'package:vmap/src/gpu/gpu_buffers.dart';
import 'package:vmap/src/gpu/gpu_map.dart';
import 'package:vmap/moving.dart';
import 'package:vmap/vmap.dart';

import 'gpu.dart';

const middle = LatLng(36.19, 44.01);

Map<String, Object?> _block(int column, int row) => {
  'type': 'Feature',
  'properties': const <String, Object?>{},
  'geometry': {
    'type': 'Polygon',
    'coordinates': [
      [
        for (final (x, y) in const [
          (0.0, 0.0),
          (0.8, 0.0),
          (0.8, 0.8),
          (0.0, 0.8),
          (0.0, 0.0),
        ])
          [
            middle.longitude + (column + x) * 2.5e-4,
            middle.latitude + (row + y) * 2e-4,
          ],
      ],
    ],
  },
};

/// Dark plans with a black outline, under a pale building on each.
Map<String, Object?> _style() => {
  'version': 8,
  'metadata': VmapStyle.light.document!['metadata'],
  'sky': VmapStyle.light.document!['sky'],
  'sources': {
    'mine': {
      'type': 'geojson',
      'data': {
        'type': 'FeatureCollection',
        'features': [
          for (var column = -10; column < 10; column++)
            for (var row = -10; row < 10; row++) _block(column, row),
        ],
      },
    },
  },
  'layers': [
    {
      'id': 'land',
      'type': 'background',
      'paint': {'background-color': '#c0c0c0'},
    },
    {
      'id': 'plans',
      'type': 'fill',
      'source': 'mine',
      'paint': {'fill-color': '#803020', 'fill-outline-color': '#000000'},
    },
    {
      'id': 'building-3d',
      'type': 'fill-extrusion',
      'source': 'mine',
      'paint': {'fill-extrusion-color': '#ffffff', 'fill-extrusion-height': 5},
    },
  ],
};

/// A frame's mean colour, and the shares of its pixels that are darker than a
/// plan and that have some of a plan's red or
/// are the blue of a thing.
typedef Look = ({List<double> mean, double black, double plan, double blue});

Look lookOf(ByteData pixels) {
  final sums = [0.0, 0.0, 0.0];
  var black = 0, plan = 0, blue = 0;
  final n = pixels.lengthInBytes ~/ 4;
  for (var i = 0; i < n; i++) {
    var all = 0;
    for (var c = 0; c < 3; c++) {
      final v = pixels.getUint8(i * 4 + c);
      sums[c] += v;
      all += v;
    }
    if (all < 170) black++;
    if (pixels.getUint8(i * 4) - pixels.getUint8(i * 4 + 2) > 12) plan++;
    if (pixels.getUint8(i * 4 + 2) - pixels.getUint8(i * 4) > 100) blue++;
  }
  return (
    mean: [for (final s in sums) s / n],
    black: black / n,
    plan: plan / n,
    blue: blue / n,
  );
}

/// A map of [_style], drawn a sixtieth of a second at a time.
class TiltedMap {
  TiltedMap(this.tester, this.engine, this.controller, this._heap, this.gpu);

  final WidgetTester tester;
  final VmapEngine engine;
  final VmapController controller;
  final GpuHeap _heap;
  final GpuMap gpu;

  /// The map's time at each frame, in microseconds.
  final List<int> times = [];
  final GlobalKey _shot = GlobalKey();

  static Future<TiltedMap> open(WidgetTester tester, VmapCamera camera) async {
    HttpOverrides.global = null;
    tester.view
      ..physicalSize = const Size(300, 300)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final library = (await tester.runAsync(gpuDevice))!.$1;
    final controller = VmapController(camera);
    addTearDown(controller.dispose);
    final heap = GpuHeap();
    final gpu = GpuMap.withShaders(library, heap, multisample: true);
    final map = TiltedMap(
      tester,
      VmapEngine(style: VmapStyle.json(_style()), debugRenderer: gpu),
      controller,
      heap,
      gpu,
    );
    await tester.pumpWidget(
      RepaintBoundary(
        key: map._shot,
        child: Vmap(
          controller: controller,
          engine: map.engine,
          attribution: false,
        ),
      ),
    );
    map.engine.clock.stop();
    return map;
  }

  Future<void> close() async {
    await tester.pumpWidget(const SizedBox());
    engine.dispose();
  }

  /// The next frame, once the GPU has told of the last: while it has not, the
  /// map shows that one again, and the next moves on by the time of two.
  Future<Look> frame() async {
    late Look look;
    await tester.runAsync(() async {
      do {
        await Future<void>.delayed(const Duration(milliseconds: 16));
      } while (_heap.completed < _heap.submitted);
    });
    final clock = engine.clock..start();
    final until = clock.elapsedMicroseconds + 16667;
    while (clock.elapsedMicroseconds < until) {}
    clock.stop();
    times.add(clock.elapsedMicroseconds);
    await tester.pump(const Duration(milliseconds: 16));
    await tester.runAsync(() async {
      await gpuFinished();
      final box =
          _shot.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await box.toImage();
      look = lookOf((await image.toByteData())!);
      image.dispose();
    });
    return look;
  }
}

/// The largest difference of a colour's part between two frames.
double apart(Look a, Look b) =>
    [for (var c = 0; c < 3; c++) (a.mean[c] - b.mean[c]).abs()]
        .reduce(math.max);

VmapCamera cameraAt(double pitch, {double zoom = 17}) =>
    VmapCamera(center: middle, zoom: zoom, pitch: pitch);

/// Tilts a map to 35 degrees and back, and expects its buildings to come and go
/// little by little.
void tiltsAndBack(String name, {required bool things, int? passBytes}) {
  testWidgets(
    'as the map tilts and back, buildings come and go over their plans$name',
    skip: !hasGpu,
    (tester) async {
      final map = await TiltedMap.open(tester, cameraAt(0));
      if (things) map.engine.customLayers = [VmapFleet<int>()];
      if (passBytes != null) map.gpu.debugPassBytes = passBytes;
      for (var i = 0; i < 40; i++) {
        await map.frame();
      }
      expect(map.engine.drawingWith, VmapRenderer.gpu);
      final looks = [await map.frame()];
      for (var pitch = 0.0; pitch <= 35; pitch += 0.5) {
        map.controller.camera = cameraAt(pitch);
        looks.add(await map.frame());
      }
      for (var i = 0; i < 40; i++) {
        looks.add(await map.frame());
      }
      final whole = apart(looks.first, looks.last);
      expect(whole, greaterThan(40));
      expect(looks.first.black, greaterThan(0.01));
      for (var pitch = 35.0; pitch >= 0; pitch -= 0.5) {
        map.controller.camera = cameraAt(pitch);
        looks.add(await map.frame());
      }
      for (var i = 0; i < 40; i++) {
        looks.add(await map.frame());
      }
      var step = 0.0, outline = 0.0;
      for (var i = 1; i < looks.length; i++) {
        // A busy machine holds a frame up, and more happens in that time.
        final at = map.times.length - looks.length + i;
        final frames = (map.times[at] - map.times[at - 1]) / 16667;
        final share = 1 / math.max(1, frames);
        step = math.max(step, apart(looks[i], looks[i - 1]) * share);
        outline = math.max(
          outline,
          (looks[i - 1].black - looks[i].black) * share,
        );
      }
      expect(apart(looks.first, looks.last), lessThan(1));
      expect(step, lessThan(whole / 5));
      expect(outline, lessThan(looks.first.black / 3));
      await map.close();
    },
  );
}
