# Your own points

`VmapData.points` draws a list of your own objects and gives back the one that
was tapped.

```dart
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:vmap/vmap.dart';

void main() => runApp(const MaterialApp(home: ShopsPage()));

typedef Shop = ({int id, String name, bool open, LatLng place});

final random = Random(7);
final List<Shop> shops = [
  for (var i = 0; i < 300; i++)
    (
      id: i,
      name: 'Shop $i',
      open: i.isEven,
      place: LatLng(
        36.14 + random.nextDouble() * 0.1,
        43.95 + random.nextDouble() * 0.12,
      ),
    ),
];

class ShopsPage extends StatefulWidget {
  const ShopsPage({super.key});

  @override
  State<ShopsPage> createState() => _ShopsPageState();
}

class _ShopsPageState extends State<ShopsPage> {
  Shop? _picked;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(_picked?.name ?? 'Shops')),
    body: Vmap(
      initialCamera: const VmapCamera(center: LatLng(36.19, 44.01), zoom: 12),
      data: [
        VmapData.points(
          'shops',
          shops,
          at: (shop) => shop.place,
          idOf: (shop) => shop.id,
          properties: (shop) => {'open': shop.open ? 'yes' : 'no'},
          clusters: const VmapClusters(),
          layers: const [
            VmapCircleLayer(
              radius: VmapValue.zoom([(10, 5), (16, 11)]),
              color: VmapValue.match('open', {
                'yes': Colors.green,
              }, otherwise: Colors.grey),
              strokeColor: VmapValue.when(
                'picked',
                yes: Colors.black,
                no: Colors.white,
              ),
              strokeWidth: VmapValue(2),
            ),
          ],
          states: {
            ?_picked?.id: const {'picked'},
          },
          onTap: (shop, _) => setState(() => _picked = shop),
        ),
      ],
      onTap: (_) => setState(() => _picked = null),
    ),
  );
}
```

Leave `layers` out for plain dots, and `clusters` out to draw every point.

## What a layer's value can say

| Write | For |
| --- | --- |
| `VmapValue(8)` | the same for every point |
| `VmapValue.zoom([(10, 3), (16, 9)])` | a value by zoom, blended between the stops |
| `VmapValue.get('colour')` | what `properties` gives for each point |
| `VmapValue.match('open', {'yes': ...}, otherwise: ...)` | a value for each text or whole number |
| `VmapValue.scale('beds', [(1, 5), (100, 20)])` | a value by a number, blended |
| `VmapValue.when('picked', yes: ..., no: ...)` | the points `states` puts in that state |
| `VmapValue.expression([...])` | any [MapLibre expression](https://maplibre.org/maplibre-style-spec/expressions/) |

`VmapHeatmapLayer` draws where points are dense, and `VmapSymbolLayer` writes
texts and icons, here a number that `properties` gives over each dot:

```dart
const layers = [
  VmapCircleLayer(radius: VmapValue(12), color: VmapValue(Colors.blue)),
  VmapSymbolLayer(
    textField: VmapValue.get('beds'),
    textSize: VmapValue(12),
    textColor: VmapValue(Colors.white),
    textAllowOverlap: VmapValue(true),
  ),
];
```

Layers are drawn in order, the first at the bottom. Their parameters have the
names of the [style spec](https://maplibre.org/maplibre-style-spec/layers/),
without the type in front for circles, lines and areas: `circle-radius` is
`radius`, and `text-size` is `textSize`.

## Clusters

A tap on a cluster zooms to where it comes apart. A cluster is a blue disc with
the number of its points until you give it `layers` of its own. They read
`point_count`, and what `sums` adds up over the points:

```dart
VmapClusters(
  radius: 60, // how close points gather, in pixels
  sums: const {
    'beds': ['+', ['get', 'beds']],
  },
  layers: const [
    VmapCircleLayer(
      radius: VmapValue.scale('point_count', [(2, 16), (100, 28)]),
      color: VmapValue.scale('beds', [(0, Colors.red), (50, Colors.green)]),
    ),
    VmapSymbolLayer(
      textField: VmapValue.get('beds'),
      textColor: VmapValue(Colors.white),
      textAllowOverlap: VmapValue(true),
    ),
  ],
)
```

`maxZoom` is the deepest zoom that still gathers, and `minPoints` the fewest
points that do. `onTap` hears of a tapped cluster, and
`controller.clusterLeaves` tells what is inside:

```dart
VmapClusters(
  zoomOnTap: false,
  onTap: (cluster, _) async {
    final id = cluster.properties['cluster_id'] as int;
    final some = await controller.clusterLeaves('shops', id, limit: 5);
    print('${cluster.properties['point_count']} shops, such as $some');
  },
)
```

## Changing the points

Give another list. The map reads a list again only when it is not the one it
had, so adding to the old list shows nothing:

```dart
setState(() => shops = [...shops, shop]);
```

For the same reason keep the list in the state rather than build it in
`build`, or every rebuild reads it again. A change of `states` only repaints.

## GeoJSON

A document you have already decoded, or the address of one, takes the same
layers, clusters and states:

```dart
VmapData.geoJson(
  'quakes',
  'https://example.com/earthquakes.geojson',
  layers: const [VmapCircleLayer(radius: VmapValue(4))],
  onTap: (feature, point) => print(feature.properties),
)
```

States go by each feature's `id`, or by the property `idProperty` names.
`VmapData.json` takes whole sources and layers as a MapLibre style writes
them, for what the classes do not cover. See also
[Lines and areas](lines-and-areas.md).
