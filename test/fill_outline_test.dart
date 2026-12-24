import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/style/style_model.dart';
import 'package:vmap/src/tiles/gpu_stream.dart';
import 'package:vmap/src/tiles/tile_shapes.dart';

GpuStream _square(Map<String, Object?> paint) {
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
  final square = Float64List.fromList([0, 0, 10, 0, 10, 10, 0, 10]);
  return GpuStream.build(sheet, [
    TileShapes(sheet.layers.single.bucket, null)
      ..addPolygon(square, 0, 4, const []),
  ])!;
}

void main() {
  test('a fill kept for an outline gives each ring edge once', () {
    final outlined = _square({'fill-color': '#f00'});
    expect(outlined.outlines, [0, 0, 6, 8]);
    expect(outlined.indices.sublist(6), [0, 1, 1, 2, 2, 3, 3, 0]);
    final plain = _square({'fill-antialias': false});
    expect(plain.outlines, isEmpty);
    expect(plain.indices, hasLength(6));
  });
}
