extends Node3D
class_name MaleRoverVisual

## Visual & Animation controller for MaleRoverMage.tscn.
## Operates strictly on child `Model` so root stays at local (0, 0, 0).
## - Hides internal Blender/MMD morph helper meshes & isolates per-surface materials (ALPHA_HASH stealth).
## - Normalizes height to 1.80 m with feet grounded at Y=0.
## - Automatically builds a full anatomical Pivot Rig (Pelvis, Thigh/Shin L+R, UpperTorso,
##   ChestBreathPivot for breathing heave, Coat/Skirts, Pauldrons, Arms + split L/R Bare Hands, Head)
##   and populates a standard Godot AnimationPlayer with keyframed animations:
##     1. `idle_breathe` : Dung im 1 — tho deu, nguc phap phong tu nhien
##     2. `idle_arcane`  : Dung im 2 — tho sau, nguc phap phong ro, nhin trai/phai, tay tu luc nhe
##     3. `run`          : Chay thuong — sai chan, gap goi, danh tay nguoc pha, ao choang bay
##     4. `sprint`       : Chay nuoc rut (Shift / 15 m/s) — nghieng nguoi sau, sai chan nhanh
##     5. `attack`       : Vung tay niem phep / danh thuong

const TARGET_HEIGHT_M: float = 1.80
const STEALTH_ALPHA: float = 0.42
const MORPH_HIDE_PREFIXES: PackedStringArray = [
	"bai2_bai2Mat",
	"Cheek_CheekMat",
	"MI_Eyes__MI_Eyes_Mat",
]

const ANIM_IDLE_BREATHE := "idle_breathe"
const ANIM_IDLE_ARCANE := "idle_arcane"
const ANIM_RUN := "run"
const ANIM_SPRINT := "sprint"
const ANIM_ATTACK := "attack"

var _model: Node3D
var _anim_player: AnimationPlayer
var _materials: Array[StandardMaterial3D] = []
var _is_stealthed: bool = false
var _initialized: bool = false
var _rig_ready: bool = false

var _locomotion_mode: String = ANIM_IDLE_BREATHE
var _manual_anim_lock: bool = false
var _attack_timer: float = 0.0
var _idle_cycle_timer: float = 0.0
var _idle_use_arcane: bool = false


func _ready() -> void:
	_initialize_visual()


func _process(delta: float) -> void:
	if not _rig_ready or _anim_player == null or not is_instance_valid(_anim_player):
		return

	if _attack_timer > 0.0:
		_attack_timer = maxf(0.0, _attack_timer - delta)
		if _attack_timer <= 0.0 and not _manual_anim_lock:
			_play_internal(_locomotion_mode, 0.16)
		return

	if _manual_anim_lock:
		return

	# Khi dang dung im: luan phien muot giua `idle_breathe` (2 nhip tho) va `idle_arcane` (1 nhip tho sau + quan sat)
	if _locomotion_mode == ANIM_IDLE_BREATHE or _locomotion_mode == ANIM_IDLE_ARCANE:
		_idle_cycle_timer += delta
		var switch_after: float = 3.6 if _idle_use_arcane else 5.6
		if _idle_cycle_timer >= switch_after:
			_idle_cycle_timer = 0.0
			_idle_use_arcane = not _idle_use_arcane
			var next_idle: String = ANIM_IDLE_ARCANE if _idle_use_arcane else ANIM_IDLE_BREATHE
			_locomotion_mode = next_idle
			_play_internal(next_idle, 0.40)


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
	_build_animation_rig()
	set_stealth(_is_stealthed)


func get_animation_player() -> AnimationPlayer:
	if not _initialized:
		_initialize_visual()
	return _anim_player


func get_animation_names() -> PackedStringArray:
	return PackedStringArray([
		ANIM_IDLE_BREATHE,
		ANIM_IDLE_ARCANE,
		ANIM_RUN,
		ANIM_SPRINT,
		ANIM_ATTACK,
	])


func play_animation(anim_name: String, blend: float = 0.18, lock_manual: bool = false) -> void:
	if not _initialized:
		_initialize_visual()
	_manual_anim_lock = lock_manual
	_attack_timer = 0.0
	_locomotion_mode = anim_name
	_play_internal(anim_name, blend)


func set_locomotion_state(flat_speed: float, is_sprinting: bool = false, is_dashing: bool = false) -> void:
	if not _initialized:
		_initialize_visual()
	if not _rig_ready:
		return

	_manual_anim_lock = false
	var desired: String
	if is_dashing or (flat_speed > 0.30 and (is_sprinting or flat_speed > 10.5)):
		desired = ANIM_SPRINT
		_idle_cycle_timer = 0.0
	elif flat_speed > 0.30:
		desired = ANIM_RUN
		_idle_cycle_timer = 0.0
	else:
		desired = ANIM_IDLE_ARCANE if _idle_use_arcane else ANIM_IDLE_BREATHE

	if desired != _locomotion_mode:
		_locomotion_mode = desired
		if _attack_timer <= 0.0:
			var blend_sec: float = 0.14 if (desired == ANIM_RUN or desired == ANIM_SPRINT) else 0.24
			_play_internal(desired, blend_sec)

	# Dieu chinh toc do chu ky chay ty le voi toc do thuc te
	if _anim_player != null and _attack_timer <= 0.0:
		if desired == ANIM_RUN:
			_anim_player.speed_scale = clampf(flat_speed / 7.6, 0.72, 1.38)
		elif desired == ANIM_SPRINT:
			_anim_player.speed_scale = 1.35 if is_dashing else clampf(flat_speed / 13.5, 0.92, 1.45)
		else:
			_anim_player.speed_scale = 1.0


func play_attack() -> void:
	if not _initialized:
		_initialize_visual()
	if not _rig_ready or _anim_player == null:
		return
	_attack_timer = 0.34
	_anim_player.speed_scale = 1.0
	_anim_player.play(ANIM_ATTACK, 0.06)


func _play_internal(anim_name: String, blend: float) -> void:
	if _anim_player == null or not is_instance_valid(_anim_player):
		return
	if not _anim_player.has_animation(anim_name):
		return
	if _anim_player.current_animation == anim_name and _anim_player.is_playing():
		return
	_anim_player.speed_scale = 1.0
	_anim_player.play(anim_name, blend)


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


# ==============================================================================
# ANATOMICAL PIVOT RIG + KEYFRAMED ANIMATION LIBRARY (IDLE BREATHE / ARCANE / RUN / SPRINT / ATTACK)
# ==============================================================================

