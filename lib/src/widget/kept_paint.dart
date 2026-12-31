import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// A [CustomPaint] whose painter runs once per change. Whoever paints it again
/// without one, as a glass bar does that paints the page behind it a second
/// time, gets the same picture. It takes no child.
class KeptPaint extends CustomPaint {
  /// Paints [painter] over [size], and keeps the picture.
  const KeptPaint({
    super.key,
    required CustomPainter super.painter,
    super.size,
  });

  @override
  RenderCustomPaint createRenderObject(BuildContext context) =>
      _RenderKeptPaint(painter: painter, preferredSize: size);
}

class _RenderKeptPaint extends RenderCustomPaint {
  _RenderKeptPaint({super.painter, super.preferredSize});

  /// The last picture, or null where the next [paint] has to make one.
  ui.Picture? _kept;

  void _forget() {
    _kept?.dispose();
    _kept = null;
  }

  /// Every reason to paint afresh comes by here: the painter's listenable,
  /// another painter, another size.
  @override
  void markNeedsPaint() {
    _forget();
    super.markNeedsPaint();
  }

  /// Off the tree it does not hear the painter's listenable.
  @override
  void detach() {
    _forget();
    super.detach();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final painter = this.painter;
    if (painter == null) return;
    var kept = _kept;
    if (kept == null) {
      final recorder = ui.PictureRecorder();
      painter.paint(Canvas(recorder), size);
      kept = _kept = recorder.endRecording();
    }
    context.canvas
      ..save()
      ..translate(offset.dx, offset.dy)
      ..drawPicture(kept)
      ..restore();
  }

  @override
  void dispose() {
    _forget();
    super.dispose();
  }
}
