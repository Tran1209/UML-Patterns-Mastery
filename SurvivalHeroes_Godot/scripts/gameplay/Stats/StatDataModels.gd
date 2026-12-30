extends RefCounted
class_name StatDataModels

const Config = preload("res://scripts/gameplay/Stats/StatConfig.gd")

## ============================================================================
## TÁCH BIỆT 3 LỚP DỮ LIỆU CÒN LẠI (Base+Growth, AllocatedPoints, BonusStats)
## + Snapshot Đầu Ra Bất Biến (ComputedStatsSnapshot)
## ============================================================================
## Đảm bảo tuyệt đối KHÔNG cộng dồn điểm nâng cấp làm biến đổi chỉ số gốc.


## LỚP 1: BaseStats (chỉ số cố định ở Level 1) + PerLevelGrowth (tự tăng theo Level - 1)
class BaseStatsLayer extends RefCounted:
	var base_hp: float = Config.BASE_HP
	var base_mana: float = Config.BASE_MANA
	var base_phys_dmg: float = Config.BASE_STR_PHYS_DMG
	var base_magic_dmg: float = Config.BASE_INT_MAGIC_DMG
	var base_armor: float = Config.BASE_DEF_ARMOR
	var base_move_speed: float = Config.BASE_MOVE_SPEED

	var growth_hp: float = Config.GROWTH_HP_PER_LEVEL
	var growth_mana: float = Config.GROWTH_MANA_PER_LEVEL
	var growth_phys_dmg: float = Config.GROWTH_STR_PER_LEVEL
	var growth_magic_dmg: float = Config.GROWTH_INT_PER_LEVEL
	var growth_armor: float = Config.GROWTH_DEF_PER_LEVEL
	var growth_move_speed: float = Config.GROWTH_SPD_PER_LEVEL


## LỚP 2: AllocatedPoints — Lưu thuần số điểm nguyên người chơi đã phân bổ (tối đa 237 điểm ở Lv.80)
class AllocatedPointsLayer extends RefCounted:
	var points: Dictionary = {
		Config.StatType.HP: 0,
		Config.StatType.STR: 0,
		Config.StatType.INT: 0,
		Config.StatType.DEF: 0,
		Config.StatType.SPD: 0,
	}

	func get_points(stat_type: int) -> int:
		return int(points.get(stat_type, 0))

	func set_points(stat_type: int, val: int) -> void:
		var clamped: int = maxi(0, val)
		if stat_type == Config.StatType.SPD:
			clamped = mini(clamped, Config.SPD_HARD_CAP_POINTS)
		points[stat_type] = clamped

	func add_points(stat_type: int, delta: int) -> void:
		set_points(stat_type, get_points(stat_type) + delta)

	func get_total_allocated() -> int:
		var total: int = 0
		for st in Config.get_all_stat_types():
			total += get_points(st)
		return total

	func clear_all() -> void:
		for st in Config.get_all_stat_types():
			points[st] = 0

	func duplicate_layer() -> AllocatedPointsLayer:
		var copy := AllocatedPointsLayer.new()
		for st in Config.get_all_stat_types():
			copy.set_points(st, get_points(st))
		return copy

	func to_serializable_dict() -> Dictionary:
		var out: Dictionary = {}
		for st in Config.get_all_stat_types():
			out[Config.get_stat_key(st)] = get_points(st)
		return out

	func load_from_serializable_dict(raw: Dictionary) -> void:
		clear_all()
		for st in Config.get_all_stat_types():
			var k: String = Config.get_stat_key(st)
			if raw.has(k):
				set_points(st, int(raw[k]))


## LỚP 3: BonusStats — Chỉ số cộng thêm từ Trang bị / Bùa Boss / Buff (tách riêng FlatBonus & PercentBonus)
## Khóa hỗ trợ: "max_hp", "max_mana", "phys_dmg", "magic_dmg", "armor", "move_speed"
class BonusStatsLayer extends RefCounted:
	var flat_bonus: Dictionary = {
		"max_hp": 0.0,
		"max_mana": 0.0,
		"phys_dmg": 0.0,
		"magic_dmg": 0.0,
		"armor": 0.0,
		"move_speed": 0.0,
	}
	var percent_bonus: Dictionary = {
		"max_hp": 0.0,
		"max_mana": 0.0,
		"phys_dmg": 0.0,
		"magic_dmg": 0.0,
		"armor": 0.0,
		"move_speed": 0.0,
	}

	func set_flat(stat_field: String, value: float) -> void:
		flat_bonus[stat_field] = value

	func add_flat(stat_field: String, delta: float) -> void:
		flat_bonus[stat_field] = float(flat_bonus.get(stat_field, 0.0)) + delta

	func get_flat(stat_field: String) -> float:
		return float(flat_bonus.get(stat_field, 0.0))

	func set_percent(stat_field: String, value: float) -> void:
		percent_bonus[stat_field] = value

	func add_percent(stat_field: String, delta: float) -> void:
		percent_bonus[stat_field] = float(percent_bonus.get(stat_field, 0.0)) + delta

	func get_percent(stat_field: String) -> float:
		return float(percent_bonus.get(stat_field, 0.0))

	func clear_all() -> void:
		for k in flat_bonus.keys():
			flat_bonus[k] = 0.0
		for k in percent_bonus.keys():
			percent_bonus[k] = 0.0


## Kết quả đầu ra sau khi qua hàm trung tâm `recalculate_stats()` (Dùng cho cả Current và Preview)
class ComputedStatsSnapshot extends RefCounted:
	var level: int = 1
	var max_hp: float = Config.BASE_HP
	var max_mana: float = Config.BASE_MANA
	var physical_damage: float = Config.BASE_STR_PHYS_DMG
	var magic_damage: float = Config.BASE_INT_MAGIC_DMG
	var armor: float = Config.BASE_DEF_ARMOR
	var magic_resist: float = Config.BASE_DEF_ARMOR * Config.ARMOR_TO_MAGIC_RESIST_RATIO
	var move_speed: float = Config.BASE_MOVE_SPEED
	var spd_bonus_pct: float = 0.0
	var phys_damage_reduction_pct: float = 0.0
	var magic_damage_reduction_pct: float = 0.0

	func to_summary_dict() -> Dictionary:
		return {
			"level": level,
			"max_hp": snappedf(max_hp, 0.01),
			"max_mana": snappedf(max_mana, 0.01),
			"physical_damage": snappedf(physical_damage, 0.01),
			"magic_damage": snappedf(magic_damage, 0.01),
			"armor": snappedf(armor, 0.01),
			"magic_resist": snappedf(magic_resist, 0.01),
			"move_speed": snappedf(move_speed, 0.01),
			"spd_bonus_pct": snappedf(spd_bonus_pct * 100.0, 0.01),
			"phys_reduction_pct": snappedf(phys_damage_reduction_pct * 100.0, 0.01),
			"magic_reduction_pct": snappedf(magic_damage_reduction_pct * 100.0, 0.01),
		}
