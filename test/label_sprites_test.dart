import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/labels/label_glyphs.dart';
import 'package:vmap/src/labels/label_sprites.dart';
import 'package:vmap/src/labels/label_style.dart';
import 'package:vmap/src/labels/label_view.dart';
import 'package:vmap/src/labels/text_style.dart';
import 'package:vmap/src/options.dart';
import 'package:vmap/src/stats.dart';
import 'package:vmap/src/text/glyphs/glyph_layout.dart';

TextLook _look(String text, List<String> fontStack, {double size = 16}) =>
    TextLook(
      text: text,
      fontSize: size,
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
      road: false,
      layoutWidth: 10 * size,
      fontFamily: null,
      fontFamilyFallback: null,
      fontStack: fontStack,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('no image of a text is larger than a GPU draws into', () {
    final sprites = LabelSprites(
      VmapLabelWork(),
      LabelStyle(const VmapTextStyle(), LabelView()),
      LabelGlyphs(),
    );
    final sprite =
        sprites.draw(
              'wide',
              _look('REGION', const [], size: 800),
              dpr: 3,
              pass: 1,
            )!
            as ImageSprite;
    expect(sprite.pixelW, inInclusiveRange(4000, 4097));
    expect(sprite.width / sprite.pixelW, greaterThan(1 / 3));
  });

  test('a name in a font the server lacks wraps at its width', () async {
    final glyphs = LabelGlyphs()
      ..useFonts(
        GlyphFonts([
          File('assets/fonts/Vazirmatn-Variable.ttf').readAsBytesSync(),
        ]),
      )
      ..useRanges(
        'https://example.org/{fontstack}/{range}.pbf',
        const VmapNetworkOptions(),
        () {},
        fetch: (_) async => null,
      );
    final sprites = LabelSprites(
      VmapLabelWork(),
      LabelStyle(const VmapTextStyle(), LabelView()),
      glyphs,
    );
    const name = 'The Old Citadel Of Erbil And Its Museum';
    final look = _look(name, const ['Nowhere Sans']);
    expect(sprites.draw('long', look, dpr: 1, pass: 1), isNull);
    await Future<void>.delayed(Duration.zero);

    final long = sprites.draw('long', look, dpr: 1, pass: 1)!;
    final short = sprites.draw(
      'short',
      _look('Erbil', const ['Nowhere Sans']),
      dpr: 1,
      pass: 1,
    )!;
    expect(long.textHeight / short.textHeight, closeTo(2, 0.01));
  });

  test('vmap\'s own fonts are asked for by the first name the style\'s glyphs '
      'cannot write', () async {
    final landed = Completer<void>();
    var asked = 0, done = 0;
    final glyphs = LabelGlyphs()..useFonts(GlyphFonts(const []));
    glyphs
      ..useRanges(
        'https://example.org/{fontstack}/{range}.pbf',
        const VmapNetworkOptions(),
        () {},
        fetch: (_) async => null,
      )
      ..leaveFonts(() async {
        asked++;
        await landed.future;
        glyphs.pages!.addFont(
          File('assets/fonts/Vazirmatn-Variable.ttf').readAsBytesSync(),
          'Vazirmatn',
        );
      }, () => done++);
    final sprites = LabelSprites(
      VmapLabelWork(),
      LabelStyle(const VmapTextStyle(), LabelView()),
      glyphs,
    );
    const stack = ['Nowhere Sans'];
    sprites.ask('Zürich', stack);
    expect((asked, glyphs.fontsPending), (0, false));

    sprites.ask('هەولێر', stack);
    expect((asked, glyphs.fontsPending), (1, true));
    final look = _look('هەولێر', stack);
    expect(sprites.draw('erbil', look, dpr: 1, pass: 1), isNull);

    landed.complete();
    await Future<void>.delayed(Duration.zero);
    expect((asked, done, glyphs.fontsPending), (1, 1, false));
    expect(sprites.draw('erbil', look, dpr: 1, pass: 1), isA<GlyphSprite>());
  });

  test(
    'a name is still written when vmap\'s own fonts cannot be loaded',
    () async {
      final glyphs = LabelGlyphs()..useFonts(GlyphFonts(const []));
      glyphs.leaveFonts(() async {}, () {});
      final sprites = LabelSprites(
        VmapLabelWork(),
        LabelStyle(const VmapTextStyle(), LabelView()),
        glyphs,
      );
      final look = _look('هەولێر', const []);
      expect(sprites.draw('erbil', look, dpr: 1, pass: 1), isNull);
      await Future<void>.delayed(Duration.zero);
      expect(sprites.draw('erbil', look, dpr: 1, pass: 1), isA<ImageSprite>());
    },
  );
}
