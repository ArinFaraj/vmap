import 'dart:math' as math;
import 'dart:typed_data';

import 'built_tile.dart' show tileExtent;
import 'triangulate.dart';
import 'typed_buffer.dart';

/// The canvas takes 16 bit indices, so a polygon of more points is left out.
const int _maxVertices = 65000;

/// A chunk is cut once it holds this many vertices, so no single upload or
/// re-widening takes more than a fraction of a frame.
const int _chunkVertices = 16000;

/// How a line turns a corner.
enum LineJoin { round, bevel, miter, none }

/// How a line ends.
enum LineCap { butt, round, square }

enum _Join { round, bevel, miter, none, fakeround, flipbevel, butt, square }

/// Takes the vertices and triangles a mesher makes.
abstract interface class MeshSink {
  /// The number the next vertex gets.
  int get vertexCount;

  /// Told before a shape is added how many vertices it takes at most, which
  /// may start [vertexCount] over.
  void room(int vertices);

  /// Adds a fill's vertex and returns its number.
  int point(double x, double y);

  /// Adds a line's vertex and returns its number: the centre line point
  /// ([x], [y]), the direction ([ex], [ey]) it is drawn half a width away
  /// in, a [LineMesher] edge, how far [along] its line it is, the second
  /// number a dash or a pattern is drawn by, [across], and the direction
  /// ([ox], [oy]) a line offset moves it in.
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
  );

  void triangle(int a, int b, int c);

  /// Whether what draws these cuts a line's round end out of a square, which
  /// takes a quarter of the vertices of an end made round here.
  bool get cutsRound;

  /// Adds an edge of a fill's ring, for the outline drawn round it.
  void edge(int a, int b);
}

/// A mesh the canvas draws in one piece.
class MeshChunk {
  MeshChunk(
    this.positions,
    this.extrusions,
    this.indices, [
    this.distances,
    this.offsets,
  ]);

  final Float32List positions;

  /// Per-vertex offset direction for lines: the drawn position is
  /// `position + extrusion * halfWidth`. Null for fills.
  final Float32List? extrusions;
  final Uint16List indices;

  /// Per-vertex distance along its line as x, and as y where the vertex sits
  /// across the line from 0 to 1: the texture coordinates dashes and line
  /// patterns are drawn by. Null when not asked for.
  final Float32List? distances;

  /// Per-vertex direction a line moves in when it is drawn beside its centre
  /// line: the drawn position gains `offset * distance`. Null when not asked
  /// for.
  final Float32List? offsets;
}

/// Collects meshes for the canvas, cut into chunks.
class ChunkSink implements MeshSink {
  /// Collects lines when [stroked], fills otherwise.
  ChunkSink({
    this.stroked = false,
    this.distances = false,
    this.offsets = false,
  });

  final bool stroked;
  final bool distances;
  final bool offsets;
  final _pos = DoubleBuffer();
  final _ext = DoubleBuffer();
  final _dst = DoubleBuffer();
  final _off = DoubleBuffer();
  final _idx = IndexBuffer();

  @override
  bool get cutsRound => false;
  final List<MeshChunk> _chunks = [];

  @override
  int get vertexCount => _pos.length ~/ 2;

  @override
  void room(int vertices) {
    if (vertexCount > 0 && vertexCount + vertices > _chunkVertices) _flush();
  }

  @override
  int point(double x, double y) {
    _pos.add2(x, y);
    return vertexCount - 1;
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
    _pos.add2(x, y);
    _ext.add2(ex, ey);
    if (distances) _dst.add2(along, across);
    if (offsets) _off.add2(ox, oy);
    return vertexCount - 1;
  }

  @override
  void triangle(int a, int b, int c) => _idx
    ..add(a)
    ..add(b)
    ..add(c);

  @override
  void edge(int a, int b) {}

