import 'dart:async';
import 'dart:typed_data';

import 'glyph_layout.dart';
import 'glyph_pbf.dart';
import 'glyph_worker.dart';
import 'glyph_table.dart';
import 'local_letters.dart';

/// A weight and slant a font file is drawn at, numbered among the [count]
/// a font has.
extension type const FontLook._(int _index) {
  FontLook(int weight, bool italic)
    : _index = GlyphFonts.snapWeight(weight) ~/ 100 * 2 + (italic ? 1 : 0);

  static const count = 20;

  /// Font files the faces below [GlyphPbf.firstFace] have room for.
  static const fonts = GlyphPbf.firstFace ~/ count;

  int get weight => _index ~/ 2 * 100;
  bool get italic => _index.isOdd;

  /// The face the glyphs of font file [font] have among distance fields.
  int face(int font) => font * count + _index;
}

/// Whether a text's glyphs can be drawn as distance fields.
enum FieldsState {
  ready,

  /// Asked for, and drawn when they land.
  coming,

  /// A font of the text has no face among distance fields.
  never,
}

/// Distance field glyphs for every label: the style's glyph ranges, and
/// fields made from vmap's own fonts as labels need them. A face below
/// [GlyphPbf.firstFace] is a font file at a [FontLook], its glyphs looked
/// up by glyph id.
class FieldGlyphs implements PbfGlyphs {
  FieldGlyphs(this._worker, this._landed);

  final GlyphRasterWorker _worker;
  final void Function() _landed;

  /// The style's glyph ranges, which faces from [GlyphPbf.firstFace] up are
  /// looked up in.
  PbfGlyphs? ranges;

  /// Letters drawn with the device's own fonts, the faces from
  /// [LocalLetters.firstFace] up.
  late final LocalLetters letters = LocalLetters(_worker, _landed);

  final GlyphTable<PbfGlyph> _fields = GlyphTable();
  final GlyphTable<bool> _asked = GlyphTable();
  bool _disposed = false;

  /// Glyphs to ask for once every label of the frame has said what it lacks.
  final Map<(int, FontLook), List<int>> _next = {};

  /// Batches of fields asked for and not yet made.
  int get pending => _pending + letters.pending;
  int _pending = 0;

  @override
  PbfGlyph? glyph(int face, int codePoint) => face < GlyphPbf.firstFace
      ? _fields.at(face, codePoint)
      : face < LocalLetters.firstFace
      ? ranges?.glyph(face, codePoint)
      : letters.glyph(face, codePoint);

  /// Whether every glyph of [shaped], five numbers a glyph with its font
  /// and glyph id first, has its field at [look], asking for those that
  /// have not. Glyphs of any other face have theirs.
  FieldsState state(Float32List shaped, FontLook look) {
    for (var i = 0; i < shaped.length; i += 5) {
      final font = shaped[i];
      if (font >= FontLook.fonts && font < GlyphPbf.firstFace) {
        return FieldsState.never;
      }
    }
    var all = true;
    for (var i = 0; i < shaped.length; i += 5) {
      final font = shaped[i].toInt();
      if (font < 0 || font >= GlyphPbf.firstFace) continue;
      final face = look.face(font), glyph = shaped[i + 1].toInt();
      if (_fields.at(face, glyph) != null) continue;
      all = false;
      if (_asked.at(face, glyph) != null) continue;
      _asked.put(face, glyph, true);
      (_next[(font, look)] ??= _queue(font, look)).add(glyph);
    }
    return all ? FieldsState.ready : FieldsState.coming;
  }

  List<int> _queue(int font, FontLook look) {
    final glyphs = <int>[];
    _pending++;
    scheduleMicrotask(() {
      _next.remove((font, look));
      _ask(font, look, glyphs);
    });
    return glyphs;
  }

  Future<void> _ask(int font, FontLook look, List<int> glyphs) async {
    final face = look.face(font);
    try {
      final made = await _worker.fields(font, look.weight, look.italic, glyphs);
      if (_disposed) return;
      for (final g in made) {
        _fields.put(face, g.id, g);
      }
    } catch (_) {
      // Glyphs whose fields could not be made are drawn without ink, so
      // their labels show what did arrive.
      for (final g in glyphs) {
        _fields.put(face, g, PbfGlyph.blank(g));
      }
    } finally {
      _pending--;
      if (!_disposed) _landed();
    }
  }

  void dispose() {
    _disposed = true;
    letters.dispose();
  }
}
