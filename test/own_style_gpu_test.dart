@Tags(['gpu'])
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/gpu/gpu_buffers.dart';
import 'package:vmap/src/gpu/gpu_map.dart';
import 'package:vmap/src/platform/io.dart' show readImagesAnew;
import 'package:vmap/vmap.dart';

import 'support/gpu.dart';
import 'support/lossy.dart';

const _side = 256;
const _places = 'test/fixtures/places';
const _failures = 'build/own_style';

const _views = {
  'flat': VmapCamera(center: LatLng(36.2000, 44.0222), zoom: 15.4),
  'tilted': VmapCamera(
    center: LatLng(36.1964, 44.0211),
    zoom: 15.8,
    pitch: 55,
    bearing: 20,
  ),
  'hills': VmapCamera(
    center: LatLng(45.9763, 7.6586),
    zoom: 12.6,
    pitch: 45,
    bearing: 222,
  ),
  'globe': VmapCamera(center: LatLng(36, 20), zoom: 0.6),
};

/// The tiles of [_places], and nothing where there is none.
Future<HttpServer> _serve(List<String> missing) async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  server.listen((request) async {
    final path = request.uri.path;
    final response = request.response;
    final file = File('$_places$path');
    if (path == '/planet') {
      response.write(
        jsonEncode({
          'tilejson': '3.0.0',
          'tiles': ['http://127.0.0.1:${server.port}/map/{z}/{x}/{y}.pbf'],
          'maxzoom': 14,
        }),
      );
    } else if (file.existsSync()) {
      response.add(file.readAsBytesSync());
    } else {
      missing.add(path);
      response.statusCode = HttpStatus.notFound;
    }
    await response.close();
  });
  return server;
}

/// How much of the picture differs, by the mean colour of squares of four
/// pixels: how edges are smoothed differs between drivers.
double _apart(ByteData a, ByteData b) {
  const square = 4, far = 6;
  var differ = 0, all = 0;
  for (var y = 0; y < _side; y += square) {
    for (var x = 0; x < _side; x += square) {
      var most = 0;
      for (var c = 0; c < 3; c++) {
        var sum = 0;
        for (var i = 0; i < square * square; i++) {
          final at = ((y + i ~/ square) * _side + x + i % square) * 4 + c;
          sum += a.getUint8(at) - b.getUint8(at);
        }
        if (sum.abs() > most) most = sum.abs();
      }
      all++;
      if (most > far * square * square) differ++;
    }
  }
  return differ / all;
}

Future<ByteData> _read(File file) async {
  final codec = await ui.instantiateImageCodec(file.readAsBytesSync());
  final image = (await codec.getNextFrame()).image;
  final pixels = (await image.toByteData())!;
  image.dispose();
  return pixels;
}

void main() {
  for (final name in _views.keys) {
    for (final (night, lossy) in [
      (false, false),
      (true, false),
      if (name == 'hills') (false, true),
    ]) {
      final picture = night ? '$name-night' : name;
      final on = lossy ? ' on a GPU that draws with a loss' : '';
      testWidgets(
        'the built in style looks as it did: $picture$on',
        skip: !hasGpu,
        (tester) async {
          if (lossy) readImagesAnew(readWithLoss);
          addTearDown(readImagesAnew);
          HttpOverrides.global = null;
          tester.view
            ..physicalSize = const Size.square(_side * 1.0)
            ..devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          final library = (await tester.runAsync(gpuDevice))!.$1;
          final missing = <String>[], errors = <VmapError>[];
          final server = (await tester.runAsync(() => _serve(missing)))!;
          final from = 'http://127.0.0.1:${server.port}';
          final controller = VmapController(_views[name]!);
          addTearDown(controller.dispose);
          final engine = VmapEngine(
            style: VmapStyle.builtIn(
              palette: night ? VmapPalette.dark : VmapPalette.light,
              tileJsonUrl: '$from/planet',
              hills: name == 'hills'
                  ? VmapHills(tiles: '$from/heights/{z}/{x}/{y}.png')
                  : null,
            ),
            config: const VmapConfig(
              rendering: VmapRenderOptions(effects: VmapEffects.full),
            ),
            debugRenderer: GpuMap.withShaders(
              library,
              GpuHeap(),
              multisample: true,
            ),
          )..onError = errors.add;
          final shot = GlobalKey();
          var idle = 0;
          await tester.pumpWidget(
            RepaintBoundary(
              key: shot,
              child: Vmap(
                controller: controller,
                engine: engine,
                attribution: false,
                onIdle: () => idle++,
              ),
            ),
          );
          // Idle, and then what fades in by the clock.
          var after = 0;
          for (var i = 0; i < 1500 && after < 60; i++) {
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 16)),
            );
            await tester.pump(const Duration(milliseconds: 16));
            await tester.runAsync(gpuFinished);
            if (idle > 0) after++;
          }
          expect(idle, greaterThan(0), reason: 'the map never came to rest');
          expect(engine.drawingWith, VmapRenderer.gpu);
          await tester.runAsync(() async {
            final box =
                shot.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary;
            final image = await box.toImage();
            final now = (await image.toByteData())!;
            final png = (await image.toByteData(
              format: ui.ImageByteFormat.png,
            ))!.buffer.asUint8List();
            image.dispose();
            final saved = File('$_places/pictures/$picture.png');
            if (autoUpdateGoldenFiles && !lossy) {
              saved
                ..createSync(recursive: true)
                ..writeAsBytesSync(png);
              debugPrint('$picture: ${missing.toSet()} $errors');
              return;
            }
            final apart = _apart(now, await _read(saved));
            debugPrint(
              'own style: $picture differs in ${(apart * 100).toStringAsFixed(2)}%',
            );
            if (apart > 0.005) {
              File('$_failures/$picture.png')
                ..createSync(recursive: true)
                ..writeAsBytesSync(png);
            }
            expect(
              apart,
              lessThanOrEqualTo(0.005),
              reason:
                  'What is drawn now is in $_failures. If it is meant, save it: '
                  'see $_places/README.md.',
            );
          });
          await tester.pumpWidget(const SizedBox());
          engine.dispose();
          await tester.runAsync(() => server.close(force: true));
        },
      );
    }
  }
}
