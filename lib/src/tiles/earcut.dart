import 'dart:math' as math;
import 'dart:typed_data';

import 'typed_buffer.dart';

/// Cuts polygons into triangles as https://github.com/mapbox/earcut does,
/// triangle for triangle. The corners it links are numbers in lists that the
/// next polygon uses again, so a city of buildings leaves nothing behind.
class Earcut {
  int _count = 0;
  Int32List _point = Int32List(_room);
  Float64List _x = Float64List(_room), _y = Float64List(_room);
  Int32List _prev = Int32List(_room), _next = Int32List(_room);

  /// Where a corner lies along a curve through the plane, below zero until it
  /// is asked for, and the corners beside it on that.
  Float64List _z = Float64List(_room);
  Int32List _prevZ = Int32List(_room), _nextZ = Int32List(_room);
  Uint8List _steiner = Uint8List(_room);
  static const _room = 256;

  late IndexBuffer _out;
  double _minX = 0, _minY = 0, _scale = 0;
  bool _hashed = false;

  /// Adds to [out] the triangles of the polygon with the points [start] to
  /// before [end] of [coords], x and y in turn, three points each, counted
  /// from [start] as [holes] are, where its holes begin.
  void cut(
    Float64List coords,
    int start,
    int end,
    List<int> holes,
    IndexBuffer out,
  ) {
    _count = 0;
    _out = out;
    final count = end - start;
    final outer = holes.isEmpty ? count : holes[0];
    var first = _link(coords, start, 0, outer, true);
    if (first < 0 || _next[first] == _prev[first]) return;
    if (holes.isNotEmpty) {
      first = _joinHoles(coords, start, count, holes, first);
    }
    _hashed = count > 80;
    if (_hashed) {
      var x0 = coords[start * 2], y0 = coords[start * 2 + 1];
      var x1 = x0, y1 = y0;
      for (var i = start + 1; i < start + outer; i++) {
        final x = coords[i * 2], y = coords[i * 2 + 1];
        if (x < x0) x0 = x;
        if (y < y0) y0 = y;
        if (x > x1) x1 = x;
        if (y > y1) y1 = y;
      }
      final size = math.max(x1 - x0, y1 - y0);
      _minX = x0;
      _minY = y0;
      _scale = size != 0 ? 1 / size : 0.0;
    }
    _slice(first, 0);
  }

  void _triangle(int a, int b, int c) =>
      _out.add3(_point[a], _point[b], _point[c]);

  void _slice(int from, int pass) {
    if (from < 0) return;
    var ear = from;
    if (pass == 0 && _hashed) _index(ear);
    var stop = ear;
    while (_prev[ear] != _next[ear]) {
      final prev = _prev[ear], next = _next[ear];
      if (_hashed ? _isEarHashed(ear) : _isEar(ear)) {
        _triangle(prev, ear, next);
        _remove(ear);
        // Leaving out the next corner makes fewer slivers.
        ear = stop = _next[next];
        continue;
      }
      ear = next;
      if (ear != stop) continue;
      if (pass == 0) {
        _slice(_filter(ear, -1), 1);
      } else if (pass == 1) {
        _slice(_cure(_filter(ear, -1)), 2);
      } else {
        _split(ear);
      }
      return;
    }
  }

  void _split(int start) {
    var a = start;
    do {
      for (var b = _next[_next[a]]; b != _prev[a]; b = _next[b]) {
        if (_point[a] == _point[b] || !_joins(a, b)) continue;
        final c = _bridge(a, b);
        final one = _filter(a, _next[a]), two = _filter(c, _next[c]);
        _slice(one, 0);
        _slice(two, 0);
        return;
      }
      a = _next[a];
    } while (a != start);
  }

  /// Whether a line from [a] to [b] lies in the polygon.
  bool _joins(int a, int b) =>
      _point[_next[a]] != _point[b] &&
      _point[_prev[a]] != _point[b] &&
      !_crossesAny(a, b) &&
      (_seesInside(a, b) &&
              _seesInside(b, a) &&
              _middleInside(a, b) &&
              (_area(_prev[a], a, _prev[b]) != 0 ||
                  _area(a, _prev[b], b) != 0) ||
          _same(a, b) &&
              _area(_prev[a], a, _next[a]) > 0 &&
              _area(_prev[b], b, _next[b]) > 0);

