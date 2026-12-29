part of '../style/data.dart';

const _blue = Color(0xFF1A73E8), _white = Color(0xFFFFFFFF);

const _asDots = <VmapDataLayer>[
  VmapCircleLayer(
    radius: VmapValue(7),
    color: VmapValue(_blue),
    strokeColor: VmapValue(_white),
    strokeWidth: VmapValue(2),
  ),
];

const _asLines = <VmapDataLayer>[
  VmapLineLayer(
    width: VmapValue(5),
    color: VmapValue(_blue),
    cap: VmapValue(VmapLineCap.round),
    join: VmapValue(VmapLineJoin.round),
  ),
];

const _asAreas = <VmapDataLayer>[
  VmapFillLayer(color: VmapValue(_blue), opacity: VmapValue(0.25)),
  VmapLineLayer(color: VmapValue(_blue), width: VmapValue(2)),
];

/// Data drawn by typed layers: one GeoJSON source, and the layers over it.
sealed class _Drawn extends VmapData {
  _Drawn(
    this.id, {
    required this.drawn,
    required this.clusters,
    required this.states,
    required this.below,
    required super.images,
    super.nameOf,
  }) : super.json();

  /// The name of its source.
  final String id;
  final List<VmapDataLayer> drawn;
  final VmapClusters? clusters;
  final String? below;

  final Map<Object, Set<String>> states;

  @override
  Map<Object, Set<String>> get _states => states;

  Object? get _document;

  /// What the source has beside its data.
  Map<String, Object?> get _more => const {};

  final List<(String, String)> _faults = [];

  @override
  List<(String?, String)> get _problems {
    layers;
    _document;
    return _faults;
  }

  @override
  Map<String, Object?> get sources => _sources;
  late final Map<String, Object?> _sources = {
    id: {
      'type': 'geojson',
      'data': _document,
      ..._more,
      if (clusters case final clusters?) ...{
        'cluster': true,
        'clusterRadius': clusters.radius,
        'clusterMaxZoom': ?clusters.maxZoom,
        'clusterMinPoints': clusters.minPoints,
        if (clusters.sums.isNotEmpty) 'clusterProperties': clusters.sums,
      },
    },
  };

  static const _gathered = ['has', 'point_count'];

  @override
  List<Map<String, Object?>> get layers => _layers;
  late final List<Map<String, Object?>> _layers = [
    for (final (i, layer) in drawn.indexed)
      _layer(layer, i == 0 ? id : '$id-$i', clusters == null ? null : _single),
    if (clusters case final clusters?)
      for (final (i, layer) in clusters.layers.indexed)
        _layer(layer, i == 0 ? '$id-clusters' : '$id-clusters-$i', _gathered),
  ];

  static const _single = ['!', _gathered];

  Map<String, Object?> _layer(
    VmapDataLayer layer,
    String name,
    List<Object?>? only,
  ) => layerJson(
    layer,
    id: name,
    source: id,
    only: only,
    below: below,
    problem: (layer, what) => _faults.add((layer, what)),
  );

  /// Whether a feature of its own takes a tap.
  bool get _ownTaps;

  @override
  bool get _taps => _ownTaps;

  @override
  VmapClusters? get _gathers => clusters;

  void _tapped(VmapFeature feature, LatLng point);

  bool get _takesTaps =>
      _ownTaps ||
      switch (clusters) {
        final clusters? => clusters.zoomOnTap || clusters.onTap != null,
        null => false,
      };

  @override
  void Function(VmapFeature feature, LatLng point)? get onTap =>
      _takesTaps ? _heard : null;

  void _heard(VmapFeature feature, LatLng point) =>
      feature.properties['cluster'] == true && clusters != null
      ? clusters!.onTap?.call(feature, point)
      : _tapped(feature, point);

  @override
  bool _zooms(VmapFeature feature) =>
      feature.properties['cluster'] == true && (clusters?.zoomOnTap ?? false);
}

final class _GeoJson extends _Drawn {
  _GeoJson(
    super.id,
    this._document, {
    required super.drawn,
    required super.clusters,
    required super.states,
    required super.below,
    required super.images,
    required this.idProperty,
    required this.attribution,
    required this.onFeature,
    required super.nameOf,
  }) {
    if (_document case final Map<Object?, Object?> map
        when !_types.contains(map['type'])) {
      _faults.add((id, 'Its data is not GeoJSON'));
    } else if (_document is! Map && _document is! String) {
      _faults.add((id, 'Its data is neither GeoJSON nor an address'));
    }
  }

