import 'dart:math' as math;
import 'dart:ui' as ui;

import '../camera/camera.dart';
import '../net/net.dart';
import '../trace.dart';
import 'extrusion.dart';
import 'far_buildings.dart';
import 'gpu_stream.dart';
import 'recent_peak.dart';
import '../labels/label_state.dart';
import '../render/map_renderer.dart';
import '../style/style_model.dart';
import 'built_tile.dart';
import 'tile_asks.dart';
import 'tile_layout.dart';
import 'worker.dart';
import 'last_view.dart';
import 'tile_id.dart';
import '../camera/view.dart';

class LoadedTile {
  LoadedTile(this.id, BuiltTile built, this.sheet)
    : _built = built,
      _extrusions = built.extrusions,
      _lacksBuildings = built.lacksBuildings,
      _labelsFollow = built.labelsFollow,
      gpu = built.gpu;

  /// The buildings to stand up on a tilted map.
  List<BuiltExtrusion> get extrusions => _extrusions;
  List<BuiltExtrusion> _extrusions;

  /// Whether the tile was built without its buildings, or let them go.
  bool get lacksBuildings => _lacksBuildings;
  bool _lacksBuildings;

  /// Whether it came without its labels, which are on their way.
  bool get labelsFollow => _labelsFollow;
  bool _labelsFollow;

  /// Buildings that came after the tile, until its renderer has them.
  List<BuiltExtrusion>? _coming;
  bool get raising => _coming != null;

  /// Whether its buildings are still to be had or made ready.
  bool get wantsBuildings => _lacksBuildings || _coming != null;

  /// Set when buildings came after the tile, to rise from the ground.
  bool risesNow = false;

  /// Has the tile, back from the cache where others show, fade in as one that
  /// never showed, and its buildings rise.
  void comeBack() {
    joinAnew();
    stoodSinceMs = null;
  }

  /// Has the tile show as one that never did, its buildings with it.
  void joinAnew() {
    joined = null;
    risesNow = false;
  }

  /// Takes the [buildings] it was built without.
  void raise(List<BuiltExtrusion> buildings) {
    if (!_lacksBuildings) return;
    _lacksBuildings = false;
    if (buildings.isNotEmpty) _coming = buildings;
  }

  /// Lets its buildings go, on a map that shows none.
  void lower() {
    if (_extrusions.isEmpty && _coming == null) return;
    if (!_ready || (_rendererData?.dropBuildings() ?? true) == false) return;
    _extrusions = const [];
    _coming = null;
    _lacksBuildings = true;
    _stands = null;
    stoodSinceMs = null;
    risesNow = false;
  }

  /// Whether any of [extrusions] has height.
  bool get stands => _stands ??= () {
    for (final e in extrusions) {
      for (var i = 0; i < e.info.length; i += BuiltExtrusion.stride) {
        if (e.info[i] > 0) return true;
      }
    }
    return false;
  }();
  bool? _stands;

  /// The fill, line and circle layers, in a tile built for the GPU renderer.
  final GpuStream? gpu;

  final TileId id;
  final StyleSheet sheet;
  BuiltTile? _built;

  /// The worker's meshes, which the canvas makes the tile drawable from;
  /// null once it is ready.
  List<BuiltMesh>? get builtMeshes => _built?.meshes;
  final List<LabelCandidate> labels = [];
  final Map<int, List<LabelCandidate>> _copies = {};

  /// [labels] in the copy of the world [wrap] worlds east, where the tile
  /// is also drawn: MapLibre places the labels of each copy on its own.
  List<LabelCandidate> labelsIn(int wrap) {
    if (wrap == 0) return labels;
    final copy = _copies[wrap];
    if (copy != null && copy.length == labels.length) return copy;
    return _copies[wrap] = [
      for (final l in labels)
        if (l case TileLabel(
          :final tile,
          :final tileX,
          :final tileY,
          :final tileSpan,
        ))
          TileLabel('w$wrap|${l.key}', tile, tileX + wrap, tileY, tileSpan),
    ];
  }

  int usedFrame = 0;

  /// The picture the tile joined as it first showed, counted as the fade
  /// between pictures counts them: 0 for one that showed with no fade,
  /// null until it shows.
  int? joined;

  /// Whether the tile is in a picture drawn from the tiles that joined one
  /// up to [newest], or from every tile when that is null.
  bool inPicture(int? newest) {
    final joined = this.joined;
    return newest == null || (joined != null && joined <= newest);
  }

