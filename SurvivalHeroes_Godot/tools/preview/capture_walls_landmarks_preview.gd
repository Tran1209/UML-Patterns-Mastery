extends SceneTree

const OUT_PLAZA := "res://output/previews/preview_walls_plaza_landmarks.png"
const OUT_GATE := "res://output/previews/preview_walls_open_gate.png"
const OUT_BARRICADE := "res://output/previews/preview_walls_barricade.png"
const OUT_WILDERNESS := "res://output/previews/preview_wilderness_rocks_trails.png"

func _initialize() -> void:
	_run()

func _buf_transform(mm: MultiMesh, idx: int) -> Transform3D:
	var stride := 16 if mm.use_colors else 12
	var off := idx * stride
	var b := mm.buffer
	if off + 11 >= b.size():
		return Transform3D.IDENTITY
	var basis := Basis(
		Vector3(b[off], b[off + 4], b[off + 8]),
		Vector3(b[off + 1], b[off + 5], b[off + 9]),
		Vector3(b[off + 2], b[off + 6], b[off + 10])
	)
	var origin := Vector3(b[off + 3], b[off + 7], b[off + 11])
	return Transform3D(basis, origin)

func _first_origin(map_inst: Node, path_str: String, fallback: Vector3) -> Vector3:
	var n := map_inst.get_node_or_null(path_str)
	if n is MultiMeshInstance3D:
		var mm := (n as MultiMeshInstance3D).multimesh
		if mm != null and mm.instance_count > 0:
			return _buf_transform(mm, 0).origin
	elif n is Node3D and n.get_child_count() > 0:
		var ch := n.get_child(0)
		if ch is Node3D:
			return (ch as Node3D).global_position
	return fallback

func _cam_clear_of_buildings(map_inst: Node, pos: Vector3) -> bool:
	var w3d: World3D = root.get_world_3d()
	if w3d != null:
		var q := PhysicsRayQueryParameters3D.create(Vector3(pos.x, 80.0, pos.z), Vector3(pos.x, -5.0, pos.z))
		var hit: Dictionary = w3d.direct_space_state.intersect_ray(q)
		if not hit.is_empty() and (hit["position"] as Vector3).y > 0.35:
			return false
	var pois := map_inst.get_node_or_null("POIs")
	if pois == null:
		return true
	for r_node in pois.get_children():
		for b in r_node.get_children():
			if b is Node3D:
				var d := Vector2(pos.x - (b as Node3D).position.x, pos.z - (b as Node3D).position.z).length()
				if d < 26.0:
					return false
	return true

func _pick_best_gate_view(map_inst: Node) -> Array[Vector3]:
	var wg := map_inst.get_node_or_null("DividerWallsVisuals/WallGateOpenMultiMesh") as MultiMeshInstance3D
	if wg == null or wg.multimesh == null or wg.multimesh.instance_count <= 0:
		var p := Vector3(0.0, 1.5, -40.0)
		return [p, p + Vector3(10.0, 12.0, 13.0)]
	var mm := wg.multimesh
	var best_target := Vector3.ZERO
	var best_cam := Vector3.ZERO
	var best_idx := -1
	for i in range(mm.instance_count):
		var xf := _buf_transform(mm, i)
		var center := xf.origin + xf.basis.x * 2.0 + Vector3(0.0, 1.5, 0.0)
		var nrm := xf.basis.z.normalized()
		var tang := xf.basis.x.normalized()
		var sides: Array[float] = [1.0, -1.0]
		for side: float in sides:
			var cam_pos := center + nrm * (14.5 * side) + tang * 5.0 + Vector3(0.0, 13.5, 0.0)
			var mid_eye := center.lerp(cam_pos, 0.5)
			if _cam_clear_of_buildings(map_inst, cam_pos) and _cam_clear_of_buildings(map_inst, mid_eye):
				if best_idx < 0 or Vector2(center.x, center.z).length() < Vector2(best_target.x, best_target.z).length():
					best_idx = i
					best_target = center
					best_cam = cam_pos
	if best_idx < 0:
		var xf0 := _buf_transform(mm, 0)
		best_target = xf0.origin + xf0.basis.x * 2.0 + Vector3(0.0, 1.5, 0.0)
		best_cam = best_target + xf0.basis.z.normalized() * 11.0 + Vector3(0.0, 22.0, 0.0)
	return [best_target, best_cam]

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

	# Shot 1: Central Plaza overlooking RunicAltars + KnightStatues + carved DividerWalls
	var p_plaza := _first_origin(map_inst, "MapProps720/RunicAltarsMultiMesh", Vector3(0.0, 0.0, -65.0)) + Vector3(11.5, 1.0, 0.0)
	var c1 := p_plaza + Vector3(16.0, 19.0, 20.0)
	cam.transform = Transform3D(Basis.looking_at((p_plaza - c1).normalized(), Vector3.UP), c1)
	for _i in range(6):
		await process_frame
	root.get_texture().get_image().save_png(OUT_PLAZA)

	# Shot 2: Open Road Archway Gate (14_wall_gate_4m_open) bridging DividerWalls
	var gv := _pick_best_gate_view(map_inst)
	cam.transform = Transform3D(Basis.looking_at((gv[0] - gv[1]).normalized(), Vector3.UP), gv[1])
	for _i in range(5):
		await process_frame
	root.get_texture().get_image().save_png(OUT_GATE)

	# Shot 3: Wooden Barricade along street + carved DividerWalls
	var p_bar := _first_origin(map_inst, "Interactables720/Barricades", Vector3(-40.0, 0.0, 20.0)) + Vector3(0.0, 0.8, 0.0)
	var c3 := p_bar + Vector3(11.0, 14.0, 14.0)
	cam.transform = Transform3D(Basis.looking_at((p_bar - c3).normalized(), Vector3.UP), c3)
	for _i in range(5):
		await process_frame
	root.get_texture().get_image().save_png(OUT_BARRICADE)

	# Shot 4: Wilderness Rock Formations & Wide Dirt/Stone Trails (no castle walls outside town!)
	var p_wild := Vector3(-135.0, 0.0, 200.0)
	var lbls := map_inst.get_node_or_null("POILabels")
	if lbls != null:
		for ch in lbls.get_children():
			if ch is Label3D and ((ch as Label3D).text.contains("PHẾ THÔN") or (ch as Label3D).text.contains("MỎ KHO BÁU")):
				p_wild = Vector3((ch as Label3D).position.x, 0.0, (ch as Label3D).position.z)
				break
	var c4 := p_wild + Vector3(22.0, 26.0, 26.0)
	cam.transform = Transform3D(Basis.looking_at((p_wild - c4).normalized(), Vector3.UP), c4)
	for _i in range(5):
		await process_frame
	root.get_texture().get_image().save_png(OUT_WILDERNESS)

	root.remove_child(map_inst)
	map_inst.free()
	print("[capture_walls_landmarks_preview] Done. Gate target=", gv[0], " cam=", gv[1])
	quit(0)
