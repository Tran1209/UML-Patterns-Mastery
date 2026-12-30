extends Control
class_name StatAllocationHUD

const Config = preload("res://scripts/gameplay/Stats/StatConfig.gd")
const StatSystem = preload("res://scripts/gameplay/Stats/CharacterStatSystem.gd")

## ============================================================================
## GIAO DIỆN BẢNG CỘNG ĐIỂM CHỈ SỐ 80 CẤP ĐỘ (TÁCH BIỆT HOÀN TOÀN LOGIC QUA SIGNAL)
## ============================================================================
## Phím tắt mở/đóng: [K]
## Hỗ trợ: Cộng nhanh -1 / +1 / +5 / +10, Xem trước (Current -> Preview),
## Hiển thị lượng tăng của 1 điểm kế tiếp (`get_next_point_gain`) + cảnh báo Soft Cap / Hard Cap,
## Nút Xác nhận, Hoàn tác, và Tẩy toàn bộ điểm.

signal allocation_confirmed()
signal save_requested()
signal load_requested()
signal new_game_requested()

var stat_system: StatSystem = null

var _backdrop: ColorRect = null
var _panel: PanelContainer = null
var _header_lvl_lbl: Label = null
var _avail_pts_lbl: Label = null
var _summary_box_lbl: Label = null
var _confirm_btn: Button = null
var _cancel_btn: Button = null
var _reset_btn: Button = null
var _open_hud_badge_btn: Button = null
var _rows: Dictionary = {} # stat_type -> Dictionary of row labels/buttons


func setup(p_stat_system: StatSystem, parent_hud: Control) -> void:
	stat_system = p_stat_system
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent_hud.add_child(self)

	_build_ui()

	# Lắng nghe Signal một chiều từ hệ thống Logic (Zero tight coupling!)
	stat_system.level_changed.connect(func(_o: int, _n: int, _ap: int) -> void: refresh_ui())
	stat_system.pending_points_changed.connect(func(_pd: Dictionary, _rem: int) -> void: refresh_ui())
	stat_system.stats_recalculated.connect(func(_snap: RefCounted) -> void: refresh_ui())
	stat_system.stats_reset.connect(func(_ref: int) -> void: refresh_ui())
	refresh_ui()


func _make_style(bg: Color, border: Color, bw: int = 2, rad: int = 10, pad: int = 12) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(rad)
	s.set_content_margin_all(pad)
	return s


