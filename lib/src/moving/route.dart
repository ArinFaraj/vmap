import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart' show LatLng;

import '../camera/mercator.dart';
import '../camera/view.dart';
import '../gpu/gpu_shim/gpu.dart' as gpu;
import '../render/custom_layer.dart';
import '../terrain/terrain.dart' show earthCircumference;
import 'ground_block.dart';
import 'map_layer.dart';
import 'places.dart';
import 'route_line.dart';

/// How a [VmapRoute] looks. Widths are in logical pixels.
@immutable
class VmapRouteLook {
  const VmapRouteLook({
    this.color = const ui.Color(0xFF2B7CF6),
    this.width = 7,
    this.borderColor = const ui.Color(0xFF1450B4),
    this.borderWidth = 1.5,
    this.passedColor = const ui.Color(0xFF9DB2CC),
    this.passedBorderColor = const ui.Color(0xFF7F95B1),
    this.behindBuildings = 0.35,
  });

  /// The line still ahead, and its width without its border.
  final ui.Color color;
  final double width;

  /// The border on either side of the line, and how wide it is on each.
  final ui.Color borderColor;
  final double borderWidth;

  /// The part up to [VmapRoute.progress] and its border. With both
  /// transparent the route begins, round, where the progress is.
  final ui.Color passedColor, passedBorderColor;

  /// How opaque the route is where a building hides it: 0 leaves it hidden.
  final double behindBuildings;

  @override
  bool operator ==(Object other) =>
      other is VmapRouteLook &&
      other.color == color &&
      other.width == width &&
      other.borderColor == borderColor &&
      other.borderWidth == borderWidth &&
      other.passedColor == passedColor &&
      other.passedBorderColor == passedBorderColor &&
      other.behindBuildings == behindBuildings;

  @override
  int get hashCode => Object.hash(
    color,
    width,
    borderColor,
    borderWidth,
    passedColor,
    passedBorderColor,
    behindBuildings,
  );
}

/// Part of a [VmapRoute] in a colour of its own, as slow traffic has.
@immutable
class VmapRoutePart {
  const VmapRoutePart(this.from, this.to, this.color);

  /// Where it begins and ends, in metres along the route.
  final double from, to;

  /// Its colour, as opaque as the route's.
  final ui.Color color;
}

/// A route over the map's roads and under its labels, with the part already
/// passed in another colour or gone, and showing through the buildings before
/// it.
///
/// Its points go to the GPU once, whatever the zoom, and no tile holds any of
/// it: [progress] then costs one small write a frame.
///
/// Make one and keep it, and give it to the map with its other custom layers.
/// The canvas renderer does not draw it.
class VmapRoute extends MapLayer implements LaidLayer {
  /// A route through [path], under the style layer [before] when it is given.
  /// One under a layer of the style is under its buildings too, and does not
  /// show through them.
  VmapRoute({
    List<LatLng> path = const [],
    List<VmapRoutePart> parts = const [],
    this._look = const VmapRouteLook(),
    super.before,
  }) {
    setPath(path, parts: parts);
  }

  List<LatLng> _path = const [];
  RouteLine _line = RouteLine(const []);
  int _version = 0;

  /// The places the route runs through.
  List<LatLng> get path => _path;

  /// Sets the route's places, with [parts] of it in colours of their own. The
  /// progress stays as many metres along as it was.
  void setPath(List<LatLng> path, {List<VmapRoutePart> parts = const []}) {
    _path = List.unmodifiable(path);
    _line = RouteLine(_path, [
      for (final p in parts) (from: p.from, to: p.to, color: _packed(p.color)),
    ]);
    _letGo();
    _version++;
    changed();
  }

  VmapRouteLook _look;
  VmapRouteLook get look => _look;
  set look(VmapRouteLook value) {
    if (value == _look) return;
    _look = value;
    _version++;
    changed();
  }

  /// The route's length in metres.
  double get length => _line.length;

  double _from = 0, _to = 0, _since = 0, _over = 0, _shown = 0;
  bool _set = true;

  /// How far along what is passed reaches, in metres.
  double get progress => _to;
  set progress(double metres) => moveTo(metres);

  /// Moves [progress] to [metres] along, evenly [over] a while: the time to
  /// the next position, for one that comes every second.
  void moveTo(double metres, {Duration over = Duration.zero}) {
    if (metres == _to && over == Duration.zero && _over == 0) return;
    _from = _shown;
    _to = metres;
    _over = over.inMicroseconds / 1e6;
    if (_over == 0) _shown = metres;
    _set = true;
    changed();
  }

  /// The place [metres] along the route.
  LatLng placeAt(double metres) {
    if (_line.points == 0) throw StateError('the route has no path');
    final (x, y) = _line.worldAt(metres);
    return placeAtWorld(x, y);
  }

