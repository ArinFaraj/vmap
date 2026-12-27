#include "fog_colour.glsl"

in highp vec3 v_place;

out vec4 frag_color;

void main() {
  float globe = fog_info.blend.w;
  highp float flat_depth = v_place.z;
  highp float depth = flat_depth;
  if (globe > 0.0) {
    highp vec3 ray = normalize(
      fog_info.ray_x.xyz * v_place.x + fog_info.ray_y.xyz * v_place.y + fog_info.ray_origin.xyz
    );
    highp vec3 middle = fog_info.globe.xyz / fog_info.globe.w;
    highp float along = dot(ray, middle);
    highp vec3 aside = middle - ray * along;
    highp float inside = 1.0 - dot(aside, aside);
    if (inside < 0.0 && (globe > 0.999 || flat_depth >= 1.0)) discard;
    highp float ratio = (along - sqrt(max(inside, 0.0))) / fog_info.range.x;
    highp float globe_depth = globe_fog_depth(ratio);
    depth = globe > 0.999 ? globe_depth : mix(flat_depth, globe_depth, globe);
  }
  if (depth <= fog_info.blend.x) discard;
  frag_color = fog_at(depth, flat_depth, v_place.y);
}
