import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart' show LatLng;

import 'camera/camera.dart';
import 'access/app_language.dart' show nameLanguages;
import 'engine_options.dart';
import 'errors.dart';
import 'frame_painter.dart';
import 'render/custom_layer.dart';
import 'render/frame_planes.dart';
import 'render/page_frames.dart';
import 'gpu/gpu_map.dart';
import 'camera/bounds.dart';
import 'camera/forecast.dart';
import 'camera/globe.dart' show Globe;
import 'camera/ground.dart';
import 'camera/map_camera.dart';
import 'style/expr.dart';
import 'style/json_equals.dart';
import 'tiles/feature_queries.dart';
import 'tiles/feature_states.dart';
import 'render/map_renderer.dart';
import 'text/glyphs/vmap_font.dart';
import 'labels/label_state.dart';
import 'labels/labels.dart';
import 'labels/text_style.dart';
import 'style/pins.dart';
import 'tiles/query.dart';
import 'widget/marker.dart';
import 'raster/raster.dart';
import 'style/raster_style.dart';
import 'style/style_loader.dart';
import 'style/style_resources.dart';
import 'terrain/raised_ground.dart';
import 'terrain/terrain.dart' show perMetreAt;
import 'tiles/disk_cache.dart';
import 'tiles/offline.dart';
import 'options.dart';
import 'stats.dart';
import 'style/data.dart';
import 'style/style.dart';
import 'style/style_problems.dart';
import 'style/transitions.dart';
import 'style/style_compiler.dart';
import 'style/style_model.dart';
import 'tiles/built_tile.dart';
import 'tiles/protocol.dart' show TileFailure;
import 'tiles/tiles.dart';
import 'tiles/tile_workers.dart';
import 'tiles/worker.dart';
import 'platform.dart';
import 'camera/mercator.dart';
import 'net/net.dart' show RetryTimer;
import 'tiles/tile_id.dart';

/// Owns the tiles and labels and draws one frame of the map for a camera.
class VmapEngine extends ChangeNotifier {
  /// In a browser, tiles are built and label glyphs drawn by a web worker
  /// vmap ships, off the page's thread. Call this before the first map to
  /// use another worker script, or with null to do both on the page's own
  /// thread. A worker the browser refuses, or that does not load, falls
  /// back to the page's thread by itself. Other platforms use isolates and
  /// ignore it.
  static void useWebWorker(String? script) => workerScript = script;

  /// An engine for an app to own and give to [Vmap.engine], with the
  /// settings [Vmap] takes.
  VmapEngine({
    VmapStyle style = VmapStyle.light,
    List<VmapData> data = const [],
    List<VmapFeatureState> featureStates = const [],
    List<VmapCustomLayer> customLayers = const [],
    VmapPins? pins,
    VmapTextStyle textStyle = const VmapTextStyle(),
    VmapLabelOptions labels = const VmapLabelOptions(),
    VmapConfig config = const VmapConfig(),
    @Deprecated('Use data') VmapOverlay? overlay,
    @Deprecated('Use the edits of VmapStyle')
    List<VmapStyleEdit> edits = const [],
    @Deprecated('Use textStyle') VmapTextStyle? text,
    @Deprecated('Use config') VmapNetworkOptions? network,
    @Deprecated('Use config') VmapRenderOptions? rendering,
    @Deprecated('Use config') List<VmapFont>? fonts,
    @visibleForTesting MapRenderer? debugRenderer,
  }) : this._(
         style,
         data,
         overlay,
         edits,
         pins,
         newer(textStyle, const VmapTextStyle(), text),
         labels,
         configOf(config, network: network, rendering: rendering, fonts: fonts),
         featureStates,
         customLayers,
         debugRenderer,
       );

  /// An engine made with [options], as a map widget makes its own.
  /// In an app in [locale], see [VmapEngine.locale].
  VmapEngine.withOptions(VmapEngineOptions options, {ui.Locale? locale})
    : this._(
        options.style,
        options.data,
        options.overlay,
        options.styleEdits,
        options.pins,
        options.textStyle,
        options.labels,
        options.config,
        options.featureStates,
        options.customLayers,
        null,
        locale: locale,
      );

  VmapEngine._(
    this._given,
    List<VmapData> data,
    this._overlay,
    List<VmapStyleEdit> edits,
    VmapPins? pins,
    VmapTextStyle textStyle,
    VmapLabelOptions labels,
    this.config,
    List<VmapFeatureState> featureStates,
    List<VmapCustomLayer> customLayers,
    MapRenderer? debugRenderer, {
    this._locale,
  }) : _style = _given.inApp(nameLanguages(_locale)),
       _data = List.unmodifiable(data),
       _edits = List.unmodifiable(edits),
       _labelOptions = labels,
       _labels = LabelEngine(textStyle)
         ..pins = pins
         ..curvedRoads = labels.curved
         ..crossSourceCollisions = labels.crossSourceCollisions,
       _renderer =
           debugRenderer ??
           (config.rendering.renderer == VmapRenderer.gpu
               ? GpuMap.create(
                   multisample: config.rendering.antialias,
                   effects: config.rendering.effects,
                 )
               : null) {
    _labels.clock = _clock;
    _labels.glyphs.beside = () => _tileWorkers.idlest;
    _labels.stateOf = (source, id) => _states.at(_sources[source].def.name, id);
    if (config.rendering.renderer == VmapRenderer.gpu && _renderer == null) {
      _gpuFailed(_gpuOff);
    }
    _renderer
      ?..onFailure = _gpuFailed
      ..onSetback = ((error) => _gpuFailed(error, willRetry: true))
      ..onNeedsFrame = () {
        if (!_disposed) notifyListeners();
      };
    prepareWorkers(_network.workers, workerScript);
    _fontsLoaded = _resources.loadFonts(
      config.fonts,
      shapeInWorkers: !_styleGlyphs,
    );
    _keepSources();
    this
      ..featureStates = featureStates
      ..customLayers = customLayers;
    _useStates();
    _useImages();
    _loadStyle();
  }

