extends SceneTree

## Black-box Asset Integration Verification Suite for M1–M3 (`d:\output\*` -> `Map720` / `MaleRoverMage` / `ModelPreviewStage`).
##
## Run headless:
##   Godot_v4.7.2-stable_mono_win64_console.exe --headless --path D:\5_Projcet\SurvivalHeroes_Godot --script res://tools/tests/test_asset_integration_720.gd

const WRAPPERS_DIR := "res://assets/models/buildings/wrappers"
const MAP_SCENE_PATH := "res://scenes/world/Map720.tscn"
const MANIFEST_PATH := "res://assets/maps/map720/poi_manifest.json"
const ROVER_SCENE_PATH := "res://assets/models/characters/MaleRoverMage.tscn"
const PREVIEW_STAGE_PATH := "res://scenes/tools/ModelPreviewStage.tscn"

var _passed: int = 0
var _failed: int = 0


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
	_run()


func _run() -> void:
	print("\n=== Asset Integration Acceptance (Wrappers, Trees, Props, GoldenChests, MaleRoverMage, PreviewStage) ===")
	await _verify_all_21_wrappers()
	await _verify_map720_asset_integration()
	await _verify_male_rover_mage()
	await _verify_model_preview_stage()

	print("\n=== Asset Integration Summary: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _is_origin_inside_shape(cs: CollisionShape3D) -> bool:
	if cs == null or cs.shape == null:
		return false
	var sh := cs.shape
	var y_probe := cs.position.y
	var inv := cs.transform.affine_inverse()
	var lp := inv * Vector3(0.0, y_probe, 0.0)
	if sh is BoxShape3D:
		var hs := (sh as BoxShape3D).size * 0.5
		return absf(lp.x) <= hs.x + 0.01 and absf(lp.z) <= hs.z + 0.01
	if sh is CylinderShape3D:
		var r := (sh as CylinderShape3D).radius
		return Vector2(lp.x, lp.z).length() <= r + 0.01
	return false


func _verify_all_21_wrappers() -> void:
	var dir := DirAccess.open(WRAPPERS_DIR)
	var tscn_files: Array[String] = []
	if dir != null:
		dir.list_dir_begin()
		var fname := dir.get_next()
		while fname != "":
			if not dir.current_is_dir() and fname.ends_with(".tscn"):
				tscn_files.append(fname)
			fname = dir.get_next()
		dir.list_dir_end()
	tscn_files.sort()

	if not _check("INT-1 Exactly 21 wrapper .tscn scenes exist in buildings/wrappers/", tscn_files.size() == 21, "count=" + str(tscn_files.size())):
		return

	var bad_load := 0
	var bad_ctrl := 0
	var bad_cols := 0
	var center_blocked: Array[String] = []
	var bad_trigger: Array[String] = []
	var bad_roof_toggle: Array[String] = []
	var central_hall_roofs := 0

	for fname in tscn_files:
		var wpath := WRAPPERS_DIR.path_join(fname)
		var packed := ResourceLoader.load(wpath) as PackedScene
		var inst := packed.instantiate() if packed != null else null
		if inst == null or not (inst is Node3D):
			bad_load += 1
			continue
		root.add_child(inst)
		await process_frame

		if not inst.has_method("set_roof_hidden") or not inst.has_method("is_roof_hidden") or not inst.has_method("get_roof_nodes"):
			bad_ctrl += 1
		else:
			var rnodes: Array = inst.call("get_roof_nodes")
			if fname == "citadel_central_hall_dark.tscn":
				central_hall_roofs = rnodes.size()
			if rnodes.is_empty():
				bad_roof_toggle.append(fname + ":no_roofs")
			else:
				inst.call("set_roof_hidden", true)
				var any_vis_in := false
				for rn in rnodes:
					if rn is Node3D and (rn as Node3D).visible:
						any_vis_in = true
				inst.call("set_roof_hidden", false)
				var any_hid_out := false
				for rn in rnodes:
					if rn is Node3D and not (rn as Node3D).visible:
						any_hid_out = true
				if any_vis_in or any_hid_out:
					bad_roof_toggle.append(fname + ":toggle_fail")

		var hwc := inst.get_node_or_null("HollowWallColliders") as StaticBody3D
		if hwc == null or hwc.get_child_count() == 0:
			bad_cols += 1
		else:
			for c in hwc.get_children():
				if c is CollisionShape3D and _is_origin_inside_shape(c as CollisionShape3D):
					center_blocked.append(fname + "/" + c.name)

		var trig := inst.get_node_or_null("InteriorTrigger") as Area3D
		if trig == null or trig.collision_layer != 0 or trig.collision_mask != 1 or trig.monitorable or not trig.monitoring or trig.get_child_count() == 0:
			bad_trigger.append(fname)

		root.remove_child(inst)
		inst.free()

	_check(
		"INT-2 All 21 wrappers have BuildingPrefabController, HollowWallColliders clear of (0,0), InteriorTrigger(layer=0,mask=1,monitorable=false), & roof toggle",
		bad_load == 0 and bad_ctrl == 0 and bad_cols == 0 and center_blocked.is_empty() and bad_trigger.is_empty() and bad_roof_toggle.is_empty() and central_hall_roofs >= 2,
		"load=%d, ctrl=%d, cols=%d, center_blk=%s, trig=%s, roof=%s, central_hall_roofs=%d" % [
			bad_load, bad_ctrl, bad_cols, str(center_blocked), str(bad_trigger), str(bad_roof_toggle), central_hall_roofs
		]
	)


func _read_mm12_origin(buf: PackedFloat32Array, idx: int) -> Vector3:
	var base := idx * 12
	return Vector3(buf[base + 3], buf[base + 7], buf[base + 11])


func _read_mm12_xform(buf: PackedFloat32Array, idx: int) -> Transform3D:
	var base := idx * 12
	var basis := Basis(
		Vector3(buf[base], buf[base + 4], buf[base + 8]),
		Vector3(buf[base + 1], buf[base + 5], buf[base + 9]),
		Vector3(buf[base + 2], buf[base + 6], buf[base + 10])
	)
	return Transform3D(basis, Vector3(buf[base + 3], buf[base + 7], buf[base + 11]))


func _collect_doorway_exclusions_from_pois(pois_root: Node) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if pois_root == null:
		return out
	for reg in pois_root.get_children():
		for bn in reg.get_children():
			if not (bn is Node3D):
				continue
			var b3 := bn as Node3D
			var pslot := b3.get_node_or_null("PrefabSlot")
			if pslot == null:
				continue
			var b_center := Vector2(b3.global_position.x, b3.global_position.z)
			var b_rot := b3.global_rotation.y
			var fwd_fallback := Vector2(sin(b_rot), cos(b_rot))
			var pts: Array[Vector3] = []
			_collect_door_pivots_recursive(pslot, pts)
			for wp in pts:
				var door_xz := Vector2(wp.x, wp.z)
				var out_dir := door_xz - b_center
				out_dir = out_dir.normalized() if out_dir.length() > 0.25 else fwd_fallback
				out.append({
					"pos": door_xz,
					"out_dir": out_dir,
					"building": b3.name,
				})
	return out


func _collect_door_pivots_recursive(node: Node, out_pts: Array[Vector3]) -> void:
	var nname := node.name
	var is_pivot := nname.begins_with("DoorPivot") or nname.begins_with("GatePivot")
	var is_door_leaf := (nname == "Door_L" or nname == "Door_R" or nname == "Door_Main")
	if (is_pivot or is_door_leaf) and node is Node3D:
		out_pts.append((node as Node3D).global_position)
		if is_pivot:
			return
	for ch in node.get_children():
		_collect_door_pivots_recursive(ch, out_pts)


func _obb_dist_sq_2d(pt: Vector2, cx: float, cz: float, hx: float, hz: float, rot_y: float) -> float:
	var dx := pt.x - cx
	var dz := pt.y - cz
	var c := cos(rot_y)
	var s := sin(rot_y)
	var lx := dx * c - dz * s
	var lz := dx * s + dz * c
	var qx := clampf(lx, -hx, hx)
	var qz := clampf(lz, -hz, hz)
	return (lx - qx) * (lx - qx) + (lz - qz) * (lz - qz)


func _collision_shape_dist_sq_2d(pt: Vector2, cs: CollisionShape3D) -> float:
	if cs == null or cs.shape == null:
		return 1e18
	var gpos := cs.global_position
	var rot_y := cs.global_rotation.y
	if cs.shape is BoxShape3D:
		var bsize := (cs.shape as BoxShape3D).size
		return _obb_dist_sq_2d(pt, gpos.x, gpos.z, bsize.x * 0.5, bsize.z * 0.5, rot_y)
	if cs.shape is CylinderShape3D:
		var r := (cs.shape as CylinderShape3D).radius
		var d := maxf(0.0, Vector2(pt.x - gpos.x, pt.y - gpos.z).length() - r)
		return d * d
	return 1e18


func _verify_map720_asset_integration() -> void:
	var manifest_raw = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST_PATH))
	var manifest: Dictionary = manifest_raw if manifest_raw is Dictionary else {}
	var b_by_id: Dictionary = {}
	for b in manifest.get("buildings", []):
		if b is Dictionary:
			b_by_id[str(int(b.get("id", -1)))] = b

	var packed := ResourceLoader.load(MAP_SCENE_PATH) as PackedScene
	if not _check("INT-3 Load Map720.tscn for asset integration checks", packed != null):
		return
	var map_inst := packed.instantiate()
	root.add_child(map_inst)
	await process_frame
	await physics_frame
	await physics_frame

	# 1. 106/106 buildings use wrappers matching ruin_rim vs urban_compound & explicit overrides
	var pois_root := map_inst.get_node_or_null("POIs")
	var bldg_total := 0
	var missing_wrapper := 0
	var style_mismatches: Array[String] = []
	var override_mismatches: Array[String] = []
	var expected_overrides := {
		"10": "citadel_prison_keep_dark.tscn",
		"30": "citadel_central_hall_dark.tscn",
		"61": "citadel_crimson_cathedral_dark.tscn",
		"96": "citadel_crypt_keep_dark.tscn",
		"106": "round_rotunda_12m.tscn",
		"55": "square_house_8x8.tscn",
	}

	if pois_root != null:
		for reg in pois_root.get_children():
			for bn in reg.get_children():
				bldg_total += 1
				var pslot := bn.get_node_or_null("PrefabSlot")
				var pref := pslot.get_child(0) if (pslot != null and pslot.get_child_count() > 0) else null
				var sfp := pref.scene_file_path if pref != null else ""
				if sfp == "" or not sfp.begins_with(WRAPPERS_DIR + "/") or not sfp.ends_with(".tscn"):
					missing_wrapper += 1
					continue
				var wfile := sfp.get_file()
				var pid := str(bn.get_meta("poi_id", ""))
				if expected_overrides.has(pid) and wfile != expected_overrides[pid]:
					override_mismatches.append("%s:%s!=%s" % [pid, wfile, expected_overrides[pid]])
				var mb: Dictionary = b_by_id.get(pid, {})
				var astyle := str(mb.get("area_style", ""))
				if astyle == "ruin_rim":
					if wfile.begins_with("square_house_") or wfile.begins_with("lshape_townhouse_") or wfile == "rect_barracks_16x8.tscn":
						style_mismatches.append("%s(ruin):%s" % [pid, wfile])
				elif astyle == "urban_compound":
					if wfile.begins_with("square_ruin_") or wfile.begins_with("lshape_ruin_"):
						style_mismatches.append("%s(urban):%s" % [pid, wfile])

	_check(
		"INT-4 All 106 Map720 buildings use wrapper .tscn matching ruin_rim/urban_compound & explicit POI overrides",
		bldg_total == 106 and missing_wrapper == 0 and style_mismatches.is_empty() and override_mismatches.is_empty(),
		"total=%d, missing_wrap=%d, style_err=%s, override_err=%s" % [
			bldg_total, missing_wrapper, str(style_mismatches.slice(0, 5)), str(override_mismatches)
		]
	)

	# 2. All 9 tree .glb variants active in StaticScatter/TreeVariants (1926 total, 2 surfaces, use_colors=false)
	var scatter_root := map_inst.get_node_or_null("StaticScatter")
	var tv_root := scatter_root.get_node_or_null("TreeVariants") if scatter_root != null else null
	var expected_tv := [
		"TreeVariant_20_ashen_oak_gold",
		"TreeVariant_20_ashen_oak_green",
		"TreeVariant_20_ashen_oak_red",
		"TreeVariant_21_crimson_cypress_gold",
		"TreeVariant_21_crimson_cypress_green",
		"TreeVariant_21_crimson_cypress_red",
		"TreeVariant_22_tribal_pine_gold",
		"TreeVariant_22_tribal_pine_green",
		"TreeVariant_22_tribal_pine_red",
	]
	var tv_found := 0
	var tv_total := 0
	var tv_bad: Array[String] = []
	for tv_name in expected_tv:
		var mmi := tv_root.get_node_or_null(tv_name) as MultiMeshInstance3D if tv_root != null else null
		if mmi == null or mmi.multimesh == null or not mmi.visible:
			tv_bad.append(tv_name + ":missing")
			continue
		var mm := mmi.multimesh
		if mm.instance_count <= 0 or mm.use_colors or mm.buffer.size() != mm.instance_count * 12:
			tv_bad.append(tv_name + ":buf")
		elif mm.mesh == null or mm.mesh.get_surface_count() != 2 or mmi.material_override != null:
			tv_bad.append(tv_name + ":surf")
		else:
			tv_found += 1
			tv_total += mm.instance_count

	var leg_trunks_mm := scatter_root.get_node_or_null("TreeTrunksMultiMesh") as MultiMeshInstance3D if scatter_root != null else null
	var leg_canopies_mm := scatter_root.get_node_or_null("TreeCanopiesMultiMesh") as MultiMeshInstance3D if scatter_root != null else null
	var legacy_hidden := (
		leg_trunks_mm != null and not leg_trunks_mm.visible
		and leg_canopies_mm != null and not leg_canopies_mm.visible
	)
	_check(
		"INT-5 All 9 tree .glb variants active in TreeVariants (1926 total, 2 surfaces, use_colors=false) & legacy tree MultiMeshes hidden",
		tv_found == 9 and tv_total == 1926 and tv_bad.is_empty() and legacy_hidden,
		"variants=%d/9, total=%d/1926, legacy_hidden=%s, bad=%s" % [tv_found, tv_total, str(legacy_hidden), str(tv_bad)]
	)

	# 3. 4 Golden Chests (12_gold_chest_closed.glb)
	var gold_root := map_inst.get_node_or_null("Interactables720/GoldenChests")
	var gold_ok := 0
	var gold_pois: Array[String] = []
	if gold_root != null:
		for gc in gold_root.get_children():
			var mod := gc.get_node_or_null("Model")
			if mod != null and mod.scene_file_path.ends_with("12_gold_chest_closed.glb"):
				gold_ok += 1
			gold_pois.append(str(gc.get_meta("poi_name", "")))
	_check(
		"INT-6 Interactables720/GoldenChests has 4 Golden Chests using 12_gold_chest_closed.glb",
		gold_root != null and gold_root.get_child_count() == 4 and gold_ok == 4,
		"count=%d, valid_glb=%d, pois=%s" % [gold_root.get_child_count() if gold_root else -1, gold_ok, str(gold_pois)]
	)

	# 4. 5 new MapProps720 batches + StonePlanterBedsMultiMesh 2 surfaces + WallCornerMultiMesh
	var props_root := map_inst.get_node_or_null("MapProps720")
	var new_batches := [
		"MarketCountersMultiMesh",
		"StonePlanterBedsMultiMesh",
		"CliffSpiresMultiMesh",
		"StreetLampsMultiMesh",
		"PottedPlantsMultiMesh",
	]
	var new_ok := 0
	var planter_surfs := -1
	var planter_mat_null := false
	for nb in new_batches:
		var pmmi := props_root.get_node_or_null(nb) as MultiMeshInstance3D if props_root != null else null
		if pmmi != null and pmmi.multimesh != null and pmmi.multimesh.instance_count > 0 and not pmmi.multimesh.use_colors and pmmi.multimesh.buffer.size() == pmmi.multimesh.instance_count * 12:
			new_ok += 1
			if nb == "StonePlanterBedsMultiMesh" and pmmi.multimesh.mesh != null:
				planter_surfs = pmmi.multimesh.mesh.get_surface_count()
				planter_mat_null = (pmmi.material_override == null)

	var wall_corner := map_inst.get_node_or_null("DividerWallsVisuals/WallCornerMultiMesh") as MultiMeshInstance3D
	var corner_ok := wall_corner != null and wall_corner.multimesh != null and wall_corner.multimesh.instance_count > 0 and not wall_corner.multimesh.use_colors and wall_corner.multimesh.buffer.size() == wall_corner.multimesh.instance_count * 12
	_check(
		"INT-7 5 new MapProps720 batches (StonePlanterBeds 2 surfaces) & WallCornerMultiMesh valid",
		new_ok == 5 and planter_surfs == 2 and planter_mat_null and corner_ok,
		"new_batches=%d/5, planter_surfs=%d, planter_mat_null=%s, wall_corners=%d" % [
			new_ok, planter_surfs, str(planter_mat_null), wall_corner.multimesh.instance_count if (wall_corner and wall_corner.multimesh) else -1
		]
	)

	# 5. Zero overlap between MapProps720 / GoldenChests and StealthBushes
	var bushes: Array[Dictionary] = []
	var bushes_root := map_inst.get_node_or_null("StealthBushes")
	if bushes_root != null:
		for sb in bushes_root.get_children():
			if sb is Node3D:
				bushes.append({
					"xz": Vector2((sb as Node3D).global_position.x, (sb as Node3D).global_position.z),
					"r": float(sb.get_meta("bush_radius", 2.0)),
				})
	var bush_overlaps: Array[String] = []
	if props_root != null:
		for ch in props_root.get_children():
			if ch is MultiMeshInstance3D:
				var mmi := ch as MultiMeshInstance3D
				if mmi.multimesh == null or mmi.multimesh.use_colors:
					continue
				var buf := mmi.multimesh.buffer
				for i in range(mmi.multimesh.instance_count):
					var o := _read_mm12_origin(buf, i)
					var oxz := Vector2(o.x, o.z)
					for b in bushes:
						if oxz.distance_to(b["xz"]) <= float(b["r"]):
							bush_overlaps.append("%s#%d@(%.1f,%.1f)" % [mmi.name, i, o.x, o.z])
							break
	if gold_root != null:
		for gc in gold_root.get_children():
			if gc is Node3D:
				var gxz := Vector2((gc as Node3D).global_position.x, (gc as Node3D).global_position.z)
				for b in bushes:
					if gxz.distance_to(b["xz"]) <= float(b["r"]):
						bush_overlaps.append("%s@(%.1f,%.1f)" % [gc.name, gxz.x, gxz.y])
						break

	_check(
		"INT-8 Zero MapProps720 or GoldenChests overlap with StealthBushes zones",
		not bushes.is_empty() and bush_overlaps.is_empty(),
		"bushes=%d, overlaps=%s" % [bushes.size(), str(bush_overlaps.slice(0, 5))]
	)

	# 6. INT-13: Open Arch Gates (WallGateOpenMultiMesh) Jolt passability + 0 collider blockages
	var gate_open_mmi := map_inst.get_node_or_null("DividerWallsVisuals/WallGateOpenMultiMesh") as MultiMeshInstance3D
	var gate_count := gate_open_mmi.multimesh.instance_count if (gate_open_mmi != null and gate_open_mmi.multimesh != null) else 0
	var gate_blocked: Array[String] = []
	var gate_col_hits: Array[String] = []
	var terrain_body := map_inst.get_node_or_null("Terrain720")
	var gate_exclude: Array[RID] = []
	if terrain_body is CollisionObject3D:
		gate_exclude.append((terrain_body as CollisionObject3D).get_rid())
	var space := root.get_world_3d().direct_space_state
	var hero_cap := CapsuleShape3D.new()
	hero_cap.radius = 0.45
	hero_cap.height = 1.75
	var pcols_body := props_root.get_node_or_null("PropColliders") if props_root != null else null
	var large_cols := scatter_root.get_node_or_null("LargeClusterColliders") if scatter_root != null else null
	var dot_cols := scatter_root.get_node_or_null("IsolatedDotColliders") if scatter_root != null else null

	if gate_open_mmi != null and gate_open_mmi.multimesh != null and gate_count > 0:
		var gbuf := gate_open_mmi.multimesh.buffer
		for gi in range(gate_count):
			var gxf := _read_mm12_xform(gbuf, gi)
			var center_w := gxf.origin + gxf.basis.x * 2.0
			var nrm_xz := Vector2(gxf.basis.z.x, gxf.basis.z.z).normalized()
			var start_p := Vector3(center_w.x - nrm_xz.x * 3.5, center_w.y + 0.95, center_w.z - nrm_xz.y * 3.5)
			var motion_v := Vector3(nrm_xz.x * 7.0, 0.0, nrm_xz.y * 7.0)
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = hero_cap
			q.transform = Transform3D(Basis.IDENTITY, start_p)
			q.motion = motion_v
			q.exclude = gate_exclude
			var res: PackedFloat32Array = space.cast_motion(q)
			if res.size() < 2 or res[0] < 0.999 or res[1] < 0.999:
				gate_blocked.append("gate#%d@(%.1f,%.1f):cast=%s" % [gi, center_w.x, center_w.z, str(res)])

			var center_xz := Vector2(center_w.x, center_w.z)
			for col_group in [pcols_body, large_cols, dot_cols]:
				if col_group == null:
					continue
				for ch in col_group.get_children():
					if ch is CollisionShape3D:
						var d2 := _collision_shape_dist_sq_2d(center_xz, ch as CollisionShape3D)
						if d2 < 3.0 * 3.0:
							gate_col_hits.append("gate#%d:%s/%s" % [gi, col_group.name, ch.name])

	_check(
		"INT-13 All %d Open Arch Gates passable via Jolt cast_motion (r=0.45m) with 0 Prop/Scatter collider blockages" % gate_count,
		gate_count == 4 and gate_blocked.is_empty() and gate_col_hits.is_empty(),
		"gates=%d, blocked=%s, col_hits=%s" % [gate_count, str(gate_blocked), str(gate_col_hits)]
	)

	# 7. INT-14: Doorway Approach Clearance across all 106 buildings
	var doorways := _collect_doorway_exclusions_from_pois(pois_root)
	var doorway_hits: Array[String] = []
	for de in doorways:
		var dpos: Vector2 = de["pos"]
		var dout: Vector2 = de["out_dir"]
		var app_pt := dpos + dout * 1.8
		var bname: String = str(de["building"])
		for col_group in [pcols_body, large_cols, dot_cols]:
			if col_group == null:
				continue
			for ch in col_group.get_children():
				if ch is CollisionShape3D:
					var cs := ch as CollisionShape3D
					if _collision_shape_dist_sq_2d(dpos, cs) < 3.45 * 3.45 or _collision_shape_dist_sq_2d(app_pt, cs) < 2.55 * 2.55:
						doorway_hits.append("%s:%s/%s" % [bname, col_group.name, cs.name])
		if gold_root != null:
			for gc in gold_root.get_children():
				if gc is Node3D:
					var gxz := Vector2((gc as Node3D).global_position.x, (gc as Node3D).global_position.z)
					if gxz.distance_to(dpos) < 3.45 or gxz.distance_to(app_pt) < 2.55:
						doorway_hits.append("%s:%s" % [bname, gc.name])

	_check(
		"INT-14 Zero MapProps720/GoldenChests/StaticScatter colliders block any building doorway approach (%d doorways)" % doorways.size(),
		doorways.size() >= 80 and doorway_hits.is_empty(),
		"doorways=%d, hits=%s" % [doorways.size(), str(doorway_hits.slice(0, 8))]
	)

	root.remove_child(map_inst)
	map_inst.free()


