/// The MapLibre style spec as npm has it, for the tools that read it.
library;

import 'dart:convert';
import 'dart:io';

/// The version tool/style_spec_version.txt names.
String pinnedStyleSpec() =>
    File('$toolFolder/style_spec_version.txt').readAsStringSync().trim();

String get toolFolder => File.fromUri(Platform.script).parent.path;

/// The names in tool/style_spec_gaps.tsv, which vmap does not read.
Set<String> styleSpecGaps() => {
  for (final line in File('$toolFolder/style_spec_gaps.tsv').readAsLinesSync())
    if (line.contains('\t')) line.split('\t').first,
};

Map<String, Object?> jsonMap(Object? value) =>
    value is Map<String, Object?> ? value : const {};

/// The spec's latest.json, out of its npm package.
Future<Map<String, Object?>> fetchStyleSpec(String version) async {
  const registry =
      'https://registry.npmjs.org/@maplibre/maplibre-gl-style-spec';
  final about = jsonDecode(utf8.decode(await _get('$registry/$version')));
  final tar = gzip.decode(
    await _get(jsonMap(jsonMap(about)['dist'])['tarball']! as String),
  );
  for (var at = 0; at + 512 <= tar.length && tar[at] != 0;) {
    final header = tar.sublist(at, at + 512);
    String field(int from, int length) => ascii.decode(
      header.sublist(from, from + length).takeWhile((c) => c != 0).toList(),
    );
    final size = int.parse(field(124, 12).trim(), radix: 8);
    if (field(0, 100) == 'package/dist/latest.json') {
      return jsonMap(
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
