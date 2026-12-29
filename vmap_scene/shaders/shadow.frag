in vec4 v_at;
in float v_next;
#ifdef MOVING
in float v_own;
#endif

uniform ShadeInfo {
  // Not multiplied by its strength, which is w.
  vec4 color;
}
shade_info;

uniform sampler2D fallen;
#ifdef MOVING
uniform sampler2D own_fallen;
#endif

out vec4 frag_color;

void main() {
  float covered = mix(texture(fallen, v_at.xy).r, texture(fallen, v_at.zw).r, v_next);
#ifdef MOVING
  covered = mix(covered, texture(own_fallen, v_at.xy).r, step(0.5, v_own));
#endif
  frag_color = vec4(shade_info.color.rgb, 1.0) * covered * shade_info.color.a;
}
