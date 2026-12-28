#include "fog_colour.glsl"

in vec2 v_uv;
in vec4 v_slot;
in float v_opacity;
in highp vec4 v_fog;

uniform sampler2D drape;
out vec4 frag_color;

void main() {
  vec4 color = texture(drape, clamp(v_uv, v_slot.xy, v_slot.zw));
  if (fog_info.blend.z > 0.0) {
    highp float depth = mix(v_fog.x, globe_fog_depth(v_fog.y), fog_info.blend.w);
    if (depth > fog_info.blend.x) {
      vec4 fog = fog_at(depth, v_fog.x, v_fog.z / v_fog.w);
      if (fog_info.ray_origin.w > 0.5) {
        vec3 lit = pow(fog.rgb / max(fog.a, 1e-6), vec3(2.2));
        color.rgb = pow(mix(pow(color.rgb, vec3(2.2)), lit * color.a, fog.a), vec3(1.0 / 2.2));
      } else {
        color = fog + color * (1.0 - fog.a);
      }
    }
  }
  frag_color = color * v_opacity;
}
