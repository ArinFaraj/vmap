@Tags(['gpu'])
library;

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/camera/view.dart';
import 'package:vmap/src/gpu/city_light.dart';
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

/// Draws a view of the line between two tiles.
class _Scene {
  _Scene._(this.map, this.heap);

  static Future<_Scene> open() async {
    final (library, _) = await gpuDevice();
    final heap = GpuHeap();
    final map = GpuMap.withShaders(library, heap);
    addTearDown(map.dispose);
    return _Scene._(map, heap);
  }

  final GpuMap map;
  final GpuHeap heap;
  final sheet = _sheet();
  final view = MapView(
    centerX: 0.5,
    centerY: (_west.y + 0.5) / (1 << _west.z),
    zoom: 16,
    width: _side.toDouble(),
    height: _side.toDouble(),
    pitch: 50,
  );
  final clock = Stopwatch()..start();

  /// The tile [id] with one building [side] units wide at [x] and [y].
  TileDraw draw(TileId id, int x, int y, int side, double sunk) {
    final span = view.worldSize / (1 << id.z);
    final d = TileDraw(
      LoadedTile(
        id,
        TileBuilder(sheet, gpu: true).build(
          tile('building', [
            (
              polygon,
              const {},
              [
                [x, y, x + side, y, x + side, y + side, x, y + side],
              ],
            ),
          ]),
          14,
        ),
        sheet,
      ),
      id.x * span - view.centerX * view.worldSize,
      id.y * span - view.centerY * view.worldSize,
      span,
    )..sunk = sunk;
    while (!map.makeReady(d.tile, 1, clock, 1 << 40)) {}
    return d;
  }

  /// The last of [frames] pictures of [draws].
  Future<Uint8List> picture(
    List<TileDraw> draws, {
    double shown = 1,
    int frames = 6,
  }) async {
    final world = view.worldSize;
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
      shown: shown,
    );
    late ui.PictureRecorder recorder;
    for (var i = 0; i < frames; i++) {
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
}

/// A picture of the line between two tiles, each with a building beside it
/// that is still [west] or [east] of its height in the ground, or null for
/// a tile with none.
Future<Uint8List> _picture({double? west, double? east}) async {
  final scene = await _Scene.open();
  return scene.picture([
    if (west != null) scene.draw(_west, 3820, 2010, 76, west),
    if (east != null) scene.draw(_east, 200, 2010, 76, east),
  ]);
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

  test(
    'buildings that fade in bring their shadow with them',
    skip: gpuSkip,
    () async {
      final scene = await _Scene.open();
      final bare = await scene.picture(const []);
      final draws = [scene.draw(_west, 3820, 2010, 76, 0)];
      final (whole, darkest) = _apart(await scene.picture(draws), bare);
      expect(whole, greaterThan(500));
      var before = 0;
      for (var i = 1; i <= 10; i++) {
        final left = 1 - i / 10;
        final picture = await scene.picture(draws, shown: i / 10, frames: 1);
        final (_, most) = _apart(picture, bare);
        expect(
          most,
          lessThanOrEqualTo(darkest * (1 - left * left) + 3),
          reason: '$i',
        );
        expect(most, greaterThanOrEqualTo(before), reason: '$i');
        before = most;
      }
    },
  );

  test(
    'shadows of tiles that come and go are as those of a map drawn at once',
    skip: gpuSkip,
    () async {
      final alone = await _picture(west: 0);
      final both = await _picture(west: 0, east: 0);
      final scene = await _Scene.open();
      final held = CityLight.remakesMs;
      addTearDown(() => CityLight.remakesMs = held);
      CityLight.remakesMs = 0;
      final west = scene.draw(_west, 3820, 2010, 76, 0);
      final east = scene.draw(_east, 200, 2010, 76, 0);
      expect(_apart(await scene.picture([west]), alone).$1, 0);
      expect(_apart(await scene.picture([west, east]), both).$1, 0);
      final bare = scene.draw(_east, 200, 2010, 0, 0);
      expect(bare.tile.extrusions, isEmpty);
      expect(_apart(await scene.picture([west, bare]), alone).$1, 0);
    },
  );

  test(
    'sharper tiles in place of rising ones keep the shadow waiting',
    skip: gpuSkip,
    () async {
      final scene = await _Scene.open();
      final held = CityLight.remakesMs;
      addTearDown(() => CityLight.remakesMs = held);
      CityLight.remakesMs = 1 << 30;
      final bare = await scene.picture(const []);
      final coarse = scene.draw(_west, 3820, 1940, 76, 0.95);
      await scene.picture([coarse]);
      final finer = scene.draw(
        TileId(15, _west.x * 2 + 1, _west.y * 2),
        3544,
        3880,
        152,
        0,
      );
      final last = <int>[];
      for (final sunk in [0.95, 0.9, 0.7, 0.4, 0.1, 0.0]) {
        coarse.sunk = finer.sunk = sunk;
        final before = await scene.picture([coarse], frames: 1);
        final after = await scene.picture([finer], frames: 1);
        expect(_apart(after, before).$2, lessThan(24), reason: '$sunk');
        last.add(_apart(after, bare).$2);
      }
      expect(last.first, lessThan(24));
      expect(last.last, greaterThan(60));
    },
  );
}
