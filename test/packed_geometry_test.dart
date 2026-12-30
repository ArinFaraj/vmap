import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/style/expr.dart';
import 'package:vmap/src/style/style_model.dart';
import 'package:vmap/src/tiles/extrusion.dart';
import 'package:vmap/src/tiles/gpu_geometry.dart';
import 'package:vmap/src/tiles/gpu_stream.dart';
import 'package:vmap/src/tiles/tile_shapes.dart';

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

TileShapes _line(StyleSheet sheet, int layer) {
  final bucket = sheet.buckets[sheet.layers[layer].bucket];
  return TileShapes(sheet.layers[layer].bucket, null)..addLine(
    Float64List.fromList([0, 0, 100, 0, 200, 50]),
    0,
    3,
    0,
    shareBefore: bucket.metered ? 0 : null,
    sharePer: bucket.metered ? 1 / 300 : 0,
  );
}

/// A fill of [n] triangles [at] tile units down.
TileShapes _fill(StyleSheet sheet, int n, double at) {
  final shapes = TileShapes(sheet.layers.first.bucket, null);
  for (var t = 0; t < n; t++) {
    final x = (t % 4000).toDouble();
    final corners = Float64List.fromList([x, at, x + 1, at, x, at + 1]);
    shapes.addPolygon(corners, 0, 3, const []);
  }
  return shapes;
}

/// The places [stream]'s indices name, in the order they are drawn.
List<(double, double)> _drawn(GpuStream stream, [int from = 0, int? to]) {
  return [
    for (final (i, _) in _drawnBy(
      stream,
    ).skip(from).take((to ?? 1 << 30) - from))
      (_place(stream.vertices[i]), _place(stream.vertices[i + 1])),
  ];
}

/// The vertex index [at] of [stream] names, counted from its page's first.
int _vertex(GpuStream stream, int at) {
  final pages = stream.pages;
  var first = 0;
  for (var p = 0; p < pages.length && pages[p] <= at; p += 2) {
    first = pages[p + 1];
  }
  return first + stream.indices[at];
}