  /// Whether this is a tile of the [keptZoom] coarsest levels, at most 21
  /// of them, which no cache drops: they stand in anywhere on the world,
  /// so a flight over ground not yet loaded never shows it bare.
  bool get standsIn => id.z <= keptZoom;

  /// How long the tile's buildings take to rise from the ground once they
  /// first stand.
  static const riseMs = 350;

  /// When the tile's buildings first stood in a frame, on the frames'
  /// clock, or null until they do. One made ready ahead of the camera has
  /// waited since, and its buildings rise when they show, not before.
  int? stoodSinceMs;

  /// Has the tile's buildings stand whole at [nowMs], unless they already
  /// do.
  void standWhole(int nowMs) {
    risesNow = false;
    final stood = nowMs - riseMs, since = stoodSinceMs;
    if (since == null || since > stood) stoodSinceMs = stood;
  }

  /// Has the tile's buildings stand at [nowMs] as far as the most risen of
  /// those of [under], whose place they take, or whole where there are none.
  void standAs(Iterable<LoadedTile> under, int nowMs) {
    var stood = nowMs;
    var any = false;
    for (final t in under) {
      any = true;
      final since = t.risesNow ? nowMs : t.stoodSinceMs;
      stood = math.min(stood, since ?? nowMs - riseMs);
    }
    if (!any) return standWhole(nowMs);
    risesNow = false;
    stoodSinceMs = math.min(stoodSinceMs ?? stood, stood);
  }

  /// How far the tile's buildings are still sunk at [nowMs]: 1 when they
  /// first stand, easing to 0 over [riseMs], and 0 before they first do.
  double sunkAt(int nowMs) {
    final since = stoodSinceMs;
    if (since == null) return 0;
    final left = 1 - ((nowMs - since) / riseMs).clamp(0.0, 1.0);
    return left * left * (3 - 2 * left);
  }

  /// What a renderer keeps for this tile, let go with it.
  RendererTileData? get rendererData => _rendererData;
  RendererTileData? _rendererData;

  /// Keeps [data] for the renderer that made it, until [releaseRenderer].
  void keepForRenderer(RendererTileData data) {
    assert(_rendererData == null);
    _rendererData = data;
  }

  /// Lets go of what the renderer kept, so the next [prepare] makes the
  /// tile ready for its renderer again.
  void releaseRenderer() {
    _rendererData?.dispose();
    _rendererData = null;
    _ready = false;
  }

  bool get prepared => _ready;
  bool _ready = false;

  /// Made ready once, then let go by its renderer, which makes it ready
  /// again if the tile still has what it is drawn from.
  bool get waitsForRenderer => !_ready && _built == null;

  int _labelAt = 0;

  /// Gets the tile ready to draw, so the first frame that draws it has
  /// nothing left to compute: its labels, and what [renderer] draws it
  /// from, at [scale] tile units to a pixel.
  /// Works in steps and returns once [clock] passes [deadline]; call again
  /// to continue.
  void prepare(
    double scale,
    Stopwatch clock,
    int deadline, {
    required MapRenderer renderer,
  }) {
    if (_ready) {
      final coming = _coming;
      if (coming == null ||
          !renderer.makeBuildingsReady(this, coming, clock, deadline)) {
        return;
      }
      _extrusions = coming;
      _coming = null;
      _stands = null;
      risesNow = true;
      return;
    }
    final built = _built;
    if (built != null && !_labels(built, clock, deadline)) return;
    if (!renderer.makeReady(this, scale, clock, deadline)) return;
    _built = null;
    _ready = true;
    traceInstant('vmap.tile.ready', () => {'id': '${id.z}/${id.x}/${id.y}'});
  }

  /// Puts [built] in place of the tile's labels, which come late when the
  /// glyph ranges they are measured with did.
  void replaceLabels(List<BuiltLabel> built) {
    _labelsFollow = false;
    final span = 1 / (1 << id.z);
    labels
      ..clear()
      ..addAll([
        for (final l in built)
          TileLabel(l.key, l, id.x * span, id.y * span, span),
      ]);
    _copies.clear();
  }

  bool _labels(BuiltTile built, Stopwatch clock, int deadline) {
    final span = 1 / (1 << id.z);
    final tx = id.x * span;
    final ty = id.y * span;
    while (_labelAt < built.labels.length) {
      final l = built.labels[_labelAt++];
      labels.add(TileLabel(l.key, l, tx, ty, span));
      if (_labelAt & 127 == 0 && clock.elapsedMicroseconds > deadline) {
        return false;
      }
    }
    return true;
  }

