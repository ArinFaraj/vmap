/// Prints the plan's table of target numbers from what tool/targets.sh left
/// in a directory. A part that was not run is left out.
///
///     dart run tool/targets.dart <out dir>
library;

import 'dart:convert';
import 'dart:io';

void main(List<String> args) {
  final out = args.single;
  final tool = File.fromUri(Platform.script).parent.path;
  Object? read(String name) {
    final file = File('$out/$name');
    return file.existsSync() ? jsonDecode(file.readAsStringSync()) : null;
  }

  Set<String> listed(String name) => {
    for (final line in File('$tool/$name').readAsLinesSync())
      if (line.contains('\t')) line.split('\t').first,
  };
  void row(String what, String now, String target) =>
      stdout.writeln('| $what | $now | $target |');

  stdout.writeln('| What | Now | Target |\n| --- | --- | --- |');
  if (read('views/results.json') case final Map<String, Object?> views) {
    double at(String view, List<String> path) {
      Object? value = views[view];
      for (final key in path) {
        value = (value! as Map)[key];
      }
      return (value! as num).toDouble();
    }

    double count(String view, String what) =>
        at(view, ['moving', 'counts', what]);
    double paint(String view) => at(view, ['moving', 'paintMedianMs']);
    final tiles = at('paris-flat', ['tiles']).round();
    row(
      '$tiles Paris tiles on the GPU',
      '${(at('paris-flat', ['tileBytes']) / 1e6).toStringAsFixed(1)} MB',
      '70 MB',
    );
    final [written, unlabelled] = [
      for (final view in ['paris-tilted', 'paris-tilted-nolabels'])
        (count(view, 'writeBytes') / 1e3).round(),
    ];
    row(
      'Bytes written a moving frame, Paris tilted',
      '$written KB, $unlabelled without symbols',
      '130 KB',
    );
    row(
      'Dart heap a moving frame, Paris tilted',
      '${(at('paris-tilted', ['heapBytes']) / 1e6).toStringAsFixed(2)} MB',
      '0.5 MB',
    );
    final share = 1 - paint('paris-tilted-nolabels') / paint('paris-tilted');
    row(
      "Labels' share of a moving frame, Paris tilted",
      '${(share * 100).round()}%',
      '25%',
    );
    row(
      'Uniform binds, New York',
      '${count('new-york', 'uniformBinds').round()}',
      '300',
    );
    row('Draws, New York', '${count('new-york', 'draws').round()}', '250');
  }
  if (read('web.json') case {'ratio': final num ratio}) {
    row(
      'First full picture on the web against MapLibre',
      '${ratio.toStringAsFixed(1)} times',
      '1.5 times',
    );
  }
  if (read('suite/results.json') case final List<Object?> tests) {
    final failed = {
      for (final test in tests.cast<Map<String, Object?>>())
        if (test['ok'] != true) test['id']! as String,
    };
    final outside = listed('render_suite_out_of_scope.tsv');
    final scoped = tests.length - outside.length;
    row(
      'MapLibre suite, all tests',
      '${tests.length - failed.length} of ${tests.length}',
      '1,510 at 1.0',
    );
    row(
      'MapLibre suite, tests in scope',
      '${scoped - failed.difference(outside).length} of $scoped',
      '',
    );
    row(
      'Named faults a user would notice',
      '${failed.intersection(listed('render_suite_faults.tsv')).length} tests',
      '10',
    );
  }
  if (read('size.json') case {
    'with': final int with_,
    'without': final int without,
  }) {
    row(
      'Size vmap adds to a Linux app, compressed',
      '${((with_ - without) / 1e6).toStringAsFixed(1)} MB',
      '1.8 MB',
    );
  }
}
