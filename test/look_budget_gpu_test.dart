@Tags(['gpu'])
library;

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/camera/view.dart';
import 'package:vmap/src/gpu/gpu_buffers.dart';
import 'package:vmap/src/gpu/gpu_map.dart';
import 'package:vmap/src/gpu/gpu_shim/gpu.dart' as gpu;
import 'package:vmap/src/gpu/terrain_drape.dart';
import 'package:vmap/src/render/map_renderer.dart';
import 'package:vmap/src/stats.dart';
import 'package:vmap/src/style/builtin_style.dart';
import 'package:vmap/src/style/expr.dart';
import 'package:vmap/src/style/palette.dart';
import 'package:vmap/src/style/style_model.dart';
import 'package:vmap/src/terrain/dem_tile.dart';
import 'package:vmap/src/terrain/terrain.dart';
import 'package:vmap/src/tiles/tile_builder.dart';
import 'package:vmap/src/tiles/tile_id.dart';
import 'package:vmap/src/tiles/tiles.dart';

import 'support/gpu.dart';
import 'support/mvt_fixture.dart' show polygon, tile;

/// One layer of buildings, with the built in style's look or without.
StyleSheet _sheet({required bool look}) {
  final builtIn = builtInStyle(
    VmapPalette.light,
    tileJsonUrl: '',
    nameKeys: const ['name'],
  );
  return StyleSheet.compile({
    'version': 8,
    if (look) 'metadata': builtIn['metadata'],
    if (look) 'sky': builtIn['sky'],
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
        'paint': {'fill-extrusion-height': 40},
      },
    ],
  });
}

/// [sheet] over one tile with one building in the middle of the view.
RenderFrame _frame(
  StyleSheet sheet, {
  double globeness = 0,
  ui.Size size = const ui.Size(64, 64),
  double pitch = 50,
  double bearing = 0,
  Terrain? terrain,
  bool buildings = true,
  List<List<RasterPiece>> rasters = const [],
}) {
  const id = TileId(14, 6553, 6553);
  final view = MapView(
    centerX: (id.x + 0.5) / (1 << id.z),
    centerY: (id.y + 0.5) / (1 << id.z),
    zoom: 16,
    width: size.width,
    height: size.height,
    pitch: pitch,
    bearing: bearing,
    globeness: globeness,
  );
  final world = view.worldSize, span = world / (1 << id.z);
  final origin = ui.Offset(view.centerX * world, view.centerY * world);
  final built = TileBuilder(sheet, gpu: true).build(
    tile('building', [
      (
        polygon,
        const {},
        [
          [1900, 1900, 2200, 1900, 2200, 2200, 1900, 2200],
        ],
      ),
    ]),
    14,
  );
  return RenderFrame(
    view: view,
    origin: origin,
    sheet: sheet,
    fallback: const [[]],
    ideal: [
      [
        if (buildings)
          TileDraw(LoadedTile(id, built, sheet), -span / 2, -span / 2, span),
      ],
    ],
    context: EvalContext()..zoom = 16,
    styleZoom: 16,
    devicePixelRatio: 1,
    stats: VmapStats(),
    states: const [null],
    labelsVisible: false,
    terrain: terrain,
    rasters: rasters,
  );
}

