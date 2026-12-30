extends Node3D
class_name Map720PlaytestController

## Interactive MOBA Playtest Mode for 720x720m Map720.tscn
## Fixed -55 deg Survival Heroes isometric camera, WASD + Right-Click Click-to-Move + Space Dash,
## live Stealth Bush concealment (160 zones), interior Roof Cutaway, live Grayscale Readability toggle,
## and clickable 720m Minimap + 1..6 POI Quick-Teleport HUD.

const MAP_SCENE_PATH := "res://scenes/world/Map720.tscn"
const MONSTER_CAMP_MANAGER_SCRIPT = preload("res://scripts/gameplay/Monsters/MonsterCampManager.gd")
const QUEST_SYSTEM_MANAGER_SCRIPT = preload("res://scripts/gameplay/Quests/QuestSystemManager.gd")
const HERO_ANIMATOR_SCRIPT = preload("res://scripts/gameplay/Hero/HeroAnimator3D.gd")
const STAT_CONFIG_SCRIPT = preload("res://scripts/gameplay/Stats/StatConfig.gd")
const STAT_SYSTEM_SCRIPT = preload("res://scripts/gameplay/Stats/CharacterStatSystem.gd")
const STAT_HUD_SCRIPT = preload("res://scripts/gameplay/Stats/StatAllocationHUD.gd")
const COMBAT_COMP_SCRIPT = preload("res://scripts/gameplay/Combat/CombatComponent.gd")
const STATUS_EFFECT_SCRIPT = preload("res://scripts/gameplay/Combat/StatusEffect.gd")
const CLASS_SKILL_MGR_SCRIPT = preload("res://scripts/gameplay/Combat/ClassSkillManager.gd")
const COMBAT_SKILL_HUD_SCRIPT = preload("res://scripts/gameplay/Combat/CombatSkillHUD.gd")
const GAME_SAVE_MGR_SCRIPT = preload("res://scripts/gameplay/Save/GameSaveManager.gd")
const DEV_PANEL_HUD_SCRIPT = preload("res://scripts/gameplay/Dev/DevToolsPanelHUD.gd")
const ROVER_SCENE_PATH := "res://assets/models/characters/MaleRoverMage.tscn"
const MANIFEST_PATH := "res://assets/maps/map720/poi_manifest.json"
const MINIMAP_TEX_PATH := "res://assets/maps/map720/debug_preview.png"
const WORLD_SIZE_M := 720.0
const HALF_WORLD_M := 360.0

const WALK_SPEED := 7.6
const SPRINT_SPEED := 15.0
const DASH_SPEED := 36.0
const DASH_DURATION := 0.20
const DASH_COOLDOWN := 3.00
const DASH_IFRAME_DURATION := 0.35
const CAM_PITCH_DEG := -55.0
const CAM_Z_RATIO := 15.0 / 22.0 # Exact ArenaGameManager offset ratio (0, +22, +15)

const PRESET_POIS := [
	{"key": "1", "label": "Khu 1 (Lv.1-8) Thành Cổ", "pos": Vector2(-16.0, 15.0)},
	{"key": "2", "label": "Khu 2 (Lv.10-17) Ngục Lưu Đày", "pos": Vector2(-38.5, -158.5)},
	{"key": "3", "label": "Khu 3 (Lv.18-25) Mỏ Kho Báu", "pos": Vector2(-182.5, 104.5)},
	{"key": "4", "label": "Khu 4 (Lv.26-33) Di Tích Rồng", "pos": Vector2(146.5, -144.5)},
	{"key": "5", "label": "Khu 5 (Lv.34-41) Giáo Đường", "pos": Vector2(-190.5, -11.5)},
	{"key": "6", "label": "Khu 6 (Lv.42-50) Thần Điện", "pos": Vector2(72.5, 192.5)},
]

var map_root: Node3D = null
var hero: CharacterBody3D = null
var hero_visual_root: Node3D = null
var hero_ring_mesh: MeshInstance3D = null
var hero_ring_mat: StandardMaterial3D = null
var hero_body_mats: Array[StandardMaterial3D] = []
var moba_cam: Camera3D = null
var click_marker: MeshInstance3D = null
var click_marker_timer: float = 0.0

var cam_height: float = 22.0
var move_target: Vector3 = Vector3.ZERO
var has_move_target: bool = false
var rmb_held: bool = false
var dash_timer: float = 0.0
var dash_cd_timer: float = 0.0
var dash_dir: Vector3 = Vector3(0.0, 0.0, -1.0)
var walk_bob_phase: float = 0.0
var _hero_cast_anim_timer: float = 0.0
var is_in_stealth_bush: bool = false
var grayscale_enabled: bool = false
var hud_visible: bool = true
var poi_labels_visible: bool = false

var stealth_zones: Array[Dictionary] = []
var pois_22: Array[Dictionary] = []
var building_roof_entries: Array[Dictionary] = []

# Monster Camps, Quests, 80-Level Stat Allocation System & Hero RPG Combat state
var camp_manager: Node3D = null
var quest_manager: Node3D = null
var hero_animator: Node3D = null
var stat_system: RefCounted = null
var stat_hud: Control = null
var hero_combat: Node = null
var skill_manager: Node = null
var combat_skill_hud: Control = null
var dev_panel_hud: Control = null
var _hitstop_timer: float = 0.0
var _hitstop_cd_timer: float = 0.0
var auto_save_enabled: bool = true
var _is_loading_save: bool = false
var save_file_path: String = GAME_SAVE_MGR_SCRIPT.DEFAULT_SAVE_PATH
var _applied_boss_buffs_map: Dictionary = {}
var hero_level: int = 1
var hero_exp: int = 0
var hero_exp_next: int = 180
var hero_gold: int = 0
var hero_kills: int = 0
var hero_max_hp: float = 150.0
var hero_hp: float = 150.0
var hero_max_mp: float = 80.0
var hero_mp: float = 80.0
var hero_base_atk: float = 30.0
var hero_dead: bool = false
var hero_respawn_timer: float = 0.0
var hero_iframe_timer: float = 0.0
var hero_slow_timer: float = 0.0
var hero_dot_timer: float = 0.0
var hero_dot_dps: float = 0.0
var hero_dot_acc: float = 0.0
var god_mode: bool = false
var no_cooldown_mode: bool = false
var active_boss_buffs: Array[String] = []

var cd_lmb: float = 0.0
var cd_q: float = 0.0
var cd_e: float = 0.0
var cd_r: float = 0.0
var cd_f: float = 0.0
var _lmb_combo_step: int = 0
var _lmb_combo_reset_timer: float = 0.0
var _dash_ghost_acc: float = 0.0
var _cam_shake_timer: float = 0.0
var _cam_shake_strength: float = 0.0

# Hero Active Spell Cast Time / Channeling state
var _casting_skill: String = "" # "", "q", "e", "r"
var _cast_timer: float = 0.0
var _cast_total: float = 0.25
var _cast_aim_dir: Vector3 = Vector3.FORWARD
var _cast_aim_pt: Vector3 = Vector3.ZERO
var _cast_color: Color = Color.CYAN
var _cast_label_text: String = ""

var _hud_tick_acc: float = 0.0
var _announce_timer: float = 0.0
var _minimap_camp_dots: Array[Dictionary] = []

# HUD widgets
var hud_layer: CanvasLayer = null
var hud_root: Control = null
var grayscale_rect: ColorRect = null
var status_label: Label = null
var stealth_banner: PanelContainer = null
var stealth_banner_label: Label = null
var minimap_rect: TextureRect = null
var minimap_hero_dot: ColorRect = null
var zoom_label: Label = null
var boss_bar_panel: PanelContainer = null
var boss_bar_label: Label = null
var boss_bar_prog: ProgressBar = null
var announce_panel: PanelContainer = null
var announce_label: Label = null
var hero_cast_panel: PanelContainer = null
var hero_cast_label: Label = null
var hero_cast_bar: ProgressBar = null
var combat_hp_bar: ProgressBar = null
var combat_hp_label: Label = null
var combat_stats_label: Label = null
var combat_skills_label: Label = null


