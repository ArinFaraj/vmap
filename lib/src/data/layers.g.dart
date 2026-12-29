// Written by tool/gen_layers.dart from version 27.7.0 of the MapLibre style
// spec. Do not edit.

part of 'layer.dart';

/// What a direction or a size is measured on.
enum VmapReference implements _Named {
  map('map'),
  viewport('viewport');

  const VmapReference(this._json);

  @override
  final String _json;
}

/// How a line ends.
enum VmapLineCap implements _Named {
  butt('butt'),
  round('round'),
  square('square');

  const VmapLineCap(this._json);

  @override
  final String _json;
}

/// How a line turns a corner.
enum VmapLineJoin implements _Named {
  bevel('bevel'),
  round('round'),
  miter('miter');

  const VmapLineJoin(this._json);

  @override
  final String _json;
}

/// Where on its feature a symbol goes.
enum VmapSymbolPlacement implements _Named {
  point('point'),
  line('line'),
  lineCenter('line-center');

  const VmapSymbolPlacement(this._json);

  @override
  final String _json;
}

/// Which of two overlapping symbols is on top.
enum VmapSymbolOrder implements _Named {
  auto('auto'),
  viewportY('viewport-y'),
  source('source');

  const VmapSymbolOrder(this._json);

  @override
  final String _json;
}

/// Whether a symbol may lie over another.
enum VmapOverlap implements _Named {
  never('never'),
  always('always'),
  cooperative('cooperative');

  const VmapOverlap(this._json);

  @override
  final String _json;
}

/// Whether a symbol lies on the map or faces the viewer.
enum VmapAlignment implements _Named {
  map('map'),
  viewport('viewport'),
  auto('auto');

  const VmapAlignment(this._json);

  @override
  final String _json;
}

/// How an icon grows around its text.
enum VmapTextFit implements _Named {
  none('none'),
  width('width'),
  height('height'),
  both('both');

  const VmapTextFit(this._json);

  @override
  final String _json;
}

/// The part of a symbol nearest its place.
enum VmapAnchor implements _Named {
  center('center'),
  left('left'),
  right('right'),
  top('top'),
  bottom('bottom'),
  topLeft('top-left'),
  topRight('top-right'),
  bottomLeft('bottom-left'),
  bottomRight('bottom-right');

  const VmapAnchor(this._json);

  @override
  final String _json;
}

/// What text turns with.
enum VmapTextAlignment implements _Named {
  map('map'),
  viewport('viewport'),
  viewportGlyph('viewport-glyph'),
  auto('auto');

  const VmapTextAlignment(this._json);

  @override
  final String _json;
}

/// How the lines of a text line up.
enum VmapJustify implements _Named {
  auto('auto'),
  left('left'),
  center('center'),
  right('right');

  const VmapJustify(this._json);

  @override
  final String _json;
}

/// The way a text runs.
enum VmapWritingMode implements _Named {
  horizontal('horizontal'),
  vertical('vertical');

  const VmapWritingMode(this._json);

  @override
  final String _json;
}

/// How a text is capitalised.
enum VmapTextTransform implements _Named {
  none('none'),
  uppercase('uppercase'),
  lowercase('lowercase');

  const VmapTextTransform(this._json);

  @override
  final String _json;
}

/// What the height of a symbol is measured from.
enum VmapHeightAnchor implements _Named {
  ground('ground'),
  absolute('absolute');

  const VmapHeightAnchor(this._json);

  @override
  final String _json;
}

/// Draws each point as a circle.
///
/// Its properties are those of the
/// [style spec](https://maplibre.org/maplibre-style-spec/layers/#circle).
final class VmapCircleLayer extends VmapDataLayer {
  const VmapCircleLayer({
    super.id,
    super.minZoom,
    super.maxZoom,
    super.filter,
    super.visible,
    this.sortKey,
    this.radius,
    this.color,
    this.blur,
    this.opacity,
    this.translate,
    this.translateAnchor,
    this.pitchScale,
    this.pitchAlignment,
    this.strokeWidth,
    this.strokeColor,
    this.strokeOpacity,
  });

