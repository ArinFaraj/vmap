import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

import '../camera/view.dart';
import '../labels/sdf_text.dart';
import '../render/frame_planes.dart';
import '../text/glyphs/font_fields.dart';
import '../text/glyphs/glyph_pbf.dart';
import 'gpu_buffers.dart' show framesInFlight;
import 'gpu_device.dart';
import 'frame_show.dart' show TextPass;
import 'gpu_shim/gpu.dart' as gpu;
import 'make_texture.dart';
import 'pass_target.dart';
import 'sdf_atlas.dart';
import 'sdf_quad.dart';

/// Text from a style's glyph ranges drawn as MapLibre draws it: the
/// glyphs' distance fields packed into one atlas, each glyph a quad, its
/// edge and halo cut by MapLibre's `symbol_sdf` shader, into an image the
/// canvas lays where the labels go.
class SdfTextGpu implements SdfText {
  SdfTextGpu(this._device, this._library, {required this._guard});

  final GpuDevice _device;

  /// Runs the text's work on the GPU, answering [lost] when the device
  /// refuses it.
  final T Function<T>(T lost, T Function() draw) _guard;
  final gpu.ShaderLibrary _library;
  gpu.RenderPipeline? _pipeline;
  gpu.UniformSlot? _frameSlot, _fragmentFrameSlot, _glyphSlot, _spriteSlot;
  gpu.UniformSlot? _groundSlot, _labelSlot;
  bool _failed = false;

  final SdfAtlas _atlas = SdfAtlas();
  gpu.Texture? _atlasTexture;

  /// How often the atlas was emptied, and how many frames ago it was last.
  int _atlasNumber = 0, _sinceEmptied = 0;

  /// Frames a full atlas that cannot grow is kept before it is filled anew
  /// with what the screen shows then.
  static const _keptFull = 600;

  bool get _emptiesNext =>
      _atlas.full &&
      (_atlas.height < SdfAtlas.side || _sinceEmptied > _keptFull);

  /// The style's glyph ranges the atlas holds letters of.
  PbfGlyphs? _ranges;

  /// Makes room in a full atlas, and empties one of another style's letters,
  /// whose fonts had the same numbers, before anything of the frame is placed.
  /// The GPU may still be drawing from the old texture.
  void _makeRoom(PbfGlyphs glyphs) {
    _sinceEmptied++;
    final ranges = glyphs is FieldGlyphs ? glyphs.ranges : glyphs;
    final stale = _ranges != null && !identical(ranges, _ranges);
    if (!stale) _ranges = ranges;
    if (!stale && !_emptiesNext || _atlasTexture == null) return;
    final texture = _guard<gpu.Texture?>(null, _atlas.empty);
    if (texture == null) return;
    _ranges = ranges;
    _atlasTexture = texture;
    _atlasNumber++;
    _sinceEmptied = 0;
    _laid = false;
  }

  PbfGlyphs? _glyphs;

  ui.Size _size = ui.Size.zero;
  double _dpr = 1;

  /// The six corners each glyph is drawn over.
  gpu.DeviceBuffer? _corners;

  /// The labels queued this frame: the glyphs of each, or the one glyph in
  /// [_singles] when null, how it looks, its style layer, whether it is an
  /// icon, and its place as [SdfBlock.add] takes it.
  int _count = 0;
  List<_KeptGlyphs?> _texts = List.filled(256, null);
  List<SdfLook?> _looks = List.filled(256, null);
  Int32List _layers = Int32List(256);
  Uint8List _icons = Uint8List(256);
  Int32List _groups = Int32List(256);
  Float32List _places = Float32List(256 * 8);
  Float32List _singles = Float32List(256 * SdfWords.floats);

  final SdfGlyphStream _stream = SdfGlyphStream();

  /// What text is drawn into when it does not go in the map's pass, a
  /// ring for the frames the GPU may still be drawing, and their images.
  /// On the web a frame leaves its texture as it is shown, so one is enough
  /// there and it has no image. They go once text has gone elsewhere for
  /// [_lingers]: most maps need them for their first frames only.
  final List<(PassTarget, ui.Image?)> _targets = [];
  Timer? _letGo;
  static const _lingers = Duration(seconds: 1);

  /// On the web a texture's image is a copy taken when it is asked for:
  /// the last frame's copy, let go when the next one is taken.
  ui.Image? _webCopy;
  int _next = 0;
  final Float32List _frameInfo = Float32List(12)..[8 + SdfAtlas.channel] = 1;
  late final ByteData _frameBytes = ByteData.sublistView(_frameInfo);

  /// The flat map's projection this frame, for quads kept on the ground.
  final Float32List _groundInfo = Float32List(12);
  late final ByteData _groundBytes = ByteData.sublistView(_groundInfo);

  /// Whether [build] made its pipeline.
  bool get ready => _pipeline != null;

  /// Whether [build] is still to be called: false once it has made the
  /// pipeline or found the device cannot.
  bool get unbuilt => _pipeline == null && !_failed;

  gpu.Shader? get _vertex => _library['SdfVertex'];
  gpu.Shader? get _fragment => _library['SdfFragment'];

  /// The pipeline, made as it is first read: by [start] where making one
  /// only starts its shaders compiling, else by [build].
  late final gpu.RenderPipeline _made = gpu.gpuContext.createRenderPipeline(
    _vertex!,
    _fragment!,
    vertexLayout: const gpu.VertexLayout(
      buffers: [
        gpu.VertexBuffer(
          strideInBytes: 8,
          attributes: [
            gpu.VertexAttribute(
              name: 'corner',
              format: gpu.VertexFormat.float32x2,
            ),
          ],
        ),
        gpu.VertexBuffer(
          strideInBytes: SdfWords.bytes,
          stepMode: gpu.VertexStepMode.instance,
          attributes: [
            gpu.VertexAttribute(
              name: 'words',
              format: gpu.VertexFormat.float32x4,
            ),
          ],
        ),
      ],
    ),
  );

