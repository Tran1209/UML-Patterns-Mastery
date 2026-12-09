extends SceneTree

## Offscreen Visual Judge Render Capture for Map720 (SPEC.md §3.1.3).
## Captures fixed MOBA camera (-55 deg pitch looking -Z, offset (0, +22, +15), FOV 50, 1366x768)
## with a Tier-3 high-saturation hero stand-in + cyan ring VFX, saving color + _gray.png renders.
##
## Run non-headless:
##   Godot_v4.7.2-stable_mono_win64_console.exe --path D:\5_Projcet\SurvivalHeroes_Godot --script res://tools/preview/capture_moba_judge_renders.gd

const MAP_SCENE_PATH := "res://scenes/world/Map720.tscn"
const MANIFEST_PATH := "res://assets/maps/map720/poi_manifest.json"
const COLLIDERS_PATH := "res://assets/maps/map720/obstacle_colliders.json"
const SCATTER_PATH := "res://assets/maps/map720/scatter_zones.json"
const WALKABLE_PATH := "res://assets/maps/map720/walkable_mask.png"
const ROAD_PATH := "res://assets/maps/map720/road_mask.png"
const HEIGHTMAP_PATH := "res://assets/maps/map720/heightmap.png"
const OUT_DIR := "res://output/previews/judge_renders"

const HERO_CLEARANCE_M := 1.80

func _initialize() -> void:
	_run()

func _read_json(res_path: String):
	var p := ProjectSettings.globalize_path(res_path)
	if not FileAccess.file_exists(p):
		return null
	return JSON.parse_string(FileAccess.get_file_as_string(p))

func _world_to_px(wx: float, wz: float, img: Image) -> Vector2i:
	var u := wx / 720.0 + 0.5
	var v := wz / 720.0 + 0.5
	return Vector2i(
		clampi(int(round(u * float(img.get_width()))), 0, img.get_width() - 1),
		clampi(int(round(v * float(img.get_height()))), 0, img.get_height() - 1)
	)

func _point_in_obb(wx: float, wz: float, cx: float, cz: float, hw: float, hd: float, rot_y: float) -> bool:
	var dx := wx - cx
	var dz := wz - cz
	var c := cos(rot_y)
	var s := sin(rot_y)
	var lx := dx * c - dz * s
	var lz := dx * s + dz * c
	return absf(lx) <= hw and absf(lz) <= hd

func _is_point_clear_for_hero(
	wx: float,
	wz: float,
	buildings: Array,
	colliders: Array,
	cluster_pcols: Array,
	isolated_dots: Array,
	neg_z_clusters: Array,
	walk_img: Image,
	h_img: Image
) -> bool:
	if absf(wx) > 348.0 or absf(wz) > 348.0:
		return false
	if walk_img != null:
		var px := _world_to_px(wx, wz, walk_img)
		if walk_img.get_pixelv(px).r < 0.8:
			return false
	if h_img != null:
		var pxh := _world_to_px(wx, wz, h_img)
		if h_img.get_pixelv(pxh).r > 0.005:
			return false

	for b in buildings:
		if not (b is Dictionary):
			continue
		if _point_in_obb(
			wx, wz,
			float(b.get("x", 0.0)), float(b.get("z", 0.0)),
			float(b.get("width_m", 4.0)) * 0.5 + HERO_CLEARANCE_M,
			float(b.get("depth_m", 4.0)) * 0.5 + HERO_CLEARANCE_M,
			float(b.get("rot_y", 0.0))
		):
			return false

	for c_entry in colliders:
		if not (c_entry is Dictionary):
			continue
		if _point_in_obb(
			wx, wz,
			float(c_entry.get("x", 0.0)), float(c_entry.get("z", 0.0)),
			float(c_entry.get("w", 2.0)) * 0.5 + HERO_CLEARANCE_M,
			float(c_entry.get("d", 2.0)) * 0.5 + HERO_CLEARANCE_M,
			float(c_entry.get("rot_y", 0.0))
		):
			return false

	for pc in cluster_pcols:
		if not (pc is Dictionary):
			continue
		if _point_in_obb(
			wx, wz,
			float(pc.get("x", 0.0)), float(pc.get("z", 0.0)),
			float(pc.get("w", 2.0)) * 0.5 + HERO_CLEARANCE_M,
			float(pc.get("d", 2.0)) * 0.5 + HERO_CLEARANCE_M,
			float(pc.get("rot_y", 0.0))
		):
			return false

	for dot in isolated_dots:
		if not (dot is Dictionary):
			continue
		var d_col: Dictionary = dot.get("collider", {})
		var d_rad := maxf(float(d_col.get("radius", 0.6)), maxf(float(d_col.get("w", 1.2)), float(d_col.get("d", 1.2))) * 0.5)
		if Vector2(wx - float(dot.get("x", 0.0)), wz - float(dot.get("z", 0.0))).length() <= d_rad + HERO_CLEARANCE_M:
			return false

	for ncl in neg_z_clusters:
		if not (ncl is Dictionary):
			continue
		for rk in ncl.get("rocks", []):
			if rk is Dictionary:
				var r_rad := maxf(float(rk.get("scale_x", 1.2)), float(rk.get("scale_z", 1.2))) * 0.75
				if Vector2(wx - float(rk.get("x", 0.0)), wz - float(rk.get("z", 0.0))).length() <= r_rad + HERO_CLEARANCE_M:
					return false
		for tr in ncl.get("trees", []):
			if tr is Dictionary:
				if Vector2(wx - float(tr.get("x", 0.0)), wz - float(tr.get("z", 0.0))).length() <= float(tr.get("trunk_radius", 0.5)) + HERO_CLEARANCE_M:
					return false

	return true

