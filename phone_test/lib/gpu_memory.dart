// ignore: implementation_imports
import 'package:vmap/src/gpu/gpu_shim/gpu.dart' as gpu;

import 'phone.dart';

String _held() =>
    'vmap holds ${gpu.gpuHeld >> 20}, in passes ${gpu.gpuHeldInPasses >> 20}';

/// The app's memory in words, with what vmap itself holds on the GPU.
Future<String> memoryNow() async => '${await Phone.memory()}, ${_held()}';

/// Runs without a map, at [width] by [height] pixels. Tells what samples and
/// depth that live within a pass take on this phone, and with [images] whether
/// the driver gives memory back once it is freed.
Future<void> probeGpuMemory(
  int width,
  int height,
  void Function(String fact) tell, {
  required bool images,
}) async {
  Future<void> step(String name, List<gpu.Texture> Function() make) async {
    final before = await memoryNow();
    final gone = <WeakReference<gpu.Texture>>[];
    final during = await _hold(make, gone);
    // One phone told of freed memory only after 4 to 8 seconds.
    await Future<void>.delayed(const Duration(seconds: 10));
    final left = gone.where((texture) => texture.target != null).length;
    tell(
      '$name: before $before; with it $during; freed ${await memoryNow()}'
      '${left > 0 ? '; $left not collected' : ''}',
    );
  }

  gpu.Texture texture(gpu.StorageMode mode, gpu.PixelFormat format, int n) =>
      gpu.weighTexture(
        gpu.gpuContext.createTexture(
          mode,
          width,
          height,
          format: format,
          sampleCount: n,
          enableShaderReadUsage: n == 1,
        ),
      );
  final color = gpu.gpuContext.defaultColorFormat;
  final depth = gpu.gpuContext.defaultDepthStencilFormat;
  void clear(gpu.Texture into, {gpu.Texture? samples, gpu.Texture? deep}) {
    final commands = gpu.gpuContext.createCommandBuffer();
    commands.createRenderPass(
      gpu.RenderTarget.singleColor(
        gpu.ColorAttachment(
          texture: samples ?? into,
          resolveTexture: samples == null ? null : into,
          storeAction: samples == null
              ? gpu.StoreAction.store
              : gpu.StoreAction.multisampleResolve,
        ),
        depthStencilAttachment: deep == null
            ? null
            : gpu.DepthStencilAttachment(texture: deep),
      ),
    );
    commands.submit();
  }

  const private = gpu.StorageMode.devicePrivate;
  const transient = gpu.StorageMode.deviceTransient;
  if (images) {
    await step('Ten plain images', () {
      final made = [for (var i = 0; i < 10; i++) texture(private, color, 1)];
      made.forEach(clear);
      return made;
    });
  }
  await step('One image with samples and depth', () {
    final into = texture(private, color, 1);
    final samples = texture(transient, color, 4);
    final deep = texture(transient, depth, 4);
    clear(into, samples: samples, deep: deep);
    return [into, samples, deep];
  });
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
