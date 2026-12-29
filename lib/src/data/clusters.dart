import 'dart:ui' show Color;

import 'package:flutter/foundation.dart' show immutable, listEquals;
import 'package:latlong2/latlong.dart' show LatLng;

import '../style/json_equals.dart';
import '../tiles/query.dart' show VmapFeature;
import 'layer.dart';

/// Gathers points that lie close together into one, which comes apart as the
/// map zooms in.
///
/// The layers read what a cluster holds with [VmapValue.get] and
/// [VmapValue.scale]: `point_count`, `point_count_abbreviated`, and the
/// names of [sums].
@immutable
class VmapClusters {
  const VmapClusters({
    this.layers = _look,
    this.radius = 50,
    this.maxZoom,
    this.minPoints = 2,
    this.sums = const {},
    this.zoomOnTap = true,
    this.onTap,
    this.nameOf,
  });

  /// How a cluster is drawn; a disc with the number of its points unless
  /// given.
  final List<VmapDataLayer> layers;

  /// How close points are gathered, in logical pixels.
  final double radius;

  /// The deepest zoom that still gathers; 17 unless given.
  final int? maxZoom;

  /// The fewest points that make a cluster.
  final int minPoints;

  /// What else a cluster knows of its points, as `clusterProperties` in the
  /// style spec: `{'beds': ['+', ['get', 'beds']]}` adds up the `beds` of
  /// them all.
  final Map<String, List<Object?>> sums;

  /// Whether a tap moves the camera to where the cluster comes apart.
  final bool zoomOnTap;

  /// Called with the cluster tapped. Its `cluster_id` is what
  /// `VmapController.clusterLeaves` takes.
  final void Function(VmapFeature cluster, LatLng point)? onTap;

  /// What a screen reader calls a cluster, where the data's own features have
  /// names; the number of its points unless given.
  final String Function(VmapFeature cluster)? nameOf;

  static const _look = <VmapDataLayer>[
    VmapCircleLayer(
      radius: VmapValue.scale('point_count', [(2, 15), (100, 22), (1000, 30)]),
      color: VmapValue(Color(0xFF1A73E8)),
      strokeColor: VmapValue(Color(0xFFFFFFFF)),
      strokeWidth: VmapValue(2),
    ),
    VmapSymbolLayer(
      textField: VmapValue.get('point_count_abbreviated'),
      textSize: VmapValue(13),
      textColor: VmapValue(Color(0xFFFFFFFF)),
      textAllowOverlap: VmapValue(true),
      textPadding: VmapValue(10),
    ),
  ];

  /// Two that differ only in [onTap] and [nameOf] are equal.
  @override
  bool operator ==(Object other) =>
      other is VmapClusters &&
      listEquals(other.layers, layers) &&
      other.radius == radius &&
      other.maxZoom == maxZoom &&
      other.minPoints == minPoints &&
      jsonEquals(other.sums, sums) &&
      other.zoomOnTap == zoomOnTap;

  @override
  int get hashCode =>
      Object.hash(layers.length, radius, maxZoom, minPoints, sums.length);
}
