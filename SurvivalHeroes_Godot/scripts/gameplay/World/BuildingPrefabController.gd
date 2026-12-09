extends Node3D
class_name BuildingPrefabController

## Unified runtime roof-cutaway, door-swing, and sliding-gate controller for split-part building wrappers.
## Auto-discovers Roof/Roof_Upper nodes, DoorPivot* hinges, GatePivot* sliders, and InteriorTrigger Area3D.

@export_group("References")
@export var model_root: Node3D
@export var interior_trigger: Area3D

@export_group("Interaction Settings")
@export var player_group: StringName = &"player"
@export var open_doors_on_enter: bool = true
@export var door_open_angle_deg: float = 100.0
@export var gate_open_height: float = 2.0
@export var transition_duration: float = 0.25

var _roof_nodes: Array[Node3D] = []
var _roof_shader_materials: Array[ShaderMaterial] = []
var _door_entries: Array[Dictionary] = []
var _gate_entries: Array[Dictionary] = []
var _bodies_inside: Array[int] = []
var _players_inside: int = 0
var _external_hidden: bool = false
var _is_currently_hidden: bool = false
var _door_tween: Tween
var _fade_tween: Tween
var _current_fade: float = 0.0


func _ready() -> void:
	if model_root == null:
		model_root = get_node_or_null("Model") as Node3D
	if model_root == null:
		model_root = self

	if interior_trigger == null:
		interior_trigger = get_node_or_null("InteriorTrigger") as Area3D
	if interior_trigger == null:
		for child in get_children():
			if child is Area3D:
				interior_trigger = child as Area3D
				break

	_discover_building_parts()
	_setup_interior_trigger()
	_apply_visual_state(true)


func _discover_building_parts() -> void:
	_roof_nodes.clear()
	_roof_shader_materials.clear()
	_door_entries.clear()
	_gate_entries.clear()

	if model_root == null:
		return

	_scan_subtree(model_root, false)


func _scan_subtree(node: Node, inside_door_pivot: bool) -> void:
	var lname := node.name.to_lower()
	var next_inside_door := inside_door_pivot

	if node is Node3D and node != model_root:
		var n3 := node as Node3D

		if _is_roof_node_name(lname):
			_roof_nodes.append(n3)
			if not n3.is_in_group("building_roof"):
				n3.add_to_group("building_roof", true)
			_collect_shader_materials_recursive(n3, _roof_shader_materials)

		elif _is_gate_node_name(lname):
			_gate_entries.append({
				"node": n3,
				"base_y": n3.position.y,
			})

		elif not inside_door_pivot and _is_door_pivot_name(lname):
			_door_entries.append({
				"node": n3,
				"base_rot_y": n3.rotation.y,
				"sign": _resolve_door_swing_sign_for_node(n3, lname),
			})
			next_inside_door = true

		elif not inside_door_pivot and _is_fallback_door_name(lname):
			_door_entries.append({
				"node": n3,
				"base_rot_y": n3.rotation.y,
				"sign": _resolve_door_swing_sign_for_node(n3, lname),
			})
			next_inside_door = true

	for child in node.get_children():
		_scan_subtree(child, next_inside_door)


func _is_roof_node_name(lname: String) -> bool:
	return lname == "roof" or lname.begins_with("roof_") or lname.ends_with("_roof")


func _is_door_pivot_name(lname: String) -> bool:
	return lname.begins_with("doorpivot")


func _is_fallback_door_name(lname: String) -> bool:
	return lname == "door_l" or lname == "door_r" or lname == "door_main"


func _is_gate_node_name(lname: String) -> bool:
	return lname == "gatepivot_portcullis" or lname == "gate_front" or lname == "gate_side" or lname.begins_with("gatepivot_")


func _resolve_door_swing_sign(lname: String) -> float:
	if lname.ends_with("_r") or lname.contains("_right") or lname == "door_r":
		return 1.0
	return -1.0


func _resolve_door_swing_sign_for_node(pivot: Node3D, lname: String) -> float:
	var sign := _resolve_door_swing_sign(lname)
	# If the door leaf extends inward (-Z in pivot local space), flip rotation sign so it swings clear of the doorway.
	for child in pivot.get_children():
		if child is MeshInstance3D and (child as MeshInstance3D).mesh != null:
			var mi := child as MeshInstance3D
			var aabb := mi.transform * mi.mesh.get_aabb()
			var c := aabb.position + aabb.size * 0.5
			if absf(c.z) > absf(c.x) and c.z < -0.25:
				return -sign
	return sign


