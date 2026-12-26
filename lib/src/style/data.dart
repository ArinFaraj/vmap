import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart' show LatLng;

import '../tiles/query.dart' show VmapFeature;
import 'json_equals.dart';
import 'sprites.dart' show VmapImage;

/// Data of the app's own on the map: a route, a set of points, an area.
///
/// It is compared by content, so data built afresh in `build` costs nothing
/// while it says the same. A GeoJSON source whose `data` changes is read
/// again, its old features staying up until the new ones are ready.
@immutable
class VmapData {
  /// Sources and layers as a MapLibre style writes them, for everything the
  /// style spec allows.
  const VmapData.json({
    this.sources = const {},
    this.layers = const [],
    this.terrain,
    this.images = const {},
    this.onTap,
  });

  /// By name, for example `{'route': {'type': 'geojson', 'data': {...}}}`.
  /// A source named as one of the style's takes its place.
  final Map<String, Object?> sources;

  /// Drawn above the style's layers, in order. A layer with a `before` entry
  /// naming another layer is drawn just under that one instead.
  final List<Map<String, Object?>> layers;

  /// The style's root `terrain`, raising the ground by the heights of one
  /// of the style's or [sources]' `raster-dem` sources, for example
  /// `{'source': 'dem', 'exaggeration': 1.5}`.
  final Map<String, Object?>? terrain;

  /// Pictures the layers draw by name, as `icon-image` or a pattern, as if
  /// they were in the style's sprite sheet. One named as an image of the
  /// sheet takes its place.
  final Map<String, VmapImage> images;

  /// Called with the topmost feature of [layers] under a tap, and the place
  /// tapped. The map's own `onTap` and `onFeatureTap` do not hear of a tap
  /// that data takes. Two pieces of data that differ only in this are equal.
  final void Function(VmapFeature feature, LatLng point)? onTap;

  @override
  bool operator ==(Object other) =>
      other is VmapData &&
      jsonEquals(other.sources, sources) &&
      jsonEquals(other.layers, layers) &&
      jsonEquals(other.terrain, terrain) &&
      mapEquals(other.images, images);

  @override
  int get hashCode =>
      Object.hash(sources.length, layers.length, terrain?.length);
}

/// Sources and layers of your own, drawn with the style.
@Deprecated('Use VmapData.json, in the data of the map')
class VmapOverlay extends VmapData {
  /// An overlay of [sources] and [layers], with [terrain] and [images].
  const VmapOverlay({super.sources, super.layers, super.terrain, super.images})
    : super.json();

  /// [document] with these sources and layers added.
  @Deprecated('The map adds its data itself')
  Map<String, Object?> applyTo(Map<String, Object?> document) =>
      addData(document, [this]);
}

/// [document] with the sources and layers of [data] added in order; not
/// part of the public API.
Map<String, Object?> addData(
  Map<String, Object?> document,
  List<VmapData> data,
) {
  if (data.every(
    (d) => d.sources.isEmpty && d.layers.isEmpty && d.terrain == null,
  )) {
    return document;
  }
  final layers = [...(document['layers'] as List?) ?? const <Object?>[]];
  Map<String, Object?>? terrain;
  for (final d in data) {
    terrain = d.terrain ?? terrain;
    for (final layer in d.layers) {
      final before = layer['before'];
      final at = before == null
          ? -1
          : layers.indexWhere((l) => l is Map && l['id'] == before);
      if (at < 0) {
        layers.add(layer);
      } else {
        layers.insert(at, layer);
      }
    }
  }
  return {
    ...document,
    'sources': {
      ...(document['sources'] as Map?) ?? const {},
      for (final d in data) ...d.sources,
    },
    'layers': layers,
    'terrain': ?terrain,
  };
}
