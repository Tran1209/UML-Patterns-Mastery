shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;

// Core semantic map masks (bound at runtime by MapBuilder720.gd)
uniform sampler2D heightmap : filter_linear;
uniform sampler2D road_mask : filter_linear;
uniform sampler2D region_mask : filter_nearest;
uniform bool use_layout_mask = false;
uniform bool use_style_mask_b = false;
uniform bool low_spec_fast_pbr = false;
uniform sampler2D ground_layout_mask : filter_linear;
uniform float max_cliff_height = 16.0;
uniform float world_size_meters = 720.0;

// Biome transition, grounding & Tier-1 value/saturation hierarchy controls
uniform float region_blend_radius_m : hint_range(1.0, 24.0) = 9.5;
uniform float region_warp_meters : hint_range(0.0, 16.0) = 5.5;
uniform float procedural_normal_strength : hint_range(0.0, 2.0) = 0.85;
uniform float build_grid_opacity : hint_range(0.0, 1.0) = 0.0;
uniform float contact_ao_strength : hint_range(0.0, 0.75) = 0.62;
uniform float ground_max_luminance : hint_range(0.15, 0.65) = 0.42;
uniform float ground_saturation_scale : hint_range(0.2, 1.2) = 0.76;

// Drop-in PBR Texture Slots (automatically enabled when textures are placed in res://assets/textures/terrain720/)
uniform bool use_ground_pbr = false;
uniform sampler2D ground_albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D ground_normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D ground_roughness_tex : hint_roughness_r, filter_linear_mipmap, repeat_enable;
uniform float ground_uv_scale = 0.165;

uniform bool use_grass_pbr = false;
uniform sampler2D grass_albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D grass_normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D grass_roughness_tex : hint_roughness_r, filter_linear_mipmap, repeat_enable;
uniform float grass_uv_scale = 0.22;

uniform bool use_road_pbr = false;
uniform sampler2D road_albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D road_normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D road_roughness_tex : hint_roughness_r, filter_linear_mipmap, repeat_enable;
uniform float road_uv_scale = 0.34;

uniform bool use_cliff_pbr = false;
uniform sampler2D cliff_albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D cliff_normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D cliff_roughness_tex : hint_roughness_r, filter_linear_mipmap, repeat_enable;
uniform float cliff_uv_scale = 0.10;

varying vec3 v_world_pos;
varying vec3 v_world_normal;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 3; i++) {
		v += amp * value_noise(p);
		p *= 2.03;
		amp *= 0.5;
	}
	return v;
}

int detect_region_id(vec3 mask_rgb) {
	vec3 c0 = vec3(72.0, 110.0, 88.0) / 255.0;   // nw_exile_prison
	vec3 c1 = vec3(64.0, 152.0, 168.0) / 255.0;  // ne_tribal_ruins
	vec3 c2 = vec3(148.0, 138.0, 120.0) / 255.0; // center_citadel
	vec3 c3 = vec3(138.0, 66.0, 74.0) / 255.0;   // west_cathedral
	vec3 c4 = vec3(178.0, 134.0, 72.0) / 255.0;  // sw_goldtown_mine
	vec3 c5 = vec3(96.0, 82.0, 128.0) / 255.0;   // se_crypt_temple

	vec3 d0 = mask_rgb - c0;
	vec3 d1 = mask_rgb - c1;
	vec3 d2 = mask_rgb - c2;
	vec3 d3 = mask_rgb - c3;
	vec3 d4 = mask_rgb - c4;
	vec3 d5 = mask_rgb - c5;

	float best_d = dot(d0, d0);
	int best_id = 0;

	float dist1 = dot(d1, d1);
	if (dist1 < best_d) { best_d = dist1; best_id = 1; }
	float dist2 = dot(d2, d2);
	if (dist2 < best_d) { best_d = dist2; best_id = 2; }
	float dist3 = dot(d3, d3);
	if (dist3 < best_d) { best_d = dist3; best_id = 3; }
	float dist4 = dot(d4, d4);
	if (dist4 < best_d) { best_d = dist4; best_id = 4; }
	float dist5 = dot(d5, d5);
	if (dist5 < best_d) { best_d = dist5; best_id = 5; }

	return best_id;
}

