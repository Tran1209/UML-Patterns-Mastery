extends SceneTree

func _initialize() -> void:
	_run()

func _find_first_building_with_prefix(root_node: Node, prefix: String) -> Node3D:
	var pois := root_node.find_child("POIs", true, false)
	if pois == null:
		return null
	for reg in pois.get_children():
		for bn in reg.get_children():
			if bn is Node3D and bn.name.begins_with(prefix):
				return bn as Node3D
	return null

func _find_building_controller(node: Node) -> Node:
	if node.has_method("get_roof_nodes"):
		return node
	for ch in node.get_children():
		var found := _find_building_controller(ch)
		if found != null:
			return found
	return null

func _verify_building_roof_cutaway(ctrl: Node3D, b_node: Node3D, label: String, min_roof_nodes: int) -> bool:
	if b_node == null:
		push_error("[test_playtest] Missing building for roof cutaway test: " + label)
		return false
	var prefab_slot := b_node.get_node_or_null("PrefabSlot") as Node3D
	var bctrl := _find_building_controller(prefab_slot) if prefab_slot != null else null
	var roof_nodes: Array = bctrl.call("get_roof_nodes") if bctrl != null else []
	if roof_nodes.size() < min_roof_nodes:
		push_error("[test_playtest] %s expected >= %d roof nodes, got %d" % [label, min_roof_nodes, roof_nodes.size()])
		return false

	var ph_roof := b_node.get_node_or_null("Roof") as Node3D
	var inside_pos := Vector2(b_node.global_position.x, b_node.global_position.z)
	var trig := bctrl.get_node_or_null("InteriorTrigger") if bctrl != null else null
	if trig != null and trig.get_child_count() > 0:
		var tshape := trig.get_child(0) as Node3D
		if tshape != null:
			inside_pos = Vector2(tshape.global_position.x, tshape.global_position.z)

	ctrl.call("teleport_hero_to", inside_pos)
	for _i in range(6):
		await physics_frame
		await process_frame

	var hidden_inside := true
	for rn in roof_nodes:
		if rn is Node3D and (rn as Node3D).visible:
			hidden_inside = false
	var ph_hidden_in := (ph_roof == null or not ph_roof.visible)

	var span := maxf(float(b_node.get_meta("width_m", 10.0)), float(b_node.get_meta("depth_m", 10.0)))
	var out_off := span * 0.85 + 10.0
	ctrl.call("teleport_hero_to", Vector2(b_node.global_position.x + out_off, b_node.global_position.z + out_off))
	for _i in range(6):
		await physics_frame
		await process_frame

	var restored_outside := true
	for rn in roof_nodes:
		if rn is Node3D and not (rn as Node3D).visible:
			restored_outside = false
	var ph_hidden_out := (ph_roof == null or not ph_roof.visible)

	var pass_ok := hidden_inside and ph_hidden_in and restored_outside and ph_hidden_out
	if not pass_ok:
		push_error("[test_playtest] %s roof cutaway failed: hidden_in=%s, ph_in=%s, restored_out=%s, ph_out=%s" % [
			label, str(hidden_inside), str(ph_hidden_in), str(restored_outside), str(ph_hidden_out)
		])
	return pass_ok

func _verify_lshape_courtyard_and_wings(ctrl: Node3D, b_name: String, courtyard_local: Vector2) -> bool:
	var b_node := ctrl.find_child(b_name, true, false) as Node3D
	if b_node == null:
		push_error("[test_playtest] Missing L-shaped building: " + b_name)
		return false
	var prefab_slot := b_node.get_node_or_null("PrefabSlot") as Node3D
	var first_prefab := prefab_slot.get_child(0) as Node3D if (prefab_slot != null and prefab_slot.get_child_count() > 0) else null
	var bctrl := _find_building_controller(prefab_slot) if prefab_slot != null else null
	var roof_nodes: Array = bctrl.call("get_roof_nodes") if bctrl != null else []
	if first_prefab == null or bctrl == null or roof_nodes.is_empty():
		push_error("[test_playtest] Missing prefab/controller/roofs on " + b_name)
		return false

	# 1) Stand outdoors in concave +X,+Z courtyard -> roofs MUST remain visible
	var courtyard_world := b_node.global_transform * (first_prefab.transform * Vector3(courtyard_local.x, 0.05, courtyard_local.y))
	var hero_n := ctrl.get("hero") as CharacterBody3D
	ctrl.call("teleport_hero_to", Vector2(courtyard_world.x, courtyard_world.z))
	for _i in range(6):
		await physics_frame
		await process_frame
	var landed_dist := Vector2(hero_n.global_position.x - courtyard_world.x, hero_n.global_position.z - courtyard_world.z).length()
	var vis_in_courtyard := true
	for rn in roof_nodes:
		if rn is Node3D and not (rn as Node3D).visible:
			vis_in_courtyard = false

	# 2) Step inside EACH L-wing (TriggerNorth & TriggerWest) -> roofs MUST hide
	var trig := bctrl.get_node_or_null("InteriorTrigger") as Area3D
	if trig == null or trig.get_child_count() < 2:
		push_error("[test_playtest] %s missing 2 L-wing InteriorTrigger shapes" % b_name)
		return false
	var hidden_all_wings := true
	for wi in range(trig.get_child_count()):
		var wshape := trig.get_child(wi) as Node3D
		if wshape == null:
			hidden_all_wings = false
			continue
		ctrl.call("teleport_hero_to", Vector2(wshape.global_position.x, wshape.global_position.z))
		for _i in range(6):
			await physics_frame
			await process_frame
		for rn in roof_nodes:
			if rn is Node3D and (rn as Node3D).visible:
				hidden_all_wings = false

	var ok_l := landed_dist <= 1.75 and vis_in_courtyard and hidden_all_wings
	if not ok_l:
		push_error("[test_playtest] %s L-shape courtyard/wing cutaway failed: landed=%.2f, courtyard_vis=%s, wings_hidden=%s" % [
			b_name, landed_dist, str(vis_in_courtyard), str(hidden_all_wings)
		])
	return ok_l

