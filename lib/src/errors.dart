import 'package:flutter/foundation.dart' show immutable;

import 'platform/types.dart' show HttpFailure;

/// What a [VmapError] failed to load or draw.
enum VmapErrorKind {
  /// The style document. With [VmapError.layer] or [VmapError.source] the
  /// document loaded, and what the app added to it has a mistake there.
  style,

  /// A vector, raster or elevation tile, or a source's TileJSON.
  tiles,

  /// The style's sprite sheet.
  sprite,

  /// The fonts labels are shaped with, or the style's glyph ranges.
  fonts,

  /// Flutter GPU: it is switched off, or a shader, pipeline or texture
  /// could not be made. The map is drawn with the canvas instead, without
  /// the app's own layers, routes, fleets and models: when it has some, a
  /// second error says so. With [VmapError.willRetry] set the device refused
  /// one frame, which it is asked to draw again.
  gpu,
}

/// Something the map could not load or draw. The map keeps trying where
/// trying again can help; this is for the app to log or show.
class VmapError implements Exception {
  /// A failure of [kind], caused by [cause], fetching [url] when given.
  VmapError(
    this.kind,
    this.cause, {
    String? url,
    this.willRetry = false,
    this.source,
    this.layer,
  }) : url = url ?? (cause is HttpFailure ? cause.url : null);

  /// What failed: the style, tiles, a sprite, fonts or the GPU.
  final VmapErrorKind kind;

  /// The address that failed, when there was one.
  final String? url;

  /// Whether the map asks again by itself. When it does not, something has
  /// to change first: the style, the app's data, or the device.
  final bool willRetry;

  /// The name of the style source that failed, when it was one.
  final String? source;

  /// The id of the style layer at fault, when it was one.
  final String? layer;

  /// What was thrown.
  final Object cause;

  @override
  String toString() {
    final where = [
      kind.name,
      if (source != null) 'source $source',
      if (layer != null) 'layer $layer',
      ?url,
    ].join(', ');
    return 'VmapError($where): $cause';
  }
}

/// What a map that shows nothing yet is waiting for.
@immutable
class VmapStatus {
  /// A map still loading, or held up by [error].
  const VmapStatus({this.error});

  /// What keeps the map from showing, or null while it loads.
  final VmapError? error;

  /// Whether the map asks again by itself.
  bool get willRetry => error?.willRetry ?? false;

  @override
  bool operator ==(Object other) => other is VmapStatus && other.error == error;

  @override
  int get hashCode => error.hashCode;
}