func _build_ui() -> void:
	# Nút báo điểm tiềm năng nổi gọn ở góc trái dưới bảng Nhiệm Vụ (không đè lên nút Nhận Thưởng NV)
	_open_hud_badge_btn = Button.new()
	_open_hud_badge_btn.position = Vector2(14.0, 288.0)
	_open_hud_badge_btn.custom_minimum_size = Vector2(235.0, 34.0)
	_open_hud_badge_btn.focus_mode = Control.FOCUS_NONE
	_open_hud_badge_btn.add_theme_font_size_override("font_size", 12)
	_open_hud_badge_btn.add_theme_stylebox_override("normal", _make_style(Color(0.08, 0.11, 0.18, 0.90), Color(0.35, 0.85, 1.0, 0.85), 1, 8, 6))
	_open_hud_badge_btn.pressed.connect(toggle_panel)
	add_child(_open_hud_badge_btn)

	_backdrop = ColorRect.new()
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.color = Color(0.02, 0.03, 0.05, 0.64)
	_backdrop.visible = false
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_backdrop)

	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.offset_left = -430.0
	_panel.offset_right = 430.0
	_panel.offset_top = -255.0
	_panel.offset_bottom = 255.0
	_panel.visible = false
	_panel.add_theme_stylebox_override("panel", _make_style(Color(0.06, 0.08, 0.13, 0.97), Color(0.32, 0.84, 1.0, 0.95), 2, 12, 16))
	add_child(_panel)

	var main_vb := VBoxContainer.new()
	main_vb.add_theme_constant_override("separation", 10)
	_panel.add_child(main_vb)

	# Thanh tiêu đề
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 12)
	main_vb.add_child(hdr)

	_header_lvl_lbl = Label.new()
	_header_lvl_lbl.text = "📊 BẢNG CỘNG ĐIỂM CHỈ SỐ (Lv.1 / 80)"
	_header_lvl_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_header_lvl_lbl.add_theme_font_size_override("font_size", 17)
	_header_lvl_lbl.add_theme_color_override("font_color", Color(0.45, 0.94, 1.0))
	hdr.add_child(_header_lvl_lbl)

	_avail_pts_lbl = Label.new()
	_avail_pts_lbl.text = "Điểm còn lại: 0"
	_avail_pts_lbl.add_theme_font_size_override("font_size", 15)
	_avail_pts_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.30))
	hdr.add_child(_avail_pts_lbl)

	var close_b := Button.new()
	close_b.text = "✖ Đóng [K]"
	close_b.focus_mode = Control.FOCUS_NONE
	close_b.add_theme_font_size_override("font_size", 12)
	close_b.pressed.connect(close_panel)
	hdr.add_child(close_b)

	# 5 Dòng thuộc tính: HP, STR, INT, DEF, SPD
	var rows_vb := VBoxContainer.new()
	rows_vb.add_theme_constant_override("separation", 6)
	main_vb.add_child(rows_vb)

	for st in Config.get_all_stat_types():
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _make_style(Color(0.10, 0.13, 0.19, 0.94), Color(0.24, 0.36, 0.52, 0.75), 1, 8, 8))
		rows_vb.add_child(card)

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 8)
		card.add_child(hb)

		var name_l := Label.new()
		name_l.custom_minimum_size = Vector2(145.0, 0.0)
		name_l.text = Config.get_stat_display_name(st)
		name_l.add_theme_font_size_override("font_size", 13)
		name_l.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
		hb.add_child(name_l)

		var pts_l := Label.new()
		pts_l.custom_minimum_size = Vector2(92.0, 0.0)
		pts_l.add_theme_font_size_override("font_size", 13)
		hb.add_child(pts_l)

		var val_l := Label.new()
		val_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		val_l.add_theme_font_size_override("font_size", 12)
		hb.add_child(val_l)

		var cap_l := Label.new()
		cap_l.custom_minimum_size = Vector2(165.0, 0.0)
		cap_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		cap_l.add_theme_font_size_override("font_size", 11)
		hb.add_child(cap_l)

		var btns_list: Array[Button] = []
		for step_val in [-1, 1, 5, 10]:
			var b := Button.new()
			b.text = ("%+d" % step_val)
			b.custom_minimum_size = Vector2(40.0, 30.0)
			b.focus_mode = Control.FOCUS_NONE
			b.add_theme_font_size_override("font_size", 12)
			var cap_st: int = st
			var cap_amt: int = step_val
			b.pressed.connect(func() -> void:
				if stat_system != null:
					stat_system.add_pending_point(cap_st, cap_amt)
			)
			hb.add_child(b)
			btns_list.append(b)

		_rows[st] = {
			"pts_lbl": pts_l,
			"val_lbl": val_l,
			"cap_lbl": cap_l,
			"btns": btns_list,
		}

	# Hộp tổng hợp chỉ số thực chiến (Current -> Preview)
	var sum_card := PanelContainer.new()
	sum_card.add_theme_stylebox_override("panel", _make_style(Color(0.08, 0.11, 0.15, 0.94), Color(0.95, 0.78, 0.28, 0.70), 1, 8, 10))
	main_vb.add_child(sum_card)

	_summary_box_lbl = Label.new()
	_summary_box_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_summary_box_lbl.add_theme_font_size_override("font_size", 12)
	_summary_box_lbl.add_theme_color_override("font_color", Color(0.88, 0.94, 0.98))
	sum_card.add_child(_summary_box_lbl)

	# Thanh nút hành động dưới cùng: Lưu/Nạp/Tạo mới (trái) + Tẩy điểm/Hoàn tác/Xác nhận (phải)
	var act_hb := HBoxContainer.new()
	act_hb.add_theme_constant_override("separation", 8)
	main_vb.add_child(act_hb)

	var save_b := Button.new()
	save_b.text = "💾 Lưu [F5]"
	save_b.custom_minimum_size = Vector2(96.0, 38.0)
	save_b.focus_mode = Control.FOCUS_NONE
	save_b.pressed.connect(func() -> void: save_requested.emit())
	act_hb.add_child(save_b)

	var load_b := Button.new()
	load_b.text = "📂 Nạp [F8]"
	load_b.custom_minimum_size = Vector2(96.0, 38.0)
	load_b.focus_mode = Control.FOCUS_NONE
	load_b.pressed.connect(func() -> void: load_requested.emit())
	act_hb.add_child(load_b)

	var new_b := Button.new()
	new_b.text = "🌱 Mới [F10]"
	new_b.custom_minimum_size = Vector2(102.0, 38.0)
	new_b.focus_mode = Control.FOCUS_NONE
	new_b.pressed.connect(func() -> void: new_game_requested.emit())
	act_hb.add_child(new_b)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	act_hb.add_child(spacer)

	_reset_btn = Button.new()
	_reset_btn.text = "♻ Tẩy Điểm"
	_reset_btn.custom_minimum_size = Vector2(120.0, 38.0)
	_reset_btn.focus_mode = Control.FOCUS_NONE
	_reset_btn.pressed.connect(func() -> void:
		if stat_system != null:
			stat_system.reset_all_stats()
	)
	act_hb.add_child(_reset_btn)

	_cancel_btn = Button.new()
	_cancel_btn.text = "✖ Hoàn Tác"
	_cancel_btn.custom_minimum_size = Vector2(120.0, 38.0)
	_cancel_btn.focus_mode = Control.FOCUS_NONE
	_cancel_btn.pressed.connect(func() -> void:
		if stat_system != null:
			stat_system.cancel_allocation()
	)
	act_hb.add_child(_cancel_btn)

	_confirm_btn = Button.new()
	_confirm_btn.text = "✔ XÁC NHẬN CỘNG"
	_confirm_btn.custom_minimum_size = Vector2(165.0, 38.0)
	_confirm_btn.focus_mode = Control.FOCUS_NONE
	_confirm_btn.pressed.connect(func() -> void:
		if stat_system != null and stat_system.confirm_allocation():
			allocation_confirmed.emit()
	)
	act_hb.add_child(_confirm_btn)


