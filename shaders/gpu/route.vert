#include "moving.glsl"

// A route's segment, drawn as a quad around its line with a round end at
// both of its points. own holds the route's colour, premultiplied, and the
// colour of what is passed, then both of its border; then half the line's
// width, half of it with its border, how far along the progress is in metres
// and how opaque what buildings hide is; and 1 where what is passed is not
// drawn at all.

// x: 0 at the segment's start and 1 at its end; y: -1 on its left and 1 on
// its right; z: 0 for the border, 1 for the line, and 2 more where buildings
// hide them.
in vec3 corner;
// The points before, at the start, at the end and after: each a packed place,
// then how far along the route it is in metres. The start's colour is packed,
// or -1 for the route's own.
in vec3 before;
in vec4 start;
in float color;
in vec4 end;
in vec3 after;

// Along the segment and across it in pixels, and how far past the progress in
// metres.
out vec3 v_at;
// The segment's length, half its width, how much of that is left out in the
// middle, and its opacity.
out vec4 v_line;
// Which way the lines point that the segment shares its corners by, at its
// start and its end; zero where it keeps the whole corner.
out vec4 v_cut;
out vec4 v_ahead;
out vec4 v_passed;

// The line through a corner that halves it, seen along dir: a segment draws
// one side of it, so what is see-through is drawn once.
vec2 cut(vec2 dir, vec2 other) {
  float far = length(other);
  if (far < 1e-6) {
    return vec2(0.0);
  }
  vec2 middle = dir + other / far;
  float size = length(middle);
  if (size < 0.1) {
    return vec2(0.0);
  }
  middle /= size;
  return vec2(dot(middle, dir), middle.y * dir.x - middle.x * dir.y);
}

void main() {
  vec4 widths = move_frame.own[4];
  bool core = mod(corner.z, 2.0) > 0.5;
  bool hidden = corner.z > 1.5;
  vec2 a = from_centre(start.xyz);
  vec2 b = from_centre(end.xyz);
  float from = start.w - widths.z;
  float to = end.w - widths.z;
  v_ahead = core ? move_frame.own[0] : move_frame.own[2];
  v_passed = core ? move_frame.own[1] : move_frame.own[3];
  if (core && color > -0.5) {
    v_ahead = vec4(unpack_rgb(color) * v_ahead.a, v_ahead.a);
  }
  float radius = core ? widths.x : widths.y;
  bool trimmed = false;
  if (move_frame.own[5].x > 0.5 && from < 0.0) {
    trimmed = true;
    a = mix(a, b, clamp(-from / (to - from), 0.0, 1.0));
    from = 0.0;
    // Its round end reaches back over what is passed.
    v_passed = v_ahead;
  }
  vec2 along = b - a;
  float size = length(along);
  if (size <= 0.0 || radius <= 0.0 || to <= 0.0 && move_frame.own[5].x > 0.5 ||
      v_ahead.a <= 0.0 && v_passed.a <= 0.0 || hidden && widths.w <= 0.0) {
    gl_Position = vec4(2.0, 2.0, 2.0, 1.0);
    return;
  }
  vec2 dir = along / size;
  bool once = hidden || min(v_ahead.a, v_passed.a) < 0.999;
  v_cut = vec4(0.0);
  if (once) {
    v_cut = vec4(
      trimmed ? vec2(0.0) : cut(dir, a - from_centre(before)),
      cut(dir, from_centre(after) - b));
  }
  vec2 at = corner.x < 0.5 ? a : b;
  float grow = grown(at);
  // A pixel more than the line is wide, for its smooth edge.
  float reach = radius + max(project(at, 0.0).w, 0.05) * move_frame.world.w;
  float ahead = corner.x * 2.0 - 1.0;
  vec2 p = at + (dir * ahead + vec2(-dir.y, dir.x) * corner.y) * reach * grow;
  float seen = size / grow;
  float x = corner.x * seen + ahead * reach;
  v_at = vec3(x, corner.y * reach, mix(from, to, x / seen));
  v_line = vec4(seen, radius, !core && once ? widths.x : 0.0, hidden ? widths.w : 1.0);
  gl_Position = project(p, 0.0);
}
