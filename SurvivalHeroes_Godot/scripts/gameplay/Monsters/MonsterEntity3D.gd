extends CharacterBody3D
class_name MonsterEntity3D

const VisualBuilderScript = preload("res://scripts/gameplay/Monsters/MonsterVisualBuilder.gd")
const CombatCompScript = preload("res://scripts/gameplay/Combat/CombatComponent.gd")
const StatusEffectScript = preload("res://scripts/gameplay/Combat/StatusEffect.gd")

## Survival-RPG Monster & Region Boss Entity for 720m Map Solmourne.
## Features:
##   - Full articulated procedural skeletal animation (walk/run stride, quadruped trot, hover sway,
##     organic breathing, head tracking, 3-phase attack choreography, Boss skill charge & slam,
##     hit-stagger recoil, Phase-2 Enrage roar, and smooth death collapse).
##   - Patrol/Aggro/Leash/Respawn FSM, Pack Assist, Bush Stealth Respect, Ranged Projectiles,
##     Multi-Pattern Telegraphed Ground AoE Skills, Ally Healing, Lifesteal, and 3D Overhead HP Bar.

enum AIState {
	IDLE_PATROL,
	AGGRO_CHASE,
	WINDUP_SKILL,
	LEASH_RETURN,
	DEAD_RESPAWN,
}

var monster_id: String = ""
var display_name: String = ""
var role_label: String = ""
var zone_tier: int = 1
var zone_name: String = ""
var region_id: int = 0
var is_boss: bool = false
var theme_color: Color = Color.WHITE
var boss_buff_id: String = ""
var boss_buff_name: String = ""

var max_hp: float = 100.0
var current_hp: float = 100.0
var attack_damage: float = 8.0
var move_speed: float = 4.5
var attack_range: float = 2.4
var attack_cd: float = 1.3
var aggro_range: float = 13.0
var leash_range: float = 25.0
var gold_reward: int = 30
var exp_reward: int = 35
var visual_scale: float = 1.0
var archetype: String = ""
var status_effect: String = ""
var is_ranged: bool = false
var is_ranged_boss: bool = false
var heals_allies: bool = false
var reveals_stealth: bool = false
var lifesteal_ratio: float = 0.0
var proj_color: Color = Color(1.0, 0.45, 0.15)
var skill_cd_base: float = 6.0
var skill_radius: float = 6.5
var skill_windup: float = 0.95
var respawn_duration: float = 30.0

var camp_id: int = 0
var home_pos: Vector3 = Vector3.ZERO
var state: AIState = AIState.IDLE_PATROL
var phase2_enraged: bool = false

var _camp_manager: Node = null
var _visual_root: Node3D = null
var _body_node: Node3D = null
var _torso_node: Node3D = null
var _head_pivot: Node3D = null
var _arm_l: Node3D = null
var _arm_r: Node3D = null
var _weapon_pivot: Node3D = null
var _leg_l: Node3D = null
var _leg_r: Node3D = null
var _leg_bl: Node3D = null
var _leg_br: Node3D = null
var _tail_pivot: Node3D = null
var _halo_node: Node3D = null
var _wing_l: Node3D = null
var _wing_r: Node3D = null
var _boss_ring: MeshInstance3D = null
var _charge_anchor: Node3D = null
var _charge_orb: MeshInstance3D = null
var _hover_mode: bool = false
var _quadruped_mode: bool = false
var _materials: Array[StandardMaterial3D] = []
var _orig_mat_em: Array[Dictionary] = []
var _eye_mat_indices: Array[int] = []
var _red_eyes_active: bool = false
var _eye_flare_node: Node3D = null
var _boss_skills: Array[Dictionary] = []
var _active_skill_name: String = ""
var _active_skill_pattern: String = ""
var _active_skill_dmg_mult: float = 1.65
var _torso_base_pos: Vector3 = Vector3.ZERO
var _body_base_scale: Vector3 = Vector3.ONE

var _hp_bar_root: Node3D = null
var _hp_fill_mesh: MeshInstance3D = null
var _hp_fill_mat: StandardMaterial3D = null
var _name_label: Label3D = null
var _hp_bar_width: float = 1.65
var _last_label_hp: int = -1

var _attack_timer: float = 0.0
var _skill_timer: float = 3.5
var _heal_ally_timer: float = 4.5
var _patrol_timer: float = 1.5
var _patrol_target: Vector3 = Vector3.ZERO
var _respawn_timer: float = 0.0
var _hit_flash_timer: float = 0.0

# Smooth articulated animation state
var _anim_phase: float = 0.0
var _breath_phase: float = 0.0
var _move_blend: float = 0.0
var _attack_anim_t: float = 1.0
var _attack_anim_dur: float = 0.50
var _attack_dir_sign: float = 1.0
var _recoil_timer: float = 0.0
var _slam_impact_timer: float = 0.0
var _roar_timer: float = 0.0
var _death_anim_timer: float = 0.0
var _death_anim_active: bool = false
var _skill_pattern_idx: int = 0

# Active windup telegraph state (supports primary + satellite Boss patterns)
var _windup_timer: float = 0.0
var _windup_total: float = 0.95
var _windup_zones: Array[Dictionary] = [] # [{ "center": Vector3, "radius": float, "outer": MeshInstance3D, "inner": MeshInstance3D }]

# Debuffs applied by Hero & Unified CombatComponent
var combat_component: CombatCompScript = null
var _slow_timer: float = 0.0
var _burn_timer: float = 0.0
var _burn_dps: float = 0.0
var _burn_tick_acc: float = 0.0
var _hero_exception_added: bool = false


