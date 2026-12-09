extends Node3D
class_name MaleRoverVisual

## Visual controller for MaleRoverMage.tscn.
## Operates strictly on child `Model` so root stays at local (0, 0, 0) for walk-bobbing.
## Hides internal Blender/MMD morph helper meshes, normalizes height to 1.80 m with feet at Y=0,
## and isolates per-surface materials with ALPHA_HASH stealth support for GL Compatibility.

const TARGET_HEIGHT_M: float = 1.80
const STEALTH_ALPHA: float = 0.42
const MORPH_HIDE_PREFIXES: PackedStringArray = [
	"bai2_bai2Mat",
	"Cheek_CheekMat",
	"MI_Eyes__MI_Eyes_Mat",
]

var _model: Node3D
var _materials: Array[StandardMaterial3D] = []
var _is_stealthed: bool = false
var _initialized: bool = false


func _ready() -> void:
	_initialize_visual()


func _initialize_visual() -> void:
	if _initialized:
		return
	_initialized = true

	_model = get_node_or_null("Model") as Node3D
	if _model == null:
		return

	_materials.clear()
	_process_subtree(_model)
	_normalize_model_scale_and_grounding()
	set_stealth(_is_stealthed)


func _process_subtree(node: Node) -> void:
	if _is_morph_helper_name(node.name):
		if node is Node3D:
			(node as Node3D).visible = false
		return

	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			var sc := mi.mesh.get_surface_count()
			for i in range(sc):
				var src_mat := mi.get_active_material(i)
				var mat_copy: StandardMaterial3D
				if src_mat is StandardMaterial3D:
					mat_copy = (src_mat as StandardMaterial3D).duplicate() as StandardMaterial3D
				else:
					mat_copy = StandardMaterial3D.new()
				mat_copy.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
				var col := mat_copy.albedo_color
				col.a = 1.0
				mat_copy.albedo_color = col
				mi.set_surface_override_material(i, mat_copy)
				_materials.append(mat_copy)

	for child in node.get_children():
		_process_subtree(child)


func _is_morph_helper_name(node_name: String) -> bool:
	for prefix in MORPH_HIDE_PREFIXES:
		if node_name.begins_with(prefix):
			return true
	return false


func _normalize_model_scale_and_grounding() -> void:
	if _model == null:
		return
	_model.scale = Vector3.ONE
	_model.position = Vector3.ZERO

	var bounds := compute_model_visible_aabb()
	if bounds.size.y <= 0.001:
		return

	var scale_factor := TARGET_HEIGHT_M / bounds.size.y
	_model.scale = Vector3(scale_factor, scale_factor, scale_factor)
	_model.position = Vector3(
		-(bounds.position.x + bounds.size.x * 0.5) * scale_factor,
		-bounds.position.y * scale_factor,
		-(bounds.position.z + bounds.size.z * 0.5) * scale_factor
	)


func compute_model_visible_aabb() -> AABB:
	if _model == null:
		return AABB()
	var combined := AABB()
	var has_aabb := false
	var queue: Array[Dictionary] = [{"node": _model, "xform": Transform3D.IDENTITY}]

	while not queue.is_empty():
		var item: Dictionary = queue.pop_back()
		var n: Node = item["node"]
		var xform: Transform3D = item["xform"]
		if n is Node3D and n != _model:
			var n3 := n as Node3D
			if not n3.visible:
				continue
			xform = xform * n3.transform

		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if mi.visible and mi.mesh != null:
				var mesh_aabb := xform * mi.mesh.get_aabb()
				if not has_aabb:
					combined = mesh_aabb
					has_aabb = true
				else:
					combined = combined.merge(mesh_aabb)

		for child in n.get_children():
			queue.append({"node": child, "xform": xform})

	return combined if has_aabb else AABB()


func set_stealth(stealthed: bool) -> void:
	_is_stealthed = stealthed
	if not _initialized:
		_initialize_visual()
	var target_trans := BaseMaterial3D.TRANSPARENCY_ALPHA_HASH if stealthed else BaseMaterial3D.TRANSPARENCY_DISABLED
	var target_alpha := STEALTH_ALPHA if stealthed else 1.0
	for mat in _materials:
		if is_instance_valid(mat):
			mat.transparency = target_trans
			var col := mat.albedo_color
			col.a = target_alpha
			mat.albedo_color = col


func set_visual_visible(vis: bool) -> void:
	visible = vis