  /// Follows [options], all but their config, which is read only when the
  /// engine is made.
  void update(VmapEngineOptions options) {
    _follow(
      style: options.style,
      data: options.data,
      overlay: options.overlay,
      overlaid: true,
      edits: options.styleEdits,
    );
    this
      ..pins = options.pins
      ..textStyle = options.textStyle
      ..labels = options.labels
      ..featureStates = options.featureStates
      ..customLayers = options.customLayers;
  }

  /// What the engine was made with.
  final VmapConfig config;

  /// How the map fetches what it loads.
  late final VmapNetworkOptions _network = config.network;

  /// The fonts the tile workers and labels start with. The style is
  /// fetched meanwhile and applied once they are in.
  late final Future<void> _fontsLoaded;

  /// How the map is drawn, fixed when the engine is made.
  @Deprecated('Use config')
  VmapRenderOptions get rendering => config.rendering;

  bool get _styleGlyphs => config.rendering.glyphs == VmapGlyphs.style;

  VmapLabelOptions _labelOptions;

  /// Which labels the map writes and how they are placed.
  VmapLabelOptions get labels => _labelOptions;
  set labels(VmapLabelOptions value) {
    if (value == _labelOptions) return;
    final collisions =
        value.crossSourceCollisions != _labelOptions.crossSourceCollisions;
    _labelOptions = value;
    _labels
      ..curvedRoads = value.curved
      ..crossSourceCollisions = value.crossSourceCollisions;
    if (collisions) _labels.restyle();
    notifyListeners();
  }

  /// Draws the vector layers and buildings on the GPU, or null where the
  /// canvas draws them. Fixed when the engine is made, since the tile
  /// workers build its streams.
  final MapRenderer? _renderer;

  /// What draws the map now. [VmapRenderer.gpu] is asked for by default and
  /// used where Flutter GPU runs; elsewhere, or after the GPU failed, the
  /// canvas draws, and [onError] was told why with a
  /// [VmapErrorKind.gpu] error.
  VmapRenderer get drawingWith =>
      _painter.drawsWithCanvas ? VmapRenderer.canvas : VmapRenderer.gpu;

  static const _gpuOff =
      'Flutter GPU is off, so the map is drawn with the canvas. Switch it on '
      'with FLTEnableFlutterGPU in the iOS and macOS Info.plist, '
      'set_enable_flutter_gpu in the Windows and Linux runners, or '
      '--enable-flutter-gpu for one run. On Android vmap switches it on '
      'itself.';

  static bool _gpuReported = false;

  /// A device can give out in the middle of a frame, where a listener may
  /// neither build nor paint, so the report waits for the frame to end.
  void _gpuFailed(Object error, {bool willRetry = false}) => scheduleMicrotask(
    () {
      if (_disposed) return;
      final report = VmapError(VmapErrorKind.gpu, error, willRetry: willRetry);
      if (!_gpuReported) {
        _gpuReported = true;
        assert(() {
          debugPrint('vmap: $report');
          return true;
        }());
      }
      onError?.call(report);
      notifyListeners();
    },
  );

  bool _leftOutTold = false;

  /// Tells the app once that its own layers are not drawn, where the canvas
  /// draws the map: without a word they would only be missing.
  void _tellLeftOut() {
    if (_sheet == null) return;
    final leftOut = _painter.drawsWithCanvas && customLayers.isNotEmpty;
    if (leftOut == _leftOutTold) return;
    _leftOutTold = leftOut;
    if (!leftOut) return;
    final report = VmapError(
      VmapErrorKind.gpu,
      'The canvas draws the map, so nothing in customLayers shows: models, '
      'routes, fleets and other layers of the app need Flutter GPU.',
    );
    scheduleMicrotask(() {
      if (_disposed) return;
      assert(() {
        debugPrint('vmap: $report');
        return true;
      }());
      onError?.call(report);
    });
  }

  late final StyleResources _resources = StyleResources(
    _labels,
    _network,
    onSprites: (sheet) => _labels.sheet = sheet,
    onChange: () {
      if (!_disposed) _cameIn();
    },
    onError: (e) => onError?.call(e),
  );

  void _tilesFailed(Object error, {String? source}) {
    final unanswered = switch (error) {
      TileFailure(:final unanswered) => unanswered,
      VmapError() || HttpFailure() || FormatException() => false,
      _ => true,
    };
    // Without a network every tile off the device fails, which is one thing
    // to tell.
    if (unanswered) {
      final now = _clock.elapsedMilliseconds;
      final last = _unansweredMs[source];
      _unansweredMs[source] = now;
      if (last != null && now - last < 60000) return;
    }
    onError?.call(
      error is VmapError
          ? error
          : VmapError(
              VmapErrorKind.tiles,
              error,
              source: source,
              willRetry: true,
            ),
    );
  }

  /// When a tile of each source last failed for want of an answer.
  final Map<String?, int> _unansweredMs = {};

  /// How the map fetches what it loads, fixed when the engine is made.
  @Deprecated('Use config')
  VmapNetworkOptions get network => _network;

  StyleSheet? _sheet;
  final LabelEngine _labels;

  /// The map labels as last placed, for tools that compare placement: see
  /// [LabelEngine.debugLabels].
  List<Map<String, Object?>> debugLabels() {
    final sheet = _sheet;
    return sheet == null ? const [] : _labels.debugLabels(sheet);
  }

  /// The names of places the map shows now, the most important first and at
  /// most [most]: what a screen reader says is in view. Those of [data] are
  /// not among them.
  List<String> placeNames([int most = 5]) {
    if (_sheet == null) return const [];
    final own = {
      for (final d in _data)
        for (final layer in d.layers) layer['id'],
    };
    return _labels.placeNames(most, skips: own.contains);
  }

  final List<TileSource> _sources = [];
  late final TileWorkers _tileWorkers = TileWorkers(
    _network.workers,
    shared: _resources.shared.fetch,
    script: workerScript,
  );
  final List<RasterDrawing<RasterLayer>> _rasters = [];
  final VmapStats stats = VmapStats();
  final EvalContext _context = EvalContext();

