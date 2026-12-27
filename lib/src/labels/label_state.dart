import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show listEquals;

import '../apart.dart';
import 'label_sprites.dart';
import 'occlusion.dart' show RoofUnder;
import 'sdf_text.dart';
import '../style/pins.dart';
import '../style/sprites.dart';
import '../text/glyphs/maplibre_shaping.dart' show allowsVerticalText;
import '../tiles/built_tile.dart';

/// A label a tile or a marker offers, which the label engine may place.
sealed class LabelCandidate {
  LabelCandidate(this.key, this.text, this.rank, this.worldX, this.worldY);

  final String key;

  /// The text written.
  final String text;

  /// Lower is placed first. Markers' names come before every map label.
  final int rank;

  /// Where the label's point is, as fractions of the world.
  final double worldX;
  final double worldY;

  /// Its layer's `symbol-height-offset` for its feature, in metres, once
  /// worked out: as MapLibre's, read once, whatever the zoom.
  double? heightMetres;

  /// Names the picture of the text, shared by labels that look the same.
  late String spriteKey = '$_kind|$text';
  String get _kind;

  /// This label when it is a name along a road.
  TileLabel? get road => null;

  /// This label when it is a map label at a point, not along a road.
  TileLabel? get point => null;

  /// The state it was last given.
  LabelState? state;

  /// The colours the text was last asked for in, when they come from the
  /// feature. One picture is kept for each.
  int ink = 0;

  /// Its text size as last read, and the layer and zoom it was read for.
  double sizeRead = 0, sizeZoom = -1;
  Object? sizeLayer;

  late final bool hasText = text.isNotEmpty;

  /// Whether some of the text stands upright when written downwards.
  late final bool mayRunDown = allowsVerticalText(text);

  /// Whether the text reads right to left, so its first letter is at its
  /// right edge.
  late final bool startsRight = _startsRight(text);

  static bool _startsRight(String text) {
    for (final unit in text.codeUnits) {
      if (unit >= 0x0590 && unit <= 0x08ff) return true;
      if ((unit >= 0x41 && unit <= 0x5a) || (unit >= 0x61 && unit <= 0x7a)) {
        return false;
      }
    }
    return false;
  }
}

/// A label a tile built, for a feature of the map.
final class TileLabel extends LabelCandidate {
  TileLabel(String key, this.tile, this.tileX, this.tileY, this.tileSpan)
    : super(
        key,
        tile.text,
        tile.priority,
        tileX + tile.x / tileExtent * tileSpan,
        tileY + tile.y / tileExtent * tileSpan,
      );

  final BuiltLabel tile;

  /// The owning tile's corner and width, as fractions of the world.
  final double tileX;
  final double tileY;
  final double tileSpan;

  @override
  String get _kind => '${tile.layer}';

  @override
  TileLabel? get road => tile.line != null ? this : null;

  @override
  TileLabel? get point => tile.line == null ? this : null;

  /// The length of the road the name runs along, in tile units. Zero for a
  /// point.
  late final double lineLength = _length(tile.line);

  /// How far along the road the name's anchor lies, in tile units: where
  /// the name is centred. A road named every `symbol-spacing` has one
  /// label per anchor.
  late final double anchorAlong = _along(tile.line, tile.x, tile.y);

  /// The road's direction there on the flat map.
  late final double anchorAngle = _angleAt(tile.line, anchorAlong);

  static double _angleAt(Float32List? line, double along) {
    if (line == null) return 0;
    var walked = 0.0;
    for (var i = 2; i < line.length; i += 2) {
      final dx = line[i] - line[i - 2], dy = line[i + 1] - line[i - 1];
      walked += math.sqrt(dx * dx + dy * dy);
      if (walked >= along || i + 2 >= line.length) return math.atan2(dy, dx);
    }
    return 0;
  }