func setup(zone_cfg: Dictionary, unit_cfg: Dictionary, spawn_pos: Vector3, p_is_boss: bool, p_camp_id: int, manager: Node) -> void:
	_camp_manager = manager
	is_boss = p_is_boss
	camp_id = p_camp_id
	home_pos = spawn_pos

	zone_tier = int(zone_cfg.get("tier", 1))
	zone_name = str(zone_cfg.get("zone_name", ""))
	region_id = int(zone_cfg.get("region_id", 0))
	theme_color = zone_cfg.get("theme_color", Color.WHITE) as Color
	boss_buff_id = str(zone_cfg.get("boss_buff_id", ""))
	boss_buff_name = str(zone_cfg.get("boss_buff_name", ""))

	monster_id = str(unit_cfg.get("id", "mob"))
	display_name = str(unit_cfg.get("name", "Quái"))
	role_label = str(unit_cfg.get("role", ""))
	max_hp = float(unit_cfg.get("hp", 100.0))
	current_hp = max_hp
	attack_damage = float(unit_cfg.get("damage", 8.0))
	move_speed = float(unit_cfg.get("move_speed", 4.5))
	attack_range = float(unit_cfg.get("attack_range", 2.4))
	attack_cd = float(unit_cfg.get("attack_cd", 1.3))
	aggro_range = float(unit_cfg.get("aggro_range", 13.0))
	leash_range = float(unit_cfg.get("leash_range", 25.0))
	gold_reward = int(unit_cfg.get("gold", 30))
	exp_reward = int(unit_cfg.get("exp", 35))
	visual_scale = float(unit_cfg.get("scale", 1.0))
	archetype = str(unit_cfg.get("archetype", ""))
	status_effect = str(unit_cfg.get("status", ""))
	is_ranged = bool(unit_cfg.get("ranged", false))
	is_ranged_boss = bool(unit_cfg.get("ranged_boss", false))
	heals_allies = bool(unit_cfg.get("heals_allies", false))
	reveals_stealth = bool(unit_cfg.get("reveals_stealth", false))
	lifesteal_ratio = float(unit_cfg.get("lifesteal", 0.0))
	if unit_cfg.has("proj_color"):
		proj_color = unit_cfg["proj_color"] as Color
	skill_cd_base = float(unit_cfg.get("skill_cd", 10.0))
	skill_radius = float(unit_cfg.get("skill_radius", 4.5 if not is_boss else 7.2))
	skill_windup = float(unit_cfg.get("skill_windup", 0.90))
	_boss_skills.clear()
	if unit_cfg.has("skills") and unit_cfg["skills"] is Array:
		for sk_entry in unit_cfg["skills"]:
			if sk_entry is Dictionary:
				_boss_skills.append(sk_entry as Dictionary)
	respawn_duration = 75.0 if is_boss else 22.0
	_attack_anim_dur = 0.56 if is_boss else 0.46

	name = "%s_%d" % [monster_id, p_camp_id]
	add_to_group("farm_monster")
	if is_boss:
		add_to_group("region_boss")

	# Jolt Physics setup (Layer 2 = monsters, collides with Layer 1 world/buildings)
	collision_layer = 2
	collision_mask = 1
	axis_lock_linear_y = true
	axis_lock_angular_x = true
	axis_lock_angular_z = true

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = (0.72 if is_boss else 0.44) * clampf(visual_scale, 0.85, 1.55)
	cap.height = (2.8 if is_boss else 1.75) * clampf(visual_scale, 0.85, 1.45)
	col.shape = cap
	col.position = Vector3(0.0, cap.height * 0.5, 0.0)
	add_child(col)

	# Build articulated stylized 3D rig
	var rig: Dictionary = VisualBuilderScript.build_visual(archetype, visual_scale, is_boss, theme_color)
	_visual_root = rig["root"] as Node3D
	_body_node = rig["body"] as Node3D
	_torso_node = rig.get("torso", null) as Node3D
	_head_pivot = rig.get("head_pivot", null) as Node3D
	_arm_l = rig.get("arm_l", null) as Node3D
	_arm_r = rig.get("arm_r", null) as Node3D
	_weapon_pivot = rig["weapon_pivot"] as Node3D
	_leg_l = rig.get("leg_l", null) as Node3D
	_leg_r = rig.get("leg_r", null) as Node3D
	_leg_bl = rig.get("leg_bl", null) as Node3D
	_leg_br = rig.get("leg_br", null) as Node3D
	_tail_pivot = rig.get("tail_pivot", null) as Node3D
	_halo_node = rig.get("halo_node", null) as Node3D
	_wing_l = rig.get("wing_l", null) as Node3D
	_wing_r = rig.get("wing_r", null) as Node3D
	_boss_ring = rig.get("boss_ring", null) as MeshInstance3D
	_charge_anchor = rig.get("charge_anchor", null) as Node3D
	_hover_mode = bool(rig["hover"])
	_quadruped_mode = bool(rig.get("quadruped", false))
	_materials = rig["materials"]
	if _torso_node != null:
		_torso_base_pos = _torso_node.position
	if _body_node != null:
		_body_base_scale = _body_node.scale
	_orig_mat_em.clear()
	_eye_mat_indices.clear()
	for m_i in range(_materials.size()):
		var m: StandardMaterial3D = _materials[m_i]
		_orig_mat_em.append({
			"albedo": m.albedo_color,
			"enabled": m.emission_enabled,
			"color": m.emission,
			"energy": m.emission_energy_multiplier,
		})
		if m.has_meta("is_eye_mat"):
			_eye_mat_indices.append(m_i)
	add_child(_visual_root)

	_build_overhead_bar()
	combat_component = CombatCompScript.new()
	combat_component.name = "CombatComponent"
	add_child(combat_component)
	var mob_armor: float = float(zone_tier) * 12.0 * (1.25 if is_boss else 1.0)
	combat_component.setup_for_enemy(self, display_name, max_hp, mob_armor, attack_damage, is_boss, manager as Node3D)
	combat_component.damage_taken.connect(_on_combat_damage_taken)
	combat_component.stun_state_changed.connect(_on_combat_stun_changed)
	combat_component.died.connect(_on_combat_died)
	_patrol_target = home_pos
	_anim_phase = randf() * TAU
	_breath_phase = randf() * TAU
	_skill_timer = 4.5 if is_boss else 999.0


func get_combat_component() -> CombatCompScript:
	return combat_component


func apply_knockback_impulse(kb_vec: Vector3) -> void:
	if not is_alive() or is_boss or kb_vec.length_squared() < 0.01:
		return
	var capped: Vector3 = kb_vec.limit_length(2.4) * 0.32
	move_and_collide(Vector3(capped.x, 0.0, capped.z))
	global_position.y = home_pos.y


func _on_combat_damage_taken(_amount: float, _dtype: int, _is_crit: bool, _attacker: Node, _shielded: float) -> void:
	if not is_alive() or state == AIState.LEASH_RETURN:
		return
	current_hp = combat_component.get_current_hp()
	_hit_flash_timer = 0.14
	_recoil_timer = 0.24 if not is_boss else 0.15
	_set_hit_flash(true)
	if state == AIState.IDLE_PATROL:
		state = AIState.AGGRO_CHASE
		if _camp_manager != null and _camp_manager.has_method("alert_pack"):
			_camp_manager.call("alert_pack", self, 13.0)
	if is_boss and not phase2_enraged and current_hp > 0.0 and current_hp <= max_hp * 0.40:
		phase2_enraged = true
		_roar_timer = 0.82
		_update_boss_ring_color(Color(1.0, 0.14, 0.12))
		if _camp_manager != null and _camp_manager.has_method("spawn_aoe_burst"):
			_camp_manager.call("spawn_aoe_burst", global_position + Vector3(0.0, 0.14, 0.0), 6.2, Color(1.0, 0.18, 0.12))
		if _camp_manager != null and _camp_manager.has_method("spawn_floating_text"):
			_camp_manager.call("spawn_floating_text", global_position + Vector3(0.0, 3.6 * visual_scale, 0.0), "🔥 CUỒNG NỘ GIAI ĐOẠN 2!", Color(1.0, 0.22, 0.18))
		if _camp_manager != null and _camp_manager.has_method("notify_announcement"):
			_camp_manager.call("notify_announcement", "🔥 %s ĐÃ HÓA CUỒNG NỘ (<40%% HP)!" % display_name)
	_refresh_hp_bar()


func _on_combat_stun_changed(stunned: bool) -> void:
	if stunned and state == AIState.WINDUP_SKILL:
		# Choáng ngắt ngay chiêu đang gồng của Boss/Quái!
		_clear_telegraph()
		_clear_charge_orb()
		_set_boss_red_eyes(false)
		_active_skill_name = ""
		_last_label_hp = -1
		state = AIState.AGGRO_CHASE
		_refresh_hp_bar()


func _on_combat_died(_killer: Node) -> void:
	if state != AIState.DEAD_RESPAWN:
		current_hp = 0.0
		_die()


func _ready() -> void:
	global_position = home_pos
	_refresh_hp_bar()