  bool _middleInside(int a, int b) {
    final px = (_x[a] + _x[b]) / 2, py = (_y[a] + _y[b]) / 2;
    var inside = false;
    var p = a;
    do {
      final n = _next[p];
      final x = _x[p], y = _y[p], ny = _y[n];
      if ((y > py) != (ny > py) && px < (_x[n] - x) * (py - y) / (ny - y) + x) {
        inside = !inside;
      }
      p = n;
    } while (p != a);
    return inside;
  }

  bool _crossesAny(int a, int b) {
    final i = _point[a], j = _point[b];
    var p = a;
    do {
      final n = _next[p];
      if (_point[p] != i &&
          _point[n] != i &&
          _point[p] != j &&
          _point[n] != j &&
          _crosses(p, n, a, b)) {
        return true;
      }
      p = n;
    } while (p != a);
    return false;
  }

  bool _crosses(int p1, int q1, int p2, int q2) {
    if (_same(p1, p2) && _same(q1, q2) || _same(p1, q2) && _same(p2, q1)) {
      return true;
    }
    final a = _side(p1, q1, p2), b = _side(p1, q1, q2);
    final c = _side(p2, q2, p1), d = _side(p2, q2, q1);
    return a != b && c != d ||
        a == 0 && _between(p1, p2, q1) ||
        b == 0 && _between(p1, q2, q1) ||
        c == 0 && _between(p2, p1, q2) ||
        d == 0 && _between(p2, q1, q2);
  }

  bool _between(int p, int q, int r) =>
      _x[q] <= math.max(_x[p], _x[r]) &&
      _x[q] >= math.min(_x[p], _x[r]) &&
      _y[q] <= math.max(_y[p], _y[r]) &&
      _y[q] >= math.min(_y[p], _y[r]);

  int _side(int p, int q, int r) {
    final area = _area(p, q, r);
    return area > 0
        ? 1
        : area < 0
        ? -1
        : 0;
  }

  /// Cuts off the corners where two edges near each other cross.
  int _cure(int from) {
    var start = from, p = from;
    do {
      final n = _next[p];
      final a = _prev[p], b = _next[n];
      if (!_same(a, b) &&
          _crosses(a, p, n, b) &&
          _seesInside(a, b) &&
          _seesInside(b, a)) {
        _triangle(a, p, b);
        _remove(p);
        _remove(n);
        p = start = b;
      }
      p = _next[p];
    } while (p != start);
    return _filter(p, -1);
  }

  bool _isEar(int ear) {
    final a = _prev[ear], c = _next[ear];
    if (_area(a, ear, c) >= 0) return false;
    for (var p = _next[c]; p != a; p = _next[p]) {
      if (_covers(a, ear, c, p)) return false;
    }
    return true;
  }

  /// Whether a corner that turns the other way, [p], is in the triangle.
  bool _covers(int a, int b, int c, int p) =>
      _inside(_x[a], _y[a], _x[b], _y[b], _x[c], _y[c], _x[p], _y[p]) &&
      _area(_prev[p], p, _next[p]) >= 0;

  bool _isEarHashed(int ear) {
    final a = _prev[ear], c = _next[ear];
    if (_area(a, ear, c) >= 0) return false;
    final ax = _x[a], bx = _x[ear], cx = _x[c];
    final ay = _y[a], by = _y[ear], cy = _y[c];
    final least = _along(
      math.min(ax, math.min(bx, cx)),
      math.min(ay, math.min(by, cy)),
    );
    final most = _along(
      math.max(ax, math.max(bx, cx)),
      math.max(ay, math.max(by, cy)),
    );
    var p = _prevZ[ear], n = _nextZ[ear];
    while (p >= 0 && _z[p] >= least && n >= 0 && _z[n] <= most) {
      if (p != a && p != c && _covers(a, ear, c, p)) return false;
      p = _prevZ[p];
      if (n != a && n != c && _covers(a, ear, c, n)) return false;
      n = _nextZ[n];
    }
    for (; p >= 0 && _z[p] >= least; p = _prevZ[p]) {
      if (p != a && p != c && _covers(a, ear, c, p)) return false;
    }
    for (; n >= 0 && _z[n] <= most; n = _nextZ[n]) {
      if (n != a && n != c && _covers(a, ear, c, n)) return false;
    }
    return true;
  }

  double _along(double x, double y) => real(
    _spread((32767 * (x - _minX) * _scale).toInt()) |
        (_spread((32767 * (y - _minY) * _scale).toInt()) << 1),
  );

  static int _spread(int v) {
    v = (v | (v << 8)) & 0x00FF00FF;
    v = (v | (v << 4)) & 0x0F0F0F0F;
    v = (v | (v << 2)) & 0x33333333;
    return (v | (v << 1)) & 0x55555555;
  }

