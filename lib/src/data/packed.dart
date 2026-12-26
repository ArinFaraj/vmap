import 'dart:typed_data';

/// The `type` of packed features, where GeoJSON says `FeatureCollection`.
const packedType = 'vmap:packed';

/// Gathers the features of one kind into a few flat lists, which cross to a
/// tile worker at a fraction of what a GeoJSON document of many small maps
/// costs, and are compared as fast.
///
/// The outcome stands where a GeoJSON source has its `data`, as a map of
/// `type` [packedType] and
///
/// - `kind`: `Point`, `LineString` or `Polygon`;
/// - `places`: longitude and latitude of every place in turn;
/// - `parts`: for lines and areas, where each line or ring ends in `places`,
///   counted in places;
/// - `features`: for areas, where each feature ends in `parts`;
/// - `ids`: the id of each feature, or null when it is its number;
/// - `names`, `columns`: each property, and its value for every feature.
class FeaturePacker {
  FeaturePacker(this.kind, int count) : _places = Float64List(count * 2);

  final String kind;
  Float64List _places;
  int _used = 0, _parted = 0, _count = 0;
  final List<int> _parts = [], _features = [];
  List<Object?>? _ids;
  final Map<String, List<Object?>> _columns = {};

  /// How many features have been added.
  int get count => _count;

  void place(double longitude, double latitude) {
    if (_used == _places.length) {
      _places = Float64List(_used < 8 ? 16 : _used * 2)..setAll(0, _places);
    }
    _places[_used++] = longitude;
    _places[_used++] = latitude;
  }

  /// Ends the line or ring made of the places since the last.
  void endPart() {
    _parted = _used;
    _parts.add(_used ~/ 2);
  }

  /// Forgets the places since the last part ended.
  void dropPart() => _used = _parted;

  /// Ends the feature called [id], which has [properties]. Without an [id]
  /// it is called by its [number].
  void end(Object? id, int number, Map<String, Object?>? properties) {
    final at = _count++;
    if (kind == 'Point') _parted = _used;
    if (kind == 'Polygon') _features.add(_parts.length);
    if (_ids == null && (id != null || number != at)) {
      _ids = [for (var i = 0; i < at; i++) i];
    }
    _ids?.add(id ?? number);
    if (properties == null) return;
    for (final MapEntry(:key, :value) in properties.entries) {
      if (value == null) continue;
      final column = _columns[key] ??= [];
      while (column.length < at) {
        column.add(null);
      }
      column.add(value);
    }
  }

  Map<String, Object?> pack() => {
    'type': packedType,
    'kind': kind,
    'places': _used == _places.length
        ? _places
        : Float64List.fromList(Float64List.sublistView(_places, 0, _used)),
    'parts': kind == 'Point' ? null : Int32List.fromList(_parts),
    'features': kind == 'Polygon' ? Int32List.fromList(_features) : null,
    'ids': _tight(_ids),
    'names': [..._columns.keys],
    'columns': [for (final c in _columns.values) _tight(c)],
  };

  /// [column] as numbers side by side where it holds nothing else.
  static List<Object?>? _tight(List<Object?>? column) {
    if (column == null || column.isEmpty) return column;
    if (column.every((v) => v is int && v == v.toSigned(32))) {
      return Int32List.fromList(column.cast<int>());
    }
    if (column.every((v) => v is double)) {
      return Float64List.fromList(column.cast<double>());
    }
    return column;
  }
}

/// Reads what a [FeaturePacker] packed.
class PackedFeatures {
  PackedFeatures(Map<Object?, Object?> packed)
    : kind = packed['kind']! as String,
      _places = packed['places']! as Float64List,
      _parts = packed['parts'] as Int32List?,
      _features = packed['features'] as Int32List?,
      _ids = packed['ids'] as List?,
      _names = (packed['names']! as List).cast(),
      _columns = (packed['columns']! as List).cast();

  final String kind;
  final Float64List _places;
  final Int32List? _parts, _features;
  final List<Object?>? _ids;
  final List<String> _names;
  final List<List<Object?>> _columns;

  int get length => _features?.length ?? _parts?.length ?? _places.length ~/ 2;

  Object id(int i) => _ids?[i] ?? i;

  /// The properties of feature [i], its id under `$id`.
  Map<String, Object?> properties(int i) {
    final out = <String, Object?>{};
    for (var c = 0; c < _names.length; c++) {
      final column = _columns[c];
      if (i < column.length && column[i] != null) out[_names[c]] = column[i];
    }
    out[r'$id'] = id(i);
    return out;
  }

  /// The points, line or rings of feature [i], as longitudes and latitudes.
  List<Float64List> parts(int i) {
    final parts = _parts;
    if (parts == null) {
      return [Float64List.sublistView(_places, i * 2, i * 2 + 2)];
    }
    final features = _features;
    final from = features == null
        ? i
        : i == 0
        ? 0
        : features[i - 1];
    final to = features == null ? i + 1 : features[i];
    return [
      for (var p = from; p < to; p++)
        Float64List.sublistView(
          _places,
          p == 0 ? 0 : parts[p - 1] * 2,
          parts[p] * 2,
        ),
    ];
  }
}
