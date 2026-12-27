import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show kIsWeb;

import '../style/format.dart';
import '../text/glyphs/arabic_forms.dart';
import '../text/glyphs/font_fields.dart';
import '../text/glyphs/glyph_layout.dart';
import '../text/glyphs/glyph_pages.dart';
import '../text/glyphs/glyph_pbf.dart';
import '../text/glyphs/glyph_ranges.dart';
import '../text/glyphs/local_text.dart';
import '../text/glyphs/maplibre_shaping.dart';
import '../platform.dart';
import '../stats.dart';
import 'label_glyphs.dart';
import 'ground_text.dart';
import 'label_style.dart';
import 'sdf_text.dart';

/// A label's text drawn once, to be placed every frame.
sealed class LabelSprite {
  LabelSprite(
    this.width,
    this.height,
    this.textWidth,
    this.textHeight,
    this.fontSize,
  );

  /// The size of what is drawn in its own units: the image's pixels, or the
  /// logical pixels of the recording.
  double get pixelW;
  double get pixelH;

  void dispose() => dropped = true;

  /// The size the text was drawn at. The image is scaled while the label's
  /// size stays close to it.
  final double fontSize;
  final double width;
  final double height;
  final double textWidth;
  final double textHeight;
  int usedPass = 0;

  /// Evicted from the cache; its image is gone.
  bool dropped = false;

  /// What its text is drawn in.
  TextInk get ink => _drawnIn!;
  TextInk? _drawnIn;

  /// Draws it in [ink] from now on. False for one that has to be drawn anew.
  bool recolour(TextInk ink) => false;
}

/// Text turned into an image, which can be cut into strips along a road.
final class ImageSprite extends LabelSprite {
  ImageSprite(
    this.image,
    super.width,
    super.height,
    super.textWidth,
    super.textHeight,
    super.fontSize,
  );

  final ui.Image image;

  @override
  double get pixelW => image.width.toDouble();

  @override
  double get pixelH => image.height.toDouble();

  @override
  void dispose() {
    super.dispose();
    image.dispose();
  }
}

/// Text kept as a recording, played back sharp at any size.
final class PictureSprite extends LabelSprite {
  PictureSprite(
    this.picture,
    this.paragraphs,
    super.width,
    super.height,
    super.textWidth,
    super.textHeight,
    super.fontSize,
  );

  final ui.Picture picture;

  /// The text [picture] plays, kept for as long as it is.
  final List<ui.Paragraph> paragraphs;

  @override
  double get pixelW => width;

  @override
  double get pixelH => height;

  @override
  void dispose() {
    super.dispose();
    picture.dispose();
    for (final paragraph in paragraphs) {
      paragraph.dispose();
    }
  }
}

/// Text from a style's glyph ranges, drawn where MapLibre draws it.
base class RangeSprite extends GlyphSprite {
  RangeSprite(
    super.shaped,
    super.look,
    super.width,
    super.height,
    super.textWidth,
    super.textHeight,
    super.fontSize,
  );

  @override
  int face(int font) => font;

  @override
  FieldsState fieldsIn(FieldGlyphs? fields) => FieldsState.ready;
}

/// Text some of whose letters are drawn with the device's own fonts, the rest
/// from glyph ranges or the map's fonts, all as distance fields.
final class LocalSprite extends RangeSprite {
  LocalSprite(
    super.shaped,
    super.look,
    super.width,
    super.height,
    super.textWidth,
    super.textHeight,
    super.fontSize,
  );

  @override
  int face(int font) =>
      font < GlyphPbf.firstFace ? _fieldLook.face(font) : font;

  @override
  FieldsState fieldsIn(FieldGlyphs? fields) => _fieldsIn(fields);
}

/// Text shaped by vmap itself and drawn glyph by glyph from shared pages,
/// at any size, turned, or along a bent road.
final class GlyphSprite extends LabelSprite {
  GlyphSprite(
    this.shaped,
    this._look,
    super.width,
    super.height,
    super.textWidth,
    super.textHeight,
    super.fontSize,
  ) : _fieldLook = FontLook(_look.weight, _look.italic);

  final ShapedText shaped;

  /// How it is drawn, whose ink may change.
  TextLook get look => _look;
  TextLook _look;

  @override
  TextInk get ink => _look.ink;

  @override
  bool recolour(TextInk ink) {
    _look = _look.inked(ink);
    shared = null;
    return true;
  }

  final FontLook _fieldLook;
  FieldsState _fields = FieldsState.coming;

  /// The face the glyphs of [font], a glyph's first number, have among
  /// distance fields.
  int face(int font) => _fieldLook.face(font);

