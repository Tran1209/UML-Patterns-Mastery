extends RefCounted
class_name MonsterVisualBuilder

## Builds 24 articulated, richly detailed dark-fantasy 3D creature rigs matching the 6 concept art sheets
## in docs/concept_art_quai_boss/.
##
## Every rig exposes a full articulated hierarchy for smooth procedural skeletal animation:
##   {
##     "root": Node3D, "body": Node3D, "torso": Node3D, "head_pivot": Node3D,
##     "arm_l": Node3D, "arm_r": Node3D, "weapon_pivot": Node3D,
##     "leg_l": Node3D, "leg_r": Node3D, "leg_bl": Node3D, "leg_br": Node3D,
##     "tail_pivot": Node3D, "wing_l": Node3D, "wing_r": Node3D,
##     "halo_node": Node3D, "boss_ring": MeshInstance3D, "charge_anchor": Node3D,
##     "hover": bool, "quadruped": bool, "materials": Array[StandardMaterial3D]
##   }

static func _mat(col: Color, rough: float = 0.68, metal: float = 0.10, em: Color = Color(0, 0, 0), em_e: float = 0.0, rim: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if em_e > 0.01:
		m.emission_enabled = true
		m.emission = em
		m.emission_energy_multiplier = em_e
	if rim > 0.01:
		m.rim_enabled = true
		m.rim = rim
		m.rim_tint = 0.55
	return m


static func _mat_alpha(col: Color, em: Color, em_e: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = em
	m.emission_energy_multiplier = em_e
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


static func _reg(mats: Array[StandardMaterial3D], m: StandardMaterial3D) -> void:
	if not mats.has(m):
		mats.append(m)


static func _box(parent: Node3D, sz: Vector3, pos: Vector3, mat: StandardMaterial3D, rot_deg: Vector3 = Vector3.ZERO, mats: Array[StandardMaterial3D] = []) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	_reg(mats, mat)
	return mi


static func _prism(parent: Node3D, sz: Vector3, pos: Vector3, mat: StandardMaterial3D, rot_deg: Vector3 = Vector3.ZERO, mats: Array[StandardMaterial3D] = []) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = sz
	mi.mesh = pm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	_reg(mats, mat)
	return mi


static func _sphere(parent: Node3D, rad: float, pos: Vector3, mat: StandardMaterial3D, scale_v: Vector3 = Vector3.ONE, mats: Array[StandardMaterial3D] = []) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = rad
	sm.height = rad * 2.0
	sm.radial_segments = 16
	sm.rings = 8
	mi.mesh = sm
	mi.material_override = mat
	mi.position = pos
	mi.scale = scale_v
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	_reg(mats, mat)
	return mi


static func _cyl(parent: Node3D, r_top: float, r_bot: float, h: float, pos: Vector3, mat: StandardMaterial3D, rot_deg: Vector3 = Vector3.ZERO, mats: Array[StandardMaterial3D] = [], segs: int = 12) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.radial_segments = segs
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	_reg(mats, mat)
	return mi


static func _cap(parent: Node3D, rad: float, h: float, pos: Vector3, mat: StandardMaterial3D, rot_deg: Vector3 = Vector3.ZERO, mats: Array[StandardMaterial3D] = []) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = rad
	cm.height = h
	cm.radial_segments = 12
	cm.rings = 5
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	_reg(mats, mat)
	return mi


static func _torus(parent: Node3D, inner_r: float, outer_r: float, pos: Vector3, mat: StandardMaterial3D, rot_deg: Vector3 = Vector3.ZERO, mats: Array[StandardMaterial3D] = []) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = inner_r
	tm.outer_radius = outer_r
	tm.rings = 22
	tm.ring_segments = 10
	mi.mesh = tm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	_reg(mats, mat)
	return mi


## Fierce dark-fantasy recessed glowing slit-eyes (angled brow + dark socket + bright glowing slits)
static func _slit_eyes(parent: Node3D, y: float, z: float, sep: float, w: float, h: float, eye_col: Color, mats: Array[StandardMaterial3D], angry_deg: float = 14.0, eye_mats_out: Array[StandardMaterial3D] = []) -> void:
	var socket_m := _mat(Color(0.03, 0.02, 0.04), 0.95, 0.0)
	var em := _mat(eye_col, 0.12, 0.0, eye_col, 3.2)
	em.set_meta("is_eye_mat", true)
	_box(parent, Vector3(sep * 2.4 + w, h * 1.9, 0.05), Vector3(0.0, y, z - 0.015), socket_m, Vector3.ZERO, mats)
	_box(parent, Vector3(w, h, 0.045), Vector3(-sep, y, z), em, Vector3(0.0, 0.0, -angry_deg), mats)
	_box(parent, Vector3(w, h, 0.045), Vector3(sep, y, z), em, Vector3(0.0, 0.0, angry_deg), mats)
	if not eye_mats_out.has(em):
		eye_mats_out.append(em)


## Ground contact shadow disc so every creature looks firmly grounded under -55deg camera
static func _add_contact_shadow(root: Node3D, radius: float) -> void:
	var disc := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = 0.015
	cm.radial_segments = 20
	disc.mesh = cm
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0.02, 0.02, 0.04, 0.42)
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	disc.material_override = sm
	disc.position = Vector3(0.0, 0.025, 0.0)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(disc)


## Layered glowing Boss Aura Ring (outer rune ring + inner subtle pulse ring)
static func _add_boss_ring(root: Node3D, radius: float, col: Color) -> MeshInstance3D:
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = radius - 0.13
	tm.outer_radius = radius
	tm.rings = 36
	tm.ring_segments = 8
	ring.mesh = tm
	ring.material_override = _mat_alpha(Color(col.r, col.g, col.b, 0.82), col, 2.1)
	ring.position = Vector3(0.0, 0.08, 0.0)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(ring)

	var inner := MeshInstance3D.new()
	var itm := TorusMesh.new()
	itm.inner_radius = radius * 0.72
	itm.outer_radius = radius * 0.76
	itm.rings = 28
	itm.ring_segments = 6
	inner.mesh = itm
	inner.material_override = _mat_alpha(Color(col.r, col.g, col.b, 0.42), col, 1.4)
	inner.position = Vector3(0.0, 0.01, 0.0)
	inner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.add_child(inner)
	return ring


## Helper: build a stylized articulated bipedal leg (thigh + knee guard + shin + armored boot)
static func _build_biped_leg(parent: Node3D, hip_pos: Vector3, upper_m: StandardMaterial3D, boot_m: StandardMaterial3D, trim_m: StandardMaterial3D, len_scale: float, thick: float, mats: Array[StandardMaterial3D]) -> Node3D:
	var leg := Node3D.new()
	leg.position = hip_pos
	parent.add_child(leg)
	var h1: float = 0.36 * len_scale
	var h2: float = 0.34 * len_scale
	_cyl(leg, thick * 1.15, thick * 0.90, h1, Vector3(0, -h1 * 0.5, 0), upper_m, Vector3.ZERO, mats)
	_sphere(leg, thick * 1.08, Vector3(0, -h1, 0.04), trim_m, Vector3(1.0, 0.9, 1.1), mats) # Knee guard
	_cyl(leg, thick * 0.95, thick * 0.78, h2, Vector3(0, -h1 - h2 * 0.48, 0), boot_m, Vector3.ZERO, mats)
	_box(leg, Vector3(thick * 1.9, 0.14 * len_scale, thick * 2.8), Vector3(0, -h1 - h2 + 0.04, thick * 0.55), boot_m, Vector3.ZERO, mats) # Foot
	return leg


## Helper: build a sculpted layered pauldron + upper/lower arm on a shoulder pivot
static func _build_arm_base(arm_pivot: Node3D, side: float, arm_m: StandardMaterial3D, pauldron_m: StandardMaterial3D, trim_m: StandardMaterial3D, thick: float, length: float, mats: Array[StandardMaterial3D], with_pauldron: bool = true) -> void:
	if with_pauldron:
		_sphere(arm_pivot, thick * 1.85, Vector3(side * 0.06, 0.06, 0.0), pauldron_m, Vector3(1.15, 0.85, 1.10), mats)
		_torus(arm_pivot, thick * 1.35, thick * 1.65, Vector3(side * 0.06, -0.02, 0.0), trim_m, Vector3(0, 0, side * 18.0), mats)
	_cyl(arm_pivot, thick * 1.05, thick * 0.85, length * 0.52, Vector3(side * 0.04, -length * 0.28, 0.02), arm_m, Vector3(10, 0, -side * 8.0), mats)
	_cyl(arm_pivot, thick * 0.92, thick * 0.78, length * 0.48, Vector3(side * 0.06, -length * 0.68, 0.14), trim_m, Vector3(36, 0, -side * 4.0), mats)
	_sphere(arm_pivot, thick * 0.95, Vector3(side * 0.06, -length * 0.88, 0.28), arm_m, Vector3.ONE, mats) # Gauntlet fist


## Helper: build a detailed double-edged sword / greatsword on a hand pivot
static func _build_sword(pivot: Node3D, pos: Vector3, rot_deg: Vector3, blade_len: float, blade_w: float, steel_m: StandardMaterial3D, guard_m: StandardMaterial3D, edge_m: StandardMaterial3D, mats: Array[StandardMaterial3D]) -> void:
	var sw := Node3D.new()
	sw.position = pos
	sw.rotation_degrees = rot_deg
	pivot.add_child(sw)
	_cyl(sw, 0.032, 0.036, 0.28, Vector3(0, -0.14, 0), guard_m, Vector3.ZERO, mats) # Grip
	_sphere(sw, 0.055, Vector3(0, -0.29, 0), guard_m, Vector3.ONE, mats) # Pommel
	_box(sw, Vector3(blade_w * 3.2, 0.07, 0.11), Vector3(0, 0.01, 0), guard_m, Vector3.ZERO, mats) # Crossguard
	_box(sw, Vector3(blade_w * 0.55, blade_len * 0.82, blade_w), Vector3(0, blade_len * 0.44, 0), steel_m, Vector3.ZERO, mats)
	_prism(sw, Vector3(blade_w * 0.52, blade_len * 0.22, blade_w), Vector3(0, blade_len * 0.94, 0), steel_m, Vector3.ZERO, mats) # Tapered tip
	if edge_m != null:
		_box(sw, Vector3(blade_w * 0.62, blade_len * 0.76, blade_w * 0.32), Vector3(0, blade_len * 0.44, blade_w * 0.44), edge_m, Vector3.ZERO, mats)


## Helper: build an ornate polearm / halberd / scythe shaft + head
static func _build_halberd(pivot: Node3D, pos: Vector3, rot_deg: Vector3, shaft_len: float, shaft_m: StandardMaterial3D, blade_m: StandardMaterial3D, glow_m: StandardMaterial3D, mats: Array[StandardMaterial3D]) -> void:
	var wp := Node3D.new()
	wp.position = pos
	wp.rotation_degrees = rot_deg
	pivot.add_child(wp)
	_cyl(wp, 0.038, 0.044, shaft_len, Vector3(0, shaft_len * 0.30, 0), shaft_m, Vector3.ZERO, mats)
	_sphere(wp, 0.068, Vector3(0, -shaft_len * 0.20, 0), blade_m, Vector3.ONE, mats)
	var top_y: float = shaft_len * 0.78
	_prism(wp, Vector3(0.08, 0.42, 0.14), Vector3(0, top_y + 0.28, 0), blade_m, Vector3.ZERO, mats) # Spear tip
	_box(wp, Vector3(0.06, 0.54, 0.34), Vector3(0, top_y - 0.06, 0.20), blade_m, Vector3(8, 0, 0), mats) # Axe crescent
	_prism(wp, Vector3(0.06, 0.22, 0.26), Vector3(0, top_y - 0.06, -0.16), blade_m, Vector3(-90, 0, 0), mats) # Back spike
	if glow_m != null:
		_box(wp, Vector3(0.075, 0.50, 0.12), Vector3(0, top_y - 0.06, 0.35), glow_m, Vector3(8, 0, 0), mats)


static func build_visual(archetype: String, scale_val: float, is_boss: bool, theme_color: Color) -> Dictionary:
	var root := Node3D.new()
	root.name = "VisualRoot"

	_add_contact_shadow(root, (1.15 if is_boss else 0.62) * scale_val)

	var body := Node3D.new()
	body.name = "Body"
	body.scale = Vector3.ONE * scale_val
	root.add_child(body)

	var torso := Node3D.new()
	torso.name = "Torso"
	body.add_child(torso)

	var head_pivot := Node3D.new()
	head_pivot.name = "HeadPivot"
	torso.add_child(head_pivot)

	var arm_l := Node3D.new()
	arm_l.name = "ArmL"
	torso.add_child(arm_l)

	var arm_r := Node3D.new()
	arm_r.name = "ArmR"
	torso.add_child(arm_r)

	var charge_anchor := Node3D.new()
	charge_anchor.name = "ChargeAnchor"
	charge_anchor.position = Vector3(0.0, 1.85, 0.65)
	torso.add_child(charge_anchor)

	var mats: Array[StandardMaterial3D] = []
	var boss_ring: MeshInstance3D = null
	if is_boss:
		boss_ring = _add_boss_ring(root, 1.48 * scale_val, theme_color)

	var res: Dictionary = {
		"root": root,
		"body": body,
		"torso": torso,
		"head_pivot": head_pivot,
		"arm_l": arm_l,
		"arm_r": arm_r,
		"weapon_pivot": arm_r,
		"leg_l": null,
		"leg_r": null,
		"leg_bl": null,
		"leg_br": null,
		"tail_pivot": null,
		"wing_l": null,
		"wing_r": null,
		"halo_node": null,
		"boss_ring": boss_ring,
		"charge_anchor": charge_anchor,
		"hover": false,
		"quadruped": false,
		"materials": mats,
	}

	match archetype:
		# =====================================================================
		# ZONE 2 (BÃI 1 ~100 HP — THÀNH CỔ TRO TÀN)
		# =====================================================================
		"rogue_ash":
			var cloak := _mat(Color(0.20, 0.21, 0.24), 0.85, 0.05, Color.BLACK, 0.0, 0.25)
			var scarf := _mat(Color(0.56, 0.22, 0.16), 0.84)
			var leather := _mat(Color(0.36, 0.24, 0.16), 0.72)
			var steel := _mat(Color(0.80, 0.84, 0.88), 0.22, 0.90)
			var dark_face := _mat(Color(0.10, 0.09, 0.11), 0.92)
			res["leg_l"] = _build_biped_leg(body, Vector3(-0.15, 0.70, 0), cloak, leather, leather, 0.96, 0.095, mats)
			res["leg_r"] = _build_biped_leg(body, Vector3(0.15, 0.70, 0), cloak, leather, leather, 0.96, 0.095, mats)
			torso.position = Vector3(0, 0.70, 0)
			_cyl(torso, 0.26, 0.19, 0.62, Vector3(0, 0.34, 0.04), leather, Vector3(12, 0, 0), mats)
			_box(torso, Vector3(0.46, 0.12, 0.34), Vector3(0, 0.08, 0.02), cloak, Vector3.ZERO, mats) # Belt + pouches
			_torus(torso, 0.16, 0.25, Vector3(0, 0.64, 0.08), scarf, Vector3(12, 0, 0), mats) # Crimson bandana scarf
			var cape := Node3D.new()
			cape.position = Vector3(0, 0.60, -0.14)
			torso.add_child(cape)
			_prism(cape, Vector3(0.58, 0.78, 0.08), Vector3(0, -0.38, -0.06), cloak, Vector3(188, 0, 0), mats)
			res["tail_pivot"] = cape
			head_pivot.position = Vector3(0, 0.72, 0.10)
			_sphere(head_pivot, 0.20, Vector3(0, 0.12, 0.02), dark_face, Vector3(0.95, 1.05, 1.0), mats)
			_cyl(head_pivot, 0.04, 0.27, 0.38, Vector3(0, 0.22, -0.04), cloak, Vector3(-22, 0, 0), mats) # Pointed assassin hood
			_slit_eyes(head_pivot, 0.14, 0.20, 0.065, 0.075, 0.032, Color(1.0, 0.86, 0.35), mats, 18.0)
			arm_l.position = Vector3(-0.30, 0.58, 0.05)
			_build_arm_base(arm_l, -1.0, cloak, leather, leather, 0.075, 0.56, mats, true)
			_build_sword(arm_l, Vector3(-0.04, -0.50, 0.22), Vector3(72, 0, 12), 0.58, 0.07, steel, leather, null, mats)
			arm_r.position = Vector3(0.30, 0.58, 0.05)
			_build_arm_base(arm_r, 1.0, cloak, leather, leather, 0.075, 0.56, mats, true)
			_build_sword(arm_r, Vector3(0.04, -0.50, 0.22), Vector3(72, 0, -12), 0.64, 0.075, steel, leather, null, mats)

		"sentinel_ash":
			var armor := _mat(Color(0.50, 0.52, 0.56), 0.34, 0.82, Color.BLACK, 0.0, 0.30)
			var bronze := _mat(Color(0.74, 0.56, 0.28), 0.30, 0.86)
			var surcoat := _mat(Color(0.20, 0.26, 0.42), 0.84)
			var blade := _mat(Color(0.84, 0.88, 0.92), 0.20, 0.92)
			res["leg_l"] = _build_biped_leg(body, Vector3(-0.18, 0.74, 0), armor, armor, bronze, 1.02, 0.115, mats)
			res["leg_r"] = _build_biped_leg(body, Vector3(0.18, 0.74, 0), armor, armor, bronze, 1.02, 0.115, mats)
			torso.position = Vector3(0, 0.74, 0)
			_cyl(torso, 0.36, 0.24, 0.72, Vector3(0, 0.38, 0), armor, Vector3.ZERO, mats) # Tapered cuirass
			_box(torso, Vector3(0.34, 0.62, 0.42), Vector3(0, 0.16, 0.02), surcoat, Vector3.ZERO, mats) # Tabard
			_box(torso, Vector3(0.56, 0.12, 0.40), Vector3(0, 0.08, 0), bronze, Vector3.ZERO, mats)
			head_pivot.position = Vector3(0, 0.80, 0.02)
			_cyl(head_pivot, 0.20, 0.23, 0.42, Vector3(0, 0.18, 0), armor, Vector3.ZERO, mats) # Bucket knight helm
			_prism(head_pivot, Vector3(0.10, 0.22, 0.44), Vector3(0, 0.44, -0.02), bronze, Vector3.ZERO, mats) # Crest
			_box(head_pivot, Vector3(0.34, 0.08, 0.10), Vector3(0, 0.26, 0.20), bronze, Vector3.ZERO, mats) # Visor brow
			_slit_eyes(head_pivot, 0.20, 0.22, 0.068, 0.08, 0.030, Color(0.70, 0.92, 1.0), mats, 10.0)
			arm_l.position = Vector3(-0.42, 0.66, 0.02)
			_build_arm_base(arm_l, -1.0, armor, armor, bronze, 0.095, 0.62, mats, true)
			# Ornate Kite Tower Shield on Left Arm
			_box(arm_l, Vector3(0.10, 0.98, 0.56), Vector3(-0.18, -0.32, 0.22), armor, Vector3(0, 18, 0), mats)
			_prism(arm_l, Vector3(0.11, 0.36, 0.56), Vector3(-0.18, -0.96, 0.22), armor, Vector3(180, 18, 0), mats)
			_box(arm_l, Vector3(0.13, 0.72, 0.10), Vector3(-0.20, -0.34, 0.22), bronze, Vector3(0, 18, 0), mats)
			_box(arm_l, Vector3(0.13, 0.10, 0.44), Vector3(-0.20, -0.22, 0.22), bronze, Vector3(0, 18, 0), mats)
			arm_r.position = Vector3(0.42, 0.66, 0.02)
			_build_arm_base(arm_r, 1.0, armor, armor, bronze, 0.095, 0.62, mats, true)
			_build_sword(arm_r, Vector3(0.06, -0.52, 0.28), Vector3(38, 0, 0), 1.15, 0.12, blade, bronze, null, mats)

		"furnace_brute":
			var iron := _mat(Color(0.24, 0.25, 0.28), 0.42, 0.82, Color.BLACK, 0.0, 0.28)
			var steel := _mat(Color(0.46, 0.48, 0.52), 0.36, 0.84)
			var ember := _mat(Color(1.0, 0.42, 0.05), 0.16, 0.0, Color(1.0, 0.36, 0.04), 3.6)
			var wood := _mat(Color(0.32, 0.20, 0.12), 0.85)
			res["leg_l"] = _build_biped_leg(body, Vector3(-0.25, 0.72, 0), iron, iron, steel, 0.98, 0.15, mats)
			res["leg_r"] = _build_biped_leg(body, Vector3(0.25, 0.72, 0), iron, iron, steel, 0.98, 0.15, mats)
			torso.position = Vector3(0, 0.72, 0)
			_cyl(torso, 0.54, 0.38, 0.92, Vector3(0, 0.46, 0), iron, Vector3(6, 0, 0), mats) # Barrel furnace torso
			_box(torso, Vector3(0.54, 0.42, 0.14), Vector3(0, 0.44, 0.44), ember, Vector3.ZERO, mats) # Glowing Furnace Core
			for bx in [-0.18, 0.0, 0.18]:
				_box(torso, Vector3(0.05, 0.44, 0.18), Vector3(bx, 0.44, 0.46), iron, Vector3.ZERO, mats) # Furnace Grate Bars
			# Twin smoking forge chimneys on back
			for sx in [-0.26, 0.26]:
				_cyl(torso, 0.09, 0.11, 0.62, Vector3(sx, 1.04, -0.26), iron, Vector3(-16, 0, sx * 24.0), mats)
				_sphere(torso, 0.08, Vector3(sx * 1.12, 1.36, -0.35), ember, Vector3.ONE, mats)
			head_pivot.position = Vector3(0, 0.94, 0.12)
			_cyl(head_pivot, 0.22, 0.26, 0.38, Vector3(0, 0.14, 0), iron, Vector3.ZERO, mats)
			_cyl(head_pivot, 0.015, 0.06, 0.28, Vector3(-0.22, 0.32, 0), steel, Vector3(0, 0, 34), mats)
			_cyl(head_pivot, 0.015, 0.06, 0.28, Vector3(0.22, 0.32, 0), steel, Vector3(0, 0, -34), mats)
			_slit_eyes(head_pivot, 0.16, 0.24, 0.08, 0.095, 0.036, Color(1.0, 0.48, 0.06), mats, 18.0)
			arm_l.position = Vector3(-0.60, 0.78, 0.04)
			_build_arm_base(arm_l, -1.0, iron, iron, steel, 0.145, 0.72, mats, true)
			arm_r.position = Vector3(0.60, 0.78, 0.04)
			_build_arm_base(arm_r, 1.0, iron, iron, steel, 0.145, 0.72, mats, true)
			# Massive Glowing Molten Anvil-Hammer
			_cyl(arm_r, 0.05, 0.055, 1.48, Vector3(0.08, -0.22, 0.42), wood, Vector3(44, 0, 0), mats)
			_box(arm_r, Vector3(0.42, 0.46, 0.68), Vector3(0.08, 0.26, 0.88), iron, Vector3(44, 0, 0), mats)
			_box(arm_r, Vector3(0.45, 0.22, 0.72), Vector3(0.08, 0.26, 0.88), ember, Vector3(44, 0, 0), mats)

		"boss_ashlord":
			var dark_bronze := _mat(Color(0.56, 0.44, 0.24), 0.28, 0.88, Color.BLACK, 0.0, 0.35)
			var obsidian := _mat(Color(0.16, 0.16, 0.20), 0.38, 0.78, Color.BLACK, 0.0, 0.32)
			var cape_m := _mat(Color(0.54, 0.11, 0.12), 0.84)
			var ember := _mat(Color(1.0, 0.40, 0.06), 0.15, 0.0, Color(1.0, 0.36, 0.04), 3.8)
			res["leg_l"] = _build_biped_leg(body, Vector3(-0.24, 0.92, 0), obsidian, dark_bronze, dark_bronze, 1.26, 0.15, mats)
			res["leg_r"] = _build_biped_leg(body, Vector3(0.24, 0.92, 0), obsidian, dark_bronze, dark_bronze, 1.26, 0.15, mats)
			torso.position = Vector3(0, 0.92, 0)
			_cyl(torso, 0.50, 0.32, 0.98, Vector3(0, 0.50, 0), obsidian, Vector3(4, 0, 0), mats) # Armored V-taper chest
			_box(torso, Vector3(0.76, 0.52, 0.48), Vector3(0, 0.66, 0.05), dark_bronze, Vector3.ZERO, mats) # Breastplate
			_sphere(torso, 0.18, Vector3(0, 0.66, 0.27), ember, Vector3(1.1, 1.3, 0.55), mats) # Ash-Fire Core
			_box(torso, Vector3(0.78, 0.14, 0.46), Vector3(0, 0.08, 0), dark_bronze, Vector3.ZERO, mats) # War belt
			_prism(torso, Vector3(0.38, 0.56, 0.12), Vector3(0, -0.22, 0.22), cape_m, Vector3(180, 0, 0), mats) # Front tasset
			# Flowing 3-panel crimson war cape
			var cape := Node3D.new()
			cape.position = Vector3(0, 0.94, -0.26)
			torso.add_child(cape)
			_box(cape, Vector3(0.76, 1.35, 0.06), Vector3(0, -0.68, -0.10), cape_m, Vector3(14, 0, 0), mats)
			_prism(cape, Vector3(0.34, 1.25, 0.06), Vector3(-0.44, -0.62, -0.06), cape_m, Vector3(194, 0, -10), mats)
			_prism(cape, Vector3(0.34, 1.25, 0.06), Vector3(0.44, -0.62, -0.06), cape_m, Vector3(194, 0, 10), mats)
			res["tail_pivot"] = cape
			# Orbiting Ash-Ember Shards around Warlord
			var halo := Node3D.new()
			halo.position = Vector3(0, 1.15, -0.18)
			torso.add_child(halo)
			for i in range(6):
				var a: float = (float(i) / 6.0) * TAU
				_prism(halo, Vector3(0.10, 0.28, 0.10), Vector3(cos(a) * 0.95, sin(a) * 0.95, 0), ember, Vector3(0, 0, rad_to_deg(a) - 90.0), mats)
			res["halo_node"] = halo
			# Fluted Horned Sovereign Helm
			head_pivot.position = Vector3(0, 1.04, 0.02)
			_cyl(head_pivot, 0.22, 0.26, 0.46, Vector3(0, 0.22, 0), obsidian, Vector3.ZERO, mats)
			for i in range(5):
				var ang: float = (float(i) / 5.0) * TAU
				_prism(head_pivot, Vector3(0.09, 0.36, 0.09), Vector3(cos(ang) * 0.20, 0.54, sin(ang) * 0.20), dark_bronze, Vector3(sin(ang) * 16.0, 0, -cos(ang) * 16.0), mats)
			_slit_eyes(head_pivot, 0.22, 0.24, 0.08, 0.11, 0.042, Color(1.0, 0.44, 0.06), mats, 18.0)
			# Layered Spiked Pauldrons & Arms
			arm_l.position = Vector3(-0.56, 0.86, 0.02)
			_build_arm_base(arm_l, -1.0, obsidian, dark_bronze, dark_bronze, 0.13, 0.82, mats, true)
			_prism(arm_l, Vector3(0.14, 0.42, 0.14), Vector3(-0.22, 0.30, 0), obsidian, Vector3(0, 0, 32), mats)
			arm_r.position = Vector3(0.56, 0.86, 0.02)
			_build_arm_base(arm_r, 1.0, obsidian, dark_bronze, dark_bronze, 0.13, 0.82, mats, true)
			_prism(arm_r, Vector3(0.14, 0.42, 0.14), Vector3(0.22, 0.30, 0), obsidian, Vector3(0, 0, -32), mats)
			_build_halberd(arm_r, Vector3(0.10, -0.58, 0.30), Vector3(24, 0, 0), 2.55, obsidian, dark_bronze, ember, mats)
			charge_anchor.position = Vector3(0.55, 1.85, 0.85)

		# =====================================================================
		# ZONE 0 (BÃI 2 ~300 HP — NGỤC LƯU ĐÀY)
		# =====================================================================
		"prison_exile":
			var rags := _mat(Color(0.28, 0.36, 0.30), 0.90)
			var skin := _mat(Color(0.58, 0.62, 0.56), 0.78)
			var rust := _mat(Color(0.42, 0.30, 0.22), 0.55, 0.72)
			res["leg_l"] = _build_biped_leg(body, Vector3(-0.14, 0.68, 0), rags, skin, rust, 0.94, 0.085, mats)
			res["leg_r"] = _build_biped_leg(body, Vector3(0.14, 0.68, 0), rags, skin, rust, 0.94, 0.085, mats)
			torso.position = Vector3(0, 0.68, 0)
			_cyl(torso, 0.25, 0.20, 0.66, Vector3(0, 0.34, 0.06), rags, Vector3(18, 0, 0), mats)
			_torus(torso, 0.17, 0.24, Vector3(0, 0.62, 0.14), rust, Vector3(18, 0, 0), mats) # Heavy iron slave collar
			head_pivot.position = Vector3(0, 0.72, 0.18)
			_sphere(head_pivot, 0.19, Vector3(0, 0.12, 0), skin, Vector3(0.92, 1.05, 0.96), mats)
			_slit_eyes(head_pivot, 0.14, 0.18, 0.062, 0.072, 0.030, Color(0.68, 1.0, 0.88), mats, 16.0)
			arm_l.position = Vector3(-0.28, 0.58, 0.10)
			_build_arm_base(arm_l, -1.0, skin, rust, rust, 0.075, 0.58, mats, false)
			_torus(arm_l, 0.07, 0.11, Vector3(-0.05, -0.44, 0.20), rust, Vector3(40, 0, 0), mats) # Shackle
			arm_r.position = Vector3(0.28, 0.58, 0.10)
			_build_arm_base(arm_r, 1.0, skin, rust, rust, 0.075, 0.58, mats, false)
			# Trailing spiked chain weapon
			for ci in range(4):
				_torus(arm_r, 0.05, 0.085, Vector3(0.05, -0.54 - float(ci) * 0.14, 0.28 + float(ci) * 0.11), rust, Vector3(40, float(ci) * 45.0, 0), mats)
			_sphere(arm_r, 0.14, Vector3(0.05, -1.08, 0.70), rust, Vector3.ONE, mats)

		"prison_hound":
			res["quadruped"] = true
			var fur := _mat(Color(0.18, 0.21, 0.19), 0.88, 0.0, Color.BLACK, 0.0, 0.24)
			var moss := _mat(Color(0.26, 0.44, 0.24), 0.90)
			var collar := _mat(Color(0.46, 0.32, 0.22), 0.48, 0.78)
			var fang := _mat(Color(0.92, 0.90, 0.82), 0.45)
			torso.position = Vector3(0, 0.62, 0)
			_cap(torso, 0.26, 1.06, Vector3(0, 0.04, 0), fur, Vector3(90, 0, 0), mats) # Lean muscular body
			_sphere(torso, 0.28, Vector3(0, 0.08, 0.26), fur, Vector3(1.05, 1.0, 1.15), mats) # Chest
			# Mossy spine mane + jagged ridge
			for z_m in [-0.28, -0.05, 0.18]:
				_prism(torso, Vector3(0.22, 0.24, 0.24), Vector3(0, 0.30, z_m), moss, Vector3(-20, 0, 0), mats)
			_torus(torso, 0.20, 0.27, Vector3(0, 0.12, 0.48), collar, Vector3(84, 0, 0), mats) # Spiked iron collar
			# 4 Articulated Legs
			var ll := Node3D.new(); ll.position = Vector3(-0.22, 0.56, 0.34); body.add_child(ll)
			_cyl(ll, 0.08, 0.055, 0.56, Vector3(0, -0.28, 0), fur, Vector3.ZERO, mats)
			var lr := Node3D.new(); lr.position = Vector3(0.22, 0.56, 0.34); body.add_child(lr)
			_cyl(lr, 0.08, 0.055, 0.56, Vector3(0, -0.28, 0), fur, Vector3.ZERO, mats)
			var bl := Node3D.new(); bl.position = Vector3(-0.22, 0.56, -0.36); body.add_child(bl)
			_cyl(bl, 0.09, 0.055, 0.56, Vector3(0, -0.28, 0), fur, Vector3.ZERO, mats)
			var br := Node3D.new(); br.position = Vector3(0.22, 0.56, -0.36); body.add_child(br)
			_cyl(br, 0.09, 0.055, 0.56, Vector3(0, -0.28, 0), fur, Vector3.ZERO, mats)
			res["leg_l"] = ll; res["leg_r"] = lr; res["leg_bl"] = bl; res["leg_br"] = br
			# Wolf/Hound Sculpted Snout + Ears + Fangs
			head_pivot.position = Vector3(0, 0.16, 0.54)
			_sphere(head_pivot, 0.21, Vector3(0, 0.04, 0.10), fur, Vector3(0.95, 0.90, 1.15), mats)
			_box(head_pivot, Vector3(0.20, 0.14, 0.34), Vector3(0, 0.01, 0.32), fur, Vector3.ZERO, mats) # Snout
			_prism(head_pivot, Vector3(0.08, 0.22, 0.10), Vector3(-0.14, 0.24, 0.04), fur, Vector3(-12, 0, 18), mats) # Ear L
			_prism(head_pivot, Vector3(0.08, 0.22, 0.10), Vector3(0.14, 0.24, 0.04), fur, Vector3(-12, 0, -18), mats) # Ear R
			_prism(head_pivot, Vector3(0.04, 0.10, 0.04), Vector3(-0.07, -0.08, 0.42), fang, Vector3(180, 0, 0), mats)
			_prism(head_pivot, Vector3(0.04, 0.10, 0.04), Vector3(0.07, -0.08, 0.42), fang, Vector3(180, 0, 0), mats)
			_slit_eyes(head_pivot, 0.10, 0.28, 0.085, 0.08, 0.034, Color(1.0, 0.92, 0.24), mats, 20.0)
			var tail := Node3D.new(); tail.position = Vector3(0, 0.08, -0.52); torso.add_child(tail)
			_cyl(tail, 0.03, 0.07, 0.54, Vector3(0, 0.12, -0.24), fur, Vector3(-62, 0, 0), mats)
			res["tail_pivot"] = tail
			arm_r.position = Vector3(0, 0.10, 0.58)

		"prison_jailer":
			var moss_iron := _mat(Color(0.30, 0.40, 0.32), 0.48, 0.72, Color.BLACK, 0.0, 0.25)
			var rust := _mat(Color(0.40, 0.28, 0.20), 0.54, 0.74)
			var lantern := _mat(Color(0.48, 1.0, 0.78), 0.12, 0.0, Color(0.38, 0.98, 0.74), 3.6)
			res["leg_l"] = _build_biped_leg(body, Vector3(-0.19, 0.76, 0), moss_iron, rust, rust, 1.04, 0.125, mats)
			res["leg_r"] = _build_biped_leg(body, Vector3(0.19, 0.76, 0), moss_iron, rust, rust, 1.04, 0.125, mats)
			torso.position = Vector3(0, 0.76, 0)
			_cyl(torso, 0.40, 0.28, 0.78, Vector3(0, 0.42, 0), moss_iron, Vector3.ZERO, mats)
			_box(torso, Vector3(0.62, 0.12, 0.42), Vector3(0, 0.10, 0), rust, Vector3.ZERO, mats)
			head_pivot.position = Vector3(0, 0.86, 0.02)
			_cyl(head_pivot, 0.21, 0.24, 0.42, Vector3(0, 0.18, 0), moss_iron, Vector3.ZERO, mats)
			_prism(head_pivot, Vector3(0.46, 0.18, 0.46), Vector3(0, 0.42, 0), rust, Vector3.ZERO, mats) # Iron cap
			_slit_eyes(head_pivot, 0.20, 0.22, 0.072, 0.085, 0.032, Color(0.50, 1.0, 0.78), mats, 16.0)
			arm_l.position = Vector3(-0.46, 0.70, 0.04)
			_build_arm_base(arm_l, -1.0, moss_iron, moss_iron, rust, 0.10, 0.66, mats, true)
			# Hanging Soul-Reveal Lantern
			_cyl(arm_l, 0.02, 0.02, 0.22, Vector3(-0.08, -0.62, 0.28), rust, Vector3.ZERO, mats)
			_cyl(arm_l, 0.13, 0.11, 0.28, Vector3(-0.08, -0.84, 0.28), lantern, Vector3.ZERO, mats, 6)
			_torus(arm_l, 0.11, 0.15, Vector3(-0.08, -0.70, 0.28), rust, Vector3.ZERO, mats)
			_torus(arm_l, 0.10, 0.14, Vector3(-0.08, -0.98, 0.28), rust, Vector3.ZERO, mats)
			arm_r.position = Vector3(0.46, 0.70, 0.04)
			_build_arm_base(arm_r, 1.0, moss_iron, moss_iron, rust, 0.10, 0.66, mats, true)
			_build_halberd(arm_r, Vector3(0.08, -0.52, 0.28), Vector3(22, 0, 0), 1.95, rust, moss_iron, lantern, mats)

		"boss_warden":
			var plate := _mat(Color(0.22, 0.24, 0.26), 0.40, 0.84, Color.BLACK, 0.0, 0.30)
			var rust := _mat(Color(0.46, 0.30, 0.20), 0.50, 0.76)
			var moss := _mat(Color(0.24, 0.40, 0.24), 0.88)
			var soul_glow := _mat(Color(0.42, 1.0, 0.84), 0.12, 0.0, Color(0.32, 0.98, 0.82), 3.8)
			res["leg_l"] = _build_biped_leg(body, Vector3(-0.28, 0.88, 0), plate, plate, rust, 1.22, 0.18, mats)
			res["leg_r"] = _build_biped_leg(body, Vector3(0.28, 0.88, 0), plate, plate, rust, 1.22, 0.18, mats)
			torso.position = Vector3(0, 0.88, 0)
			_cyl(torso, 0.60, 0.42, 1.04, Vector3(0, 0.54, 0), plate, Vector3(8, 0, 0), mats)
			_box(torso, Vector3(0.86, 0.56, 0.56), Vector3(0, 0.68, 0.08), plate, Vector3.ZERO, mats)
			# Crossed iron chains over chest + moss patch
			_box(torso, Vector3(0.92, 0.10, 0.62), Vector3(0, 0.64, 0.08), rust, Vector3(0, 0, 24), mats)
			_box(torso, Vector3(0.92, 0.10, 0.62), Vector3(0, 0.64, 0.08), rust, Vector3(0, 0, -24), mats)
			_sphere(torso, 0.26, Vector3(-0.32, 0.98, -0.10), moss, Vector3(1.2, 0.55, 1.0), mats)
			# Towering Iron Gibbet Soul-Cage Mounted Behind Back
			_cyl(torso, 0.055, 0.065, 1.25, Vector3(-0.26, 1.48, -0.34), rust, Vector3(-8, 0, 0), mats)
			_box(torso, Vector3(0.10, 0.10, 0.56), Vector3(-0.26, 2.08, -0.14), rust, Vector3.ZERO, mats)
			var cage_halo := Node3D.new()
			cage_halo.position = Vector3(-0.26, 1.66, 0.08)
			torso.add_child(cage_halo)
			_sphere(cage_halo, 0.20, Vector3.ZERO, soul_glow, Vector3(0.9, 1.15, 0.9), mats)
			_torus(cage_halo, 0.25, 0.30, Vector3(0, 0.24, 0), rust, Vector3.ZERO, mats)
			_torus(cage_halo, 0.25, 0.30, Vector3(0, -0.24, 0), rust, Vector3.ZERO, mats)
			for bi in range(4):
				var ba: float = (float(bi) / 4.0) * TAU
				_cyl(cage_halo, 0.025, 0.025, 0.52, Vector3(cos(ba) * 0.27, 0, sin(ba) * 0.27), rust, Vector3.ZERO, mats)
			res["halo_node"] = cage_halo
			# Executioner Iron-Barred Greathelm
			head_pivot.position = Vector3(0, 1.08, 0.12)
			_cyl(head_pivot, 0.26, 0.30, 0.50, Vector3(0, 0.22, 0), plate, Vector3.ZERO, mats)
			_box(head_pivot, Vector3(0.46, 0.10, 0.14), Vector3(0, 0.34, 0.24), rust, Vector3.ZERO, mats)
			_slit_eyes(head_pivot, 0.24, 0.28, 0.095, 0.12, 0.042, Color(0.45, 1.0, 0.86), mats, 20.0)
			# Colossal Arms & Spiked Chain-Flail
			arm_l.position = Vector3(-0.68, 0.88, 0.06)
			_build_arm_base(arm_l, -1.0, plate, plate, rust, 0.17, 0.88, mats, true)
			arm_r.position = Vector3(0.68, 0.88, 0.06)
			_build_arm_base(arm_r, 1.0, plate, plate, rust, 0.17, 0.88, mats, true)
			_cyl(arm_r, 0.055, 0.055, 0.95, Vector3(0.08, -0.78, 0.42), rust, Vector3(48, 0, 0), mats)
			var mace_center := Vector3(0.08, -1.16, 0.82)
			_sphere(arm_r, 0.38, mace_center, plate, Vector3.ONE, mats)
			for si in range(6):
				var sa: float = (float(si) / 6.0) * TAU
				_prism(arm_r, Vector3(0.11, 0.28, 0.11), mace_center + Vector3(cos(sa) * 0.38, 0, sin(sa) * 0.38), rust, Vector3(0, 0, -rad_to_deg(sa) + 90.0), mats)
			charge_anchor.position = Vector3(0.45, 1.65, 0.90)

		# =====================================================================
		# ZONE 4 (BÃI 3 ~500 HP — TÀNG KIM & MỎ KHO BÁU)
		# =====================================================================
		"mine_goblin":
			var g_skin := _mat(Color(0.32, 0.56, 0.22), 0.76, 0.0, Color.BLACK, 0.0, 0.22)
			var vest := _mat(Color(0.38, 0.26, 0.16), 0.86)
			var gold := _mat(Color(1.0, 0.82, 0.16), 0.20, 0.90, Color(0.95, 0.72, 0.10), 1.0)
			var helm := _mat(Color(0.68, 0.50, 0.22), 0.36, 0.80)
			var dyn := _mat(Color(0.90, 0.16, 0.12), 0.62)
			var flame := _mat(Color(1.0, 0.88, 0.26), 0.10, 0.0, Color(1.0, 0.72, 0.12), 3.8)
			res["leg_l"] = _build_biped_leg(body, Vector3(-0.14, 0.48, 0), g_skin, vest, vest, 0.68, 0.085, mats)
			res["leg_r"] = _build_biped_leg(body, Vector3(0.14, 0.48, 0), g_skin, vest, vest, 0.68, 0.085, mats)
			torso.position = Vector3(0, 0.48, 0)
			_cyl(torso, 0.26, 0.22, 0.54, Vector3(0, 0.28, 0.04), vest, Vector3(12, 0, 0), mats)
			# Overflowing Gold-Ore Backpack
			_box(torso, Vector3(0.46, 0.46, 0.30), Vector3(0, 0.36, -0.28), vest, Vector3.ZERO, mats)
			for gx in [-0.12, 0.0, 0.12]:
				_prism(torso, Vector3(0.16, 0.24, 0.16), Vector3(gx, 0.66, -0.26), gold, Vector3(12, gx * 80.0, 0), mats)
			head_pivot.position = Vector3(0, 0.60, 0.08)
			_sphere(head_pivot, 0.22, Vector3(0, 0.14, 0), g_skin, Vector3(1.05, 0.95, 1.05), mats)
			_prism(head_pivot, Vector3(0.08, 0.26, 0.08), Vector3(-0.26, 0.18, 0), g_skin, Vector3(0, 0, 72), mats) # Pointed Goblin Ear L
			_prism(head_pivot, Vector3(0.08, 0.26, 0.08), Vector3(0.26, 0.18, 0), g_skin, Vector3(0, 0, -72), mats) # Pointed Goblin Ear R
			_sphere(head_pivot, 0.25, Vector3(0, 0.28, 0), helm, Vector3(1.12, 0.56, 1.12), mats) # Brass Mining Helmet
			_cyl(head_pivot, 0.035, 0.04, 0.16, Vector3(0, 0.44, 0.10), flame, Vector3.ZERO, mats) # Candle flame
			_slit_eyes(head_pivot, 0.15, 0.22, 0.08, 0.085, 0.038, Color(1.0, 0.92, 0.20), mats, 22.0)
			arm_l.position = Vector3(-0.30, 0.48, 0.06)
			_build_arm_base(arm_l, -1.0, g_skin, vest, vest, 0.075, 0.46, mats, false)
			_cyl(arm_l, 0.08, 0.08, 0.30, Vector3(-0.04, -0.40, 0.22), dyn, Vector3(32, 0, 0), mats) # Dynamite bundle
			_sphere(arm_l, 0.055, Vector3(-0.04, -0.24, 0.32), flame, Vector3.ONE, mats)
			arm_r.position = Vector3(0.30, 0.48, 0.06)
			_build_arm_base(arm_r, 1.0, g_skin, vest, vest, 0.075, 0.46, mats, false)
			_cyl(arm_r, 0.035, 0.035, 0.88, Vector3(0.04, -0.20, 0.26), vest, Vector3(34, 0, 0), mats)
			_prism(arm_r, Vector3(0.56, 0.12, 0.12), Vector3(0.04, 0.16, 0.46), _mat(Color(0.72, 0.76, 0.80), 0.28, 0.88), Vector3(0, 0, 0), mats)

		"mine_scorpion":
			res["quadruped"] = true
			var chitin := _mat(Color(0.24, 0.22, 0.22), 0.48, 0.42, Color.BLACK, 0.0, 0.28)
			var gold_cry := _mat(Color(1.0, 0.82, 0.14), 0.18, 0.86, Color(1.0, 0.72, 0.08), 1.8)
			torso.position = Vector3(0, 0.44, 0)
			# Segmented armored carapace
			_sphere(torso, 0.42, Vector3(0, 0.06, 0.04), chitin, Vector3(1.15, 0.62, 1.48), mats)
			for z_off in [-0.26, 0.02, 0.28]:
				_prism(torso, Vector3(0.18, 0.38, 0.18), Vector3(0, 0.38, z_off), gold_cry, Vector3(0, 45, 0), mats)
				_prism(torso, Vector3(0.12, 0.24, 0.12), Vector3(-0.24, 0.26, z_off), gold_cry, Vector3(0, 0, 32), mats)
				_prism(torso, Vector3(0.12, 0.24, 0.12), Vector3(0.24, 0.26, z_off), gold_cry, Vector3(0, 0, -32), mats)
			# 4 Articulated Insectoid Legs
			var ll := Node3D.new(); ll.position = Vector3(-0.38, 0.38, 0.26); body.add_child(ll)
			_cyl(ll, 0.06, 0.03, 0.55, Vector3(-0.14, -0.18, 0), chitin, Vector3(0, 0, -34), mats)
			var lr := Node3D.new(); lr.position = Vector3(0.38, 0.38, 0.26); body.add_child(lr)
			_cyl(lr, 0.06, 0.03, 0.55, Vector3(0.14, -0.18, 0), chitin, Vector3(0, 0, 34), mats)
			var bl := Node3D.new(); bl.position = Vector3(-0.38, 0.38, -0.26); body.add_child(bl)
			_cyl(bl, 0.06, 0.03, 0.55, Vector3(-0.14, -0.18, 0), chitin, Vector3(0, 0, -34), mats)
			var br := Node3D.new(); br.position = Vector3(0.38, 0.38, -0.26); body.add_child(br)
			_cyl(br, 0.06, 0.03, 0.55, Vector3(0.14, -0.18, 0), chitin, Vector3(0, 0, 34), mats)
			res["leg_l"] = ll; res["leg_r"] = lr; res["leg_bl"] = bl; res["leg_br"] = br
			# Articulated Arched Scorpion Tail + Glowing Gold Stinger
			var tail := Node3D.new(); tail.position = Vector3(0, 0.18, -0.50); torso.add_child(tail)
			_cap(tail, 0.15, 0.62, Vector3(0, 0.28, -0.18), chitin, Vector3(-34, 0, 0), mats)
			_cap(tail, 0.12, 0.58, Vector3(0, 0.72, -0.04), chitin, Vector3(28, 0, 0), mats)
			_prism(tail, Vector3(0.16, 0.42, 0.16), Vector3(0, 0.94, 0.28), gold_cry, Vector3(74, 0, 0), mats)
			res["tail_pivot"] = tail
			# Twin Articulated Pincer Claws
			arm_l.position = Vector3(-0.42, 0.04, 0.42)
			_box(arm_l, Vector3(0.24, 0.16, 0.54), Vector3(-0.10, 0, 0.26), chitin, Vector3(0, -24, 0), mats)
			_prism(arm_l, Vector3(0.14, 0.30, 0.14), Vector3(-0.16, 0, 0.56), gold_cry, Vector3(90, -24, 0), mats)
			arm_r.position = Vector3(0.42, 0.04, 0.42)
			_box(arm_r, Vector3(0.24, 0.16, 0.54), Vector3(0.10, 0, 0.26), chitin, Vector3(0, 24, 0), mats)
			_prism(arm_r, Vector3(0.14, 0.30, 0.14), Vector3(0.16, 0, 0.56), gold_cry, Vector3(90, 24, 0), mats)
			head_pivot.position = Vector3(0, 0.08, 0.54)
			_slit_eyes(head_pivot, 0.06, 0.10, 0.11, 0.085, 0.036, Color(1.0, 0.80, 0.12), mats, 18.0)

		"mine_molten_miner":
			var basalt := _mat(Color(0.20, 0.19, 0.21), 0.72, 0.12, Color.BLACK, 0.0, 0.25)
			var magma := _mat(Color(1.0, 0.46, 0.04), 0.14, 0.0, Color(1.0, 0.42, 0.04), 3.6)
			var apron := _mat(Color(0.40, 0.26, 0.16), 0.86)
			var steel := _mat(Color(0.56, 0.58, 0.62), 0.34, 0.82)
			res["leg_l"] = _build_biped_leg(body, Vector3(-0.21, 0.78, 0), basalt, basalt, magma, 1.06, 0.14, mats)
			res["leg_r"] = _build_biped_leg(body, Vector3(0.21, 0.78, 0), basalt, basalt, magma, 1.06, 0.14, mats)
			torso.position = Vector3(0, 0.78, 0)
			_cyl(torso, 0.46, 0.34, 0.88, Vector3(0, 0.46, 0), basalt, Vector3.ZERO, mats)
			_box(torso, Vector3(0.52, 0.64, 0.46), Vector3(0, 0.26, 0.08), apron, Vector3.ZERO, mats)
			_torus(torso, 0.34, 0.44, Vector3(0, 0.64, 0), magma, Vector3(8, 0, 10), mats) # Glowing volcanic chest crack
			head_pivot.position = Vector3(0, 0.94, 0.06)
			_sphere(head_pivot, 0.23, Vector3(0, 0.16, 0), basalt, Vector3(1.05, 1.0, 1.05), mats)
			_prism(head_pivot, Vector3(0.24, 0.28, 0.24), Vector3(0, 0.38, -0.04), magma, Vector3(-16, 45, 0), mats) # Crystal crest
			_slit_eyes(head_pivot, 0.18, 0.22, 0.08, 0.095, 0.038, Color(1.0, 0.56, 0.06), mats, 20.0)
			arm_l.position = Vector3(-0.52, 0.76, 0.04)
			_build_arm_base(arm_l, -1.0, basalt, basalt, magma, 0.125, 0.70, mats, true)
			arm_r.position = Vector3(0.52, 0.76, 0.04)
			_build_arm_base(arm_r, 1.0, basalt, basalt, magma, 0.125, 0.70, mats, true)
			_cyl(arm_r, 0.045, 0.045, 1.48, Vector3(0.08, -0.22, 0.38), apron, Vector3(38, 0, 0), mats)
			_box(arm_r, Vector3(0.38, 0.36, 0.58), Vector3(0.08, 0.26, 0.80), steel, Vector3(38, 0, 0), mats)
			_box(arm_r, Vector3(0.40, 0.14, 0.60), Vector3(0.08, 0.26, 0.80), magma, Vector3(38, 0, 0), mats)

		"boss_magma_colossus":
			var basalt := _mat(Color(0.14, 0.14, 0.17), 0.72, 0.18, Color.BLACK, 0.0, 0.32)
			var rock_hi := _mat(Color(0.25, 0.24, 0.28), 0.68, 0.22)
			var magma := _mat(Color(1.0, 0.42, 0.04), 0.12, 0.0, Color(1.0, 0.38, 0.02), 4.0)
			var gold_cry := _mat(Color(1.0, 0.84, 0.16), 0.16, 0.88, Color(1.0, 0.72, 0.08), 1.9)
			var chest_wood := _mat(Color(0.46, 0.28, 0.12), 0.72)
			var rail_iron := _mat(Color(0.46, 0.48, 0.52), 0.36, 0.86)
			res["leg_l"] = _build_biped_leg(body, Vector3(-0.38, 0.94, 0), basalt, rock_hi, magma, 1.28, 0.24, mats)
			res["leg_r"] = _build_biped_leg(body, Vector3(0.38, 0.94, 0), basalt, rock_hi, magma, 1.28, 0.24, mats)
			torso.position = Vector3(0, 0.94, 0)
			# Sculpted V-shaped jagged obsidian boulder torso (NOT a flat cube!)
			_cyl(torso, 0.78, 0.46, 1.18, Vector3(0, 0.62, 0), basalt, Vector3(8, 0, 0), mats, 7)
			_sphere(torso, 0.48, Vector3(0, 0.68, 0.28), magma, Vector3(1.05, 1.10, 0.65), mats) # Molten Core
			# Layered Jagged Basalt Rib-Plates over Molten Core
			for ry in [0.42, 0.66, 0.90]:
				_box(torso, Vector3(0.36, 0.14, 0.24), Vector3(-0.34, ry, 0.44), rock_hi, Vector3(0, -18, 14), mats)
				_box(torso, Vector3(0.36, 0.14, 0.24), Vector3(0.34, ry, 0.44), rock_hi, Vector3(0, 18, -14), mats)
			# Gold Crystal Spires + Embedded Treasure Chest + Bent Mine Rails on Back
			for x_s in [-0.72, -0.44, 0.44, 0.72]:
				var tilt: float = 28.0 if x_s < 0.0 else -28.0
				_prism(torso, Vector3(0.28, 0.86, 0.28), Vector3(x_s, 1.48, -0.06), gold_cry, Vector3(-12, 45, tilt), mats)
			_box(torso, Vector3(0.68, 0.44, 0.44), Vector3(0.30, 1.42, -0.40), chest_wood, Vector3(-22, 16, -8), mats)
			_box(torso, Vector3(0.72, 0.10, 0.48), Vector3(0.30, 1.56, -0.40), gold_cry, Vector3(-22, 16, -8), mats)
			_box(torso, Vector3(0.08, 0.96, 0.08), Vector3(-0.36, 1.50, -0.36), rail_iron, Vector3(-26, 0, 22), mats)
			_box(torso, Vector3(0.08, 0.96, 0.08), Vector3(-0.14, 1.50, -0.36), rail_iron, Vector3(-26, 0, 22), mats)
			# Orbiting Glowing Gold & Magma Shards
			var halo := Node3D.new(); halo.position = Vector3(0, 1.25, 0); torso.add_child(halo)
			for i in range(5):
				var a: float = (float(i) / 5.0) * TAU
				_prism(halo, Vector3(0.16, 0.32, 0.16), Vector3(cos(a) * 1.25, sin(a * 2.0) * 0.22, sin(a) * 1.25), gold_cry, Vector3(24, rad_to_deg(a), 0), mats)
			res["halo_node"] = halo
			# Fierce Horned Volcanic Skull (NO smiley box!)
			head_pivot.position = Vector3(0, 1.18, 0.22)
			_cyl(head_pivot, 0.30, 0.36, 0.46, Vector3(0, 0.22, 0), basalt, Vector3(10, 0, 0), mats, 6)
			_prism(head_pivot, Vector3(0.56, 0.20, 0.36), Vector3(0, 0.44, 0.12), rock_hi, Vector3(18, 0, 0), mats) # Heavy angular brow
			_prism(head_pivot, Vector3(0.18, 0.54, 0.18), Vector3(-0.28, 0.56, -0.02), gold_cry, Vector3(-18, 0, 32), mats) # Horn L
			_prism(head_pivot, Vector3(0.18, 0.54, 0.18), Vector3(0.28, 0.56, -0.02), gold_cry, Vector3(-18, 0, -32), mats) # Horn R
			_slit_eyes(head_pivot, 0.28, 0.34, 0.115, 0.14, 0.048, Color(1.0, 0.72, 0.08), mats, 22.0)
			# Jagged volcanic lower fangs
			for fx in [-0.12, 0.0, 0.12]:
				_prism(head_pivot, Vector3(0.08, 0.14, 0.08), Vector3(fx, 0.08, 0.34), magma, Vector3(0, 0, 0), mats)
			# Colossal Articulated Molten Boulder Arms & Knuckles
			arm_l.position = Vector3(-0.88, 0.96, 0.08)
			_build_arm_base(arm_l, -1.0, basalt, rock_hi, magma, 0.24, 1.05, mats, true)
			_box(arm_l, Vector3(0.48, 0.48, 0.50), Vector3(-0.08, -0.96, 0.32), basalt, Vector3(14, 0, 0), mats)
			_box(arm_l, Vector3(0.52, 0.20, 0.54), Vector3(-0.08, -1.06, 0.36), magma, Vector3(14, 0, 0), mats)
			arm_r.position = Vector3(0.88, 0.96, 0.08)
			_build_arm_base(arm_r, 1.0, basalt, rock_hi, magma, 0.24, 1.05, mats, true)
			_box(arm_r, Vector3(0.48, 0.48, 0.50), Vector3(0.08, -0.96, 0.32), basalt, Vector3(14, 0, 0), mats)
			_box(arm_r, Vector3(0.52, 0.20, 0.54), Vector3(0.08, -1.06, 0.36), magma, Vector3(14, 0, 0), mats)
			charge_anchor.position = Vector3(0.0, 1.75, 0.95)

		# =====================================================================
		# ZONE 1 (BÃI 4 ~800 HP — BỘ LẠC & DI TÍCH RỒNG)
		# =====================================================================
		"tribal_warrior":
			var skin := _mat(Color(0.62, 0.44, 0.32), 0.74)
			var fur := _mat(Color(0.38, 0.28, 0.18), 0.90)
			var bone := _mat(Color(0.86, 0.82, 0.72), 0.62)
			var teal := _mat(Color(0.16, 0.96, 0.86), 0.14, 0.0, Color(0.12, 0.96, 0.86), 3.4)
			res["leg_l"] = _build_biped_leg(body, Vector3(-0.16, 0.72, 0), skin, fur, bone, 1.0, 0.105, mats)
			res["leg_r"] = _build_biped_leg(body, Vector3(0.16, 0.72, 0), skin, fur, bone, 1.0, 0.105, mats)
			torso.position = Vector3(0, 0.72, 0)
			_cyl(torso, 0.33, 0.23, 0.72, Vector3(0, 0.38, 0), skin, Vector3.ZERO, mats)
			_torus(torso, 0.26, 0.38, Vector3(0, 0.66, 0), fur, Vector3(8, 0, 0), mats) # Wolf-fur mantle
			_box(torso, Vector3(0.46, 0.18, 0.34), Vector3(0, 0.12, 0), fur, Vector3.ZERO, mats)
			head_pivot.position = Vector3(0, 0.78, 0.04)
			_sphere(head_pivot, 0.21, Vector3(0, 0.14, 0), bone, Vector3(0.95, 1.08, 1.12), mats) # Beast Skull Mask
			_prism(head_pivot, Vector3(0.09, 0.38, 0.09), Vector3(-0.19, 0.34, -0.02), bone, Vector3(-14, 0, 28), mats)
			_prism(head_pivot, Vector3(0.09, 0.38, 0.09), Vector3(0.19, 0.34, -0.02), bone, Vector3(-14, 0, -28), mats)
			_slit_eyes(head_pivot, 0.16, 0.23, 0.072, 0.085, 0.034, Color(0.18, 1.0, 0.90), mats, 20.0)
			arm_l.position = Vector3(-0.38, 0.64, 0.04)
			_build_arm_base(arm_l, -1.0, skin, fur, bone, 0.09, 0.60, mats, true)
			_cyl(arm_l, 0.34, 0.34, 0.08, Vector3(-0.14, -0.32, 0.24), bone, Vector3(90, 0, 22), mats) # Bone Buckler
			_sphere(arm_l, 0.11, Vector3(-0.16, -0.32, 0.28), teal, Vector3.ONE, mats)
			arm_r.position = Vector3(0.38, 0.64, 0.04)
			_build_arm_base(arm_r, 1.0, skin, fur, bone, 0.09, 0.60, mats, true)
			_cyl(arm_r, 0.035, 0.038, 1.92, Vector3(0.06, -0.18, 0.30), fur, Vector3(32, 0, 0), mats)
			_prism(arm_r, Vector3(0.14, 0.42, 0.14), Vector3(0.06, 0.66, 0.82), teal, Vector3(32, 0, 0), mats) # Jade Spearhead

		"tribal_shaman":
			var robe := _mat(Color(0.28, 0.22, 0.18), 0.88)
			var fur := _mat(Color(0.46, 0.34, 0.22), 0.90)
			var bone := _mat(Color(0.86, 0.82, 0.72), 0.62)
			var jade := _mat(Color(0.16, 0.98, 0.86), 0.12, 0.0, Color(0.12, 0.98, 0.86), 3.6)
			res["leg_l"] = _build_biped_leg(body, Vector3(-0.14, 0.56, 0), robe, fur, fur, 0.80, 0.085, mats)
			res["leg_r"] = _build_biped_leg(body, Vector3(0.14, 0.56, 0), robe, fur, fur, 0.80, 0.085, mats)
			torso.position = Vector3(0, 0.56, 0)
			_cyl(torso, 0.26, 0.44, 0.96, Vector3(0, 0.34, 0), robe, Vector3.ZERO, mats)
			_sphere(torso, 0.40, Vector3(0, 0.78, 0), fur, Vector3(1.15, 0.52, 0.95), mats) # Feather/fur mantle
			head_pivot.position = Vector3(0, 0.94, 0.04)
			_sphere(head_pivot, 0.21, Vector3(0, 0.14, 0), bone, Vector3(0.95, 1.05, 1.0), mats)
			# Antler Headdress
			for s_ant in [-1.0, 1.0]:
				_cyl(head_pivot, 0.02, 0.055, 0.48, Vector3(s_ant * 0.22, 0.38, -0.02), bone, Vector3(-12, 0, -s_ant * 34.0), mats)
				_cyl(head_pivot, 0.015, 0.035, 0.26, Vector3(s_ant * 0.36, 0.48, 0.02), bone, Vector3(10, 0, -s_ant * 12.0), mats)
			_slit_eyes(head_pivot, 0.16, 0.20, 0.068, 0.08, 0.034, Color(0.20, 1.0, 0.92), mats, 16.0)
			arm_l.position = Vector3(-0.36, 0.74, 0.04)
			_build_arm_base(arm_l, -1.0, robe, fur, bone, 0.08, 0.56, mats, true)
			arm_r.position = Vector3(0.36, 0.74, 0.04)
			_build_arm_base(arm_r, 1.0, robe, fur, bone, 0.08, 0.56, mats, true)
			# Orbiting Jade Totem Staff
			_cyl(arm_r, 0.038, 0.045, 2.05, Vector3(0.08, 0.05, 0.24), fur, Vector3(8, 0, 0), mats)
			_torus(arm_r, 0.18, 0.24, Vector3(0.08, 1.12, 0.38), bone, Vector3(0, 0, 0), mats)
			_prism(arm_r, Vector3(0.22, 0.38, 0.22), Vector3(0.08, 1.12, 0.38), jade, Vector3(0, 45, 0), mats)

		"tribal_golem":
			var moss_stone := _mat(Color(0.32, 0.42, 0.32), 0.78, 0.08, Color.BLACK, 0.0, 0.25)
			var dark_stone := _mat(Color(0.22, 0.26, 0.24), 0.76)
			var rune_cyan := _mat(Color(0.14, 0.98, 0.88), 0.12, 0.0, Color(0.12, 0.98, 0.86), 3.8)
			res["leg_l"] = _build_biped_leg(body, Vector3(-0.30, 0.76, 0), moss_stone, dark_stone, rune_cyan, 1.04, 0.17, mats)
			res["leg_r"] = _build_biped_leg(body, Vector3(0.30, 0.76, 0), moss_stone, dark_stone, rune_cyan, 1.04, 0.17, mats)
			torso.position = Vector3(0, 0.76, 0)
			_cyl(torso, 0.58, 0.38, 0.94, Vector3(0, 0.48, 0), moss_stone, Vector3.ZERO, mats, 6)
			_torus(torso, 0.18, 0.26, Vector3(0, 0.52, 0.44), rune_cyan, Vector3(90, 0, 0), mats) # Glowing Rune Ring Chest
			_sphere(torso, 0.15, Vector3(0, 0.52, 0.44), rune_cyan, Vector3.ONE, mats)
			head_pivot.position = Vector3(0, 0.98, 0.08)
			_cyl(head_pivot, 0.20, 0.24, 0.34, Vector3(0, 0.16, 0), dark_stone, Vector3.ZERO, mats, 6)
			_slit_eyes(head_pivot, 0.18, 0.22, 0.085, 0.10, 0.038, Color(0.16, 1.0, 0.92), mats, 14.0)
			arm_l.position = Vector3(-0.68, 0.78, 0.04)
			_build_arm_base(arm_l, -1.0, dark_stone, moss_stone, rune_cyan, 0.165, 0.82, mats, true)
			arm_r.position = Vector3(0.68, 0.78, 0.04)
			_build_arm_base(arm_r, 1.0, dark_stone, moss_stone, rune_cyan, 0.165, 0.82, mats, true)

		"boss_ancient_wyrm":
			res["quadruped"] = true
			var scale_stone := _mat(Color(0.20, 0.34, 0.32), 0.52, 0.26, Color.BLACK, 0.0, 0.35)
			var dark_scale := _mat(Color(0.14, 0.22, 0.22), 0.58, 0.22)
			var moss_ridge := _mat(Color(0.30, 0.54, 0.26), 0.84)
			var belly := _mat(Color(0.56, 0.60, 0.44), 0.68)
			var wing_bone := _mat(Color(0.24, 0.28, 0.26), 0.55)
			var wing_mem := _mat(Color(0.34, 0.28, 0.22), 0.80)
			var rune_jade := _mat(Color(0.10, 0.92, 0.80), 0.14, 0.0, Color(0.08, 0.92, 0.80), 2.3)

			torso.position = Vector3(0, 1.12, 0)
			# Sculpted Muscular Dragon Torso + Armored Belly + Glowing Jade Rune Chest
			_cap(torso, 0.54, 1.92, Vector3(0, 0.06, -0.06), scale_stone, Vector3(74, 0, 0), mats)
			_cyl(torso, 0.46, 0.56, 1.05, Vector3(0, 0.12, 0.32), belly, Vector3(68, 0, 0), mats)
			for rz in [-0.08, 0.22, 0.50]:
				_prism(torso, Vector3(0.36, 0.18, 0.14), Vector3(0, 0.08, rz + 0.36), rune_jade, Vector3(-18, 0, 0), mats)
			# Jagged Mossy Dorsal Spine Crest
			for z_sp in [-0.75, -0.40, -0.05, 0.30]:
				_prism(torso, Vector3(0.20, 0.46, 0.24), Vector3(0, 0.62, z_sp), moss_ridge, Vector3(-24, 0, 0), mats)

			# Articulated 4 Clawed Dragon Limbs
			for idx in range(4):
				var lx: float = -0.50 if (idx % 2 == 0) else 0.50
				var lz: float = 0.44 if (idx < 2) else -0.58
				var leg := Node3D.new()
				leg.position = Vector3(lx, 0.96, lz)
				body.add_child(leg)
				_cyl(leg, 0.22, 0.16, 0.52, Vector3(0, -0.24, 0.04), scale_stone, Vector3(14, 0, 0), mats)
				_cyl(leg, 0.15, 0.12, 0.52, Vector3(0, -0.68, -0.04), dark_scale, Vector3(-12, 0, 0), mats)
				_box(leg, Vector3(0.34, 0.12, 0.42), Vector3(0, -0.92, 0.12), dark_scale, Vector3.ZERO, mats)
				for cx in [-0.11, 0.0, 0.11]:
					_prism(leg, Vector3(0.07, 0.18, 0.08), Vector3(cx, -0.92, 0.34), wing_bone, Vector3(84, 0, 0), mats)
				if idx == 0:
					res["leg_l"] = leg
				elif idx == 1:
					res["leg_r"] = leg
				elif idx == 2:
					res["leg_bl"] = leg
				else:
					res["leg_br"] = leg

			# S-Curved Articulated Dragon Neck + Fierce Tapered Draconic Head (NOT a flat box!)
			head_pivot.position = Vector3(0, 0.46, 0.58)
			_cyl(head_pivot, 0.24, 0.34, 0.96, Vector3(0, 0.42, 0.08), scale_stone, Vector3(24, 0, 0), mats) # Arched Neck
			_prism(head_pivot, Vector3(0.16, 0.32, 0.20), Vector3(0, 0.56, -0.14), moss_ridge, Vector3(-36, 0, 0), mats)
			# Sculpted Tapered Snout + Cheek Fins + Lower Jaw + Glowing Jade Breath Maw
			_cyl(head_pivot, 0.16, 0.30, 0.88, Vector3(0, 0.96, 0.56), scale_stone, Vector3(88, 0, 0), mats, 6) # Tapered Snout
			_prism(head_pivot, Vector3(0.46, 0.24, 0.54), Vector3(0, 1.12, 0.42), dark_scale, Vector3(14, 0, 0), mats) # Brow Crest
			_cyl(head_pivot, 0.12, 0.22, 0.72, Vector3(0, 0.74, 0.56), dark_scale, Vector3(102, 0, 0), mats, 6) # Fanged Jaw
			_box(head_pivot, Vector3(0.24, 0.12, 0.48), Vector3(0, 0.84, 0.62), rune_jade, Vector3(6, 0, 0), mats) # Jade Flame Maw
			# Swept-back Crystalline Dragon Horns + Cheek Spikes
			_prism(head_pivot, Vector3(0.16, 0.88, 0.16), Vector3(-0.24, 1.42, 0.10), rune_jade, Vector3(-42, 0, 24), mats)
			_prism(head_pivot, Vector3(0.16, 0.88, 0.16), Vector3(0.24, 1.42, 0.10), rune_jade, Vector3(-42, 0, -24), mats)
			_prism(head_pivot, Vector3(0.12, 0.42, 0.12), Vector3(-0.32, 1.00, 0.22), dark_scale, Vector3(-56, 0, 48), mats)
			_prism(head_pivot, Vector3(0.12, 0.42, 0.12), Vector3(0.32, 1.00, 0.22), dark_scale, Vector3(-56, 0, -48), mats)
			_slit_eyes(head_pivot, 1.04, 0.72, 0.16, 0.14, 0.052, Color(0.18, 1.0, 0.92), mats, 24.0)

			# Articulated Segmented Whip-Tail with Jade Tail-Spade
			var tail := Node3D.new(); tail.position = Vector3(0, 0.04, -0.88); torso.add_child(tail)
			_cyl(tail, 0.16, 0.30, 1.25, Vector3(0, -0.14, -0.56), scale_stone, Vector3(-76, 0, 0), mats)
			_cyl(tail, 0.06, 0.16, 1.15, Vector3(0, -0.34, -1.62), dark_scale, Vector3(-86, 0, 0), mats)
			_prism(tail, Vector3(0.38, 0.56, 0.10), Vector3(0, -0.38, -2.30), rune_jade, Vector3(-88, 0, 0), mats)
			res["tail_pivot"] = tail

			# Dramatic 3-Ribbed Bat-Dragon Wings with Elbow Claws & Jade Rune Veins
			for side in [-1.0, 1.0]:
				var w := Node3D.new()
				w.position = Vector3(side * 0.44, 0.52, -0.02)
				torso.add_child(w)
				_cyl(w, 0.07, 0.10, 1.25, Vector3(side * 0.52, 0.42, -0.08), wing_bone, Vector3(0, 0, -side * 54.0), mats)
				_prism(w, Vector3(0.12, 0.30, 0.12), Vector3(side * 0.96, 0.84, 0.02), rune_jade, Vector3(16, 0, -side * 22.0), mats) # Wing claw
				_cyl(w, 0.045, 0.07, 1.50, Vector3(side * 1.56, 0.66, -0.22), wing_bone, Vector3(0, 0, -side * 82.0), mats)
				_cyl(w, 0.03, 0.045, 1.25, Vector3(side * 1.12, 0.28, -0.58), wing_bone, Vector3(-42, 0, -side * 68.0), mats)
				_box(w, Vector3(1.18, 0.045, 1.02), Vector3(side * 0.58, 0.26, -0.34), wing_mem, Vector3(18, side * 10.0, side * 26.0), mats)
				_box(w, Vector3(1.36, 0.04, 0.86), Vector3(side * 1.58, 0.44, -0.42), wing_mem, Vector3(12, side * 18.0, side * 12.0), mats)
				if side < 0.0:
					res["wing_l"] = w
				else:
					res["wing_r"] = w
			arm_r.position = Vector3(0, 1.15, 0.95)
			charge_anchor.position = Vector3(0, 1.38, 1.48)

		# =====================================================================
		# ZONE 3 (BÃI 5 ~1200 HP — GIÁO ĐƯỜNG HUYẾT SẮC)
		# =====================================================================
		"crimson_zealot":
			var crimson := _mat(Color(0.56, 0.10, 0.14), 0.80, 0.08, Color.BLACK, 0.0, 0.28)
			var gold := _mat(Color(0.80, 0.62, 0.24), 0.30, 0.84)
			var blood_em := _mat(Color(1.0, 0.14, 0.20), 0.12, 0.0, Color(1.0, 0.10, 0.16), 3.8)
			res["leg_l"] = _build_biped_leg(body, Vector3(-0.14, 0.58, 0), crimson, crimson, gold, 0.82, 0.085, mats)
			res["leg_r"] = _build_biped_leg(body, Vector3(0.14, 0.58, 0), crimson, crimson, gold, 0.82, 0.085, mats)
			torso.position = Vector3(0, 0.58, 0)
			_cyl(torso, 0.26, 0.44, 0.98, Vector3(0, 0.36, 0), crimson, Vector3.ZERO, mats)
			_box(torso, Vector3(0.14, 0.86, 0.44), Vector3(0, 0.38, 0.02), gold, Vector3.ZERO, mats) # Gold stole
			head_pivot.position = Vector3(0, 0.90, 0.02)
			_sphere(head_pivot, 0.18, Vector3(0, 0.12, 0.04), _mat(Color(0.05, 0.03, 0.04), 0.95), Vector3.ONE, mats)
			_cyl(head_pivot, 0.03, 0.29, 0.52, Vector3(0, 0.26, -0.02), crimson, Vector3(-14, 0, 0), mats) # Tall pointed cultist hood
			_slit_eyes(head_pivot, 0.14, 0.20, 0.062, 0.075, 0.032, Color(1.0, 0.16, 0.22), mats, 20.0)
			arm_l.position = Vector3(-0.34, 0.72, 0.04)
			_build_arm_base(arm_l, -1.0, crimson, crimson, gold, 0.08, 0.56, mats, true)
			_build_sword(arm_l, Vector3(-0.04, -0.46, 0.24), Vector3(72, 0, 8), 0.58, 0.07, _mat(Color(0.84, 0.82, 0.84), 0.22, 0.88), gold, blood_em, mats)
			arm_r.position = Vector3(0.34, 0.72, 0.04)
			_build_arm_base(arm_r, 1.0, crimson, crimson, gold, 0.08, 0.56, mats, true)
			_cyl(arm_r, 0.02, 0.02, 0.56, Vector3(0.06, -0.72, 0.28), gold, Vector3.ZERO, mats)
			_sphere(arm_r, 0.17, Vector3(0.06, -1.04, 0.28), blood_em, Vector3.ONE, mats)
			_torus(arm_r, 0.16, 0.21, Vector3(0.06, -1.04, 0.28), gold, Vector3(45, 0, 0), mats)

		"crimson_gargoyle":
			var slate := _mat(Color(0.28, 0.30, 0.35), 0.68, 0.18, Color.BLACK, 0.0, 0.28)
			var red_vein := _mat(Color(1.0, 0.14, 0.18), 0.14, 0.0, Color(1.0, 0.10, 0.16), 3.6)
			res["leg_l"] = _build_biped_leg(body, Vector3(-0.22, 0.66, -0.04), slate, slate, red_vein, 0.90, 0.11, mats)
			res["leg_r"] = _build_biped_leg(body, Vector3(0.22, 0.66, -0.04), slate, slate, red_vein, 0.90, 0.11, mats)
			torso.position = Vector3(0, 0.66, 0)
			_cap(torso, 0.34, 0.90, Vector3(0, 0.32, 0.08), slate, Vector3(30, 0, 0), mats)
			_prism(torso, Vector3(0.22, 0.44, 0.14), Vector3(0, 0.36, 0.34), red_vein, Vector3(28, 0, 0), mats)
			head_pivot.position = Vector3(0, 0.72, 0.26)
			_sphere(head_pivot, 0.22, Vector3(0, 0.12, 0.04), slate, Vector3(0.95, 1.0, 1.15), mats)
			_prism(head_pivot, Vector3(0.10, 0.42, 0.10), Vector3(-0.18, 0.36, -0.06), slate, Vector3(-28, 0, 26), mats)
			_prism(head_pivot, Vector3(0.10, 0.42, 0.10), Vector3(0.18, 0.36, -0.06), slate, Vector3(-28, 0, -26), mats)
			_slit_eyes(head_pivot, 0.14, 0.26, 0.08, 0.095, 0.038, Color(1.0, 0.12, 0.18), mats, 24.0)
			arm_l.position = Vector3(-0.38, 0.56, 0.14)
			_build_arm_base(arm_l, -1.0, slate, slate, red_vein, 0.10, 0.62, mats, false)
			arm_r.position = Vector3(0.38, 0.56, 0.14)
			_build_arm_base(arm_r, 1.0, slate, slate, red_vein, 0.10, 0.62, mats, false)
			# Sculpted Stone Bat Wings
			for side in [-1.0, 1.0]:
				var w := Node3D.new(); w.position = Vector3(side * 0.28, 0.54, -0.10); torso.add_child(w)
				_cyl(w, 0.045, 0.065, 1.15, Vector3(side * 0.48, 0.34, -0.10), slate, Vector3(0, 0, -side * 58.0), mats)
				_box(w, Vector3(1.18, 0.06, 0.76), Vector3(side * 0.62, 0.24, -0.18), slate, Vector3(22, side * 12.0, side * 26.0), mats)
				if side < 0.0:
					res["wing_l"] = w
				else:
					res["wing_r"] = w

		"crimson_templar":
			var black_iron := _mat(Color(0.16, 0.16, 0.20), 0.32, 0.88, Color.BLACK, 0.0, 0.32)
			var crimson := _mat(Color(0.72, 0.12, 0.16), 0.40, 0.52)
			var red_edge := _mat(Color(1.0, 0.16, 0.20), 0.14, 0.2, Color(1.0, 0.10, 0.16), 3.6)
			res["leg_l"] = _build_biped_leg(body, Vector3(-0.21, 0.82, 0), black_iron, black_iron, crimson, 1.12, 0.135, mats)
			res["leg_r"] = _build_biped_leg(body, Vector3(0.21, 0.82, 0), black_iron, black_iron, crimson, 1.12, 0.135, mats)
			torso.position = Vector3(0, 0.82, 0)
			_cyl(torso, 0.44, 0.30, 0.88, Vector3(0, 0.46, 0), black_iron, Vector3.ZERO, mats)
			_box(torso, Vector3(0.40, 0.74, 0.48), Vector3(0, 0.22, 0.02), crimson, Vector3.ZERO, mats)
			head_pivot.position = Vector3(0, 0.94, 0.02)
			_cyl(head_pivot, 0.21, 0.25, 0.46, Vector3(0, 0.20, 0), black_iron, Vector3.ZERO, mats)
			_prism(head_pivot, Vector3(0.12, 0.42, 0.48), Vector3(0, 0.50, -0.04), crimson, Vector3(-12, 0, 0), mats) # Plume
			_slit_eyes(head_pivot, 0.22, 0.24, 0.075, 0.095, 0.036, Color(1.0, 0.14, 0.18), mats, 20.0)
			arm_l.position = Vector3(-0.52, 0.76, 0.02)
			_build_arm_base(arm_l, -1.0, black_iron, black_iron, crimson, 0.12, 0.72, mats, true)
			arm_r.position = Vector3(0.52, 0.76, 0.02)
			_build_arm_base(arm_r, 1.0, black_iron, black_iron, crimson, 0.12, 0.72, mats, true)
			_build_sword(arm_r, Vector3(0.08, -0.58, 0.30), Vector3(36, 0, 0), 1.85, 0.18, black_iron, crimson, red_edge, mats)

		"boss_inquisitor":
			res["hover"] = true
			var robe := _mat(Color(0.50, 0.08, 0.12), 0.74, 0.10, Color.BLACK, 0.0, 0.35)
			var dark_iron := _mat(Color(0.14, 0.14, 0.18), 0.30, 0.90, Color.BLACK, 0.0, 0.34)
			var gold := _mat(Color(0.86, 0.66, 0.24), 0.26, 0.88)
			var porcelain := _mat(Color(0.80, 0.78, 0.80), 0.42, 0.15)
			var blood_aura := _mat(Color(1.0, 0.12, 0.18), 0.10, 0.0, Color(1.0, 0.08, 0.16), 4.2)

			torso.position = Vector3(0, 0.95, 0)
			# Flared Gothic Cathedral Robes + Floating Tattered Hem
			_cyl(torso, 0.34, 0.66, 1.58, Vector3(0, 0.18, 0), robe, Vector3.ZERO, mats)
			_box(torso, Vector3(0.24, 1.48, 0.62), Vector3(0, 0.20, 0.08), gold, Vector3.ZERO, mats) # Gold Cathedral Stole
			_box(torso, Vector3(1.18, 0.38, 0.54), Vector3(0, 0.86, 0), dark_iron, Vector3.ZERO, mats)
			# Gothic Iron Wing-Buttress Pauldrons
			for side in [-1.0, 1.0]:
				_prism(torso, Vector3(0.22, 0.74, 0.44), Vector3(side * 0.68, 1.14, -0.06), dark_iron, Vector3(-12, 0, -side * 24.0), mats)
				_prism(torso, Vector3(0.10, 0.56, 0.12), Vector3(side * 0.68, 1.24, 0.06), gold, Vector3(-12, 0, -side * 24.0), mats)
			var tail := Node3D.new(); tail.position = Vector3(0, 0.86, -0.32); torso.add_child(tail)
			_box(tail, Vector3(0.92, 1.56, 0.06), Vector3(0, -0.78, -0.10), robe, Vector3(12, 0, 0), mats)
			res["tail_pivot"] = tail
			# Porcelain Mask + Towering Spiked Iron & Gold Miter Crown
			head_pivot.position = Vector3(0, 1.06, 0.04)
			_sphere(head_pivot, 0.23, Vector3(0, 0.16, 0), porcelain, Vector3(0.92, 1.12, 0.98), mats)
			_cyl(head_pivot, 0.10, 0.25, 0.68, Vector3(0, 0.58, -0.02), dark_iron, Vector3(-6, 0, 0), mats, 6)
			_box(head_pivot, Vector3(0.08, 0.54, 0.08), Vector3(0, 0.64, 0.18), gold, Vector3.ZERO, mats)
			_box(head_pivot, Vector3(0.32, 0.08, 0.08), Vector3(0, 0.72, 0.18), gold, Vector3.ZERO, mats)
			_slit_eyes(head_pivot, 0.18, 0.23, 0.075, 0.10, 0.038, Color(1.0, 0.12, 0.20), mats, 22.0)
			# Spinning Crimson Stained-Glass Halo + 6 Blood Relics
			var halo := Node3D.new(); halo.position = Vector3(0, 1.44, -0.36); torso.add_child(halo)
			_torus(halo, 0.74, 0.86, Vector3.ZERO, blood_aura, Vector3(90, 0, 0), mats)
			_torus(halo, 0.52, 0.58, Vector3.ZERO, gold, Vector3(90, 0, 0), mats)
			for i in range(6):
				var a: float = (float(i) / 6.0) * TAU
				_prism(halo, Vector3(0.12, 0.36, 0.12), Vector3(cos(a) * 0.96, sin(a) * 0.96, 0), blood_aura, Vector3(0, 0, rad_to_deg(a) - 90.0), mats)
			res["halo_node"] = halo
			# Arms & Towering Blood-Reliquary Cross Staff
			arm_l.position = Vector3(-0.60, 0.78, 0.08)
			_build_arm_base(arm_l, -1.0, robe, dark_iron, gold, 0.11, 0.78, mats, true)
			arm_r.position = Vector3(0.60, 0.78, 0.08)
			_build_arm_base(arm_r, 1.0, robe, dark_iron, gold, 0.11, 0.78, mats, true)
			_cyl(arm_r, 0.045, 0.05, 2.75, Vector3(0.08, 0.08, 0.28), dark_iron, Vector3(12, 0, 0), mats)
			_box(arm_r, Vector3(0.14, 0.92, 0.14), Vector3(0.08, 1.54, 0.56), blood_aura, Vector3(12, 0, 0), mats)
			_box(arm_r, Vector3(0.68, 0.14, 0.14), Vector3(0.08, 1.66, 0.58), blood_aura, Vector3(12, 0, 0), mats)
			_torus(arm_r, 0.24, 0.30, Vector3(0.08, 1.64, 0.58), gold, Vector3(90, 0, 0), mats)
			charge_anchor.position = Vector3(0.65, 2.35, 0.95)

		# =====================================================================
		# ZONE 5 (BÃI 6 ~1500 HP — NGHĨA ĐỊA & THẦN ĐIỆN HẮC ÁM)
		# =====================================================================
		"crypt_archer":
			var bone := _mat(Color(0.76, 0.72, 0.64), 0.65, 0.05, Color.BLACK, 0.0, 0.25)
			var rags := _mat(Color(0.22, 0.18, 0.26), 0.88)
			var violet := _mat(Color(0.78, 0.26, 1.0), 0.12, 0.0, Color(0.74, 0.20, 1.0), 3.8)
			res["leg_l"] = _build_biped_leg(body, Vector3(-0.14, 0.74, 0), bone, rags, bone, 1.0, 0.065, mats)
			res["leg_r"] = _build_biped_leg(body, Vector3(0.14, 0.74, 0), bone, rags, bone, 1.0, 0.065, mats)
			torso.position = Vector3(0, 0.74, 0)
			_cyl(torso, 0.22, 0.15, 0.68, Vector3(0, 0.36, 0), bone, Vector3.ZERO, mats)
			for ry in [0.24, 0.38, 0.52]:
				_torus(torso, 0.16, 0.22, Vector3(0, ry, 0), bone, Vector3.ZERO, mats) # Sculpted Ribcage
			_box(torso, Vector3(0.42, 0.34, 0.32), Vector3(0, 0.04, 0), rags, Vector3.ZERO, mats)
			head_pivot.position = Vector3(0, 0.76, 0.02)
			_sphere(head_pivot, 0.19, Vector3(0, 0.14, 0), bone, Vector3(0.92, 1.08, 1.0), mats)
			_cyl(head_pivot, 0.05, 0.26, 0.34, Vector3(0, 0.24, -0.06), rags, Vector3(-22, 0, 0), mats) # Hood
			_slit_eyes(head_pivot, 0.15, 0.19, 0.065, 0.075, 0.036, Color(0.84, 0.30, 1.0), mats, 18.0)
			arm_l.position = Vector3(-0.30, 0.62, 0.04)
			_build_arm_base(arm_l, -1.0, bone, rags, bone, 0.06, 0.58, mats, true)
			arm_r.position = Vector3(0.30, 0.62, 0.04)
			_build_arm_base(arm_r, 1.0, bone, rags, bone, 0.06, 0.58, mats, true)
			_torus(arm_r, 0.44, 0.50, Vector3(0.0, -0.22, 0.42), bone, Vector3(0, 90, 0), mats) # Bone Recurve Bow
			_cyl(arm_r, 0.022, 0.022, 0.96, Vector3(0.0, -0.22, 0.56), violet, Vector3(90, 0, 0), mats) # Soul Arrow

		"crypt_ghoul":
			res["quadruped"] = true
			var flesh := _mat(Color(0.42, 0.48, 0.52), 0.74, 0.05, Color.BLACK, 0.0, 0.26)
			var obs := _mat(Color(0.14, 0.10, 0.22), 0.26, 0.78)
			var violet := _mat(Color(0.82, 0.28, 1.0), 0.12, 0.0, Color(0.78, 0.22, 1.0), 3.6)
			torso.position = Vector3(0, 0.64, 0)
			_cap(torso, 0.30, 0.96, Vector3(0, 0.08, 0.04), flesh, Vector3(60, 0, 0), mats)
			for z_off in [-0.28, 0.0, 0.28]:
				_prism(torso, Vector3(0.16, 0.46, 0.16), Vector3(0, 0.42, z_off), obs, Vector3(-28, 0, 0), mats)
			var ll := Node3D.new(); ll.position = Vector3(-0.28, 0.58, 0.36); body.add_child(ll)
			_cyl(ll, 0.09, 0.065, 0.62, Vector3(0, -0.30, 0), flesh, Vector3(12, 0, 0), mats)
			var lr := Node3D.new(); lr.position = Vector3(0.28, 0.58, 0.36); body.add_child(lr)
			_cyl(lr, 0.09, 0.065, 0.62, Vector3(0, -0.30, 0), flesh, Vector3(12, 0, 0), mats)
			var bl := Node3D.new(); bl.position = Vector3(-0.26, 0.54, -0.34); body.add_child(bl)
			_cyl(bl, 0.10, 0.07, 0.56, Vector3(0, -0.28, 0), flesh, Vector3(-14, 0, 0), mats)
			var br := Node3D.new(); br.position = Vector3(0.26, 0.54, -0.34); body.add_child(br)
			_cyl(br, 0.10, 0.07, 0.56, Vector3(0, -0.28, 0), flesh, Vector3(-14, 0, 0), mats)
			res["leg_l"] = ll; res["leg_r"] = lr; res["leg_bl"] = bl; res["leg_br"] = br
			head_pivot.position = Vector3(0, 0.28, 0.52)
			_sphere(head_pivot, 0.22, Vector3(0, 0.06, 0.06), flesh, Vector3(0.95, 0.95, 1.15), mats)
			_slit_eyes(head_pivot, 0.10, 0.28, 0.075, 0.09, 0.038, Color(0.86, 0.28, 1.0), mats, 24.0)
			arm_r.position = Vector3(0.28, 0.12, 0.48)
			_prism(arm_r, Vector3(0.10, 0.34, 0.10), Vector3(0, -0.26, 0.22), violet, Vector3(82, 0, 0), mats) # Void claws

		"crypt_wraith":
			res["hover"] = true
			var shroud := _mat(Color(0.18, 0.12, 0.30), 0.84, 0.05, Color.BLACK, 0.0, 0.36)
			var spectral := _mat(Color(0.78, 0.28, 1.0), 0.12, 0.0, Color(0.72, 0.22, 1.0), 3.8)
			torso.position = Vector3(0, 0.85, 0)
			_cyl(torso, 0.28, 0.52, 1.42, Vector3(0, 0.14, 0), shroud, Vector3.ZERO, mats)
			_torus(torso, 0.28, 0.38, Vector3(0, 0.72, 0), spectral, Vector3(12, 0, 0), mats)
			head_pivot.position = Vector3(0, 0.90, 0.02)
			_sphere(head_pivot, 0.18, Vector3(0, 0.12, 0.04), _mat(Color(0.03, 0.02, 0.05), 0.98), Vector3.ONE, mats)
			_cyl(head_pivot, 0.03, 0.32, 0.56, Vector3(0, 0.26, -0.04), shroud, Vector3(-18, 0, 0), mats)
			_slit_eyes(head_pivot, 0.14, 0.20, 0.072, 0.09, 0.038, Color(0.88, 0.40, 1.0), mats, 20.0)
			arm_l.position = Vector3(-0.38, 0.72, 0.06)
			_build_arm_base(arm_l, -1.0, shroud, shroud, spectral, 0.085, 0.62, mats, true)
			arm_r.position = Vector3(0.38, 0.72, 0.06)
			_build_arm_base(arm_r, 1.0, shroud, shroud, spectral, 0.085, 0.62, mats, true)
			# Curved Spectral Reaper Scythe
			_cyl(arm_r, 0.034, 0.038, 2.15, Vector3(0.06, -0.04, 0.26), _mat(Color(0.24, 0.20, 0.32), 0.5, 0.6), Vector3(22, 0, 0), mats)
			_box(arm_r, Vector3(0.92, 0.18, 0.08), Vector3(-0.32, 0.88, 0.62), spectral, Vector3(22, 0, -18), mats)
			_prism(arm_r, Vector3(0.34, 0.18, 0.08), Vector3(-0.88, 0.74, 0.62), spectral, Vector3(22, 0, 72), mats)

		"boss_lich":
			res["hover"] = true
			var obs := _mat(Color(0.12, 0.10, 0.18), 0.30, 0.86, Color.BLACK, 0.0, 0.38)
			var robe := _mat(Color(0.24, 0.12, 0.38), 0.76, 0.10, Color.BLACK, 0.0, 0.36)
			var trim := _mat(Color(0.46, 0.32, 0.62), 0.42, 0.70)
			var aged_bone := _mat(Color(0.74, 0.70, 0.64), 0.58, 0.10)
			var nec_glow := _mat(Color(0.68, 0.18, 1.0), 0.14, 0.0, Color(0.64, 0.14, 1.0), 2.3)

			torso.position = Vector3(0, 1.02, 0)
			# Layered Dark-Imperial Necromancer Robe + Exposed Glowing Ribcage Core
			_cyl(torso, 0.36, 0.68, 1.66, Vector3(0, 0.16, 0), robe, Vector3.ZERO, mats)
			_cyl(torso, 0.42, 0.54, 0.48, Vector3(0, 0.72, 0), obs, Vector3.ZERO, mats)
			# Exposed Glowing Soul-Heart + Ribcage
			_sphere(torso, 0.20, Vector3(0, 0.66, 0.26), nec_glow, Vector3(0.9, 1.2, 0.6), mats)
			for ry in [0.50, 0.66, 0.82]:
				_torus(torso, 0.24, 0.30, Vector3(0, ry, 0.08), aged_bone, Vector3.ZERO, mats)
			# Jagged Winged Obsidian Mantle Pauldrons + Skull Trophies
			for side in [-1.0, 1.0]:
				_prism(torso, Vector3(0.28, 0.66, 0.42), Vector3(side * 0.64, 1.06, -0.04), obs, Vector3(-12, 0, -side * 28.0), mats)
				_sphere(torso, 0.18, Vector3(side * 0.66, 1.12, 0.14), aged_bone, Vector3(0.92, 1.05, 1.0), mats)
			var tail := Node3D.new(); tail.position = Vector3(0, 0.88, -0.34); torso.add_child(tail)
			_box(tail, Vector3(0.96, 1.62, 0.06), Vector3(0, -0.82, -0.10), robe, Vector3(14, 0, 0), mats)
			_box(tail, Vector3(0.24, 1.66, 0.08), Vector3(0, -0.82, -0.12), trim, Vector3(14, 0, 0), mats)
			res["tail_pivot"] = tail
			# Sculpted Shadowed Lich Skull + Horned Obsidian Sovereign Crown (NOT plain white!)
			head_pivot.position = Vector3(0, 1.06, 0.04)
			_sphere(head_pivot, 0.24, Vector3(0, 0.20, 0), aged_bone, Vector3(0.88, 1.12, 1.02), mats)
			_box(head_pivot, Vector3(0.24, 0.14, 0.22), Vector3(0, 0.02, 0.10), aged_bone, Vector3.ZERO, mats) # Jawbone
			_cyl(head_pivot, 0.22, 0.26, 0.24, Vector3(0, 0.34, -0.02), obs, Vector3.ZERO, mats) # Crown band
			for i in range(6):
				var ang: float = (float(i) / 6.0) * TAU
				_prism(head_pivot, Vector3(0.11, 0.56, 0.11), Vector3(cos(ang) * 0.24, 0.62, sin(ang) * 0.24), obs, Vector3(sin(ang) * 18.0, 0, -cos(ang) * 18.0), mats)
			_slit_eyes(head_pivot, 0.22, 0.23, 0.085, 0.11, 0.044, Color(0.88, 0.32, 1.0), mats, 22.0)
			# Twin-Ring Spinning Dark Eclipse Halo + 4 Orbiting Violet Runestones
			var halo := Node3D.new(); halo.position = Vector3(0, 1.48, -0.38); torso.add_child(halo)
			_torus(halo, 0.80, 0.94, Vector3.ZERO, nec_glow, Vector3(90, 0, 0), mats)
			_torus(halo, 0.56, 0.62, Vector3.ZERO, obs, Vector3(90, 0, 0), mats)
			for i in range(4):
				var a: float = (float(i) / 4.0) * TAU
				_prism(halo, Vector3(0.18, 0.42, 0.18), Vector3(cos(a) * 1.10, sin(a) * 1.10, 0), nec_glow, Vector3(0, 0, rad_to_deg(a) - 90.0), mats)
			res["halo_node"] = halo
			# Arms & Void-Crystal Necromantic Scythe-Staff
			arm_l.position = Vector3(-0.62, 0.82, 0.08)
			_build_arm_base(arm_l, -1.0, robe, obs, trim, 0.115, 0.80, mats, true)
			_sphere(arm_l, 0.18, Vector3(-0.08, -0.68, 0.34), nec_glow, Vector3.ONE, mats) # Channeling soul-orb in left hand!
			arm_r.position = Vector3(0.62, 0.82, 0.08)
			_build_arm_base(arm_r, 1.0, robe, obs, trim, 0.115, 0.80, mats, true)
			_cyl(arm_r, 0.045, 0.052, 2.85, Vector3(0.08, 0.10, 0.28), obs, Vector3(10, 0, 0), mats)
			_torus(arm_r, 0.28, 0.36, Vector3(0.08, 1.62, 0.56), aged_bone, Vector3(0, 0, 0), mats)
			_prism(arm_r, Vector3(0.28, 0.52, 0.28), Vector3(0.08, 1.62, 0.56), nec_glow, Vector3(0, 45, 0), mats)
			charge_anchor.position = Vector3(0.0, 2.25, 0.95)

		_:
			var m := _mat(theme_color, 0.65)
			torso.position = Vector3(0, 0.85, 0)
			_cap(torso, 0.35, 1.30, Vector3(0, 0, 0), m, Vector3.ZERO, mats)
			head_pivot.position = Vector3(0, 0.52, 0)
			_slit_eyes(head_pivot, 0.0, 0.32, 0.09, 0.10, 0.04, Color.YELLOW, mats)

	return res
