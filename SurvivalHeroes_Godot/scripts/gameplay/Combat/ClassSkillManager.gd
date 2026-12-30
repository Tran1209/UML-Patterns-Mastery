extends Node
class_name ClassSkillManager

const SkillDataScript = preload("res://scripts/gameplay/Combat/SkillData.gd")
const StatusEffectScript = preload("res://scripts/gameplay/Combat/StatusEffect.gd")
const CombatCompScript = preload("res://scripts/gameplay/Combat/CombatComponent.gd")
const StatSystemScript = preload("res://scripts/gameplay/Stats/CharacterStatSystem.gd")

## ============================================================================
## QUẢN LÝ CHUYỂN CHỨC (LV.20), THỨC TỈNH ULTIMATE (LV.50) & BỘ 4+1 KỸ NĂNG
## ============================================================================
## - Lv.1–19 : Bộ 3 kỹ năng Tân Thủ (Q, E, R) + 1 Nội tại (T khóa tới Lv.50).
## - Lv.20   : Mở bảng chọn 1 trong 4 nhánh (Đấu Sĩ / Pháp Sư / Sát Thủ / Hộ Vệ),
##             tự động nạp các file `SkillData.tres` và kích hoạt Nội tại nhánh.
## - Lv.50   : Mở khóa Kỹ năng Tối thượng Ultimate phím [T] kèm cảnh báo & hiệu ứng lớn.

signal class_changed(new_branch: int, branch_name: String, active_skills: Array, passive_skill: SkillDataScript)
signal skills_updated(active_skills: Array, passive_skill: SkillDataScript)
signal skill_cast_succeeded(slot_idx: int, skill: SkillDataScript, hits: int)
signal skill_cast_failed(slot_idx: int, reason: String)
signal cooldowns_updated(cooldowns: Array, max_cooldowns: Array)
signal milestone_alert_triggered(milestone_level: int, title: String, message: String)
signal vfx_requested(vfx_type: String, payload: Dictionary)

const LEVEL_CLASS_ADVANCE: int = 20
const LEVEL_ULTIMATE_AWAKEN: int = 50
const SKILLS_DIR: String = "res://assets/data/skills/"

const BRANCH_SKILL_PATHS: Dictionary = {
	SkillDataScript.JobBranch.NOVICE: [
		"novice_q_power_slash.tres",
		"novice_e_arcane_bolt.tres",
		"novice_r_battle_cry.tres",
		"novice_t_locked_awakening.tres",
		"novice_p_adventurer_spirit.tres",
	],
	SkillDataScript.JobBranch.WARRIOR: [
		"warrior_q_whirlwind.tres",
		"warrior_e_charge_bash.tres",
		"warrior_r_battle_will.tres",
		"warrior_t_earthshatter_ult.tres",
		"warrior_p_bloodlust.tres",
	],
	SkillDataScript.JobBranch.MAGE: [
		"mage_q_rune_fireball.tres",
		"mage_e_lightning_storm.tres",
		"mage_r_arcane_shield.tres",
		"mage_t_cataclysm_meteor_ult.tres",
		"mage_p_arcane_mastery.tres",
	],
	SkillDataScript.JobBranch.ASSASSIN: [
		"assassin_q_shadow_strike.tres",
		"assassin_e_piercing_stab.tres",
		"assassin_r_crimson_fan.tres",
		"assassin_t_phantom_dance_ult.tres",
		"assassin_p_lethal_edge.tres",
	],
	SkillDataScript.JobBranch.GUARDIAN: [
		"guardian_q_seismic_shield.tres",
		"guardian_e_taunt_roar.tres",
		"guardian_r_iron_retribution.tres",
		"guardian_t_aegis_bastion_ult.tres",
		"guardian_p_thorns_aegis.tres",
	],
}

var current_branch: int = SkillDataScript.JobBranch.NOVICE
var active_skills: Array[SkillDataScript] = [null, null, null, null] # Q, E, R, T
var passive_skill: SkillDataScript = null
var cooldowns: Array[float] = [0.0, 0.0, 0.0, 0.0]
var max_cooldowns: Array[float] = [1.0, 1.0, 1.0, 1.0]

var stat_system: StatSystemScript = null
var combat_comp: CombatCompScript = null
var hero_body: CharacterBody3D = null
var camp_manager: Node = null

