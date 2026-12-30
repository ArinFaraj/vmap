part of '_gpu.dart';

Future<ui.Image> presentTextureAsImage(
  Texture texture, {
  bool transferOwnership = false,
}) => _stub();

PixelFormat get reversedDepthStencilFormat =>
    gpuContext.defaultDepthStencilFormat;

/// The buffers one mesh upload needs. Native has no per-role restriction, so
/// this is the single shared buffer it always was, indices after vertices.
({DeviceBuffer vertex, DeviceBuffer index, int indexBaseOffset})
createGeometryBuffers(int vertexBytes, int indexBytes) {
  final buffer = gpuContext.createDeviceBuffer(
    StorageMode.hostVisible,
    vertexBytes + indexBytes,
  );
  return (vertex: buffer, index: buffer, indexBaseOffset: vertexBytes);
}

/// A host-visible buffer for uniform data rewritten every frame.
DeviceBuffer createUniformBuffer(int sizeInBytes) =>
    gpuContext.createDeviceBuffer(StorageMode.hostVisible, sizeInBytes);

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
}) => throw UnimplementedError();

/// As the native readyToKeep.
void readyToKeep(Texture texture) => throw UnimplementedError();

/// Makes sure [pipeline] was built, throwing an [Exception] when it could
/// not be: here [GpuContext.createRenderPipeline] already did.
void checkPipeline(RenderPipeline pipeline) {}

/// As the native laidOut.
RenderPipeline laidOut(RenderPipeline pipeline, VertexLayout layout) =>
    throw UnimplementedError();

/// Lets go of the framebuffers kept for textures that are about to go.
/// Native keeps none, and lets the textures of [drop] go with their last
/// reference.
void forgetFramebuffers({List<Texture> drop = const []}) {}

/// As the native submitCounted.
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

/// As the native weighTexture: here nothing.
Texture weighTexture(Texture texture) => texture;

/// As the native collectSoon, for the same reason nothing.
void collectSoon(Object gone) {}

/// As the native counts, which are not kept here.
int get gpuHeld => 0;
int get gpuHeldInPasses => 0;
