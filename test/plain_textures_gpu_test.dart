@Tags(['gpu'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/gpu/pixel_texture.dart';
import 'package:vmap/src/style/color.dart';

import 'support/gpu.dart';

void main() {
  test('a colour that fades leaves no texture for each step', () async {
    await gpuDevice();
    final plain = PlainTextures();
    final first = plain.of(Rgba.black);
    expect(plain.of(Rgba.black), same(first));
    for (var i = 0; i < 200; i++) {
      plain.of(Rgba(i / 255, 0, 0, 1));
      expect(plain.length, lessThanOrEqualTo(PlainTextures.most));
    }
  }, skip: gpuSkip);
}
