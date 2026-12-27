import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/text/glyphs/font_fields.dart';
import 'package:vmap/src/text/glyphs/glyph_ink.dart';
import 'package:vmap/src/text/glyphs/glyph_layout.dart';
import 'package:vmap/src/text/glyphs/glyph_pbf.dart';
import 'package:vmap/src/text/glyphs/glyph_raster.dart';
import 'package:vmap/src/text/glyphs/glyph_worker.dart';

void main() {
  final fonts = GlyphFonts([
    File('assets/fonts/Vazirmatn-Variable.ttf').readAsBytesSync(),
  ]);
  final rasterizer = GlyphRasterizer(fonts);

  List<int> glyphsOf(String text) {
    final g = layoutText(fonts, text)!.glyphs;
    return [for (var i = 0; i < g.length; i += 5) g[i + 1].toInt()];
  }

  test('a glyph has a field the size of its ink and its border', () {
    final glyphs = glyphsOf('هەولێر');
    final made = rasterizer.fields(0, 400, false, glyphs);
    const border = GlyphPbf.border;
    expect([for (final g in made) g.id], glyphs);
    for (final g in made) {
      expect(g.width, inInclusiveRange(1, GlyphPbf.em * 2));
      expect(g.height, inInclusiveRange(1, GlyphPbf.em * 2));
      expect(g.bitmap.length, (g.width + 2 * border) * (g.height + 2 * border));
    }
  });

  test('a field is over the edge value in the ink and under it outside', () {
    final alef = rasterizer.fields(0, 400, false, glyphsOf('ا')).single;
    const border = GlyphPbf.border;
    final w = alef.width + 2 * border, h = alef.height + 2 * border;
    final field = alef.bitmap;
    expect(alef.height, greaterThan(alef.width));
    expect(field[h ~/ 2 * w + w ~/ 2], greaterThan(192));
    for (final corner in [0, w - 1, (h - 1) * w, h * w - 1]) {
      expect(field[corner], lessThan(140));
    }
  });

  test('a field sits from the origin on the baseline', () {
    final alef = rasterizer.fields(0, 400, false, glyphsOf('ا')).single;
    expect(alef.top, greaterThan(GlyphPbf.em ~/ 2));
    expect(alef.top - alef.height, inInclusiveRange(-2, 2));
  });

  test('distances cut short are the same up to where they are cut', () {
    final random = math.Random(4);
    for (var i = 0; i < 60; i++) {
      final w = 1 + random.nextInt(50), h = 1 + random.nextInt(50);
      final coverage = Float32List(w * h);
      for (var k = 0; k < 6; k++) {
        final left = random.nextInt(w), top = random.nextInt(h);
        for (var y = top; y < math.min(h, top + 12); y++) {
          for (var x = left; x < math.min(w, left + 9); x++) {
            coverage[y * w + x] = random.nextInt(5) == 0
                ? random.nextDouble()
                : 1;
          }
        }
      }
      const outside = 6.0, inside = 2.0;
      final whole = signedDistances(coverage, w, h);
      final cut = signedDistances(
        coverage,
        w,
        h,
        outside: outside,
        inside: inside,
        middles: true,
      );
      for (var y = 0; y < h; y++) {
        if (y % 4 == 0 || y % 4 == 3) continue;
        for (var x = 0; x < w; x++) {
          final at = y * w + x, d = whole[at];
          if (d > outside) {
            expect(cut[at], greaterThan(outside));
          } else if (d < -inside) {
            expect(cut[at], lessThan(-inside));
          } else {
            expect(cut[at], closeTo(d, 1e-9));
          }
        }
      }
    }
  });

  test('labels of one frame ask for their glyphs together', () async {
    final worker = GlyphRasterWorker(fonts);
    addTearDown(worker.dispose);
    final done = Completer<void>();
    var landed = 0;
    final fields = FieldGlyphs(worker, () {
      landed++;
      if (!done.isCompleted) done.complete();
    });
    final look = FontLook(400, false);
    final texts = [
      for (final t in ['هەولێر', 'سلێمانی', 'دهۆک'])
        layoutText(fonts, t)!.glyphs,
    ];
    for (final t in texts) {
      expect(fields.state(t, look), FieldsState.coming);
    }
    expect(fields.pending, 1);
    await done.future;
    for (final t in texts) {
      expect(fields.state(t, look), FieldsState.ready);
    }
    expect((landed, fields.pending), (1, 0));
  });

  test('a glyph with no outline has no ink', () {
    final space = glyphsOf('a b')[1];
    final made = rasterizer.fields(0, 400, false, [space]).single;
    expect(made.id, space);
    expect(made.bitmap, isEmpty);
  });

  test('a heavier weight has a wider field', () {
    final glyph = glyphsOf('ا');
    int ink(int weight) => rasterizer
        .fields(0, weight, false, glyph)
        .single
        .bitmap
        .where((v) => v >= 192)
        .length;
    expect(ink(900), greaterThan(ink(400)));
  });
}
