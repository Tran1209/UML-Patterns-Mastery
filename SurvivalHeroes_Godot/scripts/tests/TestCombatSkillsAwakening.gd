extends SceneTree

const StatConfigScript = preload("res://scripts/gameplay/Stats/StatConfig.gd")
const StatSystemScript = preload("res://scripts/gameplay/Stats/CharacterStatSystem.gd")
const StatusEffectScript = preload("res://scripts/gameplay/Combat/StatusEffect.gd")
const CombatCompScript = preload("res://scripts/gameplay/Combat/CombatComponent.gd")
const SkillDataScript = preload("res://scripts/gameplay/Combat/SkillData.gd")
const ClassSkillMgrScript = preload("res://scripts/gameplay/Combat/ClassSkillManager.gd")
const CombatSkillHUDScript = preload("res://scripts/gameplay/Combat/CombatSkillHUD.gd")

## ============================================================================
## KIỂM THỬ TỰ ĐỘNG HỆ THỐNG CHIẾN ĐẤU, 7 TRẠNG THÁI, KỸ NĂNG .TRES & CHUYỂN CHỨC
## ============================================================================

var _failures: int = 0


func _init() -> void:
	call_deferred("_run_all")


func _assert_true(cond: bool, msg: String) -> void:
	if cond:
		print("  [PASS] %s" % msg)
	else:
		_failures += 1
		push_error("  [FAIL] %s" % msg)
		print("  [FAIL] %s" % msg)


func _assert_near(actual: float, expected: float, eps: float, msg: String) -> void:
	_assert_true(absf(actual - expected) <= eps, "%s (actual=%.2f, expected=%.2f)" % [msg, actual, expected])