  /// Starts making the pipeline, so the browser compiles the text's shaders
  /// beside the frames drawn meanwhile and [build] takes the result.
  void start() {
    if (!unbuilt || _vertex == null || _fragment == null) return;
    try {
      _made;
    } catch (_) {
      // A throwing late initializer runs again, so build() retries and
      // hands only the labels to the canvas if it fails too.
    }
  }

  /// Makes the pipeline, which compiles the text's shaders on this thread:
  /// Flutter GPU waits for the driver, and on Metal that compiles them from
  /// source. Nothing else should be compiled in the same frame.
  void build() {
    if (!unbuilt) return;
    final vertex = _vertex, fragment = _fragment;
    if (vertex == null || fragment == null) {
      _failed = true;
      return;
    }
    try {
      gpu.checkPipeline(_made);
      _pipeline = _made;
      _corners = gpu.gpuContext.createDeviceBufferWithCopy(
        ByteData.sublistView(
          Float32List.fromList([0, 0, 1, 0, 1, 1, 0, 0, 1, 1, 0, 1]),
        ),
      );
      _frameSlot = vertex.getUniformSlot('SdfFrame');
      _groundSlot = vertex.getUniformSlot('SdfGround');
      _labelSlot = vertex.getUniformSlot('SdfLabels');
      _spriteSlot = fragment.getUniformSlot('sprites');
      _fragmentFrameSlot = fragment.getUniformSlot('SdfFrame');
      _glyphSlot = fragment.getUniformSlot('glyphs');
      _atlasTexture = SdfAtlas.createTexture(_atlas.height);
    } catch (e) {
      _device.fail(e);
      _pipeline = null;
      _failed = true;
    }
  }

  @override
  void begin(
    ui.Size size,
    double devicePixelRatio,
    PbfGlyphs glyphs,
    MapView view,
  ) {
    // A style of labels alone has nothing else to send its sprites.
    _device.sprites.current();
    _size = size;
    _dpr = devicePixelRatio;
    _glyphs = glyphs;
    _makeRoom(glyphs);
    _count = 0;
    _again = _unlike = false;
    _old = null;
    _centreX = view.centerX;
    _centreY = view.centerY;
    view.flatProjection(_groundInfo);
  }

  @override
  KeptText keep(int glyphs) => _KeptGlyphs(this, glyphs);

  @override
  void label(
    KeptText text,
    SdfLook look,
    int layer,
    double x,
    double y,
    double ax,
    double ay,
    double bx,
    double by,
    double opacity,
  ) {
    final kept = text as _KeptGlyphs;
    if (kept._count == 0) return;
    _queue(kept, look, layer, false, x, y, opacity, 0, ax, ay, bx, by);
  }

  @override
  void groundLabel(
    KeptText text,
    SdfLook look,
    int layer,
    double x,
    double y,
    double pixel,
    double size,
    double opacity,
  ) {
    final kept = text as _KeptGlyphs;
    if (kept._count == 0) return;
    const onGround = SdfBlock.onGround;
    _queue(
      kept,
      look,
      layer,
      false,
      x,
      y,
      opacity,
      onGround,
      pixel,
      size,
      0,
      0,
    );
  }

  /// Queues a label and returns its number, or writes it over the one that
  /// is to be replaced.
  ///
  /// One on the ground is placed from where the camera's centre was when
  /// the frame's first was queued, so it can be drawn again from elsewhere.
  int _queue(
    _KeptGlyphs? text,
    SdfLook look,
    int layer,
    bool icon,
    double x,
    double y,
    double opacity,
    int kind,
    double ax,
    double ay,
    double bx,
    double by,
  ) {
    final int n;
    if (_again) {
      n = _at++;
      if (_unlike ||
          n < 0 ||
          n >= _count ||
          _layers[n] != layer ||
          _icons[n] != (icon ? 1 : 0) ||
          !identical(_looks[n], look)) {
        _unlike = true;
        return 0;
      }
      if (!identical(_texts[n], text) && !_reletter(n, text)) {
        _unlike = true;
        return 0;
      }
    } else {
      if (_count == _texts.length) _grow();
      if (_count == 0 && _old == null) {
        _laid = false;
        _shared = true;
        _fromX = _centreX;
        _fromY = _centreY;
      }
      n = _count++;
      _texts[n] = text;
      _looks[n] = look;
      _layers[n] = layer;
      _icons[n] = icon ? 1 : 0;
      _groups[n] = group;
      _shared = _shared && look.shared;
    }
    final placed = kind & (SdfBlock.onGround | SdfBlock.stands) != 0;
    final Float32List to;
    final int o;
    if (_again) {
      final block = _blocks[_blockOf[n]]..stale = true;
      to = block.data.floats;
      o = _entryOf[n] * 4;
      kind += to[o + 3].toInt() & 255;
    } else {
      to = _places;
      o = n * 8;
    }
    _follows[n] = placed ? 1 : 0;
    to
      ..[o] = placed ? x - _fromX : x
      ..[o + 1] = placed ? y - _fromY : y
      ..[o + 2] = opacity
      ..[o + 3] = kind.toDouble()
      ..[o + 4] = ax
      ..[o + 5] = ay
      ..[o + 6] = bx
      ..[o + 7] = by;
    return n;
  }

  /// Gives kept label [n] the glyphs of [text]; false when it does not have
  /// as many.
  bool _reletter(int n, _KeptGlyphs? text) {
    final before = _texts[n];
    if (text == null || before == null || text._count != before._count) {
      return false;
    }
    _texts[n] = text;
    final entry = _entryOf[n], halo = _haloRunOf[n];
    _stream.replace(_runOf[n], text, text._words, text._count, entry);
    if (halo >= 0) {
      _stream.replace(halo, text, text._words, text._count, entry, halo: true);
    }
    return true;
  }

