@Tags(['gpu'])
library;

import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/custom_layer.dart';
import 'package:vmap/moving.dart';
import 'package:vmap/src/gpu/gpu_buffers.dart';
import 'package:vmap/src/gpu/gpu_map.dart';
import 'package:vmap/src/gpu/gpu_shim/gpu.dart' as gpu;
import 'package:vmap/vmap.dart';

import 'support/gpu.dart';

const _middle = LatLng(45.98, 7.66);

List<double> _at(double east, double north) => [
  _middle.longitude + east / 77000,
  _middle.latitude + north / 111000,
];

/// Heights in Terrarium's encoding, the same in every tile: ridges.
Future<Uint8List> _ridges() async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  final paint = ui.Paint()..isAntiAlias = false;
  for (var x = 0; x < 256; x += 2) {
    final v = 32768 + (x % 64 - 32).abs() * 12;
    canvas.drawRect(
      ui.Rect.fromLTWH(x * 1.0, 0, 2, 256),
      paint..color = ui.Color.fromARGB(255, v ~/ 256, v % 256, 0),
    );
  }
  final image = await recorder.endRecording().toImage(256, 256);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  return data!.buffer.asUint8List();
}

/// Panes of 500 metres by 250 that stand among the towers: black
/// on hills, and on the flat map holes in the image that show what is under it.
class _Panes extends VmapCustomLayer {
  _Panes(this.shaders, this.places, {super.before});

  final gpu.ShaderLibrary shaders;
  final List<LatLng> places;
  late gpu.RenderPipeline _pipeline;
  late gpu.BufferView _corners;

  @override
  void load() {
    _pipeline = gpu.gpuContext.createRenderPipeline(
      shaders['StencilVertex']!,
      shaders['StencilFragment']!,
    );
    final bytes = Float32List.fromList([
      for (final (x, y) in const [
        (-1, 0),
        (1, 0),
        (1, 1),
        (-1, 0),
        (1, 1),
        (-1, 1),
      ]) ...[x * 250.0, y * 250.0],
    ]).buffer.asByteData();
    _corners = gpu.BufferView(
      gpu.gpuContext.createDeviceBufferWithCopy(bytes),
      offsetInBytes: 0,
      lengthInBytes: bytes.lengthInBytes,
    );
  }

  @override
  void draw(VmapCustomFrame frame, gpu.RenderPass pass) {
    pass
      ..bindPipeline(_pipeline)
      ..setColorBlendEnable(false)
      ..bindVertexBuffer(_corners);
    for (final place in places) {
      final upright = frame.matrixAt(place)
        ?..multiply(Matrix4(1, 0, 0, 0, 0, 0, 1, 0, 0, 1, 0, 0, 0, 0, 0, 1));
      if (upright == null) continue;
      pass
        ..bindUniform(
          shaders['StencilVertex']!.getUniformSlot('FrameInfo'),
          frame.uniform(
            Float32List.fromList(upright.storage).buffer.asByteData(),
          ),
        )
        ..draw(6);
    }
  }
}

/// What an app draws among the towers: panes under them in the style and over
/// them, a fleet and a route.
List<VmapCustomLayer> _things(
  gpu.ShaderLibrary shaders, {
  required bool panes,
}) {
  LatLng at(double east, double north) {
    final [lng, lat] = _at(east, north);
    return LatLng(lat, lng);
  }

  final fleet = VmapFleet<int>(behindBuildings: 0.3);
  for (var i = 0; i < 60; i++) {
    fleet.move(
      i,
      at(-1800 + (i % 10) * 400, -1200 + (i ~/ 10) * 600),
      heading: i * 30,
    );
  }
  return [
    if (panes) ...[
      _Panes(shaders, [at(-600, 200), at(1000, 1000)], before: 'towers'),
      _Panes(shaders, [at(200, 600), at(-1000, -600), at(400, -200)]),
    ],
    fleet,
    VmapRoute(
      path: [at(-3000, -1800), at(200, 200), at(200, 3000), at(3000, 3000)],
    ),
  ];
}

void main() {
  _compare(
    'buildings look the same where one pass may not hold them all',
    const [
      ('mercator', 0.6, 20.0, true, ''),
      ('mercator', 1.0, 160.0, true, ''),
      ('vertical-perspective', 0.6, 250.0, true, ''),
      ('mercator', 1.0, 340.0, false, ''),
      ('mercator', 0.6, 100.0, false, ''),
    ],
  );
  _compare('so do they beside things of the app and other buildings', const [
    ('mercator', 0.6, 20.0, true, 'things'),
    ('mercator', 1.0, 160.0, true, 'things panes two'),
    ('vertical-perspective', 0.6, 250.0, true, 'things panes'),
    ('mercator', 1.0, 340.0, false, 'things panes'),
    ('mercator', 0.6, 100.0, false, 'things panes two'),
    ('mercator', 0.6, 100.0, false, 'things panes samples'),
    ('mercator', 0.6, 200.0, false, 'two'),
  ]);
  _compare('fog lies behind buildings under a layer on the ground', const [
    ('mercator', 1.0, 20.0, false, 'fog'),
    ('mercator', 0.6, 100.0, false, 'fog'),
  ]);
}

