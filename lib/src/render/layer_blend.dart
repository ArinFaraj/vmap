import 'dart:ui' as ui;

import '../style/style_model.dart' show LayerBlend;

/// What the canvas mixes a layer with [blend] by, at [opacity].
ui.Paint blendPaint(LayerBlend blend, [double opacity = 1]) => ui.Paint()
  ..filterQuality = ui.FilterQuality.low
  ..color = ui.Color.fromRGBO(0, 0, 0, opacity)
  ..blendMode = switch (blend) {
    LayerBlend.multiply => ui.BlendMode.multiply,
    LayerBlend.color => ui.BlendMode.color,
    LayerBlend.luminosity => ui.BlendMode.luminosity,
    LayerBlend.plusLighter => ui.BlendMode.plus,
    LayerBlend.screen => ui.BlendMode.screen,
    LayerBlend.overlay => ui.BlendMode.overlay,
    LayerBlend.difference => ui.BlendMode.difference,
    LayerBlend.exclusion => ui.BlendMode.exclusion,
    LayerBlend.softLight => ui.BlendMode.softLight,
    LayerBlend.hardLight => ui.BlendMode.hardLight,
    LayerBlend.darken => ui.BlendMode.darken,
    LayerBlend.lighten => ui.BlendMode.lighten,
    LayerBlend.colorDodge => ui.BlendMode.colorDodge,
    LayerBlend.colorBurn => ui.BlendMode.colorBurn,
    LayerBlend.hue => ui.BlendMode.hue,
    LayerBlend.saturation => ui.BlendMode.saturation,
  };
