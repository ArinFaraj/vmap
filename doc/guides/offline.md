# Offline

Two things keep a map on the device: a cache of what was looked at, and
regions downloaded ahead. Both live in a `VmapCache`, which needs a directory
of the app's own:

```bash
flutter pub add path_provider
```

```dart
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:vmap/vmap.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final folder = await getApplicationSupportDirectory();
  final config = VmapConfig(cache: VmapCache('${folder.path}/vmap'));
  runApp(MaterialApp(home: OfflinePage(config: config)));
}

const style = VmapStyle.light;

final region = VmapRegion(
  name: 'erbil',
  style: style,
  bounds: const VmapBounds(LatLng(36.17, 43.98), LatLng(36.21, 44.04)),
  maxZoom: 16,
);

class OfflinePage extends StatefulWidget {
  const OfflinePage({required this.config, super.key});

  final VmapConfig config;

  @override
  State<OfflinePage> createState() => _OfflinePageState();
}

class _OfflinePageState extends State<OfflinePage> {
  String _text = 'Not downloaded';

  Future<void> _download() async {
    try {
      final offline = VmapOffline(widget.config);
      await for (final p in offline.download(region)) {
        if (!mounted) return;
        setState(() => _text = '${(p.fraction * 100).round()}%');
        if (p.region case final kept?) {
          setState(
            () => _text = kept.complete
                ? 'Kept, ${kept.bytes ~/ 1000000} MB'
                : '${p.failed} files are missing, try again',
          );
        }
      }
    } on VmapError catch (e) {
      if (mounted) setState(() => _text = '${e.cause}');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(_text),
      actions: [
        IconButton(onPressed: _download, icon: const Icon(Icons.download)),
      ],
    ),
    body: Vmap(
      config: widget.config,
      style: style,
      initialCamera: const VmapCamera(
        center: LatLng(36.1912, 44.0092),
        zoom: 14,
      ),
    ),
  );
}
```

To try it, download, stop the app, switch the network off and start it again.

## For it to work

- Give the map and `VmapOffline` the **same config**. The map then draws from
  the regions by itself.
- Give the region the **same style** as the map. A region is the tiles, names
  and icons of one style, the light one unless you say; one with
  `hills` keeps their heights too. To keep day and night, download two regions.
- Give the region the `data` of the map if it loads GeoJSON or tiles by address.
- Take `getApplicationSupportDirectory`. The system empties the one for
  temporary files.
- Check that the terms of your tile server allow downloads.

Without a network the map may still tell `onError` of what it could not check
with the server, while it draws from the device.

## The size

Tiles grow about fourfold with each zoom, so ask before a large download:

```dart
final tiles = await offline.count(region);
```

## Managing regions

```dart
final kept = await offline.regions();
for (final region in kept) {
  print('${region.name}: ${region.bytes} bytes, whole: ${region.complete}');
}
await offline.delete('erbil');
```

A download goes on where it stopped when asked for again, and
`download(region, refresh: true)` fetches it all anew. To stop one, cancel the
subscription to its stream. The cache of what was looked at is apart from the
regions: 256 MB, or `VmapCache(directory, maxBytes: ...)`.

A browser keeps no regions, and `VmapOffline.supported` is false there.

## One file instead

A [PMTiles](https://docs.protomaps.com/pmtiles/) archive holds all tiles of an
area in a file, on the device or on a server that answers range requests. A
source of a style takes one as its `url`, and the built in style takes one with
tiles in the [OpenMapTiles](https://openmaptiles.org/schema/) schema:

```dart
VmapStyle.builtIn(tileJsonUrl: 'pmtiles://$directory/erbil.pmtiles')
VmapStyle.builtIn(tileJsonUrl: 'pmtiles://https://example.com/erbil.pmtiles')
```
