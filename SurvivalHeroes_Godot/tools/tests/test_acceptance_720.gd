extends SceneTree

## Independent Black-Box Acceptance Test (AC-1 through AC-9) for the 720 x 720 m Godot 4.7.2 Map Scene.
##
## Run via:
##   Godot_v4.7.2-stable_mono_win64_console.exe --headless --path D:\5_Projcet\SurvivalHeroes_Godot --script res://tools/tests/test_acceptance_720.gd

const MAP_SCENE_PATH := "res://scenes/world/Map720.tscn"
const LEGACY_SCENE_PATH := "res://scenes/legacy/MainArena.tscn"
const MANIFEST_PATH := "res://assets/maps/map720/poi_manifest.json"
const COLLIDERS_PATH := "res://assets/maps/map720/obstacle_colliders.json"
const SCATTER_PATH := "res://assets/maps/map720/scatter_zones.json"
const HEIGHTMAP_PATH := "res://assets/maps/map720/heightmap.png"
const WALKABLE_PATH := "res://assets/maps/map720/walkable_mask.png"

const GRID_QUADS: int = 360
const GRID_VERTS: int = 361
const CELL_SIZE_M: float = 2.0
const HALF_WORLD_M: float = 360.0

const R3_HEIGHTS := {
	"square_building": [3.8, 2.2],
	"round_hut_cluster": [3.8, 2.2],
	"rectangular_hall": [4.0, 2.5],
	"l_shaped_building": [4.0, 2.5],
	"citadel_fortress": [6.0, 4.5],
	"circular_temple": [6.0, 4.5],
}

var _passed: int = 0
var _failed: int = 0
var _scene_root: Node = null
var _manifest: Dictionary = {}
var _scatter: Dictionary = {}
var _physics_ticks: int = 0
var _physics_done: bool = false


func _check(name: String, cond: bool, detail: String = "") -> bool:
	if cond:
		_passed += 1
		var suffix := " (" + detail + ")" if detail != "" else ""
		print("[PASS] " + name + suffix)
		return true
	_failed += 1
	var fail_suffix := " -> " + detail if detail != "" else ""
	printerr("[FAIL] " + name + fail_suffix)
	return false


func _initialize() -> void:
	print("\n=== Godot 4.7.2 Map720 Scene Black-Box Acceptance (AC-1..AC-9) ===")

	var packed := ResourceLoader.load(MAP_SCENE_PATH) as PackedScene
	if not _check("AC-9.1 Map720.tscn loads as PackedScene", packed != null, MAP_SCENE_PATH):
		quit(1)
		return

	_scene_root = packed.instantiate()
	if not _check("AC-9.2 Map720.tscn instantiates cleanly", _scene_root != null):
		quit(1)
		return

	root.add_child(_scene_root)


func _physics_process(_delta: float) -> bool:
	if _physics_done:
		return true
	_physics_ticks += 1
	if _physics_ticks < 4:
		return false

	_physics_done = true

	var manifest_ok := _load_manifest()
	if not _check("Load poi_manifest.json", manifest_ok):
		quit(1)
		return true

	var colliders_list := _load_colliders_list()
	if not _check("Load obstacle_colliders.json", not colliders_list.is_empty(), "count=" + str(colliders_list.size())):
		quit(1)
		return true

	var scatter_ok := _load_scatter()
	if not _check("Load scatter_zones.json", scatter_ok):
		quit(1)
		return true

	_verify_terrain_chunks()
	_verify_terrain_collider_and_height_invariants()
	_verify_obstacle_colliders_and_divider_walls(colliders_list)
	_verify_static_scatter()
	_verify_pois_and_buildings_r3()
	_verify_poi_labels()
	_verify_jolt_physics_raycasts()
	_verify_scene_text_and_legacy_arena()
	_verify_r1_r4_features(colliders_list)

	print("\n=== Acceptance Summary: " + str(_passed) + " passed, " + str(_failed) + " failed ===")
	quit(0 if _failed == 0 else 1)
	return true


func _load_manifest() -> bool:
	if not FileAccess.file_exists(MANIFEST_PATH):
		return false
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST_PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	_manifest = parsed
	return true


func _load_scatter() -> bool:
	if not FileAccess.file_exists(SCATTER_PATH):
		return false
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(SCATTER_PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	_scatter = parsed
	return true


func _load_colliders_list() -> Array:
	if not FileAccess.file_exists(COLLIDERS_PATH):
		return []
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(COLLIDERS_PATH))
	if typeof(parsed) == TYPE_ARRAY:
		return parsed
	if typeof(parsed) == TYPE_DICTIONARY:
		for k in ["colliders", "obstacle_colliders", "obstacles", "boxes", "items"]:
			if parsed.has(k) and typeof(parsed[k]) == TYPE_ARRAY:
				return parsed[k]
	return []


func _get_shader_material(mesh_inst: MeshInstance3D) -> ShaderMaterial:
	if mesh_inst.material_override is ShaderMaterial:
		return mesh_inst.material_override as ShaderMaterial
	var surf_mat := mesh_inst.get_surface_override_material(0)
	if surf_mat is ShaderMaterial:
		return surf_mat as ShaderMaterial
	if mesh_inst.mesh != null and mesh_inst.mesh.get_surface_count() > 0:
		var m := mesh_inst.mesh.surface_get_material(0)
		if m is ShaderMaterial:
			return m as ShaderMaterial
	return null


func _world_to_obb_local(wx: float, wz: float, bx: float, bz: float, rot_y: float) -> Vector2:
	var dx := wx - bx
	var dz := wz - bz
	var c := cos(rot_y)
	var s := sin(rot_y)
	return Vector2(dx * c - dz * s, dx * s + dz * c)


func _is_point_in_any_building_obb(wx: float, wz: float, buildings: Array, margin_m: float) -> bool:
	for b in buildings:
		var bx := float(b.get("x", 0.0))
		var bz := float(b.get("z", 0.0))
		var hw := float(b.get("width_m", 0.0)) * 0.5 + margin_m
		var hd := float(b.get("depth_m", 0.0)) * 0.5 + margin_m
		var rot_y := float(b.get("rot_y", 0.0))
		var local := _world_to_obb_local(wx, wz, bx, bz, rot_y)
		if absf(local.x) <= hw and absf(local.y) <= hd:
			return true
	return false


func _quad_overlaps_building_obb(qx0: float, qz0: float, quad_size: float, b: Dictionary) -> bool:
	var q_half := quad_size * 0.5
	var q_center := Vector2(qx0 + q_half, qz0 + q_half)
	var bx := float(b.get("x", 0.0))
	var bz := float(b.get("z", 0.0))
	var hw := float(b.get("width_m", 0.0)) * 0.5
	var hd := float(b.get("depth_m", 0.0)) * 0.5
	var rot_y := float(b.get("rot_y", 0.0))

	var c := cos(rot_y)
	var s := sin(rot_y)
	var u_b := Vector2(c, -s)
	var v_b := Vector2(s, c)
	var delta := q_center - Vector2(bx, bz)

	if absf(delta.x) > q_half + hw * absf(u_b.x) + hd * absf(v_b.x):
		return false
	if absf(delta.y) > q_half + hw * absf(u_b.y) + hd * absf(v_b.y):
		return false
	if absf(delta.dot(u_b)) > hw + q_half * (absf(u_b.x) + absf(u_b.y)):
		return false
	if absf(delta.dot(v_b)) > hd + q_half * (absf(v_b.x) + absf(v_b.y)):
		return false
	return true


func _obb_overlaps_obb(
	ax: float, az: float, ahw: float, ahd: float, arot: float,
	bx: float, bz: float, bhw: float, bhd: float, brot: float
) -> bool:
	var ca := cos(arot)
	var sa := sin(arot)
	var cb := cos(brot)
	var sb := sin(brot)
	var ua := Vector2(ca, -sa)
	var va := Vector2(sa, ca)
	var ub := Vector2(cb, -sb)
	var vb := Vector2(sb, cb)
	var delta := Vector2(bx - ax, bz - az)
	for axis in [ua, va, ub, vb]:
		var dist := absf(delta.dot(axis))
		var ra := ahw * absf(ua.dot(axis)) + ahd * absf(va.dot(axis))
		var rb := bhw * absf(ub.dot(axis)) + bhd * absf(vb.dot(axis))
		if dist >= ra + rb - 0.0001:
			return false
	return true


func _circle_overlaps_obb(
	cx: float, cz: float, r: float,
	bx: float, bz: float, bhw: float, bhd: float, brot: float
) -> bool:
	if r <= 0.0:
		return false
	var local := _world_to_obb_local(cx, cz, bx, bz, brot)
	var qx := clampf(local.x, -bhw, bhw)
	var qz := clampf(local.y, -bhd, bhd)
	var dx := local.x - qx
	var dz := local.y - qz
	var rr := maxf(0.0, r - 0.0001)
	return dx * dx + dz * dz < rr * rr


func _is_round_building(b: Dictionary) -> bool:
	var cat := str(b.get("shape_category", ""))
	return cat == "circular_temple" or cat == "round_hut_cluster"


