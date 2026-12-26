import 'package:flutter/animation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/camera/grip.dart';
import 'package:vmap/src/camera/ground.dart';
import 'package:vmap/src/camera/map_camera.dart';
import 'package:vmap/src/widget/motion_ticker.dart';
import 'package:vmap/src/widget/vmap_controller.dart';
import 'package:vmap/vmap.dart';

const _erbil = VmapCamera(center: LatLng(36.1912, 44.0092), zoom: 15);
const _sulaymaniyah = VmapCamera(
  center: LatLng(35.5613, 45.4374),
  zoom: 14,
  pitch: 50,
  bearing: 40,
);

final _grip = CameraGrip((camera) => GroundView(camera.view(1080, 2200)));

void main() {
  test('a flight starts and ends where asked', () {
    final path = FlyPath(_erbil, _sulaymaniyah, width: 1080, height: 2200);
    expect(path.at(0).center.latitude, closeTo(_erbil.center.latitude, 1e-9));
    expect(path.at(1), _sulaymaniyah);
  });

  test('a long flight rises above both ends on the way', () {
    final path = FlyPath(_erbil, _sulaymaniyah, width: 1080, height: 2200);
    expect(path.at(0.5).zoom, lessThan(12));
    expect(path.duration, greaterThan(const Duration(seconds: 2)));
  });

  test('a flight that only zooms stays put and is short', () {
    final path = FlyPath(
      _erbil,
      _erbil.copyWith(zoom: 17),
      width: 1080,
      height: 2200,
    );
    expect(path.at(0.5).center.latitude, closeTo(_erbil.center.latitude, 1e-9));
    expect(path.at(0.5).zoom, closeTo(16, 1e-6));
    expect(path.duration, lessThan(const Duration(seconds: 1)));
  });

  test('a flight to where the camera already is takes no time', () {
    expect(
      FlyPath(_erbil, _erbil, width: 400, height: 800).duration,
      Duration.zero,
    );
  });

  test('one step from the globe to the flat map keeps the place held', () {
    GroundView see(VmapCamera camera) {
      final view = camera.view(700, 450);
      final amount = (6 - camera.zoom).clamp(0.0, 1.0);
      return GroundView(amount == 0 ? view : view.withGlobe(amount));
    }

    const about = Offset(420, 180);
    for (final longitude in [44.0, 179.9, -179.9]) {
      for (final zoom in [4.5, 5.9]) {
        for (final pitch in [0.0, 40.0]) {
          final from = VmapCamera(
            center: LatLng(36.2, longitude),
            zoom: zoom,
            pitch: pitch,
          );
          final place = see(from).toGround(about)!;
          final to = CameraGrip(see)
              .zoomAbout(from, about, zoom: 6.5, turn: 12);
          final then = see(to).toGround(about)!;
          final across = then.x - place.x;
          expect(across - across.roundToDouble(), closeTo(0, 1e-6));
          expect(then.y, closeTo(place.y, 1e-6));
          expect(to.zoom, 6.5);
        }
      }
    }
  });

  test('zooming and turning about a point keeps the ground under it', () {
    for (final pitch in [0.0, 55.0]) {
      final from = _erbil.copyWith(pitch: pitch, bearing: 20);
      final view = from.view(1080, 2200);
      final to = _grip.zoomAbout(
        from,
        const Offset(120, 300),
        zoom: 16.3,
        turn: 25,
      );
      final a = view.unproject(120, 300)!;
      final toView = to.view(1080, 2200);
      final b = toView.unproject(120, 300)!;
      expect(b.x / toView.worldSize, closeTo(a.x / view.worldSize, 1e-12));
      expect(b.y / toView.worldSize, closeTo(a.y / view.worldSize, 1e-12));
      expect(to.bearing, closeTo(45, 1e-9));
    }
  });

  test('dragging moves the ground with the finger, tilted too', () {
    final from = _erbil.copyWith(pitch: 45);
    final view = from.view(1080, 2200);
    final to = _grip.drag(
      from,
      const Offset(540, 1500),
      const Offset(700, 900),
    );
    final a = view.unproject(540, 1500)!;
    final toView = to.view(1080, 2200);
    final b = toView.unproject(700, 900)!;
    expect(b.x, closeTo(a.x, 1e-6));
    expect(b.y, closeTo(a.y, 1e-6));
  });

  test('a flat map zoomed out past the world zooms in to fill the screen', () {
    const far = VmapCamera(center: LatLng(30, 10), zoom: -2);
    final kept = far.constrained(512);
    expect(kept.zoom, closeTo(0, 1e-9));
    expect(kept.center.latitude, 0);
    expect(kept.center.longitude, 10);
  });

  test('a flat map is moved back from past the poles', () {
    const north = VmapCamera(center: LatLng(84, 0), zoom: 1);
    final kept = north.constrained(512);
    expect(kept.zoom, 1);
    expect(kept.worldY * 1024, closeTo(256, 1e-6));
  });

  test('a camera inside the world is kept as it is', () {
    const inside = VmapCamera(center: LatLng(36, 44), zoom: 5);
    expect(inside.constrained(800), same(inside));
  });

  test('a flight turns its roll on the way, not at the end', () {
    final path = FlyPath(
      _erbil,
      _sulaymaniyah.copyWith(roll: 20),
      width: 1080,
      height: 2200,
    );
    expect(path.at(0.5).roll, closeTo(10, 1e-9));
  });

  test('easing keeps the padding, roll and lens it is asked for', () async {
    final controller = VmapController(
      _erbil.copyWith(padding: const EdgeInsets.only(bottom: 300)),
    );
    final to = _sulaymaniyah.copyWith(
      padding: const EdgeInsets.only(bottom: 200, left: 40),
      roll: 12,
      fieldOfView: 50,
    );
    await controller.easeTo(to);
    expect(controller.camera.padding, to.padding);
    expect(controller.camera.roll, closeTo(12, 1e-9));
    expect(controller.camera.fieldOfView, closeTo(50, 1e-9));
  });

  const fiji = VmapCamera(center: LatLng(-17.7, 178), zoom: 6);
  const samoa = VmapCamera(center: LatLng(-13.8, -172), zoom: 6);

  test('a flight takes the short way over the antimeridian', () {
    for (final (from, to) in [(fiji, samoa), (samoa, fiji)]) {
      final path = FlyPath(from, to, width: 800, height: 600);
      for (final t in [0.25, 0.5, 0.75]) {
        expect(path.at(t).center.longitude.abs(), greaterThan(170));
      }
      expect(path.at(1), to);
    }
  });

  testWidgets('easing takes the short way over the antimeridian', (
    tester,
  ) async {
    final controller = VmapController(fiji);
    final ticker = MotionTicker(tester, controller.tick);
    addTearDown(ticker.dispose);
    controller
      ..attach(
        ticker: ticker,
        limits: const VmapLimits(),
        animates: true,
        engine: null,
      )
      ..layout(const Size(800, 600), flat: false);
    final done = controller.easeTo(
      samoa,
      duration: const Duration(seconds: 1),
      curve: Curves.linear,
    );
    controller.tick(const Duration(milliseconds: 500));
    expect(controller.camera.center.longitude, closeTo(-177, 1e-6));
    controller.tick(const Duration(seconds: 1));
    await done;
    expect(controller.camera.center.longitude, closeTo(-172, 1e-9));
  });
}
