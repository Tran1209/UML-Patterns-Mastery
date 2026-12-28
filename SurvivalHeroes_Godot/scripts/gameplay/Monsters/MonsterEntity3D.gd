extends CharacterBody3D
class_name MonsterEntity3D

const VisualBuilderScript = preload("res://scripts/gameplay/Monsters/MonsterVisualBuilder.gd")

## Survival-RPG Monster & Region Boss Entity for 720m Map Solmourne.
## Supports: Patrol/Aggro/Leash/Respawn FSM, Pack Assist, Bush Stealth Respect,
## Ranged Projectiles, Telegraphed Ground AoE Skills, Ally Healing, Lifesteal,
## Boss Phase-2 Enrage (<40% HP), Status Effects, and zero-lag 3D Overhead HP Bar.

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
var _weapon_pivot: Node3D = null
var _halo_node: Node3D = null
var _wing_l: Node3D = null
var _wing_r: Node3D = null
var _hover_mode: bool = false
var _materials: Array[StandardMaterial3D] = []
var _orig_mat_em: Array[Dictionary] = []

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
var _swing_timer: float = 0.0
var _anim_phase: float = 0.0

# Active windup telegraph state
var _windup_timer: float = 0.0
var _windup_total: float = 0.95
var _windup_center: Vector3 = Vector3.ZERO
var _windup_radius: float = 5.0
var _telegraph_outer: MeshInstance3D = null
var _telegraph_inner: MeshInstance3D = null

# Debuffs applied by Hero
var _slow_timer: float = 0.0
var _burn_timer: float = 0.0
var _burn_dps: float = 0.0
var _burn_tick_acc: float = 0.0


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
	skill_cd_base = float(unit_cfg.get("skill_cd", 6.5))
	skill_radius = float(unit_cfg.get("skill_radius", 4.5 if not is_boss else 7.2))
	skill_windup = float(unit_cfg.get("skill_windup", 0.90))
	respawn_duration = 90.0 if is_boss else 28.0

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

	# Build stylized concept-accurate 3D rig
	var rig: Dictionary = VisualBuilderScript.build_visual(archetype, visual_scale, is_boss, theme_color)
	_visual_root = rig["root"] as Node3D
	_body_node = rig["body"] as Node3D
	_weapon_pivot = rig["weapon_pivot"] as Node3D
	_halo_node = rig["halo_node"] as Node3D
	_wing_l = rig["wing_l"] as Node3D
	_wing_r = rig["wing_r"] as Node3D
	_hover_mode = bool(rig["hover"])
	_materials = rig["materials"]
	_orig_mat_em.clear()
	for m in _materials:
		_orig_mat_em.append({
			"enabled": m.emission_enabled,
			"color": m.emission,
			"energy": m.emission_energy_multiplier,
		})
	add_child(_visual_root)

	_build_overhead_bar()
	_patrol_target = home_pos
	_anim_phase = randf() * TAU
	_skill_timer = randf_range(2.8, 5.2)


func _ready() -> void:
	global_position = home_pos
	_refresh_hp_bar()


func _build_overhead_bar() -> void:
	_hp_bar_root = Node3D.new()
	_hp_bar_root.name = "OverheadUI"
	var bar_y: float = (2.75 if is_boss else 2.25) * visual_scale + 0.45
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
	if hp_int != _last_label_hp:
		_last_label_hp = hp_int
		var tag: String = "[Bãi %d] %s" % [zone_tier, display_name]
		if phase2_enraged:
			tag = "🔥 " + tag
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
	elif kind == "burn":
		_burn_timer = maxf(_burn_timer, duration)
		_burn_dps = maxf(_burn_dps, dps)


