import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:vmap/vmap.dart';

enum Quakes { none, heat, clusters }

Future<Map<String, Object?>>? _quakes;

Future<Map<String, Object?>> loadQuakes() => _quakes ??= rootBundle
    .loadString('assets/earthquakes.geojson')
    .then((text) => jsonDecode(text) as Map<String, Object?>);

VmapData quakeData(Quakes shown, Map<String, Object?> quakes) =>
    switch (shown) {
      Quakes.clusters => VmapData.geoJson(
        'quakes',
        quakes,
        clusters: const VmapClusters(radius: 48),
        layers: const [
          VmapCircleLayer(
            radius: VmapValue(4.5),
            color: VmapValue(Color(0xFFFF6B4A)),
            strokeColor: VmapValue(Color(0xFFFFFFFF)),
            strokeWidth: VmapValue(1.5),
          ),
        ],
      ),
      _ => VmapData.json(
        sources: {
          'quakes-heat': {'type': 'geojson', 'data': quakes},
        },
        layers: const [_heat],
      ),
    };

const _heat = {
  'id': 'quakes-heat',
  'type': 'heatmap',
  'source': 'quakes-heat',
  'paint': {
    'heatmap-weight': [
      'interpolate',
      ['linear'],
      ['get', 'mag'],
      0,
      0,
      6,
      1,
    ],
    'heatmap-intensity': [
      'interpolate',
      ['linear'],
      ['zoom'],
      0,
      0.4,
      9,
      3,
    ],
    'heatmap-color': [
      'interpolate',
      ['linear'],
      ['heatmap-density'],
      0,
      'rgba(255,122,60,0)',
      0.15,
      'rgba(255,122,60,0.45)',
      0.4,
      'rgb(255,92,72)',
      0.7,
      'rgb(255,170,64)',
      1,
      'rgb(255,240,170)',
    ],
    'heatmap-radius': [
      'interpolate',
      ['linear'],
      ['zoom'],
      0,
      4,
      9,
      24,
    ],
    'heatmap-opacity': 0.9,
  },
};
