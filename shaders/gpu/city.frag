in vec4 v_color;
in vec4 v_place;
in vec3 v_wall;
in vec3 v_facing;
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

float hash(vec3 p) {
  p = fract(p * vec3(0.1031, 0.1030, 0.0973));
  p += dot(p, p.yzx + 33.33);
  return fract((p.x + p.y) * p.z);
}

void main() {
  bool roof = dot(v_facing.xy, v_facing.xy) < 0.25;
  vec3 n = roof ? vec3(0.0, 0.0, 1.0) : normalize(vec3(v_facing.xy, 0.0));
  vec3 albedo = pow(v_color.rgb, vec3(2.2));
  float z = v_place.z;
  float facing = max(dot(n, look_info.sun.xyz), 0.0);
  float open = 1.0, shade = 0.0;
  float strength = look_info.sky_color.a;
  if (look_info.shade_color.a > 0.0) {
    if (facing > 0.0) {
      shade = shadow_at(v_place.xy + n.xy * 0.8 * look_info.sun_color.w, z,
          roof ? 0.6 : 0.9);
    }
    if (roof) {
      open = soft_at(v_place.xy, 0.0).r;
    } else {
      vec4 s = soft_at(v_place.xy + n.xy * 3.0 * look_info.sun_color.w, 0.0);
      float o = z < 12.0 ? mix(s.g, s.b, z / 12.0)
          : z < 40.0 ? mix(s.b, s.a, (z - 12.0) / 28.0)
          : mix(s.a, 1.0, clamp((z - 40.0) / 120.0, 0.0, 1.0));
      open = clamp(o * 1.5, 0.0, 1.0);
    }
  }
  open = mix(1.0, open, min(strength * 1.6, 1.0));
  vec3 ambient = mix(look_info.bounce_color.rgb, look_info.sky_color.rgb, n.z * 0.5 + 0.5) * open;
  vec3 light = ambient + look_info.sun_color.rgb * facing * (1.0 - shade * min(look_info.sun.w * 2.2, 1.0));
  vec3 lit = albedo * light;
  if (!roof) {
    float seed = floor(v_wall.y + 0.5);
    float width = mix(2.9, 4.6, hash(vec3(seed, 11.0, 2.0)));
    vec2 cell = vec2(v_wall.x / width, z / 3.3);
    vec2 wide = fwidth(cell);
    float blur = max(wide.x, wide.y);
    float sharp = 1.0 - smoothstep(0.25, 0.7, blur);
    vec2 id = floor(cell), at = cell - id;
    vec2 soft = max(wide, vec2(0.04));
    vec2 pane = smoothstep(vec2(0.20, 0.24) - soft, vec2(0.20, 0.24) + soft, at) *
        (1.0 - smoothstep(vec2(0.80, 0.80) - soft, vec2(0.80, 0.80) + soft, at));
    // A window the wall's end leaves less than half of would be a line that
    // comes and goes from afar.
    vec2 ends = vec2(v_facing.z, v_facing.z - v_wall.z) / width - at.x;
    float seen = min(0.8, -ends.y) - max(0.2, -ends.x);
    float glass = pane.x * pane.y * step(0.3, seen);
    float top = step(0.1, v_wall.z);
    // Some buildings are dark and few are busy, and rooms next to each
    // other, one to three windows wide, are lit together.
    float busy = hash(vec3(seed, 7.0, 3.0));
    float share = look_info.window.a * 3.0 * busy * busy;
    float row = hash(vec3(id.y + 40.0, seed, 9.0));
    float room = floor(id.x / (1.0 + floor(row * 3.0)) + row * 7.0);
    float roll = hash(vec3(room + 200.0, id.y + 200.0, seed)) * (0.5 + row);
    float on = step(roll, share);
    float warm = hash(vec3(id.yx + 90.0, seed + 5.0));
    if (look_info.window.a > 0.0) {
      vec3 tone = mix(look_info.window.rgb, vec3(0.75, 0.85, 1.0), step(0.93, warm));
      float bright = mix(0.36 * share * 0.6, glass * on * (0.2 + 0.7 * warm * warm), sharp) * top;
      lit += tone * bright * 1.1;
      // Street light on the lowest floors.
      lit += look_info.window.rgb * vec3(0.95, 0.68, 0.42) * albedo * mix(0.025, 0.07, busy) * exp(-z / 8.0);
    } else {
      lit *= mix(vec3(1.0), vec3(0.80, 0.87, 0.95), mix(0.36, glass, sharp) * top * 0.6);
    }
  }
  vec3 color = pow(clamp(lit, 0.0, 1.0), vec3(1.0 / 2.2));
  float haze = haze_at(v_place.w, z);
  color = mix(color, look_info.haze_color.rgb, haze);
  frag_color = vec4(color, 1.0) * v_color.a;
}
