import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/tiles/gpu_geometry.dart';
import 'package:vmap/src/tiles/gpu_stream.dart';
import 'package:vmap/src/style/style_model.dart';
import 'package:vmap/src/tiles/tessellate.dart';
import 'package:vmap/src/tiles/tile_shapes.dart';

void main() {
  final sheet = StyleSheet.compile({
    'version': 8,
    'sources': {
      'mine': {
        'type': 'geojson',
        'data': {'type': 'FeatureCollection', 'features': <Object>[]},
      },
    },
    'layers': [
      {
        'id': 'plain',
        'type': 'line',
        'source': 'mine',
        'paint': {'line-color': '#f00'},
      },
      {
        'id': 'patterned',
        'type': 'line',
        'source': 'mine',
        'paint': {'line-pattern': 'dots'},
      },
      {
        'id': 'gradient',
        'type': 'line',
        'source': 'mine',
        'paint': {
          'line-gradient': [
            'interpolate',
            ['linear'],
            ['line-progress'],
            0,
            '#000',
            1,
            '#fff',
          ],
        },
      },
    ],
  });

  TileShapes mesh(int layer) {
    final bucket = sheet.buckets[sheet.layers[layer].bucket];
    return TileShapes(sheet.layers[layer].bucket, null)..addLine(
      Float64List.fromList([0, 0, 100, 0, 200, 50]),
      0,
      3,
      0,
      cap: LineCap.butt,
      shareBefore: bucket.metered ? 0 : null,
      sharePer: bucket.metered ? 1 / 300 : 0,
    );
  }

  /// Each vertex of [layer]'s geometry as its kind, where it sits across
  /// the line, a [LineMesher] edge, and its distance along it.
  List<(int, int, double)> vertices(GpuStream stream, int layer) {
    final from = stream.layerFirst[layer], to = stream.layerFirst[layer + 1];
    final segments = stream.segments;
    var s = 0;
    while (segments[s] + segments[s + 1] <= from) {
      s += GpuStream.segmentLength;
    }
    final area = segments[s + 4];
    final first = stream.starts[area] ~/ 4, floats = stream.strideOf(area) ~/ 4;
    final seen = stream.indices.sublist(from, to).toSet();
    return [
      for (final v in seen)
        () {
          final at = first + v * floats;
          final code = stream.vertices[at + 1] ~/ GpuGeometry.positionCodes;
          return (
            code % 7,
            code ~/ 7,
            floats > 3 ? stream.vertices[at + 3] : 0.0,
          );
        }(),
    ];
  }

  test('patterned and gradient lines go to the GPU as kinds of their own', () {
    final stream = GpuStream.build(sheet, [mesh(0), mesh(1), mesh(2)])!;
    expect(vertices(stream, 0).map((v) => v.$1).toSet(), {GpuStream.line});
    expect(vertices(stream, 1).map((v) => v.$1).toSet(), {
      GpuStream.patternedLine,
    });
    expect(vertices(stream, 2).map((v) => v.$1).toSet(), {
      GpuStream.gradientLine,
    });
  });

  test('a line carries where each vertex sits across it', () {
    final stream = GpuStream.build(sheet, [mesh(1)])!;
    final across = vertices(stream, 1).map((v) => v.$2).toSet();
    expect(across, containsAll([LineMesher.edgeLeft, LineMesher.edgeRight]));
    final plain = GpuStream.build(sheet, [mesh(0)])!;
    expect(vertices(plain, 0).map((v) => v.$2).toSet(), {
      LineMesher.edgeLeft,
      LineMesher.edgeRight,
      LineMesher.edgeLeftAhead,
      LineMesher.edgeLeftBehind,
      LineMesher.edgeRightAhead,
      LineMesher.edgeRightBehind,
    });
  });

  test('the packed numbers stay exact floats', () {
    final stream = GpuStream.build(sheet, [mesh(1), mesh(2)])!;
    for (var v = 0; v < stream.vertices.length; v += 4) {
      for (var k = 0; k < 3; k++) {
        expect(stream.vertices[v + k], lessThan(1 << 24));
        expect(stream.vertices[v + k] % 1, 0);
      }
    }
  });

  test('a gradient line runs from nought to the progress span', () {
    final stream = GpuStream.build(sheet, [mesh(2)])!;
    final along = vertices(stream, 2).map((v) => v.$3);
    expect(along.reduce((a, b) => a < b ? a : b), 0);
    expect(
      along.reduce((a, b) => a > b ? a : b),
      closeTo(GpuStream.progressSpan * (100 + 111.8) / 300, 1),
    );
  });

  test('fills cut for the globe hold each corner once', () {
    final fills = StyleSheet.compile({
      'version': 8,
      'sources': {
        'mine': {
          'type': 'geojson',
          'data': {'type': 'FeatureCollection', 'features': <Object>[]},
        },
      },
      'layers': [
        {
          'id': 'land',
          'type': 'fill',
          'source': 'mine',
          'paint': {'fill-color': '#0f0', 'fill-antialias': false},
        },
      ],
    });
    const points = 400;
    final ring = Float64List(points * 2 + 2);
    for (var i = 0; i <= points; i++) {
      final turn = i % points / points * 2 * math.pi;
      final radius = i.isEven ? 1900 : 1500;
      ring[i * 2] = 2048 + radius * math.cos(turn);
      ring[i * 2 + 1] = 2048 + radius * math.sin(turn);
    }
    GpuStream build(int cells) => GpuStream.build(fills, [
      TileShapes(fills.layers.first.bucket, null)
        ..addPolygon(ring, 0, points + 1, const []),
    ], fillCells: cells)!;
    double area(GpuStream stream) {
      final v = stream.vertices, order = stream.indices;
      double at(int i, int part) => GpuGeometry.unpackPosition(
        v[order[i] * 2 + part].toInt() % GpuGeometry.positionCodes,
      );
      var sum = 0.0;
      for (var i = 0; i < order.length; i += 3) {
        sum +=
            ((at(i + 1, 0) - at(i, 0)) * (at(i + 2, 1) - at(i, 1)) -
                    (at(i + 2, 0) - at(i, 0)) * (at(i + 1, 1) - at(i, 1)))
                .abs() /
            2;
      }
      return sum;
    }

    final whole = area(build(0));
    for (final cells in [2, 16]) {
      final cut = build(cells);
      final places = {
        for (var o = 0; o < cut.vertices.length; o += 2)
          (cut.vertices[o], cut.vertices[o + 1]),
      };
      expect(places.length, cut.vertices.length ~/ 2);
      expect(area(cut), closeTo(whole, whole * 1e-3));
    }
    expect(build(2).vertices.length ~/ 2, lessThan(points * 1.5));
  });
}