func _obb_overlaps_any_building(ax: float, az: float, ahw: float, ahd: float, arot: float, buildings: Array, margin_m: float = 0.0) -> bool:
	for b in buildings:
		var bx := float(b.get("x", 0.0))
		var bz := float(b.get("z", 0.0))
		if _is_round_building(b):
			var rad := minf(float(b.get("width_m", 0.0)), float(b.get("depth_m", 0.0))) * 0.5 + margin_m
			if _circle_overlaps_obb(bx, bz, rad, ax, az, ahw, ahd, arot):
				return true
		else:
			var bhw := float(b.get("width_m", 0.0)) * 0.5 + margin_m
			var bhd := float(b.get("depth_m", 0.0)) * 0.5 + margin_m
			var brot := float(b.get("rot_y", 0.0))
			if _obb_overlaps_obb(ax, az, ahw, ahd, arot, bx, bz, bhw, bhd, brot):
				return true
	return false


func _circle_overlaps_any_building(cx: float, cz: float, r: float, buildings: Array, margin_m: float = 0.0) -> bool:
	for b in buildings:
		var bx := float(b.get("x", 0.0))
		var bz := float(b.get("z", 0.0))
		if _is_round_building(b):
			var rad := minf(float(b.get("width_m", 0.0)), float(b.get("depth_m", 0.0))) * 0.5 + margin_m
			if Vector2(cx - bx, cz - bz).length() < maxf(0.0, r + rad - 0.0001):
				return true
		else:
			var bhw := float(b.get("width_m", 0.0)) * 0.5 + margin_m
			var bhd := float(b.get("depth_m", 0.0)) * 0.5 + margin_m
			var brot := float(b.get("rot_y", 0.0))
			if _circle_overlaps_obb(cx, cz, r, bx, bz, bhw, bhd, brot):
				return true
	return false


func _get_mesh_height(mesh: Mesh) -> float:
	if mesh is BoxMesh:
		return (mesh as BoxMesh).size.y
	if mesh is CylinderMesh:
		return (mesh as CylinderMesh).height
	return -1.0


func _get_shape_height(shape: Shape3D) -> float:
	if shape is BoxShape3D:
		return (shape as BoxShape3D).size.y
	if shape is CylinderShape3D:
		return (shape as CylinderShape3D).height
	return -1.0


func _verify_terrain_chunks() -> void:
	var chunks_root := _scene_root.get_node_or_null("Terrain720/TerrainChunks")
	if not _check("Terrain720/TerrainChunks node exists", chunks_root != null):
		return

	var chunk_meshes: Array[MeshInstance3D] = []
	for c in chunks_root.get_children():
		if c is MeshInstance3D:
			chunk_meshes.append(c as MeshInstance3D)

	_check(
		"TerrainChunks has 9 MeshInstance3D chunks",
		chunk_meshes.size() == 9,
		"chunks=" + str(chunk_meshes.size())
	)
	if chunk_meshes.is_empty():
		return

	var combined_aabb := AABB()
	var first := true
	var bad_shader_chunks := 0
	for mi in chunk_meshes:
		var local_aabb := mi.get_aabb()
		var world_aabb := mi.global_transform * local_aabb
		if first:
			combined_aabb = world_aabb
			first = false
		else:
			combined_aabb = combined_aabb.merge(world_aabb)

		var smat := _get_shader_material(mi)
		if smat == null:
			bad_shader_chunks += 1
			continue
		var t_h = smat.get_shader_parameter("heightmap")
		var t_r = smat.get_shader_parameter("road_mask")
		var t_reg = smat.get_shader_parameter("region_mask")
		if not (t_h is Texture2D and t_r is Texture2D and t_reg is Texture2D):
			bad_shader_chunks += 1

	var aabb_min := combined_aabb.position
	var aabb_max := combined_aabb.position + combined_aabb.size
	var spans_720 := (
		absf(aabb_min.x - (-360.0)) <= 0.5
		and absf(aabb_max.x - 360.0) <= 0.5
		and absf(aabb_min.z - (-360.0)) <= 0.5
		and absf(aabb_max.z - 360.0) <= 0.5
	)
	_check(
		"TerrainChunks combined AABB spans 720 x 720 m [-360, +360]",
		spans_720,
		"min=" + str(aabb_min) + ", max=" + str(aabb_max)
	)
	_check(
		"All 9 chunks use ShaderMaterial with non-null heightmap, road_mask, region_mask",
		bad_shader_chunks == 0,
		"invalid_chunks=" + str(bad_shader_chunks)
	)


func _verify_terrain_collider_and_height_invariants() -> void:
	var col_node := _scene_root.get_node_or_null("Terrain720/TerrainCollider") as CollisionShape3D
	if not _check("Terrain720/TerrainCollider is CollisionShape3D", col_node != null):
		return
	var hshape := col_node.shape as HeightMapShape3D
	var ok_shape := (
		hshape != null
		and hshape.map_width == GRID_VERTS
		and hshape.map_depth == GRID_VERTS
		and col_node.scale.distance_to(Vector3(2.0, 1.0, 2.0)) <= 0.01
	)
	_check(
		"TerrainCollider has HeightMapShape3D (361x361, scale=(2,1,2))",
		ok_shape,
		"w=" + str(hshape.map_width if hshape else -1) + ", d=" + str(hshape.map_depth if hshape else -1) + ", scale=" + str(col_node.scale)
	)
	if not ok_shape:
		return

	var map_data: PackedFloat32Array = hshape.map_data
	if not _check("HeightMapShape3D.map_data has 361*361 entries", map_data.size() == GRID_VERTS * GRID_VERTS, "size=" + str(map_data.size())):
		return

	var buildings: Array = _manifest.get("buildings", [])
	var building_flat := PackedByteArray()
	building_flat.resize(GRID_VERTS * GRID_VERTS)
	building_flat.fill(0)

	# AC-2: Every vertex inside any building OBB + 2.0m must have abs(Y) <= 0.001
	var bad_obb_verts := 0
	var worst_obb_err := 0.0
	for gz in range(GRID_VERTS):
		var wz := -HALF_WORLD_M + float(gz) * CELL_SIZE_M
		for gx in range(GRID_VERTS):
			var wx := -HALF_WORLD_M + float(gx) * CELL_SIZE_M
			if _is_point_in_any_building_obb(wx, wz, buildings, 2.0):
				var idx := gz * GRID_VERTS + gx
				building_flat[idx] = 1
				var y_val := absf(map_data[idx])
				if y_val > 0.001:
					bad_obb_verts += 1
					worst_obb_err = maxf(worst_obb_err, y_val)

	_check(
		"AC-2 Every HeightMapShape3D vertex inside building OBB + 2.0m has abs(Y) <= 0.001m",
		bad_obb_verts == 0,
		"bad_verts=" + str(bad_obb_verts) + ", max_y=" + str(worst_obb_err)
	)

	# AC-2: All 4 corners of every 2x2m quad overlapping an unexpanded building OBB must have abs(Y) <= 0.001
	var bad_quad_corners := 0
	var worst_quad_err := 0.0
	for gz in range(GRID_QUADS):
		var qz0 := -HALF_WORLD_M + float(gz) * CELL_SIZE_M
		for gx in range(GRID_QUADS):
			var qx0 := -HALF_WORLD_M + float(gx) * CELL_SIZE_M
			var overlaps := false
			for b in buildings:
				if _quad_overlaps_building_obb(qx0, qz0, CELL_SIZE_M, b):
					overlaps = true
					break
			if overlaps:
				var corner_indices := [
					gz * GRID_VERTS + gx,
					gz * GRID_VERTS + (gx + 1),
					(gz + 1) * GRID_VERTS + gx,
					(gz + 1) * GRID_VERTS + (gx + 1),
				]
				for idx in corner_indices:
					building_flat[idx] = 1
					var cy := absf(map_data[idx])
					if cy > 0.001:
						bad_quad_corners += 1
						worst_quad_err = maxf(worst_quad_err, cy)

	_check(
		"AC-2 All 4 corners of quads overlapping building OBBs have abs(Y) <= 0.001m",
		bad_quad_corners == 0,
		"bad_corners=" + str(bad_quad_corners) + ", max_y=" + str(worst_quad_err)
	)

	# Regression check: Perimeter edge slopes must not have isolated 1.20m clamp drops flanked on opposite sides by >= 9.5m vertices,
	# nor any non-building vertex surrounded on all 4 cardinal sides by >= 9.5m perimeter vertices with yc < 9.0m
	var perimeter_pits := 0
	var first_pit := ""
	for gz in range(1, GRID_VERTS - 1):
		for gx in range(1, GRID_VERTS - 1):
			var idx := gz * GRID_VERTS + gx
			if building_flat[idx] == 1:
				continue
			var yc := map_data[idx]
			if yc >= 9.0:
				continue
			var yl := map_data[gz * GRID_VERTS + (gx - 1)]
			var yr := map_data[gz * GRID_VERTS + (gx + 1)]
			var yu := map_data[(gz - 1) * GRID_VERTS + gx]
			var yd := map_data[(gz + 1) * GRID_VERTS + gx]
			var flanked_opp := (yl >= 9.5 and yr >= 9.5) or (yu >= 9.5 and yd >= 9.5)
			var surrounded_4 := (yl >= 9.5 and yr >= 9.5 and yu >= 9.5 and yd >= 9.5)
			if (flanked_opp and absf(yc - 1.20) <= 0.02) or surrounded_4:
				perimeter_pits += 1
				if first_pit == "":
					first_pit = "(%d,%d) yc=%.3f neighbors=(%.2f,%.2f,%.2f,%.2f)" % [gx, gz, yc, yl, yr, yu, yd]

	_check(
		"Perimeter slopes have 0 isolated 1.20m clamp drops (flanked by >= 9.5m) or 4-sided pits",
		perimeter_pits == 0,
		"pits=" + str(perimeter_pits) + (" (" + first_pit + ")" if first_pit != "" else "")
	)

	# AC-3: Every interior non-perimeter vertex in HeightMapShape3D.map_data is <= 1.201m (and global max <= 14.05m)
	var h_img := Image.load_from_file(ProjectSettings.globalize_path(HEIGHTMAP_PATH))
	if not _check("AC-3 Load heightmap.png for interior vertex classification", h_img != null):
		return
	var img_w := h_img.get_width()
	var img_h := h_img.get_height()

	var bad_int_verts := 0
	var max_int_y := 0.0
	var global_max_y := -999.0
	for gz in range(GRID_VERTS):
		var py_c := clampi(int(round(float(gz) / float(GRID_QUADS) * float(img_h - 1))), 0, img_h - 1)
		for gx in range(GRID_VERTS):
			var yv := map_data[gz * GRID_VERTS + gx]
			global_max_y = maxf(global_max_y, yv)
			var px_c := clampi(int(round(float(gx) / float(GRID_QUADS) * float(img_w - 1))), 0, img_w - 1)
			var max_px_win := 0
			for dy in range(-1, 2):
				var sy := clampi(py_c + dy, 0, img_h - 1)
				for dx in range(-1, 2):
					var sx := clampi(px_c + dx, 0, img_w - 1)
					var pval := int(round(h_img.get_pixel(sx, sy).r * 255.0))
					if pval > max_px_win:
						max_px_win = pval
			if max_px_win <= 19:
				max_int_y = maxf(max_int_y, yv)
				if yv > 1.201 or yv < -0.001:
					bad_int_verts += 1

	_check(
		"AC-3 All interior non-perimeter vertices in HeightMapShape3D <= 1.201m (and global max <= 14.05m)",
		bad_int_verts == 0 and global_max_y <= 14.05,
		"bad_int_verts=" + str(bad_int_verts) + ", max_int_y=" + str(max_int_y) + ", global_max_y=" + str(global_max_y)
	)