  static const _types = {
    'FeatureCollection', 'Feature', 'GeometryCollection', 'Point', //
    'MultiPoint', 'LineString', 'MultiLineString', 'Polygon', 'MultiPolygon',
  };

  @override
  final Object? _document;
  final String? idProperty, attribution;
  final void Function(VmapFeature feature, LatLng point)? onFeature;

  @override
  Map<String, Object?> get _more => {
    'promoteId': ?idProperty,
    'attribution': ?attribution,
  };

  @override
  bool get _ownTaps => onFeature != null;

  @override
  void _tapped(VmapFeature feature, LatLng point) =>
      onFeature?.call(feature, point);
}

/// Features made from the app's own objects.
final class _Items<T> extends _Drawn {
  _Items(
    super.id,
    this.items, {
    Object? readFrom,
    required this.kind,
    required this.shape,
    required this.idOf,
    required this.properties,
    required this.onItem,
    required this.itemName,
    required super.drawn,
    required super.clusters,
    required super.states,
    required super.below,
    required super.images,
  }) : _readFrom = readFrom ?? items;

  final List<T> items;

  /// What the features are taken to be the same for as long as it is, so
  /// they are neither made nor compared again.
  final Object _readFrom;
  final String kind;

  /// Adds the places of an item to the packer and says whether they make a
  /// feature.
  final bool Function(T item, FeaturePacker into) shape;
  final Object? Function(T item)? idOf;
  final Map<String, Object?> Function(T item)? properties;
  final void Function(T item, LatLng point)? onItem;
  final String? Function(T item)? itemName;

  final _Packed _packed = _Packed();

  @override
  Map<String, Object?> get _document => _packed.features ??= _pack();

  Map<String, Object?> _pack() {
    final packer = FeaturePacker(kind, kind == 'Point' ? items.length : 0);
    final properties = this.properties, idOf = this.idOf;
    for (final (i, item) in items.indexed) {
      if (!shape(item, packer)) {
        packer.dropPart();
        continue;
      }
      packer.end(idOf?.call(item), i, properties?.call(item), _written);
    }
    _packed.lost = items.length - packer.count;
    return packer.pack();
  }

  @override
  List<(String?, String)> get _problems => [
    ...super._problems,
    if (_packed.lost > 0)
      (id, '${_packed.lost} of its ${items.length} items have no place'),
  ];

  /// A property as expressions read it.
  static Object _written(Object value) => switch (value) {
    String() || num() || bool() || List() || Map() => value,
    final Color color => VmapStyleEdit.styleValue(color)!,
    final Enum named => named.name,
    _ => '$value',
  };

  @override
  bool get _ownTaps => onItem != null;

  late final Map<String, int> _byId = {
    for (final (i, item) in items.indexed) featureStateKey(idOf!(item) ?? i): i,
  };

  int? _at(VmapFeature feature) {
    final at = idOf == null
        ? switch (feature.id) {
            final num id => id.toInt(),
            _ => null,
          }
        : _byId[featureStateKey(feature.id)];
    return at != null && at < items.length ? at : null;
  }

  @override
  void _tapped(VmapFeature feature, LatLng point) {
    if (_at(feature) case final at?) onItem?.call(items[at], point);
  }

  @override
  String? Function(VmapFeature feature)? get nameOf =>
      itemName == null ? null : _named;

  @override
  String? _named(VmapFeature feature) => switch (_at(feature)) {
    final at? => itemName?.call(items[at]),
    null => null,
  };

  bool _sameItems(_Items<Object?> other) =>
      identical(other._readFrom, _readFrom) &&
      other.kind == kind &&
      other.id == id;

  @override
  void _follows(VmapData before) {
    if (before is _Items<Object?> && _sameItems(before)) {
      _packed
        ..features ??= before._packed.features
        ..lost = before._packed.lost;
    }
  }

  @override
  bool _draws(VmapData other) {
    if (other is! _Items<Object?> || !_sameItems(other)) {
      return super._draws(other);
    }
    return listEquals(other.drawn, drawn) &&
        other.clusters == clusters &&
        other.below == below &&
        mapEquals(other.images, images);
  }
}

/// The features of a list, once they were needed.
class _Packed {
  Map<String, Object?>? features;

  /// How many items have no place.
  int lost = 0;
}