func _build_overhead_bar() -> void:
	_hp_bar_root = Node3D.new()
	_hp_bar_root.name = "OverheadUI"
	var bar_y: float = (2.42 if is_boss else 2.18) * visual_scale + 0.32
	_hp_bar_root.position = Vector3(0.0, bar_y, 0.0)
	add_child(_hp_bar_root)

	_hp_bar_width = 2.85 if is_boss else 1.65
	var bar_h: float = 0.24 if is_boss else 0.16

	# Dark HP bar frame
	var bg := MeshInstance3D.new()
	var bg_mesh := QuadMesh.new()
	bg_mesh.size = Vector2(_hp_bar_width + 0.10, bar_h + 0.08)
	bg.mesh = bg_mesh
	var bg_mat := StandardMaterial3D.new()
	bg_mat.albedo_color = Color(0.06, 0.07, 0.10, 0.88)
	bg_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bg_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	bg_mat.no_depth_test = true
	bg_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bg_mat.render_priority = 18
	bg.material_override = bg_mat
	_hp_bar_root.add_child(bg)

	# HP fill bar
	_hp_fill_mesh = MeshInstance3D.new()
	var fill_quad := QuadMesh.new()
	fill_quad.size = Vector2(_hp_bar_width, bar_h)
	_hp_fill_mesh.mesh = fill_quad
	_hp_fill_mat = StandardMaterial3D.new()
	_hp_fill_mat.albedo_color = Color(0.95, 0.22, 0.22) if is_boss else Color(0.95, 0.56, 0.18)
	_hp_fill_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_hp_fill_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_hp_fill_mat.no_depth_test = true
	_hp_fill_mat.render_priority = 19
	_hp_fill_mesh.material_override = _hp_fill_mat
	_hp_bar_root.add_child(_hp_fill_mesh)

	# Name + Tier + HP Label3D (screen-space anchored cleanly above HP bar at -55deg camera pitch)
	_name_label = Label3D.new()
	_name_label.position = Vector3(0.0, 0.0, 0.0)
	_name_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_name_label.offset = Vector2(0.0, 26.0 if is_boss else 18.0)
	_name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_name_label.no_depth_test = true
	_name_label.render_priority = 20
	_name_label.font_size = 34 if is_boss else 24
	_name_label.pixel_size = 0.0095 if is_boss else 0.0085
	_name_label.outline_size = 8
	_name_label.outline_modulate = Color(0.05, 0.05, 0.08, 0.95)
	_name_label.modulate = Color(1.0, 0.86, 0.35) if is_boss else Color(0.96, 0.96, 0.98)
	_hp_bar_root.add_child(_name_label)


func _refresh_hp_bar() -> void:
	if _hp_fill_mesh == null or _name_label == null:
		return
	var ratio: float = clampf(current_hp / maxf(1.0, max_hp), 0.0, 1.0)
	_hp_fill_mesh.scale.x = maxf(0.001, ratio)
	if is_boss:
		_hp_fill_mat.albedo_color = Color(1.0, 0.12, 0.26) if phase2_enraged else Color(0.95, 0.26, 0.18)
	else:
		_hp_fill_mat.albedo_color = Color(0.28, 0.86, 0.38) if ratio > 0.55 else (Color(0.96, 0.72, 0.16) if ratio > 0.25 else Color(0.95, 0.22, 0.20))
	var hp_int: int = int(ceil(current_hp))
	if hp_int != _last_label_hp or state == AIState.WINDUP_SKILL:
		_last_label_hp = hp_int
		var tag: String = "[Bãi %d] %s" % [zone_tier, display_name]
		if phase2_enraged:
			tag = "🔥 " + tag
		if state == AIState.WINDUP_SKILL and not _active_skill_name.is_empty():
			_name_label.text = "⚠️ %s!\n%s (%d / %d HP)" % [_active_skill_name, tag, hp_int, int(max_hp)]
		else:
			_name_label.text = "%s\n%d / %d HP" % [tag, hp_int, int(max_hp)]


func is_alive() -> bool:
	return state != AIState.DEAD_RESPAWN and current_hp > 0.0


func alert_to_hero() -> void:
	if state == AIState.IDLE_PATROL:
		state = AIState.AGGRO_CHASE


func apply_debuff(kind: String, duration: float, dps: float = 0.0) -> void:
	if not is_alive():
		return
	if kind == "slow":
		_slow_timer = maxf(_slow_timer, duration)
		if combat_component != null:
			combat_component.apply_status_effect(StatusEffectScript.create_slow(0.35, duration))
	elif kind == "burn":
		_burn_timer = maxf(_burn_timer, duration)
		_burn_dps = maxf(_burn_dps, dps)
		if combat_component != null:
			combat_component.apply_status_effect(StatusEffectScript.create_burn(maxf(8.0, dps), duration))


func take_damage(amount: float, is_crit: bool = false, knockback_dir: Vector3 = Vector3.ZERO) -> void:
	if not is_alive() or state == AIState.LEASH_RETURN:
		return
	var dmg: float = maxf(1.0, amount)
	current_hp = maxf(0.0, current_hp - dmg)
	if combat_component != null:
		combat_component.set_current_hp(current_hp)
	_hit_flash_timer = 0.14
	_recoil_timer = 0.24 if not is_boss else 0.15
	_set_hit_flash(true)

	if _camp_manager != null and _camp_manager.has_method("spawn_floating_text"):
		var txt: String = ("⚡-%d!" % int(round(dmg))) if is_crit else ("-%d" % int(round(dmg)))
		var col: Color = Color(1.0, 0.86, 0.20) if is_crit else Color(1.0, 0.96, 0.92)
		_camp_manager.call("spawn_floating_text", global_position + Vector3(0.0, 2.1 * visual_scale, 0.0), txt, col)

	if state == AIState.IDLE_PATROL:
		state = AIState.AGGRO_CHASE
		if _camp_manager != null and _camp_manager.has_method("alert_pack"):
			_camp_manager.call("alert_pack", self, 13.0)

	# Jolt-safe knockback on non-boss mobs (never clips into walls/buildings/rocks)
	if not is_boss and knockback_dir.length_squared() > 0.01:
		var kb := knockback_dir.normalized() * 0.42
		move_and_collide(Vector3(kb.x, 0.0, kb.z))
		global_position.y = home_pos.y

	# Boss Phase 2 Enrage at <= 40% HP
	if is_boss and not phase2_enraged and current_hp > 0.0 and current_hp <= max_hp * 0.40:
		phase2_enraged = true
		_roar_timer = 0.82
		_update_boss_ring_color(Color(1.0, 0.14, 0.12))
		if _camp_manager != null and _camp_manager.has_method("spawn_aoe_burst"):
			_camp_manager.call("spawn_aoe_burst", global_position + Vector3(0.0, 0.14, 0.0), 6.2, Color(1.0, 0.18, 0.12))
		if _camp_manager != null and _camp_manager.has_method("spawn_floating_text"):
			_camp_manager.call("spawn_floating_text", global_position + Vector3(0.0, 3.6 * visual_scale, 0.0), "🔥 CUỒNG NỘ GIAI ĐOẠN 2!", Color(1.0, 0.22, 0.18))
		if _camp_manager != null and _camp_manager.has_method("notify_announcement"):
			_camp_manager.call("notify_announcement", "🔥 %s ĐÃ HÓA CUỒNG NỘ (<40%% HP)!" % display_name)

	_refresh_hp_bar()

	if current_hp <= 0.0:
		_die()


func heal_amount(amount: float) -> void:
	if not is_alive() or amount <= 0.0:
		return
	var prev: float = current_hp
	if combat_component != null:
		var actual_c: float = combat_component.receive_heal(amount, true)
		current_hp = combat_component.get_current_hp()
		if actual_c >= 0.5:
			_refresh_hp_bar()
		return
	current_hp = minf(max_hp, current_hp + amount)
	var actual: float = current_hp - prev
	if actual >= 2.0:
		_refresh_hp_bar()
		if _camp_manager != null and _camp_manager.has_method("spawn_floating_text"):
			_camp_manager.call("spawn_floating_text", global_position + Vector3(0.0, 2.2 * visual_scale, 0.0), "+%d HP" % int(round(actual)), Color(0.28, 1.0, 0.48))


func _die() -> void:
	state = AIState.DEAD_RESPAWN
	_respawn_timer = respawn_duration
	_clear_telegraph()
	_clear_charge_orb()
	_set_boss_red_eyes(false)
	_set_hit_flash(false)
	velocity = Vector3.ZERO
	collision_layer = 0
	if _hp_bar_root != null:
		_hp_bar_root.visible = false
	_death_anim_active = true
	_death_anim_timer = 0.72
	if _camp_manager != null and _camp_manager.has_method("on_monster_killed"):
		_camp_manager.call("on_monster_killed", self)


