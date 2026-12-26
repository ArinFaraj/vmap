in vec3 position;
in vec3 normal;
in vec2 uv;
in vec4 color;
// One model on the map: from its own space to the screen, and the sun, the
// way up and the eye seen from inside that space, so normals need no turning.
in vec4 clip_x;
in vec4 clip_y;
in vec4 clip_z;
in vec4 clip_w;
in vec3 sun;
in vec3 up;
in vec3 eye;
in vec4 tint;
// Its height over the ground in its own measure, and how many times its size.
in vec3 lift;

out vec3 v_normal;
out vec3 v_view;
out vec3 v_sun;
out vec3 v_up;
out vec2 v_uv;
out vec4 v_color;
out float v_height;

void main() {
  gl_Position = clip_x * position.x + clip_y * position.y + clip_z * position.z + clip_w;
  v_normal = normal;
  v_view = eye - position;
  v_sun = sun;
  v_up = up;
  v_uv = uv;
  v_color = color * tint;
  v_height = (dot(position, up) + lift.x) * lift.z;
}
