/// Routes and things that move, drawn by the GPU in the map's own pass: a
/// [VmapRoute] and a [VmapFleet], each handed to the map as a custom layer.
library;

export 'src/moving/fleet.dart' show VmapFleet, VmapFleetIcon;
export 'src/moving/route.dart' show VmapRoute, VmapRouteLook, VmapRoutePart;