  static double _along(Float32List? line, double x, double y) {
    if (line == null) return 0;
    var walked = 0.0, best = 0.0, nearest = double.infinity;
    for (var i = 2; i < line.length; i += 2) {
      final ax = line[i - 2], ay = line[i - 1];
      final dx = line[i] - ax, dy = line[i + 1] - ay;
      final seg2 = dx * dx + dy * dy;
      final t = seg2 == 0
          ? 0.0
          : (((x - ax) * dx + (y - ay) * dy) / seg2).clamp(0.0, 1.0);
      final px = ax + dx * t - x, py = ay + dy * t - y;
      final d = px * px + py * py;
      final seg = math.sqrt(seg2);
      if (d < nearest) {
        nearest = d;
        best = walked + seg * t;
      }
      walked += seg;
    }
    return best;
  }

  static double _length(Float32List? line) {
    if (line == null) return 0;
    var total = 0.0;
    for (var i = 2; i < line.length; i += 2) {
      final dx = line[i] - line[i - 2];
      final dy = line[i + 1] - line[i - 1];
      total += math.sqrt(dx * dx + dy * dy);
    }
    return total;
  }
}

/// An area labels keep clear of, as a marker: its anchor [x], [y] as
/// fractions of the world, its size in screen pixels, and how far its
/// centre sits from the anchor.
typedef LabelObstacle = ({
  double x,
  double y,
  double width,
  double height,
  double shiftX,
  double shiftY,
});

/// The name of marker number [index], written beside it ahead of every map
/// label and stepping aside from [area], the room the marker fills.
final class MarkerName extends LabelCandidate {
  MarkerName(int index, String name, this.area)
    : super('m|$index|$name', name, _first + index, area.x, area.y);

  final LabelObstacle area;

  static const int _first = -(1 << 30);

  @override
  String get _kind => 'marker';
}

/// A label's text as one placement pass weighs it, in screen pixels with
/// its perspective: its font size, the box of its text, and the padding
/// kept around its text and its icon.
typedef LabelSize = ({
  double fontSize,
  double width,
  double height,
  double textPad,
  double iconPad,
});

/// A label's glyphs laid on the ground once, which the renderer projects
/// in each frame, with what they were laid out from.
class GroundText {
  GroundText(this.text, this.unit, this.sprite, LabelState st, this.flip)
    : worldX = st.worldX,
      worldY = st.worldY,
      angle = st.angle,
      curve = st.curve,
      curveMid = st.curveMid;

  final KeptText text;

  /// An em of the text in fractions of the world when laid out.
  final double unit;
  final LabelSprite sprite;
  final bool flip;
  final double worldX, worldY, angle, curveMid;
  final Float64List? curve;

  /// Whether [st] is still where the glyphs were laid out, along the same
  /// road, reading the same way, with the same text. A road name's curve
  /// is a new list of the same points each time it is placed.
  bool fits(LabelState st, LabelSprite sprite, bool flip) =>
      identical(sprite, this.sprite) &&
      flip == this.flip &&
      st.worldX == worldX &&
      st.worldY == worldY &&
      st.angle == angle &&
      st.curveMid == curveMid &&
      listEquals(st.curve, curve);
}

/// What one label is across frames: whether it is placed, how far it has
/// faded, and where it sits.
class LabelState {
  LabelState(this.candidate, this.by)
    : worldX = candidate.worldX,
      worldY = candidate.worldY;

  // The numbers come first, those written in every frame before the rest: a
  // double past the first 64 words of an object is an object of its own,
  // made anew by each write.

  double worldX;
  double worldY;
  double opacity = 0;

  /// The label's size now over the size its image was drawn at.
  double scale = 1;

  /// The size its text is drawn at over the size [ground] was laid out at.
  double drift = 1;

  /// How much a tilted map shrinks the label where it stands, and what the
  /// placement under way found it to be.
  double perspective = 1, seenPerspective = 1;

  /// Where the label sits relative to its anchor, in screen pixels, after
  /// stepping aside for a reserved area.
  double dx = 0;
  double dy = 0;