  /// Packs label [n]'s one glyph, in the stream too when it is kept.
  bool _single(
    int n,
    int tx,
    int ty,
    int tw,
    int th,
    double x,
    double y,
    double angle, {
    bool fine = false,
  }) {
    final o = n * SdfWords.floats;
    if (_unlike) return true;
    if (!SdfWords.pack(_singles, o, tx, ty, tw, th, x, y, angle, fine: fine)) {
      return false;
    }
    if (_again) {
      final entry = _entryOf[n];
      _stream.replaceOne(_startOf[n], _singles, o, entry);
      if (_haloRunOf[n] >= 0) {
        _stream.replaceOne(_haloStartOf[n], _singles, o, entry, halo: true);
      }
    }
    return true;
  }

  /// Lets go of the label queued last, which cannot be drawn.
  void _drop() {
    if (_again) {
      _unlike = true;
    } else {
      _count--;
    }
  }

  /// The camera's centre now, and where the labels laid down are placed
  /// from.
  double _centreX = 0, _centreY = 0, _fromX = 0, _fromY = 0;

  /// Whether the last labels queued were laid down, whether their looks are
  /// all shared, whether this frame draws them again, the next of them to be
  /// replaced and whether one could not be.
  bool _laid = false, _shared = false, _again = false, _unlike = false;
  int _at = 0;
  gpu.Texture? _laidSheet;

  /// Each label's block and entry there, its place among the stream's labels
  /// and the first of its glyphs there, the same of its halo, whose place is
  /// -1 without one, and whether it is on the ground.
  Int32List _blockOf = Int32List(256), _entryOf = Int32List(256);
  Int32List _runOf = Int32List(256), _startOf = Int32List(256);
  Int32List _haloRunOf = Int32List(256), _haloStartOf = Int32List(256);
  Uint8List _follows = Uint8List(256);

  @override
  int get queued => _again ? _at : _count;

  @override
  void fade(int label, double opacity) {
    final block = _blocks[_blockOf[label]];
    block.data.floats[_entryOf[label] * 4 + 2] = opacity;
    block.stale = true;
  }

  @override
  void grow(int label, double size, double world) {
    final block = _blocks[_blockOf[label]];
    final to = block.data.floats, o = _entryOf[label] * 4 + 4;
    final icon = _icons[label] == 1;
    if (to[o - 1].toInt() & SdfBlock.onGround != 0) {
      icon ? to[o] /= world : to[o + 1] *= world / size;
    } else if (icon) {
      return;
    } else {
      to
        ..[o] *= size
        ..[o + 1] *= size
        ..[o + 2] *= size
        ..[o + 3] *= size;
    }
    block.stale = true;
  }

  @override
  bool again() {
    if (!_laid ||
        !_shared ||
        _count > 0 ||
        !identical(_laidSheet, _device.sprites.texture)) {
      return false;
    }
    _count = _laidCount;
    return _again = true;
  }

  int _laidCount = 0;

  @override
  void replace(int label) => _at = label < 0 ? -1 << 30 : label;

  @override
  bool get unlike => _unlike;

  @override
  bool takeUnlike() {
    final was = _unlike;
    _unlike = false;
    return was;
  }

  @override
  int group = 0;

  @override
  void restart() {
    group = 0;
    _again = _unlike = _laid = false;
    _count = 0;
    _old = null;
  }

  /// What was kept while the queue is filled anew after [recall], and the
  /// lists the next one is filled in.
  _Queued? _old, _spare;
  double _shiftX = 0, _shiftY = 0;

  @override
  void recall() {
    final old = _Queued(
      _texts,
      _looks,
      _layers,
      _icons,
      _groups,
      _places,
      _singles,
      _follows,
    );
    for (var n = 0; n < _count; n++) {
      final from = _blocks[_blockOf[n]].data.floats, o = _entryOf[n] * 4;
      for (var i = 0; i < 8; i++) {
        _places[n * 8 + i] = from[o + i];
      }
      final kind = from[o + 3].toInt();
      _places[n * 8 + 3] = (kind - (kind & 255)).toDouble();
    }
    final room = _texts.length;
    var next = _spare;
    if (next == null || next.texts.length != room) next = _Queued.room(room);
    _texts = next.texts;
    _looks = next.looks;
    _layers = next.layers;
    _icons = next.icons;
    _groups = next.groups;
    _places = next.places;
    _singles = next.singles;
    _follows = next.follows;
    _old = _spare = old;
    _again = _unlike = _laid = false;
    _shared = true;
    _count = 0;
    _shiftX = _fromX - _centreX;
    _shiftY = _fromY - _centreY;
    _fromX = _centreX;
    _fromY = _centreY;
  }

  @override
  void carry(int label) {
    final old = _old!;
    if (_count == _texts.length) _grow();
    final n = _count++, from = label * 8, to = n * 8;
    _texts[n] = old.texts[label];
    _looks[n] = old.looks[label];
    _layers[n] = old.layers[label];
    _icons[n] = old.icons[label];
    _groups[n] = old.groups[label];
    final follows = _follows[n] = old.follows[label];
    final places = old.places;
    for (var i = 0; i < 8; i++) {
      _places[to + i] = places[from + i];
    }
    if (follows == 1) {
      _places[to] += _shiftX;
      _places[to + 1] += _shiftY;
    }
    if (old.texts[label] == null) {
      const w = SdfWords.floats;
      for (var i = 0; i < w; i++) {
        _singles[n * w + i] = old.singles[label * w + i];
      }
    }
  }

  @override
  bool follows(int label) => _follows[label] == 1;

  @override
  void standingLabel(
    KeptText text,
    SdfLook look,
    int layer,
    double x,
    double y,
    double pixel,
    double dx,
    double dy,
    double opacity,
  ) {
    final kept = text as _KeptGlyphs;
    if (kept._count == 0) return;
    const stands = SdfBlock.stands;
    _queue(
      kept,
      look,
      layer,
      false,
      x,
      y,
      opacity,
      stands,
      pixel,
      pixel,
      dx,
      dy,
    );
  }

