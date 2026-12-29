import 'dart:math' as math;
import 'dart:typed_data';

import '../camera/mercator.dart';
import '../terrain/dem_tile.dart';
import '../terrain/terrain.dart';
import '../tiles/tile_id.dart';
import 'gpu_buffers.dart';
import 'gpu_pipelines.dart';
import 'gpu_shim/gpu.dart' as gpu;
import 'make_texture.dart';

/// The raised ground's heights on the GPU, tile by tile, and where a tile
/// lies in its tile of heights, as the shaders' DemInfo reads it.
class GroundHeights {
  final Float32List _info = Float32List(12);

  /// The DemInfo of the tile last asked for: [heightsFor], or [flat].
  late final ByteData bytes = ByteData.sublistView(_info);

  /// How many heights lie across the tile last asked for.
  double get across => _info[2];

  /// Each tile of heights on the GPU, sent again when a neighbour has
  /// filled its border since.
  final Expando<_Sent> _uploaded = Expando();
  Terrain? _last;

  /// Lets go of the raised ground last drawn, and with it of its heights,
  /// where the ground is flat now.
  void rest() => _last = null;

  late final gpu.Texture _flat = makeTexture(
    gpu.StorageMode.hostVisible,
    1,
    1,
    format: gpu.PixelFormat.r32Float,
  )..overwrite(ByteData(4));

  /// Where in the drape's atlas the ground's colour is read: corners as
  /// fractions of it, left, top, right, bottom.
  void setDrapeBounds(double left, double top, double right, double bottom) =>
      _info
        ..[8] = left
        ..[9] = top
        ..[10] = right
        ..[11] = bottom;

  /// Binds the ground under building tile [id] to the building pipeline, or
  /// with [flat] the map's, with [city] that of a style's own light and with
  /// [stand] that of their depth: flat at sea level without [terrain].
  void bind(
    gpu.RenderPass pass,
    GpuPipelines p,
    UniformArena host,
    Terrain? terrain,
    TileId? id, {
    bool flat = false,
    bool city = false,
    bool stand = false,
  }) {
    final heights = terrain == null || id == null
        ? this.flat(0, 0)
        : heightsFor(id.z, id.x, id.y, terrain, buildingSink);
    pass
      ..bindTexture(
        stand
            ? p.standHeights
            : city
            ? p.cityHeights
            : flat
            ? p.flatHeightsSlot
            : p.buildingHeights,
        heights,
        sampler: gpu.SamplerOptions(
          minFilter: gpu.MinMagFilter.nearest,
          magFilter: gpu.MinMagFilter.nearest,
        ),
      )
      ..bindUniform(
        stand
            ? p.standDem
            : city
            ? p.cityDem
            : flat
            ? p.flatDem
            : p.buildingDem,
        host.emplace(bytes),
      );
  }

  /// Ground standing [centre] metres up everywhere, a building's foot
  /// going [sink] metres below it.
  gpu.Texture flat(double centre, double sink) {
    _info
      ..[0] = 0.5
      ..[1] = 0.5
      ..[2] = 0
      ..[3] = 2
      ..[4] = 0
      ..[5] = 1
      ..[6] = centre
      ..[7] = sink;
    return _flat;
  }

