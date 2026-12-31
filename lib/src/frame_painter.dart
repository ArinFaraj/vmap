import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

import 'apart.dart';
import 'canvas/backdrop.dart';
import 'canvas/canvas_map.dart';
import 'camera/camera.dart';
import 'style/expr.dart';
import 'tiles/feature_states.dart';
import 'render/custom_layer.dart';
import 'render/frame_planes.dart';
import 'render/layer_blend.dart';
import 'render/globe_air.dart';
import 'render/map_renderer.dart';
import 'render/noting_canvas.dart';
import 'labels/label_state.dart';
import 'labels/labels.dart';
import 'raster/raster.dart';
import 'style/raster_style.dart';
import 'style/style_resources.dart';
import 'terrain/raised_ground.dart';
import 'terrain/terrain.dart' show Terrain;
import 'camera/view.dart' show BuildingReach, MapView;
import 'canvas/mesh_painter.dart';
import 'stats.dart';
import 'style/transitions.dart';
import 'style/style_model.dart';
import 'tiles/built_tile.dart';
import 'tiles/tile_fade.dart';
import 'tiles/tiles.dart';
import 'trace.dart';
import 'render/zoom_history.dart';

const int _labelBudgetMicros = 1000, _movingLabelMicros = 400;

/// Saves [canvas] and turns it so the unrolled picture of [view] lands
/// where its [MapView.roll] puts it.
void _unroll(ui.Canvas canvas, MapView view) {
  canvas.save();
  if (view.roll == 0) return;
  final (:x, :y) = view.screenCenter;
  canvas
    ..translate(x, y)
    ..rotate(-view.roll * math.pi / 180)
    ..translate(-x, -y);
}

/// The ground below [horizon] in the unrolled picture, as the screen shows
/// it.
List<ui.Offset> _groundOutline(MapView view, double horizon) {
  final b = view.unrolledBounds;
  ui.Offset at(double x, double y) {
    if (view.roll == 0) return ui.Offset(x, y);
    final c = view.rolled(x, y);
    return ui.Offset(c.x, c.y);
  }

  return [
    at(b.left, horizon),
    at(b.right, horizon),
    at(b.right, b.bottom),
    at(b.left, b.bottom),
  ];
}

/// Clips [canvas] to the ground below [horizon] in the unrolled picture.
void _clipGround(ui.Canvas canvas, MapView view, double horizon) {
  final b = view.unrolledBounds;
  if (view.roll == 0) {
    canvas.clipRect(ui.Rect.fromLTRB(b.left, horizon, b.right, b.bottom));
    return;
  }
  canvas.clipPath(ui.Path()..addPolygon(_groundOutline(view, horizon), true));
}

/// How many worlds east of the first the copy [d] is drawn in lies.
int _wrapOf(TileDraw d, MapFrame camera) {
  final n = 1 << d.tile.id.z;
  final column = ((d.left + camera.origin.dx) / d.size).round();
  return ((column - d.tile.id.x) / n).floor();
}

/// Draws the engine's frames, and keeps what carries from one frame to the
/// next: the time spent, the zoom history, and what draws.
class FramePainter {
  FramePainter({
    required this._sources,
    required this._rasters,
    required this._labels,
    required this._markerLabels,
    required this._ground,
    required this._resources,
    required this._states,
    required this._transitions,
    required this._context,
    required this._clock,
    required this._stats,
    required this._gpu,
    required this._maxCachedTiles,
    required this._host,
    this._farBuildings = true,
    this._keepOverview = false,
    int tileFadeMs = 0,
  }) : _fade = TileFade(tileFadeMs);

  final TileFade _fade;

  final bool _farBuildings;
  final bool _keepOverview;

  final List<TileSource> _sources;
  final List<RasterDrawing<RasterLayer>> _rasters;
  final LabelEngine _labels;
  final List<LabelCandidate> _markerLabels;
  final RaisedGround _ground;
  final StyleResources _resources;
  final FeatureStates _states;
  final PaintTransitions _transitions;
  final EvalContext _context;
  final Stopwatch _clock;
  final VmapStats _stats;
  final MapRenderer? _gpu;
  final int _maxCachedTiles;
  final FrameHost _host;
  final FrameBudget _budget = FrameBudget();
  late final MeshPainter _meshes = MeshPainter(_budget, _stats, _context);
  late final CanvasMap _canvas = CanvasMap(_meshes);

  /// Frames painted, which tiles are aged by.
  int frame = 0;

  /// The camera of the last frame, raised onto the ground or the globe.
  MapFrame? lastCamera;

  /// What draws the flat layers and buildings now, or will in the first frame:
  /// the GPU renderer where it runs and supports the style, else the canvas.
  late MapRenderer current = _gpu ?? _canvas;

  /// Whether the canvas draws the map now, not the GPU.
  bool get drawsWithCanvas => identical(current, _canvas);

  /// Whether the last frame put something that moves with the map on its
  /// canvas: every layer where the canvas draws the map, and under the GPU
  /// a raster layer, a patterned background or pins.
  bool get mapOnCanvas => drawsWithCanvas || _layersOnCanvas;
  bool _layersOnCanvas = false;

