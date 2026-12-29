import 'dart:developer' show Timeline;

import 'thread_time.dart' if (dart.library.js_interop) 'thread_time_web.dart';

/// Whether the engine marks its work on the timeline. Off unless built with
/// `--dart-define=VMAP_TIMELINE=true`: a mark takes time in release builds
/// too, and on the web each one is a `performance.mark`.
const bool tracing = bool.fromEnvironment('VMAP_TIMELINE');

/// Where one frame's time went, by the names of [traced].
final FrameParts frameParts = FrameParts();

class FrameParts {
  final Stopwatch _clock = Stopwatch()..start();
  final Map<String, int> _spent = {};
  int _cpu = 0, _inner = 0;

  /// Starts a frame.
  void begin() {
    _spent.clear();
    _inner = 0;
    _cpu = threadMicros();
  }

  T _time<T>(String name, T Function() work) {
    final started = _clock.elapsedMicroseconds, outer = _inner;
    _inner = 0;
    try {
      return work();
    } finally {
      final took = _clock.elapsedMicroseconds - started;
      _spent[name] = (_spent[name] ?? 0) + took - _inner;
      _inner = outer + took;
    }
  }

  /// The parts that took a tenth of a millisecond, each without the parts
  /// within it, and how long this thread ran since [begin]: a frame that took
  /// longer than that was held up.
  String describe() => [
    for (final MapEntry(:key, :value) in _spent.entries)
      if (value >= 100) '${key.split('.').last}=$value',
    if (_cpu > 0) 'cpu=${threadMicros() - _cpu}',
  ].join(' ');
}

/// [work], timed for [frameParts], and on the timeline as [name] when
/// [tracing].
T traced<T>(String name, T Function() work) => frameParts._time(
  name,
  tracing ? () => Timeline.timeSync(name, work) : work,
);

/// A moment on the timeline called [name], when [tracing].
void traceInstant(String name, Map<String, Object?> Function() arguments) {
  if (tracing) Timeline.instantSync(name, arguments: arguments());
}

/// The timeline's clock in microseconds, zero unless [tracing].
int get traceNow => tracing ? Timeline.now : 0;
