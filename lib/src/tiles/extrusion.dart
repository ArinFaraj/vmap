import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'building_index.dart';
import 'covered_walls.dart';
import '../style/expr.dart';
import '../terrain/terrain.dart' show perMetreAt;
import '../platform.dart';
import 'round_corners.dart';
import '../style/style_model.dart';
import '../camera/subdivide.dart';
import 'built_tile.dart';
import 'gpu_geometry.dart';
import 'tiles.dart' show TileDraw;
import '../camera/view.dart';
import 'triangulate.dart';
import 'typed_buffer.dart';

/// One tile's buildings of one `fill-extrusion` bucket: their walls, roofs,
/// heights and colours, in tile units.
///
/// Every wall and roof is in [vertices], ready for the GPU,
/// [floatsPerVertex] floats a vertex, every one exact, so OpenGL ES 2
/// shaders, which have no integers, unpack them:
/// - x, as [GpuGeometry.packPosition] codes it, and above it the wall's
///   gradient in 127ths, all of it negative on a wall without windows;
/// - y the same way, and above it the low 7 bits of the way the wall faces,
///   all of it negative when that has its highest bit, the tenth;
/// - the height in metres. On a building with an opacity of its own, minus
///   the height in eighths of a metre plus 2^14 times the opacity in 1023rds,
///   all that over eight. On a wall with windows, minus the height in
///   eighths of a metre plus 2^14 times what [_BuildingWriter.reach] gives,
///   all that over eight;
/// - the colour as red plus 256 green plus 65536 blue, from 0 to 255 each,
///   or for a patterned building minus one, minus how far round it the
///   wall's end is in eighths of a tile unit, and minus the index of its
///   pattern times 2^18;
/// - the middle of its polygon, which raised ground lifts it from, x and y
///   in fours of a tile unit plus 512, the second times 2048, and above
///   them the 2 bits left of the way the wall faces. With windows, the
///   lowest 3 bits of x and y are the building's own number instead.
///
/// The way a wall faces is its outward normal's angle, one more than how
/// many of [turns] it is round from x towards y, and zero on a roof.
///
/// [indices] are their triangles, three each: a wall is two triangles over
/// its four corners, a roof shares its points. Both are empty for a
/// renderer that draws buildings from [walls].
class BuiltExtrusion extends GpuGeometry {
  BuiltExtrusion(
    this.bucket,
    this.walls,
    this.roof,
    this.roofIndices,
    this.info,
    super.vertices,
    super.indices,
    this.index, [
    this.patterns = const [],
    Int32List? pieces,
  ]) : pieces =
           pieces ??
           (indices.isEmpty
               ? Int32List(0)
               : Int32List.fromList([0, 0, indices.length]));

  /// The triangles in as many draws as it takes for 16 bit indices to name
  /// their vertices: for each its first vertex, which its indices count
  /// from, its first index and how many indices it has.
  final Int32List pieces;

  /// The buildings by where they stand, for what hides labels.
  final BuildingIndex index;

  int get vertexCount => vertexBytes ~/ (floatsPerVertex * 4);

  static const floatsPerVertex = 5;

  /// How many ways a wall can face, the four along the axes among them.
  static const turns = 1020;

  /// The sprite images the buildings are covered in.
  final List<String> patterns;

  final int bucket;

  /// x0, y0, x1, y1 per wall, each building's walls together, outer rings
  /// clockwise on screen so a wall's outside is to its left.
  final Float32List walls;

  /// Roof points as x, y, for the canvas: empty where [vertices] hold them.
  final Float32List roof;

  /// Roof triangles, three indices into [roof] each.
  final Float32List roofIndices;

  /// Per building: height and base in metres, centre x and y, first wall
  /// and wall count, first roof index and index count, and red, green, blue
  /// and alpha from 0 to 1.
  final Float32List info;

  static const stride = 12;
  int get count => info.length ~/ stride;

  List<Object?> toMessage() => [
    bucket,
    pack(walls),
    pack(roof),
    pack(roofIndices),
    pack(info),
    pack(vertices),
    pack(indices),
    pack(index.bounds),
    pack(index.cellStart),
    pack(index.cellItems),
    pack(index.cellTallest),
    patterns,
    indexSize,
    pieces,
  ];

  static BuiltExtrusion fromMessage(List<Object?> m) {
    return BuiltExtrusion(
      m[0]! as int,
      ownFloats(unpackFloats(m[1]!)),
      unpackFloats(m[2]!),
      unpackFloats(m[3]!),
      ownFloats(unpackFloats(m[4]!)),
      unpackFloats(m[5]!),
      unpackIndices(m[6]!, m[12]! as int),
      BuildingIndex(
        ownFloats(unpackFloats(m[7]!)),
        ownFloats(unpackFloats(m[8]!)),
        ownFloats(unpackFloats(m[9]!)),
        ownFloats(unpackFloats(m[10]!)),
      ),
      (m[11]! as List).cast<String>(),
      ownInts(m[13]! as Int32List),
    );
  }
}