  void dispose() => releaseRenderer();
}

/// The tiles one picture of a source is drawn from.
class TilePicture {
  final List<TileDraw> ideal = [];
  final List<TileDraw> fallback = [];

  /// Tiles drawn for their buildings alone, where the ground under them
  /// is drawn by coarser tiles that carry none.
  final List<TileDraw> far = [];

  /// Tiles wanted that nothing loaded could stand in for.
  int uncovered = 0;

  /// Whether a tile in view was ready but left out, as it has joined no
  /// picture yet: it waits for the fade that runs to end.
  bool held = false;

  void clear() {
    ideal.clear();
    fallback.clear();
    far.clear();
    uncovered = 0;
    held = false;
  }
}

class TileDraw {
  TileDraw(this.tile, this.left, this.top, this.size);

  final LoadedTile tile;
  final double left;
  final double top;
  final double size;
  List<ui.Rect>? clips;

  /// How far into the ground the tile's buildings are still sunk, from 1
  /// to 0 once they stand.
  double sunk = 0;

  /// For a tile standing in for tiles still on their way, the style zooms
  /// its layout was built for, from the first to before the second: its
  /// layers show as at the nearest of them, so it keeps what it showed
  /// until they take its place. Null for a tile drawn as the view's own,
  /// and for one standing in for a tile that could not be had, which
  /// show the layers of the view's zoom, as MapLibre's.
  (double, double)? builtFor;

  /// The zoom this tile's layers are shown or hidden by in a frame at
  /// [styleZoom].
  double gate(double styleZoom) {
    final built = builtFor;
    if (built == null) return styleZoom;
    final (from, to) = built;
    if (styleZoom < from) return from;
    return styleZoom < to ? styleZoom : to - 1e-9;
  }

  /// Whether this and [other] cover some of the same ground.
  bool overlaps(TileDraw other) =>
      left < other.left + other.size - 0.5 &&
      other.left < left + size - 0.5 &&
      top < other.top + other.size - 0.5 &&
      other.top < top + size - 0.5;
}

/// The sources of [defs] in order: each one of [sources] with the same
/// signature kept when [keep], the rest made by [make] from its index, each
/// new one showing the tiles of the source of its name it replaces until
/// its own are ready. For a style that differs in the text of its labels
/// alone, [renamed] has the sources of the labels that change: only they are
/// made anew, showing the tiles in view until then. The sources not kept are
/// disposed.
List<TileSource> reconcileSources(
  List<TileSource> sources,
  List<VectorSource> defs, {
  required bool keep,
  required TileSource Function(int index) make,
  Set<int>? renamed,
}) {
  final byName = <String, TileSource>{
    if (keep || renamed != null)
      for (final s in sources) s.def.name: s,
  };
  final kept = <String, TileSource>{
    if (keep || renamed != null)
      for (final (i, s) in sources.indexed)
        if (renamed == null || !renamed.contains(i)) s.def.signature: s,
  };
  final next = <TileSource>[];
  for (var i = 0; i < defs.length; i++) {
    final def = defs[i];
    final reused = kept.remove(def.signature);
    if (reused != null) {
      next.add(reused);
      continue;
    }
    final made = make(i);
    if (byName[def.name] case final before?) {
      made._takeOver(before, inViewOnly: renamed != null);
    }
    next.add(made);
  }
  for (final s in sources) {
    if (!next.contains(s)) s.dispose();
  }
  return next;
}

/// When each tile that failed may be asked for again.
class TileRetries {
  final Map<TileId, ({int atMs, int times})> _failed = {};

  /// Notes that tile [id] could not be had at [nowMs]. Data it could not
  /// read will not read better soon, so it waits the longest at once.
  void fail(TileId id, int nowMs, {required bool corrupt}) {
    final times = corrupt ? restLongestAfter : (_failed[id]?.times ?? 0) + 1;
    _failed[id] = (atMs: nowMs, times: times);
  }

  /// Forgets that tile [id] failed, now that it loaded.
  void loaded(TileId id) => _failed.remove(id);

  /// Whether tile [id] failed too lately to ask for it again, by
  /// [restAfter].
  bool resting(TileId id, int nowMs) {
    final f = _failed[id];
    if (f == null) return false;
    return nowMs - f.atMs < restAfter(f.times).inMilliseconds;
  }
}

/// The tiles of one of the style's sources.
class TileSource {
  TileSource(this.def, this.pool);