  /// `circle-sort-key` of the style spec.
  final VmapValue<double>? sortKey;

  /// `circle-radius` of the style spec, in pixels; 5 when not given.
  final VmapValue<double>? radius;

  /// `circle-color` of the style spec; #000000 when not given.
  final VmapValue<Color>? color;

  /// `circle-blur` of the style spec; 0 when not given.
  final VmapValue<double>? blur;

  /// `circle-opacity` of the style spec; 1 when not given.
  final VmapValue<double>? opacity;

  /// `circle-translate` of the style spec, in pixels; 0 when not given.
  final VmapValue<Offset>? translate;

  /// `circle-translate-anchor` of the style spec; map when not given.
  final VmapValue<VmapReference>? translateAnchor;

  /// `circle-pitch-scale` of the style spec; map when not given.
  final VmapValue<VmapReference>? pitchScale;

  /// `circle-pitch-alignment` of the style spec; viewport when not given.
  final VmapValue<VmapReference>? pitchAlignment;

  /// `circle-stroke-width` of the style spec, in pixels; 0 when not given.
  final VmapValue<double>? strokeWidth;

  /// `circle-stroke-color` of the style spec; #000000 when not given.
  final VmapValue<Color>? strokeColor;

  /// `circle-stroke-opacity` of the style spec; 1 when not given.
  final VmapValue<double>? strokeOpacity;

  @override
  String get _type => 'circle';

  @override
  void _write(_Properties to) => to
    ..set(_layout, 'circle-sort-key', sortKey, _zoom | _feature)
    ..set(_paint, 'circle-radius', radius, _zoom | _feature | _state)
    ..set(_paint, 'circle-color', color, _zoom | _feature | _state)
    ..set(_paint, 'circle-blur', blur, _zoom | _feature | _state)
    ..set(_paint, 'circle-opacity', opacity, _zoom | _feature | _state)
    ..set(_paint, 'circle-translate', translate, _zoom)
    ..set(_paint, 'circle-translate-anchor', translateAnchor, _zoom)
    ..set(_paint, 'circle-pitch-scale', pitchScale, _zoom)
    ..set(_paint, 'circle-pitch-alignment', pitchAlignment, _zoom)
    ..set(_paint, 'circle-stroke-width', strokeWidth, _zoom | _feature | _state)
    ..set(_paint, 'circle-stroke-color', strokeColor, _zoom | _feature | _state)
    ..set(
      _paint,
      'circle-stroke-opacity',
      strokeOpacity,
      _zoom | _feature | _state,
    );
}

/// Draws lines, and the outlines of areas.
///
/// Its properties are those of the
/// [style spec](https://maplibre.org/maplibre-style-spec/layers/#line).
final class VmapLineLayer extends VmapDataLayer {
  const VmapLineLayer({
    super.id,
    super.minZoom,
    super.maxZoom,
    super.filter,
    super.visible,
    this.cap,
    this.join,
    this.miterLimit,
    this.roundLimit,
    this.sortKey,
    this.opacity,
    this.layerOpacity,
    this.color,
    this.translate,
    this.translateAnchor,
    this.width,
    this.gapWidth,
    this.offset,
    this.blur,
    this.dasharray,
    this.pattern,
    this.gradient,
  });

  /// `line-cap` of the style spec; butt when not given.
  final VmapValue<VmapLineCap>? cap;

  /// `line-join` of the style spec; miter when not given.
  final VmapValue<VmapLineJoin>? join;

  /// `line-miter-limit` of the style spec; 2 when not given.
  final VmapValue<double>? miterLimit;

  /// `line-round-limit` of the style spec; 1.05 when not given.
  final VmapValue<double>? roundLimit;

