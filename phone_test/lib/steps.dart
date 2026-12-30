import 'dart:ui' show Offset;

import 'package:vmap/vmap.dart';

import 'director.dart';
import 'fingers.dart';
import 'scenes.dart';

/// What a step needs of the page besides a map and two buttons.
///
/// A step that is [once] can be answered when it has played to its end.
enum StepKind { usual, once, pins, offline, background, long }

/// One thing to look at or to do.
class CheckStep {
  const CheckStep(
    this.title,
    this.text, {
    required this.camera,
    this.style = VmapStyle.light,
    this.play,
    this.scene,
    this.kind = StepKind.usual,
    this.paints = false,
    this.fingers,
    this.looks = const [],
  });

  final String title, text;
  final VmapCamera camera;
  final VmapStyle style;
  final Future<void> Function(Director)? play;
  final Scene Function()? scene;
  final StepKind kind;

  /// Whether the result tells what the map's own paints took.
  final bool paints;

  /// What a tour that plays by itself does where a person would touch the map.
  final Future<void> Function(Fingers)? fingers;

  /// Other styles to take pictures of once the step is measured.
  final List<(String name, VmapStyle style)> looks;
}

Future<void> _fling(Fingers f) async {
  await f.drag(const Offset(0.5, 0.7), const Offset(0.6, 0.3));
  await f.rest(2);
  await f.drag(const Offset(0.8, 0.5), const Offset(0.2, 0.55));
  await f.rest(2);
  await f.drag(const Offset(0.4, 0.3), const Offset(0.5, 0.7));
  await f.rest(3);
}

Future<void> _pinch(Fingers f) async {
  for (final (from, to) in const [(0.2, 0.7), (0.2, 0.7), (0.7, 0.2)]) {
    await f.pinch(from, to);
    await f.rest(2.5);
  }
  for (var i = 0; i < 2; i++) {
    await f.tap(const Offset(0.8, 0.4));
    await f.rest(0.1);
  }
  await f.rest(3);
}

Future<void> _tilt(Fingers f) async {
  await f.tilt(0.7, 0.3, millis: 900);
  await f.rest(1);
  await f.drag(const Offset(0.5, 0.4), const Offset(0.5, 0.7));
  await f.rest(3);
  await f.drag(const Offset(0.5, 0.7), const Offset(0.5, 0.35));
  await f.rest(3);
}

Future<void> _quickTilt(Fingers f) async {
  for (final (from, to) in const [(0.6, 0.4), (0.4, 0.6), (0.65, 0.35)]) {
    await f.tilt(from, to, millis: 120);
    await f.rest(2);
  }
}

Future<void> _turnGlobe(Fingers f) async {
  await f.drag(const Offset(0.7, 0.5), const Offset(0.3, 0.5), millis: 600);
  await f.rest(2);
  await f.drag(const Offset(0.5, 0.35), const Offset(0.5, 0.7), millis: 600);
  await f.rest(3);
}

Future<void> _peak(Fingers f) async {
  await f.drag(const Offset(0.5, 0.5), const Offset(0.65, 0.65), millis: 900);
  await f.rest(1.5);
  await f.pinch(0.3, 0.6, millis: 700);
  await f.rest(1.5);
  await f.pinch(0.6, 0.3, millis: 700);
  await f.rest(3);
}

const erbil = LatLng(36.1912, 44.0092);
const _square = LatLng(48.86555, 2.32115);
const _paris = LatLng(48.8606, 2.3376);
const _hills = VmapStyle.builtIn(hills: VmapHills());
const _local = VmapStyle.builtIn(languages: []);

const _city = VmapCamera(center: erbil, zoom: 14);
const _newYork = VmapCamera(
  center: LatLng(40.7069, -74.0113),
  zoom: 15.1,
  pitch: 68,
  bearing: 28,
);
const _globe = VmapCamera(center: LatLng(28, 38), zoom: 1.7);
const _citadel = VmapCamera(center: erbil, zoom: 16.4, pitch: 62, bearing: -20);
const _louvre = VmapCamera(center: _paris, zoom: 15.8, pitch: 60, bearing: 30);
const _matterhorn = VmapCamera(
  center: LatLng(45.9763, 7.6586),
  zoom: 12.6,
  pitch: 63,
  bearing: 222,
);

