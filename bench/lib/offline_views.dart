import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:vmap/vmap.dart';

/// Draws a few views offscreen from a server, or from the regions downloaded
/// around them. Run by tool/offline_views.sh, which stops the server between
/// the two.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SizedBox.expand());
  final env = Platform.environment;
  final phase = env['PHASE']!, out = env['OUT']!, server = env['SERVER']!;
  final wanted = env['ONLY']!.split(',');
  final views = jsonDecode(File(env['VIEWS']!).readAsStringSync()) as Map;
  final report = File('$out/$phase.txt').openWrite();
  void say(String line) {
    stdout.writeln(line);
    report.writeln(line);
  }

  var failed = false;
  for (final view in (views['views']! as List).cast<Map>()) {
    if (!wanted.contains(view['name'])) continue;
    try {
      await _View(view, server, out, phase, say).run();
    } catch (error, stack) {
      failed = true;
      say('${view['name']} failed: $error\n$stack');
    }
  }
  await report.close();
  exit(failed ? 1 : 0);
}

class _View {
  _View(Map<Object?, Object?> json, this.server, this.out, this.phase, this.say)
    : name = json['name']! as String,
      style = VmapStyle.url(
        '$server/style/liberty/${(json['style']! as List).join(',')}',
      ),
      camera = VmapCamera(
        center: LatLng(
          (json['lat']! as num).toDouble(),
          (json['lng']! as num).toDouble(),
        ),
        zoom: (json['zoom']! as num).toDouble(),
        pitch: (json['pitch']! as num).toDouble(),
        bearing: (json['bearing']! as num).toDouble(),
      );

  final String name, server, out, phase;
  final VmapStyle style;
  final VmapCamera camera;
  final void Function(String line) say;

  static const _size = ui.Size(1280, 800);

  Future<void> run() async {
    final config = VmapConfig(cache: VmapCache('$out/kept'));
    if (phase == 'download') {
      final offline = VmapOffline(config);
      final reach = 40 * math.pow(2, 12 - camera.zoom) / 111;
      final region = VmapRegion(
        name: name,
        style: style,
        bounds: VmapBounds(
          LatLng(
            camera.center.latitude - reach,
            camera.center.longitude - reach * 1.5,
          ),
          LatLng(
            camera.center.latitude + reach,
            camera.center.longitude + reach * 1.5,
          ),
        ),
        maxZoom: camera.zoom.ceilToDouble(),
      );
      final clock = Stopwatch()..start();
      final last = await offline.download(region).last;
      final kept = last.region!;
      say(
        '$name: ${kept.tiles} tiles, ${last.total} files, '
        '${(kept.bytes / 1e6).toStringAsFixed(1)} MB in '
        '${(clock.elapsedMilliseconds / 1000).toStringAsFixed(1)} s, '
        '${last.failed} failed',
      );
      if (!kept.complete) throw StateError('The region is not whole');
      return;
    }
    await _draw(config, camera, compared: true);
    // Closer than the region is kept for, from its deepest tiles.
    if (phase == 'offline') {
      final closer = camera.copyWith(zoom: camera.zoom.ceilToDouble() + 1);
      await _draw(config, closer, compared: false);
    }
  }

  Future<void> _draw(
    VmapConfig config,
    VmapCamera camera, {
    required bool compared,
  }) async {
    final errors = <String>{};
    final engine = VmapEngine(
      style: style,
      config: phase == 'offline' ? config : const VmapConfig(),
    )..onError = (error) => errors.add('$error');
    final clock = Stopwatch()..start();
    ui.Image? last;
    var calm = 0;
    while (calm < 6) {
      if (clock.elapsed.inSeconds > 100) {
        throw StateError('not settled $errors');
      }
      final recorder = ui.PictureRecorder();
      engine.paint(ui.Canvas(recorder), _size, camera);
      final picture = recorder.endRecording();
      last?.dispose();
      last = picture.toImageSync(_size.width.round(), _size.height.round());
      picture.dispose();
      await last.toByteData();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      final s = engine.stats;
      final idle =
          engine.styleLoaded &&
          s.tilesLoading == 0 &&
          s.resourcesLoading == 0 &&
          !s.busy;
      calm = idle ? calm + 1 : 0;
    }
    final png = await last!.toByteData(format: ui.ImageByteFormat.png);
    final file = compared ? name : '$name-closer';
    File('$out/$phase/$file.png').writeAsBytesSync(png!.buffer.asUint8List());
    say(
      '$file $phase: settled in ${clock.elapsedMilliseconds} ms with '
      '${engine.drawingWith.name}, ${errors.length} kinds of errors'
      '${errors.take(3).map((e) => '\n  $e').join()}',
    );
    final empty = engine.stats.tilesDrawn == 0;
    engine.dispose();
    if (empty) throw StateError('$file shows no tiles');
    if (compared && phase == 'offline') await _compare(last);
  }

  /// Fails when more than one pixel in ten thousand is another than in the
  /// picture drawn from the server: two runs from one server differ by a few.
  Future<void> _compare(ui.Image picture) async {
    final codec = await ui.instantiateImageCodec(
      File('$out/online/$name.png').readAsBytesSync(),
    );
    final a = (await picture.toByteData())!.buffer.asUint8List();
    final b = (await (await codec.getNextFrame()).image.toByteData())!.buffer
        .asUint8List();
    var other = 0;
    for (var i = 0; i < a.length; i += 4) {
      for (var c = i; c < i + 3; c++) {
        if ((a[c] - b[c]).abs() <= 8) continue;
        other++;
        break;
      }
    }
    say('$name: $other of ${a.length ~/ 4} pixels are not as from the server');
    if (other > a.length / 4 / 10000) throw StateError('Another picture');
  }
}
