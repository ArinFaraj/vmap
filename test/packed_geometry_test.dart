import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/style/expr.dart';
import 'package:vmap/src/style/style_model.dart';
import 'package:vmap/src/tiles/built_tile.dart';
import 'package:vmap/src/tiles/extrusion.dart';
import 'package:vmap/src/tiles/gpu_geometry.dart';
import 'package:vmap/src/tiles/gpu_stream.dart';
import 'package:vmap/src/tiles/tessellate.dart';

const _codes = GpuGeometry.positionCodes;

double _place(double word) => GpuGeometry.unpackPosition(word.toInt() % _codes);

StyleSheet _sheet(List<Map<String, Object?>> layers) => StyleSheet.compile({
  'version': 8,
  'sources': {
    'mine': {
      'type': 'geojson',
      'data': {'type': 'FeatureCollection', 'features': <Object>[]},
    },
  },
  'layers': [
    for (final (i, l) in layers.indexed) {'id': '$i', 'source': 'mine', ...l},
  ],
});

BuiltMesh _line(StyleSheet sheet, int layer) {
  final bucket = sheet.buckets[sheet.layers[layer].bucket];
  final mesher = LineMesher(distances: bucket.dashed, offsets: bucket.offset)
    ..addLine(
      Float64List.fromList([0, 0, 100, 0, 200, 50]),
      0,
      3,
      0,
      shareBefore: bucket.metered ? 0 : null,
      sharePer: bucket.metered ? 1 / 300 : 0,
    );
  return BuiltMesh(sheet.layers[layer].bucket, mesher.finish().single);
}

/// A fill of [n] triangles, each with three vertices of its own, [at] tile
/// units down.
BuiltMesh _fill(StyleSheet sheet, int n, double at) {
  final positions = Float32List(n * 6);
  for (var t = 0; t < n; t++) {
    final x = (t % 4000).toDouble();
    positions.setAll(t * 6, [x, at, x + 1, at, x, at + 1]);
  }
  return BuiltMesh(
    sheet.layers.single.bucket,
    MeshChunk(
      positions,
      null,
      Uint16List.fromList(List.generate(n * 3, (i) => i)),
    ),
  );
}

/// The places [stream]'s indices name, in the order they are drawn.
List<(double, double)> _drawn(GpuStream stream) {
  final floats = stream.stride ~/ 4;
  return [
    for (var s = 0; s < stream.segments.length; s += GpuStream.segmentLength)
      for (
        var i = stream.segments[s];
        i < stream.segments[s] + stream.segments[s + 1];
        i++
      )
        () {
          final at = (stream.segments[s + 3] + stream.indices[i]) * floats;
          return (_place(stream.vertices[at]), _place(stream.vertices[at + 1]));
        }(),
  ];
}

