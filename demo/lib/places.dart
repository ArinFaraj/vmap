import 'package:material_ui/material_ui.dart';
import 'package:vmap/vmap.dart';

import 'quakes.dart';

class Place {
  const Place({
    required this.id,
    required this.name,
    required this.icon,
    required this.title,
    required this.line,
    required this.camera,
    this.wide = 0,
    this.turn = 0,
    this.hills = false,
    this.quakes = Quakes.none,
  });

  final String id, name, title, line;
  final IconData icon;
  final VmapCamera camera;

  /// Zoom levels a wide window adds.
  final double wide;

  /// Degrees the camera turns after it arrives.
  final double turn;
  final bool hills;
  final Quakes quakes;

  VmapCamera cameraIn(Size size, EdgeInsets padding) => camera.copyWith(
    zoom: camera.zoom + (size.width >= wideFrom ? wide : 0),
    padding: padding,
  );
}

const wideFrom = 720.0;

const places = [
  Place(
    id: 'newyork',
    name: 'New York',
    icon: Icons.location_city_rounded,
    title: 'A city that stands up',
    line: '3D buildings in light and shadow.',
    camera: VmapCamera(
      center: LatLng(40.7069, -74.0113),
      zoom: 15.1,
      pitch: 64,
      bearing: 28,
    ),
    wide: 0.4,
    turn: 24,
  ),
  Place(
    id: 'erbil',
    name: 'Erbil',
    icon: Icons.fort_rounded,
    title: 'Every script, written right',
    line: 'Kurdish and Arabic names around the citadel.',
    camera: VmapCamera(
      center: LatLng(36.1912, 44.0092),
      zoom: 15.5,
      pitch: 55,
      bearing: -20,
    ),
    wide: 0.5,
    turn: 20,
  ),
  Place(
    id: 'matterhorn',
    name: 'Matterhorn',
    icon: Icons.landscape_rounded,
    title: 'Mountains with height',
    line: 'The map laid over real ground, shaded by the sun.',
    camera: VmapCamera(
      center: LatLng(45.9763, 7.6586),
      zoom: 12.1,
      pitch: 62,
      bearing: 222,
    ),
    wide: 0.4,
    turn: 20,
    hills: true,
  ),
  Place(
    id: 'world',
    name: 'World',
    icon: Icons.public_rounded,
    title: 'One map, down to the street',
    line: 'A globe from afar, flat up close. Pinch in anywhere.',
    camera: VmapCamera(center: LatLng(24, 36), zoom: 1.25),
    wide: 0.8,
  ),
  Place(
    id: 'quakes',
    name: 'Earthquakes',
    icon: Icons.graphic_eq_rounded,
    title: 'Your data on top',
    line: 'Six thousand earthquakes, drawn as heat.',
    camera: VmapCamera(center: LatLng(40, -135), zoom: 1.3),
    wide: 0.9,
    quakes: Quakes.heat,
  ),
];
