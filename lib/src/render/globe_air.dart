import 'dart:math' as math;
import 'dart:typed_data';

import '../camera/globe.dart';
import '../camera/view.dart';
import '../style/color.dart';
import '../style/look.dart';
import '../style/style_model.dart';

/// The globe's sky and the air around it, as MapLibre's `drawSky` and
/// `drawAtmosphere` draw them: what the GPU's shaders read of each.
class GlobeAir {
  GlobeAir._(
    this.sky,
    this.air, {
    required this.isOver,
    required this.skyUntil,
    this.isPast = false,
    this.airUntil = 1,
  });

  /// The air of [view]'s globe, [blend] of it, lit by [light], and its sky:
  /// [top] above, turning to [low] over [band] logical pixels above the flat
  /// map's horizon or the globe's rim, faded where the air is drawn. With
  /// a [look] of the style's own the air can be an even blue rim, and over flat
  /// ground a map that is partly flat has the sky laid over the ground, which
  /// it cuts at its edge, and the flat map's [haze] before it.
  factory GlobeAir(
    MapView view, {
    required Rgba top,
    required Rgba low,
    required double band,
    required double blend,
    required ExtrusionLight light,
    MapLook? look,
    Rgba? haze,
  }) {
    final globe = view.globe!;
    final (cx, cy, cz) = globe.viewCentre;
    final rays = globe.viewRays;
    final share = blend * altitudeBlend(globe);
    final roll = view.roll * math.pi / 180;
    final (x: middleX, y: middleY) = view.screenCenter;
    List<double> of(Rgba c) => [c.r * c.a, c.g * c.a, c.b * c.a, c.a];
    final [ax, ay, az, bx, by, bz, ox, oy, oz] = rays;
    final turn = [math.cos(roll), math.sin(roll), middleX, middleY];
    final bent = globe.hasOwnEdge;
    final edge = bent ? globe.horizon.fours : Float64List(32);
    final span = bent ? globe.horizon.span : 0.0;
    final over = bent && !view.isRaised;
    // The cosine of how far from straight down all is ground.
    final deep = bent ? math.cos(edge.reduce(math.min) - 0.03) : 2.0;
    final d = view.cameraToCenterDistance;
    final ball = globe.radius / globe.transition;
    final pitch = view.pitch * math.pi / 180;
    final sky = Float32List.fromList([
      ...[ax, ay, az, deep, bx, by, bz, math.tan(pitch) / d],
      ...[ox, oy, oz, view.cameraToCenterDistance],
      ...[cx, cy, cz, globe.radius],
      ...of(top),
      ...of(low),
      ...[view.horizonY, band, globe.transition, share],
      ...[
        view.width,
        view.height,
        view.isRaised ? 1 : 0,
        over
            ? 1
            : bent
            ? 0.5
            : 0,
      ],
      ...turn,
      ...[haze?.r ?? 0, haze?.g ?? 0, haze?.b ?? 0],
      (look?.hazeAt(view.pitch) ?? 0) * (1 - globe.transition),
      ...[span, look?.hazeFrom ?? 0, look?.hazeTo ?? 1, look == null ? 0 : 1],
      ...[0, -ball * math.sin(pitch), -ball * math.cos(pitch) - d],
      d * (d + 2 * ball * math.cos(pitch)),
      ...edge,
    ]);
    final skyUntil = bent
        ? math.max(
            _rowsPast(globe, edge.reduce(math.min) - 0.03),
            over && look!.hazeAt(view.pitch) > 0
                ? _rowsBeyond(view, ball, look.hazeFrom)
                : 0.0,
          )
        : 1.0;
    final far = math.sqrt(cx * cx + cy * cy + cz * cz);
    final amount = share * globe.transition;
    if (amount <= 0) {
      return GlobeAir._(
        sky,
        null,
        isOver: over,
        skyUntil: skyUntil,
        isPast: bent && !over,
      );
    }
    final (sx, sy, sz) = globe.sunAt(light.position, viewport: light.viewport);
    // Close by, the blue over all of the ground goes, so that only the rows
    // with some of the rim's glow are left to draw.
    final near = ((far - 1.2 * globe.radius) / (0.5 * globe.radius))
        .clamp(0.0, 1.0)
        .toDouble();
    final blue = 0.04 * near * near * (3 - 2 * near);
    final least = bent ? edge.reduce(math.min) / globe.horizon.rim : 1.0;
    final inner = math.asin(math.min(0.78 * globe.radius / far, 1));
    return GlobeAir._(
      sky,
      Float32List.fromList([
        ...[ax, ay, az, 0, bx, by, bz, 0, ox, oy, oz, 0],
        ...[sx, sy, sz, 0],
        ...[cx, cy, cz, globe.radius],
        ...[amount.clamp(0, 1).toDouble(), look?.thinRim ?? false ? 1 : 0],
        ...[view.width, view.height],
        ...turn,
        ...[span, blue, 0, 0],
        ...edge,
      ]),
      isOver: over,
      skyUntil: skyUntil,
      isPast: bent && !over,
      airUntil: (look?.thinRim ?? false) && blue < 0.001
          ? _rowsPast(globe, inner * least)
          : 1,
    );
  }

