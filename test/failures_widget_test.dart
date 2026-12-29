@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/vmap.dart';

const _plain = <String, Object?>{
  'version': 8,
  'sources': <String, Object?>{},
  'layers': [
    {
      'id': 'land',
      'type': 'background',
      'paint': {'background-color': '#eeeeee'},
    },
  ],
};

const _places = <String, Object?>{
  'type': 'Feature',
  'properties': <String, Object?>{},
  'geometry': {
    'type': 'Point',
    'coordinates': [0, 0],
  },
};

const _canvas = VmapRenderOptions(renderer: VmapRenderer.canvas);

/// Lets sockets and isolates run, and the map draw, for [ms].
const _dot =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR4nGP4'
    'z8DwHwAFAAH/iZk9HQAAAABJRU5ErkJggg==';

Future<void> _run(WidgetTester tester, int ms) async {
  for (var i = 0; i < ms ~/ 50; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _until(WidgetTester tester, bool Function() done) async {
  for (var i = 0; i < 100 && !done(); i++) {
    await _run(tester, 50);
  }
  expect(done(), isTrue, reason: 'timed out');
}

double _coverOpacity(WidgetTester tester) => tester
    .widget<AnimatedOpacity>(
      find.ancestor(
        of: find.text('loading'),
        matching: find.byType(AnimatedOpacity),
      ),
    )
    .opacity;

Widget _ltr(Widget child) =>
    Directionality(textDirection: TextDirection.ltr, child: child);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final noNetwork = HttpOverrides.current;
  tearDown(() => HttpOverrides.global = noNetwork);

  late HttpServer server;
  late bool down;
  late List<String> asked;

  Future<void> start(WidgetTester tester) async {
    HttpOverrides.global = null;
    down = true;
    asked = [];
    server = (await tester.runAsync(
      () => HttpServer.bind(InternetAddress.loopbackIPv4, 0),
    ))!;
    addTearDown(() => server.close(force: true));
    server.listen((request) {
      asked.add(request.uri.path);
      final response = request.response;
      if (down) {
        response.statusCode = 503;
      } else if (request.uri.path == '/tiles.json') {
        response.write(
          jsonEncode({
            'tiles': ['http://127.0.0.1:${server.port}/{z}/{x}/{y}'],
            'maxzoom': 2,
          }),
        );
      } else if (request.uri.path == '/places.json') {
        response.write(jsonEncode(_places));
      } else if (request.uri.path == '/broken.json') {
        response.write('not json');
      } else if (request.uri.path.startsWith('/style')) {
        response.write(jsonEncode(_plain));
      } else if (request.uri.path == '/signs.json') {
        response.write(
          jsonEncode({
            'dot': {'x': 0, 'y': 0, 'width': 1, 'height': 1, 'pixelRatio': 1},
          }),
        );
      } else if (request.uri.path == '/signs.png') {
        response.add(base64Decode(_dot));
      } else {
        response.statusCode = 204;
      }
      response.close();
    });
  }

  String at(String path) => 'http://127.0.0.1:${server.port}$path';

  testWidgets('a source that cannot start is told, and the cover goes', (
    tester,
  ) async {
    await start(tester);
    final errors = <VmapError>[];
    final controller = VmapController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _ltr(
        Vmap(
          controller: controller,
          rendering: _canvas,
          style: VmapStyle.builtIn(tileJsonUrl: at('/tiles.json')),
          onError: errors.add,
          loadingBuilder: (_) => const Text('loading'),
        ),
      ),
    );
    expect(_coverOpacity(tester), 1);
    await _until(tester, () => errors.isNotEmpty);
    await tester.pump();
    expect(errors.first.kind, VmapErrorKind.tiles);
    expect(errors.first.url, at('/tiles.json'));
    expect(controller.engine!.error, isNotNull);
    expect(_coverOpacity(tester), 0);

    down = false;
    await _until(tester, () => controller.engine!.error == null);
    await _until(tester, () => controller.engine!.stats.tilesDrawn > 0);
  });

  VmapStyle dots(String address) => VmapStyle.json({
    ..._plain,
    'sources': {
      'places': {'type': 'geojson', 'data': address},
    },
    'layers': [
      {'id': 'dots', 'type': 'circle', 'source': 'places'},
    ],
  });

  testWidgets('GeoJSON that cannot be fetched is told, and asked for again', (
    tester,
  ) async {
    await start(tester);
    final errors = <VmapError>[];
    final controller = VmapController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _ltr(
        Vmap(
          controller: controller,
          rendering: _canvas,
          style: dots(at('/places.json')),
          onError: errors.add,
          loadingBuilder: (_) => const Text('loading'),
        ),
      ),
    );
    await _until(tester, () => errors.isNotEmpty);
    await tester.pump();
    expect(errors.first.kind, VmapErrorKind.tiles);
    expect(errors.first.url, at('/places.json'));
    expect('${errors.first}', contains('503'));
    expect(controller.engine!.error, isNotNull);
    expect(_coverOpacity(tester), 0);

    down = false;
    await _until(tester, () => controller.engine!.error == null);
    await _until(tester, () => controller.engine!.stats.tilesDrawn > 0);
  });

  testWidgets('without a network, tiles are told of once', (tester) async {
    await start(tester);
    final port = server.port;
    await tester.runAsync(() => server.close(force: true));
    final errors = <VmapError>[];
    final controller = VmapController(
      const VmapCamera(center: LatLng(36, 44), zoom: 5),
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _ltr(
        Vmap(
          controller: controller,
          rendering: _canvas,
          style: VmapStyle.json({
            ..._plain,
            'sources': {
              'land': {
                'type': 'vector',
                'tiles': ['http://127.0.0.1:$port/{z}/{x}/{y}'],
              },
            },
            'layers': [
              {
                'id': 'land',
                'type': 'fill',
                'source': 'land',
                'source-layer': 'land',
              },
            ],
          }),
          onError: errors.add,
        ),
      ),
    );
    await _until(tester, () => errors.isNotEmpty);
    await _run(tester, 4000);
    expect(errors.single.source, 'land');
  });

  testWidgets('so is an answer that is not GeoJSON', (tester) async {
    await start(tester);
    down = false;
    final errors = <VmapError>[];
    await tester.pumpWidget(
      _ltr(
        Vmap(
          rendering: _canvas,
          style: dots(at('/broken.json')),
          onError: errors.add,
        ),
      ),
    );
    await _until(tester, () => errors.isNotEmpty);
    expect(errors.first.kind, VmapErrorKind.tiles);
    expect(errors.first.url, at('/broken.json'));
  });

  testWidgets('a style that fails is asked for until it loads', (tester) async {
    await start(tester);
    final errors = <VmapError>[];
    final controller = VmapController();
    addTearDown(controller.dispose);
    var loaded = 0;
    await tester.pumpWidget(
      _ltr(
        Vmap(
          controller: controller,
          rendering: _canvas,
          style: VmapStyle.url(at('/style')),
          onError: errors.add,
          onStyleLoaded: () => loaded++,
          loadingBuilder: (_) => const Text('loading'),
        ),
      ),
    );
    await _until(tester, () => errors.isNotEmpty);
    await tester.pump();
    expect(errors.single.kind, VmapErrorKind.style);
    expect(_coverOpacity(tester), 0);
    expect(asked, hasLength(1));

    down = false;
    await _until(tester, () => loaded > 0);
    expect(asked, hasLength(2));
    expect(controller.engine!.error, isNull);
    expect(controller.engine!.backgroundColor, const Color(0xFFEEEEEE));

    await _run(tester, 4000);
    expect(asked, hasLength(2));
    expect(loaded, 1);
  });

  testWidgets('a sprite sheet that fails is told of and asked for again', (
    tester,
  ) async {
    await start(tester);
    final errors = <VmapError>[];
    var idle = 0;
    await tester.pumpWidget(
      _ltr(
        Vmap(
          rendering: _canvas,
          onError: errors.add,
          onIdle: () => idle++,
          style: VmapStyle.json({
            ..._plain,
            'sprite': 'http://127.0.0.1:${server.port}/signs',
          }),
        ),
      ),
    );
    await _until(tester, () => errors.isNotEmpty);
    expect(errors.single.kind, VmapErrorKind.sprite);
    expect(errors.single.willRetry, isTrue);
    await _until(tester, () => idle > 0);
    down = false;
    asked.clear();
    await _until(tester, () => asked.contains('/signs.png'));
    await _run(tester, 4000);
    expect(errors, hasLength(1));
    expect(asked.where((path) => path == '/signs.png'), hasLength(1));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a style of the app that is none is told of', (tester) async {
    final errors = <VmapError>[];
    await tester.pumpWidget(
      Vmap(
        rendering: _canvas,
        onError: errors.add,
        style: const VmapStyle.json({'sources': 'x', 'layers': 5}),
      ),
    );
    await _run(tester, 200);
    expect(tester.takeException(), isNull);
    expect(errors.single.kind, VmapErrorKind.style);
    expect(errors.single.willRetry, isFalse);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a style no longer wanted is not asked for again', (
    tester,
  ) async {
    await start(tester);
    final errors = <VmapError>[];
    Widget map(VmapStyle style) =>
        _ltr(Vmap(rendering: _canvas, style: style, onError: errors.add));
    await tester.pumpWidget(map(VmapStyle.url(at('/style'))));
    await _until(tester, () => errors.isNotEmpty);
    await tester.pumpWidget(map(const VmapStyle.json(_plain)));
    await _run(tester, 4000);
    expect(asked, ['/style']);
  });

  testWidgets('equal styles built again load once', (tester) async {
    await start(tester);
    down = false;
    var loaded = 0;
    for (var i = 0; i < 10; i++) {
      await tester.pumpWidget(
        _ltr(
          Vmap(
            rendering: _canvas,
            onStyleLoaded: () => loaded++,
            style: VmapStyle.builtIn(
              tileJsonUrl: at('/tiles.json'),
              palette: VmapPalette.light.copyWith(
                water: const Color(0xFF123456),
              ),
            ),
          ),
        ),
      );
      await _run(tester, 100);
    }
    expect(asked.where((path) => path == '/tiles.json'), hasLength(1));
    expect(loaded, 1);
  });

  testWidgets('each style that loads is told once', (tester) async {
    var loaded = 0;
    Widget map(String name, {VmapOverlay? overlay, VmapEngine? engine}) => _ltr(
      Vmap(
        rendering: _canvas,
        engine: engine,
        onStyleLoaded: () => loaded++,
        overlay: overlay,
        style: VmapStyle.json({..._plain, 'name': name}),
      ),
    );
    await tester.pumpWidget(map('one'));
    await _run(tester, 200);
    expect(loaded, 1);
    await tester.pumpWidget(map('two'));
    await _run(tester, 200);
    expect(loaded, 2);
    await tester.pumpWidget(
      map(
        'two',
        overlay: const VmapOverlay(
          layers: [
            {'id': 'top', 'type': 'background'},
          ],
        ),
      ),
    );
    await _run(tester, 200);
    expect(loaded, 2);
  });

  testWidgets('a map alone in an app draws', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      const Vmap(
        rendering: _canvas,
        style: VmapStyle.json({
          'version': 8,
          'sources': {
            'mine': {
              'type': 'geojson',
              'attribution': 'Someone',
              'data': {
                'type': 'Point',
                'coordinates': [0, 0],
              },
            },
          },
          'layers': [
            {'id': 'spot', 'type': 'circle', 'source': 'mine'},
          ],
        }),
      ),
    );
    expect(tester.takeException(), isNull);
    await _run(tester, 500);
    expect(tester.takeException(), isNull);
    expect(find.text('Someone'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Map')), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('the credit is light on a dark map and dark on a light one', (
    tester,
  ) async {
    Future<double> brightness(String background) async {
      await tester.pumpWidget(
        Vmap(
          key: ValueKey(background),
          rendering: _canvas,
          style: VmapStyle.json({
            'version': 8,
            'sources': {
              'mine': {
                'type': 'geojson',
                'attribution': 'Someone',
                'data': {
                  'type': 'Point',
                  'coordinates': [0, 0],
                },
              },
            },
            'layers': [
              {
                'id': 'ground',
                'type': 'background',
                'paint': {'background-color': background},
              },
            ],
          }),
        ),
      );
      await _run(tester, 500);
      final text = tester.widget<Text>(find.text('Someone'));
      return text.style!.color!.computeLuminance();
    }

    expect(await brightness('#0b1020'), greaterThan(0.5));
    expect(await brightness('#f0eeea'), lessThan(0.1));
  });

  testWidgets('a map keeps the direction of the app around it', (tester) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.rtl,
        child: Vmap(
          rendering: _canvas,
          style: const VmapStyle.json(_plain),
          loadingBuilder: (context) => Text('${Directionality.of(context)}'),
        ),
      ),
    );
    expect(find.text('TextDirection.rtl'), findsOneWidget);
  });

  testWidgets('a map taken down leaves no timer behind', (tester) async {
    await tester.pumpWidget(_ltr(const Vmap(rendering: _canvas)));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  });

  testWidgets('a map taken down while its server is silent says nothing more', (
    tester,
  ) async {
    HttpOverrides.global = null;
    var connections = 0;
    final silent = (await tester.runAsync(
      () => ServerSocket.bind(InternetAddress.loopbackIPv4, 0),
    ))!;
    addTearDown(silent.close);
    silent.listen((socket) {
      connections++;
      socket.listen((_) {}, onError: (_) {});
    });
    final address = 'https://127.0.0.1:${silent.port}/a';
    final errors = <VmapError>[];
    for (final style in [
      VmapStyle.url(address),
      VmapStyle.builtIn(tileJsonUrl: address),
      VmapStyle.builtIn(tileJsonUrl: 'pmtiles://$address'),
    ]) {
      final before = connections;
      await tester.pumpWidget(
        _ltr(Vmap(rendering: _canvas, style: style, onError: errors.add)),
      );
      await _until(tester, () => connections > before);
      await tester.pumpWidget(const SizedBox());
      await _run(tester, 100);
    }
    // Dart's own HttpClient holds a timer while it connects.
    await tester.pump(const Duration(seconds: 10));
    expect(errors, isEmpty);
  });

  testWidgets('a map taken down while a tile rests leaves no timer', (
    tester,
  ) async {
    await start(tester);
    final errors = <VmapError>[];
    await tester.pumpWidget(
      _ltr(
        Vmap(
          rendering: _canvas,
          onError: errors.add,
          style: VmapStyle.json({
            'version': 8,
            'sources': {
              'roads': {
                'type': 'vector',
                'tiles': [at('/{z}/{x}/{y}')],
              },
            },
            'layers': const [
              {
                'id': 'road',
                'type': 'line',
                'source': 'roads',
                'source-layer': 'road',
              },
            ],
          }),
        ),
      ),
    );
    await _until(tester, () => errors.isNotEmpty);
    await _run(tester, 200);
    final told = errors.length;
    await tester.pumpWidget(const SizedBox());
    await _run(tester, 200);
    expect(errors, hasLength(told));
  });

  test('render options compare by what they say', () {
    VmapRenderOptions options(int tiles) =>
        VmapRenderOptions(maxCachedTiles: tiles);
    expect(options(56), const VmapRenderOptions());
    expect(options(56).hashCode, const VmapRenderOptions().hashCode);
    expect(options(57), isNot(const VmapRenderOptions()));
  });

  test('equal styles and overlays hash alike', () {
    VmapStyle style() => VmapStyle.builtIn(
      palette: VmapPalette.light.copyWith(water: const Color(0xFF0000FF)),
    );
    expect(style(), style());
    expect(style().hashCode, style().hashCode);
    expect(style(), isNot(VmapStyle.light));
    VmapOverlay overlay() => VmapOverlay(terrain: {'source': 'dem'});
    expect(overlay(), overlay());
    expect(overlay().hashCode, overlay().hashCode);
  });
}