  void _flush() {
    // The canvas widens lines two vertices at a time.
    if (stroked && vertexCount.isOdd) {
      stroke(0, 0, 0, 0, LineMesher.edgeRound, 0, 0, 0, 0);
    }
    if (!_idx.isEmpty) {
      _chunks.add(
        MeshChunk(
          _pos.toFloat32List(),
          stroked ? _ext.toFloat32List() : null,
          Uint16List.fromList(_idx.toList()),
          distances ? _dst.toFloat32List() : null,
          offsets ? _off.toFloat32List() : null,
        ),
      );
    }
    for (final buffer in [_pos, _ext, _dst, _off]) {
      buffer.clear();
    }
    _idx.length = 0;
  }

  List<MeshChunk> finish() {
    _flush();
    for (final buffer in [_pos, _ext, _dst, _off]) {
      buffer.release();
    }
    _idx.release();
    return _chunks;
  }
}

class FillMesher {
  FillMesher(this._sink, {this.north = false, this.south = false});

  final MeshSink _sink;

  static final IndexBuffer _noPoles = IndexBuffer(1);

  /// The tile is at the top or the bottom of the world: what reaches its
  /// edge there is cut at it and drawn on to the pole, as MapLibre's
  /// `_fillPoles` does, with vertices at [northPole] or [southPole].
  final bool north, south;

  /// The y of a vertex the globe puts at the north pole, and the flat map
  /// leaves out.
  static const double northPole = -32768;
  static const double southPole = 32767;

  /// Adds one polygon: an outer ring followed by its holes, as flat x,y pairs
  /// in [coords] from point [start] to [end]. [holeStarts] are point indices
  /// relative to [start].
  void addPolygon(
    Float64List coords,
    int start,
    int end,
    List<int> holeStarts,
  ) {
    final sink = _sink;
    var count = end - start;
    if (count < 3 || count > _maxVertices) return;
    if (north || south) {
      (coords, holeStarts) = _cutAtPoles(
        Float64List.sublistView(coords, start * 2, end * 2),
        holeStarts,
      );
      start = 0;
      count = coords.length ~/ 2;
      if (count < 3 || count > _maxVertices) return;
    }
    final triangles = triangulate(coords, start, start + count, holeStarts);
    if (triangles.isEmpty) return;
    final poles = north || south ? _poleEdges(coords, triangles) : _noPoles;
    sink.room(count + poles.length ~/ 3);
    final base = sink.vertexCount;
    for (var i = start * 2; i < (start + count) * 2; i += 2) {
      sink.point(coords[i], coords[i + 1]);
    }
    for (var t = 0; t + 2 < triangles.length; t += 3) {
      sink.triangle(
        base + triangles[t],
        base + triangles[t + 1],
        base + triangles[t + 2],
      );
    }
    for (var r = 0; r <= holeStarts.length; r++) {
      final from = r == 0 ? 0 : holeStarts[r - 1];
      final to = r < holeStarts.length ? holeStarts[r] : count;
      for (var i = from; i < to; i++) {
        sink.edge(base + i, base + (i + 1 < to ? i + 1 : from));
      }
    }
    // A triangle from each edge along the end of the world to its pole.
    for (var e = 0; e < poles.length; e += 3) {
      final a = poles[e], b = poles[e + 1];
      final v = sink.point(
        (coords[a * 2] + coords[b * 2]) / 2,
        poles[e + 2] == 0 ? northPole : southPole,
      );
      sink.triangle(base + a, base + b, v);
    }
  }

  /// [flat]'s rings, from [holeStarts], cut to the tile's edge at the top
  /// of the world when [north] and at its bottom when [south].
  (Float64List, List<int>) _cutAtPoles(Float64List flat, List<int> holeStarts) {
    final out = <double>[];
    final starts = <int>[];
    final points = flat.length ~/ 2;
    for (var r = 0; r <= holeStarts.length; r++) {
      final from = r == 0 ? 0 : holeStarts[r - 1];
      final to = r < holeStarts.length ? holeStarts[r] : points;
      var ring = [for (var i = from * 2; i < to * 2; i++) flat[i]];
      if (north) ring = _cut(ring, 0, true);
      if (south) ring = _cut(ring, tileExtent.toDouble(), false);
      if (ring.length < 6) {
        if (r == 0) return (Float64List(0), const []);
        continue;
      }
      if (r > 0) starts.add(out.length ~/ 2);
      out.addAll(ring);
    }
    return (Float64List.fromList(out), starts);
  }

