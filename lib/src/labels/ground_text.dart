import 'dart:math' as math;

import '../text/glyphs/glyph_layout.dart';
import '../text/glyphs/glyph_pbf.dart' show GlyphPbf;
import 'glyph_geometry.dart';
import 'label_sprites.dart';
import 'label_state.dart';
import 'label_view.dart';
import 'sdf_text.dart';

/// Draws text laid on the flat map's ground from glyphs laid out once and
/// kept, which the renderer projects and sizes in each frame.
class GroundTextPainter {
  GroundTextPainter(this._view, this._geometry);

  final LabelView _view;
  final GlyphGeometry _geometry;

  /// How far a name on a bend may grow or shrink from the size its glyphs
  /// were spaced at before it is laid out again: scaled about its anchor
  /// in between, its ends leave the road by under half a pixel.
  static const _bendDrift = 0.02;

  /// As [_bendDrift] while the map zooms, when nobody measures.
  static const zoomingDrift = 0.04;

  /// Queues [st]'s text, [em] logical pixels an em. False when it is to be
  /// queued glyph by glyph instead: off the flat ground, moved on the
  /// screen, holding an image, or waiting for a glyph.
  bool draw(
    SdfText sdf,
    LabelState st,
    GlyphSprite sprite,
    double em,
    int layer,
    SdfLook look,
  ) {
    if (!_view.onFlatGround || st.dx != 0 || st.dy != 0) return false;
    _view.project(st.worldX, st.worldY);
    // As MapLibre sizes text pitched with the map: by half its anchor's
    // depth and a half.
    final atCentre = em / math.max(st.perspective, 1e-6) / _view.world;
    final unit = atCentre * (0.5 + 0.5 * _view.depth);
    final flip = _geometry.flipped(st);
    var kept = st.ground;
    if (kept == null ||
        !identical(kept.text.by, sdf) ||
        flip != kept.flip ||
        (!st.groundFits && !kept.fits(st, sprite, flip)) ||
        (st.curve != null &&
            (unit / kept.unit - 1).abs() >
                (_view.moving ? zoomingDrift : _bendDrift))) {
      kept = st.ground = _layOut(sdf, st, sprite, unit, flip);
      if (kept == null) return false;
    }
    st
      ..groundFits = true
      ..drift = unit / kept.unit;
    sdf.groundLabel(
      kept.text,
      look,
      layer,
      st.worldX,
      st.worldY,
      kept.unit / GlyphPbf.em,
      kept.unit / atCentre,
      st.opacity,
    );
    return true;
  }

  /// [st]'s glyphs on the ground, [unit] of the world an em, from its
  /// anchor; null when one is an image or has not arrived.
  GroundText? _layOut(
    SdfText sdf,
    LabelState st,
    GlyphSprite sprite,
    double unit,
    bool flip,
  ) {
    final shaped = sprite.shaped;
    if (!keepable(shaped)) return null;
    final g = shaped.glyphs;
    final text = sdf.keep(g.length ~/ 5);
    final pixel = unit / GlyphPbf.em;
    var whole = true;
    _geometry.eachOnGround(st, sprite, unit, (i, px, py, tx, ty, nx, ny) {
      whole &= text.add(
        sprite.face(g[i].toInt()),
        g[i + 1].toInt(),
        (px - st.worldX) / pixel,
        (py - st.worldY) / pixel,
        math.atan2(ty, tx),
      );
    });
    return whole ? GroundText(text, unit, sprite, st, flip) : null;
  }

  /// Whether every glyph of [shaped] is a letter drawn at the text's own
  /// size and in its own colour.
  static bool keepable(ShapedText shaped) {
    if (shaped.scales != null || shaped.colors != null) return false;
    final g = shaped.glyphs;
    for (var i = 0; i < g.length; i += 5) {
      if (g[i] < 0) return false;
    }
    return true;
  }
}
