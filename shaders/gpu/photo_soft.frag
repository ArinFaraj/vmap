in vec2 v_uv;

// The photo of the ground, eight times as large each way.
uniform sampler2D photo;
out vec4 frag_color;

// The middle colour of what a pixel covers, and half of its neighbours: what
// a wall has, on which the roof's own pattern would run down in stripes.
void main() {
  vec2 pixel = vec2(dFdx(v_uv.x), dFdy(v_uv.y));
  vec4 sum = vec4(0.0);
  for (int y = 0; y < 4; y++) {
    for (int x = 0; x < 4; x++) {
      sum += texture(photo, v_uv + pixel * (vec2(float(x), float(y)) - 1.5) * 0.5);
    }
  }
  frag_color = sum / 16.0;
}
