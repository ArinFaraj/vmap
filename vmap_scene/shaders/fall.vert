#ifdef MOVING
#include "pose.glsl"
#endif

in vec3 position;
// How far the shadow of a metre of height reaches, to the left and ahead;
// then the middle of this picture among the others and the size of a metre.
in vec2 reach;
in vec4 place;

uniform FallInfo {
  // The middle of the model's ball.
  vec4 middle;
}
fall_info;

// The model laid flat along one of the ways the sun can come from.
void main() {
#ifdef MOVING
  vec4 x, y, z;
  pose_of(x, y, z);
  vec3 p = posed(position, x, y, z) - fall_info.middle.xyz;
#else
  vec3 p = position - fall_info.middle.xyz;
#endif
  vec2 at = p.xz - reach * p.y;
  gl_Position = vec4(place.xy + at * place.zw, 0.5, 1.0);
}
