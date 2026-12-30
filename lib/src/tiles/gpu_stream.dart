import 'dart:math' as math;
import 'dart:typed_data';

import '../style/expr.dart';

import '../platform.dart';
import '../style/style_model.dart';
import '../camera/subdivide.dart';
import 'tessellate.dart';
import 'built_tile.dart' show tileExtent;
import 'gpu_geometry.dart';
import 'tile_shapes.dart';
import 'typed_buffer.dart';

/// One tile's fill and line layers as a single stream the GPU draws in one
/// call per [segments] entry: every layer's geometry in the style's order,
/// each vertex naming its style slot, so the tile comes out in order and a
/// frame changes only the slots' paint.
///
/// A vertex is up to four floats, every one exact, so the shader can unpack
/// them with arithmetic alone: OpenGL ES 2 shaders have no integers or bit
/// operations.
/// - x, as [GpuGeometry.packPosition] codes it, plus the slot within its
///   segment above it;
/// - y the same way, [northPole] or [southPole] for a fill's vertex at one,
///   plus above it the kind, plus [_kinds] times where a line vertex sits
///   across it, a [LineMesher] edge, or which way a circle faces, plus
///   [_moved] when the last float is an offset;
/// - a line vertex's extrusion from its centre line, x and y in 1/128ths
///   plus 2048, the second times 4096, or a circle's corner;
/// - the distance along the line in tile units, for a gradient line its
///   share of the whole line times [progressSpan], for an offset line drawn
///   without either its sideways vector, packed as the extrusion is, and
///   for a circle its blur.
///
/// A [wide] stream has a fifth, for lines that need two of the last: an
/// offset line's sideways vector, or a dashed gradient line's share.
///
/// Fills need the first two alone, [places], and lines of one colour the first
/// three, [strokes], so a stream holds vertices of up to three sizes, one after
/// another, and each segment is of one of them. A layer is written larger than
/// it has to be where that saves a draw worth more, [drawBytes].
class GpuStream extends GpuGeometry {
  GpuStream(
    super.vertices,
    super.indices,
    this.slots,
    this.segments,
    this.layerFirst, {
    Int32List? outlines,
    Int32List? pages,
    Int32List? starts,
    this.wide = false,
  }) : outlines = outlines ?? Int32List(0),
       pages = pages ?? Int32List(0),
       starts = starts ?? Int32List(3);

  /// The sizes of vertices: two floats, three, and four or, in a [wide]
  /// stream, five.
  static const places = 0, strokes = 1, whole = 2;

  /// Where the vertices of each size start, in bytes. Indices count from
  /// there.
  final Int32List starts;

  /// What one draw more has to save to be worth it, in bytes.
  static int drawBytes = 32 << 10;

  /// The bytes a vertex of size [area] takes.
  int strideOf(int area) => _strideOf(area, wide);

  static int _strideOf(int area, bool wide) =>
      4 *
      switch (area) {
        places => 2,
        strokes => 3,
        _ => wide ? wideFloats : floatsPerVertex,
      };

  /// How many vertices of size [area] there are.
  int verticesOf(int area) =>
      ((area < whole ? starts[area + 1] : vertexBytes) - starts[area]) ~/
      strideOf(area);

  /// Of a tile of more vertices than 16 bits tell apart, the pages of its
  /// indices, as [GpuGeometry.paged] gives them. Empty where all count from
  /// the first vertex of their size.
  final Int32List pages;

  /// Whether each vertex of the [whole] size has a fifth float.
  final bool wide;

  /// The outlines of fills with many edges, drawn as one pixel lines through
  /// the fills' own vertices, after the triangles in [indices]: per run of
  /// them, its style layer, the segment whose slots it reads, its first index
  /// and its index count, two indices a line. Each is a draw of its own and
  /// ends the one before it, so a layer with at most [joinedEdges] has them
  /// among its triangles instead, as thin quads after its fills.
  final Int32List outlines;

  /// For each of the style's paint layers, where its geometry starts among
  /// the indices drawn, and one more entry for the end: a run of the style's
  /// layers is what is drawn from its first layer's entry to the entry after
  /// its last.
  final Int32List layerFirst;

