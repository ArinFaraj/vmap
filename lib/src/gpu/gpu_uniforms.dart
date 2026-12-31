import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import '../apart.dart';
import '../camera/globe.dart';
import '../camera/mercator.dart';
import '../camera/view.dart';
import '../platform.dart' show imagePixels;
import '../render/map_renderer.dart' show RenderFrame;
import '../render/pattern_growth.dart';
import '../render/zoom_history.dart';
import '../style/expr.dart';
import '../style/spotlight.dart';
import '../style/sprites.dart';
import '../style/style_model.dart';
import '../terrain/terrain.dart' show perMetreAt;
import '../tiles/extrusion.dart';
import '../tiles/gpu_stream.dart';
import '../tiles/built_tile.dart' show tileExtent;
import '../tiles/tile_id.dart';
import '../tiles/tiles.dart';
import 'gpu_buffers.dart';
import 'gpu_pipelines.dart';
import 'gpu_shim/gpu.dart' as gpu;
import 'layer_paint.dart';
import 'line_ramps.dart';
import 'pixel_texture.dart';

/// The style's sprite sheet on the GPU, for patterned fills, buildings and
/// icons, and the uniform blocks that say where its patterns are.
class SpriteTextures {
  SpriteTextures(this._ramps, this._onFailure);

  final LineRamps _ramps;
  final void Function(Object error) _onFailure;

  SpriteSheet? sheet;
  ui.Image? image;
  gpu.Texture? texture;

  /// The sheet's pixels once they are read, which a background's pattern
  /// on the drape is cut from.
  ByteData? pixels;

  final Retry _retry = Retry();

  /// The sheet's pixels are on their way to the GPU.
  bool loading = false;

  late final gpu.Texture blank = pixelTexture(1, 1, ByteData(4));

  /// The sheet's size and the line ramps' size, as flat.frag takes them.
  final Float32List _frag = Float32List(4);
  late final ByteData _fragBytes = ByteData.sublistView(_frag);

  /// A building layer's patterns as building.vert takes them: 16 places in
  /// the sprite sheet, then 16 ratios.
  final Float32List _patterns = Float32List(32 * 4);
  late final ByteData patternBytes = ByteData.sublistView(_patterns);

  /// Copies the sprite sheet's pixels into a texture. Read back on the
  /// raster thread off the frame, since making a texture from an image
  /// directly stalls the frame that asks.
  Future<void> _load(ui.Image from) async {
    loading = true;
    try {
      final read = await imagePixels(from);
      if (read == null || !identical(from, image)) return;
      pixels = read;
      texture = pixelTexture(from.width, from.height, read);
      _retry.done();
    } catch (e) {
      if (identical(from, image) && _retry.refused()) _onFailure(e);
    } finally {
      if (identical(from, image)) loading = false;
    }
  }

  /// The style's sprite sheet as a texture, sent to the GPU when it is new,
  /// a blank one until it is there; the fragment block starts with its size.
  gpu.Texture current() {
    final now = sheet?.image;
    if (!identical(now, image)) {
      image = now;
      texture = null;
      pixels = null;
      loading = false;
      _retry.done();
      if (now != null) _load(now);
    } else if (!loading && now != null && _retry.due) {
      _load(now);
    }
    final shown = texture ?? blank;
    _frag
      ..[0] = shown.width.toDouble()
      ..[1] = shown.height.toDouble();
    return shown;
  }

  /// The style's sprite sheet as a texture, for patterned fills.
  void bind(gpu.RenderPass pass, GpuPipelines p, UniformArena host) {
    final texture = current();
    final ramp = _ramps.texture ?? blank;
    _frag
      ..[2] = ramp.width.toDouble()
      ..[3] = ramp.height.toDouble();
    final sampler = gpu.SamplerOptions(
      minFilter: gpu.MinMagFilter.linear,
      magFilter: gpu.MinMagFilter.linear,
    );
    pass
      ..bindUniform(p.flatFrag, host.emplace(_fragBytes))
      ..bindTexture(p.flatSprites, texture, sampler: sampler)
      ..bindTexture(p.flatRamp, ramp, sampler: sampler);
  }

