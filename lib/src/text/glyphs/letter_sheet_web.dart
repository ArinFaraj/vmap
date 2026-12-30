import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import '../../platform/web_pixels.dart';
import 'letter_sheet.dart';

/// Whether [drawLetters] runs in the worker that makes distance fields, as
/// a browser draws text there too.
const lettersInWorker = true;

const _width = 1024;

/// Draws [letters], each on its own, or returns null when it cannot.
Future<LetterSheet?> drawLetters(LetterFont font, List<String> letters) async {
  if (!globalContext.has('OffscreenCanvas')) return null;
  final families = [
    for (final name in font.families.split(','))
      if (name.isNotEmpty) '"${name.replaceAll(RegExp(r'["\\]'), '')}"',
    'sans-serif',
  ].join(', ');
  final look =
      '${font.italic ? 'italic' : 'normal'} ${font.weight} '
      '${letterEm}px $families';
  web.OffscreenCanvasRenderingContext2D? contextOf(int width, int height) {
    final canvas = web.OffscreenCanvas(width, height);
    final context = canvas.getContext(
      '2d',
      {'willReadFrequently': true}.jsify(),
    );
    if (context == null) return null;
    final made = context as web.OffscreenCanvasRenderingContext2D
      ..font = look
      ..textBaseline = 'alphabetic'
      ..textAlign = 'left'
      ..fillStyle = 'white'.toJS;
    if (font.language.isNotEmpty && context.has('lang')) {
      context['lang'] = font.language.toJS;
    }
    return made;
  }

  void direct(web.OffscreenCanvasRenderingContext2D context, String letter) =>
      context.direction = rightToLeft(letter) ? 'rtl' : 'ltr';

  final ruler = contextOf(1, 1);
  if (ruler == null) return null;
  final cells = Float64List(letters.length * LetterSheet.stride);
  for (final (i, letter) in letters.indexed) {
    direct(ruler, letter);
    final box = ruler.measureText(letter);
    final o = i * LetterSheet.stride;
    final left = box.actualBoundingBoxLeft.ceilToDouble() + 1;
    final top = box.actualBoundingBoxAscent.ceilToDouble() + 1;
    final right = box.actualBoundingBoxRight.ceilToDouble() + 1;
    final bottom = box.actualBoundingBoxDescent.ceilToDouble() + 1;
    cells
      ..[o + 2] = (left + right).clamp(1, _width).toDouble()
      ..[o + 3] = (top + bottom).clamp(1, _width).toDouble()
      ..[o + 4] = left
      ..[o + 5] = top
      ..[o + 6] = box.width;
  }
  final height = math.max(1, shelve(cells, _width));
  final sheet = contextOf(_width, height);
  if (sheet == null) return null;
  for (final (i, letter) in letters.indexed) {
    direct(sheet, letter);
    final o = i * LetterSheet.stride;
    sheet.fillText(
      letter,
      cells[o] + cells[o + 4],
      cells[o + 1] + cells[o + 5],
    );
  }
  return LetterSheet(
    canvasIsExact
        ? Uint8List.sublistView(
            sheet.getImageData(0, 0, _width, height).data.toDart,
          )
        : await exactPixels(sheet.canvas, _width, height),
    _width,
    cells,
  );
}

/// Where the words of [text] start, in a script that puts no space between
/// them.
List<int> wordStarts(String text) {
  final intl = globalContext['Intl'] as JSObject?;
  final segmenter = intl?['Segmenter'] as JSFunction?;
  if (segmenter == null) return const [0];
  final words = segmenter
      .callAsConstructorVarArgs<JSObject>([
        JSArray<JSString>(),
        {'granularity': 'word'}.jsify(),
      ])
      .callMethod<JSObject>('segment'.toJS, text.toJS);
  final all = (globalContext['Array'] as JSObject)
      .callMethod<JSArray<JSObject>>('from'.toJS, words)
      .toDart;
  return [for (final word in all) (word['index'] as JSNumber).toDartInt];
}
