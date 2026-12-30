import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/style/style_model.dart';
import 'package:vmap/src/tiles/gpu_stream.dart';
import 'package:vmap/src/tiles/tile_shapes.dart';

/// A regular polygon of [corners], drawn as a fill with [paint].
GpuStream _round(Map<String, Object?> paint, int corners) {
  final sheet = StyleSheet.compile({
    'version': 8,
    'sources': {
      'mine': {
        'type': 'geojson',
        'data': {'type': 'FeatureCollection', 'features': <Object>[]},
      },
    },
    'layers': [
      {'id': 'area', 'type': 'fill', 'source': 'mine', 'paint': paint},
    ],
  });
  final ring = Float64List.fromList([
    for (var i = 0; i < corners; i++) ...[
      1000 + 900 * math.cos(2 * math.pi * i / corners),
      1000 + 900 * math.sin(2 * math.pi * i / corners),
    ],
  ]);
  return GpuStream.build(sheet, [
    TileShapes(sheet.layers.single.bucket, null)
      ..addPolygon(ring, 0, corners, const []),
  ])!;
}

void main() {
  const many = GpuStream.joinedEdges + 1;

  test('a fill of many edges gives each to a line of its outline once', () {
    final outlined = _round({'fill-color': '#f00'}, many);
    expect(outlined.outlines, [0, 0, (many - 2) * 3, many * 2]);
    expect(outlined.vertexBytes, many * 8);
    expect(outlined.indices.sublist((many - 2) * 3), [
      for (var i = 0; i < many; i++) ...[i, (i + 1) % many],
    ]);
  });

  test('a fill of few edges has them as quads after its triangles', () {
    final outlined = _round({'fill-color': '#f00'}, 4);
    expect(outlined.outlines, isEmpty);
    expect(outlined.segments, [0, 2 * 3 + 4 * 6, 0, 0, GpuStream.strokes]);
    expect(outlined.layerFirst, [0, 2 * 3 + 4 * 6]);
    double code(int vertex) =>
        (outlined.vertices[vertex * 3 + 1] / (1 << 17)).floorToDouble();
    double place(int vertex) => outlined.vertices[vertex * 3 + 1] % (1 << 17);
    expect([for (var v = 0; v < 4; v++) code(v)], [0, 0, 0, 0]);
    for (var edge = 0; edge < 4; edge++) {
      final first = 4 + edge * 4;
      expect([for (var v = 0; v < 4; v++) code(first + v)], [7, 14, 7, 14]);
      expect(place(first), place(edge));
      expect(place(first + 1), place(edge));
      expect(place(first + 2), place((edge + 1) % 4));
    }
  });

  test('a fill without antialiasing has no edges', () {
    final plain = _round({'fill-antialias': false}, 4);
    expect(plain.outlines, isEmpty);
    expect(plain.indices, hasLength(6));
  });
}
