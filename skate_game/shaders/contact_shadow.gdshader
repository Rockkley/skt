shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

uniform vec4 shadow_color : source_color = vec4(0.012, 0.018, 0.022, 1.0);
uniform float opacity : hint_range(0.0, 1.0) = 0.34;

void fragment() {
    vec2 centered = (UV - vec2(0.5)) * 2.0;
    float distance_from_center = length(centered);
    float falloff = 1.0 - smoothstep(0.12, 1.0, distance_from_center);
    ALBEDO = shadow_color.rgb;
    ALPHA = falloff * opacity * shadow_color.a;
}
