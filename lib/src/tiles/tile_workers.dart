import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import '../net/net.dart';
import '../platform.dart';
import 'protocol.dart';
import 'tile_worker.dart';

/// The background isolates of one map, which build the tiles of all its
/// sources.
///
/// Each source has a [TileSession] on them. They stay when sources close, so
/// a new style, or new data of the app's, starts no isolate, and what
/// sources of one style have in common is sent and read once.
class TileWorkers {
  TileWorkers(int count, {required this.shared, this.script})
    : count = math.max(1, count);

  /// How many isolates there are at most. Each starts when first needed.
  final int count;

  /// What the page fetches once for every worker.
  final FetchBytes shared;

  /// In a browser, the script the workers run, or null to build tiles on
  /// the page's thread.
  final String? script;

  late final List<_TileWorker?> _workers = List.filled(count, null);
  bool _closed = false;

  /// How many isolates run.
  int get running => _workers.nonNulls.length;

  /// The one with the fewest tiles to build, for work beside them.
  Worker? get idlest {
    int load(_TileWorker w) => w._sessions.values.fold(0, (n, s) => n + s.busy);
    final running = [
      for (final w in _workers)
        if (w?._link != null) w!,
    ]..sort((a, b) => load(a) - load(b));
    return running.firstOrNull?._link;
  }

  Map<String, Object?>? _document;
  TileLook? _look;

  /// The look of [document]: the one before, when the two are the same but
  /// for the data of GeoJSON sources.
  TileLook lookOf(
    Map<String, Object?> document, {
    List<String>? nameKeys,
    double zoomOffset = 0,
    List<Uint8List>? fonts,
    List<String>? families,
  }) {
    final before = _look;
    final made = TileLook(
      style: before != null && identical(document, _document)
          ? before.style
          : TileLook.withoutData(document),
      nameKeys: nameKeys,
      zoomOffset: zoomOffset,
      fonts: fonts,
      families: families,
    );
    _document = document;
    return before != null && before.same(made) ? before : _look = made;
  }

  /// Has the next source bring its style, and what it draws with, anew.
  void forget() {
    _look = null;
    _document = null;
  }

  /// Opens a session on worker number [on], or on the one with the fewest,
  /// whose replies go to [onReply]. Should the worker die, [onDied] is told,
  /// and the next session has another in its place.
  Future<TileSession> open(
    WorkerSetup setup,
    void Function(TileSession session, WorkerReply reply) onReply, {
    void Function(TileSession session, Object error)? onDied,
    int? on,
  }) async {
    if (_closed) throw StateError('The workers are closed');
    var at = on ?? 0;
    if (on == null) {
      int sessions(int i) => _workers[i]?._sessions.length ?? 0;
      for (var i = 1; i < count; i++) {
        if (sessions(i) <= sessions(at)) at = i;
      }
    }
    final worker = _workers[at] ??= _TileWorker();
    final number = worker._nextSession++;
    final session = TileSession._(worker, number, onReply, onDied);
    worker._sessions[number] = session;
    if (number > 0) {
      try {
        await worker._started;
        session._post(setup.toWire(known: worker._look));
      } catch (_) {
        worker._sessions.remove(number);
        rethrow;
      }
      worker._look = setup.look;
      return session;
    }
    final wire = setup.toWire();
    worker._look = setup.look;
    try {
      await (worker._started = _start(worker, wire, at));
    } catch (_) {
      if (_workers[at] == worker) _workers[at] = null;
      rethrow;
    }
    return session;
  }

  Future<void> _start(_TileWorker worker, List<Object?> init, int at) async {
    final link = await startWorker(
      tileWorkerMain,
      init,
      (message) => _onMessage(worker, message! as List<Object?>),
      onDied: (error) => _died(worker, at, error),
      script: script,
      debugName: 'vmap-tiles-$at',
    );
    worker._link = link;
    if (_closed) link.close();
  }

  void _died(_TileWorker worker, int at, Object error) {
    if (_closed) return;
    if (_workers[at] == worker) _workers[at] = null;
    final sessions = worker._sessions.values.toList();
    worker._sessions.clear();
    for (final session in sessions) {
      session._died = error;
      session._onDied?.call(session, error);
    }
  }

  void _onMessage(_TileWorker worker, List<Object?> wire) {
    if (_closed) return;
    final (number, reply) = switch (wire) {
      ['session', final int number, final List<Object?> reply] => (
        number,
        reply,
      ),
      _ => (0, wire),
    };
    switch (WorkerReply.fromWire(reply)) {
      case FetchWanted(:final url):
        unawaited(_fetch(worker, url));
      case final reply:
        if (worker._sessions[number] case final session?) {
          session._onReply(session, reply);
        }
    }
  }

  Future<void> _fetch(_TileWorker worker, String url) async {
    Uint8List? bytes;
    try {
      bytes = await shared(url);
    } catch (_) {}
    if (!_closed) worker._link?.send(Fetched(url, bytes).toWire());
  }

  /// Ends the isolates.
  void close() {
    _closed = true;
    for (final worker in _workers.nonNulls) {
      worker._link?.close();
    }
    _workers.fillRange(0, count, null);
  }
}

class _TileWorker {
  Worker? _link;
  Future<void>? _started;

  /// The look it was sent last.
  TileLook? _look;
  final Map<int, TileSession> _sessions = {};
  int _nextSession = 0;
}

/// One source's place on one worker. The first on a worker speaks to it
/// directly, as the script of a page that started it does; messages of the
/// others carry their number.
class TileSession {
  TileSession._(this._worker, this._number, this._onReply, this._onDied);

  final _TileWorker _worker;
  final int _number;
  final void Function(TileSession session, WorkerReply reply) _onReply;
  final void Function(TileSession session, Object error)? _onDied;
  Object? _died;

  /// Why its worker died, or null while it runs.
  Object? get died => _died;

  /// How many tiles the source waits for from here.
  int busy = 0;

  /// How many tiles all sources wait for from the same worker.
  int get load => _worker._sessions.values.fold(0, (sum, s) => sum + s.busy);

  /// Whether the page's own script started the worker on this source.
  bool get ahead => _number == 0 && _worker._link!.ahead;

  /// Whether the worker has not begun to read what it was sent.
  bool get starting => _worker._link!.starting;

  void send(WorkerRequest request) => _number == 0
      ? _worker._link!.send(request.toWire())
      : _post(request.toWire());

  void _post(List<Object?>? wire) =>
      _worker._link!.send(['session', _number, wire]);

  /// Has the worker drop what it holds and does for the source.
  void close() {
    if (_worker._sessions.remove(_number) != null) _post(null);
  }
}
