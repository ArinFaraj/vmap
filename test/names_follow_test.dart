@TestOn('vm')
library;

import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:vmap/src/camera/map_camera.dart';
import 'package:vmap/src/engine.dart';
import 'package:vmap/src/options.dart';
import 'package:vmap/src/style/style.dart';

/// One font stack holding the glyph of `A`, ten wide.
const _range = [0x0A, 0x06, 0x1A, 0x04, 0x08, 0x41, 0x38, 0x0A];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => HttpOverrides.global = null);

  test('a tile drawn ahead of its names counts as loading', () async {
    final cache = await Directory.systemTemp.createTemp('vmap-names');
    addTearDown(() => cache.delete(recursive: true));
    final glyphs = Completer<void>();
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen((request) async {
      await glyphs.future;
      request.response.add(_range);
      await request.response.close();
    });

    final engine = VmapEngine(
      style: VmapStyle.json({
        'version': 8,
        'glyphs': 'http://127.0.0.1:${server.port}/{fontstack}/{range}.pbf',
        'sources': {
          'streets': {
            'type': 'geojson',
            'data': {
              'type': 'Feature',
              'properties': <String, Object?>{},
              'geometry': {
                'type': 'LineString',
                'coordinates': [
                  [-60, 0],
                  [60, 0],
                ],
              },
            },
          },
        },
        'layers': [
          {'id': 'streets', 'type': 'line', 'source': 'streets'},
          {
            'id': 'names',
            'type': 'symbol',
            'source': 'streets',
            'layout': {
              'symbol-placement': 'line',
              'text-field': 'A',
              'text-font': ['Test Font'],
            },
          },
        ],
      }),
      rendering: const VmapRenderOptions(renderer: VmapRenderer.canvas),
      network: VmapNetworkOptions(cacheDirectory: cache.path),
    );
    addTearDown(engine.dispose);

    Future<void> frame() async {
      final recorder = ui.PictureRecorder();
      engine.paint(
        ui.Canvas(recorder),
        const ui.Size(256, 256),
        const VmapCamera(center: LatLng(0, 0), zoom: 1),
        devicePixelRatio: 1,
      );
      recorder.endRecording().dispose();
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }

    final clock = Stopwatch()..start();
    while (engine.stats.tilesDrawn == 0) {
      expect(clock.elapsed, lessThan(const Duration(seconds: 10)));
      await frame();
    }
    for (var i = 0; i < 20; i++) {
      await frame();
      expect(engine.stats.tilesLoading, greaterThan(0));
    }

    glyphs.complete();
    while (engine.stats.tilesLoading > 0) {
      expect(clock.elapsed, lessThan(const Duration(seconds: 10)));
      await frame();
    }
  });
}
