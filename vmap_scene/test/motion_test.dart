import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:vector_math/vector_math_64.dart';
import 'package:vmap_scene/src/gltf.dart';
import 'package:vmap_scene/src/motion.dart';

import 'support/files.dart';

Future<Model> read(Map<String, Object?> json, {Set<String>? clips}) async =>
    GltfFile.build(
      await openGltf(fileOf(json), (uri) => throw uri),
      clips: clips,
    );

/// Where the first corners of [mesh] are in step [step], as the shader works
/// it out.
List<List<double>> cornersAt(Model model, int step, [int mesh = 0]) {
  final motion = model.motion!;
  final v = model.meshes[mesh].vertices, m = motion.matrices;
  final floats = model.meshes[mesh].floats;
  return [
    for (var i = 0; i < v.length; i += floats)
      [
        for (var row = 0; row < 3; row++)
          () {
            var sum = 0.0, whole = 0.0;
            for (var k = 12; k < floats; k++) {
              final share = v[i + k] - v[i + k].floor();
              if (share == 0) continue;
              final at = step * motion.stride + v[i + k].floor() * 12 + row * 4;
              whole += share;
              sum +=
                  share *
                  (m[at] * v[i] +
                      m[at + 1] * v[i + 1] +
                      m[at + 2] * v[i + 2] +
                      m[at + 3]);
            }
            return (sum / whole * 100).round() / 100;
          }(),
      ],
  ];
}

const turned = <double>[0, 0, 0, 1, 0, 0, 0.70710678, 0.70710678];

