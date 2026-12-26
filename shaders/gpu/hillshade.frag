#include "../slope_light.glsl"

in vec2 v_uv;

// A tile's slopes lit as hillshade.frag lights them: ground.x the latitude in
// radians at the picture's top, .y what a picture's height adds to it and .z
// the opacity; three vectors a light.
uniform ShadeInfo {
  vec4 ground;
  vec4 how;
  vec4 accent;
  vec4 lights[12];
}
shade_info;

uniform sampler2D slopes;
out vec4 frag_color;

void main() {
  vec4 how = shade_info.how;
  vec2 rise = slope_rise(texture(slopes, v_uv), shade_info.ground.x + shade_info.ground.y * v_uv.y);
  vec4 toward = shade_info.lights[0];
  vec4 shadow = shade_info.lights[1];
  vec4 highlight = shade_info.lights[2];
  vec4 color;
  if (how.x < 0.5) {
    color = slope_standard(rise, how, shade_info.accent, toward, shadow, highlight);
  } else {
    rise *= how.y;
    if (how.x < 1.5) {
      color = slope_combined(rise, toward, shadow, highlight);
    } else if (how.x < 2.5) {
      color = slope_igor(rise, toward, shadow, highlight);
    } else {
      color = slope_basic(rise, toward, shadow, highlight);
      if (how.x < 3.5) {
        color += slope_basic(rise, shade_info.lights[3], shade_info.lights[4], shade_info.lights[5]) +
            slope_basic(rise, shade_info.lights[6], shade_info.lights[7], shade_info.lights[8]) +
            slope_basic(rise, shade_info.lights[9], shade_info.lights[10], shade_info.lights[11]);
      }
    }
  }
  frag_color = clamp(color, 0.0, 1.0) * shade_info.ground.z;
}
