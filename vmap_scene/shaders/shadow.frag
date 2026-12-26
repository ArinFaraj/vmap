in vec4 v_at;
in float v_next;

uniform ShadeInfo {
  // Not multiplied by its strength, which is w.
  vec4 color;
}
shade_info;

uniform sampler2D fallen;

out vec4 frag_color;

void main() {
  float covered = mix(texture(fallen, v_at.xy).r, texture(fallen, v_at.zw).r, v_next);
  frag_color = vec4(shade_info.color.rgb, 1.0) * covered * shade_info.color.a;
}
