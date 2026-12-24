import 'expr.dart';

/// The light a style asks for past what MapLibre draws: cast shadows, sky
/// light, occlusion, haze over flat ground and lit windows. Read from the
/// style's `metadata`, where only the built in styles set it.
class MapLook {
  const MapLook({
    required this.sun,
    required this.sky,
    required this.bounce,
    required this.shade,
    required this.window,
    required this.shadow,
    required this.occlusion,
    required this.windows,
    required this.haze,
    required this.hazeFrom,
    required this.hazeTo,
    required this.thinRim,
  });

  static const key = 'vmap:look';

  static MapLook? of(Object? metadata) {
    if (metadata is! Map || metadata[key] is! Map) return null;
    final json = metadata[key]! as Map;
    List<double> light(String name) => [
      for (final v in json[name]! as List) (v as num).toDouble(),
    ];
    double number(String name) => (json[name]! as num).toDouble();
    final context = EvalContext();
    Rgba color(String name) =>
        Rgba.of(compileExpr(json[name])(context)) ?? const Rgba(0, 0, 0, 1);
    return MapLook(
      sun: light('sun'),
      sky: light('sky'),
      bounce: light('bounce'),
      shade: color('shade'),
      window: light('window'),
      shadow: number('shadow'),
      occlusion: number('occlusion'),
      windows: number('windows'),
      haze: number('haze'),
      hazeFrom: number('haze-from'),
      hazeTo: number('haze-to'),
      thinRim: json['thin-rim'] == true,
    );
  }

  /// Linear light: the sun's, the sky's and what the ground throws back.
  final List<double> sun, sky, bounce, window;

  /// What shadows tint the ground with.
  final Rgba shade;
  final double shadow, occlusion;

  /// The share of windows lit, 0 by day.
  final double windows;

  /// How strong the haze gets, and between which distances it thickens, in
  /// camera distances.
  final double haze, hazeFrom, hazeTo;

  /// The globe's thin rim of air.
  final bool thinRim;
}
