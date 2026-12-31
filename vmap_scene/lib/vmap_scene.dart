/// glTF models on a vmap map: make a [VmapModelLayer] for each model and give
/// it to the map's `customLayers`, after a [VmapTrailLayer] for what they leave
/// behind them on the road.
library;

export 'src/layer.dart' show VmapModelAnimation, VmapModelLayer, VmapModelPlace;
export 'src/model.dart' show VmapModel, VmapModelException;
export 'src/trail.dart' show VmapTrailLayer, VmapTrails;
