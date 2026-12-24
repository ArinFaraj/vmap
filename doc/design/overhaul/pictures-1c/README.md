# Step 1C, mountains: pictures

Each picture shows one view before the change, after it, and in MapLibre GL
JS 6.23.1. OpenFreeMap's Liberty style with a hillshade under `water` and
terrain at 1.3 times its height, 640 by 440 at a pixel ratio of 2. The
Matterhorn view has a color-relief and a hillshade layer only, at 1.2 times.

| View | Camera | Pixels apart before | After |
| --- | --- | --- | --- |
| [zermatt](zermatt.jpg) | zoom 12.5, pitch 72, bearing 200 | 59.20% | 0.91% |
| [amalfi](amalfi.jpg) | zoom 12.2, pitch 70, bearing 20 | 43.25% | 1.19% |
| [matterhorn](matterhorn.jpg) | zoom 12.4, pitch 72, bearing 170 | 58.24% | 2.02% |
| [zermatt-flat](zermatt-flat.jpg) | no terrain, zoom 12.5, bearing 200 | 49.42% | 0.00% |

Measured with the render suite's own colour threshold, on Linux with a
software GPU.