  /// [ring] cut to y at least [edge] when [below], else at most.
  static List<double> _cut(List<double> ring, double edge, bool below) {
    bool inside(double y) => below ? y >= edge : y <= edge;
    final out = <double>[];
    final n = ring.length ~/ 2;
    for (var i = 0; i < n; i++) {
      final ax = ring[i * 2], ay = ring[i * 2 + 1];
      final j = (i + 1) % n;
      final bx = ring[j * 2], by = ring[j * 2 + 1];
      if (inside(ay)) out.addAll([ax, ay]);
      if (inside(ay) != inside(by)) {
        final t = (edge - ay) / (by - ay);
        out.addAll([ax + (bx - ax) * t, edge]);
      }
    }
    return out;
  }

  /// The edges of [triangles] over the points of [flat] on the world's top
  /// or bottom edge, two points each and 0 for the north pole or 1.
  IndexBuffer _poleEdges(Float64List flat, IndexBuffer triangles) {
    final edges = IndexBuffer();
    for (var t = 0; t + 2 < triangles.length; t += 3) {
      for (var e = 0; e < 3; e++) {
        final i0 = triangles[t + e], i1 = triangles[t + (e + 1) % 3];
        final y0 = flat[i0 * 2 + 1], y1 = flat[i1 * 2 + 1];
        if (y0 != y1) continue;
        if (north && y0 == 0) edges.add3(i0, i1, 0);
        if (south && y0 == tileExtent) edges.add3(i0, i1, 1);
      }
    }
    return edges;
  }
}

/// Turns polylines into triangles. Gentle bends share mitred vertices, sharp
/// ones are joined the way [join] says, and ends get round caps. Every vertex
/// keeps the centre-line point and an offset vector, so one mesh serves any
/// stroke width.
class LineMesher {
  LineMesher(
    this._sink, {
    this.edged = false,
    this.join = LineJoin.round,
    this.miterLimit = 2,
    this.roundLimit = 1.05,
    this.sharpCorner = 120,
  });

  final MeshSink _sink;

  /// What a vertex's edge is faded by: [edgeLeft] or [edgeRight] for one on
  /// that side of its line, faded by how far across the line a pixel is, or
  /// [edgeRound] for one of a round cap or join, faded by its distance from
  /// the centre line point. A butt end is followed by a pair the GPU moves
  /// a pixel past it, [edgeLeftAhead] to [edgeRightBehind], and draws
  /// nothing beyond the end, so under multisampling the end is cut at pixel
  /// centres as MapLibre's is. A round end drawn as a square has a pair half a
  /// line's width past it, [edgeLeftRound] and [edgeRightRound], and the GPU
  /// cuts the half circle out of what lies between.
  static const edgeLeft = 0,
      edgeRight = 1,
      edgeRound = 2,
      edgeLeftAhead = 3,
      edgeLeftBehind = 4,
      edgeRightAhead = 5,
      edgeRightBehind = 6,
      edgeLeftRound = 7,
      edgeRightRound = 8;

  final LineJoin join;

  /// The rim of a cap or join sits on the line's edge across its width
  /// instead of on its middle.
  final bool edged;

  /// The direction the vertices being added move in for a line offset.
  double _ox = 0;
  double _oy = 0;

  /// How far along the current line the vertices being added are.
  double _along = 0;

  /// Set while a line is added by its share of a longer line: the share
  /// before it, and the share one unit of its length is.
  double? _shareBefore;
  double _sharePer = 0;

