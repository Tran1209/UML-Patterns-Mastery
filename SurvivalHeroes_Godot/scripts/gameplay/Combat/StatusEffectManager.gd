extends Node
class_name StatusEffectManager

const StatusEffectScript = preload("res://scripts/gameplay/Combat/StatusEffect.gd")
const StatSystemScript = preload("res://scripts/gameplay/Stats/CharacterStatSystem.gd")

## ============================================================================
## QUẢN LÝ HIỆU ỨNG TRẠNG THÁI ĐỘC LẬP (NODE CON CỦA CombatComponent)
## ============================================================================
## - Tự động đồng bộ hiệu ứng vào lớp `BonusStats.percent_bonus` của `CharacterStatSystem`
##   (mà KHÔNG làm sai lệch Buff Trang bị / Bùa Boss nhờ cơ chế theo dõi delta riêng!).
## - Quản lý cộng dồn tối đa 3 tầng cho BURN, làm mới thời gian không cộng dồn cho SLOW,
##   hấp thụ sát thương trước vào SHIELD, khóa hành động khi STUN, giảm 30% Giáp khi ARMOR_BREAK,
##   giảm 50% hồi máu khi CURSE, và phát signal cho UI hiển thị icon + đếm ngược.

signal effect_applied(effect_type: int, stacks: int, remaining: float)
signal effect_removed(effect_type: int)
signal effects_changed(active_snapshots: Array)
signal stun_state_changed(is_stunned: bool)
signal dot_tick_triggered(effect_type: int, raw_damage: float, is_magic: bool, source: Node)
signal shield_changed(current_shield: float, max_shield: float)

## Lưu trạng thái từng loại hiệu ứng: effect_type (int) -> Dictionary
var _active_effects: Dictionary = {}
var _stat_system: StatSystemScript = null
var _owner_combat: Node = null

## Theo dõi chính xác delta hiện đang đóng góp vào `bonus_layer.percent_bonus`
## để mỗi lần cập nhật/gỡ hiệu ứng luôn hoàn trả sạch sẽ 100%, không bao giờ lệch số!
var _applied_spd_pct_delta: float = 0.0
var _applied_armor_pct_delta: float = 0.0

## Lưu thêm buff tạm thời từ Kỹ năng (VD: Hò Hét Khiêu Khích +35% Giáp trong 7s)
var _temp_armor_buff_pct: float = 0.0
var _temp_armor_buff_timer: float = 0.0
var _was_stunned: bool = false
var _ui_emit_acc: float = 0.0


func bind(owner_combat: Node, stat_system: StatSystemScript = null) -> void:
	_owner_combat = owner_combat
	_stat_system = stat_system
	_sync_stat_bonuses()


func set_stat_system(stat_system: StatSystemScript) -> void:
	_remove_applied_deltas_from_stats()
	_stat_system = stat_system
	_sync_stat_bonuses()