var _notified_lv20: bool = false
var _notified_lv50: bool = false

## Lưu delta nội tại đã cộng vào StatSystem & CombatComponent để đổi nhánh sạch sẽ 100%
var _applied_passive_field: String = ""
var _applied_passive_pct: float = 0.0
var _applied_passive_crit: float = 0.0
var _applied_passive_lifesteal: float = 0.0
var _applied_passive_reflect: float = 0.0


func initialize(p_hero: CharacterBody3D, p_stat_system: StatSystemScript, p_combat: CombatCompScript, p_camp_mgr: Node = null) -> void:
	hero_body = p_hero
	stat_system = p_stat_system
	combat_comp = p_combat
	camp_manager = p_camp_mgr

	if stat_system != null and not stat_system.level_changed.is_connected(_on_hero_level_changed):
		stat_system.level_changed.connect(_on_hero_level_changed)

	_equip_branch_skills(SkillDataScript.JobBranch.NOVICE)
	if stat_system != null:
		_check_level_milestones(int(stat_system.level))


func set_camp_manager(p_camp_mgr: Node) -> void:
	camp_manager = p_camp_mgr


func get_hero_level() -> int:
	return int(stat_system.level) if stat_system != null else 1


func can_choose_job_class() -> bool:
	return get_hero_level() >= LEVEL_CLASS_ADVANCE and current_branch == SkillDataScript.JobBranch.NOVICE


func is_ultimate_unlocked() -> bool:
	return get_hero_level() >= LEVEL_ULTIMATE_AWAKEN and current_branch != SkillDataScript.JobBranch.NOVICE


func get_branch_preview_skills(branch: int) -> Array[SkillDataScript]:
	var list: Array[SkillDataScript] = []
	var files: Array = BRANCH_SKILL_PATHS.get(branch, [])
	for fname in files:
		var path: String = SKILLS_DIR + str(fname)
		if ResourceLoader.exists(path):
			var res := ResourceLoader.load(path) as SkillDataScript
			if res != null:
				list.append(res)
	return list


## Phục hồi nhánh nghề từ file Save mà không bắn thông báo chúc mừng trùng lặp
func restore_job_branch_silent(branch: int) -> void:
	var lv: int = get_hero_level()
	var valid_branch: int = branch if lv >= LEVEL_CLASS_ADVANCE else SkillDataScript.JobBranch.NOVICE
	valid_branch = clampi(valid_branch, SkillDataScript.JobBranch.NOVICE, SkillDataScript.JobBranch.GUARDIAN)
	_notified_lv20 = (lv >= LEVEL_CLASS_ADVANCE)
	_notified_lv50 = (lv >= LEVEL_ULTIMATE_AWAKEN)
	_equip_branch_skills(valid_branch)
	class_changed.emit(valid_branch, SkillDataScript.get_branch_display_name(valid_branch), active_skills, passive_skill)


## Chọn 1 trong 4 nhánh nghề khi đạt Level 20 (hoặc cho phép đổi nhánh khi test)
func select_job_branch(branch: int, bypass_level_check: bool = false) -> bool:
	if branch == SkillDataScript.JobBranch.NOVICE:
		return false
	if not bypass_level_check and get_hero_level() < LEVEL_CLASS_ADVANCE:
		skill_cast_failed.emit(-1, "Cần đạt Cấp %d để Chuyển Chức!" % LEVEL_CLASS_ADVANCE)
		return false

	_equip_branch_skills(branch)
	var bname: String = SkillDataScript.get_branch_display_name(branch)
	class_changed.emit(branch, bname, active_skills, passive_skill)
	milestone_alert_triggered.emit(
		LEVEL_CLASS_ADVANCE,
		"⚔️ CHUYỂN CHỨC THÀNH CÔNG: %s!" % bname.to_upper(),
		"Đã mở khóa bộ kỹ năng Q / E / R cùng Nội tại chuyên biệt!"
	)
	if get_hero_level() >= LEVEL_ULTIMATE_AWAKEN:
		_emit_ultimate_unlocked_alert()
	return true


