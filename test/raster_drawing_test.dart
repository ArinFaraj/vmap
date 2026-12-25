@TestOn('vm')
library;

import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/camera/view.dart';
import 'package:vmap/src/net/net.dart';
import 'package:vmap/src/style/expr.dart';
import 'package:vmap/src/options.dart';
import 'package:vmap/src/raster/raster.dart';
import 'package:vmap/src/raster/raster_dem.dart';
import 'package:vmap/src/render/map_renderer.dart' show onGpu;
import 'package:vmap/src/style/raster_style.dart';

import 'support/files.dart';

/// A PNG of [size] pixels filled with [color].
Future<List<int>> _png(int size, ui.Color color) async {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawColor(color, ui.BlendMode.src);
  final image = await recorder.endRecording().toImage(size, size);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data!.buffer.asUint8List();
}

Future<HttpServer> _serve(List<int> body) async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  server.listen((request) {
    request.response
      ..add(body)
      ..close();
  });
  addTearDown(() => server.close(force: true));
  return server;
}

/// Paints [drawing] over the world at zoom 0 until it has loaded, and
/// returns how many times it said so.
Future<int> _paintUntilLoaded(
  RasterDrawing drawing,
  Completer<void> loaded,
) async {
  final context = EvalContext()..zoom = 0;
  for (var i = 0; i < 50 && !loaded.isCompleted; i++) {
    final recorder = ui.PictureRecorder();
    drawing.paint(
      ui.Canvas(recorder),
      context,
      0,
      ui.Offset.zero,
      const ui.Size(256, 256),
      view: MapView(
        centerX: 0.5,
        centerY: 0.5,
        zoom: -1,
        width: 256,
        height: 256,
      ),
    );
    recorder.endRecording().dispose();
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
  return loaded.isCompleted ? 1 : 0;
}

RasterDrawing _drawing(
  RasterLayer layer,
  Completer<void> loaded, {
  String? cacheDirectory,
}) {
  final drawing = RasterDrawing.of(
    layer,
    config: VmapNetworkOptions(
      userAgent: 'test',
      cacheDirectory: cacheDirectory,
    ),
    onLoaded: () {
      if (!loaded.isCompleted) loaded.complete();
    },
  );
  addTearDown(drawing.close);
  return drawing;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => HttpOverrides.global = null);

  test('each kind of raster layer gets its own drawing', () {
    Object? opacity(EvalContext _) => 1;
    RasterDrawing of(RasterLayer layer) => _drawing(layer, Completer());
    final tiled = PictureTileLayer(
      minZoom: 0,
      maxZoom: 24,
      opacity: opacity,
      tileJsonUrl: null,
      tiles: null,
      tileSize: 256,
      sourceMaxZoom: 0,
    );
    expect(of(tiled), isA<PictureTiles>());
    expect(
      of(
        HillshadeLayer(
          minZoom: 0,
          maxZoom: 24,
          opacity: opacity,
          tileJsonUrl: null,
          tiles: null,
          tileSize: 256,
          sourceMaxZoom: 0,
          relief: ReliefPaint(
            terrarium: true,
            exaggeration: opacity,
            shadow: opacity,
            highlight: opacity,
            direction: 335,
          ),
        ),
      ),
      isA<ShadedTiles>(),
    );
  });

  test('a picture tile is fetched and drawn', () async {
    final server = await _serve(await _png(256, const ui.Color(0xFF3366CC)));
    final loaded = Completer<void>();
    final drawing = _drawing(
      PictureTileLayer(
        minZoom: 0,
        maxZoom: 24,
        opacity: (_) => 1,
        tileJsonUrl: null,
        tiles: 'http://127.0.0.1:${server.port}/{z}/{x}/{y}.png',
        tileSize: 256,
        sourceMaxZoom: 0,
      ),
      loaded,
    );
    expect(await _paintUntilLoaded(drawing, loaded), 1);
  });

  test('a layer whose TileJSON failed reads it again', () async {
    var asked = 0;
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen((request) {
      if (asked++ == 0) {
        request.response.statusCode = 503;
      } else {
        request.response.write('{"tiles":["http://127.0.0.1:1/{z}/{x}/{y}"]}');
      }
      request.response.close();
    });
    final errors = <Object>[];
    final loaded = Completer<void>();
    final drawing = RasterDrawing.of(
      PictureTileLayer(
        minZoom: 0,
        maxZoom: 24,
        opacity: (_) => 1,
        tileJsonUrl: 'http://127.0.0.1:${server.port}/tiles.json',
        tiles: null,
        tileSize: 256,
        sourceMaxZoom: 0,
      ),
      config: const VmapNetworkOptions(userAgent: 'test'),
      onLoaded: () {
        if (!loaded.isCompleted) loaded.complete();
      },
      onError: errors.add,
      rest: (_) => const Duration(milliseconds: 50),
    );
    addTearDown(drawing.close);

    await loaded.future.timeout(const Duration(seconds: 5));
    expect(asked, 2);
    expect(errors, [isA<HttpFailure>()]);
  });

  test('a picture tile that cannot be read on disk is fetched again', () async {
    final png = await _png(256, const ui.Color(0xFF3366CC));
    final server = await _serve(png);
    final cache = Directory.systemTemp.createTempSync('vmap_raster_test');
    addTearDown(() => cache.deleteSync(recursive: true));
    final template = 'http://127.0.0.1:${server.port}/{z}/{x}/{y}.png';
    final kept = File('${cache.path}/raster-${cacheKey(template)}/0/0/0')
      ..createSync(recursive: true)
      ..writeAsStringSync('<!DOCTYPE html><html>Sign in to this network');
    final loaded = Completer<void>();
    final drawing = _drawing(
      PictureTileLayer(
        minZoom: 0,
        maxZoom: 24,
        opacity: (_) => 1,
        tileJsonUrl: null,
        tiles: template,
        tileSize: 256,
        sourceMaxZoom: 0,
      ),
      loaded,
      cacheDirectory: cache.path,
    );
    expect(await _paintUntilLoaded(drawing, loaded), 1);
    await holds(kept, png);
  });

  test('a tile of heights is fetched and shaded', () async {
    final server = await _serve(await _png(16, const ui.Color(0xFF800000)));
    final loaded = Completer<void>();
    final drawing = _drawing(
      HillshadeLayer(
        minZoom: 0,
        maxZoom: 24,
        opacity: (_) => 1,
        tileJsonUrl: null,
        tiles: 'http://127.0.0.1:${server.port}/{z}/{x}/{y}.png',
        tileSize: 256,
        sourceMaxZoom: 0,
        relief: ReliefPaint(
          terrarium: true,
          exaggeration: (_) => 0.5,
          shadow: (_) => '#000000',
          highlight: (_) => '#ffffff',
          direction: 335,
        ),
      ),
      loaded,
    );
    expect(await _paintUntilLoaded(drawing, loaded), 1);
  });

  test(
    'a tile the GPU has not got yet is drawn from the four under it',
    () async {
      final server = await _serve(await _png(16, const ui.Color(0xFF800000)));
      final drawing = _drawing(
        PictureTileLayer(
          minZoom: 0,
          maxZoom: 24,
          opacity: (_) => 1,
          tileJsonUrl: null,
          tiles: 'http://127.0.0.1:${server.port}/{z}/{x}/{y}.png',
          tileSize: 256,
          sourceMaxZoom: 1,
          fadeMs: 0,
        ),
        Completer<void>(),
      );
      Future<Set<ui.Image>> drawn(int zoom, int tiles) async {
        final size = 256.0 * (1 << zoom);
        for (var i = 0; i < 100; i++) {
          final recorder = ui.PictureRecorder();
          drawing.paint(
            ui.Canvas(recorder),
            EvalContext()..zoom = zoom.toDouble(),
            zoom.toDouble(),
            ui.Offset.zero,
            ui.Size(size, size),
            view: MapView(
              centerX: 0.5,
              centerY: 0.5,
              zoom: zoom - 1,
              width: size,
              height: size,
            ),
            drape: true,
          );
          recorder.endRecording().dispose();
          final images = {for (final p in drawing.drawn) p.image};
          if (images.length >= tiles) return images;
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
        fail('only ${drawing.drawn.length} tiles drawn');
      }

      final four = await drawn(1, 4);
      for (final image in four) {
        onGpu[image] = true;
      }
      final five = await drawn(0, 5);
      expect(five, containsAll(four));
      onGpu[five.difference(four).single] = true;
      expect(await drawn(0, 1), five.difference(four));
    },
  );
}
