@Tags(['gpu'])
library;

import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/gpu/gpu_buffers.dart';
import 'package:vmap/src/gpu/gpu_map.dart';
import 'package:vmap/vmap.dart';

import 'support/gpu.dart';

const _summit = LatLng(45.9764, 7.6585);
const _place = LatLng(45.985, 7.70);
const _dim = 256;

/// A tile of heights in Terrarium's encoding: a cone of 3,000 metres about
/// the middle of the tile, so nowhere on it is flat.
Future<List<int>> _cone() async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  final paint = ui.Paint()..isAntiAlias = false;
  for (var y = 0; y < _dim; y += 2) {
    for (var x = 0; x < _dim; x += 2) {
      final far = (Offset(x + 1, y + 1) - const Offset(128, 128)).distance;
      final v = (3000 - far * 16).clamp(0, 3000).round() + 32768;
      canvas.drawRect(
        ui.Rect.fromLTWH(x * 1.0, y * 1.0, 2, 2),
        paint..color = ui.Color.fromARGB(255, v ~/ 256, v % 256, 0),
      );
    }
  }
  final image = await recorder.endRecording().toImage(_dim, _dim);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  return data!.buffer.asUint8List();
}

/// The middle of what is drawn green, which only the circle is.
Offset? _green(ByteData pixels, int width) {
  var n = 0, sx = 0.0, sy = 0.0;
  for (var i = 0; i < pixels.lengthInBytes; i += 4) {
    if (pixels.getUint8(i + 1) < 200 ||
        pixels.getUint8(i) > 60 ||
        pixels.getUint8(i + 2) > 60) {
      continue;
    }
    final at = i ~/ 4;
    n++;
    sx += at % width + 0.5;
    sy += at ~/ width + 0.5;
  }
  return n == 0 ? null : Offset(sx / n, sy / n);
}

/// How many pixels no layer drew.
int _bare(ByteData pixels) {
  var n = 0;
  for (var i = 0; i < pixels.lengthInBytes; i += 4) {
    if (pixels.getUint8(i + 3) < 250 ||
        pixels.getUint8(i) + pixels.getUint8(i + 1) + pixels.getUint8(i + 2) <
            30) {
      n++;
    }
  }
  return n;
}

void main() {
  testWidgets(
    'hills whose heights come one by one rise whole, all on them together',
    skip: !hasGpu,
    (tester) async {
      HttpOverrides.global = null;
      final waiting = <HttpRequest>[];
      final (server, cone, library) = (await tester.runAsync(() async {
        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        server.listen(waiting.add);
        return (server, await _cone(), (await gpuDevice()).$1);
      }))!;
      addTearDown(() => server.close(force: true));
      final controller = VmapController(
        const VmapCamera(center: _summit, zoom: 11, pitch: 60, bearing: 40),
      );
      addTearDown(controller.dispose);
      final shot = GlobalKey();
      final engine = VmapEngine(
        style: VmapStyle.json(
          const {
            'version': 8,
            'sources': <String, Object?>{},
            'layers': [
              {
                'id': 'land',
                'type': 'background',
                'paint': {'background-color': '#999999'},
              },
            ],
          },
          hills: VmapHills(
            tiles: 'http://127.0.0.1:${server.port}/{z}/{x}/{y}.png',
            attribution: null,
          ),
        ),
        data: [
          VmapData.json(
            sources: {
              'mine': {
                'type': 'geojson',
                'data': {
                  'type': 'Point',
                  'coordinates': [_place.longitude, _place.latitude],
                },
              },
            },
            layers: const [
              {
                'id': 'mine',
                'type': 'circle',
                'source': 'mine',
                'paint': {'circle-color': '#00ff00', 'circle-radius': 6},
              },
            ],
          ),
        ],
        debugRenderer: GpuMap.withShaders(library, GpuHeap()),
      );
      addTearDown(engine.dispose);
      await tester.pumpWidget(
        RepaintBoundary(
          key: shot,
          child: Vmap(
            controller: controller,
            engine: engine,
            attribution: false,
            markers: const [
              VmapMarker(
                point: _place,
                width: 4,
                height: 4,
                child: SizedBox(key: ValueKey('marker')),
              ),
            ],
          ),
        ),
      );
      var watched = 0, moves = 0, farthest = 0.0;
      Offset? last;
      for (var frame = 0; frame < 240; frame++) {
        late ByteData pixels;
        await tester.runAsync(() async {
          if (frame > 20 && frame % 6 == 0 && waiting.isNotEmpty) {
            final response = waiting.removeAt(0).response
              ..persistentConnection = false
              ..add(cone);
            await response.close();
          }
          await Future<void>.delayed(const Duration(milliseconds: 16));
        });
        await tester.pump(const Duration(milliseconds: 16));
        await tester.runAsync(() async {
          await gpuFinished();
          final box =
              shot.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final image = await box.toImage();
          pixels = (await image.toByteData())!;
          image.dispose();
        });
        if (frame < 10) continue;
        expect(_bare(pixels), lessThan(5), reason: 'bare in frame $frame');
        final circle = _green(pixels, 800);
        if (circle == null) continue;
        watched++;
        final marker = tester.getCenter(find.byKey(const ValueKey('marker')));
        farthest = math.max(farthest, (marker - circle).distance);
        if (last != null && (circle - last).distance > 0.5) moves++;
        last = circle;
      }
      expect(waiting, isEmpty);
      expect(watched, greaterThan(100));
      expect(moves, greaterThan(3));
      expect(farthest, lessThan(3));
    },
  );
}
