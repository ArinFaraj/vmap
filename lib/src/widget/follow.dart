part of 'vmap_controller.dart';

/// A map going along with a place, from `VmapController.follow` until it
/// ends.
class _Following {
  _Following(this._map, this._place, this._bearing);

  final VmapController _map;
  final ValueListenable<LatLng> _place;
  final ValueListenable<double>? _bearing;
  final Completer<void> ended = Completer();

  /// Whether the map has reached the place, and stands on it from then on.
  bool _there = false;

  /// How far the user has dragged since a finger came down, in logical
  /// pixels.
  Offset _dragged = Offset.zero;

  /// How far a drag goes before the map lets go of the place: two fingers
  /// that zoom wander a little.
  static const _slack = 32.0;

  VmapCamera _on(VmapCamera camera) =>
      camera.copyWith(center: _place.value, bearing: _bearing?.value);

  Future<void> start() async {
    final from = _map._camera;
    final arrived = await _map._run(
      _Motion(const Duration(milliseconds: 500), (t) {
        final to = _on(from), k = Curves.ease.transform(t);
        return cameraAt(
          x: from.worldX + eastward(from.worldX, to.worldX) * k,
          y: from.worldY + (to.worldY - from.worldY) * k,
          zoom: from.zoom,
          bearing: from.bearing + _turn(from.bearing, to.bearing) * k,
          pitch: from.pitch,
          roll: from.roll,
          padding: from.padding,
          fieldOfView: from.fieldOfView,
        );
      }),
      following: true,
    );
    if (!identical(_map._following, this)) return;
    if (!arrived) return _map._unfollow();
    _there = true;
    _place.addListener(_moved);
    _bearing?.addListener(_moved);
    _moved();
  }

  void _moved() => _map._set(_on(_map._camera), VmapMoveReason.code);

  /// Whether the map still goes along after the user's [step].
  bool gives(MapGestureStep step) {
    if (step.from case final from?) _dragged += step.to! - from;
    return _dragged.distance <= _slack;
  }

  void held() => _dragged = Offset.zero;

  void end() {
    if (_there) {
      _place.removeListener(_moved);
      _bearing?.removeListener(_moved);
    }
    ended.complete();
  }
}
