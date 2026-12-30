extends RefCounted
class_name CharacterStatSystem

const Config = preload("res://scripts/gameplay/Stats/StatConfig.gd")
const Models = preload("res://scripts/gameplay/Stats/StatDataModels.gd")

## ============================================================================
## HỆ THỐNG CỘNG ĐIỂM CHỈ SỐ TRUNG TÂM (80 CẤP ĐỘ — TÁCH BIỆT LOGIC & UI)
## ============================================================================
## Mọi thay đổi (lên cấp, xác nhận cộng điểm, mặc đồ/buff, tẩy điểm, load save)
## đều bắt buộc đi qua hàm trung tâm `recalculate_stats()` theo đúng công thức:
##   Final = (Base + (Level - 1) * Growth + SoftCappedStatBonus + FlatBonus) * (1 + PercentBonus)

signal level_changed(old_level: int, new_level: int, available_points: int)
signal pending_points_changed(pending_dict: Dictionary, remaining_preview_points: int)
signal stats_recalculated(final_stats: RefCounted)
signal stats_reset(refunded_points: int)

# 4 lớp dữ liệu độc lập — tuyệt đối không ghi đè vào base_layer
var base_layer: Models.BaseStatsLayer = Models.BaseStatsLayer.new()
var allocated_layer: Models.AllocatedPointsLayer = Models.AllocatedPointsLayer.new()
var pending_layer: Models.AllocatedPointsLayer = Models.AllocatedPointsLayer.new()
var bonus_layer: Models.BonusStatsLayer = Models.BonusStatsLayer.new()

# Trạng thái tiến trình nhân vật
var level: int = Config.MIN_LEVEL
var available_points: int = 0
var final_stats: Models.ComputedStatsSnapshot = Models.ComputedStatsSnapshot.new()
var current_hp: float = Config.BASE_HP
var current_mp: float = Config.BASE_MANA


func _init(initial_level: int = 1) -> void:
	level = clampi(initial_level, Config.MIN_LEVEL, Config.MAX_LEVEL)
	available_points = (level - 1) * Config.POINTS_PER_LEVEL
	recalculate_stats(false)
	current_hp = final_stats.max_hp
	current_mp = final_stats.max_mana


# ============================================================================
# 1. HÀM TÍNH TOÁN TRUNG TÂM (CENTRAL STAT PIPELINE)
# ============================================================================