  /// The text size placement last weighed the label at, in pixels with its
  /// perspective, and the part of [dx] and [dy] that is its translate,
  /// which does not grow with the text. Between placements the label is
  /// grown to its size in each frame from these.
  double placedSize = 0;
  double moveX = 0, moveY = 0;

  /// How far across its road a road name drawn as an image is moved, in
  /// pixels: its `text-offset` at its size, as placement weighed it.
  double roadLift = 0;
  double iconW = 0;
  double iconH = 0;

  /// How far the icon's middle is drawn from the point.
  double iconDx = 0;
  double iconDy = 0;

  /// The icon's size, by which an icon fitted to the text scales with it.
  double iconScale = 1;

  /// The part of [iconDx] and [iconDy] that is the icon's translate, in
  /// screen pixels, not turned or grown with the icon.
  double iconMoveX = 0, iconMoveY = 0;

  /// Where it falls in its layer's drawing order by screen y.
  double drawY = 0;

  /// Its tile's width and place down and across the turned screen. A
  /// marker's name has no tile, and a width below zero.
  double tileWidth = -1;
  double tileRow = 0;
  double tileColumn = 0;

  /// Where it comes among labels of one rank, as one number.
  double placeKey = 0;

  /// The angle of the road the text runs along, on the map and on the
  /// screen. The second follows the map's rotation and never reads upside
  /// down.
  double angle = 0;
  double screenAngle = 0;

  /// Where the first and last letters of a bent name lie on the map.
  double headX = 0, headY = 0, tailX = 0, tailY = 0;

  /// How far it is to fade, set as a placement ends and as the zoom passes
  /// an edge of its layer's.
  double target = 0;

  /// Its text size before the distance's, when last given or grown.
  double heldSize = 0;
  double curveMid = 0;
  double iconOpacity = 1;

  /// How long the name of a road is on the screen, in logical pixels.
  double nameLength = 0;
  double keyZoom = 0;

  /// The engine whose label it is: two maps may show one candidate.
  final Object by;

  /// Its text laid on the ground, kept while it fits.
  GroundText? ground;

  /// Whether [ground] was found to fit since the label was last placed.
  bool groundFits = false;

  /// No longer among the engine's states.
  bool gone = false;

  /// A name along a line whose glyphs stand upright on the screen, as
  /// `text-rotation-alignment: viewport-glyph` asks.
  bool glyphsUpright = false;

  /// Whether its anchor, one of several, was chosen by a guess at its size:
  /// it is not shown there, as an anchor once shown is kept.
  bool guessed = false;

  /// Whether the last finished placement shows it, and when that last
  /// changed, in the engine's milliseconds.
  bool shows = false;
  int changedAt = -1 << 30;

  /// Whether it came so lately that, on a moving map, it is placed ahead of
  /// what it would make way for: a label that goes as it comes only blinks.
  bool fresh = false;

  /// Whether it is on its way to [target].
  bool fading = false;

  /// Whether it goes at once, out of its layer's zooms or no longer listed.
  bool leaving = false;

  /// What the renderer keeps of its text and of its icon: the number of the
  /// first piece, below zero for none, and how many.
  int textNumber = -1, textPieces = 0;
  int iconNumber = -1, iconPieces = 0;

  /// Whether the renderer keeps it as it is to be drawn.
  bool held = false;

  /// The placement it was last given to the renderer after.
  int checked = -1;

  /// Whether any of that does not lie or stand on the flat ground, and is
  /// given again in every frame.
  bool loose = false;

  /// Hidden by a building, as last found.
  bool occluded = false;

  /// The [BuildingOcclusion.view] [occluded] was found for.
  int occludedFor = 0;
  final RoofUnder roof = RoofUnder();

  LabelCandidate candidate;
  LabelSprite? sprite;

  /// The key [sprite] was drawn under.
  String? spriteKey;