  /// The style as it was given, and as it is drawn: in the app's language.
  VmapStyle _given, _style;
  bool _framePending = false;
  bool _disposed = false;
  final Stopwatch _clock = Stopwatch()..start();

  /// Whether the map is drawn as a globe at some zoom: the style asks for
  /// one, and the GPU draws it, as the canvas only knows the flat map.
  bool get drawsGlobe {
    final sheet = _sheet, gpu = _renderer;
    return sheet != null &&
        sheet.projection.isGlobe &&
        gpu != null &&
        (gpu.loading || gpu.supports(sheet));
  }

  /// Whether the last frame painted anything that moves with the map on
  /// Flutter's canvas.
  bool get paintsMapOnCanvas => _painter.mapOnCanvas;

  /// What keeps the map from showing, if anything: a style that could not
  /// be loaded, or a source whose tiles cannot be read at all.
  VmapError? get error {
    if (_styleError != null) return _styleError;
    for (final s in _sources) {
      if (s.pool.startError case final e?) {
        final told = _sourceError;
        return told != null && identical(told.cause, e)
            ? told
            : _sourceError = _startError(s.def, e);
      }
    }
    return null;
  }

  /// What [error] last told of a source, given again while it lasts.
  VmapError? _sourceError;

  static VmapError _startError(VectorSource source, Object error) => VmapError(
    VmapErrorKind.tiles,
    error,
    url: switch (source) {
      TiledSource(:final tileJsonUrl, :final tiles) => tileJsonUrl ?? tiles,
      GeoJsonSource(:final data) => data is String ? data : null,
    },
    source: source.name,
    willRetry: switch (source) {
      GeoJsonSource(:final data) => data is String,
      _ => true,
    },
  );

  VmapError? _styleError;

  /// Told of everything that could not be loaded or drawn: the style, a
  /// tile, the sprite sheet, fonts, or the GPU. The map keeps trying where
  /// trying again can help; this is for the app to log or show.
  void Function(VmapError error)? onError;

  /// Asks again at once for a style or a source that could not be loaded,
  /// rather than after the rest the map takes. A map with no [error] stays
  /// as it is.
  void retry() {
    if (_disposed) return;
    if (_styleError != null) {
      _loadStyle();
      notifyListeners();
      return;
    }
    final failed = [
      for (final s in _sources)
        if (s.pool.startError != null) s,
    ];
    if (failed.isEmpty) return;
    for (final s in failed) {
      _sources.remove(s);
      s.dispose();
    }
    if ((_base, _drawn) case (final base?, final drawn?)) {
      _apply(base, drawn, keepLabels: true);
    }
  }

  /// Loads the style and every tile again, from the cache where it has them.
  void reload() {
    for (final s in _sources) {
      s.dispose();
    }
    _sources.clear();
    for (final r in _rasters) {
      r.close();
    }
    _rasters.clear();
    _ground.use(null);
    _labels.clear();
    _sheet = _compiled = null;
    _rasterKey = null;
    _resources.forgetSprites();
    _tileWorkers.forget();
    _loadStyle();
  }

  /// Deletes what this map keeps in the cache directory, then loads it again
  /// from the network. Other files in the directory are left alone.
  Future<void> clearCache() async {
    final directory = _network.cacheDirectory;
    if (directory != null) {
      await deleteCached(directory, DiskCache.mine.hasMatch);
    }
    if (_disposed) return;
    _resources.forgetFetched();
    reload();
  }

  /// Fetches into the cache directory every tile the style draws inside
  /// [bounds] at zooms [minZoom] to [maxZoom], so that part of the map
  /// shows without a network. Call it once the style has loaded.
  /// [onProgress] is told how many tiles are dealt with out of how many,
  /// and the download stops early once [cancelled] answers true.
  ///
  /// The number of tiles grows fourfold with each zoom: check
  /// [VmapDownload.tiles] of a small range before asking for a large one,
  /// and the terms of the tile server before downloading in bulk.
  @Deprecated('Use VmapOffline, which needs no map and keeps terrain too')
  Future<VmapDownload> downloadRegion(
    VmapBounds bounds, {
    required double minZoom,
    required double maxZoom,
    void Function(int done, int total)? onProgress,
    bool Function()? cancelled,
  }) async {
    if (!hasFiles || _network.cacheDirectory == null) {
      throw StateError('A region is downloaded into a cache directory');
    }
    return downloadTiles(
      pools: [for (final s in _sources) s.pool],
      rasters: _rasters.whereType<TileDrawing>(),
      west: bounds.southWest.longitude,
      south: bounds.southWest.latitude,
      east: bounds.northEast.longitude,
      north: bounds.northEast.latitude,
      minZoom: minZoom + 1,
      maxZoom: maxZoom + 1,
      onProgress: onProgress,
      cancelled: cancelled,
    );
  }

  /// The style drawn. Setting it loads the new one, or only makes its edits
  /// when nothing else about it is new.
  VmapStyle get style => _given;
  set style(VmapStyle value) => _follow(style: value);

  /// The app's language, which the built in style writes names in when its
  /// [VmapStyle.languages] are null. A map widget drawing with this engine
  /// gives it the one around it.
  ui.Locale? get locale => _locale;
  ui.Locale? _locale;
  set locale(ui.Locale? value) {
    if (value == _locale) return;
    _locale = value;
    _follow();
  }

  /// The credit the style's sources ask for, from the style and from
  /// their TileJSON, once each has been read.
  List<String> get attributions => {
    ...?_sheet?.attributions,
    for (final s in _sources) ?s.pool.attribution,
    for (final r in _rasters.whereType<TileDrawing>()) ?r.attribution,
  }.toList();

  /// Whether the style has loaded and compiled.
  bool get styleLoaded => _sheet != null;

