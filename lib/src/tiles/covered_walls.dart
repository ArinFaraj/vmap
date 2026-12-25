import 'dart:math' as math;
import 'dart:typed_data';

import 'built_tile.dart' show tileExtent;
import 'typed_buffer.dart';

/// The parts of a tile's walls that no other building's wall covers.
///
/// Outlines and the parts of a building often have walls in one plane,
/// facing the same way. Drawn both, the depth test picks another one from
/// frame to frame, and where each has windows of its own they flicker. The
/// larger wall stays whole here and the other loses what lies behind it.
///
/// A building on a tile's edge is in the tile next to it as well. Every
/// part lies whole inside the tile's square or whole outside it, so the
/// tile whose ground it stands on can win.
class CoveredWalls {
  /// Of [walls], x0, y0, x1, y1 each, wall `i` standing from `bottoms[i]`
  /// to `tops[i]` metres, a metre being [metre] tile units long.
  CoveredWalls(this._walls, this._bottoms, this._tops, double metre)
    : _near = metre / 2;

  final Float32List _walls;
  final Float64List _bottoms, _tops;

  /// Walls this near each other, in tile units, lie in one plane: the
  /// deepest tiles round corners to about half a metre.
  final double _near;

  /// The walls are kept by the cells of a grid they run through, [_across]
  /// cells a side with those past the tile's edges.
  static const _cell = 64.0, _across = 80, _before = 8;

  static int _at(double v) => (v / _cell).floor().clamp(-_before, 71) + _before;

  /// The cells within [reach] of wall [i], each once, into [into], and how
  /// many they are.
  int _cells(int i, double reach, List<int> into) {
    var x0 = _walls[i * 4], y0 = _walls[i * 4 + 1];
    var x1 = _walls[i * 4 + 2], y1 = _walls[i * 4 + 3];
    if (x1 < x0) (x0, y0, x1, y1) = (x1, y1, x0, y0);
    final first = _at(x0 - reach), last = _at(x1 + reach);
    final slope = x1 > x0 ? (y1 - y0) / (x1 - x0) : 0.0;
    var n = 0;
    for (var cx = first; cx <= last; cx++) {
      var a = y0, b = y1;
      if (last > first && x1 > x0) {
        final left = cx == first ? x0 : (cx - _before) * _cell - reach;
        final right = cx == last ? x1 : (cx - _before + 1) * _cell + reach;
        a = y0 + slope * (math.max(left, x0) - x0);
        b = y0 + slope * (math.min(right, x1) - x0);
      }
      final low = _at(math.min(a, b) - reach);
      final high = _at(math.max(a, b) + reach);
      for (var cy = low; cy <= high; cy++) {
        into[n++] = cx * _across + cy;
      }
    }
    return n;
  }

  /// Each wall's parts still seen, five numbers a part: the wall, how far
  /// along it from 0 to 1 the part starts and ends, and its foot and top in
  /// metres. In the order of the walls.
  Float64List parts() {
    final count = _walls.length ~/ 4;
    final areas = Float64List(count);
    final found = Int32List(_across * _across);
    final starts = Int32List(_across * _across + 1);
    for (var i = 0; i < count; i++) {
      final dx = _walls[i * 4 + 2] - _walls[i * 4];
      final dy = _walls[i * 4 + 3] - _walls[i * 4 + 1];
      areas[i] = math.sqrt(dx * dx + dy * dy) * (_tops[i] - _bottoms[i]);
      if (areas[i] <= 0) continue;
      final n = _cells(i, _near, found);
      for (var k = 0; k < n; k++) {
        starts[found[k] + 1]++;
      }
    }
    for (var c = 0; c < _across * _across; c++) {
      starts[c + 1] += starts[c];
    }
    final items = Int32List(starts.last);
    final filled = Int32List.sublistView(
      Int32List.fromList(starts),
      0,
      _across * _across,
    );
    for (var i = 0; i < count; i++) {
      if (areas[i] <= 0) continue;
      final n = _cells(i, _near, found);
      for (var k = 0; k < n; k++) {
        items[filled[found[k]]++] = i;
      }
    }
    final out = DoubleBuffer(count * 5);
    final looked = Int32List(count)..fillRange(0, count, -1);
    for (var i = 0; i < count; i++) {
      if (areas[i] <= 0) continue;
      final x = _walls[i * 4], y = _walls[i * 4 + 1];
      final vx = _walls[i * 4 + 2] - x, vy = _walls[i * 4 + 3] - y;
      List<(double, double, double, double)>? seen;
      final n = _cells(i, 0, found);
      for (var k = 0; k < n; k++) {
        final cell = found[k];
        for (var at = starts[cell]; at < starts[cell + 1]; at++) {
          final j = items[at];
          if (looked[j] == i || j == i) continue;
          looked[j] = i;
          if (areas[j] < areas[i] || (areas[j] == areas[i] && j > i)) continue;
          if (_bottoms[j] >= _tops[i] || _tops[j] <= _bottoms[i]) continue;
          final bx = _walls[j * 4], by = _walls[j * 4 + 1];
          final ux = _walls[j * 4 + 2] - bx, uy = _walls[j * 4 + 3] - by;
          final run = vx * ux + vy * uy;
          if (run <= 0 || (vx * uy - vy * ux).abs() > run) continue;
          final span = _covered(i, j);
          if (span == null) continue;
          seen = [
            for (final part in seen ?? [(0.0, 1.0, _bottoms[i], _tops[i])])
              ..._without(part, span, j),
          ];
        }
      }
      if (seen == null && _inside(x, y) && _inside(x + vx, y + vy)) {
        out
          ..add4(i.toDouble(), 0, 1, _bottoms[i])
          ..add(_tops[i]);
        continue;
      }
      for (final (from, to, foot, top)
          in seen ?? [(0.0, 1.0, _bottoms[i], _tops[i])]) {
        for (final (a, b) in _atEdges(i, from, to)) {
          out
            ..add4(i.toDouble(), a, b, foot)
            ..add(top);
        }
      }
    }
    return out.toFloat64List();
  }

