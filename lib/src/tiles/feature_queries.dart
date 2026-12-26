import 'dart:math' as math;

import 'package:latlong2/latlong.dart' show LatLng;

import '../camera/camera.dart';
import '../camera/mercator.dart';
import '../style/style_model.dart';
import 'protocol.dart';
import 'query.dart';
import 'built_tile.dart';
import 'tile_id.dart';
import 'tiles.dart';
import 'worker.dart';

/// What the map shows at a point or in an area, and what its clusters hold,
/// read from the tiles of the engine's sources off the UI thread.
class FeatureQueries {
  FeatureQueries(this._sources, this._frame, this._sheet);

  final List<TileSource> Function() _sources;

  /// The frame last drawn, whose zoom picks the tiles read.
  final MapFrame? Function() _frame;
  final StyleSheet? Function() _sheet;

  /// What the map shows at [point]: the features the style draws within
  /// [radius] logical pixels of it, topmost first. With [layers], only
  /// what those style layers draw, ranked by them alone. A circle or a line
  /// is there up to its drawn edge. Of one layer's, those the point is on
  /// come before those near it. It reads the tiles
  /// again off the UI thread, so it answers a moment later.
  Future<List<VmapFeature>> featuresAt(
    LatLng point, {
    double radius = 6,
    List<String>? layers,
  }) async {
    final camera = _frame();
    final sheet = _sheet();
    if (camera == null || sheet == null) return const [];
    final ranks = layers == null ? null : _ranks(sheet, layers);
    final wx = worldX(point.longitude);
    final wy = worldY(point.latitude);
    final styleZoom = camera.zoom - 1 + sheet.zoomOffset;
    final found = <(int, double, VmapFeature)>[];
    await Future.wait([
      for (final (i, s) in List.of(_sources()).indexed)
        if (ranks == null || _draws(sheet, ranks, i))
          () async {
            final z = tileZoomAt(camera.zoom, s.pool.maxZoom);
            final n = 1 << z;
            final unit = tileExtent / (256.0 * math.pow(2, camera.zoom - z));
            final tx = (wx * n).floor().clamp(0, n - 1);
            final ty = (wy * n).floor().clamp(0, n - 1);
            // A circle reaches over the edge of the tile its middle is in.
            final reach = drawsCircles(sheet, i)
                ? (radius + widestReach) * unit / tileExtent
                : 0.0;
            await Future.wait([
              for (
                var y = math.max(math.min((wy * n - reach).floor(), ty), 0);
                y <= math.min(math.max((wy * n + reach).floor(), ty), n - 1);
                y++
              )
                for (
                  var x = math.min((wx * n - reach).floor(), tx);
                  x <= math.max((wx * n + reach).floor(), tx);
                  x++
                )
                  () async {
                    final tile = TileId(z, x % n, y);
                    final hits = await s.pool.query(
                      tile,
                      (wx * n - x) * tileExtent,
                      (wy * n - y) * tileExtent,
                      radius * unit,
                      styleZoom,
                      pixel: unit,
                    );
                    for (final hit in hits) {
                      final order = ranks == null
                          ? hit.order
                          : _topmost(hit, ranks);
                      if (order == null) continue;
                      final feature = _feature(s.def.name, tile, hit);
                      found.add((order, hit.past / unit, feature));
                    }
                  }(),
            ]);
          }(),
    ]);
    found.sort((a, b) {
      final byLayer = b.$1 - a.$1;
      return byLayer != 0 ? byLayer : a.$2.compareTo(b.$2);
    });
    return [for (final f in found) f.$3];
  }

  /// Where each of [layers] draws in [sheet], counted from the bottom as
  /// [TileHit.order] counts.
  static Map<String, int> _ranks(StyleSheet sheet, List<String> layers) => {
    for (final (i, layer) in sheet.layers.indexed)
      if (layers.contains(layer.id)) layer.id: i,
    for (final (i, symbol) in sheet.symbols.indexed)
      if (layers.contains(symbol.id)) symbol.id: sheet.layers.length + i,
  };

  /// Whether any of [ranks]' layers draws from source [source].
  static bool _draws(StyleSheet sheet, Map<String, int> ranks, int source) =>
      ranks.values.any((rank) {
        final symbol = rank - sheet.layers.length;
        return source ==
            (symbol < 0
                ? sheet.buckets[sheet.layers[rank].bucket].source
                : sheet.symbols[symbol].source);
      });

  /// The rank of the topmost of [ranks]' layers that draws [hit], or null
  /// when none does.
  static int? _topmost(TileHit hit, Map<String, int> ranks) {
    for (final id in hit.layers) {
      if (ranks[id] case final rank?) return rank;
    }
    return null;
  }

  static VmapFeature _feature(String source, TileId tile, TileHit hit) {
    final n = 1 << tile.z;
    return VmapFeature(
      source: source,
      sourceLayer: hit.sourceLayer,
      geometryType: hit.geometryType,
      layers: hit.layers,
      geometry: [
        for (final ring in hit.rings)
          [
            for (var i = 0; i + 1 < ring.length; i += 2)
              LatLng(
                latitudeAt((tile.y + ring[i + 1] / 4096) / n),
                longitudeAt((tile.x + ring[i] / 4096) / n),
              ),
          ],
      ],
      id: hit.properties[r'$id'],
      properties: {
        for (final e in hit.properties.entries)
          if (e.key != r'$id') e.key: e.value,
      },
    );
  }