/// Collects buildings for one bucket while a tile is built.
class ExtrusionBuilder {
  ExtrusionBuilder(
    this.bucket, {
    this.light = const ExtrusionLight(),
    this.gradient = true,
    this.windowed,
  });

  final int bucket;

  /// What the walls and roofs are shaded by, and whether walls darken
  /// towards their feet.
  final ExtrusionLight light;
  final bool gradient;

  /// How many tile units a metre takes, where the walls have windows, which
  /// two walls in one plane would show by turns: only what no other wall
  /// covers is drawn then. Null where they have none.
  final double? windowed;

  final _walls = DoubleBuffer(4096);
  final _roof = DoubleBuffer(4096);
  final _indices = DoubleBuffer(4096);
  final _info = DoubleBuffer(4096);
  final _ring = DoubleBuffer();
  final _normals = DoubleBuffer(4096);
  final _edges = DoubleBuffer(4096);

  /// For each wall, 1 where it is too narrow for a window and stands out
  /// from the walls beside it, as the ribs of a front do. From afar such a
  /// wall is a line of single pixels, and lit windows on it would sparkle.
  final _bare = DoubleBuffer(4096);
  Float64List _perps = Float64List(256);

  /// The middle of the polygon each wall, and each roof corner, belongs
  /// to, as MapLibre's `a_centroid`: the mean of its rings' corners in
  /// whole tile units, where raised ground lifts the building from.
  final _wallMiddles = DoubleBuffer(4096);
  final _roofMiddles = DoubleBuffer(4096);
  final List<int> _patternOf = [];

  /// What each building's heights are lowered by to hold its opacity.
  final _opacities = DoubleBuffer();
  final List<String> _patterns = [];

