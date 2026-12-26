import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/labels/label_glyphs.dart';
import 'package:vmap/src/labels/label_sprites.dart';
import 'package:vmap/src/labels/label_style.dart';
import 'package:vmap/src/labels/label_view.dart';
import 'package:vmap/src/labels/text_style.dart';
import 'package:vmap/src/options.dart';
import 'package:vmap/src/stats.dart';
import 'package:vmap/src/style/format.dart';
import 'package:vmap/src/text/glyphs/glyph_layout.dart';
import 'package:vmap/src/text/glyphs/glyph_pbf.dart';
import 'package:vmap/src/text/glyphs/maplibre_shaping.dart';

PbfGlyph? _twelveWide(int face, int c) =>
    PbfGlyph(c, Uint8List(0), 8, 8, 1, -6, 12);

List<int> _varint(int v) => [for (; v >= 0x80; v >>= 7) v & 0x7f | 0x80, v];

List<int> _field(int tag, int wire, List<int> body) => [
  ..._varint(tag << 3 | wire),
  if (wire == 2) ..._varint(body.length),
  ...body,
];

/// A glyph range file with a glyph for each letter of [letters].
Uint8List _range(String letters) => Uint8List.fromList(
  _field(1, 2, [
    ..._field(1, 2, 'Test'.codeUnits),
    ..._field(2, 2, '0-255'.codeUnits),
    for (final c in letters.runes)
      ..._field(3, 2, [
        ..._field(1, 0, _varint(c)),
        ..._field(2, 2, List.filled(14 * 14, 200)),
        ..._field(3, 0, _varint(8)),
        ..._field(4, 0, _varint(8)),
        ..._field(5, 0, _varint(2)),
        ..._field(6, 0, _varint(15)),
        ..._field(7, 0, _varint(12)),
      ]),
  ]),
);

LabelSprites _sprites(String letters) => LabelSprites(
  VmapLabelWork(),
  LabelStyle(const VmapTextStyle(), LabelView()),
  LabelGlyphs()
    ..useFonts(
      GlyphFonts([
        File('assets/fonts/Vazirmatn-Variable.ttf').readAsBytesSync(),
      ]),
    )
    ..useRanges(
      'https://example.org/{fontstack}/{range}.pbf',
      const VmapNetworkOptions(),
      () {},
      fetch: (url) async => url.contains('/0-255') ? _range(letters) : null,
    ),
);

Future<LabelSprite> _draw(
  LabelSprites sprites,
  String text, {
  bool road = false,
  bool vertical = false,
  List<Object?>? format,
}) async {
  final look = TextLook(
    text: text,
    fontSize: 16,
    color: 0xFF000000,
    halo: null,
    haloWidth: 0,
    haloBlur: 0,
    weight: 400,
    italic: false,
    letterSpacing: 0,
    lineHeight: 1.2,
    align: ui.TextAlign.center,
    rightToLeft: false,
    road: road,
    vertical: vertical,
    format: format,
    layoutWidth: 60 * 16,
    fontFamily: null,
    fontFamilyFallback: null,
    fontStack: const ['Test'],
  );
  final key = '$text$vertical';
  final first = sprites.draw(key, look, dpr: 1, pass: 1);
  if (first != null) return first;
  await Future<void>.delayed(Duration.zero);
  return sprites.draw(key, look, dpr: 1, pass: 1)!;
}

String _section(int n) =>
    String.fromCharCodes([formatMark, formatIndexBase + n]);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('a name written down its line', () {
    test('stands its ideographs upright and lays its words along it', () {
      expect(downwardPieces('中山 Road'), [
        ('中', true),
        ('山', true),
        (' Road', false),
      ]);
    });

    test('stands a number and a short code upright, not a word', () {
      expect(downwardPieces('中21'), [('中', true), ('2', true), ('1', true)]);
      expect(downwardPieces('中JR'), [('中', true), ('J', true), ('R', true)]);
      expect(downwardPieces('中Ave'), [('中', true), ('Ave', false)]);
    });

    test('takes an em for each upright character', () {
      final flat = layoutRanges(_twelveWide, 600, '中山路', alongLine: true)!;
      final down = layoutRanges(
        _twelveWide,
        600,
        '中山路',
        vertical: true,
        alongLine: true,
      )!;
      expect(flat.width, closeTo(1.5, 1e-9));
      expect(flat.turns, isNull);
      expect(down.width, closeTo(3, 1e-9));
      expect(down.turns, [3, 3, 3]);
      final g = down.glyphs;
      expect(g[7] - g[2], closeTo(1, 1e-6));
      expect(g[12] - g[7], closeTo(1, 1e-6));
    });

    test('leaves words on their side as wide as they are', () {
      final down = layoutRanges(
        _twelveWide,
        600,
        '中 ab',
        vertical: true,
        alongLine: true,
      )!;
      expect(down.width, closeTo(1 + 3 * 0.5, 1e-9));
      expect(down.turns, [3, 0, 0, 0]);
    });

    test('is longer than across it also in the fonts of the page', () async {
      final sprites = _sprites('a');
      final flat = await _draw(sprites, '中山路', road: true);
      final down = await _draw(sprites, '中山路', road: true, vertical: true);
      expect(down.textWidth, greaterThanOrEqualTo(3 * 16));
      expect(flat.textWidth, lessThanOrEqualTo(3 * 16 + 1));
    });
  });

  group('a name the style has only some letters of', () {
    test('is drawn whole in other fonts', () async {
      final sprites = _sprites('Georgia ()');
      expect(await _draw(sprites, 'Georgia'), isA<RangeSprite>());
      final both = await _draw(sprites, 'Georgia (საქართველო)');
      expect(both, isNot(isA<RangeSprite>()));
      final bare = await _draw(sprites, 'Georgia ()');
      expect(both.textWidth, greaterThan(bare.textWidth));
    });

    test('stays in its glyphs without a space or a mark', () async {
      final sprites = _sprites('NewYork');
      expect(await _draw(sprites, 'New York'), isA<RangeSprite>());
      expect(await _draw(sprites, 'New\u200bYork'), isA<RangeSprite>());
    });

    test('keeps the sizes of its sections', () async {
      const small = [1.0, null, null, 'bottom', null];
      const large = [2.0, null, 0xFFFF0000, 'bottom', null];
      final sprites = _sprites('a');
      final text = '${_section(0)}ბ${_section(1)}ბ';
      final one = await _draw(sprites, text, format: const [small, small]);
      final two = await _draw(
        _sprites('a'),
        text,
        format: const [small, large],
      );
      expect(two.textHeight, greaterThan(one.textHeight * 1.5));
    });
  });
}
