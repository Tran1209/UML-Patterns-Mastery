extends SceneTree

const PREVIEW_OUT := "res://output/previews/preview_brick_stage.png"
const MAP_OUT := "res://output/previews/preview_brick_map720.png"

func _initialize() -> void:
	_run()

func _run() -> void:
	# 1. Capture ModelPreviewStage with roof hidden so both Floor & Road brick PBR are clearly visible
	var stage_packed := ResourceLoader.load("res://scenes/tools/ModelPreviewStage.tscn") as PackedScene
	if stage_packed != null:
		var stage := stage_packed.instantiate()
		stage.set("hide_roof_preview", true)
		stage.set("show_modular_grid", false)
		root.add_child(stage)
		for _i in range(6):
			await process_frame
		var img1 := root.get_texture().get_image()
		if img1 != null:
			img1.save_png(PREVIEW_OUT)
		root.remove_child(stage)
		stage.free()

	# 2. Capture Map720 close-up overlooking NW/Center border (grass + roads + buildings + cliffs)
	var map_packed := ResourceLoader.load("res://scenes/world/Map720.tscn") as PackedScene
	if map_packed != null:
		var map_inst := map_packed.instantiate()
		root.add_child(map_inst)
		var cam := map_inst.get_node_or_null("Environment/Camera3D") as Camera3D
		if cam != null:
			var cam_pos := Vector3(-115.0, 56.0, 22.0)
			cam.transform = Transform3D(Basis.looking_at((Vector3(-120.0, 0.0, -32.0) - cam_pos).normalized(), Vector3.UP), cam_pos)
			cam.current = true
		for _i in range(6):
			await process_frame
		var img2 := root.get_texture().get_image()
		if img2 != null:
			img2.save_png(MAP_OUT)
		root.remove_child(map_inst)
		map_inst.free()

	print("[capture_paving_preview] Saved previews.")
	quit(0)