  /// Adds one feature: rings of x, y pairs in tile units between the point
  /// indices of [starts] and [ends], its corners rounded [rounding] tile
  /// units, its walls and roof covered in the sprite [pattern] when given.
  ///
  /// In a tile cut from one [cut] times as wide, [middles] holds the mean
  /// corner of each ring before that, as [CutFeature.middles].
  void add(
    Float64List coords,
    List<int> starts,
    List<int> ends,
    double height,
    double base,
    Rgba color, {
    double? opacity,
    double rounding = 0,
    String? pattern,
    int cut = 1,
    List<double>? middles,
  }) {
    // As MapLibre, a building no taller than its base still has its roof.
    if (height < base) return;
    var polygonStart = -1;
    final ring = _ring..clear();
    final holes = <int>[];
    final wallsFrom = _walls.length ~/ 4;
    final roofFrom = _indices.length;
    var sx = 0.0, sy = 0.0, area = 0.0;
    var middleX = 0.0, middleY = 0.0, corners = 0;
    var polygonWalls = _walls.length ~/ 4;
    var (seedX, seedY) = (0.0, 0.0);

    void roof() {
      if (corners > 0) {
        final mx = windowed == null
            ? (middleX / corners).floorToDouble()
            : seedX;
        final my = windowed == null
            ? (middleY / corners).floorToDouble()
            : seedY;
        for (var w = polygonWalls; w < _walls.length ~/ 4; w++) {
          _wallMiddles.add2(mx, my);
        }
        if (polygonStart >= 0 && ring.length >= 6) {
          for (var v = 0; v < ring.length ~/ 2; v++) {
            _roofMiddles.add2(mx, my);
          }
        }
      }
      middleX = middleY = 0;
      corners = 0;
      polygonWalls = _walls.length ~/ 4;
      if (polygonStart < 0 || ring.length < 6) {
        ring.clear();
        holes.clear();
        polygonStart = -1;
        return;
      }
      final tris = triangulate(
        Float64List.sublistView(ring.data, 0, ring.length),
        holes,
      );
      final at = _roof.length ~/ 2;
      _roof.addBuffer(ring);
      for (final t in tris) {
        _indices.add((at + t).toDouble());
      }
      ring.clear();
      holes.clear();
      polygonStart = -1;
    }

    for (var r = 0; r < starts.length; r++) {
      final start = starts[r], end = ends[r];
      var count = end - start;
      if (count < 3) continue;
      if (coords[start * 2] == coords[(end - 1) * 2] &&
          coords[start * 2 + 1] == coords[(end - 1) * 2 + 1]) {
        count--;
      }
      final given = count;
      var pts = coords, o = start * 2;
      if (rounding > 0) {
        pts = roundRing(
          Float64List.sublistView(coords, o, o + count * 2),
          rounding,
        );
        o = 0;
        count = pts.length ~/ 2;
      }
      var a = 0.0;
      for (var i = 0; i < count; i++) {
        final j = i + 1 == count ? 0 : i + 1;
        a +=
            pts[o + i * 2] * pts[o + j * 2 + 1] -
            pts[o + j * 2] * pts[o + i * 2 + 1];
      }
      if (a.abs() < 1) continue;
      final outer = a > 0;
      if (outer) {
        roof();
        polygonStart = 0;
        area += a;
        if (windowed != null) {
          var x = 0.0, y = 0.0;
          if (middles == null) {
            for (var i = start; i < start + given; i++) {
              x += coords[i * 2];
              y += coords[i * 2 + 1];
            }
            x /= given;
            y /= given;
          } else {
            x = middles[r * 2];
            y = middles[r * 2 + 1];
          }
          (seedX, seedY) = _seeded(x, y, cut, height);
        }
        for (var i = 0; i < count; i++) {
          sx += pts[o + i * 2] * a / count;
          sy += pts[o + i * 2 + 1] * a / count;
        }
      } else if (polygonStart >= 0) {
        holes.add(ring.length ~/ 2);
      } else {
        continue;
      }
      for (var i = 0; i < count; i++) {
        middleX += pts[o + i * 2];
        middleY += pts[o + i * 2 + 1];
      }
      corners += count;
      if (_perps.length < count * 2) _perps = Float64List(count * 4);
      final perps = _perps..fillRange(0, count * 2, 0);
      for (var i = 0; i < count; i++) {
        final x = pts[o + i * 2], y = pts[o + i * 2 + 1];
        ring.add2(x, y);
        final j = i + 1 == count ? 0 : i + 1;
        final x1 = pts[o + j * 2], y1 = pts[o + j * 2 + 1];
        if (isBoundaryEdge(x, y, x1, y1)) continue;
        perps[i * 2] = y1 - y;
        perps[i * 2 + 1] = x - x1;
      }
      final normals = rounding > 0
          ? smoothNormals(Float64List.sublistView(perps, 0, count * 2))
          : null;
      // As MapLibre's side faces: how far along the ring each wall's ends
      // are, which a pattern wraps around the walls by, counted from the
      // end of a wall back to its start and started over past 16384.
      var along = 0.0;
      final bare = windowed == null ? null : _narrow(perps, count, windowed!);
      for (var i = 0; i < count; i++) {
        final nx = perps[i * 2], ny = perps[i * 2 + 1];
        if (nx == 0 && ny == 0) continue;
        _bare.add(bare != null && bare[i] ? 1 : 0);
        final j = i + 1 == count ? 0 : i + 1;
        _walls.add4(
          pts[o + i * 2],
          pts[o + i * 2 + 1],
          pts[o + j * 2],
          pts[o + j * 2 + 1],
        );
        final length = math.sqrt(nx * nx + ny * ny);
        if (along + length > 16384) along = 0;
        final end = (along * 2).roundToDouble() / 2;
        along += length;
        _edges.add2((along * 2).roundToDouble() / 2, end);
        if (normals != null) {
          _normals.add4(
            normals[i * 4],
            normals[i * 4 + 1],
            normals[i * 4 + 2],
            normals[i * 4 + 3],
          );
        } else {
          final l = math.sqrt(nx * nx + ny * ny);
          _normals.add4(nx / l, ny / l, nx / l, ny / l);
        }
      }
    }
    roof();
    final walls = _walls.length ~/ 4 - wallsFrom;
    if (walls == 0 || area == 0) return;
    var patternIndex = -1;
    if (pattern != null) {
      patternIndex = _patterns.indexOf(pattern);
      if (patternIndex < 0) {
        patternIndex = _patterns.length;
        _patterns.add(pattern);
      }
    }
    _patternOf.add(patternIndex);
    _opacities.add(
      opacity == null || windowed != null
          ? 0
          : math.max(1, (opacity * 1023).round()) * 2048.0,
    );
    _info
      ..add4(height, base, sx / area, sy / area)
      ..add4(
        wallsFrom.toDouble(),
        walls.toDouble(),
        roofFrom.toDouble(),
        (_indices.length - roofFrom).toDouble(),
      )
      // As MapLibre, the colour's alpha darkens it and is dropped:
      // fill-extrusion-opacity alone sees through buildings.
      ..add4(color.r * color.a, color.g * color.a, color.b * color.a, 1);
  }

  /// Which of a ring's [count] walls, by the normals in [perps] as long as
  /// they are, belong to a front under four metres wide. Walls that turn
  /// by less than 30 degrees, as around a tower, are one front.
  static List<bool> _narrow(Float64List perps, int count, double metre) {
    final lengths = List<double>.generate(count, (i) {
      final x = perps[i * 2], y = perps[i * 2 + 1];
      return math.sqrt(x * x + y * y);
    });
    bool bends(int i, int j) {
      final dot =
          perps[i * 2] * perps[j * 2] + perps[i * 2 + 1] * perps[j * 2 + 1];
      return dot < 0.866 * lengths[i] * lengths[j];
    }

    final narrow = List<bool>.filled(count, false);
    var first = 0;
    while (first < count && !bends(first == 0 ? count - 1 : first - 1, first)) {
      first++;
    }
    if (first == count) return narrow;
    for (var i = 0; i < count;) {
      var width = lengths[(first + i) % count], n = 1;
      while (i + n < count &&
          !bends((first + i + n - 1) % count, (first + i + n) % count)) {
        width += lengths[(first + i + n) % count];
        n++;
      }
      if (width < 4 * metre) {
        for (var k = i; k < i + n; k++) {
          narrow[(first + k) % count] = true;
        }
      }
      i += n;
    }
    return narrow;
  }

