// Less than a step of an eight bit colour, so that a dark sky shows no rings.
float dither() {
  highp vec2 at = gl_FragCoord.xy;
  return (fract(52.9829189 * fract(dot(at, vec2(0.06711056, 0.00583715)))) - 0.5) / 255.0;
}
