part of '_gpu.dart';

/// Bridge helper to display an offscreen-rendered Texture in a Flutter
/// widget. Web-only at runtime; throws on Impeller (native) targets
/// because flutter_gpu's `Texture.asImage()` is the standard path there.
Future<ui.Image> presentTextureAsImage(
  Texture texture, {
  bool transferOwnership = false,
}) {
  throw UnimplementedError(
    'presentTextureAsImage is only implemented on web. On native, use '
    'Texture.asImage().',
  );
}

/// The depth-stencil format for passes that rasterize reversed depth (near
/// at 1, far at 0), where float depth keeps distant surfaces apart. Native
/// keeps the context default, which is float on Metal.
PixelFormat get reversedDepthStencilFormat {
  // TODO(float-depth): Vulkan and GLES default to D24S8, which reversed depth
  // cannot improve. Take d32FloatS8UInt where Flutter GPU reports it
  // attachable (supportsTextureFormat accepts every format today) and, on
  // GLES, once Impeller takes [0, 1] clip depth through GL_EXT_clip_control.
  return gpuContext.defaultDepthStencilFormat;
}

/// The buffers one mesh upload needs. Native has no per-role restriction, so
/// this is the single shared buffer it always was, indices after vertices.
({DeviceBuffer vertex, DeviceBuffer index, int indexBaseOffset})
createGeometryBuffers(int vertexBytes, int indexBytes) {
  final buffer = weighBuffer(
    gpuContext.createDeviceBuffer(
      StorageMode.hostVisible,
      vertexBytes + indexBytes,
    ),
  );
  return (vertex: buffer, index: buffer, indexBaseOffset: vertexBytes);
}

/// A host-visible buffer for uniform data rewritten every frame.
DeviceBuffer createUniformBuffer(int sizeInBytes) => weighBuffer(
  gpuContext.createDeviceBuffer(StorageMode.hostVisible, sizeInBytes),
);

/// Writes mesh data into a buffer from [createGeometryBuffers] (or an arena's).
/// The web backend uses [source]'s element type; here bytes are bytes.
bool writeGeometryData(
  DeviceBuffer buffer,
  TypedData source, {
  required int destinationOffsetInBytes,
}) => buffer.overwrite(
  source is ByteData ? source : ByteData.sublistView(source),
  destinationOffsetInBytes: destinationOffsetInBytes,
);

/// Whether each mesh is better in buffers of its own than in ranges of
/// shared ones: no, as the native backends write a range without waiting
/// on the GPU.
const bool geometryInOwnBuffers = false;

/// Lets go of a buffer from [createGeometryBuffers] the GPU has finished
/// with: here its memory goes when it is no longer referenced.
void releaseGeometryBuffer(DeviceBuffer buffer) {}

/// Writes [texels], [rows] whole rows at one byte a texel, into [texture]
/// from row [top].
void overwriteTextureRows(
  Texture texture,
  ByteData texels, {
  required int top,
  required int rows,
}) {
  final from = gpuContext.createDeviceBufferWithCopy(texels);
  gpuContext.createCommandBuffer()
    ..copyBufferToTexture(
      BufferView(from, offsetInBytes: 0, lengthInBytes: texels.lengthInBytes),
      TextureRegion(texture, y: top, height: rows),
    )
    ..submit();
}

/// Readies [texture], new and of four bytes a texel, for passes that keep what
/// it holds. Impeller on Vulkan begins every pass on a texture in the layout it
/// had before its first, and one never written has none, in which a GPU may
/// drop what the texture holds. A texel copied into it gives it one.
void readyToKeep(Texture texture) {
  final from = gpuContext.createDeviceBufferWithCopy(ByteData(4));
  gpuContext.createCommandBuffer()
    ..copyBufferToTexture(
      BufferView(from, offsetInBytes: 0, lengthInBytes: 4),
      TextureRegion(texture, width: 1, height: 1),
    )
    ..submit();
}

/// Makes sure [pipeline] was built, throwing an [Exception] when it could
/// not be: here [GpuContext.createRenderPipeline] already did.
void checkPipeline(RenderPipeline pipeline) {}

/// [pipeline] for vertices laid out as [layout] says.
RenderPipeline laidOut(RenderPipeline pipeline, VertexLayout layout) =>
    gpuContext.createRenderPipeline(
      pipeline.vertexShader,
      pipeline.fragmentShader,
      vertexLayout: layout,
    );

/// Lets go of the framebuffers kept for textures that are about to go.
/// Native keeps none, and lets the textures of [drop] go with their last
/// reference.
void forgetFramebuffers({List<Texture> drop = const []}) {}

/// Submits [commands], a frame's last, and calls [done] once the GPU has
/// finished them. The count rides on an empty command buffer sent after
/// them, which the queue finishes only after them: Flutter calls a refused
/// submit's completion callback twice and crashes on the second call, so
/// [commands] go without one and a refusal throws instead.
void submitCounted(CommandBuffer commands, void Function() done) {
  commands.submit();
  gpuContext.createCommandBuffer().submit(completionCallback: (_) => done());
}

/// Whether what was made in [context] is gone. Only a browser takes a
/// context back.
bool isGpuLost(GpuContext context) => false;

/// Calls [lost] once when [context] is taken back, which is never.
void onGpuLost(
  GpuContext context,
  void Function() lost, {
  bool listen = true,
}) {}

/// Has [gpuContext] answer a new context where the old one was taken back.
bool renewGpu() => true;
