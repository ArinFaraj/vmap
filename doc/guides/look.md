# Look and language

```dart
import 'package:material_ui/material_ui.dart';
import 'package:vmap/vmap.dart';

void main() => runApp(const MaterialApp(home: LookPage()));

const styles = {
  'Day': VmapStyle.light,
  'Night': VmapStyle.dark,
  'Local names': VmapStyle.builtIn(languages: []),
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

## Roofs from a photo

Over an aerial photo, buildings of one colour hide the town they stand for. A
style can name its raster layer in the root `light`, under a name of vmap's own
that other renderers read past:

```json
"light": {"vmap:photo-roofs": "aerial"}
```

Every roof then shows the photo of the ground under it, and the walls take a
soft colour from it. Looked at straight down there is the photo alone, and the
buildings come up as the map tilts. They stand on the flat map only: not on the
globe, on raised ground or with the canvas renderer.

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

The built in style writes names in the language of the app, the locale around
the map, and changes with it. A place without a name in that language keeps
its local one. `languages` says otherwise:

| Write | For names |
| --- | --- |
| nothing | in the app's language |
| `languages: []` | as they are locally |
| `languages: ['ar', 'en']` | in Arabic, else in English, else as they are locally |

Flutter takes an app that lists no `supportedLocales` for an English one, in
whatever language its texts are. Give such an app its locales, or the map its
`languages`.

A style by address or as JSON keeps the names it asks for until `languages` are
given: what it writes, and in which order, is its author's choice.

Which languages there are is up to the tiles. Those of the built in style have
about 80, with `name:zh-Hans`, `name:zh-Hant` and `name:sr-Latn` for the
scripts a locale names. In a city most shops and streets have the local name
alone, and often an English one.

Kurdish names are all tagged `name:ku` in them: countries and cities in
Kurmanji, in the Latin script, and many shops and schools of the Kurdistan
Region in the Arabic one. An app in `ckb`, or in `ku` that runs right to left,
takes those in the Arabic script and is otherwise local. One in `ku` or `kmr`
takes them all.

Tiles hold all their languages at once, so a change of language asks for no tile
again, and a [region kept offline](offline.md) reads in any of them.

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