func _collect_morph_and_materials(node: Node, morph_vis: Array[String], mats: Array[StandardMaterial3D]) -> void:
	for prefix in ["bai2_bai2Mat", "Cheek_CheekMat", "MI_Eyes__MI_Eyes_Mat"]:
		if node.name.begins_with(prefix) and node is Node3D and (node as Node3D).visible:
			morph_vis.append(node.name)
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.visible and mi.mesh != null:
			for i in range(mi.mesh.get_surface_count()):
				var mat := mi.get_active_material(i)
				if mat is StandardMaterial3D:
					mats.append(mat as StandardMaterial3D)
	for ch in node.get_children():
		_collect_morph_and_materials(ch, morph_vis, mats)


func _verify_male_rover_mage() -> void:
	var packed := ResourceLoader.load(ROVER_SCENE_PATH) as PackedScene
	if not _check("INT-9 Load MaleRoverMage.tscn", packed != null):
		return
	var rover := packed.instantiate() as Node3D
	root.add_child(rover)
	await process_frame

	var root_at_zero := rover.position.is_equal_approx(Vector3.ZERO)
	var model := rover.get_node_or_null("Model") as Node3D
	var model_aabb: AABB = rover.call("compute_model_visible_aabb") if rover.has_method("compute_model_visible_aabb") else AABB()
	var world_aabb := model.transform * model_aabb if model != null else model_aabb

	var morph_vis: Array[String] = []
	var mats: Array[StandardMaterial3D] = []
	_collect_morph_and_materials(rover, morph_vis, mats)

	rover.call("set_stealth", true)
	var bad_stealth_on := 0
	for m in mats:
		if m.transparency != BaseMaterial3D.TRANSPARENCY_ALPHA_HASH or absf(m.albedo_color.a - 0.42) > 0.02:
			bad_stealth_on += 1

	rover.call("set_stealth", false)
	var bad_stealth_off := 0
	for m in mats:
		if m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or absf(m.albedo_color.a - 1.0) > 0.02:
			bad_stealth_off += 1

	_check(
		"INT-10 MaleRoverMage height ~1.80m, feet Y~0, morph helpers hidden, & ALPHA_HASH stealth works",
		root_at_zero
		and world_aabb.size.y >= 1.70 and world_aabb.size.y <= 1.90
		and absf(world_aabb.position.y) <= 0.05
		and morph_vis.is_empty()
		and not mats.is_empty()
		and bad_stealth_on == 0
		and bad_stealth_off == 0,
		"h=%.3f, min_y=%.3f, morph_vis=%s, mats=%d, bad_on=%d, bad_off=%d" % [
			world_aabb.size.y, world_aabb.position.y, str(morph_vis), mats.size(), bad_stealth_on, bad_stealth_off
		]
	)

	root.remove_child(rover)
	rover.free()

	# INT-15: C# HeroCharacter IsDead visual sync hides & restores MaleRoverVisual cleanly
	var hero_cs_script := ResourceLoader.load("res://scripts/gameplay/HeroCharacter.cs")
	var hero_cs: CharacterBody3D = hero_cs_script.new() as CharacterBody3D if hero_cs_script != null else null
	var cs_ok := false
	var cs_detail := ""
	if hero_cs != null:
		root.add_child(hero_cs)
		hero_cs.call("SetupHero", 9001, "Gate2DeadTest", true, false, 1, Vector3.ZERO, Color.WHITE)
		await process_frame
		var rover_vis := hero_cs.get_node_or_null("MaleRoverVisual") as Node3D
		var vis_alive := (rover_vis != null and rover_vis.visible)
		hero_cs.call("ApplyDamageFromSkill", 999.0, 0)
		await physics_frame
		await process_frame
		var vis_dead := (rover_vis != null and rover_vis.visible)
		hero_cs.set("Health", 220.0)
		await physics_frame
		await process_frame
		var vis_respawn := (rover_vis != null and rover_vis.visible)
		cs_ok = vis_alive and (not vis_dead) and vis_respawn
		cs_detail = "attached=%s, alive_vis=%s, dead_vis=%s, respawn_vis=%s" % [
			str(rover_vis != null), str(vis_alive), str(vis_dead), str(vis_respawn)
		]
		root.remove_child(hero_cs)
		hero_cs.free()
	_check(
		"INT-15 C# HeroCharacter IsDead=true hides MaleRoverVisual & IsDead=false restores visibility",
		cs_ok,
		cs_detail
	)


