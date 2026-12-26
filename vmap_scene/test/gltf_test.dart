import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap_scene/src/gltf.dart';
import 'package:vmap_scene/src/model.dart';

import 'support/files.dart';

Future<Model> read(Map<String, Object?> json) async =>
    GltfFile.build(await openGltf(fileOf(json), (uri) => throw uri));

List<List<double>> cornersOf(ModelMesh mesh, [int from = 0, int count = 3]) => [
  for (final i in mesh.indices as Uint16List)
    [
      for (var k = 0; k < count; k++)
        (mesh.vertices[i * ModelMesh.floats + from + k] * 1000).round() / 1000,
    ],
];

Matcher refuses(String words) =>
    throwsA(isFormatException.having((e) => '$e', 'words', contains(words)));

void main() {
  test('a mesh stands where its nodes put it', () async {
    final model = await read(
      meshFile(
        nodes: [
          {
            'children': [1],
            'translation': [10, 0, 0],
            'rotation': [0, 0.7071068, 0, 0.7071068],
          },
          {
            'mesh': 0,
            'scale': [2, 2, 2],
          },
        ],
      ),
    );
    expect(cornersOf(model.meshes.single), [
      [10, 0, 0],
      [10, 0, -2],
      [10, 2, 0],
    ]);
    expect(cornersOf(model.meshes.single, 3), everyElement([1, 0, 0]));
  });

  test('a mirrored mesh still faces outwards', () async {
    final model = await read(
      meshFile(
        nodes: [
          {
            'mesh': 0,
            'scale': [-1, 1, 1],
          },
        ],
      ),
    );
    expect(cornersOf(model.meshes.single, 3), everyElement([0, 0, 1]));
    expect(cornersOf(model.meshes.single), [
      [0, 0, 0],
      [0, 1, 0],
      [-1, 0, 0],
    ]);
  });

  test('packed, spaced and sparse numbers are read', () async {
    final bytes = BytesBuilder()
      ..add(
        Uint8List.sublistView(
          Int16List.fromList(const [
            0, 0, 0, 9, 32767, 0, 0, 9, 0, 32767, 0, 9, //
          ]),
        ),
      )
      ..add(const [2, 0, 0, 0])
      ..add(Uint8List.sublistView(Int16List.fromList(const [0, 0, -32767, 0])));
    final model = await read(
      gltf(bytes: bytes.takeBytes(), {
        'extensionsRequired': ['KHR_mesh_quantization'],
        'nodes': [
          {'mesh': 0},
        ],
        'meshes': [
          {
            'primitives': [
              {
                'attributes': {'POSITION': 0},
              },
            ],
          },
        ],
        'accessors': [
          {
            'bufferView': 0,
            'componentType': 5122,
            'normalized': true,
            'count': 3,
            'type': 'VEC3',
            'sparse': {
              'count': 1,
              'indices': {'bufferView': 1, 'componentType': 5121},
              'values': {'bufferView': 2},
            },
          },
        ],
        'bufferViews': [
          {'buffer': 0, 'byteLength': 24, 'byteStride': 8},
          {'buffer': 0, 'byteOffset': 24, 'byteLength': 1},
          {'buffer': 0, 'byteOffset': 28, 'byteLength': 8},
        ],
      }),
    );
    expect(cornersOf(model.meshes.single), [
      [0, 0, 0],
      [1, 0, 0],
      [0, 0, -1],
    ]);
  });

  test('strips and fans turn the same way as triangles', () async {
    const square = <double>[0, 0, 0, 1, 0, 0, 0, 1, 0, 1, 1, 0];
    const round = <double>[0, 0, 0, 1, 0, 0, 1, 1, 0, 0, 1, 0];
    for (final (mode, corners) in [(5, square), (6, round)]) {
      final mesh = (await read(
        meshFile(corners: corners, primitive: {'mode': mode}),
      )).meshes.single;
      expect(mesh.indexCount, 6);
      expect(cornersOf(mesh, 3), everyElement([0, 0, 1]), reason: '$mode');
    }
  });

  test(
    'the parts of one material are one mesh, and glass comes last',
    () async {
      final file = meshFile(
        nodes: [
          {'mesh': 0},
          {'mesh': 1},
          {'mesh': 0},
        ],
        more: {
          'materials': [
            {
              'alphaMode': 'BLEND',
              'pbrMetallicRoughness': {
                'baseColorFactor': [1, 0, 0, 0.5],
              },
            },
            {
              'doubleSided': true,
              'emissiveFactor': [1, 1, 0],
              'extensions': {
                'KHR_materials_emissive_strength': {'emissiveStrength': 3},
                'KHR_materials_unlit': <String, Object?>{},
              },
            },
          ],
        },
      );
      file['meshes'] = [
        for (var material = 0; material < 2; material++)
          {
            'primitives': [
              {
                'attributes': {'POSITION': 0},
                'material': material,
              },
            ],
          },
      ];
      final meshes = (await read(file)).meshes;
      expect(meshes.map((m) => m.indexCount), [3, 6]);
      expect(meshes.first.material.emissive, [3, 3, 0]);
      expect(meshes.first.material.unlit, isTrue);
      expect(meshes.first.material.bothSides, isTrue);
      expect(meshes.last.material.blended, isTrue);
      expect(meshes.last.material.base, [1, 0, 0, 0.5]);
    },
  );

  test('a skin stands in the pose of its joints', () async {
    final bytes = BytesBuilder()
      ..add(floats(triangle))
      ..add(const [0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0])
      ..add(floats(const [1, 0, 0, 0, 1, 0, 0, 0, 0.5, 0.5, 0, 0]));
    final model = await read(
      gltf(bytes: bytes.takeBytes(), {
        'nodes': [
          {
            'mesh': 0,
            'skin': 0,
            'translation': [99, 99, 99],
          },
          {
            'translation': [0, 0, 5],
          },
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
    );
    expect(cornersOf(model.meshes.single), [
      [0, 0, 5],
      [1, 0, 7],
      [0, 1, 6],
    ]);
  });

  test('a file beside it is asked for by its name', () async {
    final file = meshFile();
    file['buffers'] = [
      {'byteLength': 36, 'uri': 'the%20mesh.bin'},
    ];
    final asked = <String>[];
    final opened = await openGltf(fileOf(file), (uri) async {
      asked.add(uri);
      return floats(triangle);
    });
    expect(asked, ['the mesh.bin']);
    expect(GltfFile.build(opened).radius, closeTo(0.707, 0.001));
  });

  test('what cannot be read says why', () async {
    await expectLater(
      read(
        gltf({
          'extensionsRequired': ['KHR_draco_mesh_compression'],
        }),
      ),
      refuses('KHR_draco_mesh_compression'),
    );
    await expectLater(read(gltf(const {})), refuses('no mesh'));
    await expectLater(
      read(
        meshFile(
          more: {
            'bufferViews': [
              {'buffer': 0, 'byteLength': 30},
            ],
          },
        ),
      ),
      refuses('past the end'),
    );
    final car = File('example/assets/car.glb').readAsBytesSync();
    await expectLater(
      openGltf(car.sublist(0, 9000), (uri) => throw uri),
      refuses('cut short'),
    );
    await expectLater(
      readModel(VmapModel.from(() async => utf8.encode('[]'), name: 'van.glb')),
      throwsA(
        isA<VmapModelException>().having(
          (e) => '$e',
          'words',
          allOf(contains('van.glb'), contains('not a glTF file')),
        ),
      ),
    );
  });

  test('the sample car is a car', () async {
    final car = File('example/assets/car.glb').readAsBytesSync();
    final model = GltfFile.build(await openGltf(car, (uri) => throw uri));
    expect(model.meshes, hasLength(6));
    expect(model.radius, inInclusiveRange(2.2, 2.6));
  });

  test('a picture is halved down to one', () {
    final levels = smaller(
      Uint8List.fromList([
        for (final v in const [0, 40, 80, 120, 40, 80, 120, 160]) ...[
          v, 0, 255, 255, //
        ],
      ]),
      4,
      2,
    );
    expect(levels, hasLength(2));
    expect(levels.last, [40, 0, 255, 255, 120, 0, 255, 255]);
  });
}
