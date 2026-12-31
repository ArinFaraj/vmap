import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:vmap/custom_layer.dart' as gpu;
import 'package:vmap/vmap.dart' show LatLng;

import 'drawing.dart';
import 'motion.dart';
import 'model.dart';
import 'poses.dart';
import 'standing.dart';

/// Which animation of its file a model plays, and how.
@immutable
class VmapModelAnimation {
  /// Plays the animation called [name], or the first of the file, over and
  /// over, [speed] times as fast as it was made. It starts [phase] of the way
  /// through, from 0 to 1: give each walker of a crowd another.
  ///
  /// The map draws frames for as long as one that plays is in view.
  const VmapModelAnimation({this.name, this.speed = 1, this.phase = 0});

  /// Holds the animation at [phase] of the way through, from 0 to 1. For what
  /// follows the app and not the clock: a door half open, or wheels that have
  /// rolled so far. It asks for no frames of its own.
  const VmapModelAnimation.at(this.phase, {this.name}) : speed = 0;

  final String? name;
  final double speed, phase;

  @override
  bool operator ==(Object other) =>
      other is VmapModelAnimation &&
      other.name == name &&
      other.speed == speed &&
      other.phase == phase;

  @override
  int get hashCode => Object.hash(name, speed, phase);
}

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
    this.animation,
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

  /// Multiplies its colours, or those of [VmapModel.tinted] alone. White
  /// leaves them as they are.
  final ui.Color tint;

  /// What it plays. Null leaves it in the pose of its file.
  final VmapModelAnimation? animation;

  @override
  bool operator ==(Object other) =>
      other is VmapModelPlace &&
      other.place == place &&
      other.height == height &&
      other.heading == heading &&
      other.pitch == pitch &&
      other.roll == roll &&
      other.scale == scale &&
      other.tint == tint &&
      other.animation == animation;

  @override
  int get hashCode =>
      Object.hash(place, height, heading, pitch, roll, scale, tint, animation);
}

/// One model in any number of places, drawn in the map's own pass: buildings
/// and hills hide it, and it hides what is behind it.
///
/// Make one and keep it, in a `State` for example, and give it to the map's
/// `customLayers`. Set [places] to move them. All the places of a model are
/// drawn at once, a draw for each of its materials, so a hundred cars cost as
/// many draws as one.
///
/// Give [placesIn] instead for places that follow the camera, such as a size
/// that stays the same on the screen.
class VmapModelLayer extends gpu.VmapCustomLayer {
  VmapModelLayer(
    VmapModel model, {
    List<VmapModelPlace> places = const [],
    bool shadows = true,
    String? before,
    List<VmapModelPlace> Function(gpu.VmapCustomFrame frame)? placesIn,
    Listenable? repaint,
  }) : this._(
         model,
         places,
         shadows,
         before,
         placesIn,
         repaint,
         ChangeNotifier(),
       );

  VmapModelLayer._(
    this.model,
    this._places,
    this._shadows,
    String? before,
    this.placesIn,
    Listenable? repaint,
    this._changes,
  ) : super(
        before: before,
        repaint: repaint == null
            ? _changes
            : Listenable.merge([_changes, repaint]),
      );

  final VmapModel model;
  final ChangeNotifier _changes;

  /// Says where the models are in the frame that is drawn now, in place of
  /// [places]. It is asked in every frame once the model is loaded, and asks
  /// for no frames itself: [repaint] does.
  final List<VmapModelPlace> Function(gpu.VmapCustomFrame frame)? placesIn;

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
  Poses? _poses;

  /// The names of the model's animations, once it is loaded.
  List<String> get animations => [
    for (final clip in _drawing?.model.motion?.clips ?? const <Clip>[])
      clip.name,
  ];

  /// What the file asks for and is not drawn, once it is loaded. Printed in
  /// debug mode too.
  List<String> get leftOut => _drawing?.model.leftOut ?? const [];

  final Standing _standing = Standing();

  @override
  Future<void> load() async {
    final shaders = await gpu.loadShaderLibraryAsync(shaderBundle);
    if (shaders == null) throw StateError('no shader bundle at $shaderBundle');
    final (built, pictures) = await readModel(model);
    _drawing = Drawing(shaders, built, pictures);
    _poses = switch (built.motion) {
      final motion? => Poses(motion, model.name),
      _ => null,
    };
    if (kDebugMode && built.leftOut.isNotEmpty) {
      debugPrint('${model.name} is drawn without: ${built.leftOut.join(', ')}');
    }
  }

  /// Where the shaders are found. A test of this package has them elsewhere.
  @visibleForTesting
  static String shaderBundle =
      'packages/vmap_scene/build/shaderbundles/vmap_scene.shaderbundle';

  @override
  void prepare(gpu.VmapCustomFrame frame) {
    final drawing = _drawing!;
    if (placesIn case final placesIn?) _places = placesIn(frame);
    _standing.stand(
      _places,
      frame,
      drawing.model.middle,
      drawing.model.radius,
      farFirst: drawing.blended,
    );
    final poses = _poses;
    if (poses == null) {
      if (!identical(_places, _looked)) {
        _looked = _places;
        if (_places.any((place) => place.animation != null)) {
          throw VmapModelException(model.name, 'it has no animations');
        }
      }
    } else if (poses.take(_places, _standing)) {
      _goOn();
    }
    drawing.ready(frame, _standing, shadows: _shadows, poses: poses);
  }

  /// The places last looked through for an animation the model lacks.
  List<VmapModelPlace>? _looked;
  bool _waiting = false;

  /// Asks for the next frame, as what is in view moves on by itself.
  void _goOn() {
    if (_waiting) return;
    _waiting = true;
    SchedulerBinding.instance.scheduleFrameCallback((_) {
      _waiting = false;
      if (_drawing != null) _changed();
    });
  }

  @override
  void draw(gpu.VmapCustomFrame frame, gpu.RenderPass pass) =>
      _drawing!.draw(pass);

  @override
  void unload() => _drawing = _poses = null;
}
