import 'dart:math' as math;
import 'dart:ui' show Color;

import 'hills.dart';
import 'look.dart';
import 'palette.dart';
import 'sign_shapes.dart';
import 'style_model.dart' show FillLayer, SymbolLayer;

/// The package's own style as a MapLibre style document, for tiles in the
/// OpenMapTiles schema.
Map<String, Object?> builtInStyle(
  VmapPalette palette, {
  required String tileJsonUrl,
  required List<String> nameKeys,
  VmapHills? hills,
}) {
  final tones = palette.tones;
  final night = palette.background.computeLuminance() < 0.2;
  String tone(int t) {
    final c = tones[t];
    return 'rgba(${c >> 16 & 255},${c >> 8 & 255},${c & 255},${(c >>> 24) / 255})';
  }

  final layers = <Map<String, Object?>>[
    {
      'id': 'background',
      'type': 'background',
      'paint': {
        // Seen from space, dark land stands out from the sea.
        'background-color': night
            ? [
                'interpolate',
                ['linear'],
                ['zoom'],
                3,
                _blend(palette.background, _moonlit, 0.45),
                6,
                tone(Tone.background),
              ]
            : tone(Tone.background),
      },
    },
  ];

  void fill(
    String id,
    String sourceLayer,
    int color, {
    Object? filter,
    double? minZoom,
    Object? opacity,
    Object? edge,
  }) {
    layers.add({
      'id': id,
      'type': 'fill',
      'source': 'openmaptiles',
      'source-layer': sourceLayer,
      'minzoom': ?minZoom,
      'filter': ?filter,
      if (edge != null) 'metadata': {FillLayer.edgeKey: edge},
      'paint': {'fill-color': tone(color), 'fill-opacity': ?opacity},
    });
  }

  void line(
    String id,
    String sourceLayer,
    Object color,
    Object width, {
    Object? filter,
    double? minZoom,
    bool caps = true,
    bool thin = false,
    Object? blur,
    Object? opacity,
  }) {
    layers.add({
      'id': id,
      'type': 'line',
      'source': 'openmaptiles',
      'source-layer': sourceLayer,
      'minzoom': ?minZoom,
      'filter': [
        'all',
        ['==', r'$type', 'LineString'],
        ?filter,
      ],
      'layout': {
        'line-cap': caps && !thin ? 'round' : 'butt',
        'line-join': thin ? 'miter' : 'round',
      },
      'paint': {
        'line-color': color is int ? tone(color) : color,
        'line-width': width,
        'line-blur': ?blur,
        'line-opacity': ?opacity,
      },
    });
  }

  fill(
    'residential',
    'landuse',
    Tone.residential,
    filter: [
      'in',
      'class',
      'residential',
      'suburb',
      'neighbourhood',
      'quarter',
    ],
  );
  fill(
    'commercial',
    'landuse',
    Tone.commercial,
    minZoom: 10,
    filter: ['in', 'class', 'commercial', 'retail', 'industrial'],
  );
  fill(
    'school',
    'landuse',
    Tone.school,
    minZoom: 10,
    filter: ['in', 'class', 'school', 'university', 'college', 'kindergarten'],
  );
  fill(
    'hospital',
    'landuse',
    Tone.hospital,
    minZoom: 10,
    filter: ['==', 'class', 'hospital'],
  );
  fill('sand', 'landcover', Tone.sand, filter: ['==', 'class', 'sand']);
  fill('cemetery', 'landuse', Tone.grass, filter: ['==', 'class', 'cemetery']);
  fill(
    'grass',
    'landcover',
    Tone.grass,
    filter: ['in', 'class', 'grass', 'wetland'],
  );
  fill('park', 'park', Tone.park);
  fill('wood', 'landcover', Tone.wood, filter: ['==', 'class', 'wood']);
  fill(
    'pitch',
    'landuse',
    Tone.pitch,
    minZoom: 12,
    filter: ['in', 'class', 'pitch', 'stadium', 'playground', 'track'],
  );
  layers.add({
    'id': 'ice',
    'type': 'fill',
    'source': 'openmaptiles',
    'source-layer': 'landcover',
    'filter': ['==', 'class', 'ice'],
    'paint': {
      'fill-color': night
          ? _blend(palette.background, _moonlit, 0.42)
          : _blend(palette.background, _snow, 0.75),
    },
  });
  if (hills != null) {
    layers.add({
      'id': 'hills',
      'type': 'hillshade',
      'source': 'heights',
      'paint': {
        'hillshade-illumination-anchor': 'map',
        'hillshade-illumination-direction': 300,
        'hillshade-exaggeration': 0.55,
        'hillshade-shadow-color': night ? '#0b0d11' : '#56606f',
        'hillshade-highlight-color': night ? '#8b98a9' : '#ffffff',
        'hillshade-accent-color': night ? '#12151a' : '#747d86',
      },
    });
  }
  fill('water', 'water', Tone.water);
  line(
    'waterway',
    'waterway',
    Tone.water,
    _stops([8, 12, 15, 20], [0.5, 1.2, 3, 10]),
    filter: ['!=', 'brunnel', 'tunnel'],
  );
  fill(
    'aeroway',
    'aeroway',
    Tone.aeroway,
    minZoom: 10,
    filter: [
      'all',
      _isArea,
      ['in', 'class', 'runway', 'taxiway', 'apron'],
    ],
  );
  line(
    'runway',
    'aeroway',
    Tone.road,
    _stops([10, 13, 17], [1.5, 8, 60]),
    minZoom: 10,
    filter: ['==', 'class', 'runway'],
  );
  line(
    'taxiway',
    'aeroway',
    Tone.road,
    _stops([11, 14, 17], [0.6, 2.4, 14]),
    minZoom: 11,
    filter: ['==', 'class', 'taxiway'],
  );
  fill(
    'pedestrian',
    'transportation',
    Tone.pedestrian,
    filter: [
      'all',
      _isArea,
      ['==', 'class', 'path'],
    ],
  );
  fill(
    'building',
    'building',
    Tone.building,
    minZoom: 13,
    opacity: [
      'interpolate',
      ['linear'],
      ['zoom'],
      13,
      0,
      13.8,
      1,
    ],
    edge: _blend(
      palette.building,
      Color(tones[night ? Tone.labelPrimary : Tone.labelRoad]),
      night ? 0.2 : 0.28,
    ),
  );

  const ramp = ['==', 'ramp', 1];
  const notRamp = ['!=', 'ramp', 1];
  final roads = <(String, Object, Object, double?, int casing, int inner)>[
    (
      'service',
      ['in', 'class', 'service', 'track'],
      _service,
      13.5,
      Tone.casing,
      Tone.road,
    ),
    ('minor', ['==', 'class', 'minor'], _minor, 11, Tone.casing, Tone.road),
    (
      'secondary',
      ['in', 'class', 'secondary', 'tertiary'],
      _secondary,
      null,
      Tone.casing,
      Tone.roadMajor,
    ),
    (
      'primary',
      [
        'any',
        ['==', 'class', 'primary'],
        [
          'all',
          ['in', 'class', 'motorway', 'trunk'],
          ramp,
        ],
      ],
      _primary,
      null,
      Tone.casing,
      Tone.roadMajor,
    ),
    (
      'trunk',
      [
        'all',
        ['==', 'class', 'trunk'],
        notRamp,
      ],
      _trunk,
      null,
      Tone.trunkCasing,
      Tone.trunk,
    ),
    (
      'motorway',
      [
        'all',
        ['==', 'class', 'motorway'],
        notRamp,
      ],
      _trunk,
      null,
      Tone.motorwayCasing,
      Tone.motorway,
    ),
  ];
  const bridge = ['==', 'brunnel', 'bridge'];
  const notBridge = ['!=', 'brunnel', 'bridge'];
  const ground = ['!in', 'brunnel', 'bridge', 'tunnel'];
  final path = ('path', ['==', 'class', 'path'], _path, 13.5);
  final rail = (
    'rail',
    [
      'all',
      ['in', 'class', 'rail', 'transit'],
      ['!=', 'brunnel', 'tunnel'],
    ],
    _rail,
    null,
  );

  // A road underground lies under all others, paler and without edges.
  line(
    'tunnel',
    'transportation',
    [
      'match',
      ['get', 'class'],
      ['motorway', 'trunk'],
      tone(Tone.trunk),
      ['primary', 'secondary', 'tertiary'],
      tone(Tone.roadMajor),
      tone(Tone.road),
    ],
    _tunnel,
    filter: [
      'all',
      ['==', 'brunnel', 'tunnel'],
      ['in', 'class', for (final (classes, _) in _tunnelWidths) ...classes],
    ],
    caps: false,
    opacity: 0.45,
  );

  for (final (suffix, level) in [('', ground), ('-bridge', bridge)]) {
    for (final (id, filter, width, minZoom, casing, _) in roads) {
      // Every line of a highway has a blur, so they all share one shape in the
      // tiles.
      final highway = casing != Tone.casing;
      line(
        '$id$suffix-casing',
        'transportation',
        casing,
        ['+', width, _casingExtra],
        minZoom: math.max(minZoom ?? 0, 8),
        blur: highway ? 0 : null,
        filter: ['all', filter, level],
      );
    }
  }
  for (final (suffix, level) in [('', ground), ('-bridge', bridge)]) {
    line(
      '${path.$1}$suffix',
      'transportation',
      Tone.path,
      path.$3,
      minZoom: path.$4,
      thin: true,
      filter: ['all', path.$2, suffix.isEmpty ? notBridge : level],
    );
    for (final (id, filter, width, minZoom, casing, inner) in roads) {
      line(
        '$id$suffix',
        'transportation',
        // From afar a highway has no edges: by day it takes more of their
        // colour, by night it steps back behind the names.
        casing == Tone.casing
            ? inner
            : [
                'interpolate',
                ['linear'],
                ['zoom'],
                7,
                _blend(
                  Color(tones[inner]),
                  night ? palette.background : Color(tones[casing]),
                  night ? 0.35 : 0.45,
                ),
                9,
                tone(inner),
              ],
        width,
        blur: casing == Tone.casing ? null : 0,
        minZoom: minZoom,
        filter: ['all', filter, level],
      );
    }
    line(
      '${rail.$1}$suffix',
      'transportation',
      Tone.rail,
      rail.$3,
      filter: ['all', rail.$2, level],
    );
  }

  line(
    'boundary-region',
    'boundary',
    Tone.boundary,
    _stops([4, 8, 12], [0.5, 0.9, 1.4]),
    minZoom: 3,
    opacity: [
      'interpolate',
      ['linear'],
      ['zoom'],
      3,
      0,
      5,
      0.6,
    ],
    caps: false,
    filter: [
      'all',
      ['in', 'admin_level', 3, 4],
      ['!=', 'maritime', 1],
    ],
  );
  line(
    'boundary-country',
    'boundary',
    Tone.boundary,
    _stops([2, 6, 12], [0.8, 1.4, 2.4]),
    caps: false,
    filter: [
      'all',
      ['<=', 'admin_level', 2],
      ['!=', 'maritime', 1],
    ],
  );

  final name = ['coalesce', for (final k in nameKeys) _name(k)];
  void label(
    String id,
    String sourceLayer,
    Object filter, {
    required double size,
    Object? sizes,
    required Object color,
    required double minZoom,
    double? maxZoom,
    int weight = 500,
    bool line = false,
    bool italic = false,
    bool uppercase = false,
    double spacing = 0,
    double maxWidth = 9,
    Object? icon,
    Object? iconColor,
    Object? order,
    Object? text,
    Map<String, Object?>? metadata,
  }) {
    layers.add({
      'id': id,
      'type': 'symbol',
      'source': 'openmaptiles',
      'source-layer': sourceLayer,
      'minzoom': minZoom,
      'maxzoom': ?maxZoom,
      'filter': filter,
      'metadata': ?(line
          ? const {SymbolLayer.hiddenByBuildingsKey: true}
          : metadata),
      'layout': {
        'text-field': text ?? name,
        'text-font': [
          '${weight >= 600 ? 'Semibold' : 'Medium'}${italic ? ' Italic' : ''}',
        ],
        'text-size': sizes ?? size,
        'text-max-width': maxWidth,
        'text-letter-spacing': spacing / size,
        'symbol-placement': line ? 'line' : 'point',
        'symbol-sort-key': order ?? _rank,
        if (uppercase) 'text-transform': 'uppercase',
        if (icon != null) ...{
          'icon-image': [
            'coalesce',
            ['image', icon],
            [
              'image',
              ['get', 'subclass'],
            ],
          ],
          'text-variable-anchor': ['top', 'left', 'right', 'bottom'],
          'text-radial-offset': 1.05,
          'text-justify': 'auto',
          'text-optional': true,
          'icon-padding': 0,
        },
      },
      'paint': {
        'text-color': color is int ? tone(color) : color,
        'text-halo-color': tone(Tone.halo),
        'text-halo-width': 1.5,
        if (icon != null) ...{
          'icon-color': iconColor,
          'icon-halo-color': tone(Tone.halo),
          'icon-halo-width': 1.25,
        },
      },
    });
  }

  layers.add({
    'id': 'building-3d',
    'type': 'fill-extrusion',
    'source': 'openmaptiles',
    'source-layer': 'building',
    'minzoom': 14,
    'filter': [
      '!=',
      ['get', 'hide_3d'],
      true,
    ],
    'paint': {
      'fill-extrusion-color': [
        'interpolate',
        ['linear'],
        ['get', 'render_height'],
        for (final (height, color) in _walls(palette.building, night)) ...[
          height,
          color,
        ],
      ],
      'fill-extrusion-height': ['get', 'render_height'],
      'fill-extrusion-base': ['get', 'render_min_height'],
    },
  });

  Object place(Object filter) => [
    'all',
    ['==', r'$type', 'Point'],
    filter,
  ];
  Object road(List<String> classes) => [
    'all',
    ['==', r'$type', 'LineString'],
    ['in', 'class', ...classes],
  ];

  // Names are quieter than the icons they belong to.
  String kind(String hue, {bool icon = false}) => _blend(
    palette.labelSecondary,
    _colour(hue),
    (night ? 0.45 : 0.6) + (icon ? 0.25 : 0),
  );
  final (blue, green, violet, red, orange) = night
      ? ('#7fb2ff', '#6fcf97', '#c9a2ff', '#ff9a94', '#ffb877')
      : ('#2b62c9', '#1f7a43', '#7a3fae', '#c23a36', '#b5561c');
  Object byKind({bool icon = false}) => [
    'match',
    ['get', 'class'],
    ['railway', 'bus', 'aerialway', 'ferry_terminal', 'harbor'],
    kind(blue, icon: icon),
    [
      'park',
      'garden',
      'golf',
      'zoo',
      'cemetery',
      'campsite',
      'pitch',
      'playground',
    ],
    kind(green, icon: icon),
    [
      'attraction',
      'museum',
      'castle',
      'monument',
      'theatre',
      'art_gallery',
      'cinema',
      'music',
      'stadium',
    ],
    kind(violet, icon: icon),
    ['hospital', 'pharmacy', 'doctors'],
    kind(red, icon: icon),
    ['restaurant', 'fast_food', 'cafe', 'bar', 'beer', 'bakery', 'ice_cream'],
    kind(orange, icon: icon),
    tone(Tone.labelSecondary),
  ];
  // Below every name, so a sign takes only the room they leave.
  layers.add({
    'id': 'road-sign',
    'type': 'symbol',
    'source': 'openmaptiles',
    'source-layer': 'transportation_name',
    'minzoom': 7,
    'filter': [
      'all',
      ['has', 'ref'],
      [
        '<=',
        ['get', 'ref_length'],
        6,
      ],
      [
        'step',
        ['zoom'],
        _is('class', const ['motorway']),
        8,
        _is('class', const ['motorway', 'trunk']),
        11,
        _is('class', const ['motorway', 'trunk', 'primary']),
      ],
    ],
    'layout': {
      'symbol-placement': 'line',
      // Often enough to find room between names; one number is kept from
      // itself on the screen besides.
      'symbol-spacing': 100,
      'symbol-sort-key': [
        'match',
        ['get', 'class'],
        'motorway',
        0,
        'trunk',
        1,
        2,
      ],
      'text-field': ['get', 'ref'],
      'text-font': ['Semibold'],
      'text-size': 11,
      'text-rotation-alignment': 'viewport',
      'text-pitch-alignment': 'viewport',
      'icon-image': SignShapes.road,
      'icon-rotation-alignment': 'viewport',
      'icon-pitch-alignment': 'viewport',
      'icon-text-fit': 'both',
      'icon-text-fit-padding': [0, 4, 0, 4],
      'icon-padding': 3,
    },
    'paint': {
      'text-color': _sign(night ? _nightSigns(tones) : _daySigns(tones), 0),
      'icon-color': _sign(night ? _nightSigns(tones) : _daySigns(tones), 1),
      'icon-halo-color': _sign(
        night ? _nightSigns(tones) : _daySigns(tones),
        2,
      ),
      'icon-halo-width': 1,
    },
  });
  label(
    'poi',
    'poi',
    [
      'all',
      [
        '==',
        ['geometry-type'],
        'Point',
      ],
      [
        'step',
        ['zoom'],
        [
          'all',
          _sights,
          ['<=', _rank, 6],
        ],
        15.5,
        [
          'all',
          _sights,
          ['<=', _rank, 14],
        ],
        16.2,
        [
          'any',
          _sights,
          [
            'all',
            _everyday,
            ['<=', _rank, 14],
          ],
        ],
        17,
        ['any', _sights, _everyday],
        18,
        true,
      ],
    ],
    size: 11.5,
    color: byKind(),
    iconColor: byKind(icon: true),
    minZoom: 14.5,
    maxWidth: 8,
    icon: ['get', 'class'],
    order: [
      'case',
      _sights,
      _rank,
      ['+', _rank, 100],
    ],
  );
  label(
    'airport',
    'aerodrome_label',
    [
      'all',
      ['has', 'iata'],
      ['has', 'icao'],
      [
        'step',
        ['zoom'],
        [
          '==',
          ['get', 'class'],
          'international',
        ],
        10.5,
        true,
      ],
    ],
    size: 12,
    color: kind(blue),
    icon: 'airport',
    iconColor: kind(blue, icon: true),
    minZoom: 9,
    maxZoom: 15.5,
  );
  label(
    'park-name',
    'park',
    [
      'all',
      ['==', r'$type', 'Point'],
      ['==', 'rank', 1],
    ],
    size: 11.5,
    color: kind(night ? '#6fcf97' : '#1f7a43'),
    minZoom: 8,
    maxZoom: 14.5,
  );
  label(
    'road-minor',
    'transportation_name',
    road(['minor', 'service', 'track']),
    size: 12,
    color: Tone.labelRoad,
    minZoom: 13.2,
    line: true,
  );
  label(
    'road-secondary',
    'transportation_name',
    road(['secondary', 'tertiary']),
    size: 13,
    color: Tone.labelRoad,
    minZoom: 11.5,
    line: true,
  );
  label(
    'road-primary',
    'transportation_name',
    road(['primary']),
    size: 13,
    color: Tone.labelRoad,
    minZoom: 11.5,
    line: true,
  );
  label(
    'road-highway',
    'transportation_name',
    road(['motorway', 'trunk']),
    size: 13,
    color: Tone.labelRoad,
    minZoom: 11.5,
    line: true,
  );
  label(
    'neighbourhood',
    'place',
    place(['==', 'class', 'neighbourhood']),
    size: 11.5,
    color: Tone.labelSecondary,
    minZoom: 12.5,
    maxZoom: 17,
    spacing: 0.2,
  );
  label(
    'sea',
    'water_name',
    [
      'all',
      ['==', r'$type', 'Point'],
      ['in', 'class', 'ocean', 'sea'],
    ],
    size: 12,
    sizes: _stops([1, 6], [10.5, 14]),
    color: Tone.labelWater,
    minZoom: 1.2,
    maxZoom: 9,
    maxWidth: 6,
    // A sea many countries share is locally named in all their languages at
    // once.
    text: [
      'coalesce',
      for (final key in nameKeys)
        if (key != 'name')
          _name(key)
        else
          [
            'case',
            [
              'in',
              '/',
              ['get', key],
            ],
            [
              'coalesce',
              ['get', 'name:en'],
              ['get', key],
            ],
            ['get', key],
          ],
    ],
    metadata: const {SymbolLayer.ownNamesKey: true},
    italic: true,
    spacing: 0.8,
  );
  label(
    'water-name',
    'water_name',
    [
      'all',
      ['==', r'$type', 'Point'],
      ['!in', 'class', 'ocean', 'sea'],
    ],
    size: 11.5,
    color: Tone.labelWater,
    minZoom: 8,
    italic: true,
    spacing: 0.3,
  );
  label(
    'water-name-line',
    'water_name',
    ['==', r'$type', 'LineString'],
    size: 12,
    color: Tone.labelWater,
    minZoom: 8,
    italic: true,
    line: true,
    spacing: 0.6,
  );
  label(
    'river',
    'waterway',
    [
      'all',
      ['==', 'class', 'river'],
      ['!=', 'brunnel', 'tunnel'],
    ],
    size: 12,
    color: Tone.labelWater,
    minZoom: 11.5,
    italic: true,
    line: true,
    spacing: 0.6,
  );
  label(
    'suburb',
    'place',
    place(['in', 'class', 'suburb', 'quarter']),
    size: 11.5,
    color: Tone.labelSecondary,
    minZoom: 10.5,
    maxZoom: 15.5,
    spacing: 0.4,
  );
  label(
    'village',
    'place',
    place(['in', 'class', 'village', 'hamlet', 'isolated_dwelling']),
    size: 12,
    sizes: _stops([9, 15], [11, 14]),
    color: Tone.labelPrimary,
    minZoom: 9,
    maxZoom: 15.5,
  );
  label(
    'town',
    'place',
    place(['==', 'class', 'town']),
    size: 12.5,
    sizes: _bySize(
      const [
        (6, [12, 11, 11]),
        (10, [14, 13, 12]),
        (14, [18, 16.5, 15]),
      ],
      const [9, 13],
    ),
    color: Tone.labelPrimary,
    minZoom: 6,
    maxZoom: 14.5,
  );
  label(
    'state',
    'place',
    place(['in', 'class', 'state', 'province']),
    size: 11,
    weight: 600,
    color: Tone.labelSecondary,
    minZoom: 4.5,
    maxZoom: 8.5,
    uppercase: true,
    spacing: 1.2,
  );
  label(
    'city',
    'place',
    place([
      'all',
      ['==', 'class', 'city'],
      ['!=', 'capital', 2],
    ]),
    size: 14,
    sizes: _citySizes,
    color: Tone.labelPrimary,
    minZoom: 3,
    maxZoom: 14.2,
  );
  label(
    'capital',
    'place',
    place([
      'all',
      ['==', 'class', 'city'],
      ['==', 'capital', 2],
    ]),
    size: 14,
    sizes: _citySizes,
    weight: 600,
    color: Tone.labelPrimary,
    minZoom: 3,
    maxZoom: 14.2,
  );
  label(
    'country',
    'place',
    place(['==', 'class', 'country']),
    size: 13,
    sizes: _bySize(
      const [
        (1, [12, 10.5, 10]),
        (4, [16, 13.5, 11]),
        (7, [23, 18, 13]),
      ],
      const [2, 4],
    ),
    weight: 600,
    color: _blend(palette.labelSecondary, palette.labelPrimary, 0.4),
    spacing: 0.7,
    minZoom: 1,
    maxZoom: 7,
    maxWidth: 7,
  );

  return {
    'version': 8,
    'metadata': {MapLook.key: night ? _night : _day},
    'projection': {
      'type': [
        'interpolate',
        ['linear'],
        ['zoom'],
        5,
        'vertical-perspective',
        6.5,
        'mercator',
      ],
    },
    'light': {
      'anchor': 'map',
      'position': [1, night ? 140 : 222, night ? 42 : 52],
      'intensity': 0.45,
      'color': night ? '#d5deee' : '#fff8ec',
    },
    'sky': night
        ? {
            'sky-color': '#0b0e13',
            'horizon-color': _fromSpace('#46505d'),
            'fog-color': '#273242',
            'sky-horizon-blend': 0.45,
            'horizon-fog-blend': 0.6,
            'fog-ground-blend': 0.4,
            'atmosphere-blend': _air,
          }
        : {
            'sky-color': _fromSpace('#4f9fe8'),
            'horizon-color': _fromSpace('#fbf3e6', halfway: '#9fc1e2'),
            'fog-color': '#e6ecf1',
            'sky-horizon-blend': 0.42,
            'horizon-fog-blend': 0.6,
            'fog-ground-blend': 0.4,
            'atmosphere-blend': _air,
          },
    'sprite': builtInSigns,
    'sources': {
      'openmaptiles': {'type': 'vector', 'url': tileJsonUrl},
      if (hills != null) 'heights': hills.source,
    },
    if (hills != null && hills.raised)
      'terrain': {
        'source': 'heights',
        'exaggeration': hills.exaggeration ?? 1.25,
      },
    'layers': layers,
  };
}