  /// The middle to write for a building with windows about ([x], [y]). Its
  /// windows are placed from it and drawn by the number in it, so both are
  /// the same in every tile the building is in, however deep: the nearest
  /// point of a grid 32 units of the tile it was [cut] from wide, and past
  /// it a number from 0 to 7, in fours of a tile unit, on each axis.
  static (double, double) _seeded(double x, double y, int cut, double height) {
    final grid = 32.0 * cut;
    final gx = (x / grid + 0.5).floor(), gy = (y / grid + 0.5).floor();
    final dx = (x / cut).floor() - gx * 32 + 16;
    final dy = (y / cut).floor() - gy * 32 + 16;
    final seed = (dx * 37 + dy * 101 + height.round() * 59) ~/ 3 % 64;
    double at(int g) => (g * grid).clamp(-2048, 6112).toDouble();
    return (at(gx) + seed % 8 * 4, at(gy) + seed ~/ 8 * 4);
  }

  /// The buildings collected. Without [vertices] they carry no vertices
  /// for the GPU, for a renderer that draws them from their walls. With
  /// [cells], the triangles are cut along a grid that many cells across the
  /// tile, as MapLibre subdivides buildings for the globe.
  BuiltExtrusion? finish({int cells = 0, bool vertices = true}) {
    if (_info.isEmpty) return null;
    final walls = _walls.toFloat32List(), info = _info.toFloat32List();
    final writer = !vertices
        ? _BuildingWriter(0, 0)
        : cells > 0
        ? _cut(cells)
        : _write();
    return BuiltExtrusion(
      bucket,
      walls,
      vertices ? Float32List(0) : _roof.toFloat32List(),
      vertices ? Float32List(0) : _indices.toFloat32List(),
      info,
      writer.out.takeVertices(),
      writer.takeIndices(),
      BuildingIndex.of(walls, info),
      List.of(_patterns),
      writer.pieces(),
    );
  }

  /// The parts of the walls to draw, as [CoveredWalls.parts] gives them:
  /// all of each without [windows].
  Float64List _parts() {
    final walls = _walls.length ~/ 4;
    final feet = Float64List(walls), tops = Float64List(walls);
    for (var i = 0; i < _info.length; i += BuiltExtrusion.stride) {
      final first = _info[i + 4].toInt(), end = first + _info[i + 5].toInt();
      feet.fillRange(first, end, _info[i + 1]);
      tops.fillRange(first, end, _info[i]);
    }
    final metre = windowed;
    if (metre != null && _patterns.isEmpty) {
      return CoveredWalls(_walls.toFloat32List(), feet, tops, metre).parts();
    }
    final parts = Float64List(walls * 5);
    for (var i = 0; i < walls; i++) {
      parts
        ..[i * 5] = i.toDouble()
        ..[i * 5 + 2] = 1
        ..[i * 5 + 3] = feet[i]
        ..[i * 5 + 4] = tops[i];
    }
    return parts;
  }