  /// Shows [before]'s tiles until this source's own are ready.
  void _takeOver(TileSource before, {required bool inViewOnly}) {
    final seen = {for (final d in before.shown.ideal) d.tile.id};
    for (final held in [before.previous, before.tiles]) {
      held.removeWhere((id, tile) {
        if (inViewOnly && !seen.contains(id)) return false;
        if (!tile.prepared && previous.containsKey(id)) return false;
        previous.remove(id)?.dispose();
        previous[id] = tile;
        return true;
      });
    }
  }

  /// Keeps every tile shown, as one that changed, until it is built again.
  void rebuildAll() {
    for (final MapEntry(:key, :value) in tiles.entries) {
      previous.remove(key)?.dispose();
      previous[key] = value;
    }
    tiles.clear();
  }

  final VectorSource def;
  final TilePool pool;
  final Map<TileId, LoadedTile> tiles = {};

  /// Tiles of the data this source had before it changed, shown until the
  /// tiles of the new data are ready.
  final Map<TileId, LoadedTile> previous = {};
  final TileRetries retries = TileRetries();

  /// What the view shows this frame.
  final TilePicture shown = TilePicture();

  /// What the view showed before the tiles now fading in joined it, laid
  /// out by [layBefore].
  final TilePicture before = TilePicture();

  /// The tiles the view took this frame, and the frame before.
  List<CoverTile> picked = const [], lastPicked = const [];

  /// How far the buildings past the ground tiles stand this frame, or null
  /// where none do.
  BuildingReach? farReach;

  /// Tiles this frame wanted that are not here, the most needed first.
  final List<(TileId, double)> missing = [];

  /// The tiles not here that only stand buildings past the ground's own.
  List<TileId> farMissing = const [];

  /// The tiles asked for this frame: those the view needs now or within
  /// the time a tile takes to come, and those for later.
  final Set<TileId> wantedNow = {}, wantedLater = {};
  bool _hadWanted = false;

  /// The tiles asked for this frame before those, to stand in for them over
  /// ground that is bare until they come.
  final Set<TileId> wantedFirst = {};

  /// The tiles asked for this frame to stand in for ones that failed.
  final Set<TileId> standIns = {};

  /// A tile that failed is being held back before it is asked for again.
  bool retrying = false;
  int maxDataZoom = 14;

  void dispose() {
    pool.close();
    for (final t in tiles.values) {
      t.dispose();
    }
    tiles.clear();
    dropPrevious();
  }

  void dropPrevious() {
    for (final t in previous.values) {
      t.dispose();
    }
    previous.clear();
  }

  /// Keeps [tile], just built, in place of the tile of its id. One built
  /// again from changed data or for a changed style shows at once:
  /// fading, it would trail behind data that changes with every frame.
  void put(LoadedTile tile) {
    _lowered = false;
    final replaced = tiles[tile.id];
    replaced?.dispose();
    if (previous.containsKey(tile.id) || replaced?.joined != null) {
      tile.joined = 0;
    }
    tiles[tile.id] = tile;
  }

  /// Gives tile [id], here without its buildings, those it lacks.
  void raise(TileId id, List<BuiltExtrusion> buildings) {
    retries.loaded(id);
    tiles[id]?.raise(buildings);
  }

  /// Whether the map shows this source's buildings: while it does not,
  /// tiles are built without them, and those already here let theirs go
  /// once [_lowerAfterMs] have passed.
  bool raises = true;
  static const _lowerAfterMs = 3000;
  int? _flatSinceMs;
  bool _lowered = false;

  /// Set when the buildings no longer shown are still to be let go.
  bool lowering = false;

  void _lower(int nowMs) {
    lowering = false;
    if (raises) {
      _flatSinceMs = null;
      _lowered = false;
      return;
    }
    if (_lowered) return;
    final since = _flatSinceMs ??= nowMs;
    if (nowMs - since < _lowerAfterMs) {
      lowering = tiles.values.any((t) => t.extrusions.isNotEmpty || t.raising);
      return;
    }
    _lowered = true;
    for (final tile in tiles.values.followedBy(previous.values)) {
      if (tile.extrusions.isEmpty && !tile.raising) continue;
      tile.lower();
      if (!tile.lacksBuildings) _lowered = false;
    }
  }