  List<VmapCustomLayer> _custom = const [];

  /// The app's own layers, drawn by the GPU renderer in this order where
  /// they share a place in the style.
  List<VmapCustomLayer> get customLayers => _custom;
  set customLayers(List<VmapCustomLayer> value) {
    if (listEquals(value, _custom)) return;
    for (final layer in _custom) {
      layer.repaint?.removeListener(_repaint);
    }
    _custom = List.unmodifiable(value);
    for (final layer in _custom) {
      layer.repaint?.addListener(_repaint);
    }
    _repaint();
  }

  /// Asks at once, not for the frame after: an animation tells its listeners
  /// within the frame it moves in.
  void _repaint() => _gpu?.onNeedsFrame?.call();

  /// Makes room for a style of [layers] layers.
  void resize(int layers) => _meshes.resize(layers);

  int _lastPaintMicros = 0;
  int _buildingMicros = 0;
  double _lastZoom = 0;
  (double, ui.Offset, double, double)? _lastAt;
  final ZoomHistory _zoomHistory = ZoomHistory();
  late final Backdrop _backdrop = Backdrop(_context);

  /// Draws one frame of [sheet] as [camera] sees it; with [labelsVisible]
  /// off, without labels.
  void paint(
    ui.Canvas canvas,
    MapFrame camera,
    StyleSheet? sheet, {
    required bool labelsVisible,
    FramePlanes? planes,
  }) {
    frame++;
    lastCamera = camera;
    frameParts.begin();
    final now = _clock.elapsedMicroseconds;
    final dt = _lastPaintMicros == 0
        ? 0.0
        : math.min(0.1, (now - _lastPaintMicros) / 1e6);
    _lastPaintMicros = now;
    if (sheet == null) return;
    if (_gpu?.loading ?? false) {
      _paintWhileLoading(canvas, camera.size, sheet);
      return;
    }
    final f = _startFrame(canvas, camera, sheet, now, dt, planes)
      ..labelsVisible = labelsVisible;
    _coverTiles(f);
    if (_workersStart(now)) {
      _paintWhileLoading(canvas, camera.size, sheet);
      return;
    }
    // A layer mixes with the map alone, not with what the app has under it.
    final apart = sheet.blends;
    if (apart) canvas.saveLayer(null, ui.Paint());
    _drawSky(f);
    _drawBelowLabels(f);
    _drawLabels(f);
    _drawAboveLabels(f);
    if (apart) canvas.restore();
    _layersOnCanvas = _putsLayersOnCanvas(f);
    _finishFrame(f);
  }

  /// Whether the tile workers still wait to read what they are to build. The
  /// first frame on the GPU holds a browser's page, and them with it, for a
  /// tenth of a second, so it comes after, within [_startMicros].
  bool _workersStart(int now) =>
      _gpu != null &&
      !_settled &&
      _sources.any((s) => s.pool.starting) &&
      now - (_waitedFrom ??= now) < _startMicros;

  int? _waitedFrom;
  static const _startMicros = 150000;

  /// The background alone, while the GPU's shaders or the workers load.
  @apart
  void _paintWhileLoading(ui.Canvas canvas, ui.Size size, StyleSheet sheet) {
    if (Rgba.of(sheet.background(_context)) case final color?) {
      canvas.drawRect(
        ui.Offset.zero & size,
        ui.Paint()..color = ui.Color(color.toArgb()),
      );
    }
    _stats
      ..busy = true
      ..preparing = true;
    _host.requestFrame();
  }

