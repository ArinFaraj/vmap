import 'dart:ui';

import 'package:flutter/foundation.dart';

/// Where each colour of a [VmapPalette] sits in [PaletteTones.tones].
abstract final class Tone {
  static const background = 0;
  static const residential = 1;
  static const commercial = 2;
  static const school = 3;
  static const hospital = 4;
  static const sand = 5;
  static const grass = 6;
  static const park = 7;
  static const wood = 8;
  static const pitch = 9;
  static const water = 10;
  static const aeroway = 11;
  static const pedestrian = 12;
  static const building = 13;
  static const casing = 14;
  static const road = 15;
  static const roadMajor = 16;
  static const trunk = 17;
  static const trunkCasing = 18;
  static const motorway = 19;
  static const motorwayCasing = 20;
  static const path = 21;
  static const rail = 22;
  static const boundary = 23;
  static const labelPrimary = 24;
  static const labelSecondary = 25;
  static const labelRoad = 26;
  static const labelWater = 27;
  static const halo = 28;
  static const labelMarker = 29;
  static const count = 30;
}

/// The colours of the built in style, by what they paint.
@immutable
class VmapPalette {
  /// A palette of every colour the built in style paints.
  const VmapPalette({
    required this.background,
    required this.residential,
    required this.commercial,
    required this.school,
    required this.hospital,
    required this.sand,
    required this.grass,
    required this.park,
    required this.wood,
    required this.pitch,
    required this.water,
    required this.aeroway,
    required this.pedestrian,
    required this.building,
    required this.casing,
    required this.road,
    required this.roadMajor,
    required this.trunk,
    required this.trunkCasing,
    required this.motorway,
    required this.motorwayCasing,
    required this.path,
    required this.rail,
    required this.boundary,
    required this.labelPrimary,
    required this.labelSecondary,
    required this.labelRoad,
    required this.labelWater,
    required this.halo,
    required this.labelMarker,
  });

  /// Land with nothing else on it.
  final Color background;

  /// Residential areas.
  final Color residential;

  /// Shops, offices and industry.
  final Color commercial;

  /// School and university grounds.
  final Color school;

  /// Hospital grounds.
  final Color hospital;

  /// Sand and beaches.
  final Color sand;

  /// Grass and farmland.
  final Color grass;

  /// Parks.
  final Color park;

  /// Woods and forests.
  final Color wood;

  /// Sports pitches.
  final Color pitch;

  /// Water.
  final Color water;

  /// Runways and aprons.
  final Color aeroway;

  /// Pedestrian streets and squares.
  final Color pedestrian;

  /// Buildings.
  final Color building;

  /// The edges of ordinary roads.
  final Color casing;

  /// Ordinary roads.
  final Color road;

  /// Primary and secondary roads.
  final Color roadMajor;

  /// Trunk roads.
  final Color trunk;

  /// The edges of trunk roads.
  final Color trunkCasing;

  /// Motorways.
  final Color motorway;

  /// The edges of motorways.
  final Color motorwayCasing;

  /// Paths and tracks.
  final Color path;

  /// Railways.
  final Color rail;

  /// Country and state borders.
  final Color boundary;

  /// The names of places.
  final Color labelPrimary;

  /// Lesser names, such as of points of interest.
  final Color labelSecondary;

  /// Road names.
  final Color labelRoad;

  /// The names of seas, lakes and rivers.
  final Color labelWater;

  /// The outline around label text.
  final Color halo;

  /// The names written beside the app's markers.
  final Color labelMarker;

  /// This palette with the given colours changed.
  VmapPalette copyWith({
    Color? background,
    Color? residential,
    Color? commercial,
    Color? school,
    Color? hospital,
    Color? sand,
    Color? grass,
    Color? park,
    Color? wood,
    Color? pitch,
    Color? water,
    Color? aeroway,
    Color? pedestrian,
    Color? building,
    Color? casing,
    Color? road,
    Color? roadMajor,
    Color? trunk,
    Color? trunkCasing,
    Color? motorway,
    Color? motorwayCasing,
    Color? path,
    Color? rail,
    Color? boundary,
    Color? labelPrimary,
    Color? labelSecondary,
    Color? labelRoad,
    Color? labelWater,
    Color? halo,
    Color? labelMarker,
  }) => VmapPalette(
    background: background ?? this.background,
    residential: residential ?? this.residential,
    commercial: commercial ?? this.commercial,
    school: school ?? this.school,
    hospital: hospital ?? this.hospital,
    sand: sand ?? this.sand,
    grass: grass ?? this.grass,
    park: park ?? this.park,
    wood: wood ?? this.wood,
    pitch: pitch ?? this.pitch,
    water: water ?? this.water,
    aeroway: aeroway ?? this.aeroway,
    pedestrian: pedestrian ?? this.pedestrian,
    building: building ?? this.building,
    casing: casing ?? this.casing,
    road: road ?? this.road,
    roadMajor: roadMajor ?? this.roadMajor,
    trunk: trunk ?? this.trunk,
    trunkCasing: trunkCasing ?? this.trunkCasing,
    motorway: motorway ?? this.motorway,
    motorwayCasing: motorwayCasing ?? this.motorwayCasing,
    path: path ?? this.path,
    rail: rail ?? this.rail,
    boundary: boundary ?? this.boundary,
    labelPrimary: labelPrimary ?? this.labelPrimary,
    labelSecondary: labelSecondary ?? this.labelSecondary,
    labelRoad: labelRoad ?? this.labelRoad,
    labelWater: labelWater ?? this.labelWater,
    halo: halo ?? this.halo,
    labelMarker: labelMarker ?? this.labelMarker,
  );

