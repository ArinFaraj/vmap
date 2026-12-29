import 'dart:math' as math;
import 'dart:typed_data';

import '../tiles/tile_id.dart';

/// One tile of a raster DEM as heights in metres, with a border one pixel
/// wide on every side. The border starts as a copy of the edge, and takes
/// the neighbouring tile's heights once it arrives ([backfill]), as
/// MapLibre's `DEMData.backfillBorder` does, so heights sampled across a
/// tile's edge meet the next tile's without a seam.
class DemTile {
  DemTile._(this.dim, this._heights, this.min, this.max);

  /// Decodes [rgba], [dim] pixels on a side, in Terrarium (`terrarium`) or
  /// Mapbox Terrain-RGB encoding.
  factory DemTile.decode(Uint8List rgba, int dim, {required bool terrarium}) {
    final stride = dim + 2;
    final heights = Float32List(stride * stride);
    var lo = double.infinity, hi = -double.infinity;
    for (var y = 0; y < dim; y++) {
      for (var x = 0; x < dim; x++) {
        final o = (y * dim + x) * 4;
        final r = rgba[o], g = rgba[o + 1], b = rgba[o + 2];
        final metres = terrarium
            ? r * 256 + g + b / 256 - 32768
            : -10000 + (r * 65536 + g * 256 + b) * 0.1;
        heights[(y + 1) * stride + x + 1] = metres;
        lo = math.min(lo, metres);
        hi = math.max(hi, metres);
      }
    }
    final tile = DemTile._(dim, heights, lo, hi);
    for (var y = -1; y <= dim; y++) {
      final row = y.clamp(0, dim - 1);
      tile._set(-1, y, tile.at(0, row));
      tile._set(dim, y, tile.at(dim - 1, row));
    }
    for (var x = 0; x < dim; x++) {
      tile._set(x, -1, tile.at(x, 0));
      tile._set(x, dim, tile.at(x, dim - 1));
    }
    return tile;
  }

  /// Pixels on a side, not counting the border.
  final int dim;
  final Float32List _heights;

  /// The lowest and highest height in the tile, in metres.
  final double min, max;

  /// How many times a neighbour has filled the border.
  int version = 0;

  /// The heights, border included, row by row: [dim] + 2 on a side.
  Float32List get heights => _heights;

  /// While the tile takes the place of coarser heights, those, laid out as
  /// [heights], and how much of them still shows, from 1 to 0.
  Float32List? before;
  double share = 0;
  double _shownFor = 0;

  int _index(int x, int y) => (y + 1) * (dim + 2) + x + 1;

  void _set(int x, int y, double metres) => _heights[_index(x, y)] = metres;

  /// The height of pixel [x], [y], from -1 to [dim] inclusive.
  double at(int x, int y) => _heights[_index(x, y)];

  /// Copies into this tile's border the facing edge of [other], the tile
  /// [dx], [dy] steps away (each -1, 0 or 1, not both 0).
  void backfill(DemTile other, int dx, int dy) {
    if (other.dim != dim) return;
    version++;
    final xs = dx < 0 ? -1 : (dx > 0 ? dim : null);
    final ys = dy < 0 ? -1 : (dy > 0 ? dim : null);
    int theirs(int v, int d) => d < 0 ? v + dim : (d > 0 ? v - dim : v);
    for (var y = ys ?? 0; y <= (ys ?? dim - 1); y++) {
      for (var x = xs ?? 0; x <= (xs ?? dim - 1); x++) {
        _set(x, y, other.at(theirs(x, dx), theirs(y, dy)));
      }
    }
  }

  /// The height at [x], [y] in pixels from the tile's corner, pixel centres
  /// at half pixels, blended from the four nearest.
  double sample(double x, double y) {
    final fx = (x - 0.5).clamp(-1.0, dim.toDouble());
    final fy = (y - 0.5).clamp(-1.0, dim.toDouble());
    final x0 = fx.floor().clamp(-1, dim - 1),
        y0 = fy.floor().clamp(-1, dim - 1);
    final tx = fx - x0, ty = fy - y0;
    final height = _blend(_heights, _index(x0, y0), tx, ty);
    final before = this.before;
    if (before == null) return height;
    return height + (_blend(before, _index(x0, y0), tx, ty) - height) * share;
  }

