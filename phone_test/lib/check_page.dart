import 'dart:async';
import 'dart:developer' show Timeline;
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:ui' show FramePhase, FrameTiming;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vmap/vmap.dart';

import 'auto.dart';
import 'director.dart';
import 'fingers.dart';
import 'gpu_memory.dart';
import 'mappings.dart';
import 'measure.dart';
import 'phone.dart';
import 'record.dart';
import 'scenes.dart';
import 'steps.dart';

/// When the memory is read while the map rests after a part of the long run.
final _restReadings = [for (var i = 1; i <= 4; i++) longPart * (i / 6)];

/// The steps, one after the other, over one map.
class CheckPage extends StatefulWidget {
  const CheckPage({
    required this.phone,
    required this.record,
    required this.onDone,
    this.auto,
    super.key,
  });

  final Phone phone;
  final Record record;
  final VoidCallback onDone;

  /// Plays the steps without anybody there.
  final Auto? auto;

  static int _stepBegan = Timeline.now;

  /// The time since the step began.
  static String when() =>
      '${((Timeline.now - _stepBegan) / 1e6).toStringAsFixed(1)} s in';

  @override
  State<CheckPage> createState() => _CheckPageState();
}

enum _Offline { ready, loading, waiting, showing }

class _CheckPageState extends State<CheckPage>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final Record _record = widget.record;
  late final steps = _record.short ? shortTour : fullTour;
  late int _at = math.min(_record.step, steps.length - 1);
  CheckStep get _step => steps[_at];

  late final _controller = VmapController(_step.camera);
  late final _config = VmapConfig(
    cache: VmapCache('${widget.phone.folder}/seen'),
  );
  late final _offlineConfig = VmapConfig(
    cache: VmapCache('${widget.phone.folder}/kept'),
  );

  Director? _director;
  Scene? _scene;
  late final Ticker _ticker = createTicker(_tick);

  final List<FrameTiming> _frames = [];

  /// Since a frame was last told of as shown.
  final _sinceShown = Stopwatch()..start();
  SlowPaints _slow = SlowPaints();
  double _interval = 1000000 / 60;
  int _began = 0, _reused = 0, _holes = 0, _shadows = 0;
  int? _firstDrawn, _firstShown, _whole;
  late final int _opened = Timeline.now;

  int _taps = 0;
  bool _closing = false;

  _Offline _offline = _Offline.ready;
  StreamSubscription<VmapRegionProgress>? _download;
  double _share = 0;
  String? _problem;
  bool _online = true;
  Timer? _poll;

  int? _left, _back;
  double? _away;
  int? _backShown;

  VmapStyle? _shown;
  final List<String> _readings = [];
  bool _playedOnce = false;

  Timer? _rest;
  int _part = 0;
  bool _still = false;
  bool _longDone = false;
  final List<String> _heat = [];

  @override
  void initState() {
    super.initState();
    _opened;
    WidgetsBinding.instance
      ..addObserver(this)
      ..addTimingsCallback(_timed)
      ..addPersistentFrameCallback(_drawn);
    WidgetsBinding.instance.addPostFrameCallback((_) => _begin());
  }

  @override
  void dispose() {
    WidgetsBinding.instance
      ..removeObserver(this)
      ..removeTimingsCallback(_timed);
    _director?.stop();
    _poll?.cancel();
    oneFrameWaits(false);
    _rest?.cancel();
    _download?.cancel();
    _ticker.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _timed(List<FrameTiming> timings) {
    _sinceShown
      ..reset()
      ..start();
    _frames.addAll(timings);
    if (_firstShown == null) {
      if (_firstDrawn case final drawn?) {
        _firstShown = _shownAfter(timings, drawn);
        if (_firstShown case final shown?) {
          _fact('First map picture ${_ms(shown - _opened)} ms after its start');
        }
      }
    }
    if (_back case final back? when _backShown == null) {
      _backShown = _shownAfter(timings, back);
      if (_backShown != null && mounted) setState(() {});
    }
  }

  static int? _shownAfter(List<FrameTiming> timings, int micros) => timings
      .map((t) => t.timestampInMicroseconds(FramePhase.rasterFinish))
      .where((shown) => shown >= micros)
      .firstOrNull;

  static int _ms(int micros) => (micros / 1000).round();

  /// When this step was first and last seen drawn with the canvas.
  String? _canvasFrom;
  int _refused = 0;
  bool _canvasNow = false;

  void _watchRenderer() {
    final canvas = _controller.engine?.drawingWith == VmapRenderer.canvas;
    if (canvas) _canvasFrom ??= CheckPage.when();
    if (canvas == _canvasNow) return;
    _canvasNow = canvas;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
  }

  void _drawn(Duration _) {
    if (mounted) {
      _watchRenderer();
      if (_controller.engine?.stats.timings case final timings?) {
        _slow.take(timings, Timeline.now - _began);
      }
    }
    if (!mounted || _firstDrawn != null) return;
    final stats = _controller.engine?.stats;
    if (stats != null && stats.tilesDrawn > 0) _firstDrawn = Timeline.now;
  }

  void _idle() {
    _readMemoryAtRest();
    if (_whole != null || _at > 0) return;
    _whole = Timeline.now;
    _fact('All of the first view after ${_ms(_whole! - _opened)} ms');
  }

  /// Reads the memory once for a flat and once for a tilted map, when it has
  /// been at rest for three seconds.
  void _readMemoryAtRest() {
    final camera = _controller.camera;
    if (camera.pitch > 1 && camera.pitch < 20) return;
    final what =
        'Memory with the first ${camera.pitch > 1 ? 'tilted' : 'flat'} '
        'map at rest';
    bool read() => _record.facts.any((fact) => fact.startsWith(what));
    if (read()) return;
    _rest?.cancel();
    _rest = Timer(const Duration(seconds: 3), () async {
      if (!mounted || _controller.camera != camera) return;
      final title = _step.title;
      final memory = await memoryNow();
      if (read()) return;
      _record
        ..facts.add('$what for 3 s ($title): $memory')
        ..save();
    });
  }

  void _fact(String what) {
    if (_record.step > 0) return;
    _record
      ..facts.add(what)
      ..save();
  }

  void _begin() {
    if (!mounted) return;
    _interval = 1000000 / math.max(View.of(context).display.refreshRate, 30);
    _director?.stop();
    _director = null;
    _controller.stop();
    _controller.camera = _step.camera;
    _record
      ..step = _at
      ..save();
    _taps = 0;
    CheckPage._stepBegan = Timeline.now;
    _canvasFrom = null;
    _refused = 0;
    _shown = null;
    _readings.clear();
    _playedOnce = false;
    _left = _back = _backShown = null;
    _away = null;
    _offline = _Offline.ready;
    _problem = null;
    _scene = _step.scene?.call();
    _ticker.stop();
    if (_scene case final scene?) {
      scene.tick(0);
      unawaited(_ticker.start());
      if (scene.followed case final followed?) {
        unawaited(_controller.follow(followed));
      }
    }
    if (_step.kind == StepKind.offline) unawaited(_look());
    _measureFrom();
    if (_step.kind == StepKind.long) unawaited(_runLong());
    setState(() {});
    _play();
    if (widget.auto case final auto?) unawaited(_playThrough(auto));
  }

  void _measureFrom() {
    _frames.clear();
    _began = Timeline.now;
    _controller.engine?.stats.resetTimers();
    _slow = SlowPaints();
    _reused = _controller.engine?.stats.gpuFramesReused ?? 0;
    _holes = 0;
    _shadows = _controller.engine?.stats.shadowsDrawn ?? 0;
  }

  void _play() {
    final script = _step.play;
    if (script == null) return;
    final told = <String>{};
    _readings.clear();
    final director = _director = Director(
      _controller,
      onStyle: (style) {
        if (mounted) setState(() => _shown = style);
      },
      onRead: (when) async {
        if (!told.add(when)) return;
        final reading = await _reading();
        if (mounted) _readings.add('\n      $when: $reading');
      },
      onRound: () {
        if (mounted && !_playedOnce) setState(() => _playedOnce = true);
      },
    );
    unawaited(
      director.play(script).then((_) {
        if (mounted && identical(director, _director)) setState(() {});
      }),
    );
    setState(() {});
  }

  void _tick(Duration time) => _scene?.tick(time.inMicroseconds / 1e6);

  Frames _framesTo(int end) {
    final frames = Frames();
    for (final t in _frames) {
      final start = t.timestampInMicroseconds(FramePhase.buildStart);
      if (start < _began || start > end) continue;
      frames.add(
        t.buildDuration.inMicroseconds,
        t.rasterDuration.inMicroseconds,
        _interval,
        at: start - _began,
      );
    }
    return frames;
  }

  Future<void> _answer(String verdict, {String note = '', int? at}) async {
    if (_closing) return;
    setState(() => _closing = true);
    final end = at ?? Timeline.now;
    final engine = _controller.engine;
    final stats = engine?.stats;
    final reused = (stats?.gpuFramesReused ?? 0) - _reused;
    final holes = _holes + (stats?.timings.framesWithHoles ?? 0);
    final paints = _step.paints && stats != null
        ? paintsOf(stats.timings, _slow, shadows: stats.shadowsDrawn - _shadows)
        : null;
    final overLong = _slow.overLong;
    _watchRenderer();
    final canvas = switch (_canvasFrom) {
      null => '',
      final from when _canvasNow => 'from $from to the end',
      final from => 'from $from for a while',
    };
    _director?.stop();
    _controller.stop();
    _ticker.stop();
    // Flutter tells of frames up to a second after they were shown.
    await Future<void>.delayed(const Duration(milliseconds: 1100));
    final long = _step.kind == StepKind.long;
    final memory = await memoryNow();
    if (!mounted) return;
    final frames = long ? null : _framesTo(end);
    _record.answers[_at] = Answer(
      _step.title,
      verdict: verdict,
      note: note,
      canvas: canvas,
      refused: _refused,
      measured: [
        if (frames != null) '$frames',
        memory,
        if (reused > 0) 'GPU behind in $reused',
        if (holes > 0) 'empty patches in $holes',
        if (_step.kind == StepKind.pins) '$_taps pin taps',
        if (_step.kind == StepKind.background && _away != null)
          'away ${_away!.toStringAsFixed(0)} s, picture '
              '${_backShown == null ? 'not seen' : 'after ${_ms(_backShown! - _back!)} ms'}',
        ..._heat,
        ..._readings,
        if (frames?.overLong case final frames?) '\n      $frames',
        if (!long && overLong != null) '\n      $overLong',
        if (paints != null && !long) '\n      $paints',
      ].join('; '),
    );
    _heat.clear();
    _record
      ..step = _at + 1
      ..save();
    if (widget.auto case final auto?) {
      auto.result(_record.text());
      await _takePictures(auto);
      if (!mounted) return;
    }
    _closing = false;
    _go(widget.auto?.next(_at + 1) ?? _at + 1);
  }

  void _go(int to) {
    _download?.cancel();
    _download = null;
    if (to >= steps.length) {
      widget.onDone();
      return;
    }
    setState(() => _at = to);
    WidgetsBinding.instance.addPostFrameCallback((_) => _begin());
  }

  /// Does the step without anybody there and goes on to the next.
  Future<void> _playThrough(Auto auto) async {
    final at = _at;
    bool here() => mounted && _at == at && !_closing;
    Future<bool> until(bool Function() done, {required int seconds}) async {
      final waited = Stopwatch()..start();
      while (here() && !done() && waited.elapsed.inSeconds < seconds) {
        await Future<void>.delayed(const Duration(milliseconds: 200));
      }
      return here() && done();
    }

    Future<void> rest(int seconds) =>
        Future<void>.delayed(Duration(seconds: seconds));

    final fingers = Fingers(View.of(context));
    auto.tell('step ${at + 1} of ${steps.length}: ${_step.title}');
    var verdict = 'played', note = '';
    switch (_step.kind) {
      case StepKind.long:
        await until(() => _longDone, seconds: 3600);
      case StepKind.offline:
        if (_offline == _Offline.ready) _keep();
        await until(() => _offline == _Offline.waiting, seconds: 180);
        if (here() && _offline == _Offline.waiting) auto.tell('no network');
        if (await until(() => _offline == _Offline.showing, seconds: 60)) {
          await rest(8);
        } else {
          (verdict, note) = ('skipped', 'the network stayed on');
        }
      case StepKind.background:
        auto.tell('leave');
        if (await until(() => _away != null, seconds: 120)) {
          await rest(4);
        } else {
          (verdict, note) = ('skipped', 'nobody left the app');
        }
      case _ when _step.play != null:
        await until(
          () => _playedOnce || (_director?.stopped ?? true),
          seconds: 240,
        );
      case _ when _step.fingers != null:
        await rest(3);
        if (here()) await _step.fingers!(fingers);
        await rest(1);
      case _:
        await rest(_step.scene == null ? 8 : 15);
    }
    if (here()) await _answer(verdict, note: note);
  }

  /// After the step is measured, as a picture holds up the frames.
  Future<void> _takePictures(Auto auto) async {
    final name =
        '${'${_at + 1}'.padLeft(2, '0')}-'
        '${_step.title.toLowerCase().replaceAll(RegExp('[^a-z0-9]+'), '-')}';
    Future<void> take(String name) async {
      final waited = Stopwatch()..start();
      // The counts are those of the last frame painted, which may take seconds
      // to be shown.
      var rests = false;
      var quiet = 0;
      do {
        await Future<void>.delayed(const Duration(milliseconds: 700));
        if (!mounted) return;
        final stats = _controller.engine?.stats;
        rests =
            stats != null &&
            stats.tilesDrawn > 0 &&
            stats.tilesLoading + stats.resourcesLoading == 0 &&
            !stats.busy &&
            _sinceShown.elapsed.inSeconds >= 10;
        final whole =
            stats != null &&
            stats.tilesDrawn > 0 &&
            stats.tilesLoading + stats.resourcesLoading == 0;
        quiet = whole ? quiet + 1 : 0;
        if (quiet == 2) await auto.picture('$name-early');
        if (quiet == 10) await auto.picture('$name-later');
      } while (!rests && waited.elapsed.inSeconds < 120);
      final camera = _controller.camera;
      _record.facts.add(
        'Picture $name after ${waited.elapsed.inSeconds} s, '
        '${rests ? 'at rest' : 'still busy'}: '
        '${camera.center.latitude}, ${camera.center.longitude}, '
        'zoom ${camera.zoom}, bearing ${camera.bearing}, pitch ${camera.pitch}',
      );
      try {
        await auto.picture(name);
      } on Object catch (e) {
        _record.fault('Picture $name: $e', at: CheckPage.when());
      }
    }

    await take(name);
    for (final (look, style) in _step.looks) {
      if (!mounted) return;
      setState(() => _shown = style);
      await Future<void>.delayed(const Duration(seconds: 3));
      await take('$name-$look');
    }
  }

  Future<void> _answerWithNote(String verdict) async {
    final at = Timeline.now;
    final note = await showDialog<String>(
      context: context,
      builder: (context) => const _NoteDialog(),
    );
    if (note != null && mounted) await _answer(verdict, note: note, at: at);
  }

  Future<void> _look() async {
    try {
      final kept = await VmapOffline(_offlineConfig).regions();
      if (!mounted || _offline != _Offline.ready) return;
      if (kept.any((r) => r.name == sulaymaniyah.name && r.complete)) {
        _waitForNoNetwork();
      }
    } on Object catch (e) {
      if (mounted) setState(() => _problem = '$e');
    }
  }

  void _keep() => setState(() {
    _problem = null;
    _offline = _Offline.loading;
    _download = VmapOffline(_offlineConfig)
        .download(sulaymaniyah)
        .listen(
          (p) => setState(() {
            _share = p.fraction;
            if (p.region case final kept?) {
              if (kept.complete) {
                _waitForNoNetwork();
              } else {
                _problem = '${p.failed} files are missing. Try again.';
                _offline = _Offline.ready;
              }
            }
          }),
          onError: (Object e) {
            _record.fault('Offline: $e', at: CheckPage.when());
            setState(() {
              _problem = '$e';
              _offline = _Offline.ready;
            });
          },
        );
  });

  void _waitForNoNetwork() {
    setState(() => _offline = _Offline.waiting);
    _poll?.cancel();
    _poll = Timer.periodic(const Duration(seconds: 2), (_) => _tryNetwork());
  }

  Future<void> _tryNetwork() async {
    bool online;
    try {
      final socket = await Socket.connect(
        'tiles.openfreemap.org',
        443,
        timeout: const Duration(milliseconds: 1500),
      );
      socket.destroy();
      online = true;
    } on Object {
      online = false;
    }
    if (!mounted) return;
    final showing =
        _step.kind == StepKind.offline &&
        _offline == _Offline.waiting &&
        !online;
    if (online && _step.kind != StepKind.offline) _poll?.cancel();
    setState(() {
      _online = online;
      if (showing) _offline = _Offline.showing;
    });
    if (showing) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _measureFrom());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) _left = Timeline.now;
    if (state == AppLifecycleState.resumed) {
      if (_left case final left?) {
        _back = Timeline.now;
        _backShown = null;
        _away = (_back! - left) / 1e6;
        _left = null;
        if (mounted) setState(() {});
      }
    }
  }

  /// Goes through the parts of the long run. While the map rests nothing on
  /// the page may change, or the GPU is never idle.
  Future<void> _runLong() async {
    bool over() => !mounted || _closing;
    _longDone = false;
    _heat.clear();
    _heat.add('\n   start: ${await Phone.heat()}, ${await _reading()}');
    for (final (i, part) in longParts.indexed) {
      if (over()) return;
      oneFrameWaits(part.oneFrame);
      setState(() {
        _part = i;
        _still = false;
      });
      _controller.camera = part.start;
      _nextPart();
      final director = _director = Director(_controller);
      unawaited(director.play(part.play));
      var most = 0;
      final sampler = Timer.periodic(
        const Duration(milliseconds: 250),
        (_) => most = math.max(most, ProcessInfo.currentRss),
      );
      await Future<void>.delayed(longPart);
      sampler.cancel();
      if (over()) return;
      final end = Timeline.now;
      final frames = _framesTo(end);
      final overLong = _slow.overLong;
      final stats = _controller.engine?.stats;
      final paints = stats == null
          ? ''
          : paintsOf(
              stats.timings,
              _slow,
              shadows: stats.shadowsDrawn - _shadows,
            );
      final reading = await _reading();
      final heat = await Phone.heat();
      // The part that holds the most.
      final largest = i == 1 ? (await _mappings()).largest() : null;
      if (over()) return;
      _heat.add(
        '\n   Part ${i + 1}, ${part.name}: $frames; $heat'
        '\n      moving: $reading; most resident ${most >> 20} MB, '
        'now ${ProcessInfo.currentRss >> 20}'
        '${[frames.overLong, overLong, paints].nonNulls.map((s) => '\n      $s').join()}'
        '${largest == null ? '' : '\n      largest mappings: ${largest.join('; ')}'}',
      );
      director.stop();
      _controller
        ..stop()
        ..camera = longRest;
      setState(() => _still = true);
      final still = Stopwatch()..start();
      _nextPart();
      for (final at in _restReadings) {
        await Future<void>.delayed(at - still.elapsed);
        if (over()) return;
        final reading = await _reading();
        if (over()) return;
        _heat.add(
          '\n      still ${at.inSeconds} s: $reading; '
          'resident ${ProcessInfo.currentRss >> 20} MB; '
          '${_frames.length} frames since it stopped',
        );
      }
      oneFrameWaits(false);
    }
    setState(() => _longDone = true);
  }

  void _nextPart() {
    _holes += _controller.engine?.stats.timings.framesWithHoles ?? 0;
    final holes = _holes, reused = _reused;
    _measureFrom();
    _holes = holes;
    _reused = reused;
  }

  Future<String> _reading() async {
    final memory = await memoryNow();
    return '$memory; ${(await _mappings()).summary()}';
  }

  /// Read apart, as the list can be long and reading it must not hold a frame.
  static Future<Mappings> _mappings() => Isolate.run(() {
    try {
      return Mappings.of(File('/proc/self/smaps').readAsLinesSync());
    } on Object catch (e) {
      return Mappings.of(const [])..fault = '$e';
    }
  });

  void _error(VmapError error) {
    final expected =
        _step.kind == StepKind.offline && _offline == _Offline.showing ||
        !_online;
    if (expected) return;
    final gpu = error.kind == VmapErrorKind.gpu;
    if (gpu && error.willRetry) _refused++;
    final said = !gpu
        ? '$error'
        : error.willRetry
        ? 'Frame refused, asked again: $error'
        : 'GPU renderer gave up: $error';
    final fault = _record.fault(said, at: CheckPage.when());
    if (fault != null && gpu) {
      unawaited(_addState(fault));
    }
  }

  Future<void> _addState(Fault fault) async {
    fault.where.addAll(await Phone.log());
    _record.save();
    fault.where.insert(0, 'with ${await memoryNow()}');
    _record.save();
  }

  bool get _answerable => switch (_step.kind) {
    StepKind.offline => _offline == _Offline.showing,
    StepKind.background => _away != null,
    StepKind.long => _longDone,
    StepKind.once => _playedOnce,
    _ => true,
  };

  String get _text => switch (_step.kind) {
    StepKind.offline => switch (_offline) {
      _Offline.ready =>
        'First keep the map of Sulaymaniyah on the phone. It takes a few '
            'megabytes.',
      _Offline.loading => 'Keeping it: ${(_share * 100).round()}%',
      _Offline.waiting =>
        'Now switch on flight mode, and Wi-Fi off if it stays on. '
            'This step goes on by itself.',
      _Offline.showing =>
        'There is no network, and this is drawn from the phone. Move and '
            'zoom in: streets and names should be there all over the town.',
    },
    StepKind.pins => '${_step.text}\n\nPin taps: $_taps',
    StepKind.background when _away != null =>
      'You were away for ${_away!.round()} seconds. Is the map whole?',
    StepKind.long when _longDone =>
      'Done. How does the back of the phone feel?',
    StepKind.long =>
      '${_step.text}\n\nPart ${_part + 1} of ${longParts.length}: '
          '${_still ? 'still' : 'moving'}',
    _ => _step.text,
  };

  static final _pins = [
    for (var i = 0; i < 25; i++)
      LatLng(
        erbil.latitude + (i ~/ 5 - 2) * 0.006,
        erbil.longitude + (i % 5 - 2) * 0.007,
      ),
  ];

  @override
  Widget build(BuildContext context) {
    final offline =
        _step.kind == StepKind.offline && _offline == _Offline.showing;
    return Scaffold(
      resizeToAvoidBottomInset: false,
      body: Stack(
        children: [
          MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: false),
            child: IgnorePointer(
              ignoring:
                  !_answerable &&
                  (_step.kind == StepKind.long || _step.kind == StepKind.once),
              child: Vmap(
                controller: _controller,
                config: offline ? _offlineConfig : _config,
                style: _shown ?? _step.style,
                limits: const VmapLimits(maxPitch: 85),
                customLayers: _scene?.layers ?? const [],
                markers: [
                  if (_step.kind == StepKind.pins)
                    for (final point in _pins)
                      VmapMarker(
                        point: point,
                        width: 44,
                        height: 44,
                        alignment: Alignment.topCenter,
                        onTap: () => setState(() => _taps++),
                        child: const Icon(
                          Icons.location_on,
                          size: 44,
                          color: Color(0xFFD93025),
                        ),
                      ),
                ],
                onIdle: _idle,
                onError: _error,
                onCameraMoveStarted: (reason) {
                  if (reason == VmapMoveReason.gesture) _director?.stop();
                },
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                _card(),
                const Spacer(),
                _buttons(),
                const SizedBox(height: 28),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _card() => Card(
    margin: const EdgeInsets.all(10),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${_at + 1} of ${steps.length}: ${_step.title}',
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
          ),
          const SizedBox(height: 4),
          Text(_text, style: const TextStyle(fontSize: 14.5, height: 1.35)),
          if (!_online && _step.kind != StepKind.offline)
            const Text(
              '\nSwitch the network on again first.',
              style: TextStyle(color: Color(0xFFB3261E), fontSize: 14.5),
            ),
          if (_canvasNow)
            const Text(
              '\nThe GPU gave up. A slower, plainer way draws this now.',
              style: TextStyle(color: Color(0xFFB3261E), fontSize: 14.5),
            ),
          if (_problem case final problem?)
            Text(problem, style: const TextStyle(color: Color(0xFFB3261E))),
          if (_step.kind == StepKind.offline && _offline == _Offline.ready)
            TextButton(onPressed: _keep, child: const Text('Keep the map')),
          if (_offline == _Offline.loading)
            LinearProgressIndicator(value: _share),
          if ((_director?.stopped ?? false) &&
              !_closing &&
              _step.kind != StepKind.long)
            TextButton(onPressed: _play, child: const Text('Play it again')),
        ],
      ),
    ),
  );

  Widget _buttons() {
    final usable = _answerable && !_closing;
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 10),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Row(
          spacing: 6,
          children: [
            Expanded(
              child: FilledButton(
                onPressed: usable ? () => _answer('fine') : null,
                child: const Text('Fine'),
              ),
            ),
            Expanded(
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFB3261E),
                ),
                onPressed: usable ? () => _answerWithNote('WRONG') : null,
                child: const Text('Wrong'),
              ),
            ),
            IconButton(
              tooltip: 'Fine, with a word',
              onPressed: usable ? () => _answerWithNote('fine') : null,
              icon: const Icon(Icons.edit_note),
            ),
            TextButton(
              onPressed: _closing ? null : () => _answer('skipped'),
              child: const Text('Skip'),
            ),
          ],
        ),
      ),
    );
  }
}

class _NoteDialog extends StatefulWidget {
  const _NoteDialog();

  @override
  State<_NoteDialog> createState() => _NoteDialogState();
}

class _NoteDialogState extends State<_NoteDialog> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('What did you see?'),
    content: TextField(
      controller: _text,
      autofocus: true,
      maxLines: null,
      decoration: const InputDecoration(hintText: 'A word is enough, or none'),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Back'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, _text.text.trim()),
        child: const Text('Save'),
      ),
    ],
  );
}