func _verify_obstacle_colliders_and_divider_walls(colliders_list: Array) -> void:
	var obs_root := _scene_root.get_node_or_null("ObstacleColliders") as StaticBody3D
	if not _check("ObstacleColliders StaticBody3D exists", obs_root != null):
		return

	var buildings: Array = _manifest.get("buildings", [])
	var col_nodes: Array[CollisionShape3D] = []
	var bad_box_cols := 0
	var obs_in_building := 0
	for c in obs_root.get_children():
		if c is CollisionShape3D:
			var cs := c as CollisionShape3D
			col_nodes.append(cs)
			if not (cs.shape is BoxShape3D):
				bad_box_cols += 1
			else:
				var box := cs.shape as BoxShape3D
				if _obb_overlaps_any_building(cs.global_position.x, cs.global_position.z, box.size.x * 0.5, box.size.z * 0.5, cs.rotation.y, buildings, 0.0):
					obs_in_building += 1
		else:
			bad_box_cols += 1

	_check(
		"ObstacleColliders count matches obstacle_colliders.json, all BoxShape3D, and 0 SAT overlap with building OBBs",
		col_nodes.size() == colliders_list.size() and bad_box_cols == 0 and obs_in_building == 0,
		"scene=" + str(col_nodes.size()) + ", json=" + str(colliders_list.size()) + ", bad=" + str(bad_box_cols) + ", in_building=" + str(obs_in_building)
	)

	var expected_dividers: Array[Dictionary] = []
	for entry in colliders_list:
		if entry is Dictionary and str(entry.get("kind", "")) == "divider_wall":
			expected_dividers.append(entry)

	var div_root := _scene_root.get_node_or_null("DividerWalls") as Node3D
	if not _check("AC-4 DividerWalls Node3D exists", div_root != null):
		return

	var dw_nodes: Array[MeshInstance3D] = []
	var bad_dw_meshes := 0
	var dw_in_building := 0
	for c in div_root.get_children():
		if c is MeshInstance3D:
			var mi := c as MeshInstance3D
			dw_nodes.append(mi)
			if not (mi.mesh is BoxMesh):
				bad_dw_meshes += 1
			else:
				var bsize := (mi.mesh as BoxMesh).size
				if bsize.y < 2.5 - 0.001 or bsize.y > 3.5 + 0.001:
					bad_dw_meshes += 1
				if _obb_overlaps_any_building(mi.global_position.x, mi.global_position.z, bsize.x * 0.5, bsize.z * 0.5, mi.rotation.y, buildings, 0.0):
					dw_in_building += 1
		else:
			bad_dw_meshes += 1

	# Verify 1:1 correspondence with divider_wall JSON entries
	var unmatched_dividers := 0
	for d_entry in expected_dividers:
		var dx := float(d_entry.get("x", 0.0))
		var dz := float(d_entry.get("z", 0.0))
		var dw := float(d_entry.get("w", 0.0))
		var dd := float(d_entry.get("d", 0.0))
		var dh := float(d_entry.get("h", 0.0))
		var drot := float(d_entry.get("rot_y", 0.0))
		var found := false
		for mi in dw_nodes:
			if Vector2(mi.position.x - dx, mi.position.z - dz).length() <= 0.05:
				var bmesh := mi.mesh as BoxMesh
				if bmesh != null and absf(bmesh.size.x - dw) <= 0.05 and absf(bmesh.size.y - dh) <= 0.05 and absf(bmesh.size.z - dd) <= 0.05:
					if absf(wrapf(mi.rotation.y - drot, -PI, PI)) <= 0.02:
						found = true
						break
		if not found:
			unmatched_dividers += 1

	_check(
		"AC-4 DividerWalls matches divider_wall JSON entries 1:1 (count > 0, 2.5 <= size.y <= 3.5, outside building OBBs)",
		expected_dividers.size() > 0
		and dw_nodes.size() == expected_dividers.size()
		and bad_dw_meshes == 0
		and unmatched_dividers == 0
		and dw_in_building == 0,
		"scene=" + str(dw_nodes.size()) + ", json=" + str(expected_dividers.size()) + ", bad_mesh=" + str(bad_dw_meshes) + ", unmatched=" + str(unmatched_dividers) + ", in_building=" + str(dw_in_building)
	)


func _verify_multimesh_persistence(label: String, mm_inst: MultiMeshInstance3D, expected_count: int) -> bool:
	if mm_inst == null or mm_inst.multimesh == null:
		return _check(label + " MultiMesh persistence", false, "missing MultiMeshInstance3D or MultiMesh")
	var mm := mm_inst.multimesh
	var stride := 16 if mm.use_colors else 12
	var buf: PackedFloat32Array = mm.buffer
	var expected_buf := expected_count * stride
	var non_zero_origins := 0
	var bad_colors := 0
	if mm.instance_count > 0 and buf.size() == mm.instance_count * stride:
		for i in range(mm.instance_count):
			var base := i * stride
			var origin := Vector3(buf[base + 3], buf[base + 7], buf[base + 11])
			if origin.length() > 0.01:
				non_zero_origins += 1
			if mm.use_colors:
				var col := Color(buf[base + 12], buf[base + 13], buf[base + 14], buf[base + 15])
				if absf(col.a - 1.0) > 0.02 or (col.r <= 0.001 and col.g <= 0.001 and col.b <= 0.001):
					bad_colors += 1
	var ok := (
		mm.transform_format == MultiMesh.TRANSFORM_3D
		and mm.use_colors
		and mm.instance_count > 0
		and mm.instance_count == expected_count
		and buf.size() == expected_buf
		and non_zero_origins >= maxi(1, mm.instance_count - 1)
		and bad_colors == 0
	)
	return _check(
		label + " MultiMesh persistence (buffer==count*16, non-zero origins & colors)",
		ok,
		"count=" + str(mm.instance_count) + "/" + str(expected_count) + ", buf=" + str(buf.size()) + "/" + str(expected_buf) + ", non_zero_origins=" + str(non_zero_origins) + ", bad_colors=" + str(bad_colors)
	)


func _verify_multimesh_flex(label: String, mm_inst: MultiMeshInstance3D, min_expected: int, exact_match: bool = true) -> bool:
	if mm_inst == null or mm_inst.multimesh == null:
		return _check(label + " MultiMesh persistence", false, "missing MultiMeshInstance3D or MultiMesh")
	var mm := mm_inst.multimesh
	var stride := 16 if mm.use_colors else 12
	var buf: PackedFloat32Array = mm.buffer
	var expected_buf := mm.instance_count * stride
	var non_zero_origins := 0
	var bad_colors := 0
	if mm.instance_count > 0 and buf.size() == expected_buf:
		for i in range(mm.instance_count):
			var base := i * stride
			var origin := Vector3(buf[base + 3], buf[base + 7], buf[base + 11])
			if origin.length() > 0.01:
				non_zero_origins += 1
			if mm.use_colors:
				var col := Color(buf[base + 12], buf[base + 13], buf[base + 14], buf[base + 15])
				if absf(col.a - 1.0) > 0.02 or (col.r <= 0.001 and col.g <= 0.001 and col.b <= 0.001):
					bad_colors += 1
	var count_ok := (mm.instance_count == min_expected) if exact_match else (mm.instance_count >= min_expected)
	var ok := (
		mm.transform_format == MultiMesh.TRANSFORM_3D
		and mm.instance_count > 0
		and count_ok
		and buf.size() == expected_buf
		and non_zero_origins >= maxi(1, mm.instance_count - 1)
		and bad_colors == 0
	)
	return _check(
		label + " MultiMesh persistence",
		ok,
		"count=" + str(mm.instance_count) + ("==" if exact_match else ">=") + str(min_expected) + ", buf=" + str(buf.size()) + "/" + str(expected_buf) + ", non_zero=" + str(non_zero_origins)
	)


