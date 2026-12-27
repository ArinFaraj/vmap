import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

/// Writes assets/walker.glb: a person 1.75 metres tall, facing +Z, of one
/// skinned mesh. Its animation, Walk, is two steps in a little over a second.
///
///     dart run tool/make_walker.dart
void main() {
  const skin = 0, shirt = 1, trousers = 2, dark = 3;
  final shapes = [for (var i = 0; i < 4; i++) Shape()];

  shapes[shirt].tube([
    const Ring(0, 0.93, 0, 0.155, 0.10, {hips: 1}),
    const Ring(0, 1.08, 0, 0.145, 0.095, {hips: 0.5, chest: 0.5}),
    const Ring(0, 1.25, 0, 0.175, 0.115, {chest: 1}),
    const Ring(0, 1.40, 0, 0.185, 0.105, {chest: 1}),
    const Ring(0, 1.47, 0, 0.09, 0.075, {chest: 1}),
  ]);
  shapes[skin]
    ..tube([
      const Ring(0, 1.45, 0, 0.055, 0.055, {chest: 1}),
      const Ring(0, 1.53, 0.01, 0.05, 0.055, {head: 1}),
    ])
    ..tube(ball(0, 1.635, 0.012, 0.078, 0.115, 0.095, {head: 1}));
  shapes[dark].tube(ball(0, 1.668, -0.012, 0.085, 0.095, 0.098, {head: 1}));

  for (final (x, thigh, shin, arm, hand) in const [
    (1.0, thighL, shinL, armL, handL),
    (-1.0, thighR, shinR, armR, handR),
  ]) {
    shapes[trousers].tube([
      Ring(0.02 * x, 0.99, 0, 0.10, 0.095, const {hips: 1}),
      Ring(0.085 * x, 0.90, 0, 0.088, 0.098, {hips: 0.5, thigh: 0.5}),
      Ring(0.092 * x, 0.72, 0, 0.076, 0.085, {thigh: 1}),
      Ring(0.095 * x, 0.53, 0, 0.06, 0.066, {thigh: 0.75, shin: 0.25}),
      Ring(0.095 * x, 0.47, 0, 0.057, 0.063, {thigh: 0.25, shin: 0.75}),
      Ring(0.095 * x, 0.30, -0.01, 0.053, 0.058, {shin: 1}),
      Ring(0.095 * x, 0.08, -0.01, 0.045, 0.05, {shin: 1}),
    ]);
    shapes[dark].tube(
      ball(0.097 * x, 0.045, 0.045, 0.05, 0.045, 0.13, {shin: 1}),
    );
    shapes[shirt].tube([
      Ring(0.13 * x, 1.44, 0, 0.05, 0.06, const {chest: 1}),
      Ring(0.20 * x, 1.40, 0, 0.052, 0.055, {chest: 0.4, arm: 0.6}),
      Ring(0.22 * x, 1.28, 0, 0.046, 0.05, {arm: 1}),
      Ring(0.23 * x, 1.17, 0, 0.041, 0.044, {arm: 0.75, hand: 0.25}),
      Ring(0.23 * x, 1.11, 0, 0.039, 0.042, {arm: 0.25, hand: 0.75}),
      Ring(0.235 * x, 0.92, 0, 0.033, 0.035, {hand: 1}),
    ]);
    shapes[skin].tube(
      ball(0.237 * x, 0.86, 0.005, 0.028, 0.075, 0.04, {hand: 1}),
    );
  }

  File.fromUri(Platform.script.resolve('../assets/walker.glb'))
      .writeAsBytesSync(
        write(shapes, const [
          ('skin', [0.52, 0.31, 0.21]),
          ('shirt', [0.80, 0.80, 0.78]),
          ('trousers', [0.06, 0.08, 0.14]),
          ('dark', [0.03, 0.022, 0.018]),
        ]),
      );
}

const hips = 0, chest = 1, head = 2;
const thighL = 3, shinL = 4, thighR = 5, shinR = 6;
const armL = 7, handL = 8, armR = 9, handR = 10;

/// Each joint: its parent, and where it is while the body stands.
const joints = [
  (-1, 0.0, 0.95, 0.0),
  (hips, 0.0, 1.10, 0.0),
  (chest, 0.0, 1.50, 0.0),
  (hips, 0.09, 0.90, 0.0),
  (thighL, 0.095, 0.50, 0.0),
  (hips, -0.09, 0.90, 0.0),
  (thighR, -0.095, 0.50, 0.0),
  (chest, 0.19, 1.41, 0.0),
  (armL, 0.23, 1.14, 0.0),
  (chest, -0.19, 1.41, 0.0),
  (armR, -0.23, 1.14, 0.0),
];

