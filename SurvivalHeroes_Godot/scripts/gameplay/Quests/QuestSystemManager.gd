extends Node3D
class_name QuestSystemManager

const ZoneCatalogScript = preload("res://scripts/gameplay/Monsters/MonsterZoneCatalog.gd")

## Manages 6 Safe-Outpost Quest Giver NPCs across the 6 regions of Solmourne,
## Level-Gated Quest Board UI (24 Quests, Lv.1 -> Lv.50), Active Quest Tracker HUD,
## Sanctuary Safe-Zone HP Regen, and 3D Golden Quest Guidance Compass Arrow.

signal quest_reward_claimed(exp_amount: int, gold_amount: int, quest_title: String)
signal quest_state_changed()
signal announcement_requested(text: String)
signal test_boost_level_requested(levels: int)

var playtest_controller: Node = null
var camp_manager: Node3D = null
var hero_node: Node3D = null
var zones_data: Array[Dictionary] = []

var npcs: Array[Dictionary] = [] # [{ "root": Node3D, "pos": Vector3, "torso": Node3D, "arm_r": Node3D, "head": Node3D, "marker": Node3D, "zone": Dictionary, "npc_cfg": Dictionary }]
var active_quest: Dictionary = {} # Empty if none; otherwise { "id", "zone_tier", "req_level", "title", "target_id", "target_name", "count", "progress", "exp", "gold", "is_boss" }
var completed_quest_counts: Dictionary = {}

# 3D Golden Compass Arrow orbiting Hero toward quest target
var _compass_pivot: Node3D = null
var _compass_mesh: MeshInstance3D = null

# UI Widgets (attached to PlaytestHUD)
var _hud_root: Control = null
var _interact_prompt_btn: Button = null
var _tracker_panel: PanelContainer = null
var _tracker_title_lbl: Label = null
var _tracker_prog_lbl: Label = null
var _tracker_claim_btn: Button = null

var _board_backdrop: ColorRect = null
var _board_panel: PanelContainer = null
var _board_npc_title: Label = null
var _board_greeting_lbl: Label = null
var _board_hero_lvl_lbl: Label = null
var _board_zone_tabs_box: HBoxContainer = null
var _board_cards_box: VBoxContainer = null
var _selected_zone_idx: int = 0
var _nearest_npc_idx: int = -1
var _anim_time: float = 0.0


func initialize(controller: Node, p_hero: Node3D, p_camp_mgr: Node3D, p_hud_root: Control) -> void:
	playtest_controller = controller
	hero_node = p_hero
	camp_manager = p_camp_mgr
	_hud_root = p_hud_root
	zones_data = ZoneCatalogScript.get_all_zones()
	_build_quest_ui()
	_build_compass_arrow()
	call_deferred("_spawn_npcs_deferred")


func _spawn_npcs_deferred() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	await get_tree().physics_frame
	_spawn_all_npcs()


func _find_safe_npc_ground(wx: float, wz: float) -> Vector3:
	var w3d := get_world_3d()
	if w3d == null:
		return Vector3(wx, 0.0, wz)
	var space := w3d.direct_space_state
	var sp := SphereShape3D.new()
	sp.radius = 1.45
	var terrain_b: Node = camp_manager.get("_terrain_body") if camp_manager != null else null

	for ring_i in range(0, 16):
		var r: float = float(ring_i) * 1.8
		var steps: int = 1 if ring_i == 0 else 16
		for s in range(steps):
			var ang: float = (float(s) / float(steps)) * TAU
			var cx: float = clampf(wx + cos(ang) * r, -340.0, 340.0)
			var cz: float = clampf(wz + sin(ang) * r, -340.0, 340.0)
			var qr := PhysicsRayQueryParameters3D.create(Vector3(cx, 40.0, cz), Vector3(cx, -10.0, cz))
			qr.collide_with_areas = false
			qr.collide_with_bodies = true
			var hit: Dictionary = space.intersect_ray(qr)
			if hit.is_empty():
				continue
			if terrain_b != null and hit["collider"] != terrain_b:
				continue
			var hy: float = (hit["position"] as Vector3).y
			if hy < -0.25 or hy > 0.65:
				continue
			var qp := PhysicsShapeQueryParameters3D.new()
			qp.shape = sp
			qp.transform = Transform3D(Basis.IDENTITY, Vector3(cx, hy + 1.75, cz))
			qp.collide_with_areas = false
			qp.collide_with_bodies = true
			var hits: Array[Dictionary] = space.intersect_shape(qp, 6)
			var blocked: bool = false
			for h in hits:
				var col = h["collider"]
				if col == terrain_b or col == hero_node:
					continue
				blocked = true
				break
			if not blocked:
				# Also guarantee unobstructed -55 deg isometric camera sightline (no roof blocking view from +Z/+Y!)
				var q_cam := PhysicsRayQueryParameters3D.create(Vector3(cx, hy + 11.0, cz + 7.5), Vector3(cx, hy + 1.4, cz))
				q_cam.collide_with_areas = false
				q_cam.collide_with_bodies = true
				var cam_hit: Dictionary = space.intersect_ray(q_cam)
				if cam_hit.is_empty() or cam_hit["collider"] == terrain_b or cam_hit["collider"] == hero_node:
					return Vector3(cx, hy, cz)
	return Vector3(wx, 0.0, wz)