  /// `line-sort-key` of the style spec.
  final VmapValue<double>? sortKey;

  /// `line-opacity` of the style spec; 1 when not given.
  final VmapValue<double>? opacity;

  /// `line-layer-opacity` of the style spec; 1 when not given.
  final VmapValue<double>? layerOpacity;

  /// `line-color` of the style spec; #000000 when not given.
  final VmapValue<Color>? color;

  /// `line-translate` of the style spec, in pixels; 0 when not given.
  final VmapValue<Offset>? translate;

  /// `line-translate-anchor` of the style spec; map when not given.
  final VmapValue<VmapReference>? translateAnchor;

  /// `line-width` of the style spec, in pixels; 1 when not given.
  final VmapValue<double>? width;

  /// `line-gap-width` of the style spec, in pixels; 0 when not given.
  final VmapValue<double>? gapWidth;

  /// `line-offset` of the style spec, in pixels; 0 when not given.
  final VmapValue<double>? offset;

  /// `line-blur` of the style spec, in pixels; 0 when not given.
  final VmapValue<double>? blur;

  /// `line-dasharray` of the style spec, in line widths.
  final VmapValue<List<double>>? dasharray;

  /// `line-pattern` of the style spec.
  final VmapValue<String>? pattern;

  /// `line-gradient` of the style spec.
  final List<(double, Color)>? gradient;

  @override
  String get _type => 'line';

  @override
  void _write(_Properties to) => to
    ..set(_layout, 'line-cap', cap, _zoom | _feature)
    ..set(_layout, 'line-join', join, _zoom | _feature)
    ..set(_layout, 'line-miter-limit', miterLimit, _zoom | _feature)
    ..set(_layout, 'line-round-limit', roundLimit, _zoom | _feature)
    ..set(_layout, 'line-sort-key', sortKey, _zoom | _feature)
    ..set(_paint, 'line-opacity', opacity, _zoom | _feature | _state)
    ..set(_paint, 'line-layer-opacity', layerOpacity, _zoom)
    ..set(_paint, 'line-color', color, _zoom | _feature | _state)
    ..set(_paint, 'line-translate', translate, _zoom)
    ..set(_paint, 'line-translate-anchor', translateAnchor, _zoom)
    ..set(_paint, 'line-width', width, _zoom | _feature | _state)
    ..set(_paint, 'line-gap-width', gapWidth, _zoom | _feature | _state)
    ..set(_paint, 'line-offset', offset, _zoom | _feature | _state)
    ..set(_paint, 'line-blur', blur, _zoom | _feature | _state)
    ..set(_paint, 'line-dasharray', dasharray, _zoom | _feature)
    ..set(_paint, 'line-pattern', pattern, _zoom | _feature)
    ..ramp('line-gradient', 'line-progress', gradient);
}

/// Fills areas.
///
/// Its properties are those of the
/// [style spec](https://maplibre.org/maplibre-style-spec/layers/#fill).
final class VmapFillLayer extends VmapDataLayer {
  const VmapFillLayer({
    super.id,
    super.minZoom,
    super.maxZoom,
    super.filter,
    super.visible,
    this.sortKey,
    this.antialias,
    this.opacity,
    this.layerOpacity,
    this.color,
    this.outlineColor,
    this.translate,
    this.translateAnchor,
    this.pattern,
  });

  /// `fill-sort-key` of the style spec.
  final VmapValue<double>? sortKey;

  /// `fill-antialias` of the style spec; true when not given.
  final VmapValue<bool>? antialias;

  /// `fill-opacity` of the style spec; 1 when not given.
  final VmapValue<double>? opacity;

  /// `fill-layer-opacity` of the style spec; 1 when not given.
  final VmapValue<double>? layerOpacity;

  /// `fill-color` of the style spec; #000000 when not given.
  final VmapValue<Color>? color;

  /// `fill-outline-color` of the style spec.
  final VmapValue<Color>? outlineColor;

