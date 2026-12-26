import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:latlong2/latlong.dart';

import '../engine.dart';
import '../engine_options.dart';
import '../errors.dart';
import '../gestures/gesture_options.dart';
import '../gestures/gesture_target.dart';
import '../gestures/map_gestures.dart';
import '../text/glyphs/vmap_font.dart';
import '../camera/bounds.dart';
import '../camera/limits.dart';
import '../camera/map_camera.dart';
import 'engine_owner.dart';
import 'marker.dart';
import '../options.dart';
import '../style/data.dart';
import '../render/custom_layer.dart';
import '../style/pins.dart';
import '../tiles/query.dart';
import '../style/style.dart';
import '../labels/text_style.dart';
import 'map_painter.dart';
import 'markers.dart';
import 'map_showing.dart';
import 'page_plane.dart' show mapShowing;
import 'planes_view.dart';
import 'vmap_controller.dart';

/// A map of any MapLibre style, drawn by vmap.
///
/// One finger pans; two pinch, turn, and tilt when dragged up or down
/// together; a double tap zooms in and a two finger tap out; a double tap
/// held and dragged zooms. A mouse wheel zooms, a double click zooms in and
/// a shift double click out, a right or control drag turns and tilts, and a
/// shift drag zooms to its box. Two fingers on a trackpad slide the map, a
/// pinch zooms and a twist turns it. With focus the arrow keys pan, `+` and
/// `-` zoom, two levels with shift, and shift with the arrows turns and
/// tilts. [gestures] switches each of them off, by MapLibre GL JS's
/// handler names. Released gestures and interrupted animations keep their
/// speed and slow down naturally.
class Vmap extends StatefulWidget {
  /// A map of [style], at [initialCamera] or over [initialBounds], unless
  /// [controller] is somewhere already.
  const Vmap({
    this.controller,
    this.initialCamera = const VmapCamera(center: LatLng(0, 0), zoom: 1),
    this.initialBounds,
    this.initialPadding = const EdgeInsets.all(32),
    this.style = VmapStyle.light,
    this.data = const [],
    this.featureStates = const [],
    this.markers = const [],
    this.customLayers = const [],
    this.pins,
    this.textStyle = const VmapTextStyle(),
    this.labels = const VmapLabelOptions(),
    this.limits = const VmapLimits(),
    this.gestures = const VmapGestureOptions(),
    this.config = const VmapConfig(),
    this.engine,
    this.attribution = true,
    this.statusBuilder,
    this.onTap,
    this.onFeatureTap,
    this.tappableLayers,
    this.onLongPress,
    this.onCameraMoveStarted,
    this.onCameraMove,
    this.onCameraIdle,
    this.onStyleLoaded,
    this.onIdle,
    this.onError,
    this.semanticLabel = 'Map',
    @Deprecated('Use data: [VmapData.json(...)]') this.overlay,
    @Deprecated('Use the edits of VmapStyle') this.styleEdits = const [],
    @Deprecated('Use config: VmapConfig(...)') this.network,
    @Deprecated('Use config: VmapConfig(rendering: ...)') this.rendering,
    @Deprecated('Use config: VmapConfig(fonts: ...)') this.fonts,
    @Deprecated('Use limits: VmapLimits(...)') this.minZoom,
    @Deprecated('Use limits: VmapLimits(...)') this.maxZoom,
    @Deprecated('Use limits: VmapLimits(...)') this.maxPitch,
    @Deprecated('Use statusBuilder') this.loadingBuilder,
    super.key,
  });

  /// Moves the map from code and reads where it looks. The map makes its
  /// own when none is given.
  final VmapController? controller;

  /// Where the map opens. A [controller] made with a camera, or moved before
  /// the map is built, opens where that is instead.
  final VmapCamera initialCamera;

  /// The area the map opens on, in place of [initialCamera].
  final VmapBounds? initialBounds;

  /// The room left around [initialBounds], for the markers at its edge.
  final EdgeInsets initialPadding;

  /// The style to draw: one of MapLibre's, by address or as JSON, or the
  /// built in one, which needs no key.
  final VmapStyle style;

