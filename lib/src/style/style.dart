import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';

import 'builtin_style.dart';
import 'hills.dart';
import 'json_equals.dart';
import 'palette.dart';

/// Which map style to draw and what to change in it: a MapLibre style
/// document, or the style that ships with the package.
///
/// Styles are compared by content, so one written in `build` is fine. When
/// only the [edits] differ the map keeps what it has loaded.
@immutable
class VmapStyle {
  /// A MapLibre style JSON at [url], for example
  /// `https://tiles.openfreemap.org/styles/liberty`.
  const VmapStyle.url(
    String this.url, {
    this.languages,
    this.edits = const [],
    this.hills,
    this.zoomOffset = 0,
    @Deprecated("Use languages: ['en'] for ['name:en', 'name']") this.nameKeys,
  }) : json = null,
       _appLanguages = null,
       palette = null,
       tileJsonUrl = null;

  /// A MapLibre style document already decoded from JSON.
  const VmapStyle.json(
    Map<String, Object?> this.json, {
    this.languages,
    this.edits = const [],
    this.hills,
    this.zoomOffset = 0,
    @Deprecated("Use languages: ['en'] for ['name:en', 'name']") this.nameKeys,
  }) : url = null,
       _appLanguages = null,
       palette = null,
       tileJsonUrl = null;

  /// The built in style in the colours of [palette], reading OpenMapTiles
  /// schema tiles from [tileJsonUrl]. It asks for nothing else, unless it
  /// is given [hills].
  const VmapStyle.builtIn({
    VmapPalette this.palette = VmapPalette.light,
    this.tileJsonUrl = 'https://tiles.openfreemap.org/planet',
    this.languages,
    this.edits = const [],
    this.hills,
    this.zoomOffset = 0,
    @Deprecated("Use languages: ['en'] for ['name:en', 'name']") this.nameKeys,
  }) : url = null,
       _appLanguages = null,
       json = null;

  /// The built in style in light colours, over OpenFreeMap's tiles.
  static const light = VmapStyle.builtIn();

  /// The built in style in dark colours, over OpenFreeMap's tiles.
  static const dark = VmapStyle.builtIn(palette: VmapPalette.dark);

  /// The address of the style JSON, for a style by address.
  final String? url;

  /// The style document, for a style given as JSON.
  final Map<String, Object?>? json;

  /// The colours, for the built in style.
  final VmapPalette? palette;

  /// Raises the ground by tiles of heights when the map tilts; none when
  /// null, though a style given by address or as JSON may have its own. The
  /// built in style shades its hills too.
  final VmapHills? hills;

  /// Where the built in style reads its tiles' TileJSON.
  final String? tileJsonUrl;

  /// The languages names are written in, the first the tiles have: `en` and
  /// `ku`, or a script the tiles name so, as `latin`. A place with a name in
  /// none of them has its local name, as every name has with an empty list.
  ///
  /// With null the built in style follows the language of the app, by the
  /// `Localizations` around the map, and any other style is written as it
  /// says itself.
  final List<String>? languages;

  /// The languages of the app a map in the built in style is in.
  final List<String>? _appLanguages;

  /// Changes to single layers: a colour, a filter, whether a layer shows.
  final List<VmapStyleEdit> edits;

  /// Feature properties tried in order for every name on the map, for example
  /// `['name:en', 'name']`. Ignored where [languages] are given.
  @Deprecated("Use languages: ['en'] for ['name:en', 'name']")
  final List<String>? nameKeys;

  /// Added to the zoom the style is read at. A style is drawn as MapLibre
  /// draws it for the same view; 1 reads it one level deeper, so roads are
  /// wider and labels larger at each zoom.
  final double zoomOffset;

  /// This style with the given parts changed: `VmapStyle.dark.copyWith(...)`.
  VmapStyle copyWith({
    List<String>? languages,
    List<VmapStyleEdit>? edits,
    VmapHills? hills,
    double? zoomOffset,
  }) => VmapStyle._(
    url: url,
    json: json,
    palette: palette,
    tileJsonUrl: tileJsonUrl,
    nameKeys: nameKeys,
    languages: languages ?? this.languages,
    edits: edits ?? this.edits,
    hills: hills ?? this.hills,
    zoomOffset: zoomOffset ?? this.zoomOffset,
    appLanguages: _appLanguages,
  );

  const VmapStyle._({
    required this.url,
    required this.json,
    required this.palette,
    required this.tileJsonUrl,
    required this.nameKeys,
    required this.languages,
    required this.edits,
    required this.hills,
    required this.zoomOffset,
    required this._appLanguages,
  });

