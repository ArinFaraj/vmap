import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/style/expr.dart';
import 'package:vmap/src/tiles/geojson.dart';
import 'package:vmap/src/style/style_model.dart';
import 'package:vmap/src/style/style_reading.dart';
import 'package:vmap/src/tiles/tile_builder.dart';
import 'package:vmap/src/tiles/built_tile.dart';

const _shops = {
  'type': 'FeatureCollection',
  'features': [
    {
      'type': 'Feature',
      'properties': {'name': 'late', 'weight': 9},
      'geometry': {
        'type': 'Point',
        'coordinates': [10.0, 10.0],
      },
    },
    {
      'type': 'Feature',
      'properties': {'name': 'early', 'weight': 2},
      'geometry': {
        'type': 'Point',
        'coordinates': [40.0, 10.0],
      },
    },
  ],
};

StyleSheet _sheet(
  Map<String, Object?> layout, [
  Map<String, Object?> paint = const {},
]) => StyleSheet.compile({
  'version': 8,
  'sources': {
    'mine': {'type': 'geojson', 'data': _shops},
  },
  'layers': [
    {
      'id': 'shops',
      'type': 'symbol',
      'source': 'mine',
      'layout': {
        'text-field': ['get', 'name'],
        ...layout,
      },
      'paint': paint,
    },
  ],
});

