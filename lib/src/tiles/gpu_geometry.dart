import 'dart:math' as math;
import 'dart:typed_data';

/// Vertices and the indices of their triangles, built for the GPU. A
/// renderer that has them on the GPU lets them go: a tile's geometry is
/// most of its memory, and a second copy here doubles it.
///
/// Indices are 16 bit, so each run of them counts from a first vertex of
/// its own and reaches at most [maxVertices] from it.
abstract class GpuGeometry {
  GpuGeometry(Float32List vertices, Uint16List indices)
    : _vertices = vertices,
      _indices = indices,
      vertexBytes = vertices.lengthInBytes,
      indexCount = indices.length;

  /// One fewer than 16 bits hold: WebGL takes 65535 as the end of a strip.
  static const maxVertices = 65535;

  Float32List? _vertices;
  Uint16List? _indices;

  /// The vertices and the indices of their triangles, while [held].
  Float32List get vertices => _vertices!;
  Uint16List get indices => _indices!;

  /// The size of [vertices] and the length of [indices], which outlast
  /// them.
  final int vertexBytes, indexCount;

  /// Whether [vertices] and [indices] are here to draw from.
  bool get held => _vertices != null;

  void letGo() => _vertices = _indices = null;

  /// A tile coordinate in 17 bits, in eighths of a tile unit from
  /// [_least]: two tiles either way of the tile's corner, where MapLibre
  /// cuts geometry off too. The lowest and highest codes are left free.
  static int packPosition(double v) =>
      ((v - _least) * 8).round().clamp(1, positionCodes - 2);

  /// What a coordinate's code in the low bits of a float leaves is counted
  /// in.
  static const positionCodes = 1 << 17;
  static const _least = -8192.0;

  /// The coordinate [packPosition] gave [code].
  static double unpackPosition(int code) => code / 8 + _least;
}

/// Vertices and indices written straight into the lists a tile keeps: sized
/// right to begin with they are never copied.
class GeometryWriter {
  GeometryWriter(int floats, int indices)
    : _floats = Float32List(floats),
      _indices = Uint16List(indices);

  Float32List _floats;
  Uint16List _indices;
  int floatCount = 0, indexCount = 0;

  void add4(double a, double b, double c, double d) {
    if (floatCount + 4 > _floats.length) _growFloats(4);
    _floats
      ..[floatCount] = a
      ..[floatCount + 1] = b
      ..[floatCount + 2] = c
      ..[floatCount + 3] = d;
    floatCount += 4;
  }

  void add(double v) {
    if (floatCount + 1 > _floats.length) _growFloats(1);
    _floats[floatCount++] = v;
  }

  void index(int i) {
    assert(i >= 0 && i < GpuGeometry.maxVertices);
    if (indexCount == _indices.length) {
      _indices = Uint16List(math.max(64, indexCount * 2))
        ..setRange(0, indexCount, _indices);
    }
    _indices[indexCount++] = i;
  }

  void _growFloats(int more) {
    _floats = Float32List(math.max(floatCount + more, floatCount * 2))
      ..setRange(0, floatCount, _floats);
  }

  Float32List takeVertices() =>
      floatCount == _floats.length ? _floats : _floats.sublist(0, floatCount);

  Uint16List takeIndices() => indexCount == _indices.length
      ? _indices
      : _indices.sublist(0, indexCount);
}

/// The runs of [indices] that each reach fewer than [GpuGeometry.maxVertices]
/// vertices past their lowest: the first index, the end, the lowest vertex
/// and one past the highest. For what `Subdivider` cuts, whose every piece
/// is a fan around its own first vertex, in order.
Iterable<(int, int, int, int)> indexRuns(List<int> indices) sync* {
  var from = 0, low = 0, high = 0;
  for (var t = 0; t + 2 < indices.length; t += 3) {
    final last = indices[t + 2];
    if (last - low >= GpuGeometry.maxVertices) {
      yield (from, t, low, high);
      from = t;
      low = indices[t];
    }
    high = last + 1;
  }
  if (from < indices.length) yield (from, indices.length, low, high);
}
