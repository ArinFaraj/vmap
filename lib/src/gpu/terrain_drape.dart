import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show kIsWeb, visibleForTesting;

import '../apart.dart';
import '../camera/globe.dart';
import '../camera/view.dart';
import '../moving/map_layer.dart';
import '../platform.dart' show imagePixels, imagePixelsNow;
import '../raster/shade_light.dart';
import '../render/map_renderer.dart';
import '../style/expr.dart';
import '../style/style_model.dart';
import '../terrain/terrain.dart';
import '../tiles/built_tile.dart';
import '../tiles/tiles.dart';
import 'gpu_device.dart';
import 'gpu_map_pass.dart';
import 'gpu_shim/gpu.dart' as gpu;
import 'ground_fog.dart';
import 'make_texture.dart';
import 'pass_target.dart';
import 'pixel_texture.dart';
import 'terrain_grid.dart';

/// The map laid over raised ground, as MapLibre draws terrain: each tile's
/// flat layers are drawn from above into a slot of an atlas, then a grid per
/// tile, raised by the heights, is drawn with depth and coloured from its
/// slot. The atlas is in pages as tall as its largest slot, made as ground
/// needs them and let go when they are empty. Only the Flutter GPU tier draws terrain.
class Drape {
  Drape(this._device);

  final GpuDevice _device;

  /// The atlas's width and tallest height, and the sizes a slot may take in
  /// device pixels, largest first.
  static const _maxHeight = 4096;
  int get _width => _plain ? 256 : 4096;

  /// The tallest the atlas gets for this frame.
  int _limit = _maxHeight;
  List<int> get _sizes => _plain ? const [16] : const [1024, 512, 256];

  /// Whether slots hold nothing but colours, as the globe's do in a style
  /// without pictures, so a few pixels each are enough.
  bool _plain = false;

  /// The atlas's pages from the top, null for one let go.
  final List<PassTarget?> _pages = [];

  /// The stencil every page is drawn with, one after another.
  gpu.Texture? _stencil;

  /// One more page, for a layer drawn whole at an opacity, made when a
  /// style first shows one.
  PassTarget? _layerPage;

  /// How tall a page is.
  int get _pageHeight => _sizes[0];

  /// The tiles of ground drawn this frame, nearest first, and their slots:
  /// corner and size in the atlas.
  List<CoverTile> _tiles = const [];
  List<(int, int, int)> _slots = const [];

  /// Where in the atlas each of [_tiles] is read from: its slot, or until
  /// its slot can be drawn whole, its part of an ancestor's.
  List<(double, double, double)> _reads = const [];

  /// Each tile of ground's slot, kept from frame to frame: a slot is drawn
  /// again only when what it was drawn from changed, so a map at rest or
  /// turning over the same ground costs next to nothing. Free corners by
  /// size, a larger one split in four when a size has none.
  final Map<(int, int, int), _Slot> _kept = {};
  final List<Set<(int, int)>> _free = [{}, {}, {}];
  int _frame = 0;

  /// Slots drawn again in a frame for a change of what they show, nearest
  /// first, past the ones drawn for the first time: the rest show what
  /// they had a frame or two longer.
  static const _staleBudget = 4;

  /// The part of a slot's width that what is beside it may reach into it: a
  /// picture's edges may be at whole pixels of the screen.
  static const _touches = 4e-3;

  /// The most that those drawn again for the zoom alone hand on from vertices
  /// to pixels in a frame, in bytes: about what a flat map does.
  static const _restyleBytes = 24 << 20;

  /// The grids tiles of ground are drawn with, raised in the vertex shader
  /// from their tiles of heights, by their cells; one cell for flat ones.
  final Map<int, GroundGrid> _grids = {};
  GroundGrid _grid(int cells) => _grids[cells] ??= GroundGrid(cells);

  /// Each raster tile's picture on the GPU, with the colour filter it was
  /// drawn through.
  final Expando<(ui.ColorFilter?, gpu.Texture, int, int)> _pictures = Expando();
  final Expando<bool> _inFlight = Expando();

  /// The frame each picture was copied in.
  final Expando<int> _copiedIn = Expando();

  /// Whether a picture the last atlas wanted is still on its way.
  bool sending = false;

  /// The tallest the atlas gets for a built in style's ground: three pixels
  /// for each of the screen's, which keeps far roads as sharp as more do.
  int _tallest(MapView view, double dpr) {
    final rows = 3 * view.width * view.height * dpr * dpr / _width / _sizes[0];
    return rows.ceil().clamp(2, _maxHeight ~/ _sizes[0]) * _sizes[0];
  }

  static const _mostCells = 128;

  /// The cells on a side of a built in style's tile of ground [size] device
  /// pixels wide, [across] heights in it: none smaller than eight pixels,
  /// or than a height.
  @visibleForTesting
  static int cellsFor(double across, num size) {
    final most = math.min(across, size / 8);
    var cells = 8;
    while (cells * 2 <= most && cells < _mostCells) {
      cells *= 2;
    }
    return cells;
  }

  /// About how many device pixels [t] covers on a side.
  static double _widthOf(CoverTile t, MapView view, double dpr) =>
      view.worldSize /
      (1 << t.z) *
      view.cameraToCenterDistance /
      t.distance *
      dpr;

  /// The size in [_sizes] each of [tiles] gets: as many device pixels on
  /// a side as it covers on the screen, rounded up, so the map laid over
  /// the ground is as sharp as the flat map; when they do not all fit, the
  /// farthest tiles take smaller slots, and the farthest of all none.
  List<int> _sizesFor(
    List<CoverTile> tiles,
    MapView view,
    double dpr, {
    required bool toned,
  }) {
    final widths = [for (final t in tiles) _widthOf(t, view, dpr)];
    final want = [
      for (final width in widths)
        math.max(0, _sizes.lastIndexWhere((s) => s >= width * 0.85)),
    ];
    var area = 0;
    for (final k in want) {
      area += _sizes[k] * _sizes[k];
    }
    while (want.isNotEmpty && area > _width * _limit) {
      var larger = -1;
      if (toned) {
        // The one that stays the sharpest at half its size.
        var most = 0.0;
        for (final (i, k) in want.indexed) {
          final sharp = _sizes[k] / widths[i];
          if (k < _sizes.length - 1 && sharp >= most) {
            most = sharp;
            larger = i;
          }
        }
      } else {
        larger = want.lastIndexWhere((w) => w < _sizes.length - 1);
      }
      if (larger < 0) {
        area -= _sizes[want.last] * _sizes[want.last];
        want.removeLast();
      } else {
        final size = _sizes[want[larger]++];
        area -= size * size * 3 ~/ 4;
      }
    }
    return want;
  }

  /// A free corner for a slot of size [_sizes] index [k], or null when
  /// the pages are full.
  (int, int)? _take(int k) {
    final free = _free[k];
    if (free.isNotEmpty) {
      // The topmost, so that the lower pages come to be empty.
      final corner = free.reduce((a, b) => b.$2 < a.$2 ? b : a);
      free.remove(corner);
      return corner;
    }
    if (k == 0) return null;
    final whole = _take(k - 1);
    if (whole == null) return null;
    final size = _sizes[k];
    final (x, y) = whole;
    free.addAll([(x + size, y), (x, y + size), (x + size, y + size)]);
    return (x, y);
  }

