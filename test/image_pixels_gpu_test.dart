@Tags(['gpu'])
library;

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/platform/io.dart';

import 'support/lossy.dart';

Future<ui.Image> _decoded() {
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
  return imageFromRgba(drawn, width, height);
}

Future<void> _readsAll() async {
  final image = await _decoded();
  final itself = (await image.toByteData())!;
  final pixels = (await imagePixels(image))!;
  expect(pixels.buffer.asUint8List(), itself.buffer.asUint8List());
  image.dispose();
}

void main() {
  tearDown(readImagesAnew);

  testWidgets('a decoded picture is read to the bit', (tester) async {
    await tester.runAsync(_readsAll);
    expect(imageReading, ImageReading.drawn);
  });

  testWidgets('a GPU that draws with a loss is read in floats', (tester) async {
    readImagesAnew(readWithLoss);
    await tester.runAsync(_readsAll);
    expect(imageReading, ImageReading.floats);
  });

  testWidgets('a refused first read is no reason to read another way', (
    tester,
  ) async {
    readImagesAnew((_) async => throw Exception('refused'));
    await tester.runAsync(() async {
      final image = await _decoded();
      await expectLater(imagePixels(image), throwsException);
      image.dispose();
    });
    expect(imageReading, isNull);
    readImagesAnew();
    await tester.runAsync(_readsAll);
  });

  testWidgets('floats refused once are asked for again', (tester) async {
    var asked = 0;
    readImagesAnew(readWithLoss, (image) async {
      if (asked++ == 0) throw Exception('refused');
      return image.toByteData();
    });
    await tester.runAsync(() async {
      await _readsAll();
      expect(imageReading, isNull);
      await _readsAll();
    });
    expect(imageReading, ImageReading.floats);
  });

  testWidgets('a GPU without floats is asked three times', (tester) async {
    var asked = 0;
    readImagesAnew(readWithLoss, (_) async {
      asked++;
      throw Exception('refused');
    });
    await tester.runAsync(() async {
      for (var i = 0; i < 5; i++) {
        await _readsAll();
      }
    });
    expect(asked, 3);
    expect(imageReading, ImageReading.direct);
  });

  testWidgets('pictures read at once wait for one search', (tester) async {
    var searched = 0;
    readImagesAnew((image) {
      if (image.width == 128) searched++;
      return image.toByteData();
    });
    await tester.runAsync(() => Future.wait([_readsAll(), _readsAll()]));
    expect(searched, 1);
  });
}
