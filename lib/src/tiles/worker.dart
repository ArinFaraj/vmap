import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'ahead.dart' show aheadOwner;
import 'cluster.dart';
import 'disk_cache.dart';
import 'geojson.dart';
import 'mlt.dart';
import 'mvt.dart';
import 'query.dart';
import 'pmtiles.dart';
import 'protocol.dart';
import '../options.dart';
import 'tile_id.dart';
import 'tile_slice.dart';
import '../text/glyphs/glyph_ranges.dart';
import '../text/glyphs/glyph_layout.dart';
import '../style/sprite_sizes.dart';
import '../style/style_model.dart';
import 'tile_builder.dart';
import 'built_tile.dart';
import 'tile_store.dart';
import '../net/net.dart';
import '../platform.dart';
import '../platform/kept_files.dart';
import '../trace.dart';

typedef TileLoaded = void Function(TileId id, BuiltTile tile);
typedef TileFailed = void Function(TileId id, TileFailure failure);

/// Downloads, decodes and tessellates tiles on background isolates, so none of
/// it runs on the UI thread.
class TilePool {
  TilePool(
    this.config, {
    required this.style,
    required this.nameKeys,
    required this.sheet,
    required this.source,
    required this.onLoaded,
    required this.onFailed,
    this.onRelabeled,
    this.onBuildings,
    this.onStartFailed,
    this.script,
    required this.shared,
    this.fonts,
    this.families,
    this._gpu = false,
    Duration Function(int failures) rest = restAfter,
  }) : _retry = RetryTimer(rest: rest),
       maxZoom =
           sheet.sources[source].maxZoom ??
           sheet.sources[source].defaultMaxZoom {
    _starting = _start();
  }

  final VmapNetworkOptions config;

  /// What the page fetches once for every worker.
  final FetchBytes shared;

  /// The fonts the workers shape labels with, or null, and their families.
  final List<Uint8List>? fonts;
  final List<String>? families;

  /// Whether the workers build tiles for the GPU renderer, not the canvas.
  bool get gpu => _gpu;
  bool _gpu;

  /// In a browser, the script the workers run, or null to build tiles on
  /// the page's thread.
  final String? script;

  /// The style document the workers build tiles for, and its compiled form.
  final Map<String, Object?> style;
  final List<String>? nameKeys;
  final StyleSheet sheet;

  /// Which of the style's sources this pool loads.
  final int source;

  VectorSource get _def => sheet.sources[source];

  /// The deepest zoom the source has tiles for.
  int maxZoom;

  /// The deepest zoom the source's tiles are drawn from: past [maxZoom]
  /// a tiled source's tiles are cut from its deepest ones down to
  /// [splitZoom], and only past that drawn scaled, as MapLibre's.
  int get coverMaxZoom =>
      _def is TiledSource ? math.max(maxZoom, splitZoom) : maxZoom;
  final TileLoaded onLoaded;
  final TileFailed onFailed;

  /// Takes the labels of a tile sent before its glyph ranges arrived.
  final TileLoaded? onRelabeled;

  /// Takes the buildings of a tile sent without them.
  final TileLoaded? onBuildings;

  /// Told each time the source could not start, or could not ask whether
  /// what it remembers of the last run still holds.
  final void Function(Object error)? onStartFailed;

  static const int _perWorker = 6;

  final List<_Worker> _workers = [];
  final Map<int, TileId> _inflight = {};
  final Map<int, _Worker> _jobWorker = {};

  /// Whether tiles asked for from now on are built with their buildings.
  bool standing = true;

  /// Jobs building the buildings of a tile alone.
  final Map<int, TileId> _raising = {};

  /// The worker that built each tile's data last and may still hold it.
  final Map<int, _Worker> _heldBy = {};
  final Set<TileId> _inflightIds = {};

  /// Jobs called off, whose failure is no failure of the tile.
  final Set<int> _cancelling = {};

  /// When each job's tile was first left out of the wanted tiles. One the
  /// camera has left, or coarser than the tiles now wanted, which come
  /// soon, is called off after [_leftMs]; one finer than them, over the
  /// ground in view as the camera rises, after [_overViewMs], for it can
  /// stand in for them while they load.
  final Map<int, int> _unwanted = {};
  static const _leftMs = 100, _overViewMs = 300;

  /// How long the slower tiles have lately taken from being asked for to
  /// being here, in milliseconds: the slowest, forgotten a tenth with each
  /// tile after it. Pieces of a tile already downloaded come at once and
  /// say nothing of the next download.
  double get latencyMs => _latencyMs;
  double _latencyMs = 300;
  final Map<int, int> _askedAt = {};

