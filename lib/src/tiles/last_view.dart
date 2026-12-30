import '../camera/view.dart' show CoverTile;
import 'tile_id.dart';

/// The ground the last frame's view took: its tiles, and every tile over
/// them, by [tileKey].
class LastView {
  LastView(List<CoverTile> picked) {
    for (final t in picked) {
      final n = 1 << t.z;
      if (t.y < 0 || t.y >= n) continue;
      final x = t.x % n;
      _taken.add(tileKey(t.z, x, t.y));
      for (var up = 0; up <= t.z; up++) {
        if (!_over.add(tileKey(t.z - up, x >> up, t.y >> up))) break;
      }
    }
  }

  final Set<int> _taken = {}, _over = {};

  /// Whether the view showed any of tile [id]'s ground.
  bool showed(TileId id) {
    if (_over.contains(tileKey(id.z, id.x, id.y))) return true;
    for (var up = 1; up <= id.z; up++) {
      if (_taken.contains(tileKey(id.z - up, id.x >> up, id.y >> up))) {
        return true;
      }
    }
    return false;
  }
}
