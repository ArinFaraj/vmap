import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/tiles/building_index.dart';
import 'package:vmap/src/tiles/built_tile.dart';

void main() {
  test('a line meets the same buildings as when every wall is asked', () {
    final random = math.Random(4);
    double within(double from, double to) =>
        from + (to - from) * random.nextDouble();
    final walls = <double>[], info = <double>[];
    for (var b = 0; b < 1200; b++) {
      final x = within(-60, tileExtent + 60), y = within(-60, tileExtent + 60);
      final turn = within(0, math.pi), a = within(10, 120), h = within(10, 90);
      final first = walls.length ~/ 4;
      final corners = [
        for (final (u, v) in [(-a, -h), (a, -h), (a, h), (-a, h)])
          (
            x + u * math.cos(turn) - v * math.sin(turn),
            y + u * math.sin(turn) + v * math.cos(turn),
          ),
      ];
      for (var i = 0; i < 4; i++) {
        final (x0, y0) = corners[i];
        final (x1, y1) = corners[(i + 1) % 4];
        walls.addAll([x0, y0, x1, y1]);
      }
      // Tiles merge buildings of one height: some here are many.
      if (b > 400 && b % 100 != 0) {
        info[info.length - 7] += 4;
        continue;
      }
      info.addAll([
        ...[within(3, 400), 0, 0, 0, first.toDouble(), 4],
        ...List.filled(6, 0),
      ]);
    }
    final w = Float32List.fromList(walls), f = Float32List.fromList(info);
    final index = BuildingIndex.of(w, f);
    final heights = [
      for (var i = 0; i < f.length; i += 12)
        for (var k = 0; k < f[i + 5]; k++) f[i],
    ];
    var hidden = 0;
    const lines = 4000;
    for (var n = 0; n < lines; n++) {
      final ax = within(0, tileExtent.toDouble());
      final ay = within(0, tileExtent.toDouble());
      final way = n % 8 == 0
          ? n % 32 / 8 * math.pi / 2
          : within(0, 2 * math.pi);
      final length = within(20, 3000), slope = within(0.1, 4);
      final ex = math.cos(way) * length, ey = math.sin(way) * length;
      var expected = false;
      for (var i = 0; i < w.length && !expected; i += 4) {
        final fx = w[i + 2] - w[i], fy = w[i + 3] - w[i + 1];
        final den = ex * fy - ey * fx;
        if (den == 0) continue;
        final gx = w[i] - ax, gy = w[i + 1] - ay;
        final t = (gx * fy - gy * fx) / den, s = (gx * ey - gy * ex) / den;
        if (t <= 0 || t > 1 || s < 0 || s > 1) continue;
        expected = heights[i ~/ 4] > t * length * slope;
      }
      expect(
        index.blocks(w, f, ax, ay, ax + ex, ay + ey, 0, slope, 1, 1),
        expected,
        reason: 'line $n',
      );
      if (expected) hidden++;
    }
    expect(hidden, inInclusiveRange(lines ~/ 10, lines * 9 ~/ 10));

    var under = 0;
    for (var n = 0; n < lines; n++) {
      final x = within(0, tileExtent.toDouble());
      final y = within(0, tileExtent.toDouble());
      var expected = 0.0;
      for (var i = 0; i < f.length; i += 12) {
        var inside = false;
        final first = f[i + 4].toInt();
        for (var k = first * 4; k < (first + f[i + 5]) * 4; k += 4) {
          if ((w[k + 1] > y) != (w[k + 3] > y) &&
              x <
                  (w[k + 2] - w[k]) * (y - w[k + 1]) / (w[k + 3] - w[k + 1]) +
                      w[k]) {
            inside = !inside;
          }
        }
        if (inside) expected = math.max(expected, f[i]);
      }
      expect(index.roofAt(w, f, x, y), expected, reason: 'point $n');
      if (expected > 0) under++;
    }
    expect(under, greaterThan(lines ~/ 10));
  });
}