func _build_animation_rig() -> void:
	if _model == null or _rig_ready:
		return

	# Thu thap toan bo con truc tiep cua Model truoc khi tao he pivot
	var orig_children: Array[Node3D] = []
	for ch in _model.get_children():
		if ch is Node3D:
			orig_children.append(ch as Node3D)

	if orig_children.is_empty():
		return

	# Tach mesh `Rover_Bare_Hands` (ca 2 ban tay trong 1 mesh) thanh tay Trai (+X) va tay Phai (-X)
	var hand_left_node: MeshInstance3D = null
	var hand_right_node: MeshInstance3D = null
	var bare_hands_node := _model.get_node_or_null("Rover_Bare_Hands") as MeshInstance3D
	if bare_hands_node != null and bare_hands_node.mesh != null:
		var split_res := _split_mesh_by_x(bare_hands_node)
		hand_left_node = split_res.get("left", null) as MeshInstance3D
		hand_right_node = split_res.get("right", null) as MeshInstance3D
		if hand_left_node != null and hand_right_node != null:
			_model.add_child(hand_left_node)
			_model.add_child(hand_right_node)
			bare_hands_node.visible = false
			orig_children.erase(bare_hands_node)

	# 1. Tao cay xuong Pivot theo dung toa do giai phau cua male_rover_mage_final.glb (Y: 0.00 -> ~4.03)
	var rig_root := _make_pivot(_model, "RigRoot", Vector3.ZERO)
	var pelvis := _make_pivot(rig_root, "PelvisPivot", Vector3(0.0, 2.22, -0.05))

	var skirt_l := _make_pivot(pelvis, "SkirtPivot_L", Vector3(0.16, 0.42, 0.17))
	var skirt_r := _make_pivot(pelvis, "SkirtPivot_R", Vector3(-0.16, 0.42, 0.17))

	var thigh_l := _make_pivot(pelvis, "ThighPivot_L", Vector3(0.17, 0.00, 0.00))
	var shin_l := _make_pivot(thigh_l, "ShinPivot_L", Vector3(0.00, -1.07, -0.01))

	var thigh_r := _make_pivot(pelvis, "ThighPivot_R", Vector3(-0.17, 0.00, 0.00))
	var shin_r := _make_pivot(thigh_r, "ShinPivot_R", Vector3(0.00, -1.07, -0.01))

	var upper_torso := _make_pivot(pelvis, "UpperTorsoPivot", Vector3(0.0, 0.46, 0.00)) # World Y = 2.68
	var chest_breath := _make_pivot(upper_torso, "ChestBreathPivot", Vector3(0.0, 0.28, -0.02)) # World Y = 2.96
	var coat_pivot := _make_pivot(upper_torso, "CoatPivot", Vector3(0.0, 0.66, -0.06)) # World Y = 3.34

	var pauldron_l := _make_pivot(upper_torso, "PauldronPivot_L", Vector3(0.34, 0.66, -0.03))
	var pauldron_r := _make_pivot(upper_torso, "PauldronPivot_R", Vector3(-0.34, 0.66, -0.03))

	var arm_l := _make_pivot(upper_torso, "ArmPivot_L", Vector3(0.34, 0.66, -0.03))
	var arm_rest_l := _make_pivot(arm_l, "ArmRest_L", Vector3.ZERO)

	var arm_r := _make_pivot(upper_torso, "ArmPivot_R", Vector3(-0.34, 0.66, -0.03))
	var arm_rest_r := _make_pivot(arm_r, "ArmRest_R", Vector3.ZERO)

	var head_pivot := _make_pivot(upper_torso, "HeadPivot", Vector3(0.0, 0.80, 0.02)) # World Y = 3.48

	# 2. Gan tung bo phan vao dung Pivot giu nguyen vi tri goc 100% chinh xac
	for child in orig_children:
		var nm: String = child.name
		var target_pivot: Node3D = pelvis

		if nm == "Sketchfab_model" or nm.contains("Male Rover"):
			target_pivot = head_pivot
		elif nm == "Mage_Trousers_Leg_Left":
			target_pivot = thigh_l
		elif nm == "Mage_Trousers_Leg_Right":
			target_pivot = thigh_r
		elif nm.begins_with("Mage_Boot_") and nm.ends_with("_Left"):
			target_pivot = shin_l
		elif nm.begins_with("Mage_Boot_") and nm.ends_with("_Right"):
			target_pivot = shin_r
		elif nm == "Mage_Inner_Skirt_Left":
			target_pivot = skirt_l
		elif nm == "Mage_Inner_Skirt_Right":
			target_pivot = skirt_r
		elif nm == "Mage_Bell_Sleeve_Left" or nm == "Mage_Wrist_Bracer_Left":
			target_pivot = arm_rest_l
		elif nm == "Mage_Bell_Sleeve_Right" or nm == "Mage_Wrist_Bracer_Right":
			target_pivot = arm_rest_r
		elif nm == "Mage_Pauldron_Left" or nm == "Mage_Shoulder_Cape_Left":
			target_pivot = pauldron_l
		elif nm == "Mage_Pauldron_Right" or nm == "Mage_Shoulder_Cape_Right":
			target_pivot = pauldron_r
		elif nm == "Mage_Outer_Coat" or nm == "Mage_Draped_Hood":
			target_pivot = coat_pivot
		elif _is_chest_part_name(nm):
			target_pivot = chest_breath
		else:
			target_pivot = pelvis

		_reparent_preserving_model_xform(child, target_pivot)

	if hand_left_node != null:
		_reparent_preserving_model_xform(hand_left_node, arm_rest_l)
	if hand_right_node != null:
		_reparent_preserving_model_xform(hand_right_node, arm_rest_r)

	# 3. Ha 2 canh tay tu tu the A-pose xuong tu the tu nhien doc than nguoi (-28 deg Trai, +28 deg Phai)
	arm_rest_l.rotation.z = deg_to_rad(-28.0)
	arm_rest_r.rotation.z = deg_to_rad(28.0)

	# 4. Tao Godot AnimationPlayer + AnimationLibrary voi 5 animation chuan
	_anim_player = get_node_or_null("AnimationPlayer") as AnimationPlayer
	if _anim_player == null:
		_anim_player = AnimationPlayer.new()
		_anim_player.name = "AnimationPlayer"
		add_child(_anim_player)
	_anim_player.root_node = NodePath("../Model")

	var lib := AnimationLibrary.new()
	lib.add_animation(ANIM_IDLE_BREATHE, _create_idle_breathe_anim())
	lib.add_animation(ANIM_IDLE_ARCANE, _create_idle_arcane_anim())
	lib.add_animation(ANIM_RUN, _create_run_anim())
	lib.add_animation(ANIM_SPRINT, _create_sprint_anim())
	lib.add_animation(ANIM_ATTACK, _create_attack_anim())

	if _anim_player.has_animation_library(""):
		_anim_player.remove_animation_library("")
	_anim_player.add_animation_library("", lib)

	_rig_ready = true
	_locomotion_mode = ANIM_IDLE_BREATHE
	_play_internal(ANIM_IDLE_BREATHE, 0.0)


func _make_pivot(parent: Node3D, pivot_name: String, local_pos: Vector3) -> Node3D:
	var p := Node3D.new()
	p.name = pivot_name
	p.position = local_pos
	parent.add_child(p)
	return p


