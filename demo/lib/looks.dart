import 'package:material_ui/material_ui.dart';
import 'package:vmap/vmap.dart';

/// A map style the demo offers, with the colours of its swatch.
enum Look {
  day('Day', VmapStyle.light, [Color(0xFFF4F2EC), Color(0xFFA9D3EE)]),
  night('Night', VmapStyle.dark, [Color(0xFF18202E), Color(0xFF3B5B8C)]),
  liberty(
    'Liberty',
    VmapStyle.url('https://tiles.openfreemap.org/styles/liberty'),
    [Color(0xFFF8F4F0), Color(0xFFFFCC88)],
  ),
  positron(
    'Positron',
    VmapStyle.url('https://tiles.openfreemap.org/styles/positron'),
    [Color(0xFFF2F3F0), Color(0xFFC2C8CA)],
  );

  const Look(this.label, this.style, this.swatch);

  final String label;
  final VmapStyle style;
  final List<Color> swatch;

  bool get dark => this == night;
}

/// The languages names are written in, the first a place has.
const languages = {
  'Local': <String>[],
  'English': ['en', 'latin'],
  'Kurdish': ['ckb', 'ku'],
  'Arabic': ['ar'],
};

class Tones {
  const Tones._({
    required this.ground,
    required this.surface,
    required this.text,
    required this.soft,
    required this.fill,
    required this.line,
    required this.accent,
    required this.onAccent,
    required this.shadow,
  });

  static const day = Tones._(
    ground: Color(0xFFF4F2EC),
    surface: Color(0xFFFFFFFF),
    text: Color(0xFF11161F),
    soft: Color(0xFF5E6675),
    fill: Color(0xFFF1F3F6),
    line: Color(0x14101828),
    accent: Color(0xFF11161F),
    onAccent: Color(0xFFFFFFFF),
    shadow: Color(0x1F101828),
  );

  static const night = Tones._(
    ground: Color(0xFF131925),
    surface: Color(0xFF161D2A),
    text: Color(0xFFF3F5F9),
    soft: Color(0xFFA0AABC),
    fill: Color(0xFF232C3C),
    line: Color(0x1FFFFFFF),
    accent: Color(0xFFF3F5F9),
    onAccent: Color(0xFF11161F),
    shadow: Color(0x66000000),
  );

  final Color ground, surface, text, soft, fill, line, accent, onAccent, shadow;

  static Tones of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? night : day;
}