func _count_bushes_in_frame(fx: float, fz: float, stealth_bushes: Array) -> int:
	var cnt := 0
	for sb in stealth_bushes:
		if sb is Dictionary:
			var bx := float(sb.get("x", 0.0))
			var bz := float(sb.get("z", 0.0))
			if absf(bx - fx) <= 19.0 and absf(bz - fz) <= 12.0:
				cnt += 1
	return cnt

func _pick_focus_point(
	poi_names: Array,
	prefer_walled: bool,
	prefer_bush_in_frame: bool,
	manifest: Dictionary,
	colliders: Array,
	scatter: Dictionary,
	walk_img: Image,
	road_img: Image,
	h_img: Image
) -> Vector3:
	var pois: Array = manifest.get("pois_22", [])
	var buildings: Array = manifest.get("buildings", [])
	var large_clusters: Array = scatter.get("large_clusters", [])
	var isolated_dots: Array = scatter.get("isolated_dots", [])
	var neg_z_clusters: Array = scatter.get("neg_z_clusters", [])
	var stealth_bushes: Array = scatter.get("stealth_bushes", [])

	var cluster_pcols: Array = []
	for cl in large_clusters:
		if cl is Dictionary:
			cluster_pcols.append_array(cl.get("perimeter_colliders", []))

	var poi_centers: Array[Vector2] = []
	for target_name in poi_names:
		for p in pois:
			if p is Dictionary and str(p.get("name", "")) == str(target_name):
				poi_centers.append(Vector2(float(p.get("x", 0.0)), float(p.get("z", 0.0))))

	var candidate_bldgs: Array[Dictionary] = []
	for target_name in poi_names:
		for b in buildings:
			if b is Dictionary and str(b.get("nearest_poi", "")) == str(target_name):
				candidate_bldgs.append(b)
	if prefer_walled:
		var walled_only: Array[Dictionary] = []
		for b in candidate_bldgs:
			if bool(b.get("courtyard_walled", false)):
				walled_only.append(b)
		if not walled_only.is_empty():
			candidate_bldgs = walled_only

	var best_pt := Vector3.ZERO
	var best_score := -999999.0
	var found_any := false

	for b in candidate_bldgs:
		var bx := float(b.get("x", 0.0))
		var bz := float(b.get("z", 0.0))
		var hw := float(b.get("width_m", 6.0)) * 0.5
		var hd := float(b.get("depth_m", 6.0)) * 0.5
		var span := maxf(hw, hd)
		for dz_off: float in [span + 2.5, span + 4.5, span + 7.0, span + 10.0, 4.0, -4.0]:
			for dx_off: float in [0.0, 4.5, -4.5, 9.0, -9.0, span + 3.5, -span - 3.5, span + 6.5, -span - 6.5]:
				var cx: float = bx + dx_off
				var cz: float = bz + dz_off
				if not _is_point_clear_for_hero(cx, cz, buildings, colliders, cluster_pcols, isolated_dots, neg_z_clusters, walk_img, h_img):
					continue
				if absf(bx - cx) > hw + 15.0 or absf(bz - cz) > hd + 11.0:
					continue
				var on_road := false
				if road_img != null:
					on_road = road_img.get_pixelv(_world_to_px(cx, cz, road_img)).r > 0.5
				var bush_cnt := _count_bushes_in_frame(cx, cz, stealth_bushes)
				var score := 0.0
				if on_road:
					score += 45.0
				if dz_off > 0.0:
					score += 25.0
				if prefer_bush_in_frame:
					score += float(mini(bush_cnt, 4)) * 35.0
				score -= Vector2(dx_off, dz_off - (span + 4.5)).length() * 0.5
				if not found_any or score > best_score:
					found_any = true
					best_score = score
					best_pt = Vector3(cx, 0.0, cz)

	if found_any:
		return best_pt

	# Fallback to radial search around POI center (up to 64m so we never land inside a large fortress)
	for pc in poi_centers:
		for r: float in [0.0, 4.0, 8.0, 12.0, 18.0, 24.0, 32.0, 42.0, 52.0, 62.0]:
			for ang_deg: float in [90.0, 45.0, 135.0, 0.0, 180.0, 225.0, 270.0, 315.0]:
				var ang := deg_to_rad(ang_deg)
				var cx: float = pc.x + cos(ang) * r
				var cz: float = pc.y + sin(ang) * r
				if _is_point_clear_for_hero(cx, cz, buildings, colliders, cluster_pcols, isolated_dots, neg_z_clusters, walk_img, h_img):
					return Vector3(cx, 0.0, cz)
		return Vector3(pc.x, 0.0, pc.y)

	return Vector3.ZERO

