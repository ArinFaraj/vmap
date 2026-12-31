@Tags(['gpu'])
library;

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/gpu/gpu_buffers.dart';
import 'package:vmap/src/gpu/gpu_map.dart';
import 'package:vmap/vmap.dart';

import 'support/gpu.dart';

const _summit = LatLng(45.9764, 7.6585);
const _dim = 256;

/// A tile of heights in Terrarium's encoding: a cone of 3,000 metres about
/// the middle of the tile, so nowhere on it is flat.
Future<List<int>> _cone() async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  final paint = ui.Paint()..isAntiAlias = false;
  for (var y = 0; y < _dim; y += 2) {
    for (var x = 0; x < _dim; x += 2) {
      final far = (Offset(x + 1, y + 1) - const Offset(128, 128)).distance;
      final v = (3000 - far * 16).clamp(0, 3000).round() + 32768;
      canvas.drawRect(
        ui.Rect.fromLTWH(x * 1.0, y * 1.0, 2, 2),
        paint..color = ui.Color.fromARGB(255, v ~/ 256, v % 256, 0),
      );
    }
  }
  final image = await recorder.endRecording().toImage(_dim, _dim);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  return data!.buffer.asUint8List();
}

Future<ui.Image> _dot() {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawColor(const ui.Color(0xFF00FF00), ui.BlendMode.src);
  return recorder.endRecording().toImage(12, 12);
}

/// The middle of what is drawn green, which only the label is.
Offset? _green(ByteData pixels, int width) {
  var n = 0, sx = 0.0, sy = 0.0;
  for (var i = 0; i < pixels.lengthInBytes; i += 4) {
    if (pixels.getUint8(i + 1) < 200 ||
        pixels.getUint8(i) > 60 ||
        pixels.getUint8(i + 2) > 60) {
      continue;
    }
    final at = i ~/ 4;
    n++;
    sx += at % width + 0.5;
    sy += at ~/ width + 0.5;
  }
  return n == 0 ? null : Offset(sx / n, sy / n);
}

void main() {
  testWidgets(
    'over raised ground a marker stands where a label of the map does',
    skip: !hasGpu,
    (tester) async {
      HttpOverrides.global = null;
      smallScreen(tester);
      final (server, dot, library) = (await tester.runAsync(() async {
        final cone = await _cone();
        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        server.listen((request) {
          request.response
            ..persistentConnection = false
            ..add(cone)
            ..close();
        });
        return (server, await _dot(), (await gpuDevice()).$1);
      }))!;
      addTearDown(() => server.close(force: true));

      final controller = VmapController(
        const VmapCamera(center: _summit, zoom: 11, pitch: 60, bearing: 40),
      );
      addTearDown(controller.dispose);
      final shot = GlobalKey();
      for (final (projection, zoom, place) in const [
        ('mercator', 11.0, LatLng(45.985, 7.70)),
        ('mercator', 11.0, LatLng(45.95, 7.62)),
        ('mercator', 11.0, LatLng(46.01, 7.66)),
        ('vertical-perspective', 11.0, LatLng(45.985, 7.70)),
        ('vertical-perspective', 11.0, LatLng(45.95, 7.62)),
        ('vertical-perspective', 9.0, LatLng(46.05, 7.66)),
        ('vertical-perspective', 5.0, LatLng(47.05, 8.66)),
        ('globe', 11.5, LatLng(45.985, 7.70)),
      ]) {
        controller.camera = controller.camera.copyWith(zoom: zoom);
        final engine = VmapEngine(
          style: VmapStyle.json(
            {
              'version': 8,
              'projection': {'type': projection},
              'sources': const <String, Object?>{},
              'layers': const [
                {
                  'id': 'land',
                  'type': 'background',
                  'paint': {'background-color': '#999999'},
                },
              ],
            },
            hills: VmapHills(
              tiles: 'http://127.0.0.1:${server.port}/{z}/{x}/{y}.png',
              attribution: null,
            ),
          ),
          data: [
            VmapData.json(
              sources: {
                'mine': {
                  'type': 'geojson',
                  'data': {
                    'type': 'Feature',
                    'properties': const <String, Object?>{},
                    'geometry': {
                      'type': 'Point',
                      'coordinates': [place.longitude, place.latitude],
                    },
                  },
                },
              },
              layers: const [
                {
                  'id': 'mine',
                  'type': 'symbol',
                  'source': 'mine',
                  'layout': {
                    'icon-image': 'dot',
                    'icon-allow-overlap': true,
                    'icon-ignore-placement': true,
                  },
                },
              ],
              images: {'dot': VmapImage(dot)},
            ),
          ],

          debugRenderer: GpuMap.withShaders(library, GpuHeap()),
        );
        addTearDown(engine.dispose);
        await tester.pumpWidget(
          RepaintBoundary(
            key: shot,
            child: Vmap(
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
        Offset? label;
        await atRest(tester, engine);
        final box =
            shot.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        await tester.runAsync(() async {
          final image = await box.toImage();
          label = _green((await image.toByteData())!, image.width);
        });
        final marker = tester.getCenter(find.byKey(const ValueKey('marker')));
        expect(controller.engine!.drawingWith, VmapRenderer.gpu);
        expect(label, isNotNull);
        final many = controller.toScreenAll([place]);
        expect((marker - Offset(many[0], many[1])).distance, lessThan(1));
        final world = controller.worldToScreenAll(
          VmapController.toWorldAll([place]),
        );
        expect(world.take(2), many);
        expect(world[2], greaterThan(0));
        final flat = controller.camera;
        expect(
          (marker - label!).distance,
          lessThan(1),
          reason: '$projection $place $flat',
        );
        final read = controller.toLatLng(marker)!;
        expect(read.latitude, closeTo(place.latitude, 2e-4));
        expect(read.longitude, closeTo(place.longitude, 2e-4));
      }
    },
  );

  testWidgets(
    'many places at once lie on the globe where the map is one',
    skip: !hasGpu,
    (tester) async {
      smallScreen(tester);
      final (library, _) = (await tester.runAsync(gpuDevice))!;
      final controller = VmapController(
        const VmapCamera(center: LatLng(40, 100), zoom: 1, pitch: 40),
      );
      addTearDown(controller.dispose);
      final engine = VmapEngine(
        style: VmapStyle.json(const {
          'version': 8,
          'projection': {'type': 'vertical-perspective'},
          'sources': <String, Object?>{},
          'layers': [
            {
              'id': 'land',
              'type': 'background',
              'paint': {'background-color': '#999999'},
            },
          ],
        }),
        debugRenderer: GpuMap.withShaders(library, GpuHeap()),
      );
      addTearDown(engine.dispose);
      await tester.pumpWidget(
        Vmap(controller: controller, engine: engine, attribution: false),
      );
      await atRest(tester, engine);

      const near = LatLng(52, 60), behind = LatLng(10, -80);
      final at = controller.toScreen(near)!;
      expect(controller.toScreen(behind), isNull);
      final drawn = controller.toScreenAll(const [near, behind]);
      expect(drawn[0], closeTo(at.dx, 0.01));
      expect(drawn[1], closeTo(at.dy, 0.01));
      expect(drawn[2], isNaN);
      expect(drawn[3], isNaN);
      final world = controller.worldToScreenAll(
        VmapController.toWorldAll(const [near, behind]),
      );
      expect(world.take(2), drawn.take(2));
      expect(world.skip(3), everyElement(isNaN));
    },
  );
}