/// The colour of buildings standing up by how tall they are, for the
/// palette's colour of [building]s lying flat. The walls stand in the light
/// of day or night, so they are brighter than the flat colour, by night far
/// more. The package's own palettes have walls of paper, blue in moonlight.
List<(int, String)> _walls(Color building, bool night) {
  const day = [
    (0, [243, 242, 239]),
    (60, [240, 240, 239]),
    (200, [233, 239, 245]),
  ];
  // By night the low ones stay near the ground and the tall ones stand out.
  const moonlight = [
    (0, [176, 190, 212]),
    (60, [204, 217, 236]),
    (200, [232, 242, 255]),
  ];
  final paper = night ? moonlight : day;
  final own = night ? VmapPalette.dark.building : VmapPalette.light.building;
  double lit(double part) => night
      ? 244 * math.sqrt(part / VmapPalette.dark.building.b)
      : 244 * part / VmapPalette.light.building.r;
  var low = [lit(building.r), lit(building.g), lit(building.b)];
  final most = low.reduce(math.max);
  if (most > 255) low = [for (final part in low) part * 255 / most];
  return [
    for (final (height, wall) in paper)
      (
        height,
        _hex([
          for (final (i, part) in wall.indexed)
            building == own ? part : low[i] * part / paper.first.$2[i],
        ]),
      ),
  ];
}

