in vec2 v_out;
in vec4 v_color;
out vec4 frag_color;

void main() {
  float t = v_out.x / 1.04;
  float left = t < 0.55 ? mix(1.0, 0.42, t / 0.55)
                        : mix(0.42, 0.0, clamp((t - 0.55) / 0.45, 0.0, 1.0));
  float alpha = v_color.a * left;
  frag_color = vec4(v_color.rgb * alpha, alpha);
}
