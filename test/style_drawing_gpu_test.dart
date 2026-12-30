@Tags(['gpu'])
library;

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/camera/view.dart';
import 'package:vmap/src/gpu/gpu_buffers.dart';
import 'package:vmap/src/gpu/gpu_map.dart';
import 'package:vmap/src/render/map_renderer.dart';
import 'package:vmap/src/stats.dart';
import 'package:vmap/src/style/expr.dart';
import 'package:vmap/src/style/style_model.dart';
import 'package:vmap/src/tiles/gpu_stream.dart';
import 'package:vmap/src/tiles/tile_builder.dart';
import 'package:vmap/src/tiles/tile_id.dart';
import 'package:vmap/src/tiles/tiles.dart';

import 'support/gpu.dart';
import 'support/mvt_fixture.dart' show polygon, tile;

const _side = 128;
const _white = {'fill-color': '#ffffff', 'fill-antialias': false};

/// A picture, with straight alpha, of [layers] over the one tile that fills
/// the view, whose layer `areas` holds [areas] as corners in tile units.
Future<Uint8List> _picture(
  List<Map<String, Object?>> layers, {
  Map<String, Object?> root = const {},
  List<List<int>> areas = const [
    [0, 0, 4096, 0, 4096, 4096, 0, 4096],
  ],
  double pitch = 0,
  int? passBytes,
  void Function(GpuMap map)? drawn,
}) async {
  final (library, _) = await gpuDevice();
  final heap = GpuHeap();
  final map = GpuMap.withShaders(library, heap);
  addTearDown(map.dispose);
  if (passBytes != null) map.debugPassBytes = passBytes;
  final sheet = StyleSheet.compile({
    'version': 8,
    ...root,
    'sources': {
      'mine': {
        'type': 'vector',
        'tiles': ['http://127.0.0.1:1/{z}/{x}/{y}'],
      },
    },
    'layers': [
      for (final (i, layer) in layers.indexed)
        {'id': '$i', 'source': 'mine', 'source-layer': 'areas', ...layer},
    ],
  });
  const id = TileId(14, 8191, 8191);
  final view = MapView(
    centerX: (id.x + 0.5) / (1 << id.z),
    centerY: (id.y + 0.5) / (1 << id.z),
    zoom: 14,
    width: _side.toDouble(),
    height: _side.toDouble(),
    pitch: pitch,
  );
  final world = view.worldSize, span = world / (1 << id.z);
  final draw = TileDraw(
    LoadedTile(
      id,
      TileBuilder(sheet, gpu: true).build(
        tile('areas', [
          for (final (i, area) in areas.indexed)
            (polygon, {'index': '$i'}, [area]),
        ]),
        14,
      ),
      sheet,
    ),
    -span / 2,
    -span / 2,
    span,
  );
  final clock = Stopwatch()..start();
  while (!map.makeReady(draw.tile, 1, clock, 1 << 40)) {}
  final frame = RenderFrame(
    view: view,
    origin: ui.Offset(view.centerX * world, view.centerY * world),
    sheet: sheet,
    fallback: const [[]],
    ideal: [
      [draw],
    ],
    context: EvalContext()..zoom = 14,
    styleZoom: 14,
    devicePixelRatio: 1,
    stats: VmapStats(),
    states: const [null],
    labelsVisible: false,
  );
  late ui.PictureRecorder recorder;
  for (var i = 0; i < 4; i++) {
    recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    await paintAfterGpu(map, heap, canvas, frame);
    map.presentUntil(canvas, sheet.runs.length);
  }
  drawn?.call(map);
  await gpuFinished();
  final image = await recorder.endRecording().toImage(_side, _side);
  final pixels = (await image.toByteData(
    format: ui.ImageByteFormat.rawStraightRgba,
  ))!;
  image.dispose();
  return Uint8List.sublistView(pixels);
}

List<int> _at(Uint8List picture, int x, int y) =>
    picture.sublist((y * _side + x) * 4, (y * _side + x) * 4 + 4);

Matcher _near(List<int> color) => pairwiseCompare<int, int>(
  color,
  (a, b) => (a - b).abs() <= 3,
  'within 3 of',
);

