import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import '../platform.dart';
import '../platform/kept_files.dart';
import '../style/style_model.dart' show TileCover;

export '../platform.dart' show HttpFailure, Net, Reply;
export '../platform/kept_files.dart' show cacheKey;

/// The addresses a source lists for its tiles, as one template. `{s}` in an
/// address stands for the hosts a, b and c.
String? tileTemplate(Object? tiles) {
  if (tiles is! List) return null;
  final all = [
    for (final address in tiles.whereType<String>())
      if (address.contains('{s}'))
        for (final host in const ['a', 'b', 'c'])
          address.replaceFirst('{s}', host)
      else
        address,
  ];
  return all.isEmpty ? null : all.join(' ');
}

/// What a TileJSON document says: the addresses of its tiles as one
/// template, the deepest zoom it has tiles for, which tiles it has, and the
/// credit it asks for on one line.
typedef TileJson = ({
  String template,
  int? maxZoom,
  TileCover cover,
  String? attribution,
});

/// Fetches the TileJSON document at [url]. A [client] with a cache
/// directory keeps it there, for when the server cannot be reached.
Future<TileJson> readTileJson(
  Net client,
  String url,
  Map<String, String> headers,
) async {
  final directory = client.directory;
  final file = directory == null
      ? null
      : '$directory/source-${cacheKey(url)}.json';
  try {
    final reply = await client.get(
      url,
      headers,
      timeout: const Duration(seconds: 10),
    );
    final bytes = reply.okBody(url);
    final read = parseTileJson(url, utf8.decode(bytes));
    if (file != null) {
      unawaited(writeFile(file, bytes).then<void>((_) {}, onError: (_) {}));
    }
    return read;
  } catch (_) {
    if (file == null || !fileExists(file)) rethrow;
    return parseTileJson(url, utf8.decode(await readFile(file)));
  }
}

/// Reads [text], the TileJSON document at [url].
TileJson parseTileJson(String url, String text) {
  final json = jsonDecode(text);
  if (json is! Map<String, Object?>) {
    throw FormatException('The TileJSON at $url is not an object');
  }
  final template =
      tileTemplate(json['tiles']) ??
      (throw FormatException('The TileJSON at $url lists no tiles'));
  return (
    template: template,
    maxZoom: switch (json['maxzoom']) {
      final num deepest => deepest.toInt(),
      _ => null,
    },
    cover: TileCover.of(json),
    attribution: switch (json['attribution']) {
      final String credit => credit.replaceAll('\n', ' '),
      _ => null,
    },
  );
}

/// The most failures in a row [restAfter] waits longer for.
const restLongestAfter = 8;

/// How long to wait before asking again for what failed [failures] times
/// in a row: three seconds, twice as long after each failure more, up to
/// about six minutes, so what is missing is not asked for over and over.
Duration restAfter(int failures) =>
    Duration(milliseconds: 3000 << (math.min(failures, restLongestAfter) - 1));

/// Runs something again after a rest that grows with each failure in a
/// row, until it is stopped.
class RetryTimer {
  RetryTimer({this.rest = restAfter});

  /// How long to rest after so many failures in a row.
  final Duration Function(int failures) rest;
  int _failures = 0;
  Timer? _timer;
  bool _stopped = false;

  /// Runs [again] once the rest for one more failure has passed.
  void later(void Function() again) {
    if (_stopped) return;
    _timer?.cancel();
    _timer = Timer(rest(++_failures), again);
  }

  /// Runs nothing more, now or later.
  void stop() {
    _stopped = true;
    _timer?.cancel();
  }
}

/// Where a tile is at each address of [template], the one to ask first
/// leading. Tiles are spread over the addresses so no one host serves all.
List<String> tileUrls(String template, int z, int x, int row) {
  final all = template.split(' ');
  final first = (x + row) % all.length;
  return [
    for (var i = 0; i < all.length; i++)
      all[(first + i) % all.length]
          .replaceFirst('{z}', '$z')
          .replaceFirst('{x}', '$x')
          .replaceFirst('{y}', '$row'),
  ];
}

/// Asks each address of [template] for a tile until one answers that it has
/// it or that there is none. The last answer or error stands when all fail.
Future<(String, Reply)> getTile(
  Net client,
  String template,
  int z,
  int x,
  int row,
  Map<String, String> headers, {
  Cancel? cancel,
}) async {
  final urls = tileUrls(template, z, x, row);
  for (var i = 0; ; i++) {
    final last = i == urls.length - 1;
    try {
      final reply = await client.get(urls[i], headers, cancel: cancel);
      final status = reply.status;
      if (last || status == 200 || status == 204 || status == 404) {
        return (urls[i], reply);
      }
    } on Cancelled {
      rethrow;
    } catch (_) {
      if (last) rethrow;
    }
  }
}

/// The bytes at [url], or null when the server has none (404).
typedef FetchBytes = Future<Uint8List?> Function(String url);

/// What [SharedFetches] keeps between runs.
abstract interface class KeptFetches {
  /// The bytes kept for [url], or null.
  Future<Uint8List?> read(String url);

  /// Keeps [bytes], which [url] answered with, when they are its to keep.
  void keep(String url, Uint8List bytes);
}

/// The small things the page fetches once for itself and every tile
/// worker, glyph ranges and sprite indexes, so each crosses the network
/// once however many ask for it.
class SharedFetches {
  SharedFetches({
    this.userAgent = 'vmap',
    this.headers = const {},
    this.directory,
  });

  /// The cache directory, whose regions are read before the network is asked.
  final String? directory;
  final String userAgent;
  final Map<String, String> headers;
  final Map<String, Future<Uint8List?>> _fetched = {};
  Net? _net;

  /// Read before the network is asked, and given what it answers.
  KeptFetches? kept;

  /// Counts [forget]s, so a fetch begun before one neither keeps nor
  /// drops what is asked for after it.
  int _round = 0;

  Future<Uint8List?> fetch(String url) => _fetched[url] ??= _load(url);

  /// Fetches everything again when next asked.
  void forget() {
    _fetched.clear();
    _round++;
  }

  Future<Uint8List?> _load(String url) async {
    final round = _round;
    try {
      final kept = this.kept;
      final had = await kept?.read(url);
      if (had != null) return had;
      if (directory case final directory?) {
        final file = RegionFiles(directory).file(url);
        if (fileExists(file)) return await readFile(file);
      }
      final reply = await (_net ??= Net(
        userAgent: userAgent,
      )).get(url, headers);
      if (reply.status == 404) return null;
      final bytes = reply.okBody(url);
      if (round == _round) kept?.keep(url, bytes);
      return bytes;
    } catch (_) {
      if (round == _round) _fetched.remove(url);
      rethrow;
    }
  }

  void close() => _net?.close();
}