func _equip_branch_skills(branch: int) -> void:
	_clear_applied_passive()
	current_branch = branch
	active_skills = [null, null, null, null]
	passive_skill = null
	cooldowns = [0.0, 0.0, 0.0, 0.0]

	var files: Array = BRANCH_SKILL_PATHS.get(branch, [])
	for i in range(files.size()):
		var path: String = SKILLS_DIR + str(files[i])
		var sk: SkillDataScript = null
		if ResourceLoader.exists(path):
			sk = ResourceLoader.load(path) as SkillDataScript
		if sk == null:
			continue
		if sk.is_passive or sk.slot_index == 4:
			passive_skill = sk
		elif sk.slot_index >= 0 and sk.slot_index < 4:
			active_skills[sk.slot_index] = sk
			max_cooldowns[sk.slot_index] = maxf(0.5, sk.cooldown)

	_apply_passive_bonuses()
	skills_updated.emit(active_skills, passive_skill)
	cooldowns_updated.emit(cooldowns, max_cooldowns)


func _apply_passive_bonuses() -> void:
	if passive_skill == null:
		return
	if combat_comp != null:
		_applied_passive_crit = passive_skill.passive_crit_bonus
		_applied_passive_lifesteal = passive_skill.passive_lifesteal_bonus
		_applied_passive_reflect = passive_skill.passive_reflect_bonus
		combat_comp.bonus_crit_chance += _applied_passive_crit
		combat_comp.lifesteal_ratio += _applied_passive_lifesteal
		combat_comp.passive_reflect_ratio += _applied_passive_reflect

	if stat_system != null and not passive_skill.passive_stat_field.is_empty() and absf(passive_skill.passive_stat_pct_bonus) > 0.0001:
		_applied_passive_field = passive_skill.passive_stat_field
		_applied_passive_pct = passive_skill.passive_stat_pct_bonus
		stat_system.bonus_layer.add_percent(_applied_passive_field, _applied_passive_pct)
		stat_system.recalculate_stats(true)


func _clear_applied_passive() -> void:
	if combat_comp != null:
		combat_comp.bonus_crit_chance = maxf(0.0, combat_comp.bonus_crit_chance - _applied_passive_crit)
		combat_comp.lifesteal_ratio = maxf(0.0, combat_comp.lifesteal_ratio - _applied_passive_lifesteal)
		combat_comp.passive_reflect_ratio = maxf(0.0, combat_comp.passive_reflect_ratio - _applied_passive_reflect)
	_applied_passive_crit = 0.0
	_applied_passive_lifesteal = 0.0
	_applied_passive_reflect = 0.0

	if stat_system != null and not _applied_passive_field.is_empty():
		stat_system.bonus_layer.add_percent(_applied_passive_field, -_applied_passive_pct)
		stat_system.recalculate_stats(false)
	_applied_passive_field = ""
	_applied_passive_pct = 0.0


func _on_hero_level_changed(_old_lv: int, new_lv: int, _avail_pts: int) -> void:
	_check_level_milestones(new_lv)
	skills_updated.emit(active_skills, passive_skill)


func _check_level_milestones(lv: int) -> void:
	if lv >= LEVEL_CLASS_ADVANCE and not _notified_lv20 and current_branch == SkillDataScript.JobBranch.NOVICE:
		_notified_lv20 = true
		milestone_alert_triggered.emit(
			LEVEL_CLASS_ADVANCE,
			"🌟 ĐẠT CẤP 20 — MỞ KHÓA CHUYỂN CHỨC!",
			"Bấm [U] (hoặc nút Chuyển Chức trên màn hình) để chọn 1 trong 4 nhánh nghề!"
		)
	if lv >= LEVEL_ULTIMATE_AWAKEN and not _notified_lv50:
		_notified_lv50 = true
		_emit_ultimate_unlocked_alert()


func _emit_ultimate_unlocked_alert() -> void:
	var ult: SkillDataScript = active_skills[3]
	var uname: String = ult.skill_name if ult != null else "Kỹ Năng Tối Thượng [T]"
	if current_branch == SkillDataScript.JobBranch.NOVICE:
		milestone_alert_triggered.emit(
			LEVEL_ULTIMATE_AWAKEN,
			"🔥 ĐẠT CẤP 50 — SẴN SÀNG THỨC TỈNH ULTIMATE [T]!",
			"Hãy chọn nhánh nghề [U] trước để giải phóng Tuyệt Kỹ Tối Thượng [T]!"
		)
	else:
		milestone_alert_triggered.emit(
			LEVEL_ULTIMATE_AWAKEN,
			"⚡ THỨC TỈNH CẤP 50 — MỞ KHÓA TUYỆT KỸ [T]: %s!" % uname.to_upper(),
			"Bạn đã có thể kích hoạt Kỹ năng Tối thượng bằng phím [T]!"
		)


