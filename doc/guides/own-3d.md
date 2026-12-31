# Your own 3D

A custom layer draws with Flutter GPU inside the map: buildings and hills hide
what it draws, and it hides them. This page stands a lit, turning tower in a
street of Paris. It takes two small shaders and a build step beside the Dart
code. For a flat shape or a plain block you do not need any of it: see
[Lines and areas](lines-and-areas.md). For a glTF model, take
[vmap_scene](../../vmap_scene/README.md).

## 1. The shaders

`shaders/tower.vert`:

```glsl
uniform TowerInfo {
  mat4 to_clip;
  vec4 color;
  vec4 sun;
}
info;

in vec3 position;
in vec3 normal;
out vec4 v_color;

void main() {
  float lit = max(dot(normal, info.sun.xyz), 0.0);
  v_color = vec4(info.color.rgb * mix(1.0, lit, info.sun.w), 1.0);
  gl_Position = info.to_clip * vec4(position, 1.0);
}
```

`shaders/tower.frag`:

```glsl
in vec4 v_color;
out vec4 frag_color;

void main() {
  frag_color = v_color;
}
```

`shaders/tower.shaderbundle.json`, which names them:

```json
{
  "TowerVertex": {"type": "vertex", "file": "shaders/tower.vert"},
  "TowerFragment": {"type": "fragment", "file": "shaders/tower.frag"}
}
```

## 2. The build step

```bash
flutter pub add flutter_gpu_shaders hooks
```

`hook/build.dart`, which Flutter runs with every build:

```dart
import 'package:flutter_gpu_shaders/build.dart';
import 'package:hooks/hooks.dart';

void main(List<String> args) => build(args, (input, output) async {
  await buildShaderBundleJson(
    buildInput: input,
    buildOutput: output,
    manifestFileName: 'shaders/tower.shaderbundle.json',
  );
});
```

In `pubspec.yaml`, what it makes becomes an asset:

```yaml
flutter:
  assets:
    - build/shaderbundles/tower.shaderbundle
```

## 3. The layer

```dart
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:vmap/custom_layer.dart' as gpu;
import 'package:vmap/vmap.dart';

void main() => runApp(const MaterialApp(home: TowerPage()));

const place = LatLng(48.8622, 2.3368);

class TowerPage extends StatefulWidget {
  const TowerPage({super.key});

  @override
  State<TowerPage> createState() => _TowerPageState();
}

class _TowerPageState extends State<TowerPage>
    with SingleTickerProviderStateMixin {
  late final _turn = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 12),
  )..repeat();
  late final _tower = TowerLayer(_turn);

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Vmap(
      initialCamera: const VmapCamera(center: place, zoom: 16.7, pitch: 60),
      customLayers: [_tower],
    ),
  );
}

class TowerLayer extends gpu.VmapCustomLayer {
  TowerLayer(this.turn) : super(repaint: turn);

  final Animation<double> turn;
  late gpu.RenderPipeline _pipeline;
  late gpu.UniformSlot _info;
  late gpu.BufferView _box;

  @override
  Future<void> load() async {
    final shaders = (await gpu.loadShaderLibraryAsync(
      'build/shaderbundles/tower.shaderbundle',
    ))!;
    final vertex = shaders['TowerVertex']!;
    _pipeline = gpu.gpuContext.createRenderPipeline(
      vertex,
      shaders['TowerFragment']!,
    );
    _info = vertex.getUniformSlot('TowerInfo');
    final bytes = _corners().buffer.asByteData();
    _box = gpu.BufferView(
      gpu.gpuContext.createDeviceBufferWithCopy(bytes),
      offsetInBytes: 0,
      lengthInBytes: bytes.lengthInBytes,
    );
  }

  @override
  void draw(gpu.VmapCustomFrame frame, gpu.RenderPass pass) {
    final toClip = frame.matrixAt(place);
    if (toClip == null) return;
    final model = Matrix4.rotationZ(turn.value * 6.2832);
    final sun = model.transposed().transform3(frame.sunDirection.clone());
    final info = Float32List.fromList([
      ...(toClip * model as Matrix4).storage,
      ...const [0.95, 0.35, 0.2, 1],
      ...sun.storage,
      frame.sunIntensity,
    ]);
    pass
      ..bindPipeline(_pipeline)
      ..bindVertexBuffer(_box)
      ..bindUniform(_info, frame.uniform(info.buffer.asByteData()))
      ..draw(36);
  }

  /// A box 24 metres wide and 50 high: six sides of two triangles, each corner
  /// a position and the way its side faces.
  static Float32List _corners() {
    const side = [(-1, -1), (1, -1), (1, 1), (-1, -1), (1, 1), (-1, 1)];
    return Float32List.fromList([
      for (var axis = 0; axis < 3; axis++)
        for (final out in const [-1.0, 1.0])
          for (final (u, v) in side) ..._corner(axis, out, u * 1.0, v * 1.0),
    ]);
  }

  static List<double> _corner(int axis, double out, double u, double v) {
    final [x, y, z] = [u, v]..insert(axis, out);
    return [
      ...[x * 12, y * 12, z * 25 + 25],
      for (var i = 0; i < 3; i++) i == axis ? out : 0,
    ];
  }
}
```

- `matrixAt` puts a place's own metres on the screen: x to the east, y to the
  north, z up from the ground there. Null means the globe hides the place.
- Keep the layer in the state, as above. A new one in each `build` would load
  again each time.
- A map at rest draws nothing. `repaint` asks for frames: an animation, or a
  `ValueNotifier` with the place of a vehicle.
- The GPU readies a pipeline when it first draws with it, which can hold up that
  frame. A layer whose things come into view later can do it before, a few a
  frame: give what draws them to `frame.warmUp` in `prepare`, and say in
  `isWarm` when that is done.
- Smooth edges cost the whole map. A layer that has nothing in view gives
  `needsSamples` as false.
- The layer lies over the buildings and under the names. `before`, in its
  constructor, puts it under a layer of the style.
- The import has a prefix because Flutter has a `Texture` and a `Viewport` too.
- The layer draws on phones, desktops and the web. The canvas cannot draw
  it, so [Flutter GPU](show-a-map.md#2-switch-flutter-gpu-on) has to be on.
  Where it is not, `onError` is told that the layer is missing.
- `frame.sunLight`, `skyLight` and `groundLight` are the light the map's buildings
  stand in, linear: a layer lit by them is as dark as they are at night.
- What `load` made is let go of in `unload`, where there is something to
  dispose of. `load` can be called again after it: in a browser that took its
  context back, and a few times when the layer threw, as a GPU short of memory
  refuses it what it asks for.