  void _index(int start) {
    var p = start;
    do {
      if (_z[p] < 0) _z[p] = _along(_x[p], _y[p]);
      _prevZ[p] = _prev[p];
      p = _nextZ[p] = _next[p];
    } while (p != start);
    _nextZ[_prevZ[p]] = -1;
    _prevZ[p] = -1;
    _sort(p);
  }

  /// Sorts the corners linked from [list] by [_z], merging runs of them.
  void _sort(int list) {
    final z = _z, prevZ = _prevZ, nextZ = _nextZ;
    for (var run = 1, merges = 2; merges > 1; run *= 2) {
      var p = list, tail = -1;
      list = -1;
      merges = 0;
      while (p >= 0) {
        merges++;
        var q = p, ps = 0, qs = run;
        for (var i = 0; i < run && q >= 0; i++) {
          ps++;
          q = nextZ[q];
        }
        while (ps > 0 || (qs > 0 && q >= 0)) {
          final int e;
          if (ps > 0 && (qs == 0 || q < 0 || z[p] <= z[q])) {
            e = p;
            p = nextZ[p];
            ps--;
          } else {
            e = q;
            q = nextZ[q];
            qs--;
          }
          if (tail < 0) {
            list = e;
          } else {
            nextZ[tail] = e;
          }
          prevZ[e] = tail;
          tail = e;
        }
        p = q;
      }
      nextZ[tail] = -1;
    }
  }

  int _joinHoles(
    Float64List coords,
    int start,
    int count,
    List<int> holes,
    int outer,
  ) {
    final queue = <int>[];
    for (var h = 0; h < holes.length; h++) {
      final end = h + 1 < holes.length ? holes[h + 1] : count;
      final hole = _link(coords, start, holes[h], end, false);
      if (hole < 0) continue;
      if (hole == _next[hole]) _steiner[hole] = 1;
      queue.add(_leftmost(hole));
    }
    queue.sort((a, b) {
      final by = _x[a] - _x[b];
      return by > 0
          ? 1
          : by < 0
          ? -1
          : 0;
    });
    for (final hole in queue) {
      final to = _bridgeTo(hole, outer);
      if (to >= 0) {
        final b = _bridge(to, hole);
        _filter(to, _next[to]);
        _filter(b, _next[b]);
      }
      outer = _filter(outer, _next[outer]);
    }
    return outer;
  }

  /// Drops corners that are the one before or lie on a line, from [start] to
  /// [end], all round where that is below zero.
  int _filter(int start, int end) {
    if (end < 0) end = start;
    var p = start;
    bool again;
    do {
      again = false;
      final before = _prev[p], after = _next[p];
      if (_steiner[p] == 0 &&
          (_same(p, after) ||
              _same(before, p) ||
              _area(before, p, after) == 0)) {
        _remove(p);
        p = end = before;
        if (p == _next[p]) break;
        again = true;
      } else {
        p = after;
      }
    } while (again || p != end);
    return end;
  }

  bool _same(int a, int b) => _x[a] == _x[b] && _y[a] == _y[b];

  double _area(int p, int q, int r) {
    final x = _x[q], y = _y[q];
    return (y - _y[p]) * (_x[r] - x) - (x - _x[p]) * (_y[r] - y);
  }

  /// Links [a] with [b], so that one ring comes apart in two or two become
  /// one, and gives the second of the corners made for it.
  int _bridge(int a, int b) {
    final a2 = _corner(_point[a], _x[a], _y[a]);
    final b2 = _corner(_point[b], _x[b], _y[b]);
    final an = _next[a], bp = _prev[b];
    _next[a] = b;
    _prev[b] = a;
    _next[a2] = an;
    _prev[an] = a2;
    _next[b2] = a2;
    _prev[a2] = b2;
    _next[bp] = b2;
    _prev[b2] = bp;
    return b2;
  }