  List<TileId> _wanted = const [];
  int _urgent = 0;

  /// Jobs loading a tile that was wanted for later when they began.
  final Set<int> _later = {};
  int _nextJob = 0;
  bool _closed = false;
  Future<void>? _starting;
  Object? startError;

  /// Starts the source again after one that failed.
  final RetryTimer _retry;

  /// How many workers are running.
  int get workerCount => _workers.length;

  /// The credit the source's TileJSON asks for, once it has been read.
  String? attribution;

  /// Longest the UI isolate spent unpacking one finished tile, in
  /// microseconds, since this was last read.
  int takeMaxUnpackMicros() {
    final longest = _maxUnpackMicros;
    _maxUnpackMicros = 0;
    return longest;
  }

  int _maxUnpackMicros = 0;
  final Stopwatch _clock = Stopwatch()..start();

  bool isLoading(TileId id) => _inflightIds.contains(id);

  /// Whether any tile is being loaded.
  bool get loading => _inflight.isNotEmpty;

  /// Tiles to load, most urgent first: [now] are needed now, and [later]
  /// take no more than half the places a worker has, so one needed now
  /// never waits behind them all. Replaces the tiles wanted before. Tiles
  /// being loaded that stay out of both are called off, as MapLibre aborts
  /// the tiles it no longer keeps, so the view's own tiles get the
  /// connection.
  void want(List<TileId> now, {List<TileId> later = const []}) {
    final ids = [...now, ...later];
    _wanted = ids;
    _urgent = now.length;
    _starting ??= _start();
    if (_inflight.isNotEmpty) {
      final still = ids.toSet();
      final wantedKeys = {for (final w in ids) tileKey(w.z, w.x, w.y)};
      bool overView(TileId t) {
        for (var up = 0; up <= t.z; up++) {
          if (wantedKeys.contains(tileKey(t.z - up, t.x >> up, t.y >> up))) {
            return true;
          }
        }
        return false;
      }

      final now = _clock.elapsedMilliseconds;
      for (final MapEntry(key: job, value: id) in _inflight.entries) {
        if (still.contains(id) || _cancelling.contains(job)) {
          _unwanted.remove(job);
          continue;
        }
        final grace = overView(id) ? _overViewMs : _leftMs;
        if (now - (_unwanted[job] ??= now) < grace) continue;
        _unwanted.remove(job);
        _cancelling.add(job);
        _jobWorker[job]?.link.send(CancelTile(job).toWire());
      }
    }
    _dispatch();
  }

  /// Asks for the buildings of [ids], tiles that came without them, unless
  /// they are on their way.
  void wantBuildings(Iterable<TileId> ids) {
    if (_closed) return;
    final coming = _raising.values.toSet();
    for (final id in ids) {
      if (coming.contains(id)) continue;
      var free = _heldBy[_dataKey(id)];
      if (free == null || !_workers.contains(free)) {
        free = null;
        for (final w in _workers) {
          if (free == null || w.busy < free.busy) free = w;
        }
      }
      if (free == null || free.busy >= 2 * _perWorker) continue;
      final job = _nextJob++;
      _raising[job] = id;
      free.busy++;
      free.link.send(
        BuildTile(
          job,
          id,
          maxZoom: maxZoom,
          parts: TileParts.buildings,
        ).toWire(),
      );
    }
  }

  /// The data tile [id] is built from: past the deepest zoom, pieces of one
  /// tile share its download.
  int _dataKey(TileId id) {
    final d = math.max(0, id.z - maxZoom);
    return tileKey(id.z - d, id.x >> d, id.y >> d);
  }

  /// Where the tiles of the address this pool is using are kept.
  TileStore? _store;

  /// Whether the server has confirmed [_template] in this run. Until it has,
  /// only tiles already on disk are loaded: the address changes with every
  /// tile set the server publishes, and one remembered from an earlier run
  /// may no longer answer.
  bool _confirmed = false;
  final Set<TileId> _notOnDisk = {};

  /// Where the tile address [tileJsonUrl] last answered is kept.
  String? _templateFile(String tileJsonUrl) => config.cacheDirectory == null
      ? null
      : '${config.cacheDirectory}/source-${cacheKey(tileJsonUrl)}.txt';