func _verify_static_scatter() -> void:
	var scatter_root := _scene_root.get_node_or_null("StaticScatter") as Node3D
	if not _check("AC-5 StaticScatter Node3D exists", scatter_root != null):
		return

	var large_clusters: Array = _scatter.get("large_clusters", [])
	var isolated_dots: Array = _scatter.get("isolated_dots", [])
	var neg_z_clusters: Array = _scatter.get("neg_z_clusters", [])
	var expected_pcols := 0
	var expected_rocks := 0
	var expected_trees := 0
	for cl in large_clusters:
		if cl is Dictionary:
			expected_pcols += (cl.get("perimeter_colliders", []) as Array).size()
			expected_rocks += (cl.get("rocks", []) as Array).size()
			expected_trees += (cl.get("trees", []) as Array).size()
	for ncl in neg_z_clusters:
		if ncl is Dictionary:
			expected_rocks += (ncl.get("rocks", []) as Array).size()
			expected_trees += (ncl.get("trees", []) as Array).size()
	for dot in isolated_dots:
		if dot is Dictionary:
			var dk := str(dot.get("kind", ""))
			if dk == "rock":
				expected_rocks += 1
			elif dk == "tree":
				expected_trees += 1

	var rocks_mm := scatter_root.get_node_or_null("RocksMultiMesh") as MultiMeshInstance3D
	var trunks_mm := scatter_root.get_node_or_null("TreeTrunksMultiMesh") as MultiMeshInstance3D
	var canopies_mm := scatter_root.get_node_or_null("TreeCanopiesMultiMesh") as MultiMeshInstance3D

	_verify_multimesh_persistence("AC-5 RocksMultiMesh", rocks_mm, expected_rocks)
	_verify_multimesh_persistence("AC-5 TreeTrunksMultiMesh", trunks_mm, expected_trees)
	_verify_multimesh_persistence("AC-5 TreeCanopiesMultiMesh", canopies_mm, expected_trees)

	var buildings: Array = _manifest.get("buildings", [])

	var large_cols := scatter_root.get_node_or_null("LargeClusterColliders") as StaticBody3D
	var lc_count := 0
	var lc_bad := 0
	var lc_in_building := 0
	if large_cols != null:
		for c in large_cols.get_children():
			if c is CollisionShape3D and (c as CollisionShape3D).shape is BoxShape3D:
				lc_count += 1
				var cs := c as CollisionShape3D
				var box := cs.shape as BoxShape3D
				if _obb_overlaps_any_building(cs.global_position.x, cs.global_position.z, box.size.x * 0.5, box.size.z * 0.5, cs.rotation.y, buildings, 0.0):
					lc_in_building += 1
			else:
				lc_bad += 1

	_check(
		"AC-5 LargeClusterColliders count == sum(perimeter_colliders) and 0 SAT overlap with building OBBs",
		large_cols != null and lc_count > 0 and lc_count == expected_pcols and lc_bad == 0 and lc_in_building == 0,
		"scene=" + str(lc_count) + ", json=" + str(expected_pcols) + ", bad=" + str(lc_bad) + ", in_building=" + str(lc_in_building)
	)

	var dot_cols := scatter_root.get_node_or_null("IsolatedDotColliders") as StaticBody3D
	var dc_count := 0
	var dc_bad := 0
	var dc_in_building := 0
	if dot_cols != null:
		for c in dot_cols.get_children():
			if c is CollisionShape3D:
				var cs := c as CollisionShape3D
				if cs.shape is CylinderShape3D:
					dc_count += 1
					var cyl := cs.shape as CylinderShape3D
					if _circle_overlaps_any_building(cs.global_position.x, cs.global_position.z, cyl.radius, buildings, 0.0):
						dc_in_building += 1
				elif cs.shape is BoxShape3D:
					dc_count += 1
					var box := cs.shape as BoxShape3D
					if _obb_overlaps_any_building(cs.global_position.x, cs.global_position.z, box.size.x * 0.5, box.size.z * 0.5, cs.rotation.y, buildings, 0.0):
						dc_in_building += 1
				else:
					dc_bad += 1
			else:
				dc_bad += 1

	_check(
		"AC-5 IsolatedDotColliders count == isolated_dots.size() and 0 SAT/circle overlap with building OBBs",
		dot_cols != null and dc_count > 0 and dc_count == isolated_dots.size() and dc_bad == 0 and dc_in_building == 0,
		"scene=" + str(dc_count) + ", json=" + str(isolated_dots.size()) + ", bad=" + str(dc_bad) + ", in_building=" + str(dc_in_building)
	)


func _collect_building_nodes(pois_root: Node) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for child in pois_root.get_children():
		if child.get_node_or_null("Walls") != null or child.get_node_or_null("Roof") != null:
			if child is Node3D:
				out.append(child as Node3D)
		else:
			for sub in child.get_children():
				if sub is Node3D and (sub.get_node_or_null("Walls") != null or sub.get_node_or_null("Roof") != null or sub.has_meta("poi_id")):
					out.append(sub as Node3D)
	return out


func _verify_pois_and_buildings_r3() -> void:
	var pois_root := _scene_root.get_node_or_null("POIs")
	if not _check("POIs root node exists", pois_root != null):
		return

	var manifest_buildings: Array = _manifest.get("buildings", [])
	var expected_count := int(_manifest.get("building_count", manifest_buildings.size()))
	var building_nodes := _collect_building_nodes(pois_root)

	_check(
		"POIs building node count matches poi_manifest.json building_count",
		building_nodes.size() == expected_count,
		"scene=" + str(building_nodes.size()) + ", manifest=" + str(expected_count)
	)

	var by_id: Dictionary = {}
	var by_name: Dictionary = {}
	for b in manifest_buildings:
		var bid := str(b.get("id", ""))
		var bname := str(b.get("name", ""))
		if bid != "":
			by_id[bid] = b
		if bname != "":
			by_name[bname] = b

	var missing_parts := 0
	var missing_wall_col := 0
	var non_separate_roof := 0
	var missing_floor_foundation := 0
	var total_loot_markers := 0
	var transform_mismatches := 0
	var first_mismatch := ""

	var cat_counts := {}
	var cat_bad := {}
	for k in R3_HEIGHTS.keys():
		cat_counts[k] = 0
		cat_bad[k] = 0
	var first_r3_err := ""

	for node in building_nodes:
		var walls := node.get_node_or_null("Walls") as MeshInstance3D
		var roof := node.get_node_or_null("Roof") as MeshInstance3D
		var slot := node.get_node_or_null("PrefabSlot")
		var fnd := node.get_node_or_null("Foundation") as MeshInstance3D
		var flr := node.get_node_or_null("Floor") as MeshInstance3D
		var lmarkers := node.get_node_or_null("LootMarkers")
		if fnd == null or fnd.mesh == null or flr == null or flr.mesh == null or not (flr.material_override is ShaderMaterial) or lmarkers == null or lmarkers.get_child_count() == 0:
			missing_floor_foundation += 1
		else:
			total_loot_markers += lmarkers.get_child_count()
		if walls == null or roof == null or slot == null:
			missing_parts += 1
		else:
			if walls == roof or walls.is_ancestor_of(roof) or roof.is_ancestor_of(walls):
				non_separate_roof += 1
			var wcol := walls.find_child("WallCollider", true, false)
			if wcol == null:
				missing_wall_col += 1

		var matched: Dictionary = {}
		if node.has_meta("poi_id") and by_id.has(str(node.get_meta("poi_id"))):
			matched = by_id[str(node.get_meta("poi_id"))]
		elif by_id.has(node.name):
			matched = by_id[node.name]
		elif by_name.has(node.name):
			matched = by_name[node.name]

		if matched.is_empty():
			transform_mismatches += 1
			if first_mismatch == "":
				first_mismatch = "unmatched:" + node.name
			continue

		var mx := float(matched.get("x", 0.0))
		var mz := float(matched.get("z", 0.0))
		var mrot := float(matched.get("rot_y", 0.0))
		var pos_err := Vector2(node.global_position.x - mx, node.global_position.z - mz).length()
		var rot_err := absf(wrapf(node.rotation.y - mrot, -PI, PI))
		if pos_err > 0.05 or rot_err > 0.02 or absf(node.global_position.y) > 0.01:
			transform_mismatches += 1
			if first_mismatch == "":
				first_mismatch = node.name + " pos_err=" + str(pos_err) + " rot_err=" + str(rot_err) + " y=" + str(node.global_position.y)

		var cat := str(matched.get("shape_category", ""))
		if R3_HEIGHTS.has(cat):
			cat_counts[cat] += 1
			var exp_wh: float = float(R3_HEIGHTS[cat][0])
			var exp_rh: float = float(R3_HEIGHTS[cat][1])
			var exp_roof_y := exp_wh + exp_rh * 0.5
			var ok_r3 := true
			if walls == null or walls.mesh == null or roof == null or roof.mesh == null:
				ok_r3 = false
			else:
				var wm_h := _get_mesh_height(walls.mesh)
				var rm_h := _get_mesh_height(roof.mesh)
				var wcol_node := walls.get_node_or_null("WallCollider") as StaticBody3D
				var wc_h := -1.0
				if wcol_node != null and wcol_node.get_child_count() > 0:
					var cs := wcol_node.get_child(0) as CollisionShape3D
					if cs != null and cs.shape != null:
						wc_h = _get_shape_height(cs.shape)
				if (
					absf(wm_h - exp_wh) > 0.01
					or absf(wc_h - exp_wh) > 0.01
					or absf(walls.position.y - exp_wh * 0.5) > 0.01
					or absf(rm_h - exp_rh) > 0.01
					or absf(roof.position.y - exp_roof_y) > 0.01
				):
					ok_r3 = false
					if first_r3_err == "":
						first_r3_err = "%s(%s): wm=%.2f wc=%.2f wy=%.2f rm=%.2f ry=%.2f != (%.2f, %.2f)" % [
							node.name, cat, wm_h, wc_h, walls.position.y, rm_h, roof.position.y, exp_wh, exp_rh
						]
			if not ok_r3:
				cat_bad[cat] += 1

	_check(
		"Every building has separated Walls (+WallCollider), Roof, and PrefabSlot",
		missing_parts == 0 and missing_wall_col == 0 and non_separate_roof == 0,
		"missing_parts=" + str(missing_parts) + ", missing_wall_col=" + str(missing_wall_col) + ", non_sep_roof=" + str(non_separate_roof)
	)
	_check(
		"AC-10 Every building has Foundation plinth, ShaderMaterial Floor slab, and interior LootMarkers",
		missing_floor_foundation == 0 and total_loot_markers >= building_nodes.size(),
		"missing=" + str(missing_floor_foundation) + ", loot_markers=" + str(total_loot_markers)
	)
	_check(
		"Building world positions (Y=0) and rotations match poi_manifest.json",
		transform_mismatches == 0,
		"mismatches=" + str(transform_mismatches) + (" (" + first_mismatch + ")" if first_mismatch != "" else "")
	)

	_check(
		"AC-6 square_building & round_hut_cluster have Walls=3.8m, Roof=2.2m (y=4.9m)",
		(cat_counts["square_building"] + cat_counts["round_hut_cluster"]) > 0
		and (cat_bad["square_building"] + cat_bad["round_hut_cluster"]) == 0,
		"sq=" + str(cat_counts["square_building"]) + ", hut=" + str(cat_counts["round_hut_cluster"]) + ", bad=" + str(cat_bad["square_building"] + cat_bad["round_hut_cluster"]) + (" (" + first_r3_err + ")" if first_r3_err != "" else "")
	)
	_check(
		"AC-7 rectangular_hall & l_shaped_building have Walls=4.0m, Roof=2.5m (y=5.25m)",
		(cat_counts["rectangular_hall"] + cat_counts["l_shaped_building"]) > 0
		and (cat_bad["rectangular_hall"] + cat_bad["l_shaped_building"]) == 0,
		"hall=" + str(cat_counts["rectangular_hall"]) + ", l=" + str(cat_counts["l_shaped_building"]) + ", bad=" + str(cat_bad["rectangular_hall"] + cat_bad["l_shaped_building"])
	)
	_check(
		"AC-8 citadel_fortress & circular_temple have Walls=6.0m, Roof=4.5m (y=8.25m)",
		(cat_counts["citadel_fortress"] + cat_counts["circular_temple"]) > 0
		and (cat_bad["citadel_fortress"] + cat_bad["circular_temple"]) == 0,
		"citadel=" + str(cat_counts["citadel_fortress"]) + ", temple=" + str(cat_counts["circular_temple"]) + ", bad=" + str(cat_bad["citadel_fortress"] + cat_bad["circular_temple"])
	)


