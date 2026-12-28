extends RefCounted
class_name MonsterVisualBuilder

## Builds 24 distinct, stylized 3D procedural creature rigs matching the 6 concept art sheets
## in docs/concept_art_quai_boss/. Each rig returns a Dictionary:
##   { "root": Node3D, "weapon_pivot": Node3D, "halo_node": Node3D, "wing_l": Node3D,
##     "wing_r": Node3D, "hover": bool, "materials": Array[StandardMaterial3D] }

static func _mat(col: Color, rough: float = 0.72, metal: float = 0.08, em: Color = Color(0, 0, 0), em_e: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if em_e > 0.01:
		m.emission_enabled = true
		m.emission = em
		m.emission_energy_multiplier = em_e
	return m


static func _add_box(parent: Node3D, sz: Vector3, pos: Vector3, mat: StandardMaterial3D, rot_deg: Vector3 = Vector3.ZERO, mats: Array[StandardMaterial3D] = []) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	if not mats.has(mat):
		mats.append(mat)
	return mi


static func _add_sphere(parent: Node3D, rad: float, pos: Vector3, mat: StandardMaterial3D, scale_v: Vector3 = Vector3.ONE, mats: Array[StandardMaterial3D] = []) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = rad
	sm.height = rad * 2.0
	sm.radial_segments = 12
	sm.rings = 6
	mi.mesh = sm
	mi.material_override = mat
	mi.position = pos
	mi.scale = scale_v
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	if not mats.has(mat):
		mats.append(mat)
	return mi


static func _add_cyl(parent: Node3D, r_top: float, r_bot: float, h: float, pos: Vector3, mat: StandardMaterial3D, rot_deg: Vector3 = Vector3.ZERO, mats: Array[StandardMaterial3D] = []) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.radial_segments = 10
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	if not mats.has(mat):
		mats.append(mat)
	return mi


static func _add_cap(parent: Node3D, rad: float, h: float, pos: Vector3, mat: StandardMaterial3D, rot_deg: Vector3 = Vector3.ZERO, mats: Array[StandardMaterial3D] = []) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = rad
	cm.height = h
	cm.radial_segments = 10
	cm.rings = 4
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	if not mats.has(mat):
		mats.append(mat)
	return mi


static func _add_torus(parent: Node3D, inner_r: float, outer_r: float, pos: Vector3, mat: StandardMaterial3D, rot_deg: Vector3 = Vector3.ZERO, mats: Array[StandardMaterial3D] = []) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = inner_r
	tm.outer_radius = outer_r
	tm.rings = 16
	tm.ring_segments = 8
	mi.mesh = tm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	if not mats.has(mat):
		mats.append(mat)
	return mi


static func _add_eyes(parent: Node3D, y: float, z: float, sep: float, rad: float, eye_col: Color, mats: Array[StandardMaterial3D]) -> void:
	var em := _mat(eye_col, 0.2, 0.0, eye_col, 2.8)
	_add_sphere(parent, rad, Vector3(-sep, y, z), em, Vector3.ONE, mats)
	_add_sphere(parent, rad, Vector3(sep, y, z), em, Vector3.ONE, mats)


static func _add_boss_ring(root: Node3D, radius: float, col: Color) -> MeshInstance3D:
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = radius - 0.14
	tm.outer_radius = radius
	tm.rings = 28
	tm.ring_segments = 6
	ring.mesh = tm
	var rm := StandardMaterial3D.new()
	rm.albedo_color = Color(col.r, col.g, col.b, 0.85)
	rm.emission_enabled = true
	rm.emission = col
	rm.emission_energy_multiplier = 1.9
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = rm
	ring.position = Vector3(0.0, 0.08, 0.0)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(ring)
	return ring


static func build_visual(archetype: String, scale_val: float, is_boss: bool, theme_color: Color) -> Dictionary:
	var root := Node3D.new()
	root.name = "VisualRoot"
	var body := Node3D.new()
	body.name = "Body"
	body.scale = Vector3.ONE * scale_val
	root.add_child(body)

	var weapon_pivot := Node3D.new()
	weapon_pivot.name = "WeaponPivot"
	body.add_child(weapon_pivot)

	var mats: Array[StandardMaterial3D] = []
	var res: Dictionary = {
		"root": root,
		"body": body,
		"weapon_pivot": weapon_pivot,
		"halo_node": null,
		"wing_l": null,
		"wing_r": null,
		"hover": false,
		"materials": mats,
	}

	if is_boss:
		_add_boss_ring(root, 1.35 * scale_val, theme_color)

	match archetype:
		# ==================== ZONE 2 (TIER 1 - CENTRAL CITADEL) ====================
		"rogue_ash":
			var cloak := _mat(Color(0.24, 0.25, 0.27), 0.86)
			var leather := _mat(Color(0.36, 0.26, 0.18), 0.78)
			var steel := _mat(Color(0.75, 0.78, 0.82), 0.30, 0.85)
			var skin := _mat(Color(0.76, 0.62, 0.50), 0.75)
			_add_cyl(body, 0.11, 0.10, 0.65, Vector3(-0.14, 0.35, 0), cloak, Vector3.ZERO, mats)
			_add_cyl(body, 0.11, 0.10, 0.65, Vector3(0.14, 0.35, 0), cloak, Vector3.ZERO, mats)
			_add_cap(body, 0.28, 0.82, Vector3(0, 0.96, 0.05), cloak, Vector3(12, 0, 0), mats)
			_add_box(body, Vector3(0.42, 0.12, 0.32), Vector3(0, 0.74, 0.04), leather, Vector3.ZERO, mats)
			_add_sphere(body, 0.22, Vector3(0, 1.46, 0.10), skin, Vector3.ONE, mats)
			_add_cyl(body, 0.05, 0.28, 0.34, Vector3(0, 1.56, 0.02), cloak, Vector3(-16, 0, 0), mats) # Hood
			_add_eyes(body, 1.47, 0.28, 0.07, 0.032, Color(0.95, 0.88, 0.60), mats)
			weapon_pivot.position = Vector3(0.36, 0.96, 0.18)
			_add_box(weapon_pivot, Vector3(0.06, 0.08, 0.62), Vector3(0, 0, 0.26), steel, Vector3.ZERO, mats) # Dagger R
			_add_box(body, Vector3(0.06, 0.08, 0.56), Vector3(-0.36, 0.94, 0.34), steel, Vector3(0, 15, 0), mats) # Dagger L

		"sentinel_ash":
			var armor := _mat(Color(0.55, 0.56, 0.54), 0.42, 0.72)
			var bronze := _mat(Color(0.68, 0.54, 0.30), 0.38, 0.78)
			var surcoat := _mat(Color(0.24, 0.28, 0.38), 0.85)
			var blade := _mat(Color(0.80, 0.82, 0.85), 0.25, 0.88)
			_add_cyl(body, 0.13, 0.11, 0.72, Vector3(-0.16, 0.36, 0), armor, Vector3.ZERO, mats)
			_add_cyl(body, 0.13, 0.11, 0.72, Vector3(0.16, 0.36, 0), armor, Vector3.ZERO, mats)
			_add_box(body, Vector3(0.62, 0.72, 0.38), Vector3(0, 1.04, 0), armor, Vector3.ZERO, mats)
			_add_box(body, Vector3(0.42, 0.48, 0.40), Vector3(0, 0.66, 0), surcoat, Vector3.ZERO, mats)
			_add_sphere(body, 0.18, Vector3(-0.40, 1.32, 0), armor, Vector3.ONE, mats)
			_add_sphere(body, 0.18, Vector3(0.40, 1.32, 0), armor, Vector3.ONE, mats)
			_add_cap(body, 0.22, 0.48, Vector3(0, 1.62, 0), armor, Vector3.ZERO, mats) # Knight Helm
			_add_box(body, Vector3(0.08, 0.24, 0.30), Vector3(0, 1.80, 0), bronze, Vector3.ZERO, mats)
			_add_eyes(body, 1.63, 0.19, 0.065, 0.028, Color(0.85, 0.92, 1.0), mats)
			# Tower Shield on Left
			_add_box(body, Vector3(0.12, 1.15, 0.62), Vector3(-0.48, 0.88, 0.24), armor, Vector3(0, 18, 0), mats)
			_add_box(body, Vector3(0.14, 0.96, 0.48), Vector3(-0.49, 0.88, 0.24), bronze, Vector3(0, 18, 0), mats)
			# Broadsword on Right
			weapon_pivot.position = Vector3(0.44, 1.04, 0.12)
			_add_box(weapon_pivot, Vector3(0.08, 1.15, 0.14), Vector3(0, 0.45, 0.22), blade, Vector3(26, 0, 0), mats)
			_add_box(weapon_pivot, Vector3(0.32, 0.08, 0.12), Vector3(0, -0.02, 0.02), bronze, Vector3.ZERO, mats)

		"furnace_brute":
			var iron := _mat(Color(0.28, 0.29, 0.32), 0.48, 0.78)
			var ember := _mat(Color(1.0, 0.44, 0.06), 0.25, 0.1, Color(1.0, 0.40, 0.05), 3.2)
			var wood := _mat(Color(0.34, 0.22, 0.14), 0.85)
			_add_cyl(body, 0.20, 0.18, 0.65, Vector3(-0.24, 0.34, 0), iron, Vector3.ZERO, mats)
			_add_cyl(body, 0.20, 0.18, 0.65, Vector3(0.24, 0.34, 0), iron, Vector3.ZERO, mats)
			_add_box(body, Vector3(0.95, 0.88, 0.68), Vector3(0, 1.06, 0), iron, Vector3.ZERO, mats)
			_add_box(body, Vector3(0.56, 0.36, 0.08), Vector3(0, 1.00, 0.33), ember, Vector3.ZERO, mats) # Furnace Grate
			_add_sphere(body, 0.32, Vector3(-0.62, 1.38, 0), iron, Vector3.ONE, mats)
			_add_sphere(body, 0.32, Vector3(0.62, 1.38, 0), iron, Vector3.ONE, mats)
			# Twin exhaust pipes on back
			_add_cyl(body, 0.08, 0.09, 0.55, Vector3(-0.22, 1.70, -0.22), iron, Vector3(-12, 0, 0), mats)
			_add_cyl(body, 0.08, 0.09, 0.55, Vector3(0.22, 1.70, -0.22), iron, Vector3(-12, 0, 0), mats)
			_add_cap(body, 0.25, 0.46, Vector3(0, 1.62, 0.06), iron, Vector3.ZERO, mats)
			_add_eyes(body, 1.64, 0.27, 0.075, 0.034, Color(1.0, 0.46, 0.08), mats)
			# Glowing Forge Hammer
			weapon_pivot.position = Vector3(0.62, 1.02, 0.15)
			_add_cyl(weapon_pivot, 0.05, 0.05, 1.45, Vector3(0, 0.35, 0.25), wood, Vector3(28, 0, 0), mats)
			_add_box(weapon_pivot, Vector3(0.38, 0.44, 0.62), Vector3(0, 0.92, 0.56), iron, Vector3(28, 0, 0), mats)
			_add_box(weapon_pivot, Vector3(0.40, 0.20, 0.64), Vector3(0, 0.92, 0.56), ember, Vector3(28, 0, 0), mats)

		"boss_ashlord":
			var dark_bronze := _mat(Color(0.48, 0.40, 0.26), 0.34, 0.84)
			var obsidian := _mat(Color(0.20, 0.20, 0.23), 0.45, 0.72)
			var cape := _mat(Color(0.48, 0.14, 0.14), 0.85)
			var ember := _mat(Color(1.0, 0.42, 0.08), 0.2, 0.0, Color(1.0, 0.38, 0.05), 3.4)
			_add_cyl(body, 0.17, 0.14, 0.90, Vector3(-0.22, 0.45, 0), obsidian, Vector3.ZERO, mats)
			_add_cyl(body, 0.17, 0.14, 0.90, Vector3(0.22, 0.45, 0), obsidian, Vector3.ZERO, mats)
			_add_box(body, Vector3(0.86, 0.95, 0.52), Vector3(0, 1.32, 0), dark_bronze, Vector3.ZERO, mats)
			_add_box(body, Vector3(0.92, 1.40, 0.08), Vector3(0, 1.02, -0.34), cape, Vector3(12, 0, 0), mats) # Cape
			_add_sphere(body, 0.30, Vector3(-0.56, 1.66, 0), dark_bronze, Vector3(1.1, 0.9, 1.0), mats)
			_add_sphere(body, 0.30, Vector3(0.56, 1.66, 0), dark_bronze, Vector3(1.1, 0.9, 1.0), mats)
			_add_cap(body, 0.24, 0.52, Vector3(0, 1.98, 0), obsidian, Vector3.ZERO, mats)
			# Crown spikes
			for i in range(5):
				var ang: float = (float(i) / 5.0) * TAU
				_add_cyl(body, 0.01, 0.06, 0.32, Vector3(cos(ang) * 0.18, 2.26, sin(ang) * 0.18), dark_bronze, Vector3.ZERO, mats)
			_add_eyes(body, 1.98, 0.21, 0.07, 0.036, Color(1.0, 0.45, 0.08), mats)
			# Colossal Smoldering Halberd
			weapon_pivot.position = Vector3(0.58, 1.25, 0.18)
			_add_cyl(weapon_pivot, 0.045, 0.045, 2.55, Vector3(0, 0.55, 0.12), obsidian, Vector3(12, 0, 0), mats)
			_add_box(weapon_pivot, Vector3(0.10, 0.65, 0.46), Vector3(0, 1.62, 0.36), dark_bronze, Vector3(12, 0, 0), mats)
			_add_box(weapon_pivot, Vector3(0.12, 0.56, 0.16), Vector3(0, 1.62, 0.52), ember, Vector3(12, 0, 0), mats)

		# ==================== ZONE 0 (TIER 2 - NW EXILE & PRISON) ====================
		"prison_exile":
			var rags := _mat(Color(0.32, 0.40, 0.34), 0.90)
			var skin := _mat(Color(0.62, 0.64, 0.58), 0.78)
			var rust := _mat(Color(0.38, 0.30, 0.24), 0.62, 0.68)
			_add_cyl(body, 0.09, 0.08, 0.62, Vector3(-0.14, 0.32, 0), skin, Vector3.ZERO, mats)
			_add_cyl(body, 0.09, 0.08, 0.62, Vector3(0.14, 0.32, 0), skin, Vector3.ZERO, mats)
			_add_cap(body, 0.26, 0.78, Vector3(0, 0.92, 0.08), rags, Vector3(18, 0, 0), mats)
			_add_sphere(body, 0.20, Vector3(0, 1.38, 0.16), skin, Vector3.ONE, mats)
			_add_torus(body, 0.16, 0.22, Vector3(0, 1.24, 0.12), rust, Vector3(12, 0, 0), mats) # Iron Neck Collar
			_add_eyes(body, 1.40, 0.34, 0.065, 0.032, Color(0.82, 0.98, 0.92), mats)
			weapon_pivot.position = Vector3(0.32, 0.85, 0.22)
			_add_cyl(weapon_pivot, 0.04, 0.04, 0.85, Vector3(0, -0.25, 0.18), rust, Vector3(38, 0, 0), mats) # Trailing Chain

		"prison_hound":
			var fur := _mat(Color(0.20, 0.23, 0.20), 0.88)
			var moss := _mat(Color(0.28, 0.42, 0.24), 0.90)
			var collar := _mat(Color(0.42, 0.32, 0.24), 0.55, 0.75)
			# Quadruped hound body
			_add_cap(body, 0.28, 1.05, Vector3(0, 0.62, 0), fur, Vector3(90, 0, 0), mats)
			_add_box(body, Vector3(0.34, 0.16, 0.55), Vector3(0, 0.84, -0.05), moss, Vector3.ZERO, mats) # Mossy mane
			for lx in [-0.20, 0.20]:
				for lz in [-0.36, 0.34]:
					_add_cyl(body, 0.07, 0.05, 0.58, Vector3(lx, 0.30, lz), fur, Vector3.ZERO, mats)
			_add_torus(body, 0.18, 0.25, Vector3(0, 0.72, 0.46), collar, Vector3(90, 0, 0), mats) # Spiked Collar
			_add_sphere(body, 0.23, Vector3(0, 0.76, 0.64), fur, Vector3(0.9, 0.85, 1.2), mats)
			_add_eyes(body, 0.82, 0.84, 0.08, 0.034, Color(0.95, 0.92, 0.40), mats)
			weapon_pivot.position = Vector3(0, 0.72, 0.68)

		"prison_jailer":
			var moss_iron := _mat(Color(0.34, 0.42, 0.33), 0.55, 0.65)
			var rust := _mat(Color(0.36, 0.28, 0.22), 0.58, 0.70)
			var lantern_glow := _mat(Color(0.55, 0.96, 0.75), 0.15, 0.0, Color(0.45, 0.95, 0.72), 3.0)
			_add_cyl(body, 0.15, 0.13, 0.74, Vector3(-0.18, 0.37, 0), moss_iron, Vector3.ZERO, mats)
			_add_cyl(body, 0.15, 0.13, 0.74, Vector3(0.18, 0.37, 0), moss_iron, Vector3.ZERO, mats)
			_add_box(body, Vector3(0.72, 0.80, 0.44), Vector3(0, 1.10, 0), moss_iron, Vector3.ZERO, mats)
			_add_sphere(body, 0.22, Vector3(-0.46, 1.40, 0), moss_iron, Vector3.ONE, mats)
			_add_sphere(body, 0.22, Vector3(0.46, 1.40, 0), moss_iron, Vector3.ONE, mats)
			_add_cap(body, 0.22, 0.48, Vector3(0, 1.68, 0), moss_iron, Vector3.ZERO, mats)
			_add_eyes(body, 1.69, 0.20, 0.065, 0.030, Color(0.55, 1.0, 0.78), mats)
			# Glowing Lantern in Left Hand
			_add_box(body, Vector3(0.20, 0.30, 0.20), Vector3(-0.52, 0.82, 0.26), lantern_glow, Vector3.ZERO, mats)
			# Hooked Halberd in Right Hand
			weapon_pivot.position = Vector3(0.48, 1.08, 0.14)
			_add_cyl(weapon_pivot, 0.04, 0.04, 1.85, Vector3(0, 0.38, 0.14), rust, Vector3(16, 0, 0), mats)
			_add_box(weapon_pivot, Vector3(0.08, 0.44, 0.36), Vector3(0, 1.18, 0.32), moss_iron, Vector3(16, 0, 0), mats)

		"boss_warden":
			var plate := _mat(Color(0.26, 0.27, 0.28), 0.45, 0.80)
			var rust := _mat(Color(0.44, 0.30, 0.20), 0.55, 0.75)
			var soul_glow := _mat(Color(0.50, 0.95, 0.82), 0.2, 0.0, Color(0.42, 0.95, 0.80), 2.8)
			_add_cyl(body, 0.21, 0.19, 0.86, Vector3(-0.26, 0.43, 0), plate, Vector3.ZERO, mats)
			_add_cyl(body, 0.21, 0.19, 0.86, Vector3(0.26, 0.43, 0), plate, Vector3.ZERO, mats)
			_add_box(body, Vector3(1.06, 1.02, 0.66), Vector3(0, 1.34, 0), plate, Vector3.ZERO, mats)
			_add_sphere(body, 0.36, Vector3(-0.68, 1.72, 0), plate, Vector3.ONE, mats)
			_add_sphere(body, 0.36, Vector3(0.68, 1.72, 0), plate, Vector3.ONE, mats)
			_add_cap(body, 0.28, 0.56, Vector3(0, 2.02, 0.04), plate, Vector3.ZERO, mats)
			_add_eyes(body, 2.04, 0.28, 0.08, 0.036, Color(0.62, 1.0, 0.88), mats)
			# Hanging Gibbet Soul-Cage Mounted Behind Back
			_add_cyl(body, 0.05, 0.05, 1.05, Vector3(-0.22, 2.28, -0.34), rust, Vector3.ZERO, mats)
			_add_cyl(body, 0.26, 0.26, 0.58, Vector3(-0.22, 2.48, -0.44), soul_glow, Vector3.ZERO, mats)
			_add_torus(body, 0.26, 0.30, Vector3(-0.22, 2.24, -0.44), rust, Vector3.ZERO, mats)
			_add_torus(body, 0.26, 0.30, Vector3(-0.22, 2.72, -0.44), rust, Vector3.ZERO, mats)
			# Colossal Spiked Chain-Flail Mace
			weapon_pivot.position = Vector3(0.70, 1.24, 0.20)
			_add_cyl(weapon_pivot, 0.05, 0.05, 1.05, Vector3(0, -0.15, 0.25), rust, Vector3(45, 0, 0), mats)
			_add_sphere(weapon_pivot, 0.36, Vector3(0, -0.62, 0.72), plate, Vector3.ONE, mats)

		# ==================== ZONE 4 (TIER 3 - SW GOLD TOWN & MINES) ====================
		"mine_goblin":
			var g_skin := _mat(Color(0.36, 0.58, 0.24), 0.78)
			var gold := _mat(Color(1.0, 0.82, 0.18), 0.22, 0.88, Color(0.95, 0.72, 0.10), 0.9)
			var helm := _mat(Color(0.66, 0.50, 0.24), 0.40, 0.75)
			var dyn := _mat(Color(0.88, 0.16, 0.14), 0.65)
			var flame := _mat(Color(1.0, 0.86, 0.28), 0.1, 0.0, Color(1.0, 0.75, 0.15), 3.4)
			_add_cyl(body, 0.09, 0.08, 0.45, Vector3(-0.13, 0.22, 0), g_skin, Vector3.ZERO, mats)
			_add_cyl(body, 0.09, 0.08, 0.45, Vector3(0.13, 0.22, 0), g_skin, Vector3.ZERO, mats)
			_add_cap(body, 0.26, 0.62, Vector3(0, 0.72, 0), _mat(Color(0.38, 0.28, 0.18), 0.85), Vector3.ZERO, mats)
			_add_box(body, Vector3(0.42, 0.44, 0.28), Vector3(0, 0.82, -0.28), gold, Vector3.ZERO, mats) # Gold Nugget Pack
			_add_sphere(body, 0.23, Vector3(0, 1.18, 0.04), g_skin, Vector3.ONE, mats)
			_add_sphere(body, 0.25, Vector3(0, 1.32, 0.02), helm, Vector3(1.1, 0.55, 1.1), mats) # Mining Helmet
			_add_cyl(body, 0.04, 0.04, 0.16, Vector3(0, 1.50, 0.04), flame, Vector3.ZERO, mats) # Candle
			_add_eyes(body, 1.18, 0.24, 0.075, 0.035, Color(1.0, 0.92, 0.25), mats)
			# Pickaxe + Dynamite
			weapon_pivot.position = Vector3(0.34, 0.78, 0.16)
			_add_cyl(weapon_pivot, 0.04, 0.04, 0.92, Vector3(0, 0.18, 0.14), _mat(Color(0.40, 0.26, 0.14)), Vector3(25, 0, 0), mats)
			_add_box(weapon_pivot, Vector3(0.55, 0.10, 0.10), Vector3(0, 0.56, 0.30), _mat(Color(0.68, 0.72, 0.76), 0.3, 0.85), Vector3.ZERO, mats)
			_add_cyl(body, 0.09, 0.09, 0.32, Vector3(-0.32, 0.76, 0.26), dyn, Vector3(30, 0, 0), mats)

		"mine_scorpion":
			var stone := _mat(Color(0.30, 0.28, 0.26), 0.70, 0.25)
			var gold_cry := _mat(Color(1.0, 0.80, 0.16), 0.20, 0.82, Color(0.95, 0.72, 0.10), 1.4)
			_add_sphere(body, 0.44, Vector3(0, 0.45, 0), stone, Vector3(1.1, 0.65, 1.45), mats)
			# Gold crystal ridge on carapace
			for z_off in [-0.24, 0.0, 0.24]:
				_add_cyl(body, 0.02, 0.14, 0.36, Vector3(0, 0.80, z_off), gold_cry, Vector3.ZERO, mats)
			# Curved scorpion tail + golden stinger
			_add_cap(body, 0.15, 0.65, Vector3(0, 0.78, -0.58), stone, Vector3(-35, 0, 0), mats)
			_add_cap(body, 0.12, 0.58, Vector3(0, 1.24, -0.44), stone, Vector3(28, 0, 0), mats)
			_add_cyl(body, 0.01, 0.12, 0.38, Vector3(0, 1.42, -0.10), gold_cry, Vector3(72, 0, 0), mats)
			# Twin pincers
			_add_box(body, Vector3(0.24, 0.18, 0.58), Vector3(-0.46, 0.36, 0.58), stone, Vector3(0, -24, 0), mats)
			_add_box(body, Vector3(0.24, 0.18, 0.58), Vector3(0.46, 0.36, 0.58), stone, Vector3(0, 24, 0), mats)
			_add_eyes(body, 0.48, 0.60, 0.11, 0.04, Color(1.0, 0.78, 0.15), mats)
			weapon_pivot.position = Vector3(0, 0.5, 0.5)

		"mine_molten_miner":
			var basalt := _mat(Color(0.24, 0.23, 0.24), 0.74)
			var magma := _mat(Color(1.0, 0.48, 0.06), 0.2, 0.0, Color(1.0, 0.44, 0.04), 3.0)
			var apron := _mat(Color(0.42, 0.28, 0.18), 0.86)
			_add_cyl(body, 0.17, 0.15, 0.76, Vector3(-0.20, 0.38, 0), basalt, Vector3.ZERO, mats)
			_add_cyl(body, 0.17, 0.15, 0.76, Vector3(0.20, 0.38, 0), basalt, Vector3.ZERO, mats)
			_add_box(body, Vector3(0.82, 0.88, 0.50), Vector3(0, 1.18, 0), basalt, Vector3.ZERO, mats)
			_add_box(body, Vector3(0.56, 0.62, 0.52), Vector3(0, 0.96, 0.02), apron, Vector3.ZERO, mats)
			_add_box(body, Vector3(0.84, 0.14, 0.52), Vector3(0, 1.38, 0), magma, Vector3.ZERO, mats) # Molten chest veins
			_add_sphere(body, 0.24, Vector3(0, 1.76, 0.04), basalt, Vector3.ONE, mats)
			_add_eyes(body, 1.77, 0.24, 0.075, 0.036, Color(1.0, 0.55, 0.08), mats)
			weapon_pivot.position = Vector3(0.54, 1.34, 0.06)
			_add_cyl(weapon_pivot, 0.045, 0.045, 1.50, Vector3(0, 0.28, 0.10), _mat(Color(0.35, 0.24, 0.15)), Vector3(-18, 0, -25), mats)
			_add_box(weapon_pivot, Vector3(0.38, 0.36, 0.54), Vector3(0.26, 0.90, -0.10), _mat(Color(0.48, 0.50, 0.54), 0.4, 0.75), Vector3(-18, 0, -25), mats)

		"boss_magma_colossus":
			var basalt := _mat(Color(0.18, 0.18, 0.20), 0.74)
			var magma := _mat(Color(1.0, 0.44, 0.04), 0.18, 0.0, Color(1.0, 0.40, 0.02), 3.6)
			var gold_cry := _mat(Color(1.0, 0.82, 0.16), 0.22, 0.86, Color(1.0, 0.74, 0.10), 1.5)
			var chest_gold := _mat(Color(0.74, 0.54, 0.18), 0.38, 0.75)
			var rail_iron := _mat(Color(0.42, 0.44, 0.48), 0.42, 0.82)
			# Rocky legs + magma knee veins
			_add_cyl(body, 0.30, 0.25, 0.92, Vector3(-0.36, 0.46, 0), basalt, Vector3.ZERO, mats)
			_add_cyl(body, 0.30, 0.25, 0.92, Vector3(0.36, 0.46, 0), basalt, Vector3.ZERO, mats)
			_add_box(body, Vector3(0.34, 0.12, 0.34), Vector3(-0.36, 0.52, 0.06), magma, Vector3.ZERO, mats)
			_add_box(body, Vector3(0.34, 0.12, 0.34), Vector3(0.36, 0.52, 0.06), magma, Vector3.ZERO, mats)
			# Boulder Torso + Glowing Magma Fissures
			_add_box(body, Vector3(1.28, 1.12, 0.84), Vector3(0, 1.48, 0), basalt, Vector3.ZERO, mats)
			_add_box(body, Vector3(0.58, 0.72, 0.86), Vector3(0, 1.44, 0), magma, Vector3.ZERO, mats)
			_add_box(body, Vector3(1.30, 0.14, 0.62), Vector3(0, 1.62, 0.06), magma, Vector3(0, 0, 14), mats)
			# Rocky Boulder Shoulders + Head + Jaw
			_add_sphere(body, 0.44, Vector3(-0.76, 1.84, 0), basalt, Vector3(1.1, 0.95, 1.0), mats)
			_add_sphere(body, 0.44, Vector3(0.76, 1.84, 0), basalt, Vector3(1.1, 0.95, 1.0), mats)
			_add_box(body, Vector3(0.56, 0.50, 0.52), Vector3(0, 2.22, 0.14), basalt, Vector3.ZERO, mats)
			_add_box(body, Vector3(0.36, 0.12, 0.14), Vector3(0, 2.08, 0.38), magma, Vector3.ZERO, mats) # Molten Maw
			_add_eyes(body, 2.30, 0.41, 0.12, 0.052, Color(1.0, 0.76, 0.10), mats)
			# Gold Crystal Spires + Embedded Treasure Chest + Bent Iron Mine Rail Track on Back
			for x_s in [-0.74, -0.52, 0.52, 0.74]:
				var tilt: float = 22.0 if x_s < 0.0 else -22.0
				_add_cyl(body, 0.02, 0.18, 0.74, Vector3(x_s, 2.32, 0.0), gold_cry, Vector3(0, 0, tilt), mats)
			_add_box(body, Vector3(0.66, 0.46, 0.46), Vector3(0.24, 2.40, -0.34), chest_gold, Vector3(-16, 12, 0), mats)
			_add_box(body, Vector3(0.08, 0.85, 0.08), Vector3(-0.34, 2.46, -0.32), rail_iron, Vector3(-22, 0, 18), mats)
			_add_box(body, Vector3(0.08, 0.85, 0.08), Vector3(-0.14, 2.46, -0.32), rail_iron, Vector3(-22, 0, 18), mats)
			# Giant Molten Fists
			weapon_pivot.position = Vector3(0.88, 1.56, 0.18)
			_add_box(weapon_pivot, Vector3(0.48, 0.98, 0.48), Vector3(0, -0.22, 0.18), basalt, Vector3(18, 0, 0), mats)
			_add_box(weapon_pivot, Vector3(0.50, 0.30, 0.50), Vector3(0, -0.60, 0.30), magma, Vector3(18, 0, 0), mats)
			_add_box(body, Vector3(0.48, 0.98, 0.48), Vector3(-0.88, 1.32, 0.28), basalt, Vector3(18, 0, 0), mats)
			_add_box(body, Vector3(0.50, 0.30, 0.50), Vector3(-0.88, 0.94, 0.40), magma, Vector3(18, 0, 0), mats)

		# ==================== ZONE 1 (TIER 4 - NE TRIBAL & ANCIENT RUINS) ====================
		"tribal_warrior":
			var skin := _mat(Color(0.68, 0.50, 0.38), 0.75)
			var fur := _mat(Color(0.42, 0.32, 0.22), 0.90)
			var bone := _mat(Color(0.86, 0.82, 0.72), 0.65)
			var teal := _mat(Color(0.18, 0.92, 0.84), 0.2, 0.0, Color(0.15, 0.92, 0.84), 2.4)
			_add_cyl(body, 0.11, 0.09, 0.70, Vector3(-0.15, 0.35, 0), skin, Vector3.ZERO, mats)
			_add_cyl(body, 0.11, 0.09, 0.70, Vector3(0.15, 0.35, 0), skin, Vector3.ZERO, mats)
			_add_cap(body, 0.28, 0.76, Vector3(0, 1.02, 0), skin, Vector3.ZERO, mats)
			_add_box(body, Vector3(0.68, 0.26, 0.38), Vector3(0, 1.28, 0), fur, Vector3.ZERO, mats)
			_add_sphere(body, 0.22, Vector3(0, 1.54, 0.02), bone, Vector3(0.95, 1.05, 1.1), mats) # Skull Mask
			_add_cyl(body, 0.01, 0.06, 0.32, Vector3(-0.18, 1.76, 0), bone, Vector3(0, 0, 26), mats)
			_add_cyl(body, 0.01, 0.06, 0.32, Vector3(0.18, 1.76, 0), bone, Vector3(0, 0, -26), mats)
			_add_eyes(body, 1.55, 0.23, 0.07, 0.032, Color(0.20, 0.98, 0.90), mats)
			# Bone Buckler & Oak Spear
			_add_cyl(body, 0.32, 0.32, 0.08, Vector3(-0.42, 1.00, 0.22), bone, Vector3(90, 0, 22), mats)
			weapon_pivot.position = Vector3(0.40, 1.02, 0.14)
			_add_cyl(weapon_pivot, 0.035, 0.035, 1.85, Vector3(0, 0.25, 0.22), fur, Vector3(24, 0, 0), mats)
			_add_cyl(weapon_pivot, 0.01, 0.10, 0.36, Vector3(0, 1.15, 0.62), teal, Vector3(24, 0, 0), mats)

		"tribal_shaman":
			var robe := _mat(Color(0.32, 0.26, 0.20), 0.88)
			var fur := _mat(Color(0.48, 0.36, 0.24), 0.92)
			var jade := _mat(Color(0.20, 0.96, 0.86), 0.15, 0.0, Color(0.16, 0.96, 0.86), 3.2)
			_add_cyl(body, 0.30, 0.42, 1.18, Vector3(0, 0.60, 0), robe, Vector3.ZERO, mats)
			_add_sphere(body, 0.42, Vector3(0, 1.24, 0), fur, Vector3(1.15, 0.62, 0.95), mats)
			_add_sphere(body, 0.22, Vector3(0, 1.58, 0.02), _mat(Color(0.70, 0.56, 0.44)), Vector3.ONE, mats)
			_add_cyl(body, 0.02, 0.07, 0.40, Vector3(-0.20, 1.82, 0), _mat(Color(0.84, 0.80, 0.70)), Vector3(0, 0, 30), mats)
			_add_cyl(body, 0.02, 0.07, 0.40, Vector3(0.20, 1.82, 0), _mat(Color(0.84, 0.80, 0.70)), Vector3(0, 0, -30), mats)
			_add_eyes(body, 1.60, 0.21, 0.065, 0.032, Color(0.22, 1.0, 0.92), mats)
			# Floating Jade Totem Staff
			weapon_pivot.position = Vector3(0.44, 1.05, 0.18)
			_add_cyl(weapon_pivot, 0.04, 0.045, 2.05, Vector3(0, 0.35, 0), fur, Vector3.ZERO, mats)
			_add_sphere(weapon_pivot, 0.20, Vector3(0, 1.54, 0), jade, Vector3(0.8, 1.25, 0.8), mats)

		"tribal_golem":
			var moss_stone := _mat(Color(0.36, 0.44, 0.34), 0.82)
			var rune_cyan := _mat(Color(0.18, 0.96, 0.88), 0.15, 0.0, Color(0.14, 0.96, 0.86), 3.4)
			_add_box(body, Vector3(0.36, 0.74, 0.36), Vector3(-0.30, 0.37, 0), moss_stone, Vector3.ZERO, mats)
			_add_box(body, Vector3(0.36, 0.74, 0.36), Vector3(0.30, 0.37, 0), moss_stone, Vector3.ZERO, mats)
			_add_box(body, Vector3(1.04, 0.94, 0.68), Vector3(0, 1.18, 0), moss_stone, Vector3.ZERO, mats)
			_add_sphere(body, 0.24, Vector3(0, 1.20, 0.30), rune_cyan, Vector3.ONE, mats) # Chest Rune Core
			_add_box(body, Vector3(0.44, 0.44, 0.44), Vector3(-0.72, 1.46, 0), moss_stone, Vector3.ZERO, mats)
			_add_box(body, Vector3(0.44, 0.44, 0.44), Vector3(0.72, 1.46, 0), moss_stone, Vector3.ZERO, mats)
			_add_box(body, Vector3(0.36, 0.34, 0.34), Vector3(0, 1.78, 0.06), moss_stone, Vector3.ZERO, mats)
			_add_eyes(body, 1.80, 0.24, 0.09, 0.036, Color(0.20, 1.0, 0.92), mats)
			weapon_pivot.position = Vector3(0.72, 1.22, 0.16)
			_add_box(weapon_pivot, Vector3(0.38, 0.78, 0.38), Vector3(0, -0.35, 0.12), moss_stone, Vector3.ZERO, mats)
			_add_box(body, Vector3(0.38, 0.78, 0.38), Vector3(-0.72, 0.88, 0.18), moss_stone, Vector3.ZERO, mats)

		"boss_ancient_wyrm":
			var scale_stone := _mat(Color(0.24, 0.38, 0.36), 0.58, 0.24)
			var moss_ridge := _mat(Color(0.32, 0.52, 0.30), 0.85)
			var belly := _mat(Color(0.58, 0.62, 0.46), 0.72)
			var wing_bone := _mat(Color(0.28, 0.32, 0.28), 0.65)
			var wing_mem := _mat(Color(0.40, 0.34, 0.26), 0.82)
			var rune_jade := _mat(Color(0.18, 0.98, 0.88), 0.15, 0.0, Color(0.15, 0.98, 0.88), 3.6)
			# Sculpted Dragon torso, chest scales, dorsal moss spikes, arched neck, horned snout & jaw
			_add_cap(body, 0.54, 1.85, Vector3(0, 1.18, -0.08), scale_stone, Vector3(70, 0, 0), mats)
			_add_box(body, Vector3(0.58, 0.96, 0.34), Vector3(0, 1.16, 0.44), belly, Vector3(-16, 0, 0), mats)
			_add_box(body, Vector3(0.36, 0.52, 0.12), Vector3(0, 1.22, 0.58), rune_jade, Vector3(-16, 0, 0), mats)
			# Dorsal mossy stone crest along spine
			for z_sp in [-0.65, -0.25, 0.15]:
				_add_cyl(body, 0.02, 0.14, 0.42, Vector3(0, 1.72, z_sp), moss_ridge, Vector3(-24, 0, 0), mats)
			_add_cap(body, 0.27, 1.05, Vector3(0, 2.02, 0.46), scale_stone, Vector3(18, 0, 0), mats) # Neck
			_add_box(body, Vector3(0.50, 0.36, 0.86), Vector3(0, 2.54, 0.78), scale_stone, Vector3.ZERO, mats) # Upper Snout
			_add_box(body, Vector3(0.38, 0.14, 0.66), Vector3(0, 2.28, 0.80), scale_stone, Vector3(14, 0, 0), mats) # Lower Jaw
			_add_box(body, Vector3(0.26, 0.10, 0.44), Vector3(0, 2.38, 0.86), rune_jade, Vector3.ZERO, mats) # Jade Flame Maw
			_add_cyl(body, 0.02, 0.12, 0.72, Vector3(-0.24, 2.92, 0.52), rune_jade, Vector3(-32, 0, 20), mats) # Horn L
			_add_cyl(body, 0.02, 0.12, 0.72, Vector3(0.24, 2.92, 0.52), rune_jade, Vector3(-32, 0, -20), mats) # Horn R
			_add_eyes(body, 2.60, 1.18, 0.16, 0.058, Color(0.20, 1.0, 0.90), mats)
			# Legs, Claws & Segmented Tail
			for lx in [-0.46, 0.46]:
				for lz in [-0.55, 0.38]:
					_add_cyl(body, 0.18, 0.14, 0.95, Vector3(lx, 0.48, lz), scale_stone, Vector3.ZERO, mats)
					_add_box(body, Vector3(0.32, 0.12, 0.42), Vector3(lx, 0.06, lz + 0.12), wing_bone, Vector3.ZERO, mats)
			_add_cyl(body, 0.12, 0.28, 1.25, Vector3(0, 0.72, -1.25), scale_stone, Vector3(-72, 0, 0), mats)
			_add_cyl(body, 0.03, 0.12, 1.05, Vector3(0, 0.46, -2.18), scale_stone, Vector3(-84, 0, 0), mats)
			# Sculpted 2-Segment Ribbed Dragon Wings (Inner + Outer Wing + Bone Struts)
			var wl := Node3D.new()
			wl.position = Vector3(-0.46, 1.66, -0.05)
			body.add_child(wl)
			_add_cyl(wl, 0.06, 0.09, 1.25, Vector3(-0.52, 0.38, -0.10), wing_bone, Vector3(0, 0, 56), mats)
			_add_cyl(wl, 0.04, 0.06, 1.35, Vector3(-1.42, 0.56, -0.22), wing_bone, Vector3(0, 0, 82), mats)
			_add_box(wl, Vector3(1.10, 0.05, 0.95), Vector3(-0.56, 0.24, -0.28), wing_mem, Vector3(18, -10, -28), mats)
			_add_box(wl, Vector3(1.20, 0.04, 0.76), Vector3(-1.48, 0.38, -0.34), wing_mem, Vector3(12, -18, -12), mats)
			var wr := Node3D.new()
			wr.position = Vector3(0.46, 1.66, -0.05)
			body.add_child(wr)
			_add_cyl(wr, 0.06, 0.09, 1.25, Vector3(0.52, 0.38, -0.10), wing_bone, Vector3(0, 0, -56), mats)
			_add_cyl(wr, 0.04, 0.06, 1.35, Vector3(1.42, 0.56, -0.22), wing_bone, Vector3(0, 0, -82), mats)
			_add_box(wr, Vector3(1.10, 0.05, 0.95), Vector3(0.56, 0.24, -0.28), wing_mem, Vector3(18, 10, 28), mats)
			_add_box(wr, Vector3(1.20, 0.04, 0.76), Vector3(1.48, 0.38, -0.34), wing_mem, Vector3(12, 18, 12), mats)
			res["wing_l"] = wl
			res["wing_r"] = wr
			weapon_pivot.position = Vector3(0, 2.38, 1.05)

		# ==================== ZONE 3 (TIER 5 - WEST CRIMSON CATHEDRAL) ====================
		"crimson_zealot":
			var crimson := _mat(Color(0.56, 0.12, 0.16), 0.84)
			var gold := _mat(Color(0.76, 0.58, 0.24), 0.36, 0.78)
			var blood_em := _mat(Color(1.0, 0.18, 0.22), 0.18, 0.0, Color(1.0, 0.14, 0.18), 3.2)
			_add_cyl(body, 0.28, 0.44, 1.24, Vector3(0, 0.62, 0), crimson, Vector3.ZERO, mats)
			_add_cyl(body, 0.04, 0.30, 0.46, Vector3(0, 1.54, 0), crimson, Vector3(-10, 0, 0), mats) # Pointed Hood
			_add_sphere(body, 0.19, Vector3(0, 1.44, 0.05), _mat(Color(0.06, 0.04, 0.05), 0.95), Vector3.ONE, mats)
			_add_eyes(body, 1.45, 0.22, 0.06, 0.032, Color(1.0, 0.18, 0.22), mats)
			# Swinging Glowing Brass Censer
			weapon_pivot.position = Vector3(0.40, 1.02, 0.18)
			_add_cyl(weapon_pivot, 0.02, 0.02, 0.55, Vector3(0, -0.22, 0.12), gold, Vector3.ZERO, mats)
			_add_sphere(weapon_pivot, 0.16, Vector3(0, -0.52, 0.12), blood_em, Vector3.ONE, mats)
			# Ritual Dagger Left
			_add_box(body, Vector3(0.06, 0.08, 0.52), Vector3(-0.36, 0.96, 0.30), _mat(Color(0.82, 0.78, 0.78), 0.25, 0.85), Vector3.ZERO, mats)

		"crimson_gargoyle":
			var slate := _mat(Color(0.32, 0.34, 0.38), 0.76)
			var red_vein := _mat(Color(1.0, 0.16, 0.20), 0.2, 0.0, Color(1.0, 0.14, 0.18), 3.0)
			_add_cap(body, 0.34, 0.92, Vector3(0, 0.82, 0.08), slate, Vector3(28, 0, 0), mats)
			_add_box(body, Vector3(0.14, 0.34, 0.12), Vector3(0, 0.92, 0.36), red_vein, Vector3(28, 0, 0), mats)
			for lx in [-0.24, 0.24]:
				_add_cyl(body, 0.12, 0.09, 0.62, Vector3(lx, 0.31, -0.05), slate, Vector3.ZERO, mats)
			_add_sphere(body, 0.24, Vector3(0, 1.30, 0.28), slate, Vector3.ONE, mats)
			_add_cyl(body, 0.01, 0.06, 0.36, Vector3(-0.16, 1.56, 0.20), slate, Vector3(-20, 0, 22), mats)
			_add_cyl(body, 0.01, 0.06, 0.36, Vector3(0.16, 1.56, 0.20), slate, Vector3(-20, 0, -22), mats)
			_add_eyes(body, 1.32, 0.50, 0.08, 0.036, Color(1.0, 0.14, 0.18), mats)
			var wl := Node3D.new()
			wl.position = Vector3(-0.32, 1.05, -0.10)
			body.add_child(wl)
			_add_box(wl, Vector3(1.15, 0.07, 0.72), Vector3(-0.56, 0.28, -0.12), slate, Vector3(22, 0, -28), mats)
			var wr := Node3D.new()
			wr.position = Vector3(0.32, 1.05, -0.10)
			body.add_child(wr)
			_add_box(wr, Vector3(1.15, 0.07, 0.72), Vector3(0.56, 0.28, -0.12), slate, Vector3(22, 0, 28), mats)
			res["wing_l"] = wl
			res["wing_r"] = wr
			weapon_pivot.position = Vector3(0.38, 0.85, 0.25)

		"crimson_templar":
			var black_iron := _mat(Color(0.20, 0.20, 0.23), 0.38, 0.84)
			var crimson := _mat(Color(0.72, 0.14, 0.18), 0.42, 0.55)
			var red_edge := _mat(Color(1.0, 0.18, 0.22), 0.2, 0.3, Color(1.0, 0.12, 0.16), 2.8)
			_add_cyl(body, 0.16, 0.13, 0.78, Vector3(-0.20, 0.39, 0), black_iron, Vector3.ZERO, mats)
			_add_cyl(body, 0.16, 0.13, 0.78, Vector3(0.20, 0.39, 0), black_iron, Vector3.ZERO, mats)
			_add_box(body, Vector3(0.82, 0.88, 0.48), Vector3(0, 1.18, 0), black_iron, Vector3.ZERO, mats)
			_add_box(body, Vector3(0.52, 0.65, 0.50), Vector3(0, 0.92, 0), crimson, Vector3.ZERO, mats)
			_add_sphere(body, 0.26, Vector3(-0.52, 1.50, 0), black_iron, Vector3.ONE, mats)
			_add_sphere(body, 0.26, Vector3(0.52, 1.50, 0), black_iron, Vector3.ONE, mats)
			_add_cap(body, 0.24, 0.52, Vector3(0, 1.80, 0), black_iron, Vector3.ZERO, mats)
			_add_eyes(body, 1.80, 0.21, 0.07, 0.034, Color(1.0, 0.16, 0.20), mats)
			# Massive Crimson-Edged Greatsword
			weapon_pivot.position = Vector3(0.52, 1.12, 0.18)
			_add_box(weapon_pivot, Vector3(0.10, 1.75, 0.24), Vector3(0, 0.68, 0.32), black_iron, Vector3(32, 0, 0), mats)
			_add_box(weapon_pivot, Vector3(0.12, 1.65, 0.08), Vector3(0, 0.68, 0.42), red_edge, Vector3(32, 0, 0), mats)

		"boss_inquisitor":
			res["hover"] = true
			var robe := _mat(Color(0.52, 0.10, 0.14), 0.78)
			var dark_iron := _mat(Color(0.18, 0.17, 0.20), 0.36, 0.85)
			var gold := _mat(Color(0.82, 0.64, 0.26), 0.32, 0.82)
			var blood_aura := _mat(Color(1.0, 0.14, 0.20), 0.15, 0.0, Color(1.0, 0.10, 0.18), 3.8)
			_add_cyl(body, 0.36, 0.56, 1.58, Vector3(0, 1.05, 0), robe, Vector3.ZERO, mats)
			_add_box(body, Vector3(1.12, 0.42, 0.52), Vector3(0, 1.74, 0), dark_iron, Vector3.ZERO, mats) # Gothic Pauldrons
			_add_sphere(body, 0.24, Vector3(0, 2.08, 0.04), _mat(Color(0.76, 0.74, 0.76)), Vector3.ONE, mats)
			# Spiked Iron Miter Crown
			_add_cyl(body, 0.12, 0.24, 0.58, Vector3(0, 2.48, 0), dark_iron, Vector3.ZERO, mats)
			_add_box(body, Vector3(0.08, 0.42, 0.08), Vector3(0, 2.66, 0.14), gold, Vector3.ZERO, mats)
			_add_eyes(body, 2.10, 0.26, 0.075, 0.036, Color(1.0, 0.14, 0.20), mats)
			# Towering Blood-Cross Staff
			weapon_pivot.position = Vector3(0.64, 1.48, 0.22)
			_add_cyl(weapon_pivot, 0.045, 0.045, 2.65, Vector3(0, 0.35, 0), dark_iron, Vector3.ZERO, mats)
			_add_box(weapon_pivot, Vector3(0.14, 0.86, 0.14), Vector3(0, 1.78, 0), blood_aura, Vector3.ZERO, mats)
			_add_box(weapon_pivot, Vector3(0.64, 0.14, 0.14), Vector3(0, 1.88, 0), blood_aura, Vector3.ZERO, mats)

		# ==================== ZONE 5 (TIER 6 - SE CRYPT & DARK TEMPLE) ====================
		"crypt_archer":
			var bone := _mat(Color(0.84, 0.80, 0.72), 0.70)
			var rags := _mat(Color(0.28, 0.24, 0.26), 0.90)
			var violet := _mat(Color(0.76, 0.28, 1.0), 0.15, 0.0, Color(0.74, 0.22, 1.0), 3.4)
			_add_cyl(body, 0.07, 0.06, 0.74, Vector3(-0.14, 0.37, 0), bone, Vector3.ZERO, mats)
			_add_cyl(body, 0.07, 0.06, 0.74, Vector3(0.14, 0.37, 0), bone, Vector3.ZERO, mats)
			_add_box(body, Vector3(0.46, 0.62, 0.28), Vector3(0, 1.08, 0), bone, Vector3.ZERO, mats)
			_add_box(body, Vector3(0.42, 0.38, 0.32), Vector3(0, 0.76, 0), rags, Vector3.ZERO, mats)
			_add_sphere(body, 0.20, Vector3(0, 1.56, 0), bone, Vector3.ONE, mats)
			_add_eyes(body, 1.57, 0.18, 0.068, 0.036, Color(0.80, 0.32, 1.0), mats)
			# Bone Recurve Bow + Violet Soul Arrow
			weapon_pivot.position = Vector3(0.32, 1.15, 0.28)
			_add_torus(weapon_pivot, 0.42, 0.48, Vector3(0, 0, 0.12), bone, Vector3(0, 90, 0), mats)
			_add_cyl(weapon_pivot, 0.025, 0.025, 0.95, Vector3(0, 0, 0.25), violet, Vector3(90, 0, 0), mats)

		"crypt_ghoul":
			var flesh := _mat(Color(0.48, 0.54, 0.56), 0.78)
			var obs := _mat(Color(0.14, 0.12, 0.20), 0.30, 0.70)
			_add_cap(body, 0.32, 0.96, Vector3(0, 0.70, 0.06), flesh, Vector3(54, 0, 0), mats)
			for z_off in [-0.28, 0.0, 0.28]:
				_add_cyl(body, 0.01, 0.09, 0.42, Vector3(0, 1.04, z_off), obs, Vector3(-28, 0, 0), mats) # Obsidian Spines
			for lx in [-0.26, 0.26]:
				_add_cyl(body, 0.09, 0.07, 0.62, Vector3(lx, 0.32, 0.36), flesh, Vector3(14, 0, 0), mats)
				_add_cyl(body, 0.10, 0.08, 0.54, Vector3(lx, 0.28, -0.32), flesh, Vector3(-14, 0, 0), mats)
			_add_sphere(body, 0.22, Vector3(0, 0.98, 0.56), flesh, Vector3.ONE, mats)
			_add_eyes(body, 1.02, 0.76, 0.075, 0.038, Color(0.84, 0.30, 1.0), mats)
			weapon_pivot.position = Vector3(0.30, 0.65, 0.45)

		"crypt_wraith":
			res["hover"] = true
			var shroud := _mat(Color(0.22, 0.16, 0.34), 0.86)
			var spectral := _mat(Color(0.76, 0.30, 1.0), 0.18, 0.0, Color(0.72, 0.24, 1.0), 3.4)
			_add_cyl(body, 0.30, 0.48, 1.38, Vector3(0, 1.02, 0), shroud, Vector3.ZERO, mats)
			_add_cyl(body, 0.04, 0.32, 0.48, Vector3(0, 1.88, 0), shroud, Vector3(-14, 0, 0), mats)
			_add_eyes(body, 1.76, 0.24, 0.075, 0.040, Color(0.86, 0.42, 1.0), mats)
			# Glowing Spectral Scythe
			weapon_pivot.position = Vector3(0.46, 1.24, 0.22)
			_add_cyl(weapon_pivot, 0.035, 0.035, 2.05, Vector3(0, 0.20, 0.10), _mat(Color(0.32, 0.28, 0.38)), Vector3(24, 0, 0), mats)
			_add_box(weapon_pivot, Vector3(0.85, 0.18, 0.08), Vector3(-0.32, 1.08, 0.52), spectral, Vector3(24, 0, -18), mats)

		"boss_lich":
			res["hover"] = true
			var obs := _mat(Color(0.16, 0.14, 0.22), 0.36, 0.80)
			var robe := _mat(Color(0.30, 0.16, 0.44), 0.78)
			var bone := _mat(Color(0.84, 0.80, 0.72), 0.65)
			var nec_glow := _mat(Color(0.78, 0.28, 1.0), 0.14, 0.0, Color(0.74, 0.22, 1.0), 4.0)
			_add_cyl(body, 0.38, 0.60, 1.65, Vector3(0, 1.05, 0), robe, Vector3.ZERO, mats)
			_add_box(body, Vector3(1.06, 0.50, 0.54), Vector3(0, 1.74, 0), obs, Vector3.ZERO, mats)
			# Shoulder skulls
			_add_sphere(body, 0.20, Vector3(-0.62, 1.92, 0.08), bone, Vector3.ONE, mats)
			_add_sphere(body, 0.20, Vector3(0.62, 1.92, 0.08), bone, Vector3.ONE, mats)
			_add_sphere(body, 0.25, Vector3(0, 2.16, 0.04), bone, Vector3.ONE, mats)
			# Jagged Obsidian Crown
			for i in range(5):
				var ang: float = (float(i) / 5.0) * TAU
				_add_cyl(body, 0.01, 0.07, 0.46, Vector3(cos(ang) * 0.22, 2.48, sin(ang) * 0.22), obs, Vector3.ZERO, mats)
			_add_eyes(body, 2.18, 0.27, 0.08, 0.042, Color(0.85, 0.35, 1.0), mats)
			# Spinning Dark Eclipse Halo Behind Shoulders
			var halo := Node3D.new()
			halo.name = "EclipseHalo"
			halo.position = Vector3(0, 2.38, -0.32)
			body.add_child(halo)
			_add_torus(halo, 0.64, 0.76, Vector3.ZERO, nec_glow, Vector3(90, 0, 0), mats)
			_add_sphere(halo, 0.18, Vector3(0, 0.68, 0), obs, Vector3.ONE, mats)
			res["halo_node"] = halo
			# Towering Skull Necromantic Staff
			weapon_pivot.position = Vector3(0.68, 1.50, 0.24)
			_add_cyl(weapon_pivot, 0.045, 0.045, 2.75, Vector3(0, 0.38, 0), obs, Vector3.ZERO, mats)
			_add_sphere(weapon_pivot, 0.28, Vector3(0, 1.88, 0), nec_glow, Vector3.ONE, mats)

		_:
			# Fallback generic monster
			var m := _mat(theme_color, 0.65)
			_add_cap(body, 0.35, 1.30, Vector3(0, 0.85, 0), m, Vector3.ZERO, mats)
			_add_eyes(body, 1.32, 0.32, 0.09, 0.04, Color.YELLOW, mats)

	return res