  /// Lets go of the slot used longest ago, if not in the last [unused] frames.
  bool _evictOne(int unused) {
    MapEntry<(int, int, int), _Slot>? oldest;
    for (final e in _kept.entries) {
      if (e.value.used == _frame) continue;
      if (oldest == null || e.value.used < oldest.value.used) oldest = e;
    }
    if (oldest == null || _frame - oldest.value.used < unused) return false;
    _release(oldest.key);
    return true;
  }

  void _release((int, int, int) key) {
    final slot = _kept.remove(key)!;
    _giveBack(_sizes.indexOf(slot.size), slot.x, slot.y);
  }

  /// Frees the corner [x], [y] of size [_sizes] index [k], joined with its
  /// three siblings into the corner above when they are free too, so the
  /// atlas does not crumble into slots too small for a near tile.
  void _giveBack(int k, int x, int y) {
    if (k == 0) {
      _free[0].add((x, y));
      return;
    }
    final size = _sizes[k], whole = size * 2;
    final px = x - x % whole, py = y - y % whole;
    final siblings = [
      (px, py),
      (px + size, py),
      (px, py + size),
      (px + size, py + size),
    ]..remove((x, y));
    if (siblings.every(_free[k].contains)) {
      _free[k].removeAll(siblings);
      _giveBack(k - 1, px, py);
    } else {
      _free[k].add((x, y));
    }
  }

  /// The part of the slot of [t]'s nearest drawn ancestor over [t], one
  /// that is [filled] as far as its own would be.
  (double, double, double)? _ancestorRead(CoverTile t, double filled) {
    for (var dz = 1; dz <= t.z; dz++) {
      final above = _kept[(t.z - dz, t.x >> dz, t.y >> dz)];
      if (above == null || above.key == null) continue;
      if (above.filled < filled - 0.01) continue;
      final part = above.size / (1 << dz);
      final n = 1 << dz;
      return (above.x + (t.x % n) * part, above.y + (t.y % n) * part, part);
    }
    return null;
  }

  /// Makes one more page, false when the atlas may have none.
  bool _addPage() {
    if (atlasHeight >= _limit) return false;
    var page = _pages.indexOf(null);
    if (page < 0) {
      page = _pages.length;
      _pages.add(null);
    }
    // A page keeps the slots not drawn in a frame, so every pass on it keeps
    // what it holds, its first too.
    _pages[page] = PassTarget(_texture(), depth: _stencilOf(), keeps: true);
    _free[0].addAll(_cornersOf(page));
    return true;
  }

  Iterable<(int, int)> _cornersOf(int page) sync* {
    for (var x = 0; x < _width; x += _sizes[0]) {
      yield (x, page * _pageHeight);
    }
  }

  /// Lets go of the pages without a slot, and empties one that holds little
  /// where the others have whole corners left for it.
  void _dropPages() {
    final used = List.filled(_pages.length, 0);
    for (final slot in _kept.values) {
      used[slot.y ~/ _pageHeight] += slot.size * slot.size;
    }
    final corner = _sizes[0] * _sizes[0];
    for (var page = _pages.length - 1; page > 0; page--) {
      if (used[page] == 0) continue;
      final left = _free[0].where((c) => c.$2 ~/ _pageHeight != page).length;
      if (used[page] > corner || left < 2) break;
      [
        for (final MapEntry(:key, value: slot) in _kept.entries)
          if (slot.y ~/ _pageHeight == page) key,
      ].forEach(_release);
      break;
    }
    for (final (page, target) in _pages.indexed) {
      if (target == null) continue;
      final corners = _cornersOf(page).toList();
      if (!corners.every(_free[0].contains)) continue;
      _free[0].removeAll(corners);
      _pages[page] = null;
      gpu.forgetFramebuffers(drop: [target.texture]);
    }
  }

  gpu.Texture _stencilOf() => _stencil ??= _device.scratch(
    _width,
    _pageHeight,
    // Nothing in the atlas is depth tested. Native keeps a format every
    // device draws to.
    kIsWeb
        ? gpu.gpuContext.defaultStencilFormat
        : gpu.gpuContext.defaultDepthStencilFormat,
    1,
  );

  Timer? _resting;

  /// Lets go of the atlas once nothing was laid over the ground for
  /// [_lingers], so a map that went from the globe or from raised ground to
  /// flat ground does not hold it, whether or not it draws more frames.
  @apart
  void rest() {
    sending = false;
    if (_pages.isEmpty) return;
    _resting ??= Timer(_lingers, _letGo);
  }

  /// Lets go of the atlas at once where the last frame laid nothing over the
  /// ground.
  void trim() {
    if (_resting != null) _letGo();
  }

  /// Lets go of the atlas and all in it, to be drawn again.
  void forget() => _letGo();

  void _letGo() {
    final rested = _resting != null;
    _resting?.cancel();
    _resting = null;
    final drop = [
      for (final page in _pages) ?page?.texture,
      ?_layerPage?.texture,
      ?_stencil,
    ];
    _pages.clear();
    _layerPage = null;
    _stencil = null;
    if (drop.isNotEmpty) gpu.forgetFramebuffers(drop: drop);
    if (rested && drop.isNotEmpty) gpu.collectSoon(drop.first);
    _kept.clear();
    for (final free in _free) {
      free.clear();
    }
  }

  static const _lingers = Duration(seconds: 1);

  /// The frames a slot out of view stays before it makes room for another
  /// where a page would have to be made.
  static const _stays = 30;

  gpu.Texture _texture() => makeTexture(
    gpu.StorageMode.devicePrivate,
    _width,
    _pageHeight,
    format: _device.color,
  );

  /// Whether the page for a layer at an opacity is there.
  @visibleForTesting
  bool get hasLayerPage => _layerPage != null;

  /// How tall the pages are together, 0 while there are none.
  @visibleForTesting
  int get atlasHeight =>
      _pages.where((page) => page != null).length * _pageHeight;

  /// Whether the last atlas holds the vector layers too. On the globe without
  /// terrain they are laid on the sphere itself, as MapLibre draws them, which
  /// is sharper; but over the atlas, so a style with a picture above one of
  /// them has them all in it.
  bool holdsVectors = true;

  static bool _vectorsUnder(RenderFrame frame) {
    final RenderFrame(:sheet, :styleZoom) = frame;
    var under = false;
    for (final run in sheet.runs) {
      if (run.source >= 0) {
        for (var at = run.first; !under && at < run.end; at++) {
          under = sheet.layers[at].showsAt(styleZoom);
        }
        continue;
      }
      if (!under) continue;
      final (from, to) = run.raster >= 0
          ? (
              sheet.rasters[run.raster].minZoom,
              sheet.rasters[run.raster].maxZoom,
            )
          : (
              sheet.backgrounds[run.background].minZoom,
              sheet.backgrounds[run.background].maxZoom,
            );
      if (styleZoom >= from && styleZoom < to) return true;
    }
    return false;
  }

  static bool _onlyColours(RenderFrame frame) {
    final RenderFrame(:sheet, :styleZoom) = frame;
    return sheet.rasters.every(
          (r) => styleZoom < r.minZoom || styleZoom >= r.maxZoom,
        ) &&
        sheet.backgrounds.every((b) => b.pattern == null);
  }

