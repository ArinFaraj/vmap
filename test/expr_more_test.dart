import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/style/expr.dart';

Object? _eval(Object? json, [Map<String, Object?> props = const {}]) =>
    compileExpr(json)(EvalContext()..props = props);

Object? _run(Object? json) => compileExpr(json)(EvalContext());

void main() {
  test('hsl and hsla make colours', () {
    final green = _run(['hsl', 120, 100, 50])! as Rgba;
    expect([green.r, green.g, green.b, green.a], [0, 1, 0, 1]);
    expect((_run(['hsla', 0, 100, 50, 0.5])! as Rgba).a, 0.5);
  });

  test('split and join', () {
    expect(_run(['split', 'a,b,c', ',']), ['a', 'b', 'c']);
    expect(
      _run([
        'join',
        ['split', 'a,b,c', ','],
        ' - ',
      ]),
      'a - b - c',
    );
  });

  test('number-format keeps the digits it is asked for', () {
    expect(
      _run([
        'number-format',
        3.14159,
        {'max-fraction-digits': 2},
      ]),
      '3.14',
    );
    expect(_run(['number-format', 3.10, <String, Object?>{}]), '3.1');
    expect(_run(['number-format', 3, <String, Object?>{}]), '3');
    expect(
      _run([
        'number-format',
        3,
        {'min-fraction-digits': 1, 'max-fraction-digits': 3},
      ]),
      '3.0',
    );
  });

  test('a collator sets case aside unless told to keep it', () {
    expect(
      _run([
        '==',
        'Erbil',
        'erbil',
        ['collator', <String, Object?>{}],
      ]),
      isTrue,
    );
    expect(
      _run([
        '!=',
        'Erbil',
        'erbil',
        ['collator', <String, Object?>{}],
      ]),
      isFalse,
    );
    expect(
      _run([
        '==',
        'Erbil',
        'erbil',
        [
          'collator',
          {'case-sensitive': true},
        ],
      ]),
      isFalse,
    );
    expect(
      _run([
        '<',
        'a',
        'B',
        ['collator', <String, Object?>{}],
      ]),
      isTrue,
    );
  });

  test('get and has read an object given to them', () {
    const from = [
      'literal',
      {'x': 1},
    ];
    expect(_run(['get', 'x', from]), 1);
    expect(_run(['has', 'x', from]), isTrue);
    expect(_run(['has', 'y', from]), isFalse);
  });

  test('number-format groups thousands', () {
    expect(
      _run(['number-format', 1234567.891, <String, Object?>{}]),
      '1,234,567.891',
    );
    expect(_run(['number-format', -1234, <String, Object?>{}]), '-1,234');
  });

  test('type assertions pass over a value of another type', () {
    expect(_run(['number', '1', -1]), -1);
    expect(_run(['string', 1, 'x']), 'x');
    expect(
      _run([
        'array',
        'number',
        [
          'literal',
          [1, 2],
        ],
      ]),
      [1, 2],
    );
    expect(
      _run([
        'array',
        'string',
        [
          'literal',
          [1, 2],
        ],
      ]),
      isNull,
    );
  });

  test('a collator can set accents aside', () {
    expect(
      _run([
        '==',
        'Hewlêr',
        'hewler',
        ['collator', <String, Object?>{}],
      ]),
      isTrue,
    );
    expect(
      _run([
        '==',
        'Hewlêr',
        'hewler',
        [
          'collator',
          {'diacritic-sensitive': true},
        ],
      ]),
      isFalse,
    );
  });

  test('an icon falls back through the images it coalesces', () {
    final icon = compileIcon([
      'coalesce',
      ['image', 'missing'],
      ['image', 'dot'],
    ])(EvalContext());
    expect(icon, 'missing${imageChoice}dot');
  });

  test('text is counted and cut by character, not by UTF-16 unit', () {
    expect(_run(['length', '\u{1F600}a']), 2);
    expect(_run(['slice', '\u{1F600}ab', 1]), 'ab');
  });

  test('a transition eases from one value to the next over its span', () {
    final expr = compileExpr([r'$transition', 0, 10, 1000, 500, 100]);
    num at(double ms) => expr(EvalContext()..nowMs = ms)! as num;
    expect(at(1000), 0);
    expect(at(1100), 0);
    expect(at(1350), closeTo(5, 1e-9));
    expect(at(1600), 10);
  });

  test('the text of a zoom function has its tokens filled in', () {
    final text = compileText({
      'stops': [
        [0, '{name}'],
        [22, ''],
      ],
    });
    final c = EvalContext()
      ..zoom = 0
      ..props = {'name': 'X'};
    expect(text(c), 'X');
  });

  test('the text of an expression keeps its braces', () {
    final text = compileText([
      'step',
      ['zoom'],
      '{name}',
      10,
      '',
    ]);
    final c = EvalContext()
      ..zoom = 0
      ..props = {'name': 'X'};
    expect(text(c), '{name}');
  });

  test('step and interpolate give nothing for an input that is no number', () {
    final c = EvalContext()..props = {'zero': 0};
    final nan = [
      '/',
      0,
      ['get', 'zero'],
    ];
    expect(compileExpr(['step', nan, 1, 2, 2])(c), isNull);
    expect(
      compileExpr([
        'interpolate',
        ['linear'],
        nan,
        1,
        1,
        2,
        2,
      ])(c),
      isNull,
    );
  });

  test('let binds a value that var reads', () {
    expect(
      _eval(
        [
          'let',
          'a',
          ['get', 'n'],
          [
            '+',
            ['var', 'a'],
            ['var', 'a'],
          ],
        ],
        {'n': 4},
      ),
      8,
    );
  });

  test('slice and index-of work on strings and lists', () {
    expect(_eval(['slice', 'vector', 1, 4]), 'ect');
    expect(_eval(['slice', 'vector', -3]), 'tor');
    expect(_eval(['index-of', 'c', 'abc']), 2);
    expect(
      _eval([
        'index-of',
        2,
        [
          'literal',
          [1, 2, 3],
        ],
      ]),
      1,
    );
  });

  test('a cubic-bezier interpolation is eased', () {
    final at = _eval(
      [
        'interpolate',
        ['cubic-bezier', 0.42, 0, 1, 1],
        ['get', 'x'],
        0,
        0,
        10,
        100,
      ],
      {'x': 2.5},
    );
    expect(at, lessThan(25));
    expect(at, greaterThan(0));
  });

  test('oklab, oklch and display-p3 colours are read', () {
    List<int> bytes(String color) {
      final c = Rgba.of(color)!;
      return [
        for (final v in [c.r, c.g, c.b, c.a]) (v * 255).round(),
      ];
    }

    expect(bytes('oklab(100% 0 0)'), [255, 255, 255, 255]);
    expect(bytes('oklch(62.8% 0.2577 29.23)'), [255, 0, 0, 255]);
    expect(bytes('oklch(0.628 0.2577 0.0812turn / 50%)'), [255, 0, 0, 128]);
    expect(bytes('color(display-p3 1 1 1)'), [255, 255, 255, 255]);
    expect(bytes('color(display-p3 0 1 none)'), [0, 255, 0, 255]);
    for (final wrong in ['oklab(1 2)', 'oklch(1 2 3%)', 'color(srgb 1 1 1)']) {
      expect(Rgba.of(wrong), isNull, reason: wrong);
    }
  });

  test('colours are mixed through OKLab and OKLCH', () {
    List<int> middle(String space, String from, String to) {
      final c =
          _eval(
                [
                  'interpolate-$space',
                  ['linear'],
                  ['get', 'x'],
                  0,
                  from,
                  1,
                  to,
                ],
                {'x': 0.5},
              )!
              as Rgba;
      return [
        for (final v in [c.r, c.g, c.b]) (v * 255).round(),
      ];
    }

    expect(middle('oklab', 'black', 'white'), [99, 99, 99]);
    expect(middle('oklch', 'black', 'white'), [99, 99, 99]);
    final grey = middle(
      'oklab',
      'oklab(0.7 0.1 0.05)',
      'oklab(0.7 -0.1 -0.05)',
    );
    expect(grey.toSet(), hasLength(1));
    final red = middle('oklch', 'white', 'red');
    expect(red[0], greaterThan(red[1] + 40), reason: 'a grey has no hue');
  });

  test('numbers without end write as JavaScript writes them', () {
    const endless = ['/', 1, 0];
    expect(_run(['concat', endless, '']), 'Infinity');
    expect(_run(['to-string', 1e20]), '100000000000000000000');
    expect(_run(['to-string', -0.0]), '0');
    expect(
      _run([
        'to-string',
        [
          'literal',
          [1.0, 'a', null, double.nan],
        ],
      ]),
      '[1,"a",null,null]',
    );
  });

  test('an index that is no number does not throw', () {
    const endless = ['/', 1, 0];
    expect(_run(['slice', 'abc', endless]), 'abc');
    expect(_run(['index-of', 'c', 'abc', endless]), 2);
    expect(
      _run([
        'at',
        endless,
        [
          'literal',
          [1],
        ],
      ]),
      isNull,
    );
    expect(
      _run([
        'number-format',
        1.5,
        {'min-fraction-digits': endless, 'max-fraction-digits': -3},
      ]),
      '2',
    );
  });

  test('a remainder has the sign of what is divided, as in JavaScript', () {
    expect(_run(['%', -7, 5]), -2);
    expect(_run(['%', 7, -5]), 2);
  });

  test('what is not a number is neither over nor under another', () {
    const none = ['/', 0, 0];
    for (final op in ['<', '<=', '>', '>=']) {
      expect(_run([op, none, 1]), isFalse);
    }
    expect(_run(['<=', 0, -0.0]), isTrue);
  });

  test('a colour channel out of range makes no colour', () {
    expect(_run(['rgb', 256, 0, 0]), isNull);
    expect(
      _run([
        'rgb',
        ['/', 1, 0],
        0,
        0,
      ]),
      isNull,
    );
  });

  test('a property is looked for by a name worked out', () {
    const has = [
      'has',
      ['concat', 'name:', 'ku'],
    ];
    expect(_eval(has, const {'name:ku': 'x'}), isTrue);
    expect(_eval(has, const {'name': 'x'}), isFalse);
  });

  test('a line is within one of several polygons, whatever the others cut', () {
    Map<String, Object?> square(num from, num to) => {
      'type': 'Polygon',
      'coordinates': [
        [
          [from, from],
          [to, from],
          [to, to],
          [from, to],
          [from, from],
        ],
      ],
    };
    final within = compileExpr([
      'within',
      {
        'type': 'GeometryCollection',
        'geometries': [square(0, 10), square(4, 20)],
      },
    ]);
    bool holds(String type, List<double> lonLats) =>
        within(
              EvalContext()
                ..geometryType = type
                ..lonLats = () => [lonLats],
            )!
            as bool;
    expect(holds('LineString', [1, 1, 9, 9]), isTrue);
    expect(holds('LineString', [1, 1, 15, 15]), isFalse);
    expect(holds('Point', [4, 5]), isTrue);
    expect(holds('Point', [10, 3]), isFalse);
  });
}
