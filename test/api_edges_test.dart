import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/options.dart' show configOf;
import 'package:vmap/src/style/style_problems.dart';
import 'package:vmap/vmap.dart';

VmapStyle _plain(String color) => VmapStyle.json({
  'version': 8,
  'transition': {'duration': 0},
  'sources': <String, Object?>{},
  'layers': [
    {
      'id': 'land',
      'type': 'background',
      'paint': {'background-color': color},
    },
  ],
});

final _land = _plain('#eeeeee');
const _nowhere = VmapStyle.url('http://127.0.0.1:1/style.json');
const _canvas = VmapConfig(
  rendering: VmapRenderOptions(renderer: VmapRenderer.canvas),
);
const _erbil = LatLng(36.19, 44.01);
const _camera = VmapCamera(center: _erbil, zoom: 12);

const _square = VmapStyle.json({
  'version': 8,
  'sources': {
    'mine': {
      'type': 'geojson',
      'data': {
        'type': 'Feature',
        'properties': {'name': 'square'},
        'geometry': {
          'type': 'Polygon',
          'coordinates': [
            [
              [43.9, 36.1],
              [44.1, 36.1],
              [44.1, 36.3],
              [43.9, 36.3],
              [43.9, 36.1],
            ],
          ],
        },
      },
    },
  },
  'layers': <Object?>[],
});

VmapController _controller([VmapCamera camera = _camera]) {
  final controller = VmapController(camera);
  addTearDown(controller.dispose);
  return controller;
}

Widget _row(List<Widget> maps) => Directionality(
  textDirection: TextDirection.ltr,
  child: Row(children: [for (final m in maps) Expanded(child: m)]),
);

Future<void> _until(WidgetTester tester, bool Function() done) async {
  for (var i = 0; i < 100 && !done(); i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump(const Duration(milliseconds: 50));
  }
  expect(done(), isTrue, reason: 'timed out');
}

Future<void> _expectMoves(WidgetTester tester, VmapController c) async {
  final from = c.camera.zoom;
  final done = c.easeTo(c.camera.copyWith(zoom: from + 2));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
  expect(c.camera.zoom, inExclusiveRange(from, from + 2));
  await tester.pumpAndSettle();
  expect(await done, isTrue);
  expect(c.engine, isNotNull);
}

