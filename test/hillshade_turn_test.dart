@TestOn('vm')
library;

import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/camera/view.dart';
import 'package:vmap/src/options.dart';
import 'package:vmap/src/platform.dart';
import 'package:vmap/src/raster/raster.dart';
import 'package:vmap/src/raster/raster_dem.dart';
import 'package:vmap/src/raster/shade_light.dart';
import 'package:vmap/src/raster/slope_shader.dart';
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

HillshadeLayer _layer(String tiles, [Map<String, Object?> paint = const {}]) =>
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
              'paint': {'resampling': 'nearest', ...paint},
            },
          ],
        }).rasters.single
        as HillshadeLayer;

const _anchor = 'hillshade-illumination-anchor';

/// The hill's cells under light from [direction] with shadows of red
/// [shadow], as a tile alone at zoom 0 is shaded.
Uint8List _lit(double direction, {double shadow = 0}) {
  final ringed = shadeHeights(
    _hill(),
    _size,
    _size,
    true,
    0,
    ShadeLight(
      method: 0,
      intensity: 0.5,
      north: 85.0511287798066,
      south: -85.0511287798066,
      accent: const [0, 0, 0, 1],
      lights: [
        direction * 3.141592653589793 / 180, 45 * 3.141592653589793 / 180, //
        shadow, 0, 0, 1, //
        1, 1, 1, 1, //
      ],
    ),
    sides: _around,
  );
  return Uint8List.fromList([
    for (var y = 1; y <= _size; y++)
      ...ringed.sublist(
        (y * (_size + 2) + 1) * 4,
        (y * (_size + 2) + 1 + _size) * 4,
      ),
  ]);
}

