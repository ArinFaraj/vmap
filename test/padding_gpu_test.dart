@Tags(['gpu'])
library;

import 'dart:typed_data';

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/gpu/gpu_buffers.dart';
import 'package:vmap/src/gpu/gpu_map.dart';
import 'package:vmap/vmap.dart';

import 'support/gpu.dart';

Offset? _middleOfRed(ByteData pixels, int width) {
  var n = 0, x = 0.0, y = 0.0;
  for (var at = 0; at < pixels.lengthInBytes ~/ 4; at++) {
    if (pixels.getUint8(at * 4) < 200 || pixels.getUint8(at * 4 + 1) > 60) {
      continue;
    }
    n++;
    x += at % width + 0.5;
    y += at ~/ width + 0.5;
  }
  return n == 0 ? null : Offset(x / n, y / n);
}

void main() {
  testWidgets(
    'under padding a circle on the ground lies where its marker stands',
    skip: !hasGpu,
    (tester) async {
      final (library, _) = (await tester.runAsync(gpuDevice))!;
      const middle = LatLng(48.8738, 2.295);
      final shot = GlobalKey();
      for (final (projection, roll, place) in const [
        ('mercator', 0.0, LatLng(48.8755, 2.2965)),
        ('mercator', 0.0, LatLng(48.8728, 2.2935)),
        ('mercator', 25.0, LatLng(48.8745, 2.2975)),
        ('vertical-perspective', 0.0, LatLng(48.8755, 2.2965)),
        ('vertical-perspective', 25.0, LatLng(48.8745, 2.2975)),
      ]) {
        final controller = VmapController(
          VmapCamera(
            center: middle,
            zoom: 15,
            pitch: 55,
            bearing: 25,
            roll: roll,
            padding: const EdgeInsets.only(left: 120, bottom: 220),
          ),
        );
        final engine = VmapEngine(
          style: VmapStyle.json({
            'version': 8,
            'projection': {'type': projection},
            'sources': {
              'mine': {
                'type': 'geojson',
                'data': {
                  'type': 'Point',
                  'coordinates': [place.longitude, place.latitude],
                },
              },
            },
            'layers': const [
              {
                'id': 'land',
                'type': 'background',
                'paint': {'background-color': '#999999'},
              },
              {
                'id': 'mine',
                'type': 'circle',
                'source': 'mine',
                'paint': {'circle-color': '#ff0000', 'circle-radius': 5},
              },
            ],
          }),
          debugRenderer: GpuMap.withShaders(library, GpuHeap()),
        );
        await tester.pumpWidget(
          RepaintBoundary(
            key: shot,
            child: Vmap(
              key: ValueKey(engine),
              controller: controller,
              engine: engine,
              attribution: false,
              markers: [
                VmapMarker(
                  point: place,
                  width: 4,
                  height: 4,
                  child: const SizedBox(key: ValueKey('marker')),
                ),
              ],
            ),
          ),
        );
        Offset? circle;
        final box =
            shot.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        for (var i = 0; i < 60 && circle == null; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await tester.pump(const Duration(milliseconds: 50));
          await tester.runAsync(() async {
            final image = await box.toImage();
            circle = _middleOfRed((await image.toByteData())!, image.width);
            image.dispose();
          });
        }
        final marker = tester.getCenter(find.byKey(const ValueKey('marker')));
        expect(engine.drawingWith, VmapRenderer.gpu);
        expect(circle, isNotNull, reason: '$projection $place');
        expect(
          (marker - circle!).distance,
          lessThan(1),
          reason: '$projection $place rolled $roll: $marker, $circle',
        );
        await tester.pumpWidget(const SizedBox());
        engine.dispose();
        controller.dispose();
      }
    },
  );
}
