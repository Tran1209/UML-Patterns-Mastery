extends Node
class_name CombatComponent

const StatConfigScript = preload("res://scripts/gameplay/Stats/StatConfig.gd")
const StatSystemScript = preload("res://scripts/gameplay/Stats/CharacterStatSystem.gd")
const StatusEffectScript = preload("res://scripts/gameplay/Combat/StatusEffect.gd")
const StatusManagerScript = preload("res://scripts/gameplay/Combat/StatusEffectManager.gd")
const FloatingDamageScript = preload("res://scripts/gameplay/Combat/FloatingDamage3D.gd")

## ============================================================================
## THÀNH PHẦN CHIẾN ĐẤU DÙNG CHUNG CHO CẢ PLAYER VÀ ENEMY / BOSS
## ============================================================================
## - Tái sử dụng công thức giảm sát thương Giáp & Kháng phép từ StatConfig (K = 300,
##   Giáp chỉ có 40% hiệu quả với sát thương phép).
## - Quản lý StatusEffectManager (Node con), Chí mạng (10% tỷ lệ, 150% sát thương),
##   Combo đánh thường 3 nhịp (100% / 110% / 140% STR + Knockback) kèm Input Buffer 0.25s,
##   I-Frame né đòn (0.35s), Hút máu, Phản đòn, FloatingDamage3D, Hitstop (0.04s) & Camera Shake.

enum DamageType {
	PHYSICAL = 0,
	MAGIC = 1,
	TRUE_DMG = 2,
}

signal damage_dealt(target: Node, amount: float, damage_type: int, is_crit: bool)
signal damage_taken(amount: float, damage_type: int, is_crit: bool, attacker: Node, shielded: float)
signal healed(actual_amount: float, raw_amount: float)
signal evaded_attack(attacker: Node)
signal died(killer: Node)
signal stun_state_changed(is_stunned: bool)
signal hit_feedback_requested(hitstop_sec: float, shake_strength: float, shake_duration: float)
signal combo_hit_triggered(combo_step: int, multiplier: float, knockback_force: float)

const COMBO_MULTIPLIERS: Array[float] = [1.00, 1.10, 1.40]
const COMBO_INPUT_BUFFER_SEC: float = 0.25
const COMBO_RESET_WINDOW_SEC: float = 1.65
const DEFAULT_CRIT_CHANCE: float = 0.10
const DEFAULT_CRIT_MULTIPLIER: float = 1.50
const DEFAULT_HITSTOP_SEC: float = 0.04

var entity_name: String = "Entity"
var is_player: bool = false
var is_boss: bool = false
var god_mode: bool = false

## Tham chiếu StatSystem (dùng cho Player — 80 cấp độ)
var stat_system: StatSystemScript = null

## Chỉ số độc lập cho Enemy/Boss (khi không gắn CharacterStatSystem đầy đủ)
var fallback_max_hp: float = 100.0
var fallback_current_hp: float = 100.0
var fallback_armor: float = 10.0
var fallback_phys_damage: float = 15.0

## Chỉ số chiến đấu mở rộng (được tăng thêm từ Kỹ năng / Nội tại / Trang bị)
var base_crit_chance: float = DEFAULT_CRIT_CHANCE
var bonus_crit_chance: float = 0.0
var crit_multiplier: float = DEFAULT_CRIT_MULTIPLIER
var lifesteal_ratio: float = 0.0
var temp_lifesteal_bonus: float = 0.0
var temp_lifesteal_timer: float = 0.0
var passive_reflect_ratio: float = 0.0
var temp_reflect_bonus: float = 0.0
var temp_reflect_timer: float = 0.0

## I-Frame né đòn (0.35s đầu khi lướt Dash)
var iframe_timer: float = 0.0

## Trạng thái Combo đánh thường 3 nhịp + Input Buffer 0.25s
var combo_step: int = 0 # 0 -> chưa đánh, 1 -> Nhịp 1, 2 -> Nhịp 2, 3 -> Nhịp 3
var combo_recovery_timer: float = 0.0
var combo_reset_timer: float = 0.0
var combo_input_buffer_timer: float = 0.0
var attack_recovery_duration: float = 0.32

## Node con quản lý 7 loại Hiệu ứng Trạng thái
var status_manager: StatusManagerScript = null
var _vfx_world_root: Node3D = null
var _owner_3d: Node3D = null