func _reparent_preserving_model_xform(node: Node3D, target_pivot: Node3D) -> void:
	var node_in_model := _get_xform_relative_to_model(node)
	var pivot_in_model := _get_xform_relative_to_model(target_pivot)
	var old_parent := node.get_parent()
	if old_parent != null:
		old_parent.remove_child(node)
	target_pivot.add_child(node)
	node.transform = pivot_in_model.affine_inverse() * node_in_model


func _get_xform_relative_to_model(node: Node3D) -> Transform3D:
	var chain: Array[Node3D] = []
	var cur: Node = node
	while cur != null and cur != _model:
		if cur is Node3D:
			chain.append(cur as Node3D)
		cur = cur.get_parent()
	var xf := Transform3D.IDENTITY
	for i in range(chain.size() - 1, -1, -1):
		xf = xf * chain[i].transform
	return xf


func _is_chest_part_name(nm: String) -> bool:
	return (
		nm == "Mage_Undershirt_Collar"
		or nm == "Mage_Inner_Wrap_Over"
		or nm == "Mage_Inner_Wrap_Under"
		or nm.begins_with("Mage_Lapel_")
		or nm.begins_with("Mage_Chest_")
		or nm == "Mage_Chain_Center_Gem"
		or nm.begins_with("Mage_Clasp_")
	)


func _split_mesh_by_x(src_mi: MeshInstance3D) -> Dictionary:
	var src_mesh := src_mi.mesh
	if src_mesh == null:
		return {}

	var left_mesh := ArrayMesh.new()
	var right_mesh := ArrayMesh.new()
	var has_left := false
	var has_right := false
	var left_mats: Array[StandardMaterial3D] = []
	var right_mats: Array[StandardMaterial3D] = []

	var surf_count := src_mesh.get_surface_count()
	for s in range(surf_count):
		var arrays := src_mesh.surface_get_arrays(s)
		if arrays.size() <= Mesh.ARRAY_VERTEX or not (arrays[Mesh.ARRAY_VERTEX] is PackedVector3Array):
			continue
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] if arrays[Mesh.ARRAY_NORMAL] is PackedVector3Array else PackedVector3Array()
		var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] if arrays[Mesh.ARRAY_TEX_UV] is PackedVector2Array else PackedVector2Array()
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] is PackedInt32Array else PackedInt32Array()

		var st_l := SurfaceTool.new()
		var st_r := SurfaceTool.new()
		st_l.begin(Mesh.PRIMITIVE_TRIANGLES)
		st_r.begin(Mesh.PRIMITIVE_TRIANGLES)
		var tri_l := 0
		var tri_r := 0

		var tri_count: int = (indices.size() / 3) if not indices.is_empty() else (verts.size() / 3)
		for t in range(tri_count):
			var i0: int = indices[t * 3] if not indices.is_empty() else (t * 3)
			var i1: int = indices[t * 3 + 1] if not indices.is_empty() else (t * 3 + 1)
			var i2: int = indices[t * 3 + 2] if not indices.is_empty() else (t * 3 + 2)
			var cx: float = (verts[i0].x + verts[i1].x + verts[i2].x) / 3.0
			var st: SurfaceTool = st_l if cx >= 0.0 else st_r
			if cx >= 0.0:
				tri_l += 1
			else:
				tri_r += 1
			for idx in [i0, i1, i2]:
				if idx < norms.size():
					st.set_normal(norms[idx])
				if idx < uvs.size():
					st.set_uv(uvs[idx])
				st.add_vertex(verts[idx])

		var src_mat := src_mi.get_active_material(s)
		if tri_l > 0:
			if norms.is_empty():
				st_l.generate_normals()
			st_l.commit(left_mesh)
			has_left = true
			left_mats.append(_clone_surface_mat(src_mat))
		if tri_r > 0:
			if norms.is_empty():
				st_r.generate_normals()
			st_r.commit(right_mesh)
			has_right = true
			right_mats.append(_clone_surface_mat(src_mat))

	if not has_left or not has_right:
		return {}

	var mi_l := MeshInstance3D.new()
	mi_l.name = "Rover_Bare_Hand_Left"
	mi_l.mesh = left_mesh
	mi_l.transform = src_mi.transform
	for i in range(left_mats.size()):
		mi_l.set_surface_override_material(i, left_mats[i])
		_materials.append(left_mats[i])

	var mi_r := MeshInstance3D.new()
	mi_r.name = "Rover_Bare_Hand_Right"
	mi_r.mesh = right_mesh
	mi_r.transform = src_mi.transform
	for i in range(right_mats.size()):
		mi_r.set_surface_override_material(i, right_mats[i])
		_materials.append(right_mats[i])

	return {"left": mi_l, "right": mi_r}


func _clone_surface_mat(src_mat: Material) -> StandardMaterial3D:
	if src_mat is StandardMaterial3D:
		return (src_mat as StandardMaterial3D).duplicate() as StandardMaterial3D
	return StandardMaterial3D.new()