  double _blend(Float32List from, int at, double tx, double ty) {
    final below = at + dim + 2;
    final top = from[at] * (1 - tx) + from[at + 1] * tx;
    final bottom = from[below] * (1 - tx) + from[below + 1] * tx;
    return top * (1 - ty) + bottom * ty;
  }

  /// The heights of the part of this tile, [dz] zooms above another of
  /// [across] pixels and [column], [row] tiles into it, laid out as that
  /// one's.
  Float32List _part(int dz, int column, int row, int across) {
    final out = Float32List((across + 2) * (across + 2));
    final cell = dim / (1 << dz) / across;
    var o = 0;
    for (var y = -1; y <= across; y++) {
      final fy = ((row * across + y + 0.5) * cell - 0.5).clamp(
        -1.0,
        dim.toDouble(),
      );
      final y0 = math.min(fy.floor(), dim - 1);
      for (var x = -1; x <= across; x++) {
        final fx = ((column * across + x + 0.5) * cell - 0.5).clamp(
          -1.0,
          dim.toDouble(),
        );
        final x0 = math.min(fx.floor(), dim - 1);
        out[o++] = _blend(_heights, _index(x0, y0), fx - x0, fy - y0);
      }
    }
    return out;
  }
}

/// The DEM tiles loaded so far, and the height of any point of the world
/// from the deepest of them that covers it.
class DemTiles {
  final Map<int, DemTile> _tiles = {};

  int get length => _tiles.length;

  /// Whether a tile, or one over it that would stand in, is on its way.
  bool Function(int z, int x, int y)? awaits;

  /// Whether heights for [wx], [wy] are on their way, to be asked where none
  /// is loaded.
  bool awaitsAt(double wx, double wy, int zoom) {
    final n = 1 << zoom;
    return awaits?.call(zoom, (wx * n).floor() % n, (wy * n).floor()) ?? false;
  }

  /// Goes up as tiles come and go, and heights with them.
  int version = 0;

  /// Whether tiles take the place of coarser heights a little at a time, as
  /// the ground they raise is on the screen.
  bool get eases => _eases;
  bool _eases = false;
  set eases(bool value) {
    _eases = value;
    if (value) return;
    for (final tile in _blending) {
      _finish(tile);
    }
    _blending.clear();
    for (final MapEntry(:key, value: tile) in [
      ..._arriving.entries,
      ..._coming.entries,
    ]) {
      _finish(tile);
      _put(tileIdOf(key), tile);
    }
    _arriving.clear();
    _coming.clear();
  }

  /// Tiles whose heights blend in, and those that wait to.
  final List<DemTile> _blending = [];
  final Map<int, DemTile> _coming = {};

  /// The tiles that start to blend in with the next frame, for the renderer
  /// to have ready by then.
  Iterable<DemTile> get arriving => _arriving.values;
  final Map<int, DemTile> _arriving = {};

  /// How long a tile takes to blend in, in seconds, and how many may start
  /// in a frame.
  static const _blendsFor = 0.4, _startsAtOnce = 2;

  /// Blends tiles in for [dt] seconds more, over the ground at [level] metres
  /// where nothing was known. Returns whether any still moves.
  bool advance(double dt, double level) {
    if (_blending.isEmpty && _arriving.isEmpty && _coming.isEmpty) {
      return false;
    }
    version++;
    _blending.removeWhere((tile) {
      final t = (tile._shownFor += dt) / _blendsFor;
      if (t < 1) {
        tile.share = 1 - t * t * (3 - 2 * t);
        return false;
      }
      _finish(tile);
      return true;
    });
    for (final MapEntry(:key, value: tile) in _arriving.entries) {
      _blending.add(tile);
      _put(tileIdOf(key), tile);
    }
    _arriving.clear();
    for (final key in _coming.keys.toList()) {
      if (_arriving.length == _startsAtOnce) break;
      final id = tileIdOf(key), tile = _coming[key]!;
      final n = 1 << id.z;
      final over = locate((id.x + 0.5) / n, (id.y + 0.5) / n, id.z);
      if (over?.$1.before != null) continue;
      _coming.remove(key);
      if (over == null) {
        tile.before = Float32List(tile.heights.length)
          ..fillRange(0, tile.heights.length, level);
      } else {
        final (above, z, x, y) = over;
        final dz = id.z - z;
        tile.before = above._part(
          dz,
          id.x - (x << dz),
          id.y - (y << dz),
          tile.dim,
        );
      }
      tile
        ..share = 1
        .._shownFor = 0;
      _arriving[key] = tile;
    }
    return true;
  }