/// Cells of one shade each within four of [cells]: the shader reads the
/// latitude at each pixel, a cell's picture once for the whole cell.
Matcher _near(Uint8List cells) => isA<Uint8List>().having(
  (shown) =>
      [for (var i = 0; i < cells.length; i++) (shown[i] - cells[i]).abs()]
          .reduce(math.max),
  'the most a channel is off by',
  lessThanOrEqualTo(4),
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
  _Map._(this.drawing, this._tiles);

  final ShadedTiles drawing;
  final String _tiles;

  static Future<_Map> of([Map<String, Object?> paint = const {}]) async {
    final image = await imageFromRgba(_hill(), _size, _size);
    final png = (await image.toByteData(format: ui.ImageByteFormat.png))!;
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen(
      (request) => request.response
        ..add(png.buffer.asUint8List())
        ..close(),
    );
    final tiles = 'http://127.0.0.1:${server.port}/{z}/{x}/{y}.png';
    final drawing = RasterDrawing.of(
      _layer(tiles, paint),
      config: const VmapNetworkOptions(userAgent: 'test'),
      onLoaded: () {},
      onError: (e) => throw e,
    ) as ShadedTiles;
    addTearDown(drawing.close);
    return _Map._(drawing, tiles);
  }

  void restyle(Map<String, Object?> paint) =>
      drawing.restyle(_layer(_tiles, paint));

  /// Draws a frame at [bearing], and returns the middle of each cell drawn.
  Future<Uint8List> draw(double bearing, {bool drape = false}) async {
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
      drape: drape,
    );
    final image = await recorder.endRecording().toImage(256, 256);
    final pixels = (await image.toByteData())!.buffer.asUint8List();
    image.dispose();
    const step = 256 ~/ _size;
    return Uint8List.fromList([
      for (var y = 0; y < _size; y++)
        for (var x = 0; x < _size; x++)
          for (var k = 0; k < 4; k++)
            pixels[((y * 256 + x) * step + step ~/ 2 * 257) * 4 + k],
    ]);
  }

  /// Draws at [bearing] until nothing is on its way, and returns the cells.
  Future<Uint8List> settle(double bearing, {bool drape = false}) async {
    for (var i = 0; i < 200; i++) {
      final cells = await draw(bearing, drape: drape);
      if (drawing.drawn.isNotEmpty && drawing.waiting == 0) return cells;
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    fail('the tile never settled');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => SlopeShader.asset = 'shaders/hillshade.frag');
  setUp(() => HttpOverrides.global = null);

  const red = {'hillshade-shadow-color': '#f00'};

  test('the light turns with the screen unless the style says otherwise', () {
    expect(_layer('a').relief.turnsWithScreen, isTrue);
    expect(_layer('a', {_anchor: 'viewport'}).relief.turnsWithScreen, isTrue);
    expect(_layer('a', {_anchor: 'map'}).relief.turnsWithScreen, isFalse);
  });

  group('with the shader', () {
    test('the light follows the bearing within the frame', () async {
      final map = await _Map.of();
      expect(await map.settle(0), _near(_lit(335)));
      final image = map.drawing.drawn.first.image;
      for (final bearing in [10.0, 90.0, 170.0, 0.0]) {
        expect(await map.draw(bearing), _near(_lit(335 + bearing)));
        expect(map.drawing.waiting, 0);
        expect(map.drawing.drawn.first.image, same(image));
      }
    });

    test('a change of paint shows in the next frame', () async {
      final map = await _Map.of();
      await map.settle(0);
      final image = map.drawing.drawn.first.image;
      map.restyle(red);
      expect(await map.draw(0), _near(_lit(335, shadow: 1)));
      map.restyle({'hillshade-illumination-direction': 90});
      expect(await map.draw(0), _near(_lit(90)));
      expect(map.drawing.waiting, 0);
      expect(map.drawing.drawn.first.image, same(image));
    });

    test('light fixed to the ground stays, and needs no shader', () async {
      final map = await _Map.of({_anchor: 'map'});
      await map.settle(0);
      expect(await map.draw(170), _near(_lit(335)));
      expect(map.drawing.waiting, 0);
      expect(map.drawing.drawn.first.shade, isNull);
    });

    test('raised ground is lit again once the map stops', () async {
      final map = await _Map.of();
      await map.settle(0);
      double turned() =>
          map.drawing.drawn.first.shade!.light.lights[0] * 180 / math.pi - 335;
      await map.draw(40, drape: true);
      await map.draw(80, drape: true);
      expect(turned(), closeTo(0, 1e-6));
      expect(map.drawing.waiting, greaterThan(0));
      await map.settle(80, drape: true);
      expect(turned(), closeTo(80, 1e-6));
    });

    test('more lights than the shader takes are shaded without it', () async {
      final map = await _Map.of();
      await map.settle(0);
      map.restyle({
        'hillshade-method': 'multidirectional',
        'hillshade-illumination-direction': [0, 60, 120, 180, 240],
      });
      await map.settle(0);
      expect(map.drawing.drawn.first.shade, isNull);
      map.restyle(const {});
      expect(await map.settle(0), _near(_lit(335)));
      expect(map.drawing.drawn.first.shade, isNotNull);
    });
  });

  group('without the shader', () {
    setUp(() => SlopeShader.off = true);
    tearDown(() => SlopeShader.off = false);

    test('a map loaded turned is lit from its side of the screen', () async {
      final map = await _Map.of();
      expect(await map.settle(170), _near(_lit(335 + 170)));
      expect(map.drawing.drawn.first.shade, isNull);
    });

    test('a map that has turned is lit again once it stops', () async {
      final map = await _Map.of();
      expect(await map.settle(0), _near(_lit(335)));
      for (var bearing = 10.0; bearing <= 170; bearing += 40) {
        expect(await map.draw(bearing), _near(_lit(335)));
        expect(map.drawing.waiting, greaterThan(0));
      }
      expect(await map.settle(170), _near(_lit(335 + 170)));
      expect(await map.settle(0), _near(_lit(335)));
    });

    test('a change of paint shades the loaded tiles again', () async {
      final map = await _Map.of({_anchor: 'map'});
      expect(await map.settle(0), _near(_lit(335)));
      await map.settle(170);
      map.restyle({_anchor: 'map', ...red});
      await map.draw(170);
      expect(map.drawing.waiting, greaterThan(0));
      expect(await map.settle(170), _near(_lit(335, shadow: 1)));
    });

    test(
      'a tile long out of view is shaded again without its slopes',
      () async {
        final map = await _Map.of({_anchor: 'map'});
        await map.settle(0);
        // ignore: invalid_use_of_protected_member
        final held = map.drawing.heldTiles;
        final away = held[-1] = RasterTile()
          ..usedFrame = -ShadedTiles.slopesKept
          ..slopes = Uint8List(2);
        await map.draw(0);
        expect(away.slopes, isNull);
        held.remove(-1);
        expect(held.values.first.slopes, isNotNull);
        held.values.first.slopes = null;
        map.restyle({_anchor: 'map', ...red});
        expect(await map.settle(0), _near(_lit(335, shadow: 1)));
      },
    );
  });

  test('the shader shades every slope as ShadeLight does', () async {
    await SlopeShader.load();
    expect(SlopeShader.ready, isTrue);
    const side = 126, ringed = side + 2;
    final slopes = Uint8List.fromList([
      for (var y = 0; y < ringed; y++)
        for (var x = 0; x < ringed; x++) ...[x * 2, y * 2],
    ]);
    final image = await imageFromRgba(pictureOfSlopes(slopes), ringed, ringed);
    for (final (method, name) in ShadeLight.methods.indexed) {
      for (final intensity in [0.0, 0.2, 0.5, 0.55, 1.0]) {
        for (final (north, south) in [(0.0, 0.0), (72.0, 60.0)]) {
          final light = ShadeLight(
            method: method,
            intensity: intensity,
            north: north,
            south: south,
            accent: const [0.1, 0.2, 0.05, 0.4],
            lights: [
              for (final direction in [300, 30, 170]) ...[
                direction * math.pi / 180, 35 * math.pi / 180, //
                0.1, 0.05, 0.3, 0.8, //
                0.9, 0.8, 0.5, 0.9, //
              ],
            ],
          );
          final recorder = ui.PictureRecorder();
          SlopePainter().draw(
            ui.Canvas(recorder),
            (
              image: image,
              source: const ui.Rect.fromLTWH(1, 1, side * 1.0, side * 1.0),
              target: const ui.Rect.fromLTWH(1, 1, side * 1.0, side * 1.0),
              opacity: 1,
              filter: null,
              smooth: true,
              meanwhile: null,
              shade: null,
            ),
            (light: light, north: north, south: south),
          );
          final drawn = await recorder.endRecording().toImage(ringed, ringed);
          final got = (await drawn.toByteData())!.buffer.asUint8List();
          final want = shadeSlopes(slopes, side, side, light);
          var most = 0;
          for (var y = 1; y <= side; y++) {
            for (
              var i = (y * ringed + 1) * 4;
              i < (y + 1) * ringed * 4 - 4;
              i++
            ) {
              most = math.max(most, (got[i] - want[i]).abs());
            }
          }
          expect(most, lessThanOrEqualTo(2), reason: '$name $intensity $north');
        }
      }
    }
  });
}
