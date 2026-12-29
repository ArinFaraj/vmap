import 'dart:math' as math;

import 'package:latlong2/latlong.dart' show LatLng;

import '../camera/mercator.dart';

/// Places as the shaders of routes and moving things read them: the world cut
/// into [cells] by [cells], and of a place its cell and how far it is into it.
/// Three floats then hold a place to about a millimetre, where two would lose
/// metres.
abstract final class Places {
  static const cells = 2048;

  /// The columns a cell's code has room for: a world to the left of the map's
  /// own and two to its right, for ways that cross its edge.
  static const _columns = 8192;

  /// Writes the place [x], [y] in fractions of the world at [at] of [out].
  static void write(List<double> out, int at, double x, double y) {
    final cx = x * cells, cy = y.clamp(0.0, 1.0) * cells;
    final column = cx.floorToDouble();
    final row = math.min(cy.floorToDouble(), cells - 1.0);
    out
      ..[at] = cx - column
      ..[at + 1] = cy - row
      ..[at + 2] = (column + cells).clamp(0.0, _columns - 1.0) + row * _columns;
  }

  /// The column code of cell [column], as [write] packs it.
  static double columnCode(double column) => column + cells;

  /// [x], a fraction of the world, moved by whole worlds to be nearest [to].
  static double nearest(double x, double to) => x + (to - x).roundToDouble();
}

const _earthRadius = 6371008.8;

/// The metres between two places along the ground.
double metresBetween(LatLng a, LatLng b) {
  const rad = math.pi / 180;
  final s = math.sin((b.latitude - a.latitude) * rad / 2);
  final t = math.sin((b.longitude - a.longitude) * rad / 2);
  final h =
      s * s + math.cos(a.latitude * rad) * math.cos(b.latitude * rad) * t * t;
  return 2 * _earthRadius * math.asin(math.min(1, math.sqrt(h)));
}

/// The place at [x], [y] in fractions of the world, on the map's own world.
LatLng placeAtWorld(double x, double y) =>
    LatLng(latitudeAt(y), longitudeAt(x - x.floorToDouble()));

/// Degrees clockwise from north on the way [dx], [dy] of the world's fractions.
double headingOf(double dx, double dy) =>
    (math.atan2(dx, -dy) * 180 / math.pi) % 360;
