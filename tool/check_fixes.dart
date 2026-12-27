/// Runs `dart fix` over tool/fixes/before.dart, code written for 0.31, and
/// compares what comes out with after.dart beside it, which has to build.
///
///     dart run tool/check_fixes.dart            check
///     dart run tool/check_fixes.dart --write    write after.dart anew
library;

import 'dart:io';

const _built = 'build/fixes';

Future<void> main(List<String> arguments) async {
  final folder = Directory('$_built/lib')..createSync(recursive: true);
  File('$_built/pubspec.yaml').writeAsStringSync('''
name: vmap_fixes
publish_to: none

environment:
  sdk: ">=3.13.0 <4.0.0"

dependencies:
  flutter:
    sdk: flutter
  vmap:
    path: ../..
''');
  File('$_built/analysis_options.yaml').writeAsStringSync('');
  final code = File('tool/fixes/before.dart').copySync('${folder.path}/a.dart');

  await _run('flutter', ['pub', 'get']);
  await _run('dart', ['fix', '--apply', '--code=deprecated_member_use']);
  await _run('dart', ['format', 'lib']);
  await _run('dart', ['analyze', '--fatal-infos']);

  final after = File('tool/fixes/after.dart');
  if (arguments.contains('--write')) {
    code.copySync(after.path);
    return;
  }
  if (code.readAsStringSync().trim() == after.readAsStringSync().trim()) {
    return stdout.writeln('dart fix moves the old names as it should.');
  }
  stderr.writeln('dart fix wrote ${code.path}, which is not ${after.path}.');
  exit(1);
}

Future<void> _run(String program, List<String> arguments) async {
  final result = await Process.run(
    program,
    arguments,
    workingDirectory: _built,
    runInShell: Platform.isWindows,
  );
  if (result.exitCode == 0) return;
  stderr
    ..writeln('$program ${arguments.join(' ')} failed in $_built:')
    ..write(result.stdout)
    ..write(result.stderr);
  exit(1);
}