  /// Starts the source. One that fails closes the workers it spawned and
  /// starts again after a rest.
  Future<void> _start() async {
    try {
      final def = _def;
      final tileJsonUrl = def is TiledSource ? def.tileJsonUrl : null;
      final direct = switch (def) {
        GeoJsonSource() => 'geojson',
        TiledSource(:final tiles?) => tiles,
        TiledSource() when PmTiles.handles(tileJsonUrl) => tileJsonUrl,
        TiledSource() => null,
      };
      if (direct != null) {
        await _startOn(direct);
      } else if (tileJsonUrl != null) {
        await _startFromTileJson(tileJsonUrl);
      } else {
        throw StateError('The source ${def.name} has no tiles');
      }
      startError = null;
    } catch (e) {
      startError = e;
      _closeWorkers();
      if (_closed) return;
      _retry.later(() => _starting = _start());
      onStartFailed?.call(e);
    }
  }

  /// Starts on the tile address [direct] the style gives.
  Future<void> _startOn(String direct) async {
    if (PmTiles.handles(direct) && _def.maxZoom == null) {
      await _startFromArchive(direct);
    }
    if (_closed) return;
    _use(direct);
    final read = switch (_def) {
      GeoJsonSource(data: String _) => _dataRead = Completer<Object?>(),
      _ => null,
    };
    await _spawnWorkers(direct);
    if (_closed) return;
    if (await read?.future case final failure?) throw failure;
    _confirmed = true;
    _notOnDisk.clear();
    _dispatch();
  }

  /// Completes once the worker has read the GeoJSON at the source's
  /// address, with why it could not if it failed.
  Completer<Object?>? _dataRead;

  void _readEnded(Object? failure) {
    _dataRead?.complete(failure);
    _dataRead = null;
  }

  /// Takes the deepest zoom of the archive at [address] from the last run,
  /// so tiles on disk show without the network, and reads it again from
  /// the archive meanwhile. The first run waits for the archive.
  Future<void> _startFromArchive(String address) async {
    final archive = PmTiles(
      address,
      userAgent: config.userAgent,
      headers: config.headers,
    );
    _stopAsking = archive.close;
    final file = archive.local ? null : _templateFile(address);
    final remembered = file != null && fileExists(file)
        ? int.tryParse(utf8.decode(await readFile(file)))
        : switch (await PmTiles.keptHead(config.cacheDirectory, address)) {
            final head? => PmTiles.maxZoomIn(head),
            null => null,
          };
    Future<void> read() async {
      try {
        final deepest = await archive.maxZoom;
        if (_closed) return;
        maxZoom = deepest;
        if (file != null && deepest != remembered) {
          await writeFile(file, utf8.encode('$deepest')).catchError((_) {});
        }
      } finally {
        _stopAsking = null;
        archive.close();
      }
    }

    if (remembered == null) return read();
    maxZoom = remembered;
    unawaited(
      read().catchError((Object e) {
        if (!_closed) onStartFailed?.call(e);
      }),
    );
  }

  /// Starts on the address the TileJSON at [tileJsonUrl] gave last run, so
  /// tiles on disk show without waiting for the network, and asks the
  /// server for the current one meanwhile.
  Future<void> _startFromTileJson(String tileJsonUrl) async {
    final file = _templateFile(tileJsonUrl);
    String? remembered;
    if (file != null && fileExists(file)) {
      final saved = utf8.decode(await readFile(file)).split('\n');
      remembered = saved.first;
      if (saved.length > 1) maxZoom = int.tryParse(saved[1]) ?? maxZoom;
      if (saved.length > 2 && saved[2].isNotEmpty) attribution = saved[2];
    } else if (await _keptTileJson(tileJsonUrl) case final kept?) {
      remembered = kept.template;
      maxZoom = kept.maxZoom ?? maxZoom;
      attribution = kept.attribution;
    }
    // The workers start while the TileJSON is asked for, and are told
    // the address once it is known.
    final spawned = _spawnWorkers(remembered ?? '');
    final fetched = _fetchTemplate(tileJsonUrl);
    // Still awaited below; this keeps an early failure from going uncaught.
    fetched.ignore();
    await spawned;
    if (_closed) return;
    if (remembered != null) {
      _use(remembered);
      _dispatch();
    }

    String? current;
    try {
      current = await fetched;
    } catch (e) {
      if (remembered == null) rethrow;
      if (!_closed) onStartFailed?.call(e);
    }
    if (_closed) return;
    if (current != null && current != remembered) {
      _stale.addAll(_inflight.keys);
      for (final w in _workers) {
        w.link.send(UseTemplate(current).toWire());
      }
      _use(current);
      final directory = config.cacheDirectory;
      if (remembered != null && directory != null) {
        final stale = TileStore.vectorFolder(remembered);
        unawaited(deleteCached(directory, (name) => name == stale));
      }
    }
    _confirmed = true;
    _notOnDisk.clear();
    _dispatch();
  }