  /// The layers that are worth a draw more to leave out where they do not
  /// show.
  late final List<int> heavyLayers = [
    for (var l = 0; l < layerFirst.length - 1; l++)
      if (layerFirst[l + 1] - layerFirst[l] >= heavyIndices) l,
  ];
  static const heavyIndices = 6000;

  /// How many of the indices drawn from [from] to [to] are of fills and lines
  /// of one colour, whose vertices are smaller than [whole].
  int slimIn(int from, int to) {
    var slim = 0;
    for (var s = 0; s < segments.length; s += segmentLength) {
      if (segments[s + 4] == whole) continue;
      slim += math.max(
        0,
        math.min(to, segments[s] + segments[s + 1]) -
            math.max(from, segments[s]),
      );
    }
    return slim;
  }

  /// How many of its vertices an index stands for: a vertex is in several
  /// triangles.
  late final double verticesPerIndex = indexCount == 0
      ? 0
      : (verticesOf(places) + verticesOf(strokes) + verticesOf(whole)) /
            indexCount;

  static const floatsPerVertex = 4, wideFloats = 5;

  /// The codes of a y at a pole, below and above every other.
  static const northPole = 0, southPole = GpuGeometry.positionCodes - 1;

  static const _kinds = 7, _moved = 63;

  /// The most points of a layer whose outline joins its triangles. An edge
  /// takes 76 bytes more as a quad than as a line.
  static const joinedEdges = 512;

  /// Where a joined outline's vertex sits across its edge, zero being a
  /// fill's own.
  static const _edgeLeft = 1, _edgeRight = 2;

  /// Per slot: the style layer it paints and the feature values its paint
  /// reads, null when it reads none. A slot its segment does not use has
  /// layer -1.
  final List<(int, Map<String, Object?>?)> slots;

  /// Per draw, [segmentLength] numbers: where it starts among the indices
  /// drawn, its index count, the first slot it uses, its first index and the
  /// size of its vertices.
  /// Two draws can have the same indices: a road's casing and the road
  /// itself differ only in their slots, so many of them are held once and
  /// drawn twice.
  final Int32List segments;

  static const segmentLength = 5;

  /// What shapes drawn again must take before they are held once, in bytes:
  /// for less a copy is better than the two draws it saves.
  static const sharedBytes = 128 << 10;

  /// Slots one draw can name, the size of the shader's slot table.
  static const slotsPerDraw = 76;

  /// The packed form of a 2D vector for the shader.
  static double packPair(double x, double y) {
    return real(_twelveBits(x) + _twelveBits(y) * 4096);
  }

  static int _twelveBits(double v) {
    final code = GpuGeometry.nearest(v * 128) + 2048;
    return code < 0
        ? 0
        : code > 4095
        ? 4095
        : code;
  }

  static const fill = 0,
      line = 1,
      patterned = 2,
      circle = 3,
      patternedLine = 4,
      gradientLine = 5,
      heat = 6;

  static bool isLine(int kind) =>
      kind == line || kind == patternedLine || kind == gradientLine;

  /// The kind [layer] is drawn as, or -1 for one the stream leaves out.
  static int kindOf(PaintLayer layer) => switch (layer) {
    FillLayer(pattern: null, extruded: false) => fill,
    FillLayer(extruded: false) => patterned,
    CircleLayer() => circle,
    HeatmapLayer() => heat,
    LineLayer(pattern: null, gradient: null) => line,
    LineLayer(gradient: null) => patternedLine,
    LineLayer() => gradientLine,
    _ => -1,
  };

  /// What a gradient line's distance along it is at its end.
  static const progressSpan = LineMesher.shareSpan;

  List<Object?> toMessage() => [
    pack(vertices),
    pack(indices),
    [
      for (final (layer, props) in slots) [layer, props],
    ],
    segments,
    layerFirst,
    outlines,
    wide,
    indexSize,
    pages,
    starts,
  ];

  static GpuStream fromMessage(List<Object?> m) => GpuStream(
    unpackFloats(m[0]!),
    unpackIndices(m[1]!, m[7]! as int),
    [
      for (final s in m[2]! as List)
        ((s as List)[0]! as int, (s[1] as Map?)?.cast<String, Object?>()),
    ],
    ownInts(m[3]! as Int32List),
    ownInts(m[4]! as Int32List),
    outlines: ownInts(m[5]! as Int32List),
    wide: m[6]! as bool,
    pages: ownInts(m[8]! as Int32List),
    starts: ownInts(m[9]! as Int32List),
  );

