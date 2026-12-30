#include "sphere.glsl"

uniform FrameInfo {
  mat4 mvp;
  vec4 fade;
  vec4 fog_color;
  vec4 fog_range;
  // On the globe, which a tile width in globe_tile.z marks: the tile's
  // corner and width as fractions of the mercator world and how far from
  // the flat map to the globe; MapLibre's clipping plane; the matrix from
  // the unit sphere to clip space; and the cosine of the centre's latitude,
  // with y 1 where hills are in the depth buffer and z 1 where a map that is
  // partly flat has its own edge.
  vec4 globe_tile;
  vec4 globe_plane;
  mat4 globe_mvp;
  vec4 globe_centre;
  // The tile's corner in world pixels at the whole zoom, as MapLibre's
  // u_pixel_coord: x and y over 65536, then x and y less those.
  vec4 pattern_corner;
  // x 1 while fills' outlines are drawn, as lines through their vertices,
  // 2 where multisampling smooths fills and no outline is drawn, and 3 in a
  // tile of raised ground's texture, which is only a part of what is drawn to;
  // w how much of the outlines shows.
  vec4 outline_info;
}
frame_info;

// Three vec4 per slot: the colour, premultiplied; the half width, the
// offset, the dash length and the dash period; and a line's translate and
// blur, all in tile units. With the other blocks' 18 they fit the 256
// uniform vectors every OpenGL ES 3 vertex shader has.
uniform SlotInfo {
  vec4 slot[228];
}
slot_info;

// The raised ground under the tile, laid out as terrain.vert's DemInfo:
// circles and heatmap points stand on it, as MapLibre draws them over
// terrain. Flat at sea level off raised ground.
#ifndef VMAP_PLAIN
uniform DemInfo {
  vec4 place;
  vec4 scale;
}
dem_info;

uniform sampler2D heights;
#endif

// As GpuStream packs them: x and the slot; y, the kind and, times 7, where
// a line vertex sits across its line or which way a circle faces, and 63
// more when the last is an offset; a line's extrusion or a circle's corner;
// and the distance along a line, its offset or a circle's blur.
in vec4 words;
#ifdef VMAP_WIDE
// A line's offset, or a dashed gradient line's share.
in float extra;
#endif
// A phone's GPU keeps all of these for every vertex of a pass, so kinds that
// need different things share a place.
out vec4 v_color;
#ifdef VMAP_PLAIN
// Fills and lines of one colour on the flat map need few of them. A line's
// v_edge and v_line.x, or for an outline v_edge and ten times v_outline.x, as
// past a line's corners v_line.x goes on past 1;
// then v_line.y and the gap of a line drawn as two, or v_outline.yz.
out vec4 v_shape;
out vec2 v_rest;
vec3 v_dash, v_uv, v_edge, v_clip, v_outline;
vec4 v_pattern;
vec2 v_line;
#else
out vec3 v_dash;
// A pattern's place, a circle's radii and ring, or the dashes a dashed line
// fades from.
out vec4 v_pattern;
// z is what to draw: 0 a colour, 1 to 3 as set below, 4 a heatmap's point
// and 5 a circle.
out vec3 v_uv;
// A line's edge and what fades it. For a circle v_edge.xy is the corner,
// v_line.x its blur and v_line.y a device pixel.
out vec3 v_edge;
out vec2 v_line;
// Where the vertex lies in its tile, and 1 where the fragment shader cuts
// what lies outside the tile, as the stencil does on the flat map.
out vec3 v_clip;
// x 1 for a fill's outline drawn as lines and 2 for one drawn as quads, and
// where the vertex, or the edge beside it, lands in device pixels; x 3 where
// that is not known.
out vec3 v_outline;
#endif

const float PI = 3.141592653589793;
const float HEAT_ZERO = 1.0 / 255.0 / 16.0;
const float GAUSS_COEF = 0.3989422804014327;

// How far above the map's middle the ground stands at tile point p, in
// metres.
float lift = 0.0;

#ifndef VMAP_PLAIN
#include "heights.glsl"

