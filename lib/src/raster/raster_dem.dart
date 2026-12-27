import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show kIsWeb, visibleForTesting;

import '../camera/mercator.dart';
import '../camera/view.dart';
import '../platform.dart';
import '../render/map_renderer.dart' show RasterPiece;
import '../style/expr.dart';
import '../style/raster_style.dart';
import '../terrain/dem_tile.dart';
import '../tiles/recent_peak.dart';
import '../tiles/tile_id.dart';
import 'raster.dart';
import 'shade_light.dart';
import 'slope_shader.dart';

/// Tiles of heights, shaded as light falling on the ground. Where the light
/// turns with the screen a tile is kept as its slopes, which a shader lights
/// in every frame. Where it stays, or no shader can light it, a tile is a
/// picture shaded once, and again when its light changes. Each is worked out
/// again as the tiles around it arrive, so its edges blend.
final class ShadedTiles extends TileDrawing<HillshadeLayer> {
  ShadedTiles(
    super.layer, {
    required super.config,
    required super.onLoaded,
    required super.onError,
    required super.rest,
  }) {
    if (layer.relief.turnsWithScreen) unawaited(SlopeShader.load());
  }

  /// See-through shading would be twice as dark where tiles lap, so the
  /// tiles share their edges exactly, drawn without anti-aliasing so every
  /// pixel belongs to one tile.
  @override
  double get overlap => 0;

  /// A shaded tile carries a ring one cell wide of what lies past its edge,
  /// so the picture blends into the next tile's.
  @override
  double get ringCells => 1;

  @override
  bool get keepsFiner => true;

  /// The tiles [TerrainTiles] raises the ground by first, so they cost no
  /// download of their own.
  @override
  int get standsInFrom => TerrainTiles.coarser;

  @override
  void setUpPaint(EvalContext context) => layerPaint
    ..filterQuality = layer.nearestAt(context)
        ? ui.FilterQuality.none
        : ui.FilterQuality.low
    ..isAntiAlias = false
    ..colorFilter = null;

  /// How long the map has to hold its bearing before pictures already drawn,
  /// tiles' own or raised ground's, are lit from the new side.
  static const _still = Duration(milliseconds: 120);

  /// How many tiles are lit again at once.
  static const _lanes = 4;

  /// The bearing the ground is lit for, in degrees, and the last frame's.
  double _litFor = 0;
  double? _bearing;
  Timer? _settling;
  bool _relighting = false;

  /// What the light on pictures comes from but for their place, and how many
  /// times that changed, so that a still light is not weighed every frame.
  (ReliefPaint, double)? _changing;
  int _lightNumber = 0;

  /// This frame's light, for the shader, the same one while it shines the
  /// same, and the frame's time.
  ShadeLight? _light;
  double _nowMs = 0;

  final _painter = SlopePainter();

  /// Whether tiles are lit by the shader as they are drawn. It holds from
  /// before the first tile is worked out until the style changes.
  bool get _byShader => SlopeShader.ready && layer.relief.suitsShader;

  @override
  void restyle(RasterLayer next) {
    final before = _byShader;
    super.restyle(next);
    if (_byShader != before) forgetTiles();
  }

  @override
  PieceShade? shadeOver(RasterTile tile, ui.Image image, ui.Rect source) {
    if (!tile.sloped) return null;
    final perRow = (tile.south - tile.north) / (image.height - 2 * ringCells);
    return (
      light: _light!,
      north: tile.north + perRow * (source.top - ringCells),
      south: tile.north + perRow * (source.bottom - ringCells),
    );
  }