// Lookup canonical Solmourne biome palette without false intermediate IDs
void get_region_palette(int region_id, out vec3 grass_col, out vec3 dirt_col, out float flagstone_w, out float base_rough) {
	flagstone_w = 0.0;
	base_rough = 0.88;
	if (region_id == 0) {
		// nw_exile_prison: damp moss-pine turf & dark prison slate soil
		grass_col = vec3(0.15, 0.24, 0.17);
		dirt_col = vec3(0.18, 0.20, 0.18);
		base_rough = 0.84;
	} else if (region_id == 1) {
		// ne_tribal_ruins: cool highland teal-sage grass & mossy ruin earth
		grass_col = vec3(0.16, 0.30, 0.27);
		dirt_col = vec3(0.22, 0.26, 0.23);
		base_rough = 0.87;
	} else if (region_id == 2) {
		// center_citadel: ashen courtyard flagstone & dusty citadel earth
		grass_col = vec3(0.32, 0.30, 0.27);
		dirt_col = vec3(0.24, 0.22, 0.19);
		flagstone_w = 1.0;
		base_rough = 0.80;
	} else if (region_id == 3) {
		// west_cathedral: crimson-ash withered grass & dark iron-rich soil
		grass_col = vec3(0.29, 0.15, 0.16);
		dirt_col = vec3(0.20, 0.12, 0.13);
		base_rough = 0.89;
	} else if (region_id == 4) {
		// sw_goldtown_mine: arid ochre gold-dust sand & dry scrub turf
		grass_col = vec3(0.36, 0.29, 0.16);
		dirt_col = vec3(0.42, 0.32, 0.19);
		base_rough = 0.92;
	} else {
		// se_crypt_temple: shadowy violet-ash turf & cursed slate earth
		grass_col = vec3(0.21, 0.17, 0.27);
		dirt_col = vec3(0.16, 0.15, 0.20);
		base_rough = 0.86;
	}
}

// Procedural staggered courtyard flagstone relief (returns x=tile mask [0..1], y=tile variation [0..1])
vec2 eval_courtyard_flagstone(vec2 xz) {
	vec2 uv = xz * 0.42;
	float row = floor(uv.y);
	vec2 staggered = vec2(uv.x + mod(row, 2.0) * 0.5, uv.y * 1.25);
	vec2 cell_id = floor(staggered);
	vec2 cell_uv = fract(staggered);
	float bevel = smoothstep(0.03, 0.085, cell_uv.x)
		* smoothstep(0.03, 0.085, 1.0 - cell_uv.x)
		* smoothstep(0.035, 0.095, cell_uv.y)
		* smoothstep(0.035, 0.095, 1.0 - cell_uv.y);
	float var_id = hash21(cell_id);
	return vec2(bevel, var_id);
}

// Procedural cobblestone relief (returns x=stone crown [0..1], y=per-stone variation [0..1])
vec2 eval_cobblestone(vec2 xz) {
	vec2 cobble_uv = xz * 0.92;
	float row_idx = floor(cobble_uv.y);
	vec2 grid = vec2(cobble_uv.x + mod(row_idx, 2.0) * 0.5, cobble_uv.y);
	vec2 cell_id = floor(grid);
	vec2 cell = fract(grid);
	// Slight per-stone jitter so stones feel hand-laid rather than rigid boxes
	vec2 jitter = (vec2(hash21(cell_id), hash21(cell_id + 19.7)) - 0.5) * 0.12;
	vec2 d = abs(cell - 0.5 - jitter);
	float crown = (1.0 - smoothstep(0.32, 0.47, d.x)) * (1.0 - smoothstep(0.30, 0.46, d.y));
	return vec2(crown, hash21(cell_id + 7.3));
}

// Stochastic triangle-lattice no-tile texture sampling (continuous C1 barycentric blend + domain warp)
void sample_stochastic_pbr(
	sampler2D alb_tex,
	sampler2D nrm_tex,
	sampler2D rgh_tex,
	vec2 uv,
	vec2 warp,
	out vec3 out_alb,
	out vec3 out_nrm,
	out float out_rgh
) {
	vec2 ddx = dFdx(uv);
	vec2 ddy = dFdy(uv);
	vec2 w_uv = uv + warp;

	// Skew UV to equilateral triangle lattice (eliminates axis-aligned X/Z grid seams)
	vec2 skewed = vec2(w_uv.x - 0.57735027 * w_uv.y, 1.15470054 * w_uv.y);
	vec2 i = floor(skewed);
	vec2 f = fract(skewed);

	vec2 v0;
	vec2 v1;
	vec2 v2;
	vec3 b;
	if (f.x + f.y <= 1.0) {
		v0 = i;
		v1 = i + vec2(1.0, 0.0);
		v2 = i + vec2(0.0, 1.0);
		b = vec3(1.0 - f.x - f.y, f.x, f.y);
	} else {
		v0 = i + vec2(1.0, 1.0);
		v1 = i + vec2(1.0, 0.0);
		v2 = i + vec2(0.0, 1.0);
		b = vec3(f.x + f.y - 1.0, 1.0 - f.y, 1.0 - f.x);
	}
	b = max(b, vec3(0.0));
	vec3 w3 = b * b;
	w3 /= max(w3.x + w3.y + w3.z, 0.0001);

	vec3 alb_acc = vec3(0.0);
	vec2 nxy_acc = vec2(0.0);
	float nz_acc = 0.0;
	float rgh_acc = 0.0;

	for (int k = 0; k < 3; k++) {
		vec2 cell = (k == 0) ? v0 : ((k == 1) ? v1 : v2);
		float weight = (k == 0) ? w3.x : ((k == 1) ? w3.y : w3.z);

		vec2 rand_off = vec2(hash21(cell), hash21(cell + vec2(37.2, 91.7)));
		float ang = hash21(cell + vec2(13.5, 53.1)) * 6.2831853;
		float c = cos(ang);
		float s = sin(ang);

		vec2 cell_center = vec2(cell.x + 0.5 * cell.y, 0.86602540 * cell.y);
		vec2 rel = w_uv - cell_center;
		vec2 r_uv = vec2(c * rel.x - s * rel.y, s * rel.x + c * rel.y) + rand_off;
		vec2 r_ddx = vec2(c * ddx.x - s * ddx.y, s * ddx.x + c * ddx.y);
		vec2 r_ddy = vec2(c * ddy.x - s * ddy.y, s * ddy.x + c * ddy.y);

		vec3 a = textureGrad(alb_tex, r_uv, r_ddx, r_ddy).rgb;
		vec3 n = textureGrad(nrm_tex, r_uv, r_ddx, r_ddy).rgb * 2.0 - 1.0;
		// Rotate tangent normal back to world XZ frame
		vec2 n_world = vec2(c * n.x + s * n.y, -s * n.x + c * n.y);
		float r = textureGrad(rgh_tex, r_uv, r_ddx, r_ddy).r;

		alb_acc += a * weight;
		nxy_acc += n_world * weight;
		nz_acc += n.z * weight;
		rgh_acc += r * weight;
	}

	out_alb = alb_acc;
	out_nrm = normalize(vec3(nxy_acc, max(nz_acc, 0.1))) * 0.5 + 0.5;
	out_rgh = rgh_acc;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);

	// Analytical orthonormal tangent basis on XZ terrain so NORMAL_MAP works cleanly
	// without bloating Map720.tscn with per-vertex tangent arrays.
	vec3 n = normalize(NORMAL);
	vec3 t = normalize(vec3(1.0, 0.0, 0.0) - n * n.x);
	vec3 b = cross(n, t);
	TANGENT = t;
	BINORMAL = b;
}

