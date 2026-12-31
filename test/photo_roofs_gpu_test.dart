@Tags(['gpu'])
library;

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/camera/view.dart';
import 'package:vmap/src/gpu/gpu_buffers.dart';
import 'package:vmap/src/gpu/gpu_map.dart';
import 'package:vmap/src/gpu/pixel_texture.dart';
import 'package:vmap/src/render/map_renderer.dart';
import 'package:vmap/src/stats.dart';
import 'package:vmap/src/style/expr.dart';
import 'package:vmap/src/style/style_model.dart';
import 'package:vmap/src/terrain/terrain.dart' show perMetreAt;
import 'package:vmap/src/tiles/tile_builder.dart';
import 'package:vmap/src/tiles/tile_id.dart';
import 'package:vmap/src/tiles/tiles.dart';
import 'package:vmap/vmap.dart';

import 'support/gpu.dart';
import 'support/mvt_fixture.dart' show polygon, tile;

const _side = 400;

StyleSheet _sheet({String? photo, double height = 30}) => StyleSheet.compile({
  'version': 8,
  'light': {'vmap:photo-roofs': ?photo},
  'sources': {
    'mine': {
      'type': 'vector',
      'tiles': ['http://127.0.0.1:1/{z}/{x}/{y}'],
    },
    'air': {
      'type': 'raster',
      'tiles': ['http://127.0.0.1:1/{z}/{x}/{y}'],
    },
  },
  'layers': [
    {'id': 'photos', 'type': 'raster', 'source': 'air'},
    {
      'id': 'houses',
      'type': 'fill-extrusion',
      'source': 'mine',
      'source-layer': 'house',
      'paint': {
        'fill-extrusion-color': '#ffffff',
        'fill-extrusion-height': height,
      },
    },
  ],
});

MapView _camera({double pitch = 50, double bearing = 0, double north = 0}) {
  const world = 512.0 * 16384 * 11.313708498984761;
  final at = MapView(
    centerX: 8192.5 / 16384,
    centerY: 8192.5 / 16384,
    zoom: 17.5,
    width: 400,
    height: 400,
  );
  return MapView(
    centerX: 8192.5 / 16384,
    centerY: 8192.5 / 16384 - north * perMetreAt(at) / world,
    zoom: 17.5,
    width: _side.toDouble(),
    height: _side.toDouble(),
    pitch: pitch,
    bearing: bearing,
  );
}

/// Green ground 400 metres wide around the house, whose west is red and whose
/// east is blue.
Future<ui.Image> _photo() async {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder)
    ..drawColor(const ui.Color(0xFF00FF00), ui.BlendMode.src)
    ..drawRect(
      const ui.Rect.fromLTWH(340, 340, 60, 120),
      ui.Paint()..color = const ui.Color(0xFFFF0000),
    )
    ..drawRect(
      const ui.Rect.fromLTWH(400, 340, 60, 120),
      ui.Paint()..color = const ui.Color(0xFF0000FF),
    );
  return recorder.endRecording().toImage(800, 800);
}

class _Drawn {
  _Drawn(this.pixels, this.view, this.map, this.made);

  final Uint8List pixels;
  final MapView view;
  final GpuMap map;

  /// The pipelines there were after each frame.
  final List<int> made;

  /// Red, green, blue and alpha at a point [east] and [south] of the house's
  /// middle, [up] above the ground, in metres.
  List<int> at(double east, double south, double up) {
    final metre = perMetreAt(view), middle = 8192.5 / 16384 * view.worldSize;
    view.projectTo(middle + east * metre, middle + south * metre, up * metre);
    final at = (view.outY.floor() * _side + view.outX.floor()) * 4;
    return pixels.sublist(at, at + 4);
  }
}

