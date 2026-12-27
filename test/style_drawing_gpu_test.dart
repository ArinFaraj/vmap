@Tags(['gpu'])
library;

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
}) async {
  final (library, _) = await gpuDevice();
  final heap = GpuHeap();
  final map = GpuMap.withShaders(library, heap);
  addTearDown(map.dispose);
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
}
