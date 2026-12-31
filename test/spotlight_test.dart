import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/camera/camera.dart';
import 'package:vmap/src/camera/view.dart';
import 'package:vmap/vmap.dart';

VmapSpotlight _spot(double bearing) => VmapSpotlight(
  point: const LatLng(40.7, -74),
  bearing: bearing,
  roof: const Color(0xFFFFFFFF),
  wall: const Color(0xFFFFFFFF),
);

void main() {
  test('the map is drawn again when the spotlight is another', () {
    final map = VmapController(
      const VmapCamera(center: LatLng(40.7, -74), zoom: 14),
    );
    addTearDown(map.dispose);
    var told = 0;
    map
      ..addListener(() => told++)
      ..spotlight = _spot(10);
    expect(told, 1);
    map.spotlight = _spot(10);
    expect(told, 1);
    map.spotlight = _spot(20);
    expect(told, 2);
    map.spotlight = null;
    expect(told, 3);
  });

  test('a frame keeps its spotlight on the globe and over raised ground', () {
    final spot = _spot(0);
    final frame = MapFrame(
      zoom: 14,
      origin: Offset.zero,
      size: const Size(400, 800),
      rotation: 0,
      devicePixelRatio: 1,
      view: MapView(
        centerX: 0.5,
        centerY: 0.5,
        zoom: 14,
        width: 400,
        height: 800,
      ),
      spotlight: spot,
    );
    expect(frame.mapViews((view) => view).spotlight, same(spot));
  });
}
