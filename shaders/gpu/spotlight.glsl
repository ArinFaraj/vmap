// A VmapSpotlight over the buildings, all zeros for none. start.xy is where it
// starts, in tile units, start.z its strength and start.w a tile unit in
// metres; ways.xy the way it goes and ways.zw the way the camera looks, both
// across the ground; roof and wall the colours it gives; roof.a how far it goes
// in metres and wall.a half its angle in radians.
//
// ring.x is how far buildings in front of its start sink, ring.y how far they
// all have, and ring.z how much a ring around the start, ring.w metres from
// it, lifts and lights what it passes.
uniform SpotInfo {
  vec4 start;
  vec4 ways;
  vec4 roof;
  vec4 wall;
  vec4 ring;
}
spot;

// How much of the beam's colour the building about [middle] takes at the
// tile's point [at], and how far it jumps up there.
vec2 spotlit_at(vec2 middle, vec2 at) {
  // From the building to where the beam starts, in metres.
  vec2 away = (middle - spot.start.xy) * spot.start.w;
  float beam = 0.0;
  if (spot.start.z > 0.0) {
    float far = length(away);
    float ahead = dot(away, spot.ways.xy);
    float off = acos(clamp(ahead / max(far, 0.01), -1.0, 1.0));
    beam = spot.start.z * clamp((spot.wall.a - off) / (spot.wall.a * 0.42), 0.0, 1.0) *
        clamp((spot.roof.a - far) / (spot.roof.a * 0.576), 0.0, 1.0);
  }
  float jump = 0.0;
  if (spot.ring.z > 0.0) {
    // Up under the ring, and behind it a few bounces that die out. By the
    // vertex and not the middle of the building, which is another one in each
    // of the tiles that it is on: its parts would come apart.
    float off = (length((at - spot.start.xy) * spot.start.w) - spot.ring.w) / 26.0;
    float up = exp(-off * off);
    jump = spot.ring.z * (off > 0.0 ? up : exp(off * 0.75) * cos(off * 2.4));
    beam = max(beam, spot.ring.z * up);
  }
  return vec2(beam, jump);
}

// The colour the [beam] gives a roof or a wall, and how much of it.
vec4 shine_of(bool roof, float beam) {
  return roof ? vec4(spot.roof.rgb, beam * 0.8) : vec4(spot.wall.rgb, beam * 0.75);
}

// How much of its height the building about [middle] keeps, jumping [jump].
float stands_by(vec2 middle, float jump) {
  float stands = 1.0;
  if (spot.ring.x > 0.0) {
    // What stands between the camera and the start of the beam hides it.
    vec2 away = (middle - spot.start.xy) * spot.start.w;
    float ahead = dot(away, spot.ways.zw);
    float aside = abs(away.x * spot.ways.w - away.y * spot.ways.z);
    stands = 1.0 - 0.72 * spot.ring.x * (1.0 - smoothstep(14.0, 28.0, aside)) *
        smoothstep(-78.0, -58.0, ahead) * (1.0 - smoothstep(4.0, 14.0, ahead));
  }
  return stands * max(1.0 - spot.ring.y + jump, 0.0);
}
