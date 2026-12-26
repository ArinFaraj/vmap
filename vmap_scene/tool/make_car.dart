import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

/// Writes the example's car, 4.4 metres long, facing +Z as glTF asks.
///
///     dart run tool/make_car.dart
void main() {
  final paint = Mesh(), glass = Mesh(), dark = Mesh(), rim = Mesh();
  final lamp = Mesh(), tail = Mesh();

  // Along the body from tail to nose: z, half the width, the sill, the
  // shoulder and the deck over it.
  const body = [
    (-2.20, 0.78, 0.42, 0.74, 0.84),
    (-2.10, 0.86, 0.30, 0.84, 0.95),
    (-1.55, 0.90, 0.24, 0.88, 0.99),
    (-0.40, 0.91, 0.22, 0.87, 0.97),
    (0.80, 0.91, 0.22, 0.85, 0.95),
    (1.60, 0.89, 0.24, 0.76, 0.86),
    (2.08, 0.84, 0.30, 0.64, 0.74),
    (2.20, 0.74, 0.40, 0.56, 0.62),
  ];
  List<P> ring((double, double, double, double, double) s) => [
    (s.$2 - 0.10, s.$3, s.$1),
    (s.$2, s.$3 + 0.14, s.$1),
    (s.$2, s.$4, s.$1),
    (s.$2 - 0.09, s.$5, s.$1),
    (-s.$2 + 0.09, s.$5, s.$1),
    (-s.$2, s.$4, s.$1),
    (-s.$2, s.$3 + 0.14, s.$1),
    (-s.$2 + 0.10, s.$3, s.$1),
  ];
  for (var i = 0; i + 1 < body.length; i++) {
    final a = ring(body[i]), b = ring(body[i + 1]);
    for (var k = 0; k < 8; k++) {
      final next = (k + 1) % 8;
      (k == 7 ? dark : paint).quad(a[k], a[next], b[next], b[k]);
    }
  }
  paint
    ..fan(ring(body.first).reversed.toList())
    ..fan(ring(body.last));

  // The cabin: glass from the shoulder to the roof, which is painted, as are
  // the posts between the windows.
  const foot = [(-1.75, 0.80, 0.98), (1.02, 0.80, 0.94)];
  const roof = [(-1.05, 0.62, 1.42), (0.18, 0.62, 1.44)];
  P side((double, double, double) s, double x) => (s.$2 * x, s.$3, s.$1);
  for (final x in const [1.0, -1.0]) {
    P from(double t, double up) {
      final f = mix(side(foot[0], x), side(foot[1], x), t);
      return mix(f, mix(side(roof[0], x), side(roof[1], x), t), up);
    }

    void pane(Mesh to, double a, double b) => x < 0
        ? to.quad(from(b, 0), from(b, 1), from(a, 1), from(a, 0))
        : to.quad(from(a, 0), from(a, 1), from(b, 1), from(b, 0));
    pane(paint, 0, 0.10);
    pane(glass, 0.10, 0.48);
    pane(paint, 0.48, 0.53);
    pane(glass, 0.53, 0.95);
    pane(paint, 0.95, 1);
  }
  glass
    ..quad(
      side(foot[1], 1),
      side(roof[1], 1),
      side(roof[1], -1),
      side(foot[1], -1),
    )
    ..quad(
      side(foot[0], -1),
      side(roof[0], -1),
      side(roof[0], 1),
      side(foot[0], 1),
    );
  paint.quad(
    side(roof[1], 1),
    side(roof[0], 1),
    side(roof[0], -1),
    side(roof[1], -1),
  );

  const around = 20;
  for (final z in const [-1.36, 1.38]) {
    for (final x in const [1.0, -1.0]) {
      P at(int i, double radius, double across) {
        final angle = i / around * 2 * math.pi;
        return (
          x * across,
          0.33 + radius * math.sin(angle),
          z + radius * math.cos(angle),
        );
      }

      for (var i = 0; i < around; i++) {
        void strip(Mesh to, double r0, double x0, double r1, double x1) => x < 0
            ? to.quad(
                at(i, r0, x0),
                at(i + 1, r0, x0),
                at(i + 1, r1, x1),
                at(i, r1, x1),
              )
            : to.quad(
                at(i, r1, x1),
                at(i + 1, r1, x1),
                at(i + 1, r0, x0),
                at(i, r0, x0),
              );
        strip(dark, 0.33, 0.70, 0.33, 0.93);
        strip(dark, 0.33, 0.93, 0.21, 0.94);
        strip(rim, 0.21, 0.94, 0.05, 0.92);
        strip(rim, 0.05, 0.92, 0, 0.92);
      }
      // The arch the wheel turns in.
      for (var i = 0; i < around ~/ 2; i++) {
        x < 0
            ? dark.quad(
                at(i, 0.33, 0.915),
                at(i, 0.40, 0.915),
                at(i + 1, 0.40, 0.915),
                at(i + 1, 0.33, 0.915),
              )
            : dark.quad(
                at(i + 1, 0.33, 0.915),
                at(i + 1, 0.40, 0.915),
                at(i, 0.40, 0.915),
                at(i, 0.33, 0.915),
              );
      }
    }
  }

  for (final x in const [1.0, -1.0]) {
    lamp.box((x * 0.62, 0.56, 2.15), (0.13, 0.055, 0.075));
    tail.box((x * 0.64, 0.70, -2.17), (0.15, 0.05, 0.06));
  }
  dark
    ..box((0, 0.44, 2.17), (0.42, 0.06, 0.05))
    ..box((0, 0.42, -2.15), (0.60, 0.07, 0.05));

  final file = write([
    (paint, 'paint', [0.62, 0.035, 0.02], 0.15, 0.32, null),
    (glass, 'glass', [0.012, 0.018, 0.024], 0.0, 0.08, null),
    (dark, 'rubber', [0.012, 0.012, 0.013], 0.0, 0.85, null),
    (rim, 'rim', [0.55, 0.56, 0.58], 0.9, 0.35, null),
    (lamp, 'lamp', [0.8, 0.8, 0.8], 0.0, 0.2, [0.9, 0.86, 0.72]),
    (tail, 'tail', [0.4, 0.01, 0.01], 0.0, 0.3, [0.55, 0.01, 0.01]),
  ]);
  File.fromUri(Platform.script.resolve('../example/assets/car.glb'))
    ..createSync(recursive: true)
    ..writeAsBytesSync(file);
}

