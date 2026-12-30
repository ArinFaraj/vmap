import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import '../options.dart';
import '../platform.dart';
import '../style/sprite_sizes.dart';
import '../style/style_model.dart';
import '../text/glyphs/glyph_layout.dart';
import '../text/glyphs/glyph_ranges.dart';
import '../trace.dart';
import 'built_tile.dart';
import 'cluster.dart';
import 'geojson.dart';
import 'mlt.dart';
import 'mvt.dart';
import 'protocol.dart';
import 'query.dart';
import 'tile_builder.dart';
import 'tile_id.dart';
import 'tile_slice.dart';
import 'tile_store.dart';
import 'turn.dart';

/// What a tile worker runs: it builds the tiles its sources are asked for
/// and answers lookups in them. [init] and every plain message are the
/// first source's; the others' carry their number, and a null one ends a
/// source.
Future<void> tileWorkerMain(
  List<Object?> init,
  void Function(Object? message) send,
  Stream<Object?> inbox,
) async {
  final shared = _Shared(send);
  final sessions = <int, _Session>{
    0: _Session(shared, WorkerSetup.fromWire(init), send),
  };
  await for (final message in inbox) {
    final wire = message! as List<Object?>;
    switch (wire) {
      case ['session', final int number, final List<Object?>? inner]:
        if (inner == null) {
          sessions.remove(number)?.close();
        } else if (sessions[number] case final session?) {
          session.take(WorkerRequest.fromWire(inner));
        } else {
          sessions[number] = _Session(
            shared,
            WorkerSetup.fromWire(inner),
            (reply) => send(['session', number, reply]),
          );
        }
      default:
        switch (WorkerRequest.fromWire(wire)) {
          case Fetched(:final url, :final bytes):
            shared.fetched(url, bytes);
          case final request:
            sessions[0]?.take(request);
        }
    }
  }
  for (final session in sessions.values) {
    session.close();
  }
}

/// What the sources on one worker have in common.
class _Shared {
  _Shared(this._send);

  final void Function(Object? message) _send;
  late _Look look;

  final Map<String, Completer<Uint8List?>> _asked = {};

  /// What is at [url], which the page fetches once for all workers.
  Future<Uint8List?> fromPage(String url) {
    final waiting = _asked[url];
    if (waiting != null) return waiting.future;
    final made = _asked[url] = Completer<Uint8List?>();
    _send(FetchWanted(url).toWire());
    return made.future;
  }

  void fetched(String url, Uint8List? bytes) =>
      _asked.remove(url)?.complete(bytes);

  Future<void> _turn = Future.value();

  /// Completes when the next tile may be built: one a turn, so messages
  /// that arrived meanwhile are taken in before the next.
  Future<void> turn() => _turn = _turn.then((_) => nextTurn());
}

/// A style as its sources share it.
class _Look {
  _Look(TileLook look, VmapNetworkOptions config, _Shared shared)
    : sheet = StyleSheet.compile(
        look.style,
        nameKeys: look.nameKeys,
        zoomOffset: look.zoomOffset,
      ),
      fonts = look.fonts == null
          ? null
          : GlyphFonts(look.fonts!, families: look.families) {
    // Icons along a line are spaced by their size, read once from the
    // style's sprite indexes before the first tile is built.
    if (sheet.spriteSheets.isNotEmpty) {
      iconSizes = spriteSizes(sheet.spriteSheets, shared.fromPage);
    }
    // Without fonts the labels are drawn from the style's glyph ranges, and
    // names along lines are measured with them, as MapLibre measures them.
    if (sheet.glyphs case final glyphs? when fonts == null) {
      ranges = GlyphRanges(
        glyphs,
        onLoaded: (_, _) {},
        userAgent: config.userAgent,
        headers: config.headers,
        fetch: shared.fromPage,
      )..prefetch(sheet);
    }
  }

  final StyleSheet sheet;
  final GlyphFonts? fonts;
  Future<Map<String, (double, double)>>? iconSizes;
  GlyphRanges? ranges;
}

/// One source on a worker.
class _Session {
  _Session(this._shared, WorkerSetup setup, this._send)
    : _config = setup.config,
      _source = setup.source,
      _gpu = setup.gpu {
    if (setup.look case final look?) {
      _shared.look = _Look(look, _config, _shared);
    }
    _look = _shared.look;
    _iconSizes = _look.iconSizes?.then((sizes) => _builder.iconSizes = sizes);
    if (_def case final GeoJsonSource def) {
      _geoJson = _readData(def, setup.data);
    }
    if (setup.template.isNotEmpty) {
      _useTemplate(setup.template, setup.cover);
    }
  }

  final _Shared _shared;
  final VmapNetworkOptions _config;
  final int _source;
  final bool _gpu;
  final void Function(Object? message) _send;
  late final _Look _look;
  late final Future<void>? _iconSizes;
  bool _closed = false;

