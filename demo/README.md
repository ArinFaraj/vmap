# vmap demo

The showcase at https://arinfaraj.github.io/vmap/: places to fly to (a city in
3D, Erbil's citadel, the Matterhorn, the globe, earthquakes as heat) and a panel
for the look, the names and the data. The `Demo` workflow deploys it on every
push to `main`.

```bash
cd demo
flutter run -d chrome --wasm
```

| In the address | What it does |
| --- | --- |
| `?place=erbil` | opens there: `newyork`, `erbil`, `matterhorn`, `world`, `quakes` |
| `?look=night` | `day`, `night`, `liberty` or `positron`; without it the system's light or dark |
| `?still` | the camera does not turn after a flight |
| `?ratio=3` | draws up to 3 pixels a point; 2 unless given |

The keys 1 to 5 fly to the places.

What keeps it smooth on a phone:

- Flights are the controller's own, which move the map in the browser's frames
  and leave Flutter's canvases alone. A ticker of the app that sets the camera
  draws them all again for every frame.
- Nothing over the map follows the camera, and nothing is blurred.
- The map draws at most two pixels for each point, through the `MediaQuery`
  around it. At three it fills 2.25 times as many.
- Data that is not shown is not on the map.

`assets/fonts/Inter.ttf` is a cut of Inter under the SIL Open Font License,
which lies beside it.
