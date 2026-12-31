import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/style/data.dart';
import 'package:vmap/src/style/style.dart';
import 'package:vmap/src/style/style_model.dart';

Map<String, Object?> _document() => {
  'version': 8,
  'sources': {
    'mine': {
      'type': 'geojson',
      'data': {'type': 'FeatureCollection', 'features': <Object>[]},
    },
  },
  'layers': [
    {
      'id': 'area',
      'type': 'fill',
      'source': 'mine',
      'filter': ['==', 'kind', 'park'],
      'paint': {'fill-color': '#00ff00', 'fill-opacity': 0.5},
    },
    {
      'id': 'road',
      'type': 'line',
      'source': 'mine',
      'minzoom': 4,
      'layout': {'line-cap': 'round'},
    },
  ],
};

Map<String, Object?> _layer(Map<String, Object?> document, String id) =>
    (document['layers']! as List).cast<Map<String, Object?>>().firstWhere(
      (l) => l['id'] == id,
    );

void main() {
  test('an edit changes its layer and leaves the style given alone', () {
    final document = _document();
    final edited = VmapStyleEdit.applyAll([
      const VmapStyleEdit.paint('area', 'fill-color', '#ff0000'),
      const VmapStyleEdit.paint('area', 'fill-opacity', null),
      const VmapStyleEdit.filter('area', null),
      const VmapStyleEdit.layout('road', 'line-join', 'bevel'),
      const VmapStyleEdit.visible('road', false),
      VmapStyleEdit.zoomRange('road', max: 12),
      const VmapStyleEdit.paint('missing', 'fill-color', '#000000'),
    ], document);
    expect(_layer(edited, 'area')['paint'], {'fill-color': '#ff0000'});
    expect(_layer(edited, 'area').containsKey('filter'), isFalse);
    expect(_layer(edited, 'road')['layout'], {
      'line-cap': 'round',
      'line-join': 'bevel',
      'visibility': 'none',
    });
    expect(_layer(edited, 'road').containsKey('minzoom'), isFalse);
    expect(_layer(edited, 'road')['maxzoom'], 12);
    expect(document, _document());
  });

  test('a colour keeps the tiles built and a filter does not', () {
    final plain = StyleSheet.compile(_document());
    final recoloured = StyleSheet.compile(
      VmapStyleEdit.applyAll([
        const VmapStyleEdit.paint('area', 'fill-color', '#ff0000'),
      ], _document()),
    );
    final refiltered = StyleSheet.compile(
      VmapStyleEdit.applyAll([
        const VmapStyleEdit.filter('area', ['==', 'kind', 'wood']),
      ], _document()),
    );
    expect(recoloured.shape, plain.shape);
    expect(refiltered.shape, isNot(plain.shape));
  });

  group('a sheet with other data in its sources', () {
    final document = _document();
    Map<String, Object?> line(List<List<double>> places) => {
      'type': 'LineString',
      'coordinates': places,
    };
    Map<String, Object?> with_(
      Object data, {
      String color = '#ff0000',
      int maxZoom = 14,
    }) => addData(document, [
      VmapOverlay(
        sources: {
          'own': {'type': 'geojson', 'maxzoom': maxZoom, 'data': data},
        },
        layers: [
          {
            'id': 'own',
            'type': 'line',
            'source': 'own',
            'paint': {'line-color': color},
          },
        ],
      ),
    ]);

    final before = with_(
      line([
        [5, 52],
      ]),
    );
    final data = line([
      [5, 52],
      [6, 53],
    ]);

    test('is the one that would be compiled for it', () {
      final sheet = StyleSheet.compile(before);
      final after = with_(data);
      final refilled = sheet.refilled(before, after)!;
      final compiled = StyleSheet.compile(after);
      expect(refilled.shape, compiled.shape);
      expect(
        [for (final s in refilled.sources) (s.name, s.maxZoom)],
        [for (final s in compiled.sources) (s.name, s.maxZoom)],
      );
      final own = refilled.sources.last as GeoJsonSource;
      expect(own.data, same(data));
      expect(own.signature, compiled.sources.last.signature);
      expect(refilled.layers, same(sheet.layers));
      // Its tiles are cut anew, and only its.
      expect(own.signature, isNot(sheet.sources.last.signature));
      expect(refilled.sources.first, same(sheet.sources.first));
    });

    test('is compiled when more is different', () {
      final sheet = StyleSheet.compile(before);
      expect(sheet.refilled(before, with_(data, color: '#00ff00')), isNull);
      expect(sheet.refilled(before, with_(data, maxZoom: 10)), isNull);
      expect(sheet.refilled(before, _document()), isNull);
      expect(sheet.refilled(before, {...with_(data), 'sky': {}}), isNull);
      Map<String, Object?> own(Map<String, Object?> more) => {
        ..._document(),
        'sources': {
          'own': {'type': 'geojson', 'data': data, ...more},
        },
      };
      final clustered = own({'cluster': true});
      expect(
        StyleSheet.compile(clustered)
            .refilled(clustered, own({'filter': null})),
        isNull,
      );
    });
  });

  test('two lists of edits are the same when they say the same', () {
    expect(
      VmapStyleEdit.same(
        [VmapStyleEdit.zoomRange('road', min: 3)],
        [VmapStyleEdit.zoomRange('road', min: 3)],
      ),
      isTrue,
    );
    expect(
      VmapStyleEdit.same(
        const [VmapStyleEdit.paint('area', 'fill-color', '#ff0000')],
        const [VmapStyleEdit.paint('area', 'fill-color', '#00ff00')],
      ),
      isFalse,
    );
    expect(
      VmapStyleEdit.same(const [
        VmapStyleEdit.visible('road', false),
      ], const []),
      isFalse,
    );
  });

  test('an overlay adds its layers on top, or under a named layer', () {
    const overlay = VmapOverlay(
      sources: {
        'mine': {'type': 'geojson', 'data': <String, Object?>{}},
      },
      layers: [
        {'id': 'top', 'type': 'line', 'source': 'mine'},
        {'id': 'under', 'type': 'line', 'source': 'mine', 'before': 'b'},
      ],
    );
    final merged = overlay.applyTo({
      'sources': {
        'base': {'type': 'vector'},
      },
      'layers': [
        {'id': 'a'},
        {'id': 'b'},
      ],
    });
    expect((merged['sources']! as Map).keys, ['base', 'mine']);
    expect(
      [for (final l in merged['layers']! as List) (l as Map)['id']],
      ['a', 'under', 'b', 'top'],
    );
  });
}
