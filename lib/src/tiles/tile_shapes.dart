import 'dart:typed_data';

import '../style/style_model.dart';
import 'tessellate.dart';
import 'typed_buffer.dart';

/// The polygons, lines and points one bucket draws in a tile, or those of
/// one combination of property values within it. They are kept as they come,
/// and made into triangles only once the place each goes to is known.
class TileShapes {
  TileShapes(this.bucket, this.props);

  /// Index into the style's buckets.
  final int bucket;

  /// The property values every feature here shares, for a bucket whose paint
  /// reads them.
  final Map<String, Object?>? props;

  final DoubleBuffer _coords = DoubleBuffer(64);
  final List<_Shape> _shapes = [];

  int get pointCount => _coords.length ~/ 2;
  bool get isEmpty => _coords.isEmpty;

  double x(int point) => _coords[point * 2];
  double y(int point) => _coords[point * 2 + 1];

  void addPoint(double x, double y) => _coords.add2(x, y);

  /// Adds one polygon, as [FillMesher.addPolygon] takes it.
  void addPolygon(
    Float64List coords,
    int start,
    int end,
    List<int> holeStarts,
  ) {
    final (from, to) = _keep(coords, start, end);
    final holes = holeStarts.isEmpty ? const <int>[] : [...holeStarts];
    _shapes.add(_Polygon(from, to, holes));
  }

  /// Adds one line, as [LineMesher.addLine] takes it.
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
    final (from, to) = _keep(coords, start, end);
    _shapes.add(
      _Line(
        from,
        to,
        minDistance,
        cap: cap,
        closed: closed,
        join: join,
        shareBefore: shareBefore,
        sharePer: sharePer,
        miter: miter,
        round: round,
      ),
    );
  }

  /// Adds a ring's outline, as [LineMesher.addOutline] takes it.
  void addOutline(Float64List coords, int start, int end) {
    final (from, to) = _keep(coords, start, end);
    _shapes.add(_Outline(from, to));
  }

  (int, int) _keep(Float64List coords, int start, int end) {
    final from = pointCount;
    _coords.addRange(coords, start * 2, end * 2);
    return (from, pointCount);
  }

  /// Makes the polygons and lines into triangles for [sink]. With [north]
  /// or [south] the tile is at that end of the world, as [FillMesher] says.
  void mesh(
    MeshSink sink,
    Bucket bucket, {
    bool north = false,
    bool south = false,
  }) {
    final coords = _coords.data;
    late final fills = FillMesher(sink, north: north, south: south);
    late final lines = LineMesher(sink, edged: bucket.edged, join: bucket.join);
    for (final shape in _shapes) {
      switch (shape) {
        case _Polygon(:final from, :final to, :final holes):
          fills.addPolygon(coords, from, to, holes);
        case _Outline(:final from, :final to):
          lines.addOutline(coords, from, to);
        case final _Line line:
          lines.addLine(
            coords,
            line.from,
            line.to,
            line.minDistance,
            cap: line.cap,
            closed: line.closed,
            join: line.join,
            shareBefore: line.shareBefore,
            sharePer: line.sharePer,
            miter: line.miter,
            round: line.round,
          );
      }
    }
  }

  /// The points as a mesh for the canvas, which has their places alone.
  MeshChunk points() => MeshChunk(_coords.toFloat32List(), null, Uint16List(0));

  /// The polygons and lines as meshes for the canvas.
  List<MeshChunk> chunks(
    Bucket bucket, {
    bool north = false,
    bool south = false,
  }) {
    final sink = ChunkSink(
      stroked: bucket.kind == BucketKind.line,
      distances: bucket.dashed,
      offsets: bucket.offset,
    );
    mesh(sink, bucket, north: north, south: south);
    return sink.finish();
  }
}

/// A run of points, from one to before another.
sealed class _Shape {
  const _Shape(this.from, this.to);

  final int from, to;
}

final class _Polygon extends _Shape {
  const _Polygon(super.from, super.to, this.holes);

  final List<int> holes;
}

final class _Outline extends _Shape {
  const _Outline(super.from, super.to);
}

final class _Line extends _Shape {
  const _Line(
    super.from,
    super.to,
    this.minDistance, {
    required this.cap,
    required this.closed,
    required this.join,
    required this.shareBefore,
    required this.sharePer,
    required this.miter,
    required this.round,
  });

  final double minDistance, sharePer;
  final LineCap cap;
  final bool closed;
  final LineJoin? join;
  final double? shareBefore, miter, round;
}
