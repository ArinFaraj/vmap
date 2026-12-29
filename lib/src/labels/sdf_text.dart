import 'dart:typed_data';
import 'dart:ui' as ui;

import '../camera/view.dart';
import '../text/glyphs/glyph_pbf.dart';

/// Text from a style's glyph ranges drawn as MapLibre draws it: each glyph
/// a quad sampling its signed distance field, its edge and halo cut by
/// MapLibre's `symbol_sdf` shader. A renderer that can draws it; labels
/// queue their glyphs during a frame and the renderer lays the result on
/// the canvas at [end].
abstract class SdfText {
  /// The widest and tallest glyph it draws, in glyph pixels.
  static const widestGlyph = 240;

  /// Starts a frame [size] logical pixels at [devicePixelRatio] seen
  /// through [view], its glyphs looked up in [glyphs].
  void begin(
    ui.Size size,
    double devicePixelRatio,
    PbfGlyphs glyphs,
    MapView view,
  );

  /// Room for [glyphs] glyphs laid out once and drawn from frame to frame
  /// by [label] or [groundLabel].
  KeptText keep(int glyphs);

  /// Queues [text] for this frame, its middle at [x], [y] on the screen, a
  /// glyph pixel along it [ax], [ay] and one down it [bx], [by], faded to
  /// [opacity]. [look]'s colours are unfaded and its font scale zero.
  void label(
    KeptText text,
    SdfLook look,
    int layer,
    double x,
    double y,
    double ax,
    double ay,
    double bx,
    double by,
    double opacity,
  );

  /// Queues [text] facing the viewer over the point [x], [y] of the flat
  /// map's ground, in fractions of the world. At the scale of the view's
  /// centre a glyph pixel is [pixel] wide and the text's middle [dx], [dy]
  /// from the point: the renderer shrinks both with the point's distance.
  void standingLabel(
    KeptText text,
    SdfLook look,
    int layer,
    double x,
    double y,
    double pixel,
    double dx,
    double dy,
    double opacity,
  );

  /// Queues a picture as [icon] does, standing over the ground as
  /// [standingLabel] does: a texel of [source] is [kx] by [ky], its corner
  /// [dx], [dy] from the point. A distance field takes [look]'s colours,
  /// null for any other. False when the sheet is not on the GPU yet.
  bool standingIcon(
    ui.Rect source,
    ui.Rect clip,
    int layer,
    double x,
    double y,
    double kx,
    double ky,
    double dx,
    double dy,
    double opacity, {
    SdfLook? look,
  });

  /// Queues a plain picture lying on the ground: a texel of [source] is
  /// [pixel] wide in fractions of the world at the scale of the view's
  /// centre, its corner [dx], [dy] texels from the point before it is turned
  /// by [angle]. False when it cannot be kept, or the sheet is not on the
  /// GPU yet.
  bool groundIcon(
    ui.Rect source,
    ui.Rect clip,
    int layer,
    double x,
    double y,
    double pixel,
    double dx,
    double dy,
    double angle,
    double opacity,
  );

  /// How many labels and icons were queued since [begin]: the next one's
  /// number.
  int get queued;

  /// Has [end] draw what the last frame drew, seen through this frame's
  /// view: what lies or stands on the ground follows the camera, and the
  /// rest is given again through [replace]. False when it is not kept, and
  /// every label is to be queued.
  bool again();

  /// After [again], fades number [label] of what is kept to [opacity].
  void fade(int label, double opacity);

  /// After [again], draws number [label], which follows the ground, [size]
  /// times as large on a world [world] times as wide. An icon keeps its
  /// size.
  void grow(int label, double size, double world);

  /// After [again], has what is queued next take the place of what is kept
  /// from number [label] on, [queued] counting on from there; below zero
  /// there is nothing for it to replace.
  void replace(int label);

  /// Whether something queued after [again] was unlike what it replaced, a
  /// different picture or a longer text, so every label is to be queued
  /// after [restart].
  bool get unlike;

  /// Whether what was queued last to replace something was [unlike] it, let
  /// go of: the label keeps what it had there, or part of it.
  bool takeUnlike();

  /// After [again], starts the queue anew, with what is kept to be queued
  /// again by [carry] rather than laid out again.
  void recall();

  /// After [recall], queues what number [label] was, as it was left.
  void carry(int label);

  /// Has what is queued next, until told otherwise, drawn after a layer's
  /// text of another [group], halos and all, as MapLibre draws the labels
  /// of one `symbol-sort-key` over those of the last.
  set group(int group);

  /// Lets go of what is kept, for this frame to queue every label.
  void restart();

  /// Whether number [label] lies or stands on the ground.
  bool follows(int label);

  /// Queues [text] lying on the flat map's ground, its label anchored at
  /// [x], [y] and a glyph pixel [pixel], both in fractions of the world.
  /// [size] is the size it was laid out at over the label's size at the
  /// centre of the view now: the renderer sizes the label by its anchor's
  /// distance from that.
  void groundLabel(
    KeptText text,
    SdfLook look,
    int layer,
    double x,
    double y,
    double pixel,
    double size,
    double opacity,
  );

