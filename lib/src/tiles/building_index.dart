import 'dart:math' as math;
import 'dart:typed_data';

import 'built_tile.dart';
import 'typed_buffer.dart';

/// One tile's buildings in a 16 by 16 grid of cells by their bounds, made
/// with them on the tile worker, for asking what a line on the ground runs
/// into without walking every wall.
class BuildingIndex {
  BuildingIndex(this.bounds, this.cellStart, this.cellItems, this.cellTallest);

  /// Indexes the buildings described by [info], with their [walls], as
  /// [BuiltExtrusion] holds them.
  factory BuildingIndex.of(Float32List walls, Float32List info) {
    final n = info.length ~/ _stride;
    final bounds = Float32List(n * 4);
    final cellTallest = Float32List(_cells * _cells);
    final counts = Int32List(_cells * _cells);
    for (var b = 0; b < n; b++) {
      final i = b * _stride;
      final first = info[i + 4].toInt(), count = info[i + 5].toInt();
      var x0 = double.infinity, y0 = double.infinity;
      var x1 = -double.infinity, y1 = -double.infinity;
      for (var w = first; w < first + count; w++) {
        x0 = math.min(x0, walls[w * 4]);
        x1 = math.max(x1, walls[w * 4]);
        y0 = math.min(y0, walls[w * 4 + 1]);
        y1 = math.max(y1, walls[w * 4 + 1]);
      }
      bounds
        ..[b * 4] = x0
        ..[b * 4 + 1] = y0
        ..[b * 4 + 2] = x1
        ..[b * 4 + 3] = y1;
      for (var cy = _cell(y0); cy <= _cell(y1); cy++) {
        for (var cx = _cell(x0); cx <= _cell(x1); cx++) {
          final c = cy * _cells + cx;
          counts[c]++;
          cellTallest[c] = math.max(cellTallest[c], info[i]);
        }
      }
    }
    final cellStart = Float32List(_cells * _cells + 1);
    for (var c = 0; c < _cells * _cells; c++) {
      cellStart[c + 1] = cellStart[c] + counts[c];
    }
    final cellItems = Float32List(cellStart[_cells * _cells].toInt());
    final filled = Int32List(_cells * _cells);
    for (var b = 0; b < n; b++) {
      for (
        var cy = _cell(bounds[b * 4 + 1]);
        cy <= _cell(bounds[b * 4 + 3]);
        cy++
      ) {
        for (
          var cx = _cell(bounds[b * 4]);
          cx <= _cell(bounds[b * 4 + 2]);
          cx++
        ) {
          final c = cy * _cells + cx;
          cellItems[cellStart[c].toInt() + filled[c]++] = real(b);
        }
      }
    }
    return BuildingIndex(bounds, cellStart, cellItems, cellTallest);
  }

  static const _stride = 12;

  /// Per building its bounds as x0, y0, x1, y1 in tile units.
  final Float32List bounds;

  /// Per cell, where its buildings start in [cellItems], and one more entry
  /// for the end.
  final Float32List cellStart;
  final Float32List cellItems;

  /// Per cell, the height in metres of its tallest building.
  final Float32List cellTallest;

  /// The bounds of all its buildings.
  late final ({double left, double top, double right, double bottom}) _reach =
      _bounds();

  ({double left, double top, double right, double bottom}) _bounds() {
    var left = double.infinity, top = double.infinity;
    var right = -double.infinity, bottom = -double.infinity;
    for (var i = 0; i < bounds.length; i += 4) {
      left = math.min(left, bounds[i]);
      top = math.min(top, bounds[i + 1]);
      right = math.max(right, bounds[i + 2]);
      bottom = math.max(bottom, bounds[i + 3]);
    }
    return (left: left, top: top, right: right, bottom: bottom);
  }

  /// The bounds of every [_run] and every [_block] walls in turn, as
  /// [bounds] holds those of a building: tiles merge many buildings of one
  /// height into one with thousands of walls.
  Float32List? _runs, _blocks;
  static const _run = 8, _block = 64;

  static Float32List _boundsOf(Float32List walls, int run) {
    final n = walls.length ~/ 4;
    final boxes = Float32List((n + run - 1) ~/ run * 4);
    for (var r = 0; r < boxes.length; r += 4) {
      final first = r * run, last = math.min(first + run * 4, n * 4);
      var x0 = walls[first], y0 = walls[first + 1], x1 = x0, y1 = y0;
      for (var i = first; i < last; i += 2) {
        final x = walls[i], y = walls[i + 1];
        if (x < x0) x0 = x;
        if (x > x1) x1 = x;
        if (y < y0) y0 = y;
        if (y > y1) y1 = y;
      }
      boxes
        ..[r] = x0
        ..[r + 1] = y0
        ..[r + 2] = x1
        ..[r + 3] = y1;
    }
    return boxes;
  }

