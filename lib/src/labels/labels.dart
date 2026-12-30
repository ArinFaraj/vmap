import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show visibleForTesting;

import '../apart.dart';
import 'collision_boxes.dart';
import '../style/expr.dart';
import '../style/format.dart';
import 'ground_text.dart';
import 'label_glyphs.dart';
import 'label_painter.dart';
import 'label_text_painter.dart';
import 'text_style.dart';
import 'label_sprites.dart';
import 'label_state.dart';
import 'label_style.dart';
import 'occlusion.dart';
import '../text/glyphs/arabic_forms.dart' show needsFontShaping;
import '../text/glyphs/cursive.dart';
import '../text/glyphs/glyph_layout.dart';
import '../text/glyphs/maplibre_shaping.dart' show shapedByFont;
import '../tiles/built_tile.dart' show BuiltLabel;
import 'label_order.dart';
import 'label_rules.dart';
import 'label_view.dart';
import '../camera/camera.dart';
import '../camera/view.dart';
import '../net/net.dart' show FetchBytes;
import '../style/pins.dart';
import 'point_labels.dart';
import 'road_labels.dart';
import 'road_placement.dart';
import 'sdf_text.dart';
import '../options.dart';
import '../style/sprites.dart';
import '../stats.dart';
import '../terrain/terrain.dart';
import '../text/bidi.dart' show textIsRightToLeft;
import '../trace.dart';
import '../style/style_model.dart';

/// Chooses which labels show, fades them, and draws them. Text is laid out by
/// the engine's own text stack, so joined scripts shape correctly.
class LabelEngine {
  LabelEngine(VmapTextStyle text) : this._(text, LabelView());
  LabelEngine._(VmapTextStyle text, this._view)
    : _style = LabelStyle(text, _view);

  final LabelView _view;
  final LabelStyle _style;

  /// Buildings that hide labels on a tilted map; placement leaves those
  /// labels out, so they fade.
  final occlusion = BuildingOcclusion();

  VmapTextStyle get text => _style.text;
  set text(VmapTextStyle value) => _style.text = value;

  List<SymbolLayer> get symbols => _style.symbols;
  set symbols(List<SymbolLayer> value) {
    _style.symbols = value;
    _undressed = _untargeted = true;
    _held = false;
  }

  /// The style's icons. Null until they have loaded.
  SpriteSheet? get sheet => _style.sheet;
  set sheet(SpriteSheet? value) {
    _style.sheet = value;
    _held = false;
    for (final st in _allStates) {
      st
        ..icon = null
        ..keyCandidate = null;
    }
    _placeAgain = _undressed = true;
  }

  /// Pins drawn in place of the style's icons. Null draws the style's own.
  VmapPins? get pins => _points.pins;
  set pins(VmapPins? value) {
    if (value == _points.pins) return;
    _points.pins = value;
    _held = false;
    _painter.dropPins();
    _placeAgain = true;
  }

  double zoomOffset = 0;

  static const double _fadeSeconds = 0.3;

  /// Candidates weighed per placement, best priority first. The rest are the
  /// least important street names and wait for a closer zoom.
  static const int _maxConsidered = 1500;

  static const int _placementIntervalMs = 90;

  /// How far ahead a map zooming out has its labels keep clear of each other:
  /// about as long as a placement takes to be replaced by the next.
  static const double _aheadSeconds = 0.25;

  /// How many times nearer to each other the labels are by then.
  double _crowds = 1;

  /// While the map moves, a placement starts once the labels the last one
  /// brought have faded in, as MapLibre's do.
  static const int _movingIntervalMs = 300;

  /// The state the app has given a feature of a source, for paint that
  /// reads `feature-state`.
  set stateOf(Map<String, Object?>? Function(int source, Object? id)? value) =>
      _style.stateOf = value;

  /// Places and colours every label again on the next frame, each keeping
  /// how far it has faded in, as MapLibre keeps them through a change of
  /// paint. A sprite whose colours changed is drawn again by its key.
  void restyle() => _placeAgain = true;

  /// The fonts and glyph ranges labels are shaped and drawn from.
  final LabelGlyphs glyphs = LabelGlyphs();

  /// Places the labels again in the next frame, however soon after the
  /// last placement, while a paint property they are placed by changes.
  void placeNow() {
    _placeAgain = true;
    _placedAtMs = -1000000;
  }

  /// A frame that spent this long placing labels draws no new text images;
  /// they wait a frame, so the two costs never land on the same one.
  static const int _heavyPlaceMicros = 800;

  /// With the camera still a late frame shows nothing moving, so a still
  /// frame draws text through a placement, and draws text and asks which
  /// labels buildings hide for this many times as long, which settles a
  /// map that has just loaded in a few frames instead of hundreds. What
  /// placing took comes off that, or a frame would take twice as long.
  static const int _stillScale = 3;

  /// Label states by key; a key holds more than one when places of one
  /// name share a cell, told apart by distance.
  final Map<String, List<LabelState>> _states = {};

  Iterable<LabelState> get _allStates => _states.values.expand((s) => s);
  final VmapLabelWork work = VmapLabelWork();
  late final LabelSprites _sprites = LabelSprites(work, _style, glyphs);
  final List<LabelState> _frameStates = [];

  /// The labels that are showing or fading, which is all a frame draws.
  final List<LabelState> _live = [];

  /// The time fades and placements go by.
  Stopwatch clock = Stopwatch()..start();

  /// The last placement finished, and the one being placed, a frame's
  /// share at a time; the same when none is under way.
  int _pass = 0, _placing = 0;

  /// The placement under way: its labels in order, the next to place, and
  /// what it was started with.
  final List<LabelState> _queue = [];
  int _queueAt = 0, _considered = 0, _fitKey = 0;
  double _queueZoom = 0;

  /// Placement work a frame may do: a pass of a crowded map takes several
  /// milliseconds, which done at once would make every placement's frame
  /// late, so it is spread over frames as MapLibre's pausable placement is.
  static const int _placeSliceMicros = 1000;

  /// The same on a map at rest, where a placement spread thin only keeps
  /// the map drawing for longer.
  static const int _restSliceMicros = 2000;
  static const int _movingSliceMicros = 250;

  /// The view the placement under way is worked out through, the labels it
  /// has yet to gather, and those it has.
  LabelView? _passView;
  List<List<LabelCandidate>> _toGather = const [];
  int _gatherList = 0, _gatherAt = 0;
  final List<LabelState> _gathered = [];
  bool _gathering = false;

  /// Whether a label may have a new text to be drawn, or the order labels
  /// are drawn in may have changed.
  bool _undressed = true, _unordered = true, _relisted = true;
  double _dressedZoom = -1;
  int _placedAtMs = -1000;

  /// This frame's time, and whether the map moved in the frame the placement
  /// under way began in.
  int _nowMs = 0;
  bool _moving = false;

  /// How long a label on a moving map stays as it is once it came or went.
  static const int _settleMs = 1000;

  bool _lately(LabelState st, {required bool shown}) {
    if (!_moving || st.shows != shown) return false;
    if (_nowMs - st.changedAt >= _settleMs) return false;
    return _leaned = true;
  }

  /// The names that went on a moving map, where and when. A tile that takes
  /// another's place has its own copy of a name, which is another label.
  final Map<(int, String), ({double x, double y, int at})> _went = {};
  static const double _copyPx = 24;

  void _wentNow(LabelState st) {
    final c = st.candidate;
    if (!c.hasText) return;
    if (_went.length > 200) {
      _went.removeWhere((_, name) => _nowMs - name.at >= _settleMs);
    }
    _went[(LabelOrder.layerOf(c), c.text)] = (
      x: st.worldX,
      y: st.worldY,
      at: _nowMs,
    );
  }

  /// Whether a copy of [st], which does not show, went a moment ago.
  bool _copyWent(LabelState st) {
    if (!_moving || st.shows || _went.isEmpty) return false;
    final c = st.candidate;
    final name = _went[(LabelOrder.layerOf(c), c.text)];
    if (name == null || _nowMs - name.at >= _settleMs) return false;
    final near = _copyPx / _view.world;
    if ((name.x - st.worldX).abs() > near) return false;
    if ((name.y - st.worldY).abs() > near) return false;
    return _leaned = true;
  }