  /// Sets the frame's zoom and time, switches between the GPU and the
  /// canvas when that changed, and puts the view on the globe or on raised
  /// ground.
  _Frame _startFrame(
    ui.Canvas canvas,
    MapFrame camera,
    StyleSheet sheet,
    int now,
    double dt,
    FramePlanes? planes,
  ) {
    final dataZoom = camera.zoom - 1;
    final styleZoom = dataZoom + sheet.zoomOffset;
    _context
      ..zoom = styleZoom
      ..nowMs = _clock.elapsedMilliseconds.toDouble();
    _zoomHistory.update(styleZoom, now);
    _backdrop.startFrame();
    final at = (
      camera.zoom,
      camera.origin,
      camera.view.pitch,
      camera.view.bearing,
    );
    _budget.start(
      zooming: (camera.zoom - _lastZoom).abs() > 0.002,
      moving: _settled && at != _lastAt,
    );
    _lastAt = at;
    final gpu = _gpu;
    _use(gpu != null && gpu.supports(sheet) ? gpu : _canvas);
    if (drawsWithCanvas) {
      _meshes.startFrame(
        sheet,
        styleZoom,
        camera.rotation,
        standing: sheet.extrusions.isNotEmpty,
        dashFade: _zoomHistory.fade,
      );
      for (final s in _sources) {
        s.buildForCanvas();
      }
    }
    final renderer = current;
    final threeD = renderer.drawsIn3d;
    var waiting = false;
    final globeness = threeD ? sheet.projection.globeAt(styleZoom) : 0.0;
    if (globeness > 0) {
      camera = camera.mapViews(
        (v) => v.withGlobe(globeness, ownEdge: sheet.look != null),
      );
    }
    _lastZoom = camera.zoom;
    if (threeD) {
      final view = camera.view;
      final (view: raised, :easing) = _ground.raise(
        view,
        rise: sheet.look?.raised(view.pitch) ?? 1,
        ease: _shown,
        opening: !_settled,
        dt: dt,
      );
      if (easing) {
        waiting = true;
        _host.requestFrame();
      }
      if (!identical(raised, view)) {
        camera = camera.mapViews(
          (v) => v.withGround(
            raised.groundElevation,
            raised.groundLowest,
            raised.groundHighest,
          ),
        );
      }
    }
    lastCamera = camera;
    final view = camera.view;
    final terrain = threeD ? _ground.terrain : null;
    final drape = threeD && (terrain != null || view.globe != null);
    // Raised ground is cut by the renderer's far plane instead, as hills
    // nearer than it rise above the flat ground's far edge. So are the
    // GPU's layers past 60 degrees, as buildings near the far plane stand
    // above that edge; only what the canvas draws is cut at it.
    final farCut = threeD && !drape && view.pitch > 60;
    final variableZoom = terrain != null;
    final standing = sheet.look?.standing(styleZoom, view.pitch) ?? 1.0;
    final shown = _comeIn(standing > 0, dt);
    if (_buildingsIn > 0 && _buildingsIn < 1) {
      waiting = true;
      _host.requestFrame();
    }
    return _Frame(
      canvas: canvas,
      // Page elements only lie over each other.
      planes: sheet.blends ? null : planes,
      camera: camera,
      view: view,
      sheet: sheet,
      renderer: renderer,
      terrain: terrain,
      dataZoom: dataZoom,
      styleZoom: styleZoom,
      variableZoom: variableZoom,
      // While they leave they lie as good as flat: at no height at all the
      // shaders draw none.
      standing: shown > 0 ? math.max(standing, 0.001) : 0,
      shown: shown,
      buildingReach: threeD && _farBuildings
          ? view.buildingReach(variableZoom: variableZoom)
          : null,
      now: now,
      dt: dt,
      drape: drape,
      // Over flat ground the canvas lays the backgrounds under the GPU's
      // images, and on the web the canvas can reach the page a frame or two
      // after them. There, where draped ground fills the view, the canvas
      // lays them under it too, hidden, so the first flat frame finds them.
      backgroundsUnderDrape:
          kIsWeb &&
          drape &&
          view.globeness < 1 &&
          view.groundTopY <= view.unrolledBounds.top &&
          (view.globe?.fillsView ?? true),
      horizon: drape || farCut ? 0.0 : view.groundTopY,
      canvasHorizon: farCut ? view.groundTopY : 0.0,
      viewMatrix: view.matrix(
        originX: camera.origin.dx,
        originY: camera.origin.dy,
      ),
    )..waiting = waiting;
  }

  @apart
  void _coverTiles(_Frame f) {
    final nowMs = _clock.elapsedMilliseconds;
    _fade.advance(
      nowMs,
      fades: _settled && f.renderer.fadesTiles && f.terrain == null,
      pressed: _sources.any((s) => s.shown.held),
    );
    final ahead = f.camera.ahead;
    for (final s in _sources) {
      final source = s.pool.source;
      s.raises =
          f.sheet.raises(source, f.styleZoom, f.view.pitch) ||
          (f.shown > 0 && f.sheet.buildingSources.contains(source)) ||
          (ahead != null &&
              f.sheet.raises(
                source,
                ahead.zoom + f.styleZoom - f.dataZoom,
                ahead.pitch,
              ));
      // Before the view asks for its tiles, so one the renderer let go of
      // is asked for again and not made ready from what it no longer has.
      s.dropSpent(current.canBuild);
      final buildings =
          s.raises && f.sheet.buildingSources.contains(s.pool.source);
      final preparing = s.cover(
        f.camera,
        f.dataZoom,
        frame: frame,
        nowMs: nowMs,
        prepare: _prepare,
        variableZoom: f.variableZoom,
        standing: buildings,
        farBuildings: buildings ? f.buildingReach : null,
        newest: _fade.newest,
        keepOverview: _keepOverview,
      );
      if (preparing) f.waiting = true;
      if (s.retrying || s.lowering) _host.requestFrameLater();
    }
    final (:before, :rising) = _fade.settle(
      _sources,
      f.camera,
      frame: frame,
      nowMs: nowMs,
      prepare: _prepare,
    );
    f.before = before;
    if (rising) f.waiting = true;
    if (!f.waiting) _prepareBackdrop(f.camera.zoom);
  }

