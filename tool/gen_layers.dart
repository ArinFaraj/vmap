/// Writes lib/src/data/layers.g.dart, the typed layers of the app's data,
/// from the MapLibre style spec: a class for each type of layer that draws
/// features, with every property vmap reads, and an enum for each set of
/// named values. What tool/style_spec_gaps.tsv lists is left out.
///
///     dart run tool/gen_layers.dart
library;

import 'dart:io';

import 'style_spec.dart';

Future<void> main() async {
  final version = pinnedStyleSpec();
  final spec = await fetchStyleSpec(version);
  final gaps = styleSpecGaps();
  final out = StringBuffer('''
// Written by tool/gen_layers.dart from version $version of the MapLibre style
// spec. Do not edit.

part of 'layer.dart';
''');
  final enums = <String, Map<String, Object?>>{};
  final classes = StringBuffer();
  for (final layer in _layers) {
    final properties = [
      for (final part in ['layout', 'paint'])
        for (final MapEntry(key: name, :value) in jsonMap(
          spec['${part}_${layer.type}'],
        ).entries)
          if (name != 'visibility' && !gaps.contains(name))
            _Property(part, layer, name, jsonMap(value), enums),
    ];
    classes.write(_class(layer, properties));
  }
  for (final MapEntry(key: name, value: values) in enums.entries) {
    out
      ..writeln()
      ..writeln('/// ${_enumDocs[name]}')
      ..writeln('enum $name implements _Named {')
      ..writeAll([
        for (final value in values.keys) "  ${_camel(value)}('$value')",
      ], ',\n')
      ..writeln(';\n')
      ..writeln('  const $name(this._json);\n')
      ..writeln('  @override')
      ..writeln('  final String _json;')
      ..writeln('}');
  }
  out.write(classes);
  final file = File('$toolFolder/../lib/src/data/layers.g.dart')
    ..writeAsStringSync('$out');
  final formatted = await Process.run('dart', ['format', file.path]);
  stdout.write(formatted.stdout);
  stderr.write(formatted.stderr);
  exit(formatted.exitCode);
}

typedef _Layer = ({String type, String name, String strip, String doc});

const _layers = <_Layer>[
  (
    type: 'circle',
    name: 'VmapCircleLayer',
    strip: 'circle-',
    doc: 'Draws each point as a circle.',
  ),
  (
    type: 'line',
    name: 'VmapLineLayer',
    strip: 'line-',
    doc: 'Draws lines, and the outlines of areas.',
  ),
  (type: 'fill', name: 'VmapFillLayer', strip: 'fill-', doc: 'Fills areas.'),
  (
    type: 'fill-extrusion',
    name: 'VmapExtrusionLayer',
    strip: 'fill-extrusion-',
    doc: 'Raises areas into blocks, as buildings stand.',
  ),
  (
    type: 'symbol',
    name: 'VmapSymbolLayer',
    strip: 'symbol-',
    doc: 'Writes a text and draws an icon at each point or along each line.',
  ),
  (
    type: 'heatmap',
    name: 'VmapHeatmapLayer',
    strip: 'heatmap-',
    doc: 'Shows how close together points are, as warmth.',
  ),
];

const _enumDocs = {
  'VmapLineCap': 'How a line ends.',
  'VmapLineJoin': 'How a line turns a corner.',
  'VmapReference': 'What a direction or a size is measured on.',
  'VmapSymbolPlacement': 'Where on its feature a symbol goes.',
  'VmapSymbolOrder': 'Which of two overlapping symbols is on top.',
  'VmapOverlap': 'Whether a symbol may lie over another.',
  'VmapAlignment': 'Whether a symbol lies on the map or faces the viewer.',
  'VmapTextAlignment': 'What text turns with.',
  'VmapTextFit': 'How an icon grows around its text.',
  'VmapAnchor': 'The part of a symbol nearest its place.',
  'VmapJustify': 'How the lines of a text line up.',
  'VmapWritingMode': 'The way a text runs.',
  'VmapTextTransform': 'How a text is capitalised.',
  'VmapHeightAnchor': 'What the height of a symbol is measured from.',
};

String _enumName(String property, Map<String, Object?> values) => switch ((
  property,
  values.keys.join(' '),
)) {
  (_, 'map viewport') => 'VmapReference',
  (_, 'map viewport auto') => 'VmapAlignment',
  ('text-rotation-alignment', _) => 'VmapTextAlignment',
  (_, 'never always cooperative') => 'VmapOverlap',
  ('icon-text-fit', _) => 'VmapTextFit',
  ('text-justify', _) => 'VmapJustify',
  ('text-writing-mode', _) => 'VmapWritingMode',
  ('text-transform', _) => 'VmapTextTransform',
  ('line-cap', _) => 'VmapLineCap',
  ('line-join', _) => 'VmapLineJoin',
  ('symbol-placement', _) => 'VmapSymbolPlacement',
  ('symbol-z-order', _) => 'VmapSymbolOrder',
  ('symbol-height-anchor', _) => 'VmapHeightAnchor',
  (_, final all) when all.startsWith('center left right top') => 'VmapAnchor',
  final other => throw StateError('No name for the values of $other'),
};