func _spawn_all_npcs() -> void:
	var updated_safe_pts: Array[Vector2] = []
	for z_idx in range(zones_data.size()):
		var z: Dictionary = zones_data[z_idx]
		var npc_cfg: Dictionary = z.get("npc", {})
		if npc_cfg.is_empty():
			continue
		var raw_pos: Vector2 = npc_cfg["pos"] as Vector2
		var safe_pos: Vector3 = _find_safe_npc_ground(raw_pos.x, raw_pos.y)
		updated_safe_pts.append(Vector2(safe_pos.x, safe_pos.z))

		var outpost := _build_npc_outpost(z, npc_cfg, safe_pos)
		add_child(outpost["root"] as Node3D)
		npcs.append(outpost)

	if camp_manager != null:
		camp_manager.set("npc_safe_positions", updated_safe_pts)
	print("[QuestSystemManager] Spawned %d Safe-Outpost Quest Giver NPCs (24 level-gated quests)." % npcs.size())


func _mat(col: Color, rough: float = 0.65, metal: float = 0.15, em_e: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if em_e > 0.01:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = em_e
	return m


func _mat_unshaded(col: Color, alpha: float, em_e: float = 2.2) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(col.r, col.g, col.b, alpha)
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = em_e
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


func _add_mesh(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, sc: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.scale = sc
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 98.0
	mi.visibility_range_end_margin = 8.0
	parent.add_child(mi)
	return mi


func _build_npc_outpost(zone_cfg: Dictionary, npc_cfg: Dictionary, world_pos: Vector3) -> Dictionary:
	var root := Node3D.new()
	root.name = str(npc_cfg["id"])
	root.position = world_pos

	var emerald := Color(0.22, 0.96, 0.58)
	var gold := Color(1.0, 0.82, 0.24)
	var wood_m := _mat(Color(0.38, 0.25, 0.14), 0.82, 0.05)
	var parchment_m := _mat(Color(0.92, 0.86, 0.70), 0.85, 0.0, 0.35)
	var iron_m := _mat(Color(0.26, 0.28, 0.32), 0.40, 0.80)

	# 1. Glowing Safe-Zone Sanctuary Ring (6.6m radius)
	var ring_tm := TorusMesh.new()
	ring_tm.inner_radius = 6.38
	ring_tm.outer_radius = 6.58
	ring_tm.rings = 40
	ring_tm.ring_segments = 6
	_add_mesh(root, ring_tm, Vector3(0, 0.06, 0), _mat_unshaded(emerald, 0.42, 1.8))

	var inner_tm := TorusMesh.new()
	inner_tm.inner_radius = 1.45
	inner_tm.outer_radius = 1.60
	inner_tm.rings = 28
	inner_tm.ring_segments = 6
	_add_mesh(root, inner_tm, Vector3(0, 0.06, 0), _mat_unshaded(gold, 0.65, 2.2))

	# 2. Wooden Quest Noticeboard Prop beside NPC (+1.85m X, -0.6m Z)
	var board_root := Node3D.new()
	board_root.position = Vector3(1.85, 0.0, -0.45)
	board_root.rotation_degrees = Vector3(0, -18, 0)
	root.add_child(board_root)
	var post_cm := CylinderMesh.new(); post_cm.top_radius = 0.07; post_cm.bottom_radius = 0.08; post_cm.height = 2.1
	_add_mesh(board_root, post_cm, Vector3(-0.68, 1.05, 0), wood_m)
	_add_mesh(board_root, post_cm, Vector3(0.68, 1.05, 0), wood_m)
	var panel_bm := BoxMesh.new(); panel_bm.size = Vector3(1.52, 0.96, 0.10)
	_add_mesh(board_root, panel_bm, Vector3(0, 1.45, 0), wood_m)
	var roof_pm := PrismMesh.new(); roof_pm.size = Vector3(1.74, 0.28, 0.34)
	_add_mesh(board_root, roof_pm, Vector3(0, 2.06, 0), wood_m)
	var note_bm := BoxMesh.new(); note_bm.size = Vector3(0.34, 0.44, 0.03)
	for nx in [-0.42, 0.0, 0.42]:
		_add_mesh(board_root, note_bm, Vector3(nx, 1.46, 0.065), parchment_m, Vector3(0, 0, nx * 10.0))

	# 3. Warm Sanctuary Lantern Post (-1.65m X, -0.45m Z)
	var lamp_cm := CylinderMesh.new(); lamp_cm.top_radius = 0.06; lamp_cm.bottom_radius = 0.10; lamp_cm.height = 2.75
	_add_mesh(root, lamp_cm, Vector3(-1.65, 1.37, -0.45), iron_m)
	var arm_bm := BoxMesh.new(); arm_bm.size = Vector3(0.65, 0.08, 0.08)
	_add_mesh(root, arm_bm, Vector3(-1.38, 2.68, -0.45), iron_m)
	var glow_sm := SphereMesh.new(); glow_sm.radius = 0.20; glow_sm.height = 0.40
	_add_mesh(root, glow_sm, Vector3(-1.12, 2.44, -0.45), _mat_unshaded(Color(1.0, 0.85, 0.38), 0.92, 3.0))

	# 4. Articulated Stylized 3D Quest Giver NPC Character
	var npc_pivot := Node3D.new()
	npc_pivot.name = "NPCPivot"
	npc_pivot.scale = Vector3.ONE * 1.16
	root.add_child(npc_pivot)

	var style: String = str(npc_cfg.get("style", "commander_citadel"))
	var robe_col := Color(0.18, 0.36, 0.68)
	var trim_col := Color(0.95, 0.78, 0.24)
	var hat_kind: String = "helm_plume"
	match style:
		"warden_veteran":
			robe_col = Color(0.24, 0.44, 0.36)
			trim_col = Color(0.72, 0.76, 0.78)
			hat_kind = "hood"
		"merchant_gold":
			robe_col = Color(0.58, 0.34, 0.12)
			trim_col = Color(1.0, 0.84, 0.18)
			hat_kind = "merchant_hat"
		"mystic_tribal":
			robe_col = Color(0.14, 0.48, 0.46)
			trim_col = Color(0.22, 0.98, 0.86)
			hat_kind = "antler_crown"
		"paladin_crimson":
			robe_col = Color(0.68, 0.72, 0.78)
			trim_col = Color(0.90, 0.20, 0.24)
			hat_kind = "helm_plume"
		"exorcist_mage":
			robe_col = Color(0.32, 0.20, 0.56)
			trim_col = Color(0.96, 0.84, 0.38)
			hat_kind = "wizard_hat"

	var robe_m := _mat(robe_col, 0.62, 0.20)
	var trim_m := _mat(trim_col, 0.32, 0.78, 0.4)
	var skin_m := _mat(Color(0.90, 0.76, 0.64), 0.70, 0.05)

	var leg_cm := CylinderMesh.new(); leg_cm.top_radius = 0.10; leg_cm.bottom_radius = 0.09; leg_cm.height = 0.72
	_add_mesh(npc_pivot, leg_cm, Vector3(-0.15, 0.36, 0), iron_m)
	_add_mesh(npc_pivot, leg_cm, Vector3(0.15, 0.36, 0), iron_m)

	var torso := Node3D.new()
	torso.position = Vector3(0, 0.72, 0)
	npc_pivot.add_child(torso)

	var coat_cm := CylinderMesh.new(); coat_cm.top_radius = 0.28; coat_cm.bottom_radius = 0.42; coat_cm.height = 0.86
	_add_mesh(torso, coat_cm, Vector3(0, 0.34, 0), robe_m)
	var stole_bm := BoxMesh.new(); stole_bm.size = Vector3(0.20, 0.84, 0.46)
	_add_mesh(torso, stole_bm, Vector3(0, 0.35, 0.02), trim_m)
	var cape_bm := BoxMesh.new(); cape_bm.size = Vector3(0.68, 0.96, 0.06)
	_add_mesh(torso, cape_bm, Vector3(0, 0.26, -0.26), trim_m, Vector3(12, 0, 0))

	var head := Node3D.new()
	head.position = Vector3(0, 0.82, 0)
	torso.add_child(head)
	var head_sm := SphereMesh.new(); head_sm.radius = 0.21; head_sm.height = 0.42
	_add_mesh(head, head_sm, Vector3(0, 0.16, 0), skin_m)
	var eye_bm := BoxMesh.new(); eye_bm.size = Vector3(0.05, 0.04, 0.04)
	var eye_m := _mat(Color(0.10, 0.12, 0.16), 0.3)
	_add_mesh(head, eye_bm, Vector3(-0.07, 0.18, 0.19), eye_m)
	_add_mesh(head, eye_bm, Vector3(0.07, 0.18, 0.19), eye_m)

	if hat_kind == "wizard_hat" or hat_kind == "merchant_hat":
		var brim_cm := CylinderMesh.new(); brim_cm.top_radius = 0.38; brim_cm.bottom_radius = 0.38; brim_cm.height = 0.05
		_add_mesh(head, brim_cm, Vector3(0, 0.32, 0), robe_m)
		var cone_cm := CylinderMesh.new(); cone_cm.top_radius = 0.03; cone_cm.bottom_radius = 0.23; cone_cm.height = 0.46
		_add_mesh(head, cone_cm, Vector3(0, 0.54, -0.03), trim_m if hat_kind == "merchant_hat" else robe_m, Vector3(-10, 0, 0))
	elif hat_kind == "antler_crown":
		var cr_tm := TorusMesh.new(); cr_tm.inner_radius = 0.18; cr_tm.outer_radius = 0.23
		_add_mesh(head, cr_tm, Vector3(0, 0.32, 0), trim_m)
	else:
		var helm_cm := CylinderMesh.new(); helm_cm.top_radius = 0.18; helm_cm.bottom_radius = 0.23; helm_cm.height = 0.26
		_add_mesh(head, helm_cm, Vector3(0, 0.32, 0), robe_m)
		var plume_pm := PrismMesh.new(); plume_pm.size = Vector3(0.10, 0.28, 0.36)
		_add_mesh(head, plume_pm, Vector3(0, 0.50, -0.04), trim_m)

	var arm_l := Node3D.new(); arm_l.position = Vector3(-0.36, 0.68, 0); torso.add_child(arm_l)
	var arm_cm := CylinderMesh.new(); arm_cm.top_radius = 0.085; arm_cm.bottom_radius = 0.075; arm_cm.height = 0.58
	_add_mesh(arm_l, arm_cm, Vector3(-0.04, -0.26, 0.06), robe_m, Vector3(16, 0, 10))
	# Golden Scroll / Staff in NPC's left hand
	var staff_cm := CylinderMesh.new(); staff_cm.top_radius = 0.03; staff_cm.bottom_radius = 0.03; staff_cm.height = 1.65
	_add_mesh(arm_l, staff_cm, Vector3(-0.08, -0.10, 0.22), wood_m)
	var top_gem := PrismMesh.new(); top_gem.size = Vector3(0.20, 0.30, 0.20)
	_add_mesh(arm_l, top_gem, Vector3(-0.08, 0.78, 0.22), _mat_unshaded(trim_col, 0.95, 2.6))

	var arm_r := Node3D.new(); arm_r.position = Vector3(0.36, 0.68, 0); torso.add_child(arm_r)
	_add_mesh(arm_r, arm_cm, Vector3(0.04, -0.26, 0.06), robe_m, Vector3(16, 0, -10))

	# 5. Floating 3D Golden "!" Quest Marker + Overhead Title Label3D
	var marker := Node3D.new()
	marker.position = Vector3(0, 2.75, 0)
	root.add_child(marker)
	var ex_bar := CylinderMesh.new(); ex_bar.top_radius = 0.11; ex_bar.bottom_radius = 0.05; ex_bar.height = 0.48
	var ex_dot := SphereMesh.new(); ex_dot.radius = 0.085; ex_dot.height = 0.17
	var ex_mat := _mat_unshaded(gold, 0.98, 3.2)
	var ex_mi1 := _add_mesh(marker, ex_bar, Vector3(0, 0.30, 0), ex_mat)
	var ex_mi2 := _add_mesh(marker, ex_dot, Vector3(0, -0.06, 0), ex_mat)

	var lbl := Label3D.new()
	lbl.position = Vector3(0, 2.38, 0)
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.render_priority = 21
	lbl.font_size = 28
	lbl.pixel_size = 0.009
	lbl.outline_size = 8
	lbl.outline_modulate = Color(0.03, 0.05, 0.04, 0.95)
	lbl.modulate = Color(0.52, 1.0, 0.72)
	lbl.text = "📜 %s\n[%s | Bấm J nhận NV]" % [str(npc_cfg["name"]), str(zone_cfg["level_range"])]
	root.add_child(lbl)

	return {
		"root": root,
		"pivot": npc_pivot,
		"pos": world_pos,
		"torso": torso,
		"arm_r": arm_r,
		"head": head,
		"marker": marker,
		"marker_mat": ex_mat,
		"ex_mi1": ex_mi1,
		"ex_mi2": ex_mi2,
		"label": lbl,
		"zone": zone_cfg,
		"npc_cfg": npc_cfg,
		"zone_idx": int(zone_cfg["tier"]) - 1,
	}


func _build_compass_arrow() -> void:
	_compass_pivot = Node3D.new()
	_compass_pivot.name = "QuestCompassPivot"
	_compass_pivot.visible = false
	add_child(_compass_pivot)

	var pm := PrismMesh.new()
	pm.size = Vector3(0.42, 0.62, 0.12)
	_compass_mesh = MeshInstance3D.new()
	_compass_mesh.mesh = pm
	_compass_mesh.position = Vector3(0.0, 0.16, 1.48)
	_compass_mesh.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	_compass_mesh.material_override = _mat_unshaded(Color(1.0, 0.84, 0.18), 0.92, 3.0)
	_compass_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_compass_pivot.add_child(_compass_mesh)


func _make_panel_style(bg: Color, border: Color, bw: int = 2, rad: int = 10, pad: int = 10) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(rad)
	s.set_content_margin_all(pad)
	return s


func _build_quest_ui() -> void:
	if _hud_root == null:
		return

	# 1. Active Quest Tracker Panel (Left side, cleanly below Top-Left Status Panel)
	_tracker_panel = PanelContainer.new()
	_tracker_panel.position = Vector2(14.0, 146.0)
	_tracker_panel.custom_minimum_size = Vector2(315.0, 0.0)
	_tracker_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.09, 0.12, 0.86), Color(1.0, 0.80, 0.25, 0.85), 1, 8, 9))
	_hud_root.add_child(_tracker_panel)

	var tvb := VBoxContainer.new()
	tvb.add_theme_constant_override("separation", 4)
	_tracker_panel.add_child(tvb)

	_tracker_title_lbl = Label.new()
	_tracker_title_lbl.text = "📜 NHIỆM VỤ: Chưa nhận"
	_tracker_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tracker_title_lbl.custom_minimum_size = Vector2(290.0, 0.0)
	_tracker_title_lbl.add_theme_font_size_override("font_size", 13)
	_tracker_title_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.38))
	tvb.add_child(_tracker_title_lbl)

	_tracker_prog_lbl = Label.new()
	_tracker_prog_lbl.text = "Hãy lại gần NPC (chấm xanh trên Minimap) hoặc bấm [J] mở Bảng Nhiệm Vụ!"
	_tracker_prog_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tracker_prog_lbl.custom_minimum_size = Vector2(290.0, 0.0)
	_tracker_prog_lbl.add_theme_font_size_override("font_size", 11)
	_tracker_prog_lbl.add_theme_color_override("font_color", Color(0.84, 0.92, 0.96))
	tvb.add_child(_tracker_prog_lbl)

	_tracker_claim_btn = Button.new()
	_tracker_claim_btn.text = "🎁 NHẬN THƯỞNG NHIỆM VỤ [Phím C]"
	_tracker_claim_btn.focus_mode = Control.FOCUS_NONE
	_tracker_claim_btn.visible = false
	_tracker_claim_btn.add_theme_font_size_override("font_size", 12)
	_tracker_claim_btn.pressed.connect(claim_active_quest_reward)
	tvb.add_child(_tracker_claim_btn)

	# 2. Bottom-center Proximity NPC Interaction Prompt Button (sits cleanly above Status Strip & Skill Bar)
	_interact_prompt_btn = Button.new()
	_interact_prompt_btn.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_interact_prompt_btn.offset_left = -215.0
	_interact_prompt_btn.offset_right = 215.0
	_interact_prompt_btn.offset_top = -256.0
	_interact_prompt_btn.offset_bottom = -222.0
	_interact_prompt_btn.focus_mode = Control.FOCUS_NONE
	_interact_prompt_btn.visible = false
	_interact_prompt_btn.add_theme_font_size_override("font_size", 13)
	_interact_prompt_btn.add_theme_stylebox_override("normal", _make_panel_style(Color(0.08, 0.26, 0.16, 0.94), Color(0.36, 1.0, 0.62, 0.95), 2, 8, 6))
	_interact_prompt_btn.pressed.connect(toggle_quest_board)
	_hud_root.add_child(_interact_prompt_btn)

	# 3. Modal Level-Gated Quest Board Window
	_board_backdrop = ColorRect.new()
	_board_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_board_backdrop.color = Color(0.02, 0.03, 0.05, 0.62)
	_board_backdrop.visible = false
	_board_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_hud_root.add_child(_board_backdrop)

	_board_panel = PanelContainer.new()
	_board_panel.set_anchors_preset(Control.PRESET_CENTER)
	_board_panel.offset_left = -390.0
	_board_panel.offset_right = 390.0
	_board_panel.offset_top = -250.0
	_board_panel.offset_bottom = 250.0
	_board_panel.visible = false
	_board_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.07, 0.09, 0.13, 0.97), Color(0.96, 0.78, 0.28, 0.95), 2, 12, 16))
	_hud_root.add_child(_board_panel)

	var main_vb := VBoxContainer.new()
	main_vb.add_theme_constant_override("separation", 8)
	_board_panel.add_child(main_vb)

	# Header Row
	var hdr_hb := HBoxContainer.new()
	hdr_hb.add_theme_constant_override("separation", 10)
	main_vb.add_child(hdr_hb)

	_board_npc_title = Label.new()
	_board_npc_title.text = "📜 BẢNG NHIỆM VỤ KHU VỰC"
	_board_npc_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_board_npc_title.add_theme_font_size_override("font_size", 17)
	_board_npc_title.add_theme_color_override("font_color", Color(1.0, 0.86, 0.34))
	hdr_hb.add_child(_board_npc_title)

	_board_hero_lvl_lbl = Label.new()
	_board_hero_lvl_lbl.text = "Cấp của bạn: Lv.1"
	_board_hero_lvl_lbl.add_theme_font_size_override("font_size", 14)
	_board_hero_lvl_lbl.add_theme_color_override("font_color", Color(0.42, 0.96, 0.68))
	hdr_hb.add_child(_board_hero_lvl_lbl)

	var boost_btn := Button.new()
	boost_btn.text = "⚡ Test +5 Cấp"
	boost_btn.focus_mode = Control.FOCUS_NONE
	boost_btn.tooltip_text = "Tăng nhanh 5 cấp để test nhận nhiệm vụ cấp cao (Lv.15 / Lv.30 / Lv.50)"
	boost_btn.add_theme_font_size_override("font_size", 12)
	boost_btn.pressed.connect(func() -> void:
		test_boost_level_requested.emit(5)
		refresh_quest_board_cards()
	)
	hdr_hb.add_child(boost_btn)

	var close_btn := Button.new()
	close_btn.text = "✖ Đóng [J]"
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.add_theme_font_size_override("font_size", 12)
	close_btn.pressed.connect(close_quest_board)
	hdr_hb.add_child(close_btn)

	# Zone selector tabs (Khu 1..6)
	_board_zone_tabs_box = HBoxContainer.new()
	_board_zone_tabs_box.add_theme_constant_override("separation", 6)
	main_vb.add_child(_board_zone_tabs_box)
	for zi in range(zones_data.size()):
		var z_item: Dictionary = zones_data[zi]
		var zbtn := Button.new()
		zbtn.text = "Khu %d (%s)" % [zi + 1, str(z_item["level_range"])]
		zbtn.focus_mode = Control.FOCUS_NONE
		zbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		zbtn.add_theme_font_size_override("font_size", 12)
		var captured_idx: int = zi
		zbtn.pressed.connect(func() -> void:
			_selected_zone_idx = captured_idx
			refresh_quest_board_cards()
		)
		_board_zone_tabs_box.add_child(zbtn)

	_board_greeting_lbl = Label.new()
	_board_greeting_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_board_greeting_lbl.add_theme_font_size_override("font_size", 12)
	_board_greeting_lbl.add_theme_color_override("font_color", Color(0.80, 0.88, 0.94))
	main_vb.add_child(_board_greeting_lbl)

	_board_cards_box = VBoxContainer.new()
	_board_cards_box.add_theme_constant_override("separation", 8)
	_board_cards_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_vb.add_child(_board_cards_box)