void main() {
  test('a node moves with its animation, and what hangs on it too', () async {
    final model = await read(
      animate(
        meshFile(
          nodes: [
            {
              'children': [1],
            },
            {
              'mesh': 0,
              'translation': [0, 5, 0],
            },
            {
              'mesh': 0,
              'translation': [0, 0, 9],
            },
          ],
        ),
        name: 'Slide',
        times: [0, 2],
        values: [0, 0, 0, 4, 0, 0],
      ),
    );
    final clip = model.motion!.clip('Slide')!;
    expect(clip.seconds, 2);
    expect(clip.steps, 61);
    expect(model.motion!.clip(null), same(clip));
    expect(model.motion!.clip('Jump'), isNull);
    expect(model.motion!.bones, 2);
    const still = [
      [0, 0, 9],
      [1, 0, 9],
      [0, 1, 9],
    ];
    expect(cornersAt(model, 0), [
      [0, 5, 0],
      [1, 5, 0],
      [0, 6, 0],
      ...still,
    ]);
    expect(cornersAt(model, clip.first + 30), [
      [2, 5, 0],
      [3, 5, 0],
      [2, 6, 0],
      ...still,
    ]);
    expect(cornersAt(model, clip.first + 60).first, [4, 5, 0]);
    expect(model.middle.x + model.radius, greaterThan(5));
  });

  test('a fast turn has more steps than a slow one', () async {
    Future<int> steps(double seconds) async => (await read(
      animate(
        meshFile(),
        name: 'Turn',
        path: 'rotation',
        times: [0, seconds],
        values: turned,
      ),
    )).motion!.clips.single.steps;
    expect(await steps(2), 61);
    expect(await steps(0.1), 7);
  });

  test('a long file keeps within its memory', () {
    final motion = bake(
      [
        (
          'Day',
          [
            Track(
              0,
              'translation',
              Float64List.fromList([0, 86400]),
              Float64List(6),
              'LINEAR',
            ),
          ],
        ),
      ],
      (_, _) => [Matrix4.identity(), Matrix4.identity()],
      mostBytes: 1 << 20,
    );
    expect(motion.matrices.lengthInBytes, lessThan(1.01 * (1 << 20)));
  });

  test('steps, turns and curves are followed', () {
    List<double> at(
      String how,
      String path,
      List<double> values,
      double time, [
      List<double> times = const [1, 3],
    ]) {
      final out = Float64List(path == 'rotation' ? 4 : 3);
      Track(
        0,
        path,
        Float64List.fromList(times),
        Float64List.fromList(values),
        how,
      ).at(time, out);
      return out;
    }

    const slide = <double>[0, 0, 0, 8, 0, 0];
    expect(at('LINEAR', 'translation', slide, 0).first, 0);
    expect(at('LINEAR', 'translation', slide, 2).first, 4);
    expect(at('LINEAR', 'translation', slide, 9).first, 8);
    expect(at('STEP', 'translation', slide, 2.9).first, 0);
    expect(at('STEP', 'translation', slide, 3).first, 8);
    final half = at('LINEAR', 'rotation', turned, 2);
    expect(half[2], closeTo(math.sin(math.pi / 8), 1e-6));
    // The same turn written the other way round is not the long way.
    final short = at('LINEAR', 'rotation', [
      0, 0, 0, 1, 0, 0, -0.70710678, -0.70710678, //
    ], 2);
    expect(short[2].abs(), closeTo(math.sin(math.pi / 8), 1e-6));
    // From 0 leaving at 3 a second to 8 arriving at rest, over two seconds.
    final curve = at('CUBICSPLINE', 'translation', [
      9, 9, 9, 0, 0, 0, 3, 0, 0, //
      0, 0, 0, 8, 0, 0, 9, 9, 9,
    ], 2);
    expect(curve.first, closeTo(4 + 2 * 3 / 8, 1e-9));
  });

  test('a skin bends as its joints turn', () async {
    final bytes = [
      ...floats(triangle),
      ...const [0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0],
      ...floats(const [1, 0, 0, 0, 1, 0, 0, 0, 0.5, 0.5, 0, 0]),
    ];
    final model = await read(
      animate(
        gltf(bytes: bytes, {
          'nodes': [
            {
              'mesh': 0,
              'skin': 0,
              'translation': [99, 99, 99],
            },
            {'name': 'hip'},
            {
              'translation': [0, 0, 7],
            },
          ],
          'skins': [
            {
              'joints': [1, 2],
            },
          ],
          'meshes': [
            {
              'primitives': [
                {
                  'attributes': {'POSITION': 0, 'JOINTS_0': 1, 'WEIGHTS_0': 2},
                },
              ],
            },
          ],
          'accessors': [
            for (final (view, kind, type) in const [
              (0, 5126, 'VEC3'),
              (1, 5121, 'VEC4'),
              (2, 5126, 'VEC4'),
            ])
              {
                'bufferView': view,
                'componentType': kind,
                'count': 3,
                'type': type,
              },
          ],
          'bufferViews': [
            {'buffer': 0, 'byteLength': 36},
            {'buffer': 0, 'byteOffset': 36, 'byteLength': 12},
            {'buffer': 0, 'byteOffset': 48, 'byteLength': 48},
          ],
        }),
        name: 'Bend',
        node: 2,
        times: [0, 1],
        values: [0, 0, 7, 0, 0, 1],
      ),
    );
    expect(cornersAt(model, 0), [
      [0, 0, 0],
      [1, 0, 7],
      [0, 1, 3.5],
    ]);
    expect(cornersAt(model, model.motion!.steps - 1), [
      [0, 0, 0],
      [1, 0, 1],
      [0, 1, 0.5],
    ]);
  });

  test('only the animations asked for are read', () async {
    var file = meshFile();
    for (final name in ['Walk', 'Run']) {
      file = animate(
        file,
        name: name,
        times: [0, 1],
        values: List.filled(6, 0),
      );
    }
    List<String> names(Model model) => [
      for (final clip in model.motion?.clips ?? const <Clip>[]) clip.name,
    ];
    expect(names(await read(file)), ['Walk', 'Run']);
    expect(names(await read(file, clips: {'Run'})), ['Run']);
    final still = await read(file, clips: {});
    expect(still.motion, isNull);
    expect(still.meshes.single.vertices, hasLength(3 * ModelMesh.still));
    await expectLater(
      read(file, clips: {'Fly'}),
      throwsA(isFormatException.having((e) => '$e', '', contains('Fly'))),
    );
  });
}