  /// Builds the stream for [shapes] in [sheet]'s layer order, leaving out
  /// the layers the GPU does not draw: extrusions and symbols. Every shape
  /// is made into triangles right where the stream keeps them.
  ///
  /// With [fillCells], fills are cut along a grid of that many cells across
  /// the tile, for the globe to bend them. With [north] or [south] the tile
  /// is at that end of the world.
  static GpuStream? build(
    StyleSheet sheet,
    List<TileShapes> shapes, {
    double zoom = 0,
    int fillCells = 0,
    bool north = false,
    bool south = false,
  }) {
    final byBucket = <int, List<TileShapes>>{};
    for (final s in shapes) {
      if (!s.isEmpty) (byBucket[s.bucket] ??= []).add(s);
    }
    var vertices = 0, indices = 0, joinedPoints = 0;
    final needs = Uint8List(sheet.layers.length);
    final counts = Int32List(sheet.layers.length);
    var wide = false;
    final joined = <PaintLayer>{};
    for (final (p, layer) in sheet.layers.indexed) {
      final kind = kindOf(layer);
      final drawn = byBucket[layer.bucket];
      if (kind < 0 || drawn == null) continue;
      var points = 0;
      for (final s in drawn) {
        points += s.pointCount;
      }
      final (v, i) = isLine(kind)
          ? (_lineVertices, _lineIndices)
          : kind == circle || kind == heat
          ? (fillCells > 0 && _onMap(layer) ? (16, 54) : (4, 6))
          : (1, _outlined(layer) ? 5 : 3);
      vertices += counts[p] = points * v;
      indices += points * i;
      needs[p] = _areaFor(kind, layer, sheet.buckets[layer.bucket]);
      if (kind == fill &&
          fillCells == 0 &&
          points <= joinedEdges &&
          _outlined(layer)) {
        joined.add(layer);
        joinedPoints += points;
        needs[p] = strokes;
      }
      final bucket = sheet.buckets[layer.bucket];
      wide |=
          isLine(kind) &&
          bucket.dashed &&
          (bucket.offset || _dashedRamp(layer));
    }
    if (vertices == 0) return null;
    final joins =
        vertices > GpuGeometry.shortVertices ||
        vertices + joinedPoints * 4 <= GpuGeometry.shortVertices;
    if (joins) indices += joinedPoints * 4;
    for (final (p, layer) in sheet.layers.indexed) {
      if (!joined.contains(layer)) continue;
      if (joins) {
        counts[p] *= 5;
      } else {
        needs[p] = places;
      }
    }
    final areas = _areasFor(needs, counts, wide);
    final sizes = Int32List(3);
    for (var p = 0; p < counts.length; p++) {
      sizes[areas[p]] += counts[p];
    }
    final writer = _StreamWriter(
      wide,
      sizes,
      indices,
      north: north,
      south: south,
    );
    final context = EvalContext()..zoom = zoom;
    final layerFirst = Int32List(sheet.layers.length + 1);
    for (var p = 0; p < sheet.layers.length; p++) {
      layerFirst[p] = writer.drawn;
      final layer = sheet.layers[p];
      final kind = kindOf(layer);
      if (kind < 0) continue;
      final bucket = sheet.buckets[layer.bucket];
      for (final s in byBucket[layer.bucket] ?? const <TileShapes>[]) {
        if (kind == circle || kind == heat) {
          writer.points(
            p,
            kind,
            layer,
            s,
            context,
            area: areas[p],
            bent: fillCells > 0 && _onMap(layer),
          );
        } else if (fillCells > 0 && !isLine(kind)) {
          writer.cutFills(p, kind, areas[p], bucket, s, tileExtent / fillCells);
        } else {
          writer.shapes(p, kind, areas[p], layer, bucket, s);
        }
      }
      if (joins && joined.contains(layer)) writer.joinEdges(p);
    }
    layerFirst[sheet.layers.length] = writer.drawn;
    return writer.finish(layerFirst);
  }