func is_board_open() -> bool:
	return _board_panel != null and _board_panel.visible


func toggle_quest_board() -> void:
	if is_board_open():
		close_quest_board()
	else:
		open_quest_board()


func open_quest_board(force_zone_idx: int = -1) -> void:
	if _board_panel == null:
		return
	if force_zone_idx >= 0 and force_zone_idx < zones_data.size():
		_selected_zone_idx = force_zone_idx
	elif _nearest_npc_idx >= 0 and _nearest_npc_idx < npcs.size():
		_selected_zone_idx = int(npcs[_nearest_npc_idx]["zone_idx"])
	_board_backdrop.visible = true
	_board_panel.visible = true
	refresh_quest_board_cards()


func close_quest_board() -> void:
	if _board_panel != null:
		_board_panel.visible = false
	if _board_backdrop != null:
		_board_backdrop.visible = false


func _get_hero_level() -> int:
	if playtest_controller != null:
		return int(playtest_controller.get("hero_level"))
	return 1


func refresh_quest_board_cards() -> void:
	if _board_cards_box == null or _selected_zone_idx < 0 or _selected_zone_idx >= zones_data.size():
		return
	for ch in _board_cards_box.get_children():
		ch.queue_free()

	var hlvl: int = _get_hero_level()
	var z: Dictionary = zones_data[_selected_zone_idx]
	var npc_d: Dictionary = z.get("npc", {})
	_board_npc_title.text = "📜 %s — %s" % [str(npc_d.get("name", "NPC")), str(z.get("zone_name", ""))]
	_board_greeting_lbl.text = "💬 \"%s\"  (Chú ý: Chỉ nhận được nhiệm vụ phù hợp với cấp độ hiện tại của bạn!)" % str(npc_d.get("greeting", ""))
	_board_hero_lvl_lbl.text = "⭐ Cấp hiện tại: Lv.%d" % hlvl

	var quests_list: Array = z.get("quests", [])
	for q_entry in quests_list:
		var q: Dictionary = q_entry as Dictionary
		var req_lv: int = int(q["req_level"])
		var unlocked: bool = hlvl >= req_lv
		var is_b: bool = bool(q["is_boss"])
		var qid: String = str(q["id"])
		var is_this_active: bool = (not active_quest.is_empty() and str(active_quest.get("id", "")) == qid)
		var done_ready: bool = is_this_active and int(active_quest["progress"]) >= int(active_quest["count"])

		var card := PanelContainer.new()
		var border_c: Color = Color(0.28, 0.96, 0.56, 0.95) if done_ready else (
			Color(1.0, 0.82, 0.24, 0.95) if is_this_active else (
				Color(0.95, 0.30, 0.32, 0.85) if (is_b and unlocked) else (
					Color(0.26, 0.72, 0.95, 0.75) if unlocked else Color(0.32, 0.34, 0.38, 0.65)
				)
			)
		)
		var bg_c: Color = Color(0.11, 0.15, 0.20, 0.94) if unlocked else Color(0.08, 0.08, 0.10, 0.85)
		card.add_theme_stylebox_override("panel", _make_panel_style(bg_c, border_c, 2 if (is_this_active or is_b) else 1, 8, 10))
		_board_cards_box.add_child(card)

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 12)
		card.add_child(hb)

		# Level badge
		var lv_badge := Label.new()
		lv_badge.custom_minimum_size = Vector2(92.0, 0.0)
		lv_badge.text = ("🔓 Lv.%d+" % req_lv) if unlocked else ("🔒 Cần Lv.%d" % req_lv)
		lv_badge.add_theme_font_size_override("font_size", 13)
		lv_badge.add_theme_color_override("font_color", Color(0.45, 1.0, 0.65) if unlocked else Color(1.0, 0.38, 0.38))
		hb.add_child(lv_badge)

		# Quest info
		var ivb := VBoxContainer.new()
		ivb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ivb.add_theme_constant_override("separation", 2)
		hb.add_child(ivb)

		var t_lbl := Label.new()
		t_lbl.text = "%s — Mục tiêu: Hạ %d %s" % [str(q["title"]), int(q["count"]), str(q["target_name"])]
		t_lbl.add_theme_font_size_override("font_size", 13)
		t_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.38) if is_b else (Color(0.95, 0.97, 1.0) if unlocked else Color(0.58, 0.60, 0.65)))
		ivb.add_child(t_lbl)

		var r_lbl := Label.new()
		var times_done: int = int(completed_quest_counts.get(qid, 0))
		var done_str: String = ("  |  ✓ Đã hoàn thành %d lần" % times_done) if times_done > 0 else ""
		r_lbl.text = "Phần thưởng: +%d EXP  ·  +%d Vàng%s" % [int(q["exp"]), int(q["gold"]), done_str]
		r_lbl.add_theme_font_size_override("font_size", 12)
		r_lbl.add_theme_color_override("font_color", Color(0.56, 0.92, 1.0) if unlocked else Color(0.48, 0.50, 0.54))
		ivb.add_child(r_lbl)

		# Action button
		var abtn := Button.new()
		abtn.custom_minimum_size = Vector2(158.0, 36.0)
		abtn.focus_mode = Control.FOCUS_NONE
		abtn.add_theme_font_size_override("font_size", 12)
		if not unlocked:
			abtn.text = "🔒 Chưa đủ Lv.%d" % req_lv
			abtn.disabled = true
		elif done_ready:
			abtn.text = "🎁 NHẬN THƯỞNG!"
			abtn.pressed.connect(func() -> void:
				claim_active_quest_reward()
				refresh_quest_board_cards()
			)
		elif is_this_active:
			abtn.text = "⏳ Đang làm (%d/%d)" % [int(active_quest["progress"]), int(active_quest["count"])]
			abtn.pressed.connect(func() -> void:
				active_quest.clear()
				_refresh_tracker_ui()
				refresh_quest_board_cards()
				quest_state_changed.emit()
			)
		else:
			abtn.text = "⚔️ Nhận Nhiệm Vụ"
			var captured_q: Dictionary = q.duplicate()
			var captured_tier: int = int(z["tier"])
			abtn.pressed.connect(func() -> void:
				accept_quest(captured_q, captured_tier)
				close_quest_board()
			)
		hb.add_child(abtn)


