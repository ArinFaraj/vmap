import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart' show LatLng;

import '../camera/bounds.dart';
import '../errors.dart';
import '../options.dart';
import '../platform.dart';
import '../style/data.dart';
import '../style/style.dart';
import 'region_download.dart';
import 'region_record.dart';

/// A part of the map to keep on the device, for [VmapOffline.download].
@immutable
class VmapRegion {
  /// The map in [style] over [bounds], from the whole world down to
  /// [maxZoom].
  const VmapRegion({
    required this.name,
    required this.bounds,
    required this.maxZoom,
    this.style = VmapStyle.light,
    this.data = const [],
  });

  /// Tells the region from the others. A region of the same name takes the
  /// place of the one before.
  final String name;

  /// The area kept.
  final VmapBounds bounds;

  /// The deepest zoom the map is looked at offline. The number of tiles
  /// grows about fourfold with each zoom up to the deepest the tiles have,
  /// often 14, and stays as it is past that.
  final double maxZoom;

  /// The style the map is drawn in offline.
  final VmapStyle style;

  /// The data of the app's own drawn with the style, as the map's `data`:
  /// what its sources load is kept too.
  final List<VmapData> data;
}

/// A region on the device, whole or in part.
@immutable
class VmapKeptRegion {
  const VmapKeptRegion._({
    required this.name,
    required this.bounds,
    required this.maxZoom,
    required this.complete,
    required this.tiles,
    required this.bytes,
    required this.updated,
  });

  /// The name it was downloaded under.
  final String name;

  /// The area kept.
  final VmapBounds bounds;

  /// The deepest zoom it was downloaded for.
  final double maxZoom;

  /// Whether all of it is here. When not, [VmapOffline.download] fetches
  /// what is missing.
  final bool complete;

  /// How many tiles it takes.
  final int tiles;

  /// How much room it takes. Tiles shared with another region count in both.
  final int bytes;

  /// When it was last downloaded.
  final DateTime updated;

  @override
  String toString() =>
      'VmapKeptRegion($name, ${complete ? 'complete' : 'incomplete'}, '
      '$tiles tiles, $bytes bytes, to zoom $maxZoom, $updated)';
}

/// How far the download of a region is.
@immutable
class VmapRegionProgress {
  const VmapRegionProgress._(
    this.done,
    this.total,
    this.bytes,
    this.failed,
    this.region,
  );

  /// How many tiles and other files are dealt with, out of [total], which
  /// grows a little at the end by the glyphs the tiles turned out to need.
  final int done, total;

  /// The size of what is here.
  final int bytes;

  /// How many could not be had. Downloading the region again asks for them
  /// again.
  final int failed;

  /// The region, once the download has ended.
  final VmapKeptRegion? region;

  /// The share that is done, from 0 to 1.
  double get fraction => total == 0 ? 0 : done / total;

  @override
  String toString() =>
      'VmapRegionProgress($done of $total, $bytes bytes, $failed failed)';
}

/// Keeps parts of the map on the device, to be drawn without a network: the
/// tiles of every source with their heights, the style, its sprites, and the
/// glyphs its labels are written with.
///
/// It needs no map on screen. A map made with the same [VmapCache] draws from
/// the regions by itself, before it asks a server:
///
/// ```dart
/// const config = VmapConfig(cache: VmapCache(directory));
/// final offline = VmapOffline(config);
/// await for (final p in offline.download(region)) {
///   print('${(p.fraction * 100).round()}%');
/// }
/// ```
///
/// Regions do not count towards [VmapCache.maxBytes] and stay until
/// [delete]. The system may empty a folder for caches when it is short of
/// room, so name one for the app's own files. Browsers keep no regions; see
/// [supported]. Check that the terms of the tile server allow downloads.
///
/// Download and delete regions from one isolate of the app: calls wait for
/// each other within an isolate, and not for those of another.
class VmapOffline {
  /// Keeps regions in the cache directory of [config], and fetches them with
  /// its user agent and headers.
  VmapOffline(this.config);

  /// How the regions are fetched and where they are kept.
  final VmapConfig config;

  /// Whether regions can be kept here: everywhere but in a browser.
  static bool get supported => hasFiles;

  static final Map<String, Future<void>> _turns = {};
  static final Map<(String, String), Future<void> Function()> _running = {};

  String get _directory => !supported
      ? throw UnsupportedError('A browser keeps no regions')
      : config.cache?.directory ??
            (throw StateError(
              'Regions are kept in a VmapCache; config has none',
            ));

  /// Runs [work] once what was begun before it in the same directory ends.
  static Future<T> _inTurn<T>(String directory, Future<T> Function() work) {
    final turn = (_turns[directory] ?? Future<void>.value()).then(
      (_) => work(),
    );
    _turns[directory] = turn.then<void>((_) {}, onError: (_) {});
    return turn;
  }

  /// The regions on the device, whole or not.
  Future<List<VmapKeptRegion>> regions() async => [
    for (final r in await RegionRecords(_directory).all()) _kept(r),
  ];

  static VmapKeptRegion _kept(RegionRecord r) => VmapKeptRegion._(
    name: r.name,
    bounds: VmapBounds(
      LatLng(r.area.south, r.area.west),
      LatLng(r.area.north, r.area.east),
    ),
    maxZoom: r.maxZoom,
    complete: r.complete,
    tiles: r.tiles,
    bytes: r.bytes,
    updated: DateTime.fromMillisecondsSinceEpoch(r.updated),
  );