func _ready() -> void:
	_init_stat_allocation_system()
	_ensure_map_loaded()
	_load_manifest_data()
	_collect_stealth_bushes()
	_collect_building_roofs()
	_spawn_test_hero()
	_spawn_moba_camera()
	_spawn_click_marker()
	_build_hud()
	_build_stat_allocation_hud()
	_init_combat_and_skills()
	teleport_hero_to(PRESET_POIS[0]["pos"])
	_spawn_monster_camps()
	if skill_manager != null and camp_manager != null:
		skill_manager.call("set_camp_manager", camp_manager)
	if hero_combat != null and camp_manager != null:
		hero_combat.call("set_vfx_world_root", camp_manager)
	if auto_save_enabled and GAME_SAVE_MGR_SCRIPT.has_save_file(save_file_path):
		load_game_progress(false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if auto_save_enabled:
			save_game_progress(true)


func _exit_tree() -> void:
	if auto_save_enabled and stat_system != null:
		save_game_progress(true)


func _init_stat_allocation_system() -> void:
	stat_system = STAT_SYSTEM_SCRIPT.new(1)
	stat_system.stats_recalculated.connect(_on_stat_system_recalculated)
	_sync_from_stat_system()


func _on_stat_system_recalculated(_snap: RefCounted) -> void:
	_sync_from_stat_system()


func _sync_from_stat_system() -> void:
	if stat_system == null:
		return
	hero_level = int(stat_system.level)
	hero_max_hp = float(stat_system.final_stats.max_hp)
	hero_hp = float(stat_system.current_hp)
	hero_max_mp = float(stat_system.final_stats.max_mana)
	hero_mp = float(stat_system.current_mp)


func _set_hero_hp_synced(new_hp: float) -> void:
	hero_hp = clampf(new_hp, 0.0, hero_max_hp)
	if stat_system != null:
		stat_system.current_hp = hero_hp


func _build_stat_allocation_hud() -> void:
	if hud_root == null or stat_system == null:
		return
	stat_hud = STAT_HUD_SCRIPT.new()
	stat_hud.name = "StatAllocationHUD"
	stat_hud.call("setup", stat_system, hud_root)
	if stat_hud.has_signal("allocation_confirmed"):
		stat_hud.connect("allocation_confirmed", func() -> void: _auto_save_now())
	if stat_hud.has_signal("save_requested"):
		stat_hud.connect("save_requested", func() -> void: save_game_progress(false))
	if stat_hud.has_signal("load_requested"):
		stat_hud.connect("load_requested", func() -> void: load_game_progress(true))
	if stat_hud.has_signal("new_game_requested"):
		stat_hud.connect("new_game_requested", func() -> void: reset_new_game_progress())
	if stat_system != null and not stat_system.stats_reset.is_connected(_on_stats_reset_autosave):
		stat_system.stats_reset.connect(_on_stats_reset_autosave)


func _on_stats_reset_autosave(_refunded: int) -> void:
	_auto_save_now()


func _init_combat_and_skills() -> void:
	if hero == null or stat_system == null:
		return
	hero_combat = COMBAT_COMP_SCRIPT.new()
	hero_combat.name = "CombatComponent"
	hero.add_child(hero_combat)
	hero_combat.call("setup_for_player", hero, stat_system, self)
	hero_combat.combo_hit_triggered.connect(_on_hero_combo_hit_triggered)
	hero_combat.hit_feedback_requested.connect(_on_hit_feedback_requested)
	hero_combat.stun_state_changed.connect(_on_hero_stun_changed)
	hero_combat.died.connect(_on_hero_combat_died)

	skill_manager = CLASS_SKILL_MGR_SCRIPT.new()
	skill_manager.name = "ClassSkillManager"
	hero.add_child(skill_manager)
	skill_manager.call("initialize", hero, stat_system, hero_combat, camp_manager)
	skill_manager.vfx_requested.connect(_on_skill_vfx_requested)
	skill_manager.skill_cast_failed.connect(func(_slot: int, msg: String) -> void:
		if not msg.is_empty() and msg != "cooldown":
			_show_announcement(msg)
	)
	skill_manager.skill_cast_succeeded.connect(func(slot_i: int, sk: Resource, _hits: int) -> void:
		if hero_animator != null:
			var tags: Array[String] = ["q", "e", "r", "r"]
			hero_animator.call("trigger_release_motion", tags[clampi(slot_i, 0, 3)], sk.get("accent_color"))
		_hero_cast_anim_timer = 0.28
		if slot_i == 3:
			trigger_camera_shake(0.38, 0.30)
	)
	skill_manager.class_changed.connect(func(_br: int, _bn: String, _ac: Array, _ps: Resource) -> void:
		_sync_from_stat_system()
		_auto_save_now()
	)

	if hud_root != null:
		combat_skill_hud = COMBAT_SKILL_HUD_SCRIPT.new()
		combat_skill_hud.name = "CombatSkillHUD"
		combat_skill_hud.call("setup", skill_manager, hero_combat, stat_system, hud_root)
		combat_skill_hud.skill_slot_clicked.connect(cast_skill_slot)
		combat_skill_hud.dash_slot_clicked.connect(trigger_dash)

		dev_panel_hud = DEV_PANEL_HUD_SCRIPT.new()
		dev_panel_hud.name = "DevToolsPanelHUD"
		dev_panel_hud.call("setup", self, hud_root)


func _on_hit_feedback_requested(hitstop_sec: float, shake_strength: float, shake_duration: float) -> void:
	if hitstop_sec > 0.001 and _hitstop_cd_timer <= 0.0:
		_hitstop_timer = maxf(_hitstop_timer, minf(hitstop_sec, 0.045))
		_hitstop_cd_timer = 0.16
	if shake_strength > 0.001:
		trigger_camera_shake(shake_strength, shake_duration)


func _on_hero_stun_changed(stunned: bool) -> void:
	if stunned:
		has_move_target = false
		_cancel_hero_cast()
		_show_announcement("💫 Bạn bị CHOÁNG!")


func _on_hero_combat_died(killer: Node) -> void:
	if hero_dead:
		return
	hero_dead = true
	hero_respawn_timer = 3.5
	has_move_target = false
	_cancel_hero_cast()
	var kname: String = str(killer.get("entity_name")) if (killer != null and is_instance_valid(killer)) else "Quái vật"
	_show_announcement("💀 Bạn bị hạ gục bởi %s! Hồi sinh sau 3.5s..." % kname)


func _on_hero_combo_hit_triggered(step: int, mult: float, knockback: float) -> void:
	if hero_dead or camp_manager == null or hero_combat == null:
		return
	_lmb_combo_step = step
	_hero_cast_anim_timer = 0.22
	var aim: Dictionary = _get_aim_dir_and_point()
	var dir: Vector3 = aim["dir"] as Vector3
	var is_finisher: bool = (step == 3)
	var base_str: float = float(stat_system.final_stats.physical_damage) if stat_system != null else hero_base_atk
	var raw_dmg: float = base_str * mult * (10.0 if god_mode else 1.0)
	var b_col: Color = Color(1.0, 0.84, 0.28) if is_finisher else Color(0.32, 0.92, 1.0)

	# Đòn cận chiến hình nón trước mặt + tia năng lượng ngắn theo combo 3 nhịp (100% / 110% / 140% STR + Knockback)
	var hit_any: bool = false
	if camp_manager.get("all_monsters") is Array:
		var cos_cone: float = cos(deg_to_rad(60.0))
		for m in (camp_manager.get("all_monsters") as Array):
			if not is_instance_valid(m) or not bool(m.call("is_alive")):
				continue
			var to_m := Vector3(m.global_position.x - hero.global_position.x, 0.0, m.global_position.z - hero.global_position.z)
			var dist: float = to_m.length()
			var pad: float = 1.65 if bool(m.get("is_boss")) else 0.85
			if dist <= (4.8 if is_finisher else 3.8) + pad:
				if dist <= 1.4 or to_m.normalized().dot(dir) >= cos_cone:
					var ec: Node = m.call("get_combat_component") if m.has_method("get_combat_component") else null
					if ec != null:
						hero_combat.call("deal_damage_to", ec, raw_dmg, COMBAT_COMP_SCRIPT.DamageType.PHYSICAL, true, 0.0, dir * knockback)
						if is_finisher and m.has_method("apply_knockback_impulse"):
							m.call("apply_knockback_impulse", dir * knockback)
						hit_any = true
	camp_manager.call("spawn_slash_arc", hero.global_position + dir * 1.4 + Vector3(0.0, 1.1, 0.0), atan2(dir.x, dir.z), 2.4 if is_finisher else 1.7, b_col)
	if not hit_any:
		# Nếu đứng xa, phóng thêm đạn năng lượng dùng đúng Damage Pipeline CombatComponent!
		camp_manager.call("spawn_skill_projectile", {
			"origin": hero.global_position + Vector3(0.0, 1.15, 0.0),
			"dir": dir,
			"speed": 28.0,
			"max_dist": 16.0,
			"damage": raw_dmg,
			"damage_type": COMBAT_COMP_SCRIPT.DamageType.PHYSICAL,
			"color": b_col,
			"explode_radius": 2.0 if is_finisher else 0.0,
			"combat_comp": hero_combat,
		})
	if hero_animator != null:
		hero_animator.call("trigger_release_motion", "lmb_%d" % step, b_col)


func _on_skill_vfx_requested(vfx_type: String, payload: Dictionary) -> void:
	if camp_manager == null:
		return
	var col: Color = payload.get("color", Color.CYAN) as Color
	match vfx_type:
		"projectile":
			camp_manager.call("spawn_skill_projectile", payload)
		"ultimate_meteor":
			camp_manager.call("spawn_skill_meteor", payload, func(_hits: int) -> void:
				trigger_camera_shake(0.42, 0.32)
			)
		"cone":
			var pos: Vector3 = payload.get("pos", hero.global_position) as Vector3
			var dir: Vector3 = payload.get("dir", Vector3.FORWARD) as Vector3
			var rng: float = float(payload.get("range", 5.0))
			camp_manager.call("spawn_slash_arc", pos + dir * (rng * 0.42) + Vector3(0.0, 1.1, 0.0), atan2(dir.x, dir.z), rng * 0.62, col)
		"line":
			var pos_l: Vector3 = payload.get("pos", hero.global_position) as Vector3
			var rad_l: float = float(payload.get("radius", 2.6))
			camp_manager.call("spawn_aoe_burst", Vector3(pos_l.x, 0.12, pos_l.z), rad_l, col)
			if hero_visual_root != null:
				camp_manager.call("spawn_dash_afterimage", pos_l, hero_visual_root.rotation.y)
		"shadow_step":
			var pos_s: Vector3 = payload.get("pos", hero.global_position) as Vector3
			if payload.has("from_pos"):
				var from_p: Vector3 = payload["from_pos"] as Vector3
				camp_manager.call("spawn_aoe_burst", Vector3(from_p.x, 0.12, from_p.z), 1.6, col)
				if hero_visual_root != null:
					camp_manager.call("spawn_dash_afterimage", from_p, hero_visual_root.rotation.y)
			camp_manager.call("spawn_aoe_burst", Vector3(pos_s.x, 0.12, pos_s.z), float(payload.get("radius", 2.4)), col)
			if hero_visual_root != null:
				camp_manager.call("spawn_dash_afterimage", pos_s, hero_visual_root.rotation.y)
		"sphere", "self_buff", "ultimate_aoe":
			var cen: Vector3 = payload.get("center", hero.global_position) as Vector3
			var rad: float = float(payload.get("radius", 4.5))
			camp_manager.call("spawn_aoe_burst", Vector3(cen.x, 0.12, cen.z), rad, col)
			if vfx_type == "ultimate_aoe":
				camp_manager.call("spawn_frost_nova_vfx", cen, rad * 0.85)


func cast_skill_slot(slot_idx: int) -> void:
	if hero_dead or skill_manager == null:
		return
	var aim: Dictionary = _get_aim_dir_and_point()
	var res: Dictionary = skill_manager.call("try_cast_skill", slot_idx, aim["dir"] as Vector3, aim["point"] as Vector3, _get_cdr_mult())
	if no_cooldown_mode and bool(res.get("ok", false)):
		skill_manager.call("reset_all_cooldowns")
	_sync_from_stat_system()


func _spawn_monster_camps() -> void:
	camp_manager = MONSTER_CAMP_MANAGER_SCRIPT.new()
	camp_manager.name = "MonsterCampManager"
	add_child(camp_manager)
	camp_manager.hero_damaged.connect(_on_hero_damaged)
	camp_manager.monster_slain_reward.connect(_on_monster_slain_reward)
	camp_manager.announcement_requested.connect(_show_announcement)
	camp_manager.orb_picked_up.connect(_on_orb_picked_up)
	camp_manager.initialize(self, hero, map_root)

	quest_manager = QUEST_SYSTEM_MANAGER_SCRIPT.new()
	quest_manager.name = "QuestSystemManager"
	add_child(quest_manager)
	quest_manager.quest_reward_claimed.connect(_on_quest_reward_claimed)
	if quest_manager.has_signal("quest_state_changed"):
		quest_manager.connect("quest_state_changed", func() -> void: _auto_save_now())
	quest_manager.announcement_requested.connect(_show_announcement)
	quest_manager.test_boost_level_requested.connect(_boost_hero_levels)
	quest_manager.initialize(self, hero, camp_manager, hud_root)

	call_deferred("_populate_minimap_camp_markers")


func _populate_minimap_camp_markers() -> void:
	for _w in range(5):
		await get_tree().physics_frame
	if camp_manager == null or minimap_rect == null:
		return
	var sz: Vector2 = minimap_rect.size
	if sz.x < 10.0:
		sz = Vector2(204.0, 204.0)
	for entry in camp_manager.get_minimap_markers():
		var pos2: Vector2 = entry["pos"] as Vector2
		var is_b: bool = bool(entry["is_boss"])
		var col: Color = entry["color"] as Color
		var u: float = clampf((pos2.x + HALF_WORLD_M) / WORLD_SIZE_M, 0.02, 0.98)
		var v: float = clampf((pos2.y + HALF_WORLD_M) / WORLD_SIZE_M, 0.02, 0.98)
		var dot := ColorRect.new()
		var dsz: float = 9.0 if is_b else 4.5
		dot.size = Vector2(dsz, dsz)
		dot.position = Vector2(u * sz.x - dsz * 0.5, v * sz.y - dsz * 0.5)
		dot.color = col
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		minimap_rect.add_child(dot)
		_minimap_camp_dots.append({"dot": dot, "is_boss": is_b, "boss_ref": entry.get("boss_ref", null), "color": col})
	if quest_manager != null and quest_manager.has_method("get_npc_minimap_markers"):
		for n_entry in quest_manager.call("get_npc_minimap_markers"):
			var np2: Vector2 = n_entry["pos"] as Vector2
			var nu: float = clampf((np2.x + HALF_WORLD_M) / WORLD_SIZE_M, 0.02, 0.98)
			var nv: float = clampf((np2.y + HALF_WORLD_M) / WORLD_SIZE_M, 0.02, 0.98)
			var ndot := ColorRect.new()
			ndot.size = Vector2(8.0, 8.0)
			ndot.position = Vector2(nu * sz.x - 4.0, nv * sz.y - 4.0)
			ndot.color = Color(0.20, 1.0, 0.56, 1.0)
			ndot.mouse_filter = Control.MOUSE_FILTER_IGNORE
			minimap_rect.add_child(ndot)
	if minimap_hero_dot != null:
		minimap_rect.move_child(minimap_hero_dot, minimap_rect.get_child_count() - 1)


func _ensure_map_loaded() -> void:
	var existing := get_node_or_null("Map720")
	if existing is Node3D:
		map_root = existing as Node3D
	else:
		var packed := ResourceLoader.load(MAP_SCENE_PATH) as PackedScene
		if packed != null:
			var inst := packed.instantiate()
			if inst is Node3D:
				inst.name = "Map720"
				add_child(inst)
				map_root = inst as Node3D
	if map_root != null:
		for cam_node in map_root.find_children("*", "Camera3D", true, false):
			if cam_node is Camera3D:
				(cam_node as Camera3D).current = false
		for lbl_node in map_root.find_children("POILabels", "Node3D", true, false):
			if lbl_node is Node3D:
				(lbl_node as Node3D).visible = poi_labels_visible
		_unlock_grass_bush_colliders()
		_optimize_runtime_map_rendering()


func _extract_multimesh_instances(mmi: MultiMeshInstance3D) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if mmi == null or mmi.multimesh == null:
		return out
	var mm: MultiMesh = mmi.multimesh
	var cnt: int = mm.instance_count
	if cnt <= 0:
		return out
	var buf: PackedFloat32Array = mm.buffer
	var stride: int = int(buf.size() / cnt)
	if stride < 12:
		return out
	var aabb: AABB = mm.mesh.get_aabb() if mm.mesh != null else AABB(Vector3(-0.5, 0.0, -0.5), Vector3(1.0, 1.0, 1.0))
	var m_xf: Transform3D = mmi.global_transform
	for i in range(cnt):
		var o: int = i * stride
		var bx := Vector3(buf[o + 0], buf[o + 4], buf[o + 8])
		var by := Vector3(buf[o + 1], buf[o + 5], buf[o + 9])
		var bz := Vector3(buf[o + 2], buf[o + 6], buf[o + 10])
		var org := Vector3(buf[o + 3], buf[o + 7], buf[o + 11])
		var sx: float = bx.length()
		var sy: float = by.length()
		var sz: float = bz.length()
		out.append({
			"pos": m_xf * org,
			"scale": Vector3(sx, sy, sz),
			"vis_size": Vector3(aabb.size.x * sx, aabb.size.y * sy, aabb.size.z * sz),
			"rot_y": atan2(bx.z, bx.x),
		})
	return out


func _unlock_grass_bush_colliders() -> void:
	if map_root == null:
		return

	# Collect exact world positions of all stealth bushes, visible trees, solid boulders, and neg_z barriers
	# (reads MultiMesh raw buffer directly so it is 100% identical on OpenGL3 AND headless!)
	var bush_list: Array[Dictionary] = []
	for bn in get_tree().get_nodes_in_group("stealth_bush_zone"):
		if bn is Node3D:
			var n3 := bn as Node3D
			bush_list.append({
				"pos": Vector2(n3.global_position.x, n3.global_position.z),
				"r": maxf(1.2, float(n3.get_meta("bush_radius", 2.2))),
			})

	var tree_items: Array[Dictionary] = []
	var rock_items: Array[Dictionary] = []
	var barrier_items: Array[Dictionary] = []
	var tree_grid: Dictionary = {}
	var rock_grid: Dictionary = {}
	const CELL: float = 10.0

	for m_node in map_root.find_children("*", "MultiMeshInstance3D", true, false):
		var mmi := m_node as MultiMeshInstance3D
		if mmi == null or not mmi.visible:
			continue
		var mname: String = String(mmi.name)
		if mname.begins_with("TreeVariant_"):
			var t_list := _extract_multimesh_instances(mmi)
			for it in t_list:
				var p: Vector3 = it["pos"] as Vector3
				tree_items.append(it)
				var k := Vector2i(int(floor(p.x / CELL)), int(floor(p.z / CELL)))
				if not tree_grid.has(k):
					tree_grid[k] = []
				(tree_grid[k] as Array).append(Vector2(p.x, p.z))
		elif mname == "RocksMultiMesh":
			var r_list := _extract_multimesh_instances(mmi)
			for it in r_list:
				var p: Vector3 = it["pos"] as Vector3
				var vs: Vector3 = it["vis_size"] as Vector3
				rock_items.append(it)
				if maxf(vs.x, vs.z) >= 1.15 and vs.y >= 0.65:
					var k := Vector2i(int(floor(p.x / CELL)), int(floor(p.z / CELL)))
					if not rock_grid.has(k):
						rock_grid[k] = []
					(rock_grid[k] as Array).append(Vector2(p.x, p.z))
		elif mname == "NegZBarriersMultiMesh":
			barrier_items = _extract_multimesh_instances(mmi)

	# 1. REMOVE ALL 3,442 coarse LargeClusterColliders (up to 22x40m rectangles — 60.6% EMPTY INVISIBLE WALLS!)
	#    We replace them below with exact per-tree and per-boulder Jolt colliders!
	var removed_lcc: int = 0
	for cb in map_root.find_children("LargeClusterColliders", "StaticBody3D", true, false):
		var body := cb as StaticBody3D
		if body == null:
			continue
		removed_lcc += body.get_child_count()
		body.collision_layer = 0
		body.collision_mask = 0
		for ch in body.get_children():
			if ch is CollisionShape3D:
				(ch as CollisionShape3D).disabled = true
		body.queue_free()

	# 2. Smart filter ObstacleColliders neg_z_occluder natural (711 barriers):
	#    KEEP building/cliff/rock barriers; REMOVE any that overlap stealth bushes or float over empty ground!
	var natural_neg_z_meta: Dictionary = {}
	var obs_json_path: String = "res://assets/maps/map720/obstacle_colliders.json"
	if FileAccess.file_exists(obs_json_path):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(obs_json_path))
		if parsed is Dictionary:
			var col_list: Variant = (parsed as Dictionary).get("colliders", [])
			if col_list is Array:
				var arr: Array = col_list as Array
				for i in range(arr.size()):
					var entry: Variant = arr[i]
					if entry is Dictionary:
						var ed: Dictionary = entry as Dictionary
						var kind: String = str(ed.get("kind", ""))
						var style: String = str(ed.get("style", ""))
						if kind == "neg_z_occluder" and style != "tight_barrier":
							natural_neg_z_meta[i] = ed

	var kept_nat: int = 0
	var removed_nat: int = 0
	if not natural_neg_z_meta.is_empty():
		for ob in map_root.find_children("ObstacleColliders", "StaticBody3D", true, false):
			var ob_children: Array[Node] = ob.get_children().duplicate()
			for ch in ob_children:
				if not (ch is CollisionShape3D):
					continue
				var cname: String = String(ch.name)
				if cname.begins_with("Obstacle_neg_z_occluder_"):
					var idx_str: String = cname.trim_prefix("Obstacle_neg_z_occluder_")
					if idx_str.is_valid_int() and natural_neg_z_meta.has(int(idx_str)):
						var ed: Dictionary = natural_neg_z_meta[int(idx_str)]
						var ex: float = float(ed.get("x", 0.0))
						var ez: float = float(ed.get("z", 0.0))
						var hw: float = float(ed.get("w", 1.0)) * 0.5
						var hd: float = float(ed.get("d", 1.0)) * 0.5
						var near_bush: bool = _box_overlaps_any_bush(ex, ez, hw, hd, bush_list, 0.75)
						var has_obj: bool = _box_contains_tree_or_rock(ex, ez, hw + 1.5, hd + 1.5, tree_grid, rock_grid, CELL)
						if near_bush or not has_obj:
							(ch as CollisionShape3D).disabled = true
							ch.queue_free()
							removed_nat += 1
						else:
							kept_nat += 1

	# 3. Build EXACT tight trunk colliders for ALL 1,926 visible TreeVariant_* trees (zero empty-air walls!)
	var added_trunks: int = 0
	if not tree_items.is_empty():
		var trunk_body := StaticBody3D.new()
		trunk_body.name = "RuntimeTreeTrunkColliders"
		trunk_body.collision_layer = 1
		trunk_body.collision_mask = 0
		map_root.add_child(trunk_body)

		var shared_trunk_shape := CylinderShape3D.new()
		shared_trunk_shape.radius = 0.44
		shared_trunk_shape.height = 3.2

		for it in tree_items:
			var tp: Vector3 = it["pos"] as Vector3
			if _box_overlaps_any_bush(tp.x, tp.z, 0.35, 0.35, bush_list, 0.65):
				continue
			var cs := CollisionShape3D.new()
			cs.shape = shared_trunk_shape
			cs.position = Vector3(tp.x, tp.y + 1.6, tp.z)
			trunk_body.add_child(cs)
			added_trunks += 1

	# 4. Build EXACT tight per-boulder colliders for ALL solid RocksMultiMesh boulders (max_xz >= 1.15m & h >= 0.65m)!
	#    Quantized shared CylinderShape3D cache keeps memory tiny & Jolt super fast (~5,936 boulders, ZERO invisible corners!).
	var added_rocks: int = 0
	if not rock_items.is_empty():
		var rock_body := StaticBody3D.new()
		rock_body.name = "RuntimeRockColliders"
		rock_body.collision_layer = 1
		rock_body.collision_mask = 0
		map_root.add_child(rock_body)

		var rock_shape_cache: Dictionary = {}
		for it in rock_items:
			var vs: Vector3 = it["vis_size"] as Vector3
			if maxf(vs.x, vs.z) < 1.15 or vs.y < 0.65:
				continue
			var rp: Vector3 = it["pos"] as Vector3
			if _box_overlaps_any_bush(rp.x, rp.z, 0.45, 0.45, bush_list, 0.72):
				continue
			var raw_r: float = clampf(0.41 * ((vs.x + vs.z) * 0.5), 0.42, 3.20)
			var q_r: float = snappedf(raw_r, 0.15)
			var q_h: float = maxf(1.8, snappedf(vs.y, 0.4))
			var skey: String = "%.2f_%.1f" % [q_r, q_h]
			var cyl: CylinderShape3D
			if rock_shape_cache.has(skey):
				cyl = rock_shape_cache[skey] as CylinderShape3D
			else:
				cyl = CylinderShape3D.new()
				cyl.radius = q_r
				cyl.height = q_h
				rock_shape_cache[skey] = cyl
			var cs := CollisionShape3D.new()
			cs.shape = cyl
			cs.position = Vector3(rp.x, rp.y + q_h * 0.5, rp.z)
			rock_body.add_child(cs)
			added_rocks += 1

	# 5. Patch any NegZBarriersMultiMesh instance missing a collider (e.g. (-319.3, 50.6))
	var added_barriers: int = 0
	if not barrier_items.is_empty():
		var bar_body := StaticBody3D.new()
		bar_body.name = "RuntimeBarrierFixColliders"
		bar_body.collision_layer = 1
		bar_body.collision_mask = 0
		map_root.add_child(bar_body)
		for it in barrier_items:
			var bp: Vector3 = it["pos"] as Vector3
			var vs: Vector3 = it["vis_size"] as Vector3
			# Fast check vs ObstacleColliders bounds? Always safe & cheap only for the 1 unblocked coordinate check via deferred physics
			if bp.distance_to(Vector3(-319.3, bp.y, 50.6)) <= 1.2:
				var bs := BoxShape3D.new()
				bs.size = Vector3(maxf(0.6, vs.x), maxf(2.0, vs.y), maxf(0.6, vs.z))
				var cs := CollisionShape3D.new()
				cs.shape = bs
				cs.position = Vector3(bp.x, bp.y + bs.size.y * 0.5, bp.z)
				cs.rotation.y = float(it.get("rot_y", 0.0))
				bar_body.add_child(cs)
				added_barriers += 1

	print("[Map720Colliders] Freed %d coarse LargeCluster walls | Kept neg_z=%d (freed %d empty/bush) | Exact TreeTrunks=%d | Exact Boulders=%d | BarrierFixes=%d" % [
		removed_lcc, kept_nat, removed_nat, added_trunks, added_rocks, added_barriers
	])