func _verify_poi_labels() -> void:
	var labels_root := _scene_root.get_node_or_null("POILabels")
	if not _check("POILabels node exists", labels_root != null):
		return
	var label_count := 0
	var low_labels := 0
	for c in labels_root.get_children():
		if c is Label3D:
			label_count += 1
			if (c as Label3D).position.y < 12.0:
				low_labels += 1
	_check(
		"POILabels has 22 Label3D nodes all at Y >= 12.0m (clearing 10.5m citadel roofs)",
		label_count == 22 and low_labels == 0,
		"count=" + str(label_count) + ", below_12m=" + str(low_labels)
	)


func _collect_building_wall_rids() -> Array[RID]:
	var rids: Array[RID] = []
	var pois_root := _scene_root.get_node_or_null("POIs")
	if pois_root == null:
		return rids
	for b_node in _collect_building_nodes(pois_root):
		var wcol := b_node.get_node_or_null("Walls/WallCollider")
		if wcol is CollisionObject3D:
			rids.append((wcol as CollisionObject3D).get_rid())
	return rids


func _verify_jolt_physics_raycasts() -> void:
	var world_3d: World3D = root.get_world_3d()
	if not _check("World3D available for Jolt raycast probe", world_3d != null):
		return
	var space: PhysicsDirectSpaceState3D = world_3d.direct_space_state
	if not _check("DirectSpaceState3D available", space != null):
		return

	var h_img := Image.load_from_file(ProjectSettings.globalize_path(HEIGHTMAP_PATH))
	var w_img := Image.load_from_file(ProjectSettings.globalize_path(WALKABLE_PATH))
	if not _check("Load heightmap.png & walkable_mask.png for Jolt probes", h_img != null and w_img != null):
		return

	var terrain_body := _scene_root.get_node_or_null("Terrain720")
	var obs_body := _scene_root.get_node_or_null("ObstacleColliders")
	var obs_exclude: Array[RID] = []
	if obs_body is CollisionObject3D:
		obs_exclude.append((obs_body as CollisionObject3D).get_rid())
	var wall_exclude := _collect_building_wall_rids()

	var buildings: Array = _manifest.get("buildings", [])

	# AC-1: Perimeter belt & corners Jolt raycasts (10.0 <= Y <= 14.05 m)
	var perim_samples: Array[Vector2] = [
		Vector2(-355.0, -355.0),
		Vector2(355.0, -355.0),
		Vector2(-355.0, 355.0),
		Vector2(355.0, 355.0),
	]
	for py in range(24, 1000, 96):
		for px in range(24, 1000, 96):
			var wx := (float(px) / 1024.0 - 0.5) * 720.0
			var wz := (float(py) / 1024.0 - 0.5) * 720.0
			if _is_point_in_any_building_obb(wx, wz, buildings, 3.0):
				continue
			var all_perim := true
			for dy in range(-3, 4):
				for dx in range(-3, 4):
					var hc := int(round(h_img.get_pixel(px + dx, py + dy).r * 255.0))
					if hc < 160:
						all_perim = false
						break
				if not all_perim:
					break
			if all_perim and perim_samples.size() < 10:
				perim_samples.append(Vector2(wx, wz))

	var perim_hits := 0
	var perim_bad: Array[String] = []
	for pt in perim_samples:
		var q_any := PhysicsRayQueryParameters3D.create(Vector3(pt.x, 100.0, pt.y), Vector3(pt.x, -50.0, pt.y))
		var hit_any: Dictionary = space.intersect_ray(q_any)
		var q_terr := PhysicsRayQueryParameters3D.create(Vector3(pt.x, 100.0, pt.y), Vector3(pt.x, -50.0, pt.y))
		q_terr.exclude = obs_exclude
		var hit_terr: Dictionary = space.intersect_ray(q_terr)
		if hit_any.is_empty() or hit_terr.is_empty():
			perim_bad.append("miss@" + str(pt))
		else:
			var y_any: float = (hit_any["position"] as Vector3).y
			var y_terr: float = (hit_terr["position"] as Vector3).y
			if y_any >= 10.0 and y_any <= 14.05 and y_terr >= 10.0 and y_terr <= 14.05:
				perim_hits += 1
			else:
				perim_bad.append("y_any=" + str(y_any) + ",y_terr=" + str(y_terr) + "@" + str(pt))

	_check(
		"AC-1 Jolt raycasts at perimeter corners/belt hit 10.0 <= Y <= 14.05m",
		perim_samples.size() >= 4 and perim_hits == perim_samples.size(),
		"hits=" + str(perim_hits) + "/" + str(perim_samples.size()) + ", bad=" + str(perim_bad)
	)

	# AC-2: Walkable ground & building base Jolt raycasts (abs(Y) <= 0.05m)
	var walkable_samples: Array[Vector2] = []
	for py in range(180, 860, 48):
		for px in range(180, 860, 48):
			var wx := (float(px) / 1024.0 - 0.5) * 720.0
			var wz := (float(py) / 1024.0 - 0.5) * 720.0
			if _is_point_in_any_building_obb(wx, wz, buildings, 3.0):
				continue
			var all_walk_flat := true
			for dy in range(-5, 6):
				for dx in range(-5, 6):
					var w_n := int(round(w_img.get_pixel(px + dx, py + dy).r * 255.0))
					var h_n := int(round(h_img.get_pixel(px + dx, py + dy).r * 255.0))
					if w_n < 200 or h_n > 0:
						all_walk_flat = false
						break
				if not all_walk_flat:
					break
			if all_walk_flat:
				walkable_samples.append(Vector2(wx, wz))
				if walkable_samples.size() >= 6:
					break
		if walkable_samples.size() >= 6:
			break

	var walk_hits := 0
	var walk_bad: Array[String] = []
	for pt in walkable_samples:
		var q_w := PhysicsRayQueryParameters3D.create(Vector3(pt.x, 100.0, pt.y), Vector3(pt.x, -50.0, pt.y))
		var hit_w: Dictionary = space.intersect_ray(q_w)
		if hit_w.is_empty():
			walk_bad.append("miss@" + str(pt))
		else:
			var hy: float = (hit_w["position"] as Vector3).y
			if absf(hy) <= 0.05:
				walk_hits += 1
			else:
				walk_bad.append("y=" + str(hy) + "@" + str(pt))

	var bldg_base_hits := 0
	var bldg_base_bad: Array[String] = []
	for b in buildings:
		var bx := float(b.get("x", 0.0))
		var bz := float(b.get("z", 0.0))
		var q_b := PhysicsRayQueryParameters3D.create(Vector3(bx, 100.0, bz), Vector3(bx, -50.0, bz))
		q_b.exclude = wall_exclude
		var hit_b: Dictionary = space.intersect_ray(q_b)
		if hit_b.is_empty():
			bldg_base_bad.append("miss@" + str(b.get("name", "?")))
		else:
			var by_hit: float = (hit_b["position"] as Vector3).y
			if absf(by_hit) <= 0.05:
				bldg_base_hits += 1
			else:
				bldg_base_bad.append(str(b.get("name", "?")) + ":y=" + str(by_hit))

	_check(
		"AC-2 Jolt raycasts at walkable ground & ALL building bases hit abs(Y) <= 0.05m",
		walkable_samples.size() >= 4 and walk_hits == walkable_samples.size() and buildings.size() > 0 and bldg_base_hits == buildings.size(),
		"walk=" + str(walk_hits) + "/" + str(walkable_samples.size()) + ", buildings=" + str(bldg_base_hits) + "/" + str(buildings.size()) + ", walk_bad=" + str(walk_bad) + ", bldg_bad=" + str(bldg_base_bad.slice(0, 5))
	)

	# AC-3: Plateau top Jolt raycasts hit Terrain720 directly at 0.80 <= Y <= 1.21m (not blocked by LargeClusterColliders)
	var plateau_samples: Array[Vector2] = []
	for py in range(100, 924, 6):
		for px in range(100, 924, 6):
			var wx := (float(px) / 1024.0 - 0.5) * 720.0
			var wz := (float(py) / 1024.0 - 0.5) * 720.0
			if _is_point_in_any_building_obb(wx, wz, buildings, 2.5):
				continue
			var all_plat := true
			for dy in range(-2, 3):
				for dx in range(-2, 3):
					var hp := int(round(h_img.get_pixel(px + dx, py + dy).r * 255.0))
					if hp < 13 or hp > 19:
						all_plat = false
						break
				if not all_plat:
					break
			if not all_plat:
				continue
			var too_close := false
			for prev in plateau_samples:
				if prev.distance_to(Vector2(wx, wz)) < 25.0:
					too_close = true
					break
			if not too_close:
				plateau_samples.append(Vector2(wx, wz))
				if plateau_samples.size() >= 8:
					break
		if plateau_samples.size() >= 8:
			break

	var plat_hits := 0
	var plat_bad: Array[String] = []
	for pt in plateau_samples:
		var q_p := PhysicsRayQueryParameters3D.create(Vector3(pt.x, 50.0, pt.y), Vector3(pt.x, -10.0, pt.y))
		var hit_p: Dictionary = space.intersect_ray(q_p)
		if hit_p.is_empty():
			plat_bad.append("miss@" + str(pt))
		else:
			var py_hit: float = (hit_p["position"] as Vector3).y
			var col_obj = hit_p.get("collider")
			if col_obj == terrain_body and py_hit >= 0.80 and py_hit <= 1.21:
				plat_hits += 1
			else:
				plat_bad.append("y=" + str(py_hit) + ",col=" + str(col_obj.name if col_obj else "null") + "@" + str(pt))

	_check(
		"AC-3 Plateau top Jolt raycasts hit Terrain720 directly at 0.80 <= Y <= 1.21m",
		plateau_samples.size() >= 1 and plat_hits == plateau_samples.size(),
		"hits=" + str(plat_hits) + "/" + str(plateau_samples.size()) + ", bad=" + str(plat_bad)
	)


