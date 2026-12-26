import 'package:flutter/foundation.dart';

import 'bounds.dart';

/// Where the camera of a map may go, by a gesture or from code.
@immutable
class VmapLimits {
  /// The defaults allow the whole world at every zoom, tilted to 60 degrees.
  const VmapLimits({
    this.minZoom = 0,
    this.maxZoom = 22,
    this.maxPitch = 60,
    this.bounds,
  });

  /// The zooms the camera keeps to. On the globe [minZoom] is that of a map
  /// centred on the equator: the globe keeps its size as it turns, which
  /// takes a smaller zoom nearer the poles, as in MapLibre.
  final double minZoom;
  final double maxZoom;

  /// The most the camera tilts, in degrees, 85 at most. Past about 60 the
  /// horizon and the sky show.
  final double maxPitch;

  /// The area the map stays in, as MapLibre's `maxBounds`: the camera
  /// zooms no farther out than shows this area alone, seen from above.
  final VmapBounds? bounds;

  @override
  bool operator ==(Object other) =>
      other is VmapLimits &&
      other.minZoom == minZoom &&
      other.maxZoom == maxZoom &&
      other.maxPitch == maxPitch &&
      other.bounds == bounds;

  @override
  int get hashCode => Object.hash(minZoom, maxZoom, maxPitch, bounds);
}
