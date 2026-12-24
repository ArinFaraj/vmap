import 'dart:math' as math;
import 'dart:typed_data';

import '../style/expr.dart';

import '../platform.dart';
import '../style/style_model.dart';
import '../camera/subdivide.dart';
import 'tessellate.dart' show FillMesher, LineMesher, MeshChunk;
import 'built_tile.dart';
import 'gpu_geometry.dart';
import 'typed_buffer.dart';

/// One tile's fill and line layers as a single stream the GPU draws in one
/// call per [segments] entry: every layer's geometry in the style's order,
/// each vertex naming its style slot, so the tile comes out in order and a
/// frame changes only the slots' paint.
///
/// A vertex is four floats, every one exact, so the shader can unpack them
/// with arithmetic alone: OpenGL ES 2 shaders have no integers or bit
/// operations.
/// - x, as [GpuGeometry.packPosition] codes it, plus the slot within its
///   segment above it;
/// - y the same way, [northPole] or [southPole] for a fill's vertex at one,
///   plus above it the kind, plus [_kinds] times where a line vertex sits
///   across it, a [MeshChunk] edge, or which way a circle faces, plus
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
class GpuStream extends GpuGeometry {
  GpuStream(
    super.vertices,
    super.indices,
    this.slots,
    this.segments,
    this.layerFirst, {
    Int32List? outlines,
    this.wide = false,
  }) : outlines = outlines ?? Int32List(0);

  /// Whether each vertex has a fifth float.
  final bool wide;

  int get stride => (wide ? wideFloats : floatsPerVertex) * 4;

  /// The outlines of fills, drawn as one pixel lines through the fills'
  /// own vertices, after the triangles in [indices]: per run of them, its
  /// style layer, the segment whose slots it reads, its first index and
  /// its index count, two indices a line.
  final Int32List outlines;

  /// For each of the style's paint layers, the first index of its geometry,
  /// and one more entry for the end: a run of the style's layers is the
  /// indices from its first layer's entry to the entry after its last.
  final Int32List layerFirst;

  static const floatsPerVertex = 4, wideFloats = 5;

  /// The codes of a y at a pole, below and above every other.
  static const northPole = 0, southPole = GpuGeometry.positionCodes - 1;

  static const _kinds = 7, _moved = 49;

  /// Per slot: the style layer it paints and the feature values its paint
  /// reads, null when it reads none.
  final List<(int, Map<String, Object?>?)> slots;

  /// Per draw, [segmentLength] numbers: first index, index count, the first
  /// slot it uses and the vertex its indices count from.
  final Int32List segments;

  static const segmentLength = 4;

  /// Slots one draw can name, the size of the shader's slot table.
  static const slotsPerDraw = 80;

  /// The packed form of a 2D vector for the shader.
  static double packPair(double x, double y) {
    int q(double v) => ((v * 128).round().clamp(-2048, 2047)) + 2048;
    return (q(x) + q(y) * 4096).toDouble();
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
  ];

  static GpuStream fromMessage(List<Object?> m) => GpuStream(
    unpackFloats(m[0]!),
    unpackShorts(m[1]!),
    [
      for (final s in m[2]! as List)
        ((s as List)[0]! as int, (s[1] as Map?)?.cast<String, Object?>()),
    ],
    ownInts(m[3]! as Int32List),
    ownInts(m[4]! as Int32List),
    outlines: ownInts(m[5]! as Int32List),
    wide: m[6]! as bool,
  );

