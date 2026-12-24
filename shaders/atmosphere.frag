#version 460 core
// MapLibre's atmosphere.fragment.glsl, after https://github.com/wwwtyro/glsl-atmosphere.
#include <flutter/runtime_effect.glsl>

precision highp float;

uniform vec2 u_size;
uniform vec3 u_ray_x;
uniform vec3 u_ray_y;
uniform vec3 u_ray_origin;
uniform vec3 u_sun_pos;
uniform vec3 u_globe_position;
uniform float u_globe_radius;
uniform float u_atmosphere_blend;
// 1 for an even, thin blue rim in place of the air the sun lights.
uniform float u_thin;

out vec4 fragColor;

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

void main() {
    vec2 at = FlutterFragCoord().xy / u_size;
    vec3 view_direction = u_ray_x * (at.x * 2.0 - 1.0) + u_ray_y * (1.0 - at.y * 2.0) + u_ray_origin;
    vec3 scale_camera_pos = -u_globe_position * EARTH_RADIUS / u_globe_radius;
    if (u_thin > 0.5) {
        vec3 ray = normalize(view_direction);
        float along = max(dot(ray, u_globe_position), 0.0);
        float off = sqrt(max(dot(u_globe_position, u_globe_position) - along * along, 0.0)) / u_globe_radius;
        float air = off > 1.0 ? exp((1.0 - off) * 38.0) : 0.12 + 0.88 * pow(off, 26.0);
        vec3 blue = mix(vec3(0.20, 0.45, 0.95), vec3(0.72, 0.88, 1.0), air * air);
        fragColor = vec4(blue, 1.0) * air * 0.85 * u_atmosphere_blend;
        return;
    }
    vec4 color = atmosphere(
        normalize(view_direction),
        scale_camera_pos,
        u_sun_pos,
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
    fragColor = vec4(color.rgb, 1.0 - color.a) * u_atmosphere_blend;
}