  @override
  bool standingIcon(
    ui.Rect source,
    ui.Rect clip,
    int layer,
    double x,
    double y,
    double kx,
    double ky,
    double dx,
    double dy,
    double opacity, {
    SdfLook? look,
  }) {
    final sprites = _device.sprites;
    if (sprites.texture == null || sprites.image == null) return false;
    const kind = SdfBlock.stands + SdfBlock.isIcon;
    final shown = _shownIcon(look, source, clip, true);
    final n = _queue(
      null,
      shown,
      layer,
      true,
      x,
      y,
      opacity,
      kind,
      kx,
      ky,
      dx,
      dy,
    );
    _single(n, 0, 0, 0, 0, 0, 0, 0);
    return true;
  }

  @override
  bool groundIcon(
    ui.Rect source,
    ui.Rect clip,
    int layer,
    double x,
    double y,
    double pixel,
    double dx,
    double dy,
    double angle,
    double opacity,
  ) {
    final sprites = _device.sprites;
    if (sprites.texture == null || sprites.image == null) return false;
    const kind = SdfBlock.onGround + SdfBlock.isIcon;
    final look = _iconLook(source, clip, true);
    final n = _queue(
      null,
      look,
      layer,
      true,
      x,
      y,
      opacity,
      kind,
      pixel,
      1,
      0,
      0,
    );
    final c = math.cos(angle), s = math.sin(angle);
    if (_single(n, 0, 0, 0, 0, dx * c - dy * s, dx * s + dy * c, angle)) {
      return true;
    }
    _drop();
    return false;
  }

  /// How the picture in [source] looks: a distance field as [look] has it.
  SdfLook _shownIcon(
    SdfLook? look,
    ui.Rect source,
    ui.Rect clip,
    bool linear,
  ) => look == null
      ? _iconLook(source, clip, linear)
      : look.at((
          source,
          clip,
          linear,
        ), () => _iconPlace(source, clip, 1, linear));

  SdfLook _iconLook(ui.Rect source, ui.Rect clip, bool linear) =>
      _iconLooks[(source, clip, linear)] ??= SdfLook(
        SdfLook.rgba(0xFFFFFFFF, 1),
        null,
        0,
        0,
        1,
        icon: _iconPlace(source, clip, 2, linear),
        shared: true,
      );

  void _grow() {
    final n = _count, more = n * 2;
    _texts = List.filled(more, null)..setRange(0, n, _texts);
    _looks = List.filled(more, null)..setRange(0, n, _looks);
    _layers = Int32List(more)..setRange(0, n, _layers);
    _icons = Uint8List(more)..setRange(0, n, _icons);
    _groups = Int32List(more)..setRange(0, n, _groups);
    _places = Float32List(more * 8)..setRange(0, n * 8, _places);
    _blockOf = Int32List(more)..setRange(0, n, _blockOf);
    _entryOf = Int32List(more)..setRange(0, n, _entryOf);
    _runOf = Int32List(more)..setRange(0, n, _runOf);
    _startOf = Int32List(more)..setRange(0, n, _startOf);
    _haloRunOf = Int32List(more)..setRange(0, n, _haloRunOf);
    _haloStartOf = Int32List(more)..setRange(0, n, _haloStartOf);
    _follows = Uint8List(more)..setRange(0, n, _follows);
    _singles = Float32List(more * SdfWords.floats)
      ..setRange(0, n * SdfWords.floats, _singles);
  }

  /// As MapLibre's getGlyphQuads: a glyph's quad covers its field and its
  /// padding, from its left bearing less the border and the padding.
  /// Each int is made a double first: an int with a double is boxed on
  /// the web, once for each glyph drawn.
  static const _pad = GlyphPbf.border + 1.0;
  static double _quadLeft(PbfGlyph g) => g.left.toDouble() - _pad;
  static double _quadTop(PbfGlyph g) => -g.top.toDouble() - _pad;
  static double _quadWidth(PbfGlyph g) => g.width.toDouble() + 2.0 * _pad;
  static double _quadHeight(PbfGlyph g) => g.height.toDouble() + 2.0 * _pad;

  @override
  void glyph(
    int face,
    int codePoint,
    double ox,
    double oy,
    double ax,
    double ay,
    double bx,
    double by,
    SdfLook look,
    int layer,
    double opacity,
  ) {
    final g = _glyphs?.glyph(face, codePoint);
    if (g == null) return;
    final corner = _atlas.corner(face, codePoint, g);
    if (corner < 0) return;
    final u0 = _quadLeft(g), v0 = _quadTop(g);
    final n = _queue(
      null,
      look,
      layer,
      false,
      ox + u0 * ax + v0 * bx,
      oy + u0 * ay + v0 * by,
      opacity,
      0,
      ax,
      ay,
      bx,
      by,
    );
    if (!_single(
      n,
      corner % SdfAtlas.side,
      corner ~/ SdfAtlas.side,
      _quadWidth(g).toInt(),
      _quadHeight(g).toInt(),
      0,
      0,
      0,
      fine: g.scale == 2,
    )) {
      _drop();
    }
  }

  @override
  bool icon(
    ui.Rect source,
    ui.Rect clip,
    double ox,
    double oy,
    double ax,
    double ay,
    double bx,
    double by, {
    required bool sdf,
    required bool linear,
    required SdfLook? look,
    required int layer,
    required double opacity,
  }) {
    final sprites = _device.sprites;
    if (sprites.texture == null || sprites.image == null) return false;
    final shown = _shownIcon(look, source, clip, linear);
    final n = _queue(
      null,
      shown,
      layer,
      true,
      ox,
      oy,
      opacity,
      SdfBlock.isIcon,
      ax,
      ay,
      bx,
      by,
    );
    _single(n, 0, 0, 0, 0, 0, 0, 0);
    return true;
  }

  /// The looks of plain icons, one for each place in the sheet.
  final Map<(ui.Rect, ui.Rect, bool), SdfLook> _iconLooks = {};

