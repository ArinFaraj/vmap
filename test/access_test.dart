import 'dart:ui' show Tristate;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/access/focus_ring.dart';
import 'package:vmap/src/access/legible.dart';
import 'package:vmap/src/text/bidi.dart' show textIsRightToLeft;
import 'package:vmap/vmap.dart';

const _here = LatLng(36.19, 44.01);
const _land = VmapStyle.json({
  'version': 8,
  'sources': <String, Object?>{},
  'layers': [
    {
      'id': 'land',
      'type': 'background',
      'paint': {'background-color': '#eeeeee'},
    },
  ],
});
const _canvas = VmapConfig(
  rendering: VmapRenderOptions(renderer: VmapRenderer.canvas),
);

typedef _Shop = ({String name, LatLng place});
const List<_Shop> _shops = [
  (name: 'Tea', place: LatLng(36.19, 44.0)),
  (name: 'Bread', place: LatLng(36.19, 44.02)),
  (name: 'Far', place: LatLng(37.9, 46.0)),
];

VmapController _controller({double zoom = 12, double bearing = 0}) {
  final controller = VmapController(
    VmapCamera(center: _here, zoom: zoom, bearing: bearing),
  );
  addTearDown(controller.dispose);
  return controller;
}

Widget _app(
  Widget child, {
  MediaQueryData media = const MediaQueryData(),
  Locale locale = const Locale('en'),
  TextDirection direction = TextDirection.ltr,
  List<LocalizationsDelegate<Object?>> delegates = const [],
}) => MediaQuery(
  data: media,
  child: Localizations(
    locale: locale,
    delegates: [...delegates, DefaultWidgetsLocalizations.delegate],
    child: Directionality(
      textDirection: direction,
      child: Shortcuts(
        shortcuts: WidgetsApp.defaultShortcuts,
        child: Actions(
          actions: WidgetsApp.defaultActions,
          child: FocusScope(autofocus: true, child: child),
        ),
      ),
    ),
  ),
);

Future<void> _until(WidgetTester tester, bool Function() done) async {
  for (var i = 0; i < 100 && !done(); i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 20));
  }
  expect(done(), isTrue, reason: 'timed out');
}

