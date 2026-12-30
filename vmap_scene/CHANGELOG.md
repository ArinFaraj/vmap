## Unreleased

- `VmapModelLayer` draws a glTF model in any number of places, inside the map's
  own pass: buildings and hills hide it, and it hides what is behind it.
- Models are lit by the map's sun, sky and street light, and throw a shadow.
- Animations of nodes and skins play on each place, with `VmapModelAnimation`.
- Normal maps, glass, shading in the corners, `EXT_mesh_gpu_instancing`,
  `KHR_node_visibility`, morph targets as the file has them mixed, and textures
  repeated in mirror image.
- `VmapModel.tinted` names the materials a tint colours, such as a car's paint
  and not its windows.
- `VmapModelLayer.leftOut` tells what of a file is not drawn.