  /// Whether the last placement kept a label as it was for that alone, which
  /// a map at rest does not.
  bool _leaned = false;

  /// How long the last placement took, over the frames it was spread on.
  int _placedInMs = 0;
  double _placedZoom = -1;
  int _placedSourcesKey = 0;
  ui.Offset _placedOrigin = ui.Offset.zero;
  bool _placeAgain = false;
  int lastPlaceMicros = 0;

  /// Areas labels keep clear of: anchor as fractions of the world, size in
  /// screen pixels, then how far the area's centre sits from the anchor.
  List<LabelObstacle> get obstacles => _points.obstacles;
  set obstacles(List<LabelObstacle> value) {
    _points.obstacles = value;
    _endPass();
    _placeAgain = true;
  }

  /// Ends the pass under way with what it has placed: the next frame's
  /// [_placeSome] finds nothing queued and finishes it, so the next pass
  /// starts from what changed.
  void _endPass() {
    _queue.clear();
    if (_gathering) {
      _gathering = false;
      for (final st in _gathered) {
        st.seenPass = _pass;
      }
      _gathered.clear();
      _placing = _pass;
    }
  }

  double _lastZoom = 0;

  final CollisionBoxes _boxes = CollisionBoxes();

  /// Labels of different sources keep clear of each other, as MapLibre's
  /// `crossSourceCollisions`. Off, each source's labels only mind their
  /// own, and the app's reserved areas.
  bool crossSourceCollisions = true;
  late final RoadLabels _roads = RoadLabels(_view, _boxes);
  late final LabelPainter _painter = LabelPainter(_view, _style);
  late final LabelTextPainter _text = LabelTextPainter(
    _view,
    _roads,
    _style,
    glyphs,
  );
  late final PointLabels _points = PointLabels(_view, _boxes, _roads, _style)
    ..hidden = _behindBuilding;
  late final RoadPlacement _road = RoadPlacement(
    _view,
    _boxes,
    _roads,
    _points,
    _style,
  );
  late final LabelOrder _order = LabelOrder(_view, _style);

  /// Road names follow bends. Off, a name is only written where the road is
  /// straight enough to carry it.
  bool get curvedRoads => _roads.curved;
  set curvedRoads(bool value) {
    if (value == _roads.curved) return;
    _roads.curved = value;
    clear();
  }

  double _placedTilt = 0;

  /// Whether the map turned or tilted since the last placement.
  bool _turning = false;

  /// While the zoom is changing a label's image is stretched further before
  /// it is drawn again, and sharpened once the zoom rests.
  bool _zooming = false;
  int lastRasterMicros = 0;
  int get stateCount => _stateCount;
  int _stateCount = 0;

  /// The names of places on the map as last placed, the most important first,
  /// at most [most] of them: not those along roads, nor of layers [skips]
  /// says, nor what is no word, as a road's number.
  List<String> placeNames(int most, {required bool Function(String) skips}) {
    final placed = [
      for (final st in _allStates)
        if (st.candidate case final TileLabel c
            when st.placed &&
                st.seenPass >= _pass &&
                st.showText &&
                c.tile.line == null &&
                !skips(symbols[c.tile.layer].id))
          st,
    ]..sort((a, b) => a.placeOrder.compareTo(b.placeOrder));
    final names = <String>{};
    for (final st in placed) {
      final name = plainText(st.candidate.text).replaceAll(_breaks, ' ').trim();
      if (_word.hasMatch(name)) names.add(name);
      if (names.length == most) break;
    }
    return [...names];
  }

  static final _word = RegExp(r'\p{L}{2}', unicode: true);
  static final _breaks = RegExp(r'\s+');

  /// Every map label as last placed, for tools that compare placement with
  /// another renderer: its layer, text, icon, point as fractions of the
  /// world, what of it shows and its size against its image's.
  List<Map<String, Object?>> debugLabels(StyleSheet sheet) => [
    for (final st in _allStates)
      if (st.candidate case final TileLabel c)
        {
          'layer': sheet.symbols[c.tile.layer].id,
          'tileZ': (math.log(1 / c.tileSpan) / math.ln2).round(),
          'text': c.text,
          'icon': c.tile.icon,
          'x': c.worldX,
          'y': c.worldY,
          'placed': st.placed,
          'text_shown': st.placed && st.showText,
          'icon_shown': st.placed && st.showIcon,
          'order': st.placeOrder,
          'scale': st.scale,
          'anchor': _style.sideOf(st),
        },
  ];

  int get spriteCount => _sprites.length;

  int get shown => _allStates.where((s) => s.opacity > 0).length;

  /// The keys of the labels the last placement placed.
  @visibleForTesting
  Set<String> get placedKeys => {
    for (final st in _frameStates)
      if (st.placed) st.candidate.key,
  };

  /// The keys of the labels showing.
  @visibleForTesting
  Set<String> get shownKeys => {
    for (final st in _live)
      if (st.opacity > 0) st.candidate.key,
  };

  /// The largest size a label under this camera is drawn at.
  @visibleForTesting
  double get debugLargestText =>
      _frameStates.fold(0, (most, st) => math.max(most, st.placedSize));

  /// The colour and halo of the text of each label showing, by its key.
  @visibleForTesting
  Map<String, (int, int?)> get shownInks => {
    for (final st in _live)
      if (st.sprite case final sprite?)
        st.candidate.key: (sprite.ink.$1, sprite.ink.$2),
  };

  /// The state [c] carries on from. A key names a text in a coarse cell of
  /// the world, so a place keeps its state as it shifts a little between
  /// zoom levels; within the cell, states are told apart by distance, as
  /// MapLibre's cross tile index does, so two places of one name both show.
  /// Null when another tile's copy of the same label came first this pass.
  @apart
  LabelState? _stateFor(LabelCandidate c, double world) {
    final last = c.state;
    if (last != null &&
        !last.gone &&
        identical(last.by, this) &&
        identical(last.candidate, c)) {
      return last.seenPass == _placing ? null : last;
    }
    const near = _sameLabelPx * _sameLabelPx;
    final same = _states[c.key] ??= [];
    for (final st in same) {
      if (_sameTileApart(st.candidate, c)) continue;
      final dx = (st.candidate.worldX - c.worldX) * world;
      final dy = (st.candidate.worldY - c.worldY) * world;
      if (dx * dx + dy * dy > near) continue;
      return st.seenPass == _placing ? null : st;
    }
    final made = LabelState(c, this);
    same.add(made);
    _stateCount++;
    return made;
  }

  /// Whether [a] and [b] are two features of one tile, which are never the
  /// same label however close: MapLibre only joins copies across tiles.
  static bool _sameTileApart(LabelCandidate a, LabelCandidate b) =>
      a is TileLabel &&
      b is TileLabel &&
      !identical(a.tile, b.tile) &&
      a.tileX == b.tileX &&
      a.tileY == b.tileY &&
      a.tileSpan == b.tileSpan;

  /// How far apart in pixels two labels of one text in one cell may be and
  /// still be the same label.
  static const double _sameLabelPx = 3;

  /// Shapes and draws text with [fonts] from now on, where they cover it.
  void useGlyphs(GlyphFonts fonts) {
    glyphs.useFonts(fonts);
    clear();
  }

  bool get _glyphText => glyphs.pages != null;

  /// Has the fonts [labels] of a tile that just came need on their way, and
  /// the worker that draws them, before the labels are placed.
  void expect(List<BuiltLabel> labels) {
    if (!glyphs.fontsLeft) return;
    for (final label in labels) {
      final text = label.text;
      if (!needsFontShaping(text) && !text.runes.any(shapedByFont)) continue;
      glyphs.waitsForFonts();
      glyphs.pages?.start();
      return;
    }
  }

  /// Draws labels from the glyph ranges at [url], a style's `glyphs`,
  /// fetched with [config], as MapLibre draws them; from the font files
  /// when it is null. [onArrived] runs as each range lands.
  void useRanges(
    String? url,
    VmapNetworkOptions config,
    void Function() onArrived, {
    void Function(Object error)? onError,
    FetchBytes? fetch,
  }) {
    if (!glyphs.useRanges(
      url,
      config,
      onArrived,
      onError: onError,
      onMended: () {
        _sprites.clear();
        _drawTextAgain();
      },
      fetch: fetch,
    )) {
      return;
    }
    _style.rules = url == null ? LabelRules.vmap : LabelRules.mapLibre;
    clear();
  }

