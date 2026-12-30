extends SceneTree

const SkillDataScript = preload("res://scripts/gameplay/Combat/SkillData.gd")
const StatusEffectScript = preload("res://scripts/gameplay/Combat/StatusEffect.gd")

## Script tiện ích sinh toàn bộ 25 file tài nguyên `SkillData.tres` chuẩn Godot 4
## vào thư mục `res://assets/data/skills/` cho Tân thủ + 4 nhánh Chuyển chức + Ultimate Lv.50.

const OUT_DIR := "res://assets/data/skills/"


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	_generate_all()
	print("[GenerateSkillAssets] Đã tạo thành công toàn bộ 25 file SkillData.tres tại %s" % OUT_DIR)
	quit(0)


func _save(res: SkillDataScript, filename: String) -> void:
	var err: Error = ResourceSaver.save(res, OUT_DIR + filename)
	if err != OK:
		push_error("Failed saving %s (err=%d)" % [filename, int(err)])


func _make_skill(cfg: Dictionary) -> SkillDataScript:
	var s := SkillDataScript.new()
	s.id = str(cfg.get("id", ""))
	s.skill_name = str(cfg.get("name", ""))
	s.description = str(cfg.get("desc", ""))
	s.icon_glyph = str(cfg.get("glyph", "⚔️"))
	s.accent_color = cfg.get("color", Color(0.35, 0.85, 1.0)) as Color
	s.job_branch = int(cfg.get("branch", SkillDataScript.JobBranch.NOVICE))
	s.slot_index = int(cfg.get("slot", 0))
	s.is_passive = bool(cfg.get("passive", false))
	s.unlock_level = int(cfg.get("unlock_lv", 1))
	s.mana_cost = float(cfg.get("mp", 12.0))
	s.cooldown = float(cfg.get("cd", 4.0))
	s.cast_time = float(cfg.get("cast", 0.14))
	s.damage_type = int(cfg.get("dtype", SkillDataScript.DamageType.PHYSICAL))
	s.scaling_stat = int(cfg.get("stat", SkillDataScript.ScalingStat.STR))
	s.multiplier = float(cfg.get("mult", 1.5))
	s.hitbox_shape = int(cfg.get("shape", SkillDataScript.HitboxShape.SPHERE))
	s.applied_status_effect = cfg.get("fx1", null)
	s.secondary_status_effect = cfg.get("fx2", null)
	s.range_m = float(cfg.get("range", 6.0))
	s.radius_m = float(cfg.get("radius", 4.5))
	s.cone_angle_deg = float(cfg.get("cone", 85.0))
	s.line_width_m = float(cfg.get("line_w", 2.4))
	s.knockback_force = float(cfg.get("kb", 0.0))
	s.dash_distance_m = float(cfg.get("dash", 0.0))
	s.grant_iframe_sec = float(cfg.get("iframe", 0.0))
	s.self_shield_stat_ratio = float(cfg.get("shield_ratio", 0.0))
	s.self_shield_duration = float(cfg.get("shield_dur", 6.0))
	s.self_lifesteal_bonus = float(cfg.get("ls_bonus", 0.0))
	s.self_lifesteal_duration = float(cfg.get("ls_dur", 0.0))
	s.self_armor_pct_bonus = float(cfg.get("armor_pct", 0.0))
	s.self_armor_duration = float(cfg.get("armor_dur", 0.0))
	s.self_reflect_bonus = float(cfg.get("reflect_bonus", 0.0))
	s.self_reflect_duration = float(cfg.get("reflect_dur", 0.0))
	s.self_heal_max_hp_ratio = float(cfg.get("heal_ratio", 0.0))
	s.taunt_enemies = bool(cfg.get("taunt", false))
	s.bonus_crit_chance = float(cfg.get("bonus_crit", 0.0))
	s.passive_crit_bonus = float(cfg.get("p_crit", 0.0))
	s.passive_lifesteal_bonus = float(cfg.get("p_ls", 0.0))
	s.passive_reflect_bonus = float(cfg.get("p_reflect", 0.0))
	s.passive_stat_field = str(cfg.get("p_field", ""))
	s.passive_stat_pct_bonus = float(cfg.get("p_pct", 0.0))
	return s