func _collect_shader_materials_recursive(node: Node, target: Array[ShaderMaterial]) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for i in range(mi.mesh.get_surface_count()):
				var mat := mi.get_active_material(i)
				if mat is ShaderMaterial:
					var unique_mat := mat.duplicate() as ShaderMaterial
					unique_mat.set_shader_parameter("cut_height", -1.0)
					unique_mat.set_shader_parameter("fade_amount", 0.0)
					if unique_mat.next_pass is ShaderMaterial:
						var unique_outline := unique_mat.next_pass.duplicate() as ShaderMaterial
						unique_outline.set_shader_parameter("cut_height", -1.0)
						unique_outline.set_shader_parameter("fade_amount", 0.0)
						unique_mat.next_pass = unique_outline
						target.append(unique_outline)
					mi.set_surface_override_material(i, unique_mat)
					target.append(unique_mat)

	for child in node.get_children():
		_collect_shader_materials_recursive(child, target)


func _setup_interior_trigger() -> void:
	if interior_trigger == null:
		return
	interior_trigger.collision_layer = 0
	interior_trigger.collision_mask = 1
	interior_trigger.monitoring = true
	interior_trigger.monitorable = false

	if not interior_trigger.body_entered.is_connected(_on_body_entered):
		interior_trigger.body_entered.connect(_on_body_entered)
	if not interior_trigger.body_exited.is_connected(_on_body_exited):
		interior_trigger.body_exited.connect(_on_body_exited)


func _on_body_entered(body: Node3D) -> void:
	if body == null or not body.is_in_group(player_group):
		return
	var bid := body.get_instance_id()
	if not _bodies_inside.has(bid):
		_bodies_inside.append(bid)
	_players_inside = _bodies_inside.size()
	_apply_visual_state(false)


func _on_body_exited(body: Node3D) -> void:
	if body == null:
		return
	var bid := body.get_instance_id()
	if _bodies_inside.has(bid):
		_bodies_inside.erase(bid)
	elif not body.is_in_group(player_group):
		return
	_players_inside = _bodies_inside.size()
	_apply_visual_state(false)


func set_roof_hidden(hidden: bool) -> void:
	_external_hidden = hidden
	_apply_visual_state(false)


func is_roof_hidden() -> bool:
	return _players_inside > 0 or _external_hidden


func get_roof_nodes() -> Array[Node3D]:
	return _roof_nodes


func _apply_visual_state(immediate: bool) -> void:
	var should_hide := is_roof_hidden()

	for roof_node in _roof_nodes:
		if is_instance_valid(roof_node):
			roof_node.visible = not should_hide

	if not immediate and should_hide == _is_currently_hidden:
		return
	_is_currently_hidden = should_hide

	if not _roof_shader_materials.is_empty():
		var target_fade := 1.0 if should_hide else 0.0
		if immediate:
			_set_fade_amount(target_fade)
		else:
			if _fade_tween and _fade_tween.is_running():
				_fade_tween.kill()
			_fade_tween = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
			_fade_tween.tween_method(_set_fade_amount, _current_fade, target_fade, transition_duration)

	if open_doors_on_enter:
		_animate_doors_and_gates(should_hide, immediate)


func _set_fade_amount(value: float) -> void:
	_current_fade = value
	for mat in _roof_shader_materials:
		if is_instance_valid(mat):
			mat.set_shader_parameter("fade_amount", value)


func _animate_doors_and_gates(open: bool, immediate: bool) -> void:
	if _door_entries.is_empty() and _gate_entries.is_empty():
		return

	if _door_tween and _door_tween.is_running():
		_door_tween.kill()

	var rad := deg_to_rad(door_open_angle_deg) if open else 0.0
	var gate_offset := gate_open_height if open else 0.0

	if immediate:
		for entry in _door_entries:
			var n: Node3D = entry["node"]
			if is_instance_valid(n):
				n.rotation.y = float(entry["base_rot_y"]) + float(entry["sign"]) * rad
		for entry in _gate_entries:
			var g: Node3D = entry["node"]
			if is_instance_valid(g):
				g.position.y = float(entry["base_y"]) + gate_offset
		return

	_door_tween = create_tween().set_parallel(true).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	for entry in _door_entries:
		var n: Node3D = entry["node"]
		if is_instance_valid(n):
			var target_rot := float(entry["base_rot_y"]) + float(entry["sign"]) * rad
			_door_tween.tween_property(n, "rotation:y", target_rot, transition_duration)
	for entry in _gate_entries:
		var g: Node3D = entry["node"]
		if is_instance_valid(g):
			var target_y := float(entry["base_y"]) + gate_offset
			_door_tween.tween_property(g, "position:y", target_y, transition_duration)
