import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:vmap/src/camera/camera.dart';
import 'package:vmap/src/camera/map_camera.dart';
import 'package:vmap/src/camera/mercator.dart';
import 'package:vmap/src/labels/label_state.dart';
import 'package:vmap/src/labels/labels.dart';
import 'package:vmap/src/labels/text_style.dart';
import 'package:vmap/src/style/sprites.dart';
import 'package:vmap/src/style/style_model.dart';
import 'package:vmap/src/text/glyphs/glyph_layout.dart';
import 'package:vmap/src/tiles/built_tile.dart';

const _size = ui.Size(400, 400);
const _zoom = 2.0;
const _world = 1024.0;
const _span = 0.25;

final _sheet = StyleSheet.compile({
  'version': 8,
  'sources': {
    'places': {'type': 'vector', 'url': 'https://example.org/planet'},
  },
  'layers': [
    {
      'id': 'names',
      'type': 'symbol',
      'source': 'places',
      'source-layer': 'place',
      'layout': {
        'text-field': ['get', 'name'],
        'text-size': 14,
      },
    },
    {
      'id': 'beside',
      'type': 'symbol',
      'source': 'places',
      'source-layer': 'place',
      'layout': {
        'text-field': ['get', 'name'],
        'text-size': 14,
        'text-variable-anchor': ['left', 'right'],
      },
    },
    {
      'id': 'growing',
      'type': 'symbol',
      'source': 'places',
      'source-layer': 'place',
      'layout': {
        'text-field': ['get', 'name'],
        'text-size': [
          'interpolate',
          ['linear'],
          ['zoom'],
          1,
          10,
          1.5,
          20,
        ],
      },
    },
    {
      'id': 'about',
      'type': 'symbol',
      'source': 'places',
      'source-layer': 'place',
      'layout': {
        'text-field': ['get', 'name'],
        'text-size': 14,
        'text-variable-anchor': ['top', 'left', 'right', 'bottom'],
        'text-radial-offset': 1,
        'text-justify': 'auto',
      },
    },
    {
      'id': 'marked',
      'type': 'symbol',
      'source': 'places',
      'source-layer': 'place',
      'layout': {
        'text-field': ['get', 'name'],
        'text-size': 14,
        'text-anchor': 'top',
        'icon-image': 'dot',
      },
    },
  ],
});

LabelCandidate _place(
  String key,
  double x,
  double y, {
  int rank = 5,
  String? text,
  int layer = 0,
  String icon = '',
}) => TileLabel(
  key,
  BuiltLabel(
    layer,
    rank,
    text ?? key,
    x / _world / _span * tileExtent,
    y / _world / _span * tileExtent,
    null,
    icon: icon,
  ),
  0,
  0,
  _span,
);

LabelEngine _engine() => LabelEngine(const VmapTextStyle())
  ..symbols = _sheet.symbols
  ..zoomOffset = 0;

double _sinh(double x) => (math.exp(x) - math.exp(-x)) / 2;

bool _paint(
  LabelEngine labels,
  List<LabelCandidate> places, {
  double bearing = 0,
  double pitch = 0,
  double? middle,
  double zoom = _zoom,
  int key = 1,
  bool zooming = false,
  int budget = 1000000,
}) {
  final x = _size.width / 2 / _world;
  final y = (middle ?? _size.height / 2) / _world;
  final lat = math.atan(_sinh(math.pi * (1 - 2 * y))) * 180 / math.pi;
  final recorder = ui.PictureRecorder();
  final pending = labels.paint(
    ui.Canvas(recorder),
    MapFrame(
      zoom: zoom,
      origin: ui.Offset.zero,
      size: _size,
      rotation: bearing * math.pi / 180,
      devicePixelRatio: 1,
      view: VmapCamera(
        center: LatLng(lat, x * 360 - 180),
        zoom: zoom - 1,
        bearing: bearing,
        pitch: pitch,
      ).view(_size.width, _size.height),
    ),
    sources: [places],
    sourcesKey: key,
    background: 0xFFFFFFFF,
    dt: 1 / 60,
    rasterBudgetMicros: budget,
    zooming: zooming,
  );
  recorder.endRecording().dispose();
  return pending;
}

