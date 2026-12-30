// The line of sight [ray] as though the ground were the whole globe that the
// air is worked out for. A map that is partly flat ends farther off, so what
// lies past its edge is as far past the globe's, and what lies on it as deep
// inside. EDGE_GLOBE is the globe's middle and radius in view space,
// EDGE_SPAN how far to either side of straight ahead EDGE_ANGLES go, 0 on a
// whole globe. [past] is how far past the edge the ray goes, in radians.
highp vec3 as_on_globe(highp vec3 ray, out highp float past) {
  highp vec3 middle = EDGE_GLOBE.xyz;
  highp float far = length(middle);
  highp vec3 down = middle / far;
  highp float rim = asin(min(EDGE_GLOBE.w / far, 1.0));
  highp vec3 aside = ray - down * dot(ray, down);
  highp float out_by = length(aside);
  highp float angle = atan(out_by, dot(ray, down));
  past = angle - rim;
  if (EDGE_SPAN <= 0.0 || out_by < 1e-5) {
    return ray;
  }
  highp float way = atan(ray.x, dot(ray, vec3(0.0, -down.z, down.y)));
  highp float at = clamp((way / EDGE_SPAN + 1.0) * 15.5, 0.0, 31.0);
  // Older GLSL lets a fragment shader pick from an array by a loop's own
  // number only.
  highp float edge = 0.0;
  for (int i = 0; i < 8; i++) {
    highp vec4 off = abs(vec4(0.0, 1.0, 2.0, 3.0) + float(i) * 4.0 - at);
    edge += dot(EDGE_ANGLES[i], max(1.0 - off, 0.0));
  }
  past = angle - edge;
  highp float turned = past > 0.0 ? min(rim + past, 3.14159) : angle * rim / edge;
  return down * cos(turned) + aside / out_by * sin(turned);
}
