import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:web/web.dart' as web;

/// Whether a canvas gives back the pixels it was given. Browsers that guard
/// against fingerprinting change some of them a little, and one step of a
/// height tile's first channel is 256 metres.
final bool canvasIsExact = _canvasIsExact();

bool _canvasIsExact() {
  const side = 128;
  final random = math.Random(1);
  final noise = Uint8ClampedList(side * side * 4);
  for (var i = 0; i < noise.length; i++) {
    noise[i] = i % 4 == 3 ? 255 : random.nextInt(256);
  }
  final drawn = web.OffscreenCanvas(side, side);
  (drawn.getContext('2d')! as web.OffscreenCanvasRenderingContext2D)
      .putImageData(web.ImageData(noise.toJS, side, side.toJS), 0, 0);
  final read = canvasPixels(drawn, side, side);
  for (var i = 0; i < noise.length; i++) {
    if (read[i] != noise[i]) return false;
  }
  return true;
}

/// [picture]'s premultiplied RGBA pixels by way of a canvas.
Uint8List canvasPixels(web.CanvasImageSource picture, int width, int height) {
  final canvas = web.OffscreenCanvas(width, height);
  final context =
      canvas.getContext('2d', {'willReadFrequently': true}.jsify())!
          as web.OffscreenCanvasRenderingContext2D;
  context.drawImage(picture, 0, 0);
  final pixels = Uint8List.sublistView(
    context.getImageData(0, 0, width, height).data.toDart,
  );
  // Its memory goes now, not when the browser next collects garbage.
  canvas
    ..width = 0
    ..height = 0;
  for (var i = 0; i < pixels.length; i += 4) {
    final a = pixels[i + 3];
    if (a == 255) continue;
    pixels
      ..[i] = (pixels[i] * a + 127) ~/ 255
      ..[i + 1] = (pixels[i + 1] * a + 127) ~/ 255
      ..[i + 2] = (pixels[i + 2] * a + 127) ~/ 255;
  }
  return pixels;
}

/// [picture]'s premultiplied RGBA pixels, to the bit where the browser has a
/// way: as a frame of video when [canvasIsExact] is false. A frame holds the
/// colours as the picture does, so that one has to be premultiplied itself.
Future<Uint8List> exactPixels(
  web.CanvasImageSource picture,
  int width,
  int height,
) async {
  if (!canvasIsExact && globalContext.has('VideoFrame')) {
    try {
      return await _framePixels(picture, width, height);
    } on Object {
      // A browser may know the name alone.
    }
  }
  return canvasPixels(picture, width, height);
}

Future<Uint8List> _framePixels(
  web.CanvasImageSource picture,
  int width,
  int height,
) async {
  final frame = web.VideoFrame(picture, web.VideoFrameInit(timestamp: 0));
  try {
    final format = frame.format;
    if (format == null ||
        !(format.startsWith('RGB') || format.startsWith('BGR'))) {
      throw StateError('vmap: a frame in $format');
    }
    final pixels = Uint8List(width * height * 4).toJS;
    await frame
        .copyTo(
          pixels,
          web.VideoFrameCopyToOptions(
            layout: [web.PlaneLayout(offset: 0, stride: width * 4)].toJS,
          ),
        )
        .toDart;
    final out = pixels.toDart;
    final swapped = format.startsWith('BGR'), opaque = format.endsWith('X');
    for (var i = 0; i < out.length; i += 4) {
      if (swapped) {
        final blue = out[i];
        out[i] = out[i + 2];
        out[i + 2] = blue;
      }
      if (opaque) out[i + 3] = 255;
    }
    return out;
  } finally {
    frame.close();
  }
}
