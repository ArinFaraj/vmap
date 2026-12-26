# Routes and moving things

A car drives along a route in Erbil and the camera stays on it. What it has
passed turns grey, slow traffic is red, and where a building stands before the
route it shows through faintly.

```dart
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:vmap/moving.dart';
import 'package:vmap/vmap.dart';

void main() => runApp(const MaterialApp(home: DrivePage()));

const _path = [
  LatLng(36.1930, 44.0053),
  LatLng(36.1921, 44.0061),
  LatLng(36.1908, 44.0064),
  LatLng(36.1890, 44.0087),
  LatLng(36.1872, 44.0101),
];

class DrivePage extends StatefulWidget {
  const DrivePage({super.key});

  @override
  State<DrivePage> createState() => _DrivePageState();
}

class _DrivePageState extends State<DrivePage>
    with SingleTickerProviderStateMixin {
  final _route = VmapRoute(
    path: _path,
    parts: const [VmapRoutePart(500, 750, Color(0xFFE2543B))],
  );
  final _cars = VmapFleet<String>();
  final _place = ValueNotifier(_path.first);
  late final _controller = VmapController(
    VmapCamera(center: _place.value, zoom: 16.5, pitch: 50),
  );
  late final _clock = createTicker(_drive);

  @override
  void initState() {
    super.initState();
    unawaited(_clock.start());
    unawaited(_controller.follow(_place));
  }

  void _drive(Duration time) {
    final metres = time.inMicroseconds / 1e6 * 12 % _route.length;
    _route.progress = metres;
    _place.value = _route.placeAt(metres);
    _cars.move('mine', _place.value, heading: _route.headingAt(metres));
  }

  @override
  void dispose() {
    _clock.dispose();
    _controller.dispose();
    _place.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Vmap(controller: _controller, customLayers: [_route, _cars]),
  );
}
```

- Make the layers once and keep them, as here in the state. They draw in the
  order of the list, over the buildings and under the names.
- Both need Flutter GPU, as set up in
  [Show a map](show-a-map.md#2-switch-flutter-gpu-on). The canvas renderer
  draws the map without them. For a line there too, or one that takes taps, see
  [Lines and areas](lines-and-areas.md).

## A route

```dart
final route = VmapRoute(
  path: places,
  look: const VmapRouteLook(
    color: Colors.teal,
    borderColor: Colors.black,
    passedColor: Colors.transparent,
    passedBorderColor: Colors.transparent,
  ),
);
```

With what is passed transparent, as here, the route begins where the progress
is. `parts` gives stretches a colour of their own, by metres along the route.

Positions from a phone lie beside the road. `nearest` finds how far along the
route one is, and `moveTo` glides there until the next is due:

```dart
void onPosition(VmapRoute route, LatLng place) => route.moveTo(
  route.nearest(place, from: route.progress - 50, to: route.progress + 500),
  over: const Duration(seconds: 1),
);
```

`from` and `to` keep a route that passes a place twice from jumping ahead.

## Many things

A `VmapFleet` holds thousands of vehicles, ships or aircraft, by ids of your
own. Tell it a position when one comes in, with the time until the next, and
each glides there:

```dart
final buses = VmapFleet<String>();

void onBus(String id, LatLng place, double heading) => buses.move(
  id,
  place,
  heading: heading,
  over: const Duration(seconds: 5),
  color: Colors.amber,
);
```

- `icons` takes pictures of your own: `VmapFleetIcon.image`, or
  `VmapFleetIcon.drawn` with a canvas. They lie on the ground and turn with the
  heading, or face the screen with `stands: true`.
- `remove` takes one off the map, and `at` finds the one under a tap: in the
  map's `onTap`, `buses.at(controller.toScreen(point)!)`.
- The map draws frames only while something in view is on its way.
- For glTF models see [vmap_scene](../../vmap_scene/README.md). For a few
  things that are widgets see [Markers](markers.md).