  /// Draws the flat layers of every tile of ground under [view] into its
  /// slot, in a command buffer added to [buffers] ahead of the frame's, and
  /// [laid] over them.
  @apart
  void drawAtlas(
    List<gpu.CommandBuffer> buffers,
    RenderFrame frame, [
    List<LaidLayer> laid = const [],
  ]) {
    final RenderFrame(:view, :origin, :sheet, :context, :fallback, :ideal) =
        frame;
    // As deep as the view, past the data's own zoom: a tile drawn from
    // zoom 14 data into a deeper slot is as sharp as the flat map.
    // Ground past the screen's top as well: hills there rise into view.
    final all = view.cover(
      maxZoom: view.zoom.ceil(),
      variableZoom: true,
      beyond: view.height,
    );
    _frame++;
    _resting?.cancel();
    _resting = null;
    final dpr = _device.blocks.frame[26];
    final chosen = <(CoverTile, _Slot)>[];
    final vectorsInAtlas = holdsVectors =
        view.globe == null || frame.terrain != null || _vectorsUnder(frame);
    final plain = !vectorsInAtlas && laid.isEmpty && _onlyColours(frame);
    if (plain != _plain) {
      _letGo();
      _plain = plain;
    }
    _limit = sheet.look == null || plain ? _maxHeight : _tallest(view, dpr);
    if (atlasHeight > _limit) _letGo();
    if (_frame % 120 == 1) _dropPages();
    final sizes = _sizesFor(all, view, dpr, toned: sheet.look != null);
    // Slots of the size their tile no longer wants are let go first, so
    // their room goes to the tiles that need it.
    for (final (i, k) in sizes.indexed) {
      final t = all[i];
      final key = (t.z, t.x, t.y);
      final slot = _kept[key];
      if (slot == null) continue;
      if (slot.size != _sizes[k]) {
        _release(key);
      } else {
        slot.used = _frame;
      }
    }
    for (final (i, t) in all.take(sizes.length).indexed) {
      final key = (t.z, t.x, t.y);
      var k = sizes[i];
      var slot = _kept[key];
      if (slot == null) {
        (int, int)? corner;
        while (true) {
          corner = _take(k);
          if (corner != null) break;
          if (_evictOne(_stays) || _addPage() || _evictOne(1)) continue;
          if (k == _sizes.length - 1) break;
          k++;
        }
        // The farthest tiles are left out when the atlas is full.
        if (corner == null) continue;
        slot = _kept[key] = _Slot(corner.$1, corner.$2, _sizes[k]);
      }
      slot.used = _frame;
      chosen.add((t, slot));
    }
    if (_frame % 120 == 0) {
      final idle = [
        for (final e in _kept.entries)
          if (_frame - e.value.used > 300) e.key,
      ];
      idle.forEach(_release);
    }
    _tiles = [for (final (t, _) in chosen) t];
    _slots = [for (final (_, s) in chosen) (s.x, s.y, s.size)];
    sending = false;
    if (_tiles.isEmpty) return;

    // What only touches the slot is not in it, whichever way its place is
    // rounded: counted in one frame and not in the next, the slot would be
    // drawn again in every frame.
    bool overlaps(
      double l,
      double t,
      double w,
      double h,
      double left,
      double top,
      double span,
    ) {
      final edge = span * _touches;
      return l < left + span - edge &&
          l + w > left + edge &&
          t < top + span - edge &&
          t + h > top + edge;
    }

    // The part of the slot at [left], [top] this covers.
    double partOf(
      double l,
      double t,
      double w,
      double h,
      double left,
      double top,
      double span,
    ) =>
        (math.min(l + w, left + span) - math.max(l, left)) *
        (math.min(t + h, top + span) - math.max(t, top)) /
        (span * span);
    ui.Rect groundOf(CoverTile t) {
      final n = 1 << t.z;
      return ui.Rect.fromLTWH(t.x / n, t.y / n, 1 / n, 1 / n);
    }

    int slotOf(CoverTile t) => _kept[(t.z, t.x, t.y)]!.size;
    // The style at this zoom, to a sixteenth of a level.
    final style = Object.hash(
      (frame.styleZoom * 16).floor(),
      (frame.dashFade.mix * 32).round(),
    );
    // What slot [i] is drawn from: the tiles and pictures in it, as they
    // stand. Not
    // ready while a picture in it is still on its way to the GPU. Tiles are
    // laid only where the screen shows them, so a slot at its edge holds
    // part of them: how much of it they fill, summed over the sources, and
    // how much without the pictures that came since it was [drawn].
    (int, bool, double, double) keyOf(CoverTile t, int drawn) {
      var ready = true;
      var filled = 0.0, known = 0.0;
      final covered = Float64List(ideal.length);
      final span = view.worldSize / (1 << t.z);
      final left = t.x * span - origin.dx, top = t.y * span - origin.dy;
      var h = Object.hash(
        identityHashCode(sheet),
        identityHashCode(_device.sprites.sheet),
        identityHashCode(_device.sprites.texture),
        Object.hashAll([for (final s in frame.states) identityHashCode(s)]),
        frame.transitioning ? _frame : 0,
        vectorsInAtlas,
        Object.hashAll([
          for (final layer in laid)
            layer.stampOver(groundOf(t), 1 / (1 << t.z) / slotOf(t)),
        ]),
      );
      if (vectorsInAtlas) {
        for (final (s, tiles) in ideal.indexed) {
          for (final d in tiles) {
            if (!overlaps(d.left, d.top, d.size, d.size, left, top, span)) {
              continue;
            }
            covered[s] += partOf(
              d.left,
              d.top,
              d.size,
              d.size,
              left,
              top,
              span,
            );
            h = Object.hash(
              h,
              s,
              identityHashCode(d.tile),
              identityHashCode(d.tile.rendererData),
              ((d.left - left) / span * 64).round(),
              ((d.top - top) / span * 64).round(),
              (d.size / span * 64).round(),
            );
          }
        }
        for (final (s, tiles) in fallback.indexed) {
          for (final d in tiles) {
            if (!overlaps(d.left, d.top, d.size, d.size, left, top, span)) {
              continue;
            }
            covered[s] += partOf(
              d.left,
              d.top,
              d.size,
              d.size,
              left,
              top,
              span,
            );
            h = Object.hash(
              h,
              -s - 1,
              identityHashCode(d.tile),
              identityHashCode(d.tile.rendererData),
              ((d.left - left) / span * 64).round(),
              ((d.top - top) / span * 64).round(),
              (d.size / span * 64).round(),
            );
          }
        }
      }
      for (final part in covered) {
        filled += math.min(part, 1);
      }
      known = filled;
      for (final (r, pieces) in frame.rasters.indexed) {
        var part = 0.0, before = 0.0;
        for (final p in pieces) {
          final g = p.target;
          if (!overlaps(g.left, g.top, g.width, g.height, left, top, span)) {
            continue;
          }
          final meanwhile = p.meanwhile?.$1;
          if (_pictures[p.image] == null && p.opacity > 0) ready = false;
          final shown = _pictures[p.image] != null
              ? p.image
              : meanwhile != null && _pictures[meanwhile] != null
              ? meanwhile
              : null;
          if (shown != null) {
            final covers = partOf(
              g.left,
              g.top,
              g.width,
              g.height,
              left,
              top,
              span,
            );
            part += covers;
            if (_copiedIn[shown]! < drawn) before += covers;
          }
          h = Object.hash(
            h,
            r,
            identityHashCode(p.image),
            _pictures[p.image] != null,
            meanwhile == null ? 0 : identityHashCode(meanwhile),
            meanwhile != null && _pictures[meanwhile] != null,
            (p.opacity * 64).round(),
            // Which way the light falls, in hundredths of a degree: it may
            // turn with the screen, where all else about it is the style's.
            switch (p.shade) {
              null => 0,
              final shade => (shade.light.lights[0] * 18000 / math.pi).round(),
            },
            ((g.left - left) / span * 256).round(),
            ((g.top - top) / span * 256).round(),
            (g.width / span * 256).round(),
          );
        }
        filled += math.min(part, 1);
        known += math.min(before, 1);
      }
      return (h, ready, filled, known);
    }

    // New slots are always drawn, so no ground is ever bare, and so are
    // those where something turned into view that was here when they were
    // drawn; slots whose contents changed otherwise, a few a frame, nearest
    // first. A slot keeps what it shows
    // until the pictures to draw it again are on the GPU: drawn before, it
    // would show for a frame without them.
    // A new slot whose pictures are on their way is read from an ancestor's
    // slot meanwhile, which shows the ground with them at less detail.
    final redraw = <int>[];
    _reads = [
      for (final (_, s) in chosen)
        (s.x.toDouble(), s.y.toDouble(), s.size.toDouble()),
    ];
    var stale = 0;
    final restyled = <int>[];
    // What the vertices of the slots drawn this frame hand on, in bytes. Past
    // what a pass should, a slot waits where an ancestor's covers it, or
    // keeps what it shows.
    var bytes = 0.0;
    final costs = <int, double>{};
    double costOf(CoverTile t) {
      if (!vectorsInAtlas) return 0;
      final span = view.worldSize / (1 << t.z);
      final left = t.x * span - origin.dx, top = t.y * span - origin.dy;
      var sum = 0.0;
      for (final d in [...ideal, ...fallback].expand((tiles) => tiles)) {
        if (!overlaps(d.left, d.top, d.size, d.size, left, top, span)) continue;
        sum += MapPass.tileBytes(
          sheet,
          d,
          frame.styleZoom,
          0,
          sheet.layers.length,
          plain: !kIsWeb && view.globe == null,
        );
      }
      return sum;
    }

    for (final (i, (t, slot)) in chosen.indexed) {
      var (key, ready, filled, known) = keyOf(t, slot.drawn);
      final full = redraw.isNotEmpty && bytes >= _device.passBytes;
      if (slot.key == null) {
        if (full) {
          if (_ancestorRead(t, filled) case final read?) {
            _reads[i] = read;
            sending = true;
            continue;
          }
        }
        if (!ready) {
          if (_ancestorRead(t, filled) case final read?) {
            _reads[i] = read;
            sending = true;
            continue;
          }
          final span = view.worldSize / (1 << t.z);
          final left = t.x * span - origin.dx, top = t.y * span - origin.dy;
          for (final p in frame.rasters.expand((pieces) => pieces)) {
            final g = p.target;
            if (overlaps(g.left, g.top, g.width, g.height, left, top, span)) {
              _keepNow(p);
            }
          }
          (key, ready, filled, known) = keyOf(t, slot.drawn);
        }
      } else if (slot.key == key) {
        if (slot.style != style && ready) restyled.add(i);
        continue;
      } else if (known <= slot.filled + 0.01) {
        if (full) sending = true;
        if (!ready || full || stale >= _staleBudget) continue;
        stale++;
      }
      redraw.add(i);
      bytes += costs[i] = costOf(t);
      slot
        ..key = key
        ..style = style
        ..drawn = _frame
        ..filled = filled;
    }
    // While the map zooms, every slot is of a zoom a little behind at some
    // time. A few a frame are drawn again for it, those longest behind first.
    restyled.sort((a, b) => chosen[a].$2.drawn - chosen[b].$2.drawn);
    for (final i in restyled) {
      final cost = costOf(chosen[i].$1);
      if (redraw.isNotEmpty &&
          (stale >= _staleBudget || bytes + cost > _restyleBytes)) {
        sending = true;
        break;
      }
      stale++;
      redraw.add(i);
      bytes += costs[i] = cost;
      chosen[i].$2
        ..style = style
        ..drawn = _frame;
    }
    // A picture still on its way keeps the frames coming until it is here.
    for (final pieces in frame.rasters) {
      if (pieces.any((p) => _pictures[p.image] == null)) sending = true;
      takePictures(pieces);
    }
    if (stale >= _staleBudget) sending = true;
    if (redraw.isEmpty) return;

    gpu.RenderPass begin(PassTarget target) {
      final commands = gpu.gpuContext.createCommandBuffer();
      buffers.add(commands);
      return target.begin(commands);
    }

    var inPage = const <int>[];
    // Each slot drawn in the page in turn: its viewport, and the matrix that
    // draws the tile's square from above into it, north up.
    void inSlots(
      gpu.RenderPass pass,
      void Function(
        int i,
        Float64List clip,
        double left,
        double top,
        double span,
      )
      draw,
    ) {
      for (final i in inPage) {
        final t = _tiles[i];
        final span = view.worldSize / (1 << t.z);
        final left = t.x * span - origin.dx, top = t.y * span - origin.dy;
        final (x, down, size) = _slots[i];
        final y = down % _pageHeight;
        pass
          ..setViewport(gpu.Viewport(x: x, y: y, width: size, height: size))
          ..setScissor(gpu.Scissor(x: x, y: y, width: size, height: size));
        final clip = Float64List(16)
          ..[0] = 2 / span
          ..[5] = -2 / span
          ..[12] = -1 - 2 * left / span
          ..[13] = 1 + 2 * top / span
          ..[14] = 0.5
          ..[15] = 1;
        draw(i, clip, left, top, span);
      }
    }

    MapPass? vectorsIn(
      gpu.RenderPass pass,
      Float64List clip,
      double left,
      double top,
      double span,
    ) {
      if (!vectorsInAtlas) return null;
      bool inSlot(TileDraw d) =>
          overlaps(d.left, d.top, d.size, d.size, left, top, span);
      final slotIdeal = [
        for (final tiles in ideal) tiles.where(inSlot).toList(),
      ];
      // Whether a source's ready tiles fill the slot, which leaves its
      // stand-ins nothing to show there: they would be drawn whole for
      // nothing, a coarse one into every slot it reaches.
      bool filled(List<TileDraw> tiles) {
        var area = 0.0;
        for (final d in tiles) {
          final w =
              math.min(d.left + d.size, left + span) - math.max(d.left, left);
          final h = math.min(d.top + d.size, top + span) - math.max(d.top, top);
          if (w > 0 && h > 0) area += w * h;
        }
        return area >= span * span * 0.9999;
      }

      // Stand-ins too, clipped as the flat map clips them, so a tile still
      // loading leaves no hole in the ground.
      return MapPass(
        _device,
        pass,
        frame,
        clip,
        fallback: [
          for (final (s, tiles) in fallback.indexed)
            filled(slotIdeal[s])
                ? const <TileDraw>[]
                : tiles.where(inSlot).toList(),
        ],
        ideal: slotIdeal,
      )..standing = false;
    }

    // Draws [runs] into slot [i] in the style's order. The vector layers
    // share one MapPass, which knows what the pass's stencil holds.
    void layersIn(
      gpu.RenderPass pass,
      List<StyleRun> runs,
      int i,
      Float64List clip,
      double left,
      double top,
      double span,
    ) {
      final vectors = vectorsIn(pass, clip, left, top, span);
      final waiting = <StyleRun>[];
      void flush() {
        if (waiting.isEmpty) return;
        if (vectors != null) {
          _device.blocks.frame[26] = _slots[i].$3 / span;
          vectors.drawRuns(waiting);
          _device.blocks.frame[26] = dpr;
        }
        waiting.clear();
      }

      for (final run in runs) {
        if (run.source >= 0) {
          waiting.add(run);
        } else if (run.background >= 0) {
          flush();
          _drawBackground(
            pass,
            clip,
            left,
            top,
            span,
            sheet.backgrounds[run.background],
            context,
            worldLeft: left + origin.dx,
            worldTop: top + origin.dy,
            zoom: view.zoom,
          );
        } else if (run.raster >= 0 && run.raster < frame.rasters.length) {
          flush();
          _drawPictures(pass, frame.rasters[run.raster], clip, left, top, span);
        }
      }
      flush();
    }

    // As on the flat map, a layer drawn whole at an opacity is drawn apart,
    // into a page of its own, and laid over its slot at that opacity before
    // the layers above it are drawn.
    final groups = <(StyleRun?, double, List<StyleRun>)>[(null, 1, [])];
    for (final run in sheet.runs) {
      final opacity = vectorsInAtlas ? sheet.runOpacity(run, context) : null;
      if (opacity == null || opacity >= 1) {
        groups.last.$3.add(run);
      } else if (opacity > 0) {
        groups.add((run, opacity, []));
      }
    }
    if (sheet.layerOpacity.isEmpty) _layerPage = null;
    for (final (number, target) in _pages.indexed) {
      if (target == null) continue;
      final slots = [
        for (final i in redraw)
          if (_slots[i].$2 ~/ _pageHeight == number) i,
      ];
      for (final part in _within(_device.passBytes, slots, costs)) {
        inPage = part;
        var pass = begin(target);
        for (final (index, (apart, opacity, runs)) in groups.indexed) {
          if (apart != null) {
            final above = _layerPage ??= PassTarget(
              _texture(),
              depth: _stencilOf(),
            );
            final alone = begin(above);
            inSlots(alone, (i, clip, left, top, span) {
              layersIn(alone, [apart], i, clip, left, top, span);
            });
            pass = begin(target);
            final into = pass;
            inSlots(into, (i, clip, left, top, span) {
              _lay(into, i, clip, left, top, span, opacity);
            });
          }
          if (index > 0 && runs.isEmpty) continue;
          final p = pass;
          inSlots(p, (i, clip, left, top, span) {
            if (index == 0) _clearSlot(p, clip, span, left, top);
            layersIn(p, runs, i, clip, left, top, span);
          });
        }
        if (laid.isEmpty) continue;
        inSlots(pass, (i, clip, left, top, span) {
          pass
            ..clearBindings()
            ..setCullMode(gpu.CullMode.none)
            ..setDepthWriteEnable(false)
            ..setDepthCompareOperation(gpu.CompareFunction.always)
            ..setStencilConfig(gpu.StencilConfig())
            ..setColorBlendEnable(true)
            ..setColorBlendEquation(overBlend);
          for (final layer in laid) {
            layer.drawOnGround(
              pass,
              view,
              origin,
              clip,
              groundOf(_tiles[i]),
              span / _slots[i].$3,
            );
          }
        });
      }
    }
  }