func accept_quest(q_cfg: Dictionary, zone_tier: int) -> void:
	var req_lv: int = int(q_cfg["req_level"])
	if _get_hero_level() < req_lv:
		announcement_requested.emit("🔒 Bạn cần đạt Cấp %d mới nhận được nhiệm vụ này!" % req_lv)
		return
	active_quest = {
		"id": str(q_cfg["id"]),
		"zone_tier": zone_tier,
		"req_level": req_lv,
		"title": str(q_cfg["title"]),
		"target_id": str(q_cfg["target_id"]),
		"target_name": str(q_cfg["target_name"]),
		"count": int(q_cfg["count"]),
		"progress": 0,
		"exp": int(q_cfg["exp"]),
		"gold": int(q_cfg["gold"]),
		"is_boss": bool(q_cfg["is_boss"]),
	}
	announcement_requested.emit("📜 ĐÃ NHẬN NHIỆM VỤ: %s (0/%d %s) — Đi theo mũi tên vàng dưới chân!" % [
		str(active_quest["title"]), int(active_quest["count"]), str(active_quest["target_name"])
	])
	_refresh_tracker_ui()
	quest_state_changed.emit()


func on_monster_killed(monster_id: String) -> void:
	if active_quest.is_empty():
		return
	if str(active_quest["target_id"]) != monster_id:
		return
	var cur: int = int(active_quest["progress"])
	var req: int = int(active_quest["count"])
	if cur >= req:
		return
	cur += 1
	active_quest["progress"] = cur
	if cur >= req:
		announcement_requested.emit("🎉 HOÀN THÀNH NHIỆM VỤ: %s! Bấm phím [C] hoặc về gặp NPC nhận +%d EXP!" % [
			str(active_quest["title"]), int(active_quest["exp"])
		])
	_refresh_tracker_ui()