  /// The width of the picture a line is drawn through by its share.
  static const double shareSpan = 256;

  static const double _arcStep = math.pi / 6;
  static const int _fanVertices = 9;
  static const int _maxPoints = 1800;

  /// `line-miter-limit` and `line-round-limit`: the longest mitre, in
  /// line widths, before a mitre join is bevelled, and the shortest before
  /// a round join is rounded.
  final double miterLimit;
  final double roundLimit;

  /// The limits of the line being added.
  double _miterLimit = 2, _roundLimit = 1.05;

  /// How far from a sharp corner a vertex is added, in tile units, so a
  /// dash tilts over a shorter part of the line: MapLibre's 15 pixels.
  final double sharpCorner;

  static final double _cosHalfSharpCorner = math.cos(75 / 2 * math.pi / 180);
  static const double _degPerTriangle = 20;
  static const double _maxOffsetMiter = 2;
  static const double _offsetFallbackStart = 3;
  static const double _offsetFallbackEnd = 8;

  static Float64List _pts = Float64List(512);

  void addLine(
    Float64List coords,
    int start,
    int end,
    double minDistance, {
    LineCap cap = LineCap.butt,
    bool closed = false,
    LineJoin? join,
    double? shareBefore,
    double sharePer = 0,
    double? miter,
    double? round,
  }) {
    join ??= this.join;
    _miterLimit = miter ?? this.miterLimit;
    _roundLimit = round ?? this.roundLimit;
    if (end - start < 2) return;
    if (end - start > _maxPoints) {
      final mid = start + _maxPoints - 1;
      var first = 0.0;
      if (shareBefore != null) {
        for (var i = start + 1; i <= mid; i++) {
          final dx = coords[i * 2] - coords[i * 2 - 2];
          final dy = coords[i * 2 + 1] - coords[i * 2 - 1];
          first += math.sqrt(dx * dx + dy * dy);
        }
      }
      addLine(
        coords,
        start,
        mid + 1,
        minDistance,
        cap: cap,
        join: join,
        shareBefore: shareBefore,
        sharePer: sharePer,
        miter: miter,
        round: round,
      );
      addLine(
        coords,
        mid,
        end,
        minDistance,
        cap: cap,
        join: join,
        shareBefore: shareBefore == null
            ? null
            : shareBefore + first * sharePer,
        sharePer: sharePer,
        miter: miter,
        round: round,
      );
      return;
    }
    _shareBefore = shareBefore;
    _sharePer = sharePer;
    if ((end - start) * 2 > _pts.length) _pts = Float64List((end - start) * 4);
    final pts = _pts;
    final minSq = minDistance * minDistance;
    var n = 0;
    for (var i = start; i < end; i++) {
      final x = coords[i * 2];
      final y = coords[i * 2 + 1];
      if (n > 0) {
        final dx = x - pts[n * 2 - 2];
        final dy = y - pts[n * 2 - 1];
        final dSq = dx * dx + dy * dy;
        if (dSq == 0 || (dSq < minSq && i != end - 1)) continue;
      }
      pts[n * 2] = x;
      pts[n * 2 + 1] = y;
      n++;
    }
    if (n < 2) return;
    _sink.room(n * 32 + 2 * _fanVertices);
    _along = 0;
    _e1 = _e2 = -1;
    if (closed) {
      while (n > 2 && pts[n * 2 - 2] == pts[0] && pts[n * 2 - 1] == pts[1]) {
        n--;
      }
      if (n < 3) return;
      pts[n * 2] = pts[0];
      pts[n * 2 + 1] = pts[1];
      n++;
    }
    final miterLimit = join == LineJoin.bevel ? 1.05 : _miterLimit;
    final roundLimit = _roundLimit;
    final last = n - 1;

    double cx = 0, cy = 0;
    var hasCurrent = false;
    double px = 0, py = 0;
    var hasPrev = false;
    double pnx = 0, pny = 0;
    double nnx = 0, nny = 0;
    var hasNext = false;
    if (closed) {
      cx = pts[last * 2 - 2];
      cy = pts[last * 2 - 1];
      hasCurrent = true;
      _normal(cx, cy, pts[0], pts[1]);
      nnx = _nx;
      nny = _ny;
      hasNext = true;
    }

    for (var i = 0; i < n; i++) {
      final hasFollowing = i < last || closed;
      final fx = i < last ? pts[i * 2 + 2] : pts[2];
      final fy = i < last ? pts[i * 2 + 3] : pts[3];
      if (hasNext) {
        pnx = nnx;
        pny = nny;
      }
      if (hasCurrent) {
        px = cx;
        py = cy;
        hasPrev = true;
      }
      cx = pts[i * 2];
      cy = pts[i * 2 + 1];
      hasCurrent = true;
      if (hasFollowing) {
        _normal(cx, cy, fx, fy);
        nnx = _nx;
        nny = _ny;
      } else {
        nnx = pnx;
        nny = pny;
      }
      if (!hasNext) {
        pnx = nnx;
        pny = nny;
      }
      hasNext = true;

      var jx = pnx + nnx;
      var jy = pny + nny;
      final jl = math.sqrt(jx * jx + jy * jy);
      // Of a line that turns straight back, rounding may leave next to nothing
      // in place of nothing, which points anywhere.
      if (jl > 1e-9) {
        jx /= jl;
        jy /= jl;
      } else {
        jx = jy = 0;
      }
      final cosAngle = pnx * nnx + pny * nny;
      final cosHalf = jx * nnx + jy * nny;
      final miterLength = cosHalf != 0 ? 1 / cosHalf : double.infinity;
      final approxAngle = 2 * math.sqrt(math.max(0.0, 2 - 2 * cosHalf));
      final sharp = cosHalf < _cosHalfSharpCorner && hasPrev && hasFollowing;
      final turnsLeft = pnx * nny - pny * nnx > 0;
      final reach = math.min(miterLength, _maxOffsetMiter);
      final ojx = jx * reach;
      final ojy = jy * reach;
      final fallback = math.min(
        math.max(
          (miterLength - _offsetFallbackStart) /
              (_offsetFallbackEnd - _offsetFallbackStart),
          0.0,
        ),
        1.0,
      );

      if (sharp && i > 0) {
        final ddx = cx - px;
        final ddy = cy - py;
        final prevLength = math.sqrt(ddx * ddx + ddy * ddy);
        if (prevLength > 2 * sharpCorner) {
          final k = sharpCorner / prevLength;
          final nx = cx - (ddx * k).roundToDouble();
          final ny = cy - (ddy * k).roundToDouble();
          _along += _dist(px, py, nx, ny);
          final (ox, oy) = _besideJoin(pnx, pny, ojx, ojy, fallback);
          _pair(nx, ny, pnx, pny, 0, 0, ox, oy);
          px = nx;
          py = ny;
        }
      }

      final middle = hasPrev && hasFollowing;
      var current = middle
          ? (join == LineJoin.none ? _Join.none : _Join.values[join.index])
          : closed
          ? _Join.butt
          : cap == LineCap.round
          ? _Join.round
          : cap == LineCap.square
          ? _Join.square
          : _Join.butt;
      if (middle && current == _Join.round) {
        if (miterLength < roundLimit) {
          current = _Join.miter;
        } else if (miterLength <= 2) {
          current = _Join.fakeround;
        }
      }
      if (current == _Join.miter && miterLength > miterLimit) {
        current = _Join.bevel;
      }
      if (current == _Join.bevel) {
        if (miterLength > 2) current = _Join.flipbevel;
        if (miterLength < miterLimit) current = _Join.miter;
      }

      if (hasPrev) _along += _dist(px, py, cx, cy);

      switch (current) {
        case _Join.miter:
          _pair(cx, cy, jx * miterLength, jy * miterLength, 0, 0, ojx, ojy);
        case _Join.flipbevel:
          double bx, by;
          if (miterLength > 100) {
            bx = -nnx;
            by = -nny;
          } else {
            final sx = pnx + nnx, sy = pny + nny;
            final dx = pnx - nnx, dy = pny - nny;
            final bevel =
                miterLength *
                math.sqrt(sx * sx + sy * sy) /
                math.sqrt(dx * dx + dy * dy);
            final k = bevel * (turnsLeft ? -1.0 : 1.0);
            bx = -jy * k;
            by = jx * k;
          }
          final (ox, oy) = _eased(ojx, ojy, bx, by, fallback);
          _pair(cx, cy, bx, by, 0, 0, ox, oy);
          final (ox2, oy2) = _eased(ojx, ojy, -bx, -by, fallback);
          _pair(cx, cy, -bx, -by, 0, 0, ox2, oy2);
        case _Join.bevel || _Join.fakeround:
          final shift = -math.sqrt(miterLength * miterLength - 1);
          final shiftA = turnsLeft ? shift : 0.0;
          final shiftB = turnsLeft ? 0.0 : shift;
          if (hasPrev) _pair(cx, cy, pnx, pny, shiftA, shiftB, ojx, ojy);
          if (current == _Join.fakeround) {
            final steps = (approxAngle * 180 / math.pi / _degPerTriangle)
                .round();
            for (var m = 1; m < steps; m++) {
              var t = m / steps;
              if (t != 0.5) {
                final t2 = t - 0.5;
                final a =
                    1.0904 +
                    cosAngle *
                        (-3.2452 + cosAngle * (3.55645 - cosAngle * 1.43519));
                final b =
                    0.848013 + cosAngle * (-1.06021 + cosAngle * 0.215638);
                t = t + t * t2 * (t - 1) * (a * t2 * t2 + b);
              }
              var ex = (nnx - pnx) * t + pnx;
              var ey = (nny - pny) * t + pny;
              final el = math.sqrt(ex * ex + ey * ey);
              final k = (turnsLeft ? -1.0 : 1.0) / el;
              ex *= k;
              ey *= k;
              _ox = turnsLeft ? -ojx : ojx;
              _oy = turnsLeft ? -ojy : ojy;
              _strip(_vertex(cx, cy, ex, ey, turnsLeft ? 1 : 0), turnsLeft);
            }
          }
          if (hasFollowing) {
            _pair(cx, cy, nnx, nny, -shiftA, -shiftB, ojx, ojy);
          }
        case _Join.butt:
          if (!hasPrev) _past(cx, cy, jx, jy, ojx, ojy, ahead: false);
          _pair(cx, cy, jx, jy, 0, 0, ojx, ojy);
          if (hasPrev) _past(cx, cy, jx, jy, ojx, ojy, ahead: true);
        case _Join.square:
          final k = hasPrev ? 1.0 : -1.0;
          _pair(cx, cy, jx, jy, k, k, ojx, ojy);
        case _Join.none:
          _pair(cx, cy, pnx, pny, 0, 0, pnx, pny);
          _e1 = _e2 = -1;
          _pair(cx, cy, nnx, nny, 0, 0, nnx, nny);
        case _Join.round:
          if (hasPrev) {
            final (ox, oy) = _eased(ojx, ojy, pnx, pny, fallback);
            _pair(cx, cy, pnx, pny, 0, 0, ox, oy);
            if (_sink.cutsRound) {
              _square(cx, cy, pnx, pny, 1);
            } else {
              _fan(cx, cy, pnx, pny, _backwards);
            }
          }
          if (hasFollowing) {
            final (ox, oy) = _eased(ojx, ojy, nnx, nny, fallback);
            _ox = ox;
            _oy = oy;
            _e1 = _e2 = -1;
            if (_sink.cutsRound) {
              _square(cx, cy, nnx, nny, -1);
            } else {
              _fan(cx, cy, nnx, nny, _forwards);
            }
            _pair(cx, cy, nnx, nny, 0, 0, ox, oy);
          }
      }

      if (sharp && i < last) {
        final ddx = fx - cx;
        final ddy = fy - cy;
        final nextLength = math.sqrt(ddx * ddx + ddy * ddy);
        if (nextLength > 2 * sharpCorner) {
          final k = sharpCorner / nextLength;
          final nx = cx + (ddx * k).roundToDouble();
          final ny = cy + (ddy * k).roundToDouble();
          _along += _dist(cx, cy, nx, ny);
          final (ox, oy) = _besideJoin(nnx, nny, ojx, ojy, fallback);
          _pair(nx, ny, nnx, nny, 0, 0, ox, oy);
          cx = nx;
          cy = ny;
        }
      }
    }
  }