  static Float32List _iconPlace(
    ui.Rect source,
    ui.Rect clip,
    double kind,
    bool linear,
  ) => Float32List(12)
    ..[0] = source.left
    ..[1] = source.top
    ..[2] = source.width
    ..[3] = source.height
    ..[4] = clip.left
    ..[5] = clip.top
    ..[6] = clip.right
    ..[7] = clip.bottom
    ..[8] = kind
    ..[9] = linear ? 1 : 0;

  @override
  bool get loading => _device.sprites.loading || _emptiesNext;

  /// Where text drawn apart from the map goes on the web, as a page
  /// element of its own; null to lay it on the canvas.
  FramePlanes? _planes;

  /// The map's pass this frame's text is drawn in, over the map, rather
  /// than into an image of its own.
  TextPass? _into;

  /// Whether this frame's text waits for its map to be laid down, to be
  /// drawn and handed to the page after it by [layKept].
  bool _kept = false;

  /// Starts a frame whose text is drawn apart from the map, in [planes] on
  /// the web, unless [drawInto] gives it the map's pass.
  void aimApart(FramePlanes? planes) {
    _planes = planes;
    _into = null;
  }

  /// Has this frame's text drawn in [pass], the map's, over the map.
  void drawInto(TextPass pass) => _into = pass;

  @override
  ui.Canvas layKept(ui.Canvas canvas) => _guard(canvas, () => _layKept(canvas));

  ui.Canvas _layKept(ui.Canvas canvas) {
    final kept = _kept, planes = _planes;
    _kept = false;
    if (!kept || planes == null) return canvas;
    return _handApart(canvas, planes);
  }

  /// Draws the text apart and hands it to [planes], and returns the canvas
  /// to draw on after it.
  ui.Canvas _handApart(ui.Canvas canvas, FramePlanes planes) {
    final own = _drawApart();
    if (own == null) return canvas;
    return planes.hand([gpu.gpuHost.page!.bitmap(own.$1.texture)], null);
  }

  _TextGoes _goes(bool drawnBelow) {
    final into = _into;
    if (_count == 0 || !ready || (into != null && into.sent)) {
      return _TextGoes.nowhere;
    }
    // Over an icon drawn on the canvas, the text cannot go into the map,
    // which is laid down under the canvas.
    if (into != null && !drawnBelow) return _TextGoes.intoMap;
    if (_planes == null) return _TextGoes.onCanvas;
    return into == null ? _TextGoes.inPage : _TextGoes.inPageAfterMap;
  }

  @override
  ui.Canvas end(ui.Canvas canvas, {bool drawnBelow = false}) =>
      _guard(canvas, () => _end(canvas, drawnBelow));

  @override
  bool apart = false;

  ui.Canvas _end(ui.Canvas canvas, bool drawnBelow) {
    final goes = _goes(drawnBelow);
    apart = goes != _TextGoes.nowhere && goes != _TextGoes.intoMap;
    if (goes == _TextGoes.nowhere || goes == _TextGoes.intoMap) {
      if (_targets.isNotEmpty) _letGo ??= Timer(_lingers, _dropTargets);
    } else {
      _letGo?.cancel();
      _letGo = null;
    }
    switch (goes) {
      case _TextGoes.nowhere:
        break;
      case _TextGoes.intoMap:
        final into = _into!;
        into.pass
          ..clearBindings()
          ..setDepthWriteEnable(false)
          ..setDepthCompareOperation(gpu.CompareFunction.always)
          ..setStencilConfig(gpu.StencilConfig());
        _draw(into.pass);
        into.pass.clearBindings();
        into.drawn = true;
      case _TextGoes.onCanvas:
        if (_drawApart() case (final own, final image)?) {
          _layOn(canvas, own, image);
        }
      case _TextGoes.inPage:
        return _handApart(canvas, _planes!);
      case _TextGoes.inPageAfterMap:
        _kept = true;
    }
    return canvas;
  }

  /// Draws the text into an image of its own, the next of [_targets]; null
  /// on a screen with no pixels.
  (PassTarget, ui.Image?)? _drawApart() {
    final width = (_size.width * _dpr).round();
    final height = (_size.height * _dpr).round();
    if (width <= 0 || height <= 0) return null;
    final own = _ownTarget(width, height);
    final commands = gpu.gpuContext.createCommandBuffer();
    _draw(own.$1.begin(commands));
    commands.submit();
    return own;
  }

  /// Lays the text drawn in [own], shown by [image], on [canvas].
  void _layOn(ui.Canvas canvas, PassTarget own, ui.Image? image) {
    if (image == null) {
      _webCopy?.dispose();
      _webCopy = own.texture.asImage();
    }
    canvas.drawImageRect(
      image ?? _webCopy!,
      ui.Rect.fromLTWH(
        0,
        0,
        own.texture.width.toDouble(),
        own.texture.height.toDouble(),
      ),
      ui.Offset.zero & _size,
      ui.Paint()..filterQuality = ui.FilterQuality.none,
    );
  }

  /// The next of [_targets], made again when the screen's size changed.
  (PassTarget, ui.Image?) _ownTarget(int width, int height) {
    if (_targets.isNotEmpty &&
        (_targets.first.$1.texture.width != width ||
            _targets.first.$1.texture.height != height)) {
      _dropTargets();
    }
    while (_targets.length < (kIsWeb ? 1 : 3)) {
      final texture = makeTexture(
        gpu.StorageMode.devicePrivate,
        width,
        height,
        format: _device.color,
      );
      gpu.gpuHost.page?.showsOnce(texture);
      _targets.add((PassTarget(texture), kIsWeb ? null : texture.asImage()));
    }
    final target = _targets[_next];
    _next = (_next + 1) % _targets.length;
    return target;
  }

  /// Lets go of the images the text was drawn into. A picture that shows
  /// one holds on to it.
  void _dropTargets() {
    _letGo?.cancel();
    _letGo = null;
    if (_targets.isEmpty) return;
    for (final (_, image) in _targets) {
      image?.dispose();
    }
    gpu.forgetFramebuffers(
      drop: [for (final (target, _) in _targets) target.texture],
    );
    _targets.clear();
    _next = 0;
    _webCopy?.dispose();
    _webCopy = null;
  }