  /// `fill-translate` of the style spec, in pixels; 0 when not given.
  final VmapValue<Offset>? translate;

  /// `fill-translate-anchor` of the style spec; map when not given.
  final VmapValue<VmapReference>? translateAnchor;

  /// `fill-pattern` of the style spec.
  final VmapValue<String>? pattern;

  @override
  String get _type => 'fill';

  @override
  void _write(_Properties to) => to
    ..set(_layout, 'fill-sort-key', sortKey, _zoom | _feature)
    ..set(_paint, 'fill-antialias', antialias, _zoom)
    ..set(_paint, 'fill-opacity', opacity, _zoom | _feature | _state)
    ..set(_paint, 'fill-layer-opacity', layerOpacity, _zoom)
    ..set(_paint, 'fill-color', color, _zoom | _feature | _state)
    ..set(_paint, 'fill-outline-color', outlineColor, _zoom | _feature | _state)
    ..set(_paint, 'fill-translate', translate, _zoom)
    ..set(_paint, 'fill-translate-anchor', translateAnchor, _zoom)
    ..set(_paint, 'fill-pattern', pattern, _zoom | _feature);
}

/// Raises areas into blocks, as buildings stand.
///
/// Its properties are those of the
/// [style spec](https://maplibre.org/maplibre-style-spec/layers/#fill-extrusion).
final class VmapExtrusionLayer extends VmapDataLayer {
  const VmapExtrusionLayer({
    super.id,
    super.minZoom,
    super.maxZoom,
    super.filter,
    super.visible,
    this.roundedCornerDistance,
    this.opacity,
    this.color,
    this.translate,
    this.translateAnchor,
    this.pattern,
    this.height,
    this.base,
    this.verticalGradient,
  });

  /// `fill-extrusion-rounded-corner-distance` of the style spec, in meters; 0
  /// when not given.
  final VmapValue<double>? roundedCornerDistance;

  /// `fill-extrusion-opacity` of the style spec; 1 when not given.
  final VmapValue<double>? opacity;

  /// `fill-extrusion-color` of the style spec; #000000 when not given.
  final VmapValue<Color>? color;

  /// `fill-extrusion-translate` of the style spec, in pixels; 0 when not given.
  final VmapValue<Offset>? translate;

  /// `fill-extrusion-translate-anchor` of the style spec; map when not given.
  final VmapValue<VmapReference>? translateAnchor;

  /// `fill-extrusion-pattern` of the style spec.
  final VmapValue<String>? pattern;

  /// `fill-extrusion-height` of the style spec, in meters; 0 when not given.
  final VmapValue<double>? height;

  /// `fill-extrusion-base` of the style spec, in meters; 0 when not given.
  final VmapValue<double>? base;

  /// `fill-extrusion-vertical-gradient` of the style spec; true when not given.
  final VmapValue<bool>? verticalGradient;

  @override
  String get _type => 'fill-extrusion';

  @override
  void _write(_Properties to) => to
    ..set(
      _layout,
      'fill-extrusion-rounded-corner-distance',
      roundedCornerDistance,
      0,
    )
    ..set(_paint, 'fill-extrusion-opacity', opacity, _zoom | _feature | _state)
    ..set(_paint, 'fill-extrusion-color', color, _zoom | _feature | _state)
    ..set(_paint, 'fill-extrusion-translate', translate, _zoom)
    ..set(_paint, 'fill-extrusion-translate-anchor', translateAnchor, _zoom)
    ..set(_paint, 'fill-extrusion-pattern', pattern, _zoom | _feature)
    ..set(_paint, 'fill-extrusion-height', height, _zoom | _feature | _state)
    ..set(_paint, 'fill-extrusion-base', base, _zoom | _feature | _state)
    ..set(_paint, 'fill-extrusion-vertical-gradient', verticalGradient, _zoom);
}

