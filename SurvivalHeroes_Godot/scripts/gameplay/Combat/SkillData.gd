extends Resource
class_name SkillData

const StatusEffectScript = preload("res://scripts/gameplay/Combat/StatusEffect.gd")

## ============================================================================
## TÀI NGUYÊN KỸ NĂNG (SkillData.tres — KẾ THỪA Resource)
## ============================================================================
## Dùng chung cho 3 kỹ năng Tân thủ (Lv.1-19), 4 nhánh Chuyển chức (Lv.20),
## và Kỹ năng Tối thượng Thức tỉnh Ultimate phím [T] (Lv.50).

enum DamageType {
	PHYSICAL = 0,
	MAGIC = 1,
}

enum ScalingStat {
	STR = 0,
	INT = 1,
	HP = 2,
	DEF = 3,
}

enum HitboxShape {
	CONE = 0,
	SPHERE = 1,
	LINE = 2,
	PROJECTILE = 3,
	SELF_BUFF = 4,
	SHADOW_STEP = 5,
}

enum JobBranch {
	NOVICE = 0,
	WARRIOR = 1,  # Đấu Sĩ (STR + HP)
	MAGE = 2,     # Pháp Sư (INT)
	ASSASSIN = 3, # Sát Thủ (STR + SPD)
	GUARDIAN = 4, # Hộ Vệ (HP + DEF)
}

@export var id: String = ""
@export var skill_name: String = ""
@export_multiline var description: String = ""
@export var icon: Texture2D = null
@export var icon_glyph: String = "⚔️"
@export var accent_color: Color = Color(0.35, 0.85, 1.0)

@export var job_branch: JobBranch = JobBranch.NOVICE
## 0 = Phím Q, 1 = Phím E, 2 = Phím R, 3 = Phím T (Ultimate Lv.50), 4 = Nội tại (Passive)
@export var slot_index: int = 0
@export var is_passive: bool = false
@export var unlock_level: int = 1

@export var mana_cost: float = 12.0
@export var cooldown: float = 4.0
@export var cast_time: float = 0.14
@export var damage_type: DamageType = DamageType.PHYSICAL
@export var scaling_stat: ScalingStat = ScalingStat.STR
@export var multiplier: float = 1.5
@export var hitbox_shape: HitboxShape = HitboxShape.SPHERE
@export var applied_status_effect: StatusEffectScript = null
@export var secondary_status_effect: StatusEffectScript = null

# Thông số hình học & cảm giác chiến đấu
@export var range_m: float = 6.0
@export var radius_m: float = 4.5
@export var cone_angle_deg: float = 85.0
@export var line_width_m: float = 2.4
@export var knockback_force: float = 0.0
@export var dash_distance_m: float = 0.0
@export var grant_iframe_sec: float = 0.0

# Hiệu ứng tự buff / tạo khiên / khiêu khích / phản đòn / hút máu
@export var self_shield_stat_ratio: float = 0.0
@export var self_shield_duration: float = 6.0
@export var self_lifesteal_bonus: float = 0.0
@export var self_lifesteal_duration: float = 0.0
@export var self_armor_pct_bonus: float = 0.0
@export var self_armor_duration: float = 0.0
@export var self_reflect_bonus: float = 0.0
@export var self_reflect_duration: float = 0.0
@export var self_heal_max_hp_ratio: float = 0.0
@export var taunt_enemies: bool = false
@export var bonus_crit_chance: float = 0.0

# Chỉ số cho kỹ năng Nội tại (is_passive == true)
@export var passive_crit_bonus: float = 0.0
@export var passive_lifesteal_bonus: float = 0.0
@export var passive_reflect_bonus: float = 0.0
@export var passive_stat_field: String = ""
@export var passive_stat_pct_bonus: float = 0.0


static func get_slot_hotkey(slot: int) -> String:
	match slot:
		0: return "Q"
		1: return "E"
		2: return "R"
		3: return "T"
		4: return "P"
	return "?"


static func get_branch_display_name(branch: int) -> String:
	match branch:
		JobBranch.NOVICE: return "Tân Thủ"
		JobBranch.WARRIOR: return "Đấu Sĩ (STR + HP)"
		JobBranch.MAGE: return "Pháp Sư (INT)"
		JobBranch.ASSASSIN: return "Sát Thủ (STR + SPD)"
		JobBranch.GUARDIAN: return "Hộ Vệ (HP + DEF)"
	return "Tân Thủ"


static func get_scaling_label(sc: int) -> String:
	match sc:
		ScalingStat.STR: return "STR"
		ScalingStat.INT: return "INT"
		ScalingStat.HP: return "HP"
		ScalingStat.DEF: return "DEF"
	return "STR"
