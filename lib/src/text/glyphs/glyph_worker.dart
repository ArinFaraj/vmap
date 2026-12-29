import 'dart:async';
import 'dart:typed_data';

import '../../platform.dart';
import 'glyph_ink.dart' show letterField;
import 'glyph_layout.dart';
import 'glyph_pbf.dart';
import 'glyph_raster.dart';
import 'letter_sheet.dart';

/// A page of glyphs drawn by a [GlyphRasterWorker]: [raster] is ready for
/// [imageFromRaster], and [cells] says where each glyph is in it.
typedef DrawnGlyphs = ({
  int width,
  int height,
  Object raster,
  Float64List cells,
});

/// A [GlyphRasterizer] in a worker of its own, so glyphs never cost a
/// frame: an isolate, or in a browser, the worker vmap ships, or failing
/// that the page's own thread, a batch at a time.
///
/// It starts with the first glyphs asked for, or with [start] before them: a
/// style with glyphs of its own may never need it, and in a browser it holds
/// a few megabytes and compiles its script. There it runs in the worker
/// [_beside] gives, one that builds tiles, when there is one.
class GlyphRasterWorker {
  GlyphRasterWorker(this._fonts, [this._beside]);

  final GlyphFonts _fonts;
  final Worker? Function()? _beside;
  bool _started = false;

  void start() {
    if (_started || _disposed) return;
    _started = true;
    startWorker(
      glyphWorkerMain,
      [
        glyphWorkerTag,
        [for (final b in _fonts.faceBytes) pack(b)],
        _fonts.familyNames,
      ],
      _reply,
      script: workerScript,
      debugName: 'vmap glyphs',
      beside: _beside?.call(),
      onDied: _startAgain,
    ).then((worker) {
      if (_disposed) return worker.close();
      _worker = worker;
      for (final request in _queued) {
        worker.send(request.wire);
      }
      _queued.clear();
    }, onError: (Object _) => _fail());
  }

  int _ends = 0;
  static const _mostEnds = 3;

  /// The worker ended with batches unanswered, which are asked for again
  /// from another.
  void _startAgain(Object _) {
    if (_disposed || _worker == null) return;
    _worker = null;
    if (++_ends > _mostEnds) return _fail();
    _started = false;
    _queued
      ..addAll(_given)
      ..addAll([for (final (:request, answer: _) in _waiting.values) request]);
    if (_waiting.isNotEmpty) start();
  }

  /// What the first message to a worker that draws glyphs starts with.
  static const glyphWorkerTag = 'vmap glyphs';

  /// The worker could not start: every batch waiting and asked for later
  /// fails, so no page waits forever.
  void _fail() {
    _dead = true;
    for (final (:answer, request: _) in _waiting.values) {
      answer.completeError(StateError('vmap glyphs: the worker did not start'));
    }
    _waiting.clear();
  }

  /// Whether pictures come as pixels, which no browser loses on the way.
  bool plain = plainRasters;

  bool _dead = false;
  final Map<int, ({_Request request, Completer<List<Object?>> answer})>
  _waiting = {};
  final List<_Request> _queued = [];

  /// The style's glyphs handed over, for the next worker should one end.
  final List<_AddPbf> _given = [];
  Worker? _worker;
  int _next = 0;
  bool _disposed = false;

  /// The worker's answer to the request [make] makes of the number it is
  /// given, which the answer starts with.
  Future<List<Object?>> _ask(_Request Function(int id) make) {
    if (_dead) {
      return Future.error(StateError('vmap glyphs: the worker did not start'));
    }
    start();
    final id = _next++, request = make(id);
    final answer = Completer<List<Object?>>();
    _waiting[id] = (request: request, answer: answer);
    _send(request);
    return answer.future;
  }

  Future<DrawnGlyphs> draw(PageKey key, List<int> ids) async => _Draw.answer(
    await _ask((id) => _Draw(id, key, Int32List.fromList(ids), plain)),
  );

