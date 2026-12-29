// ignore: implementation_imports
import 'package:vmap/src/gpu/gpu_frames.dart' show GpuFrames;
// ignore: implementation_imports
import 'package:vmap/src/gpu/gpu_shim/gpu.dart' as gpu;

import 'phone.dart';

/// The app's memory in words, with what vmap itself holds on the GPU.
Future<String> memoryNow() async {
  final held = gpu.gpuHeld >> 20, passes = gpu.gpuHeldInPasses >> 20;
  return '${await Phone.memory(held)}, vmap holds $held, in passes $passes';
}

/// Lets one frame wait for the GPU instead of two, as vmap does otherwise.
// ignore: avoid_positional_boolean_parameters
void oneFrameWaits(bool one) {
  // ignore: invalid_use_of_visible_for_testing_member
  GpuFrames.mostInFlight = one ? 1 : 2;
}

/// Runs without a map, at [width] by [height] pixels. Tells whether the driver
/// gives memory back once it is freed.
Future<void> probeGpuMemory(
  int width,
  int height,
  void Function(String fact) tell,
) async {
  gpu.Texture image() {
    final made = gpu.weighTexture(
      gpu.gpuContext.createTexture(
        gpu.StorageMode.devicePrivate,
        width,
        height,
        format: gpu.gpuContext.defaultColorFormat,
      ),
    );
    final commands = gpu.gpuContext.createCommandBuffer();
    commands.createRenderPass(
      gpu.RenderTarget.singleColor(gpu.ColorAttachment(texture: made)),
    );
    commands.submit();
    return made;
  }

  final before = await memoryNow();
  final gone = <WeakReference<gpu.Texture>>[];
  final during = await _hold(
    () => [for (var i = 0; i < 10; i++) image()],
    gone,
  );
  // One phone told of freed memory only after 4 to 8 seconds.
  await Future<void>.delayed(const Duration(seconds: 10));
  final left = gone.where((texture) => texture.target != null).length;
  tell(
    'Ten plain images: before $before; with them $during; '
    'freed ${await memoryNow()}${left > 0 ? '; $left not collected' : ''}',
  );
}

/// Apart from its caller, whose variables would keep the textures alive.
Future<String> _hold(
  List<gpu.Texture> Function() make,
  List<WeakReference<gpu.Texture>> gone,
) async {
  final kept = make();
  await Future<void>.delayed(const Duration(seconds: 1));
  final during = await memoryNow();
  gone.addAll(kept.map(WeakReference.new));
  gpu.collectSoon(kept.last);
  return during;
}
