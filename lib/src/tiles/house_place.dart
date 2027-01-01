import 'dart:math' as math;

/// Where a house stands and how much it covers, from the corners [from] up to
/// [to] of its outline in [coords], in the units of a tile [extent] wide. The
/// closing point is left out of them.
///
/// Every tile with a part of the house finds the same. A tile holds a little of
/// what is past its edge and no more, so a long hall is another shape in each
/// of two tiles. What both have is where its walls cross the edge between them:
/// the middle of that is where it stands then, and it covers the square of its
/// width there.
({int x, int y, double area}) housePlace(
  List<double> coords,
  int from,
  int to,
  double extent,
) {
  var sumX = 0.0, sumY = 0.0, twice = 0.0;
  var minX = double.infinity, minY = double.infinity;
  var maxX = -double.infinity, maxY = -double.infinity;
  for (var i = from, j = to - 1; i < to; j = i, i++) {
    final x = coords[i * 2], y = coords[i * 2 + 1];
    sumX += x;
    sumY += y;
    twice += coords[j * 2] * y - x * coords[j * 2 + 1];
    minX = math.min(minX, x);
    maxX = math.max(maxX, x);
    minY = math.min(minY, y);
    maxY = math.max(maxY, y);
  }
  final mask = extent.toInt() - 1;
  for (final edge in [0.0, extent]) {
    if (minX < edge && maxX > edge) {
      final (at, width) = _crossing(coords, from, to, 0, edge);
      return (x: 0, y: at & mask, area: width * width);
    }
  }
  for (final edge in [0.0, extent]) {
    if (minY < edge && maxY > edge) {
      final (at, width) = _crossing(coords, from, to, 1, edge);
      return (x: at & mask, y: 0, area: width * width);
    }
  }
  return (
    x: (sumX / (to - from)).floor() & mask,
    y: (sumY / (to - from)).floor() & mask,
    area: twice.abs() / 2,
  );
}

/// How coarse a place on an edge is. The corners of a part are rounded, which
/// moves where a wall crosses by a unit.
const _step = 32;

/// The middle of where the outline crosses [edge] of [axis], and how wide it is
/// there.
(int, double) _crossing(
  List<double> coords,
  int from,
  int to,
  int axis,
  double edge,
) {
  var low = double.infinity, high = -double.infinity;
  for (var i = from, j = to - 1; i < to; j = i, i++) {
    final a = coords[j * 2 + axis], b = coords[i * 2 + axis];
    if ((a < edge) == (b < edge)) continue;
    final start = coords[j * 2 + 1 - axis], end = coords[i * 2 + 1 - axis];
    final at = start + (end - start) * (edge - a) / (b - a);
    low = math.min(low, at);
    high = math.max(high, at);
  }
  return (((low + high) / 2 / _step).floor() * _step, high - low);
}
