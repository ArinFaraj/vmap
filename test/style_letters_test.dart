import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/labels/label_style.dart';
import 'package:vmap/src/labels/label_view.dart';
import 'package:vmap/src/style/style_model.dart';
import 'package:vmap/src/text/glyphs/glyph_layout.dart';
import 'package:vmap/src/text/glyphs/glyph_pages.dart';
import 'package:vmap/src/text/glyphs/glyph_pbf.dart';
import 'package:vmap/src/text/glyphs/glyph_raster.dart' show PageKey;
import 'package:vmap/vmap.dart';

StyleSheet _sheet() => StyleSheet.compile({
  'version': 8,
  'sources': {
    'a': {
      'type': 'vector',
      'tiles': ['https://example.org/{z}/{x}/{y}'],
    },
  },
  'layers': [
    for (var i = 0; i < 5; i++)
      {
        'id': 'names $i',
        'type': 'symbol',
        'source': 'a',
        'source-layer': 'names',
        'layout': {'text-field': 'a', 'text-size': 10 + i},
      },
  ],
});

PbfGlyph _square(int ink) {
  final side = ink + 2 * GlyphPbf.border;
  final field = Uint8List(side * side)..fillRange(0, side * side, 255);
  return PbfGlyph(0x61, field, ink, ink, 0, ink, ink.toDouble());
}

void main() {
  test('text layers of a style that has gone are let go of', () {
    final style = LabelStyle(const VmapTextStyle(), LabelView());
    for (var change = 0; change < 4; change++) {
      final symbols = style.symbols = _sheet().symbols;
      expect(symbols, hasLength(5));
      for (final zoom in [3.0, 4.0]) {
        for (final (i, symbol) in symbols.indexed) {
          expect(style.sharedSize(symbol, zoom), 10 + i);
        }
      }
      expect(style.remembered, 5, reason: 'change $change');
    }
  });

  test('pages let go of the letters of a style that has gone', () async {
    final pages = GlyphPages(GlyphFonts(const []));
    addTearDown(pages.dispose);
    const PageKey key = (
      size: 20,
      weight: 400,
      italic: false,
      halo: 0,
      blur: 0,
      sixteenths: 0,
      phase: 0,
    );
    Future<double?> width() async {
      pages.cell(key, GlyphPbf.firstFace, 0x61);
      while (pages.rasterizePending()) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      return pages.cell(key, GlyphPbf.firstFace, 0x61)?.ink.width;
    }

    pages.addPbf(GlyphPbf.firstFace, [_square(20)]);
    final first = (await width())!;
    pages.forgetPbf();
    expect(await width(), isNull);
    pages
      ..forgetPbf()
      ..addPbf(GlyphPbf.firstFace, [_square(8)]);
    expect(await width(), lessThan(first / 1.5));
  });
}
