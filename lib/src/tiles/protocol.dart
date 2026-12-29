/// What passes between the tile pool and its workers. Each message crosses
/// as a list of plain values, which an isolate port and a browser worker
/// both carry, and is read back into one of the types here.
library;

import 'dart:typed_data';

import 'package:flutter/foundation.dart' show listEquals;

import '../options.dart';
import '../platform.dart';
import '../style/json_equals.dart';
import '../style/style_model.dart' show TileCover;
import 'built_tile.dart';
import 'tile_id.dart';

/// What every source of a style is built with. The data of its GeoJSON
/// sources is left out of the [style]; each goes with its own
/// [WorkerSetup].
class TileLook {
  const TileLook({
    required this.style,
    this.nameKeys,
    this.zoomOffset = 0,
    this.fonts,
    this.families,
  });

  factory TileLook.fromWire(List<Object?> wire) => TileLook(
    style: (wire[0]! as Map).cast<String, Object?>(),
    nameKeys: (wire[1] as List?)?.cast<String>(),
    zoomOffset: (wire[2]! as num).toDouble(),
    fonts: (wire[3] as List?)?.cast<Uint8List>(),
    families: (wire[4] as List?)?.cast<String>(),
  );

  final Map<String, Object?> style;
  final List<String>? nameKeys;
  final double zoomOffset;

  /// The fonts labels are shaped with, or null to leave shaping to the page.
  final List<Uint8List>? fonts;

  /// The family of each of [fonts].
  final List<String>? families;

  /// [document] without the data of its GeoJSON sources.
  static Map<String, Object?> withoutData(Map<String, Object?> document) {
    bool holds(Object? source) =>
        source is Map && source['type'] == 'geojson' && source['data'] is Map;
    final sources = document['sources'];
    if (sources is! Map || !sources.values.any(holds)) return document;
    return {
      ...document,
      'sources': {
        for (final MapEntry(:key, :value) in sources.entries)
          '$key': holds(value)
              ? {...value as Map, 'data': const <String, Object?>{}}
              : value,
      },
    };
  }

  bool same(TileLook other) =>
      zoomOffset == other.zoomOffset &&
      listEquals(nameKeys, other.nameKeys) &&
      listEquals(fonts, other.fonts) &&
      listEquals(families, other.families) &&
      jsonEquals(style, other.style);

  List<Object?> toWire() => [style, nameKeys, zoomOffset, fonts, families];
}

/// What a worker is given to build the tiles of one source.
class WorkerSetup {
  const WorkerSetup({
    required this.template,
    required this.config,
    required this.look,
    required this.source,
    this.data,
    this.gpu = false,
    this.cover = const TileCover(),
  });

  factory WorkerSetup.fromWire(List<Object?> wire) => WorkerSetup(
    template: wire[0]! as String,
    config: VmapNetworkOptions(
      cacheDirectory: wire[1] as String?,
      userAgent: wire[2]! as String,
      headers: (wire[3]! as Map).cast<String, String>(),
      maxCacheBytes: wire[4] as int?,
    ),
    look: switch (wire[5]) {
      final List<Object?> look => TileLook.fromWire(look),
      _ => null,
    },
    source: wire[6]! as int,
    data: wire[7],
    gpu: wire[8]! as bool,
    cover: TileCover.fromWire(wire[9]! as List),
  );

  /// The addresses of the tiles, `geojson` for data the style holds, a
  /// `pmtiles://` archive, or empty until a [UseTemplate] gives it.
  final String template;

  /// Which tiles the source's TileJSON says there are.
  final TileCover cover;

  /// How the tiles are fetched and kept.
  final VmapNetworkOptions config;

  /// The style, or null for the one the worker was given last.
  final TileLook? look;

  /// Which of the style's sources the worker builds.
  final int source;

  /// The data of a GeoJSON source, or its address.
  final Object? data;

  /// Whether workers build each tile for the GPU renderer, not the canvas.
  final bool gpu;

  /// This setup for a worker whose last look [known] is.
  List<Object?> toWire({TileLook? known}) => [
    template,
    config.cacheDirectory,
    config.userAgent,
    config.headers,
    config.maxCacheBytes,
    identical(look, known) ? null : look?.toWire(),
    source,
    data,
    gpu,
    cover.toWire(),
  ];
}