  /// The app's own data on the map: routes, points, areas, and what a tap on
  /// them does.
  final List<VmapData> data;

  /// State for single features, which the style reads with
  /// `['feature-state', name]`: the way to highlight what was tapped.
  final List<VmapFeatureState> featureStates;

  /// Widgets drawn above the map at places. Map labels keep clear of them.
  final List<VmapMarker> markers;

  /// Layers the app draws itself with Flutter GPU, among the map's own: see
  /// `package:vmap/custom_layer.dart`. Keep each in a `State`, as the map
  /// knows it by identity.
  final List<VmapCustomLayer> customLayers;

  /// Draws places of interest as round pins instead of the style's icons.
  final VmapPins? pins;

  /// The fonts of labels, their scale, and the look of markers' names.
  final VmapTextStyle textStyle;

  /// Which labels are written and how they are placed.
  final VmapLabelOptions labels;

  /// Where the camera may go, by a gesture or from code.
  final VmapLimits limits;

  /// What the map is made with: its cache, headers, renderer and fonts.
  /// Another config makes the map start afresh; all else here changes on
  /// the live map.
  final VmapConfig config;

  /// Draws with an engine the app made and owns, to keep loaded tiles
  /// across pages or share them. The parameters above that configure an
  /// engine are then ignored: set them on this one. It is still given
  /// [markers], for as long as this map has any.
  final VmapEngine? engine;

  /// Which gestures, mouse moves and keys move the map.
  /// [VmapGestureOptions.none] leaves it to [controller]; taps are still
  /// reported.
  final VmapGestureOptions gestures;

  /// Shows the credit the style's sources ask for in a corner, as their
  /// terms require. Off, the app must show it some other way: see
  /// [VmapEngine.attributions].
  final bool attribution;

  /// Builds what covers the map while it has nothing to show: as it loads,
  /// and when a style or a source cannot be had. The status says which, and
  /// [VmapController.retry] asks again at once. Null builds nothing.
  final Widget? Function(BuildContext context, VmapStatus status)?
  statusBuilder;

  /// Called with the place tapped, unless [data] took the tap.
  /// [VmapController.featuresAt] tells what the style draws there.
  final void Function(LatLng point)? onTap;

  /// Called with the topmost feature under a tap, when there is one: a
  /// road, a place, a building, unless [data] took the tap. It reads the
  /// tiles off the UI thread, so it comes a moment after [onTap].
  final void Function(VmapFeature feature, LatLng point)? onFeatureTap;

  /// The ids of the style layers [onFeatureTap] reports features of, as
  /// MapLibre's `map.on('click', layerId)`; every layer when null.
  final List<String>? tappableLayers;

  /// Called with the place a finger was held on.
  final void Function(LatLng point)? onLongPress;

  /// Called when the camera starts to move, and when the user takes over
  /// from the app or the other way round, before [onCameraMove]. Opening on
  /// an area and keeping to the limits at a new size are nobody's move.
  final void Function(VmapMoveReason reason)? onCameraMoveStarted;

  /// Called as the camera moves, by a gesture or from code.
  final void Function(VmapCamera camera)? onCameraMove;

  /// Called once the camera comes to rest after moving.
  final void Function(VmapCamera camera)? onCameraIdle;

  /// Called each time a style has loaded and is drawn.
  final VoidCallback? onStyleLoaded;

  /// Called when the map has drawn everything in view and has nothing left
  /// to load or animate.
  final VoidCallback? onIdle;

  /// Told of everything the map could not load or draw. Only for the map's
  /// own engine; an app's [engine] reports to its own `onError`.
  final void Function(VmapError error)? onError;

  /// What screen readers announce for the map.
  final String semanticLabel;

  /// Sources and layers of the app's own, drawn under [data].
  @Deprecated('Use data: [VmapData.json(...)]')
  final VmapOverlay? overlay;

  /// Changes to single layers, made before those of [style].
  @Deprecated('Use the edits of VmapStyle')
  final List<VmapStyleEdit> styleEdits;

