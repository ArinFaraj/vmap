uniform SdfFrame {
  // x, y: the screen in logical pixels; z: the device pixel ratio.
  vec4 screen;
  // x, y: the glyph atlas's size in texels; z, w: the sprite sheet's.
  vec4 atlas;
  // 1 in the channel of the glyph atlas that holds a distance, 0 in the
  // others: alpha on native, red on the web.
  vec4 distance_in;
}
sdf_frame;

// The flat map's view of the ground, for text laid on it.
uniform SdfGround {
  // x, y: how far the camera has moved from the centre labels' places are
  // given from, in fractions of the world; z: the world's width in pixels;
  // w: the tilt's pull, the pitch's sine
  // over the camera's distance from the centre.
  vec4 origin;
  // x, y: the bearing's cosine and sine; z: the pitch's cosine.
  vec4 turn;
  // x, y: the roll's cosine and sine; z, w: the screen point the camera
  // looks at.
  vec4 roll;
}
sdf_ground;

// The labels a draw shows, two entries each, and how they look, among them:
// a glyph names its label's first entry and a label its look's.
//
// A label: x, y where it stands, z how far it has faded in, w its look plus
// 256 for one lying on the ground, 512 for an icon and 1024 for one standing
// on the ground. Then the screen vectors of a glyph pixel along the text and
// down it, the text placed about x, y. On the ground x, y are the anchor in
// fractions of the world: for one lying there the second entry is the world
// a glyph pixel covers and the size the text was laid out at over its size at
// the centre; for a standing one, at the centre's scale, a glyph pixel across
// and down in screen pixels and how far the middle is moved.
//
// A look: the ink; the halo; the halo's width and blur, the logical pixels a
// glyph pixel covers, 0 to take the label's own and below 0 for that many
// times its own, and how much the edge softens. An icon's has three more: its corner and size in the sprite sheet,
// the part of the sheet it may show, and its kind and whether it samples
// between texels.
uniform SdfLabels {
  vec4 entry[240];
}
sdf_labels;

// The quad's corner, (0, 0) to (1, 1), the same for every glyph.
in vec2 corner;

// One glyph, the same for its six corners, as four packed numbers: its corner
// in the atlas, 2048 more across for one with two texels to a glyph pixel and
// 2048 more down where its halo is drawn, not its ink;
// its size in glyph pixels and its label's entry; and its corner's place
// from the label's middle in 32nds of a glyph pixel, across and down, each
// with half of the direction it runs in.
in vec4 words;

out vec2 v_uv;
out vec4 v_ink;
out vec4 v_halo;
out vec4 v_params;
out vec4 v_clip;
out vec4 v_kind;

// The two numbers packed in v, the second in units of [unit]. Some phone GPUs
// round the division past a whole number: what is left over then says so.
vec2 halves(float v, float unit) {
  float high = floor(v / unit);
  float low = v - high * unit;
  float carry = step(unit - 0.5, low) - step(low, -0.5);
  return vec2(low - carry * unit, high + carry);
}

vec2 turned(vec2 d) {
  return vec2(
    sdf_ground.turn.x * d.x + sdf_ground.turn.y * d.y,
    -sdf_ground.turn.y * d.x + sdf_ground.turn.x * d.y);
}

// Ground nearer the camera than this, over its distance from the centre, is
// far below the screen. Text kept while the map
// moves can come to lie there, or behind the camera, where it has no size.
const float NEAREST = 0.05;

vec2 rolled(vec2 d) {
  return vec2(
    d.x * sdf_ground.roll.x + d.y * sdf_ground.roll.y,
    -d.x * sdf_ground.roll.y + d.y * sdf_ground.roll.x) + sdf_ground.roll.zw;
}

// How far a ground point at turned place uv, w deep, moves on the screen
// when it moves by d: the difference of two projections, worked out
// without subtracting them.
vec2 moved(vec2 uv, float w, vec2 d) {
  float k = sdf_ground.origin.w;
  return vec2(d.x * w + uv.x * k * d.y, sdf_ground.turn.z * d.y) /
      (w * (w - k * d.y));
}

