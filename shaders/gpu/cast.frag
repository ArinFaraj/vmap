in vec2 v_height;
out vec4 frag_color;

// The height in metres: fours of them in red, 64ths of one past those in
// green; blue is 1 for a building still rising.
void main() {
  float h = clamp(v_height.x, 0.0, 1000.0) + 0.002;
  float all = floor(h * 64.0);
  float high = floor((all + 0.5) / 256.0);
  frag_color = vec4(high / 255.0, (all - high * 256.0) / 255.0, v_height.y, 1.0);
}
