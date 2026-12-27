import 'dart:math' as math;
import 'dart:typed_data';

import '../labels/sdf_text.dart';

/// One glyph as sdf.vert reads it: [floats] packed numbers, each a whole
/// one below 2^24, which a float holds exactly.
abstract final class SdfWords {
  static const floats = 4;
  static const bytes = floats * 4;

  /// Added to the first number of a glyph whose halo is drawn, not its ink.
  static const halo = 8388608.0;

  /// How far from its label's middle a glyph can lie, in glyph pixels.
  static const reach = 2047.0;

  /// Writes a glyph whose quad starts at texel [tx], [ty] of the atlas and
  /// spans [tw] by [th] glyph pixels, its corner [x], [y] glyph pixels from its
  /// label's middle, turned [angle] radians, of a [fine] glyph with two
  /// texels to a pixel each way. False when it cannot be packed.
  static bool pack(
    Float32List out,
    int o,
    int tx,
    int ty,
    int tw,
    int th,
    double x,
    double y,
    double angle, {
    bool fine = false,
  }) {
    if (tw > 255 || th > 255 || !(x.abs() < reach) || !(y.abs() < reach)) {
      return false;
    }
    final turn = (angle * (16384 / (2 * math.pi))).round() & 16383;
    out
      ..[o] = (tx + (fine ? 2048 : 0) + ty * 4096).toDouble()
      ..[o + 1] = (tw + th * 256).toDouble()
      ..[o + 2] = ((x * 32).round() + 65536 + (turn >> 7) * 131072).toDouble()
      ..[o + 3] = ((y * 32).round() + 65536 + (turn & 127) * 131072).toDouble();
    return true;
  }
}

/// The labels of a draw and how they look, sdf.vert's SdfLabels: entries of
/// four floats, a label's [labelEntries] or a look's.
class SdfBlock {
  static const entries = 240;
  static const bytes = entries * 16;
  static const labelEntries = 2;
  static const onGround = 256, isIcon = 512, stands = 1024;

  final Float32List floats = Float32List(entries * 4);
  int used = 0;

  /// Told apart from every other block filled, for a look to remember
  /// where it is in this one.
  int _serial = 0;
  static int _serials = 0;

  void clear() {
    used = 0;
    _serial = ++_serials;
  }

  /// Whether a label that looks as [look] still fits.
  bool fits(SdfLook look) =>
      used + labelEntries + (look.block == _serial ? 0 : _entriesOf(look)) <=
      entries;

  static int _entriesOf(SdfLook look) => look.icon == null ? 3 : 6;

  int _lookAt(SdfLook look) {
    if (look.block == _serial) return look.entry;
    final at = used;
    used += _entriesOf(look);
    look
      ..block = _serial
      ..entry = at;
    final o = at * 4, ink = look.ink, halo = look.halo;
    for (var i = 0; i < 4; i++) {
      floats[o + i] = ink[i];
      floats[o + 4 + i] = halo == null ? 0 : halo[i];
    }
    floats
      ..[o + 8] = look.haloWidth
      ..[o + 9] = look.haloBlur
      ..[o + 10] = look.fontScale
      ..[o + 11] = look.gammaScale;
    if (look.icon case final icon?) {
      floats.setRange(o + 12, o + 24, icon);
    }
    return at;
  }

  /// Adds the label [record] at [from] holds, which looks as [look], and
  /// returns its first entry. Its fourth number is [onGround], [isIcon] or
  /// zero.
  int add(Float32List record, int from, SdfLook look) {
    final lookAt = _lookAt(look);
    final at = used;
    used += labelEntries;
    final o = at * 4;
    for (var i = 0; i < 8; i++) {
      floats[o + i] = record[from + i];
    }
    floats[o + 3] += lookAt;
    return at;
  }
}