Future<void> _rest(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

SemanticsNode _node(WidgetTester tester, String label) =>
    tester.getSemantics(find.bySemanticsLabel(label));

String? _focused(WidgetTester tester) => FocusManager
    .instance
    .primaryFocus
    ?.context
    ?.findAncestorWidgetOfExactType<MapButton>()
    ?.label;

Future<void> _tab(WidgetTester tester) async {
  await tester.sendKeyEvent(LogicalKeyboardKey.tab);
  await tester.pump();
}

/// Runs [onGone] as it leaves the tree.
class _Leaving extends StatefulWidget {
  const _Leaving(this.onGone);

  final VoidCallback onGone;

  @override
  State<_Leaving> createState() => _LeavingState();
}

class _LeavingState extends State<_Leaving> {
  @override
  void deactivate() {
    widget.onGone();
    super.deactivate();
  }

  @override
  Widget build(BuildContext context) => const SizedBox();
}

void main() {
  setUp(() {
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
    addTearDown(
      () => FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic,
    );
  });

  group('a screen reader', () {
    testWidgets('hears of a camera that was moved while widgets were built', (
      tester,
    ) async {
      final controller = _controller();
      final hasPanel = ValueNotifier(true);
      addTearDown(hasPanel.dispose);
      await tester.pumpWidget(
        _app(
          Stack(
            children: [
              Vmap(style: _land, config: _canvas, controller: controller),
              ValueListenableBuilder(
                valueListenable: hasPanel,
                builder: (context, has, _) => has
                    ? _Leaving(
                        () => controller.camera = controller.camera.copyWith(
                          zoom: 9,
                        ),
                      )
                    : const SizedBox(),
              ),
            ],
          ),
        ),
      );
      await _rest(tester);
      expect(find.semantics.byValue('Zoom 12'), findsOne);
      hasPanel.value = false;
      await tester.pump();
      expect(tester.takeException(), isNull);
      await _rest(tester);
      expect(find.semantics.byValue('Zoom 9'), findsOne);
    });

    testWidgets('hears the map by itself, its zoom and what is next', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final c = _controller();
      await tester.pumpWidget(
        _app(
          Vmap(
            controller: c,
            config: _canvas,
            style: _land,
            limits: const VmapLimits(maxZoom: 13),
            markers: const [
              VmapMarker.fitted(point: _here, child: Text('Citadel')),
            ],
          ),
        ),
      );
      await tester.pump();
      var data = _node(tester, 'Map').getSemanticsData();
      expect(data.value, 'Zoom 12');
      expect(data.increasedValue, 'Zoom 13');
      expect(data.decreasedValue, 'Zoom 11');
      expect(find.bySemanticsLabel('Citadel'), findsOneWidget);

      tester.semantics.performAction(
        find.semantics.byLabel('Map'),
        SemanticsAction.increase,
      );
      await _rest(tester);
      expect(c.camera.zoom, closeTo(13, 1e-6));
      data = _node(tester, 'Map').getSemanticsData();
      expect(data.value, 'Zoom 13');
      expect(data.hasAction(SemanticsAction.increase), isFalse);
      semantics.dispose();
    });

    testWidgets('moves the map by the compass, whichever way it is turned', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final c = _controller(bearing: 90);
      await tester.pumpWidget(
        _app(Vmap(controller: c, config: _canvas, style: _land)),
      );
      Future<void> move(String name) async {
        tester.semantics.customAction(
          find.semantics.byLabel('Map'),
          CustomSemanticsAction(label: name),
        );
        await _rest(tester);
      }

      await move('Move north');
      expect(c.camera.center.latitude, greaterThan(_here.latitude + 0.01));
      expect(c.camera.center.longitude, closeTo(_here.longitude, 1e-6));
      await move('Move south');
      await move('Move west');
      expect(c.camera.center.latitude, closeTo(_here.latitude, 1e-4));
      expect(c.camera.center.longitude, lessThan(_here.longitude - 0.01));
      semantics.dispose();
    });

    testWidgets('taps the middle of a map that takes taps', (tester) async {
      final semantics = tester.ensureSemantics();
      final c = _controller();
      LatLng? tapped;
      Widget map({required bool taps}) => _app(
        Vmap(
          controller: c,
          config: _canvas,
          style: _land,
          onTap: taps ? (point) => tapped = point : null,
        ),
      );
      await tester.pumpWidget(map(taps: false));
      expect(
        _node(tester, 'Map').getSemanticsData().hasAction(SemanticsAction.tap),
        isFalse,
      );
      await tester.pumpWidget(map(taps: true));
      tester.semantics.tap(find.semantics.byLabel('Map'));
      expect(tapped!.latitude, closeTo(_here.latitude, 1e-6));
      expect(tapped!.longitude, closeTo(_here.longitude, 1e-6));
      semantics.dispose();
    });

    testWidgets('finds the points of the app in view, and taps them', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final c = _controller();
      final tapped = <_Shop>[];
      await tester.pumpWidget(
        _app(
          Vmap(
            controller: c,
            config: _canvas,
            style: _land,
            data: [
              VmapData.points(
                'shops',
                _shops,
                at: (shop) => shop.place,
                nameOf: (shop) => shop.name,
                onTap: (shop, _) => tapped.add(shop),
              ),
            ],
          ),
        ),
      );
      await _until(
        tester,
        () => find.semantics.byLabel('Tea').evaluate().isNotEmpty,
      );
      expect(find.semantics.byLabel('Bread'), findsOne);
      expect(find.semantics.byLabel('Far'), findsNothing);
      tester.semantics.tap(find.semantics.byLabel('Bread'));
      expect(tapped, [_shops[1]]);
      expect(_node(tester, 'Tea').rect.size, const Size(44, 44));
      semantics.dispose();
    });

    testWidgets('finds points by their name property, and clusters by count', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final c = _controller(zoom: 8);
      await tester.pumpWidget(
        _app(
          locale: const Locale('ckb'),
          direction: TextDirection.rtl,
          Vmap(
            controller: c,
            config: _canvas,
            style: _land,
            data: [
              VmapData.points(
                'shops',
                _shops.sublist(0, 2),
                at: (shop) => shop.place,
                properties: (shop) => {'name': shop.name},
                clusters: const VmapClusters(),
                onTap: (_, _) {},
              ),
            ],
          ),
        ),
      );
      await _until(
        tester,
        () => find.semantics.byLabel('کۆمەڵە، ٢').evaluate().isNotEmpty,
      );
      c.camera = c.camera.copyWith(zoom: 12);
      await _until(
        tester,
        () => find.semantics.byLabel('Tea').evaluate().isNotEmpty,
      );
      semantics.dispose();
    });

    testWidgets('finds the user, and hears when the place is old', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final c = _controller();
      final positions = Stream.value(const VmapPosition(_here));
      await tester.pumpWidget(
        _app(
          Stack(
            children: [
              Vmap(controller: c, config: _canvas, style: _land),
              VmapUserLocation(c, positions: positions),
            ],
          ),
        ),
      );
      await _rest(tester);
      expect(
        tester.getRect(find.bySemanticsLabel('Your location')).center,
        const Offset(400, 300),
      );
      c.camera = c.camera.copyWith(center: const LatLng(38, 44));
      await _rest(tester);
      expect(find.bySemanticsLabel('Your location'), findsNothing);
      c.camera = c.camera.copyWith(center: _here);
      await tester.pump(const Duration(seconds: 30));
      await _rest(tester);
      expect(find.bySemanticsLabel('Your last known location'), findsOneWidget);
      semantics.dispose();
    });
  });

  group('the keyboard', () {
    testWidgets(
      'finds the points of the app once it is on the map',
      semanticsEnabled: false,
      (tester) async {
        final after = FocusNode();
        addTearDown(after.dispose);
        await tester.pumpWidget(
          _app(
            Column(
              children: [
                Expanded(
                  child: Vmap(
                    controller: _controller(),
                    config: _canvas,
                    style: _land,
                    data: [
                      VmapData.points(
                        'shops',
                        _shops,
                        at: (shop) => shop.place,
                        nameOf: (shop) => shop.name,
                        onTap: (_, _) {},
                      ),
                    ],
                  ),
                ),
                Focus(focusNode: after, child: const SizedBox(height: 10)),
              ],
            ),
          ),
        );
        bool found() => find.byType(MapButton).evaluate().isNotEmpty;
        for (var i = 0; i < 20; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await tester.pump(const Duration(milliseconds: 20));
          expect(found(), isFalse);
        }
        await _tab(tester);
        await _until(tester, found);
        await _tab(tester);
        expect(_focused(tester), 'Tea');
        await _tab(tester);
        expect(_focused(tester), 'Bread');
        await _tab(tester);
        expect(after.hasPrimaryFocus, isTrue);
        await tester.pump();
        expect(found(), isFalse);
      },
    );

    testWidgets('goes from the map to its markers in view and on', (
      tester,
    ) async {
      final c = _controller();
      final tapped = <String>[];
      final after = FocusNode();
      addTearDown(after.dispose);
      await tester.pumpWidget(
        _app(
          Column(
            children: [
              Expanded(
                child: Vmap(
                  controller: c,
                  config: _canvas,
                  style: _land,
                  markers: [
                    for (final shop in _shops)
                      VmapMarker(
                        point: shop.place,
                        name: shop.name,
                        onTap: () => tapped.add(shop.name),
                      ),
                  ],
                ),
              ),
              Focus(focusNode: after, child: const SizedBox(height: 10)),
            ],
          ),
        ),
      );
      await tester.pump();
      bool ring() => tester
          .widgetList<FocusRing>(find.byType(FocusRing))
          .any((r) => r.shown);
      expect(ring(), isFalse);
      await _tab(tester);
      expect(ring(), isTrue);
      await _tab(tester);
      expect(_focused(tester), 'Tea');
      expect(ring(), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(tapped, ['Tea']);
      await _tab(tester);
      expect(_focused(tester), 'Bread');
      await _tab(tester);
      expect(after.hasPrimaryFocus, isTrue);
    });

    testWidgets('taps the middle of a map it came to, not one clicked', (
      tester,
    ) async {
      final c = _controller();
      final taps = <LatLng>[], held = <LatLng>[];
      await tester.pumpWidget(
        _app(
          Vmap(
            controller: c,
            config: _canvas,
            style: _land,
            onTap: taps.add,
            onLongPress: held.add,
          ),
        ),
      );
      await _tab(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(taps.single.latitude, closeTo(_here.latitude, 1e-6));
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      expect(held, hasLength(1));
      await tester.tapAt(const Offset(100, 100));
      await _rest(tester);
      expect(taps, hasLength(2));
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(taps, hasLength(2));
    });

    testWidgets('leaves control and plus to the browser', (tester) async {
      final c = _controller();
      await tester.pumpWidget(
        _app(Vmap(controller: c, config: _canvas, style: _land)),
      );
      await _tab(tester);
      for (final held in [
        LogicalKeyboardKey.controlLeft,
        LogicalKeyboardKey.metaLeft,
        LogicalKeyboardKey.altLeft,
      ]) {
        await tester.sendKeyDownEvent(held);
        await tester.sendKeyEvent(LogicalKeyboardKey.equal);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
        await tester.sendKeyUpEvent(held);
        await _rest(tester);
      }
      expect(c.camera.zoom, 12);
      expect(c.camera.center, _here);
    });

    testWidgets('leaves the arrows to a text field on the map', (tester) async {
      final c = _controller();
      final text = TextEditingController(text: 'Erbil');
      final focus = FocusNode();
      addTearDown(text.dispose);
      addTearDown(focus.dispose);
      await tester.pumpWidget(
        _app(
          Overlay.wrap(
            child: Vmap(
              controller: c,
              config: _canvas,
              style: _land,
              markers: [
                VmapMarker(
                  point: _here,
                  width: 100,
                  child: EditableText(
                    controller: text,
                    focusNode: focus,
                    style: const TextStyle(fontSize: 14),
                    cursorColor: const Color(0xFF000000),
                    backgroundCursorColor: const Color(0xFF000000),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      focus.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.equal);
      await _rest(tester);
      expect(c.camera.center, _here);
      expect(c.camera.zoom, 12);
    });

    testWidgets('leaves the map by the arrows of a remote control', (
      tester,
    ) async {
      final c = _controller();
      await tester.pumpWidget(
        _app(
          media: const MediaQueryData(
            navigationMode: NavigationMode.directional,
          ),
          Vmap(controller: c, config: _canvas, style: _land),
        ),
      );
      await _tab(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await _rest(tester);
      expect(c.camera.center, _here);
    });
  });

  testWidgets('an iPhone that reduces motion has flights jump', (tester) async {
    final c = _controller();
    await tester.pumpWidget(
      _app(Vmap(controller: c, config: _canvas, style: _land)),
    );
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(reduceMotion: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pump();
    c.flyTo(const VmapCamera(center: LatLng(48, 2), zoom: 9)).ignore();
    expect(c.camera.zoom, 9);
    expect(c.isMoving, isFalse);
  });

  group('zoom buttons', () {
    testWidgets('zoom by whole levels, and stop at the limits', (tester) async {
      final semantics = tester.ensureSemantics();
      final c = _controller(zoom: 11.4);
      await tester.pumpWidget(
        _app(
          Stack(
            children: [
              Vmap(
                controller: c,
                config: _canvas,
                style: _land,
                limits: const VmapLimits(maxZoom: 13),
              ),
              Align(alignment: Alignment.topLeft, child: VmapZoomButtons(c)),
            ],
          ),
        ),
      );
      final closer = find.bySemanticsLabel('Zoom in');
      expect(tester.getSize(closer), const Size(48, 48));
      await tester.tap(closer);
      await tester.tap(closer);
      await _rest(tester);
      expect(c.camera.zoom, closeTo(13, 1e-6));
      expect(
        tester.getSemantics(closer).flagsCollection.isEnabled,
        Tristate.isFalse,
      );
      await tester.tap(find.bySemanticsLabel('Zoom out'));
      await _rest(tester);
      expect(c.camera.zoom, closeTo(12, 1e-6));
      semantics.dispose();
    });
  });

  group('words', () {
    test('follow the locale', () {
      String map(Locale? l, {bool rtl = false}) =>
          VmapWords.forLocale(l, rightToLeft: rtl).map;
      expect(map(null), 'Map');
      expect(map(const Locale('de')), 'Map');
      expect(map(const Locale('ckb')), 'نەخشە');
      expect(map(const Locale('ku')), 'Nexşe');
      expect(map(const Locale('ku'), rtl: true), 'نەخشە');
      expect(map(const Locale('ku', 'IQ')), 'نەخشە');
      String five(Locale l) => VmapWords.forLocale(l).number('5.5');
      expect(five(const Locale('ar')), '5.5');
      expect(five(const Locale('ar', 'IQ')), '٥.٥');
      expect(five(const Locale('fa')), '۵.۵');
    });

    testWidgets('are the app\'s own where it gives them', (tester) async {
      final semantics = tester.ensureSemantics();
      final c = _controller();
      await tester.pumpWidget(
        _app(
          locale: const Locale('de'),
          delegates: [
            VmapWords.delegate(
              (locale) => VmapWords(map: 'Karte ${locale.languageCode}'),
            ),
          ],
          Vmap(controller: c, config: _canvas, style: _land),
        ),
      );
      expect(find.semantics.byLabel('Karte de'), findsOne);
      semantics.dispose();
    });

    testWidgets('write the scale bar in its own direction and digits', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final c = _controller(zoom: 14);
      Widget bar(Locale locale) => _app(
        locale: locale,
        direction: TextDirection.rtl,
        Stack(
          children: [
            Vmap(controller: c, config: _canvas, style: _land),
            Align(child: VmapScaleBar(c)),
          ],
        ),
      );
      for (final (language, text, direction) in [
        ('ckb', '٣٠٠ م', TextDirection.rtl),
        ('en', '300 m', TextDirection.ltr),
      ]) {
        await tester.pumpWidget(bar(Locale(language)));
        await tester.pump();
        expect(find.bySemanticsLabel(text), findsOneWidget);
        expect(textIsRightToLeft(text), direction == TextDirection.rtl);
      }
      semantics.dispose();
    });
  });

  group('legible', () {
    test('a style for more contrast reaches it by day and by night', () {
      for (final style in [VmapStyle.light, VmapStyle.dark]) {
        final p = legible(style, contrast: true, bold: false).palette!;
        for (final name in [
          p.labelPrimary,
          p.labelSecondary,
          p.labelRoad,
          p.labelWater,
          p.labelMarker,
        ]) {
          expect(contrastOf(name, p.halo), greaterThanOrEqualTo(7));
        }
        for (final line in [p.boundary, p.rail]) {
          expect(contrastOf(line, p.background), greaterThanOrEqualTo(3));
        }
        final night = style == VmapStyle.dark;
        expect(
          contrastOf(night ? p.road : p.casing, p.background),
          greaterThanOrEqualTo(3),
        );
      }
    });

    test('names of the built in style stand out from land and outline', () {
      for (final p in [VmapPalette.light, VmapPalette.dark]) {
        for (final name in [
          p.labelPrimary,
          p.labelSecondary,
          p.labelRoad,
          p.labelWater,
          p.labelMarker,
        ]) {
          expect(contrastOf(name, p.halo), greaterThanOrEqualTo(5.5));
          expect(contrastOf(name, p.background), greaterThanOrEqualTo(4.5));
        }
      }
    });

    test('bold text writes every name a step heavier', () {
      final style = legible(VmapStyle.light, contrast: false, bold: true);
      expect(style.palette, VmapPalette.light);
      expect({
        for (final edit in style.edits) (edit.value! as List).single,
      }, everyElement(anyOf(contains('Semibold'), contains('Bold'))));
      expect(style.edits.length, greaterThan(10));
      expect(legible(_land, contrast: true, bold: true), same(_land));
    });

    testWidgets('the map follows what the system asks for', (tester) async {
      final c = _controller();
      Widget map(MediaQueryData media) => _app(
        media: media,
        Vmap(controller: c, config: _canvas, style: VmapStyle.light),
      );
      await tester.pumpWidget(map(const MediaQueryData()));
      expect(c.engine!.style, VmapStyle.light);
      await tester.pumpWidget(map(const MediaQueryData(highContrast: true)));
      expect(c.engine!.style.palette, withContrast(VmapPalette.light));
      await tester.pumpWidget(map(const MediaQueryData()));
      expect(c.engine!.style, VmapStyle.light);
    });
  });

  testWidgets('the credit stands at the end of a line and reads in order', (
    tester,
  ) async {
    final c = _controller();
    await tester.pumpWidget(
      _app(
        direction: TextDirection.rtl,
        media: const MediaQueryData(textScaler: TextScaler.linear(3)),
        Vmap(
          controller: c,
          config: _canvas,
          style: const VmapStyle.json({
            'version': 8,
            'sources': {
              's': {
                'type': 'geojson',
                'attribution': '© OpenStreetMap',
                'data': {'type': 'FeatureCollection', 'features': <Object?>[]},
              },
            },
            'layers': [
              {'id': 'l', 'type': 'circle', 'source': 's'},
            ],
          }),
        ),
      ),
    );
    await _until(tester, () => find.byType(RichText).evaluate().isNotEmpty);
    final credit = find.byType(RichText);
    expect(tester.getRect(credit).left, lessThan(20));
    final text = tester.widget<RichText>(credit);
    expect(text.textDirection, TextDirection.ltr);
    expect(text.textScaler.scale(10), 16);
  });
}