void _compare(String name, List<(String, double, double, bool, String)> cases) {
  testWidgets(name, skip: !hasGpu, (tester) async {
    HttpOverrides.global = null;
    final (server, library) = (await tester.runAsync(() async {
      final ridges = await _ridges();
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((request) {
        request.response
          ..persistentConnection = false
          ..add(ridges)
          ..close();
      });
      return (server, (await gpuDevice()).$1);
    }))!;
    addTearDown(() => server.close(force: true));

    Future<(ByteData, double)> picture(
      String projection,
      double opacity,
      double bearing, {
      required bool hills,
      bool things = false,
      bool panes = false,
      bool two = false,
      bool samples = false,
      bool fog = false,
      int? passBytes,
    }) async {
      final controller = VmapController(
        VmapCamera(
          center: _middle,
          zoom: 14.4,
          pitch: fog ? 75 : 60,
          bearing: bearing,
        ),
      );
      final gpu = GpuMap.withShaders(library, GpuHeap(), multisample: samples);
      if (passBytes != null) gpu.debugPassBytes = passBytes;
      final engine = VmapEngine(
        style: VmapStyle.json({
          'version': 8,
          'projection': {'type': projection},
          if (fog)
            'sky': const {
              'fog-color': '#ff0000',
              'horizon-color': '#ff0000',
              'fog-ground-blend': 0,
            },
          'sources': {
            if (hills)
              'dem': {
                'type': 'raster-dem',
                'tiles': ['http://127.0.0.1:${server.port}/{z}/{x}/{y}.png'],
                'encoding': 'terrarium',
                'tileSize': 256,
              },
            'mine': {
              'type': 'geojson',
              'data': {
                'type': 'FeatureCollection',
                'features': [
                  for (var i = 0; i < 400; i++)
                    {
                      'type': 'Feature',
                      'properties': {
                        'color': ['#e0a040', '#4080e0', '#50b060'][i % 3],
                        'height': 100 + i * 37 % 200,
                      },
                      'geometry': {
                        'type': 'Polygon',
                        'coordinates': [
                          [
                            for (var a = 0; a <= 200; a++)
                              _at(
                                -4000 +
                                    (i % 20) * 400 +
                                    90 * math.cos(a % 200 * math.pi / 100),
                                -4000 +
                                    (i ~/ 20) * 400 +
                                    90 * math.sin(a % 200 * math.pi / 100),
                              ),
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
              'id': 'land',
              'type': 'background',
              'paint': {'background-color': '#dfe8d8'},
            },
            {
              'id': 'towers',
              'type': 'fill-extrusion',
              'source': 'mine',
              'paint': {
                'fill-extrusion-height': ['get', 'height'],
                'fill-extrusion-color': ['get', 'color'],
                'fill-extrusion-opacity': opacity,
              },
              if (two)
                'filter': const [
                  '<',
                  ['get', 'height'],
                  200,
                ],
            },
            if (two)
              {
                'id': 'high towers',
                'type': 'fill-extrusion',
                'source': 'mine',
                'filter': const [
                  '>=',
                  ['get', 'height'],
                  200,
                ],
                'paint': {
                  'fill-extrusion-height': const ['get', 'height'],
                  'fill-extrusion-color': '#c04060',
                  'fill-extrusion-opacity': opacity,
                },
              },
            if (fog)
              const {
                'id': 'edge',
                'type': 'line',
                'source': 'mine',
                'filter': [
                  '<',
                  ['get', 'height'],
                  105,
                ],
                'paint': {'line-color': '#203040', 'line-width': 2},
              },
          ],
        }),
        debugRenderer: gpu,
      );
      if (things) engine.customLayers = _things(library, panes: panes);
      final shot = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: shot,
          child: Vmap(
            key: UniqueKey(),
            controller: controller,
            engine: engine,
            attribution: false,
            limits: const VmapLimits(maxPitch: 85),
          ),
        ),
      );
      for (var i = 0; i < 40; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 30)),
        );
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(engine.drawingWith, VmapRenderer.gpu);
      final most = gpu.debugMostBytes;
      final box =
          shot.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final pixels = (await tester.runAsync(
        () async => (await (await box.toImage()).toByteData())!,
      ))!;
      await tester.pumpWidget(const SizedBox());
      engine.dispose();
      controller.dispose();
      return (pixels, most);
    }

    for (final (projection, opacity, bearing, hills, beside) in cases) {
      final how = '$projection $opacity $bearing $hills $beside';
      final (whole, most) = await picture(
        projection,
        opacity,
        bearing,
        hills: hills,
        things: beside.contains('things'),
        panes: beside.contains('panes'),
        two: beside.contains('two'),
        samples: beside.contains('samples'),
        fog: beside.contains('fog'),
        passBytes: 1 << 30,
      );
      // Enough for the ground, and a part of the buildings.
      // The globe takes more tiles, which are coarser past half the limit.
      final limit = switch (projection) {
        _ when beside == 'fog' => 8 << 20,
        _ when !hills => 6 << 20,
        'mercator' => 19 << 20,
        _ => 72 << 20,
      };
      expect(most, greaterThan(limit * 1.15), reason: how);
      final (parts, least) = await picture(
        projection,
        opacity,
        bearing,
        hills: hills,
        things: beside.contains('things'),
        panes: beside.contains('panes'),
        two: beside.contains('two'),
        samples: beside.contains('samples'),
        fog: beside.contains('fog'),
        passBytes: limit,
      );
      expect(least, lessThanOrEqualTo(limit), reason: how);
      var off = 0;
      for (var i = 0; i < whole.lengthInBytes; i++) {
        if ((whole.getUint8(i) - parts.getUint8(i)).abs() > 8) off++;
      }
      expect(off / whole.lengthInBytes, lessThan(0.001), reason: how);
      expect(whole.buffer.asUint32List().toSet().length, greaterThan(20));
    }
  });
}
