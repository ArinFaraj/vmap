import 'dart:typed_data';

import 'package:dart_earcut/dart_earcut.dart';

/// The triangles of the polygon [flat], x and y in turn, whose holes start
/// at the points [holes]: three points each. Most polygons of a city are
/// convex and have four corners, and get what [Earcut] gives them without
/// asking it.
List<int> triangulate(Float64List flat, List<int> holes) {
  if (holes.isEmpty) {
    if (flat.length == 8) {
      final a = _turn(flat, 0, 2, 4), b = _turn(flat, 2, 4, 6);
      final c = _turn(flat, 4, 6, 0), d = _turn(flat, 6, 0, 2);
      if (a > 0 && b > 0 && c > 0 && d > 0) return const [2, 3, 0, 0, 1, 2];
      if (a < 0 && b < 0 && c < 0 && d < 0) return const [1, 0, 3, 3, 2, 1];
    } else if (flat.length == 6) {
      final a = _turn(flat, 0, 2, 4);
      if (a > 0) return const [1, 2, 0];
      if (a < 0) return const [1, 0, 2];
    }
  }
  return Earcut.triangulateRaw(flat, holeIndices: holes);
}

double _turn(Float64List p, int a, int b, int c) =>
    (p[b] - p[a]) * (p[c + 1] - p[b + 1]) -
    (p[b + 1] - p[a + 1]) * (p[c] - p[b]);