func take_damage(amount: float, is_crit: bool = false, knockback_dir: Vector3 = Vector3.ZERO) -> void:
	if not is_alive() or state == AIState.LEASH_RETURN:
		return
	var dmg: float = maxf(1.0, amount)
	current_hp = maxf(0.0, current_hp - dmg)
	_hit_flash_timer = 0.14
	_set_hit_flash(true)

	if _camp_manager != null and _camp_manager.has_method("spawn_floating_text"):
		var txt: String = ("⚡-%d!" % int(round(dmg))) if is_crit else ("-%d" % int(round(dmg)))
		var col: Color = Color(1.0, 0.86, 0.20) if is_crit else Color(1.0, 0.96, 0.92)
		_camp_manager.call("spawn_floating_text", global_position + Vector3(0.0, 2.1 * visual_scale, 0.0), txt, col)

	if state == AIState.IDLE_PATROL:
		state = AIState.AGGRO_CHASE
		if _camp_manager != null and _camp_manager.has_method("alert_pack"):
			_camp_manager.call("alert_pack", self, 13.0)

	# Light knockback on non-boss mobs
	if not is_boss and knockback_dir.length_squared() > 0.01:
		var kb := knockback_dir.normalized() * 0.45
		global_position += Vector3(kb.x, 0.0, kb.z)

	# Boss Phase 2 Enrage at <= 40% HP
	if is_boss and not phase2_enraged and current_hp > 0.0 and current_hp <= max_hp * 0.40:
		phase2_enraged = true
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
	_set_hit_flash(false)
	velocity = Vector3.ZERO
	visible = false
	collision_layer = 0
	if _camp_manager != null and _camp_manager.has_method("on_monster_killed"):
		_camp_manager.call("on_monster_killed", self)


func _respawn() -> void:
	state = AIState.IDLE_PATROL
	phase2_enraged = false
	current_hp = max_hp
	_slow_timer = 0.0
	_burn_timer = 0.0
	_attack_timer = 0.4
	_skill_timer = randf_range(3.0, 5.5)
	global_position = home_pos
	visible = true
	collision_layer = 2
	_refresh_hp_bar()


func _set_hit_flash(on: bool) -> void:
	for idx in range(_materials.size()):
		var m: StandardMaterial3D = _materials[idx]
		if not is_instance_valid(m):
			continue
		if on:
			m.emission_enabled = true
			m.emission = Color(1.0, 0.92, 0.82)
			m.emission_energy_multiplier = 1.65
		elif idx < _orig_mat_em.size():
			var orig: Dictionary = _orig_mat_em[idx]
			m.emission_enabled = bool(orig["enabled"])
			m.emission = orig["color"] as Color
			m.emission_energy_multiplier = float(orig["energy"])


func _physics_process(delta: float) -> void:
	if state == AIState.DEAD_RESPAWN:
		_respawn_timer -= delta
		if _respawn_timer <= 0.0:
			_respawn()
		return

	if _camp_manager == null:
		return
	var hero_node: Node3D = _camp_manager.call("get_hero_node") as Node3D
	if hero_node == null:
		return

	var dist_to_hero: float = Vector2(global_position.x - hero_node.global_position.x, global_position.z - hero_node.global_position.z).length()
	# Performance Sleep when far away (>85m)
	if dist_to_hero > 85.0 and state == AIState.IDLE_PATROL:
		return

	# Tick timers & status DoTs
	if _attack_timer > 0.0:
		_attack_timer = maxf(0.0, _attack_timer - delta)
	if _skill_timer > 0.0:
		_skill_timer = maxf(0.0, _skill_timer - delta)
	if _slow_timer > 0.0:
		_slow_timer = maxf(0.0, _slow_timer - delta)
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

	# Animate procedural rig smoothly
	_animate_rig(delta)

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
				_refresh_hp_bar()
				state = AIState.IDLE_PATROL
				velocity = Vector3.ZERO
			else:
				_move_toward_xz(home_pos, move_speed * 1.45, delta)

		AIState.WINDUP_SKILL:
			velocity = Vector3.ZERO
			_windup_timer -= delta
			var prog: float = clampf(1.0 - (_windup_timer / maxf(0.05, _windup_total)), 0.0, 1.0)
			if _telegraph_inner != null:
				_telegraph_inner.scale = Vector3(prog, 1.0, prog)
			if _windup_timer <= 0.0:
				_execute_telegraphed_skill()
				_clear_telegraph()
				state = AIState.AGGRO_CHASE

		AIState.AGGRO_CHASE:
			if not hero_alive or dist_home > leash_range or (hero_stealthed and not can_see_hero and dist_to_hero > 6.5):
				_clear_telegraph()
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

			# Boss & Strong-Mob Telegraphed AoE Skill
			var can_cast_aoe: bool = is_boss or (archetype in ["furnace_brute", "mine_molten_miner", "tribal_golem", "crimson_templar", "crypt_wraith"])
			if can_cast_aoe and _skill_timer <= 0.0 and dist_to_hero <= (skill_radius + 4.5):
				_begin_telegraphed_skill(hero_node.global_position)
				return

			var spd_mult: float = (0.55 if _slow_timer > 0.0 else 1.0) * (1.22 if phase2_enraged else 1.0)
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
		_patrol_timer = randf_range(2.2, 4.8)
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
	velocity = dir * spd
	move_and_slide()
	global_position.y = home_pos.y
	_face_toward(target, delta)


