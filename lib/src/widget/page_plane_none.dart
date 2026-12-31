import 'package:flutter/widgets.dart';

import '../render/frame_planes.dart';
import 'map_showing.dart';
import 'page_still.dart';

/// Where the map's frames are shown: there is no page outside a browser.
MapShowing mapShowing({
  required bool mapOnCanvas,
  required bool widgetsOverMap,
}) => MapShowing.canvas;

/// The time on the clock Flutter's frame timings are told by.
double pageMicros() => 0;

/// A page element showing GPU images; there is none outside a browser.
abstract interface class PagePlane {}

/// A page element for GPU images, handed to [onCreated] once it exists.
Widget pagePlaneView(void Function(PagePlane plane) onCreated) =>
    const SizedBox.shrink();

/// The picture that [pages] show, over them; there is none outside a browser.
PageStill? stillOf(Map<int, PagePlane> pages, Color? under) => null;

/// Shows [plane] in its element in [pages].
void showPlane(
  Map<int, PagePlane> pages,
  int index,
  GpuPlane plane, {
  required bool held,
}) {}
