@Tags(['gpu'])
library;

import 'dart:io';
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

LatLng _at(double east, double north) =>
    LatLng(_middle.latitude + north / 111000, _middle.longitude + east / 77000);

/// A tile of heights in Terrarium's encoding: ridges 1,200 metres high.
Future<Uint8List> _ridges() async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  final paint = ui.Paint()..isAntiAlias = false;
  for (var y = 0; y < 256; y += 2) {
    for (var x = 0; x < 256; x += 2) {
      final v = 32768 + ((x % 64 - 32).abs() + (y % 128 - 64).abs()) * 12;
      canvas.drawRect(
        ui.Rect.fromLTWH(x * 1.0, y * 1.0, 2, 2),
        paint..color = ui.Color.fromARGB(255, v ~/ 256, v % 256, 0),
      );
    }
  }
  final image = await recorder.endRecording().toImage(256, 256);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  return data!.buffer.asUint8List();
}

/// A black pane of 300 metres that stands on the ground.
class _Pane extends VmapCustomLayer {
  _Pane(this.at, this.shaders);

  final LatLng at;
  final gpu.ShaderLibrary shaders;
  late final gpu.RenderPipeline _pipeline;
  late final gpu.BufferView _corners;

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
        (1, 2),
        (-1, 0),
        (1, 2),
      ]) ...[x * 150.0, y * 150.0],
      -150,
      300,
    ]).buffer.asByteData();
    _corners = gpu.BufferView(
      gpu.gpuContext.createDeviceBufferWithCopy(bytes),
      offsetInBytes: 0,
      lengthInBytes: bytes.lengthInBytes,
    );
  }

  @override
  void draw(VmapCustomFrame frame, gpu.RenderPass pass) {
    final upright = frame.matrixAt(at)!
      ..multiply(Matrix4(1, 0, 0, 0, 0, 0, 1, 0, 0, 1, 0, 0, 0, 0, 0, 1));
    pass
      ..bindPipeline(_pipeline)
      ..setColorBlendEnable(false)
      ..bindVertexBuffer(_corners)
      ..bindUniform(
        shaders['StencilVertex']!.getUniformSlot('FrameInfo'),
        frame.uniform(
          Float32List.fromList(upright.storage).buffer.asByteData(),
        ),
      )
      ..draw(6);
  }
}

void main() {
  testWidgets(
    'what stands on hills looks the same on the globe as on the flat map',
    skip: !hasGpu,
    (tester) async {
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

      Future<ByteData> picture(String projection, {bool bare = false}) async {
        final controller = VmapController(
          const VmapCamera(center: _middle, zoom: 13, pitch: 45, bearing: 20),
        );
        final fleet = VmapFleet<int>(
          icons: [
            VmapFleetIcon.arrow,
            VmapFleetIcon.drawn(
              const Size(12, 24),
              (canvas, size) => canvas.drawRect(
                Offset.zero & size,
                ui.Paint()..color = const Color(0xFFFF00FF),
              ),
              stands: true,
              anchor: Alignment.bottomCenter,
            ),
          ],
        );
        for (var i = 0; i < 20; i++) {
          fleet.move(
            i,
            _at(-2000 + (i % 5) * 900, -1500 + (i ~/ 5) * 900),
            heading: i * 30,
            icon: i % 2,
          );
        }
        final engine = VmapEngine(
          style: VmapStyle.json({
            'version': 8,
            'projection': {'type': projection},
            'sources': {
              'dem': {
                'type': 'raster-dem',
                'tiles': ['http://127.0.0.1:${server.port}/{z}/{x}/{y}.png'],
                'encoding': 'terrarium',
                'tileSize': 256,
              },
              'mine': {
                'type': 'geojson',
                'data': {
                  'type': 'MultiPolygon',
                  'coordinates': [
                    for (var i = 0; i < 12; i++)
                      [
                        [
                          for (final (dx, dy) in const [
                            (0, 0),
                            (200, 0),
                            (200, 200),
                            (0, 200),
                            (0, 0),
                          ])
                            if (_at(
                                  -1700 + (i % 4) * 1000.0 + dx,
                                  -1200 + (i ~/ 4) * 1100.0 + dy,
                                )
                                case final at)
                              [at.longitude, at.latitude],
                        ],
                      ],
                  ],
                },
              },
            },
            'terrain': const {'source': 'dem'},
            'layers': const [
              {
                'id': 'land',
                'type': 'background',
                'paint': {'background-color': '#dfe8d8'},
              },
              {
                'id': 'towers',
                'type': 'fill-extrusion',
                'source': 'mine',
                'paint': {
                  'fill-extrusion-height': 400,
                  'fill-extrusion-color': '#e0a040',
                },
              },
            ],
          }),
          customLayers: [
            if (!bare) ...[
              VmapRoute(
                path: [
                  for (var i = 0; i <= 40; i++)
                    _at(-2000 + i * 100, i.isEven ? 300 : -300),
                ],
              ),
              fleet,
              _Pane(_at(700, 400), library),
            ],
          ],
          debugRenderer: GpuMap.withShaders(library, GpuHeap()),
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
        for (var i = 0; i < 60; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 30)),
          );
          await tester.pump(const Duration(milliseconds: 50));
        }
        expect(engine.drawingWith, VmapRenderer.gpu);
        final box =
            shot.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final pixels = (await tester.runAsync(
          () async => (await (await box.toImage()).toByteData())!,
        ))!;
        await tester.pumpWidget(const SizedBox());
        engine.dispose();
        controller.dispose();
        return pixels;
      }

      /// The share of the pixels that differ by more than a shade.
      double apart(ByteData a, ByteData b) {
        var n = 0;
        for (var i = 0; i < a.lengthInBytes; i += 4) {
          for (var c = i; c < i + 3; c++) {
            if ((a.getUint8(c) - b.getUint8(c)).abs() <= 60) continue;
            n++;
            break;
          }
        }
        return n / (a.lengthInBytes / 4);
      }

      final flat = await picture('mercator');
      final round = await picture('vertical-perspective');
      expect(apart(flat, round), lessThan(0.005));
      expect(
        apart(flat, await picture('mercator', bare: true)),
        greaterThan(0.03),
      );
    },
  );
}
