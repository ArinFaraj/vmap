uniform FogPlace {
  // Clip space of the quad's far left corner and depth, the way to its far
  // right corner, and the way to its near left corner and depth.
  vec4 corner;
  vec4 across;
  vec4 down;
  // The same quad before the camera's roll: its left and top in clip space,
  // then its width and height.
  vec4 flat_clip;
  // MapLibre's fog depth on flat ground at the far edge and at the near one.
  vec4 depth;
}
fog_place;

in vec2 position;

out highp vec3 v_place;

void main() {
  float s = position.x * 0.5 + 0.5;
  float t = 0.5 - position.y * 0.5;
  v_place = vec3(
    fog_place.flat_clip.xy + vec2(s, t) * fog_place.flat_clip.zw,
    mix(fog_place.depth.x, fog_place.depth.y, t)
  );
  gl_Position = vec4(fog_place.corner.xyz + fog_place.across.xyz * s + fog_place.down.xyz * t, 1.0);
}
