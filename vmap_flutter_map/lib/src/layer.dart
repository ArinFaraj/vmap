import 'package:flutter/widgets.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:vmap/host.dart';
import 'package:vmap/vmap.dart';

/// A flutter_map [Marker] with a name the map writes beside it, placed so it
/// never covers another label.
class NamedMarker extends Marker {
  const NamedMarker({
    required this.name,
    required super.point,
    required super.child,
    super.key,
    super.width,
    super.height,
    super.alignment,
    super.rotate,
  });

  final String name;
}

/// A flutter_map layer that draws any MapLibre style. Put it where a
/// `TileLayer` would go, with a layer that credits the map's sources over it.
class VmapLayer extends StatefulWidget {
  const VmapLayer({
    this.style = VmapStyle.light,
    this.data = const [],
    this.featureStates = const [],
    this.markers = const [],
    this.pins,
    this.textStyle = const VmapTextStyle(),
    this.labels = const VmapLabelOptions(),
    this.config = const VmapConfig(),
    this.engine,
    this.onError,
    @Deprecated('Give the layer the style, data and config themselves')
    this.options,
    this.minZoom = 0,
    this.maxZoom = double.infinity,
    super.key,
  });

  /// The style to draw: one of MapLibre's, by address or as JSON, or the
  /// built in one, which needs no key.
  final VmapStyle style;

  /// The app's own sources and layers, drawn with the style. flutter_map
  /// takes the taps, so their `onTap` is not called here.
  final List<VmapData> data;

  /// State for single features, which the style reads with
  /// `['feature-state', name]`.
  final List<VmapFeatureState> featureStates;

  /// Draws places of interest as round pins instead of the style's icons.
  final VmapPins? pins;

  /// The fonts of labels, their scale, and the look of markers' names.
  final VmapTextStyle textStyle;

  /// Which labels are written and how they are placed.
  final VmapLabelOptions labels;

  /// What the layer is made with. Set its user agent to the app's name, as
  /// `TileLayer`'s `userAgentPackageName`. Another config makes the layer
  /// start afresh.
  final VmapConfig config;

  /// Draws with an engine the app made and owns, to keep loaded tiles
  /// across pages or share them. The parameters above are then ignored: set
  /// them on this one. It is still given [markers], for as long as the
  /// layer has any.
  final VmapEngine? engine;

  /// Used in place of the parameters above when given.
  @Deprecated('Give the layer the style, data and config themselves')
  final VmapEngineOptions? options;

  /// The markers drawn above the map: pass the list given to `MarkerLayer`.
  /// Map labels keep clear of them, and a [NamedMarker] gets its name written
  /// beside it. A marker sized in metres counts as if its size were in pixels.
  final List<Marker> markers;

  /// Told of everything the layer could not load or draw. Only for the
  /// layer's own engine; an app's [engine] reports to its own `onError`.
  final void Function(VmapError error)? onError;

  /// The layer draws nothing, and asks for no tiles, below this zoom, in
  /// flutter_map's zoom, as a `TileLayer`'s.
  final double minZoom;

  /// The layer draws nothing, and asks for no tiles, above this zoom, in
  /// flutter_map's zoom, as a `TileLayer`'s.
  final double maxZoom;

  @override
  State<VmapLayer> createState() => VmapLayerState();
}

/// Reached through a `GlobalKey<VmapLayerState>` on the layer.
class VmapLayerState extends State<VmapLayer> {
  late final VmapEngineOwner _owner = VmapEngineOwner(
    options: _options,
    onError: (error) => widget.onError?.call(error),
    markers: _vmapMarkers(widget.markers),
    engine: widget.engine,
    locale: _locale,
  );

  /// The app's language.
  Locale? _locale;

  /// What draws the layer: ask it what is on the map or about clusters, to
  /// clear the cache, and for the sources' credits.
  /// Its zooms are vmap's, one below flutter_map's.
  VmapEngine get engine => _owner.engine;

  VmapEngineOptions get _options =>
      // ignore: deprecated_member_use_from_same_package
      widget.options ??
      VmapEngineOptions(
        style: widget.style,
        data: widget.data,
        featureStates: widget.featureStates,
        pins: widget.pins,
        textStyle: widget.textStyle,
        labels: widget.labels,
        config: widget.config,
      );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _locale = VmapEngineOwner.localeOf(context);
    _update();
  }

  @override
  void didUpdateWidget(VmapLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    _update();
  }

  void _update() => _owner.update(
    options: _options,
    markers: _vmapMarkers(widget.markers),
    engine: widget.engine,
    locale: _locale,
  );

  static List<VmapMarker> _vmapMarkers(List<Marker> markers) => [
    for (final m in markers)
      VmapMarker(
        point: m.point,
        width: m.width,
        height: m.height,
        alignment: m.alignment,
        name: m is NamedMarker ? m.name : null,
      ),
  ];

  @override
  void dispose() {
    _owner.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final camera = MapCamera.of(context);
    if (camera.zoom < widget.minZoom || camera.zoom > widget.maxZoom) {
      return const SizedBox.shrink();
    }
    return RepaintBoundary(
      child: CustomPaint(
        size: camera.nonRotatedSize,
        painter: _VmapPainter(
          engine,
          cameraOf(camera),
          MediaQuery.devicePixelRatioOf(context),
        ),
      ),
    );
  }
}

/// What flutter_map's [camera] shows, as vmap's camera. flutter_map's tiles
/// are 256 pixels across and MapLibre's 512, so its zoom is one higher, and
/// it turns the map the other way.
@visibleForTesting
VmapCamera cameraOf(MapCamera camera) => VmapCamera(
  center: camera.center,
  zoom: camera.zoom - 1,
  bearing: -camera.rotation,
);

class _VmapPainter extends CustomPainter {
  _VmapPainter(this.engine, this.camera, this.devicePixelRatio)
    : super(repaint: engine);

  final VmapEngine engine;
  final VmapCamera camera;
  final double devicePixelRatio;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    engine.paint(canvas, size, camera, devicePixelRatio: devicePixelRatio);
  }

  @override
  bool shouldRepaint(_VmapPainter oldDelegate) => true;
}
