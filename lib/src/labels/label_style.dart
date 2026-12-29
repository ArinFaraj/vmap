import 'dart:collection' show MapBase;
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show visibleForTesting;

import '../apart.dart';
import '../style/format.dart';
import '../style/expr.dart';
import '../style/sprites.dart';
import 'text_style.dart';
import 'label_rules.dart';
import 'label_sprites.dart' show TextInk;
import 'label_state.dart';
import 'label_view.dart';
import '../style/style_model.dart';
import '../tiles/built_tile.dart';

/// What a label's style layer says about it in this frame: which layer
/// draws it, at what size and in which colours, how its text is laid out
/// and moved, read with the paint expressions pointed at its feature.
class LabelStyle {
  LabelStyle(this.text, this._view);

  final LabelView _view;

  VmapTextStyle text;
  List<SymbolLayer> get symbols => _symbols;
  List<SymbolLayer> _symbols = const [];
  set symbols(List<SymbolLayer> value) {
    if (identical(value, _symbols)) return;
    _symbols = value;
    _sizes.clear();
    _otherSizes.clear();
    _inks.clear();
  }

  /// The style's sprite sheet: its icons, and the images formatted text
  /// shows inline. Null until it has loaded.
  SpriteSheet? sheet;

  /// vmap's look, or MapLibre's for a style with its own glyph ranges.
  LabelRules rules = LabelRules.vmap;

  /// The state the app has given a feature of a source, for paint that
  /// reads `feature-state`.
  Map<String, Object?>? Function(int source, Object? id)? stateOf;

  final EvalContext context = EvalContext();

  /// The style layer that draws [c]. Null for a marker's name.
  SymbolLayer? symbolOf(LabelCandidate c) => switch (c) {
    TileLabel(:final tile) => symbols[tile.layer],
    MarkerName() => null,
  };

  double size(LabelCandidate c, double styleZoom) {
    final symbol = symbolOf(c);
    if (symbol == null) return text.markerSize * text.scale;
    context.zoom = styleZoom;
    if (_layerSize(symbol, styleZoom) case final size?) {
      return size * text.scale;
    }
    if (c.sizeZoom != styleZoom || !identical(c.sizeLayer, symbol)) {
      bind(c);
      c
        ..sizeRead = finiteOr(symbol.size(context), 16)
        ..sizeZoom = styleZoom
        ..sizeLayer = symbol;
    }
    return c.sizeRead * text.scale;
  }

  /// What [size] gives for each of [symbol]'s labels, null when it reads
  /// their features.
  double? sharedSize(SymbolLayer symbol, double styleZoom) {
    final size = _layerSize(symbol, styleZoom);
    return size == null ? null : size * text.scale;
  }

  /// The text size of all of [symbol]'s labels at [styleZoom], read once a
  /// zoom; null when it reads their features.
  double? _layerSize(SymbolLayer symbol, double styleZoom) {
    if (styleZoom != _sizesZoom) {
      // A placement spread over frames reads the zoom it began at in turn
      // with the frames' own.
      final sizes = _otherSizes, zoom = _otherZoom;
      _otherSizes = _sizes;
      _sizes = sizes;
      _otherZoom = _sizesZoom;
      _sizesZoom = styleZoom;
      if (styleZoom != zoom) _sizes.clear();
    }
    final known = _sizes[symbol];
    if (known != null) return known.isNaN ? null : known;
    final (props, state) = (context.props, context.state);
    final watch = _Watched();
    context
      ..zoom = styleZoom
      ..props = watch
      ..state = watch;
    final size = finiteOr(symbol.size(context), 16);
    context
      ..props = props
      ..state = state;
    _sizes[symbol] = watch.read ? double.nan : size;
    return watch.read ? null : size;
  }

  Map<SymbolLayer, double> _sizes = Map.identity();
  Map<SymbolLayer, double> _otherSizes = Map.identity();
  double _sizesZoom = -1, _otherZoom = -1;

  /// How many style layers something is remembered of.
  @visibleForTesting
  int get remembered =>
      {..._sizes.keys, ..._otherSizes.keys, ..._inks.keys}.length;

  bool inRange(LabelCandidate c, double styleZoom) => switch (symbolOf(c)) {
    null => true,
    final symbol => styleZoom >= symbol.minZoom && styleZoom < symbol.maxZoom,
  };

  /// The context with the paint expressions pointed at [c]'s feature.
  EvalContext bound(LabelCandidate c, double styleZoom) {
    context.zoom = styleZoom;
    bind(c);
    return context;
  }

  /// Points the paint expressions at the feature behind [c]. A marker's
  /// name has none.
  void bind(LabelCandidate c) {
    if (c case TileLabel(tile: BuiltLabel(:final props?, :final layer))) {
      context
        ..props = props
        ..state =
            stateOf?.call(symbols[layer].source, props[r'$id']) ?? const {};
    } else {
      context
        ..props = const {}
        ..state = const {};
    }
  }

