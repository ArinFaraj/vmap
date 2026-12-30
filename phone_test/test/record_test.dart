import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:phone_test/mappings.dart';
import 'package:phone_test/measure.dart';
import 'package:phone_test/record.dart';
import 'package:phone_test/steps.dart';
import 'package:vmap/debug.dart';

void main() {
  test('frames are told by median, 99th percentile, slowest and late', () {
    final frames = Frames();
    for (var i = 1; i <= 100; i++) {
      frames.add(i * 100, 1000, 9950);
    }
    expect(
      '$frames',
      'ui 5.0/9.9/10.0, raster 1.0/1.0/1.0, 1.0% of 100 late '
          '(1 by ui, 0 by raster, 0 by both)',
    );
    expect('${Frames()}', 'no frames');
    final late = Frames()
      ..add(9, 1, 8)
      ..add(1, 9, 8)
      ..add(1, 9, 8)
      ..add(9, 9, 8)
      ..add(1, 1, 8);
    expect(
      '$late',
      endsWith('80.0% of 5 late (1 by ui, 2 by raster, 1 by both)'),
    );
  });

  test('the slowest paints are told, slowest first, without empty parts', () {
    final timings = VmapTimings();
    final slow = SlowPaints();
    expect(paintsOf(timings, slow), 'the map painted nothing');
    for (var i = 1; i <= 12; i++) {
      timings.frame(
        paint: i * 1000,
        labels: 500,
        place: 100,
        raster: 0,
        prep: 200,
        draw: 0,
        unpack: 0,
        describe: () =>
            't=$i paint=${i * 1000} prep=0 glyphs=0/0 z=15.10 '
            'tiles=20+0 cached=0 draw=1.2 cpu=0',
      );
    }
    slow.take(timings, 1500000);
    final lines = paintsOf(timings, slow).split('\n      ');
    expect(
      lines.first,
      '12 paints, mean 6.5 (labels 0.5, of it placing 0.1), '
      'most 12.0 (labels 0.5, tiles 0.2), 4 over 8 ms, '
      'shadows drawn 0 times',
    );
    expect(
      lines[1],
      '1.5 s in: t=12 paint=12000 z=15.10 tiles=20+0 draw=1.2 cpu=0',
    );
    expect(lines, hasLength(8));
    expect(slow.overLong, isNull);
  });

  test('a freeze is told however many slow paints follow it', () {
    final timings = VmapTimings();
    final slow = SlowPaints();
    void paint(int micros) => timings.frame(
      paint: micros,
      labels: 0,
      place: 0,
      raster: 0,
      prep: 0,
      draw: 0,
      unpack: 0,
      describe: () => 't=1 paint=$micros buildings=$micros',
    );
    for (var i = 0; i < 1000; i++) {
      paint(i == 3 ? 154100 : 6000 + i);
      slow.take(timings, i * 10000);
    }
    expect(
      slow.overLong,
      '1 paints over 50 ms:\n'
      '         0.0 s in: t=1 paint=154100 buildings=154100',
    );
    expect(slow.others, hasLength(10));
    expect(slow.others.first, contains('paint=6999'));
    final frames = Frames()
      ..add(1000, 1000, 8333)
      ..add(155200, 3000, 8333, at: 12340000);
    expect(frames.overLong, '1 frames over 50 ms: 12.3 s in ui 155 raster 3');
  });

  test('mappings of the driver are summed by kind and size', () {
    final mappings = Mappings.of(
      '''
7a0000000000-7a0000100000 rw-s 00000000 00:05 71 /dev/mali0
Size:               1024 kB
Rss:                 512 kB
7a0000100000-7a0000110000 rw-s 00000000 00:05 71 /dev/mali0
Rss:                  64 kB
7a0000200000-7a0000210000 rw-s 00000000 00:05 71 /dev/mali0
Rss:                   0 kB
7a0001000000-7a0001800000 rw-s 00000000 00:0c 90011 /dmabuf:gralloc_90011
Rss:                8192 kB
7a0002000000-7a0002001000 r--p 00000000 00:0c 9 /system/lib64/libGLES_mali.so
Rss:                   4 kB
7a0003000000-7a0004000000 rw-p 00000000 00:00 0 [anon:scudo:primary]
Rss:               16000 kB
7b0000000000-7b4000000000 ---p 00000000 00:00 0 [anon:scudo:primary_reserve]
Rss:                   0 kB
ffffffffff600000-ffffffffff601000 --xp 00000000 00:00 0 [vsyscall]
Rss:                   0 kB
'''
          .split('\n'),
    );
    expect(
      mappings.summary(),
      'mali 1 MB in 3, 0 MB of it resident (2 x 64 KB, 1 x 1024 KB); '
      'dmabuf and gralloc 8 MB in 1, 8 MB of it resident (1 x 8192 KB)',
    );
    final own = File('/proc/self/smaps');
    if (own.existsSync()) {
      expect(Mappings.of(own.readAsLinesSync()).largest(), isNotEmpty);
    }
    expect(mappings.largest(), hasLength(3));
    expect(mappings.largest().first, startsWith('[anon:scudo:primary]: 16 MB'));
    expect(mappings.largest()[1], startsWith('/dmabuf:gralloc_'));
    expect(
      Mappings.of(const []).summary(),
      'mali none; dmabuf and gralloc none',
    );
  });

  test('a run goes on where the app ended', () {
    final folder = Directory.systemTemp.createTempSync('phone_test');
    addTearDown(() => folder.deleteSync(recursive: true));
    Record.open(folder.path)
      ..started = true
      ..step = 2
      ..facts.add('A phone')
      ..answers[0] = Answer(
        'One',
        verdict: 'fine',
        measured: '3 frames',
        refused: 2,
      )
      ..answers[1] = Answer(
        'Two',
        verdict: 'WRONG',
        note: 'it blinks',
        canvas: 'from 1.0 s in to the end',
      )
      ..fault('Dart: broken\nat a line', at: '1.5 s in', where: ['main'])
      ..fault('Dart: broken\nat another', at: '3.0 s in')
      ..step = 3
      ..fault('Dart: broken');
    Record.open(folder.path).save();
    final again = Record.open(folder.path);
    expect(again.step, 3);
    expect(again.started, isTrue);
    expect(
      again.text(),
      'vmap phone test: 1 fine, 1 wrong, 0 skipped\n'
      'A phone\n'
      'THE GPU RENDERER GAVE UP in 1 steps, marked CANVAS: what was seen there '
      'says nothing of the GPU renderer.\n'
      'The GPU refused 2 frames in 1 steps and was asked again.\n'
      'Frames: median/p99/slowest in ms. Late: longer than the screen waits. '
      'Empty patches and GPU behind: in how many frames.\n'
      '\n'
      '1 One: fine\n'
      '   2 frames refused by the GPU\n'
      '   3 frames\n'
      '2 Two: WRONG [CANVAS, not the GPU: from 1.0 s in to the end] - it '
      'blinks\n'
      '\n'
      'Faults told:\n'
      '2 x Step 3: Dart: broken\n'
      '   1.5 s in to 3.0 s in\n'
      '   main\n'
      '1 x Step 4: Dart: broken',
    );
  });

  test('a fault in every frame keeps its count and the first place', () {
    final folder = Directory.systemTemp.createTempSync('phone_test');
    addTearDown(() => folder.deleteSync(recursive: true));
    final record = Record.open(folder.path);
    for (var i = 0; i < 631; i++) {
      record.fault('Flutter: -1', at: '$i', where: ['place $i']);
    }
    record.save();
    final fault = Record.open(folder.path).faults.values.single;
    expect((fault.count, fault.first, fault.last), (631, '0', '630'));
    expect(fault.where, ['place 0']);
  });

  test('a stack keeps its top and the first lines of the map', () {
    final stack = StackTrace.fromString(
      [
        for (var i = 0; i < 9; i++) '#$i      a (package:flutter/a.dart:$i)',
        '#9      paint (package:vmap/src/engine.dart:9)',
      ].join('\n'),
    );
    expect(Record.placesOf(stack), [
      for (var i = 0; i < 4; i++) '#$i a (package:flutter/a.dart:$i)',
      '#9 paint (package:vmap/src/engine.dart:9)',
    ]);
  });

  test('a short run stays one, and its steps are of the full tour', () {
    final folder = Directory.systemTemp.createTempSync('phone_test');
    addTearDown(() => folder.deleteSync(recursive: true));
    Record.open(folder.path)
      ..short = true
      ..save();
    final again = Record.open(folder.path);
    expect(again.short, isTrue);
    expect(again.text(), startsWith('vmap phone test, short tour: 0 fine'));
    expect(shortTour, hasLength(7));
    expect(fullTour, containsAll(shortTour));
  });

  test('a run that an older build left starts afresh', () {
    final folder = Directory.systemTemp.createTempSync('phone_test');
    addTearDown(() => folder.deleteSync(recursive: true));
    File('${folder.path}/run.json').writeAsStringSync(
      '{"answers":{},"facts":[],"faults":{"App ended in step 1: crash":1},'
      '"step":4,"started":true,"finished":false}',
    );
    final record = Record.open(folder.path);
    expect((record.step, record.started), (0, false));
  });

  test('a damaged file starts afresh', () {
    final folder = Directory.systemTemp.createTempSync('phone_test');
    addTearDown(() => folder.deleteSync(recursive: true));
    File('${folder.path}/run.json').writeAsStringSync('{"step": 4');
    expect(Record.open(folder.path).step, 0);
  });
}
