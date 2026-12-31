import 'dart:ui' as ui;

import '../raster/shade_light.dart' show PieceShade;
import '../style/expr.dart';
import '../labels/sdf_text.dart';
import '../style/sprites.dart';
import '../style/style_model.dart';
import '../terrain/terrain.dart';
import '../tiles/extrusion.dart' show BuiltExtrusion;
import '../tiles/tiles.dart' show LoadedTile, TileDraw;
import '../camera/view.dart';
import '../stats.dart';
import 'custom_layer.dart';
import 'frame_planes.dart';
import 'globe_air.dart';
import 'zoom_history.dart';

/// One tile of a raster layer as drawn this frame: [source] of [image]
/// laid on [target], in pixels from the canvas origin, at [opacity] through
/// [filter], smoothed unless the layer asks for its nearest pixels. A GPU
/// that has no texture of [image] yet draws [meanwhile] in its place: the
/// image it replaced, or the tile standing in for it. With a [shade], [image]
/// holds a hillshade tile's slopes, to be lit as they are drawn.
typedef RasterPiece = ({
  ui.Image image,
  ui.Rect source,
  ui.Rect target,
  double opacity,
  ui.ColorFilter? filter,
  bool smooth,
  (ui.Image, ui.Rect)? meanwhile,
  PieceShade? shade,
});

/// The tallest building, in metres, whose roof shows the photo under it when
/// it stands into the screen from below: a frame's [RenderFrame.photo] reaches
/// that far. The roof of a taller one gets its building's own colour there.
const photoTallest = 40.0;

/// Raster images the GPU has a texture of.
final Expando<bool> onGpu = Expando();

/// Everything a [MapRenderer] draws one frame from.
class RenderFrame {
  const RenderFrame({
    required this.view,
    required this.origin,
    required this.sheet,
    required this.fallback,
    required this.ideal,
    required this.context,
    required this.styleZoom,
    required this.devicePixelRatio,
    required this.stats,
    this.planes,
    this.sprites,
    this.terrain,
    this.rasters = const [],
    this.states = const [],
    this.dashFade = ZoomHistory.settled,
    this.transitioning = false,
    this.farBuildings,
    this.before,
    this.labelsVisible = true,
    this.standing = 1,
    this.shown = 1,
    this.custom = const [],
    this.air,
    this.oneImage = false,
    this.photo,
  });

  /// The tiles of the raster layer that roofs show, some of them below the
  /// screen, under what stands into it. Null without one, and where it leaves
  /// the map flat.
  final List<RasterPiece>? photo;

  /// Whether nothing the canvas draws lies between the renderer's layers, or
  /// under its text, so the whole frame is one image.
  final bool oneImage;

  /// The sky around the globe and the air over it, null for a flat map or a
  /// style with no sky.
  final GlobeAir? air;

  /// The app's own layers, in the order they are drawn.
  final List<VmapCustomLayer> custom;

  /// How much of their height the buildings of a style with a look have.
  final double standing;

  /// How much of themselves those buildings show, whatever their height: they
  /// come in by time once they stand, and leave the same way.
  final double shown;

  /// Whether [layer] is the one the style's look lights and raises.
  bool looksAfter(ExtrusionLayer layer) => sheet.look?.buildings == layer.id;

  /// How much of their height [layer]'s buildings have in this frame.
  double heightOf(ExtrusionLayer layer) => looksAfter(layer)
      ? standing
      : photo == null
      ? 1
      : ExtrusionLight.raisedBy(view.pitch);

  /// Whether [layer]'s buildings stand at all in this frame.
  bool shows(ExtrusionLayer layer) =>
      layer.showsAt(styleZoom) &&
      (shown > 0 || !looksAfter(layer)) &&
      (photo != null || sheet.photo < 0);

  /// How much the outlines of flat fills still show where multisampling
  /// smooths them: they leave as a look's buildings come in over them.
  double get outlines =>
      sheet.look == null || view.globe != null ? 0 : 1 - shown;

  /// The tiles the frame's own fade in over, or null when none do.
  final TilesBefore? before;

