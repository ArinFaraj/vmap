import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

/// A beam over the buildings from a point on the map: those in it take
/// other colours, and those between the camera and the point sink, so they
/// do not hide it. It moves without a tile being built again, so it can change
/// with every frame. The GPU draws it; the canvas renderer does not.
///
/// Shadows stay as those of the buildings are without it.
@immutable
class VmapSpotlight {
  /// A beam from [point] towards [bearing], in degrees clockwise from north.
  const VmapSpotlight({
    required this.point,
    required this.roof,
    required this.wall,
    this.bearing = 0,
    this.strength = 1,
    this.reach = 165,
    this.angle = 41,
    this.clears = 1,
    this.ground,
    this.groundReach = 140,
    this.groundAngle = 29,
    this.rise = 1,
    this.ripple = 0,
    this.lift = 0,
  });

  final LatLng point;
  final double bearing;

  /// How much of [roof] and [wall] the buildings straight ahead take, from
  /// 0 to 1.
  final double strength;

  /// How far the beam goes, in metres, and how far to each side, in degrees.
  final double reach, angle;

  /// The colours of a roof and a wall in the beam.
  final Color roof, wall;

  /// The colour of the beam on the ground at its start, from where it fades
  /// out over [groundReach] metres and [groundAngle] degrees to each side.
  /// Null for none. Buildings stand in front of it. It is drawn with the
  /// style's buildings, on a flat map: not on the globe or raised ground.
  final Color? ground;
  final double groundReach, groundAngle;

  /// How far buildings in front of [point] sink out of the way, from 0 to 1.
  final double clears;

  /// How high every building of the map stands, from 1 to 0, where only its
  /// outline is left on the ground.
  final double rise;

  /// A ring around [point], [ripple] metres from it: the buildings under it
  /// jump up and take the colours of the beam. [lift] is how much, from 0
  /// for none to 1 for twice as high, or as high as they are when [rise] is 0.
  final double ripple, lift;

  @override
  bool operator ==(Object other) =>
      other is VmapSpotlight &&
      other.point == point &&
      other.bearing == bearing &&
      other.strength == strength &&
      other.reach == reach &&
      other.angle == angle &&
      other.roof == roof &&
      other.wall == wall &&
      other.clears == clears &&
      other.ground == ground &&
      other.groundReach == groundReach &&
      other.groundAngle == groundAngle &&
      other.rise == rise &&
      other.ripple == ripple &&
      other.lift == lift;

  @override
  int get hashCode => Object.hash(
    point,
    bearing,
    strength,
    reach,
    angle,
    roof,
    wall,
    clears,
    ground,
    groundReach,
    groundAngle,
    rise,
    ripple,
    lift,
  );
}