  @override
  void lay(ui.Canvas canvas, RasterPiece piece) {
    if (piece.shade case final shade?) {
      _painter.draw(canvas, piece, shade);
    } else {
      super.lay(canvas, piece);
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
    final relief = layer.relief, byShader = _byShader;
    if (relief.turnsWithScreen) {
      _follow(view.bearing, atOnce: byShader && !drape);
    }
    if (byShader) {
      final light = _lightOf(relief, context, _litFor);
      if (!(_light?.shadesAs(light) ?? false)) _light = light;
      _painter.begin();
    } else if (_changing != (relief, _litFor)) {
      _changing = (relief, _litFor);
      _lightNumber++;
    }
    _nowMs = context.nowMs;
    super.draw(canvas, context, zoom, origin, size, view, drape: drape);
    if (urlTemplate == null) return;
    _shadeNext();
    if (!byShader) {
      if (_settling == null) _catchUp();
      _dropSlopes();
    }
    if (_settling != null || _relighting) waiting++;
  }

  /// How many zooms over the tiles to come others are asked for too.
  static const _over = [6, 3];

  /// While the camera rises, asks for tiles a few zooms over those of
  /// [soon]: it leaves each zoom before that zoom's own tiles are here, and
  /// ground shaded from the coarsest ones would end in a straight edge
  /// beside the sharp ground it comes from.
  @override
  void prepare(MapView view, MapView soon, {required bool drape}) {
    if (urlTemplate == null || soon.zoom >= view.zoom) return;
    final asked = <int>{};
    for (final (z, x, y) in inView(
      tileZoom(soon.zoom + 1),
      soon,
      variable: drape,
    )) {
      for (final up in _over) {
        if (z < up) continue;
        final id = TileId(z - up, (x % (1 << z)) >> up, y >> up);
        final key = tileKey(id.z, id.x, id.y);
        if (!asked.add(key)) continue;
        final tile = heldTiles[key] ??= RasterTile();
        tile.usedFrame = frameNumber;
        if (tile.image == null) unawaited(loadTile(tile, id.z, id.x, id.y));
      }
    }
  }

  /// Lights the ground for [bearing]: [atOnce] where each frame lights it
  /// anew, else once the map stops turning. A slot of raised ground is drawn
  /// again with all that lies in it, too dear for every slot in every frame.
  void _follow(double bearing, {required bool atOnce}) {
    if (atOnce || _bearing == null) {
      _settling?.cancel();
      _settling = null;
      _litFor = bearing;
    } else if (bearing != _bearing) {
      _settling?.cancel();
      _settling = bearing == _litFor
          ? null
          : Timer(_still, () {
              _settling = null;
              _litFor = _bearing!;
              onLoaded();
            });
    }
    _bearing = bearing;
  }

  /// The light over tile row [y] at zoom [z] that a picture is shaded with.
  ShadeLight _lightOver(int z, int y) => _lightOf(
    layer.relief,
    EvalContext()
      ..zoom = z.toDouble()
      ..nowMs = _nowMs,
    _litFor,
    north: latitudeAt(y / (1 << z)),
    south: latitudeAt((y + 1) / (1 << z)),
  );

  /// The pictures of the last frame shaded with another light than now falls
  /// on them, those being shaded left out.
  List<(RasterTile, int, ShadeLight)> _unlit() {
    final out = <(RasterTile, int, ShadeLight)>[];
    for (final MapEntry(:key, value: tile) in heldTiles.entries) {
      final lit = tile.lit;
      if (lit == null ||
          tile.litAsOf == _lightNumber ||
          tile.usedFrame != frameNumber ||
          tile.shading) {
        continue;
      }
      final id = tileIdOf(key);
      final light = _lightOver(id.z, id.y);
      if (light.shadesAs(lit)) {
        tile.litAsOf = _lightNumber;
      } else {
        out.add((tile, key, light));
      }
    }
    return out;
  }

  /// Has the pictures in view that are lit wrong shaded again, those whose
  /// slopes are gone from their heights, read once more.
  void _catchUp() {
    final again = <(RasterTile, int, ShadeLight)>[];
    for (final (tile, key, light) in _unlit()) {
      if (tile.slopes != null) {
        again.add((tile, key, light));
        continue;
      }
      final id = tileIdOf(key);
      unawaited(loadTile(tile, id.z, id.x, id.y));
      if (tile.loading) waiting++;
    }
    if (again.isNotEmpty) unawaited(_relight(again));
  }

  /// Lets go of the slopes of tiles out of view for a while: they are half as
  /// large as the pictures, and few tiles are ever shaded again.
  void _dropSlopes() {
    for (final tile in heldTiles.values) {
      if (frameNumber - tile.usedFrame > slopesKept) tile.slopes = null;
    }
  }

  /// How many frames a tile keeps its slopes out of view.
  @visibleForTesting
  static const slopesKept = 60;

  /// Shades the pictures in view with the light now on them, and shows them
  /// all at once, so no two beside each other are lit from different sides
  /// for long.
  Future<void> _relight(List<(RasterTile, int, ShadeLight)> tiles) async {
    if (_relighting) return;
    _relighting = true;
    final lit = <(int, RasterTile, Uint8List, ui.Image)>[];
    try {
      final left = tiles.iterator;
      Future<void> lane() async {
        while (!closed && left.moveNext()) {
          final (tile, key, light) = left.current;
          final slopes = tile.slopes;
          if (slopes == null) continue;
          tile.lit = light;
          final (:image, slopes: _) = await _render(
            ShadeInput.slopes(slopes, tile.width, tile.height),
            light,
          );
          lit.add((key, tile, slopes, image));
        }
      }

      await Future.wait([for (var i = 0; i < _lanes; i++) lane()]);
    } catch (e) {
      if (!closed) onError?.call(e);
    } finally {
      _relighting = false;
      for (final (key, tile, slopes, image) in lit) {
        // Shaded again meanwhile with a tile beside it that arrived.
        if (closed ||
            !identical(heldTiles[key], tile) ||
            !identical(tile.slopes ?? slopes, slopes)) {
          image.dispose();
        } else {
          tile.replaceImage(image);
        }
      }
      if (!closed) onLoaded();
    }
  }

  @override
  void close() {
    _settling?.cancel();
    super.close();
  }

  @override
  Future<void> keepDecoded(
    RasterTile tile,
    ui.Image image,
    int z,
    int x,
    int y,
  ) async {
    // The single pixel some servers send where they have no heights.
    if (image.width < 2 || image.height < 2) {
      image.dispose();
      tile.empty = true;
      return;
    }
    final data = await imagePixels(image);
    tile
      ..pixels = data!.buffer.asUint8List()
      ..width = image.width
      ..height = image.height
      ..edges = _edgesOf(data.buffer.asUint8List(), image.width, image.height);
    image.dispose();
    if (layer.relief.turnsWithScreen) await SlopeShader.load();
    _reshade(tile, z, x, y);
    for (final (dx, dy) in _around) {
      final beside = _beside(z, x + dx, y + dy);
      if (beside != null && beside.pixels != null) {
        _reshade(beside, z, (x + dx) % (1 << z), y + dy);
      }
    }
    _shadeNext();
  }

  @override
  Future<void> loadTile(RasterTile tile, int z, int x, int y) async {
    if (tile.shading) return;
    tile.askedFrame = frameNumber;
    await super.loadTile(tile, z, x, y);
    _shadeNext();
  }

  /// Above, below, left and right, in the order a tile's [RasterTile.edges]
  /// are kept.
  static const List<(int, int)> _around = [(0, -1), (0, 1), (-1, 0), (1, 0)];

  RasterTile? _beside(int z, int x, int y) {
    final n = 1 << z;
    if (y < 0 || y >= n) return null;
    return heldTiles[tileKey(z, x % n, y)];
  }

  /// The two rows along the top and bottom and the two columns along the
  /// left and right of a tile of heights.
  static List<Uint8List> _edgesOf(Uint8List pixels, int width, int height) {
    Uint8List rows(int first) => Uint8List.sublistView(
      pixels,
      first * width * 4,
      (first + 2) * width * 4,
    );
    Uint8List columns(int first) {
      final out = Uint8List(height * 8);
      for (var y = 0; y < height; y++) {
        final from = (y * width + first) * 4;
        out.setRange(y * 8, y * 8 + 8, pixels, from);
      }
      return out;
    }

    return [
      Uint8List.fromList(rows(0)),
      Uint8List.fromList(rows(height - 2)),
      columns(0),
      columns(width - 2),
    ];
  }

  /// The tiles to work out, in the order they came, by their keys.
  final Map<int, RasterTile> _toShade = {};
  int _shadingNow = 0;

  /// How many times a tile was worked out.
  @visibleForTesting
  int shadings = 0;

  /// How many tiles are worked out at once: in a browser one worker does it,
  /// with the next at hand.
  static const _shaders = kIsWeb ? 2 : 4;

  /// Has [tile] worked out with what is known of the tiles around it, and
  /// again when one of them arrives meanwhile.
  void _reshade(RasterTile tile, int z, int x, int y) {
    if (tile.shading) {
      tile.shadeAgain = true;
      return;
    }
    tile.shading = true;
    _toShade[tileKey(z, x, y)] = tile;
  }

  /// Works out the tiles that wait, those first that none beside is to come
  /// for. One that shows already waits for all beside it, so it is worked
  /// out once more and not once for each.
  void _shadeNext() {
    while (!closed && _shadingNow < _shaders && _toShade.isNotEmpty) {
      int? next;
      for (final MapEntry(:key, value: tile) in [..._toShade.entries]) {
        if (!identical(heldTiles[key], tile)) {
          _toShade.remove(key);
          continue;
        }
        if (!_awaits(key)) {
          next = key;
          break;
        }
        if (tile.image == null) next ??= key;
      }
      if (next == null) return;
      final id = tileIdOf(next);
      _shadingNow++;
      shadings++;
      unawaited(
        _shade(_toShade.remove(next)!, id.z, id.x, id.y).whenComplete(() {
          _shadingNow--;
          _shadeNext();
        }),
      );
    }
  }

  /// Whether a tile beside the one of [key] is on its way.
  bool _awaits(int key) {
    final id = tileIdOf(key);
    return _around.any((step) {
      final beside = _beside(id.z, id.x + step.$1, id.y + step.$2);
      return beside != null &&
          beside.edges == null &&
          !beside.empty &&
          !beside.missing &&
          !beside.resting(clock.elapsedMilliseconds) &&
          (beside.loading || frameNumber - beside.askedFrame < 2);
    });
  }

  Future<void> _shade(RasterTile tile, int z, int x, int y) async {
    tile.shadeAgain = false;
    try {
      final pixels = tile.pixels;
      if (pixels == null) return;
      final n = 1 << z;
      var complete = true;
      final sides = <Uint8List?>[
        for (var i = 0; i < 4; i++)
          () {
            final (dx, dy) = _around[i];
            if (y + dy < 0 || y + dy >= n) return null;
            final beside = _beside(z, x + dx, y + dy);
            final edges = beside?.edges;
            if (edges == null ||
                beside!.width != tile.width ||
                beside.height != tile.height) {
              complete = false;
              return null;
            }
            // The side of the other tile that faces this one.
            return edges[i ^ 1];
          }(),
      ];
      final byShader = _byShader;
      final light = _lightOver(z, y);
      final (:image, :slopes) = await _render(
        ShadeInput.heights(
          pixels,
          tile.width,
          tile.height,
          zoom: z,
          terrarium: layer.relief.terrarium,
          sides: sides,
        ),
        byShader ? null : light,
      );
      if (closed || !identical(_beside(z, x, y), tile)) {
        image.dispose();
        return;
      }
      tile
        ..replaceImage(image)
        ..sloped = byShader
        ..north = light.north
        ..south = light.south
        ..slopes = slopes
        ..lit = byShader ? null : light;
      if (complete && !tile.shadeAgain) tile.pixels = null;
    } catch (e) {
      tile
        ..failedAtMs = clock.elapsedMilliseconds
        ..failures += 1;
      if (!closed) onError?.call(e);
    } finally {
      tile.shading = false;
      if (!closed) {
        if (tile.shadeAgain) _reshade(tile, z, x, y);
        onLoaded();
      }
    }
  }

  /// The light [relief] throws on a map turned to [bearing], its paint read
  /// in [context], on ground from latitude [north] to [south].
  static ShadeLight _lightOf(
    ReliefPaint relief,
    EvalContext context,
    double bearing, {
    double north = 0,
    double south = 0,
  }) {
    List<double> premultiplied(Object? colour, Rgba fallback) {
      final c = Rgba.of(colour) ?? fallback;
      return [c.r * c.a, c.g * c.a, c.b * c.a, c.a];
    }

    final turned = relief.turnsWithScreen ? bearing : 0.0;
    T at<T>(List<T> values, int i) => values[math.min(i, values.length - 1)];
    return ShadeLight(
      method: ShadeLight.methods.indexOf(relief.method).clamp(0, 4),
      intensity: (asNumber(relief.exaggeration(context)) ?? 0.5).toDouble(),
      north: north,
      south: south,
      accent: premultiplied(relief.accent?.call(context), Rgba.black),
      lights: [
        for (var i = 0; i < relief.lights; i++) ...[
          (at(relief.directions, i) + turned) * math.pi / 180,
          at(relief.altitudes, i) * math.pi / 180,
          ...premultiplied(at(relief.shadows, i)(context), Rgba.black),
          ...premultiplied(at(relief.highlights, i)(context), Rgba.black),
        ],
      ],
    );
  }

  /// Turns a tile of heights, or its slopes, into a picture one cell larger
  /// on every side than the tile: of shadow and highlight under [light], with
  /// the slopes it was made from, or of the slopes themselves without one.
  static Future<({ui.Image image, Uint8List? slopes})> _render(
    ShadeInput input,
    ShadeLight? light,
  ) async {
    final width = input.width + 2, height = input.height + 2;
    if (kIsWeb) {
      final worker = ShadeWorker.instance;
      Future<({ui.Image image, Uint8List? slopes})> ask() async {
        final (raster, slopes) = await worker.render(input, light);
        return (
          image: await imageFromRaster(raster, width, height, readable: true),
          slopes: slopes,
        );
      }

      final plain = worker.plain;
      try {
        return await ask();
      } on Object {
        if (plain) rethrow;
        worker.plain = true;
        return ask();
      }
    }
    final (picture, slopes) = await _renderAside(input, light);
    return (
      image: await imageFromRgba(picture, width, height, readable: true),
      slopes: slopes,
    );
  }

  static Future<(Uint8List, Uint8List?)> _renderAside(
    ShadeInput input,
    ShadeLight? light,
  ) => runAside(() => input.render(light));
}

extension on ReliefPaint {
  /// How many lights shine: only one method takes more than one.
  int get lights => method != 'multidirectional'
      ? 1
      : [
          directions.length,
          altitudes.length,
          shadows.length,
          highlights.length,
        ].reduce(math.max);