  /// What the map shows between [southWest] and [northEast]: the features
  /// the style draws that touch the box, topmost first. It reads the tiles
  /// again off the UI thread, so it answers a moment later.
  ///
  /// A feature with an id comes once. One without, lying over the edge of a
  /// tile, comes once for each tile it is in. A
  /// box much larger than the screen is read from shallower tiles, which
  /// carry less.
  Future<List<VmapFeature>> featuresIn(
    LatLng southWest,
    LatLng northEast, {
    List<String>? layers,
  }) async {
    final camera = _frame();
    final sheet = _sheet();
    if (camera == null || sheet == null) return const [];
    final west = worldX(southWest.longitude);
    var east = worldX(northEast.longitude);
    final north = worldY(northEast.latitude);
    final south = worldY(southWest.latitude);
    if (south < north) return const [];
    final wraps = east < west;
    if (wraps) east += 1;
    final styleZoom = camera.zoom - 1 + sheet.zoomOffset;
    final ranks = layers == null ? null : _ranks(sheet, layers);
    if (ranks != null && ranks.isEmpty) return const [];
    final found = <String, (int, VmapFeature)>{};
    await Future.wait([
      for (final (i, s) in List.of(_sources()).indexed)
        if (ranks == null || _draws(sheet, ranks, i))
          () async {
            TileRange at(int z) =>
                TileRange(z, west, north, east, south, tileSpan: 1 / (1 << z));
            var range = at(tileZoomAt(camera.zoom, s.pool.maxZoom));
            while (range.z > 0 && range.count > _maxQueryTiles) {
              range = at(range.z - 1);
            }
            final TileRange(:z, :n, :x0, :x1, :y0, :y1) = range;
            final asked = <Future<void>>[];
            for (var y = y0; y <= y1; y++) {
              for (var x = x0; x <= x1; x++) {
                if (x < 0 || (x >= n && !wraps)) continue;
                final tile = TileId(z, x % n, y);
                asked.add(() async {
                  final hits = await s.pool.query(
                    tile,
                    ((west + east) / 2 * n - x) * tileExtent,
                    ((north + south) / 2 * n - y) * tileExtent,
                    0,
                    styleZoom,
                    box: (
                      (east - west) / 2 * n * tileExtent,
                      (south - north) / 2 * n * tileExtent,
                    ),
                  );
                  for (final hit in hits) {
                    final order = ranks == null
                        ? hit.order
                        : _topmost(hit, ranks);
                    if (order == null) continue;
                    final feature = _feature(s.def.name, tile, hit);
                    // A feature lying over a tile edge is in both tiles, and
                    // only an id tells its two halves from two features.
                    final key = feature.id == null
                        ? '${found.length}'
                        : '${feature.source}|${feature.sourceLayer}|${feature.id}';
                    final before = found[key];
                    if (before == null || before.$1 < order) {
                      found[key] = (order, feature);
                    }
                  }
                }());
              }
            }
            await Future.wait(asked);
          }(),
    ]);
    final sorted = found.values.toList()..sort((a, b) => b.$1 - a.$1);
    return [for (final f in sorted) f.$2];
  }

  static const int _maxQueryTiles = 16;

  TilePool? _clustered(String source) {
    for (final s in _sources()) {
      if (s.def case GeoJsonSource(:final name, cluster: _?)
          when name == source) {
        return s.pool;
      }
    }
    return null;
  }

  /// The zoom at which cluster [clusterId] of the clustered GeoJSON source
  /// named [source] comes apart, for zooming in on a tapped cluster. Null
  /// when there is no such cluster.
  Future<double?> clusterExpansionZoom(String source, int clusterId) async {
    final zoom = await _clustered(source)?.clusterZoom(clusterId);
    return zoom?.toDouble();
  }

  /// What cluster [clusterId] comes apart into at its expansion zoom.
  Future<List<VmapClusterMember>> clusterChildren(
    String source,
    int clusterId,
  ) async => _members(
    await _clustered(source)
        ?.clusterMembers(ClusterQuestion.children, clusterId),
  );

  /// The points of the data inside cluster [clusterId], [limit] of them
  /// starting at [offset].
  Future<List<VmapClusterMember>> clusterLeaves(
    String source,
    int clusterId, {
    int limit = 10,
    int offset = 0,
  }) async => _members(
    await _clustered(source)?.clusterMembers(
      ClusterQuestion.leaves,
      clusterId,
      limit: limit,
      offset: offset,
    ),
  );

  static List<VmapClusterMember> _members(List<ClusterMember>? found) => [
    for (final member in found ?? const <ClusterMember>[])
      VmapClusterMember(
        point: LatLng(latitudeAt(member.y), longitudeAt(member.x)),
        id: member.properties[r'$id'],
        properties: {
          for (final e in member.properties.entries)
            if (e.key != r'$id') e.key: e.value,
        },
      ),
  ];
}
