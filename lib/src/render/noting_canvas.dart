import 'dart:typed_data';
import 'dart:ui' as ui;

/// A canvas that notes whether anything was drawn on it.
class NotingCanvas implements ui.Canvas {
  NotingCanvas(this._to);

  final ui.Canvas _to;

  bool drew = false;

  @override
  void save() => _to.save();

  @override
  void saveLayer(ui.Rect? bounds, ui.Paint paint) =>
      _to.saveLayer(bounds, paint);

  @override
  void restore() => _to.restore();

  @override
  void restoreToCount(int count) => _to.restoreToCount(count);

  @override
  int getSaveCount() => _to.getSaveCount();

  @override
  void translate(double dx, double dy) => _to.translate(dx, dy);

  @override
  void scale(double sx, [double? sy]) => _to.scale(sx, sy);

  @override
  void rotate(double radians) => _to.rotate(radians);

  @override
  void skew(double sx, double sy) => _to.skew(sx, sy);

  @override
  void transform(Float64List matrix4) => _to.transform(matrix4);

  @override
  Float64List getTransform() => _to.getTransform();

  @override
  void clipRect(
    ui.Rect rect, {
    ui.ClipOp clipOp = ui.ClipOp.intersect,
    bool doAntiAlias = true,
  }) => _to.clipRect(rect, clipOp: clipOp, doAntiAlias: doAntiAlias);

  @override
  void clipRRect(ui.RRect rrect, {bool doAntiAlias = true}) =>
      _to.clipRRect(rrect, doAntiAlias: doAntiAlias);

  @override
  void clipRSuperellipse(
    ui.RSuperellipse rsuperellipse, {
    bool doAntiAlias = true,
  }) => _to.clipRSuperellipse(rsuperellipse, doAntiAlias: doAntiAlias);

  @override
  void clipPath(ui.Path path, {bool doAntiAlias = true}) =>
      _to.clipPath(path, doAntiAlias: doAntiAlias);

  @override
  ui.Rect getLocalClipBounds() => _to.getLocalClipBounds();

  @override
  ui.Rect getDestinationClipBounds() => _to.getDestinationClipBounds();

  @override
  void drawColor(ui.Color color, ui.BlendMode blendMode) {
    drew = true;
    _to.drawColor(color, blendMode);
  }

  @override
  void drawLine(ui.Offset p1, ui.Offset p2, ui.Paint paint) {
    drew = true;
    _to.drawLine(p1, p2, paint);
  }

  @override
  void drawPaint(ui.Paint paint) {
    drew = true;
    _to.drawPaint(paint);
  }

  @override
  void drawRect(ui.Rect rect, ui.Paint paint) {
    drew = true;
    _to.drawRect(rect, paint);
  }

  @override
  void drawRRect(ui.RRect rrect, ui.Paint paint) {
    drew = true;
    _to.drawRRect(rrect, paint);
  }

  @override
  void drawDRRect(ui.RRect outer, ui.RRect inner, ui.Paint paint) {
    drew = true;
    _to.drawDRRect(outer, inner, paint);
  }

  @override
  void drawRSuperellipse(ui.RSuperellipse rsuperellipse, ui.Paint paint) {
    drew = true;
    _to.drawRSuperellipse(rsuperellipse, paint);
  }

  @override
  void drawOval(ui.Rect rect, ui.Paint paint) {
    drew = true;
    _to.drawOval(rect, paint);
  }

  @override
  void drawCircle(ui.Offset c, double radius, ui.Paint paint) {
    drew = true;
    _to.drawCircle(c, radius, paint);
  }

  @override
  void drawArc(
    ui.Rect rect,
    double startAngle,
    double sweepAngle,
    bool useCenter,
    ui.Paint paint,
  ) {
    drew = true;
    _to.drawArc(rect, startAngle, sweepAngle, useCenter, paint);
  }

  @override
  void drawPath(ui.Path path, ui.Paint paint) {
    drew = true;
    _to.drawPath(path, paint);
  }

  @override
  void drawImage(ui.Image image, ui.Offset offset, ui.Paint paint) {
    drew = true;
    _to.drawImage(image, offset, paint);
  }

  @override
  void drawImageRect(ui.Image image, ui.Rect src, ui.Rect dst, ui.Paint paint) {
    drew = true;
    _to.drawImageRect(image, src, dst, paint);
  }

  @override
  void drawImageNine(
    ui.Image image,
    ui.Rect center,
    ui.Rect dst,
    ui.Paint paint,
  ) {
    drew = true;
    _to.drawImageNine(image, center, dst, paint);
  }

  @override
  void drawPicture(ui.Picture picture) {
    drew = true;
    _to.drawPicture(picture);
  }

  @override
  void drawParagraph(ui.Paragraph paragraph, ui.Offset offset) {
    drew = true;
    _to.drawParagraph(paragraph, offset);
  }

  @override
  void drawPoints(
    ui.PointMode pointMode,
    List<ui.Offset> points,
    ui.Paint paint,
  ) {
    drew = true;
    _to.drawPoints(pointMode, points, paint);
  }

  @override
  void drawRawPoints(
    ui.PointMode pointMode,
    Float32List points,
    ui.Paint paint,
  ) {
    drew = true;
    _to.drawRawPoints(pointMode, points, paint);
  }

  @override
  void drawVertices(
    ui.Vertices vertices,
    ui.BlendMode blendMode,
    ui.Paint paint,
  ) {
    drew = true;
    _to.drawVertices(vertices, blendMode, paint);
  }

  @override
  void drawAtlas(
    ui.Image atlas,
    List<ui.RSTransform> transforms,
    List<ui.Rect> rects,
    List<ui.Color>? colors,
    ui.BlendMode? blendMode,
    ui.Rect? cullRect,
    ui.Paint paint,
  ) {
    drew = true;
    _to.drawAtlas(atlas, transforms, rects, colors, blendMode, cullRect, paint);
  }

  @override
  void drawRawAtlas(
    ui.Image atlas,
    Float32List rstTransforms,
    Float32List rects,
    Int32List? colors,
    ui.BlendMode? blendMode,
    ui.Rect? cullRect,
    ui.Paint paint,
  ) {
    drew = true;
    _to.drawRawAtlas(
      atlas,
      rstTransforms,
      rects,
      colors,
      blendMode,
      cullRect,
      paint,
    );
  }

  @override
  void drawShadow(
    ui.Path path,
    ui.Color color,
    double elevation,
    bool transparentOccluder,
  ) {
    drew = true;
    _to.drawShadow(path, color, elevation, transparentOccluder);
  }

  /// For what a newer Flutter adds, which nothing here calls.
  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