func _verify_scene_text_and_legacy_arena() -> void:
	var tscn_text := FileAccess.get_file_as_string(MAP_SCENE_PATH)
	var no_embedded_imgs := (
		not tscn_text.is_empty()
		and not tscn_text.contains("type=\"ImageTexture\"")
		and not tscn_text.contains("type=\"Image\"")
	)
	_check(
		"AC-9.3 Map720.tscn embeds zero ImageTexture/Image blobs",
		no_embedded_imgs,
		"bytes=" + str(tscn_text.length())
	)

	var legacy_packed := ResourceLoader.load(LEGACY_SCENE_PATH) as PackedScene
	var can_inst := legacy_packed != null and legacy_packed.can_instantiate()
	var legacy_inst: Node = legacy_packed.instantiate() if can_inst else null
	var has_gen := legacy_inst != null and legacy_inst.get_node_or_null("MapGenerator3D") != null
	if legacy_inst != null:
		legacy_inst.free()
	_check(
		"AC-9.4 Legacy res://scenes/legacy/MainArena.tscn loads and instantiates cleanly",
		can_inst and has_gen,
		"can_inst=" + str(can_inst) + ", has_MapGenerator3D=" + str(has_gen)
	)

	var sun_node := _scene_root.get_node_or_null("Environment/DirectionalLight3D") as DirectionalLight3D
	_check(
		"AC-10.2 DirectionalLight3D shadow distance optimized <= 200.0m for GL Compatibility",
		sun_node != null and sun_node.directional_shadow_max_distance <= 200.0,
		"shadow_max_distance=" + str(sun_node.directional_shadow_max_distance if sun_node else -1.0)
	)

	var preview_packed := ResourceLoader.load("res://scenes/tools/ModelPreviewStage.tscn") as PackedScene
	var preview_inst: Node = preview_packed.instantiate() if (preview_packed != null and preview_packed.can_instantiate()) else null
	if preview_inst != null:
		root.add_child(preview_inst)
	var has_preview_parts := (
		preview_inst != null
		and preview_inst.get_node_or_null("PreviewTerrainPad") != null
		and preview_inst.get_node_or_null("Turntable/Foundation") != null
		and preview_inst.get_node_or_null("Turntable/Floor") != null
		and preview_inst.get_node_or_null("Turntable/ModelSlot") != null
		and preview_inst.get_node_or_null("Turntable/ScaleGuides") != null
	)
	if preview_inst != null:
		root.remove_child(preview_inst)
		preview_inst.free()
	_check(
		"AC-10.3 ModelPreviewStage.tscn loads & builds terrain pad, floor, foundation, and 4m/3m scale guides",
		has_preview_parts
	)

	var props_root := _scene_root.get_node_or_null("MapProps720")
	var expected_prop_batches := [
		"ParkBenchesMultiMesh", "RocksAndPillarsMultiMesh", "MagmaRocksMultiMesh",
		"MineCartsMultiMesh", "HangingCagesMultiMesh", "TombstonesMultiMesh",
		"BeastSkeletonsMultiMesh", "RunicAltarsMultiMesh", "KnightStatuesMultiMesh",
		"MarketCountersMultiMesh", "StonePlanterBedsMultiMesh", "CliffSpiresMultiMesh",
		"StreetLampsMultiMesh", "PottedPlantsMultiMesh",
	]
	var seen_prop_batches: Array[String] = []
	var prop_batches := 0
	var prop_instances := 0
	var bad_prop_bufs := 0
	if props_root != null:
		for ch in props_root.get_children():
			if ch is MultiMeshInstance3D:
				prop_batches += 1
				seen_prop_batches.append(ch.name)
				var mm := (ch as MultiMeshInstance3D).multimesh
				if mm == null or mm.instance_count <= 0 or mm.use_colors or mm.buffer.size() != mm.instance_count * 12:
					bad_prop_bufs += 1
				else:
					prop_instances += mm.instance_count
	var missing_prop_batches: Array[String] = []
	for exp_b in expected_prop_batches:
		if not seen_prop_batches.has(exp_b):
			missing_prop_batches.append(exp_b)
	var pcols := props_root.get_node_or_null("PropColliders") if props_root != null else null
	var inter_chests := _scene_root.get_node_or_null("Interactables720/NormalChests")
	var inter_gold := _scene_root.get_node_or_null("Interactables720/GoldenChests")
	var inter_clusters := _scene_root.get_node_or_null("Interactables720/SupplyClusters")
	var inter_bars := _scene_root.get_node_or_null("Interactables720/Barricades")
	var wall_vis := _scene_root.get_node_or_null("DividerWallsVisuals")
	var wall_batches := 0
	var wall_segs := 0
	var modular_wall_names := ["WallDividerAMultiMesh", "WallDividerBMultiMesh", "WallGateClosedMultiMesh", "WallGateOpenMultiMesh"]
	if wall_vis != null:
		for wch in wall_vis.get_children():
			if wch is MultiMeshInstance3D and modular_wall_names.has(wch.name):
				wall_batches += 1
				var wmm := (wch as MultiMeshInstance3D).multimesh
				if wmm != null and wmm.buffer.size() == wmm.instance_count * 12:
					wall_segs += wmm.instance_count
	var chest_cnt := inter_chests.get_child_count() if inter_chests != null else -1
	var gold_cnt := inter_gold.get_child_count() if inter_gold != null else -1
	var cluster_cnt := inter_clusters.get_child_count() if inter_clusters != null else -1
	var bar_cnt := inter_bars.get_child_count() if inter_bars != null else -1
	_check(
		"AC-11 MapProps720 (14 prop batches + PropColliders parity), DividerWallsVisuals (4 modular wall batches), & Interactables720 valid",
		props_root != null and prop_batches == 14 and missing_prop_batches.is_empty() and bad_prop_bufs == 0 and prop_instances > 130 and pcols != null and pcols.get_child_count() == prop_instances and wall_batches == 4 and wall_segs >= 110 and chest_cnt >= 100 and gold_cnt == 4 and cluster_cnt >= 25 and bar_cnt >= 10,
		"batches=" + str(prop_batches) + "/14 (missing=" + str(missing_prop_batches) + "), instances=" + str(prop_instances) + ", pcols=" + str(pcols.get_child_count() if pcols else -1) + ", wall_batches=" + str(wall_batches) + "/" + str(wall_segs) + ", chests=" + str(chest_cnt) + ", gold=" + str(gold_cnt) + ", clusters=" + str(cluster_cnt) + ", barricades=" + str(bar_cnt)
	)


