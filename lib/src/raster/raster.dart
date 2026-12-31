import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show listEquals, protected;

import '../style/expr.dart';
import '../render/map_renderer.dart' show RasterPiece, onGpu;
import '../tiles/pmtiles.dart';
import '../style/raster_style.dart';
import '../style/style_model.dart';
import '../options.dart';
import '../tiles/tile_store.dart';
import '../net/net.dart';
import '../platform.dart';
import '../tiles/tile_id.dart';
import '../camera/view.dart';
import 'image_warp.dart';
import 'raster_dem.dart';
import 'shade_light.dart';

class RasterTile {
  ui.Image? image;
  int usedFrame = 0;
  int failedAtMs = -1;
  int failures = 0;
  bool loading = false;

  /// Calls off the download of a tile that is [loading].
  Cancel? cancel;

  /// The image [image] took the place of, drawn on the GPU until [image]
  /// is there too.
  ui.Image? replaced;

  /// Swaps in [next] for [image], keeping the one the GPU has.
  void replaceImage(ui.Image next) {
    final before = image;
    if (before != null) {
      if (onGpu[before] ?? false) replaced = before;
      before.dispose();
    }
    image = next;
  }

  /// When the tile was first drawn with its own picture, on its layer's
  /// clock, which it fades in from.
  int? shownAtMs;

  /// Whether the tile failed too lately to load again: five seconds after
  /// the first failure, twice as long after each one more, up to about five
  /// minutes.
  bool resting(int nowMs) =>
      failures > 0 && nowMs - failedAtMs < 5000 << math.min(failures - 1, 6);

  /// The server has no such tile, which a sparse source leaves out: the
  /// tile above it is drawn in its place.
  bool missing = false;

  /// The server answered with nothing, a tile with nothing to draw.
  bool empty = false;

  /// A tile of heights as it was downloaded, kept until it has been shaded
  /// with all four tiles around it.
  Uint8List? pixels;
  int width = 0;
  int height = 0;

  /// The two rows or columns of heights along the top, bottom, left and
  /// right edge, which the tiles around this one shade their own edge with.
  List<Uint8List>? edges;

  /// The last frame that asked for the tile, which waits for others while
  /// many are loading.
  int askedFrame = -2;
  bool shading = false;
  bool shadeAgain = false;

  /// Whether [image] holds the slopes of a tile of heights, to be lit as it
  /// is drawn, and the latitudes of the tile's top and bottom.
  bool sloped = false;
  double north = 0, south = 0;

  /// The slopes [image] was shaded from where no shader lights them, kept to
  /// shade it again, and the light it was last shaded with.
  Uint8List? slopes;
  ShadeLight? lit;

  /// The last of its layer's lights that [lit] was found to be the same as.
  int litAsOf = -1;
}

/// Makes [drawings] those of [layers], in order: restyled when [keep],
/// when the layers are of the kinds they were made for, else each made by
/// [make] and the old ones closed.
void reconcileRasters(
  List<RasterDrawing<RasterLayer>> drawings,
  List<RasterLayer> layers, {
  required bool keep,
  required RasterDrawing<RasterLayer> Function(RasterLayer layer) make,
}) {
  if (keep) {
    for (var i = 0; i < drawings.length; i++) {
      drawings[i].restyle(layers[i]);
    }
    return;
  }
  for (final d in drawings) {
    d.close();
  }
  drawings
    ..clear()
    ..addAll([for (final layer in layers) make(layer)]);
}

/// Draws one raster layer of the style: the picture of an `image` source,
/// picture tiles, or tiles of heights shaded as a hillshade.
sealed class RasterDrawing<L extends RasterLayer> {
  RasterDrawing(
    this._layer, {
    required this.config,
    required this.onLoaded,
    required this.onError,
  });

  /// The drawing for [layer].
  static RasterDrawing<RasterLayer> of(
    RasterLayer layer, {
    required VmapNetworkOptions config,
    required void Function() onLoaded,
    void Function(Object error)? onError,
    Duration Function(int failures) rest = restAfter,
  }) => switch (layer) {
    ImageLayer() => PictureDrawing(
      layer,
      config: config,
      onLoaded: onLoaded,
      onError: onError,
    ),
    PictureTileLayer() => PictureTiles(
      layer,
      config: config,
      onLoaded: onLoaded,
      onError: onError,
      rest: rest,
    ),
    HillshadeLayer() => ShadedTiles(
      layer,
      config: config,
      onLoaded: onLoaded,
      onError: onError,
      rest: rest,
    ),
    ColorReliefLayer() => ReliefTiles(
      layer,
      config: config,
      onLoaded: onLoaded,
      onError: onError,
      rest: rest,
    ),
    TerrainLayer() => TerrainTiles(
      layer,
      config: config,
      onLoaded: onLoaded,
      onError: onError,
      rest: rest,
    ),
  };

  L _layer;
  L get layer => _layer;

  /// Takes over [next] from a restyled style. The engine keeps a drawing
  /// only for a layer with the same [RasterLayer.signature], which names
  /// the layer's kind, so [next] is an [L] whose paint alone can differ.
  void restyle(RasterLayer next) {
    assert(next.signature == _layer.signature);
    _layer = next as L;
  }