func _run() -> void:
	var out_dir := ProjectSettings.globalize_path("res://output/previews")
	DirAccess.make_dir_recursive_absolute(out_dir)
	var out_urban := out_dir.path_join("playtest_moba_urban.png")
	var out_stealth := out_dir.path_join("playtest_moba_ruin_stealth.png")
	var out_glb_roof := out_dir.path_join("playtest_moba_glb_roof_hidden.png")

	var packed := ResourceLoader.load("res://scenes/playtest/PlaytestMap720.tscn") as PackedScene
	if packed == null:
		push_error("[test_playtest] Failed to load PlaytestMap720.tscn")
		quit(1)
		return
	var ctrl: Node3D = packed.instantiate() as Node3D
	if ctrl == null:
		push_error("[test_playtest] Failed to instantiate Map720PlaytestController")
		quit(1)
		return
	root.add_child(ctrl)

	for _i in range(6):
		await physics_frame
		await process_frame

	var ok := true
	var hero_n: CharacterBody3D = ctrl.get("hero") as CharacterBody3D
	var hero_vis: Node3D = ctrl.get("hero_visual_root") as Node3D
	var cam_n: Camera3D = ctrl.get("moba_cam") as Camera3D
	var szones: Array = ctrl.get("stealth_zones")
	if hero_n == null or cam_n == null or not cam_n.current:
		push_error("[test_playtest] Missing hero or inactive MOBA camera")
		ok = false
	if hero_n == null or not hero_n.is_in_group("player") or hero_vis == null or not hero_vis.has_method("set_stealth"):
		push_error("[test_playtest] Hero missing 'player' group or MaleRoverMage set_stealth() visual")
		ok = false
	if szones.size() < 150:
		push_error("[test_playtest] Expected >= 150 stealth zones, got %d" % szones.size())
		ok = false

	# Test walking via click-to-move with real Jolt physics
	var start_pos: Vector3 = hero_n.global_position
	ctrl.set("move_target", start_pos + Vector3(5.0, 0.0, 3.0))
	ctrl.set("has_move_target", true)
	for _i in range(24):
		await physics_frame
	var moved_dist: float = Vector2(hero_n.global_position.x - start_pos.x, hero_n.global_position.z - start_pos.z).length()
	if moved_dist < 1.2 or absf(hero_n.global_position.y) > 0.35:
		push_error("[test_playtest] Hero movement failed: dist=%.2f, y=%.2f" % [moved_dist, hero_n.global_position.y])
		ok = false

	# Capture Urban MOBA Playtest View (Quang Truong Trung Tam spawn avenue)
	ctrl.call("teleport_hero_to", Vector2(4.0, -65.0))
	for _i in range(6):
		await physics_frame
		await process_frame
	root.get_texture().get_image().save_png(out_urban)

	# Verify all 6 POI preset teleports land cleanly on ground
	var presets: Array = ctrl.get("PRESET_POIS")
	for idx in range(presets.size()):
		var p: Dictionary = presets[idx]
		ctrl.call("teleport_hero_to", p["pos"])
		await physics_frame
		if absf(hero_n.global_position.y) > 1.5:
			push_error("[test_playtest] Preset %d landed off-ground y=%.2f" % [idx + 1, hero_n.global_position.y])
			ok = false

	# Step onto a real ruin_rim stealth bush near Tang Kim Tran and verify stealth triggers!
	var best_bush := Vector2(-205.0, 118.0)
	var best_d2 := 1e12
	var tkt := Vector2(-205.0, 118.0)
	for sb in szones:
		var sp: Vector2 = sb["pos"]
		var d2 := sp.distance_squared_to(tkt)
		if d2 < best_d2:
			best_d2 = d2
			best_bush = sp
	ctrl.call("teleport_hero_to", best_bush)
	for _i in range(6):
		await physics_frame
		await process_frame
	var in_stealth: bool = bool(ctrl.get("is_in_stealth_bush"))
	if not in_stealth:
		push_error("[test_playtest] Expected hero to enter stealth inside bush at %s" % str(best_bush))
		ok = false
	root.get_texture().get_image().save_png(out_stealth)

	# Verify .glb roof cutaway on square_building_055:
	# 1) Stepping INSIDE hides PrefabSlot/*/Model/Roof
	# 2) Stepping OUTSIDE restores PrefabSlot/*/Model/Roof while keeping placeholder Roof hidden
	var glb_roof_ok := false
	var sb55 := ctrl.find_child("square_building_055", true, false) as Node3D
	if sb55 == null:
		push_error("[test_playtest] Missing square_building_055")
		ok = false
	else:
		var prefab_slot := sb55.get_node_or_null("PrefabSlot") as Node3D
		var glb_roof: Node3D = prefab_slot.find_child("Roof", true, false) as Node3D if prefab_slot != null else null
		var ph_roof := sb55.get_node_or_null("Roof") as Node3D
		if glb_roof == null:
			push_error("[test_playtest] Missing Roof inside PrefabSlot on square_building_055")
			ok = false
		else:
			# Place hero cleanly inside center of square_building_055
			var bpos := sb55.global_position
			ctrl.call("teleport_hero_to", Vector2(bpos.x, bpos.z))
			for _i in range(6):
				await physics_frame
				await process_frame
			var hidden_inside := (not glb_roof.visible)
			var ph_still_hidden_in := (ph_roof == null or not ph_roof.visible)
			root.get_texture().get_image().save_png(out_glb_roof)

			# Now step outside
			ctrl.call("teleport_hero_to", Vector2(bpos.x + 14.0, bpos.z + 14.0))
			for _i in range(6):
				await physics_frame
				await process_frame
			var restored_outside := glb_roof.visible
			var ph_still_hidden_out := (ph_roof == null or not ph_roof.visible)

			glb_roof_ok = hidden_inside and ph_still_hidden_in and restored_outside and ph_still_hidden_out
			if not glb_roof_ok:
				push_error("[test_playtest] GLB roof cutaway failed: hidden_in=%s, ph_in=%s, restored_out=%s, ph_out=%s" % [
					str(hidden_inside), str(ph_still_hidden_in), str(restored_outside), str(ph_still_hidden_out)
				])
				ok = false

	# Verify multi-category roof cutaway across Citadel (Roof + Roof_Upper), Round Hut / Temple, & L-Shaped Building
	var citadel30 := ctrl.find_child("citadel_fortress_030", true, false) as Node3D
	var temple106 := ctrl.find_child("circular_temple_106", true, false) as Node3D
	var round_hut := _find_first_building_with_prefix(ctrl, "round_hut_cluster_")
	var lshape_b := _find_first_building_with_prefix(ctrl, "l_shaped_building_")
	var multi_roof_ok := (
		await _verify_building_roof_cutaway(ctrl, citadel30, "citadel_central_hall_dark (citadel_fortress_030)", 2)
		and await _verify_building_roof_cutaway(ctrl, temple106, "round_rotunda_12m (circular_temple_106)", 1)
		and await _verify_building_roof_cutaway(ctrl, round_hut, "round_hut_cluster", 1)
		and await _verify_building_roof_cutaway(ctrl, lshape_b, "l_shaped_building", 1)
	)
	var lshape_courtyard_ok := (
		await _verify_lshape_courtyard_and_wings(ctrl, "l_shaped_building_004", Vector2(3.5, 3.5))
		and await _verify_lshape_courtyard_and_wings(ctrl, "l_shaped_building_005", Vector2(3.5, 2.0))
	)
	if not multi_roof_ok or not lshape_courtyard_ok:
		ok = false

	print("[test_playtest_map720] moved=%.2fm, bushes=%d, stealth_ok=%s, glb_roof_ok=%s, multi_roof_ok=%s, lshape_courtyard_ok=%s, all_ok=%s" % [
		moved_dist, szones.size(), str(in_stealth), str(glb_roof_ok), str(multi_roof_ok), str(lshape_courtyard_ok), str(ok)
	])
	root.remove_child(ctrl)
	ctrl.free()
	quit(0 if ok else 1)