  /// Its glyphs about its middle as the renderer keeps them.
  KeptText? kept;

  /// How the renderer draws its text, once worked out.
  SdfLook? shared;
  late final bool keepable = GroundTextPainter.keepable(shaped);

  /// Whether its glyphs can be drawn from [fields], which is asked for
  /// those it lacks.
  FieldsState fieldsIn(FieldGlyphs? fields) => _fieldsIn(fields);

  FieldsState _fieldsIn(FieldGlyphs? fields) {
    if (fields == null) return FieldsState.never;
    if (_fields == FieldsState.coming) {
      _fields = fields.state(shaped.glyphs, _fieldLook);
    }
    return _fields;
  }

  /// The cells this label's glyphs were last drawn from, kept while its
  /// page look and the pages stay the same, so a frame does no lookups.
  int cellsKey = -1;
  int cellsGeneration = -1;
  List<GlyphCell?> cells = const [];
  Float64List cellEms = Float64List(0);

  @override
  double get pixelW => width;

  @override
  double get pixelH => height;
}

/// A text's colour, its halo's colour and width, and the halo's blur.
typedef TextInk = (int color, int? halo, double haloWidth, double haloBlur);

/// How one label's text is drawn.
class TextLook {
  const TextLook({
    required this.text,
    required this.fontSize,
    required this.color,
    required this.halo,
    required this.haloWidth,
    required this.haloBlur,
    required this.weight,
    required this.italic,
    required this.letterSpacing,
    required this.lineHeight,
    required this.align,
    required this.rightToLeft,
    required this.road,
    required this.layoutWidth,
    required this.fontFamily,
    required this.fontFamilyFallback,
    this.fontStack = const [],
    this.format,
    this.vertical = false,
    this.lineShift,
  });

  TextInk get ink => (color, halo, haloWidth, haloBlur);

  /// This look in [ink].
  TextLook inked(TextInk ink) => TextLook(
    text: text,
    fontSize: fontSize,
    color: ink.$1,
    halo: ink.$2,
    haloWidth: ink.$3,
    haloBlur: ink.$4,
    weight: weight,
    italic: italic,
    letterSpacing: letterSpacing,
    lineHeight: lineHeight,
    align: align,
    rightToLeft: rightToLeft,
    road: road,
    layoutWidth: layoutWidth,
    fontFamily: fontFamily,
    fontFamilyFallback: fontFamilyFallback,
    fontStack: fontStack,
    format: format,
    vertical: vertical,
    lineShift: lineShift,
  );

  /// For a name along a line, as MapLibre shapes one: its anchor's
  /// alignment across and down, each -0.5, 0 or 0.5 of the text's box,
  /// then its `text-offset` in ems. Moved so, the name runs along its line
  /// and stands off it.
  final (double, double, double, double)? lineShift;

  /// Written down the page, as MapLibre writes a vertical point label or the
  /// name of a steep line.
  final bool vertical;

  /// The style's `text-font` for this label.
  final List<String> fontStack;

  /// A formatted label's sections, as [labelText] gives them; its [text]
  /// then has their marks in it.
  final List<Object?>? format;

  final String text;
  final double fontSize;
  final int color;

  /// The colour of the ring around the text, or null for none.
  final int? halo;
  final double haloWidth;
  final double haloBlur;
  final int weight;
  final bool italic;

  /// In ems.
  final double letterSpacing;
  final double lineHeight;
  final ui.TextAlign align;
  final bool rightToLeft;

  /// A road's name: one line, and always an image so it can bend.
  final bool road;

  /// The width lines wrap at, in logical pixels.
  final double layoutWidth;
  final String? fontFamily;
  final List<String>? fontFamilyFallback;
}

/// A label's text laid out by Flutter: a paragraph, or the pieces of a name
/// written down its line, the upright ones turned a quarter back.
class _LaidText {
  _LaidText.whole(ui.Paragraph paragraph, TextLook look)
    : _pieces = [(paragraph, 0, false)],
      _align = look.align,
      _layoutWidth = look.layoutWidth,
      _em = 0,
      width = paragraph.longestLine,
      height = paragraph.height;

  factory _LaidText.down(
    List<(ui.Paragraph, bool)> pieces,
    TextLook look,
    double spacing,
  ) {
    final placed = <(ui.Paragraph, double, bool)>[];
    var pen = 0.0, height = 0.0;
    for (final (paragraph, upright) in pieces) {
      placed.add((paragraph, pen, upright));
      pen += (upright ? look.fontSize : paragraph.longestLine) + spacing;
      height = math.max(height, paragraph.height);
    }
    return _LaidText._(placed, look, math.max(0, pen - spacing), height);
  }

