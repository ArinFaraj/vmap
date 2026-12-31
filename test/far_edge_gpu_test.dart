@Tags(['gpu'])
library;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/camera/map_camera.dart';
import 'package:vmap/src/gpu/gpu_buffers.dart';
import 'package:vmap/src/gpu/gpu_map.dart';
import 'package:vmap/vmap.dart';

import 'support/gpu.dart';

const _here = LatLng(48.8738, 2.295);

/// A red country, a name in the middle of the view, and a blue tower beyond it
/// that is taller than the camera is high.
const _style = VmapStyle.json({
  'version': 8,
  'sources': {
    'country': {
      'type': 'geojson',
      'maxzoom': 10,
      'data': {
        'type': 'Polygon',
        'coordinates': [
          [
            [-20, 30],
            [30, 30],
            [30, 65],
            [-20, 65],
            [-20, 30],
          ],
        ],
      },
    },
    'tower': {
      'type': 'geojson',
      'maxzoom': 10,
      'data': {
        'type': 'Polygon',
        'coordinates': [
          [
            [2.294, 48.878],
            [2.296, 48.878],
            [2.296, 48.879],
            [2.294, 48.879],
            [2.294, 48.878],
          ],
        ],
      },
    },
    'name': {
      'type': 'geojson',
      'maxzoom': 10,
      'data': {
        'type': 'Point',
        'coordinates': [2.295, 48.8738],
      },
    },
  },
  'layers': [
    {
      'id': 'country',
      'type': 'fill',
      'source': 'country',
      'paint': {'fill-color': '#ff0000', 'fill-antialias': false},
    },
    {
      'id': 'tower',
      'type': 'fill-extrusion',
      'source': 'tower',
      'paint': {
        'fill-extrusion-color': '#0000ff',
        'fill-extrusion-height': 3000,
      },
    },
    {
      'id': 'name',
      'type': 'symbol',
      'source': 'name',
      'layout': {'text-field': 'Paris', 'text-size': 30},
      'paint': {'text-color': '#ffffff'},
    },
  ],
});

void main() {
  for (final (how, camera) in const [
    (
      'through a wide lens',
      VmapCamera(center: _here, zoom: 15, pitch: 45, fieldOfView: 100),
    ),
    (
      'looking at a place low on the screen',
      VmapCamera(
        center: _here,
        zoom: 15,
        pitch: 60,
        padding: EdgeInsets.only(top: 480),
      ),
    ),
  ]) {
    testWidgets(
      '$how the ground ends at its far edge, what stands on it does not, and '
      'the text is in the map\'s own image',
      skip: !hasGpu,
      (tester) async {
        smallScreen(tester);
        final (library, _) = (await tester.runAsync(gpuDevice))!;
        final controller = VmapController(camera);
        addTearDown(controller.dispose);
        final map = GpuMap.withShaders(library, GpuHeap(), multisample: true);
        final engine = VmapEngine(
          style: _style,
          rendering: const VmapRenderOptions(glyphs: VmapGlyphs.fonts),
          debugRenderer: map,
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
        await atRest(tester, engine);
        expect(map.sdfText!.queued, greaterThan(0));
        expect(map.sdfText!.apart, isFalse);

        final edge = camera.view(800, 600).groundTopY;
        expect(edge, inInclusiveRange(20, 100));
        final boundary =
            shot.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final pixels = (await tester.runAsync(() async {
          await gpuFinished();
          final image = await boundary.toImage();
          final bytes = await image.toByteData();
          image.dispose();
          return bytes!;
        }))!;
        // Red, green and blue at [x], [y].
        List<int> at(int x, double y) => [
          for (var i = 0; i < 3; i++)
            pixels.getUint8((y.floor() * 800 + x) * 4 + i),
        ];
        expect(at(100, edge - 3), [0, 0, 0], reason: 'over the ground');
        expect(at(100, edge + 3), [255, 0, 0], reason: 'on the ground');
        expect(at(400, edge - 10)[2], greaterThan(90), reason: 'the tower');

        await tester.pumpWidget(const SizedBox());
        engine.dispose();
      },
    );
  }
}
