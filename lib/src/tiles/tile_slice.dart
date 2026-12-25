import 'dart:math' as math;
import 'dart:typed_data';

import 'mvt.dart';
import 'tile_id.dart';
import 'typed_buffer.dart';

/// The zoom down to which a vector source's tiles past its own deepest
/// zoom are cut from that deepest tile rather than drawn from it scaled:
/// MapLibre's default map maxZoom of 22 less its zoomLevelsToOverscale of 4.
const int splitZoom = 18;

/// [layers] of the tile [from], cut to its descendant [to], as MapLibre's
/// sliceVectorTileLayer: scaled into [to]'s units and clipped to it with a
/// buffer of 128 units on a 4096 unit tile.
List<TileLayer> sliceLayers(
  Iterable<TileLayer> layers,
  TileId from,
  TileId to,
) {
  final scale = 1 << (to.z - from.z);
  final out = <TileLayer>[];
  for (final layer in layers) {
    final extent = layer.extent;
    final offsetX = ((to.x - from.x * scale) * extent).toDouble();
    final offsetY = ((to.y - from.y * scale) * extent).toDouble();
    final buffer = math.max(128, (128 * extent / 4096).round()).toDouble();
    final features = <TileFeature>[];
    final sink = GeometrySink();
    for (final feature in layer.features) {
      sink.clear();
      feature.readGeometry(sink);
      final type = feature.type;
      final middles = type == mvtPolygon ? <double>[] : null;
      final rings = _cut(
        sink,
        type,
        scale,
        offsetX,
        offsetY,
        -buffer,
        extent + buffer,
        middles,
      );
      if (rings.isEmpty) continue;
      features.add(
        _SlicedFeature(type, feature.allTags(layer), rings, scale, middles),
      );
    }
    if (features.isNotEmpty) {
      out.add(_SlicedLayer(layer.name, extent, features));
    }
  }
  return out;
}

/// The rings in [sink], scaled and moved, within [start] to [end] on both
/// axes, polygons without their closing point. The points stay as cut:
/// MapLibre lays out the cut tile from them, not from its encoding.
///
/// Most of a tile lies wholly in or wholly out of one deeper tile, so only
/// a ring that crosses the edge is clipped.
List<List<double>> _cut(
  GeometrySink sink,
  int type,
  int scale,
  double offsetX,
  double offsetY,
  double start,
  double end,
  List<double>? middles,
) {
  final out = <List<double>>[];
  if (type != mvtPoint && type != mvtLine && type != mvtPolygon) return out;
  final coords = sink.coords;
  for (var r = 0; r < sink.ringCount; r++) {
    final from = sink.ringStart(r) * 2, to = sink.ringEnd(r) * 2;
    if (from == to) continue;
    var minX = double.infinity, minY = double.infinity;
    var maxX = -double.infinity, maxY = -double.infinity;
    var sumX = 0.0, sumY = 0.0;
    for (var i = from; i < to; i += 2) {
      final x = coords[i], y = coords[i + 1];
      sumX += x;
      sumY += y;
      if (x < minX) minX = x;
      if (x > maxX) maxX = x;
      if (y < minY) minY = y;
      if (y > maxY) maxY = y;
    }
    minX = minX * scale - offsetX;
    maxX = maxX * scale - offsetX;
    minY = minY * scale - offsetY;
    maxY = maxY * scale - offsetY;
    if (maxX < start || minX > end || maxY < start || minY > end) continue;
    final inside = minX >= start && maxX <= end && minY >= start && maxY <= end;
    final close = type == mvtPolygon && !inside;
    final ring = Float64List(to - from + (close ? 2 : 0));
    for (var i = from; i < to; i += 2) {
      ring[i - from] = coords[i] * scale - offsetX;
      ring[i - from + 1] = coords[i + 1] * scale - offsetY;
    }
    final ends =
        to - from > 2 &&
        coords[from] == coords[to - 2] &&
        coords[from + 1] == coords[to - 1];
    if (ends) {
      sumX -= coords[from];
      sumY -= coords[from + 1];
    }
    final corners = (to - from) ~/ 2 - (ends ? 1 : 0);
    void placed() => middles?.addAll([
      sumX / corners * scale - offsetX,
      sumY / corners * scale - offsetY,
    ]);
    if (inside) {
      out.add(ring);
      placed();
      continue;
    }
    if (close) {
      ring[to - from] = ring[0];
      ring[to - from + 1] = ring[1];
    }
    final cut = _clip(_clip([ring], type, start, end, 0), type, start, end, 1);
    for (final c in cut) {
      out.add(
        type == mvtPolygon ? Float64List.sublistView(c, 0, c.length - 2) : c,
      );
      placed();
    }
  }
  return out;
}