  /// Asks for the buildings of the shown tiles that lack them and gets
  /// those that came ready to draw. Returns whether any is on its way.
  bool _raise(int nowMs, void Function(LoadedTile tile, double scale) prepare) {
    if (!raises) return false;
    for (final d in shown.ideal.followedBy(shown.fallback)) {
      if (d.tile.wantsBuildings) lacking.add(d.tile);
    }
    if (lacking.isEmpty) return false;
    final asked = <TileId>[];
    var waiting = false;
    for (final tile in lacking) {
      if (tile.raising) {
        prepare(tile, 1);
        waiting = true;
        if (!tile.raising && !_shows(tile)) tile.joinAnew();
      } else if (retries.resting(tile.id, nowMs)) {
        retrying = true;
      } else {
        asked.add(tile.id);
      }
    }
    if (asked.isEmpty) return waiting;
    pool.wantBuildings(asked);
    return true;
  }

  bool _shows(LoadedTile tile) => shown.ideal
      .followedBy(shown.fallback)
      .any((d) => identical(d.tile, tile));

  /// The shown tiles whose labels are still on their way.
  int get unlabelled {
    var count = 0;
    for (final d in shown.ideal) {
      if (d.tile.labelsFollow) count++;
    }
    return count;
  }

  /// The tiles this frame draws buildings of, or is about to, that have yet
  /// to get them.
  final Set<LoadedTile> lacking = {};

  /// The tiles the last frame showed, while buildings stand.
  final List<LoadedTile> _lastShown = [];

  /// Whether [tile] is left out until its buildings are here, as the last
  /// frame showed others standing where it is: with it they would vanish
  /// and rise again.
  bool awaitsBuildings(LoadedTile tile, int nowMs) =>
      raises &&
      tile.wantsBuildings &&
      !retries.resting(tile.id, nowMs) &&
      !_lastShown.contains(tile) &&
      lastStanding(tile.id).isNotEmpty;

  /// The tiles the last frame showed with buildings over some of [id]'s
  /// ground.
  Iterable<LoadedTile> lastStanding(TileId id) =>
      _lastShown.where((t) => t.extrusions.isNotEmpty && t.id.overlaps(id));

  /// The tile [t] of a cover is, or null off the top or bottom of the
  /// world.
  TileId? idOf(CoverTile t) {
    final n = 1 << t.z;
    if (t.y < 0 || t.y >= n) return null;
    return TileId(t.z, t.x % n, t.y, over: t.z >= maxDataZoom ? t.over : 0);
  }

  /// Works out which of the source's tiles cover the view, asks for the
  /// missing ones, and returns whether a tile is still being prepared. A
  /// tilted view takes tiles nearer the camera at the view's zoom, farther
  /// ones a level or more coarser. With [farBuildings], the tiles whose
  /// buildings stand within it over that coarser ground are drawn too.
  /// Only tiles that joined a picture up to [newest] are drawn, or every
  /// tile when it is null; the others wait. With [keepOverview], coarse
  /// tiles over the view are kept too.
  bool cover(
    MapFrame camera,
    double dataZoom, {
    required int frame,
    required int nowMs,
    required void Function(LoadedTile tile, double scale) prepare,
    bool variableZoom = false,
    bool standing = false,
    BuildingReach? farBuildings,
    int? newest,
    bool keepOverview = false,
  }) {
    retrying = false;
    pool.standing = raises;
    _lower(nowMs);
    lacking.clear();
    _lastShown.clear();
    if (raises) {
      for (final draws in [shown.ideal, shown.fallback, shown.far]) {
        for (final d in draws) {
          _lastShown.add(d.tile);
        }
      }
    }
    maxDataZoom = pool.coverMaxZoom;
    final view = camera.view;
    lastPicked = picked;
    picked = view.cover(
      maxZoom: maxDataZoom,
      variableZoom: variableZoom,
      beyond: variableZoom ? view.height : 0,
      standing: standing ? view.standingFor() : 0,
    );
    if (dataZoom != _lastDataZoom) _comeBack(nowMs);
    _lastDataZoom = dataZoom;
    farReach = farBuildings;
    final layout = TileLayout(
      this,
      shown,
      newest: newest,
      frame: frame,
      nowMs: nowMs,
      prepare: prepare,
    );
    final ground = layout.lay(camera, picked);
    if (ground.covered && !ground.waiting) {
      dropPrevious();
    } else if (previous.isNotEmpty) {
      for (final d in shown.ideal) {
        if (!identical(tiles[d.tile.id], d.tile)) continue;
        previous.remove(d.tile.id)?.dispose();
      }
    }
    final far = farBuildings == null
        ? null
        : layFarBuildings(layout, camera, farBuildings);
    farMissing = far?.missing ?? const [];
    missing
      ..clear()
      ..addAll(ground.missing)
      ..sort((a, b) => a.$2.compareTo(b.$2));
    TileAsks(this, frame: frame, nowMs: nowMs, prepare: prepare).ask(
      camera,
      [for (final (id, _) in missing) id],
      far: farMissing,
      variableZoom: variableZoom,
      keepOverview: keepOverview,
    );
    for (final t in picked) {
      if (t.z == 0) continue;
      if (idOf(t) case final id?) tiles[id.parent]?.usedFrame = frame;
    }
    final wanting =
        wantedFirst.isNotEmpty ||
        wantedNow.isNotEmpty ||
        wantedLater.isNotEmpty;
    if (wanting || _hadWanted || pool.loading) {
      pool.want(
        [...wantedNow],
        later: [...wantedLater],
        first: [...wantedFirst],
      );
    }
    _hadWanted = wanting;
    final raising = _raise(nowMs, prepare);
    return ground.waiting || (far?.waiting ?? false) || raising;
  }

