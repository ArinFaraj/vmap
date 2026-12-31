in vec3 at;
in vec4 color;

uniform TrailInfo {
  // From metres round the place the points are counted from, to the screen.
  mat4 clip;
}
trail_info;

out vec4 v_color;
out float v_side;

void main() {
  v_color = color;
  v_side = at.z;
  gl_Position = trail_info.clip * vec4(at.xy, 0.0, 1.0);
}