  static void _finish(DemTile tile) => tile
    ..before = null
    ..share = 0
    ..version += 1;

  /// Keeps [tile] as [id], at once or, while the ground [eases], blended in
  /// over the frames to come.
  void add(TileId id, DemTile tile) {
    if (_eases) {
      _coming[tileKey(id.z, id.x, id.y)] = tile;
    } else {
      _put(id, tile);
    }
  }

  /// Fills [tile]'s border and its neighbours' from each other.
  void _put(TileId id, DemTile tile) {
    _tiles[tileKey(id.z, id.x, id.y)] = tile;
    _last = null;
    version++;
    final n = 1 << id.z;
    for (var dy = -1; dy <= 1; dy++) {
      for (var dx = -1; dx <= 1; dx++) {
        if (dx == 0 && dy == 0) continue;
        final y = id.y + dy;
        if (y < 0 || y >= n) continue;
        final other = _tiles[tileKey(id.z, (id.x + dx) % n, y)];
        if (other == null) continue;
        tile.backfill(other, dx, dy);
        other.backfill(tile, -dx, -dy);
      }
    }
  }

  void remove(TileId id) {
    final key = tileKey(id.z, id.x, id.y);
    _coming.remove(key);
    _arriving.remove(key);
    _blending.remove(_tiles.remove(key));
    _last = null;
    version++;
  }

  bool has(TileId id) {
    final key = tileKey(id.z, id.x, id.y);
    return _tiles.containsKey(key) ||
        _coming.containsKey(key) ||
        _arriving.containsKey(key);
  }

  // The tile the last lookup found, and which: consecutive lookups are
  // nearly always in it, and labels look up thousands a frame.
  DemTile? _last;
  int _lastZ = 0, _lastX = 0, _lastY = 0, _lastMax = -1;

  /// The deepest loaded tile at or above [maxZoom] covering [wx], [wy],
  /// left in [_last] with its place, or null.
  DemTile? _find(double wx, double wy, int maxZoom) {
    final last = _last;
    var lowest = 0;
    if (last != null && maxZoom == _lastMax) {
      final n = 1 << _lastZ;
      final tx = wx * n, ty = wy * n;
      if (tx.floor() % n == _lastX && ty.floor() == _lastY) {
        // A tile above [maxZoom] stood in for a deeper one missing where
        // the last point was; one may be loaded here.
        if (_lastZ == maxZoom) return last;
        lowest = _lastZ;
      }
    }
    for (var z = maxZoom; z >= lowest; z--) {
      final n = 1 << z;
      final x = (wx * n).floor(), y = (wy * n).floor();
      if (y < 0 || y >= n) continue;
      final tile = _tiles[tileKey(z, x % n, y)];
      if (tile == null) continue;
      _last = tile;
      _lastZ = z;
      _lastX = x % n;
      _lastY = y;
      _lastMax = maxZoom;
      return tile;
    }
    return null;
  }

  /// The height in metres at [wx], [wy] in fractions of the world, from the
  /// deepest loaded tile at or above [maxZoom]; 0 where none is loaded.
  double heightAt(double wx, double wy, int maxZoom) {
    final tile = _find(wx, wy, maxZoom);
    if (tile == null) return 0;
    final n = 1 << _lastZ;
    return tile.sample(
      (wx * n - (wx * n).floor()) * tile.dim,
      (wy * n - (wy * n).floor()) * tile.dim,
    );
  }

  /// The deepest loaded tile at or above [maxZoom] covering [wx], [wy],
  /// with its zoom, column and row; null where none is loaded.
  (DemTile, int, int, int)? locate(double wx, double wy, int maxZoom) {
    final tile = _find(wx, wy, maxZoom);
    return tile == null ? null : (tile, _lastZ, _lastX, _lastY);
  }
}
