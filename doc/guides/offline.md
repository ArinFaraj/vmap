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
  late final _offline = VmapOffline(widget.config);
  String _text = 'Not downloaded';

  @override
  void initState() {
    super.initState();
    _look();
  }

  Future<void> _look() async {
    for (final kept in await _offline.regions()) {
      if (mounted && kept.name == region.name) _show(kept);
    }
  }

  void _show(VmapKeptRegion kept) => setState(
    () => _text = kept.complete
        ? 'Kept, ${kept.bytes ~/ 1000000} MB'
        : 'Not all of it is here, download again',
  );

  Future<void> _download() async {
    try {
      await for (final p in _offline.download(region)) {
        if (!mounted) return;
        setState(() => _text = '${(p.fraction * 100).round()}%');
        if (p.region case final kept?) _show(kept);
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
Then look at a part you had not looked at before: what you had seen is in the
cache too, so it shows nothing about the region.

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

Without a network `onError` still hears of what the map asked a server for: the
source once, and each tile that is in view and not in a region. The rest draws,
so do not take such an error for a failed map.

## The area

- `maxZoom` is the closest the map is looked at. A map that opens closer
  without a network finds no tiles and stays empty, so keep the user from it:
  `limits: const VmapLimits(maxZoom: 16)`. For many tiles 14 is the deepest
  level there is, and a larger `maxZoom` costs next to nothing more.
- Outside `bounds` there are only the tiles that reach over the edge. Take the
  bounds larger than the place itself by what is seen around it at the lowest
  zoom, and for a [tilted view](terrain.md) by some kilometres the way it
  looks. What is far off is drawn from coarser tiles, which cover more.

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