/// Text, plate and rim of the signs of motorways, trunk roads and the rest. A
/// plate in its road's own colour would be lost on the road, so motorways have
/// a dark one and the others a pale one with a dark rim.
List<List<String>> _daySigns(List<int> tones) {
  final ink = Color(tones[Tone.labelPrimary]);
  String deep(int casing, double share) =>
      _blend(Color(tones[casing]), ink, share);
  final pale = _blend(Color(tones[Tone.halo]), ink, 0);
  return [
    [
      pale,
      _blend(Color(tones[Tone.motorway]), const Color(0xFF000000), 0.48),
      pale,
    ],
    [deep(Tone.trunkCasing, 0.75), pale, deep(Tone.trunkCasing, 0.4)],
    [deep(Tone.casing, 0.75), pale, deep(Tone.casing, 0.45)],
  ];
}

List<List<String>> _nightSigns(List<int> tones) => [
  for (final road in [Tone.motorway, Tone.trunk, Tone.roadMajor])
    [
      _blend(Color(tones[road]), Color(tones[Tone.labelPrimary]), 0.45),
      _blend(Color(tones[Tone.halo]), Color(tones[road]), 0.16),
      _blend(Color(tones[Tone.halo]), Color(tones[road]), 0.75),
    ],
];

Object _sign(List<List<String>> signs, int part) => [
  'match',
  ['get', 'class'],
  'motorway',
  signs[0][part],
  'trunk',
  signs[1][part],
  signs[2][part],
];