  /// The sky above the horizon of a tilted map, or space around the globe.
  @apart
  void _drawSky(_Frame f) {
    final view = f.view, canvas = f.canvas, size = f.camera.size;
    final sky = f.sheet.sky;
    if (sky == null) return;
    final b = view.unrolledBounds;
    final globe = view.globe;
    if (globe == null) {
      if (view.skyY <= b.top) return;
      _unroll(canvas, view);
      // As MapLibre's sky shader, every pixel whose centre is above the
      // horizon is wholly sky: an edge across a pixel would leave it part
      // see-through, the ground reaching only up to the horizon.
      final dpr = f.camera.devicePixelRatio;
      // Under hills it goes on: ground lower than the map's middle ends
      // short of the horizon.
      final bottom = view.isRaised
          ? math.min(b.bottom, view.skyY + size.height / 4)
          : view.roll == 0
          ? (view.skyY * dpr).roundToDouble() / dpr
          : view.skyY;
      final area = ui.Rect.fromLTRB(b.left, b.top, b.right, bottom);
      f.known(
        f.planes == null ? null : _plainSky(sky, view, size, area),
        () => _backdrop.drawSky(canvas, sky, size, area, horizonY: view.skyY),
        plain: _plainUnder(f)
            ? () {
                final (:colors, :stops) = _backdrop.skyFill(
                  sky,
                  size,
                  area,
                  horizonY: view.skyY,
                );
                return PlainFill(area.top, area.bottom, colors, stops);
              }
            : null,
      );
      canvas.restore();
      return;
    }
    if (f.sheet.look == null) return;
    // The renderer's sky covers all but the ground here, so what shows through
    // a gap of a pixel between tiles is the ground's colour, not space.
    final under = view.globeness < 1 ? f.sheet.backgrounds.firstOrNull : null;
    final color = under == null ? null : _backdrop.plainLook(under);
    final space = color is int && color >>> 24 == 0xFF
        ? ui.Color(color)
        : const ui.Color.fromRGBO(6, 10, 26, 1);
    f.known(
      (space, size),
      () => canvas.drawRect(ui.Offset.zero & size, ui.Paint()..color = space),
      plain: _plainUnder(f) ? () => PlainFill(0, size.height, [space]) : null,
    );
  }

  /// The sky around the globe and the air over it, which the renderer draws.
  @apart
  GlobeAir? _airOf(_Frame f) {
    final view = f.view, sky = f.sheet.sky;
    if (sky == null || view.globe == null) return null;
    final top = Rgba.of(sky.skyColor(_context)) ?? Rgba.transparent;
    return GlobeAir(
      view,
      top: top,
      low: Rgba.of(sky.horizonColor(_context)) ?? top,
      band:
          (asNumber(sky.skyHorizonBlend(_context)) ?? 0).toDouble() *
          f.camera.size.height /
          2,
      blend: asNumber(sky.atmosphereBlend(_context))?.toDouble() ?? 0.8,
      light: f.sheet.light,
      look: f.sheet.look,
      haze: Rgba.of(sky.fogColor(_context)),
    );
  }

  /// The style's layers below its labels, and the buildings.
  @apart
  void _drawBelowLabels(_Frame f) {
    final sheet = f.sheet, renderer = f.renderer;
    _cutAtHorizon(f);
    final started = _clock.elapsedMicroseconds;
    _stats
      ..drawCalls = 0
      ..compiling = false;
    if (f.drape) _collectRasters(f);
    final photo = f.photo = _photoOf(f);
    if (renderer.paint(
      f.canvas,
      RenderFrame(
        view: f.view,
        origin: f.camera.origin,
        sheet: sheet,
        fallback: [for (final s in _sources) s.shown.fallback],
        ideal: [for (final s in _sources) s.shown.ideal],
        context: _context,
        styleZoom: f.styleZoom,
        devicePixelRatio: f.camera.devicePixelRatio,
        sprites: _resources.sprites,
        terrain: f.terrain,
        rasters: f.drape ? [for (final r in _rasters) r.drawn] : const [],
        states: [for (final s in _sources) _states.of(s.def.name)],
        dashFade: _zoomHistory.fade,
        transitioning: _host.transitionsRunning,
        stats: _stats,
        planes: f.planes,
        labelsVisible: f.labelsVisible,
        standing: f.standing,
        shown: f.shown,
        farBuildings: switch (f.buildingReach) {
          null => null,
          final reach => FarBuildings(reach, [
            for (final s in _sources) s.shown.far,
          ]),
        },
        before: f.before,
        photo: photo,
        custom: _custom,
        air: _airOf(f),
        oneImage: _oneImage(f),
      ),
    )) {
      f.waiting = true;
    }
    _drawRuns(f, 0, sheet.labelsRun);
    if (!f.drape &&
        sheet.terrain != null &&
        (f.view.pitch > 0 || (f.camera.ahead?.pitch ?? 0) > 0)) {
      for (final raster in _rasters.whereType<TileDrawing>()) {
        renderer.takePictures(raster.drawn);
      }
    }
    // With no horizon to cut the map at, the renderer may draw the labels'
    // text into the map's image, which is then laid down after them.
    f.textInMap = f.labelsVisible && f.horizon <= 0 && renderer.textIntoMap();
    if (!f.textInMap) _present(f, sheet.labelsRun);
    _buildingMicros = _clock.elapsedMicroseconds - started;
    _uncut(f);
  }

  /// Cuts what is drawn next at the horizon, when the frame has one.
  @apart
  void _cutAtHorizon(_Frame f) {
    if (f.horizon <= 0) return;
    f.canvas.save();
    _clipGround(f.canvas, f.view, f.horizon);
    f.planes?.clip = _groundOutline(f.view, f.horizon);
  }