## Áp dụng một `StatusEffect` mới lên mục tiêu
func apply_effect(effect: StatusEffectScript, source: Node = null) -> void:
	if effect == null:
		return
	var etype: int = int(effect.effect_type)
	var dur: float = maxf(0.1, effect.duration)
	var mag: float = effect.magnitude
	var prev_stunned: bool = is_stunned()

	if _active_effects.has(etype):
		var entry: Dictionary = _active_effects[etype]
		match etype:
			StatusEffectScript.EffectType.BURN:
				# BURN: cộng dồn tối đa 3 tầng & làm mới thời gian
				var cap: int = clampi(effect.max_stacks, 1, 3)
				entry["stacks"] = mini(int(entry["stacks"]) + 1, cap)
				entry["remaining"] = maxf(float(entry["remaining"]), dur)
				entry["duration"] = maxf(float(entry["duration"]), dur)
				entry["magnitude"] = maxf(float(entry["magnitude"]), mag)
				if source != null:
					entry["source"] = source
			StatusEffectScript.EffectType.SLOW:
				# SLOW: không cộng dồn, làm mới thời gian, giữ mức làm chậm mạnh hơn
				entry["stacks"] = 1
				entry["remaining"] = maxf(float(entry["remaining"]), dur)
				entry["duration"] = maxf(float(entry["duration"]), dur)
				entry["magnitude"] = maxf(float(entry["magnitude"]), mag)
			StatusEffectScript.EffectType.SHIELD:
				# SHIELD: làm mới lá chắn nếu lượng lá chắn mới lớn hơn hoặc cộng mới tối đa
				var new_shield: float = maxf(float(entry["shield_hp"]), mag)
				entry["shield_hp"] = new_shield
				entry["max_shield_hp"] = maxf(float(entry["max_shield_hp"]), new_shield)
				entry["remaining"] = maxf(float(entry["remaining"]), dur)
				entry["duration"] = maxf(float(entry["duration"]), dur)
			_:
				# BLEED, STUN, ARMOR_BREAK, CURSE: làm mới thời gian, giữ giá trị mạnh nhất
				entry["stacks"] = 1
				entry["remaining"] = maxf(float(entry["remaining"]), dur)
				entry["duration"] = maxf(float(entry["duration"]), dur)
				entry["magnitude"] = maxf(float(entry["magnitude"]), mag)
				if source != null:
					entry["source"] = source
		_active_effects[etype] = entry
	else:
		var init_shield: float = mag if etype == StatusEffectScript.EffectType.SHIELD else 0.0
		_active_effects[etype] = {
			"effect": effect.duplicate_effect(mag, dur),
			"effect_type": etype,
			"display_name": effect.display_name,
			"icon_glyph": effect.icon_glyph,
			"accent_color": effect.accent_color,
			"stacks": 1,
			"remaining": dur,
			"duration": dur,
			"tick_interval": maxf(0.1, effect.tick_interval) if effect.tick_interval > 0.0 else 0.0,
			"tick_acc": 0.0,
			"magnitude": mag,
			"shield_hp": init_shield,
			"max_shield_hp": init_shield,
			"source": source,
		}

	_sync_stat_bonuses()

	var cur_entry: Dictionary = _active_effects[etype]
	effect_applied.emit(etype, int(cur_entry["stacks"]), float(cur_entry["remaining"]))
	if etype == StatusEffectScript.EffectType.SHIELD:
		shield_changed.emit(get_total_shield(), get_max_shield())
	if is_stunned() != prev_stunned:
		_was_stunned = is_stunned()
		stun_state_changed.emit(_was_stunned)
	_emit_ui_snapshot()


## Áp dụng buff tăng % Giáp tạm thời (VD: kỹ năng Hò Hét Khiêu Khích của Hộ Vệ)
func apply_temp_armor_buff(bonus_pct: float, duration: float) -> void:
	_temp_armor_buff_pct = maxf(_temp_armor_buff_pct, bonus_pct)
	_temp_armor_buff_timer = maxf(_temp_armor_buff_timer, duration)
	_sync_stat_bonuses()
	_emit_ui_snapshot()


func remove_effect(effect_type: int) -> void:
	if not _active_effects.has(effect_type):
		return
	var prev_stunned: bool = is_stunned()
	_active_effects.erase(effect_type)
	_sync_stat_bonuses()
	effect_removed.emit(effect_type)
	if effect_type == StatusEffectScript.EffectType.SHIELD:
		shield_changed.emit(0.0, 0.0)
	if is_stunned() != prev_stunned:
		_was_stunned = is_stunned()
		stun_state_changed.emit(_was_stunned)
	_emit_ui_snapshot()


func clear_all_effects() -> void:
	var prev_stunned: bool = is_stunned()
	var keys_copy: Array = _active_effects.keys().duplicate()
	_active_effects.clear()
	_temp_armor_buff_pct = 0.0
	_temp_armor_buff_timer = 0.0
	_sync_stat_bonuses()
	for k in keys_copy:
		effect_removed.emit(int(k))
	shield_changed.emit(0.0, 0.0)
	if prev_stunned:
		_was_stunned = false
		stun_state_changed.emit(false)
	_emit_ui_snapshot()


func has_effect(effect_type: int) -> bool:
	return _active_effects.has(effect_type)


func get_effect_stacks(effect_type: int) -> int:
	if not _active_effects.has(effect_type):
		return 0
	return int((_active_effects[effect_type] as Dictionary)["stacks"])


func get_effect_remaining(effect_type: int) -> float:
	if not _active_effects.has(effect_type):
		return 0.0
	return float((_active_effects[effect_type] as Dictionary)["remaining"])


func is_stunned() -> bool:
	return _active_effects.has(StatusEffectScript.EffectType.STUN)