  /// How the map fetches and keeps what it loads.
  @Deprecated('Use config: VmapConfig(...)')
  final VmapNetworkOptions? network;

  /// What draws the map.
  @Deprecated('Use config: VmapConfig(rendering: ...)')
  final VmapRenderOptions? rendering;

  /// Fonts labels may be shaped with, beyond the app's own.
  @Deprecated('Use config: VmapConfig(fonts: ...)')
  final List<VmapFont>? fonts;

  /// The zooms gestures and animations keep to.
  @Deprecated('Use limits: VmapLimits(...)')
  final double? minZoom;
  @Deprecated('Use limits: VmapLimits(...)')
  final double? maxZoom;

  /// Degrees, at most 85.
  @Deprecated('Use limits: VmapLimits(...)')
  final double? maxPitch;

  /// Shown over the map until it first draws tiles, or until it fails.
  @Deprecated('Use statusBuilder')
  final WidgetBuilder? loadingBuilder;

  @override
  State<Vmap> createState() => _VmapState();
}

class _VmapState extends State<Vmap> with SingleTickerProviderStateMixin {
  VmapController? _ownController;
  late final Ticker _ticker = createTicker((elapsed) => _c.tick(elapsed));

  late final _owner = VmapEngineOwner(
    options: _options,
    onError: _error,
    markers: _boxed,
    engine: widget.engine,
    onChanged: _engineChanged,
  );

  VmapEngine get _engine => _owner.engine;

  VmapEngineOptions get _options => VmapEngineOptions(
    style: widget.style,
    data: widget.data,
    featureStates: widget.featureStates,
    customLayers: widget.customLayers,
    pins: widget.pins,
    textStyle: _textStyle,
    labels: widget.labels,
    config: configOf(
      widget.config,
      network: widget.network,
      rendering: widget.rendering,
      fonts: widget.fonts,
    ),
    overlay: widget.overlay,
    styleEdits: widget.styleEdits,
  );

  /// How much larger than usual the user has set text to be.
  double _textScale = 1;

  VmapTextStyle get _textStyle {
    final style = widget.textStyle;
    final times = _textScale.clamp(
      1.0,
      math.max(1.0, widget.labels.maxTextScale),
    );
    if (times == 1) return style;
    return VmapTextStyle(
      fontFamily: style.fontFamily,
      fontFamilyFallback: style.fontFamilyFallback,
      scale: style.scale * times,
      markerSize: style.markerSize,
      markerWeight: style.markerWeight,
      markerColor: style.markerColor,
    );
  }

  VmapLimits get _limits {
    const usual = VmapLimits();
    final limits = widget.limits;
    return VmapLimits(
      minZoom: newer(limits.minZoom, usual.minZoom, widget.minZoom),
      maxZoom: newer(limits.maxZoom, usual.maxZoom, widget.maxZoom),
      maxPitch: newer(limits.maxPitch, usual.maxPitch, widget.maxPitch),
      bounds: limits.bounds,
    );
  }

  bool _animates = true;

  /// The size of each marker, once there are fitted ones and they have been
  /// drawn.
  List<Size> _sizes = const [];

  List<VmapMarker> get _boxed =>
      _sizes.isEmpty ? widget.markers : boxedMarkers(widget.markers, _sizes);

