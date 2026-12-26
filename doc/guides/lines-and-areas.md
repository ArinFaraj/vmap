# Lines and areas

```dart
import 'package:material_ui/material_ui.dart';
import 'package:vmap/vmap.dart';

void main() => runApp(const MaterialApp(home: RoutePage()));

const route = [
  LatLng(36.1930, 44.0053),
  LatLng(36.1921, 44.0061),
  LatLng(36.1908, 44.0064),
  LatLng(36.1890, 44.0087),
  LatLng(36.1872, 44.0101),
];

const park = [
  LatLng(36.1895, 44.0092),
  LatLng(36.1895, 44.0110),
  LatLng(36.1880, 44.0110),
  LatLng(36.1880, 44.0092),
];

class RoutePage extends StatefulWidget {
  const RoutePage({super.key});

  @override
  State<RoutePage> createState() => _RoutePageState();
}

class _RoutePageState extends State<RoutePage> {
  final _controller = VmapController()
    ..fitBounds(VmapBounds.around(route), padding: const EdgeInsets.all(48));

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Vmap(
      controller: _controller,
      data: [
        VmapData.areas(
          'parks',
          const [park],
          outline: (area) => area,
          layers: const [
            VmapFillLayer(
              color: VmapValue(Colors.green),
              opacity: VmapValue(0.3),
            ),
          ],
        ),
        VmapData.path(
          'route',
          route,
          below: 'poi',
          layers: const [
            VmapLineLayer(
              color: VmapValue(Colors.white),
              width: VmapValue(9),
              cap: VmapValue(VmapLineCap.round),
              join: VmapValue(VmapLineJoin.round),
            ),
            VmapLineLayer(
              color: VmapValue(Colors.blue),
              width: VmapValue(5),
              cap: VmapValue(VmapLineCap.round),
              join: VmapValue(VmapLineJoin.round),
            ),
          ],
        ),
      ],
    ),
  );
}
```

- A border is a wider line under the line.
- `VmapData.path` is one line. `VmapData.lines` draws one for each of your
  objects, `VmapData.areas` an area for each, with `holes` if it has any, and
  both take `idOf`, `properties`, `states` and `onTap` as
  [points](points.md) do.
- Data is drawn over the base map in the order of the list. `below` names a
  layer of the style to draw it under: `poi` is the first of the built in
  style's names and icons, so they stay readable over the route.
  [Look and language](look.md) says how to find other layers.
- A path that moves is another list: `route = [...route, place]`. For a drive
  along a route take [Routes and moving things](moving.md).
- `VmapExtrusionLayer` in place of `VmapFillLayer` stands areas up as blocks
  when the map tilts.