  void _uncut(_Frame f) {
    if (f.horizon <= 0) return;
    f.canvas.restore();
    f.planes?.clip = null;
  }

  /// Lays the renderer's layers before style run [run] down. On the web
  /// they go into a page element and the frame goes on in a new picture,
  /// cut at the horizon as the one before was.
  @apart
  void _present(_Frame f, int run) {
    if (f.renderer.presentUntil(f.canvas, run)) f.waiting = true;
    final planes = f.planes;
    if (planes == null || identical(planes.canvas, f.canvas)) return;
    f.canvas = planes.canvas;
    if (planes.clip != null) {
      f.canvas.save();
      _clipGround(f.canvas, f.view, f.horizon);
    }
  }

  /// The style's backgrounds and raster layers from run [from] to [to], with
  /// the renderer's vector layers before each laid down first, so all of
  /// them come in the style's order.
  @apart
  void _drawRuns(_Frame f, int from, int to) {
    final sheet = f.sheet;
    for (var index = from; index < to; index++) {
      final run = sheet.runs[index];
      final drawn = _canvasRun(f, run);
      if (drawn == null) continue;
      _present(f, index);
      final canvas = f.canvas..save();
      if (f.canvasHorizon > 0) _clipGround(canvas, f.view, f.canvasHorizon);
      canvas.transform(f.viewMatrix);
      switch (drawn) {
        case _CanvasRun.background:
          final layer = sheet.backgrounds[run.background];
          f.known(
            f.planes == null ? null : _plainBackground(f, layer),
            () => _backdrop.drawBackground(
              canvas,
              layer,
              f.camera,
              _resources.sprites,
            ),
            plain: _plainUnder(f) ? () => _plainGround(f, layer) : null,
          );
        case _CanvasRun.raster:
          final blend = sheet.rasterBlend[run.raster];
          if (blend != null) canvas.saveLayer(null, blendPaint(blend));
          _rasters[run.raster].paint(
            canvas,
            _context,
            f.camera.zoom,
            f.camera.origin,
            f.camera.size,
            view: f.view,
            soon: f.camera.soon,
            drape: f.drape,
          );
          if (blend != null) canvas.restore();
      }
      canvas.restore();
    }
  }

  @apart
  Object _plainSky(SkyPaint sky, MapView view, ui.Size size, ui.Rect area) {
    final (:top, :low, :band) = _backdrop.skyOf(sky, size);
    final (:x, :y) = view.screenCenter;
    return (top.toArgb(), low.toArgb(), band, area, view.skyY, view.roll, x, y);
  }

  /// What background [layer] looks like where it is plain: its colour, and
  /// the ground's outline on the screen, which it fills.
  @apart
  Object? _plainBackground(_Frame f, BackgroundLayer layer) {
    final look = _backdrop.plainLook(layer), view = f.view;
    if (look == null) return null;
    final (:x, :y) = view.screenCenter;
    return (
      look,
      f.camera.size,
      math.max(view.unrolledBounds.top, view.groundTopY),
      f.horizon,
      f.canvasHorizon,
      view.roll,
      x,
      y,
    );
  }

  /// Whether all that lies under the renderer's first image fills the screen's
  /// width in plain colours, which the page can do as well as the canvas.
  @apart
  bool _plainUnder(_Frame f) {
    if (!(f.planes?.fillsUnder ?? false) || f.view.roll != 0) return false;
    for (final run in f.sheet.runs) {
      if (run.source >= 0 && !f.drape) break;
      switch (_canvasRun(f, run)) {
        case _CanvasRun.raster:
          return false;
        case _CanvasRun.background:
          final layer = f.sheet.backgrounds[run.background];
          if (_backdrop.plainLook(layer) == null) return false;
        case null:
      }
    }
    return true;
  }

  /// What background [layer], a plain one, fills of the screen.
  @apart
  PlainFill _plainGround(_Frame f, BackgroundLayer layer) {
    final view = f.view, b = view.unrolledBounds;
    final top = [
      b.top,
      view.groundTopY,
      f.horizon,
      f.canvasHorizon,
    ].reduce(math.max);
    final color = _backdrop.plainLook(layer)! as int;
    return PlainFill(top, b.bottom, [ui.Color(color)]);
  }

  /// What the canvas draws for style run [run], between the renderer's
  /// layers. Over draped ground the GPU lays the backgrounds and the tiled
  /// rasters down, and only a picture source is drawn here, and the plain
  /// opaque backgrounds under ground that fills the view: one that shows
  /// through would be drawn twice.
  _CanvasRun? _canvasRun(_Frame f, StyleRun run) {
    if (run.background >= 0) {
      if (!f.drape) return _CanvasRun.background;
      if (!f.backgroundsUnderDrape) return null;
      final layer = f.sheet.backgrounds[run.background];
      final opaque =
          layer.pattern == null && (layer.colorAt(_context)?.a ?? 0) >= 1;
      return opaque ? _CanvasRun.background : null;
    }
    if (run.raster < 0) return null;
    return !f.drape || _rasters[run.raster] is PictureDrawing
        ? _CanvasRun.raster
        : null;
  }

