extends SceneTree

const OUT_YARD := "res://output/previews/preview_props_yard_chest.png"
const OUT_MINE := "res://output/previews/preview_props_mine_magma.png"
const OUT_CRYPT := "res://output/previews/preview_props_crypt_cages.png"

func _initialize() -> void:
	_run()

func _first_origin(map_inst: Node, mm_name: String, fallback: Vector3) -> Vector3:
	var mmi := map_inst.get_node_or_null("MapProps720/" + mm_name) as MultiMeshInstance3D
	if mmi != null and mmi.multimesh != null and mmi.multimesh.instance_count > 0:
		return mmi.multimesh.get_instance_transform(0).origin
	return fallback

func _run() -> void:
	var map_packed := ResourceLoader.load("res://scenes/world/Map720.tscn") as PackedScene
	if map_packed == null:
		quit(1)
		return
	var map_inst := map_packed.instantiate()
	root.add_child(map_inst)
	var cam := map_inst.get_node_or_null("Environment/Camera3D") as Camera3D
	if cam == null:
		quit(1)
		return
	cam.current = true

	# Shot 1: Interior Iron Chest inside square_building_044 + SupplyCluster + Paired Park Benches + Large Boulders
	var b44 := map_inst.get_node_or_null("POIs/Region_2_center_citadel/square_building_044/PrefabSlot")
	if b44 != null:
		for ch in b44.find_children("Roof", "", true, false):
			if ch is Node3D:
				(ch as Node3D).visible = false
	var target1 := Vector3(29.7, 0.8, -4.4)
	var cam_pos1 := target1 + Vector3(9.0, 14.5, 12.0)
	cam.transform = Transform3D(Basis.looking_at((target1 - cam_pos1).normalized(), Vector3.UP), cam_pos1)
	for _i in range(6):
		await process_frame
	root.get_texture().get_image().save_png(OUT_YARD)

	# Shot 2: Paired Mine Cart Train + Supply Depot + Large Cliffside Magma Rocks
	var t_mine := _first_origin(map_inst, "MineCartsMultiMesh", Vector3(-160.0, 0.0, 140.0)) + Vector3(0.0, 0.8, 0.0)
	var cam_pos2 := t_mine + Vector3(9.5, 13.5, 11.5)
	cam.transform = Transform3D(Basis.looking_at((t_mine - cam_pos2).normalized(), Vector3.UP), cam_pos2)
	for _i in range(5):
		await process_frame
	root.get_texture().get_image().save_png(OUT_MINE)

	# Shot 3: Aligned Tombstone Cemetery Grid + Beast Lair / Large Pillars
	var t_crypt := _first_origin(map_inst, "TombstonesMultiMesh", Vector3(180.0, 0.0, 220.0)) + Vector3(0.0, 0.8, 0.0)
	var cam_pos3 := t_crypt + Vector3(11.0, 14.5, 13.5)
	cam.transform = Transform3D(Basis.looking_at((t_crypt - cam_pos3).normalized(), Vector3.UP), cam_pos3)
	for _i in range(5):
		await process_frame
	root.get_texture().get_image().save_png(OUT_CRYPT)

	root.remove_child(map_inst)
	map_inst.free()
	print("[capture_props_preview] Saved all 3 prop previews.")
	quit(0)