  /// Queues glyph [codePoint] of [face] with its pen origin on the shaped
  /// line, MapLibre's positioned glyph, at [ox], [oy] logical pixels; one
  /// glyph pixel along the line is [ax], [ay] and one down it [bx], [by].
  /// [look] is how it is drawn, faded to [opacity], and [layer] the style
  /// layer it belongs to.
  void glyph(
    int face,
    int codePoint,
    double ox,
    double oy,
    double ax,
    double ay,
    double bx,
    double by,
    SdfLook look,
    int layer,
    double opacity,
  );

  /// Queues an icon from the style's sprite sheet: the sheet's texels in
  /// [source] drawn on the quad from [ox], [oy], one texel across it [ax],
  /// [ay] and one down it [bx], [by], in logical pixels. Past [clip], the
  /// icon's own place in the sheet, it is clear, as MapLibre pads its
  /// icons. A distance field icon takes [look]'s colours, null for any
  /// other. [linear] samples between texels.
  /// False when the sheet is not on the GPU yet, and the caller draws it.
  bool icon(
    ui.Rect source,
    ui.Rect clip,
    double ox,
    double oy,
    double ax,
    double ay,
    double bx,
    double by, {
    required bool sdf,
    required bool linear,
    required SdfLook? look,
    required int layer,
    required double opacity,
  });

  /// Lays what was queued since [begin] on [canvas]: each layer's icons,
  /// then its text, as MapLibre draws a symbol layer, every halo before
  /// every fill so a glyph's halo never covers the ink of a letter it
  /// joins or touches. Returns the canvas
  /// to draw on after it: [canvas], or on the web one over a page element
  /// that shows the text. [drawnBelow] says an icon or pin the text must
  /// cover was drawn on [canvas] since [begin].
  ui.Canvas end(ui.Canvas canvas, {bool drawnBelow = false});

  /// Lays down text [end] kept back for after the map, in a frame whose
  /// map is laid down after its labels; returns the canvas to draw on
  /// after it.
  ui.Canvas layKept(ui.Canvas canvas) => canvas;

  /// Whether a glyph or the icons are still on their way to the GPU.
  bool get loading;

  /// Whether the last frame's text went into an image of its own.
  bool get apart;
}

/// Glyphs laid out once, held by the renderer that draws them.
abstract interface class KeptText {
  /// Adds glyph [codePoint] of [face], its pen origin [x], [y] glyph pixels
  /// from the label's middle and the line running [angle] radians from the
  /// label's own direction there. False when the glyph cannot be drawn so,
  /// or not yet; one with no ink adds nothing.
  bool add(int face, int codePoint, double x, double y, double angle);

  /// The renderer that holds it, the only one that can draw it; null once it
  /// let go of the glyphs and they are to be laid out again.
  SdfText? get by;
}

/// How a run of glyphs is drawn: colours premultiplied and faded, halo
/// width and blur in logical pixels, [fontScale] logical pixels a glyph
/// pixel, zero or less for the label's own times what is under zero or 1,
/// and [gammaScale] how much its edge softens: 1 for text upright
/// on the screen, more for text laid on a tilted map, as MapLibre's clip w
/// over its u_gamma_scale.
class SdfLook {
  SdfLook(
    this.ink,
    this.halo,
    this.haloWidth,
    this.haloBlur,
    this.fontScale, {
    this.gammaScale = 1,
    this.icon,
    this.shared = false,
  });

  /// Whether every label that looks so has this object, in every frame, and
  /// is faded on its own.
  final bool shared;

  /// This look for an icon at [place] in the sprite sheet, made once.
  SdfLook at(Object key, Float32List Function() place) =>
      (_at ??= {})[key] ??= SdfLook(
        ink,
        halo,
        haloWidth,
        haloBlur,
        fontScale,
        gammaScale: gammaScale,
        icon: place(),
        shared: shared,
      );
  Map<Object, SdfLook>? _at;

  /// An icon's place in the sprite sheet: its corner and size, the part of
  /// the sheet it may show, and its kind and sampling, as sdf.vert reads
  /// them. Null for text.
  final Float32List? icon;

  /// Where the renderer last wrote it.
  int block = 0, entry = 0;

  /// Red, green, blue and alpha, premultiplied.
  final Float32List ink;

  /// As [ink], null for none.
  final Float32List? halo;
  final double haloWidth, haloBlur, fontScale, gammaScale;

  /// A halo of colour [argb], [width] logical pixels wide, faded by
  /// [opacity]; null when there is none to draw.
  static Float32List? haloOf(int? argb, double width, double opacity) =>
      argb == null || width <= 0 ? null : rgba(argb, opacity);

  /// [argb] premultiplied and faded by [opacity].
  static Float32List rgba(int argb, double opacity) {
    final a = (argb >> 24 & 255) / 255 * opacity;
    return Float32List.fromList([
      (argb >> 16 & 255) / 255 * a,
      (argb >> 8 & 255) / 255 * a,
      (argb & 255) / 255 * a,
      a,
    ]);
  }
}
