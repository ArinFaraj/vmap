# How models are drawn

## In the map's own pass

A model has to be hidden by one building and hide the next. That takes the
depth the buildings were drawn with. On phones that depth lives only in tile
memory while the pass is open, so a model must be drawn in the same pass.
`VmapModelLayer` is a `VmapCustomLayer`, which vmap calls inside it.

## Why not flutter_scene

Read in the source of flutter_scene 0.24.6 and 0.25.1 on pub.dev:

- Every public way to render a `Scene` opens passes and targets of its own, with
  their own depth and a colour that is tone mapped afterwards. The class that
  records into a given pass, `SceneEncoder`, is not exported.
- In a browser it makes a WebGL2 or WebGPU context of its own. Two contexts
  cannot share a pass, a depth buffer or a texture, so there it could not draw
  in vmap's pass even if the class were exported.
- 0.25.1 asks for Flutter 3.47.6. vmap takes 3.47.1.

What was left was a picture of the scene laid over the map, without depth, or
drawing the scene's depth and the map's a second time. So the package has a
small glTF reader and shaders of its own, and does not depend on flutter_scene.
The price is a shorter list of features: no animation, no normal maps, no image
based light. If flutter_scene lets a caller hand it a pass and a context,
its reader and materials could replace these behind the same API.

## How

- **Reading** runs off the UI thread. The transforms of the nodes are baked
  into the vertices and the parts are joined by material.
- **Places** are instances of 128 bytes, written anew when a frame is drawn.
  Those outside the screen or behind the globe are left out. The shaders work
  in the model's own metres, so a float is precise enough anywhere on Earth.
- **Light** is the frame's `sunLight`, `skyLight` and `groundLight`, the same
  that falls on buildings, on a metallic and rough surface (GGX). At night a
  warm street light is added that fades over 8 metres of height.
- **Shadow**: the outline of the model is drawn from the sun at 32 headings into
  one texture, again only when the sun's height changes. A place then draws one
  soft quad on the ground.

## Cost

Measured with a software GPU, 1000 by 640 points, a car of 6 materials and
36 KB, every place moved in every frame. Processor time in the layer, a frame,
median and 90th percentile:

| Places | Linux, OpenGL ES, 25 frames or more | Chrome, wasm, 12 frames |
| --- | --- | --- |
| 1 | 0.01 ms, 0.01 ms | 0.02 ms, 0.03 ms |
| 1,000 | 1.1 ms, 1.9 ms | 1.9 ms, 3.0 ms |

By the code, not counted: 7 draws a frame for this car for any number of
places, 2 MB of texture a model for its shadows, 128 KB a frame for 1,000
places. Time on the GPU of a real device is not measured.

## Checked

- Tests on Flutter 3.47.1 and 3.50.4 on Linux: the reader, where models stand,
  and pictures drawn with Vulkan on a software GPU.
- By eye, on Linux with OpenGL ES and in Chrome with WebGL2: a street by day and
  by night, hills, and the globe. The order of cars and buildings is the same on
  both.

Not checked: phones, macOS, Windows, Safari, Firefox, and models made by many
different tools.