  /// The corner of [outer] to join the leftmost one of a [hole] with, as David
  /// Eberly finds it, or below zero.
  int _bridgeTo(int hole, int outer) {
    final hx = _x[hole], hy = _y[hole];
    var qx = -double.maxFinite;
    var m = -1;
    var p = outer;
    do {
      final n = _next[p];
      final px = _x[p], py = _y[p], nx = _x[n], ny = _y[n];
      if (hy <= py && hy >= ny) {
        final x = px + (hy - py) * (nx - px) / (ny - py);
        if (x <= hx && x > qx) {
          qx = x;
          if (x == hx) {
            if (hy == py) return p;
            if (hy == ny) return n;
          }
          m = px < nx ? p : n;
        }
      }
      p = n;
    } while (p != outer);
    if (m < 0 || hx == qx) return m;

    final stop = m;
    final mx = _x[m], my = _y[m];
    var least = double.maxFinite;
    p = m;
    do {
      final px = _x[p], py = _y[p];
      if (hx >= px &&
          px >= mx &&
          _inside(
            hy < my ? hx : qx,
            hy,
            mx,
            my,
            hy < my ? qx : hx,
            hy,
            px,
            py,
          )) {
        final slope = (hy - py).abs() / (hx - px);
        if (_seesInside(p, hole) &&
            (slope < least ||
                slope == least &&
                    (px > _x[m] || px == _x[m] && _holds(m, p)))) {
          m = p;
          least = slope;
        }
      }
      p = _next[p];
    } while (p != stop);
    return m;
  }

  bool _seesInside(int a, int b) => _area(_prev[a], a, _next[a]) < 0
      ? _area(a, b, _next[a]) >= 0 && _area(a, _prev[a], b) >= 0
      : _area(a, b, _prev[a]) < 0 || _area(a, _next[a], b) < 0;

  /// Whether the sector at [m] holds the one at [p] in the same place.
  bool _holds(int m, int p) =>
      _area(_prev[m], m, _prev[p]) < 0 && _area(_next[p], m, _next[m]) < 0;

  static bool _inside(
    double ax,
    double ay,
    double bx,
    double by,
    double cx,
    double cy,
    double px,
    double py,
  ) =>
      (cx - px) * (ay - py) - (ax - px) * (cy - py) >= 0 &&
      (ax - px) * (by - py) - (bx - px) * (ay - py) >= 0 &&
      (bx - px) * (cy - py) - (cx - px) * (by - py) >= 0;

  int _leftmost(int start) {
    var p = start, found = start;
    do {
      if (_x[p] < _x[found] || _x[p] == _x[found] && _y[p] < _y[found]) {
        found = p;
      }
      p = _next[p];
    } while (p != start);
    return found;
  }

  /// Links the points [from] to before [to], counted from [start], in a ring
  /// that turns the way it is asked to, and gives its last corner.
  int _link(Float64List coords, int start, int from, int to, bool clockwise) {
    var area = 0.0;
    for (var i = start + from, j = start + to - 1; i < start + to; j = i++) {
      area +=
          (coords[j * 2] - coords[i * 2]) *
          (coords[i * 2 + 1] + coords[j * 2 + 1]);
    }
    final onwards = clockwise == area > 0;
    var last = -1;
    for (var k = from; k < to; k++) {
      final point = onwards ? k : from + to - 1 - k;
      final at = (start + point) * 2;
      final p = _corner(point, coords[at], coords[at + 1]);
      if (last < 0) {
        _prev[p] = _next[p] = p;
      } else {
        final next = _next[last];
        _next[p] = next;
        _prev[p] = last;
        _prev[next] = p;
        _next[last] = p;
      }
      last = p;
    }
    if (last >= 0 && _same(last, _next[last])) {
      _remove(last);
      last = _next[last];
    }
    return last;
  }

  void _remove(int p) {
    final prev = _prev[p], next = _next[p];
    _prev[next] = prev;
    _next[prev] = next;
    final prevZ = _prevZ[p], nextZ = _nextZ[p];
    if (prevZ >= 0) _nextZ[prevZ] = nextZ;
    if (nextZ >= 0) _prevZ[nextZ] = prevZ;
  }

  int _corner(int point, double x, double y) {
    final p = _count++;
    if (p == _point.length) _grow(p * 2);
    _point[p] = point;
    _x[p] = x;
    _y[p] = y;
    _z[p] = -1;
    _prevZ[p] = _nextZ[p] = -1;
    _steiner[p] = 0;
    return p;
  }

  void _grow(int room) {
    final held = _point.length;
    Int32List ints(Int32List old) => Int32List(room)..setRange(0, held, old);
    Float64List floats(Float64List old) =>
        Float64List(room)..setRange(0, held, old);
    _point = ints(_point);
    _x = floats(_x);
    _y = floats(_y);
    _prev = ints(_prev);
    _next = ints(_next);
    _z = floats(_z);
    _prevZ = ints(_prevZ);
    _nextZ = ints(_nextZ);
    _steiner = Uint8List(room)..setRange(0, held, _steiner);
  }
}