  /// The sprite sheet for patterned buildings.
  ///
  /// [wallShade] is how dark walls get at the ground.
  void bindBuildings(
    gpu.RenderPass pass,
    GpuPipelines p,
    UniformArena host, {
    double wallShade = 0,
  }) {
    final texture = current();
    _frag[2] = wallShade;
    pass
      ..bindUniform(p.buildingSheet, host.emplace(_fragBytes))
      ..bindTexture(
        p.buildingSprites,
        texture,
        sampler: gpu.SamplerOptions(
          minFilter: gpu.MinMagFilter.linear,
          magFilter: gpu.MinMagFilter.linear,
        ),
      );
  }

  /// Where [extrusion]'s patterns are in the sprite sheet, for a tile
  /// [scale] screen pixels a tile unit across with patterns grown by
  /// [growth]: sheet pixels a tile unit is, as a patterned fill takes them.
  /// A pattern the sheet lacks has a negative width, and as MapLibre its
  /// buildings are not drawn. Last, how far up a wall a metre moves its
  /// pattern, as the tile was built with.
  ///
  /// As MapLibre's `u_pixel_coord`, patterns are laid from the world's
  /// corner, not the tile's: the tile [id]'s corner in world pixels at the
  /// whole zoom [zoom], in each pattern's pixels, less whole repeats.
  ByteData patternsOf(
    BuiltExtrusion extrusion,
    double scale,
    double growth,
    TileId id,
    int zoom,
  ) {
    final tilePixels = 512 * math.pow(2, zoom - id.z).toDouble();
    final cornerX = id.x * tilePixels, cornerY = id.y * tilePixels;
    final out = _patterns..fillRange(0, _patterns.length, 0);
    final names = extrusion.patterns;
    for (var i = 0; i < names.length && i < 16; i++) {
      final entry = sheet?.entries[names[i]];
      if (entry == null) {
        out[i * 4 + 2] = -1;
        continue;
      }
      final source = entry.source;
      out
        ..[i * 4] = source.left
        ..[i * 4 + 1] = source.top
        ..[i * 4 + 2] = source.width
        ..[i * 4 + 3] = source.height
        ..[64 + i * 4] = entry.pixelRatio / growth * scale
        ..[64 + i * 4 + 1] = (cornerX * entry.pixelRatio) % source.width
        ..[64 + i * 4 + 2] = (cornerY * entry.pixelRatio) % source.height
        ..[64 + i * 4 + 3] = -(1 << id.z) / 8192;
    }
    return patternBytes;
  }
}

/// How the outlines of fills are drawn, as `outline_info.x` of `map.vert` has
/// it: the quads among the fills, the lines after them, none, or the quads in
/// one tile of raised ground's texture.
enum FillEdges { quads, lines, none, quadsInPart }

/// The uniform blocks the GPU renderer's shaders read, as their structs lay
/// them out: the frame's, written once a frame and then per tile, the map
/// shader's, and a tile's buildings'.
class FrameBlocks {
  final Float32List frame = Float32List(40);
  late final ByteData frameBytes = ByteData.sublistView(frame);
  final Float32List map = Float32List(64);
  late final ByteData mapBytes = ByteData.sublistView(map);

  /// The frame block of a tile's buildings: [frame], then what the tile gives
  /// them, then at [place] where it lies in the light map.
  final Float32List building = Float32List(80);
  late final ByteData buildingBytes = ByteData.sublistView(building);
  late final Float32List _buildingTile = Float32List.sublistView(
    building,
    40,
    76,
  );

  /// Under the style's own light, what lights every face.
  static const place = 76;
  final Float32List _ambient = Float32List(4);

  /// Clip space from a tile's square, stretched over the whole screen.
  static final wholeScreen = () {
    const k = 2 / tileExtent;
    final m = Float32List(16);
    m[0] = k;
    m[5] = k;
    m[10] = 1;
    m[12] = -1;
    m[13] = -1;
    m[15] = 1;
    return ByteData.sublistView(m);
  }();

  /// How far one screen pixel reaches across clip space, each way.
  (double, double) clipPerPixel = (0, 0);

