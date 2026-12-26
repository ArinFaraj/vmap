import 'dart:convert';
import 'dart:math' as math;

import '../camera/mercator.dart';
import '../platform.dart';
import '../platform/kept_files.dart';

/// A rectangle of the world in degrees, whose west is greater than its east
/// where it crosses the 180th meridian.
class RegionArea {
  const RegionArea(this.west, this.south, this.east, this.north);

  factory RegionArea.of(List<Object?> json) => RegionArea(
    (json[0]! as num).toDouble(),
    (json[1]! as num).toDouble(),
    (json[2]! as num).toDouble(),
    (json[3]! as num).toDouble(),
  );

  final double west, south, east, north;

  List<double> toJson() => [west, south, east, north];

  /// The tiles of zoom [z] over the area and [ring] more around it: the
  /// first column, how many there are, which may run on past the world's
  /// edge, and the first and last row.
  ({int x, int across, int y0, int y1}) at(int z, int ring) {
    final n = 1 << z;
    final first = tileColumn(west, z);
    final last = tileColumn(east, z) + (east < west ? n : 0);
    return (
      x: (first - ring) % n,
      across: math.min(last - first + 1 + 2 * ring, n),
      y0: math.max(tileRow(north, z) - ring, 0),
      y1: math.min(tileRow(south, z) + ring, n - 1),
    );
  }
}

/// The tiles of one source a region keeps: those over its area at zooms
/// [from] to [to], and [ring] more around them.
class RegionTiles {
  const RegionTiles(this.address, this.from, this.to, this.ring);

  factory RegionTiles.of(Map<String, Object?> json) => RegionTiles(
    json['address']! as String,
    json['from']! as int,
    json['to']! as int,
    json['ring']! as int,
  );

  /// What the style gives for the source.
  final String address;
  final int from, to, ring;

  Map<String, Object?> toJson() => {
    'address': address,
    'from': from,
    'to': to,
    'ring': ring,
  };

  bool covers(RegionArea area, int z, int x, int y) {
    if (z < from || z > to) return false;
    final t = area.at(z, ring);
    return y >= t.y0 && y <= t.y1 && (x - t.x) % (1 << z) < t.across;
  }

  Iterable<(int, int, int)> over(RegionArea area) sync* {
    for (var z = from; z <= to; z++) {
      final n = 1 << z;
      final t = area.at(z, ring);
      for (var y = t.y0; y <= t.y1; y++) {
        for (var i = 0; i < t.across; i++) {
          yield (z, (t.x + i) % n, y);
        }
      }
    }
  }
}

/// An area and the tiles kept over it.
typedef RegionCover = ({RegionArea area, List<RegionTiles> tiles});

/// What is written down of a region beside its tiles.
class RegionRecord {
  RegionRecord({
    required this.name,
    required this.area,
    required this.maxZoom,
    required this.sources,
    this.files = const {},
    this.before = const [],
    this.since,
    this.complete = false,
    required this.updated,
    this.tiles = 0,
    this.bytes = 0,
  });

  factory RegionRecord.of(Map<String, Object?> json) => RegionRecord(
    name: json['name']! as String,
    area: RegionArea.of(json['bounds']! as List),
    maxZoom: (json['maxZoom']! as num).toDouble(),
    sources: _tiles(json['sources']),
    files: (json['files']! as List).cast<String>().toSet(),
    before: [
      for (final b in json['before']! as List)
        (
          area: RegionArea.of((b as Map)['bounds']! as List),
          tiles: _tiles(b['sources']),
        ),
    ],
    since: json['since'] as int?,
    complete: json['complete']! as bool,
    updated: json['updated']! as int,
    tiles: json['tiles']! as int,
    bytes: json['bytes']! as int,
  );

  static List<RegionTiles> _tiles(Object? json) => [
    for (final s in json! as List) RegionTiles.of((s as Map).cast()),
  ];

  final String name;
  final RegionArea area;
  final double maxZoom;
  final List<RegionTiles> sources;

  /// The keys of the files it needs beside its tiles.
  Set<String> files;

  /// What it kept before it was asked for differently, let go of once the
  /// download is whole.
  List<RegionCover> before;

  /// Files written before this, in milliseconds, are fetched again.
  final int? since;
  bool complete;
  int updated, tiles, bytes;

  Iterable<RegionCover> get covers => [(area: area, tiles: sources), ...before];

