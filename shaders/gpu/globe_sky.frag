in vec2 v_uv;

// MapLibre's sky.fragment.glsl, in logical pixels from the top.
uniform SkyInfo {
  vec4 ray_x;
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
  // horizon, for ground lower than the map's middle ends short of it.
  vec4 screen;
  // The cosine and sine of the camera's roll, and the point it turns about.
  vec4 roll;
}
sky_info;

out vec4 frag_color;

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
    float blend = sky_info.sky.x - coord.y;
    float opacity = 1.0;
    if (u_sky_blend > 0.0) {
        vec3 ray = normalize(view_direction);
        float globe_distance = length(u_globe_position);
        float angle_to_globe_center = acos(clamp(dot(ray, u_globe_position) / globe_distance, -1.0, 1.0));
        float horizon_angle = asin(min(u_globe_radius / globe_distance, 1.0));
        blend = mix(blend, (angle_to_globe_center - horizon_angle) * sky_info.ray_origin.w + 1.0, u_sky_blend);
        float closest_approach = max(dot(ray, u_globe_position), 0.0);
        float lowest_altitude = sqrt(max(globe_distance * globe_distance - closest_approach * closest_approach, 0.0)) - u_globe_radius;
        float atmosphere_height = u_globe_radius * ATMOSPHERE_HEIGHT_TO_GLOBE_RADIUS;
        float inside_atmosphere = 1.0 - smoothstep(atmosphere_height, 10.0 * atmosphere_height, globe_distance - u_globe_radius);
        float through_atmosphere = 1.0 - smoothstep(0.0, atmosphere_height, lowest_altitude);
        opacity = inside_atmosphere * through_atmosphere * (1.0 - sky_info.sky.w);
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
        color = sky_info.low * pow(1.0 - u_sky_blend, 8.0);
    }
    frag_color = color * mix(1.0, opacity, u_sky_blend);
}
