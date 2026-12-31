import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;

import 'gpu_buffers.dart' show BuildingGpu;
import '../tiles/built_tile.dart';
import '../tiles/gpu_stream.dart';
import 'gpu_shim/gpu.dart' as gpu;

/// The render pipelines vmap's shader bundle makes, with the uniform slots
/// each draws with.
class GpuPipelines {
  GpuPipelines(this._library) {
    _mapVertex = shader('MapVertex');
    _mapFragment = shader('MapFragment');
    flatFrame = _mapVertex.getUniformSlot('FrameInfo');
    flatSlots = _mapVertex.getUniformSlot('SlotInfo');
    flatDem = _mapVertex.getUniformSlot('DemInfo');
    flatHeightsSlot = _mapVertex.getUniformSlot('heights');
    flatFrag = _mapFragment.getUniformSlot('FragInfo');
    flatSprites = _mapFragment.getUniformSlot('sprite_sheet');
    flatRamp = _mapFragment.getUniformSlot('gradient_ramp');

    _buildingVertex = shader('BuildingVertex');
    _buildingFragment = shader('BuildingFragment');
    buildingFrame = _buildingVertex.getUniformSlot('FrameInfo');
    buildingDem = _buildingVertex.getUniformSlot('DemInfo');
    buildingHeights = _buildingVertex.getUniformSlot('heights');
    buildingPatterns = _buildingVertex.getUniformSlot('PatternInfo');
    buildingSheet = _buildingFragment.getUniformSlot('SheetInfo');
    buildingSprites = _buildingFragment.getUniformSlot('sprite_sheet');

    _standVertex = shader('StandVertex');
    standFrame = _standVertex.getUniformSlot('FrameInfo');
    standDem = _standVertex.getUniformSlot('DemInfo');
    standHeights = _standVertex.getUniformSlot('heights');

    _cityVertex = shader('CityVertex');
    _cityFragment = shader('CityFragment');
    cityFrame = _cityVertex.getUniformSlot('FrameInfo');
    cityDem = _cityVertex.getUniformSlot('DemInfo');
    cityHeights = _cityVertex.getUniformSlot('heights');
    cityLook = _cityFragment.getUniformSlot('LookInfo');
    cityCast = _cityFragment.getUniformSlot('cast_map');
    citySoft = _cityFragment.getUniformSlot('soft_map');

    _castVertex = shader('CastVertex');
    _castFragment = shader('CastFragment');
    castInfo = _castVertex.getUniformSlot('CastInfo');

    _softenFragment = shader('SoftenFragment');
    softenInfo = _softenFragment.getUniformSlot('SoftenInfo');
    softenCast = _softenFragment.getUniformSlot('cast_map');
    softenTop = _softenFragment.getUniformSlot('top_map');

    _lightVertex = shader('LightVertex');
    _lightFragment = shader('LightFragment');
    lightScreen = _lightVertex.getUniformSlot('ScreenInfo');
    lightLook = _lightFragment.getUniformSlot('LookInfo');
    lightSoft = _lightFragment.getUniformSlot('soft_map');

    _groundVertex = shader('TerrainVertex');
    _groundFragment = shader('TerrainFragment');
    groundFrame = _groundVertex.getUniformSlot('FrameInfo');
    groundDem = _groundVertex.getUniformSlot('DemInfo');
    groundHeights = _groundVertex.getUniformSlot('heights');
    groundDrape = _groundFragment.getUniformSlot('drape');

    _hillshadeFragment = shader('HillshadeFragment');
    hillshadeInfo = _hillshadeFragment.getUniformSlot('ShadeInfo');
    hillshadeSlopes = _hillshadeFragment.getUniformSlot('slopes');

    _globeVertex = shader('GlobeVertex');
    _globeFragment = shader('GlobeFragment');
    globeFrame = _globeVertex.getUniformSlot('FrameInfo');
    globeDrape = _globeFragment.getUniformSlot('drape');

    _globeGroundVertex = shader('GlobeGroundVertex');
    _globeGroundFragment = shader('GlobeGroundFragment');
    globeGroundFrame = _globeGroundVertex.getUniformSlot('FrameInfo');
    globeGroundDem = _globeGroundVertex.getUniformSlot('DemInfo');
    globeGroundHeights = _globeGroundVertex.getUniformSlot('heights');
    globeGroundDrape = _globeGroundFragment.getUniformSlot('drape');
    globeGroundFog = _globeGroundFragment.getUniformSlot('FogInfo');

    _stencilVertex = shader('StencilVertex');
    _stencilFragment = shader('StencilFragment');
    stencilFrame = _stencilVertex.getUniformSlot('FrameInfo');

    _heatVertex = shader('HeatVertex');
    _heatFragment = shader('HeatFragment');
    heatInfo = _heatFragment.getUniformSlot('HeatInfo');
    heatDensity = _heatFragment.getUniformSlot('density');
    heatRamp = _heatFragment.getUniformSlot('ramp');

    _compositeFragment = shader('CompositeFragment');
    compositeInfo = _compositeFragment.getUniformSlot('CompositeInfo');
    compositeLayer = _compositeFragment.getUniformSlot('layer');

    _skyVertex = shader('SkyVertex');
    skyPlace = _skyVertex.getUniformSlot('SkyPlace');
    _globeSkyFragment = shader('GlobeSkyFragment');
    globeSkyInfo = _globeSkyFragment.getUniformSlot('SkyInfo');
    _airFragment = shader('AirFragment');
    airInfo = _airFragment.getUniformSlot('AirInfo');

    _fogVertex = shader('FogVertex');
    _fogFragment = shader('FogFragment');
    fogPlace = _fogVertex.getUniformSlot('FogPlace');
    fogInfo = _fogFragment.getUniformSlot('FogInfo');
  }