  /// How pictures are fetched and kept.
  final VmapNetworkOptions config;
  final void Function() onLoaded;
  final void Function(Object error)? onError;

  late final Net _client = Net(
    userAgent: config.userAgent,
    perHost: 4,
    directory: config.cacheDirectory,
  );
  @protected
  final ui.Paint layerPaint = ui.Paint()..filterQuality = ui.FilterQuality.low;
  @protected
  bool closed = false;

  /// The tiles the last [paint] laid down.
  final List<RasterPiece> drawn = [];

  /// The layer's opacity at the zoom and state of [context], 0 outside its
  /// zoom range.
  double _opacity(EvalContext context) =>
      context.zoom < layer.minZoom || context.zoom >= layer.maxZoom
      ? 0.0
      : (asNumber(layer.opacity(context)) ?? 1).clamp(0.0, 1.0);

  /// Whether the layer shows at the zoom and state of [context].
  bool shows(EvalContext context) => _opacity(context) > 0;

  /// Draws the layer for the view. [zoom] is the slippy-map zoom, [origin]
  /// the world pixel at the canvas origin, and [view] what a tilted screen
  /// shows, or will show [soon]. With [drape], a tiled layer only gathers
  /// its tiles into [drawn], for the GPU to lay over raised ground.
  void paint(
    ui.Canvas canvas,
    EvalContext context,
    double zoom,
    ui.Offset origin,
    ui.Size size, {
    required MapView view,
    MapView? soon,
    bool drape = false,
  }) {
    if (_gathered && !drape) return _layGathered(canvas);
    _gathered = false;
    drawn.clear();
    final opacity = _opacity(context);
    if (opacity <= 0) return hidden();
    layerPaint.color = ui.Color.fromRGBO(255, 255, 255, opacity);
    draw(canvas, context, zoom, origin, size, view, drape: drape);
    if (soon != null) prepare(view, soon, drape: drape);
  }

  /// Has the next [paint] lay down what is found here, as [paint] would have
  /// found it, so that [drawn] is known before the layer's turn comes. It has
  /// the ground too under what is up to [standing] metres tall and stands into
  /// view.
  void gather(
    EvalContext context,
    double zoom,
    ui.Offset origin,
    ui.Size size, {
    required MapView view,
    MapView? soon,
    double standing = 0,
  }) {
    _gathered = false;
    _gathers = true;
    _standing = standing;
    final recorder = ui.PictureRecorder();
    try {
      paint(
        ui.Canvas(recorder),
        context,
        zoom,
        origin,
        size,
        view: view,
        soon: soon,
      );
      _gathered = true;
    } finally {
      recorder.endRecording().dispose();
      _gathers = false;
      _standing = 0;
    }
  }

  bool _gathers = false, _gathered = false;
  double _standing = 0;

  void _layGathered(ui.Canvas canvas) {
    _gathered = false;
    for (final piece in drawn) {
      lay(canvas, piece);
    }
  }

  /// Draws [piece] on [canvas].
  @protected
  void lay(ui.Canvas canvas, RasterPiece piece) {
    final color = layerPaint.color;
    layerPaint.color = color.withValues(alpha: piece.opacity);
    canvas.drawImageRect(piece.image, piece.source, piece.target, layerPaint);
    layerPaint.color = color;
  }

  /// Asks for what the layer needs on the way from [view] to [soon].
  @protected
  void prepare(MapView view, MapView soon, {required bool drape}) {}

  @protected
  void draw(
    ui.Canvas canvas,
    EvalContext context,
    double zoom,
    ui.Offset origin,
    ui.Size size,
    MapView view, {
    required bool drape,
  });

  /// Called for a frame the layer does not show in.
  @protected
  void hidden() {}

  /// Lets go of what the last frame did not draw.
  void trimMemory() {}

  void close() {
    closed = true;
    _client.close();
  }
}

/// The one picture of an `image` source, stretched between its corners.
final class PictureDrawing extends RasterDrawing<ImageLayer> {
  PictureDrawing(
    super.layer, {
    required super.config,
    required super.onLoaded,
    required super.onError,
  }) {
    loadTile(layer.picture);
  }

  ui.Image? _picture;
  ui.ImageShader? _shader;

  Future<void> loadTile(String url) async {
    try {
      final reply = await _client.get(
        url,
        config.headers,
        timeout: const Duration(seconds: 30),
      );
      final bytes = reply.okBody(url);
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      codec.dispose();
      if (closed) return frame.image.dispose();
      decodedFrom(frame.image, bytes);
      _picture = frame.image;
      _shader = ui.ImageShader(
        forShader(frame.image),
        ui.TileMode.clamp,
        ui.TileMode.clamp,
        Float64List(16)
          ..[0] = 1
          ..[5] = 1
          ..[10] = 1
          ..[15] = 1,
        filterQuality: layer.nearest
            ? ui.FilterQuality.none
            : ui.FilterQuality.low,
      );
      onLoaded();
    } catch (e) {
      if (!closed) onError?.call(e);
    }
  }

