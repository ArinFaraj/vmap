import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/camera/map_camera.dart';
import 'package:vmap/src/canvas/canvas_map.dart';
import 'package:vmap/src/canvas/mesh_painter.dart';
import 'package:vmap/src/render/map_renderer.dart';
import 'package:vmap/src/stats.dart';
import 'package:vmap/src/style/expr.dart';
import 'package:vmap/src/style/style_model.dart';
import 'package:vmap/src/tiles/built_tile.dart';
import 'package:vmap/src/tiles/extrusion.dart';
import 'package:vmap/src/tiles/tile_id.dart';
import 'package:vmap/src/tiles/tiles.dart';

const _side = 200;
const _zoom = 17.0;

final _sheet = _sheetWith();

StyleSheet _sheetWith({double riseOver = 0, double from = 0}) =>
    StyleSheet.compile({
      'version': 8,
      'light': {'intensity': 0, 'vmap:rise-over': riseOver},
      'sources': {
        'map': {
          'type': 'vector',
          'tiles': ['https://example.org/{z}/{x}/{y}'],
        },
      },
      'layers': [
        {
          'id': 'buildings',
          'type': 'fill-extrusion',
          'source': 'map',
          'source-layer': 'building',
          'minzoom': from,
          'paint': {
            'fill-extrusion-color': ['get', 'color'],
            'fill-extrusion-height': ['get', 'height'],
            'fill-extrusion-vertical-gradient': false,
          },
        },
      ],
    });

/// A building of [boxes], left, top, right and bottom in tile units.
void _add(
  ExtrusionBuilder to,
  List<List<double>> boxes,
  double height,
  Rgba color,
) {
  to.add(
    Float64List.fromList([
      for (final [l, t, r, b] in boxes) ...[l, t, r, t, r, b, l, b, l, t],
    ]),
    [for (var i = 0; i < boxes.length; i++) i * 5],
    [for (var i = 0; i < boxes.length; i++) i * 5 + 5],
    height,
    0,
    color,
  );
}

/// How many pixels are red and how many blue in each frame of [cameras].
Future<List<(int, int)>> _play(
  List<BuiltExtrusion> buildings,
  Iterable<VmapCamera> cameras, {
  StyleSheet? sheet,
}) async {
  final used = sheet ?? _sheet;
  final stats = VmapStats(), context = EvalContext();
  final meshes = MeshPainter(FrameBudget(), stats, context)
    ..resize(used.layers.length)
    ..startFrame(used, _zoom, 0, standing: true);
  final map = CanvasMap(meshes);
  addTearDown(map.dispose);
  final tile = LoadedTile(
    const TileId(14, 8192, 8192),
    BuiltTile(const [], const [], buildings),
    used,
  );
  map.makeReady(tile, 1, Stopwatch(), 1 << 40);
  final counts = <(int, int)>[];
  for (final camera in cameras) {
    final view = camera.view(_side.toDouble(), _side.toDouble());
    context.zoom = _zoom;
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    map
      ..paint(
        canvas,
        RenderFrame(
          view: view,
          origin: ui.Offset.zero,
          sheet: used,
          fallback: const [[]],
          ideal: [
            [
              TileDraw(
                tile,
                view.worldSize / 2,
                view.worldSize / 2,
                view.worldSize / (1 << 14),
              ),
            ],
          ],
          context: context,
          styleZoom: _zoom,
          devicePixelRatio: 1,
          stats: stats,
        ),
      )
      ..presentUntil(canvas, used.runs.length);
    final picture = recorder.endRecording();
    final image = await picture.toImage(_side, _side);
    final bytes = (await image.toByteData())!.buffer.asUint8List();
    picture.dispose();
    image.dispose();
    var red = 0, blue = 0;
    for (var i = 0; i < bytes.length; i += 4) {
      if (bytes[i + 3] < 200) continue;
      if (bytes[i] > bytes[i + 2]) red++;
      if (bytes[i + 2] > bytes[i]) blue++;
    }
    counts.add((red, blue));
  }
  return counts;
}

VmapCamera _over(double x, double y, {double bearing = 0}) => cameraAt(
  x: 0.5 + x / tileExtent / (1 << 14),
  y: 0.5 + y / tileExtent / (1 << 14),
  zoom: _zoom,
  pitch: 60,
  bearing: bearing,
);

void main() {
  test('a building stays while its middle leaves the screen', () async {
    final walls = ExtrusionBuilder(_sheet.extrusions.single.bucket);
    _add(
      walls,
      [
        [1800, 1900, 2300, 2100],
        [100, 100, 400, 300],
      ],
      20,
      const Rgba(1, 0, 0, 1),
    );
    final frames = await _play(
      [walls.finish(vertices: false)!],
      [for (var i = 0; i <= 60; i++) _over(2050, 2000 - i * 12.0)],
    );
    expect(frames.first.$1, greaterThan(1000));
    for (var i = 1; i < frames.length; i++) {
      expect(
        (frames[i].$1 - frames[i - 1].$1).abs(),
        lessThan(5000),
        reason: 'frame $i of $frames',
      );
    }
  });

  test(
    'a small building stays in front of a long one merged with others',
    () async {
      final walls = ExtrusionBuilder(_sheet.extrusions.single.bucket);
      _add(
        walls,
        [
          [1000, 1700, 3600, 1800],
          [1000, 2300, 2000, 2400],
          [2600, 2300, 3600, 2400],
        ],
        20,
        const Rgba(1, 0, 0, 1),
      );
      _add(
        walls,
        [
          [2250, 1900, 2300, 1950],
        ],
        8,
        const Rgba(0, 0, 1, 1),
      );
      final frames = await _play(
        [walls.finish(vertices: false)!],
        [
          for (var i = 0; i <= 60; i++)
            _over(2240 + i.toDouble(), 2000, bearing: 10 * math.sin(i / 10)),
        ],
      );
      for (final (red, blue) in frames) {
        expect(red, greaterThan(1000), reason: '$frames');
        expect(blue, greaterThan(20), reason: '$frames');
      }
    },
  );

  test('buildings rise over the zooms their style says', () async {
    final walls = ExtrusionBuilder(_sheet.extrusions.single.bucket);
    _add(
      walls,
      [
        [1800, 1900, 2300, 2100],
      ],
      20,
      const Rgba(1, 0, 0, 1),
    );
    final built = walls.finish(vertices: false)!;
    Future<int> redWith(double riseOver, double from) async => (await _play(
      [built],
      [_over(2050, 2000)],
      sheet: _sheetWith(riseOver: riseOver, from: from),
    )).single.$1;
    final whole = await redWith(0, _zoom);
    final flat = await redWith(1, _zoom);
    final half = await redWith(1, _zoom - 0.5);
    expect(flat, inExclusiveRange(0, whole));
    expect(half, inExclusiveRange(flat, whole));
    expect(await redWith(1, _zoom - 1), whole);
  });
}