  /// Light that stays on the ground is not worked out anew in every frame:
  /// a picture of it costs the GPU next to nothing to draw.
  bool get suitsShader => turnsWithScreen && lights <= ShadeLight.mostInShader;
}

/// What a tile is shaded from: its heights and those along the tiles
/// around it, or the slopes an earlier shading worked out from them.
class ShadeInput {
  ShadeInput.heights(
    this.cells,
    this.width,
    this.height, {
    required this.zoom,
    required this.terrarium,
    this.sides = const [null, null, null, null],
  }) : sloped = false;

  ShadeInput.slopes(this.cells, this.width, this.height)
    : sloped = true,
      zoom = 0,
      terrarium = false,
      sides = const [null, null, null, null];

  /// Four bytes of height a cell, or as [slopesOf] gives them.
  final Uint8List cells;
  final int width, height;

  /// The tile's zoom, which its heights are steepened for.
  final int zoom;
  final bool terrarium;
  final List<Uint8List?> sides;

  /// Whether [cells] are slopes.
  final bool sloped;

  /// The tile's picture under [light], and its slopes when they are new; or
  /// with no light a picture of the slopes alone.
  (Uint8List, Uint8List?) render(ShadeLight? light) {
    final slopes = sloped
        ? cells
        : slopesOf(cells, width, height, terrarium, zoom, sides: sides);
    if (light == null) return (pictureOfSlopes(slopes), null);
    return (shadeSlopes(slopes, width, height, light), sloped ? null : slopes);
  }
}

/// Shades tiles of heights in the worker vmap ships, in a browser, where
/// [runAside] has no thread to give but the page's own; the page gets an
/// image back without copying its pixels.
class ShadeWorker {
  ShadeWorker._() {
    startWorker(
      shadeWorkerMain,
      const [tag],
      _reply,
      script: workerScript,
      debugName: 'vmap shading',
    ).then((worker) {
      _worker = worker;
      for (final m in _queued) {
        worker.send(m);
      }
      _queued.clear();
    });
  }