  /// The picture as it lies on the map, in the box round the corners it was
  /// drawn for, for a picture at an angle on raised ground or the globe: tiles
  /// are draped there upright.
  ({ui.Image image, ui.Rect box, Float64List corners})? _upright;

  /// The one before it, shown until the GPU has the new one.
  (ui.Image, ui.Rect)? _replaced;
  bool _turning = false;
  static const _uprightMost = 2048.0;

  static ui.Rect _whole(ui.Image image) =>
      ui.Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble());

  Future<void> _turn(ui.Image image) async {
    final c = layer.corners;
    final box = ui.Rect.fromLTRB(
      [for (var i = 0; i < 8; i += 2) c[i]].reduce(math.min),
      [for (var i = 1; i < 8; i += 2) c[i]].reduce(math.min),
      [for (var i = 0; i < 8; i += 2) c[i]].reduce(math.max),
      [for (var i = 1; i < 8; i += 2) c[i]].reduce(math.max),
    );
    if (_turning || box.isEmpty) return;
    _turning = true;
    final w = image.width.toDouble(), h = image.height.toDouble();
    double side(int a, int b) => math.sqrt(
      math.pow(c[a * 2] - c[b * 2], 2) +
          math.pow(c[a * 2 + 1] - c[b * 2 + 1], 2),
    );
    // As fine as the picture is along its shortest side, up to a limit.
    final fine = [
      w / side(0, 1),
      h / side(1, 2),
      w / side(2, 3),
      h / side(3, 0),
    ].where((v) => v.isFinite).fold(0.0, math.max);
    final scale = math.min(fine, _uprightMost / box.longestSide);
    final recorder = ui.PictureRecorder();
    final quad = warpedQuad(
      Float64List.fromList([
        for (var i = 0; i < 8; i += 2) ...[
          (c[i] - box.left) * scale,
          (c[i + 1] - box.top) * scale,
        ],
      ]),
      w,
      h,
    );
    ui.Canvas(recorder)
        .drawVertices(quad, ui.BlendMode.srcOver, ui.Paint()..shader = _shader);
    quad.dispose();
    final picture = recorder.endRecording();
    try {
      final turned = await picture.toImage(
        math.max(1, (box.width * scale).round()),
        math.max(1, (box.height * scale).round()),
      );
      if (closed) return turned.dispose();
      if (_upright?.image case final before?) {
        if (onGpu[before] ?? false) _replaced = (before, _whole(before));
        before.dispose();
      }
      _upright = (image: turned, box: box, corners: c);
      _turning = false;
      onLoaded();
    } catch (e) {
      if (!closed) onError?.call(e);
    } finally {
      picture.dispose();
    }
  }

  /// Draws the picture once for every copy of the world in view, or over
  /// raised ground and the globe hands it on to be draped.
  @override
  void draw(
    ui.Canvas canvas,
    EvalContext context,
    double zoom,
    ui.Offset origin,
    ui.Size size,
    MapView view, {
    required bool drape,
  }) {
    final image = _picture;
    if (image == null) return;
    layerPaint
      ..isAntiAlias = true
      ..colorFilter = layer.adjust?.filter(context);
    final corners = layer.corners;
    final world = 256.0 * math.pow(2, zoom);
    final w = image.width.toDouble(), h = image.height.toDouble();
    final first = (origin.dx / world).floor() - 1;
    final last = ((origin.dx + size.width) / world).floor() + 1;
    final northUp =
        corners[1] == corners[3] &&
        corners[5] == corners[7] &&
        corners[0] == corners[6] &&
        corners[2] == corners[4];
    if (drape) {
      if (!northUp && !listEquals(_upright?.corners, corners)) {
        unawaited(_turn(image));
      }
      final upright = northUp ? image : _upright?.image;
      if (upright == null) return;
      if (northUp || (onGpu[upright] ?? false)) _replaced = null;
      // A picture turned over keeps its corners' order, which flips it.
      final box = northUp
          ? ui.Rect.fromLTRB(corners[0], corners[1], corners[2], corners[5])
          : _upright!.box;
      for (var copy = first; copy <= last; copy++) {
        drawn.add((
          image: upright,
          source: _whole(upright),
          target: ui.Rect.fromLTRB(
            (box.left + copy) * world - origin.dx,
            box.top * world - origin.dy,
            (box.right + copy) * world - origin.dx,
            box.bottom * world - origin.dy,
          ),
          opacity: layerPaint.color.a,
          filter: layerPaint.colorFilter,
          smooth: !layer.nearestAt(context),
          meanwhile: _replaced,
          shade: null,
        ));
      }
      return;
    }
    layerPaint.shader = _shader;
    // Impeller leaves a colour filter on drawn vertices out, so the
    // picture's adjustments are laid on through a layer instead.
    final filter = layerPaint.colorFilter;
    if (filter != null) {
      canvas.saveLayer(ui.Offset.zero & size, ui.Paint()..colorFilter = filter);
      layerPaint.colorFilter = null;
    }
    for (var copy = first; copy <= last; copy++) {
      final at = Float64List(8);
      var left = double.infinity, right = -double.infinity;
      for (var i = 0; i < 4; i++) {
        final x = (corners[i * 2] + copy) * world - origin.dx;
        at[i * 2] = x;
        at[i * 2 + 1] = corners[i * 2 + 1] * world - origin.dy;
        left = math.min(left, x);
        right = math.max(right, x);
      }
      if (right < 0 || left > size.width) continue;
      final quad = warpedQuad(at, w, h);
      canvas.drawVertices(quad, ui.BlendMode.srcOver, layerPaint);
      quad.dispose();
    }
    if (filter != null) {
      canvas.restore();
      layerPaint.colorFilter = filter;
    }
    layerPaint.shader = null;
  }

  @override
  void close() {
    super.close();
    _shader?.dispose();
    _picture?.dispose();
    _upright?.image.dispose();
  }
}

