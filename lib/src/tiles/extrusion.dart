import 'dart:math' as math;
import 'dart:typed_data';

import 'building_index.dart';
import 'covered_walls.dart';
import '../style/expr.dart';
import '../platform.dart';
import 'round_corners.dart';
import '../style/style_model.dart';
import '../camera/subdivide.dart';
import 'built_tile.dart';
import 'gpu_geometry.dart';
import 'triangulate.dart';
import 'typed_buffer.dart';
import 'house_place.dart';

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
///   eighths of a metre plus 2^14 times what [_BuildingWriter.windows] gives,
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
    Float32List? parts,
  ]) : parts = parts ?? Float32List(0),
       pieces =
           pieces ??
           (indices.isEmpty
               ? Int32List(0)
               : Int32List.fromList([0, 0, indices.length]));

  /// The triangles in as many draws as it takes for 16 bit indices to name
  /// their vertices: for each its first vertex, which its indices count
  /// from, its first index and how many indices it has.
  final Int32List pieces;

  /// The triangles by where they stand, so that a frame draws those in view
  /// alone, [partStride] numbers each: the piece, the first index and how many,
  /// how many vertices, the bounds as x0, y0, x1, y1 in tile units, the
  /// height of the tallest building in metres, and how many of the indices, the
  /// last ones, are of roofs. They follow each other in the
  /// order of the indices, near ones one after another. Empty where the
  /// triangles are only drawn together.
  final Float32List parts;

  static const partStride = 10;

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
    pack(parts),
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
      ownFloats(unpackFloats(m[14]!)),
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

  /// Each polygon of the buildings, as one of them may hold those of a whole
  /// town: the building it is of, its first wall and the wall after its last,
  /// its first roof index and the one after its last, and the colours of its
  /// walls and its roof, packed.
  final _polygons = DoubleBuffer(4096);
  static const _polygonStride = 7;
  final _ring = DoubleBuffer();
  final _normals = DoubleBuffer(4096);
  final _edges = DoubleBuffer(4096);

  /// For each wall, 1 where it is too narrow for a window and stands out
  /// from the walls beside it, as the ribs of a front do. From afar such a
  /// wall is a line of single pixels, and lit windows on it would sparkle.
  final _bare = DoubleBuffer(4096);
  Float64List _perps = Float64List(256), _lengths = Float64List(128);
  Uint8List _isNarrow = Uint8List(128);

  /// The middle of the polygon each wall, and each roof corner, belongs
  /// to, as MapLibre's `a_centroid`: the mean of its rings' corners in
  /// whole tile units, where raised ground lifts the building from.
  final _wallMiddles = DoubleBuffer(4096);
  final _roofMiddles = DoubleBuffer(4096);
  final List<int> _patternOf = [];

  /// The polygon being added: the first point of each of its holes, its first
  /// wall and roof index, and what its middle is found from.
  final List<int> _holes = [];
  int _polygonWalls = 0, _polygonRoof = 0, _corners = 0;
  bool _inPolygon = false;
  double _middleX = 0, _middleY = 0, _seedX = 0, _seedY = 0;
  int _wallColor = 0, _roofColor = 0;

  /// What each building's heights are lowered by to hold its opacity.
  final _opacities = DoubleBuffer();
  final List<String> _patterns = [];

  /// Adds one feature: rings of x, y pairs in tile units between the point
  /// indices of [starts] and [ends], its corners rounded [rounding] tile
  /// units, its walls and roof covered in the sprite [pattern] when given.
  ///
  /// In a tile cut from one [cut] times as wide, [middles] says where each ring
  /// was before that, as [CutFeature.middles]. [own] is the colour its walls are
  /// known to have, for [ExtrusionLight.materials].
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
    Rgba? own,
  }) {
    // As MapLibre, a building no taller than its base still has its roof.
    if (height < base) return;
    final ring = _ring..clear();
    _holes.clear();
    final wallsFrom = _walls.length ~/ 4;
    final roofFrom = _indices.length;
    final building = _info.length / BuiltExtrusion.stride;
    _polygonWalls = wallsFrom;
    _polygonRoof = roofFrom;
    _inPolygon = false;
    _corners = 0;
    _middleX = _middleY = _seedX = _seedY = 0;
    final materials = windowed == null || pattern != null
        ? null
        : light.materials;
    final plain = _packed(color);
    var sx = 0.0, sy = 0.0, area = 0.0;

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
        _endPolygon(building);
        _inPolygon = true;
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
            x = middles[r * 5];
            y = middles[r * 5 + 1];
          }
          _seed(x, y, cut, height);
          (int, int)? colors;
          if (materials != null) {
            final place = middles == null
                ? housePlace(coords, start, start + given, tileExtent)
                : (
                    x: middles[r * 5 + 2].toInt(),
                    y: middles[r * 5 + 3].toInt(),
                    area: middles[r * 5 + 4],
                  );
            final metre = windowed! / cut;
            colors = materials.colorsOf(
              place.x,
              place.y,
              height,
              place.area / (metre * metre),
              own: own,
            );
          }
          _wallColor = colors?.$1 ?? plain;
          _roofColor = colors?.$2 ?? plain;
        }
        for (var i = 0; i < count; i++) {
          sx += pts[o + i * 2] * a / count;
          sy += pts[o + i * 2 + 1] * a / count;
        }
      } else if (_inPolygon) {
        _holes.add(ring.length ~/ 2);
      } else {
        continue;
      }
      for (var i = 0; i < count; i++) {
        _middleX += pts[o + i * 2];
        _middleY += pts[o + i * 2 + 1];
      }
      _corners += count;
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
        _bare.add(bare != null && bare[i] == 1 ? 1 : 0);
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
    _endPolygon(building);
    final walls = _walls.length ~/ 4 - wallsFrom;
    if (walls == 0 || area == 0) {
      while (_polygons.length > 0 &&
          _polygons[_polygons.length - _polygonStride] == building) {
        _polygons.length -= _polygonStride;
      }
      return;
    }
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
        real(wallsFrom),
        real(walls),
        real(roofFrom),
        real(_indices.length - roofFrom),
      )
      // As MapLibre, the colour's alpha darkens it and is dropped:
      // fill-extrusion-opacity alone sees through buildings.
      ..add4(color.r * color.a, color.g * color.a, color.b * color.a, 1);
  }

  /// Closes the polygon of [building] whose rings were added last: its roof,
  /// and the middle its walls and its roof are lifted from.
  void _endPolygon(double building) {
    final ring = _ring;
    final roofed = _inPolygon && ring.length >= 6;
    if (_corners > 0) {
      final seeded = windowed != null;
      final mx = seeded ? _seedX : (_middleX / _corners).floorToDouble();
      final my = seeded ? _seedY : (_middleY / _corners).floorToDouble();
      for (var w = _polygonWalls; w < _walls.length ~/ 4; w++) {
        _wallMiddles.add2(mx, my);
      }
      if (roofed) {
        for (var v = 0; v < ring.length ~/ 2; v++) {
          _roofMiddles.add2(mx, my);
        }
      }
    }
    if (roofed) {
      final tris = triangulate(ring.data, 0, ring.length ~/ 2, _holes);
      final at = _roof.length ~/ 2;
      _roof.addBuffer(ring);
      for (var t = 0; t < tris.length; t++) {
        _indices.add(real(at + tris[t]));
      }
    }
    final walls = _walls.length ~/ 4, roof = _indices.length;
    if (walls > _polygonWalls || roof > _polygonRoof) {
      _polygons
        ..add(building)
        ..add4(real(_polygonWalls), real(walls), real(_polygonRoof), real(roof))
        ..add2(real(_wallColor), real(_roofColor));
    }
    _polygonWalls = walls;
    _polygonRoof = roof;
    _middleX = _middleY = 0;
    _corners = 0;
    _inPolygon = false;
    ring.clear();
    _holes.clear();
  }

  /// Which of a ring's [count] walls, by the normals in [perps] as long as
  /// they are, belong to a front under four metres wide. Walls that turn
  /// by less than 30 degrees, as around a tower, are one front.
  Uint8List _narrow(Float64List perps, int count, double metre) {
    if (_lengths.length < count) {
      _lengths = Float64List(count * 2);
      _isNarrow = Uint8List(count * 2);
    }
    final lengths = _lengths;
    final narrow = _isNarrow..fillRange(0, count, 0);
    for (var i = 0; i < count; i++) {
      final x = perps[i * 2], y = perps[i * 2 + 1];
      lengths[i] = math.sqrt(x * x + y * y);
    }

    var first = 0;
    while (first < count &&
        !_bends(perps, lengths, first == 0 ? count - 1 : first - 1, first)) {
      first++;
    }
    if (first == count) return narrow;
    for (var i = 0; i < count;) {
      var width = lengths[(first + i) % count], n = 1;
      while (i + n < count &&
          !_bends(
            perps,
            lengths,
            (first + i + n - 1) % count,
            (first + i + n) % count,
          )) {
        width += lengths[(first + i + n) % count];
        n++;
      }
      if (width < 4 * metre) {
        for (var k = i; k < i + n; k++) {
          narrow[(first + k) % count] = 1;
        }
      }
      i += n;
    }
    return narrow;
  }

  static bool _bends(Float64List perps, Float64List lengths, int i, int j) {
    final dot =
        perps[i * 2] * perps[j * 2] + perps[i * 2 + 1] * perps[j * 2 + 1];
    return dot < 0.866 * lengths[i] * lengths[j];
  }

  /// The middle to write for a building with windows about ([x], [y]). Its
  /// windows are placed from it and drawn by the number in it, so both are
  /// the same in every tile the building is in, however deep: the nearest
  /// point of a grid 32 units of the tile it was [cut] from wide, and past
  /// it a number from 0 to 7, in fours of a tile unit, on each axis.
  void _seed(double x, double y, int cut, double height) {
    final grid = 32.0 * cut;
    final gx = (x / grid + 0.5).floor(), gy = (y / grid + 0.5).floor();
    final dx = (x / cut).floor() - gx * 32 + 16;
    final dy = (y / cut).floor() - gy * 32 + 16;
    final seed = (dx * 37 + dy * 101 + height.round() * 59) ~/ 3 % 64;
    _seedX = _onGrid(gx, grid) + real(seed % 8 * 4);
    _seedY = _onGrid(gy, grid) + real(seed ~/ 8 * 4);
  }

  static double _onGrid(int g, double grid) =>
      math.min(math.max(real(g) * grid, -2048.0), 6112.0);

  /// Gives the lists the buildings were collected in back, once [finish] has
  /// made of them what it does.
  void release() {
    for (final buffer in [
      _walls,
      _roof,
      _indices,
      _info,
      _polygons,
      _ring,
      _normals,
      _edges,
      _bare,
      _wallMiddles,
      _roofMiddles,
      _opacities,
    ]) {
      buffer.release();
    }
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
      writer.parts(),
    )..written = writer.out;
  }

  /// About how many vertices a part should have, and the most squares across
  /// the tile that parts are.
  static const _partVertices = 1500, _mostAcross = 8;

  /// The polygons by [bounds] in the order to write them, those of one square
  /// of the tile together and squares beside each other one after another, and
  /// the square of each.
  (Int32List, Int32List) _inSquares(Float32List bounds, int vertices) {
    final n = bounds.length ~/ 4;
    var across = 1;
    while (across < _mostAcross &&
        across * across * 2 * _partVertices < vertices) {
      across *= 2;
    }
    final squares = Int32List(n), starts = Int32List(across * across + 1);
    int at(double low, double high) =>
        ((low + high) / 2 / tileExtent * across).floor().clamp(0, across - 1);
    for (var b = 0; b < n; b++) {
      final square = _along(
        across,
        at(bounds[b * 4], bounds[b * 4 + 2]),
        at(bounds[b * 4 + 1], bounds[b * 4 + 3]),
      );
      squares[b] = square;
      starts[square + 1]++;
    }
    for (var c = 0; c < across * across; c++) {
      starts[c + 1] += starts[c];
    }
    final order = Int32List(n);
    for (var b = 0; b < n; b++) {
      order[starts[squares[b]]++] = b;
    }
    return (order, squares);
  }

  /// How far along a Hilbert curve through [across] by [across] squares the
  /// one at [x], [y] is.
  static int _along(int across, int x, int y) {
    var d = 0;
    for (var s = across ~/ 2; s > 0; s ~/= 2) {
      final rx = x & s > 0 ? 1 : 0, ry = y & s > 0 ? 1 : 0;
      d += s * s * ((3 * rx) ^ ry);
      if (ry == 1) continue;
      if (rx == 1) {
        x = across - 1 - x;
        y = across - 1 - y;
      }
      (x, y) = (y, x);
    }
    return d;
  }

  /// The parts of the walls to draw, as [CoveredWalls.parts] gives them:
  /// all of each without [windows].
  DoubleBuffer _parts() {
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
    final parts = DoubleBuffer(walls * 5);
    for (var i = 0; i < walls; i++) {
      parts
        ..add4(real(i), 0, 1, feet[i])
        ..add(tops[i]);
    }
    return parts;
  }

  /// The bounds of each polygon, as x0, y0, x1, y1 in tile units: of its roof
  /// too, which goes on where the tile's edge leaves a wall out.
  Float32List _bounds() {
    final out = Float32List(_polygons.length ~/ _polygonStride * 4);
    for (var n = 0; n < out.length ~/ 4; n++) {
      var x0 = double.infinity, y0 = double.infinity;
      var x1 = double.negativeInfinity, y1 = double.negativeInfinity;
      void take(double x, double y) {
        x0 = math.min(x0, x);
        y0 = math.min(y0, y);
        x1 = math.max(x1, x);
        y1 = math.max(y1, y);
      }

      final p = n * _polygonStride;
      for (var j = _polygons[p + 1] * 4; j < _polygons[p + 2] * 4; j += 2) {
        take(_walls[j.toInt()], _walls[j.toInt() + 1]);
      }
      for (var j = _polygons[p + 3].toInt(); j < _polygons[p + 4]; j++) {
        final v = _indices[j].toInt() * 2;
        take(_roof[v], _roof[v + 1]);
      }
      out
        ..[n * 4] = x0
        ..[n * 4 + 1] = y0
        ..[n * 4 + 2] = x1
        ..[n * 4 + 3] = y1;
    }
    return out;
  }

  _BuildingWriter _write() {
    final metre = windowed, bounds = _bounds();
    final parts = _parts();
    final partsFrom = Int32List(_polygons.length ~/ _polygonStride);
    for (var n = 0, part = 0; n < partsFrom.length; n++) {
      while (part < parts.length &&
          parts[part] < _polygons[n * _polygonStride + 1]) {
        part += 5;
      }
      partsFrom[n] = part;
    }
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
    final (order, squares) = _inSquares(
      bounds,
      parts.length ~/ 5 * 4 + _roof.length ~/ 2,
    );
    void wallsOf(int n) {
      final p = n * _polygonStride;
      final i = _polygons[p].toInt() * BuiltExtrusion.stride;
      writer.reach(bounds, n * 4, _info[i], metre);
      var part = partsFrom[n];
      final own = _opacities[i ~/ BuiltExtrusion.stride];
      final top = _info[i], bottom = _info[i + 1];
      final pattern = _patternOf[i ~/ BuiltExtrusion.stride] + 1;
      final rgb = pattern > 0
          ? 0.0
          : metre == null
          ? _rgb(i)
          : _polygons[p + 5];
      final low = _shade(bottom, bottom, top), high = _lit(1, bottom, top);
      final wallsEnd = _polygons[p + 2];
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
            : _BuildingWriter.windows(x0, y0, x1, y1, metre);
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
        final l = foot == bottom ? low : _shade(foot, bottom, top);
        final h = head == top ? high : _shade(head, bottom, top);
        final bare = _bare[j] == 1;
        final f0 = _tall(foot, own, reach, 0);
        final f1 = _tall(foot, own, reach, 1);
        final h0 = _tall(head, own, reach, 0);
        final h1 = _tall(head, own, reach, 1);
        final a = writer.vertex(x0, y0, f0, l, pattern, e0, middle, n0, bare);
        final b = writer.vertex(x1, y1, f1, l, pattern, e1, middle, n1, bare);
        final c = writer.vertex(x1, y1, h1, h, pattern, e1, middle, n1, bare);
        final d = writer.vertex(x0, y0, h0, h, pattern, e0, middle, n0, bare);
        writer
          ..triangle(a, b, c)
          ..triangle(a, c, d);
      }
    }

    void roofOf(int n) {
      final p = n * _polygonStride;
      final i = _polygons[p].toInt() * BuiltExtrusion.stride;
      final top = _info[i];
      final own = _opacities[i ~/ BuiltExtrusion.stride];
      final pattern = _patternOf[i ~/ BuiltExtrusion.stride] + 1;
      final rgb = pattern > 0
          ? 0.0
          : metre == null
          ? _rgb(i)
          : _polygons[p + 6];
      final firstRoof = _polygons[p + 3].toInt();
      final roofs = _polygons[p + 4].toInt() - firstRoof;
      int corner(int j) {
        final v = _indices[j].toInt();
        if (roofVertex[v] < 0) {
          roofVertex[v] = writer.vertex(
            _roof[v * 2],
            _roof[v * 2 + 1],
            _tall(top, own, 0, 0),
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

    for (var from = 0, to = 0; from < order.length; from = to) {
      final square = squares[order[from]];
      while (to < order.length && squares[order[to]] == square) {
        to++;
      }
      writer.startPart();
      for (var o = from; o < to; o++) {
        wallsOf(order[o]);
      }
      writer.startRoofs();
      for (var o = from; o < to; o++) {
        roofOf(order[o]);
      }
    }
    parts.release();
    return writer;
  }

  /// What the walls' vertical gradient keeps of the light at [z] metres of a
  /// building from [bottom] to [top], and at [t] of its height.
  double _shade(double z, double bottom, double top) =>
      _lit(top > bottom ? (z - bottom) / (top - bottom) : 0, bottom, top);

  double _lit(double t, double bottom, double top) =>
      light.gradient(t: t, base: bottom, height: top, on: gradient);

  /// The height [z] as a vertex holds it, with the building's [own] opacity or
  /// the [reach] of its wall's windows, at the wall's first [end] or its
  /// second.
  double _tall(double z, double own, int reach, int end) {
    if (own > 0) return _faded(z, own);
    final level = windowed == null ? z : _eighths(z);
    return reach == 0 ? level : -level - (reach + end) * 2048.0;
  }

  /// How far a wall at [x], [y] stands back, in metres, for the same
  /// wall of the tile whose ground it is on to hide it: nothing on this
  /// tile's own, and past a corner, where three tiles draw it, a way of its
  /// own in each.
  static double _behind(double x, double y) =>
      (x < 0 || x > tileExtent ? 0.7 : 0.0) +
      (y < 0 || y > tileExtent ? 1.4 : 0.0);

  static int _packed(Rgba c) =>
      (c.r * c.a * 255).round() +
      (c.g * c.a * 255).round() * 256 +
      (c.b * c.a * 255).round() * 65536;

  double _rgb(int info) => real(
    (_info[info + 8] * 255).round() +
        (_info[info + 9] * 255).round() * 256 +
        (_info[info + 10] * 255).round() * 65536,
  );

  static double _eighths(double z) =>
      math.min(math.max((z * 8).roundToDouble(), 0.0), 16383.0) / 8;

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
  factory _BuildingWriter(int vertices, int indices, {bool pieced = false}) {
    final out = GeometryWriter(
      BuiltExtrusion.floatsPerVertex,
      vertices,
      pieced ? 0 : indices,
    );
    return _BuildingWriter._(out, pieced ? out.lend(indices) : null);
  }

  _BuildingWriter._(this.out, this._shorts);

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
    _endPart();
    _pieces.addAll([_pieceVertex, _pieceIndex, _shortCount - _pieceIndex]);
    _pieceVertex = out.vertexCount;
    _pieceIndex = _shortCount;
  }

  final List<double> _parts = [];
  final Float64List _reach = Float64List(5);
  int _partVertex = 0, _partIndex = 0, _roofIndex = -1;

  void _endPart() {
    if (_shortCount > _partIndex) {
      _parts
        ..addAll([
          _pieces.length / 3,
          _partIndex.toDouble(),
          (_shortCount - _partIndex).toDouble(),
          (out.vertexCount - _partVertex).toDouble(),
        ])
        ..addAll(_reach)
        ..add(
          _roofIndex < 0
              ? 0
              : (_shortCount - math.max(_roofIndex, _partIndex)).toDouble(),
        );
    }
    _partVertex = out.vertexCount;
    _partIndex = _shortCount;
  }

  /// Starts a part of [BuiltExtrusion.parts], which holds nothing yet.
  void startPart() {
    _endPart();
    _roofIndex = -1;
    _reach
      ..fillRange(0, 2, double.infinity)
      ..fillRange(2, 4, double.negativeInfinity)
      ..[4] = 0;
  }

  /// Has what comes next in the part be roofs.
  void startRoofs() => _roofIndex = _shortCount;

  /// Has the part reach over the building with its bounds in [bounds] from
  /// [at], [top] metres tall. With [metre] its walls may stand a little out of
  /// them.
  void reach(Float32List bounds, int at, double top, double? metre) {
    final out = metre == null ? 0.0 : metre * 2.2;
    _reach
      ..[0] = math.min(_reach[0], bounds[at] - out)
      ..[1] = math.min(_reach[1], bounds[at + 1] - out)
      ..[2] = math.max(_reach[2], bounds[at + 2] + out)
      ..[3] = math.max(_reach[3], bounds[at + 3] + out)
      ..[4] = math.max(_reach[4], top);
  }

  Float32List parts() => Float32List.fromList(_parts);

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
      : Uint16List.sublistView(_shorts, 0, _shortCount);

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
  static int windows(double x0, double y0, double x1, double y1, double metre) {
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
        real(bare ? -column : column),
        real(turn >= 512 ? -row : row),
        z,
        pattern == 0
            ? fourth
            : -1.0 -
                  (fourth * 8).round() -
                  (math.min(pattern, 63) - 1) * 262144,
      )
      ..add(real(middle + (turn >> 7 & 3) * 4194304));
    return out.vertexCount - 1;
  }
}