  final gpu.ShaderLibrary _library;

  /// The shader called [name] in the bundle.
  gpu.Shader shader(String name) =>
      _library[name] ?? (throw StateError('the shader bundle lacks $name'));

  late final gpu.Shader _cityVertex,
      _cityFragment,
      _castVertex,
      _castFragment,
      _softenFragment,
      _lightVertex,
      _lightFragment;
  late final gpu.UniformSlot cityFrame,
      cityDem,
      cityHeights,
      cityLook,
      cityCast,
      citySoft,
      castInfo,
      softenInfo,
      softenCast,
      softenTop,
      lightScreen,
      lightLook,
      lightSoft;

  static const _more = gpu.VertexAttribute(
    name: 'more',
    format: gpu.VertexFormat.float32,
    offsetInBytes: 16,
  );

  /// Buildings under a style's own light.
  late final gpu.RenderPipeline city = _packed(
    _cityVertex,
    _cityFragment,
    strideInBytes: BuildingGpu.stride,
    more: _more,
  );

  /// Buildings into the light map.
  late final gpu.RenderPipeline cast = _packed(
    _castVertex,
    _castFragment,
    strideInBytes: BuildingGpu.stride,
  );

  /// The light map into its soft shadows and open sky.
  late final gpu.RenderPipeline soften = _onPositions(
    _heatVertex,
    _softenFragment,
  );

  /// Shadows, occlusion and haze over flat ground.
  late final gpu.RenderPipeline light = _onPositions(
    _lightVertex,
    _lightFragment,
  );

  late final gpu.Shader _mapVertex,
      _mapFragment,
      _buildingVertex,
      _buildingFragment,
      _standVertex,
      _groundVertex,
      _groundFragment,
      _hillshadeFragment,
      _globeVertex,
      _globeFragment,
      _globeGroundVertex,
      _globeGroundFragment,
      _stencilVertex,
      _stencilFragment,
      _heatVertex,
      _heatFragment,
      _compositeFragment,
      _skyVertex,
      _globeSkyFragment,
      _airFragment,
      _fogVertex,
      _fogFragment;

  // Each pipeline is made the first time it is drawn with, as making one
  // compiles its shaders on the thread that asks.
  late final gpu.RenderPipeline flat = _packed(
    _mapVertex,
    _mapFragment,
    strideInBytes: GpuStream.floatsPerVertex * 4,
  );

  /// As [flat] for the smaller vertices of fills and of lines, whose shader is
  /// told zeros for what they lack, or one for the last.
  late final gpu.RenderPipeline flatPlaces = gpu.laidOut(flat, _places);
  late final gpu.RenderPipeline flatStrokes = gpu.laidOut(flat, _strokes);

  static final _places = _words(gpu.VertexFormat.float32x2);
  static final _strokes = _words(gpu.VertexFormat.float32x3);

