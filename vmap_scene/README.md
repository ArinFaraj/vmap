# vmap_scene

glTF models on [vmap](https://github.com/ArinFaraj/vmap)'s maps: cars, trees,
turbines. Buildings and hills hide them, they hide what is behind them, and the
map's own light falls on them by day and by night. They draw on phones,
desktops and the web.

Not on pub.dev yet. From a copy of the repository:

```yaml
dependencies:
  vmap:
    path: ../vmap
  vmap_scene:
    path: ../vmap/vmap_scene

flutter:
  assets:
    - assets/car.glb
```

## A car in a street

```dart
import 'package:material_ui/material_ui.dart';
import 'package:vmap/vmap.dart';
import 'package:vmap_scene/vmap_scene.dart';

void main() => runApp(const MaterialApp(home: CarPage()));

const place = LatLng(48.8626, 2.3358);

class CarPage extends StatefulWidget {
  const CarPage({super.key});

  @override
  State<CarPage> createState() => _CarPageState();
}

class _CarPageState extends State<CarPage> {
  final _cars = VmapModelLayer(
    VmapModel.asset('assets/car.glb'),
    places: const [VmapModelPlace(place, heading: 114)],
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Vmap(
      initialCamera: const VmapCamera(center: place, zoom: 18, pitch: 60),
      customLayers: [_cars],
      onError: (error) => debugPrint('$error'),
    ),
  );
}
```

- Flutter GPU has to be
  [switched on](../doc/guides/show-a-map.md#2-switch-flutter-gpu-on). The
  canvas draws the map without the models.
- Keep the layer in the state, as above. A new one in each `build` would load
  again each time.
- One metre in the file is one metre on the map. The front of a model, the side
  glTF calls +Z, looks along `heading`.
- A file that cannot be read is reported to `onError` with its name and the
  reason.

## Move them

Give `places` a new list. The map draws a frame for it, and rests when nothing
changes.

```dart
void onPositions(List<(LatLng, double)> cars) {
  _cars.places = [
    for (final (place, heading) in cars) VmapModelPlace(place, heading: heading),
  ];
}
```

A place also takes `height` over the ground, `pitch`, `roll`, `scale` and a
`tint` that multiplies the model's colours.

One layer draws all the places of its model at once: a draw for each material
and one for the shadows, for one car or a thousand. Use a layer for each model.

## A model from the network

```dart
final model = VmapModel.from(
  () => http.readBytes(Uri.parse('https://example.com/car.glb')),
  name: 'car',
);
```

For a `.gltf` with files beside it, `resolve` fetches those by the names the
file gives them. `VmapModel.asset` finds them among the assets by itself.

## What is read

- `.glb` and `.gltf`, with files beside it or written into it.
- Triangles, strips and fans; normals, vertex colours, two sets of texture
  coordinates; sparse, normalized and packed numbers (`KHR_mesh_quantization`).
- Colour, metalness, roughness and glow, with their textures; shading in the
  corners where it shares the roughness texture; cut out and see-through
  materials; both sides drawn.
- `KHR_materials_unlit`, `KHR_materials_emissive_strength`,
  `KHR_texture_transform` (one placing for a material) and `EXT_texture_webp`.

Textures wider than 1024 pixels are made smaller as they are read. Set
`maxTextureSize` for another limit.

## What is not

- Animations and morph targets. A skinned model stands in the pose of the file.
- Normal maps.
- Draco, meshopt and KTX2. A file that requires one is refused with its name:
  save it without.
- Taps on a model.
- Shadows of buildings on a model, and of a model on another. The shadow of a
  model lies level, so a steep slope hides a part of it.

## The example

`example/` drives twelve cars down a street in Paris. It has no platform
folders:

```bash
cd example
flutter create .
flutter run
```

Then switch Flutter GPU on in the folder of your platform, as above.

`dart run tool/make_car.dart` writes its car. How the package draws, and why it
has a reader of its own, is in [doc/design.md](doc/design.md).
