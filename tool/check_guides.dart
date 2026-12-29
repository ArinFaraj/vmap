/// Compiles the Dart code in the guides and READMEs, runs their whole
/// programs and tests as widget tests, and follows the links between pages.
///
///     dart run tool/check_guides.dart
///
/// A block that imports something is a whole file. Any other is a piece of
/// one: it is put in a function that knows the names in tool/guides/names.dart.
library;

import 'dart:io';

const _built = 'build/guides';

Future<void> main() async {
  final pages = [
    File('README.md'),
    File('vmap_flutter_map/README.md'),
    for (final file in Directory('doc/guides').listSync().whereType<File>())
      if (file.path.endsWith('.md')) file,
  ]..sort((a, b) => a.path.compareTo(b.path));

  final broken = [for (final page in pages) ..._brokenLinks(page)];
  final places = _write(pages);

  await _run('flutter', ['pub', 'get']);
  final checked = await Future.wait([
    _analyze(places),
    _run('flutter', ['test', '--no-pub', '--reporter', 'failures-only']),
  ]);

  broken.forEach(stderr.writeln);
  if (broken.isNotEmpty || !checked.every((ok) => ok)) exit(1);
  stdout.writeln('${places.length} pieces of code compile and run.');
}

Future<bool> _run(String program, List<String> arguments) async {
  final process = await Process.start(
    program,
    arguments,
    workingDirectory: _built,
    mode: ProcessStartMode.inheritStdio,
    runInShell: Platform.isWindows,
  );
  return await process.exitCode == 0;
}