## Tính toán một Snapshot bất biến cho bất kỳ bộ điểm nào (dùng chung cho cả Final thật & Preview)
func compute_snapshot_for(points_source: Models.AllocatedPointsLayer, target_level: int = -1) -> Models.ComputedStatsSnapshot:
	var lv: int = level if target_level < 1 else clampi(target_level, Config.MIN_LEVEL, Config.MAX_LEVEL)
	var lv_steps: float = float(lv - 1)

	var hp_pts: int = points_source.get_points(Config.StatType.HP)
	var str_pts: int = points_source.get_points(Config.StatType.STR)
	var int_pts: int = points_source.get_points(Config.StatType.INT)
	var def_pts: int = points_source.get_points(Config.StatType.DEF)
	var spd_pts: int = mini(points_source.get_points(Config.StatType.SPD), Config.SPD_HARD_CAP_POINTS)

	# Lượng chỉ số cộng từ điểm tiềm năng sau khi qua Piecewise Soft Cap / SPD Tiered Scaling
	var hp_from_pts: float = Config.calculate_soft_capped_value(hp_pts, Config.GAIN_HP_PER_POINT)
	var str_from_pts: float = Config.calculate_soft_capped_value(str_pts, Config.GAIN_STR_PHYS_PER_POINT)
	var int_dmg_from_pts: float = Config.calculate_soft_capped_value(int_pts, Config.GAIN_INT_MAGIC_PER_POINT)
	var int_mana_from_pts: float = Config.calculate_soft_capped_value(int_pts, Config.GAIN_INT_MANA_PER_POINT)
	var def_from_pts: float = Config.calculate_soft_capped_value(def_pts, Config.GAIN_DEF_ARMOR_PER_POINT)
	var spd_from_pts: float = Config.calculate_spd_flat_from_points(spd_pts, base_layer.base_move_speed)

	# Công thức trung tâm bắt buộc:
	# Final = (Base + (Level - 1) * Growth + SoftCappedStatBonus + FlatBonus) * (1 + PercentBonus)
	var snap := Models.ComputedStatsSnapshot.new()
	snap.level = lv

	snap.max_hp = _eval_final_formula(
		base_layer.base_hp, lv_steps * base_layer.growth_hp, hp_from_pts,
		bonus_layer.get_flat("max_hp"), bonus_layer.get_percent("max_hp")
	)
	snap.max_mana = _eval_final_formula(
		base_layer.base_mana, lv_steps * base_layer.growth_mana, int_mana_from_pts,
		bonus_layer.get_flat("max_mana"), bonus_layer.get_percent("max_mana")
	)
	snap.physical_damage = _eval_final_formula(
		base_layer.base_phys_dmg, lv_steps * base_layer.growth_phys_dmg, str_from_pts,
		bonus_layer.get_flat("phys_dmg"), bonus_layer.get_percent("phys_dmg")
	)
	snap.magic_damage = _eval_final_formula(
		base_layer.base_magic_dmg, lv_steps * base_layer.growth_magic_dmg, int_dmg_from_pts,
		bonus_layer.get_flat("magic_dmg"), bonus_layer.get_percent("magic_dmg")
	)
	snap.armor = _eval_final_formula(
		base_layer.base_armor, lv_steps * base_layer.growth_armor, def_from_pts,
		bonus_layer.get_flat("armor"), bonus_layer.get_percent("armor")
	)
	snap.move_speed = _eval_final_formula(
		base_layer.base_move_speed, lv_steps * base_layer.growth_move_speed, spd_from_pts,
		bonus_layer.get_flat("move_speed"), bonus_layer.get_percent("move_speed")
	)

	snap.spd_bonus_pct = Config.calculate_spd_bonus_percent(spd_pts)
	snap.magic_resist = maxf(0.0, snap.armor) * Config.ARMOR_TO_MAGIC_RESIST_RATIO
	snap.phys_damage_reduction_pct = 1.0 - (Config.ARMOR_MITIGATION_K / (Config.ARMOR_MITIGATION_K + maxf(0.0, snap.armor)))
	snap.magic_damage_reduction_pct = 1.0 - (Config.ARMOR_MITIGATION_K / (Config.ARMOR_MITIGATION_K + snap.magic_resist))
	return snap


static func _eval_final_formula(base_val: float, growth_val: float, soft_capped_pts_val: float, flat_b: float, pct_b: float) -> float:
	var raw_sum: float = base_val + growth_val + soft_capped_pts_val + flat_b
	return maxf(0.0, raw_sum * maxf(0.0, 1.0 + pct_b))


## Hàm trung tâm cập nhật `final_stats` thật của nhân vật và đồng bộ `current_hp` / `current_mp`
func recalculate_stats(add_max_delta_to_current: bool = true) -> Models.ComputedStatsSnapshot:
	var old_max_hp: float = final_stats.max_hp
	var old_max_mp: float = final_stats.max_mana

	final_stats = compute_snapshot_for(allocated_layer, level)

	if add_max_delta_to_current:
		var hp_diff: float = final_stats.max_hp - old_max_hp
		if hp_diff > 0.0 and current_hp > 0.0:
			current_hp += hp_diff
		var mp_diff: float = final_stats.max_mana - old_max_mp
		if mp_diff > 0.0:
			current_mp += mp_diff

	# Luôn kẹp current_hp / current_mp không vượt quá MaxHP / MaxMana mới
	current_hp = clampf(current_hp, 0.0, final_stats.max_hp)
	current_mp = clampf(current_mp, 0.0, final_stats.max_mana)

	stats_recalculated.emit(final_stats)
	return final_stats