  static final instance = ShadeWorker._();

  /// What the first message to a worker that shades heights is.
  static const tag = 'vmap shade';

  /// Whether pictures come as pixels, which no browser loses on the way.
  bool plain = plainRasters;

  Worker? _worker;
  final List<List<Object?>> _queued = [];
  final Map<int, Completer<(Object, Uint8List?)>> _waiting = {};
  int _next = 0;

  /// What [ShadeInput.render] makes of [input], its picture ready for
  /// [imageFromRaster].
  Future<(Object, Uint8List?)> render(ShadeInput input, ShadeLight? light) {
    final id = _next++;
    final done = _waiting[id] = Completer<(Object, Uint8List?)>();
    final message = <Object?>[
      id,
      input.cells,
      input.width,
      input.height,
      input.zoom,
      input.terrarium ? 1 : 0,
      input.sloped ? 1 : 0,
      plain ? 1 : 0,
      ...input.sides,
      if (light != null) ...[
        light.method,
        light.intensity,
        light.north,
        light.south,
        Float64List.fromList(light.accent),
        Float64List.fromList(light.lights),
      ],
    ];
    final worker = _worker;
    if (worker == null) {
      _queued.add(message);
    } else {
      worker.send(message);
    }
    return done.future;
  }

  void _reply(Object? message) {
    final m = message! as List<Object?>;
    _waiting.remove(m[0]! as int)?.complete((m[1]!, m[2] as Uint8List?));
  }
}

/// What a worker shading heights runs: [ShadeWorker]'s other half.
Future<void> shadeWorkerMain(
  List<Object?> init,
  void Function(Object? message) send,
  Stream<Object?> inbox,
) async {
  await for (final request in inbox) {
    final m = request! as List<Object?>;
    final cells = m[1]! as Uint8List;
    final width = m[2]! as int, height = m[3]! as int;
    final input = m[6] == 1
        ? ShadeInput.slopes(cells, width, height)
        : ShadeInput.heights(
            cells,
            width,
            height,
            zoom: m[4]! as int,
            terrarium: m[5] == 1,
            sides: [for (var i = 8; i < 12; i++) m[i] as Uint8List?],
          );
    final (picture, slopes) = input.render(
      m.length == 12
          ? null
          : ShadeLight(
              method: m[12]! as int,
              intensity: (m[13]! as num).toDouble(),
              north: (m[14]! as num).toDouble(),
              south: (m[15]! as num).toDouble(),
              accent: m[16]! as Float64List,
              lights: m[17]! as Float64List,
            ),
    );
    final raster = await rasterForPage(
      picture,
      width + 2,
      height + 2,
      plain: m[7] == 1,
    );
    send([m[0], raster, slopes]);
  }
}

/// Tiles of heights coloured by a ramp over the elevation.
final class ReliefTiles extends TileDrawing<ColorReliefLayer> {
  ReliefTiles(
    super.layer, {
    required super.config,
    required super.onLoaded,
    required super.onError,
    required super.rest,
  });