  /// Whether the frame puts a layer that moves with the map on its canvas
  /// under a GPU renderer: a patterned background, a raster layer that
  /// shows, or pins.
  bool _putsLayersOnCanvas(_Frame f) {
    if (f.labelsVisible && _labels.pins != null) return true;
    for (final run in f.sheet.runs) {
      final moves = switch (_canvasRun(f, run)) {
        _CanvasRun.background =>
          f.sheet.backgrounds[run.background].pattern != null,
        _CanvasRun.raster => _rasters[run.raster].shows(_context),
        null => false,
      };
      if (moves) return true;
    }
    return false;
  }

  /// Whether the renderer's layers make one image, their text in it: neither
  /// a background or raster on the canvas nor the labels lie between them.
  bool _oneImage(_Frame f) {
    if (f.labelsVisible &&
        (f.horizon > 0 || (f.renderer.sdfText?.apart ?? false))) {
      return false;
    }
    if (f.sheet.layerBlend.isNotEmpty) return false;
    if (f.drape) return true;
    var begun = false;
    for (final (index, run) in f.sheet.runs.indexed) {
      if (run.source >= 0) {
        if (index >= f.sheet.labelsRun) return false;
        begun = true;
      } else if (begun && _canvasRun(f, run) != null) {
        return false;
      }
    }
    return true;
  }

  /// The tiles of the picture that roofs show, where the style asks for it and
  /// they stand: found before the renderer draws, as [_collectRasters] says.
  @apart
  List<RasterPiece>? _photoOf(_Frame f) {
    final sheet = f.sheet, view = f.view;
    if (sheet.photo < 0 ||
        f.drape ||
        view.pitch <= 0 ||
        !f.renderer.drawsIn3d ||
        !sheet.extrusions.any((e) => e.showsAt(f.styleZoom))) {
      return null;
    }
    final raster = _rasters[sheet.photo];
    if (!raster.shows(_context)) return null;
    raster.gather(
      _context,
      f.camera.zoom,
      f.camera.origin,
      f.camera.size,
      view: view,
      soon: f.camera.soon,
      standing: photoTallest,
    );
    return raster.drawn;
  }

  /// Lays out this frame's raster tiles for the GPU to drape before it
  /// draws: laid out after, the ground would wear the last frame's, a frame
  /// behind the camera. Only a picture source draws on the canvas here, and
  /// it is drawn again in its place among the layers.
  @apart
  void _collectRasters(_Frame f) {
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    for (final raster in _rasters) {
      raster.paint(
        canvas,
        _context,
        f.camera.zoom,
        f.camera.origin,
        f.camera.size,
        view: f.view,
        soon: f.camera.soon,
        drape: true,
      );
    }
    recorder.endRecording().dispose();
  }

  @apart
  void _drawLabels(_Frame f) {
    final sheet = f.sheet, camera = f.camera, view = f.view;
    f.animating =
        f.before != null ||
        (sheet.dashed && _zoomHistory.fading) ||
        _rasters.any((r) => r is TileDrawing && r.fading);
    f.labelsStarted = _clock.elapsedMicroseconds;
    if (!f.labelsVisible) return;
    final shown = [
      for (final s in _sources) ...[...s.shown.ideal, ...s.shown.fallback],
    ];
    traced(
      'vmap.labels.hiding',
      () => _labels.occlusion.update(
        view,
        shown,
        sheet,
        f.styleZoom,
        standing: sheet.photo < 0
            ? f.standing
            : f.photo == null
            ? 0
            : ExtrusionLight.raisedBy(view.pitch),
      ),
    );
    if (_transitions.isNotEmpty &&
        _transitions.touches({for (final s in sheet.symbols) s.id})) {
      _labels.placeNow();
    }
    final recorder = f.textInMap ? ui.PictureRecorder() : null;
    final below = recorder == null ? null : NotingCanvas(ui.Canvas(recorder));
    _labels
      ..first = !_settled
      ..loading = !_settled && _sources.any((s) => s.pool.awaits);
    final moving = _labels.paint(
      below ?? f.canvas,
      camera,
      sources: [_markerLabels]
          .followedBy(shown.map((d) => d.tile.labelsIn(_wrapOf(d, camera)))),
      sourcesKey:
          Object.hashAll(
            shown.map(
              (d) => Object.hash(
                identityHashCode(d.tile),
                d.tile.labels.length,
                _wrapOf(d, camera),
              ),
            ),
          ) ^
          _markerLabels.length,
      background: sheet.background(_context)?.toArgb() ?? 0xFFFFFFFF,
      dt: f.dt,
      rasterBudgetMicros: _budget.spentUp
          ? 1
          : _budget.moving
          ? _movingLabelMicros
          : _labelBudgetMicros,
      styleNowMs: _clock.elapsedMilliseconds.toDouble(),
      zooming: _budget.zooming,
      terrain: f.terrain,
      sdf: f.renderer.sdfText,
    );
    // The text may have gone into a page element, the frame on in a new
    // picture over it.
    if (f.planes?.canvas case final canvas?) f.canvas = canvas;
    if (recorder != null) {
      _present(f, sheet.labelsRun);
      final picture = recorder.endRecording();
      if (below!.drew) {
        f.canvas.drawPicture(picture);
      } else {
        picture.dispose();
      }
      if (f.renderer.sdfText case final sdf?) f.canvas = sdf.layKept(f.canvas);
    }
    f.animating = f.animating || moving;
    if (_labels.putOff) _host.requestFrameSoon();
  }

