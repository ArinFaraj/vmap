import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart' show LatLng;

import '../data/clusters.dart';
import '../data/layer.dart';
import '../data/packed.dart';
import '../tiles/query.dart' show VmapFeature, VmapFeatureState;
import 'json_equals.dart';
import 'sprites.dart' show VmapImage;
import 'style.dart' show VmapStyleEdit;
import 'style_model.dart' show featureStateKey;

part '../data/typed.dart';

/// Data of the app's own on the map: a route, a set of points, an area.
///
/// [points], [lines] and [areas] draw the app's own objects and tell which of
/// them was tapped, [VmapData.path] draws one line, [VmapData.geoJson] a
/// GeoJSON document or address, and [VmapData.json] anything the style spec
/// allows:
///
/// ```dart
/// VmapData.points(
///   'shops',
///   shops,
///   at: (shop) => shop.place,
///   idOf: (shop) => shop.number,
///   layers: const [
///     VmapCircleLayer(
///       radius: VmapValue(8),
///       color: VmapValue.when('picked', yes: Colors.red, no: Colors.blue),
///     ),
///   ],
///   states: {
///     if (picked != null) picked!.number: {'picked'},
///   },
///   onTap: (shop, _) => setState(() => picked = shop),
/// )
/// ```
///
/// It is compared by content, so data built afresh in `build` costs little
/// while it says the same. A GeoJSON source whose `data` changes is read
/// again, its old features staying up until the new ones are ready.
///
/// A list of objects is read when it is another list than before. Give a new
/// list for a change, rather than changing the old one, and keep the list
/// from build to build when there is none: then nothing is read at all.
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
    this.nameOf,
  });

  /// The features of [data], a GeoJSON document already decoded or the
  /// address of one, drawn by [layers].
  ///
  /// [states] and [VmapValue.when] go by the `id` of each feature, or by its
  /// [idProperty] when that is given.
  factory VmapData.geoJson(
    String id,
    Object data, {
    required List<VmapDataLayer> layers,
    VmapClusters? clusters,
    Map<Object, Set<String>> states = const {},
    void Function(VmapFeature feature, LatLng point)? onTap,
    String? Function(VmapFeature feature)? nameOf,
    String? idProperty,
    String? attribution,
    String? below,
    Map<String, VmapImage> images = const {},
  }) => _GeoJson(
    id,
    data,
    drawn: layers,
    clusters: clusters,
    states: states,
    onFeature: onTap,
    nameOf: nameOf,
    idProperty: idProperty,
    attribution: attribution,
    below: below,
    images: images,
  );

  /// One line through [places], such as a route.
  factory VmapData.path(
    String id,
    List<LatLng> places, {
    List<VmapDataLayer> layers = _asLines,
    void Function(LatLng point)? onTap,
    String? name,
    String? below,
    Map<String, VmapImage> images = const {},
  }) => _Items<List<LatLng>>(
    id,
    [places],
    readFrom: places,
    kind: 'LineString',
    shape: (places, into) => _part(places, into, 2),
    idOf: null,
    properties: null,
    onItem: onTap == null ? null : (_, point) => onTap(point),
    itemName: name == null ? null : (_) => name,
    drawn: layers,
    clusters: null,
    states: const {},
    below: below,
    images: images,
  );

  /// A point for each of [items], [at] the place it is.
  ///
  /// [idOf] tells one item from another, for [states]: a text or a whole
  /// number. Without it an item goes by its number in the list. [properties]
  /// are what [VmapValue.get] and expressions read: texts, numbers, booleans
  /// and lists of them; anything else is read as its text.
  ///
  /// [states] are the ids of items with the names of the states they are in,
  /// which [VmapValue.when] reads. With [clusters], points close together
  /// are one until the map zooms in.
  ///
  /// [nameOf] is what an item is called by screen readers, which find each
  /// item in view by it, as the Tab key does, and can tap it there. Without
  /// it items that take a tap go by their `name` in [properties], and those
  /// with none are only found by pointing at the map.
  static VmapData points<T>(
    String id,
    List<T> items, {
    required LatLng Function(T item) at,
    Object Function(T item)? idOf,
    Map<String, Object?> Function(T item)? properties,
    List<VmapDataLayer> layers = _asDots,
    VmapClusters? clusters,
    Map<Object, Set<String>> states = const {},
    void Function(T item, LatLng point)? onTap,
    String? Function(T item)? nameOf,
    String? below,
    Map<String, VmapImage> images = const {},
  }) => _Items<T>(
    id,
    items,
    kind: 'Point',
    shape: (item, into) => _place(at(item), into),
    idOf: idOf,
    properties: properties,
    onItem: onTap,
    itemName: nameOf,
    drawn: layers,
    clusters: clusters,
    states: states,
    below: below,
    images: images,
  );

  /// A line for each of [items], [along] the places it runs through. The
  /// rest is as for [points].
  static VmapData lines<T>(
    String id,
    List<T> items, {
    required List<LatLng> Function(T item) along,
    Object Function(T item)? idOf,
    Map<String, Object?> Function(T item)? properties,
    List<VmapDataLayer> layers = _asLines,
    Map<Object, Set<String>> states = const {},
    void Function(T item, LatLng point)? onTap,
    String? Function(T item)? nameOf,
    String? below,
    Map<String, VmapImage> images = const {},
  }) => _Items<T>(
    id,
    items,
    kind: 'LineString',
    shape: (item, into) => _part(along(item), into, 2),
    idOf: idOf,
    properties: properties,
    onItem: onTap,
    itemName: nameOf,
    drawn: layers,
    clusters: null,
    states: states,
    below: below,
    images: images,
  );

  /// An area for each of [items], inside its [outline] and outside its
  /// [holes]. The first place need not be repeated at the end. The rest is as
  /// for [points].
  static VmapData areas<T>(
    String id,
    List<T> items, {
    required List<LatLng> Function(T item) outline,
    List<List<LatLng>> Function(T item)? holes,
    Object Function(T item)? idOf,
    Map<String, Object?> Function(T item)? properties,
    List<VmapDataLayer> layers = _asAreas,
    Map<Object, Set<String>> states = const {},
    void Function(T item, LatLng point)? onTap,
    String? Function(T item)? nameOf,
    String? below,
    Map<String, VmapImage> images = const {},
  }) => _Items<T>(
    id,
    items,
    kind: 'Polygon',
    shape: (item, into) {
      if (!_part(outline(item), into, 3, closed: true)) return false;
      if (holes == null) return true;
      for (final hole in holes(item)) {
        if (!_part(hole, into, 3, closed: true)) into.dropPart();
      }
      return true;
    },
    idOf: idOf,
    properties: properties,
    onItem: onTap,
    itemName: nameOf,
    drawn: layers,
    clusters: null,
    states: states,
    below: below,
    images: images,
  );

  static bool _place(LatLng at, FeaturePacker into) {
    if (!at.longitude.isFinite || !at.latitude.isFinite) return false;
    into.place(at.longitude, at.latitude);
    return true;
  }

  static bool _part(
    List<LatLng> places,
    FeaturePacker into,
    int fewest, {
    bool closed = false,
  }) {
    if (places.length < fewest) return false;
    for (final place in places) {
      if (!_place(place, into)) return false;
    }
    if (closed && places.first != places.last) _place(places.first, into);
    into.endPart();
    return true;
  }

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
  /// that data takes. Two pieces of data that differ only in this and in
  /// [nameOf] are equal.
  final void Function(VmapFeature feature, LatLng point)? onTap;

  /// What a feature is called by screen readers and found by with the Tab key.
  /// Without it, and where it gives null, a feature that takes a tap goes by
  /// its `name` property.
  final String? Function(VmapFeature feature)? nameOf;

  bool get _taps => onTap != null;
  VmapClusters? get _gathers => null;
  String? _named(VmapFeature feature) => nameOf?.call(feature);

  Map<Object, Set<String>> get _states => const {};
  List<(String?, String)> get _problems => const [];
  bool _zooms(VmapFeature feature) => false;
  void _follows(VmapData before) {}

  bool _draws(VmapData other) =>
      jsonEquals(other.sources, sources) &&
      jsonEquals(other.layers, layers) &&
      jsonEquals(other.terrain, terrain) &&
      mapEquals(other.images, images);

  static bool _sameStates(VmapData a, VmapData b) {
    if (a._states.length != b._states.length) return false;
    for (final MapEntry(:key, :value) in a._states.entries) {
      if (!setEquals(value, b._states[key])) return false;
    }
    return true;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is VmapData && _sameStates(this, other) && _draws(other);

  @override
  int get hashCode =>
      Object.hash(sources.length, layers.length, terrain?.length);
}

