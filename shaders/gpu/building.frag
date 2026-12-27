in vec4 v_color;
in vec2 v_uv;
in vec4 v_rect;
in vec4 v_sphere;
in vec3 v_camera;
in vec4 v_direct;
out vec4 frag_color;

// The sprite sheet's width and height, and how dark walls get at the ground.
uniform SheetInfo {
  vec4 sheet_size;
}
sheet_info;

uniform sampler2D sprite_sheet;

// The whole numbers i wrapped into size, where mod may give size for zero.
vec2 wrapped(vec2 i, vec2 size) {
  return i - size * floor((i + 0.5) / size);
}

void main() {
  if (v_rect.z < 0.0) {
    discard;
  }
  if (v_sphere.w > 0.5) {
    // Hidden behind the globe: the line from the camera meets the sphere
    // before it reaches this point.
    vec3 d = v_sphere.xyz - v_camera;
    float a = dot(d, d);
    float b = 2.0 * dot(v_camera, d);
    float c = dot(v_camera, v_camera) - 1.0;
    float disc = b * b - 4.0 * a * c;
    if (disc > 0.0) {
      float t = (-b - sqrt(disc)) / (2.0 * a);
      if (t > 0.0 && t < 0.9999) {
        discard;
      }
    }
  }
  // (1 - s)^1.5 is about the share of the ambient light the ground hides.
  float s = 1.0 - clamp(v_direct.w, 0.0, 1.0);
  vec3 lit = mix(v_color.rgb, v_direct.rgb, sheet_info.sheet_size.z * s * sqrt(s));
  if (v_rect.z > 0.0) {
    // Sampled between texels wrapped within the pattern, as MapLibre's
    // atlas pads a pattern with a texel of itself, so the repeat leaves
    // no seam of its neighbours in the sheet.
    vec2 size = v_rect.zw;
    vec2 t = mod(v_uv, size) - 0.5;
    vec2 i0 = floor(t);
    vec2 f = t - i0;
    vec2 a = (v_rect.xy + wrapped(i0, size) + 0.5) / sheet_info.sheet_size.xy;
    vec2 b = (v_rect.xy + wrapped(i0 + 1.0, size) + 0.5) / sheet_info.sheet_size.xy;
    vec4 pattern = mix(
      mix(texture(sprite_sheet, a), texture(sprite_sheet, vec2(b.x, a.y)), f.x),
      mix(texture(sprite_sheet, vec2(a.x, b.y)), texture(sprite_sheet, b), f.x),
      f.y);
    frag_color = pattern * vec4(lit, 1.0) * v_color.a;
    return;
  }
  frag_color = vec4(lit * v_color.a, v_color.a);
}