# ------------------------------------------------------------------------------
# ANIMATION 1: `idle_breathe` — Dung im 1 (Tho deu, nguc phap phong ro rang)
# ------------------------------------------------------------------------------
func _create_idle_breathe_anim() -> Animation:
	var a := Animation.new()
	a.length = 2.8
	a.loop_mode = Animation.LOOP_LINEAR

	var p_rig := "RigRoot"
	var p_pelvis := "RigRoot/PelvisPivot"
	var p_torso := "RigRoot/PelvisPivot/UpperTorsoPivot"
	var p_chest := "RigRoot/PelvisPivot/UpperTorsoPivot/ChestBreathPivot"
	var p_coat := "RigRoot/PelvisPivot/UpperTorsoPivot/CoatPivot"
	var p_pl_l := "RigRoot/PelvisPivot/UpperTorsoPivot/PauldronPivot_L"
	var p_pl_r := "RigRoot/PelvisPivot/UpperTorsoPivot/PauldronPivot_R"
	var p_arm_l := "RigRoot/PelvisPivot/UpperTorsoPivot/ArmPivot_L"
	var p_arm_r := "RigRoot/PelvisPivot/UpperTorsoPivot/ArmPivot_R"
	var p_head := "RigRoot/PelvisPivot/UpperTorsoPivot/HeadPivot"
	var p_th_l := "RigRoot/PelvisPivot/ThighPivot_L"
	var p_th_r := "RigRoot/PelvisPivot/ThighPivot_R"
	var p_sh_l := "RigRoot/PelvisPivot/ThighPivot_L/ShinPivot_L"
	var p_sh_r := "RigRoot/PelvisPivot/ThighPivot_R/ShinPivot_R"
	var p_sk_l := "RigRoot/PelvisPivot/SkirtPivot_L"
	var p_sk_r := "RigRoot/PelvisPivot/SkirtPivot_R"

	var t: Array[float] = [0.0, 1.10, 1.45, 2.45, 2.80]

	_add_vec3_track(a, p_rig + ":position", t, [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])
	_add_vec3_track(a, p_pelvis + ":position", t, [
		Vector3(0.0, 2.22, -0.05),
		Vector3(0.0, 2.238, -0.05),
		Vector3(0.0, 2.234, -0.05),
		Vector3(0.0, 2.214, -0.05),
		Vector3(0.0, 2.22, -0.05),
	])
	_add_rot_deg_track(a, p_pelvis + ":rotation", t, [
		Vector3(0.0, 0.0, 0.0),
		Vector3(-0.8, 0.0, 0.0),
		Vector3(-0.5, 0.0, 0.0),
		Vector3(0.6, 0.0, 0.0),
		Vector3(0.0, 0.0, 0.0),
	])

	# Nguc phap phong: hit vao phong ra truoc (+9.5% Z), no ngang (+3.8% X), nang nguc len (+2.6% Y)
	_add_vec3_track(a, p_chest + ":scale", t, [
		Vector3(1.000, 1.000, 1.000),
		Vector3(1.038, 1.028, 1.098),
		Vector3(1.032, 1.024, 1.086),
		Vector3(0.990, 0.994, 0.978),
		Vector3(1.000, 1.000, 1.000),
	])
	_add_vec3_track(a, p_chest + ":position", t, [
		Vector3(0.0, 0.28, -0.02),
		Vector3(0.0, 0.318, -0.008),
		Vector3(0.0, 0.312, -0.010),
		Vector3(0.0, 0.272, -0.024),
		Vector3(0.0, 0.28, -0.02),
	])

	# Ao choang nguc cung no nhe theo nhip tho
	_add_vec3_track(a, p_coat + ":scale", t, [
		Vector3(1.000, 1.000, 1.000),
		Vector3(1.022, 1.012, 1.055),
		Vector3(1.018, 1.010, 1.048),
		Vector3(0.994, 0.997, 0.988),
		Vector3(1.000, 1.000, 1.000),
	])
	_add_rot_deg_track(a, p_coat + ":rotation", t, [
		Vector3(1.5, 0.0, 0.0),
		Vector3(0.0, 0.0, 0.0),
		Vector3(0.4, 0.0, 0.0),
		Vector3(2.2, 0.0, 0.0),
		Vector3(1.5, 0.0, 0.0),
	])

	# Than tren uon nhe mo nguc khi hit vao
	_add_rot_deg_track(a, p_torso + ":rotation", t, [
		Vector3(1.2, 0.0, 0.0),
		Vector3(-2.4, 0.0, 0.0),
		Vector3(-1.8, 0.0, 0.0),
		Vector3(2.0, 0.0, 0.0),
		Vector3(1.2, 0.0, 0.0),
	])

	# Vai va tay nang len theo nhip hit vao, ha nhe khi tho ra
	_add_vec3_track(a, p_pl_l + ":position", t, [
		Vector3(0.34, 0.66, -0.03),
		Vector3(0.352, 0.706, -0.03),
		Vector3(0.349, 0.698, -0.03),
		Vector3(0.336, 0.652, -0.03),
		Vector3(0.34, 0.66, -0.03),
	])
	_add_vec3_track(a, p_pl_r + ":position", t, [
		Vector3(-0.34, 0.66, -0.03),
		Vector3(-0.352, 0.706, -0.03),
		Vector3(-0.349, 0.698, -0.03),
		Vector3(-0.336, 0.652, -0.03),
		Vector3(-0.34, 0.66, -0.03),
	])
	_add_rot_deg_track(a, p_pl_l + ":rotation", t, [
		Vector3(0.0, 0.0, 0.0),
		Vector3(-1.5, 0.0, 3.2),
		Vector3(-1.0, 0.0, 2.5),
		Vector3(1.0, 0.0, -1.0),
		Vector3(0.0, 0.0, 0.0),
	])
	_add_rot_deg_track(a, p_pl_r + ":rotation", t, [
		Vector3(0.0, 0.0, 0.0),
		Vector3(-1.5, 0.0, -3.2),
		Vector3(-1.0, 0.0, -2.5),
		Vector3(1.0, 0.0, 1.0),
		Vector3(0.0, 0.0, 0.0),
	])

	_add_vec3_track(a, p_arm_l + ":position", t, [
		Vector3(0.34, 0.66, -0.03),
		Vector3(0.352, 0.700, -0.03),
		Vector3(0.348, 0.694, -0.03),
		Vector3(0.336, 0.654, -0.03),
		Vector3(0.34, 0.66, -0.03),
	])
	_add_vec3_track(a, p_arm_r + ":position", t, [
		Vector3(-0.34, 0.66, -0.03),
		Vector3(-0.352, 0.700, -0.03),
		Vector3(-0.348, 0.694, -0.03),
		Vector3(-0.336, 0.654, -0.03),
		Vector3(-0.34, 0.66, -0.03),
	])
	_add_rot_deg_track(a, p_arm_l + ":rotation", t, [
		Vector3(-8.0, 0.0, 0.0),
		Vector3(-11.5, 0.0, 3.8),
		Vector3(-10.5, 0.0, 3.0),
		Vector3(-6.5, 0.0, -0.8),
		Vector3(-8.0, 0.0, 0.0),
	])
	_add_rot_deg_track(a, p_arm_r + ":rotation", t, [
		Vector3(-9.0, 0.0, 0.0),
		Vector3(-12.5, 0.0, -3.8),
		Vector3(-11.5, 0.0, -3.0),
		Vector3(-7.5, 0.0, 0.8),
		Vector3(-9.0, 0.0, 0.0),
	])

	# Dau nhip nhang nhe theo nhip tho
	_add_vec3_track(a, p_head + ":position", t, [
		Vector3(0.0, 0.80, 0.02),
		Vector3(0.0, 0.834, 0.02),
		Vector3(0.0, 0.828, 0.02),
		Vector3(0.0, 0.794, 0.02),
		Vector3(0.0, 0.80, 0.02),
	])
	_add_rot_deg_track(a, p_head + ":rotation", t, [
		Vector3(1.5, 0.0, 0.0),
		Vector3(-1.8, 1.5, 0.0),
		Vector3(-1.2, 1.2, 0.0),
		Vector3(2.4, -1.0, 0.0),
		Vector3(1.5, 0.0, 0.0),
	])

	# Chan dung vung vang, tha long
	_add_rot_deg_track(a, p_th_l + ":rotation", t, [Vector3(-3.0, 0.0, 0.0), Vector3(-2.5, 0.0, 0.0), Vector3(-2.6, 0.0, 0.0), Vector3(-3.2, 0.0, 0.0), Vector3(-3.0, 0.0, 0.0)])
	_add_rot_deg_track(a, p_th_r + ":rotation", t, [Vector3(2.5, 0.0, 0.0), Vector3(2.0, 0.0, 0.0), Vector3(2.1, 0.0, 0.0), Vector3(2.8, 0.0, 0.0), Vector3(2.5, 0.0, 0.0)])
	_add_rot_deg_track(a, p_sh_l + ":rotation", t, [Vector3(3.5, 0.0, 0.0), Vector3(2.5, 0.0, 0.0), Vector3(2.8, 0.0, 0.0), Vector3(4.0, 0.0, 0.0), Vector3(3.5, 0.0, 0.0)])
	_add_rot_deg_track(a, p_sh_r + ":rotation", t, [Vector3(2.5, 0.0, 0.0), Vector3(1.8, 0.0, 0.0), Vector3(2.0, 0.0, 0.0), Vector3(3.0, 0.0, 0.0), Vector3(2.5, 0.0, 0.0)])
	_add_rot_deg_track(a, p_sk_l + ":rotation", t, [Vector3(-2.0, 0.0, 0.0), Vector3(-1.0, 0.0, 0.0), Vector3(-1.2, 0.0, 0.0), Vector3(-2.4, 0.0, 0.0), Vector3(-2.0, 0.0, 0.0)])
	_add_rot_deg_track(a, p_sk_r + ":rotation", t, [Vector3(1.0, 0.0, 0.0), Vector3(0.5, 0.0, 0.0), Vector3(0.6, 0.0, 0.0), Vector3(1.4, 0.0, 0.0), Vector3(1.0, 0.0, 0.0)])

	return a