  /// A text's colour, halo colour and halo width from its layer's paint.
  (int, int?, double) ink(SymbolLayer symbol) {
    final opacity = asNumber(symbol.opacity(context)) ?? 1;
    final color = (Rgba.of(symbol.color(context)) ?? Rgba.black).toArgb(
      opacity,
    );
    final double haloWidth = (asNumber(symbol.haloWidth(context)) ?? 0).clamp(
      0,
      8,
    );
    return (
      color,
      haloWidth > 0
          ? Rgba.of(symbol.haloColor(context))?.toArgb(opacity)
          : null,
      haloWidth,
    );
  }

  /// The ink and halo blur of [c]'s text at [styleZoom], read once a zoom
  /// for all of a layer's labels; null for one inked by its feature.
  TextInk? sharedInk(LabelCandidate c, double styleZoom) {
    final symbol = symbolOf(c);
    if (symbol == null || c is! TileLabel || c.tile.props != null) return null;
    if (styleZoom != _inksZoom || _inks.length > symbols.length) {
      _inks.clear();
      _inksZoom = styleZoom;
    }
    return _inks[symbol] ??= _inkAt(c, symbol, styleZoom);
  }

  TextInk _inkAt(TileLabel c, SymbolLayer symbol, double styleZoom) {
    final zoom = context.zoom;
    bound(c, styleZoom);
    final (color, halo, width) = ink(symbol);
    final blur = haloBlur(symbol);
    context.zoom = zoom;
    return (color, halo, width, blur);
  }

  double haloBlur(SymbolLayer symbol) =>
      math.max(0, asNumber(symbol.haloBlur(context)) ?? 0);

  final Map<SymbolLayer, TextInk> _inks = Map.identity();
  double _inksZoom = -1;

  /// How far past the screen's edge [c]'s anchor may lie with its text
  /// still reaching in: its offsets, half its widest line and its
  /// translation. Only labels that can show are placed, however far their
  /// layer throws them.
  double reach(LabelCandidate c, double styleZoom) {
    final symbol = symbolOf(c);
    if (symbol == null) return 0;
    final ems =
        math.max(symbol.offsetX.abs(), symbol.offsetY.abs()) +
        (symbol.radialOffset ?? 0).abs() +
        symbol.maxWidth / 2;
    var reach = ems * size(c, styleZoom);
    if (symbol.textTranslate case final translate?) {
      bind(c);
      final (dx, dy) = _view.moved(
        translate,
        symbol.textTranslateOnScreen,
        context,
      );
      reach += math.max(dx.abs(), dy.abs());
    }
    return reach;
  }

  /// How a name along a line is moved off its anchor, as MapLibre shapes
  /// it: its `text-anchor`'s alignment and its `text-offset`. Null when it
  /// is not moved.
  (double, double, double, double)? lineShift(LabelCandidate c) {
    if (c.road == null) return null;
    final symbol = symbolOf(c);
    if (symbol == null) return null;
    final anchor = symbol.anchor;
    final alignX = anchor.endsWith('left')
        ? 0.5
        : anchor.endsWith('right')
        ? -0.5
        : 0.0;
    final alignY = anchor.startsWith('top')
        ? 0.5
        : anchor.startsWith('bottom')
        ? -0.5
        : 0.0;
    final (offsetX, offsetY) = symbol.textOffset(layoutContext(c));
    if (alignX == 0 && alignY == 0 && offsetX == 0 && offsetY == 0) {
      return null;
    }
    return (alignX, alignY, offsetX, offsetY);
  }

  /// The key [st]'s text sprite is kept under: its candidate's, and with
  /// `text-justify: auto` the side its lines are flush on.
  @apart
  String spriteKey(LabelState st) {
    final c = st.candidate;
    final symbol = symbolOf(c);
    if (identical(st.keyCandidate, c) &&
        identical(st.keyBase, c.spriteKey) &&
        identical(st.keyLayer, symbol) &&
        st.keyZoom == layoutZoom &&
        st.keyVertical == st.vertical &&
        st.keySide == st.side) {
      return st.wantedKey;
    }
    st
      ..keyCandidate = c
      ..keyBase = c.spriteKey
      ..keyLayer = symbol
      ..keyZoom = layoutZoom
      ..keyVertical = st.vertical
      ..keySide = st.side;
    return st.wantedKey = _spriteKey(st, c, symbol);
  }

  /// Whether two [spriteKey]s of a label of [layer] differ only in the side
  /// its lines are flush on, one digit at the end of the key of a label whose
  /// lines follow its anchor.
  bool flushApart(SymbolLayer? layer, String? one, String other) {
    final end = other.length - 1;
    return layer != null &&
        layer.hasSides &&
        one != null &&
        one.length == other.length &&
        other[end - 1] == '|' &&
        one.startsWith(other.substring(0, end));
  }

  static final _image = String.fromCharCode(formatImage);

