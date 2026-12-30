#include "sphere.glsl"

uniform FrameInfo {
  mat4 mvp;
  mat4 flat_mvp;
  vec4 fade;
  // x and y the tile's corner and z its width, as fractions of the
  // mercator world; w how far from the flat map to the globe.
  vec4 tile;
  vec4 plane;
  // x how opaque the map is, y and z half a texel, w 1 where a map that is
  // partly flat has its own edge.
  vec4 extra;
}
frame_info;

// A corner of the shared grid, 0 to 1 across the tile; y is -1 at the north
// pole and 2 at the south pole, under a corner of the tile's edge.
in vec2 position;
out vec2 v_uv;
out vec4 v_bounds;
out float v_opacity;

void main() {
  bool north = position.y < -0.5;
  bool south = position.y > 1.5;
  vec2 at = vec2(position.x, clamp(position.y, 0.0, 1.0));
  vec2 mercator = frame_info.tile.xy + at * frame_info.tile.z;
  vec3 pos = sphere_at(mercator);
  if (north) {
    pos = vec3(0.0, 1.0, 0.0);
  }
  if (south) {
    pos = vec3(0.0, -1.0, 0.0);
  }
  vec4 globe = frame_info.mvp * vec4(pos, 1.0);
  // The side of the sphere behind MapLibre's clipping plane lands past the
  // far plane.
  float beyond = 1.0 - (dot(pos, frame_info.plane.xyz) + frame_info.plane.w);
  globe.z = beyond * globe.w;
  float amount = frame_info.tile.w;
  vec4 result = globe;
  if (amount < 0.999) {
    vec4 flat_pos = frame_info.flat_mvp * vec4(at * 4096.0, 0.0, 1.0);
    result.xyw = mix(flat_pos.xyw, globe.xyw, amount);
    result.z = frame_info.extra.w > 0.5
      ? beyond * result.w
      : mix(0.0, globe.z, clamp((amount - 0.2) / 0.8, 0.0, 1.0));
    if (north || south) {
      result = globe;
      result.z = mix(globe.z, 100.0, pow(max((1.0 - amount) / 0.02, 0.0), 8.0));
    }
  }
  gl_Position = result;
  v_uv = frame_info.fade.xy + at * frame_info.fade.zw;
  vec2 texel = frame_info.extra.yz;
  v_bounds = vec4(frame_info.fade.xy + texel, frame_info.fade.xy + frame_info.fade.zw - texel);
  v_opacity = frame_info.extra.x;
}