/// Writes a text and draws an icon at each point or along each line.
///
/// Its properties are those of the
/// [style spec](https://maplibre.org/maplibre-style-spec/layers/#symbol).
final class VmapSymbolLayer extends VmapDataLayer {
  const VmapSymbolLayer({
    super.id,
    super.minZoom,
    super.maxZoom,
    super.filter,
    super.visible,
    this.placement,
    this.spacing,
    this.sortKey,
    this.zOrder,
    this.iconAllowOverlap,
    this.iconOverlap,
    this.iconIgnorePlacement,
    this.iconOptional,
    this.iconRotationAlignment,
    this.iconSize,
    this.iconTextFit,
    this.iconTextFitPadding,
    this.iconImage,
    this.iconRotate,
    this.iconPadding,
    this.iconOffset,
    this.iconAnchor,
    this.iconPitchAlignment,
    this.textPitchAlignment,
    this.textRotationAlignment,
    this.textField,
    this.textFont,
    this.textSize,
    this.textMaxWidth,
    this.textLineHeight,
    this.textLetterSpacing,
    this.textJustify,
    this.textRadialOffset,
    this.textVariableAnchor,
    this.textVariableAnchorOffset,
    this.textAnchor,
    this.textMaxAngle,
    this.textWritingMode,
    this.textRotate,
    this.textPadding,
    this.textKeepUpright,
    this.textTransform,
    this.textOffset,
    this.textAllowOverlap,
    this.textOverlap,
    this.textIgnorePlacement,
    this.textOptional,
    this.heightOffset,
    this.heightAnchor,
    this.iconOpacity,
    this.iconColor,
    this.iconHaloColor,
    this.iconHaloWidth,
    this.iconHaloBlur,
    this.iconTranslate,
    this.iconTranslateAnchor,
    this.textOpacity,
    this.textColor,
    this.textHaloColor,
    this.textHaloWidth,
    this.textHaloBlur,
    this.textTranslate,
    this.textTranslateAnchor,
  });

  /// `symbol-placement` of the style spec; point when not given.
  final VmapValue<VmapSymbolPlacement>? placement;

  /// `symbol-spacing` of the style spec, in pixels; 250 when not given.
  final VmapValue<double>? spacing;

  /// `symbol-sort-key` of the style spec.
  final VmapValue<double>? sortKey;

  /// `symbol-z-order` of the style spec; auto when not given.
  final VmapValue<VmapSymbolOrder>? zOrder;

  /// `icon-allow-overlap` of the style spec; false when not given.
  final VmapValue<bool>? iconAllowOverlap;

  /// `icon-overlap` of the style spec.
  final VmapValue<VmapOverlap>? iconOverlap;

  /// `icon-ignore-placement` of the style spec; false when not given.
  final VmapValue<bool>? iconIgnorePlacement;

  /// `icon-optional` of the style spec; false when not given.
  final VmapValue<bool>? iconOptional;

  /// `icon-rotation-alignment` of the style spec; auto when not given.
  final VmapValue<VmapAlignment>? iconRotationAlignment;

  /// `icon-size` of the style spec, times the size of the picture; 1 when not
  /// given.
  final VmapValue<double>? iconSize;

  /// `icon-text-fit` of the style spec; none when not given.
  final VmapValue<VmapTextFit>? iconTextFit;

  /// `icon-text-fit-padding` of the style spec, in pixels; 0 when not given.
  final VmapValue<EdgeInsets>? iconTextFitPadding;

  /// `icon-image` of the style spec.
  final VmapValue<String>? iconImage;

  /// `icon-rotate` of the style spec, in degrees; 0 when not given.
  final VmapValue<double>? iconRotate;

  /// `icon-padding` of the style spec, in pixels; 2 when not given.
  final VmapValue<EdgeInsets>? iconPadding;

  /// `icon-offset` of the style spec; 0 when not given.
  final VmapValue<Offset>? iconOffset;