/// Fill layers fill lines too, closed as rings, and these sources hold both.
const _isArea = ['==', r'$type', 'Polygon'];

const _snow = Color(0xFFF4FAFF);
const _moonlit = Color(0xFF6F8CAB);

/// [from] with [share] of [to] in it.
String _blend(Color from, Color to, double share) {
  final mixed = Color.lerp(from, to, share)!;
  return _hex([mixed.r * 255, mixed.g * 255, mixed.b * 255]);
}

String _hex(List<num> parts) => [
  '#',
  for (final part in parts)
    part.round().clamp(0, 255).toRadixString(16).padLeft(2, '0'),
].join();

const _air = [
  'interpolate',
  ['linear'],
  ['zoom'],
  5,
  0.8,
  8,
  0,
];

List<Object> _fromSpace(String color, {String? halfway}) => [
  'interpolate',
  ['linear'],
  ['zoom'],
  5,
  '#070d20',
  if (halfway != null) ...[6, halfway],
  7,
  color,
];

const _day = <String, Object?>{
  'sun': [0.92, 0.88, 0.81],
  'sky': [0.36, 0.385, 0.43],
  'bounce': [0.38, 0.38, 0.39],
  'tint': [1, 1, 1],
  'shade': '#1c2a4a',
  'window': [0, 0, 0],
  'shadow': 0.52,
  'occlusion': 0.5,
  'windows': 0,
  'haze': 1,
  'haze-from': 1.5,
  'haze-to': 4.2,
  'thin-rim': true,
  'buildings': 'building-3d',
  'building-zooms': [14.2, 15.2],
  'building-pitches': [12, 35],
  'hill-pitches': [8, 30],
};

