import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/camera/view.dart';
import 'package:vmap/src/style/hills.dart';
import 'package:vmap/src/style/palette.dart';
import 'package:vmap/src/style/raster_style.dart';
import 'package:vmap/src/style/sign_shapes.dart';
import 'package:vmap/src/style/style.dart';
import 'package:vmap/src/style/style_model.dart';

void main() {
  Map<Object?, Object?> sources(VmapStyle style) =>
      style.document!['sources']! as Map;

  test('the built in styles ask only their tiles for anything', () {
    for (final style in [VmapStyle.light, VmapStyle.dark]) {
      expect(sources(style), {
        'openmaptiles': {
          'type': 'vector',
          'url': 'https://tiles.openfreemap.org/planet',
        },
      });
      expect(style.document, isNot(contains('terrain')));
      expect(style.document!['sprite'], builtInSigns);
      expect(style.document, isNot(contains('glyphs')));
    }
  });

  test('hills come from the source the app names', () {
    const hills = VmapHills(
      tiles: 'https://heights.example/{z}/{x}/{y}.webp',
      heights: VmapHeights.mapbox,
      tileSize: 256,
      maxZoom: 9,
      attribution: 'Heights',
    );
    const style = VmapStyle.builtIn(hills: hills);
    expect(style, isNot(VmapStyle.light));
    expect(sources(style)['heights'], {
      'type': 'raster-dem',
      'tiles': ['https://heights.example/{z}/{x}/{y}.webp'],
      'encoding': 'mapbox',
      'tileSize': 256,
      'maxzoom': 9,
      'attribution': 'Heights',
    });
    final sheet = StyleSheet.compile(style.document!);
    expect(sheet.terrain, isA<TerrainLayer>());
    expect(sheet.attributions, ['Heights']);
    final flat = StyleSheet.compile(
      const VmapStyle.builtIn(hills: VmapHills(raised: false)).document!,
    );
    expect(flat.terrain, isNull);
  });

  test('hills leave the tiles of the map as they are', () {
    final plain = StyleSheet.compile(VmapStyle.light.document!);
    for (final palette in [VmapPalette.light, VmapPalette.dark]) {
      final hilly = StyleSheet.compile(
        VmapStyle.builtIn(palette: palette, hills: const VmapHills()).document!,
      );
      expect(hilly.shape, plain.shape);
    }
  });

  test('the ground rises as the map tilts', () {
    final look = StyleSheet.compile(VmapStyle.light.document!).look!;
    expect(look.raised(0), 0);
    expect(look.raised(8), 0);
    expect(look.raised(19), closeTo(0.5, 0.01));
    expect(look.raised(60), 1);
  });

  test('ground higher than the middle is in view nearer the camera', () {
    final view = MapView(
      centerX: 0.52,
      centerY: 0.36,
      zoom: 13.2,
      width: 1280,
      height: 800,
      pitch: 68,
    );
    double nearest(MapView v) => [
      for (final p in v.ground())
        math.sqrt(math.pow(p.x - v.eye.x, 2) + math.pow(p.y - v.eye.y, 2)),
    ].reduce(math.min);
    final level = view.withGround(1600, 1600, 1600);
    final slope = view.withGround(1600, 1600, 2600);
    expect(nearest(slope), lessThan(nearest(level)));
  });
}