  /// The buildings standing past the ground tiles that carry them, or null
  /// when every building is on a tile drawn for the ground.
  final FarBuildings? farBuildings;

  /// Whether the frame's labels are drawn.
  final bool labelsVisible;

  final MapView view;
  final ui.Offset origin;
  final StyleSheet sheet;

  /// Each source's tiles drawn at the zoom the camera asks for, and those
  /// standing in where one of them is missing, indexed by the style's
  /// sources.
  final List<List<TileDraw>> ideal, fallback;

  /// Whether paint is moving between values this frame, as a style's
  /// transitions move it, with no change of zoom or style to tell.
  final bool transitioning;
  final EvalContext context;
  final double styleZoom, devicePixelRatio;
  final SpriteSheet? sprites;

  /// The ground's heights when the style raises it, null for flat ground.
  final Terrain? terrain;

  /// Each raster layer's tiles, by its place in the style's rasters, to lay
  /// over the raised ground with the map's other flat layers; empty when
  /// the engine draws them.
  final List<List<RasterPiece>> rasters;

  /// The state the app gave single features, by their ids, indexed by the
  /// style's sources, for `feature-state`.
  final List<Map<Object, Map<String, Object?>>?> states;

  /// How the frame's dashes cross-fade from the zoom level before.
  final DashFade dashFade;

  /// What the renderer counts as it draws the frame.
  final VmapStats stats;

  /// Where the GPU's images go on the web, as page elements between the
  /// canvas's pictures; null to draw them on the canvas.
  final FramePlanes? planes;
}

/// A frame's buildings over ground that coarser tiles draw: how far from
/// the camera they stand, sinking into the ground towards [reach], and
/// each source's tiles drawn for them alone, indexed by the style's
/// sources.
class FarBuildings {
  const FarBuildings(this.reach, this.tiles);

  final BuildingReach reach;
  final List<List<TileDraw>> tiles;
}

/// What a frame showed before the tiles now fading in joined it: each
/// source's tiles as [RenderFrame.ideal], [RenderFrame.fallback] and
/// [FarBuildings.tiles] hold them, and how far the frame's own tiles have
/// taken over, from 0 to 1.
class TilesBefore {
  const TilesBefore(this.ideal, this.fallback, this.far, this.mix);

  final List<List<TileDraw>> ideal, fallback, far;
  final double mix;

  /// Those of [tiles], a frame's own distant ones, whose buildings come in with
  /// the fade: none stood in their place before.
  Iterable<TileDraw> coming(List<List<TileDraw>> tiles) sync* {
    for (final (source, own) in tiles.indexed) {
      if (own.isEmpty) continue;
      final stood = [
        for (final all in [ideal, fallback, far])
          for (final d in all[source])
            if (d.tile.extrusions.isNotEmpty) d,
      ];
      yield* own.where((d) => !stood.any(d.overlaps));
    }
  }

  /// Those of [tiles] with buildings that did not stand before on all of their
  /// ground, neither their own nor those of others: where one of four finer
  /// tiles was there, three quarters are bare until the fade ends.
  Iterable<TileDraw> bareUnder(List<List<TileDraw>> tiles) sync* {
    for (final (source, own) in tiles.indexed) {
      if (own.isEmpty) continue;
      final stood = [
        for (final all in [ideal, fallback, far]) ...all[source],
      ];
      final same = {for (final d in stood) d.tile};
      for (final d in own) {
        if (d.tile.extrusions.isEmpty || same.contains(d.tile)) continue;
        final under = [
          for (final s in stood)
            if (_tells(s.tile, d.tile) && s.overlaps(d)) s,
        ];
        if (!_cover(under, d)) yield d;
      }
    }
  }

  /// Whether [before] says what stood where [now] is: it has buildings, or none
  /// where [now] has none either.
  static bool _tells(LoadedTile before, LoadedTile now) =>
      before.extrusions.isNotEmpty ||
      !before.wantsBuildings && before.id.z >= now.id.z;

