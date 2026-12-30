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
  /// counts from. The first [triangles] go three together, the rest two, and
  /// at each of [breaks], in order, a page starts whatever fits. Null where
  /// that takes too many pages to be worth their draws.
  static (Uint16List, Int32List)? paged(
    TypedDataList<int> indices,
    int triangles, {
    List<int> breaks = const [],
    Uint16List Function(int) lend = Uint16List.new,
  }) {
    final count = indices.length;
    final short = lend(count);
    final pages = <int>[];
    var start = 0, low = 0, high = -1, next = 0;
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
      while (next < breaks.length && breaks[next] < at) {
        next++;
      }
      final apart = next < breaks.length && breaks[next] == at;
      if (at > start && !apart && upper - lower < shortVertices) {
        low = lower;
        high = upper;
      } else {
        if (at > start) close(at);
        final allowed = count ~/ pagedIndices + breaks.length + 1;
        if (pages.length > allowed * 2) return null;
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

/// The vertices of one size being written, straight into the list a tile
/// keeps, which is made anew only when it turns out too small.
class VertexWriter {
  /// Expects about [vertices] of [stride] floats.
  VertexWriter(this.stride, int vertices)
    : _floats = GeometryWriter._floatsFor(vertices * stride);

  /// Floats a vertex takes.
  final int stride;

  Float32List _floats;
  int _floatCount = 0;

  int get vertexCount => _floatCount ~/ stride;

  void add2(double a, double b) {
    if (_floatCount + 2 > _floats.length) _grow(2);
    _floats
      ..[_floatCount] = a
      ..[_floatCount + 1] = b;
    _floatCount += 2;
  }

  void add3(double a, double b, double c) {
    if (_floatCount + 3 > _floats.length) _grow(3);
    _floats
      ..[_floatCount] = a
      ..[_floatCount + 1] = b
      ..[_floatCount + 2] = c;
    _floatCount += 3;
  }

  void add4(double a, double b, double c, double d) {
    if (_floatCount + 4 > _floats.length) _grow(4);
    _floats
      ..[_floatCount] = a
      ..[_floatCount + 1] = b
      ..[_floatCount + 2] = c
      ..[_floatCount + 3] = d;
    _floatCount += 4;
  }

  void add(double v) {
    if (_floatCount == _floats.length) _grow(1);
    _floats[_floatCount++] = v;
  }

  /// Writes the vertices of [source] from [from] to before [to] again, their
  /// first float [first] more and their second [second] more. Of a smaller
  /// size, the floats they lack are zero, and of a larger one the rest is
  /// left out.
  void repeat(
    VertexWriter source,
    int from,
    int to,
    double first,
    double second,
  ) {
    final n = (to - from) * stride, its = source.stride;
    if (_floatCount + n > _floats.length) _grow(n);
    final out = _floats, old = source._floats, at = _floatCount;
    if (its == stride) {
      out.setRange(at, at + n, old, from * stride);
    } else {
      final both = math.min(its, stride);
      for (var o = at, i = from * its; o < at + n; o += stride, i += its) {
        for (var k = 0; k < stride; k++) {
          out[o + k] = k < both ? old[i + k] : 0;
        }
      }
    }
    for (var o = at; o < at + n; o += stride) {
      out[o] += first;
      out[o + 1] += second;
    }
    _floatCount += n;
  }

  /// Float [part] of a vertex written.
  double at(int vertex, int part) => _floats[vertex * stride + part];

  /// Drops the vertices from [count] on.
  void drop(int count) => _floatCount = count * stride;

  void _grow(int more) {
    final old = _floats;
    _floats = GeometryWriter._floatsFor(
      math.max(_floatCount + more, GeometryWriter._more(_floatCount)),
    )..setRange(0, _floatCount, old);
    Spares.floats.give(old);
  }

  void release() {
    Spares.floats.give(_floats);
    _floats = Float32List(0);
    _floatCount = 0;
  }
}

/// Vertices and indices written straight into the lists a tile keeps, which
/// are made anew only when they turn out too small.
class GeometryWriter {
  /// Expects about [vertices] of [stride] floats and [indices].
  GeometryWriter(int stride, int vertices, int indices)
    : this.sized([(stride, vertices)], indices);

  /// Expects vertices of several sizes, about as many as [sizes] says of so
  /// many floats each, and [indices] that count within one size.
  GeometryWriter.sized(List<(int, int)> sizes, int indices)
    : areas = [
        for (final (stride, vertices) in sizes) VertexWriter(stride, vertices),
      ],
      _shorts = _mostOf(sizes) > GpuGeometry.shortVertices
          ? null
          : _shortsFor(indices),
      _words = _wordsFor(
        _mostOf(sizes) > GpuGeometry.shortVertices ? indices : 0,
      );

  static int _mostOf(List<(int, int)> sizes) =>
      sizes.fold(0, (most, size) => math.max(most, size.$2));

  // Where what is written goes on as it is, no list is longer than it has to be.
  static Float32List _floatsFor(int n) =>
      packCopies ? Spares.floats.take(n) : Float32List(n);
  static Uint16List _shortsFor(int n) =>
      packCopies ? Spares.shorts.take(n) : Uint16List(n);
  static Uint32List _wordsFor(int n) =>
      packCopies ? Spares.words.take(n) : Uint32List(n);

  /// The vertices of each size.
  final List<VertexWriter> areas;

  /// The size being written.
  late VertexWriter vertices = areas.first;

  final List<Uint16List> _lent = [];
  Float32List? _joined;

  /// A list for [n] indices kept beside these, given back with them.
  Uint16List lend(int n) {
    final list = _shortsFor(n);
    _lent.add(list);
    return list;
  }

  /// Gives the lists back: nothing may still look at what was written.
  void release() {
    for (final area in areas) {
      area.release();
    }
    if (_joined case final joined?) Spares.floats.give(joined);
    _joined = null;
    if (_shorts case final shorts?) Spares.shorts.give(shorts);
    Spares.words.give(_words);
    _lent
      ..forEach(Spares.shorts.give)
      ..clear();
    _shorts = Uint16List(0);
    _words = Uint32List(0);
    indexCount = 0;
  }

  /// The indices while 16 bits hold them all, and [_words] once not.
  Uint16List? _shorts;
  Uint32List _words;
  int indexCount = 0;

  int get vertexCount => vertices.vertexCount;

  void add4(double a, double b, double c, double d) =>
      vertices.add4(a, b, c, d);

  void add(double v) => vertices.add(v);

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

  /// Writes the indices from [from] to before [to] again, each [shift] more.
  void repeatIndices(int from, int to, int shift) {
    for (var i = from; i < to; i++) {
      index((_shorts?[i] ?? _words[i]) + shift);
    }
  }

  static int _more(int count) => math.max(64, count + count ~/ 2);

  /// The vertices, size after size, in a part of the list they were written
  /// to when they are of one.
  Float32List takeVertices() {
    final used = [
      for (final area in areas)
        if (area._floatCount > 0) area,
    ];
    if (used.length < 2) {
      final one = used.firstOrNull ?? areas.first;
      return Float32List.sublistView(one._floats, 0, one._floatCount);
    }
    final count = used.fold(0, (sum, area) => sum + area._floatCount);
    final joined = _joined = _floatsFor(count);
    var at = 0;
    for (final area in used) {
      joined.setRange(at, at += area._floatCount, area._floats);
    }
    return Float32List.sublistView(joined, 0, count);
  }

  TypedDataList<int> takeIndices() {
    final shorts = _shorts;
    if (shorts != null) return Uint16List.sublistView(shorts, 0, indexCount);
    final words = Uint32List.sublistView(_words, 0, indexCount);
    // More vertices were expected than came.
    return areas.every((a) => a.vertexCount <= GpuGeometry.shortVertices)
        ? Uint16List.fromList(words)
        : words;
  }
}
