extends SceneTree

const Config = preload("res://scripts/gameplay/Stats/StatConfig.gd")
const StatSystem = preload("res://scripts/gameplay/Stats/CharacterStatSystem.gd")

## ============================================================================
## KỊCH BẢN KIỂM THỬ MÔ PHỎNG 3 GIAI ĐOẠN (LEVEL 1 -> LEVEL 40 -> LEVEL 80)
## Chạy trực tiếp bằng Godot CLI:
##   Godot_console.exe --headless --path SurvivalHeroes_Godot --script res://scripts/tests/TestStatAllocation80.gd
## ============================================================================

var _failures: int = 0


func _init() -> void:
	call_deferred("_run_all_stages")


func _assert_true(cond: bool, msg: String) -> void:
	if cond:
		print("  [PASS] %s" % msg)
	else:
		_failures += 1
		push_error("  [FAIL] %s" % msg)
		print("  [FAIL] %s" % msg)


func _assert_near(actual: float, expected: float, eps: float, msg: String) -> void:
	_assert_true(absf(actual - expected) <= eps, "%s (actual=%.2f, expected=%.2f)" % [msg, actual, expected])


func _run_all_stages() -> void:
	print("============================================================================")
	print("KIỂM THỬ HỆ THỐNG CỘNG ĐIỂM CHỈ SỐ 80 CẤP ĐỘ (STAT ALLOCATION SYSTEM)")
	print("============================================================================")

	# ------------------------------------------------------------------------
	# GIAI ĐOẠN 1: LEVEL 1 (CHỈ SỐ GỐC)
	# ------------------------------------------------------------------------
	print("\n--- [GIAI ĐOẠN 1] LEVEL 1: KIỂM TRA CHỈ SỐ GỐC (BASE STATS) ---")
	var hero := StatSystem.new(1)
	var s1 := hero.final_stats
	print("  Snapshot Lv.1: %s" % str(s1.to_summary_dict()))
	_assert_true(hero.level == 1 and hero.available_points == 0, "Level 1 có 0 điểm tiềm năng")
	_assert_near(s1.max_hp, 150.0, 0.01, "Lv.1 MaxHP gốc = 150")
	_assert_near(s1.max_mana, 80.0, 0.01, "Lv.1 MaxMana gốc = 80")
	_assert_near(s1.physical_damage, 15.0, 0.01, "Lv.1 Physical Damage gốc = 15")
	_assert_near(s1.magic_damage, 15.0, 0.01, "Lv.1 Magic Damage gốc = 15")
	_assert_near(s1.armor, 10.0, 0.01, "Lv.1 Armor gốc = 10")
	_assert_near(s1.move_speed, 200.0, 0.01, "Lv.1 Move Speed gốc = 200.0")

	# ------------------------------------------------------------------------
	# GIAI ĐOẠN 2: LEVEL 40 (117 ĐIỂM) — TEST SOFT CAP 80 ĐIỂM CỦA STR & PREVIEW
	# ------------------------------------------------------------------------
	print("\n--- [GIAI ĐOẠN 2] LEVEL 40 (117 ĐIỂM): SOFT CAP 80 STR & NEXT POINT GAIN ---")
	hero.level_up(39) # Lên Level 40 => nhận 39 * 3 = 117 điểm
	_assert_true(hero.level == 40 and hero.available_points == 117, "Level 40 nhận chính xác 117 điểm tiềm năng")

	# Cộng thử 79 điểm vào STR (chưa xác nhận — kiểm tra Preview & điểm thứ 80 vẫn 100%)
	var added_79: int = hero.add_pending_point(Config.StatType.STR, 79)
	var gain_at_80th: float = hero.get_next_point_gain(Config.StatType.STR, true)
	_assert_true(added_79 == 79, "Cộng nhanh +79 pending STR thành công")
	_assert_near(gain_at_80th, 4.0, 0.001, "Điểm STR thứ 80 (trong ngưỡng 1..80) vẫn nhận đủ 100% = +4.00 ST Vật lý")

	# Cộng thêm 1 điểm lên 80 STR => điểm tiếp theo (thứ 81) phải rơi vào Soft Cap 70% (+2.80)!
	hero.add_pending_point(Config.StatType.STR, 1)
	var gain_at_81st: float = hero.get_next_point_gain(Config.StatType.STR, true)
	_assert_near(gain_at_81st, 2.80, 0.001, "Điểm STR thứ 81 (vượt mốc Soft Cap 80) giảm còn 70% = +2.80 ST Vật lý")

	# Cộng tiếp 20 điểm vượt mốc Soft Cap lên 100 STR ở chế độ Preview
	hero.add_pending_point(Config.StatType.STR, 20)
	var report_lv40: Dictionary = hero.get_preview_report()
	var cur_snap = report_lv40["current"]
	var prv_snap = report_lv40["preview"]
	# Kiểm tra: khi chưa confirm, chỉ số thật vẫn là Lv.40 chưa cộng (15 + 39*1 = 54), còn preview = 54 + 80*4 + 20*2.8 = 430!
	_assert_near(cur_snap.physical_damage, 54.0, 0.01, "Trước khi confirm_allocation(), chỉ số thật giữ nguyên 54.0")
	_assert_near(prv_snap.physical_damage, 430.0, 0.01, "Preview 100 STR tại Lv.40 tính chuẩn Soft Cap: 54 + 320 + 56 = 430.0")

	hero.confirm_allocation()
	_assert_near(hero.final_stats.physical_damage, 430.0, 0.01, "Sau confirm_allocation(), Physical Damage thật = 430.0 (còn dư 17 điểm)")
	_assert_true(hero.available_points == 17, "Điểm khả dụng sau khi xác nhận 100 điểm còn đúng 17 điểm")
	_assert_near(hero.base_layer.base_phys_dmg, 15.0, 0.001, "BaseStats gốc (15.0) hoàn toàn bất biến sau khi cộng điểm")

	# ------------------------------------------------------------------------
	# GIAI ĐOẠN 3: LEVEL 80 (MAX LEVEL = 237 ĐIỂM) — TANK VS DPS, TRẦN SPD 70, TẨY ĐIỂM
	# ------------------------------------------------------------------------
	print("\n--- [GIAI ĐOẠN 3] LEVEL 80 (237 ĐIỂM): TANK VS DPS, HARD CAP SPD 70 & TẨY ĐIỂM ---")

	# Kiểm tra chặn vượt MAX_LEVEL = 80
	var tank := StatSystem.new(1)
	tank.level_up(999)
	_assert_true(tank.level == 80 and tank.available_points == 237, "Chặn trần cấp độ tối đa đúng MAX_LEVEL = 80 (237 điểm)")

	# Xây dựng Nhân vật TANK: 120 HP / 80 DEF / 37 SPD (Tổng = 237 điểm)
	tank.current_hp = 500.0 # Giả lập nhân vật đang mất máu trước khi cộng điểm HP
	var hp_before_alloc: float = tank.current_hp
	var max_hp_before_alloc: float = tank.final_stats.max_hp # 940.0 ở Lv.80 chưa cộng điểm
	tank.add_pending_point(Config.StatType.HP, 120)
	tank.add_pending_point(Config.StatType.DEF, 80)
	tank.add_pending_point(Config.StatType.SPD, 37)
	tank.confirm_allocation()

	# Kiểm tra tự động cộng phần chênh lệch MaxHP tăng thêm (+2700) vào current_hp (500 + 2700 = 3200)
	var expected_hp_gain: float = tank.final_stats.max_hp - max_hp_before_alloc
	_assert_near(expected_hp_gain, 2700.0, 0.01, "120 điểm HP (80*25 + 40*17.5) tăng đúng +2700 MaxHP (Tổng 3640 MaxHP)")
	_assert_near(tank.current_hp, hp_before_alloc + expected_hp_gain, 0.01, "Tự động cộng phần chênh lệch MaxHP (+2700) vào current_hp (500 -> 3200)")

	# Xây dựng Nhân vật DPS: 150 STR / 50 HP / 37 SPD (Tổng = 237 điểm)
	var dps := StatSystem.new(80)
	dps.add_pending_point(Config.StatType.STR, 150)
	dps.add_pending_point(Config.StatType.HP, 50)
	dps.add_pending_point(Config.StatType.SPD, 37)
	# Kiểm tra điểm STR tiếp theo (thứ 151) rơi vào Soft Cap tầng 3 (40% = +1.60)
	_assert_near(dps.get_next_point_gain(Config.StatType.STR, true), 1.60, 0.001, "Điểm STR thứ 151 rơi vào Soft Cap 40% = +1.60 ST Vật lý")
	dps.confirm_allocation()

	print("  [TANK Lv.80 (120 HP / 80 DEF / 37 SPD)]: %s" % str(tank.final_stats.to_summary_dict()))
	print("  [DPS  Lv.80 (150 STR / 50 HP / 37 SPD)]: %s" % str(dps.final_stats.to_summary_dict()))

	# So sánh sát thương thực nhận trước đòn đánh gốc 1000 Vật lý & 1000 Phép
	var raw_hit: float = 1000.0
	var tank_phys_taken: float = tank.calculate_incoming_physical_damage(raw_hit)
	var dps_phys_taken: float = dps.calculate_incoming_physical_damage(raw_hit)
	var tank_magic_taken: float = tank.calculate_incoming_magic_damage(raw_hit)
	var dps_magic_taken: float = dps.calculate_incoming_magic_damage(raw_hit)

	print("  -> Đòn 1000 Vật lý: TANK nhận %.2f dmg (Giáp %.0f)  vs  DPS nhận %.2f dmg (Giáp %.0f)" % [
		tank_phys_taken, tank.final_stats.armor, dps_phys_taken, dps.final_stats.armor
	])
	print("  -> Đòn 1000 Phép  : TANK nhận %.2f dmg (Kháng %.1f) vs  DPS nhận %.2f dmg (Kháng %.1f)" % [
		tank_magic_taken, tank.final_stats.magic_resist, dps_magic_taken, dps.final_stats.magic_resist
	])
	_assert_near(tank_phys_taken, 1000.0 * (300.0 / (300.0 + 569.0)), 0.02, "Công thức giảm ST Vật lý của Tank (Armor=569) chính xác")
	_assert_near(tank_magic_taken, 1000.0 * (300.0 / (300.0 + 569.0 * 0.4)), 0.02, "Công thức giảm ST Phép 40% hiệu quả Giáp của Tank chính xác")
	_assert_true(tank_phys_taken < dps_phys_taken * 0.5, "Tank nhận ít hơn một nửa sát thương vật lý so với DPS")

	# Kiểm tra Tẩy điểm (reset_all_stats) trên Tank: hoàn đủ 237 điểm & kẹp current_hp từ 3200 về 940 MaxHP gốc Lv.80!
	var refunded: int = tank.reset_all_stats()
	_assert_true(refunded == 237 and tank.available_points == 237, "Tẩy điểm hoàn trả đủ 237/237 điểm ở Lv.80")
	_assert_near(tank.final_stats.max_hp, 940.0, 0.01, "Sau tẩy điểm, MaxHP Lv.80 về đúng 940.0")
	_assert_near(tank.current_hp, 940.0, 0.01, "Sau tẩy điểm, current_hp (3200) được kẹp an toàn về MaxHP mới (940.0)")

	# Kiểm tra chặn trần cứng Hard Cap 70 điểm của SPD (+50% tốc độ gốc = 300.0)
	var spd_added: int = tank.add_pending_point(Config.StatType.SPD, 120) # Thử cố cộng lố 120 điểm vào SPD
	var extra_try: int = tank.add_pending_point(Config.StatType.SPD, 10)  # Cố bấm cộng thêm +10 lần nữa
	_assert_true(spd_added == 70 and extra_try == 0, "Chặn cứng SPD tại đúng Hard Cap 70 điểm (không cho cộng điểm thứ 71)")
	_assert_near(tank.get_next_point_gain(Config.StatType.SPD, true), 0.0, 0.001, "Tại 70 điểm SPD, get_next_point_gain(SPD) trả về 0.0")
	tank.confirm_allocation()
	_assert_near(tank.final_stats.move_speed, 300.0, 0.01, "70 điểm SPD đạt đúng trần +50% tốc độ gốc (200 -> 300.0)")
	_assert_true(tank.available_points == 237 - 70, "Số điểm còn lại giữ nguyên 167 điểm sau khi bị kẹp trần SPD")

	# Kiểm tra Save / Load JSON chống sửa file save hack chỉ số
	var saved_json: String = dps.to_save_json()
	_assert_true(not saved_json.contains("physical_damage"), "File Save JSON chỉ lưu level/points, không lưu FinalStats")
	var loaded_dps := StatSystem.new(1)
	var load_ok: bool = loaded_dps.load_from_json(saved_json)
	_assert_true(load_ok and loaded_dps.level == 80, "Load Save JSON thành công ở Lv.80")
	_assert_near(loaded_dps.final_stats.physical_damage, dps.final_stats.physical_damage, 0.01, "Load Save tự tính lại FinalStats khớp 100% (610.0 Phys DMG)")

	print("\n============================================================================")
	print("KẾT QUẢ CUỐI CÙNG: FAILURES = %d" % _failures)
	print("============================================================================")
	quit(0 if _failures == 0 else 1)
