// MapLibre's hillshade.fragment.glsl, with what depends on the light alone
// worked out by ShadeLight.uniforms:
//
// how.x the method, how.y the strength, how.z and how.w the curve the
// standard method bends its slope along, zero for a straight one. A light is
// where it shines from, then its shadow and highlight colours.

const float SLOPE_PI = 3.141592653589793;

// The ground's rise to the east and the south from a texel of slopes, at a
// latitude in radians.
vec2 slope_rise(vec4 texel, float latitude) {
  return (texel.rg - 128.0 / 255.0) * 8.0 / cos(latitude);
}

float slope_facing(vec2 rise, float steep, vec4 toward) {
  float along = (rise.y * toward.x - rise.x * toward.y) / max(steep, 1e-6);
  return acos(clamp(along, -1.0, 1.0)) / SLOPE_PI;
}

float slope_lit(vec2 rise, vec4 toward) {
  float along = rise.y * toward.x - rise.x * toward.y;
  return clamp((toward.z - along) / sqrt(1.0 + dot(rise, rise)), -1.0, 1.0);
}

vec4 slope_standard(vec2 rise, vec4 how, vec4 accent, vec4 toward, vec4 shadow, vec4 highlight) {
  float steep = length(rise);
  float slope = atan(0.625 * steep);
  if (how.z != 0.0) {
    slope = (exp(how.z * slope) - 1.0) * how.w;
  }
  vec4 shade = mix(shadow, highlight, slope_facing(rise, steep, toward)) * sin(slope) * how.y;
  return accent * (1.0 - cos(slope)) * how.y * (1.0 - shade.a) + shade;
}

vec4 slope_combined(vec2 rise, vec4 toward, vec4 shadow, vec4 highlight) {
  float away = min(acos(slope_lit(rise, toward)), SLOPE_PI / 2.0);
  float steep = atan(length(rise)) * 4.0 / SLOPE_PI / SLOPE_PI;
  return (shadow * away + highlight * (SLOPE_PI / 2.0 - away)) * steep;
}

vec4 slope_igor(vec2 rise, vec4 toward, vec4 shadow, vec4 highlight) {
  float steep = length(rise);
  return mix(shadow, highlight, slope_facing(rise, steep, toward)) * atan(steep) * 2.0 / SLOPE_PI;
}

vec4 slope_basic(vec2 rise, vec4 toward, vec4 shadow, vec4 highlight) {
  float lit = 2.0 * max(slope_lit(rise, toward), 0.0) - 1.0;
  return lit > 0.0 ? highlight * lit : shadow * -lit;
}
