# For everyone

Screen readers, the keyboard, large and bold text, high contrast, less motion
and languages written right to left. Most of it the map does by itself; this
page says what is left to the app.

```dart
import 'package:material_ui/material_ui.dart';
import 'package:vmap/vmap.dart';

void main() => runApp(const MaterialApp(home: CafesPage()));

typedef Cafe = ({String name, LatLng place});
const List<Cafe> cafes = [
  (name: 'Machko Chaikhana', place: LatLng(36.18946, 44.00970)),
  (name: 'Citadel tea', place: LatLng(36.19114, 44.00921)),
];

class CafesPage extends StatefulWidget {
  const CafesPage({super.key});

  @override
  State<CafesPage> createState() => _CafesPageState();
}

class _CafesPageState extends State<CafesPage> {
  final _controller = VmapController(
    const VmapCamera(center: LatLng(36.1903, 44.0094), zoom: 16),
  );
  Cafe? _picked;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(_picked?.name ?? 'Cafes')),
    body: Stack(
      children: [
        Vmap(
          controller: _controller,
          data: [
            VmapData.points(
              'cafes',
              cafes,
              at: (cafe) => cafe.place,
              nameOf: (cafe) => cafe.name,
              onTap: (cafe, _) => setState(() => _picked = cafe),
            ),
          ],
        ),
        PositionedDirectional(
          top: 12,
          end: 12,
          child: Column(
            spacing: 12,
            children: [VmapCompass(_controller), VmapZoomButtons(_controller)],
          ),
        ),
        PositionedDirectional(
          bottom: 12,
          start: 12,
          child: VmapScaleBar(_controller),
        ),
      ],
    ),
  );
}
```

## What the app does

- **Give a name to whatever can be tapped.** `name` on a marker, `nameOf` on
  points, lines, areas and GeoJSON, `name` on a path. Screen readers and the Tab
  key find each by it. Without `nameOf` a feature that takes a tap goes by its
  `name` property, and one without either is only found by pointing at it.
- **Put `VmapZoomButtons` on the map.** Whoever cannot pinch needs them: with one
  finger, a switch, a head pointer or their voice.
- **Offer the same places as a list** where the page is about them. The map tells
  a screen reader of the 40 nearest the middle, and a list is quicker.
- **Place controls with `PositionedDirectional`**, so they change sides where text
  runs right to left. The credit is at the end of a line: bottom right, or bottom
  left in Arabic and Kurdish. Keep `start` for the scale bar.
- **Do not tell things apart by colour alone.** Give points of two kinds another
  size, icon or letter too.
- **On the web, consider switching semantics on.** Flutter waits for the user to
  press a hidden button first. `SemanticsBinding.instance.ensureSemantics()` in
  `main` does without it, at some cost for each frame that changes the page.

## What the map does

| For | The map |
| --- | --- |
| a screen reader | says its name, the zoom and the most important places in view, and says the new ones after a move of the user's; zooms as a slider does; offers to move north, east, south and west among its actions (Android, iOS and macOS); taps its middle when the map takes taps |
| the keyboard | is one stop of the Tab key, then each marker and named feature in view, then the controls, each with a ring; the arrows, `+` and `-` move it, Enter taps the cross in its middle, and shift with Enter holds it |
| a page zoomed in the browser | leaves control, command and alt with any key to the browser |
| a remote control | leaves the arrows to move the focus, where `MediaQuery` says the navigation is directional |
| large text | writes names up to 1.5 times as large, or `maxTextScale` of `VmapLabelOptions` |
| bold text and high contrast | writes the names of the built in style heavier, darkens or lightens them to 7 to 1 against their outline, and draws edges of roads at 3 to 1. A style of your own is left as it is |
| less motion | jumps where it would fly or glide |

An app that draws with its own `VmapEngine` sets the style and the size of text
on the engine itself.

## Words and digits

What the map says and the units of the scale bar follow the app's locale in
English, Kurdish (`ckb`, `kmr` and `ku`), Arabic, Persian and Turkish. For another
language, or other words, add a delegate:

```dart
final app = MaterialApp(
  localizationsDelegates: [
    VmapWords.delegate(
      (locale) => const VmapWords(
        map: 'Karte',
        zoomIn: 'Vergrößern',
        zoomOut: 'Verkleinern',
      ),
    ),
  ],
  home: const Vmap(),
);
```

The names on the map follow the locale too in the built in style, in the languages
its tiles have: see [Look and language](look.md#names).
