import 'dart:typed_data';

import 'earcut.dart';
import 'typed_buffer.dart';

final Earcut _earcut = Earcut();
final IndexBuffer _triangles = IndexBuffer(1024);

/// The triangles of the polygon with the points [start] to before [end] of
/// [coords], x and y in turn, whose holes start at the points [holes], counted
/// from [start]: three points each, good until the next polygon. Most polygons
/// of a city are convex and have four corners, and get what [Earcut] gives
/// them without asking it.
IndexBuffer triangulate(
  Float64List coords,
  int start,
  int end,
  List<int> holes,
) {
  final out = _triangles..length = 0;
  if (holes.isEmpty) {
    final count = end - start, o = start * 2;
    if (count == 4) {
      final a = _turn(coords, o, o + 2, o + 4);
      final b = _turn(coords, o + 2, o + 4, o + 6);
      final c = _turn(coords, o + 4, o + 6, o);
      final d = _turn(coords, o + 6, o, o + 2);
      if (a > 0 && b > 0 && c > 0 && d > 0) {
        return out
          ..add3(2, 3, 0)
          ..add3(0, 1, 2);
      }
      if (a < 0 && b < 0 && c < 0 && d < 0) {
        return out
          ..add3(1, 0, 3)
          ..add3(3, 2, 1);
      }
    } else if (count == 3) {
      final a = _turn(coords, o, o + 2, o + 4);
      if (a > 0) return out..add3(1, 2, 0);
      if (a < 0) return out..add3(1, 0, 2);
    }
  }
  _earcut.cut(coords, start, end, holes, out);
  return out;
}

double _turn(Float64List p, int a, int b, int c) =>
    (p[b] - p[a]) * (p[c + 1] - p[b + 1]) -
    (p[b + 1] - p[a + 1]) * (p[c] - p[b]);