func get_total_shield() -> float:
	if not _active_effects.has(StatusEffectScript.EffectType.SHIELD):
		return 0.0
	return maxf(0.0, float((_active_effects[StatusEffectScript.EffectType.SHIELD] as Dictionary)["shield_hp"]))


func get_max_shield() -> float:
	if not _active_effects.has(StatusEffectScript.EffectType.SHIELD):
		return 0.0
	return maxf(0.0, float((_active_effects[StatusEffectScript.EffectType.SHIELD] as Dictionary)["max_shield_hp"]))


## Hấp thụ sát thương qua SHIELD trước khi trừ vào `current_hp`
## Trả về lượng sát thương đã bị lá chắn hấp thụ.
func absorb_with_shields(incoming_damage: float) -> float:
	if incoming_damage <= 0.0 or not _active_effects.has(StatusEffectScript.EffectType.SHIELD):
		return 0.0
	var entry: Dictionary = _active_effects[StatusEffectScript.EffectType.SHIELD]
	var cur_sh: float = float(entry["shield_hp"])
	var absorbed: float = minf(cur_sh, incoming_damage)
	cur_sh -= absorbed
	entry["shield_hp"] = cur_sh
	_active_effects[StatusEffectScript.EffectType.SHIELD] = entry
	if cur_sh <= 0.01:
		remove_effect(StatusEffectScript.EffectType.SHIELD)
	else:
		shield_changed.emit(cur_sh, float(entry["max_shield_hp"]))
		_emit_ui_snapshot()
	return absorbed


## Giảm 50% hiệu quả hồi máu khi dính CURSE
func get_heal_multiplier() -> float:
	if not _active_effects.has(StatusEffectScript.EffectType.CURSE):
		return 1.0
	var reduce_ratio: float = float((_active_effects[StatusEffectScript.EffectType.CURSE] as Dictionary)["magnitude"])
	return clampf(1.0 - reduce_ratio, 0.10, 1.0)


## Hệ số tốc độ cho thực thể không gắn `CharacterStatSystem` (Quái/Boss)
func get_speed_multiplier() -> float:
	if not _active_effects.has(StatusEffectScript.EffectType.SLOW):
		return 1.0
	var slow_ratio: float = float((_active_effects[StatusEffectScript.EffectType.SLOW] as Dictionary)["magnitude"])
	return clampf(1.0 - slow_ratio, 0.20, 1.0)


## Hệ số Giáp cho thực thể không gắn `CharacterStatSystem` (Quái/Boss)
func get_armor_multiplier() -> float:
	var pct: float = _temp_armor_buff_pct
	if _active_effects.has(StatusEffectScript.EffectType.ARMOR_BREAK):
		pct -= float((_active_effects[StatusEffectScript.EffectType.ARMOR_BREAK] as Dictionary)["magnitude"])
	return maxf(0.10, 1.0 + pct)


## Đồng bộ tự động hiệu ứng SLOW & ARMOR_BREAK (+ Buff Giáp) vào lớp `BonusStats.percent_bonus`
func _sync_stat_bonuses() -> void:
	if _stat_system == null:
		return
	var desired_spd_delta: float = 0.0
	if _active_effects.has(StatusEffectScript.EffectType.SLOW):
		desired_spd_delta = -float((_active_effects[StatusEffectScript.EffectType.SLOW] as Dictionary)["magnitude"])

	var desired_armor_delta: float = _temp_armor_buff_pct
	if _active_effects.has(StatusEffectScript.EffectType.ARMOR_BREAK):
		desired_armor_delta -= float((_active_effects[StatusEffectScript.EffectType.ARMOR_BREAK] as Dictionary)["magnitude"])

	var spd_diff: float = desired_spd_delta - _applied_spd_pct_delta
	var armor_diff: float = desired_armor_delta - _applied_armor_pct_delta

	if absf(spd_diff) > 0.0001 or absf(armor_diff) > 0.0001:
		_stat_system.bonus_layer.add_percent("move_speed", spd_diff)
		_stat_system.bonus_layer.add_percent("armor", armor_diff)
		_applied_spd_pct_delta = desired_spd_delta
		_applied_armor_pct_delta = desired_armor_delta
		_stat_system.recalculate_stats(false)