const _alps = VmapCamera(center: LatLng(46.4, 9.2), zoom: 3.6, pitch: 60);
const _overParis = VmapCamera(center: _paris, zoom: 14.6, pitch: 60);

/// A plain map with every name in [font], on ground of the colour [land]. Each
/// font has an address of its own, so that its style numbers it anew.
VmapStyle _names(String font, String land) => VmapStyle.json({
  'version': 8,
  'glyphs':
      'https://tiles.openfreemap.org/fonts/{fontstack}/{range}.pbf'
      '?names=${Uri.encodeComponent(font)}',
  'sources': {
    'map': {'type': 'vector', 'url': 'https://tiles.openfreemap.org/planet'},
  },
  'layers': [
    {
      'id': 'land',
      'type': 'background',
      'paint': {'background-color': land},
    },
    {
      'id': 'water',
      'type': 'fill',
      'source': 'map',
      'source-layer': 'water',
      'paint': {'fill-color': '#a8c8e0'},
    },
    {
      'id': 'names',
      'type': 'symbol',
      'source': 'map',
      'source-layer': 'place',
      'layout': {
        'text-field': '{name}',
        'text-font': [font],
        'text-size': 20,
      },
    },
  ],
});

final _thick = _names('Noto Sans Bold', '#ffffff');
final _slanted = _names('Noto Sans Italic', '#cfe8cf');

const _amsterdam = VmapCamera(center: LatLng(52.3731, 4.8926), zoom: 12);

final sulaymaniyah = VmapRegion(
  name: 'sulaymaniyah',
  bounds: const VmapBounds(LatLng(35.53, 45.38), LatLng(35.59, 45.48)),
  maxZoom: 16,
);

Future<void> _circle(Director d) async {
  await d.rest(1);
  for (var i = 0; i < 6; i++) {
    await d.turn(60, 6);
  }
}

Future<void> _riseAndCircle(Director d) async {
  await d.rest(5);
  await d.ease(_newYork.copyWith(pitch: 0), 4);
  await d.rest(2);
  await d.ease(_newYork, 4);
  await _circle(d);
}

Future<void> _through(Director d, List<VmapCamera> cameras) async {
  for (final camera in cameras) {
    await d.rest(3.5);
    await d.fly(camera);
  }
  await d.rest(3.5);
}

/// How long each part of the long run moves. Tests shorten it.
const longPart = Duration(
  seconds: int.fromEnvironment('LONG', defaultValue: 60),
);

/// A part of the long run, after which the map stays open and still.
class LongPart {
  const LongPart(
    this.name,
    this.play, {
    this.start = _newYork,
    this.oneFrame = false,
  });

  final String name;
  final Future<void> Function(Director) play;
  final VmapCamera start;

  /// Whether only one frame may wait for the GPU, not two.
  final bool oneFrame;
}

/// The same drive with one thing changed each time, to tell which use of the
/// GPU makes its driver keep memory.
final longParts = [
  LongPart('New York alone', (d) => d.turn(60, longPart.inSeconds / 10)),
  LongPart('four cities', _cities),
  LongPart(
    'four cities, flat',
    (d) => _cities(d, flat: true),
    start: _newYork.copyWith(pitch: 0),
  ),
  LongPart('four cities, one frame waiting', _cities, oneFrame: true),
];

/// Flies through four cities and turns over each, all in one [longPart].
Future<void> _cities(Director d, {bool flat = false}) async {
  const places = [
    VmapCamera(center: _paris, zoom: 15.5, pitch: 65, bearing: 40),
    _citadel,
    VmapCamera(center: LatLng(35.6812, 139.7671), zoom: 15.3, pitch: 68),
    _newYork,
  ];
  final second = longPart.inSeconds / 60;
  for (final place in places) {
    await d.fly(flat ? place.copyWith(pitch: 0) : place, seconds: 5 * second);
    await d.turn(60, 6 * second);
    await d.turn(-40, 4 * second);
  }
}

