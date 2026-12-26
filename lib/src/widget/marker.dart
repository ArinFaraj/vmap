import 'package:flutter/widgets.dart';
import 'package:latlong2/latlong.dart';

/// A widget drawn above the map at [point], in a box [width] by [height],
/// or as large as it is itself with [VmapMarker.fitted]. It stands on the
/// ground where the map raises it. Map labels keep clear of the box, and
/// [name], when given, is written beside it ahead of every map label; when
/// there is no room the name hides and the marker stays.
@immutable
class VmapMarker {
  /// A marker at [point] drawing [child] in a [width] by [height] box.
  const VmapMarker({
    required this.point,
    this.child,
    this.width = 30,
    this.height = 30,
    this.alignment,
    this.name,
    this.onTap,
    this.key,
  }) : fitted = false;

  /// A marker at [point] as large as [child] makes itself, no larger than
  /// the map: for text and other widgets whose size is not known ahead.
  /// Map labels learn its size a frame after it is first drawn.
  const VmapMarker.fitted({
    required this.point,
    required Widget this.child,
    this.alignment,
    this.name,
    this.onTap,
    this.key,
  }) : fitted = true,
       width = 0,
       height = 0;

  /// The place the marker stands at.
  final LatLng point;

  /// What is drawn. Null keeps the box clear of labels and draws nothing,
  /// for an app that draws its markers itself.
  final Widget? child;

  /// The box's size in logical pixels, which map labels keep clear of; 0
  /// for a [fitted] one.
  final double width;
  final double height;

  /// Whether the marker takes the size of its [child].
  final bool fitted;

  /// Which way the box sits from [point]: `Alignment.topCenter` puts it
  /// above. Centred on the point when null.
  final Alignment? alignment;

  /// Written beside the marker, ahead of every map label, when there is
  /// room for it, and spoken by screen readers.
  final String? name;

  /// Called when the marker is tapped. The tap does not reach the map.
  final VoidCallback? onTap;

  /// Keeps a marker's widget state when markers are added or removed
  /// before it.
  final Key? key;

  /// Whether [other] takes the same room on the map, which is all the
  /// labels care about.
  @Deprecated('The map compares its markers itself')
  bool sameRoom(VmapMarker other) => _sameRoom(this, other);

  /// Whether [a] and [b] take the same room, marker by marker.
  @Deprecated('The map compares its markers itself')
  static bool sameRooms(List<VmapMarker> a, List<VmapMarker> b) =>
      sameMarkerRooms(a, b);
}

bool _sameRoom(VmapMarker a, VmapMarker b) =>
    a.point == b.point &&
    a.width == b.width &&
    a.height == b.height &&
    a.fitted == b.fitted &&
    a.alignment == b.alignment &&
    a.name == b.name;

/// Whether [a] and [b] take the same room, marker by marker; not part of
/// the public API.
bool sameMarkerRooms(List<VmapMarker> a, List<VmapMarker> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (!_sameRoom(a[i], b[i])) return false;
  }
  return true;
}

/// [markers] as the labels see them, each fitted one a box of the size
/// [sizes] has for it; not part of the public API.
List<VmapMarker> boxedMarkers(List<VmapMarker> markers, List<Size> sizes) => [
  for (final (i, m) in markers.indexed)
    if (m.fitted && i < sizes.length)
      VmapMarker(
        point: m.point,
        width: sizes[i].width,
        height: sizes[i].height,
        alignment: m.alignment,
        name: m.name,
      )
    else
      m,
];
