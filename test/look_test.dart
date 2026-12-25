import 'dart:ui' show Color;

import 'package:flutter_test/flutter_test.dart';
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

  test('a source is wanted with its buildings only once they stand', () {
    final built = StyleSheet.compile(VmapStyle.light.document!);
    expect(built.raises(0, 16, 0), isFalse);
    expect(built.raises(0, 14, 60), isFalse);
    expect(built.raises(0, 16, 60), isTrue);
    final document = {...VmapStyle.light.document!}..remove('metadata');
    expect(StyleSheet.compile(document).raises(0, 14, 0), isTrue);
  });

  test('street names of the built in styles hide behind buildings', () {
    for (final style in [VmapStyle.light, VmapStyle.dark]) {
      final sheet = StyleSheet.compile(style.document!);
      expect(
        {
          for (final s in sheet.symbols)
            if (s.hiddenByBuildings) s.id,
        },
        {'road-minor', 'road-secondary', 'road-primary', 'road-highway'},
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
        0, '#f3ece1', 60, '#eeeae4', 200, '#e6ebf1', //
      ]);
    }
  });

  test("buildings take their colour from the app's palette", () {
    (int, int, int) low(VmapPalette palette, Color building) {
      final hex = walls(palette.copyWith(building: building))[4]! as String;
      int part(int at) => int.parse(hex.substring(at, at + 2), radix: 16);
      return (part(1), part(3), part(5));
    }

    final (r, g, b) = low(VmapPalette.light, const Color(0xFFDDD7CF));
    expect(r, 243);
    expect(g, closeTo(236, 1));
    expect(b, closeTo(227, 2));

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