  _LaidText._(this._pieces, TextLook look, this.width, this.height)
    : _align = ui.TextAlign.center,
      _layoutWidth = look.layoutWidth,
      _em = look.fontSize;

  final List<(ui.Paragraph, double, bool)> _pieces;
  final ui.TextAlign _align;
  final double _layoutWidth, _em;
  final double width, height;

  Iterable<ui.Paragraph> get paragraphs => _pieces.map((p) => p.$1);

  /// Draws the text in the box [boxWidth] wide whose corner is at [at].
  void paint(ui.Canvas canvas, ui.Offset at, double boxWidth) {
    if (_em == 0) {
      canvas.drawParagraph(
        _pieces.single.$1,
        at.translate(switch (_align) {
          ui.TextAlign.left => 0,
          ui.TextAlign.right => boxWidth - _layoutWidth,
          _ => (boxWidth - _layoutWidth) / 2,
        }, 0),
      );
      return;
    }
    for (final (paragraph, pen, upright) in _pieces) {
      final along = upright ? _em : paragraph.longestLine;
      canvas
        ..save()
        ..translate(at.dx + pen + along / 2, at.dy + height / 2);
      if (upright) canvas.rotate(-math.pi / 2);
      canvas
        ..drawParagraph(
          paragraph,
          ui.Offset(-_layoutWidth / 2, -paragraph.height / 2),
        )
        ..restore();
    }
  }

  void dispose() {
    for (final (paragraph, _, _) in _pieces) {
      paragraph.dispose();
    }
  }
}

/// The drawn labels, one for each text and look, shared by every label
/// that shows it.
class LabelSprites {
  LabelSprites(this.work, this._style, this._glyphs);

  final VmapLabelWork work;
  final LabelStyle _style;
  final Map<String, LabelSprite> _byKey = {};

  final LabelGlyphs _glyphs;

  final Stopwatch _clock = Stopwatch()..start();

  /// Kept when more are drawn than this, only those used in the last pass.
  static const int _max = 1400;

  static const _largestImage = 4096;

  /// Clear space drawn around the text for its halo.
  static const double haloPad = 4;

  /// The halo is the text redrawn in the background colour around itself.
  /// A blurred shadow looks the same and stalls the raster thread for tens of
  /// milliseconds per label image.
  static const List<ui.Offset> _haloOffsets = [
    ui.Offset(1.5, 0),
    ui.Offset(-1.5, 0),
    ui.Offset(0, 1.5),
    ui.Offset(0, -1.5),
    ui.Offset(1.1, 1.1),
    ui.Offset(-1.1, 1.1),
    ui.Offset(1.1, -1.1),
    ui.Offset(-1.1, -1.1),
  ];

  LabelSprite? operator [](String key) => _byKey[key];

  int get length => _byKey.length;

  /// Whether any was drawn by Flutter, with the app's fonts.
  bool get usesFlutterText => _byKey.values.any((s) => s is! GlyphSprite);

  /// Whether text the map's fonts lack is drawn from distance fields, which
  /// the renderer can or cannot. What was drawn the other way goes.
  bool get drawsFields => _drawsFields;
  bool _drawsFields = false;
  set drawsFields(bool value) {
    if (value == _drawsFields) return;
    _drawsFields = value;
    _byKey.removeWhere((_, sprite) {
      if (value ? sprite is GlyphSprite : sprite is! LocalSprite) return false;
      sprite.dispose();
      return true;
    });
  }

  void clear() {
    for (final sprite in _byKey.values) {
      sprite.dispose();
    }
    _byKey.clear();
  }

  /// Drops every sprite not used in [pass].
  void drop(int pass) {
    _byKey.removeWhere((_, sprite) {
      if (sprite.usedPass == pass) return false;
      sprite.dispose();
      return true;
    });
  }

  /// Drops sprites not used in [pass] once there are too many.
  void trim(int pass) {
    if (_byKey.length <= _max) return;
    final unused = [
      for (final e in _byKey.entries)
        if (e.value.usedPass != pass) e.key,
    ];
    for (final key in unused) {
      if (_byKey.length <= _max * 3 ~/ 4) break;
      work.evicted++;
      _byKey.remove(key)!.dispose();
    }
  }

  static ShapedText _shifted(
    ShapedText shaped,
    (double, double, double, double)? shift,
  ) {
    if (shift == null) return shaped;
    final (alignX, alignY, offsetX, offsetY) = shift;
    final dx = alignX * shaped.width + offsetX;
    final dy = alignY * shaped.height + offsetY;
    if (dx == 0 && dy == 0) return shaped;
    final glyphs = Float32List.fromList(shaped.glyphs);
    for (var i = 0; i < glyphs.length; i += 5) {
      glyphs[i + 2] += dx;
      glyphs[i + 3] += dy;
    }
    return ShapedText(
      glyphs,
      shaped.width,
      shaped.height,
      shaped.lines,
      shaped.scales,
      shaped.colors,
      shaped.turns,
    );
  }

