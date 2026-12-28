# 3D and terrain

```dart
import 'package:material_ui/material_ui.dart';
import 'package:vmap/vmap.dart';

void main() => runApp(const MaterialApp(home: MountainPage()));

class MountainPage extends StatelessWidget {
  const MountainPage({super.key});

  @override
  Widget build(BuildContext context) => const Scaffold(
    body: Vmap(
      style: VmapStyle.builtIn(hills: VmapHills()),
      limits: VmapLimits(maxPitch: 85),
      initialCamera: VmapCamera(
        center: LatLng(45.9763, 7.6586),
        zoom: 12.6,
        pitch: 63,
        bearing: 222,
      ),
      markers: [
        VmapMarker(
          point: LatLng(45.97643, 7.65862),
          name: 'Matterhorn',
          alignment: Alignment.topCenter,
          child: Icon(Icons.flag, color: Colors.red),
        ),
      ],
    ),
  );
}
```

- **Tilt.** `pitch` in the camera, or two fingers dragged up together, or a
  right drag with a mouse. It stops at 60 degrees until `limits` allows more,
  up to 85. Past about 60 the horizon and the sky show.
- **Buildings** of the built in style stand up by themselves as the map tilts,
  from about zoom 14. A style of another maker does so when it has
  `fill-extrusion` layers.
- **Hills** are off until asked for, as they take tiles of heights from a
  second server and more memory. `hills` works with any style:

  ```dart
  VmapStyle.url(
    'https://tiles.openfreemap.org/styles/liberty',
    hills: VmapHills(exaggeration: 1.5),
  )
  ```

  `VmapHills(tiles: ...)` reads heights from your own server, with `heights`
  for the way they are written, and `raised: false` only shades them.
- To have a mountain without a network, see [Offline](offline.md#the-area).
- Markers, labels and lines stand on the raised ground.
- **The globe** shows when the built in style is zoomed far out, as with any
  style whose `projection` is `globe`. Hills stand on it as well.

Something of your own among the buildings is on the page
[Your own 3D](own-3d.md).

All of it needs the GPU. If buildings lie flat and the ground does not rise,
Flutter GPU is off: see [Show a map](show-a-map.md#2-switch-flutter-gpu-on).
Buildings cast shadows, which takes about 40 MB of the GPU's memory;
`VmapConfig(rendering: VmapRenderOptions(effects: VmapEffects.reduced))` goes
without.