  /// How many tiles [region] takes, for the app to weigh before it asks for
  /// them. Reads the style and its sources and fetches no tile.
  Future<int> count(VmapRegion region) async {
    final last = await _run(_job(region, countOnly: true)).last;
    return last.total;
  }

  /// Downloads [region] while the stream is listened to. The last event has
  /// the [VmapRegionProgress.region]; cancel the subscription to stop.
  ///
  /// What is here already is not fetched again, so a download that stopped,
  /// or lost its network, goes on where it was when asked for again. With
  /// [refresh] everything is fetched anew, the old tiles staying in use until
  /// then. The stream ends with a [VmapError] when the style cannot be read,
  /// the network is lost, the device is full, the region is being downloaded
  /// already or none can be kept, as in a browser.
  Stream<VmapRegionProgress> download(
    VmapRegion region, {
    bool refresh = false,
  }) {
    try {
      return _run(_job(region, refresh: refresh));
    } catch (e) {
      return Stream.error(VmapError(VmapErrorKind.tiles, e));
    }
  }

  /// Deletes the region called [name], stopping its download first. Tiles
  /// another region needs stay.
  Future<void> delete(String name) async {
    final directory = _directory;
    return _inTurn(directory, () async {
      await _running[(directory, name)]?.call();
      await _delete(directory, name);
    });
  }

  static Future<void> _delete(String directory, String name) =>
      runAside(() => RegionRecords(directory).delete(name));

  static Future<void> _settle(String directory, String name) =>
      runAside(() => RegionRecords(directory).settle(name));

  RegionJob _job(
    VmapRegion region, {
    bool refresh = false,
    bool countOnly = false,
  }) {
    final VmapStyle(:url, :document, :names, :zoomOffset) = region.style;
    final VmapBounds(:southWest, :northEast) = region.bounds;
    return RegionJob(
      name: region.name,
      area: RegionArea(
        southWest.longitude,
        southWest.latitude,
        northEast.longitude,
        northEast.latitude,
      ),
      maxZoom: region.maxZoom,
      styleUrl: document == null ? url : null,
      document: document,
      finish: _finisher(region.style, region.data),
      nameKeys: names,
      zoomOffset: zoomOffset,
      directory: _directory,
      userAgent: config.userAgent,
      headers: config.headers,
      refresh: refresh,
      countOnly: countOnly,
    );
  }

  /// Makes of a loaded document of [style] the one drawn, with [data]. The
  /// pictures of the data stay behind, as they cannot be sent to an isolate
  /// and are the app's own.
  static Map<String, Object?> Function(Map<String, Object?>) _finisher(
    VmapStyle style,
    List<VmapData> data,
  ) {
    final plain = [
      for (final d in data)
        VmapData.json(sources: d.sources, layers: d.layers, terrain: d.terrain),
    ];
    return (document) => VmapStyleEdit.applyAll(
      style.edits,
      addData(style.onHills(document), plain),
    );
  }

  static Stream<VmapRegionProgress> _run(RegionJob job) {
    final RegionJob(:directory, :name, :countOnly) = job;
    final key = (directory, name);
    final begun = Completer<void>(), ended = Completer<void>();
    final off = Completer<void>();
    late final StreamController<VmapRegionProgress> out;
    Worker? worker;
    var running = false, writing = false;

    void end([Object? error]) {
      if (ended.isCompleted) return;
      worker?.close();
      if (running) _running.remove(key);
      ended.complete();
      if (error != null && !off.isCompleted) {
        out.addError(
          VmapError(
            error is HttpFailure && error.url == job.styleUrl
                ? VmapErrorKind.style
                : VmapErrorKind.tiles,
            error,
          ),
        );
      }
      unawaited(out.close());
    }

    // Never waits for a turn, as a deletion calls it in its own.
    Future<void> stop() {
      if (!off.isCompleted) off.complete();
      writing ? worker!.send(null) : end();
      return ended.future;
    }

    Future<void> heard(Object? message) async {
      if (ended.isCompleted) return;
      if (message == regionPlanned) {
        return _inTurn(directory, () async {
          if (ended.isCompleted) return;
          writing = true;
          worker!.send(null);
          await Future.any([begun.future, ended.future]);
        });
      }
      if (message is! RegionStep) {
        return end(message ?? StateError('The download stopped'));
      }
      if (!begun.isCompleted) begun.complete();
      VmapKeptRegion? region;
      if (message.finished && !countOnly) {
        final settled = _inTurn(directory, () => _settle(directory, name));
        // One that fails is made good by the next download of the region.
        await Future.any([settled.catchError((_) {}), off.future]);
        final record = await RegionRecords(directory).named(name);
        if (record != null) region = _kept(record);
      }
      if (ended.isCompleted) return;
      final (:done, :total, :bytes, :failed, :finished) = message;
      if (!off.isCompleted) {
        out.add(VmapRegionProgress._(done, total, bytes, failed, region));
      }
      if (finished) end();
    }

    Future<void> start() async {
      if (!countOnly) {
        if (_running.containsKey(key)) {
          return end(
            StateError('The region $name is being downloaded already'),
          );
        }
        _running[key] = stop;
        running = true;
      }
      try {
        final made = worker = await startWorker(
          regionMain,
          [job],
          heard,
          onDied: end,
          debugName: 'vmap-offline',
        );
        if (ended.isCompleted) made.close();
      } catch (e) {
        end(e);
      }
    }

    out = StreamController(onListen: () => unawaited(start()), onCancel: stop);
    return out.stream;
  }
}