  void _sized(List<Size> sizes) {
    if (listEquals(sizes, _sizes)) return;
    _sizes = sizes;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (mounted) _owner.giveMarkers(_boxed);
    });
  }

  void _error(VmapError error) => widget.onError?.call(error);

  /// Why the map shows nothing, while it does not.
  VmapError? _failed;

  VmapController get _c =>
      widget.controller ?? (_ownController ??= VmapController());

  late final MapGestureRecognizer _gestures = MapGestureRecognizer(
    _c.gestureTarget,
    onSettle: _checkIdleCamera,
  );

  /// Whether the map has nothing to show yet.
  bool _loading = true;

  /// Whether the old loading cover has gone, which it does once for good.
  bool _uncovered = false;
  int _stylesSeen = 0;
  bool _busy = true;
  bool _cameraPending = false;
  VmapCamera? _lastCamera;
  VmapMoveReason? _movedBy;

  /// Tells the markers each time the camera comes to rest.
  final ValueNotifier<int> _rests = ValueNotifier(0);
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final animates = !(MediaQuery.maybeDisableAnimationsOf(context) ?? false);
    final scaler = MediaQuery.maybeTextScalerOf(context);
    final textScale = scaler == null ? 1.0 : scaler.scale(16) / 16;
    if (_started && animates == _animates && textScale == _textScale) return;
    _animates = animates;
    _textScale = textScale;
    if (_started) {
      _owner.update(options: _options, markers: _boxed, engine: widget.engine);
      _attach();
      return;
    }
    _started = true;
    _attach();
    _c.openAt(
      widget.initialCamera,
      bounds: widget.initialBounds,
      padding: widget.initialPadding,
    );
    _configureGestures();
    _lastCamera = _c.camera;
    _c.addListener(_cameraChanged);
  }

  void _configureGestures() => _gestures
    ..target = _c.gestureTarget
    ..options = widget.gestures
    ..onTap = _tap
    ..onLongPress = widget.onLongPress == null ? null : _longPress;

  void _attach() => _c.attach(
    ticker: _ticker,
    limits: _limits,
    animates: _animates,
    engine: _engine,
  );

  @override
  void didUpdateWidget(Vmap old) {
    super.didUpdateWidget(old);
    final before = old.controller ?? _ownController;
    final after = _c;
    if (!identical(before, after)) {
      before
        ?..removeListener(_cameraChanged)
        ..detach(_ticker);
      after
        ..openAt(before?.camera ?? widget.initialCamera)
        ..addListener(_cameraChanged);
    }
    final drawnWith = _engine;
    _owner.update(options: _options, markers: _boxed, engine: widget.engine);
    if (!identical(drawnWith, _engine)) {
      _stylesSeen = 0;
      _failed = _engine.error;
      _loading = !_engine.styleLoaded;
    }
    _attach();
    _configureGestures();
  }

  @override
  void dispose() {
    _gestures.dispose();
    _c
      ..removeListener(_cameraChanged)
      ..detach(_ticker);
    _ticker.dispose();
    _owner.dispose();
    _ownController?.dispose();
    _rests.dispose();
    super.dispose();
  }

  void _cameraChanged() {
    final camera = _c.camera;
    if (camera != _lastCamera) {
      _lastCamera = camera;
      final reason = _c.moveReason;
      final started = !_c.placed && (!_cameraPending || reason != _movedBy);
      _movedBy = reason;
      _cameraPending = true;
      if (started) widget.onCameraMoveStarted?.call(reason);
      widget.onCameraMove?.call(camera);
    }
    _checkIdleCamera();
  }

  void _checkIdleCamera() {
    if (!_cameraPending || _c.isMoving || _c.isFollowing || _gestures.active) {
      return;
    }
    _cameraPending = false;
    _rests.value++;
    widget.onCameraIdle?.call(_c.camera);
  }

  void _engineChanged() {
    if (_engine.error != _failed) {
      _afterFrame(() => setState(() => _failed = _engine.error));
    }
    if (!_loading && !_engine.styleLoaded) {
      _afterFrame(() => setState(() => _loading = !_engine.styleLoaded));
    }
    final loaded = _engine.stylesLoaded;
    if (loaded == _stylesSeen) return;
    _stylesSeen = loaded;
    widget.onStyleLoaded?.call();
  }

  void _afterFrame(VoidCallback then) => SchedulerBinding.instance
    ..addPostFrameCallback((_) {
      if (mounted) then();
    })
    ..ensureVisualUpdate();

  /// After each frame the map drew: the loading cover goes once tiles show,
  /// and [Vmap.onIdle] hears when nothing is left to do.
  void _painted() {
    _afterPainting(() {
      final stats = _engine.stats;
      if (_loading &&
          _engine.styleLoaded &&
          (stats.tilesDrawn > 0 ||
              (_engine.error == null &&
                  stats.tilesLoading == 0 &&
                  !stats.preparing))) {
        _settled();
      }
      final busy =
          stats.busy || stats.tilesLoading > 0 || stats.resourcesLoading > 0;
      if (_busy && !busy && _engine.styleLoaded) widget.onIdle?.call();
      _busy = busy;
      _show();
    });
  }

  void _missed() => _afterPainting(_show);

  /// Runs [then] after the frame Flutter is painting, or at once when the
  /// map was drawn between two of them.
  void _afterPainting(VoidCallback then) {
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.idle) {
      return then();
    }
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (mounted) then();
    });
  }

  void _show() {
    if (_showingNow != _showing || _alone != _aloneNow) setState(() {});
  }

  /// Whether no widget follows the map frame by frame.
  bool get _aloneNow => _engine.markers.isEmpty && _c.followers == 0;
  bool _alone = false;

  /// Where the map's frames are shown. [build] decides it, and each frame
  /// asks for a build when it changed: a style or an option may move a
  /// layer to the canvas.
  MapShowing get _showingNow => mapShowing(
    mapOnCanvas: _engine.paintsMapOnCanvas,
    widgetsOverMap: !_aloneNow,
  );
  MapShowing? _showing;

  /// Whether the map was ever shown in page elements. It keeps them when it
  /// moves to the canvas: taken away they leave the page empty until
  /// Flutter's next picture is there.
  bool _paged = false;

  void _settled() {
    if (!_loading) return;
    setState(() => _loading = false);
  }

  void _tap(Offset at) {
    final point = _c.toLatLng(at);
    if (point == null) return;
    if (_data.any((d) => d.onTap != null)) {
      unawaited(_dataTap(point));
    } else {
      _mapTap(point);
    }
  }

  /// The data drawn. The widget's own is asked for its taps, as an engine
  /// keeps data that differs only in its `onTap`.
  List<VmapData> get _data => widget.engine?.data ?? widget.data;

  void _mapTap(LatLng point) {
    widget.onTap?.call(point);
    if (widget.onFeatureTap != null) unawaited(_featureTap(point));
  }

  /// Gives a tap to the data whose layer is topmost under it, else to the
  /// map.
  Future<void> _dataTap(LatLng point) async {
    // A feature found is one of the data asked about, which may have changed
    // by the time the answer is here.
    final byLayer = {
      for (final d in _data)
        if (d.onTap != null)
          for (final layer in d.layers)
            if (layer['id'] case final String id) id: d,
    };
    final features = await _c.featuresAt(point, layers: [...byLayer.keys]);
    if (!mounted) return;
    for (final feature in features) {
      for (final id in feature.layers) {
        final data = byLayer[id];
        if (data == null) continue;
        data.onTap!(feature, point);
        if (data.zoomsTo(feature)) await _comeApart(feature);
        return;
      }
    }
    _mapTap(point);
  }

  /// Moves the camera to where the cluster [feature] comes apart.
  Future<void> _comeApart(VmapFeature feature) async {
    final id = feature.properties['cluster_id'];
    final at = feature.geometry.firstOrNull?.firstOrNull;
    if (id is! int || at == null) return;
    final zoom = await _c.clusterExpansionZoom(feature.source, id);
    if (!mounted || zoom == null) return;
    await _c.easeTo(_c.camera.copyWith(center: at, zoom: zoom));
  }

  Future<void> _featureTap(LatLng point) async {
    final features = await _c.featuresAt(point, layers: widget.tappableLayers);
    final onFeatureTap = widget.onFeatureTap;
    if (!mounted || onFeatureTap == null || features.isEmpty) return;
    onFeatureTap(features.first, point);
  }

  void _longPress(Offset at) {
    final point = _c.toLatLng(at);
    if (point != null) widget.onLongPress?.call(point);
  }

  /// A screen reader's way to zoom.
  void _zoomBy(double levels) {
    final to = _c.destination ?? _c.camera;
    _c.gestureTarget.ease(
      MapGestureStep(zoomBy: to.zoom.roundToDouble() + levels - _c.camera.zoom),
      const Duration(milliseconds: 300),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final engine = _engine;
    final loading = widget.loadingBuilder;
    if (_failed != null || !_loading) _uncovered = true;
    final status = _loading
        ? widget.statusBuilder?.call(context, VmapStatus(error: _failed))
        : null;
    final showing = _showing = _showingNow;
    _alone = _aloneNow;
    if (showing != MapShowing.canvas) _paged = true;
    final view = LayoutBuilder(
      builder: (context, constraints) {
        _c.layout(constraints.biggest, flat: !engine.drawsGlobe);
        final map = MapGestureDetector(
          recognizer: _gestures,
          child: Stack(
            fit: StackFit.expand,
            children: [
              // The map paints every frame it moves; left in the semantics
              // tree it has an accessibility service walk it every frame.
              ExcludeSemantics(
                child: !_paged
                    ? RepaintBoundary(
                        child: CustomPaint(
                          size: constraints.biggest,
                          painter: MapPainter(engine, _c, dpr, _painted),
                        ),
                      )
                    : PlanesView(
                        engine: engine,
                        controller: _c,
                        devicePixelRatio: dpr,
                        showing: showing,
                        alone: _alone,
                        painted: _painted,
                        missed: _missed,
                      ),
              ),
              if (widget.markers.isNotEmpty)
                MarkerLayer(
                  controller: _c,
                  engine: engine,
                  markers: widget.markers,
                  onMarkerDown: _gestures.claimPointer,
                  onSizes: _sized,
                  rests: _rests,
                ),
              if (widget.attribution) _Attribution(engine),
              if (loading != null)
                IgnorePointer(
                  child: AnimatedOpacity(
                    opacity: _uncovered ? 0 : 1,
                    duration: const Duration(milliseconds: 250),
                    child: Builder(builder: loading),
                  ),
                ),
              if (status != null)
                Listener(
                  onPointerDown: (_) => _gestures.claimPointer(),
                  child: status,
                ),
            ],
          ),
        );
        return Semantics(
          container: true,
          label: widget.semanticLabel,
          onIncrease: widget.gestures.any ? () => _zoomBy(1) : null,
          onDecrease: widget.gestures.any ? () => _zoomBy(-1) : null,
          child: map,
        );
      },
    );
    // An app of the map alone has none, and text, labels for screen readers
    // and icons all need one.
    return Directionality.maybeOf(context) == null
        ? Directionality(textDirection: TextDirection.ltr, child: view)
        : view;
  }
}

