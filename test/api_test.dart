import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/style/style.dart' show StyleReading;
import 'package:vmap/src/style/style_problems.dart';
import 'package:vmap/vmap.dart';

const _document = <String, Object?>{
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
const _land = VmapStyle.json(_document);
const _canvas = VmapConfig(
  rendering: VmapRenderOptions(renderer: VmapRenderer.canvas),
);
const _erbil = LatLng(36.19, 44.01);
const _camera = VmapCamera(center: _erbil, zoom: 12);
const _city = VmapBounds(LatLng(36.1, 43.9), LatLng(36.3, 44.1));

const _square = <String, Object?>{
  'type': 'Feature',
  'id': 7,
  'properties': {'name': 'square'},
  'geometry': {
    'type': 'Polygon',
    'coordinates': [
      [
        [44.0, 36.18],
        [44.02, 36.18],
        [44.02, 36.2],
        [44.0, 36.2],
        [44.0, 36.18],
      ],
    ],
  },
};

Widget _app(Widget map, {MediaQueryData media = const MediaQueryData()}) =>
    MediaQuery(
      data: media,
      child: Directionality(textDirection: TextDirection.ltr, child: map),
    );

VmapController _controller([VmapCamera camera = _camera]) {
  final controller = VmapController(camera);
  addTearDown(controller.dispose);
  return controller;
}

/// Lets isolates run, and the map draw, until [done].
Future<void> _until(WidgetTester tester, bool Function() done) async {
  for (var i = 0; i < 100 && !done(); i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump(const Duration(milliseconds: 50));
  }
  expect(done(), isTrue, reason: 'timed out');
}

void main() {
  group('the config', () {
    testWidgets('an equal one keeps the engine, another makes a new one', (
      tester,
    ) async {
      final c = _controller();
      Widget map(String agent) => _app(
        Vmap(
          controller: c,
          style: _land,
          config: VmapConfig(
            userAgent: agent,
            headers: {'key': 'a'},
            rendering: _canvas.rendering,
          ),
        ),
      );
      await tester.pumpWidget(map('one'));
      await tester.pump();
      final first = c.engine;
      await tester.pumpWidget(map('one'));
      expect(c.engine, same(first));
      await tester.pumpWidget(map('two'));
      expect(c.engine, isNot(same(first)));
      expect(c.engine!.config.userAgent, 'two');
      await tester.pump();
      expect(c.engine!.styleLoaded, isTrue);
      expect(c.camera, _camera);
    });
  });

  group('the style', () {
    test('languages are read by both ways tiles write them, then locally', () {
      expect(_land.names, isNull);
      expect(const VmapStyle.builtIn(languages: []).names, ['name']);
      expect(const VmapStyle.url('u', languages: ['ku', 'latin']).names, [
        'name:ku',
        'name_ku',
        'name:latin',
        'name_latin',
        'name',
      ]);
    });

    test('hills raise the ground under a style of the app\'s own', () {
      const style = VmapStyle.json(
        _document,
        hills: VmapHills(exaggeration: 2),
      );
      final document = style.onHills(_document);
      expect(document['terrain'], {
        'source': 'vmap-heights',
        'exaggeration': 2,
      });
      expect((document['sources']! as Map).keys, ['vmap-heights']);
      expect(document['layers'], _document['layers']);
      expect(_land.onHills(_document), same(_document));
    });

    testWidgets('its edits change on the live map without loading it again', (
      tester,
    ) async {
      final c = _controller();
      var loads = 0;
      Widget map(Color color) => _app(
        Vmap(
          controller: c,
          config: _canvas,
          style: VmapStyle.json(
            _document,
            edits: [VmapStyleEdit.paint('land', 'background-color', color)],
          ),
          onStyleLoaded: () => loads++,
        ),
      );
      await tester.pumpWidget(map(const Color(0xFFFF0000)));
      await tester.pump();
      expect(c.engine!.backgroundColor, const Color(0xFFFF0000));
      await tester.pumpWidget(map(const Color(0x800000FF)));
      await _until(
        tester,
        () => c.engine!.backgroundColor == const Color(0x800000FF),
      );
      await tester.pump();
      expect(loads, 1);
    });

    test('a copy keeps what it is not given', () {
      final copy = VmapStyle.dark.copyWith(languages: ['en']);
      expect(copy.palette, VmapPalette.dark);
      expect(copy.languages, ['en']);
      expect(VmapStyle.dark.copyWith(), VmapStyle.dark);
    });
  });

  group('mistakes in what the app adds', () {
    List<String> found(List<VmapData> data, [List<VmapStyleEdit>? edits]) => [
      for (final p in styleProblems(_document, data, edits ?? const []))
        '${p.layer ?? p.source}: ${(p.cause as FormatException).message}',
    ];

    test('are each told, and what is right is not', () {
      expect(
        found(
          const [
            VmapData.json(
              sources: {'mine': <String, Object?>{}},
              layers: [
                {
                  'id': 'good',
                  'type': 'circle',
                  'source': 'mine',
                  'before': 'land',
                  'paint': {'circle-radius': 3, 'vmap:own': 1},
                  'layout': {'visibility': 'none'},
                },
                {'id': 'cirle', 'type': 'cirle', 'source': 'mine'},
                {'id': 'lost', 'type': 'line', 'source': 'other'},
                {
                  'id': 'paint',
                  'type': 'fill',
                  'source': 'mine',
                  'paint': {'fill-colour': 'red'},
                },
                {
                  'id': 'good',
                  'type': 'circle',
                  'source': 'mine',
                  'before': 'nowhere',
                },
              ],
            ),
          ],
          const [
            VmapStyleEdit.paint('land', 'background-color', 'red'),
            VmapStyleEdit.paint('good', 'circle-color', 'red'),
            VmapStyleEdit.visible('water', false),
            VmapStyleEdit.paint('land', 'fill-color', 'red'),
          ],
        ),
        [
          'cirle: There is no layer type "cirle"',
          'lost: Its source "other" is not there',
          'paint: A fill layer has no paint "fill-colour"',
          'good: Another layer has the same id',
          'good: It is to go before "nowhere", which is not there',
          'water: An edit names a layer that is not there',
          'land: A background layer has no paint "fill-color"',
        ],
      );
    });

    testWidgets('reach onError once, not at every build', (tester) async {
      final errors = <VmapError>[];
      for (var i = 0; i < 3; i++) {
        await tester.pumpWidget(
          _app(
            Vmap(
              config: _canvas,
              style: _land,
              data: [
                VmapData.json(
                  layers: [
                    {'id': 'x', 'type': 'wrong', 'minzoom': i},
                  ],
                ),
              ],
              onError: errors.add,
            ),
          ),
        );
        await tester.pump();
      }
      expect(errors.single.kind, VmapErrorKind.style);
      expect(errors.single.layer, 'x');
      expect(errors.single.willRetry, isFalse);
    });
  });

  group('the camera', () {
    testWidgets('opens on an area', (tester) async {
      final moves = <VmapCamera>[];
      late VmapCamera drawn;
      await tester.pumpWidget(
        _app(
          Vmap(
            config: _canvas,
            style: _land,
            initialBounds: _city,
            onCameraMoveStarted: (_) => fail('nobody moved the map'),
            onCameraMove: moves.add,
          ),
        ),
      );
      await tester.pump();
      drawn = moves.single;
      expect(drawn.center.latitude, closeTo(36.2, 0.01));
      expect(drawn.center.longitude, closeTo(44, 1e-6));
      expect(drawn.zoom, closeTo(10.57, 0.01));
    });

    testWidgets('opens where the map says for a controller without one', (
      tester,
    ) async {
      const start = VmapCamera(center: LatLng(36.2, 44), zoom: 12);
      const own = VmapCamera(center: LatLng(35, 45), zoom: 9);
      Widget map(VmapController c, {VmapBounds? bounds}) => _app(
        Vmap(
          key: ValueKey(bounds),
          controller: c,
          config: _canvas,
          style: _land,
          initialCamera: start,
          initialBounds: bounds,
          initialPadding: const EdgeInsets.all(100),
        ),
      );
      VmapController made([VmapCamera? camera]) {
        final c = VmapController(camera);
        addTearDown(c.dispose);
        return c;
      }

      final fresh = made(), placed = made(own), next = made();
      await tester.pumpWidget(map(fresh));
      expect(fresh.camera, start);
      fresh.camera = own;
      await tester.pumpWidget(map(next));
      expect(next.camera, own, reason: 'the map stays where it is');
      await tester.pumpWidget(map(fresh));
      expect(fresh.camera, own);
      await tester.pumpWidget(map(placed));
      expect(placed.camera, own);

      final wide = made(),
          fitted = made()..fitBounds(_city, padding: const EdgeInsets.all(100));
      await tester.pumpWidget(map(wide, bounds: _city));
      await tester.pumpWidget(map(fitted));
      expect(wide.camera, fitted.camera);
    });

    testWidgets('a state for a feature without an id is told once', (
      tester,
    ) async {
      final errors = <VmapError>[];
      for (final picked in [true, false]) {
        await tester.pumpWidget(
          _app(
            Vmap(
              config: _canvas,
              style: _land,
              onError: errors.add,
              featureStates: [
                VmapFeatureState(
                  source: 'mine',
                  id: null,
                  state: {'picked': picked},
                ),
              ],
            ),
          ),
        );
        await tester.pump();
      }
      expect(errors.single.source, 'mine');
    });

    testWidgets('a fit asked for before the map is there is kept', (
      tester,
    ) async {
      final c = _controller()
        ..fitBounds(_city, padding: const EdgeInsets.all(100));
      await tester.pumpWidget(
        _app(Vmap(controller: c, config: _canvas, style: _land)),
      );
      await tester.pump();
      final corner = c.toScreen(_city.northEast)!;
      expect(corner.dy, closeTo(100, 1));
      expect(c.toScreen(_city.southWest)!.dy, closeTo(500, 1));
    });

    testWidgets('keeps to its limits, also when they change', (tester) async {
      final c = _controller();
      Widget map(VmapLimits limits) => _app(
        Vmap(controller: c, config: _canvas, style: _land, limits: limits),
      );
      await tester.pumpWidget(map(const VmapLimits(maxZoom: 14)));
      c.camera = _camera.copyWith(zoom: 18, pitch: 80);
      expect(c.camera.zoom, 14);
      expect(c.camera.pitch, 60);
      await tester.pumpWidget(map(const VmapLimits(bounds: _city)));
      await tester.pump();
      for (final asked in [
        const VmapCamera(center: LatLng(0, 0), zoom: 2),
        const VmapCamera(center: LatLng(50, 44), zoom: 13),
        const VmapCamera(center: LatLng(36.2, 60), zoom: 13),
      ]) {
        c.camera = asked;
        final low = c.toLatLng(const Offset(0, 600))!;
        final high = c.toLatLng(const Offset(800, 0))!;
        expect(low.latitude, greaterThan(36.1 - 1e-4));
        expect(low.longitude, greaterThan(43.9 - 1e-4));
        expect(high.latitude, lessThan(36.3 + 1e-4));
        expect(high.longitude, lessThan(44.1 + 1e-4));
      }
    });

    testWidgets('an area over the 180th meridian holds it too', (tester) async {
      final c = _controller();
      await tester.pumpWidget(
        _app(
          Vmap(
            controller: c,
            config: _canvas,
            style: _land,
            limits: const VmapLimits(
              bounds: VmapBounds(LatLng(-20, 176), LatLng(-15, -178)),
            ),
          ),
        ),
      );
      c.camera = const VmapCamera(center: LatLng(-17, -179), zoom: 9);
      expect(c.camera.center.longitude, closeTo(-179, 1e-6));
      c.camera = const VmapCamera(center: LatLng(-17, -170), zoom: 9);
      expect(c.camera.center.longitude, inInclusiveRange(-180, -178));
      c.camera = const VmapCamera(center: LatLng(-17, 170), zoom: 9);
      expect(c.camera.center.longitude, inInclusiveRange(176, 180));
    });

    testWidgets('tells who moves it and whether it arrived', (tester) async {
      final c = _controller();
      final started = <VmapMoveReason>[];
      await tester.pumpWidget(
        _app(
          Vmap(
            controller: c,
            config: _canvas,
            style: _land,
            onCameraMoveStarted: started.add,
          ),
        ),
      );
      bool? first, second;
      c.easeTo(_camera.copyWith(zoom: 13)).then((v) => first = v);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(started, [VmapMoveReason.code]);
      await tester.dragFrom(const Offset(400, 300), const Offset(0, 90));
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(first, isFalse);
      expect(started, [VmapMoveReason.code, VmapMoveReason.gesture]);
      expect(c.moveReason, VmapMoveReason.gesture);
      c.easeTo(_camera).then((v) => second = v);
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(second, isTrue);
      expect(started.last, VmapMoveReason.code);
      expect(started, hasLength(3));
    });

    testWidgets('jumps where the system asks for less motion', (tester) async {
      final c = _controller();
      await tester.pumpWidget(
        _app(
          Vmap(controller: c, config: _canvas, style: _land),
          media: const MediaQueryData(disableAnimations: true),
        ),
      );
      final arrived = c.flyTo(_camera.copyWith(zoom: 15));
      expect(c.camera.zoom, 15);
      expect(await arrived, isTrue);
    });
  });

  testWidgets('a tap goes to the data it hits, or to the map', (tester) async {
    final heard = <String>[];
    final c = _controller();
    await tester.pumpWidget(
      _app(
        Vmap(
          controller: c,
          config: _canvas,
          style: _land,
          onTap: (_) => heard.add('map'),
          data: [
            VmapData.json(
              sources: const {
                'mine': {'type': 'geojson', 'data': _square},
              },
              layers: const [
                {'id': 'mine', 'type': 'fill', 'source': 'mine'},
              ],
              onTap: (feature, _) => heard.add('${feature.properties['name']}'),
            ),
          ],
        ),
      ),
    );
    await _until(tester, () => c.engine!.stats.tilesDrawn > 0);
    await tester.tapAt(const Offset(400, 300));
    await _until(tester, () => heard.isNotEmpty);
    await tester.tapAt(const Offset(20, 20));
    await _until(tester, () => heard.length > 1);
    expect(heard, ['square', 'map']);
  });

  testWidgets('the status tells why nothing shows, and goes', (tester) async {
    final c = _controller();
    Widget map(VmapStyle style) => _app(
      Vmap(
        controller: c,
        config: _canvas,
        style: style,
        statusBuilder: (_, status) => switch (status.error) {
          null => const Text('loading'),
          final error => Text('${error.kind.name} ${status.willRetry}'),
        },
      ),
    );
    await tester.pumpWidget(
      map(const VmapStyle.url('http://127.0.0.1:1/style.json')),
    );
    expect(find.text('loading'), findsOneWidget);
    await _until(tester, () => find.text('style true').evaluate().isNotEmpty);
    await tester.pumpWidget(map(_land));
    await _until(tester, () => find.byType(Text).evaluate().isEmpty);
  });

  group('markers', () {
    testWidgets('are found and tapped by a screen reader each by itself', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final c = _controller();
      final tapped = <String>[];
      var mapTaps = 0;
      await tester.pumpWidget(
        _app(
          Vmap(
            controller: c,
            config: _canvas,
            style: _land,
            onTap: (_) => mapTaps++,
            markers: [
              for (final (name, lng) in [
                ('a', 44.0),
                ('b', 44.02),
                ('far', 50.0),
              ])
                VmapMarker(
                  point: LatLng(36.19, lng),
                  name: name,
                  onTap: () => tapped.add(name),
                  child: const SizedBox.expand(),
                ),
            ],
          ),
        ),
      );
      await tester.pump();
      for (final name in ['a', 'b']) {
        expect(
          tester.getSemantics(find.bySemanticsLabel(name)),
          matchesSemantics(
            label: name,
            isButton: true,
            isFocusable: true,
            hasTapAction: true,
            hasFocusAction: true,
          ),
        );
      }
      expect(find.semantics.byLabel('far'), findsNothing);
      tester.semantics.tap(find.semantics.byLabel('b'));
      expect(tapped, ['b']);
      await tester.tapAt(c.toScreen(const LatLng(36.19, 44))!);
      await tester.pump(const Duration(seconds: 1));
      expect(tapped, ['b', 'a']);
      expect(mapTaps, 0);

      final before = tester.getSemantics(find.bySemanticsLabel('a')).transform;
      await tester.dragFrom(const Offset(400, 100), const Offset(0, 100));
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(
        tester.getSemantics(find.bySemanticsLabel('a')).transform,
        isNot(before),
      );
      semantics.dispose();
    });

    testWidgets('a fitted one is as large as its child, for labels too', (
      tester,
    ) async {
      final c = _controller();
      Widget map(double width) => _app(
        Vmap(
          controller: c,
          config: _canvas,
          style: _land,
          markers: [
            VmapMarker.fitted(
              point: _erbil,
              alignment: Alignment.topCenter,
              child: SizedBox(
                key: const ValueKey('bubble'),
                width: width,
                height: 20,
              ),
            ),
          ],
        ),
      );
      for (final width in [70.0, 110.0]) {
        await tester.pumpWidget(map(width));
        await tester.pump();
        final box = tester.getRect(find.byKey(const ValueKey('bubble')));
        expect(box.size, Size(width, 20));
        expect(
          (box.bottomCenter - const Offset(400, 300)).distance,
          lessThan(1),
        );
        expect(c.engine!.markers.single.width, width);
      }
    });
  });

  testWidgets('a screen reader zooms the map', (tester) async {
    final semantics = tester.ensureSemantics();
    final c = _controller();
    await tester.pumpWidget(
      _app(Vmap(controller: c, config: _canvas, style: _land)),
    );
    tester.semantics.performAction(
      find.semantics.byLabel('Map'),
      SemanticsAction.increase,
    );
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(c.camera.zoom, closeTo(13, 1e-6));
    semantics.dispose();
  });

  testWidgets('labels follow the system\'s text size, up to a limit', (
    tester,
  ) async {
    final c = _controller();
    Widget map(double scale) => _app(
      Vmap(controller: c, config: _canvas, style: _land),
      media: MediaQueryData(textScaler: TextScaler.linear(scale)),
    );
    await tester.pumpWidget(map(1));
    expect(c.engine!.textStyle.scale, 1);
    await tester.pumpWidget(map(1.25));
    expect(c.engine!.textStyle.scale, 1.25);
    await tester.pumpWidget(map(3));
    expect(c.engine!.textStyle.scale, 1.5);
  });
}
