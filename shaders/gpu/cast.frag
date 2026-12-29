in vec2 v_height;
out vec4 frag_color;

// The height in 32nds of a metre: 256 of them in red, the rest in green. The
// highest bit of red is 1 for a building still rising.
void main() {
  float h = clamp(v_height.x, 0.0, 1000.0) + 0.002;
  float all = floor(h * 32.0);
  float high = floor((all + 0.5) / 256.0);
  float rising = step(0.5, v_height.y) * 128.0;
  frag_color = vec4((high + rising) / 255.0, (all - high * 256.0) / 255.0, 0.0, 1.0);
}
