extends Resource
class_name StatusEffect

## ============================================================================
## TÀI NGUYÊN HIỆU ỨNG TRẠNG THÁI (STATUS EFFECT RESOURCE — 7 HIỆU ỨNG CHUẨN)
## ============================================================================
## 1. BURN        — Thiêu đốt: sát thương phép theo giây, cộng dồn tối đa 3 tầng.
## 2. BLEED       — Chảy máu: sát thương vật lý theo giây dựa trên % MaxHP mục tiêu.
## 3. SLOW        — Làm chậm: giảm % SPD qua lớp PercentBonus, không cộng dồn, làm mới thời gian.
## 4. STUN        — Choáng: ngắt hành động/cast chiêu, khóa di chuyển trong duration.
## 5. ARMOR_BREAK — Phá giáp: giảm 30% Giáp tổng trong duration qua lớp PercentBonus.
## 6. SHIELD      — Khiên chắn: hấp thụ sát thương trước khi trừ vào current_hp.
## 7. CURSE       — Nguyền rủa: giảm 50% hiệu quả hồi máu nhận vào.

enum EffectType {
	BURN = 0,
	BLEED = 1,
	SLOW = 2,
	STUN = 3,
	ARMOR_BREAK = 4,
	SHIELD = 5,
	CURSE = 6,
}

@export var id: String = ""
@export var effect_type: EffectType = EffectType.BURN
@export var display_name: String = ""
@export var duration: float = 4.0
@export var tick_interval: float = 1.0
## Ý nghĩa của `magnitude` theo từng loại hiệu ứng:
## - BURN: Sát thương phép cơ bản mỗi giây mỗi tầng (cộng dồn tối đa 3 tầng).
## - BLEED: Tỷ lệ % MaxHP sát thương vật lý mỗi giây (VD: 0.035 = 3.5% MaxHP/giây).
## - SLOW: Tỷ lệ giảm tốc độ chạy (VD: 0.35 = -35% SPD qua PercentBonus).
## - STUN: Không cần độ lớn (khóa hành động suốt `duration`).
## - ARMOR_BREAK: Tỷ lệ giảm Giáp tổng (mặc định 0.30 = -30% Giáp).
## - SHIELD: Lượng máu lá chắn hấp thụ sát thương (có thể cộng thêm từ % chỉ số khi tạo).
## - CURSE: Tỷ lệ giảm hồi máu nhận vào (mặc định 0.50 = -50% hồi máu).
@export var magnitude: float = 0.0
@export var max_stacks: int = 1
@export var icon_glyph: String = "✦"
@export var accent_color: Color = Color(1.0, 0.5, 0.2)


func duplicate_effect(override_magnitude: float = -1.0, override_duration: float = -1.0) -> Resource:
	var copy: Variant = (get_script() as GDScript).new()
	copy.id = id
	copy.effect_type = effect_type
	copy.display_name = display_name
	copy.duration = duration if override_duration <= 0.0 else override_duration
	copy.tick_interval = tick_interval
	copy.magnitude = magnitude if override_magnitude < 0.0 else override_magnitude
	copy.max_stacks = max_stacks
	copy.icon_glyph = icon_glyph
	copy.accent_color = accent_color
	return copy


static func get_type_key(etype: int) -> String:
	match etype:
		EffectType.BURN: return "BURN"
		EffectType.BLEED: return "BLEED"
		EffectType.SLOW: return "SLOW"
		EffectType.STUN: return "STUN"
		EffectType.ARMOR_BREAK: return "ARMOR_BREAK"
		EffectType.SHIELD: return "SHIELD"
		EffectType.CURSE: return "CURSE"
	return "UNKNOWN"


static func create_burn(dps_per_stack: float = 22.0, dur: float = 4.0) -> Resource:
	var e := new()
	e.id = "status_burn"
	e.effect_type = EffectType.BURN
	e.display_name = "Thiêu Đốt"
	e.duration = dur
	e.tick_interval = 1.0
	e.magnitude = maxf(1.0, dps_per_stack)
	e.max_stacks = 3
	e.icon_glyph = "🔥"
	e.accent_color = Color(1.0, 0.42, 0.12)
	return e


static func create_bleed(max_hp_pct_per_sec: float = 0.035, dur: float = 4.0) -> Resource:
	var e := new()
	e.id = "status_bleed"
	e.effect_type = EffectType.BLEED
	e.display_name = "Chảy Máu"
	e.duration = dur
	e.tick_interval = 1.0
	e.magnitude = clampf(max_hp_pct_per_sec, 0.005, 0.25)
	e.max_stacks = 1
	e.icon_glyph = "🩸"
	e.accent_color = Color(0.92, 0.14, 0.22)
	return e


static func create_slow(slow_ratio: float = 0.35, dur: float = 3.5) -> Resource:
	var e := new()
	e.id = "status_slow"
	e.effect_type = EffectType.SLOW
	e.display_name = "Làm Chậm"
	e.duration = dur
	e.tick_interval = 0.0
	e.magnitude = clampf(slow_ratio, 0.05, 0.80)
	e.max_stacks = 1
	e.icon_glyph = "❄️"
	e.accent_color = Color(0.32, 0.84, 1.0)
	return e


static func create_stun(dur: float = 1.5) -> Resource:
	var e := new()
	e.id = "status_stun"
	e.effect_type = EffectType.STUN
	e.display_name = "Choáng"
	e.duration = maxf(0.15, dur)
	e.tick_interval = 0.0
	e.magnitude = 1.0
	e.max_stacks = 1
	e.icon_glyph = "💫"
	e.accent_color = Color(1.0, 0.90, 0.24)
	return e


static func create_armor_break(armor_reduce_ratio: float = 0.30, dur: float = 5.0) -> Resource:
	var e := new()
	e.id = "status_armor_break"
	e.effect_type = EffectType.ARMOR_BREAK
	e.display_name = "Phá Giáp"
	e.duration = dur
	e.tick_interval = 0.0
	e.magnitude = clampf(armor_reduce_ratio, 0.05, 0.75)
	e.max_stacks = 1
	e.icon_glyph = "💔"
	e.accent_color = Color(1.0, 0.56, 0.26)
	return e


static func create_shield(shield_amount: float = 120.0, dur: float = 6.0) -> Resource:
	var e := new()
	e.id = "status_shield"
	e.effect_type = EffectType.SHIELD
	e.display_name = "Khiên Chắn"
	e.duration = dur
	e.tick_interval = 0.0
	e.magnitude = maxf(1.0, shield_amount)
	e.max_stacks = 1
	e.icon_glyph = "🛡️"
	e.accent_color = Color(0.36, 0.92, 1.0)
	return e


static func create_curse(heal_reduce_ratio: float = 0.50, dur: float = 5.0) -> Resource:
	var e := new()
	e.id = "status_curse"
	e.effect_type = EffectType.CURSE
	e.display_name = "Nguyền Rủa"
	e.duration = dur
	e.tick_interval = 0.0
	e.magnitude = clampf(heal_reduce_ratio, 0.10, 0.90)
	e.max_stacks = 1
	e.icon_glyph = "☠️"
	e.accent_color = Color(0.76, 0.34, 1.0)
	return e
