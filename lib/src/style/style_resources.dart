import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;

import '../text/glyphs/glyph_files.dart';
import '../text/glyphs/glyph_layout.dart';
import '../text/glyphs/glyph_ranges.dart';
import '../text/glyphs/vmap_font.dart';
import '../errors.dart';
import '../labels/labels.dart';
import '../options.dart';
import '../net/net.dart';
import 'sprites.dart';

/// What a style draws with besides its tiles: its sprite sheet, the fonts
/// labels are shaped with, and its glyph ranges when it is drawn as
/// MapLibre draws it. Each arrives on its own; [onChange] says so.
class StyleResources {
  StyleResources(
    this._labels,
    this._config, {
    required this.onSprites,
    required this.onChange,
    required this.onError,
  });

  final LabelEngine _labels;
  final VmapNetworkOptions _config;

  /// Called with the sprite sheet whenever it changes, null while none.
  final void Function(SpriteSheet? sheet) onSprites;
  final void Function() onChange;
  final void Function(VmapError error) onError;

  /// The font labels are shaped with when the app gives none: Vazirmatn,
  /// one variable font with every weight, for Arabic script and Latin.
  static const defaultGlyphFont =
      'packages/vmap/assets/fonts/Vazirmatn-Variable.ttf';

  /// Syriac, which Vazirmatn has no letters for: Assyrian names in
  /// Kurdistan, as in Ankawa and Duhok, are written in it.
  static const syriacGlyphFont =
      'packages/vmap/assets/fonts/NotoSansSyriacEastern-Variable.ttf';

  SpriteSheet? _styleSprites;

  /// The style's sheet with the app's images, while there are any.
  SpriteSheet? _joined;
  Map<String, VmapImage> _images = const {};
  String? _spriteUrl;
  int _spritesLoading = 0;
  bool _closed = false;

  /// Whether the style has no glyphs of its own, so its labels are drawn
  /// from the fonts.
  bool _drawsFonts = false;

  /// The fonts' bytes and families, sent to the tile workers so they
  /// shape labels; null when the workers do not shape.
  List<Uint8List>? fontBytes;
  List<String>? families;

  SpriteSheet? get sprites => _joined ?? _styleSprites;

  /// Sprite sheets and glyph ranges asked for and not yet answered.
  int get loading =>
      _spritesLoading +
      (_labels.glyphs.fontsPending ? 1 : 0) +
      _labels.glyphs.rangesPending;

  /// Loads [given] and vmap's own fonts for labels. The tile workers shape
  /// with them unless [shapeInWorkers] is false: then labels are written with
  /// the style's glyph ranges, and with no font [given] vmap's own wait for the
  /// first label the ranges cannot write.
  Future<void> loadFonts(
    List<VmapFont> given, {
    required bool shapeInWorkers,
  }) async {
    if (given.isEmpty && !shapeInWorkers) {
      _labels.useGlyphs(GlyphFonts(const []));
      _labels.glyphs.leaveFonts(_loadLeftFonts, () {
        if (!_closed) onChange();
      });
      return;
    }
    _labels.glyphs.fontsComing = true;
    try {
      final all = [...given, ...await _ownFonts()];
      if (_closed) return;
      final faces = [for (final f in all) f.bytes];
      final names = [for (final f in all) f.family];
      if (shapeInWorkers) fontBytes = faces;
      families = names;
      _labels.glyphs.fontsComing = false;
      _labels.useGlyphs(GlyphFonts(faces, families: names));
      if (_drawsFonts) _labels.glyphs.pages?.start();
      onChange();
    } catch (e) {
      _labels.glyphs.fontsComing = false;
      if (!_closed) onChange();
      onError(VmapError(VmapErrorKind.fonts, e));
    }
  }

  static Future<List<VmapFont>> _ownFonts() async {
    // Awaited one after the other: flutter_test answers an asset with a
    // SynchronousFuture, and Future.wait of those completes empty.
    final loads = [
      for (final font in const [defaultGlyphFont, syriacGlyphFont])
        rootBundle.load(font)..ignore(),
    ];
    final vazirmatn = await loads[0];
    final syriac = await loads[1];
    return [
      VmapFont('Vazirmatn', vazirmatn.buffer.asUint8List()),
      VmapFont('Noto Sans Syriac Eastern', syriac.buffer.asUint8List()),
    ];
  }

  Future<void> _loadLeftFonts() async {
    try {
      final own = await _ownFonts();
      if (_closed) return;
      for (final font in own) {
        _labels.glyphs.pages?.addFont(font.bytes, font.family);
      }
    } catch (e) {
      onError(VmapError(VmapErrorKind.fonts, e));
    }
  }