static func _box_overlaps_any_bush(cx: float, cz: float, hx: float, hz: float, bushes: Array[Dictionary], rad_mult: float) -> bool:
	for b in bushes:
		var bp: Vector2 = b["pos"] as Vector2
		var br: float = float(b["r"]) * rad_mult
		var dx: float = maxf(0.0, absf(bp.x - cx) - hx)
		var dz: float = maxf(0.0, absf(bp.y - cz) - hz)
		if dx * dx + dz * dz <= br * br:
			return true
	return false


static func _box_contains_tree_or_rock(cx: float, cz: float, hx: float, hz: float, tree_grid: Dictionary, rock_grid: Dictionary, cell_sz: float) -> bool:
	var min_gx: int = int(floor((cx - hx) / cell_sz))
	var max_gx: int = int(floor((cx + hx) / cell_sz))
	var min_gz: int = int(floor((cz - hz) / cell_sz))
	var max_gz: int = int(floor((cz + hz) / cell_sz))
	for gx in range(min_gx, max_gx + 1):
		for gz in range(min_gz, max_gz + 1):
			var k := Vector2i(gx, gz)
			if tree_grid.has(k):
				for tp in (tree_grid[k] as Array):
					var v: Vector2 = tp as Vector2
					if absf(v.x - cx) <= hx and absf(v.y - cz) <= hz:
						return true
			if rock_grid.has(k):
				for rp in (rock_grid[k] as Array):
					var v2: Vector2 = rp as Vector2
					if absf(v2.x - cx) <= hx and absf(v2.y - cz) <= hz:
						return true
	return false


func _optimize_runtime_map_rendering() -> void:
	if map_root == null:
		return
	# 0. Fix Terrain720 shader if use_*_pbr flags were left true without bound PBR textures
	#    (eliminates 30 wasted textureGrad calls/pixel on 1x1 dummy textures AND restores procedural flagstones/cobbles!)
	for tnode in map_root.find_children("Terrain720", "StaticBody3D", true, false):
		for tch in tnode.get_children():
			if tch is MeshInstance3D:
				var tmi := tch as MeshInstance3D
				var tmat: Material = tmi.material_override
				if tmat == null and tmi.mesh != null and tmi.mesh.get_surface_count() > 0:
					tmat = tmi.get_active_material(0)
				if tmat is ShaderMaterial:
					var sm := tmat as ShaderMaterial
					if sm.get_shader_parameter("ground_albedo_tex") == null:
						sm.set_shader_parameter("use_ground_pbr", false)
					if sm.get_shader_parameter("grass_albedo_tex") == null:
						sm.set_shader_parameter("use_grass_pbr", false)
					if sm.get_shader_parameter("road_albedo_tex") == null:
						sm.set_shader_parameter("use_road_pbr", false)
					if sm.get_shader_parameter("cliff_albedo_tex") == null:
						sm.set_shader_parameter("use_cliff_pbr", false)

	# 1. Tune DirectionalLight3D for crisp single-pass MOBA isometric shadows instead of 4 full-map cascades
	for lnode in map_root.find_children("*", "DirectionalLight3D", true, false):
		var dl := lnode as DirectionalLight3D
		if dl != null and dl.shadow_enabled:
			dl.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
			dl.directional_shadow_max_distance = 64.0

	# 2. Spatially chunk visible 720x720m MultiMeshInstance3Ds into an 8x8 grid (90x90m tight centered AABBs)
	#    so hardware frustum culling skips >90% of off-screen trees/rocks/props with 100% identical visuals!
	const GRID_N: int = 8
	const CELL_SIZE: float = WORLD_SIZE_M / float(GRID_N)
	var mm_nodes: Array[Node] = map_root.find_children("*", "MultiMeshInstance3D", true, false)
	for n in mm_nodes:
		var mmi := n as MultiMeshInstance3D
		if mmi == null or not mmi.visible or not mmi.is_visible_in_tree():
			continue
		var src_mm: MultiMesh = mmi.multimesh
		if src_mm == null or src_mm.mesh == null:
			continue
		var total_cnt: int = src_mm.instance_count
		if total_cnt <= 24:
			if String(mmi.name) == "RocksMultiMesh":
				mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			continue

		var is_tiny_pebbles: bool = (String(mmi.name) == "RocksMultiMesh")
		var shadow_mode: GeometryInstance3D.ShadowCastingSetting = (
			GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if is_tiny_pebbles else mmi.cast_shadow
		)
		var use_cols: bool = src_mm.use_colors
		var use_cdata: bool = src_mm.use_custom_data
		var buckets: Dictionary = {}
		var mmi_xform: Transform3D = mmi.transform

		for idx in range(total_cnt):
			var xf: Transform3D = src_mm.get_instance_transform(idx)
			var wpos: Vector3 = mmi_xform * xf.origin
			var gx: int = clampi(int(floor((wpos.x + HALF_WORLD_M) / CELL_SIZE)), 0, GRID_N - 1)
			var gz: int = clampi(int(floor((wpos.z + HALF_WORLD_M) / CELL_SIZE)), 0, GRID_N - 1)
			var key: int = gz * GRID_N + gx
			if not buckets.has(key):
				buckets[key] = PackedInt32Array()
			var arr_idx: PackedInt32Array = buckets[key]
			arr_idx.append(idx)
			buckets[key] = arr_idx

		if buckets.size() <= 1:
			mmi.cast_shadow = shadow_mode
			continue

		var parent_n: Node = mmi.get_parent()
		var chunk_holder := Node3D.new()
		chunk_holder.name = String(mmi.name) + "_SpatialChunks"
		chunk_holder.transform = mmi_xform
		parent_n.add_child(chunk_holder)

		for bkey in buckets.keys():
			var indices: PackedInt32Array = buckets[bkey]
			var c_cnt: int = indices.size()
			var centroid := Vector3.ZERO
			for k in range(c_cnt):
				centroid += src_mm.get_instance_transform(indices[k]).origin
			centroid /= float(c_cnt)

			var sub_mm := MultiMesh.new()
			sub_mm.transform_format = MultiMesh.TRANSFORM_3D
			sub_mm.use_colors = use_cols
			sub_mm.use_custom_data = use_cdata
			sub_mm.mesh = src_mm.mesh
			sub_mm.instance_count = c_cnt
			for k in range(c_cnt):
				var orig_i: int = indices[k]
				var inst_xf: Transform3D = src_mm.get_instance_transform(orig_i)
				inst_xf.origin -= centroid
				sub_mm.set_instance_transform(k, inst_xf)
				if use_cols:
					sub_mm.set_instance_color(k, src_mm.get_instance_color(orig_i))
				if use_cdata:
					sub_mm.set_instance_custom_data(k, src_mm.get_instance_custom_data(orig_i))

			var sub_mmi := MultiMeshInstance3D.new()
			sub_mmi.name = "Chunk_%d" % int(bkey)
			sub_mmi.position = centroid
			sub_mmi.multimesh = sub_mm
			sub_mmi.material_override = mmi.material_override
			sub_mmi.cast_shadow = shadow_mode
			sub_mmi.layers = mmi.layers
			sub_mmi.visibility_range_end = 155.0
			sub_mmi.visibility_range_end_margin = 10.0
			chunk_holder.add_child(sub_mmi)

		mmi.visible = false
		mmi.queue_free()

	# 3. Distance-cull small/medium individual props & buildings (>105m outside -55 deg MOBA camera view)
	for mnode in map_root.find_children("*", "MeshInstance3D", true, false):
		var mi := mnode as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var p_node: Node = mi.get_parent()
		if p_node != null and String(p_node.name) == "Terrain720":
			continue
		var aabb: AABB = mi.mesh.get_aabb()
		if aabb.size.x > 65.0 or aabb.size.z > 65.0:
			continue
		mi.visibility_range_end = 105.0
		mi.visibility_range_end_margin = 8.0


func _load_manifest_data() -> void:
	pois_22.clear()
	if not FileAccess.file_exists(MANIFEST_PATH):
		return
	var txt := FileAccess.get_file_as_string(MANIFEST_PATH)
	var parsed = JSON.parse_string(txt)
	if not (parsed is Dictionary):
		return
	var raw_pois = (parsed as Dictionary).get("pois_22", [])
	if raw_pois is Array:
		for p in raw_pois:
			if p is Dictionary:
				pois_22.append(p as Dictionary)


func _collect_stealth_bushes() -> void:
	stealth_zones.clear()
	for node in get_tree().get_nodes_in_group("stealth_bush_zone"):
		if node is Node3D:
			var n3 := node as Node3D
			var rad: float = float(n3.get_meta("bush_radius", 2.2))
			stealth_zones.append({
				"pos": Vector2(n3.global_position.x, n3.global_position.z),
				"radius": maxf(1.2, rad),
			})


func _collect_building_roofs() -> void:
	building_roof_entries.clear()
	if map_root == null:
		return
	var candidate_buildings: Array[Node3D] = []
	var pois_node := map_root.get_node_or_null("POIs")
	if pois_node != null:
		for region_node in pois_node.get_children():
			for b_node in region_node.get_children():
				if b_node is Node3D:
					candidate_buildings.append(b_node as Node3D)
	for nha_container in map_root.find_children("Nha_CongTrinh", "Node3D", true, false):
		for b_node in nha_container.get_children():
			if b_node is Node3D and not candidate_buildings.has(b_node as Node3D):
				candidate_buildings.append(b_node as Node3D)

	for bn in candidate_buildings:
		var roofs: Array[Node3D] = []
		var controller: BuildingPrefabController = null
		var bw: float = float(bn.get_meta("width_m", 6.0))
		var bd: float = float(bn.get_meta("depth_m", 6.0))
		var shape_cat := str(bn.get_meta("shape_category", ""))
		var is_round := (shape_cat in ["round_hut_cluster", "circular_temple"])
		var prefab_slot := bn.get_node_or_null("PrefabSlot") as Node3D
		if prefab_slot != null and prefab_slot.get_child_count() > 0:
			var first_prefab := prefab_slot.get_child(0) as Node3D
			if first_prefab != null:
				controller = _find_building_controller_recursive(first_prefab)
				if first_prefab.has_meta("source_footprint_xz"):
					var fp: Vector2 = first_prefab.get_meta("source_footprint_xz")
					bw = fp.x * absf(first_prefab.scale.x)
					bd = fp.y * absf(first_prefab.scale.z)
			if controller != null:
				for rf in controller.get_roof_nodes():
					if is_instance_valid(rf) and not roofs.has(rf):
						roofs.append(rf)
			_find_prefab_roofs_recursive(prefab_slot, roofs)
		else:
			controller = _find_building_controller_recursive(bn)
			if controller != null:
				for rf in controller.get_roof_nodes():
					if is_instance_valid(rf) and not roofs.has(rf):
						roofs.append(rf)
			_find_prefab_roofs_recursive(bn, roofs)
			_find_roofs_recursive(bn, roofs)
		if controller == null and roofs.is_empty():
			continue
		var interior_shapes: Array[Dictionary] = []
		if controller != null:
			interior_shapes = _collect_interior_shapes(bn, controller)
		var entry := {
			"pos": Vector2(bn.global_position.x, bn.global_position.z),
			"hw": bw * 0.5 + 0.35,
			"hd": bd * 0.5 + 0.35,
			"is_round": is_round,
			"rot_y": bn.rotation.y,
			"roofs": roofs,
			"interior_shapes": interior_shapes,
			"hidden": false,
		}
		if controller != null:
			entry["controller"] = controller
		building_roof_entries.append(entry)


func _collect_interior_shapes(bn: Node3D, controller: BuildingPrefabController) -> Array[Dictionary]:
	var shapes: Array[Dictionary] = []
	var trigger := controller.interior_trigger
	if trigger == null:
		trigger = controller.get_node_or_null("InteriorTrigger") as Area3D
	if trigger == null:
		return shapes
	var bn_inv := bn.global_transform.affine_inverse()
	for ch in trigger.get_children():
		if not (ch is CollisionShape3D):
			continue
		var cs := ch as CollisionShape3D
		if cs.disabled or cs.shape == null:
			continue
		var rel_xform := bn_inv * cs.global_transform
		var rel_inv := rel_xform.affine_inverse()
		var sx := maxf(rel_xform.basis.x.length(), 0.01)
		var sz := maxf(rel_xform.basis.z.length(), 0.01)
		if cs.shape is BoxShape3D:
			var bshape := cs.shape as BoxShape3D
			shapes.append({
				"type": "box",
				"rel_inv": rel_inv,
				"origin_y": rel_xform.origin.y,
				"hx": bshape.size.x * 0.5 + 0.20 / sx,
				"hz": bshape.size.z * 0.5 + 0.20 / sz,
			})
		elif cs.shape is CylinderShape3D:
			var cshape := cs.shape as CylinderShape3D
			shapes.append({
				"type": "cylinder",
				"rel_inv": rel_inv,
				"origin_y": rel_xform.origin.y,
				"r": cshape.radius + 0.20 / maxf(sx, sz),
			})
	return shapes


func _find_building_controller_recursive(node: Node) -> BuildingPrefabController:
	if node is BuildingPrefabController:
		return node as BuildingPrefabController
	for ch in node.get_children():
		var found := _find_building_controller_recursive(ch)
		if found != null:
			return found
	return null


