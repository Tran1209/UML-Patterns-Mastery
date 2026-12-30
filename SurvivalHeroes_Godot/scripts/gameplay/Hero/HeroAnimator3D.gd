extends Node3D
class_name HeroAnimator3D

## Non-destructive Runtime Articulated Rig & Procedural Combat Animator for MaleRoverMage.tscn.
## Transforms the static T-pose .glb multi-mesh into a fully articulated Battle-Mage:
##   - Reparents Left/Right Legs & Boots into HipL/HipR pivots for real running/walking strides.
##   - Splits Rover_Bare_Hands into Left & Right hands and reparents Sleeves/Bracers/Pauldrons
##     into ShoulderL/ShoulderR pivots, bringing arms down from T-pose into a natural Mage stance!
##   - Reparents Head & Hood into NeckPivot, and Upper Body into SpinePivot.
##   - Equips an ornate 3D Glowing Arcane Archmage Staff in the right hand + spinning Spell Cast Circle!

var _rigged: bool = false
var _model: Node3D = null
var _spine_pivot: Node3D = null
var _neck_pivot: Node3D = null
var _hip_l: Node3D = null
var _hip_r: Node3D = null
var _shoulder_l: Node3D = null
var _shoulder_r: Node3D = null
var _staff_root: Node3D = null
var _staff_gem: MeshInstance3D = null
var _staff_gem_mat: StandardMaterial3D = null
var _cast_circle: MeshInstance3D = null
var _cast_circle_mat: StandardMaterial3D = null

var _stride_phase: float = 0.0
var _breath_phase: float = 0.0
var _move_blend: float = 0.0
var _sprint_blend: float = 0.0

var _cast_active: bool = false
var _cast_kind: String = "" # "lmb_1", "lmb_2", "lmb_3", "q", "e", "r"
var _cast_prog: float = 0.0
var _release_timer: float = 0.0
var _release_kind: String = ""
var _dash_active: bool = false


func setup_on_hero_visual(hero_visual: Node3D) -> void:
	if hero_visual == null:
		return
	hero_visual.add_child(self)
	if hero_visual.has_method("_initialize_visual"):
		hero_visual.call("_initialize_visual")
	_rig_now(hero_visual)