  /// Lets go of what it draws text into.
  void dispose() {
    _dropTargets();
    // An app may keep its engine after the map is gone, and these with it.
    _into = null;
    _atlasTexture = _laidSheet = null;
  }

  final List<_Segment> _segments = [];

  /// The draw calls the text last laid out takes.
  @visibleForTesting
  int get draws => _segments.length;

  /// Fills [_stream] and the blocks of labels in the order they are drawn,
  /// each layer's icons and then its text, as MapLibre draws a symbol
  /// layer, and [_segments] with the stretches that share a block.
  void _layDown() {
    _segments.clear();
    _stream.begin();
    _filling = -1;
    _nextBlock();
    for (var from = 0; from < _count;) {
      var to = from + 1, icons = _icons[from] == 1 ? 1 : 0;
      while (to < _count && _layers[to] == _layers[from]) {
        icons += _icons[to++];
      }
      if (icons > 0) _layRun(from, to, 1);
      if (icons < to - from) _layText(from, to);
      from = to;
    }
    _texts.fillRange(_count, _texts.length, null);
    _looks.fillRange(_count, _looks.length, null);
    _laid = true;
    _laidCount = _count;
    _laidSheet = _device.sprites.texture;
  }

  /// The blocks of labels, kept from frame to frame, and which one is being
  /// filled.
  final List<_KeptBlock> _blocks = [];
  int _filling = 0;

  void _nextBlock() {
    if (++_filling == _blocks.length) _blocks.add(_KeptBlock());
    _blocks[_filling]
      ..data.clear()
      ..stale = true;
  }

  /// Lays the text of labels [from] to [to], one layer's, in a run for each
  /// of its groups whose halos must cover the group before.
  void _layText(int from, int to) {
    var start = from, first = -1;
    for (var n = from; n < to; n++) {
      if (_icons[n] == 1) continue;
      if (first < 0) {
        first = n;
      } else if (_groups[n] != _groups[first] && _looks[n]!.halo != null) {
        _layRun(start, n, 0);
        start = first = n;
      }
    }
    _layRun(start, to, 0);
  }

  /// Lays the icons or the text of labels [from] to [to]: the halos of all of
  /// them, then their ink. A glyph with a halo is in the stream twice, so runs
  /// that share a block are one draw.
  void _layRun(int from, int to, int icons) {
    var halos = false;
    for (var n = from; n < to; n++) {
      if (_icons[n] != icons) continue;
      final look = _looks[n]!;
      if (!_blocks[_filling].data.fits(look)) _nextBlock();
      _entryOf[n] = _blocks[_filling].data.add(_places, n * 8, look);
      _blockOf[n] = _filling;
      _haloRunOf[n] = -1;
      halos = halos || look.halo != null;
    }
    if (halos) {
      for (var n = from; n < to; n++) {
        if (_icons[n] != icons || _looks[n]!.halo == null) continue;
        _haloStartOf[n] = _stream.count;
        _haloRunOf[n] = _stream.labels;
        _layGlyphs(n, halo: true);
      }
    }
    for (var n = from; n < to; n++) {
      if (_icons[n] != icons) continue;
      _startOf[n] = _stream.count;
      _runOf[n] = _stream.labels;
      _layGlyphs(n);
    }
  }

  void _layGlyphs(int n, {bool halo = false}) {
    final block = _blocks[_blockOf[n]], entry = _entryOf[n];
    if (_segments.isEmpty || !identical(_segments.last.block, block)) {
      _segments.add(_Segment(_stream.count, block));
    }
    final text = _texts[n];
    if (text == null) {
      _stream.addOne(_singles, n * SdfWords.floats, entry, halo: halo);
    } else {
      _stream.add(text, text._words, text._count, entry, halo: halo);
    }
    _segments.last.to = _stream.count;
  }

  /// Draws nothing in [pass] with the text's pipeline.
  void drawNothing(gpu.RenderPass pass) {
    final GpuDevice(:host, :sprites, :pipelines) = _device;
    final zeros = host.emplace(ByteData(SdfBlock.bytes));
    pass
      ..bindPipeline(_pipeline!)
      ..bindTexture(_glyphSlot!, sprites.blank)
      ..bindTexture(_spriteSlot!, sprites.blank)
      ..bindUniform(_groundSlot!, zeros)
      ..bindUniform(_frameSlot!, zeros)
      ..bindUniform(_fragmentFrameSlot!, zeros)
      ..bindUniform(_labelSlot!, zeros)
      ..bindVertexBuffer(pipelines.nothing)
      ..bindVertexBuffer(pipelines.nothing, slot: 1)
      ..draw(3);
  }

