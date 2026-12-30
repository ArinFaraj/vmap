import 'dart:async';
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
// ignore: implementation_imports
import 'package:vmap/src/platform/io.dart' show imageReading;

import 'auto.dart';
import 'check_page.dart';
import 'gpu_memory.dart';
import 'phone.dart';
import 'record.dart';
import 'steps.dart';

const commit = String.fromEnvironment('COMMIT', defaultValue: 'unknown');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  final phone = await Phone.read();
  final ended = await Phone.ended();
  final record = Record.open(phone.folder);
  final report = FlutterError.onError;
  FlutterError.onError = (details) {
    record.fault(
      'Flutter: ${details.exceptionAsString()}',
      at: CheckPage.when(),
      where: [
        if (details.context case final doing?) doing.toDescription(),
        ...Record.placesOf(details.stack),
      ],
    );
    report?.call(details);
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    record.fault(
      'Dart: $error',
      at: CheckPage.when(),
      where: Record.placesOf(stack),
    );
    return false;
  };
  final auto = Auto.of(phone.tour, phone.shared);
  final app = PhoneTest(phone: phone, record: record, ended: ended, auto: auto);
  runApp(auto == null ? app : RepaintBoundary(key: auto.shown, child: app));
}

class PhoneTest extends StatefulWidget {
  const PhoneTest({
    required this.phone,
    required this.record,
    this.ended = const [],
    this.auto,
    super.key,
  });

  final Phone phone;
  final Record record;
  final List<List<String>> ended;
  final Auto? auto;

  @override
  State<PhoneTest> createState() => _PhoneTestState();
}

class _PhoneTestState extends State<PhoneTest> {
  late final Record _record = widget.record;
  bool _running = false, _settling = false;
  final Future<String> _memoryAtOpening = memoryNow();
  Heat? _heat;
  int? _appStart;

  @override
  void initState() {
    super.initState();
    SchedulerBinding.instance.addPostFrameCallback((_) async {
      final about = await Phone.read();
      _appStart = about.about['startedMsAgo'] as int?;
    });
    unawaited(_feel());
    if (widget.auto case final auto?) unawaited(_playAlone(auto));
  }

  /// The ends of the app before this run that Android kept more of than a
  /// line, native crashes first. They stay when a newer build is installed.
  Iterable<List<String>> get _crashes {
    final told = widget.ended.where((end) => end.length > 1);
    bool native(List<String> end) => end.first.startsWith('native crash');
    return told
        .where(native)
        .followedBy(told.where((end) => !native(end)))
        .take(3);
  }

  /// Starts the tour as soon as the app is up. A step in which the app ended
  /// is not tried again, or it might never get past it.
  Future<void> _playAlone(Auto auto) async {
    await Future<void>.delayed(const Duration(seconds: 3));
    if (!mounted) return;
    if (!auto.resumes || !_record.started) {
      return _start(short: auto.tour == 'short', from: auto.next(0));
    }
    final steps = _record.short ? shortTour : fullTour;
    if (_record.step < steps.length) {
      final last = widget.ended.firstOrNull ?? const ['unknown'];
      _record
        ..fault('App ended: ${last.first}', where: last.skip(1).toList())
        ..answers[_record.step] = Answer(
          steps[_record.step].title,
          verdict: 'ENDED',
        )
        ..step = auto.next(_record.step + 1)
        ..save();
    }
    if (_record.step < steps.length) {
      setState(() => _running = true);
    } else {
      await _finished();
    }
  }

  Future<void> _feel() async {
    final heat = await Phone.heat();
    if (mounted) setState(() => _heat = heat);
  }

  Future<void> _start({required bool short, int from = 0}) async {
    _record
      ..clear()
      ..step = from
      ..short = short;
    final about = widget.phone.about;
    final view = View.of(context);
    final size = view.physicalSize;
    _record
      ..started = true
      ..facts.addAll([
        'vmap $commit, ${about['model']}, ${about['chip']}, '
            '${about['android'] == null ? 'no phone' : 'Android ${about['android']}'}',
        'Flutter draws with ${about['renderer'] ?? 'an unknown renderer'}, '
            'screen ${size.width.round()} x ${size.height.round()} at '
            '${view.display.refreshRate.round()} Hz',
        'At the start: $_heat',
        if (_appStart case final ms?) 'App open after $ms ms',
        for (final end in _crashes)
          'Before this run it ended: ${end.join('\n   ')}',
      ])
      ..save();
    void tell(String fact) => _record
      ..facts.add(fact)
      ..save();
    _tellOfOpening();
    tell('Memory when the app opened: ${await _memoryAtOpening}');
    tell('Memory before the first map: ${await memoryNow()}');
    if (!mounted) return;
    setState(() => _running = true);
  }

  void _tellOfOpening() {
    final opened = widget.phone.opened;
    if (opened < 2) return;
    _record
      ..facts.add(
        'OPENED $opened TIMES IN ONE PROCESS: the memory figures do not '
        'compare. Please close the app fully and go through it again.',
      )
      ..save();
  }

  void _resume() {
    _tellOfOpening();
    if (_record.step < (_record.short ? shortTour : fullTour).length) {
      final last = widget.ended.firstOrNull ?? const ['unknown'];
      _record.fault('App ended: ${last.first}', where: last.skip(1).toList());
    }
    setState(() => _running = true);
  }

