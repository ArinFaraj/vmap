@Tags(['gpu'])
library;

import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/gpu/gpu_buffers.dart';
import 'package:vmap/src/gpu/gpu_map.dart';
import 'package:vmap/vmap.dart';

import 'support/gpu.dart';

const _middle = LatLng(45.98, 7.66);

List<double> _at(double east, double north) => [
  _middle.longitude + east / 77000,
  _middle.latitude + north / 111000,
];

/// Heights in Terrarium's encoding, the same in every tile: ridges.
Future<Uint8List> _ridges() async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  final paint = ui.Paint()..isAntiAlias = false;
  for (var x = 0; x < 256; x += 2) {
    final v = 32768 + (x % 64 - 32).abs() * 12;
    canvas.drawRect(
      ui.Rect.fromLTWH(x * 1.0, 0, 2, 256),
      paint..color = ui.Color.fromARGB(255, v ~/ 256, v % 256, 0),
    );
  }
  final image = await recorder.endRecording().toImage(256, 256);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  return data!.buffer.asUint8List();
}

void main() {
  testWidgets(
    'buildings look the same where one pass may not hold them all',
    skip: !hasGpu,
    (tester) async {
      HttpOverrides.global = null;
      final (server, library) = (await tester.runAsync(() async {
        final ridges = await _ridges();
        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        server.listen((request) {
          request.response
            ..persistentConnection = false
            ..add(ridges)
            ..close();
        });
        return (server, (await gpuDevice()).$1);
      }))!;
      addTearDown(() => server.close(force: true));

      Future<(ByteData, double)> picture(
        String projection,
        double opacity,
        double bearing, {
        required bool hills,
        int? passBytes,
      }) async {
        final controller = VmapController(
          VmapCamera(center: _middle, zoom: 14.4, pitch: 60, bearing: bearing),
        );
        final gpu = GpuMap.withShaders(library, GpuHeap());
        if (passBytes != null) gpu.debugPassBytes = passBytes;
        final engine = VmapEngine(
          style: VmapStyle.json({
            'version': 8,
            'projection': {'type': projection},
            'sources': {
              if (hills)
                'dem': {
                  'type': 'raster-dem',
                  'tiles': ['http://127.0.0.1:${server.port}/{z}/{x}/{y}.png'],
                  'encoding': 'terrarium',
                  'tileSize': 256,
                },
              'mine': {
                'type': 'geojson',
                'data': {
                  'type': 'FeatureCollection',
                  'features': [
                    for (var i = 0; i < 400; i++)
                      {
                        'type': 'Feature',
                        'properties': {
                          'color': ['#e0a040', '#4080e0', '#50b060'][i % 3],
                          'height': 100 + i * 37 % 200,
                        },
                        'geometry': {
                          'type': 'Polygon',
                          'coordinates': [
                            [
                              for (var a = 0; a <= 200; a++)
                                _at(
                                  -4000 +
                                      (i % 20) * 400 +
                                      90 * math.cos(a % 200 * math.pi / 100),
                                  -4000 +
                                      (i ~/ 20) * 400 +
                                      90 * math.sin(a % 200 * math.pi / 100),
                                ),
                            ],
                          ],
                        },
                      },
                  ],
                },
              },
            },
            if (hills) 'terrain': const {'source': 'dem'},
            'layers': [
              const {
                'id': 'land',
                'type': 'background',
                'paint': {'background-color': '#dfe8d8'},
              },
              {
                'id': 'towers',
                'type': 'fill-extrusion',
                'source': 'mine',
                'paint': {
                  'fill-extrusion-height': ['get', 'height'],
                  'fill-extrusion-color': ['get', 'color'],
                  'fill-extrusion-opacity': opacity,
                },
              },
            ],
          }),
          debugRenderer: gpu,
        );
        final shot = GlobalKey();
        await tester.pumpWidget(
          RepaintBoundary(
            key: shot,
            child: Vmap(
              key: UniqueKey(),
              controller: controller,
              engine: engine,
              attribution: false,
            ),
          ),
        );
        for (var i = 0; i < 40; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 30)),
          );
          await tester.pump(const Duration(milliseconds: 50));
        }
        expect(engine.drawingWith, VmapRenderer.gpu);
        final most = gpu.debugMostBytes;
        final box =
            shot.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final pixels = (await tester.runAsync(
          () async => (await (await box.toImage()).toByteData())!,
        ))!;
        await tester.pumpWidget(const SizedBox());
        engine.dispose();
        controller.dispose();
        return (pixels, most);
      }

      for (final (projection, opacity, bearing, hills) in const [
        ('mercator', 0.6, 20.0, true),
        ('mercator', 1.0, 160.0, true),
        ('vertical-perspective', 0.6, 250.0, true),
        ('mercator', 1.0, 340.0, false),
        ('mercator', 0.6, 100.0, false),
      ]) {
        final how = '$projection $opacity $bearing ${hills ? 'hills' : ''}';
        final (whole, most) = await picture(
          projection,
          opacity,
          bearing,
          hills: hills,
        );
        // Enough for the ground, and a part of the buildings.
        // The globe takes more tiles, which are coarser past half the limit.
        final limit = switch (projection) {
          _ when !hills => 8 << 20,
          'mercator' => 20 << 20,
          _ => 72 << 20,
        };
        expect(most, greaterThan(limit * 1.15), reason: how);
        final (parts, least) = await picture(
          projection,
          opacity,
          bearing,
          hills: hills,
          passBytes: limit,
        );
        expect(least, lessThanOrEqualTo(limit), reason: how);
        var off = 0;
        for (var i = 0; i < whole.lengthInBytes; i++) {
          if ((whole.getUint8(i) - parts.getUint8(i)).abs() > 8) off++;
        }
        expect(off / whole.lengthInBytes, lessThan(0.001), reason: how);
        expect(whole.buffer.asUint32List().toSet().length, greaterThan(20));
      }
    },
  );
}
