/// Holds vmap to every name in the MapLibre style spec: each one is read
/// somewhere in lib, or listed in tool/style_spec_gaps.tsv with why not. A
/// name counts as read when lib holds it as a string, so it cannot tell a
/// name read well from one read badly.
///
///     dart run tool/check_spec.dart [version]
///
/// Without a version it checks the one in tool/style_spec_version.txt;
/// `latest` checks the newest on npm.
library;

import 'dart:convert';
import 'dart:io';

Future<void> main(List<String> args) async {
  final tool = File.fromUri(Platform.script).parent.path;
  final version = args.isNotEmpty
      ? args.first
      : File('$tool/style_spec_version.txt').readAsStringSync().trim();
  final spec = await _fetch(version);
  final names = _names(spec);
  final source = [
    for (final file in Directory('$tool/../lib').listSync(recursive: true))
      if (file is File && file.path.endsWith('.dart')) file.readAsStringSync(),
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

  final gaps = {
    for (final line in File('$tool/style_spec_gaps.tsv').readAsLinesSync())
      if (line.contains('\t')) line.split('\t').first,
  };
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
    for (final MapEntry(key: name, :value) in _map(spec[group]).entries) {
      if (name == '*') continue;
      add(name, group);
      final values = _map(value)['values'];
      if (values is Map) {
        for (final v in values.keys) {
          add('$v', 'value of $name');
        }
      }
    }
  }
  for (final name in _map(_map(spec['expression_name'])['values']).keys) {
    add(name, 'expression');
  }
  for (final name in _map(_map(spec['interpolation_name'])['values']).keys) {
    add(name, 'interpolation');
  }
  for (final name in _map(_map(spec['filter_operator'])['values']).keys) {
    add(name, 'filter');
  }
  return names;
}

Map<String, Object?> _map(Object? value) =>
    value is Map<String, Object?> ? value : const {};

/// The spec's latest.json, out of its npm package.
Future<Map<String, Object?>> _fetch(String version) async {
  const registry =
      'https://registry.npmjs.org/@maplibre/maplibre-gl-style-spec';
  final about = jsonDecode(utf8.decode(await _get('$registry/$version')));
  final tar = gzip.decode(
    await _get(_map(_map(about)['dist'])['tarball']! as String),
  );
  for (var at = 0; at + 512 <= tar.length && tar[at] != 0;) {
    final header = tar.sublist(at, at + 512);
    String field(int from, int length) => ascii.decode(
      header.sublist(from, from + length).takeWhile((c) => c != 0).toList(),
    );
    final size = int.parse(field(124, 12).trim(), radix: 8);
    if (field(0, 100) == 'package/dist/latest.json') {
      return _map(
        jsonDecode(utf8.decode(tar.sublist(at + 512, at + 512 + size))),
      );
    }
    at += 512 + (size + 511) ~/ 512 * 512;
  }
  throw StateError('no dist/latest.json in $version');
}

Future<List<int>> _get(String url) async {
  final client = HttpClient()..findProxy = HttpClient.findProxyFromEnvironment;
  try {
    final response = await (await client.getUrl(Uri.parse(url))).close();
    if (response.statusCode != 200) {
      throw HttpException('${response.statusCode}', uri: Uri.parse(url));
    }
    return [for (final chunk in await response.toList()) ...chunk];
  } finally {
    client.close();
  }
}
