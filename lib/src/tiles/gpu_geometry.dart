import 'dart:math' as math;
import 'dart:typed_data';

import '../platform.dart' show packCopies;
import 'typed_buffer.dart';

/// Vertices and the indices of their triangles, built for the GPU. A
/// renderer that has them on the GPU lets them go: a tile's geometry is
/// most of its memory, and a second copy here doubles it.
///
/// Indices are 16 bit where that names every vertex and 32 bit in a denser
/// tile, so either is drawn in one piece.
abstract class GpuGeometry {
  GpuGeometry(Float32List vertices, TypedDataList<int> indices)
    : _vertices = vertices,
      _indices = indices,
      vertexBytes = vertices.lengthInBytes,
      indexCount = indices.length,
      indexSize = indices.elementSizeInBytes;

  /// The most vertices 16 bit indices name: WebGL takes 65535 as the end of
  /// a strip.
  static const shortVertices = 65535;

  Float32List? _vertices;
  TypedDataList<int>? _indices;

  /// The vertices and the indices of their triangles, while [held].
  Float32List get vertices => _vertices!;
  TypedDataList<int> get indices => _indices!;

  /// The size of [vertices], the length of [indices] and the bytes each
  /// takes, 2 or 4, which outlast them.
  final int vertexBytes, indexCount, indexSize;

  /// Whether [vertices] and [indices] are here to draw from.
  bool get held => _vertices != null;

  /// [indices] in 16 bits though they name more vertices than that tells
  /// apart, with their pages: where each starts among them and the vertex it
  /// counts from. The first [triangles] go three together, the rest two. Null
  /// where that takes too many pages to be worth their draws.
  static (Uint16List, Int32List)? paged(
    TypedDataList<int> indices,
    int triangles, {
    Uint16List Function(int) lend = Uint16List.new,
  }) {
    final count = indices.length;
    final short = lend(count);
    final pages = <int>[];
    var start = 0, low = 0, high = -1;
    void close(int end) {
      pages.addAll([start, low]);
      for (var i = start; i < end; i++) {
        short[i] = indices[i] - low;
      }
    }

    for (var at = 0; at < count;) {
      final end = at + (at < triangles ? 3 : 2);
      var least = indices[at], most = least;
      for (var i = at + 1; i < end; i++) {
        final v = indices[i];
        if (v < least) least = v;
        if (v > most) most = v;
      }
      if (most - least >= shortVertices) return null;
      final lower = math.min(low, least), upper = math.max(high, most);
      if (at > start && upper - lower < shortVertices) {
        low = lower;
        high = upper;
      } else {
        if (at > start) close(at);
        if (pages.length > count ~/ pagedIndices * 2 + 2) return null;
        start = at;
        low = least;
        high = most;
      }
      at = end;
    }
    close(count);
    return (Uint16List.sublistView(short, 0, count), Int32List.fromList(pages));
  }

  /// The indices a page has to have on average, past the first two.
  static const pagedIndices = 16384;

  void letGo() {
    _vertices = _indices = null;
    written = null;
  }

  /// Gives back the lists this was written in, once it has been sent to another
  /// isolate as a copy. It is not [held] from then on.
  void sent() {
    if (!packCopies) return;
    final writer = written;
    letGo();
    writer?.release();
  }

  /// What it was written with, whose lists it still reads.
  GeometryWriter? written;

  /// A tile coordinate in 17 bits, in eighths of a tile unit from
  /// [_least]: two tiles either way of the tile's corner, where MapLibre
  /// cuts geometry off too. The lowest and highest codes are left free.
  static int packPosition(double v) {
    final code = nearest((v - _least) * 8);
    return code < 1
        ? 1
        : code > positionCodes - 2
        ? positionCodes - 2
        : code;
  }

  /// [v] rounded as `round` rounds it, which is a slow call in JavaScript.
  static int nearest(double v) =>
      v < 0 ? -(0.5 - v).toInt() : (v + 0.5).toInt();

  /// What a coordinate's code in the low bits of a float leaves is counted
  /// in.
  static const positionCodes = 1 << 17;
  static const _least = -8192.0;

  /// The coordinate [packPosition] gave [code].
  static double unpackPosition(int code) => code / 8 + _least;
}

/// Vertices and indices written straight into the lists a tile keeps, which
/// are made anew only when they turn out too small.
class GeometryWriter {
  /// Expects about [vertices] of [stride] floats and [indices].
  GeometryWriter(this.stride, int vertices, int indices)
    : _floats = _floatsFor(vertices * stride),
      _shorts = vertices > GpuGeometry.shortVertices
          ? null
          : _shortsFor(indices),
      _words = _wordsFor(vertices > GpuGeometry.shortVertices ? indices : 0);