func _verify_model_preview_stage() -> void:
	var packed := ResourceLoader.load(PREVIEW_STAGE_PATH) as PackedScene
	if not _check("INT-11 Load ModelPreviewStage.tscn", packed != null):
		return
	var stage := packed.instantiate()
	root.add_child(stage)
	await process_frame

	var cat_count := int(stage.call("get_catalog_count")) if stage.has_method("get_catalog_count") else 0
	var bad_items: Array[String] = []
	for idx in range(cat_count):
		stage.call("select_catalog_item", idx)
		var vmc := int(stage.call("get_visible_mesh_count"))
		var slot := stage.get_node_or_null("Turntable/ModelSlot")
		if vmc <= 0 or slot == null or slot.get_child_count() == 0:
			bad_items.append(str(idx))

	# Test roof toggle on first catalog item (Citadel Central Hall Dark)
	stage.call("select_catalog_item", 0)
	stage.set("hide_roof_preview", true)
	var hidden_roofs := 0
	var visible_roofs_when_hidden := 0
	for rnode in get_nodes_in_group("preview_roof"):
		if rnode is Node3D and stage.is_ancestor_of(rnode):
			if (rnode as Node3D).visible:
				visible_roofs_when_hidden += 1
			else:
				hidden_roofs += 1
	stage.set("hide_roof_preview", false)
	var restored_roofs := 0
	for rnode in get_nodes_in_group("preview_roof"):
		if rnode is Node3D and stage.is_ancestor_of(rnode) and (rnode as Node3D).visible:
			restored_roofs += 1

	_check(
		"INT-12 ModelPreviewStage cycles all %d catalog items cleanly & toggles building roofs" % cat_count,
		cat_count >= 56 and bad_items.is_empty() and hidden_roofs >= 2 and visible_roofs_when_hidden == 0 and restored_roofs >= 2,
		"catalog=%d, bad_items=%s, roofs_hidden=%d/%d, restored=%d" % [
			cat_count, str(bad_items), hidden_roofs, visible_roofs_when_hidden, restored_roofs
		]
	)

	root.remove_child(stage)
	stage.free()
