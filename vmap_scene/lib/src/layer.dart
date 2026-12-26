import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:vmap/custom_layer.dart' as gpu;
import 'package:vmap/vmap.dart' show LatLng;

import 'drawing.dart';
import 'model.dart';
import 'standing.dart';

/// Where one model stands and how.
@immutable
class VmapModelPlace {
  const VmapModelPlace(
    this.place, {
    this.height = 0,
    this.heading = 0,
    this.pitch = 0,
    this.roll = 0,
    this.scale = 1,
    this.tint = const ui.Color(0xFFFFFFFF),
  });

  final LatLng place;

  /// Metres over the ground.
  final double height;

  /// Where its front looks, in degrees clockwise from north.
  final double heading;

  /// Degrees its front is raised, and degrees it then leans to its right.
  final double pitch, roll;

  /// How many times its own size it is.
  final double scale;

  /// Multiplies its colours. White leaves them as they are.
  final ui.Color tint;

  @override
  bool operator ==(Object other) =>
      other is VmapModelPlace &&
      other.place == place &&
      other.height == height &&
      other.heading == heading &&
      other.pitch == pitch &&
      other.roll == roll &&
      other.scale == scale &&
      other.tint == tint;

  @override
  int get hashCode =>
      Object.hash(place, height, heading, pitch, roll, scale, tint);
}

/// One model in any number of places, drawn in the map's own pass: buildings
/// and hills hide it, and it hides what is behind it.
///
/// Make one and keep it, in a `State` for example, and give it to the map's
/// `customLayers`. Set [places] to move them. All the places of a model are
/// drawn at once, a draw for each of its materials, so a hundred cars cost as
/// many draws as one.
class VmapModelLayer extends gpu.VmapCustomLayer {
  VmapModelLayer(
    VmapModel model, {
    List<VmapModelPlace> places = const [],
    bool shadows = true,
    String? before,
  }) : this._(model, places, shadows, before, ChangeNotifier());

  VmapModelLayer._(
    this.model,
    this._places,
    this._shadows,
    String? before,
    this._changes,
  ) : super(before: before, repaint: _changes);

  final VmapModel model;
  final ChangeNotifier _changes;

  List<VmapModelPlace> _places;
  List<VmapModelPlace> get places => _places;

  /// Asks for a frame. Give a new list: one changed in place is not noticed.
  set places(List<VmapModelPlace> value) {
    if (identical(value, _places)) return;
    _places = value;
    _changed();
  }

  bool _shadows;

  /// Whether the model throws a shadow on the ground under it.
  bool get shadows => _shadows;
  set shadows(bool value) {
    if (value == _shadows) return;
    _shadows = value;
    _changed();
  }

  // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
  void _changed() => _changes.notifyListeners();

  Drawing? _drawing;
  final Standing _standing = Standing();

  @override
  Future<void> load() async {
    final shaders = await gpu.loadShaderLibraryAsync(shaderBundle);
    if (shaders == null) throw StateError('no shader bundle at $shaderBundle');
    final (built, pictures) = await readModel(model);
    _drawing = Drawing(shaders, built, pictures);
  }

  /// Where the shaders are found. A test of this package has them elsewhere.
  @visibleForTesting
  static String shaderBundle =
      'packages/vmap_scene/build/shaderbundles/vmap_scene.shaderbundle';

  @override
  void prepare(gpu.VmapCustomFrame frame) {
    final drawing = _drawing!;
    _standing.stand(
      _places,
      frame,
      drawing.model.middle,
      drawing.model.radius,
      farFirst: drawing.blended,
    );
    drawing.ready(frame, _standing);
  }

  @override
  void draw(gpu.VmapCustomFrame frame, gpu.RenderPass pass) {
    _drawing!.draw(pass, shadows: _shadows);
  }

  @override
  void unload() => _drawing = null;
}