func _ready() -> void:
	_ensure_status_manager()


func _ensure_status_manager() -> void:
	if status_manager != null and is_instance_valid(status_manager):
		return
	status_manager = StatusManagerScript.new()
	status_manager.name = "StatusEffectManager"
	add_child(status_manager)
	status_manager.bind(self, stat_system)
	status_manager.dot_tick_triggered.connect(_on_status_dot_tick)
	status_manager.stun_state_changed.connect(_on_status_stun_changed)


func setup_for_player(p_owner: Node3D, p_stat_system: StatSystemScript, p_vfx_root: Node3D = null) -> void:
	_owner_3d = p_owner
	_vfx_world_root = p_vfx_root
	entity_name = "Chiến Binh Solmourne"
	is_player = true
	is_boss = false
	stat_system = p_stat_system
	_ensure_status_manager()
	status_manager.bind(self, stat_system)


func setup_for_enemy(p_owner: Node3D, p_name: String, p_max_hp: float, p_armor: float, p_atk: float, p_is_boss: bool = false, p_vfx_root: Node3D = null) -> void:
	_owner_3d = p_owner
	_vfx_world_root = p_vfx_root
	entity_name = p_name
	is_player = false
	is_boss = p_is_boss
	stat_system = null
	fallback_max_hp = maxf(1.0, p_max_hp)
	fallback_current_hp = fallback_max_hp
	fallback_armor = maxf(0.0, p_armor)
	fallback_phys_damage = maxf(1.0, p_atk)
	_ensure_status_manager()
	status_manager.bind(self, null)


func set_vfx_world_root(root_3d: Node3D) -> void:
	_vfx_world_root = root_3d


# ============================================================================
# 1. TRUY XUẤT CHỈ SỐ THỐNG NHẤT (PLAYER & ENEMY)
# ============================================================================

func get_max_hp() -> float:
	if stat_system != null:
		return float(stat_system.final_stats.max_hp)
	return fallback_max_hp


func get_current_hp() -> float:
	if stat_system != null:
		return float(stat_system.current_hp)
	return fallback_current_hp


func set_current_hp(new_hp: float) -> void:
	var clamped: float = clampf(new_hp, 0.0, get_max_hp())
	if stat_system != null:
		stat_system.current_hp = clamped
	else:
		fallback_current_hp = clamped


func get_effective_armor() -> float:
	if stat_system != null:
		# Với Player, SLOW và ARMOR_BREAK đã được StatusEffectManager cộng trực tiếp vào BonusStats!
		return maxf(0.0, float(stat_system.final_stats.armor))
	var mult: float = status_manager.get_armor_multiplier() if status_manager != null else 1.0
	return maxf(0.0, fallback_armor * mult)


func get_physical_attack() -> float:
	if stat_system != null:
		return float(stat_system.final_stats.physical_damage)
	return fallback_phys_damage


func get_magic_attack() -> float:
	if stat_system != null:
		return float(stat_system.final_stats.magic_damage)
	return fallback_phys_damage


func get_crit_chance() -> float:
	return clampf(base_crit_chance + bonus_crit_chance, 0.0, 1.0)


func get_total_lifesteal() -> float:
	return clampf(lifesteal_ratio + temp_lifesteal_bonus, 0.0, 0.85)


func get_total_reflect_ratio() -> float:
	return clampf(passive_reflect_ratio + temp_reflect_bonus, 0.0, 0.80)


func is_alive() -> bool:
	return get_current_hp() > 0.0


func is_stunned() -> bool:
	return status_manager != null and status_manager.is_stunned()


func is_invulnerable() -> bool:
	return god_mode or iframe_timer > 0.0


func grant_iframes(duration: float = 0.35) -> void:
	iframe_timer = maxf(iframe_timer, duration)


func apply_temp_lifesteal(bonus_ratio: float, duration: float) -> void:
	temp_lifesteal_bonus = maxf(temp_lifesteal_bonus, bonus_ratio)
	temp_lifesteal_timer = maxf(temp_lifesteal_timer, duration)


func apply_temp_reflect(bonus_ratio: float, duration: float) -> void:
	temp_reflect_bonus = maxf(temp_reflect_bonus, bonus_ratio)
	temp_reflect_timer = maxf(temp_reflect_timer, duration)