void main() {
  vec2 texel = halves(words.x, 4096.0);
  float fine = step(2047.5, texel.x);
  texel.x -= fine * 2048.0;
  float outline = step(2047.5, texel.y);
  texel.y -= outline * 2048.0;
  vec2 sized = halves(words.y, 65536.0);
  vec2 size = halves(sized.x, 256.0);
  vec2 across_word = halves(words.z, 131072.0);
  vec2 down_word = halves(words.w, 131072.0);
  vec2 pen = (vec2(across_word.x, down_word.x) - 65536.0) / 32.0;
  float angle = (across_word.y * 128.0 + down_word.y) * (6.283185307 / 16384.0);
  int at = int(sized.y + 0.5);
  vec4 place = sdf_labels.entry[at];
  vec4 basis = sdf_labels.entry[at + 1];
  float look_word = place.w;
  bool standing = look_word > 1023.5;
  look_word -= standing ? 1024.0 : 0.0;
  bool icon = look_word > 511.5;
  look_word -= icon ? 512.0 : 0.0;
  bool ground = look_word > 255.5;
  int look = int(look_word - (ground ? 256.0 : 0.0) + 0.5);
  vec4 ink = sdf_labels.entry[look];
  vec4 halo = sdf_labels.entry[look + 1];
  vec4 params = sdf_labels.entry[look + 2];
  vec4 clip = vec4(0.0);
  vec2 kind = vec2(0.0, 1.0);
  if (icon) {
    vec4 source = sdf_labels.entry[look + 3];
    texel = source.xy;
    size = source.zw;
    clip = sdf_labels.entry[look + 4];
    kind = sdf_labels.entry[look + 5].xy;
  }
  vec2 along = vec2(1.0, 0.0);
  if (angle > 0.0) {
    along = vec2(cos(angle), sin(angle));
  }
  vec2 local = corner * size;
  vec2 position;
  float nearest = 1.0;
  if (ground) {
    // As MapLibre sizes text pitched with the map: by half its anchor's
    // depth and a half, its edge softened by the depth over the pitch's
    // cosine.
    float world = sdf_ground.origin.z;
    vec2 centre = turned((place.xy + sdf_ground.origin.xy) * world);
    float depth = 1.0 - sdf_ground.origin.w * centre.y;
    float grown = (0.5 + 0.5 * depth) / basis.y;
    float pixel = basis.x * grown * world;
    vec2 uv = centre + turned(pen * pixel);
    float w = 1.0 - sdf_ground.origin.w * uv.y;
    nearest = min(depth, w);
    vec2 across = moved(uv, w, turned(along) * pixel);
    vec2 down = moved(uv, w, turned(vec2(-along.y, along.x)) * pixel);
    vec2 flat_at = vec2(uv.x, sdf_ground.turn.z * uv.y) / w +
        local.x * across + local.y * down;
    position = rolled(flat_at);
    params.z = pixel;
    params.w = depth / sdf_ground.turn.z;
  } else if (standing) {
    vec2 centre = turned((place.xy + sdf_ground.origin.xy) * sdf_ground.origin.z);
    float depth = 1.0 - sdf_ground.origin.w * centre.y;
    nearest = depth;
    float ratio = 0.5 + 0.5 / depth;
    vec2 p = pen + local.x * along + local.y * vec2(-along.y, along.x);
    position = rolled(vec2(centre.x, sdf_ground.turn.z * centre.y) / depth) +
        ratio * (basis.zw + p * basis.xy);
    if (params.z <= 0.0) {
      params.z = basis.x * ratio * (params.z < 0.0 ? -params.z : 1.0);
    }
  } else {
    vec2 p = pen + local.x * along + local.y * vec2(-along.y, along.x);
    position = place.xy + p.x * basis.xy + p.y * basis.zw;
    if (params.z <= 0.0) {
      params.z = length(basis.xy) * (params.z < 0.0 ? -params.z : 1.0);
    }
  }
  texel += local * (1.0 + fine);
  // A glyph samples the atlas by its share; an icon keeps its texel.
  v_uv = icon ? texel : texel / sdf_frame.atlas.xy;
  v_ink = ink * place.z;
  v_halo = halo * place.z;
  v_params = params;
  v_clip = clip;
  v_kind = vec4(kind, outline, 0.0);
  gl_Position = vec4(
    position.x / sdf_frame.screen.x * 2.0 - 1.0,
    1.0 - position.y / sdf_frame.screen.y * 2.0,
    0.0,
    1.0);
  if (nearest < NEAREST ||
      outline > 0.5 && (v_halo.a <= 0.0 || kind.x > 1.5)) {
    gl_Position = vec4(2.0, 2.0, 0.0, 1.0);
  }
}
