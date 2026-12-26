import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/labels/collision_boxes.dart';
import 'package:vmap/src/style/style_model.dart';

StyleSheet _sheet(List<Map<String, Object?>> layers) => StyleSheet.compile({
  'version': 8,
  'sources': {
    's': {
      'type': 'vector',
      'tiles': ['https://example.com/{z}/{x}/{y}'],
    },
  },
  'layers': [
    for (final (i, more) in layers.indexed)
      {
        'id': '$i',
        'type': 'symbol',
        'source': 's',
        'source-layer': 'place',
        'layout': {'text-field': '{name}'},
        ...more,
      },
  ],
});

void main() {
  test('layers that differ only in paint are told as twins', () {
    final layers = _sheet([
      {
        'paint': {'text-halo-blur': 4},
      },
      {
        'layout': {'text-field': '{name}', 'text-size': 20},
      },
      {
        'paint': {'text-color': '#ff0000'},
      },
      {'minzoom': 4},
    ]).symbols;
    expect(layers[0].twins, isNot(0));
    expect(layers[2].twins, layers[0].twins);
    expect((layers[1].twins, layers[3].twins), (0, 0));
  });

  test('a label makes way for all but its own twin in another layer', () {
    final boxes = CollisionBoxes()
      ..twin = 7
      ..layer = 0
      ..add(0, 0, 10, 10);
    bool hits(int twin, int layer) {
      boxes
        ..twin = twin
        ..layer = layer;
      return boxes.hits(5, 5, 15, 15);
    }

    expect(hits(7, 1), isFalse);
    expect(hits(7, 0), isTrue);
    expect(hits(9, 1), isTrue);
    expect(hits(0, 1), isTrue);
  });
}
