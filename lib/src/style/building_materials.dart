import 'expr.dart';

/// What the houses of a town are made of: `vmap:materials` in a style's root
/// `light`, vmap's own. Tiles hold hundreds of houses in one feature, so an
/// expression gives them all one colour. This gives each house colours of its
/// own, for its walls and for its roof, as its tile is built: a frame has no
/// more to draw for it.
///
/// Houses of one block are mostly of one stone. Which colours a house gets
/// depends on where it stands, so they are the same on every visit.
class BuildingMaterials {
  const BuildingMaterials(this.kinds, {this.own});

  /// Reads [json], or gives null where it names no colours:
  ///
  /// - `kinds`, a list. A house is of the first kind it fits: `to-height` is
  ///   the height in metres a house of it stays under, `from-area` the square
  ///   metres it covers at least, both left out where they don't matter. Its
  ///   `walls` and `roofs` are lists of colours.
  /// - `own`, the property of a building that holds the colour of its walls,
  ///   for those whose colour is known.
  static BuildingMaterials? of(Object? json) {
    if (json is! Map) return null;
    final context = EvalContext();
    List<Rgba> colors(Object? list) => [
      if (list is List)
        for (final color in list) ?Rgba.of(compileExpr(color)(context)),
    ];
    final kinds = <BuildingKind>[];
    if (json['kinds'] case final List<Object?> list) {
      for (final kind in list) {
        if (kind is! Map) continue;
        final walls = colors(kind['walls']), roofs = colors(kind['roofs']);
        if (walls.isEmpty || roofs.isEmpty) continue;
        kinds.add(
          BuildingKind(
            walls,
            roofs,
            toHeight: asNumber(kind['to-height'])?.toDouble(),
            fromArea: (asNumber(kind['from-area']) ?? 0).toDouble(),
          ),
        );
      }
    }
    if (kinds.isEmpty) return null;
    return BuildingMaterials(
      kinds,
      own: switch (json['own']) {
        final String name => name,
        _ => null,
      },
    );
  }

  final List<BuildingKind> kinds;
  final String? own;

  /// How wide a block is, in the units of a tile that is not cut.
  static const _block = 256;

  /// The colours of the walls and of the roof of a house [height] metres tall
  /// over [area] square metres, whose middle is at [x], [y] in the units of the
  /// tile it was made for. [own] is the known colour of its walls. Null where it
  /// is of no kind.
  (int walls, int roof)? colorsOf(
    int x,
    int y,
    double height,
    double area, {
    Rgba? own,
  }) {
    for (var k = 0; k < kinds.length; k++) {
      final kind = kinds[k];
      if (height >= (kind.toHeight ?? double.infinity)) continue;
      if (area < kind.fromArea) continue;
      final block = _chance(x ~/ _block, y ~/ _block, 1 + k);
      final house = _chance(x, y, 11), other = _chance(x, y, 12);
      final roofBlock = _chance(x ~/ _block, y ~/ _block, 21 + k);
      final roofHouse = _chance(x, y, 22);
      // One in four is a neighbour that was built later.
      var wall = _pick(kind.walls, house < 0.25 ? other : block);
      final roof = _pick(kind.roofs, house > 0.75 ? roofHouse : roofBlock);
      if (own != null) wall = _calmed(own, wall);
      final shade = 0.94 + 0.12 * _chance(x, y, 31);
      return (_packed(wall, shade), _packed(roof, 0.95 + 0.1 * roofHouse));
    }
    return null;
  }

  static Rgba _pick(List<Rgba> colors, double chance) =>
      colors[(chance * colors.length).floor()];

  /// [own] as paint on a house: maps are full of plain `red` and `blue`, which
  /// no wall is.
  static Rgba _calmed(Rgba own, Rgba wall) {
    final grey = own.r * 0.3 + own.g * 0.59 + own.b * 0.11;
    double of(double v, double w) => (v + grey) * 0.3 + w * 0.4;
    return Rgba(of(own.r, wall.r), of(own.g, wall.g), of(own.b, wall.b), 1);
  }

  static int _packed(Rgba c, double shade) {
    int of(double v) => (v * shade * 255).round().clamp(0, 255);
    return of(c.r) + of(c.g) * 256 + of(c.b) * 65536;
  }

  /// From 0 up to 1, always the same for the same numbers. What it multiplies
  /// stays exact in a browser.
  static double _chance(int a, int b, int salt) {
    var h = (a * 374761 + b * 668265 + salt * 224682) % 999983;
    h = (h * h + 12345) % 999979;
    h = (h * h + 54321) % 999961;
    return h / 999961;
  }

  /// Tiles built for other materials are built anew.
  String get shape => [
    own,
    for (final kind in kinds) ...[
      kind.toHeight,
      kind.fromArea,
      for (final c in [...kind.walls, ...kind.roofs]) _packed(c, 1),
      kind.walls.length,
    ],
  ].join(',');
}

/// One kind of house of [BuildingMaterials].
class BuildingKind {
  const BuildingKind(
    this.walls,
    this.roofs, {
    this.toHeight,
    this.fromArea = 0,
  });

  final List<Rgba> walls, roofs;
  final double? toHeight;
  final double fromArea;
}
