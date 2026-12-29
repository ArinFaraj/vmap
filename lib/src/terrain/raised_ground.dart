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

  double _centre = 0;

  /// How much taller than they are the heights were last drawn.
  double _scale = 0;

  /// How far the ground has grown out of the flat map, from 0 to 1: it stays
  /// flat until there are heights for all of it, and whether it had to wait
  /// for them. It starts to grow a frame after they are here, which the
  /// renderer has them ready by.
  double _grown = 0;
  bool _waited = false, _covered = false;

  /// How long the ground takes to grow, and about how long the map's middle
  /// takes to follow the ground it moves over, in seconds.
  static const _growing = 0.5, _following = 0.1;

  /// How many times faster finer heights blend in while the map has not been
  /// whole yet, for its first picture to be there sooner, and the longest
  /// step in seconds that makes: a slow device would see a jump.
  static const _opening = 2.5, _step = 1 / 24;

  /// Where the map's middle was, and how high the ground was there; null
  /// where that was not known.
  (double, double, double)? _stood;

  /// The heights the last [raise] asked for, whose highest lets the globe
  /// find the hills that stand into view over its edge.
  List<TileId>? _wanted;

  /// How high the highest ground in view stands, in metres.
  double highest = 0;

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
  /// the view over that ground, and whether the ground still moves, [dt]
  /// seconds after the last frame; without [ease] it is at once where it
  /// ends. The ground has [rise] of its height, and is flat at 0. The map is
  /// [opening] until its first whole picture.
  ///
  /// The map's middle keeps its place on the screen while heights arrive and
  /// while the ground grows: only what is known of the ground changes then,
  /// not where the map is looked at from.
  ({MapView view, bool easing}) raise(
    MapView view, {
    double rise = 1,
    bool ease = true,
    bool opening = false,
    double dt = 1 / 60,
  }) {
    final terrain = tiles;
    if (terrain == null || rise == 0) {
      _stands = _waited = _covered = false;
      _centre = _scale = _grown = 0;
      _stood = null;
      _wanted = null;
      terrain
        ?..heights.eases = false
        ..want(const []);
      this.terrain = null;
      return (view: view, easing: false);
    }
    final heights = terrain.heights;
    final growing = _grow(view, terrain, ease ? dt : double.infinity);
    heights.eases = ease && _grown > 0;
    final blending = heights.advance(
      opening ? math.max(dt, math.min(dt * _opening, _step)) : dt,
      _scale > 0 ? _centre / _scale : 0,
    );
    final exaggeration =
        terrain.layer.exaggeration * rise * _grown * _grown * (3 - 2 * _grown);
    final shallower = terrain.shallower;
    final zoom = math.max(
      0,
      math.min(view.zoom.floor() - shallower, terrain.maxZoom),
    );
    final centreTile = heights.locate(view.centerX, view.centerY, zoom);
    // Ground whose heights are on their way is drawn level with the middle.
    final known =
        centreTile != null ||
        !heights.awaitsAt(view.centerX, view.centerY, zoom);
    final ground = known
        ? heights.heightAt(view.centerX, view.centerY, zoom)
        : 0.0;
    final stood = _stood;
    if (_scale > 0) _centre *= exaggeration / _scale;
    if (stood != null) {
      final (x, y, height) = stood;
      if (heights.locate(x, y, zoom) != null) {
        _centre += (heights.heightAt(x, y, zoom) - height) * exaggeration;
      }
    }
    final perMetre = perMetreAt(view);
    final globe = view.globe;
    final (x: middleX, y: middleY) = view.screenCenter;
    final eye = globe == null ? view.eye : view.alongSight(middleX, middleY, 0);
    final eyeX = eye.x / view.worldSize, eyeY = eye.y / view.worldSize;
    // The ground under the map's middle, raised further when a hill would
    // otherwise reach the camera's near plane: everything sinks instead, as
    // MapLibre lifts its camera over terrain.
    final near = view.height / 50;
    final holds = held && _stands;
    var under = holds || !known ? _centre : ground * exaggeration;
    if (heights.locate(eyeX, eyeY, zoom) != null) {
      under = math.max(
        under,
        heights.heightAt(eyeX, eyeY, zoom) * exaggeration +
            (near - eye.height) / perMetre,
      );
    }
    final atOnce = !ease || _scale == 0 || (stood == null && known);
    final fixed = centerElevation;
    final centre = fixed != null
        ? _centre = fixed * rise
        : _centre +=
              (under - _centre) * (atOnce ? 1 : 1 - math.exp(-dt / _following));
    _scale = exaggeration;
    _stood = known ? (view.centerX, view.centerY, ground) : null;
    final easing =
        growing || blending || fixed == null && (under - centre).abs() > 0.5;
    if (!holds) _stands = centreTile != null && !easing;
    var top = centreTile?.$1.max ?? 0;
    if (globe != null) {
      for (final id in _wanted!) {
        final n = 1 << id.z;
        final here = heights.locate((id.x + 0.5) / n, (id.y + 0.5) / n, id.z);
        if (here != null) top = math.max(top, here.$1.max);
      }
    } else {
      for (final p in [(x: eye.x, y: eye.y), ...view.ground().skip(2)]) {
        final near = heights.locate(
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
    terrain.want(_wanted = _under(raised, terrain));
    this.terrain = Terrain(
      heights,
      exaggeration,
      terrain.maxZoom,
      centre,
      shallower: shallower,
    );
    return (view: raised, easing: easing);
  }

  /// Lets the ground grow for [dt] seconds once there are heights for all of
  /// it, and lays it flat where there are none yet. Returns whether it has
  /// further to grow.
  bool _grow(MapView view, TerrainTiles terrain, double dt) {
    var known = 0, awaited = 0;
    var wanted = _wanted;
    if (wanted == null) terrain.want(_wanted = wanted = _under(view, terrain));
    for (final id in wanted) {
      final n = 1 << id.z;
      final x = (id.x + 0.5) / n, y = (id.y + 0.5) / n;
      if (terrain.heights.locate(x, y, id.z) != null) {
        known++;
      } else if (terrain.heights.awaitsAt(x, y, id.z)) {
        awaited++;
      }
    }
    if (awaited > 0 && (known == 0 || _grown == 0)) {
      if (_grown > 0) _stood = null;
      _grown = 0;
      _waited = true;
      _covered = false;
      return false;
    }
    if (_grown == 1) return false;
    if (_waited && !_covered && dt.isFinite) return _covered = true;
    _grown = _waited ? math.min(1, _grown + dt / _growing) : 1;
    return _grown < 1;
  }

  static List<TileId> _under(MapView view, TerrainTiles terrain) {
    final shallower = terrain.shallower;
    return {
      for (final t in view.cover(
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
    }.toList();
  }

  void close() => tiles?.close();
}
