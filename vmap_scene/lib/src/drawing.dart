import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show listEquals, visibleForTesting;
import 'package:vector_math/vector_math_64.dart';
import 'package:vmap/custom_layer.dart';

import 'gltf.dart';
import 'model.dart';
import 'motion.dart';
import 'poses.dart';
import 'standing.dart';

/// A model on the GPU.
class Drawing {
  Drawing._(this._pipelines, this.model, List<Pixels> pictures) {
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
    if (model.motion case final motion?) _bones = _Bones(motion);
  }

  /// Draws [model] with the shaders in [bundle].
  static Future<Drawing> of(
    String bundle,
    Model model,
    List<Pixels> pictures,
  ) async => Drawing._(await _Pipelines.of(bundle), model, pictures);

  final Model model;
  final _Pipelines _pipelines;

  /// To tell which models share theirs.
  @visibleForTesting
  Object get pipelines => _pipelines;
  final List<_Part> _parts = [];
  _Bones? _bones;

  bool get blended => _parts.last.material.blended;

  late BufferView _places, _scene, _shade, _sheet, _poses;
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
  void ready(
    VmapCustomFrame frame,
    Standing standing, {
    required bool shadows,
    Poses? poses,
  }) {
    _count = standing.count;
    _shaded = shadows ? standing.shaded : 0;
    if (_count == 0) return;
    BufferView block(List<double> numbers) =>
        frame.uniform(ByteData.sublistView(Float32List.fromList(numbers)));
    final sun = frame.sunLight, sky = frame.skyLight;
    _places = frame.uniform(standing.bytes);
    // The built in styles light the lowest floors by night: so are models.
    final night = (1 - _bright(sky) / 0.1).clamp(0.0, 1.0);
    _scene = block([
      ...sun.storage,
      0,
      ...sky.storage,
      0,
      ...frame.groundLight.storage,
      0,
      0.19 * night,
      0.10 * night,
      0.045 * night,
      0,
    ]);
    for (final part in _parts) {
      part.info = block(part.numbers);
    }
    final bones = _bones;
    bones?.info = block(bones.size);
    if (_shaded > 0) {
      _fallen.lay(frame.sunDirection.z, _parts, frame, bones);
      if (bones != null) {
        _fallen.layOwn(_parts, frame, bones, standing, poses!, _shaded);
      }
    }
    // The pictures of the shadows are given out above.
    if (bones != null) {
      _poses = frame.uniform(ByteData.sublistView(poses!.numbers));
    }
    if (_shaded == 0) return;
    final share = _bright(sun) / math.max(_bright(sun) + _bright(sky), 1e-6);
    final shade = math.min(1.0, _bright(sky) * 2.2);
    _shade = block([0.11 * shade, 0.165 * shade, 0.29 * shade, 0.78 * share]);
    _sheet = block([
      ...model.middle.storage, _fallen.span, //
      _fallen.reach, _Fallen.across + 0.0, _Fallen.down + 0.0, 0,
    ]);
  }

  /// What [warmUp] draws with for the first time in each frame: the pictures of
  /// the shadows, a shadow, and the model.
  static const _steps = 3;
  int _warmed = 0;

  /// Whether [warmUp] has drawn with all that [draw] does.
  bool get isWarm => _warmed == _steps;

  /// Draws a model without a size where nobody sees it, with a part of its
  /// pipelines each time, before the first one that is seen.
  void warmUp(VmapCustomFrame frame, {required bool shadows, Poses? poses}) {
    // What this hands the GPU is only there for this frame.
    ready(
      frame,
      Standing.nowhere(),
      shadows: shadows,
      poses: poses?..standStill(),
    );
    switch (_warmed++) {
      case 1 when shadows:
        frame.warmUp(_drawShadows);
      case 2:
        frame.warmUp(draw);
    }
    _count = 0;
  }

  static double _bright(Vector3 light) =>
      light.x * 0.2126 + light.y * 0.7152 + light.z * 0.0722;

