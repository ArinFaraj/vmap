@Tags(['gpu'])
library;

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:vmap/moving.dart';
import 'package:vmap/src/camera/mercator.dart';
import 'package:vmap/src/camera/view.dart';
import 'package:vmap/src/gpu/draws_ahead.dart';
import 'package:vmap/src/gpu/gpu_buffers.dart';
import 'package:vmap/src/gpu/gpu_map.dart';
import 'package:vmap/src/render/custom_layer.dart';
import 'package:vmap/src/render/map_renderer.dart';
import 'package:vmap/src/stats.dart';
import 'package:vmap/src/style/expr.dart';
import 'package:vmap/src/style/style_model.dart';
import 'package:vmap/src/terrain/dem_tile.dart';
import 'package:vmap/src/terrain/terrain.dart';
import 'package:vmap/src/tiles/tile_builder.dart';
import 'package:vmap/src/tiles/tile_id.dart';
import 'package:vmap/src/tiles/tiles.dart';

import 'support/gpu.dart';
import 'support/mvt_fixture.dart' show polygon, tile;

const _side = 256;

/// The map over [tileId], if any, with [layers] of vmap's own.
class _Map {
  _Map._(this.map, this.heap, this.sheet, this.tileId);

  static Future<_Map> open({
    List<Map<String, Object?>> style = const [],
    TileId tileId = const TileId(14, 6553, 6553),
  }) async {
    final heap = GpuHeap();
    final library = (await gpuDevice()).$1;
    final errors = <Object>[];
    final map = GpuMap.withShaders(library, heap)..onFailure = errors.add;
    addTearDown(() {
      map.dispose();
      expect(errors, isEmpty);
    });
    final sheet = StyleSheet.compile({
      'version': 8,
      'sources': {
        'mine': {
          'type': 'vector',
          'tiles': ['http://127.0.0.1:1/{z}/{x}/{y}'],
        },
      },
      'layers': [
        for (final layer in style) {'source': 'mine', ...layer},
      ],
    });
    return _Map._(map, heap, sheet, tileId);
  }

  final GpuMap map;
  final GpuHeap heap;
  final StyleSheet sheet;
  final TileId tileId;
  LoadedTile? _tile;
  Terrain? terrain;
  bool waiting = false;

  /// The place [x], [y] of 4096 across the tile.
  LatLng at(double x, double y) => LatLng(
    latitudeAt((tileId.y + y / 4096) / (1 << tileId.z)),
    ((tileId.x + x / 4096) / (1 << tileId.z) - 0.5) * 360,
  );

  MapView view({double zoom = 16, double pitch = 0, double bearing = 0}) =>
      MapView(
        centerX: (tileId.x + 0.5) / (1 << tileId.z),
        centerY: (tileId.y + 0.5) / (1 << tileId.z),
        zoom: zoom,
        width: _side.toDouble(),
        height: _side.toDouble(),
        pitch: pitch,
        bearing: bearing,
      );

  Future<_Picture> paint(
    MapView view,
    List<VmapCustomLayer> layers, {
    int frames = 3,
  }) async {
    final world = view.worldSize, span = world / (1 << tileId.z);
    final origin = ui.Offset(view.centerX * world, view.centerY * world);
    if (_tile == null && sheet.layers.isNotEmpty) {
      const block = [1900, 1900, 2200, 1900, 2200, 2200, 1900, 2200];
      _tile = LoadedTile(
        tileId,
        TileBuilder(sheet, gpu: true).build(
          tile('building', [
            (polygon, const {}, [block]),
          ]),
          tileId.z,
        ),
        sheet,
      );
      final clock = Stopwatch()..start();
      while (!map.makeReady(_tile!, 1, clock, 1 << 40)) {}
    }
    final frame = RenderFrame(
      view: view,
      origin: origin,
      sheet: sheet,
      fallback: const [[]],
      ideal: [
        [
          if (_tile case final tile?)
            TileDraw(
              tile,
              tileId.x * span - origin.dx,
              tileId.y * span - origin.dy,
              span,
            ),
        ],
      ],
      context: EvalContext()..zoom = view.zoom,
      styleZoom: view.zoom,
      devicePixelRatio: 1,
      stats: VmapStats(),
      states: const [null],
      labelsVisible: false,
      terrain: terrain,
      custom: layers,
    );
    late ui.Image image;
    for (var i = 0; i < frames; i++) {
      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);
      waiting = await paintAfterGpu(map, heap, canvas, frame);
      map.presentUntil(canvas, sheet.runs.length);
      await gpuFinished();
      image = await recorder.endRecording().toImage(_side, _side);
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    return _Picture((await image.toByteData())!, view);
  }
}

