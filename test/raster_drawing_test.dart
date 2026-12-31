@TestOn('vm')
library;

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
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

  test(
    'a picture at an angle is draped where its corners were moved',
    () async {
      final server = await _serve(await _png(8, const ui.Color(0xffff0000)));
      ImageLayer at(double x) => ImageLayer(
        minZoom: 0,
        maxZoom: 24,
        opacity: (_) => 1,
        picture: 'http://127.0.0.1:${server.port}/a.png',
        corners: Float64List.fromList([
          x + 0.1, 0.4, x + 0.2, 0.5, x + 0.1, 0.6, x, 0.5, //
        ]),
      );
      final drawing = _drawing(at(0.2), Completer());
      Future<ui.Rect> settled(double left) async {
        final context = EvalContext()..zoom = 0;
        for (var i = 0; i < 100; i++) {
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
            drape: true,
          );
          recorder.endRecording().dispose();
          for (final piece in drawing.drawn) {
            if ((piece.target.left - left).abs() < 0.1) return piece.target;
          }
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
        fail('nothing is draped at $left');
      }

      final before = await settled(0.2 * 256);
      drawing.restyle(at(0.6));
      final after = await settled(0.6 * 256);
      expect(after.size.width, closeTo(before.width, 0.1));
      expect(after.top, closeTo(before.top, 0.1));
    },
  );

  test('pictures move with a map that moves, and lie on whole pixels at rest '
      'only where they can', () async {
    final server = await _serve(await _png(256, const ui.Color(0xffff0000)));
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
        fadeMs: 0,
      ),
      loaded,
    );
    await _paintUntilLoaded(drawing, loaded);

    /// Where the tile lies with the middle of the map [east] pixels off that
    /// of the tile, against where a map without rounding has it.
    double off(double east, {double pitch = 0}) {
      final view = MapView(
        centerX: 0.5 + east / 256,
        centerY: 0.5,
        zoom: -1,
        width: 256,
        height: 256,
        pitch: pitch,
      );
      final recorder = ui.PictureRecorder();
      drawing.paint(
        ui.Canvas(recorder),
        EvalContext()..zoom = 0,
        0,
        ui.Offset(east, 0),
        const ui.Size(256, 256),
        view: view,
        drape: true,
      );
      recorder.endRecording().dispose();
      return drawing.drawn.first.target.left + east;
    }

    off(0);
    for (var step = 1; step < 20; step++) {
      expect(off(step * 0.3), closeTo(0, 1e-9), reason: 'step $step');
    }
    // A frame without a move is no stop yet.
    expect((drawing as TileDrawing).fading, isTrue);
    expect(off(5.7), closeTo(0, 1e-9));
    expect(drawing.fading, isTrue);
    // It stopped at 5.7: a little later it lies on pixel 6.
    await Future<void>.delayed(const Duration(milliseconds: 250));
    expect(off(5.7), closeTo(-0.3, 1e-9));
    off(5.7);
    expect(drawing.fading, isFalse);
    // Tilted no pixel of a tile is one of the screen.
    expect(off(5.7, pitch: 50), closeTo(0, 1e-9));
  });

  test('a tile that loaded after it had failed rests no more', () {
    final tile = RasterTile()
      ..failedAtMs = 100
      ..failures = 1;
    expect(tile.resting(200), isTrue);
    tile.failures = 0;
    expect(tile.resting(200), isFalse);
  });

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

  test('tiles found ahead of the turn of their layer are laid once', () async {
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
        fadeMs: 0,
      ),
      loaded,
    );
    await _paintUntilLoaded(drawing, loaded);
    final view = MapView(
      centerX: 0.5,
      centerY: 0.5,
      zoom: -1,
      width: 256,
      height: 256,
    );
    const size = ui.Size(256, 256);
    final context = EvalContext()..zoom = 0;
    Future<List<int>> paint() async {
      final recorder = ui.PictureRecorder();
      drawing.paint(
        ui.Canvas(recorder),
        context,
        0,
        ui.Offset.zero,
        size,
        view: view,
      );
      final image = await recorder.endRecording().toImage(256, 256);
      return (await image.toByteData())!.buffer.asUint8List();
    }

    final plain = await paint();
    expect(plain.any((v) => v != 0), isTrue);
    drawing.gather(context, 0, ui.Offset.zero, size, view: view, standing: 40);
    final found = [...drawing.drawn];
    expect(found, isNotEmpty);
    expect(await paint(), plain);
    expect(drawing.drawn, found);
    expect(await paint(), plain, reason: 'and finds its own again');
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
      Future<List<ui.Image>> drawn(int zoom, int tiles) async {
        final size = 256.0 * (1 << zoom) - 2;
        for (var i = 0; i < 100; i++) {
          final recorder = ui.PictureRecorder();
          drawing.paint(
            ui.Canvas(recorder),
            EvalContext()..zoom = zoom.toDouble(),
            zoom.toDouble(),
            const ui.Offset(1, 1),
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
          final images = [for (final p in drawing.drawn) p.image];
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
      expect(five.take(4), unorderedEquals(four));
      onGpu[five.last] = true;
      expect(await drawn(0, 1), [five.last]);
    },
  );

  test('hills are shaded once with all the tiles around them', () async {
    final server = await _serve(await _png(16, const ui.Color(0xFF800000)));
    final drawing = _drawing(
      HillshadeLayer(
        minZoom: 0,
        maxZoom: 24,
        opacity: (_) => 1,
        tileJsonUrl: null,
        tiles: 'http://127.0.0.1:${server.port}/{z}/{x}/{y}.png',
        tileSize: 256,
        sourceMaxZoom: 4,
        relief: ReliefPaint(
          terrarium: true,
          exaggeration: (_) => 0.5,
          shadow: (_) => '#000000',
          highlight: (_) => '#ffffff',
          direction: 335,
        ),
      ),
      Completer<void>(),
    ) as ShadedTiles;
    const side = 1024.0;
    final view = MapView(
      centerX: 0.5,
      centerY: 0.5,
      zoom: 2,
      width: side,
      height: side,
    );
    var shown = 0;
    for (var i = 0; i < 400; i++) {
      final recorder = ui.PictureRecorder();
      drawing.paint(
        ui.Canvas(recorder),
        EvalContext()..zoom = 3,
        3,
        const ui.Offset(512, 512),
        const ui.Size(side, side),
        view: view,
      );
      recorder.endRecording().dispose();
      shown = drawing.drawn.length;
      if (shown >= 16 && drawing.waiting == 0) break;
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(drawing.waiting, 0);
    expect(shown, greaterThanOrEqualTo(16));
    expect(drawing.shadings, inInclusiveRange(shown, shown * 1.8));
  });

  test('hills of a single pixel are none, and not asked for again', () async {
    final png = await _png(1, const ui.Color(0xFF800000));
    var asked = 0;
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) {
      asked++;
      request.response
        ..add(png)
        ..close();
    });
    addTearDown(() => server.close(force: true));
    final errors = <Object>[];
    final drawing = RasterDrawing.of(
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
      config: const VmapNetworkOptions(userAgent: 'test'),
      onLoaded: () {},
      onError: errors.add,
    );
    addTearDown(drawing.close);
    await _paintUntilLoaded(drawing, Completer());
    expect(asked, 1);
    expect(errors, isEmpty);
    expect((drawing as TileDrawing).waiting, 0);
  });

  test('short of memory, pictures not on the screen are let go', () async {
    final server = await _serve(await _png(16, const ui.Color(0xFF3366CC)));
    final drawing = _drawing(
      PictureTileLayer(
        minZoom: 0,
        maxZoom: 24,
        opacity: (_) => 1,
        tileJsonUrl: null,
        tiles: 'http://127.0.0.1:${server.port}/{z}/{x}/{y}.png',
        tileSize: 256,
        sourceMaxZoom: 14,
        fadeMs: 0,
      ),
      Completer<void>(),
    );
    Future<ui.Image> shownAt(double centerX) async {
      final view = MapView(
        centerX: centerX,
        centerY: 0.35,
        zoom: 9,
        width: 100,
        height: 100,
      );
      while (true) {
        final recorder = ui.PictureRecorder();
        drawing.paint(
          ui.Canvas(recorder),
          EvalContext()..zoom = 9,
          10,
          ui.Offset(view.center.x - 50, view.center.y - 50),
          const ui.Size(100, 100),
          view: view,
        );
        recorder.endRecording().dispose();
        if (drawing.drawn.isNotEmpty && (drawing as TileDrawing).waiting == 0) {
          return drawing.drawn.first.image;
        }
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    }

    final left = await shownAt(0.3), seen = await shownAt(0.7);
    expect(left.debugDisposed, isFalse);
    drawing.trimMemory();
    expect(left.debugDisposed, isTrue);
    expect(seen.debugDisposed, isFalse);
  });

  test('coarser hills are asked for ahead of a camera that rises', () async {
    final png = await _png(16, const ui.Color(0xFF800000));
    final asked = <int>{};
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) {
      asked.add(int.parse(request.uri.pathSegments.first));
      request.response
        ..add(png)
        ..close();
    });
    addTearDown(() => server.close(force: true));
    MapView at(double zoom) => MapView(
      centerX: 0.52,
      centerY: 0.35,
      zoom: zoom,
      width: 256,
      height: 256,
    );
    final view = at(10);
    Future<Set<int>> zooms(double? soon) async {
      asked.clear();
      final drawing = _drawing(
        HillshadeLayer(
          minZoom: 0,
          maxZoom: 24,
          opacity: (_) => 1,
          tileJsonUrl: null,
          tiles: 'http://127.0.0.1:${server.port}/{z}/{x}/{y}.png',
          tileSize: 256,
          sourceMaxZoom: 14,
          relief: ReliefPaint(
            terrarium: true,
            exaggeration: (_) => 0.5,
            shadow: (_) => '#000000',
            highlight: (_) => '#ffffff',
            direction: 335,
          ),
        ),
        Completer<void>(),
      );
      for (var i = 0; i < 15; i++) {
        final recorder = ui.PictureRecorder();
        drawing.paint(
          ui.Canvas(recorder),
          EvalContext()..zoom = 10,
          11,
          ui.Offset(view.center.x - 128, view.center.y - 128),
          const ui.Size(256, 256),
          view: view,
          soon: soon == null ? null : at(soon),
        );
        recorder.endRecording().dispose();
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      return {...asked};
    }

    expect(await zooms(null), {11});
    expect(await zooms(10.4), {11});
    expect(await zooms(9), {4, 7, 11});
  });

  test('sharp hills stay until the coarser tile over them is there', () async {
    final png = await _png(16, const ui.Color(0xFF800000));
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) {
      if (request.uri.pathSegments.first == '2') return;
      request.response
        ..add(png)
        ..close();
    });
    addTearDown(() => server.close(force: true));
    final drawing = _drawing(
      HillshadeLayer(
        minZoom: 0,
        maxZoom: 24,
        opacity: (_) => 1,
        tileJsonUrl: null,
        tiles: 'http://127.0.0.1:${server.port}/{z}/{x}/{y}.png',
        tileSize: 256,
        sourceMaxZoom: 3,
        relief: ReliefPaint(
          terrarium: true,
          exaggeration: (_) => 0.5,
          shadow: (_) => '#000000',
          highlight: (_) => '#ffffff',
          direction: 335,
        ),
      ),
      Completer<void>(),
    );
    Future<List<ui.Rect>> drawn(int zoom, double size) async {
      final world = 256.0 * (1 << zoom);
      for (var i = 0; i < 10; i++) {
        final recorder = ui.PictureRecorder();
        drawing.paint(
          ui.Canvas(recorder),
          EvalContext()..zoom = zoom.toDouble(),
          zoom.toDouble(),
          ui.Offset(world / 4 - size / 2, world / 4 - size / 2),
          ui.Size(size, size),
          view: MapView(
            centerX: 0.25,
            centerY: 0.25,
            zoom: zoom - 1,
            width: size,
            height: size,
          ),
        );
        recorder.endRecording().dispose();
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      return [for (final p in drawing.drawn) p.target];
    }

    expect(await drawn(0, 100), hasLength(1));
    expect(await drawn(3, 100), hasLength(4));
    final pieces = await drawn(2, 500);
    expect(pieces.where((r) => r.width == 128), hasLength(16));
    var area = 0.0;
    for (final (i, a) in pieces.indexed) {
      area += a.width * a.height;
      for (final b in pieces.skip(i + 1)) {
        expect(a.deflate(1).overlaps(b.deflate(1)), isFalse);
      }
    }
    expect(area, 4 * 256 * 256);
  });
}
