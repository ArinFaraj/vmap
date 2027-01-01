import 'dart:math' as math;
import 'dart:typed_data';

import 'built_tile.dart' show tileExtent;
import 'house_place.dart';
import 'mvt.dart';
import 'tile_id.dart';
import 'typed_buffer.dart';

/// The zoom down to which a vector source's tiles past its own deepest
/// zoom are cut from that deepest tile rather than drawn from it scaled:
/// MapLibre's default map maxZoom of 22 less its zoomLevelsToOverscale of 4.
const int splitZoom = 18;

/// [layers] of the tile [from], cut to its descendant [to], as [TileCutter]
/// does.
List<TileLayer> sliceLayers(
  Iterable<TileLayer> layers,
  TileId from,
  TileId to,
) => TileCutter(layers, from).cut(to);

/// Cuts the tile [from] to its descendants, as MapLibre's
/// sliceVectorTileLayer: scaled into their units and clipped to them with a
/// buffer of 128 units on a 4096 unit tile.
///
/// The tile's shapes are read once for all of them. A shape wholly in a
/// descendant, as most are, is moved there only when it is asked for.
class TileCutter {
  TileCutter(Iterable<TileLayer> layers, this.from)
    : _layers = [for (final layer in layers) _WholeLayer(layer)];

  final TileId from;
  final List<_WholeLayer> _layers;

  List<TileLayer> cut(TileId to) {
    final scale = 1 << (to.z - from.z);
    return [
      for (final layer in _layers)
        _SlicedLayer(
          layer,
          scale,
          ((to.x - from.x * scale) * layer.extent).toDouble(),
          ((to.y - from.y * scale) * layer.extent).toDouble(),
        ),
    ];
  }
}

/// A layer as it is before it is cut.
class _WholeLayer {
  _WholeLayer(this._layer) : name = _layer.name, extent = _layer.extent;

  final TileLayer _layer;
  final String name;
  final int extent;

  late final List<TileFeature> features = _layer.features;
  late final List<Map<String, Object?>?> _tags = List.filled(
    features.length,
    null,
  );

  Map<String, Object?> tags(int feature) =>
      _tags[feature] ??= features[feature].allTags(_layer);

  /// Every feature's points in turn, where each ring starts in them, and
  /// the first ring of each feature, with one more entry for the end.
  late Float64List coords;
  late Uint32List ringStarts, firstRing;

  /// The least x and y and the most x and y of each feature, and of each
  /// ring.
  late final Float64List bounds = _read();
  late Float64List ringBounds;

  static final GeometrySink _sink = GeometrySink();
  static final DoubleBuffer _points = DoubleBuffer(4096);
  static final DoubleBuffer _ringBounds = DoubleBuffer();
  static final IndexBuffer _starts = IndexBuffer(), _first = IndexBuffer();

  Float64List _read() {
    final points = _points..clear(), rings = _ringBounds..clear();
    final starts = _starts..length = 0, first = _first..length = 0;
    final bounds = Float64List(features.length * 4);
    final sink = _sink;
    for (var f = 0; f < features.length; f++) {
      sink.clear();
      features[f].readGeometry(sink);
      first.add(starts.length);
      final before = points.length ~/ 2;
      var minX = double.infinity, minY = double.infinity;
      var maxX = -double.infinity, maxY = -double.infinity;
      final c = sink.coords;
      for (var r = 0; r < sink.ringCount; r++) {
        final start = sink.ringStart(r), end = sink.ringEnd(r);
        starts.add(before + start);
        var x0 = double.infinity, y0 = double.infinity;
        var x1 = -double.infinity, y1 = -double.infinity;
        for (var i = start * 2; i < end * 2; i += 2) {
          final x = c[i], y = c[i + 1];
          if (x < x0) x0 = x;
          if (x > x1) x1 = x;
          if (y < y0) y0 = y;
          if (y > y1) y1 = y;
        }
        rings.add4(x0, y0, x1, y1);
        if (x0 < minX) minX = x0;
        if (x1 > maxX) maxX = x1;
        if (y0 < minY) minY = y0;
        if (y1 > maxY) maxY = y1;
      }
      bounds
        ..[f * 4] = minX
        ..[f * 4 + 1] = minY
        ..[f * 4 + 2] = maxX
        ..[f * 4 + 3] = maxY;
      points.addRange(c, 0, sink.coordCount);
    }
    first.add(starts.length);
    starts.add(points.length ~/ 2);
    coords = points.toFloat64List();
    ringBounds = rings.toFloat64List();
    ringStarts = starts.toList();
    firstRing = first.toList();
    return bounds;
  }
}

class _SlicedLayer implements TileLayer {
  _SlicedLayer(this._whole, this._scale, this._offsetX, this._offsetY);

  final _WholeLayer _whole;
  final int _scale;
  final double _offsetX, _offsetY;

  @override
  String get name => _whole.name;
  @override
  int get extent => _whole.extent;

  @override
  late final List<TileFeature> features = _cutFeatures();