  /// The TileJSON a downloaded region holds, or null.
  Future<TileJson?> _keptTileJson(String url) async {
    final directory = config.cacheDirectory;
    if (directory == null) return null;
    final file = RegionFiles(directory).file(url);
    if (!fileExists(file)) return null;
    try {
      return parseTileJson(url, utf8.decode(await readFile(file)));
    } on FormatException {
      return null;
    }
  }

  void _use(String template) {
    _store?.close();
    _store = switch (_def) {
      GeoJsonSource() => null,
      final TiledSource def => TileStore.vector(
        template,
        cover: def.cover,
        config: config,
        perHost: 6,
        source: def.address,
      ),
    };
  }

  Future<void> _spawnWorkers(String template) async {
    final workers = await Future.wait([
      for (var i = 0; i < (_def is GeoJsonSource ? 1 : config.workers); i++)
        _spawnWorker(i, template),
    ]);
    if (_closed) {
      for (final w in workers) {
        w.close();
      }
      return;
    }
    _workers.addAll(workers);
  }

  Future<_Worker> _spawnWorker(int index, String template) async {
    final worker = _Worker();
    final gpu = _gpu;
    worker.link = await startWorker(
      tileWorkerMain,
      WorkerSetup(
        template: template,
        config: config,
        style: style,
        nameKeys: nameKeys,
        zoomOffset: sheet.zoomOffset,
        source: source,
        fonts: fonts,
        families: families,
        gpu: gpu,
      ).toWire(),
      (message) {
        switch (WorkerReply.fromWire(message! as List<Object?>)) {
          case final TileOutcome outcome:
            _onResult(worker, outcome);
          case FetchWanted(:final url):
            _sendFetched(worker, url);
          case TileKept(:final bytes):
            DiskCache.of(config)?.grew(bytes);
          case DataRead(:final failure):
            _readEnded(failure);
          case TileRelabeled(:final tile, :final labels):
            if (!_closed) onRelabeled?.call(tile, labels);
          case final reply:
            _queries.remove(reply.job)?.complete(reply);
        }
      },
      script: script,
      debugName: 'vmap-tiles-$source-$index',
    );
    if (_states.isNotEmpty) _sendStates(worker);
    if (gpu != _gpu) worker.link.send(const BuildForCanvas().toWire());
    return worker;
  }

  Future<void> _sendFetched(_Worker worker, String url) async {
    Uint8List? bytes;
    try {
      bytes = await shared(url);
    } catch (_) {}
    if (!_closed) worker.link.send(Fetched(url, bytes).toWire());
  }

  /// Closes the connection the source's TileJSON or archive is read with,
  /// while it is.
  void Function()? _stopAsking;

  Future<String> _fetchTemplate(String tileJsonUrl) async {
    final client = Net(userAgent: config.userAgent);
    _stopAsking = client.close;
    try {
      final (:template, maxZoom: deepest, attribution: credit) =
          await readTileJson(client, tileJsonUrl, config.headers);
      if (deepest != null) maxZoom = deepest;
      if (credit != null) attribution = credit;
      final file = _templateFile(tileJsonUrl);
      if (file != null) {
        await writeFile(
          file,
          utf8.encode('$template\n$maxZoom\n${attribution ?? ''}'),
        );
      }
      return template;
    } finally {
      _stopAsking = null;
      client.close();
    }
  }

  /// Fetches tile [id] into the cache directory unless it is there already,
  /// and returns whether it had to. A source with nothing to keep (data
  /// held by the style, an archive on this device) answers false.
  Future<bool> keep(TileId id) async {
    if (_def is GeoJsonSource) return false;
    await _starting;
    if (startError case final error?) throw error;
    final store = _store;
    if (store == null) return false;
    final d = math.max(0, id.z - maxZoom);
    return store.keep(id.z - d, id.x >> d, id.y >> d);
  }

  bool _onDisk(TileId id) {
    if (_notOnDisk.contains(id)) return false;
    final d = math.max(0, id.z - maxZoom);
    final found = _store?.onDisk(id.z - d, id.x >> d, id.y >> d) ?? false;
    if (!found) _notOnDisk.add(id);
    return found;
  }

  /// Until the first view's tiles are here, which the workers may have
  /// begun, each its own, before the map asked.
  bool _ahead = true;