# ------------------------------------------------------------------------------
# ANIMATION 2: `idle_arcane` — Dung im 2 (Tho sau, nguc phap phong + quan sat trai/phai + tay tu luc)
# ------------------------------------------------------------------------------
func _create_idle_arcane_anim() -> Animation:
	var a := Animation.new()
	a.length = 3.6
	a.loop_mode = Animation.LOOP_LINEAR

	var p_rig := "RigRoot"
	var p_pelvis := "RigRoot/PelvisPivot"
	var p_torso := "RigRoot/PelvisPivot/UpperTorsoPivot"
	var p_chest := "RigRoot/PelvisPivot/UpperTorsoPivot/ChestBreathPivot"
	var p_coat := "RigRoot/PelvisPivot/UpperTorsoPivot/CoatPivot"
	var p_pl_l := "RigRoot/PelvisPivot/UpperTorsoPivot/PauldronPivot_L"
	var p_pl_r := "RigRoot/PelvisPivot/UpperTorsoPivot/PauldronPivot_R"
	var p_arm_l := "RigRoot/PelvisPivot/UpperTorsoPivot/ArmPivot_L"
	var p_arm_r := "RigRoot/PelvisPivot/UpperTorsoPivot/ArmPivot_R"
	var p_head := "RigRoot/PelvisPivot/UpperTorsoPivot/HeadPivot"
	var p_th_l := "RigRoot/PelvisPivot/ThighPivot_L"
	var p_th_r := "RigRoot/PelvisPivot/ThighPivot_R"
	var p_sh_l := "RigRoot/PelvisPivot/ThighPivot_L/ShinPivot_L"
	var p_sh_r := "RigRoot/PelvisPivot/ThighPivot_R/ShinPivot_R"
	var p_sk_l := "RigRoot/PelvisPivot/SkirtPivot_L"
	var p_sk_r := "RigRoot/PelvisPivot/SkirtPivot_R"

	var t: Array[float] = [0.0, 0.90, 1.80, 2.70, 3.60]

	_add_vec3_track(a, p_rig + ":position", t, [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])
	_add_vec3_track(a, p_pelvis + ":position", t, [
		Vector3(0.0, 2.22, -0.05),
		Vector3(0.035, 2.242, -0.05),
		Vector3(0.010, 2.214, -0.05),
		Vector3(-0.035, 2.238, -0.05),
		Vector3(0.0, 2.22, -0.05),
	])
	_add_rot_deg_track(a, p_pelvis + ":rotation", t, [
		Vector3(0.0, 0.0, 0.0),
		Vector3(-1.0, 4.5, 1.2),
		Vector3(0.8, 0.0, 0.0),
		Vector3(-0.8, -4.5, -1.2),
		Vector3(0.0, 0.0, 0.0),
	])

	# Tho sau: 2 nhip phap phong ro trong chu ky 3.6s
	_add_vec3_track(a, p_chest + ":scale", t, [
		Vector3(1.000, 1.000, 1.000),
		Vector3(1.046, 1.034, 1.118),
		Vector3(0.988, 0.992, 0.975),
		Vector3(1.042, 1.030, 1.106),
		Vector3(1.000, 1.000, 1.000),
	])
	_add_vec3_track(a, p_chest + ":position", t, [
		Vector3(0.0, 0.28, -0.02),
		Vector3(0.0, 0.326, -0.004),
		Vector3(0.0, 0.270, -0.025),
		Vector3(0.0, 0.320, -0.006),
		Vector3(0.0, 0.28, -0.02),
	])
	_add_vec3_track(a, p_coat + ":scale", t, [
		Vector3(1.000, 1.000, 1.000),
		Vector3(1.028, 1.015, 1.066),
		Vector3(0.994, 0.996, 0.988),
		Vector3(1.025, 1.014, 1.060),
		Vector3(1.000, 1.000, 1.000),
	])
	_add_rot_deg_track(a, p_coat + ":rotation", t, [
		Vector3(1.5, 0.0, 0.0),
		Vector3(0.0, 2.0, 0.0),
		Vector3(2.4, 0.0, 0.0),
		Vector3(0.4, -2.0, 0.0),
		Vector3(1.5, 0.0, 0.0),
	])

	_add_rot_deg_track(a, p_torso + ":rotation", t, [
		Vector3(1.0, 0.0, 0.0),
		Vector3(-3.0, 7.5, -1.2),
		Vector3(2.2, 0.0, 0.0),
		Vector3(-2.6, -7.0, 1.2),
		Vector3(1.0, 0.0, 0.0),
	])

	_add_vec3_track(a, p_pl_l + ":position", t, [
		Vector3(0.34, 0.66, -0.03),
		Vector3(0.356, 0.714, -0.03),
		Vector3(0.335, 0.650, -0.03),
		Vector3(0.354, 0.708, -0.03),
		Vector3(0.34, 0.66, -0.03),
	])
	_add_vec3_track(a, p_pl_r + ":position", t, [
		Vector3(-0.34, 0.66, -0.03),
		Vector3(-0.356, 0.714, -0.03),
		Vector3(-0.335, 0.650, -0.03),
		Vector3(-0.354, 0.708, -0.03),
		Vector3(-0.34, 0.66, -0.03),
	])
	_add_rot_deg_track(a, p_pl_l + ":rotation", t, [
		Vector3(0.0, 0.0, 0.0),
		Vector3(-2.0, 0.0, 4.0),
		Vector3(1.0, 0.0, -1.0),
		Vector3(-1.8, 0.0, 3.6),
		Vector3(0.0, 0.0, 0.0),
	])
	_add_rot_deg_track(a, p_pl_r + ":rotation", t, [
		Vector3(0.0, 0.0, 0.0),
		Vector3(-3.0, 0.0, -4.5),
		Vector3(0.5, 0.0, 0.5),
		Vector3(-2.5, 0.0, -4.0),
		Vector3(0.0, 0.0, 0.0),
	])

	# Tay phai nang nhe len phia truoc nhu dang cam nhan ma luc Aether
	_add_vec3_track(a, p_arm_l + ":position", t, [
		Vector3(0.34, 0.66, -0.03),
		Vector3(0.354, 0.708, -0.03),
		Vector3(0.336, 0.652, -0.03),
		Vector3(0.352, 0.704, -0.03),
		Vector3(0.34, 0.66, -0.03),
	])
	_add_vec3_track(a, p_arm_r + ":position", t, [
		Vector3(-0.34, 0.66, -0.03),
		Vector3(-0.354, 0.708, -0.03),
		Vector3(-0.336, 0.652, -0.03),
		Vector3(-0.352, 0.704, -0.03),
		Vector3(-0.34, 0.66, -0.03),
	])
	_add_rot_deg_track(a, p_arm_l + ":rotation", t, [
		Vector3(-8.0, 0.0, 0.0),
		Vector3(-14.0, 0.0, 4.5),
		Vector3(-7.0, 0.0, -0.5),
		Vector3(-12.0, 0.0, 3.8),
		Vector3(-8.0, 0.0, 0.0),
	])
	_add_rot_deg_track(a, p_arm_r + ":rotation", t, [
		Vector3(-12.0, 0.0, 0.0),
		Vector3(-28.0, 6.0, -5.5),
		Vector3(-22.0, 4.0, -2.0),
		Vector3(-26.0, -4.0, -4.8),
		Vector3(-12.0, 0.0, 0.0),
	])

	# Dau quay quan sat trai -> giua -> phai -> giua
	_add_vec3_track(a, p_head + ":position", t, [
		Vector3(0.0, 0.80, 0.02),
		Vector3(0.0, 0.842, 0.02),
		Vector3(0.0, 0.792, 0.02),
		Vector3(0.0, 0.838, 0.02),
		Vector3(0.0, 0.80, 0.02),
	])
	_add_rot_deg_track(a, p_head + ":rotation", t, [
		Vector3(1.5, 0.0, 0.0),
		Vector3(-2.0, 16.0, -1.5),
		Vector3(2.2, 2.0, 0.0),
		Vector3(-1.5, -15.0, 1.5),
		Vector3(1.5, 0.0, 0.0),
	])

	_add_rot_deg_track(a, p_th_l + ":rotation", t, [Vector3(-3.0, 0.0, 0.0), Vector3(-5.0, 0.0, 0.0), Vector3(-2.5, 0.0, 0.0), Vector3(-1.5, 0.0, 0.0), Vector3(-3.0, 0.0, 0.0)])
	_add_rot_deg_track(a, p_th_r + ":rotation", t, [Vector3(2.5, 0.0, 0.0), Vector3(1.0, 0.0, 0.0), Vector3(2.8, 0.0, 0.0), Vector3(4.5, 0.0, 0.0), Vector3(2.5, 0.0, 0.0)])
	_add_rot_deg_track(a, p_sh_l + ":rotation", t, [Vector3(3.5, 0.0, 0.0), Vector3(5.5, 0.0, 0.0), Vector3(3.0, 0.0, 0.0), Vector3(2.0, 0.0, 0.0), Vector3(3.5, 0.0, 0.0)])
	_add_rot_deg_track(a, p_sh_r + ":rotation", t, [Vector3(2.5, 0.0, 0.0), Vector3(1.5, 0.0, 0.0), Vector3(3.0, 0.0, 0.0), Vector3(4.5, 0.0, 0.0), Vector3(2.5, 0.0, 0.0)])
	_add_rot_deg_track(a, p_sk_l + ":rotation", t, [Vector3(-2.0, 0.0, 0.0), Vector3(-4.0, 0.0, 0.0), Vector3(-1.5, 0.0, 0.0), Vector3(-1.0, 0.0, 0.0), Vector3(-2.0, 0.0, 0.0)])
	_add_rot_deg_track(a, p_sk_r + ":rotation", t, [Vector3(1.0, 0.0, 0.0), Vector3(0.5, 0.0, 0.0), Vector3(1.5, 0.0, 0.0), Vector3(3.0, 0.0, 0.0), Vector3(1.0, 0.0, 0.0)])

	return a


