@Tags(['gpu'])
library;

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:vmap/src/camera/mercator.dart';
import 'package:vmap/src/camera/view.dart';
import 'package:vmap/src/gpu/gpu_buffers.dart';
import 'package:vmap/src/gpu/gpu_map.dart';
import 'package:vmap/src/render/map_renderer.dart';
import 'package:vmap/src/stats.dart';
import 'package:vmap/src/style/expr.dart';
import 'package:vmap/src/style/spotlight.dart';
import 'package:vmap/src/style/style_model.dart';
import 'package:vmap/src/terrain/terrain.dart' show perMetreAt;
import 'package:vmap/src/tiles/tile_builder.dart';
import 'package:vmap/src/tiles/tile_id.dart';
import 'package:vmap/src/tiles/tiles.dart';

import 'support/gpu.dart';
import 'support/mvt_fixture.dart' show polygon, tile;

const _side = 400;
const _white = 0xFFFFFF, _ground = 0x806040;

final _sheet = StyleSheet.compile({
  'version': 8,
  'light': {'intensity': 0},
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
      'paint': {'fill-color': '#806040', 'fill-antialias': false},
    },
    {
      'id': 'houses',
      'type': 'fill-extrusion',
      'source': 'mine',
      'source-layer': 'house',
      'paint': {
        'fill-extrusion-color': '#ffffff',
        'fill-extrusion-height': 30,
        'fill-extrusion-vertical-gradient': false,
      },
    },
    {
      'id': 'towers',
      'type': 'fill-extrusion',
      'source': 'mine',
      'source-layer': 'house',
      'filter': [
        '==',
        ['get', 'tower'],
        true,
      ],
      'paint': {'fill-extrusion-height': 60},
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

/// [isCut]: the house is two next to each other, as when the edge of a tile
/// goes through it.
Future<_Look> _drawn(VmapSpotlight? spotlight, {bool isCut = false}) async {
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
    TileBuilder(_sheet, gpu: true).build(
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
          for (final (north, south)
              in isCut ? [(near, 2048), (2048, far)] : [(near, far)])
            (
              polygon,
              const {},
              [
                [near, north, far, north, far, south, near, south],
              ],
            ),
        ]),
      ]),
      14,
    ),
    _sheet,
  );
  final frame = RenderFrame(
    view: _view,
    origin: origin,
    sheet: _sheet,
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
    spotlight: spotlight,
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

LatLng _at(double east, double south) => LatLng(
  latitudeAt(_view.centerY + south * _metre / _view.worldSize),
  longitudeAt(_view.centerX + east * _metre / _view.worldSize),
);

VmapSpotlight _spot(
  LatLng point, {
  double clears = 0,
  double rise = 1,
  double ripple = 0,
  double lift = 0,
  ui.Color? ground,
}) => VmapSpotlight(
  point: point,
  roof: const ui.Color(0xFF00FF00),
  wall: const ui.Color(0xFF0000FF),
  clears: clears,
  rise: rise,
  ripple: ripple,
  lift: lift,
  ground: ground,
);

int _red(int color) => color >> 16;
int _green(int color) => color >> 8 & 0xFF;
int _blue(int color) => color & 0xFF;

void main() {
  test(
    'a spotlight colours the houses ahead of it and the ground, not behind',
    skip: gpuSkip,
    () async {
      final ahead = await _drawn(
        _spot(_at(0, 70), ground: const ui.Color(0x80FF0000)),
      );
      final roof = ahead(0, 0, 30);
      expect(_green(roof), 0xFF);
      expect(_red(roof), lessThan(0xC0));
      final wall = ahead(0, 30, 15);
      expect(_blue(wall), 0xFF);
      expect(_green(wall), lessThan(0xC0));
      // The light lies on the ground ahead, once though there are two layers
      // of buildings, and the house stands in front of it.
      expect(_red(ahead(0, 60, 0)), inInclusiveRange(0x90, 0xC8));
      expect(_red(wall), lessThan(0x80));

      final behind = await _drawn(_spot(_at(0, -40)));
      expect(behind(0, 0, 30), _white);
    },
  );

  test(
    'a house between the camera and the start of the beam sinks',
    skip: gpuSkip,
    () async {
      final look = await _drawn(_spot(_at(0, -40), clears: 1));
      // The foot of its wall is still there, its top is not.
      expect(look(0, 30, 3), _white);
      expect(look(0, -29, 30), _ground);
    },
  );

  test(
    'houses that have not risen are outlines on the ground',
    skip: gpuSkip,
    () async {
      final look = await _drawn(_spot(_at(0, -400), rise: 0));
      expect(look(0, 0, 0), _white);
      expect(look(0, -29, 30), _ground);
      expect(look(0, 40, 0), _ground);
    },
  );

  test(
    'houses under a ripple jump up and are lit, others stay as they are',
    skip: gpuSkip,
    () async {
      // The beam goes north from a point north of the house, and the ripple is
      // at the wall that faces the camera.
      final under = await _drawn(_spot(_at(0, -100), ripple: 130, lift: 1));
      final flat = await _drawn(
        _spot(_at(0, -100), rise: 0, ripple: 130, lift: 1),
      );
      final past = await _drawn(_spot(_at(0, -100), ripple: 400, lift: 1));
      final none = await _drawn(_spot(_at(0, -100), ripple: 130));
      void isWall(int color) {
        expect(_blue(color), greaterThan(0xF0));
        expect(_green(color), lessThan(0x80));
      }

      // Its wall goes on above where the roof was.
      isWall(under(0, 30, 45));
      // On a flat map it is as high as it is.
      isWall(flat(0, 30, 20));
      for (final look in [past, none]) {
        expect(look(0, 0, 30), _white);
        expect(look(0, 30, 15), _white);
        expect(look(0, -29, 45), _ground);
      }
    },
  );

  test(
    'the halves of a house on two tiles stay together under a ripple',
    skip: gpuSkip,
    () async {
      // Then there is no wall between their roofs.
      for (final ripple in [60.0, 80.0, 100.0, 120.0, 150.0]) {
        final cut = await _drawn(
          _spot(_at(0, -100), ripple: ripple, lift: 1),
          isCut: true,
        );
        var roofs = false;
        for (var south = 29.0; south > -150; south -= 0.5) {
          final color = cut(0, south, 0);
          if (color == _ground) continue;
          final wall = _blue(color) > _green(color) + 8;
          expect(
            roofs && wall,
            isFalse,
            reason: '$ripple m, $south: ${color.toRadixString(16)}',
          );
          if (!wall) roofs = true;
        }
        expect(roofs, isTrue);
      }
    },
  );
}