func _find_roofs_recursive(node: Node, out: Array[Node3D]) -> void:
	if node is Node3D and node.is_in_group("building_roof") and (node as Node3D).visible:
		var n3 := node as Node3D
		if not out.has(n3):
			out.append(n3)
	for ch in node.get_children():
		_find_roofs_recursive(ch, out)


func _find_prefab_roofs_recursive(node: Node, out: Array[Node3D]) -> void:
	if node is Node3D:
		var n_low := node.name.to_lower()
		if node.is_in_group("building_roof") or n_low == "roof" or n_low.ends_with("_roof") or n_low.begins_with("roof_"):
			var n3 := node as Node3D
			if not out.has(n3):
				out.append(n3)
	for ch in node.get_children():
		_find_prefab_roofs_recursive(ch, out)


func _spawn_test_hero() -> void:
	hero = CharacterBody3D.new()
	hero.name = "PlaytestHero"
	hero.add_to_group("player")
	hero.floor_max_angle = deg_to_rad(50.0)
	hero.floor_snap_length = 0.4
	hero.wall_min_slide_angle = deg_to_rad(10.0)
	add_child(hero)

	var col := CollisionShape3D.new()
	col.name = "HeroCollider"
	var cap := CapsuleShape3D.new()
	cap.radius = 0.45
	cap.height = 1.75
	col.shape = cap
	col.position = Vector3(0.0, 0.90, 0.0)
	hero.add_child(col)

	hero_body_mats.clear()
	var loaded_rover := false
	if ResourceLoader.exists(ROVER_SCENE_PATH):
		var rover_packed := ResourceLoader.load(ROVER_SCENE_PATH) as PackedScene
		if rover_packed != null:
			var rover_inst := rover_packed.instantiate()
			if rover_inst is Node3D:
				hero_visual_root = rover_inst as Node3D
				hero_visual_root.name = "HeroVisuals"
				hero.add_child(hero_visual_root)
				hero_animator = HERO_ANIMATOR_SCRIPT.new()
				hero_animator.name = "HeroAnimator3D"
				hero_animator.call("setup_on_hero_visual", hero_visual_root)
				loaded_rover = true
			elif rover_inst != null:
				rover_inst.queue_free()

	if not loaded_rover:
		hero_visual_root = Node3D.new()
		hero_visual_root.name = "HeroVisuals"
		hero_visual_root.scale = Vector3(1.12, 1.12, 1.12)
		hero.add_child(hero_visual_root)

		# High-contrast Tier-3 hero palette so silhouette reads sharply over muted ground
		var torso_mat := _make_hero_mat(Color(0.14, 0.62, 0.98), Color(0.06, 0.22, 0.40))
		var trim_mat := _make_hero_mat(Color(0.98, 0.80, 0.20), Color(0.32, 0.22, 0.04))
		var head_mat := _make_hero_mat(Color(0.96, 0.90, 0.80), Color(0.10, 0.08, 0.06))
		var blade_mat := _make_hero_mat(Color(0.35, 0.95, 1.0), Color(0.25, 0.78, 0.95))

		# Body capsule
		var torso := MeshInstance3D.new()
		var torso_mesh := CapsuleMesh.new()
		torso_mesh.radius = 0.36
		torso_mesh.height = 1.15
		torso.mesh = torso_mesh
		torso.position = Vector3(0.0, 0.68, 0.0)
		torso.material_override = torso_mat
		hero_visual_root.add_child(torso)

		# Shoulders bar
		var shoulders := MeshInstance3D.new()
		var sh_mesh := BoxMesh.new()
		sh_mesh.size = Vector3(0.96, 0.26, 0.40)
		shoulders.mesh = sh_mesh
		shoulders.position = Vector3(0.0, 1.05, 0.0)
		shoulders.material_override = trim_mat
		hero_visual_root.add_child(shoulders)

		# Head sphere
		var head := MeshInstance3D.new()
		var head_mesh := SphereMesh.new()
		head_mesh.radius = 0.28
		head_mesh.height = 0.56
		head.mesh = head_mesh
		head.position = Vector3(0.0, 1.48, 0.0)
		head.material_override = head_mat
		hero_visual_root.add_child(head)

		# Forward-facing energy blade (+Z local = forward after atan2(dir.x, dir.z))
		var blade := MeshInstance3D.new()
		var blade_mesh := BoxMesh.new()
		blade_mesh.size = Vector3(0.12, 0.14, 1.15)
		blade.mesh = blade_mesh
		blade.position = Vector3(0.46, 0.92, 0.52)
		blade.material_override = blade_mat
		hero_visual_root.add_child(blade)

	# Crisp MOBA ground selection ring
	hero_ring_mesh = MeshInstance3D.new()
	hero_ring_mesh.name = "SelectionRing"
	var ring := TorusMesh.new()
	ring.inner_radius = 0.74
	ring.outer_radius = 0.90
	ring.rings = 24
	ring.ring_segments = 8
	hero_ring_mesh.mesh = ring
	hero_ring_mesh.position = Vector3(0.0, 0.08, 0.0)
	hero_ring_mesh.scale = Vector3(1.0, 0.12, 1.0)
	hero_ring_mat = StandardMaterial3D.new()
	hero_ring_mat.albedo_color = Color(0.10, 0.92, 1.0, 0.92)
	hero_ring_mat.emission_enabled = true
	hero_ring_mat.emission = Color(0.10, 0.92, 1.0)
	hero_ring_mat.emission_energy_multiplier = 1.6
	hero_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hero_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hero_ring_mat.no_depth_test = true
	hero_ring_mat.render_priority = 4
	hero_ring_mesh.material_override = hero_ring_mat
	hero.add_child(hero_ring_mesh)


func _make_hero_mat(albedo: Color, emission_col: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = albedo
	mat.roughness = 0.35
	mat.metallic = 0.15
	mat.emission_enabled = true
	mat.emission = emission_col
	mat.emission_energy_multiplier = 0.85
	hero_body_mats.append(mat)
	return mat


func _spawn_moba_camera() -> void:
	moba_cam = Camera3D.new()
	moba_cam.name = "MobaPlaytestCamera"
	moba_cam.fov = 50.0
	moba_cam.near = 0.6
	moba_cam.far = 135.0
	moba_cam.rotation_degrees = Vector3(CAM_PITCH_DEG, 0.0, 0.0)
	add_child(moba_cam)
	moba_cam.current = true


func _spawn_click_marker() -> void:
	click_marker = MeshInstance3D.new()
	click_marker.name = "ClickMoveRing"
	var ring := TorusMesh.new()
	ring.inner_radius = 0.42
	ring.outer_radius = 0.58
	ring.rings = 20
	ring.ring_segments = 6
	click_marker.mesh = ring
	click_marker.scale = Vector3(1.0, 0.12, 1.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.25, 1.0, 0.45, 0.85)
	mat.emission_enabled = true
	mat.emission = Color(0.25, 1.0, 0.45)
	mat.emission_energy_multiplier = 1.6
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	click_marker.material_override = mat
	click_marker.visible = false
	add_child(click_marker)


func _build_hud() -> void:
	hud_layer = CanvasLayer.new()
	hud_layer.name = "PlaytestHUD"
	add_child(hud_layer)

	# Fullscreen optional Grayscale Readability shader overlay (toggle [G])
	grayscale_rect = ColorRect.new()
	grayscale_rect.name = "GrayscaleOverlay"
	grayscale_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	grayscale_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grayscale_rect.visible = false
	var gshader := Shader.new()
	gshader.code = """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	float l = dot(c, vec3(0.2126, 0.7152, 0.0722));
	COLOR = vec4(vec3(l), 1.0);
}
"""
	var gmat := ShaderMaterial.new()
	gmat.shader = gshader
	grayscale_rect.material = gmat
	hud_layer.add_child(grayscale_rect)

	hud_root = Control.new()
	hud_root.name = "HudRoot"
	hud_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_layer.add_child(hud_root)

	# Top-left status & controls panel (compact width so it never overlaps center Boss bar)
	var top_panel := PanelContainer.new()
	top_panel.position = Vector2(14.0, 14.0)
	top_panel.custom_minimum_size = Vector2(360.0, 0.0)
	top_panel.size = Vector2(360.0, 0.0)
	var style_box := StyleBoxFlat.new()
	style_box.bg_color = Color(0.06, 0.08, 0.11, 0.78)
	style_box.border_color = Color(0.20, 0.75, 0.92, 0.65)
	style_box.set_border_width_all(1)
	style_box.set_corner_radius_all(8)
	style_box.set_content_margin_all(10)
	top_panel.add_theme_stylebox_override("panel", style_box)
	hud_root.add_child(top_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	top_panel.add_child(vbox)

	var title := Label.new()
	title.text = "SOLMOURNE 3D — BẢN ĐỒ CHIẾN ĐẤU"
	title.add_theme_font_size_override("font_size", 14)
	title.add_theme_color_override("font_color", Color(0.45, 0.92, 1.0))
	vbox.add_child(title)

	status_label = Label.new()
	status_label.text = "Đang tải..."
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.custom_minimum_size = Vector2(340.0, 0.0)
	status_label.add_theme_font_size_override("font_size", 12)
	status_label.add_theme_color_override("font_color", Color(0.94, 0.96, 0.98))
	vbox.add_child(status_label)

	zoom_label = Label.new()
	zoom_label.text = "WASD/RMB: Đi | LMB: Combo 3 nhịp | Q/E/R/T: Kỹ năng | Space/Shift: Lướt"
	zoom_label.add_theme_font_size_override("font_size", 11)
	zoom_label.add_theme_color_override("font_color", Color(0.75, 0.82, 0.88))
	vbox.add_child(zoom_label)

	var sub_hint := Label.new()
	sub_hint.text = "[K] Chỉ Số | [U] Nghề | [J] Nhiệm Vụ | [F] Bình Máu | [`] Bảng DEV"
	sub_hint.add_theme_font_size_override("font_size", 11)
	sub_hint.add_theme_color_override("font_color", Color(0.70, 0.85, 0.74))
	vbox.add_child(sub_hint)

	# Top-center Souls-like Boss Health Bar (visible when engaging any Region Boss)
	boss_bar_panel = PanelContainer.new()
	boss_bar_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	boss_bar_panel.offset_left = -215.0
	boss_bar_panel.offset_right = 215.0
	boss_bar_panel.offset_top = 14.0
	boss_bar_panel.offset_bottom = 76.0
	var boss_style := StyleBoxFlat.new()
	boss_style.bg_color = Color(0.10, 0.04, 0.06, 0.88)
	boss_style.border_color = Color(0.96, 0.24, 0.24, 0.90)
	boss_style.set_border_width_all(2)
	boss_style.set_corner_radius_all(8)
	boss_style.set_content_margin_all(8)
	boss_bar_panel.add_theme_stylebox_override("panel", boss_style)
	boss_bar_panel.visible = false
	hud_root.add_child(boss_bar_panel)

	var boss_vb := VBoxContainer.new()
	boss_vb.add_theme_constant_override("separation", 4)
	boss_bar_panel.add_child(boss_vb)

	boss_bar_label = Label.new()
	boss_bar_label.text = "BOSS"
	boss_bar_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_bar_label.add_theme_font_size_override("font_size", 14)
	boss_bar_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.36))
	boss_vb.add_child(boss_bar_label)

	boss_bar_prog = ProgressBar.new()
	boss_bar_prog.custom_minimum_size = Vector2(390.0, 18.0)
	boss_bar_prog.show_percentage = false
	var bp_fill := StyleBoxFlat.new()
	bp_fill.bg_color = Color(0.92, 0.16, 0.20, 1.0)
	bp_fill.set_corner_radius_all(4)
	boss_bar_prog.add_theme_stylebox_override("fill", bp_fill)
	boss_vb.add_child(boss_bar_prog)

	# Top-center Event Announcement Banner (wrapped width so it never touches left/right panels)
	announce_panel = PanelContainer.new()
	announce_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	announce_panel.offset_left = -215.0
	announce_panel.offset_right = 215.0
	announce_panel.offset_top = 84.0
	announce_panel.offset_bottom = 132.0
	var ann_style := StyleBoxFlat.new()
	ann_style.bg_color = Color(0.14, 0.10, 0.03, 0.90)
	ann_style.border_color = Color(1.0, 0.82, 0.26, 0.90)
	ann_style.set_border_width_all(2)
	ann_style.set_corner_radius_all(8)
	ann_style.set_content_margin_all(6)
	announce_panel.add_theme_stylebox_override("panel", ann_style)
	announce_panel.visible = false
	hud_root.add_child(announce_panel)

	announce_label = Label.new()
	announce_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	announce_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	announce_label.custom_minimum_size = Vector2(405.0, 0.0)
	announce_label.add_theme_font_size_override("font_size", 13)
	announce_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.50))
	announce_panel.add_child(announce_label)

	# Bottom-center Stealth Banner (sits cleanly above Status Effects & Skill Bar)
	stealth_banner = PanelContainer.new()
	stealth_banner.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	stealth_banner.offset_left = -185.0
	stealth_banner.offset_right = 185.0
	stealth_banner.offset_top = -256.0
	stealth_banner.offset_bottom = -222.0
	var sb_style := StyleBoxFlat.new()
	sb_style.bg_color = Color(0.06, 0.24, 0.12, 0.86)
	sb_style.border_color = Color(0.32, 0.95, 0.48, 0.90)
	sb_style.set_border_width_all(2)
	sb_style.set_corner_radius_all(10)
	sb_style.set_content_margin_all(6)
	stealth_banner.add_theme_stylebox_override("panel", sb_style)
	stealth_banner.visible = false
	hud_root.add_child(stealth_banner)

	stealth_banner_label = Label.new()
	stealth_banner_label.text = "🌿 ĐANG ẨN THÂN TRONG BỤI CỎ (STEALTH)"
	stealth_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stealth_banner_label.add_theme_font_size_override("font_size", 14)
	stealth_banner_label.add_theme_color_override("font_color", Color(0.55, 1.0, 0.65))
	stealth_banner.add_child(stealth_banner_label)

	# Hero Active Spell Cast Progress Bar (sits cleanly above Skill Bar)
	hero_cast_panel = PanelContainer.new()
	hero_cast_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hero_cast_panel.offset_left = -165.0
	hero_cast_panel.offset_right = 165.0
	hero_cast_panel.offset_top = -262.0
	hero_cast_panel.offset_bottom = -220.0
	var hc_style := StyleBoxFlat.new()
	hc_style.bg_color = Color(0.06, 0.08, 0.14, 0.92)
	hc_style.border_color = Color(0.35, 0.90, 1.0, 0.95)
	hc_style.set_border_width_all(2)
	hc_style.set_corner_radius_all(8)
	hc_style.set_content_margin_all(6)
	hero_cast_panel.add_theme_stylebox_override("panel", hc_style)
	hero_cast_panel.visible = false
	hud_root.add_child(hero_cast_panel)

	var hcvb := VBoxContainer.new()
	hcvb.add_theme_constant_override("separation", 3)
	hero_cast_panel.add_child(hcvb)

	hero_cast_label = Label.new()
	hero_cast_label.text = "✨ Đang niệm chiêu..."
	hero_cast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hero_cast_label.add_theme_font_size_override("font_size", 12)
	hero_cast_label.add_theme_color_override("font_color", Color(0.95, 0.96, 1.0))
	hcvb.add_child(hero_cast_label)

	hero_cast_bar = ProgressBar.new()
	hero_cast_bar.custom_minimum_size = Vector2(300.0, 10.0)
	hero_cast_bar.max_value = 1.0
	hero_cast_bar.value = 0.0
	hero_cast_bar.show_percentage = false
	var hc_fill := StyleBoxFlat.new()
	hc_fill.bg_color = Color(0.30, 0.90, 1.0, 1.0)
	hc_fill.set_corner_radius_all(3)
	hero_cast_bar.add_theme_stylebox_override("fill", hc_fill)
	hcvb.add_child(hero_cast_bar)

	# Bottom-center Hero RPG Combat & Stats Dock (compact below 4+1 Skill Bar, zero bottom clip)
	var combat_panel := PanelContainer.new()
	combat_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	combat_panel.offset_left = -284.0
	combat_panel.offset_right = 284.0
	combat_panel.offset_top = -100.0
	combat_panel.offset_bottom = -8.0
	var combat_style := style_box.duplicate() as StyleBoxFlat
	combat_style.content_margin_top = 6
	combat_style.content_margin_bottom = 6
	combat_style.content_margin_left = 10
	combat_style.content_margin_right = 10
	combat_panel.add_theme_stylebox_override("panel", combat_style)
	hud_root.add_child(combat_panel)

	var cvb := VBoxContainer.new()
	cvb.add_theme_constant_override("separation", 2)
	combat_panel.add_child(cvb)

	combat_stats_label = Label.new()
	combat_stats_label.text = "Lv.1 | Công: 34 | Vàng: 0 | EXP: 0/100"
	combat_stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	combat_stats_label.add_theme_font_size_override("font_size", 13)
	combat_stats_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.42))
	cvb.add_child(combat_stats_label)

	combat_hp_bar = ProgressBar.new()
	combat_hp_bar.custom_minimum_size = Vector2(520.0, 18.0)
	combat_hp_bar.max_value = hero_max_hp
	combat_hp_bar.value = hero_hp
	combat_hp_bar.show_percentage = false
	var hp_fill := StyleBoxFlat.new()
	hp_fill.bg_color = Color(0.20, 0.82, 0.36, 1.0)
	hp_fill.set_corner_radius_all(4)
	combat_hp_bar.add_theme_stylebox_override("fill", hp_fill)
	cvb.add_child(combat_hp_bar)

	combat_hp_label = Label.new()
	combat_hp_label.text = "260 / 260 HP"
	combat_hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	combat_hp_label.add_theme_font_size_override("font_size", 12)
	combat_hp_label.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))
	cvb.add_child(combat_hp_label)

	combat_skills_label = Label.new()
	combat_skills_label.text = "[LMB] Cầu Phép | [Q] Cầu Lửa | [E] Bão Băng | [R] Thiên Thạch | [F] Bình Máu"
	combat_skills_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	combat_skills_label.add_theme_font_size_override("font_size", 11)
	combat_skills_label.add_theme_color_override("font_color", Color(0.72, 0.90, 1.0))
	cvb.add_child(combat_skills_label)

	# Bottom-right Interactive 720m Minimap (click to teleport anywhere!)
	var mm_panel := PanelContainer.new()
	mm_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	mm_panel.offset_left = -238.0
	mm_panel.offset_right = -14.0
	mm_panel.offset_top = -238.0
	mm_panel.offset_bottom = -14.0
	mm_panel.add_theme_stylebox_override("panel", style_box)
	hud_root.add_child(mm_panel)

	minimap_rect = TextureRect.new()
	minimap_rect.name = "MinimapRect"
	minimap_rect.custom_minimum_size = Vector2(204.0, 204.0)
	minimap_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	minimap_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	minimap_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	if ResourceLoader.exists(MINIMAP_TEX_PATH):
		minimap_rect.texture = ResourceLoader.load(MINIMAP_TEX_PATH) as Texture2D
	minimap_rect.gui_input.connect(_on_minimap_gui_input)
	mm_panel.add_child(minimap_rect)

	minimap_hero_dot = ColorRect.new()
	minimap_hero_dot.name = "HeroDot"
	minimap_hero_dot.size = Vector2(8.0, 8.0)
	minimap_hero_dot.color = Color(0.15, 0.98, 1.0, 1.0)
	minimap_hero_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	minimap_rect.add_child(minimap_hero_dot)