  static bool _cover(List<TileDraw> under, TileDraw d) {
    const across = 4;
    if (under.isEmpty) return false;
    for (var i = 0; i < across * across; i++) {
      final x = d.left + d.size * (i % across + 0.5) / across;
      final y = d.top + d.size * (i ~/ across + 0.5) / across;
      if (!under.any(
        (s) =>
            x >= s.left &&
            x < s.left + s.size &&
            y >= s.top &&
            y < s.top + s.size,
      )) {
        return false;
      }
    }
    return true;
  }
}

/// Draws the map's fill, line and circle layers and its buildings: the GPU
/// renderer from each tile's GPU stream, the canvas renderer from its
/// meshes. Backgrounds, raster layers and labels are the engine's, except
/// tiled raster layers over raised ground, which the GPU drapes.
abstract class MapRenderer {
  /// Whether it draws [sheet]'s layers in the right order; when the GPU
  /// does not, the canvas draws the map.
  bool supports(StyleSheet sheet);

  /// Starts drawing [frame] on [canvas], and returns true when it held work
  /// back for the next frame.
  bool paint(ui.Canvas canvas, RenderFrame frame);

  /// Whether it draws the globe, raised ground and buildings standing in a
  /// depth buffer. The canvas draws such a style flat, and cuts what it
  /// draws at the horizon.
  bool get drawsIn3d => false;

  /// Whether it fades from [RenderFrame.before] to the frame's own tiles.
  /// One that does not is never given a frame with tiles before.
  bool get fadesTiles => false;

  /// Makes [tile] drawable, at [scale] tile units to a pixel, until
  /// [clock] passes [deadline]: at least a piece of it. Returns true once
  /// all of it is; what it keeps goes in [LoadedTile.rendererData].
  bool makeReady(LoadedTile tile, double scale, Stopwatch clock, int deadline);

  /// Makes the [buildings] of [tile], a ready one that came without them,
  /// drawable as [makeReady] does the tile.
  bool makeBuildingsReady(
    LoadedTile tile,
    List<BuiltExtrusion> buildings,
    Stopwatch clock,
    int deadline,
  ) => true;

  /// Whether it can make [tile] ready from what the tile still holds,
  /// after it or another renderer made it ready and let go of it. A tile
  /// it cannot is dropped and fetched again.
  bool canBuild(LoadedTile tile);

  /// Draws on [canvas] the vector layers before the style's run [run] that
  /// are not drawn yet, and the buildings once [run] reaches the labels: a
  /// background or raster run is drawn between them, and the labels after
  /// the style's labels run. Returns true when it held work back for the
  /// next frame.
  bool presentUntil(ui.Canvas canvas, int run) => false;

  /// Has [sdfText] draw this frame's text into the last image laid down
  /// before the style's labels, over the map, and returns whether it does:
  /// the caller then lays the images before the labels down after them,
  /// and what the labels drew on the canvas over those.
  bool textIntoMap() => false;

  /// Takes the pictures of [rasters], which the canvas draws on flat ground,
  /// for the frame in which the ground rises and wears them.
  void takePictures(Iterable<RasterPiece> rasters) {}

  /// Lets go of the memory of tiles not drawn in the last frame.
  void trimMemory() {}

  /// Told of what failed on the device: a texture or pipeline that could
  /// not be made. Where it can no longer draw, [supports] answers false and
  /// the canvas draws instead.
  void Function(Object error)? onFailure;

  /// Told of a frame the device refused, which is drawn again: the one
  /// before shows meanwhile.
  void Function(Object error)? onSetback;

  /// Told when it needs a frame drawn that nothing else asks for.
  void Function()? onNeedsFrame;

  /// Whether it is still getting ready, its shaders loading. The engine
  /// draws only the background meanwhile, rather than the canvas for a
  /// moment and then this.
  bool get loading => false;

  /// Draws text from a style's glyph ranges as distance fields, as MapLibre
  /// does; null when this renderer cannot.
  SdfText? get sdfText => null;

  void dispose();
}

/// What a [MapRenderer] keeps for one tile, released with the tile.
abstract interface class RendererTileData {
  /// Lets go of the tile's buildings alone. False when it cannot yet.
  bool dropBuildings();

  void dispose();
}
