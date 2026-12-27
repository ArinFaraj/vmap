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
import 'package:vmap/src/style/builtin_style.dart';
import 'package:vmap/src/style/expr.dart';
import 'package:vmap/src/style/palette.dart';
import 'package:vmap/src/style/style_model.dart';
import 'package:vmap/src/tiles/tile_builder.dart';
import 'package:vmap/src/tiles/tile_id.dart';
import 'package:vmap/src/tiles/tiles.dart';

import 'support/gpu.dart';
import 'support/mvt_fixture.dart' show polygon, tile;

const _side = 400,
    _west = TileId(14, 8191, 6553),
    _east = TileId(14, 8192, 6553);

StyleSheet _sheet() {
  final builtIn = builtInStyle(
    VmapPalette.light,
    tileJsonUrl: '',
    nameKeys: const ['name'],
  );
  return StyleSheet.compile({
    'version': 8,
    'metadata': builtIn['metadata'],
    'sky': builtIn['sky'],
    'sources': {
      'mine': {
        'type': 'vector',
        'tiles': ['http://127.0.0.1:1/{z}/{x}/{y}'],
      },
    },
    'layers': [
      {
        'id': 'building-3d',
        'type': 'fill-extrusion',
        'source': 'mine',
        'source-layer': 'building',
        'paint': {'fill-extrusion-height': 30},
      },
    ],
  });
}

/// A picture of the line between two tiles, each with a building beside it
/// that is still [west] or [east] of its height in the ground, or null for
/// a tile with none.
Future<Uint8List> _picture({double? west, double? east}) async {
  final (library, _) = await gpuDevice();
  final heap = GpuHeap();
  final map = GpuMap.withShaders(library, heap);
  addTearDown(map.dispose);
  final sheet = _sheet();
  final view = MapView(
    centerX: 0.5,
    centerY: (_west.y + 0.5) / (1 << _west.z),
    zoom: 16,
    width: _side.toDouble(),
    height: _side.toDouble(),
    pitch: 50,
  );
  final world = view.worldSize, span = world / (1 << _west.z);
  final clock = Stopwatch()..start();
  final draws = [
    for (final (id, sunk, x) in [(_west, west, 3820), (_east, east, 200)])
      if (sunk != null)
        TileDraw(
          LoadedTile(
            id,
            TileBuilder(sheet, gpu: true).build(
              tile('building', [
                (
                  polygon,
                  const {},
                  [
                    [x, 2010, x + 76, 2010, x + 76, 2086, x, 2086],
                  ],
                ),
              ]),
              14,
            ),
            sheet,
          ),
          identical(id, _west) ? -span : 0,
          -span / 2,
          span,
        )..sunk = sunk,
  ];
  for (final d in draws) {
    while (!map.makeReady(d.tile, 1, clock, 1 << 40)) {}
  }
  final frame = RenderFrame(
    view: view,
    origin: ui.Offset(view.centerX * world, view.centerY * world),
    sheet: sheet,
    fallback: const [[]],
    ideal: [draws],
    context: EvalContext()..zoom = 16,
    styleZoom: 16,
    devicePixelRatio: 1,
    stats: VmapStats(),
    states: const [null],
    labelsVisible: false,
  );
  late ui.PictureRecorder recorder;
  for (var i = 0; i < 6; i++) {
    recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    await paintAfterGpu(map, heap, canvas, frame);
    map.presentUntil(canvas, sheet.runs.length);
  }
  await gpuFinished();
  final image = await recorder.endRecording().toImage(_side, _side);
  final pixels = (await image.toByteData())!;
  image.dispose();
  return Uint8List.sublistView(pixels);
}

/// The pixels that differ by more than a step or two, and by how much the
/// alpha of the most different one does.
(int, int) _apart(Uint8List a, Uint8List b) {
  var count = 0, most = 0;
  for (var i = 0; i < a.length; i += 4) {
    var apart = 0;
    for (var k = 0; k < 4; k++) {
      apart = math.max(apart, (a[i + k] - b[i + k]).abs());
    }
    if (apart > 2) count++;
    most = math.max(most, apart);
  }
  return (count, most);
}

void main() {
  test(
    'buildings throw no shadow before they rise from the ground',
    skip: gpuSkip,
    () async {
      final bare = await _picture();
      expect(_apart(await _picture(west: 0), bare).$1, greaterThan(500));
      expect(_apart(await _picture(west: 1), bare).$1, 0);
    },
  );

  test(
    'the shadows of buildings that stand stay while others rise',
    skip: gpuSkip,
    () async {
      final alone = await _picture(west: 0);
      final both = await _picture(west: 0, east: 0);
      expect(_apart(both, alone).$1, greaterThan(500));
      expect(_apart(await _picture(west: 0, east: 1), alone).$1, 0);
    },
  );

  test('a shadow comes in as its building rises', skip: gpuSkip, () async {
    final both = await _picture(west: 0, east: 0);
    final nearly = await _picture(west: 0, east: 0.001);
    expect(_apart(nearly, both).$2, lessThan(24));
  });
}