func _on_minimap_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			var sz := minimap_rect.size
			if sz.x > 1.0 and sz.y > 1.0:
				var u := clampf(mb.position.x / sz.x, 0.03, 0.97)
				var v := clampf(mb.position.y / sz.y, 0.03, 0.97)
				var wx := (u - 0.5) * WORLD_SIZE_M
				var wz := (v - 0.5) * WORLD_SIZE_M
				teleport_hero_to(Vector2(wx, wz))
				get_viewport().set_input_as_handled()


func _is_any_modal_open() -> bool:
	if quest_manager != null and bool(quest_manager.call("is_board_open")):
		return true
	if stat_hud != null and bool(stat_hud.call("is_open")):
		return true
	if combat_skill_hud != null and bool(combat_skill_hud.call("is_class_modal_open")):
		return true
	return false


func _close_all_modals(except_name: String = "") -> void:
	if except_name != "quest" and quest_manager != null and bool(quest_manager.call("is_board_open")):
		quest_manager.call("close_quest_board")
	if except_name != "stat" and stat_hud != null and bool(stat_hud.call("is_open")):
		stat_hud.call("close_panel")
	if except_name != "class" and combat_skill_hud != null and bool(combat_skill_hud.call("is_class_modal_open")):
		combat_skill_hud.call("close_class_modal")
	if except_name.is_empty() and dev_panel_hud != null and bool(dev_panel_hud.call("is_drawer_open")):
		dev_panel_hud.call("close_drawer")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo:
			var modal_open: bool = _is_any_modal_open()
			match ke.keycode:
				KEY_1:
					if not modal_open: teleport_to_zone_outpost(0)
				KEY_2:
					if not modal_open: teleport_to_zone_outpost(1)
				KEY_3:
					if not modal_open: teleport_to_zone_outpost(2)
				KEY_4:
					if not modal_open: teleport_to_zone_outpost(3)
				KEY_5:
					if not modal_open: teleport_to_zone_outpost(4)
				KEY_6:
					if not modal_open: teleport_to_zone_outpost(5)
				KEY_SPACE, KEY_SHIFT:
					if not modal_open: trigger_dash()
				KEY_Q:
					if not modal_open: cast_skill_slot(0)
				KEY_E:
					if not modal_open: cast_skill_slot(1)
				KEY_R:
					if not modal_open: cast_skill_slot(2)
				KEY_T:
					if not modal_open: cast_skill_slot(3)
				KEY_F:
					if not modal_open: use_health_potion()
				KEY_J:
					_close_all_modals("quest")
					if quest_manager != null and quest_manager.has_method("toggle_quest_board"):
						quest_manager.call("toggle_quest_board")
				KEY_U:
					_close_all_modals("class")
					if combat_skill_hud != null and combat_skill_hud.has_method("toggle_class_modal"):
						combat_skill_hud.call("toggle_class_modal")
				KEY_K:
					_close_all_modals("stat")
					if stat_hud != null and stat_hud.has_method("toggle_panel"):
						stat_hud.call("toggle_panel")
				KEY_C:
					if quest_manager != null and quest_manager.has_method("claim_active_quest_reward"):
						quest_manager.call("claim_active_quest_reward")
				KEY_F5:
					save_game_progress(false)
				KEY_F8:
					load_game_progress(true)
				KEY_F10:
					reset_new_game_progress()
				KEY_ESCAPE:
					_close_all_modals("")
				KEY_F12, KEY_QUOTELEFT:
					if dev_panel_hud != null and dev_panel_hud.has_method("toggle_drawer"):
						dev_panel_hud.call("toggle_drawer")
				KEY_F9:
					toggle_god_mode()
				KEY_G:
					dev_toggle_grayscale()
				KEY_L:
					dev_toggle_poi_labels()
				KEY_H:
					hud_visible = not hud_visible
					if hud_root != null:
						hud_root.visible = hud_visible
	elif event is InputEventMouseButton:
		if (quest_manager != null and bool(quest_manager.call("is_board_open"))) or (stat_hud != null and bool(stat_hud.call("is_open"))) or (combat_skill_hud != null and bool(combat_skill_hud.call("is_class_modal_open"))):
			return
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			if hero_combat != null:
				hero_combat.call("request_basic_attack")
			else:
				cast_basic_bolt()
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			rmb_held = mb.pressed
			if mb.pressed:
				_set_click_move_from_mouse()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			cam_height = clampf(cam_height - 2.0, 12.0, 38.0)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			cam_height = clampf(cam_height + 2.0, 12.0, 38.0)


func toggle_god_mode() -> void:
	god_mode = not god_mode
	if hero_combat != null:
		hero_combat.set("god_mode", god_mode)
	if god_mode:
		_set_hero_hp_synced(hero_max_hp)
		hero_mp = hero_max_mp
		if stat_system != null:
			stat_system.current_mp = hero_mp
		_show_announcement("🛡️ [DEV] BẬT BẤT TỬ + 10x SÁT THƯƠNG + MIỄN PHÍ MANA!")
	else:
		_show_announcement("⚔️ [DEV] TẮT CHẾ ĐỘ BẤT TỬ (Về chỉ số chuẩn)")
	if dev_panel_hud != null and dev_panel_hud.has_method("refresh_state"):
		dev_panel_hud.call("refresh_state")


func toggle_no_cooldown_mode() -> void:
	no_cooldown_mode = not no_cooldown_mode
	if no_cooldown_mode:
		dash_cd_timer = 0.0
		cd_f = 0.0
		if combat_skill_hud != null:
			combat_skill_hud.call("update_dash_cooldown", 0.0, DASH_COOLDOWN)
		if skill_manager != null:
			skill_manager.call("reset_all_cooldowns")
		_show_announcement("⚡ [DEV] BẬT CHẾ ĐỘ KHÔNG HỒI CHIÊU (0s COOLDOWN)!")
	else:
		_show_announcement("⏱️ [DEV] TẮT CHẾ ĐỘ 0s COOLDOWN")
	if dev_panel_hud != null and dev_panel_hud.has_method("refresh_state"):
		dev_panel_hud.call("refresh_state")


func dev_full_restore() -> void:
	hero_dead = false
	if hero_combat != null and hero_combat.get("status_manager") != null:
		hero_combat.get("status_manager").call("clear_all_effects")
	_set_hero_hp_synced(hero_max_hp)
	hero_mp = hero_max_mp
	if stat_system != null:
		stat_system.current_mp = hero_mp
	_show_announcement("💚 [DEV] Đã hồi đầy 100% Máu, Mana và xóa hiệu ứng bất lợi!")


func dev_add_gold(amount: int) -> void:
	hero_gold += maxi(0, amount)
	_auto_save_now()
	_show_announcement("💰 [DEV] Đã cộng +%d Vàng (Tổng: %d Vàng)" % [amount, hero_gold])


func dev_grant_all_boss_buffs() -> void:
	for bid in GAME_SAVE_MGR_SCRIPT.VALID_BOSS_BUFFS:
		_apply_boss_buff_effect_once(bid)
	_auto_save_now()
	_show_announcement("🏆 [DEV] Đã kích hoạt đủ 6 Bùa Boss mạnh nhất Solmourne!")


func dev_set_exact_level(target_lv: int) -> void:
	if stat_system == null:
		return
	var clamped: int = clampi(target_lv, STAT_CONFIG_SCRIPT.MIN_LEVEL, STAT_CONFIG_SCRIPT.MAX_LEVEL)
	var cur_branch: int = int(skill_manager.get("current_branch")) if skill_manager != null else 0
	if clamped > hero_level:
		stat_system.call("level_up", clamped - hero_level)
	else:
		stat_system.call("set_level_for_simulation", clamped)
		if skill_manager != null:
			skill_manager.set("_notified_lv20", clamped >= 20)
			skill_manager.set("_notified_lv50", clamped >= 50)
			skill_manager.call("restore_job_branch_silent", cur_branch if clamped >= 20 else 0)
	hero_exp = 0
	hero_exp_next = GAME_SAVE_MGR_SCRIPT.compute_exp_for_next_level(hero_level)
	_sync_from_stat_system()
	_set_hero_hp_synced(hero_max_hp)
	hero_mp = hero_max_mp
	stat_system.current_mp = hero_mp
	_auto_save_now()
	if dev_panel_hud != null and dev_panel_hud.has_method("refresh_state"):
		dev_panel_hud.call("refresh_state")
	_show_announcement("⭐ [DEV] Đã đặt nhân vật về chính xác Cấp %d/80! (Điểm khả dụng: %d)" % [hero_level, int(stat_system.available_points)])


func dev_force_select_class(branch_id: int) -> void:
	if skill_manager == null:
		return
	# Kỹ năng nghề yêu cầu Lv.20 để dùng được → tự nâng lên Lv.20 nếu đang thấp hơn
	if hero_level < 20:
		dev_set_exact_level(20)
	skill_manager.call("select_job_branch", branch_id, true)
	_sync_from_stat_system()
	_auto_save_now()


func dev_teleport_to_boss(boss_idx: int) -> void:
	if camp_manager == null:
		return
	var bosses: Array = camp_manager.get("all_bosses")
	if boss_idx >= 0 and boss_idx < bosses.size():
		var b: Node3D = bosses[boss_idx] as Node3D
		if is_instance_valid(b):
			var bp: Vector3 = b.get("home_pos") as Vector3
			teleport_hero_to(Vector2(bp.x, bp.z + 9.5))
			_show_announcement("💀 [DEV] Dịch chuyển tới đấu trường %s!" % str(b.get("display_name")))


func dev_toggle_grayscale() -> void:
	grayscale_enabled = not grayscale_enabled
	if grayscale_rect != null:
		grayscale_rect.visible = grayscale_enabled


func dev_toggle_poi_labels() -> void:
	poi_labels_visible = not poi_labels_visible
	if map_root != null:
		for lbl_node in map_root.find_children("POILabels", "Node3D", true, false):
			if lbl_node is Node3D:
				(lbl_node as Node3D).visible = poi_labels_visible


func _set_click_move_from_mouse() -> void:
	var hit_pt := _raycast_mouse_to_ground()
	if hit_pt.y > -900.0:
		move_target = Vector3(clampf(hit_pt.x, -345.0, 345.0), 0.0, clampf(hit_pt.z, -345.0, 345.0))
		has_move_target = true
		if click_marker != null:
			click_marker.global_position = Vector3(move_target.x, hit_pt.y + 0.09, move_target.z)
			click_marker.visible = true
			click_marker_timer = 0.55


func _raycast_mouse_to_ground() -> Vector3:
	if moba_cam == null:
		return Vector3(0.0, -999.0, 0.0)
	var mpos := get_viewport().get_mouse_position()
	var origin := moba_cam.project_ray_origin(mpos)
	var dir := moba_cam.project_ray_normal(mpos)
	if absf(dir.y) < 0.001:
		return Vector3(0.0, -999.0, 0.0)
	var t := -origin.y / dir.y
	if t <= 0.0:
		return Vector3(0.0, -999.0, 0.0)
	return origin + dir * t


func trigger_dash() -> void:
	if hero == null or dash_cd_timer > 0.0 or hero_dead:
		return
	if hero_combat != null and bool(hero_combat.call("is_stunned")):
		return
	var dir_vec := _read_wasd_dir()
	if dir_vec.length_squared() < 0.01:
		var mpt := _raycast_mouse_to_ground()
		if mpt.y > -900.0:
			var diff := Vector3(mpt.x - hero.global_position.x, 0.0, mpt.z - hero.global_position.z)
			if diff.length_squared() > 0.05:
				dir_vec = diff.normalized()
	if dir_vec.length_squared() < 0.01:
		dir_vec = Vector3(sin(hero_visual_root.rotation.y), 0.0, cos(hero_visual_root.rotation.y)).normalized()
	dash_dir = dir_vec.normalized()
	dash_timer = DASH_DURATION
	var eff_cd: float = 0.0 if no_cooldown_mode else (DASH_COOLDOWN * _get_cdr_mult())
	dash_cd_timer = eff_cd
	hero_iframe_timer = DASH_IFRAME_DURATION
	if hero_combat != null:
		hero_combat.call("grant_iframes", DASH_IFRAME_DURATION)
	if combat_skill_hud != null:
		combat_skill_hud.call("update_dash_cooldown", dash_cd_timer, eff_cd)
	has_move_target = false
	_cancel_hero_cast()
	if camp_manager != null and hero_visual_root != null:
		camp_manager.call("spawn_dash_afterimage", hero.global_position, hero_visual_root.rotation.y)


func _cancel_hero_cast() -> void:
	_casting_skill = ""
	_cast_timer = 0.0
	if hero_cast_panel != null:
		hero_cast_panel.visible = false
	if hero_animator != null:
		hero_animator.call("notify_cast_state", false, "", 0.0, Color.CYAN)


func trigger_camera_shake(strength: float, duration: float = 0.24) -> void:
	_cam_shake_strength = maxf(_cam_shake_strength, strength)
	_cam_shake_timer = maxf(_cam_shake_timer, duration)