void main() {
  test('a place on the grid of eighths of a tile unit stays exact', () {
    for (final v in [-8191.875, -128.0, 0.0, 0.5, 0.125, 4096.0, 8191.75]) {
      expect(GpuGeometry.unpackPosition(GpuGeometry.packPosition(v)), v);
    }
  });

  test('a place out of reach is cut to two tiles away, never to a pole', () {
    for (final (v, cut) in [(-1e6, -8191.875), (1e6, 8191.75)]) {
      expect(GpuGeometry.unpackPosition(GpuGeometry.packPosition(v)), cut);
    }
    expect(GpuGeometry.packPosition(-1e6), greaterThan(GpuStream.northPole));
    expect(GpuGeometry.packPosition(1e6), lessThan(GpuStream.southPole));
  });

  test("a fill's vertices at the poles have codes of their own", () {
    final sheet = _sheet([
      {'type': 'fill'},
    ]);
    final stream = GpuStream.build(sheet, [
      BuiltMesh(
        sheet.layers.single.bucket,
        MeshChunk(
          Float32List.fromList([
            0, 0, 1, FillMesher.northPole, 2, FillMesher.southPole, //
          ]),
          null,
          Uint16List.fromList([0, 1, 2]),
        ),
      ),
    ])!;
    expect(stream.vertices[5], GpuStream.northPole);
    expect(stream.vertices[9], GpuStream.southPole);
  });

  test('more vertices than 16 bits name are drawn in several segments', () {
    final sheet = _sheet([
      {'type': 'fill'},
    ]);
    final stream = GpuStream.build(sheet, [
      for (var i = 0; i < 6; i++) _fill(sheet, 5000, i * 10),
    ])!;
    expect(stream.segments.length, 2 * GpuStream.segmentLength);
    final drawn = _drawn(stream);
    expect(drawn, hasLength(6 * 15000));
    for (var i = 0; i < 6; i++) {
      expect(drawn[i * 15000], (0, i * 10));
      expect(drawn[i * 15000 + 14999], (999, i * 10 + 1));
    }
    expect(stream.indices.reduce(math.max), lessThan(GpuGeometry.maxVertices));
  });

  test('a mesh of more circles than one draw names is split', () {
    final sheet = _sheet([
      {'type': 'circle'},
    ]);
    const n = 20000;
    final stream = GpuStream.build(sheet, [
      BuiltMesh(
        sheet.layers.single.bucket,
        MeshChunk(
          Float32List.fromList([
            for (var i = 0; i < n; i++) ...[
              (i % 4096).toDouble(),
              (i ~/ 4096).toDouble(),
            ],
          ]),
          null,
          Uint16List(0),
        ),
      ),
    ])!;
    expect(stream.segments.length, 2 * GpuStream.segmentLength);
    expect(stream.slots, hasLength(2));
    final drawn = _drawn(stream);
    expect(drawn, hasLength(n * 6));
    for (var i = 0; i < n; i++) {
      expect(drawn[i * 6 + 5], (i % 4096, i ~/ 4096));
    }
  });

  test('only a line with an offset and a distance takes a fifth float', () {
    final sheet = _sheet([
      {
        'type': 'line',
        'paint': {'line-offset': 4},
      },
      {
        'type': 'line',
        'paint': {
          'line-offset': 4,
          'line-dasharray': [2, 1],
        },
      },
    ]);
    final offset = GpuStream.build(sheet, [_line(sheet, 0)])!;
    expect(offset.wide, isFalse);
    expect(offset.stride, 16);
    expect(offset.vertices[1] ~/ _codes, greaterThanOrEqualTo(49));
    final both = GpuStream.build(sheet, [_line(sheet, 0), _line(sheet, 1)])!;
    expect(both.wide, isTrue);
    expect(both.stride, 20);
    expect(both.vertexBytes % 20, 0);
    for (var v = 0; v < both.vertices.length; v += 5) {
      expect(both.vertices[v + 1] ~/ _codes, lessThan(49));
    }
    expect(both.vertices[4], offset.vertices[3]);
    expect(GpuStream.fromMessage(both.toMessage()).wide, isTrue);
  });

  group('buildings', () {
    const floats = BuiltExtrusion.floatsPerVertex;

    ExtrusionBuilder houses(int n, {String? pattern}) {
      final builder = ExtrusionBuilder(0);
      for (var i = 0; i < n; i++) {
        final x = (i % 400) * 10.0, y = (i ~/ 400) * 10.0;
        builder.add(
          Float64List.fromList([
            x, y, x + 8, y, x + 8, y + 8, x, y + 8, x, y, //
          ]),
          [0],
          [5],
          12.34,
          0,
          const Rgba(1, 0.5, 0, 1),
          pattern: pattern,
        );
      }
      return builder;
    }

    double area(BuiltExtrusion b) {
      var sum = 0.0;
      for (var p = 0; p < b.parts.length; p += BuiltExtrusion.partLength) {
        for (var i = b.parts[p]; i < b.parts[p] + b.parts[p + 1]; i += 3) {
          final at = [
            for (var k = 0; k < 3; k++)
              (b.parts[p + 2] + b.indices[i + k]) * floats,
          ];
          if (at.any((o) => b.vertices[o + 5] != 2047 + 2047 * 4096)) continue;
          final [ax, bx, cx] = [for (final o in at) _place(b.vertices[o])];
          final [ay, by, cy] = [for (final o in at) _place(b.vertices[o + 1])];
          sum += ((bx - ax) * (cy - ay) - (by - ay) * (cx - ax)).abs() / 2;
        }
      }
      return sum;
    }

    test('a vertex takes 24 bytes and keeps what it was given', () {
      final b = houses(1).finish()!;
      expect(b.vertexBytes, 20 * 24);
      expect(b.parts, [0, 30, 0]);
      final roof = b.vertices.sublist(16 * floats, 17 * floats);
      expect(roof[2], closeTo(12.34, 1e-5));
      expect(roof[3], 255 + 128 * 256);
      expect(roof[4], (4 / 2 + 1024) * 4097);
      expect(roof[5], 2047 + 2047 * 4096);
      expect(roof[1] ~/ _codes, 0);
    });

    test('a patterned one keeps its way round where the colour was', () {
      final b = houses(1, pattern: 'bricks').finish()!;
      expect(b.vertices[1] ~/ _codes, 1);
      expect(
        {for (var v = 0; v < 16; v++) b.vertices[v * floats + 3]},
        {0, 8, 16, 24, 32},
      );
    });

    for (final cells in [0, 128]) {
      test('more than 16 bits name are drawn in parts, $cells cells', () {
        const n = 7000;
        final b = houses(n).finish(cells: cells)!;
        expect(b.parts.length, greaterThan(BuiltExtrusion.partLength));
        expect(b.indices.reduce(math.max), lessThan(GpuGeometry.maxVertices));
        expect(area(b), closeTo(n * 64, 1));
        final back = BuiltExtrusion.fromMessage(b.toMessage());
        expect(back.parts, b.parts);
        expect(back.indices, b.indices);
      });
    }
  });
}