func claim_active_quest_reward() -> void:
	if active_quest.is_empty():
		return
	if int(active_quest["progress"]) < int(active_quest["count"]):
		return
	var qid: String = str(active_quest["id"])
	completed_quest_counts[qid] = int(completed_quest_counts.get(qid, 0)) + 1
	var exp_r: int = int(active_quest["exp"])
	var gold_r: int = int(active_quest["gold"])
	var qtitle: String = str(active_quest["title"])
	active_quest.clear()
	quest_reward_claimed.emit(exp_r, gold_r, qtitle)
	_refresh_tracker_ui()
	if is_board_open():
		refresh_quest_board_cards()


func _refresh_tracker_ui(dist_text: String = "") -> void:
	if _tracker_title_lbl == null or _tracker_prog_lbl == null or _tracker_claim_btn == null:
		return
	if active_quest.is_empty():
		_tracker_title_lbl.text = "📜 NHIỆM VỤ: Chưa nhận"
		_tracker_prog_lbl.text = "Lại gần NPC Giao Nhiệm Vụ (vòng xanh) hoặc bấm [J] để chọn nhiệm vụ theo Cấp!"
		_tracker_claim_btn.visible = false
		return
	var cur: int = int(active_quest["progress"])
	var req: int = int(active_quest["count"])
	var done: bool = cur >= req
	_tracker_title_lbl.text = "📜 [Lv.%d] %s" % [int(active_quest["req_level"]), str(active_quest["title"])]
	if done:
		_tracker_prog_lbl.text = "✅ Đã hạ đủ %d/%d %s!\nThưởng: +%d EXP · +%d Vàng" % [
			cur, req, str(active_quest["target_name"]), int(active_quest["exp"]), int(active_quest["gold"])
		]
		_tracker_claim_btn.visible = true
	else:
		var d_suffix: String = ("\n" + dist_text) if not dist_text.is_empty() else ""
		_tracker_prog_lbl.text = "⚔️ Tiêu diệt %s: %d / %d%s" % [str(active_quest["target_name"]), cur, req, d_suffix]
		_tracker_claim_btn.visible = false