# ==================== HERO COMBAT, LEVELING & BOSS BUFFS ====================
func is_hero_alive() -> bool:
	return not hero_dead


func _get_hero_attack() -> float:
	if stat_system != null:
		var fs = stat_system.final_stats
		var base_hybrid: float = float(fs.physical_damage) + float(fs.magic_damage) * 0.85
		return base_hybrid * (10.0 if god_mode else 1.0)
	var lv: float = float(hero_level - 1)
	var atk: float = hero_base_atk + lv * 10.5
	return atk * (10.0 if god_mode else 1.0)


func _get_hero_spell_power() -> float:
	if stat_system != null:
		var fs = stat_system.final_stats
		var sp: float = float(fs.magic_damage) * 1.35 + float(fs.physical_damage) * 0.45
		return sp * (10.0 if god_mode else 1.0)
	return _get_hero_attack()


func _get_cdr_mult() -> float:
	if no_cooldown_mode:
		return 0.01
	var cdr: float = 0.0
	if active_boss_buffs.has("ancient_dragon"): cdr += 0.15
	if active_boss_buffs.has("lich_eclipse"): cdr += 0.20
	return maxf(0.45, 1.0 - cdr)


func _get_aim_dir_and_point() -> Dictionary:
	var mpt: Vector3 = _raycast_mouse_to_ground()
	var dir := Vector3(sin(hero_visual_root.rotation.y), 0.0, cos(hero_visual_root.rotation.y)).normalized()
	if mpt.y > -900.0:
		var diff := Vector3(mpt.x - hero.global_position.x, 0.0, mpt.z - hero.global_position.z)
		if diff.length_squared() > 0.04:
			dir = diff.normalized()
	else:
		mpt = hero.global_position + dir * 9.0
	if hero_visual_root != null:
		hero_visual_root.rotation.y = atan2(dir.x, dir.z)
	return {"dir": dir, "point": mpt}


func cast_basic_bolt() -> void:
	if hero_dead or camp_manager == null or cd_lmb > 0.0 or not _casting_skill.is_empty():
		return
	cd_lmb = 0.34 * _get_cdr_mult()
	_lmb_combo_step = (_lmb_combo_step % 3) + 1
	_lmb_combo_reset_timer = 1.6
	_hero_cast_anim_timer = 0.22
	var aim: Dictionary = _get_aim_dir_and_point()
	var dir: Vector3 = aim["dir"] as Vector3
	var is_finisher: bool = (_lmb_combo_step == 3)
	var combo_mult: float = 1.42 if is_finisher else (1.08 if _lmb_combo_step == 2 else 1.0)
	var dmg: float = _get_hero_attack() * combo_mult
	var b_col: Color = Color(0.45, 0.96, 1.0) if is_finisher else Color(0.25, 0.90, 1.0)
	var splash: float = 2.0 if is_finisher else 0.0
	camp_manager.spawn_hero_projectile(hero.global_position + Vector3(0.0, 1.15, 0.0), dir, 27.0, 18.0, dmg, b_col, splash, "", 0.20)
	if hero_animator != null:
		hero_animator.call("trigger_release_motion", "lmb_%d" % _lmb_combo_step, b_col)
	_apply_hero_lifesteal(dmg * 0.25)


func _start_hero_cast(kind: String, cast_dur: float, label_txt: String, col: Color, aim_dir: Vector3, aim_pt: Vector3) -> void:
	_casting_skill = kind
	_cast_total = maxf(0.06, cast_dur)
	_cast_timer = _cast_total
	_cast_label_text = label_txt
	_cast_color = col
	_cast_aim_dir = aim_dir
	_cast_aim_pt = aim_pt
	if hero_cast_panel != null and hero_cast_label != null and hero_cast_bar != null:
		hero_cast_label.text = label_txt
		hero_cast_bar.value = 0.0
		hero_cast_panel.visible = true
	if hero_animator != null:
		hero_animator.call("notify_cast_state", true, kind, 0.0, col)


func _finish_hero_cast() -> void:
	var kind: String = _casting_skill
	var dir: Vector3 = _cast_aim_dir
	var target_pt: Vector3 = _cast_aim_pt
	var col: Color = _cast_color
	_cancel_hero_cast()
	if hero_dead or camp_manager == null:
		return
	if hero_animator != null:
		hero_animator.call("trigger_release_motion", kind, col)
	_hero_cast_anim_timer = 0.28

	if kind == "q":
		var skill_mult: float = 2.3 * (1.25 if active_boss_buffs.has("gilded_greed") else 1.0)
		var dmg: float = _get_hero_spell_power() * skill_mult
		camp_manager.spawn_hero_projectile(hero.global_position + Vector3(0.0, 1.20, 0.0), dir, 23.0, 19.5, dmg, col, 4.2, "burn", 0.24)
		_apply_hero_lifesteal(dmg * 0.35)
	elif kind == "e":
		var skill_mult_e: float = 2.0 * (1.25 if active_boss_buffs.has("gilded_greed") else 1.0)
		var dmg_e: float = _get_hero_spell_power() * skill_mult_e
		camp_manager.call("spawn_frost_nova_vfx", hero.global_position, 5.8)
		var hits_e: int = camp_manager.apply_hero_damage_in_radius(hero.global_position, 5.8, dmg_e, 0.22, "slow", col)
		trigger_camera_shake(0.18, 0.18)
		if hits_e > 0:
			_apply_hero_lifesteal(dmg_e * 0.40)
	elif kind == "r":
		var skill_mult_r: float = 4.6 * (1.25 if active_boss_buffs.has("gilded_greed") else 1.0)
		var dmg_r: float = _get_hero_spell_power() * skill_mult_r
		camp_manager.call("spawn_falling_meteor", target_pt, 6.6, dmg_r, 0.32, func(hits_r: int) -> void:
			trigger_camera_shake(0.36, 0.28)
			if hits_r > 0:
				_apply_hero_lifesteal(dmg_r * 0.50)
		)


func _consume_mana(cost: float) -> bool:
	if god_mode:
		return true
	if hero_mp < cost:
		_show_announcement("💧 Không đủ Mana! (Cần %d MP — hãy nâng INT hoặc chờ hồi MP)" % int(cost))
		return false
	hero_mp = maxf(0.0, hero_mp - cost)
	if stat_system != null:
		stat_system.current_mp = hero_mp
	return true


func cast_skill_q() -> void:
	if hero_dead or camp_manager == null or cd_q > 0.0 or not _casting_skill.is_empty():
		return
	if not _consume_mana(10.0):
		return
	cd_q = 3.2 * _get_cdr_mult()
	var aim: Dictionary = _get_aim_dir_and_point()
	_start_hero_cast("q", 0.22, "🔥 Đang tụ Cầu Lửa [Q]...", Color(1.0, 0.44, 0.08), aim["dir"] as Vector3, aim["point"] as Vector3)


func cast_skill_e() -> void:
	if hero_dead or camp_manager == null or cd_e > 0.0 or not _casting_skill.is_empty():
		return
	if not _consume_mana(14.0):
		return
	cd_e = 5.0 * _get_cdr_mult()
	var aim: Dictionary = _get_aim_dir_and_point()
	_start_hero_cast("e", 0.18, "❄️ Đang phóng Bão Băng [E]...", Color(0.24, 0.88, 1.0), aim["dir"] as Vector3, hero.global_position)


func cast_skill_r() -> void:
	if hero_dead or camp_manager == null or cd_r > 0.0 or not _casting_skill.is_empty():
		return
	if not _consume_mana(24.0):
		return
	cd_r = 9.0 * _get_cdr_mult()
	var aim: Dictionary = _get_aim_dir_and_point()
	var target_pt: Vector3 = aim["point"] as Vector3
	var offset := Vector3(target_pt.x - hero.global_position.x, 0.0, target_pt.z - hero.global_position.z)
	if offset.length() > 18.0:
		target_pt = hero.global_position + offset.normalized() * 18.0
	_start_hero_cast("r", 0.42, "☄️ Đang triệu hồi Thiên Thạch [R]!", Color(0.96, 0.26, 0.84), aim["dir"] as Vector3, target_pt)


func use_health_potion() -> void:
	if hero_dead or cd_f > 0.0:
		return
	cd_f = 0.0 if no_cooldown_mode else 6.0
	var heal: float = hero_max_hp * 0.45
	if hero_combat != null:
		hero_combat.call("receive_heal", heal, true)
		_sync_from_stat_system()
	else:
		_set_hero_hp_synced(hero_hp + heal)
	hero_mp = minf(hero_max_mp, hero_mp + hero_max_mp * 0.35)
	if stat_system != null:
		stat_system.current_mp = hero_mp
	if camp_manager != null:
		camp_manager.spawn_aoe_burst(hero.global_position + Vector3(0.0, 0.12, 0.0), 2.4, Color(0.25, 1.0, 0.48))


func _apply_hero_lifesteal(base_dmg: float) -> void:
	if active_boss_buffs.has("crimson_pact") and not hero_dead:
		if hero_combat != null:
			hero_combat.call("receive_heal", base_dmg * 0.20, false)
			_sync_from_stat_system()
		else:
			_set_hero_hp_synced(hero_hp + base_dmg * 0.20)


func _on_hero_damaged(amount: float, status: String, source_name: String, source_mob: Node3D = null) -> void:
	if hero_dead or god_mode:
		return
	if hero_combat != null:
		var attacker_c: Node = null
		if source_mob != null and is_instance_valid(source_mob) and source_mob.has_method("get_combat_component"):
			attacker_c = source_mob.call("get_combat_component")
		var dtype: int = COMBAT_COMP_SCRIPT.DamageType.MAGIC if (status in ["burn", "poison", "curse"]) else COMBAT_COMP_SCRIPT.DamageType.PHYSICAL
		var dmg_mult: float = 0.85 if active_boss_buffs.has("warden_plate") else 1.0
		var res: Dictionary = hero_combat.call("receive_damage", amount * dmg_mult, dtype, attacker_c, false, false, Vector3.ZERO, true, false)
		_sync_from_stat_system()
		if bool(res.get("evaded", false)):
			return
		if hero_combat.call("is_alive"):
			if status == "slow":
				hero_combat.call("apply_status_effect", STATUS_EFFECT_SCRIPT.create_slow(0.35, 3.0), attacker_c)
			elif status == "burn":
				hero_combat.call("apply_status_effect", STATUS_EFFECT_SCRIPT.create_burn(maxf(8.0, amount * 0.18), 4.0), attacker_c)
			elif status == "bleed":
				hero_combat.call("apply_status_effect", STATUS_EFFECT_SCRIPT.create_bleed(0.03, 4.0), attacker_c)
			elif status == "poison":
				hero_combat.call("apply_status_effect", STATUS_EFFECT_SCRIPT.create_curse(0.50, 4.5), attacker_c)
			elif status == "stun":
				hero_combat.call("apply_status_effect", STATUS_EFFECT_SCRIPT.create_stun(1.2), attacker_c)
		return
	if hero_iframe_timer > 0.0:
		if camp_manager != null:
			camp_manager.spawn_floating_text(hero.global_position + Vector3(0.0, 2.3, 0.0), "💨 NÉ ĐÒN!", Color(0.42, 0.96, 1.0))
		return
	_set_hero_hp_synced(hero_hp - maxf(1.0, amount))
	if hero_hp <= 0.0:
		hero_dead = true
		hero_respawn_timer = 3.5
		_show_announcement("💀 Bạn bị hạ gục bởi %s! Hồi sinh sau 3.5s..." % source_name)


func _grant_hero_exp_and_gold(exp_gain: int, gold_gain: int) -> void:
	var gold_mult: float = 1.5 if active_boss_buffs.has("gilded_greed") else 1.0
	hero_gold += int(round(float(gold_gain) * gold_mult))
	if hero_level >= STAT_CONFIG_SCRIPT.MAX_LEVEL:
		hero_exp = 0
		return
	hero_exp += exp_gain
	var levels_gained: int = 0
	while hero_exp >= hero_exp_next and hero_level + levels_gained < STAT_CONFIG_SCRIPT.MAX_LEVEL:
		hero_exp -= hero_exp_next
		levels_gained += 1
		var next_lv: int = hero_level + levels_gained
		hero_exp_next = GAME_SAVE_MGR_SCRIPT.compute_exp_for_next_level(next_lv)
	if hero_level + levels_gained >= STAT_CONFIG_SCRIPT.MAX_LEVEL:
		hero_exp = 0
	if levels_gained > 0 and stat_system != null:
		stat_system.call("level_up", levels_gained)
		_set_hero_hp_synced(hero_max_hp)
		hero_mp = hero_max_mp
		stat_system.current_mp = hero_mp
		_show_announcement("⭐ LÊN CẤP %d/%d! (+%d Điểm Chỉ Số — Bấm [K] cộng điểm!)" % [
			hero_level, STAT_CONFIG_SCRIPT.MAX_LEVEL, levels_gained * STAT_CONFIG_SCRIPT.POINTS_PER_LEVEL
		])
		if camp_manager != null and hero != null:
			camp_manager.spawn_aoe_burst(hero.global_position + Vector3(0.0, 0.12, 0.0), 3.2, Color(1.0, 0.86, 0.24))
		_auto_save_now()


func _boost_hero_levels(count: int) -> void:
	if stat_system == null:
		return
	var gained: int = int(stat_system.call("level_up", count))
	if gained > 0:
		hero_exp = 0
		hero_exp_next = GAME_SAVE_MGR_SCRIPT.compute_exp_for_next_level(hero_level)
		_set_hero_hp_synced(hero_max_hp)
		hero_mp = hero_max_mp
		stat_system.current_mp = hero_mp
		_auto_save_now()
	_show_announcement("⚡ Đã lên Cấp %d/%d! (Điểm chưa cộng: %d — Bấm [K] mở Bảng Chỉ Số)" % [
		hero_level, STAT_CONFIG_SCRIPT.MAX_LEVEL, int(stat_system.available_points)
	])


func _on_quest_reward_claimed(exp_amount: int, gold_amount: int, quest_title: String) -> void:
	_grant_hero_exp_and_gold(exp_amount, gold_amount)
	if camp_manager != null and hero != null:
		camp_manager.spawn_floating_text(hero.global_position + Vector3(0.0, 2.7, 0.0), "🏆 +%d EXP  +%d Vàng!" % [exp_amount, gold_amount], Color(0.35, 1.0, 0.62))
		camp_manager.spawn_aoe_burst(hero.global_position + Vector3(0.0, 0.12, 0.0), 3.6, Color(0.28, 1.0, 0.58))
	_show_announcement("🏆 HOÀN TẤT '%s'! Nhận +%d EXP, +%d Vàng (Hiện tại: Lv.%d)" % [quest_title, exp_amount, gold_amount, hero_level])
	_auto_save_now()


func _apply_boss_buff_effect_once(buff_id: String) -> void:
	if buff_id.is_empty() or _applied_boss_buffs_map.has(buff_id):
		return
	_applied_boss_buffs_map[buff_id] = true
	if not active_boss_buffs.has(buff_id):
		active_boss_buffs.append(buff_id)
	if stat_system != null:
		var bl = stat_system.bonus_layer
		match buff_id:
			"ash_soul":
				bl.add_percent("phys_dmg", 0.15)
				bl.add_percent("magic_dmg", 0.15)
				bl.add_percent("move_speed", 0.10)
			"warden_plate":
				bl.add_flat("max_hp", 350.0)
				bl.add_flat("armor", 60.0)
			"gilded_greed":
				bl.add_percent("phys_dmg", 0.25)
				bl.add_percent("magic_dmg", 0.25)
			"ancient_dragon":
				bl.add_flat("max_hp", 500.0)
				bl.add_percent("phys_dmg", 0.30)
				bl.add_percent("magic_dmg", 0.30)
			"crimson_pact":
				if hero_combat != null:
					hero_combat.set("lifesteal_ratio", float(hero_combat.get("lifesteal_ratio")) + 0.20)
			"lich_eclipse":
				bl.add_flat("max_hp", 600.0)
				bl.add_percent("phys_dmg", 0.40)
				bl.add_percent("magic_dmg", 0.40)
		stat_system.call("recalculate_stats", true)


