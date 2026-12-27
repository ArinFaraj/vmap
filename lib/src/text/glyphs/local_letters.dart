import 'dart:async';

import 'glyph_pbf.dart';
import 'glyph_worker.dart';
import 'letter_sheet.dart';

/// Letters no glyph range or font of the map's has, drawn as distance fields
/// with the device's own fonts, as MapLibre draws them. A [LetterFont] is a
/// face from [firstFace] up, and a letter, which can be a whole cluster of
/// characters or a word, is numbered as it is first asked for.
class LocalLetters implements PbfGlyphs {
  LocalLetters(this._worker, this._landed);

  static const firstFace = 1024;

  /// Letters drawn at once at most.
  static const _batch = 96;

  final GlyphRasterWorker _worker;
  final void Function() _landed;

  final Map<LetterFont, int> _faces = {};
  final List<_Face> _all = [];
  bool _disposed = false;

  /// Batches asked for and not yet drawn.
  int pending = 0;

  /// Set once the device drew none.
  bool failed = false;

  int face(LetterFont font) => _faces.putIfAbsent(font, () {
    _all.add(_Face(font));
    return firstFace + _all.length - 1;
  });

  @override
  PbfGlyph? glyph(int face, int number) {
    final drawn = _all[face - firstFace].drawn;
    return number < drawn.length ? drawn[number] : null;
  }

  /// The number of [letter] in [face], or -1 for one not asked for.
  int numberOf(int face, String letter) =>
      _all[face - firstFace].numbers[letter] ?? -1;

  /// Whether all [letters] are drawn in [face], asking for those that are not.
  bool ready(int face, Iterable<String> letters) {
    final of = _all[face - firstFace];
    var all = true;
    for (final letter in letters) {
      final number = of.numbers.putIfAbsent(letter, () {
        of
          ..asked.add(letter)
          ..drawn.add(null);
        return of.drawn.length - 1;
      });
      if (of.drawn[number] == null) all = false;
    }
    if (of.asked.length > of.sent && !of.sending) {
      of.sending = true;
      pending++;
      scheduleMicrotask(() => _send(of));
    }
    return all;
  }

  Future<void> _send(_Face of) async {
    try {
      while (of.sent < of.asked.length && !_disposed) {
        final first = of.sent;
        final end = first + _batch < of.asked.length
            ? first + _batch
            : of.asked.length;
        of.sent = end;
        List<PbfGlyph>? made;
        try {
          made = await _worker.letters(
            of.font,
            first,
            of.asked.sublist(first, end),
          );
        } catch (_) {}
        if (_disposed) return;
        if (made == null) failed = true;
        for (var i = first; i < end; i++) {
          of.drawn[i] = made == null ? PbfGlyph.blank(i) : made[i - first];
        }
        _landed();
      }
    } finally {
      of.sending = false;
      pending--;
    }
  }

  void dispose() => _disposed = true;
}

class _Face {
  _Face(this.font);

  final LetterFont font;
  final Map<String, int> numbers = {};
  final List<String> asked = [];
  final List<PbfGlyph?> drawn = [];
  int sent = 0;
  bool sending = false;
}
