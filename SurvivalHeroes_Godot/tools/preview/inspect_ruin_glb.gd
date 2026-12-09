extends SceneTree
const OUT_IMG := "res://output/previews/preview_ruin_stage_raw.png"
const OUT_CUT := "res://output/previews/preview_ruin_stage_norof.png"

func _print_meshes(node: Node, depth: int = 0) -> void:
	if depth > 6:
		return
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			print("Mesh ", mi.name, " pos=", mi.position, " rot=", mi.rotation_degrees, " aabb=", mi.mesh.get_aabb())
	for ch in node.get_children():
		_print_meshes(ch, depth + 1)

func _initialize() -> void:
	_run()

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://output/previews"))
	var stage_packed := ResourceLoader.load("res://scenes/tools/ModelPreviewStage.tscn") as PackedScene
	if stage_packed == null:
		printerr("[inspect_ruin_glb] Failed to load ModelPreviewStage.tscn")
		quit(1)
		return
	var stage := stage_packed.instantiate()
	stage.set("use_catalog", false)
	stage.set("preview_model_path", "res://assets/models/buildings/wrappers/square_ruin_8x8.tscn")
	stage.set("pad_width_m", 8.0)
	stage.set("pad_depth_m", 8.0)
	stage.set("show_modular_grid", true)
	stage.set("hide_roof_preview", false)
	root.add_child(stage)
	for _i in range(6):
		await process_frame
	var slot := stage.get_node_or_null("Turntable/ModelSlot")
	if slot != null and slot.get_child_count() > 0:
		_print_meshes(slot.get_child(0))
	var tex := root.get_texture()
	if tex == null:
		printerr("[inspect_ruin_glb] Viewport texture null (run without --headless!)")
		root.remove_child(stage)
		stage.free()
		quit(1)
		return
	tex.get_image().save_png(OUT_IMG)
	stage.set("hide_roof_preview", true)
	for _i in range(4):
		await process_frame
	root.get_texture().get_image().save_png(OUT_CUT)
	root.remove_child(stage)
	stage.free()
	quit(0)
