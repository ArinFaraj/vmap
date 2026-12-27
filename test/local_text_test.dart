import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/text/glyphs/glyph_ink.dart';
import 'package:vmap/src/text/glyphs/letter_sheet.dart';
import 'package:vmap/src/text/glyphs/local_text.dart';
import 'package:vmap/src/text/glyphs/maplibre_shaping.dart';

void main() {
  test('letters stay with their marks and what stacks under them', () {
    expect(lettersOf('東京駅'), ['東', '京', '駅']);
    expect(lettersOf('दिल्ली'), ['दि', 'ल्ली']);
    expect(lettersOf('ភ្នំពេញ'), ['ភ្នំ', 'ពេ', 'ញ']);
    expect(lettersOf('ශ්\u200Dරී'), ['ශ්\u200Dරී']);
    expect(lettersOf('சென்னை'), ['செ', 'ன்', 'னை']);
    expect(lettersOf('တော်မြန်မာ'), ['တော်', 'မြ', 'န်', 'မာ']);
  });

  test('a word of joining letters stays whole', () {
    expect(lettersOf('ڕزگاری'), ['ڕزگاری']);
  });

  test('only the words the ranges lack are drawn apart', () {
    final local = LocalText.split(
      'Tokyo\n東京 1',
      ranged: (word, _) => word.runes.every((c) => c < 0x80) ? word : null,
      ofFonts: (_) => false,
      wraps: true,
    );
    expect(local.text, 'Tokyo\n東京 1');
    expect(local.letters(vertical: false), {'東', '京'});
    expect(local.own.where((letter) => letter != null), hasLength(2));
  });

  test('a picture letter is not drawn in one colour', () {
    expect(drawnInOneColour('Café 東京 1'), isTrue);
    expect(drawnInOneColour('Café 😀'), isFalse);
  });

  test('a letter is laid out by its own advance', () {
    const wide = (text: 'दि', ofFonts: false);
    final laid = layoutRanges(
      (_, _) => null,
      512,
      'दद',
      own: const [wide, wide],
      ownGlyph: (letter) => (face: 1024, id: 7, advance: 12.5),
    )!;
    expect(laid.width, 25 / 24);
    expect(laid.glyphs.sublist(0, 2), [1024, 7]);
    expect(laid.glyphs[7] - laid.glyphs[2], closeTo(12.5 / 24, 1e-6));
  });

  test('a field has its letter where the sheet has its ink', () {
    const w = 40, h = 40;
    final pixels = Uint8List(w * h * 4);
    for (var y = 10; y < 26; y++) {
      for (var x = 12; x < 20; x++) {
        pixels[(y * w + x) * 4 + 3] = 255;
      }
    }
    final sheet = LetterSheet(
      pixels,
      w,
      Float64List.fromList([0, 0, w * 1.0, h * 1.0, 10, 30, 21]),
    );
    final g = letterField(3, sheet, 0);
    expect((g.id, g.scale, g.advance), (3, 2, 10.5));
    expect((g.left, g.top, g.width, g.height), (1, 10 - 26, 4, 8));
    expect(g.bitmap, hasLength((4 + 6) * 2 * (8 + 6) * 2));
    int at(int x, int y) => g.bitmap[(y + 6) * 20 + x + 6];
    expect(at(4, 8), greaterThan(192));
    expect(at(-2, 8), lessThan(192));
  });
}
