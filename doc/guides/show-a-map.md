# Show a map

vmap needs Flutter 3.47.1 or newer.

## 1. Add the package

```bash
flutter pub add vmap
```

## 2. Switch Flutter GPU on

It is what vmap draws with, and Flutter leaves it off. Android and the web
need nothing. Elsewhere:

| Platform | File | Add |
| --- | --- | --- |
| iOS | `ios/Runner/Info.plist`, inside `<dict>` | `<key>FLTEnableFlutterGPU</key><true/>` |
| macOS | `macos/Runner/Info.plist`, inside `<dict>` | the same |
| macOS, to load tiles | `macos/Runner/DebugProfile.entitlements` and `Release.entitlements`, inside `<dict>` | `<key>com.apple.security.network.client</key><true/>` |
| Windows | `windows/runner/main.cpp`, after `flutter::DartProject project(...)` | `project.set_enable_flutter_gpu(true);` |
| Linux | `linux/runner/my_application.cc`, after `fl_dart_project_new()` | `fl_dart_project_set_enable_flutter_gpu(project, TRUE);` |

These files are built into the app, so stop it and run it again: a hot
restart does not see them. A map without the switch still draws, with
Flutter's canvas: buildings are flat, there is no terrain or globe, and the
debug console says which switch is missing.

## 3. Show it

```dart
import 'package:material_ui/material_ui.dart';
import 'package:vmap/vmap.dart';

void main() => runApp(const MaterialApp(home: MapPage()));

class MapPage extends StatelessWidget {
  const MapPage({super.key});

  @override
  Widget build(BuildContext context) => const Scaffold(
    body: Vmap(
      initialCamera: VmapCamera(center: LatLng(36.19, 44.01), zoom: 14),
    ),
  );
}
```

The map is vmap's own style over [OpenFreeMap](https://openfreemap.org)'s
tiles, which need no key. It fills the room it is given, so inside a
`Column` or a list wrap it in an `Expanded` or a `SizedBox`. Leave the credit
in its corner: the tiles' terms ask for it. With `attribution: false` the app
has to show it elsewhere.

`flutter create` also writes `test/widget_test.dart`, which looks for the
counter it began with: delete it, or see [Testing](testing.md).

## Good to know

- `LatLng` is latitude first, then longitude. GeoJSON is the other way round.
- `initialCamera` says where the map opens, and a new value later does
  nothing. To move the map give it a `VmapController`, which then says where
  it opens too: see [The camera](camera.md).
- Styles, data and options are compared by content, so writing them in
  `build` is fine.
- Tell tile servers who asks, with
  `config: const VmapConfig(userAgent: 'com.example.app')`.

Next: [Markers](markers.md), or [all guides](README.md).
