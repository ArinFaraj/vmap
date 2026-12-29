import 'dart:math';
import 'dart:typed_data';

import 'package:dart_earcut/dart_earcut.dart' as published;
import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/tiles/triangulate.dart';

/// [corners] about a middle, each as far from it as [reach] says.
List<double> _ring(
  double x,
  double y,
  int corners,
  double Function() reach, {
  bool back = false,
}) => [
  for (var c = 0; c < corners; c++)
    ...() {
      final turn = (back ? -c : c) / corners * 2 * pi, r = reach();
      return [
        (x + cos(turn) * r).roundToDouble(),
        (y + sin(turn) * r).roundToDouble(),
      ];
    }(),
];

/// The polygon after [before] numbers that are not its own.
void _expectSame(List<double> flat, List<int> holes, {int before = 0}) {
  final coords = Float64List(before * 2 + flat.length + 2)
    ..fillRange(0, before * 2, 7)
    ..setAll(before * 2, flat);
  expect(
    triangulate(coords, before, before + flat.length ~/ 2, holes).toList(),
    published.Earcut.triangulateRaw(flat, holeIndices: holes),
    reason: '$flat $holes',
  );
}

void main() {
  test('a small polygon gets the triangles earcut gives it', () {
    final random = Random(1);
    for (var i = 0; i < 100000; i++) {
      final corners = 3 + random.nextInt(3), most = i.isEven ? 5 : 4096;
      _expectSame(
        [for (var c = 0; c < corners * 2; c++) random.nextInt(most) + 0.0],
        const [],
        before: i % 3,
      );
    }
  });

  test('so does one that crosses itself, however many corners it has', () {
    final random = Random(2);
    for (var i = 0; i < 3000; i++) {
      final corners = 5 + random.nextInt(i % 10 == 0 ? 200 : 20);
      final most = const [4, 12, 200, 4096][i % 4];
      _expectSame([
        for (var c = 0; c < corners * 2; c++) random.nextInt(most) + 0.0,
      ], const []);
    }
  });

  test('so does one with holes, some outside it or over each other', () {
    final random = Random(3);
    for (var i = 0; i < 3000; i++) {
      final flat = _ring(
        500,
        500,
        4 + random.nextInt(i % 5 == 0 ? 300 : 30),
        () => 300 + random.nextDouble() * 200,
      );
      final holes = <int>[];
      for (var h = random.nextInt(8); h >= 0; h--) {
        holes.add(flat.length ~/ 2);
        flat.addAll(
          _ring(
            200 + random.nextDouble() * 600,
            200 + random.nextDouble() * 600,
            const [1, 2, 3, 4, 12][random.nextInt(5)],
            () => random.nextDouble() * 80,
            back: random.nextInt(4) > 0,
          ),
        );
      }
      _expectSame(flat, holes, before: i % 2);
    }
  });
}
