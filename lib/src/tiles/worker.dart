import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'ahead.dart' show aheadOwner;
import 'disk_cache.dart';
import 'pmtiles.dart';
import 'protocol.dart';
import '../options.dart';
import 'tile_id.dart';
import 'tile_slice.dart';
import '../style/style_model.dart';
import 'built_tile.dart';
import 'tile_store.dart';
import 'tile_workers.dart';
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
    TileWorkers? workers,
    String? script,
    FetchBytes? shared,
    this.fonts,
    this.families,
    this._gpu = false,
    Duration Function(int failures) rest = restAfter,
  }) : _host =
           workers ??
           TileWorkers(config.workers, shared: shared!, script: script),
       _ownsHost = workers == null,
       _retry = RetryTimer(rest: rest),
       maxZoom =
           sheet.sources[source].maxZoom ??
           sheet.sources[source].defaultMaxZoom {
    _starting = _start();
  }

  final VmapNetworkOptions config;

  /// The workers it builds its tiles on, shared with the other sources of a
  /// map; its own when none are given.
  final TileWorkers _host;
  final bool _ownsHost;

  /// The fonts the workers shape labels with, or null, and their families.
  final List<Uint8List>? fonts;
  final List<String>? families;

  /// Whether the workers build tiles for the GPU renderer, not the canvas.
  bool get gpu => _gpu;
  bool _gpu;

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

  /// Told each time the source could not start, or the server refused to say
  /// whether what it remembers of the last run still holds.
  final void Function(Object error)? onStartFailed;

  static const int _perWorker = 6;

  final List<TileSession> _workers = [];
  final Map<int, TileId> _inflight = {};
  final Map<int, TileSession> _jobWorker = {};

  /// Whether tiles asked for from now on are built with their buildings.
  bool standing = true;

  /// Jobs building the buildings of a tile alone.
  final Map<int, TileId> _raising = {};

  /// The worker that built each tile's data last and may still hold it.
  final Map<int, TileSession> _heldBy = {};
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

  /// The tiles wanted before all others, until each is here.
  Set<TileId> _first = {};

  /// A network that takes longer than this for a tile is slow: tiles asked
  /// for together then arrive together, late. Beside the first ones only
  /// [_besideFirst] others are asked for.
  static const _slowMs = 400, _besideFirst = 2;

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

  /// Whether a worker has not begun to read what it was sent.
  bool get starting => _workers.any((w) => w.starting);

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

  /// Whether any tile wanted has yet to come.
  bool get awaits => _wanted.isNotEmpty;

  /// Tiles to load, most urgent first: [now] are needed now, and [later]
  /// take no more than half the places a worker has, so one needed now
  /// never waits behind them all. Replaces the tiles wanted before. Tiles
  /// being loaded that stay out of both are called off, as MapLibre aborts
  /// the tiles it no longer keeps, so the view's own tiles get the
  /// connection. The [first] go before them all, and while they are on
  /// their way over a slow network few others share it with them.
  void want(
    List<TileId> now, {
    List<TileId> later = const [],
    List<TileId> first = const [],
  }) {
    final ids = [...first, ...now, ...later];
    _first = {...first};
    _wanted = ids;
    _urgent = first.length + now.length;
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
        _jobWorker[job]?.send(CancelTile(job));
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
          if (free == null || w.load < free.load) free = w;
        }
      }
      if (free == null || free.busy >= 2 * _perWorker) continue;
      final job = _nextJob++;
      _raising[job] = id;
      free.busy++;
      free.send(
        BuildTile(job, id, maxZoom: maxZoom, parts: TileParts.buildings),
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

  /// Starts the source, and again after a rest when that fails.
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
      _startFailed(e);
    }
  }

  void _startFailed(Object error) {
    startError = error;
    _closeWorkers();
    if (_closed) return;
    _retry.later(() => _starting = _start());
    onStartFailed?.call(error);
  }

  /// Starts the source again once a worker of its own has died.
  Future<void> _onDied(TileSession worker, Object error) async {
    if (_closed || !_workers.contains(worker)) return;
    _closeWorkers();
    _readEnded(error);
    await _starting;
    if (!_closed && startError == null) _startFailed(error);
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
        if (!_closed && e is HttpFailure) onStartFailed?.call(e);
      }),
    );
  }

  /// Starts on the address the TileJSON at [tileJsonUrl] gave last run, so
  /// tiles on disk show without waiting for the network, and asks the
  /// server for the current one meanwhile.
  Future<void> _startFromTileJson(String tileJsonUrl) async {
    final file = _templateFile(tileJsonUrl);
    TileJson? remembered;
    if (file != null && fileExists(file)) {
      final saved = utf8.decode(await readFile(file)).split('\n');
      remembered = (
        template: saved.first,
        maxZoom: int.tryParse(saved.elementAtOrNull(1) ?? ''),
        attribution: switch (saved.elementAtOrNull(2)) {
          null || '' => null,
          final credit => credit,
        },
        cover: _savedCover(saved.elementAtOrNull(3)),
      );
    } else {
      remembered = await _keptTileJson(tileJsonUrl);
    }
    if (remembered != null) _take(remembered);
    // The workers start while the TileJSON is asked for, and are told
    // the address once it is known.
    final spawned = _spawnWorkers(
      remembered?.template ?? '',
      remembered?.cover ?? const TileCover(),
    );
    final fetched = _fetchTileJson(tileJsonUrl);
    // Still awaited below; this keeps an early failure from going uncaught.
    fetched.ignore();
    await spawned;
    if (_closed) return;
    if (remembered != null) {
      _use(remembered.template, remembered.cover);
      _dispatch();
    }

    TileJson? current;
    try {
      current = await fetched;
    } catch (e) {
      if (remembered == null) rethrow;
      if (!_closed && e is HttpFailure) onStartFailed?.call(e);
    }
    if (_closed) return;
    if (current != null &&
        (current.template != remembered?.template ||
            current.cover.signature != remembered?.cover.signature)) {
      _stale.addAll(_inflight.keys);
      for (final w in _workers) {
        w.send(UseTemplate(current.template, current.cover));
      }
      _use(current.template, current.cover);
      final directory = config.cacheDirectory;
      if (remembered != null &&
          remembered.template != current.template &&
          directory != null) {
        final stale = TileStore.vectorFolder(remembered.template);
        unawaited(deleteCached(directory, (name) => name == stale));
      }
    }
    _confirmed = true;
    _notOnDisk.clear();
    _dispatch();
  }

  /// Takes what [read] says and the style leaves out.
  void _take(TileJson read) {
    maxZoom = _def.maxZoom ?? read.maxZoom ?? maxZoom;
    attribution = read.attribution ?? attribution;
  }

  static TileCover _savedCover(String? line) {
    try {
      return TileCover.fromWire(jsonDecode(line ?? '[]') as List);
    } catch (_) {
      return const TileCover();
    }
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

  void _use(String template, [TileCover told = const TileCover()]) {
    _store?.close();
    _store = switch (_def) {
      GeoJsonSource() => null,
      final TiledSource def => TileStore.vector(
        template,
        cover: def.cover.or(told),
        config: config,
        perHost: 6,
        source: def.address,
      ),
    };
  }

  Future<void> _spawnWorkers(
    String template, [
    TileCover cover = const TileCover(),
  ]) async {
    final data = switch (_def) {
      GeoJsonSource(:final data) => data,
      TiledSource() => null,
    };
    final workers = await Future.wait([
      if (_def is GeoJsonSource)
        _open(template, data: data)
      else
        for (var i = 0; i < _host.count; i++)
          _open(template, cover: cover, on: i),
    ]);
    final died = workers.map((w) => w.died).nonNulls.firstOrNull;
    if (_closed || died != null) {
      for (final w in workers) {
        w.close();
      }
      if (_closed) return;
      throw died!;
    }
    _workers.addAll(workers);
  }

  /// Has a worker build this source's tiles, the one numbered [on] or the
  /// least taken.
  Future<TileSession> _open(
    String template, {
    TileCover cover = const TileCover(),
    Object? data,
    int? on,
  }) async {
    final gpu = _gpu;
    final worker = await _host.open(
      WorkerSetup(
        template: template,
        config: config,
        look: _host.lookOf(
          style,
          nameKeys: nameKeys,
          zoomOffset: sheet.zoomOffset,
          fonts: fonts,
          families: families,
        ),
        source: source,
        data: data,
        gpu: gpu,
        cover: cover,
      ),
      _onReply,
      onDied: _onDied,
      on: on,
    );
    if (_states.isNotEmpty) _sendStates(worker);
    if (gpu != _gpu) worker.send(const BuildForCanvas());
    return worker;
  }

  void _onReply(TileSession worker, WorkerReply reply) {
    switch (reply) {
      case final TileOutcome outcome:
        _onResult(worker, outcome);
      case TileKept(:final bytes):
        DiskCache.of(config)?.grew(bytes);
      case DataRead(:final failure?) when _dataRead == null:
        if (!_closed) onStartFailed?.call(failure);
      case DataRead(:final failure):
        _readEnded(failure);
      case TileRelabeled(:final tile, :final labels):
        if (!_closed) onRelabeled?.call(tile, labels);
      default:
        _queries.remove(reply.job)?.complete(reply);
    }
  }

  /// Closes the connection the source's TileJSON or archive is read with,
  /// while it is.
  void Function()? _stopAsking;

  Future<TileJson> _fetchTileJson(String tileJsonUrl) async {
    final client = Net(userAgent: config.userAgent);
    _stopAsking = client.close;
    try {
      final read = await readTileJson(client, tileJsonUrl, config.headers);
      _take(read);
      final file = _templateFile(tileJsonUrl);
      if (file != null) {
        await writeFile(
          file,
          utf8.encode(
            [
              read.template,
              read.maxZoom ?? '',
              read.attribution ?? '',
              jsonEncode(read.cover.toWire()),
            ].join('\n'),
          ),
        );
      }
      return read;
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
    final loadingFrom = <int, TileSession>{
      for (final MapEntry(key: job, value: id) in _inflight.entries)
        _dataKey(id): ?_jobWorker[job],
    };
    final room = _workers.length * _perWorker ~/ 2;
    for (final (rank, id) in _wanted.indexed) {
      if (_inflightIds.contains(id)) continue;
      if (!_confirmed && !_onDisk(id)) continue;
      if (_first.isNotEmpty &&
          !_first.contains(id) &&
          _latencyMs > _slowMs &&
          _inflight.length >= _first.length + _besideFirst) {
        break;
      }
      final later = rank >= _urgent;
      if (later && _later.length >= room) break;
      final key = _dataKey(id);
      // A tile whose data another job is downloading goes to that job's
      // worker, which shares the download, and costs no bandwidth.
      var free = loadingFrom[key];
      if (free != null && free.busy >= 2 * _perWorker) continue;
      if (free == null && _ahead && _workers.every((w) => w.ahead)) {
        free = _workers[aheadOwner(id, maxZoom, _workers.length)];
      }
      if (free == null) {
        for (final w in _workers) {
          if (w.busy < _perWorker && (free == null || w.load < free.load)) {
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
      free.send(
        BuildTile(
          job,
          id,
          maxZoom: maxZoom,
          parts: standing ? TileParts.whole : TileParts.ground,
        ),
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
      w.send(const BuildForCanvas());
    }
    _stale.addAll(_inflight.keys);
  }

  void _sendStates(TileSession worker) =>
      worker.send(UseStates(_nextJob++, _states));

  void _onResult(TileSession worker, TileOutcome outcome) {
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
    _first.remove(id);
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
  /// [pixel] is as in [FindInTile.pixel].
  Future<List<TileHit>> query(
    TileId id,
    double x,
    double y,
    double radius,
    double styleZoom, {
    double pixel = 0,
    (double, double)? box,
  }) async => switch (await _ask(
    (job) => FindInTile(
      job,
      id,
      x: x,
      y: y,
      radius: radius,
      styleZoom: styleZoom,
      pixel: pixel,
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
    _workers.first.send(question(job));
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
    _closeWorkers();
    if (_ownsHost) _host.close();
  }

  void _closeWorkers() {
    for (final q in _queries.values) {
      q.complete(null);
    }
    for (final jobs in [
      _queries,
      _heldBy,
      _raising,
      _inflight,
      _jobWorker,
      _askedAt,
      _unwanted,
    ]) {
      jobs.clear();
    }
    for (final ids in [_inflightIds, _cancelling, _later, _stale]) {
      ids.clear();
    }
    for (final w in _workers) {
      w.close();
    }
    _workers.clear();
  }
}