  // Where what is written goes on as it is, no list is longer than it has to be.
  static Float32List _floatsFor(int n) =>
      packCopies ? Spares.floats.take(n) : Float32List(n);
  static Uint16List _shortsFor(int n) =>
      packCopies ? Spares.shorts.take(n) : Uint16List(n);
  static Uint32List _wordsFor(int n) =>
      packCopies ? Spares.words.take(n) : Uint32List(n);

  final List<Uint16List> _lent = [];

  /// A list for [n] indices kept beside these, given back with them.
  Uint16List lend(int n) {
    final list = _shortsFor(n);
    _lent.add(list);
    return list;
  }

  /// Gives the lists back: nothing may still look at what was written.
  void release() {
    Spares.floats.give(_floats);
    if (_shorts case final shorts?) Spares.shorts.give(shorts);
    Spares.words.give(_words);
    _lent
      ..forEach(Spares.shorts.give)
      ..clear();
    _floats = Float32List(0);
    _shorts = Uint16List(0);
    _words = Uint32List(0);
    _floatCount = indexCount = 0;
  }

  /// Floats a vertex takes.
  final int stride;

  Float32List _floats;

  /// The indices while 16 bits hold them all, and [_words] once not.
  Uint16List? _shorts;
  Uint32List _words;
  int _floatCount = 0;
  int indexCount = 0;

  int get vertexCount => _floatCount ~/ stride;

  void add4(double a, double b, double c, double d) {
    if (_floatCount + 4 > _floats.length) _growFloats(4);
    _floats
      ..[_floatCount] = a
      ..[_floatCount + 1] = b
      ..[_floatCount + 2] = c
      ..[_floatCount + 3] = d;
    _floatCount += 4;
  }

  void add(double v) {
    if (_floatCount == _floats.length) _growFloats(1);
    _floats[_floatCount++] = v;
  }

  void triangle(int a, int b, int c) {
    final shorts = _shorts, n = indexCount;
    if (shorts != null &&
        n + 3 <= shorts.length &&
        a < GpuGeometry.shortVertices &&
        b < GpuGeometry.shortVertices &&
        c < GpuGeometry.shortVertices) {
      shorts
        ..[n] = a
        ..[n + 1] = b
        ..[n + 2] = c;
      indexCount = n + 3;
      return;
    }
    index(a);
    index(b);
    index(c);
  }

  void index(int i) {
    final shorts = _shorts;
    if (shorts != null) {
      if (i < GpuGeometry.shortVertices && indexCount < shorts.length) {
        shorts[indexCount++] = i;
        return;
      }
      if (i < GpuGeometry.shortVertices) {
        (_shorts = _shortsFor(_more(indexCount)))
          ..setRange(0, indexCount, shorts)
          ..[indexCount++] = i;
        Spares.shorts.give(shorts);
        return;
      }
      _words = _wordsFor(_more(indexCount))..setRange(0, indexCount, shorts);
      _shorts = null;
      Spares.shorts.give(shorts);
    } else if (indexCount == _words.length) {
      final old = _words;
      _words = _wordsFor(_more(indexCount))..setRange(0, indexCount, old);
      Spares.words.give(old);
    }
    _words[indexCount++] = i;
  }

  /// Writes the vertices from [from] to before [to] again, their first
  /// float [first] more and their second [second] more.
  void repeatVertices(int from, int to, double first, double second) {
    final at = _floatCount, n = (to - from) * stride;
    if (at + n > _floats.length) _growFloats(n);
    _floats.setRange(at, at + n, _floats, from * stride);
    for (var o = at; o < at + n; o += stride) {
      _floats[o] += first;
      _floats[o + 1] += second;
    }
    _floatCount += n;
  }

  /// Writes the indices from [from] to before [to] again, each [shift] more.
  void repeatIndices(int from, int to, int shift) {
    for (var i = from; i < to; i++) {
      index((_shorts?[i] ?? _words[i]) + shift);
    }
  }

  /// Float [part] of a vertex written.
  double at(int vertex, int part) => _floats[vertex * stride + part];

  /// Drops the vertices from [count] on.
  void dropVertices(int count) => _floatCount = count * stride;

  void _growFloats(int more) {
    final old = _floats;
    _floats = _floatsFor(math.max(_floatCount + more, _more(_floatCount)))
      ..setRange(0, _floatCount, old);
    Spares.floats.give(old);
  }

  static int _more(int count) => math.max(64, count + count ~/ 2);

  /// The vertices, in a part of the list they were written to.
  Float32List takeVertices() =>
      Float32List.sublistView(_floats, 0, _floatCount);

  TypedDataList<int> takeIndices() {
    final shorts = _shorts;
    if (shorts != null) return Uint16List.sublistView(shorts, 0, indexCount);
    final words = Uint32List.sublistView(_words, 0, indexCount);
    // More vertices were expected than came.
    return vertexCount <= GpuGeometry.shortVertices
        ? Uint16List.fromList(words)
        : words;
  }
}
