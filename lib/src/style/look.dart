import 'dart:math' as math;

import 'expr.dart';

/// The light a style asks for past what MapLibre draws: cast shadows, sky
/// light, occlusion, haze over flat ground and lit windows. Read from the
/// style's `metadata`, where only the built in styles set it.
class MapLook {
  const MapLook({
    required this.sun,
    required this.sky,
    required this.bounce,
    required this.tint,
    required this.shade,
    required this.window,
    required this.shadow,
    required this.occlusion,
    required this.windows,
    required this.haze,
    required this.hazeFrom,
    required this.hazeTo,
    required this.thinRim,
    required this.buildings,
    required this.zooms,
    required this.pitches,
    required this.hills,
  });

  static const key = 'vmap:look';

  /// The look in [metadata], or null where there is none or it is not
  /// whole, as in a document written for another version.
  static MapLook? of(Object? metadata) {
    if (metadata is! Map || metadata[key] is! Map) return null;
    final json = metadata[key]! as Map;
    var whole = true;
    T missing<T>(T value) {
      whole = false;
      return value;
    }

    List<double> light(String name) => switch (json[name]) {
      [final num r, final num g, final num b] => [
        r.toDouble(),
        g.toDouble(),
        b.toDouble(),
      ],
      _ => missing(const [0, 0, 0]),
    };
    double number(String name) => switch (json[name]) {
      final num v => v.toDouble(),
      _ => missing(0),
    };
    (double, double) pair(String name) => switch (json[name]) {
      [final num a, final num b] when a < b => (a.toDouble(), b.toDouble()),
      _ => missing((0, 1)),
    };
    final look = MapLook(
      sun: light('sun'),
      sky: light('sky'),
      bounce: light('bounce'),
      tint: light('tint'),
      shade: Rgba.of(json['shade']) ?? missing(Rgba.black),
      window: light('window'),
      shadow: number('shadow'),
      occlusion: number('occlusion'),
      windows: number('windows'),
      haze: number('haze'),
      hazeFrom: number('haze-from'),
      hazeTo: number('haze-to'),
      thinRim: json['thin-rim'] == true,
      buildings: switch (json['buildings']) {
        final String id => id,
        _ => missing(''),
      },
      zooms: pair('building-zooms'),
      pitches: pair('building-pitches'),
      hills: pair('hill-pitches'),
    );
    return whole && look.hazeFrom < look.hazeTo ? look : null;
  }

  /// Linear light: the sun's, the sky's and what the ground throws back.
  final List<double> sun, sky, bounce, window;

  /// What the canvas renderer, which has none of this light, multiplies
  /// the buildings' colours by.
  final List<double> tint;

  /// What shadows tint the ground with.
  final Rgba shade;
  final double shadow, occlusion;

  /// The share of windows lit, 0 by day.
  final double windows;

  /// How strong the haze gets, and between which distances it thickens, in
  /// camera distances.
  final double haze, hazeFrom, hazeTo;

  /// How much haze a map tilted [pitch] degrees has.
  double hazeAt(double pitch) => haze * ((pitch - 20) / 25).clamp(0.0, 1.0);

  /// The globe's thin rim of air.
  final bool thinRim;

  /// The id of the layer of buildings this lights. They rise over [zooms]
  /// and as the map tilts over [pitches], from nothing to their full height.
  final String buildings;
  final (double, double) zooms, pitches;

  /// How much of their height the buildings have at style zoom [zoom] on a
  /// map tilted [pitch] degrees, from 0 to 1.
  double standing(double zoom, double pitch) =>
      _ease(zooms, zoom) * _ease(pitches, pitch);

  /// Whether the buildings are wanted for [standing] at [zoom] and [pitch], or
  /// for a map that has begun to tilt that far.
  bool wantsBuildings(double zoom, double pitch) =>
      _ease(zooms, zoom) > 0 && pitch > math.min(3, pitches.$1);

  /// How much of itself a building shows that has risen to [part] of its
  /// height as its tile arrives: it comes in over its plan on the ground.
  static double seen(double part) => _ease(const (0, 0.4), part);

  /// How much buildings with [part] of their height hide of what drives
  /// between them. Low ones look like the ground: cut off at their edges, a
  /// thing would lie in slivers with nothing in front of it.
  static double hides(double part) => _ease(const (0.25, 0.85), part);

  /// The ground rises as the map tilts over these degrees of pitch: from
  /// above, raised ground looks as shaded flat ground does and costs more.
  final (double, double) hills;

  /// How much of its height the ground has on a map tilted [pitch] degrees,
  /// from 0 to 1.
  double raised(double pitch) => _ease(hills, pitch);

  static double _ease((double, double) over, double v) {
    final (from, to) = over;
    final t = ((v - from) / (to - from)).clamp(0.0, 1.0);
    return t * t * (3 - 2 * t);
  }
}
