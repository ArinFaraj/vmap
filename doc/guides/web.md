# The web

vmap needs no change to `web/index.html`. Build with WebAssembly, and serve
Flutter's engine from your own host:

```bash
flutter build web --wasm --no-web-resources-cdn
```

Serve `build/web` with these two headers, which give Flutter a thread of its
own to draw on:

```text
Cross-Origin-Opener-Policy: same-origin
Cross-Origin-Embedder-Policy: require-corp
```

Without them the map draws too, less smoothly. With them, pictures and scripts
from other hosts need a `Cross-Origin-Resource-Policy` or CORS header of their
own. Browsers without WebAssembly garbage collection get the JavaScript build
by themselves.

What differs in a browser:

- The tile server has to allow requests from other origins (CORS), as
  OpenFreeMap does.
- There is no cache on disk but the browser's own, and no regions:
  `VmapOffline.supported` is false.
- A PMTiles archive has to be at an `https://` address.
- Two fingers on a trackpad zoom, as on other maps in a browser. In a page that
  scrolls, `gestures: const VmapGestureOptions(scrollZoom: false)` leaves the
  wheel to the page.

A page whose first view is known can have its tiles built while Flutter still
loads: see [the README](../../README.md#the-web).