/// What the engine and the widget ask of data; not part of the public API.
extension VmapDataDrawing on VmapData {
  /// Whether both draw the same, whatever states their features are in.
  bool draws(VmapData other) => identical(this, other) || _draws(other);

  /// Takes over from [before] what it need not work out again.
  void follows(VmapData before) => _follows(before);

  /// The state of each feature that is in one.
  Iterable<VmapFeatureState> get featureStates sync* {
    for (final source in _states.isEmpty ? const <String>[] : sources.keys) {
      for (final MapEntry(key: id, value: names) in _states.entries) {
        yield VmapFeatureState(
          source: source,
          id: id,
          state: {for (final name in names) name: true},
        );
      }
    }
  }

  /// What was asked of it that it cannot do, each with the layer it is of.
  List<(String?, String)> get problems => _problems;

  /// Whether its features are to be found without pointing at them.
  bool get isFound => _taps || nameOf != null;

  /// What to call [feature], or null when nothing says. A cluster is
  /// [cluster] and the [number] of its points.
  String? called(
    VmapFeature feature, {
    required String cluster,
    required String comma,
    required String Function(String) number,
  }) {
    if (feature.properties['cluster'] == true && _gathers != null) {
      final own = _gathers!.nameOf;
      return own != null
          ? own(feature)
          : '$cluster$comma${number('${feature.properties['point_count']}')}';
    }
    final name = _named(feature);
    if (name != null) return name;
    return switch (feature.properties['name']) {
      final String name when _taps && name.isNotEmpty => name,
      _ => null,
    };
  }

  /// Whether a tap on [feature] moves the camera to where it comes apart.
  bool zoomsTo(VmapFeature feature) => _zooms(feature);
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

/// [document] with the sources and layers of [data] added in order, or
/// [sources] in place of its own; not part of the public API.
Map<String, Object?> addData(
  Map<String, Object?> document,
  List<VmapData> data, {
  Map<String, Object?>? sources,
}) {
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
      if (sources != null) ...sources else for (final d in data) ...d.sources,
    },
    'layers': layers,
    'terrain': ?terrain,
  };
}