  /// What the style puts after its last symbol layer, which goes over the
  /// labels, as MapLibre draws in the style's order.
  @apart
  void _drawAboveLabels(_Frame f) {
    final sheet = f.sheet;
    if (sheet.labelsRun >= sheet.runs.length) return;
    _cutAtHorizon(f);
    _drawRuns(f, sheet.labelsRun, sheet.runs.length);
    _present(f, sheet.runs.length);
    _uncut(f);
  }

  /// Counts what the frame drew and spent, ends finished transitions, asks
  /// for another frame when something is still moving or loading, and lets
  /// go of tiles past the cache's size.
  @apart
  void _finishFrame(_Frame f) {
    final now = f.now, labelsStarted = f.labelsStarted;
    final finished = _clock.elapsedMicroseconds;
    var ideal = 0, fallback = 0, cached = 0, loading = 0, unpack = 0;
    var holes = 0;
    for (final s in _sources) {
      holes += s.shown.uncovered;
      ideal += s.shown.ideal.length;
      fallback += s.shown.fallback.length;
      cached += s.tiles.length;
      for (final id in s.missing.map((m) => m.$1).followedBy(s.farMissing)) {
        if (!s.retries.resting(id, _clock.elapsedMilliseconds)) loading++;
      }
      loading += s.unlabelled + s.standIns.length;
      unpack = math.max(unpack, s.pool.takeMaxUnpackMicros());
    }
    if (ideal + fallback > 0) _shown = true;
    final timings = _stats.timings
      ..frame(
        paint: finished - now,
        labels: finished - labelsStarted,
        place: _labels.lastPlaceMicros,
        raster: _labels.lastRasterMicros,
        prep: _budget.spent,
        draw: labelsStarted - now - _budget.spent,
        unpack: unpack,
        describe: () =>
            't=${now ~/ 1000} paint=${finished - now} prep=${_budget.spent} '
            'place=${_labels.lastPlaceMicros} '
            'lraster=${_labels.lastRasterMicros} '
            'labels=${finished - labelsStarted} '
            'glyphs=${_labels.glyphs.rasterized}/${_labels.glyphs.rasterMicros} '
            'pages=${_labels.glyphs.pageCount} '
            'buildings=$_buildingMicros '
            'shadows=${_stats.shadowsDrawn} '
            'z=${f.camera.zoom.toStringAsFixed(2)} '
            'tiles=$ideal+$fallback cached=$cached '
            '${frameParts.describe()}',
      );
    timings.labels.take(_labels.work);
    if (holes > 0) timings.framesWithHoles++;
    if (_host.transitionsRunning) f.animating = true;
    _stats
      ..busy = f.animating || f.waiting || _budget.stale
      ..preparing = f.waiting;
    if (_stats.busy) {
      _host.requestFrame();
    } else {
      _lastPaintMicros = 0;
    }
    _stats
      ..tilesDrawn = ideal
      ..fallbackTiles = fallback
      ..tilesCached = cached
      ..labelStates = _labels.stateCount
      ..labelSprites = _labels.spriteCount
      ..tilesLoading =
          loading +
          _rasters.whereType<TileDrawing>().fold<int>(
            0,
            (n, r) => n + r.waiting,
          ) +
          (_ground.tiles?.waiting ?? 0)
      ..resourcesLoading = _resources.loading + _labels.glyphs.rangesPending;
    if (!_stats.busy &&
        _stats.tilesLoading == 0 &&
        _stats.resourcesLoading == 0) {
      _settled = true;
    }
    final nowMs = _clock.elapsedMilliseconds;
    for (final s in _sources) {
      s.evictBeyondScreens(_maxCachedTiles, frame, nowMs);
    }
  }

  /// Draws with [next] from this frame, which makes ready again the tiles
  /// it can build and leaves the rest to be fetched again.
  void _use(MapRenderer next) {
    if (identical(next, current)) return;
    current = next;
    for (final s in _sources) {
      for (final tiles in [s.tiles, s.previous]) {
        tiles.removeWhere((_, t) {
          if (next.canBuild(t)) {
            t.releaseRenderer();
            return false;
          }
          t.dispose();
          return true;
        });
      }
    }
  }

  /// Whether the map has shown a whole picture. Before that nothing fades
  /// and a frame prepares more, as there is no picture to keep smooth.
  bool get settled => _settled;
  bool _settled = false;

  /// Whether the map has shown any of its tiles.
  bool _shown = false;

  /// How far the look's buildings have come in, from 0 to 1, and over how
  /// many seconds they do.
  double _buildingsIn = 0;
  static const _buildingsComeIn = 0.3;

