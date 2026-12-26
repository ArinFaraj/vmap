import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:vmap/custom_layer.dart' as gpu;
import 'package:vmap/vmap.dart';

/// A box turning in the street, lit by the style's sun: the building before it
/// hides its foot, and it hides the one behind.
void main() => runApp(const MaterialApp(home: BoxMap()));

const _place = LatLng(48.8622, 2.3368);

class BoxMap extends StatefulWidget {
  const BoxMap({super.key});

  @override
  State<BoxMap> createState() => _BoxMapState();
}

class _BoxMapState extends State<BoxMap> with SingleTickerProviderStateMixin {
  late final _turn = AnimationController(vsync: this)
    ..repeat(min: 0, max: 1, period: const Duration(seconds: 12));
  late final _engine = VmapEngine()..customLayers = [BoxLayer(_turn)];

  @override
  void dispose() {
    _engine.dispose();
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Vmap(
    engine: _engine,
    initialCamera: const VmapCamera(center: _place, zoom: 16.7, pitch: 60),
  );
}

class BoxLayer extends gpu.VmapCustomLayer {
  BoxLayer(this.turn) : super(repaint: turn);

  final Animation<double> turn;
  late gpu.RenderPipeline _pipeline;
  late gpu.UniformSlot _info;
  late gpu.BufferView _box;

  @override
  Future<void> load() async {
    const bundle = 'build/shaderbundles/box.shaderbundle';
    final shaders = (await gpu.loadShaderLibraryAsync(bundle))!;
    final vertex = shaders['BoxVertex']!, fragment = shaders['BoxFragment']!;
    _pipeline = gpu.gpuContext.createRenderPipeline(vertex, fragment);
    _info = vertex.getUniformSlot('BoxInfo');
    final bytes = _vertices().buffer.asByteData();
    _box = gpu.BufferView(
      gpu.gpuContext.createDeviceBufferWithCopy(bytes),
      offsetInBytes: 0,
      lengthInBytes: bytes.lengthInBytes,
    );
  }

  @override
  void draw(gpu.VmapCustomFrame frame, gpu.RenderPass pass) {
    final turned = Matrix4.rotationZ(turn.value * 6.2832);
    final sun = turned.transposed().transform3(frame.sunDirection.clone());
    final toClip = frame.matrixAt(_place)?..multiply(turned);
    if (toClip == null) return;
    const color = [0.95, 0.35, 0.2, 1.0];
    final light = [...sun.storage, frame.sunIntensity];
    final info = Float32List.fromList([...toClip.storage, ...color, ...light]);
    pass
      ..bindPipeline(_pipeline)
      ..bindVertexBuffer(_box)
      ..bindUniform(_info, frame.uniform(info.buffer.asByteData()))
      ..draw(36);
  }

  /// Six sides of two triangles, a place in metres and a normal each: 24
  /// metres wide and 50 high, standing on the ground.
  static Float32List _vertices() => Float32List.fromList([
    for (final axis in const [0, 1, 2])
      for (final side in const [-1.0, 1.0])
        for (final (u, v) in const [
          (-1, -1),
          (1, -1),
          (1, 1),
          (-1, -1),
          (1, 1),
          (-1, 1),
        ])
          for (final [x, y, z] in [
            [u * 1.0, v * 1.0]..insert(axis, side),
          ]) ...[
            ...[x * 12, y * 12, z * 25 + 25],
            for (var i = 0; i < 3; i++) i == axis ? side : 0.0,
          ],
  ]);
}
