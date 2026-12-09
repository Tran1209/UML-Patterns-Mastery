shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec4 deep_color : source_color = vec4(0.05, 0.28, 0.48, 0.92);
uniform vec4 shallow_color : source_color = vec4(0.14, 0.58, 0.78, 0.88);
uniform vec4 foam_color : source_color = vec4(0.75, 0.95, 1.0, 0.95);
uniform float wave_speed : hint_range(0.2, 4.0) = 1.6;

void vertex() {
	float w1 = sin(VERTEX.x * 0.75 + TIME * wave_speed) * 0.06;
	float w2 = cos(VERTEX.z * 1.15 - TIME * wave_speed * 0.8) * 0.04;
	VERTEX.y += w1 + w2;
}

void fragment() {
	float ripple = sin(UV.x * 28.0 + TIME * wave_speed * 1.4 + sin(UV.y * 12.0)) * 0.5 + 0.5;
	float glint = pow(sin(UV.x * 46.0 - TIME * 2.2) * cos(UV.y * 20.0 + TIME * 1.5) * 0.5 + 0.5, 4.0);
	vec3 col = mix(deep_color.rgb, shallow_color.rgb, ripple * 0.65);
	col = mix(col, foam_color.rgb, glint * 0.45);
	ALBEDO = col;
	ROUGHNESS = 0.14;
	METALLIC = 0.12;
	ALPHA = 0.92;
}
