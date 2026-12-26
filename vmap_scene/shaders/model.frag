in vec3 v_normal;
in vec3 v_view;
in vec3 v_sun;
in vec3 v_up;
in vec2 v_uv;
in vec4 v_color;
in float v_height;

uniform SceneInfo {
  // Linear light: the sun's, the sky's and what the ground throws back.
  vec4 sun_light;
  vec4 sky_light;
  vec4 ground_light;
  // The lamps of the street, which light what is low.
  vec4 street_light;
}
scene_info;

uniform MaterialInfo {
  // Linear, with opacity.
  vec4 base;
  // Linear; w is 1 for a material no light falls on.
  vec4 emissive;
  // Metalness, roughness, the alpha below which nothing is drawn, and 1 where
  // both sides are seen.
  vec4 how;
  // 1 for a material that is always whole, and how much of its occlusion
  // texture counts.
  vec4 more;
}
material_info;

uniform sampler2D base_map;
uniform sampler2D surface_map;
uniform sampler2D emissive_map;

out vec4 frag_color;

vec3 linear(vec3 color) {
  return pow(color, vec3(2.2));
}

vec3 light_from(vec3 way, vec3 up) {
  return mix(scene_info.ground_light.rgb, scene_info.sky_light.rgb, dot(way, up) * 0.5 + 0.5) +
      scene_info.street_light.rgb * exp(-max(v_height, 0.0) / 8.0);
}

void main() {
  vec4 painted = texture(base_map, v_uv);
  vec4 base = vec4(linear(painted.rgb), painted.a) * v_color * material_info.base;
  if (base.a < material_info.how.z) discard;
  float alpha = max(clamp(base.a, 0.0, 1.0), material_info.more.x);
  vec3 lit = base.rgb;
  if (material_info.emissive.w < 0.5) {
    vec3 n = normalize(v_normal), v = normalize(v_view), up = normalize(v_up);
    vec3 l = normalize(v_sun);
    if (material_info.how.w > 0.5 && dot(n, v) < 0.0) n = -n;
    vec3 surface = texture(surface_map, v_uv).rgb;
    float metal = clamp(material_info.how.x * surface.b, 0.0, 1.0);
    float rough = clamp(material_info.how.y * surface.g, 0.08, 1.0);
    float open = mix(1.0, surface.r, material_info.more.y);
    vec3 diffuse = base.rgb * (1.0 - metal);
    vec3 shine = mix(vec3(0.04), base.rgb, metal);
    float nl = max(dot(n, l), 0.0);
    float nv = max(dot(n, v), 0.001);
    vec3 h = normalize(l + v);
    float nh = max(dot(n, h), 0.0), vh = max(dot(v, h), 0.0);
    // GGX, with Schlick's shadowing and Fresnel.
    float a = rough * rough;
    float a2 = a * a;
    float d = nh * nh * (a2 - 1.0) + 1.0;
    float k = a * 0.5;
    float seen = 0.25 / ((nl * (1.0 - k) + k) * (nv * (1.0 - k) + k));
    vec3 fresnel = shine + (1.0 - shine) * pow(1.0 - vh, 5.0);
    vec3 glint = fresnel * min(a2 / (d * d) * seen, 8.0);
    // What a surface of this roughness throws back of the light all round it,
    // as Karis fits it.
    vec4 r = rough * vec4(-1.0, -0.0275, -0.572, 0.022) + vec4(1.0, 0.0425, 1.04, -0.04);
    float a004 = min(r.x * r.x, exp2(-9.28 * nv)) * r.x + r.y;
    vec3 around = shine * (-1.04 * a004 + r.z) + 1.04 * a004 + r.w;
    lit = (diffuse + glint) * scene_info.sun_light.rgb * nl +
        (diffuse * light_from(n, up) + around * light_from(reflect(-v, n), up)) * open;
    lit += material_info.emissive.rgb * linear(texture(emissive_map, v_uv).rgb);
  }
  frag_color = vec4(pow(clamp(lit, 0.0, 1.0), vec3(1.0 / 2.2)), 1.0) * alpha;
}
