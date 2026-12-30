import 'dart:convert';
import 'dart:io';

/// A fault the map, Flutter or Dart told of: how often, when it came first and
/// last, and where in the code the first came from.
class Fault {
  Fault(this.first, {this.where = const []}) : last = first;

  int count = 1;
  final String first;
  String last;
  final List<String> where;

  Map<String, Object?> toJson() => {
    'count': count,
    'first': first,
    'last': last,
    'where': where,
  };

  static Fault of(Map<String, Object?> json) =>
      Fault(
          json['first']! as String,
          where: (json['where']! as List).cast<String>(),
        )
        ..count = json['count']! as int
        ..last = json['last']! as String;
}

/// What the tester said of a step and what was measured in it.
class Answer {
  Answer(
    this.title, {
    this.verdict = '',
    this.note = '',
    this.measured = '',
    this.canvas = '',
    this.refused = 0,
  });

  final String title;

  /// Frames the GPU refused in the step while it went on drawing.
  final int refused;

  /// When the canvas renderer drew the step or a part of it, or empty when
  /// the GPU drew all of it.
  final String canvas;
  final String verdict, note, measured;

  Map<String, Object?> toJson() => {
    'title': title,
    'verdict': verdict,
    'note': note,
    'measured': measured,
    'canvas': canvas,
    'refused': refused,
  };

  static Answer of(Map<String, Object?> json) => Answer(
    json['title']! as String,
    verdict: json['verdict']! as String,
    note: json['note']! as String,
    measured: json['measured']! as String,
    canvas: json['canvas'] as String? ?? '',
    refused: json['refused'] as int? ?? 0,
  );
}

/// A run of the check, on disk after every change, so a crash in the middle
/// is told of and the run goes on where it was.
class Record {
  Record(this._file);

  final File _file;
  final Map<int, Answer> answers = {};
  final List<String> facts = [];

  /// Faults, each once for a step, by that step and what was said.
  final Map<String, Fault> faults = {};
  int step = 0;
  bool started = false, finished = false;

  /// Whether the run is the short tour.
  bool short = false;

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
      (json['faults'] as Map).forEach(
        (what, f) =>
            record.faults[what as String] = Fault.of((f as Map).cast()),
      );
      record
        ..step = json['step'] as int
        ..started = json['started'] as bool
        ..finished = json['finished'] as bool
        ..short = json['short'] as bool;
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
      'faults': {
        for (final MapEntry(:key, :value) in faults.entries)
          key: value.toJson(),
      },
      'step': step,
      'started': started,
      'finished': finished,
      'short': short,
    }),
  );

  void clear() {
    answers.clear();
    facts.clear();
    faults.clear();
    step = 0;
    started = finished = short = false;
    save();
  }

  /// Notes a fault of the step the run is at. [at] says when it came and
  /// [where] holds what is known of the place. One that comes in every frame
  /// is written down now and then only, as writing takes time itself. Returns
  /// the fault when it is new, for more to be added of its place.
  Fault? fault(String what, {String at = '', List<String> where = const []}) {
    final line = what.split('\n').first;
    final short = line.length > 200 ? '${line.substring(0, 200)}...' : line;
    final key = 'Step ${step + 1}: $short';
    final known = faults[key];
    if (known != null) {
      known
        ..count += 1
        ..last = at;
      if (known.count % 50 == 0) save();
      return null;
    }
    if (faults.length >= 40) return null;
    final fault = faults[key] = Fault(at, where: [...where]);
    save();
    return fault;
  }

  /// The lines of [stack] that say most: the first ones, and the first of the
  /// map's own code when they are further down.
  static List<String> placesOf(StackTrace? stack) {
    if (stack == null) return const [];
    final lines = [
      for (final line in '$stack'.trim().split('\n'))
        if (line.trim() case final l
            when l.isNotEmpty && l != '<asynchronous suspension>')
          l.replaceAll(RegExp(r'\s+'), ' '),
    ];
    final own = lines
        .skip(4)
        .where((l) => l.contains('package:vmap') || l.contains('phone_test'));
    return [...lines.take(4), ...own.take(6)];
  }

  String text() {
    final all = [
      for (final i in answers.keys.toList()..sort()) (i + 1, answers[i]!),
    ];
    int count(String verdict) =>
        all.where((a) => a.$2.verdict == verdict).length;
    final refused = all.where((a) => a.$2.refused > 0);
    return [
      'vmap phone test${short ? ', short tour' : ''}: ${count('fine')} fine, ${count('WRONG')} wrong, '
          '${count('skipped')} skipped'
          '${count('played') > 0 ? ', ${count('played')} played by itself and judged by nobody' : ''}'
          '${count('ENDED') > 0 ? ', THE APP ENDED IN ${count('ENDED')}' : ''}',
      ...facts,
      if (all.any((a) => a.$2.canvas.isNotEmpty))
        'THE GPU RENDERER GAVE UP in ${all.where((a) => a.$2.canvas.isNotEmpty).length} '
            'steps, marked CANVAS: what was seen there says nothing of the GPU '
            'renderer.',
      if (refused.isNotEmpty)
        'The GPU refused ${refused.fold(0, (n, a) => n + a.$2.refused)} frames '
            'in ${refused.length} steps and was asked again.',
      'Frames: median/p99/slowest in ms. Late: longer than the screen waits. '
          'Empty patches and GPU behind: in how many frames.',
      '',
      for (final (i, a) in all) ...[
        '$i ${a.title}: ${a.verdict}'
            '${a.canvas.isEmpty ? '' : ' [CANVAS, not the GPU: ${a.canvas}]'}'
            '${a.note.isEmpty ? '' : ' - ${a.note}'}',
        if (a.refused > 0) '   ${a.refused} frames refused by the GPU',
        if (a.measured.isNotEmpty) '   ${a.measured}',
      ],
      if (faults.isNotEmpty) ...[
        '',
        'Faults told:',
        for (final MapEntry(:key, value: f) in faults.entries) ...[
          '${f.count} x $key',
          if (f.first.isNotEmpty)
            '   ${f.first == f.last ? f.first : '${f.first} to ${f.last}'}',
          for (final line in f.where) '   $line',
        ],
      ],
    ].join('\n');
  }
}