  /// The style's background colour, once the style has loaded.
  ui.Color? get backgroundColor {
    final sheet = _sheet;
    if (sheet == null) return null;
    final color = Rgba.of(sheet.background(_context));
    return color == null ? null : ui.Color(color.toArgb());
  }

  /// Whether the background is dark, and what lies over the map light.
  @internal
  bool get darkBackground {
    final color = backgroundColor;
    if (color != _darkOf) {
      _darkOf = color;
      _dark = color != null && color.computeLuminance() < 0.2;
    }
    return _dark;
  }

  ui.Color? _darkOf;
  bool _dark = false;

  /// Uses the style right away when it is at hand. One named by address is
  /// drawn from the copy kept from the last run while the current one
  /// downloads. One that fails is asked for again after a rest.
  Future<void> _loadStyle() {
    final wanted = _style;
    _styleLoad.cancel();
    final cancel = _styleLoad = Cancel();
    final retry = RetryTimer();
    cancel.onCancel(retry.stop);
    _styleError = null;
    Future<void> load() => loadStyle(
      wanted,
      _network,
      ready: _styleGlyphs ? Future<void>.value() : _fontsLoaded,
      cancel: cancel,
      use: (document) async {
        final ahead = config.rendering.styleInSteps
            ? await _compileInSteps(document, _style, cancel)
            : null;
        if (cancel.cancelled) return;
        _styleError = null;
        _apply(document, _style, loaded: true, ahead: ahead);
      },
      onError: (e, {required drawn}) {
        if (!drawn) {
          _styleError = e;
          if (e.willRetry) retry.later(load);
        }
        onError?.call(e);
        notifyListeners();
      },
    );
    return load();
  }

  /// The longest a style that is compiled in steps holds up a frame, but for
  /// a single layer that takes longer.
  static const int _stepMicros = 2000;

  /// Compiles [base] with what the app adds to it, a few layers at a time
  /// with room for frames between them. Null once [cancel] calls it off.
  Future<_Compiled?> _compileInSteps(
    Map<String, Object?> base,
    VmapStyle from,
    Cancel cancel,
  ) async {
    await Future<void>.delayed(Duration.zero);
    if (cancel.cancelled) return null;
    final document = _document(derefLayers(base), from);
    final compiler = StyleCompiler(
      document,
      nameKeys: from.names,
      zoomOffset: from.zoomOffset,
    );
    final clock = Stopwatch()..start();
    for (final _ in compiler.steps()) {
      if (clock.elapsedMicroseconds < _stepMicros) continue;
      await Future<void>.delayed(Duration.zero);
      if (cancel.cancelled) return null;
      clock.reset();
    }
    return _Compiled(compiler.sheet, document, from);
  }

  /// Calls off the style being loaded, and asking again for it.
  Cancel _styleLoad = Cancel();

  int _stylesLoaded = 0;

  /// The document of the style in use, as it was loaded, and the style it
  /// is of: the one before [style] until that has loaded.
  Map<String, Object?>? _base;
  VmapStyle? _drawn;

  /// Whether what the app adds or edits has changed since that was drawn.
  bool _touched = false;

  /// The app's own sources and layers, drawn with the style.
  List<VmapData> get data => _data;
  List<VmapData> _data;
  set data(List<VmapData> value) => _follow(data: value);

  /// Sources and layers of the app's own, drawn under [data].
  @Deprecated('Use data')
  VmapOverlay? get overlay => _overlay;
  VmapOverlay? _overlay;
  set overlay(VmapOverlay? value) => _follow(overlay: value, overlaid: true);

  /// Changes made to single layers, before those of [style].
  @Deprecated('Use the edits of VmapStyle')
  List<VmapStyleEdit> get edits => _edits;
  List<VmapStyleEdit> _edits;
  set edits(List<VmapStyleEdit> value) => _follow(edits: value);

  List<VmapData> get _added => [?_overlay, ..._data];

  /// Takes what is given of the style and what is added to it, and draws
  /// the outcome at once, compiled once.
  void _follow({
    VmapStyle? style,
    List<VmapData>? data,
    VmapOverlay? overlay,
    List<VmapStyleEdit>? edits,
    bool overlaid = false,
  }) {
    _given = style ?? _given;
    style = _given.inApp(nameLanguages(_locale));
    data ??= _data;
    edits ??= _edits;
    if (!overlaid) overlay = _overlay;
    final another = !style.sameBase(_style);
    final added = overlay != _overlay || !_draw(data, _data);
    final edited =
        !another && !VmapStyleEdit.same(style.edits, _style.edits) ||
        !VmapStyleEdit.same(edits, _edits);
    if (!another && !added && !edited) {
      _data = List.unmodifiable(data);
      _useStates();
      return;
    }
    final base = _base, drawn = _drawn;
    // The style drawn, asked for again before another had loaded.
    final back = another && drawn != null && style.sameBase(drawn);
    if (back) {
      _styleLoad.cancel();
      _styleError = null;
    }
    final before = base == null ? null : _document(base, drawn!);
    _style = style;
    _data = List.unmodifiable(data);
    _overlay = overlay;
    _edits = List.unmodifiable(edits);
    _touched = _touched || added || edited;
    if (added) {
      _useImages();
      _keepSources();
    }
    _useStates();
    // A style at hand is applied, with all this, before the next frame.
    if (base != null && (back || !(another && style.url == null))) {
      final from = style.sameBase(drawn!) ? style : drawn;
      if (added || edited || back) {
        _apply(
          base,
          from,
          keepLabels: jsonEquals(
            _placedSymbols(_document(base, from)),
            _placedSymbols(before!),
          ),
        );
      }
    }
    if (another && !back) _loadStyle();
  }

  /// Whether [data] draws what [before] did.
  static bool _draw(List<VmapData> data, List<VmapData> before) {
    var same = data.length == before.length;
    for (var i = 0; i < math.min(data.length, before.length); i++) {
      data[i].follows(before[i]);
      same = same && data[i].draws(before[i]);
    }
    return same;
  }

