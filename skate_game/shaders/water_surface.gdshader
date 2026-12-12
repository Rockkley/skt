shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec4 deep_color : source_color = vec4(0.025, 0.16, 0.22, 1.0);
uniform vec4 shallow_color : source_color = vec4(0.12, 0.42, 0.48, 1.0);
uniform float wave_scale : hint_range(0.05, 2.0) = 0.46;
uniform float wave_speed : hint_range(0.05, 3.0) = 0.72;

varying vec3 local_water_position;

void vertex() {
	local_water_position = VERTEX;
	float wave_a = sin(VERTEX.x * wave_scale + TIME * wave_speed);
	float wave_b = cos(VERTEX.z * wave_scale * 1.35 - TIME * wave_speed * 0.83);
	VERTEX.y += wave_a * 0.045 + wave_b * 0.032;
}

void fragment() {
	float wave = sin(local_water_position.x * wave_scale + TIME * wave_speed)
		* cos(local_water_position.z * wave_scale * 1.2 - TIME * wave_speed * 0.8);
	float crest = smoothstep(0.22, 0.82, wave);
	ALBEDO = mix(deep_color.rgb, shallow_color.rgb, crest * 0.48 + 0.18);
	METALLIC = 0.22;
	ROUGHNESS = 0.19 + crest * 0.07;
	SPECULAR = 0.82;
	EMISSION = shallow_color.rgb * crest * 0.045;
}
