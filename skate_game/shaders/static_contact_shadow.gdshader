shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;

uniform vec4 shadow_tint : source_color = vec4(0.035, 0.040, 0.045, 1.0);
uniform float shadow_opacity : hint_range(0.0, 1.0) = 0.42;

void fragment() {
    vec2 centered_uv = (UV - vec2(0.5)) * vec2(1.0, 1.18);
    float radius = length(centered_uv);
    float soft_edge = 1.0 - smoothstep(0.12, 0.50, radius);
    float inner_contact = 1.0 - smoothstep(0.0, 0.22, radius);
    float alpha = (soft_edge * 0.72 + inner_contact * 0.28) * shadow_opacity;
    ALBEDO = shadow_tint.rgb;
    ALPHA = alpha;
}
