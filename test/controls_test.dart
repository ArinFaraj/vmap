import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/vmap.dart';

const _here = LatLng(36.19, 44.01);

VmapStyle _plain(String background) => VmapStyle.json({
  'version': 8,
  'sources': <String, Object?>{},
  'layers': [
    {
      'id': 'land',
      'type': 'background',
      'paint': {'background-color': background},
    },
  ],
});

Future<void> _pump(
  WidgetTester tester,
  VmapController controller,
  Widget control, {
  String background = '#f2efe9',
}) async {
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Vmap(
            controller: controller,
            style: _plain(background),
            rendering: const VmapRenderOptions(renderer: VmapRenderer.canvas),
          ),
          Align(alignment: Alignment.topLeft, child: control),
        ],
      ),
    ),
  );
  for (var i = 0; i < 100 && !controller.engine!.styleLoaded; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 16));
  }
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump(const Duration(milliseconds: 300));
}

VmapController _map({
  double zoom = 14,
  double bearing = 0,
  double pitch = 0,
  LatLng center = _here,
}) {
  final controller = VmapController(
    VmapCamera(center: center, zoom: zoom, bearing: bearing, pitch: pitch),
  );
  addTearDown(controller.dispose);
  return controller;
}

Finder _paintOf(Type control) => find.descendant(
  of: find.byType(control),
  matching: find.byType(CustomPaint),
);

double _opacity(WidgetTester tester) => tester
    .widget<AnimatedOpacity>(
      find.descendant(
        of: find.byType(VmapCompass),
        matching: find.byType(AnimatedOpacity),
      ),
    )
    .opacity;

/// Runs [onGone] as it leaves the tree for good.
class _Panel extends StatefulWidget {
  const _Panel(this.onGone);

  final VoidCallback onGone;

  @override
  State<_Panel> createState() => _PanelState();
}

class _PanelState extends State<_Panel> {
  @override
  void dispose() {
    widget.onGone();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox();
}

void main() {
  testWidgets('controls follow a camera that is moved while widgets are '
      'built', (tester) async {
    final controller = _map(zoom: 6);
    final open = ValueNotifier(true);
    addTearDown(open.dispose);
    await _pump(
      tester,
      controller,
      Column(
        children: [
          VmapCompass(controller),
          VmapZoomButtons(controller),
          VmapScaleBar(controller),
          ValueListenableBuilder(
            valueListenable: open,
            builder: (context, on, _) => on
                ? _Panel(
                    () => controller.camera = controller.camera.copyWith(
                      zoom: 4,
                      bearing: 40,
                    ),
                  )
                : const SizedBox(),
          ),
        ],
      ),
    );
    expect(_opacity(tester), 0);
    open.value = false;
    await tester.pump();
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(milliseconds: 300));
    expect(_opacity(tester), 1);
  });

