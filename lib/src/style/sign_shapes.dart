import 'dart:math' as math;
import 'dart:typed_data';

/// The sprite address of the built in style, whose images [SignShapes] draws.
const builtInSigns = 'vmap:signs';

/// The road sign and the place icons of the built in style, drawn for vmap
/// from circles, boxes and lines as distance fields, so the style colours
/// them. All are cells of one sheet, [cell] logical pixels a side.
abstract final class SignShapes {
  static const cell = 22, across = 7, ratio = 2;

  /// The name of the road sign's cell.
  static const road = 'road-sign';

  /// Radii of the road sign's plate: from its middle to its sides, before it
  /// is stretched, and of its corners.
  static const plateX = 6.0, plateY = 7.0, plateCorner = 3.5;

  static const _disc = 8.5;
  static const _middle = cell / 2;

  static final List<(List<String>, _Shape)> _cells = [
    (const [road], _box(0, 0, plateX, plateY, plateCorner)),
    (
      const ['restaurant', 'fast_food'],
      _any([
        _line(-2.4, -4.3, -2.4, 4.3, 0.75),
        _line(-4, -4.3, -4, -1.8, 0.55),
        _line(-0.8, -4.3, -0.8, -1.8, 0.55),
        _line(-4, -1.6, -0.8, -1.6, 0.75),
        _line(3, -4.2, 3, 4.3, 0.75),
        _polygon([3.2, -4.6, 1.3, -2, 1.3, 0.8, 3.2, 0.8]),
      ]),
    ),
    (
      const ['cafe', 'bakery', 'ice_cream'],
      _any([
        _box(-0.9, -0.6, 3, 2.7, 1.2),
        _cut(_dot(2.4, -0.9, 2.1), _dot(2.4, -0.9, 0.9)),
        _line(-4, 3.9, 2.4, 3.9, 0.6),
      ]),
    ),
    (
      const ['bar', 'beer', 'alcohol_shop'],
      _any([
        _polygon([-4.4, -4.2, 4.4, -4.2, 0, 0.9]),
        _line(0, 0, 0, 3.9, 0.65),
        _line(-2.2, 4, 2.2, 4, 0.6),
      ]),
    ),
    (
      const [
        'shop',
        'grocery',
        'clothing_store',
        'furniture',
        'florist',
        'laundry',
        'hairdresser',
      ],
      _any([
        _polygon([-3.5, -1.7, 3.5, -1.7, 4.1, 4.3, -4.1, 4.3]),
        _cut(_dot(0, -2, 2.5), _dot(0, -2, 1.3)),
      ]),
    ),
    (
      const ['lodging'],
      _any([
        _line(-4.6, -3, -4.6, 3.4, 0.65),
        _line(4.6, 0.6, 4.6, 3.4, 0.65),
        _box(0, 1, 4.6, 0.95, 0.3),
        _dot(-2.6, -1.5, 1.2),
        _box(1.7, -1.1, 2.6, 1, 0.7),
      ]),
    ),
    (
      const ['park', 'garden', 'golf'],
      _any([
        _dot(0, -2.5, 2.4),
        _dot(-2, -0.3, 2.2),
        _dot(2, -0.3, 2.2),
        _line(0, 0, 0, 4.4, 0.75),
      ]),
    ),
    (
      const ['stadium', 'pitch', 'sports_centre', 'playground'],
      _any([
        _line(-2.8, 0, 2.8, 0, 0.7),
        _line(-2.7, -2.7, -2.7, 2.7, 0.9),
        _line(2.7, -2.7, 2.7, 2.7, 0.9),
        _line(-4.7, -1.3, -4.7, 1.3, 0.7),
        _line(4.7, -1.3, 4.7, 1.3, 0.7),
      ]),
    ),
    (const ['attraction', 'zoo', 'aquarium', 'theme_park'], _star(5, 2.3)),
    (
      const ['museum', 'town_hall', 'courthouse', 'bank'],
      _any([
        _polygon([0, -5, 4.8, -2, -4.8, -2]),
        _line(-3.2, -1, -3.2, 2.4, 0.7),
        _line(0, -1, 0, 2.4, 0.7),
        _line(3.2, -1, 3.2, 2.4, 0.7),
        _line(-4.2, 3.8, 4.2, 3.8, 0.7),
      ]),
    ),
    (
      const ['castle', 'monument', 'ruins'],
      _cut(
        _any([
          _box(0, 1.2, 3.1, 3.2, 0.1),
          _box(-3.1, -2.8, 0.95, 1.5, 0.1),
          _box(0, -2.8, 0.95, 1.5, 0.1),
          _box(3.1, -2.8, 0.95, 1.5, 0.1),
          _box(0, -1.6, 4.05, 0.8, 0.1),
        ]),
        _any([_dot(0, 2.2, 1.1), _box(0, 3.6, 1.1, 1.4, 0)]),
      ),
    ),
    (
      const ['theatre', 'cinema'],
      _cut(
        _box(0, 0, 4.7, 3.5, 0.9),
        _polygon([-1.3, -1.9, 2.1, 0, -1.3, 1.9]),
      ),
    ),
    (
      const ['music'],
      _any([
        _dot(-2.2, 3, 1.6),
        _dot(2.8, 2.2, 1.6),
        _line(-1.1, 2.8, -1.1, -3.2, 0.55),
        _line(3.9, 2, 3.9, -4, 0.55),
        _line(-1.1, -3.2, 3.9, -4, 0.9),
      ]),
    ),
    (
      const ['art_gallery'],
      _cut(
        _dot(0, 0, 4.7),
        _any([
          _dot(-2.2, -1.4, 0.95),
          _dot(0.7, -2.5, 0.95),
          _dot(-1.9, 1.6, 0.95),
          _dot(2.6, 2.4, 1.9),
        ]),
      ),
    ),
    (
      const ['hospital', 'pharmacy', 'doctors', 'dentist'],
      _any([_box(0, 0, 1.45, 4.3, 0.4), _box(0, 0, 4.3, 1.45, 0.4)]),
    ),
    (
      const ['railway'],
      _any([
        _cut(
          _box(0, -0.8, 3.4, 4, 1.6),
          _any([
            _box(0, -1.9, 2, 1.1, 0.3),
            _dot(-1.6, 1.4, 0.7),
            _dot(1.6, 1.4, 0.7),
          ]),
        ),
        _line(-1.7, 3.6, -2.8, 4.9, 0.5),
        _line(1.7, 3.6, 2.8, 4.9, 0.5),
      ]),
    ),
    (
      const ['bus'],
      _any([
        _cut(
          _box(0, -0.4, 4, 3.8, 1),
          _any([
            _box(0, -1.4, 2.8, 1.3, 0.3),
            _dot(-2.2, 1.7, 0.65),
            _dot(2.2, 1.7, 0.65),
          ]),
        ),
        _line(-2.5, 3.4, -2.5, 4.4, 0.75),
        _line(2.5, 3.4, 2.5, 4.4, 0.75),
      ]),
    ),
    (
      const ['ferry_terminal', 'harbor'],
      _any([
        _polygon([-4.9, 0.7, 4.9, 0.7, 3.1, 4, -3.1, 4]),
        _box(0, -1.3, 2.6, 1.3, 0.3),
        _line(0, -4.3, 0, -2, 0.7),
      ]),
    ),
    (
      const ['airport', 'aerialway'],
      _any([
        _line(0, -4.4, 0, 3.6, 0.9),
        _polygon([0, -1.8, 5, 1.6, 5, 2.6, 0, 1.2, -5, 2.6, -5, 1.6]),
        _polygon([0, 2.4, 2.2, 4.2, 2.2, 4.9, 0, 4.4, -2.2, 4.9, -2.2, 4.2]),
      ]),
    ),
    (
      const ['fuel', 'charging_station'],
      _any([
        _cut(_box(-1.2, 0, 2.7, 4.3, 0.7), _box(-1.2, -1.9, 1.5, 1.1, 0.2)),
        _line(1.6, 0.6, 3.1, 0.6, 0.5),
        _line(3.1, 0.6, 3.1, 2.9, 0.5),
        _line(3.1, 2.9, 4.4, 2.9, 0.5),
        _line(4.4, 2.9, 4.4, -1.8, 0.5),
        _line(4.4, -1.8, 2.9, -3.4, 0.5),
      ]),
    ),
    (
      const ['parking'],
      _any([
        _line(-1.6, -3.4, -1.6, 3.9, 1),
        _cut(_box(0.2, -1.7, 2.8, 2.7, 2.4), _box(0.2, -1.7, 1, 0.9, 0.8)),
      ]),
    ),
    (
      const ['school', 'college', 'university'],
      _any([
        _polygon([0, -3.7, 5.4, -1, 0, 1.7, -5.4, -1]),
        _polygon([-2.9, 1.7, 0, 3.1, 2.9, 1.7, 2.9, 3.2, 0, 4.6, -2.9, 3.2]),
        _line(4.6, -0.8, 4.6, 2.8, 0.5),
      ]),
    ),
    (
      const ['library'],
      _any([
        _polygon([-0.5, -2.5, -4.8, -3.6, -4.8, 2.6, -0.5, 3.8]),
        _polygon([0.5, -2.5, 4.8, -3.6, 4.8, 2.6, 0.5, 3.8]),
      ]),
    ),
    (
      const ['post'],
      _cut(
        _box(0, 0, 4.7, 3.4, 0.5),
        _any([_line(-4.4, -2.8, 0, 0.6, 0.5), _line(4.4, -2.8, 0, 0.6, 0.5)]),
      ),
    ),
    (
      const ['police'],
      _polygon([
        0,
        -4.8,
        4,
        -3.4,
        4,
        0.4,
        2.6,
        3,
        0,
        4.9,
        -2.6,
        3,
        -4,
        0.4,
        -4,
        -3.4,
      ]),
    ),
    (
      const ['muslim'],
      _any([
        _cut(_dot(-0.6, 0, 4.4), _dot(1.1, 0, 3.5)),
        _moved(2.6, 0, _star(1.9, 0.9)),
      ]),
    ),
    (
      const ['christian'],
      _any([_line(0, -4.3, 0, 4.4, 0.95), _line(-2.8, -1.6, 2.8, -1.6, 0.95)]),
    ),
  ];