  /// The camera of the frame before, which [LabelView.still] compares.
  (double, ui.Offset, double)? _frameCamera;

  /// Lets go of the label images not drawn in the last pass.
  void trimMemory() {
    _sprites.drop(_pass);
    _drawTextAgain();
  }

  void _drawTextAgain() {
    _undressed = _untargeted = true;
    _aimWaited = _aimWaits;
  }

  /// Records each weighed label's boxes and draws them over the labels.
  bool get showCollisionBoxes => _points.debugBoxes != null;
  set showCollisionBoxes(bool value) {
    _points.debugBoxes = value ? [] : null;
    _placeAgain = true;
  }

  /// Draws again after Flutter took in a font, when it drew any label.
  void fontsChanged() {
    if (_sprites.usesFlutterText) clear();
  }

  void clear() {
    _sprites.clear();
    _painter.dropPins();
    for (final st in _allStates) {
      st.gone = true;
    }
    _states.clear();
    _went.clear();
    _stateCount = 0;
    _frameStates.clear();
    _live.clear();
    _fading.clear();
    _queue.clear();
    _gathering = false;
    _gathered.clear();
    _drawn.clear();
    _held = false;
    _undressed = _unordered = true;
    _placing = _pass;
    _placeAgain = true;
  }

  /// Whether the map has yet to show its first whole picture. Until then
  /// labels are placed in one go and show without fading while the camera
  /// stands, as MapLibre fades none before the map first comes to rest.
  bool first = false;

  /// Whether tiles of that first picture are still on their way. Labels are
  /// then placed for a few of them together, not anew for each.
  bool loading = false;
  static const int loadingIntervalMs = 250;

  /// Whether the last frame left labels to be placed with later tiles.
  bool putOff = false;

  bool get _atOnce => first && _view.still;

  /// The time the placement under way may take in one frame.
  int _slice(int micros) => _atOnce ? 1000000 : micros;

  /// Returns true while another frame is needed: a fade is running, a label
  /// is waiting to be drawn, or the camera moved since labels were last placed.
  bool paint(
    ui.Canvas canvas,
    MapFrame camera, {
    required Iterable<List<LabelCandidate>> sources,
    required int sourcesKey,
    required int background,
    required double dt,
    required int rasterBudgetMicros,
    required bool zooming,
    Terrain? terrain,
    SdfText? sdf,
    double styleNowMs = 0,
  }) {
    lastPlaceMicros = 0;
    putOff = false;
    _style.context.nowMs = styleNowMs;
    final MapFrame(:zoom, :origin, :size, :view) = camera;
    _view.frame(camera, terrain);
    final world = _view.world;
    // Text is drawn by the renderer as distance fields where it can, on
    // the unturned screen of a projected view.
    final fieldGlyphs = glyphs.fields;
    final sdfText = _view.sdf = fieldGlyphs != null ? sdf : null;
    _sprites.drawsFields = sdfText != null;
    sdfText?.begin(size, camera.devicePixelRatio, fieldGlyphs!, view);
    final tilt = Object.hash(view.pitch, view.bearing, view.roll).toDouble();
    if (_zooming && !zooming) _placeAgain = true;
    _zooming = zooming;
    _view.moving = zooming;
    final frameKey = (zoom, origin, tilt);
    _view.still = frameKey == _frameCamera;
    _frameCamera = frameKey;
    _crowds = _view.still || dt <= 0
        ? 1
        : math
              .pow(2, ((_lastZoom - zoom) / dt * _aheadSeconds).clamp(0, 1.25))
              .toDouble();
    final nowMs = _nowMs = clock.elapsedMilliseconds;
    final started = clock.elapsedMicroseconds;
    final moved =
        zoom != _placedZoom ||
        origin != _placedOrigin ||
        tilt != _placedTilt ||
        sourcesKey != _placedSourcesKey;
    // A frame after the camera stops puts the labels back on the pixels.
    var pending = !_view.still;
    if (_leaned && _view.still && _placing == _pass) {
      _leaned = false;
      _placeAgain = true;
    }
    // At rest names need no more room than they take.
    if (_boxes.spread != 1 && _view.still && _placing == _pass) {
      _placeAgain = true;
    }
    if (_placing != _pass) {
      final t0 = clock.elapsedMicroseconds;
      _placeSome(size);
      lastPlaceMicros = clock.elapsedMicroseconds - t0;
      _placedInMs = nowMs - _placedAtMs;
      pending = true;
    } else if (_aimWaited > 0) {
      // What the last one found is shown before another starts.
      pending = true;
    } else if (moved &&
        !_placeAgain &&
        loading &&
        _atOnce &&
        nowMs - _placedAtMs < loadingIntervalMs) {
      putOff = true;
    } else if (moved || _placeAgain) {
      // Zooming out crowds labels, so the sooner the further out it is.
      final out = zooming ? (_placedZoom - zoom) / 0.4 : 0.0;
      final interval = _view.still || out > 1
          ? _placementIntervalMs
          : _movingIntervalMs * (1 - math.max(0, out)) + _placedInMs;
      if (_atOnce || nowMs - _placedAtMs >= interval) {
        final t0 = clock.elapsedMicroseconds;
        _turning = tilt != _placedTilt;
        _place(sources, zoom, world, origin, size);
        lastPlaceMicros = clock.elapsedMicroseconds - t0;
        _placedAtMs = nowMs;
        _placedInMs = 0;
        _placedZoom = zoom;
        _placedOrigin = origin;
        _placedTilt = tilt;
        _placedSourcesKey = sourcesKey;
        if (_placeAgain || _placing != _pass) pending = true;
      } else {
        pending = true;
      }
    }
    if (_unasked.isNotEmpty && _placing == _pass && !_placeAgain) {
      if (!_view.still) {
        _placeAgain = true;
      } else if (lastPlaceMicros == 0) {
        _askOn();
      }
      pending = true;
    }

    var rasterized = 0;
    final rasterStart = clock.elapsedMicroseconds;
    final still = _view.still;
    final rasterMicros = still
        ? math.max(
            rasterBudgetMicros,
            rasterBudgetMicros * _stillScale - (rasterStart - started),
          )
        : rasterBudgetMicros;
    bool timeUp() =>
        !_atOnce && clock.elapsedMicroseconds - rasterStart > rasterMicros;
    final layoutZoom = zoom - 1 + zoomOffset;
    if (_dressedZoom != layoutZoom.floorToDouble()) {
      _dressedZoom = layoutZoom.floorToDouble();
      _undressed = true;
    }
    // The frame that ends a placement on the move already works out and lays
    // down what shows, so new labels are drawn in the one after it.
    final dressing =
        _undressed &&
        (still ||
            ((lastPlaceMicros == 0 || _placing != _pass) &&
                (!_untargeted || _aimWaited < _aimWaits)));
    if (_undressed && !dressing) pending = true;
    if (dressing) _undressed = false;
    for (final st in dressing ? _frameStates : const <LabelState>[]) {
      if (st.sprite?.dropped ?? false) {
        st
          ..sprite = _sprites[_style.spriteKey(st)]
          ..resize = false;
      }
      if (!st.placed || st.seenPass < _pass) continue;
      if (!st.candidate.hasText || !st.showText) continue;
      final key = _style.spriteKey(st);
      if (st.sprite != null && !st.resize && st.spriteKey == key) continue;
      var cached = _sprites[key];
      if (identical(cached, st.sprite)) cached = null;
      if (cached == null &&
          ((!still && lastPlaceMicros > _heavyPlaceMicros) ||
              (rasterized > 0 && timeUp()))) {
        pending = _undressed = true;
        break;
      }
      final resized = st.sprite != null;
      if (!_dress(st, key, cached, layoutZoom, background)) {
        _undressed = true;
        continue;
      }
      if (cached == null) {
        rasterized++;
        if (resized) {
          work.resized++;
          // The one it had is gone, for every label that shares it.
          _aimWaited = _aimWaits;
        }
      }
      st
        ..resize = false
        ..roadFitKey = -1;
      pending = true;
    }

    // A label turned away on its guessed size is drawn too, so the next
    // placement weighs it at its real one, as MapLibre lays out every
    // label before placing any.
    if (!pending || still) {
      for (final st in _frameStates) {
        if (st.placed || st.seenPass < _pass || st.sprite != null) continue;
        if (!st.weighed || !st.candidate.hasText) continue;
        if (timeUp()) {
          pending = true;
          break;
        }
        final key = _style.spriteKey(st);
        if (!_dress(st, key, _sprites[key], layoutZoom, background)) continue;
        pending = true;
        rasterized++;
      }
    }

    lastRasterMicros = clock.elapsedMicroseconds - rasterStart;
    work.rasterized += rasterized;
    _lastZoom = zoom;
    final styleZoom = zoom - 1 + zoomOffset;
    _style.layoutZoom = styleZoom.floorToDouble();
    var animating = pending;
    if (_rangesChanged(styleZoom)) _untargeted = true;
    // On the move what a placement found is weighed, drawn and shown in
    // frames of their own.
    final busy =
        !still &&
        _live.isNotEmpty &&
        (rasterized > 0 || (lastPlaceMicros > 0 && _placing == _pass));
    if (_untargeted && busy && _aimWaited < _aimWaits) {
      _aimWaited++;
      animating = true;
    } else if (_untargeted) {
      _aimWaited = 0;
      traced('vmap.labels.aim', () => _aim(styleZoom));
    }
    if (_fade(_atOnce ? 1 : dt / _fadeSeconds)) animating = true;
    if (view.pitch > 0) _dropPassed(_held ? _loose : _drawn);
    if (tilt != _orderedTilt && (still || _drawn.isEmpty)) _unordered = true;
    final onto = canvas;
    final again = traced(
      'vmap.labels.again',
      () => _drawAgain(onto, sdfText, view),
    );
    if (!again) {
      _drawn.removeWhere((st) {
        if (!st.drawn) st.held = false;
        return !st.drawn;
      });
    }
    final relaid = again && (_unordered || _unkept);
    if (_unordered) {
      _unordered = false;
      _checkAt = 0;
      _orderedTilt = tilt;
      _drawn.clear();
      for (final st in _live) {
        if (st.drawn) _drawn.add(st);
      }
      _order.sortForDrawing(_drawn);
    }
    final pages = glyphs.pages;
    if (relaid) sdfText!.recall();
    if (!again || relaid) {
      _held = !still && sdfText != null && pages != null && _drawn.isNotEmpty;
      _unkept = false;
      _loose.clear();
      _textLayer = -1 << 30;
      for (final st in _drawn) {
        if (relaid && st.held) {
          _carry(canvas, sdfText!, st, styleZoom);
          continue;
        }
        if (!st.drawn) continue;
        _style.stand(st.candidate);
        _grow(st, styleZoom);
        sdfText?.group = st.layered ? st.candidate.rank : 0;
        final first = sdfText?.queued ?? 0;
        _drawIcon(canvas, st, styleZoom);
        final next = sdfText?.queued ?? 0;
        _drawText(canvas, st);
        if (!_held) continue;
        final last = sdfText!.queued;
        st
          ..heldSize = _style.size(st.candidate, styleZoom)
          ..iconNumber = next > first ? first : -1
          ..iconPieces = next - first
          ..textNumber = last > next ? next : -1
          ..textPieces = last - next
          ..held = true
          ..checked = _pass;
        final pin = _pinOf(st) != null;
        if ((last == next && _wantsText(st)) ||
            (next == first && !pin && _hasIcon(st))) {
          st.held = false;
          _unkept = true;
          continue;
        }
        st.loose = pin || !_follows(sdfText, st);
        if (st.loose) _loose.add(st);
      }
      _heldBy = sdfText;
      _view.standAt(0);
      _heldFlat = _view.onFlatGround;
      _heldZoom = styleZoom;
      if (!again) _heldBearing = view.bearing;
    }
    _view.standAt(0);
    if (sdfText != null) {
      final onto = canvas;
      canvas = traced(
        'vmap.labels.text',
        () => sdfText.end(onto, drawnBelow: _view.drewBelowText),
      );
      if (sdfText.loading) animating = true;
      _view.sdf = null;
    }
    if (pages != null) {
      pages.flush(canvas);
      if (pages.rasterizePending()) animating = true;
      if (pages.fields.pending > 0) animating = true;
      pages.endFrame();
    }
    final debugBoxes = _points.debugBoxes;
    if (debugBoxes != null) {
      _painter
        ..paintCollisionBoxes(canvas, debugBoxes)
        ..paintCollisionCircles(canvas, _road.debugCircles ?? const []);
    }
    return animating;
  }