void fragment() {
	vec2 world_xz = v_world_pos.xz;
	float inv_world = 1.0 / max(world_size_meters, 1.0);

	// 1. Noise-feathered 9-tap biome blending (or 1-tap fast path in low_spec_fast_pbr)
	vec3 grass_col = vec3(0.0);
	vec3 dirt_col = vec3(0.0);
	float flagstone_w = 0.0;
	float biome_rough = 0.0;
	float paved_w = 0.0;

	if (low_spec_fast_pbr) {
		vec2 sample_uv = clamp(UV, vec2(0.001), vec2(0.999));
		int rid = detect_region_id(texture(region_mask, sample_uv).rgb);
		get_region_palette(rid, grass_col, dirt_col, flagstone_w, biome_rough);
		paved_w = (rid == 2) ? 1.0 : ((rid == 0 || rid == 3) ? 0.85 : ((rid == 5) ? 0.65 : ((rid == 4) ? 0.48 : 0.24)));
	} else {
		vec2 warp_n = vec2(
			fbm(world_xz * 0.075 + vec2(3.1, 7.4)),
			fbm(world_xz * 0.075 + vec2(29.3, 14.8))
		) - 0.5;
		vec2 base_uv = clamp(UV + warp_n * (region_warp_meters * inv_world), vec2(0.001), vec2(0.999));
		float r_uv = region_blend_radius_m * inv_world;
		float d_uv = r_uv * 0.7071;

		vec2 offsets[9] = vec2[9](
			vec2(0.0, 0.0),
			vec2(r_uv, 0.0),
			vec2(-r_uv, 0.0),
			vec2(0.0, r_uv),
			vec2(0.0, -r_uv),
			vec2(d_uv, d_uv),
			vec2(-d_uv, d_uv),
			vec2(d_uv, -d_uv),
			vec2(-d_uv, -d_uv)
		);
		float weights[9] = float[9](0.24, 0.11, 0.11, 0.11, 0.11, 0.08, 0.08, 0.08, 0.08);

		for (int i = 0; i < 9; i++) {
			vec2 sample_uv = clamp(base_uv + offsets[i], vec2(0.001), vec2(0.999));
			int rid = detect_region_id(texture(region_mask, sample_uv).rgb);
			vec3 g_c;
			vec3 d_c;
			float f_w;
			float b_r;
			get_region_palette(rid, g_c, d_c, f_w, b_r);
			grass_col += g_c * weights[i];
			dirt_col += d_c * weights[i];
			flagstone_w += f_w * weights[i];
			biome_rough += b_r * weights[i];
			float r_paved = (rid == 2) ? 1.0 : ((rid == 0 || rid == 3) ? 0.85 : ((rid == 5) ? 0.65 : ((rid == 4) ? 0.48 : 0.24)));
			paved_w += r_paved * weights[i];
		}
	}

	float h_norm = texture(heightmap, UV).r;
	float r_c = texture(road_mask, UV).r;
	float road;
	if (low_spec_fast_pbr) {
		road = clamp(smoothstep(0.06, 0.52, r_c), 0.0, 1.0);
	} else {
		// Smooth radial Gaussian-weighted 17-tap dilation + organic edge jitter (zero pixel stair-stepping on diagonal roads)
		float r1 = 1.55 * inv_world;
		float d1 = r1 * 0.7071;
		float r2 = 2.70 * inv_world;
		float d2 = r2 * 0.7071;
		float r_inner_avg = (
			texture(road_mask, clamp(UV + vec2(r1, 0.0), vec2(0.001), vec2(0.999))).r +
			texture(road_mask, clamp(UV - vec2(r1, 0.0), vec2(0.001), vec2(0.999))).r +
			texture(road_mask, clamp(UV + vec2(0.0, r1), vec2(0.001), vec2(0.999))).r +
			texture(road_mask, clamp(UV - vec2(0.0, r1), vec2(0.001), vec2(0.999))).r +
			texture(road_mask, clamp(UV + vec2(d1, d1), vec2(0.001), vec2(0.999))).r +
			texture(road_mask, clamp(UV + vec2(-d1, d1), vec2(0.001), vec2(0.999))).r +
			texture(road_mask, clamp(UV + vec2(d1, -d1), vec2(0.001), vec2(0.999))).r +
			texture(road_mask, clamp(UV - vec2(d1, d1), vec2(0.001), vec2(0.999))).r
		) * 0.125;
		float r_outer_avg = (
			texture(road_mask, clamp(UV + vec2(r2, 0.0), vec2(0.001), vec2(0.999))).r +
			texture(road_mask, clamp(UV - vec2(r2, 0.0), vec2(0.001), vec2(0.999))).r +
			texture(road_mask, clamp(UV + vec2(0.0, r2), vec2(0.001), vec2(0.999))).r +
			texture(road_mask, clamp(UV - vec2(0.0, r2), vec2(0.001), vec2(0.999))).r +
			texture(road_mask, clamp(UV + vec2(d2, d2), vec2(0.001), vec2(0.999))).r +
			texture(road_mask, clamp(UV + vec2(-d2, d2), vec2(0.001), vec2(0.999))).r +
			texture(road_mask, clamp(UV + vec2(d2, -d2), vec2(0.001), vec2(0.999))).r +
			texture(road_mask, clamp(UV - vec2(d2, d2), vec2(0.001), vec2(0.999))).r
		) * 0.125;
		float r_gauss = r_c * 0.26 + r_inner_avg * 0.44 + r_outer_avg * 0.30;
		float road_jitter = (fbm(world_xz * 0.42) - 0.5) * 0.14;
		road = clamp(smoothstep(0.06, 0.52, r_gauss + road_jitter * smoothstep(0.02, 0.22, r_gauss)), 0.0, 1.0);
	}

	// 2. Multi-scale ground & courtyard surface synthesis (with 3-octave macro anti-tiling noise)
	float macro_oct1 = value_noise(world_xz * 0.014 + vec2(3.7, 9.1));
	float macro_oct2 = value_noise(world_xz * 0.045 + vec2(17.3, 5.4));
	float macro_oct3 = low_spec_fast_pbr ? 0.5 : value_noise(world_xz * 0.18 + vec2(41.2, 23.8));
	float micro_n = value_noise(world_xz * 1.95);
	float macro_var = macro_oct1 * 0.50 + macro_oct2 * 0.33 + macro_oct3 * 0.17;
	float macro_n = low_spec_fast_pbr ? macro_oct2 : fbm(world_xz * 0.045);
	float mid_n = low_spec_fast_pbr ? mix(macro_oct2, micro_n, 0.35) : fbm(world_xz * 0.22);
	float dirt_mid = low_spec_fast_pbr ? mix(macro_oct1, micro_n, 0.45) : fbm(world_xz * 0.34 + vec2(8.3, 19.1));
	float dirt_relief = macro_var * 0.46 + dirt_mid * 0.36 + micro_n * 0.18;
	float grass_blend = smoothstep(0.28, 0.72, macro_var * 0.65 + mid_n * 0.35);

	vec3 ground_col = dirt_col;
	float ground_rough = biome_rough;
	float ground_height_relief = 0.25;
	if (!use_ground_pbr) {
		vec2 flag_eval = eval_courtyard_flagstone(world_xz);
		float flag_mask = flag_eval.x;
		float flag_var = flag_eval.y;

		vec3 natural_ground = mix(dirt_col * mix(0.76, 1.24, dirt_relief), grass_col * mix(0.86, 1.14, macro_var), grass_blend);
		vec3 courtyard_stone = mix(dirt_col * 0.72, grass_col * mix(0.92, 1.08, flag_var), flag_mask) * mix(0.88, 1.12, macro_var);
		ground_col = mix(natural_ground, courtyard_stone, flagstone_w * 0.85);
		ground_col *= mix(0.90, 1.10, micro_n);

		ground_rough = mix(clamp(mix(0.96, 0.78, dirt_mid * 0.65 + micro_n * 0.35), 0.78, 0.96), mix(0.94, 0.78, flag_mask), flagstone_w * 0.80);
		ground_height_relief = mix((dirt_mid * 0.55 + micro_n * 0.45) * 0.52, flag_mask * 0.55 + micro_n * 0.12, flagstone_w);
	}

	// Optional PBR override for Ground: Pure Dirt in open clearings + Intentional Pure Grass around trees/rocks/walls
	vec3 ground_nmap = vec3(0.5, 0.5, 1.0);
	vec2 pbr_warp = low_spec_fast_pbr ? vec2(0.0) : (vec2(
		fbm(world_xz * 0.08 + vec2(4.2, 9.7)),
		fbm(world_xz * 0.08 + vec2(21.5, 13.1))
	) - 0.5) * 0.65;
	if (use_ground_pbr) {
		float layout_g = (use_grass_pbr && use_layout_mask) ? texture(ground_layout_mask, UV).r : 0.0;
		float g_mask = use_grass_pbr ? smoothstep(0.32, 0.66, layout_g + (mid_n - 0.5) * 0.28 + (micro_n - 0.5) * 0.14) : 0.0;

		vec3 dirt_tinted = dirt_col;
		vec3 dirt_nrm = vec3(0.5, 0.5, 1.0);
		float dirt_rough_mod = 0.88;
		if (!low_spec_fast_pbr || g_mask < 0.98) {
			vec2 d_uv = world_xz * ground_uv_scale;
			vec3 dirt_alb;
			float dirt_rgh;
			if (low_spec_fast_pbr) {
				dirt_alb = texture(ground_albedo_tex, d_uv).rgb;
				dirt_nrm = texture(ground_normal_tex, d_uv).rgb;
				dirt_rgh = texture(ground_roughness_tex, d_uv).r;
			} else {
				sample_stochastic_pbr(ground_albedo_tex, ground_normal_tex, ground_roughness_tex, d_uv, pbr_warp, dirt_alb, dirt_nrm, dirt_rgh);
			}
			// Dark Avalon damp gravel + moonlit wet puddles (balanced earthy-brown + subtle cool wet sheen)
			float wet_puddle = smoothstep(0.50, 0.24, macro_var * 0.65 + dirt_mid * 0.35) * smoothstep(0.68, 0.32, dirt_rgh);
			dirt_tinted = dirt_alb * 1.48 * mix(vec3(1.0), dirt_col * 2.6, 0.22) * mix(0.80, 1.24, dirt_relief);
			dirt_tinted = mix(dirt_tinted, dirt_tinted * vec3(0.80, 0.86, 0.96), wet_puddle * 0.45);
			dirt_rough_mod = clamp(mix(dirt_rgh, 0.26, wet_puddle * 0.68), 0.24, 0.94);
		}

		if (use_grass_pbr && (!low_spec_fast_pbr || g_mask > 0.02)) {
			vec2 gr_uv = world_xz * grass_uv_scale;
			vec3 gr_alb;
			vec3 gr_nrm = vec3(0.5, 0.5, 1.0);
			float gr_rgh = biome_rough;
			if (low_spec_fast_pbr) {
				gr_alb = texture(grass_albedo_tex, gr_uv).rgb;
				gr_nrm = texture(grass_normal_tex, gr_uv).rgb;
				gr_rgh = texture(grass_roughness_tex, gr_uv).r;
			} else {
				sample_stochastic_pbr(grass_albedo_tex, grass_normal_tex, grass_roughness_tex, gr_uv, pbr_warp, gr_alb, gr_nrm, gr_rgh);
			}

			vec3 grass_tinted = gr_alb * 1.55 * mix(vec3(1.0), grass_col * 2.8, 0.26) * mix(0.82, 1.18, macro_var);
			ground_col = mix(dirt_tinted, grass_tinted, g_mask);
			ground_nmap = normalize(mix(dirt_nrm * 2.0 - 1.0, gr_nrm * 2.0 - 1.0, g_mask)) * 0.5 + 0.5;
			ground_rough = clamp(mix(dirt_rough_mod, clamp(gr_rgh, 0.56, 0.92), g_mask), 0.22, 0.95);
		} else {
			ground_col = dirt_tinted;
			ground_nmap = dirt_nrm;
			ground_rough = dirt_rough_mod;
		}
	}

	// Soft MOBA-style worn dirt shoulder around roads so avenues & trails blend naturally into grass
	float road_shoulder = smoothstep(0.05, 0.25, road) * (1.0 - smoothstep(0.36, 0.65, road));
	ground_col = mix(ground_col, mix(dirt_col * 1.15, vec3(0.34, 0.27, 0.19), 0.45) * mix(0.84, 1.16, dirt_relief), road_shoulder * 0.42);

	// 3. Two-style road network: skip procedural cobble math completely on non-road pixels in fast mode!
	float stone_crown = 0.0;
	float stone_var = 0.5;
	vec3 road_dirt = mix(dirt_col * 0.82, vec3(0.28, 0.23, 0.18), 0.60) * mix(0.76, 1.22, dirt_relief);
	vec3 road_stone = vec3(0.42, 0.39, 0.35);
	vec3 road_col = road_dirt;
	float road_rough = 0.86;
	float road_height_relief = 0.25;
	if (!low_spec_fast_pbr || road > 0.02) {
		vec2 cob_eval = eval_cobblestone(world_xz);
		stone_crown = cob_eval.x * smoothstep(0.20, 0.72, mid_n * 0.8 + 0.25);
		stone_var = cob_eval.y;
		road_stone = vec3(0.42, 0.39, 0.35) * mix(0.86, 1.10, stone_var) * mix(0.94, 1.05, micro_n) * mix(0.90, 1.10, macro_var);
		road_col = mix(road_dirt, road_stone, stone_crown);
		road_rough = mix(clamp(mix(0.95, 0.81, dirt_mid * 0.6 + micro_n * 0.4), 0.78, 0.96), 0.80, stone_crown);
		road_height_relief = max(stone_crown * 0.85 + micro_n * 0.12, (dirt_mid * 0.5 + micro_n * 0.5) * 0.35);
	}

	vec3 road_nmap = vec3(0.5, 0.5, 1.0);
	float road_factor = smoothstep(0.20, 0.68, road);
	if (use_road_pbr && (!low_spec_fast_pbr || road > 0.02)) {
		float style_urban = (use_layout_mask && use_style_mask_b) ? texture(ground_layout_mask, UV).b : paved_w;
		float road_paved = clamp(mix(paved_w * 0.20, max(paved_w, 0.85), style_urban), 0.0, 1.0);

		// Align rectangular slate slabs with the 45-degree Solmourne town street grid
		vec2 diag_xz = vec2(world_xz.x - world_xz.y, world_xz.x + world_xz.y) * 0.70710678;
		vec2 r_uv_pbr = diag_xz * road_uv_scale;
		vec3 r_alb = texture(road_albedo_tex, r_uv_pbr).rgb;
		vec3 r_nrm = texture(road_normal_tex, r_uv_pbr).rgb;
		float r_rgh = texture(road_roughness_tex, r_uv_pbr).r;

		// Identify individual staggered stone slabs (3x5 brick grid in the texture) vs mortar gaps
		float slab_row = floor(r_uv_pbr.y * 5.0);
		vec2 slab_grid = vec2(r_uv_pbr.x * 3.0 + mod(slab_row, 2.0) * 0.5, r_uv_pbr.y * 5.0);
		vec2 slab_id = floor(slab_grid);
		float slab_rand = hash21(slab_id);
		float slab_shade = mix(0.84, 1.12, hash21(slab_id + vec2(17.3, 41.9)));

		// Cool muted slate-blue tint for urban_compound vs worn packed earth with irregular broken cobbles for ruin_rim
		vec3 slate_col = r_alb * vec3(0.70, 0.74, 0.82) * slab_shade * mix(0.88, 1.12, macro_var);
		float dust_n = low_spec_fast_pbr ? mix(macro_oct1, macro_oct2, 0.5) : fbm(world_xz * 0.16 + vec2(5.2, 9.1));
		float dust_drift = smoothstep(0.45, 0.85, dust_n);
		vec3 urban_road_col = mix(slate_col, dirt_col * 1.15, dust_drift * 0.22);

		float wear_field = low_spec_fast_pbr ? macro_oct2 : fbm(world_xz * 0.14 + vec2(3.7, 8.2));
		float core_road = smoothstep(0.42, 0.84, road);
		float sparse_cobble = stone_crown * smoothstep(0.52, 0.88, stone_var * 0.55 + wear_field * 0.45) * core_road;
		// Distinct warm damp-earth packed trail center for ruin paths (clear Leading Line like r09_c04 Y-trail)
		vec3 worn_earth_trail = mix(vec3(0.24, 0.19, 0.15), vec3(0.16, 0.13, 0.11), core_road) * mix(0.84, 1.18, dirt_relief);
		vec3 ruin_road_col = mix(worn_earth_trail, road_stone * 0.78, sparse_cobble * 0.35);

		road_col = mix(ruin_road_col, urban_road_col, road_paved);
		road_nmap = mix(ground_nmap, r_nrm, road_paved);
		road_rough = clamp(mix(mix(0.76, 0.46, core_road * 0.7 + micro_n * 0.3), mix(r_rgh * 0.72, 0.82, dust_drift * 0.30), road_paved), 0.36, 0.94);

		// Keep darker slate bricks opaque (only deepest mortar seams reveal packed dirt underneath)
		float r_lum = dot(r_alb, vec3(0.299, 0.587, 0.114));
		float is_stone = mix(0.45, 1.0, smoothstep(0.14, 0.23, r_lum));

		// Missing/sunken slabs: cohesive stone surface down urban avenues, organic earth + sparse cobbles on ruin trails
		float edge_keep = smoothstep(0.14, 0.36, slab_rand * 0.48 + wear_field * 0.32 + road * 0.52);
		float urban_keep = mix(edge_keep, 1.0, core_road * smoothstep(0.30, 0.90, road_paved));
		float slab_keep = mix(0.45 + sparse_cobble * 0.55, urban_keep, road_paved);
		float trail_blend = smoothstep(0.18, 0.46, road);

		// Worn earth trail under-layer + slate slabs on paved avenues
		vec3 trail_earth = mix(ground_col, road_dirt, trail_blend * 0.76);
		ground_col = mix(ground_col, trail_earth, trail_blend * (1.0 - road_paved * 0.62));

		// Raised stone slabs cover urban avenues cleanly while ruin trails show crisp worn damp-earth paths
		road_factor = mix(1.0, is_stone, road_paved) * slab_keep * trail_blend * mix(0.78, 1.0, road_paved);
	} else if (use_road_pbr) {
		road_factor = 0.0;
	} else {
		float style_urban = (use_layout_mask && use_style_mask_b) ? texture(ground_layout_mask, UV).b : paved_w;
		float road_paved = clamp(mix(paved_w * 0.20, max(paved_w, 0.85), style_urban), 0.0, 1.0);

		vec2 diag_xz = vec2(world_xz.x - world_xz.y, world_xz.x + world_xz.y) * 0.70710678;
		vec2 urban_flag = eval_courtyard_flagstone(diag_xz * 1.15);
		vec3 slate_col = vec3(0.25, 0.27, 0.31) * mix(0.86, 1.12, urban_flag.y) * mix(0.92, 1.06, micro_n) * mix(0.88, 1.12, macro_var);
		vec3 urban_road_col = mix(road_dirt * 0.78, slate_col, urban_flag.x);

		float sparse_cobble = stone_crown * smoothstep(0.54, 0.86, stone_var * 0.6 + mid_n * 0.4);
		vec3 ruin_road_col = mix(road_dirt, road_stone * 0.88, sparse_cobble * 0.52);

		road_col = mix(ruin_road_col, urban_road_col, road_paved);
		road_rough = clamp(mix(mix(0.94, 0.84, sparse_cobble), mix(0.92, 0.78, urban_flag.x), road_paved), 0.78, 0.96);
		road_height_relief = mix(sparse_cobble * 0.55, urban_flag.x * 0.85, road_paved) + micro_n * 0.12;
		road_factor = smoothstep(0.20, 0.68, road) * mix(0.55 + sparse_cobble * 0.35, 1.0, road_paved);
	}

	vec3 surface_col = mix(ground_col, road_col, road_factor);
	float surface_rough = clamp(mix(ground_rough, road_rough, road_factor), 0.22, 0.96);

	// 4. Dark weathered cliff & plateau rock relief
	float grad = 0.0;
	if (!low_spec_fast_pbr) {
		float texel = 1.0 / 1024.0;
		float h_dx = texture(heightmap, UV + vec2(texel, 0.0)).r - texture(heightmap, UV - vec2(texel, 0.0)).r;
		float h_dz = texture(heightmap, UV + vec2(0.0, texel)).r - texture(heightmap, UV - vec2(0.0, texel)).r;
		grad = length(vec2(h_dx, h_dz)) * max_cliff_height;
	}
	float slope = clamp(1.0 - v_world_normal.y, 0.0, 1.0);

	float cliff_by_height = smoothstep(0.05, 0.22, h_norm);
	float cliff_by_slope = smoothstep(0.10, 0.38, max(slope, grad * 0.35));
	float cliff_factor = clamp(max(cliff_by_height, cliff_by_slope), 0.0, 1.0);

	float world_h = h_norm * max_cliff_height;
	float strata = sin(world_h * 3.1 + macro_n * 5.2) * 0.5 + 0.5;
	float rock_crack_n = low_spec_fast_pbr ? mix(macro_oct2, micro_n, 0.5) : fbm(world_xz * 0.48 + vec2(world_h * 0.4));
	float rock_cracks = smoothstep(0.18, 0.55, rock_crack_n);
	vec3 rock_dark = vec3(0.11, 0.11, 0.13);
	vec3 rock_mid = vec3(0.19, 0.19, 0.21);
	vec3 rock_crest = vec3(0.27, 0.26, 0.28);

	vec3 cliff_col = mix(rock_dark, rock_mid, strata * 0.65 + rock_cracks * 0.35);
	cliff_col = mix(cliff_col, rock_crest, smoothstep(0.62, 0.98, h_norm) * 0.65);
	float cliff_rough = mix(0.94, 0.82, strata * 0.5 + smoothstep(0.6, 1.0, h_norm) * 0.5);
	float cliff_height_relief = strata * 0.65 + rock_cracks * 0.35;

	vec3 cliff_nmap = vec3(0.5, 0.5, 1.0);
	if (use_cliff_pbr && (!low_spec_fast_pbr || cliff_factor > 0.02)) {
		float tri_top = smoothstep(0.45, 0.82, abs(v_world_normal.y));
		vec2 c_uv_top = world_xz * (cliff_uv_scale * 1.15);
		vec2 c_uv_side = vec2(world_xz.x + world_xz.y, world_h * 0.95) * (cliff_uv_scale * 1.25);

		vec3 c_alb;
		vec3 c_nrm;
		float c_rgh;
		if (low_spec_fast_pbr) {
			vec2 c_uv_pick = (tri_top > 0.52) ? c_uv_top : c_uv_side;
			c_alb = texture(cliff_albedo_tex, c_uv_pick).rgb;
			c_nrm = texture(cliff_normal_tex, c_uv_pick).rgb;
			c_rgh = texture(cliff_roughness_tex, c_uv_pick).r;
		} else {
			vec3 c_alb_top = texture(cliff_albedo_tex, c_uv_top).rgb;
			vec3 c_alb_side = texture(cliff_albedo_tex, c_uv_side).rgb;
			vec3 c_nrm_top = texture(cliff_normal_tex, c_uv_top).rgb;
			vec3 c_nrm_side = texture(cliff_normal_tex, c_uv_side).rgb;
			float c_rgh_top = texture(cliff_roughness_tex, c_uv_top).r;
			float c_rgh_side = texture(cliff_roughness_tex, c_uv_side).r;
			c_alb = mix(c_alb_side, c_alb_top, tri_top);
			c_nrm = normalize(mix(c_nrm_side * 2.0 - 1.0, c_nrm_top * 2.0 - 1.0, tri_top)) * 0.5 + 0.5;
			c_rgh = mix(c_rgh_side, c_rgh_top, tri_top);
		}

		// Drape dark mossy turf on flat cliff-top ledges and highlight chiseled vertical faces
		float moss_cap = tri_top * smoothstep(0.24, 0.68, macro_var * 0.55 + mid_n * 0.45);
		vec3 moss_cliff_col = vec3(0.13, 0.21, 0.13) * mix(0.80, 1.22, micro_n);
		cliff_col = c_alb * mix(0.82, 1.18, smoothstep(0.15, 0.92, h_norm));
		cliff_col = mix(cliff_col, moss_cliff_col, moss_cap * 0.72);
		cliff_nmap = c_nrm;
		cliff_rough = clamp(mix(c_rgh, 0.88, moss_cap * 0.55), 0.38, 0.96);
	}

	// 5. Grounding Contact-AO, cliff-toe darkening & Tier-1 value/saturation hierarchy BEFORE cliff mix
	float raw_ao = use_layout_mask ? texture(ground_layout_mask, UV).g : 0.0;
	float contact_ao = pow(clamp(raw_ao, 0.0, 1.0), 0.78);
	surface_col *= 1.0 - contact_ao_strength * contact_ao;
	float cliff_toe = clamp(smoothstep(0.004, 0.06, h_norm) + clamp(grad * 0.22, 0.0, 0.45), 0.0, 1.0) * (1.0 - cliff_factor);
	surface_col *= 1.0 - 0.26 * cliff_toe;

	float s_lum = dot(surface_col, vec3(0.299, 0.587, 0.114));
	surface_col = mix(vec3(s_lum), surface_col, ground_saturation_scale);

	float post_lum = dot(surface_col, vec3(0.299, 0.587, 0.114));
	float lum_knee = ground_max_luminance * 0.70;
	if (post_lum > lum_knee) {
		float excess = post_lum - lum_knee;
		float head = max(ground_max_luminance - lum_knee, 0.01);
		float clamped_lum = lum_knee + head * (excess / (excess + head));
		surface_col *= clamped_lum / post_lum;
	}
	surface_col = clamp(surface_col, vec3(0.0), vec3(1.0));

	// 6. Procedural screen-space/finite-difference tangent normal map + PBR normal blending
	vec3 pbr_nmap = mix(mix(ground_nmap, road_nmap, road_factor), cliff_nmap, cliff_factor);
	vec3 final_nmap = pbr_nmap;
	if (!low_spec_fast_pbr) {
		float combined_relief = mix(mix(ground_height_relief, road_height_relief, road_factor), cliff_height_relief, cliff_factor);
		// Screen-space derivatives of procedural relief give crisp micro-normals at every zoom distance
		float dr_dx = dFdx(combined_relief);
		float dr_dy = dFdy(combined_relief);
		vec3 proc_nmap = normalize(vec3(-dr_dx * 2.4, -dr_dy * 2.4, 1.0)) * 0.5 + 0.5;

		bool any_pbr = (use_ground_pbr && cliff_factor < 0.9) || (use_road_pbr && road_factor > 0.1) || (use_cliff_pbr && cliff_factor > 0.1);
		final_nmap = any_pbr ? normalize((pbr_nmap * 2.0 - 1.0) + (proc_nmap * 2.0 - 1.0) * 0.35) * 0.5 + 0.5 : proc_nmap;
	}

	vec3 final_albedo = mix(surface_col, cliff_col, cliff_factor);

	// Optional 4.0m modular grid overlay (used by ModelPreviewStage.tscn for checking .glb scale & doors)
	if (build_grid_opacity > 0.001) {
		vec2 g4 = abs(fract(world_xz / 4.0 - 0.5) - 0.5) / fwidth(world_xz / 4.0);
		float line4 = 1.0 - clamp(min(g4.x, g4.y), 0.0, 1.0);
		vec2 g1 = abs(fract(world_xz - 0.5) - 0.5) / fwidth(world_xz);
		float line1 = 1.0 - clamp(min(g1.x, g1.y), 0.0, 1.0);
		vec3 grid_tint = mix(final_albedo, vec3(0.85, 0.78, 0.45), 0.65);
		final_albedo = mix(final_albedo, grid_tint, clamp(line4 * 0.85 + line1 * 0.25, 0.0, 1.0) * build_grid_opacity);
	}

	ALBEDO = final_albedo;
	ROUGHNESS = mix(surface_rough, cliff_rough, cliff_factor);
	METALLIC = 0.04;
	SPECULAR = 0.55;
	NORMAL_MAP = final_nmap;
	NORMAL_MAP_DEPTH = low_spec_fast_pbr ? (procedural_normal_strength * 0.95) : (procedural_normal_strength * 1.25);
}
