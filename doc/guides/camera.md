# The camera

A `VmapController` moves the map and reads where it looks. Make it in the
state, and dispose of it there.

```dart
import 'package:material_ui/material_ui.dart';
import 'package:vmap/vmap.dart';

void main() => runApp(const MaterialApp(home: CameraPage()));

const citadel = VmapCamera(
  center: LatLng(36.1912, 44.0092),
  zoom: 16.5,
  pitch: 60,
  bearing: -30,
);
const oldTown = VmapBounds(LatLng(36.186, 44.003), LatLng(36.196, 44.016));
const region = VmapBounds(LatLng(34.8, 42.4), LatLng(37.4, 46.4));

class CameraPage extends StatefulWidget {
  const CameraPage({super.key});

  @override
  State<CameraPage> createState() => _CameraPageState();
}

class _CameraPageState extends State<CameraPage> {
  final _controller = VmapController(
    const VmapCamera(center: LatLng(36.19, 44.01), zoom: 13),
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Vmap(
      controller: _controller,
      limits: const VmapLimits(minZoom: 6, bounds: region),
    ),
    bottomNavigationBar: Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        TextButton(
          onPressed: () => _controller.flyTo(citadel),
          child: const Text('Fly in'),
        ),
        TextButton(
          onPressed: () => _controller.fitBounds(
            oldTown,
            padding: const EdgeInsets.all(40),
            duration: const Duration(milliseconds: 500),
          ),
          child: const Text('Old town'),
        ),
      ],
    ),
  );
}
```

## Where it opens

| To open on | Write |
| --- | --- |
| a place | `Vmap(initialCamera: VmapCamera(center: ..., zoom: ...))` |
| an area | `Vmap(initialBounds: ...)` |
| an area with more room around it | `Vmap(initialBounds: ..., initialPadding: ...)` |
| where your controller says | `VmapController(VmapCamera(...))` |

A controller made with a camera, or moved before the map is built, has the last
word: the map then does not look at `initialCamera` or `initialBounds`.

`VmapBounds` takes the south west corner and the north east one, and
`VmapBounds.around(places)` is the smallest that holds them all.

## Moving it

```dart
await controller.flyTo(camera); // rises over long ways
await controller.easeTo(camera.copyWith(bearing: 90)); // straight there
await controller.fitBounds(area, padding: const EdgeInsets.all(40));
controller.camera = camera; // at once
```

Each of the first three answers whether it arrived: false when a finger or
another move took over. `fitBounds` jumps unless it is given a `duration`, and
then goes straight there as `easeTo` does. To fly to an area, ask for its
camera: `controller.flyTo(controller.cameraFor(area))`.
With reduced motion set on the device, all are jumps.

`VmapCamera.padding` keeps part of the map free, under a bottom sheet for
example: the camera then looks at the middle of what is left.

Zooms are MapLibre's: the world is 512 pixels wide at zoom 0, so a zoom here
is one less than in Google Maps or flutter_map. A town fits at about 13, a
street at 16.

## Hearing it move

```dart
Vmap(
  onCameraMoveStarted: (reason) => print(reason == VmapMoveReason.gesture),
  onCameraMove: (camera) => print(camera.zoom),
  onCameraIdle: (camera) => print(camera.center),
)
```

The controller is a `ChangeNotifier`, so a `ListenableBuilder` rebuilds a
widget as the map moves. `controller.toScreen(place)` and
`controller.toLatLng(offset)` go between places and points on the map.
`controller.toScreenAll(places)` converts many places at once, for an app that
draws them itself in every frame.

`controller.worldToScreenAll(world)` does the same and gives a third number for
each place: how far it is from the camera, 1 for the middle of the map. On a
tilted map that says how large to draw something on the ground, and what goes
behind what. Places past the horizon are NaN. It takes the places in world
coordinates, which are worked out once:

```dart
final world = VmapController.toWorldAll(places);

// Then in each frame:
final at = controller.worldToScreenAll(world);
for (var i = 0; i < at.length; i += 3) {
  if (at[i].isNaN) continue;
  canvas.drawCircle(Offset(at[i], at[i + 1]), 8 / at[i + 2], Paint());
}
```

Give the list back as the second argument and the next frame makes no new one.

## Following something

```dart
final bus = ValueNotifier(const LatLng(36.19, 44.01));
await controller.follow(bus);
```

The map keeps the place in the middle each time it changes, until the user
drags the map away or the app moves it elsewhere: then the future completes and
`controller.isFollowing` is false. Zooming, turning and tilting leave it
following. Give `bearing` too to turn the map the way it goes. For the user's own
place see [Location and controls](location.md).

## Gestures

`gestures: const VmapGestureOptions(rotate: false, pitch: false)` keeps the
map north up and flat, and `VmapGestureOptions.none` leaves only code moving it.
The [README](../../README.md#gestures) lists them all.
