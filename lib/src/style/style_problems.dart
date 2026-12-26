import '../errors.dart';
import 'data.dart';
import 'style.dart';

/// The mistakes in what the app adds to the style [document]: [data] and
/// [edits] that name what is not there, which would otherwise draw nothing
/// and say nothing. The style's own faults are its author's.
List<VmapError> styleProblems(
  Map<String, Object?> document,
  List<VmapData> data,
  List<VmapStyleEdit> edits,
) {
  final problems = <VmapError>[];
  void report(String what, {String? layer, String? source}) => problems.add(
    VmapError(
      VmapErrorKind.style,
      FormatException(what),
      layer: layer,
      source: source,
    ),
  );

  final types = <String, String?>{
    if (document['layers'] case final List<Object?> layers)
      for (final layer in layers)
        if (layer case {'id': final String id}) id: _text(layer['type']),
  };
  final sources = {
    ...?(document['sources'] as Map?)?.keys,
    for (final d in data) ...d.sources.keys,
  };
  final given = <String>{};
  for (final d in data) {
    for (final (layer, what) in d.problems) {
      report(what, layer: layer);
    }
    for (final name in d.sources.keys) {
      if (!given.add(name)) {
        report('Two pieces of data have a source of this name', source: name);
      }
    }
    if (d.terrain?['source'] case final String name
        when !sources.contains(name)) {
      report('The terrain names a source that is not there', source: name);
    }
    for (final layer in d.layers) {
      final id = _text(layer['id']);
      if (id == null) {
        report('A layer has no id', layer: '$layer');
        continue;
      }
      if (types.containsKey(id)) {
        report('Another layer has the same id', layer: id);
      }
      final before = layer['before'];
      if (before != null && !types.containsKey(before)) {
        report('It is to go before "$before", which is not there', layer: id);
      }
      final type = _text(layer['type']);
      types[id] = type;
      final names = _names[type];
      if (names == null) {
        report('There is no layer type "$type"', layer: id);
        continue;
      }
      final source = layer['source'];
      if (type != 'background' && !sources.contains(source)) {
        report('Its source "$source" is not there', layer: id);
      }
      for (final (part, known) in [
        ('layout', names.layout),
        ('paint', names.paint),
      ]) {
        if (layer[part] case final Map<Object?, Object?> set) {
          for (final name in set.keys) {
            if (!_has(known, name, part)) {
              report('A $type layer has no $part "$name"', layer: id);
            }
          }
        }
      }
    }
  }
  for (final edit in edits) {
    final id = edit.layer;
    if (id == null) continue;
    if (!types.containsKey(id)) {
      report('An edit names a layer that is not there', layer: id);
      continue;
    }
    final type = types[id];
    final names = _names[type];
    if (names == null) continue;
    final known = switch (edit.part) {
      'layout' => names.layout,
      'paint' => names.paint,
      _ => null,
    };
    if (known != null && !_has(known, edit.name, edit.part)) {
      report('A $type layer has no ${edit.part} "${edit.name}"', layer: id);
    }
  }
  return problems;
}

String? _text(Object? value) => value is String ? value : null;

bool _has(String names, Object? name, String part) {
  var asked = '$name';
  if (asked.startsWith('vmap:')) return true;
  const timing = '-transition';
  if (part == 'paint' && asked.endsWith(timing)) {
    asked = asked.substring(0, asked.length - timing.length);
  }
  return ' $names '.contains(' $asked ');
}

/// The properties of each type of layer in version 27.7.0 of the MapLibre
/// style spec. One text for each, as `tool/check_spec.dart` takes a name in
/// quotes for one that vmap reads.
const _names = <String, ({String layout, String paint})>{
  'fill': (
    layout: 'fill-sort-key visibility',
    paint:
        'fill-antialias fill-opacity fill-layer-opacity fill-layer-blend '
        'fill-color fill-outline-color fill-translate '
        'fill-translate-anchor fill-pattern fill-rounded-corner-distance',
  ),
  'line': (
    layout:
        'line-cap line-join line-miter-limit line-round-limit '
        'line-sort-key visibility',
    paint:
        'line-opacity line-layer-opacity line-layer-blend line-color '
        'line-translate line-translate-anchor line-width line-gap-width '
        'line-offset line-blur line-dasharray line-pattern line-gradient',
  ),
  'symbol': (
    layout:
        'symbol-placement symbol-spacing symbol-avoid-edges '
        'symbol-sort-key symbol-z-order icon-allow-overlap icon-overlap '
        'icon-ignore-placement icon-optional icon-rotation-alignment '
        'icon-size icon-text-fit icon-text-fit-padding icon-image '
        'icon-rotate icon-padding icon-keep-upright icon-offset '
        'icon-anchor icon-pitch-alignment text-pitch-alignment '
        'text-rotation-alignment text-field text-font text-size '
        'text-max-width text-line-height text-letter-spacing text-justify '
        'text-radial-offset text-variable-anchor '
        'text-variable-anchor-offset text-anchor text-max-angle '
        'text-writing-mode text-rotate text-padding text-keep-upright '
        'text-transform text-offset text-allow-overlap text-overlap '
        'text-ignore-placement text-optional symbol-height-offset '
        'symbol-height-anchor visibility',
    paint:
        'icon-opacity icon-color icon-halo-color icon-halo-width '
        'icon-halo-blur icon-translate icon-translate-anchor text-opacity '
        'text-color text-halo-color text-halo-width text-halo-blur '
        'text-translate text-translate-anchor',
  ),
  'circle': (
    layout: 'circle-sort-key visibility',
    paint:
        'circle-radius circle-color circle-blur circle-opacity '
        'circle-translate circle-translate-anchor circle-pitch-scale '
        'circle-pitch-alignment circle-stroke-width circle-stroke-color '
        'circle-stroke-opacity',
  ),
  'heatmap': (
    layout: 'heatmap-geometry-mode visibility',
    paint:
        'heatmap-radius heatmap-weight heatmap-intensity heatmap-color '
        'heatmap-opacity',
  ),
  'fill-extrusion': (
    layout:
        'visibility fill-extrusion-rounded-corner-distance '
        'fill-extrusion-roof-shape fill-extrusion-roof-direction',
    paint:
        'fill-extrusion-opacity fill-extrusion-color '
        'fill-extrusion-roof-color fill-extrusion-roof-height '
        'fill-extrusion-translate fill-extrusion-translate-anchor '
        'fill-extrusion-pattern fill-extrusion-height fill-extrusion-base '
        'fill-extrusion-vertical-gradient '
        'fill-extrusion-ambient-occlusion-wall-intensity '
        'fill-extrusion-ambient-occlusion-wall-radius '
        'fill-extrusion-ambient-occlusion-ground-radius '
        'fill-extrusion-ambient-occlusion-ground-intensity ',
  ),
  'raster': (
    layout: 'visibility',
    paint:
        'raster-opacity raster-layer-blend raster-hue-rotate '
        'raster-brightness-min raster-brightness-max raster-saturation '
        'raster-contrast resampling raster-resampling raster-fade-duration',
  ),
  'hillshade': (
    layout: 'visibility',
    paint:
        'hillshade-illumination-direction hillshade-illumination-altitude '
        'hillshade-illumination-anchor hillshade-exaggeration '
        'hillshade-shadow-color hillshade-highlight-color '
        'hillshade-accent-color hillshade-method resampling',
  ),
  'color-relief': (
    layout: 'visibility',
    paint: 'color-relief-opacity color-relief-color resampling',
  ),
  'background': (
    layout: 'visibility',
    paint: 'background-color background-pattern background-opacity',
  ),
};