void main() {
  test(
    'a map of too much for one pass is the same drawn in several',
    skip: gpuSkip,
    () async {
      const layers = [
        {
          'type': 'fill',
          'paint': {'fill-color': '#3080c0'},
        },
        {
          'type': 'line',
          'paint': {'line-color': '#ffd020', 'line-width': 9},
        },
        {
          'type': 'fill-extrusion',
          'paint': {
            'fill-extrusion-color': '#c04020',
            'fill-extrusion-height': 300,
          },
        },
      ];
      const areas = [
        [300, 300, 3700, 500, 3300, 3600, 700, 3000],
      ];
      final whole = await _picture(
        layers,
        areas: areas,
        pitch: 45,
        drawn: (map) => expect(map.images, 1),
      );
      final parts = await _picture(
        layers,
        areas: areas,
        pitch: 45,
        passBytes: 1,
        drawn: (map) => expect(map.images, 3),
      );
      expect(whole.toSet().length, greaterThan(3));
      for (var i = 0; i < whole.length; i++) {
        expect(parts[i], closeTo(whole[i], 2), reason: 'byte $i');
      }
    },
  );

  for (final pitch in [0.0, 60.0]) {
    test(
      'plain fills and lines look the same with a pipeline of their own, '
      'tilted by $pitch',
      skip: gpuSkip,
      () async {
        final kept = GpuStream.drawBytes;
        addTearDown(() => GpuStream.drawBytes = kept);
        const layers = [
          {
            'type': 'fill',
            'paint': {'fill-color': '#3080c0', 'fill-opacity': 0.7},
          },
          {
            'type': 'line',
            'paint': {
              'line-color': '#ffd020',
              'line-width': 2,
              'line-gap-width': 6,
              'line-blur': 1,
            },
          },
          {
            'type': 'circle',
            'paint': {'circle-color': '#208040', 'circle-radius': 4},
          },
          {
            'type': 'line',
            'layout': {'line-join': 'round'},
            'paint': {
              'line-color': '#c02060',
              'line-width': 5,
              'line-offset': 7,
            },
          },
          {
            'type': 'fill',
            'paint': {
              'fill-color': '#a0f0a0',
              'fill-outline-color': '#000000',
              'fill-translate': [9, 5],
            },
          },
        ];
        final random = math.Random(1);
        int near(int v) => v + random.nextInt(700);
        final areas = [
          for (var y = 0; y < 4; y++)
            for (var x = 0; x < 4; x++)
              [
                for (final (dx, dy) in [
                  (0, 0),
                  (500, 0),
                  (500, 500),
                  (0, 500),
                ]) ...[near(x * 1000 + dx) - 300, near(y * 1000 + dy) - 300],
              ],
        ];
        Future<(Uint8List, double)> picture(
          int from,
          List<Map<String, Object?>> layers,
        ) async {
          GpuStream.drawBytes = from;
          late double bytes;
          final pixels = await _picture(
            layers,
            areas: areas,
            pitch: pitch,
            drawn: (map) => bytes = map.debugMostBytes,
          );
          return (pixels, bytes);
        }

        // A line with an offset is not drawn with it.
        final fit = [...layers]..removeAt(3);
        final (_, allBytes) = await picture(1 << 30, fit);
        final (_, plainBytes) = await picture(0, fit);
        expect(plainBytes, lessThan(allBytes * 0.7));
        final (all, _) = await picture(1 << 30, layers);
        final (plain, _) = await picture(0, layers);
        expect(all.toSet().length, greaterThan(50));
        for (var i = 0; i < all.length; i++) {
          expect(plain[i], closeTo(all[i], 1), reason: 'byte $i');
        }
      },
    );
  }

  test(
    'a large layer that does not show takes no vertices',
    skip: gpuSkip,
    () async {
      final many = [
        for (var i = 0; i < 2000; i++) [i, 0, i + 900, 0, i + 900, 900, i, 900],
      ];
      Future<int> images(double hiddenFrom) async {
        late int images;
        await _picture(
          [
            {'type': 'fill', 'minzoom': hiddenFrom, 'paint': _white},
            {'type': 'fill', 'paint': _white},
          ],
          areas: many,
          passBytes: 750000,
          drawn: (map) => images = map.images,
        );
        return images;
      }

      expect(await images(0), 2);
      expect(await images(14.5), 1);
    },
  );

  group('the sky\'s fog', skip: gpuSkip, () {
    const sky = {
      'sky': {
        'fog-color': '#ff0000',
        'horizon-color': '#ff0000',
        'fog-ground-blend': 0.2,
      },
    };
    const ground = {'type': 'fill', 'paint': _white};

    test('covers flat ground at the horizon and none of it nearby', () async {
      final picture = await _picture([ground], root: sky, pitch: 80);
      final view = MapView(
        centerX: 0.5,
        centerY: 0.5,
        zoom: 14,
        width: _side.toDouble(),
        height: _side.toDouble(),
        pitch: 80,
      );
      final far = _at(picture, 64, view.groundTopY.ceil());
      expect(far[0], greaterThan(250));
      expect(far[1], lessThan(40));
      expect(_at(picture, 64, 120), _near([255, 255, 255, 255]));
    });

    test('waits until the horizon is near the view', () async {
      final picture = await _picture([ground], root: sky, pitch: 60);
      for (final y in [48, 64, 120]) {
        expect(_at(picture, 64, y), _near([255, 255, 255, 255]));
      }
    });
  });

  group('buildings', skip: gpuSkip, () {
    Map<String, Object?> building(Map<String, Object?> paint) => {
      'type': 'fill-extrusion',
      'paint': {
        'fill-extrusion-color': '#ffffff',
        'fill-extrusion-height': 10,
        ...paint,
      },
    };
    const half = [
      [0, 0, 2048, 0, 2048, 4096, 0, 4096],
      [2048, 0, 4096, 0, 4096, 4096, 2048, 4096],
    ];

    test('are lit by the ambient light alone where none falls', () async {
      final picture = await _picture(
        [building(const {})],
        root: {
          'light': {
            'intensity': 0,
            'color': '#000000',
            'ambient-color': '#ff8000',
            'ambient-intensity': 0.5,
          },
        },
        pitch: 20,
      );
      expect(_at(picture, 64, 64), _near([131, 66, 0, 255]));
    });

    test('look the same drawn once where twice is a lot', () async {
      final layers = [
        {
          'type': 'fill',
          'paint': {'fill-color': '#3080c0'},
        },
        building(const {
          'fill-extrusion-height': 300,
          'fill-extrusion-opacity': 0.6,
        }),
      ];
      const apart = [
        [300, 300, 1700, 300, 1700, 3600, 300, 3600],
        [2100, 300, 3700, 300, 3700, 3600, 2100, 3600],
      ];
      late double most, least;
      final twice = await _picture(
        layers,
        areas: apart,
        pitch: 50,
        drawn: (map) => most = map.debugMostBytes,
      );
      final once = await _picture(
        layers,
        areas: apart,
        pitch: 50,
        passBytes: 6000,
        drawn: (map) => least = map.debugMostBytes,
      );
      expect(most, greaterThan(6000));
      expect(least, lessThan(6000));
      expect(twice.toSet().length, greaterThan(3));
      for (var i = 0; i < twice.length; i++) {
        expect(once[i], closeTo(twice[i], 2), reason: 'byte $i');
      }
    });

    test('may each have an opacity, and none is drawn at 0', () async {
      final picture = await _picture(
        [
          building({
            'fill-extrusion-opacity': [
              'match',
              ['get', 'index'],
              '0',
              0.5,
              0,
            ],
          }),
        ],
        areas: half,
        pitch: 20,
      );
      expect(_at(picture, 32, 64)[3], closeTo(128, 3));
      expect(_at(picture, 96, 64)[3], 0);
    });

    test('darken where their walls meet the ground', () async {
      final layer = {
        'fill-extrusion-height': 200,
        'fill-extrusion-vertical-gradient': false,
      };
      const block = [
        [1024, 1024, 3072, 1024, 3072, 2048, 1024, 2048],
      ];
      final plain = await _picture([building(layer)], areas: block, pitch: 60);
      final dark = await _picture(
        [
          building({
            ...layer,
            'fill-extrusion-ambient-occlusion-wall-intensity': 1,
            'fill-extrusion-ambient-occlusion-wall-radius': 100,
          }),
        ],
        areas: block,
        pitch: 60,
      );
      var foot = _side - 1;
      while (_at(plain, 64, foot)[3] < 255) {
        foot--;
      }
      foot -= 2;
      expect(_at(dark, 64, foot)[0], lessThan(_at(plain, 64, foot)[0] - 20));
      var top = 0;
      while (_at(plain, 64, top)[3] < 255) {
        top++;
      }
      expect(_at(dark, 64, top + 2), _at(plain, 64, top + 2));
    });
  });

  test(
    'a layer with a blend mode mixes with all below it',
    skip: gpuSkip,
    () async {
      Future<List<int>> mixed(String blend, [double opacity = 1]) async {
        final picture = await _picture([
          {
            'type': 'fill',
            'paint': {
              'fill-color': 'rgb(204, 128, 51)',
              'fill-antialias': false,
            },
          },
          {
            'type': 'fill',
            'paint': {
              'fill-color': 'rgb(128, 128, 255)',
              'fill-antialias': false,
              'fill-layer-blend': blend,
              'fill-layer-opacity': opacity,
            },
          },
        ]);
        return _at(picture, 64, 64);
      }

      expect(await mixed('normal'), _near([128, 128, 255, 255]));
      expect(await mixed('multiply'), _near([102, 64, 51, 255]));
      expect(await mixed('multiply', 0.5), _near([153, 96, 51, 255]));
      expect(await mixed('difference'), _near([76, 0, 204, 255]));
      expect(await mixed('plus-lighter'), _near([255, 255, 255, 255]));
    },
  );
}