  /// [slots] in turn, as many together as [costs] at most [most] bytes.
  static List<List<int>> _within(
    int most,
    List<int> slots,
    Map<int, double> costs,
  ) {
    final parts = <List<int>>[];
    var bytes = 0.0;
    for (final i in slots) {
      final cost = costs[i]!;
      if (parts.isEmpty || bytes + cost > most) {
        parts.add([]);
        bytes = 0;
      }
      parts.last.add(i);
      bytes += cost;
    }
    return parts;
  }

  /// Clears the slot the pass is scissored to, colour and stencil: the
  /// page keeps the other slots, so it is not cleared whole.
  @apart
  void _clearSlot(
    gpu.RenderPass pass,
    Float64List clip,
    double span,
    double left,
    double top,
  ) {
    final p = _device.pipelines;
    _device.blocks.times(clip, span / tileExtent, 1, left, top, 1);
    pass
      ..clearBindings()
      ..bindPipeline(p.stencil)
      ..setCullMode(gpu.CullMode.none)
      ..setDepthWriteEnable(false)
      ..setDepthCompareOperation(gpu.CompareFunction.always)
      ..setColorBlendEnable(false)
      ..setColorBlendEquation(overBlend)
      ..setStencilReference(0)
      ..setStencilConfig(MapPass.marks)
      ..bindVertexBuffer(
        gpu.BufferView(p.quad, offsetInBytes: 0, lengthInBytes: 48),
      )
      ..bindUniform(
        p.stencilFrame,
        _device.host.emplace(_device.blocks.frameBytes),
      )
      ..draw(6)
      ..setColorBlendEnable(true)
      ..setStencilConfig(gpu.StencilConfig())
      ..clearBindings();
  }

