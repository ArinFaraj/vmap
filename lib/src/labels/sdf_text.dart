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

  /// Queues [text] lying on the flat map's ground, its label anchored [x],
  /// [y] from the camera's centre and a glyph pixel [pixel], both in
  /// fractions of the world. [size] is the size it was laid out at over the
  /// label's size at the centre of the view now: the renderer sizes the
  /// label by its anchor's distance from that.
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
  /// [look] is how it is drawn, [layer] the style layer it belongs to.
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
  );

  /// Queues an icon from the style's sprite sheet: the sheet's texels in
  /// [source] drawn on the quad from [ox], [oy], one texel across it [ax],
  /// [ay] and one down it [bx], [by], in logical pixels. Past [clip], the
  /// icon's own place in the sheet, it is clear, as MapLibre pads its
  /// icons. A distance field icon takes [look]'s colours; any other is
  /// drawn faded by [look]'s ink alpha. [linear] samples between texels.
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
    required SdfLook look,
    required int layer,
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

  /// Whether a glyph is still on its way to the GPU.
  bool get loading;
}

/// Glyphs laid out once, held by the renderer that draws them.
abstract interface class KeptText {
  /// Adds glyph [codePoint] of [face], its pen origin [x], [y] glyph pixels
  /// from the label's middle and the line running [angle] radians from the
  /// label's own direction there. False when the glyph cannot be drawn so,
  /// or not yet; one with no ink adds nothing.
  bool add(int face, int codePoint, double x, double y, double angle);

  /// The renderer that holds it, the only one that can draw it.
  SdfText get by;
}

/// How a run of glyphs is drawn: colours premultiplied and faded, halo
/// width and blur in logical pixels, [fontScale] logical pixels a glyph
/// pixel, and [gammaScale] how much its edge softens: 1 for text upright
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
  });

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
