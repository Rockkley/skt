shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec4 base_tone : source_color = vec4(0.42, 0.45, 0.44, 1.0);
uniform float detail_strength : hint_range(0.0, 1.5) = 0.82;
uniform float world_scale : hint_range(0.05, 4.0) = 1.0;
varying vec3 world_position;

float hash31(vec3 p) {
    p = fract(p * 0.1031);
    p += dot(p, p.yxz + 33.33);
    return fract((p.x + p.y) * p.z);
}

float noise3(vec3 p) {
    vec3 i = floor(p);
    vec3 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    float n000 = hash31(i + vec3(0.0, 0.0, 0.0));
    float n100 = hash31(i + vec3(1.0, 0.0, 0.0));
    float n010 = hash31(i + vec3(0.0, 1.0, 0.0));
    float n110 = hash31(i + vec3(1.0, 1.0, 0.0));
    float n001 = hash31(i + vec3(0.0, 0.0, 1.0));
    float n101 = hash31(i + vec3(1.0, 0.0, 1.0));
    float n011 = hash31(i + vec3(0.0, 1.0, 1.0));
    float n111 = hash31(i + vec3(1.0, 1.0, 1.0));
    float nx00 = mix(n000, n100, f.x);
    float nx10 = mix(n010, n110, f.x);
    float nx01 = mix(n001, n101, f.x);
    float nx11 = mix(n011, n111, f.x);
    return mix(mix(nx00, nx10, f.y), mix(nx01, nx11, f.y), f.z);
}

void vertex() {
    world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
    vec3 p = world_position * world_scale;
    float broad = noise3(p * vec3(0.24, 0.8, 0.24));
    float aggregate = noise3(p * vec3(8.0, 24.0, 8.0));
    float fine_grain = noise3(p * vec3(34.0, 72.0, 34.0));
    float pits = smoothstep(0.72, 0.94, noise3(p * vec3(27.0, 66.0, 27.0)));
    vec2 tile = p.xz * 0.34;
    vec2 edge_distance = abs(fract(tile) - vec2(0.5));
    float joint = smoothstep(0.485, 0.499, max(edge_distance.x, edge_distance.y));
    float tonal = 0.78 + broad * 0.20 + aggregate * 0.11 + fine_grain * 0.045 - pits * 0.13;
    tonal *= 1.0 - joint * 0.095;
    ALBEDO = base_tone.rgb * tonal * detail_strength;
    ROUGHNESS = 0.91 - aggregate * 0.035;
    METALLIC = 0.0;
    SPECULAR = 0.18;
}