  /// The sources of [_added], each one that says what it did before the same
  /// object as before, which is how a source is known to be unchanged.
  Map<String, Object?> _addedSources = const {};

  void _keepSources() => _addedSources = {
    for (final d in _added)
      for (final MapEntry(key: name, value: source) in d.sources.entries)
        name: jsonEquals(source, _addedSources[name])
            ? _addedSources[name]
            : source,
  };

  void _useImages() =>
      _resources.useImages({for (final d in _added) ...d.images});

  /// The document drawn: [base], of the style [from], with what the app
  /// adds and changes.
  Map<String, Object?> _document(Map<String, Object?> base, VmapStyle from) =>
      VmapStyleEdit.applyAll([
        ..._edits,
        ...from.edits,
      ], addData(from.onHills(base), _added, sources: _addedSources));

  /// The symbol layers of [document], all but their paint: what decides
  /// where labels are placed, which a change of paint keeps.
  static List<Object?> _placedSymbols(Map<String, Object?> document) => [
    for (final layer in (document['layers'] as List?) ?? const [])
      if (layer case {'type': 'symbol'})
        {
          for (final e in layer.entries)
            if (e.key != 'paint') e.key: e.value,
        },
  ];

  /// What was wrong with the app's data and edits when last looked at, so
  /// each mistake is told of once while it lasts.
  Set<String> _problems = const {};

  void _tellProblems() {
    final base = _base;
    if (base == null || !_style.sameBase(_drawn!)) return;
    final found = <String>{};
    for (final problem in styleProblems(base, _added, [
      ..._edits,
      ..._style.edits,
    ])) {
      final text = '$problem';
      if (!found.add(text) || _problems.contains(text)) continue;
      assert(() {
        debugPrint('vmap: $problem');
        return true;
      }());
      scheduleMicrotask(() {
        if (!_disposed) onError?.call(problem);
      });
    }
    _problems = found;
  }

  final PaintTransitions _transitions = PaintTransitions();

  /// Whether colours pass over from the style before.
  @visibleForTesting
  bool get debugTransitions => _transitions.isNotEmpty;

  /// Draws with [base] from now on. One compiled [ahead] is taken as it is,
  /// unless what the app adds to it has changed since.
  void _apply(
    Map<String, Object?> base,
    VmapStyle from, {
    bool keepLabels = false,
    bool loaded = false,
    _Compiled? ahead,
  }) {
    base = derefLayers(base);
    final renamed =
        !_touched &&
        _sheet != null &&
        _drawn != null &&
        from.url == null &&
        from.sameButNames(_drawn!);
    _touched = false;
    _base = base;
    _drawn = from;
    _tellProblems();
    final plain = _document(base, from);
    final ready = ahead?.refilled(plain, from);
    // Colours that pass over would have all of it compiled again, at once.
    final document = ready != null
        ? _transitions.skip(plain)
        : _transitions.apply(plain, _clock.elapsedMilliseconds.toDouble());
    final sheet =
        ready ??
        _compiled?.refilled(document, from) ??
        StyleSheet.compile(
          document,
          nameKeys: from.names,
          zoomOffset: from.zoomOffset,
        );
    _compiled = _Compiled(sheet, document, from);
    _resources.useGlyphRanges(_styleGlyphs ? sheet.glyphs : null);
    final sameShape = _sheet != null && _sheet!.shape == sheet.shape;
    final renamedSources = renamed ? sheet.renamedFrom(_sheet!) : null;
    final rasterKey = [for (final r in sheet.rasters) r.signature].join('\n');
    final keepRasters = _sheet != null && rasterKey == _rasterKey;
    _rasterKey = rasterKey;
    _sheet = sheet;
    reconcileRasters(
      _rasters,
      sheet.rasters,
      keep: keepRasters,
      make: (layer) => RasterDrawing.of(
        layer,
        config: _network,
        onLoaded: _requestFrame,
        onError: _tilesFailed,
      ),
    );
    _ground.use(sheet.terrain);
    _resources.useSprites(sheet.spriteSheets);
    _painter.resize(sheet.layers.length);
    _labels
      ..symbols = sheet.symbols
      ..zoomOffset = sheet.zoomOffset;
    if (renamedSources == null && !(keepLabels && sameShape)) {
      _labels.clear();
    } else {
      _labels.restyle();
    }
    final next = reconcileSources(
      _sources,
      sheet.sources,
      keep: sameShape,
      renamed: renamedSources,
      make: (i) {
        final def = sheet.sources[i];
        late final TileSource made;
        final pool = TilePool(
          _network,
          style: document,
          nameKeys: from.names,
          sheet: sheet,
          source: i,
          onLoaded: (id, built) => _onLoaded(made, id, built),
          onRelabeled: (id, built) => _onRelabeled(made, id, built),
          onBuildings: (id, built) => _onBuildings(made, id, built),
          onFailed: (id, failure) {
            made.retries.fail(
              id,
              _clock.elapsedMilliseconds,
              corrupt: failure.corrupt,
            );
            _tilesFailed(failure, source: def.name);
          },
          onStartFailed: (e) {
            _tilesFailed(_startError(def, e));
            if (!_disposed) notifyListeners();
          },
          workers: _tileWorkers,
          fonts: _resources.fontBytes,
          families: _resources.families,
          gpu: _renderer != null,
        );
        if (sheet.stateBuiltSources.contains(i) &&
            _states.of(def.name) != null) {
          pool.useStates(_states.pairs(def.name));
        }
        return made = TileSource(def, pool);
      },
    );
    _sources
      ..clear()
      ..addAll(next);
    if (loaded) _stylesLoaded++;
    notifyListeners();
  }

  String? _rasterKey;

  /// [_sheet], and what it was compiled from.
  _Compiled? _compiled;

  late final RaisedGround _ground = RaisedGround(
    _network,
    onLoaded: _requestFrame,
    onError: _tilesFailed,
  );