  /// Lays slot [i] of the layer's page over the same slot of its own at
  /// [opacity], with the ground's pipeline drawing flat.
  @apart
  void _lay(
    gpu.RenderPass pass,
    int i,
    Float64List clip,
    double left,
    double top,
    double span,
    double opacity,
  ) {
    final (x, down, size) = _slots[i];
    final y = down % _pageHeight, height = _pageHeight.toDouble();
    _bindFlatGround(pass);
    _device.blocks.times(clip, span / tileExtent, 0, left, top, 0);
    _device.blocks.frame
      ..[16] = x / _width
      ..[17] = y / height
      ..[18] = size / _width
      ..[19] = size / height
      ..[27] = opacity;
    pass
      ..bindTexture(
        _device.pipelines.groundDrape,
        _layerPage!.texture,
        sampler: gpu.SamplerOptions(
          minFilter: gpu.MinMagFilter.nearest,
          magFilter: gpu.MinMagFilter.nearest,
        ),
      )
      ..bindUniform(
        _device.pipelines.groundFrame,
        _device.host.emplace(_device.blocks.frameBytes),
      )
      ..bindUniform(
        _device.pipelines.groundDem,
        _device.host.emplace(_device.heights.bytes),
      )
      ..drawIndexed(_grid(1).flatCount);
    _device.blocks.frame[27] = 1;
  }