class _Picture {
  _Picture(this.pixels, this.view);

  final ByteData pixels;
  final MapView view;

  /// The colour at a pixel, as red, green, blue and alpha.
  int at(int x, int y) => pixels.getUint32((y * _side + x) * 4);

  int of(LatLng place, [ui.Offset off = ui.Offset.zero]) {
    final world = view.worldSize;
    final p = view.project(
      worldX(place.longitude) * world,
      worldY(place.latitude) * world,
    );
    return at((p.x + off.dx).floor(), (p.y + off.dy).floor());
  }

  int alpha(int x, int y) => at(x, y) & 0xFF;

  int get drawn {
    var n = 0;
    for (var i = 3; i < pixels.lengthInBytes; i += 4) {
      if (pixels.getUint8(i) > 0) n++;
    }
    return n;
  }
}

const _red = 0xFF0000FF, _blue = 0x0000FFFF, _green = 0x00FF00FF;
const _look = VmapRouteLook(
  color: ui.Color(0xFFFF0000),
  borderColor: ui.Color(0xFF0000FF),
  passedColor: ui.Color(0xFF00FF00),
  passedBorderColor: ui.Color(0xFF0000FF),
  width: 12,
  borderWidth: 4,
);

const _buildings = [
  {
    'id': 'building-3d',
    'type': 'fill-extrusion',
    'source-layer': 'building',
    'paint': {'fill-extrusion-height': 40, 'fill-extrusion-color': '#FFFFFF'},
  },
];

VmapFleetIcon _square(int color, {bool stands = false, double side = 20}) =>
    VmapFleetIcon.drawn(
      ui.Size.square(side),
      // The half ahead alone, so that a picture shows which way it faces.
      (canvas, size) => canvas.drawRect(
        ui.Rect.fromLTWH(0, 0, size.width, size.height / 2),
        ui.Paint()..color = ui.Color(color),
      ),
      stands: stands,
    );