  /// The style document, when it does not have to be downloaded, without
  /// the [edits].
  Map<String, Object?>? get document =>
      json ??
      (palette == null
          ? null
          : builtInStyle(
              palette!,
              tileJsonUrl: tileJsonUrl!,
              nameKeys: names ?? nameKeysOf(_appLanguages ?? const []),
              hills: hills,
            ));

  @override
  bool operator ==(Object other) =>
      other is VmapStyle &&
      sameBase(other) &&
      VmapStyleEdit.same(other.edits, edits);

  @override
  int get hashCode => Object.hash(
    url,
    json?.length,
    palette,
    tileJsonUrl,
    hills,
    zoomOffset,
    names?.join('|'),
    _appLanguages?.join('|'),
    edits.length,
  );
}

/// The feature properties that hold a name in [languages], and then the local
/// one.
@internal
List<String> nameKeysOf(List<String> languages) => [
  for (final l in languages) ...['name:$l', 'name_$l'],
  'name',
];

/// Which part of its layer an edit changes; not part of the public API.
extension StyleEditPart on VmapStyleEdit {
  String get part => _part;
}

/// How the engine reads a style; not part of the public API.
extension StyleReading on VmapStyle {
  /// The feature properties a name is read from, in order.
  List<String>? get names => switch (languages) {
    final languages? => nameKeysOf(languages),
    null => nameKeys,
  };

  /// This style in an app in [languages], which the built in style writes its
  /// names in when it is given none. Unlike [names] they are written into its
  /// document alone, so the labels of the app's own data stay as they are.
  VmapStyle inApp(List<String> languages) =>
      palette == null || names != null || listEquals(languages, _appLanguages)
      ? this
      : VmapStyle._(
          url: url,
          json: json,
          palette: palette,
          tileJsonUrl: tileJsonUrl,
          nameKeys: nameKeys,
          languages: null,
          edits: edits,
          hills: hills,
          zoomOffset: zoomOffset,
          appLanguages: languages,
        );

  /// Whether [other] is this style but for its edits.
  bool sameBase(VmapStyle other) =>
      _sameMap(other) &&
      listEquals(other.names, names) &&
      listEquals(other._appLanguages, _appLanguages);

  /// Whether [other] differs from this style in the language of its names
  /// alone.
  bool sameButNames(VmapStyle other) =>
      _sameMap(other) &&
      !sameBase(other) &&
      VmapStyleEdit.same(other.edits, edits);

  bool _sameMap(VmapStyle other) =>
      other.url == url &&
      jsonEquals(other.json, json) &&
      other.palette == palette &&
      other.tileJsonUrl == tileJsonUrl &&
      other.hills == hills &&
      other.zoomOffset == zoomOffset;

  /// [document], loaded from this style, standing on its [hills].
  Map<String, Object?> onHills(Map<String, Object?> document) {
    final hills = this.hills;
    if (hills == null || palette != null || !hills.raised) return document;
    return {
      ...document,
      'sources': {
        ...?(document['sources'] as Map?)?.cast<String, Object?>(),
        'vmap-heights': hills.source,
      },
      'terrain': {
        'source': 'vmap-heights',
        'exaggeration': hills.exaggeration ?? 1,
      },
    };
  }
}

/// One change to a layer of the style, by the layer's id: what MapLibre's
/// `setPaintProperty`, `setLayoutProperty`, `setFilter` and
/// `setLayerZoomRange` do. It works on a style loaded by address as well as
/// one given as JSON, and on the layers of a [VmapData]. A colour may be a
/// [Color], alone or inside an expression.
///
/// A change of colour, width or opacity keeps the tiles already loaded. A
/// filter, a zoom range or a layout property builds them again.
class VmapStyleEdit {
  /// Sets paint property [name] of [layer]. A null [value] puts back the
  /// property's default.
  const VmapStyleEdit.paint(this.layer, String this.name, this.value)
    : _part = 'paint';

  /// Sets layout property [name] of [layer]. A null [value] puts back the
  /// property's default.
  const VmapStyleEdit.layout(this.layer, String this.name, this.value)
    : _part = 'layout';

  /// Shows or hides [layer].
  const VmapStyleEdit.visible(this.layer, bool visible)
    : _part = 'layout',
      name = 'visibility',
      value = visible ? 'visible' : 'none';

  /// Replaces the filter of [layer]. Null draws every feature.
  const VmapStyleEdit.filter(this.layer, this.value)
    : _part = 'filter',
      name = null;

  /// Draws [layer] from zoom [min] up to, but not at, zoom [max].
  VmapStyleEdit.zoomRange(this.layer, {double? min, double? max})
    : _part = 'zoom',
      name = null,
      value = [min, max];

