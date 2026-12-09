shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;

// ==============================================================================
// Stylized 2D Cel-Shading + Normal Map + Height Cutaway (Cách 1 — Survival Heroes)
// Gắn kết hợp với hut_outline.gdshader ở mục Next Pass để có viền mực 2D!
// ==============================================================================

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float normal_scale : hint_range(0.0, 2.0) = 0.85;
uniform vec4 albedo_color : source_color = vec4(1.0);

// --- Cel-Shading (Phong cách 2D Game Art) ---
uniform float cel_threshold : hint_range(0.0, 1.0) = 0.42;
uniform float cel_smoothness : hint_range(0.005, 0.25) = 0.06;
uniform vec3 shadow_tint : source_color = vec3(0.56, 0.44, 0.38);
uniform vec3 highlight_tint : source_color = vec3(1.08, 1.03, 0.94);
uniform float rim_strength : hint_range(0.0, 1.0) = 0.22;
uniform vec3 rim_color : source_color = vec3(1.0, 0.88, 0.65);

// --- Cắt tường & ẩn mái Cách 1 (Height Cutaway) ---
uniform float fade_amount : hint_range(0.0, 1.0) = 0.0;
// Walls / Door_L / Door_R: 0.85 | Roof: -1.0
uniform float cut_height = 0.85;
uniform float fade_softness = 0.22;
uniform vec3 cut_rim_color : source_color = vec3(0.14, 0.09, 0.06);
uniform float cut_rim_thickness = 0.065;

varying float local_y;

float bayer4x4(vec2 pos) {
	int x = int(mod(pos.x, 4.0));
	int y = int(mod(pos.y, 4.0));
	int index = y * 4 + x;
	const float m[16] = float[16](
		0.0,  8.0,  2.0, 10.0,
		12.0, 4.0, 14.0,  6.0,
		3.0, 11.0,  1.0,  9.0,
		15.0, 7.0, 13.0,  5.0
	);
	return (m[index] + 0.5) / 16.0;
}

void vertex() {
	local_y = VERTEX.y;
}

void fragment() {
	vec4 tex = texture(albedo_texture, UV) * albedo_color;

	if (fade_amount > 0.001) {
		float above_cut = smoothstep(cut_height, cut_height + fade_softness, local_y);
		if (above_cut * fade_amount > bayer4x4(FRAGCOORD.xy)) {
			discard;
		}
		if (cut_height > 0.0) {
			float rim = smoothstep(cut_height - cut_rim_thickness, cut_height, local_y)
				* (1.0 - smoothstep(cut_height, cut_height + 0.03, local_y));
			tex.rgb = mix(tex.rgb, cut_rim_color, rim * fade_amount * 0.9);
		}
	}

	if (!FRONT_FACING) {
		tex.rgb *= 0.62;
	}

	ALBEDO = tex.rgb;
	NORMAL_MAP = texture(normal_texture, UV).rgb;
	NORMAL_MAP_DEPTH = normal_scale;
	ROUGHNESS = 0.88;
	SPECULAR = 0.08;
}

void light() {
	float ndotl = dot(NORMAL, LIGHT) * 0.5 + 0.5;
	float lit = smoothstep(cel_threshold - cel_smoothness, cel_threshold + cel_smoothness, ndotl * ATTENUATION);
	vec3 band_color = mix(shadow_tint, highlight_tint, lit);

	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 rim = rim_color * fresnel * lit * rim_strength;

	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * band_color * 0.88 + rim;
}
