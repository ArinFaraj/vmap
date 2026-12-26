# Look and language

```dart
import 'package:material_ui/material_ui.dart';
import 'package:vmap/vmap.dart';

void main() => runApp(const MaterialApp(home: LookPage()));

const styles = {
  'Day': VmapStyle.light,
  'Night': VmapStyle.dark,
  'English names': VmapStyle.builtIn(languages: ['en']),
  'My own': VmapStyle.builtIn(
    edits: [
      VmapStyleEdit.paint('water', 'fill-color', Color(0xFF2A6FDB)),
      VmapStyleEdit.visible('poi', false),
    ],
  ),
  'Liberty': VmapStyle.url('https://tiles.openfreemap.org/styles/liberty'),
};

class LookPage extends StatefulWidget {
  const LookPage({super.key});

  @override
  State<LookPage> createState() => _LookPageState();
}

class _LookPageState extends State<LookPage> {
  String _style = 'Day';

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Vmap(
      style: styles[_style]!,
      initialCamera: const VmapCamera(center: LatLng(36.19, 44.01), zoom: 14),
    ),
    bottomNavigationBar: Wrap(
      alignment: WrapAlignment.center,
      children: [
        for (final name in styles.keys)
          TextButton(
            onPressed: () => setState(() => _style = name),
            child: Text(name),
          ),
      ],
    ),
  );
}
```

## The style

| Write | For |
| --- | --- |
| `VmapStyle.light`, `VmapStyle.dark` | vmap's own, by day and by night |
| `VmapStyle.builtIn(palette: ...)` | vmap's own in your colours |
| `VmapStyle.url(address)` | a MapLibre style from a server |
| `VmapStyle.json(document)` | one the app has decoded, from an asset for example |

To follow the system from day to night:

```dart
Vmap(
  style: MediaQuery.platformBrightnessOf(context) == Brightness.dark
      ? VmapStyle.dark
      : VmapStyle.light,
)
```

A few colours of your own start from one of the palettes:

```dart
VmapStyle.builtIn(
  palette: VmapPalette.light.copyWith(
    water: const Color(0xFF9CC9F5),
    park: const Color(0xFFCDEBC0),
  ),
)
```

## Single layers

`edits` change one layer each, by its id: `VmapStyleEdit.paint`, `layout`,
`visible`, `filter` and `zoomRange`, with the names of the
[MapLibre style spec](https://maplibre.org/maplibre-style-spec/layers/). An
edit of a layer that is not there is told to `onError` and printed in debug
builds.

The layers of the built in style, from the bottom:

- Ground: `background`, `residential`, `commercial`, `school`, `hospital`,
  `sand`, `cemetery`, `grass`, `park`, `wood`, `pitch`, `ice`, `hills` (with
  [hills](terrain.md)), `water`, `waterway`, `aeroway`, `runway`, `taxiway`,
  `pedestrian`, `building`
- Roads: `tunnel` for all that run below the ground, then `path`, `service`,
  `minor`, `secondary`, `primary`, `trunk`, `motorway` and `rail`. All but
  `path` and `rail` have an edge, such as `minor-casing`, and all have a
  bridge, `minor-bridge`, with `minor-bridge-casing` for the edge of one
- Over them: `boundary-region`, `boundary-country`, `building-3d`
- Names: `road-sign`, `poi`, `airport`, `park-name`, `road-minor`,
  `road-secondary`, `road-primary`, `road-highway`, `neighbourhood`, `sea`,
  `water-name`, `water-name-line`, `river`, `suburb`, `village`, `town`,
  `state`, `city`, `capital`, `country`

For another style look at the `id`s in its document.

## Names

`languages` are tried in order, and a place with a name in none of them keeps
its local one: `languages: ['ckb', 'en']`. An empty list writes every name as
it is locally.

Arabic script and Syriac work with no setup. To write names in the app's own
font, which has to have TrueType outlines (`.ttf`):

```dart
Vmap(
  textStyle: const VmapTextStyle(fontFamily: 'Inter'),
  config: const VmapConfig(
    rendering: VmapRenderOptions(glyphs: VmapGlyphs.fonts),
  ),
)
```

`labels: const VmapLabelOptions(visible: false)` writes no names at all, and
`pins: VmapPins.standard` draws the places of the map as round pins.
