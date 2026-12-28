@Tags(['gpu'])
library;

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

import 'support/gpu.dart';

const _middle = LatLng(36.19, 44.01);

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
            _middle.longitude + (column + x) * 2.5e-4,
            _middle.latitude + (row + y) * 2e-4,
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
typedef _Look = ({List<double> mean, double black, double plan, double blue});

_Look _look(ByteData pixels) {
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
class _Map {
  _Map(this.tester, this.engine, this.controller, this._heap, this.gpu);

  final WidgetTester tester;
  final VmapEngine engine;
  final VmapController controller;
  final GpuHeap _heap;
  final GpuMap gpu;

  /// The map's time at each frame, in microseconds.
  final List<int> times = [];
  final GlobalKey _shot = GlobalKey();

  static Future<_Map> open(WidgetTester tester, VmapCamera camera) async {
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
    final map = _Map(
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
  Future<_Look> frame() async {
    late _Look look;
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
      look = _look((await image.toByteData())!);
      image.dispose();
    });
    return look;
  }
}

/// The largest difference of a colour's part between two frames.
double _apart(_Look a, _Look b) =>
    [for (var c = 0; c < 3; c++) (a.mean[c] - b.mean[c]).abs()]
        .reduce(math.max);

VmapCamera _at(double pitch, {double zoom = 17}) =>
    VmapCamera(center: _middle, zoom: zoom, pitch: pitch);

void main() {
  for (final (name, things, passBytes) in const [
    ('', false, null),
    (' where twice is too much for a pass', false, 400000),
    (' beside things of the app where twice is a lot', true, 400000),
    (' beside things of the app where once is too much', true, 100000),
  ]) {
    testWidgets(
      'as the map tilts and back, buildings come and go over their plans$name',
      skip: !hasGpu,
      (tester) async {
        final map = await _Map.open(tester, _at(0));
        if (things) map.engine.customLayers = [VmapFleet<int>()];
        if (passBytes != null) map.gpu.debugPassBytes = passBytes;
        for (var i = 0; i < 40; i++) {
          await map.frame();
        }
        expect(map.engine.drawingWith, VmapRenderer.gpu);
        final looks = [await map.frame()];
        for (var pitch = 0.0; pitch <= 35; pitch += 0.5) {
          map.controller.camera = _at(pitch);
          looks.add(await map.frame());
        }
        for (var i = 0; i < 40; i++) {
          looks.add(await map.frame());
        }
        final whole = _apart(looks.first, looks.last);
        expect(whole, greaterThan(40));
        expect(looks.first.black, greaterThan(0.01));
        for (var pitch = 35.0; pitch >= 0; pitch -= 0.5) {
          map.controller.camera = _at(pitch);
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
          step = math.max(step, _apart(looks[i], looks[i - 1]) * share);
          outline = math.max(
            outline,
            (looks[i - 1].black - looks[i].black) * share,
          );
        }
        expect(_apart(looks.first, looks.last), lessThan(1));
        expect(step, lessThan(whole / 5));
        expect(outline, lessThan(looks.first.black / 3));
        await map.close();
      },
    );
  }

  testWidgets(
    'a map at rest draws solid buildings, however low they stand',
    skip: !hasGpu,
    (tester) async {
      final map = await _Map.open(tester, _at(0, zoom: 14.5));
      for (var i = 0; i < 40; i++) {
        await map.frame();
      }
      expect((await map.frame()).plan, greaterThan(0.02));
      map.controller.camera = _at(45, zoom: 14.5);
      final looks = [for (var i = 0; i < 60; i++) await map.frame()];
      expect(looks.first.plan, greaterThan(0.01));
      expect(looks.last.plan, lessThan(0.001));
      expect(map.engine.stats.busy, isFalse);
      expect(tester.binding.hasScheduledFrame, isFalse);
      await map.close();
    },
  );

  testWidgets(
    'things of the app are whole over low buildings and hidden by high ones',
    skip: !hasGpu,
    (tester) async {
      final map = await _Map.open(tester, _at(50, zoom: 14.5));
      Future<double> blue(VmapFleet<int> fleet, double zoom) async {
        for (var column = -4; column < 4; column++) {
          fleet.move(
            column,
            LatLng(
              _middle.latitude + 0.4 * 2e-4,
              _middle.longitude + (column + 0.4) * 2.5e-4,
            ),
            color: const Color(0xFF0000FF),
          );
        }
        map.engine.customLayers = [fleet];
        map.controller.camera = _at(50, zoom: zoom);
        for (var i = 0; i < 60; i++) {
          await map.frame();
        }
        return (await map.frame()).blue;
      }

      for (final (zoom, least, most) in const [
        (14.5, 0.98, 1.0),
        (17.0, 0.0, 0.5),
      ]) {
        final whole = await blue(VmapFleet(behindBuildings: 1), zoom);
        final seen = await blue(VmapFleet(), zoom);
        expect(whole, greaterThan(0.001));
        expect(seen / whole, inInclusiveRange(least, most), reason: '$zoom');
      }
      await map.close();
    },
  );
}