  /// The distance fields of [glyphs] of [face] at [weight], one each.
  Future<List<PbfGlyph>> fields(
    int face,
    int weight,
    bool italic,
    List<int> glyphs,
  ) async => _Fields.answer(
    await _ask(
      (id) => _Fields(id, face, weight, italic, Int32List.fromList(glyphs)),
    ),
  );

  /// The distance fields of [letters] drawn with the device's own [font],
  /// numbered from [first]; null when it cannot draw text.
  Future<List<PbfGlyph>?> letters(
    LetterFont font,
    int first,
    List<String> letters,
  ) async {
    LetterSheet? sheet;
    if (!lettersInWorker) {
      sheet = await drawLetters(font, letters);
      if (sheet == null) return null;
    }
    return _Letters.answer(
      await _ask((id) => _Letters(id, font, first, letters, sheet)),
    );
  }

  void forget(PageKey key) => _send(_Forget(key));

  /// Hands the rasterizer the glyphs of a style glyph range for [face].
  void addPbf(int face, List<PbfGlyph> glyphs) {
    final request = _AddPbf(face, glyphs);
    _given.add(request);
    _send(request);
  }

  /// Lets go of every glyph [addPbf] handed over: their style has gone.
  void forgetPbf() {
    if (_given.isEmpty) return;
    _given.clear();
    _queued.removeWhere((request) => request is _AddPbf);
    _send(const _ForgetPbf());
  }

  /// Hands the rasterizer a font [GlyphFonts.add] took after the first.
  void addFont(Uint8List bytes, String family) {
    if (_started) _send(_AddFont(bytes, family));
  }

  void _send(_Request request) {
    if (_disposed) return;
    final worker = _worker;
    if (worker == null) {
      _queued.add(request);
    } else {
      worker.send(request.wire);
    }
  }

  void _reply(Object? message) {
    final m = message! as List<Object?>;
    _waiting.remove(m[0]! as int)?.answer.complete(m);
  }

  void dispose() {
    _disposed = true;
    _worker?.close();
    _queued.clear();
    _waiting.clear();
  }
}

/// What a worker drawing glyphs runs: [GlyphRasterWorker]'s other half.
Future<void> glyphWorkerMain(
  List<Object?> init,
  void Function(Object? message) send,
  Stream<Object?> inbox,
) async {
  final rasterizer = GlyphRasterizer(
    GlyphFonts([
      for (final f in init[1]! as List) unpackBytes(f!),
    ], families: (init[2] as List?)?.cast<String>()),
  );
  await for (final message in inbox) {
    switch (_Request.of(message! as List<Object?>)) {
      case _Forget(:final key):
        rasterizer.forget(key);
      case _AddPbf(:final face, :final glyphs):
        final known = rasterizer.ranges[face] ??= {};
        for (final g in glyphs) {
          known[g.id] = g;
        }
      case _ForgetPbf():
        rasterizer.ranges.clear();
      case _AddFont(:final bytes, :final family):
        rasterizer.fonts.add(bytes, family);
      case _Fields(
        :final id,
        :final face,
        :final weight,
        :final italic,
        :final glyphs,
      ):
        send(
          _Fields.reply(id, rasterizer.fields(face, weight, italic, glyphs)),
        );
      case _Letters(
        :final id,
        :final font,
        :final first,
        :final letters,
        :final sheet,
      ):
        send(
          _Letters.reply(id, await _lettersSafely(font, first, letters, sheet)),
        );
      case _Draw(:final id, :final key, :final ids, :final plain):
        final r = _drawSafely(rasterizer, key, ids);
        final raster = await rasterForPage(
          r.pixels,
          r.width,
          r.height,
          plain: plain,
        );
        send(_Draw.reply(id, r, raster));
      case null:
    }
  }
}