  /// Asks for the glyph ranges [draw] waits on to draw a label of [text]
  /// in [fontStack], with [format]'s sections, so they are on their way
  /// before it is drawn, as MapLibre asks for a tile's glyphs when it
  /// lays the tile out. False when labels are not drawn from ranges yet.
  /// Text that names no font is drawn from vmap's own and waits on none.
  bool ask(
    String text,
    List<String> fontStack, {
    List<Object?>? format,
    ShapedText? shaped,
  }) {
    final store = _glyphs.ranges;
    if (store == null) return false;
    if (_glyphs.fonts == null && !_glyphs.fontsComing) return false;
    if (shaped != null) return true;
    final plain = plainText(text);
    if (fontStack.isEmpty || needsFontShaping(plain)) _glyphs.waitsForFonts();
    if (fontStack.isEmpty) return true;
    final face = store.face(fontStack);
    if (needsFontShaping(plain)) {
      store.ready(face, _formsText(joinedForms(plain.runes.toList())));
      return true;
    }
    final ranged = String.fromCharCodes(
      _rangeText(text).runes.where((c) => !shapedByFont(c)),
    );
    final sections = _sections(store, face, format);
    if (sections == null) {
      store.ready(face, ranged);
      return true;
    }
    final drawn = plainText(ranged);
    for (final section in {for (final s in sections) s.face}) {
      store.ready(section, drawn);
    }
    return true;
  }

  /// A formatted label's sections, each in its own face of [store], or null
  /// for a label of one.
  static List<RangeSection>? _sections(
    GlyphRanges? store,
    int face,
    List<Object?>? format,
  ) => format == null
      ? null
      : [
          for (final f in format)
            if (f case [
              final num scale,
              final fonts,
              final color,
              final align,
              _,
            ])
              (
                face: store != null && fonts is List && fonts.isNotEmpty
                    ? store.face(fonts.cast<String>())
                    : face,
                scale: scale.toDouble(),
                color: color as int?,
                align: switch (align) {
                  'top' => 0.0,
                  'center' => 0.5,
                  _ => 1.0,
                },
              ),
        ];

  /// The text a label is laid out from glyph ranges as: its letters
  /// joined, and written down the page when [vertical]. A formatted label's
  /// marks join with nothing, so each section is joined on its own, as
  /// MapLibre shapes each section.
  static String _rangeText(String text, {bool vertical = false}) {
    final joined = hasJoiningLetters(text)
        ? String.fromCharCodes(joinArabic(text.runes.toList()))
        : text;
    return vertical ? verticalPunctuation(joined) : joined;
  }

  /// The sections of a formatted [look] with their sizes and colours, 0 for
  /// the text's own; null when all are as the text itself.
  static List<(String, double, int)>? _spans(TextLook look) {
    final format = look.format;
    if (format == null) return null;
    final out = <(String, double, int)>[];
    var plain = true;
    for (final part in look.text.split(String.fromCharCode(formatMark))) {
      if (part.isEmpty) continue;
      final n = part.runes.first - formatIndexBase;
      if (n < 0 || n >= format.length) {
        out.add((part, 1, 0));
        continue;
      }
      final spec = format[n];
      final scale = spec is List && spec[0] is num
          ? (spec[0] as num).toDouble()
          : 1.0;
      final color = spec is List && spec[2] is int ? spec[2] as int : 0;
      plain &= scale == 1 && color == 0;
      var text = plainText(part.substring(1));
      // A mark stays with the letter it stands on.
      if (out.isNotEmpty) {
        final marks = _marks.matchAsPrefix(text)?.end ?? 0;
        final (before, size, ink) = out.last;
        out.last = (before + text.substring(0, marks), size, ink);
        text = text.substring(marks);
      }
      if (text.isNotEmpty) out.add((text, scale, color));
    }
    return plain ? null : out;
  }

  static final _marks = RegExp(r'\p{M}*', unicode: true);

  /// Whether the ranges have every letter of [text] that shows. MapLibre
  /// draws the ones they lack with the page's own fonts; here the whole
  /// label is, as a name of two fonts looks torn. One with an image in it
  /// stays in the ranges, which alone can place that.
  static bool _wholeIn(
    GlyphRanges store,
    int face,
    List<RangeSection>? sections,
    String text,
  ) {
    var at = face, marked = false, whole = true;
    for (final c in text.runes) {
      if (marked) {
        marked = false;
        final n = c - formatIndexBase;
        at = sections != null && n >= 0 && n < sections.length
            ? sections[n].face
            : face;
      } else if (c == formatMark) {
        marked = true;
      } else if (c == formatImage && sections != null) {
        return true;
      } else if (whole && store.glyph(at, c) == null && standsAlone(c)) {
        whole = false;
      }
    }
    return whole;
  }