  /// Draws the raster tiles over the slot whose clip matrix is [clip] and
  /// whose tile spans [span] from [left], [top], under its other layers, as
  /// flat ground with the ground's pipeline, or for slopes the one that
  /// lights them.
  @apart
  void _drawPictures(
    gpu.RenderPass pass,
    List<RasterPiece> pieces,
    Float64List clip,
    double left,
    double top,
    double span,
  ) {
    final pipelines = _device.pipelines;
    gpu.RenderPipeline? bound;
    for (final piece in pieces) {
      final target = piece.target;
      if (target.left >= left + span ||
          target.right <= left ||
          target.top >= top + span ||
          target.bottom <= top) {
        continue;
      }
      var picture = _pictureOf(piece);
      var source = piece.source;
      if (picture == null) {
        final meanwhile = piece.meanwhile;
        if (meanwhile == null) continue;
        picture = _pictures[meanwhile.$1];
        if (picture == null) continue;
        source = meanwhile.$2;
      }
      final (_, texture, width, height) = picture;
      final mips = piece.smooth && texture.mipLevelCount > 1;
      final shade = piece.shade;
      final pipeline = shade == null ? pipelines.ground : pipelines.hillshade;
      if (!identical(pipeline, bound)) {
        _bindFlatGround(pass, pipeline);
        bound = pipeline;
      }
      _device.blocks.times(
        clip,
        target.width / tileExtent,
        0,
        target.left,
        target.top,
        0,
      );
      for (var r = 0; r < 4; r++) {
        _device.blocks.frame[4 + r] = clip[4 + r] * target.height / tileExtent;
      }
      _device.blocks.frame
        ..[16] = source.left / width
        ..[17] = source.top / height
        ..[18] = source.width / width
        ..[19] = source.height / height
        ..[27] = piece.opacity;
      final filter = piece.smooth
          ? gpu.MinMagFilter.linear
          : gpu.MinMagFilter.nearest;
      if (shade != null) {
        final (top, more) = latitudesOver(
          shade,
          source.top,
          source.height,
          height,
        );
        _shade
          ..[0] = top
          ..[1] = more
          ..[2] = piece.opacity
          ..setAll(4, shade.light.uniforms);
        pass.bindUniform(
          pipelines.hillshadeInfo,
          _device.host.emplace(_shadeBytes),
        );
      }
      pass
        ..bindTexture(
          shade == null ? pipelines.groundDrape : pipelines.hillshadeSlopes,
          texture,
          sampler: gpu.SamplerOptions(
            minFilter: filter,
            magFilter: filter,
            mipFilter: mips ? gpu.MipFilter.linear : gpu.MipFilter.nearest,
          ),
        )
        ..bindUniform(
          _device.pipelines.groundFrame,
          _device.host.emplace(_device.blocks.frameBytes),
        )
        ..bindUniform(
          _device.pipelines.groundDem,
          _device.host.emplace(_device.heights.bytes),
        )
        ..drawIndexed(_grid(1).flatCount);
    }
    _device.blocks.frame[27] = 1;
  }

  /// Draws nothing with what [drawPieces] draws with, into a [pass] like its.
  void warmInto(gpu.RenderPass pass) {
    final p = _device.pipelines;
    _bindFlatGround(pass);
    pass
      ..bindTexture(p.groundDrape, _device.sprites.blank)
      ..bindUniform(
        p.groundFrame,
        _device.host.emplace(ByteData(_device.blocks.frameBytes.lengthInBytes)),
      )
      ..bindUniform(
        p.groundDem,
        _device.host.emplace(ByteData(_device.heights.bytes.lengthInBytes)),
      )
      ..drawIndexed(_grid(1).flatCount);
  }

  /// Whether the GPU has [piece]'s picture.
  bool holds(RasterPiece piece) => _pictures[piece.image] != null;

  /// Draws [pieces] over all of [pass], seen through [clip], without fog.
  void drawPieces(
    gpu.RenderPass pass,
    List<RasterPiece> pieces,
    Float64List clip,
  ) {
    final frame = _device.blocks.frame, fog = frame[31];
    frame[31] = 0;
    _drawPictures(pass, pieces, clip, -1e12, -1e12, 2e12);
    frame[31] = fog;
  }

  /// What the hillshade pipeline lights a piece of slopes with.
  final Float32List _shade = Float32List(60);
  late final ByteData _shadeBytes = ByteData.sublistView(_shade);

  /// Binds the ground pipeline, or [pipeline] with the same vertex shader,
  /// drawing flat into a slot, for pictures and background colours.
  void _bindFlatGround(gpu.RenderPass pass, [gpu.RenderPipeline? pipeline]) {
    pass
      ..clearBindings()
      ..bindPipeline(pipeline ?? _device.pipelines.ground)
      ..setCullMode(gpu.CullMode.none)
      ..setColorBlendEnable(true)
      ..setColorBlendEquation(overBlend)
      ..setStencilConfig(gpu.StencilConfig())
      ..setDepthWriteEnable(false)
      ..setDepthCompareOperation(gpu.CompareFunction.always)
      ..bindTexture(
        _device.pipelines.groundHeights,
        _device.heights.flat(0, 0),
        sampler: gpu.SamplerOptions(
          minFilter: gpu.MinMagFilter.nearest,
          magFilter: gpu.MinMagFilter.nearest,
        ),
      );
    _grid(1).bind(pass);
    _device.heights.setDrapeBounds(0, 0, 1, 1);
  }

  final PlainTextures _colours = PlainTextures();

  /// Each background pattern on its own, by name, cut from the sprite
  /// sheet's pixels [_patternPixels] held.
  final Map<String, gpu.Texture?> _patterns = {};
  ByteData? _patternPixels;

  /// Background pattern [name] as a texture of its own, which repeats.
  gpu.Texture? _patternTexture(String name) {
    final pixels = _device.sprites.pixels;
    final entry = _device.sprites.sheet?.entries[name];
    if (pixels == null || entry == null) return null;
    if (!identical(pixels, _patternPixels)) {
      _patternPixels = pixels;
      _patterns.clear();
    }
    return _patterns.putIfAbsent(name, () {
      final sheetWidth = _device.sprites.image!.width;
      final source = entry.source;
      final x0 = source.left.round(), y0 = source.top.round();
      final w = source.width.round(), h = source.height.round();
      if (w <= 0 || h <= 0) return null;
      final cut = Uint8List(w * h * 4);
      final from = pixels.buffer.asUint8List(pixels.offsetInBytes);
      for (var y = 0; y < h; y++) {
        final at = ((y0 + y) * sheetWidth + x0) * 4;
        cut.setRange(y * w * 4, (y + 1) * w * 4, from, at);
      }
      return pixelTexture(w, h, ByteData.sublistView(cut));
    });
  }