  Future<void> _finished() async {
    if (!_record.finished) {
      _record
        ..facts.add(
          'At the end: ${await Phone.heat()}, '
          '${await memoryNow()}',
        )
        ..facts.add('Heights read: ${imageReading?.name ?? 'none'}')
        ..finished = true
        ..save();
      if (!mounted) return;
      setState(() {
        _running = false;
        _settling = true;
      });
      await _settle();
      if (!_settling) return;
    }
    widget.auto
      ?..result(_record.text())
      ..tell('done');
    if (mounted) setState(() => _running = _settling = false);
  }

  /// Reads what stays in memory without a map, until the result is asked for.
  Future<void> _settle() async {
    final size = View.of(context).physicalSize;
    void tell(String fact) {
      if (!mounted || !_settling) return;
      _record
        ..facts.add(fact)
        ..save();
    }

    await Future<void>.delayed(const Duration(seconds: 10));
    tell('Memory 10 s after the map was gone: ${await memoryNow()}');
    await Future<void>.delayed(const Duration(seconds: 20));
    tell('Memory 30 s after the map was gone: ${await memoryNow()}');
    if (!mounted || !_settling) return;
    try {
      await probeGpuMemory(size.width.round(), size.height.round(), tell);
    } catch (error) {
      tell('The graphics memory was not tried: $error');
    }
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'vmap phone test',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(colorSchemeSeed: const Color(0xFF1F6FEB)),
    home: _running
        ? CheckPage(
            phone: widget.phone,
            record: _record,
            auto: widget.auto,
            onDone: () => unawaited(_finished()),
          )
        : _settling
        ? _measuring(
            'All steps are done.\nMeasuring memory for one more minute.',
            skip: () => setState(() => _settling = false),
          )
        : _record.finished
        ? ResultPage(record: _record, onAgain: () => setState(_record.clear))
        : _intro(),
  );

  Widget _measuring(String text, {VoidCallback? skip}) => Scaffold(
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 16,
        children: [
          Text(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 16, height: 1.4),
          ),
          if (skip != null)
            TextButton(
              onPressed: skip,
              child: const Text('Skip to the result'),
            ),
        ],
      ),
    ),
  );

  Widget _intro() {
    final cut = _record.started;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 16,
              children: [
                const Text(
                  'vmap phone test',
                  style: TextStyle(fontSize: 28, fontWeight: FontWeight.w600),
                ),
                Text(
                  'The short tour has ${shortTour.length} steps, the full one '
                  '${fullTour.length}: about three and nine minutes. Both end '
                  'with a long run of seven minutes, for which the phone is left '
                  'alone. Each step shows a map and says what to look at. Say '
                  'Fine or Wrong, and add a word if you like.\n\n'
                  'The app measures speed, memory and heat meanwhile. It sends '
                  'them nowhere: at the end you copy or share the result '
                  'yourself.\n\n'
                  'Use a good network and unplug the charger.',
                  style: const TextStyle(fontSize: 16, height: 1.4),
                ),
                if (_heat?.saving ?? false)
                  const Text(
                    'Power saving is on and makes everything slower. Switch it '
                    'off first.',
                    style: TextStyle(color: Color(0xFFB3261E), fontSize: 16),
                  ),
                if (widget.phone.opened > 1) ...[
                  const Text(
                    'The app was open before and the phone kept it. Close it '
                    'here and open it again first, or the memory figures do '
                    'not compare.',
                    style: TextStyle(color: Color(0xFFB3261E), fontSize: 16),
                  ),
                  const FilledButton.tonal(
                    onPressed: Phone.close,
                    child: Text('Close the app'),
                  ),
                ],
                if (cut)
                  FilledButton(
                    onPressed: _resume,
                    child: Text('Go on with step ${_record.step + 1}'),
                  ),
                if (cut)
                  OutlinedButton(
                    onPressed: () => _start(short: true),
                    child: const Text('Short tour from the start'),
                  )
                else
                  FilledButton(
                    onPressed: () => _start(short: true),
                    child: const Text('Short tour'),
                  ),
                OutlinedButton(
                  onPressed: () => _start(short: false),
                  child: Text(cut ? 'Full tour from the start' : 'Full tour'),
                ),
                const Text(
                  'vmap $commit',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.black54),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class ResultPage extends StatelessWidget {
  const ResultPage({required this.record, required this.onAgain, super.key});

  final Record record;
  final VoidCallback onAgain;

  @override
  Widget build(BuildContext context) {
    final text = record.text();
    return Scaffold(
      appBar: AppBar(title: const Text('Result')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: SelectableText(text, style: const TextStyle(height: 1.4)),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            spacing: 8,
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: () => Phone.share(text),
                  child: const Text('Share'),
                ),
              ),
              Expanded(
                child: FilledButton.tonal(
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: text));
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context)
                        .showSnackBar(const SnackBar(content: Text('Copied')));
                  },
                  child: const Text('Copy'),
                ),
              ),
              TextButton(onPressed: onAgain, child: const Text('Again')),
            ],
          ),
        ),
      ),
    );
  }
}
