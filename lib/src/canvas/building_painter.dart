import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import '../camera/view.dart';
import '../render/map_renderer.dart';
import '../style/expr.dart';
import '../style/look.dart';
import '../style/style_model.dart';
import '../terrain/terrain.dart' show perMetreAt;
import '../tiles/built_tile.dart';
import '../tiles/extrusion.dart';
import '../tiles/tiles.dart' show TileDraw;

/// Draws buildings standing up on a tilted map with the canvas: walls and
/// roofs projected through the view, the farthest first, walls facing away
/// from the camera left out and each wall shaded by where it faces.
///
/// Walls and roof triangles are ordered one by one, not by building: tiles
/// merge the buildings of one height into one that spans many streets. A
/// wall goes by its farthest end and a roof by its nearest corner, so a roof
/// hides the walls behind it, those of its own yards too.
class BuildingPainter {
  Float32List _positions = Float32List(1 << 14);
  Int32List _colors = Int32List(1 << 13);
  int _vertices = 0;

  /// Per face how far it is, in quarters of a pixel, and its first vertex.
  Int32List _away = Int32List(1024), _starts = Int32List(1025);
  Int32List _order = Int32List(1024);
  int _faces = 0;

  /// Where the faces of each distance start in [_order].
  final Int32List _slots = Int32List(1 << 15);

  final Float64List _corners = Float64List(4 * _perCorner),
      _clipped = Float64List(24);
  final List<TileDraw> _found = [];

  static const _near = 0.05;

  void dispose() {}

  void paint(ui.Canvas canvas, RenderFrame frame) {
    final view = frame.view, sheet = frame.sheet;
    for (final layer in sheet.extrusions) {
      if (!frame.shows(layer)) continue;
      final ownLook = frame.looksAfter(layer);
      final standing = ownLook ? frame.standing : 1.0;
      final opacity =
          (asNumber(layer.opacity(frame.context)) ?? 1).clamp(0.0, 1.0) *
          (ownLook ? MapLook.seen(standing) : 1);
      if (opacity == 0) continue;
      _vertices = _faces = 0;
      final (mx, my) = layer.moved(frame.context, view.bearing);
      final origin = frame.origin.translate(mx, my);
      final gradient =
          sheet.buckets[layer.bucket].extrude?.verticalGradient ?? true;
      for (var s = 0; s < frame.ideal.length; s++) {
        _found
          ..clear()
          ..addAll(frame.ideal[s])
          ..addAll(frame.fallback[s]);
        for (var t = 0; t < _found.length; t++) {
          final d = _found[t];
          for (final e in d.tile.extrusions) {
            if (e.bucket != layer.bucket) continue;
            _collect(
              view,
              d,
              e,
              origin,
              (1 - d.sunk) * standing,
              sheet.light,
              gradient,
              ownLook ? sheet.look!.tint : const [1, 1, 1],
              t < frame.ideal[s].length ? const [] : frame.ideal[s],
            );
          }
        }
      }
      _found.clear();
      if (_faces == 0) continue;
      if (opacity < 1) {
        canvas.saveLayer(
          null,
          ui.Paint()..color = ui.Color.fromRGBO(0, 0, 0, opacity),
        );
      }
      _draw(canvas);
      if (opacity < 1) canvas.restore();
    }
  }

  void _draw(ui.Canvas canvas) {
    _slots.fillRange(0, _slots.length, 0);
    for (var f = 0; f < _faces; f++) {
      _slots[_away[f]]++;
    }
    var before = 0;
    for (var s = _slots.length - 1; s >= 0; s--) {
      final count = _slots[s];
      _slots[s] = before;
      before += count;
    }
    for (var f = 0; f < _faces; f++) {
      _order[_slots[_away[f]]++] = f;
    }
    final positions = Float32List(_vertices * 2);
    final colors = Int32List(_vertices);
    var to = 0;
    for (var i = 0; i < _faces; i++) {
      final face = _order[i], end = _starts[face + 1];
      for (var v = _starts[face]; v < end; v++) {
        positions[to * 2] = _positions[v * 2];
        positions[to * 2 + 1] = _positions[v * 2 + 1];
        colors[to++] = _colors[v];
      }
    }
    canvas.drawVertices(
      ui.Vertices.raw(ui.VertexMode.triangles, positions, colors: colors),
      ui.BlendMode.dst,
      ui.Paint(),
    );
  }