  bool needs(String address, int z, int x, int y) => covers.any(
    (c) =>
        c.tiles.any((t) => t.address == address && t.covers(c.area, z, x, y)),
  );

  static bool sameCover(RegionCover a, RegionCover b) =>
      jsonEncode([a.area.toJson(), a.tiles]) ==
      jsonEncode([b.area.toJson(), b.tiles]);

  String encode() => jsonEncode({
    'name': name,
    'bounds': area.toJson(),
    'maxZoom': maxZoom,
    'sources': sources,
    'files': files.toList(),
    'before': [
      for (final b in before) {'bounds': b.area.toJson(), 'sources': b.tiles},
    ],
    'since': since,
    'complete': complete,
    'updated': updated,
    'tiles': tiles,
    'bytes': bytes,
  });
}

/// The records of the regions in a cache directory.
class RegionRecords {
  RegionRecords(String directory) : at = RegionFiles(directory);

  final RegionFiles at;

  Future<List<RegionRecord>> all() async => [
    for (final name in filesIn(at.regions))
      if (name.endsWith('.json')) ?await _read('${at.regions}/$name'),
  ];

  Future<RegionRecord?> named(String name) => _read(at.region(name));

  Future<RegionRecord?> _read(String file) async {
    if (!fileExists(file)) return null;
    try {
      final json = jsonDecode(utf8.decode(await readFile(file)));
      return RegionRecord.of(json as Map<String, Object?>);
    } catch (_) {
      return null;
    }
  }

  Future<void> write(RegionRecord record) => writeFile(
    at.region(record.name),
    utf8.encode(record.encode()),
    flush: true,
  );

  /// The records beside that of [name], or null when one cannot be read, and
  /// so what its region needs is not known.
  Future<List<RegionRecord>?> _others(String name) async {
    final own = at.region(name);
    final others = <RegionRecord>[];
    for (final entry in filesIn(at.regions)) {
      final file = '${at.regions}/$entry';
      if (!entry.endsWith('.json') || file == own) continue;
      final record = await _read(file);
      if (record == null) return null;
      others.add(record);
    }
    return others;
  }

  /// Deletes the region called [name] with every file no other region needs.
  /// Files beside the tiles stay for later while another is incomplete, as
  /// its download has yet to write down which it needs.
  Future<void> delete(String name) async {
    final file = at.region(name);
    if (!fileExists(file)) return;
    final record = await _read(file);
    if (record != null && record.complete) {
      // Known to be in pieces, should the app stop half way. A full disk has
      // no room to say so.
      try {
        await write(record..complete = false);
      } catch (_) {}
    }
    final others = await _others(name);
    if (record != null && others != null) {
      await _release(record.covers, others);
    }
    await deleteFile(file);
    if (others != null && others.every((r) => r.complete)) {
      await _sweep(others);
    }
  }

  /// Lets go of what the region called [name] kept before it was asked for
  /// differently, once it is whole.
  Future<void> settle(String name) async {
    final record = await named(name);
    if (record == null || !record.complete || record.before.isEmpty) return;
    final others = await _others(name);
    if (others == null) return;
    final before = record.before;
    record.before = const [];
    await _release(before, [record, ...others]);
    await write(record);
  }

  Future<void> _release(
    Iterable<RegionCover> covers,
    List<RegionRecord> others,
  ) async {
    for (final (:area, :tiles) in covers) {
      for (final source in tiles) {
        final folder = at.tiles(source.address);
        final sharing = [
          for (final r in others)
            if (r.covers.any(
              (c) => c.tiles.any((t) => t.address == source.address),
            ))
              r,
        ];
        if (sharing.isEmpty) {
          final name = folder.substring(folder.lastIndexOf('/') + 1);
          await deleteCached(at.root, (entry) => entry == name);
          continue;
        }
        for (final (z, x, y) in source.over(area)) {
          if (sharing.any((r) => r.needs(source.address, z, x, y))) continue;
          await deleteFile(RegionFiles.tile(folder, z, x, y));
          deleteIfEmpty('$folder/$z/$x');
        }
      }
    }
  }

  /// Deletes the files beside tiles that none of [records] names.
  Future<void> _sweep(List<RegionRecord> records) async {
    final needed = {for (final r in records) ...r.files};
    for (final file in filesIn(at.files)) {
      if (!needed.contains(file)) await deleteFile('${at.files}/$file');
    }
  }
}