  void draw(RenderPass pass) {
    if (_count == 0) return;
    if (_shaded > 0) _drawShadows(pass);
    pass.setWindingOrder(WindingOrder.counterClockwise);
    _Worn? worn;
    for (final part in _parts) {
      final material = part.material;
      final p = part.normal == null ? _pipelines.plain : _pipelines.bumps;
      if (!identical(worn, p)) {
        if (worn != null) pass.clearBindings();
        worn = p;
        pass
          ..bindPipeline(_bones == null ? p.still : p.moving)
          ..bindVertexBuffer(_places, slot: 1)
          ..bindUniform(p.scene, _scene);
        _bones?.bind(pass, p.poseInfo, p.poses, _poses);
      }
      if (part.normal case (final texture, final sampler)?) {
        pass.bindTexture(p.normalMap, texture, sampler: sampler);
      }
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
    final p = _pipelines, moving = _bones != null;
    final slots = moving ? p.shadowMoving : p.shadow;
    pass
      ..setDepthWriteEnable(false)
      ..bindPipeline(slots.pipeline)
      ..bindVertexBuffer(p.corners)
      ..bindVertexBuffer(_places, slot: 1)
      ..bindUniform(slots.sheet, _sheet)
      ..bindUniform(slots.shade, _shade)
      ..bindTexture(slots.fallen, _fallen.pictures!, sampler: _soft);
    if (moving) {
      pass
        ..bindVertexBuffer(_poses, slot: 2)
        ..bindTexture(
          slots.own,
          _fallen.own ?? _fallen.pictures!,
          sampler: _soft,
        );
    }
    pass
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

  /// Shadows of poses, one for each of the largest models that play something.
  Texture? own;
  Float32List _ownOf = Float32List(0);

  /// The most corners drawn a frame for [own].
  static const _mostCorners = 400000;

  /// How far the shadow of a metre of height reaches, and how many metres a
  /// picture shows on each side of the middle.
  double reach = 0, span = 1;
  double _rise = double.nan;

  /// Draws the pictures for a sun whose way has [rise] of its length upwards,
  /// where they are not of that sun already.
  void lay(
    double rise,
    List<_Part> parts,
    VmapCustomFrame frame,
    _Bones? bones,
  ) {
    // A lower sun throws no longer shadows.
    rise = rise.clamp(0.3, 1.0);
    if ((rise - _rise).abs() < 0.005) return;
    _rise = rise;
    reach = math.sqrt(1 - rise * rise) / rise;
    span = _model.radius / rise * 1.05;
    final texture = pictures ??= _picture();
    const many = across * down;
    _draw(
      texture,
      Float32List.fromList([
        for (var i = 0; i < many; i++) ...[
          math.cos(i / many * 2 * math.pi) * reach,
          math.sin(i / many * 2 * math.pi) * reach,
          ..._placeOf(i),
          if (bones != null) ...const [0, 0, 0, 0],
        ],
      ]),
      many,
      parts,
      frame,
      bones,
    );
    _ownOf = Float32List(0);
  }

  /// Draws a picture for each of the largest of the first [shaded] models of
  /// [standing] that is not in the pose of its file, and notes in [poses]
  /// which is whose.
  void layOwn(
    List<_Part> parts,
    VmapCustomFrame frame,
    _Bones bones,
    Standing standing,
    Poses poses,
    int shaded,
  ) {
    final corners = parts.fold(0, (sum, part) => sum + part.indexCount);
    final most = (_mostCorners ~/ corners).clamp(1, across * down);
    final numbers = poses.numbers;
    final played = [
      for (var i = 0; i < shaded; i++)
        if (numbers[i * Poses.floats] > 0) i,
    ];
    if (played.length > most) {
      played
        ..sort(
          (a, b) =>
              standing.order[b].pixels.compareTo(standing.order[a].pixels),
        )
        ..length = most;
    }
    if (played.isEmpty) return;
    final each = Float32List(played.length * 10);
    for (final (tile, i) in played.indexed) {
      final (sun, up) = standing.skyOf(i);
      final ahead = (Vector3(0, 0, 1) - up * up.z)..z += 0.0001;
      ahead.normalize();
      final left = up.cross(ahead);
      final x = sun.dot(left), y = sun.dot(ahead);
      final far = math.sqrt(x * x + y * y);
      final at = i * Poses.floats;
      each
        ..[tile * 10] = (far > 0.0001 ? x / far : 1) * reach
        ..[tile * 10 + 1] = (far > 0.0001 ? y / far : 0) * reach
        ..setAll(tile * 10 + 2, _placeOf(tile))
        ..setRange(tile * 10 + 6, tile * 10 + 9, numbers, at);
      numbers[at + 3] = tile.toDouble();
    }
    if (listEquals(each, _ownOf)) return;
    _ownOf = each;
    _draw(own ??= _picture(), each, played.length, parts, frame, bones);
  }

  static Texture _picture() => gpuContext.createTexture(
    StorageMode.devicePrivate,
    across * _side,
    down * _side,
  );

  /// The middle of picture [i] and the size of a metre in it.
  List<double> _placeOf(int i) => [
    (i % across * 2 + 1) / across - 1,
    1 - (i ~/ across * 2 + 1) / down,
    1 / (span * across),
    -1 / (span * down),
  ];

  void _draw(
    Texture texture,
    Float32List each,
    int count,
    List<_Part> parts,
    VmapCustomFrame frame,
    _Bones? bones,
  ) {
    final commands = gpuContext.createCommandBuffer();
    final pass = commands.createRenderPass(
      RenderTarget.singleColor(ColorAttachment(texture: texture)),
    );
    final slots = bones == null ? _pipelines.fall : _pipelines.fallMoving;
    final view = frame.uniform(ByteData.sublistView(each));
    pass
      ..bindPipeline(slots.pipeline)
      ..setColorBlendEnable(false)
      ..setCullMode(CullMode.none)
      ..bindVertexBuffer(view, slot: 1)
      ..bindUniform(
        slots.info,
        frame.uniform(
          ByteData.sublistView(
            Float32List.fromList([..._model.middle.storage, 0]),
          ),
        ),
      );
    bones?.bind(pass, slots.poseInfo, slots.poses, null);
    for (final part in parts) {
      if (part.material.blended) continue;
      pass
        ..bindVertexBuffer(part.vertices)
        ..bindIndexBuffer(part.indices, part.indexType)
        ..drawIndexed(part.indexCount, instanceCount: count);
    }
    commands.submit();
  }
}

/// Every pose of a model on the GPU.
class _Bones {
  factory _Bones(Motion motion) {
    final texels = motion.matrices.length ~/ 4;
    final across = math.min(_across, texels);
    final down = (texels / across).ceil();
    final numbers = Float32List(across * down * 4)..setAll(0, motion.matrices);
    return _Bones._(
      gpuContext.createTexture(
        StorageMode.hostVisible,
        across,
        down,
        format: PixelFormat.r32g32b32a32Float,
        enableRenderTargetUsage: false,
      )..overwrite(ByteData.sublistView(numbers)),
      [across.toDouble(), down.toDouble(), 0, 0],
    );
  }

  _Bones._(this._texture, this.size);

  /// Whole bones, of three texels each.
  static const _across = 1536;

  final Texture _texture;
  final List<double> size;
  late BufferView info;

  void bind(
    RenderPass pass,
    UniformSlot infoAt,
    UniformSlot posesAt,
    BufferView? each,
  ) {
    pass
      ..bindUniform(infoAt, info)
      ..bindTexture(posesAt, _texture, sampler: _exact);
    if (each != null) pass.bindVertexBuffer(each, slot: 2);
  }

  static final _exact = SamplerOptions(
    minFilter: MinMagFilter.nearest,
    magFilter: MinMagFilter.nearest,
  );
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
      SamplerAddressMode past(Edge edge) => switch (edge) {
        Edge.clamp => SamplerAddressMode.clampToEdge,
        Edge.repeat => SamplerAddressMode.repeat,
        Edge.mirror => SamplerAddressMode.mirror,
      };
      return (
        textures[texture.image],
        SamplerOptions(
          minFilter: MinMagFilter.linear,
          magFilter: texture.smooth
              ? MinMagFilter.linear
              : MinMagFilter.nearest,
          mipFilter: MipFilter.linear,
          widthAddressMode: past(texture.x),
          heightAddressMode: past(texture.y),
        ),
      );
    }

    base = worn(material.baseMap);
    surface = worn(material.surfaceMap);
    emissive = worn(material.emissiveMap);
    normal = material.normalMap == null || material.unlit
        ? null
        : worn(material.normalMap);
    numbers = [
      ...material.base,
      ...material.emissive, material.unlit ? 1 : 0,
      material.metalness, material.roughness, material.cutoff, //
      material.bothSides ? 1 : 0,
      material.blended ? 0 : 1, material.occlusion, material.through, //
      material.bumps,
      material.tinted ? 1 : 0, 0, 0, 0, //
      if (normal != null) ...[
        ...material.bumpPlace.take(3), 0, //
        ...material.bumpPlace.skip(3), 0,
      ],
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
  late final (Texture, SamplerOptions)? normal;

  /// The material as the shader reads it, and this frame's copy of it.
  late final List<double> numbers;
  late BufferView info;
}

/// What models are drawn with, the same for all of them.
class _Pipelines {
  _Pipelines._(this._shaders);

  static final Expando<Map<String, Future<_Pipelines>>> _made = Expando();

  /// Those of the shaders in [bundle], made once for each GPU context: a
  /// browser can take one back, and all that was made in it.
  static Future<_Pipelines> of(String bundle) {
    final made = _made[gpuContext] ??= {};
    return made[bundle] ??= () async {
      try {
        final shaders = await loadShaderLibraryAsync(bundle);
        if (shaders == null) throw StateError('no shader bundle at $bundle');
        return _Pipelines._(shaders);
      } catch (_) {
        unawaited(made.remove(bundle));
        rethrow;
      }
    }();
  }

  final ShaderLibrary _shaders;

  Shader _shader(String name) =>
      _shaders[name] ?? (throw StateError('no shader $name in the bundle'));

  static const _bytes = Standing.floats * 4;

  static VertexBuffer _corners(
    List<(String, VertexFormat, int)> attributes, {
    required bool moving,
  }) => VertexBuffer(
    strideInBytes: (ModelMesh.still + (moving ? 4 : 0)) * 4,
    attributes: _attributes([
      ...attributes,
      if (moving) ('bones', VertexFormat.float32x4, ModelMesh.still * 4),
    ]),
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

  static final _pose = VertexBuffer(
    strideInBytes: Poses.floats * 4,
    stepMode: VertexStepMode.instance,
    attributes: _attributes(const [('pose', VertexFormat.float32x4, 0)]),
  );

  static List<VertexAttribute> _attributes(
    List<(String, VertexFormat, int)> attributes,
  ) => [
    for (final (name, format, offset) in attributes)
      VertexAttribute(name: name, format: format, offsetInBytes: offset),
  ];

  static const _lift = ('lift', VertexFormat.float32x3, 116);
  static const _position = ('position', VertexFormat.float32x3, 0);

  late final Shader _still = _shader('ModelVertex'),
      _moving = _shader('ModelMovingVertex');

  RenderPipeline _model(Shader fragment, {required bool moving}) =>
      gpuContext.createRenderPipeline(
        moving ? _moving : _still,
        fragment,
        vertexLayout: VertexLayout(
          buffers: [
            _corners(const [
              _position,
              ('normal', VertexFormat.float32x3, 12),
              ('uv', VertexFormat.float32x2, 24),
              ('color', VertexFormat.float32x4, 32),
            ], moving: moving),
            _each(const [
              ('eye', VertexFormat.float32x3, 88),
              ('tint', VertexFormat.float32x4, 100),
              _lift,
            ]),
            if (moving) _pose,
          ],
        ),
      );

  /// Materials without a normal map, and with one.
  late final _Worn plain = _Worn(this, _shader('ModelFragment')),
      bumps = _Worn(this, _shader('ModelBumpsFragment'));

  late final _Fall fall = _Fall(this, _shader('FallVertex'), moving: false),
      fallMoving = _Fall(this, _shader('FallMovingVertex'), moving: true);

  late final _Shadow shadow = _Shadow(
        _shader('ShadowVertex'),
        _shader('ShadowFragment'),
        moving: false,
      ),
      shadowMoving = _Shadow(
        _shader('ShadowMovingVertex'),
        _shader('ShadowMovingFragment'),
        moving: true,
      );

  late final BufferView corners = _Part._view(
    ByteData.sublistView(
      Float32List.fromList(const [-1, -1, 1, -1, 1, 1, -1, -1, 1, 1, -1, 1]),
    ),
  );
}

/// How a material is drawn, on a model that moves and on one that does not.
class _Worn {
  _Worn(this._all, this._fragment);

  final _Pipelines _all;
  final Shader _fragment;

  late final RenderPipeline still = _all._model(_fragment, moving: false),
      moving = _all._model(_fragment, moving: true);
  late final UniformSlot scene = _fragment.getUniformSlot('SceneInfo'),
      material = _fragment.getUniformSlot('MaterialInfo'),
      baseMap = _fragment.getUniformSlot('base_map'),
      surfaceMap = _fragment.getUniformSlot('surface_map'),
      emissiveMap = _fragment.getUniformSlot('emissive_map'),
      normalMap = _fragment.getUniformSlot('normal_map'),
      poseInfo = _all._moving.getUniformSlot('PoseInfo'),
      poses = _all._moving.getUniformSlot('poses');
}

/// How a model is laid flat for its shadow.
class _Fall {
  _Fall(_Pipelines all, this._vertex, {required bool moving})
    : pipeline = gpuContext.createRenderPipeline(
        _vertex,
        all._shader('FallFragment'),
        vertexLayout: VertexLayout(
          buffers: [
            _Pipelines._corners(const [_Pipelines._position], moving: moving),
            VertexBuffer(
              strideInBytes: moving ? 40 : 24,
              stepMode: VertexStepMode.instance,
              attributes: _Pipelines._attributes([
                ('reach', VertexFormat.float32x2, 0),
                ('place', VertexFormat.float32x4, 8),
                if (moving) ('pose', VertexFormat.float32x4, 24),
              ]),
            ),
          ],
        ),
      );

  final Shader _vertex;
  final RenderPipeline pipeline;
  late final UniformSlot info = _vertex.getUniformSlot('FallInfo'),
      poseInfo = _vertex.getUniformSlot('PoseInfo'),
      poses = _vertex.getUniformSlot('poses');
}

/// How a shadow is laid on the ground.
class _Shadow {
  _Shadow(this._vertex, this._fragment, {required bool moving})
    : pipeline = gpuContext.createRenderPipeline(
        _vertex,
        _fragment,
        vertexLayout: VertexLayout(
          buffers: [
            const VertexBuffer(
              strideInBytes: 8,
              attributes: [
                VertexAttribute(name: 'corner', format: VertexFormat.float32x2),
              ],
            ),
            _Pipelines._each(const [_Pipelines._lift]),
            if (moving) _Pipelines._pose,
          ],
        ),
      );

  final Shader _vertex, _fragment;
  final RenderPipeline pipeline;
  late final UniformSlot sheet = _vertex.getUniformSlot('ShadowInfo'),
      shade = _fragment.getUniformSlot('ShadeInfo'),
      fallen = _fragment.getUniformSlot('fallen'),
      own = _fragment.getUniformSlot('own_fallen');
}
