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

  static int _at(double v) {
    final cell = (v / _cell).floor();
    return cell < -_before
        ? 0
        : cell > 71
        ? 71 + _before
        : cell + _before;
  }

  /// The cells within [reach] of wall [i], each once, into [into], and how
  /// many they are.
  int _cells(int i, double reach, List<int> into) {
    var x0 = _walls[i * 4], y0 = _walls[i * 4 + 1];
    var x1 = _walls[i * 4 + 2], y1 = _walls[i * 4 + 3];
    if (x1 < x0) {
      final x = x0, y = y0;
      x0 = x1;
      y0 = y1;
      x1 = x;
      y1 = y;
    }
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
  /// metres. In the order of the walls. Release them once read.
  DoubleBuffer parts() {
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
      var whole = true;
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
          if (!_covered(i, j)) continue;
          if (whole) {
            _seen
              ..clear()
              ..add4(0, 1, _bottoms[i], _tops[i]);
            whole = false;
          }
          _hide(j);
        }
      }
      if (whole) {
        if (_inside(x, y) && _inside(x + vx, y + vy)) {
          _part(out, i, 0, 1, _bottoms[i], _tops[i]);
        } else {
          _cutAtEdges(out, i, 0, 1, _bottoms[i], _tops[i]);
        }
        continue;
      }
      for (var p = 0; p < _seen.length; p += 4) {
        _cutAtEdges(out, i, _seen[p], _seen[p + 1], _seen[p + 2], _seen[p + 3]);
      }
    }
    return out;
  }

  static void _part(
    DoubleBuffer out,
    int i,
    double from,
    double to,
    double foot,
    double top,
  ) => out
    ..add4(real(i), from, to, foot)
    ..add(top);

  static bool _inside(double x, double y) =>
      x >= 0 && x <= tileExtent && y >= 0 && y <= tileExtent;

  /// Adds wall [i] between [from] and [to] to [out], cut where it crosses the
  /// edges of the tile's square.
  void _cutAtEdges(
    DoubleBuffer out,
    int i,
    double from,
    double to,
    double foot,
    double top,
  ) {
    final x0 = _walls[i * 4], y0 = _walls[i * 4 + 1];
    final x1 = _walls[i * 4 + 2], y1 = _walls[i * 4 + 3];
    var at = from;
    while (true) {
      var cut = to;
      if (x0 != x1) {
        cut = _nextCut(cut, at, x0, x1, 0);
        cut = _nextCut(cut, at, x0, x1, tileExtent);
      }
      if (y0 != y1) {
        cut = _nextCut(cut, at, y0, y1, 0);
        cut = _nextCut(cut, at, y0, y1, tileExtent);
      }
      _part(out, i, at, cut, foot, top);
      if (cut == to) return;
      at = cut;
    }
  }

  /// Where the line from [v0] to [v1] crosses [edge] if that is past [at] and
  /// before [next], else [next].
  static double _nextCut(
    double next,
    double at,
    double v0,
    double v1,
    double edge,
  ) {
    if ((v0 - edge) * (v1 - edge) >= 0) return next;
    final cut = (edge - v0) / (v1 - v0);
    return cut > at && cut < next ? cut : next;
  }

  /// The share of a wall, from 0 to 1, that [_covered] found last.
  double _from = 0, _to = 0;

  /// Whether wall [j] runs along a share of wall [i] in one plane with it,
  /// both facing about the same way.
  bool _covered(int i, int j) {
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
    from = from < slack ? 0.0 : from;
    to = to > 1 - slack ? 1.0 : to;
    if (to - from <= 0) return false;
    final off0 = ((ax - bx) * uy - (ay - by) * ux) / length;
    final off = (vx * uy - vy * ux) / length;
    if ((off0 + off * from).abs() > _near || (off0 + off * to).abs() > _near) {
      return false;
    }
    _from = from;
    _to = to;
    return true;
  }

  /// The parts of the wall being looked at that are still seen, from and to
  /// along it, foot and top each, and the same while they are cut.
  DoubleBuffer _seen = DoubleBuffer(64), _next = DoubleBuffer(64);

  /// Takes what lies behind wall [j], over the share [_covered] found, out of
  /// [_seen].
  void _hide(int j) {
    final out = _next..clear();
    for (var p = 0; p < _seen.length; p += 4) {
      final from = _seen[p], to = _seen[p + 1];
      final foot = _seen[p + 2], top = _seen[p + 3];
      final a = math.max(from, _from), b = math.min(to, _to);
      final low = math.max(foot, _bottoms[j]), high = math.min(top, _tops[j]);
      if (a >= b || low >= high) {
        out.add4(from, to, foot, top);
        continue;
      }
      if (a > from) out.add4(from, a, foot, top);
      if (b < to) out.add4(b, to, foot, top);
      if (low > foot) out.add4(a, b, foot, low);
      if (high < top) out.add4(a, b, high, top);
    }
    _next = _seen;
    _seen = out;
  }
}
