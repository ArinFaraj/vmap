import 'dart:ui' show Color;

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/style/expr.dart';
import 'package:vmap/src/style/palette.dart';
import 'package:vmap/src/style/style.dart';
import 'package:vmap/src/style/style_model.dart';

void main() {
  test('buildings lie flat from above and rise with zoom and pitch', () {
    final look = StyleSheet.compile(VmapStyle.light.document!).look!;
    expect(look.standing(14, 60), 0);
    expect(look.standing(16, 0), 0);
    expect(look.standing(16, 12), 0);
    expect(look.standing(16, 60), 1);
    final some = look.standing(14.7, 60);
    expect(some, closeTo(0.5, 0.01));
    expect(look.standing(14.7, 23.5), lessThan(some));
  });

  test('a source is wanted with its buildings as the map begins to tilt', () {
    final built = StyleSheet.compile(VmapStyle.light.document!);
    expect(built.raises(0, 16, 0), isFalse);
    expect(built.raises(0, 14, 60), isFalse);
    expect(built.raises(0, 16, 60), isTrue);
    expect(built.raises(0, 16, 2), isFalse);
    expect(built.raises(0, 16, 5), isTrue);
    final document = {...VmapStyle.light.document!}..remove('metadata');
    expect(StyleSheet.compile(document).raises(0, 14, 0), isTrue);
  });

  test("a style with walls or roof lines of its own has no built in look", () {
    StyleSheet of(Map<String, Object?>? light) =>
        StyleSheet.compile({...VmapStyle.dark.document!, 'light': ?light});
    final built = of(null);
    expect(built.look, isNotNull);
    expect(of(const {'intensity': 0.2}).look, isNotNull);
    final own = [
      of(const {
        'vmap:walls': ['#ff0000', '#00ff00', '#0000ff'],
      }),
      of(const {'vmap:roof-line': '#000000'}),
    ];
    for (final sheet in own) {
      expect(sheet.look, isNull);
      // Tiles have neither windows nor lines of the other look.
      expect(sheet.shape, isNot(built.shape));
    }
    expect(own[0].shape, isNot(own[1].shape));
  });

  group('the built in style', () {
    final layers = {
      for (final layer
          in (VmapStyle.light.document!['layers']! as List)
              .cast<Map<String, Object?>>())
        layer['id']! as String: layer,
    };
    EvalContext at(double zoom, Map<String, Object?> props, {String? type}) =>
        EvalContext()
          ..zoom = zoom
          ..props = props
          ..geometryType = type ?? 'Point';
    Object? layout(String id, String name, EvalContext context) =>
        compileExpr((layers[id]!['layout']! as Map)[name])(context);
    bool shows(String id, EvalContext context) =>
        compileFilter(layers[id]!['filter'])(context);

    test('writes a great city larger than a small one beside it', () {
      double size(int rank) =>
          layout('city', 'text-size', at(10, {'rank': rank}))! as double;
      expect(size(1), greaterThan(size(5)));
      expect(size(5), greaterThan(size(14)));
    });

    test('names stations and sights before clinics and offices', () {
      bool named(double zoom, String kind, String subclass, [int rank = 1]) =>
          shows(
            'poi',
            at(zoom, {'class': kind, 'subclass': subclass, 'rank': rank}),
          );
      expect(named(15, 'railway', 'station'), isTrue);
      expect(named(15, 'museum', 'museum'), isTrue);
      expect(named(15, 'hospital', 'clinic'), isFalse);
      expect(named(15, 'restaurant', 'restaurant'), isFalse);
      expect(named(16.5, 'restaurant', 'restaurant'), isTrue);
      expect(named(17.5, 'hospital', 'clinic'), isFalse);
      expect(named(17.5, 'office', 'company'), isFalse);
      expect(named(18, 'office', 'company'), isTrue);
    });

    test('draws a road in a tunnel once, and not as one on the ground', () {
      for (final brunnel in [null, 'bridge', 'tunnel']) {
        final road = at(14, {
          'class': 'primary',
          'brunnel': ?brunnel,
        }, type: 'LineString');
        expect(
          [
            for (final id in ['tunnel', 'primary', 'primary-bridge'])
              if (shows(id, road)) id,
          ],
          [
            switch (brunnel) {
              'tunnel' => 'tunnel',
              'bridge' => 'primary-bridge',
              _ => 'primary',
            },
          ],
        );
      }
    });

    test('names a sea of many names by one', () {
      Object? name(Map<String, Object?> names) =>
          layout('sea', 'text-field', at(4, names)).toString();
      expect(
        name({'name': 'North Sea / Nordsee', 'name:en': 'North Sea'}),
        'North Sea',
      );
      expect(name({'name': 'Black Sea', 'name:en': 'x'}), 'Black Sea');
    });
  });

  test('names along lines of the built in styles hide behind buildings', () {
    for (final style in [VmapStyle.light, VmapStyle.dark]) {
      final sheet = StyleSheet.compile(style.document!);
      expect(
        {
          for (final s in sheet.symbols)
            if (s.hiddenByBuildings) s.id,
        },
        {
          'road-minor',
          'road-secondary',
          'road-primary',
          'road-highway',
          'water-name-line',
          'river',
        },
      );
    }
  });

  test('a style of the app has no look', () {
    final document = {...VmapStyle.light.document!}..remove('metadata');
    expect(StyleSheet.compile(document).look, isNull);
  });

  test('a look that is not whole is no look, and the style loads', () {
    final document = VmapStyle.light.document!;
    final whole =
        (document['metadata']! as Map)['vmap:look']! as Map<String, Object?>;
    StyleSheet withLook(Object? look) => StyleSheet.compile({
      ...document,
      'metadata': {'vmap:look': look},
    });
    expect(withLook(whole).look, isNotNull);
    for (final name in whole.keys) {
      if (name == 'thin-rim') continue;
      expect(withLook({...whole}..remove(name)).look, isNull, reason: name);
      for (final wrong in [
        'nothing',
        7,
        const [1],
        const {},
        null,
      ]) {
        if (name == 'buildings' && wrong is String) continue;
        if (whole[name] is num && wrong is num) continue;
        expect(withLook({...whole, name: wrong}).look, isNull, reason: name);
      }
    }
    for (final look in ['old', 3, const <Object?>[], const {}, null]) {
      expect(withLook(look).look, isNull);
    }
  });

  List<Object?> walls(VmapPalette palette) {
    final layers =
        VmapStyle.builtIn(palette: palette).document!['layers']! as List;
    final building = layers.cast<Map<String, Object?>>().firstWhere(
      (l) => l['id'] == 'building-3d',
    );
    return (building['paint']! as Map)['fill-extrusion-color']! as List;
  }

  test("the package's palettes have walls of paper", () {
    for (final palette in [VmapPalette.light, VmapPalette.dark]) {
      expect(walls(palette).skip(3), [
        0, '#f3f2ef', 60, '#f0f0ef', 200, '#e9eff5', //
      ]);
    }
  });

  test("buildings take their colour from the app's palette", () {
    (int, int, int) low(VmapPalette palette, Color building) {
      final hex = walls(palette.copyWith(building: building))[4]! as String;
      int part(int at) => int.parse(hex.substring(at, at + 2), radix: 16);
      return (part(1), part(3), part(5));
    }

    final (r, g, b) = low(VmapPalette.light, const Color(0xFFE4E3E1));
    expect(r, 244);
    expect(g, closeTo(243, 1));
    expect(b, closeTo(240, 2));

    for (final (palette, green, grey) in [
      (VmapPalette.light, const Color(0xFF8FBF98), const Color(0xFFB0B0B0)),
      (VmapPalette.dark, const Color(0xFF1C3B2A), const Color(0xFF2A2A2A)),
    ]) {
      final (r, g, b) = low(palette, green);
      expect(g, greaterThan(r + 25));
      expect(g, greaterThan(b + 25));
      final (r2, g2, b2) = low(palette, grey);
      expect(g2, r2);
      expect(b2, r2);
      expect(g2, inInclusiveRange(150, 220));
    }
    final (_, bright, _) = low(VmapPalette.dark, const Color(0xFF80FF90));
    expect(bright, 255);
  });
}