func apply_status_effect(effect: StatusEffectScript, source: Node = null) -> void:
	_ensure_status_manager()
	if not is_alive():
		return
	status_manager.apply_effect(effect, source)
	if effect.effect_type == StatusEffectScript.EffectType.CURSE:
		_spawn_popup("☠️ NGUYỀN RỦA!", FloatingDamageScript.PopupKind.DOT_CURSE, 2.55)
	elif effect.effect_type == StatusEffectScript.EffectType.STUN:
		_spawn_popup("💫 CHOÁNG!", FloatingDamageScript.PopupKind.CRIT, 2.65)
	elif effect.effect_type == StatusEffectScript.EffectType.ARMOR_BREAK:
		_spawn_popup("💔 PHÁ GIÁP -30%", FloatingDamageScript.PopupKind.DOT_CURSE, 2.50)
	elif effect.effect_type == StatusEffectScript.EffectType.SHIELD:
		_spawn_popup("🛡️ +%d KHIÊN" % int(round(effect.magnitude)), FloatingDamageScript.PopupKind.SHIELD_ABSORB, 2.45)


# ============================================================================
# 2. COMBO ĐÁNH THƯỜNG 3 NHỊP (100% / 110% / 140% STR) + INPUT BUFFER 0.25s
# ============================================================================

## Người chơi bấm đánh thường -> thực thi ngay nếu sẵn sàng, hoặc lưu vào Input Buffer 0.25s
func request_basic_attack() -> Dictionary:
	if not is_alive() or is_stunned():
		return {"executed": false}
	if combo_recovery_timer > 0.0:
		combo_input_buffer_timer = COMBO_INPUT_BUFFER_SEC
		return {"executed": false, "buffered": true}
	return _execute_next_combo_hit()


func _execute_next_combo_hit() -> Dictionary:
	combo_input_buffer_timer = 0.0
	combo_step = (combo_step % 3) + 1
	combo_recovery_timer = attack_recovery_duration
	combo_reset_timer = COMBO_RESET_WINDOW_SEC

	var mult: float = COMBO_MULTIPLIERS[combo_step - 1]
	var knockback: float = 2.6 if combo_step == 3 else 0.35
	combo_hit_triggered.emit(combo_step, mult, knockback)
	return {
		"executed": true,
		"step": combo_step,
		"multiplier": mult,
		"knockback": knockback,
	}


## Tính sát thương đầu ra có xét tỷ lệ Chí mạng (mặc định 10%, sát thương 150%)
func roll_outgoing_damage(raw_base: float, bonus_crit: float = 0.0, force_crit: bool = false) -> Dictionary:
	var chance: float = clampf(get_crit_chance() + bonus_crit, 0.0, 1.0)
	var is_crit: bool = force_crit or (randf() < chance)
	var total: float = raw_base * (crit_multiplier if is_crit else 1.0)
	return {"damage": total, "is_crit": is_crit}


# ============================================================================
# 3. LUỒNG TÍNH SÁT THƯƠNG TRUNG TÂM (GIÁP K=300, KHÁNG PHÉP 40%, KHIÊN, HÚT MÁU, PHẢN ĐÒN)
# ============================================================================

func deal_damage_to(
	target: Node,
	raw_dmg: float,
	damage_type: int = DamageType.PHYSICAL,
	can_crit: bool = true,
	bonus_crit: float = 0.0,
	knockback_dir: Vector3 = Vector3.ZERO,
	applied_effect: StatusEffectScript = null,
	secondary_effect: StatusEffectScript = null
) -> Dictionary:
	if target == null or not is_instance_valid(target) or not target.is_alive():
		return {"dealt": 0.0, "is_crit": false, "evaded": false}

	var rolled: Dictionary = roll_outgoing_damage(raw_dmg, bonus_crit, false) if can_crit else {"damage": raw_dmg, "is_crit": false}
	var final_raw: float = float(rolled["damage"])
	var is_crit: bool = bool(rolled["is_crit"])

	var result: Dictionary = target.receive_damage(final_raw, damage_type, self, is_crit, false, knockback_dir, true, false)
	if not bool(result.get("evaded", false)):
		var dealt_total: float = float(result.get("hp_lost", 0.0)) + float(result.get("shielded", 0.0))
		if applied_effect != null and target.is_alive():
			target.apply_status_effect(applied_effect, self)
		if secondary_effect != null and target.is_alive():
			target.apply_status_effect(secondary_effect, self)
		if dealt_total > 0.0:
			damage_dealt.emit(target, dealt_total, damage_type, is_crit)
			# Hút máu nếu có Chiến Ý / nội tại Đấu Sĩ / bùa Boss
			var ls: float = get_total_lifesteal()
			if ls > 0.001 and is_alive():
				receive_heal(dealt_total * ls, true)
			# Yêu cầu Hitstop ngắn 0.04s + Camera Shake nhẹ khi đánh trúng mạnh hoặc Chí mạng
			if is_player:
				var hs: float = DEFAULT_HITSTOP_SEC if (is_crit or dealt_total >= get_physical_attack() * 1.35) else 0.025
				var shk: float = 0.24 if is_crit else 0.10
				hit_feedback_requested.emit(hs, shk, 0.14 if is_crit else 0.08)
	return result