  /// `icon-anchor` of the style spec; center when not given.
  final VmapValue<VmapAnchor>? iconAnchor;

  /// `icon-pitch-alignment` of the style spec; auto when not given.
  final VmapValue<VmapAlignment>? iconPitchAlignment;

  /// `text-pitch-alignment` of the style spec; auto when not given.
  final VmapValue<VmapAlignment>? textPitchAlignment;

  /// `text-rotation-alignment` of the style spec; auto when not given.
  final VmapValue<VmapTextAlignment>? textRotationAlignment;

  /// `text-field` of the style spec.
  final VmapValue<String>? textField;

  /// `text-font` of the style spec.
  final VmapValue<List<String>>? textFont;

  /// `text-size` of the style spec, in pixels; 16 when not given.
  final VmapValue<double>? textSize;

  /// `text-max-width` of the style spec, in ems; 10 when not given.
  final VmapValue<double>? textMaxWidth;

  /// `text-line-height` of the style spec, in ems; 1.2 when not given.
  final VmapValue<double>? textLineHeight;

  /// `text-letter-spacing` of the style spec, in ems; 0 when not given.
  final VmapValue<double>? textLetterSpacing;

  /// `text-justify` of the style spec; center when not given.
  final VmapValue<VmapJustify>? textJustify;

  /// `text-radial-offset` of the style spec, in ems; 0 when not given.
  final VmapValue<double>? textRadialOffset;

  /// `text-variable-anchor` of the style spec.
  final VmapValue<List<VmapAnchor>>? textVariableAnchor;

  /// `text-variable-anchor-offset` of the style spec.
  final VmapValue<List<(VmapAnchor, Offset)>>? textVariableAnchorOffset;

  /// `text-anchor` of the style spec; center when not given.
  final VmapValue<VmapAnchor>? textAnchor;

  /// `text-max-angle` of the style spec, in degrees; 45 when not given.
  final VmapValue<double>? textMaxAngle;

  /// `text-writing-mode` of the style spec.
  final VmapValue<List<VmapWritingMode>>? textWritingMode;

  /// `text-rotate` of the style spec, in degrees; 0 when not given.
  final VmapValue<double>? textRotate;

  /// `text-padding` of the style spec, in pixels; 2 when not given.
  final VmapValue<double>? textPadding;

  /// `text-keep-upright` of the style spec; true when not given.
  final VmapValue<bool>? textKeepUpright;

  /// `text-transform` of the style spec; none when not given.
  final VmapValue<VmapTextTransform>? textTransform;

  /// `text-offset` of the style spec, in ems; 0 when not given.
  final VmapValue<Offset>? textOffset;

  /// `text-allow-overlap` of the style spec; false when not given.
  final VmapValue<bool>? textAllowOverlap;

  /// `text-overlap` of the style spec.
  final VmapValue<VmapOverlap>? textOverlap;

  /// `text-ignore-placement` of the style spec; false when not given.
  final VmapValue<bool>? textIgnorePlacement;

  /// `text-optional` of the style spec; false when not given.
  final VmapValue<bool>? textOptional;

  /// `symbol-height-offset` of the style spec, in meters; 0 when not given.
  final VmapValue<double>? heightOffset;

  /// `symbol-height-anchor` of the style spec; ground when not given.
  final VmapValue<VmapHeightAnchor>? heightAnchor;

  /// `icon-opacity` of the style spec; 1 when not given.
  final VmapValue<double>? iconOpacity;

  /// `icon-color` of the style spec; #000000 when not given.
  final VmapValue<Color>? iconColor;

  /// `icon-halo-color` of the style spec; rgba(0, 0, 0, 0) when not given.
  final VmapValue<Color>? iconHaloColor;

  /// `icon-halo-width` of the style spec, in pixels; 0 when not given.
  final VmapValue<double>? iconHaloWidth;

