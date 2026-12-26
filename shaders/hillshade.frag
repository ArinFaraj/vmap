#version 460 core
// A tile's slopes, lit as MapLibre lights them.
#include <flutter/runtime_effect.glsl>
#include "gpu/slope_light.glsl"

precision highp float;

// The picture's place for a place on the canvas: a scale, then a shift.
uniform vec4 u_place;
// The latitude in radians at the picture's top and what a picture's height
// adds to it, then the opacity.
uniform vec4 u_ground;
uniform vec4 u_how;
uniform vec4 u_accent;
uniform vec4 u_toward_0;
uniform vec4 u_shadow_0;
uniform vec4 u_highlight_0;
uniform vec4 u_toward_1;
uniform vec4 u_shadow_1;
uniform vec4 u_highlight_1;
uniform vec4 u_toward_2;
uniform vec4 u_shadow_2;
uniform vec4 u_highlight_2;
uniform vec4 u_toward_3;
uniform vec4 u_shadow_3;
uniform vec4 u_highlight_3;

uniform sampler2D u_slopes;

out vec4 fragColor;

void main() {
  vec2 at = FlutterFragCoord().xy * u_place.xy + u_place.zw;
  vec2 rise = slope_rise(texture(u_slopes, at), u_ground.x + u_ground.y * at.y);
  vec4 color;
  if (u_how.x < 0.5) {
    color = slope_standard(rise, u_how, u_accent, u_toward_0, u_shadow_0, u_highlight_0);
  } else {
    rise *= u_how.y;
    if (u_how.x < 1.5) {
      color = slope_combined(rise, u_toward_0, u_shadow_0, u_highlight_0);
    } else if (u_how.x < 2.5) {
      color = slope_igor(rise, u_toward_0, u_shadow_0, u_highlight_0);
    } else {
      color = slope_basic(rise, u_toward_0, u_shadow_0, u_highlight_0);
      if (u_how.x < 3.5) {
        color += slope_basic(rise, u_toward_1, u_shadow_1, u_highlight_1) +
            slope_basic(rise, u_toward_2, u_shadow_2, u_highlight_2) +
            slope_basic(rise, u_toward_3, u_shadow_3, u_highlight_3);
      }
    }
  }
  fragColor = clamp(color, 0.0, 1.0) * u_ground.z;
}
