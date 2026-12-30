@Tags(['gpu'])
library;

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/camera/view.dart';
import 'package:vmap/src/gpu/gpu_buffers.dart';
import 'package:vmap/src/gpu/gpu_map.dart';
import 'package:vmap/src/gpu/gpu_shim/gpu.dart' as gpu;
import 'package:vmap/src/gpu/terrain_drape.dart';
import 'package:vmap/src/moving/map_layer.dart';
import 'package:vmap/src/platform.dart';
import 'package:vmap/src/raster/raster_dem.dart' show pictureOfSlopes;
import 'package:vmap/src/raster/shade_light.dart';
import 'package:vmap/src/render/map_renderer.dart';
import 'package:vmap/src/stats.dart';
import 'package:vmap/src/style/expr.dart';
import 'package:vmap/src/style/sprites.dart';
import 'package:vmap/src/style/style_model.dart';
import 'package:vmap/src/terrain/dem_tile.dart';
import 'package:vmap/src/terrain/terrain.dart';
import 'package:vmap/src/tiles/tile_builder.dart';
import 'package:vmap/src/tiles/tile_id.dart';
import 'package:vmap/src/tiles/tiles.dart';

import 'support/gpu.dart';
import 'support/mvt_fixture.dart' show polygon, tile;

const _red = 0xFFFF0000, _green = 0xFF00FF00, _blue = 0xFF0000FF;

const _side = 64.0;

class _Laid implements LaidLayer {
  @override
  int stampOver(ui.Rect ground, double pixel) => 0;

  @override
  void drawOnGround(
    gpu.RenderPass pass,
    MapView view,
    ui.Offset origin,
    Float64List clip,
    ui.Rect ground,
    double pixel,
  ) {}
}

Map<String, Object?> _fill(String id, String color, [Object? whole]) => {
  'id': id,
  'type': 'fill',
  'source': 'mine',
  'source-layer': 'land',
  'paint': {
    'fill-color': color,
    'fill-antialias': false,
    'fill-layer-opacity': ?whole,
  },
};

const _shade = {'id': 'shade', 'type': 'hillshade', 'source': 'dem'};

StyleSheet _sheet(List<Map<String, Object?>> layers, {bool globe = false}) =>
    StyleSheet.compile({
      'version': 8,
      if (globe) 'projection': {'type': 'globe'},
      'sources': {
        'mine': {
          'type': 'vector',
          'tiles': ['http://127.0.0.1:1/{z}/{x}/{y}'],
        },
        'dem': {
          'type': 'raster-dem',
          'tiles': ['http://127.0.0.1:1/{z}/{x}/{y}.png'],
        },
      },
      'layers': layers,
    });

/// Flat ground under [sheet]'s layers, each covering the view, its raster
/// layers all [picture], lit by [shade] when it is one of slopes.
RenderFrame _frame(
  StyleSheet sheet,
  ui.Image picture, {
  PieceShade? shade,
  bool globe = false,
  SpriteSheet? sprites,
}) {
  final view = MapView(
    centerX: 0.4,
    centerY: 0.4,
    zoom: 1,
    width: _side,
    height: _side,
    pitch: 20,
    globeness: globe ? 1 : 0,
  );
  final world = view.worldSize;
  final origin = ui.Offset(0.4 * world - _side / 2, 0.4 * world - _side / 2);
  final land = tile('land', [
    (
      polygon,
      const {},
      [
        [0, 0, 4096, 0, 4096, 4096, 0, 4096],
      ],
    ),
  ]);
  final loaded = LoadedTile(
    const TileId(0, 0, 0),
    TileBuilder(sheet, gpu: true).build(land, 0),
    sheet,
  );
  final heights = DemTiles()
    ..add(
      const TileId(0, 0, 0),
      DemTile.decode(
        Uint8List(64 * 64 * 4)..fillRange(0, 64 * 64 * 4, 128),
        64,
        terrarium: true,
      ),
    );
  return RenderFrame(
    view: view,
    origin: origin,
    sheet: sheet,
    fallback: const [[]],
    ideal: [
      [TileDraw(loaded, -origin.dx, -origin.dy, world)],
    ],
    context: EvalContext()..zoom = 1,
    styleZoom: 1,
    devicePixelRatio: 1,
    stats: VmapStats(),
    terrain: globe ? null : Terrain(heights, 1, 0, 32896),
    states: const [null],
    rasters: [
      for (final _ in sheet.rasters)
        [
          (
            image: picture,
            source: const ui.Rect.fromLTWH(0, 0, 4, 4),
            target: ui.Rect.fromLTWH(-origin.dx, -origin.dy, world, world),
            opacity: 1,
            filter: null,
            smooth: true,
            meanwhile: null,
            shade: shade,
          ),
        ],
    ],
    labelsVisible: false,
    sprites: sprites,
  );
}

