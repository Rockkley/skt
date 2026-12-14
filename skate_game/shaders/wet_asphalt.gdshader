shader_type spatial;
render_mode cull_back;

uniform vec4 asphalt_color : source_color = vec4(0.12, 0.16, 0.18, 1.0);
uniform vec4 puddle_color : source_color = vec4(0.035, 0.065, 0.08, 1.0);
uniform float wetness : hint_range(0.0, 1.0, 0.01) = 0.82;
uniform float puddle_scale : hint_range(1.0, 24.0, 0.5) = 8.5;
uniform float ripple_speed : hint_range(0.0, 3.0, 0.05) = 0.48;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
	vec2 uv = UV * puddle_scale;
	float noise_value = value_noise(uv + vec2(TIME * ripple_speed * 0.08, -TIME * ripple_speed * 0.05));
	float ripple = 0.5 + 0.5 * sin((uv.x * 1.7 + uv.y * 0.9) + TIME * ripple_speed);
	float puddle_mask = smoothstep(0.38, 0.72, noise_value + ripple * 0.10);
	float reflection_strength = puddle_mask * wetness;
	ALBEDO = mix(asphalt_color.rgb, puddle_color.rgb, reflection_strength * 0.72);
	ROUGHNESS = mix(0.78, 0.075, reflection_strength);
	METALLIC = mix(0.02, 0.28, reflection_strength);
	SPECULAR = mix(0.35, 0.95, reflection_strength);
}
