@Tags(['gpu'])
library;

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/gpu/sdf_text_gpu.dart';
import 'package:vmap/src/labels/sdf_text.dart';
import 'package:vmap/src/text/glyphs/font_fields.dart';
import 'package:vmap/src/text/glyphs/glyph_layout.dart';
import 'package:vmap/src/text/glyphs/glyph_pbf.dart';
import 'package:vmap/src/text/glyphs/glyph_worker.dart';
import 'package:vmap/src/text/glyphs/local_letters.dart';

import 'support/gpu.dart';

const _side = 64.0;

void main() {
  late SdfTextGpu text;

  setUp(() async {
    if (!hasGpu) return;
    final (library, device) = await gpuDevice();
    text = SdfTextGpu(device, library, guard: unguarded)..build();
  });

  /// Draws [codes] on each other, their pens at 16, 24, and returns the alpha
  /// of the frame.
  Future<Uint8List> drawn(PbfGlyphs glyphs, int face, List<int> codes) async {
    text.begin(const ui.Size(_side, _side), 1, glyphs, squareView(_side));
    final look = SdfLook(SdfLook.rgba(0xFF000000, 1), null, 0, 0, 1);
    for (final code in codes) {
      text.glyph(face, code, 16, 24, 1, 0, 0, 1, look, 0, 1);
    }
    final recorder = ui.PictureRecorder();
    text.end(ui.Canvas(recorder));
    await gpuFinished();
    final image = await recorder.endRecording().toImage(
      _side.toInt(),
      _side.toInt(),
    );
    final pixels = (await image.toByteData())!;
    return Uint8List.fromList([
      for (var i = 3; i < pixels.lengthInBytes; i += 4) pixels.getUint8(i),
    ]);
  }

  test(
    'a letter of the device is inked where it stands',
    skip: gpuSkip,
    () async {
      final worker = GlyphRasterWorker(
        GlyphFonts([
          File('assets/fonts/Vazirmatn-Variable.ttf').readAsBytesSync(),
        ]),
      );
      addTearDown(worker.dispose);
      var landed = Completer<void>();
      final letters = LocalLetters(worker, () => landed.complete());
      final face = letters.face((
        weight: 400,
        italic: false,
        families: '',
        language: 'en-US',
      ));
      expect(letters.ready(face, ['東']), isFalse);
      await landed.future.timeout(const Duration(seconds: 20));
      expect(letters.ready(face, ['東']), isTrue);
      final number = letters.numberOf(face, '東');
      final g = letters.glyph(face, number)!;
      expect(g.scale, 2);
      expect(g.advance, closeTo(24, 0.01));

      final ink = await drawn(letters, face, [number]);
      var left = _side, right = 0.0, top = _side, bottom = 0.0;
      for (var i = 0; i < ink.length; i++) {
        if (ink[i] < 128) continue;
        final x = (i % _side), y = (i ~/ _side).toDouble();
        if (x < left) left = x;
        if (x + 1 > right) right = x + 1;
        if (y < top) top = y;
        if (y + 1 > bottom) bottom = y + 1;
      }
      expect(left, closeTo(16 + g.left, 1));
      expect(right, closeTo(16 + g.left + g.width, 1));
      expect(top, closeTo(24 - g.top, 1));
      expect(bottom, closeTo(24 - g.top + g.height, 1));
    },
  );

  test(
    'a full atlas makes room for what is drawn next',
    skip: gpuSkip,
    () async {
      final glyphs = SquareGlyphs(30);
      final all = [for (var i = 0; i < 2500; i++) i];
      final before = text.keep(1);
      for (var from = 0; from < all.length; from += 500) {
        await drawn(glyphs, 600, all.sublist(from, from + 500));
      }
      expect(
        before.by,
        isNull,
        reason: 'it was laid out in an atlas let go of',
      );
      final ink = await drawn(glyphs, 600, [9999]);
      expect(ink[(10 * _side + 30).toInt()], greaterThan(200));
      expect(text.loading, isFalse);
    },
  );

  test(
    "a style's letters are not drawn with the last style's fonts",
    skip: gpuSkip,
    () async {
      final fonts = GlyphFonts(const []);
      final worker = GlyphRasterWorker(fonts);
      addTearDown(worker.dispose);
      final fields = FieldGlyphs(worker, () {})..ranges = SquareGlyphs(20);
      const letter = [0x6C];
      const face = GlyphPbf.firstFace;
      const inBoth = 20 * 64 + 20, inFirst = 20 * 64 + 26;
      var ink = await drawn(fields, face, letter);
      expect(ink[inBoth] > 200 && ink[inFirst] > 200, isTrue);
      fields.ranges = SquareGlyphs(8);
      ink = await drawn(fields, face, letter);
      expect(ink[inBoth], greaterThan(200));
      expect(ink[inFirst], 0);
    },
  );
}