  /// The smallest vertices [layer] can be drawn from.
  static int _areaFor(int kind, PaintLayer layer, Bucket bucket) =>
      switch (kind) {
        fill => places,
        line when (!bucket.dashed || bucket.edged) && !bucket.offset => strokes,
        _ => whole,
      };

  /// The size to write each layer's vertices in, of those that [needs] says
  /// or larger, so that the bytes of the vertices, about as many as [counts]
  /// says, and those a draw is worth are the fewest together.
  static Uint8List _areasFor(Uint8List needs, Int32List counts, bool wide) {
    const none = 0x10000000000000;
    final n = needs.length;
    final from = Uint8List(n * 3);
    var cost = [0, 0, 0];
    for (var p = 0; p < n; p++) {
      if (counts[p] == 0) {
        for (var a = 0; a < 3; a++) {
          from[p * 3 + a] = a;
        }
        continue;
      }
      var best = 0;
      for (var a = 1; a < 3; a++) {
        if (cost[a] < cost[best]) best = a;
      }
      final next = [none, none, none];
      for (var a = needs[p]; a < 3; a++) {
        final stays = cost[a] <= cost[best] + drawBytes;
        from[p * 3 + a] = stays ? a : best;
        next[a] =
            (stays ? cost[a] : cost[best] + drawBytes) +
            counts[p] * _strideOf(a, wide);
      }
      cost = next;
    }
    var area = 0;
    for (var a = 1; a < 3; a++) {
      if (cost[a] < cost[area]) area = a;
    }
    final areas = Uint8List(n);
    for (var p = n - 1; p >= 0; p--) {
      areas[p] = area;
      area = from[p * 3 + area];
    }
    return areas;
  }

  /// About what a point of a line takes, to make room once.
  static const _lineVertices = 4, _lineIndices = 9;

  /// Whether what [layer] draws about a point lies on the map.
  static bool _onMap(PaintLayer layer) =>
      layer is HeatmapLayer || layer is CircleLayer && layer.pitchWithMap;

  static bool _outlined(PaintLayer layer) =>
      layer is FillLayer && layer.outline != null;

  /// Whether [layer] draws dashes over a gradient, by a line's distance and
  /// its share both.
  static bool _dashedRamp(PaintLayer layer) =>
      layer is LineLayer &&
      layer.gradient != null &&
      (layer.dash != null || layer.dashChoices.isNotEmpty);
}

/// Writes a [GpuStream] layer by layer, starting a segment where the slots
/// one draw can name run out.
class _StreamWriter implements MeshSink {
  _StreamWriter(
    this.wide,
    List<int> sizes,
    int indices, {
    required this.north,
    required this.south,
  }) : out = GeometryWriter.sized([
         for (final (area, vertices) in sizes.indexed)
           (GpuStream._strideOf(area, wide) ~/ 4, vertices),
       ], indices);

  final bool wide, north, south;
  final GeometryWriter out;
  final List<(int, Map<String, Object?>?)> _slots = [];
  final List<int> _segments = [];
  final List<(int, int, IndexBuffer)> _edged = [];

  /// What each group was written as, for the next layer that draws it.
  final Map<TileShapes, _Written> _written = Map.identity();

  /// The groups written, by how many points they have and the first of
  /// them.
  final Map<(int, double, double), List<(TileShapes, Bucket)>> _alike = {};

  static (int, double, double) _shapeOf(TileShapes group) =>
      group.isEmpty ? (0, 0, 0) : (group.pointCount, group.x(0), group.y(0));
  int _start = 0, _firstSlot = 0;

  /// Groups to be drawn again, not yet written: a run of them whose indices
  /// follow each other in one segment.
  final List<(int, Map<String, Object?>?, int, _Written)> _again = [];
  int _againIndices = 0;

  /// How many indices are drawn without having been written for it.
  int _shared = 0;

  /// The indices drawn so far.
  int get drawn => out.indexCount + _shared + _againIndices;

  /// What the vertices being added have in common: their slot, moved above
  /// a coordinate, their kind, how a line vertex's last floats are used,
  /// and where a fill's edges go, or null for none.
  double _slotWord = 0;
  int _kind = 0;
  bool _dashed = false, _offset = false, _ramp = false;
  IndexBuffer? _edges;

