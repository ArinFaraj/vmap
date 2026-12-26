/// A short name for [text] that stays the same across runs and Dart
/// versions, for naming what is kept in the cache directory.
String cacheKey(String text) => _hash(text.codeUnits, 0x811c9dc5);

String _hash(Iterable<int> units, int seed) {
  var hash = seed;
  for (final unit in units) {
    hash ^= unit;
    hash =
        (hash +
            (hash << 1) +
            (hash << 4) +
            (hash << 7) +
            (hash << 8) +
            (hash << 24)) &
        0xffffffff;
  }
  return hash.toRadixString(36);
}

/// Where the regions downloaded into a cache directory are kept, apart from
/// the cache itself. A source's tiles are named by the source's own address,
/// not that of its tiles, which changes with every tile set a server
/// publishes, so regions share the tiles they both need.
class RegionFiles {
  RegionFiles(String directory) : root = '$directory/offline';

  final String root;

  /// Twice as long as a [cacheKey], as a wrong file here is never put right
  /// by asking the server.
  static String key(String text) =>
      '${cacheKey(text)}-${_hash(text.codeUnits.reversed, 0x1000193)}';

  /// The folder of the tiles of the source at [address].
  String tiles(String address) => '$root/tiles-${key(address)}';

  static String tile(String folder, int z, int x, int y) => '$folder/$z/$x/$y';

  String get files => '$root/files';

  /// What [url] answered.
  String file(String url) => '$files/${key(url)}';

  String get regions => '$root/regions';

  /// What is known of the region called [name].
  String region(String name) => '$regions/${key(name)}.json';
}
