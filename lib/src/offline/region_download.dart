import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import '../net/net.dart';
import '../options.dart';
import '../platform.dart';
import '../platform/kept_files.dart';
import '../style/raster_style.dart';
import '../style/sign_shapes.dart';
import '../style/style_model.dart';
import '../tiles/mlt.dart';
import '../tiles/mvt.dart';
import '../tiles/pmtiles.dart';
import '../tiles/tile_store.dart';
import 'region_record.dart';
import 'region_text.dart';

/// What a download is started with, sent to its isolate.
class RegionJob {
  const RegionJob({
    required this.name,
    required this.area,
    required this.maxZoom,
    required this.styleUrl,
    required this.document,
    required this.finish,
    required this.nameKeys,
    required this.zoomOffset,
    required this.directory,
    required this.userAgent,
    required this.headers,
    this.refresh = false,
    this.countOnly = false,
  });

  final String name;
  final RegionArea area;
  final double maxZoom;

  /// The style's address, or its [document].
  final String? styleUrl;
  final Map<String, Object?>? document;

  /// Makes the document the map draws of the style's own.
  final Map<String, Object?> Function(Map<String, Object?> document) finish;
  final List<String>? nameKeys;
  final double zoomOffset;
  final String directory;
  final String userAgent;
  final Map<String, String> headers;
  final bool refresh, countOnly;
}

/// How far a download is.
typedef RegionStep = ({
  int done,
  int total,
  int bytes,
  int failed,
  bool finished,
});

/// What a download sends once it knows what to fetch. It writes nothing
/// until it is answered.
const regionPlanned = 'planned';

/// Runs a [RegionJob] on an isolate: it sends [regionPlanned], a
/// [RegionStep] now and then and one that is finished at the end, or the
/// error it stopped for. The first message lets it write, and the next calls
/// it off.
Future<void> regionMain(
  List<Object?> init,
  void Function(Object? message) send,
  Stream<Object?> inbox,
) async {
  final download = RegionDownload(init[0]! as RegionJob, send);
  inbox.listen(
    (_) => download.let.isCompleted ? download.stop() : download.let.complete(),
  );
  try {
    await download.run();
  } on HttpFailure catch (e) {
    send(e);
  } catch (e) {
    send(StateError('$e'));
  }
}

class _Source {
  _Source(
    this.store,
    this.tiles, {
    this.vector,
    required this.cover,
    required this.folder,
  });

  final TileStore store;
  final RegionTiles tiles;

  /// Its index among the style's vector sources, or null for pictures.
  final int? vector;
  final TileCover cover;
  final String folder;
}

/// Nothing more can be kept: the disk is full, or the network is gone.
class _Stopped implements Exception {
  const _Stopped(this.cause);

  final Object cause;

  @override
  String toString() => '$cause';
}

class RegionDownload {
  RegionDownload(this.job, this.send)
    : records = RegionRecords(job.directory),
      _net = Net(
        userAgent: job.userAgent,
        perHost: 6,
        directory: job.refresh ? null : job.directory,
      );

  final RegionJob job;
  final void Function(Object? message) send;
  final RegionRecords records;
  final Net _net;

  /// For what is kept only as the server has it now.
  late final Net _server = Net(userAgent: job.userAgent, perHost: 6);

  /// Completes when the download may write.
  final Completer<void> let = Completer();

  static const _lanes = 8;

  /// How many tiles in a row the network may fail before it counts as gone.
  static const _lost = 24;

  final Set<String> _files = {};

  /// The style and what else was read to plan the download, by file.
  final Map<String, Uint8List> _planned = {};
  final List<_Source> _sources = [];
  bool _stop = false;
  int? _since;
  int _done = 0, _total = 0, _bytes = 0, _failed = 0, _inRow = 0;
  final Stopwatch _clock = Stopwatch()..start();
  int _toldAt = -1000;

  void stop() {
    _stop = true;
    _close();
  }

  void _close() {
    _net.close();
    _server.close();
    for (final s in _sources) {
      s.store.close();
    }
  }

  Future<void> run() async {
    try {
      await _run();
    } finally {
      _close();
    }
  }