  /// The labels showing, in the order they are drawn, kept from frame to
  /// frame until a label comes or goes.
  final List<LabelState> _drawn = [];
  double _orderedTilt = double.nan;

  /// Those on their way to being shown or gone.
  final List<LabelState> _fading = [];

  /// Whether the labels' targets are to be worked out again, and the layers
  /// whose zooms the map was in when they were.
  bool _untargeted = true;

  /// For how many frames that has waited for work of other kinds, and the
  /// most it does.
  int _aimWaited = 0;
  static const _aimWaits = 2;
  final List<bool> _inRange = [];

  /// Whether the map entered or left the zooms of a layer since it was last
  /// asked.
  bool _rangesChanged(double styleZoom) {
    var changed = _inRange.length != symbols.length;
    if (changed) _inRange.length = 0;
    for (var i = 0; i < symbols.length; i++) {
      final layer = symbols[i];
      final now = styleZoom >= layer.minZoom && styleZoom < layer.maxZoom;
      if (i == _inRange.length) {
        _inRange.add(now);
      } else if (_inRange[i] != now) {
        _inRange[i] = now;
        changed = true;
      }
    }
    return changed;
  }

  /// Works out which labels are to show, as the last finished placement has
  /// it: the one under way changes nothing before it ends.
  @apart
  void _aim(double styleZoom) {
    final placing = _placing != _pass;
    _untargeted = placing;
    if (!placing && _relisted) {
      _relisted = false;
      _unordered = true;
      // Here, as labels on their way out are drawn from theirs until below.
      _sprites.trim(_pass);
    }
    work.statesWalked += _live.length;
    var kept = 0;
    for (final st in _live) {
      final seen = st.seenPass >= _pass;
      if (st.sprite?.dropped ?? false) {
        st.sprite = _sprites[_style.spriteKey(st)];
      }
      if (!placing) {
        final shows =
            seen &&
            st.placed &&
            !st.guessed &&
            (st.sprite != null || !_wantsText(st));
        if (shows != st.shows) {
          st.changedAt = _nowMs;
          if (!shows && !_view.still) _wentNow(st);
        }
        st.shows = shows;
      }
      st.leaving = !seen || !_style.inRange(st.candidate, styleZoom);
      st.target = !st.leaving && st.shows ? 1 : 0;
      if (st.opacity != st.target) {
        if (!st.fading) _fading.add(st);
        st.fading = true;
      } else if (st.target == 0) {
        st.live = false;
        continue;
      }
      _live[kept++] = st;
    }
    _live.length = kept;
  }

  /// Fades labels by [step] towards what they are to be; false when none
  /// is on its way.
  @apart
  bool _fade(double step) {
    var kept = 0;
    _faded.clear();
    var left = false;
    for (final st in _fading) {
      if (st.gone) continue;
      if (st.opacity < st.target) {
        st.opacity = math.min(1, st.opacity + step);
      } else if (st.opacity > st.target) {
        st.opacity = math.max(
          0,
          st.opacity - (st.leaving || _crowds > 1.2 ? step * 3 : step),
        );
      }
      _faded.add(st);
      if (st.drawn != st.opacity > 0) {
        st.drawn = st.opacity > 0;
        // One that went stays among those kept, unseen, until others come.
        if (st.drawn) _unordered = true;
      }
      if (st.opacity != st.target) {
        _fading[kept++] = st;
        continue;
      }
      st.fading = false;
      if (st.opacity == 0) {
        st.live = false;
        left = true;
      }
    }
    _fading.length = kept;
    if (left) _live.removeWhere((st) => !st.live);
    return kept > 0;
  }

