import 'package:flutter/foundation.dart';

import 'text/glyphs/vmap_font.dart';

/// Keeps what the map downloads in [directory] between runs: tiles, the
/// style, its sprites and glyph ranges. Browsers have no such directory and
/// ignore it.
@immutable
class VmapCache {
  /// A cache in [directory], of [maxBytes] at most.
  const VmapCache(this.directory, {this.maxBytes = 256 << 20});

  /// Where the files are kept, an absolute path of the app's own such as
  /// one of `path_provider`'s.
  final String directory;

  /// The most bytes kept, 256 MB unless you say otherwise. What was used
  /// longest ago goes first. Regions kept with `VmapOffline` do not count
  /// and are never dropped. Null keeps everything.
  final int? maxBytes;

  @override
  bool operator ==(Object other) =>
      other is VmapCache &&
      other.directory == directory &&
      other.maxBytes == maxBytes;

  @override
  int get hashCode => Object.hash(directory, maxBytes);
}

/// What a map is made with and keeps for as long as it lives: where it
/// stores what it loads, what it tells servers, what draws it, and its
/// fonts.
///
/// Configs are compared by content, so one written in `build` is fine. A
/// `Vmap` given a different one starts afresh with it, loading its tiles
/// again; everything else a `Vmap` takes changes on the live map.
@immutable
class VmapConfig {
  /// The defaults keep nothing on disk and draw on the GPU.
  const VmapConfig({
    this.cache,
    this.userAgent = 'vmap',
    this.headers = const {},
    this.workers = 2,
    this.spritePixelRatio,
    this.rendering = const VmapRenderOptions(),
    this.fonts = const [],
  });

  /// Keeps what the map downloads between runs. Null keeps nothing.
  final VmapCache? cache;

  /// Sent as the user agent, which tile servers such as OpenStreetMap's ask
  /// apps to set to their own name.
  final String userAgent;

  /// Sent with every request for a style, its tiles and its pictures, for a
  /// server that wants a key or a token in a header.
  final Map<String, String> headers;

  /// Background isolates building tiles, on platforms that have isolates.
  final int workers;

  /// Above 1 the style's double density sprite sheet is loaded, as MapLibre
  /// picks it. Null takes the screen's.
  final double? spritePixelRatio;

  /// What draws the map, and how much of it.
  final VmapRenderOptions rendering;

  /// Fonts labels may be shaped with, beyond the app's own.
  final List<VmapFont> fonts;

  @override
  bool operator ==(Object other) =>
      other is VmapConfig &&
      other.cache == cache &&
      other.userAgent == userAgent &&
      mapEquals(other.headers, headers) &&
      other.workers == workers &&
      other.spritePixelRatio == spritePixelRatio &&
      other.rendering == rendering &&
      listEquals(other.fonts, fonts);

  @override
  int get hashCode => Object.hash(
    cache,
    userAgent,
    Object.hashAllUnordered(headers.entries.map((e) => (e.key, e.value))),
    workers,
    spritePixelRatio,
    rendering,
    Object.hashAll(fonts),
  );
}

/// The network's part of a config, as the engine hands it on; not part of
/// the public API.
extension VmapConfigNetwork on VmapConfig {
  VmapNetworkOptions get network => VmapNetworkOptions(
    cacheDirectory: cache?.directory,
    maxCacheBytes: cache?.maxBytes,
    userAgent: userAgent,
    headers: headers,
    workers: workers,
    spritePixelRatio: spritePixelRatio,
  );
}

/// The config that says what the separate options of 0.31 say; not part of
/// the public API.
VmapConfig configOf(
  VmapConfig config, {
  VmapNetworkOptions? network,
  VmapRenderOptions? rendering,
  List<VmapFont>? fonts,
}) {
  if (network == null && rendering == null && fonts == null) return config;
  const usual = VmapConfig();
  final directory = network?.cacheDirectory;
  return VmapConfig(
    cache:
        config.cache ??
        (directory == null
            ? null
            : VmapCache(directory, maxBytes: network!.maxCacheBytes)),
    userAgent: newer(config.userAgent, usual.userAgent, network?.userAgent),
    headers: config.headers.isEmpty
        ? network?.headers ?? const {}
        : config.headers,
    workers: newer(config.workers, usual.workers, network?.workers),
    spritePixelRatio: config.spritePixelRatio ?? network?.spritePixelRatio,
    rendering: newer(config.rendering, usual.rendering, rendering),
    fonts: config.fonts.isEmpty ? fonts ?? const [] : config.fonts,
  );
}