func _respawn() -> void:
	state = AIState.IDLE_PATROL
	phase2_enraged = false
	current_hp = max_hp
	if combat_component != null:
		combat_component.set_current_hp(max_hp)
		combat_component.status_manager.clear_all_effects()
	_slow_timer = 0.0
	_burn_timer = 0.0
	_attack_timer = 0.4
	_skill_timer = 4.5 if is_boss else 999.0
	_death_anim_active = false
	_death_anim_timer = 0.0
	_roar_timer = 0.0
	_recoil_timer = 0.0
	_slam_impact_timer = 0.0
	_attack_anim_t = 1.0
	global_position = home_pos
	visible = true
	collision_layer = 2
	if _hp_bar_root != null:
		_hp_bar_root.visible = true
	if _body_node != null:
		_body_node.rotation = Vector3.ZERO
		_body_node.position = Vector3.ZERO
		_body_node.scale = _body_base_scale
	_update_boss_ring_color(theme_color)
	_refresh_hp_bar()


func _update_boss_ring_color(col: Color) -> void:
	if _boss_ring == null or not is_instance_valid(_boss_ring):
		return
	var m := _boss_ring.material_override as StandardMaterial3D
	if m != null:
		m.albedo_color = Color(col.r, col.g, col.b, 0.85)
		m.emission = col
		m.emission_energy_multiplier = 2.8 if phase2_enraged else 2.1


func _set_boss_red_eyes(on: bool) -> void:
	_red_eyes_active = on
	for e_idx in _eye_mat_indices:
		if e_idx < 0 or e_idx >= _materials.size():
			continue
		var em: StandardMaterial3D = _materials[e_idx]
		if not is_instance_valid(em):
			continue
		if on:
			em.albedo_color = Color(1.0, 0.05, 0.08)
			em.emission_enabled = true
			em.emission = Color(1.0, 0.04, 0.06)
			em.emission_energy_multiplier = 4.6
		elif e_idx < _orig_mat_em.size():
			var orig: Dictionary = _orig_mat_em[e_idx]
			em.albedo_color = orig["albedo"] as Color
			em.emission_enabled = bool(orig["enabled"])
			em.emission = orig["color"] as Color
			em.emission_energy_multiplier = float(orig["energy"])

	if on:
		if _eye_flare_node == null and _head_pivot != null:
			_eye_flare_node = Node3D.new()
			_eye_flare_node.name = "BossRedEyeFlare"
			_head_pivot.add_child(_eye_flare_node)
			var flare_mat := StandardMaterial3D.new()
			flare_mat.albedo_color = Color(1.0, 0.08, 0.10, 0.90)
			flare_mat.emission_enabled = true
			flare_mat.emission = Color(1.0, 0.04, 0.06)
			flare_mat.emission_energy_multiplier = 4.5
			flare_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			flare_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			for sx in [-0.14, 0.14]:
				var sp := MeshInstance3D.new()
				var sm := SphereMesh.new()
				sm.radius = 0.095
				sm.height = 0.19
				sp.mesh = sm
				sp.scale = Vector3(1.5, 0.55, 0.8)
				sp.position = Vector3(sx, 0.24, 0.34)
				sp.material_override = flare_mat
				sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				_eye_flare_node.add_child(sp)
			var crown_ring := MeshInstance3D.new()
			var tm := TorusMesh.new()
			tm.inner_radius = 0.36
			tm.outer_radius = 0.43
			crown_ring.mesh = tm
			crown_ring.position = Vector3(0.0, 0.52, 0.06)
			crown_ring.material_override = flare_mat
			crown_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_eye_flare_node.add_child(crown_ring)
	else:
		if _eye_flare_node != null and is_instance_valid(_eye_flare_node):
			_eye_flare_node.queue_free()
		_eye_flare_node = null


func _set_hit_flash(on: bool) -> void:
	for idx in range(_materials.size()):
		var m: StandardMaterial3D = _materials[idx]
		if not is_instance_valid(m):
			continue
		if on:
			m.emission_enabled = true
			m.emission = Color(1.0, 0.92, 0.82)
			m.emission_energy_multiplier = 1.65
		elif _red_eyes_active and _eye_mat_indices.has(idx):
			m.albedo_color = Color(1.0, 0.05, 0.08)
			m.emission_enabled = true
			m.emission = Color(1.0, 0.04, 0.06)
			m.emission_energy_multiplier = 4.6
		elif idx < _orig_mat_em.size():
			var orig: Dictionary = _orig_mat_em[idx]
			m.emission_enabled = bool(orig["enabled"])
			m.emission = orig["color"] as Color
			m.emission_energy_multiplier = float(orig["energy"])