float ground_at(vec2 p) {
  return height_at(dem_info.place.xy + p / 4096.0 * dem_info.place.z) - dem_info.scale.z;
}
#endif

// MapLibre's projectToSphere, the latitude's sine and cosine from exp alone.
vec3 to_sphere(vec2 p) {
  vec2 m = frame_info.globe_tile.xy + p / 4096.0 * frame_info.globe_tile.z;
  return sphere_at(m);
}

// The cosine of the latitude at tile point p.
float latitude_cos(vec2 p) {
  float y = frame_info.globe_tile.y + p.y / 4096.0 * frame_info.globe_tile.z;
  float t = exp(PI - y * PI * 2.0);
  return 2.0 * t / (t * t + 1.0);
}

// MapLibre's globeRotateVector: vec turned on the sphere by angles, east
// and south.
vec3 rotate_on_sphere(vec3 vec, vec2 angles) {
  vec3 right = vec3(vec.z, 0.0, -vec.x);
  vec3 up = normalize(cross(right, vec));
  right = normalize(right);
  vec2 t = tan(angles);
  return normalize(vec + right * t.x + up * t.y);
}

// p on the flat map, s the same point on the unit sphere.
vec4 project_to(vec2 p, vec3 s) {
  vec4 flat_pos = frame_info.mvp * vec4(p, lift, 1.0);
  if (frame_info.globe_tile.z <= 0.0) {
    return flat_pos;
  }
  if (frame_info.globe_centre.y > 0.5) {
    vec4 raised = frame_info.globe_mvp * vec4(s * (1.0 + lift / 6371008.8), 1.0);
    return frame_info.globe_tile.w < 0.999 ? mix(flat_pos, raised, frame_info.globe_tile.w) : raised;
  }
  vec4 globe = frame_info.globe_mvp * vec4(s * (1.0 + lift / 6371008.8), 1.0);
  float beyond = 1.0 - (dot(s, frame_info.globe_plane.xyz) + frame_info.globe_plane.w);
  globe.z = beyond * globe.w;
  float amount = frame_info.globe_tile.w;
  if (amount >= 0.999) {
    return globe;
  }
  vec4 result = globe;
  result.xyw = mix(flat_pos.xyw, globe.xyw, amount);
  result.z = frame_info.globe_centre.z > 0.5
    ? beyond * result.w
    : mix(0.0, globe.z, clamp((amount - 0.2) / 0.8, 0.0, 1.0));
  return result;
}

// A fill's vertex at a pole, MapLibre's NORTH_POLE_Y or SOUTH_POLE_Y: on
// the globe the pole, hidden as the globe turns to the flat map, where it
// is put past the near plane with every triangle it is in.
bool at_pole(vec2 p) {
  return p.y < -32767.5 || p.y > 32766.5;
}

vec4 project_pole(vec2 p) {
  if (frame_info.globe_tile.z <= 0.0) {
    return vec4(0.0, 0.0, -10000000.0, 1.0);
  }
  vec3 s = vec3(0.0, p.y < 0.0 ? 1.0 : -1.0, 0.0);
  vec4 globe = frame_info.globe_mvp * vec4(s, 1.0);
  globe.z = (1.0 - (dot(s, frame_info.globe_plane.xyz) + frame_info.globe_plane.w)) * globe.w;
  globe.z = mix(globe.z, 100.0, pow(max((1.0 - frame_info.globe_tile.w) / 0.02, 0.0), 8.0));
  return globe;
}

// Every call is written out in full in each of the bundle's texts.
vec4 project(vec2 p) {
  return project_to(p, frame_info.globe_tile.z > 0.0 ? to_sphere(p) : vec3(0.0));
}