  /// How near the camera a label may come, over the distance to the middle
  /// of the screen: the ground there is far below the screen, and a label's
  /// size grows without end on the way to the camera.
  static const _nearest = 0.05;

  /// Takes those of [labels] the camera has flown past off the screen, until
  /// a placement shows them again. The renderer does so for those it keeps.
  void _dropPassed(List<LabelState> labels) {
    for (final st in labels) {
      _view
        ..standAt(0)
        ..project(st.worldX, st.worldY);
      if (_view.depth >= _nearest) continue;
      st
        ..opacity = 0
        ..drawn = false;
    }
  }

  /// Those whose opacity changed this frame.
  final List<LabelState> _faded = [];

  /// Whether the renderer keeps all that is drawn, so a frame that only
  /// moves the camera queues nothing but the [_loose] labels, which do not
  /// lie or stand on the flat ground: what it was queued with and through,
  /// and how many degrees the map may turn before names that then read
  /// backwards are looked for again.
  bool _held = false, _heldFlat = false;

  /// Whether a label shown could not be kept, as its text or its icon is
  /// still on its way or goes on the canvas.
  bool _unkept = false;
  final List<LabelState> _loose = [];
  SdfText? _heldBy;
  double _heldZoom = -1, _heldBearing = 0;
  static const double _heldTurn = 3;

  /// Has [sdf] draw what it keeps, the labels moved, faded and sized as they
  /// are now. False when it does not keep them all.
  @apart
  bool _drawAgain(ui.Canvas canvas, SdfText? sdf, MapView view) {
    final styleZoom = _lastZoom - 1 + zoomOffset;
    if (_view.onFlatGround != _heldFlat) return false;
    if (!_held || _view.still || sdf == null || !identical(sdf, _heldBy)) {
      return false;
    }
    if (!sdf.again()) return false;
    final zoomed = styleZoom != _heldZoom;
    final turned = (view.bearing - _heldBearing).abs() > _heldTurn;
    final all = zoomed || turned;
    final world = math.pow(2, styleZoom - _heldZoom).toDouble();
    var pinned = false;
    var layer = -1;
    double? shared;
    for (final st in all ? _drawn : _loose) {
      if (!st.held) continue;
      if (!st.drawn) {
        _refade(sdf, st);
        st.held = false;
        continue;
      }
      if (all && !st.loose && !(turned && _text.turnsOver(st))) {
        if (!zoomed) continue;
        if (st.drawLayer != layer) {
          layer = st.drawLayer;
          shared = layer < symbols.length
              ? _style.sharedSize(symbols[layer], styleZoom)
              : null;
        }
        final size = shared ?? _style.size(st.candidate, styleZoom);
        final grown = st.heldSize > 0 ? size / st.heldSize : 1.0;
        st.heldSize = size;
        st.drift *= grown / world;
        // An icon fitted to its text is stretched anew with it.
        final fitted =
            grown != 1 &&
            st.iconPieces > 0 &&
            (_style.symbolOf(st.candidate)?.textFit ?? false);
        if (!fitted &&
            (st.curve == null ||
                (st.drift - 1).abs() < GroundTextPainter.zoomingDrift)) {
          if (st.textPieces > 0) sdf.grow(st.textNumber, grown, world);
          if (st.iconPieces > 0) sdf.grow(st.iconNumber, 1, world);
          continue;
        }
      }
      if (st.pin != null && _pinOf(st) != null) pinned = true;
      if (!_replace(canvas, sdf, st, styleZoom)) return _requeue(sdf);
    }
    for (final st in _faded) {
      if (!st.held || (st.drawn && st.loose)) continue;
      _refade(sdf, st);
      if (!st.drawn) st.held = false;
    }
    if (!_unordered && !_untargeted && !_check(canvas, sdf, styleZoom)) {
      return _requeue(sdf);
    }
    if (pinned && !_unordered) {
      for (final st in _loose) {
        if (!st.drawn || _pinOf(st) == null) continue;
        _style.stand(st.candidate);
        _drawIcon(canvas, st, styleZoom);
      }
    }
    _heldZoom = styleZoom;
    if (turned) _heldBearing = view.bearing;
    return true;
  }

  /// Gives [sdf] kept label [st] as it is now in place of what it was. One
  /// with other pieces is to be queued afresh. False when that spoiled what
  /// is kept of others.
  bool _replace(ui.Canvas canvas, SdfText sdf, LabelState st, double zoom) {
    _style.stand(st.candidate);
    _grow(st, zoom);
    final pin = _pinOf(st) != null;
    if (st.textPieces > 0 != _wantsText(st) ||
        st.iconPieces > 0 != (!pin && _hasIcon(st))) {
      st.held = false;
      _unordered = true;
      return true;
    }
    if (st.iconPieces > 0) {
      sdf.replace(st.iconNumber);
      _drawIcon(canvas, st, zoom);
      if (sdf.queued != st.iconNumber + st.iconPieces) return false;
    }
    if (st.textPieces > 0) {
      sdf.replace(st.textNumber);
      _drawText(canvas, st);
      if (sdf.queued != st.textNumber + st.textPieces) return false;
    }
    if (sdf.takeUnlike()) {
      st.held = false;
      _unordered = true;
    }
    return true;
  }

  /// Gives the renderer a few of the labels it keeps as the last placement
  /// left them, which may have moved them about their points.
  bool _check(ui.Canvas canvas, SdfText sdf, double zoom) {
    var left = _checks;
    while (_checkAt < _drawn.length && left > 0) {
      final st = _drawn[_checkAt++];
      // One turned away goes as it was, not as it failed to fit.
      if (st.checked == _pass || !st.held || st.target == 0) continue;
      st.checked = _pass;
      left--;
      if (!_replace(canvas, sdf, st, zoom)) return false;
      if (!st.held) continue;
      st.heldSize = _style.size(st.candidate, zoom);
      final loose = _pinOf(st) != null || !_follows(sdf, st);
      if (loose && !st.loose) _loose.add(st);
      if (!loose && st.loose) _loose.remove(st);
      st.loose = loose;
    }
    return true;
  }

  int _checkAt = 0;
  static const _checks = 24;

  /// Queues kept label [st] again as it is.
  void _carry(ui.Canvas canvas, SdfText sdf, LabelState st, double zoom) {
    if (_pinOf(st) != null) {
      _style.stand(st.candidate);
      _drawIcon(canvas, st, zoom);
    }
    final icon = sdf.queued;
    for (var n = 0; n < st.iconPieces; n++) {
      sdf.carry(st.iconNumber + n);
    }
    if (st.iconPieces > 0) st.iconNumber = icon;
    final text = sdf.queued;
    for (var n = 0; n < st.textPieces; n++) {
      sdf.carry(st.textNumber + n);
    }
    if (st.textPieces > 0) st.textNumber = text;
    if (st.loose) _loose.add(st);
  }

  static void _refade(SdfText sdf, LabelState st) {
    for (var n = 0; n < st.textPieces; n++) {
      sdf.fade(st.textNumber + n, st.opacity);
    }
    for (var n = 0; n < st.iconPieces; n++) {
      sdf.fade(st.iconNumber + n, st.opacity * st.iconOpacity);
    }
  }

  /// Whether all that is kept of [st] lies or stands on the ground.
  static bool _follows(SdfText sdf, LabelState st) {
    for (var n = 0; n < st.textPieces; n++) {
      if (!sdf.follows(st.textNumber + n)) return false;
    }
    for (var n = 0; n < st.iconPieces; n++) {
      if (!sdf.follows(st.iconNumber + n)) return false;
    }
    return true;
  }

  bool _requeue(SdfText sdf) {
    sdf.restart();
    return false;
  }

  static bool _wantsText(LabelState st) => st.candidate.hasText && st.showText;

  /// The pin drawn in place of [st]'s icon.
  VmapPin? _pinOf(LabelState st) =>
      st.showIcon && _points.pins != null ? st.pin : null;

  bool _hasIcon(LabelState st) =>
      st.icon != null && st.showIcon && _style.sheet != null;

  /// The layer the text drawn last on the canvas belongs to.
  int _textLayer = 0;

