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

/// A tile of heights a hundred metres high all over.
Future<Uint8List> _plateau() async {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder)
      .drawColor(const ui.Color.fromARGB(255, 128, 100, 0), ui.BlendMode.src);
  final image = await recorder.endRecording().toImage(256, 256);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  return data!.buffer.asUint8List();
}

/// The built in style with no tiles, so all ground is one colour.
Future<HttpServer> _noTiles() async {
  final plateau = await _plateau();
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
    } else if (request.uri.path.endsWith('.png')) {
      request.response.add(plateau);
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

  testWidgets(
    'ground that rises again past the edge stays hidden with hills too',
    skip: !hasGpu,
    (tester) => tester.runAsync(() async {
      HttpOverrides.global = null;
      final server = await _noTiles();
      final from = 'http://127.0.0.1:${server.port}';
      final (library, _) = await gpuDevice();
      const size = ui.Size(1550, 1074);
      const camera = VmapCamera(
        center: LatLng(45.5, 8.5),
        zoom: 5.6,
        pitch: 60,
      );
      Future<(ByteData, List<double>)> draw(VmapHills? hills) async {
        final engine = VmapEngine(
          style: VmapStyle.builtIn(tileJsonUrl: '$from/planet', hills: hills),
          debugRenderer: GpuMap.withShaders(library, GpuHeap()),
        );
        ui.Picture paint() {
          final recorder = ui.PictureRecorder();
          engine.paint(ui.Canvas(recorder), size, camera, devicePixelRatio: 1);
          return recorder.endRecording();
        }

        final stats = engine.stats, clock = Stopwatch()..start();
        for (var still = 0; still < 10;) {
          expect(clock.elapsed, lessThan(const Duration(seconds: 60)));
          paint().dispose();
          await gpuFinished();
          await Future<void>.delayed(const Duration(milliseconds: 20));
          final done =
              engine.styleLoaded &&
              !stats.busy &&
              !stats.preparing &&
              stats.tilesLoading == 0 &&
              stats.resourcesLoading == 0;
          still = done ? still + 1 : 0;
        }
        final picture = paint();
        final image = await picture.toImage(1550, 1074);
        picture.dispose();
        final data = (await image.toByteData())!;
        image.dispose();
        final view = engine.groundOf(camera, size).view;
        expect(view.isRaised, hills != null);
        final edges = [for (final x in _columns) edgeRow(view, x.toDouble())];
        engine.dispose();
        return (data, edges);
      }

      final (flat, _) = await draw(null);
      final (raised, edges) = await draw(
        VmapHills(tiles: '$from/{z}/{x}/{y}.png'),
      );
      for (final (i, x) in _columns.indexed) {
        for (var y = 0; y < edges[i] - 4; y++) {
          for (var c = 0; c < 3; c++) {
            final at = (y * 1550 + x) * 4 + c;
            expect(
              raised.getUint8(at),
              closeTo(flat.getUint8(at), 12),
              reason: '$x, $y with the edge at ${edges[i]}',
            );
          }
        }
      }
      await server.close(force: true);
    }),
  );

  testWidgets(
    'haze leaves the sky its colours high up, flat and just before',
    skip: !hasGpu,
    (tester) => tester.runAsync(() async {
      HttpOverrides.global = null;
      final server = await _noTiles();
      final (library, _) = await gpuDevice();
      final engine = VmapEngine(
        style: VmapStyle.builtIn(
          tileJsonUrl: 'http://127.0.0.1:${server.port}/planet',
        ),
        debugRenderer: GpuMap.withShaders(library, GpuHeap()),
      );
      Future<List<int>> column(double zoom) async {
        late ui.Image image;
        for (var i = 0; i < 12; i++) {
          final recorder = ui.PictureRecorder();
          engine.paint(
            ui.Canvas(recorder),
            _size,
            VmapCamera(center: const LatLng(35, 45), zoom: zoom, pitch: 80),
            devicePixelRatio: 1,
          );
          final picture = recorder.endRecording();
          image = await picture.toImage(480, 400);
          picture.dispose();
          await gpuFinished();
          await Future<void>.delayed(const Duration(milliseconds: 20));
          if (i < 11) image.dispose();
        }
        final data = (await image.toByteData())!;
        image.dispose();
        return [
          for (var y = 0; y < 100; y++) data.getUint8((y * 480 + 240) * 4),
        ];
      }

      while (!engine.styleLoaded) {
        await column(7);
      }
      final flat = await column(6.51), before = await column(6.49);
      expect(flat.first, lessThan(flat.last - 40));
      for (var y = 0; y < 100; y++) {
        if (y > 0) expect(flat[y] - flat[y - 1], inInclusiveRange(-3, 6));
        expect(before[y], closeTo(flat[y], 12), reason: 'row $y');
      }
      engine.dispose();
      await server.close(force: true);
    }),
  );
}

const _columns = [30, 200, 400, 600, 775, 950, 1150, 1350, 1520];
