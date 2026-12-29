import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/tiles/mvt.dart';

import 'support/mvt_fixture.dart';

void main() {
  (MvtLayer, MvtFeature) read(Map<String, String> tags) {
    final layer = MvtTile.decode(
      tile('places', [
        (
          point,
          tags,
          [
            [1, 1],
          ],
        ),
      ]),
    ).layers['places']!;
    return (layer, layer.features.single);
  }

  test('properties are read one by one and as a whole alike', () {
    const given = {
      'name': 'Erbil',
      'name:ar': '\u0623\u0631\u0628\u064a\u0644',
    };
    final (layer, feature) = read(given);
    final tags = feature.allTags(layer);
    expect(tags['name:ar'], given['name:ar']);
    expect(tags['name:fr'], isNull);
    expect(tags.containsKey('name'), isTrue);
    expect(tags.containsKey('name:fr'), isFalse);
    expect(tags.containsKey(r'$id'), feature.id != null);
    expect({...tags}..remove(r'$id'), given);
    expect(jsonDecode(jsonEncode(tags)), containsPair('name', 'Erbil'));
  });

  test('a property set on a feature is its own', () {
    final (layer, feature) = read({'name': 'Erbil'});
    final tags = feature.allTags(layer);
    tags[r'$id'] = 7;
    expect(tags[r'$id'], 7);
    tags['name'] = 'Hewler';
    expect(tags['name'], 'Hewler');
    expect(tags[r'$id'], 7);
    expect(feature.allTags(layer)['name'], 'Erbil');
  });

  test('a property that goes by the name of the id takes its place', () {
    final (layer, feature) = read({r'$id': 'own', 'name': 'Erbil'});
    final tags = feature.allTags(layer);
    expect(tags[r'$id'], 'own');
    expect(tags['name'], 'Erbil');
  });

  test('a whole number below zero is read with its sign', () {
    Object? value(List<int> varint) {
      final field = [32, ...varint];
      final body = [10, 1, 97, 26, 1, 98, 34, field.length, ...field];
      final layer = MvtTile.decode(
        Uint8List.fromList([26, body.length, ...body]),
      ).layers['a']!;
      return layer.value(0);
    }

    final high = List.filled(8, 0xff);
    expect(value([0xff, ...high, 1]), -1);
    expect(value([0xfb, ...high, 1]), -5);
    expect(value([5]), 5);
    expect(value([0x80, 0x80, 0x80, 0x80, 0x10]), 1 << 32);
  });

  test('only the layers a style wants are read', () {
    final roads = tile('roads', [
      (
        point,
        const <String, String>{},
        [
          [1, 1],
        ],
      ),
    ]);
    final places = tile('places', [
      (
        point,
        const <String, String>{},
        [
          [2, 2],
        ],
      ),
    ]);
    final both = Uint8List.fromList([...roads, ...places]);
    expect(MvtTile.decode(both).layers.keys, ['roads', 'places']);
    final asked = <String>[];
    final some = MvtTile.decode(
      both,
      wants: (name) {
        asked.add(name);
        return name == 'places';
      },
    );
    expect(asked, ['roads', 'places']);
    expect(some.layers.keys, ['places']);
    expect(some.layers['places']!.features, hasLength(1));
  });
}
