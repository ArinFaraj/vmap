import 'dart:typed_data';

import 'package:flutter/foundation.dart' show visibleForTesting;

import '../style/color.dart';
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

/// As [pixelTexture], with up to three smaller ones under it, each half the
/// size, where the sides can be halved so often and the device takes them.
gpu.Texture mippedTexture(int width, int height, ByteData pixels) {
  var levels = 1;
  while (levels < 4 && (width | height) & ((1 << levels) - 1) == 0) {
    levels++;
  }
  if (levels == 1 || !gpu.gpuContext.doesSupportManuallyMippedTextures) {
    return pixelTexture(width, height, pixels);
  }
  final texture = makeTexture(
    gpu.StorageMode.hostVisible,
    width,
    height,
    format: gpu.PixelFormat.r8g8b8a8UNormInt,
    mipLevelCount: levels,
  )..overwrite(pixels);
  var from = Uint32List.sublistView(pixels);
  for (var level = 1; level < levels; level++) {
    from = halved(from, width >> (level - 1), height >> (level - 1));
    texture.overwrite(ByteData.sublistView(from), mipLevel: level);
  }
  return texture;
}

/// The pixels [from], [width] by [height], each two by two of them averaged.
@visibleForTesting
Uint32List halved(Uint32List from, int width, int height) {
  final w = width ~/ 2, h = height ~/ 2;
  final out = Uint32List(w * h);
  for (var y = 0, to = 0; y < h; y++) {
    var a = y * 2 * width, b = a + width;
    for (var x = 0; x < w; x++, a += 2, b += 2) {
      final p = from[a], q = from[a + 1], r = from[b], s = from[b + 1];
      // Two bytes of each at a time, with room between them for the sum.
      const even = 0x00FF00FF, half = 0x00020002;
      final low = (p & even) + (q & even) + (r & even) + (s & even) + half;
      final high =
          (p >>> 8 & even) +
          (q >>> 8 & even) +
          (r >>> 8 & even) +
          (s >>> 8 & even) +
          half;
      out[to++] = low >>> 2 & even | (high >>> 2 & even) << 8;
    }
  }
  return out;
}

/// One pixel textures of plain colours, each made once. A colour that fades or
/// follows the zoom is another one in every frame, so they start over after
/// [most].
class PlainTextures {
  static const most = 16;

  final Map<int, gpu.Texture> _made = {};

  @visibleForTesting
  int get length => _made.length;

  gpu.Texture of(Rgba color) {
    final argb = color.toArgb();
    if (_made[argb] case final made?) return made;
    final a = color.a.clamp(0.0, 1.0);
    int byte(double v) => (v.clamp(0.0, 1.0) * a * 255).round();
    final pixel = ByteData(4)
      ..setUint8(0, byte(color.r))
      ..setUint8(1, byte(color.g))
      ..setUint8(2, byte(color.b))
      ..setUint8(3, (a * 255).round());
    final texture = pixelTexture(1, 1, pixel);
    if (_made.length >= most) _made.clear();
    return _made[argb] = texture;
  }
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