  @override
  double get overlap => 0;

  @override
  double get ringCells => 0;

  @override
  void setUpPaint(EvalContext context) => layerPaint
    ..filterQuality = layer.resampling(context) == 'nearest'
        ? ui.FilterQuality.none
        : ui.FilterQuality.low
    ..isAntiAlias = false
    ..colorFilter = null;

  @override
  Future<void> keepDecoded(
    RasterTile tile,
    ui.Image image,
    int z,
    int x,
    int y,
  ) async {
    final data = await imagePixels(image);
    final width = image.width, height = image.height;
    image.dispose();
    if (data == null) return;
    final layer = this.layer;
    final pixels = data.buffer.asUint8List();
    final coloured = await runAside(
      () => colorHeights(
        pixels,
        width,
        height,
        layer.encoding,
        layer.elevations,
        layer.colors,
      ),
    );
    final picture = await imageFromRgba(
      coloured,
      width,
      height,
      readable: true,
    );
    if (closed) return picture.dispose();
    tile.replaceImage(picture);
    onLoaded();
  }
}

/// Colours a tile of heights through a ramp of [elevations] and
/// premultiplied [colors], blended between stops as MapLibre's
/// color-relief shader does.
Uint8List colorHeights(
  Uint8List pixels,
  int width,
  int height,
  DemEncoding encoding,
  Float64List elevations,
  Float64List colors,
) {
  final stops = elevations.length;
  final out = Uint8List(width * height * 4);
  var o = 0;
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final at = (y * width + x) * 4;
      final metres =
          pixels[at] * encoding.red +
          pixels[at + 1] * encoding.green +
          pixels[at + 2] * encoding.blue -
          encoding.baseShift;
      var l = 0, r = stops - 1;
      while (r - l > 1) {
        final m = (l + r) >> 1;
        if (metres < elevations[m]) {
          r = m;
        } else {
          l = m;
        }
      }
      final span = elevations[r] - elevations[l];
      final along = (l + (span == 0 ? 0 : (metres - elevations[l]) / span))
          .clamp(0.0, stops - 1.0);
      final low = along.floor().clamp(0, stops - 2);
      final t = along - low;
      for (var k = 0; k < 4; k++) {
        final a = colors[low * 4 + k], b = colors[(low + 1) * 4 + k];
        out[o++] = ((a + (b - a) * t).clamp(0.0, 1.0) * 255).round();
      }
    }
  }
  return out;
}

