@TestOn('vm')
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/host.dart';
import 'package:vmap/src/access/app_language.dart';
import 'package:vmap/src/style/expr.dart';
import 'package:vmap/src/style/style.dart' show StyleReading;
import 'package:vmap/src/style/style_model.dart';
import 'package:vmap/vmap.dart';

import 'support/region_server.dart';

const _here = LatLng(36.19, 44.01);
const _canvas = VmapRenderOptions(renderer: VmapRenderer.canvas);
const _config = VmapConfig(rendering: _canvas);
const _land = VmapStyle.json({
  'version': 8,
  'sources': <String, Object?>{},
  'layers': <Object?>[],
});

const _hewler = {
  'class': 'city',
  'name:en': 'Erbil',
  'name:ar': 'أربيل',
  'name:ku': 'Hewlêr',
  'name:he': 'ארביל',
};

Widget _app(
  Widget child, {
  required Locale? locale,
  TextDirection direction = TextDirection.ltr,
}) {
  final inside = Directionality(textDirection: direction, child: child);
  return MediaQuery(
    data: const MediaQueryData(),
    child: locale == null
        ? inside
        : Localizations(
            locale: locale,
            delegates: const [DefaultWidgetsLocalizations.delegate],
            child: inside,
          ),
  );
}

/// What the layer [id] of [style] writes for a feature with [tags].
String _text(VmapStyle style, String id, Map<String, Object?> tags) {
  final sheet = StyleSheet.compile(style.document!, nameKeys: style.names);
  final symbol = sheet.symbols.singleWhere((s) => s.id == id);
  return '${symbol.build.text(EvalContext()..props = tags) ?? ''}';
}