  @apart
  void _drawIcon(ui.Canvas canvas, LabelState st, double styleZoom) {
    if (_pinOf(st) case final pin?) {
      _painter.paintPin(canvas, st, pin, _points.pins!);
      return;
    }
    if (!_hasIcon(st)) return;
    final icon = st.icon!;
    if (_textLayer != LabelOrder.layerOf(st.candidate)) {
      glyphs.pages?.flush(canvas);
    }
    final symbol = _style.symbolOf(st.candidate);
    _painter.paintIcon(
      canvas,
      st,
      icon,
      _style.sheet!,
      symbol,
      icon.sdf && symbol != null ? _style.bound(st.candidate, styleZoom) : null,
    );
  }

  @apart
  void _drawText(ui.Canvas canvas, LabelState st) {
    final sprite = st.sprite;
    if (sprite == null || !_wantsText(st)) return;
    _text.paintText(canvas, st, sprite);
    _textLayer = LabelOrder.layerOf(st.candidate);
  }

  /// Gives [sprite], shared by the labels of [c]'s text, the ink its layer
  /// has at [styleZoom]. False when it has to be drawn anew for that.
  @apart
  bool _inked(LabelSprite sprite, LabelCandidate c, double styleZoom) {
    final ink = _style.sharedInk(c, styleZoom);
    if (ink == null || ink == sprite.ink) return true;
    _held = false;
    return sprite.recolour(ink);
  }

  /// Gives [st] the sprite [cached], else one drawn now for [key] at
  /// [zoom]; false while its glyph ranges are on their way, whose arrival
  /// repaints. A label given its sprite is placed again at its real size,
  /// and then faded in: frames are still needed with nothing else moving.
  @apart
  bool _dress(
    LabelState st,
    String key,
    LabelSprite? cached,
    double zoom,
    int background,
  ) {
    if (cached != null && !_inked(cached, st.candidate, zoom)) cached = null;
    final sprite = cached ?? _rasterize(st, zoom, background);
    if (sprite == null) return false;
    if (st.sprite == null && st.opacity == 0) {
      st.guessed = _style.symbolOf(st.candidate)?.hasSides ?? false;
    }
    st
      ..sprite = sprite
      ..spriteKey = key;
    if (st.placed && !st.guessed && !_view.still) _enliven(st);
    _placeAgain = true;
    st.checked = -1;
    _checkAt = 0;
    _untargeted = true;
    return true;
  }

  @apart
  void _enliven(LabelState st) {
    if (st.live) return;
    st.live = true;
    _live.add(st);
  }

  bool _namesHide(LabelCandidate c) =>
      c.road != null && (_style.symbolOf(c)?.hiddenByBuildings ?? false);

  static bool _marker(LabelCandidate c) =>
      c.point?.tile.icon.isNotEmpty ?? false;

  /// Labels a tilted map would shrink below this are left out, as MapLibre
  /// does (`collision_index.ts`, `perspectiveRatioCutoff`).
  static const _perspectiveCutoff = 0.6;

  /// Labels it would grow past this lie beside or behind the camera, where
  /// the globe turning flat can still put them on the screen. Ground in view
  /// comes to less than half of it.
  static const _tooNear = 8.0;

  /// Whether the name of a road, at the point just projected, is one that
  /// [LabelRules.lostToTilt] leaves out.
  bool _lostToTilt(LabelCandidate c, double styleZoom, double slant) =>
      c.road != null &&
      (_style.symbolOf(c)?.textOnGround ?? false) &&
      _style.rules.lostToTilt(
        _style.size(c, styleZoom),
        _view.ratio,
        slant,
        shown: c.state?.placed ?? false,
      );

  /// Grows or shrinks [st] to its text size in this frame, as MapLibre's
  /// shaders size labels by the zoom and the distance in each frame, where
  /// placement weighed it at the size of its last pass: its text, the part
  /// of its offset that grows with the text, and its icon, with the text
  /// when fitted to it and else with the distance.
  @apart
  void _grow(LabelState st, double styleZoom) {
    if (st.placedSize <= 0) return;
    _view.project(st.worldX, st.worldY);
    final perspective = _view.ratio;
    final size = _style.size(st.candidate, styleZoom) * perspective;
    if (size == st.placedSize || size <= 0) return;
    final k = size / st.placedSize;
    final symbol = _style.symbolOf(st.candidate);
    final i = symbol?.textFit ?? false
        ? k
        : (symbol?.iconKeepsSize ?? false) && !(st.icon?.sdf ?? false)
        ? 1.0
        : perspective / st.perspective;
    st
      ..scale *= k
      ..dx = st.moveX + (st.dx - st.moveX) * k
      ..dy = st.moveY + (st.dy - st.moveY) * k
      ..roadLift *= k
      ..iconScale *= i
      ..iconW *= i
      ..iconH *= i
      ..iconDx = st.iconMoveX + (st.iconDx - st.iconMoveX) * i
      ..iconDy = st.iconMoveY + (st.iconDy - st.iconMoveY) * i
      ..placedSize = size
      ..perspective = perspective;
  }

  /// Decides which labels show for this camera. Labels without an image yet
  /// are placed by an estimated size and drawn once rasterized.
  @apart
  void _place(
    Iterable<List<LabelCandidate>> sources,
    double zoom,
    double world,
    ui.Offset origin,
    ui.Size size,
  ) {
    _placing = _pass + 1;
    _boxes.spread = _crowds;
    _placeAgain = _answered = false;
    _unasked.clear();
    occlusion.startPass(scale: _view.still ? _stillScale : 1);
    _passView = _view.held();
    _moving = !_view.still;
    _points.anew = _atOnce;
    _leaned = false;
    _toGather = [...sources];
    _gatherList = _gatherAt = 0;
    _gathered.clear();
    _gathering = true;
    _queue.clear();
    _queueAt = 0;
    _considered = 0;
    _fitKey = (zoom * 3).round();
    _queueZoom = zoom;
    _placeSome(size);
  }

  /// Gathers the labels that may show, until [until] if given;
  /// false while some are left.
  @apart
  bool _gather(ui.Size size, double styleZoom, int? until) {
    final world = _view.world;
    final states = _gathered;
    // As MapLibre's viewportPadding: its collision grid reaches this far
    // past the screen, and a label whose box reaches into it is placed.
    const margin = 100.0;
    var weighed = 0;
    // A road name drawn as an image is not laid on tilted ground.
    final tilted = _view.tilted;
    final noRoads = !_glyphText && (tilted.pitch > 0 || tilted.globe != null);
    final slant = math.cos(tilted.pitch * math.pi / 180);
    final tooFlat = _style.rules.leastRoadHeight > 0 && tilted.pitch > 0;
    for (; _gatherList < _toGather.length; _gatherList++, _gatherAt = 0) {
      final list = _toGather[_gatherList];
      while (_gatherAt < list.length) {
        if (until != null &&
            ++weighed & 31 == 0 &&
            clock.elapsedMicroseconds > until) {
          return false;
        }
        final c = list[_gatherAt++];
        if (!_style.inRange(c, styleZoom)) continue;
        _style.stand(c);
        _view.project(c.worldX, c.worldY);
        _view.standAt(0);
        final sx = _view.x;
        final sy = _view.y;
        if (_view.ratio < _perspectiveCutoff || _view.ratio > _tooNear) {
          continue;
        }
        if (!_style.passesCamera(c)) continue;
        if (noRoads && c.road != null) continue;
        if (tooFlat && _lostToTilt(c, styleZoom, slant)) continue;
        if (sx < -margin ||
            sy < -margin ||
            sx > size.width + margin ||
            sy > size.height + margin) {
          final reach = margin + _style.reach(c, styleZoom);
          if (sx < -reach ||
              sy < -reach ||
              sx > size.width + reach ||
              sy > size.height + reach) {
            continue;
          }
        }
        final st = _stateFor(c, world);
        if (st == null) continue;
        if (!st.glyphsAsked && st.sprite == null && c.hasText) {
          st.glyphsAsked = _askGlyphs(c);
        }
        c.state = st;
        // A road's sign off the screen gives way to its next one on it.
        final away =
            c is TileLabel &&
            c.tile.spaced &&
            c.hasText &&
            (sx < 0 || sy < 0 || sx > size.width || sy > size.height);
        st
          ..seenPass = _placing
          ..seenPerspective = _view.ratio
          ..fresh = _lately(st, shown: true)
          ..iconOnGround = _style.symbolOf(c)?.iconOnGround ?? false
          ..candidate = c
          // Ties keep the order the tiles list them in, as MapLibre
          // places features.
          ..rank =
              c.rank -
              (away
                  ? -_style.rules.placedLead
                  : st.placed && !_points.anew
                  ? _style.rules.placedLead
                  : 0)
          ..listed = states.length;
        states.add(st);
      }
    }
    return true;
  }

