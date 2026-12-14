shader_type spatial;
render_mode unshaded, cull_disabled;

uniform vec4 base_color : source_color = vec4(0.025, 0.04, 0.055, 1.0);
uniform vec4 glow_color : source_color = vec4(0.2, 0.95, 0.82, 1.0);
uniform float emission_energy : hint_range(0.0, 12.0, 0.1) = 3.6;
uniform float pulse_speed : hint_range(0.1, 8.0, 0.1) = 2.2;
uniform float pulse_amount : hint_range(0.0, 0.8, 0.01) = 0.18;

void fragment() {
	float wave = 0.5 + 0.5 * sin(TIME * pulse_speed);
	float pulse = 1.0 - pulse_amount * wave;
	ALBEDO = base_color.rgb;
	EMISSION = glow_color.rgb * emission_energy * pulse;
	ROUGHNESS = 0.28;
}
