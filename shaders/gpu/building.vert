#include "sphere.glsl"

uniform FrameInfo {
  mat4 mvp;
  vec4 fade;
  vec4 fog_color;
  vec4 fog_range;
  vec4 fog_horizon;
  // The style's light: xyz the direction it falls from, w its intensity;
  // light_color.rgb its colour, w one over how many metres up from the ground
  // walls are darkened, zero for not at all.
  vec4 light;
  vec4 light_color;
  // What the tile gives its buildings. shift.z is how much of their height
  // they have yet to rise.
  //
  // On the globe, which a tile width in tile.z marks: the tile's corner and
  // width as fractions of the mercator world and in tile.w how far from the
  // flat map to the globe; globe_mvp the matrix from the unit sphere to clip
  // space; camera.xyz the camera on the unit sphere's scale and camera.w 1
  // where the sphere is not in the depth buffer; shift.xy the
  // layer's translate in tile units; globe_light.xyz the light turned to the
  // map's middle on the sphere, MapLibre's u_lightpos_globe.
  //
  // On the flat map, eye.xyz the camera in tile units, z its height above
  // the ground, and eye.w how far from it buildings stand: they sink into
  // the ground over the last three tenths of that, where the tiles past it
  // are too coarse to carry any. Zero lets every building stand.
  vec4 tile;
  mat4 globe_mvp;
  vec4 camera;
  vec4 shift;
  vec4 globe_light;
  vec4 eye;
  // rgb the light on every face; w 1 where shade is tinted by what the light's
  // colour lacks, as MapLibre does without an ambient light in the style.
  vec4 place;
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

const float PI = 3.141592653589793;

// The style's own look for buildings. When walls[0].a is not zero, the
// colours of the walls that face east, across and west, which nothing lights.
// The colour of the line along a roof's edge, a its strength; line.x how many
// logical pixels wide it is and line.y a tile unit in metres.
uniform LookInfo {
  vec4 walls[3];
  vec4 edge;
  vec4 line;
}
look;

#ifndef VMAP_STAND
// The patterns of fill-extrusion-pattern: each one's place in the sprite
// sheet, in its pixels, in ratio.x how many of those a tile unit is, and in
// ratio.w how far up a wall a metre moves the pattern, in tile units.
uniform PatternInfo {
  vec4 rect[16];
  vec4 ratio[16];
}
pattern_info;
#endif

// x and how much a wall's vertical gradient keeps of the light; y and part of
// the way the wall faces, negative for the highest bit of that; the height in
// metres; and the colour, or below zero the pattern's index and how far round
// the building the wall is.
in vec4 words;
// The middle of the vertex's polygon, as MapLibre raised ground lifts a
// building whole by its height there, its roof flat; then two more bits of
// the way the wall faces.
in float more;
#ifndef VMAP_STAND
out vec4 v_color;
out vec2 v_uv;
out vec4 v_rect;
// On the globe, the vertex on the unit sphere's scale and, in w, 1 where the
// fragment shader hides what is behind it.
out vec4 v_sphere;
out vec3 v_camera;
// The colour with the ambient light left out, and how far up the darkened
// foot of the wall, 1 past it.
out vec4 v_direct;
#endif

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

#include "heights.glsl"

// The tile point p on the unit sphere, MapLibre's projectToSphere.
vec3 to_sphere(vec2 p) {
  vec2 m = frame_info.tile.xy + p / 4096.0 * frame_info.tile.z;
  return sphere_at(m);
}

#ifndef VMAP_STAND
// How square on to the light a surface facing [normal] is; on the globe its
// normal turned to the sphere at [s], as MapLibre's globeGetRotationMatrix.
float facing(vec3 normal, vec3 s) {
  float d = clamp(dot(normal, frame_info.light.xyz), 0.0, 1.0);
  if (frame_info.tile.z > 0.0) {
    vec3 right = vec3(s.z, 0.0, -s.x);
    vec3 down = normalize(cross(right, s));
    vec3 turned = mat3(normalize(right), down, s) * vec3(normal.x, -normal.y, normal.z);
    float g = clamp(dot(turned, frame_info.globe_light.xyz), 0.0, 1.0);
    d = mix(d, g, frame_info.tile.w);
  }
  return d;
}
#endif

void main() {
  vec2 px = halves(abs(words.x), 131072.0);
  vec2 py = halves(abs(words.y), 131072.0);
  vec3 position = vec3(vec2(px.x, py.x) / 8.0 - 8192.0, words.z);
  // A negative one holds the building's own opacity too.
  float opacity = 1.0;
  if (words.z < 0.0) {
    vec2 high = halves(-words.z * 8.0, 16384.0);
    position.z = high.x / 8.0;
    opacity = high.y / 1023.0;
  }
  // The line along a roof's edge, a little over the roof it lies on.
  bool line = words.x < 0.0 && look.edge.a > 0.0;
  if (line) {
    position.z += 0.04;
  }
  vec2 rest = halves(more, 4194304.0);
  vec2 middle = (halves(rest.x, 2048.0) - 512.0) * 4.0;
  vec3 s = frame_info.tile.z > 0.0
      ? to_sphere(position.xy + frame_info.shift.xy)
      : vec3(0.0);
  float gradient = px.y / 127.0;
  // The way the wall faces, of 1020 round from x towards y, from 1; zero is a
  // roof.
  float turn = py.y + rest.y * 128.0 + (words.y < 0.0 ? 512.0 : 0.0);
  bool roof = turn < 0.5;
  float angle = (turn - 1.0) / 1020.0 * 2.0 * PI;
  vec3 normal = roof ? vec3(0.0, 0.0, 1.0) : vec3(cos(angle), sin(angle), 0.0);
#ifndef VMAP_STAND
  bool patterned = words.w < -0.5;
  vec2 wrap = halves(-1.0 - words.w, 262144.0);
  vec3 color = unpack_rgb(max(words.w, 0.0));
  // MapLibre's fill-extrusion lighting.
  float value = dot(color, vec3(0.2126, 0.7152, 0.0722));
  float intensity = frame_info.light.w;
  float directional = facing(normal, s);
  float peak = max((patterned ? 0.5 : 1.0 - value) + intensity, 1.0);
  directional *= peak - (1.0 - intensity);
  if (roof) {
    gradient = 1.0;
  }
  vec3 tint = frame_info.light_color.rgb;
  vec3 least = 0.3 * (1.0 - tint) * frame_info.place.w;
  // The pattern being the colour, MapLibre does not weigh it.
  vec3 face = patterned ? vec3(1.0) : color + 0.03;
  vec3 straight = directional * tint * gradient;
  vec3 lit = clamp(face * (frame_info.place.rgb * gradient + straight), least, vec3(1.0));
  v_direct = vec4(clamp(face * straight, least, vec3(1.0)), 1.0);
  if (look.walls[0].a > 0.0 && !patterned) {
    lit = color;
    if (!roof && !line) {
      // As ExtrusionLight.side.
      lit = normal.x > 0.6216 ? look.walls[0].rgb
          : (normal.x > -0.5048 ? look.walls[1].rgb : look.walls[2].rgb);
    }
    v_direct.rgb = lit;
  }
#endif
  // Flat ground has no heights to read: scale.x is zero there.
  float ground = -dem_info.scale.z;
  if (dem_info.scale.x != 0.0) {
    ground += height_at(dem_info.place.xy + middle / 4096.0 * dem_info.place.z);
  }
  if (position.z < 0.01) {
    ground -= dem_info.scale.w;
  }
#ifndef VMAP_STAND
  v_rect = vec4(0.0);
  v_uv = vec2(0.0);
  if (patterned) {
    int i = int(wrap.y + 0.5);
    v_rect = pattern_info.rect[i];
    vec2 at = roof ? position.xy : vec2(wrap.x / 8.0, position.z * pattern_info.ratio[i].w);
    v_uv = at * pattern_info.ratio[i].x + pattern_info.ratio[i].yz;
    if (!roof) {
      // As MapLibre, a wall's pattern is laid up from sea level: the
      // height raised ground lifts the wall by moves it too.
      v_uv.y += (ground + dem_info.scale.z) * pattern_info.ratio[i].w *
          pattern_info.ratio[i].x;
    }
  }
  v_color = vec4(lit, frame_info.fade.x * opacity);
  if (!roof && frame_info.light_color.w > 0.0) {
    float up = position.z;
    if (dem_info.scale.x != 0.0) {
      up += ground + dem_info.scale.z -
          height_at(dem_info.place.xy + position.xy / 4096.0 * dem_info.place.z);
    }
    v_direct.w = up * frame_info.light_color.w;
  }
#endif
  float risen = 1.0 - frame_info.shift.z;
  if (frame_info.eye.w > 0.0) {
    float away = length(vec3(middle - frame_info.eye.xy, frame_info.eye.z));
    risen *= smoothstep(0.0, 1.0,
        (frame_info.eye.w - away) / (frame_info.eye.w * 0.3));
  }
  float h = position.z * risen + ground;
  vec4 flat_pos = frame_info.mvp * vec4(position.xy, h, 1.0);
  if (line) {
    // Its inner side is as many pixels in from the edge however the roof lies
    // to the camera, two metres at most. It fades out where houses are too
    // small on the screen for one.
    vec4 beside = frame_info.mvp * vec4(position.xy - normal.xy, h, 1.0);
    float pixels = length(
        (beside.xy / beside.w - flat_pos.xy / flat_pos.w) / frame_info.fade.zw);
    float metre = max(look.line.y, 1.0e-4);
    if (gradient < 0.5) {
      float wide = min(look.line.x / max(pixels, 1.0e-4), 2.0 / metre);
      flat_pos = frame_info.mvp * vec4(position.xy - normal.xy * wide, h, 1.0);
    }
#ifndef VMAP_STAND
    if (gradient >= 0.5) {
      float strength = look.edge.a * smoothstep(0.35, 1.2, pixels / metre);
      v_color.rgb = mix(v_color.rgb, look.edge.rgb, strength);
      v_direct.rgb = mix(v_direct.rgb, look.edge.rgb, strength);
    }
#endif
  }
  if (risen <= 0.0) {
    flat_pos = vec4(2.0, 2.0, 2.0, 1.0);
  }
  gl_Position = flat_pos;
#ifndef VMAP_STAND
  v_sphere = vec4(0.0);
  v_camera = frame_info.camera.xyz;
#endif
  if (frame_info.tile.z > 0.0) {
    // MapLibre's projectTileFor3D: raised from the sphere by the height
    // over the earth's radius.
    vec3 raised = s * (1.0 + h / 6371008.8);
#ifndef VMAP_STAND
    v_sphere = vec4(raised, frame_info.camera.w);
#endif
    vec4 globe = frame_info.globe_mvp * vec4(raised, 1.0);
    float amount = frame_info.tile.w;
    gl_Position = amount >= 0.999 ? globe : mix(flat_pos, globe, amount);
  }
}