  /// Orders what was gathered and clears the screen for it to be placed on.
  @apart
  void _startPlacing(ui.Size size) {
    _toGather = const [];
    _order.sortForPlacement(
      _gathered,
      byTile: _style.rules.placesByTile,
      keepPlaced: _turning,
    );
    _boxes
      ..clear()
      ..group = 0
      ..twin = 0
      ..grid = (-100, -100, size.width + 100, size.height + 100);
    _points.debugBoxes?.clear();
    _road.debugCircles = _points.debugBoxes == null ? null : <double>[];
    _roads.startPass();
    _points.startPass();
    _queue.addAll(_gathered);
  }

  /// Places the labels of the placement under way until a frame's share of
  /// time is spent, and finishes it once all are placed: only then do the
  /// labels it left out start to fade.
  void _placeSome(ui.Size size) {
    // A map at rest, or one that shows no label yet, is not made to wait.
    final hurried = _view.still || _live.isEmpty;
    final until =
        clock.elapsedMicroseconds +
        _slice(
          _view.still
              ? _restSliceMicros
              : hurried
              ? _placeSliceMicros
              : _movingSliceMicros,
        );
    _view.through(_passView!, () => _placeUntil(size, until, hurried));
  }

  @apart
  void _placeUntil(ui.Size size, int until, bool hurried) {
    final zoom = _queueZoom, fitKey = _fitKey;
    final styleZoom = zoom - 1 + zoomOffset;
    _style.layoutZoom = styleZoom.floorToDouble();
    if (_gathering) {
      if (!_gather(size, styleZoom, hurried ? null : until)) return;
      _gathering = false;
      _startPlacing(size);
      if (hurried) {
        until =
            clock.elapsedMicroseconds +
            _slice(_view.still ? _restSliceMicros : _placeSliceMicros);
      }
    }
    var considered = _considered;
    final globe = _view.tilted.globe;
    final leastFacing = globe == null
        ? 0.0
        : _style.rules.leastFacing *
              globe.transition *
              math.cos(globe.view.pitch * math.pi / 180);
    while (_queueAt < _queue.length) {
      if (clock.elapsedMicroseconds > until) {
        _considered = considered;
        _view.standAt(0);
        return;
      }
      final order = _queueAt, st = _queue[_queueAt++];
      st
        ..placeOrder = order
        ..weighed = false
        ..guessed = false
        ..perspective = st.seenPerspective;
      // One that went a moment ago does not come straight back.
      if (_lately(st, shown: false) || _copyWent(st)) {
        st.placed = false;
        continue;
      }
      final c = st.candidate;
      _style.stand(c);
      _boxes
        ..group = crossSourceCollisions || c is! TileLabel
            ? 0
            : symbols[c.tile.layer].source + 1
        ..twin = _twin(c)
        // MapLibre's 16 tile units to the pixel, seen through the tilt.
        ..quantum = _style.rules.quantizesPoints && c.point != null
            ? st.perspective / 16
            : 0;
      // Only labels that test for collisions count towards the cap: one
      // that may overlap anything and is ignored by everything costs
      // nothing to place.
      if (!_style.free(c) && ++considered > _maxConsidered) {
        st.placed = false;
        continue;
      }
      // Buildings hiding labels are worked out at sea level, which raised
      // ground would make flip from frame to frame; there hills hide them.
      // Buildings hide only markers: the name of an area or a street stays
      // up over the roofs, as on Apple's and Google's maps.
      if (_view.ground != null) {
        st.occluded = _view.behindHill(c.worldX, c.worldY);
      } else if (!_marker(c) && !_namesHide(c)) {
        st.occluded = false;
      }
      if (st.occluded && _view.ground != null) {
        st.placed = false;
        continue;
      }
      if (globe != null &&
          leastFacing > 0 &&
          globe.facing(c.worldX, c.worldY) < leastFacing) {
        st.placed = false;
        continue;
      }
      final road = c.road;
      _style.bind(c);
      final layer = _style.symbolOf(c);
      // As MapLibre keeps a point's padding in tile units, a tilted map's
      // distance grows and shrinks it with the label; a name along a line
      // is padded in pixels, as its collision circles are.
      final textPad =
          (layer?.textPadding ?? CollisionBoxes.defaultPad) *
          (road == null ? st.perspective : 1);
      final iconPad =
          (layer?.iconPadding ?? CollisionBoxes.defaultPad) * st.perspective;
      final fontSize = _style.size(c, styleZoom) * st.perspective;
      if (layer != null &&
          c is TileLabel &&
          c.tile.props != null &&
          c.hasText) {
        final ink = Object.hash(
          _style.ink(layer),
          asNumber(layer.haloBlur(_style.context)),
          '${c.tile.props?[formatKey]}',
        );
        if (ink != c.ink) {
          c
            ..ink = ink
            ..spriteKey = '${c.tile.layer}|${c.text}|$ink';
          st.sprite = null;
        }
      }
      if (st.sprite?.dropped ?? false) st.sprite = null;
      // As MapLibre, each writing mode the layer names is tried in turn
      // until one fits.
      final modes = road != null
          ? [_style.mayRunDown(c, layer) && _runsDown(st, road, fontSize)]
          : _style.mayBeVertical(c, layer)
          ? layer!.writingModes
          : const [false];
      for (final vertical in modes) {
        if (st.vertical != vertical) {
          st
            ..vertical = vertical
            ..sprite = null;
        }
        if (_placeIn(
          st,
          c,
          road,
          layer,
          styleZoom,
          fitKey,
          fontSize: fontSize,
          textPad: textPad,
          iconPad: iconPad,
        )) {
          break;
        }
      }
    }
    _view.standAt(0);
    _queue.clear();
    _frameStates
      ..clear()
      ..addAll(_gathered);
    _gathered.clear();
    for (final st in _frameStates) {
      if (st.placed) _enliven(st);
    }
    _passView = null;
    _undressed = _untargeted = _relisted = true;
    _pass = _placing;
    _stateCount = 0;
    _states.removeWhere((_, same) {
      same.removeWhere((st) => st.gone = st.seenPass != _pass && !st.live);
      _stateCount += same.length;
      return same.isEmpty;
    });
  }

  /// What [c] shares with its like in a layer that differs only in paint.
  @apart
  int _twin(LabelCandidate c) {
    if (c is! TileLabel) return 0;
    final layer = c.tile.layer, twins = symbols[layer].twins;
    if (twins == 0) return 0;
    _boxes.layer = layer;
    return Object.hash(twins, c.worldX, c.worldY, c.text) | 1;
  }

  /// Whether [st]'s name along [road] is to be written downwards. One that
  /// shows changes only once its text is there written the other way.
  @apart
  bool _runsDown(LabelState st, TileLabel road, double fontSize) {
    final sprite = st.sprite;
    final length = sprite == null
        ? road.text.runes.length * fontSize
        : sprite.textWidth * fontSize / sprite.fontSize;
    final before = st.vertical;
    final down = _roads.rises(road, length - fontSize);
    if (down == before || sprite == null) return down;
    st.vertical = down;
    final ready =
        _sprites[_style.spriteKey(st)] != null ||
        _rasterize(st, _queueZoom - 1 + zoomOffset, 0) != null;
    st.vertical = before;
    _style.bind(road);
    return ready ? down : before;
  }

