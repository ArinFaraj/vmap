// Up to four bones a corner hangs on: a bone's number and, as its fraction,
// how much of the corner it carries.
in vec4 bones;
// Where the pose of this model begins among the texels, where the next one
// does, and how much of that is mixed in.
in vec4 pose;

uniform PoseInfo {
  // The texels across and down.
  vec4 size;
}
pose_info;

// Three texels a bone: the rows of its matrix.
uniform sampler2D poses;

vec4 pose_texel(float i) {
  float row = floor((i + 0.5) / pose_info.size.x);
  return texture(poses, (vec2(i - row * pose_info.size.x, row) + 0.5) / pose_info.size.xy);
}

void add_bone(float at, float share, inout vec4 x, inout vec4 y, inout vec4 z) {
  x += pose_texel(at) * share;
  y += pose_texel(at + 1.0) * share;
  z += pose_texel(at + 2.0) * share;
}

void pose_of(out vec4 x, out vec4 y, out vec4 z) {
  x = y = z = vec4(0.0);
  float whole = 0.0;
  for (int i = 0; i < 4; i++) {
    float share = fract(bones[i]);
    if (share <= 0.0) continue;
    float at = floor(bones[i]) * 3.0;
    whole += share;
    add_bone(pose.x + at, share * (1.0 - pose.z), x, y, z);
    if (pose.z > 0.0) add_bone(pose.y + at, share * pose.z, x, y, z);
  }
  float part = 1.0 / max(whole, 0.0001);
  x *= part;
  y *= part;
  z *= part;
}

vec3 posed(vec3 p, vec4 x, vec4 y, vec4 z) {
  vec4 at = vec4(p, 1.0);
  return vec3(dot(x, at), dot(y, at), dot(z, at));
}

// Right for a bone that stretches or mirrors too.
vec3 turned(vec3 n, vec4 x, vec4 y, vec4 z) {
  vec3 a = cross(y.xyz, z.xyz);
  vec3 to = vec3(dot(a, n), dot(cross(z.xyz, x.xyz), n), dot(cross(x.xyz, y.xyz), n));
  return to * (dot(a, x.xyz) < 0.0 ? -1.0 : 1.0);
}
