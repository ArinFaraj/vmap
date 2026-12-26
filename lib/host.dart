/// For a map widget other than `Vmap` that draws with vmap's engine, as the
/// flutter_map layer does. This library may change in a minor version.
///
/// [VmapEngineOwner] makes the widget's engine from [VmapEngineOptions] and
/// keeps it in step. For vmap's gestures, implement [MapGestureTarget] for
/// the widget's camera, give it to a [MapGestureRecognizer], and put a
/// [MapGestureDetector] over the map. [VmapCredit] is the credit in the corner.
library;

export 'src/engine_options.dart' show VmapEngineOptions;
export 'src/gestures/gesture_options.dart' show VmapGestureOptions;
export 'src/gestures/gesture_target.dart'
    show MapGestureStep, MapGestureTarget, MapGlide;
export 'src/gestures/map_gestures.dart'
    show MapGestureDetector, MapGestureRecognizer;
export 'src/widget/credit.dart' show VmapCredit;
export 'src/widget/engine_owner.dart' show VmapEngineOwner;