  static String _formsText(List<int> forms) => String.fromCharCodes([
    for (final c in forms)
      if (c >= 0) c,
  ]);

  /// Draws [look] once and keeps it under [key]. The halo is the text
  /// redrawn in the halo colour around itself, so the text is laid out a
  /// single time. Null while the glyph ranges it needs are on their way.
  LabelSprite? draw(
    String key,
    TextLook look, {
    required double dpr,
    required int pass,
    ShapedText? shaped,
  }) =>
      _draw(key, look, dpr: dpr, pass: pass, shaped: shaped)
        ?.._drawnIn = look.ink;

  LabelSprite? _draw(
    String key,
    TextLook look, {
    required double dpr,
    required int pass,
    ShapedText? shaped,
  }) {
    var fonts = _glyphs.fonts;
    if (fonts == null && _glyphs.fontsComing) return null;
    final store = look.fontStack.isEmpty ? null : _glyphs.ranges;
    final format = look.format;
    final plain = plainText(look.text);
    final ranged = !plain.runes.any(shapedByFont);
    // Glyph ranges cannot join a letter Unicode gives no forms, such as the
    // Kurdish ڵ, ڕ, ێ and ە; the fonts shape it properly.
    if (fonts != null &&
        store != null &&
        shaped == null &&
        ranged &&
        !needsFontShaping(plain)) {
      final face = store.face(look.fontStack);
      final sections = _sections(store, face, format);
      final text = _rangeText(look.text, vertical: look.vertical);
      final asked = look.vertical && look.road
          ? text + verticalFormsIn(text)
          : text;
      if (sections != null) {
        final drawn = plainText(asked);
        for (final section in {for (final s in sections) s.face}) {
          if (!store.ready(section, drawn)) return null;
        }
      }
      if (format == null && !store.ready(face, asked)) return null;
      final laid = _wholeIn(store, face, sections, text)
          ? _layRanges(store.glyph, face, text, sections, look)
          : null;
      if (laid != null) {
        return _keep(key, _glyphSprite(laid, look, pass, RangeSprite.new));
      }
    }
    if (_glyphs.waitsForFonts()) return null;
    if (fonts?.length == 0) fonts = null;
    // A label the fonts shape for a style with glyph ranges breaks where
    // MapLibre breaks it, as wide as the ranges' joined letters, or as
    // wide as the fonts set it when the ranges have none of them.
    double Function(int)? breakAdvance;
    if (fonts != null && store != null && shaped == null && ranged) {
      final face = store.face(look.fontStack);
      final forms = joinedForms(plain.runes.toList());
      if (!store.ready(face, _formsText(forms))) return null;
      if (forms.any((c) => c >= 0 && store.glyph(face, c) != null)) {
        breakAdvance = (i) {
          final c = forms[i];
          if (c < 0) return 0;
          final g = store.glyph(face, c);
          return (g == null ? 0 : g.advance / GlyphPbf.em) + look.letterSpacing;
        };
      }
    }
    final pieces = look.vertical && look.road ? downwardPieces(plain) : null;
    // vmap's own fonts lay text out at one size and in one colour.
    final spans = pieces == null && !needsFontShaping(plain)
        ? _spans(look)
        : null;
    if (fonts != null && pieces != null) {
      final started = _clock.elapsedMicroseconds;
      final down = _shapeDown(fonts, pieces, look);
      work.layoutMicros += _clock.elapsedMicroseconds - started;
      if (down != null) {
        return _keep(key, _glyphSprite(down, look, pass, GlyphSprite.new));
      }
    } else if (fonts != null && spans == null) {
      final started = _clock.elapsedMicroseconds;
      shaped ??= layoutText(
        fonts,
        plain,
        weight: look.weight,
        letterSpacing: look.letterSpacing,
        lineHeight: look.lineHeight,
        maxWidth: look.layoutWidth / look.fontSize,
        align: switch (look.align) {
          ui.TextAlign.left => look.rightToLeft ? 1 : -1,
          ui.TextAlign.right => look.rightToLeft ? -1 : 1,
          ui.TextAlign.start => look.rightToLeft ? 1 : -1,
          ui.TextAlign.end => look.rightToLeft ? -1 : 1,
          _ => 0,
        },
        singleLine: look.road,
        stack: look.fontStack,
        mapLibreBreaks: store != null,
        breakAdvance: breakAdvance,
      );
      work.layoutMicros += _clock.elapsedMicroseconds - started;
      if (shaped != null) {
        return _keep(key, _glyphSprite(shaped, look, pass, GlyphSprite.new));
      }
    }
    if (fonts != null && shaped == null) {
      final face = store?.face(look.fontStack);
      if (_localText(look, fonts, face) case (final laid,)) {
        return laid == null
            ? null
            : _keep(key, _glyphSprite(laid, look, pass, LocalSprite.new));
      }
    }
    final fontSize = look.fontSize;
    final halo = look.halo;
    final haloWidth = look.haloWidth;
    final haloBlur = look.haloBlur;
    ui.Paragraph layPiece(String piece, ui.Paint? foreground) {
      final started = _clock.elapsedMicroseconds;
      final builder =
          ui.ParagraphBuilder(
            ui.ParagraphStyle(
              textAlign: look.align,
              textDirection: look.rightToLeft
                  ? ui.TextDirection.rtl
                  : ui.TextDirection.ltr,
              maxLines: look.road ? 1 : 3,
              fontFamily: look.fontFamily,
              fontSize: fontSize,
              height: look.lineHeight,
            ),
          )..pushStyle(
            ui.TextStyle(
              color: foreground == null ? ui.Color(look.color) : null,
              foreground: foreground,
              fontSize: fontSize,
              fontFamily: look.fontFamily,
              fontFamilyFallback: look.fontFamilyFallback,
              fontWeight:
                  ui.FontWeight.values[(look.weight ~/ 100 - 1).clamp(0, 8)],
              fontVariations: [
                ui.FontVariation('wght', look.weight.toDouble()),
              ],
              fontStyle: look.italic
                  ? ui.FontStyle.italic
                  : ui.FontStyle.normal,
              letterSpacing: look.letterSpacing * fontSize,
              height: look.lineHeight,
            ),
          );
      if (spans == null) {
        builder.addText(piece);
      } else {
        for (final (text, scale, color) in spans) {
          builder
            ..pushStyle(
              ui.TextStyle(
                color: foreground == null && color != 0
                    ? ui.Color(color)
                    : null,
                fontSize: fontSize * scale,
                letterSpacing: look.letterSpacing * fontSize * scale,
              ),
            )
            ..addText(text)
            ..pop();
        }
      }
      final laid = builder.build()
        ..layout(ui.ParagraphConstraints(width: look.layoutWidth));
      work.layoutMicros += _clock.elapsedMicroseconds - started;
      return laid;
    }

    final spacing = look.letterSpacing * fontSize;
    _LaidText lay([ui.Paint? foreground]) => pieces == null
        ? _LaidText.whole(layPiece(plain, foreground), look)
        : _LaidText.down(
            [
              for (final (piece, upright) in pieces)
                (layPiece(piece, foreground), upright),
            ],
            look,
            spacing,
          );

    final laid = lay();
    final textW = math.max(1, laid.width).ceilToDouble();
    final textH = laid.height.ceilToDouble();
    // No GPU draws into an image larger than this.
    final longest = math.max(textW, textH) + haloPad * 2;
    if (longest * dpr > _largestImage) dpr = _largestImage / longest;
    final pixelW = ((textW + haloPad * 2) * dpr).ceil();
    final pixelH = ((textH + haloPad * 2) * dpr).ceil();
    final recorder = ui.PictureRecorder();
    const at = ui.Offset(haloPad, haloPad);
    // Where text is drawn straight to the page the halo is the text again
    // with its outline stroked, which costs far less than a layer of shifted
    // copies does.
    final outline = !directLabels || halo == null || haloWidth <= 0
        ? null
        : lay(
            ui.Paint()
              ..style = ui.PaintingStyle.stroke
              ..strokeWidth = haloWidth * 2 / 1.5
              ..strokeJoin = ui.StrokeJoin.round
              ..color = ui.Color(halo)
              ..maskFilter = haloBlur > 0
                  ? ui.MaskFilter.blur(ui.BlurStyle.normal, haloBlur / 2)
                  : null,
          );
    // A name along a road stays an image: turned text is drawn as outlines
    // every frame, which a turned image is not.
    if (directLabels && !look.road) {
      final canvas = ui.Canvas(recorder);
      outline?.paint(canvas, at, textW);
      laid.paint(canvas, at, textW);
      return _keep(
        key,
        PictureSprite(
          recorder.endRecording(),
          [...laid.paragraphs, ...?outline?.paragraphs],
          textW + haloPad * 2,
          textH + haloPad * 2,
          textW,
          textH,
          fontSize,
        )..usedPass = pass,
      );
    }
    final canvas = ui.Canvas(recorder)..scale(dpr);
    if (outline != null) {
      outline.paint(canvas, at, textW);
    } else if (halo != null) {
      canvas.saveLayer(
        null,
        ui.Paint()
          ..colorFilter = ui.ColorFilter.mode(
            ui.Color(halo),
            ui.BlendMode.srcIn,
          )
          ..imageFilter = haloBlur > 0
              ? ui.ImageFilter.blur(sigmaX: haloBlur / 2, sigmaY: haloBlur / 2)
              : null,
      );
      // A ring of copies a pixel apart leaves no gap between the strokes of
      // thin letters, which one ring of a wide halo does.
      final rings = haloWidth.ceil();
      for (var ring = 1; ring <= rings; ring++) {
        final reach = haloWidth * ring / rings / 1.5;
        for (final offset in _haloOffsets) {
          laid.paint(canvas, at + offset * reach, textW);
        }
      }
      canvas.restore();
    }
    laid.paint(canvas, at, textW);
    final picture = recorder.endRecording();
    final imageStart = _clock.elapsedMicroseconds;
    final image = picture.toImageSync(pixelW, pixelH);
    work
      ..imageMicros += _clock.elapsedMicroseconds - imageStart
      ..images += 1;
    picture.dispose();
    laid.dispose();
    outline?.dispose();
    return _keep(
      key,
      ImageSprite(image, pixelW / dpr, pixelH / dpr, textW, textH, fontSize)
        ..usedPass = pass,
    );
  }

