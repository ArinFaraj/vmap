import 'dart:typed_data';
import 'dart:ui' show Rect;

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/gpu/parts_in_view.dart';
import 'package:vmap/src/style/expr.dart';
import 'package:vmap/src/style/style_model.dart';
import 'package:vmap/src/tiles/built_tile.dart';
import 'package:vmap/src/tiles/extrusion.dart';
import 'package:vmap/src/tiles/tile_builder.dart';

import 'support/mvt_fixture.dart' show polygon, tile;

void main() {
  Float64List square(double x, double y, double s) => Float64List.fromList([
    x, y, x + s, y, x + s, y + s, x, y + s, x, y, //
  ]);

  test('a square building has four walls, a roof and its height', () {
    final b = ExtrusionBuilder(3)
      ..add(square(10, 10, 20), [0], [5], 12, 2, const Rgba(1, 0, 0, 1));
    final built = b.finish(vertices: false)!;
    expect(built.bucket, 3);
    expect(built.count, 1);
    expect(built.walls.length, 16);
    expect(built.roofIndices.length, 6);
    expect(built.info[0], 12);
    expect(built.info[1], 2);
    expect(built.info[2], closeTo(20, 1e-6));
    expect(built.info[3], closeTo(20, 1e-6));
  });

  test('a courtyard adds walls of its own and no roof over it', () {
    final rings = Float64List.fromList([
      ...square(0, 0, 30),
      10, 10, 10, 20, 20, 20, 20, 10, 10, 10, //
    ]);
    final built =
        (ExtrusionBuilder(0)
              ..add(rings, [0, 5], [5, 10], 9, 0, const Rgba(0, 0, 0, 1)))
            .finish(vertices: false)!;
    expect(built.walls.length, 32);
    expect(built.roofIndices.length, greaterThan(6));
  });

  test(
    'a building as tall as its base keeps its roof, one below it is left out',
    () {
      final flat =
          (ExtrusionBuilder(0)
                ..add(square(0, 0, 10), [0], [5], 3, 3, const Rgba(0, 0, 0, 1)))
              .finish(vertices: false)!;
      expect(flat.roofIndices, isNotEmpty);
      final sunk = ExtrusionBuilder(0)
        ..add(square(0, 0, 10), [0], [5], 2, 3, const Rgba(0, 0, 0, 1));
      expect(sunk.finish(), isNull);
    },
  );

  test('buildings survive the trip between isolates', () {
    final built = (ExtrusionBuilder(
      1,
    )..add(square(0, 0, 10), [0], [5], 5, 0, const Rgba(0, 0, 1, 1))).finish()!;
    final back = BuiltExtrusion.fromMessage(built.toMessage());
    expect(back.info, built.info);
    expect(back.walls, built.walls);
  });

  test('a building under the smallest goes, and its courtyard with it', () {
    final rings = Float64List.fromList([
      ...square(0, 0, 100),
      ...square(200, 200, 10),
      202, 202, 202, 204, 204, 204, 204, 202, 202, 202, //
    ]);
    final built =
        (ExtrusionBuilder(0)..add(
              rings,
              [0, 5, 10],
              [5, 10, 15],
              9,
              0,
              Rgba.black,
              smallest: 150,
            ))
            .finish(vertices: false)!;
    expect(built.walls.length, 16);
    expect(built.roofIndices.length, 6);
  });

  test('the smallest building is given in square metres', () {
    // About 0.6 metres a unit at the equator: houses of 6 and 60 metres.
    BuiltTile of(Object? smallest) =>
        TileBuilder(
          StyleSheet.compile({
            'version': 8,
            'light': {'vmap:smallest-building': ?smallest},
            'sources': {
              'mine': {
                'type': 'vector',
                'tiles': ['http://127.0.0.1:1/{z}/{x}/{y}'],
              },
            },
            'layers': [
              {
                'id': 'houses',
                'type': 'fill-extrusion',
                'source': 'mine',
                'source-layer': 'house',
                'paint': {'fill-extrusion-height': 9},
              },
            ],
          }),
          gpu: true,
        ).build(
          tile('house', [
            for (final side in [10, 100])
              (
                polygon,
                const {},
                [
                  [
                    500,
                    500,
                    500 + side,
                    500,
                    500 + side,
                    500 + side,
                    500,
                    500 + side,
                  ],
                ],
              ),
          ]),
          14,
          y: 8192,
        );
    int corners(BuiltTile tile) => tile.extrusions.single.vertexCount;
    final all = corners(of(null));
    expect(corners(of(30)), all);
    expect(corners(of(45)), all ~/ 2);
    expect(corners(of(3500)), all ~/ 2);
    expect(of(4500).extrusions, isEmpty);
  });

  test('the parts of a town hold all of it, each within its bounds', () {
    const across = 40;
    final rings = <double>[];
    final starts = <int>[], ends = <int>[];
    for (var i = 0; i < across * across; i++) {
      starts.add(rings.length ~/ 2);
      rings.addAll(square(i % across * 100, i ~/ across * 100, 60));
      ends.add(rings.length ~/ 2);
    }
    final built =
        (ExtrusionBuilder(0)..add(
              Float64List.fromList(rings),
              starts,
              ends,
              9,
              0,
              const Rgba(0, 0, 0, 1),
            ))
            .finish()!;
    const stride = BuiltExtrusion.partStride;
    final parts = built.parts;
    expect(parts.length, greaterThan(stride));

    var vertices = 0;
    final next = <int, int>{};
    for (var p = 0; p < parts.length; p += stride) {
      final piece = parts[p].toInt(), first = parts[p + 1].toInt();
      expect(first, next[piece] ?? built.pieces[piece * 3 + 1]);
      next[piece] = first + parts[p + 2].toInt();
      vertices += parts[p + 3].toInt();
      expect(parts[p + 8], 9);
      expect(parts[p + 9], parts[p + 3] / 20 * 6);
    }
    for (var p = 0; p < built.pieces.length; p += 3) {
      expect(next[p ~/ 3], built.pieces[p + 1] + built.pieces[p + 2]);
    }
    expect(vertices, built.vertexCount);

    var houses = 0.0;
    for (var p = 0; p < parts.length; p += stride) {
      final wide = parts[p + 6] - parts[p + 4];
      final deep = parts[p + 7] - parts[p + 5];
      houses += parts[p + 3] / 20;
      expect((wide + 40) * (deep + 40), lessThan(4000 * 4000 / 2));
    }
    expect(houses, across * across);
  });

  test('a look at a town takes the parts in it and joins those in a row', () {
    final builder = ExtrusionBuilder(0);
    for (var i = 0; i < 1600; i++) {
      builder.add(
        square(i % 40 * 100, i ~/ 40 * 100, 60),
        [0],
        [5],
        9,
        0,
        const Rgba(0, 0, 0, 1),
      );
    }
    final built = builder.finish()!;
    PartsInView seen(double left, double right) => PartsInView()
      ..look(
        built,
        PartSight()..down(
          onto: Rect.fromLTRB(left, -100, right, 5000),
          left: 0,
          top: 0,
          unit: 1,
          leanX: 0,
          leanY: 0,
        ),
      );
    int indices(PartsInView parts) =>
        [for (var i = 2; i < parts.runs.length; i += 3) parts.runs[i]]
            .fold(0, (a, b) => a + b);

    final all = PartsInView()..all(built);
    expect(seen(-100, 5000).runs, all.runs);
    expect(seen(-100, 5000).vertices, built.vertexCount);
    expect(seen(6000, 7000).runs, isEmpty);
    final some = seen(0, 300);
    expect(some.vertices, inExclusiveRange(0, built.vertexCount));
    expect(indices(some), lessThan(indices(all)));
    final roofs = PartsInView()
      ..look(
        built,
        PartSight()..down(
          onto: const Rect.fromLTRB(-100, -100, 5000, 5000),
          left: 0,
          top: 0,
          unit: 1,
          leanX: 0,
          leanY: 0,
        ),
        roofs: true,
      );
    expect(indices(roofs), 1600 * 6);
    expect(roofs.runs.length, greaterThan(3));

    // All in view, and the walls between two roofs cost less than a draw.
    final few = PartsInView()
      ..look(
        built,
        PartSight()..down(
          onto: const Rect.fromLTRB(-100, -100, 5000, 5000),
          left: 0,
          top: 0,
          unit: 1,
          leanX: 0,
          leanY: 0,
        ),
        roofs: true,
        over: 1 << 20,
      );
    expect(few.runs.length, all.runs.length);
    expect(indices(few), inInclusiveRange(1600 * 6, indices(all)));
  });
}
