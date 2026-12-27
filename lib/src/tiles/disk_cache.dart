import '../options.dart';
import '../platform.dart';

/// Keeps what is in a cache directory under its limit. One for each
/// directory, on the page's isolate; the tile workers tell it what they
/// write.
class DiskCache {
  DiskCache._(this.directory, this.maxBytes);

  static final Map<String, DiskCache> _all = {};

  /// The cache [config] names, or null where it has no limit.
  static DiskCache? of(VmapNetworkOptions config) {
    final directory = config.cacheDirectory, limit = config.maxCacheBytes;
    if (!hasFiles || directory == null || limit == null) return null;
    return (_all[directory] ??= DiskCache._(directory, limit))
      ..maxBytes = limit;
  }

  final String directory;
  int maxBytes;

  /// The files of a cache, by the names of its files and folders.
  static final RegExp mine = RegExp(
    '^(style|sprite|raster|source|tiles|glyphs)-',
  );
  static final RegExp _glyphs = RegExp('^glyphs-');

  /// How full the cache may get before it is trimmed, and how full it is
  /// after, as shares of the limit.
  static const _full = 0.95, _trimmed = 0.8;

  /// The bytes kept, or null until they are counted.
  int? _bytes;
  int _since = 0;
  Future<void>? _trimming;

  /// Completes once no trim runs.
  Future<void> get settled async {
    while (_trimming != null) {
      await _trimming;
    }
  }

  /// Notes that [bytes] more are kept.
  void grew(int bytes) {
    _since += bytes;
    final known = _bytes;
    if (known != null && known + _since <= maxBytes * _full) return;
    _trimming ??= _trim().then((counted) {
      _trimming = null;
      if (counted && _since > 0) grew(0);
    });
  }

  Future<bool> _trim() async {
    final counted = _since;
    final directory = this.directory, limit = maxBytes;
    try {
      _bytes = await runAside(() => _count(directory, limit));
      _since -= counted;
      return true;
    } catch (_) {
      return false;
    }
  }

  static int _count(String directory, int limit) {
    final total = trimFiles(
      directory,
      (limit * _full).floor(),
      mine: mine,
      last: _glyphs,
      to: (limit * _trimmed).floor(),
    );
    return total;
  }
}
