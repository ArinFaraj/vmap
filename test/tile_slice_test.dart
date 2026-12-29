import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/tiles/geojson.dart';
import 'package:vmap/src/tiles/mvt.dart';
import 'package:vmap/src/tiles/tile_id.dart';
import 'package:vmap/src/tiles/tile_slice.dart';

List<List<double>> _rings(TileFeature f) {
  final sink = GeometrySink();
  f.readGeometry(sink);
  return [
    for (var r = 0; r < sink.ringCount; r++)
      [
        for (var i = sink.ringStart(r) * 2; i < sink.ringEnd(r) * 2; i++)
          sink.coords[i],
      ],
  ];
}

void main() {
  test('a deeper tile is cut from its ancestor with a buffer', () {
    final parent = GeoJsonTiles({
      'type': 'FeatureCollection',
      'features': [
        {
          'type': 'Feature',
          'properties': {'name': 'road'},
          'geometry': {
            'type': 'LineString',
            'coordinates': [
              [-170.0, 10.0],
              [170.0, 10.0],
            ],
          },
        },
      ],
    }).tile(0, 0, 0);
    final sliced = sliceLayers(
      parent,
      const TileId(0, 0, 0),
      const TileId(2, 1, 1),
    );
    final feature = sliced.single.features.single;
    expect(feature.allTags(sliced.single)['name'], 'road');
    final [line] = _rings(feature);
    // Clipped 128 units past the child tile's left and right edges.
    expect(line.first, -128);
    expect(line[line.length - 2], 4096 + 128);
  });

  test('a feature outside the deeper tile and its buffer is left out', () {
    final parent = GeoJsonTiles({
      'type': 'Point',
      'coordinates': [-170.0, 80.0],
    }).tile(0, 0, 0);
    expect(
      sliceLayers(
        parent,
        const TileId(0, 0, 0),
        const TileId(2, 3, 3),
      ).expand((layer) => layer.features),
      isEmpty,
    );
  });

  test('a polygon is cut at the edge, and kept whole inside it', () {
    Map<String, Object?> square(double west, double east) => {
      'type': 'Feature',
      'properties': <String, Object?>{},
      'geometry': {
        'type': 'Polygon',
        'coordinates': [
          [
            [west, 10.0],
            [east, 10.0],
            [east, 40.0],
            [west, 40.0],
            [west, 10.0],
          ],
        ],
      },
    };
    final parent = GeoJsonTiles({
      'type': 'FeatureCollection',
      'features': [square(-80, -10), square(-170, -10), square(100, 170)],
    }).tile(0, 0, 0);
    final sliced = sliceLayers(
      parent,
      const TileId(0, 0, 0),
      const TileId(2, 1, 1),
    );
    final [whole, cut] = sliced.single.features;
    final [inside] = _rings(whole);
    final [edge] = _rings(cut);
    expect(inside, hasLength(10));
    expect(edge, hasLength(8));
    double west(List<double> ring) =>
        [for (var i = 0; i < ring.length; i += 2) ring[i]].reduce(math.min);
    expect(west(inside), greaterThan(0));
    expect(west(edge), -128);
  });
}
