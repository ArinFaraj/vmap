import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:vmap/moving.dart';
import 'package:vmap/src/camera/mercator.dart';
import 'package:vmap/src/moving/places.dart';
import 'package:vmap/src/moving/route_line.dart';
import 'package:vmap/src/moving/things.dart';

double _xOf(List<double> packed, [int at = 0]) =>
    (packed[at] + packed[at + 2] % 8192 - Places.cells) / Places.cells;
double _yOf(List<double> packed, [int at = 0]) =>
    (packed[at + 1] + packed[at + 2] ~/ 8192) / Places.cells;

void main() {
  test('a packed place is exact to two millimetres', () {
    final random = math.Random(4);
    final things = Things();
    for (var i = 0; i < 1000; i++) {
      final x = random.nextDouble() * 2 - 0.5, y = random.nextDouble();
      things
        ..clear()
        ..add(x, y);
      const world = 40075016.0;
      expect((_xOf(things.records) - x).abs() * world, lessThan(0.002));
      expect((_yOf(things.records) - y).abs() * world, lessThan(0.002));
    }
    things.add(1, 1);
    expect(_yOf(things.records, Things.floats), 1);
  });

  group('a route', () {
    const path = [
      LatLng(36.19, 44.0),
      LatLng(36.19, 44.01),
      LatLng(36.2, 44.01),
    ];
    final route = VmapRoute(path: path);

    test('knows its length and what lies along it', () {
      expect(route.length, closeTo(897.4 + 1111.9, 1));
      expect(route.placeAt(0), path.first);
      expect(route.placeAt(route.length + 5).latitude, closeTo(36.2, 1e-9));
      final corner = route.placeAt(897.4);
      expect(corner.latitude, closeTo(36.19, 1e-5));
      expect(corner.longitude, closeTo(44.01, 1e-5));
      expect(route.headingAt(100), closeTo(90, 1e-6));
      expect(route.headingAt(1500), closeTo(0, 1e-6));
    });

    test('finds its point nearest a place, within a stretch if asked', () {
      const beside = LatLng(36.195, 44.0101);
      expect(route.nearest(beside), closeTo(897.4 + 556, 1));
      expect(route.nearest(beside, to: 500), closeTo(500, 1e-6));
      expect(route.nearest(const LatLng(30, 44)), closeTo(0, 1e-6));
    });

    test('takes the short way over the edge of the world', () {
      final over = VmapRoute(path: const [LatLng(0, 179.5), LatLng(0, -179.5)]);
      expect(over.length, closeTo(111195, 1));
      expect(
        over.placeAt(over.length * 0.75).longitude,
        closeTo(-179.75, 1e-9),
      );
      expect(over.nearest(const LatLng(0, -179.75)), closeTo(83396, 1));
      expect(over.nearest(const LatLng(0, 179.75)), closeTo(27799, 1));
    });

    test('without a path, or with one place, has no length', () {
      expect(VmapRoute().length, 0);
      expect(() => VmapRoute().placeAt(0), throwsStateError);
      final one = VmapRoute(path: [path.first, path.first]);
      expect(one.length, 0);
      expect(one.placeAt(3), path.first);
      expect(one.headingAt(3), 0);
      expect(one.nearest(path.last), 0);
    });

    test('is cut into pieces the globe can bend', () {
      final line = RouteLine(const [LatLng(0, -90), LatLng(0, 90)]);
      expect(line.points, 129);
      expect(line.along[64], closeTo(line.length / 2, 1));
    });

    test('gives every segment the colour of the last part over it', () {
      final line = RouteLine(path, const [
        (from: 200, to: 1000, color: 7),
        (from: 950, to: 5000, color: 9),
      ]);
      expect(line.along[1], 200);
      expect(line.along[3], 950);
      expect(line.color, [-1, 7, 7, 9, 9, 9]);
    });

    test('left out points stay near the line that is left', () {
      final random = math.Random(1);
      var lat = 36.0, lng = 44.0, turn = 0.0;
      final line = RouteLine([
        for (var i = 0; i < 20000; i++)
          () {
            turn += (random.nextDouble() - 0.5) * 0.6;
            if (i % 977 == 0) turn += math.pi;
            return LatLng(
              lat += math.cos(turn) * 1e-4,
              lng += math.sin(turn) * 1e-4,
            );
          }(),
      ]);
      const off = 0.25 / (512 * 4096);
      final kept = line.simplified(off);
      expect(kept.first, 0);
      expect(kept.last, line.points - 1);
      expect(kept.length, lessThan(line.points ~/ 5));
      var worst = 0.0;
      for (var k = 0; k + 1 < kept.length; k++) {
        final a = kept[k], b = kept[k + 1];
        expect(b, greaterThan(a));
        final dx = line.x[b] - line.x[a], dy = line.y[b] - line.y[a];
        final size = dx * dx + dy * dy;
        for (var i = a + 1; i < b; i++) {
          final px = line.x[i] - line.x[a], py = line.y[i] - line.y[a];
          final t = size == 0
              ? 0.0
              : ((px * dx + py * dy) / size).clamp(0.0, 1.0);
          final ox = px - dx * t, oy = py - dy * t;
          worst = math.max(worst, math.sqrt(ox * ox + oy * oy));
        }
      }
      expect(worst, lessThanOrEqualTo(off * 2.001));
    });

    test('records leave out the runs off the screen', () {
      final line = RouteLine([
        for (var i = 0; i < 1000; i++) LatLng(0, i / 1000),
      ]);
      final records = RouteRecords(line);
      expect(records.segments, 999);
      expect(records.data.length, 1002 * RouteRecords.floats);
      final x = worldX(0.5);
      expect(records.within(x, 0.4, x, 0.6), [(384, 512)]);
      expect(records.within(0, 0, 1, 1), [(0, 999)]);
      expect(records.within(0, 0, 0.1, 1), isEmpty);
      expect(records.alongAt(384, end: false), line.along[384]);
      expect(records.alongAt(512, end: true), line.along[512]);
      expect(records.alongAt(999, end: true), line.length);
    });
  });

  group('moving things', () {
    test('glide, and go on from where they are when told again', () {
      final things = Things();
      final i = things.add(0.5, 0.5);
      things
        ..settle(10)
        ..send(i, 0.6, 0.5, 90, 2);
      expect(things.xOf(i), 0.5);
      expect(things.moving, isTrue);
      things
        ..settle(11)
        ..settle(12);
      expect(things.xOf(i), closeTo(0.55, 1e-12));
      expect(things.headingOf(i), closeTo(45, 0.1));
      things
        ..send(i, 0.55, 0.7, null, 1)
        ..settle(12.5);
      expect(things.xOf(i), closeTo(0.55, 1e-12));
      expect(things.yOf(i), 0.5);
      things.settle(14);
      expect(things.yOf(i), 0.7);
      expect(things.headingOf(i), closeTo(90, 0.1));
      expect(things.moving, isFalse);
    });

    test('are known to rest where a long way was cut short', () {
      final things = Things();
      final i = things.add(0.5, 0.5);
      things
        ..send(i, 0.6, 0.5, null, 3600)
        ..settle(1);
      expect(things.goesOver(null), isTrue);
      things
        ..send(i, 0.6, 0.5, null, 0)
        ..settle(2);
      expect(things.goesOver(null), isFalse);
    });

    test('turn the short way round and cross the edge of the world', () {
      final things = Things();
      final i = things.add(0.999, 0.5);
      things
        ..send(i, null, null, 350, 0)
        ..settle(0)
        ..send(i, 0.001, 0.5, 10, 1)
        ..settle(0)
        ..settle(0.5);
      expect(things.xOf(i), closeTo(1, 1e-9));
      expect(things.crossed, isTrue);
      expect(
        things.headingOf(i) % 360,
        anyOf(closeTo(0, .2), closeTo(360, .2)),
      );
      things
        ..send(i, 0.002, 0.5, null, 1)
        ..settle(1)
        ..settle(5);
      expect(things.xOf(i) % 1, closeTo(0.002, 1e-9));
    });

    test('keep their times exact for as long as the map is there', () {
      final things = Things();
      final i = things.add(0.1, 0.1);
      things
        ..settle(100000)
        ..send(i, 0.2, 0.1, null, 4)
        ..settle(100001)
        ..settle(102000)
        ..settle(102001);
      expect(things.records[8], lessThanOrEqualTo(0));
      expect(things.seconds, lessThan(1024));
      expect(things.xOf(i), 0.2);
    });

    test('are found by id after others left', () {
      final fleet = VmapFleet<int>();
      for (var i = 0; i < 100; i++) {
        fleet.move(i, LatLng(i / 2, i / 2), heading: i * 3);
      }
      for (var i = 0; i < 100; i += 3) {
        expect(fleet.remove(i), isTrue);
      }
      expect(fleet.remove(0), isFalse);
      expect(fleet.length, 66);
      for (final id in fleet.ids) {
        expect(fleet.placeOf(id)!.latitude, closeTo(id / 2, 1e-9));
        expect(fleet.headingOf(id), closeTo(id * 3 % 360, 0.1));
      }
      expect(fleet.placeOf(0), isNull);
      fleet.clear();
      expect(fleet.length, 0);
      expect(fleet.placeOf(1), isNull);
    });

    test('keep their heading when a source has none to give', () {
      final fleet = VmapFleet<int>()
        ..move(1, const LatLng(1, 1), heading: 90)
        ..move(1, const LatLng(1, 1), heading: double.nan);
      expect(fleet.headingOf(1), 90);
    });

    test('ask for one frame however many are told to move', () {
      final fleet = VmapFleet<int>();
      var asked = 0;
      fleet.repaint!.addListener(() => asked++);
      for (var i = 0; i < 1000; i++) {
        fleet.move(i, const LatLng(1, 1));
      }
      expect(asked, 1);
    });

    test('refuse a picture they do not have', () {
      final fleet = VmapFleet<int>();
      expect(
        () => fleet.move(1, const LatLng(1, 1), icon: 1),
        throwsRangeError,
      );
      expect(fleet.length, 0);
      expect(() => VmapFleet<int>(icons: const []), throwsArgumentError);
    });
  });
}