# ============================================================================
# 2. LÊN CẤP & TÍNH LƯỢNG CHỈ SỐ CỦA ĐIỂM TIẾP THEO (UI SOFT-CAP PREVIEW)
# ============================================================================

func level_up(levels_to_add: int = 1) -> int:
	if levels_to_add <= 0 or level >= Config.MAX_LEVEL:
		return 0
	var old_lv: int = level
	var actual_gain: int = mini(levels_to_add, Config.MAX_LEVEL - level)
	level += actual_gain
	available_points += actual_gain * Config.POINTS_PER_LEVEL
	recalculate_stats(true)
	level_changed.emit(old_lv, level, available_points)
	return actual_gain


func set_level_for_simulation(target_level: int) -> void:
	var clamped_lv: int = clampi(target_level, Config.MIN_LEVEL, Config.MAX_LEVEL)
	var old_lv: int = level
	allocated_layer.clear_all()
	pending_layer.clear_all()
	level = clamped_lv
	available_points = (level - 1) * Config.POINTS_PER_LEVEL
	recalculate_stats(false)
	current_hp = final_stats.max_hp
	current_mp = final_stats.max_mana
	level_changed.emit(old_lv, level, available_points)


## Trả về chính xác lượng chỉ số chính nhận thêm nếu cộng thêm 1 điểm tiếp theo vào `stat_type`
## (Có nhân cả `(1 + PercentBonus)` thực tế để UI hiển thị con số chính xác tuyệt đối!)
func get_next_point_gain(stat_type: int, include_pending: bool = true) -> float:
	var cur_pts: int = allocated_layer.get_points(stat_type)
	if include_pending:
		cur_pts += pending_layer.get_points(stat_type)

	if stat_type == Config.StatType.SPD:
		if cur_pts >= Config.SPD_HARD_CAP_POINTS:
			return 0.0
		var cur_spd: float = Config.calculate_spd_flat_from_points(cur_pts, base_layer.base_move_speed)
		var nxt_spd: float = Config.calculate_spd_flat_from_points(cur_pts + 1, base_layer.base_move_speed)
		return (nxt_spd - cur_spd) * maxf(0.0, 1.0 + bonus_layer.get_percent("move_speed"))

	var next_pt_num: int = cur_pts + 1
	var mult: float = Config.get_soft_cap_multiplier_for_point(next_pt_num)
	match stat_type:
		Config.StatType.HP:
			return Config.GAIN_HP_PER_POINT * mult * maxf(0.0, 1.0 + bonus_layer.get_percent("max_hp"))
		Config.StatType.STR:
			return Config.GAIN_STR_PHYS_PER_POINT * mult * maxf(0.0, 1.0 + bonus_layer.get_percent("phys_dmg"))
		Config.StatType.INT:
			return Config.GAIN_INT_MAGIC_PER_POINT * mult * maxf(0.0, 1.0 + bonus_layer.get_percent("magic_dmg"))
		Config.StatType.DEF:
			return Config.GAIN_DEF_ARMOR_PER_POINT * mult * maxf(0.0, 1.0 + bonus_layer.get_percent("armor"))
	return 0.0


## Trả về lượng MaxMana cộng thêm cho điểm INT tiếp theo
func get_next_int_mana_gain(include_pending: bool = true) -> float:
	var cur_pts: int = allocated_layer.get_points(Config.StatType.INT)
	if include_pending:
		cur_pts += pending_layer.get_points(Config.StatType.INT)
	var mult: float = Config.get_soft_cap_multiplier_for_point(cur_pts + 1)
	return Config.GAIN_INT_MANA_PER_POINT * mult * maxf(0.0, 1.0 + bonus_layer.get_percent("max_mana"))


