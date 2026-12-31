import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show listEquals;

import '../apart.dart';
import '../render/map_renderer.dart';
import '../terrain/terrain.dart' show perMetreAt;
import 'gpu_device.dart';
import 'gpu_shim/gpu.dart' as gpu;
import 'make_texture.dart';
import 'pass_target.dart';
import 'terrain_drape.dart';

/// The picture of the ground that the roofs of `vmap:photo-roofs` show, as the
/// frame's camera sees it: a building finds its own piece where its foot is on
/// the screen. The canvas lays the same tiles on flat ground, which the GPU
/// cannot read back, so they are drawn once more here, in a pass of one sample
/// and no depth, and again only when the camera or a tile changed.
///
/// It reaches farther down than the screen, as far as the feet of what stands
/// into view.
class PhotoGround {
  PhotoGround(this._device, this._drape);

  final GpuDevice _device;
  final Drape _drape;

  PassTarget? _target, _soft;
  int _width = 0, _height = 0;

  /// The most of the screen's pixels it has, to a logical one: at the zooms
  /// buildings stand a photo has no more to show.
  static const _finest = 2.0;

  /// How much taller than the screen it is, for the ground below that.
  static const _taller = 1.25;

  /// How far below the screen it may reach, in half screens from the middle.
  static const _lowest = -2.2;

  /// How many tiles are asked for in a frame, as each is read back.
  static const _atOnce = 6;

  /// photo_building.vert's PhotoInfo.
  final Float32List _info = Float32List(12)..setAll(4, _shades);
  late final ByteData _infoBytes = ByteData.sublistView(_info);

  /// How light the walls that face east, across and west are, and how much of
  /// that is left at the ground.
  static const _shades = [0.92, 0.78, 0.66, 0.82];

  /// How far within the roof's edge a wall looks for its colour, in metres.
  static const _inset = 0.8;

  /// The camera and the tiles it was last drawn from.
  Float64List _drawnBy = Float64List(0);
  List<(RasterPiece, ui.Rect)> _drawn = const [];

  /// The tiles last drawn, with the part of the world each lies on: they stay
  /// under the ones that take their place until the GPU has those.
  List<(RasterPiece, ui.Rect)> _before = const [];

  /// Runs from when the whole view first had its photo.
  final Stopwatch _since = Stopwatch();
  static const _growsMs = 350;

  /// How much of their height the buildings have in this frame, which come up
  /// once their photo is there: 0 for none.
  double grown = 0;

  /// Whether the next frame differs with nothing else changed.
  bool get busy => !isWarm || _missing || (_since.isRunning && grown < 1);
  bool _missing = false;

  int _unused = 0;
  static const _lingers = 60;

  /// How often it was drawn.
  int draws = 0;

  /// Lets go of it once no building stood for a while.
  void rest() {
    _missing = false;
    if (_target == null || ++_unused < _lingers) return;
    forget();
  }

  /// Lets go of all it holds, to be drawn again.
  void forget() {
    _letGo();
    _drawn = const [];
    _before = const [];
    _since
      ..stop()
      ..reset();
    grown = 0;
  }

  void _letGo() {
    final old = [?_target?.texture, ?_soft?.texture];
    _target = _soft = null;
    if (old.isNotEmpty) gpu.forgetFramebuffers(drop: old);
  }