  /// The uniforms of the shader that fills the screen with sky, under the
  /// globe or, with [isOver], over its ground and under the names.
  final Float32List sky;
  final bool isOver;

  /// The share of the screen's height, from its top, that the sky and the air
  /// show in at all.
  final double skyUntil, airUntil;

  /// Whether the sky is laid over raised ground: past its edge, and where there
  /// is none.
  final bool isPast;

  /// The uniforms of the shader that lays the air over the map, or null
  /// where none of it shows.
  final Float32List? air;

  /// The share of the screen from its top with any line of sight more than
  /// [angle] from straight down. What is less far is a convex part of the
  /// screen, so a row is in it when its ends are, and so are those below when
  /// the bottom one is.
  static double _rowsPast(Globe globe, double angle) {
    if (globe.view.roll != 0) return 1;
    final [ax, ay, az, bx, by, bz, ox, oy, oz] = globe.viewRays;
    final (cx, cy, cz) = globe.viewCentre;
    final least = math.cos(angle) * math.sqrt(cx * cx + cy * cy + cz * cz);
    bool within(double row) {
      final up = 1 - row * 2;
      for (final side in const [-1, 1]) {
        final x = ax * side + bx * up + ox;
        final y = ay * side + by * up + oy;
        final z = az * side + bz * up + oz;
        final far = math.sqrt(x * x + y * y + z * z);
        if (x * cx + y * cy + z * cz <= least * far) return false;
      }
      return true;
    }

    return _firstRow(within);
  }

  /// The share of the screen from its top with ground that bends as a [ball]
  /// does more than [depth] camera distances off: farthest down in the middle.
  static double _rowsBeyond(MapView view, double ball, double depth) {
    if (view.roll != 0) return 1;
    final [_, _, _, _, by, bz, _, oy, oz] = view.globe!.viewRays;
    final pitch = view.pitch * math.pi / 180, d = view.cameraToCenterDistance;
    final down = -ball * math.sin(pitch), ahead = -ball * math.cos(pitch) - d;
    final touch = d * (d + 2 * ball * math.cos(pitch));
    return _firstRow((row) {
      final y = by * (1 - row * 2) + oy, z = bz * (1 - row * 2) + oz;
      final size = math.sqrt(y * y + z * z);
      final toward = (y * down + z * ahead) / size;
      final hit = toward * toward - touch;
      if (toward <= 0 || hit < 0) return false;
      return touch / (toward + math.sqrt(hit)) * -z / size < depth * d;
    });
  }

  static double _firstRow(bool Function(double row) within) {
    if (!within(1)) return 1;
    var out = 0.0, inside = 1.0;
    for (var i = 0; i < 12; i++) {
      final middle = (out + inside) / 2;
      within(middle) ? inside = middle : out = middle;
    }
    return inside;
  }

  /// MapLibre's `getAtmosphereAltitudeBlend`: none inside the air, all of
  /// it from ten times its height.
  static double altitudeBlend(Globe globe) {
    final (cx, cy, cz) = globe.viewCentre;
    final altitude = math.sqrt(cx * cx + cy * cy + cz * cz) - globe.radius;
    final height = globe.radius * 100000 / 6371000;
    final x = ((altitude - height) / (9 * height)).clamp(0, 1).toDouble();
    return x * x * (3 - 2 * x);
  }
}
