// Where in the photo the ground under this point is, times z. On a wall that
// is a little within the roof's edge.
in vec3 v_foot;
// A point farther in, towards the building's middle.
in vec3 v_within;
// x: how light it is; y: the opacity; z: 1 on a roof.
in vec3 v_tone;
out vec4 frag_color;

// The photo, and a small soft one. Read here and not by the vertex shader:
// Impeller's Vulkan has only this one wait for what was just drawn.
uniform sampler2D photo;
uniform sampler2D soft_photo;

// The soft colour at a [place] times z; past the edge of the photo that of the
// edge, which counts for next to nothing beside another.
vec4 soft_at(vec3 place) {
  vec2 at = place.xy / max(place.z, 1.0e-6);
  vec2 near = clamp(at, 0.002, 0.998);
  return texture(soft_photo, near) * (distance(at, near) > 0.0 ? 0.001 : 1.0);
}

void main() {
  vec4 own = soft_at(v_foot) + soft_at(v_within);
  // Of ground too far below the screen there is no photo: a roof there takes
  // the building's colour, little by little.
  vec2 at = v_foot.xy / max(v_foot.z, 1.0e-6);
  vec4 seen = texture(photo, clamp(at, 0.0, 1.0));
  float has = v_tone.z * smoothstep(0.0, 0.03, 1.0 - at.y) * step(0.02, seen.a);
  vec3 color = mix(own.rgb / max(own.a, 1.0e-5), seen.rgb / max(seen.a, 0.02), has);
  color *= v_tone.x;
  // Nothing of a building shows where no photo has come yet.
  float there = v_tone.y * step(1.0e-5, own.a);
  frag_color = vec4(color * there, there);
}