## Hàm nhận sát thương chuẩn đi qua StatConfig (K = 300, Giáp 40% với Phép) -> Shield -> HP
func receive_damage(
	raw_dmg: float,
	damage_type: int = DamageType.PHYSICAL,
	attacker: Node = null,
	is_crit: bool = false,
	is_dot: bool = false,
	_knockback_dir: Vector3 = Vector3.ZERO,
	spawn_popup: bool = true,
	is_reflect: bool = false
) -> Dictionary:
	_ensure_status_manager()
	if not is_alive() or raw_dmg <= 0.0:
		return {"hp_lost": 0.0, "shielded": 0.0, "evaded": false, "is_crit": is_crit}

	# Kiểm tra I-Frame bất tử (0.35s đầu của Dash) hoặc God Mode
	if is_invulnerable() and not is_dot:
		evaded_attack.emit(attacker)
		if spawn_popup:
			_spawn_popup("💨 NÉ ĐÒN!", FloatingDamageScript.PopupKind.EVADE, 2.35)
		return {"hp_lost": 0.0, "shielded": 0.0, "evaded": true, "is_crit": false}

	# Bước 1: Giảm sát thương theo Giáp / Kháng Phép (K = 300, Phép dùng 40% Giáp)
	var eff_armor: float = get_effective_armor()
	var mitigated: float = raw_dmg
	if damage_type == DamageType.PHYSICAL:
		mitigated = StatConfigScript.calculate_physical_damage_taken(raw_dmg, eff_armor)
	elif damage_type == DamageType.MAGIC:
		mitigated = StatConfigScript.calculate_magic_damage_taken(raw_dmg, eff_armor)
	mitigated = maxf(1.0, mitigated)

	# Bước 2: Hấp thụ qua SHIELD trước khi trừ vào `current_hp`
	var shielded: float = status_manager.absorb_with_shields(mitigated)
	var remaining_dmg: float = maxf(0.0, mitigated - shielded)

	# Bước 3: Trừ vào máu thật `current_hp`
	if remaining_dmg > 0.0:
		set_current_hp(get_current_hp() - remaining_dmg)

	# Bước 4: Hiển thị số sát thương FloatingDamage3D phân màu chuẩn
	if spawn_popup:
		if shielded > 0.5 and remaining_dmg <= 0.01:
			_spawn_popup("🛡️-%d" % int(round(shielded)), FloatingDamageScript.PopupKind.SHIELD_ABSORB, 2.2)
		else:
			var disp_val: int = int(round(remaining_dmg if remaining_dmg > 0.0 else mitigated))
			var popup_kind: int = FloatingDamageScript.PopupKind.PHYSICAL
			var txt: String = "-%d" % disp_val
			if is_dot:
				popup_kind = FloatingDamageScript.PopupKind.DOT_CURSE
				txt = "-%d" % disp_val
			elif is_crit:
				popup_kind = FloatingDamageScript.PopupKind.CRIT
				txt = "%d!" % disp_val
			elif damage_type == DamageType.MAGIC:
				popup_kind = FloatingDamageScript.PopupKind.MAGIC
				txt = "-%d" % disp_val
			_spawn_popup(txt, popup_kind, 2.25)

	damage_taken.emit(remaining_dmg, damage_type, is_crit, attacker, shielded)

	# Camera Shake nhẹ khi Player nhận đòn mạnh
	if is_player and remaining_dmg > get_max_hp() * 0.08:
		hit_feedback_requested.emit(0.0, clampf(remaining_dmg / maxf(1.0, get_max_hp()) * 1.1, 0.12, 0.36), 0.18)

	# Bước 5: Phản đòn của Hộ Vệ (% sát thương nhận vào phản lại cho kẻ tấn công, không đệ quy)
	if not is_reflect and not is_dot and attacker != null and is_instance_valid(attacker) and attacker != self and attacker.is_alive():
		var ref_ratio: float = get_total_reflect_ratio()
		if ref_ratio > 0.001:
			var reflected_raw: float = mitigated * ref_ratio
			attacker.receive_damage(reflected_raw, DamageType.PHYSICAL, self, false, false, Vector3.ZERO, true, true)

	if not is_alive():
		status_manager.clear_all_effects()
		died.emit(attacker)

	return {"hp_lost": remaining_dmg, "shielded": shielded, "evaded": false, "is_crit": is_crit}


