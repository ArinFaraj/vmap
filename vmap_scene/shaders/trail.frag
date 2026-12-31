in vec4 v_color;
in float v_side;

out vec4 frag_color;

void main() {
  // Sharp, and one pixel soft at its edges.
  float edge = clamp((1.0 - abs(v_side)) / max(fwidth(v_side), 0.0001), 0.0, 1.0);
  float alpha = v_color.a * edge;
  frag_color = vec4(v_color.rgb * alpha, alpha);
}