  String _spriteKey(LabelState st, LabelCandidate c, SymbolLayer? symbol) {
    var key = st.vertical ? '${c.spriteKey}|v' : c.spriteKey;
    // Text with an image in it is laid out by the image's size.
    if (c.text.contains(_image)) key = '$key|${identityHashCode(sheet)}';
    if (lineShift(c) case (final ax, final ay, final ox, final oy)) {
      key = '$key|$ax,$ay,$ox,$oy';
    }
    if (symbol == null) return key;
    if (symbol.layoutAt.any) {
      final context = layoutContext(c);
      key =
          '$key|${symbol.transformed('a', context)}'
          '|${symbol.letterSpacingAt(context)}|${symbol.maxWidthAt(context)}'
          '|${symbol.justifyAt(context).index}'
          '|${symbol.justifyAutoAt(context)}'
          '|${symbol.fontStackAt(context).join(',')}';
      if (!symbol.justifyAutoAt(context)) return key;
    } else if (!symbol.justifyAuto) {
      return key;
    }
    return '$key|${autoJustify(st, symbol).index}';
  }

  /// The zoom a tile's symbols are laid out at: MapLibre lays them out at
  /// the tile's zoom.
  double layoutZoom = 0;

  /// The context [c]'s layout is read in: its feature, at [layoutZoom].
  EvalContext layoutContext(LabelCandidate c) {
    bind(c);
    return context..zoom = layoutZoom;
  }

  /// Whether [c] may be written down the page: its layer allows it, it is
  /// a point's text, and its script has upright vertical forms.
  bool mayBeVertical(LabelCandidate c, SymbolLayer? symbol) {
    final point = c.point;
    return symbol != null &&
        symbol.writingModes.contains(true) &&
        point != null &&
        c.mayRunDown;
  }

  /// Whether [c], a name along a line, is written downwards where its line
  /// is steep: its layer keeps names upright along the line, and its script
  /// has upright vertical forms.
  bool mayRunDown(LabelCandidate c, SymbolLayer? symbol) =>
      symbol != null &&
      symbol.keepUpright &&
      !symbol.glyphsUpright &&
      c.mayRunDown;

  /// The side of the anchor [st] takes, which `text-justify: auto` makes
  /// its lines flush on.
  ui.TextAlign autoJustify(LabelState st, SymbolLayer symbol) {
    final anchors = symbol.sidesBy == null
        ? symbol.anchors
        : symbol.sidesAt(layoutContext(st.candidate)).$1;
    final anchor = anchors.isEmpty
        ? (symbol.layoutAt.anchor == null
              ? symbol.anchor
              : symbol.anchorAt(layoutContext(st.candidate)))
        : anchors[st.side.clamp(0, anchors.length - 1)];
    if (anchor.endsWith('left')) return ui.TextAlign.left;
    if (anchor.endsWith('right')) return ui.TextAlign.right;
    return ui.TextAlign.center;
  }

  /// The side of its point [st]'s text took last, null when its layer gives
  /// it one place.
  String? sideOf(LabelState st) {
    final symbol = symbolOf(st.candidate);
    if (symbol == null || !symbol.hasSides) return null;
    final sides = symbol.sidesBy == null
        ? symbol.anchors
        : symbol.sidesAt(layoutContext(st.candidate)).$1;
    return st.side < sides.length ? sides[st.side] : null;
  }

  /// Whether the part of its layer's filter that reads the camera lets [c],
  /// just projected, show.
  bool passesCamera(LabelCandidate c) {
    final filter = symbolOf(c)?.cameraFilter;
    if (filter == null) return true;
    final view = _view.tilted;
    return filter(
      layoutContext(c)
        ..geometryType = c.road == null ? 'Point' : 'LineString'
        ..pitch = view.pitch
        ..bearing = view.bearing
        ..cameraDistance = _view.depth,
    );
  }

  /// Whether [c]'s text and icon both overlap anything and are ignored by
  /// everything else, so placing it tests nothing.
  bool free(LabelCandidate c) {
    final layer = symbolOf(c);
    if (layer == null) return false;
    final text = !c.hasText || (layer.textOverlaps && layer.textIgnored);
    final icon = layer.iconOverlaps && layer.iconIgnored;
    return text && icon;
  }

  /// Has [_view] project [c]'s points at its layer's height offset.
  void stand(LabelCandidate c) {
    final layer = symbolOf(c);
    final offset = layer?.heightOffset;
    if (offset == null) {
      _view.standAt(0);
      return;
    }
    final metres = c.heightMetres ??= () {
      bind(c);
      return finiteOr(offset(context), 0);
    }();
    _view.standAt(metres, fromSea: layer!.heightFromSea);
  }
}

/// No properties, that tells whether any was asked for.
class _Watched extends MapBase<String, Object?> {
  bool read = false;

  @override
  Object? operator [](Object? key) {
    read = true;
    return null;
  }

  @override
  Iterable<String> get keys {
    read = true;
    return const [];
  }

  @override
  void operator []=(String key, Object? value) =>
      throw UnsupportedError('read only');

  @override
  void clear() => throw UnsupportedError('read only');

  @override
  Object? remove(Object? key) => throw UnsupportedError('read only');
}