  /// Draws the photo for frame [f], seen through [clip], in commands added to
  /// [buffers].
  @apart
  void draw(List<gpu.CommandBuffer> buffers, RenderFrame f, Float64List clip) {
    _unused = 0;
    final view = f.view, origin = f.origin, pieces = f.photo!;
    final world = view.worldSize;
    ui.Rect onWorld(ui.Rect r) => ui.Rect.fromLTRB(
      (r.left + origin.dx) / world,
      (r.top + origin.dy) / world,
      (r.right + origin.dx) / world,
      (r.bottom + origin.dy) / world,
    );
    final there = <RasterPiece>[], missing = <RasterPiece>[];
    for (final piece in pieces) {
      (_drape.holds(piece) ? there : missing).add(piece);
    }
    _missing = missing.isNotEmpty;
    if (missing.isNotEmpty) {
      _drape.takePictures(missing.take(_atOnce), mips: true);
    }
    final gaps = [for (final piece in missing) onWorld(piece.target)];
    final all = [
      for (final before in _before)
        if (gaps.any(before.$2.overlaps) &&
            !there.any((p) => identical(p.image, before.$1.image)))
          before,
      for (final piece in there) (piece, onWorld(piece.target)),
    ];
    _before = all;
    if (all.isEmpty) {
      // What it holds is of another place.
      _since
        ..stop()
        ..reset();
      grown = 0;
      return;
    }
    if (!_missing) _since.start();
    if (_since.isRunning) {
      final part = (_since.elapsedMilliseconds / _growsMs).clamp(0.0, 1.0);
      grown = part * part * (3 - 2 * part);
    }

    _size(view.width, view.height, f.devicePixelRatio);
    final seen = _frameOf(f, clip);
    final by = Float64List(20)
      ..setAll(0, clip)
      ..[16] = seen.left
      ..[17] = seen.top
      ..[18] = seen.right
      ..[19] = seen.bottom;
    if (listEquals(by, _drawnBy) && _same(all, _drawn)) return;
    _drawnBy = by;
    _drawn = all;
    draws++;

    final hx = seen.width / 2, hy = seen.height / 2;
    final cx = seen.center.dx, cy = seen.center.dy;
    _info
      ..[0] = 0.5 / hx
      ..[1] = -0.5 / hy
      ..[2] = 0.5 - 0.5 * cx / hx
      ..[3] = 0.5 + 0.5 * cy / hy
      ..[8] = _inset * perMetreAt(view);
    final aimed = Float64List.fromList(clip);
    for (var c = 0; c < 16; c += 4) {
      aimed[c] = (clip[c] - cx * clip[c + 3]) / hx;
      aimed[c + 1] = (clip[c + 1] - cy * clip[c + 3]) / hy;
    }
    final commands = gpu.gpuContext.createCommandBuffer();
    buffers.add(commands);
    _drape.drawPieces(_target!.begin(commands), [
      for (final (piece, on) in all)
        (
          image: piece.image,
          source: piece.source,
          target: ui.Rect.fromLTRB(
            on.left * world - origin.dx,
            on.top * world - origin.dy,
            on.right * world - origin.dx,
            on.bottom * world - origin.dy,
          ),
          opacity: piece.opacity,
          filter: piece.filter,
          smooth: piece.smooth,
          meanwhile: null,
          shade: null,
        ),
    ], aimed);
    final soften = gpu.gpuContext.createCommandBuffer();
    buffers.add(soften);
    _soften(_soft!.begin(soften), _target!.texture);
  }

  static final _smooth = gpu.SamplerOptions(
    minFilter: gpu.MinMagFilter.linear,
    magFilter: gpu.MinMagFilter.linear,
  );

  void _soften(gpu.RenderPass pass, gpu.Texture photo) {
    final p = _device.pipelines;
    pass
      ..bindPipeline(p.photoSoft)
      ..setCullMode(gpu.CullMode.none)
      ..setColorBlendEnable(false)
      ..bindVertexBuffer(
        gpu.BufferView(p.screen, offsetInBytes: 0, lengthInBytes: 48),
      )
      ..bindTexture(p.photoSoftFrom, photo, sampler: _smooth)
      ..draw(6);
  }