# ============================================================================
# TÍNH TOÁN SÁT THƯƠNG THEO CHỈ SỐ & THỰC THI KỸ NĂNG (Q / E / R / T)
# ============================================================================

func is_slot_unlocked(slot_idx: int) -> bool:
	if slot_idx < 0 or slot_idx >= 4:
		return false
	var sk: SkillDataScript = active_skills[slot_idx]
	if sk == null:
		return false
	if slot_idx == 3 and current_branch == SkillDataScript.JobBranch.NOVICE:
		return false
	return get_hero_level() >= sk.unlock_level


func has_enough_mana(slot_idx: int) -> bool:
	if slot_idx < 0 or slot_idx >= 4 or active_skills[slot_idx] == null:
		return false
	if combat_comp != null and combat_comp.god_mode:
		return true
	if stat_system == null:
		return true
	return float(stat_system.current_mp) >= active_skills[slot_idx].mana_cost


func evaluate_skill_raw_damage(skill: SkillDataScript) -> float:
	if skill == null or stat_system == null:
		return 20.0
	var fs = stat_system.final_stats
	var stat_val: float = float(fs.physical_damage)
	match skill.scaling_stat:
		SkillDataScript.ScalingStat.STR:
			stat_val = float(fs.physical_damage)
		SkillDataScript.ScalingStat.INT:
			stat_val = float(fs.magic_damage)
		SkillDataScript.ScalingStat.HP:
			stat_val = float(fs.max_hp)
		SkillDataScript.ScalingStat.DEF:
			stat_val = float(fs.armor)
	var god_mult: float = 10.0 if (combat_comp != null and combat_comp.god_mode) else 1.0
	return maxf(0.0, stat_val * skill.multiplier * god_mult)


func _evaluate_shield_amount(skill: SkillDataScript) -> float:
	if skill == null or stat_system == null or skill.self_shield_stat_ratio <= 0.0:
		return 0.0
	var fs = stat_system.final_stats
	match skill.scaling_stat:
		SkillDataScript.ScalingStat.INT:
			return float(fs.magic_damage) * skill.self_shield_stat_ratio + float(fs.max_mana) * 0.15
		SkillDataScript.ScalingStat.HP:
			return float(fs.max_hp) * skill.self_shield_stat_ratio
		SkillDataScript.ScalingStat.DEF:
			return float(fs.armor) * skill.self_shield_stat_ratio + float(fs.max_hp) * 0.12
		_:
			return float(fs.max_hp) * skill.self_shield_stat_ratio


func try_cast_skill(slot_idx: int, aim_dir: Vector3, aim_point: Vector3, cdr_mult: float = 1.0) -> Dictionary:
	if slot_idx < 0 or slot_idx >= 4:
		return {"ok": false, "reason": "Ô kỹ năng không hợp lệ"}
	var skill: SkillDataScript = active_skills[slot_idx]
	if skill == null:
		return {"ok": false, "reason": "Chưa có kỹ năng ở ô này"}
	if combat_comp != null and (not combat_comp.is_alive() or combat_comp.is_stunned()):
		skill_cast_failed.emit(slot_idx, "💫 Đang bị Choáng, không thể tung chiêu!")
		return {"ok": false, "reason": "stunned"}
	if not is_slot_unlocked(slot_idx):
		var msg: String = "🔒 Cần Chuyển Chức (Lv.20) & đạt Lv.%d để mở khóa [%s]!" % [skill.unlock_level, SkillDataScript.get_slot_hotkey(slot_idx)]
		skill_cast_failed.emit(slot_idx, msg)
		return {"ok": false, "reason": "locked"}
	if cooldowns[slot_idx] > 0.01:
		return {"ok": false, "reason": "cooldown"}
	if not has_enough_mana(slot_idx):
		var mp_msg: String = "💧 Không đủ Mana! Cần %d MP cho %s." % [int(ceil(skill.mana_cost)), skill.skill_name]
		skill_cast_failed.emit(slot_idx, mp_msg)
		return {"ok": false, "reason": "mana"}

	# Trừ Mana & bắt đầu đếm ngược Cooldown
	if stat_system != null and (combat_comp == null or not combat_comp.god_mode):
		stat_system.current_mp = maxf(0.0, float(stat_system.current_mp) - skill.mana_cost)

	var eff_cd: float = maxf(0.5, skill.cooldown * cdr_mult)
	cooldowns[slot_idx] = eff_cd
	max_cooldowns[slot_idx] = eff_cd
	cooldowns_updated.emit(cooldowns, max_cooldowns)

	var hits: int = _execute_skill_effect(slot_idx, skill, aim_dir, aim_point)
	skill_cast_succeeded.emit(slot_idx, skill, hits)
	return {"ok": true, "skill": skill, "hits": hits}