func to_save_dict() -> Dictionary:
	return {
		"active_quest": active_quest.duplicate(true),
		"completed_quest_counts": completed_quest_counts.duplicate(true),
	}


func load_from_dict(data: Dictionary) -> void:
	active_quest.clear()
	completed_quest_counts.clear()
	var aq: Variant = data.get("active_quest", {})
	if aq is Dictionary and (aq as Dictionary).has("id") and (aq as Dictionary).has("count"):
		var aqd: Dictionary = (aq as Dictionary).duplicate(true)
		aqd["count"] = maxi(1, int(aqd.get("count", 1)))
		aqd["progress"] = clampi(int(aqd.get("progress", 0)), 0, int(aqd["count"]))
		active_quest = aqd
	var cc: Variant = data.get("completed_quest_counts", {})
	if cc is Dictionary:
		for k in (cc as Dictionary).keys():
			completed_quest_counts[str(k)] = maxi(0, int((cc as Dictionary)[k]))
	_refresh_tracker_ui()
	if is_board_open():
		refresh_quest_board_cards()


func get_npc_minimap_markers() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for n in npcs:
		var p3: Vector3 = n["pos"] as Vector3
		out.append({
			"pos": Vector2(p3.x, p3.z),
			"color": Color(0.24, 1.0, 0.58),
			"name": str((n["npc_cfg"] as Dictionary)["name"]),
		})
	return out


