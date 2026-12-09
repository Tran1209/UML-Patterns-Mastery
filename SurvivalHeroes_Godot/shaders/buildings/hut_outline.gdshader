shader_type spatial;
render_mode cull_front, unshaded, depth_draw_opaque;

// ==============================================================================
// Ink Outline Pass (Gắn vào Next Pass của Material dùng hut_cutaway.gdshader)
// Tự động ẩn/cắt đồng bộ với Walls & Roof theo fade_amount và cut_height!
// ==============================================================================

uniform vec3 outline_color : source_color = vec3(0.14, 0.08, 0.04);
uniform float outline_width : hint_range(0.0, 0.1) = 0.028;

// Đồng bộ tự động bởi tribal_hut_controller.gd
uniform float fade_amount : hint_range(0.0, 1.0) = 0.0;
uniform float cut_height = 0.85;
uniform float fade_softness = 0.22;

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
	VERTEX += NORMAL * outline_width;
}

void fragment() {
	if (fade_amount > 0.001) {
		float above_cut = smoothstep(cut_height, cut_height + fade_softness, local_y);
		if (above_cut * fade_amount > bayer4x4(FRAGCOORD.xy)) {
			discard;
		}
	}
	ALBEDO = outline_color;
}
