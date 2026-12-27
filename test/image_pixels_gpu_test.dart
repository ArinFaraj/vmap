@Tags(['gpu'])
library;

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/platform.dart';

void main() {
  testWidgets('a decoded picture is read to the bit', (tester) async {
    await tester.runAsync(() async {
      const width = 259, height = 131;
      final random = math.Random(4);
      final drawn = Uint8List(width * height * 4);
      for (var i = 0; i < drawn.length; i += 4) {
        final alpha = drawn[i + 3] = i.isEven && i % 3 == 0
            ? random.nextInt(256)
            : 255;
        for (var c = 0; c < 3; c++) {
          drawn[i + c] = random.nextInt(alpha + 1);
        }
      }
      final buffer = await ui.ImmutableBuffer.fromUint8List(drawn);
      final descriptor = ui.ImageDescriptor.raw(
        buffer,
        width: width,
        height: height,
        pixelFormat: ui.PixelFormat.rgba8888,
      );
      final codec = await descriptor.instantiateCodec();
      final image = (await codec.getNextFrame()).image;
      final itself = (await image.toByteData())!;
      final pixels = (await imagePixels(image))!;
      expect(pixels.buffer.asUint8List(), itself.buffer.asUint8List());
      image.dispose();
      codec.dispose();
      descriptor.dispose();
      buffer.dispose();
    });
  });
}
