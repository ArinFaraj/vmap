@Tags(['gpu'])
library;

import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/gpu/gpu_buffers.dart';
import 'package:vmap/src/gpu/gpu_map.dart';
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

/// The mean colour and the share of pixels darker than a plan.
(List<double>, double) _look(ByteData pixels) {
  final sums = [0.0, 0.0, 0.0];
  var black = 0;
  final n = pixels.lengthInBytes ~/ 4;
  for (var i = 0; i < n; i++) {
    var all = 0;
    for (var c = 0; c < 3; c++) {
      final v = pixels.getUint8(i * 4 + c);
      sums[c] += v;
      all += v;
    }
    if (all < 170) black++;
  }
  return ([for (final s in sums) s / n], black / n);
}

void main() {
  testWidgets(
    'as the map tilts, buildings come in over their plans bit by bit',
    skip: !hasGpu,
    (tester) async {
      HttpOverrides.global = null;
      tester.view
        ..physicalSize = const Size(300, 300)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final library = (await tester.runAsync(gpuDevice))!.$1;
      VmapCamera at(double pitch) =>
          VmapCamera(center: _middle, zoom: 17, pitch: pitch);
      final controller = VmapController(at(0));
      addTearDown(controller.dispose);
      final engine = VmapEngine(
        style: VmapStyle.json(_style()),
        debugRenderer: GpuMap.withShaders(
          library,
          GpuHeap(),
          multisample: true,
        ),
      );
      final shot = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: shot,
          child: Vmap(
            controller: controller,
            engine: engine,
            attribution: false,
          ),
        ),
      );
      Future<(List<double>, double)> frame() async {
        late (List<double>, double) look;
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 16)),
        );
        await tester.pump(const Duration(milliseconds: 16));
        await tester.runAsync(() async {
          await gpuFinished();
          final box =
              shot.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final image = await box.toImage();
          look = _look((await image.toByteData())!);
          image.dispose();
        });
        return look;
      }

      for (var i = 0; i < 40; i++) {
        await frame();
      }
      expect(engine.drawingWith, VmapRenderer.gpu);
      final looks = [await frame()];
      for (var pitch = 0.0; pitch <= 35; pitch += 0.5) {
        controller.camera = at(pitch);
        looks.add(await frame());
      }
      for (var i = 0; i < 40; i++) {
        looks.add(await frame());
      }
      double apart((List<double>, double) a, (List<double>, double) b) =>
          [for (var c = 0; c < 3; c++) (a.$1[c] - b.$1[c]).abs()]
              .reduce(math.max);
      var step = 0.0, outline = 0.0;
      for (var i = 1; i < looks.length; i++) {
        step = math.max(step, apart(looks[i], looks[i - 1]));
        outline = math.max(outline, looks[i - 1].$2 - looks[i].$2);
      }
      final whole = apart(looks.first, looks.last);
      expect(whole, greaterThan(40));
      expect(looks.first.$2, greaterThan(0.01));
      expect(step, lessThan(whole / 5));
      expect(outline, lessThan(looks.first.$2 / 3));
      await tester.pumpWidget(const SizedBox());
      engine.dispose();
    },
  );
}
