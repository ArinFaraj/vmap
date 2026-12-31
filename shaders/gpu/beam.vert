// A spotlight on the ground: a fan of unit corners, x across it from -1 to 1
// and y out from its start, 0 to 1.
uniform BeamInfo {
  mat4 mvp;
  // The way it goes in radians from north, half its angle, and how far it
  // goes in metres, which the matrix takes.
  vec4 fan;
  vec4 color;
}
beam_info;

in vec2 position;
out vec2 v_out;
out vec4 v_color;

void main() {
  float way = beam_info.fan.x + position.x * beam_info.fan.y;
  float far = position.y * beam_info.fan.z;
  v_out = vec2(position.y, 0.0);
  v_color = beam_info.color;
  gl_Position = beam_info.mvp * vec4(sin(way) * far, -cos(way) * far, 0.0, 1.0);
}
