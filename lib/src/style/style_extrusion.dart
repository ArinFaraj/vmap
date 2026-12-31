import 'dart:math' as math;

import 'expr.dart';

/// What a `fill-extrusion` layer reads per building.
class Extrude {
  const Extrude(
    this.height,
    this.base,
    this.color, {
    this.verticalGradient = true,
    this.roundedCorners,
    this.pattern,
    this.opacity,
    this.readsState = false,
  });

  final Expr height;
  final Expr base;
  final Expr color;

  /// `fill-extrusion-vertical-gradient`: walls darker towards their feet.
  final bool verticalGradient;

  /// `fill-extrusion-rounded-corner-distance`, in metres.
  final Expr? roundedCorners;

  /// `fill-extrusion-pattern`: the sprite image the walls and roofs are
  /// covered in.
  final Expr? pattern;

  /// `fill-extrusion-opacity` where it is each building's own; null where
  /// the layer has one.
  final Expr? opacity;

  /// Whether [height], [base], [color] or [opacity] read `feature-state`, so the
  /// buildings are built again when the app changes a feature's state.
  final bool readsState;
}

/// A style's root `light`, which shades buildings as MapLibre's
/// `fill_extrusion.vertex.glsl` does.
class ExtrusionLight {
  const ExtrusionLight({
    this.intensity = 0.5,
    this.color = const Rgba(1, 1, 1, 1),
    this.position = const [1.15, 210, 30],
    this.viewport = true,
    this.ambient,
    this.walls,
    this.edge,
  });

  /// Reads [json], the style's `light`, with MapLibre's defaults.
  factory ExtrusionLight.of(Object? json) {
    final light = json is Map ? json : const {};
    final context = EvalContext();
    final position = compileExpr(light['position'] ?? [1.15, 210, 30])(context);
    final ambientColor = light['ambient-color'];
    final ambientIntensity = light['ambient-intensity'];
    Rgba? ambient;
    if (ambientColor != null || ambientIntensity != null) {
      final color =
          Rgba.of(
            compileExpr(ambientColor ?? light['color'] ?? '#ffffff')(context),
          ) ??
          const Rgba(1, 1, 1, 1);
      final by = ambientIntensity == null
          ? 1 - finiteOr(compileExpr(light['intensity'] ?? 0.5)(context), 0.5)
          : finiteOr(compileExpr(ambientIntensity)(context), 0.5);
      ambient = Rgba(color.r * by, color.g * by, color.b * by, 1);
    }
    return ExtrusionLight(
      ambient: ambient,
      intensity:
          (asNumber(compileExpr(light['intensity'] ?? 0.5)(context)) ?? 0.5)
              .toDouble(),
      color:
          Rgba.of(compileExpr(light['color'] ?? '#ffffff')(context)) ??
          const Rgba(1, 1, 1, 1),
      position: position is List && position.length == 3
          ? [for (final v in position) (asNumber(v) ?? 0).toDouble()]
          : const [1.15, 210, 30],
      viewport: light['anchor'] != 'map',
      walls: switch (light['vmap:walls']) {
        [final a?, final b?, final c?] => [
          for (final wall in [a, b, c])
            Rgba.of(compileExpr(wall)(context)) ?? const Rgba(1, 1, 1, 1),
        ],
        _ => null,
      },
      edge: switch (light['vmap:roof-line']) {
        null => null,
        final edge => Rgba.of(compileExpr(edge)(context)),
      },
    );
  }

  final double intensity;
  final Rgba color;

  /// The light on every face whichever way it faces, `ambient-color` times
  /// `ambient-intensity`. Null where the style names neither: it is then what
  /// [intensity] leaves of [color].
  final Rgba? ambient;

  /// Distance, azimuth and polar angle in degrees, as MapLibre takes them.
  final List<double> position;

  /// The light turns with the map's bearing, staying put on the screen.
  final bool viewport;

  /// `vmap:walls`, vmap's own: three colours for the walls that face east,
  /// north or south, and west. Given, buildings are not lit: roofs keep
  /// their layer's colour and walls take these.
  final List<Rgba>? walls;

  /// `vmap:roof-line`, vmap's own: a thin line along the edge of every roof.
  /// The canvas renderer draws none.
  final Rgba? edge;

  /// Whether the style asks for a look of vmap's own for its buildings. They
  /// then have none of the light, shadows and windows of a `MapLook`.
  bool get flat => walls != null || edge != null;

  /// What of this look a tile is built with: tiles of another are built anew.
  String get shape => flat ? ' ${edge != null}' : '';

  /// Which of [walls] a wall whose normal is [nx], in tile units, takes.
  static int side(double nx) => nx > 0.6216
      ? 0
      : nx > -0.5048
      ? 1
      : 2;

  /// How much a wall's vertical gradient keeps of its light at [t], 1 at
  /// the top and 0 at the foot, of a building from [base] to [height]
  /// metres: all of it when the gradient is not [on].
  double gradient({
    required double t,
    required double base,
    required double height,
    bool on = true,
  }) => on
      ? math.min(
          math.max(
            (t + math.max(0.0, base)) * math.sqrt(math.max(0.0, height) / 150),
            0.7 + (0.98 - 0.7) * (1 - intensity),
          ),
          1.0,
        )
      : 1;

