in vec2 v_uv;

// x: 0 for how open the sky is, 1 for the ground's shadow, 2 for that where
// some buildings still rise. y the texels of
// a metre in the light map, z the light map's width in texels, w how wide a
// shadow's edge grows with a metre of height.
// part: the quarter of the light map read, its corner and size.
uniform SoftenInfo {
  vec4 info;
  vec4 part;
}
soften_info;

uniform sampler2D cast_map;
out vec4 frag_color;

// The height there, and 1 where it is of a building still rising.
vec2 cast_at(vec2 uv, vec2 lo) {
  vec2 size = soften_info.part.zw;
  vec2 c = clamp(uv, vec2(0.001), vec2(0.999));
  vec3 v = floor(texture(cast_map, lo + c * size).rgb * 255.0 + 0.5);
  return vec2(v.r * 4.0 + mod(v.g, 256.0) / 64.0, step(127.0, v.b));
}

float height_at(vec2 uv) {
  return cast_at(uv, soften_info.part.xy).x;
}

float open_to(float dh, float d) {
  dh = max(dh, 0.0);
  return dh * dh / (dh * dh + d * d);
}

// Of what closes the sky over the ground, the share of buildings still rising.
float rising_share(float metre) {
  vec2 closed = vec2(0.0);
  for (int i = 0; i < 12; i++) {
    float a = (float(i) + 0.5) * 0.52359878;
    vec2 way = vec2(cos(a), sin(a)) * metre;
    vec2 most = vec2(0.0);
    float d = 1.5;
    for (int j = 0; j < 6; j++) {
      vec2 at = cast_at(v_uv + way * d, soften_info.part.xy + vec2(0.0, 0.5));
      float by = open_to(at.x, d);
      if (by > most.x) most = vec2(by, by * at.y);
      d *= 1.95;
    }
    closed += most;
  }
  return closed.x > 0.0 ? closed.y / closed.x : 0.0;
}

void main() {
  float quarter = soften_info.info.z * 0.5;
  float metre = soften_info.info.y / quarter;
  if (soften_info.info.x > 0.5) {
    float reach = 0.0, found = 0.0;
    for (int i = 0; i < 12; i++) {
      float k = float(i) + 0.5;
      float a = k * 2.39996323;
      float h = height_at(v_uv + vec2(cos(a), sin(a)) * sqrt(k / 12.0) * 7.0 * metre);
      if (h > 0.4) {
        reach += h;
        found += 1.0;
      }
    }
    float soft = found > 0.0 ? reach / found * soften_info.info.w : 0.0;
    float r = max(soft * metre, 1.7 / quarter);
    vec2 shade = vec2(0.0);
    for (int i = 0; i < 28; i++) {
      float k = float(i) + 0.5;
      float a = k * 2.39996323;
      vec2 at = cast_at(v_uv + vec2(cos(a), sin(a)) * sqrt(k / 28.0) * r, soften_info.part.xy);
      shade += step(0.4, at.x) * vec2(1.0, 1.0 - at.y);
    }
    // The shadow of all buildings, and of those that stand.
    float share = soften_info.info.x > 1.5 ? rising_share(metre) : 0.0;
    frag_color = vec4(shade / 28.0, share, 1.0);
    return;
  }
  // A roof's own height a little past its edge, so what is read there is the
  // roof's and not the street's.
  float own = 0.0;
  for (int i = 0; i < 8; i++) {
    float a = float(i) * 0.78539816;
    own = max(own, height_at(v_uv + vec2(cos(a), sin(a)) * 2.5 / quarter));
  }
  own = max(own, height_at(v_uv));
  vec4 closed = vec4(0.0);
  for (int i = 0; i < 12; i++) {
    float a = (float(i) + 0.5) * 0.52359878;
    vec2 way = vec2(cos(a), sin(a)) * metre;
    vec4 most = vec4(0.0);
    float d = 1.5;
    for (int j = 0; j < 6; j++) {
      float h = height_at(v_uv + way * d);
      most = max(most, vec4(
        open_to(h - own - 0.3, d), open_to(h, d),
        open_to(h - 12.0, d), open_to(h - 40.0, d)));
      d *= 1.95;
    }
    closed += most;
  }
  frag_color = 1.0 - closed / 12.0;
}
