import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/vmap.dart';

const _start = LatLng(36.19, 44.01);

Future<(VmapController, List<Object>)> _pump(WidgetTester tester) async {
  final c = VmapController(const VmapCamera(center: LatLng(36, 44), zoom: 12));
  addTearDown(c.dispose);
  final heard = <Object>[];
  await tester.pumpWidget(
    MediaQuery(
      data: const MediaQueryData(),
      child: Vmap(
        controller: c,
        config: const VmapConfig(
          rendering: VmapRenderOptions(renderer: VmapRenderer.canvas),
        ),
        style: const VmapStyle.json({
          'version': 8,
          'sources': <String, Object?>{},
          'layers': <Object?>[],
        }),
        onCameraMoveStarted: heard.add,
        onCameraIdle: (_) => heard.add('idle'),
      ),
    ),
  );
  return (c, heard);
}

Matcher _near(LatLng at) => isA<LatLng>()
    .having((p) => p.latitude, 'latitude', closeTo(at.latitude, 1e-6))
    .having((p) => p.longitude, 'longitude', closeTo(at.longitude, 1e-6));

void main() {
  testWidgets('the map eases to a place, then stands where it is', (
    tester,
  ) async {
    final (c, heard) = await _pump(tester);
    final place = ValueNotifier(_start), bearing = ValueNotifier(90.0);
    var ended = false;
    c.follow(place, bearing: bearing).then((_) => ended = true).ignore();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(c.camera.center.latitude, inExclusiveRange(36, 36.19));
    place.value = const LatLng(36.2, 44.02);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
    expect(c.camera.center, _near(place.value));
    expect(c.camera.bearing, closeTo(90, 1e-6));
    place.value = const LatLng(36.21, 44.05);
    bearing.value = 80;
    expect(c.camera.center, _near(place.value));
    expect(c.camera.bearing, closeTo(80, 1e-6));
    await tester.pump();
    expect((ended, c.isFollowing), (false, true));
    expect(heard, [VmapMoveReason.code]);

    c.stop();
    await tester.pump();
    expect((ended, c.isFollowing), (true, false));
    expect(heard, [VmapMoveReason.code, 'idle']);
    place.value = _start;
    expect(c.camera.center, _near(const LatLng(36.21, 44.05)));
  });

  testWidgets('the user zooms around the place and drags the map off it', (
    tester,
  ) async {
    final (c, _) = await _pump(tester);
    final place = ValueNotifier(_start);
    var ended = false;
    c.follow(place).then((_) => ended = true).ignore();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    await tester.sendEventToBinding(
      const PointerScrollEvent(
        position: Offset(100, 100),
        scrollDelta: Offset(0, -300),
      ),
    );
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(c.camera.zoom, greaterThan(12.2));
    expect(c.camera.center, _near(_start));
    expect(ended, isFalse);

    await tester.drag(find.byType(Vmap), const Offset(120, 0));
    await tester.pumpAndSettle();
    expect((ended, c.isFollowing), (true, false));
    expect(c.camera.center.longitude, lessThan(_start.longitude - 1e-4));
  });

  testWidgets('the app zooms while the map follows', (tester) async {
    final (c, _) = await _pump(tester);
    final place = ValueNotifier(_start);
    c.follow(place).ignore();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    c.easeTo(c.camera.copyWith(zoom: 14)).ignore();
    for (var i = 1; i <= 20; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      place.value = LatLng(36.19 + i * 0.001, 44.01);
    }
    await tester.pumpAndSettle();
    expect(c.isFollowing, isTrue);
    expect(c.camera.zoom, closeTo(14, 1e-6));
    expect(c.camera.center, _near(place.value));
    c.camera = c.camera.copyWith(zoom: 13);
    expect((c.isFollowing, c.camera.zoom), (true, 13));
  });

  testWidgets('the app makes room for a sheet while the map follows', (
    tester,
  ) async {
    final (c, _) = await _pump(tester);
    final place = ValueNotifier(_start);
    c.follow(place).ignore();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump();
    const room = EdgeInsets.only(bottom: 200);
    c.easeTo(c.camera.copyWith(padding: room, roll: 10)).ignore();
    for (var i = 0; i < 40; i++) {
      place.value = LatLng(_start.latitude + i * 1e-5, _start.longitude);
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(c.isMoving, isFalse);
    expect(c.camera.center, _near(place.value));
    expect(c.camera.padding, room);
    expect(c.camera.roll, closeTo(10, 1e-6));
    c.stop();
  });

  testWidgets('a map that goes ends it while others listen', (tester) async {
    final (c, _) = await _pump(tester);
    var ended = false;
    c.follow(ValueNotifier(_start)).then((_) => ended = true).ignore();
    await tester.pumpWidget(
      ListenableBuilder(
        listenable: c,
        builder: (context, _) => const SizedBox(),
      ),
    );
    await tester.pump();
    expect((ended, c.isFollowing), (true, false));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a jump is no speed that the next move leaves with', (
    tester,
  ) async {
    final (c, _) = await _pump(tester);
    c.camera = const VmapCamera(center: LatLng(48, 2), zoom: 15);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 150)),
    );
    const tokyo = VmapCamera(center: LatLng(35.6, 139.7), zoom: 15);
    c.camera = tokyo;
    c.easeTo(tokyo.copyWith(zoom: 16)).ignore();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(c.camera.center.longitude, closeTo(139.7, 1e-6));
    c.stop();
  });

  testWidgets('a move over the 180th meridian carries its speed on', (
    tester,
  ) async {
    final (c, _) = await _pump(tester);
    for (final east in [179.8, 179.9, 180.0, -179.9]) {
      c.camera = VmapCamera(center: LatLng(0, east), zoom: 5);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
    }
    c.easeTo(c.camera.copyWith(zoom: 6)).ignore();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(c.camera.center.longitude, inExclusiveRange(-179.9, -175));
    c.stop();
  });

  testWidgets('a flight that only turns takes its time', (tester) async {
    final (c, _) = await _pump(tester);
    c.flyTo(c.camera.copyWith(bearing: 90, pitch: 40)).ignore();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(c.camera.bearing, inExclusiveRange(0, 80));
    await tester.pump(const Duration(milliseconds: 500));
    expect(c.camera.bearing, closeTo(90, 1e-6));
    expect(c.isMoving, isFalse);
  });

  testWidgets('another move, or a touch on the way, ends it', (tester) async {
    final (c, _) = await _pump(tester);
    final place = ValueNotifier(_start);
    var ended = 0;
    c.follow(place).then((_) => ended++).ignore();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    c.easeTo(const VmapCamera(center: LatLng(36, 44), zoom: 10)).ignore();
    await tester.pumpAndSettle();
    expect((ended, c.isFollowing), (1, false));
    expect(c.camera.zoom, 10);

    place.value = const LatLng(36.5, 44.5);
    c.follow(place).then((_) => ended++).ignore();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tapAt(const Offset(50, 50));
    await tester.pump(const Duration(milliseconds: 600));
    expect((ended, c.isFollowing), (2, false));
  });

  testWidgets('a long flight moves on in every frame, evenly', (tester) async {
    final (c, _) = await _pump(tester);
    c.camera = const VmapCamera(center: LatLng(40.7, -74), zoom: 15, pitch: 60);
    c
        .flyTo(
          const VmapCamera(center: LatLng(36.19, 44.01), zoom: 15, pitch: 50),
          duration: const Duration(seconds: 12),
        )
        .ignore();
    await tester.pump();
    var last = c.camera.pitch, before = 0.0;
    for (var i = 1; i < 1400; i++) {
      await tester.pump(const Duration(microseconds: 8333));
      final step = last - c.camera.pitch;
      expect(step, greaterThan(0), reason: 'frame $i');
      if (i > 60 && i < 1300) {
        expect(step / before, inInclusiveRange(0.9, 1.1), reason: 'frame $i');
      }
      (last, before) = (c.camera.pitch, step);
    }
    await tester.pumpAndSettle();
  });
}