  /// The normal [_normal] found last.
  double _nx = 0, _ny = 0;

  void _normal(double ax, double ay, double bx, double by) {
    final dx = bx - ax;
    final dy = by - ay;
    final l = math.sqrt(dx * dx + dy * dy);
    _nx = -dy / l;
    _ny = dx / l;
  }

  static double _dist(double ax, double ay, double bx, double by) {
    final dx = bx - ax;
    final dy = by - ay;
    return math.sqrt(dx * dx + dy * dy);
  }

  static (double, double) _eased(
    double ox,
    double oy,
    double nx,
    double ny,
    double k,
  ) => (ox + (nx - ox) * k, oy + (ny - oy) * k);

  /// Where a line offset moves a vertex beside a join: a corner is moved along
  /// its line as well as across it, by ([ox], [oy]), and a vertex near it on
  /// the stretch with the normal ([nx], [ny]) goes along by as much, or the
  /// line would fold back on itself. MapLibre's offsetNormalNearJoin.
  static (double, double) _besideJoin(
    double nx,
    double ny,
    double ox,
    double oy,
    double fallback,
  ) {
    final across = ox * nx + oy * ny;
    var ax = ox - nx * across, ay = oy - ny * across;
    final most = math.sqrt(_maxOffsetMiter * _maxOffsetMiter - 1);
    final along = math.sqrt(ax * ax + ay * ay);
    if (along > most) {
      ax *= most / along;
      ay *= most / along;
    }
    return _eased(nx + ax, ny + ay, nx, ny, fallback);
  }

