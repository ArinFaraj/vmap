import 'dart:math' as math;
import 'dart:typed_data';

import 'package:vector_math/vector_math_64.dart';
import 'package:vmap/custom_layer.dart';

import 'gltf.dart';
import 'model.dart';
import 'standing.dart';

/// A model on the GPU.
class Drawing {
  Drawing(ShaderLibrary shaders, this.model, List<Pixels> pictures)
    : _pipelines = _Pipelines(shaders) {
    final textures = [for (final picture in pictures) _texture(picture)];
    final white = _texture((
      width: 1,
      height: 1,
      levels: [
        Uint8List.fromList(const [255, 255, 255, 255]),
      ],
    ));
    for (final mesh in model.meshes) {
      _parts.add(_Part(mesh, textures, white));
    }
  }

  final Model model;
  final _Pipelines _pipelines;
  final List<_Part> _parts = [];

  bool get blended => _parts.last.material.blended;

  late BufferView _places, _scene, _shade, _sheet;
  late final _Fallen _fallen = _Fallen(_pipelines, model);
  int _count = 0, _shaded = 0;

  static Texture _texture(Pixels picture) {
    final (:width, :height, :levels) = picture;
    final count = math.min(Texture.fullMipCount(width, height), levels.length);
    final texture = gpuContext.createTexture(
      StorageMode.hostVisible,
      width,
      height,
      enableRenderTargetUsage: false,
      mipLevelCount: count,
    );
    for (var level = 0; level < count; level++) {
      texture.overwrite(ByteData.sublistView(levels[level]), mipLevel: level);
    }
    return texture;
  }

  /// Hands the GPU where the models of [standing] stand in [frame].
  void ready(VmapCustomFrame frame, Standing standing) {
    _count = standing.count;
    _shaded = standing.shaded;
    if (_count == 0) return;
    BufferView block(List<double> numbers) =>
        frame.uniform(ByteData.sublistView(Float32List.fromList(numbers)));
    final (sun, sky, ground) = lightOf(frame);
    _places = frame.uniform(standing.bytes);
    _scene = block([
      ...sun.storage,
      0,
      ...sky.storage,
      0,
      ...ground.storage,
      0,
    ]);
    for (final part in _parts) {
      part.info = block(part.numbers);
    }
    if (_shaded == 0) return;
    _fallen.lay(frame.sunDirection.z, _parts, frame);
    final share = _bright(sun) / math.max(_bright(sun) + _bright(sky), 1e-6);
    final shade = math.min(1.0, _bright(sky) * 2.2);
    _shade = block([0.11 * shade, 0.165 * shade, 0.29 * shade, 0.78 * share]);
    _sheet = block([
      ...model.middle.storage, _fallen.span, //
      _fallen.reach, _Fallen.across + 0.0, _Fallen.down + 0.0, 0,
    ]);
  }

  static double _bright(Vector3 light) =>
      light.x * 0.2126 + light.y * 0.7152 + light.z * 0.0722;

  /// The linear light of the sun, the sky and the ground: the style's light as
  /// it falls on a white building.
  static (Vector3, Vector3, Vector3) lightOf(VmapCustomFrame frame) {
    double linear(double part) => math.pow(part, 2.2).toDouble();
    final color = frame.sunColor;
    final full = Vector3(linear(color.r), linear(color.g), linear(color.b));
    final shade = full * linear(1 - frame.sunIntensity);
    return (full - shade, shade, shade);
  }

  void draw(RenderPass pass, {required bool shadows}) {
    if (_count == 0) return;
    if (shadows && _shaded > 0) _drawShadows(pass);
    final p = _pipelines;
    pass
      ..bindPipeline(p.model)
      ..bindVertexBuffer(_places, slot: 1)
      ..bindUniform(p.scene, _scene)
      ..setWindingOrder(WindingOrder.counterClockwise);
    for (final part in _parts) {
      final material = part.material;
      pass
        ..setColorBlendEnable(material.blended)
        ..setDepthWriteEnable(!material.blended)
        ..setCullMode(material.bothSides ? CullMode.none : CullMode.backFace)
        ..bindVertexBuffer(part.vertices)
        ..bindIndexBuffer(part.indices, part.indexType)
        ..bindUniform(p.material, part.info)
        ..bindTexture(p.baseMap, part.base.$1, sampler: part.base.$2)
        ..bindTexture(p.surfaceMap, part.surface.$1, sampler: part.surface.$2)
        ..bindTexture(
          p.emissiveMap,
          part.emissive.$1,
          sampler: part.emissive.$2,
        )
        ..drawIndexed(part.indexCount, instanceCount: _count);
    }
  }