  /// The tile of heights tile [tz], [tx], [ty] is raised from, on the GPU,
  /// with where the tile lies in it written to [bytes], and [sink] the
  /// metres a building's foot goes below the ground; a flat one where none
  /// is loaded, level with the map's middle while its heights are on their
  /// way.
  gpu.Texture heightsFor(int tz, int tx, int ty, Terrain terrain, double sink) {
    final n = 1 << tz;
    tx %= n;
    if (!identical(_last, terrain)) {
      _last = terrain;
      for (final dem in terrain.heights.arriving) {
        _sent(dem, terrain);
      }
    }
    final wx = (tx + 0.5) / n, wy = (ty + 0.5) / n;
    final zoom = terrain.zoomFor(tz);
    final found = terrain.heights.locate(wx, wy, zoom);
    if (found == null) {
      final awaited = terrain.heights.awaitsAt(wx, wy, zoom);
      return flat(awaited ? 0 : terrain.centre, sink);
    }
    final (dem, z, x, y) = found;
    // The tile is this share of the heights tile, deeper zooms being
    // smaller shares.
    final share = 1 / (1 << (tz - z));
    final x0 = tx * share - x, y0 = ty * share - y;
    final metres =
        earthCircumference *
        math.cos(latitudeAt((y + 0.5) / (1 << z)) * math.pi / 180) /
        (1 << z) /
        dem.dim;
    _info
      ..[0] = 1 + (x0 - x0.floorToDouble()) * dem.dim
      ..[1] = 1 + (y0 - y0.floorToDouble()) * dem.dim
      ..[2] = share * dem.dim
      ..[3] = dem.dim + 2
      ..[4] = terrain.exaggeration
      ..[5] = metres
      ..[6] = terrain.centre
      ..[7] = sink;
    final sent = _sent(dem, terrain);
    // A phone may read heights half written in the frame they are sent in,
    // so what was there is drawn until the next.
    final before = sent.before;
    if (before != null && !identical(sent.sentIn, terrain)) sent.before = null;
    final drawn = sent.before ?? sent;
    if (drawn.wide) _info[3] = -(_info[3] + math.min(dem.share, 0.999));
    return drawn.texture;
  }

  /// How far below the ground a building's foot goes, in metres.
  static const buildingSink = 10.0;

  /// The lowest and highest the buildings on tile [id] have their feet, in
  /// metres.
  (double, double) feetOf(TileId id, Terrain terrain) {
    final n = 1 << id.z;
    final wx = (id.x % n + 0.5) / n, wy = (id.y + 0.5) / n;
    final found = terrain.heights.locate(wx, wy, terrain.zoomFor(id.z));
    if (found == null) {
      final off = terrain.centre.abs();
      return (-off - buildingSink, off);
    }
    final dem = found.$1;
    if (dem.before != null) return (-2e4, 2e4);
    // Its border holds what lies beside it.
    final more = 50 + (dem.max - dem.min) / 4;
    return (
      (dem.min - more) * terrain.exaggeration - terrain.centre - buildingSink,
      (dem.max + more) * terrain.exaggeration - terrain.centre,
    );
  }

  _Sent _sent(DemTile dem, Terrain terrain) {
    final kept = _uploaded[dem];
    final wide = dem.before != null;
    return kept != null && kept.version == dem.version && kept.wide == wide
        ? kept
        : _uploaded[dem] = _Sent(
            _send(dem),
            dem.version,
            terrain,
            wide: wide,
            before: kept?.before ?? kept,
          );
  }

  /// [dem]'s heights on the GPU, those it takes the place of to their right.
  static gpu.Texture _send(DemTile dem) {
    final across = dem.dim + 2, before = dem.before;
    var heights = dem.heights;
    if (before != null) {
      heights = Float32List(across * across * 2);
      for (var y = 0; y < across; y++) {
        final from = y * across;
        heights
          ..setRange(2 * from, 2 * from + across, dem.heights, from)
          ..setRange(2 * from + across, 2 * from + 2 * across, before, from);
      }
    }
    return makeTexture(
      gpu.StorageMode.hostVisible,
      before == null ? across : 2 * across,
      across,
      format: gpu.PixelFormat.r32Float,
    )..overwrite(ByteData.sublistView(heights));
  }
}

/// A tile's heights on the GPU, as they were at [version], and until the
/// frame after the one they were [sentIn] the texture drawn [before].
class _Sent {
  _Sent(
    this.texture,
    this.version,
    this.sentIn, {
    required this.wide,
    this.before,
  });

  final gpu.Texture texture;
  final int version;
  final Terrain sentIn;

  /// Whether the heights the tile takes the place of lie beside its own.
  final bool wide;
  _Sent? before;
}
