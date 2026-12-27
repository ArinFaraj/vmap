import 'dart:ui' show Color;

import '../style/palette.dart';
import '../style/style.dart';

/// The built in [style] for someone who asks the system for more [contrast]
/// or for [bold] text. A style of the app's own is left as it is.
VmapStyle legible(
  VmapStyle style, {
  required bool contrast,
  required bool bold,
}) {
  final palette = style.palette;
  if (palette == null || !contrast && !bold) return style;
  return VmapStyle.builtIn(
    palette: contrast ? withContrast(palette) : palette,
    tileJsonUrl: style.tileJsonUrl!,
    languages: style.languages,
    // ignore: deprecated_member_use_from_same_package
    nameKeys: style.nameKeys,
    edits: [if (bold) ..._bolder(style), ...style.edits],
    hills: style.hills,
    zoomOffset: style.zoomOffset,
  );
}

/// [palette] with names at 7 to 1 against their outline, and roads, paths,
/// railways and borders at 3 to 1 against the land.
VmapPalette withContrast(VmapPalette palette) {
  final night = palette.background.computeLuminance() < 0.2;
  final ink = night ? const Color(0xFFFFFFFF) : const Color(0xFF000000);
  Color name(Color color) => _apart(color, palette.halo, 7, ink);
  Color line(Color color) => _apart(color, palette.background, 3, ink);
  return palette.copyWith(
    labelPrimary: name(palette.labelPrimary),
    labelSecondary: name(palette.labelSecondary),
    labelRoad: name(palette.labelRoad),
    labelWater: name(palette.labelWater),
    labelMarker: name(palette.labelMarker),
    boundary: line(palette.boundary),
    rail: line(palette.rail),
    path: line(palette.path),
    casing: night ? null : line(palette.casing),
    road: night ? line(palette.road) : null,
    trunkCasing: night ? null : line(palette.trunkCasing),
    motorwayCasing: night ? null : line(palette.motorwayCasing),
  );
}

/// [color], as far towards [ink] as it takes to stand [ratio] to 1 against
/// [ground].
Color _apart(Color color, Color ground, double ratio, Color ink) {
  for (var share = 0.0; share < 1; share += 0.04) {
    final mixed = Color.lerp(color, ink, share)!;
    if (contrastOf(mixed, ground) >= ratio) return mixed;
  }
  return ink;
}

/// The contrast of two colours as WCAG 2 counts it, 1 to 21.
double contrastOf(Color a, Color b) {
  final x = a.computeLuminance() + 0.05, y = b.computeLuminance() + 0.05;
  return x > y ? x / y : y / x;
}

List<VmapStyleEdit> _bolder(VmapStyle style) => [
  for (final layer in style.document!['layers']! as List)
    if (layer case {
      'id': final String id,
      'layout': {'text-font': [final String font]},
    })
      VmapStyleEdit.layout(id, 'text-font', [
        font.contains('Semibold')
            ? font.replaceFirst('Semibold', 'Bold')
            : font.replaceFirst('Medium', 'Semibold'),
      ]),
];
