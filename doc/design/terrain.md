# 3D terrain

Hills and valleys drawn from a raster DEM, on the Flutter GPU tier only
(D6, D10: the canvas tier keeps hillshade). Read against MapLibre GL JS
`render/terrain.ts`, `webgl/render_to_texture.ts`, `data/dem_data.ts` and
`shaders/glsl/terrain.*.glsl`.

## The approach: drape, do not displace

Vector meshes have large triangles: a lake can be a handful of vertices,
so moving the map's own vertices up and down cannot follow a hillside.
As MapLibre does, the flat layers of each terrain tile are drawn into a
texture, and that texture is laid over a grid mesh raised by the DEM.
Buildings, labels and the camera take their height from the same DEM.

## Pieces, in the order they are built

1. **Elevation tiles.** The style's root `terrain` names a `raster-dem`
   source and an `exaggeration`. Its tiles are fetched and decoded in the
   tile workers (`raster.dart` already decodes Terrarium and Mapbox RGB).
   Each keeps a one pixel border filled from its neighbours once they
   load, as `DEMData.backfillBorder` does, or every tile seam shows.
2. **Height on the CPU.** A bilinear lookup in metres for any world point,
   from the deepest loaded DEM tile covering it. The camera, label anchors
   and building bases read it.
3. **The grid mesh.** One grid per terrain tile, heights written on the
   worker into the vertex buffer: an OpenGL ES 3 vertex shader may not
   read textures on every phone. One shared index buffer. Skirts hang
   down each edge, a fifth of the tile's width in metres, to hide the
   gaps between tiles of different zoom.
4. **The drape.** All terrain tiles' flat layers are drawn in one render
   pass into an atlas texture, one viewport and scissor per tile
   (`RenderPass.setViewport`, `setScissor`). Raster and hillshade tiles
   go in first, then the vector layers; symbols are drawn over the map.
5. **Only what changed.** A tile's atlas slot is drawn again only when
   its tiles, its paint or the zoom changes it. Zooming redraws every
   frame anyway; that is the case to measure on the phone first.
6. **Depth.** The draped ground writes depth, so buildings stand on it
   and labels behind a hill fade as they do behind buildings.
7. **Style and camera.** `terrain.exaggeration`, the `setTerrain` test
   operation, and a camera kept above the ground.

## The first slice

One terrain tile raised and draped, unlit, on the phone, with its
frame time, before labels or buildings learn about height. The bar is
Arin's smoothness on the phone, not the 38 terrain render tests.

## Open

- Mapterhorn's attribution terms and its real resolution over the Zagros
  (open question 7) before it becomes the default source.

## Where it stands (2026-10-14)

Built: elevation tiles with filled borders and a height lookup; the
style's `terrain` source loaded through the raster tile store; the drape
atlas drawn in one pass, stand-in tiles included so a tile still loading
leaves no hole; raster tiles, hillshade tiles and north-up image sources
draped with the vector layers, so a hillshade lies on the hills it shades;
one shared grid with skirts, raised in the vertex shader from r32Float
height textures; buildings standing on the ground at
each corner, read from the same textures, their feet sunk 2 m into slopes;
labels projected standing on the ground, and hidden when a hill stands in
their line of sight, walked over the heights as MapLibre reads its terrain
depth. The camera stays at least 50 m above the ground under it: when a
hill would reach it, everything sinks instead. Everything is drawn relative to
the ground under the map's middle, eased as the camera moves, so depth
precision does not depend on how high the land is.

Heights that arrive change the ground, never where the map is looked at
from. The ground stays flat until every tile in view has heights, coarse ones
four zooms up being asked for first, and then grows for half a second. Finer
heights blend in over the ones they replace for 0.4 s: a texture twice as
wide holds both while they do. The place under the map's middle keeps its
place on the screen through all of it, and only the camera's own movement is
eased, by time and not by frame. Heights go to the GPU a frame before the
first draw that reads them, as Impeller's Vulkan backend orders the copy
before fragment shaders alone.

The atlas gives the 32 nearest tiles 512 px slots and up to 128 more
256 px slots in a 4096 px square. A tilted view wants many far tiles; with
64 slots of one size the farthest fell out for a few frames on every zoom,
and the top of the screen showed only labels.

On the phone (Vivo V2514, Vulkan), flying to Korek mountain with Liberty
and the AWS Terrain Tiles at 1.5 times: 568 frames in 4.8 s, build p99
5.5 ms, raster p99 3.8 ms, the same as without terrain. A first version
that made a mesh per tile on the UI thread fell to 14 frames in 3 s.

The ground is not lit of its own accord: as in MapLibre, a style lights it
with a hillshade layer, and lighting it as well would shade it twice. Nor
is it hazed of its own accord: as in MapLibre, a style's `sky` fades it
into its fog colour past 60 degrees of pitch. An
image source at an angle other than north up still lies flat.

Hills beyond the flat ground's far edge are covered too, up to just under
the horizon, so far mountains stand into the view as in MapLibre. They stand on
the globe too ([globe-hills.md](overhaul/globe-hills.md)). Still to come: the `setTerrain` test operation.
