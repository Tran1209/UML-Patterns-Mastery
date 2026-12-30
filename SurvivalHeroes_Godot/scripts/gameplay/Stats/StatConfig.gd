extends RefCounted
class_name StatConfig

## ============================================================================
## LỚP 4: StatConfig — Cấu hình tập trung toàn bộ hằng số cân bằng (Max Lv.80)
## ============================================================================
## Chứa toàn bộ hằng số Base, Per-Level Growth, Giá trị mỗi điểm, ngưỡng Piecewise
## Soft Cap (80 / 150), Tiered Scaling + Hard Cap cho SPD (30 / 70), và hằng số Giáp K=300.

enum StatType {
	HP = 0,
	STR = 1,
	INT = 2,
	DEF = 3,
	SPD = 4,
}

enum CapStatus {
	NORMAL_100 = 0,   # 100% hiệu quả (Điểm 1..80, hoặc SPD 1..30)
	SOFT_CAP_70 = 1,  # 70% hiệu quả  (Điểm 81..150, hoặc SPD Tier 2: 31..70 = +0.5%/pt)
	SOFT_CAP_40 = 2,  # 40% hiệu quả  (Điểm 151+)
	HARD_CAP_MAX = 3, # Chạm trần cứng (SPD == 70 điểm = +50% tốc gốc)
}

# Quy tắc cấp độ & điểm tiềm năng
const MIN_LEVEL: int = 1
const MAX_LEVEL: int = 80
const POINTS_PER_LEVEL: int = 3
const MAX_TOTAL_ALLOCATABLE_POINTS: int = (MAX_LEVEL - 1) * POINTS_PER_LEVEL # 79 * 3 = 237 điểm

# Chỉ số gốc tại Level 1 (BaseStats)
const BASE_HP: float = 150.0
const BASE_MANA: float = 80.0
const BASE_STR_PHYS_DMG: float = 15.0
const BASE_INT_MAGIC_DMG: float = 15.0
const BASE_DEF_ARMOR: float = 10.0
const BASE_MOVE_SPEED: float = 200.0 # Tốc độ chuẩn RPG UI (ánh xạ tỷ lệ 1:1 sang tốc độ 3D m/s)

# Chỉ số tự tăng mỗi cấp (PerLevelGrowth nhân với (level - 1))
const GROWTH_HP_PER_LEVEL: float = 10.0
const GROWTH_MANA_PER_LEVEL: float = 5.0
const GROWTH_STR_PER_LEVEL: float = 1.0
const GROWTH_INT_PER_LEVEL: float = 1.0
const GROWTH_DEF_PER_LEVEL: float = 1.0
const GROWTH_SPD_PER_LEVEL: float = 0.0

# Giá trị nhận được cho 1 điểm nâng cấp ở ngưỡng 100% (trước Soft Cap)
const GAIN_HP_PER_POINT: float = 25.0
const GAIN_STR_PHYS_PER_POINT: float = 4.0
const GAIN_INT_MAGIC_PER_POINT: float = 5.0
const GAIN_INT_MANA_PER_POINT: float = 10.0
const GAIN_DEF_ARMOR_PER_POINT: float = 6.0

# Ngưỡng Piecewise Soft Cap cho 4 chỉ số: HP, STR, INT, DEF
const SOFT_CAP_TIER1_MAX_POINTS: int = 80
const SOFT_CAP_TIER2_MAX_POINTS: int = 150
const SOFT_CAP_TIER1_MULT: float = 1.0 # Điểm 1 -> 80:   100% giá trị
const SOFT_CAP_TIER2_MULT: float = 0.7 # Điểm 81 -> 150: 70% giá trị
const SOFT_CAP_TIER3_MULT: float = 0.4 # Điểm 151+:      40% giá trị

# Ngưỡng Tiered Scaling + Hard Cap riêng cho Tốc độ chạy (SPD)
const SPD_TIER1_MAX_POINTS: int = 30
const SPD_HARD_CAP_POINTS: int = 70
const SPD_TIER1_PCT_PER_POINT: float = 0.010 # Điểm 1 -> 30:  +1.0% tốc gốc / điểm (tối đa +30%)
const SPD_TIER2_PCT_PER_POINT: float = 0.005 # Điểm 31 -> 70: +0.5% tốc gốc / điểm (thêm +20%, tổng +50%)

# Hằng số Giảm sát thương (Armor Mitigation)
const ARMOR_MITIGATION_K: float = 300.0
const ARMOR_TO_MAGIC_RESIST_RATIO: float = 0.40


static func get_stat_key(stat_type: int) -> String:
	match stat_type:
		StatType.HP: return "HP"
		StatType.STR: return "STR"
		StatType.INT: return "INT"
		StatType.DEF: return "DEF"
		StatType.SPD: return "SPD"
	return "UNKNOWN"


static func get_stat_display_name(stat_type: int) -> String:
	match stat_type:
		StatType.HP: return "Sinh Lực (HP)"
		StatType.STR: return "Sức Mạnh (STR)"
		StatType.INT: return "Trí Tuệ (INT)"
		StatType.DEF: return "Phòng Thủ (DEF)"
		StatType.SPD: return "Tốc Độ (SPD)"
	return "Không rõ"