  static gpu.VertexLayout _words(
    gpu.VertexFormat format, {
    int? strideInBytes,
    gpu.VertexAttribute? more,
  }) => gpu.VertexLayout(
    buffers: [
      gpu.VertexBuffer(
        strideInBytes: strideInBytes ?? format.bytesPerElement,
        attributes: [
          gpu.VertexAttribute(name: 'words', format: format),
          ?more,
        ],
      ),
    ],
  );

  /// As [flat] for a stream that is wide, whose shader reads one float more
  /// and declares the same uniforms, so it draws with [flat]'s slots.
  late final gpu.RenderPipeline flatWide = _packed(
    shader('MapWideVertex'),
    _mapFragment,
    strideInBytes: GpuStream.wideFloats * 4,
    more: const gpu.VertexAttribute(
      name: 'extra',
      format: gpu.VertexFormat.float32,
      offsetInBytes: 16,
    ),
  );

  late final gpu.Shader _plainVertex = shader('MapPlainVertex');
  late final plainFrame = _plainVertex.getUniformSlot('FrameInfo');
  late final plainSlots = _plainVertex.getUniformSlot('SlotInfo');

  /// As [flatStrokes] and [flatPlaces] on the flat map: a vertex hands half as
  /// much on to the pixels.
  late final gpu.RenderPipeline plainStrokes = gpu.gpuContext
      .createRenderPipeline(
        _plainVertex,
        shader('MapPlainFragment'),
        vertexLayout: _strokes,
      );
  late final gpu.RenderPipeline plainPlaces = gpu.laidOut(
    plainStrokes,
    _places,
  );

  late final gpu.RenderPipeline buildings = _packed(
    _buildingVertex,
    _buildingFragment,
    strideInBytes: BuildingGpu.stride,
    more: const gpu.VertexAttribute(
      name: 'more',
      format: gpu.VertexFormat.float32,
      offsetInBytes: 16,
    ),
  );

  late final gpu.Shader _photoVertex = shader('PhotoBuildingVertex'),
      _photoFragment = shader('PhotoBuildingFragment');
  late final photoFrame = _photoVertex.getUniformSlot('FrameInfo');
  late final photoInfo = _photoVertex.getUniformSlot('PhotoInfo');
  late final photoRoof = _photoFragment.getUniformSlot('photo');
  late final photoWall = _photoFragment.getUniformSlot('soft_photo');
  late final gpu.Shader _photoSoftFragment = shader('PhotoSoftFragment');
  late final photoSoftFrom = _photoSoftFragment.getUniformSlot('photo');

  /// The small soft photo that walls have their colours from.
  late final gpu.RenderPipeline photoSoft = _onPositions(
    _heatVertex,
    _photoSoftFragment,
  );

  /// Buildings whose roofs show the photo of the ground.
  late final gpu.RenderPipeline photoBuildings = _packed(
    _photoVertex,
    _photoFragment,
    strideInBytes: BuildingGpu.stride,
    more: _more,
  );

  /// The depth of buildings alone, under either light.
  late final gpu.RenderPipeline stand = _packed(
    _standVertex,
    _stencilFragment,
    strideInBytes: BuildingGpu.stride,
    more: _more,
  );

  /// A pipeline whose vertices are four packed floats, and [more].
  static gpu.RenderPipeline _packed(
    gpu.Shader vertex,
    gpu.Shader fragment, {
    required int strideInBytes,
    gpu.VertexAttribute? more,
  }) => gpu.gpuContext.createRenderPipeline(
    vertex,
    fragment,
    vertexLayout: _words(
      gpu.VertexFormat.float32x4,
      strideInBytes: strideInBytes,
      more: more,
    ),
  );

  late final gpu.RenderPipeline ground = _onPositions(
    _groundVertex,
    _groundFragment,
  );

  /// A tile's slopes, lit, over flat ground: [ground]'s vertex shader, so it
  /// draws with [ground]'s slots but for the picture.
  late final gpu.RenderPipeline hillshade = _onPositions(
    _groundVertex,
    _hillshadeFragment,
  );

  late final gpu.RenderPipeline globe = _onPositions(
    _globeVertex,
    _globeFragment,
  );

  /// The globe's ground where hills raise it.
  late final gpu.RenderPipeline globeGround = _onPositions(
    _globeGroundVertex,
    _globeGroundFragment,
  );