# ============================================================================
# 3. CỘNG NHANH NHIỀU ĐIỂM (+1/+5/+10), XEM TRƯỚC (PREVIEW) & XÁC NHẬN / HỦY
# ============================================================================

func get_remaining_preview_points() -> int:
	return maxi(0, available_points - pending_layer.get_total_allocated())


## Hỗ trợ cộng thử nhanh +1, +5, +10 (hoặc trừ điểm pending khi amount < 0).
## Tự động cắt bớt `amount` nếu vượt quá `available_points` còn lại hoặc chạm Hard Cap 70 điểm của SPD.
func add_pending_point(stat_type: int, amount: int = 1) -> int:
	if amount == 0:
		return 0

	var cur_alloc: int = allocated_layer.get_points(stat_type)
	var cur_pend: int = pending_layer.get_points(stat_type)

	if amount < 0:
		var remove_amt: int = mini(-amount, cur_pend)
		if remove_amt <= 0:
			return 0
		pending_layer.set_points(stat_type, cur_pend - remove_amt)
		_emit_pending_changed()
		return -remove_amt

	var rem_avail: int = get_remaining_preview_points()
	if rem_avail <= 0:
		return 0

	var allowed: int = mini(amount, rem_avail)
	if stat_type == Config.StatType.SPD:
		var room_to_hard_cap: int = maxi(0, Config.SPD_HARD_CAP_POINTS - (cur_alloc + cur_pend))
		allowed = mini(allowed, room_to_hard_cap)

	if allowed <= 0:
		return 0

	pending_layer.set_points(stat_type, cur_pend + allowed)
	_emit_pending_changed()
	return allowed


func _build_combined_preview_layer() -> Models.AllocatedPointsLayer:
	var combined := allocated_layer.duplicate_layer()
	for st in Config.get_all_stat_types():
		combined.set_points(st, allocated_layer.get_points(st) + pending_layer.get_points(st))
	return combined


## Trả về đầy đủ chỉ số `current`, `preview` và cảnh báo trạng thái Soft Cap / Hard Cap cho UI
func get_preview_report() -> Dictionary:
	var combined := _build_combined_preview_layer()
	var preview_snap: Models.ComputedStatsSnapshot = compute_snapshot_for(combined, level)

	var per_stat_info: Dictionary = {}
	for st in Config.get_all_stat_types():
		var total_pts: int = combined.get_points(st)
		var cap_st: int = Config.evaluate_cap_status(st, total_pts)
		var warning_txt: String = ""
		match cap_st:
			Config.CapStatus.SOFT_CAP_70:
				warning_txt = "Tầng 2 (+0.5%/đ)" if st == Config.StatType.SPD else "Soft Cap 70% (>80đ)"
			Config.CapStatus.SOFT_CAP_40:
				warning_txt = "Soft Cap 40% (>150đ)"
			Config.CapStatus.HARD_CAP_MAX:
				warning_txt = "ĐÃ CHẠM TRẦN CỨNG (70/70đ = +50%)"
		per_stat_info[st] = {
			"allocated": allocated_layer.get_points(st),
			"pending": pending_layer.get_points(st),
			"total_preview": total_pts,
			"next_gain": get_next_point_gain(st, true),
			"cap_status": cap_st,
			"warning": warning_txt,
		}

	return {
		"current": final_stats,
		"preview": preview_snap,
		"remaining_points": get_remaining_preview_points(),
		"has_pending": pending_layer.get_total_allocated() > 0,
		"per_stat": per_stat_info,
	}


## Chính thức xác nhận cộng điểm từ `pending_layer` vào `allocated_layer`
func confirm_allocation() -> bool:
	var total_pend: int = pending_layer.get_total_allocated()
	if total_pend <= 0 or total_pend > available_points:
		return false

	for st in Config.get_all_stat_types():
		var p: int = pending_layer.get_points(st)
		if p > 0:
			allocated_layer.add_points(st, p)

	available_points -= total_pend
	pending_layer.clear_all()
	recalculate_stats(true) # Tự động cộng phần chênh lệch MaxHP / MaxMana mới vào current_hp / current_mp!
	_emit_pending_changed()
	return true