  /// The last two vertices of the strip being added, on the line's left and
  /// right: each new vertex makes a triangle with them, as MapLibre's line
  /// bucket strings its vertices.
  int _e1 = -1;
  int _e2 = -1;

  void _strip(int v, bool right) {
    if (_e1 >= 0 && _e2 >= 0) _sink.triangle(_e1, v, _e2);
    if (right) {
      _e2 = v;
    } else {
      _e1 = v;
    }
  }

  /// The pair past a butt end at ([x], [y]), [ahead] of it or behind.
  void _past(
    double x,
    double y,
    double nx,
    double ny,
    double ox,
    double oy, {
    required bool ahead,
  }) {
    _ox = ox;
    _oy = oy;
    _strip(
      _vertex(x, y, nx, ny, 0, ahead ? edgeLeftAhead : edgeLeftBehind),
      false,
    );
    _strip(
      _vertex(x, y, -nx, -ny, 1, ahead ? edgeRightAhead : edgeRightBehind),
      true,
    );
  }

  /// Adds a vertex either side of ([x], [y]) along the normal ([nx], [ny]),
  /// each moved along the line by [endLeft] and [endRight] half widths, as
  /// MapLibre's addCurrentVertex; ([ox], [oy]) is where a line offset moves
  /// them.
  void _pair(
    double x,
    double y,
    double nx,
    double ny,
    double endLeft,
    double endRight,
    double ox,
    double oy,
  ) {
    _ox = ox;
    _oy = oy;
    _strip(_vertex(x, y, nx + ny * endLeft, ny - nx * endLeft, 0), false);
    _strip(_vertex(x, y, -nx + ny * endRight, -ny - nx * endRight, 1), true);
  }

