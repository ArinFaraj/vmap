/// Maps for Flutter in any MapLibre style, drawn on the GPU.
///
/// [Vmap] is the map widget and [VmapController] moves it. What a map takes
/// is grouped by how long it lasts:
///
/// - [VmapConfig] is what it is made with: cache, headers, renderer, fonts.
/// - [VmapStyle] is the base map: a MapLibre style by address or as JSON, or
///   the built in one, which needs no key, with its languages, hills and
///   edits.
/// - [VmapData] is the app's own sources and layers, with taps on them, and
///   [VmapMarker] places widgets on the map.
/// - [VmapLimits] is where the camera may go.
///
/// [VmapCompass], [VmapScaleBar] and [VmapUserLocation] lie over the map in a
/// `Stack`.
///
/// Statistics for benchmarks are in `package:vmap/debug.dart`, and what
/// another map widget needs to draw with vmap in `package:vmap/host.dart`.
/// The flutter_map layer is the `vmap_flutter_map` package.
library;

export 'package:latlong2/latlong.dart' show LatLng;

export 'src/access/words.dart' show VmapWords;
export 'src/controls/compass.dart' show VmapCompass;
export 'src/controls/control_look.dart' show VmapControlLook;
export 'src/controls/scale_bar.dart' show VmapScaleBar, VmapUnits;
export 'src/controls/user_location.dart'
    show VmapFollow, VmapPosition, VmapUserLocation;
export 'src/controls/zoom_buttons.dart' show VmapZoomButtons;
export 'src/engine.dart' show VmapEngine;
export 'src/errors.dart' show VmapError, VmapErrorKind, VmapStatus;
export 'src/gestures/gesture_options.dart' show VmapGestureOptions;
export 'src/text/glyphs/vmap_font.dart' show VmapFont;
export 'src/camera/bounds.dart' show VmapBounds;
export 'src/camera/limits.dart' show VmapLimits;
export 'src/camera/map_camera.dart' show VmapCamera;
export 'src/camera/mercator.dart' show worldX, worldY;
export 'src/camera/view.dart' show MapView;
export 'src/engine_options.dart' show VmapEngineOptions;
export 'src/widget/marker.dart' show VmapMarker;
export 'src/options.dart'
    show
        VmapCache,
        VmapConfig,
        VmapGlyphs,
        VmapLabelOptions,
        VmapNetworkOptions,
        VmapEffects,
        VmapRenderOptions,
        VmapRenderer;
export 'src/offline/offline.dart'
    show VmapKeptRegion, VmapOffline, VmapRegion, VmapRegionProgress;
export 'src/style/hills.dart' show VmapHeights, VmapHills;
export 'src/style/palette.dart' show VmapPalette;
export 'src/style/pins.dart' show VmapPin, VmapPins;
export 'src/tiles/query.dart'
    show VmapClusterMember, VmapDownload, VmapFeature, VmapFeatureState;
export 'src/data/clusters.dart' show VmapClusters;
export 'src/data/layer.dart' hide layerJson;
export 'src/style/sprites.dart' show VmapImage;
export 'src/style/data.dart' show VmapData, VmapOverlay;
export 'src/style/style.dart' show VmapStyle, VmapStyleEdit;
export 'src/labels/text_style.dart' show VmapTextStyle;
export 'src/widget/vmap.dart' show Vmap;
export 'src/widget/vmap_controller.dart' show VmapController, VmapMoveReason;