void main() {
  test('a layer without text-font takes MapLibre\'s default fonts', () {
    expect(_sheet({}).symbols.single.fontStack, [
      'Open Sans Regular',
      'Arial Unicode MS Regular',
    ]);
    expect(
      _sheet({
        'text-font': ['Noto Sans Bold'],
      }).symbols.single.fontStack,
      ['Noto Sans Bold'],
    );
    expect(
      _sheet({
        'text-font': [
          'literal',
          ['Noto Sans Italic', 'Noto Sans Regular'],
        ],
      }).symbols.single.fontStack,
      ['Noto Sans Italic', 'Noto Sans Regular'],
    );
  });

  test('a layer of icons alone has no fonts', () {
    final icons = StyleSheet.compile({
      'version': 8,
      'sources': {
        'mine': {'type': 'geojson', 'data': _shops},
      },
      'layers': [
        {
          'id': 'shops',
          'type': 'symbol',
          'source': 'mine',
          'layout': {'icon-image': 'shop'},
        },
      ],
    }).symbols.single;
    expect(icons.fontStack, isEmpty);
  });

  test('fonts picked by an expression are no font stack of their own', () {
    final symbol = _sheet({
      'text-font': [
        'case',
        [
          '>',
          ['get', 'weight'],
          5,
        ],
        [
          'literal',
          ['Noto Sans Bold'],
        ],
        [
          'literal',
          ['Noto Sans Regular'],
        ],
      ],
    }).symbols.single;
    expect(symbol.fontStack, isEmpty);
    expect(symbol.fontStackAt(EvalContext()..props = {'weight': 9}), [
      'Noto Sans Bold',
    ]);
  });

  test('a label carries what its layer\'s paint reads from the feature', () {
    final sheet = _sheet({}, {
      'text-color': [
        'case',
        [
          '>',
          ['get', 'weight'],
          5,
        ],
        '#d00',
        '#333',
      ],
    });
    expect(sheet.symbols.single.build.paintKeys, ['weight']);
    final built = TileBuilder(sheet)
        .buildLayers(GeoJsonTiles(_shops).tile(0, 0, 0), 0);
    final sent = BuiltTile.fromMessage(built.toMessage());
    expect(
      {for (final l in sent.labels) l.text: l.props},
      {
        'late': {'weight': 9},
        'early': {'weight': 2},
      },
    );
  });

  test('a label of a layer reading feature-state carries its id', () {
    final sheet = _sheet({}, {
      'text-opacity': [
        'case',
        [
          'boolean',
          ['feature-state', 'picked'],
          false,
        ],
        1,
        0.4,
      ],
    });
    expect(sheet.symbols.single.build.paintKeys, [r'$id']);
    expect(sheet.shape, isNot(_sheet({}).shape));
  });

  test('turning the icons builds the tiles again', () {
    expect(
      _sheet({'icon-rotate': 45}).shape,
      isNot(_sheet({'icon-rotate': 0}).shape),
    );
  });

  test('a label carries what its layer\'s sizes read', () {
    final sheet = _sheet({
      'text-size': [
        'interpolate',
        ['linear'],
        ['get', 'weight'],
        0,
        10,
        10,
        30,
      ],
    });
    final symbol = sheet.symbols.single;
    expect(symbol.build.paintKeys, ['weight']);
    final built = TileBuilder(sheet)
        .buildLayers(GeoJsonTiles(_shops).tile(0, 0, 0), 0);
    final sizes = {
      for (final l in built.labels)
        l.text: symbol.size(EvalContext()..props = l.props!),
    };
    expect(sizes, {'late': 28, 'early': 14});
  });

  test('a label of a layer with plain paint carries nothing', () {
    final sheet = _sheet({}, {'text-color': '#333'});
    expect(sheet.symbols.single.build.paintKeys, isEmpty);
    final built = TileBuilder(sheet)
        .buildLayers(GeoJsonTiles(_shops).tile(0, 0, 0), 0);
    expect(built.labels.every((l) => l.props == null), isTrue);
  });

  test('a symbol layer reads where its text and icon may sit', () {
    final symbol = _sheet({
      'text-variable-anchor': ['top', 'left', 'bottom-right'],
      'text-radial-offset': 0.8,
      'icon-anchor': 'bottom',
      'icon-offset': [3, -4],
    }).symbols.single;
    expect(symbol.anchors, ['top', 'left', 'bottom-right']);
    expect(symbol.radialOffset, 0.8);
    expect(symbol.iconAnchor, 'bottom');
    expect(symbol.iconOffsetX, 3);
    expect(symbol.iconOffsetY, -4);
  });

  test('the sides of a label may come from its feature', () {
    final symbol = _sheet({
      'text-variable-anchor-offset': [
        'interpolate',
        ['linear'],
        ['get', 'x'],
        0,
        [
          'literal',
          [
            'top',
            [0, 2],
          ],
        ],
        10,
        [
          'literal',
          [
            'top',
            [4, 6],
          ],
        ],
      ],
    }).symbols.single;
    expect(symbol.hasSides, isTrue);
    expect(symbol.build.paintKeys, contains('x'));
    final (sides, offsets) = symbol.sidesAt(EvalContext()..props = {'x': 5});
    expect(sides, ['top']);
    expect(offsets, [(2.0, 4.0)]);
  });

  test('a filter that reads the camera is asked as labels are placed', () {
    final (built, placed) = splitByCamera([
      'all',
      ['has', 'name'],
      [
        '<',
        ['distance-from-camera'],
        1.5,
      ],
    ]);
    expect(built, [
      'all',
      ['has', 'name'],
    ]);
    final near = compileFilter(placed);
    expect(near(EvalContext()..cameraDistance = 1), isTrue);
    expect(near(EvalContext()..cameraDistance = 2), isFalse);
    expect(
      splitByCamera([
        '>',
        ['pitch'],
        30,
      ]).$1,
      isNull,
    );
    expect(splitByCamera(['has', 'name']).$2, isNull);
  });

  test('a symbol layer reads how its text is set and weighed', () {
    final plain = _sheet({}).symbols.single;
    expect(plain.lineHeight, isNull);
    expect(plain.justify, TextAlign.center);
    expect(plain.textPadding, isNull);
    expect(plain.textIgnored, isFalse);
    expect(plain.iconOverlaps, isFalse);
    expect(plain.haloBlur(EvalContext()), 0);

    final set = _sheet(
      {
        'text-line-height': 1.6,
        'text-justify': 'left',
        'text-padding': 10,
        'icon-padding': 0,
        'text-ignore-placement': true,
        'icon-ignore-placement': true,
      },
      {'text-halo-blur': 1},
    ).symbols.single;
    expect(set.lineHeight, 1.6);
    expect(set.justify, TextAlign.left);
    expect(set.textPadding, 10);
    expect(set.iconPadding, 0);
    expect(set.textIgnored, isTrue);
    expect(set.iconIgnored, isTrue);
    expect(set.iconOverlaps, isFalse);
    expect(set.haloBlur(EvalContext()), 1);
  });

  test('a symbol layer with one anchor tries no others', () {
    final symbol = _sheet({'text-anchor': 'left'}).symbols.single;
    expect(symbol.anchors, isEmpty);
    expect(symbol.anchor, 'left');
    expect(symbol.build.sortKey, isNull);
  });

  test('the lower sort key is placed first', () {
    final sheet = _sheet({
      'symbol-sort-key': ['get', 'weight'],
    });
    final layers = GeoJsonTiles(_shops).tile(0, 0, 0);
    final built = TileBuilder(sheet).buildLayers(layers, 0);
    final found = {for (final l in built.labels) l.text: l.priority};
    expect(found.keys, containsAll(['late', 'early']));
    expect(found['early']! < found['late']!, isTrue);
  });
}
