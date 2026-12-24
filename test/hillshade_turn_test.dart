@TestOn('vm')
library;

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/camera/view.dart';
import 'package:vmap/src/options.dart';
import 'package:vmap/src/platform.dart';
import 'package:vmap/src/raster/raster.dart';
import 'package:vmap/src/raster/raster_dem.dart';
import 'package:vmap/src/style/expr.dart';
import 'package:vmap/src/style/raster_style.dart';
import 'package:vmap/src/style/style_model.dart';

const _size = 16;

/// Terrarium heights rising to the east and, half as steeply, to the south.
Uint8List _hill() {
  final pixels = Uint8List(_size * _size * 4);
  for (var y = 0; y < _size; y++) {
    for (var x = 0; x < _size; x++) {
      final metres = 32768 + (2 * x + y) * 1000;
      pixels
        ..[(y * _size + x) * 4] = metres >> 8
        ..[(y * _size + x) * 4 + 1] = metres & 255
        ..[(y * _size + x) * 4 + 3] = 255;
    }
  }
  return pixels;
}

HillshadeLayer _layer(String tiles, [String? anchor]) =>
    StyleSheet.compile({
          'version': 8,
          'sources': {
            'dem': {
              'type': 'raster-dem',
              'encoding': 'terrarium',
              'tiles': [tiles],
              'tileSize': 256,
              'maxzoom': 0,
            },
          },
          'layers': [
            {
              'id': 'shade',
              'type': 'hillshade',
              'source': 'dem',
              'paint': {'hillshade-illumination-anchor': ?anchor},
            },
          ],
        }).rasters.single
        as HillshadeLayer;

/// The hill's picture under light from [direction], as a tile alone at
/// zoom 0 is shaded.
Uint8List _lit(double direction) => shadeHeights(
  _hill(),
  _size,
  _size,
  true,
  ShadeLight(
    method: 0,
    intensity: 0.5,
    zoom: 0,
    north: 85.0511287798066,
    south: -85.0511287798066,
    accent: const [0, 0, 0, 1],
    lights: [
      direction * 3.141592653589793 / 180, 45 * 3.141592653589793 / 180, //
      0, 0, 0, 1, //
      1, 1, 1, 1, //
    ],
  ),
  sides: _around,
);

/// The tile is its own neighbour to the left and right at zoom 0.
final List<Uint8List?> _around = () {
  final hill = _hill();
  Uint8List columns(int first) {
    final out = Uint8List(_size * 8);
    for (var y = 0; y < _size; y++) {
      out.setRange(y * 8, y * 8 + 8, hill, (y * _size + first) * 4);
    }
    return out;
  }

  return [null, null, columns(_size - 2), columns(0)];
}();

class _Map {
  _Map._(this.drawing);

  final ShadedTiles drawing;

  static Future<_Map> of([String? anchor]) async {
    final image = await imageFromRgba(_hill(), _size, _size);
    final png = (await image.toByteData(format: ui.ImageByteFormat.png))!;
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen(
      (request) => request.response
        ..add(png.buffer.asUint8List())
        ..close(),
    );
    final drawing = RasterDrawing.of(
      _layer('http://127.0.0.1:${server.port}/{z}/{x}/{y}.png', anchor),
      config: const VmapNetworkOptions(userAgent: 'test'),
      onLoaded: () {},
      onError: (e) => throw e,
    ) as ShadedTiles;
    addTearDown(drawing.close);
    return _Map._(drawing);
  }

  void draw(double bearing) {
    final recorder = ui.PictureRecorder();
    drawing.paint(
      ui.Canvas(recorder),
      EvalContext()..zoom = 0,
      0,
      ui.Offset.zero,
      const ui.Size(256, 256),
      view: MapView(
        centerX: 0.5,
        centerY: 0.5,
        zoom: -1,
        width: 256,
        height: 256,
        bearing: bearing,
      ),
    );
    recorder.endRecording().dispose();
  }

  /// Draws at [bearing] until nothing is on its way, and returns the
  /// tile's picture.
  Future<Uint8List> settle(double bearing) async {
    for (var i = 0; i < 200; i++) {
      draw(bearing);
      if (drawing.drawn.isNotEmpty && drawing.waiting == 0) return shown;
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    fail('the tile never settled');
  }

  Future<Uint8List> get shown async =>
      Uint8List.sublistView((await imagePixels(drawing.drawn.first.image))!);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => HttpOverrides.global = null);

  test('the light turns with the screen unless the style says otherwise', () {
    expect(_layer('a').relief.turnsWithScreen, isTrue);
    expect(_layer('a', 'viewport').relief.turnsWithScreen, isTrue);
    expect(_layer('a', 'map').relief.turnsWithScreen, isFalse);
  });

  test('a map loaded turned is lit from its side of the screen', () async {
    final map = await _Map.of();
    expect(await map.settle(170), _lit(335 + 170));
  });

  test('a map that has turned is lit again once it stops', () async {
    final map = await _Map.of();
    final before = await map.settle(0);
    expect(before, _lit(335));
    for (var bearing = 10.0; bearing <= 170; bearing += 10) {
      map.draw(bearing);
      expect(map.drawing.waiting, greaterThan(0));
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(await map.shown, before);
    expect(await map.settle(170), _lit(335 + 170));
    expect(await map.settle(0), before);
  });

  test('light fixed to the ground stays, and keeps no slopes', () async {
    final map = await _Map.of('map');
    final before = await map.settle(0);
    map.draw(170);
    expect(map.drawing.waiting, 0);
    expect(await map.settle(170), before);
    expect(
      // ignore: invalid_use_of_protected_member
      map.drawing.heldTiles.values.map((t) => t.slopes),
      everyElement(isNull),
    );
  });
}
