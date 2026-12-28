import 'dart:async';

import 'package:flutter/foundation.dart';

import 'gpu_shim/gpu.dart' as gpu;

/// The depths and samples passes are done with, for the next pass that wants
/// the same, in this map or the one after it. Made anew for each map, their
/// names on OpenGL ES go round between the thread that frees them and the one
/// that draws, and Android's emulator then drew a map into the depth of the
/// light map before it, cut to that one's size.
final spares = Spares._();

class Spares {
  Spares._();

  final List<({Object key, Object spare, Duration since})> _held = [];
  final Stopwatch _clock = Stopwatch()..start();
  Timer? _timer;
  bool _closed = false;

  /// How long a spare waits to be taken.
  static const lingers = Duration(seconds: 3);

  @visibleForTesting
  int get length => _held.length;

  /// What was given for [key] last, or what [make] makes.
  T take<T extends Object>(Object key, T Function() make) {
    final at = _held.lastIndexWhere((held) => held.key == key);
    return at < 0 ? make() : _held.removeAt(at).spare as T;
  }

  /// Keeps [spare], which no pass is drawn with any more. A browser's
  /// textures are let go one by one, so there it does nothing.
  void give(Object key, Object? spare) {
    if (kIsWeb || spare == null) return;
    _held.add((key: key, spare: spare, since: _clock.elapsed));
    _wait(lingers);
  }

  /// Lets go of them all at once, for a GPU short of memory.
  void clear() => _held.clear();

  /// Has the spares collected once they waited, for a map that closed and
  /// may leave an app that makes no garbage.
  void closed() => _closed = _closed || _held.isNotEmpty;

  // In the root zone, so that a widget test sees no timer left.
  void _wait(Duration time) =>
      _timer ??= Zone.root.run(() => Timer(time, _drop));

  void _drop() {
    _timer = null;
    final now = _clock.elapsed;
    final last = switch (_held.firstOrNull?.spare) {
      (samples: final gpu.Texture samples, depth: _) => samples,
      final other => other,
    };
    _held.removeWhere((held) => now - held.since >= lingers);
    if (_held.isNotEmpty) {
      _wait(lingers - (now - _held.first.since));
    } else if (_closed) {
      _closed = false;
      if (last != null) gpu.collectSoon(last);
    }
  }
}