func _physics_process(delta: float) -> void:
	if hero_node == null:
		return
	_anim_time += delta
	var hpos: Vector3 = hero_node.global_position

	# 1. Animate nearby NPCs & detect closest NPC within interaction range
	var best_idx: int = -1
	var best_d: float = 999.0
	for idx in range(npcs.size()):
		var n: Dictionary = npcs[idx]
		var np: Vector3 = n["pos"] as Vector3
		var d: float = Vector2(hpos.x - np.x, hpos.z - np.z).length()
		if d < best_d:
			best_d = d
			best_idx = idx
		if d <= 75.0:
			var marker: Node3D = n["marker"] as Node3D
			marker.position.y = 2.72 + sin(_anim_time * 3.2 + float(idx)) * 0.14
			marker.rotation.y = _anim_time * 1.8
			var torso: Node3D = n["torso"] as Node3D
			torso.position.y = 0.72 + sin(_anim_time * 2.4 + float(idx)) * 0.025
			var pivot: Node3D = n["pivot"] as Node3D
			var arm_r: Node3D = n["arm_r"] as Node3D
			if d <= 10.5:
				var yaw: float = atan2(hpos.x - np.x, hpos.z - np.z)
				pivot.rotation.y = lerp_angle(pivot.rotation.y, yaw, clampf(delta * 7.0, 0.0, 1.0))
				# Friendly greeting wave!
				arm_r.rotation_degrees.x = lerpf(arm_r.rotation_degrees.x, -125.0, clampf(delta * 8.0, 0.0, 1.0))
				arm_r.rotation_degrees.z = sin(_anim_time * 7.5) * 20.0 - 15.0
			else:
				arm_r.rotation_degrees = arm_r.rotation_degrees.lerp(Vector3.ZERO, clampf(delta * 6.0, 0.0, 1.0))

	_nearest_npc_idx = best_idx if best_d <= 7.2 else -1

	# Passive HP regen & auto-claim when stepping inside NPC Safe Sanctuary Ring (<= 6.6m)
	if best_d <= 6.6 and playtest_controller != null:
		if not active_quest.is_empty() and int(active_quest["progress"]) >= int(active_quest["count"]):
			claim_active_quest_reward()
		if bool(playtest_controller.call("is_hero_alive")):
			var cur_hp: float = float(playtest_controller.get("hero_hp"))
			var max_hp: float = float(playtest_controller.get("hero_max_hp"))
			if cur_hp < max_hp:
				var next_hp: float = minf(max_hp, cur_hp + max_hp * 0.12 * delta)
				if playtest_controller.has_method("_set_hero_hp_synced"):
					playtest_controller.call("_set_hero_hp_synced", next_hp)
				else:
					playtest_controller.set("hero_hp", next_hp)

	if _interact_prompt_btn != null:
		if _nearest_npc_idx >= 0 and not is_board_open():
			var npc_c: Dictionary = npcs[_nearest_npc_idx]["npc_cfg"]
			var z_c: Dictionary = npcs[_nearest_npc_idx]["zone"]
			_interact_prompt_btn.text = "📜 %s (%s) — Bấm [J] mở Bảng Nhiệm Vụ" % [str(npc_c["name"]), str(z_c["level_range"])]
			_interact_prompt_btn.visible = true
		else:
			_interact_prompt_btn.visible = false

	# 2. Update 3D Golden Quest Guidance Compass Arrow under Hero's feet
	if _compass_pivot != null:
		if not active_quest.is_empty() and int(active_quest["progress"]) < int(active_quest["count"]) and camp_manager != null:
			var target_mob: Node3D = camp_manager.call("find_nearest_quest_target", hpos, str(active_quest["target_id"])) as Node3D
			if target_mob != null and is_instance_valid(target_mob):
				_compass_pivot.visible = true
				_compass_pivot.global_position = Vector3(hpos.x, hpos.y + 0.08, hpos.z)
				var dx: float = target_mob.global_position.x - hpos.x
				var dz: float = target_mob.global_position.z - hpos.z
				_compass_pivot.rotation.y = atan2(dx, dz)
				var pulse: float = 1.0 + sin(_anim_time * 6.0) * 0.12
				_compass_mesh.scale = Vector3(pulse, pulse, pulse)
				var dist_m: int = int(round(sqrt(dx * dx + dz * dz)))
				_refresh_tracker_ui("🧭 Mũi tên vàng dẫn đường: cách %dm" % dist_m)
			else:
				_compass_pivot.visible = false
				_refresh_tracker_ui("⏳ Đang chờ mục tiêu hồi sinh...")
		elif not active_quest.is_empty() and _nearest_npc_idx < 0 and best_idx >= 0:
			# Point back toward nearest NPC to turn in (or press [C])!
			var np2: Vector3 = npcs[best_idx]["pos"] as Vector3
			_compass_pivot.visible = true
			_compass_pivot.global_position = Vector3(hpos.x, hpos.y + 0.08, hpos.z)
			_compass_pivot.rotation.y = atan2(np2.x - hpos.x, np2.z - hpos.z)
		else:
			_compass_pivot.visible = false