/// What an option is set to where it may have been set by its [old] name
/// too: [now], unless that is only the [usual]; not part of the public API.
T newer<T>(T now, T usual, T? old) => now != usual ? now : old ?? now;

/// How the map fetches what it loads (the style, tiles, sprites, glyphs)
/// and keeps it between runs.
@Deprecated('Use VmapConfig, which has the same settings and a VmapCache')
@immutable
class VmapNetworkOptions {
  /// Network settings; the defaults fetch with no disk cache.
  const VmapNetworkOptions({
    this.cacheDirectory,
    this.maxCacheBytes,
    this.userAgent = 'vmap',
    this.headers = const {},
    this.workers = 2,
    this.spritePixelRatio,
  });

  /// What the map downloads is kept here between runs: tiles, the style,
  /// its sprites and glyph ranges. Null disables the disk cache.
  final String? cacheDirectory;

  /// The most bytes kept in [cacheDirectory], or null for no limit.
  final int? maxCacheBytes;

  /// Sent as the user agent, which tile servers such as OpenStreetMap's ask
  /// apps to set to their own name.
  final String userAgent;

  /// Sent with every request for a style, its tiles and its pictures, for a
  /// server that wants a key or a token in a header.
  final Map<String, String> headers;

  /// Background isolates building tiles, on platforms that have isolates.
  final int workers;

  /// Above 1 the style's double density sprite sheet is loaded, as MapLibre
  /// picks it. Null takes the screen's.
  final double? spritePixelRatio;

  @override
  bool operator ==(Object other) =>
      other is VmapNetworkOptions &&
      other.cacheDirectory == cacheDirectory &&
      other.maxCacheBytes == maxCacheBytes &&
      other.userAgent == userAgent &&
      mapEquals(other.headers, headers) &&
      other.workers == workers &&
      other.spritePixelRatio == spritePixelRatio;

  @override
  int get hashCode => Object.hash(
    cacheDirectory,
    maxCacheBytes,
    userAgent,
    Object.hashAllUnordered(headers.entries.map((e) => (e.key, e.value))),
    workers,
    spritePixelRatio,
  );
}

/// What draws the map.
enum VmapRenderer {
  /// Flutter GPU, through WebGL2 on the web: buildings with depth, terrain
  /// and the globe. Where it does not run, the canvas draws instead.
  gpu,

  /// Flutter's canvas, which runs everywhere: a tilted map with flat
  /// buildings, and no terrain or globe.
  canvas,
}

/// Where the letters of labels come from.
enum VmapGlyphs {
  /// The style's glyph ranges, as MapLibre draws them, with the app's fonts
  /// for what ranges cannot shape (Arabic script letters that need joining
  /// forms Unicode does not give, such as Kurdish ڵ and ێ) and for styles
  /// without `glyphs`.
  style,

  /// The app's fonts for every label: the families [VmapTextStyle] names,
  /// then fonts given to the engine, then the ones vmap ships for Arabic
  /// script and Syriac.
  fonts,
}

/// How much of the built in style's light the map draws: the shadows its
/// buildings cast and the darkening between them, which take a second look
/// at every building and about 40 MB of the GPU's memory. A style of the
/// app's own is drawn without them either way.
enum VmapEffects {
  /// All of it, until the GPU falls behind while the map moves; from then
  /// on as [reduced].
  auto,

  /// All of it, however long it takes.
  full,

  /// Buildings lit by the sun and the sky, casting no shadows.
  reduced,
}