  /// The size of the vertices being written.
  int _area = GpuStream.places;

  /// Has what follows written in vertices of size [area].
  void _write(int area) {
    if (area == _area) return;
    _endSegment();
    _area = area;
    out.vertices = out.areas[area];
  }

  /// Gives layer [p] the next slot.
  void _slot(int p, Map<String, Object?>? props) {
    if (_slots.length - _firstSlot >= GpuStream.slotsPerDraw) _endSegment();
    final slot = _slots.length - _firstSlot;
    _slotWord = real(slot * GpuGeometry.positionCodes);
    _slots.add((p, props));
  }

  void _endSegment() {
    if (out.indexCount == _start) return;
    _segments.addAll([
      _start + _shared,
      out.indexCount - _start,
      _firstSlot,
      _start,
      _area,
    ]);
    _start = out.indexCount;
    _firstSlot = _slots.length;
  }

  void _drawAgain(
    int p,
    Map<String, Object?>? props,
    int area,
    _Written before,
  ) {
    if (_again.lastOrNull case (_, _, _, final last)
        when last.segment != before.segment || last.indexEnd != before.index) {
      _settleAgain();
    }
    _again.add((p, props, area, before));
    _againIndices += before.indexEnd - before.index;
  }

  /// Has the groups waiting to be drawn again drawn from where they stand,
  /// or copies them when they are few.
  void _settleAgain() {
    if (_again.isEmpty) return;
    final first = _again.first.$4;
    var bytes = _againIndices * 2;
    for (final (_, _, area, before) in _again) {
      bytes += (before.vertexEnd - before.vertex) * out.areas[area].stride * 4;
    }
    final count = _againIndices;
    _againIndices = 0;
    if (bytes >= GpuStream.sharedBytes) {
      _endSegment();
      _segments.addAll([drawn, count, _slots.length, first.index, first.area]);
      final slot = _slots.length;
      for (final (p, props, _, before) in _again) {
        while (_slots.length - slot < before.slot) {
          _slots.add((-1, null));
        }
        _slots.add((p, props));
      }
      _firstSlot = _slots.length;
      _shared += count;
    } else {
      for (final (p, props, area, before) in _again) {
        _write(area);
        _slot(p, props);
        _repeat(before, before.kind);
      }
    }
    _again.clear();
  }

  /// Writes what [before] is of once more, for the slot and as [kind].
  void _repeat(_Written before, int kind) {
    final shift = out.vertexCount - before.vertex;
    out.vertices.repeat(
      out.areas[before.area],
      before.vertex,
      before.vertexEnd,
      _slotWord - real(before.slot * GpuGeometry.positionCodes),
      real((kind - before.kind) * GpuGeometry.positionCodes),
    );
    out.repeatIndices(before.index, before.indexEnd, shift);
  }

  static int _row(double y) => y == FillMesher.northPole
      ? GpuStream.northPole
      : y == FillMesher.southPole
      ? GpuStream.southPole
      : GpuGeometry.packPosition(y);

  void _vertex(
    double x,
    double y,
    int code,
    double third,
    double fourth,
    double fifth,
  ) {
    _words(
      GpuGeometry.packPosition(x) + _slotWord,
      real(_row(y) + code * GpuGeometry.positionCodes),
      third,
      fourth,
      fifth,
    );
  }

  void _words(double a, double b, double c, double d, double e) {
    final vertices = out.vertices;
    switch (_area) {
      case GpuStream.places:
        vertices.add2(a, b);
      case GpuStream.strokes:
        vertices.add3(a, b, c);
      case _:
        vertices.add4(a, b, c, d);
        if (wide) vertices.add(e);
    }
  }

  @override
  bool get cutsRound => true;

  @override
  int get vertexCount => out.vertexCount;

  @override
  void room(int vertices) {}

  @override
  int point(double x, double y) {
    _vertex(x, y, _kind, 0, 0, 0);
    return out.vertexCount - 1;
  }

