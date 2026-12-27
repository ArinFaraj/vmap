in vec2 corner;
in vec4 clip_x;
in vec4 clip_y;
in vec4 clip_z;
in vec4 clip_w;
in vec3 sun;
in vec3 up;
// How high the model stands over the ground, and how high over the ground its
// shadow is drawn, in the model's own measure; then how many times its size.
in vec3 lift;
#ifdef MOVING
// Its last part is the picture of this model's own pose, below zero without.
in vec4 pose;
#endif

uniform ShadowInfo {
  // The middle of the model's ball, and how far a picture reaches from it.
  vec4 ball;
  // How far the shadow of a metre of height reaches, and how many pictures
  // there are across and down.
  vec4 pictures;
}
shadow_info;

out vec4 v_at;
out float v_next;
#ifdef MOVING
out float v_own;
#endif

const float TURN = 6.28318530718;

vec2 in_picture(vec2 at, float i, vec2 reach) {
  vec2 many = shadow_info.pictures.yz;
  vec2 middle = shadow_info.ball.xz - reach * shadow_info.ball.y;
  vec2 uv = (at - middle) / shadow_info.ball.w * 0.5 + 0.5;
  float row = floor((i + 0.5) / many.x);
  return (vec2(i - row * many.x, row) + uv) / many;
}

// The picture for the sun from side i of all the sides there are.
vec2 from_side(vec2 at, float i) {
  float many = shadow_info.pictures.y * shadow_info.pictures.z;
  i = mod(i, many);
  float angle = i / many * TURN;
  return in_picture(at, i, vec2(cos(angle), sin(angle)) * shadow_info.pictures.x);
}

// A sheet on the ground, whose axes are the model's own once it is level.
void main() {
  vec3 ahead = normalize(vec3(0.0, 0.0, 1.0) - up * up.z + vec3(0.0, 0.0, 0.0001));
  vec3 left = cross(up, ahead);
  vec2 way = vec2(dot(sun, left), dot(sun, ahead));
  float far = length(way);
  way = far > 0.0001 ? way / far : vec2(1.0, 0.0);
  vec2 reach = way * shadow_info.pictures.x;
  vec2 at = shadow_info.ball.xz - reach * shadow_info.ball.y + corner * shadow_info.ball.w;
  float turn = atan(way.y, way.x) / TURN;
  float i = (turn < 0.0 ? turn + 1.0 : turn) * shadow_info.pictures.y * shadow_info.pictures.z;
  v_at = vec4(from_side(at, floor(i)), from_side(at, floor(i) + 1.0));
  v_next = fract(i);
#ifdef MOVING
  v_own = 0.0;
  if (pose.w >= 0.0) {
    v_at.xy = in_picture(at, pose.w, reach);
    v_own = 1.0;
  }
#endif
  at -= reach * lift.x;
  vec3 p = left * at.x + ahead * at.y + up * (lift.y - lift.x);
  gl_Position = clip_x * p.x + clip_y * p.y + clip_z * p.z + clip_w;
}