func _rig_now(hero_visual: Node3D) -> void:
	if _rigged or not is_instance_valid(hero_visual):
		return
	_model = hero_visual.get_node_or_null("Model") as Node3D
	if _model == null:
		return
	_rigged = true

	# Create articulated hierarchy inside _model (preserving MaleRoverVisual's normalization scale/offset!)
	_hip_l = Node3D.new(); _hip_l.name = "HipL"; _hip_l.position = Vector3(0.165, 2.22, -0.05)
	_model.add_child(_hip_l)
	_hip_r = Node3D.new(); _hip_r.name = "HipR"; _hip_r.position = Vector3(-0.165, 2.22, -0.05)
	_model.add_child(_hip_r)

	_spine_pivot = Node3D.new(); _spine_pivot.name = "SpinePivot"; _spine_pivot.position = Vector3(0.0, 2.48, -0.05)
	_model.add_child(_spine_pivot)

	_neck_pivot = Node3D.new(); _neck_pivot.name = "NeckPivot"; _neck_pivot.position = Vector3(0.0, 0.96, 0.01)
	_spine_pivot.add_child(_neck_pivot)

	_shoulder_l = Node3D.new(); _shoulder_l.name = "ShoulderL"; _shoulder_l.position = Vector3(0.28, 0.80, -0.02)
	_spine_pivot.add_child(_shoulder_l)
	_shoulder_r = Node3D.new(); _shoulder_r.name = "ShoulderR"; _shoulder_r.position = Vector3(-0.28, 0.80, -0.02)
	_spine_pivot.add_child(_shoulder_r)

	# Split combined Rover_Bare_Hands mesh cleanly into HandL (x >= 0) and HandR (x < 0)
	var bare_hands := _model.get_node_or_null("Rover_Bare_Hands") as MeshInstance3D
	if bare_hands != null and bare_hands.mesh != null:
		_split_hands_mesh(bare_hands)

	# Classify & reparent existing Model children while preserving exact transforms
	var children_copy: Array[Node] = _model.get_children().duplicate()
	for ch in children_copy:
		if ch in [_hip_l, _hip_r, _spine_pivot]:
			continue
		if not (ch is Node3D):
			continue
		var cname: String = String(ch.name)
		if cname.begins_with("Mage_Boot_") or cname.begins_with("Mage_Trousers_Leg_") or cname.begins_with("Mage_Inner_Skirt_"):
			if cname.ends_with("_Left"):
				ch.reparent(_hip_l, true)
			elif cname.ends_with("_Right"):
				ch.reparent(_hip_r, true)
		elif cname.begins_with("Mage_Bell_Sleeve_") or cname.begins_with("Mage_Wrist_Bracer_") or cname.begins_with("Mage_Pauldron_") or cname.begins_with("Mage_Shoulder_Cape_"):
			if cname.ends_with("_Left"):
				ch.reparent(_shoulder_l, true)
			elif cname.ends_with("_Right"):
				ch.reparent(_shoulder_r, true)
		elif cname == "Sketchfab_model" or cname == "Mage_Draped_Hood":
			ch.reparent(_neck_pivot, true)
		elif cname.begins_with("Mage_Chest_") or cname.begins_with("Mage_Chain_") or cname.begins_with("Mage_Clasp_") or cname.begins_with("Mage_Inner_Wrap_") or cname.begins_with("Mage_Lapel_") or cname == "Mage_Undershirt_Collar" or cname == "Mage_Outer_Coat":
			ch.reparent(_spine_pivot, true)

	_attach_archmage_staff()
	_build_ground_cast_circle(hero_visual)
	# Set natural relaxed Battle-Mage combat pose immediately (zero T-pose!)
	_apply_pose(0.016)


