/// Holds vmap to every name in the MapLibre style spec: each one is read
/// somewhere in lib, or listed in tool/style_spec_gaps.tsv with why not. A
/// name counts as read when lib holds it as a string, so it cannot tell a
/// name read well from one read badly. Generated files do not count: they
/// are written from the spec itself.
///
///     dart run tool/check_spec.dart [version]
///
/// Without a version it checks the one in tool/style_spec_version.txt;
/// `latest` checks the newest on npm.
library;

import 'dart:io';

import 'style_spec.dart';

Future<void> main(List<String> args) async {
  final version = args.isNotEmpty ? args.first : pinnedStyleSpec();
  final spec = await fetchStyleSpec(version);
  final names = _names(spec);
  final source = [
    for (final file in Directory(
      '$toolFolder/../lib',
    ).listSync(recursive: true))
      if (file is File &&
          file.path.endsWith('.dart') &&
          !file.path.endsWith('.g.dart'))
        file.readAsStringSync(),
  ].join('\n');
  final endings = {
    for (final m in RegExp(
      r"\$(?:\w+|\{[\w.]+\})(-[a-z-]+)'",
    ).allMatches(source))
      m[1]!,
  };
  bool read(String name) =>
      source.contains("'$name'") ||
      _layerTypes.any(
        (type) =>
            name.startsWith('$type-') &&
            endings.contains(name.substring(type.length)),
      );

  final gaps = styleSpecGaps();
  bool listed(String name, String place) =>
      gaps.contains(name) ||
      gaps.contains('$place.$name') ||
      place.startsWith('value of ') && gaps.contains(place.substring(9));
  final problems = [
    for (final MapEntry(key: name, value: places) in names.entries)
      if (!read(name))
        for (final place in places)
          if (!listed(name, place)) 'not read and not listed: $place.$name',
    for (final gap in gaps)
      if (gap.split('.') case [final place, final name])
        if (names[name]?.contains(place) ?? false)
          ...const <String>[]
        else
          'listed but not in the spec: $gap'
      else if (!names.containsKey(gap))
        'listed but not in the spec: $gap'
      else if (read(gap))
        'listed but read: $gap',
  ];
  stdout.writeln(
    'style spec $version: ${names.length} names, '
    '${names.keys.where(read).length} read, ${gaps.length} listed',
  );
  problems.forEach(stdout.writeln);
  exit(problems.isEmpty ? 0 : 1);
}

const _layerTypes = [
  'background', 'fill', 'line', 'circle', 'heatmap', 'fill-extrusion',
  'symbol', 'icon', 'text', 'raster', 'hillshade', 'color-relief', //
];

/// Each property, expression and named value of [spec], with where it stands.
Map<String, Set<String>> _names(Map<String, Object?> spec) {
  final names = <String, Set<String>>{};
  void add(String name, String place) => (names[name] ??= {}).add(place);
  final groups = spec.keys.where(
    (key) =>
        const {
          r'$root', 'layer', 'light', 'sky', 'terrain', 'projection', //
          'transition',
        }.contains(key) ||
        key.startsWith(RegExp('source_|layout_|paint_')),
  );
  for (final group in groups) {
    for (final MapEntry(key: name, :value) in jsonMap(spec[group]).entries) {
      if (name == '*') continue;
      add(name, group);
      final values = jsonMap(value)['values'];
      if (values is Map) {
        for (final v in values.keys) {
          add('$v', 'value of $name');
        }
      }
    }
  }
  for (final name in jsonMap(jsonMap(spec['expression_name'])['values']).keys) {
    add(name, 'expression');
  }
  for (final name in jsonMap(
    jsonMap(spec['interpolation_name'])['values'],
  ).keys) {
    add(name, 'interpolation');
  }
  for (final name in jsonMap(jsonMap(spec['filter_operator'])['values']).keys) {
    add(name, 'filter');
  }
  return names;
}