  StyleSheet get _sheet => _look.sheet;
  late final VectorSource _def = _sheet.sources[_source];
  late final bool _raises = _sheet.buildingSources.contains(_source);
  late final Net _client = Net(
    userAgent: _config.userAgent,
    perHost: 4,
    directory: _config.cacheDirectory,
  );
  late final TileBuilder _builder = TileBuilder(
    _sheet,
    source: _source,
    fonts: _look.fonts,
    gpu: _gpu,
    ranges: _look.ranges,
  );

  void _answer(WorkerReply reply) {
    if (!_closed) _send(reply.toWire());
    if (reply is TileBuilt) reply.tile.sent();
  }

  void take(WorkerRequest request) => unawaited(
    _reply(request).then((r) {
      if (r != null) _answer(r);
    }),
  );

  /// Calls off what is under way for the source.
  void close() {
    _closed = true;
    for (final load in _loading.values) {
      load.cancel.cancel();
    }
    _store?.close();
    if (_def is GeoJsonSource) _client.close();
  }

  Future<GeoJsonTiles>? _geoJson;

  Future<GeoJsonTiles> _readData(GeoJsonSource def, Object? data) async {
    GeoJsonTiles tiles(Object? json) => GeoJsonTiles(
      json,
      cluster: def.cluster,
      promoteId: def.idKey(''),
      generateId: def.generateId,
      filter: def.filter,
      buffer: def.buffer,
      wideRings: _sheet.showsCuts(_source),
    );
    try {
      if (data is! String) return tiles(data);
      final reply = await _client.get(data, _config.headers);
      final json = jsonDecode(utf8.decode(reply.okBody(data)));
      if (json is! Map) throw FormatException('Not GeoJSON at $data');
      final read = tiles(json);
      _answer(const DataRead(null));
      return read;
    } catch (e) {
      // For data at an address, the pool opens another session after a rest.
      _answer(DataRead(e));
      return GeoJsonTiles(null);
    }
  }

  /// The bytes of the tiles built last, which a lookup reads again.
  final Map<int, Uint8List> _recent = {};
  final Completer<void> _storeReady = Completer();
  TileStore? _store;

  void _useTemplate(String template, TileCover told) {
    final def = _def;
    if (def is! TiledSource) return;
    final cover = def.cover.or(told);
    final store = _store;
    if (store != null &&
        store.template == template &&
        store.cover.signature == cover.signature) {
      return;
    }
    _store?.close();
    _store = TileStore.vector(
      template,
      cover: cover,
      config: _config,
      source: def.address,
      grew: (bytes) => _answer(TileKept(bytes)),
    );
    _recent.clear();
    _cutters.clear();
    if (!_storeReady.isCompleted) _storeReady.complete();
  }

  // A download shared by every job building from the same data tile,
  // aborted once all of them are called off. One that is being aborted fails,
  // so who asks after that starts another.
  final Map<int, ({Future<Uint8List> bytes, Cancel cancel, Set<int> jobs})>
  _loading = {};
  final Set<int> _building = {}, _cancelled = {};

  Future<Uint8List> _fetch(TileId id, int? job, {bool fresh = false}) async {
    final key = tileKey(id.z, id.x, id.y);
    final kept = fresh ? null : _recent.remove(key);
    if (kept != null) {
      _recent[key] = kept;
      return kept;
    }
    var load = _loading[key];
    if (load == null || load.cancel.cancelled) {
      final cancel = Cancel();
      final bytes = () async {
        if (_store == null) await _storeReady.future;
        final bytes =
            await _store!.read(
              id.z,
              id.x,
              id.y,
              cancel: cancel,
              fresh: fresh,
            ) ??
            Uint8List(0);
        _recent[key] = bytes;
        if (_recent.length > 24) _recent.remove(_recent.keys.first);
        return bytes;
      }();
      load = _loading[key] = (bytes: bytes, cancel: cancel, jobs: {});
      unawaited(
        bytes.then<void>((_) {}, onError: (_) {}).whenComplete(() {
          if (identical(_loading[key]?.bytes, bytes)) _loading.remove(key);
        }),
      );
    }
    load.jobs.add(job ?? -1);
    return load.bytes;
  }

  void _cancelJob(int job) {
    if (!_building.contains(job)) return;
    _cancelled.add(job);
    for (final load in _loading.values) {
      if (load.jobs.remove(job) && load.jobs.isEmpty) load.cancel.cancel();
    }
  }

  /// The tiles others are being cut from, while any are being built.
  final Map<int, TileCutter> _cutters = {};
  static const _mostCutters = 4;

  Future<List<TileLayer>> _cutTile(TileId from, TileId to, int? job) async {
    final key = tileKey(from.z, from.x, from.y);
    var kept = _cutters.remove(key);
    if (kept == null) {
      final layers = await _layersOf(from, job);
      kept = _cutters.remove(key) ?? TileCutter(layers, from);
    } else if (job != null && _cancelled.contains(job)) {
      throw const Cancelled();
    }
    if (_building.isNotEmpty) {
      _cutters[key] = kept;
      if (_cutters.length > _mostCutters) _cutters.remove(_cutters.keys.first);
    }
    return kept.cut(to);
  }

