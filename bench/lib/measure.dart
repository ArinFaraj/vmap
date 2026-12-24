// ignore_for_file: implementation_imports, avoid_print
import 'dart:async';
import 'dart:convert';
import 'dart:developer' as dev;
import 'dart:isolate';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_gpu/gpu.dart' as fg;
import 'package:vmap/vmap.dart';

const filter = String.fromEnvironment('VIEWS');
const passes = int.fromEnvironment('FRAMES', defaultValue: 60);

class V {
  const V(this.name, this.style, this.zoom, this.pitch, this.lat, this.lng);
  final String name, style;
  final double zoom, pitch, lat, lng;
}

const views = [
  V('city-flat-14', 'sky', 14, 0, 47.3769, 8.5417),
  V('city-flat-16', 'sky', 16, 0, 47.3769, 8.5417),
  V('city-tilt-16.5', 'sky', 16.5, 60, 47.3769, 8.5417),
  V('city-far-15.7', 'sky', 15.7, 72, 47.3769, 8.5417),
  V('terrain-13', 'terrain', 13, 60, 47.36, 8.50),
  V('globe-1.6', 'globe', 1.6, 0, 30, 8.54),
];

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SizedBox.expand());
  run().whenComplete(() => exit(0));
}

Future<void> run() async {
  for (final v in views) {
    if (filter.isNotEmpty && !filter.split(',').any(v.name.startsWith)) {
      continue;
    }
    await one(v);
  }
}

final _client = HttpClient();
Future<int> heapUsed() async {
  final info = await dev.Service.getInfo();
  final id = dev.Service.getIsolateId(Isolate.current)!;
  final req = await _client.getUrl(
    info.serverUri!.resolve('getMemoryUsage?isolateId=${Uri.encodeComponent(id)}'),
  );
  final res = await req.close();
  final body = await res.transform(utf8.decoder).join();
  final m = jsonDecode(body) as Map;
  if (m['result'] == null) throw body;
  return ((m['result'] as Map)['heapUsage'] as num).toInt();
}

Future<void> one(V v) async {
  final engine = VmapEngine(
    style: VmapStyle.url('http://127.0.0.1:8901/style/liberty/${v.style}'),
    rendering: const VmapRenderOptions(),
  )..onError = (e) => print('ERR $e');
  const w = 1280.0, h = 800.0, dpr = 2.0;
  ui.Image? last;
  var at = 0.0;
  void paint() {
    final rec = ui.PictureRecorder();
    final canvas = ui.Canvas(rec)..scale(dpr);
    engine.paint(
      canvas,
      const ui.Size(w, h),
      VmapCamera(
        center: LatLng(
          v.lat + at * 0.02 / math.pow(2, v.zoom - 10),
          v.lng + at * 0.03 / math.pow(2, v.zoom - 10),
        ),
        zoom: v.zoom,
        bearing: 20 + at * 4,
        pitch: v.pitch,
      ),
      devicePixelRatio: dpr,
    );
    final pic = rec.endRecording();
    last?.dispose();
    last = pic.toImageSync((w * dpr).round(), (h * dpr).round());
    pic.dispose();
  }

  Future<void> drain() async {
    await last!.toByteData();
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }

  final clock = Stopwatch()..start();
  final loadStart = ProcessInfo.currentRss;
  var calm = 0;
  while (calm < 6 && clock.elapsedMilliseconds < 60000) {
    paint();
    await drain();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    final s = engine.stats;
    calm =
        engine.styleLoaded &&
            s.tilesLoading == 0 &&
            s.resourcesLoading == 0 &&
            !s.busy
        ? calm + 1
        : 0;
  }
  final settled = clock.elapsedMilliseconds;
  final loadCounts = Map.of(fg.gpuCounts);
  final png = await last!.toByteData(format: ui.ImageByteFormat.png);
  File('/tmp/measure-${v.name}.png')
      .writeAsBytesSync(png!.buffer.asUint8List());

  Future<Map<String, Object?>> phase(
    int frames,
    void Function(int) move,
  ) async {
    for (var i = 0; i < 5; i++) {
      paint();
      await drain();
    }
    engine.stats.resetTimers();
    fg.gpuCounts.clear();
    final reused = engine.stats.gpuFramesReused;
    final perPaint = <int>[];
    for (var i = 0; i < frames; i++) {
      move(i);
      final t = Stopwatch()..start();
      paint();
      perPaint.add(t.elapsedMicroseconds);
      await drain();
    }
    perPaint.sort();
    final t = engine.stats.timings;
    return {
      'frames': frames,
      'reused': engine.stats.gpuFramesReused - reused,
      'counts': {
        for (final e in fg.gpuCounts.entries)
          e.key: double.parse((e.value / frames).toStringAsFixed(1)),
      },
      'paintMs': t.paintMicros / 1000 / math.max(1, t.frames),
      'paintP50': perPaint[frames ~/ 2] / 1000,
      'paintP95': perPaint[(frames * .95).floor()] / 1000,
      'labelMs': t.labelMicros / 1000 / math.max(1, t.frames),
      'placeMs': t.placeMicros / 1000 / math.max(1, t.frames),
      'maxPlaceMs': t.maxPlaceMicros / 1000,
      'maxLabelMs': t.maxLabelMicros / 1000,
      'maxPrepMs': t.maxPrepMicros / 1000,
      'maxDrawMs': t.maxDrawMicros / 1000,
    };
  }

  for (final moving in [false, true]) {
    try {
      final base = <int>[], one = <int>[];
      for (var i = 0; i < 25; i++) {
        final a = await heapUsed();
        final b = await heapUsed();
        if (moving) at = (i + 1) / 40;
        paint();
        final c = await heapUsed();
        base.add(b - a);
        one.add(c - b);
        await drain();
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      base.sort();
      one.sort();
      print('ALLOC ${v.name} moving=$moving base ${base[12]} frame ${one[12]} net ${one[12] - base[12]} all $one');
    } catch (e) {
      print('ALLOC failed $e');
    }
  }
  at = 0;
  final still = await phase(20, (_) {});
  final moving = await phase(passes, (i) => at = (i + 1) / passes);
  final png2 = await last!.toByteData(format: ui.ImageByteFormat.png);
  File('/tmp/measure-${v.name}-end.png')
      .writeAsBytesSync(png2!.buffer.asUint8List());
  print(
    'VIEW ${jsonEncode({'name': v.name, 'settledMs': settled, 'tiles': engine.stats.tilesDrawn, 'cached': engine.stats.tilesCached, 'states': engine.stats.labelStates, 'sprites': engine.stats.labelSprites, 'rssMb': [loadStart >> 20, ProcessInfo.currentRss >> 20], 'load': loadCounts, 'still': still, 'moving': moving})}',
  );
  last?.dispose();
  engine.dispose();
  fg.gpuCounts.clear();
}