/// What a worker is asked.
sealed class WorkerRequest {
  const WorkerRequest(this.job);

  static WorkerRequest fromWire(List<Object?> wire) {
    final job = wire[0]! as int;
    TileId tile() => TileId(wire[2]! as int, wire[3]! as int, wire[4]! as int);
    double number(int i) => (wire[i]! as num).toDouble();
    return switch (wire[1]) {
      'build' => BuildTile(
        job,
        tile().at(wire[6]! as int),
        maxZoom: wire[5]! as int,
        parts: TileParts.values[wire[7]! as int],
      ),
      'find' => FindInTile(
        job,
        tile(),
        x: number(5),
        y: number(6),
        radius: number(7),
        styleZoom: number(8),
        box: wire[9] == null ? null : (number(9), number(10)),
        pixel: number(11),
      ),
      'cluster' => AskCluster(
        job,
        ClusterQuestion.values.byName(wire[2]! as String),
        clusterId: wire[3]! as int,
        limit: wire[4]! as int,
        offset: wire[5]! as int,
      ),
      'cancel' => CancelTile(job),
      'canvas' => const BuildForCanvas(),
      'template' => UseTemplate(
        wire[2]! as String,
        TileCover.fromWire(wire[3]! as List),
      ),
      'fetched' => Fetched(wire[2]! as String, wire[3] as Uint8List?),
      'states' => UseStates(job, [
        for (final pair in wire[2]! as List)
          ((pair as List)[0], (pair[1]! as Map).cast<String, Object?>()),
      ]),
      final kind => throw ArgumentError('No worker request is called $kind'),
    };
  }

  /// Pairs the answer with the question.
  final int job;

  List<Object?> toWire();
}

/// How much of a tile a worker builds: all of it, all but its buildings,
/// its buildings alone, for a tile that is here without them, or its labels
/// alone.
enum TileParts {
  whole,
  ground,
  buildings,
  labels;

  bool get hasBuildings => this == whole || this == buildings;
  bool get hasGround => this == whole || this == ground;
  bool get hasLabels => this != buildings;
}

/// Build a tile's meshes and labels.
final class BuildTile extends WorkerRequest {
  const BuildTile(
    super.job,
    this.tile, {
    required this.maxZoom,
    this.parts = TileParts.whole,
  });

  final TileParts parts;

  final TileId tile;

  /// The deepest zoom the source has tiles for.
  final int maxZoom;

  @override
  List<Object?> toWire() => [
    job,
    'build',
    tile.z,
    tile.x,
    tile.y,
    maxZoom,
    tile.over,
    parts.index,
  ];
}

/// Calls off building the tile of [job], whose download is aborted unless
/// another tile being built needs it too. Answered as the build is: built
/// if it got that far, failed otherwise.
final class CancelTile extends WorkerRequest {
  const CancelTile(super.job);

  @override
  List<Object?> toWire() => [job, 'cancel'];
}

/// Build tiles for the canvas from now on. Not answered.
final class BuildForCanvas extends WorkerRequest {
  const BuildForCanvas() : super(0);

  @override
  List<Object?> toWire() => [job, 'canvas'];
}

/// The tile address a worker fetches from, which a worker started before
/// the source's TileJSON answered waits for. Not answered.
final class UseTemplate extends WorkerRequest {
  const UseTemplate(this.template, [this.cover = const TileCover()]) : super(0);

  final String template;

  /// Which tiles the TileJSON says there are.
  final TileCover cover;

  @override
  List<Object?> toWire() => [job, 'template', template, cover.toWire()];
}

/// The bytes at an address a worker asked the page for, null when the
/// server has none or they could not be fetched. Not answered.
final class Fetched extends WorkerRequest {
  const Fetched(this.url, this.bytes) : super(0);

  final String url;
  final Uint8List? bytes;

  @override
  List<Object?> toWire() => [job, 'fetched', url, bytes];
}

/// The state the app gave each feature, which buildings are built from.
/// A worker takes it in turn with its other requests and does not answer.
final class UseStates extends WorkerRequest {
  const UseStates(super.job, this.states);

  /// Each feature's id and its state. In pairs, not a map, so an id keeps
  /// its type through a browser worker.
  final List<(Object?, Map<String, Object?>)> states;