  // The source's deepest zoom, as the pool last told it.
  late int _dataMaxZoom = _def.maxZoom ?? _def.defaultMaxZoom;

  Future<Iterable<TileLayer>> _layersOf(TileId id, [int? job]) async {
    if (_geoJson case final data?) return (await data).tile(id.z, id.x, id.y);
    if (id.z > _dataMaxZoom) {
      final d = id.z - _dataMaxZoom;
      final from = TileId(_dataMaxZoom, id.x >> d, id.y >> d);
      return _cutTile(from, id, job);
    }
    final def = _def;
    Iterable<TileLayer>? decoded(Uint8List bytes) {
      if (job != null && _cancelled.contains(job)) throw const Cancelled();
      if (bytes.isEmpty) return const <TileLayer>[];
      try {
        return def is TiledSource && def.mlt
            ? decodeMltTile(bytes)
            : MvtTile.decode(bytes, wants: _builder.reads).layers.values;
      } on FormatException {
        return null;
      } on RangeError {
        return null;
      }
    }

    return readReadable(
      read: (fresh) => _fetch(id, job, fresh: fresh),
      make: decoded,
      forget: () async {
        _recent.remove(tileKey(id.z, id.x, id.y));
        await _store?.forget(id.z, id.x, id.y);
      },
    );
  }

  Future<WorkerReply?> _reply(WorkerRequest request) async {
    switch (request) {
      case UseStates(:final states):
        _builder.states = {for (final (id, state) in states) id: state};
        return null;
      case BuildForCanvas():
        _builder.gpu = false;
        return null;
      case UseTemplate(:final template, :final cover):
        _useTemplate(template, cover);
        return null;
      case CancelTile(:final job):
        _cancelJob(job);
        return null;
      case Fetched():
        return null;
      case BuildTile(:final job, :final tile, :final maxZoom, :final parts):
        _dataMaxZoom = maxZoom;
        _building.add(job);
        try {
          final fetched = traceNow;
          final layers = await _layersOf(tile, job);
          traceInstant(
            'vmap.tile.fetched',
            () => {
              'id': '${tile.z}/${tile.x}/${tile.y}',
              'ms': '${(traceNow - fetched) ~/ 1000}',
            },
          );
          final building = traceNow;
          BuiltTile build(TileParts parts) =>
              _builder.buildLayers(
                layers,
                tile.z,
                x: tile.x,
                y: tile.y,
                maxZoom: _geoJson == null
                    ? math.max(maxZoom, splitZoom)
                    : maxZoom,
                over: tile.over,
                parts: parts,
              )..keyLabels(
                tile.z,
                tile.x,
                tile.y,
                grid: _geoJson == null ? 1024 : 1 << 24,
              );
          if (_iconSizes != null) await _iconSizes;
          await _shared.turn();
          if (_closed) throw const Cancelled();
          final ranges = _look.ranges;
          var built = layers.isEmpty
              ? BuiltTile(const [], const [])
              : build(parts);
          if (layers.isNotEmpty && _builder.missedGlyphs && ranges != null) {
            // The ranges some names were measured without are on their way:
            // the tile goes now without names, and its names follow once
            // the ranges land, measured where MapLibre puts them.
            unawaited(() async {
              for (var i = 0; i < 300 && ranges.pending > 0 && !_closed; i++) {
                await Future<void>.delayed(const Duration(milliseconds: 10));
              }
              if (_closed) return;
              final labelled = build(TileParts.labels);
              _answer(
                TileRelabeled(tile, BuiltTile(const [], labelled.labels)),
              );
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
          built.lacksBuildings = parts == TileParts.ground && _raises;
          return TileBuilt(job, built);
        } on Cancelled {
          return TileNotBuilt(
            job,
            const TileFailure('cancelled', corrupt: false),
          );
        } catch (e) {
          return TileNotBuilt(
            job,
            TileFailure(
              '$e',
              corrupt: e is FormatException || e is Error,
              unanswered:
                  e is! FormatException && e is! Error && e is! HttpFailure,
            ),
          );
        } finally {
          _building.remove(job);
          if (_building.isEmpty) _cutters.clear();
          _cancelled.remove(job);
        }
      case final FindInTile find:
        try {
          return FeaturesFound(
            find.job,
            queryTile(
              await _layersOf(find.tile),
              _sheet,
              _source,
              find.x,
              find.y,
              find.radius,
              find.styleZoom,
              pixel: find.pixel,
              box: find.box,
            ),
          );
        } catch (_) {
          return FeaturesFound(find.job, const []);
        }
      case final AskCluster ask:
        final id = ask.clusterId;
        try {
          final clusters = (await _geoJson)?.clusters;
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
}

List<ClusterMember> _members(List<ClusterPoint>? points) => [
  for (final p in points ?? const <ClusterPoint>[])
    ClusterMember(p.x, p.y, p.props),
];