  /// The corner of each image in the sheet, in cells, by its name.
  static final Map<String, (int, int)> places = {
    for (final (i, (names, _)) in _cells.indexed)
      for (final name in names) name: (i % across, i ~/ across),
  };

  static const int width = across * cell * ratio;
  static final int height =
      ((_cells.length + across - 1) ~/ across) * cell * ratio;

  /// The sheet's premultiplied pixels: white, with the distance to the
  /// shape's edge in the alpha, as MapLibre reads a sprite's field.
  static Uint8List draw() {
    final out = Uint32List(width * height);
    const side = cell * ratio;
    for (final (i, (names, shape)) in _cells.indexed) {
      final plate = names.first == road;
      final left = i % across * side, top = i ~/ across * side;
      for (var row = 0; row < side; row++) {
        final y = (row + 0.5) / ratio - _middle;
        var at = (top + row) * width + left;
        for (var column = 0; column < side; column++, at++) {
          final x = (column + 0.5) / ratio - _middle;
          final double away;
          if (plate) {
            away = shape(x, y);
          } else {
            final disc = math.sqrt(x * x + y * y) - _disc;
            // The shape is cut out of the disc, and never so deep that the
            // rim's colour does not fill it.
            away = disc > -1
                ? disc
                : math.max(disc, math.min(-shape(x, y), 0.8));
          }
          final field = 191.75 - away * 31.875;
          if (field < 1) continue;
          out[at] = (field < 255 ? field.toInt() : 255) * 0x01010101;
        }
      }
    }
    return out.buffer.asUint8List();
  }