/// Tells what the analyzer finds by the page and line it is on.
Future<bool> _analyze(Map<String, (String, int)> places) async {
  final result = await Process.run(
    'dart',
    ['analyze', '--format=machine'],
    workingDirectory: _built,
    runInShell: Platform.isWindows,
  );
  final found = RegExp(
    r'^(\w+)\|\w+\|(\w+)\|(.+)\|(\d+)\|\d+\|\d+\|(.*)$',
    multiLine: true,
  ).allMatches('${result.stdout}').toList();
  for (final match in found) {
    final [severity, code, path, line, message] = match.groups([1, 2, 3, 4, 5]);
    final at = path!.replaceAll(r'\', '/').split('$_built/').last;
    final (page, first) = places[at] ?? (at, 0);
    stderr.writeln(
      '$severity $page:${first + int.parse(line!)} $message $code',
    );
  }
  if (result.exitCode != 0 && found.isEmpty) stderr.write(result.stderr);
  return result.exitCode == 0 && found.isEmpty;
}

/// Writes a package of every block of code, and gives the page each file of it
/// comes from, with what to add to a line of the file for the line there.
Map<String, (String, int)> _write(List<File> pages) {
  for (final part in ['lib', 'test']) {
    final folder = Directory('$_built/$part');
    if (folder.existsSync()) folder.deleteSync(recursive: true);
    folder.createSync(recursive: true);
  }
  void write(String path, String text) =>
      File('$_built/$path').writeAsStringSync(text);
  write('pubspec.yaml', File('tool/guides/pubspec.yaml').readAsStringSync());
  write(
    'analysis_options.yaml',
    'include: package:flutter_lints/flutter.yaml\n'
        'linter: {rules: {avoid_print: false}}\n',
  );
  write('lib/names.dart', File('tool/guides/names.dart').readAsStringSync());

  final places = <String, (String, int)>{};
  final programs = <String>[];
  for (final page in pages) {
    final name = page.path
        .replaceAll('.md', '')
        .replaceAll(RegExp('[^a-zA-Z]+'), '_')
        .toLowerCase();
    for (final (line, code) in _blocks(page.readAsLinesSync())) {
      final whole = code.any((l) => l.startsWith('import '));
      final test = code.any((l) => l.contains('package:flutter_test/'));
      final file = '${name}_$line';
      final path = test ? 'test/${file}_test.dart' : 'lib/$file.dart';
      write(path, whole ? '${code.join('\n')}\n' : _inFunction(code));
      places[path] = (
        page.path,
        line - (whole ? 1 : _before.split('\n').length),
      );
      if (whole && !test && code.any((l) => l.contains('runApp('))) {
        programs.add(file);
      }
    }
  }
  write('test/programs_test.dart', _programsTest(programs));
  return places;
}

/// The Dart blocks of a page, without their indent, each with the number of
/// its first line.
Iterable<(int, List<String>)> _blocks(List<String> lines) sync* {
  final fence = RegExp(r'^( *)```dart\s*$');
  for (var i = 0; i < lines.length; i++) {
    final indent = fence.firstMatch(lines[i])?.group(1);
    if (indent == null) continue;
    final code = <String>[];
    final first = i + 2;
    while (lines[++i].trim() != '```') {
      final line = lines[i];
      code.add(line.startsWith(indent) ? line.substring(indent.length) : line);
    }
    yield (first, code);
  }
}

const _before =
    '// ignore_for_file: type=lint, unused_import, unused_local_variable\n'
    "import 'package:flutter_map/flutter_map.dart' hide MapEvent;\n"
    "import 'package:material_ui/material_ui.dart';\n"
    "import 'package:path_provider/path_provider.dart';\n"
    "import 'package:vmap/moving.dart';\n"
    "import 'package:vmap/vmap.dart';\n"
    "import 'package:vmap_flutter_map/vmap_flutter_map.dart';\n"
    "import 'names.dart';\n\n"
    'Future<void> piece() async {\n';

/// [code] as the body of a function, each expression made a statement.
String _inFunction(List<String> code) {
  final out = StringBuffer(_before);
  var depth = 0;
  for (final line in code) {
    final comment = line.indexOf(RegExp('(^| )// '));
    final text = (comment < 0 ? line : line.substring(0, comment)).trimRight();
    depth += RegExp(r'[(\[{]').allMatches(text).length;
    depth -= RegExp(r'[)\]}]').allMatches(text).length;
    final ends = depth == 0 && text.endsWith(')');
    out.writeln(ends ? '$text;' : text);
  }
  out.writeln('}');
  return '$out';
}

String _programsTest(List<String> programs) =>
    '''
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/vmap.dart';
import 'package:vmap_flutter_map/vmap_flutter_map.dart';

${[for (final p in programs) "import 'package:vmap_guides/$p.dart' as $p;"].join('\n')}

void main() {
  void shows(String name, Function program) => testWidgets(name, (tester) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => '.dart_tool/guides',
    );
    await tester.pumpWidget(const SizedBox());
    await program();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(
      find.byWidgetPredicate((w) => w is Vmap || w is VmapLayer),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

${[for (final p in programs) "  shows('$p', $p.main);"].join('\n')}
}
''';

/// The links of [page] to files and headings that are not there.
Iterable<String> _brokenLinks(File page) sync* {
  final text = page.readAsStringSync();
  for (final match in RegExp(r'\]\(([^)\s]+)\)').allMatches(text)) {
    final link = match.group(1)!;
    if (link.contains('://') || link.startsWith('mailto:')) continue;
    final [path, ...heading] = link.split('#');
    final target = path.isEmpty ? page.uri : page.uri.resolve(path);
    final file = File.fromUri(target);
    if (!file.existsSync() && !Directory.fromUri(target).existsSync()) {
      yield '${page.path}: no file for $link';
    } else if (heading.isNotEmpty &&
        !_headings(file).contains(heading.single)) {
      yield '${page.path}: no heading for $link';
    }
  }
}

/// The names GitHub gives the headings of [page].
Set<String> _headings(File page) => {
  for (final line in page.readAsLinesSync())
    if (RegExp('^#+ ').hasMatch(line))
      line
          .replaceFirst(RegExp('^#+ '), '')
          .toLowerCase()
          .replaceAll(RegExp(r'[^\w\- ]'), '')
          .replaceAll(' ', '-'),
};
