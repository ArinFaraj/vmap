import 'package:flutter/widgets.dart' show StringCharacters;

import '../../style/format.dart';
import '../bidi.dart' show hasRightToLeft;
import '../unicode.dart';
import 'letter_sheet.dart' show wordStarts;
import 'maplibre_shaping.dart';

/// A label's text whose words the glyph ranges lack are drawn letter by
/// letter with other fonts: [text] with one character for each such letter,
/// as [layoutRanges] takes it, and in [own] what each of its characters
/// stands for, null for one the ranges draw.
class LocalText {
  LocalText._(this.text, this.own);

  final String text;
  final List<OwnLetter?> own;

  /// The letters to draw with the device's fonts, the forms they take in
  /// right-to-left and, when [vertical], in vertical text among them.
  Set<String> letters({required bool vertical}) {
    final out = <String>{};
    final mirrored = hasRightToLeft(text.runes.toList());
    for (final letter in own) {
      if (letter == null || letter.ofFonts) continue;
      out.add(letter.text);
      if (letter.text.runes.length > 1) continue;
      final c = letter.text.runes.first;
      if (mirrored) out.add(String.fromCharCode(mirrorOf(c)));
      if (vertical) {
        if (verticalFormsIn(letter.text) case final form when form != '') {
          out.add(form);
        }
      }
    }
    return out;
  }

  /// Splits [text], which may be a formatted label's, into words and those
  /// into letters. [ranged] gives a word as the glyph ranges draw it, or null
  /// when they lack a letter of it, and [ofFonts] says whether the map's own
  /// fonts have all of one the ranges lack. A long run of a script without
  /// spaces may break between its words when it [wraps].
  static LocalText split(
    String text, {
    required String? Function(String word, int section) ranged,
    required bool Function(String word) ofFonts,
    required bool wraps,
  }) {
    final out = StringBuffer();
    final own = <OwnLetter?>[];
    final word = StringBuffer();
    var section = -1;
    void endWord() {
      if (word.isEmpty) return;
      final whole = word.toString();
      word.clear();
      if (ranged(whole, section) case final drawn?) {
        out.write(drawn);
        own.addAll(List.filled(drawn.runes.length, null));
        return;
      }
      final fromFonts = ofFonts(whole);
      final starts = wraps && !fromFonts && whole.runes.any(_unspaced)
          ? wordStarts(whole).toSet()
          : const <int>{};
      var at = 0;
      for (final letter
          in fromFonts
              ? whole.runes.map(String.fromCharCode)
              : lettersOf(whole)) {
        if (at > 0 && starts.contains(at)) {
          out.writeCharCode(0x200B);
          own.add(null);
        }
        at += letter.length;
        out.writeCharCode(letter.runes.first);
        own.add((text: letter, ofFonts: fromFonts));
      }
    }

    final codes = text.runes.toList();
    for (var i = 0; i < codes.length; i++) {
      final c = codes[i];
      if (c == formatMark && i + 1 < codes.length) {
        endWord();
        section = codes[++i] - formatIndexBase;
        out
          ..writeCharCode(c)
          ..writeCharCode(codes[i]);
      } else if (c == formatImage || _between(c)) {
        endWord();
        out.writeCharCode(c);
        final space = String.fromCharCode(c);
        own.add(
          c != formatImage && ranged(space, section) == null && ofFonts(space)
              ? (text: space, ofFonts: true)
              : null,
        );
      } else {
        word.writeCharCode(c);
      }
    }
    endWord();
    return LocalText._(out.toString(), own);
  }
}

/// Whether [c] stands between two words.
bool _between(int c) =>
    c == 0x0A || c == 0x0D || c == 0x09 || c == 0x200B || isSpaceSeparator(c);

/// Thai, Lao, Burmese and Khmer, which put no space between words.
bool _unspaced(int c) =>
    (c >= 0x0E00 && c <= 0x0EFF) ||
    (c >= 0x1000 && c <= 0x109F) ||
    (c >= 0x1780 && c <= 0x17FF);

/// [word] in the pieces that can be drawn each on its own: a word of a
/// cursive script whole, any other in its clusters, one that ends in a sign
/// that stacks the next letter under it together with that. A vowel written
/// after its letter, as Burmese has, is a cluster of its own and stays with
/// the letter.
List<String> lettersOf(String word) {
  if (word.runes.any(_joins)) return [word];
  final out = <String>[];
  for (final cluster in word.characters) {
    if (out.isNotEmpty &&
        (_stacks(out.last.runes.last) || cluster.startsWith(_mark))) {
      out.last += cluster;
    } else {
      out.add(cluster);
    }
  }
  return out;
}

bool _joins(int c) => switch (joiningOf(c)) {
  joinNone || joinTransparent || joinCausing => false,
  _ => true,
};

/// A virama, or a Khmer or Burmese sign that stacks the next consonant. The
/// Tamil one and the Burmese asat only stand over their own. A joiner after
/// one asks for it.
bool _stacks(int c) =>
    c == 0x200D || combiningClassOf(c) == 9 && c != 0x0BCD && c != 0x103A;

// ignore: valid_regexps
final _mark = RegExp(r'\p{M}', unicode: true);

// ignore: valid_regexps
final _emoji = RegExp(r'\p{Emoji_Presentation}|\uFE0F', unicode: true);

/// Whether [text] can be drawn in one colour from distance fields, which has
/// no picture letters in it.
bool drawnInOneColour(String text) => !_emoji.hasMatch(text);

/// Whether the map's fonts can set [word] a letter at a time: it has no marks
/// or joining letters, which only shaping places.
bool plainLetters(String word) =>
    word.runes.every((c) => !isMark(c) && !_joins(c));
