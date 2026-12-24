import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

/// The area between two corners: what [VmapController.fitBounds] frames,
/// [VmapController.featuresIn] reads and [VmapController.downloadRegion]
/// fetches. A west greater than its east crosses the 180th meridian, as
/// Fiji does from 176 to -178.
@immutable
class VmapBounds {
  /// The area from [southWest] to [northEast].
  const VmapBounds(this.southWest, this.northEast);

  /// The smallest bounds holding every one of [points], which must not be
  /// empty. They cross the 180th meridian where that is the shorter way.
  factory VmapBounds.around(Iterable<LatLng> points) {
    var south = 90.0, north = -90.0;
    for (final p in points) {
      south = math.min(south, p.latitude);
      north = math.max(north, p.latitude);
    }
    if (south > north) throw ArgumentError.value(points, 'points', 'empty');
    final across = [for (final p in points) p.longitude]..sort();
    var west = across.first, east = across.last;
    final over = 360 - (east - west);
    var widest = over;
    for (var i = 1; over > 0 && i < across.length; i++) {
      final gap = across[i] - across[i - 1];
      if (gap <= widest) continue;
      widest = gap;
      west = across[i];
      east = across[i - 1];
    }
    return VmapBounds(LatLng(south, west), LatLng(north, east));
  }

  /// The corner with the lowest latitude, at the west edge.
  final LatLng southWest;

  /// The corner with the highest latitude, at the east edge.
  final LatLng northEast;

  @override
  bool operator ==(Object other) =>
      other is VmapBounds &&
      other.southWest == southWest &&
      other.northEast == northEast;

  @override
  int get hashCode => Object.hash(southWest, northEast);
}