  /// Over raised ground, the height in metres the map's middle stands at,
  /// as MapLibre's center elevation with centerClampedToGround off; null
  /// keeps it on the ground under it.
  double? get centerElevation => _ground.centerElevation;
  set centerElevation(double? value) {
    if (value == _ground.centerElevation) return;
    _ground.centerElevation = value;
    _requestFrame();
  }

  /// The app's own layers, drawn by the GPU renderer in the map's own pass.
  /// Where the canvas draws the map they are missing, and [onError] is told
  /// so with a [VmapErrorKind.gpu] error.
  List<VmapCustomLayer> get customLayers => _painter.customLayers;
  set customLayers(List<VmapCustomLayer> value) =>
      _painter.customLayers = value;

  /// Markers the app draws above the map. Map labels keep clear of each
  /// one, and a marker's name is placed beside it ahead of every map label;
  /// when there is no room the name hides and the marker stays.
  List<VmapMarker> get markers => _markers;
  List<VmapMarker> _markers = const [];
  set markers(List<VmapMarker> value) {
    if (_disposed || sameMarkerRooms(value, _markers)) return;
    _markers = List.unmodifiable(value);
    final areas = <LabelObstacle>[];
    _markerLabels.clear();
    for (var i = 0; i < value.length; i++) {
      final m = value[i];
      final LabelObstacle area = (
        x: worldX(m.point.longitude),
        y: worldY(m.point.latitude),
        width: m.width,
        height: m.height,
        shiftX: (m.alignment?.x ?? 0) * m.width / 2,
        shiftY: (m.alignment?.y ?? 0) * m.height / 2,
      );
      areas.add(area);
      final name = m.name;
      if (name == null || name.isEmpty) continue;
      _markerLabels.add(MarkerName(i, name, area));
    }
    _labels.obstacles = areas;
    notifyListeners();
  }

  final List<LabelCandidate> _markerLabels = [];

  final FeatureStates _states = FeatureStates();

  /// State given to single features, read by the style's paint properties
  /// with `['feature-state', name]`. Changing it repaints, and builds again
  /// only the tiles of a source whose buildings' height, base or colour
  /// read it.
  List<VmapFeatureState> get featureStates => _featureStates;
  List<VmapFeatureState> _featureStates = const [];
  set featureStates(List<VmapFeatureState> value) {
    if (listEquals(value, _featureStates)) return;
    _featureStates = List.unmodifiable(value);
    for (final s in value) {
      if (s.id != null || !_idless.add(s.source)) continue;
      final error = VmapError(
        VmapErrorKind.style,
        'State was given to a feature without an id, which nothing tells from '
        'the others: give the features ids, or name the property that is one '
        "with the source's promoteId",
        source: s.source,
      );
      scheduleMicrotask(() {
        if (!_disposed) onError?.call(error);
      });
    }
    _useStates();
  }

  /// The sources already told of for a state that names no feature.
  final Set<String> _idless = {};

  /// Takes the states the app gave, those of its data the last word.
  void _useStates() {
    final changed = _states.replace([
      ..._featureStates,
      for (final d in _data) ...d.featureStates,
    ]);
    if (changed.isEmpty) return;
    for (final i in _sheet?.stateBuiltSources ?? const <int>{}) {
      final source = _sources[i];
      final name = source.def.name;
      if (!changed.contains(name)) continue;
      source.pool.useStates(_states.pairs(name));
      source.rebuildAll();
    }
    _labels.restyle();
    notifyListeners();
  }

  /// Pins drawn in place of the style's icons for places of interest. Null
  /// draws the style's own icons.
  VmapPins? get pins => _labels.pins;
  set pins(VmapPins? value) {
    if (value == _labels.pins) return;
    _labels.pins = value;
    notifyListeners();
  }

  /// Draws the collision box of every label weighed for placement, as
  /// MapLibre's `showCollisionBoxes`: blue where it was placed, red where
  /// it ran into another.
  bool get showCollisionBoxes => _labels.showCollisionBoxes;
  set showCollisionBoxes(bool value) {
    if (value == _labels.showCollisionBoxes) return;
    _labels.showCollisionBoxes = value;
    notifyListeners();
  }

  /// Lets go of what is not on screen: tiles out of view, label images not
  /// drawn, and the renderer's memory for them. Call it when the system is
  /// short of memory; what comes back into view is loaded again.
  void trimMemory() {
    for (final s in _sources) {
      s.evict(0, _painter.frame);
    }
    for (final r in _rasters) {
      r.trimMemory();
    }
    _ground.tiles?.trimMemory();
    _labels.trimMemory();
    _renderer?.trimMemory();
  }

  /// Draws every label again. Call it when a font has finished loading: a
  /// label drawn before that keeps the boxes it was drawn with.
  void fontsChanged() {
    _labels.fontsChanged();
    notifyListeners();
  }

  /// The fonts of labels, their scale, and the look of markers' names.
  VmapTextStyle get textStyle => _labels.text;
  set textStyle(VmapTextStyle value) {
    if (value == _labels.text) return;
    _labels
      ..text = value
      ..clear();
    notifyListeners();
  }

  /// The same as [textStyle].
  @Deprecated('Use textStyle')
  VmapTextStyle get text => textStyle;
  set text(VmapTextStyle value) => textStyle = value;

  void _onLoaded(TileSource from, TileId id, BuiltTile built) {
    if (_disposed || !_sources.contains(from)) return;
    from.put(LoadedTile(id, built, _sheet!)..usedFrame = _painter.frame);
    from.retries.loaded(id);
    _labels.expect(built.labels);
    _cameIn();
  }

  void _onBuildings(TileSource from, TileId id, BuiltTile built) {
    if (_disposed || !_sources.contains(from)) return;
    from.raise(id, built.extrusions);
    notifyListeners();
  }

  void _onRelabeled(TileSource from, TileId id, BuiltTile built) {
    if (_disposed || !_sources.contains(from)) return;
    final tile = from.tiles[id];
    if (tile == null) return;
    tile.replaceLabels(built.labels);
    _labels.expect(built.labels);
    _cameIn();
  }