  /// The fog raised ground fades into, as MapLibre's: with a sky in the
  /// style and the map pitched past 60 degrees, by depth between the
  /// camera's distance to sea level ([39]) and the far plane ([23]), both
  /// in camera distances, to the sky's fog colour and then its horizon
  /// colour ([28..30]), as strong as [31]. None otherwise.
  void fog(StyleSheet sheet, EvalContext context, MapView view) {
    final out = frame;
    final sky = sheet.sky;
    final opacity = sky == null
        ? 0.0
        : (sheet.look == null ? (view.pitch - 60) / 10 : (view.pitch - 25) / 20)
              .clamp(0.0, 1.0);
    out[31] = opacity;
    if (sky == null || opacity == 0) return;
    final fog = Rgba.of(sky.fogColor(context)) ?? const Rgba(1, 1, 1, 1);
    final horizon =
        Rgba.of(sky.horizonColor(context)) ?? const Rgba(1, 1, 1, 1);
    out
      ..[20] = fog.r
      ..[21] = fog.g
      ..[22] = fog.b
      ..[23] = view.farDistance / view.cameraToCenterDistance
      ..[39] = view.seaLevelDistance / view.cameraToCenterDistance
      ..[24] = (asNumber(sky.fogGroundBlend(context)) ?? 0.5).toDouble()
      ..[25] = (asNumber(sky.horizonFogBlend(context)) ?? 0.8).toDouble()
      ..[28] = horizon.r
      ..[29] = horizon.g
      ..[30] = horizon.b;
  }

  /// The style's light for buildings, as MapLibre's fill-extrusion shader
  /// takes it: [32..34] the direction it falls from, turned with the map
  /// when it keeps to the screen, [35] its intensity, [36..38] its colour.
  void light(ExtrusionLight light, MapView view) {
    final (x, y, z) = light.direction(view.bearing);
    frame
      ..[32] = x
      ..[33] = y
      ..[34] = z
      ..[35] = light.intensity
      ..[36] = light.color.r
      ..[37] = light.color.g
      ..[38] = light.color.b;
    final left = 1 - light.intensity, ambient = light.ambient;
    _ambient
      ..[0] = ambient?.r ?? light.color.r * left
      ..[1] = ambient?.g ?? light.color.g * left
      ..[2] = ambient?.b ?? light.color.b * left
      ..[3] = ambient == null ? 1 : 0;
  }

  /// spotlight.glsl's SpotInfo.
  final Float32List _spot = Float32List(20);
  late final ByteData spotBytes = ByteData.sublistView(_spot);
  double _spotX = 0, _spotY = 0;

  /// Writes what of [spotBytes] is the same for every tile: zeros without
  /// [spot].
  void spot(VmapSpotlight? spot, MapView view) {
    final out = _spot..fillRange(0, 20, 0);
    if (spot == null) return;
    // In the copy of the world nearest the middle.
    final x = worldX(spot.point.longitude);
    _spotX = (x + (view.centerX - x).roundToDouble()) * view.worldSize;
    _spotY = worldY(spot.point.latitude) * view.worldSize;
    final way = spot.bearing * math.pi / 180;
    final looks = view.bearing * math.pi / 180;
    void color(int at, ui.Color color, double a) => out
      ..[at] = color.r
      ..[at + 1] = color.g
      ..[at + 2] = color.b
      ..[at + 3] = a;
    out
      ..[2] = spot.strength
      ..[4] = math.sin(way)
      ..[5] = -math.cos(way)
      ..[6] = math.sin(looks)
      ..[7] = -math.cos(looks)
      ..[16] = spot.clears
      ..[17] = 1 - spot.rise.clamp(0.004, 1)
      ..[18] = spot.lift.clamp(0, 1)
      ..[19] = spot.ripple;
    color(8, spot.roof, spot.reach);
    color(12, spot.wall, spot.angle * math.pi / 180);
  }

  /// The rest of [spotBytes], for a tile whose corner is at [left], [top] in
  /// world pixels and whose units are [unit] of them across, [perMetre] to a
  /// metre.
  void spotOn(double left, double top, double unit, double perMetre) => _spot
    ..[0] = (_spotX - left) / unit
    ..[1] = (_spotY - top) / unit
    ..[3] = unit / perMetre;

  final Float32List _beam = Float32List(24);
  late final ByteData beamBytes = ByteData.sublistView(_beam);

