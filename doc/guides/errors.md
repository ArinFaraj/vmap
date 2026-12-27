# Loading and errors

```dart
import 'package:material_ui/material_ui.dart';
import 'package:vmap/vmap.dart';

void main() => runApp(const MaterialApp(home: LoadingPage()));

class LoadingPage extends StatefulWidget {
  const LoadingPage({super.key});

  @override
  State<LoadingPage> createState() => _LoadingPageState();
}

class _LoadingPageState extends State<LoadingPage> {
  final _controller = VmapController(
    const VmapCamera(center: LatLng(36.19, 44.01), zoom: 12),
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Vmap(
      controller: _controller,
      statusBuilder: (context, status) => Center(
        child: status.error == null
            ? const CircularProgressIndicator()
            : FilledButton(
                onPressed: _controller.retry,
                child: const Text('The map did not load. Try again'),
              ),
      ),
      onError: (error) => debugPrint('$error'),
    ),
  );
}
```

`statusBuilder` covers the map until it first draws tiles. `status.error` says
what is in the way, and is null while the map loads.

`onError` hears of everything that failed, also later on, when the map shows
but a tile does not come. A `VmapError` has:

| | |
| --- | --- |
| `kind` | `style`, `tiles`, `sprite`, `fonts` or `gpu` |
| `willRetry` | whether the map asks again by itself; `controller.retry()` asks at once |
| `url` | the address that failed |
| `source`, `layer` | which part of the style or of your data it is about |
| `cause` | what was thrown |

One failed tile is no reason to alarm the user: log it, and show a message only
from `statusBuilder`. Without a network a source's tiles are told of once, and not
each.

A `gpu` error with `willRetry` means that the GPU refused a frame, mostly for
want of memory. The map keeps the frame before it and asks again. Without
`willRetry` the canvas draws the map from then on.

## When the map is wrong and not empty

| You see | Look at |
| --- | --- |
| another place than `initialCamera` | the `controller` was made with a camera or moved before, and has the last word |
| the sea off West Africa | the camera is at 0, 0: no place was given |
| your points far away | latitude and longitude swapped; `LatLng` is latitude first |
| flat buildings, no hills | Flutter GPU is off, and `onError` hears a `gpu` error: [Show a map](show-a-map.md#2-switch-flutter-gpu-on) |
| none of your data | `onError` or the debug console: a misspelt property or a source that is not there is told once |
| new points that do not show | the list was changed and not replaced: [points](points.md#changing-the-points) |
| nothing on macOS | the app may not use the network: the entitlements in [Show a map](show-a-map.md#2-switch-flutter-gpu-on) |

`onStyleLoaded` is called when a style is drawn, and `onIdle` when all in view
is there and nothing moves.