  late final gpu.RenderPipeline stencil = _onPositions(
    _stencilVertex,
    _stencilFragment,
  );

  late final gpu.RenderPipeline heat = _onPositions(_heatVertex, _heatFragment);

  /// Lays an image drawn whole over the map at an opacity.
  late final gpu.RenderPipeline composite = _onPositions(
    _heatVertex,
    _compositeFragment,
  );

  /// The sky around the globe, and the air over it.
  late final gpu.RenderPipeline globeSky = _onPositions(
    _skyVertex,
    _globeSkyFragment,
  );
  late final gpu.RenderPipeline air = _onPositions(_heatVertex, _airFragment);

  /// The fog of a style's sky over the ground.
  late final gpu.RenderPipeline fog = _onPositions(_fogVertex, _fogFragment);

  /// Makes every pipeline not made yet: each is a late final field, made
  /// the first time it is read. [flatWide] and [hillshade] wait for a style
  /// that needs them, and so do those of [makeLight].
  void makeAll() {
    [flat, buildings, ground, globe, stencil, heat, composite];
    if (kIsWeb) {
      [flatStrokes, flatPlaces];
    } else {
      [plainStrokes, plainPlaces];
    }
  }

  /// Makes the pipelines of the globe's sky and air.
  void makeAir() {
    [globeSky, air];
  }

  /// Makes the pipeline of the globe's hills.
  void makeGlobeGround() => globeGround;

  /// Makes the pipeline of the fog over the ground.
  void makeFog() {
    fog;
  }

  /// Makes the pipelines of a style's own light.
  void makeLight() {
    [cast, soften, light, city];
  }

  /// A pipeline whose vertices are positions alone, two floats each.
  static gpu.RenderPipeline _onPositions(
    gpu.Shader vertex,
    gpu.Shader fragment,
  ) => gpu.gpuContext.createRenderPipeline(
    vertex,
    fragment,
    vertexLayout: const gpu.VertexLayout(
      buffers: [
        gpu.VertexBuffer(
          strideInBytes: 8,
          attributes: [
            gpu.VertexAttribute(
              name: 'position',
              format: gpu.VertexFormat.float32x2,
            ),
          ],
        ),
      ],
    ),
  );

  late final gpu.UniformSlot flatFrame,
      flatSlots,
      flatDem,
      flatHeightsSlot,
      flatFrag,
      flatSprites,
      flatRamp,
      buildingFrame,
      buildingDem,
      buildingHeights,
      buildingPatterns,
      buildingSheet,
      buildingSprites,
      standFrame,
      standDem,
      standHeights,
      groundFrame,
      groundDem,
      groundHeights,
      groundDrape,
      hillshadeInfo,
      hillshadeSlopes,
      globeFrame,
      globeDrape,
      globeGroundFrame,
      globeGroundDem,
      globeGroundHeights,
      globeGroundDrape,
      globeGroundFog,
      stencilFrame,
      heatInfo,
      heatDensity,
      heatRamp,
      compositeInfo,
      compositeLayer,
      globeSkyInfo,
      skyPlace,
      airInfo,
      fogPlace,
      fogInfo;

  /// A tile's square in tile units, two triangles.
  final gpu.DeviceBuffer quad = _triangles(const [
    0, 0, tileExtent, 0, tileExtent, tileExtent, //
    0, 0, tileExtent, tileExtent, 0, tileExtent,
  ]);

  /// The screen in clip space, two triangles, which a heatmap's density is
  /// coloured over.
  final gpu.DeviceBuffer screen = _triangles(const [
    -1, -1, 1, -1, 1, 1, //
    -1, -1, 1, 1, -1, 1,
  ]);

  /// Corners of nothing, for drawing with a pipeline ahead of its first use.
  /// Kept, as an OpenGL ES driver was seen to crash on filling a buffer of
  /// 60 bytes, the size of those that were made anew for each such draw.
  final gpu.BufferView nothing = gpu.BufferView(
    _triangles(List.filled(24, 0)),
    offsetInBytes: 0,
    lengthInBytes: 96,
  );

  static gpu.DeviceBuffer _triangles(List<double> corners) =>
      gpu.gpuContext.createDeviceBufferWithCopy(
        ByteData.sublistView(Float32List.fromList(corners)),
      );
}
