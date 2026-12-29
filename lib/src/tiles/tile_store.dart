import 'dart:async';
import 'dart:typed_data';

import '../net/net.dart';
import '../platform.dart';
import '../platform/kept_files.dart';
import 'disk_cache.dart';
import 'pmtiles.dart';
import '../options.dart';
import '../style/style_model.dart' show TileCover;

/// What [make] makes of the bytes [read] gives, or null for bytes it
/// cannot read. Those are not kept: a file cut short, or a network's sign
/// in page answered in a tile's place. The copy kept may be the bad one,
/// so after [forget] the tile is read once more, `fresh`, past the copy,
/// before a [FormatException] gives it up.
Future<T> readReadable<B, T extends Object>({
  required Future<B> Function(bool fresh) read,
  required FutureOr<T?> Function(B bytes) make,
  required Future<void> Function() forget,
}) async {
  for (final fresh in const [false, true]) {
    final made = await make(await read(fresh));
    if (made != null) return made;
    await forget();
  }
  throw const FormatException('The tile cannot be read');
}

/// What a region keeps for a tile the server does not have, which is not a
/// tile with nothing in it: the tile above is drawn in its place.
final Uint8List noTile = Uint8List.fromList(const [0]);

/// The tile a region keeps in [file], or null for a [noTile]. A tile with
/// nothing in it is packed, so an empty file is one the device lost.
Future<Uint8List?> readKept(String file) async {
  final bytes = await readFile(file);
  if (bytes.isEmpty) throw FormatException('Nothing is in $file');
  if (bytes.length == 1) return null;
  final packed = bytes.length > 2 && bytes[0] == 0x1f && bytes[1] == 0x8b;
  if (!packed) return bytes;
  final tile = await gunzip(bytes);
  // One cut short unpacks to a part of the tile.
  final end = ByteData.sublistView(bytes, bytes.length - 4);
  if (tile.isEmpty && bytes.length < 18 ||
      end.getUint32(0, Endian.little) != tile.length) {
    throw FormatException('$file is cut short');
  }
  return tile;
}

/// Where the tiles of one tile set come from: the regions downloaded first,
/// then the cache directory, then the archive or the server, and kept in the
/// cache once fetched.
class TileStore {
  TileStore._(
    String template, {
    required TileCover cover,
    required String folder,
    required String extension,
    required VmapNetworkOptions config,
    required int perHost,
    String? source,
    void Function(int bytes)? grew,
  }) : this._connected(
         template,
         cover: cover,
         folder: folder,
         extension: extension,
         directory: config.cacheDirectory,
         headers: config.headers,
         client: Net(
           userAgent: config.userAgent,
           perHost: perHost,
           directory: config.cacheDirectory,
         ),
         limited: config.maxCacheBytes != null,
         regions: switch (config.cacheDirectory) {
           final directory? => RegionFiles(directory).tiles(source ?? template),
           null => null,
         },
         grew: grew ?? DiskCache.of(config)?.grew,
       );

  TileStore._connected(
    this.template, {
    required this.cover,
    required this.folder,
    required this.extension,
    required this.directory,
    required this.headers,
    required this.client,
    required this._regions,
    required this._limited,
    required this._grew,
  }) : archive = PmTiles.handles(template)
           ? PmTiles(template, client: client, headers: headers)
           : null;

  /// Vector tiles, kept as `.pbf` files. [source] is the address the style
  /// gives, when that is a TileJSON's. [grew] is told of every tile kept, in
  /// a worker, whose own count of the cache would be a part of it.
  TileStore.vector(
    String template, {
    required TileCover cover,
    required VmapNetworkOptions config,
    int perHost = 4,
    String? source,
    void Function(int bytes)? grew,
  }) : this._(
         template,
         cover: cover,
         folder: vectorFolder(template),
         extension: '.pbf',
         config: config,
         perHost: perHost,
         source: source,
         grew: grew,
       );

  /// Picture tiles, kept as the server sent them.
  TileStore.raster(
    String template, {
    required TileCover cover,
    required VmapNetworkOptions config,
    String? source,
  }) : this._(
         template,
         cover: cover,
         folder: 'raster-${cacheKey(template)}',
         extension: '',
         config: config,
         perHost: 4,
         source: source,
       );

  /// The folder in the cache directory holding the vector tiles of
  /// [template].
  static String vectorFolder(String template) => 'tiles-${cacheKey(template)}';

  /// The addresses of the tiles, or a `pmtiles://` archive.
  final String template;
  final TileCover cover;

  /// The folder in the cache directory holding the tiles.
  final String folder;

  /// The store's own connection, closed with it.
  final Net client;

  /// Ends the name of a tile's file.
  final String extension;
  final Map<String, String> headers;

  /// The archive the tiles are read from, when they are in one.
  final PmTiles? archive;

