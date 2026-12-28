import 'dart:typed_data';

import 'package:flutter/foundation.dart' show visibleForTesting;

import 'gpu_shim/gpu.dart' as gpu;
import 'make_texture.dart';

/// A texture of the premultiplied RGBA [pixels].
gpu.Texture pixelTexture(int width, int height, ByteData pixels) {
  if (debugPixelRefusals > 0) {
    debugPixelRefusals--;
    throw StateError('refused');
  }
  return makeTexture(
    gpu.StorageMode.hostVisible,
    width,
    height,
    format: gpu.PixelFormat.r8g8b8a8UNormInt,
  )..overwrite(pixels);
}

/// How many of the next [pixelTexture]s fail, as on a GPU out of memory.
@visibleForTesting
int debugPixelRefusals = 0;

/// When what the device refused is asked for again: after a second, and each
/// time after twice as long, a few times.
class Retry {
  static const _most = 6;

  final Stopwatch _since = Stopwatch();
  int _times = 0;

  /// Whether it was refused and is to be asked for again now.
  bool get due => switch (wait) {
    null => false,
    final wait => _since.elapsed >= wait,
  };

  /// How long after it was refused it is asked for again, or null when it is
  /// not.
  Duration? get wait =>
      _times > 0 && _times < _most ? first * (1 << (_times - 1)) : null;

  @visibleForTesting
  static Duration first = const Duration(seconds: 1);

  /// Notes that it was refused. Returns whether that is news, as it is again
  /// after a minute without.
  bool refused() {
    if (_since.elapsed > const Duration(minutes: 1)) _times = 0;
    _since
      ..reset()
      ..start();
    return ++_times == 1;
  }

  /// Notes that it was had, or that something else is asked for.
  void done() => _times = 0;
}