  late final double tallest = cellTallest.fold(0.0, math.max);
  late final Int32List _seen = Int32List(bounds.length ~/ 4);
  int _stamp = 0;

  static const _cells = 16;
  static const _cellSize = tileExtent / _cells;

  static int _cell(double v) {
    final c = (v / tileExtent * _cells).floor();
    return c < 0 ? 0 : (c >= _cells ? _cells - 1 : c);
  }

  /// The height in metres of the building that ground point [x], [y], in
  /// tile units, stands in, or 0.
  double roofAt(Float32List walls, Float32List info, double x, double y) {
    if (x < 0 || y < 0 || x >= tileExtent || y >= tileExtent) return 0;
    var roof = 0.0;
    final c = _cell(y) * _cells + _cell(x);
    for (var k = cellStart[c].toInt(); k < cellStart[c + 1].toInt(); k++) {
      final b = cellItems[k].toInt();
      if (x < bounds[b * 4] ||
          y < bounds[b * 4 + 1] ||
          x > bounds[b * 4 + 2] ||
          y > bounds[b * 4 + 3]) {
        continue;
      }
      if (_inside(walls, info, b, x, y)) {
        roof = math.max(roof, info[b * _stride]);
      }
    }
    return roof;
  }

  /// Whether a wall crosses the stretch from [ax], [ay] to [bx], [by] in
  /// tile units above the line's height there: [standing] world pixels at
  /// its start, rising by [slope] for each world pixel along it, [scale]
  /// tile units a world pixel.
  bool blocks(
    Float32List walls,
    Float32List info,
    double ax,
    double ay,
    double bx,
    double by,
    double standing,
    double slope,
    double scale,
    double perMetre,
  ) {
    final minX = math.min(ax, bx), maxX = math.max(ax, bx);
    final minY = math.min(ay, by), maxY = math.max(ay, by);
    if (maxX < 0 || maxY < 0 || minX >= tileExtent || minY >= tileExtent) {
      return false;
    }
    final all = _reach;
    if (maxX < all.left ||
        maxY < all.top ||
        minX > all.right ||
        minY > all.bottom) {
      return false;
    }
    return _crosses(
      walls,
      info,
      ax,
      ay,
      bx,
      by,
      standing,
      slope,
      scale,
      perMetre,
    );
  }

