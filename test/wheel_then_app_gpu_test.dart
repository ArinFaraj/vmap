@Tags(['gpu'])
library;

import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/gpu/gpu_buffers.dart';
import 'package:vmap/src/gpu/gpu_map.dart';
import 'package:vmap/vmap.dart';

import 'support/gpu.dart';

/// A tile of heights from 800 to 2,200 metres, up and down all over. Every
/// tile is this one, so the ground changes where the map takes another zoom.
Future<List<int>> _hills() async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  final paint = ui.Paint()..isAntiAlias = false;
  for (var y = 0; y < 256; y += 2) {
    for (var x = 0; x < 256; x += 2) {
      final height =
          1500 +
          700 *
              math.sin(x * 6 * math.pi / 256) *
              math.cos(y * 6 * math.pi / 256);
      final v = height.round() + 32768;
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

const _alps = VmapCamera(center: LatLng(45.97, 7.65), zoom: 13.5, pitch: 60);
const _away = VmapCamera(center: LatLng(46.2, 7.1), zoom: 12.2, pitch: 60);

void main() {
  for (final hills in [false, true]) {
    for (final stops in [true, false]) {
      for (final frames in [3, 18]) {
        testWidgets(
          'the app has the last word $frames frames after a turn of the wheel, '
          '${stops ? 'stopping the map' : 'moving it'}'
          '${hills ? ' over hills' : ''}',
          skip: !hasGpu,
          (tester) => _play(tester, hills, stops, frames),
        );
      }
    }
  }
}

Future<void> _play(
  WidgetTester tester,
  bool hills,
  bool stops,
  int frames,
) async {
  HttpOverrides.global = null;
  smallScreen(tester);
  final (server, library) = (await tester.runAsync(() async {
    final tile = await _hills();
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) {
      request.response
        ..persistentConnection = false
        ..add(tile)
        ..close();
    });
    return (server, (await gpuDevice()).$1);
  }))!;
  addTearDown(() => server.close(force: true));
  final controller = VmapController(_alps);
  final engine = VmapEngine(
    style: VmapStyle.json(
      const {
        'version': 8,
        'sources': <String, Object?>{},
        'layers': [
          {'id': 'land', 'type': 'background'},
        ],
      },
      hills: hills
          ? VmapHills(
              tiles: 'http://127.0.0.1:${server.port}/{z}/{x}/{y}.png',
              attribution: null,
            )
          : null,
    ),
    debugRenderer: GpuMap.withShaders(library, GpuHeap()),
  );
  await tester.pumpWidget(
    Vmap(controller: controller, engine: engine, attribution: false),
  );
  Future<void> rest(int frames) async {
    for (var i = 0; i < frames; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 16));
    }
  }

  await atRest(tester, engine);
  final mouse = TestPointer(1, PointerDeviceKind.mouse);
  await tester.sendEventToBinding(mouse.hover(const Offset(600, 150)));
  await tester.sendEventToBinding(mouse.scroll(const Offset(0, -300)));
  await rest(frames);
  if (stops) {
    controller.stop();
  } else {
    controller.camera = _away;
  }
  final told = controller.camera;
  await rest(50);
  final now = controller.camera;
  await tester.pumpWidget(const SizedBox());
  engine.dispose();
  controller.dispose();
  final off = math.max(
    (now.zoom - told.zoom).abs(),
    (now.center.latitude - told.center.latitude).abs(),
  );
  expect(off, lessThan(stops && hills ? .01 : 1e-6), reason: '$now for $told');
}