  /// A name written down its line from [fonts], piece by piece, or null when
  /// no font has them all: an upright character turned a quarter back about
  /// the middle of the em it takes up.
  static ShapedText? _shapeDown(
    GlyphFonts fonts,
    List<(String, bool)> pieces,
    TextLook look,
  ) {
    final out = <double>[];
    final turns = <int>[];
    var pen = 0.0, height = 0.0;
    for (final (text, upright) in pieces) {
      final shaped = layoutText(
        fonts,
        text,
        weight: look.weight,
        letterSpacing: look.letterSpacing,
        lineHeight: look.lineHeight,
        maxWidth: double.infinity,
        align: 0,
        singleLine: true,
        stack: look.fontStack,
      );
      if (shaped == null) return null;
      height = shaped.height;
      final g = shaped.glyphs;
      final width = shaped.width;
      for (var i = 0; i < g.length; i += 5) {
        final along = upright
            ? pen + 0.5 + g[i + 3] - height / 2
            : pen + g[i + 2];
        out.addAll([
          g[i],
          g[i + 1],
          along,
          upright ? height / 2 + width / 2 - g[i + 2] : g[i + 3],
          upright ? height - 2 * g[i + 3] : g[i + 4],
        ]);
        turns.add(upright ? 3 : 0);
      }
      pen += (upright ? 1.0 : width) + look.letterSpacing;
    }
    return ShapedText(
      Float32List.fromList(out),
      math.max(0, pen - look.letterSpacing),
      height,
      1,
      null,
      null,
      Uint8List.fromList(turns),
    );
  }