  group('compass', () {
    testWidgets('is away on a map facing north, and shows once it turns', (
      tester,
    ) async {
      final c = _map();
      await _pump(tester, c, VmapCompass(c));
      expect(_opacity(tester), 0);
      c.camera = c.camera.copyWith(bearing: 40);
      await tester.pump();
      expect(_opacity(tester), 1);
      c.camera = c.camera.copyWith(bearing: 360);
      await tester.pump();
      expect(_opacity(tester), 0);
      c.camera = c.camera.copyWith(pitch: 30);
      await tester.pump();
      expect(_opacity(tester), 1);
    });

    testWidgets('turns the map north and flat on a tap, and stays there', (
      tester,
    ) async {
      final c = _map(bearing: 200, pitch: 50);
      await _pump(tester, c, VmapCompass(c));
      await tester.tap(find.byType(VmapCompass));
      await tester.pumpAndSettle();
      expect(c.camera.bearing % 360, closeTo(0, 1e-9));
      expect(c.camera.pitch, 0);
      expect(c.camera.center.latitude, closeTo(_here.latitude, 1e-9));
      expect(c.camera.zoom, 14);
      expect(_opacity(tester), 0);
    });

    testWidgets('can be reached by the keyboard and by a screen reader', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final c = _map(bearing: 90);
      await _pump(tester, c, VmapCompass(c, semanticLabel: 'North'));
      expect(
        tester.getSemantics(find.bySemanticsLabel('North')),
        isSemantics(label: 'North', isButton: true, hasTapAction: true),
      );
      var tapped = 0;
      await _pump(tester, c, VmapCompass(c, onTap: () => tapped++));
      Focus.of(
        tester.element(
          find.descendant(
            of: find.byType(VmapCompass),
            matching: find.byType(GestureDetector),
          ),
        ),
      ).requestFocus();
      await tester.pump();
      Actions.invoke(primaryFocus!.context!, const ActivateIntent());
      expect(tapped, 1);
      expect(c.camera.bearing, 90);
      semantics.dispose();
    });

    testWidgets('points its red half north', (tester) async {
      final c = _map(bearing: 90);
      await _pump(tester, c, RepaintBoundary(child: VmapCompass(c, size: 100)));
      // The map faces east, so north is to the left.
      expect(
        await _pixel(tester, const Offset(35, 50)),
        VmapControlLook.light.north,
      );
      expect(
        await _pixel(tester, const Offset(65, 50)),
        isNot(VmapControlLook.light.north),
      );
    });

    testWidgets('follows the map from day to night', (tester) async {
      final c = _map(bearing: 90);
      final control = RepaintBoundary(child: VmapCompass(c, size: 100));
      await _pump(tester, c, control);
      expect(
        await _pixel(tester, const Offset(50, 25)),
        VmapControlLook.light.surface,
      );
      await tester.pumpWidget(const SizedBox());
      await _pump(tester, c, control, background: '#1a2236');
      expect(
        await _pixel(tester, const Offset(50, 25)),
        VmapControlLook.dark.surface,
      );
    });
  });

  group('scale bar', () {
    test('is as long on the map as it says', () {
      final c = _map(zoom: 13.4);
      for (final units in VmapUnits.values) {
        final (:value, :unit, :width) = VmapScaleBar.measure(
          c.camera,
          100,
          units,
        );
        final metres =
            value *
            {
              'm': 1,
              'km': 1000,
              'ft': 0.3048,
              'mi': 1609.344,
              'nm': 1852,
            }[unit]!;
        final perPixel =
            40075016.68557849 *
            math.cos(_here.latitude * math.pi / 180) /
            (512 * math.pow(2, 13.4));
        expect(metres / width, closeTo(perPixel, 1e-6), reason: unit);
        expect(width, inInclusiveRange(40, 100), reason: unit);
      }
    });

    test('takes round distances at every zoom', () {
      for (var zoom = 0.0; zoom <= 24; zoom += 0.1) {
        for (final units in VmapUnits.values) {
          final (:value, unit: _, :width) = VmapScaleBar.measure(
            VmapCamera(center: _here, zoom: zoom),
            100,
            units,
          );
          final lead =
              value /
              math.pow(10, (math.log(value) / math.ln10 + 1e-9).floor());
          expect([1, 2, 3, 5], contains(closeTo(lead, 1e-6)));
          expect(width, inInclusiveRange(39.9, 100.0001));
        }
      }
    });

    testWidgets('says another distance once the map zooms', (tester) async {
      final semantics = tester.ensureSemantics();
      final c = _map(zoom: 14);
      await _pump(tester, c, VmapScaleBar(c));
      expect(find.bySemanticsLabel('300 m'), findsOneWidget);
      c.camera = c.camera.copyWith(zoom: 10);
      await tester.pump();
      expect(find.bySemanticsLabel('5 km'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('writes in the words of the app', (tester) async {
      final semantics = tester.ensureSemantics();
      final c = _map(zoom: 14);
      await _pump(
        tester,
        c,
        VmapScaleBar(c, format: (value, unit) => '$unit:${value.round()}'),
      );
      expect(find.bySemanticsLabel('m:300'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('is not drawn again while the map moves sideways', (
      tester,
    ) async {
      final c = _map();
      await _pump(tester, c, VmapScaleBar(c));
      CustomPainter painter() =>
          tester.widget<CustomPaint>(_paintOf(VmapScaleBar)).painter!;
      final before = painter();
      c.camera = c.camera.copyWith(
        center: const LatLng(36.19, 44.05),
        bearing: 30,
      );
      await tester.pump();
      expect(painter(), same(before));
    });
  });

  group('user location', () {
    testWidgets('stands where the position is and goes on to the next', (
      tester,
    ) async {
      final c = _map();
      final positions = StreamController<VmapPosition>();
      addTearDown(positions.close);
      await _pump(tester, c, VmapUserLocation(c, positions: positions.stream));
      final blue = VmapControlLook.light.location;
      expect(await _pixel(tester, const Offset(400, 300)), isNot(blue));
      positions.add(const VmapPosition(_here));
      await tester.pump();
      await tester.pump();
      expect(await _pixel(tester, const Offset(400, 300)), blue);

      final next = c.toLatLng(const Offset(500, 300))!;
      positions.add(VmapPosition(next));
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));
      expect(await _pixel(tester, const Offset(450, 300)), blue);
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump();
      expect(await _pixel(tester, const Offset(500, 300)), blue);
      expect(c.camera.center, _here);
    });

    testWidgets('draws how unsure it is as large as that is on the ground', (
      tester,
    ) async {
      final c = _map(zoom: 16);
      final perPixel =
          40075016.68557849 *
          math.cos(_here.latitude * math.pi / 180) /
          (512 * 65536);
      await _pump(
        tester,
        c,
        VmapUserLocation(
          c,
          positions: Stream.value(
            VmapPosition(_here, accuracy: 100 * perPixel),
          ),
        ),
      );
      final bare = await _pixel(tester, const Offset(400, 190));
      expect(await _pixel(tester, const Offset(400, 210)), isNot(bare));
      expect(await _pixel(tester, const Offset(490, 300)), isNot(bare));
      expect(await _pixel(tester, const Offset(510, 300)), bare);
    });

    testWidgets('turns the beam with the map', (tester) async {
      final c = _map(bearing: 90);
      await _pump(
        tester,
        c,
        VmapUserLocation(
          c,
          positions: Stream.value(const VmapPosition(_here, heading: 90)),
        ),
      );
      // It faces east, which is up.
      final bare = await _pixel(tester, const Offset(400, 325));
      expect(await _pixel(tester, const Offset(400, 280)), isNot(bare));
      expect(await _pixel(tester, const Offset(425, 300)), bare);
    });

    testWidgets('turns grey once no position comes or the stream fails', (
      tester,
    ) async {
      final c = _map();
      final positions = StreamController<VmapPosition>();
      addTearDown(positions.close);
      final errors = <Object>[];
      await _pump(
        tester,
        c,
        VmapUserLocation(
          c,
          positions: positions.stream,
          staleAfter: const Duration(seconds: 5),
          onError: errors.add,
        ),
      );
      // Within the dot, and on the ring an old place is drawn as.
      const middle = Offset(400, 300), edge = Offset(405, 300);
      final VmapControlLook(:location, :stale) = VmapControlLook.light;
      positions.add(const VmapPosition(_here));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(await _pixel(tester, edge), location);
      await tester.pump(const Duration(seconds: 5));
      await tester.pump();
      expect(await _pixel(tester, edge), stale);
      expect(await _pixel(tester, middle), const Color(0xFFFFFFFF));
      positions.add(const VmapPosition(_here));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(await _pixel(tester, edge), location);
      positions.addError('denied');
      await tester.pump();
      await tester.pump();
      expect(errors, ['denied']);
      expect(await _pixel(tester, edge), stale);
      expect(await _pixel(tester, middle), const Color(0xFFFFFFFF));
    });

    testWidgets('takes the map along until it is dragged away', (tester) async {
      final c = _map(center: const LatLng(36.2, 44.02));
      final positions = StreamController<VmapPosition>();
      addTearDown(positions.close);
      var ended = 0;
      await _pump(
        tester,
        c,
        VmapUserLocation(
          c,
          positions: positions.stream,
          follow: VmapFollow.heading,
          onFollowEnded: () => ended++,
        ),
      );
      positions.add(const VmapPosition(_here, heading: 80));
      await tester.pumpAndSettle();
      expect(c.camera.center.latitude, closeTo(_here.latitude, 1e-9));
      expect(c.camera.bearing, closeTo(80, 1e-9));
      expect(c.camera.zoom, 14);

      positions.add(const VmapPosition(LatLng(36.192, 44.013), heading: 100));
      await tester.pumpAndSettle();
      expect(c.camera.center.longitude, closeTo(44.013, 1e-9));
      expect(c.camera.bearing, closeTo(100, 1e-9));
      expect(ended, 0);

      await tester.dragFrom(const Offset(400, 300), const Offset(0, 150));
      await tester.pumpAndSettle();
      expect(ended, 1);
      final left = c.camera.center;
      positions.add(const VmapPosition(_here));
      await tester.pumpAndSettle();
      expect(c.camera.center, left);
      expect(ended, 1);
    });

    testWidgets('keeps up with a user who went on while the map came', (
      tester,
    ) async {
      final c = _map(zoom: 18, center: const LatLng(36.195, 44.01));
      final positions = StreamController<VmapPosition>();
      addTearDown(positions.close);
      var ended = 0;
      await _pump(
        tester,
        c,
        VmapUserLocation(
          c,
          positions: positions.stream,
          follow: VmapFollow.position,
          onFollowEnded: () => ended++,
          glide: const Duration(milliseconds: 100),
        ),
      );
      positions.add(const VmapPosition(_here));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      const further = LatLng(36.1905, 44.01);
      positions.add(const VmapPosition(further));
      await tester.pumpAndSettle();
      expect(ended, 0);
      expect(c.camera.center.latitude, closeTo(further.latitude, 1e-6));
    });

    testWidgets('lets taps through to the map', (tester) async {
      final c = _map();
      LatLng? tapped;
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Stack(
            children: [
              Vmap(
                controller: c,
                style: _plain('#ffffff'),
                gestures: const VmapGestureOptions(doubleClickZoom: false),
                onTap: (at) => tapped = at,
              ),
              VmapUserLocation(
                c,
                positions: Stream.value(const VmapPosition(_here)),
              ),
            ],
          ),
        ),
      );
      await tester.tapAt(const Offset(400, 300));
      await tester.pump(const Duration(milliseconds: 500));
      expect(tapped?.latitude, closeTo(_here.latitude, 1e-6));
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(minutes: 1));
    });
  });
}

/// The colour at [at] of the whole screen.
Future<Color> _pixel(WidgetTester tester, Offset at) async {
  final view = tester.binding.renderViews.first;
  final layer = view.debugLayer! as OffsetLayer;
  return (await tester.runAsync(() async {
    final image = await layer.toImage(view.paintBounds);
    final data = (await image.toByteData())!;
    final k = image.width / 800;
    final i = ((at.dy * k).round() * image.width + (at.dx * k).round()) * 4;
    image.dispose();
    return Color.fromARGB(
      data.getUint8(i + 3),
      data.getUint8(i),
      data.getUint8(i + 1),
      data.getUint8(i + 2),
    );
  }))!;
}
