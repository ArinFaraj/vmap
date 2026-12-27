import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:vmap/vmap.dart';
import 'package:vmap_scene/vmap_scene.dart';

/// Cars in a street of Paris: the houses before them hide them, and they hide
/// the ones behind.
void main() => runApp(const MaterialApp(home: CarsPage()));

/// How far a car rolls in one turn of its wheels, in metres.
const _turn = 2 * math.pi * 0.33;

const _from = LatLng(48.863215, 2.333749), _to = LatLng(48.861985, 2.337851);

class CarsPage extends StatefulWidget {
  const CarsPage({super.key});

  @override
  State<CarsPage> createState() => _CarsPageState();
}

class _CarsPageState extends State<CarsPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _drive;
  final _cars = VmapModelLayer(VmapModel.asset('assets/car.glb'));
  bool _night = false;

  @override
  void initState() {
    super.initState();
    _drive =
        AnimationController(vsync: this, duration: const Duration(seconds: 40))
          ..addListener(_move)
          ..repeat();
  }

  void _move() => _cars.places = [
    for (var i = 0; i < 12; i++) _car((_drive.value + i / 12) % 1, i),
  ];

  VmapModelPlace _car(double t, int i) {
    const degree = 111320;
    final north = (_to.latitude - _from.latitude) * degree;
    final east =
        (_to.longitude - _from.longitude) *
        degree *
        math.cos(48.86 * math.pi / 180);
    final metres = math.sqrt(north * north + east * east) * t;
    return VmapModelPlace(
      LatLng(
        _from.latitude + (_to.latitude - _from.latitude) * t,
        _from.longitude + (_to.longitude - _from.longitude) * t,
      ),
      heading: math.atan2(east, north) * 180 / math.pi,
      animation: VmapModelAnimation.at(metres / _turn),
    );
  }

  @override
  void dispose() {
    _drive.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Vmap(
      style: VmapStyle.builtIn(
        palette: _night ? VmapPalette.dark : VmapPalette.light,
      ),
      initialCamera: const VmapCamera(
        center: LatLng(48.8627, 2.3358),
        zoom: 18,
        pitch: 60,
        bearing: 20,
      ),
      customLayers: [_cars],
      onError: (error) => debugPrint('$error'),
    ),
    floatingActionButton: FloatingActionButton(
      onPressed: () => setState(() => _night = !_night),
      child: Icon(_night ? Icons.light_mode : Icons.dark_mode),
    ),
  );
}
