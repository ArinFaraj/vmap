// MapLibre's fog.fragment.glsl, for the ground's own mesh and for a quad on
// the screen.
uniform FogInfo {
  vec4 fog_color;
  vec4 horizon_color;
  vec4 sky_color;
  // The ground blend, the horizon blend, how strong the fog is, and how much
  // of a globe the map is.
  vec4 blend;
  // The rays through the screen, and the globe's middle and radius. ray_origin.w
  // is 1 for haze, which is mixed in linear light.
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

// The fog's depth on the globe for a point [ratio] times as far off as where
// it starts.
highp float globe_fog_depth(highp float ratio) {
  return (ratio - 1.0) / max(ratio * (1.0 - fog_info.range.x / fog_info.range.y), 1e-12);
}

// The fog over ground at [depth], [flat_depth] on the flat map, [y] up the
// screen in clip space: its colour, and how much of it as alpha.
vec4 fog_at(highp float depth, highp float flat_depth, highp float y) {
  float ground_blend = fog_info.blend.x;
  float horizon_blend = fog_info.blend.y;
  float globe = fog_info.blend.w;
  float to_horizon = horizon_blend < 1.0 ? smoothstep(horizon_blend, 1.0, depth) : 0.0;
  vec4 color = pow(
    mix(pow(fog_info.fog_color, vec4(2.2)), pow(fog_info.horizon_color, vec4(2.2)), to_horizon),
    vec4(1.0 / 2.2)
  );
  if (globe > 0.0 && globe <= 0.999 && flat_depth >= 1.0) {
    float above = max(y - fog_info.range.z, 0.0) * (1.0 - globe);
    if (above > 0.0) {
      float reach = fog_info.range.w;
      color = mix(fog_info.sky_color, color, reach > 0.0 ? pow(max(1.0 - above / reach, 0.0), 2.0) : 0.0);
    }
  }
  float amount = clamp((depth - ground_blend) / (1.0 - ground_blend), 0.0, 1.0);
  return color * amount * amount * fog_info.blend.z;
}