/// A layer drawn from tiles, fetched through a [TileStore].
abstract class TileDrawing<L extends TiledRasterLayer>
    extends RasterDrawing<L> {
  TileDrawing(
    super.layer, {
    required super.config,
    required super.onLoaded,
    required super.onError,
    required Duration Function(int failures) rest,
  }) : _retry = RetryTimer(rest: rest),
       deepestZoom = layer.sourceMaxZoom ?? 22 {
    final TiledRasterLayer(:tiles, :tileJsonUrl, :cover) = layer;
    if (tiles != null) {
      _use(tiles, cover);
    } else if (PmTiles.handles(tileJsonUrl)) {
      _use(tileJsonUrl!, cover);
      if (layer.sourceMaxZoom == null) {
        _keepTrying(
          () async => deepestZoom = await tileStore!.archive!.maxZoom,
        );
      }
    } else if (tileJsonUrl != null) {
      _keepTrying(() => _resolve(tileJsonUrl, cover));
    }
  }

  @protected
  static const int maxTiles = 48;

  /// Tiles fetched and decoded at once, as many as MapLibre's
  /// `MAX_PARALLEL_IMAGE_REQUESTS`: a slot freed is taken in the next
  /// frame, so fewer leave a globe's dozens of tiles coming in a few at a
  /// time.
  static const int _maxLoading = 16;

  @protected
  TileStore? tileStore;
  @protected
  final Map<int, RasterTile> heldTiles = {};
  @protected
  final Stopwatch clock = Stopwatch()..start();
  @protected
  String? urlTemplate;
  @protected
  int deepestZoom;
  int _loading = 0;

  /// The credit the layer's TileJSON asks for, once it has been read.
  String? attribution;
  @protected
  int frameNumber = 0;

  /// The tiles the last frame drew without a picture yet: fetching,
  /// decoding or shading, not those that failed a moment ago. A map is not
  /// settled while any is.
  int waiting = 0;

  /// How far each tile is drawn past its right and bottom edge, so no gap
  /// shows between neighbours.
  @protected
  double get overlap;

  /// The cells around the edge of a tile's image that belong to the tiles
  /// beside it.
  @protected
  double get ringCells;

  /// Sets up [layerPaint] for this frame's tiles.
  @protected
  void setUpPaint(EvalContext context);

  /// Keeps a tile's decoded [image], or what it is made from.
  @protected
  Future<void> keepDecoded(
    RasterTile tile,
    ui.Image image,
    int z,
    int x,
    int y,
  );

  /// Reads again what the layer needs before it can draw.
  final RetryTimer _retry;

  /// Runs [read], what the layer needs before it can draw, until it
  /// succeeds.
  Future<void> _keepTrying(Future<void> Function() read) async {
    try {
      await read();
      if (!closed) onLoaded();
    } catch (e) {
      if (closed) return;
      onError?.call(e);
      _retry.later(() => _keepTrying(read));
    }
  }

  Future<void> _resolve(String tileJsonUrl, TileCover cover) async {
    final read = await readTileJson(_client, tileJsonUrl, config.headers);
    if (closed) return;
    deepestZoom = layer.sourceMaxZoom ?? read.maxZoom ?? deepestZoom;
    attribution = read.attribution ?? attribution;
    _use(read.template, cover.or(read.cover));
  }

  /// The zoom of the tiles drawn at map zoom [zoom].
  int tileZoom(double zoom) =>
      (zoom + math.log(256 / layer.tileSize) / math.ln2).round().clamp(
        0,
        deepestZoom,
      );

  void _use(String template, TileCover cover) {
    urlTemplate = template;
    tileStore?.close();
    tileStore = TileStore.raster(
      template,
      cover: cover,
      config: config,
      source: layer.tiles ?? layer.tileJsonUrl,
    );
  }

  /// Fetches tile [z]/[x]/[y] into the cache directory unless it is there
  /// already, and returns whether it had to.
  Future<bool> keep(int z, int x, int y) async =>
      await tileStore?.keep(z, x, y) ?? false;

  /// The tiles in [view] as zoom, column and row: at zoom [z] those under
  /// the screen. Over raised ground ([variable]) or past 60 degrees of
  /// pitch, as MapLibre covers them, each at the zoom its distance from the
  /// camera asks for, up to the source's deepest.
  @protected
  Iterable<(int, int, int)> inView(
    int z,
    MapView view, {
    bool variable = false,
  }) sync* {
    final spread = variable || view.pitch > 60;
    List<CoverTile> cover(double standing) => view.cover(
      maxZoom: spread ? deepestZoom : z,
      minZoom: spread ? math.min(tileStore!.cover.minZoom, z) : z,
      hold: spread
          ? math.log(512 / layer.tileSize) / math.ln2 + 0.5
          : z + 0.5 - view.zoom,
      variableZoom: spread,
      beyond: variable ? view.height : 0,
      standing: standing,
    );
    // The hold takes the cover to [z] whatever the view's own zoom; spread
    // out, each tile's zoom is rounded from the source's own, as MapLibre's
    // raster tiles, tiles nearer the camera going deeper.
    if (_standing <= 0) {
      for (final t in cover(0)) {
        yield (t.z, t.x, t.y);
      }
      return;
    }
    final seen = {for (final t in cover(0)) (t.z, t.x, t.y)};
    yield* seen;
    // Those off the screen last, as few are asked for at once.
    for (final t in cover(_standing)) {
      final tile = (t.z, t.x, t.y);
      if (!seen.contains(tile)) yield tile;
    }
  }

  @override
  void draw(
    ui.Canvas canvas,
    EvalContext context,
    double zoom,
    ui.Offset origin,
    ui.Size size,
    MapView view, {
    required bool drape,
  }) {
    if (urlTemplate == null) return;
    frameNumber++;
    final top = tileZoom(zoom);
    setUpPaint(context);
    final lap = overlap, ring = ringCells;
    final now = clock.elapsedMilliseconds;
    final at = (view.center, view.bearing, view.pitch);
    if (_drawnAt != null && _drawnAt != at) _movedAtMs = now;
    _drawnAt = at;
    final movedAt = _movedAtMs;
    final still = movedAt == null || now - movedAt >= _restMs;
    // Snapped while the map moves, its pictures would shake under all else.
    // A map that has moved stays unsnapped, so that nothing jumps as it stops,
    // unless its tiles can lie pixel for pixel.
    final aligns = _aligns(view, zoom);
    final (snapX, snapY) = movedAt == null || still && aligns
        ? _snap(view)
        : (0.0, 0.0);
    waiting = 0;
    // A later frame snaps a map that stops here.
    fading = !still && aligns;
    for (final (z, x, y) in inView(top, view, variable: drape)) {
      final n = 1 << z;
      final span = 256.0 * math.pow(2, zoom - z);
      final key = tileKey(z, x % n, y);
      final tile = heldTiles[key] ??= RasterTile();
      tile.usedFrame = frameNumber;
      // A tile shaded again once its neighbours land is still on its way.
      if (tile.shading) waiting++;
      final target = ui.Rect.fromLTRB(
        x * span - origin.dx + snapX,
        y * span - origin.dy + snapY,
        (x + 1) * span - origin.dx + snapX + lap,
        (y + 1) * span - origin.dy + snapY + lap,
      );
      var image = tile.image;
      ui.Rect source;
      var from = tile;
      final own = image != null;
      if (image != null) {
        source = ui.Rect.fromLTRB(
          ring,
          ring,
          image.width - ring,
          image.height - ring,
        );
      } else if (tile.empty) {
        continue;
      } else {
        final failed = tile.resting(clock.elapsedMilliseconds);
        if (!tile.missing) {
          loadTile(tile, z, x % n, y);
          final covered = tileStore?.cover.has(z, x % n, y) ?? false;
          if (covered && !failed) waiting++;
        }
        if (drape && z > standsInFrom) {
          final up = standsInFrom;
          final over = heldTiles[tileKey(z - up, (x % n) >> up, y >> up)] ??=
              RasterTile();
          over.usedFrame = frameNumber;
          if (over.image == null) {
            loadTile(over, z - up, (x % n) >> up, y >> up);
          }
        }
        final stand = _standIn(z, x % n, y, ask: tile.missing || failed);
        if (keepsFiner && _finerUnder(z, x % n, y, _finerZooms)) {
          _patch(
            canvas,
            z,
            x % n,
            y,
            target,
            stand,
            drape ? _standIn(z, x % n, y, ask: false, there: true) : null,
            _finerZooms,
            drape: drape,
          );
          continue;
        }
        if (stand == null) {
          _underlay(canvas, z, x % n, y, target, drape: drape);
          continue;
        }
        (image, source, from) = stand;
      }
      (ui.Image, ui.Rect)? meanwhile;
      if (drape && !(onGpu[image] ?? false) && from.replaced == null) {
        final there = _standIn(z, x % n, y, ask: false, there: true);
        if (keepsFiner && _finerUnder(z, x % n, y, _finerZooms)) {
          _patch(
            canvas,
            z,
            x % n,
            y,
            target,
            there,
            there,
            _finerZooms,
            drape: drape,
          );
        } else if (there case (final above, final part, _)) {
          meanwhile = (above, part);
        } else {
          _underChildren(canvas, z, x % n, y, target, drape: drape);
        }
      }
      final opacity = layerPaint.color.a;
      var shown = 1.0;
      if (own && _fadeMs > 0) {
        final now = clock.elapsedMilliseconds;
        shown = (now - (tile.shownAtMs ??= now)) / _fadeMs;
        if (shown < 1) {
          fading = true;
          _underlay(canvas, z, x % n, y, target, drape: drape);
        }
      }
      _put(
        canvas,
        image,
        source,
        target,
        opacity * math.min(shown, 1),
        drape,
        from: from,
        meanwhile: meanwhile,
      );
    }
    callOffUnused();
    final fadedNow = fading;
    fading = fadedNow || _fadedBefore;
    _fadedBefore = fadedNow;
    final across = (size.width / layer.tileSize).ceil() + 1;
    final down = (size.height / layer.tileSize).ceil() + 1;
    trimTiles(across * down * _cachedZooms);
  }

  /// How many zoom levels of the screen's tiles are kept, as MapLibre sizes
  /// its tile cache.
  static const _cachedZooms = 5;

  /// Lets go of the tiles longest out of use until at most [keep] are held,
  /// and never fewer than [maxTiles]; [dropped] is told of each. Those of
  /// the [keptZoom] coarsest levels stay, as they stand in anywhere.
  @protected
  void trimTiles(int keep) => _drop(math.max(keep, maxTiles));

  @override
  void trimMemory() => _drop(0);

  /// Told of each tile let go.
  @protected
  void dropped(int key) {}

  void _drop(int keep) {
    if (heldTiles.length <= keep) return;
    final idle = [
      for (final e in heldTiles.entries)
        if (e.value.usedFrame != frameNumber &&
            !e.value.loading &&
            tileIdOf(e.key).z > keptZoom)
          e,
    ]..sort((a, b) => a.value.usedFrame - b.value.usedFrame);
    for (final e in idle) {
      if (heldTiles.length <= keep) break;
      heldTiles.remove(e.key);
      e.value.image?.dispose();
      dropped(e.key);
    }
  }

  /// Draws [image]'s [source] over [target] at [opacity], or keeps it for
  /// the GPU with [drape]. Until the GPU has [image], it draws what [image]
  /// replaced in tile [from], of the same size, or else [meanwhile].
  void _put(
    ui.Canvas canvas,
    ui.Image image,
    ui.Rect source,
    ui.Rect target,
    double opacity,
    bool drape, {
    RasterTile? from,
    (ui.Image, ui.Rect)? meanwhile,
  }) {
    if (opacity <= 0) return;
    if (drape && from != null) {
      if (onGpu[image] ?? false) {
        from.replaced = null;
      } else if (from.replaced case final before?) {
        meanwhile = (before, source);
      }
    }
    final piece = (
      image: image,
      source: source,
      target: target,
      opacity: opacity,
      filter: layerPaint.colorFilter,
      smooth: layerPaint.filterQuality != ui.FilterQuality.none,
      meanwhile: meanwhile,
      shade: from == null ? null : shadeOver(from, image, source),
    );
    drawn.add(piece);
    if (!drape && !_gathers) lay(canvas, piece);
  }

  /// How [source] of [image], which [tile] shows, is lit as it is drawn; null
  /// for a picture drawn as it is.
  @protected
  PieceShade? shadeOver(RasterTile tile, ui.Image image, ui.Rect source) =>
      null;

  /// `raster-fade-duration`, in milliseconds; 0 for tiles that do not fade.
  double get _fadeMs => switch (layer) {
    PictureTileLayer(:final fadeMs) => fadeMs,
    _ => 0,
  };

  /// A tile of the last frame or the one before drawn faded in: over
  /// raised ground the GPU lays a frame's tiles the frame after.
  bool fading = false;
  bool _fadedBefore = false;

  /// What tile [z]/[x]/[y], fading in over [target], stands over until it
  /// is wholly there, as MapLibre keeps tiles for its cross-fade: the tile
  /// above it, zooming in, and those under it, zooming out.
  void _underlay(
    ui.Canvas canvas,
    int z,
    int x,
    int y,
    ui.Rect target, {
    required bool drape,
  }) {
    final opacity = layerPaint.color.a;
    if (_standIn(z, x, y, ask: false) case (
      final image,
      final source,
      final from,
    )) {
      _put(canvas, image, source, target, opacity, drape, from: from);
    }
    _underChildren(canvas, z, x, y, target, drape: drape);
  }

  /// The four tiles under tile [z]/[x]/[y], those that are loaded, over
  /// [target].
  void _underChildren(
    ui.Canvas canvas,
    int z,
    int x,
    int y,
    ui.Rect target, {
    required bool drape,
  }) {
    final opacity = layerPaint.color.a;
    final ring = ringCells;
    final w = target.width / 2, h = target.height / 2;
    for (var j = 0; j < 2; j++) {
      for (var i = 0; i < 2; i++) {
        final child = heldTiles[tileKey(z + 1, x * 2 + i, y * 2 + j)];
        final image = child?.image;
        if (child == null || image == null) continue;
        child.usedFrame = frameNumber;
        _put(
          canvas,
          image,
          ui.Rect.fromLTRB(ring, ring, image.width - ring, image.height - ring),
          ui.Rect.fromLTWH(target.left + i * w, target.top + j * h, w, h),
          opacity,
          drape,
          from: child,
        );
      }
    }
  }

  /// How many zooms over a tile of raised ground on its way another is asked
  /// for too, to stand in for it.
  @protected
  int get standsInFrom => 99;

  /// Whether ground whose own tile is on its way keeps the finer tiles
  /// there, rather than showing one above it, which may be far coarser.
  @protected
  bool get keepsFiner => false;

  /// How many zooms under a tile its finer ones are looked for.
  static const _finerZooms = 2;

  /// Whether a tile up to [levels] zooms under [z]/[x]/[y] is loaded.
  bool _finerUnder(int z, int x, int y, int levels) {
    for (var i = 0; levels > 0 && i < 4; i++) {
      final cx = x * 2 + (i & 1), cy = y * 2 + (i >> 1);
      if (heldTiles[tileKey(z + 1, cx, cy)]?.image != null ||
          _finerUnder(z + 1, cx, cy, levels - 1)) {
        return true;
      }
    }
    return false;
  }

  /// Draws the loaded tiles up to [levels] zooms under [z]/[x]/[y] over
  /// [target], and [stand], or [there] until the GPU has that, where there
  /// are none: each piece of ground once, as pictures may be see-through.
  void _patch(
    ui.Canvas canvas,
    int z,
    int x,
    int y,
    ui.Rect target,
    (ui.Image, ui.Rect, RasterTile)? stand,
    (ui.Image, ui.Rect, RasterTile)? there,
    int levels, {
    required bool drape,
  }) {
    final opacity = layerPaint.color.a;
    if (!_finerUnder(z, x, y, levels)) {
      if (stand case (final image, final source, final from)) {
        _put(
          canvas,
          image,
          source,
          target,
          opacity,
          drape,
          from: from,
          meanwhile: there == null ? null : (there.$1, there.$2),
        );
      }
      return;
    }
    final ring = ringCells;
    for (var i = 0; i < 4; i++) {
      final dx = i & 1, dy = i >> 1;
      ui.Rect quarter(ui.Rect of) => ui.Rect.fromLTWH(
        of.left + dx * of.width / 2,
        of.top + dy * of.height / 2,
        of.width / 2,
        of.height / 2,
      );
      final above = switch (there) {
        (final image, final source, final from) => (
          image,
          quarter(source),
          from,
        ),
        null => null,
      };
      final finer = heldTiles[tileKey(z + 1, x * 2 + dx, y * 2 + dy)];
      if (finer?.image case final image?) {
        finer!.usedFrame = frameNumber;
        _put(
          canvas,
          image,
          ui.Rect.fromLTRB(ring, ring, image.width - ring, image.height - ring),
          quarter(target),
          opacity,
          drape,
          from: finer,
          meanwhile: above == null ? null : (above.$1, above.$2),
        );
        continue;
      }
      _patch(
        canvas,
        z + 1,
        x * 2 + dx,
        y * 2 + dy,
        quarter(target),
        switch (stand) {
          (final image, final source, final from) => (
            image,
            quarter(source),
            from,
          ),
          null => null,
        },
        above,
        levels - 1,
        drape: drape,
      );
    }
  }

  /// The part of the deepest loaded tile above [z]/[x]/[y] that covers it,
  /// to draw while that tile loads or where it has none. With [ask], the
  /// nearest tile above that may come is asked for, as the tile itself will
  /// not come. As MapLibre's `maxUnderzooming`, no more than ten zoom
  /// levels up. With [there], only one the GPU has.
  (ui.Image, ui.Rect, RasterTile)? _standIn(
    int z,
    int x,
    int y, {
    required bool ask,
    bool there = false,
  }) {
    for (var dz = 1; dz <= math.min(z, 10); dz++) {
      final pz = z - dz, px = x >> dz, py = y >> dz;
      final key = tileKey(pz, px, py);
      var above = heldTiles[key];
      if (above == null && ask && (tileStore?.cover.has(pz, px, py) ?? false)) {
        above = heldTiles[key] = RasterTile();
      }
      if (above == null) continue;
      above.usedFrame = frameNumber;
      var image = above.image;
      if (there && image != null && !(onGpu[image] ?? false)) {
        image = above.replaced;
      }
      if (image == null) {
        if (ask && !above.missing && !above.empty) {
          loadTile(above, pz, px, py);
          if (above.loading) waiting++;
          ask = false;
        }
        continue;
      }
      final ring = ringCells;
      final part = 1 << dz;
      final w = (image.width - 2 * ring) / part;
      final h = (image.height - 2 * ring) / part;
      final left = ring + (x - (px << dz)) * w;
      final top = ring + (y - (py << dz)) * h;
      return (image, ui.Rect.fromLTWH(left, top, w, h), above);
    }
    return null;
  }

  /// Where the last frame was seen from, and when that last changed.
  (WorldPoint, double, double)? _drawnAt;
  int? _movedAtMs;

  /// How long the map lies still before it counts as stopped: a slow drag has
  /// frames in which it does not move.
  static const _restMs = 200;

  /// Whether the pixels of a tile can fall on the screen's in [view].
  static bool _aligns(MapView view, double zoom) {
    final quarters = view.bearing / 90;
    return view.pitch == 0 &&
        zoom == zoom.roundToDouble() &&
        quarters == quarters.roundToDouble();
  }

  /// How far to move the tiles so the world's pixels fall on the screen's,
  /// as MapLibre's `alignedProjMatrix` aligns a map at rest: a tile at its
  /// own zoom is then drawn pixel for pixel instead of blurred across two,
  /// turned a quarter or a half included. The centre is rounded to a whole
  /// world pixel, plus half of one turned with the map along a side of the
  /// screen an odd number of pixels long.
  static (double, double) _snap(MapView view) {
    final b = -view.bearing * math.pi / 180;
    final cos = math.cos(b), sin = math.sin(b);
    final xShift = (view.width % 2) / 2, yShift = (view.height % 2) / 2;
    final cx = view.center.x, cy = view.center.y;
    final dx = cx - cx.roundToDouble() + cos * xShift + sin * yShift;
    final dy = cy - cy.roundToDouble() + cos * yShift + sin * xShift;
    return (dx > 0.5 ? dx - 1 : dx, dy > 0.5 ? dy - 1 : dy);
  }

  /// The picture [bytes] hold, or null when they hold none.
  static Future<ui.Image?> _pictureOf(Uint8List bytes) async {
    try {
      final codec = await ui.instantiateImageCodec(bytes);
      try {
        return (await codec.getNextFrame()).image;
      } finally {
        codec.dispose();
      }
    } on Exception {
      return null;
    }
  }

  @protected
  Future<void> loadTile(RasterTile tile, int z, int x, int y) async {
    if (tile.loading || tile.empty || tile.missing) return;
    if (_loading >= _maxLoading) return;
    if (!(tileStore?.cover.has(z, x, y) ?? false)) return;
    if (tile.resting(clock.elapsedMilliseconds)) return;
    tile.loading = true;
    _loading++;
    final cancel = tile.cancel = Cancel();
    try {
      final store = tileStore!;
      final (:bytes, :picture) = await readReadable(
        read: (fresh) => store.read(z, x, y, cancel: cancel, fresh: fresh),
        make: (Uint8List? bytes) async {
          if (bytes == null || bytes.isEmpty) {
            return (bytes: bytes, picture: null);
          }
          final picture = await _pictureOf(bytes);
          return picture == null ? null : (bytes: bytes, picture: picture);
        },
        forget: () => store.forget(z, x, y),
      );
      if (bytes == null) {
        tile.missing = true;
        if (!closed) onLoaded();
        return;
      }
      if (picture == null) {
        tile.empty = true;
        return;
      }
      decodedFrom(picture, bytes);
      await keepDecoded(tile, picture, z, x, y);
      tile.failures = 0;
    } on Cancelled {
      // Asked for again whenever it is in view again.
    } catch (e) {
      tile
        ..failedAtMs = clock.elapsedMilliseconds
        ..failures += 1;
      if (!closed) onError?.call(e);
    } finally {
      tile.loading = false;
      tile.cancel = null;
      _loading--;
    }
  }

  /// Lets go of every tile, to be read again.
  @protected
  void forgetTiles() {
    for (final t in heldTiles.values) {
      t.image?.dispose();
    }
    heldTiles.clear();
  }

  @override
  void hidden() {
    frameNumber++;
    callOffUnused();
  }

  /// Calls off the downloads of tiles out of view for a third of a second, as
  /// MapLibre aborts the tiles it no longer keeps: few are fetched at once,
  /// and one the camera has left would keep the view's own waiting.
  @protected
  void callOffUnused() {
    if (_loading == 0) return;
    for (final tile in heldTiles.values) {
      if (tile.loading && frameNumber - tile.usedFrame > 20) {
        tile.cancel?.cancel();
      }
    }
  }

  @override
  void close() {
    super.close();
    _retry.stop();
    tileStore?.close();
    forgetTiles();
  }
}

/// Picture tiles, drawn as they come.
final class PictureTiles extends TileDrawing<PictureTileLayer> {
  PictureTiles(
    super.layer, {
    required super.config,
    required super.onLoaded,
    required super.onError,
    required super.rest,
  });

  /// Tiles meet edge to edge, unsmoothed, so neither a gap nor a stretched
  /// picture shows between them, as on MapLibre's GPU.
  @override
  double get overlap => 0;

  @override
  double get ringCells => 0;

  /// Smoothed with mipmaps, as MapLibre samples raster tiles, so far
  /// tiles of a pitched map average out instead of shimmering.
  @override
  void setUpPaint(EvalContext context) => layerPaint
    ..filterQuality = layer.nearestAt(context)
        ? ui.FilterQuality.none
        : ui.FilterQuality.medium
    ..isAntiAlias = false
    ..colorFilter = layer.adjust?.filter(context);

  @override
  Future<void> keepDecoded(
    RasterTile tile,
    ui.Image image,
    int z,
    int x,
    int y,
  ) async {
    if (closed) return image.dispose();
    tile.image = image;
    onLoaded();
  }
}