  void _drawShadows(RenderPass pass) {
    final p = _pipelines;
    pass
      ..setDepthWriteEnable(false)
      ..bindPipeline(p.shadow)
      ..bindVertexBuffer(p.corners)
      ..bindVertexBuffer(_places, slot: 1)
      ..bindUniform(p.sheet, _sheet)
      ..bindUniform(p.shade, _shade)
      ..bindTexture(p.fallen, _fallen.pictures!, sampler: _soft)
      ..draw(6, instanceCount: _shaded)
      ..clearBindings();
  }

  static final _soft = SamplerOptions(
    minFilter: MinMagFilter.linear,
    magFilter: MinMagFilter.linear,
  );
}

/// The model's shadow for the sun from each side, drawn once: a place picks
/// the two nearest the way it is turned.
class _Fallen {
  _Fallen(this._pipelines, this._model);

  final _Pipelines _pipelines;
  final Model _model;

  static const across = 8, down = 4, _side = 128;

  Texture? pictures;

  /// How far the shadow of a metre of height reaches, and how many metres a
  /// picture shows on each side of the middle.
  double reach = 0, span = 1;
  double _rise = double.nan;

  /// Draws the pictures for a sun whose way has [rise] of its length upwards,
  /// where they are not of that sun already.
  void lay(double rise, List<_Part> parts, VmapCustomFrame frame) {
    // A lower sun throws no longer shadows.
    rise = rise.clamp(0.3, 1.0);
    if ((rise - _rise).abs() < 0.005) return;
    _rise = rise;
    reach = math.sqrt(1 - rise * rise) / rise;
    span = _model.radius / rise * 1.05;
    final texture = pictures ??= gpuContext.createTexture(
      StorageMode.devicePrivate,
      across * _side,
      down * _side,
    );
    final commands = gpuContext.createCommandBuffer();
    final pass = commands.createRenderPass(
      RenderTarget.singleColor(ColorAttachment(texture: texture)),
    );
    final ways = Float32List.fromList([
      for (var i = 0; i < across * down; i++) ...[
        math.cos(i / (across * down) * 2 * math.pi) * reach,
        math.sin(i / (across * down) * 2 * math.pi) * reach,
        (i % across * 2 + 1) / across - 1,
        1 - (i ~/ across * 2 + 1) / down,
        1 / (span * across),
        -1 / (span * down),
      ],
    ]);
    final p = _pipelines;
    pass
      ..bindPipeline(p.fall)
      ..setColorBlendEnable(false)
      ..setCullMode(CullMode.none)
      ..bindVertexBuffer(frame.uniform(ByteData.sublistView(ways)), slot: 1)
      ..bindUniform(
        p.fallInfo,
        frame.uniform(
          ByteData.sublistView(
            Float32List.fromList([..._model.middle.storage, 0]),
          ),
        ),
      );
    for (final part in parts) {
      if (part.material.blended) continue;
      pass
        ..bindVertexBuffer(part.vertices)
        ..bindIndexBuffer(part.indices, part.indexType)
        ..drawIndexed(part.indexCount, instanceCount: across * down);
    }
    commands.submit();
  }
}

/// One material's mesh.
class _Part {
  _Part(ModelMesh mesh, List<Texture> textures, Texture white)
    : material = mesh.material,
      indexCount = mesh.indexCount,
      indexType = mesh.indices is Uint16List
          ? IndexType.int16
          : IndexType.int32,
      vertices = _view(ByteData.sublistView(mesh.vertices)),
      indices = _view(ByteData.sublistView(mesh.indices)) {
    (Texture, SamplerOptions) worn(ModelTexture? texture) {
      if (texture == null) return (white, SamplerOptions());
      SamplerAddressMode past(bool repeat) =>
          repeat ? SamplerAddressMode.repeat : SamplerAddressMode.clampToEdge;
      return (
        textures[texture.image],
        SamplerOptions(
          minFilter: MinMagFilter.linear,
          magFilter: texture.smooth
              ? MinMagFilter.linear
              : MinMagFilter.nearest,
          mipFilter: MipFilter.linear,
          widthAddressMode: past(texture.repeatX),
          heightAddressMode: past(texture.repeatY),
        ),
      );
    }

    base = worn(material.baseMap);
    surface = worn(material.surfaceMap);
    emissive = worn(material.emissiveMap);
    numbers = [
      ...material.base,
      ...material.emissive, material.unlit ? 1 : 0,
      material.metalness, material.roughness, material.cutoff, //
      material.bothSides ? 1 : 0,
      material.blended ? 0 : 1, material.occlusion, 0, 0,
    ];
  }