  @override
  List<Object?> toWire() => [
    job,
    'states',
    [
      for (final (id, state) in states) [id, state],
    ],
  ];
}

/// The features a style draws near a point of a tile, or touching a box
/// around it.
final class FindInTile extends WorkerRequest {
  const FindInTile(
    super.job,
    this.tile, {
    required this.x,
    required this.y,
    required this.radius,
    required this.styleZoom,
    this.pixel = 0,
    this.box,
  });

  final TileId tile;

  /// In tile units.
  final double x;
  final double y;
  final double radius;
  final double styleZoom;

  /// The tile units a logical pixel spans, for circles and lines to be found
  /// by their size, or 0.
  final double pixel;

  /// Half the width and half the height of the box, in tile units, when
  /// the features touching it are wanted instead of those near the point.
  final (double, double)? box;

  @override
  List<Object?> toWire() => [
    job,
    'find',
    tile.z,
    tile.x,
    tile.y,
    x,
    y,
    radius,
    styleZoom,
    box?.$1,
    box?.$2,
    pixel,
  ];
}

enum ClusterQuestion { zoom, children, leaves }

/// Something about one cluster of a clustered GeoJSON source.
final class AskCluster extends WorkerRequest {
  const AskCluster(
    super.job,
    this.question, {
    required this.clusterId,
    this.limit = 0,
    this.offset = 0,
  });

  final ClusterQuestion question;
  final int clusterId;

  /// Which of a cluster's points, for [ClusterQuestion.leaves].
  final int limit;
  final int offset;

  @override
  List<Object?> toWire() => [
    job,
    'cluster',
    question.name,
    clusterId,
    limit,
    offset,
  ];
}

/// What a worker answers.
sealed class WorkerReply {
  const WorkerReply(this.job);

  static WorkerReply fromWire(List<Object?> wire) {
    final job = wire[0]! as int;
    final body = wire[2];
    return switch (wire[1]) {
      'built' => TileBuilt(job, BuiltTile.fromMessage(body! as List<Object?>)),
      'failed' => switch (body! as List) {
        [final String message, final bool corrupt, final bool unanswered] =>
          TileNotBuilt(
            job,
            TileFailure(message, corrupt: corrupt, unanswered: unanswered),
          ),
        _ => throw FormatException('A failure the worker cannot send: $body'),
      },
      'found' => FeaturesFound(job, [
        for (final hit in body! as List) TileHit.fromWire(hit! as List),
      ]),
      'fetch' => FetchWanted(body! as String),
      'kept' => TileKept(body! as int),
      'read' => DataRead(switch (body as List?) {
        null => null,
        [final int status, final String url] => HttpFailure(status, url),
        [final String message] => TileFailure(message, corrupt: false),
        _ => throw FormatException('A failure the worker cannot send: $body'),
      }),
      'labels' => switch (body! as List) {
        [final int z, final int x, final int y, final int over, final List b] =>
          TileRelabeled(
            TileId(z, x, y).at(over),
            BuiltTile.fromMessage(b.cast()),
          ),
        _ => throw ArgumentError('A labels reply needs a tile and labels'),
      },
      'zoom' => ClusterZoom(job, body as int?),
      'members' => ClusterMembers(job, [
        for (final member in body! as List)
          if (member case [
            final num x,
            final num y,
            final Map<Object?, Object?> props,
          ])
            ClusterMember(x.toDouble(), y.toDouble(), props.cast()),
      ]),
      final kind => throw ArgumentError('No worker reply is called $kind'),
    };
  }

  final int job;

  List<Object?> toWire();
}

/// An address whose bytes a worker needs, a glyph range or a sprite index,
/// which the page fetches once for every worker and answers with
/// [Fetched].
final class FetchWanted extends WorkerReply {
  const FetchWanted(this.url) : super(0);

  final String url;

  @override
  List<Object?> toWire() => [job, 'fetch', url];
}

/// A tile of so many [bytes] went into the cache directory.
final class TileKept extends WorkerReply {
  const TileKept(this.bytes) : super(0);

  final int bytes;

  @override
  List<Object?> toWire() => [job, 'kept', bytes];
}

/// The GeoJSON at the source's address was read, or why it was not.
final class DataRead extends WorkerReply {
  const DataRead(this.failure) : super(0);

  final Object? failure;

