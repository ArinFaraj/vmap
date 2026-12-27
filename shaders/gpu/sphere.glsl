const float SPHERE_PI = 3.141592653589793;

// The sine of a turns, within a quarter turn. The builtin may be off by a
// two thousandth, which on the globe is three kilometres.
float sine_of(float a) {
  float x = a * 2.0 * SPHERE_PI;
  float x2 = x * x;
  return x * (1.0 - x2 / 6.0 * (1.0 - x2 / 20.0 * (1.0 - x2 / 42.0 * (1.0 - x2 / 72.0 * (1.0 - x2 / 110.0 * (1.0 - x2 / 156.0))))));
}

// Point m of the mercator world on the unit sphere, as MapLibre's
// projectToSphere: the latitude's sine and cosine from exp alone, which keeps
// float precision near the equator.
vec3 sphere_at(vec2 m) {
  float a = m.x - floor(m.x) - 0.5;
  float halfs = floor(a * 2.0 + 0.5);
  float r = a - halfs * 0.5;
  float turned = abs(halfs) > 0.5 ? -1.0 : 1.0;
  float t = exp(SPHERE_PI - m.y * SPHERE_PI * 2.0);
  float d = t * t + 1.0;
  float c = 2.0 * t / d * turned;
  return vec3(sine_of(r) * c, (t * t - 1.0) / d, sine_of(0.25 - abs(r)) * c);
}