  /// The pair of a round end drawn as a square, half a width [ahead] of
  /// ([x], [y]).
  void _square(double x, double y, double nx, double ny, double ahead) {
    final tx = ny * ahead, ty = -nx * ahead;
    _strip(_vertex(x, y, nx + tx, ny + ty, 0, edgeLeftRound), false);
    _strip(_vertex(x, y, tx - nx, ty - ny, 1, edgeRightRound), true);
  }

  /// The cosine and sine of each turn of a half circle's fan and how it
  /// ends, turning one way and the other.
  static final Float64List _forwards = _turns(1), _backwards = _turns(-1);

  static Float64List _turns(int direction) {
    final steps = (math.pi / _arcStep).ceil();
    final step = math.pi / steps * direction;
    final reach = 1 / math.cos(step / 2);
    return Float64List.fromList([
      for (var j = 0; j < steps; j++) ...[
        math.cos(step * (j + 0.5)) * reach,
        math.sin(step * (j + 0.5)) * reach,
      ],
      math.cos(math.pi * direction),
      math.sin(math.pi * direction),
    ]);
  }

  /// A round fan around ([cx], [cy]) from the offset ([ex], [ey]) through
  /// the [turns] of half a circle: the polygon around the arc, so the GPU can
  /// cut the true arc out of it.
  void _fan(double cx, double cy, double ex, double ey, Float64List turns) {
    final across = edged ? 0.0 : 0.5;
    final v = _vertex(cx, cy, 0, 0, 0.5, edgeRound);
    _vertex(cx, cy, ex, ey, across, edgeRound);
    for (var j = 0; j < turns.length; j += 2) {
      final c = turns[j], s = turns[j + 1];
      _vertex(cx, cy, ex * c - ey * s, ex * s + ey * c, across, edgeRound);
    }
    for (var j = 0; j < turns.length ~/ 2; j++) {
      _sink.triangle(v, v + 1 + j, v + 2 + j);
    }
  }

