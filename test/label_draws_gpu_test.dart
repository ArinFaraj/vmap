@Tags(['gpu'])
library;

import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/gpu/sdf_text_gpu.dart';
import 'package:vmap/src/labels/sdf_text.dart';

import 'support/gpu.dart';

const _side = 64.0;

void main() {
  late SdfTextGpu text;

  setUp(() async {
    if (!hasGpu) return;
    final (library, device) = await gpuDevice();
    text = SdfTextGpu(device, library, guard: unguarded)..build();
  });

  /// Two squares beside each other with a red halo, in layers 0 and [second],
  /// and the colour where the halo of the right one meets the left one.
  Future<int> meeting(int second) async {
    text.begin(
      const ui.Size(_side, _side),
      1,
      SquareGlyphs(20),
      squareView(_side),
    );
    final look = SdfLook(
      SdfLook.rgba(0xFF000000, 1),
      SdfLook.rgba(0xFFFF0000, 1),
      8,
      0,
      1,
    );
    text
      ..glyph(600, 1, 10, 40, 1, 0, 0, 1, look, 0, 1)
      ..glyph(600, 2, 31, 40, 1, 0, 0, 1, look, second, 1);
    final recorder = ui.PictureRecorder();
    text.end(ui.Canvas(recorder));
    await gpuFinished();
    final image = await recorder.endRecording().toImage(64, 64);
    final pixels = (await image.toByteData())!;
    return pixels.getUint8((30 * 64 + 29) * 4);
  }

  test('a halo covers the ink of the layer below, not of its own', () async {
    expect(await meeting(0), lessThan(20));
    expect(text.draws, 1);
    expect(await meeting(1), greaterThan(200));
    expect(text.draws, 1);
  }, skip: gpuSkip);

  test('layers of labels with halos share draws', () async {
    text.begin(
      const ui.Size(_side, _side),
      1,
      SquareGlyphs(20),
      squareView(_side),
    );
    for (var layer = 0; layer < 12; layer++) {
      final look = SdfLook(
        SdfLook.rgba(0xFF000000 + layer, 1),
        SdfLook.rgba(0xFFFFFFFF, 1),
        1,
        0,
        1,
      );
      for (var n = 0; n < 4; n++) {
        text.glyph(600, 1, 10, 40, 1, 0, 0, 1, look, layer, 1);
      }
    }
    text.end(ui.Canvas(ui.PictureRecorder()));
    expect(text.draws, 1);
  }, skip: gpuSkip);
}
