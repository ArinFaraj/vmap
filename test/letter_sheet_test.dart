@TestOn('vm')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/text/glyphs/letter_sheet.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a letter is drawn in its cell whichever way its script runs', () async {
    // The test font has none of the three and draws the same box for each.
    const font = (weight: 400, italic: false, families: '', language: 'en');
    final sheet = (await drawLetters(font, ['Ж', 'א', 'ދ']))!;
    int ink(int cell) {
      final [x, y, width, height, ...] = [
        for (var i = 0; i < 4; i++)
          sheet.cells[cell * LetterSheet.stride + i].toInt(),
      ];
      var sum = 0;
      for (var row = y; row < y + height; row++) {
        for (var column = x; column < x + width; column++) {
          sum += sheet.pixels[(row * sheet.width + column) * 4 + 3];
        }
      }
      return sum;
    }

    expect(ink(0), greaterThan(0));
    expect(ink(1), ink(0));
    expect(ink(2), ink(0));
  });
}
