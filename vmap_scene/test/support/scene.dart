import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:vmap/custom_layer.dart' show VmapCustomLayer;
import 'package:vmap/src/camera/mercator.dart';
import 'package:vmap/src/camera/view.dart';
import 'package:vmap/src/gpu/gpu_buffers.dart';
import 'package:vmap/src/gpu/gpu_map.dart';
import 'package:vmap/src/gpu/gpu_shim/gpu.dart' as gpu;
import 'package:vmap/src/gpu/shader_bundle.dart';
import 'package:vmap/src/render/map_renderer.dart';
import 'package:vmap/src/stats.dart';
import 'package:vmap/src/style/expr.dart';
import 'package:vmap/src/style/style_model.dart';
import 'package:vmap/src/tiles/tile_builder.dart';
import 'package:vmap/src/tiles/tile_id.dart';
import 'package:vmap/src/tiles/tiles.dart';
import 'package:vmap/vmap.dart' show LatLng;
import 'package:vmap_scene/vmap_scene.dart';

import '../../../test/support/mvt_fixture.dart' show polygon, tile;

const _tile = TileId(16, 26214, 26214);

/// The place [x], [y] of 4096 across the tile, whose middle is the camera's.
LatLng placeAt(double x, double y) => LatLng(
  latitudeAt((_tile.y + y / 4096) / (1 << _tile.z)),
  ((_tile.x + x / 4096) / (1 << _tile.z) - 0.5) * 360,
);

/// The metres a unit of the tile is wide.
final double unitMetres =
    40075016.7 / (1 << _tile.z) / 4096 * 0.8090169943749475;

/// A map of one tile with green ground and one block standing on it, drawn
/// with Flutter GPU into a picture.
class Scene {
  Scene({
    this.block = const [1700, 2000, 2400, 2000, 2400, 2100, 1700, 2100],
    this.pitch = 55,
    this.bearing = 0,
    this.zoom = 19,
    this.width = 400,
    this.height = 300,
    bool multisample = false,
    Map<String, Object?>? light,
  }) : sheet = StyleSheet.compile({
         'version': 8,
         'light': ?light,
         'sources': {
           'mine': {
             'type': 'vector',
             'tiles': ['http://127.0.0.1:1/{z}/{x}/{y}'],
           },
         },
         'layers': [
           {
             'id': 'building-3d',
             'type': 'fill-extrusion',
             'source': 'mine',
             'source-layer': 'building',
             'paint': {
               'fill-extrusion-height': 3,
               'fill-extrusion-color': '#b0b4c8',
             },
           },
         ],
       }) {
    _map = GpuMap.withShaders(_shaders, _heap, multisample: multisample)
      ..onFailure = errors.add;
  }

  static late gpu.ShaderLibrary _shaders;

  static Future<void> setUp() async {
    _shaders = (await gpu.loadShaderLibraryAsync(
      'packages/vmap/build/shaderbundles/$platformBundle',
    ))!;
    VmapModelLayer.shaderBundle = 'build/shaderbundles/vmap_scene.shaderbundle';
  }

  final List<int> block;
  final double pitch, bearing, zoom;
  final int width, height;
  final StyleSheet sheet;
  final List<Object> errors = [];
  final GpuHeap _heap = GpuHeap();
  late final GpuMap _map;
  LoadedTile? _loaded;

  void dispose() => _map.dispose();

  Future<ByteData> paint(List<VmapCustomLayer> custom, {String? save}) async {
    final view = MapView(
      centerX: (_tile.x + 0.5) / (1 << _tile.z),
      centerY: (_tile.y + 0.5) / (1 << _tile.z),
      zoom: zoom,
      bearing: bearing,
      width: width.toDouble(),
      height: height.toDouble(),
      pitch: pitch,
    );
    final world = view.worldSize, span = world / (1 << _tile.z);
    final loaded = _loaded ??= LoadedTile(
      _tile,
      TileBuilder(sheet, gpu: true).build(
        tile('building', [
          (polygon, const {}, [block]),
        ]),
        _tile.z,
      ),
      sheet,
    );
    final clock = Stopwatch()..start();
    while (!_map.makeReady(loaded, 1, clock, 1 << 40)) {}
    final frame = RenderFrame(
      view: view,
      origin: ui.Offset(view.centerX * world, view.centerY * world),
      sheet: sheet,
      fallback: const [[]],
      ideal: [
        [TileDraw(loaded, -span / 2, -span / 2, span)],
      ],
      context: EvalContext()..zoom = zoom,
      styleZoom: zoom,
      devicePixelRatio: 1,
      stats: VmapStats(),
      states: const [null],
      labelsVisible: false,
      custom: custom,
    );
    late ui.Image image;
    var still = 0;
    for (var i = 0; i < 4000 && still < 3; i++) {
      while (_heap.completed < _heap.submitted) {
        await Future<void>.delayed(const Duration(milliseconds: 1));
      }
      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder)
        ..drawColor(const ui.Color(0xFFC8D8C0), ui.BlendMode.src);
      final waiting = _map.paint(canvas, frame);
      _map.presentUntil(canvas, sheet.runs.length);
      image = await recorder.endRecording().toImage(width, height);
      still = waiting ? 0 : still + 1;
      if (waiting) await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    if (Platform.environment['PICTURES'] case final folder? when save != null) {
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$folder/$save.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(Uint8List.sublistView(png!));
    }
    return (await image.toByteData())!;
  }
}

/// A file of this package's example.
VmapModel get car => VmapModel.from(
  () => File('example/assets/car.glb').readAsBytes(),
  name: 'car.glb',
);