/// [ids] drawn by [rasterizer], or an empty raster when a glyph cannot be.
GlyphRaster _drawSafely(
  GlyphRasterizer rasterizer,
  PageKey key,
  List<int> ids,
) {
  try {
    return rasterizer.draw(key, ids);
  } catch (_) {
    return GlyphRaster(1, 1, Uint8List(4), Float64List(0));
  }
}

/// The fields of [letters], from [sheet] when they are drawn already, or null
/// when they cannot be drawn.
Future<List<PbfGlyph>?> _lettersSafely(
  LetterFont font,
  int first,
  List<String> letters,
  LetterSheet? sheet,
) async {
  try {
    final drawn = sheet ?? await drawLetters(font, letters);
    if (drawn == null) return null;
    return [
      for (var i = 0; i < letters.length; i++) letterField(first + i, drawn, i),
    ];
  } catch (_) {
    return null;
  }
}

/// What a [GlyphRasterWorker] asks of its worker. A request crosses as
/// [wire], a list of plain values with its kind first, which its own
/// `fromWire` reads back; one that is answered carries the number its answer starts with,
/// and says how the answer crosses too.
sealed class _Request {
  const _Request();

  List<Object?> get wire;

  /// The request [wire] holds, or null for a kind no worker knows.
  static _Request? of(List<Object?> wire) => switch (wire[0]) {
    _Draw.kind => _Draw.fromWire(wire),
    _Fields.kind => _Fields.fromWire(wire),
    _Letters.kind => _Letters.fromWire(wire),
    _Forget.kind => _Forget.fromWire(wire),
    _AddPbf.kind => _AddPbf.fromWire(wire),
    _ForgetPbf.kind => const _ForgetPbf(),
    _AddFont.kind => _AddFont.fromWire(wire),
    _ => null,
  };
}

/// Draws the glyphs [ids] into a page of the look [key].
final class _Draw extends _Request {
  const _Draw(this.id, this.key, this.ids, this.plain);

  _Draw.fromWire(List<Object?> wire)
    : id = wire[1]! as int,
      key = _keyOf(wire, 2),
      ids = wire[2 + _keyLength]! as List<int>,
      plain = wire[3 + _keyLength] == 1;

  static const kind = 'd';

  final int id;
  final PageKey key;
  final List<int> ids;
  final bool plain;

  @override
  List<Object?> get wire => [kind, id, ..._keyWire(key), ids, plain ? 1 : 0];

  static List<Object?> reply(int id, GlyphRaster drawn, Object raster) => [
    id,
    drawn.width,
    drawn.height,
    raster,
    drawn.cells,
  ];

  static DrawnGlyphs answer(List<Object?> reply) => (
    width: reply[1]! as int,
    height: reply[2]! as int,
    raster: reply[3]!,
    cells: reply[4]! as Float64List,
  );
}

/// Makes the distance fields of [glyphs] of font [face] at a look.
final class _Fields extends _Request {
  const _Fields(this.id, this.face, this.weight, this.italic, this.glyphs);

  _Fields.fromWire(List<Object?> wire)
    : id = wire[1]! as int,
      face = wire[2]! as int,
      weight = wire[3]! as int,
      italic = wire[4] == 1,
      glyphs = wire[5]! as List<int>;

  static const kind = 's';

  final int id, face, weight;
  final bool italic;
  final List<int> glyphs;

  @override
  List<Object?> get wire => [kind, id, face, weight, italic ? 1 : 0, glyphs];

  static List<Object?> reply(int id, List<PbfGlyph> fields) => [
    id,
    _glyphsWire(fields),
  ];

  static List<PbfGlyph> answer(List<Object?> reply) =>
      _glyphsOf(reply[1]! as List);
}

/// Makes the distance fields of [letters], numbered from [first], of the
/// device's own [font], cut from [sheet] or drawn by the worker.
final class _Letters extends _Request {
  const _Letters(this.id, this.font, this.first, this.letters, this.sheet);

