import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/vmap.dart';

import 'support/finger.dart';

const _empty = VmapStyle.json({
  'version': 8,
  'sources': <String, Object?>{},
  'layers': <Object?>[],
});

const _erbil = VmapCamera(center: LatLng(36.19, 44.01), zoom: 14);

Future<VmapController> _pump(
  WidgetTester tester, {
  VmapCamera camera = _erbil,
  VmapLimits limits = const VmapLimits(maxPitch: 85),
  VmapGestureOptions gestures = const VmapGestureOptions(),
  void Function(LatLng)? onTap,
  void Function(LatLng)? onLongPress,
  void Function(VmapCamera)? onCameraIdle,
  List<VmapMarker> markers = const [],
}) async {
  final controller = VmapController(camera);
  addTearDown(controller.dispose);
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: Vmap(
        key: UniqueKey(),
        controller: controller,
        style: _empty,
        limits: limits,
        gestures: gestures,
        rendering: const VmapRenderOptions(renderer: VmapRenderer.canvas),
        attribution: false,
        onTap: onTap,
        onLongPress: onLongPress,
        onCameraIdle: onCameraIdle,
        markers: markers,
      ),
    ),
  );
  await tester.pump();
  return controller;
}

void main() {
  testWidgets('two fast fingers going up tilt the map', (tester) async {
    final controller = await _pump(tester);
    final a = await tester.startGesture(const Offset(340, 400), pointer: 1);
    final b = await tester.startGesture(const Offset(460, 400), pointer: 2);
    for (var i = 0; i < 8; i++) {
      await a.moveBy(const Offset(0, -14));
      await b.moveBy(const Offset(0, -14));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await a.up();
    await b.up();
    await tester.pumpAndSettle();
    expect(controller.camera.pitch, greaterThan(20));
    expect(controller.camera.bearing, 0);
    expect(controller.camera.zoom, _erbil.zoom);
  });

  testWidgets('a fling on a tilted map goes one way and slows evenly', (
    tester,
  ) async {
    for (final pitch in [0.0, 45.0, 60.0, 80.0]) {
      for (final up in [true, false]) {
        final c = await _pump(tester, camera: _erbil.copyWith(pitch: pitch));
        final fingers = Fingers(tester);
        await fingers.fling(
          Offset(400, up ? 450 : 150),
          Offset(0, up ? -4000 : 4000),
        );
        var last = c.camera.center.latitude, step = double.infinity;
        for (var i = 0; i < 100; i++) {
          await fingers.frame();
          final now = c.camera.center.latitude;
          final moved = up ? last - now : now - last;
          expect(moved, greaterThanOrEqualTo(0), reason: '$pitch $up frame $i');
          if (i > 1) {
            expect(moved, lessThan(step * 1.01 + 1e-9), reason: '$pitch $up');
          }
          if (i > 0) step = moved;
          last = now;
        }
        expect(c.isMoving, isFalse);
      }
    }
  });

  testWidgets('a drag towards the horizon never stops or runs away', (
    tester,
  ) async {
    final c = await _pump(tester, camera: _erbil.copyWith(pitch: 80));
    final fingers = Fingers(tester);
    await fingers.down(1, const Offset(400, 300));
    await fingers.move(1, const Offset(400, 290));
    var last = c.camera.center.latitude;
    for (var y = 282.0; y > 20; y -= 8) {
      await fingers.move(1, Offset(400, y));
      await fingers.frame();
      final moved = last - c.camera.center.latitude;
      expect(moved, inExclusiveRange(0, 0.02), reason: 'at $y');
      last = c.camera.center.latitude;
    }
    await fingers.up(1);
  });

  testWidgets('zooming past the deepest zoom leaves the map in place', (
    tester,
  ) async {
    final c = await _pump(
      tester,
      camera: _erbil.copyWith(zoom: 18),
      limits: const VmapLimits(maxZoom: 18),
    );
    final fingers = Fingers(tester);
    await tester.tapAt(const Offset(200, 200));
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tapAt(const Offset(200, 200));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(c.camera.center.longitude, closeTo(44.01, 1e-9));
    await fingers.frame(1000);
    await fingers.down(1, const Offset(550, 300));
    await fingers.down(2, const Offset(650, 300));
    for (var i = 1; i <= 20; i++) {
      await fingers.move(1, Offset(550.0 - 5 * i, 300));
      await fingers.move(2, Offset(650.0 + 5 * i, 300));
      await fingers.frame();
    }
    expect(c.camera.zoom, 18);
    expect(c.camera.center.longitude, closeTo(44.01, 1e-6));
    await fingers.up(1);
    await fingers.up(2);
  });

  testWidgets('a pinch coasts about the place between its fingers', (
    tester,
  ) async {
    final c = await _pump(tester);
    final fingers = Fingers(tester);
    await fingers.down(1, const Offset(350, 300));
    await fingers.down(2, const Offset(450, 300));
    for (var i = 1; i <= 10; i++) {
      await fingers.frame();
      await fingers.move(1, Offset(350.0 - 10 * i, 300));
      await fingers.move(2, Offset(450.0 + 10 * i, 300));
    }
    await fingers.up(1);
    fingers.now += const Duration(milliseconds: 8);
    await fingers.up(2);
    final released = c.camera.zoom;
    await fingers.frame();
    await fingers.frame(3000);
    expect(c.camera.zoom, greaterThan(released + 0.2));
    expect(c.camera.center.longitude, closeTo(44.01, 1e-7));
    expect(c.camera.center.latitude, closeTo(36.19, 1e-7));
  });

  testWidgets('the camera rests after each way of letting go', (tester) async {
    var rests = 0;
    final c = await _pump(
      tester,
      onCameraIdle: (_) => rests++,
      markers: [VmapMarker(point: _erbil.center, name: 'Erbil', onTap: () {})],
    );
    final fingers = Fingers(tester);
    const middle = Offset(400, 300);

    c.flyTo(_erbil.copyWith(zoom: 10)).ignore();
    await fingers.frame();
    await fingers.frame(200);
    c.camera = _erbil;
    await fingers.frame(200);
    final before = rests;
    c.easeTo(_erbil.copyWith(bearing: 40)).ignore();
    await fingers.frame();
    await fingers.frame(100);
    expect(c.isMoving, isTrue);
    await fingers.down(1, middle);
    await fingers.frame();
    await fingers.up(1);
    await fingers.frame(1000);
    expect(c.isMoving, isFalse);
    expect(c.camera.bearing, inExclusiveRange(0, 40));
    expect(rests, before + 1, reason: 'a tap on a marker stops the map');

    const place = Offset(150, 150);
    await fingers.down(1, place);
    await fingers.frame();
    await fingers.up(1);
    await fingers.frame(60);
    await fingers.down(1, place);
    for (var i = 1; i <= 10; i++) {
      await fingers.frame();
      await fingers.move(1, place + Offset(0, 6.0 * i));
    }
    await fingers.frame(400);
    final zoomed = c.camera.zoom;
    expect(zoomed, greaterThan(_erbil.zoom));
    await fingers.up(1);
    await fingers.frame(1000);
    expect(c.camera.zoom, zoomed);
    expect(rests, before + 2, reason: 'a held double tap comes to rest');
  });

  testWidgets('a wheel notch on a map at rest eases over many frames', (
    tester,
  ) async {
    final c = await _pump(tester);
    final mouse = TestPointer(9, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(mouse.hover(const Offset(400, 300)));
    for (var notch = 0; notch < 2; notch++) {
      await tester.binding.delayed(const Duration(seconds: 3));
      final from = c.camera.zoom;
      await tester.sendEventToBinding(mouse.scroll(const Offset(0, -100)));
      var last = from, most = 0.0, frames = 0;
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        most = math.max(most, c.camera.zoom - last);
        if (c.camera.zoom > last + 1e-6) frames++;
        last = c.camera.zoom;
      }
      expect(frames, greaterThan(8));
      expect(most, lessThan((last - from) / 4));
    }
  });

  testWidgets('the wheel takes the map from a flight of the app', (
    tester,
  ) async {
    final c = await _pump(tester);
    final flight = c.flyTo(
      const VmapCamera(center: LatLng(48.85, 2.35), zoom: 12),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final mouse = TestPointer(9, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(mouse.hover(const Offset(400, 300)));
    await tester.sendEventToBinding(mouse.scroll(const Offset(0, -100)));
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 16));
    expect(c.isMoving, isFalse);
    expect(await flight, isFalse);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('the app takes the map from a turn of the wheel', (tester) async {
    const away = VmapCamera(center: LatLng(36.3, 44.2), zoom: 12);
    final moves = <String, void Function(VmapController)>{
      'a stop': (c) => c.stop(),
      'another zoom': (c) => c.camera = away,
      'another place': (c) => c.camera = away.copyWith(zoom: c.camera.zoom),
    };
    for (final MapEntry(key: name, value: move) in moves.entries) {
      var rests = 0;
      final controller = await _pump(tester, onCameraIdle: (_) => rests++);
      final mouse = TestPointer(1, PointerDeviceKind.mouse)
        ..hover(const Offset(600, 150));
      await tester.sendEventToBinding(mouse.scroll(const Offset(0, -300)));
      await tester.pump(const Duration(milliseconds: 48));
      await tester.pump(const Duration(milliseconds: 16));
      expect(controller.camera.zoom, greaterThan(_erbil.zoom), reason: name);
      expect(rests, 0, reason: name);
      move(controller);
      final told = controller.camera;
      expect(rests, 1, reason: name);
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(seconds: 1));
      expect(controller.camera, told, reason: name);
      expect(rests, 1, reason: name);
    }
  });

  testWidgets('the wheel zooms a map the app keeps on something moving', (
    tester,
  ) async {
    final controller = await _pump(tester);
    final mouse = TestPointer(1, PointerDeviceKind.mouse)
      ..hover(const Offset(400, 300));
    await tester.sendEventToBinding(mouse.scroll(const Offset(0, -300)));
    for (var i = 1; i <= 30; i++) {
      controller.camera = controller.camera.copyWith(
        center: LatLng(36.19 + i * 1e-5, 44.01),
      );
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pumpAndSettle();
    expect(controller.camera.zoom, greaterThan(_erbil.zoom + .3));
  });

  testWidgets('a slow tap is a tap, up to a long press', (tester) async {
    for (final hold in [100, 300, 450, 600]) {
      for (final listens in [true, false]) {
        var taps = 0, holds = 0;
        await _pump(
          tester,
          onTap: (_) => taps++,
          onLongPress: listens ? (_) => holds++ : null,
        );
        final fingers = Fingers(tester);
        await fingers.down(1, const Offset(300, 300));
        await fingers.frame(hold);
        await fingers.up(1);
        await fingers.frame(400);
        final long = listens && hold >= 500;
        expect((taps, holds), long ? (0, 1) : (1, 0), reason: '$hold $listens');
      }
    }
  });

  testWidgets('a touch that catches a fling is no tap, a later one is', (
    tester,
  ) async {
    var taps = 0;
    final c = await _pump(tester, onTap: (_) => taps++);
    final fingers = Fingers(tester);
    await fingers.fling(const Offset(400, 300), const Offset(-2000, 0));
    await fingers.frame();
    await fingers.frame(80);
    await fingers.down(1, const Offset(300, 300));
    expect(c.isMoving, isFalse);
    await fingers.frame(50);
    await fingers.up(1);
    expect(taps, 0);
    await fingers.frame(1000);
    await fingers.fling(const Offset(400, 300), const Offset(-2000, 0));
    await fingers.frame();
    await fingers.frame(1200);
    expect(c.isMoving, isTrue);
    await fingers.down(1, const Offset(300, 300));
    await fingers.frame(50);
    await fingers.up(1);
    expect(taps, 1);
  });

  testWidgets('a drag the system takes away stops there', (tester) async {
    final c = await _pump(tester);
    final fingers = Fingers(tester);
    await fingers.down(1, const Offset(300, 300));
    for (var i = 1; i < 8; i++) {
      await fingers.frame(8);
      await fingers.move(1, Offset(300.0 + 20 * i, 300));
    }
    await fingers.cancel(1);
    expect(c.isMoving, isFalse);
  });

  testWidgets('a mouse drags after 3 pixels, a finger after 8', (tester) async {
    for (final (kind, slop) in [
      (PointerDeviceKind.mouse, 3),
      (PointerDeviceKind.touch, 8),
    ]) {
      final c = await _pump(tester);
      final held = c.toLatLng(const Offset(300, 300))!;
      final fingers = Fingers(tester);
      await fingers.down(1, const Offset(300, 300), kind: kind);
      for (var i = 1; i < 14; i++) {
        await fingers.move(1, Offset(300.0 + i, 300));
        await fingers.frame();
        expect(c.toScreen(held)!.dx, closeTo(i > slop ? 300 + i : 300, 1e-3));
      }
      await fingers.up(1);
    }
  });

  testWidgets('quick key presses go as far as slow ones', (tester) async {
    final c = await _pump(tester);
    await tester.tapAt(const Offset(300, 300));
    await tester.pump(const Duration(seconds: 1));
    for (var i = 0; i < 3; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.equal);
      await tester.pump(const Duration(milliseconds: 80));
    }
    await tester.pump(const Duration(seconds: 1));
    expect(c.camera.zoom, closeTo(17, 1e-6));
  });

  testWidgets('with no gestures a touch leaves a flight alone', (tester) async {
    final c = await _pump(tester, gestures: VmapGestureOptions.none);
    c.flyTo(_erbil.copyWith(zoom: 10)).ignore();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tapAt(const Offset(300, 300));
    expect(c.isMoving, isTrue);
    await tester.pump(const Duration(seconds: 10));
    await tester.pump(const Duration(seconds: 1));
    expect(c.camera.zoom, 10);
  });
}