# ------------------------------------------------------------------------------
# ANIMATION 3: `run` — Chay thuong (7.6 m/s)
# ------------------------------------------------------------------------------
func _create_run_anim() -> Animation:
	return _build_run_cycle_anim(
		0.64,
		0.17,   # bounce_y
		11.0,   # pelvis_lean
		6.0,    # torso_lean
		36.0,   # thigh_fwd
		28.0,   # thigh_back
		58.0,   # knee_peak
		36.0,   # arm_fwd
		28.0,   # arm_back
		15.0    # coat_trail
	)


# ------------------------------------------------------------------------------
# ANIMATION 4: `sprint` — Chay nuoc rut (Shift / 15.0 m/s)
# ------------------------------------------------------------------------------
func _create_sprint_anim() -> Animation:
	return _build_run_cycle_anim(
		0.48,
		0.22,   # bounce_y
		15.0,   # pelvis_lean
		9.0,    # torso_lean
		44.0,   # thigh_fwd
		36.0,   # thigh_back
		70.0,   # knee_peak
		46.0,   # arm_fwd
		36.0,   # arm_back
		23.0    # coat_trail
	)


func _build_run_cycle_anim(
	cycle_len: float,
	bounce_y: float,
	pelvis_lean: float,
	torso_lean: float,
	thigh_fwd: float,
	thigh_back: float,
	knee_peak: float,
	arm_fwd: float,
	arm_back: float,
	coat_trail: float
) -> Animation:
	var a := Animation.new()
	a.length = cycle_len
	a.loop_mode = Animation.LOOP_LINEAR

	var p_rig := "RigRoot"
	var p_pelvis := "RigRoot/PelvisPivot"
	var p_torso := "RigRoot/PelvisPivot/UpperTorsoPivot"
	var p_chest := "RigRoot/PelvisPivot/UpperTorsoPivot/ChestBreathPivot"
	var p_coat := "RigRoot/PelvisPivot/UpperTorsoPivot/CoatPivot"
	var p_pl_l := "RigRoot/PelvisPivot/UpperTorsoPivot/PauldronPivot_L"
	var p_pl_r := "RigRoot/PelvisPivot/UpperTorsoPivot/PauldronPivot_R"
	var p_arm_l := "RigRoot/PelvisPivot/UpperTorsoPivot/ArmPivot_L"
	var p_arm_r := "RigRoot/PelvisPivot/UpperTorsoPivot/ArmPivot_R"
	var p_head := "RigRoot/PelvisPivot/UpperTorsoPivot/HeadPivot"
	var p_th_l := "RigRoot/PelvisPivot/ThighPivot_L"
	var p_th_r := "RigRoot/PelvisPivot/ThighPivot_R"
	var p_sh_l := "RigRoot/PelvisPivot/ThighPivot_L/ShinPivot_L"
	var p_sh_r := "RigRoot/PelvisPivot/ThighPivot_R/ShinPivot_R"
	var p_sk_l := "RigRoot/PelvisPivot/SkirtPivot_L"
	var p_sk_r := "RigRoot/PelvisPivot/SkirtPivot_R"

	var t: Array[float] = [0.0, cycle_len * 0.25, cycle_len * 0.50, cycle_len * 0.75, cycle_len]

	# Nhip nhun than khi chay (thap nhat luc dat chan 0/0.5, cao nhat giua khong 0.25/0.75)
	_add_vec3_track(a, p_rig + ":position", t, [
		Vector3(0.0, 0.00, 0.0),
		Vector3(0.0, bounce_y, 0.0),
		Vector3(0.0, 0.00, 0.0),
		Vector3(0.0, bounce_y, 0.0),
		Vector3(0.0, 0.00, 0.0),
	])
	_add_vec3_track(a, p_pelvis + ":position", t, [
		Vector3(0.0, 2.20, -0.05),
		Vector3(0.0, 2.22, -0.05),
		Vector3(0.0, 2.20, -0.05),
		Vector3(0.0, 2.22, -0.05),
		Vector3(0.0, 2.20, -0.05),
	])
	_add_rot_deg_track(a, p_pelvis + ":rotation", t, [
		Vector3(pelvis_lean, -7.5, 2.8),
		Vector3(pelvis_lean - 1.5, 0.0, 0.0),
		Vector3(pelvis_lean, 7.5, -2.8),
		Vector3(pelvis_lean - 1.5, 0.0, 0.0),
		Vector3(pelvis_lean, -7.5, 2.8),
	])
	_add_rot_deg_track(a, p_torso + ":rotation", t, [
		Vector3(torso_lean, 10.5, -2.0),
		Vector3(torso_lean - 1.5, 0.0, 0.0),
		Vector3(torso_lean, -10.5, 2.0),
		Vector3(torso_lean - 1.5, 0.0, 0.0),
		Vector3(torso_lean, 10.5, -2.0),
	])

	# Nguc tho gap nhe khi chay
	_add_vec3_track(a, p_chest + ":scale", t, [
		Vector3(1.000, 1.000, 1.000),
		Vector3(1.024, 1.016, 1.055),
		Vector3(1.000, 1.000, 1.000),
		Vector3(1.024, 1.016, 1.055),
		Vector3(1.000, 1.000, 1.000),
	])
	_add_vec3_track(a, p_chest + ":position", t, [
		Vector3(0.0, 0.28, -0.02),
		Vector3(0.0, 0.30, -0.014),
		Vector3(0.0, 0.28, -0.02),
		Vector3(0.0, 0.30, -0.014),
		Vector3(0.0, 0.28, -0.02),
	])

	# Ao choang bay phap phoi ra phia sau, khong bi chan xuyen qua
	_add_vec3_track(a, p_coat + ":scale", t, [Vector3.ONE, Vector3.ONE, Vector3.ONE, Vector3.ONE, Vector3.ONE])
	_add_rot_deg_track(a, p_coat + ":rotation", t, [
		Vector3(coat_trail, 0.0, 0.0),
		Vector3(coat_trail + 6.5, 0.0, 0.0),
		Vector3(coat_trail, 0.0, 0.0),
		Vector3(coat_trail + 6.5, 0.0, 0.0),
		Vector3(coat_trail, 0.0, 0.0),
	])

	# Chan Trai & Phai sai buoc + gap dau goi chuan giai phau (am = dua chan ra truoc, duong = gap goi ra sau)
	_add_rot_deg_track(a, p_th_l + ":rotation", t, [
		Vector3(-thigh_fwd, 0.0, 0.0),
		Vector3(-6.0, 0.0, 0.0),
		Vector3(thigh_back, 0.0, 0.0),
		Vector3(-12.0, 0.0, 0.0),
		Vector3(-thigh_fwd, 0.0, 0.0),
	])
	_add_rot_deg_track(a, p_sh_l + ":rotation", t, [
		Vector3(12.0, 0.0, 0.0),
		Vector3(20.0, 0.0, 0.0),
		Vector3(34.0, 0.0, 0.0),
		Vector3(knee_peak, 0.0, 0.0),
		Vector3(12.0, 0.0, 0.0),
	])

	_add_rot_deg_track(a, p_th_r + ":rotation", t, [
		Vector3(thigh_back, 0.0, 0.0),
		Vector3(-12.0, 0.0, 0.0),
		Vector3(-thigh_fwd, 0.0, 0.0),
		Vector3(-6.0, 0.0, 0.0),
		Vector3(thigh_back, 0.0, 0.0),
	])
	_add_rot_deg_track(a, p_sh_r + ":rotation", t, [
		Vector3(34.0, 0.0, 0.0),
		Vector3(knee_peak, 0.0, 0.0),
		Vector3(12.0, 0.0, 0.0),
		Vector3(20.0, 0.0, 0.0),
		Vector3(34.0, 0.0, 0.0),
	])

	# Vat vay trong tung nhe theo buoc chan
	_add_rot_deg_track(a, p_sk_l + ":rotation", t, [
		Vector3(-thigh_fwd * 0.65, 0.0, 0.0),
		Vector3(-4.0, 0.0, 0.0),
		Vector3(10.0, 0.0, 0.0),
		Vector3(-8.0, 0.0, 0.0),
		Vector3(-thigh_fwd * 0.65, 0.0, 0.0),
	])
	_add_rot_deg_track(a, p_sk_r + ":rotation", t, [
		Vector3(10.0, 0.0, 0.0),
		Vector3(-8.0, 0.0, 0.0),
		Vector3(-thigh_fwd * 0.65, 0.0, 0.0),
		Vector3(-4.0, 0.0, 0.0),
		Vector3(10.0, 0.0, 0.0),
	])

	# Tay Trai & Phai danh nguoc pha voi chan
	_add_vec3_track(a, p_arm_l + ":position", t, [Vector3(0.34, 0.66, -0.03), Vector3(0.34, 0.68, -0.03), Vector3(0.34, 0.66, -0.03), Vector3(0.34, 0.68, -0.03), Vector3(0.34, 0.66, -0.03)])
	_add_vec3_track(a, p_arm_r + ":position", t, [Vector3(-0.34, 0.66, -0.03), Vector3(-0.34, 0.68, -0.03), Vector3(-0.34, 0.66, -0.03), Vector3(-0.34, 0.68, -0.03), Vector3(-0.34, 0.66, -0.03)])
	_add_rot_deg_track(a, p_arm_l + ":rotation", t, [
		Vector3(arm_back, 0.0, 4.0),
		Vector3(-4.0, 0.0, 3.0),
		Vector3(-arm_fwd, 0.0, 4.0),
		Vector3(-4.0, 0.0, 3.0),
		Vector3(arm_back, 0.0, 4.0),
	])
	_add_rot_deg_track(a, p_arm_r + ":rotation", t, [
		Vector3(-arm_fwd, 0.0, -4.0),
		Vector3(-4.0, 0.0, -3.0),
		Vector3(arm_back, 0.0, -4.0),
		Vector3(-4.0, 0.0, -3.0),
		Vector3(-arm_fwd, 0.0, -4.0),
	])

	# Giap vai & choang vai dao dong nhe theo tay
	_add_vec3_track(a, p_pl_l + ":position", t, [Vector3(0.34, 0.66, -0.03), Vector3(0.34, 0.69, -0.03), Vector3(0.34, 0.66, -0.03), Vector3(0.34, 0.69, -0.03), Vector3(0.34, 0.66, -0.03)])
	_add_vec3_track(a, p_pl_r + ":position", t, [Vector3(-0.34, 0.66, -0.03), Vector3(-0.34, 0.69, -0.03), Vector3(-0.34, 0.66, -0.03), Vector3(-0.34, 0.69, -0.03), Vector3(-0.34, 0.66, -0.03)])
	_add_rot_deg_track(a, p_pl_l + ":rotation", t, [Vector3(6.0, 0.0, 2.0), Vector3(2.0, 0.0, 5.0), Vector3(-6.0, 0.0, 2.0), Vector3(2.0, 0.0, 5.0), Vector3(6.0, 0.0, 2.0)])
	_add_rot_deg_track(a, p_pl_r + ":rotation", t, [Vector3(-6.0, 0.0, -2.0), Vector3(2.0, 0.0, -5.0), Vector3(6.0, 0.0, -2.0), Vector3(2.0, 0.0, -5.0), Vector3(-6.0, 0.0, -2.0)])

	# Dau bu goc nghieng than de mat luon nhin thang ve phia truoc
	var head_comp: float = -(pelvis_lean + torso_lean) * 0.72
	_add_vec3_track(a, p_head + ":position", t, [Vector3(0.0, 0.80, 0.02), Vector3(0.0, 0.815, 0.02), Vector3(0.0, 0.80, 0.02), Vector3(0.0, 0.815, 0.02), Vector3(0.0, 0.80, 0.02)])
	_add_rot_deg_track(a, p_head + ":rotation", t, [
		Vector3(head_comp, -4.0, 0.0),
		Vector3(head_comp - 1.5, 0.0, 0.0),
		Vector3(head_comp, 4.0, 0.0),
		Vector3(head_comp - 1.5, 0.0, 0.0),
		Vector3(head_comp, -4.0, 0.0),
	])

	return a