/// How the map is drawn.
@immutable
class VmapRenderOptions {
  /// Drawing settings; the defaults draw on the GPU.
  const VmapRenderOptions({
    this.renderer = VmapRenderer.gpu,
    this.antialias = true,
    this.effects = VmapEffects.auto,
    this.glyphs = VmapGlyphs.style,
    this.maxCachedTiles = 56,
    this.farBuildings = true,
    this.tileFade = const Duration(milliseconds: 200),
    this.keepOverview = false,
    this.keepImages = false,
  });

  /// What draws the map: the GPU, or Flutter's canvas.
  final VmapRenderer renderer;

  /// Smooths the edges of buildings, raised ground and the globe on the
  /// GPU. Off, edges are cut at pixel centres, as MapLibre draws without its
  /// `antialias` option. The web never smooths them this way.
  final bool antialias;

  /// How much of the built in style's light is drawn on the GPU.
  final VmapEffects effects;

  /// Where the letters of labels come from.
  final VmapGlyphs glyphs;

  /// The fewest tiles kept in memory per source beyond those on screen;
  /// more are kept when the screen shows many, about five screens' worth.
  final int maxCachedTiles;

  /// In a view tilted past 60 degrees, buildings stand farther from the
  /// camera than MapLibre draws them, and sink into the ground before they
  /// end. Off, they end at the edge of a tile, where MapLibre's do.
  final bool farBuildings;

  /// How long the map takes to fade from the tiles it shows to the ones
  /// that take their place, as it zooms or as they load. With
  /// [Duration.zero] each tile shows the moment it is ready. The canvas
  /// and raised ground do not fade.
  final Duration tileFade;

  /// Whether a few coarse vector tiles over the view are loaded once its own
  /// are here, and kept. A fast zoom out or a long fling then shows a coarse
  /// map until the tiles there come, where it would show the background. It
  /// costs about five more tiles for each vector source to download and hold
  /// in memory, more where the view crosses their edges.
  final bool keepOverview;

  /// Makes the images the size of the map that it is drawn with one a frame
  /// before the first picture, and keeps those that only some frames need: the
  /// one that tiles fade in with until memory runs short, and the samples of a
  /// tilted map as long as the map is there. So no frame has to wait for more
  /// than one of them. It takes more memory, and the first picture comes a few
  /// frames later. Off, they are made in the frame that needs them, and let go
  /// some time after.
  final bool keepImages;

  @override
  bool operator ==(Object other) =>
      other is VmapRenderOptions &&
      other.renderer == renderer &&
      other.antialias == antialias &&
      other.effects == effects &&
      other.glyphs == glyphs &&
      other.maxCachedTiles == maxCachedTiles &&
      other.farBuildings == farBuildings &&
      other.tileFade == tileFade &&
      other.keepOverview == keepOverview &&
      other.keepImages == keepImages;

  @override
  int get hashCode => Object.hash(
    renderer,
    antialias,
    effects,
    glyphs,
    maxCachedTiles,
    farBuildings,
    tileFade,
    keepOverview,
    keepImages,
  );
}

/// Which labels the map writes and how they are placed.
@immutable
class VmapLabelOptions {
  /// Label settings; the defaults write every label the style has.
  const VmapLabelOptions({
    this.visible = true,
    this.curved = true,
    this.crossSourceCollisions = true,
    this.maxTextScale = 1.5,
  });

  /// Whether the map writes labels at all.
  final bool visible;

  /// Road names follow bends. Off, a name is written only where its road is
  /// straight enough, which is a little cheaper to draw.
  final bool curved;

  /// Labels of different sources keep clear of each other, as MapLibre's
  /// `crossSourceCollisions` map option. Off, each source's labels only
  /// keep clear of their own.
  final bool crossSourceCollisions;

  /// Labels grow with the text size the user has set for the system, up to
  /// this many times what the style asks for. 1 keeps them as they are.
  final double maxTextScale;

  @override
  bool operator ==(Object other) =>
      other is VmapLabelOptions &&
      other.visible == visible &&
      other.curved == curved &&
      other.crossSourceCollisions == crossSourceCollisions &&
      other.maxTextScale == maxTextScale;

  @override
  int get hashCode =>
      Object.hash(visible, curved, crossSourceCollisions, maxTextScale);
}