  /// `icon-halo-blur` of the style spec, in pixels; 0 when not given.
  final VmapValue<double>? iconHaloBlur;

  /// `icon-translate` of the style spec, in pixels; 0 when not given.
  final VmapValue<Offset>? iconTranslate;

  /// `icon-translate-anchor` of the style spec; map when not given.
  final VmapValue<VmapReference>? iconTranslateAnchor;

  /// `text-opacity` of the style spec; 1 when not given.
  final VmapValue<double>? textOpacity;

  /// `text-color` of the style spec; #000000 when not given.
  final VmapValue<Color>? textColor;

  /// `text-halo-color` of the style spec; rgba(0, 0, 0, 0) when not given.
  final VmapValue<Color>? textHaloColor;

  /// `text-halo-width` of the style spec, in pixels; 0 when not given.
  final VmapValue<double>? textHaloWidth;

  /// `text-halo-blur` of the style spec, in pixels; 0 when not given.
  final VmapValue<double>? textHaloBlur;

  /// `text-translate` of the style spec, in pixels; 0 when not given.
  final VmapValue<Offset>? textTranslate;

  /// `text-translate-anchor` of the style spec; map when not given.
  final VmapValue<VmapReference>? textTranslateAnchor;

  @override
  String get _type => 'symbol';

  @override
  void _write(_Properties to) => to
    ..set(_layout, 'symbol-placement', placement, _zoom)
    ..set(_layout, 'symbol-spacing', spacing, _zoom)
    ..set(_layout, 'symbol-sort-key', sortKey, _zoom | _feature)
    ..set(_layout, 'symbol-z-order', zOrder, _zoom)
    ..set(_layout, 'icon-allow-overlap', iconAllowOverlap, _zoom)
    ..set(_layout, 'icon-overlap', iconOverlap, _zoom)
    ..set(_layout, 'icon-ignore-placement', iconIgnorePlacement, _zoom)
    ..set(_layout, 'icon-optional', iconOptional, _zoom)
    ..set(
      _layout,
      'icon-rotation-alignment',
      iconRotationAlignment,
      _zoom | _feature,
    )
    ..set(_layout, 'icon-size', iconSize, _zoom | _feature)
    ..set(_layout, 'icon-text-fit', iconTextFit, _zoom)
    ..set(_layout, 'icon-text-fit-padding', iconTextFitPadding, _zoom)
    ..set(_layout, 'icon-image', iconImage, _zoom | _feature)
    ..set(_layout, 'icon-rotate', iconRotate, _zoom | _feature)
    ..set(_layout, 'icon-padding', iconPadding, _zoom | _feature)
    ..set(_layout, 'icon-offset', iconOffset, _zoom | _feature)
    ..set(_layout, 'icon-anchor', iconAnchor, _zoom | _feature)
    ..set(_layout, 'icon-pitch-alignment', iconPitchAlignment, _zoom)
    ..set(_layout, 'text-pitch-alignment', textPitchAlignment, _zoom)
    ..set(_layout, 'text-rotation-alignment', textRotationAlignment, _zoom)
    ..set(_layout, 'text-field', textField, _zoom | _feature)
    ..set(_layout, 'text-font', textFont, _zoom | _feature)
    ..set(_layout, 'text-size', textSize, _zoom | _feature)
    ..set(_layout, 'text-max-width', textMaxWidth, _zoom | _feature)
    ..set(_layout, 'text-line-height', textLineHeight, _zoom)
    ..set(_layout, 'text-letter-spacing', textLetterSpacing, _zoom | _feature)
    ..set(_layout, 'text-justify', textJustify, _zoom | _feature)
    ..set(_layout, 'text-radial-offset', textRadialOffset, _zoom | _feature)
    ..set(_layout, 'text-variable-anchor', textVariableAnchor, _zoom)
    ..set(
      _layout,
      'text-variable-anchor-offset',
      textVariableAnchorOffset,
      _zoom | _feature,
    )
    ..set(_layout, 'text-anchor', textAnchor, _zoom | _feature)
    ..set(_layout, 'text-max-angle', textMaxAngle, _zoom)
    ..set(_layout, 'text-writing-mode', textWritingMode, _zoom)
    ..set(_layout, 'text-rotate', textRotate, _zoom | _feature)
    ..set(_layout, 'text-padding', textPadding, _zoom)
    ..set(_layout, 'text-keep-upright', textKeepUpright, _zoom)
    ..set(_layout, 'text-transform', textTransform, _zoom | _feature)
    ..set(_layout, 'text-offset', textOffset, _zoom | _feature)
    ..set(_layout, 'text-allow-overlap', textAllowOverlap, _zoom)
    ..set(_layout, 'text-overlap', textOverlap, _zoom)
    ..set(_layout, 'text-ignore-placement', textIgnorePlacement, _zoom)
    ..set(_layout, 'text-optional', textOptional, _zoom)
    ..set(_layout, 'symbol-height-offset', heightOffset, _zoom | _feature)
    ..set(_layout, 'symbol-height-anchor', heightAnchor, _zoom)
    ..set(_paint, 'icon-opacity', iconOpacity, _zoom | _feature | _state)
    ..set(_paint, 'icon-color', iconColor, _zoom | _feature | _state)
    ..set(_paint, 'icon-halo-color', iconHaloColor, _zoom | _feature | _state)
    ..set(_paint, 'icon-halo-width', iconHaloWidth, _zoom | _feature | _state)
    ..set(_paint, 'icon-halo-blur', iconHaloBlur, _zoom | _feature | _state)
    ..set(_paint, 'icon-translate', iconTranslate, _zoom)
    ..set(_paint, 'icon-translate-anchor', iconTranslateAnchor, _zoom)
    ..set(_paint, 'text-opacity', textOpacity, _zoom | _feature | _state)
    ..set(_paint, 'text-color', textColor, _zoom | _feature | _state)
    ..set(_paint, 'text-halo-color', textHaloColor, _zoom | _feature | _state)
    ..set(_paint, 'text-halo-width', textHaloWidth, _zoom | _feature | _state)
    ..set(_paint, 'text-halo-blur', textHaloBlur, _zoom | _feature | _state)
    ..set(_paint, 'text-translate', textTranslate, _zoom)
    ..set(_paint, 'text-translate-anchor', textTranslateAnchor, _zoom);
}