// The depth of a circle about p, landing at c, over hills in the depth
// buffer: that of the ground's nearest point under it, so the ground it
// covers does not cut it, as MapLibre's circles are hidden whole by what
// hides their middle. radius is in tile units on the ground, or in pixels at
// the view's middle on the screen.
float depth_over(vec2 p, vec4 c, float radius, bool on_screen, bool fixed_size) {
  const float STEP = 64.0;
  vec4 east = (project(p + vec2(STEP, 0.0)) - c) / STEP;
  vec4 south = (project(p + vec2(0.0, STEP)) - c) / STEP;
  float z = c.z / c.w;
  if (!on_screen) {
    vec2 by = radius * vec2(length(vec2(east.z, south.z)), length(vec2(east.w, south.w)));
    by *= min(1.0, 0.9 * c.w / max(by.y, 1e-9));
    return min(z, (c.z - by.x) / (c.w - by.y));
  }
  vec2 ndc = c.xy / c.w;
  vec2 e = (east.xy - ndc * east.w) / frame_info.fade.zw;
  vec2 s = (south.xy - ndc * south.w) / frame_info.fade.zw;
  float ez = east.z - z * east.w;
  float sz = south.z - z * south.w;
  float area = max(abs(e.x * s.y - e.y * s.x), 1e-12);
  float slope = length(vec2(ez * s.y - sz * e.y, e.x * sz - s.x * ez)) / area;
  return z - slope * radius / (fixed_size ? 1.0 : c.w);
}

// Where a place in clip space lands, in device pixels.
vec2 on_device(vec4 clip) {
  vec2 ndc = clip.xy / clip.w;
  return vec2(ndc.x + 1.0, 1.0 - ndc.y) / frame_info.fade.zw * frame_info.fog_range.z;
}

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

// Two 12 bit numbers packed in one float as the stream writes them.
vec2 unpack_pair(float v) {
  return (halves(v, 4096.0) - 2048.0) / 128.0;
}

