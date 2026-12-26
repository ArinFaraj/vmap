import 'package:material_ui/material_ui.dart';
import 'package:vmap/vmap.dart';

/// Raised ground under the built in style, with a marker standing on it.
class TerrainSample extends StatelessWidget {
  const TerrainSample({super.key});

  @override
  Widget build(BuildContext context) => const Vmap(
    limits: VmapLimits(maxPitch: 85),
    initialCamera: VmapCamera(
      center: LatLng(45.9763, 7.6586),
      zoom: 12.6,
      pitch: 63,
      bearing: 222,
    ),
    style: VmapStyle.builtIn(hills: VmapHills()),
    markers: [
      VmapMarker(
        point: LatLng(45.97643, 7.65862),
        name: 'Matterhorn',
        alignment: Alignment.topCenter,
        child: Icon(Icons.flag, color: Colors.red),
      ),
    ],
  );
}