  /// Which edges of the screen the point is past, and 16 when it is behind
  /// the camera, where no edge counts.
  static int _past(MapView view, double x, double y, double z) {
    view.projectAt(x, y, z);
    return view.outDepth < _near ? 16 : _pastEdges(view, view.outX, view.outY);
  }

  static int _pastEdges(MapView view, double x, double y) =>
      (x < 0
          ? 1
          : x > view.width
          ? 2
          : 0) |
      (y < 0
          ? 4
          : y > view.height
          ? 8
          : 0);

  static const _perCorner = 6;

  void _corner(MapView view, int at, double x, double y, double z) {
    view.projectAt(x, y, z);
    final c = _corners, i = at * _perCorner;
    c[i] = x;
    c[i + 1] = y;
    c[i + 2] = z;
    c[i + 3] = view.outDepth;
    c[i + 4] = view.outX;
    c[i + 5] = view.outY;
  }

  int _shown = 0;

  /// Works out what shows of the face over the first [n] of [_corners], cut
  /// off in front of the camera, for [_add]. False when nothing does.
  bool _shows(MapView view, int n, double bottom, double top) {
    final out = _clipped, c = _corners;
    var m = 0, past = 15;
    void put(double x, double y, double z) {
      past &= _pastEdges(view, x, y);
      out[m * 3] = x;
      out[m * 3 + 1] = y;
      out[m * 3 + 2] = top > bottom ? (z - bottom) / (top - bottom) : 1;
      m++;
    }

    for (var i = 0; i < n; i++) {
      final a = i * _perCorner, b = (i + 1 == n ? 0 : i + 1) * _perCorner;
      final da = c[a + 3], db = c[b + 3];
      if (da >= _near) put(c[a + 4], c[a + 5], c[a + 2]);
      if ((da >= _near) != (db >= _near)) {
        final t = (_near - da) / (db - da);
        final z = c[a + 2] + (c[b + 2] - c[a + 2]) * t;
        view.projectAt(
          c[a] + (c[b] - c[a]) * t,
          c[a + 1] + (c[b + 1] - c[a + 1]) * t,
          z,
        );
        put(view.outX, view.outY, z);
      }
    }
    _shown = m;
    return m >= 3 && past == 0;
  }

  /// Adds what [_shows] found of a face [far] away, coloured [low] at its
  /// foot and [high] at its top.
  void _add(double far, int low, int high) {
    _reserve((_shown - 2) * 3);
    _away[_faces] = math.min((far * 4).toInt(), _slots.length - 1);
    for (var i = 2; i < _shown; i++) {
      _vertex(0, low, high);
      _vertex(i - 1, low, high);
      _vertex(i, low, high);
    }
    _starts[++_faces] = _vertices;
  }

  void _vertex(int at, int low, int high) {
    _positions[_vertices * 2] = _clipped[at * 3];
    _positions[_vertices * 2 + 1] = _clipped[at * 3 + 1];
    final t = _clipped[at * 3 + 2];
    _colors[_vertices++] = t <= 0
        ? low
        : t >= 1
        ? high
        : ui.Color.lerp(ui.Color(low), ui.Color(high), t)!.toARGB32();
  }

  void _reserve(int more) {
    if ((_vertices + more) * 2 > _positions.length) {
      final size = math.max(_positions.length * 2, (_vertices + more) * 4);
      _positions = Float32List(size)..setAll(0, _positions);
      _colors = Int32List(size ~/ 2)..setAll(0, _colors);
    }
    if (_faces == _away.length) {
      final size = _faces * 2;
      _away = Int32List(size)..setAll(0, _away);
      _starts = Int32List(size + 1)..setAll(0, _starts);
      _order = Int32List(size);
    }
  }