  /// Which way the route runs [metres] along, in degrees clockwise from north.
  double headingAt(double metres) => _line.headingAt(metres);

  /// How far along the route its point nearest [place] is, in metres. A route
  /// that passes a place twice is told apart by looking [from] and [to] some
  /// metres along alone, such as around the last progress.
  double nearest(LatLng place, {double from = 0, double? to}) => _line.nearest(
    worldX(place.longitude),
    worldY(place.latitude),
    from.clamp(0, length),
    (to ?? length).clamp(0, length),
  );

  final FrameClock _clock = FrameClock();

  @override
  @internal
  bool get moving => _shown != _to && _seen;
  bool _seen = true;

  void _advance() {
    final now = _clock.read();
    if (_set) {
      _since = now;
      _set = false;
    }
    final t = _over <= 0 ? 1.0 : ((now - _since) / _over).clamp(0.0, 1.0);
    _shown = t >= 1 ? _to : _from + (_to - _from) * t;
  }

  /// The points on the GPU, by the zoom they are enough for.
  final Map<int, _Level> _levels = {};
  static const _whole = 99, _mostLevels = 7, _fewPoints = 512;

  /// The points left out at a zoom are this near the line, in pixels there.
  static const _off = 0.25;

  int _levelFor(double zoom) {
    if (_line.points <= _fewPoints) return _whole;
    final level = (zoom / 2).ceil() * 2;
    final known = _levels[level];
    return known != null && known.records == null ? _whole : level;
  }

  _Level _levelAt(double zoom) {
    final want = _levelFor(zoom);
    if (_levels.remove(want) case final known?) return _levels[want] = known;
    if (want == _whole) return _keep(want, _Level(RouteRecords(_line)));
    final kept = _line.simplified(_off / (512 * math.pow(2, want)));
    if (kept.length > _line.points * 0.7) {
      _keep(want, _Level(null));
      return _levelAt(zoom);
    }
    return _keep(want, _Level(RouteRecords(_line, kept)));
  }

  _Level _keep(int zoom, _Level level) {
    if (_levels.length > _mostLevels) {
      _levels.remove(_levels.keys.first)?.letGo();
    }
    return _levels[zoom] = level;
  }

  void _letGo() {
    for (final level in _levels.values) {
      level.letGo();
    }
    _levels.clear();
  }

  final GroundBlock _block = GroundBlock();

  /// The frame's draws: its uniforms and the runs of segments in view.
  final List<(gpu.BufferView, List<(int, int)>)> _draws = [];
  gpu.DeviceBuffer? _points;
  bool _behind = false;

  void _writeLook(double behind) {
    final look = _look;
    final half = look.width / 2;
    void color(int at, ui.Color c) =>
        _block.own.setAll(at * 4, [c.r * c.a, c.g * c.a, c.b * c.a, c.a]);
    color(0, look.color);
    color(1, look.passedColor);
    color(2, look.borderColor);
    color(3, look.passedBorderColor);
    _block.own
      ..[16] = half
      ..[17] = _bordered ? half + look.borderWidth : 0
      ..[18] = _shown
      ..[19] = behind
      ..[20] = _gone ? 1 : 0;
  }

  bool get _bordered => _look.borderWidth > 0;
  bool get _gone => _look.passedColor.a == 0 && _look.passedBorderColor.a == 0;

  @override
  @internal
  void load() => device.moving.route;

  @override
  @internal
  void prepare(VmapCustomFrame frame) {
    drawn();
    _advance();
    _draws.clear();
    _seen = true;
    // Raised ground wears the route.
    if (_line.points < 2 || frame.terrain != null) return;
    final view = frame.view;
    final level = _levelAt(view.zoom);
    final records = level.records!;
    _points = level.points();
    final behind = frame.behindBuildings(_look.behindBuildings);
    _writeLook(behind);
    _block.write(view, frame.origin, frame.clip, 1 / frame.pixelRatio);
    _behind = frame.buildings && behind > 0;
    void add(int world, List<(int, int)> runs) {
      if (runs.isEmpty) return;
      _block.world(view, world);
      _draws.add((device.host.emplace(_block.bytes), runs));
    }

    if (view.globe != null) {
      add((view.centerX - _line.x[0]).round(), [(0, records.segments)]);
      return;
    }
    final margin = (_look.width + _look.borderWidth) / view.worldSize;
    final ground = groundInView(view).inflate(margin);
    for (final world in worldsOf(ground, records.left, records.right)) {
      add(
        world,
        records.within(
          ground.left - world,
          ground.top,
          ground.right - world,
          ground.bottom,
        ),
      );
    }
    _seen = _draws.isNotEmpty;
  }