func _remove_applied_deltas_from_stats() -> void:
	if _stat_system == null:
		return
	if absf(_applied_spd_pct_delta) > 0.0001 or absf(_applied_armor_pct_delta) > 0.0001:
		_stat_system.bonus_layer.add_percent("move_speed", -_applied_spd_pct_delta)
		_stat_system.bonus_layer.add_percent("armor", -_applied_armor_pct_delta)
		_applied_spd_pct_delta = 0.0
		_applied_armor_pct_delta = 0.0
		_stat_system.recalculate_stats(false)


func _physics_process(delta: float) -> void:
	tick_effects(delta)


## Tách riêng `tick_effects(delta)` để test headless có thể gọi chính xác theo bước thời gian!
func tick_effects(delta: float) -> void:
	var changed: bool = false

	if _temp_armor_buff_timer > 0.0:
		_temp_armor_buff_timer -= delta
		if _temp_armor_buff_timer <= 0.0:
			_temp_armor_buff_timer = 0.0
			_temp_armor_buff_pct = 0.0
			_sync_stat_bonuses()
			changed = true

	if _active_effects.is_empty():
		if changed:
			_emit_ui_snapshot()
		elif _temp_armor_buff_timer > 0.0:
			_ui_emit_acc += delta
			if _ui_emit_acc >= 0.12:
				_ui_emit_acc = 0.0
				_emit_ui_snapshot()
		return

	var to_remove: Array[int] = []
	for etype_key in _active_effects.keys():
		var etype: int = int(etype_key)
		var entry: Dictionary = _active_effects[etype]
		entry["remaining"] = float(entry["remaining"]) - delta

		# Xử lý DoT mỗi `tick_interval` giây (BURN = Magic × stacks; BLEED = % MaxHP Physical)
		var interval: float = float(entry["tick_interval"])
		if interval > 0.0 and (etype == StatusEffectScript.EffectType.BURN or etype == StatusEffectScript.EffectType.BLEED):
			entry["tick_acc"] = float(entry["tick_acc"]) + delta
			while float(entry["tick_acc"]) >= interval:
				entry["tick_acc"] = float(entry["tick_acc"]) - interval
				var src_node: Node = entry.get("source", null) as Node
				if etype == StatusEffectScript.EffectType.BURN:
					var burn_dmg: float = float(entry["magnitude"]) * float(int(entry["stacks"])) * interval
					dot_tick_triggered.emit(etype, burn_dmg, true, src_node)
				elif etype == StatusEffectScript.EffectType.BLEED:
					var target_max_hp: float = 100.0
					if _owner_combat != null and _owner_combat.has_method("get_max_hp"):
						target_max_hp = float(_owner_combat.call("get_max_hp"))
					var bleed_dmg: float = maxf(1.0, target_max_hp * float(entry["magnitude"]) * interval)
					dot_tick_triggered.emit(etype, bleed_dmg, false, src_node)

		if float(entry["remaining"]) <= 0.0:
			to_remove.append(etype)
		else:
			_active_effects[etype] = entry

	for rem_type in to_remove:
		remove_effect(rem_type)
		changed = true

	if not changed:
		_ui_emit_acc += delta
		if _ui_emit_acc >= 0.12:
			_ui_emit_acc = 0.0
			_emit_ui_snapshot()


func get_active_snapshots() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for etype_key in _active_effects.keys():
		var e: Dictionary = _active_effects[etype_key]
		out.append({
			"effect_type": int(e["effect_type"]),
			"key": StatusEffectScript.get_type_key(int(e["effect_type"])),
			"display_name": str(e["display_name"]),
			"icon_glyph": str(e["icon_glyph"]),
			"accent_color": e["accent_color"] as Color,
			"stacks": int(e["stacks"]),
			"remaining": maxf(0.0, float(e["remaining"])),
			"duration": maxf(0.1, float(e["duration"])),
			"shield_hp": float(e["shield_hp"]),
		})
	if _temp_armor_buff_timer > 0.0 and _temp_armor_buff_pct > 0.001:
		out.append({
			"effect_type": 99,
			"key": "ARMOR_UP",
			"display_name": "Tăng Giáp +%d%%" % int(round(_temp_armor_buff_pct * 100.0)),
			"icon_glyph": "🔰",
			"accent_color": Color(0.45, 0.92, 0.56),
			"stacks": 1,
			"remaining": _temp_armor_buff_timer,
			"duration": 7.0,
			"shield_hp": 0.0,
		})
	return out


func _emit_ui_snapshot() -> void:
	effects_changed.emit(get_active_snapshots())
