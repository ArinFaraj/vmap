in vec3 v_ground;
uniform LookInfo {
  // The sun: the way to it, and how dark its shadows are.
  vec4 sun;
  // Its colour, and a metre in the near light map's span.
  vec4 sun_color;
  // Light from the sky and off the ground; w how strong wall and ground
  // occlusion are,
  // and how much of the ground's shade still waits for buildings that rise.
  vec4 sky_color;
  vec4 bounce_color;
  // The haze: its colour and strength, then where it starts and is whole, in
  // camera distances, how fast it thins with height, and how far off the last
  // buildings stand, zero where all do.
  vec4 haze_color;
  vec4 haze;
  // From the near light map's place to the far one's: scale, move; w the
  // width of the light map in texels.
  vec4 far_map;
  // Lit windows: colour, share lit.
  vec4 window;
  // The ground's shadow: colour, and 1 where there are light maps.
  vec4 shade_color;
}
look_info;

uniform sampler2D cast_map;
uniform sampler2D soft_map;

float map_height(vec2 texel) {
  vec2 size = look_info.far_map.w * vec2(1.0, 0.5);
  vec2 v = floor(texture(cast_map, (texel + 0.5) / size).rg * 255.0 + 0.5);
  return (v.r - step(127.5, v.r) * 128.0) * 8.0 + v.g / 32.0;
}

// How near place p is to the edge of a light map, 1 inside.
float inside(vec2 p) {
  vec2 e = abs(p);
  return 1.0 - smoothstep(0.86, 0.97, max(e.x, e.y));
}

// Corner of the quarter of the soft map that holds [far], and with [low] its
// lower one.
vec2 quarter(vec2 p, float far, float low) {
  return (vec2(far, low) + clamp(p * 0.5 + 0.5, 0.002, 0.998)) * 0.5;
}

vec4 soft_at(vec2 p, float low) {
  float near = inside(p);
  vec2 q = p * look_info.far_map.x + look_info.far_map.yz;
  vec4 none = low > 0.5 ? vec4(0.0) : vec4(1.0);
  vec4 a = near > 0.0 ? texture(soft_map, quarter(p, 0.0, low)) : none;
  if (near >= 1.0) return a;
  vec4 b = mix(none, texture(soft_map, quarter(q, 1.0, low)), inside(q));
  return mix(b, a, near);
}

float shadow_in(vec2 p, float far, float z) {
  float width = look_info.far_map.w;
  vec2 at = quarter(p, far, 0.0) * width - 0.5;
  vec2 i = floor(at), f = at - i;
  float sum = 0.0;
  for (int y = -1; y <= 2; y++) {
    float wy = y == -1 ? 1.0 - f.y : y == 2 ? f.y : 1.0;
    for (int x = -1; x <= 2; x++) {
      float wx = x == -1 ? 1.0 - f.x : x == 2 ? f.x : 1.0;
      sum += wx * wy * step(z, map_height(i + vec2(float(x), float(y))));
    }
  }
  return sum / 9.0;
}

// How much of the sun a point at [p] and [z] metres up is kept from.
float shadow_at(vec2 p, float z, float slack) {
  vec2 s = p - look_info.sun.xy / look_info.sun.z * z * look_info.sun_color.w;
  float near = inside(s);
  float a = near > 0.0 ? shadow_in(s, 0.0, z + slack) : 0.0;
  if (near >= 1.0) return a;
  vec2 q = s * look_info.far_map.x + look_info.far_map.yz;
  float reach = inside(q);
  float b = reach > 0.0 ? shadow_in(q, 1.0, z + slack * 2.5) * reach : 0.0;
  return mix(b, a, near);
}

// How much haze lies before a point [d] camera distances off, [z] metres up.
float haze_at(float d, float z) {
  float t = clamp((d - look_info.haze.x) / (look_info.haze.y - look_info.haze.x), 0.0, 1.0);
  return t * t * (3.0 - 2.0 * t) * look_info.haze_color.a * exp(-max(z, 0.0) * look_info.haze.z);
}
out vec4 frag_color;

// The light and the haze on flat ground, laid over all of it at once.
void main() {
  if (v_ground.z <= 0.0) {
    frag_color = vec4(look_info.haze_color.rgb, 1.0) * look_info.haze_color.a;
    return;
  }
  vec2 p = v_ground.xy / v_ground.z;
  float d = 1.0 / v_ground.z;
  float dark = 0.0;
  if (look_info.shade_color.a > 0.0) {
    vec4 low = soft_at(p, 1.0);
    float rising = look_info.bounce_color.a;
    float shade = mix(low.r, low.g, rising) * look_info.sun.w;
    float open = soft_at(p, 0.0).g;
    float closed = (1.0 - open) * (1.0 - low.b * rising) * look_info.sky_color.a;
    dark = 1.0 - (1.0 - shade) * (1.0 - closed);
    float last = look_info.haze.w;
    if (last > 0.0) dark *= 1.0 - smoothstep(last * 0.7, last, d);
  }
  float haze = haze_at(d, 0.0);
  vec3 color = look_info.shade_color.rgb * dark * (1.0 - haze) + look_info.haze_color.rgb * haze;
  frag_color = vec4(color, 1.0 - (1.0 - dark) * (1.0 - haze));
}
