in vec2 v_uv;
in float v_above;

// MapLibre's sky.fragment.glsl, in logical pixels from the top.
uniform SkyInfo {
  // w: the cosine of how far from straight down all is ground, 2 for nowhere.
  vec4 ray_x;
  // w: one over how far the flat map's horizon is above the middle.
  vec4 ray_y;
  // w: how far the camera is from the middle of the screen.
  vec4 ray_origin;
  // The globe's middle as the camera sees it, and its radius.
  vec4 globe;
  vec4 top;
  vec4 low;
  // Where the flat map's horizon is, how far above it the lower colour
  // reaches, how much of a globe the map is, and how much of the air shows.
  vec4 sky;
  // The screen's size, and 1 where the lower colour goes on below the
  // horizon, for ground lower than the map's middle ends short of it. w is 1
  // where the sky is laid over the ground, with the haze before it, and a half
  // where it covers only the ground past the edge.
  vec4 screen;
  // The cosine and sine of the camera's roll, and the point it turns about.
  vec4 roll;
  // The haze: its colour, and how much of it there is.
  vec4 haze;
  // How far to the sides the edge is known, and between which distances the
  // haze thickens, in camera distances. w is 1 where the sky is opaque.
  vec4 edge;
  // The ball that bends as the ground does: its middle in view space, and the
  // square of the way to where it is touched.
  vec4 ball;
  // globe_edge.glsl's angles.
  vec4 angles[8];
}
sky_info;

#define EDGE_GLOBE sky_info.globe
#define EDGE_SPAN sky_info.edge.x
#define EDGE_ANGLES sky_info.angles
#include "globe_edge.glsl"
#include "dither.glsl"

out vec4 frag_color;

const vec3 SPACE = vec3(6.0, 10.0, 26.0) / 255.0;
const float ATMOSPHERE_HEIGHT_TO_GLOBE_RADIUS = 100000.0 / 6371000.0;

void main() {
    vec3 u_globe_position = sky_info.globe.xyz;
    float u_globe_radius = sky_info.globe.w;
    float u_sky_horizon_blend = sky_info.sky.y;
    float u_sky_blend = sky_info.sky.z;
    vec2 size = sky_info.screen.xy;
    vec2 off_middle = v_uv * size - sky_info.roll.zw;
    vec2 coord = mat2(sky_info.roll.xy, -sky_info.roll.y, sky_info.roll.x) * off_middle + sky_info.roll.zw;
    vec2 at = coord / size;
    vec3 view_direction = sky_info.ray_x.xyz * (at.x * 2.0 - 1.0) + sky_info.ray_y.xyz * (1.0 - at.y * 2.0) + sky_info.ray_origin.xyz;
    highp float blend = sky_info.sky.x - coord.y;
    float opacity = 1.0;
    highp vec3 ray = normalize(view_direction);
    highp float d = sky_info.ray_origin.w;
    highp float globe_distance = length(u_globe_position);
    float atmosphere_height = u_globe_radius * ATMOSPHERE_HEIGHT_TO_GLOBE_RADIUS;
    float inside_atmosphere = (1.0 - smoothstep(atmosphere_height, 10.0 * atmosphere_height, globe_distance - u_globe_radius)) * (1.0 - sky_info.sky.w);
    // Well inside the edge all is ground.
    if (dot(ray, u_globe_position) > sky_info.ray_x.w * globe_distance) {
        blend = -1.0;
        opacity = inside_atmosphere;
    } else if (u_sky_blend > 0.0) {
        highp float past;
        highp vec3 as_if = as_on_globe(ray, past);
        highp float above = past * d;
        if (sky_info.edge.x > 0.0) {
            // On the flat map the sky is as high as the screen has it.
            highp float up = atan(ray.y, -ray.z);
            highp float turn = clamp(past, -1.2, 1.2);
            highp float flat_above = d * sin(turn) / max(cos(up) * cos(up - turn), 0.05);
            blend = mix(flat_above, above, u_sky_blend) + 1.0;
        } else {
            blend = mix(blend, above + 1.0, u_sky_blend);
        }
        highp float closest_approach = max(dot(as_if, u_globe_position), 0.0);
        highp float lowest_altitude = sqrt(max(globe_distance * globe_distance - closest_approach * closest_approach, 0.0)) - u_globe_radius;
        float through_atmosphere = 1.0 - smoothstep(0.0, atmosphere_height, lowest_altitude);
        opacity = inside_atmosphere * through_atmosphere;
    }
    vec4 color = vec4(0.0);
    if (blend > 0.0) {
        if (blend < u_sky_horizon_blend) {
            color = mix(sky_info.top, sky_info.low, pow(1.0 - blend / u_sky_horizon_blend, 2.0));
        } else {
            color = sky_info.top;
        }
    } else if (sky_info.screen.z > 0.5) {
        // Late, as past the rim of what is still a globe is space.
        color = sky_info.low * (sky_info.edge.w > 0.5 ? 1.0 : pow(1.0 - u_sky_blend, 8.0));
    }
    color *= mix(1.0, opacity, u_sky_blend);
    if (sky_info.screen.w < 0.25) {
        frag_color = color;
        return;
    }
    vec4 sky = vec4(color.rgb + SPACE * (1.0 - color.a), 1.0);
    if (sky_info.screen.w < 0.75) {
        frag_color = sky * (v_above > 0.5 ? clamp(blend - 0.5, 0.0, 1.0) : 1.0);
        return;
    }
    highp float toward = dot(ray, sky_info.ball.xyz);
    highp float touches = max(toward * toward - sky_info.ball.w, 0.0);
    highp float far = sky_info.ball.w / max(toward + sqrt(touches), 1e-3) * -ray.z / d;
    float t = toward <= 0.0 ? 1.0 : clamp((far - sky_info.edge.y) / (sky_info.edge.z - sky_info.edge.y), 0.0, 1.0);
    float thick = t * t * (3.0 - 2.0 * t) * sky_info.haze.a;
    vec4 haze = vec4(sky_info.haze.rgb, 1.0) * thick;
    // Over the flat map's horizon it thins out as in light.frag.
    float left = exp(3.0 * min(1.0 - (sky_info.roll.w - coord.y) * sky_info.ray_y.w, 0.0));
    sky.rgb = mix(sky.rgb, sky_info.haze.rgb, left * pow(sky_info.haze.a, 4.0));
    float outside = clamp(blend - 0.5, 0.0, 1.0);
    frag_color = mix(haze, sky, outside);
    frag_color.rgb += dither() * frag_color.a;
}