/// [rings] clipped to [start] to [end] along [axis], 0 for x and 1 for y,
/// as MapLibre's clipGeometryOnAxis.
List<Float64List> _clip(
  List<Float64List> rings,
  int type,
  double start,
  double end,
  int axis,
) {
  final out = <Float64List>[];
  if (type == mvtPoint) {
    for (final ring in rings) {
      for (var i = 0; i < ring.length; i += 2) {
        final a = ring[i + axis];
        if (a >= start && a <= end) {
          out.add(
            Float64List(2)
              ..[0] = ring[i]
              ..[1] = ring[i + 1],
          );
        }
      }
    }
    return out;
  }
  final polygon = type == mvtPolygon;
  final slice = DoubleBuffer();
  for (final line in rings) {
    final n = line.length ~/ 2;
    if (n == 0) continue;
    slice.clear();
    void cut(int i, int j, double at) {
      final t =
          (at - line[i * 2 + axis]) / (line[j * 2 + axis] - line[i * 2 + axis]);
      final other = 1 - axis;
      final o =
          line[i * 2 + other] + (line[j * 2 + other] - line[i * 2 + other]) * t;
      if (axis == 0) {
        slice.add2(at, o);
      } else {
        slice.add2(o, at);
      }
    }

    for (var i = 0; i < n - 1; i++) {
      final pos1 = line[i * 2 + axis], pos2 = line[i * 2 + 2 + axis];
      var exited = false;
      if (pos1 < start) {
        if (pos2 > start) cut(i, i + 1, start);
      } else if (pos1 > end) {
        if (pos2 < end) cut(i, i + 1, end);
      } else {
        slice.add2(line[i * 2], line[i * 2 + 1]);
      }
      if (pos2 < start && pos1 >= start) {
        cut(i, i + 1, start);
        exited = true;
      }
      if (pos2 > end && pos1 <= end) {
        cut(i, i + 1, end);
        exited = true;
      }
      if (!polygon && exited) {
        out.add(slice.toFloat64List());
        slice.clear();
      }
    }
    final lastPos = line[(n - 1) * 2 + axis];
    if (lastPos >= start && lastPos <= end) {
      slice.add2(line[(n - 1) * 2], line[(n - 1) * 2 + 1]);
    }
    if (polygon &&
        !slice.isEmpty &&
        (slice[0] != slice[slice.length - 2] ||
            slice[1] != slice[slice.length - 1])) {
      slice.add2(slice[0], slice[1]);
    }
    if (!slice.isEmpty) out.add(slice.toFloat64List());
  }
  return out;
}

class _SlicedLayer implements TileLayer {
  _SlicedLayer(this.name, this.extent, this.features);

  @override
  final String name;
  @override
  final int extent;
  @override
  final List<TileFeature> features;
}

class _SlicedFeature implements TileFeature, CutFeature {
  _SlicedFeature(this.type, this._tags, this._rings, this.cut, this.middles);

  @override
  final int type;
  final Map<String, Object?> _tags;
  final List<List<double>> _rings;

  @override
  final int cut;
  @override
  final List<double>? middles;

  @override
  Map<String, Object?> allTags(TileLayer layer) => _tags;

  @override
  void readGeometry(GeometrySink out) {
    if (type == mvtPoint) out.beginRing();
    for (final ring in _rings) {
      if (type != mvtPoint) out.beginRing();
      for (var i = 0; i < ring.length; i += 2) {
        out.addPoint(ring[i], ring[i + 1]);
      }
    }
    out.end();
  }
}