func _generate_all() -> void:
	var B = SkillDataScript.JobBranch
	var DT = SkillDataScript.DamageType
	var ST = SkillDataScript.ScalingStat
	var SH = SkillDataScript.HitboxShape

	# ==================== 0. TÂN THỦ (Lv.1 - Lv.19) ====================
	_save(_make_skill({
		"id": "novice_q_power_slash", "name": "Trảm Kích Tân Thủ", "glyph": "⚔️", "color": Color(0.95, 0.85, 0.45),
		"desc": "Vung vũ khí chém hình nón trước mặt gây 140% ST Vật lý (STR) và đẩy lùi nhẹ.",
		"branch": B.NOVICE, "slot": 0, "unlock_lv": 1, "mp": 8.0, "cd": 3.0, "dtype": DT.PHYSICAL, "stat": ST.STR,
		"mult": 1.40, "shape": SH.CONE, "range": 4.8, "cone": 95.0, "kb": 1.4,
	}), "novice_q_power_slash.tres")

	_save(_make_skill({
		"id": "novice_e_arcane_bolt", "name": "Tia Ma Pháp", "glyph": "✨", "color": Color(0.32, 0.82, 1.0),
		"desc": "Bắn luồng năng lượng gây 155% ST Phép (INT) và làm chậm mục tiêu 25% trong 2.5s.",
		"branch": B.NOVICE, "slot": 1, "unlock_lv": 1, "mp": 12.0, "cd": 4.5, "dtype": DT.MAGIC, "stat": ST.INT,
		"mult": 1.55, "shape": SH.PROJECTILE, "range": 17.0, "radius": 2.4,
		"fx1": StatusEffectScript.create_slow(0.25, 2.5),
	}), "novice_e_arcane_bolt.tres")

	_save(_make_skill({
		"id": "novice_r_battle_cry", "name": "Hơi Thở Sinh Tồn", "glyph": "🛡️", "color": Color(0.38, 0.96, 0.62),
		"desc": "Tạo Khiên Chắn bằng 18% MaxHP trong 5s và đẩy sóng chấn động gây 115% STR xung quanh.",
		"branch": B.NOVICE, "slot": 2, "unlock_lv": 1, "mp": 16.0, "cd": 7.5, "dtype": DT.PHYSICAL, "stat": ST.HP,
		"mult": 0.18, "shape": SH.SELF_BUFF, "radius": 4.2, "kb": 1.6, "shield_ratio": 0.18, "shield_dur": 5.0,
	}), "novice_r_battle_cry.tres")

	_save(_make_skill({
		"id": "novice_t_locked_awakening", "name": "Thức Tỉnh [Chờ Lv.50]", "glyph": "🔒", "color": Color(0.55, 0.58, 0.66),
		"desc": "Đạt Cấp 20 để chọn nhánh nghề [U], sau đó đạt Cấp 50 để mở khóa Kỹ năng Tối thượng [T]!",
		"branch": B.NOVICE, "slot": 3, "unlock_lv": 50, "mp": 35.0, "cd": 18.0, "dtype": DT.PHYSICAL, "stat": ST.STR,
		"mult": 3.0, "shape": SH.SPHERE, "radius": 7.0,
	}), "novice_t_locked_awakening.tres")

	_save(_make_skill({
		"id": "novice_p_adventurer_spirit", "name": "Ý Chí Tân Thủ", "glyph": "🌿", "color": Color(0.45, 0.95, 0.65),
		"desc": "Nội tại: Tăng +5% MaxHP cơ bản giúp sống sót tốt trong giai đoạn đầu ở Solmourne.",
		"branch": B.NOVICE, "slot": 4, "passive": true, "unlock_lv": 1, "mp": 0.0, "cd": 0.0,
		"p_field": "max_hp", "p_pct": 0.05,
	}), "novice_p_adventurer_spirit.tres")

	# ==================== 1. ĐẤU SĨ (WARRIOR — STR + HP) ====================
	_save(_make_skill({
		"id": "warrior_q_whirlwind", "name": "Chém Xoáy", "glyph": "🌪️", "color": Color(1.0, 0.45, 0.20),
		"desc": "Xoay vũ khí 360° diện rộng (5.4m), gây 195% ST Vật lý (STR) và hất văng kẻ địch xung quanh.",
		"branch": B.WARRIOR, "slot": 0, "unlock_lv": 20, "mp": 14.0, "cd": 4.2, "dtype": DT.PHYSICAL, "stat": ST.STR,
		"mult": 1.95, "shape": SH.SPHERE, "range": 0.0, "radius": 5.4, "kb": 2.4,
	}), "warrior_q_whirlwind.tres")

	_save(_make_skill({
		"id": "warrior_e_charge_bash", "name": "Xung Kích", "glyph": "⚡", "color": Color(1.0, 0.78, 0.22),
		"desc": "Lao tới húc mạnh theo đường thẳng gây 165% STR và gây CHOÁNG (Stun) 1.6s, ngắt chiêu kẻ địch.",
		"branch": B.WARRIOR, "slot": 1, "unlock_lv": 20, "mp": 18.0, "cd": 6.8, "dtype": DT.PHYSICAL, "stat": ST.STR,
		"mult": 1.65, "shape": SH.LINE, "range": 8.0, "line_w": 2.6, "dash": 6.5, "kb": 1.8,
		"fx1": StatusEffectScript.create_stun(1.6),
	}), "warrior_e_charge_bash.tres")

	_save(_make_skill({
		"id": "warrior_r_battle_will", "name": "Chiến Ý", "glyph": "🩸", "color": Color(0.96, 0.22, 0.28),
		"desc": "Gầm vang kích hoạt Chiến Ý: Tăng +25% Hút Máu trong 8s, hồi ngay 12% MaxHP và gây sóng chấn động.",
		"branch": B.WARRIOR, "slot": 2, "unlock_lv": 20, "mp": 22.0, "cd": 10.5, "dtype": DT.PHYSICAL, "stat": ST.HP,
		"mult": 0.14, "shape": SH.SELF_BUFF, "radius": 4.8, "ls_bonus": 0.25, "ls_dur": 8.0, "heal_ratio": 0.12,
	}), "warrior_r_battle_will.tres")

	_save(_make_skill({
		"id": "warrior_t_earthshatter_ult", "name": "Cuồng Phong Phá Địa", "glyph": "💥", "color": Color(1.0, 0.26, 0.12),
		"desc": "[ULTIMATE LV.50] Nện chấn động hủy diệt phạm vi 8.5m gây 390% STR, gây CHOÁNG 2.0s & PHÁ GIÁP -30% trong 6s!",
		"branch": B.WARRIOR, "slot": 3, "unlock_lv": 50, "mp": 42.0, "cd": 18.0, "dtype": DT.PHYSICAL, "stat": ST.STR,
		"mult": 3.90, "shape": SH.SPHERE, "range": 0.0, "radius": 8.5, "kb": 3.8,
		"fx1": StatusEffectScript.create_stun(2.0),
		"fx2": StatusEffectScript.create_armor_break(0.30, 6.0),
	}), "warrior_t_earthshatter_ult.tres")

	_save(_make_skill({
		"id": "warrior_p_bloodlust", "name": "Huyết Chiến Bất Khuất", "glyph": "❤️‍🔥", "color": Color(0.98, 0.30, 0.25),
		"desc": "Nội tại Đấu Sĩ: +10% Hút Máu vĩnh viễn và tăng +10% MaxHP tổng.",
		"branch": B.WARRIOR, "slot": 4, "passive": true, "unlock_lv": 20, "mp": 0.0, "cd": 0.0,
		"p_ls": 0.10, "p_field": "max_hp", "p_pct": 0.10,
	}), "warrior_p_bloodlust.tres")

	# ==================== 2. PHÁP SƯ (MAGE — INT) ====================
	_save(_make_skill({
		"id": "mage_q_rune_fireball", "name": "Cầu Lửa Cổ Ngữ", "glyph": "🔥", "color": Color(1.0, 0.44, 0.10),
		"desc": "Phóng cầu lửa nổ diện rộng 4.5m gây 220% ST Phép (INT) và thiêu đốt BURN (cộng dồn tối đa 3 tầng).",
		"branch": B.MAGE, "slot": 0, "unlock_lv": 20, "mp": 16.0, "cd": 3.4, "dtype": DT.MAGIC, "stat": ST.INT,
		"mult": 2.20, "shape": SH.PROJECTILE, "range": 19.5, "radius": 4.5,
		"fx1": StatusEffectScript.create_burn(28.0, 4.5),
	}), "mage_q_rune_fireball.tres")

	_save(_make_skill({
		"id": "mage_e_lightning_storm", "name": "Bão Sét", "glyph": "🌩️", "color": Color(0.36, 0.80, 1.0),
		"desc": "Triệu hồi Bão Sét giáng xuống vùng 6.2m gây 245% ST Phép (INT) và Làm Chậm 35% trong 3.5s.",
		"branch": B.MAGE, "slot": 1, "unlock_lv": 20, "mp": 22.0, "cd": 6.2, "dtype": DT.MAGIC, "stat": ST.INT,
		"mult": 2.45, "shape": SH.SPHERE, "range": 16.0, "radius": 6.2,
		"fx1": StatusEffectScript.create_slow(0.35, 3.5),
	}), "mage_e_lightning_storm.tres")

	_save(_make_skill({
		"id": "mage_r_arcane_shield", "name": "Khiên Ma Pháp", "glyph": "🔮", "color": Color(0.42, 0.90, 1.0),
		"desc": "Dựng Khiên Chắn hấp thụ bằng 220% INT + 15% MaxMana trong 8s và tỏa sóng đẩy lùi kẻ địch áp sát.",
		"branch": B.MAGE, "slot": 2, "unlock_lv": 20, "mp": 24.0, "cd": 9.5, "dtype": DT.MAGIC, "stat": ST.INT,
		"mult": 0.95, "shape": SH.SELF_BUFF, "radius": 4.6, "kb": 2.8, "shield_ratio": 2.20, "shield_dur": 8.0,
	}), "mage_r_arcane_shield.tres")

	_save(_make_skill({
		"id": "mage_t_cataclysm_meteor_ult", "name": "Thiên Thạch Hủy Diệt", "glyph": "☄️", "color": Color(0.96, 0.28, 0.86),
		"desc": "[ULTIMATE LV.50] Kéo Thiên Thạch khổng lồ giáng xuống vùng 8.8m gây 465% INT, gây BURN & NGUYỀN RỦA -50% hồi máu!",
		"branch": B.MAGE, "slot": 3, "unlock_lv": 50, "mp": 48.0, "cd": 19.0, "dtype": DT.MAGIC, "stat": ST.INT,
		"mult": 4.65, "shape": SH.SPHERE, "range": 18.5, "radius": 8.8,
		"fx1": StatusEffectScript.create_burn(42.0, 5.0),
		"fx2": StatusEffectScript.create_curse(0.50, 6.0),
	}), "mage_t_cataclysm_meteor_ult.tres")

	_save(_make_skill({
		"id": "mage_p_arcane_mastery", "name": "Tinh Thông Cổ Ngữ", "glyph": "📘", "color": Color(0.38, 0.76, 1.0),
		"desc": "Nội tại Pháp Sư: Tăng +12% Sát thương Phép tổng (INT) qua BonusStats.",
		"branch": B.MAGE, "slot": 4, "passive": true, "unlock_lv": 20, "mp": 0.0, "cd": 0.0,
		"p_field": "magic_dmg", "p_pct": 0.12,
	}), "mage_p_arcane_mastery.tres")

	# ==================== 3. SÁT THỦ (ASSASSIN — STR + SPD) ====================
	_save(_make_skill({
		"id": "assassin_q_shadow_strike", "name": "Ám Ảnh Kích", "glyph": "🗡️", "color": Color(0.76, 0.26, 1.0),
		"desc": "Lướt tức thời ra sau lưng mục tiêu (tầm 12m), tung nhát chém chí tử gây 215% STR (+20% tỉ lệ Chí mạng).",
		"branch": B.ASSASSIN, "slot": 0, "unlock_lv": 20, "mp": 14.0, "cd": 4.5, "dtype": DT.PHYSICAL, "stat": ST.STR,
		"mult": 2.15, "shape": SH.SHADOW_STEP, "range": 12.0, "bonus_crit": 0.20, "iframe": 0.22,
	}), "assassin_q_shadow_strike.tres")

	_save(_make_skill({
		"id": "assassin_e_piercing_stab", "name": "Đâm Xuyên Giáp", "glyph": "🩸", "color": Color(0.96, 0.18, 0.34),
		"desc": "Đâm xuyên tuyến tính 5.6m gây 180% STR, gây CHẢY MÁU (4% MaxHP/s) & PHÁ GIÁP -30% trong 5s.",
		"branch": B.ASSASSIN, "slot": 1, "unlock_lv": 20, "mp": 16.0, "cd": 5.5, "dtype": DT.PHYSICAL, "stat": ST.STR,
		"mult": 1.80, "shape": SH.LINE, "range": 5.6, "line_w": 2.2,
		"fx1": StatusEffectScript.create_bleed(0.04, 4.5),
		"fx2": StatusEffectScript.create_armor_break(0.30, 5.0),
	}), "assassin_e_piercing_stab.tres")

	_save(_make_skill({
		"id": "assassin_r_crimson_fan", "name": "Phi Tiêu Huyết Ảnh", "glyph": "✴️", "color": Color(0.86, 0.22, 0.62),
		"desc": "Phóng quạt phi tiêu hình nón 7.5m gây 165% STR, gây CHẢY MÁU & NGUYỀN RỦA giảm 50% hồi máu.",
		"branch": B.ASSASSIN, "slot": 2, "unlock_lv": 20, "mp": 18.0, "cd": 7.0, "dtype": DT.PHYSICAL, "stat": ST.STR,
		"mult": 1.65, "shape": SH.CONE, "range": 7.5, "cone": 75.0,
		"fx1": StatusEffectScript.create_bleed(0.035, 4.0),
		"fx2": StatusEffectScript.create_curse(0.50, 5.0),
	}), "assassin_r_crimson_fan.tres")

	_save(_make_skill({
		"id": "assassin_t_phantom_dance_ult", "name": "Vũ Điệu Tử Thần", "glyph": "☠️", "color": Color(0.82, 0.14, 0.96),
		"desc": "[ULTIMATE LV.50] Hóa ảnh chém liên hoàn vùng 7.6m (miễn thương 0.6s) gây 430% STR (+35% Crit), gây BLEED & PHÁ GIÁP!",
		"branch": B.ASSASSIN, "slot": 3, "unlock_lv": 50, "mp": 40.0, "cd": 17.5, "dtype": DT.PHYSICAL, "stat": ST.STR,
		"mult": 4.30, "shape": SH.SPHERE, "range": 0.0, "radius": 7.6, "bonus_crit": 0.35, "iframe": 0.60,
		"fx1": StatusEffectScript.create_bleed(0.05, 5.0),
		"fx2": StatusEffectScript.create_armor_break(0.30, 6.0),
	}), "assassin_t_phantom_dance_ult.tres")

	_save(_make_skill({
		"id": "assassin_p_lethal_edge", "name": "Sát Chiêu Chí Mạng", "glyph": "🎯", "color": Color(1.0, 0.82, 0.20),
		"desc": "Nội tại Sát Thủ: Tăng vĩnh viễn +15% tỷ lệ Chí Mạng (tổng 25% cơ bản).",
		"branch": B.ASSASSIN, "slot": 4, "passive": true, "unlock_lv": 20, "mp": 0.0, "cd": 0.0,
		"p_crit": 0.15,
	}), "assassin_p_lethal_edge.tres")

	# ==================== 4. HỘ VỆ (GUARDIAN — HP + DEF) ====================
	_save(_make_skill({
		"id": "guardian_q_seismic_shield", "name": "Khiên Chấn Động", "glyph": "🛡️", "color": Color(0.34, 0.82, 0.96),
		"desc": "Đập khiên xuống đất theo hình nón 5.8m gây 26% MaxHP sát thương, gây LÀM CHẬM 35% & CHOÁNG 1.5s.",
		"branch": B.GUARDIAN, "slot": 0, "unlock_lv": 20, "mp": 14.0, "cd": 5.0, "dtype": DT.PHYSICAL, "stat": ST.HP,
		"mult": 0.26, "shape": SH.CONE, "range": 5.8, "cone": 105.0, "kb": 2.0,
		"fx1": StatusEffectScript.create_slow(0.35, 3.5),
		"fx2": StatusEffectScript.create_stun(1.5),
	}), "guardian_q_seismic_shield.tres")

	_save(_make_skill({
		"id": "guardian_e_taunt_roar", "name": "Hò Hét Khiêu Khích", "glyph": "📯", "color": Color(1.0, 0.84, 0.30),
		"desc": "Khiêu khích toàn bộ quái trong 7.8m, tăng +35% Giáp trong 7s và tạo Khiên Chắn 22% MaxHP!",
		"branch": B.GUARDIAN, "slot": 1, "unlock_lv": 20, "mp": 18.0, "cd": 8.5, "dtype": DT.PHYSICAL, "stat": ST.HP,
		"mult": 0.0, "shape": SH.SELF_BUFF, "radius": 7.8, "taunt": true,
		"armor_pct": 0.35, "armor_dur": 7.0, "shield_ratio": 0.22, "shield_dur": 7.0,
	}), "guardian_e_taunt_roar.tres")

	_save(_make_skill({
		"id": "guardian_r_iron_retribution", "name": "Phản Đòn Thánh Khiên", "glyph": "⚖️", "color": Color(0.95, 0.68, 0.22),
		"desc": "Kích hoạt Giáp Phản Đòn (+35% sát thương nhận vào phản lại kẻ địch trong 7s) & nổ 180% DEF xung quanh.",
		"branch": B.GUARDIAN, "slot": 2, "unlock_lv": 20, "mp": 20.0, "cd": 9.5, "dtype": DT.PHYSICAL, "stat": ST.DEF,
		"mult": 1.80, "shape": SH.SELF_BUFF, "radius": 5.0, "reflect_bonus": 0.35, "reflect_dur": 7.0,
	}), "guardian_r_iron_retribution.tres")

	_save(_make_skill({
		"id": "guardian_t_aegis_bastion_ult", "name": "Thánh Địa Bất Hoại", "glyph": "🏰", "color": Color(1.0, 0.88, 0.34),
		"desc": "[ULTIMATE LV.50] Dựng kết giới 9.0m gây 42% MaxHP sát thương, tạo Khiên 40% MaxHP & CHOÁNG toàn bộ kẻ địch 2.2s!",
		"branch": B.GUARDIAN, "slot": 3, "unlock_lv": 50, "mp": 42.0, "cd": 20.0, "dtype": DT.PHYSICAL, "stat": ST.HP,
		"mult": 0.42, "shape": SH.SPHERE, "range": 0.0, "radius": 9.0, "taunt": true,
		"shield_ratio": 0.40, "shield_dur": 9.0, "armor_pct": 0.30, "armor_dur": 9.0,
		"fx1": StatusEffectScript.create_stun(2.2),
		"fx2": StatusEffectScript.create_slow(0.40, 5.0),
	}), "guardian_t_aegis_bastion_ult.tres")

	_save(_make_skill({
		"id": "guardian_p_thorns_aegis", "name": "Giáp Gai Phản Đòn", "glyph": "🌵", "color": Color(0.54, 0.94, 0.56),
		"desc": "Nội tại Hộ Vệ: Phản lại vĩnh viễn 20% sát thương nhận vào cho kẻ tấn công và +10% Giáp tổng.",
		"branch": B.GUARDIAN, "slot": 4, "passive": true, "unlock_lv": 20, "mp": 0.0, "cd": 0.0,
		"p_reflect": 0.20, "p_field": "armor", "p_pct": 0.10,
	}), "guardian_p_thorns_aegis.tres")
