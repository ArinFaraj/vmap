in highp vec3 v_place;

// MapLibre's fog.fragment.glsl, over a quad on the screen instead of the
// ground's own mesh.
uniform FogInfo {
  vec4 fog_color;
  vec4 horizon_color;
  vec4 sky_color;
  // The ground blend, the horizon blend, how strong the fog is, and how much
  // of a globe the map is.
  vec4 blend;
  // The rays through the screen, and the globe's middle and radius.
  vec4 ray_x;
  vec4 ray_y;
  vec4 ray_origin;
  vec4 globe;
  // Where the globe's fog starts and ends on the unit sphere's scale, the
  // flat map's horizon in clip space, and how far above it the horizon's
  // colour reaches.
  vec4 range;
}
fog_info;

out vec4 frag_color;

void main() {
  float ground_blend = fog_info.blend.x;
  float horizon_blend = fog_info.blend.y;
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
    highp float globe_depth = (ratio - 1.0) / max(ratio * (1.0 - fog_info.range.x / fog_info.range.y), 1e-12);
    depth = globe > 0.999 ? globe_depth : mix(flat_depth, globe_depth, globe);
  }
  if (depth <= ground_blend) discard;
  float to_horizon = horizon_blend < 1.0 ? smoothstep(horizon_blend, 1.0, depth) : 0.0;
  vec4 color = pow(
    mix(pow(fog_info.fog_color, vec4(2.2)), pow(fog_info.horizon_color, vec4(2.2)), to_horizon),
    vec4(1.0 / 2.2)
  );
  if (globe > 0.0 && globe <= 0.999 && flat_depth >= 1.0) {
    float above = max(v_place.y - fog_info.range.z, 0.0) * (1.0 - globe);
    if (above > 0.0) {
      float reach = fog_info.range.w;
      color = mix(fog_info.sky_color, color, reach > 0.0 ? pow(max(1.0 - above / reach, 0.0), 2.0) : 0.0);
    }
  }
  float amount = clamp((depth - ground_blend) / (1.0 - ground_blend), 0.0, 1.0);
  frag_color = color * amount * amount * fog_info.blend.z;
}
