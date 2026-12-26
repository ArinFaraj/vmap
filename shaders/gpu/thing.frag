in vec2 v_uv;
in vec4 v_tint;
uniform sampler2D icons;
out vec4 frag_color;

void main() {
  // Four samples in the pixel, as a picture far off is drawn much smaller
  // than it is.
  vec2 dx = dFdx(v_uv) * 0.25;
  vec2 dy = dFdy(v_uv) * 0.25;
  vec4 sum = texture(icons, v_uv + dx * 0.5 + dy * 1.5) +
      texture(icons, v_uv - dx * 1.5 + dy * 0.5) +
      texture(icons, v_uv - dx * 0.5 - dy * 1.5) +
      texture(icons, v_uv + dx * 1.5 - dy * 0.5);
  if (sum.a <= 0.0) {
    discard;
  }
  frag_color = sum * 0.25 * v_tint;
}