  static _Shape _dot(double cx, double cy, double r) => (x, y) {
    final dx = x - cx, dy = y - cy;
    return math.sqrt(dx * dx + dy * dy) - r;
  };

  static _Shape _box(double cx, double cy, double w, double h, double round) =>
      (x, y) {
        final dx = (x - cx).abs() - w + round, dy = (y - cy).abs() - h + round;
        final ox = math.max(dx, 0.0), oy = math.max(dy, 0.0);
        return math.sqrt(ox * ox + oy * oy) +
            math.min(math.max(dx, dy), 0.0) -
            round;
      };

  /// A line with round ends, [half] of its width to each side.
  static _Shape _line(double x1, double y1, double x2, double y2, double half) {
    final dx = x2 - x1, dy = y2 - y1, length = dx * dx + dy * dy;
    return (x, y) {
      final t = (((x - x1) * dx + (y - y1) * dy) / length).clamp(0.0, 1.0);
      final ox = x - x1 - dx * t, oy = y - y1 - dy * t;
      return math.sqrt(ox * ox + oy * oy) - half;
    };
  }

  /// The polygon of [corners], x and y in turn, a little rounded.
  static _Shape _polygon(List<double> corners) => (x, y) {
    var nearest = double.infinity, inside = false;
    for (var i = 0, j = corners.length - 2; i < corners.length; j = i, i += 2) {
      final ax = corners[i], ay = corners[i + 1];
      final ex = corners[j] - ax, ey = corners[j + 1] - ay;
      final wx = x - ax, wy = y - ay;
      final t = ((wx * ex + wy * ey) / (ex * ex + ey * ey)).clamp(0.0, 1.0);
      final ox = wx - ex * t, oy = wy - ey * t;
      nearest = math.min(nearest, ox * ox + oy * oy);
      if ((ay > y) != (ay + ey > y) && x < ax + ex * (y - ay) / ey) {
        inside = !inside;
      }
    }
    return (inside ? -1 : 1) * math.sqrt(nearest) - 0.2;
  };

  static _Shape _star(double outer, double inner) => _polygon([
    for (var i = 0; i < 10; i++) ...[
      math.sin(i * math.pi / 5) * (i.isEven ? outer : inner),
      -math.cos(i * math.pi / 5) * (i.isEven ? outer : inner),
    ],
  ]);

  static _Shape _moved(double dx, double dy, _Shape shape) =>
      (x, y) => shape(x - dx, y - dy);

  static _Shape _any(List<_Shape> shapes) => (x, y) {
    var nearest = double.infinity;
    for (final shape in shapes) {
      nearest = math.min(nearest, shape(x, y));
    }
    return nearest;
  };

  static _Shape _cut(_Shape from, _Shape hole) =>
      (x, y) => math.max(from(x, y), -hole(x, y));
}

/// How far the point x, y is from a shape's edge, below 0 inside it, in
/// logical pixels from the cell's middle.
typedef _Shape = double Function(double x, double y);
