// What the shaders of routes and moving things share: a frame's view, and
// where a place of the world lands in it.
uniform MoveFrame {
  // World pixels about the view's centre, heights in metres, to clip space.
  mat4 clip;
  // The unit sphere to clip space, and MapLibre's clipping plane.
  mat4 globe;
  vec4 globe_plane;
  // The centre as places are packed: its cell, and how far it is into it.
  vec4 centre;
  // x: the pixels a cell is wide; y: how far from the flat map to the globe;
  // z: the cosine of the centre's latitude; w: the pixels at the centre a
  // pixel drawn covers.
  vec4 world;
  // x, y: a screen pixel in clip space; z: the time in seconds; w: 1 over
  // raised ground.
  vec4 screen;
  // The layer's own, as its shader names them.
  vec4 own[6];
}
move_frame;

const float PI = 3.141592653589793;
// The cells across the world, as Places in lib/src/moving/places.dart.
const float CELLS = 2048.0;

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

// A packed place in world pixels from the view's centre: the cells are
// subtracted apart from the rest, so nothing is lost at any zoom.
vec2 from_centre(vec3 place) {
  vec2 cell = halves(place.z, 8192.0);
  return ((cell - move_frame.centre.xy) + (place.xy - move_frame.centre.zw)) * move_frame.world.x;
}

// The world pixels about the centre at p as a point of the unit sphere, as
// MapLibre's projectToSphere.
vec3 to_sphere(vec2 p) {
  vec2 m = (vec2(move_frame.centre.x - CELLS, move_frame.centre.y) + move_frame.centre.zw + p / move_frame.world.x) / CELLS;
  float lng = m.x * PI * 2.0 + PI;
  float t = exp(PI - m.y * PI * 2.0);
  float d = t * t + 1.0;
  float c = 2.0 * t / d;
  return vec3(sin(lng) * c, (t * t - 1.0) / d, cos(lng) * c);
}

// How much wider than on the flat map a pixel's width is drawn at p, so that
// it keeps its size on the sphere.
float grown(vec2 p) {
  if (move_frame.world.y <= 0.0) {
    return 1.0;
  }
  float y = (move_frame.centre.y + move_frame.centre.w + p.y / move_frame.world.x) / CELLS;
  float t = exp(PI - y * PI * 2.0);
  return mix(1.0, move_frame.world.z * (t * t + 1.0) / (2.0 * t), move_frame.world.y);
}

// Where p, [lift] metres up, lands in clip space, as map.vert has it.
vec4 project(vec2 p, float lift) {
  vec4 flat_pos = move_frame.clip * vec4(p, lift, 1.0);
  float amount = move_frame.world.y;
  if (amount <= 0.0) {
    return flat_pos;
  }
  vec3 s = to_sphere(p);
  vec4 globe = move_frame.globe * vec4(s * (1.0 + lift / 6371008.8), 1.0);
  float deep = globe.z;
  globe.z = (1.0 - (dot(s, move_frame.globe_plane.xyz) + move_frame.globe_plane.w)) * globe.w;
  if (move_frame.screen.w > 0.5) {
    // Over hills the depth buffer holds the globe itself.
    globe.z = deep;
    return amount >= 0.999 ? globe : mix(flat_pos, globe, amount);
  }
  if (amount >= 0.999) {
    return globe;
  }
  vec4 result = globe;
  result.xyw = mix(flat_pos.xyw, globe.xyw, amount);
  result.z = mix(0.0, globe.z, clamp((amount - 0.2) / 0.8, 0.0, 1.0));
  return result;
}