  /// Sets the style's global state [name], which expressions read with
  /// `['global-state', name]`, over the default the style's `state` gives.
  const VmapStyleEdit.state(String this.name, this.value)
    : layer = null,
      _part = 'state';

  /// The `id` of the style layer changed; null for a state edit.
  final String? layer;

  /// The property or global state set, such as `fill-color`.
  final String? name;

  /// The value it is set to.
  final Object? value;
  final String _part;

  /// [document] with every one of [edits] made, in order. An edit naming a
  /// layer the style does not have changes nothing.
  @internal
  static Map<String, Object?> applyAll(
    List<VmapStyleEdit> edits,
    Map<String, Object?> document,
  ) {
    final state = {...?(document['state'] as Map?)?.cast<String, Object?>()};
    for (final edit in edits) {
      if (edit._part == 'state') {
        state[edit.name!] = {'default': styleValue(edit.value)};
      }
    }
    if (edits.isEmpty) return _resolveState(document, state);
    final layers = [...(document['layers'] as List?) ?? const <Object?>[]];
    final at = <String, int>{
      for (var i = 0; i < layers.length; i++)
        if (layers[i] case {'id': final String id}) id: i,
    };
    final copied = <int>{};
    for (final edit in edits) {
      if (edit._part == 'state') continue;
      final i = at[edit.layer];
      if (i == null) continue;
      if (copied.add(i)) layers[i] = {...layers[i]! as Map<String, Object?>};
      final layer = layers[i]! as Map<String, Object?>;
      switch (edit._part) {
        case 'filter':
          _set(layer, 'filter', styleValue(edit.value));
        case 'zoom':
          final [min, max] = edit.value! as List<double?>;
          _set(layer, 'minzoom', min);
          _set(layer, 'maxzoom', max);
        default:
          final part = {...(layer[edit._part] as Map?) ?? const {}};
          _set(part, edit.name!, styleValue(edit.value));
          layer[edit._part] = part;
      }
    }
    return _resolveState({...document, 'layers': layers}, state);
  }

  /// [document] with every `['global-state', name]` in its layers, sky,
  /// terrain and light replaced by the value [state] gives that name, so the workers
  /// that compile the layers need no state of their own.
  static Map<String, Object?> _resolveState(
    Map<String, Object?> document,
    Map<String, Object?> state,
  ) {
    Object? resolved(String name) =>
        switch ((state[name] as Map?)?['default']) {
          final List<Object?> l => ['literal', l],
          final Map<Object?, Object?> m => ['literal', m],
          final other => other,
        };

    // Returns [v] itself when nothing in it changes, so a style without
    // global state comes back untouched.
    Object? walk(Object? v) {
      switch (v) {
        case ['global-state', final String name]:
          return resolved(name);
        case List<Object?> list:
          List<Object?>? out;
          for (var i = 0; i < list.length; i++) {
            final w = walk(list[i]);
            if (!identical(w, list[i])) (out ??= [...list])[i] = w;
          }
          return out ?? list;
        case Map<Object?, Object?> map:
          Map<Object?, Object?>? out;
          for (final e in map.entries) {
            final w = walk(e.value);
            if (!identical(w, e.value)) (out ??= {...map})[e.key] = w;
          }
          return out ?? map;
        default:
          return v;
      }
    }

    Map<String, Object?>? out;
    for (final key in const [
      'layers',
      'sky',
      'terrain',
      'light',
      'projection',
    ]) {
      final part = document[key];
      final walked = walk(part);
      if (!identical(walked, part)) (out ??= {...document})[key] = walked;
    }
    return out ?? document;
  }

  static void _set(Map<Object?, Object?> map, String key, Object? value) {
    if (value == null) {
      map.remove(key);
    } else {
      map[key] = value;
    }
  }

  /// [value] as a style writes it, with every [Color] in it as text.
  @internal
  static Object? styleValue(Object? value) => switch (value) {
    final Color c =>
      'rgba(${(c.r * 255).round()},${(c.g * 255).round()},'
          '${(c.b * 255).round()},${c.a})',
    final List<Object?> list when _hasColor(list) => [
      for (final v in list) styleValue(v),
    ],
    _ => value,
  };

  static bool _hasColor(Object? value) =>
      value is Color || value is List && value.any(_hasColor);

  /// Whether [a] and [b] make the same changes.
  @internal
  static bool same(List<VmapStyleEdit> a, List<VmapStyleEdit> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      final x = a[i], y = b[i];
      if (identical(x, y)) continue;
      if (x.layer != y.layer ||
          x._part != y._part ||
          x.name != y.name ||
          !jsonEquals(x.value, y.value)) {
        return false;
      }
    }
    return true;
  }
}
