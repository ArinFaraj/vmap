import 'dart:math' as math;
import 'dart:typed_data';

import '../../platform.dart' show ownBytes;
import '../bidi.dart';
import '../font/font.dart';
import '../scripts.dart';
import '../shaper.dart';
import 'maplibre_shaping.dart';

/// The fonts labels are shaped with, first to last: a run of text takes the
/// first font that has every one of its glyphs.
class GlyphFonts {
  /// [faces] in the order they are tried when a label's style names none
  /// of them, each with its family in [families].
  GlyphFonts(List<Uint8List> faces, {List<String>? families})
    : faceBytes = [...faces],
      familyNames = [
        for (var i = 0; i < faces.length; i++)
          families != null && i < families.length ? families[i] : '',
      ],
      _faces = [for (final bytes in faces) Font.parse(ownBytes(bytes))],
      _families = [] {
    _families.addAll(familyNames.map(_family));
  }

  /// Takes one more font, tried after the ones before.
  void add(Uint8List bytes, String family) {
    _faces.add(Font.parse(ownBytes(bytes)));
    faceBytes.add(bytes);
    familyNames.add(family);
    _families.add(_family(family));
    _orders.clear();
  }

  /// What the fonts were made from, for another isolate to make them again.
  final List<Uint8List> faceBytes;
  final List<String> familyNames;

  final List<Font> _faces;
  final List<String> _families;
  final Map<String, List<int>> _orders = {};

  /// Words a style's font name carries for weight and slant, which the
  /// family a font is registered under does not.
  static const _styleWords = {
    'thin',
    'hairline',
    'extralight',
    'ultralight',
    'light',
    'regular',
    'normal',
    'book',
    'medium',
    'semibold',
    'demibold',
    'demi',
    'bold',
    'extrabold',
    'ultrabold',
    'black',
    'heavy',
    'italic',
    'oblique',
    'condensed',
    'semicondensed',
    'expanded',
    'extra',
    'semi',
    'ultra',
  };

  static String _family(String name) =>
      familyOf(name).toLowerCase().replaceAll(' ', '');

  /// The family a style's font [name] belongs to: Noto Sans for Noto Sans
  /// Bold.
  static String familyOf(String name) => [
    for (final w in name.split(RegExp(r'[\s_-]+')))
      if (w.isNotEmpty && !_styleWords.contains(w.toLowerCase())) w,
  ].join(' ');

  /// The order to try the faces in for a style's `text-font` [stack]: its
  /// fonts first, in its order, then every other face.
  List<int> orderFor(List<String> stack) {
    final key = stack.join('\u0001');
    return _orders[key] ??= () {
      final out = <int>[];
      for (final name in stack) {
        final family = _family(name);
        for (var i = 0; i < _faces.length; i++) {
          if (_families[i] == family && !out.contains(i)) out.add(i);
        }
      }
      for (var i = 0; i < _faces.length; i++) {
        if (!out.contains(i)) out.add(i);
      }
      return out;
    }();
  }

  final Map<int, Font> _instances = {};
  final Map<int, Shaper> _shapers = {};

  int get length => _faces.length;

  /// [face] at [weight], snapped to a hundred.
  Font font(int face, int weight) {
    final w = snapWeight(weight);
    return _instances[face * 1000 + w] ??= _faces[face].withAxes({
      'wght': w.toDouble(),
    });
  }

  Shaper shaper(int face, int weight) =>
      _shapers[face * 1000 + snapWeight(weight)] ??= Shaper(font(face, weight));

  /// The font's ascent and descent in ems, both positive.
  (double, double) metrics(int face) {
    final f = _faces[face];
    final em = f.unitsPerEm.toDouble();
    return (f.file.ascender / em, -f.file.descender / em);
  }

  double unitsPerEm(int face) => _faces[face].unitsPerEm.toDouble();

  static int snapWeight(int weight) =>
      ((weight / 100).round() * 100).clamp(100, 900);
}

/// Text shaped once: glyphs in visual order with their places in ems, the
/// box's top left at 0, 0.
class ShapedText {
  ShapedText(
    this.glyphs,
    this.width,
    this.height,
    this.lines, [
    this.scales,
    this.colors,
    this.turns,
  ]);

  /// For vertical text, each glyph's quarter turns clockwise about its
  /// origin: 1 for one lying on its side. Null for horizontal text.
  final Uint8List? turns;

  /// For a formatted label, each glyph's size against the label's, and its
  /// colour, zero for the label's own. Null for plain text.
  final Float32List? scales;
  final Int32List? colors;

  /// Five numbers per glyph: font, glyph id, x and y of its origin on the
  /// baseline, and its advance, the last three in ems.
  final Float32List glyphs;
  final double width;
  final double height;
  final int lines;

  int get count => glyphs.length ~/ 5;
}

bool _space(int c) => c == 0x20 || c == 0xA0 || c == 0x3000;

