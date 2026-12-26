import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show kIsWeb, visibleForTesting;

import '../platform.dart';
import '../render/map_renderer.dart' show RasterPiece;
import 'shade_light.dart';

/// The shader that lights slopes on the canvas, loaded once for every map.
abstract final class SlopeShader {
  static ui.FragmentProgram? _program;
  static Future<void>? _loading;

  /// Set to have tiles shaded without the shader, as where it cannot load.
  @visibleForTesting
  static bool off = false;

  /// Where the shader is among an app's assets; vmap's own tests have it
  /// elsewhere.
  @visibleForTesting
  static String asset = 'packages/vmap/shaders/hillshade.frag';

  /// Whether slopes can be drawn. Once [load] has completed it stays as it
  /// is.
  static bool get ready => _program != null && !off;

  /// Loads the shader the first time it is called, and completes once it is
  /// there or will not come.
  static Future<void> load() =>
      _loading ??= rasterizesOnOwnThread ? _loadHeldBack() : _load();

  static Future<void> _load() async {
    try {
      _program = await ui.FragmentProgram.fromAsset(asset);
    } catch (_) {
      // Tiles are shaded into pictures instead.
    }
  }

  static const _wait = Duration(milliseconds: 400);
  static const _again = Duration(seconds: 2);

  /// Compiled a moment after it is asked for, and given up on when it does
  /// not land, for the reasons `canvas/atmosphere.dart` gives: a compile that
  /// traps completes no future.
  static Future<void> _loadHeldBack() async {
    await Future<void>.delayed(_wait);
    final landed = Completer<ui.FragmentProgram?>();
    void land(ui.FragmentProgram? program) {
      if (!landed.isCompleted) landed.complete(program);
    }

    unawaited(
      ui.FragmentProgram.fromAsset(asset)
          .then(land, onError: (Object _) => land(null)),
    );
    unawaited(Future<void>.delayed(_again, () => land(null)));
    _program = await landed.future;
  }
}

/// Draws one layer's slopes with [SlopeShader].
class SlopePainter {
  final ui.Paint _paint = ui.Paint()..isAntiAlias = false;

  /// The shaders of the last frames. A picture recorded in a browser reads a
  /// shader's uniforms when it is drawn, not when it is recorded, so there
  /// every piece has a shader of its own until its frame is long gone; one
  /// does for all elsewhere.
  final List<List<_LitShader>> _frames = [
    for (var i = 0; i < (kIsWeb ? 3 : 1); i++) [],
  ];
  int _frame = 0;
  int _used = 0;

  /// Starts a frame.
  void begin() {
    _frame = (_frame + 1) % _frames.length;
    _used = 0;
  }

  /// Draws [piece], whose picture is slopes, lit by [shade].
  void draw(ui.Canvas canvas, RasterPiece piece, PieceShade shade) {
    final shaders = _frames[_frame];
    if (_used == shaders.length) {
      shaders.add(_LitShader(SlopeShader._program!.fragmentShader()));
    }
    final lit = shaders[_used];
    if (kIsWeb) _used++;
    final shader = lit.shader;
    final image = piece.image, source = piece.source, target = piece.target;
    final across = source.width / target.width / image.width;
    final down = source.height / target.height / image.height;
    final (top, more) = latitudesOver(
      shade,
      source.top,
      source.height,
      image.height,
    );
    shader
      ..setFloat(0, across)
      ..setFloat(1, down)
      ..setFloat(2, source.left / image.width - target.left * across)
      ..setFloat(3, source.top / image.height - target.top * down)
      ..setFloat(4, top)
      ..setFloat(5, more)
      ..setFloat(6, piece.opacity);
    if (!identical(shade.light, lit.light)) {
      final uniforms = (lit.light = shade.light).uniforms;
      for (var i = 0; i < uniforms.length; i++) {
        shader.setFloat(8 + i, uniforms[i]);
      }
    }
    shader.setImageSampler(
      0,
      image,
      filterQuality: piece.smooth
          ? ui.FilterQuality.low
          : ui.FilterQuality.none,
    );
    canvas.drawRect(target, _paint..shader = shader);
  }
}

/// A shader and the light its uniforms hold.
class _LitShader {
  _LitShader(this.shader);

  final ui.FragmentShader shader;
  ShadeLight? light;
}