  static GlyphSprite _glyphSprite(
    ShapedText unshifted,
    TextLook look,
    int pass,
    GlyphSprite Function(
      ShapedText shaped,
      TextLook look,
      double width,
      double height,
      double textWidth,
      double textHeight,
      double fontSize,
    )
    make,
  ) {
    final shaped = _shifted(unshifted, look.lineShift);
    final size = look.fontSize;
    final textW = math.max(1.0, shaped.width * size);
    final textH = shaped.height * size;
    final w = textW + haloPad * 2, h = textH + haloPad * 2;
    return make(shaped, look, w, h, textW, textH, size)..usedPass = pass;
  }

  /// [text] laid out with the glyphs [glyphOf] finds and, for the characters
  /// [own] names, with [ownGlyph]'s.
  ShapedText? _layRanges(
    PbfGlyph? Function(int face, int codePoint) glyphOf,
    int face,
    String text,
    List<RangeSection>? sections,
    TextLook look, {
    List<OwnLetter?>? own,
    OwnGlyph? Function(OwnLetter letter)? ownGlyph,
  }) => layoutRanges(
    glyphOf,
    face,
    text,
    sections: sections,
    imageSize: (run) {
      final spec = look.format?[run];
      if (spec is! List || spec[4] is! String) return null;
      final image = _style.sheet?.entries[spec[4]];
      return image == null ? null : (image.width, image.height);
    },
    textSize: look.fontSize,
    vertical: look.vertical,
    alongLine: look.road,
    letterSpacing: look.letterSpacing,
    lineHeight: look.lineHeight,
    maxWidth: look.road ? double.infinity : look.layoutWidth / look.fontSize,
    justify: switch (look.align) {
      ui.TextAlign.left || ui.TextAlign.start => -1,
      ui.TextAlign.right || ui.TextAlign.end => 1,
      _ => 0,
    },
    own: own,
    ownGlyph: ownGlyph,
  );