/// A clock that is 50 microseconds further each time it is read.
class _Ticking implements Stopwatch {
  int _now = 0;

  @override
  int get elapsedMicroseconds => _now += 50;

  @override
  int get elapsedMilliseconds => elapsedMicroseconds ~/ 1000;

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('placing and drawing text share one time in a frame at rest', () {
    final engine = _engine()..clock = _Ticking();
    final places = [
      for (var i = 0; i < 400; i++)
        _place('p$i', 5 + 390 * (i % 20) / 20, 5 + 390 * (i ~/ 20) / 20),
    ];
    var most = 0, drawn = 0, frames = 0;
    while (_paint(engine, places, budget: 1000) && frames++ < 2000) {
      most = math.max(most, engine.lastPlaceMicros + engine.lastRasterMicros);
      drawn += engine.lastRasterMicros > 500 ? 1 : 0;
    }
    expect(frames, lessThan(2000));
    expect(drawn, greaterThan(0));
    expect(most, lessThan(3500));
  });

  test('a map with more labels than it weighs comes to rest', () async {
    final engine = _engine();
    final places = [
      for (var i = 0; i < 4000; i++)
        _place('p$i', 5 + 390 * (i % 80) / 80, 5 + 390 * (i ~/ 80) / 50),
    ];
    var pending = true;
    for (var frame = 0; pending && frame < 400; frame++) {
      pending = _paint(engine, places);
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(pending, isFalse);
    expect(engine.placedKeys, isNotEmpty);
  });

  test('a road shows its number on the screen, not only beside it', () {
    LabelCandidate sign(String key, double x) => TileLabel(
      key,
      BuiltLabel(
        0,
        5,
        'A 5',
        x / _world / _span * tileExtent,
        200 / _world / _span * tileExtent,
        null,
        spaced: true,
      ),
      0,
      0,
      _span,
    );
    List<bool> placed(List<LabelCandidate> places) {
      final engine = _engine();
      for (var i = 0; i < 3; i++) {
        _paint(engine, places);
      }
      return [for (final c in places) c.state?.placed ?? false];
    }

    expect(placed([sign('beside', -40), sign('shown', 60)]), [false, true]);
    expect(placed([sign('one', 60), sign('near', 180)]), [true, false]);
    expect(placed([sign('one', 60), sign('next', 240)]), [true, true]);
  });

  test('names flush with their points in a crowd come to rest', () async {
    for (var seed = 0; seed < 3; seed++) {
      final random = math.Random(seed);
      final engine = _engine();
      final places = [
        for (var i = 0; i < 150; i++)
          _place(
            'n$i',
            400 * random.nextDouble(),
            400 * random.nextDouble(),
            text: '${'il' * random.nextInt(8)} ${'MW' * random.nextInt(4)} $i',
            layer: 3,
          ),
      ];
      var pending = true;
      for (var frame = 0; pending && frame < 200; frame++) {
        pending = _paint(engine, places);
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      expect(pending, isFalse, reason: 'crowd $seed');
    }
  });

  test('on a moving map a label that just came stays a second', () async {
    final engine = _engine();
    final low = _place('low', 200, 200, rank: 100000);
    final high = _place('high', 200, 205, rank: 1);
    final clock = Stopwatch();
    var bearing = 0.0;
    Duration? gone;
    while (gone == null && clock.elapsedMilliseconds < 5000) {
      final came = clock.isRunning;
      _paint(
        engine,
        came ? [low, high] : [low],
        bearing: bearing += 0.01,
        key: came ? 2 : 1,
      );
      if (engine.placedKeys.contains('low')) {
        clock.start();
      } else if (came) {
        gone = clock.elapsed;
      }
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(gone, isNotNull, reason: 'it makes way in the end');
    expect(gone!.inMilliseconds, greaterThan(900));
    expect(engine.placedKeys, {'high'});
  });

  test('a map at rest gives the place to the label it belongs to', () async {
    final engine = _engine();
    final low = _place('low', 200, 200, rank: 100000);
    final high = _place('high', 200, 205, rank: 1);
    for (var frame = 0; frame < 40; frame++) {
      _paint(engine, [low], bearing: frame * 0.01);
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(engine.placedKeys, {'low'});
    var pending = true;
    for (var frame = 0; pending && frame < 60; frame++) {
      pending = _paint(engine, [low, high], bearing: 1, key: 2);
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(pending, isFalse);
    expect(engine.placedKeys, {'high'});
  });

  for (final fonts in [false, true]) {
    test(
      'names take a new colour and halo, ${fonts ? 'ours' : "Flutter's"}',
      () {
        List<SymbolLayer> inked(String color, String halo) =>
            StyleSheet.compile({
              'version': 8,
              'sources': {
                'places': {
                  'type': 'vector',
                  'url': 'https://example.org/planet',
                },
              },
              'layers': [
                {
                  'id': 'names',
                  'type': 'symbol',
                  'source': 'places',
                  'source-layer': 'place',
                  'layout': {
                    'text-field': ['get', 'name'],
                    'text-size': 14,
                  },
                  'paint': {
                    'text-color': color,
                    'text-halo-color': halo,
                    'text-halo-width': 1,
                  },
                },
              ],
            }).symbols;
        final engine = _engine()
          ..symbols = inked('#000000', '#ffffff')
          ..first = true;
        if (fonts) {
          engine.glyphs.useFonts(
            GlyphFonts([
              File('assets/fonts/Vazirmatn-Variable.ttf').readAsBytesSync(),
            ]),
          );
        }
        final names = [_place('a', 100, 200), _place('b', 300, 200)];
        void settle() {
          for (var i = 0; _paint(engine, names) && i < 60; i++) {}
        }

        settle();
        const day = (0xFF000000, 0xFFFFFFFF), night = (0xFFFFFFFF, 0xFF112233);
        expect(engine.shownInks, {'a': day, 'b': day});
        engine
          ..symbols = inked('#ffffff', '#112233')
          ..restyle();
        settle();
        expect(engine.shownInks, {'a': night, 'b': night});
      },
    );
  }

  test('a name beside the camera is left out as the globe turns flat', () {
    const size = ui.Size(1000, 640);
    final flat = const VmapCamera(
      center: LatLng(30, 20),
      zoom: 5.8,
      pitch: 40,
    ).view(size.width, size.height);
    final view = flat.withGlobe(0.47);
    final world = view.worldSize;
    TileLabel at(String name, double latitude, double longitude) => TileLabel(
      name,
      BuiltLabel(
        0,
        5,
        name,
        worldX(longitude) * tileExtent,
        worldY(latitude) * tileExtent,
        null,
      ),
      0,
      0,
      1,
    );
    final engine = _engine()..first = true;
    final names = [
      at('middle', 30, 20),
      for (var lat = -20; lat < 20; lat++)
        for (var lng = 0; lng < 60; lng += 2) at('$lat $lng', lat * 1, lng * 1),
    ];
    for (var i = 0; i < 4; i++) {
      final recorder = ui.PictureRecorder();
      engine.paint(
        ui.Canvas(recorder),
        MapFrame(
          zoom: 6.8,
          origin: ui.Offset(
            view.centerX * world - size.width / 2,
            view.centerY * world - size.height / 2,
          ),
          size: size,
          rotation: 0,
          devicePixelRatio: 1,
          view: view,
        ),
        sources: [names],
        sourcesKey: 1,
        background: 0xFFFFFFFF,
        dt: 1 / 60,
        rasterBudgetMicros: 1000000,
        zooming: false,
      );
      recorder.endRecording().dispose();
    }
    expect(engine.placedKeys, contains('middle'));
    expect(engine.debugLargestText, lessThan(14 * 9));
  });

  test('the first picture shows its labels in full at once', () {
    final engine = _engine()..first = true;
    final low = _place('low', 200, 200);
    _paint(engine, [low]);
    _paint(engine, [low]);
    _paint(engine, [low]);
    expect(engine.shownKeys, {'low'});
    expect(low.state!.opacity, 1);
  });

  group('the first picture ends the same whichever tile came first:', () {
    Future<LabelEngine> settle(List<List<LabelCandidate>> arrivals) async {
      final engine = _engine()..first = true;
      for (final (at, places) in arrivals.indexed) {
        var pending = true;
        for (var frame = 0; pending && frame < 60; frame++) {
          pending = _paint(engine, places, key: at + 1);
          await Future<void>.delayed(const Duration(milliseconds: 2));
        }
        expect(pending, isFalse);
      }
      return engine;
    }

    test('which of two labels shows', () async {
      for (final low in [true, false]) {
        final worse = _place('worse', 200, 200, rank: 20);
        final better = _place('better', 200, 205, rank: 1);
        final engine = await settle([
          [if (low) worse else better],
          [worse, better],
        ]);
        expect(engine.placedKeys, {'better'}, reason: 'worse first: $low');
      }
    });

    test('after the camera moved while tiles came', () async {
      final engine = _engine()..first = true;
      final worse = _place('worse', 200, 200, rank: 20);
      final better = _place('better', 200, 205, rank: 1);
      for (var frame = 0; frame < 20; frame++) {
        _paint(engine, [worse], bearing: frame * 0.01);
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      await Future<void>.delayed(const Duration(milliseconds: 1200));
      for (var frame = 0; frame < 6; frame++) {
        _paint(engine, [worse, better], bearing: 1 + frame * 0.01, key: 2);
        await Future<void>.delayed(const Duration(milliseconds: 400));
      }
      var pending = true;
      for (var frame = 0; pending && frame < 60; frame++) {
        pending = _paint(engine, [worse, better], bearing: 1.05, key: 2);
        await Future<void>.delayed(const Duration(milliseconds: 2));
      }
      expect(engine.placedKeys, {'better'});
    });

    test('which side of its place a name takes', () async {
      for (final late in [true, false]) {
        final name = _place('name', 200, 200, rank: 30, layer: 1);
        final near = _place('near', 230, 212, rank: 20);
        final best = _place('best', 230, 226, rank: 1);
        final engine = await settle([
          [name, near, if (!late) best],
          [name, near, best],
        ]);
        expect(engine.placedKeys, {'name', 'best'});
        expect(name.state!.side, 0, reason: 'best late: $late');
      }
    });
  });

  test('a label the camera flies past is gone at once', () {
    final engine = _engine()..first = true;
    final passed = _place('passed', 200, 900);
    for (var i = 0; i < 3; i++) {
      _paint(engine, [passed], pitch: 60, middle: 900);
    }
    expect(passed.state!.opacity, 1);
    engine.first = false;
    _paint(engine, [passed], pitch: 60, middle: 150);
    expect(passed.state!.opacity, 0);
  });

  test('a label that fades out on the move keeps its picture', () async {
    final engine = _engine();
    final places = [
      for (var i = 0; i < 1600; i++)
        _place('$i', 5 + 390 * (i % 40) / 40, 5 + 390 * (i ~/ 40) / 40),
    ];
    var pending = true;
    for (var frame = 0; pending && frame < 400; frame++) {
      pending = _paint(engine, places);
      await Future<void>.delayed(const Duration(milliseconds: 1));
    }
    final kept = engine.spriteCount;
    expect(kept, greaterThan(1400));
    expect(engine.shownKeys, isNotEmpty);
    for (var frame = 1; frame < 60; frame++) {
      _paint(engine, [_low], bearing: frame * 0.01, key: 2);
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(engine.spriteCount, lessThan(kept));
  });

  test('a label that fades out keeps a picture another draws again', () async {
    final engine = _engine();
    final stays = _place('stays', 100, 100, text: 'Same', layer: 2);
    final goes = _place('goes', 100, 250, text: 'Same', layer: 2);
    var bearing = 0.0;
    Future<void> frames(
      int count,
      List<LabelCandidate> places,
      double zoom,
      int key,
    ) async {
      for (var i = 0; i < count; i++) {
        _paint(engine, places, bearing: bearing += 0.01, zoom: zoom, key: key);
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    }

    await frames(100, [stays, goes], _zoom, 1);
    expect(engine.shownKeys, hasLength(2));
    final before = engine.work.resized;
    await frames(100, [stays], _zoom + 0.5, 2);
    expect(engine.work.resized, greaterThan(before));
    expect(engine.shownKeys, hasLength(1));
  });

  test('an icon fades out with its name', () async {
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawColor(const ui.Color(0xFF00FF00), ui.BlendMode.src);
    final image = await recorder.endRecording().toImage(12, 12);
    final engine = _engine()
      ..sheet = SpriteSheet(image, {
        'dot': SpriteImage(const ui.Rect.fromLTWH(0, 0, 12, 12), 12, 12, 1),
      });
    final marked = _place(
      'marked',
      200,
      200,
      rank: 100000,
      layer: 4,
      icon: 'dot',
    );
    final better = _place('better', 200, 206, rank: 1, layer: 4);
    var bearing = 0.0;
    for (var i = 0; i < 100; i++) {
      _paint(engine, [marked], bearing: bearing += 0.01);
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(marked.state!.opacity, 1);
    expect(marked.state!.showIcon, isTrue);
    var fading = 0;
    for (var i = 0; i < 200 && marked.state!.opacity > 0; i++) {
      _paint(engine, [marked, better], bearing: bearing += 0.01, key: 2);
      await Future<void>.delayed(const Duration(milliseconds: 10));
      final st = marked.state!;
      if (st.opacity > 0 && st.opacity < 1) {
        fading++;
        expect(st.showIcon && st.showText, isTrue);
      }
    }
    expect(fading, greaterThan(3));
  });

  test('names that only the way out kept apart both show at rest', () async {
    final engine = _engine();
    Future<void> rests(
      List<LabelCandidate> places,
      double zoom,
      int key,
    ) async {
      var pending = true;
      for (var frame = 0; pending && frame < 200; frame++) {
        pending = _paint(engine, places, key: key, zoom: zoom);
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      expect(pending, isFalse);
    }

    final names = [_place('a', 200, 200), _place('b', 200, 228)];
    await rests(names, _zoom + 0.1, 1);
    expect(engine.shownKeys, hasLength(2));
    await Future<void>.delayed(const Duration(milliseconds: 1100));
    await rests(names, _zoom, 1);
    expect(engine.shownKeys, hasLength(2));
  });

  test('labels come while the map zooms out fast', () async {
    final engine = _engine();
    var pending = true;
    for (var frame = 0; pending && frame < 100; frame++) {
      pending = _paint(engine, [_low]);
      await Future<void>.delayed(const Duration(milliseconds: 1));
    }
    final places = [
      for (var i = 0; i < 6; i++)
        _place('$i', 5 + 390 * (i % 3) / 3, 5 + 390 * (i ~/ 3) / 2),
    ];
    final before = {...engine.shownKeys};
    for (var frame = 1; frame < 24; frame++) {
      _paint(engine, places, key: 2, zoom: _zoom - frame * 0.2, zooming: true);
      await Future<void>.delayed(const Duration(milliseconds: 60));
    }
    expect(engine.shownKeys.difference(before), isNotEmpty);
  });

  test('a copy from another tile waits as the name that went does', () async {
    final engine = _engine();
    final high = _place('high', 200, 205, rank: 1);
    final copy = _place('other tile', 201, 200, text: 'low', rank: 100000);
    final clock = Stopwatch()..start();
    var bearing = 0.0;
    Duration? went, back;
    while (back == null && clock.elapsedMilliseconds < 8000) {
      final sources = went != null
          ? [copy]
          : clock.elapsedMilliseconds > 1500
          ? [high]
          : [_low];
      _paint(engine, sources, bearing: bearing += 0.01, key: sources.length);
      if (went == null && engine.shownKeys.contains('high')) {
        went = clock.elapsed;
      } else if (went != null && engine.placedKeys.contains('other tile')) {
        back = clock.elapsed - went;
      }
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(back, isNotNull);
    expect(back!.inMilliseconds, greaterThan(700));
  });
}

final _low = _place('low', 200, 200, rank: 100000);