  /// The cache directory, or null when tiles are not kept.
  final String? directory;

  /// Where the regions downloaded keep this source's tiles.
  final String? _regions;
  final bool _limited;
  final void Function(int bytes)? _grew;

  String? _regionFile(int z, int x, int y) {
    final folder = _regions;
    if (folder == null) return null;
    final file = RegionFiles.tile(folder, z, x, y);
    return fileExists(file) ? file : null;
  }

  /// Where tile [z]/[x]/[y] is kept, or null when nothing is: there is no
  /// cache directory, or the tiles are in an archive on this device already.
  String? fileOf(int z, int x, int y) {
    final directory = this.directory;
    if (directory == null || (archive?.local ?? false)) return null;
    return '$directory/$folder/$z/$x/$y$extension';
  }

  bool onDisk(int z, int x, int y) {
    if (_regionFile(z, x, y) != null) return true;
    final file = fileOf(z, x, y);
    return file != null && fileExists(file);
  }

  /// Tiles on their way to disk, by file.
  final Map<String, Future<void>> _writing = {};

  /// The bytes of tile [z]/[x]/[y]: empty for a tile with nothing in it,
  /// or outside the tile set's bounds, and null where the server has no
  /// such tile. [fresh] passes over the copy on disk and replaces it.
  /// [cancel] aborts the download.
  Future<Uint8List?> read(
    int z,
    int x,
    int y, {
    Cancel? cancel,
    bool fresh = false,
  }) async {
    if (!cover.has(z, x, y)) return Uint8List(0);
    if (!fresh) {
      if (_regionFile(z, x, y) case final kept?) {
        try {
          return await readKept(kept);
        } catch (_) {}
      }
    }
    final file = fileOf(z, x, y);
    if (!fresh && file != null && fileExists(file)) {
      if (_limited) unawaited(fileUsed(file));
      // The cache may have been trimmed or cleared since.
      final bytes = await readFile(file)
          .then<Uint8List?>((bytes) => bytes, onError: (_) => null);
      if (bytes != null && bytes.isNotEmpty) return bytes;
    }
    final bytes = await _fetch(z, x, y, cancel: cancel);
    if (file != null && bytes != null && bytes.isNotEmpty) {
      late final Future<void> written;
      written = _writing[file] = writeFile(file, bytes)
          .then<void>((_) => _grew?.call(bytes.length), onError: (_) {})
          .whenComplete(() {
            if (identical(_writing[file], written)) _writing.remove(file);
          });
    }
    return bytes;
  }

  /// Deletes the cache's copy of tile [z]/[x]/[y], which could not be read
  /// as a tile, so the next [read] asks the server again. A region's stays:
  /// what failed may be the device, short of memory or in the background.
  Future<void> forget(int z, int x, int y) async {
    final file = fileOf(z, x, y);
    if (file == null) return;
    await _writing[file];
    await deleteFile(file);
  }

  /// Fetches tile [z]/[x]/[y] into the cache directory unless it is there
  /// already, and returns whether it had to. The cache's limit leaves it.
  Future<bool> keep(int z, int x, int y) async {
    final file = fileOf(z, x, y);
    if (file == null || !cover.has(z, x, y)) return false;
    final had = fileExists(file);
    if (!had) {
      final bytes = await _fetch(z, x, y);
      if (bytes == null || bytes.isEmpty) return false;
      await writeFile(file, bytes);
    }
    await pinFile(file);
    return !had;
  }

  /// Whether the server has given a tile, so a 403 is not for all of them.
  bool serves = false;

  /// Tile [z]/[x]/[y] as [read] gives it, from the cache or the server, for a
  /// region to keep; past the cache with [fresh]. Some servers answer 403
  /// for a tile they do not have, which counts once it [serves] any.
  Future<Uint8List?> forRegion(
    int z,
    int x,
    int y, {
    required bool fresh,
  }) async {
    final file = fresh ? null : fileOf(z, x, y);
    if (file != null && fileExists(file)) {
      final bytes = await readFile(file);
      if (bytes.isNotEmpty) return bytes;
    }
    try {
      final bytes = await _fetch(z, x, y);
      serves = serves || bytes != null;
      return bytes;
    } on HttpFailure catch (e) {
      if (archive == null && e.lacking && (serves || e.status != 403)) {
        return null;
      }
      rethrow;
    }
  }

  Future<Uint8List?> _fetch(int z, int x, int y, {Cancel? cancel}) async {
    if (archive case final archive?) {
      return archive.tile(z, x, y, cancel: cancel);
    }
    final (url, reply) = await getTile(
      client,
      template,
      z,
      x,
      cover.row(z, y),
      headers,
      cancel: cancel,
    );
    if (reply.status == 204) return Uint8List(0);
    if (reply.status == 404) return null;
    return reply.okBody(url);
  }

  void close() {
    archive?.close();
    client.close();
  }
}
