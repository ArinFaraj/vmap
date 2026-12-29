import 'dart:typed_data';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/services.dart' show rootBundle;

/// A font labels may be shaped with: a TrueType or OpenType file with
/// TrueType outlines, and the family a style's `text-font` names it by.
/// A style asking for "Noto Sans Bold" finds a font registered as
/// "Noto Sans"; a variable font gives every weight it has.
class VmapFont {
  /// The font file [bytes], found by the name [family].
  const VmapFont(this.family, this.bytes);

  /// The family a style's `text-font` names it by, such as `Noto Sans`.
  final String family;

  /// The font file.
  final Uint8List bytes;

  /// The font in the app's assets at [key].
  static Future<VmapFont> asset(String family, String key) async =>
      VmapFont(family, (await rootBundle.load(key)).buffer.asUint8List());

  @override
  bool operator ==(Object other) =>
      other is VmapFont &&
      other.family == family &&
      listEquals(other.bytes, bytes);

  @override
  int get hashCode => Object.hash(family, bytes.length);
}
