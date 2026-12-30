shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;

// Interior floor shader for the 106 Solmourne buildings (GL Compatibility safe).
// floor_style: 0 = Weathered Timber Planks, 1 = Carved Stone Flagstones, 2 = Sanctuary/Citadel Grand Tiles
uniform int floor_style : hint_range(0, 2) = 1;
uniform vec3 primary_color : source_color = vec3(0.30, 0.28, 0.26);
uniform vec3 accent_color : source_color = vec3(0.22, 0.20, 0.19);
uniform float normal_strength : hint_range(0.0, 2.0) = 0.75;
uniform vec2 floor_half_size = vec2(6.0, 6.0);
uniform bool floor_is_round = false;
uniform float edge_ao_strength : hint_range(0.0, 0.7) = 0.35;

// Optional drop-in PBR floor textures (res://assets/textures/terrain720/floor_*.png)
uniform bool use_floor_pbr = false;
uniform sampler2D floor_albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D floor_normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D floor_roughness_tex : hint_roughness_r, filter_linear_mipmap, repeat_enable;
uniform float floor_uv_scale = 0.16;

varying vec3 v_local_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void vertex() {
	// Use building-local coordinates so planks and flagstones align with building walls (rot_y)
	v_local_pos = VERTEX;
	vec3 n = normalize(NORMAL);
	vec3 t = normalize(vec3(1.0, 0.0, 0.0) - n * n.x);
	TANGENT = t;
	BINORMAL = cross(n, t);
}

void fragment() {
	vec2 xz = v_local_pos.xz;
	vec3 col = primary_color;
	float rough = 0.80;
	vec3 nmap = vec3(0.5, 0.5, 1.0);

	if (use_floor_pbr) {
		vec2 p_uv = xz * floor_uv_scale;
		col = texture(floor_albedo_tex, p_uv).rgb * mix(vec3(1.0), primary_color * 2.8, 0.55);
		nmap = texture(floor_normal_tex, p_uv).rgb;
		rough = clamp(texture(floor_roughness_tex, p_uv).r, 0.25, 0.95);
	} else {
		float grain = value_noise(xz * 4.2) * 0.6 + value_noise(xz * 12.5) * 0.4;
		float relief = 0.5;

		if (floor_style == 0) {
			// 0: Weathered Timber Planks (0.35m wide x 2.2m staggered boards)
			float row = floor(xz.y / 0.36);
			vec2 p_uv = vec2(xz.x / 2.2 + mod(row, 2.0) * 0.5, xz.y / 0.36);
			vec2 cell_id = floor(p_uv);
			vec2 f = fract(p_uv);
			float seam = smoothstep(0.015, 0.05, f.x) * smoothstep(0.015, 0.05, 1.0 - f.x)
				* smoothstep(0.04, 0.11, f.y) * smoothstep(0.04, 0.11, 1.0 - f.y);
			float wood_grain = value_noise(vec2(xz.x * 2.4, xz.y * 18.0 + hash21(cell_id) * 10.0));
			float board_tint = mix(0.86, 1.12, hash21(cell_id));
			vec3 plank_col = mix(accent_color, primary_color * board_tint, 0.65 + wood_grain * 0.35);
			col = mix(accent_color * 0.45, plank_col, seam);
			rough = mix(0.94, 0.76, seam);
			relief = seam * 0.75 + wood_grain * 0.25;
		} else if (floor_style == 1) {
			// 1: Carved Ashlar Stone Flagstones (1.0m x 0.65m staggered slabs aligned to 4m grid)
			float row = floor(xz.y / 0.65);
			vec2 s_uv = vec2(xz.x / 1.0 + mod(row, 2.0) * 0.5, xz.y / 0.65);
			vec2 cell_id = floor(s_uv);
			vec2 f = fract(s_uv);
			float bevel = smoothstep(0.03, 0.085, f.x) * smoothstep(0.03, 0.085, 1.0 - f.x)
				* smoothstep(0.04, 0.10, f.y) * smoothstep(0.04, 0.10, 1.0 - f.y);
			float slab_var = hash21(cell_id);
			vec3 slab_col = mix(primary_color, accent_color, slab_var * 0.45) * mix(0.92, 1.08, grain);
			col = mix(accent_color * 0.48, slab_col, bevel);
			rough = mix(0.93, 0.72, bevel);
			relief = bevel * 0.80 + grain * 0.20;
		} else {
			// 2: Sanctuary / Citadel Ceremonial Diamond Stone Tiles (1.333m = 4.0m / 3 modular tiles)
			vec2 rot_xz = vec2(xz.x + xz.y, xz.y - xz.x) * 0.70710678 / 1.3333;
			vec2 cell_id = floor(rot_xz);
			vec2 f = fract(rot_xz);
			float bevel = smoothstep(0.025, 0.075, f.x) * smoothstep(0.025, 0.075, 1.0 - f.x)
				* smoothstep(0.025, 0.075, f.y) * smoothstep(0.025, 0.075, 1.0 - f.y);
			float checker = mod(cell_id.x + cell_id.y, 2.0);
			vec3 tile_base = mix(primary_color, accent_color, checker * 0.55) * mix(0.94, 1.06, grain);
			vec2 d_center = abs(f - 0.5);
			float trim = smoothstep(0.36, 0.39, max(d_center.x, d_center.y)) * (1.0 - smoothstep(0.41, 0.44, max(d_center.x, d_center.y)));
			tile_base = mix(tile_base, primary_color * 1.18, trim * 0.45);
			col = mix(accent_color * 0.42, tile_base, bevel);
			rough = mix(0.90, 0.60, bevel);
			relief = bevel * 0.85 + trim * 0.10 + grain * 0.12;
		}

		float dr_dx = dFdx(relief);
		float dr_dy = dFdy(relief);
		nmap = normalize(vec3(-dr_dx * 2.2, -dr_dy * 2.2, 1.0)) * 0.5 + 0.5;
	}

	// Interior wall-floor seam AO + luminance clamping [0.16, 0.36] so heroes & chests pop indoors
	float edge_ao = 0.0;
	if (floor_is_round) {
		float r_norm = length(v_local_pos.xz) / max(min(floor_half_size.x, floor_half_size.y), 0.1);
		edge_ao = smoothstep(0.68, 1.0, r_norm);
	} else {
		float edge_dist = min(floor_half_size.x - abs(v_local_pos.x), floor_half_size.y - abs(v_local_pos.z));
		edge_ao = 1.0 - smoothstep(0.0, 1.1, max(edge_dist, 0.0));
	}
	col *= 1.0 - edge_ao_strength * edge_ao;

	float fl_lum = dot(col, vec3(0.299, 0.587, 0.114));
	if (fl_lum > 0.0001) {
		float clamped_lum = clamp(fl_lum, 0.16, 0.36);
		col *= clamped_lum / fl_lum;
	} else {
		col = vec3(0.16);
	}
	col = clamp(col, vec3(0.0), vec3(1.0));

	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = 0.03;
	SPECULAR = 0.42;
	NORMAL_MAP = nmap;
	NORMAL_MAP_DEPTH = normal_strength;
}
