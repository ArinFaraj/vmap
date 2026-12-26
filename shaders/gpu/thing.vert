#include "moving.glsl"

// One moving thing: a picture lying on the ground or standing on it, on its
// way between two places. own[0] holds how opaque what buildings
// hide is, the pixels in a metre, and the height the ground is counted from.

// Each picture, two entries: its corner and its size in the atlas, as shares
// of it; then its width and height in screen pixels, the width below zero for
// one that stands, and the point of it that is at its place, as shares.
uniform MoveIcons {
  vec4 icon[128];
}
move_icons;

// x, y: from (0, 0) to (1, 1); z: 0, or 1 where buildings hide it.
in vec3 corner;
// The place it leaves, and its headings there and at the end, in 4096ths of a
// turn.
in vec4 leaves;
// The place it goes to; and its picture plus 64 times its opacity in 4095ths.
in vec4 goes;
// When it left, in seconds, one over the seconds it takes, its size, and the
// colour its picture is multiplied by, packed.
in vec4 way;
// The ground under it, in metres above the sea.
in float height;

out vec2 v_uv;
out vec4 v_tint;

void main() {
  float t = way.y > 0.0 ? clamp((move_frame.screen.z - way.x) * way.y, 0.0, 1.0) : 1.0;
  vec2 look = halves(goes.w, 64.0);
  float opacity = look.y / 4095.0 * (corner.z > 0.5 ? move_frame.own[0].x : 1.0);
  int at = int(look.x + 0.5) * 2;
  vec4 source = move_icons.icon[at];
  vec4 shape = move_icons.icon[at + 1];
  vec2 p = mix(from_centre(leaves.xyz), from_centre(goes.xyz), t);
  float ground = height - move_frame.own[0].z;
  vec4 middle = project(p, ground);
  if (opacity <= 0.0 || way.z <= 0.0 || middle.w < 0.02) {
    gl_Position = vec4(2.0, 2.0, 2.0, 1.0);
    return;
  }
  vec2 off = (corner.xy - shape.zw) * vec2(abs(shape.x), shape.y) * way.z;
  v_uv = source.xy + corner.xy * source.zw;
  v_tint = vec4(unpack_rgb(way.w), 1.0) * opacity;
  if (shape.x < 0.0) {
    float ratio = 0.5 * middle.w + 0.5;
    gl_Position = middle;
    gl_Position.xy += off * vec2(1.0, -1.0) * move_frame.screen.xy * ratio;
  } else {
    vec2 turns = halves(leaves.w, 4096.0);
    float turned = turns.x + (mod(turns.y - turns.x + 2048.0, 4096.0) - 2048.0) * t;
    float angle = turned * (2.0 * PI / 4096.0);
    vec2 to = vec2(cos(angle), sin(angle));
    off = vec2(off.x * to.x - off.y * to.y, off.x * to.y + off.y * to.x);
    gl_Position = project(p + off * grown(p), ground);
  }
  if (move_frame.screen.w > 0.5) {
    // On a slope part of a flat picture is under the ground: it is as near as
    // a point over its middle.
    float up = abs(shape.x) * way.z * 0.75 / move_frame.own[0].y;
    vec4 over = project(p, ground + up);
    gl_Position.z = over.z / over.w * gl_Position.w;
  }
}