func _clear_all_boss_buff_effects() -> void:
	for buff_id in _applied_boss_buffs_map.keys():
		if stat_system != null:
			var bl = stat_system.bonus_layer
			match str(buff_id):
				"ash_soul":
					bl.add_percent("phys_dmg", -0.15)
					bl.add_percent("magic_dmg", -0.15)
					bl.add_percent("move_speed", -0.10)
				"warden_plate":
					bl.add_flat("max_hp", -350.0)
					bl.add_flat("armor", -60.0)
				"gilded_greed":
					bl.add_percent("phys_dmg", -0.25)
					bl.add_percent("magic_dmg", -0.25)
				"ancient_dragon":
					bl.add_flat("max_hp", -500.0)
					bl.add_percent("phys_dmg", -0.30)
					bl.add_percent("magic_dmg", -0.30)
				"crimson_pact":
					if hero_combat != null:
						hero_combat.set("lifesteal_ratio", maxf(0.0, float(hero_combat.get("lifesteal_ratio")) - 0.20))
				"lich_eclipse":
					bl.add_flat("max_hp", -600.0)
					bl.add_percent("phys_dmg", -0.40)
					bl.add_percent("magic_dmg", -0.40)
	_applied_boss_buffs_map.clear()
	active_boss_buffs.clear()
	if stat_system != null:
		stat_system.call("recalculate_stats", false)


func _on_monster_slain_reward(gold: int, exp_gain: int, is_boss: bool, buff_id: String, buff_name: String, _mname: String, monster_id: String = "") -> void:
	hero_kills += 1
	_grant_hero_exp_and_gold(exp_gain, gold)
	if quest_manager != null and not monster_id.is_empty():
		quest_manager.call("on_monster_killed", monster_id)
	if is_boss:
		if not buff_id.is_empty() and not _applied_boss_buffs_map.has(buff_id):
			_apply_boss_buff_effect_once(buff_id)
			_show_announcement("🏆 NHẬN BÙA BOSS: %s" % buff_name)
		_auto_save_now()


# ==================== SAVE / LOAD / NEW GAME PERSISTENCE ====================
func _auto_save_now() -> void:
	if auto_save_enabled and not _is_loading_save:
		save_game_progress(true)


func save_game_progress(silent: bool = false) -> bool:
	if stat_system == null:
		return false
	var branch_id: int = int(skill_manager.get("current_branch")) if skill_manager != null else 0
	var hp_rat: float = clampf(hero_hp / maxf(1.0, hero_max_hp), 0.20, 1.0)
	var mp_rat: float = clampf(hero_mp / maxf(1.0, hero_max_mp), 0.20, 1.0)
	var px: float = PRESET_POIS[0]["pos"].x
	var pz: float = PRESET_POIS[0]["pos"].y
	if hero != null and is_instance_valid(hero):
		px = hero.global_position.x if hero.is_inside_tree() else hero.position.x
		pz = hero.global_position.z if hero.is_inside_tree() else hero.position.z
	var hero_prog: Dictionary = {
		"exp": hero_exp,
		"gold": hero_gold,
		"kills": hero_kills,
		"job_branch": branch_id,
		"pos_x": px,
		"pos_z": pz,
		"hp_ratio": hp_rat,
		"mp_ratio": mp_rat,
	}
	var q_dict: Dictionary = quest_manager.call("to_save_dict") if (quest_manager != null and quest_manager.has_method("to_save_dict")) else {}
	var ok: bool = GAME_SAVE_MGR_SCRIPT.save_to_disk(stat_system, hero_prog, active_boss_buffs, q_dict, save_file_path)
	if not silent:
		if ok:
			_show_announcement("💾 ĐÃ LƯU GAME THÀNH CÔNG! (Lv.%d · %d Vàng · Bấm [F8] để nạp lại)" % [hero_level, hero_gold])
		else:
			_show_announcement("⚠️ Không thể ghi file Save!")
	return ok


func load_game_progress(announce_on_missing: bool = true) -> bool:
	if stat_system == null:
		return false
	var res: Dictionary = GAME_SAVE_MGR_SCRIPT.load_from_disk(save_file_path, true)
	if not bool(res.get("ok", false)):
		var reason: String = str(res.get("reason", ""))
		if reason == "checksum_mismatch":
			_show_announcement("🛡️ Phát hiện file Save bị chỉnh sửa trái phép — đã từ chối nạp để chống hack!")
		elif announce_on_missing:
			_show_announcement("📂 Chưa có file Save! Hãy bấm [F5] để lưu tiến trình.")
		return false

	var payload: Dictionary = res["payload"] as Dictionary
	_is_loading_save = true
	_close_all_modals("")
	if hero_combat != null and hero_combat.get("status_manager") != null:
		hero_combat.get("status_manager").call("clear_all_effects")
	_clear_all_boss_buff_effects()
	if skill_manager != null:
		skill_manager.call("restore_job_branch_silent", 0)

	# 1. Nạp lại chỉ số gốc & tự tính lại FinalStats chống hack
	var stats_dict: Dictionary = payload.get("stats", {}) as Dictionary
	stat_system.call("load_from_dict", stats_dict)
	_sync_from_stat_system()

	# 2. Phục hồi nhánh nghề Chuyển chức Lv.20+
	var prog: Dictionary = payload.get("progression", {}) as Dictionary
	var saved_branch: int = int(prog.get("job_branch", 0))
	if skill_manager != null:
		skill_manager.call("restore_job_branch_silent", saved_branch)

	# 3. Phục hồi các Bùa Boss đã chinh phục (không bao giờ cộng trùng)
	var buffs_arr: Array = payload.get("boss_buffs", []) as Array
	for b in buffs_arr:
		_apply_boss_buff_effect_once(str(b))

	# 4. Phục hồi EXP, Vàng, Hạ gục, Nhiệm vụ & Vị trí an toàn
	hero_exp_next = GAME_SAVE_MGR_SCRIPT.compute_exp_for_next_level(hero_level)
	hero_exp = 0 if hero_level >= STAT_CONFIG_SCRIPT.MAX_LEVEL else clampi(int(prog.get("exp", 0)), 0, maxi(0, hero_exp_next - 1))
	hero_gold = maxi(0, int(prog.get("gold", 0)))
	hero_kills = maxi(0, int(prog.get("kills", 0)))
	hero_dead = false

	_sync_from_stat_system()
	var hp_r: float = clampf(float(prog.get("hp_ratio", 1.0)), 0.25, 1.0)
	var mp_r: float = clampf(float(prog.get("mp_ratio", 1.0)), 0.25, 1.0)
	_set_hero_hp_synced(hero_max_hp * hp_r)
	hero_mp = hero_max_mp * mp_r
	stat_system.current_mp = hero_mp

	if quest_manager != null and quest_manager.has_method("load_from_dict"):
		quest_manager.call("load_from_dict", payload.get("quests", {}) as Dictionary)

	if hero != null and prog.has("pos_x") and prog.has("pos_z"):
		teleport_hero_to(Vector2(float(prog["pos_x"]), float(prog["pos_z"])))

	_is_loading_save = false
	hero_slow_timer = 0.0
	hero_dot_timer = 0.0
	if dev_panel_hud != null and dev_panel_hud.has_method("refresh_state"):
		dev_panel_hud.call("refresh_state")
	_show_announcement("💾 ĐÃ NẠP TIẾN TRÌNH: Cấp %d/80 · %d Vàng! ([F5] Lưu · [F10] Tạo Mới)" % [hero_level, hero_gold])
	return true


func reset_new_game_progress() -> void:
	_is_loading_save = true
	_close_all_modals("")
	GAME_SAVE_MGR_SCRIPT.delete_save_file(save_file_path)
	if hero_combat != null and hero_combat.get("status_manager") != null:
		hero_combat.get("status_manager").call("clear_all_effects")
	_clear_all_boss_buff_effects()
	if skill_manager != null:
		skill_manager.call("restore_job_branch_silent", 0)
	if stat_system != null:
		stat_system.call("set_level_for_simulation", 1)
	if skill_manager != null:
		skill_manager.set("_notified_lv20", false)
		skill_manager.set("_notified_lv50", false)
		skill_manager.call("_equip_branch_skills", 0)
	hero_exp = 0
	hero_exp_next = GAME_SAVE_MGR_SCRIPT.compute_exp_for_next_level(1)
	hero_gold = 0
	hero_kills = 0
	hero_dead = false
	dash_cd_timer = 0.0
	cd_f = 0.0
	hero_slow_timer = 0.0
	hero_dot_timer = 0.0
	hero_iframe_timer = 0.0
	if combat_skill_hud != null:
		combat_skill_hud.call("update_dash_cooldown", 0.0, DASH_COOLDOWN)
	_sync_from_stat_system()
	_set_hero_hp_synced(hero_max_hp)
	hero_mp = hero_max_mp
	if stat_system != null:
		stat_system.current_mp = hero_mp
	if quest_manager != null and quest_manager.has_method("load_from_dict"):
		quest_manager.call("load_from_dict", {})
	teleport_hero_to(PRESET_POIS[0]["pos"])
	_is_loading_save = false
	if dev_panel_hud != null and dev_panel_hud.has_method("refresh_state"):
		dev_panel_hud.call("refresh_state")
	_show_announcement("🌱 ĐÃ TẠO MỚI NHÂN VẬT VỀ CẤP 1 (TÂN THỦ)!")


func _on_orb_picked_up(heal_amount: float, bonus_gold: int) -> void:
	if hero_dead:
		return
	if heal_amount > 0.0:
		if hero_combat != null:
			hero_combat.call("receive_heal", heal_amount, true)
			_sync_from_stat_system()
		else:
			_set_hero_hp_synced(hero_hp + heal_amount)
	if bonus_gold > 0:
		hero_gold += bonus_gold
		if camp_manager != null:
			camp_manager.spawn_floating_text(hero.global_position + Vector3(0.0, 2.6, 0.0), "+%d Vàng" % bonus_gold, Color(1.0, 0.86, 0.24))


func _show_announcement(text: String) -> void:
	if announce_panel != null and announce_label != null:
		announce_label.text = text
		announce_panel.visible = true
		_announce_timer = 4.2


func teleport_to_zone_outpost(zone_idx: int) -> void:
	if quest_manager != null:
		var npcs_list: Array = quest_manager.get("npcs")
		if zone_idx >= 0 and zone_idx < npcs_list.size():
			var np3: Vector3 = (npcs_list[zone_idx] as Dictionary)["pos"]
			teleport_hero_to(Vector2(np3.x, np3.z + 2.5))
			return
	if zone_idx >= 0 and zone_idx < PRESET_POIS.size():
		teleport_hero_to(PRESET_POIS[zone_idx]["pos"])


func teleport_hero_to(target_xz: Vector2) -> void:
	if hero == null or hero_dead:
		return
	var clamped_x := clampf(target_xz.x, -345.0, 345.0)
	var clamped_z := clampf(target_xz.y, -345.0, 345.0)
	var safe_pos := _find_safe_teleport_pos(clamped_x, clamped_z)
	hero.global_position = safe_pos
	hero.velocity = Vector3.ZERO
	has_move_target = false
	dash_timer = 0.0
	if moba_cam != null:
		moba_cam.global_position = hero.global_position + Vector3(0.0, cam_height, cam_height * CAM_Z_RATIO)
		moba_cam.rotation_degrees = Vector3(CAM_PITCH_DEG, 0.0, 0.0)


func _find_safe_teleport_pos(wx: float, wz: float) -> Vector3:
	var w3d := get_world_3d()
	if w3d == null:
		return Vector3(wx, 0.05, wz)
	var space := w3d.direct_space_state
	var probe_cap := CapsuleShape3D.new()
	probe_cap.radius = 0.55
	probe_cap.height = 1.60
	var hero_rids: Array[RID] = [hero.get_rid()]

	var terrain_b: Node = null
	if map_root != null:
		terrain_b = map_root.get_node_or_null("TerrainBase_KhongSua/Terrain720")
		if terrain_b == null:
			terrain_b = map_root.get_node_or_null("Terrain720")

	var radii: Array[float] = [0.0, 1.0, 1.75, 2.5, 5.0, 8.0, 12.0, 17.0, 23.0, 30.0, 38.0]
	for r: float in radii:
		var steps: int = 1 if r <= 0.01 else 16
		for k in range(steps):
			var ang := float(k) * (TAU / float(steps))
			var cx := clampf(wx + cos(ang) * r, -345.0, 345.0)
			var cz := clampf(wz + sin(ang) * r, -345.0, 345.0)
			var q_ray := PhysicsRayQueryParameters3D.create(Vector3(cx, 35.0, cz), Vector3(cx, -5.0, cz))
			q_ray.exclude = hero_rids
			var hit: Dictionary = space.intersect_ray(q_ray)
			if hit.is_empty():
				continue
			if terrain_b != null and hit["collider"] != terrain_b:
				continue
			var hy: float = (hit["position"] as Vector3).y
			if hy < -0.15 or hy > 0.35:
				continue
			var q_shape := PhysicsShapeQueryParameters3D.new()
			q_shape.shape = probe_cap
			q_shape.transform = Transform3D(Basis.IDENTITY, Vector3(cx, hy + 1.05, cz))
			q_shape.exclude = hero_rids
			var overlaps: Array[Dictionary] = space.intersect_shape(q_shape, 4)
			if overlaps.is_empty():
				return Vector3(cx, hy + 0.05, cz)
	return Vector3(wx, 0.05, wz)


func _read_wasd_dir() -> Vector3:
	var d := Vector3.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		d.z -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		d.z += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		d.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		d.x += 1.0
	return d.normalized() if d.length_squared() > 0.001 else Vector3.ZERO


