import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:vmap/vmap.dart';

typedef _Shop = ({String name, LatLng place});

final _shops = _someShops();

/// Points of the app's own, gathered into clusters. A tap on a cluster zooms
/// to where it comes apart, and one on a shop says its name.
class ClustersSample extends StatelessWidget {
  const ClustersSample({super.key});

  @override
  Widget build(BuildContext context) => Vmap(
    initialCamera: const VmapCamera(center: LatLng(36.19, 44.01), zoom: 11),
    data: [
      VmapData.points(
        'shops',
        _shops,
        at: (shop) => shop.place,
        clusters: const VmapClusters(),
        onTap: (shop, _) => ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(SnackBar(content: Text(shop.name))),
      ),
    ],
  );
}

List<_Shop> _someShops() {
  final random = Random(7);
  return [
    for (var i = 0; i < 300; i++)
      (
        name: 'Shop $i',
        place: LatLng(
          36.14 + random.nextDouble() * 0.1,
          43.95 + random.nextDouble() * 0.12,
        ),
      ),
  ];
}
