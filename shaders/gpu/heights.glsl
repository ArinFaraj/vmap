// The ground's height in metres at [p] pixels from the corner of the heights
// dem_info.place lies in, blended from the four nearest and exaggerated.
// Below zero, place.w says that the heights the tile takes the place of lie
// to the right of its own, and its fraction how much of them still shows.
float height_near(vec2 at, float size) {
  vec2 uv = at / size;
  if (dem_info.place.w >= 0.0) return texture(heights, uv).r;
  uv.x *= 0.5;
  return mix(texture(heights, uv).r, texture(heights, uv + vec2(0.5, 0.0)).r, fract(-dem_info.place.w));
}

float height_at(vec2 p) {
  if (dem_info.scale.x == 0.0) return 0.0;
  float size = floor(abs(dem_info.place.w));
  vec2 f = clamp(p - 0.5, vec2(0.0), vec2(size - 1.001));
  vec2 i = floor(f);
  vec2 t = f - i;
  float a = height_near(i + vec2(0.5, 0.5), size);
  float b = height_near(i + vec2(1.5, 0.5), size);
  float c = height_near(i + vec2(0.5, 1.5), size);
  float d = height_near(i + vec2(1.5, 1.5), size);
  return mix(mix(a, b, t.x), mix(c, d, t.x), t.y) * dem_info.scale.x;
}
