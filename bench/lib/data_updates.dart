import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:vmap/vmap.dart';

/// Moves every one of many points at once, over and over, and prints what it
/// takes: of the UI thread, until the map shows them, and of memory. Run by
/// tool/data_updates.sh, one kind of data to a process.
Future<void> main() async {
  try {
    await _run();
    exit(0);
  } catch (error, stack) {
    stdout.writeln('$error\n$stack');
    exit(1);
  }
}

/// A style of as many layers as those of real maps have, over no tiles.
final _style = VmapStyle.json({
  'version': 8,
  'sources': const {
    'map': {
      'type': 'geojson',
      'data': {'type': 'FeatureCollection', 'features': <Object?>[]},
    },
  },
  'layers': [
    for (var i = 0; i < 100; i++)
      {
        'id': 'road-$i',
        'type': 'line',
        'source': 'map',
        'filter': [
          'all',
          [
            '==',
            ['get', 'class'],
            'kind-$i',
          ],
          [
            '!=',
            ['get', 'brunnel'],
            'tunnel',
          ],
        ],
        'paint': {
          'line-color': [
            'match',
            ['get', 'subclass'],
            'a',
            '#fea',
            '#fff',
          ],
          'line-width': [
            'interpolate',
            ['exponential', 1.2],
            ['zoom'],
            5, 0.5, 12, 3, 18, 20, //
          ],
        },
      },
  ],
});

Future<void> _run() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SizedBox.expand());
  final env = Platform.environment;
  final kind = env['KIND']!, count = int.parse(env['COUNT']!);
  const rounds = 20;
  final random = math.Random(3);
  final things = [
    for (var i = 0; i < count; i++)
      _Thing(
        i,
        LatLng(
          36.1 + random.nextDouble() * 0.2,
          43.9 + random.nextDouble() * 0.2,
        ),
      ),
  ];
  const layer = VmapCircleLayer(
    radius: VmapValue(4),
    color: VmapValue.match('kind', {
      'bus': Color(0xFF1A73E8),
    }, otherwise: Color(0xFFE5484D)),
  );
  final json = VmapData.points(
    't',
    <_Thing>[],
    at: (t) => t.at,
    layers: const [layer],
  ).layers;
  VmapData data(List<_Thing> things) => kind == 'json'
      ? VmapData.json(
          sources: {
            't': {
              'type': 'geojson',
              'data': {
                'type': 'FeatureCollection',
                'features': [
                  for (final t in things)
                    {
                      'type': 'Feature',
                      'id': t.number,
                      'properties': t.properties,
                      'geometry': {
                        'type': 'Point',
                        'coordinates': [t.at.longitude, t.at.latitude],
                      },
                    },
                ],
              },
            },
          },
          layers: json,
        )
      : VmapData.points(
          't',
          things,
          at: (t) => t.at,
          idOf: (t) => t.number,
          properties: (t) => t.properties,
          layers: const [layer],
        );

  final engine = VmapEngine(style: _style)
    ..onError = (error) => stdout.writeln('$error');
  const camera = VmapCamera(center: LatLng(36.2, 44), zoom: 11);
  // The longest the thread was held, by a frame or by what goes to the tile
  // workers.
  Future<int> settle() async {
    var worst = 0;
    final clock = Stopwatch()..start();
    var calm = 0;
    var left = 0;
    while (calm < 2) {
      if (clock.elapsed.inSeconds > 20) {
        throw StateError(
          'not settled: ${engine.stats.tilesLoading} ${engine.stats.busy}',
        );
      }
      await Future<void>.delayed(const Duration(milliseconds: 2));
      worst = math.max(worst, clock.elapsedMicroseconds - left - 2000);
      final at = clock.elapsedMicroseconds;
      final recorder = ui.PictureRecorder();
      engine.paint(ui.Canvas(recorder), const ui.Size(1280, 800), camera);
      // Rasterized, as the GPU has only so many frames under way at once.
      final picture = recorder.endRecording();
      final image = picture.toImageSync(1280, 800);
      picture.dispose();
      worst = math.max(worst, clock.elapsedMicroseconds - at);
      await image.toByteData();
      image.dispose();
      left = clock.elapsedMicroseconds;
      final s = engine.stats;
      calm = engine.styleLoaded && s.tilesLoading == 0 && !s.busy
          ? calm + 1
          : 0;
    }
    return worst;
  }

  await settle();
  final before = ProcessInfo.currentRss;
  engine.data = [data(things)];
  await settle();
  final held = ProcessInfo.currentRss;
  final made_ = <int>[],
      ui_ = <int>[],
      shown = <int>[],
      frames = <int>[],
      same = <int>[];
  final clock = Stopwatch();
  var now = things;
  for (var i = 0; i < rounds; i++) {
    now = [for (final t in now) t.moved(random)];
    clock
      ..reset()
      ..start();
    final made = data(now)..sources;
    made_.add(clock.elapsedMicroseconds);
    engine.data = [made];
    ui_.add(clock.elapsedMicroseconds);
    frames.add(await settle());
    shown.add(clock.elapsedMicroseconds);
    clock.reset();
    engine.data = [data(now)];
    same.add(clock.elapsedMicroseconds);
  }
  String ms(List<int> all) =>
      ((all..sort())[all.length ~/ 2] / 1000).toStringAsFixed(1).padLeft(7);
  String mb(int bytes) => (bytes / 1e6).toStringAsFixed(0).padLeft(5);
  stdout.writeln(
    '${kind.padRight(6)} ${'$count'.padLeft(7)} '
    'make ${ms(made_)} ms  set ${ms(ui_)} ms  shown ${ms(shown)} ms  then held ${ms(frames)} ms  '
    'same again ${ms(same)} ms  '
    'first ${mb(held - before)} MB  '
    'peak ${mb(ProcessInfo.maxRss - before)} MB',
  );
  engine.dispose();
}

class _Thing {
  const _Thing(this.number, this.at);

  final int number;
  final LatLng at;

  Map<String, Object?> get properties => {
    'kind': number.isEven ? 'bus' : 'taxi',
    'name': 'Thing $number',
    'speed': number % 90 + 0.5,
  };

  _Thing moved(math.Random random) => _Thing(
    number,
    LatLng(
      at.latitude + (random.nextDouble() - 0.5) * 0.001,
      at.longitude + (random.nextDouble() - 0.5) * 0.001,
    ),
  );
}