  /// Fills the slot whose clip matrix is [clip] and whose tile spans [span]
  /// from [left], [top] with background [layer]'s colour, as the canvas
  /// fills the flat map's, or its pattern laid from the world's corner,
  /// [worldLeft], [worldTop] the tile's, as MapLibre's
  /// `background_pattern`: each image its size at the whole [zoom] below,
  /// grown with the map until the next.
  @apart
  void _drawBackground(
    gpu.RenderPass pass,
    Float64List clip,
    double left,
    double top,
    double span,
    BackgroundLayer layer,
    EvalContext context, {
    required double worldLeft,
    required double worldTop,
    required double zoom,
  }) {
    if (layer.pattern?.call(context) case final Object name) {
      if (context.zoom < layer.minZoom || context.zoom >= layer.maxZoom) return;
      final entry = _device.sprites.sheet?.entries['$name'];
      final texture = _patternTexture('$name');
      if (entry == null || texture == null) return;
      final growth = math.pow(2, zoom - zoom.floorToDouble()).toDouble();
      final w = entry.source.width / entry.pixelRatio * growth;
      final h = entry.source.height / entry.pixelRatio * growth;
      double frac(double v) => v - v.floorToDouble();
      _bindFlatGround(pass);
      _device.heights.setDrapeBounds(-1e4, -1e4, 1e4, 1e4);
      _device.blocks.times(clip, span / tileExtent, 0, left, top, 0);
      _device.blocks.frame
        ..[16] = frac(worldLeft / w)
        ..[17] = frac(worldTop / h)
        ..[18] = span / w
        ..[19] = span / h
        ..[27] = (asNumber(layer.opacity(context)) ?? 1).clamp(0.0, 1.0);
      pass
        ..bindTexture(
          _device.pipelines.groundDrape,
          texture,
          sampler: gpu.SamplerOptions(
            minFilter: gpu.MinMagFilter.linear,
            magFilter: gpu.MinMagFilter.linear,
            widthAddressMode: gpu.SamplerAddressMode.repeat,
            heightAddressMode: gpu.SamplerAddressMode.repeat,
          ),
        )
        ..bindUniform(
          _device.pipelines.groundFrame,
          _device.host.emplace(_device.blocks.frameBytes),
        )
        ..bindUniform(
          _device.pipelines.groundDem,
          _device.host.emplace(_device.heights.bytes),
        )
        ..drawIndexed(_grid(1).flatCount);
      return;
    }
    final color = layer.colorAt(context);
    if (color == null || color.a <= 0) return;
    final texture = _colours.of(color);
    _bindFlatGround(pass);
    _device.blocks.times(clip, span / tileExtent, 0, left, top, 0);
    _device.blocks.frame
      ..[16] = 0.5
      ..[17] = 0.5
      ..[18] = 0
      ..[19] = 0
      ..[27] = 1;
    pass
      ..bindTexture(
        _device.pipelines.groundDrape,
        texture,
        sampler: gpu.SamplerOptions(
          minFilter: gpu.MinMagFilter.nearest,
          magFilter: gpu.MinMagFilter.nearest,
        ),
      )
      ..bindUniform(
        _device.pipelines.groundFrame,
        _device.host.emplace(_device.blocks.frameBytes),
      )
      ..bindUniform(
        _device.pipelines.groundDem,
        _device.host.emplace(_device.heights.bytes),
      )
      ..drawIndexed(_grid(1).flatCount);
  }

  /// [piece]'s picture on the GPU, sent there when it is not yet; until it
  /// arrives, the one it had under another colour filter, or null.
  (ui.ColorFilter?, gpu.Texture, int, int)? _pictureOf(RasterPiece piece) {
    final kept = _pictures[piece.image];
    if (kept != null && kept.$1 == piece.filter) return kept;
    sending = true;
    if (_inFlight[piece.image] != true) _send(piece);
    return kept;
  }

  /// Copies the pictures of [pieces] that are not on the GPU yet there, off
  /// the frame, ahead of the ground they will lie on. With [mips] they get
  /// smaller ones too, for ground that is seen from far.
  void takePictures(Iterable<RasterPiece> pieces, {bool mips = false}) {
    for (final p in pieces) {
      if (_pictures[p.image] == null && _inFlight[p.image] != true) {
        _send(p, mips: mips);
      }
    }
  }

  void _keep(RasterPiece piece, ByteData pixels, {bool mips = false}) {
    final image = piece.image;
    _pictures[image] = (
      piece.filter,
      mips
          ? mippedTexture(image.width, image.height, pixels)
          : pixelTexture(image.width, image.height, pixels),
      image.width,
      image.height,
    );
    onGpu[image] = true;
    _copiedIn[image] = _frame;
  }

  /// Copies [piece]'s picture within the frame, when its pixels are at hand,
  /// for ground that would be bare without it.
  void _keepNow(RasterPiece piece) {
    if (_pictures[piece.image] != null || piece.filter != null) return;
    try {
      if (imagePixelsNow(piece.image) case final pixels?) _keep(piece, pixels);
    } catch (e) {
      _device.fail(e);
    }
  }

  /// Copies [piece]'s picture, through its colour filter, into a texture.
  /// Read back on the raster thread off the frame, as the sprites are.
  Future<void> _send(RasterPiece piece, {bool mips = false}) async {
    final image = piece.image;
    _inFlight[image] = true;
    ui.Image? filtered;
    try {
      // Made while the slopes are on their way, not in the frame that draws
      // them.
      if (piece.shade != null) _device.pipelines.hillshade;
      if (piece.filter case final filter?) {
        final recorder = ui.PictureRecorder();
        ui.Canvas(recorder)
            .drawImage(image, ui.Offset.zero, ui.Paint()..colorFilter = filter);
        final picture = recorder.endRecording();
        filtered = await picture.toImage(image.width, image.height);
        picture.dispose();
      }
      final pixels = await (filtered?.toByteData() ?? imagePixels(image));
      if (pixels != null) _keep(piece, pixels, mips: mips);
    } catch (e) {
      _device.fail(e);
      await Future<void>.delayed(const Duration(seconds: 1));
    } finally {
      filtered?.dispose();
      _inFlight[image] = false;
    }
  }

  static final _smooth = gpu.SamplerOptions(
    minFilter: gpu.MinMagFilter.linear,
    magFilter: gpu.MinMagFilter.linear,
  );

  /// Binds the page [down] the atlas to [slot], unless it is [bound], and
  /// gives it.
  PassTarget _bindPage(
    gpu.RenderPass pass,
    gpu.UniformSlot slot,
    double down,
    PassTarget? bound,
  ) {
    final page = _pages[down ~/ _pageHeight]!;
    if (!identical(page, bound)) {
      pass.bindTexture(slot, page.texture, sampler: _smooth);
    }
    return page;
  }

