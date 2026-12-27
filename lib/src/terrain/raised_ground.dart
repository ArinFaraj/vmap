import 'dart:math' as math;

import '../camera/view.dart';
import '../raster/raster.dart';
import '../raster/raster_dem.dart';
import '../options.dart';
import '../style/raster_style.dart';
import '../tiles/tile_id.dart';
import 'terrain.dart';

/// The ground the style's root `terrain` raises: its tiles of heights, and
/// the height the map's middle stands at, eased as heights arrive.
class RaisedGround {
  RaisedGround(this._network, {required this.onLoaded, required this.onError});

  final VmapNetworkOptions _network;
  final void Function() onLoaded;
  final void Function(Object error) onError;

  /// The heights, while the style raises the ground.
  TerrainTiles? tiles;

  /// The height in metres the map's middle stands at, as MapLibre's center
  /// elevation with centerClampedToGround off; null keeps it on the ground
  /// under it.
  double? centerElevation;

  double _centre = 0, _rise = 1;

  /// How high the highest ground in view stands, in metres.
  double highest = 0;

  /// The heights the last [raise] asked for, whose highest lets the globe
  /// find the hills that stand into view over its edge.
  List<TileId> _under = const [];

  /// Whether the map's middle keeps the height it has while the ground under
  /// it rises and falls, so a drag moves the map alone. Heights still on
  /// their way are waited for first.
  bool held = false;
  bool _stands = false;

  /// Has the map's middle stand [by] metres higher from now on.
  void lift(double by) {
    _centre += by;
    terrain = terrain?.from(_centre);
  }

  /// Raises the ground by [layer]'s heights, or lays it flat for null.
  void use(TerrainLayer? layer) {
    if (layer?.signature == tiles?.layer.signature) {
      if (layer != null) tiles!.restyle(layer);
      return;
    }
    tiles?.close();
    tiles = layer == null
        ? null
        : RasterDrawing.of(
            layer,
            config: _network,
            onLoaded: onLoaded,
            onError: onError,
          ) as TerrainTiles;
  }

  /// The heights the last [raise] stood the map on, or null on flat ground.
  Terrain? terrain;

  /// Asks for the heights under [view] and keeps them in [terrain]. Returns
  /// the view over that ground, and whether the ground is still easing to
  /// its height, which without [ease] it takes at once. The ground has [rise]
  /// of its height, and is flat at 0.
  ({MapView view, bool easing}) raise(
    MapView view, {
    double rise = 1,
    bool ease = true,
  }) {
    final terrain = tiles;
    if (_rise > 0) _centre *= rise / _rise;
    _rise = rise;
    if (terrain == null || rise == 0) {
      _stands = false;
      _under = const [];
      terrain?.want(const []);
      this.terrain = null;
      return (view: view, easing: false);
    }
    final exaggeration = terrain.layer.exaggeration * rise;
    final shallower = terrain.shallower;
    final zoom = math.max(
      0,
      math.min(view.zoom.floor() - shallower, terrain.maxZoom),
    );
    final perMetre = perMetreAt(view);
    final globe = view.globe;
    final (:x, :y) = view.screenCenter;
    final eye = globe == null ? view.eye : view.alongSight(x, y, 0);
    final belowEye =
        terrain.heights.heightAt(
          eye.x / view.worldSize,
          eye.y / view.worldSize,
          zoom,
        ) *
        exaggeration;
    // The ground under the map's middle, raised further when a hill would
    // otherwise reach the camera's near plane: everything sinks instead, as
    // MapLibre lifts its camera over terrain.
    final near = view.height / 50;
    final holds = held && _stands;
    final under = math.max(
      holds
          ? _centre
          : terrain.heights.heightAt(view.centerX, view.centerY, zoom) *
                exaggeration,
      belowEye + (near - eye.height) / perMetre,
    );
    // Eased, so an arriving tile of heights does not make the map jump.
    final fixed = centerElevation;
    final centre = fixed != null
        ? _centre = fixed * rise
        : _centre += (under - _centre) * (ease ? 0.15 : 1);
    final easing = fixed == null && (under - centre).abs() > 0.5;
    final centreTile = terrain.heights.locate(view.centerX, view.centerY, zoom);
    if (!holds) _stands = centreTile != null && !easing;
    var top = centreTile?.$1.max ?? 0;
    if (globe != null) {
      for (final id in _under) {
        final n = 1 << id.z;
        final here = terrain.heights.locate(
          (id.x + 0.5) / n,
          (id.y + 0.5) / n,
          id.z,
        );
        if (here != null) top = math.max(top, here.$1.max);
      }
    } else {
      for (final p in [(x: eye.x, y: eye.y), ...view.ground().skip(2)]) {
        final near = terrain.heights.locate(
          p.x / view.worldSize,
          p.y / view.worldSize,
          zoom,
        );
        if (near != null) top = math.max(top, near.$1.max);
      }
    }
    final raised = view.withGround(
      centre,
      (centreTile?.$1.min ?? 0) * exaggeration,
      highest = top * exaggeration,
    );
    terrain.want(
      _under = {
        for (final t in raised.cover(
          maxZoom: terrain.maxZoom + shallower,
          variableZoom: true,
          beyond: view.height,
        ))
          if (t.z >= shallower)
            TileId(
              t.z - shallower,
              (t.x % (1 << t.z)) >> shallower,
              t.y >> shallower,
            ),
      }.toList(),
    );
    this.terrain = Terrain(
      terrain.heights,
      exaggeration,
      terrain.maxZoom,
      centre,
      shallower: shallower,
    );
    return (view: raised, easing: easing);
  }

  void close() => tiles?.close();
}
