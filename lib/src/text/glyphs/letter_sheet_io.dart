import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'letter_sheet.dart';

/// Whether [drawLetters] runs in the worker that makes distance fields: here
/// Flutter draws them, on the main isolate.
const lettersInWorker = false;

const _width = 2048;
const _margin = letterEm ~/ 2;

/// Draws [letters], each on its own, or returns null when it cannot.
Future<LetterSheet?> drawLetters(LetterFont font, List<String> letters) async {
  final families = [
    for (final name in font.families.split(','))
      if (name.isNotEmpty) name,
  ];
  final laid = <ui.Paragraph>[];
  final cells = Float64List(letters.length * LetterSheet.stride);
  final language = font.language.split('-');
  try {
    for (final (i, letter) in letters.indexed) {
      final builder =
          ui.ParagraphBuilder(
              ui.ParagraphStyle(
                textDirection: rightToLeft(letter)
                    ? ui.TextDirection.rtl
                    : ui.TextDirection.ltr,
                textAlign: ui.TextAlign.left,
                maxLines: 1,
              ),
            )
            ..pushStyle(
              ui.TextStyle(
                color: const ui.Color(0xFFFFFFFF),
                fontSize: letterEm.toDouble(),
                fontFamily: families.firstOrNull,
                fontFamilyFallback: families.skip(1).toList(),
                fontWeight:
                    ui.FontWeight.values[(font.weight ~/ 100 - 1).clamp(0, 8)],
                fontVariations: [
                  ui.FontVariation('wght', font.weight.toDouble()),
                ],
                fontStyle: font.italic
                    ? ui.FontStyle.italic
                    : ui.FontStyle.normal,
                locale: language.first.isEmpty
                    ? null
                    : ui.Locale.fromSubtags(
                        languageCode: language.first,
                        scriptCode: language
                            .where((part) => part.length == 4)
                            .firstOrNull,
                        countryCode: language
                            .skip(1)
                            .where((part) => part.length < 4)
                            .firstOrNull,
                      ),
              ),
            )
            ..addText(letter);
      final paragraph = builder.build()
        ..layout(const ui.ParagraphConstraints(width: double.infinity));
      laid.add(paragraph);
      final advance = paragraph.maxIntrinsicWidth;
      cells
        ..[i * LetterSheet.stride + 2] = math.min(
          (advance + _margin * 2).ceilToDouble(),
          _width.toDouble(),
        )
        ..[i * LetterSheet.stride + 3] = (paragraph.height + _margin * 2)
            .ceilToDouble()
        ..[i * LetterSheet.stride + 4] = _margin.toDouble()
        ..[i * LetterSheet.stride + 5] =
            _margin + paragraph.alphabeticBaseline.roundToDouble()
        ..[i * LetterSheet.stride + 6] = advance;
    }
    final height = shelve(cells, _width);
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    for (final (i, paragraph) in laid.indexed) {
      final o = i * LetterSheet.stride, line = paragraph.alphabeticBaseline;
      canvas
        ..save()
        ..clipRect(
          ui.Rect.fromLTWH(cells[o], cells[o + 1], cells[o + 2], cells[o + 3]),
        )
        ..drawParagraph(
          paragraph,
          ui.Offset(
            cells[o] + cells[o + 4],
            cells[o + 1] + cells[o + 5] - line,
          ),
        )
        ..restore();
    }
    final picture = recorder.endRecording();
    final ui.Image image;
    try {
      image = await picture.toImage(_width, height);
    } finally {
      picture.dispose();
    }
    try {
      final data = await image.toByteData();
      return data == null
          ? null
          : LetterSheet(Uint8List.sublistView(data), _width, cells);
    } finally {
      image.dispose();
    }
  } finally {
    for (final paragraph in laid) {
      paragraph.dispose();
    }
  }
}

/// Where the words of [text] start, in a script that puts no space between
/// them.
List<int> wordStarts(String text) {
  final paragraph =
      (ui.ParagraphBuilder(ui.ParagraphStyle())..addText(text)).build()
        ..layout(const ui.ParagraphConstraints(width: double.infinity));
  final out = <int>[];
  try {
    for (var at = 0; at < text.length;) {
      out.add(at);
      final end = paragraph.getWordBoundary(ui.TextPosition(offset: at)).end;
      at = math.max(end, at + 1);
    }
  } finally {
    paragraph.dispose();
  }
  return out;
}