  /// The direction light falls from, as MapLibre's `sphericalToCartesian`
  /// gives it, turned by [bearing] degrees for a [viewport] light, in tile
  /// units: across the ground, then up. MapLibre's light points the other
  /// way across the ground from the walls' outward normals here.
  (double, double, double) direction(double bearing) {
    final azimuth = (position[1] + 90) * math.pi / 180;
    final polar = position[2] * math.pi / 180;
    var lx = position[0] * math.cos(azimuth) * math.sin(polar);
    var ly = position[0] * math.sin(azimuth) * math.sin(polar);
    final lz = position[0] * math.cos(polar);
    if (viewport && bearing != 0) {
      final a = bearing * math.pi / 180;
      final c = math.cos(a), s = math.sin(a);
      (lx, ly) = (c * lx - s * ly, s * lx + c * ly);
    }
    return (-lx, -ly, lz);
  }

  /// [r], [g], [b] lit on a face whose normal is [nx], [ny], [nz], in tile
  /// units with y down, as packed RGB. On a wall [t] is 1 at the top and 0
  /// at the foot, [base] and [height] the building's in metres, and
  /// [gradient] darkens it towards the foot. [bearing] in degrees turns a
  /// [viewport] light.
  int shade(
    double r,
    double g,
    double b,
    double nx,
    double ny,
    double nz, {
    double t = 1,
    double base = 0,
    double height = 0,
    bool gradient = true,
    double bearing = 0,
  }) {
    final length = math.sqrt(nx * nx + ny * ny + nz * nz);
    if (walls case final walls?) {
      final flat = nz != 0 || length == 0
          ? Rgba(r, g, b, 1)
          : walls[side(nx / length)];
      return (flat.r * 255).round() << 16 |
          (flat.g * 255).round() << 8 |
          (flat.b * 255).round();
    }
    final (lx, ly, lz) = direction(bearing);
    final value = r * 0.2126 + g * 0.7152 + b * 0.0722;
    var directional = length == 0
        ? 0.0
        : ((nx * lx + ny * ly + nz * lz) / length).clamp(0.0, 1.0);
    directional =
        (1 - intensity) +
        (math.max(1 - value + intensity, 1.0) - (1 - intensity)) * directional;
    if (nz == 0) {
      directional *= this.gradient(
        t: t,
        base: base,
        height: height,
        on: gradient,
      );
    }
    int channel(double c, double light) {
      final lowest = 0.3 * (1 - light);
      return (((c + 0.03) * directional * light).clamp(lowest, 1.0) * 255)
          .round();
    }

    return channel(r, color.r) << 16 |
        channel(g, color.g) << 8 |
        channel(b, color.b);
  }
}

/// A `fill-extrusion` layer drawn standing up on a tilted map, from its
/// [bucket] of buildings. [fill] is the flat fill drawn in its place when
/// the map is not.
class ExtrusionLayer {
  const ExtrusionLayer({
    required this.id,
    required this.bucket,
    required this.fill,
    required this.minZoom,
    required this.maxZoom,
    required this.opacity,
    this.nearestOnly = false,
    this.byFeature = false,
    this.wallShade,
    this.wallShadeReach,
    this.translate,
    this.translateOnScreen = false,
  });

  final String id;
  final int bucket;
  final int fill;
  final double minZoom;
  final double maxZoom;
  final Expr opacity;

  /// Whether the buildings show what is behind them, through a pattern's
  /// clear parts or an opacity of their own, so each pixel takes the nearest
  /// wall alone.
  final bool nearestOnly;

  /// Whether each building has its own opacity.
  final bool byFeature;

  /// `fill-extrusion-ambient-occlusion-wall-intensity` and `-radius`: how dark
  /// walls get where they meet the ground, and how many metres up. Null where
  /// they do not.
  final Expr? wallShade, wallShadeReach;

  /// `fill-extrusion-translate`, in pixels, turned with the map unless
  /// [translateOnScreen].
  final Expr? translate;
  final bool translateOnScreen;

  /// Whether the buildings are drawn at map zoom [zoom]: at once, as
  /// MapLibre's `isHidden` decides.
  bool showsAt(double zoom) => zoom >= minZoom && zoom < maxZoom;

  /// How far [translate] moves the buildings at [context], in world pixels
  /// across the ground, on a map turned [bearing] degrees.
  (double, double) moved(EvalContext context, double bearing) {
    final by = translate?.call(context);
    if (by is! List || by.length != 2) return (0, 0);
    final x = (asNumber(by[0]) ?? 0).toDouble();
    final y = (asNumber(by[1]) ?? 0).toDouble();
    if (!translateOnScreen || bearing == 0) return (x, y);
    final turn = bearing * math.pi / 180;
    final c = math.cos(turn), s = math.sin(turn);
    return (x * c - y * s, x * s + y * c);
  }
}