  /// Whether a building hides the marker [st], asked only of one that
  /// would show. Past the time budget a label keeps what it had, and placing
  /// again asks the rest, until every label has its answer for this camera.
  @apart
  bool _behindBuilding(LabelState st) {
    if (st.fresh) return false;
    if (_view.ground != null) return false;
    final name = _namesHide(st.candidate);
    if (!name && !_marker(st.candidate)) return false;
    if (st.occludedFor != occlusion.view) {
      final c = st.candidate;
      final hidden = name
          ? occlusion.hidesName(_road.alongName(st))
          : occlusion.hides(c.worldX, c.worldY, st.roof);
      if (hidden == null) {
        _unasked.add(st);
      } else {
        st
          ..occluded = hidden
          ..occludedFor = occlusion.view;
      }
    }
    return st.occluded;
  }

  /// The labels the last placement ran out of time to ask buildings about.
  final List<LabelState> _unasked = [];
  static const _askMicros = 2000;

  /// Asks about [_unasked] on a map at rest, for up to [_askMicros] a
  /// frame. Labels are placed again only once all are answered, and only if
  /// an answer is not what its label was placed by.
  void _askOn() {
    occlusion.askOn(_askMicros);
    while (_unasked.isNotEmpty) {
      final st = _unasked.last;
      if (st.gone || st.occludedFor == occlusion.view) {
        _unasked.removeLast();
        continue;
      }
      final before = st.occluded, count = _unasked.length;
      _behindBuilding(st);
      final timeUp = _unasked.length > count;
      _unasked.removeLast();
      if (timeUp) return;
      if (st.occluded != before) _answered = true;
    }
    if (!_answered) return;
    _answered = false;
    _placeAgain = true;
    _placedAtMs = _nowMs - _placementIntervalMs;
  }

  bool _answered = false;

  /// Places [st] in its writing mode; true when it shows.
  @apart
  bool _placeIn(
    LabelState st,
    LabelCandidate c,
    TileLabel? road,
    SymbolLayer? layer,
    double styleZoom,
    int fitKey, {
    required double fontSize,
    required double textPad,
    required double iconPad,
  }) {
    final key = _style.spriteKey(st);
    if (st.spriteKey != key || st.sprite == null) {
      final made = _sprites[key];
      // Lines flush on another side take the same room, so they are weighed
      // by the image at hand: by a guess, the text could go back to the side
      // it came from, and from there here again, for ever.
      if (made != null ||
          st.sprite == null ||
          !_style.flushApart(layer, st.spriteKey, key)) {
        st
          ..sprite = made
          ..spriteKey = key;
      }
    }
    final sprite = st.sprite?..usedPass = _placing;
    st
      ..weighed = true
      ..scale = sprite == null ? 1 : fontSize / sprite.fontSize
      ..placedSize = fontSize
      ..moveX = 0
      ..moveY = 0;
    st.resize = sprite != null && !_inked(sprite, c, styleZoom)
        ? true
        : sprite is GlyphSprite
        ? false
        : _zooming
        ? st.scale < 0.7 || st.scale > 1.4
        : st.scale < 0.87 || st.scale > 1.15;
    final (width, height) = sprite == null
        ? st.guessSize(
            fontSize,
            maxWidth: road == null && layer != null
                ? layer.maxWidth
                : double.infinity,
          )
        : (sprite.textWidth * st.scale, sprite.textHeight * st.scale);
    final LabelSize size = (
      fontSize: fontSize,
      width: width,
      height: height,
      textPad: textPad,
      iconPad: iconPad,
    );

    final hadText = st.showText, hadIcon = st.showIcon;
    st
      ..placed = false
      ..groundFits = false
      ..showText = c.hasText
      ..showIcon = false;
    final placed = road != null
        ? _road.place(st, road, layer, sprite, size, styleZoom, fitKey)
        : _points.place(st, layer, size, _style.context..zoom = styleZoom);
    if (placed) {
      _showPlaced(st, sprite);
    } else if (st.opacity > 0) {
      // It fades out as it was, its icon with its text.
      st
        ..showText = hadText
        ..showIcon = hadIcon;
    }
    return placed;
  }

  /// Marks [st] placed in this pass, and keeps its image in use.
  @apart
  void _showPlaced(LabelState st, LabelSprite? sprite) {
    st.placed = true;
    sprite?.usedPass = _placing;
  }

  /// Asks for the glyph ranges [c]'s text is drawn from, leaving the
  /// style's context bound as it was, which the placement reads on.
  @apart
  bool _askGlyphs(LabelCandidate c) {
    final context = _style.context;
    final (props, state, zoom) = (context.props, context.state, context.zoom);
    final (text, fonts) = _textOf(c);
    context
      ..props = props
      ..state = state
      ..zoom = zoom;
    return _sprites.ask(
      text,
      fonts,
      format: _formatOf(c),
      shaped: c is TileLabel ? c.tile.shaped : null,
    );
  }

  /// [c]'s text as its layer shows it, and the fonts it names: for a
  /// marker's name, its own text in vmap's fonts.
  @apart
  (String, List<String>) _textOf(LabelCandidate c) {
    final symbol = _style.symbolOf(c);
    if (symbol == null) return (c.text, const []);
    final layout = _style.layoutContext(c);
    return (symbol.transformed(c.text, layout), symbol.fontStackAt(layout));
  }

  static List<Object?>? _formatOf(LabelCandidate c) =>
      c is TileLabel ? (c.tile.props?[formatKey] as List<Object?>?) : null;

  /// Draws the label once, in the look its layer gives it, or for a
  /// marker's name the look the app gives markers.
  @apart
  LabelSprite? _rasterize(LabelState st, double styleZoom, int background) {
    final c = st.candidate;
    final beside = c is MarkerName;
    final symbol = _style.symbolOf(c);
    final ui.TextAlign? align;
    final (label, fontStack) = _textOf(c);
    final double letterSpacing, maxWidth;
    if (symbol == null) {
      align = null;
      letterSpacing = 0;
      maxWidth = 9;
    } else {
      final layout = _style.layoutContext(c);
      letterSpacing = letterSpacingFor(label, symbol.letterSpacingAt(layout));
      maxWidth = symbol.maxWidthAt(layout);
      align = symbol.justifyAutoAt(layout)
          ? _style.autoJustify(st, symbol)
          : symbol.justifyAt(_style.layoutContext(c));
    }
    _style.context.zoom = styleZoom;
    _style.bind(c);
    final fontSize = _style.size(c, styleZoom) * st.perspective;
    final isRoad = c.road != null;
    final dark =
        (background >> 16 & 255) * 0.3 +
            (background >> 8 & 255) * 0.59 +
            (background & 255) * 0.11 <
        128;
    final int color;
    final int? halo;
    final double haloWidth;
    final int weight;
    if (symbol == null) {
      color = text.markerColor?.toARGB32() ?? (dark ? 0xFF58B9F5 : 0xFF006BB2);
      halo = background;
      haloWidth = 1.5;
      weight = text.markerWeight;
    } else {
      (color, halo, haloWidth) = _style.ink(symbol);
      weight = symbol.weight;
    }
    final rightToLeft = textIsRightToLeft(plainText(label));
    return _sprites.draw(
      _style.spriteKey(st),
      TextLook(
        text: label,
        fontSize: fontSize,
        color: color,
        halo: halo,
        haloWidth: haloWidth,
        haloBlur: symbol == null ? 0.0 : _style.haloBlur(symbol),
        weight: weight,
        italic: symbol?.italic ?? false,
        letterSpacing: letterSpacing,
        lineHeight: symbol?.lineHeight ?? _style.rules.lineHeight,
        // A marker's name hugs its marker: lines are flush on the side the
        // text starts from, which is the side the marker is on.
        align: !beside
            ? align ?? ui.TextAlign.center
            : (rightToLeft ? ui.TextAlign.right : ui.TextAlign.left),
        rightToLeft: rightToLeft,
        road: isRoad,
        layoutWidth: (isRoad ? 60.0 : maxWidth) * fontSize,
        fontFamily: text.fontFamily,
        fontFamilyFallback: text.fontFamilyFallback,
        fontStack: fontStack,
        format: _formatOf(c),
        vertical: st.vertical,
        lineShift: _style.lineShift(c),
      ),
      dpr: _view.devicePixelRatio,
      pass: _placing,
      shaped: c is TileLabel ? c.tile.shaped : null,
    );
  }
}