  @override
  @internal
  void draw(VmapCustomFrame frame, gpu.RenderPass pass) {
    if (_draws.isEmpty) return;
    pass
      ..setDepthWriteEnable(false)
      ..bindPipeline(device.moving.route);
    _drawPasses(pass, 0);
    if (!_behind) return;
    pass.setDepthCompareOperation(gpu.CompareFunction.greater);
    _drawPasses(pass, 2);
  }

  /// Draws the route's border and then its line, or those that buildings hide
  /// with [first] 2.
  void _drawPasses(gpu.RenderPass pass, int first) {
    for (final (block, runs) in _draws) {
      pass.bindUniform(device.moving.routeFrame, block);
      for (final (from, end) in runs) {
        for (var slot = 0; slot < 4; slot++) {
          pass.bindVertexBuffer(
            gpu.BufferView(
              _points!,
              offsetInBytes: (from + slot) * RouteRecords.bytes,
              lengthInBytes: (end - from) * RouteRecords.bytes,
            ),
            slot: slot + 1,
          );
        }
        for (var part = _bordered ? 0 : 1; part < 2; part++) {
          pass
            ..bindVertexBuffer(device.moving.routeQuad(first + part))
            ..draw(6, instanceCount: end - from);
        }
      }
    }
  }

  @override
  @internal
  int stampOver(ui.Rect ground, double pixel) {
    if (_line.points < 2) return 0;
    final records = _records(ground);
    final (world, runs) = _seenOn(records, ground);
    if (runs.isEmpty) return 0;
    final metres =
        pixel *
        earthCircumference *
        math.cos(latitudeAt(ground.center.dy) * math.pi / 180);
    var stamp = Object.hash(_version, world);
    for (final (from, end) in runs) {
      final low = records.alongAt(from, end: false);
      final high = records.alongAt(end, end: true);
      stamp = Object.hash(
        stamp,
        from,
        (_shown.clamp(low, high) / metres).floor(),
      );
    }
    return stamp;
  }

  /// What a texture of [ground] is drawn from. Its zoom is about that of the
  /// tile, whose 512 pixels are its own.
  RouteRecords _records(ui.Rect ground) =>
      _levelAt(-math.log(ground.width) / math.ln2 + 1).records!;

  /// The world [ground] is seen in, and the runs of segments on it.
  (int, List<(int, int)>) _seenOn(RouteRecords records, ui.Rect ground) {
    final margin =
        (_look.width / 2 + _look.borderWidth + 1) * ground.width / 256;
    final wide = ground.inflate(margin);
    for (final world in worldsOf(wide, records.left, records.right)) {
      final runs = records.within(
        wide.left - world,
        wide.top,
        wide.right - world,
        wide.bottom,
      );
      if (runs.isNotEmpty) return (world, runs);
    }
    return (0, const []);
  }

  @override
  @internal
  void drawOnGround(
    gpu.RenderPass pass,
    MapView view,
    ui.Offset origin,
    Float64List clip,
    ui.Rect ground,
    double pixel,
  ) {
    if (_line.points < 2) return;
    final records = _records(ground);
    final (world, runs) = _seenOn(records, ground);
    if (runs.isEmpty) return;
    _points = _levelAt(-math.log(ground.width) / math.ln2 + 1).points();
    _writeLook(_look.behindBuildings.clamp(0.0, 1.0));
    _block
      ..write(view, origin, clip, pixel, flat: true)
      ..world(view, world);
    _draws
      ..clear()
      ..add((device.host.emplace(_block.bytes), runs));
    pass.bindPipeline(device.moving.route);
    _drawPasses(pass, 0);
    _draws.clear();
  }

  @override
  @internal
  void unload() => _letGo();

  static int _packed(ui.Color c) {
    int byte(double v) => (v * 255).round().clamp(0, 255);
    return byte(c.r) + byte(c.g) * 256 + byte(c.b) * 65536;
  }
}

/// A route's points for one zoom, on the GPU once they are asked for. Without
/// [records] the whole route is as good there.
class _Level {
  _Level(this.records);

  final RouteRecords? records;
  gpu.DeviceBuffer? _buffer;

  gpu.DeviceBuffer points() {
    if (_buffer case final buffer?) return buffer;
    final data = records!.takeData();
    final buffer = gpu.createGeometryBuffers(data.lengthInBytes, 0).vertex;
    gpu.writeGeometryData(buffer, data, destinationOffsetInBytes: 0);
    return _buffer = buffer;
  }

  void letGo() {
    if (_buffer case final buffer?) gpu.releaseGeometryBuffer(buffer);
    _buffer = null;
  }
}