  _BuildingWriter _write() {
    final metre = windowed;
    final parts = _parts();
    var triangles = parts.length ~/ 5 * 6;
    for (var i = 0; i < _info.length; i += BuiltExtrusion.stride) {
      triangles += _info[i + 7].toInt();
    }
    final writer = _BuildingWriter(
      parts.length ~/ 5 * 4 + _roof.length ~/ 2,
      triangles,
      pieced: true,
    );
    final roofVertex = Int32List(_roof.length ~/ 2)
      ..fillRange(0, _roof.length ~/ 2, -1);
    var part = 0;
    for (var i = 0; i < _info.length; i += BuiltExtrusion.stride) {
      double level(double z) => metre == null ? z : _eighths(z);
      final own = _opacities[i ~/ BuiltExtrusion.stride];
      final top = _info[i], bottom = _info[i + 1];
      final pattern = _patternOf[i ~/ BuiltExtrusion.stride] + 1;
      final rgb = pattern > 0 ? 0.0 : _rgb(i);
      double shade(double z) => light.gradient(
        t: top > bottom ? (z - bottom) / (top - bottom) : 0,
        base: bottom,
        height: top,
        on: gradient,
      );
      final low = shade(bottom),
          high = light.gradient(t: 1, base: bottom, height: top, on: gradient);
      final wallsEnd = _info[i + 4] + _info[i + 5];
      for (; part < parts.length && parts[part] < wallsEnd; part += 5) {
        final j = parts[part].toInt();
        final from = parts[part + 1], to = parts[part + 2];
        final foot = parts[part + 3], head = parts[part + 4];
        var x0 = _walls[j * 4], y0 = _walls[j * 4 + 1];
        var x1 = _walls[j * 4 + 2], y1 = _walls[j * 4 + 3];
        if (x0 == x1 && y0 == y1) continue;
        if (writer.full) {
          writer.startPiece();
          roofVertex.fillRange(0, roofVertex.length, -1);
        }
        final n = j * 4;
        final n0 = _BuildingWriter.turn(_normals[n], _normals[n + 1]);
        final n1 =
            _normals[n] == _normals[n + 2] && _normals[n + 1] == _normals[n + 3]
            ? n0
            : _BuildingWriter.turn(_normals[n + 2], _normals[n + 3]);
        final dx = x1 - x0, dy = y1 - y0;
        if (to < 1) {
          x1 = x0 + dx * to;
          y1 = y0 + dy * to;
        }
        if (from > 0) {
          x0 += dx * from;
          y0 += dy * from;
        }
        final reach = metre == null || _bare[j] == 1
            ? 0
            : _BuildingWriter.reach(x0, y0, x1, y1, metre);
        double tall(double z, int end) => own > 0
            ? _faded(z, own)
            : reach == 0
            ? level(z)
            : -level(z) - (reach + end) * 2048.0;
        final behind = _behind((x0 + x1) / 2, (y0 + y1) / 2);
        if (metre != null && behind > 0) {
          final by = behind * metre / math.sqrt(dx * dx + dy * dy);
          x0 -= dy * by;
          x1 -= dy * by;
          y0 += dx * by;
          y1 += dx * by;
        }
        final e0 = pattern > 0 ? _edges[j * 2] : rgb;
        final e1 = pattern > 0 ? _edges[j * 2 + 1] : rgb;
        final middle = _BuildingWriter.middle(
          _wallMiddles[j * 2],
          _wallMiddles[j * 2 + 1],
        );
        final l = foot == bottom ? low : shade(foot);
        final h = head == top ? high : shade(head);
        final bare = _bare[j] == 1;
        final f0 = tall(foot, 0), f1 = tall(foot, 1);
        final h0 = tall(head, 0), h1 = tall(head, 1);
        final a = writer.vertex(x0, y0, f0, l, pattern, e0, middle, n0, bare);
        final b = writer.vertex(x1, y1, f1, l, pattern, e1, middle, n1, bare);
        final c = writer.vertex(x1, y1, h1, h, pattern, e1, middle, n1, bare);
        final d = writer.vertex(x0, y0, h0, h, pattern, e0, middle, n0, bare);
        writer
          ..triangle(a, b, c)
          ..triangle(a, c, d);
      }
      final firstRoof = _info[i + 6].toInt(), roofs = _info[i + 7].toInt();
      int corner(int j) {
        final v = _indices[j].toInt();
        if (roofVertex[v] < 0) {
          roofVertex[v] = writer.vertex(
            _roof[v * 2],
            _roof[v * 2 + 1],
            own > 0 ? _faded(top, own) : level(top),
            1,
            pattern,
            rgb,
            _BuildingWriter.middle(
              _roofMiddles[v * 2],
              _roofMiddles[v * 2 + 1],
            ),
            0,
          );
        }
        return roofVertex[v];
      }

      for (var j = firstRoof; j < firstRoof + roofs; j += 3) {
        if (writer.full) {
          writer.startPiece();
          roofVertex.fillRange(0, roofVertex.length, -1);
        }
        writer.triangle(corner(j), corner(j + 1), corner(j + 2));
      }
    }
    return writer;
  }

  /// How far a wall at [x], [y] stands back, in metres, for the same
  /// wall of the tile whose ground it is on to hide it: nothing on this
  /// tile's own, and past a corner, where three tiles draw it, a way of its
  /// own in each.
  static double _behind(double x, double y) =>
      (x < 0 || x > tileExtent ? 0.7 : 0) + (y < 0 || y > tileExtent ? 1.4 : 0);

  double _rgb(int info) =>
      ((_info[info + 8] * 255).round() +
              (_info[info + 9] * 255).round() * 256 +
              (_info[info + 10] * 255).round() * 65536)
          .toDouble();

  static double _eighths(double z) =>
      (z * 8).roundToDouble().clamp(0, 16383).toDouble() / 8;

  static double _faded(double z, double own) => -_eighths(z) - own;

  static const _loose = 11;