  /// Builds the stream for [meshes] in [sheet]'s layer order, leaving out
  /// the layers the GPU does not draw: extrusions and symbols.
  ///
  /// With [fillCells], fills are cut along a grid of that many cells across
  /// the tile, for the globe to bend them.
  static GpuStream? build(
    StyleSheet sheet,
    List<BuiltMesh> meshes, {
    double zoom = 0,
    int fillCells = 0,
  }) {
    final byBucket = <int, List<BuiltMesh>>{};
    for (final m in meshes) {
      (byBucket[m.bucket] ??= []).add(m);
    }
    var vertices = 0, indices = 0;
    var wide = false;
    for (final layer in sheet.layers) {
      final kind = kindOf(layer);
      if (kind < 0) continue;
      for (final BuiltMesh(:chunk) in byBucket[layer.bucket] ?? const []) {
        final n = chunk.positions.length ~/ 2;
        if (kind == circle || kind == heat) {
          vertices += n * 4;
          indices += n * 6;
          continue;
        }
        if (chunk.indices.isEmpty) continue;
        vertices += n;
        indices += chunk.indices.length;
        if (_outlined(layer)) indices += chunk.outline?.length ?? 0;
        wide |=
            isLine(kind) &&
            chunk.distances != null &&
            (chunk.offsets != null || _dashedRamp(layer));
      }
    }
    if (indices == 0) return null;
    final writer = _StreamWriter(wide, vertices, indices);
    final context = EvalContext()..zoom = zoom;
    final layerFirst = Int32List(sheet.layers.length + 1);
    for (var p = 0; p < sheet.layers.length; p++) {
      layerFirst[p] = writer.out.indexCount;
      final layer = sheet.layers[p];
      final kind = kindOf(layer);
      if (kind < 0) continue;
      for (final m in byBucket[layer.bucket] ?? const <BuiltMesh>[]) {
        if (kind == circle || kind == heat) {
          writer.points(p, kind, layer, m, context);
        } else if (m.chunk.indices.isEmpty) {
          continue;
        } else if (isLine(kind)) {
          writer.lines(p, kind, layer, m);
        } else if (fillCells > 0) {
          writer.cutFills(p, kind, m, tileExtent / fillCells);
        } else {
          writer.fills(p, kind, m, outlined: _outlined(layer));
        }
      }
    }
    layerFirst[sheet.layers.length] = writer.out.indexCount;
    return writer.finish(layerFirst);
  }

  static bool _outlined(PaintLayer layer) =>
      layer is FillLayer && layer.outline != null;

  /// Whether [layer] draws dashes over a gradient, by a line's distance and
  /// its share both.
  static bool _dashedRamp(PaintLayer layer) =>
      layer is LineLayer &&
      layer.gradient != null &&
      (layer.dash != null || layer.dashChoices.isNotEmpty);
}

/// Writes a [GpuStream] mesh by mesh, starting a segment where the slots or
/// the vertices one draw can name run out.
class _StreamWriter {
  _StreamWriter(this.wide, int vertices, int indices)
    : out = GeometryWriter(
        vertices * (wide ? GpuStream.wideFloats : GpuStream.floatsPerVertex),
        indices,
      );

  final bool wide;
  final GeometryWriter out;
  final List<(int, Map<String, Object?>?)> _slots = [];
  final List<int> _segments = [];
  final List<(int, int, IndexBuffer)> _edged = [];
  int _start = 0, _firstSlot = 0, _base = 0, _count = 0;

  /// Makes room for [vertices] more in a slot of their own for layer [p],
  /// and returns the slot.
  int _slot(int p, Map<String, Object?>? props, int vertices) {
    if (_slots.length - _firstSlot >= GpuStream.slotsPerDraw ||
        _count - _base + vertices > GpuGeometry.maxVertices) {
      _endSegment();
    }
    _slots.add((p, props));
    return _slots.length - 1 - _firstSlot;
  }

  void _endSegment() {
    if (out.indexCount == _start) return;
    _segments.addAll([_start, out.indexCount - _start, _firstSlot, _base]);
    _start = out.indexCount;
    _firstSlot = _slots.length;
    _base = _count;
  }

  void _vertex(
    double x,
    double y,
    int slot,
    int code,
    double third,
    double fourth, [
    double fifth = 0,
  ]) {
    final row = y == FillMesher.northPole
        ? GpuStream.northPole
        : y == FillMesher.southPole
        ? GpuStream.southPole
        : GpuGeometry.packPosition(y);
    out.add4(
      (GpuGeometry.packPosition(x) + slot * GpuGeometry.positionCodes)
          .toDouble(),
      (row + code * GpuGeometry.positionCodes).toDouble(),
      third,
      fourth,
    );
    if (wide) out.add(fifth);
    _count++;
  }

  /// A circle is a square around its centre, each corner carrying where it
  /// lies in the square, which the shader scales by the radius and cuts
  /// round. It faces 1 for the screen, plus 2 when it keeps its size however
  /// far it is. A heatmap's point is a square on the map the shader scales
  /// to where its kernel fades to nothing.
  void points(
    int p,
    int kind,
    PaintLayer layer,
    BuiltMesh mesh,
    EvalContext context,
  ) {
    final pos = mesh.chunk.positions;
    if (pos.isEmpty) return;
    var facing = 0, blur = 0.0;
    if (layer is CircleLayer) {
      facing = (layer.pitchWithMap ? 0 : 1) + (layer.scaleWithMap ? 0 : 2);
      context.props = mesh.props ?? const {};
      blur = math.max(
        0.0,
        (asNumber(layer.blur?.call(context)) ?? 0).toDouble(),
      );
    }
    final code = kind + facing * GpuStream._kinds;
    var slot = _slot(p, mesh.props, 4);
    for (var v = 0; v < pos.length; v += 2) {
      if (_count - _base + 4 > GpuGeometry.maxVertices) {
        slot = _slot(p, mesh.props, 4);
      }
      final at = _count - _base;
      for (final corner in _corners) {
        _vertex(pos[v], pos[v + 1], slot, code, corner, blur);
      }
      out
        ..index(at)
        ..index(at + 1)
        ..index(at + 2)
        ..index(at)
        ..index(at + 2)
        ..index(at + 3);
    }
  }

