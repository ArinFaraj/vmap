import 'dart:math' as math;
import 'dart:ui' as ui;

import '../style/style_model.dart' show ExtrusionLayer, LayerBlend, StyleRun;
import 'gpu_map_pass.dart';
import 'gpu_shim/gpu.dart' as gpu;
import 'pass_target.dart';

/// A heatmap run's points added up in [density], to be coloured with the
/// gradient in ramp row [row] at [opacity].
typedef Heat = ({gpu.Texture density, double row, double opacity});

/// A texture a frame draws into and the image the canvas shows it by, or
/// null on the web, where that is a copy.
typedef FrameTexture = ({PassTarget target, ui.Image? image});

/// A pass begun on a frame's texture and the commands it is recorded in.
typedef OpenPass = ({MapPass pass, gpu.CommandBuffer commands});

/// Begins a pass on [target] that draws the frame's tiles, or with
/// [before] the tiles it fades from.
typedef PassOn = OpenPass Function(PassTarget target, {required bool before});

/// The textures of one frame, handed out in the order its images begin.
abstract interface class FrameTextures {
  /// The texture of the frame's first image, the map's.
  FrameTexture get map;

  /// The next texture for an image the canvas shows.
  FrameTexture nextShown();

  /// The next texture for an image a pass of the frame reads.
  PassTarget nextFed();

  /// The next texture for the picture an image fades from, whose pass
  /// stays open as long as the image's own.
  PassTarget nextBefore();
}

/// One image of a frame: its texture, the pass that draws it, and how the
/// canvas lays it down.
class FrameImage {
  FrameImage(FrameTexture texture, OpenPass open)
    : texture = texture.target.texture,
      image = texture.image,
      _open = open;

  final gpu.Texture texture;

  /// What the canvas shows [texture] by: on the web a copy, taken when the
  /// image is first laid down.
  ui.Image? image;
  bool copied = false;

  /// How the canvas mixes the image with what is under it, null to lay it
  /// over, and at what opacity.
  LayerBlend? blend;
  double opacity = 1;

  /// Whether the page was handed this image: shown again, it keeps what it
  /// was handed.
  bool handed = false;

  /// Null once [sent]: a pass and its commands keep all the textures and
  /// buffers they were recorded with.
  OpenPass? _open;
  double _bytes = 0;

  MapPass get pass => _open!.pass;
  gpu.CommandBuffer get commands => _open!.commands;

  /// What the vertices of [pass] hand on, in bytes.
  double get bytes => _open?.pass.bytes ?? _bytes;

  /// Lets go of what only drawing the image took.
  void sent() {
    _bytes = bytes;
    _open = null;
    before.clear();
  }

  /// The commands of the images [pass] reads, which the GPU runs before
  /// [commands].
  final List<gpu.CommandBuffer> before = [];
}

/// The images one frame's layers are drawn into, in the style's order: a
/// new one wherever the canvas draws a background or a raster between the
/// GPU's layers. A layer drawn whole at an opacity is drawn apart and laid
/// over the image below on the GPU.
///
/// While tiles fade in, with a [mix], every image is drawn twice: from
/// the frame's tiles, and beside it from the tiles it fades from, which
/// the image then takes its share of as it ends. Where that is a lot for the
/// GPU only the ground fades, and what stands on it changes at once.
class FrameLayers {
  FrameLayers(
    this._textures, {
    required this._passOn,
    this._mix,
    this.most = double.infinity,
    this.groundOnly = false,
  }) {
    _show(_textures.map);
  }

  final FrameTextures _textures;
  final PassOn _passOn;

  /// How far the frame's tiles have taken over from those before them, or
  /// null when none fade in.
  final double? _mix;

  /// The most bytes an image's vertices should hand on, past which what comes
  /// next goes into another image where [cuts] allows.
  final double most;

  /// Whether only what lies under the buildings fades, as the frame was asked
  /// to or as it turned out.
  bool groundOnly;
  bool _faded = false;

  /// What the vertices of the pictures the images fade from hand on so far.
  double bytesBefore = 0;

  /// How far past [most] a pass may go at worst: to 160 MB of Arm's 180.
  static const _atWorst = 5 / 3;

  /// Whether an image may end between any two layers.
  bool cuts = false;

  /// What the runs queued add to the image, and what the images before it
  /// took.
  double _queued = 0, _taken = 0;

  /// What the vertices of all images drawn so far hand on, in bytes.
  double get bytes => _taken + images.last.bytes;

  /// The most that those of one pass hand on.
  double get mostBytes => math.max(_most, images.last.bytes);
  double _most = 0;

  void _count(MapPass pass) {
    _taken += pass.bytes;
    _most = math.max(_most, pass.bytes);
  }

