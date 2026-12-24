import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/style/style_model.dart';
import 'package:vmap/src/tiles/built_tile.dart';
import 'package:vmap/src/tiles/extrusion.dart';
import 'package:vmap/src/tiles/geojson.dart';
import 'package:vmap/src/tiles/gpu_geometry.dart';
import 'package:vmap/src/tiles/protocol.dart';
import 'package:vmap/src/tiles/tile_builder.dart';
import 'package:vmap/src/tiles/tile_id.dart';
import 'package:vmap/src/tiles/tiles.dart';
import 'package:vmap/src/style/expr.dart';

final _sheet = StyleSheet.compile({
  'version': 8,
  'sources': {
    'mine': {
      'type': 'geojson',
      'data': {
        'type': 'Feature',
        'properties': {'name': 'Hall'},
        'geometry': {
          'type': 'Polygon',
          'coordinates': [
            [
              [-10.0, -10.0],
              [-10.0, 10.0],
              [10.0, 10.0],
              [10.0, -10.0],
              [-10.0, -10.0],
            ],
          ],
        },
      },
    },
  },
  'layers': [
    {'id': 'ground', 'type': 'fill', 'source': 'mine'},
    {
      'id': 'buildings',
      'type': 'fill-extrusion',
      'source': 'mine',
      'paint': {'fill-extrusion-height': 10},
    },
    {
      'id': 'names',
      'type': 'symbol',
      'source': 'mine',
      'layout': {'text-field': '{name}'},
    },
  ],
});

BuiltTile _build(TileParts parts) => TileBuilder(_sheet, gpu: true).buildLayers(
  GeoJsonTiles((_sheet.sources[0] as GeoJsonSource).data).tile(0, 0, 0),
  0,
  parts: parts,
);

void main() {
  test('the parts of a tile add up to the whole', () {
    final whole = _build(TileParts.whole);
    final ground = _build(TileParts.ground);
    final buildings = _build(TileParts.buildings);
    final labels = _build(TileParts.labels);

    expect(ground.extrusions, isEmpty);
    expect(ground.gpu!.vertices, whole.gpu!.vertices);
    expect(ground.labels, hasLength(whole.labels.length));
    expect(buildings.gpu, isNull);
    expect(buildings.labels, isEmpty);
    expect(
      buildings.extrusions.single.vertices,
      whole.extrusions.single.vertices,
    );
    expect(labels.gpu, isNull);
    expect(labels.extrusions, isEmpty);
    expect(labels.labels, hasLength(whole.labels.length));
  });

  test('a worker is told which parts to build and says what is left out', () {
    for (final parts in TileParts.values) {
      final asked = WorkerRequest.fromWire(
        BuildTile(1, const TileId(3, 1, 2), maxZoom: 14, parts: parts).toWire(),
      );
      expect((asked as BuildTile).parts, parts);
    }
    final sent = BuiltTile(const [], const [])..lacksBuildings = true;
    expect(BuiltTile.fromMessage(sent.toMessage()).lacksBuildings, isTrue);
  });

  test(
    'a tile sent ahead of its names counts as unlabelled until they come',
    () {
      final sent = BuiltTile(const [], const [])..labelsFollow = true;
      expect(BuiltTile.fromMessage(sent.toMessage()).labelsFollow, isTrue);

      final tile = LoadedTile(const TileId(0, 0, 0), sent, _sheet);
      expect(tile.labelsFollow, isTrue);
      final names = _build(TileParts.labels).labels;
      tile.replaceLabels(names);
      expect(tile.labelsFollow, isFalse);
      expect(tile.labels, hasLength(names.length));
    },
  );

  test('a tile takes the buildings it came without, and lets them go', () {
    final tile = LoadedTile(
      const TileId(0, 0, 0),
      _build(TileParts.ground)..lacksBuildings = true,
      _sheet,
    );
    expect(tile.lacksBuildings, isTrue);
    tile.raise(_build(TileParts.buildings).extrusions);
    expect(tile.lacksBuildings, isFalse);
    expect(tile.raising, isTrue);
    expect(tile.extrusions, isEmpty);
  });

  test('buildings of many corners are drawn in pieces of 16 bit indices', () {
    final builder = ExtrusionBuilder(0);
    for (var i = 0; i < 20000; i++) {
      final x = (i % 200) * 20.0, y = (i ~/ 200) * 20.0;
      builder.add(
        Float64List.fromList([x, y, x + 9, y, x + 9, y + 9, x, y + 9, x, y]),
        [0],
        [5],
        10,
        0,
        Rgba.black,
      );
    }
    final built = builder.finish()!;
    final pieces = built.pieces;
    expect(built.indexSize, 2);
    expect(pieces.length ~/ 3, greaterThan(1));
    var next = 0;
    for (var p = 0; p < pieces.length; p += 3) {
      final [first, from, count] = pieces.sublist(p, p + 3);
      expect(from, next);
      next += count;
      for (var i = from; i < from + count; i++) {
        final index = built.indices[i];
        expect(index, lessThan(GpuGeometry.shortVertices));
        expect(first + index, lessThan(built.vertexCount));
      }
    }
    expect(next, built.indexCount);
    expect(built.indexCount, 20000 * 30);
  });
}
