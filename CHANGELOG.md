## 0.32.3

New colours for the built in styles, a clean edge for the globe, far less memory
for it, and a call that places many things over the map at once. 0.32.2 was
tagged but never published, so all since 0.32.1 is here.

- New colours for the built in styles. `VmapStyle.dark` is slate instead of navy,
  with water that is clearly blue, streets lighter by rank, gold for highways
  alone and buildings in moonlight, without the orange glow at their feet.
  `VmapStyle.light` is a cleaner white to match, with white main roads.
- `VmapController.toScreenAll` tells where many places are on the map at once, for
  an app that draws them over it itself in every frame.
- Fixed: zooming over ground seen before swapped its tiles in one frame. They now
  fade like new ones, and ground just reached at the edges is no longer bare.
- Fixed: names piled up on a map zooming out fast. They now keep clear of each
  other where the map will be a moment later.
- Fixed: on a tilted map between globe and flat map, with the built in styles,
  ground and names ran past the globe's edge and its glow, and ended ragged
  against the stars. Ground, air, sky and touches now share one edge all the way,
  with hills too.
- On a flat map tilted past 60 degrees, the built in styles show their sky. The
  haze used to cover all of it.
- Fixed: on the web, hills were dense spikes in browsers that guard against
  fingerprinting by changing what a page reads back from a canvas. Heights are
  read another way there, and so are letters drawn from the device's fonts.
- A globe holds far less: 18 MB of tiles for a tilted view of the Alps where it
  held 82, and the first picture there comes about a third sooner. It no longer
  loads tiles beside the screen, and fills and plain lines take less room, on the
  flat map too.
- Fixed: some views of a globe lacked a tile, a gap in the ground.
- Fixed: in Chrome, on a cross-origin isolated page of an app compiled to
  WebAssembly, a slow device could show the map, cover it with its background
  for a moment and show it again. The map also stands sooner there, and `onIdle`
  waits until the page shows it.
- Fixed: picture tiles shook by up to a pixel under the rest of a moving map.
- Fixed: with a screen reader on, moving or stopping the camera while widgets are
  built, as from the `dispose` of a panel that closes, threw "setState() or
  markNeedsBuild() called during build".
- Fixed: the compass, the zoom buttons and the scale bar threw the same then, with
  no screen reader too.
- Fixed: `text-padding` did not let names along lines come closer. A layer of
  street names that sets it gets that room, and not the wide one that names only a
  few of the streets.
- New data in a GeoJSON source or a `VmapData`, such as a line that grows as a
  vehicle drives, no longer has the whole style compiled again.

