in vec2 position;
out vec3 v_ground;

// From the screen to the ground: its place in the near light map and one
// over its distance, each times the last.
uniform ScreenInfo {
  vec4 x;
  vec4 y;
  vec4 one;
}
screen_info;

void main() {
  vec3 at = vec3(position, 1.0);
  v_ground = vec3(dot(screen_info.x.xyz, at), dot(screen_info.y.xyz, at), dot(screen_info.one.xyz, at));
  gl_Position = vec4(position, 0.0, 1.0);
}
