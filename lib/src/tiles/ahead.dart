import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:latlong2/latlong.dart' show LatLng;

import '../camera/map_camera.dart';
import '../net/net.dart';
import '../options.dart';
import '../style/style_model.dart';
import 'protocol.dart';
import 'tile_id.dart';
import 'tile_slice.dart';
import 'tile_worker.dart';

/// Which of [workers] workers builds tile [id] before the page asks. Tiles
/// cut from one tile of data, which is as deep as [maxZoom], share it.
int aheadOwner(TileId id, int maxZoom, int workers) {
  final d = math.max(0, id.z - maxZoom);
  return ((id.x >> d) + (id.y >> d)) % workers;
}

/// Builds the first view's tiles in a worker the page's own script started,
/// while Flutter is still loading, and hands them over when the map asks.
///
/// It runs [tileWorkerMain] with a setup made from the style's address and
/// sends it jobs of its own, numbered below zero. Once the map's setup
/// arrives and is the same, the map's requests go to the same worker, and
/// one for a tile already built or being built is answered with that. The
/// map waits for none of this: a setup that comes before the style does is
/// refused after [patience], and one that comes before the address of the
/// tiles finds a worker with nothing begun.
class AheadTiles {
  AheadTiles(
    this._view,
    this._send, {
    this.patience = const Duration(milliseconds: 50),
  }) {
    _started = _start().catchError((_) => false);
    Timer(_wait, () {
      _coming.clear();
      _built.clear();
      _relabeled.clear();
    });
  }

  final Map<Object?, Object?> _view;
  final void Function(Object? message) _send;

  /// How long the map's setup waits for the style.
  final Duration patience;

  /// Whether a worker runs on the style, once it is here.
  late final Future<bool> _started;
  late final WorkerSetup _setup;
  final StreamController<Object?> _inbox = StreamController();
  final Net _net = Net();
  final Map<int, TileId> _jobs = {};
  final Map<TileId, List<Object?>> _built = {}, _relabeled = {};
  final Map<TileId, BuildTile> _asked = {};
  final Set<TileId> _coming = {}, _handed = {};
  final List<String> _fetched = [];
  String? _template;
  bool _adopted = false, _refused = false;

  /// How long a tile waits to be asked for before its memory is let go.
  static const _wait = Duration(minutes: 1);

  final Map<String, Completer<String>> _told = {};

  /// Takes [text] as what is at [url], which the page asked for itself.
  void tell(String url, String text) {
    final told = _told[url] ??= Completer();
    if (!told.isCompleted) told.complete(text);
  }

  /// What is at [url], from the page or by [fetch], whichever has it first.
  Future<T> _read<T>(
    String url,
    Future<T> Function() fetch, {
    T Function(String text)? parse,
  }) {
    final told = (_told[url] ??= Completer()).future;
    return Future.any([told.then((t) => parse?.call(t) ?? t as T), fetch()]);
  }

  double _number(String name) => (_view[name]! as num).toDouble();

  Future<bool> _start() async {
    var text = _view['document'] as String?;
    if (text == null) {
      final url = _view['style']! as String;
      text = await _read<String>(
        url,
        () async => utf8.decode((await _net.get(url, const {})).okBody(url)),
      );
    }
    final style = derefLayers(jsonDecode(text) as Map<String, Object?>);
    final sheet = StyleSheet.compile(style);
    final source = sheet.sources.indexWhere((s) => s is TiledSource);
    if (source < 0) return false;
    final def = sheet.sources[source] as TiledSource;
    if (_refused) return false;
    _setup = WorkerSetup(
      template: def.tiles ?? '',
      config: const VmapNetworkOptions(),
      look: TileLook(
        style: TileLook.withoutData(style),
        zoomOffset: sheet.zoomOffset,
      ),
      source: source,
      gpu: true,
    );
    unawaited(tileWorkerMain(_setup.toWire(), _answered, _inbox.stream));
    unawaited(_plan(sheet, source, def).catchError((_) {}));
    return true;
  }