  double? _lastDataZoom;

  /// Has the tiles a zoom brings back from the cache come in as new ones do,
  /// over what the last frame showed there and not over others in the cache. A
  /// camera that only turns or slides swaps them at once: a tilted view takes
  /// some up and drops others all the while, and a fade draws the ground
  /// twice.
  void _comeBack(int nowMs) {
    final drawn = {
      for (final p in [shown, before])
        for (final d in p.ideal.followedBy(p.fallback).followedBy(p.far))
          d.tile,
    };
    if (drawn.isEmpty) return;
    for (final tile in tiles.values) {
      if (tile.joined != null && !drawn.contains(tile)) tile.comeBack();
    }
    LastView? last;
    for (final t in picked) {
      final id = idOf(t);
      final tile = tiles[id];
      if (id == null || tile == null) continue;
      if (!tile.prepared || tile.joined != null) continue;
      if ((last ??= LastView(lastPicked)).showed(id)) continue;
      if (awaitsBuildings(tile, nowMs)) continue;
      tile
        ..joined = 0
        ..standAs(lastStanding(id), nowMs);
    }
  }

  /// Lays [before] out from the view [cover] took this frame, with the
  /// tiles that joined a picture up to [newest].
  void layBefore(
    MapFrame camera, {
    required int newest,
    required int frame,
    required int nowMs,
    required void Function(LoadedTile tile, double scale) prepare,
  }) {
    final layout = TileLayout(
      this,
      before,
      newest: newest,
      frame: frame,
      nowMs: nowMs,
      prepare: prepare,
    )..lay(camera, picked);
    if (farReach case final reach?) layFarBuildings(layout, camera, reach);
  }

  /// Drops the tiles a renderer let go of that [canBuild] says it cannot
  /// make ready again, so they are fetched again when the view wants them.
  void dropSpent(bool Function(LoadedTile tile) canBuild) {
    for (final held in [tiles, previous]) {
      held.removeWhere((_, tile) {
        if (!tile.waitsForRenderer || canBuild(tile)) return false;
        tile.dispose();
        return true;
      });
    }
  }

  /// Has the tiles built for the canvas from now on, where the GPU was to
  /// draw them, and drops those it cannot draw.
  void buildForCanvas() {
    if (!pool.gpu) return;
    pool.buildForCanvas();
    for (final held in [tiles, previous]) {
      held.removeWhere((_, tile) {
        if (tile.gpu == null) return false;
        tile.dispose();
        return true;
      });
    }
  }

  final _screen = RecentPeak();

  /// As MapLibre sizes its tile cache: about five screens of tiles, so
  /// panning back or zooming out and in again finds them built. A screen is
  /// the most tiles the view showed at once lately.
  void evictBeyondScreens(int atLeast, int frame, int nowMs) {
    final screen =
        shown.ideal.length + shown.fallback.length + shown.far.length;
    evict(math.max(atLeast, 5 * _screen.of(screen, nowMs)), frame);
  }

  /// Drops the tiles longest out of use until at most [keep] are held,
  /// but for those that [LoadedTile.standsIn].
  void evict(int keep, int frame) {
    if (tiles.length <= keep) return;
    final stale =
        tiles.values.where((t) => t.usedFrame != frame && !t.standsIn).toList()
          ..sort((a, b) => a.usedFrame - b.usedFrame);
    for (final t in stale) {
      if (tiles.length <= keep) break;
      tiles.remove(t.id);
      t.dispose();
    }
  }
}