const _night = <String, Object?>{
  'sun': [0.076, 0.094, 0.122],
  'sky': [0.026, 0.034, 0.047],
  'bounce': [0.014, 0.019, 0.028],
  'tint': [0.30, 0.36, 0.44],
  'shade': '#090b0f',
  'window': [0.80, 0.62, 0.40],
  'shadow': 0.42,
  'occlusion': 0.35,
  'windows': 0.075,
  'haze': 1,
  'haze-from': 1.3,
  'haze-to': 4.6,
  'thin-rim': true,
  'buildings': 'building-3d',
  'building-zooms': [14.2, 15.2],
  'building-pitches': [12, 35],
  'hill-pitches': [8, 30],
};

Color _colour(String hex) =>
    Color(0xFF000000 | int.parse(hex.substring(1), radix: 16));

/// The name under [key]. Tiles tag Kurdish as `name:ku` in either script, so
/// that in the Arabic one, which Sorani is read in, is told by its first
/// letter.
Object _name(String key) => key != 'name:ku-Arab'
    ? ['get', key]
    : [
        'case',
        [
          '>=',
          [
            'to-string',
            ['get', 'name:ku'],
          ],
          '\u0600',
        ],
        ['get', 'name:ku'],
        ['get', key],
      ];

const _rank = [
  'coalesce',
  ['get', 'rank'],
  50,
];

