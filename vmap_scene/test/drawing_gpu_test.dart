@Tags(['gpu'])
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/custom_layer.dart' as gpu;
import 'package:vmap_scene/src/drawing.dart';
import 'package:vmap_scene/src/model.dart';
import 'package:vmap_scene/vmap_scene.dart';

import 'support/files.dart';
import 'support/scene.dart';

final Object _skip = () {
  try {
    gpu.gpuContext;
    return false;
  } catch (_) {
    return 'needs Flutter GPU: run flutter test --enable-impeller '
        '--enable-flutter-gpu --tags gpu';
  }
}();

typedef Rgb = (int, int, int);

Rgb _at(ByteData pixels, Scene scene, num x, num y) {
  final at = (y.toInt() * scene.width + x.toInt()) * 4;
  return (
    pixels.getUint8(at),
    pixels.getUint8(at + 1),
    pixels.getUint8(at + 2),
  );
}

/// How many pixels are of the car's red.
int _red(ByteData pixels) {
  var count = 0;
  for (var i = 0; i < pixels.lengthInBytes; i += 4) {
    if (pixels.getUint8(i) > 2 * pixels.getUint8(i + 1) + 20) count++;
  }
  return count;
}

/// Tells for each frame whether the car was warm as it began.
class _Watched extends VmapModelLayer {
  _Watched() : super(car);

  final List<bool> wasWarm = [];

  @override
  void prepare(gpu.VmapCustomFrame frame) {
    wasWarm.add(isWarm);
    super.prepare(frame);
  }
}

/// A square two metres wide lying on the ground, face up, its texture's top
/// to the front.
Map<String, Object?> _tile(Map<String, Object?> material, {String? png}) {
  const corners = <double>[-1, 0, -1, -1, 0, 1, 1, 0, 1, 1, 0, -1];
  const uv = <double>[1, 1, 1, 0, 0, 0, 0, 1];
  final bytes = [
    ...floats(corners),
    ...floats(uv),
    ...const [0, 1, 2, 0, 2, 3],
  ];
  return gltf(bytes: bytes, {
    'nodes': [
      {'mesh': 0},
    ],
    'meshes': [
      {
        'primitives': [
          {
            'attributes': {'POSITION': 0, 'TEXCOORD_0': 1},
            'indices': 2,
            'material': 0,
          },
        ],
      },
    ],
    'materials': [material],
    if (png != null) ...{
      'textures': [
        {'source': 0, 'sampler': 0},
      ],
      'samplers': [
        {'magFilter': 9728},
      ],
      'images': [
        {'uri': 'data:image/png;base64,$png'},
      ],
    },
    'accessors': [
      {'bufferView': 0, 'componentType': 5126, 'count': 4, 'type': 'VEC3'},
      {'bufferView': 1, 'componentType': 5126, 'count': 4, 'type': 'VEC2'},
      {'bufferView': 2, 'componentType': 5121, 'count': 6, 'type': 'SCALAR'},
    ],
    'bufferViews': [
      {'buffer': 0, 'byteLength': 48},
      {'buffer': 0, 'byteOffset': 48, 'byteLength': 32},
      {'buffer': 0, 'byteOffset': 80, 'byteLength': 6},
    ],
  });
}

VmapModel _model(Map<String, Object?> json) =>
    VmapModel.from(() async => fileOf(json));

/// Red and green over blue and white, eight pixels a side.
Future<String> _png() async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  for (final (i, color) in const [
    ui.Color(0xFFFF0000),
    ui.Color(0xFF00FF00),
    ui.Color(0xFF0000FF),
    ui.Color(0xFFFFFFFF),
  ].indexed) {
    canvas.drawRect(
      ui.Rect.fromLTWH(i % 2 * 4, i ~/ 2 * 4, 4, 4),
      ui.Paint()..color = color,
    );
  }
  final image = await recorder.endRecording().toImage(8, 8);
  final png = await image.toByteData(format: ui.ImageByteFormat.png);
  return base64Encode(Uint8List.sublistView(png!));
}