  /// Asks the worker for the first view's tiles, once their address is
  /// known. A map already here asks for them itself.
  Future<void> _plan(StyleSheet sheet, int source, TiledSource def) async {
    var template = def.tiles;
    var deepest = def.maxZoom;
    if (template == null) {
      final url = def.tileJsonUrl!;
      final read = await _read<TileJson>(
        url,
        () => readTileJson(_net, url, const {}),
        parse: (text) => parseTileJson(url, text),
      );
      template = read.template;
      deepest ??= read.maxZoom;
      if (_refused || _template != null) return;
      _inbox.add(UseTemplate(template, read.cover).toWire());
    }
    _template = template;
    if (_adopted) return;
    final maxZoom = deepest ?? def.defaultMaxZoom;
    final view = VmapCamera(
      center: LatLng(_number('lat'), _number('lng')),
      zoom: _number('zoom'),
      bearing: _number('bearing'),
      pitch: _number('pitch'),
    ).view(_number('width'), _number('height'));
    final cover = math.max(maxZoom, splitZoom);
    final index = _view['index']! as num, of = (_view['of']! as num).toInt();
    var job = 0;
    final hills = sheet.terrain != null;
    for (final t in view.cover(
      maxZoom: cover,
      variableZoom: hills,
      beyond: hills ? view.height : 0,
      standing: sheet.buildingSources.contains(source) ? view.standingFor() : 0,
    )) {
      final n = 1 << t.z;
      if (t.y < 0 || t.y >= n) continue;
      final id = TileId(t.z, t.x % n, t.y, over: t.z >= cover ? t.over : 0);
      if (aheadOwner(id, maxZoom, of) != index || !_coming.add(id)) continue;
      _jobs[--job] = id;
      _inbox.add(BuildTile(job, id, maxZoom: maxZoom).toWire());
    }
  }

  Future<void> _fetch(String url) async {
    final reply = await _net
        .get(url, const {})
        .then<Reply?>((r) => r, onError: (_) => null);
    if (_refused) return;
    _inbox.add(
      Fetched(url, reply?.status == 200 ? reply!.bytes : null).toWire(),
    );
  }

  void _answered(Object? message) {
    final wire = message! as List<Object?>;
    if (wire[0] is! int) return _send(message);
    final job = wire[0]! as int;
    if (wire[1] == 'fetch') {
      // Fetched here, as the page is busy starting, and named to the page
      // too, whose labels are drawn from the same ranges.
      final url = wire[2]! as String;
      unawaited(_fetch(url));
      _adopted ? _send(message) : _fetched.add(url);
      return;
    }
    if (wire[1] == 'labels') {
      final [int z, int x, int y, int over, _] = wire[2]! as List;
      final id = TileId(z, x, y, over: over);
      if (_coming.contains(id) && !_handed.contains(id)) {
        _relabeled[id] = wire;
        return;
      }
    }
    if (job >= 0) return _send(message);
    final id = _jobs.remove(job)!;
    final asked = _asked.remove(id);
    if (!_coming.contains(id) && asked == null) return;
    if (wire[1] != 'built') {
      _coming.remove(id);
      if (asked != null) _inbox.add(asked.toWire());
      return;
    }
    _built[id] = wire;
    if (asked != null) _hand(id, asked.job);
  }

  void _hand(TileId id, int job) {
    _handed.add(id);
    _send([job, ..._built.remove(id)!.skip(1)]);
    if (_relabeled.remove(id) case final labels?) _send(labels);
  }

  void _refuse() {
    _refused = true;
    _net.close();
    unawaited(_inbox.close());
  }

  /// Whether the map's [setup] is what the tiles were built with, after
  /// which its requests go to [ask].
  Future<bool> adopt(List<Object?> setup) async {
    if (!await _started.timeout(patience, onTimeout: () => false)) {
      _refuse();
      return false;
    }
    final wanted = WorkerSetup.fromWire(setup);
    final look = wanted.look!, ours = _setup.look!;
    _adopted =
        wanted.gpu &&
        wanted.config.headers.isEmpty &&
        wanted.source == _setup.source &&
        (wanted.template.isEmpty ||
            _template == null ||
            wanted.template == _template) &&
        look.same(ours);
    if (!_adopted) {
      _refuse();
      return false;
    }
    if (wanted.template.isNotEmpty) {
      _use(UseTemplate(wanted.template, wanted.cover));
    }
    for (final url in _fetched) {
      _send(FetchWanted(url).toWire());
    }
    return true;
  }

  /// Has the worker fetch from the address in [use], and forgets the tiles
  /// it built from another.
  void _use(UseTemplate use) {
    final other = _template != null && _template != use.template;
    _template = use.template;
    _inbox.add(use.toWire());
    if (!other) return;
    _coming.clear();
    _built.clear();
    _relabeled.clear();
    for (final request in _asked.values) {
      _inbox.add(request.toWire());
    }
    _asked.clear();
  }

  void ask(Object? message) {
    final wire = message! as List<Object?>;
    if (wire[1] == 'template') {
      return _use(WorkerRequest.fromWire(wire) as UseTemplate);
    }
    if (wire[1] == 'build') {
      final request = WorkerRequest.fromWire(wire) as BuildTile;
      final BuildTile(:job, :tile, :parts) = request;
      if (parts.hasGround &&
          _coming.contains(tile) &&
          !_handed.contains(tile)) {
        if (_built.containsKey(tile)) return _hand(tile, job);
        _asked[tile] = request;
        return;
      }
    }
    _inbox.add(message);
  }
}