  void _dispatch() {
    if (_workers.isEmpty || _closed) return;
    final loadingFrom = <int, _Worker>{
      for (final MapEntry(key: job, value: id) in _inflight.entries)
        _dataKey(id): ?_jobWorker[job],
    };
    final room = _workers.length * _perWorker ~/ 2;
    for (final (rank, id) in _wanted.indexed) {
      if (_inflightIds.contains(id)) continue;
      if (!_confirmed && !_onDisk(id)) continue;
      final later = rank >= _urgent;
      if (later && _later.length >= room) break;
      final key = _dataKey(id);
      // A tile whose data another job is downloading goes to that job's
      // worker, which shares the download, and costs no bandwidth.
      var free = loadingFrom[key];
      if (free != null && free.busy >= 2 * _perWorker) continue;
      if (free == null && _ahead && _workers.every((w) => w.link.ahead)) {
        free = _workers[aheadOwner(id, maxZoom, _workers.length)];
      }
      if (free == null) {
        for (final w in _workers) {
          if (w.busy < _perWorker && (free == null || w.busy < free.busy)) {
            free = w;
          }
        }
        if (free == null) continue;
      }
      final job = _nextJob++;
      _inflight[job] = id;
      if (later) _later.add(job);
      _askedAt[job] = _clock.elapsedMilliseconds;
      _jobWorker[job] = free;
      _inflightIds.add(id);
      loadingFrom[key] = free;
      traceInstant('vmap.tile.asked', () => {'id': '${id.z}/${id.x}/${id.y}'});
      free.busy++;
      if (_heldBy.length > 256) _heldBy.clear();
      _heldBy[key] = free;
      free.link.send(
        BuildTile(
          job,
          id,
          maxZoom: maxZoom,
          parts: standing ? TileParts.whole : TileParts.ground,
        ).toWire(),
      );
    }
  }

  List<(Object?, Map<String, Object?>)> _states = const [];

  /// Jobs started before the states changed, whose tiles are dropped.
  final Set<int> _stale = {};

  /// Builds tiles with the state the app gave each feature from now on;
  /// tiles being built already are built again.
  void useStates(List<(Object?, Map<String, Object?>)> states) {
    _states = states;
    for (final w in _workers) {
      _sendStates(w);
    }
    _stale
      ..addAll(_inflight.keys)
      ..addAll(_raising.keys);
  }

  /// Builds tiles for the canvas from now on; tiles being built already are
  /// built again.
  void buildForCanvas() {
    if (!_gpu) return;
    _gpu = false;
    for (final w in _workers) {
      w.link.send(const BuildForCanvas().toWire());
    }
    _stale.addAll(_inflight.keys);
  }

  void _sendStates(_Worker worker) =>
      worker.link.send(UseStates(_nextJob++, _states).toWire());

  void _onResult(_Worker worker, TileOutcome outcome) {
    worker.busy--;
    final job = outcome.job;
    if (_raising.remove(job) case final id?) {
      if (_closed) return;
      if (!_stale.remove(job)) {
        switch (outcome) {
          case TileBuilt(:final tile):
            onBuildings?.call(id, tile);
          case TileNotBuilt(:final failure):
            onFailed(id, failure);
        }
      }
      _dispatch();
      return;
    }
    final id = _inflight.remove(job);
    final askedAt = _askedAt.remove(job);
    _later.remove(job);
    _jobWorker.remove(job);
    _unwanted.remove(job);
    final calledOff = _cancelling.remove(job);
    if (id == null || _closed) return;
    _inflightIds.remove(id);
    if (_stale.remove(job) || (calledOff && outcome is TileNotBuilt)) {
      _dispatch();
      return;
    }
    final rank = _wanted.indexOf(id);
    if (rank >= 0) {
      _wanted = [..._wanted]..removeAt(rank);
      if (rank < _urgent) _urgent--;
    }
    switch (outcome) {
      case TileNotBuilt(:final failure):
        onFailed(id, failure);
      case TileBuilt(:final tile):
        if (askedAt != null) {
          final took = _clock.elapsedMilliseconds - askedAt;
          _latencyMs = math.max(took.toDouble(), _latencyMs * 0.9);
        }
        final started = _clock.elapsedMicroseconds;
        onLoaded(id, tile);
        if (_inflight.isEmpty) _ahead = false;
        final spent = _clock.elapsedMicroseconds - started;
        if (spent > _maxUnpackMicros) _maxUnpackMicros = spent;
    }
    _dispatch();
  }

