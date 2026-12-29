import 'dart:math' as math;

import '../camera/mercator.dart';
import '../camera/view.dart';
import 'dem_tile.dart';

const earthCircumference = 40075016.686;

/// World pixels in a metre of height at the latitude of [view]'s middle.
double perMetreAt(MapView view) =>
    view.worldSize /
    (earthCircumference * math.cos(latitudeAt(view.centerY) * math.pi / 180));

/// The ground's heights for a renderer: where they come from, how much
/// taller than they are they are drawn, and the height they are drawn
/// from.
class Terrain {
  const Terrain(
    this.heights,
    this.exaggeration,
    this.maxZoom,
    this.centre, {
    this.shallower = 0,
  });

  final DemTiles heights;
  final double exaggeration;

  /// The deepest zoom the heights come at.
  final int maxZoom;

  /// How many zoom levels above a tile of the map the heights it is raised
  /// by come from: as MapLibre, 128 heights span a 512 pixel tile, so a
  /// source of 256 pixel tiles is read a level up.
  final int shallower;

  /// The zoom of the heights a tile of the map at [zoom] is raised by.
  int zoomFor(int zoom) => math.max(0, math.min(zoom - shallower, maxZoom));

  /// The exaggerated height of the ground under the middle of the map,
  /// eased, in metres. Heights are drawn above it, so the ground in view
  /// stays near the height the camera looks at, as MapLibre keeps its
  /// centre on the terrain: ground far above the camera's centre crowds
  /// the near plane and loses depth precision.
  final double centre;

  /// The same ground drawn from [centre].
  Terrain from(double centre) =>
      Terrain(heights, exaggeration, maxZoom, centre, shallower: shallower);

  /// The ground's height in metres, exaggerated, above [centre], at [wx],
  /// [wy] in fractions of the world. Ground whose heights are on their way is
  /// level with [centre].
  double at(double wx, double wy, int zoom) {
    final z = zoomFor(zoom);
    final height = heights.heightAt(wx, wy, z);
    if (height == 0 &&
        heights.locate(wx, wy, z) == null &&
        heights.awaitsAt(wx, wy, z)) {
      return 0;
    }
    return height * exaggeration - centre;
  }
}