typedef P = (double, double, double);

P mix(P a, P b, double t) => (
  a.$1 + (b.$1 - a.$1) * t,
  a.$2 + (b.$2 - a.$2) * t,
  a.$3 + (b.$3 - a.$3) * t,
);

/// Corners, three a triangle, seen from outside in the order glTF asks for.
class Mesh {
  final List<P> corners = [];

  void quad(P a, P b, P c, P d) => fan([a, b, c, d]);

  void fan(List<P> ring) {
    for (var i = 2; i < ring.length; i++) {
      corners.addAll([ring[0], ring[i - 1], ring[i]]);
    }
  }

  void box(P middle, P half) {
    P at(int x, int y, int z) => (
      middle.$1 + half.$1 * x,
      middle.$2 + half.$2 * y,
      middle.$3 + half.$3 * z,
    );
    for (final s in const [1, -1]) {
      void side(P a, P b, P c, P d) =>
          s > 0 ? quad(a, b, c, d) : quad(d, c, b, a);
      side(at(s, -1, -1), at(s, 1, -1), at(s, 1, 1), at(s, -1, 1));
      side(at(-1, s, -1), at(-1, s, 1), at(1, s, 1), at(1, s, -1));
      side(at(-1, -1, s), at(1, -1, s), at(1, 1, s), at(-1, 1, s));
    }
  }
}

typedef Dressed = (Mesh, String, List<double>, double, double, List<double>?);

Uint8List write(List<Dressed> meshes) {
  final numbers = <double>[];
  final accessors = <Object>[], primitives = <Object>[], materials = <Object>[];
  for (final (mesh, name, color, metal, rough, glow) in meshes) {
    final p = mesh.corners;
    accessors.add({
      'bufferView': 0,
      'byteOffset': numbers.length * 4,
      'componentType': 5126,
      'count': p.length,
      'type': 'VEC3',
      'min': [
        p.map((c) => c.$1).reduce(math.min),
        p.map((c) => c.$2).reduce(math.min),
        p.map((c) => c.$3).reduce(math.min),
      ],
      'max': [
        p.map((c) => c.$1).reduce(math.max),
        p.map((c) => c.$2).reduce(math.max),
        p.map((c) => c.$3).reduce(math.max),
      ],
    });
    primitives.add({
      'attributes': {'POSITION': accessors.length - 1},
      'material': materials.length,
    });
    materials.add({
      'name': name,
      'pbrMetallicRoughness': {
        'baseColorFactor': [...color, 1],
        'metallicFactor': metal,
        'roughnessFactor': rough,
      },
      'emissiveFactor': ?glow,
    });
    for (final (x, y, z) in p) {
      numbers.addAll([x, y, z]);
    }
  }
  final bytes = Uint8List.sublistView(Float32List.fromList(numbers));
  final json = utf8.encode(
    jsonEncode({
      'asset': {'version': '2.0', 'generator': 'vmap_scene/tool/make_car.dart'},
      'scene': 0,
      'scenes': [
        {
          'nodes': [0],
        },
      ],
      'nodes': [
        {'name': 'car', 'mesh': 0},
      ],
      'meshes': [
        {'primitives': primitives},
      ],
      'materials': materials,
      'accessors': accessors,
      'bufferViews': [
        {'buffer': 0, 'byteLength': bytes.length, 'target': 34962},
      ],
      'buffers': [
        {'byteLength': bytes.length},
      ],
    }),
  );
  final padded = (json.length + 3) ~/ 4 * 4;
  final out = BytesBuilder();
  void words(List<int> values) {
    final data = ByteData(values.length * 4);
    for (var i = 0; i < values.length; i++) {
      data.setUint32(i * 4, values[i], Endian.little);
    }
    out.add(data.buffer.asUint8List());
  }

  words([0x46546C67, 2, 28 + padded + bytes.length, padded, 0x4E4F534A]);
  out
    ..add(json)
    ..add(List.filled(padded - json.length, 0x20));
  words([bytes.length, 0x004E4942]);
  out.add(bytes);
  return out.takeBytes();
}