func _create_hero_standin() -> Node3D:
	var hero := Node3D.new()
	hero.name = "JudgeHeroStandIn"

	# Tier-3 bright golden-amber hero capsule (lum >= 0.62, sat >= 0.70)
	var body := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.45
	cap.height = 1.80
	body.mesh = cap
	body.position = Vector3(0.0, 0.90, 0.0)
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(1.0, 0.84, 0.14)
	body_mat.emission_enabled = true
	body_mat.emission = Color(1.0, 0.78, 0.12)
	body_mat.emission_energy_multiplier = 0.75
	body_mat.roughness = 0.30
	body_mat.metallic = 0.25
	body.material_override = body_mat
	hero.add_child(body)

	var visor := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.34
	sph.height = 0.68
	visor.mesh = sph
	visor.position = Vector3(0.0, 1.72, -0.08)
	var visor_mat := StandardMaterial3D.new()
	visor_mat.albedo_color = Color(0.18, 0.92, 1.0)
	visor_mat.emission_enabled = true
	visor_mat.emission = Color(0.18, 0.92, 1.0)
	visor_mat.emission_energy_multiplier = 0.95
	visor_mat.roughness = 0.22
	visor.material_override = visor_mat
	hero.add_child(visor)

	# Glowing weapon blade
	var weapon := MeshInstance3D.new()
	var wbox := BoxMesh.new()
	wbox.size = Vector3(0.16, 1.45, 0.08)
	weapon.mesh = wbox
	weapon.position = Vector3(0.62, 1.08, -0.14)
	weapon.rotation_degrees = Vector3(-22.0, 0.0, -18.0)
	var weap_mat := StandardMaterial3D.new()
	weap_mat.albedo_color = Color(1.0, 0.32, 0.08)
	weap_mat.emission_enabled = true
	weap_mat.emission = Color(1.0, 0.45, 0.12)
	weap_mat.emission_energy_multiplier = 1.65
	weap_mat.roughness = 0.20
	weapon.material_override = weap_mat
	hero.add_child(weapon)

	# High-saturation cyan ring VFX around feet
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 1.15
	torus.outer_radius = 1.42
	torus.rings = 36
	torus.ring_segments = 12
	ring.mesh = torus
	ring.position = Vector3(0.0, 0.07, 0.0)
	var ring_mat := StandardMaterial3D.new()
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.albedo_color = Color(0.10, 0.96, 1.0)
	ring.material_override = ring_mat
	hero.add_child(ring)

	return hero