  /// Quiet surfaces and inks: near white land, white streets on fine edges,
  /// soft greens and blue water, with gold for highways alone. Saturated
  /// blue is left for the app's own markers.
  static const light = VmapPalette(
    background: Color(0xFFF4F4F2),
    residential: Color(0xFFEDEDEB),
    commercial: Color(0xFFF0ECEC),
    school: Color(0xFFF3EEE1),
    hospital: Color(0xFFF9E7E6),
    sand: Color(0xFFF3EBD3),
    grass: Color(0xFFDDECD2),
    park: Color(0xFFC8E5BD),
    wood: Color(0xFFBADBB0),
    pitch: Color(0xFFA9D8B3),
    water: Color(0xFF9BCDE9),
    aeroway: Color(0xFFE1E4EA),
    pedestrian: Color(0xFFFAFAF8),
    building: Color(0xFFE4E3E0),
    casing: Color(0xFFC9CBCE),
    road: Color(0xFFFFFFFF),
    roadMajor: Color(0xFFFFFFFF),
    trunk: Color(0xFFFFE5A8),
    trunkCasing: Color(0xFFD9B567),
    motorway: Color(0xFFFFCF78),
    motorwayCasing: Color(0xFFDDA651),
    path: Color(0xFFFFFFFF),
    rail: Color(0xFFB3B8C0),
    boundary: Color(0xFF8E98A8),
    labelPrimary: Color(0xFF262B33),
    labelSecondary: Color(0xFF5B626D),
    labelRoad: Color(0xFF565D69),
    labelWater: Color(0xFF1F6E9E),
    halo: Color(0xFFFFFFFF),
    labelMarker: Color(0xFF006BB2),
  );

  /// The same map by night: slate land, clearly blue water, streets that
  /// get lighter with their rank, and gold for highways alone.
  static const dark = VmapPalette(
    background: Color(0xFF1B232F),
    residential: Color(0xFF1F2835),
    commercial: Color(0xFF232C3A),
    school: Color(0xFF252D38),
    hospital: Color(0xFF33292F),
    sand: Color(0xFF35322D),
    grass: Color(0xFF23332D),
    park: Color(0xFF223A30),
    wood: Color(0xFF1F352C),
    pitch: Color(0xFF2B4A3C),
    water: Color(0xFF123A54),
    aeroway: Color(0xFF273142),
    pedestrian: Color(0xFF27313F),
    building: Color(0xFF2A3545),
    casing: Color(0xFF151B25),
    road: Color(0xFF414D5F),
    roadMajor: Color(0xFF5F6E83),
    trunk: Color(0xFFA38C64),
    trunkCasing: Color(0xFF151B25),
    motorway: Color(0xFFD8AD69),
    motorwayCasing: Color(0xFF151B25),
    path: Color(0xFF4B535F),
    rail: Color(0xFF4F5866),
    boundary: Color(0xFF808B9B),
    labelPrimary: Color(0xFFEEF1F5),
    labelSecondary: Color(0xFFA9B1BD),
    labelRoad: Color(0xFFC6CDD6),
    labelWater: Color(0xFF86BFE0),
    halo: Color(0xFF151B25),
    labelMarker: Color(0xFF6CC1F5),
  );

  @override
  bool operator ==(Object other) =>
      other is VmapPalette &&
      other.background == background &&
      other.residential == residential &&
      other.commercial == commercial &&
      other.school == school &&
      other.hospital == hospital &&
      other.sand == sand &&
      other.grass == grass &&
      other.park == park &&
      other.wood == wood &&
      other.pitch == pitch &&
      other.water == water &&
      other.aeroway == aeroway &&
      other.pedestrian == pedestrian &&
      other.building == building &&
      other.casing == casing &&
      other.road == road &&
      other.roadMajor == roadMajor &&
      other.trunk == trunk &&
      other.trunkCasing == trunkCasing &&
      other.motorway == motorway &&
      other.motorwayCasing == motorwayCasing &&
      other.path == path &&
      other.rail == rail &&
      other.boundary == boundary &&
      other.labelPrimary == labelPrimary &&
      other.labelSecondary == labelSecondary &&
      other.labelRoad == labelRoad &&
      other.labelWater == labelWater &&
      other.halo == halo &&
      other.labelMarker == labelMarker;

  @override
  int get hashCode => Object.hashAll(tones);
}

/// The palette as the built in style reads it, indexed by [Tone].
extension PaletteTones on VmapPalette {
  List<int> get tones => [
    background.toARGB32(),
    residential.toARGB32(),
    commercial.toARGB32(),
    school.toARGB32(),
    hospital.toARGB32(),
    sand.toARGB32(),
    grass.toARGB32(),
    park.toARGB32(),
    wood.toARGB32(),
    pitch.toARGB32(),
    water.toARGB32(),
    aeroway.toARGB32(),
    pedestrian.toARGB32(),
    building.toARGB32(),
    casing.toARGB32(),
    road.toARGB32(),
    roadMajor.toARGB32(),
    trunk.toARGB32(),
    trunkCasing.toARGB32(),
    motorway.toARGB32(),
    motorwayCasing.toARGB32(),
    path.toARGB32(),
    rail.toARGB32(),
    boundary.toARGB32(),
    labelPrimary.toARGB32(),
    labelSecondary.toARGB32(),
    labelRoad.toARGB32(),
    labelWater.toARGB32(),
    halo.toARGB32(),
    labelMarker.toARGB32(),
  ];
}
