in vec2 v_uv;

// MapLibre's atmosphere.fragment.glsl, after https://github.com/wwwtyro/glsl-atmosphere.
uniform AirInfo {
  vec4 ray_x;
  vec4 ray_y;
  vec4 ray_origin;
  // The way to the sun.
  vec4 sun;
  // The globe's middle as the camera sees it, and its radius.
  vec4 globe;
  // How much of the air shows, 1 for an even, thin blue rim in place of the
  // air the sun lights, and the screen's size in logical pixels.
  vec4 air;
  // The cosine and sine of the camera's roll, and the point it turns about.
  vec4 roll;
  // As in globe_sky.frag: x how far to the sides the edge is known. y: how
  // much of the thin rim's blue lies over all of the ground.
  vec4 edge;
  vec4 angles[8];
}
air_info;

#define EDGE_GLOBE air_info.globe
#define EDGE_SPAN air_info.edge.x
#define EDGE_ANGLES air_info.angles
#include "globe_edge.glsl"
#include "dither.glsl"

out vec4 frag_color;

const float PI = 3.141592653589793;
const int iSteps = 5;
const int jSteps = 3;
const float EARTH_RADIUS = 6371e3;
const float ATMOS_RADIUS = 6471e3;

vec2 rsi(vec3 r0, vec3 rd, float sr) {
    float a = dot(rd, rd);
    float b = 2.0 * dot(rd, r0);
    float c = dot(r0, r0) - (sr * sr);
    float d = (b * b) - 4.0 * a * c;
    if (d < 0.0) return vec2(1e5, -1e5);
    return vec2((-b - sqrt(d)) / (2.0 * a), (-b + sqrt(d)) / (2.0 * a));
}

vec4 atmosphere(vec3 r, vec3 r0, vec3 pSun, float iSun, float rPlanet, float rAtmos, vec3 kRlh, float kMie, float shRlh, float shMie, float g) {
    pSun = normalize(pSun);
    r = normalize(r);
    vec2 p = rsi(r0, r, rAtmos);
    if (p.x > p.y) {
        return vec4(0.0, 0.0, 0.0, 1.0);
    }
    if (p.x < 0.0) {
        p.x = 0.0;
    }
    vec2 p2 = rsi(r0, r, rPlanet);
    if (p2.x <= p2.y && p2.x > 0.0) {
        p.y = min(p.y, p2.x);
    }
    float iStepSize = (p.y - p.x) / float(iSteps);
    float iTime = p.x + iStepSize * 0.5;
    vec3 totalRlh = vec3(0.0);
    vec3 totalMie = vec3(0.0);
    float iOdRlh = 0.0;
    float iOdMie = 0.0;
    float mu = dot(r, pSun);
    float mumu = mu * mu;
    float gg = g * g;
    float pRlh = 3.0 / (16.0 * PI) * (1.0 + mumu);
    float pMie = 3.0 / (8.0 * PI) * ((1.0 - gg) * (mumu + 1.0)) / (pow(1.0 + gg - 2.0 * mu * g, 1.5) * (2.0 + gg));
    for (int i = 0; i < iSteps; i++) {
        vec3 iPos = r0 + r * iTime;
        float iHeight = length(iPos) - rPlanet;
        float odStepRlh = exp(-iHeight / shRlh) * iStepSize;
        float odStepMie = exp(-iHeight / shMie) * iStepSize;
        iOdRlh += odStepRlh;
        iOdMie += odStepMie;
        float jStepSize = rsi(iPos, pSun, rAtmos).y / float(jSteps);
        float jTime = jStepSize * 0.5;
        float jOdRlh = 0.0;
        float jOdMie = 0.0;
        for (int j = 0; j < jSteps; j++) {
            vec3 jPos = iPos + pSun * jTime;
            float jHeight = length(jPos) - rPlanet;
            jOdRlh += exp(-jHeight / shRlh) * jStepSize;
            jOdMie += exp(-jHeight / shMie) * jStepSize;
            jTime += jStepSize;
        }
        vec3 attn = exp(-(kMie * (iOdMie + jOdMie) + kRlh * (iOdRlh + jOdRlh)));
        totalRlh += odStepRlh * attn;
        totalMie += odStepMie * attn;
        iTime += iStepSize;
    }
    float opacity = exp(-(length(kRlh) * length(totalRlh) + kMie * length(totalMie)));
    vec3 color = iSun * (pRlh * kRlh * totalRlh + pMie * kMie * totalMie);
    return vec4(color, opacity);
}

