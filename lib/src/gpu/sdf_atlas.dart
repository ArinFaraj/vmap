import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../text/glyphs/glyph_pbf.dart';
import '../text/glyphs/glyph_table.dart';
import 'gpu_shim/gpu.dart' as gpu;
import 'make_texture.dart';

/// The glyphs' distance fields in one atlas: one byte a texel, glyphs
/// packed on shelves, each with a glyph pixel of empty space around it as
/// MapLibre's glyph atlas pads them.
class SdfAtlas {
  /// How many texels it is across, and at most how many down.
  static const side = 2048;

  /// How many texels it has down: a map in one script needs a quarter of it.
  int height = side ~/ 4;

  /// Whether a glyph did not fit since the last [empty].
  bool full = false;

  /// Lets go of every glyph for a new texture, twice as tall while it can be
  /// when this one is [full]. What is drawn next is placed again.
  gpu.Texture empty() {
    final tall = full && height < side ? height * 2 : height;
    final texture = createTexture(tall);
    height = tall;
    full = _dirty = false;
    _filled.clear();
    _texels.fillRange(0, _texels.length, 0);
    _shelfX = _shelfY = _shelfH = 0;
    _placed.clear();
    return texture;
  }

  /// The atlas's one channel is alpha on native: Flutter's OpenGL ES
  /// backend shows nothing of a red one on an Adreno 650, and Metal,
  /// Vulkan and OpenGL ES all read an alpha one in alpha. The web has red
  /// only. [channel] is which of red, green, blue and alpha a shader reads
  /// a distance from.
  static const _format = kIsWeb
      ? gpu.PixelFormat.r8UNormInt
      : gpu.PixelFormat.a8UNormInt;
  static const channel = kIsWeb ? 0 : 3;

  /// The shelf being filled, and whether it has a glyph not sent yet. The
  /// shelves under it are on the GPU alone, but for the [_filled] ones
  /// that are still to go.
  Uint8List _texels = Uint8List(side * 48);
  bool _dirty = false;
  final List<({Uint8List texels, int top, int rows})> _filled = [];
  int _shelfX = 0, _shelfY = 0, _shelfH = 0;

  /// Each glyph's corner by face and code point, or -1 for one with no
  /// ink.
  final GlyphTable<int> _placed = GlyphTable();

  /// A texture for the atlas, [height] texels tall, which [send] fills. Icons are drawn with
  /// it before the first glyph comes, and Vulkan reads only what was written.
  static gpu.Texture createTexture(int height) {
    final texture = makeTexture(
      gpu.StorageMode.hostVisible,
      side,
      height,
      format: _format,
    );
    gpu.overwriteTextureRows(texture, ByteData(side), top: 0, rows: 1);
    return texture;
  }

  /// The corner of [codePoint] of [face] as x plus y times the side,
  /// placing it the first time; -1 when it has no ink or does not fit.
  int corner(int face, int codePoint, PbfGlyph glyph) {
    final known = _placed.at(face, codePoint);
    if (known != null) return known;
    if (glyph.bitmap.isEmpty) {
      _placed.put(face, codePoint, -1);
      return -1;
    }
    const border = GlyphPbf.border;
    final pad = glyph.scale;
    final w = (glyph.width + 2 * border) * pad;
    final h = (glyph.height + 2 * border) * pad;
    if (_shelfX + w + 2 * pad > side) _nextShelf();
    if (_shelfY + h + 2 * pad > height) {
      full = true;
      return -1;
    }
    final room = (h + 2 * pad + 1) * side;
    if (_texels.length < room) {
      _texels = Uint8List(room)..setAll(0, _texels);
    }
    final x = _shelfX, y = _shelfY;
    for (var row = 0; row < h; row++) {
      final to = (pad + row) * side + x + pad;
      _texels.setRange(to, to + w, glyph.bitmap, row * w);
    }
    _shelfX += w + 2 * pad;
    _shelfH = math.max(_shelfH, h + 2 * pad);
    _dirty = true;
    final corner = x + y * side;
    _placed.put(face, codePoint, corner);
    return corner;
  }

  void _nextShelf() {
    if (_dirty) {
      _filled.add((texels: _texels, top: _shelfY, rows: _shelfH));
      _texels = Uint8List(side * 48);
      _dirty = false;
    } else {
      _texels.fillRange(0, _texels.length, 0);
    }
    _shelfX = 0;
    _shelfY += _shelfH;
    _shelfH = 0;
  }

  /// Sends [texture] the shelves that got a glyph since it was last sent,
  /// and an empty row under the last one: a glyph's lower edge is blended with
  /// it, and a new texture may hold anything.
  void send(gpu.Texture texture) {
    void write(Uint8List texels, int top, int rows) => gpu.overwriteTextureRows(
      texture,
      ByteData.sublistView(texels, 0, rows * side),
      top: top,
      rows: rows,
    );
    for (final (:texels, :top, :rows) in _filled) {
      write(texels, top, rows);
    }
    _filled.clear();
    if (!_dirty) return;
    write(_texels, _shelfY, math.min(_shelfH + 1, height - _shelfY));
    _dirty = false;
  }
}