  static bool _inside(double x, double y) =>
      x >= 0 && x <= tileExtent && y >= 0 && y <= tileExtent;

  /// Wall [i] between [from] and [to], cut where it crosses the edges of the
  /// tile's square.
  Iterable<(double, double)> _atEdges(int i, double from, double to) sync* {
    final x0 = _walls[i * 4], y0 = _walls[i * 4 + 1];
    final x1 = _walls[i * 4 + 2], y1 = _walls[i * 4 + 3];
    var at = from;
    final cuts = [
      for (final edge in const [0.0, tileExtent]) ...[
        if ((x0 - edge) * (x1 - edge) < 0) (edge - x0) / (x1 - x0),
        if ((y0 - edge) * (y1 - edge) < 0) (edge - y0) / (y1 - y0),
      ],
    ]..sort();
    for (final cut in cuts) {
      if (cut <= at || cut >= to) continue;
      yield (at, cut);
      at = cut;
    }
    yield (at, to);
  }

  /// The share of wall [i], from 0 to 1, that wall [j] runs along in one
  /// plane with it, both facing about the same way.
  (double, double)? _covered(int i, int j) {
    final bx = _walls[j * 4], by = _walls[j * 4 + 1];
    final ux = _walls[j * 4 + 2] - bx, uy = _walls[j * 4 + 3] - by;
    final ax = _walls[i * 4], ay = _walls[i * 4 + 1];
    final vx = _walls[i * 4 + 2] - ax, vy = _walls[i * 4 + 3] - ay;
    final length = math.sqrt(ux * ux + uy * uy);
    final along0 = ((ax - bx) * ux + (ay - by) * uy) / length;
    final run = (vx * ux + vy * uy) / length;
    // What is left over by less than the corners are rounded to is no wall.
    var from = -along0 / run, to = (length - along0) / run;
    final slack = _near / 2 / run;
    from = from < slack ? 0 : from;
    to = to > 1 - slack ? 1 : to;
    if (to - from <= 0) return null;
    final off0 = ((ax - bx) * uy - (ay - by) * ux) / length;
    final off = (vx * uy - vy * ux) / length;
    if ((off0 + off * from).abs() > _near || (off0 + off * to).abs() > _near) {
      return null;
    }
    return (from, to);
  }

  /// [part] of a wall without what lies behind wall [j], which covers
  /// [span] of it.
  Iterable<(double, double, double, double)> _without(
    (double, double, double, double) part,
    (double, double) span,
    int j,
  ) sync* {
    final (from, to, foot, top) = part;
    final a = math.max(from, span.$1), b = math.min(to, span.$2);
    final low = math.max(foot, _bottoms[j]), high = math.min(top, _tops[j]);
    if (a >= b || low >= high) {
      yield part;
      return;
    }
    if (a > from) yield (from, a, foot, top);
    if (b < to) yield (b, to, foot, top);
    if (low > foot) yield (a, b, foot, low);
    if (high < top) yield (a, b, high, top);
  }
}