# ------------------------------------------------------------------------------
# ANIMATION 5: `attack` — Vung tay niem phep / danh thuong
# ------------------------------------------------------------------------------
func _create_attack_anim() -> Animation:
	var a := Animation.new()
	a.length = 0.36
	a.loop_mode = Animation.LOOP_NONE

	var p_torso := "RigRoot/PelvisPivot/UpperTorsoPivot"
	var p_chest := "RigRoot/PelvisPivot/UpperTorsoPivot/ChestBreathPivot"
	var p_arm_l := "RigRoot/PelvisPivot/UpperTorsoPivot/ArmPivot_L"
	var p_arm_r := "RigRoot/PelvisPivot/UpperTorsoPivot/ArmPivot_R"
	var p_head := "RigRoot/PelvisPivot/UpperTorsoPivot/HeadPivot"

	var t: Array[float] = [0.0, 0.08, 0.17, 0.36]

	_add_rot_deg_track(a, p_torso + ":rotation", t, [
		Vector3(2.0, 0.0, 0.0),
		Vector3(-2.0, -14.0, 0.0),
		Vector3(8.0, 16.0, 0.0),
		Vector3(1.5, 0.0, 0.0),
	])
	_add_vec3_track(a, p_chest + ":scale", t, [
		Vector3(1.00, 1.00, 1.00),
		Vector3(1.03, 1.02, 1.07),
		Vector3(1.04, 1.02, 1.09),
		Vector3(1.00, 1.00, 1.00),
	])
	_add_rot_deg_track(a, p_arm_r + ":rotation", t, [
		Vector3(-12.0, 0.0, 0.0),
		Vector3(18.0, -10.0, -12.0),
		Vector3(-74.0, 14.0, -6.0),
		Vector3(-10.0, 0.0, 0.0),
	])
	_add_rot_deg_track(a, p_arm_l + ":rotation", t, [
		Vector3(-8.0, 0.0, 0.0),
		Vector3(-20.0, 0.0, 6.0),
		Vector3(18.0, 0.0, 10.0),
		Vector3(-8.0, 0.0, 0.0),
	])
	_add_rot_deg_track(a, p_head + ":rotation", t, [
		Vector3(0.0, 0.0, 0.0),
		Vector3(-2.0, 12.0, 0.0),
		Vector3(-4.0, -12.0, 0.0),
		Vector3(1.0, 0.0, 0.0),
	])
	return a