/// One line's glyphs, its width in ems, or null when no font has them all.
/// The line is ordered as a line of [paragraph] when given, else as a
/// paragraph of its own.
(List<double>, double)? _shapeLine(
  GlyphFonts fonts,
  List<int> scalars,
  int weight,
  double letterSpacing,
  List<int> order, {
  _Line? paragraph,
}) {
  final out = <double>[];
  var pen = 0.0;
  if (scalars.isEmpty) return (out, 0.0);
  final runs = paragraph == null
      ? Bidi.resolve(scalars).visualRuns
      : lineRuns(scalars, paragraph.levels, paragraph.level);
  for (final run in runs) {
    final sub = scalars.sublist(run.start, run.end);
    final rtl = run.rightToLeft;
    final pieces = scriptRuns(sub);
    for (final piece in rtl ? pieces.reversed : pieces) {
      final text = sub.sublist(piece.start, piece.end);
      ShapedGlyphs? shaped;
      var face = 0;
      for (final next in order) {
        face = next;
        final candidate = fonts
            .shaper(face, weight)
            .shape(text, script: piece.script, rtl: rtl);
        if (!candidate.glyphs.contains(0)) {
          shaped = candidate;
          break;
        }
      }
      if (shaped == null) return null;
      final em = fonts.unitsPerEm(face);
      for (var i = 0; i < shaped.length; i++) {
        final advance = shaped.advances[i] / em;
        out.addAll([
          face.toDouble(),
          shaped.glyphs[i].toDouble(),
          pen + shaped.xOffsets[i] / em,
          -shaped.yOffsets[i] / em,
          advance,
        ]);
        pen += advance;
        if (!rtl && letterSpacing != 0 && advance > 0) pen += letterSpacing;
      }
    }
  }
  return (out, pen);
}

/// Splits [scalars] into lines no wider than [maxWidth] ems where it can,
/// breaking at spaces, with the lines evened out the way MapLibre does
/// rather than filled greedily.
List<_Line> _breakLines(
  GlyphFonts fonts,
  _Line paragraph,
  int weight,
  double letterSpacing,
  double maxWidth,
  List<int> order,
) {
  final scalars = paragraph.codes;
  final words = <List<int>>[];
  final starts = <int>[];
  var current = <int>[];
  for (var i = 0; i < scalars.length; i++) {
    if (_space(scalars[i])) {
      if (current.isNotEmpty) words.add(current);
      current = <int>[];
    } else {
      if (current.isEmpty) starts.add(i);
      current.add(scalars[i]);
    }
  }
  if (current.isNotEmpty) words.add(current);
  if (words.length < 2) return [paragraph];
  _Line join(int from, int to) {
    final codes = <int>[], levels = <int>[];
    for (var w = from; w < to; w++) {
      if (w > from) {
        codes.add(0x20);
        levels.add(paragraph.levels[starts[w] - 1]);
      }
      codes.addAll(words[w]);
      levels.addAll(
        paragraph.levels.sublist(starts[w], starts[w] + words[w].length),
      );
    }
    return (codes: codes, levels: levels, level: paragraph.level);
  }

  final space =
      _shapeLine(fonts, const [0x20], weight, letterSpacing, order)?.$2 ?? 0.25;
  final widths = [
    for (final w in words)
      _shapeLine(fonts, w, weight, letterSpacing, order)?.$2 ?? w.length * 0.5,
  ];
  final total =
      widths.fold<double>(0, (a, b) => a + b) + space * (words.length - 1);
  if (total <= maxWidth) return [paragraph];
  final count = (total / maxWidth).ceil();
  final target = total / count;
  final lines = <_Line>[];
  var first = 0;
  var width = 0.0;
  for (var i = 0; i < words.length; i++) {
    final add = (i == first ? 0 : space) + widths[i];
    if (i > first &&
        width + add > target &&
        (width + add - target) > (target - width) &&
        lines.length < count - 1) {
      lines.add(join(first, i));
      first = i;
      width = 0;
    }
    width += (i == first ? 0 : space) + widths[i];
  }
  lines.add(join(first, words.length));
  return lines;
}

