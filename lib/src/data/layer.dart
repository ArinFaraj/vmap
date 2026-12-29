import 'dart:ui' show Color, Offset;

import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter/painting.dart' show EdgeInsets;

import '../style/json_equals.dart';
import '../style/style.dart' show VmapStyleEdit;

part 'layers.g.dart';
part 'value.dart';

/// One way to draw the features of a piece of data: as circles, lines,
/// filled areas, blocks, symbols or warmth. The first given is drawn lowest.
@immutable
sealed class VmapDataLayer {
  const VmapDataLayer({
    this.id,
    this.minZoom,
    this.maxZoom,
    this.filter,
    this.visible = true,
  });

  /// Names the layer to a `VmapStyleEdit` or a `below`. Not given, it is the
  /// id of the data for its first layer, then `id-1`, `id-2` and so on.
  final String? id;

  /// It shows from this zoom up.
  final double? minZoom;

  /// It shows up to this zoom, and not at it.
  final double? maxZoom;

  /// A MapLibre expression that is true for the features it draws, for
  /// example `['==', ['get', 'kind'], 'cafe']`. Null draws them all.
  final List<Object?>? filter;

  /// Whether it is drawn at all.
  final bool visible;

  String get _type;
  void _write(_Properties to);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is VmapDataLayer &&
          jsonEquals(
            layerJson(other, id: '', source: ''),
            layerJson(this, id: '', source: ''),
          );

  @override
  int get hashCode => Object.hash(_type, id, minZoom, maxZoom, visible);
}

/// [layer] as a style writes it, drawing [source] under the name [id] where
/// it has none of its own, only the features [only] is true for. What it asks
/// of a property that the property cannot do is told to [problem]. Not part
/// of the public API.
Map<String, Object?> layerJson(
  VmapDataLayer layer, {
  required String id,
  required String source,
  List<Object?>? only,
  String? below,
  void Function(String layer, String what)? problem,
}) {
  final name = layer.id ?? id;
  final to = _Properties(
    problem == null ? null : (what) => problem(name, what),
  );
  layer._write(to);
  if (!layer.visible) to.parts[_layout]['visibility'] = 'none';
  final filter = switch ((only, layer.filter)) {
    (final only?, final own?) => ['all', only, own],
    (final only, final own) => only ?? own,
  };
  final [layout, paint] = to.parts;
  return {
    'id': name,
    'type': layer._type,
    'source': source,
    'filter': ?filter,
    'minzoom': ?layer.minZoom,
    'maxzoom': ?layer.maxZoom,
    'before': ?below,
    if (layout.isNotEmpty) 'layout': layout,
    if (paint.isNotEmpty) 'paint': paint,
  };
}

const _layout = 0, _paint = 1;

/// The properties of a layer as they are written.
class _Properties {
  _Properties(this.problem);

  final void Function(String what)? problem;
  final List<Map<String, Object?>> parts = [{}, {}];

  /// Sets [name] to [value], which may read what [reads] says.
  void set(int part, String name, VmapValue<Object>? value, int reads) {
    if (value == null) return;
    if (value._json case final json?) parts[part][name] = json;
    final over = value._reads & ~reads;
    if (over & _state != 0) problem?.call('$name cannot change with a state');
    if (over & _feature != 0) {
      problem?.call('$name is one for the whole layer, not for each feature');
    }
    if (over & _zoom != 0) problem?.call('$name cannot change with the zoom');
  }

  void ramp(String name, String along, List<(double, Color)>? stops) {
    if (stops == null || stops.isEmpty) return;
    final sorted = [...stops]..sort((a, b) => a.$1.compareTo(b.$1));
    parts[_paint][name] = [
      'interpolate',
      const ['linear'],
      [along],
      for (final (at, color) in sorted) ...[at, _plain(color)],
    ];
  }
}
