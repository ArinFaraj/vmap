import 'package:material_ui/material_ui.dart';
import 'package:vmap/vmap.dart';

import 'samples/camera.dart';
import 'samples/clusters.dart';
import 'samples/controls.dart';
import 'samples/drive.dart';
import 'samples/follow.dart';
import 'samples/highlight.dart';
import 'samples/loading.dart';
import 'samples/look.dart';
import 'samples/markers.dart';
import 'samples/offline.dart';
import 'samples/route.dart';
import 'samples/taps.dart';
import 'samples/terrain.dart';

void main() => runApp(const ExampleApp());

final samples = <String, WidgetBuilder>{
  'A map': (_) => const Vmap(
    initialCamera: VmapCamera(center: LatLng(36.1912, 44.0092), zoom: 14),
  ),
  'Markers': (_) => const MarkersSample(),
  'Points in clusters': (_) => const ClustersSample(),
  'A route': (_) => const RouteSample(),
  'Drive along a route': (_) => const DriveSample(),
  'What is under a tap': (_) => const TapsSample(),
  'Highlight what was tapped': (_) => const HighlightSample(),
  'Move the camera': (_) => const CameraSample(),
  'Compass, scale and location': (_) => const ControlsSample(),
  'Follow what moves': (_) => const FollowSample(),
  'Look and language': (_) => const LookSample(),
  'Terrain': (_) => const TerrainSample(),
  'Keep an area offline': (_) => const OfflineSample(),
  'Loading and errors': (_) => const LoadingSample(),
};

class ExampleApp extends StatelessWidget {
  const ExampleApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'vmap',
    theme: ThemeData(colorSchemeSeed: Colors.indigo),
    home: Builder(
      builder: (context) => Scaffold(
        appBar: AppBar(title: const Text('vmap')),
        body: ListView(
          children: [
            for (final MapEntry(key: name, value: sample) in samples.entries)
              ListTile(
                title: Text(name),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (context) => Scaffold(
                      appBar: AppBar(title: Text(name)),
                      body: sample(context),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}