void main() {
  // Kinds: 0 a fill, 1 a line, 2 a patterned fill, 3 a circle, 4 a
  // patterned line, 5 a gradient line, 6 a heatmap's point.
  vec2 px = halves(words.x, 131072.0);
  vec2 py = halves(words.y, 131072.0);
  float slot_index = px.y;
  float code = py.y;
  vec2 cell = vec2(px.x, py.x);
  vec2 position = cell / 8.0 - 8192.0;
  // A fill's vertex at a pole has a code of its own.
  if (cell.y < 0.5) {
    position.y = -32768.0;
  } else if (cell.y > 131070.5) {
    position.y = 32767.0;
  }
  float along = words.w;
#ifdef VMAP_WIDE
  float beside = extra;
#else
  float beside = 0.0;
  if (code > 62.5) {
    beside = words.w;
    along = 0.0;
    code -= 63.0;
  }
#endif
  float across = floor((code + 0.5) / 7.0);
  float kind = code - across * 7.0;
  int s = int(slot_index + 0.5);
  vec4 color = slot_info.slot[s * 3];
  vec4 p = slot_info.slot[s * 3 + 1];
  vec4 q = slot_info.slot[s * 3 + 2];
  // An edge of a fill, as a quad: across is 1 on its left and 2 on its right.
  bool fill_edge = kind < 0.5 && across > 0.5;
  bool in_part = frame_info.outline_info.x > 2.5;
  if (fill_edge && frame_info.outline_info.x > 1.5 && !in_part) {
    gl_Position = vec4(2.0, 2.0, 2.0, 1.0);
    return;
  }
  bool is_line = fill_edge || abs(kind - 1.0) < 0.5 || (kind > 3.5 && kind < 5.5);
  bool patterned_line = abs(kind - 4.0) < 0.5;
  bool gradient_line = abs(kind - 5.0) < 0.5;
  bool circle = abs(kind - 3.0) < 0.5;
  bool heat = kind > 5.5;
  // A patterned line keeps its pattern's place in the sprite sheet in p,
  // so its half width and offset are in the colour's place.
  vec2 stroke = patterned_line ? color.xy : p.xy;
  vec2 pos = position;
  bool globe = frame_info.globe_tile.z > 0.0;
  // A fill's outline, on its edges or as lines of its own colour.
  v_outline = vec3(0.0);
  bool hairline = fill_edge || (abs(kind - 1.0) < 0.5 && p.z > 5.5 && p.w <= 0.0);
  if (hairline) {
    across -= fill_edge ? 1.0 : 0.0;
    stroke = vec2(0.0);
  }
  // A tile unit on the sphere is smaller towards the poles than at the
  // centre, where the sphere has the flat map's scale; widths in tile units
  // grow by as much, as MapLibre's projectLineThickness.
  float grow = globe ? mix(1.0, frame_info.globe_centre.x / latitude_cos(position), frame_info.globe_tile.w) : 1.0;
  stroke *= grow;
  v_edge = vec3(0.0);
  float line_pixel = 1.0;
  if (kind < 0.5 && !fill_edge) {
    // A fill: p.xy is how far it is moved, in tile units.
    pos += p.xy;
  } else if (abs(kind - 2.0) < 0.5) {
    // A patterned fill keeps its pattern in p, its move in q.
    pos += q.xy;
  }
  v_line = vec2(0.0, 1.0);
  float side_v = 0.5;
  if (is_line) {
    // A line is drawn half a device pixel wider and its outermost pixel
    // faded, as MapLibre does, so its edges are smooth without
    // multisampling. A butt end reaches a pixel past the end, and the
    // fragment shader cuts it at pixel centres as MapLibre's falls without
    // multisampling. fade.y is screen pixels per tile unit at the centre of
    // a flat view, w how much farther than the centre a point is, and
    // fog_range.z the device pixel ratio: one device pixel here is this
    // many tile units.
    vec2 ext = unpack_pair(words.z);
    vec2 centre = pos + q.xy + unpack_pair(beside) * stroke.y;
    vec4 at_centre = project(centre);
    float w = at_centre.w;
    float pixel = w * grow / max(frame_info.fade.y * frame_info.fog_range.z, 1e-6);
    float outer = stroke.x + pixel * 0.5;
    if (hairline) {
      // A device pixel either side of the edge on the screen, however flat
      // the ground there is seen.
      vec2 at = on_device(at_centre);
      vec2 out_by = vec2(0.0);
      vec2 along_by = ext * pixel;
      for (int i = 0; i < 2; i++) {
        vec2 by = on_device(project(centre + along_by)) - at;
        if (i == 0) {
          out_by = by;
          along_by = vec2(-ext.y, ext.x) * pixel;
        } else {
          along_by = by;
        }
      }
      float off = abs(out_by.x * along_by.y - out_by.y * along_by.x) / max(length(along_by), 1e-6);
      outer = pixel * clamp(1.0 / max(off, 1e-6), 1.0, 16.0);
      v_outline = vec3(in_part ? 3.0 : 2.0, at);
    }
    line_pixel = pixel;
    // As MapLibre: a vertex on an edge fades by how far across the line a
    // pixel is, whatever its corner's shape; one of a round cap or join by
    // its distance from the centre line point, which cuts the true arc.
    // across: 0 left, 1 right, 2 round, then past a butt end, 3 and 5
    // ahead of it, 4 and 6 behind, the first two of them left, and 7 left
    // and 8 right half a width past a round end, whose half circle is what
    // lies within that of the end's middle.
    bool round_vertex = abs(across - 2.0) < 0.5;
    bool round_end = across > 6.5;
    bool left = across < 0.5 || abs(across - 3.5) < 1.0 || abs(across - 7.0) < 0.5;
    float past = abs(across - 3.0) < 0.5 || abs(across - 5.0) < 0.5 ? 1.0
        : abs(across - 4.0) < 0.5 || abs(across - 6.0) < 0.5 ? -1.0
        : 0.0;
    vec2 n = left ? ext : -ext;
    pos = centre + ext * outer + vec2(n.y, -n.x) * past * pixel;
    // As MapLibre, line-blur fades the line over its blur and a pixel
    // inside its edge, which v_line.y scales the pixel's fade to.
    v_line = vec2(abs(past), pixel / (pixel + q.z));
    side_v = round_vertex ? 0.5 : left ? 0.0 : 1.0;
    vec2 normal = round_vertex ? ext : vec2(round_end ? 1.0 : 0.0, left ? 1.0 : -1.0);
    v_edge = vec3(normal, outer / pixel);
    if (hairline) {
      // How far off the edge in tile units, which stays exact between the
      // corners however the view is tilted.
      v_edge = vec3(0.0, normal.y * outer * frame_info.fade.y * frame_info.fog_range.z, 1.0);
    }
  }
  // A circle: p.x its radius and p.y its ring's width in tile units, p.z
  // its ring's colour packed as red plus 256 green plus 65536 blue, p.w the
  // ring's alpha.
  // across: 1 when it faces the screen, plus 2 when it keeps its
  // size however far it is. fade.zw turns screen pixels into clip space.
  vec2 corner = unpack_pair(words.z);
  float facing = circle ? across : 0.0;
  bool on_screen = abs(facing - 1.0) < 0.5 || facing > 2.5;
  bool fixed_size = facing > 1.5;
  if (circle) {
    pos += q.xy;
  }
#ifndef VMAP_PLAIN
  if ((circle || heat) && dem_info.scale.x > 0.0) {
    lift = ground_at(pos);
  }
#endif
  // What lies on the map about a centre, and how far from it the vertex is
  // in tile units at the centre of the view.
  vec2 centre = pos;
  vec2 reach = vec2(0.0);
  if (circle && !on_screen) {
    reach = corner * (p.x + p.y) * (fixed_size ? project(pos).w : 1.0);
    pos += reach * grow;
  }
  // A heatmap's point, as MapLibre's: color.r its weight times the
  // intensity, p.x its radius in tile units. Its square reaches where its
  // kernel falls to HEAT_ZERO, heat_reach radii out.
  float heat_reach = heat
      ? sqrt(max(-2.0 * log(HEAT_ZERO / max(color.r, 1e-9) / GAUSS_COEF), 0.0)) / 3.0
      : 0.0;
  if (heat) {
    reach = corner * heat_reach * p.x;
    pos += reach * grow;
  }
  // v_uv.z tells the fragment shader what to sample. 1, a patterned fill:
  // p is the pattern's place in the sprite sheet in its pixels, colour.r
  // its pixel ratio, and fade.y the tile's screen pixels per tile unit.
  // 2, a patterned line: colour.z is the pattern's length along the line in
  // tile units. 3, a gradient line: colour.x is its row in the gradient
  // texture and colour.y one over the distance along a whole line.
  v_pattern = p;
  if (patterned_line) {
    v_uv = vec3(along / color.z, side_v, 2.0);
  } else if (gradient_line) {
    // A dashed one keeps its share of the line beside.
    v_uv = vec3((p.w > 0.0 ? beside : along) * color.y, color.x, 3.0);
  } else {
    bool patterned = abs(kind - 2.0) < 0.5;
    vec2 uv = (patterned ? position : pos) * color.r * frame_info.fade.y;
    if (patterned) {
      // As MapLibre's get_pattern_pos: the pattern laid from the world's
      // corner, so it runs on across tiles. color.g is its pixel ratio.
      vec2 size = p.zw / color.g;
      vec4 corner = frame_info.pattern_corner;
      vec2 from = mod(mod(mod(corner.xy, size) * 256.0, size) * 256.0 + corner.zw, size);
      uv += from * color.g;
    }
    // 1.25 for a pattern that is a distance field, its colour in color.b.
    v_uv = vec3(uv, patterned ? (q.w > 0.5 ? 1.25 : 1.0) : 0.0);
  }
  v_color = color;
  // A line: p.z its dash row plus twice its cap, p.w one repeat in tile
  // units, zero when undashed; then p.z is a line drawn as two's gap.
  // v_dash is how many repeats along, p.z, and the repeat in device pixels.
  bool plain_line = abs(kind - 1.0) < 0.5;
  bool dashed = (plain_line || gradient_line) && p.w > 0.0;
  v_dash = vec3(
    dashed ? along / p.w : 0.0,
    plain_line || dashed ? p.z : 0.0,
    dashed ? p.w / line_pixel : 0.0);
  // Neither has dashes: a circle's ring and a distance field pattern hand
  // on their colour there, as one packed would not survive the way.
  if (circle) {
    v_dash = unpack_rgb(p.z);
  } else if (v_uv.z > 1.1 && v_uv.z < 1.5) {
    v_dash = unpack_rgb(color.b);
  }
  if (dashed) {
    v_pattern = vec4(0.0, 0.0, 0.0, 1.0);
  }
  // A dashed line cross-fading from the zoom level before, as MapLibre's
  // line_sdf: q.w is one more than that level's ramp row times 4096, plus
  // its repeat over this one's in 256ths; outline_info.y is how far this
  // level's dashes show and outline_info.z the ramp's rows.
  if (dashed && q.w > 0.5 && frame_info.outline_info.y < 1.0) {
    vec2 before = halves(q.w, 4096.0);
    float before_row = before.y;
    float before_repeat = p.w * before.x / 256.0;
    v_pattern = vec4(
      along / before_repeat,
      (before_row - 0.5) / frame_info.outline_info.z,
      before_repeat / line_pixel,
      frame_info.outline_info.y);
  }
  if (fill_edge) {
    v_color = vec4(unpack_rgb(p.z) * p.w, p.w) * frame_info.outline_info.w;
  }
  if (circle) {
    v_uv = vec3(0.0, 0.0, 5.0);
    v_edge = vec3(corner, 0.0);
    v_line = vec2(along, 1.0 / max(frame_info.fade.y, 1e-6));
  }
  v_clip = vec3(pos.x, at_pole(pos) ? clamp(pos.y, 0.0, 4096.0) : pos.y, globe && !circle && !heat ? 1.0 : 0.0);
  if (heat) {
    v_edge = vec3(corner * heat_reach, 0.0);
    v_uv = vec3(0.0, 0.0, 4.0);
  }
  bool turned = heat || (circle && !on_screen);
  vec3 on_sphere = globe ? to_sphere(turned ? centre : pos) : vec3(0.0);
  if (turned && globe) {
    // On the sphere the square's points are turned about its centre by
    // their distance as an angle, as MapLibre's circles and heatmaps do: a
    // tile unit is globe_tile.z / 4096 of a turn at the equator,
    // globe_centre.x the scale at the centre's latitude.
    vec2 angles = reach * (2.0 * PI * frame_info.globe_tile.z / 4096.0) * frame_info.globe_centre.x;
    on_sphere = rotate_on_sphere(on_sphere, angles);
  }
  gl_Position = at_pole(pos) ? project_pole(pos) : project_to(pos, on_sphere);
  if (abs(frame_info.outline_info.x - 1.0) < 0.5) {
    // A fill's outline: p.z its colour, packed as red plus 256 green plus
    // 65536 blue, p.w its alpha. A patterned fill's is its pattern.
    if (kind < 0.5) {
      v_color = vec4(unpack_rgb(p.z) * p.w, p.w);
      v_uv = vec3(0.0);
    }
    v_color *= frame_info.outline_info.w;
    v_outline = vec3(1.0, on_device(gl_Position));
  }
  if (on_screen) {
    vec2 off = corner * (p.x + p.y) * frame_info.fade.y * frame_info.fade.zw;
    gl_Position.xy += off * (fixed_size ? gl_Position.w : 1.0);
  }
  if (circle && frame_info.globe_centre.y > 0.5) {
    vec4 middle = project(centre);
    float reach_by = (p.x + p.y) * (on_screen ? frame_info.fade.y : grow * (fixed_size ? middle.w : 1.0));
    float z = max(depth_over(centre, middle, reach_by, on_screen, fixed_size) - 1e-5, 0.0);
    gl_Position.z = z * gl_Position.w;
    vec4 cut = frame_info.globe_plane;
    if (middle.w <= 0.0 || (globe && frame_info.globe_tile.w > 0.999
        && dot(to_sphere(centre) * (1.0 + lift / 6371008.8), cut.xyz) + cut.w < 0.0)) {
      gl_Position = vec4(2.0, 2.0, 2.0, 1.0);
    }
  }
#ifdef VMAP_PLAIN
  v_shape = vec4(v_edge, v_outline.x > 0.5 ? v_outline.x * 10.0 : v_line.x);
  v_rest = v_outline.x > 0.5 ? v_outline.yz : vec2(v_line.y, min(v_dash.y, 0.0));
#endif
}