Object _is(String property, List<String> names) => [
  'match',
  ['get', property],
  names,
  true,
  false,
];

/// The places people look for or find their way by.
final _sights = [
  'any',
  _is('subclass', const [
    'station',
    'subway',
    'halt',
    'light_rail',
    'bus_station',
    'ferry_terminal',
    'attraction',
    'museum',
    'gallery',
    'castle',
    'monument',
    'theatre',
    'zoo',
    'stadium',
    'park',
    'golf_course',
    'university',
    'hospital',
    'townhall',
    'public_building',
  ]),
];

/// Everything else worth a name before the map is close enough for all.
final _everyday = [
  '!',
  [
    'any',
    _is('class', const [
      'atm',
      'bicycle_parking',
      'bollard',
      'bus',
      'dentist',
      'doctors',
      'entrance',
      'gate',
      'information',
      'motorcycle_parking',
      'office',
      'parking',
      'recycling',
      'telephone',
      'toilets',
      'waste_basket',
    ]),
    _is('subclass', const [
      'artwork',
      'clinic',
      'massage',
      'nursing_home',
      'parcel_locker',
      'post_box',
    ]),
  ],
];

/// Text sizes at zooms, each for the places up to the first of [ranks],
/// those up to the next, and the rest.
List<Object> _bySize(List<(num, List<num>)> stops, List<num> ranks) => [
  'interpolate',
  ['linear'],
  ['zoom'],
  for (final (zoom, sizes) in stops) ...[
    zoom,
    [
      'case',
      for (final (i, rank) in ranks.indexed) ...[
        ['<=', _rank, rank],
        sizes[i],
      ],
      sizes.last,
    ],
  ],
];

