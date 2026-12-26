import 'package:material_ui/material_ui.dart';
import 'package:vmap/vmap.dart';

/// Widgets at places: a pin with a name the map writes beside it, and a
/// bubble as large as its text.
class MarkersSample extends StatelessWidget {
  const MarkersSample({super.key});

  @override
  Widget build(BuildContext context) => Vmap(
    initialCamera: const VmapCamera(center: LatLng(36.1912, 44.0092), zoom: 15),
    markers: [
      VmapMarker(
        point: const LatLng(36.18946, 44.00970),
        name: 'Machko Chaikhana',
        width: 32,
        height: 32,
        alignment: Alignment.topCenter,
        onTap: () =>
            ScaffoldMessenger.of(context)
                .showSnackBar(const SnackBar(content: Text('Tea is served'))),
        child: const Icon(Icons.location_on, color: Colors.red, size: 32),
      ),
      const VmapMarker.fitted(
        point: LatLng(36.19114, 44.00921),
        child: Card(
          child: Padding(padding: EdgeInsets.all(8), child: Text('Citadel')),
        ),
      ),
    ],
  );
}
