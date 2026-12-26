import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:vmap/vmap.dart';

/// Keeps the middle of Erbil on the device. Once it is there the map opens
/// without a network, also after a restart.
class OfflineSample extends StatefulWidget {
  const OfflineSample({super.key});

  @override
  State<OfflineSample> createState() => _OfflineSampleState();
}

class _OfflineSampleState extends State<OfflineSample> {
  static final _region = VmapRegion(
    name: 'erbil',
    bounds: VmapBounds(const LatLng(36.17, 43.98), const LatLng(36.21, 44.04)),
    maxZoom: 16,
  );

  VmapConfig _config = const VmapConfig();
  VmapOffline? _offline;
  VmapKeptRegion? _kept;
  VmapRegionProgress? _progress;
  StreamSubscription<VmapRegionProgress>? _download;
  String? _problem;

  @override
  void initState() {
    super.initState();
    if (VmapOffline.supported) unawaited(_open());
  }

  @override
  void dispose() {
    _download?.cancel();
    super.dispose();
  }

  Future<void> _open() async {
    try {
      final folder = await getApplicationSupportDirectory();
      final config = VmapConfig(cache: VmapCache('${folder.path}/vmap'));
      final offline = VmapOffline(config);
      final kept = await offline.regions();
      if (!mounted) return;
      setState(() {
        _config = config;
        _offline = offline;
        _kept = kept.firstOrNull;
      });
    } catch (e) {
      if (mounted) setState(() => _problem = '$e');
    }
  }

  void _keep(VmapOffline offline) => setState(() {
    _problem = null;
    _download = offline
        .download(_region)
        .listen(
          (p) => setState(() {
            _progress = p;
            _kept = p.region ?? _kept;
          }),
          onError: (Object e) => setState(() => _problem = '$e'),
          onDone: () => setState(() => _download = _progress = null),
        );
  });

  Future<void> _delete(VmapOffline offline) async {
    await offline.delete(_region.name);
    if (mounted) setState(() => _kept = null);
  }

  @override
  Widget build(BuildContext context) {
    final offline = _offline, kept = _kept;
    final whole = kept != null && kept.complete;
    return Stack(
      children: [
        Vmap(
          config: _config,
          initialCamera: const VmapCamera(
            center: LatLng(36.1912, 44.0092),
            zoom: 14,
          ),
        ),
        SafeArea(
          child: Card(
            child: ListTile(
              title: Text(whole ? 'Kept on this device' : 'Not kept yet'),
              subtitle: Text(switch (_progress) {
                _ when !VmapOffline.supported => 'A browser keeps no regions',
                _ when _problem != null => _problem!,
                final p? => '${p.done} of ${p.total} files',
                null when whole => '${kept.bytes ~/ 1000000} MB',
                null => 'Downloads the tiles, names and icons of the area',
              }),
              trailing: _download != null
                  ? CircularProgressIndicator(value: _progress?.fraction)
                  : TextButton(
                      onPressed: offline == null
                          ? null
                          : () => whole ? _delete(offline) : _keep(offline),
                      child: Text(whole ? 'Delete' : 'Keep'),
                    ),
            ),
          ),
        ),
      ],
    );
  }
}