/// How far [joint] is turned at [t] of the walk: about x, about y.
(double, double) turned(int joint, double t) {
  double swing(double at) => math.sin((t + at) * 2 * math.pi);
  double lift(double at) => math.max(0, math.cos((t + at) * 2 * math.pi));
  return switch (joint) {
    hips => (0.03, -0.08 * swing(0)),
    chest => (0.02, 0.16 * swing(0)),
    head => (-0.04, -0.08 * swing(0)),
    thighL => (-0.45 * swing(0), 0),
    thighR => (-0.45 * swing(0.5), 0),
    shinL => (0.08 + 0.95 * lift(0), 0),
    shinR => (0.08 + 0.95 * lift(0.5), 0),
    armL => (-0.4 * swing(0.5), 0),
    armR => (-0.4 * swing(0), 0),
    handL => (-0.3 - 0.15 * swing(0.5), 0),
    _ => (-0.3 - 0.15 * swing(0), 0),
  };
}

/// A round of the body: its middle, its half widths, and how much each joint
/// moves it.
class Ring {
  const Ring(this.x, this.y, this.z, this.wide, this.deep, this.weights);

  final double x, y, z, wide, deep;
  final Map<int, double> weights;
}

List<Ring> ball(
  double x,
  double y,
  double z,
  double wide,
  double high,
  double deep,
  Map<int, double> weights,
) => [
  for (var i = 0; i <= 6; i++)
    if (i / 6 * math.pi case final a)
      Ring(
        x,
        y - high * math.cos(a),
        z,
        wide * math.max(0.02, math.sin(a)),
        deep * math.max(0.02, math.sin(a)),
        weights,
      ),
];

class Shape {
  static const _around = 10;

  final List<double> corners = [], normals = [], weights = [];
  final List<int> bones = [], order = [];

  int get count => corners.length ~/ 3;

  void tube(List<Ring> rings) {
    final up = rings.last.y > rings.first.y;
    final first = count;
    for (var r = 0; r < rings.length; r++) {
      final ring = rings[r];
      final a = rings[math.max(0, r - 1)];
      final b = rings[math.min(rings.length - 1, r + 1)];
      final rise = (b.y - a.y).abs() + 1e-6;
      final slope = ((b.wide + b.deep) - (a.wide + a.deep)) / 2 / rise;
      for (var i = 0; i < _around; i++) {
        final angle = i / _around * 2 * math.pi;
        final c = math.cos(angle), s = math.sin(angle);
        corners.addAll([
          ring.x + ring.wide * c,
          ring.y,
          ring.z + ring.deep * s,
        ]);
        final nx = c * ring.deep, nz = s * ring.wide;
        final flat = math.sqrt(nx * nx + nz * nz);
        final ny = (up ? -slope : slope) * flat;
        final long = math.sqrt(flat * flat + ny * ny);
        normals.addAll([nx / long, ny / long, nz / long]);
        final moved = ring.weights.entries.toList();
        for (var k = 0; k < 4; k++) {
          bones.add(k < moved.length ? moved[k].key : 0);
          weights.add(k < moved.length ? moved[k].value : 0);
        }
      }
    }
    void triangle(int a, int b, int c) =>
        order.addAll(up ? [a, b, c] : [a, c, b]);
    int at(int ring, int i) => first + ring * _around + i % _around;
    for (var r = 0; r + 1 < rings.length; r++) {
      for (var i = 0; i < _around; i++) {
        triangle(at(r, i), at(r + 1, i), at(r + 1, i + 1));
        triangle(at(r, i), at(r + 1, i + 1), at(r, i + 1));
      }
    }
    for (var i = 1; i + 1 < _around; i++) {
      triangle(at(0, 0), at(0, i), at(0, i + 1));
      final top = rings.length - 1;
      triangle(at(top, 0), at(top, i + 1), at(top, i));
    }
  }
}

