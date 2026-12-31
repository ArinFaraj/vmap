import 'package:flutter/foundation.dart' show kIsWeb;

import '../moving/pipelines.dart';
import '../tiles/tiles.dart' show TileDraw;
import 'gpu_buffers.dart';
import 'gpu_pipelines.dart';
import 'gpu_shim/gpu.dart' as gpu;
import 'make_texture.dart';
import 'gpu_uniforms.dart';
import 'ground_heights.dart';
import 'line_ramps.dart';
import 'pass_target.dart';

/// Leaves the colour as it is, for drawing depth alone.
final keepColour = gpu.ColorBlendEquation(
  sourceColorBlendFactor: gpu.BlendFactor.zero,
  destinationColorBlendFactor: gpu.BlendFactor.one,
  sourceAlphaBlendFactor: gpu.BlendFactor.zero,
  destinationAlphaBlendFactor: gpu.BlendFactor.one,
);

/// Premultiplied source over, which also leaves the colour untouched where
/// the stencil pass writes its transparent squares.
final overBlend = gpu.ColorBlendEquation(
  sourceColorBlendFactor: gpu.BlendFactor.one,
  destinationColorBlendFactor: gpu.BlendFactor.oneMinusSourceAlpha,
  sourceAlphaBlendFactor: gpu.BlendFactor.one,
  destinationAlphaBlendFactor: gpu.BlendFactor.oneMinusSourceAlpha,
);

/// Light laid over what is below, as the `screen` blend mode does.
final screenBlend = gpu.ColorBlendEquation(
  sourceColorBlendFactor: gpu.BlendFactor.one,
  destinationColorBlendFactor: gpu.BlendFactor.oneMinusSourceColor,
  sourceAlphaBlendFactor: gpu.BlendFactor.one,
  destinationAlphaBlendFactor: gpu.BlendFactor.oneMinusSourceAlpha,
);

/// Draws that add up, as a heatmap's density does.
final addBlend = gpu.ColorBlendEquation(
  sourceColorBlendFactor: gpu.BlendFactor.one,
  destinationColorBlendFactor: gpu.BlendFactor.one,
  sourceAlphaBlendFactor: gpu.BlendFactor.one,
  destinationAlphaBlendFactor: gpu.BlendFactor.one,
);

/// Scales what is below by the source's alpha and adds nothing.
final dimBlend = gpu.ColorBlendEquation(
  sourceColorBlendFactor: gpu.BlendFactor.zero,
  destinationColorBlendFactor: gpu.BlendFactor.sourceAlpha,
  sourceAlphaBlendFactor: gpu.BlendFactor.zero,
  destinationAlphaBlendFactor: gpu.BlendFactor.sourceAlpha,
);

/// What the GPU renderer draws with once the device has made its
/// pipelines: everything a frame's passes share and keep between frames.
class GpuDevice {
  GpuDevice(this.pipelines, this.heap, {required this.fail});

  final GpuPipelines pipelines;

  /// Where the tiles' vertices live; a tile's last draw is stamped with
  /// its frame.
  final GpuHeap heap;

  /// Told of what could not be made on the device.
  final void Function(Object error) fail;

  /// The most a pass should hand from vertices to pixels, in bytes. Phone
  /// GPUs keep all of it until the pass is drawn: Arm's keep at most 180 MB
  /// and may lose the device past that.
  int passBytes = 96 << 20;

  /// What a vertex of map.vert, one of map_plain.vert, one of building.vert,
  /// one of photo_building.vert, one of city.vert, one of stand.vert and one of
  /// raised ground hand on, in bytes, their place with it.
  static const flatVertexBytes = 116,
      plainVertexBytes = 56,
      buildingVertexBytes = 100,
      photoVertexBytes = 56,
      cityVertexBytes = 72,
      standVertexBytes = 16,
      castVertexBytes = 24,
      groundVertexBytes = 60;

  /// Whether a tile was drawn from a wide stream.
  bool drawsWide = false;

  final UniformArena host = UniformArena();
  final FrameBlocks blocks = FrameBlocks();
  final GroundHeights heights = GroundHeights();
  late final LineRamps ramps = LineRamps(fail);
  late final SpriteTextures sprites = SpriteTextures(ramps, fail);

  /// What routes and moving things draw with, made with the first of them.
  late final MovingPipelines moving = MovingPipelines(pipelines.shader);
  late final LayerSlots paints = LayerSlots(ramps, sprites);

  /// The format a frame is drawn in.
  late final gpu.PixelFormat color =
      gpu.gpuContext.defaultColorFormat == gpu.PixelFormat.unknown
      ? gpu.PixelFormat.r8g8b8a8UNormInt
      : gpu.gpuContext.defaultColorFormat;

  /// Half floats where the GPU draws into them, as MapLibre's heatmap
  /// density is, else [color]: the density then saturates at one.
  late final gpu.PixelFormat densityFormat = () {
    try {
      makeTexture(
        gpu.StorageMode.devicePrivate,
        1,
        1,
        format: gpu.PixelFormat.r16g16b16a16Float,
      );
      return gpu.PixelFormat.r16g16b16a16Float;
    } catch (_) {
      return color;
    }
  }();

  bool _transient = true;

  /// Whether this looks like OpenGL ES, by the two values Impeller fixes for
  /// it. Few Vulkan drivers have both; one that does only loses tile memory.
  static final bool gles =
      !kIsWeb &&
      gpu.gpuContext.defaultDepthStencilFormat ==
          gpu.PixelFormat.d24UnormS8Uint &&
      gpu.gpuContext.minimumUniformByteAlignment == 256;

  /// A texture only the GPU touches within a pass: kept in tile memory where
  /// the GPU has it, which desktop GPUs do not.
  ///
  /// On OpenGL ES a depth of one sample is one shaders may read, which makes
  /// it a texture there and not a renderbuffer: Android's emulator can give a
  /// renderbuffer the size of another, and what is drawn with it is cut.
  gpu.Texture scratch(
    int width,
    int height,
    gpu.PixelFormat format,
    int samples,
  ) {
    for (final mode in [
      if (_transient) gpu.StorageMode.deviceTransient,
      gpu.StorageMode.devicePrivate,
    ]) {
      try {
        return makeTexture(
          mode,
          width,
          height,
          format: format,
          sampleCount: samples,
          enableShaderReadUsage: gles && samples == 1,
        );
      } catch (_) {
        _transient = false;
      }
    }
    throw StateError('vmap: no texture for the map pass');
  }

  static const _small = 4;

  /// A texture of a few pixels in the map's format.
  gpu.Texture smallTexture() =>
      makeTexture(gpu.StorageMode.devicePrivate, _small, _small, format: color);

  /// A target of a few pixels that begins passes like the map's, to draw in
  /// what nobody is to see.
  PassTarget smallTarget() {
    gpu.Texture made(gpu.PixelFormat format, int samples) =>
        scratch(_small, _small, format, samples);
    final deep = gpu.gpuContext.defaultDepthStencilFormat;
    final depth = made(deep, 1);
    late final sampled = (samples: made(color, 4), depth: made(deep, 4));
    return PassTarget.asking(
      smallTexture(),
      depth: () => depth,
      multisampled: () => sampled,
    );
  }

  /// [d]'s data on the GPU, stamped as drawn this frame. The engine hands
  /// over only tiles it uploaded, so this is null only for a tile with
  /// nothing for the GPU.
  TileGpu? drawn(TileDraw d) => switch (d.tile.rendererData) {
    final TileGpu data when data.groundReady => data..drawnFrame = heap.frame,
    _ => null,
  };
}