func _to_grayscale_rgb(src: Image) -> Image:
	var gray := src.duplicate() as Image
	if gray.get_format() != Image.FORMAT_RGB8:
		gray.convert(Image.FORMAT_RGB8)
	var w := gray.get_width()
	var h := gray.get_height()
	for y in range(h):
		for x in range(w):
			var c := gray.get_pixel(x, y)
			var lum := clampf(0.299 * c.r + 0.587 * c.g + 0.114 * c.b, 0.0, 1.0)
			gray.set_pixel(x, y, Color(lum, lum, lum, 1.0))
	return gray

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	DisplayServer.window_set_size(Vector2i(1366, 768))
	root.size = Vector2i(1366, 768)

	var map_packed := ResourceLoader.load(MAP_SCENE_PATH) as PackedScene
	if map_packed == null:
		printerr("[capture_moba_judge_renders] Failed to load " + MAP_SCENE_PATH)
		quit(1)
		return

	var map_inst := map_packed.instantiate()
	root.add_child(map_inst)

	# Hide distant cluttering POILabels
	var labels_root := map_inst.get_node_or_null("POILabels")
	if labels_root != null:
		labels_root.visible = false

	var cam := map_inst.get_node_or_null("Environment/Camera3D") as Camera3D
	if cam == null:
		cam = Camera3D.new()
		map_inst.add_child(cam)
	cam.fov = 50.0
	cam.current = true

	var hero := _create_hero_standin()
	map_inst.add_child(hero)

	var m_raw = _read_json(MANIFEST_PATH)
	var manifest: Dictionary = m_raw if m_raw is Dictionary else {}
	var c_raw = _read_json(COLLIDERS_PATH)
	var colliders: Array = c_raw.get("colliders", []) if c_raw is Dictionary else (c_raw if c_raw is Array else [])
	var s_raw = _read_json(SCATTER_PATH)
	var scatter: Dictionary = s_raw if s_raw is Dictionary else {}

	var walk_img := Image.load_from_file(ProjectSettings.globalize_path(WALKABLE_PATH))
	var road_img := Image.load_from_file(ProjectSettings.globalize_path(ROAD_PATH))
	var h_img := Image.load_from_file(ProjectSettings.globalize_path(HEIGHTMAP_PATH))

	var shots := [
		{"stem": "ruin_rim_tang_kim_tran", "pois": ["TÀNG KIM TRẤN"], "prefer_walled": false, "prefer_bush": true},
		{"stem": "ruin_rim_tribal_ruins", "pois": ["DI TÍCH TIÊN TỔ", "BỘ LẠC MAN TỘC"], "prefer_walled": false, "prefer_bush": true},
		{"stem": "urban_compound_central_plaza", "pois": ["QUẢNG TRƯỜNG TRUNG TÂM", "KHU CHỢ"], "prefer_walled": true, "prefer_bush": false},
		{"stem": "urban_compound_prison_cathedral", "pois": ["NHÀ GIAM", "GIÁO ĐƯỜNG HUYẾT SẮC"], "prefer_walled": true, "prefer_bush": false},
	]

	for shot in shots:
		var focus := _pick_focus_point(
			shot["pois"],
			bool(shot["prefer_walled"]),
			bool(shot["prefer_bush"]),
			manifest, colliders, scatter, walk_img, road_img, h_img
		)
		hero.position = Vector3(focus.x, 0.0, focus.z)
		cam.position = focus + Vector3(0.0, 22.0, 15.0)
		cam.rotation_degrees = Vector3(-55.0, 0.0, 0.0)
		cam.fov = 50.0

		for _f in range(6):
			await process_frame

		var vp_tex := root.get_texture()
		if vp_tex == null:
			printerr("[capture_moba_judge_renders] Viewport texture null (run without --headless!)")
			quit(1)
			return
		var img := vp_tex.get_image()
		if img == null or img.is_empty():
			printerr("[capture_moba_judge_renders] Captured image empty")
			quit(1)
			return

		var stem: String = str(shot["stem"])
		var color_path := OUT_DIR.path_join(stem + ".png")
		var gray_path := OUT_DIR.path_join(stem + "_gray.png")
		img.save_png(color_path)
		_to_grayscale_rgb(img).save_png(gray_path)
		print("[capture_moba_judge_renders] Saved " + color_path + " & _gray.png @ focus=" + str(focus))

	root.remove_child(map_inst)
	map_inst.free()
	quit(0)