func _execute_skill_effect(slot_idx: int, skill: SkillDataScript, aim_dir: Vector3, aim_point: Vector3) -> int:
	var hero_pos: Vector3 = hero_body.global_position if hero_body != null else Vector3.ZERO
	var flat_dir: Vector3 = Vector3(aim_dir.x, 0.0, aim_dir.z)
	if flat_dir.length_squared() < 0.001:
		flat_dir = Vector3(0.0, 0.0, -1.0)
	else:
		flat_dir = flat_dir.normalized()

	var raw_dmg: float = evaluate_skill_raw_damage(skill)
	var dtype: int = CombatCompScript.DamageType.MAGIC if skill.damage_type == SkillDataScript.DamageType.MAGIC else CombatCompScript.DamageType.PHYSICAL

	# 1. Tự áp dụng các buff/shield/lifesteal/reflect/heal/iframe cho bản thân nếu kỹ năng có
	if combat_comp != null:
		if skill.grant_iframe_sec > 0.0:
			combat_comp.grant_iframes(skill.grant_iframe_sec)
		if skill.self_lifesteal_bonus > 0.0 and skill.self_lifesteal_duration > 0.0:
			combat_comp.apply_temp_lifesteal(skill.self_lifesteal_bonus, skill.self_lifesteal_duration)
		if skill.self_reflect_bonus > 0.0 and skill.self_reflect_duration > 0.0:
			combat_comp.apply_temp_reflect(skill.self_reflect_bonus, skill.self_reflect_duration)
		if skill.self_armor_pct_bonus > 0.0 and skill.self_armor_duration > 0.0:
			combat_comp.status_manager.apply_temp_armor_buff(skill.self_armor_pct_bonus, skill.self_armor_duration)
		if skill.self_shield_stat_ratio > 0.0:
			var sh_val: float = _evaluate_shield_amount(skill)
			combat_comp.apply_status_effect(StatusEffectScript.create_shield(sh_val, skill.self_shield_duration), combat_comp)
		if skill.self_heal_max_hp_ratio > 0.0:
			combat_comp.receive_heal(combat_comp.get_max_hp() * skill.self_heal_max_hp_ratio, true)

	# 2. Nếu là kỹ năng lướt/xung kích (Xung Kích của Đấu Sĩ) -> lưu đúng vị trí xuất phát trước khi lướt!
	var line_start_pos: Vector3 = hero_pos
	if skill.dash_distance_m > 0.1 and hero_body != null and skill.hitbox_shape == SkillDataScript.HitboxShape.LINE:
		var steps: int = 8
		var step_dist: float = skill.dash_distance_m / float(steps)
		var phy_dt: float = maxf(0.008, hero_body.get_physics_process_delta_time())
		for _s in range(steps):
			hero_body.velocity = flat_dir * (step_dist / phy_dt)
			hero_body.move_and_slide()
		hero_body.velocity = Vector3.ZERO
		hero_body.global_position.x = clampf(hero_body.global_position.x, -345.0, 345.0)
		hero_body.global_position.z = clampf(hero_body.global_position.z, -345.0, 345.0)
		hero_pos = hero_body.global_position

	var enemies: Array = _collect_alive_enemies()
	var hits: int = 0
	var primary_fx: StatusEffectScript = _scale_status_effect(skill.applied_status_effect, raw_dmg)
	var secondary_fx: StatusEffectScript = _scale_status_effect(skill.secondary_status_effect, raw_dmg)

	match skill.hitbox_shape:
		SkillDataScript.HitboxShape.SHADOW_STEP:
			# Ám Ảnh Kích (Sát Thủ): Dịch chuyển an toàn qua vật cản ra đúng sau lưng mục tiêu (kiểm tra Jolt không kẹt tường!)
			var depart_pos: Vector3 = hero_pos
			var target_mob: Node3D = _find_best_target_near(aim_point, hero_pos, skill.range_m, enemies)
			if target_mob != null:
				var mob_fwd := Vector3(sin(target_mob.rotation.y), 0.0, cos(target_mob.rotation.y))
				if target_mob.get("_visual_root") != null:
					var vr: Node3D = target_mob.get("_visual_root") as Node3D
					mob_fwd = Vector3(sin(vr.rotation.y), 0.0, cos(vr.rotation.y))
				if mob_fwd.length_squared() < 0.01:
					mob_fwd = flat_dir
				else:
					mob_fwd = mob_fwd.normalized()
				if hero_body != null:
					var land_pos: Vector3 = _find_safe_shadow_step_spot(target_mob.global_position, mob_fwd, hero_pos)
					hero_body.global_position = land_pos
					hero_body.velocity = Vector3.ZERO
					hero_pos = hero_body.global_position
				var dir_to_mob := Vector3(target_mob.global_position.x - hero_pos.x, 0.0, target_mob.global_position.z - hero_pos.z)
				if dir_to_mob.length_squared() > 0.01:
					flat_dir = dir_to_mob.normalized()
				if hero_body != null and hero_body.get_node_or_null("HeroVisuals") is Node3D:
					(hero_body.get_node_or_null("HeroVisuals") as Node3D).rotation.y = atan2(flat_dir.x, flat_dir.z)
				hits += _hit_enemy_node(target_mob, raw_dmg, dtype, skill.bonus_crit_chance, flat_dir * skill.knockback_force, primary_fx, secondary_fx)
				vfx_requested.emit("shadow_step", {"from_pos": depart_pos, "pos": target_mob.global_position, "color": skill.accent_color, "radius": 2.4})
			else:
				if hero_body != null:
					var phy_dt2: float = maxf(0.008, hero_body.get_physics_process_delta_time())
					for _sb in range(6):
						hero_body.velocity = flat_dir * ((5.0 / 6.0) / phy_dt2)
						hero_body.move_and_slide()
					hero_body.velocity = Vector3.ZERO
					hero_body.global_position.x = clampf(hero_body.global_position.x, -345.0, 345.0)
					hero_body.global_position.z = clampf(hero_body.global_position.z, -345.0, 345.0)
				vfx_requested.emit("shadow_step", {"from_pos": depart_pos, "pos": hero_body.global_position if hero_body != null else hero_pos, "color": skill.accent_color, "radius": 2.0})

		SkillDataScript.HitboxShape.PROJECTILE:
			vfx_requested.emit("projectile", {
				"origin": hero_pos + Vector3(0.0, 1.18, 0.0),
				"dir": flat_dir,
				"speed": 24.0,
				"max_dist": maxf(14.0, skill.range_m),
				"damage": raw_dmg,
				"damage_type": dtype,
				"color": skill.accent_color,
				"explode_radius": skill.radius_m,
				"primary_fx": primary_fx,
				"secondary_fx": secondary_fx,
				"bonus_crit": skill.bonus_crit_chance,
				"combat_comp": combat_comp,
			})
			hits = 1 # Đã phóng thành công

		SkillDataScript.HitboxShape.CONE:
			var cos_half: float = cos(deg_to_rad(skill.cone_angle_deg * 0.5))
			for m in enemies:
				var to_m := Vector3(m.global_position.x - hero_pos.x, 0.0, m.global_position.z - hero_pos.z)
				var dist: float = to_m.length()
				var pad: float = 1.6 if bool(m.get("is_boss")) else 0.75
				if dist <= skill.range_m + pad:
					var ok_angle: bool = dist <= 1.35 or to_m.normalized().dot(flat_dir) >= cos_half
					if ok_angle:
						var kb: Vector3 = to_m.normalized() * skill.knockback_force if dist > 0.05 else flat_dir * skill.knockback_force
						hits += _hit_enemy_node(m, raw_dmg, dtype, skill.bonus_crit_chance, kb, primary_fx, secondary_fx)
			vfx_requested.emit("cone", {"pos": hero_pos, "dir": flat_dir, "range": skill.range_m, "color": skill.accent_color})

		SkillDataScript.HitboxShape.LINE:
			var origin_p: Vector3 = line_start_pos
			var dash_actual: float = Vector2(hero_pos.x - line_start_pos.x, hero_pos.z - line_start_pos.z).length()
			var total_len: float = maxf(skill.range_m, dash_actual + 2.2) if skill.dash_distance_m > 0.1 else skill.range_m
			for m in enemies:
				var rel := Vector3(m.global_position.x - origin_p.x, 0.0, m.global_position.z - origin_p.z)
				var proj: float = rel.dot(flat_dir)
				var pad: float = 1.6 if bool(m.get("is_boss")) else 0.8
				if proj >= -1.0 and proj <= total_len + pad:
					var perp_vec: Vector3 = rel - flat_dir * proj
					if perp_vec.length() <= skill.line_width_m + pad:
						hits += _hit_enemy_node(m, raw_dmg, dtype, skill.bonus_crit_chance, flat_dir * skill.knockback_force, primary_fx, secondary_fx)
			vfx_requested.emit("line", {"pos": hero_pos, "dir": flat_dir, "radius": skill.line_width_m, "color": skill.accent_color})

		SkillDataScript.HitboxShape.SPHERE, SkillDataScript.HitboxShape.SELF_BUFF:
			# Xác định tâm nổ: tại mục tiêu con trỏ (nếu tầm xa như Bão Sét / Thiên Thạch) hoặc quanh Hero
			var center_pt: Vector3 = hero_pos
			if skill.hitbox_shape == SkillDataScript.HitboxShape.SPHERE and skill.range_m > 1.5:
				var off := Vector3(aim_point.x - hero_pos.x, 0.0, aim_point.z - hero_pos.z)
				if off.length() > skill.range_m:
					center_pt = hero_pos + off.normalized() * skill.range_m
				else:
					center_pt = Vector3(aim_point.x, hero_pos.y, aim_point.z)

			if skill.id == "mage_t_cataclysm_meteor_ult":
				vfx_requested.emit("ultimate_meteor", {
					"center": center_pt,
					"radius": skill.radius_m,
					"damage": raw_dmg,
					"damage_type": dtype,
					"color": skill.accent_color,
					"primary_fx": primary_fx,
					"secondary_fx": secondary_fx,
					"bonus_crit": skill.bonus_crit_chance,
					"combat_comp": combat_comp,
				})
				hits = 1
			else:
				for m in enemies:
					var to_m := Vector3(m.global_position.x - center_pt.x, 0.0, m.global_position.z - center_pt.z)
					var dist: float = to_m.length()
					var pad: float = 1.65 if bool(m.get("is_boss")) else 0.80
					if dist <= skill.radius_m + pad:
						if skill.taunt_enemies and m.has_method("alert_to_hero"):
							m.call("alert_to_hero")
						if raw_dmg > 0.01:
							var kb: Vector3 = to_m.normalized() * skill.knockback_force if dist > 0.05 else flat_dir * skill.knockback_force
							hits += _hit_enemy_node(m, raw_dmg, dtype, skill.bonus_crit_chance, kb, primary_fx, secondary_fx)
						else:
							var ec: CombatCompScript = _get_enemy_combat(m)
							if ec != null:
								if primary_fx != null: ec.apply_status_effect(primary_fx, combat_comp)
								if secondary_fx != null: ec.apply_status_effect(secondary_fx, combat_comp)
							hits += 1
				var fx_tag: String = "ultimate_aoe" if slot_idx == 3 else ("self_buff" if skill.hitbox_shape == SkillDataScript.HitboxShape.SELF_BUFF else "sphere")
				vfx_requested.emit(fx_tag, {"center": center_pt, "radius": maxf(2.6, skill.radius_m), "color": skill.accent_color, "skill_id": skill.id})

	return hits