  Future<void> _run() async {
    final sheet = await _style();
    final text = RegionText(sheet);
    await _plan(sheet);
    _total = _sources.fold(0, (sum, s) => sum + _count(s));
    if (job.countOnly) return _tell(finished: true);

    send(regionPlanned);
    await let.future;
    final record = await _begin();
    var ended = false;
    try {
      for (final MapEntry(key: file, value: bytes) in _planned.entries) {
        await _write(file, bytes);
      }
      await _beside(sheet, text);
      await _inLanes(_tiles(), (tile) => _tile(sheet, text, tile));
      final ranges = text.urls;
      _total += ranges.length;
      await _inLanes(ranges, (url) async {
        await _keepFile(url, missing: true);
        _step();
      });
      ended = !_stop && _failed == 0 && _done == _total;
    } finally {
      record
        ..files = ended ? _files : {...record.files, ..._files}
        ..complete = ended
        ..updated = DateTime.now().millisecondsSinceEpoch
        ..tiles = _sources.fold(0, (sum, s) => sum + _count(s))
        ..bytes = _bytes;
      await records.write(record);
    }
    _tell(finished: true);
  }

  /// Writes down what the region will hold before anything of it is
  /// fetched, so another region that is deleted meanwhile leaves it that.
  Future<RegionRecord> _begin() async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final had = await records.named(job.name);
    if (job.refresh) {
      _since = now;
    } else if (had != null && !had.complete) {
      _since = had.since;
    }
    final RegionCover cover = (
      area: job.area,
      tiles: [for (final s in _sources) s.tiles],
    );
    final record = RegionRecord(
      name: job.name,
      area: job.area,
      maxZoom: job.maxZoom,
      sources: cover.tiles,
      files: {...?had?.files, ..._files},
      before: [
        for (final RegionCover past in had?.covers ?? const [])
          if (!RegionRecord.sameCover(past, cover)) past,
      ],
      since: _since,
      updated: now,
    );
    await records.write(record);
    _tell();
    return record;
  }

  Future<StyleSheet> _style() async {
    var document = job.document;
    if (job.styleUrl case final url?) {
      document = await _document(
        url,
        (text) => switch (jsonDecode(text)) {
          final Map<String, Object?> style => style,
          _ => throw FormatException('The style at $url is not an object'),
        },
      );
    }
    return StyleSheet.compile(
      derefLayers(job.finish(document!)),
      nameKeys: job.nameKeys,
      zoomOffset: job.zoomOffset,
    );
  }

  /// What [read] makes of the text at [url], the newest there is, kept when
  /// the region is.
  Future<T> _document<T>(String url, T Function(String text) read) async {
    final bytes = await _retried(
      () async => (await _net.get(url, job.headers)).okBody(url),
    );
    final made = read(utf8.decode(bytes));
    _plannedAt(url, bytes);
    return made;
  }

  void _plannedAt(String url, Uint8List bytes) {
    _planned[records.at.file(url)] = bytes;
    _files.add(RegionFiles.key(url));
  }

  Future<void> _plan(StyleSheet sheet) async {
    final found = <String, _Source>{};
    Future<void> add(
      String? tiles,
      String? tileJsonUrl,
      TileCover cover,
      int? deepest, {
      required int otherwise,
      required int Function(int deepest) to,
      int ring = 0,
      int? vector,
    }) async {
      final address = tiles ?? tileJsonUrl;
      if (address == null) return;
      var template = address;
      if (PmTiles.handles(address)) {
        final archive = PmTiles(address, client: _net, headers: job.headers);
        if (archive.local) return;
        final head = await _retried(archive.readHead);
        _plannedAt(address, head);
        deepest ??= PmTiles.maxZoomIn(head);
      } else if (tiles == null) {
        final json = await _document(
          address,
          (text) => parseTileJson(address, text),
        );
        template = json.template;
        deepest ??= json.maxZoom;
        cover = cover.or(json.cover);
      }
      final wanted = to(deepest ?? otherwise);
      if (wanted < cover.minZoom) return;
      final before = found[address];
      final config = VmapNetworkOptions(
        cacheDirectory: job.directory,
        userAgent: job.userAgent,
        headers: job.headers,
      );
      before?.store.close();
      found[address] = _Source(
        vector == null && before?.vector == null
            ? TileStore.raster(template, cover: cover, config: config)
            : TileStore.vector(
                template,
                cover: cover,
                config: config,
                perHost: 6,
              ),
        RegionTiles(
          address,
          math.min(cover.minZoom, before?.tiles.from ?? cover.minZoom),
          math.max(wanted, before?.tiles.to ?? 0),
          math.max(ring, before?.tiles.ring ?? 0),
        ),
        vector: vector ?? before?.vector,
        cover: cover,
        folder: records.at.tiles(address),
      );
    }

    int below(double zoom) => zoom.ceil() - 1;
    for (final (i, def) in sheet.sources.indexed) {
      if (def is! TiledSource) continue;
      var last = 0.0;
      for (final b in sheet.buckets) {
        if (b.source == i) last = math.max(last, b.maxZoom);
      }
      for (final s in sheet.symbols) {
        if (s.source == i) last = math.max(last, s.maxZoom);
      }
      final zoom = math.min(
        job.maxZoom.floor(),
        below(last - sheet.zoomOffset),
      );
      await add(
        def.tiles,
        def.tileJsonUrl,
        def.cover,
        def.maxZoom,
        otherwise: def.defaultMaxZoom,
        to: (deepest) => math.min(zoom, deepest),
        vector: i,
      );
    }
    for (final layer in [...sheet.rasters, ?sheet.terrain]) {
      if (layer is! TiledRasterLayer) continue;
      final TiledRasterLayer(:tiles, :tileJsonUrl, :cover, :tileSize) = layer;
      final zoom = layer is TerrainLayer
          ? job.maxZoom.floor() -
                (math.log(tileSize / 128) / math.ln2).round().clamp(0, 8)
          : (math.min(job.maxZoom, layer.maxZoom) +
                    math.log(512 / tileSize) / math.ln2)
                .round();
      await add(
        tiles,
        tileJsonUrl,
        cover,
        layer.sourceMaxZoom,
        otherwise: 22,
        to: (deepest) => math.min(math.max(zoom, 0), deepest),
        ring: layer is PictureTileLayer ? 0 : 1,
      );
    }
    _sources.addAll(found.values);
  }

  /// How many tiles of [source] there are.
  int _count(_Source source) {
    final RegionTiles(:from, :to, :ring) = source.tiles;
    var count = 0;
    for (var z = from; z <= to; z++) {
      final n = 1 << z;
      final t = job.area.at(z, ring);
      if (source.cover.bounds == null) {
        count += t.across * (t.y1 - t.y0 + 1);
        continue;
      }
      for (var y = t.y0; y <= t.y1; y++) {
        for (var i = 0; i < t.across; i++) {
          if (source.cover.has(z, (t.x + i) % n, y)) count++;
        }
      }
    }
    return count;
  }

  Iterable<(_Source, int, int, int)> _tiles() sync* {
    for (final source in _sources) {
      for (final (z, x, y) in source.tiles.over(job.area)) {
        if (source.cover.has(z, x, y)) yield (source, z, x, y);
      }
    }
  }

  Future<void> _inLanes<T>(
    Iterable<T> jobs,
    Future<void> Function(T job) work,
  ) async {
    final next = jobs.iterator;
    Future<void> lane() async {
      while (!_stop && next.moveNext()) {
        await work(next.current);
      }
    }

    await Future.wait([for (var i = 0; i < _lanes; i++) lane()]);
  }

  /// Keeps what the style draws with beside tiles: its sprites, pictures and
  /// data at an address.
  Future<void> _beside(StyleSheet sheet, RegionText text) async {
    final sprites = <String>[
      for (final (_, url) in sheet.spriteSheets)
        if (url != builtInSigns)
          for (final density in const ['', '@2x'])
            for (final kind in const ['json', 'png'])
              _sprite(url, density, kind),
    ];
    for (final url in sprites) {
      if (_stop) return;
      await _keepFile(url, missing: true);
    }
    for (final layer in sheet.rasters) {
      if (layer is ImageLayer && !_stop) await _keepFile(layer.picture);
    }
    final deepest = job.maxZoom.floor();
    for (final (i, def) in sheet.sources.indexed) {
      if (def is! GeoJsonSource || _stop) continue;
      var data = def.data;
      if (data is String) {
        final bytes = await _keepFile(data);
        data = null;
        if (bytes != null && text.reads(i)) {
          try {
            data = jsonDecode(utf8.decode(bytes));
          } on FormatException catch (_) {}
        }
      }
      if (text.reads(i)) text.addGeoJson(i, data, deepest);
    }
  }

  static String _sprite(String url, String density, String kind) {
    final query = url.indexOf('?');
    final stem = query < 0 ? url : url.substring(0, query);
    return '$stem$density.$kind${query < 0 ? '' : url.substring(query)}';
  }

  /// What is at [url], kept unless it is already. One the server lacks is no
  /// failure when it may be [missing].
  Future<Uint8List?> _keepFile(String url, {bool missing = false}) async {
    final file = records.at.file(url);
    _files.add(RegionFiles.key(url));
    if (_has(file) != null) {
      final bytes = await readFile(file);
      _bytes += bytes.length;
      return bytes;
    }
    try {
      final bytes = await _retried(
        () async => (await _server.get(url, job.headers)).okBody(url),
      );
      await _write(file, bytes);
      _bytes += bytes.length;
      return bytes;
    } on _Stopped {
      rethrow;
    } catch (e) {
      if (!(missing && e is HttpFailure && e.lacking)) _failed++;
      return null;
    }
  }

  /// The size of [file] when it is here, whole and new enough.
  int? _has(String file) {
    final stat = fileStat(file);
    if (stat == null || stat.bytes == 0) return null;
    final since = _since;
    return since != null && stat.written.millisecondsSinceEpoch < since
        ? null
        : stat.bytes;
  }

  Future<void> _tile(
    StyleSheet sheet,
    RegionText text,
    (_Source, int, int, int) tile,
  ) async {
    final (source, z, x, y) = tile;
    final file = RegionFiles.tile(source.folder, z, x, y);
    final vector = source.vector;
    final reads = vector != null && text.reads(vector);
    Iterable<TileLayer>? layers;
    try {
      var size = _has(file);
      if (size != null) source.store.serves = true;
      if (size != null && reads) {
        try {
          final bytes = await readKept(file);
          if (bytes != null) layers = _decode(sheet, vector, bytes);
        } catch (_) {
          size = null;
        }
      }
      if (size == null) {
        final bytes = await _retried(
          () => source.store.forRegion(z, x, y, fresh: _since != null),
        );
        if (vector != null && bytes != null) {
          layers = _decode(sheet, vector, bytes);
        }
        final kept = bytes == null
            ? noTile
            : vector != null || bytes.isEmpty
            ? packedBytes(bytes)
            : bytes;
        await _write(file, kept);
        size = kept.length;
      }
      _bytes += size;
      if (reads && layers != null) {
        final deepest = z == source.tiles.to;
        text.addTile(
          vector,
          layers,
          z,
          deepest ? math.max(z, job.maxZoom.floor()) : z,
        );
      }
      _inRow = 0;
    } on _Stopped {
      rethrow;
    } catch (e) {
      _failed++;
      _inRow = _passing(e) ? _inRow + 1 : 0;
      if (_inRow >= _lost) throw _Stopped(e);
    }
    _step();
  }

  static Iterable<TileLayer> _decode(
    StyleSheet sheet,
    int source,
    Uint8List bytes,
  ) => switch (sheet.sources[source]) {
    TiledSource(mlt: true) => decodeMltTile(bytes),
    _ => MvtTile.decode(bytes).layers.values,
  };

  Future<void> _write(String file, Uint8List bytes) async {
    try {
      await writeFile(file, bytes);
    } catch (e) {
      throw _Stopped(e);
    }
  }

  /// What [fetch] gives, asked for twice more with a rest between when it
  /// fails for a reason that may pass.
  Future<T> _retried<T>(Future<T> Function() fetch) async {
    for (var rest = 1; ; rest *= 4) {
      try {
        return await fetch();
      } catch (e) {
        if (!_passing(e) || rest > 4 || _stop || _inRow > 0) rethrow;
      }
      await Future<void>.delayed(Duration(milliseconds: 500 * rest));
    }
  }

  /// Whether [error] is of the network, or of a server that may recover, and
  /// not of what the server answered.
  static bool _passing(Object error) => switch (error) {
    HttpFailure(:final passing) => passing,
    FormatException() || Error() => false,
    _ => true,
  };

  void _step() {
    _done++;
    if (_clock.elapsedMilliseconds - _toldAt >= 100) _tell();
  }

  void _tell({bool finished = false}) {
    _toldAt = _clock.elapsedMilliseconds;
    send((
      done: _done,
      total: _total,
      bytes: _bytes,
      failed: _failed,
      finished: finished,
    ));
  }
}
