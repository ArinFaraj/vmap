/// The names a piece of code in the guides may use without saying what they
/// are: what any page with a map has at hand.
library;

import 'package:flutter/widgets.dart';
import 'package:vmap/moving.dart';
import 'package:vmap/vmap.dart';

typedef Shop = ({int id, String name, LatLng place});
typedef Zone = ({int id, List<LatLng> outline});

late BuildContext context;
late Canvas canvas;
late VmapController controller;
late VmapCamera camera;
late VmapConfig config;
late VmapRoute route;
late VmapOffline offline;
late VmapRegion region;
late VmapBounds area;
late LatLng point, place;
late List<LatLng> places;
late String directory;
late Map<String, Object?> document;

late Shop shop;
late List<Shop> shops;
late List<Zone> zones;
late Zone? picked;

late Stream<VmapPosition> positions;

void setState(VoidCallback change) => change();