  @override
  int stroke(
    double x,
    double y,
    double ex,
    double ey,
    int edge,
    double along,
    double across,
    double ox,
    double oy,
  ) {
    final offset = _offset ? GpuStream.packPair(ox, oy) : 0.0;
    final moved = !wide && _offset && !_dashed;
    _vertex(
      x,
      y,
      _kind + edge * GpuStream._kinds + (moved ? GpuStream._moved : 0),
      GpuStream.packPair(ex, ey),
      !_dashed
          ? offset
          : _ramp
          ? across
          : along,
      _ramp ? along : offset,
    );
    return out.vertexCount - 1;
  }

  @override
  void triangle(int a, int b, int c) => out.triangle(a, b, c);

  @override
  void edge(int a, int b) => _edges
    ?..add(a)
    ..add(b);

  /// Writes the lines or the fills of [group] for layer [p]: made into
  /// triangles for the first layer that draws them, repeated from there for
  /// the next.
  void shapes(
    int p,
    int kind,
    int area,
    PaintLayer layer,
    Bucket bucket,
    TileShapes group,
  ) {
    final ramp = !bucket.offset && GpuStream._dashedRamp(layer);
    final before = _written[group] ?? _like(group, bucket);
    if (before != null &&
        before.ramp == ramp &&
        before.kind == kind &&
        !GpuStream._outlined(layer)) {
      return _drawAgain(p, group.props, area, before);
    }
    _settleAgain();
    _write(area);
    _slot(p, group.props);
    final segment = _segments.length ~/ GpuStream.segmentLength;
    IndexBuffer? edges;
    if (GpuStream._outlined(layer)) {
      if (_edged.isEmpty || _edged.last.$1 != p || _edged.last.$2 != segment) {
        _edged.add((p, segment, IndexBuffer()));
      }
      edges = _edged.last.$3;
    }
    final vertex = out.vertexCount, index = out.indexCount;
    final edge = edges?.length ?? 0;
    if (before != null &&
        before.ramp == ramp &&
        (edges == null || before.edges != null)) {
      final shift = vertex - before.vertex;
      _repeat(before, kind);
      if (edges != null) {
        for (var i = before.edge; i < before.edgeEnd; i++) {
          edges.add(before.edges![i] + shift);
        }
      }
      return;
    }
    _kind = kind;
    _dashed = bucket.dashed;
    _offset = bucket.offset;
    _ramp = ramp;
    _edges = edges;
    group.mesh(this, bucket, north: north, south: south);
    _edges = null;
    if (out.indexCount == index) {
      out.vertices.drop(vertex);
      _slots.removeLast();
      return;
    }
    _written[group] = _Written(
      kind: kind,
      ramp: ramp,
      area: _area,
      segment: segment,
      slot: _slots.length - 1 - _firstSlot,
      vertex: vertex,
      vertexEnd: out.vertexCount,
      index: index,
      indexEnd: out.indexCount,
      edges: edges,
      edge: edge,
      edgeEnd: edges?.length ?? 0,
    );
    (_alike[_shapeOf(group)] ??= []).add((group, bucket));
  }

  /// What was written of shapes the same as [group]'s: layers whose filters
  /// differ in words alone take the same features.
  _Written? _like(TileShapes group, Bucket bucket) {
    for (final (other, its)
        in _alike[_shapeOf(group)] ?? const <(TileShapes, Bucket)>[]) {
      if (bucket.meshesAs(its) && group.sameAs(other)) {
        return _written[group] = _written[other]!;
      }
    }
    return null;
  }

  /// Writes the edges of layer [p]'s fills as quads after them, unless its
  /// slots ran into another segment.
  void joinEdges(int p) {
    if (_edged.isEmpty || _edged.last.$1 != p) return;
    if (_edged.last.$2 != _segments.length ~/ GpuStream.segmentLength) return;
    if (_edged.length > 1 && _edged[_edged.length - 2].$1 == p) return;
    final edges = _edged.removeLast().$3;
    for (var i = 0; i < edges.length; i += 2) {
      _edgeQuad(edges[i], edges[i + 1]);
    }
  }

  static const double _codes = GpuGeometry.positionCodes + 0.0;

