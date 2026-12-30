@Tags(['gpu'])
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/engine.dart' show VmapEngineGround;
import 'package:vmap/src/gpu/gpu_buffers.dart';
import 'package:vmap/src/gpu/gpu_map.dart';
import 'package:vmap/vmap.dart';

import 'support/globe_edge.dart';
import 'support/gpu.dart';

const _size = ui.Size(480, 400);

VmapCamera _at(double zoom) =>
    VmapCamera(center: const LatLng(35, 45), zoom: zoom, pitch: 70);

/// The built in style with no tiles, so all ground is one colour.
Future<HttpServer> _noTiles() async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  server.listen((request) async {
    if (request.uri.path == '/planet') {
      request.response.write(
        jsonEncode({
          'tilejson': '3.0.0',
          'tiles': ['http://127.0.0.1:${server.port}/{z}/{x}/{y}.pbf'],
          'maxzoom': 14,
        }),
      );
    } else {
      request.response.statusCode = HttpStatus.notFound;
    }
    await request.response.close();
  });
  return server;
}

void main() {
  for (final hills in [false, true]) {
    testWidgets(
      'between globe and flat map the air lies along the ground'
      '${hills ? ' with hills' : ''}, and nothing shows through',
      skip: !hasGpu,
      (tester) => tester.runAsync(() async {
        HttpOverrides.global = null;
        final server = await _noTiles();
        final from = 'http://127.0.0.1:${server.port}';
        final (library, _) = await gpuDevice();
        final engine = VmapEngine(
          style: VmapStyle.builtIn(
            palette: VmapPalette.dark,
            tileJsonUrl: '$from/planet',
            hills: hills ? VmapHills(tiles: '$from/{z}/{x}/{y}.png') : null,
          ),
          debugRenderer: GpuMap.withShaders(library, GpuHeap()),
        );
        Future<ByteData> draw(VmapCamera camera, ui.Color page) async {
          late ui.Image image;
          for (var i = 0; i < 12; i++) {
            final recorder = ui.PictureRecorder();
            final canvas = ui.Canvas(recorder)
              ..drawColor(page, ui.BlendMode.src);
            engine.paint(canvas, _size, camera, devicePixelRatio: 1);
            final picture = recorder.endRecording();
            image = await picture.toImage(480, 400);
            picture.dispose();
            await gpuFinished();
            await Future<void>.delayed(const Duration(milliseconds: 20));
            if (i < 11) image.dispose();
          }
          final data = (await image.toByteData())!;
          image.dispose();
          return data;
        }

        while (!engine.styleLoaded) {
          await draw(_at(5), const ui.Color(0xFF000000));
        }
        for (final zoom in [4.8, 5.1, 5.3, 5.5, 5.9, 6.2, 6.4]) {
          final camera = _at(zoom);
          final black = await draw(camera, const ui.Color(0xFF000000));
          final white = await draw(camera, const ui.Color(0xFFFFFFFF));
          final view = engine.groundOf(camera, _size).view;
          expect(view.globeness, greaterThan(0));
          for (final x in [40, 240, 440]) {
            var most = 0, brightest = 0;
            for (var y = 0; y < 400; y++) {
              final at = (y * 480 + x) * 4;
              var sum = 0;
              for (var c = 0; c < 3; c++) {
                final a = black.getUint8(at + c), b = white.getUint8(at + c);
                expect(
                  (a - b).abs(),
                  lessThan(4),
                  reason: 'the page shows at zoom $zoom, $x, $y',
                );
                sum += a;
              }
              if (sum > most) {
                most = sum;
                brightest = y;
              }
            }
            if (zoom > 5.5) continue;
            final edge = view.globeness < 1
                ? edgeRow(view, x.toDouble())
                : null;
            if (edge != null) {
              expect(brightest, closeTo(edge, 6), reason: 'zoom $zoom, $x');
            }
          }
        }
        engine.dispose();
        await server.close(force: true);
      }),
    );
  }
}