  final Map<int, Completer<WorkerReply?>> _queries = {};

  /// The features of tile [id] within [radius] tile units of ([x], [y])
  /// that the style draws at [styleZoom], or with a [box] of half a width
  /// and half a height, those touching the box of that size around it.
  Future<List<TileHit>> query(
    TileId id,
    double x,
    double y,
    double radius,
    double styleZoom, {
    (double, double)? box,
  }) async => switch (await _ask(
    (job) => FindInTile(
      job,
      id,
      x: x,
      y: y,
      radius: radius,
      styleZoom: styleZoom,
      box: box,
    ),
  )) {
    FeaturesFound(:final hits) => hits,
    _ => const [],
  };

  /// The zoom at which cluster [id] of a clustered GeoJSON source comes
  /// apart, or null when there is no such cluster.
  Future<int?> clusterZoom(int id) async => switch (await _ask(
    (job) => AskCluster(job, ClusterQuestion.zoom, clusterId: id),
  )) {
    ClusterZoom(:final zoom) => zoom,
    _ => null,
  };

  /// What cluster [id] comes apart into, or the points of the data in it.
  Future<List<ClusterMember>> clusterMembers(
    ClusterQuestion question,
    int id, {
    int limit = 0,
    int offset = 0,
  }) async => switch (await _ask(
    (job) =>
        AskCluster(job, question, clusterId: id, limit: limit, offset: offset),
  )) {
    ClusterMembers(:final members) => members,
    _ => const [],
  };

  Future<WorkerReply?> _ask(WorkerRequest Function(int job) question) async {
    await _starting;
    if (_workers.isEmpty || _closed) return null;
    final job = _nextJob++;
    final done = _queries[job] = Completer();
    _workers.first.link.send(question(job).toWire());
    return done.future.timeout(
      const Duration(seconds: 10),
      onTimeout: () {
        _queries.remove(job);
        return null;
      },
    );
  }

  void close() {
    _closed = true;
    _retry.stop();
    _stopAsking?.call();
    _readEnded(null);
    _store?.close();
    for (final q in _queries.values) {
      q.complete(null);
    }
    _queries.clear();
    _closeWorkers();
  }

  void _closeWorkers() {
    _heldBy.clear();
    _raising.clear();
    for (final w in _workers) {
      w.close();
    }
    _workers.clear();
  }
}

class _Worker {
  late final Worker link;
  int busy = 0;

  void close() => link.close();
}