/// Shades a grid of heights, a tile at zoom [z], as [light] says, the way MapLibre's hillshade
/// shaders do, into premultiplied RGBA that is clear on flat ground.
Uint8List shadeHeights(
  Uint8List pixels,
  int width,
  int height,
  bool terrarium,
  int z,
  ShadeLight light, {
  List<Uint8List?> sides = const [null, null, null, null],
}) => shadeSlopes(
  slopesOf(pixels, width, height, terrarium, z, sides: sides),
  width,
  height,
  light,
);

/// How steeply a grid of heights, a tile at zoom [z], rises to the east and
/// to the south, a byte each a cell, as MapLibre's prepare pass keeps them.
///
/// The slopes are one cell larger on every side than the grid. [sides] are
/// the two rows or columns of the tiles above, below, left and right that
/// face this one, nearest last for above and left, nearest first for below
/// and right. Where one is missing the edge's own slope is carried on
/// outwards, which keeps the edge from being drawn as a line.
Uint8List slopesOf(
  Uint8List pixels,
  int width,
  int height,
  bool terrarium,
  int z, {
  List<Uint8List?> sides = const [null, null, null, null],
}) {
  double metres(Uint8List from, int at) {
    final r = from[at], g = from[at + 1], b = from[at + 2];
    return terrarium
        ? r * 256 + g + b / 256 - 32768
        : -10000 + (r * 65536 + g * 256 + b) * 0.1;
  }

  final w = width + 4;
  final h = height + 4;
  final heights = Float32List(w * h);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      heights[(y + 2) * w + x + 2] = metres(pixels, (y * width + x) * 4);
    }
  }
  final above = sides[0], below = sides[1], left = sides[2], right = sides[3];
  for (var x = 2; x < w - 2; x++) {
    for (var k = 1; k >= 0; k--) {
      heights[k * w + x] = above != null
          ? metres(above, (k * width + x - 2) * 4)
          : 2 * heights[(k + 1) * w + x] - heights[(k + 2) * w + x];
    }
    for (var k = 0; k < 2; k++) {
      final y = h - 2 + k;
      heights[y * w + x] = below != null
          ? metres(below, (k * width + x - 2) * 4)
          : 2 * heights[(y - 1) * w + x] - heights[(y - 2) * w + x];
    }
  }
  for (var y = 0; y < h; y++) {
    final inside = y >= 2 && y < h - 2;
    for (var k = 1; k >= 0; k--) {
      heights[y * w + k] = inside && left != null
          ? metres(left, ((y - 2) * 2 + k) * 4)
          : 2 * heights[y * w + k + 1] - heights[y * w + k + 2];
    }
    for (var k = 0; k < 2; k++) {
      final x = w - 2 + k;
      heights[y * w + x] = inside && right != null
          ? metres(right, ((y - 2) * 2 + k) * 4)
          : 2 * heights[y * w + x - 1] - heights[y * w + x - 2];
    }
  }
  final out = Uint8List((width + 2) * (height + 2) * 2);
  // The slope from a Sobel kernel, steepened below zoom 15 so hills still
  // show far out.
  final factor = z < 2 ? 0.4 : (z < 4.5 ? 0.35 : 0.3);
  final steepen = z < 15 ? (z - 15) * factor : 0.0;
  final scale = width / math.pow(2, steepen + 3 + 25.2562 - z);
  int stored(double v) => ((v / 8 + 128 / 255).clamp(0.0, 1.0) * 255).round();
  var o = 0;
  for (var y = 0; y < height + 2; y++) {
    for (var x = 0; x < width + 2; x++) {
      final at0 = y * w + x;
      final a = heights[at0];
      final b = heights[at0 + 1];
      final c = heights[at0 + 2];
      final d = heights[at0 + w];
      final f = heights[at0 + w + 2];
      final g = heights[at0 + 2 * w];
      final h = heights[at0 + 2 * w + 1];
      final i = heights[at0 + 2 * w + 2];
      out[o++] = stored(((c + 2 * f + i) - (a + 2 * d + g)) * scale);
      out[o++] = stored(((g + 2 * h + i) - (a + 2 * b + c)) * scale);
    }
  }
  return out;
}