/// One colour all over.
Future<String> _plain(ui.Color color) async {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawColor(color, ui.BlendMode.src);
  final image = await recorder.endRecording().toImage(4, 4);
  final png = await image.toByteData(format: ui.ImageByteFormat.png);
  return base64Encode(Uint8List.sublistView(png!));
}

void main() {
  setUpAll(() async {
    if (_skip == false) await Scene.setUp();
  });

  for (final multisample in [false, true]) {
    test(
      'a car is hidden by the house before it and hides the one behind it'
      '${multisample ? ', multisampled' : ''}',
      skip: _skip,
      () async {
        final scene = Scene(multisample: multisample);
        addTearDown(scene.dispose);
        final layer = VmapModelLayer(car, shadows: false);
        Future<int> red(double y, {double height = 0}) async {
          layer.places = [
            VmapModelPlace(placeAt(2048, y), heading: 90, height: height),
          ];
          return _red(await scene.paint([layer], save: 'house-$y-$height'));
        }

        final before = await red(2112), open = await red(2160);
        expect(open, greaterThan(200));
        expect(before, closeTo(open, open * 0.25));
        expect(await red(1990), lessThan(open * 0.3));
        expect(await red(1990, height: 12), greaterThan(open * 0.45));
        expect(scene.errors, isEmpty);
      },
    );
  }

  test('a texture lies the right way round', skip: _skip, () async {
    final scene = Scene(pitch: 0, zoom: 22, block: const [0, 0, 1, 0, 1, 1]);
    addTearDown(scene.dispose);
    final layer = VmapModelLayer(
      _model(
        _tile({
          'extensions': {'KHR_materials_unlit': <String, Object?>{}},
          'pbrMetallicRoughness': {
            'baseColorTexture': {'index': 0},
          },
        }, png: await _png()),
      ),
      places: [VmapModelPlace(placeAt(2048, 2048), scale: 1)],
    );
    final pixels = await scene.paint([layer], save: 'texture');
    expect(scene.errors, isEmpty);
    expect(_at(pixels, scene, 170, 120), (255, 0, 0));
    expect(_at(pixels, scene, 230, 120), (0, 255, 0));
    expect(_at(pixels, scene, 170, 180), (0, 0, 255));
    expect(_at(pixels, scene, 230, 180), (255, 255, 255));
  });

  test(
    'glass lets the ground through and holes show it',
    skip: _skip,
    () async {
      final scene = Scene(pitch: 0, zoom: 22, block: const [0, 0, 1, 0, 1, 1]);
      addTearDown(scene.dispose);
      Future<Rgb> middle(Map<String, Object?> how, double alpha) async => _at(
        await scene.paint([
          VmapModelLayer(
            _model(
              _tile({
                'extensions': {'KHR_materials_unlit': <String, Object?>{}},
                'pbrMetallicRoughness': {
                  'baseColorFactor': [0, 0, 0, alpha],
                },
                ...how,
              }),
            ),
            shadows: false,
            places: [VmapModelPlace(placeAt(2048, 2048))],
          ),
        ]),
        scene,
        200,
        150,
      );
      expect(await middle(const {}, 0.5), (0, 0, 0));
      expect(await middle(const {'alphaMode': 'MASK'}, 0.4), (200, 216, 192));
      final (r, g, b) = await middle(const {'alphaMode': 'BLEND'}, 0.5);
      expect([r, g, b], [closeTo(100, 2), closeTo(108, 2), closeTo(96, 2)]);
    },
  );

  test('a tint colours only what it is told to', skip: _skip, () async {
    final scene = Scene(pitch: 0, zoom: 22, block: const [0, 0, 1, 0, 1, 1]);
    addTearDown(scene.dispose);
    Future<Rgb> middle(String name, Set<String>? tinted) async => _at(
      await scene.paint([
        VmapModelLayer(
          VmapModel.from(
            () async => fileOf(
              _tile({
                'name': name,
                'extensions': {'KHR_materials_unlit': <String, Object?>{}},
              }),
            ),
            tinted: tinted,
          ),
          shadows: false,
          places: [
            VmapModelPlace(
              placeAt(2048, 2048),
              tint: const ui.Color(0xFF00FF00),
            ),
          ],
        ),
      ]),
      scene,
      200,
      150,
    );
    expect(await middle('paint', {'paint'}), (0, 255, 0));
    expect(await middle('glass', const {}), (255, 255, 255));
    expect(await middle('glass', null), (0, 255, 0));
    expect(scene.errors, isEmpty);
  });

  test(
    'a shadow falls away from the sun, once however deep',
    skip: _skip,
    () async {
      final scene = Scene(
        pitch: 0,
        zoom: 21,
        block: const [0, 0, 1, 0, 1, 1],
        light: {
          'anchor': 'map',
          'position': [1, 90, 45],
          'color': 'white',
        },
      );
      addTearDown(scene.dispose);
      final layer = VmapModelLayer(
        _model(
          _tile({
            'extensions': {'KHR_materials_unlit': <String, Object?>{}},
          }),
        ),
      );
      // Two metres up, a sun as high as it is far off to the east.
      for (final heading in const [0.0, 77.0, 200.0]) {
        layer.places = [
          VmapModelPlace(placeAt(2048, 2048), height: 2, heading: heading),
        ];
        final pixels = await scene.paint([layer], save: 'shadow-$heading');
        expect(scene.errors, isEmpty);
        final metre = 1 / (unitMetres * 4096 / (512 * 32));
        final (r, _, _) = _at(pixels, scene, 200 - 2 * metre, 150);
        expect(r, lessThan(160), reason: 'to the west, $heading');
        expect(_at(pixels, scene, 200 + 2 * metre, 150), (
          200,
          216,
          192,
        ), reason: 'to the east, $heading');
      }
      layer.shadows = false;
      final bare = await scene.paint([layer]);
      expect(_at(bare, scene, 60, 150), (200, 216, 192));
    },
  );

  test('the light of the style falls on it', skip: _skip, () async {
    Future<Rgb> under(Map<String, Object?> light) async {
      final scene = Scene(
        pitch: 0,
        zoom: 22,
        block: const [0, 0, 1, 0, 1, 1],
        light: {'anchor': 'map', ...light},
      );
      addTearDown(scene.dispose);
      return _at(
        await scene.paint([
          VmapModelLayer(
            _model(
              _tile({
                'pbrMetallicRoughness': {
                  'baseColorFactor': [0.5, 0.5, 0.5, 1],
                  'metallicFactor': 0,
                },
              }),
            ),
            places: [VmapModelPlace(placeAt(2048, 2048))],
          ),
        ]),
        scene,
        200,
        150,
      );
    }

    final (high, _, _) = await under({
      'position': [1, 90, 5],
      'intensity': 0.8,
    });
    final (low, _, _) = await under({
      'position': [1, 90, 80],
      'intensity': 0.8,
    });
    final (r, _, b) = await under({
      'position': [1, 90, 5],
      'color': '#8080ff',
    });
    expect(high, greaterThan(150));
    expect(low, lessThan(high - 40));
    expect(b, greaterThan(r + 50));
  });

  test(
    'a part is where its animation has it, and its shadow under it',
    skip: _skip,
    () async {
      final scene = Scene(
        pitch: 0,
        zoom: 21,
        block: const [0, 0, 1, 0, 1, 1],
        light: {
          'anchor': 'map',
          'position': [1, 90, 45],
          'color': 'white',
        },
      );
      addTearDown(scene.dispose);
      final layer = VmapModelLayer(
        _model(
          animate(
            _tile({
              'extensions': {'KHR_materials_unlit': <String, Object?>{}},
              'pbrMetallicRoughness': {
                'baseColorFactor': [1, 0, 0, 1],
              },
            }),
            name: 'Slide',
            times: [0, 1],
            values: [0, 0, 0, 0, 0, 4],
          ),
        ),
      );
      final metre = 1 / (unitMetres * 4096 / (512 * 32));
      // Two metres up, to the north, with the sun in the east.
      for (final (phase, ahead) in const [(0.0, 0), (0.505, 2.02), (1.0, 4)]) {
        layer.places = [
          VmapModelPlace(
            placeAt(2048, 2048),
            height: 2,
            animation: VmapModelAnimation.at(phase),
          ),
        ];
        final pixels = await scene.paint([layer], save: 'slide-$phase');
        expect(scene.errors, isEmpty);
        for (final at in [0, 2.02, 4]) {
          final y = 150 - at * metre;
          final here = (at - ahead).abs() < 0.5;
          expect(
            _at(pixels, scene, 200, y),
            here ? (255, 0, 0) : (200, 216, 192),
            reason: 'at $at, $phase',
          );
          final (r, _, _) = _at(pixels, scene, 200 - 2 * metre, y);
          expect(
            r,
            here ? lessThan(160) : 200,
            reason: 'its shadow at $at, $phase',
          );
        }
      }
      expect(layer.animations, ['Slide']);
      layer.places = [
        VmapModelPlace(
          placeAt(2048, 2048),
          animation: const VmapModelAnimation(name: 'Fly'),
        ),
      ];
      await scene.paint([layer]);
      expect(
        '${scene.errors.single}',
        allOf(contains('no animation Fly'), contains('Slide')),
      );
    },
  );

  test('a normal map tilts the light', skip: _skip, () async {
    final scene = Scene(
      pitch: 0,
      zoom: 22,
      block: const [0, 0, 1, 0, 1, 1],
      light: {
        'anchor': 'map',
        'position': [1, 90, 45],
        'intensity': 0.9,
      },
    );
    addTearDown(scene.dispose);
    Future<int> bright(ui.Color bump, {double scale = 1}) async {
      final json = _tile({
        'pbrMetallicRoughness': {
          'baseColorFactor': [0.5, 0.5, 0.5, 1],
          'metallicFactor': 0,
        },
        'normalTexture': {'index': 0, 'scale': scale},
      }, png: await _plain(bump));
      final pixels = await scene.paint([
        VmapModelLayer(
          _model(json),
          shadows: false,
          places: [VmapModelPlace(placeAt(2048, 2048))],
        ),
      ]);
      expect(scene.errors, isEmpty);
      return _at(pixels, scene, 200, 150).$1;
    }

    const flat = ui.Color(0xFF8080FF);
    // The texture runs to the east as its red does, and green is its top.
    const east = ui.Color(0xFFDA80DA), west = ui.Color(0xFF2580DA);
    const north = ui.Color(0xFF80DADA), south = ui.Color(0xFF8025DA);
    final level = await bright(flat);
    expect(await bright(east), greaterThan(level + 15));
    expect(await bright(west), lessThan(level - 30));
    expect(await bright(north), closeTo(await bright(south), 2));
    expect(await bright(west, scale: 0), closeTo(level, 2));
  });

  test('glass shows the ground through it', skip: _skip, () async {
    final scene = Scene(pitch: 0, zoom: 22, block: const [0, 0, 1, 0, 1, 1]);
    addTearDown(scene.dispose);
    Future<Rgb> through(List<double> color) async => _at(
      await scene.paint([
        VmapModelLayer(
          _model(
            _tile({
              'pbrMetallicRoughness': {
                'baseColorFactor': color,
                'metallicFactor': 0,
                'roughnessFactor': 0,
              },
              'extensions': {
                'KHR_materials_transmission': {'transmissionFactor': 1},
              },
            }),
          ),
          shadows: false,
          places: [VmapModelPlace(placeAt(2048, 2048))],
        ),
      ]),
      scene,
      200,
      150,
    );
    final (r, g, b) = await through([1, 1, 1, 1]);
    expect([r, g, b], [closeTo(200, 16), closeTo(216, 16), closeTo(192, 16)]);
    final (dark, _, _) = await through([0.02, 0.02, 0.02, 1]);
    expect(dark, lessThan(90));
  });

  test(
    'models of the same shaders share their pipelines',
    skip: _skip,
    () async {
      final (built, pictures) = await readModel(car);
      Future<Drawing> drawing(String bundle) =>
          Drawing.of(bundle, built, pictures);
      final bundle = VmapModelLayer.shaderBundle;
      final one = await drawing(bundle), other = await drawing(bundle);
      expect(other.pipelines, same(one.pipelines));
      // One that is not there is looked for again.
      await expectLater(drawing('nowhere'), throwsA(anything));
      await expectLater(drawing('nowhere'), throwsA(anything));
    },
  );

  test(
    'a model is warmed up before it is in view, and has smooth edges only then',
    skip: _skip,
    () async {
      final scene = Scene(
        zoom: 18,
        block: const [0, 0, 1, 0, 1, 1],
        multisample: true,
      );
      addTearDown(scene.dispose);
      final empty = await scene.paint(const []);
      final layer = _Watched();
      final warm = await scene.paint([layer]);
      expect(layer.wasWarm.first, isFalse);
      expect(layer.isWarm, isTrue);
      expect(layer.needsSamples, isFalse);
      expect(Uint8List.sublistView(warm), Uint8List.sublistView(empty));
      layer.places = [VmapModelPlace(placeAt(2048, 2048))];
      expect(_red(await scene.paint([layer])), greaterThan(0));
      expect(layer.needsSamples, isTrue);
      layer.unload();
      expect(layer.needsSamples, isFalse);
      expect(scene.errors, isEmpty);
    },
  );

  test('a hundred cars are all there', skip: _skip, () async {
    final scene = Scene(zoom: 18, block: const [0, 0, 1, 0, 1, 1]);
    addTearDown(scene.dispose);
    final layer = VmapModelLayer(
      car,
      places: [VmapModelPlace(placeAt(2048, 2048))],
    );
    final one = _red(await scene.paint([layer]));
    layer.places = [
      for (var x = -5; x < 5; x++)
        for (var y = -5; y < 5; y++)
          VmapModelPlace(
            placeAt(2048 + x * 50, 2048 + y * 50),
            heading: x * 36,
          ),
    ];
    final many = _red(await scene.paint([layer], save: 'hundred'));
    expect(many, greaterThan(one * 60));
    expect(scene.errors, isEmpty);
  });

  test(
    'a model that cannot be read is told, and the map goes on',
    skip: _skip,
    () async {
      final scene = Scene();
      addTearDown(scene.dispose);
      final bad = VmapModelLayer(
        VmapModel.from(() => File('no such file').readAsBytes(), name: 'van'),
        places: [VmapModelPlace(placeAt(2048, 2160))],
      );
      final good = VmapModelLayer(
        car,
        places: [VmapModelPlace(placeAt(2048, 2160), heading: 90)],
      );
      final pixels = await scene.paint([bad, good]);
      expect(scene.errors.single, isA<VmapModelException>());
      expect('${scene.errors.single}', contains('van'));
      expect(_red(pixels), greaterThan(200));
    },
  );

  test('a large picture is made smaller as it is read', skip: _skip, () async {
    final (_, pictures) = await readModel(
      VmapModel.from(
        () async => fileOf(
          _tile({
            'pbrMetallicRoughness': {
              'baseColorTexture': {'index': 0},
            },
          }, png: await _png()),
        ),
        maxTextureSize: 4,
      ),
    );
    expect(pictures.single.width, 4);
    expect(pictures.single.levels.map((l) => l.length), [64, 16, 4]);
  });
}