void main() {
  group('a controller', () {
    testWidgets('goes on after two maps swap theirs', (tester) async {
      final a = _controller(), b = _controller();
      Widget maps(VmapController first, VmapController second) => _row([
        for (final c in [first, second])
          Vmap(controller: c, config: _canvas, style: _land),
      ]);
      await tester.pumpWidget(maps(a, b));
      final engine = a.engine;
      await tester.pumpWidget(maps(b, a));
      expect(b.engine, same(engine));
      await _expectMoves(tester, a);
      await _expectMoves(tester, b);
    });

    testWidgets('goes on when its map is made anew under another key', (
      tester,
    ) async {
      final c = _controller();
      Widget map(int key) => _row([
        Vmap(key: ValueKey(key), controller: c, config: _canvas, style: _land),
      ]);
      await tester.pumpWidget(map(1));
      final flight = c.easeTo(_camera.copyWith(zoom: 14));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpWidget(map(2));
      expect(await flight, isFalse);
      await _expectMoves(tester, c);
      await tester.pumpWidget(const SizedBox());
      expect(c.engine, isNull);
    });

    testWidgets('opens within the zoom and pitch limits', (tester) async {
      final c = _controller(
        const VmapCamera(center: _erbil, zoom: 3, pitch: 70),
      );
      final heard = <VmapCamera>[];
      await tester.pumpWidget(
        _row([
          Vmap(
            controller: c,
            config: _canvas,
            style: _land,
            limits: const VmapLimits(minZoom: 6, maxPitch: 40),
            onCameraMove: heard.add,
          ),
        ]),
      );
      expect((c.camera.zoom, c.camera.pitch), (6, 40));
    });
  });

  group('an engine of the app\'s own', () {
    testWidgets('tells the status what is in the way, and retry clears it', (
      tester,
    ) async {
      final engine = VmapEngine(style: _nowhere, config: _canvas);
      final c = _controller();
      var builds = 0;
      await tester.pumpWidget(
        _row([
          Vmap(
            controller: c,
            engine: engine,
            statusBuilder: (_, status) {
              builds++;
              return Text(status.error == null ? 'loading' : 'failed');
            },
          ),
        ]),
      );
      await _until(tester, () => find.text('failed').evaluate().isNotEmpty);
      final before = builds;
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(builds, before);
      var cleared = false;
      engine.addListener(() => cleared |= engine.error == null);
      c.retry();
      expect(cleared, isTrue);
      await tester.pumpWidget(const SizedBox());
      engine.dispose();
    });

    testWidgets('has the taps on its data heard', (tester) async {
      final heard = <String>[];
      final engine = VmapEngine(
        config: _canvas,
        style: _square,
        data: [
          VmapData.json(
            layers: const [
              {'id': 'mine', 'type': 'fill', 'source': 'mine'},
            ],
            onTap: (feature, _) => heard.add('${feature.properties['name']}'),
          ),
        ],
      );
      await tester.pumpWidget(
        _row([
          Vmap(
            controller: _controller(),
            engine: engine,
            onTap: (_) => heard.add('map'),
          ),
        ]),
      );
      await _until(tester, () => engine.stats.tilesDrawn > 0);
      await tester.tapAt(const Offset(400, 300));
      await _until(tester, () => heard.isNotEmpty);
      expect(heard, ['square']);
      await tester.pumpWidget(const SizedBox());
      engine.dispose();
    });
  });

  testWidgets('a tap on the status is not one on the map', (tester) async {
    var retries = 0, taps = 0;
    await tester.pumpWidget(
      _row([
        Vmap(
          controller: _controller(),
          config: _canvas,
          style: _nowhere,
          onTap: (_) => taps++,
          statusBuilder: (_, _) => Center(
            child: GestureDetector(
              onTap: () => retries++,
              child: const SizedBox(
                width: 80,
                height: 40,
                child: ColoredBox(color: Color(0xFF00FF00)),
              ),
            ),
          ),
        ),
      ]),
    );
    await tester.tapAt(const Offset(400, 300));
    await tester.pump(const Duration(seconds: 1));
    expect((retries, taps), (1, 0));
    await tester.tapAt(const Offset(100, 100));
    await tester.pump(const Duration(seconds: 1));
    expect((retries, taps), (1, 1));
  });

  testWidgets('the style drawn, taken again before another loads, stays', (
    tester,
  ) async {
    final engine = VmapEngine(style: _land, config: _canvas);
    addTearDown(engine.dispose);
    await _until(tester, () => engine.styleLoaded);
    engine.style = _nowhere;
    await _until(tester, () => engine.error != null);
    engine.style = _land.copyWith(
      edits: const [
        VmapStyleEdit.paint('land', 'background-color', Color(0xFF102030)),
      ],
    );
    expect(engine.error, isNull);
    await tester.pump(const Duration(seconds: 1));
    expect(engine.backgroundColor, const Color(0xFF102030));
  });

  test('a new name wins over the old one, and the rest is kept', () {
    // ignore_for_file: deprecated_member_use_from_same_package
    final config = configOf(
      const VmapConfig(cache: VmapCache('/new'), userAgent: 'new'),
      network: const VmapNetworkOptions(
        cacheDirectory: '/old',
        userAgent: 'old',
        headers: {'key': 'old'},
        workers: 3,
      ),
      rendering: const VmapRenderOptions(antialias: false),
    );
    expect(config.cache, const VmapCache('/new'));
    expect(config.userAgent, 'new');
    expect(config.headers, {'key': 'old'});
    expect(config.workers, 3);
    expect(config.rendering.antialias, isFalse);
  });

  test('how a paint property changes over is not a mistake', () {
    List<VmapError> of(String name) => styleProblems(
      const {'layers': <Object?>[]},
      [
        VmapData.json(
          layers: [
            {
              'id': 'sky',
              'type': 'background',
              'paint': {
                name: {'duration': 0},
              },
            },
          ],
        ),
      ],
      const [],
    );
    expect(of('background-color-transition'), isEmpty);
    expect(of('fill-color-transition'), hasLength(1));
  });
}
