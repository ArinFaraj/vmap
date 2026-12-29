# Location and controls

The user's place, a compass and a scale bar lie over the map in a `Stack` and
share its controller.

```dart
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:vmap/vmap.dart';

void main() => runApp(const MaterialApp(home: LocationPage()));

/// Someone walking in a circle. An app has its location plugin here.
Stream<VmapPosition> walk() => Stream.periodic(const Duration(seconds: 1), (i) {
  final a = i * 0.04;
  return VmapPosition(
    LatLng(36.1912 + 0.002 * math.sin(a), 44.0092 + 0.0025 * math.cos(a)),
    accuracy: 12,
    heading: (-a * 180 / math.pi) % 360,
  );
});

class LocationPage extends StatefulWidget {
  const LocationPage({super.key});

  @override
  State<LocationPage> createState() => _LocationPageState();
}

class _LocationPageState extends State<LocationPage> {
  final _controller = VmapController(
    const VmapCamera(center: LatLng(36.1912, 44.0092), zoom: 16),
  );
  final _positions = walk();
  var _follow = VmapFollow.none;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Stack(
      children: [
        Vmap(controller: _controller),
        VmapUserLocation(
          _controller,
          positions: _positions,
          follow: _follow,
          onFollowEnded: () => setState(() => _follow = VmapFollow.none),
        ),
        PositionedDirectional(
          top: 48,
          end: 12,
          child: VmapCompass(_controller),
        ),
        PositionedDirectional(
          bottom: 12,
          start: 12,
          child: VmapScaleBar(_controller),
        ),
      ],
    ),
    floatingActionButton: FloatingActionButton(
      onPressed: () => setState(() => _follow = VmapFollow.position),
      child: Icon(
        _follow == VmapFollow.none
            ? Icons.location_searching
            : Icons.my_location,
      ),
    ),
  );
}
```

- vmap brings no location plugin and asks for no permission. Map the stream of
  the one you use, once permission is given. With
  [geolocator](https://pub.dev/packages/geolocator):

  ```text
  final _positions = Geolocator.getPositionStream().map(
    (p) => VmapPosition(
      LatLng(p.latitude, p.longitude),
      accuracy: p.accuracy,
      heading: p.heading,
    ),
  );
  ```

- Keep the stream in the state. One made in `build` is another stream each
  time and is listened to afresh.
- `VmapFollow.heading` also turns the map the way the user faces.
- The compass hides while the map faces north and lies flat, unless
  `alwaysShown` is set. A tap on it turns the map back.
- `VmapZoomButtons` zooms in and out for whoever cannot pinch.
- The scale bar takes `units: VmapUnits.imperial` or `nautical`.
- Their colours follow the map from day to night, or `look`, a
  `VmapControlLook` of your own.
