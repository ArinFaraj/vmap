# Markers

A marker is a widget at a place. The names on the map keep out of its way,
and the map writes the marker's own name beside it.

```dart
import 'package:material_ui/material_ui.dart';
import 'package:vmap/vmap.dart';

void main() => runApp(const MaterialApp(home: CafesPage()));

const cafes = {
  'Machko Chaikhana': LatLng(36.18946, 44.00970),
  'Citadel tea': LatLng(36.19114, 44.00921),
  'Bazaar corner': LatLng(36.18800, 44.00650),
};

class CafesPage extends StatefulWidget {
  const CafesPage({super.key});

  @override
  State<CafesPage> createState() => _CafesPageState();
}

class _CafesPageState extends State<CafesPage> {
  final _controller = VmapController()
    ..fitBounds(
      VmapBounds.around(cafes.values.toList()),
      padding: const EdgeInsets.all(64),
    );
  String? _picked;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(_picked ?? 'Cafes')),
    body: Vmap(
      controller: _controller,
      onTap: (_) => setState(() => _picked = null),
      markers: [
        for (final MapEntry(key: name, value: place) in cafes.entries)
          VmapMarker(
            point: place,
            name: name,
            width: 36,
            height: 36,
            alignment: Alignment.topCenter,
            onTap: () => setState(() => _picked = name),
            child: Icon(
              Icons.location_on,
              size: 36,
              color: name == _picked ? Colors.red : Colors.indigo,
            ),
          ),
      ],
    ),
  );
}
```

- `alignment` says which side of the place the box sits on.
  `Alignment.topCenter` puts it above, so the tip of a pin points at the
  place. Without it the box is centred there.
- `width` and `height` are the box, 30 by 30 unless given. For a widget whose
  size you do not know, such as a text, use `VmapMarker.fitted`, which is as
  large as its child:

  ```dart
  const VmapMarker.fitted(
    point: LatLng(36.19114, 44.00921),
    child: Card(child: Text('Citadel')),
  )
  ```

- A name hides when there is no room for it; the marker stays. Screen readers
  speak it either way, and the Tab key comes to each marker that takes a tap:
  see [For everyone](access.md).
- A tap on a marker does not reach the map's `onTap`.
- Give a marker a `key` when its child has state and markers come and go.

Each marker is a widget, built and laid out as any other. For hundreds of
places draw [points](points.md), which the GPU draws and which gather into
clusters.