  /// Draws the labels queued in [pass].
  void _draw(gpu.RenderPass pass) {
    final atlas = _atlasTexture!;
    _atlas.send(atlas);
    if (!_again) _layDown();
    _groundInfo
      ..[0] = _fromX - _centreX
      ..[1] = _fromY - _centreY;
    final host = _device.host;
    final glyphs = _stream.send();
    final sheet = _device.sprites.texture ?? _device.sprites.blank;
    final sheetImage = _device.sprites.image;
    pass
      ..bindPipeline(_pipeline!)
      ..setCullMode(gpu.CullMode.none)
      ..setColorBlendEnable(true)
      ..setColorBlendEquation(overBlend)
      ..bindTexture(
        _glyphSlot!,
        atlas,
        sampler: gpu.SamplerOptions(
          minFilter: gpu.MinMagFilter.linear,
          magFilter: gpu.MinMagFilter.linear,
          widthAddressMode: gpu.SamplerAddressMode.clampToEdge,
          heightAddressMode: gpu.SamplerAddressMode.clampToEdge,
        ),
      )
      ..bindTexture(
        _spriteSlot!,
        sheet,
        sampler: gpu.SamplerOptions(
          minFilter: gpu.MinMagFilter.nearest,
          magFilter: gpu.MinMagFilter.nearest,
          widthAddressMode: gpu.SamplerAddressMode.clampToEdge,
          heightAddressMode: gpu.SamplerAddressMode.clampToEdge,
        ),
      );
    _frameInfo
      ..[0] = _size.width
      ..[1] = _size.height
      ..[2] = _dpr
      ..[4] = SdfAtlas.side.toDouble()
      ..[5] = _atlas.height.toDouble()
      ..[6] = (sheetImage?.width ?? 1).toDouble()
      ..[7] = (sheetImage?.height ?? 1).toDouble();
    final frame = host.emplace(_frameBytes);
    pass
      ..bindUniform(_groundSlot!, host.emplace(_groundBytes))
      ..bindUniform(_frameSlot!, frame)
      ..bindUniform(_fragmentFrameSlot!, frame)
      ..bindVertexBuffer(
        gpu.BufferView(_corners!, offsetInBytes: 0, lengthInBytes: 48),
      );
    for (final s in _segments) {
      if (s.to == s.from) continue;
      pass
        ..bindUniform(_labelSlot!, s.block.send())
        ..bindVertexBuffer(
          gpu.BufferView(
            glyphs,
            offsetInBytes: s.from * SdfWords.bytes,
            lengthInBytes: (s.to - s.from) * SdfWords.bytes,
          ),
          slot: 1,
        )
        ..draw(6, instanceCount: s.to - s.from);
    }
  }
}

/// The labels queued for a frame, as [SdfTextGpu] lists them.
class _Queued {
  _Queued(
    this.texts,
    this.looks,
    this.layers,
    this.icons,
    this.groups,
    this.places,
    this.singles,
    this.follows,
  );

  _Queued.room(int n)
    : this(
        List.filled(n, null),
        List.filled(n, null),
        Int32List(n),
        Uint8List(n),
        Int32List(n),
        Float32List(n * 8),
        Float32List(n * SdfWords.floats),
        Uint8List(n),
      );

  final List<_KeptGlyphs?> texts;
  final List<SdfLook?> looks;
  final Int32List layers, groups;
  final Uint8List icons, follows;
  final Float32List places, singles;
}

/// Glyphs [from] to [to] of the stream, drawn at once: those next to each
/// other whose labels are in one block.
class _Segment {
  _Segment(this.from, this.block) : to = from;

  final int from;
  int to;
  final _KeptBlock block;
}

/// A block of labels in a buffer for each frame the GPU may still be
/// drawing, sent again only when a label in it changed.
class _KeptBlock {
  final SdfBlock data = SdfBlock();
  bool stale = true;
  final List<gpu.DeviceBuffer?> _buffers = List.filled(framesInFlight, null);
  int _at = 0;

  gpu.BufferView send() {
    if (stale) {
      final next = (_at + 1) % framesInFlight;
      gpu.writeGeometryData(
        _buffers[next] ??= gpu.createUniformBuffer(SdfBlock.bytes),
        Float32List.sublistView(data.floats, 0, data.used * 4),
        destinationOffsetInBytes: 0,
      );
      _at = next;
      stale = false;
    }
    return gpu.BufferView(
      _buffers[_at]!,
      offsetInBytes: 0,
      lengthInBytes: SdfBlock.bytes,
    );
  }
}

/// The glyphs a frame draws, kept on the GPU from frame to frame: only what
/// changed since a buffer was last written is sent, and a frame that draws
/// the same labels in the same order sends nothing.
class SdfGlyphStream {
  static const _floats = SdfWords.floats;

  Float32List _words = Float32List(_floats * 1024);
  int count = 0;

  /// What the last frame laid down: each label's glyphs, where they start
  /// and the entry they name, below 0 for their halos.
  final List<Object?> _of = [];
  final List<int> _at = [], _entry = [];
  int _label = 0;

  /// How many labels were laid down since [begin].
  int get labels => _label;

  /// The buffers, one for each frame the GPU may still be drawing, how many
  /// floats each holds, and which of them are out of date in it.
  final List<gpu.DeviceBuffer?> _buffers = List.filled(framesInFlight, null);
  final List<int> _room = List.filled(framesInFlight, 0);
  final List<int> _staleFrom = List.filled(framesInFlight, 1 << 40);
  final List<int> _staleTo = List.filled(framesInFlight, 0);

  /// Which stretches of [_stretch] floats are out of date in which buffer,
  /// a bit for each, so two labels far apart do not send all between them.
  Uint8List _stale = Uint8List(_floats * 1024 ~/ _stretch);
  static const _stretch = 256;
  static const _everywhere = (1 << framesInFlight) - 1;
  int _next = 0;

  void begin() {
    count = 0;
    _label = 0;
  }

  bool _same(Object? text, int entry) {
    final n = _label++;
    if (n == _of.length) {
      _of.add(text);
      _at.add(count);
      _entry.add(entry);
      return false;
    }
    if (text != null &&
        identical(_of[n], text) &&
        _at[n] == count &&
        _entry[n] == entry) {
      return true;
    }
    _of[n] = text;
    _at[n] = count;
    _entry[n] = entry;
    return false;
  }

  void _reserve(int more) {
    final need = (count + more) * _floats;
    if (need <= _words.length) return;
    _words = Float32List(math.max(need, _words.length * 2))
      ..setRange(0, count * _floats, _words);
    _of.length = _at.length = _entry.length = _label;
  }

  void _changed(int from, int to) {
    if (to > _stale.length * _stretch) {
      _stale = Uint8List(_words.length ~/ _stretch + 1)
        ..setRange(0, _stale.length, _stale);
    }
    for (var i = from ~/ _stretch; i * _stretch < to; i++) {
      _stale[i] = _everywhere;
    }
    for (var i = 0; i < framesInFlight; i++) {
      _staleFrom[i] = math.min(_staleFrom[i], from);
      _staleTo[i] = math.max(_staleTo[i], to);
    }
  }