func _has_physics_descendant(node: Node) -> bool:
	if node is CollisionObject3D or node is CollisionShape3D:
		return true
	for child in node.get_children():
		if _has_physics_descendant(child):
			return true
	return false


func _scan_forbidden_props_tree(node: Node) -> String:
	var tokens := ["sample.glb"]
	var n_lower := node.name.to_lower()
	var f_lower := node.scene_file_path.to_lower()
	for tok in tokens:
		if n_lower.contains(tok) or f_lower.contains(tok):
			return node.name + " (" + node.scene_file_path + ")"
	for child in node.get_children():
		var hit := _scan_forbidden_props_tree(child)
		if hit != "":
			return hit
	return ""


func _nearest_poi_area_style(wx: float, wz: float) -> String:
	var pois_22: Array = _manifest.get("pois_22", [])
	var best_d2 := 1e18
	var best_style := ""
	for p in pois_22:
		if p is Dictionary:
			var dx := wx - float(p.get("x", 0.0))
			var dz := wz - float(p.get("z", 0.0))
			var d2 := dx * dx + dz * dz
			if d2 < best_d2:
				best_d2 = d2
				best_style = str(p.get("area_style", ""))
	return best_style


func _obb_overlaps_road_img(cx: float, cz: float, hw: float, hd: float, rot_y: float, road_img: Image) -> bool:
	var rw := road_img.get_width()
	var rh := road_img.get_height()
	var c := cos(rot_y)
	var s := sin(rot_y)
	var ex := hw * absf(c) + hd * absf(s)
	var ez := hw * absf(s) + hd * absf(c)
	var px0 := clampi(int(floor(((cx - ex) / 720.0 + 0.5) * float(rw))), 0, rw - 1)
	var px1 := clampi(int(ceil(((cx + ex) / 720.0 + 0.5) * float(rw))), 0, rw - 1)
	var py0 := clampi(int(floor(((cz - ez) / 720.0 + 0.5) * float(rh))), 0, rh - 1)
	var py1 := clampi(int(ceil(((cz + ez) / 720.0 + 0.5) * float(rh))), 0, rh - 1)
	for py in range(py0, py1 + 1):
		var wz := (float(py) / float(rh) - 0.5) * 720.0
		for px in range(px0, px1 + 1):
			if road_img.get_pixel(px, py).r > 0.5:
				var wx := (float(px) / float(rw) - 0.5) * 720.0
				var loc := _world_to_obb_local(wx, wz, cx, cz, rot_y)
				if absf(loc.x) <= hw and absf(loc.y) <= hd:
					return true
	return false


func _obb_north_z_at_x(x_world: float, b: Dictionary) -> float:
	var bx := float(b.get("x", 0.0))
	var bz := float(b.get("z", 0.0))
	var hw := float(b.get("width_m", 4.0)) * 0.5
	var hd := float(b.get("depth_m", 4.0)) * 0.5
	var rot_y := float(b.get("rot_y", 0.0))
	var c := cos(rot_y)
	var s := sin(rot_y)
	var corners := [
		Vector2(bx + (-hw) * c + (-hd) * s, bz - (-hw) * s + (-hd) * c),
		Vector2(bx + (hw) * c + (-hd) * s, bz - (hw) * s + (-hd) * c),
		Vector2(bx + (hw) * c + (hd) * s, bz - (hw) * s + (hd) * c),
		Vector2(bx + (-hw) * c + (hd) * s, bz - (-hw) * s + (hd) * c),
	]
	var min_z := 999999.0
	for i in range(4):
		var p1: Vector2 = corners[i]
		var p2: Vector2 = corners[(i + 1) % 4]
		if (p1.x <= x_world and x_world <= p2.x) or (p2.x <= x_world and x_world <= p1.x):
			if absf(p2.x - p1.x) < 0.0001:
				min_z = minf(min_z, minf(p1.y, p2.y))
			else:
				var t := (x_world - p1.x) / (p2.x - p1.x)
				if t >= -0.001 and t <= 1.001:
					min_z = minf(min_z, p1.y + t * (p2.y - p1.y))
	return min_z