  /// The key its text's sprite is wanted under, as last worked out, and
  /// what it was worked out from: the candidate, its own key, its layer,
  /// the layout zoom, [vertical] and [side].
  String wantedKey = '';
  LabelCandidate? keyCandidate;
  String? keyBase;
  Object? keyLayer;
  bool keyVertical = false;
  int keySide = 0;
  bool placed = false;

  /// Whether the last placement came to it, rather than leaving it out
  /// unseen, past the most it weighs or behind a hill.
  bool weighed = false;
  int seenPass = -1;

  /// Where it comes in placement: lowest [rank] first, then as the tiles
  /// list their labels, [listed].
  int rank = 0;
  int listed = 0;

  int compareListed(LabelState other) =>
      rank != other.rank ? rank - other.rank : listed - other.listed;

  /// As [compareListed], the [fresh] ones first.
  int compareToPlace(LabelState other) =>
      fresh != other.fresh ? (fresh ? -1 : 1) : compareListed(other);

  /// What the drawing order compares besides [tileWidth] and what follows
  /// it, set before each sort: its layer, and whether the layer orders by
  /// key or by screen y.
  int drawLayer = 0;
  bool drawnByKey = false;
  bool drawnByScreenY = false;

  /// Whether it may lie over others of its layer and is drawn over those of
  /// a lower sort key, halo and all.
  bool layered = false;

  /// Its layer's `text-keep-upright`, for a name along a road.
  bool keepUpright = true;

  /// Drawn lying on the ground of a tilted map.
  bool onGround = false;

  /// Its icon drawn lying on the ground of a tilted map.
  bool iconOnGround = false;

  /// Written down the page, in the vertical writing mode: a point's text, or
  /// a name along a line steep on the screen.
  bool vertical = false;

  /// Whether the glyph ranges its text is drawn from have been asked for.
  bool glyphsAsked = false;

  /// For a name that follows a bend: the stretch of road it sits on, as x,y
  /// pairs in fractions of the world, the middle of the text [curveMid]
  /// along it. Null for a name written straight. The text is laid on it
  /// afresh every frame, so its letters keep their spacing through a zoom.
  Float64List? curve;

  /// Whether the last frame drew it.
  bool drawn = false;

  /// The image is too far from the label's size and wants drawing again.
  bool resize = false;

  int roadFitKey = -1;
  bool roadFits = false;

  /// The icon at the anchor and the size it is drawn at.
  SpriteImage? icon;

  /// The pin drawn in place of the icon.
  VmapPin? pin;

  /// Which of the layer's variable anchors the text took last.
  int side = 0;

  /// Its turn in the last placement pass, for comparing with MapLibre's.
  int placeOrder = -1;
  bool showIcon = false;
  bool showText = true;

  /// In the list of labels that are showing or fading.
  bool live = false;

  /// The size of the text before it is laid out, for placing it until it
  /// is: each line's characters at about half an em, a line wrapped at
  /// [maxWidth] ems.
  @apart
  (double, double) guessSize(double fontSize, {required double maxWidth}) {
    final ems = vertical ? 1.0 : 0.55;
    var widest = 0.0;
    var lines = 0;
    for (final line in candidate.text.split('\n')) {
      final width = line.runes.length * ems;
      if (vertical || width <= maxWidth) {
        lines++;
        widest = math.max(widest, width);
        continue;
      }
      // Words fill a line until the next would pass the width.
      var run = 0.0;
      lines++;
      for (final word in line.split(' ')) {
        final w = word.runes.length * ems;
        if (run > 0 && run + ems + w > maxWidth) {
          widest = math.max(widest, run);
          lines++;
          run = w;
        } else {
          run += (run > 0 ? ems : 0) + w;
        }
      }
      widest = math.max(widest, run);
    }
    final long = widest * fontSize;
    final across = (1.35 + (lines - 1) * 1.2) * fontSize;
    return vertical && candidate.road == null ? (across, long) : (long, across);
  }
}