/// Shapes [text] for a label: at [weight], with [letterSpacing] and
/// [lineHeight] in ems, wrapped at [maxWidth] ems unless [singleLine], and
/// each line aligned by [align]: -1 left, 0 centre, 1 right. Null when the
/// fonts lack a glyph the text needs.
ShapedText? layoutText(
  GlyphFonts fonts,
  String text, {
  int weight = 400,
  double letterSpacing = 0,
  double lineHeight = 1.2,
  double maxWidth = double.infinity,
  int align = 0,
  bool singleLine = false,
  List<String> stack = const [],
  bool mapLibreBreaks = false,
  double Function(int index)? breakAdvance,
}) {
  final order = fonts.orderFor(stack);
  final baseline = mapLibreBreaks ? rangeBaseline : null;
  if (mapLibreBreaks && !singleLine && maxWidth.isFinite) {
    return _layoutLines(
      fonts,
      _mapLibreLines(
        fonts,
        text,
        weight,
        letterSpacing,
        maxWidth,
        order,
        breakAdvance,
      ),
      weight,
      letterSpacing,
      lineHeight,
      align,
      order,
      baseline,
    );
  }
  final lines = <_Line>[];
  var paragraph = <int>[];
  void endParagraph() {
    final bidi = Bidi.resolve(paragraph);
    final whole = (
      codes: paragraph,
      levels: bidi.levels,
      level: paragraph.isEmpty ? 0 : bidi.paragraphLevel,
    );
    lines.addAll(
      singleLine || maxWidth.isInfinite
          ? [whole]
          : _breakLines(fonts, whole, weight, letterSpacing, maxWidth, order),
    );
    paragraph = <int>[];
  }

  for (final c in text.runes) {
    if (c == 0x0A || c == 0x0D || c == 0x2028 || c == 0x2029) {
      if (singleLine) {
        paragraph.add(0x20);
      } else {
        endParagraph();
      }
      continue;
    }
    paragraph.add(c == 0x09 ? 0x20 : c);
  }
  endParagraph();
  return _layoutLines(
    fonts,
    lines,
    weight,
    letterSpacing,
    lineHeight,
    align,
    order,
    baseline,
  );
}

/// How far below the middle of its line, in ems, MapLibre sets the baseline
/// of a glyph from glyph ranges: they place a glyph 17 units of 24 above the
/// line's y and measure its top from 26 units above the baseline.
const rangeBaseline = (26 - 17) / 24;

/// A line's code points, the levels its paragraph resolved for them, and
/// that paragraph's embedding level.
typedef _Line = ({List<int> codes, List<int> levels, int level});

/// [text] broken into lines as MapLibre breaks a label drawn from glyph
/// ranges, the whole text weighed at once, its newlines among the breaks:
/// each code [advance] ems wide with its letter spacing, or as wide as the
/// fonts set it alone.
List<_Line> _mapLibreLines(
  GlyphFonts fonts,
  String text,
  int weight,
  double letterSpacing,
  double maxWidth,
  List<int> order,
  double Function(int index)? advance,
) {
  final codes = [for (final c in text.runes) c == 0x09 ? 0x20 : c];
  final widths = <int, double>{};
  double alone(int i) => widths[codes[i]] ??=
      (_shapeLine(fonts, [codes[i]], weight, 0, order)?.$2 ?? 0.5) +
      letterSpacing;
  final breaks = mapLibreLineBreaks(
    codes,
    advance ?? alone,
    maxWidth,
    spacing: letterSpacing,
  );
  final bidi = Bidi.resolve(codes);
  final lines = <_Line>[];
  var from = 0;
  for (final to in breaks) {
    var start = from, end = to;
    bool dropped(int i) => codes[i] == 0x0A || codes[i] == 0x0D;
    while (start < end && (dropped(start) || _space(codes[start]))) {
      start++;
    }
    while (end > start && (dropped(end - 1) || _space(codes[end - 1]))) {
      end--;
    }
    final kept = [
      for (var i = start; i < end; i++)
        if (!dropped(i)) i,
    ];
    lines.add((
      codes: [for (final i in kept) codes[i]],
      levels: [for (final i in kept) bidi.levels[i]],
      level: paragraphLevelAt(codes, start),
    ));
    from = to;
  }
  return lines;
}

/// [lines] shaped and stacked, each aligned by [align], each baseline
/// [baseline] ems below the middle of its line, or where the font's ascent
/// and descent centre it.
ShapedText? _layoutLines(
  GlyphFonts fonts,
  List<_Line> lines,
  int weight,
  double letterSpacing,
  double lineHeight,
  int align,
  List<int> order,
  double? baseline,
) {
  final shaped = <(List<double>, double)>[];
  for (final line in lines) {
    final one = _shapeLine(
      fonts,
      line.codes,
      weight,
      letterSpacing,
      order,
      paragraph: line,
    );
    if (one == null) return null;
    shaped.add(one);
  }
  final width = shaped.fold<double>(0, (a, l) => math.max(a, l.$2));
  final (ascent, descent) = fonts.metrics(order.first);
  final below = baseline ?? (ascent - descent) / 2;
  final out = <double>[];
  for (final (i, (glyphs, w)) in shaped.indexed) {
    final shift = switch (align) {
      < 0 => 0.0,
      > 0 => width - w,
      _ => (width - w) / 2,
    };
    final y = (i + 0.5) * lineHeight + below;
    for (var g = 0; g < glyphs.length; g += 5) {
      out.addAll([
        glyphs[g],
        glyphs[g + 1],
        glyphs[g + 2] + shift,
        glyphs[g + 3] + y,
        glyphs[g + 4],
      ]);
    }
  }
  return ShapedText(
    Float32List.fromList(out),
    width,
    shaped.length * lineHeight,
    shaped.length,
  );
}
