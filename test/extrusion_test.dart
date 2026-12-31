import 'dart:typed_data';
import 'dart:ui' show Rect;

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/gpu/parts_in_view.dart';
import 'package:vmap/src/style/expr.dart';
import 'package:vmap/src/style/style_model.dart';
import 'package:vmap/src/tiles/extrusion.dart';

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

  test("a roof line adds a strip along every wall's top, inward", () {
    BuiltExtrusion of(ExtrusionLight light) => (ExtrusionBuilder(
      0,
      light: light,
    )..add(square(0, 0, 10), [0], [5], 5, 0, Rgba.black)).finish()!;
    final plain = of(const ExtrusionLight());
    final lined = of(const ExtrusionLight(edge: Rgba.black));
    expect(lined.vertexCount, plain.vertexCount + 4 * 4);
    expect(lined.indexCount, plain.indexCount + 4 * 6);
  });

  test('a roof line is marked as one, with an opacity of its own too', () {
    for (final opacity in [null, 0.5]) {
      final built =
          (ExtrusionBuilder(0, light: const ExtrusionLight(edge: Rgba.black))
                ..add(
                  square(0, 0, 10),
                  [0],
                  [5],
                  5,
                  0,
                  Rgba.black,
                  opacity: opacity,
                ))
              .finish()!;
      final v = built.vertices;
      const stride = BuiltExtrusion.floatsPerVertex;
      final roof = v[(built.vertexCount - 1) * stride + 2];
      expect(roof < 0, opacity != null);
      var marked = 0;
      for (var i = 0; i < built.vertexCount; i++) {
        if (v[i * stride] >= 0) continue;
        marked++;
        // As high as the roof, and as see-through.
        expect(v[i * stride + 2], roof);
      }
      expect(marked, 4 * 4);
    }
  });

  test('the parts of a town hold its roof lines too', () {
    final builder = ExtrusionBuilder(
      0,
      light: const ExtrusionLight(edge: Rgba.black),
    );
    const houses = 6000;
    for (var i = 0; i < houses; i++) {
      builder.add(
        square(i % 80 * 50, i ~/ 80 * 50, 30),
        [0],
        [5],
        9,
        0,
        Rgba.black,
      );
    }
    final built = builder.finish()!;
    expect(built.pieces.length, greaterThan(3));
    expect(built.vertexCount, greaterThanOrEqualTo(houses * 36));
    expect(built.indexCount, houses * (8 * 6 + 6));
    var vertices = 0, indices = 0;
    for (var p = 0; p < built.parts.length; p += BuiltExtrusion.partStride) {
      indices += built.parts[p + 2].toInt();
      vertices += built.parts[p + 3].toInt();
    }
    expect(indices, built.indexCount);
    expect(vertices, built.vertexCount);
  });

  test("a style's own walls replace its light", () {
    final light = ExtrusionLight.of({
      'vmap:walls': ['#ff0000', '#00ff00', '#0000ff'],
      'vmap:roof-line': 'rgba(0, 0, 0, 0.5)',
    });
    int shade(double nx, double ny, double nz) =>
        light.shade(1, 1, 1, nx, ny, nz);
    expect(shade(0, 0, 1), 0xFFFFFF);
    expect(shade(4, 0, 0), 0xFF0000);
    expect(shade(0, 4, 0), 0x00FF00);
    expect(shade(0, -4, 0), 0x00FF00);
    expect(shade(-4, 0, 0), 0x0000FF);
    expect(light.edge!.a, 0.5);
    expect(ExtrusionLight.of(null).walls, isNull);
    expect(ExtrusionLight.of(null).edge, isNull);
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
