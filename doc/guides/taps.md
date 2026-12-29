# Taps and highlights

The base map answers taps as well as your own data. This page names the road,
place or building that was tapped and paints a building red.

```dart
import 'package:material_ui/material_ui.dart';
import 'package:vmap/vmap.dart';

void main() => runApp(const MaterialApp(home: TapsPage()));

class TapsPage extends StatefulWidget {
  const TapsPage({super.key});

  @override
  State<TapsPage> createState() => _TapsPageState();
}

class _TapsPageState extends State<TapsPage> {
  VmapFeature? _picked;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(switch (_picked) {
        null => 'Tap the map',
        final f => '${f.properties['name'] ?? f.sourceLayer}',
      }),
    ),
    body: Vmap(
      initialCamera: const VmapCamera(center: LatLng(36.19, 44.01), zoom: 16),
      data: const [
        VmapData.json(
          layers: [
            {
              'id': 'picked-building',
              'type': 'fill',
              'source': 'openmaptiles',
              'source-layer': 'building',
              'before': 'building-3d',
              'paint': {
                'fill-color': '#E5484D',
                'fill-opacity': [
                  'case',
                  [
                    '==',
                    ['feature-state', 'picked'],
                    true,
                  ],
                  0.6,
                  0,
                ],
              },
            },
          ],
        ),
      ],
      featureStates: [
        if (_picked case final feature?)
          VmapFeatureState.of(feature, const {'picked': true}),
      ],
      onTap: (_) => setState(() => _picked = null),
      onFeatureTap: (feature, _) => setState(() => _picked = feature),
    ),
  );
}
```

- The red is a layer of the page's own over the tiles the map has loaded
  already, drawn `before` one of the style's layers, which is under it.
- `onFeatureTap` gets the topmost feature under the finger, a moment after
  `onTap` gets the place, as it reads the tiles off the UI thread.
- A circle or a line is hit up to its drawn edge and 6 pixels past it, and an area
  anywhere inside.
- A `VmapFeature` has its `properties`, its `sourceLayer` in the tiles, the
  style `layers` that draw it and its `geometry`. What the properties are is up
  to the tiles: the built in style reads
  [OpenMapTiles](https://openmaptiles.org/schema/), where a place has a `name`
  and a `class`.
- `tappableLayers: const ['poi']` reports only those layers, by the ids of the
  style.
- State goes by the feature's `id`. Not every feature has one, and state for a
  feature without an id does nothing but tell `onError`, once. Its `geometry` can be drawn as data of
  your own instead, though it ends at the edge of its tile.

## Your own data

A tap on [points](points.md), [lines or areas](lines-and-areas.md) goes to
their `onTap` with your own object, and the map's `onTap` and `onFeatureTap` do
not hear of it. To light it up give its id a state and let a layer read it:

```dart
VmapData.areas(
  'zones',
  zones,
  outline: (zone) => zone.outline,
  idOf: (zone) => zone.id,
  layers: const [
    VmapFillLayer(
      opacity: VmapValue(0.5),
      color: VmapValue.when('picked', yes: Colors.red, no: Colors.blue),
    ),
  ],
  states: {
    ?picked?.id: const {'picked'},
  },
  onTap: (zone, _) => setState(() => picked = zone),
)
```

## Asking without a tap

```dart
final here = await controller.featuresAt(point);
final inView = await controller.featuresIn(area, layers: ['poi']);
```

Both read the tiles the map has loaded, so they answer an empty list before it
shows and for places out of view.