func is_open() -> bool:
	return _panel != null and _panel.visible


func toggle_panel() -> void:
	if is_open():
		close_panel()
	else:
		open_panel()


func open_panel() -> void:
	if _panel == null:
		return
	_backdrop.visible = true
	_panel.visible = true
	refresh_ui()


func close_panel() -> void:
	if _panel != null:
		_panel.visible = false
	if _backdrop != null:
		_backdrop.visible = false


func refresh_ui() -> void:
	if stat_system == null or _open_hud_badge_btn == null:
		return

	var rep: Dictionary = stat_system.get_preview_report()
	var cur = rep["current"]
	var prv = rep["preview"]
	var rem_pts: int = int(rep["remaining_points"])
	var has_pend: bool = bool(rep["has_pending"])
	var per_stat: Dictionary = rep["per_stat"]

	if stat_system.available_points > 0:
		_open_hud_badge_btn.text = "✨ Cộng Chỉ Số [K] (+%d điểm mới!)" % stat_system.available_points
		_open_hud_badge_btn.add_theme_color_override("font_color", Color(1.0, 0.90, 0.30))
	else:
		_open_hud_badge_btn.text = "📊 Bảng Chỉ Số [K] (Lv.%d/%d)" % [stat_system.level, Config.MAX_LEVEL]
		_open_hud_badge_btn.add_theme_color_override("font_color", Color(0.78, 0.92, 1.0))

	if not is_open():
		return

	_header_lvl_lbl.text = "📊 BẢNG CỘNG ĐIỂM CHỈ SỐ — CẤP %d / %d (Tối đa 237 điểm)" % [stat_system.level, Config.MAX_LEVEL]
	_avail_pts_lbl.text = "Điểm khả dụng: %d" % rem_pts

	for st in Config.get_all_stat_types():
		var info: Dictionary = per_stat[st]
		var row: Dictionary = _rows[st]
		var alloc_p: int = int(info["allocated"])
		var pend_p: int = int(info["pending"])
		var next_g: float = float(info["next_gain"])
		var cap_st: int = int(info["cap_status"])
		var warn: String = str(info["warning"])

		var pts_lbl: Label = row["pts_lbl"] as Label
		pts_lbl.text = ("%d (+%d) đ" % [alloc_p, pend_p]) if pend_p > 0 else ("%d điểm" % alloc_p)
		pts_lbl.add_theme_color_override("font_color", Color(0.38, 1.0, 0.62) if pend_p > 0 else Color(0.88, 0.92, 0.96))

		var val_lbl: Label = row["val_lbl"] as Label
		val_lbl.text = _format_stat_line(st, cur, prv, next_g)

		var cap_lbl: Label = row["cap_lbl"] as Label
		if warn.is_empty():
			cap_lbl.text = "Hiệu quả 100%"
			cap_lbl.add_theme_color_override("font_color", Color(0.45, 0.94, 0.62))
		else:
			cap_lbl.text = warn
			var wc: Color = Color(1.0, 0.32, 0.32) if cap_st == Config.CapStatus.HARD_CAP_MAX else (
				Color(1.0, 0.56, 0.22) if cap_st == Config.CapStatus.SOFT_CAP_40 else Color(1.0, 0.84, 0.28)
			)
			cap_lbl.add_theme_color_override("font_color", wc)

		var btns: Array = row["btns"]
		(btns[0] as Button).disabled = (pend_p <= 0)
		var lock_add: bool = (rem_pts <= 0) or (cap_st == Config.CapStatus.HARD_CAP_MAX)
		for bi in [1, 2, 3]:
			(btns[bi] as Button).disabled = lock_add

	_summary_box_lbl.text = (
		"♥ Máu: %.0f → %.0f   |   💧 Mana: %.0f → %.0f   |   ⚔ ST Vật lý: %.1f → %.1f   |   ✨ ST Phép: %.1f → %.1f\n"
		+ "🛡 Giáp: %.1f → %.1f (Giảm %.1f%% ST Vật lý / %.1f%% ST Phép)   |   👟 Tốc chạy: %.1f → %.1f (+%.1f%%)"
	) % [
		cur.max_hp, prv.max_hp, cur.max_mana, prv.max_mana,
		cur.physical_damage, prv.physical_damage, cur.magic_damage, prv.magic_damage,
		cur.armor, prv.armor, prv.phys_damage_reduction_pct * 100.0, prv.magic_damage_reduction_pct * 100.0,
		cur.move_speed, prv.move_speed, prv.spd_bonus_pct * 100.0
	]

	_confirm_btn.disabled = not has_pend
	_cancel_btn.disabled = not has_pend
	_reset_btn.disabled = (stat_system.allocated_layer.get_total_allocated() <= 0 and not has_pend)


