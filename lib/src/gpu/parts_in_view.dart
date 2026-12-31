import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Rect;

import '../tiles/extrusion.dart';

/// The parts of one tile's buildings that something looking at it may see, as
/// runs of the indices.
class PartsInView {
  /// The runs, three numbers each: the piece, the first index and how many.
  final List<int> runs = [];

  /// How many vertices they have.
  int vertices = 0;

  /// What they were last found for.
  int _frame = -1;
  double _left = 0, _top = 0, _size = 0;

  /// Whether they were found in [frame] for the tile at [left], [top], [size]
  /// wide, noting that they are from now on.
  bool foundFor(int frame, double left, double top, double size) {
    if (frame == _frame && left == _left && top == _top && size == _size) {
      return true;
    }
    _frame = frame;
    _left = left;
    _top = top;
    _size = size;
    return false;
  }

  /// Takes all of [buildings].
  void all(BuiltExtrusion buildings) {
    runs.clear();
    vertices = buildings.vertexCount;
    final pieces = buildings.pieces;
    for (var p = 0; p < pieces.length; p += 3) {
      runs
        ..add(p ~/ 3)
        ..add(pieces[p + 1])
        ..add(pieces[p + 2]);
    }
  }

  /// Takes the parts of [buildings] that reach into [sight], or with [roofs]
  /// their roofs alone where they are apart. What lies between two runs is
  /// taken too where that is at most [over] indices and saves a draw; it is not
  /// in [vertices].
  void look(
    BuiltExtrusion buildings,
    PartSight sight, {
    bool roofs = false,
    int over = 0,
  }) {
    final parts = buildings.parts;
    if (parts.isEmpty) return all(buildings);
    runs.clear();
    vertices = 0;
    for (var p = 0; p < parts.length; p += BuiltExtrusion.partStride) {
      if (!sight.reaches(parts, p + 4)) continue;
      final piece = parts[p].toInt();
      var first = parts[p + 1].toInt(), count = parts[p + 2].toInt();
      if (roofs) {
        final walls = count - parts[p + 9].toInt();
        first += walls;
        count -= walls;
        if (count == 0) continue;
      }
      vertices += parts[p + 3].toInt();
      final last = runs.length - 3;
      final between = last >= 0 && runs[last] == piece
          ? first - runs[last + 1] - runs[last + 2]
          : -1;
      if (between >= 0 && between <= over) {
        runs[last + 2] += between + count;
      } else {
        runs
          ..add(piece)
          ..add(first)
          ..add(count);
      }
    }
  }
}

/// The four sides of what is looked into, as planes over a tile: its units
/// across and metres up.
class PartSight {
  final Float64List _planes = Float64List(16);
  double _low = 0, _high = 0, _taller = 1;
  double _eyeX = 0, _eyeY = 0, _reach = double.infinity;

  /// Looks through [clip] at the tile with its corner at [left], [top], its
  /// units [scale] and metres [perMetre] long, on ground from [low] to [high]
  /// metres up. Buildings may be drawn up to [taller] times as tall as they are.
  void through(
    Float64List clip, {
    required double left,
    required double top,
    required double scale,
    required double perMetre,
    double low = 0,
    double high = 0,
    double taller = 1,
  }) {
    for (var side = 0; side < 4; side++) {
      final row = side >> 1, sign = side.isEven ? 1.0 : -1.0;
      final x = clip[3] + sign * clip[row];
      final y = clip[7] + sign * clip[4 + row];
      final z = clip[11] + sign * clip[8 + row];
      final w = clip[15] + sign * clip[12 + row];
      _planes
        ..[side * 4] = x * scale
        ..[side * 4 + 1] = y * scale
        ..[side * 4 + 2] = z * perMetre
        ..[side * 4 + 3] = x * left + y * top + w;
    }
    _low = low;
    _high = high;
    _taller = taller;
    _reach = double.infinity;
  }

  /// Leaves out what is farther than [reach] tile units from [x], [y].
  void within(double x, double y, double reach) {
    _eyeX = x;
    _eyeY = y;
    _reach = reach;
  }

  /// Looks straight down at [onto], in which the tile's corner is at [left], [top] and a unit of it [unit] long, and a metre up moves
  /// by [leanX], [leanY].
  void down({
    required Rect onto,
    required double left,
    required double top,
    required double unit,
    required double leanX,
    required double leanY,
  }) {
    _planes
      ..setAll(0, [unit, 0, leanX, left - onto.left])
      ..setAll(4, [-unit, 0, -leanX, onto.right - left])
      ..setAll(8, [0, unit, leanY, top - onto.top])
      ..setAll(12, [0, -unit, -leanY, onto.bottom - top]);
    _low = _high = 0;
    _taller = 1;
    _reach = double.infinity;
  }

  /// Whether the box in [bounds] from [at], as x0, y0, x1, y1 and how tall,
  /// may be seen.
  bool reaches(Float32List bounds, int at) {
    final x0 = bounds[at], y0 = bounds[at + 1];
    final x1 = bounds[at + 2], y1 = bounds[at + 3];
    final top = _high + bounds[at + 4] * _taller;
    for (var p = 0; p < 16; p += 4) {
      final a = _planes[p], b = _planes[p + 1], c = _planes[p + 2];
      final most =
          a * (a > 0 ? x1 : x0) +
          b * (b > 0 ? y1 : y0) +
          c * (c > 0 ? top : _low) +
          _planes[p + 3];
      if (most < 0) return false;
    }
    if (_reach == double.infinity) return true;
    final dx = math.max(0, math.max(x0 - _eyeX, _eyeX - x1));
    final dy = math.max(0, math.max(y0 - _eyeY, _eyeY - y1));
    return dx * dx + dy * dy < _reach * _reach;
  }
}
