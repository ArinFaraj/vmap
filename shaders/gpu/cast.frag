in float v_height;
out vec4 frag_color;

// The height in metres: fours of them in red, 64ths of one past those in
// green.
void main() {
  float h = clamp(v_height, 0.0, 1000.0) + 0.002;
  float low = mod(floor(h * 64.0), 256.0);
  float high = floor(h / 4.0);
  frag_color = vec4(high / 255.0, low / 255.0, 0.0, 1.0);
}