/// The credit the style's sources ask for, small in the bottom right.
class _Attribution extends StatefulWidget {
  const _Attribution(this.engine);

  final VmapEngine engine;

  @override
  State<_Attribution> createState() => _AttributionState();
}

class _AttributionState extends State<_Attribution> {
  static final _tags = RegExp('<[^>]*>');

  late final ValueNotifier<String> _text = ValueNotifier(_read());

  String _read() => {
    for (final a in widget.engine.attributions)
      a.replaceAll(_tags, '').replaceAll('&copy;', '©').trim(),
  }.where((a) => a.isNotEmpty).join(' ');

  void _changed() => _text.value = _read();

  @override
  void initState() {
    super.initState();
    widget.engine.addListener(_changed);
  }

  @override
  void didUpdateWidget(_Attribution old) {
    super.didUpdateWidget(old);
    if (old.engine == widget.engine) return;
    old.engine.removeListener(_changed);
    widget.engine.addListener(_changed);
    _changed();
  }

  @override
  void dispose() {
    widget.engine.removeListener(_changed);
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: _text,
    builder: (context, text, _) {
      if (text.isEmpty) return const SizedBox.shrink();
      return SafeArea(
        child: Align(
          alignment: Alignment.bottomRight,
          child: Container(
            margin: const EdgeInsets.all(4),
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
            decoration: BoxDecoration(
              color: const Color(0xB3FFFFFF),
              borderRadius: BorderRadius.circular(3),
            ),
            child: Text(
              text,
              style: const TextStyle(
                inherit: false,
                fontSize: 10,
                height: 1.2,
                color: Color(0xFF333333),
              ),
            ),
          ),
        ),
      );
    },
  );
}