## Hàm hồi máu đi qua kiểm tra CURSE (-50% hiệu quả hồi máu)
func receive_heal(raw_amount: float, spawn_popup: bool = true) -> float:
	_ensure_status_manager()
	if not is_alive() or raw_amount <= 0.0:
		return 0.0
	var heal_mult: float = status_manager.get_heal_multiplier()
	var effective_heal: float = raw_amount * heal_mult
	var before: float = get_current_hp()
	set_current_hp(before + effective_heal)
	var actual: float = get_current_hp() - before
	if actual > 0.1:
		healed.emit(actual, raw_amount)
		if spawn_popup:
			var suffix: String = " (Nguyền)" if heal_mult < 0.99 else ""
			_spawn_popup("+%d HP%s" % [int(round(actual)), suffix], FloatingDamageScript.PopupKind.HEAL, 2.35)
	return actual


func _on_status_dot_tick(_effect_type: int, raw_damage: float, is_magic: bool, source: Node) -> void:
	if not is_alive():
		return
	var atk_comp: Node = source
	var dtype: int = DamageType.MAGIC if is_magic else DamageType.PHYSICAL
	receive_damage(raw_damage, dtype, atk_comp, false, true, Vector3.ZERO, true, false)


func _on_status_stun_changed(stunned: bool) -> void:
	if stunned:
		combo_input_buffer_timer = 0.0
	stun_state_changed.emit(stunned)


func _spawn_popup(text_val: String, kind: int, y_offset: float = 2.2) -> void:
	if _owner_3d == null or not is_instance_valid(_owner_3d):
		return
	var parent_3d: Node = _vfx_world_root if (_vfx_world_root != null and is_instance_valid(_vfx_world_root)) else _owner_3d.get_parent()
	if parent_3d == null:
		return
	FloatingDamageScript.spawn_at(parent_3d, _owner_3d.global_position + Vector3(0.0, y_offset, 0.0), text_val, kind)


func _physics_process(delta: float) -> void:
	tick_combat(delta)


func tick_combat(delta: float) -> void:
	if iframe_timer > 0.0:
		iframe_timer = maxf(0.0, iframe_timer - delta)
	if temp_lifesteal_timer > 0.0:
		temp_lifesteal_timer = maxf(0.0, temp_lifesteal_timer - delta)
		if temp_lifesteal_timer <= 0.0:
			temp_lifesteal_bonus = 0.0
	if temp_reflect_timer > 0.0:
		temp_reflect_timer = maxf(0.0, temp_reflect_timer - delta)
		if temp_reflect_timer <= 0.0:
			temp_reflect_bonus = 0.0

	if combo_reset_timer > 0.0:
		combo_reset_timer = maxf(0.0, combo_reset_timer - delta)
		if combo_reset_timer <= 0.0:
			combo_step = 0
	if combo_input_buffer_timer > 0.0:
		combo_input_buffer_timer = maxf(0.0, combo_input_buffer_timer - delta)
	if combo_recovery_timer > 0.0:
		combo_recovery_timer = maxf(0.0, combo_recovery_timer - delta)
		if combo_recovery_timer <= 0.0 and combo_input_buffer_timer > 0.0 and is_alive() and not is_stunned():
			_execute_next_combo_hit()