/// The [slopes] of a tile as the red and green of an opaque picture, for the
/// shader to read.
Uint8List pictureOfSlopes(Uint8List slopes) {
  final out = Uint8List(slopes.length * 2);
  for (var from = 0, o = 0; from < slopes.length; from += 2, o += 4) {
    out
      ..[o] = slopes[from]
      ..[o + 1] = slopes[from + 1]
      ..[o + 3] = 255;
  }
  return out;
}

/// Shades the [slopes] of a tile [width] by [height] cells, as [slopesOf]
/// gives them, into premultiplied RGBA of as many cells.
Uint8List shadeSlopes(
  Uint8List slopes,
  int width,
  int height,
  ShadeLight light,
) {
  final out = Uint8List(slopes.length * 2);
  final colour = Float64List(4);
  var from = 0, o = 0;
  for (var y = 0; y < height + 2; y++) {
    // Slopes are shallower on the ground than on the map away from the
    // equator, by the cosine of the latitude.
    final share = (y - 0.5) / height;
    final latitude = light.north + (light.south - light.north) * share;
    final cosine = math.cos(latitude * math.pi / 180);
    double steep(int stored) => (stored / 255 * 8 - 128 / 255 * 8) / cosine;
    for (var x = 0; x < width + 2; x++) {
      light.shade(steep(slopes[from++]), steep(slopes[from++]), colour);
      for (var k = 0; k < 4; k++) {
        out[o++] = (colour[k].clamp(0.0, 1.0) * 255).round();
      }
    }
  }
  return out;
}

