import 'package:flutter/foundation.dart';

/// How a tile of heights writes metres into its colours.
enum VmapHeights {
  /// Mapzen's Terrarium encoding.
  terrarium,

  /// Mapbox's Terrain-RGB encoding.
  mapbox,
}

/// Hills for a style: the ground rises when the map tilts, by tiles of
/// heights, and the built in style shades it too.
///
/// They come from a server the style asks for nothing else, so there are
/// none until a style is given these. Name your own source of
/// heights with [tiles]; the default is the open Terrain Tiles data set, read
/// from Amazon S3.
@immutable
class VmapHills {
  /// Hills by the heights at [tiles].
  const VmapHills({
    this.tiles =
        'https://s3.amazonaws.com/elevation-tiles-prod/terrarium/'
        '{z}/{x}/{y}.png',
    this.heights = VmapHeights.terrarium,
    this.tileSize = 512,
    this.maxZoom = 13,
    this.raised = true,
    this.exaggeration,
    this.attribution =
        '<a href="https://github.com/tilezen/joerd/blob/master/docs/attribution.md">'
        'Terrain Tiles</a>',
  });

  /// The address of a tile of heights, with `{z}`, `{x}` and `{y}` in it.
  final String tiles;

  /// How the tiles write their heights.
  final VmapHeights heights;

  /// How wide a tile is laid out, in logical pixels. The default source's
  /// tiles have 256 heights on a side: laid out at 512 they still look sharp
  /// and a view takes about a quarter as many.
  final int tileSize;

  /// The deepest zoom asked for. The source may have deeper tiles: each
  /// level more is sharper from close by and takes more to download.
  final int maxZoom;

  /// Whether the ground rises when the map tilts. Without, hills are only
  /// shaded, which takes less memory.
  final bool raised;

  /// How much taller than they are the hills stand. Null is 1.25 for the
  /// built in style and 1 for others.
  final double? exaggeration;

  /// The source of the style the heights are read as.
  Map<String, Object?> get source => {
    'type': 'raster-dem',
    'tiles': [tiles],
    'encoding': heights.name,
    'tileSize': tileSize,
    'maxzoom': maxZoom,
    'attribution': ?attribution,
  };

  /// Whom the heights are credited to, shown with the map's other credits.
  final String? attribution;

  @override
  bool operator ==(Object other) =>
      other is VmapHills &&
      other.tiles == tiles &&
      other.heights == heights &&
      other.tileSize == tileSize &&
      other.maxZoom == maxZoom &&
      other.raised == raised &&
      other.exaggeration == exaggeration &&
      other.attribution == attribution;

  @override
  int get hashCode => Object.hash(
    tiles,
    heights,
    tileSize,
    maxZoom,
    raised,
    exaggeration,
    attribution,
  );
}