void main() {
  test(
    'a flat map comes to rest after a globe left with its ground half drawn',
    skip: gpuSkip,
    () async {
      final (library, _) = await gpuDevice();
      final heap = GpuHeap();
      final map = GpuMap.withShaders(library, heap);
      addTearDown(map.dispose);
      Future<bool> paint(RenderFrame frame) async {
        final canvas = ui.Canvas(ui.PictureRecorder());
        final again = await paintAfterGpu(map, heap, canvas, frame);
        map.presentUntil(canvas, frame.sheet.runs.length);
        return again;
      }

      final flat = _frame(_sheet(look: false), buildings: false);
      final clock = Stopwatch()..start();
      while ((await paint(flat) || map.drawsAhead) &&
          clock.elapsed.inSeconds < 10) {}
      expect(await paint(flat), isFalse);

      final recorder = ui.PictureRecorder();
      ui.Canvas(recorder).drawPaint(ui.Paint());
      final image = await recorder.endRecording().toImage(4, 4);
      addTearDown(image.dispose);
      final globe = _frame(
        _sheet(look: false),
        globeness: 1,
        buildings: false,
        rasters: [
          [
            (
              image: image,
              source: const ui.Rect.fromLTWH(0, 0, 4, 4),
              target: const ui.Rect.fromLTWH(-1e5, -1e5, 2e5, 2e5),
              opacity: 1.0,
              filter: const ui.ColorFilter.linearToSrgbGamma(),
              smooth: true,
              shade: null,
              meanwhile: null,
            ),
          ],
        ],
      );
      expect(await paint(globe), isTrue);
      expect(await paint(flat), isFalse);
    },
  );

  test(
    'the shadows are let go when the map shows the globe or another style',
    skip: gpuSkip,
    () async {
      final (library, _) = await gpuDevice();
      final heap = GpuHeap();
      final map = GpuMap.withShaders(library, heap);
      addTearDown(map.dispose);
      final clock = Stopwatch()..start();
      Future<void> paint(RenderFrame frame) async {
        for (final d in frame.ideal.single) {
          while (!map.makeReady(d.tile, 1, clock, 1 << 40)) {}
        }
        for (var i = 0; i < 3; i++) {
          final canvas = ui.Canvas(ui.PictureRecorder());
          await paintAfterGpu(map, heap, canvas, frame);
          map.presentUntil(canvas, frame.sheet.runs.length);
        }
      }

      final city = _frame(_sheet(look: true));
      await paint(city);
      expect(map.holdsLight, isTrue);
      await paint(_frame(_sheet(look: true), globeness: 1));
      expect(map.holdsLight, isFalse);

      await paint(city);
      expect(map.holdsLight, isTrue);
      expect(map.makesLight, isTrue);
      for (var turned = 1; turned <= 12; turned++) {
        await Future<void>.delayed(const Duration(milliseconds: 220));
        await paint(_frame(_sheet(look: true), bearing: turned * 0.01));
      }
      expect(map.makesLight, isTrue, reason: 'the map still moves');
      await Future<void>.delayed(const Duration(milliseconds: 2200));
      expect(map.makesLight, isFalse, reason: 'none was made for a while');
      expect(map.holdsLight, isTrue);
      await paint(_frame(_sheet(look: false)));
      expect(map.holdsLight, isFalse);
    },
  );

  test(
    "a style's light is warmed up before a building stands",
    skip: gpuSkip,
    () async {
      final (library, _) = await gpuDevice();
      Future<bool> warm({required bool look}) async {
        final heap = GpuHeap();
        final map = GpuMap.withShaders(library, heap);
        addTearDown(map.dispose);
        final frame = _frame(_sheet(look: look), buildings: false);
        final clock = Stopwatch()..start();
        for (
          var i = 0;
          look ? !map.lightWarm && clock.elapsed.inSeconds < 10 : i < 12;
          i++
        ) {
          final canvas = ui.Canvas(ui.PictureRecorder());
          await paintAfterGpu(map, heap, canvas, frame);
          map.presentUntil(canvas, frame.sheet.runs.length);
        }
        expect(map.holdsLight, isFalse);
        return map.lightWarm;
      }

      expect(await warm(look: true), isTrue);
      expect(await warm(look: false), isFalse);
    },
  );

  test('a tile of ground has no more cells than heights or than its size', () {
    expect(Drape.cellsFor(64, 1024), 64);
    expect(Drape.cellsFor(64, 256), 32);
    expect(Drape.cellsFor(32, 1024), 32);
    expect(Drape.cellsFor(256, 1024), 128);
    expect(Drape.cellsFor(0, 1024), 8);
  });

  test(
    "a built in style's ground is held to the screen's size",
    skip: gpuSkip,
    () async {
      final heights = DemTiles()
        ..add(
          const TileId(0, 0, 0),
          DemTile.decode(Uint8List(64 * 64 * 4), 64, terrarium: false),
        );
      final (_, device) = await gpuDevice();
      RenderFrame ground(ui.Size size, double pitch, {bool look = true}) =>
          _frame(
            _sheet(look: look),
            size: size,
            pitch: pitch,
            terrain: Terrain(heights, 1, 0, 0),
          );
      int height(Drape drape, RenderFrame frame) {
        device.blocks.frame
          ..[26] = 1
          ..[27] = 1;
        device.paints.begin(frame);
        drape.drawAtlas(<gpu.CommandBuffer>[], frame);
        return drape.atlasHeight;
      }

      const phone = ui.Size(1080, 2000);
      final drape = Drape(device);
      expect(height(drape, ground(phone, 68)), 2048);
      expect(height(Drape(device), ground(phone, 68, look: false)), 4096);
      final small = ground(const ui.Size(200, 200), 0);
      for (var i = 0; i < 480; i++) {
        height(drape, small);
      }
      expect(drape.atlasHeight, 1024, reason: 'an empty page is let go');
    },
  );
}
