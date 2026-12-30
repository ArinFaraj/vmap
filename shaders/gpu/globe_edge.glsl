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
  // Each four are the ends of three steps. Older GLSL lets a fragment shader
  // pick from an array by a fixed number only, so they are halved three times.
  highp float at = clamp((way / EDGE_SPAN + 1.0) * 12.0, 0.0, 24.0);
  highp float four = min(floor(at / 3.0), 7.0);
  at -= four * 3.0;
  highp float by4 = step(4.0, four);
  four -= by4 * 4.0;
  highp float by2 = step(2.0, four);
  highp float by1 = step(1.0, four - by2 * 2.0);
  highp vec4 even = mix(mix(EDGE_ANGLES[0], EDGE_ANGLES[4], by4), mix(EDGE_ANGLES[2], EDGE_ANGLES[6], by4), by2);
  highp vec4 odd = mix(mix(EDGE_ANGLES[1], EDGE_ANGLES[5], by4), mix(EDGE_ANGLES[3], EDGE_ANGLES[7], by4), by2);
  highp vec4 near = max(1.0 - abs(vec4(0.0, 1.0, 2.0, 3.0) - at), 0.0);
  highp float edge = dot(mix(even, odd, by1), near);
  past = angle - edge;
  highp float turned = past > 0.0 ? min(rim + past, 3.14159) : angle * rim / edge;
  return down * cos(turned) + aside / out_by * sin(turned);
}
