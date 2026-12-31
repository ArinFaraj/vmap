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
The price is a shorter list of features: no blending of animations, no image
based light, no clear coat. If flutter_scene lets a caller hand it a pass and a context,
its reader and materials could replace these behind the same API.

## How

- **Reading** runs off the UI thread. The transforms of the nodes are baked
  into the vertices and the parts are joined by material.
- **Poses** are worked out as the file is read: every bone's matrix for each step
  of each animation, in one float texture that the vertex shader reads. A frame
  then only says which step a place is in, 16 bytes, so a thousand models can
  each be in a pose of their own in one draw. A step is a thirtieth of a second,
  or less where a bone turns more than 20 degrees in one. Models over 24 pixels
  mix two steps. A file's animations take 16 MB at most; longer ones get fewer
  steps.
- **Bones** are the joints of skins, and each node with a mesh that an animation
  moves. A model without animations has none of this: its corners, shaders and
  uniforms are the plain ones.
- **Normal maps** have a fragment shader of their own, so that materials without
  one do not pay. The way the texture runs is found from the pixels next to each
  other, which needs no tangents and is right where a texture is mirrored.
- **Places** are instances of 128 bytes, written anew when a frame is drawn.
  Those outside the screen or behind the globe are left out. The shaders work
  in the model's own metres, so a float is precise enough anywhere on Earth.
- **Light** is the frame's `sunLight`, `skyLight` and `groundLight`, the same
  that falls on buildings, on a metallic and rough surface (GGX). At night a
  warm street light is added that fades over 8 metres of height.
- **Shadow**: the outline of the model is drawn from the sun at 32 headings into
  one texture, again only when the sun's height changes. A place then draws one
  soft quad on the ground. Models that play an animation, 32 of them and no more
  than 400,000 corners in all, get a picture of their own pose each frame.
- **Trails** are one strip of triangles for all of them, worked out anew on the
  processor in every frame that is drawn, in metres around the first point.
  Two corners on one spot carry the strip from one trail to the next. They test
  the depth and do not write it, 3 cm over the ground, so that models and their
  shadows lie over them.

## Cost

Measured with a software GPU, 1000 by 640 points, every place given anew in
every frame, all of them in view. Processor time in the layer, a frame, median;
27 to 40 frames on Linux, 10 to 26 in Chrome:

| 1,000 places | Linux, OpenGL ES | Chrome, wasm |
| --- | --- | --- |
| a car that plays nothing, 6 materials | 0.6 to 0.7 ms | 1.1 to 1.4 ms |
| the same before animations were added | 1.1 to 1.4 ms | 1.8 to 2.1 ms |
| the car, its wheels turning | 1.0 ms | 1.9 to 2.1 ms |
| a van, its wheels turning | 1.0 ms | 1.9 to 2.0 ms |
| a walker with a skin of 19 joints | 1.2 ms | 1.9 to 2.4 ms |

A map where nothing plays in view, or everything is held, drew no frame in the
time watched, on both.

By the code, not counted: a draw for each material and one for the shadows for
any number of places, and one more pass a frame for the shadows of poses; 2 MB
of texture a model for its shadows, twice that once one plays; 16 bytes more a
corner for a model that moves. Time on the GPU of a real device is not measured.
A corner on four bones reads 12 texels, or 24 when two steps are mixed, so a
crowd of detailed people is work for a phone: judge it on one.

## Checked

- Khronos' glTF sample models, one file each of all 157, drawn with Vulkan on a
  software GPU and compared by eye with the pictures beside them. All are drawn.
  Before this step 8 were refused, and glass, corner shading, repeated parts and
  the morph targets of others were wrong or missing without a word. The files
  are not in the repository, as their licences differ. To run it again:

  ```bash
  SAMPLES=<folder> PICTURES=<folder> flutter test --enable-impeller \
    --enable-flutter-gpu --tags gpu test/samples_gpu_test.dart
  ```

- Files that require Draco, meshopt or KTX2 are refused by name.
- Tests on Flutter 3.50.4 on Linux: the reader, animations, where models stand,
  and pictures.
- By eye, on Linux with OpenGL ES and in Chrome with WebGL2: a street by day and
  by night with skinned, turning and still models. The pictures match but for
  the edges.

Known to differ from the reference: textures are mixed between pixels before
they are made linear, and a colour profile inside a picture is applied.

Not checked: phones, Windows, Safari and Firefox.
