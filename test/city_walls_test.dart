import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/style/expr.dart';
import 'package:vmap/src/tiles/extrusion.dart';

typedef _Corner = ({
  double x,
  double y,
  double z,
  bool roof,
  bool bare,
  int end,
  int number,
  double middleX,
  double middleY,
});

/// The vertices of [b] as shaders/gpu/city.vert unpacks them.
List<_Corner> _read(BuiltExtrusion b) {
  final v = b.vertices;
  double place(double packed) => packed.abs().toInt() % 131072 / 8 - 8192;
  return [
    for (var i = 0; i < v.length; i += 5)
      () {
        final high = -v[i + 2] * 8;
        final rest = v[i + 4].toInt() % 4194304;
        final mx = rest % 2048, my = rest ~/ 2048;
        return (
          x: place(v[i]),
          y: place(v[i + 1]),
          z: v[i + 2] < 0 ? high % 16384 / 8 : v[i + 2],
          roof:
              v[i + 1] >= 0 &&
              v[i + 1] < 131072 &&
              v[i + 4].toInt() ~/ 4194304 == 0,
          bare: v[i] < 0,
          end: v[i + 2] < 0 ? high ~/ 16384 : 0,
          number: mx % 8 + my % 8 * 8,
          middleX: (mx ~/ 8 * 8 - 512) * 4.0,
          middleY: (my ~/ 8 * 8 - 512) * 4.0,
        );
      }(),
  ];
}

List<List<_Corner>> _walls(BuiltExtrusion b) {
  final corners = _read(b).where((c) => !c.roof).toList();
  return [
    for (var i = 0; i < corners.length; i += 4) corners.sublist(i, i + 4),
  ];
}

Float64List _box(double x, double y, double w, double h) =>
    Float64List.fromList([x, y, x + w, y, x + w, y + h, x, y + h]);

BuiltExtrusion _build(
  List<(Float64List, double)> buildings, {
  double? metre = 2,
  int cut = 1,
  List<double>? middles,
}) {
  final b = ExtrusionBuilder(0, windowed: metre);
  for (final (ring, height) in buildings) {
    b.add(
      ring,
      [0],
      [ring.length ~/ 2],
      height,
      0,
      const Rgba(1, 1, 1, 1),
      cut: cut,
      middles: middles,
    );
  }
  return b.finish()!;
}

void main() {
  final tower = _box(100, 100, 80, 80), low = _box(120, 100, 40, 60);

  test('only the larger of two walls in one plane is drawn', () {
    final walls = _walls(_build([(tower, 90), (low, 30)]));
    final front = walls.where((w) => w.every((c) => c.y == 100)).toList();
    expect(front, hasLength(1));
    expect(front.single.map((c) => c.z).reduce(math.max), 90);
    expect(walls, hasLength(7));
  });

  test('what stands out over the larger wall is still drawn', () {
    final walls = _walls(_build([(tower, 40), (low, 70)]));
    final front = walls.where((w) => w.every((c) => c.y == 100)).toList();
    expect(front, hasLength(2));
    final upper = front.last;
    expect(upper.map((c) => c.z).reduce(math.min), 40);
    expect(upper.map((c) => c.z).reduce(math.max), 70);
  });

  test('without windows every wall is drawn as it was', () {
    final built = _build([(tower, 90), (low, 30.3)], metre: null);
    final walls = _walls(built);
    expect(walls, hasLength(8));
    expect(walls.expand((w) => w).every((c) => !c.bare && c.end == 0), isTrue);
    expect(walls.last.map((c) => c.z).reduce(math.max), closeTo(30.3, 1e-5));
  });

  test('a wall past the edge of the tile stands behind the next tile\'s', () {
    final walls = _walls(_build([(_box(4000, 100, 200, 60), 30)]));
    final front = walls.where((w) => w.every((c) => c.y < 110)).toList();
    expect(front, hasLength(2));
    final inside = front.firstWhere((w) => w.every((c) => c.x <= 4096));
    final past = front.firstWhere((w) => w.every((c) => c.x >= 4096));
    expect(inside.every((c) => c.y == 100), isTrue);
    expect(past.every((c) => c.y > 101 && c.y < 102), isTrue);
  });

  test('a building has the same windows in a tile cut from its own', () {
    final whole = _read(_build([(tower, 90)])).first;
    final cut = _read(
      _build(
        [(_box(400, 400, 320, 320), 90)],
        metre: 8,
        cut: 4,
        middles: [560, 560, 280, 280, 256],
      ),
    ).first;
    final next = _read(
      _build(
        [(_box(400 - 4096, 400, 320, 320), 90)],
        metre: 8,
        cut: 4,
        middles: [560 - 4096, 560, 280, 280, 256],
      ),
    ).first;
    expect(cut.number, whole.number);
    expect(cut.middleX, whole.middleX * 4);
    expect(cut.middleY, whole.middleY * 4);
    expect(next.number, whole.number);
  });

  test('a rib narrower than a window has none, a round tower has them', () {
    final ribbed = Float64List.fromList([
      100, 100, 180, 100, 180, 140, 183, 140, 183, 180, 100, 180, //
    ]);
    final walls = _walls(_build([(ribbed, 50)]));
    expect(walls.where((w) => w.every((c) => c.bare)), hasLength(1));

    final round = Float64List.fromList([
      for (var i = 0; i < 40; i++) ...[
        500 + 40 * math.cos(i * math.pi / 20),
        500 + 40 * math.sin(i * math.pi / 20),
      ],
    ]);
    final around = _walls(_build([(round, 50)]));
    expect(around, hasLength(40));
    expect(around.expand((w) => w).any((c) => c.bare), isFalse);
  });

  test('a wall says how long it is, and which end each corner is', () {
    final front = _walls(_build([(tower, 90)]))
        .firstWhere((w) => w.every((c) => c.y == 100));
    for (final c in front) {
      expect(c.end, 40 * 2 * 2 + (c.x == 180 ? 1 : 0));
    }
  });
}