/// What a tile worker runs: it builds the tiles it is asked for and answers
/// lookups in them.
Future<void> tileWorkerMain(
  List<Object?> init,
  void Function(Object? message) send,
  Stream<Object?> inbox,
) async {
  final setup = WorkerSetup.fromWire(init);
  final client = Net(
    userAgent: setup.config.userAgent,
    perHost: 4,
    directory: setup.config.cacheDirectory,
  );
  final sheet = StyleSheet.compile(
    setup.style,
    nameKeys: setup.nameKeys,
    zoomOffset: setup.zoomOffset,
  );
  final source = setup.source;
  final def = sheet.sources[source];
  final raises = sheet.buildingSources.contains(source);
  final fonts = setup.fonts;
  final glyphs = sheet.glyphs;
  // Without fonts the labels are drawn from the style's glyph ranges, and
  // names along lines are measured with them, as MapLibre measures them.
  final asked = <String, Completer<Uint8List?>>{};
  Future<Uint8List?> fromPage(String url) {
    final waiting = asked[url];
    if (waiting != null) return waiting.future;
    final made = asked[url] = Completer<Uint8List?>();
    send(FetchWanted(url).toWire());
    return made.future;
  }

  final ranges = fonts == null && glyphs != null
      ? GlyphRanges(
          glyphs,
          onLoaded: (_, _) {},
          userAgent: setup.config.userAgent,
          headers: setup.config.headers,
          fetch: fromPage,
        )
      : null;
  ranges?.prefetch(sheet);
  final builder = TileBuilder(
    sheet,
    source: source,
    fonts: fonts == null ? null : GlyphFonts(fonts, families: setup.families),
    gpu: setup.gpu,
    ranges: ranges,
  );
  void answer(WorkerReply reply) => send(reply.toWire());
  // Icons along a line are spaced by their size, read once from the
  // style's sprite indexes before the first tile is built.
  final iconSizes = sheet.spriteSheets.isEmpty
      ? null
      : spriteSizes(
          sheet.spriteSheets,
          fromPage,
        ).then((sizes) => builder.iconSizes = sizes);

  Future<GeoJsonTiles>? geoJson;
  TileStore? store;
  if (def is GeoJsonSource) {
    final data = def.data;
    GeoJsonTiles tiles(Object? json) => GeoJsonTiles(
      json,
      cluster: def.cluster,
      promoteId: def.idKey(''),
      generateId: def.generateId,
      filter: def.filter,
      buffer: def.buffer,
    );
    geoJson = () async {
      if (data is! String) return tiles(data);
      try {
        final reply = await client.get(data, setup.config.headers);
        final json = jsonDecode(utf8.decode(reply.okBody(data)));
        if (json is! Map) throw FormatException('Not GeoJSON at $data');
        final read = tiles(json);
        answer(const DataRead(null));
        return read;
      } catch (e) {
        // The pool closes this worker and starts another after a rest.
        answer(DataRead(e));
        return GeoJsonTiles(null);
      }
    }();
  }

  /// The bytes of the tiles built last, which a lookup reads again.
  final recent = <int, Uint8List>{};
  final storeReady = Completer<void>();
  void useTemplate(String template) {
    if (def is! TiledSource || store?.template == template) return;
    store?.close();
    store = TileStore.vector(
      template,
      cover: def.cover,
      config: setup.config,
      source: def.address,
      grew: (bytes) => answer(TileKept(bytes)),
    );
    recent.clear();
    if (!storeReady.isCompleted) storeReady.complete();
  }

  if (setup.template.isNotEmpty) useTemplate(setup.template);

  // A download shared by every job building from the same data tile,
  // aborted once all of them are called off.
  final loading =
      <int, ({Future<Uint8List> bytes, Cancel cancel, Set<int> jobs})>{};
  final building = <int>{}, cancelled = <int>{};

  Future<Uint8List> fetch(TileId id, int? job, {bool fresh = false}) async {
    final key = tileKey(id.z, id.x, id.y);
    final kept = fresh ? null : recent.remove(key);
    if (kept != null) {
      recent[key] = kept;
      return kept;
    }
    var load = loading[key];
    if (load == null) {
      final cancel = Cancel();
      final bytes = () async {
        if (store == null) await storeReady.future;
        final bytes =
            await store!.read(id.z, id.x, id.y, cancel: cancel, fresh: fresh) ??
            Uint8List(0);
        recent[key] = bytes;
        if (recent.length > 24) recent.remove(recent.keys.first);
        return bytes;
      }();
      load = loading[key] = (bytes: bytes, cancel: cancel, jobs: {});
      unawaited(
        bytes.then<void>((_) {}, onError: (_) {}).whenComplete(() {
          if (identical(loading[key]?.bytes, bytes)) loading.remove(key);
        }),
      );
    }
    load.jobs.add(job ?? -1);
    return load.bytes;
  }

  void cancelJob(int job) {
    if (!building.contains(job)) return;
    cancelled.add(job);
    for (final load in loading.values) {
      if (load.jobs.remove(job) && load.jobs.isEmpty) load.cancel.cancel();
    }
  }

  // The source's deepest zoom, as the pool last told it.
  var dataMaxZoom = def.maxZoom ?? def.defaultMaxZoom;

  Future<Iterable<TileLayer>> layersOf(TileId id, [int? job]) async {
    if (geoJson != null) return (await geoJson).tile(id.z, id.x, id.y);
    if (id.z > dataMaxZoom) {
      final d = id.z - dataMaxZoom;
      final from = TileId(dataMaxZoom, id.x >> d, id.y >> d);
      return sliceLayers(await layersOf(from, job), from, id);
    }
    Iterable<TileLayer>? decoded(Uint8List bytes) {
      if (job != null && cancelled.contains(job)) throw const Cancelled();
      if (bytes.isEmpty) return const <TileLayer>[];
      try {
        return def is TiledSource && def.mlt
            ? decodeMltTile(bytes)
            : MvtTile.decode(bytes).layers.values;
      } on FormatException {
        return null;
      } on RangeError {
        return null;
      }
    }

    return readReadable(
      read: (fresh) => fetch(id, job, fresh: fresh),
      make: decoded,
      forget: () async {
        recent.remove(tileKey(id.z, id.x, id.y));
        await store?.forget(id.z, id.x, id.y);
      },
    );
  }

  var turn = Future<void>.value();

  Future<WorkerReply?> reply(WorkerRequest request) async {
    switch (request) {
      case UseStates(:final states):
        builder.states = {for (final (id, state) in states) id: state};
        return null;
      case BuildForCanvas():
        builder.gpu = false;
        return null;
      case UseTemplate(:final template):
        useTemplate(template);
        return null;
      case CancelTile(:final job):
        cancelJob(job);
        return null;
      case Fetched(:final url, :final bytes):
        final waiting = asked[url];
        if (waiting != null && !waiting.isCompleted) waiting.complete(bytes);
        return null;
      case BuildTile(:final job, :final tile, :final maxZoom, :final parts):
        dataMaxZoom = maxZoom;
        building.add(job);
        try {
          final fetched = traceNow;
          final layers = await layersOf(tile, job);
          traceInstant(
            'vmap.tile.fetched',
            () => {
              'id': '${tile.z}/${tile.x}/${tile.y}',
              'ms': '${(traceNow - fetched) ~/ 1000}',
            },
          );
          final building = traceNow;
          BuiltTile build(TileParts parts) =>
              builder.buildLayers(
                layers,
                tile.z,
                x: tile.x,
                y: tile.y,
                maxZoom: geoJson == null
                    ? math.max(maxZoom, splitZoom)
                    : maxZoom,
                over: tile.over,
                parts: parts,
              )..keyLabels(
                tile.z,
                tile.x,
                tile.y,
                grid: geoJson == null ? 1024 : 1 << 24,
              );
          if (iconSizes != null) await iconSizes;
          // One build a turn, so glyph ranges that arrived meanwhile are
          // taken in before the next.
          await (turn = turn.then((_) => Future.delayed(Duration.zero)));
          var built = layers.isEmpty
              ? BuiltTile(const [], const [])
              : build(parts);
          if (layers.isNotEmpty && builder.missedGlyphs && ranges != null) {
            // The ranges some names were measured without are on their way:
            // the tile goes now without names, and its names follow once
            // the ranges land, measured where MapLibre puts them.
            unawaited(() async {
              for (var i = 0; i < 300 && ranges.pending > 0; i++) {
                await Future<void>.delayed(const Duration(milliseconds: 10));
              }
              final labelled = build(TileParts.labels);
              answer(TileRelabeled(tile, BuiltTile(const [], labelled.labels)));
            }());
            built = BuiltTile(
              built.meshes,
              const [],
              built.extrusions,
              built.gpu,
            )..labelsFollow = true;
          }
          traceInstant(
            'vmap.tile.built',
            () => {
              'id': '${tile.z}/${tile.x}/${tile.y}',
              'ms': '${(traceNow - building) ~/ 1000}',
            },
          );
          built.lacksBuildings = parts == TileParts.ground && raises;
          return TileBuilt(job, built);
        } on Cancelled {
          return TileNotBuilt(
            job,
            const TileFailure('cancelled', corrupt: false),
          );
        } catch (e) {
          return TileNotBuilt(
            job,
            TileFailure('$e', corrupt: e is FormatException),
          );
        } finally {
          building.remove(job);
          cancelled.remove(job);
        }
      case final FindInTile find:
        try {
          return FeaturesFound(
            find.job,
            queryTile(
              await layersOf(find.tile),
              sheet,
              source,
              find.x,
              find.y,
              find.radius,
              find.styleZoom,
              box: find.box,
            ),
          );
        } catch (_) {
          return FeaturesFound(find.job, const []);
        }
      case final AskCluster ask:
        final id = ask.clusterId;
        try {
          final clusters = geoJson == null ? null : (await geoJson).clusters;
          return switch (ask.question) {
            ClusterQuestion.zoom => ClusterZoom(
              ask.job,
              clusters?.expansionZoom(id),
            ),
            ClusterQuestion.children => ClusterMembers(
              ask.job,
              _members(clusters?.children(id)),
            ),
            ClusterQuestion.leaves => ClusterMembers(
              ask.job,
              _members(
                clusters?.leaves(id, limit: ask.limit, offset: ask.offset),
              ),
            ),
          };
        } catch (_) {
          return ask.question == ClusterQuestion.zoom
              ? ClusterZoom(ask.job, null)
              : ClusterMembers(ask.job, const []);
        }
    }
  }

  await for (final message in inbox) {
    unawaited(
      reply(WorkerRequest.fromWire(message! as List<Object?>)).then((r) {
        if (r != null) answer(r);
      }),
    );
  }
}

List<ClusterMember> _members(List<ClusterPoint>? points) => [
  for (final p in points ?? const <ClusterPoint>[])
    ClusterMember(p.x, p.y, p.props),
];