func _physics_process(delta: float) -> void:
	if state == AIState.DEAD_RESPAWN:
		# Smooth dramatic collapse animation before disappearing
		if _death_anim_active:
			_death_anim_timer -= delta
			var t: float = clampf(1.0 - (_death_anim_timer / 0.72), 0.0, 1.0)
			var ease_t: float = t * t
			if _body_node != null:
				_body_node.rotation_degrees.x = lerpf(0.0, 82.0, ease_t)
				_body_node.position.y = lerpf(0.0, -0.35 * visual_scale, ease_t)
				var shrink: float = lerpf(1.0, 0.15, maxf(0.0, (t - 0.45) / 0.55))
				_body_node.scale = _body_base_scale * shrink
			if _death_anim_timer <= 0.0:
				_death_anim_active = false
				visible = false
		_respawn_timer -= delta
		if _respawn_timer <= 0.0:
			_respawn()
		return

	if _camp_manager == null:
		return
	var hero_node: Node3D = _camp_manager.call("get_hero_node") as Node3D
	if hero_node == null:
		return
	if not _hero_exception_added and hero_node is PhysicsBody3D:
		add_collision_exception_with(hero_node)
		_hero_exception_added = true

	if _hit_flash_timer > 0.0:
		_hit_flash_timer -= delta
		if _hit_flash_timer <= 0.0:
			_set_hit_flash(false)

	var dist_to_hero: float = Vector2(global_position.x - hero_node.global_position.x, global_position.z - hero_node.global_position.z).length()
	# Distance visibility & overhead UI culling outside MOBA camera view
	if state == AIState.IDLE_PATROL:
		var vis_near: bool = dist_to_hero <= 75.0
		if _visual_root != null and _visual_root.visible != vis_near:
			_visual_root.visible = vis_near
		if _hp_bar_root != null:
			var bar_near: bool = dist_to_hero <= (46.0 if is_boss else 32.0)
			if _hp_bar_root.visible != bar_near:
				_hp_bar_root.visible = bar_near
		if dist_to_hero > 78.0:
			return
	else:
		if _visual_root != null and not _visual_root.visible:
			_visual_root.visible = true
		if _hp_bar_root != null and not _hp_bar_root.visible:
			_hp_bar_root.visible = true

	# Tick timers & status DoTs
	if _attack_timer > 0.0:
		_attack_timer = maxf(0.0, _attack_timer - delta)
	if _skill_timer > 0.0:
		_skill_timer = maxf(0.0, _skill_timer - delta)
	if _slow_timer > 0.0:
		_slow_timer = maxf(0.0, _slow_timer - delta)
	if _recoil_timer > 0.0:
		_recoil_timer = maxf(0.0, _recoil_timer - delta)
	if _slam_impact_timer > 0.0:
		_slam_impact_timer = maxf(0.0, _slam_impact_timer - delta)
	if _roar_timer > 0.0:
		_roar_timer = maxf(0.0, _roar_timer - delta)
	if _hit_flash_timer > 0.0:
		_hit_flash_timer -= delta
		if _hit_flash_timer <= 0.0:
			_set_hit_flash(false)
	if _burn_timer > 0.0:
		_burn_timer -= delta
		_burn_tick_acc += delta
		if _burn_tick_acc >= 0.5:
			_burn_tick_acc -= 0.5
			take_damage(_burn_dps * 0.5, false, Vector3.ZERO)
			if not is_alive():
				return

	# Animate articulated skeletal rig smoothly
	_animate_rig(delta, hero_node)

	# Nếu đang bị CHOÁNG (Stun): khóa hoàn toàn di chuyển & hành động trong duration
	if combat_component != null and combat_component.is_stunned():
		velocity = Vector3.ZERO
		return

	var hero_stealthed: bool = bool(_camp_manager.call("is_hero_stealthed"))
	var hero_alive: bool = bool(_camp_manager.call("is_hero_alive"))
	var can_see_hero: bool = hero_alive and (not hero_stealthed or dist_to_hero <= 3.2 or (reveals_stealth and dist_to_hero <= 8.0))
	var dist_home: float = Vector2(global_position.x - home_pos.x, global_position.z - home_pos.z).length()

	match state:
		AIState.IDLE_PATROL:
			if can_see_hero and dist_to_hero <= aggro_range:
				state = AIState.AGGRO_CHASE
			else:
				_tick_patrol(delta)

		AIState.LEASH_RETURN:
			current_hp = minf(max_hp, current_hp + max_hp * 0.25 * delta)
			_refresh_hp_bar()
			if dist_home <= 1.2:
				current_hp = max_hp
				phase2_enraged = false
				_update_boss_ring_color(theme_color)
				_refresh_hp_bar()
				state = AIState.IDLE_PATROL
				velocity = Vector3.ZERO
			else:
				_move_toward_xz(home_pos, move_speed * 1.45, delta)

		AIState.WINDUP_SKILL:
			velocity = Vector3.ZERO
			_face_toward(hero_node.global_position, delta * 0.65)
			_windup_timer -= delta
			var prog: float = clampf(1.0 - (_windup_timer / maxf(0.05, _windup_total)), 0.0, 1.0)
			for wz in _windup_zones:
				var inner: MeshInstance3D = wz.get("inner", null) as MeshInstance3D
				if inner != null and is_instance_valid(inner):
					inner.scale = Vector3(maxf(0.05, prog), 1.0, maxf(0.05, prog))
			if _charge_orb != null and is_instance_valid(_charge_orb):
				var orb_s: float = lerpf(0.20, 1.35 if _active_skill_pattern == "ultimate_slam" else 0.95, prog) * (1.0 + sin(prog * 22.0) * 0.12)
				_charge_orb.scale = Vector3.ONE * orb_s
			if _windup_timer <= 0.0:
				_execute_telegraphed_skill()
				_clear_telegraph()
				_clear_charge_orb()
				_set_boss_red_eyes(false)
				_active_skill_name = ""
				_last_label_hp = -1
				_refresh_hp_bar()
				state = AIState.AGGRO_CHASE

		AIState.AGGRO_CHASE:
			var near_npc_safe: bool = false
			if _camp_manager.has_method("is_inside_npc_safe_zone"):
				near_npc_safe = bool(_camp_manager.call("is_inside_npc_safe_zone", global_position, 11.5)) or bool(_camp_manager.call("is_inside_npc_safe_zone", hero_node.global_position, 7.8))
			if near_npc_safe or not hero_alive or dist_home > leash_range or (hero_stealthed and not can_see_hero and dist_to_hero > 6.5):
				_clear_telegraph()
				_clear_charge_orb()
				_set_boss_red_eyes(false)
				_active_skill_name = ""
				_last_label_hp = -1
				_refresh_hp_bar()
				state = AIState.LEASH_RETURN
				if _camp_manager.has_method("spawn_floating_text"):
					_camp_manager.call("spawn_floating_text", global_position + Vector3(0.0, 2.4 * visual_scale, 0.0), "↩ QUAY VỀ BÃI", Color(0.75, 0.85, 1.0))
				return

			# Ally Healer mechanic (Jade-Totem Shaman)
			if heals_allies:
				_heal_ally_timer -= delta
				if _heal_ally_timer <= 0.0:
					_heal_ally_timer = 5.5
					if _camp_manager.has_method("heal_weakest_packmate"):
						_camp_manager.call("heal_weakest_packmate", self, 14.0)

			# Face hero smoothly
			_face_toward(hero_node.global_position, delta)

			# Farm mobs use basic attacks only; Region Bosses unleash 1 of 3 signature skills every ~10s!
			if is_boss and _skill_timer <= 0.0 and dist_to_hero <= (skill_radius + 5.5):
				_begin_telegraphed_skill(hero_node.global_position)
				return

			var cc_spd: float = combat_component.status_manager.get_speed_multiplier() if (combat_component != null and combat_component.status_manager != null) else 1.0
			var spd_mult: float = minf(cc_spd, 0.55 if _slow_timer > 0.0 else 1.0) * (1.22 if phase2_enraged else 1.0)
			if dist_to_hero > attack_range * 0.92:
				_move_toward_xz(hero_node.global_position, move_speed * spd_mult, delta)
			else:
				velocity = Vector3.ZERO
				if _attack_timer <= 0.0:
					_perform_basic_attack(hero_node.global_position)


func _tick_patrol(delta: float) -> void:
	_patrol_timer -= delta
	var d_pat: float = Vector2(global_position.x - _patrol_target.x, global_position.z - _patrol_target.z).length()
	if _patrol_timer <= 0.0 or d_pat <= 0.7:
		_patrol_timer = randf_range(2.4, 5.2)
		var ang: float = randf() * TAU
		var r: float = randf_range(0.0, 3.2 if not is_boss else 2.2)
		_patrol_target = home_pos + Vector3(cos(ang) * r, 0.0, sin(ang) * r)
		velocity = Vector3.ZERO
	elif d_pat > 0.7:
		_move_toward_xz(_patrol_target, move_speed * 0.42, delta)


func _move_toward_xz(target: Vector3, spd: float, delta: float) -> void:
	var diff := Vector3(target.x - global_position.x, 0.0, target.z - global_position.z)
	if diff.length_squared() < 0.001:
		velocity = Vector3.ZERO
		return
	var dir := diff.normalized()
	# Soft lateral pack separation so melee monsters fan out around hero instead of stacking on 1 pixel
	if not is_boss and _camp_manager != null and _camp_manager.has_method("compute_pack_separation"):
		var sep: Vector3 = _camp_manager.call("compute_pack_separation", self, 1.85) as Vector3
		dir = (dir + sep * 0.75).normalized()
	velocity = dir * spd
	move_and_slide()
	global_position.y = home_pos.y
	_face_toward(target, delta)


func _face_toward(target: Vector3, delta: float) -> void:
	var dx: float = target.x - global_position.x
	var dz: float = target.z - global_position.z
	if dx * dx + dz * dz > 0.001 and _visual_root != null:
		var yaw: float = atan2(dx, dz)
		var turn_spd: float = 6.5 if is_boss else 9.5
		_visual_root.rotation.y = lerp_angle(_visual_root.rotation.y, yaw, clampf(delta * turn_spd, 0.0, 1.0))


