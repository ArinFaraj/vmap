import 'package:flutter/foundation.dart';

import 'labels/text_style.dart';
import 'options.dart';
import 'render/custom_layer.dart';
import 'style/data.dart';
import 'style/pins.dart';
import 'style/style.dart';
import 'text/glyphs/vmap_font.dart';
import 'tiles/query.dart';

/// What an engine draws and what it is made with, for a map widget that
/// keeps an engine in step with itself. [config] is read when the engine is
/// made; an engine follows the rest through [VmapEngine.update].
@immutable
class VmapEngineOptions {
  const VmapEngineOptions({
    this.style = VmapStyle.light,
    this.data = const [],
    this.featureStates = const [],
    this.customLayers = const [],
    this.pins,
    this.textStyle = const VmapTextStyle(),
    this.labels = const VmapLabelOptions(),
    this._config = const VmapConfig(),
    @Deprecated('Use data') this.overlay,
    @Deprecated('Use the edits of VmapStyle') this.styleEdits = const [],
    @Deprecated('Use config') this._network,
    @Deprecated('Use config') this._rendering,
    @Deprecated('Use config') this._fonts,
  });

  /// The style to draw: one of MapLibre's, by address or as JSON, or the
  /// built in one, which needs no key.
  final VmapStyle style;

  /// The app's own sources and layers, drawn with the style.
  final List<VmapData> data;

  /// State for single features, which the style reads with
  /// `['feature-state', name]`: the way to highlight what was tapped.
  final List<VmapFeatureState> featureStates;

  /// Layers the app draws itself with Flutter GPU, in the map's own pass.
  final List<VmapCustomLayer> customLayers;

  /// Draws places of interest as round pins instead of the style's icons.
  final VmapPins? pins;

  /// The fonts of labels, their scale, and the look of markers' names.
  final VmapTextStyle textStyle;

  /// Which labels are written and how they are placed.
  final VmapLabelOptions labels;

  final VmapConfig _config;
  final VmapNetworkOptions? _network;
  final VmapRenderOptions? _rendering;
  final List<VmapFont>? _fonts;

  /// What the engine is made with and keeps for as long as it lives.
  VmapConfig get config => configOf(
    _config,
    network: _network,
    rendering: _rendering,
    fonts: _fonts,
  );

  /// Sources and layers of the app's own, under [data].
  @Deprecated('Use data')
  final VmapOverlay? overlay;

  /// Changes to single layers, made before those of [style].
  @Deprecated('Use the edits of VmapStyle')
  final List<VmapStyleEdit> styleEdits;

  /// How the map fetches and keeps what it loads.
  @Deprecated('Use config')
  VmapNetworkOptions get network => config.network;

  /// What draws the map.
  @Deprecated('Use config')
  VmapRenderOptions get rendering => config.rendering;

  /// Fonts labels may be shaped with, beyond the app's own.
  @Deprecated('Use config')
  List<VmapFont> get fonts => config.fonts;
}