func _format_stat_line(st: int, cur: RefCounted, prv: RefCounted, next_gain: float) -> String:
	match st:
		Config.StatType.HP:
			return "MaxHP: %.0f → %.0f  (Điểm kế: +%.1f HP)" % [cur.max_hp, prv.max_hp, next_gain]
		Config.StatType.STR:
			return "ST Vật lý: %.1f → %.1f  (Điểm kế: +%.2f)" % [cur.physical_damage, prv.physical_damage, next_gain]
		Config.StatType.INT:
			var mana_nxt: float = stat_system.get_next_int_mana_gain(true)
			return "ST Phép: %.1f → %.1f | Mana: %.0f → %.0f  (Kế: +%.2f Phép, +%.1f MP)" % [
				cur.magic_damage, prv.magic_damage, cur.max_mana, prv.max_mana, next_gain, mana_nxt
			]
		Config.StatType.DEF:
			return "Giáp: %.1f → %.1f  (Điểm kế: +%.2f Giáp)" % [cur.armor, prv.armor, next_gain]
		Config.StatType.SPD:
			if next_gain <= 0.001:
				return "Tốc chạy: %.1f → %.1f  (Đạt tối đa +50%%)" % [cur.move_speed, prv.move_speed]
			return "Tốc chạy: %.1f → %.1f  (Điểm kế: +%.2f tốc)" % [cur.move_speed, prv.move_speed, next_gain]
	return ""
