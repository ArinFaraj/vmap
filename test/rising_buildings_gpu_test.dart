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
import 'package:vmap/src/terrain/terrain.dart' show perMetreAt;
import 'package:vmap/src/tiles/tile_builder.dart';
import 'package:vmap/src/tiles/tile_id.dart';
import 'package:vmap/src/tiles/tiles.dart';

import 'support/gpu.dart';
import 'support/mvt_fixture.dart' show polygon, tile;

const _side = 400;
const _white = 0xFFFFFF, _grey = 0x808080;

StyleSheet _sheetWith(double riseOver) => StyleSheet.compile({
  'version': 8,
  'light': {'intensity': 0, 'vmap:rise-over': riseOver},
  'sources': {
    'mine': {
      'type': 'vector',
      'tiles': ['http://127.0.0.1:1/{z}/{x}/{y}'],
    },
  },
  'layers': [
    {
      'id': 'ground',
      'type': 'fill',
      'source': 'mine',
      'source-layer': 'land',
      'paint': {'fill-color': '#808080', 'fill-antialias': false},
    },
    {
      'id': 'houses',
      'type': 'fill-extrusion',
      'source': 'mine',
      'source-layer': 'house',
      'minzoom': 17,
      'paint': {
        'fill-extrusion-color': '#ffffff',
        'fill-extrusion-height': 30,
        'fill-extrusion-vertical-gradient': false,
      },
    },
  ],
});

/// A camera looking north at a house 60 metres wide, 30 high, on grey
/// ground around the middle of the screen.
final _view = MapView(
  centerX: 8192.5 / 16384,
  centerY: 8192.5 / 16384,
  zoom: 17.5,
  width: _side.toDouble(),
  height: _side.toDouble(),
  pitch: 50,
);
final double _metre = perMetreAt(_view);

/// The colour at a point [east] and [south] of the house's middle, [up]
/// above the ground, in metres.
typedef _Look = int Function(double east, double south, double up);

Future<_Look> _drawn(double riseOver) async {
  final sheet = _sheetWith(riseOver);
  final (library, _) = await gpuDevice();
  final heap = GpuHeap();
  final map = GpuMap.withShaders(library, heap);
  addTearDown(map.dispose);
  final c = _view.center;
  final origin = ui.Offset(c.x - _side / 2, c.y - _side / 2);
  final size = _view.worldSize / 16384;
  final half = 30 * _metre / size * 4096;
  final near = (2048 - half).round(), far = (2048 + half).round();
  final loaded = LoadedTile(
    const TileId(14, 8192, 8192),
    TileBuilder(sheet, gpu: true).build(
      // Two tiles' bytes in a row are one tile with both their layers.
      Uint8List.fromList([
        ...tile('land', [
          (
            polygon,
            const {},
            [
              [0, 0, 4096, 0, 4096, 4096, 0, 4096],
            ],
          ),
        ]),
        ...tile('house', [
          (
            polygon,
            const {},
            [
              [near, near, far, near, far, far, near, far],
            ],
          ),
        ]),
      ]),
      14,
    ),
    sheet,
  );
  final frame = RenderFrame(
    view: _view,
    origin: origin,
    sheet: sheet,
    fallback: const [[]],
    ideal: [
      [
        TileDraw(
          loaded,
          8192 * size - origin.dx,
          8192 * size - origin.dy,
          size,
        ),
      ],
    ],
    context: EvalContext()..zoom = 17.5,
    styleZoom: 17.5,
    devicePixelRatio: 1,
    stats: VmapStats(),
    states: const [null],
    labelsVisible: false,
  );
  final clock = Stopwatch()..start();
  while (!map.makeReady(loaded, 1, clock, 1 << 40)) {}
  late ui.PictureRecorder recorder;
  for (var i = 0; i < 40; i++) {
    recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    final again = await paintAfterGpu(map, heap, canvas, frame);
    map.presentUntil(canvas, frame.sheet.runs.length);
    if (!again) break;
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  final image = await recorder.endRecording().toImage(_side, _side);
  final ByteData pixels = (await image.toByteData())!;
  return (east, south, up) {
    _view.projectTo(c.x + east * _metre, c.y + south * _metre, up * _metre);
    final at = (_view.outY.floor() * _side + _view.outX.floor()) * 4;
    return pixels.getUint8(at) << 16 |
        pixels.getUint8(at + 1) << 8 |
        pixels.getUint8(at + 2);
  };
}

void main() {
  test(
    'buildings come out of the ground as the map zooms in',
    skip: gpuSkip,
    () async {
      // Half a level past the first zoom they show at.
      final whole = await _drawn(0), half = await _drawn(1);
      expect(whole(0, -29, 30), _white, reason: 'the far edge of the roof');
      expect(half(0, -29, 30), _grey);
      expect(half(0, -29, 15), _white);
      final almost = await _drawn(0.5);
      expect(almost(0, -29, 30), _white);
    },
  );
}