func _run_all() -> void:
	print("============================================================================")
	print("KIỂM THỬ HỆ THỐNG CHIẾN ĐẤU, KỸ NĂNG, CHUYỂN CHỨC & 7 HIỆU ỨNG TRẠNG THÁI")
	print("============================================================================")

	var host := Node3D.new()
	root.add_child(host)

	# ------------------------------------------------------------------------
	# 1. KIỂM THỬ COMBAT COMPONENT + 7 HIỆU ỨNG TRẠNG THÁI + BONUS STATS SYNC
	# ------------------------------------------------------------------------
	print("\n--- [1] KIỂM THỬ 7 HIỆU ỨNG TRẠNG THÁI & BONUS STATS ---")
	var stats := StatSystemScript.new(20) # Lv.20: Base+Growth HP=340, Armor=29, SPD=200
	var hero_body := CharacterBody3D.new()
	host.add_child(hero_body)

	var player_combat := CombatCompScript.new()
	hero_body.add_child(player_combat)
	player_combat.setup_for_player(hero_body, stats, host)

	# 1a. SLOW: giảm % SPD qua BonusStats.percent_bonus, không cộng dồn, làm mới thời gian
	var spd_before: float = float(stats.final_stats.move_speed)
	player_combat.apply_status_effect(StatusEffectScript.create_slow(0.35, 3.0))
	_assert_near(float(stats.final_stats.move_speed), spd_before * 0.65, 0.05, "SLOW giảm đúng 35% SPD qua lớp PercentBonus")
	player_combat.status_manager.tick_effects(1.5)
	player_combat.apply_status_effect(StatusEffectScript.create_slow(0.35, 3.0)) # Áp lần 2 -> không cộng dồn, chỉ làm mới!
	_assert_true(player_combat.status_manager.get_effect_stacks(StatusEffectScript.EffectType.SLOW) == 1, "SLOW không cộng dồn tầng")
	_assert_near(player_combat.status_manager.get_effect_remaining(StatusEffectScript.EffectType.SLOW), 3.0, 0.05, "SLOW làm mới lại đủ 3.0s")
	_assert_near(float(stats.final_stats.move_speed), spd_before * 0.65, 0.05, "SPD vẫn giữ mức -35% (không bị trừ kép -70%)")

	# 1b. ARMOR_BREAK: giảm 30% Giáp tổng qua BonusStats.percent_bonus
	var armor_before: float = float(stats.final_stats.armor)
	player_combat.apply_status_effect(StatusEffectScript.create_armor_break(0.30, 4.0))
	_assert_near(float(stats.final_stats.armor), armor_before * 0.70, 0.05, "ARMOR_BREAK giảm đúng 30% Giáp tổng qua PercentBonus")

	# 1c. SHIELD: hấp thụ sát thương trước khi trừ vào current_hp
	stats.current_hp = float(stats.final_stats.max_hp)
	var hp_full: float = float(stats.current_hp)
	player_combat.apply_status_effect(StatusEffectScript.create_shield(100.0, 6.0))
	var res_sh: Dictionary = player_combat.receive_damage(80.0, CombatCompScript.DamageType.TRUE_DMG, null, false, false, Vector3.ZERO, false)
	_assert_near(float(res_sh["shielded"]), 80.0, 0.01, "SHIELD hấp thụ trọn 80 sát thương trước khi trừ HP")
	_assert_near(float(stats.current_hp), hp_full, 0.01, "current_hp giữ nguyên 100% khi Khiên còn đủ")

	# 1d. CURSE: giảm 50% hiệu quả hồi máu nhận vào
	stats.current_hp = 100.0
	player_combat.apply_status_effect(StatusEffectScript.create_curse(0.50, 5.0))
	var healed_amt: float = player_combat.receive_heal(100.0, false)
	_assert_near(healed_amt, 50.0, 0.05, "CURSE giảm chính xác 50% hiệu quả hồi máu (100 -> 50 HP)")

	# 1e. STUN: khóa hành động & tự hết sau duration
	player_combat.apply_status_effect(StatusEffectScript.create_stun(1.2))
	_assert_true(player_combat.is_stunned(), "STUN khóa trạng thái hành động ngay lập tức")
	var atk_blocked: Dictionary = player_combat.request_basic_attack()
	_assert_true(not bool(atk_blocked.get("executed", true)), "Không thể tung đòn đánh khi đang bị STUN")
	player_combat.status_manager.tick_effects(1.3)
	_assert_true(not player_combat.is_stunned(), "Hết thời gian STUN tự động mở khóa hành động")

	# 1f. BURN (tối đa 3 tầng, sát thương phép) & BLEED (% MaxHP sát thương vật lý) trên Enemy
	var enemy_node := Node3D.new()
	host.add_child(enemy_node)
	var enemy_combat := CombatCompScript.new()
	enemy_node.add_child(enemy_combat)
	enemy_combat.setup_for_enemy(enemy_node, "Boss Test", 1000.0, 100.0, 50.0, true, host)

	for _k in range(5): # Áp 5 lần nhưng tối đa phải kẹp ở 3 tầng!
		enemy_combat.apply_status_effect(StatusEffectScript.create_burn(20.0, 4.0), player_combat)
	_assert_true(enemy_combat.status_manager.get_effect_stacks(StatusEffectScript.EffectType.BURN) == 3, "BURN cộng dồn tối đa đúng 3 tầng")
	var hp_before_burn: float = enemy_combat.get_current_hp()
	enemy_combat.status_manager.tick_effects(1.0)
	var expected_burn_dmg: float = StatConfigScript.calculate_magic_damage_taken(60.0, 100.0) # 3*20 = 60 Magic vs 100 Armor (40 MR)
	_assert_near(hp_before_burn - enemy_combat.get_current_hp(), expected_burn_dmg, 0.1, "BURN 3 tầng gây đúng sát thương phép qua công thức 40% Kháng Phép")

	enemy_combat.status_manager.clear_all_effects()
	enemy_combat.set_current_hp(1000.0)
	enemy_combat.apply_status_effect(StatusEffectScript.create_bleed(0.05, 3.0), player_combat) # 5% MaxHP = 50 Physical
	enemy_combat.status_manager.tick_effects(1.0)
	var expected_bleed_dmg: float = StatConfigScript.calculate_physical_damage_taken(50.0, 100.0)
	_assert_near(1000.0 - enemy_combat.get_current_hp(), expected_bleed_dmg, 0.1, "BLEED gây đúng 5% MaxHP sát thương vật lý qua công thức Giáp K=300")

	# ------------------------------------------------------------------------
	# 2. KIỂM THỬ COMBO 3 NHỊP (100/110/140% + BUFFER 0.25s) & DASH I-FRAME 0.35s
	# ------------------------------------------------------------------------
	print("\n--- [2] KIỂM THỬ COMBO 3 NHỊP + INPUT BUFFER 0.25s & I-FRAME 0.35s ---")
	player_combat.status_manager.clear_all_effects()
	var h1: Dictionary = player_combat.request_basic_attack()
	_assert_true(int(h1["step"]) == 1 and absf(float(h1["multiplier"]) - 1.00) < 0.001, "Combo nhịp 1 = 100% STR")
	# Bấm nối đòn sớm trong recovery -> lưu vào Input Buffer 0.25s!
	player_combat.tick_combat(0.18)
	var h2_buf: Dictionary = player_combat.request_basic_attack()
	_assert_true(bool(h2_buf.get("buffered", false)), "Bấm sớm lưu chính xác vào cửa sổ Input Buffer 0.25s")
	var steps_emitted: Array[int] = []
	player_combat.combo_hit_triggered.connect(func(st: int, _m: float, _kb: float) -> void: steps_emitted.append(st))
	player_combat.tick_combat(0.18) # Hết recovery -> tự kích hoạt nhịp 2!
	_assert_true(steps_emitted.has(2) and player_combat.combo_step == 2, "Input Buffer tự động nối sang Combo nhịp 2 (110% STR)")
	player_combat.tick_combat(0.35)
	var h3: Dictionary = player_combat.request_basic_attack()
	_assert_true(int(h3["step"]) == 3 and absf(float(h3["multiplier"]) - 1.40) < 0.001 and float(h3["knockback"]) > 2.0, "Combo nhịp 3 = 140% STR + Đẩy lùi Knockback")

	# Kiểm tra I-Frame 0.35s né hoàn toàn sát thương
	player_combat.grant_iframes(0.35)
	var ev_res: Dictionary = player_combat.receive_damage(9999.0, CombatCompScript.DamageType.PHYSICAL, enemy_combat, false, false, Vector3.ZERO, false)
	_assert_true(bool(ev_res["evaded"]) and float(ev_res["hp_lost"]) == 0.0, "I-Frame 0.35s đầu của Dash miễn nhiễm 100% sát thương")
	player_combat.tick_combat(0.36)
	_assert_true(not player_combat.is_invulnerable(), "Sau 0.35s I-Frame kết thúc đúng hạn")

	# ------------------------------------------------------------------------
	# 3. KIỂM THỬ 25 FILE SkillData.tres, CHUYỂN CHỨC LV.20 & THỨC TỈNH ULTIMATE LV.50
	# ------------------------------------------------------------------------
	print("\n--- [3] KIỂM THỬ 25 FILE .TRES, CHUYỂN CHỨC LV.20 & ULTIMATE LV.50 ---")
	var stats2 := StatSystemScript.new(1)
	var p_combat2 := CombatCompScript.new()
	hero_body.add_child(p_combat2)
	p_combat2.setup_for_player(hero_body, stats2, host)

	var skill_mgr := ClassSkillMgrScript.new()
	hero_body.add_child(skill_mgr)
	skill_mgr.initialize(hero_body, stats2, p_combat2, null)

	var milestones_hit: Array[int] = []
	skill_mgr.milestone_alert_triggered.connect(func(mlv: int, _t: String, _m: String) -> void: milestones_hit.append(mlv))

	_assert_true(skill_mgr.active_skills[0] != null and skill_mgr.active_skills[0].id == "novice_q_power_slash", "Lv.1 nạp đúng bộ kỹ năng Tân Thủ từ .tres")
	_assert_true(not skill_mgr.is_slot_unlocked(3), "Lv.1 khóa chính xác ô Ultimate [T]")
	_assert_true(not skill_mgr.select_job_branch(SkillDataScript.JobBranch.ASSASSIN), "Lv.1 bị chặn không cho Chuyển chức trước Lv.20")

	# Lên Lv.20 -> phát cảnh báo mở khóa Chuyển chức & chọn Sát Thủ (+15% Crit => 25%)
	stats2.level_up(19)
	_assert_true(milestones_hit.has(20), "Đạt Lv.20 phát đúng cảnh báo mở khóa Chuyển Chức")
	var chose_assn: bool = skill_mgr.select_job_branch(SkillDataScript.JobBranch.ASSASSIN)
	_assert_true(chose_assn and skill_mgr.active_skills[0].skill_name == "Ám Ảnh Kích", "Chuyển chức Sát Thủ nạp đúng bộ SkillData .tres")
	_assert_near(p_combat2.get_crit_chance(), 0.25, 0.001, "Nội tại Sát Thủ tăng +15% tỷ lệ Chí mạng (10% -> 25%)")
	_assert_true(not skill_mgr.is_slot_unlocked(3), "Tại Lv.20 ô Ultimate [T] vẫn khóa chờ Lv.50")

	# Thử đổi sang Hộ Vệ (Kiểm tra nội tại Phản Đòn 20% + Giáp +10% & gỡ sạch +15% Crit của Sát Thủ)
	skill_mgr.select_job_branch(SkillDataScript.JobBranch.GUARDIAN)
	_assert_near(p_combat2.get_crit_chance(), 0.10, 0.001, "Đổi sang Hộ Vệ gỡ sạch +15% Crit cũ (về đúng 10%)")
	_assert_near(p_combat2.get_total_reflect_ratio(), 0.20, 0.001, "Nội tại Hộ Vệ kích hoạt chính xác 20% Phản Đòn")

	# Test Phản đòn Hộ Vệ khi Enemy đánh Player
	enemy_combat.set_current_hp(1000.0)
	p_combat2.receive_damage(200.0, CombatCompScript.DamageType.PHYSICAL, enemy_combat, false, false, Vector3.ZERO, false)
	_assert_true(enemy_combat.get_current_hp() < 1000.0, "Phản đòn Hộ Vệ phản sát thương thực tế ngược lại kẻ tấn công")

	# Lên Lv.50 -> Mở khóa Ultimate [T] & kiểm tra trừ Mana + Cooldown
	stats2.level_up(30)
	_assert_true(milestones_hit.has(50) and skill_mgr.is_slot_unlocked(3), "Đạt Lv.50 phát cảnh báo & mở khóa Ultimate [T]!")
	var mp_before_ult: float = float(stats2.current_mp)
	var cast_ult: Dictionary = skill_mgr.try_cast_skill(3, Vector3.FORWARD, Vector3.ZERO, 1.0)
	_assert_true(bool(cast_ult["ok"]), "Thi triển thành công Ultimate [T] ở Lv.50")
	_assert_true(float(stats2.current_mp) < mp_before_ult and skill_mgr.cooldowns[3] > 10.0, "Ultimate trừ đúng Mana & bắt đầu đếm ngược Cooldown")

	# Kiểm tra HUD khởi tạo sạch sẽ không lỗi
	var hud_holder := Control.new()
	root.add_child(hud_holder)
	var hud := CombatSkillHUDScript.new()
	hud.setup(skill_mgr, p_combat2, stats2, hud_holder)
	_assert_true(hud.get_child_count() >= 4, "CombatSkillHUD khởi tạo đầy đủ Thanh kỹ năng 4+1, Status Strip & Modal Lv.20")

	print("\n============================================================================")
	print("KẾT QUẢ KIỂM THỬ CHIẾN ĐẤU & KỸ NĂNG: FAILURES = %d" % _failures)
	print("============================================================================")
	quit(0 if _failures == 0 else 1)
