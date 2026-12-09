extends Node3D
## Gắn script này vào node gốc prefab (nhà tròn hoặc prefab_square_house_8x8).
## - Khi nhân vật bước vào interior_trigger (Area3D): Roof ẩn hoàn toàn, Walls (+ Door_L/Door_R)
##   hạ mặt cắt xuống wall_cut_height (~0.85m), đồng bộ cả lớp Viền Mực Outline.
## - Nếu prefab có Door_L & Door_R (như prefab_square_house_8x8): tự động xoay mở 2 cánh cửa
##   mượt quanh trục bản lề khi nhân vật tới gần / vào nhà!

@export_group("References")
@export var walls_mesh: Node3D
@export var roof_mesh: Node3D
@export var interior_trigger: Area3D
@export var door_left: Node3D
@export var door_right: Node3D

@export_group("Cutaway Settings")
@export var player_group: StringName = &"player"
@export var wall_cut_height: float = 0.85
@export var fade_duration: float = 0.25

@export_group("Door Swing Settings")
@export var open_doors_on_enter: bool = true
@export var door_open_angle_deg: float = 100.0
@export var door_swing_duration: float = 0.30

var _wall_materials: Array[ShaderMaterial] = []
var _roof_materials: Array[ShaderMaterial] = []
var _fade_tween: Tween
var _door_tween: Tween
var _current_fade: float = 0.0
var _players_inside: int = 0


func _ready() -> void:
	_collect_recursive(walls_mesh, _wall_materials, wall_cut_height)
	_collect_recursive(roof_mesh, _roof_materials, -1.0)

	if interior_trigger:
		interior_trigger.body_entered.connect(_on_body_entered)
		interior_trigger.body_exited.connect(_on_body_exited)


func _collect_recursive(root_node: Node, target: Array[ShaderMaterial], cut_h: float) -> void:
	if not root_node:
		return
	if root_node is MeshInstance3D:
		_collect_shader_materials(root_node as MeshInstance3D, target, cut_h)
	for child in root_node.get_children():
		_collect_recursive(child, target, cut_h)


func _collect_shader_materials(mesh_node: MeshInstance3D, target: Array[ShaderMaterial], cut_h: float) -> void:
	if not mesh_node.mesh:
		return

	var surface_count := mesh_node.mesh.get_surface_count()
	for i in surface_count:
		var mat := mesh_node.get_active_material(i)
		if mat is ShaderMaterial:
			var unique_mat := mat.duplicate() as ShaderMaterial
			unique_mat.set_shader_parameter("cut_height", cut_h)
			unique_mat.set_shader_parameter("fade_amount", 0.0)

			if unique_mat.next_pass is ShaderMaterial:
				var unique_outline := unique_mat.next_pass.duplicate() as ShaderMaterial
				unique_outline.set_shader_parameter("cut_height", cut_h)
				unique_outline.set_shader_parameter("fade_amount", 0.0)
				unique_mat.next_pass = unique_outline
				target.append(unique_outline)

			mesh_node.set_surface_override_material(i, unique_mat)
			target.append(unique_mat)


func _on_body_entered(body: Node3D) -> void:
	if not body.is_in_group(player_group):
		return
	_players_inside += 1
	if _players_inside == 1:
		_animate_fade(1.0)
		if open_doors_on_enter:
			_animate_doors(true)


func _on_body_exited(body: Node3D) -> void:
	if not body.is_in_group(player_group):
		return
	_players_inside = max(0, _players_inside - 1)
	if _players_inside == 0:
		_animate_fade(0.0)
		if open_doors_on_enter:
			_animate_doors(false)


func _animate_fade(target_fade: float) -> void:
	if _fade_tween and _fade_tween.is_running():
		_fade_tween.kill()

	_fade_tween = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_fade_tween.tween_method(_set_fade_amount, _current_fade, target_fade, fade_duration)


func _animate_doors(open: bool) -> void:
	if not door_left and not door_right:
		return
	if _door_tween and _door_tween.is_running():
		_door_tween.kill()

	var rad := deg_to_rad(door_open_angle_deg) if open else 0.0
	_door_tween = create_tween().set_parallel(true).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	if door_left:
		_door_tween.tween_property(door_left, "rotation:y", -rad, door_swing_duration)
	if door_right:
		_door_tween.tween_property(door_right, "rotation:y", rad, door_swing_duration)


func _set_fade_amount(value: float) -> void:
	_current_fade = value
	for mat in _wall_materials:
		mat.set_shader_parameter("fade_amount", value)
	for mat in _roof_materials:
		mat.set_shader_parameter("fade_amount", value)