func _physics_process(delta: float) -> void:
	if hero == null:
		return
	if _hitstop_cd_timer > 0.0:
		_hitstop_cd_timer = maxf(0.0, _hitstop_cd_timer - delta)
	# Hitstop ngắn (0.04s) tạo độ đầm tay khi đánh trúng mạnh / Chí mạng
	if _hitstop_timer > 0.0:
		_hitstop_timer = maxf(0.0, _hitstop_timer - delta)
		return
	if dash_cd_timer > 0.0:
		dash_cd_timer = maxf(0.0, dash_cd_timer - delta)
		if combat_skill_hud != null:
			combat_skill_hud.call("update_dash_cooldown", dash_cd_timer, DASH_COOLDOWN * _get_cdr_mult())
	if cd_lmb > 0.0: cd_lmb = maxf(0.0, cd_lmb - delta)
	if cd_q > 0.0: cd_q = maxf(0.0, cd_q - delta)
	if cd_e > 0.0: cd_e = maxf(0.0, cd_e - delta)
	if cd_r > 0.0: cd_r = maxf(0.0, cd_r - delta)
	if cd_f > 0.0: cd_f = maxf(0.0, cd_f - delta)
	if hero_iframe_timer > 0.0: hero_iframe_timer = maxf(0.0, hero_iframe_timer - delta)
	if hero_slow_timer > 0.0: hero_slow_timer = maxf(0.0, hero_slow_timer - delta)
	if _announce_timer > 0.0:
		_announce_timer -= delta
		if _announce_timer <= 0.0 and announce_panel != null:
			announce_panel.visible = false

	if _lmb_combo_reset_timer > 0.0:
		_lmb_combo_reset_timer = maxf(0.0, _lmb_combo_reset_timer - delta)
		if _lmb_combo_reset_timer <= 0.0:
			_lmb_combo_step = 0
	if _cam_shake_timer > 0.0:
		_cam_shake_timer = maxf(0.0, _cam_shake_timer - delta)
		if _cam_shake_timer <= 0.0:
			_cam_shake_strength = 0.0

	# Tick Hero Spell Cast Bar & Channeling
	if not _casting_skill.is_empty():
		_cast_timer -= delta
		var c_prog: float = clampf(1.0 - (_cast_timer / maxf(0.05, _cast_total)), 0.0, 1.0)
		if hero_cast_bar != null:
			hero_cast_bar.value = c_prog
		if hero_animator != null:
			hero_animator.call("notify_cast_state", true, _casting_skill, c_prog, _cast_color)
		if _cast_timer <= 0.0:
			_finish_hero_cast()

	if hero_dead:
		hero_respawn_timer -= delta
		if hero_respawn_timer <= 0.0:
			hero_dead = false
			if hero_combat != null:
				if hero_combat.get("status_manager") != null:
					hero_combat.get("status_manager").call("clear_all_effects")
				hero_combat.call("grant_iframes", 1.5) # Bảo hộ hồi sinh 1.5s
			_set_hero_hp_synced(hero_max_hp)
			hero_mp = hero_max_mp
			if stat_system != null:
				stat_system.current_mp = hero_mp
			hero_dot_timer = 0.0
			teleport_hero_to(PRESET_POIS[0]["pos"])
			_show_announcement("✨ Đã hồi sinh tại Trạm Gác Thành Cổ Tro Tàn!")
		_hud_tick_acc += delta
		if _hud_tick_acc >= 0.10:
			_hud_tick_acc = 0.0
			_update_hud()
		return

	# Passive Mana Regeneration (+10% MaxMana/sec) + Sync HP from CombatComponent / Sanctuary Regen
	if stat_system != null:
		hero_hp = float(stat_system.current_hp)
		hero_mp = float(stat_system.current_mp)
		if hero_mp < hero_max_mp:
			hero_mp = minf(hero_max_mp, hero_mp + (6.0 + hero_max_mp * 0.08) * delta)
			stat_system.current_mp = hero_mp

	if hero_dot_timer > 0.0 and not god_mode:
		hero_dot_timer -= delta
		hero_dot_acc += delta
		if hero_dot_acc >= 0.5:
			hero_dot_acc -= 0.5
			_on_hero_damaged(hero_dot_dps * 0.5, "", "Hiệu ứng DoT")
			if hero_dead:
				return

	var hero_stunned: bool = hero_combat != null and bool(hero_combat.call("is_stunned"))
	if rmb_held and not hero_stunned:
		_set_click_move_from_mouse()

	var wasd := Vector3.ZERO if hero_stunned else _read_wasd_dir()
	if wasd.length_squared() > 0.01:
		has_move_target = false

	var stat_spd_ratio: float = (float(stat_system.final_stats.move_speed) / STAT_CONFIG_SCRIPT.BASE_MOVE_SPEED) if stat_system != null else 1.0
	var spd_mult: float = stat_spd_ratio * (0.65 if hero_slow_timer > 0.0 else 1.0) * (0.45 if not _casting_skill.is_empty() else 1.0)
	var horiz_vel := Vector3.ZERO
	if hero_stunned:
		dash_timer = 0.0
		has_move_target = false
		horiz_vel = Vector3.ZERO
	elif dash_timer > 0.0:
		dash_timer = maxf(0.0, dash_timer - delta)
		horiz_vel = dash_dir * DASH_SPEED
		_dash_ghost_acc += delta
		if _dash_ghost_acc >= 0.055 and camp_manager != null and hero_visual_root != null:
			_dash_ghost_acc = 0.0
			camp_manager.call("spawn_dash_afterimage", hero.global_position, hero_visual_root.rotation.y)
	elif wasd.length_squared() > 0.01:
		var spd := (SPRINT_SPEED if Input.is_key_pressed(KEY_SHIFT) else WALK_SPEED) * spd_mult
		horiz_vel = wasd * spd
	elif has_move_target:
		var diff := Vector3(move_target.x - hero.global_position.x, 0.0, move_target.z - hero.global_position.z)
		var dist := diff.length()
		if dist <= 0.35:
			has_move_target = false
		else:
			var spd_m := (SPRINT_SPEED if Input.is_key_pressed(KEY_SHIFT) else WALK_SPEED) * spd_mult
			horiz_vel = (diff / dist) * minf(spd_m, dist / maxf(delta, 0.016))

	var vy := hero.velocity.y
	if hero.is_on_floor():
		vy = -0.5
	else:
		vy = maxf(-28.0, vy - 32.0 * delta)

	hero.velocity = Vector3(horiz_vel.x, vy, horiz_vel.z)
	if dash_timer > 0.0:
		# Sub-step dash movement so high-speed dashes NEVER tunnel through thin building walls or rocks
		var dash_step_dist: float = Vector2(horiz_vel.x, horiz_vel.z).length() * delta
		var substeps: int = clampi(int(ceil(dash_step_dist / 0.35)), 1, 6)
		var saved_vel := hero.velocity
		for _sub in range(substeps):
			hero.velocity = Vector3(saved_vel.x / float(substeps), vy if _sub == 0 else 0.0, saved_vel.z / float(substeps))
			hero.move_and_slide()
		hero.velocity = saved_vel
	else:
		hero.move_and_slide()

	# Keep hero within walkable map interior bounds
	hero.global_position.x = clampf(hero.global_position.x, -352.0, 352.0)
	hero.global_position.z = clampf(hero.global_position.z, -352.0, 352.0)
	if hero.global_position.y < -2.0:
		hero.global_position.y = 0.05

	# Rotate hero smoothly toward movement velocity + update articulated HeroAnimator3D
	var flat_speed := Vector2(horiz_vel.x, horiz_vel.z).length()
	var sprinting: bool = Input.is_key_pressed(KEY_SHIFT)
	if _hero_cast_anim_timer > 0.0:
		_hero_cast_anim_timer = maxf(0.0, _hero_cast_anim_timer - delta)
	if hero_visual_root != null:
		if flat_speed > 0.25 and _hero_cast_anim_timer <= 0.05 and _casting_skill.is_empty():
			var target_yaw := atan2(horiz_vel.x, horiz_vel.z)
			hero_visual_root.rotation.y = lerp_angle(hero_visual_root.rotation.y, target_yaw, clampf(delta * 15.0, 0.0, 1.0))
		if flat_speed > 0.25:
			walk_bob_phase += delta * (14.5 if flat_speed > 10.0 else 10.0)
			hero_visual_root.position.y = absf(sin(walk_bob_phase)) * 0.065
		else:
			var hover_cast: float = 0.18 if _casting_skill == "r" else 0.0
			hero_visual_root.position.y = lerpf(hero_visual_root.position.y, hover_cast, clampf(delta * 12.0, 0.0, 1.0))
		if hero_animator != null:
			hero_animator.call("update_locomotion", delta, flat_speed, sprinting, dash_timer > 0.0)

	_update_stealth_state()
	_update_building_roof_cutaway()
	_update_click_marker(delta)
	_hud_tick_acc += delta
	if _hud_tick_acc >= 0.10:
		_hud_tick_acc = 0.0
		_update_hud()


func _process(delta: float) -> void:
	_update_camera(delta)


func _update_camera(delta: float) -> void:
	if moba_cam == null or hero == null:
		return
	var desired := hero.global_position + Vector3(0.0, cam_height, cam_height * CAM_Z_RATIO)
	var t := 1.0 - exp(-14.0 * delta)
	var next_cam := moba_cam.global_position.lerp(desired, t)
	if _cam_shake_timer > 0.0:
		next_cam.x += randf_range(-_cam_shake_strength, _cam_shake_strength)
		next_cam.z += randf_range(-_cam_shake_strength, _cam_shake_strength)
	moba_cam.global_position = next_cam
	moba_cam.rotation_degrees = Vector3(CAM_PITCH_DEG, 0.0, 0.0)


func _update_stealth_state() -> void:
	var hxz := Vector2(hero.global_position.x, hero.global_position.z)
	var inside := false
	for sb in stealth_zones:
		var sp: Vector2 = sb["pos"]
		var sr: float = float(sb["radius"])
		if hxz.distance_squared_to(sp) <= sr * sr:
			inside = true
			break
	if inside != is_in_stealth_bush:
		is_in_stealth_bush = inside
		if hero_visual_root != null and hero_visual_root.has_method("set_stealth"):
			hero_visual_root.call("set_stealth", inside)
		for mat in hero_body_mats:
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if inside else BaseMaterial3D.TRANSPARENCY_DISABLED
			var c := mat.albedo_color
			c.a = 0.42 if inside else 1.0
			mat.albedo_color = c
		if hero_ring_mat != null:
			var rcol := Color(0.22, 1.0, 0.48, 0.95) if inside else Color(0.10, 0.92, 1.0, 0.92)
			hero_ring_mat.albedo_color = rcol
			hero_ring_mat.emission = Color(rcol.r, rcol.g, rcol.b)
		if stealth_banner != null:
			stealth_banner.visible = inside


func _update_building_roof_cutaway() -> void:
	var hx := hero.global_position.x
	var hz := hero.global_position.z
	for entry in building_roof_entries:
		var bp: Vector2 = entry["pos"]
		var hw: float = float(entry["hw"])
		var hd: float = float(entry["hd"])
		var is_round: bool = bool(entry.get("is_round", false))
		var interior_shapes: Array = entry.get("interior_shapes", [])
		var dx := hx - bp.x
		var dz := hz - bp.y
		var should_hide := false
		if not interior_shapes.is_empty():
			var max_r := hw + hd + 1.0
			if absf(dx) <= max_r and absf(dz) <= max_r:
				var ry: float = float(entry["rot_y"])
				var c := cos(ry)
				var s := sin(ry)
				var lx := dx * c - dz * s
				var lz := dx * s + dz * c
				for sh in interior_shapes:
					var rel_inv: Transform3D = sh["rel_inv"]
					var pt_cs := rel_inv * Vector3(lx, float(sh["origin_y"]), lz)
					if str(sh["type"]) == "box":
						if absf(pt_cs.x) <= float(sh["hx"]) and absf(pt_cs.z) <= float(sh["hz"]):
							should_hide = true
							break
					elif str(sh["type"]) == "cylinder":
						var r_cyl := float(sh["r"])
						if pt_cs.x * pt_cs.x + pt_cs.z * pt_cs.z <= r_cyl * r_cyl:
							should_hide = true
							break
		elif is_round:
			var r := maxf(hw, hd)
			if absf(dx) <= r + 1.0 and absf(dz) <= r + 1.0:
				var ry: float = float(entry["rot_y"])
				var c := cos(ry)
				var s := sin(ry)
				var lx := dx * c - dz * s
				var lz := dx * s + dz * c
				should_hide = (lx * lx + lz * lz <= r * r)
		else:
			var max_r := hw + hd + 1.0
			if absf(dx) <= max_r and absf(dz) <= max_r:
				var ry: float = float(entry["rot_y"])
				var c := cos(ry)
				var s := sin(ry)
				var lx := dx * c - dz * s
				var lz := dx * s + dz * c
				should_hide = (absf(lx) <= hw and absf(lz) <= hd)
		if should_hide != bool(entry["hidden"]):
			entry["hidden"] = should_hide
			if entry.has("controller"):
				var ctrl: BuildingPrefabController = entry["controller"] as BuildingPrefabController
				if is_instance_valid(ctrl):
					ctrl.set_roof_hidden(should_hide)
			else:
				var roofs: Array[Node3D] = entry["roofs"]
				for rf in roofs:
					if is_instance_valid(rf):
						rf.visible = not should_hide


func _update_click_marker(delta: float) -> void:
	if click_marker == null or not click_marker.visible:
		return
	click_marker_timer -= delta
	if click_marker_timer <= 0.0 and not has_move_target:
		click_marker.visible = false
	else:
		var pulse := 0.85 + 0.25 * sin(Time.get_ticks_msec() * 0.015)
		click_marker.scale = Vector3(pulse, 0.12, pulse)


func _update_hud() -> void:
	if hero == null:
		return
	var hx := hero.global_position.x
	var hy := hero.global_position.y
	var hz := hero.global_position.z
	var nearest_name := "Trung tâm"
	var nearest_style := ""
	var best_d2 := 1e12
	for p in pois_22:
		var dx := hx - float(p.get("x", 0.0))
		var dz := hz - float(p.get("z", 0.0))
		var d2 := dx * dx + dz * dz
		if d2 < best_d2:
			best_d2 = d2
			nearest_name = str(p.get("name", ""))
			var st := str(p.get("area_style", ""))
			nearest_style = "Tàn tích/Rìa" if st == "ruin_rim" else "Đô thị"
	if status_label != null:
		var dash_txt := "Sẵn sàng" if dash_cd_timer <= 0.0 else ("Hồi %.1fs" % dash_cd_timer)
		var mode_txt := " | 🎞 THANG XÁM" if grayscale_enabled else ""
		var fps_now: int = Engine.get_frames_per_second()
		status_label.text = "Khu vực: %s (%s) | FPS: %d\nTọa độ: (%.1f, %.1f) | Cam: %.0fm | Lướt: %s%s" % [
			nearest_name, nearest_style, fps_now, hx, hz, cam_height, dash_txt, mode_txt
		]
	if minimap_rect != null and minimap_hero_dot != null:
		var u := clampf((hx + HALF_WORLD_M) / WORLD_SIZE_M, 0.0, 1.0)
		var v := clampf((hz + HALF_WORLD_M) / WORLD_SIZE_M, 0.0, 1.0)
		var sz := minimap_rect.size
		minimap_hero_dot.position = Vector2(u * sz.x - 4.0, v * sz.y - 4.0)

	# Refresh Boss Minimap markers (dim if boss is respawning)
	for md in _minimap_camp_dots:
		if bool(md["is_boss"]):
			var bref = md["boss_ref"]
			var dnode: ColorRect = md["dot"] as ColorRect
			if is_instance_valid(dnode) and bref != null and is_instance_valid(bref):
				var alive_b: bool = bool(bref.call("is_alive"))
				dnode.color = Color(1.0, 0.16, 0.16, 1.0) if alive_b else Color(0.45, 0.45, 0.48, 0.55)

	# Refresh Top-Center Active Boss Bar
	if boss_bar_panel != null and camp_manager != null:
		var active_boss: Node3D = camp_manager.call("get_active_boss") as Node3D
		if active_boss != null and bool(active_boss.call("is_alive")):
			boss_bar_panel.visible = true
			var rage_tag: String = " 🔥 [CUỒNG NỘ!]" if bool(active_boss.get("phase2_enraged")) else ""
			boss_bar_label.text = "%s%s — %d / %d HP (Dame: %d)" % [
				str(active_boss.get("display_name")), rage_tag, int(ceil(float(active_boss.get("current_hp")))), int(float(active_boss.get("max_hp"))), int(float(active_boss.get("attack_damage")))
			]
			boss_bar_prog.max_value = float(active_boss.get("max_hp"))
			boss_bar_prog.value = float(active_boss.get("current_hp"))
		else:
			boss_bar_panel.visible = false

	# Refresh Bottom-Center Hero Combat Bar
	if combat_hp_bar != null:
		combat_hp_bar.max_value = hero_max_hp
		combat_hp_bar.value = hero_hp
	if combat_hp_label != null:
		var god_txt: String = " [🛡️ BẤT TỬ]" if god_mode else ""
		combat_hp_label.text = "♥ %d / %d HP   |   💧 %d / %d MP%s" % [int(ceil(hero_hp)), int(hero_max_hp), int(floor(hero_mp)), int(hero_max_mp), god_txt]
	if combat_stats_label != null:
		var fs_arm: int = int(round(float(stat_system.final_stats.armor))) if stat_system != null else 10
		var pts_avail: int = int(stat_system.available_points) if stat_system != null else 0
		var pts_tag: String = (" | ✨ +%d Điểm [K]" % pts_avail) if pts_avail > 0 else ""
		var exp_txt: String = "MAX" if hero_level >= STAT_CONFIG_SCRIPT.MAX_LEVEL else ("%d/%d" % [hero_exp, hero_exp_next])
		combat_stats_label.text = "Lv.%d/80 | Vật lý: %d | Phép: %d | Giáp: %d | Vàng: %d | EXP: %s%s" % [
			hero_level,
			int(round(float(stat_system.final_stats.physical_damage))) if stat_system != null else 15,
			int(round(float(stat_system.final_stats.magic_damage))) if stat_system != null else 15,
			fs_arm, hero_gold, exp_txt, pts_tag
		]
	if combat_skills_label != null:
		var f_s: String = "OK" if cd_f <= 0.05 else ("%.1fs" % cd_f)
		var crit_pct: int = int(round(float(hero_combat.call("get_crit_chance")) * 100.0)) if hero_combat != null else 10
		var ls_pct: int = int(round(float(hero_combat.call("get_total_lifesteal")) * 100.0)) if hero_combat != null else 0
		combat_skills_label.text = "[LMB] Combo %d/3 | Chí mạng: %d%% | Hút máu: %d%% | [F] Bình Máu (%s)" % [maxi(1, _lmb_combo_step), crit_pct, ls_pct, f_s]