  /// Draws what just came. While the first picture is still short of tiles,
  /// those that come close together are drawn together: each frame takes time
  /// from the building of the rest.
  void _cameIn() {
    final now = _clock.elapsedMilliseconds;
    final wait = _painter.settled || !_sources.any((s) => s.pool.awaits)
        ? 0
        : _drewMs + _togetherMs - now;
    if (wait > 0) return _drawIn(wait);
    _drawSoon?.cancel();
    _drawSoon = null;
    _drewMs = now;
    notifyListeners();
  }

  void _drawIn(int ms) => _drawSoon ??= Timer(Duration(milliseconds: ms), () {
    _drawSoon = null;
    if (_disposed) return;
    _drewMs = _clock.elapsedMilliseconds;
    notifyListeners();
  });

  static const _togetherMs = 80;
  int _drewMs = -_togetherMs;
  Timer? _drawSoon;

  late final FeatureQueries _queries = FeatureQueries(
    () => _sources,
    () => _painter.lastCamera,
    () => _sheet,
  );

  /// What the map shows at [point]: the features the style draws within
  /// [radius] logical pixels of it, topmost first, only those of the style
  /// layers [layers] names when given, as MapLibre's
  /// `queryRenderedFeatures`. It reads the tiles again off the UI thread,
  /// so it answers a moment later.
  Future<List<VmapFeature>> featuresAt(
    LatLng point, {
    double radius = 6,
    List<String>? layers,
  }) => _queries.featuresAt(point, radius: radius, layers: layers);

  /// What the map shows inside [bounds]: the features the style draws that
  /// touch the box, topmost first, only those of the style layers [layers]
  /// names when given. It reads the tiles again off the UI
  /// thread, so it answers a moment later.
  ///
  /// A feature with an id comes once. One without, lying over the edge of a
  /// tile, comes once for each tile it is in. A box much larger than the
  /// screen is read from shallower tiles, which carry less.
  Future<List<VmapFeature>> featuresIn(
    VmapBounds bounds, {
    List<String>? layers,
  }) => _queries.featuresIn(bounds.southWest, bounds.northEast, layers: layers);

  /// The zoom at which cluster [clusterId] of the clustered GeoJSON source
  /// named [source] comes apart, for zooming in on a tapped cluster. Null
  /// when there is no such cluster.
  Future<double?> clusterExpansionZoom(String source, int clusterId) =>
      _queries.clusterExpansionZoom(source, clusterId);

  /// What cluster [clusterId] comes apart into at its expansion zoom.
  Future<List<VmapClusterMember>> clusterChildren(
    String source,
    int clusterId,
  ) => _queries.clusterChildren(source, clusterId);

  /// The points of the data inside cluster [clusterId], [limit] of them
  /// starting at [offset].
  Future<List<VmapClusterMember>> clusterLeaves(
    String source,
    int clusterId, {
    int limit = 10,
    int offset = 0,
  }) => _queries.clusterLeaves(source, clusterId, limit: limit, offset: offset);

  void _requestFrame() {
    if (_framePending || _disposed) return;
    _framePending = true;
    _frames.next(() {
      _framePending = false;
      if (!_disposed) notifyListeners();
    });
  }

  final MapFrames _frames = MapFrames();

  /// Draws one frame of the map, [size] logical pixels, as [camera] sees
  /// it. This is what a widget hosting the engine calls from its painter:
  /// `Vmap` does, and so does the flutter_map layer in `vmap_flutter_map`.
  /// [ahead] is where the camera is headed while an animation moves it, so
  /// the tiles there load on the way.
  void paint(
    ui.Canvas canvas,
    ui.Size size,
    VmapCamera camera, {
    double devicePixelRatio = 1,
    VmapCamera? ahead,
  }) => _paint(
    canvas,
    size,
    camera,
    devicePixelRatio: devicePixelRatio,
    ahead: ahead,
  );

  void _paint(
    ui.Canvas canvas,
    ui.Size size,
    VmapCamera camera, {
    required double devicePixelRatio,
    VmapCamera? ahead,
    FramePlanes? planes,
  }) {
    if (size.isEmpty) return;
    _forecast.see(camera, _clock.elapsedMicroseconds);
    final soon = _forecast.after(_tileLead, target: ahead);
    final view = camera.view(size.width, size.height);
    final center = view.center;
    final screen = view.screenCenter;
    _painter.paint(
      canvas,
      MapFrame(
        zoom: view.zoom + 1,
        origin: ui.Offset(center.x - screen.x, center.y - screen.y),
        size: size,
        rotation: camera.bearing * math.pi / 180,
        devicePixelRatio: devicePixelRatio,
        view: view,
        ahead: ahead?.view(size.width, size.height),
        soon: soon?.view(size.width, size.height),
      ),
      _sheet,
      labelsVisible: _labelOptions.visible,
      planes: planes,
    );
    _tellLeftOut();
  }

  final CameraForecast _forecast = CameraForecast();

  /// Seconds from asking for a tile to having it, as the slowest source
  /// has lately taken: how far ahead the view to load for is.
  double get _tileLead {
    var slowest = 0.0;
    for (final s in _sources) {
      slowest = math.max(slowest, s.pool.latencyMs);
    }
    return slowest.clamp(150.0, 700.0) / 1000;
  }

  Timer? _frameLater;

  void _requestFrameLater() {
    if (_disposed) return;
    _frameLater ??= Timer(const Duration(seconds: 3), () {
      _frameLater = null;
      if (_sources.any((s) => s.retrying || s.lowering)) notifyListeners();
    });
  }

  late final FramePainter _painter = FramePainter(
    sources: _sources,
    rasters: _rasters,
    labels: _labels,
    markerLabels: _markerLabels,
    ground: _ground,
    resources: _resources,
    states: _states,
    transitions: _transitions,
    context: _context,
    clock: _clock,
    stats: stats,
    gpu: _renderer,
    maxCachedTiles: config.rendering.maxCachedTiles,
    host: _Host(this),
    farBuildings: config.rendering.farBuildings,
    keepOverview: config.rendering.keepOverview,
    tileFadeMs: config.rendering.tileFade.inMilliseconds,
  );