  _BuildingWriter _cut(int cells) {
    final cut = Subdivider(_loose, tileExtent / cells);
    final corners = Float32List(4 * _loose);
    for (var i = 0; i < _info.length; i += BuiltExtrusion.stride) {
      final top = _info[i], bottom = _info[i + 1];
      final pattern = _patternOf[i ~/ BuiltExtrusion.stride] + 1.0;
      final rgb = pattern > 0 ? 0.0 : _rgb(i);
      final own = _opacities[i ~/ BuiltExtrusion.stride];
      void put(
        int at,
        double x,
        double y,
        double z,
        double shade,
        double fourth,
        double nx,
        double ny,
        double mx,
        double my,
      ) => corners.setAll(at * _loose, [
        x,
        y,
        z,
        shade,
        pattern,
        fourth,
        nx,
        ny,
        mx,
        my,
        own,
      ]);

      double shade(double t) =>
          light.gradient(t: t, base: bottom, height: top, on: gradient);
      final low = shade(0), high = shade(1);
      final firstWall = _info[i + 4].toInt(), walls = _info[i + 5].toInt();
      for (var j = firstWall; j < firstWall + walls; j++) {
        final x0 = _walls[j * 4], y0 = _walls[j * 4 + 1];
        final x1 = _walls[j * 4 + 2], y1 = _walls[j * 4 + 3];
        if (x0 == x1 && y0 == y1) continue;
        final e0 = pattern > 0 ? _edges[j * 2] : rgb;
        final e1 = pattern > 0 ? _edges[j * 2 + 1] : rgb;
        final n = j * 4, mx = _wallMiddles[j * 2], my = _wallMiddles[j * 2 + 1];
        final nx0 = _normals[n], ny0 = _normals[n + 1];
        final nx1 = _normals[n + 2], ny1 = _normals[n + 3];
        put(0, x0, y0, bottom, low, e0, nx0, ny0, mx, my);
        put(1, x1, y1, bottom, low, e1, nx1, ny1, mx, my);
        put(2, x1, y1, top, high, e1, nx1, ny1, mx, my);
        put(3, x0, y0, top, high, e0, nx0, ny0, mx, my);
        cut
          ..add(corners, 0, 1, 2)
          ..add(corners, 0, 2, 3);
      }
      final firstRoof = _info[i + 6].toInt(), roofs = _info[i + 7].toInt();
      for (var j = firstRoof; j < firstRoof + roofs; j += 3) {
        for (var k = 0; k < 3; k++) {
          final v = _indices[j + k].toInt() * 2;
          final mx = _roofMiddles[v], my = _roofMiddles[v + 1];
          put(k, _roof[v], _roof[v + 1], top, 1, rgb, 0, 0, mx, my);
        }
        cut.add(corners, 0, 1, 2);
      }
    }
    final v = cut.vertices, order = cut.indices;
    final writer = _BuildingWriter(cut.vertexCount, order.length);
    for (var o = 0; o < v.length; o += _loose) {
      writer.vertex(
        v[o],
        v[o + 1],
        v[o + 10] > 0 ? _faded(v[o + 2], v[o + 10]) : v[o + 2],
        v[o + 3],
        v[o + 4].round(),
        v[o + 5],
        _BuildingWriter.middle(v[o + 8], v[o + 9]),
        _BuildingWriter.turn(v[o + 6], v[o + 7]),
      );
    }
    for (final i in order) {
      writer.out.index(i);
    }
    return writer;
  }
}

/// Writes a [BuiltExtrusion]'s packed vertices and its indices.
class _BuildingWriter {
  _BuildingWriter(int vertices, int indices, {bool pieced = false})
    : out = GeometryWriter(
        BuiltExtrusion.floatsPerVertex,
        vertices,
        pieced ? 0 : indices,
      ),
      _shorts = pieced ? Uint16List(indices) : null;

  final GeometryWriter out;

  /// The indices of a tile drawn in pieces, each counted from its piece's
  /// first vertex.
  final Uint16List? _shorts;
  int _shortCount = 0, _pieceVertex = 0, _pieceIndex = 0;
  final List<int> _pieces = [];

  /// Whether the piece has no room for one more wall.
  bool get full =>
      out.vertexCount - _pieceVertex > GpuGeometry.shortVertices - 4;

  void startPiece() {
    _pieces.addAll([_pieceVertex, _pieceIndex, _shortCount - _pieceIndex]);
    _pieceVertex = out.vertexCount;
    _pieceIndex = _shortCount;
  }

  void triangle(int a, int b, int c) {
    final shorts = _shorts!;
    shorts[_shortCount++] = a - _pieceVertex;
    shorts[_shortCount++] = b - _pieceVertex;
    shorts[_shortCount++] = c - _pieceVertex;
  }

  Int32List? pieces() {
    if (_shorts == null) return null;
    if (_shortCount > _pieceIndex) startPiece();
    return Int32List.fromList(_pieces);
  }

  TypedDataList<int> takeIndices() => _shorts == null
      ? out.takeIndices()
      : _shortCount == _shorts.length
      ? _shorts
      : _shorts.sublist(0, _shortCount);

