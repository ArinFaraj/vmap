import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/platform.dart';
import 'package:vmap/src/style/expr.dart';
import 'package:vmap/src/style/palette.dart';
import 'package:vmap/src/style/sign_shapes.dart';
import 'package:vmap/src/style/sprite_sizes.dart';
import 'package:vmap/src/style/sprites.dart';
import 'package:vmap/src/style/style.dart';
import 'package:vmap/src/style/style_model.dart';

SymbolLayer _layer(String id, [VmapPalette palette = VmapPalette.light]) =>
    StyleSheet.compile(VmapStyle.builtIn(palette: palette).document!).symbols
        .firstWhere((s) => s.id == id);

EvalContext _place(String kind, String subclass) => EvalContext()
  ..zoom = 16
  ..props = {'class': kind, 'subclass': subclass};

void main() {
  test('the signs come with the package, and nothing is asked for', () async {
    final sheet = (await SpriteSheet.load(builtInSigns));
    addTearDown(sheet.dispose);
    expect(sheet.entries.keys, containsAll(['road-sign', 'cafe', 'muslim']));
    final sizes = await spriteSizes([
      ('', builtInSigns),
    ], (url) => fail('asked for $url'));
    expect(sizes.keys, unorderedEquals(sheet.entries.keys));
    for (final MapEntry(key: name, value: image) in sheet.entries.entries) {
      expect(sizes[name], (image.width, image.height));
      expect(image.sdf, isTrue);
      expect(image.source.right, lessThanOrEqualTo(sheet.image.width));
      expect(image.source.bottom, lessThanOrEqualTo(sheet.image.height));
    }
  });

  test('every icon is a disc with a shape in it, clear at its edges', () async {
    final sheet = (await SpriteSheet.load(builtInSigns));
    addTearDown(sheet.dispose);
    final pixels = (await imagePixels(sheet.image))!;
    int field(double x, double y) =>
        pixels.getUint8((y.floor() * sheet.image.width + x.floor()) * 4 + 3);
    for (final MapEntry(key: name, value: image) in sheet.entries.entries) {
      final cell = image.source;
      var filled = 0, cut = 0;
      for (var y = cell.top; y < cell.bottom; y++) {
        for (var x = cell.left; x < cell.right; x++) {
          final inDisc =
              (Offset(x + 0.5, y + 0.5) - cell.center).distance < 8 * 2;
          if (!inDisc) continue;
          field(x, y) >= 191 ? filled++ : cut++;
        }
      }
      expect(field(cell.left, cell.center.dy), lessThan(170), reason: name);
      if (name == SignShapes.road) continue;
      expect(filled, greaterThan(350), reason: name);
      expect(cut, greaterThan(90), reason: name);
    }
  });

  test('a place has the icon of its class, or of its faith, or none', () async {
    final sheet = (await SpriteSheet.load(builtInSigns));
    addTearDown(sheet.dispose);
    final icon = _layer('poi').build.icon!;
    SpriteImage? of(String kind, String subclass) =>
        sheet.icon('${icon(_place(kind, subclass))}');
    expect(of('cafe', 'cafe'), sheet.entries['cafe']);
    expect(of('place_of_worship', 'muslim'), sheet.entries['muslim']);
    expect(of('place_of_worship', 'shinto'), isNull);
    expect(of('toilets', 'toilets'), isNull);
  });

  test('icons and signs take the colours of the palette', () {
    final other = VmapPalette.light.copyWith(
      motorway: const Color(0xFF3366CC),
      halo: const Color(0xFFFFEEDD),
    );
    final road = EvalContext()
      ..zoom = 9
      ..props = {'class': 'motorway', 'ref': 'A 1'};
    final plate = _layer('road-sign', other).iconColor(road);
    expect(plate, '#1b356a');
    expect(plate, isNot(_layer('road-sign').iconColor(road)));
    expect(
      _layer('poi', other).iconHaloColor!(_place('cafe', 'cafe')),
      'rgba(255,238,221,1.0)',
    );
  });

  test('a road sign is placed after every name', () {
    final sheet = StyleSheet.compile(VmapStyle.light.document!);
    expect(sheet.symbols.first.id, 'road-sign');
  });

  test('flat buildings have an edge of another colour, with no line layer', () {
    final sheet = StyleSheet.compile(VmapStyle.light.document!);
    final building = sheet.layers.where((l) => l.id == 'building').single;
    final at = EvalContext()..zoom = 16;
    expect(building, isA<FillLayer>());
    final edge = (building as FillLayer).outline!(at);
    expect(edge, isNotNull);
    expect(edge, isNot(building.color(at)));
    final water = sheet.layers.where((l) => l.id == 'water').single;
    expect((water as FillLayer).outline!(at), water.color(at));
  });

  test('the number on a sign can be read, by day and by night', () {
    double light(Object? css) {
      final hex = int.parse('$css'.substring(1), radix: 16);
      return Color(0xFF000000 | hex).computeLuminance();
    }

    for (final palette in [VmapPalette.light, VmapPalette.dark]) {
      final layer = _layer('road-sign', palette);
      for (final kind in ['motorway', 'trunk', 'primary']) {
        final road = EvalContext()
          ..zoom = 12
          ..props = {'class': kind, 'ref': 'A 1'};
        final text = light(layer.color(road)),
            plate = light(layer.iconColor(road));
        final (high, low) = text > plate ? (text, plate) : (plate, text);
        expect((high + 0.05) / (low + 0.05), greaterThan(4.5), reason: kind);
      }
    }
  });
}
