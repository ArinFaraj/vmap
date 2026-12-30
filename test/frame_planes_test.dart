import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/render/frame_planes.dart';
import 'package:vmap/src/render/noting_canvas.dart';
import 'package:vmap/src/render/page_frames.dart';

final _paint = ui.Paint();
const _rect = ui.Rect.fromLTWH(0, 0, 10, 10);

void main() {
  bool drawn(FramePlanes planes, void Function(ui.Canvas canvas) draw) {
    draw(planes.begin());
    planes.end();
    return planes.same;
  }

  void sky(FramePlanes planes, Object look) =>
      planes.known(look, () => planes.canvas.drawRect(_rect, _paint));

  test('pictures are the same while all they show says it is', () {
    final planes = FramePlanes();
    expect(drawn(planes, (_) => sky(planes, 1)), isFalse);
    expect(drawn(planes, (_) => sky(planes, 1)), isTrue);
    expect(drawn(planes, (_) => sky(planes, 2)), isFalse);
    expect(drawn(planes, (_) => sky(planes, 2)), isTrue);
    expect(drawn(planes, (_) {}), isFalse);
    expect(drawn(planes, (_) {}), isTrue);
  });

  test('anything else drawn makes them new, in that frame and the next', () {
    final planes = FramePlanes();
    drawn(planes, (_) => sky(planes, 1));
    void more(ui.Canvas canvas) {
      canvas.drawRect(_rect, _paint);
      sky(planes, 1);
    }

    expect(drawn(planes, more), isFalse);
    expect(drawn(planes, more), isFalse);
    expect(drawn(planes, (_) => sky(planes, 1)), isFalse);
    expect(drawn(planes, (_) => sky(planes, 1)), isTrue);
  });

  test('the same drawn over another image is not the same', () {
    final planes = FramePlanes();
    void under(ui.Canvas _) {
      sky(planes, 1);
      planes.hand(const [], null);
    }

    void over(ui.Canvas _) {
      planes.hand(const [], null);
      sky(planes, 1);
    }

    drawn(planes, under);
    expect(drawn(planes, under), isTrue);
    expect(drawn(planes, over), isFalse);
    expect(
      drawn(planes, (_) => planes.hand(const [], null).drawPaint(_paint)),
      isFalse,
    );
  });

  test('what the page fills costs no picture while it changes', () {
    final planes = FramePlanes()..fillsUnder = true;
    PlainFill fill(int color) => PlainFill(0, 10, [ui.Color(color)]);
    void filled(int color, {bool image = true}) {
      planes.known(
        color,
        () => planes.canvas.drawRect(_rect, _paint),
        plain: fill(color),
      );
      if (image) planes.hand(const [], null);
    }

    drawn(planes, (_) => filled(0xFF000001));
    expect(drawn(planes, (_) => filled(0xFF000002)), isTrue);
    expect(planes.gpu.single.under.single.colors, [const ui.Color(0xFF000002)]);
    drawn(planes, (_) => filled(0xFF000003, image: false));
    expect(planes.gpu.single.under, hasLength(1));

    planes.fillsUnder = false;
    drawn(planes, (_) => filled(0xFF000004));
    expect(drawn(planes, (_) => filled(0xFF000005)), isFalse);
    expect(planes.gpu.single.under, isEmpty);
  });

  test('without an image the canvas stays over what the page fills', () {
    final planes = FramePlanes()..fillsUnder = true;
    planes.begin();
    planes.known(
      1,
      () {},
      plain: const PlainFill(0, 10, [ui.Color(0xFF000001)]),
    );
    planes.canvas.drawRect(_rect, _paint);
    planes.end();
    expect(planes.gpu.single.under, hasLength(1));
    expect(planes.pictures, hasLength(2));
    expect(
      planes.pictures.last.approximateBytesUsed,
      greaterThan(planes.pictures.first.approximateBytesUsed),
    );
  });

  test('a frame the page refuses leaves its fills alone', () {
    final planes = FramePlanes()
      ..fillsUnder = true
      ..takes = (_) => false;
    planes.begin();
    planes.known(
      1,
      () {},
      plain: const PlainFill(0, 10, [ui.Color(0xFF000001)]),
    );
    expect(planes.take(2), isFalse);
    planes.end();
    expect(planes.gpu, isEmpty);
    expect(planes.pictures, hasLength(1));
  });

  test('what lies over an image stays with the canvas', () {
    final planes = FramePlanes()..fillsUnder = true;
    void over(int look) {
      planes
        ..hand(const [], null)
        ..known(
          look,
          () => planes.canvas.drawRect(_rect, _paint),
          plain: const PlainFill(0, 10, [ui.Color(0xFF000001)]),
        );
    }

    drawn(planes, (_) => over(1));
    expect(drawn(planes, (_) => over(1)), isTrue);
    expect(drawn(planes, (_) => over(2)), isFalse);
    expect(planes.gpu.single.under, isEmpty);
  });

  test('moving and cutting a canvas draws nothing', () {
    final canvas = NotingCanvas(ui.Canvas(ui.PictureRecorder()));
    canvas
      ..save()
      ..translate(1, 2)
      ..clipRect(_rect)
      ..restore();
    expect(canvas.drew, isFalse);
    canvas.drawCircle(ui.Offset.zero, 1, _paint);
    expect(canvas.drew, isTrue);
  });

  group('frames of a page', () {
    late List<void Function(Duration now)> asked;
    late PageFrames frames;
    late List<String> ran;
    setUp(() {
      asked = [];
      ran = [];
      frames = PageFrames(asked.add);
    });
    void frame() {
      final now = [...asked];
      asked.clear();
      for (final run in now) {
        run(const Duration(milliseconds: 7));
      }
    }

    test('paint after all that begins them, once asked for', () {
      frames
        ..paint(() => ran.add('paint'))
        ..begin(() => ran.add('begin'));
      expect(asked, hasLength(1));
      frame();
      expect(ran, ['begin', 'paint']);
      frame();
      expect(ran, hasLength(2));
      expect(frames.now, const Duration(milliseconds: 7));
    });

    test('paint what changed as they begin, and what changed later next', () {
      frames.begin(
        () => frames.paint(() {
          ran.add('paint');
          frames
            ..paint(() => ran.add('paint again'))
            ..begin(() => ran.add('begin again'));
        }),
      );
      frame();
      expect(ran, ['paint']);
      frame();
      expect(ran, ['paint', 'begin again', 'paint again']);
    });

    test('paint though something failed as they began', () {
      frames
        ..begin(() => throw StateError('no'))
        ..paint(() => ran.add('paint'));
      expect(frame, throwsStateError);
      expect(ran, ['paint']);
    });
  });
}
