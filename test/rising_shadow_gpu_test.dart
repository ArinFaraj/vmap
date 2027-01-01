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
import 'package:vmap/src/gpu/slow_gpu.dart';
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
  _Scene._(this.map, this.heap, this.slow);

  static Future<_Scene> open() async {
    final (library, _) = await gpuDevice();
    final heap = GpuHeap();
    final slow = SlowGpu();
    final map = GpuMap.withShaders(library, heap, slow: slow);
    addTearDown(map.dispose);
    return _Scene._(map, heap, slow);
  }

  final SlowGpu slow;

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
  TileDraw draw(
    TileId id,
    int x,
    int y,
    int side,
    double sunk, {
    StyleSheet? of,
  }) {
    final span = view.worldSize / (1 << id.z);
    final d = TileDraw(
      LoadedTile(
        id,
        TileBuilder(of ?? sheet, gpu: true).build(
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
        of ?? sheet,
      ),
      id.x * span - view.centerX * view.worldSize,
      id.y * span - view.centerY * view.worldSize,
      span,
    )..sunk = sunk;
    while (!map.makeReady(d.tile, 1, clock, 1 << 40)) {}
    return d;
  }

  /// What the vertices of each frame of the last [picture] handed on.
  final List<double> bytes = [];

  /// The last of [frames] pictures of [draws], fading from [before].
  Future<Uint8List> picture(
    List<TileDraw> draws, {
    double shown = 1,
    int frames = 6,
    TilesBefore? before,
    List<TileDraw> far = const [],
    Duration apart = Duration.zero,
  }) async {
    final world = view.worldSize;
    final frame = RenderFrame(
      view: view,
      origin: ui.Offset(view.centerX * world, view.centerY * world),
      sheet: sheet,
      fallback: const [[]],
      ideal: [draws],
      farBuildings: far.isEmpty
          ? null
          : FarBuildings(view.buildingReach(variableZoom: true)!, [far]),
      context: EvalContext()..zoom = 16,
      styleZoom: 16,
      devicePixelRatio: 1,
      stats: VmapStats(),
      states: const [null],
      labelsVisible: false,
      shown: shown,
      before: before,
    );
    bytes.clear();
    late ui.PictureRecorder recorder;
    for (var i = 0; i < frames; i++) {
      if (apart > Duration.zero) await Future<void>.delayed(apart);
      recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);
      await paintAfterGpu(map, heap, canvas, frame);
      map.presentUntil(canvas, sheet.runs.length);
      bytes.add(map.debugFrameBytes);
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

  test(
    'a GPU found too slow has its shadows fade out',
    skip: gpuSkip,
    () async {
      final bare = await _Scene.open();
      bare.slow.find();
      final without = await bare.picture([bare.draw(_west, 3820, 2010, 76, 0)]);
      final scene = await _Scene.open();
      final draws = [scene.draw(_west, 3820, 2010, 76, 0)];
      final (shaded, darkest) = _apart(await scene.picture(draws), without);
      expect(shaded, greaterThan(500));
      scene.slow.find();
      final left = [
        for (var i = 0; i < 7; i++)
          _apart(
            await scene.picture(
              draws,
              frames: 1,
              apart: Duration(milliseconds: i == 0 ? 0 : 100),
            ),
            without,
          ).$2,
      ];
      expect(left.first, greaterThan(darkest * 0.7));
      expect(left.any((l) => l > darkest * 0.1 && l < darkest * 0.9), isTrue);
      expect(left, orderedEquals([...left]..sort((a, b) => b - a)));
      expect(left.last, 0);
    },
  );

  test('shadows are made where frames take seconds', skip: gpuSkip, () async {
    final own = await _picture(west: 0);
    final scene = await _Scene.open();
    final late = await scene.picture([
      scene.draw(_west, 3820, 2010, 76, 0),
    ], apart: const Duration(milliseconds: 2100));
    expect(_apart(late, own).$1, 0);
  });

  test(
    'shadows show while tiles go on coming in slow frames',
    skip: gpuSkip,
    () async {
      final own = await _picture(west: 0);
      final scene = await _Scene.open();
      late Uint8List last;
      for (var i = 0; i < 8; i++) {
        last = await scene.picture(
          [scene.draw(_west, 3820, 2010, 76, 0)],
          frames: 1,
          apart: const Duration(milliseconds: 300),
        );
      }
      expect(_apart(last, own).$1, 0);
    },
  );

  test('shadows of a new place are made over frames', skip: gpuSkip, () async {
    final scene = await _Scene.open();
    await scene.picture(const []);
    await scene.picture([
      scene.draw(_west, 3820, 2010, 76, 0),
      scene.draw(_east, 200, 2010, 76, 0),
    ]);
    final least = scene.bytes.reduce(math.min);
    final more = [for (final b in scene.bytes) b - least];
    final all = more.reduce((a, b) => a + b);
    expect(all, greaterThan(0));
    expect(more.reduce(math.max), lessThan(all * 0.4));
  });

  test(
    'tiles of the style before cast shadows until others come',
    skip: gpuSkip,
    () async {
      final own = await _picture(west: 0);
      final scene = await _Scene.open();
      final old = scene.draw(_west, 3820, 2010, 76, 0, of: _sheet());
      expect(_apart(await scene.picture([old]), own).$1, 0);
    },
  );

  test(
    'shadows leave with buildings that are not drawn any more',
    skip: gpuSkip,
    () async {
      final alone = await _picture(west: 0);
      final scene = await _Scene.open();
      final held = CityLight.remakesMs;
      addTearDown(() => CityLight.remakesMs = held);
      CityLight.remakesMs = 1 << 30;
      final west = scene.draw(_west, 3820, 2010, 76, 0);
      final east = scene.draw(_east, 200, 2010, 76, 0);
      await scene.picture([west, east]);
      expect(_apart(await scene.picture([west]), alone).$1, 0);
    },
  );

  test('only buildings that rise are drawn twice', skip: gpuSkip, () async {
    final scene = await _Scene.open();
    final west = scene.draw(_west, 3820, 2010, 76, 0);
    final east = scene.draw(_east, 200, 2010, 76, 0);
    await scene.picture([west, east]);
    final whole = scene.bytes.last;
    final held = CityLight.remakesMs;
    addTearDown(() => CityLight.remakesMs = held);
    CityLight.remakesMs = 1 << 30;
    east.sunk = 0.8;
    await scene.picture([west, east]);
    expect(scene.bytes.last, closeTo(whole * 1.5, whole * 0.01));
  });

  test(
    'where a frame is a lot for the GPU, buildings do not fade',
    skip: gpuSkip,
    () async {
      final scene = await _Scene.open();
      final now = [scene.draw(_west, 3820, 2010, 76, 0)];
      final still = await scene.picture(now);
      final once = scene.bytes.last;
      final before = TilesBefore(
        [
          [scene.draw(_west, 3820, 2010, 76, 0)],
        ],
        const [[]],
        const [[]],
        0.5,
      );
      await scene.picture(now, before: before);
      expect(scene.bytes.last, closeTo(once * 2, once * 0.01));
      scene.map.debugPassBytes = (once * 1.5).round();
      final fading = await scene.picture(now, before: before);
      expect(scene.bytes.last, closeTo(once, once * 0.01));
      expect(_apart(fading, still).$1, 0);
      scene.map.debugPassBytes = 96 << 20;
      await scene.picture(now, before: before);
      expect(scene.bytes.last, closeTo(once, once * 0.01));
    },
  );

  test(
    'distant buildings come in where only the ground fades',
    skip: gpuSkip,
    () async {
      final scene = await _Scene.open();
      final near = [scene.draw(_west, 3820, 2010, 76, 0)];
      final far = [scene.draw(_east, 200, 2010, 76, 0)];
      Future<Uint8List> at(double? mix, {bool there = false}) => scene.picture(
        near,
        far: far,
        before: mix == null
            ? null
            : TilesBefore([near], const [[]], [
                if (there) far else const [],
              ], mix),
      );
      final whole = await at(null);
      scene.map.debugPassBytes = (scene.bytes.last * 1.75).round();
      final (_, early) = _apart(await at(0.1), whole);
      final (_, late) = _apart(await at(0.9), whole);
      expect(early, greaterThan(100));
      expect(late, inInclusiveRange(3, early ~/ 3));
      expect(_apart(await at(0.1, there: true), whole).$1, 0);
    },
  );

  test(
    'distant buildings that fade in bring their shadow with them',
    skip: gpuSkip,
    () async {
      final scene = await _Scene.open();
      final held = CityLight.remakesMs;
      addTearDown(() => CityLight.remakesMs = held);
      CityLight.remakesMs = 0;
      final near = [scene.draw(_west, 3820, 2010, 76, 0)];
      final far = [scene.draw(_east, 200, 2010, 76, 0)];
      final none = await scene.picture(near);
      final all = await scene.picture(near, far: far);
      Future<Uint8List> at(double mix) => scene.picture(
        near,
        far: far,
        before: TilesBefore([near], const [[]], const [[]], mix),
      );
      expect(_apart(await at(0), none).$1, 0);
      var least = 0;
      for (final mix in [0.1, 0.3, 0.5, 0.8]) {
        final (_, most) = _apart(await at(mix), none);
        // As much of the building as came in, over ground that is not darker
        // than that much of its shade.
        final laid = 255 * (1 - (1 - mix) * (1 - mix * mix));
        expect(most, lessThanOrEqualTo(laid + 3), reason: '$mix');
        expect(most, greaterThanOrEqualTo(least), reason: '$mix');
        least = most;
      }
      expect(_apart(await scene.picture(near, far: far), all).$1, 0);
    },
  );

  test(
    'shade waits where only a part of the ground had buildings before',
    skip: gpuSkip,
    () async {
      final scene = await _Scene.open();
      final held = CityLight.remakesMs;
      addTearDown(() => CityLight.remakesMs = held);
      CityLight.remakesMs = 0;
      final whole = scene.draw(_east, 200, 2010, 76, 0);
      final part = scene.draw(
        TileId(15, _east.x * 2 + 1, _east.y * 2 + 1),
        3000,
        3000,
        76,
        0,
      );
      final none = await scene.picture([part]);
      for (final far in [true, false]) {
        final before = TilesBefore(
          [
            [part],
          ],
          const [[]],
          const [[]],
          0,
        );
        final first = far
            ? await scene.picture(const [], far: [whole], before: before)
            : await scene.picture([whole], before: before);
        expect(_apart(first, none).$1, 0, reason: 'far: $far');
      }
    },
  );

  test(
    'shade goes where others stand on only a part of the ground',
    skip: gpuSkip,
    () async {
      final scene = await _Scene.open();
      final whole = scene.draw(_east, 200, 2010, 76, 0);
      final part = scene.draw(
        TileId(15, _east.x * 2 + 1, _east.y * 2 + 1),
        3000,
        3000,
        76,
        0,
      );
      final none = await scene.picture([part]);
      expect(_apart(await scene.picture([whole]), none).$1, greaterThan(100));
      expect(_apart(await scene.picture([part]), none).$1, 0);
    },
  );

  for (final remakes in [0, 1 << 30]) {
    test(
      'where frames are slow, shade goes with its buildings, '
      '${remakes == 0 ? 'made again at once' : 'or waits for them'}',
      skip: gpuSkip,
      () async {
        final held = CityLight.remakesMs;
        addTearDown(() => CityLight.remakesMs = held);
        CityLight.remakesMs = remakes;
        final alone = await _picture(west: 0);
        final scene = await _Scene.open();
        final west = scene.draw(_west, 3820, 2010, 76, 0);
        final east = scene.draw(_east, 200, 2010, 76, 0);
        Future<Uint8List> next(List<TileDraw> draws) => scene.picture(
          draws,
          frames: 1,
          apart: const Duration(milliseconds: 150),
        );
        await scene.picture([west, east]);
        expect(_apart(await next([west]), alone).$1, 0);
        await next([west, east]);
        expect(_apart(await next([west]), alone).$1, 0);
      },
    );
  }
}