  _Letters.fromWire(List<Object?> wire)
    : id = wire[1]! as int,
      font = (
        weight: wire[2]! as int,
        italic: wire[3] == 1,
        families: wire[4]! as String,
        language: wire[5]! as String,
      ),
      first = wire[6]! as int,
      letters = (wire[7]! as List).cast<String>(),
      sheet = switch (wire[8]) {
        final Uint8List pixels => LetterSheet(
          pixels,
          wire[9]! as int,
          wire[10]! as Float64List,
        ),
        _ => null,
      };

  static const kind = 'l';

  final int id, first;
  final LetterFont font;
  final List<String> letters;
  final LetterSheet? sheet;

  @override
  List<Object?> get wire => [
    kind,
    id,
    font.weight,
    font.italic ? 1 : 0,
    font.families,
    font.language,
    first,
    letters,
    sheet?.pixels,
    sheet?.width,
    sheet?.cells,
  ];

  static List<Object?> reply(int id, List<PbfGlyph>? made) => [
    id,
    made == null ? null : _glyphsWire(made),
  ];

  static List<PbfGlyph>? answer(List<Object?> reply) => switch (reply[1]) {
    final List<Object?> made => _glyphsOf(made),
    _ => null,
  };
}

/// Lets go of the page of the look [key].
final class _Forget extends _Request {
  const _Forget(this.key);

  _Forget.fromWire(List<Object?> wire) : key = _keyOf(wire, 1);

  static const kind = 'f';

  final PageKey key;

  @override
  List<Object?> get wire => [kind, ..._keyWire(key)];
}

/// Hands over the glyphs of a style glyph range for [face].
final class _AddPbf extends _Request {
  const _AddPbf(this.face, this.glyphs);

  _AddPbf.fromWire(List<Object?> wire)
    : face = wire[1]! as int,
      glyphs = _glyphsOf(wire[2]! as List);

  static const kind = 'p';

  final int face;
  final List<PbfGlyph> glyphs;

  @override
  List<Object?> get wire => [kind, face, _glyphsWire(glyphs)];
}

/// Lets go of the glyphs of every style glyph range.
final class _ForgetPbf extends _Request {
  const _ForgetPbf();

  static const kind = 'g';

  @override
  List<Object?> get wire => const [kind];
}

/// Hands over the font file [bytes] of [family].
final class _AddFont extends _Request {
  const _AddFont(this.bytes, this.family);

  _AddFont.fromWire(List<Object?> wire)
    : bytes = unpackBytes(wire[1]!),
      family = wire[2]! as String;

  static const kind = 'a';

  final Uint8List bytes;
  final String family;

  @override
  List<Object?> get wire => [kind, pack(bytes), family];
}

List<Object?> _glyphsWire(List<PbfGlyph> glyphs) => [
  for (final g in glyphs)
    [g.id, g.bitmap, g.width, g.height, g.left, g.top, g.advance, g.scale],
];

List<PbfGlyph> _glyphsOf(List<Object?> wire) => [
  for (final g in wire.cast<List<Object?>>())
    PbfGlyph(
      g[0]! as int,
      g[1]! as Uint8List,
      g[2]! as int,
      g[3]! as int,
      g[4]! as int,
      g[5]! as int,
      (g[6]! as num).toDouble(),
      scale: g[7]! as int,
    ),
];

const _keyLength = 7;

List<Object?> _keyWire(PageKey key) => [
  key.size,
  key.weight,
  key.italic ? 1 : 0,
  key.halo,
  key.blur,
  key.sixteenths,
  key.phase,
];

PageKey _keyOf(List<Object?> wire, int at) => (
  size: wire[at]! as int,
  weight: wire[at + 1]! as int,
  italic: wire[at + 2] == 1,
  halo: wire[at + 3]! as int,
  blur: wire[at + 4]! as int,
  sixteenths: wire[at + 5]! as int,
  phase: wire[at + 6]! as int,
);
