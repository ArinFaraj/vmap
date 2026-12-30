import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import '../camera/camera.dart';
import '../platform.dart';
import '../style/expr.dart';
import '../style/sprites.dart';
import '../style/style_model.dart';
import '../render/pattern_growth.dart';

/// Draws what lies behind the map's layers, whichever renderer draws them:
/// the style's background and the sky above a tilted map's horizon.
class Backdrop {
  Backdrop(this._context);

  final EvalContext _context;
  final ui.Paint _paint = ui.Paint()..isAntiAlias = true;
  final Float64List _matrix = Float64List(16)
    ..[5] = 1
    ..[10] = 1
    ..[15] = 1;
  final List<ui.ImageShader> _patterns = [];

  /// Drops the pattern shaders made for the last frame: they are held to
  /// its camera.
  void startFrame() {
    for (final s in _patterns) {
      s.dispose();
    }
    _patterns.clear();
  }

  /// Fills the map with [layer]: the screen, or under the transform of a
  /// tilted [camera] the ground it shows, a pattern from [sprites].
  void drawBackground(
    ui.Canvas canvas,
    BackgroundLayer layer,
    MapFrame camera,
    SpriteSheet? sprites,
  ) {
    if (_context.zoom < layer.minZoom || _context.zoom >= layer.maxZoom) return;
    final pattern = layer.pattern?.call(_context);
    final ui.Paint paint;
    if (pattern is String) {
      final shader = _pattern(pattern, sprites, camera.origin, _context.zoom);
      if (shader == null) return;
      final opacity = asNumber(layer.opacity(_context)) ?? 1;
      paint = _paint
        ..color = ui.Color.fromRGBO(255, 255, 255, opacity.clamp(0, 1))
        ..shader = shader;
    } else {
      final color = layer.colorAt(_context);
      if (color == null || color.a <= 0) return;
      paint = _paint..color = ui.Color(color.toArgb());
    }
    final path = ui.Path()
      ..addPolygon([
        for (final p in camera.view.ground())
          ui.Offset(p.x - camera.origin.dx, p.y - camera.origin.dy),
      ], true);
    canvas.drawPath(path, paint);
    _paint.shader = null;
  }

  /// What [layer] looks like without a pattern, the same whenever this is:
  /// null when it has one, and so moves with the map.
  Object? plainLook(BackgroundLayer layer) {
    if (_context.zoom < layer.minZoom || _context.zoom >= layer.maxZoom) {
      return 0;
    }
    if (layer.pattern?.call(_context) is String) return null;
    return layer.colorAt(_context)?.toArgb() ?? 0;
  }

  /// The sprite image [name] repeated over the whole view at style zoom
  /// [zoom], held to the world pixel at [origin] so it moves with the map.
  /// Null while the sprite sheet has not loaded or has no such image.
  ui.ImageShader? _pattern(
    String name,
    SpriteSheet? sprites,
    ui.Offset origin,
    double zoom,
  ) {
    final image = sprites?.pattern(name);
    if (image == null) return null;
    final stretch = patternGrowth(zoom) / sprites!.entries[name]!.pixelRatio;
    _matrix
      ..[0] = stretch
      ..[5] = stretch
      ..[12] = -(origin.dx % (image.width * stretch))
      ..[13] = -(origin.dy % (image.height * stretch));
    final shader = ui.ImageShader(
      forShader(image),
      ui.TileMode.repeated,
      ui.TileMode.repeated,
      _matrix,
      filterQuality: ui.FilterQuality.low,
    );
    _patterns.add(shader);
    return shader;
  }

  /// The colours of [sky] and how far above the horizon the lower one
  /// reaches, on a screen of [size].
  ({Rgba top, Rgba low, double band}) skyOf(SkyPaint sky, ui.Size size) {
    final top = Rgba.of(sky.skyColor(_context)) ?? Rgba.transparent;
    return (
      top: top,
      low: Rgba.of(sky.horizonColor(_context)) ?? top,
      band:
          (asNumber(sky.skyHorizonBlend(_context)) ?? 0).clamp(0.0, 1.0) *
          size.height /
          2,
    );
  }

  /// Fills [area], the screen above the horizon at [horizonY], by default
  /// its bottom, with [sky], as MapLibre's sky shader does: its sky colour,
  /// turning towards its horizon colour over the blend's share of half the
  /// screen's height above the horizon.
  void drawSky(
    ui.Canvas canvas,
    SkyPaint sky,
    ui.Size size,
    ui.Rect area, {
    double? horizonY,
  }) {
    if (area.isEmpty) return;
    final (:colors, :stops) = skyFill(sky, size, area, horizonY: horizonY);
    if (stops == null) {
      canvas.drawRect(area, _paint..color = colors.single);
      return;
    }
    // Where a gradient ends at the edges of its rectangle Flutter draws it with
    // the vertices' colours. Else each pixel looks for its colour in a loop,
    // which on OpenGL ES brings down Android emulators without a GPU.
    _paint.shader = ui.Gradient.linear(
      area.topLeft,
      area.bottomLeft,
      colors,
      stops,
    );
    canvas.drawRect(area, _paint);
    _paint.shader = null;
  }

  /// The colours [drawSky] fills [area] with, down its height.
  ({List<ui.Color> colors, List<double>? stops}) skyFill(
    SkyPaint sky,
    ui.Size size,
    ui.Rect area, {
    double? horizonY,
  }) {
    horizonY ??= area.bottom;
    final (:top, :low, :band) = skyOf(sky, size);
    if (band <= 0) return (colors: [ui.Color(top.toArgb())], stops: null);
    final start = horizonY - band;
    final from = start.clamp(area.top, area.bottom);
    final to = horizonY.clamp(area.top, area.bottom);
    const steps = 8;
    final heights = [
      area.top,
      for (var i = 0; i <= steps; i++) from + (to - from) * i / steps,
      area.bottom,
    ];
    return (
      colors: [
        for (final y in heights)
          ui.Color(
            _mix(
              top,
              low,
              math.pow(((y - start) / band).clamp(0.0, 1.0), 2).toDouble(),
            ).toArgb(),
          ),
      ],
      stops: [for (final y in heights) (y - area.top) / area.height],
    );
  }

  static Rgba _mix(Rgba a, Rgba b, double t) => Rgba(
    a.r + (b.r - a.r) * t,
    a.g + (b.g - a.g) * t,
    a.b + (b.b - a.b) * t,
    a.a + (b.a - a.a) * t,
  );
}