/// Draws [engine] until every tile and name is in, and tells the names.
Future<List<String>> _names(VmapEngine engine, {bool open = false}) async {
  final clock = Stopwatch()..start();
  Future<void> frame() async {
    final recorder = ui.PictureRecorder();
    engine.paint(
      ui.Canvas(recorder),
      const ui.Size(512, 512),
      const VmapCamera(center: _here, zoom: 6.5),
      devicePixelRatio: 1,
    );
    recorder.endRecording().dispose();
    if (open) expect(engine.stats.tilesDrawn, greaterThan(0));
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }

  do {
    expect(clock.elapsed, lessThan(const Duration(seconds: 20)));
    await frame();
  } while (!engine.styleLoaded ||
      engine.stats.tilesLoading > 0 ||
      engine.stats.busy ||
      engine.placeNames().isEmpty);
  return engine.placeNames();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => HttpOverrides.global = null);

  test('a locale is asked for as the tiles tag its names', () {
    List<String> of(String language, {String? script, String? country}) =>
        nameLanguages(
          Locale.fromSubtags(
            languageCode: language,
            scriptCode: script,
            countryCode: country,
          ),
        );
    expect(nameLanguages(null), isEmpty);
    expect(of('en', country: 'GB'), ['en']);
    expect(of('pt', country: 'BR'), ['pt']);
    expect(of('iw'), ['he']);
    expect(of('nb', country: 'NO'), ['nb', 'no']);
    expect(of('nn'), ['nn', 'no']);
    expect(of('zh'), ['zh-Hans', 'zh']);
    expect(of('zh', country: 'TW'), ['zh-Hant', 'zh']);
    expect(of('zh', script: 'Hant'), ['zh-Hant', 'zh']);
    expect(of('zh', script: 'Hans', country: 'HK'), ['zh-Hans', 'zh']);
    expect(of('yue'), ['yue', 'zh-Hant', 'zh']);
    expect(of('sr'), ['sr']);
    expect(of('sr', script: 'Latn'), ['sr-Latn', 'sr']);
    expect(of('pa', country: 'PK'), ['pnb']);
    expect(of('pa', country: 'IN'), ['pa']);
    expect(of('ckb'), ['ckb', 'ku-Arab']);
    expect(of('kmr'), ['kmr', 'ku']);
    expect(of('ku'), ['kmr', 'ku']);
    expect(of('ku', country: 'TR'), ['kmr', 'ku']);
    expect(of('ku', country: 'IQ'), ['ckb', 'ku-Arab']);
    expect(of('ku', script: 'Arab'), ['ckb', 'ku-Arab']);
  });

  test('a sea with many local names has one of them', () {
    const north = {'name': 'North Sea / Nordsee', 'name:en': 'North Sea'};
    const sea = {...north, 'name:de': 'Nordsee', 'name:zh': '北海/北海'};
    String write(List<String> app, [Map<String, Object?> tags = sea]) =>
        _text(VmapStyle.light.inApp(app), 'sea', tags);
    expect(write([]), 'North Sea');
    expect(write(['de']), 'Nordsee');
    expect(write(['de'], north), 'North Sea');
    expect(write(['zh-Hans', 'zh']), '北海/北海');
    expect(write(['fr'], {'name': 'Mer'}), 'Mer');
    const asked = VmapStyle.builtIn(languages: ['de']);
    expect(_text(asked, 'sea', sea), 'Nordsee');
    expect(_text(asked, 'sea', north), 'North Sea');
  });

  test('only the sources whose names change are built again', () {
    StyleSheet sheet(List<String> languages, {bool more = false}) =>
        StyleSheet.compile({
          'version': 8,
          'sources': {
            for (final source in ['app', 'map'])
              source: {
                'type': 'vector',
                'tiles': ['http://127.0.0.1:9/$source/{z}/{x}/{y}'],
              },
          },
          'layers': [
            for (final (id, source, field) in [
              ('own', 'app', ['get', 'title']),
              (
                'city',
                'map',
                [
                  'coalesce',
                  for (final l in languages) ['get', 'name:$l'],
                ],
              ),
              if (more) ('town', 'map', ['get', 'name']),
            ])
              {
                'id': id,
                'type': 'symbol',
                'source': source,
                'source-layer': 'place',
                'layout': {'text-field': field},
              },
          ],
        });
    final english = sheet(['en']);
    expect(english.sources.map((s) => s.name), ['app', 'map']);
    expect(sheet(['ar']).renamedFrom(english), {1});
    expect(sheet(['en']).renamedFrom(english), isEmpty);
    expect(sheet(['ar'], more: true).renamedFrom(english), isNull);
  });

  test('Sorani is the Kurdish written in the Arabic script', () {
    final style = VmapStyle.light.inApp(nameLanguages(const Locale('ckb')));
    String write(Map<String, Object?> names) =>
        _text(style, 'city', {'name': 'مدرسة', ...names});
    expect(write({'name:ku': 'قوتابخانە'}), 'قوتابخانە');
    expect(write({'name:ku': 'Dibistan'}), 'مدرسة');
    expect(write({'name:ckb': 'فێرگە', 'name:ku': 'قوتابخانە'}), 'فێرگە');
    expect(write({}), 'مدرسة');
  });

  test('only the built in style without languages follows the app', () {
    for (final style in const [
      _land,
      VmapStyle.url('u'),
      VmapStyle.builtIn(languages: []),
      VmapStyle.builtIn(languages: ['ar']),
      // ignore: deprecated_member_use_from_same_package
      VmapStyle.builtIn(nameKeys: ['name:ar', 'name']),
    ]) {
      expect(style.inApp(['en']), same(style));
    }
    final english = VmapStyle.light.inApp(['en']);
    expect(english, isNot(VmapStyle.light));
    expect(english, VmapStyle.light.inApp(['en']));
    expect(english.names, isNull, reason: 'the app\'s own labels stay');
    expect(_text(english, 'city', _hewler), 'Erbil');
    expect(_text(english, 'city', {'name': 'هەولێر'}), 'هەولێر');
    expect(
      _text(english.copyWith(languages: []), 'city', {
        ..._hewler,
        'name': 'هەولێر',
      }),
      'هەولێر',
    );
  });

  testWidgets('the map takes the language around it and follows it', (
    tester,
  ) async {
    final c = VmapController(const VmapCamera(center: _here, zoom: 6));
    addTearDown(c.dispose);
    var loads = 0;
    Widget map(
      Locale? locale, {
      TextDirection direction = TextDirection.ltr,
      VmapEngine? engine,
    }) => _app(
      Vmap(
        controller: c,
        config: _config,
        engine: engine,
        style: _land,
        onStyleLoaded: () => loads++,
      ),
      locale: locale,
      direction: direction,
    );
    await tester.pumpWidget(map(const Locale('de', 'AT')));
    final own = c.engine!;
    expect(own.locale, const Locale('de', 'AT'));
    await tester.pump();
    expect(loads, 1);

    await tester.pumpWidget(map(const Locale('ku')));
    expect(c.engine, same(own));
    expect(own.locale, const Locale('kmr'));
    await tester.pumpWidget(
      map(const Locale('ku'), direction: TextDirection.rtl),
    );
    expect(own.locale, const Locale('ckb'));
    await tester.pump();
    expect(loads, 1, reason: 'a style of the app\'s own has no part in it');
    expect(own.style, _land);

    final shared = VmapEngine(style: _land, config: _config);
    addTearDown(shared.dispose);
    expect(shared.locale, isNull);
    await tester.pumpWidget(map(const Locale('fr'), engine: shared));
    expect(shared.locale, const Locale('fr'));
  });

  testWidgets('without an app around it the names are local', (tester) async {
    final c = VmapController(const VmapCamera(center: _here, zoom: 6));
    addTearDown(c.dispose);
    await tester.pumpWidget(
      _app(Vmap(controller: c, config: _config, style: _land), locale: null),
    );
    expect(c.engine!.locale, isNull);
  });

  testWidgets('two maps in two languages do not fight over one engine', (
    tester,
  ) async {
    final engine = VmapEngine(style: _land, config: _config);
    addTearDown(engine.dispose);
    VmapEngineOwner owner(String language) => VmapEngineOwner(
      options: const VmapEngineOptions(),
      onError: (_) {},
      engine: engine,
      locale: Locale(language),
    );
    final one = owner('en'), two = owner('ar');
    addTearDown(one.dispose);
    addTearDown(two.dispose);
    expect(engine.locale, const Locale('ar'));
    one.update(
      options: const VmapEngineOptions(),
      markers: const [],
      engine: engine,
      locale: const Locale('en'),
    );
    expect(engine.locale, const Locale('ar'));
  });

  test(
    'names change on the open map without asking for a tile again',
    () async {
      final server = await RegionServer.start();
      server
        ..placeName = 'هەولێر'
        ..placeTags = _hewler;
      final cache = await Directory.systemTemp.createTemp('vmap-language');
      addTearDown(() => cache.delete(recursive: true));
      final style = VmapStyle.builtIn(
        tileJsonUrl: '${server.address}/tiles.json',
      );
      final engine = VmapEngine.withOptions(
        VmapEngineOptions(
          style: style,
          config: VmapConfig(
            cache: VmapCache(cache.path),
            workers: 1,
            rendering: _canvas,
          ),
        ),
        locale: const Locale('en'),
      );
      addTearDown(engine.dispose);
      expect(await _names(engine), ['Erbil']);
      final asked = server.tilesAsked.length;
      for (final (locale, name) in const [
        (Locale('ar'), 'أربيل'),
        (Locale('he'), 'ארביל'),
        (Locale('kmr'), 'Hewlêr'),
        (Locale('ckb'), 'هەولێر'),
        (Locale('sv'), 'هەولێر'),
        (null, 'هەولێر'),
      ]) {
        engine.locale = locale;
        await Future<void>.delayed(Duration.zero);
        expect(await _names(engine, open: true), [name], reason: '$locale');
      }
      engine.style = style.copyWith(languages: ['en']);
      await Future<void>.delayed(Duration.zero);
      expect(await _names(engine), ['Erbil']);
      expect(server.tilesAsked.length, asked);
    },
  );

  test('a region kept in one language is read in another', () async {
    final server = await RegionServer.start();
    server
      ..placeName = 'هەولێر'
      ..placeTags = _hewler;
    final folder = await Directory.systemTemp.createTemp('vmap-language');
    addTearDown(() => folder.delete(recursive: true));
    final config = VmapConfig(
      cache: VmapCache(folder.path),
      workers: 1,
      rendering: _canvas,
    );
    final style = VmapStyle.builtIn(
      tileJsonUrl: '${server.address}/tiles.json',
    );
    final last = await VmapOffline(config)
        .download(
          VmapRegion(
            name: 'erbil',
            style: style,
            bounds: const VmapBounds(LatLng(30, 38), LatLng(42, 50)),
            maxZoom: 8,
          ),
        )
        .last;
    expect(last.region!.complete, isTrue);
    await server.stop();
    for (final (locale, name) in const [
      (Locale('ar'), 'أربيل'),
      (Locale('en'), 'Erbil'),
    ]) {
      final engine = VmapEngine.withOptions(
        VmapEngineOptions(style: style, config: config),
        locale: locale,
      );
      expect(await _names(engine), [name]);
      engine.dispose();
    }
  });
}
