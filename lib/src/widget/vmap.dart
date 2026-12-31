import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb, listEquals;
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:latlong2/latlong.dart';

import '../access/legible.dart';
import '../access/less_motion.dart';
import '../access/words.dart';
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
import 'credit.dart';
import 'engine_owner.dart';
import 'marker.dart';
import 'motion_ticker.dart';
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
import 'style_dissolve.dart';
import 'vmap_controller.dart';
import 'when_built.dart';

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
    this.semanticLabel,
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

  /// What screen readers call the map; `Map` in the app's language when null,
  /// as [VmapWords] has it.
  final String? semanticLabel;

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

class _VmapState extends State<Vmap>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  VmapController? _ownController;

  /// Finds what shows the map.
  final GlobalKey _picture = GlobalKey();
  late final MotionTicker _ticker = MotionTicker(
    this,
    (elapsed) => _c.tick(elapsed),
  );

  late final _owner = VmapEngineOwner(
    options: _options,
    onError: _error,
    markers: _boxed,
    engine: widget.engine,
    onChanged: _engineChanged,
    locale: _locale,
  );

  void _updateOwner() => _owner.update(
    options: _options,
    markers: _boxed,
    engine: widget.engine,
    locale: _locale,
  );

  VmapEngine get _engine => _owner.engine;

  VmapEngineOptions get _options => VmapEngineOptions(
    style: _style,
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

  /// The app's language.
  Locale? _locale;

  /// How much larger than usual the user has set text to be.
  double _textScale = 1;

  bool _contrast = false, _bold = false;

  VmapStyle? _legibleFrom, _legible;

  VmapStyle get _style {
    if (!_contrast && !_bold) return widget.style;
    if (_legible case final legible? when _legibleFrom == widget.style) {
      return legible;
    }
    _legibleFrom = widget.style;
    return _legible = legible(widget.style, contrast: _contrast, bold: _bold);
  }

  VmapTextStyle get _textStyle {
    final style = widget.textStyle;
    final times = _textScale.clamp(
      1.0,
      math.max(1.0, widget.labels.maxTextScale),
    );
    if (times == 1 && !_bold) return style;
    return VmapTextStyle(
      fontFamily: style.fontFamily,
      fontFamilyFallback: style.fontFamilyFallback,
      scale: style.scale * times,
      markerSize: style.markerSize,
      markerWeight: _bold
          ? math.max(700, style.markerWeight)
          : style.markerWeight,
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

  /// Whether the map was last laid out as one that draws a globe.
  bool _globe = false;
  bool _busy = true;
  bool _cameraPending = false;
  VmapCamera? _lastCamera;
  VmapMoveReason? _movedBy;

  /// Tells the markers each time the camera comes to rest.
  final ValueNotifier<int> _rests = ValueNotifier(0);
  bool _started = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    SemanticsBinding.instance.addSemanticsEnabledListener(_look);
    _gestures.keyed.addListener(_look);
  }

  @override
  void didChangeAccessibilityFeatures() {
    if (_animates != !asksForLessMotion(context)) didChangeDependencies();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final animates = !asksForLessMotion(context);
    final contrast = MediaQuery.maybeHighContrastOf(context) ?? false;
    final bold = MediaQuery.maybeBoldTextOf(context) ?? false;
    final scaler = MediaQuery.maybeTextScalerOf(context);
    final textScale = scaler == null ? 1.0 : scaler.scale(16) / 16;
    final locale = VmapEngineOwner.localeOf(context);
    if (_started &&
        locale == _locale &&
        animates == _animates &&
        textScale == _textScale &&
        contrast == _contrast &&
        bold == _bold) {
      return;
    }
    if (contrast != _contrast || bold != _bold) _legible = null;
    _locale = locale;
    _contrast = contrast;
    _bold = bold;
    _animates = animates;
    _textScale = textScale;
    if (_started) {
      _updateOwner();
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
    ..frames = _engine.frames
    ..options = widget.gestures
    ..onTap = _tap
    ..onLongPress = widget.onLongPress == null ? null : _longPress
    ..takesTaps = _takesTaps;

  void _attach() => _c.attach(
    ticker: _ticker,
    limits: _limits,
    animates: _animates,
    engine: _engine,
    stopZoom: _gestures.stopZoom,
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
    _updateOwner();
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
    WidgetsBinding.instance.removeObserver(this);
    SemanticsBinding.instance.removeSemanticsEnabledListener(_look);
    _seen.dispose();
    _found.dispose();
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
      _stale = true;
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
    if (_c.isMoving || _gestures.active || _c.settle()) return;
    if (!_cameraPending || _c.isFollowing) return;
    _cameraPending = false;
    _rests.value++;
    whenBuilt(this, _tellCamera);
    widget.onCameraIdle?.call(_c.camera);
  }

  /// Tells a screen reader where the camera came to rest.
  void _tellCamera() {
    if (_busy) {
      _seen.value = (zoom: _c.camera.zoom.round(), names: _seen.value.names);
    } else {
      _look();
    }
  }

  void _engineChanged() {
    _stale = true;
    if (_engine.error != _failed) {
      _afterFrame(() => setState(() => _failed = _engine.error));
    }
    if (_engine.drawsGlobe != _globe) _afterFrame(() => setState(() {}));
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
      if (_stale && !busy) _look();
      _show();
    });
  }

  void _missed() => _afterPainting(_show);

  /// Runs [then] after the frame Flutter is painting, or at once when the
  /// map was drawn between two of them or at the end of one, which no other
  /// may follow.
  void _afterPainting(VoidCallback then) {
    switch (SchedulerBinding.instance.schedulerPhase) {
      case SchedulerPhase.idle || SchedulerPhase.postFrameCallbacks:
        then();
      case _:
        SchedulerBinding.instance.addPostFrameCallback((_) {
          if (mounted) then();
        });
    }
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

  bool get _takesTaps =>
      widget.onTap != null ||
      widget.onFeatureTap != null ||
      _data.any((d) => d.onTap != null);

  /// Whether the view may have changed since [_look].
  bool _stale = true;

  /// What a screen reader is told of the view: the zoom, and the names of
  /// places on it.
  final ValueNotifier<({int zoom, String names})> _seen = ValueNotifier((
    zoom: 0,
    names: '',
  ));

  /// The features of [Vmap.data] in view that have a name, as markers that
  /// draw nothing.
  final ValueNotifier<List<VmapMarker>> _found = ValueNotifier(const []);

  /// Reads the view for a screen reader, and for the Tab key while the
  /// keyboard is on the map, once the camera rests and all is drawn. With
  /// neither in use it costs nothing: ten thousand points take a third of a
  /// second to read.
  void _look() {
    if (!mounted || !_started || _c.isMoving || _gestures.active) return;
    final spoken = SemanticsBinding.instance.semanticsEnabled;
    if (!spoken && !_gestures.keyed.value) {
      if (_found.value.isNotEmpty) _found.value = const [];
      return;
    }
    _stale = false;
    unawaited(_find());
    if (!spoken) return;
    final words = VmapWords.of(context);
    final names = _engine.placeNames().join(words.comma);
    if (names != _seen.value.names &&
        names.isNotEmpty &&
        _movedBy == VmapMoveReason.gesture) {
      _say(names);
    }
    _seen.value = (zoom: _c.camera.zoom.round(), names: names);
  }

  /// What a system that takes no announcements reads from a live region.
  String _said = '';

  void _say(String names) {
    final features =
        WidgetsBinding.instance.platformDispatcher.accessibilityFeatures;
    if (!features.supportsAnnounce) {
      setState(() => _said = names);
      return;
    }
    unawaited(
      SemanticsService.sendAnnouncement(
        View.of(context),
        names,
        Directionality.maybeOf(context) ?? TextDirection.ltr,
      ),
    );
  }

  static const _mostFound = 40;

  /// A browser gives them the clicks on their box, which are the map's around
  /// what the app draws there.
  static const _foundSize = kIsWeb ? 28.0 : 44.0;
  int _finding = 0;

  Future<void> _find() async {
    final byLayer = {
      for (final d in _data)
        if (d.isFound)
          for (final layer in d.layers)
            if (layer['id'] case final String id) id: d,
    };
    final turn = ++_finding;
    final area = byLayer.isEmpty ? null : _inView();
    if (area == null) {
      if (_found.value.isNotEmpty) _found.value = const [];
      return;
    }
    final features = await _c.featuresIn(area, layers: [...byLayer.keys]);
    if (!mounted || turn != _finding) return;
    final words = VmapWords.of(context);
    final size = _c.gestureTarget.size, middle = size.center(Offset.zero);
    final found = <(double, VmapMarker)>[];
    final keys = <Key>{};
    for (final feature in features) {
      final data = feature.layers.map((id) => byLayer[id]).nonNulls.firstOrNull;
      final name = data?.called(
        feature,
        cluster: words.cluster,
        comma: words.comma,
        number: words.number,
      );
      if (data == null || name == null || name.isEmpty) continue;
      LatLng? nearest;
      var far = double.infinity;
      for (final at in feature.geometry.expand((part) => part)) {
        final on = _c.toScreen(at);
        if (on == null || !size.contains(on)) continue;
        final away = (on - middle).distance;
        if (away < far) (nearest, far) = (at, away);
      }
      if (nearest == null) continue;
      final key = ValueKey((
        feature.source,
        feature.id ?? feature.properties['cluster_id'] ?? nearest,
      ));
      if (!keys.add(key)) continue;
      final at = nearest;
      found.add((
        far,
        VmapMarker(
          key: key,
          point: at,
          width: _foundSize,
          height: _foundSize,
          name: name,
          onTap: data.onTap == null
              ? null
              : () {
                  data.onTap!(feature, at);
                  if (data.zoomsTo(feature)) unawaited(_comeApart(feature));
                },
        ),
      ));
    }
    found.sort((a, b) => a.$1.compareTo(b.$1));
    _found.value = [for (final (_, marker) in found.take(_mostFound)) marker];
  }

  /// The area on the screen, by the ground at points spread over it.
  VmapBounds? _inView() {
    final size = _c.gestureTarget.size;
    final points = [
      for (var i = 0; i <= 4; i++)
        for (var j = 0; j <= 4; j++)
          ?_c.toLatLng(Offset(size.width * i / 4, size.height * j / 4)),
    ];
    return points.length < 2 ? null : VmapBounds.around(points);
  }

  /// A screen reader's way to pan: half a screen towards [bearing].
  void _moveTo(double bearing) {
    final target = _c.gestureTarget;
    final a = (bearing - _c.camera.bearing) * math.pi / 180;
    final by =
        Offset(math.sin(a), -math.cos(a)) * (target.size.shortestSide / 2);
    final middle = target.centre;
    target.ease(
      MapGestureStep(from: middle + by, to: middle),
      const Duration(milliseconds: 300),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final engine = _engine;
    final fades = engine.config.rendering.styleFade > Duration.zero;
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
        _globe = engine.drawsGlobe;
        _c.layout(constraints.biggest, flat: !_globe);
        final painted = CustomPaint(
          size: constraints.biggest,
          painter: MapPainter(engine, _c, dpr, _painted),
        );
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
                        child: fades
                            ? MapBoundary(key: _picture, child: painted)
                            : painted,
                      )
                    : PlanesView(
                        key: _picture,
                        engine: engine,
                        controller: _c,
                        devicePixelRatio: dpr,
                        showing: showing,
                        alone: _alone,
                        painted: _painted,
                        missed: _missed,
                      ),
              ),
              if (fades)
                StyleDissolve(
                  engine: engine,
                  controller: _c,
                  map: _picture,
                  devicePixelRatio: dpr,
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
              _Unpointed(
                child: ValueListenableBuilder(
                  valueListenable: _found,
                  builder: (context, found, _) => found.isEmpty
                      ? const SizedBox.shrink()
                      : MarkerLayer(
                          controller: _c,
                          engine: engine,
                          markers: found,
                          onMarkerDown: () {},
                          onSizes: (_) {},
                          rests: _rests,
                        ),
                ),
              ),
              if (_said.isNotEmpty)
                Semantics(
                  container: true,
                  liveRegion: true,
                  accessibilityFocusBlockType:
                      AccessibilityFocusBlockType.blockNode,
                  label: _said,
                ),
              if (widget.attribution) VmapCredit(engine),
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
                  child: Semantics(container: true, child: status),
                ),
            ],
          ),
        );
        return _spoken(context, map);
      },
    );
    // An app of the map alone has none, and text, labels for screen readers
    // and icons all need one.
    return Directionality.maybeOf(context) == null
        ? Directionality(textDirection: TextDirection.ltr, child: view)
        : view;
  }

  /// The map as a screen reader has it: its name, zoom and the places on it,
  /// with ways to zoom and move it.
  Widget _spoken(BuildContext context, Widget map) => ValueListenableBuilder(
    valueListenable: _seen,
    child: map,
    builder: (context, seen, map) {
      final words = VmapWords.of(context);
      final moves = widget.gestures.any;
      final zoom = _c.camera.zoom.round();
      String level(int zoom) => '${words.zoom} ${words.number('$zoom')}';
      final target = _c.gestureTarget;
      final canIncrease = moves && zoom < target.maxZoom;
      final canDecrease = moves && zoom > target.minZoom;
      return Semantics(
        container: true,
        label: widget.semanticLabel ?? words.map,
        value: [
          level(zoom),
          if (seen.names.isNotEmpty) seen.names,
        ].join(words.comma),
        increasedValue: canIncrease ? level(zoom + 1) : null,
        decreasedValue: canDecrease ? level(zoom - 1) : null,
        onIncrease: canIncrease ? () => _c.zoomLevels(1) : null,
        onDecrease: canDecrease ? () => _c.zoomLevels(-1) : null,
        // A browser gives a click on what takes a tap to its middle.
        onTap: _takesTaps && !kIsWeb ? () => _tap(target.centre) : null,
        onLongPress: widget.onLongPress != null && !kIsWeb
            ? () => _longPress(target.centre)
            : null,
        customSemanticsActions: moves
            ? {
                for (final (name, bearing) in [
                  (words.moveNorth, 0.0),
                  (words.moveEast, 90.0),
                  (words.moveSouth, 180.0),
                  (words.moveWest, 270.0),
                ])
                  CustomSemanticsAction(label: name): () => _moveTo(bearing),
              }
            : null,
        child: map,
      );
    },
  );
}

/// Lets pointers through to the map below, while a screen reader and the
/// keyboard reach [child].
class _Unpointed extends SingleChildRenderObjectWidget {
  const _Unpointed({super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderUnpointed();
}

class _RenderUnpointed extends RenderProxyBox {
  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) => false;
}