  /// Draws the raised ground of every tile [drawAtlas] drew, coloured from
  /// its slot, writing depth, and on the globe [fog] over it. Returns about
  /// what its vertices hand on, in bytes. With [unseen] it writes its depth
  /// alone.
  @apart
  double drawGround(
    gpu.RenderPass pass,
    Terrain terrain,
    MapView view,
    ui.Offset origin,
    Float64List clip, {
    bool toned = false,
    Float32List? fog,
    bool unseen = false,
  }) {
    final p = _device.pipelines, globe = view.globe;
    final pipeline = globe == null ? p.ground : p.globeGround;
    final drapeSlot = globe == null ? p.groundDrape : p.globeGroundDrape;
    final heightsSlot = globe == null ? p.groundHeights : p.globeGroundHeights;
    final frameSlot = globe == null ? p.groundFrame : p.globeGroundFrame;
    final demSlot = globe == null ? p.groundDem : p.globeGroundDem;
    if (_tiles.isEmpty) return 0;
    final perMetre = perMetreAt(view);
    final nearest = gpu.SamplerOptions(
      minFilter: gpu.MinMagFilter.nearest,
      magFilter: gpu.MinMagFilter.nearest,
    );
    pass
      ..clearBindings()
      ..bindPipeline(pipeline)
      ..setCullMode(gpu.CullMode.none)
      ..setColorBlendEnable(globe != null || unseen)
      ..setColorBlendEquation(unseen ? keepColour : overBlend)
      ..setStencilConfig(gpu.StencilConfig())
      ..setDepthWriteEnable(true)
      ..setDepthCompareOperation(gpu.CompareFunction.lessEqual);
    if (globe != null) {
      pass
        ..setCullMode(gpu.CullMode.backFace)
        ..setWindingOrder(gpu.WindingOrder.counterClockwise)
        ..bindUniform(
          p.globeGroundFog,
          _device.host.emplace(ByteData.sublistView(fog!)),
        );
      _startGlobe(globe, view);
      _globeInfo
        ..setAll(40, globe.camera)
        ..[43] = GroundFog.range(view).$1
        ..[44] = 1
        ..[45] = view.seaLevelDistance / view.cameraToCenterDistance
        ..[46] = view.farDistance / view.cameraToCenterDistance;
    }
    final height = _pageHeight.toDouble();
    // The globe can have a hundred tiles in view. Past half of what a pass
    // may take, those left, the farthest, get no more cells than they show.
    final many = _device.passBytes / 2, dpr = _device.blocks.frame[26];
    var bytes = 0.0;
    GroundGrid? bound;
    PassTarget? page;
    for (final (i, t) in _tiles.indexed) {
      final (x, down, size) = _reads[i];
      final y = down % height;
      page = _bindPage(pass, drapeSlot, down, page);
      final span = view.worldSize / (1 << t.z);
      _device.blocks.times(
        clip,
        span / tileExtent,
        perMetre,
        t.x * span - origin.dx,
        t.y * span - origin.dy,
        1,
      );
      _device.blocks.frame
        ..[16] = x / _width
        ..[17] = y / height
        ..[18] = size / _width
        ..[19] = size / height;
      final heights = _device.heights.heightsFor(t.z, t.x, t.y, terrain, 0);
      final grid = _grid(
        toned || bytes > many
            ? cellsFor(
                _device.heights.across,
                math.min(_slots[i].$3, _widthOf(t, view, dpr) * 1.5),
              )
            : _mostCells,
      );
      bytes += grid.vertexCount * GpuDevice.groundVertexBytes;
      if (!identical(grid, bound)) (bound = grid).bind(pass);
      _device.heights.setDrapeBounds(
        (x + 0.5) / _width,
        (y + 0.5) / height,
        (x + size - 0.5) / _width,
        (y + size - 0.5) / height,
      );
      pass
        ..bindTexture(heightsSlot, heights, sampler: nearest)
        ..bindUniform(
          frameSlot,
          _device.host.emplace(
            globe == null
                ? _device.blocks.frameBytes
                : _globeTile(globe, t, _device.blocks.frame),
          ),
        )
        ..bindUniform(demSlot, _device.host.emplace(_device.heights.bytes))
        ..drawIndexed(grid.count);
      if (globe == null) continue;
      void pole(int first) {
        grid.bindIndices(pass, first, grid.poleCount);
        pass.drawIndexed(grid.poleCount);
        bound = null;
      }

      if (t.y == 0) pole(grid.count);
      if (t.y == (1 << t.z) - 1) pole(grid.count + grid.poleCount);
    }
    pass
      ..setColorBlendEquation(overBlend)
      ..setWindingOrder(gpu.WindingOrder.clockwise);
    return bytes;
  }

  /// The grid tiles are laid on the globe with: rows of corners, then a
  /// corner at the north pole under each corner of the top edge and one at
  /// the south pole under each of the bottom edge.
  gpu.DeviceBuffer? _globeCorners, _globeIndices;
  final Float32List _globeInfo = Float32List(48);
  late final ByteData _globeBytes = ByteData.sublistView(_globeInfo);

  /// Starts [_globeInfo] with the matrix of [globe], its depth in camera
  /// distances as the flat map's.
  void _startGlobe(Globe globe, MapView view) {
    final unit = 1 / view.cameraToCenterDistance;
    for (var i = 0; i < 16; i++) {
      _globeInfo[i] = globe.matrix[i] * unit;
    }
  }

  /// [_globeInfo] for tile [t]: how the flat map places it and its slot, as
  /// [frame] has them, and where it lies in the world.
  ByteData _globeTile(Globe globe, CoverTile t, Float32List frame) {
    final n = 1 << t.z;
    _globeInfo
      ..setRange(16, 32, frame)
      ..setRange(32, 36, frame, 16)
      ..[36] = (t.x % n) / n
      ..[37] = t.y / n
      ..[38] = 1 / n
      ..[39] = globe.transition;
    return _globeBytes;
  }

  /// Draws every tile [drawAtlas] drew on [globe], coloured from its slot,
  /// the tiles at the top and bottom of the world stretched to the poles,
  /// as MapLibre covers them. Between the flat map and the globe, each
  /// point is drawn that far between where each puts it.
  @apart
  void drawGlobe(
    gpu.RenderPass pass,
    Globe globe,
    MapView view,
    ui.Offset origin,
    Float64List clip,
  ) {
    final pipeline = _device.pipelines.globe;
    if (_tiles.isEmpty) return;
    final corners = _globeCorners ??= globeGridCorners();
    final indices = _globeIndices ??= globeGridIndices();
    pass
      ..clearBindings()
      ..bindPipeline(pipeline)
      ..setCullMode(gpu.CullMode.none)
      ..setColorBlendEnable(true)
      ..setColorBlendEquation(overBlend)
      ..setStencilConfig(gpu.StencilConfig())
      ..setDepthWriteEnable(false)
      ..setDepthCompareOperation(gpu.CompareFunction.always)
      ..bindVertexBuffer(
        gpu.BufferView(
          corners,
          offsetInBytes: 0,
          lengthInBytes: corners.sizeInBytes,
        ),
      );
    _startGlobe(globe, view);
    final height = _pageHeight.toDouble();
    PassTarget? page;
    _globeInfo
      ..setAll(40, globe.plane)
      ..[44] = 1
      ..[45] = 0.5 / _width
      ..[46] = 0.5 / height
      ..[47] = globe.hasOwnEdge ? 1 : 0;
    for (final (i, t) in _tiles.indexed) {
      final (x, down, size) = _reads[i];
      final y = down % height;
      page = _bindPage(pass, _device.pipelines.globeDrape, down, page);
      final n = 1 << t.z;
      final span = view.worldSize / n;
      _device.blocks.times(
        clip,
        span / tileExtent,
        0,
        t.x * span - origin.dx,
        t.y * span - origin.dy,
        1,
      );
      _device.blocks.frame
        ..[16] = x / _width
        ..[17] = y / height
        ..[18] = size / _width
        ..[19] = size / height;
      pass.bindUniform(
        _device.pipelines.globeFrame,
        _device.host.emplace(_globeTile(globe, t, _device.blocks.frame)),
      );
      void draw(int first, int count) => pass
        ..bindIndexBuffer(
          gpu.BufferView(
            indices,
            offsetInBytes: first * 2,
            lengthInBytes: count * 2,
          ),
          gpu.IndexType.int16,
        )
        ..drawIndexed(count);
      draw(0, globeMainCount);
      if (t.y == 0) draw(globeMainCount, globeCapCount);
      if (t.y == n - 1) draw(globeMainCount + globeCapCount, globeCapCount);
    }
  }
}

/// A tile of ground's place in the atlas, and what it was last drawn from,
/// null until it is drawn.
class _Slot {
  _Slot(this.x, this.y, this.size);

  final int x, y, size;
  int? key;
  int used = 0;

  /// The zoom's style it was drawn in.
  int style = 0;

  /// The frame it was drawn in, and how much of it that filled.
  int drawn = 0;
  double filled = 0;
}
