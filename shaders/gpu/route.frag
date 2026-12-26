in vec3 v_at;
in vec4 v_line;
in vec4 v_cut;
in vec4 v_ahead;
in vec4 v_passed;
out vec4 frag_color;

// How much of a pixel a line of half width r covers whose middle is d off,
// where a pixel is as wide as g.
float covered(float r, float d, float g) {
  return clamp(min((r - d) / g + 0.5, 2.0 * r / g), 0.0, 1.0);
}

void main() {
  vec3 dx = dFdx(v_at);
  vec3 dy = dFdy(v_at);
  float past = v_at.x - v_line.x;
  vec2 off = vec2(past > 0.0 ? past : min(v_at.x, 0.0), v_at.y);
  float d = length(off);
  vec2 n = d > 0.0 ? off / d : vec2(0.0, 1.0);
  float g = max(length(vec2(dot(dx.xy, n), dot(dy.xy, n))), 1e-6);
  float shown = covered(v_line.y, d, g) * v_line.w;
  if (v_line.z > 0.0) {
    shown *= 1.0 - covered(v_line.z, d, g);
  }
  // The line between two segments lies a little beside the corner's middle, so
  // that pixels which lie right on that are not left to rounding. A pixel on
  // the line itself is rather drawn by both than by neither.
  if (shown <= 0.0 ||
      dot(v_cut.xy, v_at.xy) < -0.017 * dot(v_cut.xy, v_cut.xy) ||
      dot(v_cut.zw, vec2(past, v_at.y)) > -0.009 * dot(v_cut.zw, v_cut.zw)) {
    discard;
  }
  float metre = max(length(vec2(dx.z, dy.z)), 1e-9);
  frag_color = mix(v_passed, v_ahead, clamp(v_at.z / metre + 0.5, 0.0, 1.0)) * shown;
}
