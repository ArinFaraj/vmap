uniform BoxInfo {
  mat4 to_clip;
  vec4 color;
  vec4 sun;
}
box_info;

in vec3 position;
in vec3 normal;
out vec4 v_color;

void main() {
  float lit = max(dot(normal, box_info.sun.xyz), 0.0);
  float shade = mix(1.0, lit, box_info.sun.w);
  v_color = vec4(box_info.color.rgb * shade, 1.0);
  gl_Position = box_info.to_clip * vec4(position, 1.0);
}