Future<ui.Image> _picture() {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawColor(const ui.Color(_blue), ui.BlendMode.src);
  return recorder.endRecording().toImage(4, 4);
}

/// The colour in the middle of raised ground wearing [layers], or under
/// [lights] in turn the slopes [picture] holds, once it wears the last.
Future<int> _drawn(
  List<Map<String, Object?>> layers, {
  ui.Image? picture,
  List<PieceShade?> lights = const [null],
  bool globe = false,
  Map<String, SpriteImage>? sprites,
}) async {
  final (library, _) = await gpuDevice();
  final heap = GpuHeap();
  final map = GpuMap.withShaders(library, heap);
  addTearDown(map.dispose);
  final sheet = _sheet(layers, globe: globe);
  final worn = picture ?? await _picture();
  final named = sprites == null ? null : SpriteSheet(worn, sprites);
  late ui.PictureRecorder recorder;
  for (final light in lights) {
    final frame = _frame(
      sheet,
      worn,
      shade: light,
      globe: globe,
      sprites: named,
    );
    final clock = Stopwatch()..start();
    for (final d in frame.ideal.single) {
      while (!map.makeReady(d.tile, 1, clock, 1 << 40)) {}
    }
    for (var i = 0; i < 40; i++) {
      recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);
      final again = await paintAfterGpu(map, heap, canvas, frame);
      map.presentUntil(canvas, frame.sheet.runs.length);
      if (!again) break;
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
  }
  await gpuFinished();
  final image = await recorder.endRecording().toImage(
    _side.toInt(),
    _side.toInt(),
  );
  final pixels = (await image.toByteData())!;
  final at = (_side.toInt() * _side ~/ 2 + _side ~/ 2) * 4;
  return pixels.getUint8(at + 3) << 24 |
      pixels.getUint8(at) << 16 |
      pixels.getUint8(at + 1) << 8 |
      pixels.getUint8(at + 2);
}