func _perform_basic_attack(hero_pos: Vector3) -> void:
	var cd_mult: float = 0.78 if phase2_enraged else 1.0
	_attack_timer = attack_cd * cd_mult
	_attack_anim_t = 0.0
	_attack_dir_sign = -_attack_dir_sign
	var dmg: float = attack_damage * (1.15 if phase2_enraged else 1.0)

	if is_ranged or is_ranged_boss:
		var origin: Vector3 = global_position + Vector3(0.0, 1.45 * visual_scale, 0.0)
		var dir: Vector3 = Vector3(hero_pos.x - global_position.x, 0.0, hero_pos.z - global_position.z).normalized()
		var speed: float = 15.5 if is_boss else 12.5
		if _camp_manager.has_method("spawn_enemy_projectile"):
			_camp_manager.call("spawn_enemy_projectile", origin, dir, speed, attack_range + 4.5, dmg, proj_color, status_effect, self)
	else:
		if _camp_manager.has_method("spawn_slash_arc") and _visual_root != null:
			var fwd := Vector3(sin(_visual_root.rotation.y), 0.0, cos(_visual_root.rotation.y))
			_camp_manager.call("spawn_slash_arc", global_position + fwd * (1.15 * visual_scale) + Vector3(0, 1.15 * visual_scale, 0), _visual_root.rotation.y, 1.55 * visual_scale, theme_color)
		if _camp_manager.has_method("damage_hero"):
			var dealt: float = float(_camp_manager.call("damage_hero", dmg, status_effect, display_name, self))
			if dealt > 0.0 and lifesteal_ratio > 0.0:
				heal_amount(dealt * lifesteal_ratio)


func _spawn_telegraph_circle(center: Vector3, radius: float, tele_col: Color) -> Dictionary:
	var holder := Node3D.new()
	get_parent().add_child(holder)
	holder.global_position = center

	var outer := MeshInstance3D.new()
	var om := CylinderMesh.new()
	om.top_radius = radius
	om.bottom_radius = radius
	om.height = 0.03
	om.radial_segments = 36
	outer.mesh = om
	var omat := StandardMaterial3D.new()
	omat.albedo_color = Color(tele_col.r, tele_col.g, tele_col.b, 0.18)
	omat.emission_enabled = true
	omat.emission = tele_col
	omat.emission_energy_multiplier = 1.4
	omat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	omat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	outer.material_override = omat
	outer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(outer)

	# Razor-sharp bright crimson warning border ring so range is unmistakably readable
	var border := MeshInstance3D.new()
	var bm := TorusMesh.new()
	bm.inner_radius = maxf(0.2, radius - 0.14)
	bm.outer_radius = radius
	bm.rings = 36
	bm.ring_segments = 6
	border.mesh = bm
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(1.0, 0.08, 0.10, 0.94)
	bmat.emission_enabled = true
	bmat.emission = Color(1.0, 0.06, 0.08)
	bmat.emission_energy_multiplier = 3.4
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	border.material_override = bmat
	border.position = Vector3(0.0, 0.03, 0.0)
	border.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(border)

	var inner := MeshInstance3D.new()
	var im := CylinderMesh.new()
	im.top_radius = radius
	im.bottom_radius = radius
	im.height = 0.05
	im.radial_segments = 36
	inner.mesh = im
	var imat := StandardMaterial3D.new()
	imat.albedo_color = Color(1.0, 0.12, 0.12, 0.50)
	imat.emission_enabled = true
	imat.emission = Color(1.0, 0.08, 0.08)
	imat.emission_energy_multiplier = 2.6
	imat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	imat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	inner.material_override = imat
	inner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inner.scale = Vector3(0.05, 1.0, 0.05)
	get_parent().add_child(inner)
	inner.global_position = center + Vector3(0.0, 0.025, 0.0)
	return {"center": center, "radius": radius, "outer": holder, "inner": inner}


func _begin_telegraphed_skill(hero_pos: Vector3) -> void:
	state = AIState.WINDUP_SKILL
	var cd_mult: float = 0.78 if phase2_enraged else 1.0
	_skill_timer = skill_cd_base * cd_mult

	# Select 1 of the Boss's 3 signature skills in rotation: Fast (0.55s) -> Multi (1.10s) -> Slow Ultimate (1.90s)
	var sk_cfg: Dictionary = {}
	if not _boss_skills.is_empty():
		sk_cfg = _boss_skills[_skill_pattern_idx % _boss_skills.size()]
	_skill_pattern_idx += 1

	_active_skill_name = str(sk_cfg.get("name", "Tuyệt Kỹ Boss"))
	_active_skill_pattern = str(sk_cfg.get("pattern", "ultimate_slam"))
	_active_skill_dmg_mult = float(sk_cfg.get("dmg_mult", 1.75))
	var base_windup: float = float(sk_cfg.get("windup", skill_windup))
	var base_rad: float = float(sk_cfg.get("radius", skill_radius))

	_windup_total = base_windup * (0.88 if phase2_enraged else 1.0)
	_windup_timer = _windup_total
	var main_radius: float = base_rad * (1.12 if phase2_enraged else 1.0)

	_clear_telegraph()
	_set_boss_red_eyes(true)
	_last_label_hp = -1
	_refresh_hp_bar()

	if _camp_manager != null and _camp_manager.has_method("spawn_floating_text"):
		var speed_tag: String = "⚡ CHIÊU NHANH: " if _active_skill_pattern == "fast_strike" else ("☠️ TUYỆT KỸ: " if _active_skill_pattern == "ultimate_slam" else "⚠️ CHIÊU BOSS: ")
		_camp_manager.call("spawn_floating_text", global_position + Vector3(0.0, 3.1 * visual_scale, 0.0), speed_tag + _active_skill_name + "!", Color(1.0, 0.20, 0.18))

	var tele_col := Color(1.0, 0.10, 0.10)
	var dir_to_h := Vector3(hero_pos.x - global_position.x, 0.0, hero_pos.z - global_position.z)
	if dir_to_h.length_squared() < 0.01:
		dir_to_h = Vector3.FORWARD
	dir_to_h = dir_to_h.normalized()

	if _active_skill_pattern == "fast_strike":
		# Skill 1 (Fast ~0.55s): Snap forward strike locked directly onto Hero's position
		var strike_pt := Vector3(hero_pos.x, home_pos.y + 0.08, hero_pos.z)
		_windup_zones.append(_spawn_telegraph_circle(strike_pt, main_radius, tele_col))
	elif _active_skill_pattern == "multi_eruption":
		# Skill 2 (Medium ~1.10s): 4-zone surrounding eruption around Hero
		var h_ground := Vector3(hero_pos.x, home_pos.y + 0.08, hero_pos.z)
		_windup_zones.append(_spawn_telegraph_circle(h_ground, main_radius * 0.90, tele_col))
		for k in range(3):
			var ang: float = atan2(dir_to_h.z, dir_to_h.x) + float(k) * (TAU / 3.0) + 0.52
			var off := Vector3(cos(ang) * 5.2, 0.0, sin(ang) * 5.2)
			_windup_zones.append(_spawn_telegraph_circle(h_ground + off, main_radius * 0.78, tele_col))
	else:
		# Skill 3 (Slow Ultimate ~1.90s): Colossal arena-wide cataclysm slam
		var ult_center := Vector3(hero_pos.x, home_pos.y + 0.08, hero_pos.z) if is_ranged_boss else Vector3(global_position.x, home_pos.y + 0.08, global_position.z)
		_windup_zones.append(_spawn_telegraph_circle(ult_center, main_radius, tele_col))

	# Spawn pulsing crimson-gold Charge Energy Orb at Boss weapon / maw
	_clear_charge_orb()
	if _charge_anchor != null:
		_charge_orb = MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.28 if _active_skill_pattern == "ultimate_slam" else 0.22
		sm.height = sm.radius * 2.0
		_charge_orb.mesh = sm
		var cm := StandardMaterial3D.new()
		cm.albedo_color = Color(1.0, 0.14, 0.14, 0.62)
		cm.emission_enabled = true
		cm.emission = Color(1.0, 0.10, 0.10)
		cm.emission_energy_multiplier = 3.4
		cm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		cm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_charge_orb.material_override = cm
		_charge_orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_charge_orb.scale = Vector3.ONE * 0.20
		_charge_anchor.add_child(_charge_orb)


