// The buildings as the light map holds them: sheared along the sun onto the
// ground, or straight down with no shear, the highest nearest.
uniform CastInfo {
  // xy the tile's corner and z the size of a tile unit in the map's span,
  // from -1 to 1; w a metre in the same.
  vec4 place;
  // xy how far across the ground the shadow of a metre reaches, in metres; z
  // 1 for a tile whose buildings still rise.
  vec4 sun;
}
cast_info;

in vec4 words;
out vec2 v_height;

float low_half(float v) {
  float high = floor(v / 131072.0);
  float low = v - high * 131072.0;
  float carry = step(131071.5, low) - step(low, -0.5);
  return low - carry * 131072.0;
}

void main() {
  vec2 at = vec2(low_half(abs(words.x)), low_half(abs(words.y))) / 8.0 - 8192.0;
  // As city.vert: a negative one holds the wall's length too.
  float z = -words.z;
  float height = z - floor(z / 2048.0) * 2048.0;
  height += (step(height, -0.1) - step(2047.9, height)) * 2048.0;
  float h = clamp(z > 0.0 ? height : words.z, 0.0, 1000.0);
  vec2 p = cast_info.place.xy + at * cast_info.place.z -
      cast_info.sun.xy * h * cast_info.place.w;
  v_height = vec2(h, cast_info.sun.z);
  gl_Position = vec4(p.x, -p.y, 1.0 - h / 1024.0, 1.0);
}