  List<TileFeature> _cutFeatures() {
    final buffer = math.max(128, (128 * extent / 4096).round()).toDouble();
    final start = -buffer, end = extent + buffer;
    final out = <TileFeature>[];
    final bounds = _whole.bounds, count = _whole.features.length;
    for (var f = 0; f < count; f++) {
      final minX = bounds[f * 4] * _scale - _offsetX;
      final minY = bounds[f * 4 + 1] * _scale - _offsetY;
      final maxX = bounds[f * 4 + 2] * _scale - _offsetX;
      final maxY = bounds[f * 4 + 3] * _scale - _offsetY;
      if (!(maxX >= start && minX <= end && maxY >= start && minY <= end)) {
        continue;
      }
      final type = _whole.features[f].type;
      if (type != mvtPoint && type != mvtLine && type != mvtPolygon) continue;
      if (minX >= start && maxX <= end && minY >= start && maxY <= end) {
        out.add(_MovedFeature(this, f, type));
        continue;
      }
      out.add(_CutFeature(this, f, type, start, end));
    }
    return out;
  }

  /// Adds to [out] the rings of a feature that crosses the edge, scaled and
  /// moved, within [start] to [end] on both axes, polygons without their
  /// closing point, or the middle of each ring's whole to [middles] where they
  /// are asked for in place of them. The points stay as cut: MapLibre lays out
  /// the cut tile from them, not from its encoding.
  void _cutRings(
    int feature,
    int type,
    double start,
    double end, {
    GeometrySink? out,
    DoubleBuffer? middles,
  }) {
    final bounds = _whole.ringBounds;
    final last = _whole.firstRing[feature + 1];
    for (var r = _whole.firstRing[feature]; r < last; r++) {
      final from = _whole.ringStarts[r] * 2, to = _whole.ringStarts[r + 1] * 2;
      if (from == to) continue;
      final minX = bounds[r * 4] * _scale - _offsetX;
      final minY = bounds[r * 4 + 1] * _scale - _offsetY;
      final maxX = bounds[r * 4 + 2] * _scale - _offsetX;
      final maxY = bounds[r * 4 + 3] * _scale - _offsetY;
      if (maxX < start || minX > end || maxY < start || minY > end) continue;
      final inside =
          minX >= start && maxX <= end && minY >= start && maxY <= end;
      if (inside) {
        if (out != null) _addRing(out, type, from, to);
        if (middles != null) _addMiddle(r, middles);
        continue;
      }
      final cut = _clip(
        type,
        from,
        to,
        minX < start || maxX > end,
        minY < start || maxY > end,
        start,
        end,
      );
      var at = 0;
      for (final to in _ends) {
        if (middles != null) _addMiddle(r, middles);
        if (out != null) {
          if (type != mvtPoint) out.beginRing();
          final stop = type == mvtPolygon ? to - 2 : to;
          for (var i = at; i < stop; i += 2) {
            out.addPoint(cut[i], cut[i + 1]);
          }
        }
        at = to;
      }
    }
  }

  void _addRing(GeometrySink out, int type, int from, int to) {
    final coords = _whole.coords;
    final scale = _scale, offsetX = _offsetX, offsetY = _offsetY;
    if (type != mvtPoint) out.beginRing();
    for (var i = from; i < to; i += 2) {
      out.addPoint(
        coords[i] * scale - offsetX,
        coords[i + 1] * scale - offsetY,
      );
    }
  }

  static final DoubleBuffer _middles = DoubleBuffer();
  static final DoubleBuffer _ring = DoubleBuffer(), _cut = DoubleBuffer();
  static final List<int> _cutEnds = [], _ends = [];

  /// The ring of points [from] to [to] clipped to [start] to [end] on the
  /// axes it crosses their ends on, as MapLibre's clipGeometryOnAxis does on
  /// one and then the other: its pieces after each other, each ending where
  /// [_ends] says.
  DoubleBuffer _clip(
    int type,
    int from,
    int to,
    bool acrossX,
    bool acrossY,
    double start,
    double end,
  ) {
    final coords = _whole.coords;
    final ring = _ring..clear();
    for (var i = from; i < to; i += 2) {
      final x = coords[i] * _scale - _offsetX;
      final y = coords[i + 1] * _scale - _offsetY;
      if (type == mvtPoint &&
          !(x >= start && x <= end && y >= start && y <= end)) {
        continue;
      }
      ring.add2(x, y);
    }
    _ends.clear();
    if (type == mvtPoint) {
      if (!ring.isEmpty) _ends.add(ring.length);
      return ring;
    }
    final polygon = type == mvtPolygon;
    if (polygon) ring.add2(ring[0], ring[1]);
    var cut = ring;
    _ends.add(ring.length);
    if (acrossX) {
      cut = _cut..clear();
      _cutEnds.clear();
      _clipAxis(ring, 0, ring.length, polygon, start, end, 0, cut, _cutEnds);
      _ends
        ..clear()
        ..addAll(_cutEnds);
    }
    if (acrossY && _ends.isNotEmpty) {
      final from = cut;
      cut = (identical(from, ring) ? _cut : ring)..clear();
      _cutEnds.clear();
      var at = 0;
      for (final to in _ends) {
        _clipAxis(from, at, to, polygon, start, end, 1, cut, _cutEnds);
        at = to;
      }
      _ends
        ..clear()
        ..addAll(_cutEnds);
    }
    return cut;
  }