/// Where the vertices [stream]'s segments draw start among its floats, each
/// with the style layer its slot paints.
Iterable<(int, int)> _drawnBy(GpuStream stream) sync* {
  final segments = stream.segments;
  for (var s = 0; s < segments.length; s += GpuStream.segmentLength) {
    final area = segments[s + 4];
    final first = stream.starts[area] ~/ 4, floats = stream.strideOf(area) ~/ 4;
    for (var n = 0; n < segments[s + 1]; n++) {
      final i = first + _vertex(stream, segments[s + 3] + n) * floats;
      final slot = stream.vertices[i] ~/ _codes;
      yield (i, stream.slots[segments[s + 2] + slot].$1);
    }
  }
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
      {
        'type': 'fill',
        'paint': {'fill-antialias': false},
      },
    ]);
    final corners = Float64List.fromList([
      0, 0, 4096, 0, 4096, 4096, 0, 4096, //
    ]);
    final stream = GpuStream.build(
      sheet,
      [
        TileShapes(sheet.layers.single.bucket, null)
          ..addPolygon(corners, 0, 4, const []),
      ],
      north: true,
      south: true,
    )!;
    expect(stream.vertices, hasLength(6 * 2));
    expect(
      {stream.vertices[4 * 2 + 1], stream.vertices[5 * 2 + 1]},
      {GpuStream.northPole, GpuStream.southPole},
    );
  });

  test('a stream of more vertices than 16 bits tell apart has pages', () {
    final sheet = _sheet([
      {'type': 'fill'},
    ]);
    final most = GpuStream.build(sheet, [_fill(sheet, 21845, 0)])!;
    expect(most.vertexBytes, GpuGeometry.shortVertices * 8);
    expect(most.indices, isA<Uint16List>());
    expect(most.indexSize, 2);
    expect(most.pages, isEmpty);
    expect(most.indices.reduce(math.max), GpuGeometry.shortVertices - 1);

    final more = GpuStream.build(sheet, [_fill(sheet, 21846, 0)])!;
    expect(more.indices, isA<Uint16List>());
    // The outlines go through the vertices once more.
    expect(more.pages, [0, 0, 65535, 65535, 65538, 0, 196608, 65535]);
    expect(_drawnBy(more).map((d) => d.$1).toSet(), hasLength(65538));
    final back = GpuStream.fromMessage(more.toMessage());
    expect(back.indexSize, 2);
    expect(back.indices, more.indices);
    expect(back.pages, more.pages);
  });

  test('indices that jump about stay 32 bit', () {
    const far = GpuGeometry.shortVertices;
    final near = Uint32List.fromList([0, 1, far - 1, 5, 6, far + 4]);
    final (short, pages) = GpuGeometry.paged(near, 6)!;
    expect(pages, [0, 0, 3, 5]);
    expect(short, [0, 1, far - 1, 0, 1, far - 1]);
    expect(GpuGeometry.paged(Uint32List.fromList([0, 1, far]), 3), isNull);
    final torn = Uint32List.fromList([
      for (var i = 0; i < 9000; i++) ...[
        for (var k = 0; k < 3; k++) (i.isEven ? 0 : far + 1) + k,
      ],
    ]);
    expect(GpuGeometry.paged(torn, torn.length), isNull);
  });

  test('a stream of any size is one draw', () {
    final sheet = _sheet([
      {'type': 'fill'},
    ]);
    final stream = GpuStream.build(sheet, [
      for (var i = 0; i < 6; i++) _fill(sheet, 5000, i * 10),
    ])!;
    expect(stream.segments, [0, 6 * 15000, 0, 0, GpuStream.places]);
    final drawn = _drawn(stream, 0, 6 * 15000);
    for (var i = 0; i < 6; i++) {
      expect(drawn[i * 15000].$2, i * 10);
      expect(drawn[i * 15000 + 14999].$1, inInclusiveRange(999, 1000));
    }
  });

  test('so is a stream of many circles', () {
    final sheet = _sheet([
      {'type': 'circle'},
    ]);
    const n = 20000;
    final circles = TileShapes(sheet.layers.single.bucket, null);
    for (var i = 0; i < n; i++) {
      circles.addPoint((i % 4096).toDouble(), (i ~/ 4096).toDouble());
    }
    final stream = GpuStream.build(sheet, [circles])!;
    expect(stream.segments, [0, n * 6, 0, 0, GpuStream.whole]);
    expect(stream.slots, hasLength(1));
    final drawn = _drawn(stream);
    for (var i = 0; i < n; i++) {
      expect(drawn[i * 6 + 5], (i % 4096, i ~/ 4096));
    }
  });

  test('two layers of the same shapes draw the same places', () {
    final sheet = _sheet([
      {
        'type': 'fill',
        'paint': {'fill-color': '#f00'},
      },
      {
        'type': 'fill',
        'paint': {'fill-pattern': 'dots'},
      },
      {
        'type': 'fill',
        'paint': {'fill-color': '#00f', 'fill-antialias': false},
      },
    ]);
    expect(sheet.buckets, hasLength(1));
    final stream = GpuStream.build(sheet, [_fill(sheet, 9000, 5)])!;
    final first = stream.layerFirst;
    final layers = [
      for (var p = 0; p < 3; p++) _drawn(stream, first[p], first[p + 1]),
    ];
    expect(layers[0], hasLength(27000));
    expect(layers[1], layers[0]);
    expect(layers[2], layers[0]);
    for (final (p, kind) in [
      GpuStream.fill,
      GpuStream.patterned,
      GpuStream.fill,
    ].indexed) {
      final (i, layer) = _drawnBy(stream).elementAt(first[p]);
      expect(layer, p);
      expect(stream.vertices[i + 1] ~/ _codes, kind);
    }
  });

  group('roads and their casings', () {
    // The first two take the same features, in filters that differ in words.
    final sheet = _sheet([
      for (final filter in [
        ['==', 'class', 'a'],
        ['==', 'class', 'b'],
        [
          '==',
          ['get', 'class'],
          'a',
        ],
        ['==', 'class', 'b'],
      ])
        {'type': 'line', 'filter': filter},
      {
        'type': 'line',
        'filter': ['==', 'class', 'c'],
      },
    ]);

    TileShapes roads(int layer, int n, double at) {
      final shapes = TileShapes(sheet.layers[layer].bucket, null);
      for (var i = 0; i < n; i++) {
        final x = (i % 4000).toDouble();
        final line = Float64List.fromList([x, at, x + 9, at + 9, x, at + 20]);
        shapes.addLine(line, 0, 3, 0);
      }
      return shapes;
    }

    GpuStream build(int n) => GpuStream.build(sheet, [
      roads(0, n, 10),
      roads(1, n, 50),
      roads(2, n, 10),
      roads(4, 5, 90),
    ])!;

    void same(GpuStream stream) {
      final first = stream.layerFirst;
      expect(sheet.layers[1].bucket, sheet.layers[3].bucket);
      expect(sheet.layers[0].bucket, isNot(sheet.layers[2].bucket));
      final drawn = _drawnBy(stream).toList();
      expect(drawn, hasLength(first.last));
      for (var p = 0; p < 5; p++) {
        expect(first[p + 1], greaterThan(first[p]));
        expect(drawn.sublist(first[p], first[p + 1]).map((d) => d.$2).toSet(), {
          p,
        });
      }
      for (final (casing, road) in [(0, 2), (1, 3)]) {
        expect(
          _drawn(stream, first[road], first[road + 1]),
          _drawn(stream, first[casing], first[casing + 1]),
        );
      }
    }

    test('are held once and drawn twice when they are many', () {
      final stream = build(2000);
      same(stream);
      final one = stream.layerFirst[2];
      expect(stream.indexCount, stream.layerFirst.last - one);
      expect(stream.segments, hasLength(3 * GpuStream.segmentLength));
      final again = stream.segments.sublist(GpuStream.segmentLength);
      expect([again[0], again[1], again[3]], [one, one, 0]);
      same(GpuStream.fromMessage(stream.toMessage()));
    });

    test('are copied into one draw when they are few', () {
      final stream = build(20);
      same(stream);
      expect(stream.indexCount, stream.layerFirst.last);
      expect(stream.segments, hasLength(GpuStream.segmentLength));
    });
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
    expect(offset.strideOf(GpuStream.whole), 16);
    expect(offset.vertices[1] ~/ _codes, greaterThanOrEqualTo(63));
    final both = GpuStream.build(sheet, [_line(sheet, 0), _line(sheet, 1)])!;
    expect(both.wide, isTrue);
    expect(both.strideOf(GpuStream.whole), 20);
    expect(both.vertexBytes % 20, 0);
    for (var v = 0; v < both.vertices.length; v += 5) {
      expect(both.vertices[v + 1] ~/ _codes, lessThan(63));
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

    /// The way vertex [v] faces, as the shader unpacks it.
    int turn(BuiltExtrusion b, int v) {
      final row = b.vertices[v * floats + 1], rest = b.vertices[v * floats + 4];
      return row.abs() ~/ _codes + rest ~/ 4194304 * 128 + (row < 0 ? 512 : 0);
    }

    double area(BuiltExtrusion b) {
      var sum = 0.0, piece = 0;
      for (var i = 0; i < b.indexCount; i += 3) {
        if (i >= b.pieces[piece + 1] + b.pieces[piece + 2]) piece += 3;
        final at = [
          for (final v in b.indices.sublist(i, i + 3)) v + b.pieces[piece],
        ];
        if (at.any((v) => turn(b, v) != 0)) continue;
        final [ax, bx, cx] = [
          for (final v in at) _place(b.vertices[v * floats]),
        ];
        final [ay, by, cy] = [
          for (final v in at) _place(b.vertices[v * floats + 1].abs()),
        ];
        sum += ((bx - ax) * (cy - ay) - (by - ay) * (cx - ax)).abs() / 2;
      }
      return sum;
    }

    test('a vertex takes 20 bytes and keeps what it was given', () {
      final b = houses(1).finish()!;
      expect(b.vertexBytes, 20 * 20);
      expect(b.indexCount, 30);
      final roof = b.vertices.sublist(16 * floats, 17 * floats);
      expect(roof[2], closeTo(12.34, 1e-5));
      expect(roof[3], 255 + 128 * 256);
      expect(roof[4], (4 ~/ 4 + 512) * 2049);
      expect(turn(b, 16), 0);
    });

    test('a wall keeps the way it faces, exact along the axes', () {
      final b = houses(1).finish()!;
      expect(
        {for (var v = 0; v < 16; v++) turn(b, v)},
        {1, 1 + 255, 1 + 510, 1 + 765},
      );
      for (var v = 0; v < 16; v += 4) {
        double at(int v, int k) => _place(b.vertices[v * floats + k].abs());
        final angle = (turn(b, v) - 1) / BuiltExtrusion.turns * 2 * math.pi;
        final along = (at(v + 1, 0) - at(v, 0), at(v + 1, 1) - at(v, 1));
        expect(math.cos(angle) * 8, closeTo(along.$2, 1e-9));
        expect(math.sin(angle) * 8, closeTo(-along.$1, 1e-9));
      }
    });

    test('a patterned one keeps its way round where the colour was', () {
      final b = houses(1, pattern: 'bricks').finish()!;
      expect(
        {for (var v = 0; v < 16; v++) b.vertices[v * floats + 3]},
        {
          for (final along in [0, 8, 16, 24, 32]) -1 - along * 8,
        },
      );
    });

    test('any number of them cut for the globe are one draw', () {
      const n = 7000;
      final b = houses(n).finish(cells: 128)!;
      expect(b.indexSize, 4);
      expect(b.pieces, [0, 0, b.indexCount]);
      expect(b.indices.reduce(math.max), b.vertexCount - 1);
      expect(area(b), closeTo(n * 64, 1));
      final back = BuiltExtrusion.fromMessage(b.toMessage());
      expect(back.indexSize, 4);
      expect(back.indices, b.indices);
    });

    test('too many for 16 bit indices are drawn in pieces', () {
      const n = 7000;
      final b = houses(n).finish()!;
      expect(b.indexSize, 2);
      expect(b.pieces, hasLength(3 * 3));
      expect(area(b), closeTo(n * 64, 1));
      final back = BuiltExtrusion.fromMessage(b.toMessage());
      expect(back.indices, b.indices);
      expect(back.pieces, b.pieces);
    });

    test('few of them take 16 bit indices', () {
      expect(houses(100).finish()!.indexSize, 2);
    });
  });
}
