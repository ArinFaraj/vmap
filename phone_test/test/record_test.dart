import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:phone_test/measure.dart';
import 'package:phone_test/record.dart';
import 'package:phone_test/steps.dart';

void main() {
  test('frames are told by median, 99th percentile, slowest and late', () {
    final frames = Frames();
    for (var i = 1; i <= 100; i++) {
      frames.add(i * 100, 1000, 9950);
    }
    expect('$frames', 'ui 5.0/9.9/10.0, raster 1.0/1.0/1.0, 1.0% of 100 late');
    expect('${Frames()}', 'no frames');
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
    expect(shortTour, hasLength(11));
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
