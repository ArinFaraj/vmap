import 'gpu_shim/gpu.dart' as gpu;

/// A texture Dart knows the size of, so that it is freed in time.
gpu.Texture makeTexture(
  gpu.StorageMode storage,
  int width,
  int height, {
  required gpu.PixelFormat format,
  int sampleCount = 1,
  bool enableShaderReadUsage = true,
  int mipLevelCount = 1,
}) => gpu.weighTexture(
  gpu.gpuContext.createTexture(
    storage,
    width,
    height,
    format: format,
    sampleCount: sampleCount,
    enableShaderReadUsage: enableShaderReadUsage,
    mipLevelCount: mipLevelCount,
  ),
);