final _citySizes = _bySize(
  const [
    (3, [13, 12, 11, 11]),
    (6, [17, 15, 13.5, 12]),
    (10, [23, 20, 17, 14]),
    (14, [28, 25, 22, 18]),
  ],
  const [2, 4, 8],
);

/// A width that grows evenly through a pinch: geometric between stops.
List<Object> _stops(List<num> zooms, List<num> values) => [
  'interpolate',
  ['geometric'],
  ['zoom'],
  for (var i = 0; i < zooms.length; i++) ...[zooms[i], values[i]],
];

final _trunk = _stops(
  [5, 9, 12, 14, 16, 18, 20],
  [0.9, 1.8, 3.2, 6, 9.5, 17, 32],
);
final _primary = _stops(
  [7, 10, 12, 14, 16, 18, 20],
  [0.7, 1.3, 2.6, 5, 8.5, 16, 30],
);
final _secondary = _stops(
  [9, 11, 13, 14, 16, 18, 20],
  [0.6, 1.1, 2.4, 4, 7.5, 15, 28],
);
final _minor = _stops([11, 13, 14, 16, 18, 20], [0.4, 1.0, 2.2, 6, 13, 26]);
final _service = _stops([12, 14, 16, 18, 20], [0.3, 1.0, 3.2, 7, 14]);
const _tunnelWidths = [
  (['motorway', 'trunk'], [0.9, 1.8, 3.2, 6.0, 9.5, 17.0, 32.0]),
  (['primary'], [0.6, 1.1, 2.6, 5.0, 8.5, 16.0, 30.0]),
  (['secondary', 'tertiary'], [0.3, 0.6, 1.8, 4.0, 7.5, 15.0, 28.0]),
  (['minor'], [0.1, 0.2, 0.7, 2.2, 6.0, 13.0, 26.0]),
];
final List<Object> _tunnel = [
  'interpolate',
  ['geometric'],
  ['zoom'],
  for (final (i, zoom) in const [5, 9, 12, 14, 16, 18, 20].indexed) ...[
    zoom,
    [
      'match',
      ['get', 'class'],
      for (final (classes, widths) in _tunnelWidths) ...[classes, widths[i]],
      0.1,
    ],
  ],
];
final _path = _stops([13, 15, 17, 20], [0.5, 1.0, 2.2, 6]);
final _rail = _stops([8, 13, 16, 20], [0.4, 0.9, 1.8, 4]);
final _casingExtra = _stops([6, 12, 15, 18], [1.0, 1.6, 2.2, 3.2]);