  /// Whether [a] and [b] are the same tiles at the same places.
  static bool _same(
    List<(RasterPiece, ui.Rect)> a,
    List<(RasterPiece, ui.Rect)> b,
  ) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      final (p, on) = a[i];
      final (q, was) = b[i];
      if (!identical(p.image, q.image) ||
          p.opacity != q.opacity ||
          p.filter != q.filter ||
          p.source != q.source ||
          on != was) {
        return false;
      }
    }
    return true;
  }

  void _size(double width, double height, double dpr) {
    final scale = math.min(dpr, _finest);
    final w = math.max(1, (width * scale).round());
    final h = math.max(1, (height * scale * _taller).round());
    if (_target != null && w == _width && h == _height) return;
    _letGo();
    _width = w;
    _height = h;
    _drawn = const [];
    PassTarget sized(int width, int height) => PassTarget(
      makeTexture(
        gpu.StorageMode.devicePrivate,
        width,
        height,
        format: _device.color,
      ),
    );
    _target = sized(w, h);
    _soft = sized((w / _softer).ceil(), (h / _softer).ceil());
  }

  /// How much smaller the soft photo is.
  static const _softer = 8;

  /// The part of clip space it covers: the screen, and the ground below it
  /// under what stands into view.
  ui.Rect _frameOf(RenderFrame f, Float64List clip) {
    var left = -1.0, right = 1.0, low = -1.0;
    for (final p in f.view.ground(standing: photoTallest)) {
      final x = p.x - f.origin.dx, y = p.y - f.origin.dy;
      final w = clip[3] * x + clip[7] * y + clip[15];
      if (w <= 0) continue;
      final at = (clip[0] * x + clip[4] * y + clip[12]) / w;
      left = math.min(left, at);
      right = math.max(right, at);
      low = math.min(low, (clip[1] * x + clip[5] * y + clip[13]) / w);
    }
    return ui.Rect.fromLTRB(
      math.max(left, -1.3),
      math.max(low, _lowest),
      math.min(right, 1.3),
      1,
    );
  }

  /// Binds the photo and where it is for buildings with photo roofs in [pass].
  void bind(gpu.RenderPass pass) =>
      _bind(pass, _target!.texture, _soft!.texture);

  void _bind(gpu.RenderPass pass, gpu.Texture photo, gpu.Texture soft) {
    final p = _device.pipelines;
    pass
      ..bindTexture(p.photoRoof, photo, sampler: _smooth)
      ..bindTexture(p.photoWall, soft, sampler: _smooth)
      ..bindUniform(p.photoInfo, _device.host.emplace(_infoBytes));
  }

  /// How many of its pipelines are made.
  int _warmed = 0;
  int get warmed => _warmed;
  bool get isWarm => _warmed == 3;

  /// Makes a pipeline a call, ahead of the first building, and draws nothing
  /// with it once, in a texture of a few pixels. Together they could stall a
  /// frame.
  @apart
  void warmUp(List<gpu.CommandBuffer> buffers, {required bool multisample}) {
    if (isWarm) return;
    final commands = gpu.gpuContext.createCommandBuffer();
    buffers.add(commands);
    PassTarget plain() => PassTarget(_device.smallTexture());
    switch (_warmed++) {
      case 0:
        _warmBuildings(commands, multisample: multisample);
      case 1:
        _drape.warmInto(plain().begin(commands));
      default:
        _soften(plain().begin(commands), _device.sprites.blank);
    }
  }

  void _warmBuildings(gpu.CommandBuffer commands, {required bool multisample}) {
    final GpuDevice(pipelines: p, :host, :blocks) = _device;
    final target = _device.smallTarget();
    final pass = target.begin(commands, multisample: multisample)
      ..bindPipeline(p.photoBuildings)
      ..setCullMode(gpu.CullMode.backFace)
      ..setWindingOrder(gpu.WindingOrder.clockwise)
      ..setColorBlendEnable(true)
      ..setColorBlendEquation(overBlend)
      ..setDepthWriteEnable(true)
      ..setDepthCompareOperation(gpu.CompareFunction.lessEqual)
      ..setStencilConfig(gpu.StencilConfig())
      ..bindVertexBuffer(p.nothing)
      ..bindUniform(
        p.photoFrame,
        host.emplace(ByteData(blocks.buildingBytes.lengthInBytes)),
      );
    _bind(pass, _device.sprites.blank, _device.sprites.blank);
    pass.draw(3);
  }
}