func _face_toward(target: Vector3, delta: float) -> void:
	var dx: float = target.x - global_position.x
	var dz: float = target.z - global_position.z
	if dx * dx + dz * dz > 0.001 and _visual_root != null:
		var yaw: float = atan2(dx, dz)
		_visual_root.rotation.y = lerp_angle(_visual_root.rotation.y, yaw, clampf(delta * 10.0, 0.0, 1.0))


func _perform_basic_attack(hero_pos: Vector3) -> void:
	var cd_mult: float = 0.78 if phase2_enraged else 1.0
	_attack_timer = attack_cd * cd_mult
	_swing_timer = 0.28
	var dmg: float = attack_damage * (1.15 if phase2_enraged else 1.0)

	if is_ranged or is_ranged_boss:
		var origin: Vector3 = global_position + Vector3(0.0, 1.35 * visual_scale, 0.0)
		var dir: Vector3 = Vector3(hero_pos.x - global_position.x, 0.0, hero_pos.z - global_position.z).normalized()
		var speed: float = 15.5 if is_boss else 12.5
		if _camp_manager.has_method("spawn_enemy_projectile"):
			_camp_manager.call("spawn_enemy_projectile", origin, dir, speed, attack_range + 4.5, dmg, proj_color, status_effect, self)
	else:
		if _camp_manager.has_method("damage_hero"):
			var dealt: float = float(_camp_manager.call("damage_hero", dmg, status_effect, display_name))
			if dealt > 0.0 and lifesteal_ratio > 0.0:
				heal_amount(dealt * lifesteal_ratio)


