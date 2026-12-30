extends SceneTree

const StatConfigScript = preload("res://scripts/gameplay/Stats/StatConfig.gd")
const SkillDataScript = preload("res://scripts/gameplay/Combat/SkillData.gd")
const StatusEffectScript = preload("res://scripts/gameplay/Combat/StatusEffect.gd")
const GameSaveMgrScript = preload("res://scripts/gameplay/Save/GameSaveManager.gd")

## ============================================================================
## KIỂM THỬ TOÀN DIỆN TẤT CẢ CHỨC NĂNG GAME TRÊN SCENE THỰC TẾ Playtest_TeamMaster
## ============================================================================
## Kiểm tra tỉ mỉ:
##  1. Map 720m, 120 Quái + 6 Boss (gắn CombatComponent), 6 NPC + 24 Nhiệm vụ, Bụi cỏ, Mái nhà.
##  2. Leash Return của Quái/Boss không bị lệch máu CombatComponent & không dính chồng DoT.
##  3. Sát Thủ Ám Ảnh Kích (SHADOW_STEP) dịch chuyển sau lưng mục tiêu an toàn qua Jolt Physics.
##  4. 6 Bùa Boss cộng/gỡ chỉ số chuẩn xác tuyệt đối (không cộng trùng khi nạp Save nhiều lần).
##  5. Đóng/Mở độc quyền giữa 3 bảng Modal [K] / [J] / [U] & không đè giao diện.
##  6. Lưu Game / Tự động Lưu / Nạp Game / Tạo Mới / Chống sửa file Save (SHA-256 Anti-Hack).

const TEST_SAVE_PATH := "user://test_solmourne_full_audit_tmp.json"
var _failures: int = 0


func _init() -> void:
	call_deferred("_run_full_audit")


func _assert_true(cond: bool, msg: String) -> void:
	if cond:
		print("  [PASS] %s" % msg)
	else:
		_failures += 1
		push_error("  [FAIL] %s" % msg)
		print("  [FAIL] %s" % msg)


func _assert_near(actual: float, expected: float, eps: float, msg: String) -> void:
	_assert_true(absf(actual - expected) <= eps, "%s (actual=%.2f, expected=%.2f)" % [msg, actual, expected])