void main() {
  for (final (name, globe) in [('raised ground', false), ('the globe', true)]) {
    test(
      'over $name a pattern shows once its pixels are on the GPU',
      skip: gpuSkip,
      () async {
        const pattern = {
          'id': 'background',
          'type': 'background',
          'paint': {'background-pattern': 'blue'},
        };
        final sprites = {
          'blue': SpriteImage(const ui.Rect.fromLTWH(0, 0, 4, 4), 4, 4, 1),
        };
        expect(await _drawn([pattern], globe: globe, sprites: sprites), _blue);
        final fill = {
          'id': 'fill',
          'type': 'fill',
          'source': 'mine',
          'source-layer': 'land',
          'paint': {'fill-pattern': 'blue'},
        };
        expect(await _drawn([fill], globe: globe, sprites: sprites), _blue);
      },
    );

    test(
      'over $name a raster layer keeps its place among the fills',
      skip: gpuSkip,
      () async {
        final red = _fill('a', '#f00'), green = _fill('b', '#0f0');
        expect(await _drawn([red, _shade], globe: globe), _blue);
        expect(await _drawn([_shade, red], globe: globe), _red);
        expect(await _drawn([red, _shade, green], globe: globe), _green);
      },
    );

    test(
      'over $name a background keeps its place above a fill',
      skip: gpuSkip,
      () async {
        const background = {
          'id': 'ground',
          'type': 'background',
          'paint': {'background-color': '#00f'},
        };
        final layers = [_fill('a', '#f00'), background];
        expect(await _drawn(layers, globe: globe), _blue);
      },
    );
  }

  test(
    'over raised ground slopes are lit as ShadeLight lights them, and again '
    'when the light turns',
    skip: gpuSkip,
    () async {
      final slopes = await imageFromRgba(
        pictureOfSlopes(
          Uint8List.fromList([
            for (var i = 0; i < 16; i++) ...[200, 100],
          ]),
        ),
        4,
        4,
      );
      for (final (method, name) in ShadeLight.methods.indexed) {
        ShadeLight from(double direction) => ShadeLight(
          method: method,
          intensity: 0.6,
          accent: const [0.1, 0.2, 0.05, 0.4],
          lights: [
            for (final more in [0, 100]) ...[
              (direction + more) * math.pi / 180, 0.6, //
              0.1, 0.05, 0.3, 0.8, //
              0.9, 0.8, 0.5, 0.9, //
            ],
          ],
        );
        PieceShade over(ShadeLight light) => (light: light, north: 0, south: 0);
        for (final lights in [
          [from(300)],
          [from(300), from(80)],
        ]) {
          final want = List.filled(4, 0.0);
          lights.last.shade((200 - 128) / 255 * 8, (100 - 128) / 255 * 8, want);
          final got = await _drawn(
            [_shade],
            picture: slopes,
            lights: [for (final light in lights) over(light)],
          );
          for (final (k, shift) in [16, 8, 0, 24].indexed) {
            expect(
              got >> shift & 255,
              closeTo(want[k].clamp(0, 1) * 255, 3),
              reason: '$name channel $k',
            );
          }
        }
      }
    },
  );

  test(
    'a layer drawn whole at an opacity keeps its place too',
    skip: gpuSkip,
    () async {
      final mixed = await _drawn([_shade, _fill('a', '#f00', 0.5)]);
      expect(mixed >> 16 & 255, closeTo(128, 2));
      expect(mixed & 255, closeTo(128, 2));
      expect(await _drawn([_fill('a', '#f00', 0.5), _shade]), _blue);
    },
  );

  test(
    'the second atlas is made only for a layer drawn whole at an opacity',
    skip: gpuSkip,
    () async {
      final picture = await _picture();
      Future<bool> second(Object? whole) async {
        final (_, device) = await gpuDevice();
        final frame = _frame(_sheet([_fill('a', '#f00', whole)]), picture);
        device.blocks.frame
          ..[26] = 1
          ..[27] = 1;
        device.paints.begin(frame);
        final drape = Drape(device);
        final buffers = <gpu.CommandBuffer>[];
        drape.drawAtlas(buffers, frame);
        expect(buffers, isNotEmpty);
        return drape.hasLayerPage;
      }

      expect(await second(null), isFalse);
      expect(await second(1), isFalse);
      expect(await second(0), isFalse);
      expect(await second(0.5), isTrue);
    },
  );

  test(
    'the globe takes a small atlas while its ground is nothing but colours',
    skip: gpuSkip,
    () async {
      final picture = await _picture();
      final (_, device) = await gpuDevice();
      final drape = Drape(device);
      int height(
        List<Map<String, Object?>> layers, [
        List<LaidLayer> laid = const [],
      ]) {
        final frame = _frame(_sheet(layers, globe: true), picture, globe: true);
        device.blocks.frame
          ..[26] = 1
          ..[27] = 1;
        device.paints.begin(frame);
        drape.drawAtlas(<gpu.CommandBuffer>[], frame, laid);
        return drape.atlasHeight;
      }

      const sea = {
        'id': 'sea',
        'type': 'background',
        'paint': {'background-color': '#00f'},
      };
      expect(height([sea, _fill('a', '#f00')]), lessThan(64));
      expect(drape.holdsVectors, isFalse);
      expect(height([sea, _shade, _fill('a', '#f00')]), greaterThan(512));
      expect(height([sea, _fill('a', '#f00')]), lessThan(64));
      expect(height([sea], [_Laid()]), greaterThan(512));
    },
  );

  test(
    'flat ground lets go of the atlas without another frame, or when asked',
    skip: gpuSkip,
    () async {
      final (_, device) = await gpuDevice();
      final frame = _frame(_sheet([_fill('a', '#f00')]), await _picture());
      device.blocks.frame
        ..[26] = 1
        ..[27] = 1;
      device.paints.begin(frame);
      final drape = Drape(device);
      void lay() => drape.drawAtlas(<gpu.CommandBuffer>[], frame);
      lay();
      drape.trim();
      expect(drape.atlasHeight, isPositive, reason: 'it is laid');
      drape
        ..rest()
        ..trim();
      expect(drape.atlasHeight, 0);
      lay();
      drape.rest();
      lay();
      await Future<void>.delayed(const Duration(milliseconds: 1500));
      expect(drape.atlasHeight, isPositive, reason: 'it was laid again');
      drape.rest();
      expect(drape.atlasHeight, isPositive);
      await Future<void>.delayed(const Duration(milliseconds: 1500));
      expect(drape.atlasHeight, 0);
    },
  );

  test(
    'ground that rises wears the pictures the flat map had at once',
    skip: gpuSkip,
    () async {
      final (_, device) = await gpuDevice();
      final frame = _frame(_sheet([_shade]), await _picture());
      device.blocks.frame
        ..[26] = 1
        ..[27] = 1;
      device.paints.begin(frame);
      final drape = Drape(device)..takePictures(frame.rasters.single);
      while (onGpu[frame.rasters.single.single.image] != true) {
        await Future<void>.delayed(const Duration(milliseconds: 1));
      }
      drape.drawAtlas([], frame);
      expect(drape.sending, isFalse);
    },
  );

  test(
    'ground is not drawn again while the map moves over it',
    skip: gpuSkip,
    () async {
      const zoom = 14, across = 5;
      final (_, device) = await gpuDevice();
      final sheet = _sheet([_shade, _fill('a', '#f00')]);
      final picture = await _picture();
      final land = tile('land', [
        (
          polygon,
          const {},
          [
            [0, 0, 4096, 0, 4096, 4096, 0, 4096],
          ],
        ),
      ]);
      const first = TileId(zoom, 8517, 5817);
      final heap = GpuHeap();
      final map = GpuMap.withShaders((await gpuDevice()).$1, heap);
      addTearDown(map.dispose);
      final clock = Stopwatch()..start();
      final tiles = [
        for (var i = 0; i < across * across; i++)
          LoadedTile(
            TileId(zoom, first.x + i % across, first.y + i ~/ across),
            TileBuilder(sheet, gpu: true).build(land, zoom),
            sheet,
          ),
      ];
      for (final t in tiles) {
        while (!map.makeReady(t, 1, clock, 1 << 40)) {}
      }
      final heights = DemTiles()
        ..add(
          const TileId(0, 0, 0),
          DemTile.decode(
            Uint8List(64 * 64 * 4)..fillRange(0, 64 * 64 * 4, 128),
            64,
            terrarium: true,
          ),
        );
      RenderFrame at(double moved) {
        final view = MapView(
          centerX: (first.x + 2.5 + moved) / (1 << zoom),
          centerY: (first.y + 2.5 + moved / 3) / (1 << zoom),
          zoom: 14.3,
          width: 512,
          height: 512,
          pitch: 40,
          bearing: 20 + moved * 7,
        );
        final span = view.worldSize / (1 << zoom);
        final origin = ui.Offset(
          view.centerX * view.worldSize,
          view.centerY * view.worldSize,
        );
        final places = [
          for (final t in tiles)
            ui.Rect.fromLTWH(
              t.id.x * span - origin.dx,
              t.id.y * span - origin.dy,
              span,
              span,
            ),
        ];
        return RenderFrame(
          view: view,
          origin: origin,
          sheet: sheet,
          fallback: const [[]],
          ideal: [
            [
              for (final (i, t) in tiles.indexed)
                TileDraw(t, places[i].left, places[i].top, span),
            ],
          ],
          context: EvalContext()..zoom = 14.3,
          styleZoom: 14.3,
          devicePixelRatio: 1,
          stats: VmapStats(),
          terrain: Terrain(heights, 1, 0, 32896),
          states: const [null],
          rasters: [
            [
              for (final r in places)
                (
                  image: picture,
                  source: const ui.Rect.fromLTWH(0, 0, 4, 4),
                  target: ui.Rect.fromLTRB(
                    r.left.roundToDouble(),
                    r.top.roundToDouble(),
                    r.right.roundToDouble(),
                    r.bottom.roundToDouble(),
                  ),
                  opacity: 1,
                  filter: null,
                  smooth: true,
                  meanwhile: null,
                  shade: null,
                ),
            ],
          ],
          labelsVisible: false,
        );
      }

      final drape = Drape(device);
      Future<bool> draws(RenderFrame frame) async {
        device.blocks.frame
          ..[26] = 1
          ..[27] = 1;
        device.host.reset();
        device.paints.begin(frame);
        final buffers = <gpu.CommandBuffer>[];
        drape.drawAtlas(buffers, frame);
        for (final buffer in buffers) {
          buffer.submit();
        }
        await gpuFinished();
        return buffers.isNotEmpty;
      }

      expect(await draws(at(0)), isTrue);
      for (var i = 0; i < 60 && await draws(at(0)); i++) {}
      var again = 0;
      for (var i = 1; i <= 40; i++) {
        if (await draws(at(i * 0.00137))) again++;
      }
      expect(again, lessThan(4));
    },
  );
}
