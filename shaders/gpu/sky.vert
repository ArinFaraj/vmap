// The whole screen.
uniform SkyPlace {
  // x: how deep in the depth buffer. y: 1 to draw only what is above the
  // ground's edge.
  vec4 place;
}
sky_place;

in vec2 position;
out vec2 v_uv;
out float v_above;

void main() {
  v_uv = vec2(position.x * 0.5 + 0.5, 0.5 - position.y * 0.5);
  v_above = sky_place.place.y;
  gl_Position = vec4(position, sky_place.place.x, 1.0);
}
