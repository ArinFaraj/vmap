part of 'layer.dart';

/// The value of a layer's property: one for every feature, or one that
/// depends on the zoom, on a feature's properties or on its states.
///
/// ```dart
/// VmapCircleLayer(
///   radius: VmapValue.zoom([(10, 3), (16, 9)]),
///   color: VmapValue.when('picked', yes: Colors.red, no: Colors.blue),
///   strokeWidth: VmapValue(2),
/// )
/// ```
///
/// Two values are equal when they say the same.
@immutable
sealed class VmapValue<T extends Object> {
  /// [value] for every feature.
  const factory VmapValue(T value) = _Plain<T>;

  /// [yes] for the features given [state] in the `states` of their data, and
  /// [no] for the rest. A change of states only repaints.
  const factory VmapValue.when(String state, {required T yes, required T no}) =
      _When<T>;

  /// The feature's own [property], or [otherwise] for a feature without it.
  const factory VmapValue.get(String property, {T? otherwise}) = _Get<T>;

  /// The value of [cases] whose key the feature's [property] is, a text or a
  /// whole number, or [otherwise].
  const factory VmapValue.match(
    String property,
    Map<Object, T> cases, {
    required T otherwise,
  }) = _Match<T>;

  /// By the zoom: each of [stops] is a zoom and the value there. Between two
  /// stops numbers, colours and offsets blend, and anything else keeps the
  /// value of the stop before.
  const factory VmapValue.zoom(List<(double, T)> stops) = _Stops<T>.zoom;

  /// By a number among the feature's properties: each of [stops] is a value
  /// of [property] and what to draw it with, blended as for
  /// [VmapValue.zoom].
  const factory VmapValue.scale(String property, List<(double, T)> stops) =
      _Stops<T>;

  /// A MapLibre expression, for all else the style spec allows. Colours in it
  /// may be [Color]s.
  const factory VmapValue.expression(List<Object?> json) = _Expression<T>;

  const VmapValue._();

  Object? get _json;

  /// Which of [_zoom], [_feature] and [_state] it reads.
  int get _reads;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is VmapValue<T> && jsonEquals(other._json, _json);

  @override
  int get hashCode => Object.hash(T, _reads);

  @override
  String toString() => 'VmapValue($_json)';
}

const _zoom = 1, _feature = 2, _state = 4;

final class _Plain<T extends Object> extends VmapValue<T> {
  const _Plain(this.value) : super._();

  final T value;

  @override
  Object? get _json => _plain(value);

  @override
  int get _reads => 0;
}

final class _When<T extends Object> extends VmapValue<T> {
  const _When(this.state, {required this.yes, required this.no}) : super._();

  final String state;
  final T yes, no;

  @override
  Object? get _json => [
    'case',
    [
      '==',
      ['feature-state', state],
      true,
    ],
    _inside(yes),
    _inside(no),
  ];

  @override
  int get _reads => _state;
}

final class _Get<T extends Object> extends VmapValue<T> {
  const _Get(this.property, {this.otherwise}) : super._();

  final String property;
  final T? otherwise;

  @override
  Object? get _json {
    final own = ['get', property];
    final value = switch (otherwise) {
      null => own,
      final other => ['coalesce', own, _inside(other)],
    };
    if (T == double) return ['to-number', value];
    if (T == Color) return ['to-color', value];
    if (T == String) return ['to-string', value];
    if (T == bool) return ['to-boolean', value];
    return value;
  }

  @override
  int get _reads => _feature;
}

final class _Match<T extends Object> extends VmapValue<T> {
  const _Match(this.property, this.cases, {required this.otherwise})
    : super._();

  final String property;
  final Map<Object, T> cases;
  final T otherwise;

  @override
  Object? get _json => cases.isEmpty
      ? _plain(otherwise)
      : [
          'match',
          ['get', property],
          for (final MapEntry(:key, :value) in cases.entries) ...[
            key,
            _inside(value),
          ],
          _inside(otherwise),
        ];

  @override
  int get _reads => _feature;
}

final class _Stops<T extends Object> extends VmapValue<T> {
  const _Stops(String this.property, this.stops) : super._();
  const _Stops.zoom(this.stops) : property = null, super._();

  final String? property;
  final List<(double, T)> stops;

  static bool _blends<T>() =>
      T == double || T == Color || T == Offset || T == EdgeInsets;

  @override
  Object? get _json {
    if (stops.isEmpty) return null;
    final sorted = [...stops]..sort((a, b) => a.$1.compareTo(b.$1));
    final from = property == null
        ? const ['zoom']
        : [
            'to-number',
            ['get', property],
          ];
    return _blends<T>()
        ? [
            'interpolate',
            const ['linear'],
            from,
            for (final (at, value) in sorted) ...[at, _inside(value)],
          ]
        : [
            'step',
            from,
            _inside(sorted.first.$2),
            for (final (at, value) in sorted.skip(1)) ...[at, _inside(value)],
          ];
  }

  @override
  int get _reads => property == null ? _zoom : _feature;
}

final class _Expression<T extends Object> extends VmapValue<T> {
  const _Expression(this.json) : super._();

  final List<Object?> json;

  @override
  Object? get _json => VmapStyleEdit.styleValue(json);

  @override
  int get _reads => _readBy(json);

  static int _readBy(Object? json) => switch (json) {
    ['literal', ...] => 0,
    ['zoom'] => _zoom,
    ['feature-state', ...] => _state,
    ['get' || 'has' || 'id' || 'properties' || 'geometry-type', ...] =>
      _feature,
    final List<Object?> list => list.fold(0, (sum, v) => sum | _readBy(v)),
    _ => 0,
  };
}

/// A value the style spec names.
abstract interface class _Named {
  String get _json;
}

/// [value] as a style writes it.
Object _plain(Object value) => switch (value) {
  final _Named named => named._json,
  Offset(:final dx, :final dy) => [dx, dy],
  EdgeInsets(:final top, :final right, :final bottom, :final left) => [
    top,
    right,
    bottom,
    left,
  ],
  final List<(VmapAnchor, Offset)> list => [
    for (final (anchor, offset) in list) ...[
      anchor._json,
      [offset.dx, offset.dy],
    ],
  ],
  final List<Object> list => [for (final v in list) _plain(v)],
  _ => VmapStyleEdit.styleValue(value)!,
};

/// [value] as an expression writes it, where a list stands for a call.
Object _inside(Object value) => switch (_plain(value)) {
  final List<Object?> list => ['literal', list],
  final other => other,
};