func _scale_status_effect(template: StatusEffectScript, skill_raw_dmg: float) -> StatusEffectScript:
	if template == null:
		return null
	if template.effect_type == StatusEffectScript.EffectType.BURN:
		var scaled_dps: float = maxf(template.magnitude, skill_raw_dmg * 0.22)
		return template.duplicate_effect(scaled_dps, template.duration)
	return template.duplicate_effect()


func _collect_alive_enemies() -> Array:
	var out: Array = []
	if camp_manager != null and camp_manager.get("all_monsters") is Array:
		for m in (camp_manager.get("all_monsters") as Array):
			if is_instance_valid(m) and bool(m.call("is_alive")):
				out.append(m)
	return out


func _find_safe_shadow_step_spot(mob_pos: Vector3, mob_fwd: Vector3, fallback_pos: Vector3) -> Vector3:
	if hero_body == null or hero_body.get_world_3d() == null:
		return mob_pos - mob_fwd * 1.85
	var space := hero_body.get_world_3d().direct_space_state
	var cap := CapsuleShape3D.new()
	cap.radius = 0.48
	cap.height = 1.65
	var side := Vector3(-mob_fwd.z, 0.0, mob_fwd.x)
	var candidates: Array[Vector3] = [
		mob_pos - mob_fwd * 1.85,
		mob_pos - (mob_fwd * 1.35 + side * 1.35),
		mob_pos - (mob_fwd * 1.35 - side * 1.35),
		mob_pos + mob_fwd * 1.85,
	]
	for cand in candidates:
		var cx: float = clampf(cand.x, -345.0, 345.0)
		var cz: float = clampf(cand.z, -345.0, 345.0)
		var q_shape := PhysicsShapeQueryParameters3D.new()
		q_shape.shape = cap
		q_shape.collision_mask = 1 # Chỉ kiểm tra tường/nhà/đá tĩnh (Layer 1), bỏ qua thân quái (Layer 2)
		q_shape.transform = Transform3D(Basis.IDENTITY, Vector3(cx, mob_pos.y + 1.05, cz))
		q_shape.exclude = [hero_body.get_rid()]
		var hits: Array[Dictionary] = space.intersect_shape(q_shape, 4)
		var blocked: bool = false
		for h in hits:
			var col_obj = h.get("collider", null)
			if col_obj is Node and String((col_obj as Node).name) == "Terrain720":
				continue
			blocked = true
			break
		if not blocked:
			return Vector3(cx, mob_pos.y + 0.05, cz)
	return fallback_pos