  /// beam.vert's BeamInfo: [clip] times metres around where [spot]
  /// starts, which the frame's [spotBytes] were written for.
  ByteData beam(
    Float64List clip,
    VmapSpotlight spot,
    ui.Color color,
    MapView view,
    ui.Offset origin,
  ) {
    final out = _beam, scale = perMetreAt(view);
    final left = _spotX - origin.dx, top = _spotY - origin.dy;
    for (var r = 0; r < 4; r++) {
      out[r] = clip[r] * scale;
      out[4 + r] = clip[4 + r] * scale;
      out[8 + r] = 0;
      out[12 + r] = clip[r] * left + clip[4 + r] * top + clip[12 + r];
    }
    out
      ..[16] = spot.bearing * math.pi / 180
      ..[17] = spot.groundAngle * math.pi / 180
      ..[18] = spot.groundReach
      ..[20] = color.r
      ..[21] = color.g
      ..[22] = color.b
      ..[23] = color.a;
    return beamBytes;
  }

  /// [clip] times a tile's placement into the frame info block: tile units
  /// scaled by [scale] and moved to [left], [top], heights by [perMetre].
  void times(
    Float64List clip,
    double scale,
    double perMetre,
    double left,
    double top,
    double fade,
  ) {
    final out = frame;
    for (var r = 0; r < 4; r++) {
      out[r] = clip[r] * scale;
      out[4 + r] = clip[4 + r] * scale;
      out[8 + r] = clip[8 + r] * perMetre;
      out[12 + r] = clip[r] * left + clip[4 + r] * top + clip[12 + r];
    }
    out[16] = fade;
    out[17] = scale;
    out[18] = clipPerPixel.$1;
    out[19] = clipPerPixel.$2;
  }

  /// Writes [building] for tile [id], whose buildings have [sunk] of their
  /// height yet to rise, in the frame [times] last wrote.
  ///
  /// On [globe] it holds where the tile lies on the sphere and the layer's
  /// translate [shiftX], [shiftY]. On the flat map it holds the camera at
  /// [eyeX], [eyeY], [eyeHeight] above the ground, and how far from it
  /// buildings stand, [reach]; a [reach] of zero lets every building
  /// stand. All in tile units. With [deep] the globe's own depth hides what
  /// is behind it.
  void buildingTile(
    Globe? globe,
    TileId id, {
    required double shiftX,
    required double shiftY,
    required double eyeX,
    required double eyeY,
    required double eyeHeight,
    required double reach,
    required double sunk,
    double wallShadeReach = 0,
    bool deep = false,
  }) {
    building
      ..setAll(0, frame)
      ..setAll(place, _ambient)
      ..[39] = wallShadeReach > 0 ? 1 / wallShadeReach : 0;
    final out = _buildingTile;
    if (globe == null) {
      out
        ..fillRange(0, 32, 0)
        ..[26] = sunk
        ..[32] = eyeX
        ..[33] = eyeY
        ..[34] = eyeHeight
        ..[35] = reach;
      return;
    }
    out[35] = 0;
    final n = 1 << id.z;
    out
      ..[0] = (id.x % n) / n
      ..[1] = id.y / n
      ..[2] = 1 / n
      ..[3] = globe.transition;
    final unit = 1 / globe.view.cameraToCenterDistance;
    for (var i = 0; i < 16; i++) {
      out[4 + i] = globe.matrix[i] * unit;
    }
    out
      ..[20] = globe.camera[0]
      ..[21] = globe.camera[1]
      ..[22] = globe.camera[2]
      ..[23] = deep ? 0 : 1
      ..[24] = shiftX
      ..[25] = shiftY
      ..[26] = sunk;
    // MapLibre's transformLightDirection: the light turned to the map's
    // middle on the sphere.
    final lng = (globe.view.centerX * 360 - 180) * math.pi / 180;
    final lat = latitudeAt(globe.view.centerY) * math.pi / 180;
    final px = math.sin(lng) * math.cos(lat), py = math.sin(lat);
    final pz = math.cos(lng) * math.cos(lat);
    var rx = pz, ry = 0.0, rz = -px;
    var dx = ry * pz - rz * py, dy = rz * px - rx * pz, dz = rx * py - ry * px;
    final rl = math.sqrt(rx * rx + rz * rz),
        dl = math.sqrt(dx * dx + dy * dy + dz * dz);
    rx /= rl;
    rz /= rl;
    dx /= dl;
    dy /= dl;
    dz /= dl;
    final lx = frame[32], ly = -frame[33], lz = frame[34];
    out
      ..[28] = rx * lx + dx * ly + px * lz
      ..[29] = ry * lx + dy * ly + py * lz
      ..[30] = rz * lx + dz * ly + pz * lz;
  }