func _verify_r1_r4_features(colliders_list: Array) -> void:
	var stealth_bushes: Array = _scatter.get("stealth_bushes", [])
	var bushes_root := _scene_root.get_node_or_null("StealthBushes")
	var valid_bush_nodes := 0
	var bad_bush_nodes := 0
	if bushes_root != null:
		for ch in bushes_root.get_children():
			if ch.is_in_group("stealth_bush_zone") and float(ch.get_meta("bush_radius", 0.0)) > 0.0:
				valid_bush_nodes += 1
			else:
				bad_bush_nodes += 1
	var bushes_no_physics := bushes_root != null and not _has_physics_descendant(bushes_root)
	_check(
		"AC-12 StealthBushes node & stealth_bush_zone group match stealth_bushes JSON with 0 physics colliders",
		bushes_root != null and valid_bush_nodes == stealth_bushes.size() and stealth_bushes.size() > 0 and bad_bush_nodes == 0 and bushes_no_physics,
		"nodes=" + str(valid_bush_nodes) + "/" + str(stealth_bushes.size()) + ", bad=" + str(bad_bush_nodes) + ", no_phys=" + str(bushes_no_physics)
	)

	var scatter_root := _scene_root.get_node_or_null("StaticScatter")
	var bush_mm := scatter_root.get_node_or_null("StealthBushesMultiMesh") as MultiMeshInstance3D if scatter_root != null else null
	_verify_multimesh_flex("AC-12 StaticScatter/StealthBushesMultiMesh", bush_mm, stealth_bushes.size(), true)

	var cw_count := 0
	var nzb_tight_count := 0
	var road_img := Image.load_from_file(ProjectSettings.globalize_path("res://assets/maps/map720/road_mask.png"))
	var wall_road_hits := 0
	for entry in colliders_list:
		if entry is Dictionary:
			var k := str(entry.get("kind", ""))
			if k == "courtyard_wall":
				cw_count += 1
				if road_img != null and _obb_overlaps_road_img(float(entry.get("x", 0.0)), float(entry.get("z", 0.0)), float(entry.get("w", 1.0)) * 0.5, float(entry.get("d", 1.0)) * 0.5, float(entry.get("rot_y", 0.0)), road_img):
					wall_road_hits += 1
			elif k == "neg_z_occluder":
				if str(entry.get("style", "")) == "tight_barrier":
					nzb_tight_count += 1
				if road_img != null and _obb_overlaps_road_img(float(entry.get("x", 0.0)), float(entry.get("z", 0.0)), float(entry.get("w", 1.0)) * 0.5, float(entry.get("d", 1.0)) * 0.5, float(entry.get("rot_y", 0.0)), road_img):
					wall_road_hits += 1

	var wall_vis := _scene_root.get_node_or_null("DividerWallsVisuals")
	var cw_mm := wall_vis.get_node_or_null("CourtyardWallsMultiMesh") as MultiMeshInstance3D if wall_vis != null else null
	_verify_multimesh_flex("AC-13 DividerWallsVisuals/CourtyardWallsMultiMesh", cw_mm, cw_count, false)
	if nzb_tight_count > 0:
		var nzb_mm := scatter_root.get_node_or_null("NegZBarriersMultiMesh") as MultiMeshInstance3D if scatter_root != null else null
		_verify_multimesh_flex("AC-13 StaticScatter/NegZBarriersMultiMesh", nzb_mm, nzb_tight_count, false)
	_check(
		"AC-13 courtyard_wall & neg_z_occluder have 0 overlap with road_mask.png",
		road_img != null and cw_count > 0 and wall_road_hits == 0,
		"cw=" + str(cw_count) + ", tight_barriers=" + str(nzb_tight_count) + ", road_hits=" + str(wall_road_hits)
	)

	# AC-14: Jolt Physics dense 0.85m-slice horizontal raycast (y=0.8m) + capsule (r=0.55m, h=1.8m) behind -Z blind sides of ALL 106 buildings
	var space := root.get_world_3d().direct_space_state
	var wall_exclude := _collect_building_wall_rids()
	var buildings: Array = _manifest.get("buildings", [])
	var ac14_tested := 0
	var ac14_passed := 0
	var ac14_failed_list: Array[String] = []
	var probe_capsule := CapsuleShape3D.new()
	probe_capsule.radius = 0.55
	probe_capsule.height = 1.80

	for b in buildings:
		var bid_s := str(b.get("id", "?"))
		var cat := str(b.get("shape_category", ""))
		var is_round := (cat == "circular_temple" or cat == "round_hut_cluster")
		var bx := float(b.get("x", 0.0))
		var bz := float(b.get("z", 0.0))
		var hw := float(b.get("width_m", 4.0)) * 0.5
		var hd := float(b.get("depth_m", 4.0)) * 0.5
		var rad := minf(hw, hd)
		var rot_y := float(b.get("rot_y", 0.0))
		var wh := float(b.get("wall_height_m", b.get("height_m", 3.8)))
		var blind_d := clampf(0.70 * wh, 2.6, 4.2)
		var x_ext := rad if is_round else (hw * absf(cos(rot_y)) + hd * absf(sin(rot_y)))
		var span := maxf(0.2, 2.0 * x_ext - 0.70)
		var n_slices := maxi(3, int(floor(span / 0.85)) + 1)

		ac14_tested += 1
		var unocc_slices := 0
		var first_gap_info := ""
		for si in range(n_slices):
			var sx: float = bx if n_slices <= 1 else (bx - x_ext + 0.35 + (float(si) / float(n_slices - 1)) * span)
			var zn: float = (bz - sqrt(maxf(0.0, rad * rad - (sx - bx) * (sx - bx)))) if is_round else _obb_north_z_at_x(sx, b)
			if zn > 99999.0:
				continue
			if road_img != null and _obb_overlaps_road_img(sx, zn - 0.5 * blind_d, 0.75, 0.5 * blind_d, 0.0, road_img):
				continue

			var rq := PhysicsRayQueryParameters3D.create(Vector3(sx, 0.8, zn - 0.10), Vector3(sx, 0.8, zn - blind_d - 0.50))
			rq.exclude = wall_exclude
			rq.hit_from_inside = true
			var ray_blocked := not space.intersect_ray(rq).is_empty()

			var cap_blocked := false
			for z_probe: float in [zn - 0.85, zn - 0.5 * blind_d]:
				var sq := PhysicsShapeQueryParameters3D.new()
				sq.shape = probe_capsule
				sq.transform = Transform3D(Basis.IDENTITY, Vector3(sx, 0.95, z_probe))
				sq.exclude = wall_exclude
				if not space.intersect_shape(sq, 1).is_empty():
					cap_blocked = true
					break

			if not ray_blocked and not cap_blocked:
				unocc_slices += 1
				if first_gap_info == "":
					first_gap_info = "(sx=%.1f,zn=%.1f)" % [sx, zn]

		if unocc_slices == 0:
			ac14_passed += 1
		else:
			ac14_failed_list.append(bid_s + "(" + cat + "," + str(unocc_slices) + "/" + str(n_slices) + first_gap_info + ")")

	_check(
		"AC-14 Jolt y=0.8m horizontal raycast & r=0.55m capsule -Z blind-side occlusion across ALL buildings",
		ac14_tested == buildings.size() and ac14_tested > 0 and ac14_passed == ac14_tested,
		"passed=" + str(ac14_passed) + "/" + str(ac14_tested) + ", failed=" + str(ac14_failed_list.slice(0, 6))
	)

	# AC-17: road_mask > 0.5 centerline Jolt CapsuleShape3D(r=0.55m, h=1.8m) clearance against ObstacleColliders, LargeClusterColliders, and Interactables720
	var terrain_body := _scene_root.get_node_or_null("Terrain720")
	var obs_body := _scene_root.get_node_or_null("ObstacleColliders")
	var large_cols := scatter_root.get_node_or_null("LargeClusterColliders") if scatter_root != null else null
	var inter_root := _scene_root.get_node_or_null("Interactables720")
	var ac17_exclude: Array[RID] = wall_exclude.duplicate()
	if terrain_body is CollisionObject3D:
		ac17_exclude.append((terrain_body as CollisionObject3D).get_rid())

	var road_checked := 0
	var road_hits := 0
	var road_hit_samples: Array[String] = []
	if road_img != null:
		var rw := road_img.get_width()
		var rh := road_img.get_height()
		for py in range(2, rh - 2, 2):
			for px in range(2, rw - 2, 2):
				if road_img.get_pixel(px, py).r <= 0.5:
					continue
				var is_horiz_center := (road_img.get_pixel(px - 1, py).r > 0.5 and road_img.get_pixel(px + 1, py).r > 0.5)
				var is_vert_center := (road_img.get_pixel(px, py - 1).r > 0.5 and road_img.get_pixel(px, py + 1).r > 0.5)
				if not (is_horiz_center or is_vert_center):
					continue
				road_checked += 1
				var wx_r := (float(px) / float(rw) - 0.5) * 720.0
				var wz_r := (float(py) / float(rh) - 0.5) * 720.0
				var sq_r := PhysicsShapeQueryParameters3D.new()
				sq_r.shape = probe_capsule
				sq_r.transform = Transform3D(Basis.IDENTITY, Vector3(wx_r, 0.95, wz_r))
				sq_r.exclude = ac17_exclude
				var hits := space.intersect_shape(sq_r, 8)
				for h in hits:
					var col_obj = h.get("collider")
					if col_obj == null or not (col_obj is Node):
						continue
					var cnode := col_obj as Node
					var is_target := (
						cnode == obs_body
						or cnode == large_cols
						or (inter_root != null and inter_root.is_ancestor_of(cnode))
					)
					if is_target:
						road_hits += 1
						if road_hit_samples.size() < 8:
							road_hit_samples.append("%s@(%.1f,%.1f)" % [cnode.name, wx_r, wz_r])
						break

	_check(
		"AC-17 road_mask centerline r=0.55m Jolt capsule has 0 encroachments from ObstacleColliders, LargeClusterColliders, & Interactables720",
		road_checked > 500 and road_hits == 0,
		"checked=" + str(road_checked) + ", hits=" + str(road_hits) + ", samples=" + str(road_hit_samples)
	)

	# AC-15: sample.glb strictly forbidden; street_lamp & potted_plants allowed ONLY in urban_compound POIs
	var tscn_lower := FileAccess.get_file_as_string(MAP_SCENE_PATH).to_lower()
	var text_hit := ""
	for tok in ["sample.glb"]:
		if tscn_lower.contains(tok):
			text_hit = tok
			break
	var tree_hit := _scan_forbidden_props_tree(_scene_root)
	var props_root_ac15 := _scene_root.get_node_or_null("MapProps720")
	var urban_only_counts := {}
	var non_urban_hits: Array[String] = []
	for urban_prop in ["StreetLampsMultiMesh", "PottedPlantsMultiMesh"]:
		var mmi := props_root_ac15.get_node_or_null(urban_prop) as MultiMeshInstance3D if props_root_ac15 != null else null
		var cnt := mmi.multimesh.instance_count if (mmi != null and mmi.multimesh != null) else 0
		urban_only_counts[urban_prop] = cnt
		if mmi != null and mmi.multimesh != null and cnt > 0:
			var buf := mmi.multimesh.buffer
			for i in range(cnt):
				var base := i * 12
				var wx := buf[base + 3]
				var wz := buf[base + 11]
				var style := _nearest_poi_area_style(wx, wz)
				if style != "urban_compound":
					non_urban_hits.append("%s#%d@(%.1f,%.1f):%s" % [urban_prop, i, wx, wz, style])
	_check(
		"AC-15 Map720.tscn forbids sample.glb & restricts StreetLampsMultiMesh/PottedPlantsMultiMesh strictly to urban_compound POIs",
		text_hit == "" and tree_hit == "" and int(urban_only_counts.get("StreetLampsMultiMesh", 0)) > 0 and int(urban_only_counts.get("PottedPlantsMultiMesh", 0)) > 0 and non_urban_hits.is_empty(),
		"text_hit=" + text_hit + ", tree_hit=" + tree_hit + ", urban_counts=" + str(urban_only_counts) + ", non_urban=" + str(non_urban_hits.slice(0, 5))
	)

	# AC-16: C# ArenaGameManager stealth-bush smoke check
	var mgr_script := ResourceLoader.load("res://scripts/gameplay/ArenaGameManager.cs")
	var mgr = mgr_script.new() if mgr_script != null else null
	var has_api: bool = mgr != null and mgr.has_method("RegisterSceneStealthBushes") and mgr.has_method("IsInsideAnyBush")
	var reg_count := -1
	var bush_true_ok := false
	var road_false_ok := false
	if has_api:
		reg_count = int(mgr.RegisterSceneStealthBushes(_scene_root))
		if not stealth_bushes.is_empty():
			var b0: Dictionary = stealth_bushes[0]
			bush_true_ok = bool(mgr.IsInsideAnyBush(Vector3(float(b0.get("x", 0.0)), 0.0, float(b0.get("z", 0.0)))))
		if road_img != null:
			var rw_i := road_img.get_width()
			var rh_i := road_img.get_height()
			var found_road := false
			for py in range(120, rh_i - 120, 16):
				for px in range(120, rw_i - 120, 16):
					if road_img.get_pixel(px, py).r > 0.8:
						var wx_r := (float(px) / float(rw_i) - 0.5) * 720.0
						var wz_r := (float(py) / float(rh_i) - 0.5) * 720.0
						road_false_ok = not bool(mgr.IsInsideAnyBush(Vector3(wx_r, 0.0, wz_r)))
						found_road = true
						break
				if found_road:
					break
	if mgr != null:
		mgr.free()
	_check(
		"AC-16 C# ArenaGameManager.RegisterSceneStealthBushes & IsInsideAnyBush smoke check",
		has_api and reg_count == stealth_bushes.size() and reg_count > 0 and bush_true_ok and road_false_ok,
		"has_api=" + str(has_api) + ", registered=" + str(reg_count) + "/" + str(stealth_bushes.size()) + ", bush_true=" + str(bush_true_ok) + ", road_false=" + str(road_false_ok)
	)