  static final List<double> _corners = [
    GpuStream.packPair(-1, -1),
    GpuStream.packPair(1, -1),
    GpuStream.packPair(1, 1),
    GpuStream.packPair(-1, 1),
  ];

  void lines(int p, int kind, PaintLayer layer, BuiltMesh mesh) {
    final MeshChunk(
      :positions,
      :extrusions,
      :offsets,
      :distances,
      :edges,
      :indices,
    ) = mesh.chunk;
    final n = positions.length ~/ 2;
    final slot = _slot(p, mesh.props, n);
    final base = _count - _base;
    final ramp = offsets == null && GpuStream._dashedRamp(layer);
    final moved = !wide && offsets != null && distances == null
        ? GpuStream._moved
        : 0;
    for (var v = 0; v < n; v++) {
      final x = v * 2, y = x + 1;
      final offset = offsets == null
          ? 0.0
          : GpuStream.packPair(offsets[x], offsets[y]);
      _vertex(
        positions[x],
        positions[y],
        slot,
        kind + (edges?[v] ?? MeshChunk.edgeRound) * GpuStream._kinds + moved,
        extrusions == null
            ? 0
            : GpuStream.packPair(extrusions[x], extrusions[y]),
        distances == null ? offset : distances[ramp ? y : x],
        ramp && distances != null ? distances[x] : offset,
      );
    }
    for (var i = 0; i < indices.length; i++) {
      out.index(base + indices[i]);
    }
  }

  void fills(int p, int kind, BuiltMesh mesh, {required bool outlined}) {
    final MeshChunk(:positions, :indices, :outline) = mesh.chunk;
    final n = positions.length ~/ 2;
    final slot = _slot(p, mesh.props, n);
    final base = _count - _base;
    for (var v = 0; v < n; v++) {
      _vertex(positions[v * 2], positions[v * 2 + 1], slot, kind, 0, 0);
    }
    for (var i = 0; i < indices.length; i++) {
      out.index(base + indices[i]);
    }
    if (outline == null || !outlined) return;
    final segment = _segments.length ~/ GpuStream.segmentLength;
    if (_edged.isEmpty || _edged.last.$1 != p || _edged.last.$2 != segment) {
      _edged.add((p, segment, IndexBuffer()));
    }
    final edges = _edged.last.$3;
    for (final i in outline) {
      edges.add(base + i);
    }
  }

  void cutFills(int p, int kind, BuiltMesh mesh, double cell) {
    final MeshChunk(:positions, :indices) = mesh.chunk;
    final cut = Subdivider(2, cell);
    for (var i = 0; i + 2 < indices.length; i += 3) {
      cut.add(positions, indices[i], indices[i + 1], indices[i + 2]);
    }
    final points = cut.vertices, order = cut.indices;
    for (final (from, to, low, high) in indexRuns(order)) {
      final slot = _slot(p, mesh.props, high - low);
      final base = _count - _base - low;
      for (var v = low; v < high; v++) {
        _vertex(points[v * 2], points[v * 2 + 1], slot, kind, 0, 0);
      }
      for (var i = from; i < to; i++) {
        out.index(base + order[i]);
      }
    }
  }

  GpuStream? finish(Int32List layerFirst) {
    if (out.indexCount == 0) return null;
    _endSegment();
    final outlines = <int>[];
    for (final (layer, segment, edges) in _edged) {
      if (edges.isEmpty) continue;
      outlines.addAll([layer, segment, out.indexCount, edges.length]);
      for (final i in edges.toList()) {
        out.index(i);
      }
    }
    return GpuStream(
      out.takeVertices(),
      out.takeIndices(),
      _slots,
      Int32List.fromList(_segments),
      layerFirst,
      outlines: Int32List.fromList(outlines),
      wide: wide,
    );
  }
}