  /// Whether a paint transition is still running. Once all have ended the
  /// plain values take over, after this frame.
  bool _transitionsRunning() {
    if (_transitions.isEmpty) return false;
    if (!_transitions.allOver(_clock.elapsedMilliseconds.toDouble())) {
      return true;
    }
    _transitions.clear();
    scheduleMicrotask(() {
      final base = _base;
      if (base != null && !_disposed) _apply(base, _drawn!, keepLabels: true);
    });
    return false;
  }

  @override
  void dispose() {
    _disposed = true;
    _styleLoad.cancel();
    _frameLater?.cancel();
    _drawSoon?.cancel();
    for (final s in _sources) {
      s.dispose();
    }
    _sources.clear();
    // Before the workers, one of which draws the glyphs.
    _labels
      ..clear()
      ..glyphs.disposePages();
    _tileWorkers.close();
    _painter.dispose();
    _renderer?.dispose();
    _resources.dispose();
    for (final r in _rasters) {
      r.close();
    }
    _ground.close();
    super.dispose();
  }
}

class _Host implements FrameHost {
  _Host(this._engine);

  final VmapEngine _engine;

  @override
  void requestFrame() => _engine._requestFrame();

  @override
  void requestFrameLater() => _engine._requestFrameLater();

  @override
  void requestFrameSoon() => _engine._drawIn(LabelEngine.loadingIntervalMs);

  @override
  bool get transitionsRunning => _engine._transitionsRunning();
}

/// What the `Vmap` widget needs to know of a load; not part of the public
/// API.
extension VmapEngineLoads on VmapEngine {
  /// How many styles have loaded, each counted once it is applied.
  int get stylesLoaded => _stylesLoaded;
}

/// What drives the map's fades and placements, for benchmarks: one that waits
/// for a slow GPU stops it meanwhile, so the map does the work of a frame
/// at the screen's rate.
extension VmapEngineClock on VmapEngine {
  Stopwatch get clock => _clock;
}

/// The ground as the last frame drew it, for what stands on it above the
/// map: markers, and places read off the screen.
extension VmapEngineGround on VmapEngine {
  /// What [camera] sees of a map [size] large: on the globe where the style
  /// draws one, and over the hills where it raises them.
  GroundView groundOf(VmapCamera camera, ui.Size size) {
    var view = camera.view(size.width, size.height);
    final sheet = _sheet;
    if (sheet == null || !_painter.current.drawsIn3d) return GroundView(view);
    final globeness = globenessAt(camera.zoom);
    if (globeness > 0) {
      view = view.withGlobe(globeness, ownEdge: sheet.look != null);
    }
    final terrain = _ground.terrain;
    if (terrain == null) return GroundView(view);
    final perMetre = perMetreAt(view), zoom = view.zoom.floor();
    if (globeness > 0) {
      view = view.withGround(terrain.centre, 0, _ground.highest);
    }
    return GroundView(view, (wx, wy) => terrain.at(wx, wy, zoom) * perMetre);
  }

  /// How much of a globe the map is at [zoom].
  double globenessAt(double zoom) => switch (_sheet) {
    final sheet? when drawsGlobe => sheet.projection.globeAt(
      zoom + sheet.zoomOffset,
    ),
    _ => 0,
  };

  /// Keeps the height the map's middle stands at while [value], or lets it
  /// follow the ground.
  set holdsGround(bool value) => _ground.held = value;

  /// [camera] looking from where it is to where its line of sight meets the
  /// ground, after the ground was held: the picture stays as it is.
  VmapCamera onGround(VmapCamera camera, ui.Size size) {
    if (_ground.terrain == null) return camera;
    final ground = groundOf(camera, size), view = ground.view;
    final (:x, :y) = view.screenCenter;
    final at = ground.toGround(ui.Offset(x, y));
    if (at == null) return camera;
    final height = ground.heightAt(at.x, at.y);
    if (height.abs() < 0.01) return camera;
    ground.toScreen(at.x, at.y);
    final far = view.outDepth;
    if (far < 0.05) return camera;
    _ground.lift(height / perMetreAt(view));
    final (from, to) = (latitudeAt(view.centerY), latitudeAt(at.y));
    return cameraMovedTo(
      camera,
      at.x,
      at.y,
      zoom:
          camera.zoom -
          math.log(far) / math.ln2 +
          view.globeness * Globe.zoomAdjustment(from, to),
    );
  }
}

/// Drawing a frame as planes, for the `Vmap` widget on the web.
extension VmapEnginePlanes on VmapEngine {
  /// The frames the map moves in.
  MapFrames get frames => _frames;

  /// Draws one frame as [paint] does, into [planes]: the canvas's pictures
  /// with the GPU's images handed over between them as page elements.
  void paintPlanes(
    FramePlanes planes,
    ui.Size size,
    VmapCamera camera, {
    double devicePixelRatio = 1,
    VmapCamera? ahead,
  }) {
    _paint(
      planes.begin(),
      size,
      camera,
      devicePixelRatio: devicePixelRatio,
      ahead: ahead,
      planes: planes,
    );
    planes.end();
  }
}

/// A [sheet] and what it was compiled from: [document], with the names and
/// zooms of a style read as [_names] and [_zoomOffset] say.
class _Compiled {
  _Compiled(this.sheet, this.document, VmapStyle from)
    : _names = from.names,
      _zoomOffset = from.zoomOffset;

  final StyleSheet sheet;
  final Map<String, Object?> document;
  final List<String>? _names;
  final double _zoomOffset;

  /// The sheet of [after] in the style [from], when only the data in its
  /// sources is different.
  StyleSheet? refilled(Map<String, Object?> after, VmapStyle from) =>
      from.zoomOffset == _zoomOffset && listEquals(from.names, _names)
      ? sheet.refilled(document, after)
      : null;
}