  /// The frame info block map.vert reads for a tile [id]: [frame]'s first
  /// 28 floats, then where it lays the tile on [globe], zero on the flat
  /// map, and the frame's dash cross-fade [dashMix] and ramp rows. With
  /// [edges] is how the block has the outlines of the tile's fills drawn, and
  /// [outlines] how much of them shows; with [deep] hills are in the depth
  /// buffer.
  ByteData mapFor(
    Globe? globe,
    TileId id,
    int zoom, {
    required double dashMix,
    required int rampRows,
    FillEdges edges = FillEdges.quads,
    bool deep = false,
    double outlines = 1,
  }) {
    final out = map;
    for (var i = 0; i < 28; i++) {
      out[i] = frame[i];
    }
    // In doubles throughout, as an int made one is an object.
    final tilePixels = zoom >= id.z
        ? 512.0 * (1 << (zoom - id.z))
        : 512.0 / (1 << (id.z - zoom));
    final cornerX = (id.x * tilePixels).floorToDouble();
    final cornerY = (id.y * tilePixels).floorToDouble();
    final highX = (cornerX / 65536).floorToDouble();
    final highY = (cornerY / 65536).floorToDouble();
    out
      ..[56] = highX
      ..[57] = highY
      ..[58] = cornerX - highX * 65536
      ..[59] = cornerY - highY * 65536
      ..[60] = edges.index.toDouble()
      ..[61] = dashMix
      ..[62] = rampRows.toDouble()
      ..[63] = outlines;
    if (globe == null) {
      out
        ..fillRange(28, 56, 0)
        ..[53] = deep ? 1 : 0;
      return mapBytes;
    }
    final n = 1 << id.z;
    out
      ..[28] = (id.x % n) / n
      ..[29] = id.y / n
      ..[30] = 1 / n
      ..[31] = globe.transition
      ..[52] = math.cos(latitudeAt(globe.view.centerY) * math.pi / 180)
      ..[53] = deep ? 1 : 0
      ..[54] = globe.hasOwnEdge ? 1 : 0;
    for (var i = 0; i < 4; i++) {
      out[32 + i] = globe.plane[i];
    }
    // In clip space the flat map's w is 1 at the centre; the globe's is
    // brought to the same scale so the two mix and widths agree.
    final unit = 1 / globe.view.cameraToCenterDistance;
    for (var i = 0; i < 16; i++) {
      out[36 + i] = globe.matrix[i] * unit;
    }
    return mapBytes;
  }
}

/// Each style layer's paint, written into the slot table flat.vert reads
/// per draw. What is written stays for the frames after it while nothing
/// it follows from changes, as on a map moved at one zoom.
class LayerSlots {
  LayerSlots(this._ramps, this._sprites);

  final LineRamps _ramps;
  final SpriteTextures _sprites;

  List<Map<Object, Map<String, Object?>>?> _states = const [];
  DashFade _dashFade = ZoomHistory.settled;

  final Float32List slots = Float32List(GpuStream.slotsPerDraw * 12);
  late final ByteData slotBytes = ByteData.sublistView(slots);

  final UniformArena _arena = UniformArena(blockBytes: 128 << 10);

  /// What the slots kept follow from, and their number: a tile's slots of
  /// another number are out of date.
  _PaintKey? _key;
  int _kept = 0;

  /// How much is written before all of it starts again, though nothing
  /// changed: the slots of tiles long gone are among it.
  static const _mostBytes = 256 << 10;

  StyleSheet? _turnsOf;
  bool _turns = false;

  /// One layer's paint, in screen pixels, before a tile's scale.
  final Map<int, LayerPaint> _layerPaint = {};

  /// The slots kept of [data] at [scale], its layers shown as at zoom
  /// [gate].
  TileSlots slotsOf(TileGpu data, double scale, double gate) {
    final first = data.paintsKept == _kept ? data.paints : null;
    var slots = first;
    while (slots != null && (slots.scale != scale || slots.gate != gate)) {
      slots = slots.next;
    }
    if (slots == null) {
      slots = TileSlots(scale, gate, data.stream!.segments.length, first);
      data
        ..paints = slots
        ..paintsKept = _kept;
    }
    return slots;
  }

  /// Sends [filled], the slots of one segment, to be kept in [TileSlots].
  gpu.BufferView write(ByteData filled) =>
      _arena.emplace(filled, boundBytes: slotBytes.lengthInBytes);