  /// [look]'s text with the letters the ranges and the map's fonts lack drawn
  /// by the device: null when it has to be drawn by Flutter, and a null text
  /// while its letters are on their way.
  (ShapedText?,)? _localText(TextLook look, GlyphFonts fonts, int? rangeFace) {
    final letters = _glyphs.pages!.fields.letters;
    if (!drawsFields || letters.failed || !drawnInOneColour(look.text)) {
      return null;
    }
    // A browser draws with the device's fonts and not with the app's.
    if (kIsWeb && (look.fontFamily ?? look.fontFamilyFallback) != null) {
      return null;
    }
    final store = rangeFace == null ? null : _glyphs.ranges;
    final sections = _sections(
      store,
      rangeFace ?? GlyphPbf.firstFace,
      look.format,
    );
    var waits = false;
    final local = LocalText.split(
      look.vertical ? verticalPunctuation(look.text) : look.text,
      ranged: (word, section) {
        if (store == null ||
            needsFontShaping(word) ||
            word.runes.any(shapedByFont)) {
          return null;
        }
        final face =
            sections != null && section >= 0 && section < sections.length
            ? sections[section].face
            : rangeFace!;
        final drawn = _rangeText(word);
        if (!store.ready(face, drawn)) {
          waits = true;
          return drawn;
        }
        return _wholeIn(store, face, null, drawn) ? drawn : null;
      },
      ofFonts: (word) =>
          store == null &&
          plainLetters(word) &&
          word.runes.every((c) => _fontOf(fonts, c) != null),
      wraps: !look.road && !look.vertical,
    );
    final locale = ui.PlatformDispatcher.instance.locale;
    final face = letters.face((
      weight: GlyphFonts.snapWeight(look.weight),
      italic: look.italic,
      families: [
        ?look.fontFamily,
        ...?look.fontFamilyFallback,
        for (final name in look.fontStack) GlyphFonts.familyOf(name),
      ].join(','),
      language: locale.toLanguageTag(),
    ));
    final asked = local.letters(vertical: look.vertical);
    if (!letters.ready(face, asked) || waits) return (null,);
    for (final letter in asked) {
      final g = letters.glyph(face, letters.numberOf(face, letter))!;
      if (g.width > SdfText.widestGlyph || g.height > SdfText.widestGlyph) {
        return null;
      }
    }
    if (letters.failed) return null;
    final laid = _layRanges(
      store?.glyph ?? (_, _) => null,
      rangeFace ?? GlyphPbf.firstFace,
      local.text,
      sections,
      look,
      own: local.own,
      ownGlyph: (letter) {
        if (letter.ofFonts) {
          final c = letter.text.runes.first;
          final font = _fontOf(fonts, c);
          if (font == null) return null;
          final shapes = fonts.font(font, look.weight);
          final id = shapes.glyphOf(c);
          final advance = shapes.advance(id) / shapes.unitsPerEm * GlyphPbf.em;
          return (face: font, id: id, advance: advance);
        }
        final id = letters.numberOf(face, letter.text);
        final g = id < 0 ? null : letters.glyph(face, id);
        return g == null ? null : (face: face, id: id, advance: g.advance);
      },
    );
    if (laid == null) return null;
    return (store == null ? _asFontsStand(laid, fonts) : laid,);
  }

  /// [laid], whose baselines are where glyph ranges have them, with them where
  /// [fonts]' own text has its.
  static ShapedText _asFontsStand(ShapedText laid, GlyphFonts fonts) {
    final (ascent, descent) = fonts.metrics(0);
    final down = (ascent - descent) / 2 - rangeBaseline;
    final glyphs = laid.glyphs;
    for (var i = 0; i < glyphs.length; i += 5) {
      glyphs[i + 3] += down;
    }
    return laid;
  }

  /// The first of [fonts] with a glyph for [c], or null.
  static int? _fontOf(GlyphFonts fonts, int c) {
    for (var i = 0; i < fonts.length; i++) {
      if (fonts.font(i, 400).glyphOf(c) != 0) return i;
    }
    return null;
  }

  LabelSprite _keep(String key, LabelSprite sprite) {
    _byKey.remove(key)?.dispose();
    return _byKey[key] = sprite;
  }
}
