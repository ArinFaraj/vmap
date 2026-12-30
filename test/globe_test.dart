import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/camera/globe.dart';
import 'package:vmap/src/camera/mercator.dart' as mercator;
import 'package:vmap/src/camera/view.dart';
import 'package:vmap/src/labels/label_rules.dart';

MapView _view({
  double lng = 0,
  double lat = 0,
  double zoom = 1,
  double bearing = 0,
  double pitch = 0,
}) => MapView(
  centerX: mercator.worldX(lng),
  centerY: mercator.worldY(lat),
  zoom: zoom,
  width: 512,
  height: 512,
  bearing: bearing,
  pitch: pitch,
);

void main() {
  test('the centre lands on the middle of the screen and faces the camera', () {
    for (final v in [
      _view(),
      _view(lng: 40, lat: 30, bearing: 20, pitch: 30),
      _view(lng: -120, lat: -60, zoom: 3),
    ]) {
      final globe = Globe(v)..projectTo(v.centerX, v.centerY);
      expect(globe.outX, closeTo(256, 1e-6));
      expect(globe.outY, closeTo(256, 1e-6));
      expect(globe.outFaces, isTrue);
    }
  });

  test('at zoom 1 the sphere is as wide on screen as MapLibre draws it', () {
    final globe = Globe(_view());
    expect(globe.radius, closeTo(1024 / (2 * math.pi), 1e-9));
    globe.projectSphere(1, 0, 0);
    final d = 0.5 / math.tan(MapView.defaultFov / 2) * 512;
    expect(
      globe.outX,
      closeTo(256 + globe.radius * d / (d + globe.radius), 1e-6),
    );
    expect(globe.outFaces, isFalse);
  });

  test('the far side faces away', () {
    final globe = Globe(_view(lng: 30));
    final (x, y, z) = Globe.surface(mercator.worldX(-150), 0.5);
    expect(globe.faces(x, y, z), isFalse);
  });

  test('north is up and east is right without bearing', () {
    final globe = Globe(_view(zoom: 2))
      ..projectTo(mercator.worldX(10), mercator.worldY(0));
    expect(globe.outX, greaterThan(256));
    globe.projectTo(0.5, mercator.worldY(10));
    expect(globe.outY, lessThan(256));
  });

  test('unproject undoes project', () {
    final v = _view(lng: 20, lat: 40, zoom: 2, bearing: 30, pitch: 40);
    final globe = Globe(v);
    final mx = mercator.worldX(25), my = mercator.worldY(35);
    globe.projectTo(mx, my);
    final back = globe.unproject(globe.outX, globe.outY)!;
    expect(back.x, closeTo(mx, 1e-9));
    expect(back.y, closeTo(my, 1e-9));
    expect(globe.unproject(0, 0), isNull);
  });

  test('a flat view keeps the scale of the flat map at its centre', () {
    final v = _view(zoom: 5, lat: 45);
    final globe = Globe(v);
    const step = 1e-6;
    globe.projectTo(v.centerX + step, v.centerY);
    final dx = globe.outX - 256;
    expect(dx, closeTo(step * v.worldSize, 1e-3 * step * v.worldSize));
  });

  test('a place turns away from the camera towards the edge of the globe', () {
    final v = _view();
    final globe = Globe(v);
    final facing = [
      for (final turn in [0.0, 0.1, 0.2, 0.4])
        globe.facing(v.centerX + turn, v.centerY),
    ];
    for (var i = 1; i < facing.length; i++) {
      expect(facing[i], lessThan(facing[i - 1]));
    }
    expect(facing.first, closeTo(1, 1e-9));
    expect(facing.last, lessThan(0));
    expect(LabelRules.mapLibre.leastFacing, 0);
  });

  test('a place on the screen of a near globe is seen squarely', () {
    final v = _view(zoom: 4.6);
    final globe = Globe(v);
    for (final (x, y) in [(-1, -1), (1, -1), (-1, 1), (1, 1), (0, 0)]) {
      expect(
        globe.facing(
          v.centerX + x * v.width / 2 / v.worldSize,
          v.centerY + y * v.height / 2 / v.worldSize,
        ),
        greaterThan(LabelRules.vmap.leastFacing),
      );
    }
  });

  test('cover holds every tile a turned view shows and few beside it', () {
    final random = math.Random(1);
    var taken = 0, shown = 0;
    for (var n = 0; n < 300; n++) {
      final latitude = random.nextDouble() * 160 - 80;
      final globe = Globe(
        MapView(
          centerX: random.nextDouble(),
          centerY: mercator.worldY(latitude),
          zoom: 1 + random.nextDouble() * 13,
          width: 400 + random.nextDouble() * 1200,
          height: 400 + random.nextDouble() * 1200,
          pitch: random.nextDouble() * 85,
          bearing: random.nextDouble() * 360,
          roll: n.isEven ? 0 : random.nextDouble() * 90,
          latitude: latitude,
          globeness: 1,
        ),
      );
      final tiles = globe.cover(maxZoom: const [14, 14, 3, 1, 0][n % 5]);
      final seen = <CoverTile>{};
      const steps = 60;
      for (var i = 0; i <= steps * steps; i++) {
        final at = globe.unproject(
          globe.view.width * (i % steps) / (steps - 1),
          globe.view.height * (i ~/ steps) / steps,
        );
        if (at == null || at.y <= 0 || at.y >= 1) continue;
        final under = tiles.where(
          (t) =>
              (at.x * (1 << t.z)).floor() == t.x % (1 << t.z) &&
              (at.y * (1 << t.z)).floor() == t.y,
        );
        expect(under, hasLength(1), reason: 'view $n at $at');
        seen.add(under.single);
      }
      if (globe.view.zoom < 7 || n % 5 > 1) continue;
      taken += tiles.length;
      shown += seen.length;
    }
    expect(taken, lessThan(shown * 1.25));
  });

  test('nor does it miss one on the way from the globe to the flat map', () {
    final random = math.Random(2);
    var checked = 0;
    for (var n = 0; n < 300; n++) {
      final view = MapView(
        centerX: random.nextDouble(),
        centerY: 0.15 + 0.7 * random.nextDouble(),
        zoom: 5 + random.nextDouble() * 9,
        width: 400 + random.nextDouble() * 1200,
        height: 400 + random.nextDouble() * 1200,
        pitch: random.nextDouble() * 80,
        bearing: random.nextDouble() * 360,
      ).withGlobe(random.nextDouble(), ownEdge: n.isOdd);
      final plane = view.globe!.plane;
      final tiles = view.cover(maxZoom: 14);
      for (var i = 0; i < 1000; i++) {
        final turn = random.nextDouble() * 2 * math.pi;
        final far = math.exp(random.nextDouble() * 8) / view.worldSize;
        final x = view.centerX + far * math.cos(turn);
        final y = view.centerY + far * math.sin(turn);
        if (y <= 0 || y >= 1 || far > 0.4) continue;
        view.projectAt(x * view.worldSize, y * view.worldSize, 0);
        final MapView(:outX, :outY, :outDepth, :width, :height) = view;
        if (outDepth <= 0 || outX < 0 || outX > width) continue;
        if (outY < 0 || outY > height) continue;
        final (sx, sy, sz) = Globe.surface(x, y);
        if (n.isOdd &&
            plane[0] * sx + plane[1] * sy + plane[2] * sz + plane[3] < 0) {
          continue;
        }
        checked++;
        expect(
          tiles.where(
            (t) =>
                ((x - x.floor()) * (1 << t.z)).floor() == t.x % (1 << t.z) &&
                (y * (1 << t.z)).floor() == t.y,
          ),
          hasLength(1),
          reason: 'view $n, ${view.globeness} of a globe, at $x, $y',
        );
      }
    }
    expect(checked, greaterThan(50000));
  });

  test('cover takes the visible hemisphere at the view zoom', () {
    final tiles = Globe(_view()).cover(maxZoom: 14);
    expect(tiles.every((t) => t.z == 1), isTrue);
    expect(tiles, hasLength(4));
    final far = Globe(_view(zoom: 3, pitch: 60)).cover(maxZoom: 14);
    expect(far.first.z, 3);
    expect(far.any((t) => t.z < 3), isTrue);
  });

  test('zoomed out, the centre reaches the pole only while the cap fits', () {
    MapView atPole(double zoom) => MapView(
      centerX: 0.5,
      centerY: 0,
      zoom: zoom,
      width: 512,
      height: 512,
      latitude: 90,
    );
    final out = Globe(atPole(-0.5))..projectSphere(0, 1, 0);
    expect(out.outX, closeTo(256, 1e-6));
    expect(out.outY, closeTo(256, 1e-6));
    expect(
      Globe.maxLatitude(atPole(4).worldSize, 512, 512),
      mercator.maxLatitude,
    );
    final near = Globe(atPole(4))..projectSphere(0, 1, 0);
    expect(near.outY, lessThan(200));
  });
}