func _execute_telegraphed_skill() -> void:
	_slam_impact_timer = 0.48
	var mult: float = _active_skill_dmg_mult * (1.18 if phase2_enraged else 1.0)
	var skill_dmg: float = attack_damage * mult
	var hero_node: Node3D = _camp_manager.call("get_hero_node") as Node3D
	var hit_hero: bool = false
	for wz in _windup_zones:
		var c: Vector3 = wz["center"] as Vector3
		var r: float = float(wz["radius"])
		if _camp_manager != null and _camp_manager.has_method("spawn_aoe_burst"):
			_camp_manager.call("spawn_aoe_burst", c, r, Color(1.0, 0.16, 0.12) if _active_skill_pattern == "ultimate_slam" else theme_color)
		if hero_node != null and not hit_hero:
			var d: float = Vector2(hero_node.global_position.x - c.x, hero_node.global_position.z - c.z).length()
			if d <= r + 0.50:
				hit_hero = true
				var dealt: float = float(_camp_manager.call("damage_hero", skill_dmg, status_effect, display_name, self))
				if dealt > 0.0 and lifesteal_ratio > 0.0:
					heal_amount(dealt * lifesteal_ratio)


func _clear_telegraph() -> void:
	for wz in _windup_zones:
		var o: Node = wz.get("outer", null)
		var inn: Node = wz.get("inner", null)
		if o != null and is_instance_valid(o):
			o.queue_free()
		if inn != null and is_instance_valid(inn):
			inn.queue_free()
	_windup_zones.clear()


func _clear_charge_orb() -> void:
	if _charge_orb != null and is_instance_valid(_charge_orb):
		_charge_orb.queue_free()
	_charge_orb = null