func _split_hands_mesh(src_mi: MeshInstance3D) -> void:
	var src_mesh: Mesh = src_mi.mesh
	var st_l := SurfaceTool.new()
	var st_r := SurfaceTool.new()
	st_l.begin(Mesh.PRIMITIVE_TRIANGLES)
	st_r.begin(Mesh.PRIMITIVE_TRIANGLES)
	var has_l: bool = false
	var has_r: bool = false
	var active_mat: Material = src_mi.get_active_material(0) if src_mesh.get_surface_count() > 0 else null

	for s in range(src_mesh.get_surface_count()):
		var arrays: Array = src_mesh.surface_get_arrays(s)
		if arrays.is_empty():
			continue
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] if arrays[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
		var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] if arrays[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()

		var tri_count: int = int(indices.size() / 3) if not indices.is_empty() else int(verts.size() / 3)
		for t in range(tri_count):
			var i0: int = indices[t * 3] if not indices.is_empty() else (t * 3)
			var i1: int = indices[t * 3 + 1] if not indices.is_empty() else (t * 3 + 1)
			var i2: int = indices[t * 3 + 2] if not indices.is_empty() else (t * 3 + 2)
			var cx: float = (verts[i0].x + verts[i1].x + verts[i2].x) / 3.0
			var target_st: SurfaceTool = st_l if cx >= 0.0 else st_r
			if cx >= 0.0:
				has_l = true
			else:
				has_r = true
			for vi in [i0, i1, i2]:
				if vi < norms.size():
					target_st.set_normal(norms[vi])
				if vi < uvs.size():
					target_st.set_uv(uvs[vi])
				target_st.add_vertex(verts[vi])

	if has_l:
		var ml := MeshInstance3D.new()
		ml.name = "Rover_Hand_Left"
		ml.mesh = st_l.commit()
		ml.transform = src_mi.transform
		if active_mat != null:
			ml.set_surface_override_material(0, active_mat)
		_model.add_child(ml)
		ml.reparent(_shoulder_l, true)
	if has_r:
		var mr := MeshInstance3D.new()
		mr.name = "Rover_Hand_Right"
		mr.mesh = st_r.commit()
		mr.transform = src_mi.transform
		if active_mat != null:
			mr.set_surface_override_material(0, active_mat)
		_model.add_child(mr)
		mr.reparent(_shoulder_r, true)
	src_mi.visible = false


func _attach_archmage_staff() -> void:
	# Position at right hand (-1.15, -0.78, 0.05 relative to ShoulderR in pre-scale Model units)
	_staff_root = Node3D.new()
	_staff_root.name = "ArchmageStaff"
	_staff_root.position = Vector3(-1.02, -0.74, 0.08)
	_staff_root.rotation_degrees = Vector3(68.0, 0.0, -48.0)
	_shoulder_r.add_child(_staff_root)

	var wood_m := StandardMaterial3D.new()
	wood_m.albedo_color = Color(0.22, 0.16, 0.28)
	wood_m.roughness = 0.45
	wood_m.metallic = 0.45

	var gold_m := StandardMaterial3D.new()
	gold_m.albedo_color = Color(0.96, 0.78, 0.26)
	gold_m.roughness = 0.25
	gold_m.metallic = 0.88

	_staff_gem_mat = StandardMaterial3D.new()
	_staff_gem_mat.albedo_color = Color(0.25, 0.92, 1.0)
	_staff_gem_mat.emission_enabled = true
	_staff_gem_mat.emission = Color(0.20, 0.88, 1.0)
	_staff_gem_mat.emission_energy_multiplier = 2.8

	var shaft := MeshInstance3D.new()
	var scm := CylinderMesh.new(); scm.top_radius = 0.048; scm.bottom_radius = 0.038; scm.height = 3.45
	shaft.mesh = scm; shaft.material_override = wood_m; shaft.position = Vector3(0, 0.42, 0)
	shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_staff_root.add_child(shaft)

	var ring := MeshInstance3D.new()
	var rtm := TorusMesh.new(); rtm.inner_radius = 0.22; rtm.outer_radius = 0.28
	ring.mesh = rtm; ring.material_override = gold_m; ring.position = Vector3(0, 2.34, 0)
	ring.rotation_degrees = Vector3(90, 0, 0)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_staff_root.add_child(ring)

	_staff_gem = MeshInstance3D.new()
	var gpm := PrismMesh.new(); gpm.size = Vector3(0.28, 0.46, 0.28)
	_staff_gem.mesh = gpm; _staff_gem.material_override = _staff_gem_mat; _staff_gem.position = Vector3(0, 2.34, 0)
	_staff_gem.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_staff_root.add_child(_staff_gem)


func _build_ground_cast_circle(hero_visual: Node3D) -> void:
	_cast_circle = MeshInstance3D.new()
	_cast_circle.name = "HeroSpellCastCircle"
	var tm := TorusMesh.new()
	tm.inner_radius = 1.18
	tm.outer_radius = 1.34
	tm.rings = 32
	tm.ring_segments = 6
	_cast_circle.mesh = tm
	_cast_circle_mat = StandardMaterial3D.new()
	_cast_circle_mat.albedo_color = Color(0.28, 0.94, 1.0, 0.85)
	_cast_circle_mat.emission_enabled = true
	_cast_circle_mat.emission = Color(0.28, 0.94, 1.0)
	_cast_circle_mat.emission_energy_multiplier = 3.0
	_cast_circle_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_cast_circle_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_cast_circle.material_override = _cast_circle_mat
	_cast_circle.position = Vector3(0.0, 0.09, 0.0)
	_cast_circle.visible = false
	_cast_circle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hero_visual.add_child(_cast_circle)


func notify_cast_state(active: bool, kind: String, progress: float, spell_col: Color) -> void:
	_cast_active = active
	_cast_kind = kind
	_cast_prog = progress
	if _cast_circle != null:
		_cast_circle.visible = active
		if active and _cast_circle_mat != null:
			_cast_circle_mat.albedo_color = Color(spell_col.r, spell_col.g, spell_col.b, 0.85)
			_cast_circle_mat.emission = spell_col
			var sc: float = lerpf(0.65, 1.25, progress)
			_cast_circle.scale = Vector3(sc, 1.0, sc)
	if _staff_gem_mat != null and active:
		_staff_gem_mat.albedo_color = spell_col
		_staff_gem_mat.emission = spell_col
		_staff_gem_mat.emission_energy_multiplier = 4.2


func trigger_release_motion(kind: String, spell_col: Color) -> void:
	_release_kind = kind
	_release_timer = 0.34 if kind in ["q", "e", "r", "lmb_3"] else 0.24
	if _staff_gem_mat != null:
		_staff_gem_mat.albedo_color = spell_col
		_staff_gem_mat.emission = spell_col
		_staff_gem_mat.emission_energy_multiplier = 3.6


func update_locomotion(delta: float, flat_speed: float, is_sprinting: bool, is_dashing: bool) -> void:
	_dash_active = is_dashing
	var move_target: float = clampf(flat_speed / 7.6, 0.0, 1.35)
	_move_blend = lerpf(_move_blend, move_target, clampf(delta * 12.0, 0.0, 1.0))
	_sprint_blend = lerpf(_sprint_blend, 1.0 if (is_sprinting and flat_speed > 8.5) else 0.0, clampf(delta * 10.0, 0.0, 1.0))

	if flat_speed > 0.25:
		_stride_phase += delta * lerpf(10.5, 15.5, _sprint_blend)
	_breath_phase += delta * 2.6
	if _release_timer > 0.0:
		_release_timer = maxf(0.0, _release_timer - delta)
		if _release_timer <= 0.0 and _staff_gem_mat != null and not _cast_active:
			_staff_gem_mat.albedo_color = Color(0.25, 0.92, 1.0)
			_staff_gem_mat.emission = Color(0.20, 0.88, 1.0)
			_staff_gem_mat.emission_energy_multiplier = 2.6
	if _cast_circle != null and _cast_circle.visible:
		_cast_circle.rotation.y += delta * 4.5
	if _staff_gem != null:
		_staff_gem.rotation.y += delta * 2.4

	if _rigged:
		_apply_pose(delta)


func _apply_pose(delta: float) -> void:
	var s_wave: float = sin(_stride_phase)
	var leg_amp: float = lerpf(32.0, 46.0, _sprint_blend) * clampf(_move_blend, 0.0, 1.0)
	if _dash_active:
		leg_amp = 0.0

	# 1. Articulated Leg Strides
	var target_leg_l: float = -26.0 if _dash_active else (s_wave * leg_amp)
	var target_leg_r: float = 22.0 if _dash_active else (-s_wave * leg_amp)
	_hip_l.rotation_degrees.x = lerpf(_hip_l.rotation_degrees.x, target_leg_l, clampf(delta * 18.0, 0.0, 1.0))
	_hip_r.rotation_degrees.x = lerpf(_hip_r.rotation_degrees.x, target_leg_r, clampf(delta * 18.0, 0.0, 1.0))

	# 2. Natural Battle-Mage Arm Pose (Down from T-pose! Left = -48 deg Z, Right = +46 deg Z)
	var sh_l_x: float = -s_wave * 24.0 * clampf(_move_blend, 0.0, 1.0) - 10.0
	var sh_l_y: float = 12.0
	var sh_l_z: float = -50.0 + sin(_breath_phase) * 2.0

	var sh_r_x: float = s_wave * 20.0 * clampf(_move_blend, 0.0, 1.0) - 22.0
	var sh_r_y: float = -14.0
	var sh_r_z: float = 46.0 - sin(_breath_phase) * 2.0

	var sp_x: float = lerpf(4.0, 14.0, _sprint_blend) * clampf(_move_blend, 0.0, 1.0) + sin(_breath_phase) * 1.8
	var sp_y: float = s_wave * 7.0 * clampf(_move_blend, 0.0, 1.0)
	var sp_z: float = -s_wave * 3.5 * clampf(_move_blend, 0.0, 1.0)

	if _dash_active:
		sp_x = 24.0
		sh_l_x = 34.0; sh_l_z = -38.0
		sh_r_x = 28.0; sh_r_z = 38.0

	# 3. Expressive Spell Windup & Release Choreography
	if _cast_active:
		if _cast_kind == "q":
			# Draw staff back gathering blazing fireball
			sp_y = -28.0 * _cast_prog
			sp_x = -8.0 * _cast_prog
			sh_r_x = lerpf(sh_r_x, -68.0, _cast_prog)
			sh_r_z = lerpf(sh_r_z, 18.0, _cast_prog)
			sh_l_x = lerpf(sh_l_x, -42.0, _cast_prog)
		elif _cast_kind == "e":
			# Raise staff high with both arms before slamming ice nova
			sp_x = -14.0 * _cast_prog
			sh_r_x = lerpf(sh_r_x, -108.0, _cast_prog)
			sh_r_z = lerpf(sh_r_z, 22.0, _cast_prog)
			sh_l_x = lerpf(sh_l_x, -92.0, _cast_prog)
			sh_l_z = lerpf(sh_l_z, -24.0, _cast_prog)
		elif _cast_kind == "r":
			# Grand Skyward Meteor Channel!
			sp_x = -18.0 * _cast_prog
			sh_r_x = lerpf(sh_r_x, -118.0, _cast_prog)
			sh_r_z = lerpf(sh_r_z, 10.0, _cast_prog)
			sh_l_x = lerpf(sh_l_x, -114.0, _cast_prog)
			sh_l_z = lerpf(sh_l_z, -10.0, _cast_prog)
	elif _release_timer > 0.0:
		var rt: float = sin((_release_timer / 0.30) * PI)
		if _release_kind == "lmb_1":
			sp_y += 24.0 * rt
			sh_l_x = lerpf(sh_l_x, -76.0, rt)
			sh_l_z = lerpf(sh_l_z, -24.0, rt)
		elif _release_kind == "lmb_2":
			sp_y -= 26.0 * rt
			sh_r_x = lerpf(sh_r_x, -78.0, rt)
			sh_r_y = lerpf(sh_r_y, 28.0, rt)
		else:
			# Q / E / R / LMB_3 explosive release slam forward!
			sp_x += 18.0 * rt
			sh_r_x = lerpf(sh_r_x, -82.0, rt)
			sh_l_x = lerpf(sh_l_x, -72.0, rt)

	_spine_pivot.rotation_degrees = _spine_pivot.rotation_degrees.lerp(Vector3(sp_x, sp_y, sp_z), clampf(delta * 16.0, 0.0, 1.0))
	_shoulder_l.rotation_degrees = _shoulder_l.rotation_degrees.lerp(Vector3(sh_l_x, sh_l_y, sh_l_z), clampf(delta * 18.0, 0.0, 1.0))
	_shoulder_r.rotation_degrees = _shoulder_r.rotation_degrees.lerp(Vector3(sh_r_x, sh_r_y, sh_r_z), clampf(delta * 18.0, 0.0, 1.0))

	if _neck_pivot != null:
		var head_pitch: float = -sp_x * 0.45
		_neck_pivot.rotation_degrees = _neck_pivot.rotation_degrees.lerp(Vector3(head_pitch, -sp_y * 0.35, 0.0), clampf(delta * 12.0, 0.0, 1.0))