func _find_best_target_near(aim_point: Vector3, hero_pos: Vector3, max_range: float, enemies: Array) -> Node3D:
	var best: Node3D = null
	var best_score: float = 1e12
	for m in enemies:
		var d_hero: float = Vector2(m.global_position.x - hero_pos.x, m.global_position.z - hero_pos.z).length()
		if d_hero > max_range + 2.0:
			continue
		var d_aim: float = Vector2(m.global_position.x - aim_point.x, m.global_position.z - aim_point.z).length()
		if d_aim < best_score:
			best_score = d_aim
			best = m as Node3D
	return best


func _get_enemy_combat(enemy_node: Node) -> CombatCompScript:
	if enemy_node == null or not is_instance_valid(enemy_node):
		return null
	if enemy_node.has_method("get_combat_component"):
		return enemy_node.call("get_combat_component") as CombatCompScript
	return enemy_node.get_node_or_null("CombatComponent") as CombatCompScript


func _hit_enemy_node(
	enemy_node: Node3D,
	raw_dmg: float,
	dtype: int,
	bonus_crit: float,
	knockback_vec: Vector3,
	primary_fx: StatusEffectScript,
	secondary_fx: StatusEffectScript
) -> int:
	if enemy_node == null or not is_instance_valid(enemy_node):
		return 0
	var ec: CombatCompScript = _get_enemy_combat(enemy_node)
	if combat_comp != null and ec != null:
		combat_comp.deal_damage_to(ec, raw_dmg, dtype, true, bonus_crit, knockback_vec, primary_fx, secondary_fx)
		if knockback_vec.length_squared() > 0.04 and enemy_node.has_method("apply_knockback_impulse"):
			enemy_node.call("apply_knockback_impulse", knockback_vec)
		return 1
	elif enemy_node.has_method("take_damage"):
		enemy_node.call("take_damage", raw_dmg, false, knockback_vec)
		return 1
	return 0


func _physics_process(delta: float) -> void:
	tick_cooldowns(delta)


func reset_all_cooldowns() -> void:
	for i in range(cooldowns.size()):
		cooldowns[i] = 0.0
	cooldowns_updated.emit(cooldowns, max_cooldowns)


func tick_cooldowns(delta: float) -> void:
	var any_active: bool = false
	for i in range(4):
		if cooldowns[i] > 0.0:
			cooldowns[i] = maxf(0.0, cooldowns[i] - delta)
			any_active = true
	if any_active:
		cooldowns_updated.emit(cooldowns, max_cooldowns)