static func get_all_stat_types() -> Array[int]:
	return [StatType.HP, StatType.STR, StatType.INT, StatType.DEF, StatType.SPD]


## Tính tổng giá trị cộng thêm theo Piecewise Soft Cap 3 phân đoạn (áp dụng cho HP, STR, INT, DEF):
##   - Phân đoạn 1 (Điểm 1 -> 80):   số điểm * base_gain * 1.0
##   - Phân đoạn 2 (Điểm 81 -> 150): số điểm * base_gain * 0.7
##   - Phân đoạn 3 (Điểm 151+):      số điểm * base_gain * 0.4
static func calculate_soft_capped_value(points: int, base_gain_per_point: float) -> float:
	if points <= 0:
		return 0.0
	var tier1_pts: int = mini(points, SOFT_CAP_TIER1_MAX_POINTS)
	var tier2_pts: int = clampi(points - SOFT_CAP_TIER1_MAX_POINTS, 0, SOFT_CAP_TIER2_MAX_POINTS - SOFT_CAP_TIER1_MAX_POINTS)
	var tier3_pts: int = maxi(0, points - SOFT_CAP_TIER2_MAX_POINTS)

	var effective_points: float = (
		float(tier1_pts) * SOFT_CAP_TIER1_MULT
		+ float(tier2_pts) * SOFT_CAP_TIER2_MULT
		+ float(tier3_pts) * SOFT_CAP_TIER3_MULT
	)
	return effective_points * base_gain_per_point


## Tính hệ số phần trăm tốc độ cộng thêm từ điểm SPD theo Tiered Scaling + Hard Cap 70 điểm:
##   - Điểm 1 -> 30:  +1.0% / điểm (tối đa +0.30)
##   - Điểm 31 -> 70: +0.5% / điểm (thêm tối đa +0.20)
##   - Trần cứng 70 điểm = +0.50 (+50% tốc độ gốc).
static func calculate_spd_bonus_percent(points: int) -> float:
	var clamped_pts: int = clampi(points, 0, SPD_HARD_CAP_POINTS)
	if clamped_pts <= 0:
		return 0.0
	var tier1_pts: int = mini(clamped_pts, SPD_TIER1_MAX_POINTS)
	var tier2_pts: int = maxi(0, clamped_pts - SPD_TIER1_MAX_POINTS)
	return float(tier1_pts) * SPD_TIER1_PCT_PER_POINT + float(tier2_pts) * SPD_TIER2_PCT_PER_POINT


## Tính lượng tốc độ phẳng tương đương từ điểm SPD để đưa vào công thức trung tâm thống nhất
static func calculate_spd_flat_from_points(points: int, base_speed: float = BASE_MOVE_SPEED) -> float:
	return base_speed * calculate_spd_bonus_percent(points)


## Trả về hệ số hiệu quả (1.0 / 0.7 / 0.4) của điểm thứ `next_point_number` (1-indexed) cho HP/STR/INT/DEF
static func get_soft_cap_multiplier_for_point(next_point_number: int) -> float:
	if next_point_number <= SOFT_CAP_TIER1_MAX_POINTS:
		return SOFT_CAP_TIER1_MULT
	elif next_point_number <= SOFT_CAP_TIER2_MAX_POINTS:
		return SOFT_CAP_TIER2_MULT
	return SOFT_CAP_TIER3_MULT


## Xác định trạng thái Cap hiện tại tại số điểm `current_points` để hiển thị cảnh báo UI
static func evaluate_cap_status(stat_type: int, current_points: int) -> int:
	if stat_type == StatType.SPD:
		if current_points >= SPD_HARD_CAP_POINTS:
			return CapStatus.HARD_CAP_MAX
		elif current_points >= SPD_TIER1_MAX_POINTS:
			return CapStatus.SOFT_CAP_70
		return CapStatus.NORMAL_100

	if current_points >= SOFT_CAP_TIER2_MAX_POINTS:
		return CapStatus.SOFT_CAP_40
	elif current_points >= SOFT_CAP_TIER1_MAX_POINTS:
		return CapStatus.SOFT_CAP_70
	return CapStatus.NORMAL_100


## Công thức giảm sát thương vật lý (Hằng số K = 300):
##   phys_final_dmg = raw_dmg * (300.0 / (300.0 + armor))
static func calculate_physical_damage_taken(raw_dmg: float, armor: float) -> float:
	if raw_dmg <= 0.0:
		return 0.0
	var eff_armor: float = maxf(0.0, armor)
	return raw_dmg * (ARMOR_MITIGATION_K / (ARMOR_MITIGATION_K + eff_armor))


## Công thức giảm sát thương phép (Giáp chỉ có 40% hiệu quả với phép):
##   magic_resist = armor * 0.4
##   magic_final_dmg = raw_dmg * (300.0 / (300.0 + magic_resist))
static func calculate_magic_damage_taken(raw_dmg: float, armor: float) -> float:
	if raw_dmg <= 0.0:
		return 0.0
	var magic_resist: float = maxf(0.0, armor) * ARMOR_TO_MAGIC_RESIST_RATIO
	return raw_dmg * (ARMOR_MITIGATION_K / (ARMOR_MITIGATION_K + magic_resist))