// Stars at rest behind the globe, a pixel or two wide.
float stars(vec2 at) {
    vec2 cell = floor(at / 22.0);
    vec3 p = fract(vec3(cell.xyx) * vec3(0.1031, 0.1030, 0.0973));
    p += dot(p, p.yzx + 33.33);
    vec3 roll = fract((p.xxy + p.yzz) * p.zyx);
    float bright = max(roll.z - 0.5, 0.0) / 0.5;
    float d = length(at - (cell + 0.15 + roll.xy * 0.7) * 22.0);
    return bright * bright * (1.0 - smoothstep(0.3, 0.8 + bright * 0.7, d));
}

void main() {
    vec3 u_ray_x = air_info.ray_x.xyz;
    vec3 u_ray_y = air_info.ray_y.xyz;
    vec3 u_globe_position = air_info.globe.xyz;
    float u_globe_radius = air_info.globe.w;
    float u_atmosphere_blend = air_info.air.x;
    vec2 size = air_info.air.zw;
    vec2 off_middle = v_uv * size - air_info.roll.zw;
    vec2 coord = mat2(air_info.roll.xy, -air_info.roll.y, air_info.roll.x) * off_middle + air_info.roll.zw;
    vec2 at = coord / size;
    vec3 view_direction = u_ray_x * (at.x * 2.0 - 1.0) + u_ray_y * (1.0 - at.y * 2.0) + air_info.ray_origin.xyz;
    if (air_info.edge.x > 0.0) {
        highp float past;
        view_direction = as_on_globe(normalize(view_direction), past);
    }
    vec3 scale_camera_pos = -u_globe_position * EARTH_RADIUS / u_globe_radius;
    if (air_info.air.y > 0.5) {
        vec3 ray = normalize(view_direction);
        float along = max(dot(ray, u_globe_position), 0.0);
        float off = sqrt(max(dot(u_globe_position, u_globe_position) - along * along, 0.0)) / u_globe_radius;
        float air = off > 1.0 ? exp((1.0 - off) * 38.0) : mix(pow(off, 26.0), 1.0, air_info.edge.y);
        vec3 blue = mix(vec3(0.20, 0.45, 0.95), vec3(0.72, 0.88, 1.0), air * air);
        frag_color = vec4(blue, 1.0) * air * 0.85 * u_atmosphere_blend;
        if (off > 1.0) {
            float star = stars(coord) * (1.0 - air) * u_atmosphere_blend;
            frag_color += vec4(0.85, 0.92, 1.0, 1.0) * star * 0.9;
        } else {
            // The side away from the light, at the lower right.
            vec3 aside = (ray * along - u_globe_position) / u_globe_radius;
            float lee = smoothstep(-0.1, 1.0, dot(aside, normalize(u_ray_x) - normalize(u_ray_y)) * 0.7071);
            // From close by the whole view is one side of it.
            lee *= smoothstep(1.3, 2.6, length(u_globe_position) / u_globe_radius);
            frag_color += vec4(0.01, 0.03, 0.10, 1.0) * lee * 0.42 * (1.0 - frag_color.a) * u_atmosphere_blend;
        }
        frag_color.rgb += dither() * min(frag_color.a * 20.0, 1.0);
        return;
    }
    vec4 color = atmosphere(
        normalize(view_direction),
        scale_camera_pos,
        air_info.sun.xyz,
        22.0,
        EARTH_RADIUS,
        ATMOS_RADIUS,
        vec3(5.5e-6, 13.0e-6, 22.4e-6),
        21e-6,
        8e3,
        1.2e3,
        0.758
    );
    color.rgb = 1.0 - exp(-1.0 * color.rgb);
    color = pow(color, vec4(1.0 / 2.2));
    float alpha = max(1.0 - color.a, max(color.r, max(color.g, color.b)));
    frag_color = vec4(color.rgb, alpha) * u_atmosphere_blend;
}