Thanks to [Gaurav Yadav](https://github.com/gauravmehta13) for the picture tiles
that move with the map, the camera that may move during a build, `text-padding`
along lines, the style that is not compiled again, and the idea behind
`toScreenAll`.

## 0.32.1

Even flights, and distant buildings whole while their ground loads.

- Fixed: on a tilted map, distant buildings were cut off at the ground, a dark
  line left of a large one, while the ground tile under them was on its way.
- Fixed: long flights stuttered on every platform. Flutter's easing curves are
  good to a thousandth of the way, more than a frame of a flight of 12 seconds,
  so at 120 Hz about half of the frames showed the place of the one before.
- On the web a flight, a zoom or a tilt no longer has Flutter draw the whole app
  again in each frame: the page fills the sky and the background itself.

## 0.32.0

A new API beside the old one, regions kept offline, a compass, a scale bar and
the user's place, a new look for the built in styles, labels that cost a moving
map far less, a faster start on the web, and tiles half the size.

**The new API**

**One release where old and new names both work.** An app written for 0.31
builds as it is, with deprecation notes. `dart fix --apply` does the simple
renames, and doc/migrating.md has the rest. The old names go in the release
after this one.

- What a map takes is grouped by how long it lasts: `VmapConfig` (cache, user
  agent, headers, workers, renderer, fonts), `VmapStyle` (languages, hills,
  edits), `data`, and `VmapLimits`. They replace `network`, `rendering`,
  `fonts`, `styleEdits`, `nameKeys`, `overlay`, `minZoom`, `maxZoom` and
  `maxPitch`. A new `config` starts the map afresh; it was ignored before.
- `data` takes several `VmapData`, each with its own `onTap`.
- `VmapData.points`, `lines`, `areas` and `path` draw the app's own objects
  without GeoJSON, and a tap gives the object back. `VmapData.geoJson` takes a
  document. Their `states` mark objects as picked and the like, and only
  repaint. Moving 10,000 points holds the UI thread about 4 ms after they are
  set, from 44 ms with GeoJSON (Linux, software GPU).
- Typed layers (`VmapCircleLayer`, `VmapLineLayer`, `VmapFillLayer`,
  `VmapExtrusionLayer`, `VmapSymbolLayer`, `VmapHeatmapLayer`), written from
  the MapLibre style spec, with values by zoom, property or state
  (`VmapValue`).
- A circle, a cluster or a wide line takes a tap up to its drawn edge, over the
  edges of tiles too. It took one within 6 pixels of its middle.
- `VmapClusters` gathers points; a tap zooms to where a cluster comes apart.
- `controller.follow` keeps the camera on a place that moves until the user
  drags the map. The user and the app can zoom, turn and tilt meanwhile.
- `featuresIn` takes `layers`, as `featuresAt` does.
- `VmapLimits(bounds:)` keeps the map inside an area.
- `initialBounds`, or `fitBounds` on a controller not yet on a map, opens the
  map on an area, with `initialPadding` around it. A controller made without a
  camera opens where the map's `initialCamera` or `initialBounds` says.
- `flyTo`, `easeTo` and `fitBounds` answer whether the move arrived.
- `onCameraMoveStarted` and `controller.moveReason` say whether the user or the
  app moves the map.
- `statusBuilder` covers the map while it loads and hears what is in the way,
  and `controller.retry()` asks again. It replaces `loadingBuilder`.
- Mistakes in the app's own layers and edits reach `onError` once, with the
  `layer` and `source`, as does a state for a feature without an id.
  `VmapError.willRetry` says whether the map asks again.
- Markers stand on raised ground and on the globe, and one behind a hill shows
  as a trace. They take `onTap`, and `VmapMarker.fitted` is as large as its
  child.
- `VmapStyle(hills:)` raises the ground under any style, and
  `VmapHills(exaggeration:)` sets how high. Colours in edits may be `Color`s.
- Screen readers find each marker and each named point, line and area of the
  app by itself, hear the zoom and the places in view, zoom the map, in a
  browser too, and move it. `nameOf` on `VmapData` names features; without it
  a `name` property does.
- The Tab key goes from the map to its markers and named features in view,
  each with a ring. Enter taps a cross in the middle of a map that takes taps.
- `VmapZoomButtons`, for whoever cannot pinch.
- With the system's high contrast the built in style writes names at 7 to 1
  and draws road edges at 3 to 1; with bold text its names are heavier. Lesser
  names are a little darker by day.
- An iPhone's Reduce Motion makes flights jump, as Android's setting did.
- Words and digits follow the locale in English, Kurdish, Arabic, Persian and
  Turkish; `VmapWords.delegate` gives others. `semanticLabel` of `Vmap` may be
  null and is by default.
- Where text runs right to left the credit is bottom left. It grows with the
  system's text size up to 1.6 times.
- Control, command and alt with a key are left to the browser and the app:
  control and plus zoomed the map instead of the page. Arrow keys are left to
  a text field on the map.
- A position that is out of date is drawn as a ring.
- Labels grow with the system's text size up to 1.5 times.
- doc/guides has a page for each task, each opening with a program to paste and
  run. The example app has a page for what is under a tap on the base map.
- What another map widget needs is in `package:vmap/host.dart`; `gestures.dart`
  and `engine_owner.dart` are deprecated, and `web_worker.dart` was never for
  apps.
- `vmap_flutter_map`: `VmapLayer` takes `style`, `data` and the rest itself, and
  `options` is deprecated.
- Fixed: pictures of an overlay given when the map was first built were not
  used.

**Offline**

- `VmapOffline` keeps named regions of the map on the device: tiles of every
  source, heights, the style, sprites and the glyphs its names need. It needs no
  map on screen, goes on where it stopped, and a map with the same `VmapCache`
  draws from it without a network. It replaces `controller.downloadRegion`.
- Where a tile cannot be had, the tile over it is asked for and drawn enlarged,
  so a region also shows closer than its `maxZoom`.
- Without a network `onError` hears once of tiles that are not on the device, and
  nothing of a source that is. It heard of each tile.
- The disk cache drops what was used longest ago past `VmapCache.maxBytes`,
  256 MB unless set.
- Fixed: the disk cache could stay far over its limit when many tiles came in at
  once, until the next one was written.
- All sources of a map share `VmapConfig.workers` isolates. New GeoJSON data
  shows 15 to 35 percent sooner, and a page takes 10 to 15 percent less memory
  in Chrome.

**Your own 3D**

- `customLayers` takes the app's own Flutter GPU layers, drawn in the map's
  pass, hidden by its buildings and hills and hiding them, on phones, desktops
  and the web. `package:vmap/custom_layer.dart` has what they need, the light the
  buildings stand in by day and night included.
- `package:vmap/moving.dart` has `VmapRoute`, a route with a border, traffic
  colours and the part already passed, that shows faintly through buildings, and
  `VmapFleet`, thousands of things that glide to where they were last told to
  be. Give both to `customLayers`. Neither builds a tile again.

**Controls**

- `VmapCompass`, `VmapScaleBar` and `VmapUserLocation` lie over the map in a
  `Stack`. Their colours follow the style's background, light or dark, or a
  `VmapControlLook` of the app's own.
- `VmapUserLocation` takes a stream of positions from the app, so vmap brings no
  location plugin and asks for no permission. It can keep the user in the
  middle, and the way they face up.

**Moving the map**

- The place under the finger stays under it over hills and on the globe. It
  slipped by up to 123 pixels in a drag of 240 over hills, and by 66 on the
  globe. The globe keeps its size when it is dragged towards a pole.
- A pinch coasts about the place between its fingers, not about the last one to
  lift, and one at the deepest zoom leaves the map in place.
- A single notch of the wheel eases, and quick presses of `+`, `-` and the
  arrows add up.
- A touch that stops a fling is no tap. A slow tap is one, up to a long press. A
  mouse drags after 3 pixels, from 8.
- A wheel or a trackpad takes over from a flight of the app, and with all
  gestures off touches leave flights alone.
- While the map moves over ground with no tiles, a coarser tile is asked for
  first. Four flings on a slow network show an empty screen for 2.2 seconds,
  from 4.7 (canvas renderer, a server with 400 ms of delay and 150 kB/s).
- `VmapRenderOptions(keepOverview: true)` keeps a few coarse tiles over the view,
  so a fast zoom out shows a coarse map at once and not the background.
- Fixed: a fast fling up a tilted map could jump back or speed up.
- Fixed: a drag that the system takes away went on to coast.
- Fixed: two fingers going up fast turned the map instead of tilting it.
- Fixed: taps and drags missed the ground across the 180 degree line as the globe
  turns flat.
- Fixed: a rolled map much wider than tall threw an error in its frames.
- Fixed: with `VmapCamera.padding` on a tilted map the GPU drew the ground,
  lines and buildings away from the markers, labels and taps, the more so the
  further from the camera's centre.
- Fixed: on the globe a camera with a `roll` turned the markers, labels and
  taps but not the map.
- Fixed: with padding and a `roll` on a tilted map the ground could end short of
  a corner of the screen.

**The built in styles**

- **Names are in the language of the app**, by the locale around the map, where
  the tiles have one, and local elsewhere. They were all local, and are again
  with `languages: []`. An app without `supportedLocales` counts as English, as
  it does to Flutter. Other styles write what they ask for, as before.
- A map in the built in style stays on screen while the language of its names
  changes: each tile shows until it is written anew. It went blank for a moment.
- Names have an order: a city's name grows with its rank, countries are spaced
  and grey, stations, parks and sights come before shops, and names take a
  colour by kind. Seas, rivers and airports are named, and road tunnels are
  see-through.
- Main roads show their numbers on signs and places have an icon, day and night,
  in the colours of the palette. The package draws both, and nothing more is
  fetched.
- Flat buildings have a thin edge.
- No place at the very edge of the globe is named.
- The credit is dark on a dark map. `VmapCredit` in `package:vmap/host.dart`
  shows it over other map widgets.
- New colours by day and night, and a globe at low zooms, lit from one side
  among stars. Highways glow at night, and ice is white.
- Fewer names of small places until the map comes close, and none of bus stops,
  gates, bollards, bins and bicycle racks.
- Buildings lie flat from above and rise as the map tilts and comes closer,
  with cast shadows, light from the sky, haze in the distance and lit windows
  at night. Street names hide behind them. Styles an app brings look as they
  did.
- Buildings that stand take their colour from the palette's `building`, so an
  app's own `VmapPalette` colours them too.
- `VmapRenderOptions(effects:)` sets how much of that light is drawn: all of it
  (`VmapEffects.full`), no shadows (`reduced`), or all of it until the GPU falls
  behind (`auto`, the default). Shadows take 8 MB of GPU memory in a
  page and 13 in an app while buildings stand, and more for as long as tiles
  with buildings arrive.
- `VmapStyle.builtIn(hills: VmapHills())` shades the hills and raises the ground.
  It is off unless set, as it asks a second server for tiles of heights, which
  `VmapHills(tiles:)` can name.

**Labels**

- Over flat ground labels stay on the GPU between frames, and a moving frame
  sends only what changed. Over a tilted Paris on a Mac, painting a frame takes
  0.58 ms instead of 1.49, and labels are 19% of it instead of 67%.
- Names in scripts the map has no letters for, Chinese or Hindi for one, are
  drawn from the letter atlas like the rest. They had a canvas of their own.
- Fixed: Hindi, Bengali, Tamil, Khmer, Burmese and other names whose letters
  join or change places were misspelled in styles with glyph ranges.
- Labels no longer blink on a moving map: one that came stays for at least a
  second, and one that went waits as long.
- Labels of layers above each other share a draw call, halos and all, and tiles
  are clipped with less to send: a tilted city takes about half the uniform
  binds a frame, and its garbage collections are shorter.
- The work a new choice of labels makes is spread over the frames after it, so
  a moving map has fewer slow frames.
- A symbol layer with `"vmap:hidden-by-buildings": true` in its `metadata`
  leaves out names along lines that buildings hide.
- On a tilted map the built in styles leave out street names near the horizon
  that lie too flat to read; they showed as dark dashes in the haze.
- Chinese and Japanese names stand upright down steep roads, with their images
  and sizes.
- Two layers that differ only in paint both draw their names, as for a glow
  under a text. The second used to make way for the first.
- A name is drawn whole when the style's glyphs lack one of its letters.
- Overlapping labels of a layer with a sort key are drawn one by one, halo and
  all.
- A formatted label keeps its sizes and colours without the style's glyphs.
- Fixed: names kept the colour and halo of the style before when a style of the
  same layers took its place, as night after day.
- Fixed: a tilted map where the globe turns flat could draw the name of a place
  beside the camera thousands of pixels high, which took a gigabyte or ended
  the app.
- Fixed: names and markers slid beside their places as the globe turns flat on a
  tilted map.
- Icons that are distance fields, and icons fitted to their text, cost a moving
  map no more than other icons.
- Fixed: a map whose labels may stand on several sides of their place could go
  on for ever between two of them.
- Fixed: the icons of a style with only labels could be drawn without the GPU,
  or in the wrong size.
- Fixed: a view crowded with labels could go on asking for frames and never
  come to rest.

**The web**

- The first full picture comes sooner. A flat Paris on a Mac takes 400 ms in
  Chrome instead of 1033 (MapLibre GL JS 420) and 648 in Firefox instead of 1307
  (677). WebKit is still slower than MapLibre GL JS: 601 ms instead of 1149, to
  its 326.
  Without a GPU, over seven views in Chrome, it took 1.0 to 1.8 times as long as
  MapLibre GL JS's, down from 1.8 to 3.1.
- Hill shading comes 0.7 to 0.9 seconds sooner in Chrome: a tile of heights is
  shaded once, where it was shaded again for every tile that came beside it.
- Letters of vmap's own fonts, such as Arabic, are drawn in the workers that
  build tiles instead of one more, which starts them sooner. Erbil's first full
  picture comes 0.2 seconds sooner.
- `vmap_start.js`, an optional script for the page, has the first view's tiles
  built while Flutter loads. With it the same picture takes 349 ms in Chrome,
  483 in Firefox and 481 in WebKit. See the README.
- A moving map in Chrome takes about a third of the processor time: 3 ms a
  frame over all threads in a flat Zurich instead of 10.5, and 4.5 in a tilted
  New York instead of 11.7 (MapLibre GL JS 6.7 and 8.9; Linux, software GPU). A
  map without markers or other widgets that follow it draws between Flutter's
  frames, in flights, flings and wheel zooms too, and the page shows its canvas
  with no copy.
- A moving globe takes a quarter of the processor time, 2.0 ms a frame instead of
  8.2 (MapLibre GL JS 2.3; Linux, software GPU).
- A page with a map takes about 20 MB less memory in Chrome at 2560 by 1600
  pixels: 110 MB in a flat Zurich instead of 132 (MapLibre GL JS 65). Flutter
  without a map takes 56.
- The sky and the air around the globe are drawn on the GPU with the map, not on
  a canvas of their own.
- The sprites and the shaders are asked for before Flutter starts by
  `vmap_start.js`, and a style's sprite picture beside its index. With an answer
  taking 40 ms, a flat Zurich shows 110 ms sooner with the script.
- A page downloads about 280 KB less, compressed, before the first picture. It
  gets its own shaders alone, 212 KB instead of 1,054 (40 KB compressed instead
  of 152), and vmap's own fonts (172 KB compressed) only once a name needs them,
  such as one in Kurdish. A flat Zurich shows after 3.9 seconds instead of 4.1 at
  20 Mbit/s. An app for iOS or macOS carries the Metal shaders alone, one for
  Android, Linux or Windows those for Vulkan and OpenGL ES.
- Fixed: in Chrome, a moving map trailed its markers by a frame, in an app
  compiled to JavaScript or on a page that is not cross-origin isolated.
- Fixed: where Flutter takes a second over a frame, a map whose hills went flat
  could be empty for a frame.
- Fixed: hills seen from above were washed out white in Firefox.
- Fixed: hills could stay flat, or never finish loading, in WebKit when the
  browser lost or emptied a picture on its way.
- `onIdle` waits for sprites, glyphs and late names, so it is called later than
  before.
- A map comes back when the browser takes its WebGL context away, as phones do
  to pages in the background. It was drawn on the canvas, slower and without
  terrain or the globe, until the page was loaded again.

**Memory and tiles**

- Tiles on a globe take half the GPU memory: 83 MB instead of 151 over the Alps
  with hills in Chrome. Large tiles on the flat map take a little less too.
- The globe takes 34 MB less for textures while its ground is one colour, and
  up to 67 MB less further in.
- A moving frame takes fewer draws and uniform writes: a flat Paris in Chrome
  111 draws instead of 195 (MapLibre GL JS 508), and a tilted New York 259
  instead of 441 (1,067).
- Tiles take about half the GPU memory: buildings 20 bytes a vertex instead of
  52, fills and lines 16 instead of 24, indices 16 bits instead of 32 but in
  the densest fills and lines. Ten zoom 14 tiles of Paris go from 134 to 68 MB.
- A road and its casing are held once in a tile and drawn twice where they are
  many: after a move the tiles of a tilted New York take 60 MB in Chrome
  instead of 80, and those of a flat Paris 69 instead of 81.
- On Linux, macOS and Windows a map that is flat again lets go of what tilted
  maps are smoothed with, 131 MB at 2560 by 1600 pixels.
- Geometry further than two tiles from its own is cut off there, as MapLibre
  does.
- Frames are drawn into two textures in turn instead of three, and what a fade
  or a translucent layer needs is let go a second after its last use, or once the
  map has stood still that long. In Chrome
  at 2560 by 1600 pixels a tilted Erbil holds 72 MB of textures, down from 203,
  and a flat Zurich 72, down from 173 (MapLibre GL JS 35).
- A tilted city takes fewer draw calls: 124 a frame instead of 317 over New
  York. A layer's paint is worked out again only when something it depends on
  changes.
- Tiles cut from a deeper zoom's ancestor are cut 2.6 times as fast, and that
  ancestor is read once for all of them: New York's tiles are built in a fifth
  less time in Chrome.
- When memory is short, pictures and heights off the screen are let go too.
- A dense map is drawn in several passes, so that none outgrows the memory a
  phone's GPU has for one: raised ground took up to 4.2 million vertices in a
  pass and takes 0.55.
- Flying over tilted cities, the largest frame hands the GPU about a third less:
  shadows are made over several frames, only rising buildings are drawn twice, and
  buildings do not fade where a frame has much to draw.
- The shaders of an app take 45 KB compressed on iOS and macOS, 115 on Android,
  Linux and Windows and 40 in a page, from 58 on each.
- What the GPU has to compile for a style is compiled a little at a time while
  the map stands still. The first tilt, turn to the globe or tile that faded in
  waited for it, by an estimate 0.15 seconds on a phone. On OpenGL it helps only
  in part. `stats.compiling` tells of it, and `slowPaints` keeps the 300 slowest
  paints, no longer the newest.
- Fixed: a tile asked for again just as its download was called off failed, and
  `onError` heard that it was cancelled.
- Fixed: a flat map could go on drawing frames after the globe or raised ground.
- Fixed: patterns could stay missing on the globe and on raised ground.
- Fixed: in a browser raised ground could show a wrong tile for one frame.

**Terrain**

- Hills no longer move the camera as they load: the ground stays flat until its
  heights are here, then rises, and finer heights blend in.
- Over terrain, raster, hillshade and background layers keep their place in
  the style. They were drawn under every fill and line.
- `hillshade-illumination-anchor` is read. Its default, `viewport`, keeps the
  light on its side of the screen: the shade follows a turning map in every
  frame. Set `map` for the light of earlier versions. A change of hillshade
  paint shows on tiles already loaded.
- On the globe a raster or background above a vector layer keeps its place.
- Terrain takes up to 67 MB less memory in styles without a
  `fill-layer-opacity` or `line-layer-opacity`.
- Fixed: a slope beside the camera could be missing, leaving a black corner.
- Fixed: zooming out over hills could show much coarser shading in place of the
  sharp one already there, ending in a straight edge.

**Styles an app brings**

- Read now: `fill-layer-blend`, `line-layer-blend` and `raster-layer-blend` (on
  flat ground and Flutter GPU), `fill-rounded-corner-distance`, the light's
  `ambient-color` and `ambient-intensity`, the darker feet of
  `fill-extrusion-ambient-occlusion-*`, `interpolate-oklab` and
  `interpolate-oklch`, colours written as `oklab()`, `oklch()` and
  `color(display-p3)`, and `pitch`, `bearing` and `distance-from-camera` in the
  filter of a symbol layer.
- The sky's fog lies over flat ground and the globe, as it did over terrain.
- A fill layer fills lines too, closed as rings, as MapLibre does. Give one over
  mixed data the filter `['==', ['geometry-type'], 'Polygon']`.
- Buildings come in over their plans as the map tilts, and icons fade out with
  their names.
- Routes and moving things are no longer cut to pieces by buildings that are
  still low.
- Buildings of a see-through layer show only their nearest walls when they have
  a pattern, and take the opacity of their layer.
- Lines with an offset keep their distance at sharp corners, and a line pattern
  no longer jumps in length at a whole zoom.
- Icons fitted to a text follow the text's size, and icons with an offset keep
  their size on a tilted map.
- On the globe, heatmaps and circles that lie on the map bend with it. An
  `image` source at an angle lies on the globe and on raised ground.
- Hills stand on the globe, and as it turns into the flat map. They were left
  out there until the map was flat. They are still off until asked for.
- Where hills end below the horizon the sky goes on down to them, in place of a
  strip of what is behind the map.

**Loading and failures**

- A frame the GPU refuses no longer hands the map to the canvas for good. The
  frame before it stays, the GPU is asked again, and `onError` hears a `gpu`
  error with `willRetry`. The canvas takes over after six within a minute.
- Fixed: on Vulkan the light on a tilted city's ground put two things on one
  binding, which a driver may crash on.
- Fixed: on Vulkan each height tile, picture tile and sprite sheet made Flutter
  wait for the whole GPU while the map drew, which could crash the app.
- Heights are right on phones whose GPU stores what it draws compressed with a
  loss. Hills would be dotted with flecks and spikes there.
- Buildings that come in over a dense city hand the GPU half as much in a pass.
- Fixed: an Android app left with a map on screen and opened again, while the
  system kept its process, held on to all of the old map's GPU memory, some
  hundreds of megabytes each time.
- On OpenGL ES an app left while its map moved, and closed then, kept the buffers
  of the last frame, some 50 MB. The map no longer draws once the app is left.
- A dense city hands the GPU about 40% fewer bytes a frame from its vertices,
  which a phone's driver may keep room for: 66 MB over New York, from 107.
- A frame that was drawn lets go of its passes. One could stay, with images as large
  as the screen, up to 97 MB.
- A phone lets go of 80 MB of a tilted map's GPU memory once the map has been
  flat for a while, as desktops did.
- A closed map gives its GPU memory back within a second or so. An app at
  rest kept all of it, as Dart was not told how much it was.
- The room tiles take on the GPU is given back once they go. It stayed at the
  most it ever was, 190 MB after a look at New York and 95 to 130 now. Phones
  keep fewer tiles that are out of view.
- Shadows and ground shading come and go with their buildings. On a fast zoom
  into a city they showed first, as a dark patch.
- Known, mended in 0.32.1: while a distant tile is on its way over a tilted
  city, a large building can be missing for as long and only its shade show.
- Icons, dashes, names, models, routes and fleets come back after a phone's GPU
  refused them memory once.
- Fixed: a globe far out could throw at every frame. Where the canvas draws the
  map it draws a globe style flat.
- Where the canvas draws the map, buildings no longer vanish near the edge of the
  screen or change order, and `onError` says when the app's own layers, routes,
  fleets and models are left out.
- Fixed: Android phones on OpenGL ES whose driver allows a shader no more than
  the 256 uniform vectors every phone has, and the Android emulator, drew the
  map on the canvas, without terrain or the globe. They draw it on the GPU.
- `onError` hears a source that could not start, with its address, and the
  loading cover goes.
- GeoJSON named by an address reports a failed download, or an answer that is
  not GeoJSON, like any other source, and is asked for again.
- A style that could not be loaded is asked for again until it loads.
- Fixed: `reload()` and `clearCache()` kept the old heights of raised ground.
- Fixed: a request that hung while connecting, as behind a silent proxy, never
  timed out and kept its place in the queue.
- Fixed: a region downloaded from a vector PMTiles archive was blank without a
  network when the style gave no `maxzoom`. An archive last opened with an
  older version has to be opened once with a network.
- Fixed: a dense city over hills, on the flat map or the globe, could ask more of
  a phone's GPU in one pass than it can hold. Its buildings are now drawn in
  several.
- Fixed: one refused read of a height tile no longer changes how heights are read
  for the rest of the run.
- Fixed: on Android's emulator, which draws with OpenGL ES, a map opened after
  another could be drawn only in part, cut to the size of the buildings' light map.
- Fixed: on Android with OpenGL ES a tilted map could stop being drawn for good,
  with no error, when the textures it smooths edges with came out unusable. They
  are tried when they are made, made again, and after three tries gone without.
- Fixed: zooming out over a city, distant buildings left before the coarser
  tiles came, and their shadows stayed on the ground.
- Fixed: the shade of distant buildings lay on the ground before they came in.
- Fixed: a dense city beside routes, moving things, models or a second layer of
  buildings could ask more of a phone's GPU in one pass than it can hold. It is
  drawn in several now, and its buildings no longer pop up.
- Fixed: an app was told that its own layers are not drawn while the style was
  still loading.
- Fixed: in a tile with more than 64 different values of a property, the
  features past them took the paint of another. The limit is 4,096.
- Fixed: one odd value in an expression, such as a number without end, could
  lose a whole tile.
- Fixed: a sprite sheet or a range of letters lost to a bad connection is asked
  for again, and a lost sheet reaches onError.
- Fixed: controller.stop() and a jump of the camera end the zoom of a mouse
  wheel; the map went on to another zoom.
- Fixed: an ease after a jump or over the 180th meridian could shoot off;
  padding was dropped while following; onCameraIdle did not come after a held
  double tap.
- Fixed: a paint change made while another ran jumped.
- Fixed: with a marker on the map, texts that may overlap, such as counts on
  circles, moved or went missing.
- Fixed: scheme, bounds and minzoom of a TileJSON are read.
- Fixed: a cluster of a thousand reads 1k, and clusters with minPoints or a
  radius of 0 gather as MapLibre's.
- Only the buildings in view are drawn, not every one of a tile that shows a
  corner. A turning map of Paris over hills draws 1.3 million indices a frame,
  from 3.4, and hills on the globe 0.7, from 2.6.
- A new tile redraws its own part of the shadows' map, not the whole of it, and
  raised ground draws a picture again only when it changed.
- Fixed: over hills and on the globe a map with moving things did not come to
  rest until the longest way ever told was over.
- Fixed: shadows stayed where new data took their buildings away.
- Fixed: a custom layer taken off and put back while it loaded lost what it had
  made.
- Fixed: thin bright lines could show under names.
- Fixed: dashes and gradients stayed away once the GPU had refused their
  texture.
- With hills, the first whole picture is there sooner: Zermatt in Chrome after
  1.0 s, from 1.26.
- Fixed: in a style with a sky, fog lay over far buildings in a dense, steeply
  tilted city, and came and went as the map turned.
- Fixed: a tile was lost where one of its lines turns straight back on itself.
- Fixed: `engine.drawingWith` said the canvas until the shaders of a new map had
  loaded.
- A frame that moves the wide shadows over a city sends 211 draws, from 717.
- `VmapStats.shadowsDrawn` counts how often the map of shadows was drawn.
- The built in styles show more road signs, on plates that stand out from their
  roads: 18 in place of 14 over Frankfurt on a phone.
- Tiles are built in a third less time, and loading them over a city makes a half
  to three quarters less garbage, so Dart stops the map less often.
- vmap no longer depends on `dart_earcut`.
- Fixed: a map whose hills were switched off kept their heights, and up to 48 MB
  of the picture laid over them while it drew no more frames.
- Memory given back when the system asks for it goes at once, without another
  frame.
- Tiles are built in lists kept from the tile before, so Dart stops the map for
  its memory less often while tiles load: 104 times in place of 171 in the same
  flight.
- A map that has just stopped spends less time on labels in one frame.
- A slow paint in the stats names its parts and the CPU time it took.
- Fixed: after a change between two styles with different fonts, letters already
  drawn kept the old style's font.
- Fixed: a map whose style changed over and over kept the text layers and letters
  of the styles before.
- Fixed: tilting a map to its horizon could bring down an Android emulator that
  draws without a GPU.

**The API**

- `VmapBounds` may cross the 180th meridian: a west greater than its east does,
  and `VmapBounds.around` takes the shorter way. Fitting, downloads and
  `featuresIn` follow. Before, `fitBounds` took corners given the wrong way
  round.
- Styles whose palettes are equal compare equal, and so do equal
  `VmapRenderOptions`, so building them again in `build` loads nothing.
- `onStyleLoaded` is called for each style that loads, not only the first. A
  style drawn from the cache and then replaced by a newer one counts as two.
- `Vmap` works without a `Directionality` around it.
- A disposed map leaves no timer behind, so widget tests holding one pass.
- The render tests followed are those of MapLibre GL JS 6.23.1.
- The license page names MapLibre GL JS, whose text shaping, globe and some of
  whose shaders vmap follows.

Thanks to [Gaurav Yadav](https://github.com/gauravmehta13) for the padding of a
tilted map, markers in step with the map in Chrome, `keepOverview`, and tinted
models in vmap_scene ([#27](https://github.com/ArinFaraj/vmap/pull/27),
[#28](https://github.com/ArinFaraj/vmap/pull/28),
[#29](https://github.com/ArinFaraj/vmap/pull/29),
[#30](https://github.com/ArinFaraj/vmap/pull/30)).

## 0.31.2

- Fixed: a source whose TileJSON could not be loaded, with no address kept
  from an earlier run, started a new set of tile workers every frame and
  never closed the old ones, until the app ran out of memory. It now closes
  them and tries again after 3 seconds, twice as long after each failure,
  up to about six minutes.
- Fixed: a TileJSON answered with an HTTP error, but a body that looked
  right, was taken as the source's tiles.
- Fixed: tiles read at the same time from a PMTiles file on the device
  could fail.
- Fixed: a raster layer whose TileJSON, or whose PMTiles archive's deepest
  zoom, could not be read stayed blank until the map was reloaded. It now
  tries again like a vector source.
- Fixed: one failed read of a remote PMTiles archive's header failed every
  tile of that archive until the map was reloaded.
- Fixed: a GeoJSON address answered with an HTTP error was read as data.
- A TileJSON that lists no tiles is now reported as an error instead of
  drawing nothing.

Thanks to [Mark Schmale](https://github.com/m-schmale) for the TileJSON and
PMTiles fixes ([#18](https://github.com/ArinFaraj/vmap/pull/18),
[#19](https://github.com/ArinFaraj/vmap/pull/19)), the first code in vmap from
outside the project. Reviewing them is how the worker leak above was found.

## 0.31.1

- Fixed: a GPU that refused the label text's texture or command buffer made
  every frame throw. The map now falls back to the canvas and frees its GPU
  memory. (From 0.30.2, which 0.31.0 did not include.)
- Fixed: the first launch after an install could freeze an iPhone while the
  GPU compiled every shader at once. Shaders are now compiled over the first
  frames. (From 0.30.2, which 0.31.0 did not include.)
- Fixed: a GPU that refused a frame could crash the app natively, as Flutter
  calls a refused frame's completion twice. The map now falls back to the
  canvas.
- Fixed: changing `markers` while labels were being placed could throw a
  `RangeError` in `PointLabels`.
- Web: shaders compile in parallel, and the page no longer waits on them
  while the map loads.
- Web: the map asks for the faster GPU on machines with two, as MapLibre
  does.
- Web: a GPU that falls two frames behind now shows the last frame again
  instead of stalling the page, as native platforms already did.

## 0.31.0

- Tiles fade in instead of popping in, over `VmapRenderOptions.tileFade` (200 ms
  by default).
- Fewer blank layers and missing buildings while tiles load.
- Tiles along a `flyTo` or `headFor` load sooner, and a turning camera stops
  rebuilding tiles.
- Web: about 40% fewer WebGL calls a frame, and no flash where the globe meets
  the flat map.
- The cache keeps glyph ranges, writes files whole, and fetches broken files
  again.
- `flyTo`, `easeTo` and `fitBounds` take the short way across the antimeridian.
- `markers`, `styleEdits` and `featureStates` edited in place are picked up.
- A map drawing with an app's `engine` hands it its `markers`.
- New: `featuresAt(layers:)`, `VmapEngineOptions` and `VmapEngineOwner`.
- Android needs no setup.
- **Breaking:** `dart run vmap:setup` is removed. The README lists the steps for
  other platforms.

## 0.30.2

- Fixed: a GPU that refused the label text's texture or command buffer made
  every frame throw. The map now falls back to the canvas and frees its GPU
  memory.
- Fixed: the first launch after an install could freeze an iPhone for over a
  second while the GPU compiled every shader at once. Shaders are now
  compiled over the first frames, as they are needed.

## 0.30.1

- Fixed: right-to-left names that wrap lost their direction on later lines.

## 0.30.0

- Fixed: a blank map on Android phones using Vulkan (since 0.27.0).
- Fixed: missing road shield numbers on Android phones using OpenGL ES.
- Fixed: a place's main label could be missing in Firefox and Safari.
- About a quarter less memory.
- Much faster in Chrome and Firefox.
- Pin icons come from `material_ui`.

## 0.29.3

- Fixed: thin lines at the joins of Arabic and Kurdish letters.
- Labels finish drawing much sooner after the map loads.

## 0.29.2

- Heatmaps and layers above the labels cost less to draw, and the web allocates
  less each frame.

## 0.29.0

- Buildings reach the horizon in views tilted past 60 degrees.
  `farBuildings: false` turns it off.
- Timeline marks are off unless built with `--dart-define=VMAP_TIMELINE=true`.

## 0.28.0

- `VmapController.headFor` loads tiles ahead of your own camera code.
- Something always stays drawn while tiles load.
- Tiles load and cache the way MapLibre does.
- Layers show and hide at their zoom range at once instead of fading.

## 0.27.2

- Fixed: a GPU that refused a texture or command buffer made paint throw. The
  map now falls back to the canvas.
- Fixed: an image the GPU could not decode left its load waiting forever.

## 0.27.1

- Fixed: `toLatLng` and `toScreen` threw before the map was laid out.

## 0.27.0

vmap is now its own map engine, drawn on the GPU. flutter_map support moved to
`vmap_flutter_map`.

- New `Vmap` widget with 3D buildings, terrain, the globe and MapLibre's
  gestures.
- New `VmapController`: `flyTo`, `fitBounds`, `featuresAt`, `downloadRegion` and
  more.
- Labels use the style's glyph ranges, with vmap's own shaper for the rest.
- Much faster on the web, and `--wasm` works.
- **Breaking:** most of the API changed:
  - `VMap` and `VMapController` are `Vmap` and `VmapController`, and
    `MapCameraPosition` is `VmapCamera`.
  - `VmapLayer`, `VmapMap` (now `VmapFlutterMap`), `VmapGestures` and
    `NamedMarker` moved to `vmap_flutter_map`.
  - Settings are in `VmapNetworkOptions`, `VmapRenderOptions`,
    `VmapLabelOptions` and `VmapGestureOptions`.
  - Zoom levels follow MapLibre, one below flutter_map.
  - `onError` receives a `VmapError`, and stats moved to
    `package:vmap/debug.dart`.
  - Needs Flutter 3.47.1 or newer.

## 0.26.0

- First release on pub.dev.
- On the web, tiles are built in a web worker that ships with vmap.

## Before 0.26.0

Not published. vmap grew from a flutter_map vector tile layer into a MapLibre
style renderer with icons, clustering, PMTiles, heatmaps, hillshade, data-driven
styling, offline downloads and web support.
