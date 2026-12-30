@TestOn('browser')
library;

import 'dart:js_interop';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/platform/web.dart';
import 'package:vmap/src/platform/web_pixels.dart';
import 'package:web/web.dart' as web;

@JS('eval')
external JSAny? _eval(String script);

/// As browsers do that guard against fingerprinting: a canvas read back is a
/// little off here and there.
const _guard = '''
{
  const real = OffscreenCanvasRenderingContext2D.prototype.getImageData;
  OffscreenCanvasRenderingContext2D.prototype.getImageData = function (...at) {
    const read = real.apply(this, at);
    for (let i = 0; i < read.data.length; i += 28) read.data[i] ^= 1;
    return read;
  };
}
''';

const _width = 131, _height = 67;

Uint8ClampedList _colours({required bool seeThrough}) {
  final random = math.Random(4);
  final pixels = Uint8ClampedList(_width * _height * 4);
  for (var i = 0; i < pixels.length; i++) {
    pixels[i] = i % 4 == 3 && !seeThrough ? 255 : random.nextInt(256);
  }
  return pixels;
}

Future<Uint8List> _png(Uint8ClampedList pixels) async {
  final canvas = web.OffscreenCanvas(_width, _height);
  (canvas.getContext('2d')! as web.OffscreenCanvasRenderingContext2D)
      .putImageData(web.ImageData(pixels.toJS, _width, _height.toJS), 0, 0);
  final blob = await canvas.convertToBlob().toDart;
  return (await blob.arrayBuffer().toDart).toDart.asUint8List();
}

void main() {
  testWidgets('heights are exact where a browser changes what a canvas gives', (
    tester,
  ) async {
    await tester.runAsync(() async {
      _eval(_guard);
      expect(canvasIsExact, isFalse);
      final pixels = _colours(seeThrough: false);
      final bytes = await _png(pixels);
      final codec = await ui.instantiateImageCodec(bytes);
      final image = (await codec.getNextFrame()).image;
      decodedFrom(image, bytes);
      final read = (await imagePixels(image))!;
      expect(Uint8List.sublistView(read), pixels);
    });
  });

  testWidgets('so are see-through pictures, but for rounding', (tester) async {
    await tester.runAsync(() async {
      final pixels = _colours(seeThrough: true);
      final bitmap = await web.window
          .createImageBitmap(web.ImageData(pixels.toJS, _width, _height.toJS))
          .toDart;
      final frame = await exactPixels(bitmap, _width, _height);
      for (var i = 0; i < pixels.length; i += 4) {
        final alpha = pixels[i + 3];
        expect(frame[i + 3], alpha);
        for (var c = 0; c < 3; c++) {
          expect(frame[i + c], closeTo(pixels[i + c] * alpha / 255, 1.5));
        }
      }
    });
  });
}