func _begin_telegraphed_skill(hero_pos: Vector3) -> void:
	state = AIState.WINDUP_SKILL
	var cd_mult: float = 0.70 if phase2_enraged else 1.0
	_skill_timer = skill_cd_base * cd_mult
	_windup_total = skill_windup * (0.85 if phase2_enraged else 1.0)
	_windup_timer = _windup_total
	_windup_radius = skill_radius * (1.18 if phase2_enraged else 1.0)
	_windup_center = Vector3(hero_pos.x, home_pos.y + 0.09, hero_pos.z) if (is_ranged_boss or is_ranged) else Vector3(global_position.x, home_pos.y + 0.09, global_position.z)

	# Build expanding 3D Ground Warning Telegraph (Outer ring + growing Inner fill)
	_clear_telegraph()
	var tele_col: Color = Color(1.0, 0.16, 0.14) if is_boss else Color(1.0, 0.52, 0.12)

	_telegraph_outer = MeshInstance3D.new()
	var om := CylinderMesh.new()
	om.top_radius = _windup_radius
	om.bottom_radius = _windup_radius
	om.height = 0.04
	om.radial_segments = 28
	_telegraph_outer.mesh = om
	var omat := StandardMaterial3D.new()
	omat.albedo_color = Color(tele_col.r, tele_col.g, tele_col.b, 0.24)
	omat.emission_enabled = true
	omat.emission = tele_col
	omat.emission_energy_multiplier = 1.4
	omat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	omat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_telegraph_outer.material_override = omat
	_telegraph_outer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_parent().add_child(_telegraph_outer)
	_telegraph_outer.global_position = _windup_center

	_telegraph_inner = MeshInstance3D.new()
	var im := CylinderMesh.new()
	im.top_radius = _windup_radius
	im.bottom_radius = _windup_radius
	im.height = 0.06
	im.radial_segments = 28
	_telegraph_inner.mesh = im
	var imat := StandardMaterial3D.new()
	imat.albedo_color = Color(tele_col.r, tele_col.g, tele_col.b, 0.45)
	imat.emission_enabled = true
	imat.emission = tele_col
	imat.emission_energy_multiplier = 2.2
	imat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	imat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_telegraph_inner.material_override = imat
	_telegraph_inner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_telegraph_inner.scale = Vector3(0.05, 1.0, 0.05)
	get_parent().add_child(_telegraph_inner)
	_telegraph_inner.global_position = _windup_center + Vector3(0.0, 0.02, 0.0)


func _execute_telegraphed_skill() -> void:
	_swing_timer = 0.35
	var mult: float = (1.65 if is_boss else 1.35) * (1.20 if phase2_enraged else 1.0)
	var skill_dmg: float = attack_damage * mult
	if _camp_manager != null and _camp_manager.has_method("spawn_aoe_burst"):
		_camp_manager.call("spawn_aoe_burst", _windup_center, _windup_radius, theme_color)
	var hero_node: Node3D = _camp_manager.call("get_hero_node") as Node3D
	if hero_node != null:
		var d: float = Vector2(hero_node.global_position.x - _windup_center.x, hero_node.global_position.z - _windup_center.z).length()
		if d <= _windup_radius + 0.55:
			var dealt: float = float(_camp_manager.call("damage_hero", skill_dmg, status_effect, display_name))
			if dealt > 0.0 and lifesteal_ratio > 0.0:
				heal_amount(dealt * lifesteal_ratio)


func _clear_telegraph() -> void:
	if _telegraph_outer != null and is_instance_valid(_telegraph_outer):
		_telegraph_outer.queue_free()
	_telegraph_outer = null
	if _telegraph_inner != null and is_instance_valid(_telegraph_inner):
		_telegraph_inner.queue_free()
	_telegraph_inner = null


func _animate_rig(delta: float) -> void:
	if _body_node == null:
		return
	var moving: bool = velocity.length_squared() > 0.25
	_anim_phase += delta * (9.5 if moving else 3.2)
	if _hover_mode:
		_body_node.position.y = 0.28 + sin(_anim_phase) * 0.16
	elif moving:
		_body_node.position.y = absf(sin(_anim_phase)) * 0.14
	else:
		_body_node.position.y = lerpf(_body_node.position.y, 0.0, clampf(delta * 8.0, 0.0, 1.0))

	if _halo_node != null:
		_halo_node.rotation.z += delta * (2.4 if phase2_enraged else 1.1)
	if _wing_l != null and _wing_r != null:
		var flap: float = sin(_anim_phase * 1.4) * 14.0
		_wing_l.rotation_degrees.z = flap
		_wing_r.rotation_degrees.z = -flap
	if _weapon_pivot != null:
		if _swing_timer > 0.0:
			_swing_timer = maxf(0.0, _swing_timer - delta)
			_weapon_pivot.rotation_degrees.x = sin((_swing_timer / 0.28) * PI) * 65.0
		else:
			_weapon_pivot.rotation_degrees.x = lerpf(_weapon_pivot.rotation_degrees.x, 0.0, clampf(delta * 12.0, 0.0, 1.0))


func _exit_tree() -> void:
	_clear_telegraph()
