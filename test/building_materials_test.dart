import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/style/building_materials.dart';
import 'package:vmap/src/style/expr.dart';
import 'package:vmap/src/style/style_model.dart';
import 'package:vmap/src/tiles/extrusion.dart';

const _town = {
  'own': 'colour',
  'kinds': [
    {
      'to-height': 14,
      'from-area': 1000,
      'walls': ['#c0c0c0'],
      'roofs': ['#e0e0e0'],
    },
    {
      'walls': ['#a06050', '#806050', '#c0b0a0'],
      'roofs': ['#705040', '#505050', '#907060'],
    },
  ],
};

Float64List _box(double x, double y, double size) =>
    Float64List.fromList([x, y, x + size, y, x + size, y + size, x, y + size]);

/// The colours of the walls and of the roofs of [built].
({Set<int> walls, Set<int> roofs}) _colors(BuiltExtrusion built) {
  final v = built.vertices, walls = <int>{}, roofs = <int>{};
  for (var i = 0; i < v.length; i += BuiltExtrusion.floatsPerVertex) {
    final isRoof =
        v[i + 1] >= 0 && v[i + 1] < 131072 && v[i + 4].toInt() ~/ 4194304 == 0;
    (isRoof ? roofs : walls).add(v[i + 3].toInt());
  }
  return (walls: walls, roofs: roofs);
}

BuiltExtrusion _build(
  List<Float64List> houses, {
  Object? materials = _town,
  double height = 9,
  double? metre = 2,
  int cut = 1,
  List<double>? middles,
  Rgba? own,
}) {
  final builder = ExtrusionBuilder(
    0,
    windowed: metre,
    light: ExtrusionLight.of({'vmap:materials': materials}),
  );
  for (final house in houses) {
    builder.add(
      house,
      [0],
      [4],
      height,
      0,
      const Rgba(1, 1, 1, 1),
      cut: cut,
      middles: middles,
      own: own,
    );
  }
  return builder.finish()!;
}

void main() {
  test('houses of one feature have colours of their own', () {
    final town = [
      for (var i = 0; i < 40; i++)
        _box(100.0 + i % 8 * 400, 100.0 + i ~/ 8 * 500, 30),
    ];
    final colors = _colors(_build(town));
    expect(colors.walls.length, greaterThan(15));
    expect(colors.roofs.length, greaterThan(15));
    expect(colors.walls.intersection(colors.roofs), isEmpty);
    // It costs a frame nothing.
    final plain = _build(town, materials: null);
    expect(_build(town).vertexCount, plain.vertexCount);
    expect(_colors(plain).walls, {0xffffff});
  });

  test('a house is the same one in a tile that is cut from a larger', () {
    final whole = _colors(_build([_box(1100, 100, 20)]));
    // The second of two tiles across starts at 2048, the first at 0.
    final cut = _colors(
      _build(
        [_box(2200, 200, 40)],
        metre: 4,
        cut: 2,
        middles: [2220, 220, 1110, 110, 400],
      ),
    );
    expect(cut, isNot(same(whole)));
    expect(cut.walls, whole.walls);
    expect(cut.roofs, whole.roofs);

    final right = _colors(_build([_box(3000, 100, 20)]));
    final rightCut = _colors(
      _build(
        [_box((3000 - 2048) * 2, 200, 40)],
        metre: 4,
        cut: 2,
        middles: [(3010 - 2048) * 2, 220, 3010, 110, 400],
      ),
    );
    expect(rightCut.walls, right.walls);
  });

  test('a hall over the edge of a tile is the same one in both', () {
    // 300 long and a little askew, of which a tile has no more than the 64 past
    // its edge, with the corners there rounded.
    Float64List part(double from, double to, double y) => Float64List.fromList([
      for (final (x, off) in [
        (from, 0.0),
        (to, 0.0),
        (to, 119.0),
        (from, 119.0),
      ]) ...[x, (y + off + x * 0.1).roundToDouble()],
    ]);
    Float64List moved(Float64List of) => Float64List.fromList([
      for (var i = 0; i < of.length; i += 2) ...[of[i] + 4096, of[i + 1]],
    ]);
    Float64List turned(Float64List of) => Float64List.fromList([
      for (var i = of.length - 2; i >= 0; i -= 2) ...[of[i + 1], of[i]],
    ]);
    final seen = <int>{};
    var others = 0;
    for (var y = 100.0; y < 3900; y += 47) {
      final left = moved(part(-196, 64, y)), right = part(-64, 104, y);
      for (final (a, b) in [(left, right), (turned(left), turned(right))]) {
        final one = _colors(_build([a])), other = _colors(_build([b]));
        if (one.walls.single != other.walls.single) others++;
        seen.addAll(one.walls);
      }
    }
    expect(seen.length, greaterThan(20));
    // Of 162 halls. Where it crosses is rounded, and now and then the other way.
    expect(others, lessThan(6));
  });

  test('what a house covers and how tall it is say of what kind it is', () {
    final materials = BuildingMaterials.of(_town)!;
    int grey(int color) => color & 0xff;
    bool isHall((int, int)? c) =>
        grey(c!.$1) == c.$1 >> 8 & 0xff && grey(c.$1) == c.$1 >> 16;
    expect(isHall(materials.colorsOf(5, 5, 9, 2000)), isTrue);
    expect(isHall(materials.colorsOf(5, 5, 9, 200)), isFalse);
    expect(isHall(materials.colorsOf(5, 5, 20, 2000)), isFalse);
  });

  test('a known colour is taken, but no house is plain red', () {
    final red = _colors(
      _build([_box(100, 100, 30)], own: const Rgba(1, 0, 0, 1)),
    ).walls.single;
    final r = red & 0xff, g = red >> 8 & 0xff;
    expect(r, greaterThan(g + 60));
    expect(r, lessThan(215));
    expect(g, greaterThan(40));
  });

  test('a style without them, or with nothing in them, has none', () {
    expect(ExtrusionLight.of(null).materials, isNull);
    for (final odd in [
      3,
      const <String, Object?>{},
      {'kinds': 'brick'},
      {
        'kinds': [
          3,
          {'walls': <String>[], 'roofs': <String>[]},
          {
            'walls': ['#fff'],
          },
        ],
      },
    ]) {
      expect(BuildingMaterials.of(odd), isNull, reason: '$odd');
    }
    // Nothing to tell windows apart by, as on a map without the look of a city.
    expect(_colors(_build([_box(100, 100, 30)], metre: null)).walls, {
      0xffffff,
    });
  });

  test('tiles are built again for other materials', () {
    String shapeOf(Object? materials) => StyleSheet.compile({
      'version': 8,
      'light': {'vmap:materials': ?materials},
      'sources': {
        'a': {'type': 'vector', 'url': 'https://example.com/a.json'},
      },
      'layers': [
        {
          'id': 'houses',
          'type': 'fill-extrusion',
          'source': 'a',
          'source-layer': 'building',
        },
      ],
    }).shape;
    expect(shapeOf(_town), isNot(shapeOf(null)));
    expect(shapeOf(_town), shapeOf({..._town}));
    final a = ExtrusionLight.of({'vmap:materials': _town});
    final b = ExtrusionLight.of({
      'vmap:materials': {..._town, 'own': null},
    });
    expect(a.shape, isNot(b.shape));
    expect(a.shape, ExtrusionLight.of({'vmap:materials': _town}).shape);
  });
}
