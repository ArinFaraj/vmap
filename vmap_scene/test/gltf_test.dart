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
        (mesh.vertices[i * mesh.floats + from + k] * 1000).round() / 1000,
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

  test('a mesh stands as often as its node says', () async {
    final bytes = floats([...triangle, 0, 0, 0, 0, 0, 4]);
    final file = meshFile(
      nodes: [
        {
          'mesh': 0,
          'translation': [1, 0, 0],
          'extensions': {
            'EXT_mesh_gpu_instancing': {
              'attributes': {'TRANSLATION': 1},
            },
          },
        },
      ],
      more: {
        'extensionsRequired': ['EXT_mesh_gpu_instancing'],
      },
    );
    file['buffers'] = (gltf(const {}, bytes: bytes))['buffers'];
    (file['bufferViews']! as List).add({
      'buffer': 0,
      'byteOffset': 36,
      'byteLength': 24,
    });
    (file['accessors']! as List).add({
      'bufferView': 1,
      'componentType': 5126,
      'count': 2,
      'type': 'VEC3',
    });
    final mesh = (await read(file)).meshes.single;
    expect(mesh.indexCount, 6);
    expect(cornersOf(mesh)[0], [1, 0, 0]);
    expect(cornersOf(mesh)[3], [1, 0, 4]);
  });

  test('a hidden node hides what hangs on it', () async {
    final model = await read(
      meshFile(
        nodes: [
          {'mesh': 0},
          {
            'children': [2],
            'extensions': {
              'KHR_node_visibility': {'visible': false},
            },
          },
          {'mesh': 0},
        ],
      ),
    );
    expect(model.meshes.single.indexCount, 3);
  });

  test('a morph target is mixed in as the file has it', () async {
    final file = meshFile(
      primitive: {
        'targets': [
          {'POSITION': 0},
          {'POSITION': 0},
        ],
      },
    );
    file['meshes'] = [
      {
        ...(file['meshes']! as List).first as Map<String, Object?>,
        'weights': [0.5, 0],
      },
    ];
    expect(cornersOf((await read(file)).meshes.single), [
      [0, 0, 0],
      [1.5, 0, 0],
      [0, 1.5, 0],
    ]);
  });

  Future<Model> worn(Map<String, Object?> material) => read(
    meshFile(
      primitive: {'material': 0},
      more: {
        'materials': [material],
        'textures': [
          for (var i = 0; i < 3; i++) {'source': i},
        ],
        'images': [
          for (var i = 0; i < 3; i++)
            {
              'uri': 'data:image/png;base64,${base64Encode([i])}',
            },
        ],
      },
    ),
  );

  test('occlusion of its own is laid into the surface texture', () async {
    final model = await worn({
      'pbrMetallicRoughness': {
        'baseColorTexture': {'index': 0},
        'metallicRoughnessTexture': {'index': 1},
      },
      'occlusionTexture': {'index': 2, 'strength': 0.5},
    });
    final material = model.meshes.single.material;
    expect(material.occlusion, 0.5);
    final picture = model.pictures[material.surfaceMap!.image];
    expect(picture.file, [1]);
    expect(picture.shade, [2]);
    expect(model.leftOut, isEmpty);
  });

  test('a normal map keeps a placing of its own', () async {
    final material = (await worn({
      'pbrMetallicRoughness': {
        'baseColorTexture': {
          'index': 0,
          'extensions': {
            'KHR_texture_transform': {
              'scale': [2, 2],
              'offset': [1, 0],
            },
          },
        },
      },
      'normalTexture': {
        'index': 1,
        'scale': 0.7,
        'extensions': {
          'KHR_texture_transform': {
            'scale': [6, 4],
          },
        },
      },
    })).meshes.single.material;
    expect(material.bumps, 0.7);
    expect(material.bumpPlace, [3, 0, -3, 0, 2, 0]);
  });

  test('what is left out is told', () async {
    final model = await worn({
      'pbrMetallicRoughness': {
        'baseColorTexture': {'index': 0},
      },
      'emissiveFactor': [1, 1, 1],
      'emissiveTexture': {'index': 1, 'texCoord': 1},
      'extensions': {'KHR_materials_sheen': <String, Object?>{}},
    });
    final material = model.meshes.single.material;
    expect(material.emissiveMap, isNull);
    expect(material.emissive, [0, 0, 0]);
    expect(model.leftOut, [
      'KHR_materials_sheen',
      'an emissive texture placed otherwise than the first',
    ]);
  });

  test('glass lets light through, less where it is rough', () async {
    Future<ModelMaterial> glass(double roughness) async => (await worn({
      'pbrMetallicRoughness': {'roughnessFactor': roughness},
      'extensions': {
        'KHR_materials_transmission': {'transmissionFactor': 1},
      },
    })).meshes.single.material;
    expect((await glass(0)).through, 1);
    expect((await glass(1)).through, 0.5);
    expect((await glass(0)).blended, isTrue);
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

  test('a tint colours the materials it is told to', () async {
    final car = File('example/assets/car.glb').readAsBytesSync();
    Future<List<bool>> tinted(Set<String>? names) async => [
      for (final mesh in GltfFile.build(
        await openGltf(car, (uri) => throw uri),
        tinted: names,
      ).meshes)
        mesh.material.tinted,
    ];
    expect(await tinted(null), everyElement(isTrue));
    expect((await tinted({'paint', 'rim'})).where((yes) => yes), hasLength(2));
    expect(await tinted(const {}), everyElement(isFalse));
    await expectLater(
      tinted({'pant'}),
      refuses('no material pant, only paint, glass'),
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