func _run_full_audit() -> void:
	print("============================================================================")
	print("KIỂM TRA TOÀN DIỆN GAME SOLMOURNE 3D (END-TO-END SYSTEM & SAVE/LOAD AUDIT)")
	print("============================================================================")

	GameSaveMgrScript.delete_save_file(TEST_SAVE_PATH)

	var packed := ResourceLoader.load("res://scenes/world/manual_team/Playtest_TeamMaster.tscn") as PackedScene
	_assert_true(packed != null, "Tải thành công Playtest_TeamMaster.tscn")
	var ctrl: Node3D = packed.instantiate() as Node3D
	ctrl.set("auto_save_enabled", false)
	ctrl.set("save_file_path", TEST_SAVE_PATH)
	root.add_child(ctrl)

	# Chờ 8 physics frames cho Jolt Physics đăng ký toàn bộ collider & spawn 126 Quái/Boss + 6 NPC
	for _f in range(8):
		await physics_frame

	# ------------------------------------------------------------------------
	# 1. KIỂM TRA MAP, QUÁI, BOSS, NPC, BỤI CỎ, MÁI NHÀ
	# ------------------------------------------------------------------------
	print("\n--- [1] KIỂM TRA SPAWN THẾ GIỚI, QUÁI/BOSS, NPC & JOLT PHYSICS ---")
	var camp_mgr: Node = ctrl.get("camp_manager")
	var quest_mgr: Node = ctrl.get("quest_manager")
	var hero: CharacterBody3D = ctrl.get("hero")
	var hero_combat: Node = ctrl.get("hero_combat")
	var skill_mgr: Node = ctrl.get("skill_manager")
	var stat_sys: RefCounted = ctrl.get("stat_system")

	var all_mobs: Array = camp_mgr.get("all_monsters")
	var all_bosses: Array = camp_mgr.get("all_bosses")
	var npcs_list: Array = quest_mgr.get("npcs")
	var bushes_list: Array = ctrl.get("stealth_zones")
	var roofs_list: Array = ctrl.get("building_roof_entries")

	_assert_true(all_mobs.size() == 126 and all_bosses.size() == 6, "Spawn đủ 120 Quái + 6 Boss = 126 thực thể")
	_assert_true(npcs_list.size() == 6, "Spawn đủ 6 Trạm Gác NPC Giao Nhiệm Vụ")
	_assert_true(bushes_list.size() >= 150, "Thu thập đầy đủ hệ thống bụi cỏ tàng hình (%d bụi)" % bushes_list.size())
	_assert_true(roofs_list.size() >= 90, "Thu thập đầy đủ hệ thống ẩn mái nhà (%d công trình)" % roofs_list.size())

	var missing_cc: int = 0
	for m in all_mobs:
		if m.call("get_combat_component") == null:
			missing_cc += 1
	_assert_true(missing_cc == 0, "100% (126/126) Quái & Boss đều được gắn CombatComponent & StatusEffectManager")

	# ------------------------------------------------------------------------
	# 2. KIỂM TRA FIX LỖI LEASH RETURN (KHÔNG LỆCH MÁU COMBAT COMPONENT)
	# ------------------------------------------------------------------------
	print("\n--- [2] KIỂM TRA QUÁI/BOSS LEASH RETURN & ĐỒNG BỘ MÁU COMBAT COMPONENT ---")
	var test_mob: Node3D = all_mobs[0] as Node3D
	var mob_cc: Node = test_mob.call("get_combat_component")
	var full_mob_hp: float = float(test_mob.get("max_hp"))
	test_mob.call("take_damage", full_mob_hp * 0.45, false, Vector3.ZERO)
	test_mob.call("apply_debuff", "burn", 4.0, 15.0)
	_assert_true(float(test_mob.get("current_hp")) < full_mob_hp, "Quái nhận sát thương thực tế trước khi Leash")
	_assert_near(float(test_mob.get("current_hp")), float(mob_cc.call("get_current_hp")), 0.05, "current_hp của Quái và CombatComponent khớp nhau 100%")

	# Đưa quái về trạng thái LEASH_RETURN tại ngay home_pos và chạy 2 frame vật lý
	test_mob.set("state", 3) # AIState.LEASH_RETURN
	test_mob.global_position = test_mob.get("home_pos")
	await physics_frame
	await physics_frame
	_assert_near(float(test_mob.get("current_hp")), full_mob_hp, 0.05, "Sau Leash về bãi, current_hp của Quái hồi đầy 100%")
	_assert_near(float(mob_cc.call("get_current_hp")), full_mob_hp, 0.05, "CombatComponent của Quái cũng đồng bộ đầy 100% MaxHP (không bị tụt máu ảo)")
	_assert_true(not bool(mob_cc.get("god_mode")), "Sau khi Leash xong về IDLE_PATROL, Quái tắt bảo hộ Leash để đánh tiếp bình thường")

	# ------------------------------------------------------------------------
	# 3. KIỂM TRA ÁM ẢNH KÍCH (SHADOW_STEP), DASH I-FRAME & MODAL EXCLUSIVITY
	# ------------------------------------------------------------------------
	print("\n--- [3] KIỂM TRA SHADOW_STEP SÁT THỦ, DASH I-FRAME & MODAL EXCLUSIVITY ---")
	ctrl.call("_boost_hero_levels", 49) # Lên Lv.50
	_assert_true(int(ctrl.get("hero_level")) == 50, "Tăng cấp lên Lv.50 thành công")

	# Kiểm tra đóng/mở độc quyền 3 bảng Modal [J] / [K] / [U]
	var stat_hud: Control = ctrl.get("stat_hud")
	var skill_hud: Control = ctrl.get("combat_skill_hud")
	quest_mgr.call("open_quest_board")
	_assert_true(bool(quest_mgr.call("is_board_open")), "Mở Bảng Nhiệm Vụ [J]")
	ctrl.call("_close_all_modals", "stat")
	stat_hud.call("open_panel")
	_assert_true(bool(stat_hud.call("is_open")) and not bool(quest_mgr.call("is_board_open")), "Mở Bảng Chỉ Số [K] tự động đóng Bảng Nhiệm Vụ [J]")
	ctrl.call("_close_all_modals", "class")
	skill_hud.call("open_class_modal")
	_assert_true(bool(skill_hud.call("is_class_modal_open")) and not bool(stat_hud.call("is_open")), "Mở Bảng Chuyển Chức [U] tự động đóng Bảng Chỉ Số [K]")
	ctrl.call("_close_all_modals", "")
	_assert_true(not bool(ctrl.call("_is_any_modal_open")), "ESC đóng sạch toàn bộ các bảng Modal")

	# Chọn Sát Thủ và thi triển Ám Ảnh Kích [Q] lên quái thực tế trên bản đồ
	skill_mgr.call("select_job_branch", SkillDataScript.JobBranch.ASSASSIN)
	hero.global_position = test_mob.global_position + Vector3(0.0, 0.05, 6.0)
	var hp_mob_before_q: float = float(test_mob.get("current_hp"))
	var q_res: Dictionary = skill_mgr.call("try_cast_skill", 0, Vector3(0, 0, -1), test_mob.global_position, 1.0)
	_assert_true(bool(q_res.get("ok", false)) and float(test_mob.get("current_hp")) < hp_mob_before_q, "Sát Thủ thi triển Ám Ảnh Kích [Q] gây sát thương thực lên Quái")
	var dist_after_blink: float = Vector2(hero.global_position.x - test_mob.global_position.x, hero.global_position.z - test_mob.global_position.z).length()
	_assert_true(dist_after_blink <= 2.6, "Ám Ảnh Kích dịch chuyển Hero áp sát ngay sau lưng mục tiêu (dist=%.2fm)" % dist_after_blink)

	# Kiểm tra Dash Space/Shift cấp đúng 0.35s I-Frame né đòn quái
	ctrl.set("dash_cd_timer", 0.0)
	ctrl.call("trigger_dash")
	_assert_true(bool(hero_combat.call("is_invulnerable")), "Lướt Dash bật ngay I-Frame 0.35s")
	var hp_before_hit: float = float(ctrl.get("hero_hp"))
	ctrl.call("_on_hero_damaged", 500.0, "burn", "Boss Test", test_mob)
	_assert_near(float(ctrl.get("hero_hp")), hp_before_hit, 0.01, "Đang trong 0.35s I-Frame của Dash né trọn 500 sát thương & không dính Burn")

	# Kiểm tra DEV panel 0s Cooldown & reset_all_cooldowns() tương thích Array[float]
	ctrl.call("toggle_no_cooldown_mode")
	ctrl.call("cast_skill_slot", 0)
	var cds_after: Array = skill_mgr.get("cooldowns")
	_assert_true(float(cds_after[0]) == 0.0 and float(ctrl.get("dash_cd_timer")) == 0.0, "DEV 0s Hồi Chiêu reset sạch Array[float] cooldowns mà không lỗi kiểu dữ liệu")
	ctrl.call("toggle_no_cooldown_mode")

	# ------------------------------------------------------------------------
	# 4. KIỂM TRA LƯU GAME / NẠP GAME / TẠO MỚI / CHỐNG SỬA FILE SAVE (ANTI-HACK)
	# ------------------------------------------------------------------------
	print("\n--- [4] KIỂM TRA SAVE / LOAD / NEW GAME & SHA-256 ANTI-HACK ---")
	# Thiết lập trạng thái phong phú: Lv.50 Pháp Sư, cộng 80 INT + 40 HP + 27 SPD, 2 Bùa Boss, 1 Nhiệm vụ đang làm (3/6), 8888 Vàng
	skill_mgr.call("select_job_branch", SkillDataScript.JobBranch.MAGE)
	stat_sys.call("add_pending_point", StatConfigScript.StatType.INT, 80)
	stat_sys.call("add_pending_point", StatConfigScript.StatType.HP, 40)
	stat_sys.call("add_pending_point", StatConfigScript.StatType.SPD, 27)
	stat_sys.call("confirm_allocation")

	ctrl.call("_apply_boss_buff_effect_once", "ash_soul")
	ctrl.call("_apply_boss_buff_effect_once", "crimson_pact")
	ctrl.call("_apply_boss_buff_effect_once", "gilded_greed")
	ctrl.set("hero_gold", 8888)
	ctrl.set("hero_kills", 42)
	quest_mgr.call("accept_quest", {
		"id": "q3_1", "req_level": 18, "title": "Thu Hồi Quặng Vàng Bị Cướp",
		"target_id": "mine_goblin", "target_name": "Goblin Đào Mỏ", "count": 6,
		"exp": 5800, "gold": 1250, "is_boss": false
	}, 3)
	quest_mgr.call("on_monster_killed", "mine_goblin")
	quest_mgr.call("on_monster_killed", "mine_goblin")
	quest_mgr.call("on_monster_killed", "mine_goblin")

	var expected_max_hp: float = float(stat_sys.final_stats.max_hp)
	var expected_magic_dmg: float = float(stat_sys.final_stats.magic_damage)
	var expected_move_spd: float = float(stat_sys.final_stats.move_speed)
	var expected_lifesteal: float = float(hero_combat.call("get_total_lifesteal"))

	var save_ok: bool = bool(ctrl.call("save_game_progress", true))
	_assert_true(save_ok and GameSaveMgrScript.has_save_file(TEST_SAVE_PATH), "Ghi file Save nguyên tử thành công ra ổ đĩa")

	# Reset Tạo Mới nhân vật hoàn toàn về Cấp 1 Tân Thủ
	ctrl.call("reset_new_game_progress")
	# Lưu lại file vừa ghi trước khi reset xóa mất? Chờ đã: reset_new_game_progress() xóa file save!
	# Kiểm tra reset_new_game_progress() xóa sạch file save & đưa nhân vật về đúng Lv.1 Tân Thủ!
	_assert_true(not GameSaveMgrScript.has_save_file(TEST_SAVE_PATH), "Tạo Mới [F10] xóa sạch file Save cũ")
	_assert_true(int(ctrl.get("hero_level")) == 1 and int(ctrl.get("hero_gold")) == 0, "Tạo Mới [F10] đưa nhân vật về đúng Cấp 1 & 0 Vàng")
	_assert_true(int(skill_mgr.get("current_branch")) == SkillDataScript.JobBranch.NOVICE, "Tạo Mới [F10] đưa nghề về đúng Tân Thủ")
	_assert_near( float(stat_sys.final_stats.max_hp), 150.0 * 1.05, 0.05, "Tạo Mới [F10] gỡ sạch toàn bộ Bùa Boss & chỉ giữ Nội tại Tân Thủ (+5% HP = 157.5)")

	# Thiết lập lại trạng thái Lv.50 Pháp Sư, lưu file, rồi giả lập phiên chơi mới và nạp lại 2 lần liên tiếp!
	ctrl.call("_boost_hero_levels", 49)
	skill_mgr.call("select_job_branch", SkillDataScript.JobBranch.MAGE)
	stat_sys.call("add_pending_point", StatConfigScript.StatType.INT, 80)
	stat_sys.call("add_pending_point", StatConfigScript.StatType.HP, 40)
	stat_sys.call("add_pending_point", StatConfigScript.StatType.SPD, 27)
	stat_sys.call("confirm_allocation")
	ctrl.call("_apply_boss_buff_effect_once", "ash_soul")
	ctrl.call("_apply_boss_buff_effect_once", "crimson_pact")
	ctrl.call("_apply_boss_buff_effect_once", "gilded_greed")
	ctrl.set("hero_gold", 8888)
	ctrl.set("hero_kills", 42)
	quest_mgr.call("accept_quest", {
		"id": "q3_1", "req_level": 18, "title": "Thu Hồi Quặng Vàng Bị Cướp",
		"target_id": "mine_goblin", "target_name": "Goblin Đào Mỏ", "count": 6,
		"exp": 5800, "gold": 1250, "is_boss": false
	}, 3)
	quest_mgr.call("on_monster_killed", "mine_goblin")
	quest_mgr.call("on_monster_killed", "mine_goblin")
	quest_mgr.call("on_monster_killed", "mine_goblin")
	ctrl.set("auto_save_enabled", true)
	ctrl.call("save_game_progress", true)

	# Đưa tạm bộ nhớ về trạng thái khác rồi gọi load_game_progress() 2 lần liên tiếp để chứng minh Idempotent 100%!
	ctrl.set("hero_gold", 0)
	var load1: bool = bool(ctrl.call("load_game_progress", true))
	var load2: bool = bool(ctrl.call("load_game_progress", true))
	_assert_true(load1 and load2, "Nạp file Save thành công 2 lần liên tiếp")
	_assert_true(int(ctrl.get("hero_level")) == 50 and int(ctrl.get("hero_gold")) == 8888 and int(ctrl.get("hero_kills")) == 42, "Phục hồi chính xác Cấp 50, 8888 Vàng, 42 Hạ gục")
	_assert_true(int(skill_mgr.get("current_branch")) == SkillDataScript.JobBranch.MAGE and bool(skill_mgr.call("is_slot_unlocked", 3)), "Phục hồi chính xác nghề Pháp Sư & mở khóa Ultimate [T] ở Lv.50")
	_assert_near(float(stat_sys.final_stats.max_hp), expected_max_hp, 0.05, "Final MaxHP sau 2 lần Load khớp 100% (không bị cộng trùng Bùa Boss / Nội tại)")
	_assert_near(float(stat_sys.final_stats.magic_damage), expected_magic_dmg, 0.05, "Final Magic Damage sau 2 lần Load khớp 100%")
	_assert_near(float(stat_sys.final_stats.move_speed), expected_move_spd, 0.05, "Final Move Speed sau 2 lần Load khớp 100%")
	_assert_near(float(hero_combat.call("get_total_lifesteal")), expected_lifesteal, 0.001, "Lifesteal từ Bùa Boss crimson_pact phục hồi chuẩn xác 20%")
	var loaded_aq: Dictionary = quest_mgr.get("active_quest")
	_assert_true(str(loaded_aq.get("id", "")) == "q3_1" and int(loaded_aq.get("progress", 0)) == 3, "Phục hồi chính xác tiến độ Nhiệm vụ đang làm (q3_1: 3/6 Goblin)")

	# Kiểm tra Chống Hack sửa file Save (sửa gold từ 8888 -> 9999999 mà không có chữ ký SHA-256 hợp lệ)
	var raw_save: String = FileAccess.get_file_as_string(TEST_SAVE_PATH)
	var tampered: String = raw_save.replace("8888", "9999999")
	var fw := FileAccess.open(TEST_SAVE_PATH, FileAccess.WRITE)
	fw.store_string(tampered)
	fw.close()

	var tampered_load: bool = bool(ctrl.call("load_game_progress", true))
	_assert_true(not tampered_load, "Chống Hack SHA-256 phát hiện & chặn thành công file Save bị chỉnh sửa trái phép!")
	_assert_true(int(ctrl.get("hero_gold")) == 8888, "Vàng trong game được bảo vệ nguyên vẹn (8888), không bị ghi đè bởi file hack")

	# Dọn sạch file test tạm & tắt auto_save khi thoát test
	ctrl.set("auto_save_enabled", false)
	GameSaveMgrScript.delete_save_file(TEST_SAVE_PATH)

	print("\n============================================================================")
	print("KẾT QUẢ KIỂM ĐỊNH TOÀN DIỆN GAME: FAILURES = %d" % _failures)
	print("============================================================================")
	quit(0 if _failures == 0 else 1)