  @override
  List<Object?> toWire() => [
    job,
    'read',
    switch (failure) {
      null => null,
      HttpFailure(:final status, :final url) => [status, url],
      final other => ['$other'],
    },
  ];
}

/// A tile's labels, sent after the tile itself when the glyph ranges they
/// are measured with arrived only once the tile had been sent without
/// them: its roads and buildings show without waiting for its names.
final class TileRelabeled extends WorkerReply {
  const TileRelabeled(this.tile, this.labels) : super(0);

  final TileId tile;

  /// A built tile holding only the labels.
  final BuiltTile labels;

  @override
  List<Object?> toWire() => [
    job,
    'labels',
    [tile.z, tile.x, tile.y, tile.over, labels.toMessage()],
  ];
}

/// How building a tile ended.
sealed class TileOutcome extends WorkerReply {
  const TileOutcome(super.job);
}

final class TileBuilt extends TileOutcome {
  const TileBuilt(super.job, this.tile);

  final BuiltTile tile;

  @override
  List<Object?> toWire() => [job, 'built', tile.toMessage()];
}

/// Why a tile could not be built, as text, since it crosses from a worker.
/// A [corrupt] tile's data could not be read, so asking for it again soon
/// will not help.
final class TileFailure {
  const TileFailure(
    this.message, {
    required this.corrupt,
    this.unanswered = false,
  });

  final String message;
  final bool corrupt;

  /// No server answered, as without a network.
  final bool unanswered;

  @override
  String toString() => message;
}

final class TileNotBuilt extends TileOutcome {
  const TileNotBuilt(super.job, this.failure);

  final TileFailure failure;

  @override
  List<Object?> toWire() => [
    job,
    'failed',
    [failure.message, failure.corrupt, failure.unanswered],
  ];
}

final class FeaturesFound extends WorkerReply {
  const FeaturesFound(super.job, this.hits);

  final List<TileHit> hits;

  @override
  List<Object?> toWire() => [
    job,
    'found',
    [for (final hit in hits) hit.toWire()],
  ];
}

/// The zoom a cluster comes apart at, or null when there is no such
/// cluster.
final class ClusterZoom extends WorkerReply {
  const ClusterZoom(super.job, this.zoom);

  final int? zoom;

  @override
  List<Object?> toWire() => [job, 'zoom', zoom];
}

final class ClusterMembers extends WorkerReply {
  const ClusterMembers(super.job, this.members);

  final List<ClusterMember> members;

  @override
  List<Object?> toWire() => [
    job,
    'members',
    [
      for (final m in members) [m.x, m.y, m.properties],
    ],
  ];
}

/// A point or a smaller cluster inside a cluster.
class ClusterMember {
  const ClusterMember(this.x, this.y, this.properties);

  /// As fractions of the world.
  final double x;
  final double y;
  final Map<String, Object?> properties;
}

/// A feature a lookup found in one tile.
class TileHit {
  const TileHit({
    required this.order,
    required this.sourceLayer,
    required this.geometryType,
    required this.layers,
    required this.properties,
    this.rings = const [],
    this.past = 0,
  });

  factory TileHit.fromWire(List<Object?> wire) => TileHit(
    order: wire[0]! as int,
    sourceLayer: wire[1]! as String,
    geometryType: wire[2]! as String,
    layers: (wire[3]! as List).cast<String>(),
    properties: (wire[4]! as Map).cast<String, Object?>(),
    rings: (wire[5]! as List).cast<Float64List>(),
    past: (wire[6]! as num).toDouble(),
  );

  /// The highest place among the style layers drawing it, for putting the
  /// hits of several tiles in order.
  final int order;
  final String sourceLayer;

  /// `Point`, `LineString` or `Polygon`.
  final String geometryType;

  /// The ids of the style layers that draw it, topmost first.
  final List<String> layers;

  /// Its tags, with its id under `$id` when it has one.
  final Map<String, Object?> properties;

  /// Its points, lines or rings, x and y in turn, in units of which the
  /// tile is 4096 across.
  final List<Float64List> rings;

  /// How far the place asked about is past its edge, in the same units, and
  /// 0 on it.
  final double past;

  List<Object?> toWire() => [
    order,
    sourceLayer,
    geometryType,
    layers,
    properties,
    rings,
    past,
  ];
}
