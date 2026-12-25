uniform FrameInfo {
  mat4 mvp;
  vec4 fade;
  vec4 fog_color;
  vec4 fog_range;
  vec4 fog_horizon;
  // The style's light: xyz the direction it falls from, w its intensity;
  // light_color.rgb its colour.
  vec4 light;
  vec4 light_color;
}
frame_info;

// The ground the tile stands on, laid out as terrain.vert's DemInfo; scale.w
// is how far below the ground a building standing on it starts, as
// MapLibre's basement, so a slope shows no gap under it.
uniform DemInfo {
  vec4 place;
  vec4 scale;
}
dem_info;

uniform sampler2D heights;

// What a tile gives its buildings. shift.z is how much of their height
// they have yet to rise.
//
// On the globe, which a tile width in tile.z marks: the tile's corner and
// width as fractions of the mercator world and in tile.w how far from the
// flat map to the globe; mvp the matrix from the unit sphere to clip space;
// camera.xyz the camera on the unit sphere's scale; shift.xy the layer's
// translate in tile units; light.xyz the light turned to the map's middle
// on the sphere, MapLibre's u_lightpos_globe.
//
// On the flat map, eye.xyz the camera in tile units, z its height above
// the ground, and eye.w how far from it buildings stand: they sink into
// the ground over the last three tenths of that, where the tiles past it
// are too coarse to carry any. Zero lets every building stand.
uniform TileInfo {
  vec4 tile;
  mat4 mvp;
  vec4 camera;
  vec4 shift;
  vec4 light;
  vec4 eye;
}
tile_info;

const float PI = 3.141592653589793;

// Where the tile lies in the near light map: xy its corner and z a tile unit
// in the map's span, from -1 to 1; w metres in a tile unit.
uniform PlaceInfo {
  vec4 place;
}
place_info;

in vec4 words;
in float more;
out vec4 v_color;
// The place in the near light map, the height over the ground in metres and
// the distance from the camera, 1 at the map's middle.
out vec4 v_place;
// Metres along the wall and up it, a number of the building's own and how
// long the wall is, zero where it has no windows.
out vec4 v_wall;
// The way it faces, and how far from its start along the wall.
out vec4 v_normal;

// The two numbers packed in v, the second in units of [unit]. Some phone GPUs
// round the division past a whole number: what is left over then says so.
vec2 halves(float v, float unit) {
  float high = floor(v / unit);
  float low = v - high * unit;
  float carry = step(unit - 0.5, low) - step(low, -0.5);
  return vec2(low - carry * unit, high + carry);
}

// The colour packed in v as red plus 256 green plus 65536 blue.
vec3 unpack_rgb(float v) {
  vec2 blue = halves(v, 65536.0);
  return vec3(halves(blue.x, 256.0), blue.y) / 255.0;
}

float height_at(vec2 p) {
  float size = dem_info.place.w;
  vec2 f = clamp(p - 0.5, vec2(0.0), vec2(size - 1.001));
  vec2 i = floor(f);
  vec2 t = f - i;
  float a = texture(heights, (i + vec2(0.5, 0.5)) / size).r;
  float b = texture(heights, (i + vec2(1.5, 0.5)) / size).r;
  float c = texture(heights, (i + vec2(0.5, 1.5)) / size).r;
  float d = texture(heights, (i + vec2(1.5, 1.5)) / size).r;
  return mix(mix(a, b, t.x), mix(c, d, t.x), t.y) * dem_info.scale.x;
}

void main() {
  vec2 px = halves(abs(words.x), 131072.0);
  vec2 py = halves(abs(words.y), 131072.0);
  vec3 position = vec3(vec2(px.x, py.x) / 8.0 - 8192.0, words.z);
  // How far along the wall this end of it is and how long the wall is, in
  // metres: far from any end where it has none to keep windows from.
  vec2 along = vec2(5e3, 1e4);
  if (words.z < 0.0) {
    vec2 high = halves(-words.z * 8.0, 16384.0);
    vec2 end = halves(high.y, 2.0);
    position.z = high.x / 8.0;
    along = vec2(end.x * end.y, end.y) / 2.0;
  }
  vec2 rest = halves(more, 4194304.0);
  // The lowest three bits of each are the number the windows are drawn by.
  vec2 cells = floor(halves(rest.x, 2048.0) + 0.5);
  vec2 eighths = floor((cells + 0.5) / 8.0);
  vec2 number = cells - eighths * 8.0;
  vec2 middle = (eighths * 8.0 - 512.0) * 4.0;
  float turn = py.y + rest.y * 128.0 + (words.y < 0.0 ? 512.0 : 0.0);
  bool roof = turn < 0.5;
  float angle = (turn - 1.0) / 1020.0 * 2.0 * PI;
  vec3 normal = roof ? vec3(0.0, 0.0, 1.0) : vec3(cos(angle), sin(angle), 0.0);
  float ground = -dem_info.scale.z;
  if (dem_info.scale.x != 0.0) {
    ground += height_at(dem_info.place.xy + middle / 4096.0 * dem_info.place.z);
  }
  if (position.z < 0.01) {
    ground -= dem_info.scale.w;
  }
  float risen = 1.0 - tile_info.shift.z;
  if (tile_info.eye.w > 0.0) {
    float away = length(vec3(middle - tile_info.eye.xy, tile_info.eye.z));
    risen *= smoothstep(0.0, 1.0,
        (tile_info.eye.w - away) / (tile_info.eye.w * 0.3));
  }
  float h = position.z * risen + ground;
  gl_Position = frame_info.mvp * vec4(position.xy, h, 1.0);
  v_color = vec4(unpack_rgb(max(words.w, 0.0)), frame_info.fade.x);
  v_place = vec4(place_info.place.xy + position.xy * place_info.place.z,
      position.z, gl_Position.w);
  float seed = (number.x + number.y * 8.0) * 4.0;
  v_wall = vec4(dot(position.xy - middle, vec2(-sin(angle), cos(angle))) * place_info.place.w,
      position.z, seed, words.x < 0.0 ? 0.0 : along.y);
  v_normal = vec4(normal, along.x);
  if (risen <= 0.0) {
    gl_Position = vec4(2.0, 2.0, 2.0, 1.0);
  }
}
