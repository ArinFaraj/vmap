@Tags(['gpu'])
library;

import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/gpu/gpu_buffers.dart';
import 'package:vmap/src/gpu/gpu_map.dart';
import 'package:vmap/vmap.dart';

import 'support/finger.dart';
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

void main() {
  testWidgets(
    'the place under a finger stays there over hills and on the globe',
    skip: !hasGpu,
    (tester) async {
      HttpOverrides.global = null;
      final (server, library) = (await tester.runAsync(() async {
        final hills = await _hills();
        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        server.listen((request) {
          request.response
            ..persistentConnection = false
            ..add(hills)
            ..close();
        });
        return (server, (await gpuDevice()).$1);
      }))!;
      addTearDown(() => server.close(force: true));

      Future<VmapCamera> play(
        VmapCamera camera,
        Offset from,
        Offset step, {
        bool hills = false,
        String? projection,
        bool pinch = false,
      }) async {
        final controller = VmapController(camera);
        final engine = VmapEngine(
          style: VmapStyle.json(
            {
              'version': 8,
              'sources': const <String, Object?>{},
              if (projection ?? (hills ? null : 'globe') case final type?)
                'projection': {'type': type},
              'layers': const [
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
          Vmap(
            key: UniqueKey(),
            controller: controller,
            engine: engine,
            attribution: false,
          ),
        );
        for (var i = 0; i < 40; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 15)),
          );
          await tester.pump(const Duration(milliseconds: 16));
        }
        final fingers = Fingers(tester);
        final held = controller.toLatLng(from)!;
        const apart = Offset(60, 0);
        await fingers.down(1, pinch ? from - apart : from);
        if (pinch) await fingers.down(2, from + apart);
        for (var i = 1; i <= 24; i++) {
          final to = from + step * i.toDouble();
          if (pinch) {
            final wide = apart * math.pow(2, i / 32).toDouble();
            await fingers.move(1, to - wide);
            await fingers.move(2, to + wide);
          } else {
            await fingers.move(1, to);
          }
          await fingers.frame();
          if (i < 3) continue;
          final off = (controller.toScreen(held)! - to).distance;
          expect(off, lessThan(1), reason: '$camera at frame $i');
        }
        await fingers.frame(200);
        final before = controller.toScreen(held)!;
        await fingers.up(1);
        if (pinch) await fingers.up(2);
        for (var i = 0; i < 30; i++) {
          await fingers.frame();
        }
        final after = controller.toScreen(held)!;
        expect(
          (after - before).distance,
          lessThan(1),
          reason: '$camera let go',
        );
        final end = controller.camera;
        await tester.pumpWidget(const SizedBox());
        engine.dispose();
        controller.dispose();
        return end;
      }

      const alps = VmapCamera(center: LatLng(45.97, 7.65), zoom: 12.5);
      final tilted = alps.copyWith(pitch: 60, zoom: 13.5);
      const down = Offset(0, 8), right = Offset(10, 0);
      await play(alps, const Offset(400, 400), -down, hills: true);
      await play(tilted, const Offset(400, 400), down, hills: true);
      await play(tilted, const Offset(300, 250), right, hills: true);
      await play(
        tilted.copyWith(zoom: 13.1),
        const Offset(250, 200),
        Offset.zero,
        hills: true,
        pinch: true,
      );
      // Raised ground on the globe, and half way from it to the flat map.
      for (final (type, zoom) in [
        ('vertical-perspective', 9.4),
        ('vertical-perspective', 11.4),
        ('globe', 11.6),
      ]) {
        final camera = tilted.copyWith(zoom: zoom);
        Future<void> hilly(Offset from, Offset step, {bool pinch = false}) =>
            play(
              camera,
              from,
              step,
              hills: true,
              projection: type,
              pinch: pinch,
            );
        await hilly(const Offset(400, 400), down);
        await hilly(const Offset(300, 250), right);
        // Within one zoom level: the server has another ground for each.
        if (type != 'globe') {
          await play(
            tilted.copyWith(zoom: zoom.floor() + 0.1),
            const Offset(250, 300),
            Offset.zero,
            hills: true,
            projection: type,
            pinch: true,
          );
        }
      }

      const far = VmapCamera(center: LatLng(20, 10), zoom: 2);
      final north = await play(far, const Offset(400, 300), down);
      expect(north.center.latitude, greaterThan(50));
      double size(VmapCamera c) =>
          c.zoom -
          math.log(math.cos(c.center.latitude * math.pi / 180)) / math.ln2;
      expect(size(north), closeTo(size(far), 1e-6));
      await play(far, const Offset(400, 200), const Offset(8, 0));
      await play(far, const Offset(560, 300), -right);
      await play(far, const Offset(480, 220), Offset.zero, pinch: true);
      await play(
        far.copyWith(zoom: 5, bearing: 40, pitch: 40),
        const Offset(600, 200),
        const Offset(-10, 8),
      );
    },
  );
}
