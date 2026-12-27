import 'dart:convert';
import 'dart:io';

/// What the tester said of a step and what was measured in it.
class Answer {
  Answer(this.title, {this.verdict = '', this.note = '', this.measured = ''});

  final String title;
  final String verdict, note, measured;

  Map<String, Object?> toJson() => {
    'title': title,
    'verdict': verdict,
    'note': note,
    'measured': measured,
  };

  static Answer of(Map<String, Object?> json) => Answer(
    json['title']! as String,
    verdict: json['verdict']! as String,
    note: json['note']! as String,
    measured: json['measured']! as String,
  );
}

/// A run of the check, on disk after every change, so a crash in the middle
/// is told of and the run goes on where it was.
class Record {
  Record(this._file);

  final File _file;
  final Map<int, Answer> answers = {};
  final List<String> facts = [];

  /// Faults the map, Flutter or Dart told of, each once, with its count.
  final Map<String, int> faults = {};
  int step = 0;
  bool started = false, finished = false;

  static Record open(String folder) {
    final record = Record(File('$folder/run.json'));
    try {
      final json = jsonDecode(record._file.readAsStringSync()) as Map;
      (json['answers'] as Map).forEach(
        (i, a) => record.answers[int.parse(i as String)] = Answer.of(
          (a as Map).cast(),
        ),
      );
      record.facts.addAll((json['facts'] as List).cast());
      record.faults.addAll((json['faults'] as Map).cast());
      record
        ..step = json['step'] as int
        ..started = json['started'] as bool
        ..finished = json['finished'] as bool;
    } on Object {
      return Record(record._file);
    }
    return record;
  }

  void save() => _file.writeAsStringSync(
    jsonEncode({
      'answers': {
        for (final MapEntry(:key, :value) in answers.entries)
          '$key': value.toJson(),
      },
      'facts': facts,
      'faults': faults,
      'step': step,
      'started': started,
      'finished': finished,
    }),
  );

  void clear() {
    answers.clear();
    facts.clear();
    faults.clear();
    step = 0;
    started = finished = false;
    save();
  }

  void fault(String what) {
    final line = what.split('\n').first;
    final short = line.length > 200 ? '${line.substring(0, 200)}...' : line;
    if (faults.length < 30 || faults.containsKey(short)) {
      faults[short] = (faults[short] ?? 0) + 1;
      save();
    }
  }

  String text() {
    final all = [
      for (final i in answers.keys.toList()..sort()) (i + 1, answers[i]!),
    ];
    int count(String verdict) =>
        all.where((a) => a.$2.verdict == verdict).length;
    return [
      'vmap phone test: ${count('fine')} fine, ${count('WRONG')} wrong, '
          '${count('skipped')} skipped',
      ...facts,
      'Frames: median/p99/slowest in ms. Late: longer than the screen waits. '
          'Empty patches and GPU behind: in how many frames.',
      '',
      for (final (i, a) in all) ...[
        '$i ${a.title}: ${a.verdict}${a.note.isEmpty ? '' : ' - ${a.note}'}',
        if (a.measured.isNotEmpty) '   ${a.measured}',
      ],
      if (faults.isNotEmpty) ...[
        '',
        'Faults told:',
        for (final MapEntry(:key, :value) in faults.entries) '$value x $key',
      ],
    ].join('\n');
  }
}