class _Property {
  _Property(
    this.part,
    _Layer layer,
    this.json,
    this.spec,
    Map<String, Map<String, Object?>> enums,
  ) : name = _camel(
        json.startsWith(layer.strip)
            ? json.substring(layer.strip.length)
            : json,
      ) {
    final values = spec['values'];
    if (values is Map<String, Object?>) {
      enums[_enum = _enumName(json, values)] ??= values;
    }
  }

  final String part, json, name;
  final Map<String, Object?> spec;
  String? _enum;

  bool get ramp => spec['property-type'] == 'color-ramp';

  String get type {
    final each = switch ((spec['type'], spec['value'], spec['length'])) {
      ('number', _, _) => 'double',
      ('boolean', _, _) => 'bool',
      ('color', _, _) => 'Color',
      ('enum', _, _) => _enum!,
      ('array', 'number', 2) => 'Offset',
      ('array', 'number', 4) || ('padding', _, _) => 'EdgeInsets',
      ('array', 'number', null) => 'List<double>',
      ('array', 'string', _) => 'List<String>',
      ('array', 'enum', _) => 'List<${_enum!}>',
      ('string' || 'formatted' || 'resolvedImage', _, _) => 'String',
      ('variableAnchorOffsetCollection', _, _) => 'List<(VmapAnchor, Offset)>',
      final other => throw StateError('No Dart type for $json, a $other'),
    };
    return ramp ? 'List<(double, Color)>' : 'VmapValue<$each>';
  }

  /// What the property may read, as the flags of `_Properties.set`.
  String get reads {
    final expression = jsonMap(spec['expression']);
    final reads = (expression['parameters'] as List?) ?? const [];
    final flags = [
      if (reads.contains('zoom')) '_zoom',
      if (reads.contains('feature')) '_feature',
      if (reads.contains('feature-state')) '_state',
    ];
    return flags.isEmpty ? '0' : flags.join(' | ');
  }

  String get doc {
    final units = switch (spec['units']) {
      null => '',
      'factor of the original icon size' => ', times the size of the picture',
      final String units => ', in $units',
      final other => throw StateError('Units $other of $json'),
    };
    final rest = switch (spec['default']) {
      null || '' => '',
      final List<Object?> list when list.isEmpty || ramp => '',
      final List<Object?> list when list.toSet().length == 1 =>
        '; ${list.first} when not given',
      final List<Object?> list when list.first is num =>
        '; ${list.join(', ')} when not given',
      final List<Object?> _ => '',
      final value => '; $value when not given',
    };
    return '`$json` of the style spec$units$rest.';
  }
}

String _class(_Layer layer, List<_Property> properties) {
  final out = StringBuffer('''

/// ${layer.doc}
///
/// Its properties are those of the
/// [style spec](https://maplibre.org/maplibre-style-spec/layers/#${layer.type}).
final class ${layer.name} extends VmapDataLayer {
  const ${layer.name}({
    super.id,
    super.minZoom,
    super.maxZoom,
    super.filter,
    super.visible,
''');
  for (final p in properties) {
    out.writeln('    this.${p.name},');
  }
  out.writeln('  });');
  for (final p in properties) {
    out
      ..writeln()
      ..writeAll(_wrapped(p.doc), '\n')
      ..writeln()
      ..writeln('  final ${p.type}? ${p.name};');
  }
  out
    ..writeln('\n  @override')
    ..writeln("  String get _type => '${layer.type}';")
    ..writeln('\n  @override')
    ..writeln('  void _write(_Properties to) => to');
  for (final p in properties) {
    out.writeln(
      p.ramp
          ? "    ..ramp('${p.json}', '${_rampOf(p.spec)}', ${p.name})"
          : "    ..set(_${p.part}, '${p.json}', ${p.name}, ${p.reads})",
    );
  }
  out
    ..writeln(';')
    ..writeln('}');
  return '$out';
}

String _rampOf(Map<String, Object?> spec) =>
    ((jsonMap(spec['expression'])['parameters']! as List).single as String);

Iterable<String> _wrapped(String text) sync* {
  var line = '  ///';
  for (final word in text.split(' ')) {
    if (line.length + word.length + 1 > 80) {
      yield line;
      line = '  ///';
    }
    line = '$line $word';
  }
  yield line;
}

String _camel(String name) =>
    name.replaceAllMapped(RegExp('-([a-z])'), (m) => m[1]!.toUpperCase());