/// Shows how close together points are, as warmth.
///
/// Its properties are those of the
/// [style spec](https://maplibre.org/maplibre-style-spec/layers/#heatmap).
final class VmapHeatmapLayer extends VmapDataLayer {
  const VmapHeatmapLayer({
    super.id,
    super.minZoom,
    super.maxZoom,
    super.filter,
    super.visible,
    this.radius,
    this.weight,
    this.intensity,
    this.color,
    this.opacity,
  });

  /// `heatmap-radius` of the style spec, in pixels; 30 when not given.
  final VmapValue<double>? radius;

  /// `heatmap-weight` of the style spec; 1 when not given.
  final VmapValue<double>? weight;

  /// `heatmap-intensity` of the style spec; 1 when not given.
  final VmapValue<double>? intensity;

  /// `heatmap-color` of the style spec.
  final List<(double, Color)>? color;

  /// `heatmap-opacity` of the style spec; 1 when not given.
  final VmapValue<double>? opacity;

  @override
  String get _type => 'heatmap';

  @override
  void _write(_Properties to) => to
    ..set(_paint, 'heatmap-radius', radius, _zoom | _feature | _state)
    ..set(_paint, 'heatmap-weight', weight, _zoom | _feature | _state)
    ..set(_paint, 'heatmap-intensity', intensity, _zoom)
    ..ramp('heatmap-color', 'heatmap-density', color)
    ..set(_paint, 'heatmap-opacity', opacity, _zoom);
}