## Hoàn tác toàn bộ điểm cộng thử chưa xác nhận
func cancel_allocation() -> void:
	if pending_layer.get_total_allocated() == 0:
		return
	pending_layer.clear_all()
	_emit_pending_changed()


func _emit_pending_changed() -> void:
	pending_points_changed.emit(pending_layer.to_serializable_dict(), get_remaining_preview_points())


# ============================================================================
# 4. TẨY ĐIỂM (RESET ALL STATS) & GIẢM SÁT THƯƠNG CHIẾN ĐẤU
# ============================================================================

## Hoàn trả 100% điểm đã cộng về `available_points`, tính lại `FinalStats`,
## và kẹp `current_hp` / `current_mp` không vượt quá `MaxHP` / `MaxMP` mới.
func reset_all_stats() -> int:
	pending_layer.clear_all()
	var refunded: int = allocated_layer.get_total_allocated()
	allocated_layer.clear_all()
	available_points += refunded
	# Ràng buộc chống lệch tổng điểm tối đa theo cấp hiện tại
	var max_for_lv: int = (level - 1) * Config.POINTS_PER_LEVEL
	available_points = mini(available_points, max_for_lv)

	recalculate_stats(false) # false => chỉ kẹp current_hp <= MaxHP mới, không cộng bù
	_emit_pending_changed()
	stats_reset.emit(refunded)
	return refunded


func calculate_incoming_physical_damage(raw_dmg: float) -> float:
	return Config.calculate_physical_damage_taken(raw_dmg, final_stats.armor)


func calculate_incoming_magic_damage(raw_dmg: float) -> float:
	return Config.calculate_magic_damage_taken(raw_dmg, final_stats.armor)


# ============================================================================
# 5. SAVE / LOAD (ANTI-HACK SERIALIZATION)
# ============================================================================
## Chỉ lưu `level`, `available_points`, `allocated_points`.
## Tuyệt đối KHÔNG lưu `final_stats` vào file save; khi load tự kiểm tra trần điểm hợp lệ
## theo cấp độ và gọi `recalculate_stats()` từ đầu để chống sửa file save hack chỉ số!

func to_save_dict() -> Dictionary:
	return {
		"schema_version": 1,
		"level": level,
		"available_points": available_points,
		"allocated_points": allocated_layer.to_serializable_dict(),
	}


func to_save_json() -> String:
	return JSON.stringify(to_save_dict(), "\t")


func load_from_dict(data: Dictionary) -> bool:
	if not data.has("level") or not data.has("allocated_points"):
		return false

	pending_layer.clear_all()
	level = clampi(int(data.get("level", 1)), Config.MIN_LEVEL, Config.MAX_LEVEL)
	var max_legal_points: int = (level - 1) * Config.POINTS_PER_LEVEL

	var raw_alloc: Variant = data.get("allocated_points", {})
	if raw_alloc is Dictionary:
		allocated_layer.load_from_serializable_dict(raw_alloc as Dictionary)
	else:
		allocated_layer.clear_all()

	# Chống hack sửa file save vượt quá tổng điểm tối đa của cấp hiện tại
	var spent: int = allocated_layer.get_total_allocated()
	if spent > max_legal_points:
		allocated_layer.clear_all()
		spent = 0
	var saved_avail: int = maxi(0, int(data.get("available_points", max_legal_points - spent)))
	available_points = mini(saved_avail, max_legal_points - spent)

	recalculate_stats(false)
	current_hp = final_stats.max_hp
	current_mp = final_stats.max_mana
	_emit_pending_changed()
	return true


func load_from_json(json_str: String) -> bool:
	var parsed: Variant = JSON.parse_string(json_str)
	if not (parsed is Dictionary):
		return false
	return load_from_dict(parsed as Dictionary)