  /// The picture the image drawn now fades from.
  ({OpenPass open, gpu.Texture texture})? _before;

  void Function(MapPass pass)? _setUp;

  /// The images the canvas lays over each other, in order.
  final List<FrameImage> images = [];

  /// The pass runs are drawn into now.
  MapPass get _pass => images.last.pass;

  /// Where a background or raster run comes between the images: the index
  /// in the style's runs of each part's first vector run and its first
  /// image.
  final List<(int, int)> splits = [];

  List<StyleRun> _below = [];

  /// Sets up the pass drawn into now and every pass after it with [setUp].
  void setUpPasses(void Function(MapPass pass) setUp) {
    _setUp = setUp;
    each(setUp);
  }

  /// Draws [draw] into the image, and into the picture it fades from.
  void each(void Function(MapPass pass) draw) {
    draw(_pass);
    if (_before case final before?) draw(before.open.pass);
  }

  /// Whether a tile in view, or one fading out, has anything of [run]'s
  /// layers to draw.
  bool holds(StyleRun run) =>
      _pass.holds(run) || (_before?.open.pass.holds(run) ?? false);

  /// Whether a tile in view, or one fading out, shows [layer]'s buildings.
  bool showsBuildings(ExtrusionLayer layer) =>
      _pass.showsBuildings(layer) ||
      (_before?.open.pass.showsBuildings(layer) ?? false);

  OpenPass _open(PassTarget target, {bool before = false}) {
    final open = _passOn(target, before: before);
    _setUp?.call(open.pass);
    if (_faded) open.pass.bringIn();
    return open;
  }

  void _show(FrameTexture texture) {
    images.add(FrameImage(texture, _open(texture.target)));
    if (_mix == null || _faded) return;
    final target = _textures.nextBefore();
    _before = (open: _open(target, before: true), texture: target.texture);
  }

  /// Ends the image drawn now: with tiles fading in, it keeps its share
  /// and takes the rest from the picture before them. The frame's last is
  /// ended as the frame is finished.
  void close() {
    flush();
    final before = _before;
    if (before == null) return;
    _before = null;
    bytesBefore += before.open.pass.bytes;
    images.last.before.add(before.open.commands);
    _pass.crossFade(before.texture, _mix!);
  }

  /// Queues [run], or with a [whole] opacity draws it [apart].
  void add(StyleRun run, double? whole) {
    if (whole == null) {
      _addWithin(run);
    } else {
      apart(whole, (into) => into.drawRuns([run]));
    }
  }

  void _addWithin(StyleRun run) {
    if (!cuts) {
      _below.add(run);
      return;
    }
    final all = _pass.bytesOf(run.source, run.first, run.end);
    if (_pass.bytes + _queued + all <= most) {
      _queued += all;
      _below.add(run);
      return;
    }
    var from = run.first;
    for (var at = run.first; at < run.end; at++) {
      final more = _pass.bytesOf(run.source, at, at + 1);
      final held = _pass.bytes + _queued;
      if (held > 0 && held + more > most) {
        if (at > from) _below.add(StyleRun.vector(run.source, from, at));
        flush();
        split();
        from = at;
      }
      _queued += more;
    }
    _below.add(StyleRun.vector(run.source, from, run.end));
  }

  /// Lays the depth of raised ground in a pass, which hides what stands behind
  /// it, or null where the ground hides nothing.
  void Function(MapPass pass)? ground;

  /// Draws [layer]'s buildings at [opacity], in an image of their own where
  /// they would take this one past [most]. Those that come in, [shown] of
  /// them, or show through, are drawn twice. Where that is more than [most]
  /// they are drawn once instead: apart, and laid over the image as much as
  /// they show, with their depth where they share it with what stands beside
  /// them, as [alone] says they do not. Without [parts] they are at once
  /// wholly there. As that shows, it waits until they come near what a GPU can
  /// hold, with all else that has to share their image.
  void buildings(
    ExtrusionLayer layer,
    double opacity, {
    double shown = 1,
    bool alone = false,
    bool parts = false,
  }) {
    if (opacity <= 0) return;
    // A spotlight's light is laid over the image behind the buildings, so it
    // needs their depth there. The buildings of layers after it cover it.
    final beam = _pass.beams && !_beamed;
    if (beam) {
      alone = false;
      _beamed = true;
    }
    final once = _pass.bytesOfBuildings(layer);
    var again = _pass.bytesAgain(layer, opacity, whole: false);
    if (_before?.open.pass case final before?) {
      flush();
      final both = before.bytes + before.bytesOfBuildings(layer);
      groundOnly |= bytes + bytesBefore + once + again + both > most;
      if (groundOnly) {
        close();
        _faded = true;
        _pass.bringIn();
        again = _pass.bytesAgain(layer, opacity, whole: false);
      }
    }
    final canOnce = !_pass.drawsTwice(layer, 1, whole: true);
    final beside = cuts ? 0 : _pass.bytes + _queued;
    final here = alone && ground == null ? 0 : beside;
    final heavy =
        canOnce && here + once + again > (parts ? most : most * _atWorst);
    if (heavy &&
        parts &&
        (opacity * shown < 1 ||
            beside > 0 ||
            once > most && _pass.buildingParts(layer, most).length > 1)) {
      _inParts(layer, opacity * shown, alone: alone, beam: beam);
      return;
    }
    final more = heavy && opacity == 1 ? 0 : again;
    if (cuts &&
        _pass.bytes + _queued > 0 &&
        _pass.bytes + _queued + once + more > most) {
      split();
    }
    within(opacity, (into) {
      into.drawBuildings(layer, opacity: opacity, whole: heavy);
      if (beam) into.layBeam();
    });
  }