  /// Begins frame [f], forgetting the paint kept when it no longer holds.
  @apart
  void begin(RenderFrame f) {
    final sheet = f.sheet;
    if (!identical(sheet, _turnsOf)) {
      _turnsOf = sheet;
      _turns = sheet.layers.any((l) => l.translateOnScreen);
    }
    final key = _PaintKey(
      sheet,
      f.sprites,
      _ramps.texture,
      f.styleZoom,
      _turns ? f.view.bearing : 0,
      f.dashFade,
      f.states,
    );
    final held = !f.transitioning && (_key?.same(key) ?? false);
    _key = f.transitioning ? null : key;
    if (held && _arena.written < _mostBytes) return;
    _kept++;
    _arena.reset();
    _layerPaint.clear();
    _states = f.states;
    _dashFade = f.dashFade;
  }

  /// A layer's paint at [styleZoom], for the feature of [props] or for
  /// the whole layer.
  LayerPaint _paintOf(
    StyleSheet sheet,
    PaintLayer layer,
    EvalContext context,
    double styleZoom,
    Map<String, Object?>? props,
  ) {
    final source = sheet.buckets[layer.bucket].source;
    context.state = props == null || source >= _states.length
        ? const {}
        : _states[source]?[featureStateKey(props[r'$id'])] ?? const {};
    return LayerPaint.of(layer, context, styleZoom, props, _dashFade);
  }

  /// Writes slots [from] to [to] of [d]'s stream from the start of
  /// [slots], in tile units for a tile [scale] screen pixels to the unit
  /// on a map turned [bearing] degrees, and returns their bytes.
  ByteData fill(
    StyleSheet sheet,
    TileDraw d,
    TileGpu data,
    int from,
    int to,
    double scale,
    EvalContext context,
    double styleZoom,
    double bearing,
  ) {
    final out = slots;
    final stream = data.stream!;
    final gate = d.gate(styleZoom);
    for (var i = from; i < to; i++) {
      final (layerIndex, props) = stream.slots[i];
      if (layerIndex < 0) continue;
      final layer = sheet.layers[layerIndex];
      // Out of its zooms MapLibre hides a layer at once; a tile standing in
      // for others shows its layers as at the zoom it was built for.
      final paint = !layer.showsAt(gate)
          ? LayerPaint.clear
          : props == null
          ? (_layerPaint[layerIndex] ??= _paintOf(
              sheet,
              layer,
              context,
              styleZoom,
              null,
            ))
          : _paintOf(sheet, layer, context, styleZoom, props);
      paint.writeSlot(
        out,
        (i - from) * LayerPaint.slotFloats,
        GpuStream.kindOf(layer),
        scale,
        _sprites.sheet,
        _ramps.gradientRowOf(layerIndex),
        _ramps.dashOf(layerIndex, styleZoom, choice: paint.dashChoice),
        dashBeforeRow: paint.dashBefore > 0
            ? _ramps.dashOf(
                layerIndex,
                _dashFade.fromZoom,
                choice: paint.dashChoice,
              )
            : null,
        rampRows: _ramps.rowCount,
        growth: patternGrowth(styleZoom),
        bearing: bearing,
      );
    }
    return ByteData.sublistView(slots, 0, (to - from) * LayerPaint.slotFloats);
  }
}

/// What a frame's paint follows from, besides the tiles.
class _PaintKey {
  _PaintKey(
    this.sheet,
    this.sprites,
    this.ramps,
    this.zoom,
    this.bearing,
    this.dashFade,
    this.states,
  );

  final StyleSheet sheet;
  final SpriteSheet? sprites;
  final gpu.Texture? ramps;
  final double zoom, bearing;
  final DashFade dashFade;
  final List<Map<Object, Map<String, Object?>>?> states;

  bool same(_PaintKey other) {
    if (!identical(sheet, other.sheet) ||
        !identical(sprites, other.sprites) ||
        !identical(ramps, other.ramps) ||
        zoom != other.zoom ||
        bearing != other.bearing ||
        dashFade != other.dashFade ||
        states.length != other.states.length) {
      return false;
    }
    for (var i = 0; i < states.length; i++) {
      if (!identical(states[i], other.states[i])) return false;
    }
    return true;
  }
}
