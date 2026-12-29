/// The layout choices where vmap's own look and MapLibre's differ.
class LabelRules {
  const LabelRules._({
    required this.lineHeight,
    required this.snapIcons,
    required this.spreadNames,
    required this.placedLead,
    required this.placesByTile,
    required this.quantizesPoints,
    required this.roadsAsMapLibre,
    required this.leastRoadHeight,
    required this.leastFacing,
  });

  /// vmap's look: lines a little tighter, icons on whole device pixels so
  /// they stay crisp, a name spaced along a road kept from its own, and a
  /// label that showed kept ahead of newcomers so the map does not flicker.
  static const vmap = LabelRules._(
    lineHeight: 1.15,
    snapIcons: true,
    spreadNames: true,
    placedLead: 45,
    placesByTile: false,
    quantizesPoints: false,
    roadsAsMapLibre: false,
    leastRoadHeight: 2.5,
    leastFacing: 0.35,
  );

  /// A style drawn as MapLibre draws it, with its own glyph ranges.
  static const mapLibre = LabelRules._(
    lineHeight: 1.2,
    snapIcons: false,
    spreadNames: false,
    placedLead: 0,
    placesByTile: true,
    quantizesPoints: true,
    roadsAsMapLibre: true,
    leastRoadHeight: 0,
    leastFacing: 0,
  );

  /// Line height in ems when the style gives none.
  final double lineHeight;

  /// Whether an upright icon is moved to the nearest device pixel.
  final bool snapIcons;

  /// Whether an upright name spaced along a line is left out near another
  /// of the same name; MapLibre places each at its spacing.
  final bool spreadNames;

  /// How many ranks a label placed in the last pass moves up.
  final int placedLead;

  /// Whether labels of one rank are placed tile by tile, as MapLibre
  /// orders them, rather than in the order the sources list them.
  final bool placesByTile;

  /// Whether a point's box is cut to MapLibre's 16 tile units to the pixel.
  final bool quantizesPoints;

  /// Whether a name along a line is fitted to its road, spaced from its
  /// own and weighed against the rest as MapLibre does: collision circles,
  /// the layer's overlap settings, and no extra room around it.
  final bool roadsAsMapLibre;

  /// How many pixels tall an em of a name lying on a tilted map must stand
  /// on the screen. Far off the ground is seen so nearly from the side that
  /// a name on it is a dark dash nobody can read.
  final double leastRoadHeight;

  /// How squarely the camera must see a place on the globe for it to be
  /// named, from 0 at the globe's edge to 1, less as the map tilts. A name
  /// nearer the edge hangs over it into the sky.
  final double leastFacing;

  /// Whether a name lying on a tilted map, [size] an em, is seen too nearly
  /// from the side to be read where the label scale is [ratio]. [slant] is
  /// how tall the ground at the middle of the screen looks. One that is
  /// [shown] stays a little longer, so a small move does not turn it on and
  /// off.
  bool lostToTilt(
    double size,
    double ratio,
    double slant, {
    required bool shown,
  }) =>
      size * ratio * slant * (2 * ratio - 1) <
      leastRoadHeight * (shown ? 0.85 : 1);
}