Uint8List write(List<Shape> shapes, List<(String, List<double>)> looks) {
  const seconds = 1.1, keys = 24;
  final data = BytesBuilder();
  final views = <Object>[], accessors = <Object>[];

  int add(
    TypedData values,
    int type,
    String kind,
    int size, {
    bool bounds = false,
  }) {
    views.add({
      'buffer': 0,
      'byteOffset': data.length,
      'byteLength': values.lengthInBytes,
    });
    data.add(values.buffer.asUint8List());
    data.add(Uint8List(-data.length % 4));
    final list = values as List<num>;
    num edge(int k, num Function(num, num) pick) =>
        [for (var i = k; i < list.length; i += size) list[i]].reduce(pick);
    accessors.add({
      'bufferView': views.length - 1,
      'componentType': type,
      'count': list.length ~/ size,
      'type': kind,
      if (bounds) ...{
        'min': [for (var k = 0; k < size; k++) edge(k, math.min)],
        'max': [for (var k = 0; k < size; k++) edge(k, math.max)],
      },
    });
    return accessors.length - 1;
  }

  int floats(
    List<double> values,
    String kind,
    int size, {
    bool bounds = false,
  }) => add(Float32List.fromList(values), 5126, kind, size, bounds: bounds);

  final primitives = [
    for (final (i, s) in shapes.indexed)
      {
        'attributes': {
          'POSITION': floats(s.corners, 'VEC3', 3, bounds: true),
          'NORMAL': floats(s.normals, 'VEC3', 3),
          'JOINTS_0': add(Uint8List.fromList(s.bones), 5121, 'VEC4', 4),
          'WEIGHTS_0': floats(s.weights, 'VEC4', 4),
        },
        'indices': add(Uint16List.fromList(s.order), 5123, 'SCALAR', 1),
        'material': i,
      },
  ];
  final binds = floats(
    [
      for (final (_, x, y, z) in joints) ...[
        ...[1.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0],
        ...[0.0, 0.0, 1.0, 0.0, -x, -y, -z, 1.0],
      ],
    ],
    'MAT4',
    16,
  );
  final times = floats(
    [for (var k = 0; k <= keys; k++) k / keys * seconds],
    'SCALAR',
    1,
    bounds: true,
  );
  final samplers = <Object>[], channels = <Object>[];
  void channel(int joint, String path, int output) {
    samplers.add({'input': times, 'output': output});
    channels.add({
      'sampler': samplers.length - 1,
      'target': {'node': joint, 'path': path},
    });
  }

  for (var j = 0; j < joints.length; j++) {
    final turns = <double>[];
    for (var k = 0; k <= keys; k++) {
      final (x, y) = turned(j, k / keys);
      final sx = math.sin(x / 2), cx = math.cos(x / 2);
      final sy = math.sin(y / 2), cy = math.cos(y / 2);
      turns.addAll([cy * sx, sy * cx, -sy * sx, cy * cx]);
    }
    channel(j, 'rotation', floats(turns, 'VEC4', 4));
  }
  channel(
    hips,
    'translation',
    floats(
      [
        for (var k = 0; k <= keys; k++) ...[
          0.0,
          joints[hips].$3 - 0.03 + 0.025 * math.cos(k / keys * 4 * math.pi),
          0.0,
        ],
      ],
      'VEC3',
      3,
    ),
  );

  final bytes = data.takeBytes();
  final json = utf8.encode(
    jsonEncode({
      'asset': {
        'version': '2.0',
        'generator': 'phone_test/tool/make_walker.dart',
      },
      'scene': 0,
      'scenes': [
        {
          'nodes': [hips, joints.length],
        },
      ],
      'nodes': [
        for (final (j, (parent, x, y, z)) in joints.indexed)
          {
            'translation': [
              x - (parent < 0 ? 0 : joints[parent].$2),
              y - (parent < 0 ? 0 : joints[parent].$3),
              z - (parent < 0 ? 0 : joints[parent].$4),
            ],
            if ([
                  for (final (k, (p, _, _, _)) in joints.indexed)
                    if (p == j) k,
                ]
                case final below when below.isNotEmpty)
              'children': below,
          },
        {'name': 'walker', 'mesh': 0, 'skin': 0},
      ],
      'skins': [
        {
          'joints': [for (var j = 0; j < joints.length; j++) j],
          'inverseBindMatrices': binds,
          'skeleton': hips,
        },
      ],
      'meshes': [
        {'primitives': primitives},
      ],
      'animations': [
        {'name': 'Walk', 'channels': channels, 'samplers': samplers},
      ],
      'materials': [
        for (final (name, color) in looks)
          {
            'name': name,
            'pbrMetallicRoughness': {
              'baseColorFactor': [...color, 1],
              'metallicFactor': 0,
              'roughnessFactor': 0.8,
            },
          },
      ],
      'accessors': accessors,
      'bufferViews': views,
      'buffers': [
        {'byteLength': bytes.length},
      ],
    }),
  );
  final padded = (json.length + 3) ~/ 4 * 4;
  final out = BytesBuilder();
  void words(List<int> values) =>
      out.add(Uint32List.fromList(values).buffer.asUint8List());
  words([0x46546C67, 2, 28 + padded + bytes.length, padded, 0x4E4F534A]);
  out
    ..add(json)
    ..add(List.filled(padded - json.length, 0x20));
  words([bytes.length, 0x004E4942]);
  out.add(bytes);
  return out.takeBytes();
}