  /// The way the normal ([x], [y]) faces, zero for a roof's.
  static int turn(double x, double y) {
    if (x == 0 && y == 0) return 0;
    const turns = BuiltExtrusion.turns;
    final at = (math.atan2(y, x) / (2 * math.pi) * turns).round();
    return (at < 0 ? at + turns : at) + 1;
  }

  /// Twice the length of the wall from ([x0], [y0]) to ([x1], [y1]) in half
  /// metres, [metre] tile units each, to which its second end adds one:
  /// where the windows have to stop. Zero for a wall 256 metres long or
  /// more, and for one the tile's edge cuts, which goes on in the next.
  static int reach(double x0, double y0, double x1, double y1, double metre) {
    bool cut(double v) => v <= 0 || v >= tileExtent;
    if (cut(x0) || cut(y0) || cut(x1) || cut(y1)) return 0;
    final dx = x1 - x0, dy = y1 - y0;
    final halves = (math.sqrt(dx * dx + dy * dy) / metre * 2).round();
    return halves > 511 ? 0 : math.max(halves, 1) * 2;
  }

  static int middle(double x, double y) {
    int q(double v) => (v / 4).round().clamp(-512, 1535) + 512;
    return q(x) + q(y) * 2048;
  }

  /// Adds a vertex and returns its number. [fourth] is its colour, or how
  /// far round the building it is when [pattern], one more than the index
  /// of its pattern, is not zero. A [bare] wall has no windows.
  int vertex(
    double x,
    double y,
    double z,
    double shade,
    int pattern,
    double fourth,
    int middle,
    int turn, [
    bool bare = false,
  ]) {
    const codes = GpuGeometry.positionCodes;
    final gradient = (shade * 127).round().clamp(0, 127);
    final column = GpuGeometry.packPosition(x) + gradient * codes;
    final row = GpuGeometry.packPosition(y) + (turn & 127) * codes;
    out
      ..add4(
        (bare ? -column : column).toDouble(),
        (turn >= 512 ? -row : row).toDouble(),
        z,
        pattern == 0
            ? fourth
            : -1.0 -
                  (fourth * 8).round() -
                  (math.min(pattern, 63) - 1) * 262144,
      )
      ..add((middle + (turn >> 7 & 3) * 4194304).toDouble());
    return out.vertexCount - 1;
  }
}

/// Draws buildings standing up on a tilted map with the canvas: walls and
/// roofs projected through the view, farthest building first, walls facing
/// away from the camera left out and each wall shaded by where it faces.
class ExtrusionPainter {
  Float32List _positions = Float32List(1 << 14);
  Int32List _colors = Int32List(1 << 13);
  int _vertices = 0;
  Float64List _keys = Float64List(1024);
  Int32List _order = Int32List(1024);
  final List<(TileDraw, BuiltExtrusion)> _found = [];

  void dispose() {}

  /// Draws what it can and returns true when it held some back for the
  /// next frame.
  bool paint(
    ui.Canvas canvas,
    MapView view,
    ui.Offset origin,
    StyleSheet sheet,
    Iterable<TileDraw> tiles,
    EvalContext context,
    double styleZoom,
    double devicePixelRatio,
  ) {
    for (final layer in sheet.extrusions) {
      if (styleZoom < layer.minZoom || styleZoom >= layer.maxZoom) continue;
      final opacity = (asNumber(layer.opacity(context)) ?? 1).clamp(0.0, 1.0);
      if (opacity == 0) continue;
      _found.clear();
      var n = 0;
      for (final d in tiles) {
        for (final e in d.tile.extrusions) {
          if (e.bucket != layer.bucket) continue;
          _found.add((d, e));
          n += e.count;
        }
      }
      if (n == 0) continue;
      final (mx, my) = layer.moved(context, view.bearing);
      _draw(
        canvas,
        view,
        origin.translate(mx, my),
        n,
        opacity,
        sheet.light,
        sheet.buckets[layer.bucket].extrude?.verticalGradient ?? true,
        sheet.look?.buildings == layer.id ? sheet.look!.tint : const [1, 1, 1],
      );
    }
    return false;
  }