  /// Draws labels from the glyph ranges at [url], kept in the cache
  /// directory when there is one, or from font files when it is null.
  void useGlyphRanges(String? url) {
    _drawsFonts = url == null;
    if (_drawsFonts) {
      _labels.glyphs.waitsForFonts();
      _labels.glyphs.pages?.start();
    }
    final directory = _config.cacheDirectory;
    shared.kept = url == null || directory == null
        ? null
        : GlyphFiles(directory, url);
    _labels.useRanges(
      url,
      _config,
      () {
        if (!_closed) onChange();
      },
      onError: (e) => onError(
        VmapError(VmapErrorKind.fonts, e, willRetry: GlyphRanges.passing(e)),
      ),
      fetch: shared.fetch,
    );
  }

  /// Lets go of the fetched glyph ranges, sprite indexes and the glyphs
  /// drawn from them, so the style next loaded fetches them again.
  void forgetFetched() {
    shared.forget();
    _labels.useRanges(null, _config, () {});
    if (_labels.glyphs.fonts case final fonts?) _labels.useGlyphs(fonts);
  }

  /// What the page fetches once for itself and every tile worker.
  late final SharedFetches shared = SharedFetches(
    userAgent: _config.userAgent,
    headers: _config.headers,
    directory: _config.cacheDirectory,
  );

  /// Loads the sprite [sheets], each its images' prefix and its address,
  /// when they are not the ones in use.
  void useSprites(List<(String, String)> sheets) {
    final key = sheets.isEmpty
        ? null
        : sheets.map((s) => '${s.$1} ${s.$2}').join('\n');
    if (key != _spriteUrl) _loadSprites(key, sheets);
  }

  /// Draws [images] by name as if they were in the style's sprite sheet.
  void useImages(Map<String, VmapImage> images) {
    if (_sameImages(images, _images)) return;
    _images = images;
    _join();
    onChange();
  }

  static bool _sameImages(Map<String, VmapImage> a, Map<String, VmapImage> b) =>
      a.length == b.length &&
      a.entries.every((e) {
        final o = b[e.key];
        return o != null &&
            identical(o.image, e.value.image) &&
            o.pixelRatio == e.value.pixelRatio &&
            o.sdf == e.value.sdf;
      });

  /// Hands on the style's sheet with the app's images joined to it.
  void _join() {
    _joined?.dispose();
    _joined = _images.isEmpty ? null : SpriteSheet.join(_styleSprites, _images);
    onSprites(sprites);
  }

  /// Makes the next [useSprites] load again whatever it is given.
  void forgetSprites() => _spriteUrl = null;

  /// Asks again for the sheets that could not be had.
  RetryTimer _spriteRetry = RetryTimer();

  Future<void> _loadSprites(String? url, List<(String, String)> sheets) async {
    _spriteUrl = url;
    _spriteRetry.stop();
    final retry = _spriteRetry = RetryTimer();
    _styleSprites?.dispose();
    _styleSprites = null;
    _join();
    if (url == null) return;
    var most = 0;
    Future<void> ask() async {
      var again = false;
      Future<(String, SpriteSheet)?> load(String prefix, String address) async {
        try {
          final sheet = await SpriteSheet.load(
            address,
            cacheDirectory: _config.cacheDirectory,
            userAgent: _config.userAgent,
            headers: _config.headers,
            pixelRatio: _config.spritePixelRatio,
          );
          return (prefix, sheet);
        } catch (e) {
          final passing = e is! HttpFailure || e.passing;
          again = again || passing;
          if (!_closed && retry == _spriteRetry) {
            onError(VmapError(VmapErrorKind.sprite, e, willRetry: passing));
          }
          return null;
        }
      }

      _spritesLoading++;
      final loaded = [
        ...(await Future.wait([
          for (final (prefix, address) in sheets) load(prefix, address),
        ])).nonNulls,
      ];
      _spritesLoading--;
      final wanted = !_closed && retry == _spriteRetry;
      if (!wanted || loaded.length <= most) {
        for (final (_, sheet) in loaded) {
          sheet.dispose();
        }
      } else {
        most = loaded.length;
        _styleSprites?.dispose();
        _styleSprites = switch (loaded) {
          [('', final only)] => only,
          _ => SpriteSheet.merge(loaded),
        };
        _join();
      }
      if (!wanted) return;
      onChange();
      if (again) retry.later(ask);
    }

    await ask();
  }

  void dispose() {
    _closed = true;
    _spriteRetry.stop();
    shared.close();
    _labels.useRanges(null, _config, () {});
    _joined?.dispose();
    _styleSprites?.dispose();
  }
}