  /// Adds the numbers [from] to [to] of [line] to [out], clipped along
  /// [axis], 0 for x and 1 for y, and where each piece ends to [ends].
  static void _clipAxis(
    DoubleBuffer line,
    int from,
    int to,
    bool polygon,
    double start,
    double end,
    int axis,
    DoubleBuffer out,
    List<int> ends,
  ) {
    final points = line.data;
    var piece = out.length;
    for (var i = from; i < to - 2; i += 2) {
      final a = points[i + axis], b = points[i + 2 + axis];
      if (a < start) {
        if (b < start) continue;
        if (b > start) _cross(points, i, start, axis, out);
      } else if (a > end) {
        if (b > end) continue;
        if (b < end) _cross(points, i, end, axis, out);
      } else {
        out.add2(points[i], points[i + 1]);
      }
      var exited = false;
      if (b < start && a >= start) {
        _cross(points, i, start, axis, out);
        exited = true;
      }
      if (b > end && a <= end) {
        _cross(points, i, end, axis, out);
        exited = true;
      }
      if (!polygon && exited) {
        ends.add(out.length);
        piece = out.length;
      }
    }
    final last = points[to - 2 + axis];
    if (last >= start && last <= end) out.add2(points[to - 2], points[to - 1]);
    if (out.length == piece) return;
    if (polygon &&
        (out[piece] != out[out.length - 2] ||
            out[piece + 1] != out[out.length - 1])) {
      out.add2(out[piece], out[piece + 1]);
    }
    ends.add(out.length);
  }

  /// Adds where the edge from the point at [i] to the next is [at] on
  /// [axis].
  static void _cross(
    Float64List points,
    int i,
    double at,
    int axis,
    DoubleBuffer out,
  ) {
    final a = points[i + axis], other = 1 - axis;
    final t = (at - a) / (points[i + 2 + axis] - a);
    final o = points[i + other];
    final along = o + (points[i + 2 + other] - o) * t;
    axis == 0 ? out.add2(at, along) : out.add2(along, at);
  }

  void _addMiddle(int ring, DoubleBuffer middles) {
    final coords = _whole.coords;
    final from = _whole.ringStarts[ring] * 2;
    var to = _whole.ringStarts[ring + 1] * 2;
    if (to - from > 2 &&
        coords[from] == coords[to - 2] &&
        coords[from + 1] == coords[to - 1]) {
      to -= 2;
    }
    var sumX = 0.0, sumY = 0.0;
    for (var i = from; i < to; i += 2) {
      sumX += coords[i];
      sumY += coords[i + 1];
    }
    final place = housePlace(coords, from ~/ 2, to ~/ 2, tileExtent);
    final corners = (to - from) ~/ 2;
    middles
      ..add2(
        sumX / corners * _scale - _offsetX,
        sumY / corners * _scale - _offsetY,
      )
      ..add2(place.x.toDouble(), place.y.toDouble())
      ..add(place.area);
  }
}

abstract class _SlicedFeature implements TileFeature, CutFeature {
  _SlicedFeature(this._layer, this._feature, this.type);

  final _SlicedLayer _layer;
  final int _feature;

  @override
  final int type;

  @override
  int get cut => _layer._scale;

  @override
  Map<String, Object?> allTags(TileLayer layer) => _layer._whole.tags(_feature);
}

/// A feature wholly in the tile it is cut to.
class _MovedFeature extends _SlicedFeature {
  _MovedFeature(super.layer, super.feature, super.type);

  @override
  List<double>? get middles {
    if (type != mvtPolygon) return null;
    final whole = _layer._whole;
    final middles = _SlicedLayer._middles..clear();
    for (
      var r = whole.firstRing[_feature];
      r < whole.firstRing[_feature + 1];
      r++
    ) {
      if (whole.ringStarts[r] < whole.ringStarts[r + 1]) {
        _layer._addMiddle(r, middles);
      }
    }
    return middles.toFloat64List();
  }

  @override
  void readGeometry(GeometrySink out) {
    final whole = _layer._whole;
    final last = whole.firstRing[_feature + 1];
    if (type == mvtPoint) out.beginRing();
    for (var r = whole.firstRing[_feature]; r < last; r++) {
      final from = whole.ringStarts[r] * 2, to = whole.ringStarts[r + 1] * 2;
      if (from < to) _layer._addRing(out, type, from, to);
    }
    out.end();
  }
}

/// A feature the edge of its tile cuts, each time it is read.
class _CutFeature extends _SlicedFeature {
  _CutFeature(super.layer, super.feature, super.type, this._start, this._end);

  final double _start, _end;

  @override
  List<double>? get middles {
    if (type != mvtPolygon) return null;
    final middles = _SlicedLayer._middles..clear();
    _layer._cutRings(_feature, type, _start, _end, middles: middles);
    return middles.toFloat64List();
  }

  @override
  void readGeometry(GeometrySink out) {
    if (type == mvtPoint) out.beginRing();
    _layer._cutRings(_feature, type, _start, _end, out: out);
    out.end();
  }
}