/// The heights of a `terrain` source: the tiles a view asks for, decoded
/// off the UI isolate into [heights], never drawn on the canvas.
final class TerrainTiles extends TileDrawing<TerrainLayer> {
  TerrainTiles(
    super.layer, {
    required super.config,
    required super.onLoaded,
    required super.onError,
    required super.rest,
  });

  late final DemTiles heights = DemTiles()..awaits = _awaits;

  bool _awaits(int z, int x, int y) {
    final up = math.max(0, z - deepestZoom);
    z -= up;
    x >>= up;
    y >>= up;
    for (; z >= 0; z--, x >>= 1, y >>= 1) {
      final key = tileKey(z, x, y);
      final tile = heldTiles[key];
      if (tile == null) continue;
      if (tile.empty || _empty.contains(key)) continue;
      if (tile.missing || tile.failures > 0) {
        // The next [want] asks for the one over it.
        if (z > 0 && !heldTiles.containsKey(tileKey(z - 1, x >> 1, y >> 1))) {
          return true;
        }
        continue;
      }
      if (tileStore?.cover.has(z, x, y) ?? false) return true;
    }
    return false;
  }

  final _asked = RecentPeak();

  /// How many zooms over the tiles in view those are that come first.
  static const coarser = 4;

  /// Tiles that came back holding no heights, kept so they are not asked
  /// for again; their parents' heights stand in.
  final Set<int> _empty = {};

  /// The deepest zoom the source has.
  int get maxZoom => deepestZoom;

  /// [Terrain.shallower] for this source's tile size.
  int get shallower =>
      (math.log(layer.tileSize / 128) / math.ln2).round().clamp(0, 8);

  @override
  double get overlap => 0;

  @override
  double get ringCells => 0;

  @override
  void setUpPaint(EvalContext context) {}

  @override
  void draw(
    ui.Canvas canvas,
    EvalContext context,
    double zoom,
    ui.Offset origin,
    ui.Size size,
    MapView view, {
    required bool drape,
  }) {}

  /// Fetches the tiles [ids] that are not here yet, each taken to the
  /// source's deepest zoom where it is deeper, and lets go of those not
  /// asked for in a while.
  void want(Iterable<TileId> ids) {
    waiting = 0;
    if (urlTemplate == null) return;
    frameNumber++;
    // Each tile's ancestor [coarser] zooms up comes too, before the others: a
    // handful of small tiles whose heights stand in wherever a deep one is
    // missing.
    final asked = <TileId>{
      for (final id in ids)
        if (id.z > coarser)
          TileId(id.z - coarser, id.x >> coarser, id.y >> coarser),
      ...ids,
    };
    // A tile that could not be had asks for the one over it.
    final queue = asked.toList();
    for (var i = 0; i < queue.length; i++) {
      final id = queue[i];
      final up = math.max(0, id.z - deepestZoom);
      final z = id.z - up, x = id.x >> up, y = id.y >> up;
      final tile = heldTiles[tileKey(z, x, y)] ??= RasterTile();
      tile.usedFrame = frameNumber;
      if (!heights.has(TileId(z, x, y)) &&
          !_empty.contains(tileKey(z, x, y)) &&
          !tile.empty) {
        final failed = tile.resting(clock.elapsedMilliseconds);
        if ((failed || tile.missing) && z > 0) {
          final over = TileId(z - 1, x >> 1, y >> 1);
          if (asked.add(over)) queue.add(over);
        }
        if (tile.missing) continue;
        loadTile(tile, z, x, y);
        if (!failed && (tileStore?.cover.has(z, x, y) ?? false)) waiting++;
      }
    }
    callOffUnused();
    trimTiles(_asked.of(asked.length, clock.elapsedMilliseconds) * 5);
  }

  @override
  void dropped(int key) => heights.remove(tileIdOf(key));

  @override
  Future<void> keepDecoded(
    RasterTile tile,
    ui.Image image,
    int z,
    int x,
    int y,
  ) async {
    final data = await imagePixels(image);
    final dim = image.width;
    image.dispose();
    if (data == null || closed) return;
    final bytes = data.buffer.asUint8List();
    final terrarium = layer.terrarium;
    final dem = await runAside(
      () => DemTile.decode(bytes, dim, terrarium: terrarium),
    );
    if (closed) return;
    // Lower than anywhere on Earth: a tile of no data, all zero bytes in
    // Terrarium, which some servers send where they have no heights.
    if (dem.max < -12000) {
      _empty.add(tileKey(z, x, y));
      return;
    }
    heights.add(TileId(z, x, y), dem);
    onLoaded();
  }
}