  /// Adds the walls and roofs of [e] that show, but for those over the
  /// tiles [others], which have their own.
  void _collect(
    MapView view,
    TileDraw d,
    BuiltExtrusion e,
    ui.Offset origin,
    double rise,
    ExtrusionLight light,
    bool gradient,
    List<double> tint,
    List<TileDraw> others,
  ) {
    final cam = view.cameraGround;
    final perMetre = perMetreAt(view) * rise;
    final scale = d.size / tileExtent;
    final ox = origin.dx + d.left, oy = origin.dy + d.top;
    final info = e.info, w = e.walls, bounds = e.index.bounds;
    final rp = e.roof, ri = e.roofIndices;
    bool elsewhere(double x, double y) {
      for (final o in others) {
        final dx = x - origin.dx - o.left, dy = y - origin.dy - o.top;
        if (dx >= 0 && dy >= 0 && dx < o.size && dy < o.size) return true;
      }
      return false;
    }

    double away(double x, double y) {
      final dx = x - cam.x, dy = y - cam.y;
      return math.sqrt(dx * dx + dy * dy);
    }

    for (var b = 0; b < e.count; b++) {
      final i = b * BuiltExtrusion.stride;
      final top = info[i] * perMetre, bottom = info[i + 1] * perMetre;
      final left = ox + bounds[b * 4] * scale;
      final up = oy + bounds[b * 4 + 1] * scale;
      final right = ox + bounds[b * 4 + 2] * scale;
      final down = oy + bounds[b * 4 + 3] * scale;
      final past =
          _past(view, left, up, bottom) &
          _past(view, right, up, bottom) &
          _past(view, left, down, bottom) &
          _past(view, right, down, bottom) &
          _past(view, left, up, top) &
          _past(view, right, up, top) &
          _past(view, left, down, top) &
          _past(view, right, down, top);
      if (past != 0) continue;
      final r = info[i + 8] * tint[0], g = info[i + 9] * tint[1];
      final bl = info[i + 10] * tint[2];
      final alpha = (info[i + 11] * 255).round() << 24;
      final firstWall = info[i + 4].toInt(), walls = info[i + 5].toInt();
      for (var j = firstWall; j < firstWall + walls; j++) {
        final x0 = ox + w[j * 4] * scale, y0 = oy + w[j * 4 + 1] * scale;
        final x1 = ox + w[j * 4 + 2] * scale, y1 = oy + w[j * 4 + 3] * scale;
        final nx = y1 - y0, ny = x0 - x1;
        if (nx == 0 && ny == 0) continue;
        final mx = (x0 + x1) / 2, my = (y0 + y1) / 2;
        if (nx * (mx - cam.x) + ny * (my - cam.y) >= 0) continue;
        if (others.isNotEmpty && elsewhere(mx, my)) continue;
        _corner(view, 0, x0, y0, bottom);
        _corner(view, 1, x1, y1, bottom);
        _corner(view, 2, x1, y1, top);
        _corner(view, 3, x0, y0, top);
        if (!_shows(view, 4, bottom, top)) continue;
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
        _add(math.max(away(x0, y0), away(x1, y1)), lit(0), lit(1));
      }
      final roofColor =
          alpha | light.shade(r, g, bl, 0, 0, 1, bearing: view.bearing);
      final firstRoof = info[i + 6].toInt(), roofs = info[i + 7].toInt();
      for (var j = firstRoof; j < firstRoof + roofs; j += 3) {
        var mx = 0.0, my = 0.0, near = double.infinity;
        for (var c = 0; c < 3; c++) {
          final v = ri[j + c].toInt();
          final x = ox + rp[v * 2] * scale, y = oy + rp[v * 2 + 1] * scale;
          mx += x / 3;
          my += y / 3;
          near = math.min(near, away(x, y));
          _corner(view, c, x, y, top);
        }
        if (others.isNotEmpty && elsewhere(mx, my)) continue;
        if (_shows(view, 3, top, top)) _add(near, roofColor, roofColor);
      }
    }
  }
}
