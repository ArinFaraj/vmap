import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'mvt_fixture.dart' as mvt;

/// A server of a whole small map: a style with vector tiles behind a
/// TileJSON, heights behind another, a sprite and glyph ranges.
class RegionServer {
  RegionServer._(this._server) {
    assert(address.isNotEmpty);
    _server.listen(_answer);
  }

  static Future<RegionServer> start() async {
    final server = RegionServer._(
      await HttpServer.bind(InternetAddress.loopbackIPv4, 0),
    );
    addTearDown(server.stop);
    return server;
  }

  final HttpServer _server;
  final List<String> asked = [];

  /// Which tile set the TileJSON names.
  String version = 'v1';

  /// The name every place has.
  String placeName = 'Erbil هەولێر';

  /// What else every place has, as its names in other languages.
  Map<String, String> placeTags = const {};

  /// Paths answered with an error.
  bool Function(String path) broken = (_) => false;
  Duration delay = Duration.zero;

  /// What a path is answered with in place of what it has, or null.
  (int status, String body)? Function(String path) instead = (_) => null;

  /// Paths left without an answer.
  bool Function(String path) silent = (_) => false;

  late final String address = 'http://127.0.0.1:${_server.port}';
  String get style => '$address/style.json';

  Future<void> stop() => _server.close(force: true);

  Iterable<String> get tilesAsked =>
      asked.where((p) => p.startsWith('/v') || p.startsWith('/dem/'));

  Map<String, Object?> get document => {
    'version': 8,
    'sprite': '$address/sprite',
    'glyphs': '$address/fonts/{fontstack}/{range}.pbf',
    'sources': {
      'map': {'type': 'vector', 'url': '$address/tiles.json'},
      'dem': {'type': 'raster-dem', 'url': '$address/dem.json'},
    },
    'terrain': {'source': 'dem'},
    'layers': [
      {'id': 'ground', 'type': 'background'},
      {'id': 'shade', 'type': 'hillshade', 'source': 'dem'},
      {'id': 'road', 'type': 'line', 'source': 'map', 'source-layer': 'place'},
      {
        'id': 'name',
        'type': 'symbol',
        'source': 'map',
        'source-layer': 'place',
        'layout': {
          'text-field': '{name}',
          'text-font': ['Some Regular'],
        },
      },
    ],
  };

  Future<void> _answer(HttpRequest request) async {
    final path = request.uri.path;
    asked.add(path);
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    final response = request.response;
    void json(Object value) => response.write(jsonEncode(value));
    if (silent(path)) return;
    if (instead(path) case (final status, final body)) {
      response
        ..statusCode = status
        ..write(body);
    } else if (broken(path)) {
      response.statusCode = 404 + 96;
    } else if (path == '/style.json') {
      json(document);
    } else if (path == '/tiles.json') {
      json({
        'tiles': ['$address/$version/{z}/{x}/{y}'],
        'maxzoom': 6,
        'attribution': 'Someone',
      });
    } else if (path == '/dem.json') {
      json({
        'tiles': ['$address/dem/{z}/{x}/{y}'],
        'maxzoom': 5,
      });
    } else if (path.startsWith('/$version/')) {
      response.add(
        mvt.tile('place', [
          (
            mvt.line,
            {'name': placeName, ...placeTags},
            [
              [0, 0, 4096, 4096],
            ],
          ),
          (
            mvt.point,
            {'name': placeName, ...placeTags},
            [
              [2048, 2048],
            ],
          ),
        ]),
      );
    } else if (path.startsWith('/dem/')) {
      response.add(_png);
    } else if (path.startsWith('/sprite')) {
      path.endsWith('.png') ? response.add(_png) : json(const {});
    } else if (path.startsWith('/fonts/')) {
      response.add(_range(int.parse(path.split('/').last.split('-').first)));
    } else {
      response.statusCode = 404;
    }
    await response.close();
  }

  static final _png = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA'
    '60e6kgAAAABJRU5ErkJggg==',
  );

  /// A range of one glyph with no picture.
  static Uint8List _range(int first) {
    List<int> field(int number, List<int> bytes) => [
      number << 3 | 2,
      bytes.length,
      ...bytes,
    ];
    List<int> varint(int v) => [for (; v > 127; v >>= 7) v & 127 | 128, v];
    final glyph = [
      8, ...varint(first + 40), //
      24, 0, 32, 0, 40, 0, 48, 0, 56, 12,
    ];
    return Uint8List.fromList(
      field(1, [
        ...field(1, utf8.encode('Some Regular')),
        ...field(2, utf8.encode('$first-${first + 255}')),
        ...field(3, glyph),
      ]),
    );
  }
}