  void _edgeQuad(int a, int b) {
    double low(int vertex, int part) => out.vertices.at(vertex, part) % _codes;
    final ya = low(a, 1), yb = low(b, 1);
    if (_atPole(ya) || _atPole(yb)) return;
    final dx = low(b, 0) - low(a, 0), dy = yb - ya;
    final length = math.sqrt(dx * dx + dy * dy);
    if (length == 0) return;
    final x = -dy / length, y = dx / length;
    final first = out.vertexCount;
    for (var i = 0; i < 4; i++) {
      final end = i < 2 ? a : b, left = i.isEven;
      final code =
          (left ? GpuStream._edgeLeft : GpuStream._edgeRight) *
          GpuStream._kinds;
      _words(
        out.vertices.at(end, 0),
        out.vertices.at(end, 1) + real(code * GpuGeometry.positionCodes),
        left ? GpuStream.packPair(x, y) : GpuStream.packPair(-x, -y),
        0,
        0,
      );
    }
    out
      ..triangle(first, first + 1, first + 2)
      ..triangle(first + 1, first + 3, first + 2);
  }

  static bool _atPole(double row) =>
      row == GpuStream.northPole || row == GpuStream.southPole;

  /// A circle is a square around its centre, each corner carrying where it
  /// lies in the square, which the shader scales by the radius and cuts
  /// round. It faces 1 for the screen, plus 2 when it keeps its size however
  /// far it is. A heatmap's point is a square on the map the shader scales
  /// to where its kernel fades to nothing. [bent], the square is cut into
  /// nine to follow the globe.
  void points(
    int p,
    int kind,
    PaintLayer layer,
    TileShapes group,
    EvalContext context, {
    required int area,
    required bool bent,
  }) {
    var facing = 0, blur = 0.0;
    if (layer is CircleLayer) {
      facing = (layer.pitchWithMap ? 0 : 1) + (layer.scaleWithMap ? 0 : 2);
      context.props = group.props ?? const {};
      blur = math.max(
        0.0,
        (asNumber(layer.blur?.call(context)) ?? 0).toDouble(),
      );
    }
    final code = kind + facing * GpuStream._kinds;
    _settleAgain();
    _write(area);
    _slot(p, group.props);
    for (var i = 0; i < group.pointCount; i++) {
      final at = out.vertexCount;
      for (final corner in bent ? _bentPoints : _corners) {
        _vertex(group.x(i), group.y(i), code, corner, blur, 0);
      }
      if (bent) {
        for (var v = at; v < at + 12; v += 4) {
          for (var u = v; u < v + 3; u++) {
            out
              ..triangle(u, u + 1, u + 5)
              ..triangle(u, u + 5, u + 4);
          }
        }
        continue;
      }
      out
        ..triangle(at, at + 1, at + 2)
        ..triangle(at, at + 2, at + 3);
    }
  }

  static final List<double> _corners = [
    GpuStream.packPair(-1, -1),
    GpuStream.packPair(1, -1),
    GpuStream.packPair(1, 1),
    GpuStream.packPair(-1, 1),
  ];

  /// The points along each side of what lies on the globe, which bends with
  /// it, as MapLibre's circle granularity of 3.
  static const _bent = [-1.0, -3 / 7, 3 / 7, 1.0];
  static final List<double> _bentPoints = [
    for (final y in _bent)
      for (final x in _bent) GpuStream.packPair(x, y),
  ];