  /// Whether the spotlight's light is on the ground.
  bool _beamed = false;

  /// Draws [layer]'s buildings once, apart, in as many passes as keep each
  /// under [most], and lays them over the image at [opacity]. The farthest
  /// come first, and each pass draws over what the one before it drew. Where
  /// they are not [alone] their depth is laid in the image too, which costs a
  /// fifth of drawing them and hides what the ground does without laying it
  /// in each part.
  void _inParts(
    ExtrusionLayer layer,
    double opacity, {
    required bool alone,
    required bool beam,
  }) {
    flush();
    if (opacity <= 0) return;
    void lay(MapPass onto, {required bool before}) {
      final under = alone ? _groundBytes(onto) : 0;
      final targets = <PassTarget>[];
      PassTarget? last;
      for (final part in onto.buildingParts(layer, most - under)) {
        final PassTarget next;
        if (targets.length < 2) {
          targets.add(next = _textures.nextFed());
        } else {
          next = identical(last, targets[0]) ? targets[1] : targets[0];
        }
        final open = _open(next, before: before);
        if (last != null) open.pass.composite(last.texture, 1);
        if (alone) ground?.call(open.pass);
        open.pass
          ..only = part
          ..drawBuildings(layer, whole: true)
          ..only = null;
        _count(open.pass);
        images.last.before.add(open.commands);
        last = next;
      }
      if (last == null) return;
      if (alone) {
        onto.composite(last.texture, opacity);
      } else {
        onto.compositeBuildings(last.texture, layer, opacity);
        if (beam) onto.layBeam();
      }
    }

    lay(_pass, before: false);
    if (_before case final before?) lay(before.open.pass, before: true);
  }

  double _groundBytes(MapPass pass) => ground == null ? 0 : pass.groundBytes;

  /// Draws the runs queued so far.
  void flush() {
    final runs = _below;
    _below = [];
    _queued = 0;
    each((pass) => pass.drawRuns(runs));
  }

  /// Ends the image being drawn: what comes next goes into a new one.
  void split() {
    close();
    _count(_pass);
    _show(_textures.nextShown());
  }

  /// Draws [draw] whole at [opacity]: into the image below when opaque,
  /// else into a texture of its own, which the image below then lays over
  /// itself at that opacity.
  void apart(double opacity, void Function(MapPass into) draw) {
    flush();
    if (opacity <= 0) return;
    if (opacity >= 1) {
      each(draw);
      return;
    }
    void lay(MapPass onto, {required bool before}) {
      final fed = _textures.nextFed();
      final open = _open(fed, before: before);
      draw(open.pass);
      _count(open.pass);
      images.last.before.add(open.commands);
      onto.composite(fed.texture, opacity);
    }

    lay(_pass, before: false);
    if (_before case final before?) lay(before.open.pass, before: true);
  }

  /// Draws [draw] into an image of its own, which the canvas mixes with all
  /// below it by [blend].
  void blended(
    LayerBlend blend,
    double opacity,
    void Function(MapPass into) draw,
  ) {
    flush();
    if (opacity <= 0) return;
    split();
    images.last
      ..blend = blend
      ..opacity = opacity;
    each(draw);
    split();
  }

  /// Draws [draw] into the image below, which draws at [opacity] itself.
  void within(double opacity, void Function(MapPass into) draw) {
    flush();
    if (opacity > 0) each(draw);
  }

  /// Colours [heat] over what is below it, in the same image.
  void heat(Heat heat) {
    flush();
    each((pass) => pass.colorHeat(heat.density, heat.row, heat.opacity));
  }
}