  void _draw(
    ui.Canvas canvas,
    MapView view,
    ui.Offset origin,
    int n,
    double opacity,
    ExtrusionLight light,
    bool gradient,
    List<double> tint,
  ) {
    if (_keys.length < n) {
      _keys = Float64List(n * 2);
      _order = Int32List(n * 2);
    }
    final cam = view.cameraGround;
    const margin = 160.0;
    final right = view.width + margin, bottom = view.height + margin;
    var k = 0;
    for (var t = 0; t < _found.length; t++) {
      final (d, e) = _found[t];
      final scale = d.size / tileExtent;
      final ox = origin.dx + d.left, oy = origin.dy + d.top;
      for (var b = 0; b < e.count; b++) {
        final i = b * BuiltExtrusion.stride;
        final cx = ox + e.info[i + 2] * scale, cy = oy + e.info[i + 3] * scale;
        if (view.depth(cx, cy) < 0.2) continue;
        final p = view.project(cx, cy);
        if (p.x < -margin || p.y < -margin || p.x > right || p.y > bottom) {
          continue;
        }
        final dx = cx - cam.x, dy = cy - cam.y;
        _keys[k] = -(dx * dx + dy * dy);
        _order[k] = t << 20 | b;
        k++;
      }
    }
    if (k == 0) return;
    final order = List<int>.generate(k, (i) => i)
      ..sort((a, b) => _keys[a].compareTo(_keys[b]));
    final perMetre = perMetreAt(view);
    _vertices = 0;
    for (final o in order) {
      final packed = _order[o];
      final (d, e) = _found[packed >> 20];
      _building(
        view,
        d,
        e,
        packed & 0xFFFFF,
        origin,
        cam,
        perMetre,
        opacity,
        light,
        gradient,
        tint,
      );
    }
    if (_vertices == 0) return;
    canvas.drawVertices(
      ui.Vertices.raw(
        ui.VertexMode.triangles,
        Float32List.sublistView(_positions, 0, _vertices * 2),
        colors: Int32List.sublistView(_colors, 0, _vertices),
      ),
      ui.BlendMode.dst,
      ui.Paint(),
    );
  }

  void _reserve(int more) {
    if ((_vertices + more) * 2 <= _positions.length) return;
    final size = math.max(_positions.length * 2, (_vertices + more) * 4);
    _positions = Float32List(size)..setAll(0, _positions);
    _colors = Int32List(size ~/ 2)..setAll(0, _colors);
  }

  void _vertex(MapView view, double x, double y, double z, int color) {
    final p = view.project3(x, y, z);
    _positions[_vertices * 2] = p.x;
    _positions[_vertices * 2 + 1] = p.y;
    _colors[_vertices] = color;
    _vertices++;
  }

  void _building(
    MapView view,
    TileDraw d,
    BuiltExtrusion e,
    int b,
    ui.Offset origin,
    WorldPoint cam,
    double perMetre,
    double opacity,
    ExtrusionLight light,
    bool gradient,
    List<double> tint,
  ) {
    final info = e.info;
    final i = b * BuiltExtrusion.stride;
    final top = info[i] * perMetre, bottom = info[i + 1] * perMetre;
    final scale = d.size / tileExtent;
    final ox = origin.dx + d.left, oy = origin.dy + d.top;
    final w = e.walls;
    final firstWall = info[i + 4].toInt(), walls = info[i + 5].toInt();
    for (var j = firstWall; j < firstWall + walls; j++) {
      final x = ox + w[j * 4] * scale, y = oy + w[j * 4 + 1] * scale;
      if (view.depth3(x, y, top) < 0.05) return;
    }
    final r = info[i + 8] * tint[0], g = info[i + 9] * tint[1];
    final bl = info[i + 10] * tint[2];
    final alpha = (info[i + 11] * opacity * 255).round() << 24;
    final firstRoof = info[i + 6].toInt(), roofs = info[i + 7].toInt();
    _reserve(walls * 6 + roofs);
    for (var j = firstWall; j < firstWall + walls; j++) {
      final x0 = ox + w[j * 4] * scale, y0 = oy + w[j * 4 + 1] * scale;
      final x1 = ox + w[j * 4 + 2] * scale, y1 = oy + w[j * 4 + 3] * scale;
      final nx = y1 - y0, ny = x0 - x1;
      final mx = (x0 + x1) / 2 - cam.x, my = (y0 + y1) / 2 - cam.y;
      if (nx * mx + ny * my >= 0) continue;
      if (nx == 0 && ny == 0) continue;
      int lit(double t) =>
          alpha |
          light.shade(
            r,
            g,
            bl,
            nx,
            ny,
            0,
            t: t,
            base: info[i + 1],
            height: info[i],
            gradient: gradient,
            bearing: view.bearing,
          );
      final high = lit(1), low = lit(0);
      _vertex(view, x0, y0, bottom, low);
      _vertex(view, x1, y1, bottom, low);
      _vertex(view, x1, y1, top, high);
      _vertex(view, x0, y0, bottom, low);
      _vertex(view, x1, y1, top, high);
      _vertex(view, x0, y0, top, high);
    }
    final roofColor =
        alpha | light.shade(r, g, bl, 0, 0, 1, bearing: view.bearing);
    final rp = e.roof, ri = e.roofIndices;
    for (var j = firstRoof; j < firstRoof + roofs; j++) {
      final v = ri[j].toInt();
      _vertex(
        view,
        ox + rp[v * 2] * scale,
        oy + rp[v * 2 + 1] * scale,
        top,
        roofColor,
      );
    }
  }
}
