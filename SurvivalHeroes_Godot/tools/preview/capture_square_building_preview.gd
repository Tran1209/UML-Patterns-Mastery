extends SceneTree

const SHOT_MARKET := "res://output/previews/preview_map720_square_market.png"
const SHOT_HOUSES := "res://output/previews/preview_map720_square_houses.png"

func _initialize() -> void:
	_run()

func _run() -> void:
	var map_packed := ResourceLoader.load("res://scenes/world/Map720.tscn") as PackedScene
	if map_packed == null:
		quit(1)
		return
	var map_inst := map_packed.instantiate()
	root.add_child(map_inst)
	var cam := map_inst.get_node_or_null("Environment/Camera3D") as Camera3D
	if cam != null:
		# Shot 1: KHU CHO overlooking square_building_039 & 045
		var pos1 := Vector3(-42.0, 36.0, 26.0)
		cam.transform = Transform3D(Basis.looking_at((Vector3(-48.0, 1.5, -10.0) - pos1).normalized(), Vector3.UP), pos1)
		cam.current = true
		for _i in range(6):
			await process_frame
		root.get_texture().get_image().save_png(SHOT_MARKET)

		# Shot 2: KHU NHA O close-up of square_building_044 & 052 (with Roof hidden on one node to verify interior floor + hollow walls!)
		var b44 := map_inst.get_node_or_null("POIs/Region_2_center_citadel/square_building_044/PrefabSlot")
		if b44 != null:
			for ch in b44.find_children("Roof", "", true, false):
				if ch is Node3D:
					(ch as Node3D).visible = false
		var pos2 := Vector3(45.0, 22.0, 18.0)
		cam.transform = Transform3D(Basis.looking_at((Vector3(30.0, 1.0, -4.0) - pos2).normalized(), Vector3.UP), pos2)
		for _i in range(5):
			await process_frame
		root.get_texture().get_image().save_png(SHOT_HOUSES)

	root.remove_child(map_inst)
	map_inst.free()
	print("[capture_square_building_preview] Done.")
	quit(0)