  static BufferView _view(ByteData bytes) => BufferView(
    gpuContext.createDeviceBufferWithCopy(bytes),
    offsetInBytes: 0,
    lengthInBytes: bytes.lengthInBytes,
  );

  final ModelMaterial material;
  final BufferView vertices, indices;
  final int indexCount;
  final IndexType indexType;
  late final (Texture, SamplerOptions) base, surface, emissive;

  /// The material as the shader reads it, and this frame's copy of it.
  late final List<double> numbers;
  late BufferView info;
}

class _Pipelines {
  _Pipelines(this._shaders);

  final ShaderLibrary _shaders;

  Shader _shader(String name) =>
      _shaders[name] ?? (throw StateError('no shader $name in the bundle'));

  static const _bytes = Standing.floats * 4;

  static VertexBuffer _corners(List<(String, VertexFormat, int)> attributes) =>
      VertexBuffer(
        strideInBytes: ModelMesh.floats * 4,
        attributes: _attributes(attributes),
      );

  static VertexBuffer _each(List<(String, VertexFormat, int)> more) =>
      VertexBuffer(
        strideInBytes: _bytes,
        stepMode: VertexStepMode.instance,
        attributes: _attributes([
          ('clip_x', VertexFormat.float32x4, 0),
          ('clip_y', VertexFormat.float32x4, 16),
          ('clip_z', VertexFormat.float32x4, 32),
          ('clip_w', VertexFormat.float32x4, 48),
          ('sun', VertexFormat.float32x3, 64),
          ('up', VertexFormat.float32x3, 76),
          ...more,
        ]),
      );

  static List<VertexAttribute> _attributes(
    List<(String, VertexFormat, int)> attributes,
  ) => [
    for (final (name, format, offset) in attributes)
      VertexAttribute(name: name, format: format, offsetInBytes: offset),
  ];

  static const _position = ('position', VertexFormat.float32x3, 0);

  late final Shader _modelVertex = _shader('ModelVertex'),
      _modelFragment = _shader('ModelFragment'),
      _fallVertex = _shader('FallVertex'),
      _shadowVertex = _shader('ShadowVertex'),
      _shadowFragment = _shader('ShadowFragment');

  late final RenderPipeline model = gpuContext.createRenderPipeline(
    _modelVertex,
    _modelFragment,
    vertexLayout: VertexLayout(
      buffers: [
        _corners(const [
          _position,
          ('normal', VertexFormat.float32x3, 12),
          ('uv', VertexFormat.float32x2, 24),
          ('color', VertexFormat.float32x4, 32),
        ]),
        _each(const [
          ('eye', VertexFormat.float32x3, 88),
          ('tint', VertexFormat.float32x4, 100),
        ]),
      ],
    ),
  );
  late final UniformSlot scene = _modelFragment.getUniformSlot('SceneInfo'),
      material = _modelFragment.getUniformSlot('MaterialInfo'),
      baseMap = _modelFragment.getUniformSlot('base_map'),
      surfaceMap = _modelFragment.getUniformSlot('surface_map'),
      emissiveMap = _modelFragment.getUniformSlot('emissive_map');

  late final RenderPipeline fall = gpuContext.createRenderPipeline(
    _fallVertex,
    _shader('FallFragment'),
    vertexLayout: VertexLayout(
      buffers: [
        _corners(const [_position]),
        VertexBuffer(
          strideInBytes: 24,
          stepMode: VertexStepMode.instance,
          attributes: _attributes(const [
            ('reach', VertexFormat.float32x2, 0),
            ('place', VertexFormat.float32x4, 8),
          ]),
        ),
      ],
    ),
  );
  late final UniformSlot fallInfo = _fallVertex.getUniformSlot('FallInfo');

  late final RenderPipeline shadow = gpuContext.createRenderPipeline(
    _shadowVertex,
    _shadowFragment,
    vertexLayout: VertexLayout(
      buffers: [
        const VertexBuffer(
          strideInBytes: 8,
          attributes: [
            VertexAttribute(name: 'corner', format: VertexFormat.float32x2),
          ],
        ),
        _each(const [('lift', VertexFormat.float32x2, 116)]),
      ],
    ),
  );
  late final UniformSlot sheet = _shadowVertex.getUniformSlot('ShadowInfo'),
      shade = _shadowFragment.getUniformSlot('ShadeInfo'),
      fallen = _shadowFragment.getUniformSlot('fallen');

  late final BufferView corners = _Part._view(
    ByteData.sublistView(
      Float32List.fromList(const [-1, -1, 1, -1, 1, 1, -1, -1, 1, 1, -1, 1]),
    ),
  );
}
