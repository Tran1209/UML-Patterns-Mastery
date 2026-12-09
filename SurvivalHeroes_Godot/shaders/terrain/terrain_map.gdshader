shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;

uniform sampler2D map_albedo : source_color, filter_linear_mipmap;
uniform sampler2D road_mask : filter_linear_mipmap;
uniform sampler2D water_mask : filter_linear_mipmap;
uniform sampler2D heightmap : filter_linear_mipmap;

uniform vec3 road_tint : source_color = vec3(0.32, 0.36, 0.44);
uniform vec3 water_deep : source_color = vec3(0.08, 0.28, 0.46);
uniform vec3 water_foam : source_color = vec3(0.22, 0.56, 0.78);

void fragment() {
	vec3 base_col = texture(map_albedo, UV).rgb;
	float road = texture(road_mask, UV).r;
	float water = texture(water_mask, UV).r;

	// Pha nhẹ lớp đường lát đá cho sắc nét ở góc nhìn gần 3D Isometric
	vec3 col = mix(base_col, mix(base_col, road_tint, 0.45), smoothstep(0.3, 0.75, road));

	// Hiệu ứng sóng nước nhẹ trên các vùng sông hồ bóc tách từ water_mask.png
	float wave = sin(UV.x * 160.0 + TIME * 2.2) * cos(UV.y * 160.0 - TIME * 1.7) * 0.5 + 0.5;
	vec3 water_col = mix(water_deep, water_foam, wave * 0.45);
	float w_factor = smoothstep(0.35, 0.75, water);

	ALBEDO = mix(col, water_col, w_factor * 0.85);
	ROUGHNESS = mix(0.88, 0.18, w_factor);
	METALLIC = mix(0.02, 0.15, w_factor);
}