  /// Moves the buildings in while they are [standing] and out when not, [dt]
  /// seconds on. The first frame after a rest counts as one frame, not as
  /// all the time that went by. Returns how much of them shows.
  double _comeIn(bool standing, double dt) {
    final to = standing ? 1.0 : 0.0;
    if (!_shown) {
      _buildingsIn = to;
    } else if (_buildingsIn != to) {
      final rested = _buildingsIn == 1 - to;
      final step = (rested ? math.min(dt, 1 / 60) : dt) / _buildingsComeIn;
      _buildingsIn = standing
          ? math.min(1, _buildingsIn + step)
          : math.max(0, _buildingsIn - step);
    }
    final t = _buildingsIn;
    return t * t * (3 - 2 * t);
  }

  static const int _firstMicros = 12000;

  @apart
  void _prepare(LoadedTile tile, double scale) {
    final micros = _settled ? _budget.micros : _firstMicros;
    if (_budget.spent >= micros) return;
    final started = _clock.elapsedMicroseconds;
    tile.prepare(
      scale,
      _clock,
      started + micros - _budget.spent,
      renderer: current,
    );
    final spent = _clock.elapsedMicroseconds - started;
    _budget.spent += spent;
    _stats.timings.tileSetup(spent);
  }

  void dispose() {
    for (final layer in _custom) {
      layer.repaint?.removeListener(_repaint);
    }
    _canvas.dispose();
    _meshes.dispose();
  }

  @apart
  void _prepareBackdrop(double zoom) {
    if (_budget.spentUp) return;
    for (final s in _sources) {
      for (final tile in s.tiles.values) {
        if (tile.prepared || tile.waitsForRenderer) continue;
        _prepare(tile, 256.0 * math.pow(2, zoom - tile.id.z) / tileExtent);
        _budget.stale = true;
        return;
      }
    }
  }
}

/// What a [FramePainter] asks of the engine it paints for.
abstract interface class FrameHost {
  /// Asks for the next frame.
  void requestFrame();

  /// Asks for a frame in a few seconds, to try again what failed.
  void requestFrameLater();

  /// Asks for a frame once a few more tiles of the first picture may have
  /// come.
  void requestFrameSoon();

  /// Whether a paint transition is still running; one that ended hands
  /// over to the plain values.
  bool get transitionsRunning;
}

/// What one frame draws with, handed between the steps of the engine's
/// paint.
class _Frame {
  _Frame({
    required this.canvas,
    required this.planes,
    required this.camera,
    required this.view,
    required this.sheet,
    required this.renderer,
    required this.terrain,
    required this.dataZoom,
    required this.styleZoom,
    required this.variableZoom,
    required this.buildingReach,
    required this.standing,
    required this.shown,
    required this.now,
    required this.dt,
    required this.drape,
    required this.backgroundsUnderDrape,
    required this.horizon,
    required this.canvasHorizon,
    required this.viewMatrix,
  });

  /// What the frame draws on now: on the web, a new picture after each of
  /// the GPU's images.
  ui.Canvas canvas;
  final FramePlanes? planes;
  final MapFrame camera;
  final MapView view;
  final StyleSheet sheet;

  /// What draws the vector layers and buildings this frame.
  final MapRenderer renderer;

  /// The raised ground's heights, null for flat ground or the canvas.
  final Terrain? terrain;
  final double dataZoom, styleZoom;

  /// Whether tiles nearer the camera are picked at deeper zooms, as over
  /// raised ground.
  final bool variableZoom;

  /// How far buildings stand past the ground tiles that carry them, or
  /// null where none do.
  final BuildingReach? buildingReach;

  /// How much of their height the look's buildings have.
  final double standing;

  /// How much of themselves they show.
  final double shown;

  /// When the frame began, in microseconds of the engine's clock.
  final int now;

  /// Seconds since the frame before, at most a tenth.
  final double dt;

  /// Whether the GPU drapes the flat layers over raised ground or the
  /// globe.
  final bool drape;

  /// Whether the canvas lays the plain backgrounds under the draped ground.
  final bool backgroundsUnderDrape;

  /// Where the ground stops on the screen, for what is cut at the horizon;
  /// 0 when nothing is.
  final double horizon, canvasHorizon;
  final Float64List viewMatrix;

  /// The tiles of the picture that roofs show, or null where none stand.
  List<RasterPiece>? photo;

  /// Draws by [draw] what looks the same whenever [what] is the same, or,
  /// where that is null, what does not say. The page may fill [plain] instead.
  void known(
    Object? what,
    ui.VoidCallback draw, {
    PlainFill Function()? plain,
  }) {
    final planes = this.planes;
    if (planes == null || what == null) return draw();
    planes.known(what, draw, plain: plain?.call());
  }

  bool waiting = false;
  bool animating = false;

  /// The tiles the frame's own fade in over, or null when none do.
  TilesBefore? before;

  int labelsStarted = 0;
  bool labelsVisible = true;

  /// Whether the renderer draws the labels' text into the map's image.
  bool textInMap = false;
}

/// A style run the canvas draws itself.
enum _CanvasRun { background, raster }