  void _copy(int o, int length, Float32List words, int entry, bool halo) {
    _words.setRange(o, o + length, words);
    final named = entry * 65536.0, drawn = halo ? SdfWords.halo : 0.0;
    for (var i = o; i < o + length; i += _floats) {
      _words[i] += drawn;
      _words[i + 1] += named;
    }
    _changed(o, o + length);
  }

  /// Adds the [glyphs] glyphs of [text], packed in [words], for the label
  /// at [entry], or with [halo] their halos.
  void add(
    Object text,
    Float32List words,
    int glyphs,
    int entry, {
    bool halo = false,
  }) {
    _reserve(glyphs);
    final same = _same(text, halo ? -1 - entry : entry);
    final o = count * _floats, length = glyphs * _floats;
    count += glyphs;
    if (same) return;
    _copy(o, length, words, entry, halo);
  }

  /// Adds the one glyph packed at [from] of [words].
  void addOne(Float32List words, int from, int entry, {bool halo = false}) {
    _reserve(1);
    _same(null, entry);
    _write(count++ * _floats, words, from, entry, halo);
  }

  void _write(int o, Float32List words, int from, int entry, bool halo) {
    final first = words[from] + (halo ? SdfWords.halo : 0.0);
    final named = words[from + 1] + entry * 65536.0;
    if (_words[o] == first &&
        _words[o + 1] == named &&
        _words[o + 2] == words[from + 2] &&
        _words[o + 3] == words[from + 3]) {
      return;
    }
    _words
      ..[o] = first
      ..[o + 1] = named
      ..[o + 2] = words[from + 2]
      ..[o + 3] = words[from + 3];
    _changed(o, o + _floats);
  }

  /// Puts the glyphs of [text] in place of as many laid down as number
  /// [label].
  void replace(
    int label,
    Object text,
    Float32List words,
    int glyphs,
    int entry, {
    bool halo = false,
  }) {
    _of[label] = text;
    final o = _at[label] * _floats, length = glyphs * _floats;
    _copy(o, length, words, entry, halo);
  }

  /// Puts the one glyph packed at [from] of [words] at [at].
  void replaceOne(
    int at,
    Float32List words,
    int from,
    int entry, {
    bool halo = false,
  }) => _write(at * _floats, words, from, entry, halo);

  /// The buffer that holds this frame's glyphs.
  gpu.DeviceBuffer send() {
    _of.length = _at.length = _entry.length = _label;
    final last = _buffers[_next];
    if (last != null && _staleFrom[_next] >= _staleTo[_next]) return last;
    final i = _next = (_next + 1) % framesInFlight;
    var buffer = _buffers[i];
    if (buffer == null || _room[i] < _words.length) {
      buffer = _buffers[i] = gpu
          .createGeometryBuffers(_words.length * 4, 0)
          .vertex;
      _room[i] = _words.length;
      _staleFrom[i] = 0;
      _staleTo[i] = count * _floats;
      if (_stale.length * _stretch < _words.length) {
        _stale = Uint8List(_words.length ~/ _stretch + 1)
          ..setRange(0, _stale.length, _stale);
      }
      for (var at = 0; at * _stretch < _staleTo[i]; at++) {
        _stale[at] |= 1 << i;
      }
    }
    final from = _staleFrom[i], to = _staleTo[i], bit = 1 << i;
    for (var at = from ~/ _stretch; at * _stretch < to; at++) {
      final start = at;
      while (at * _stretch < to && _stale[at] & bit != 0) {
        _stale[at++] &= ~bit;
      }
      if (at == start) continue;
      final first = math.max(from, start * _stretch);
      gpu.writeGeometryData(
        buffer,
        Float32List.sublistView(_words, first, math.min(to, at * _stretch)),
        destinationOffsetInBytes: first * 4,
      );
    }
    _staleFrom[i] = 1 << 40;
    _staleTo[i] = 0;
    return buffer;
  }
}

/// Where a frame's text ends up.
enum _TextGoes {
  /// There is none, or the map's pass it is in has gone to the GPU.
  nowhere,

  /// In the map's pass, over the map.
  intoMap,

  /// In an image of its own, laid on the canvas.
  onCanvas,

  /// In a page element of its own, over a map already laid down.
  inPage,

  /// In a page element of its own, handed to the page once the map it
  /// covers is laid down.
  inPageAfterMap,
}

/// Glyphs packed as [SdfWords], as [SdfTextGpu] queues them.
class _KeptGlyphs implements KeptText {
  _KeptGlyphs(this._by, int glyphs)
    : _words = Float32List(glyphs * SdfWords.floats),
      _atlasNumber = _by._atlasNumber;

  @override
  SdfText? get by => _atlasNumber == _by._atlasNumber ? _by : null;

  final SdfTextGpu _by;
  final int _atlasNumber;
  final Float32List _words;
  int _count = 0;

  @override
  bool add(int face, int codePoint, double x, double y, double angle) {
    final g = _by._glyphs?.glyph(face, codePoint);
    if (g == null) return false;
    final corner = _by._atlas.corner(face, codePoint, g);
    if (corner < 0) return g.bitmap.isEmpty;
    final u = SdfTextGpu._quadLeft(g), v = SdfTextGpu._quadTop(g);
    var cx = x + u, cy = y + v;
    if (angle != 0) {
      final c = math.cos(angle), s = math.sin(angle);
      cx = x + u * c - v * s;
      cy = y + u * s + v * c;
    }
    if (!SdfWords.pack(
      _words,
      _count * SdfWords.floats,
      corner % SdfAtlas.side,
      corner ~/ SdfAtlas.side,
      SdfTextGpu._quadWidth(g).toInt(),
      SdfTextGpu._quadHeight(g).toInt(),
      cx,
      cy,
      angle,
      fine: g.scale == 2,
    )) {
      return false;
    }
    _count++;
    return true;
  }
}