  /// [across] is where the vertex sits over the line's width: 0 on its left
  /// edge, 1 on its right.
  int _vertex(
    double x,
    double y,
    double ex,
    double ey,
    double across, [
    int? edge,
  ]) {
    final before = _shareBefore;
    return _sink.stroke(
      x,
      y,
      ex,
      ey,
      edge ?? (across < 0.5 ? edgeLeft : edgeRight),
      before == null ? _along : (before + _along * _sharePer) * shareSpan,
      // A gradient line keeps its distance where another keeps where the
      // vertex sits across it, for dashes over the gradient.
      before == null ? across : _along,
      _ox,
      _oy,
    );
  }

  /// A fill's outline round the ring of [coords] from [start] to [end]:
  /// a quad on each edge and nothing at its corners, as MapLibre draws the
  /// outline as one pixel lines that need no joins.
  void addOutline(Float64List coords, int start, int end) {
    if (end - start < 2) return;
    _along = 0;
    _ox = _oy = 0;
    _shareBefore = null;
    for (var i = start; i + 1 < end; i++) {
      final x0 = coords[i * 2], y0 = coords[i * 2 + 1];
      final x1 = coords[i * 2 + 2], y1 = coords[i * 2 + 3];
      final dx = x1 - x0, dy = y1 - y0;
      final length = math.sqrt(dx * dx + dy * dy);
      if (length == 0) continue;
      final nx = -dy / length, ny = dx / length;
      _sink.room(4);
      final a = _vertex(x0, y0, nx, ny, 0);
      final b = _vertex(x0, y0, -nx, -ny, 1);
      final c = _vertex(x1, y1, nx, ny, 0);
      final d = _vertex(x1, y1, -nx, -ny, 1);
      _sink
        ..triangle(a, b, c)
        ..triangle(b, d, c);
    }
  }
}
