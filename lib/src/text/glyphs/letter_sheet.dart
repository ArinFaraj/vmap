import 'dart:typed_data';

import '../unicode.dart' show bidiClassOf, BidiClass;

export 'letter_sheet_io.dart'
    if (dart.library.js_interop) 'letter_sheet_web.dart';

/// The device's own font at a weight and slant: the CSS families to try
/// first, separated by commas, and the language whose letter shapes are
/// wanted.
typedef LetterFont = ({
  int weight,
  bool italic,
  String families,
  String language,
});

/// Pixels to the em letters are drawn at: twice a distance field's, as
/// MapLibre draws its own, for the fine strokes of Chinese characters.
const letterEm = 48;

/// Letters drawn beside each other: RGBA rows [width] wide, whose alpha is
/// the ink, and [stride] numbers a letter: its cell's left, top, width and
/// height, where its origin on the baseline is in the cell, and its advance.
class LetterSheet {
  LetterSheet(this.pixels, this.width, this.cells);

  static const stride = 7;

  final Uint8List pixels;
  final int width;
  final Float64List cells;
}

/// Puts cells of the given sizes on shelves [width] wide, a pixel apart, and
/// returns the height they take. Each size becomes the cell's place.
int shelve(Float64List cells, int width) {
  var x = 0.0, y = 0.0, row = 0.0;
  for (var o = 0; o < cells.length; o += LetterSheet.stride) {
    final w = cells[o + 2], h = cells[o + 3];
    if (x + w > width) {
      x = 0;
      y += row + 1;
      row = 0;
    }
    cells
      ..[o] = x
      ..[o + 1] = y;
    x += w + 1;
    if (h > row) row = h;
  }
  return (y + row).ceil();
}

/// Whether [text] has a letter written from right to left.
bool rightToLeft(String text) => text.runes.any(
  (c) => switch (bidiClassOf(c)) {
    BidiClass.r || BidiClass.al => true,
    _ => false,
  },
);