  /// Writes the fills of [group] cut along a grid of [cell] tile units, each
  /// corner once.
  void cutFills(
    int p,
    int kind,
    int area,
    Bucket bucket,
    TileShapes group,
    double cell,
  ) {
    final before = _written[group] ?? _like(group, bucket);
    if (before != null && before.kind == kind) {
      return _drawAgain(p, group.props, area, before);
    }
    _settleAgain();
    _write(area);
    _slot(p, group.props);
    if (before != null) return _repeat(before, kind);
    final segment = _segments.length ~/ GpuStream.segmentLength;
    final vertex = out.vertexCount, index = out.indexCount;
    final placed = <int, int>{};
    int place(double x, double y) {
      final at = out.vertexCount;
      final column = GpuGeometry.packPosition(x), row = _row(y);
      final known = placed[column * GpuGeometry.positionCodes + row] ??= at;
      if (known == at) _vertex(x, y, kind, 0, 0, 0);
      return known;
    }

    void triangle(int a, int b, int c) {
      if (a != b && b != c && a != c) out.triangle(a, b, c);
    }

    final cut = Subdivider(2, cell);
    final pieces = <int>[];
    for (final MeshChunk(:positions, :indices) in group.chunks(
      bucket,
      north: north,
      south: south,
    )) {
      final corners = Int32List(positions.length ~/ 2)
        ..fillRange(0, positions.length ~/ 2, -1);
      int corner(int i) => corners[i] >= 0
          ? corners[i]
          : corners[i] = place(positions[i * 2], positions[i * 2 + 1]);
      for (var i = 0; i + 2 < indices.length; i += 3) {
        final a = indices[i], b = indices[i + 1], c = indices[i + 2];
        if (!cut.cuts(positions, a, b, c)) {
          triangle(corner(a), corner(b), corner(c));
          continue;
        }
        cut
          ..clear()
          ..add(positions, a, b, c);
        pieces.clear();
        for (var o = 0; o < cut.vertices.length; o += 2) {
          pieces.add(place(cut.vertices[o], cut.vertices[o + 1]));
        }
        for (var o = 0; o < cut.indices.length; o += 3) {
          triangle(
            pieces[cut.indices[o]],
            pieces[cut.indices[o + 1]],
            pieces[cut.indices[o + 2]],
          );
        }
      }
    }
    if (out.indexCount == index) {
      out.vertices.drop(vertex);
      _slots.removeLast();
      return;
    }
    _written[group] = _Written(
      kind: kind,
      ramp: false,
      area: _area,
      segment: segment,
      slot: _slots.length - 1 - _firstSlot,
      vertex: vertex,
      vertexEnd: out.vertexCount,
      index: index,
      indexEnd: out.indexCount,
      edges: null,
      edge: 0,
      edgeEnd: 0,
    );
    (_alike[_shapeOf(group)] ??= []).add((group, bucket));
  }

  GpuStream? finish(Int32List layerFirst) {
    _settleAgain();
    if (out.indexCount == 0) return null;
    _endSegment();
    const length = GpuStream.segmentLength;
    final outlines = <int>[];
    final triangles = out.indexCount;
    // Where the indices go over to vertices of another size.
    final breaks = <int>[];
    var area = -1;
    void on(int its, int index) {
      if (area >= 0 && its != area) breaks.add(index);
      area = its;
    }

    for (var s = 0, written = 0; s < _segments.length; s += length) {
      if (_segments[s + 3] < written) continue;
      on(_segments[s + 4], _segments[s + 3]);
      written = _segments[s + 3] + _segments[s + 1];
    }
    for (final (layer, segment, edges) in _edged) {
      if (edges.isEmpty) continue;
      on(_segments[segment * length + 4], out.indexCount);
      outlines.addAll([layer, segment, out.indexCount, edges.length]);
      for (var i = 0; i < edges.length; i++) {
        out.index(edges[i]);
      }
      edges.release();
    }
    final indices = out.takeIndices();
    final paged = indices is Uint16List
        ? null
        : GpuGeometry.paged(indices, triangles, breaks: breaks, lend: out.lend);
    final starts = Int32List(3);
    for (var a = 1; a < 3; a++) {
      starts[a] =
          starts[a - 1] +
          out.areas[a - 1].vertexCount * out.areas[a - 1].stride * 4;
    }
    return GpuStream(
      out.takeVertices(),
      paged?.$1 ?? indices,
      _slots,
      Int32List.fromList(_segments),
      layerFirst,
      pages: paged?.$2,
      starts: starts,
      outlines: Int32List.fromList(outlines),
      wide: wide,
    )..written = out;
  }
}

/// Where the shapes of one group stand in a stream, and what their vertices
/// were written with.
class _Written {
  const _Written({
    required this.kind,
    required this.ramp,
    required this.area,
    required this.segment,
    required this.slot,
    required this.vertex,
    required this.vertexEnd,
    required this.index,
    required this.indexEnd,
    required this.edges,
    required this.edge,
    required this.edgeEnd,
  });

  final int kind;
  final bool ramp;
  final int area, segment, slot;
  final int vertex, vertexEnd, index, indexEnd;
  final IndexBuffer? edges;
  final int edge, edgeEnd;
}
