uniform FrameInfo {
  // The unit sphere to clip space, and the tile's units and metres above the
  // map's middle to clip space on the flat map.
  mat4 mvp;
  mat4 flat_mvp;
  vec4 fade;
  // x and y the tile's corner and z its width, as fractions of the
  // mercator world; w how far from the flat map to the globe.
  vec4 tile;
  // The camera on the unit sphere's scale, and how far from it the fog starts.
  vec4 camera;
  // x how opaque the picture laid on the ground is, y and z the near and the
  // far plane of the flat map's fog, in camera distances.
  vec4 extra;
}
frame_info;

// As terrain.vert's DemInfo.
uniform DemInfo {
  vec4 place;
  vec4 scale;
  vec4 slot;
}
dem_info;

uniform sampler2D heights;

// A corner of the shared grid, 0 to 1 across the tile; x is 2 more on the
// skirt hanging below an edge, and y is -1 at the north pole and 2 at the
// south pole, under a corner of the tile's edge.
in vec2 position;
out vec2 v_uv;
out vec4 v_slot;
out float v_opacity;
// The fog's depth on the flat map, how many times as far off as where the
// globe's fog starts, and how far up the screen, with w to divide it by.
out highp vec4 v_fog;

const float PI = 3.141592653589793;
const float EARTH_RADIUS = 6371008.8;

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
  bool skirt = position.x > 1.5;
  bool north = position.y < -0.5;
  bool south = position.y > 1.5;
  vec2 at = vec2(skirt ? position.x - 2.0 : position.x, clamp(position.y, 0.0, 1.0));
  float h = -dem_info.scale.z;
  if (!north && !south) {
    h += height_at(dem_info.place.xy + at * dem_info.place.z);
  }
  if (skirt) {
    h -= 0.1 * dem_info.place.z * dem_info.scale.y * max(dem_info.scale.x, 1.0);
  }
  vec2 mercator = frame_info.tile.xy + at * frame_info.tile.z;
  float lng = mercator.x * PI * 2.0 + PI;
  float t = exp(PI - mercator.y * PI * 2.0);
  float t2 = t * t;
  vec3 pos = vec3(sin(lng) * 2.0 * t, t2 - 1.0, cos(lng) * 2.0 * t) / (t2 + 1.0);
  if (north || south) {
    pos = vec3(0.0, north ? 1.0 : -1.0, 0.0);
  }
  pos *= 1.0 + h / EARTH_RADIUS;
  vec4 globe = frame_info.mvp * vec4(pos, 1.0);
  vec4 flat_pos = frame_info.flat_mvp * vec4(at * 4096.0, h, 1.0);
  float amount = frame_info.tile.w;
  vec4 result = amount < 0.999 ? mix(flat_pos, globe, amount) : globe;
  // The poles are no part of the flat map: MapLibre hides them as the globe
  // begins to turn into it.
  if ((north || south) && amount < 0.98) {
    result = vec4(2.0, 2.0, 2.0, 1.0);
  }
  gl_Position = result;
  v_uv = frame_info.fade.xy + at * frame_info.fade.zw;
  v_slot = dem_info.slot;
  v_opacity = frame_info.extra.x;
  float near = frame_info.extra.y;
  float far = frame_info.extra.z;
  float d = max(flat_pos.w, 1e-3);
  v_fog = vec4(
    far * (d - near) / (d * (far - near)),
    distance(pos, frame_info.camera.xyz) / frame_info.camera.w,
    result.yw
  );
}