func _add_vec3_track(anim: Animation, path: String, times: Array[float], vals: Array[Vector3]) -> void:
	var idx := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(idx, NodePath(path))
	anim.track_set_interpolation_type(idx, Animation.INTERPOLATION_CUBIC)
	anim.track_set_interpolation_loop_wrap(idx, anim.loop_mode != Animation.LOOP_NONE)
	anim.value_track_set_update_mode(idx, Animation.UPDATE_CONTINUOUS)
	for i in range(min(times.size(), vals.size())):
		anim.track_insert_key(idx, times[i], vals[i])


func _add_rot_deg_track(anim: Animation, path: String, times: Array[float], deg_vals: Array[Vector3]) -> void:
	var idx := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(idx, NodePath(path))
	anim.track_set_interpolation_type(idx, Animation.INTERPOLATION_CUBIC)
	anim.track_set_interpolation_loop_wrap(idx, anim.loop_mode != Animation.LOOP_NONE)
	anim.value_track_set_update_mode(idx, Animation.UPDATE_CONTINUOUS)
	for i in range(min(times.size(), deg_vals.size())):
		var d: Vector3 = deg_vals[i]
		anim.track_insert_key(idx, times[i], Vector3(deg_to_rad(d.x), deg_to_rad(d.y), deg_to_rad(d.z)))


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
