import 'dart:convert';
import 'dart:io';

import 'worker_hash.dart';

/// Compiles the script that builds tiles off the page's thread in a browser
/// into `assets/vmap_worker.js`, which vmap ships and loads by itself.
/// Run it from the package root after changing anything under `lib`:
///
///     dart run tool/build_web_worker.dart
///
/// It does nothing when the worker was compiled from this very code by this
/// Flutter, unless told to with `--force`.
///
/// `--flutter <directory>` names the Flutter SDK when `flutter` is not on
/// the PATH and `FLUTTER_ROOT` is unset.
Future<void> main(List<String> arguments) async {
  String? option(String name) {
    final at = arguments.indexOf(name);
    return at < 0 || at + 1 >= arguments.length ? null : arguments[at + 1];
  }

  const output = 'assets/vmap_worker.js';
  final root =
      option('--flutter') ??
      Platform.environment['FLUTTER_ROOT'] ??
      await _flutterRoot();
  if (root == null) {
    stderr.writeln('Flutter was not found. Pass --flutter <directory>.');
    exit(2);
  }
  final header = workerHeader(workerSourceHash(Directory('lib')));
  final stamp = File('.dart_tool/vmap/worker.stamp');
  String made() =>
      '$header\n${_madeWith(root)}\n'
      '${fingerprint(File(output).readAsBytesSync())}';
  if (!arguments.contains('--force') &&
      stamp.existsSync() &&
      File(output).existsSync() &&
      stamp.readAsStringSync() == made()) {
    stdout.writeln('$output is up to date.');
    exit(0);
  }
  final sdk = '$root/bin/cache/flutter_web_sdk';
  if (!File('$sdk/libraries.json').existsSync()) {
    final flutter = Platform.isWindows
        ? '$root/bin/flutter.bat'
        : '$root/bin/flutter';
    final precache = await Process.run(flutter, ['precache', '--web']);
    if (precache.exitCode != 0) {
      stderr.write(precache.stderr);
      exit(precache.exitCode);
    }
  }
  final entry = File('.dart_tool/vmap/worker_entry.dart')
    ..createSync(recursive: true)
    ..writeAsStringSync(
      "import 'package:vmap/src/web_worker.dart';\n\n"
      'void main() => runVmapWorker();\n',
    );
  final dart = Platform.isWindows
      ? '$root/bin/cache/dart-sdk/bin/dart.exe'
      : '$root/bin/dart';
  final result = await Process.run(dart, [
    'compile',
    'js',
    '-O3',
    '--no-source-maps',
    '--libraries-spec=$sdk/libraries.json',
    '--platform-binaries=$sdk/kernel',
    '-o',
    output,
    entry.path,
  ]);
  stdout.write(result.stdout);
  stderr.write(result.stderr);
  final leftover = File('$output.deps');
  if (leftover.existsSync()) leftover.deleteSync();
  if (result.exitCode == 0) {
    final script = File(output);
    script.writeAsStringSync('$header\n${script.readAsStringSync()}');
    stamp.writeAsStringSync(made());
  }
  exit(result.exitCode);
}

/// The engine and the packages the worker is compiled with.
String _madeWith(String root) {
  final packages = File('.dart_tool/package_config.json');
  final config = jsonDecode(packages.readAsStringSync()) as Map;
  final where = [
    for (final package in config['packages'] as List)
      '${(package as Map)['rootUri']}',
  ]..sort();
  return '${File('$root/bin/cache/engine.stamp').readAsStringSync().trim()} '
      '${fingerprint(utf8.encode(where.join(' ')))}';
}

Future<String?> _flutterRoot() async {
  try {
    final result = await Process.run('flutter', ['--version', '--machine']);
    if (result.exitCode != 0) return null;
    final json = jsonDecode(result.stdout as String) as Map<String, dynamic>;
    return json['flutterRoot'] as String?;
  } on Object {
    return null;
  }
}