## Smooth multi-part articulated procedural animation system
func _animate_rig(delta: float, hero_node: Node3D) -> void:
	if _body_node == null:
		return

	var spd: float = Vector2(velocity.x, velocity.z).length()
	var target_move: float = clampf(spd / maxf(1.5, move_speed), 0.0, 1.25)
	_move_blend = lerpf(_move_blend, target_move, clampf(delta * 9.0, 0.0, 1.0))

	var stride_rate: float = (6.8 if is_boss else 8.8) * (1.2 if phase2_enraged else 1.0)
	_anim_phase += delta * lerpf(2.2, stride_rate, clampf(_move_blend, 0.0, 1.0))
	_breath_phase += delta * (3.6 if phase2_enraged else 2.2)

	# 1. Body elevation, breathing, and squash-and-stretch punch
	var body_y: float = 0.0
	var enrage_scale: float = 1.08 if phase2_enraged else 1.0
	var squash_y: float = 1.0
	var squash_xz: float = 1.0

	if _hover_mode:
		body_y = 0.24 + sin(_breath_phase * 1.15) * 0.14
	else:
		body_y = absf(sin(_anim_phase)) * (0.065 if is_boss else 0.085) * _move_blend

	# Compute skill windup progress (0..1)
	var windup_prog: float = 0.0
	if state == AIState.WINDUP_SKILL:
		windup_prog = clampf(1.0 - (_windup_timer / maxf(0.05, _windup_total)), 0.0, 1.0)
		body_y += (0.34 if _hover_mode else 0.16) * windup_prog
		squash_y = 1.0 + 0.07 * windup_prog
		squash_xz = 1.0 - 0.035 * windup_prog

	# Slam impact squash-and-stretch
	if _slam_impact_timer > 0.0:
		var st: float = _slam_impact_timer / 0.44
		var punch: float = sin(st * PI)
		squash_y -= 0.14 * punch
		squash_xz += 0.10 * punch

	# Boss Phase-2 Enrage Roar swell
	var roar_t: float = 0.0
	if _roar_timer > 0.0:
		roar_t = sin((_roar_timer / 0.82) * PI)
		squash_y += 0.10 * roar_t
		squash_xz += 0.06 * roar_t

	_body_node.position.y = lerpf(_body_node.position.y, body_y, clampf(delta * 12.0, 0.0, 1.0))
	var target_scale := Vector3(_body_base_scale.x * enrage_scale * squash_xz, _body_base_scale.y * enrage_scale * squash_y, _body_base_scale.z * enrage_scale * squash_xz)
	_body_node.scale = _body_node.scale.lerp(target_scale, clampf(delta * 14.0, 0.0, 1.0))

	# 2. Articulated Leg Stride (Biped alternating OR Quadruped diagonal trot)
	var stride_sin: float = sin(_anim_phase)
	var leg_amp: float = (28.0 if is_boss else 36.0) * clampf(_move_blend, 0.0, 1.0)
	if _leg_l != null:
		_leg_l.rotation_degrees.x = lerpf(_leg_l.rotation_degrees.x, stride_sin * leg_amp, clampf(delta * 14.0, 0.0, 1.0))
	if _leg_r != null:
		_leg_r.rotation_degrees.x = lerpf(_leg_r.rotation_degrees.x, -stride_sin * leg_amp, clampf(delta * 14.0, 0.0, 1.0))
	if _quadruped_mode:
		if _leg_bl != null:
			_leg_bl.rotation_degrees.x = lerpf(_leg_bl.rotation_degrees.x, -stride_sin * leg_amp * 0.95, clampf(delta * 14.0, 0.0, 1.0))
		if _leg_br != null:
			_leg_br.rotation_degrees.x = lerpf(_leg_br.rotation_degrees.x, stride_sin * leg_amp * 0.95, clampf(delta * 14.0, 0.0, 1.0))

	# 3. Torso Organic Breathing, Walk Sway, Attack Twist, Windup Rear-Back & Hit Recoil
	var t_rot_x: float = 9.0 * _move_blend + sin(_breath_phase) * 2.2
	var t_rot_y: float = -stride_sin * 6.5 * _move_blend
	var t_rot_z: float = stride_sin * 4.8 * _move_blend

	# 3-Phase Attack Choreography (Anticipation -> Snap Strike -> Follow-Through)
	var arm_r_x: float = -stride_sin * 24.0 * _move_blend - 8.0
	var arm_r_y: float = 0.0
	var arm_r_z: float = -4.0 - sin(_breath_phase) * 3.0
	var arm_l_x: float = stride_sin * 24.0 * _move_blend - 6.0
	var arm_l_z: float = 4.0 + sin(_breath_phase) * 3.0

	if _attack_anim_t < 1.0:
		_attack_anim_t = minf(1.0, _attack_anim_t + delta / maxf(0.15, _attack_anim_dur))
		var p: float = _attack_anim_t
		if p < 0.30:
			# Anticipation: twist torso back & raise weapon high
			var k: float = sin((p / 0.30) * PI * 0.5)
			t_rot_y -= 26.0 * k * _attack_dir_sign
			t_rot_x -= 10.0 * k
			arm_r_x = lerpf(-8.0, -88.0, k)
			arm_r_z = lerpf(-4.0, -28.0 * _attack_dir_sign, k)
			arm_l_x = lerpf(-6.0, 26.0, k)
		elif p < 0.58:
			# Explosive diagonal strike snap
			var k: float = (p - 0.30) / 0.28
			var snap: float = 1.0 - pow(1.0 - k, 3.0)
			t_rot_y += lerpf(-26.0, 34.0, snap) * _attack_dir_sign
			t_rot_x += lerpf(-10.0, 18.0, snap)
			arm_r_x = lerpf(-88.0, 74.0, snap)
			arm_r_y = lerpf(-18.0, 32.0, snap) * _attack_dir_sign
			arm_r_z = lerpf(-28.0, 26.0, snap) * _attack_dir_sign
			arm_l_x = lerpf(26.0, -34.0, snap)
		else:
			# Smooth follow-through & recovery
			var k: float = (p - 0.58) / 0.42
			var ease_out: float = 1.0 - pow(1.0 - k, 2.0)
			t_rot_y += lerpf(34.0, 0.0, ease_out) * _attack_dir_sign
			t_rot_x += lerpf(18.0, 0.0, ease_out)
			arm_r_x = lerpf(74.0, -8.0, ease_out)
			arm_r_y = lerpf(32.0, 0.0, ease_out) * _attack_dir_sign
			arm_r_z = lerpf(26.0, -4.0, ease_out) * _attack_dir_sign
			arm_l_x = lerpf(-34.0, -6.0, ease_out)

	# Distinct Boss Skill Windup Choreography (Fast coil vs Multi summon vs Slow Ultimate overhead raise!)
	if state == AIState.WINDUP_SKILL:
		var tremor: float = sin(_breath_phase * 16.0) * 4.0 * windup_prog
		if _active_skill_pattern == "fast_strike":
			t_rot_y = lerpf(t_rot_y, -38.0, windup_prog)
			t_rot_x = lerpf(t_rot_x, -12.0, windup_prog)
			arm_r_x = lerpf(arm_r_x, -96.0, windup_prog)
			arm_r_z = lerpf(arm_r_z, -42.0, windup_prog)
			arm_l_x = lerpf(arm_l_x, 34.0, windup_prog)
		elif _active_skill_pattern == "multi_eruption":
			t_rot_x = lerpf(t_rot_x, -15.0 + tremor * 0.5, windup_prog)
			arm_r_x = lerpf(arm_r_x, -110.0 + tremor, windup_prog)
			arm_l_x = lerpf(arm_l_x, -95.0 - tremor, windup_prog)
			arm_r_z = lerpf(arm_r_z, -44.0, windup_prog)
			arm_l_z = lerpf(arm_l_z, 44.0, windup_prog)
		else:
			t_rot_x = lerpf(t_rot_x, -26.0 + tremor, windup_prog)
			arm_r_x = lerpf(arm_r_x, -142.0 + tremor, windup_prog)
			arm_l_x = lerpf(arm_l_x, -132.0 - tremor, windup_prog)
			arm_r_z = lerpf(arm_r_z, -16.0, windup_prog)
			arm_l_z = lerpf(arm_l_z, 16.0, windup_prog)
	elif _slam_impact_timer > 0.0:
		var st: float = sin((_slam_impact_timer / 0.44) * PI)
		t_rot_x += 28.0 * st
		arm_r_x = lerpf(arm_r_x, 76.0, st)
		arm_l_x = lerpf(arm_l_x, 62.0, st)

	# Boss Enrage Roar Pose
	if roar_t > 0.01:
		t_rot_x -= 22.0 * roar_t
		arm_r_x = lerpf(arm_r_x, -68.0, roar_t)
		arm_l_x = lerpf(arm_l_x, -68.0, roar_t)
		arm_r_z = lerpf(arm_r_z, -58.0, roar_t)
		arm_l_z = lerpf(arm_l_z, 58.0, roar_t)

	# Hit-Stagger Recoil Flinch
	if _recoil_timer > 0.0:
		var r_fac: float = sin((_recoil_timer / (0.15 if is_boss else 0.24)) * PI)
		t_rot_x -= (10.0 if is_boss else 18.0) * r_fac
		t_rot_z += 9.0 * r_fac * _attack_dir_sign

	if _torso_node != null:
		_torso_node.rotation_degrees = _torso_node.rotation_degrees.lerp(Vector3(t_rot_x, t_rot_y, t_rot_z), clampf(delta * 13.0, 0.0, 1.0))
		var b_scale: float = 1.0 + sin(_breath_phase) * 0.025
		_torso_node.scale = Vector3(1.0 / sqrt(b_scale), b_scale, 1.0 / sqrt(b_scale))
		_torso_node.position = _torso_base_pos + Vector3(0.0, sin(_breath_phase) * 0.025, 0.0)

	if _arm_r != null:
		_arm_r.rotation_degrees = _arm_r.rotation_degrees.lerp(Vector3(arm_r_x, arm_r_y, arm_r_z), clampf(delta * 16.0, 0.0, 1.0))
	if _arm_l != null:
		_arm_l.rotation_degrees = _arm_l.rotation_degrees.lerp(Vector3(arm_l_x, 0.0, arm_l_z), clampf(delta * 16.0, 0.0, 1.0))

	# 4. Head Looking & Roar Tilt
	if _head_pivot != null:
		var h_x: float = sin(_breath_phase * 0.85) * 4.0 - 24.0 * roar_t - 18.0 * windup_prog
		var h_y: float = sin(_breath_phase * 0.55) * 14.0 if state == AIState.IDLE_PATROL else 0.0
		if state == AIState.AGGRO_CHASE and hero_node != null:
			h_x += 6.0
		_head_pivot.rotation_degrees = _head_pivot.rotation_degrees.lerp(Vector3(h_x, h_y, 0.0), clampf(delta * 9.0, 0.0, 1.0))

	# 5. Cape / Tail Fluid S-Wave Sway
	if _tail_pivot != null:
		var sway_spd: float = 1.8 if _move_blend > 0.2 else 1.0
		_tail_pivot.rotation_degrees.y = sin(_anim_phase * 0.75 * sway_spd) * (20.0 if _quadruped_mode else 10.0)
		_tail_pivot.rotation_degrees.x = (18.0 * _move_blend) + sin(_breath_phase * 1.4) * 6.0

	# 6. Expressive Wing Flapping (asymmetric downstroke + spread on roar/windup)
	if _wing_l != null and _wing_r != null:
		var flap_rate: float = 1.85 if (state == AIState.WINDUP_SKILL or phase2_enraged) else 1.25
		var raw_s: float = sin(_breath_phase * flap_rate * 1.6)
		var asym_flap: float = (raw_s + 0.25 * sin(_breath_phase * flap_rate * 3.2)) * (20.0 if state == AIState.AGGRO_CHASE else 12.0)
		var spread: float = 30.0 * windup_prog + 34.0 * roar_t
		_wing_l.rotation_degrees.z = lerpf(_wing_l.rotation_degrees.z, asym_flap + spread, clampf(delta * 11.0, 0.0, 1.0))
		_wing_r.rotation_degrees.z = lerpf(_wing_r.rotation_degrees.z, -(asym_flap + spread), clampf(delta * 11.0, 0.0, 1.0))
		_wing_l.rotation_degrees.y = lerpf(_wing_l.rotation_degrees.y, -12.0 * windup_prog - 18.0 * roar_t, clampf(delta * 9.0, 0.0, 1.0))
		_wing_r.rotation_degrees.y = lerpf(_wing_r.rotation_degrees.y, 12.0 * windup_prog + 18.0 * roar_t, clampf(delta * 9.0, 0.0, 1.0))

	# 7. Spinning Halo / Orbiting Shards + Ground Boss Aura Ring Pulse
	if _halo_node != null:
		var halo_spd: float = 3.8 if (state == AIState.WINDUP_SKILL or phase2_enraged) else 1.25
		_halo_node.rotation.z += delta * halo_spd
	if _boss_ring != null:
		_boss_ring.rotation.y += delta * (1.8 if phase2_enraged else 0.7)
		var ring_pulse: float = 1.0 + sin(_breath_phase * 2.0) * (0.08 if phase2_enraged else 0.04)
		_boss_ring.scale = Vector3(ring_pulse, 1.0, ring_pulse)


func _exit_tree() -> void:
	_clear_telegraph()
	_clear_charge_orb()