  bool _crosses(
    Float32List walls,
    Float32List info,
    double ax,
    double ay,
    double bx,
    double by,
    double standing,
    double slope,
    double scale,
    double perMetre,
  ) {
    final minX = math.min(ax, bx), maxX = math.max(ax, bx);
    final minY = math.min(ay, by), maxY = math.max(ay, by);
    _stamp++;
    final ex = bx - ax, ey = by - ay;
    final length = math.sqrt(ex * ex + ey * ey);
    if (length == 0) return false;
    // The line only rises away from the point, so a building, or a cell of
    // them, lower than the line at its nearest edge cannot reach over it.
    double nearest(double x0, double y0, double x1, double y1) {
      final dx = ax < x0 ? x0 - ax : (ax > x1 ? ax - x1 : 0.0);
      final dy = ay < y0 ? y0 - ay : (ay > y1 ? ay - y1 : 0.0);
      return math.sqrt(dx * dx + dy * dy);
    }

    final absX = ex.abs(), absY = ey.abs();
    bool misses(double x0, double y0, double x1, double y1) =>
        (ex * (y0 + y1 - 2 * ay) - ey * (x0 + x1 - 2 * ax)).abs() >
        absX * (y1 - y0) + absY * (x1 - x0) + 1;

    double lineAt(double along) => standing + along / scale * slope;

    final all = _reach;
    if (misses(all.left, all.top, all.right, all.bottom)) return false;
    final runs = _runs ??= _boundsOf(walls, _run);
    final blocks = _blocks ??= _boundsOf(walls, _block);
    // Whether the line passes the box at [i], or stands above [height] there.
    bool apart(Float32List boxes, int i, double height) {
      final x0 = boxes[i], y0 = boxes[i + 1];
      final x1 = boxes[i + 2], y1 = boxes[i + 3];
      return maxX < x0 ||
          maxY < y0 ||
          minX > x1 ||
          minY > y1 ||
          misses(x0, y0, x1, y1) ||
          height <= lineAt(nearest(x0, y0, x1, y1));
    }

    final lastRow = _cell(maxY);
    for (var cy = _cell(minY); cy <= lastRow; cy++) {
      // Where the line is in this row; the rows and cells at the tile's
      // edge also hold what reaches past it.
      var from = minX, to = maxX;
      if (absY > 1e-6) {
        final top = cy == 0 ? minY : math.max(minY, cy * _cellSize);
        final bottom = cy == _cells - 1
            ? maxY
            : math.min(maxY, (cy + 1) * _cellSize);
        final p = ax + (top - ay) / ey * ex, q = ax + (bottom - ay) / ey * ex;
        from = math.max(minX, math.min(p, q) - 1);
        to = math.min(maxX, math.max(p, q) + 1);
      }
      final lastCell = _cell(to);
      for (var cx = _cell(from); cx <= lastCell; cx++) {
        final c = cy * _cells + cx;
        final x0 = cx.toDouble() * _cellSize, y0 = cy.toDouble() * _cellSize;
        final cellNear = nearest(x0, y0, x0 + _cellSize, y0 + _cellSize);
        if (cellTallest[c] * perMetre <= lineAt(cellNear)) continue;
        for (var k = cellStart[c].toInt(); k < cellStart[c + 1].toInt(); k++) {
          final b = cellItems[k].toInt();
          if (_seen[b] == _stamp) continue;
          _seen[b] = _stamp;
          if (maxX < bounds[b * 4] ||
              maxY < bounds[b * 4 + 1] ||
              minX > bounds[b * 4 + 2] ||
              minY > bounds[b * 4 + 3] ||
              misses(
                bounds[b * 4],
                bounds[b * 4 + 1],
                bounds[b * 4 + 2],
                bounds[b * 4 + 3],
              )) {
            continue;
          }
          final i = b * _stride;
          final height = info[i] * perMetre;
          final near = nearest(
            bounds[b * 4],
            bounds[b * 4 + 1],
            bounds[b * 4 + 2],
            bounds[b * 4 + 3],
          );
          if (height <= lineAt(near)) continue;
          final first = info[i + 4].toInt(), count = info[i + 5].toInt();
          for (var w = first; w < first + count; w++) {
            if (w == first || w % _run == 0) {
              if ((w == first || w % _block == 0) &&
                  apart(blocks, w ~/ _block * 4, height)) {
                w += _block - 1 - w % _block;
                continue;
              }
              if (apart(runs, w ~/ _run * 4, height)) {
                w += _run - 1 - w % _run;
                continue;
              }
            }
            final t = _cross(
              ax,
              ay,
              ex,
              ey,
              walls[w * 4],
              walls[w * 4 + 1],
              walls[w * 4 + 2],
              walls[w * 4 + 3],
            );
            if (t >= 0 && height > lineAt(t * length)) return true;
          }
        }
      }
    }
    return false;
  }

  /// Where along the stretch from ([ax], [ay]) by ([ex], [ey]) it crosses
  /// the segment from ([x0], [y0]) to ([x1], [y1]), from 0 to 1, or -1.
  static double _cross(
    double ax,
    double ay,
    double ex,
    double ey,
    double x0,
    double y0,
    double x1,
    double y1,
  ) {
    final fx = x1 - x0, fy = y1 - y0;
    final den = ex * fy - ey * fx;
    if (den == 0) return -1;
    final gx = x0 - ax, gy = y0 - ay;
    final t = (gx * fy - gy * fx) / den;
    final s = (gx * ey - gy * ex) / den;
    if (t <= 0 || t > 1 || s < 0 || s > 1) return -1;
    return t;
  }

  /// Even-odd test of [x], [y] against building [b]'s walls, passing over
  /// blocks and runs of them that no line from there to the right crosses.
  bool _inside(Float32List walls, Float32List info, int b, double x, double y) {
    final i = b * _stride;
    final first = info[i + 4].toInt(), count = info[i + 5].toInt();
    final runs = _runs ??= _boundsOf(walls, _run);
    final blocks = _blocks ??= _boundsOf(walls, _block);
    bool apart(Float32List boxes, int i) =>
        y < boxes[i + 1] || y > boxes[i + 3] || x > boxes[i + 2];
    var inside = false;
    for (var w = first; w < first + count; w++) {
      if (w == first || w % _run == 0) {
        if ((w == first || w % _block == 0) && apart(blocks, w ~/ _block * 4)) {
          w += _block - 1 - w % _block;
          continue;
        }
        if (apart(runs, w ~/ _run * 4)) {
          w += _run - 1 - w % _run;
          continue;
        }
      }
      final x0 = walls[w * 4], y0 = walls[w * 4 + 1];
      final x1 = walls[w * 4 + 2], y1 = walls[w * 4 + 3];
      if ((y0 > y) != (y1 > y) && x < (x1 - x0) * (y - y0) / (y1 - y0) + x0) {
        inside = !inside;
      }
    }
    return inside;
  }
}