/// A house 60 metres wide, drawn through [view].
Future<_Drawn> _draw(
  StyleSheet sheet,
  MapView view, {
  bool withPhoto = true,
  bool thenNone = false,
  int more = 0,
}) async {
  final (library, _) = await gpuDevice();
  final heap = GpuHeap();
  final map = GpuMap.withShaders(library, heap);
  addTearDown(map.dispose);
  final c = view.center;
  final origin = ui.Offset(c.x - _side / 2, c.y - _side / 2);
  final size = view.worldSize / 16384, metre = perMetreAt(view);
  final half = 30 * metre / size * 4096;
  final near = (2048 - half).round(), far = (2048 + half).round();
  final loaded = LoadedTile(
    const TileId(14, 8192, 8192),
    TileBuilder(sheet, gpu: true).build(
      tile('house', [
        (
          polygon,
          const {},
          [
            [near, near, far, near, far, far, near, far],
          ],
        ),
      ]),
      14,
    ),
    sheet,
  );
  final image = await _photo();
  final middle = 8192.5 / 16384 * view.worldSize;
  RenderFrame frameOf({required bool withPhoto}) => RenderFrame(
    view: view,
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
    photo: withPhoto
        ? [
            (
              image: image,
              source: const ui.Rect.fromLTWH(0, 0, 800, 800),
              target: ui.Rect.fromCenter(
                center: ui.Offset(middle - origin.dx, middle - origin.dy),
                width: 400 * metre,
                height: 400 * metre,
              ),
              opacity: 1,
              filter: null,
              smooth: true,
              meanwhile: null,
              shade: null,
            ),
          ]
        : thenNone
        ? const []
        : null,
  );
  var frame = frameOf(withPhoto: withPhoto);
  final clock = Stopwatch()..start();
  while (!map.makeReady(loaded, 1, clock, 1 << 40)) {}
  late ui.PictureRecorder recorder;
  final made = <int>[];
  var after = more;
  for (var i = 0; i < 200; i++) {
    recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    final again = await paintAfterGpu(map, heap, canvas, frame);
    map.presentUntil(canvas, frame.sheet.runs.length);
    made.add(map.photoPipelines);
    if (!again && after-- <= 0) break;
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  if (thenNone) {
    frame = frameOf(withPhoto: false);
    recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    await paintAfterGpu(map, heap, canvas, frame);
    map.presentUntil(canvas, frame.sheet.runs.length);
  }
  final drawn = await recorder.endRecording().toImage(_side, _side);
  final pixels = (await drawn.toByteData())!.buffer.asUint8List();
  return _Drawn(pixels, view, map, made);
}

bool _isRed(List<int> c) => c[0] > 90 && c[1] < 12 && c[2] < 12 && c[3] == 255;
bool _isBlue(List<int> c) => c[2] > 90 && c[1] < 12 && c[0] < 12 && c[3] == 255;

void main() {
  final photo = _sheet(photo: 'photos');

  test('a roof shows the ground under it', skip: gpuSkip, () async {
    for (final bearing in [0.0, 40.0, 200.0]) {
      final d = await _draw(photo, _camera(bearing: bearing));
      for (final south in [-25.0, 0.0, 25.0]) {
        expect(d.at(-25, south, 30), [255, 0, 0, 255]);
        expect(d.at(-3, south, 30), [255, 0, 0, 255]);
        expect(d.at(3, south, 30), [0, 0, 255, 255]);
        expect(d.at(25, south, 30), [0, 0, 255, 255]);
      }
    }
  });

  test(
    "walls have their roof's colour, darker, and more so at the ground",
    skip: gpuSkip,
    () async {
      final d = await _draw(photo, _camera());
      // The two colours meet along the wall that faces the camera.
      final high = d.at(-28, 30, 28), low = d.at(-28, 30, 2);
      expect(high[0], inInclusiveRange(120, 200));
      expect(high[1], lessThan(12), reason: 'none of the street');
      expect(low[0], lessThan(high[0] - 15));
      expect(d.at(28, 30, 28)[2], greaterThan(120));

      // Each way a wall faces has a shade of its own.
      final east = await _draw(photo, _camera(bearing: 270));
      final west = await _draw(photo, _camera(bearing: 90));
      final e = east.at(30, 0, 28), w = west.at(-30, 0, 28);
      expect(e[2], greaterThan(high[0] + 15));
      expect(w[0], lessThan(high[0] - 15));
    },
  );

  test('straight down there is the photo alone', skip: gpuSkip, () async {
    final down = await _draw(photo, _camera(pitch: 0));
    expect(down.pixels.every((v) => v == 0), isTrue);
    // Nor does anything stand without a photo.
    final none = await _draw(photo, _camera(), withPhoto: false);
    expect(none.pixels.every((v) => v == 0), isTrue);
    expect(down.map.photoDraws, 0);
    expect(none.map.photoDraws, 0);
  });

  test('a style without the key draws as it did', skip: gpuSkip, () async {
    final plain = await _draw(_sheet(), _camera());
    final unknown = await _draw(_sheet(photo: 'other'), _camera());
    expect(plain.at(0, 0, 30), isNot(plain.at(0, 30, 15)));
    expect(unknown.pixels, plain.pixels);
    expect(plain.map.photoDraws, 0);
  });

  test(
    'a roof whose foot is below the screen has the photo or its own colour',
    skip: gpuSkip,
    () async {
      // The middle of the screen is 138 metres north of the house's.
      final view = _camera(pitch: 60, north: 138);
      final metre = perMetreAt(view), middle = 8192.5 / 16384 * view.worldSize;
      view.projectTo(middle, middle - 28 * metre, 0);
      expect(view.outY, greaterThan(_side), reason: 'its foot is off');

      final d = await _draw(photo, view);
      expect(_isRed(d.at(-20, -28, 30)), isTrue);
      expect(_isBlue(d.at(20, -28, 30)), isTrue);

      // The photo doesn't reach all of the foot of a tower: red, blue or between.
      final tower = await _draw(_sheet(photo: 'photos', height: 60), view);
      final under = tower.pixels.sublist((_side * _side - _side) * 4);
      for (var x = 100; x < 300; x += 10) {
        final c = under.sublist(x * 4, x * 4 + 4);
        expect(c[3], 255);
        expect(c[1], lessThan(12), reason: '$x: $c');
        expect(c[0] + c[2], greaterThan(90), reason: '$x: $c');
      }
    },
  );

  test('its pipelines are made one a frame', skip: gpuSkip, () async {
    final made = (await _draw(photo, _camera())).made;
    expect(made.last, 3);
    for (var i = 1; i < made.length; i++) {
      expect(made[i] - made[i - 1], lessThan(2));
    }
  });

  test('no roof wears the photo of another place', skip: gpuSkip, () async {
    final d = await _draw(photo, _camera(), thenNone: true);
    expect(_isRed(d.at(-25, 0, 30)), isFalse);
    expect(_isBlue(d.at(25, 0, 30)), isFalse);
  });

  test('a camera at rest draws the photo once', skip: gpuSkip, () async {
    final d = await _draw(photo, _camera(), more: 10);
    expect(d.map.photoDraws, 1);
  });

  testWidgets('a whole map has photo roofs, but not on hills', (tester) async {
    HttpOverrides.global = null;
    final library = (await tester.runAsync(gpuDevice))!.$1;
    Future<List<int>> png(void Function(ui.Canvas) draw) async {
      final recorder = ui.PictureRecorder();
      draw(ui.Canvas(recorder));
      final image = await recorder.endRecording().toImage(256, 256);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data!.buffer.asUint8List();
    }

    final server = (await tester.runAsync(() async {
      final photo = await png(
        (c) => c
          ..drawColor(const ui.Color(0xFF208040), ui.BlendMode.src)
          ..drawRect(
            const ui.Rect.fromLTWH(0, 0, 128, 256),
            ui.Paint()..color = const ui.Color(0xFFC04020),
          ),
      );
      final level = await png(
        (c) => c.drawColor(const ui.Color(0xFF800000), ui.BlendMode.src),
      );
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((request) {
        request.response
          ..add(request.uri.path.startsWith('/dem') ? level : photo)
          ..close();
      });
      return server;
    }))!;
    const middle = LatLng(40.7, -74);
    Future<Uint8List> picture({
      bool houses = true,
      double pitch = 60,
      bool hills = false,
      Object? key = 'photos',
      bool canvas = false,
    }) async {
      final at = 'http://127.0.0.1:${server.port}';
      final controller = VmapController(
        VmapCamera(center: middle, zoom: 16.5, pitch: pitch),
      );
      final gpu = GpuMap.withShaders(library, GpuHeap());
      final engine = VmapEngine(
        style: VmapStyle.json({
          'version': 8,
          'light': {'vmap:photo-roofs': ?key},
          'sources': {
            'air': {
              'type': 'raster',
              'tiles': ['$at/air/{z}/{x}/{y}.png'],
              'tileSize': 256,
              'maxzoom': 17,
            },
            if (hills)
              'dem': {
                'type': 'raster-dem',
                'tiles': ['$at/dem/{z}/{x}/{y}.png'],
                'encoding': 'terrarium',
                'tileSize': 256,
                'maxzoom': 12,
              },
            'mine': {
              'type': 'geojson',
              'data': {
                'type': 'FeatureCollection',
                'features': [
                  for (var i = -2; i <= 2; i++)
                    {
                      'type': 'Feature',
                      'properties': const <String, Object?>{},
                      'geometry': {
                        'type': 'Polygon',
                        'coordinates': [
                          [
                            for (final (x, y) in const [
                              (-1, -1), (1, -1), (1, 1), (-1, 1), (-1, -1), //
                            ])
                              [
                                middle.longitude + i * 0.0012 + x * 0.0003,
                                middle.latitude + y * 0.0003,
                              ],
                          ],
                        ],
                      },
                    },
                ],
              },
            },
          },
          if (hills) 'terrain': const {'source': 'dem'},
          'layers': [
            const {
              'id': 'photos',
              'type': 'raster',
              'source': 'air',
              'paint': {'raster-fade-duration': 0},
            },
            if (houses)
              const {
                'id': 'houses',
                'type': 'fill-extrusion',
                'source': 'mine',
                'paint': {
                  'fill-extrusion-color': '#ffffff',
                  'fill-extrusion-height': 25,
                },
              },
          ],
        }),
        config: VmapConfig(
          rendering: VmapRenderOptions(
            renderer: canvas ? VmapRenderer.canvas : VmapRenderer.gpu,
          ),
        ),
        debugRenderer: canvas ? null : gpu,
      );
      final shot = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: shot,
          child: Vmap(
            key: UniqueKey(),
            controller: controller,
            engine: engine,
            attribution: false,
          ),
        ),
      );
      await atRest(tester, engine, quiet: 20);
      expect(
        engine.drawingWith,
        canvas ? VmapRenderer.canvas : VmapRenderer.gpu,
      );
      expect(
        gpu.photoDraws > 0,
        houses && !hills && !canvas && pitch > 0 && key != null,
      );
      final box =
          shot.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final pixels = (await tester.runAsync(
        () async => (await (await box.toImage()).toByteData())!,
      ))!;
      await tester.pumpWidget(const SizedBox());
      engine.dispose();
      controller.dispose();
      return pixels.buffer.asUint8List();
    }

    int off(Uint8List a, Uint8List b) {
      var off = 0;
      for (var i = 0; i < a.length; i += 4) {
        if ((a[i] - b[i]).abs() > 8 || (a[i + 1] - b[i + 1]).abs() > 8) off++;
      }
      return off;
    }

    final land = await picture(houses: false);
    final town = await picture();
    expect(off(town, land), greaterThan(4000), reason: 'they stand');
    final white = await picture(key: null);
    bool isWhite(Uint8List p, int i) => p[i] > 150 && p[i + 2] > 150;
    int whites(Uint8List p) => [
      for (var i = 0; i < p.length; i += 4)
        if (isWhite(p, i)) i,
    ].length;
    expect(whites(white), greaterThan(4000));
    expect(whites(town), 0);

    expect(
      off(await picture(pitch: 0), await picture(houses: false, pitch: 0)),
      0,
    );
    // Raised ground itself is not the same in every pixel each time.
    expect(
      off(
        await picture(hills: true),
        await picture(houses: false, hills: true),
      ),
      lessThan(1000),
    );
    expect(
      off(
        await picture(canvas: true),
        await picture(houses: false, canvas: true),
      ),
      0,
    );
    await tester.runAsync(() => server.close(force: true));
  }, skip: gpuSkip != false);

  test('smaller pictures are the average of the larger', () {
    final from = Uint32List.fromList([
      0xFF000000, 0xFF0000FF, 0x00000000, 0x00000000, //
      0xFF00FF00, 0xFFFF0000, 0x00000000, 0xFFFFFFFF,
    ]);
    expect(halved(from, 4, 2), [0xFF404040, 0x40404040]);
  });
}