void main() {
  test(
    'a route is a line with its border and what is passed',
    skip: gpuSkip,
    () async {
      final map = await _Map.open();
      // A pixel at zoom 16 is two of the tile's units.
      final route = VmapRoute(
        path: [map.at(1024 + 512, 2048), map.at(3072 - 512, 2048)],
        look: _look,
      )..progress = 0;
      final view = map.view();
      var p = await map.paint(view, [route]);
      expect(p.at(100, 128), _red);
      expect(p.at(100, 123), _red);
      expect(p.at(100, 120), _blue);
      expect(p.at(100, 135), _blue);
      expect(p.alpha(100, 116), 0);
      expect(p.alpha(100, 139), 0);
      route.progress = route.length * 0.5;
      p = await map.paint(view, [route]);
      expect(p.at(120, 128), _green);
      expect(p.at(136, 128), _red);
      expect(p.at(120, 120), _blue);
      // With what is passed gone the line begins with a round end.
      route.look = const VmapRouteLook(
        color: ui.Color(0xFFFF0000),
        borderWidth: 0,
        width: 12,
        passedColor: ui.Color(0x00000000),
        passedBorderColor: ui.Color(0x00000000),
      );
      p = await map.paint(view, [route]);
      expect(p.at(136, 128), _red);
      expect(p.at(124, 128), _red);
      expect(p.alpha(120, 128), 0);
      expect(p.alpha(122, 122), 0);
      expect(map.waiting, isFalse);
    },
  );

  test('progress writes one uniform block a frame', skip: gpuSkip, () async {
    // What is drawn ahead at rest writes blocks of its own.
    DrawsAhead.debugLeaveOut = true;
    addTearDown(() => DrawsAhead.debugLeaveOut = false);
    final map = await _Map.open();
    final route = VmapRoute(
      path: [for (var i = 0; i < 2000; i++) map.at(1900 + i / 10, 2048)],
      look: _look,
    );
    final view = map.view();
    await map.paint(view, [route]);
    final host = route.device.host;
    route.progress = route.length / 2;
    await map.paint(view, [route], frames: 1);
    final written = host.written;
    await map.paint(view, const [], frames: 1);
    expect(written - host.written, 288);
  });

  test(
    'a see-through route is as strong at its corners',
    skip: gpuSkip,
    () async {
      final map = await _Map.open();
      final route = VmapRoute(
        path: [
          for (var i = 0; i <= 40; i++)
            map.at(
              2048 + 150 * math.cos(i / 40 * 2 * math.pi),
              2048 + 150 * math.sin(i / 40 * 2 * math.pi),
            ),
        ],
        look: const VmapRouteLook(
          color: ui.Color(0x80FF0000),
          borderColor: ui.Color(0x800000FF),
          width: 14,
          borderWidth: 3,
        ),
      );
      final p = await map.paint(map.view(), [route]);
      var inside = 0, holes = 0, uneven = 0;
      for (var y = 0; y < _side; y++) {
        for (var x = 0; x < _side; x++) {
          final off =
              (math.sqrt(math.pow(x - 127.5, 2) + math.pow(y - 127.5, 2)) - 75)
                  .abs();
          // The start, where both round ends lie over each other, aside.
          if ((x - 202).abs() < 20 && (y - 128).abs() < 20) continue;
          if (off > 6 && off < 8 || off > 9) continue;
          inside++;
          if (p.alpha(x, y) < 90) holes++;
          if ((p.alpha(x, y) - 128).abs() > 3) uneven++;
        }
      }
      expect(inside, greaterThan(4000));
      // A pixel right on the line between two segments may be drawn by both.
      expect(uneven, lessThan(inside / 200));
      expect(holes, 0);
    },
  );

  test(
    'a route shows faintly through the building before it',
    skip: gpuSkip,
    () async {
      final map = await _Map.open(style: _buildings);
      final path = [map.at(1500, 1890), map.at(2600, 1890)];
      final view = map.view(pitch: 50);
      final behind = map.at(2050, 1890);
      final plain = await map.paint(view, const []);
      expect(plain.of(behind) & 0xFF, 255);
      final route = VmapRoute(path: path, look: _look);
      final p = await map.paint(view, [route]);
      expect(p.of(map.at(1700, 1890)), _red);
      final red = p.of(behind) >> 24, before = plain.of(behind) >> 24;
      expect(p.of(behind), isNot(plain.of(behind)));
      expect(p.of(behind), isNot(_red));
      expect(red, closeTo(before * 0.65 + 255 * 0.35, 3));
      route.look = const VmapRouteLook(behindBuildings: 0);
      final hidden = await map.paint(view, [route]);
      expect(hidden.of(behind), plain.of(behind));
      final front = VmapRoute(
        path: [map.at(1500, 2260), map.at(2600, 2260)],
        look: _look,
      );
      expect((await map.paint(view, [front])).of(map.at(2050, 2260)), _red);
    },
  );

  test(
    'things hide behind buildings, or show faintly through them',
    skip: gpuSkip,
    () async {
      final map = await _Map.open(style: _buildings);
      final view = map.view(pitch: 50), behind = map.at(2050, 1890);
      final plain = await map.paint(view, const []);
      Future<int> seen(double through) async {
        final fleet = VmapFleet<int>(
          icons: [_square(0xFFFFFF00)],
          behindBuildings: through,
        )..move(0, behind);
        return (await map.paint(view, [fleet])).of(behind);
      }

      expect(await seen(0), plain.of(behind));
      final before = plain.of(behind) >> 24;
      expect(await seen(0.5) >> 24, closeTo((before + 255) / 2, 3));
    },
  );

  test('both follow raised ground', skip: gpuSkip, () async {
    final map = await _Map.open(
      style: [
        {
          'id': 'land',
          'type': 'fill',
          'source-layer': 'building',
          'paint': {'fill-color': '#00ff00'},
        },
      ],
    );
    final route = VmapRoute(
      path: [map.at(1948, 2048), map.at(2148, 2048)],
      look: _look,
    );
    final fleet = VmapFleet<int>(icons: [_square(0xFFFFFF00)])
      ..move(0, map.at(2048, 1968));
    final view = map.view(pitch: 60);
    final flat = await map.paint(view, [route, fleet]);
    // Ground 100 m above what the camera looks at.
    final heights = DemTiles()
      ..add(
        const TileId(0, 0, 0),
        DemTile.decode(
          Uint8List(64 * 64 * 4)..fillRange(0, 64 * 64 * 4, 128),
          64,
          terrarium: true,
        ),
      );
    map.terrain = Terrain(heights, 1, 0, 32896 - 32768 - 20);
    final raised = await map.paint(view, [route, fleet], frames: 40);
    (int, int) middle(_Picture p, int colour) {
      var x = 0, y = 0, n = 0;
      for (var j = 0; j < _side; j++) {
        for (var i = 0; i < _side; i++) {
          if (p.at(i, j) != colour) continue;
          x += i;
          y += j;
          n++;
        }
      }
      expect(n, greaterThan(20));
      return (x ~/ n, y ~/ n);
    }

    final line = middle(flat, _red), lifted = middle(raised, _red);
    expect(lifted.$2, inInclusiveRange(line.$2 - 21, line.$2 - 15));
    expect(lifted.$1, closeTo(line.$1, 1));
    final thing = middle(flat, 0xFFFF00FF), high = middle(raised, 0xFFFF00FF);
    expect(high.$2, inInclusiveRange(thing.$2 - 21, thing.$2 - 15));
    expect(high.$1, closeTo(thing.$1, 1));
  });

  test('things added on flat ground stand on it', skip: gpuSkip, () async {
    final map = await _Map.open();
    final fleet = VmapFleet<int>(icons: [_square(0xFFFF0000)]);
    final heights = DemTiles()
      ..add(
        const TileId(0, 0, 0),
        DemTile.decode(
          Uint8List(64 * 64 * 4)..fillRange(0, 64 * 64 * 4, 128),
          64,
          terrarium: true,
        ),
      );
    for (var i = 0; i < 3; i++) {
      fleet.move(i, map.at(1948 + i * 100, 2048));
    }
    final view = map.view(pitch: 60);
    map.terrain = Terrain(heights, 1, 0, 32896 - 32768 - 20);
    await map.paint(view, [fleet], frames: 40);
    fleet
      ..remove(1)
      ..remove(2);
    map.terrain = null;
    await map.paint(view, [fleet], frames: 5);
    fleet.move(1, map.at(2048, 2048));
    final p = await map.paint(view, [fleet]);
    expect(p.of(map.at(2048, 2048), const ui.Offset(0, -2)), _red);
  });

  test('what glides out of view lets the map rest', skip: gpuSkip, () async {
    final map = await _Map.open();
    final fleet = VmapFleet<int>()..move(1, const LatLng(10, 10));
    final route = VmapRoute(path: const [LatLng(10, 10), LatLng(11, 11)]);
    await map.paint(map.view(), [route, fleet]);
    fleet.move(1, const LatLng(11, 11), over: const Duration(minutes: 1));
    route.moveTo(1000, over: const Duration(minutes: 1));
    await map.paint(map.view(), [route, fleet]);
    expect(map.waiting, isFalse);
    fleet.move(1, map.at(2048, 2048), over: const Duration(minutes: 1));
    await map.paint(map.view(), [route, fleet]);
    expect(map.waiting, isTrue);
  });

  test(
    'a long route is the same line with few of its points',
    skip: gpuSkip,
    () async {
      final map = await _Map.open(tileId: const TileId(6, 25, 25));
      final path = [
        for (var i = 0; i < 40000; i++)
          map.at(
            1024 + i / 40000 * 2048 + math.sin(i / 7) * 0.2,
            2048 + math.sin(i / 3000) * 400,
          ),
      ];
      final long = VmapRoute(path: path, look: _look);
      final view = map.view(zoom: 7.4);
      final p = await map.paint(view, [long]);
      final few = VmapRoute(
        path: [for (var i = 0; i < path.length; i += 80) path[i]],
        look: _look,
      );
      final q = await map.paint(view, [few]);
      var other = 0;
      for (var i = 0; i < p.pixels.lengthInBytes; i++) {
        if ((p.pixels.getUint8(i) - q.pixels.getUint8(i)).abs() > 100) other++;
      }
      expect(p.drawn, greaterThan(3000));
      expect(other, lessThan(p.drawn ~/ 50));
    },
  );

  for (final amount in [0.5, 1.0]) {
    test(
      'both lie on the globe, $amount of the way to it',
      skip: gpuSkip,
      () async {
        final map = await _Map.open(tileId: const TileId(3, 4, 3));
        final flat = map.view(zoom: 2);
        final view = flat.withGlobe(amount);
        final middle = placeOf(view);
        final route = VmapRoute(
          path: [
            LatLng(middle.latitude, middle.longitude - 20),
            middle,
            LatLng(middle.latitude + 16, middle.longitude),
          ],
          look: _look,
        );
        final fleet = VmapFleet<int>(icons: [_square(0xFF00FF00)]);
        final east = LatLng(middle.latitude, middle.longitude + 12);
        fleet
          ..move(1, east)
          ..move(2, LatLng(-middle.latitude, middle.longitude + 180));
        final p = await map.paint(view, [route, fleet]);
        ui.Offset on(LatLng place) {
          view.projectTo(
            worldX(place.longitude) * view.worldSize,
            worldY(place.latitude) * view.worldSize,
          );
          return ui.Offset(view.outX, view.outY);
        }

        for (final place in [
          LatLng(middle.latitude, middle.longitude - 14),
          LatLng(middle.latitude, middle.longitude - 6),
          LatLng(middle.latitude + 9, middle.longitude),
        ]) {
          final at = on(place);
          expect(p.at(at.dx.floor(), at.dy.floor()), _red, reason: '$place');
        }
        final at = on(east);
        expect(p.at(at.dx.floor(), at.dy.floor() - 4), _green);
        expect(fleet.at(at), 1);
        if (amount == 1) expect(fleet.at(on(middle)), isNull);
      },
    );
  }

  test('things lie on the ground and turn, or stand', skip: gpuSkip, () async {
    final map = await _Map.open();
    final fleet = VmapFleet<String>(
      icons: [_square(0xFFFF0000), _square(0xFFFFFFFF, stands: true)],
    );
    final (north, east) = (map.at(1950, 2048), map.at(2150, 2048));
    final pin = map.at(2048, 2200);
    fleet
      ..move('north', north)
      ..move('east', east, heading: 90)
      ..move(
        'pin',
        pin,
        heading: 90,
        icon: 1,
        color: const ui.Color(0xFF00FF00),
      );
    var p = await map.paint(map.view(), [fleet]);
    expect(p.of(north, const ui.Offset(0, -5)), _red);
    expect(p.of(north, const ui.Offset(0, 5)) & 0xFF, 0);
    expect(p.of(east, const ui.Offset(5, 0)), _red);
    expect(p.of(east, const ui.Offset(-5, 0)) & 0xFF, 0);
    expect(p.of(pin, const ui.Offset(0, -5)), _green);
    expect(p.of(pin, const ui.Offset(0, 5)) & 0xFF, 0);
    // The map turned, what lies on it turns too and what stands does not.
    p = await map.paint(map.view(bearing: 90), [fleet]);
    expect(p.of(north, const ui.Offset(-5, 0)), _red);
    expect(p.of(east, const ui.Offset(0, -5)), _red);
    expect(p.of(pin, const ui.Offset(0, -5)), _green);
    fleet
      ..restyle('north', opacity: 0.5)
      ..restyle('east', scale: 2)
      ..remove('pin');
    p = await map.paint(map.view(), [fleet]);
    expect(p.of(north, const ui.Offset(0, -5)) & 0xFF, closeTo(128, 2));
    expect(p.of(east, const ui.Offset(15, 0)), _red);
    expect(p.of(pin, const ui.Offset(0, -5)) & 0xFF, 0);
  });

  test(
    'a thing glides by itself, and the map rests once it is there',
    skip: gpuSkip,
    () async {
      final map = await _Map.open();
      final fleet = VmapFleet<int>(icons: [_square(0xFFFF0000)]);
      final (from, to) = (map.at(1850, 2048), map.at(2250, 2048));
      fleet.move(1, from);
      final view = map.view();
      await map.paint(view, [fleet]);
      expect(map.waiting, isFalse);
      fleet.move(1, to, over: const Duration(milliseconds: 400));
      final p = await map.paint(view, [fleet], frames: 4);
      expect(map.waiting, isTrue);
      final on = fleet.placeOf(1)!;
      expect(on.longitude, greaterThan(from.longitude));
      expect(on.longitude, lessThan(to.longitude));
      expect(p.of(on, const ui.Offset(0, -5)), _red);
      await Future<void>.delayed(const Duration(milliseconds: 450));
      final q = await map.paint(view, [fleet]);
      expect(map.waiting, isFalse);
      expect(q.of(to, const ui.Offset(0, -5)), _red);
      expect(fleet.placeOf(1)!.longitude, closeTo(to.longitude, 1e-9));
    },
  );

  test(
    'five thousand things are all there as some come and go',
    skip: gpuSkip,
    () async {
      final map = await _Map.open();
      final fleet = VmapFleet<int>(icons: [_square(0xFFFF0000, side: 4)]);
      LatLng spot(int i) =>
          map.at(1810 + (i % 40) * 12.0, 1810 + (i ~/ 40) * 12.0);
      for (var i = 0; i < 5000; i++) {
        fleet.move(i, i < 1600 ? spot(i) : const LatLng(0, 0));
      }
      final view = map.view();
      await map.paint(view, [fleet]);
      final gone = {for (var i = 0; i < 1600; i += 7) i};
      gone.forEach(fleet.remove);
      for (var i = 1; i < 1600; i += 7) {
        fleet.restyle(i, color: const ui.Color(0xFF000000));
      }
      final p = await map.paint(view, [fleet], frames: 1);
      for (var i = 0; i < 1600; i++) {
        final seen = p.of(spot(i), const ui.Offset(0, -1));
        if (gone.contains(i)) {
          expect(seen & 0xFF, 0, reason: '$i');
        } else {
          expect(
            seen >> 24,
            i % 7 == 1 ? lessThan(20) : greaterThan(150),
            reason: '$i',
          );
        }
      }
    },
  );

  test('both are drawn in every copy of the world', skip: gpuSkip, () async {
    final map = await _Map.open(tileId: const TileId(0, 0, 0));
    final fleet = VmapFleet<int>(icons: [_square(0xFFFF0000, side: 10)])
      ..move(1, const LatLng(10, 0));
    final route = VmapRoute(
      path: const [LatLng(-40, 170), LatLng(-40, -170)],
      look: _look,
    );
    final p = await map.paint(map.view(zoom: -2), [fleet, route]);
    for (final x in [0, 128, 255]) {
      expect(
        p.alpha(
          x == 0
              ? 1
              : x == 255
              ? 254
              : x,
          122,
        ),
        greaterThan(0),
        reason: '$x',
      );
    }
    expect(p.at(64, 143), _red);
    expect(p.at(192, 143), _red);
  });
}

LatLng placeOf(MapView view) =>
    LatLng(latitudeAt(view.centerY), longitudeAt(view.centerX));
