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
  [switched on](../doc/guides/show-a-map.md#2-switch-flutter-gpu-on). Where the
  canvas draws the map the models are missing: `onError` says so, and
  `VmapEngine.drawingWith` tells which of the two draws.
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
`tint` that multiplies the model's colours. `tinted` names the materials it
colours, so that one file does for cars of every colour:

```dart
final cars = VmapModelLayer(
  VmapModel.asset('assets/car.glb', tinted: {'paint'}),
  places: const [
    VmapModelPlace(place, tint: Colors.teal),
    VmapModelPlace(LatLng(48.8627, 2.3355), tint: Colors.amber),
  ],
);
```

A tint can only darken what it multiplies, so give the file white paint. A name
the file lacks is reported to `onError` with those it has.

One layer draws all the places of its model at once: a draw for each material
and one for the shadows, for one car or a thousand. Use a layer for each model.

## Play its animations

A place plays an animation of its file by name, or the first with none given:

```dart
final walkers = VmapModelLayer(
  VmapModel.asset('assets/walker.glb'),
  places: [
    for (var i = 0; i < 20; i++)
      VmapModelPlace(
        LatLng(place.latitude + i * 1e-5, place.longitude),
        animation: VmapModelAnimation(name: 'Walk', phase: i * 0.37 % 1),
      ),
  ],
);
```

- It runs over and over, `speed` times as fast as it was made. `phase` keeps a
  crowd out of step.
- The map draws frames while one that plays is in view, and rests otherwise.
- `VmapModelAnimation.at(0.5, name: 'Door')` holds it half way through and asks
  for no frames. Use it for what follows the app: a door, or wheels that turn
  with the way driven, as the example does with
  `VmapModelAnimation.at(metres / metresInATurn)`.
- `layer.animations` lists the names once the model is loaded. A name the file
  lacks is reported to `onError` with those it has, and the layer is left out.
- All of a file's animations are read. Name those you use in
  `VmapModel.asset(..., animations: {'Walk'})` to save memory, or give `{}` for
  a model that never moves.
- Up to 32 of the models nearest the camera throw the shadow of their own pose,
  the others that of the pose the file stands in.

One animation plays at a time on a place, without a blend from one to the next.

## Leave a trail behind them

A `VmapTrailLayer` draws fading strips flat on the ground, such as the way a car
has just come. Buildings hide them, and models drive over them. Give it to
`customLayers` before the models:

```dart
final trails = VmapTrailLayer(
  repaint: driven,
  trailsIn: (frame, trails) {
    for (final car in cars) {
      trails.add(car.way, car.way.length ~/ 4, Colors.teal);
    }
  },
);
```

- `way` is a `Float64List` with four numbers for each point: x and y in Web
  Mercator, from 0 to 1 to the east and to the south; how opaque the trail is
  there, from 0 to 1; and how wide, in metres.
- `trailsIn` is asked in each frame the map draws. `repaint` asks for a frame
  when a trail has changed.
- All trails are one draw. They lie level, at the height of the ground under the
  first point of the first, so over hills they can float or sink.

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
- Animations of nodes and skins, with every interpolation. Morph targets as the
  file has them mixed.
- Colour, metalness, roughness and glow, with their textures; normal maps, with
  or without tangents; shading in the corners; cut out and see-through
  materials; both sides drawn.
- Glass (`KHR_materials_transmission`), tinted by its colour and volume. What
  is behind it is not bent or blurred.
- `KHR_materials_unlit`, `KHR_materials_emissive_strength`,
  `KHR_texture_transform`, `EXT_texture_webp`, `EXT_mesh_gpu_instancing`,
  `KHR_node_visibility`, and the colour of the older
  `KHR_materials_pbrSpecularGlossiness`.

Textures wider than 1024 pixels are made smaller as they are read. Set
`maxTextureSize` for another limit.

## What is not

In debug mode the map prints what it leaves out of a file, and
`layer.leftOut` lists it:

- Animated morph targets, and animated materials (`KHR_animation_pointer`).
- Lights, points and lines.
- Clear coat, sheen, iridescence, anisotropy, specular colour and scattering.
- A second placing of textures in a material: a texture on other coordinates
  than the material's first is left out, but for a normal map on the same set.
- Textures of transmission: such a material is drawn solid.
- More than four joints a corner.

And without a note:

- Draco, meshopt and KTX2. A file that requires one is refused with its name:
  save it without.
- Taps on a model.
- Shadows of buildings on a model, and of a model on another. The shadow of a
  model lies level, so a steep slope hides a part of it.

## The example

`example/` drives twelve cars down a street in Paris, their wheels turning. It
has no platform folders:

```bash
cd example
flutter create .
flutter run
```

Then switch Flutter GPU on in the folder of your platform, as above.

`dart run tool/make_car.dart` writes its car. How the package draws, and why it
has a reader of its own, is in [doc/design.md](doc/design.md).
