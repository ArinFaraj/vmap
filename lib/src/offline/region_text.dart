import '../data/packed.dart';
import '../style/expr.dart';
import '../style/format.dart';
import '../style/style_model.dart';
import '../text/glyphs/arabic_forms.dart';
import '../text/glyphs/maplibre_shaping.dart' show verticalPunctuation;
import '../tiles/mvt.dart';

/// Finds the glyph ranges the labels of a region are written with, by reading
/// the text of every feature the style names. A font has 256 ranges, and a
/// city needs a handful of them.
class RegionText {
  RegionText(this.sheet) {
    for (final (i, symbol) in sheet.symbols.indexed) {
      if (symbol.fontStack.isNotEmpty) _add(symbol.fontStack, 'a');
      ((_symbols[symbol.source] ??= {})[symbol.sourceLayer] ??= []).add(i);
    }
  }

  final StyleSheet sheet;
  final Map<int, Map<String, List<int>>> _symbols = {};
  final Set<(int, String)> _seen = {};
  final Map<String, Set<int>> _blocks = {};
  final EvalContext _context = EvalContext();

  /// Whether labels of [source] are drawn from glyph ranges.
  bool reads(int source) =>
      sheet.glyphs != null && _symbols.containsKey(source);

  /// The addresses of the ranges found so far.
  Set<String> get urls {
    final template = sheet.glyphs;
    if (template == null) return const {};
    return {
      for (final MapEntry(key: stack, value: blocks) in _blocks.entries)
        for (final block in blocks)
          template
              .replaceAll('{fontstack}', Uri.encodeComponent(stack))
              .replaceAll('{range}', '${block * 256}-${block * 256 + 255}'),
    };
  }

  /// Reads the features of a tile of [source], drawn at zooms [from] to
  /// [to].
  void addTile(int source, Iterable<TileLayer> layers, int from, int to) {
    final bySourceLayer = _symbols[source];
    if (bySourceLayer == null) return;
    for (final layer in layers) {
      final symbols = bySourceLayer[layer.name];
      if (symbols == null) continue;
      for (final f in layer.features) {
        _feature(
          symbols,
          f.allTags(layer),
          switch (f.type) {
            mvtPoint => 'Point',
            mvtLine => 'LineString',
            _ => 'Polygon',
          },
          from,
          to,
        );
      }
    }
  }

  /// Reads the features of the [data] of [source], GeoJSON or packed.
  void addGeoJson(int source, Object? data, int to) {
    final symbols = _symbols[source]?[''];
    if (symbols == null || data is! Map) return;
    if (data['type'] == packedType) {
      final packed = PackedFeatures(data);
      for (var i = 0; i < packed.length; i++) {
        _feature(symbols, packed.properties(i), packed.kind, 0, to);
      }
      return;
    }
    final features = data['type'] == 'FeatureCollection'
        ? data['features']
        : [data];
    if (features is! List) return;
    for (final f in features) {
      if (f is! Map) continue;
      final geometry = f['geometry'];
      final type = geometry is Map ? '${geometry['type']}' : 'Point';
      _feature(
        symbols,
        {...?(f['properties'] as Map?)?.cast<String, Object?>()},
        type.startsWith('Multi') ? type.substring(5) : type,
        0,
        to,
      );
    }
  }

  void _feature(
    List<int> symbols,
    Map<String, Object?> props,
    String geometryType,
    int from,
    int to,
  ) {
    _context
      ..props = props
      ..geometryType = geometryType;
    for (final s in symbols) {
      final symbol = sheet.symbols[s];
      for (var z = from; z <= to; z++) {
        final zoom = z + sheet.zoomOffset;
        if (symbol.maxZoom <= zoom || symbol.minZoom >= zoom + 1) continue;
        _context.zoom = zoom;
        if (!symbol.build.filter(_context)) continue;
        final (text, format) = labelText(symbol.build.text(_context));
        if (text.isEmpty) continue;
        final plain =
            format == null &&
            symbol.layoutAt.font == null &&
            symbol.layoutAt.transform == null;
        if (plain && !_seen.add((s, text))) continue;
        final written = symbol.transformed(text, _context);
        _add(symbol.fontStackAt(_context), written);
        for (final section in format ?? const <Object?>[]) {
          if (section case [_, final List<Object?> fonts, ...]
              when fonts.isNotEmpty) {
            _add(fonts, written);
          }
        }
      }
    }
  }

  void _add(List<Object?> fonts, String text) {
    if (fonts.isEmpty) return;
    final blocks = _blocks[fonts.join(',')] ??= {};
    final plain = plainText(text);
    void take(String text) {
      for (final c in text.runes) {
        blocks.add(c >> 8);
      }
    }

    take(plain);
    if (hasJoiningLetters(plain)) {
      take(String.fromCharCodes(joinArabic(plain.runes.toList())));
    }
    if (plain.runes.any((c) => c >= 0x1100)) take(verticalPunctuation(plain));
  }
}