/// Where the map stays still after each part.
const longRest = VmapCamera(center: LatLng(-30, -130), zoom: 6);

/// Every step, about nine minutes and a long run.
final fullTour = <CheckStep>[
  const CheckStep(
    'First picture',
    'Look at the names. Kurdish and Arabic letters should be joined and easy '
        'to read, and nothing should blink.',
    camera: _city,
    style: _local,
  ),
  const CheckStep(
    'Fling',
    'Fling the map hard, a few times and in different directions. It should '
        'glide on for a pleasant distance, not too far.',
    fingers: _fling,
    camera: _city,
  ),
  const CheckStep(
    'Quick pinch',
    'Pinch quickly and let go, a few times. It should zoom on a little, and '
        'the place between your fingers should stay there. Then double tap '
        'near an edge, and double tap and drag.',
    fingers: _pinch,
    camera: _city,
  ),
  CheckStep(
    'Pins and taps',
    'Fling the map and stop it with a finger on a pin: the number below '
        'should stay. Then tap a pin slowly: it should go up by one.',
    fingers: (f) => f.tap(const Offset(0.5, 0.49)),
    camera: _city,
    kind: StepKind.pins,
  ),
  const CheckStep(
    'Tilt',
    'Put two fingers down and move both up, to tilt the map all the way. Then '
        'fling it up and down, also from near the horizon. It should never '
        'jump or stop dead.',
    fingers: _tilt,
    camera: VmapCamera(center: erbil, zoom: 15.5),
  ),
  const CheckStep(
    'Quick tilt',
    'Flick the map up and down with two fingers, quickly, a few times. Each '
        'flick should tilt it, and it should not zoom or turn.',
    fingers: _quickTilt,
    camera: VmapCamera(center: erbil, zoom: 15.5, pitch: 30),
  ),
  const CheckStep(
    'New York by day',
    'The map lies down flat, rises again and turns by itself. Towers should '
        'grow out of their plans, nothing should flicker or stop, and no dark '
        'patch should be without a building.',
    camera: _newYork,
    play: _riseAndCircle,
    paints: true,
  ),
  const CheckStep(
    'New York by night',
    'The same at night. Look for flicker on the towers and for windows or '
        'lights that jump.',
    camera: _newYork,
    style: VmapStyle.dark,
    play: _circle,
    paints: true,
  ),
  CheckStep(
    'Flat and tilted again',
    'Paris lies down flat, waits, and rises again by itself. Shadows should be '
        'soft and come back with their buildings, roads should keep a thin even '
        'edge on both sides, and nothing should flash or go missing.',
    camera: _louvre,
    play: (d) async {
      await d.rest(3);
      await d.ease(_louvre.copyWith(pitch: 0), 4);
      await d.rest(5);
      await d.ease(_louvre, 4);
      await d.turn(60, 6);
      await d.ease(_louvre, 3);
    },
  ),
  const CheckStep(
    'Globe',
    'Turn the globe with a finger, also up to a pole. It should follow the '
        'finger and keep its size, and the names should be sharp.',
    fingers: _turnGlobe,
    camera: _globe,
  ),
  CheckStep(
    'Dive to Erbil',
    'The map flies down and up again by itself. Look for jumps, empty '
        'patches, names that blink and shadows without a building.',
    camera: _globe,
    play: (d) => _through(d, const [_citadel, _globe]),
  ),
  CheckStep(
    'Hills going flat',
    'The map tilts by itself. The mountains should be smooth, without dots or '
        'spikes, and sink and rise without a jump.',
    camera: _matterhorn,
    style: _hills,
    play: (d) async {
      await d.rest(3);
      await d.ease(_matterhorn.copyWith(pitch: 0), 5);
      await d.rest(1);
      await d.ease(_matterhorn, 5);
      await d.turn(40, 5);
      await d.ease(_matterhorn, 3);
    },
  ),
  CheckStep(
    'Hills on the globe',
    'The globe comes closer to the Alps, turns and goes back by itself. The '
        'mountains should stand on it and grow evenly, with no gaps, jumps or '
        'flicker.',
    camera: _alps,
    style: _hills,
    play: (d) async {
      const near = VmapCamera(
        center: LatLng(46.2, 8.2),
        zoom: 9,
        pitch: 74,
        bearing: 40,
      );
      await d.rest(3);
      await d.ease(near, 7);
      await d.turn(50, 6);
      await d.ease(_alps, 6);
    },
  ),
  CheckStep(
    'A city over hills',
    'Paris on raised ground turns by itself. It should turn evenly, and no '
        'houses should flicker, go missing or show through others.',
    camera: _overParis,
    style: _hills,
    play: (d) async {
      await d.rest(4);
      for (var i = 0; i < 4; i++) {
        await d.turn(60, 6);
      }
      await d.ease(_overParis, 6);
    },
    paints: true,
  ),
  const CheckStep(
    'Hills under a finger',
    'Drag and pinch with a finger on a peak. The peak should stay under the '
        'finger, also when you let go.',
    fingers: _peak,
    camera: _matterhorn,
    style: _hills,
  ),
  CheckStep(
    'Chinese names',
    'Beijing, then Taipei. The names should be whole, sharp and written with '
        'one kind of letter.',
    camera: const VmapCamera(center: LatLng(39.909, 116.397), zoom: 13),
    style: const VmapStyle.builtIn(languages: ['zh']),
    play: (d) => _through(d, const [
      VmapCamera(center: LatLng(25.042, 121.52), zoom: 14),
      VmapCamera(center: LatLng(39.909, 116.397), zoom: 13),
    ]),
  ),
  const CheckStep(
    'Hindi names',
    'Delhi. The line on top of the letters should join them into words, with '
        'no dotted circles.',
    camera: VmapCamera(center: LatLng(28.63, 77.22), zoom: 11),
    style: VmapStyle.builtIn(languages: ['hi']),
  ),
  const CheckStep(
    'Kurdish names',
    'Erbil from farther off. Look for letters that are missing, apart or in '
        'the wrong order.',
    camera: VmapCamera(center: erbil, zoom: 12.5),
    style: VmapStyle.builtIn(languages: ['ckb']),
  ),
  CheckStep(
    'Outlines of names',
    'Paris, slowly closer and farther. Names have a pale edge that lifts them '
        'off the map. It should go evenly round every letter, never cut off, '
        'doubled or patchy, and the letters should stay sharp.',
    camera: const VmapCamera(center: _paris, zoom: 14.5),
    play: (d) async {
      const near = VmapCamera(center: _paris, zoom: 16.5, pitch: 50);
      await d.rest(3);
      await d.ease(near, 8);
      await d.rest(2);
      await d.ease(const VmapCamera(center: _paris, zoom: 14.5), 8);
    },
  ),
  CheckStep(
    'Road signs and icons',
    'Frankfurt, then New Jersey: signs with road numbers, and the numbers '
        'should fit them. Then a street in Erbil: sharp icons of shops and '
        'places, and few or no signs.',
    camera: const VmapCamera(center: LatLng(50.09, 8.6), zoom: 11.5),
    play: (d) => _through(d, const [
      VmapCamera(center: LatLng(40.74, -74.14), zoom: 12),
      VmapCamera(center: LatLng(36.1905, 44.0095), zoom: 17),
      VmapCamera(center: LatLng(50.09, 8.6), zoom: 11.5),
    ]),
  ),
  CheckStep(
    'Roads, land and water',
    'Amsterdam from above, closer and farther. Roads should keep smooth, even '
        'edges, land should meet water without gaps or dark seams, and nothing '
        'should be striped, blocky or the wrong colour.',
    camera: _amsterdam,
    play: (d) async {
      await d.rest(3);
      await d.ease(_amsterdam.copyWith(zoom: 15.5), 6);
      await d.rest(4);
      await d.ease(_amsterdam.copyWith(zoom: 8.5), 8);
      await d.rest(4);
      await d.ease(_amsterdam, 4);
    },
    paints: true,
  ),
  CheckStep(
    'Hills switched off',
    'The mountains rise and go flat again, three quarters of a minute in all. '
        'Leave the map alone until Fine can be pressed. The flat map should '
        'be whole, without a trace of the hills.',
    looks: const [('with-hills', _hills), ('flat-again', VmapStyle.light)],
    camera: _matterhorn,
    kind: StepKind.once,
    play: (d) async {
      d.show(VmapStyle.light);
      await d.rest(10);
      await d.read('before the hills');
      d.show(_hills);
      await d.rest(15);
      await d.read('with hills');
      d.show(VmapStyle.light);
      await d.rest(5);
      await d.read('5 s after they were switched off');
      await d.rest(10);
      await d.read('15 s after');
    },
  ),
  CheckStep(
    'Two fonts',
    'The same names in two styles. On white ground every letter should be '
        'thick and upright, on green ground every letter thin and slanted. '
        'Look for names that mix the two.',
    looks: [('thick', _thick), ('slanted', _slanted)],
    camera: const VmapCamera(center: _paris, zoom: 9.5),
    style: _thick,
    kind: StepKind.once,
    play: (d) async {
      for (var i = 0; i < 2; i++) {
        d.show(_thick);
        await d.rest(4);
        d.show(_slanted);
        await d.rest(4);
      }
    },
  ),
  CheckStep(
    'A route',
    'A car drives round the citadel and the map follows. The way behind it '
        'turns grey, and the car should not shake.',
    camera: const VmapCamera(center: erbil, zoom: 16.5, pitch: 50),
    scene: Drive.new,
  ),
  CheckStep(
    'A thousand moving things',
    'A thousand arrows drive through Paris, paler where a house hides them. '
        'They should glide evenly. Move the map too.',
    camera: _overParis,
    scene: () => Crowd(_paris),
  ),
  CheckStep(
    '3D cars',
    'Cars drive down a street. The houses before them should hide them, and '
        'they should look solid, with a shadow. Move closer.',
    camera: const VmapCamera(
      center: LatLng(48.8627, 2.3358),
      zoom: 18,
      pitch: 60,
      bearing: 20,
    ),
    scene: Models.new,
  ),
  CheckStep(
    'A crowd of people',
    'Three hundred people walk over a square in Paris. Their arms and legs '
        'should move smoothly, without spikes or holes. Turn the map and move '
        'closer.',
    camera: const VmapCamera(center: _square, zoom: 19.3, pitch: 65),
    scene: () => Walkers(_square),
  ),
  const CheckStep(
    'Without a network',
    '',
    camera: VmapCamera(center: LatLng(35.5613, 45.4302), zoom: 14),
    kind: StepKind.offline,
  ),
  const CheckStep(
    'Leave and come back',
    'Go to the home screen, wait about ten seconds and come back. The map '
        'should be there at once, whole.',
    camera: _citadel,
    kind: StepKind.background,
  ),
  const CheckStep(
    'Long run',
    'Leave the phone alone for about seven minutes. Four times the map moves '
        'for a minute and then stands still over the sea, as it should. Then '
        'feel the back: warm is fine, hot is wrong.',
    camera: _newYork,
    kind: StepKind.long,
  ),
];

/// What only a phone can tell of the last changes, in about three minutes and
/// a long run.
final shortTour = [
  for (final title in const [
    'New York by day',
    'A city over hills',
    'Hills on the globe',
    '3D cars',
    'Hills switched off',
    'Two fonts',
    'Long run',
  ])
    fullTour.firstWhere((step) => step.title == title),
];
