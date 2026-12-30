extends Control
class_name CombatSkillHUD

const SkillDataScript = preload("res://scripts/gameplay/Combat/SkillData.gd")
const ClassSkillMgrScript = preload("res://scripts/gameplay/Combat/ClassSkillManager.gd")
const CombatCompScript = preload("res://scripts/gameplay/Combat/CombatComponent.gd")
const StatSystemScript = preload("res://scripts/gameplay/Stats/CharacterStatSystem.gd")

## ============================================================================
## GIAO DIỆN THANH KỸ NĂNG 4+1, HIỆU ỨNG TRẠNG THÁI & BẢNG CHUYỂN CHỨC LV.20/LV.50
## ============================================================================
## - 4 Ô Kỹ năng chủ động (Q, E, R, T) với hiệu ứng QUÉT TRÒN COOLDOWN + số đếm ngược,
##   TỐI MÀU khi thiếu Mana, và biểu tượng khóa khi chưa đạt Lv.50.
## - 1 Ô Nội tại (P) + 1 Ô Lướt Dash (Space, CD 3s, I-Frame 0.35s).
## - Dải Icon Hiệu ứng Trạng thái + số tầng + đếm ngược (lắng nghe Signal từ StatusEffectManager).
## - Cảnh báo nổi bật khi chạm mốc Lv.20 (Mở Chuyển Chức) & Lv.50 (Thức Tỉnh Ultimate T)
##   kèm Bảng chọn 1 trong 4 nhánh nghề (Đấu Sĩ / Pháp Sư / Sát Thủ / Hộ Vệ).

signal skill_slot_clicked(slot_idx: int)
signal dash_slot_clicked()


## Widget ô kỹ năng tự vẽ vòng quét Cooldown tròn (`_draw`) + phủ tối khi thiếu Mana
class SkillSlotControl extends Control:
	var hotkey_text: String = "Q"
	var glyph_text: String = "⚔️"
	var title_text: String = "Kỹ năng"
	var mana_cost: float = 0.0
	var accent_color: Color = Color(0.35, 0.85, 1.0)
	var cd_remaining: float = 0.0
	var cd_max: float = 1.0
	var is_locked: bool = false
	var lock_level: int = 1
	var is_low_mana: bool = false
	var is_passive: bool = false
	var icon_tex: Texture2D = null
	var on_clicked: Callable = Callable()

	func _init() -> void:
		custom_minimum_size = Vector2(74.0, 74.0)
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed and not is_passive:
				if on_clicked.is_valid():
					on_clicked.call()
				accept_event()

	func _draw() -> void:
		var rect := Rect2(Vector2.ZERO, size)
		var bg_col := Color(0.07, 0.09, 0.14, 0.94)
		if is_locked:
			bg_col = Color(0.05, 0.05, 0.07, 0.92)
		elif is_low_mana:
			bg_col = Color(0.05, 0.07, 0.14, 0.94)

		var border_col: Color = accent_color
		if is_locked:
			border_col = Color(0.38, 0.40, 0.46, 0.85)
		elif is_low_mana:
			border_col = Color(0.28, 0.45, 0.78, 0.80)
		elif cd_remaining > 0.01:
			border_col = accent_color.darkened(0.45)

		draw_rect(rect, bg_col, true)
		draw_rect(rect, border_col, false, 2.2)

		# Vẽ Texture icon nếu SkillData có gán icon PNG, ngược lại vẽ biểu tượng glyph sắc nét
		var font: Font = ThemeDB.fallback_font
		if icon_tex != null:
			var tint := Color(0.38, 0.44, 0.58, 0.85) if (is_locked or is_low_mana) else Color.WHITE
			draw_texture_rect(icon_tex, Rect2(Vector2(6, 6), size - Vector2(12, 18)), false, tint)
		else:
			var g_col := Color(0.45, 0.48, 0.55, 0.7) if is_locked else (Color(0.46, 0.58, 0.82, 0.75) if is_low_mana else Color(1.0, 1.0, 1.0, 0.25 if cd_remaining > 0.01 else 1.0))
			draw_string(font, Vector2(0.0, size.y * 0.54), glyph_text, HORIZONTAL_ALIGNMENT_CENTER, size.x, 24, g_col)

		# Tên kỹ năng rút gọn ở mép dưới
		var short_name: String = title_text if title_text.length() <= 11 else (title_text.substr(0, 10) + "…")
		var n_col := Color(0.62, 0.65, 0.70) if (is_locked or is_low_mana) else Color(0.92, 0.95, 1.0)
		draw_string(font, Vector2(2.0, size.y - 6.0), short_name, HORIZONTAL_ALIGNMENT_CENTER, size.x - 4.0, 10, n_col)

		# Phủ tối màu xanh thẫm khi thiếu Mana (chỉ hiện khi kỹ năng không đang hồi chiêu tránh chồng chữ!)
		if is_low_mana and not is_locked and not is_passive and cd_remaining <= 0.01:
			draw_rect(rect, Color(0.04, 0.08, 0.22, 0.56), true)
			draw_string(font, Vector2(0.0, size.y * 0.44), "THIẾU MP", HORIZONTAL_ALIGNMENT_CENTER, size.x, 10, Color(0.55, 0.78, 1.0))

		# Quét tròn Cooldown theo chiều kim đồng hồ + số đếm ngược ở tâm
		if cd_remaining > 0.01 and not is_locked and not is_passive:
			var ratio: float = clampf(cd_remaining / maxf(0.05, cd_max), 0.0, 1.0)
			var center := size * 0.5
			var radius: float = maxf(size.x, size.y) * 0.72
			var segs: int = maxi(4, int(ceil(ratio * 28.0)))
			var pts := PackedVector2Array()
			pts.append(center)
			var start_ang: float = -PI * 0.5
			var sweep_ang: float = ratio * TAU
			for s_i in range(segs + 1):
				var a: float = start_ang + sweep_ang * (float(s_i) / float(segs))
				var p := center + Vector2(cos(a), sin(a)) * radius
				p.x = clampf(p.x, 1.0, size.x - 1.0)
				p.y = clampf(p.y, 1.0, size.y - 1.0)
				pts.append(p)
			if pts.size() >= 3:
				draw_colored_polygon(pts, Color(0.02, 0.03, 0.06, 0.74))
			var cd_txt: String = ("%.1f" % cd_remaining) if cd_remaining < 10.0 else ("%d" % int(ceil(cd_remaining)))
			draw_string(font, Vector2(0.0, size.y * 0.56), cd_txt, HORIZONTAL_ALIGNMENT_CENTER, size.x, 20, Color(1.0, 0.94, 0.42))

		# Phủ khóa cấp độ (VD: Ultimate Lv.50)
		if is_locked:
			draw_rect(rect, Color(0.02, 0.02, 0.04, 0.62), true)
			draw_string(font, Vector2(0.0, size.y * 0.58), "🔒Lv.%d" % lock_level, HORIZONTAL_ALIGNMENT_CENTER, size.x, 12, Color(0.95, 0.78, 0.36))

		# Huy hiệu phím tắt góc trên trái
		var hk_bg := Rect2(Vector2(2, 2), Vector2(22, 16))
		draw_rect(hk_bg, Color(0.06, 0.08, 0.12, 0.92), true)
		draw_string(font, Vector2(2.0, 14.0), hotkey_text, HORIZONTAL_ALIGNMENT_CENTER, 22.0, 11, Color(1.0, 0.90, 0.42))

		# Chi phí Mana góc trên phải
		if mana_cost > 0.0 and not is_passive:
			var mp_col := Color(1.0, 0.42, 0.42) if is_low_mana else Color(0.45, 0.86, 1.0)
			draw_string(font, Vector2(size.x - 32.0, 14.0), "%d" % int(round(mana_cost)), HORIZONTAL_ALIGNMENT_RIGHT, 28.0, 10, mp_col)


var skill_manager: ClassSkillMgrScript = null
var combat_comp: CombatCompScript = null
var stat_system: StatSystemScript = null

var _slot_widgets: Array[SkillSlotControl] = []
var _passive_widget: SkillSlotControl = null
var _dash_widget: SkillSlotControl = null
var _class_badge_lbl: Label = null
var _shield_bar_lbl: Label = null
var _status_strip: HBoxContainer = null

var _lv20_alert_btn: Button = null
var _milestone_banner: PanelContainer = null
var _milestone_title_lbl: Label = null
var _milestone_desc_lbl: Label = null
var _milestone_timer: float = 0.0

var _class_modal_backdrop: ColorRect = null
var _class_modal_panel: PanelContainer = null
var _dash_cd_ref: float = 0.0
var _dash_cd_max_ref: float = 3.0


func setup(p_skill_mgr: ClassSkillMgrScript, p_combat: CombatCompScript, p_stat_sys: StatSystemScript, parent_hud: Control) -> void:
	skill_manager = p_skill_mgr
	combat_comp = p_combat
	stat_system = p_stat_sys
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent_hud.add_child(self)

	_build_skill_dock_ui()
	_build_milestone_and_class_modal()

	# Lắng nghe toàn bộ Signal từ hệ thống Logic (Zero tight coupling)
	if skill_manager != null:
		skill_manager.skills_updated.connect(_on_skills_updated)
		skill_manager.class_changed.connect(_on_class_changed)
		skill_manager.cooldowns_updated.connect(_on_cooldowns_updated)
		skill_manager.milestone_alert_triggered.connect(_on_milestone_alert)
	if combat_comp != null and combat_comp.status_manager != null:
		combat_comp.status_manager.effects_changed.connect(_on_status_effects_changed)
		combat_comp.status_manager.shield_changed.connect(_on_shield_changed)
	if stat_system != null:
		stat_system.level_changed.connect(func(_o: int, _n: int, _a: int) -> void: _refresh_all_slots())

	_refresh_all_slots()


func _make_style(bg: Color, border: Color, bw: int = 2, rad: int = 10, pad: int = 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(rad)
	s.set_content_margin_all(pad)
	return s


func _build_skill_dock_ui() -> void:
	# 1. Dải Icon Hiệu Ứng Trạng Thái + Đếm ngược (nằm ngay trên Thanh Kỹ Năng)
	_status_strip = HBoxContainer.new()
	_status_strip.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_status_strip.offset_left = -280.0
	_status_strip.offset_right = 280.0
	_status_strip.offset_top = -226.0
	_status_strip.offset_bottom = -198.0
	_status_strip.alignment = BoxContainer.ALIGNMENT_CENTER
	_status_strip.add_theme_constant_override("separation", 6)
	_status_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_status_strip)

	# 2. Thanh Kỹ Năng 4+1 + Dash (nằm gọn phía trên thanh HP/MP ở đáy màn hình)
	var dock := PanelContainer.new()
	dock.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	dock.offset_left = -284.0
	dock.offset_right = 284.0
	dock.offset_top = -196.0
	dock.offset_bottom = -106.0
	dock.add_theme_stylebox_override("panel", _make_style(Color(0.05, 0.07, 0.11, 0.86), Color(0.28, 0.72, 0.96, 0.72), 1, 10, 6))
	add_child(dock)

	var dvb := VBoxContainer.new()
	dvb.add_theme_constant_override("separation", 3)
	dock.add_child(dvb)

	var hdr_row := HBoxContainer.new()
	hdr_row.add_theme_constant_override("separation", 10)
	dvb.add_child(hdr_row)

	_class_badge_lbl = Label.new()
	_class_badge_lbl.text = "⚔️ Nghề: Tân Thủ (Chuyển chức tại Lv.20 [U] · Ultimate Lv.50 [T])"
	_class_badge_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_class_badge_lbl.add_theme_font_size_override("font_size", 11)
	_class_badge_lbl.add_theme_color_override("font_color", Color(0.98, 0.88, 0.45))
	hdr_row.add_child(_class_badge_lbl)

	_shield_bar_lbl = Label.new()
	_shield_bar_lbl.text = ""
	_shield_bar_lbl.add_theme_font_size_override("font_size", 11)
	_shield_bar_lbl.add_theme_color_override("font_color", Color(0.38, 0.95, 1.0))
	hdr_row.add_child(_shield_bar_lbl)

	var slots_hb := HBoxContainer.new()
	slots_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	slots_hb.add_theme_constant_override("separation", 8)
	dvb.add_child(slots_hb)

	_slot_widgets.clear()
	for i in range(4):
		var w := SkillSlotControl.new()
		w.custom_minimum_size = Vector2(76.0, 64.0)
		w.hotkey_text = SkillDataScript.get_slot_hotkey(i)
		var captured_i: int = i
		w.on_clicked = func() -> void: skill_slot_clicked.emit(captured_i)
		slots_hb.add_child(w)
		_slot_widgets.append(w)

	# 1 Ô Nội tại (P)
	_passive_widget = SkillSlotControl.new()
	_passive_widget.custom_minimum_size = Vector2(72.0, 64.0)
	_passive_widget.hotkey_text = "P"
	_passive_widget.is_passive = true
	slots_hb.add_child(_passive_widget)

	# 1 Ô Né đòn / Lướt (Space — Cooldown 3s, I-Frame 0.35s)
	_dash_widget = SkillSlotControl.new()
	_dash_widget.custom_minimum_size = Vector2(72.0, 64.0)
	_dash_widget.hotkey_text = "SPC"
	_dash_widget.glyph_text = "💨"
	_dash_widget.title_text = "Lướt I-Frame"
	_dash_widget.accent_color = Color(0.35, 0.95, 1.0)
	_dash_widget.tooltip_text = "Né đòn / Lướt [Space / Shift]\nCooldown: 3.0s | Miễn thương I-Frame: 0.35s đầu"
	_dash_widget.on_clicked = func() -> void: dash_slot_clicked.emit()
	slots_hb.add_child(_dash_widget)


func _build_milestone_and_class_modal() -> void:
	# Nút cảnh báo nổi góc trái khi đạt Lv.20 chưa chuyển chức (nằm gọn dưới nút Bảng Chỉ Số [K])
	_lv20_alert_btn = Button.new()
	_lv20_alert_btn.position = Vector2(14.0, 330.0)
	_lv20_alert_btn.custom_minimum_size = Vector2(260.0, 38.0)
	_lv20_alert_btn.focus_mode = Control.FOCUS_NONE
	_lv20_alert_btn.text = "🌟 ĐẠT CẤP 20 — BẤM [U] CHỌN CHUYỂN CHỨC!"
	_lv20_alert_btn.add_theme_font_size_override("font_size", 12)
	_lv20_alert_btn.add_theme_color_override("font_color", Color(1.0, 0.96, 0.72))
	_lv20_alert_btn.add_theme_stylebox_override("normal", _make_style(Color(0.32, 0.16, 0.04, 0.95), Color(1.0, 0.80, 0.22, 1.0), 2, 8, 6))
	_lv20_alert_btn.visible = false
	_lv20_alert_btn.pressed.connect(open_class_modal)
	add_child(_lv20_alert_btn)

	# Banner chúc mừng khi chạm mốc Lv.20 hoặc Lv.50
	_milestone_banner = PanelContainer.new()
	_milestone_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_milestone_banner.offset_left = -260.0
	_milestone_banner.offset_right = 260.0
	_milestone_banner.offset_top = 136.0
	_milestone_banner.offset_bottom = 204.0
	_milestone_banner.add_theme_stylebox_override("panel", _make_style(Color(0.14, 0.08, 0.22, 0.95), Color(1.0, 0.84, 0.25, 1.0), 2, 10, 10))
	_milestone_banner.visible = false
	_milestone_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_milestone_banner)

	var mvb := VBoxContainer.new()
	mvb.add_theme_constant_override("separation", 3)
	_milestone_banner.add_child(mvb)

	_milestone_title_lbl = Label.new()
	_milestone_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_milestone_title_lbl.add_theme_font_size_override("font_size", 15)
	_milestone_title_lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.34))
	mvb.add_child(_milestone_title_lbl)

	_milestone_desc_lbl = Label.new()
	_milestone_desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_milestone_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_milestone_desc_lbl.add_theme_font_size_override("font_size", 12)
	_milestone_desc_lbl.add_theme_color_override("font_color", Color(0.92, 0.94, 1.0))
	mvb.add_child(_milestone_desc_lbl)

	# Modal Chọn 1 trong 4 nhánh Chuyển Chức (Lv.20)
	_class_modal_backdrop = ColorRect.new()
	_class_modal_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_class_modal_backdrop.color = Color(0.02, 0.02, 0.05, 0.72)
	_class_modal_backdrop.visible = false
	_class_modal_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_class_modal_backdrop)

	_class_modal_panel = PanelContainer.new()
	_class_modal_panel.set_anchors_preset(Control.PRESET_CENTER)
	_class_modal_panel.offset_left = -460.0
	_class_modal_panel.offset_right = 460.0
	_class_modal_panel.offset_top = -255.0
	_class_modal_panel.offset_bottom = 255.0
	_class_modal_panel.visible = false
	_class_modal_panel.add_theme_stylebox_override("panel", _make_style(Color(0.06, 0.08, 0.14, 0.98), Color(1.0, 0.80, 0.25, 0.95), 2, 14, 16))
	add_child(_class_modal_panel)

	var cvb := VBoxContainer.new()
	cvb.add_theme_constant_override("separation", 10)
	_class_modal_panel.add_child(cvb)

	var hdr := HBoxContainer.new()
	cvb.add_child(hdr)

	var mtitle := Label.new()
	mtitle.text = "🌟 THỨC TỈNH CHUYỂN CHỨC (CẤP 20) — CHỌN 1 TRONG 4 NHÁNH NGHỀ"
	mtitle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mtitle.add_theme_font_size_override("font_size", 17)
	mtitle.add_theme_color_override("font_color", Color(1.0, 0.88, 0.36))
	hdr.add_child(mtitle)

	var close_btn := Button.new()
	close_btn.text = "✖ Đóng [U]"
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.pressed.connect(close_class_modal)
	hdr.add_child(close_btn)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	cvb.add_child(grid)

	var branches: Array[Dictionary] = [
		{
			"id": SkillDataScript.JobBranch.WARRIOR,
			"title": "⚔️ ĐẤU SĨ (STR + HP)",
			"col": Color(1.0, 0.45, 0.22),
			"summary": "• [Q] Chém Xoáy (AoE 360°)\n• [E] Xung Kích (Lao tới gây Choáng)\n• [R] Chiến Ý (+25% Hút Máu)\n• [T Lv.50] Cuồng Phong Phá Địa\n• [P] Huyết Chiến (+10% Hút Máu & MaxHP)",
		},
		{
			"id": SkillDataScript.JobBranch.MAGE,
			"title": "🔥 PHÁP SƯ (INT)",
			"col": Color(0.36, 0.78, 1.0),
			"summary": "• [Q] Cầu Lửa Cổ Ngữ (Thiêu Đốt 3 tầng)\n• [E] Bão Sét (AoE tầm xa + Làm Chậm)\n• [R] Khiên Ma Pháp (Shield theo % INT)\n• [T Lv.50] Thiên Thạch Hủy Diệt\n• [P] Tinh Thông Cổ Ngữ (+12% Phép)",
		},
		{
			"id": SkillDataScript.JobBranch.ASSASSIN,
			"title": "🗡️ SÁT THỦ (STR + SPD)",
			"col": Color(0.84, 0.30, 1.0),
			"summary": "• [Q] Ám Ảnh Kích (Lướt sau lưng mục tiêu)\n• [E] Đâm Xuyên Giáp (Chảy Máu + Phá Giáp)\n• [R] Phi Tiêu Huyết Ảnh (Chảy Máu + Nguyền)\n• [T Lv.50] Vũ Điệu Tử Thần (I-Frame AoE)\n• [P] Sát Chiêu (+15% tỷ lệ Chí Mạng)",
		},
		{
			"id": SkillDataScript.JobBranch.GUARDIAN,
			"title": "🛡️ HỘ VỆ (HP + DEF)",
			"col": Color(0.38, 0.94, 0.62),
			"summary": "• [Q] Khiên Chấn Động (Làm Chậm + Choáng)\n• [E] Hò Hét Khiêu Khích (+Giáp & Khiên)\n• [R] Phản Đòn Thánh Khiên (+35% Phản Đòn)\n• [T Lv.50] Thánh Địa Bất Hoại (Khiên 40%)\n• [P] Giáp Gai (Phản 20% ST & +10% Giáp)",
		},
	]

	for b in branches:
		var col: Color = b["col"] as Color
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", _make_style(Color(0.09, 0.11, 0.18, 0.96), col, 2, 10, 12))
		grid.add_child(card)

		var bvb := VBoxContainer.new()
		bvb.add_theme_constant_override("separation", 6)
		card.add_child(bvb)

		var bt := Label.new()
		bt.text = str(b["title"])
		bt.add_theme_font_size_override("font_size", 15)
		bt.add_theme_color_override("font_color", col)
		bvb.add_child(bt)

		var bdesc := Label.new()
		bdesc.text = str(b["summary"])
		bdesc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		bdesc.add_theme_font_size_override("font_size", 12)
		bdesc.add_theme_color_override("font_color", Color(0.90, 0.93, 0.98))
		bvb.add_child(bdesc)

		var choose_btn := Button.new()
		choose_btn.text = "✨ CHỌN NHÁNH NÀY"
		choose_btn.focus_mode = Control.FOCUS_NONE
		choose_btn.custom_minimum_size = Vector2(0.0, 32.0)
		var captured_branch: int = int(b["id"])
		choose_btn.pressed.connect(func() -> void:
			if skill_manager != null and skill_manager.select_job_branch(captured_branch):
				close_class_modal()
		)
		bvb.add_child(choose_btn)


func is_class_modal_open() -> bool:
	return _class_modal_panel != null and _class_modal_panel.visible


func open_class_modal() -> void:
	if skill_manager == null:
		return
	if skill_manager.get_hero_level() < ClassSkillMgrScript.LEVEL_CLASS_ADVANCE:
		_on_milestone_alert(20, "🔒 CHƯA ĐỦ CẤP CHUYỂN CHỨC", "Cần đạt tối thiểu Cấp 20 (Hiện tại: Lv.%d) để chọn nhánh nghề!" % skill_manager.get_hero_level())
		return
	_class_modal_backdrop.visible = true
	_class_modal_panel.visible = true


func close_class_modal() -> void:
	if _class_modal_backdrop != null:
		_class_modal_backdrop.visible = false
	if _class_modal_panel != null:
		_class_modal_panel.visible = false


func toggle_class_modal() -> void:
	if is_class_modal_open():
		close_class_modal()
	else:
		open_class_modal()


func update_dash_cooldown(remaining: float, max_cd: float) -> void:
	_dash_cd_ref = remaining
	_dash_cd_max_ref = maxf(0.1, max_cd)
	if _dash_widget != null:
		_dash_widget.cd_remaining = _dash_cd_ref
		_dash_widget.cd_max = _dash_cd_max_ref
		_dash_widget.queue_redraw()


func _process(delta: float) -> void:
	if _milestone_timer > 0.0:
		_milestone_timer -= delta
		if _milestone_timer <= 0.0 and _milestone_banner != null:
			_milestone_banner.visible = false

	# Cập nhật trạng thái thiếu Mana mỗi khung hình (tối màu tức thì khi MP thay đổi)
	if skill_manager != null and stat_system != null:
		for i in range(4):
			if i < _slot_widgets.size():
				var w: SkillSlotControl = _slot_widgets[i]
				var low_mp: bool = not skill_manager.has_enough_mana(i)
				if w.is_low_mana != low_mp:
					w.is_low_mana = low_mp
					w.queue_redraw()


func _on_skills_updated(_active: Array, _passive: SkillDataScript) -> void:
	_refresh_all_slots()


func _on_class_changed(_branch: int, _bname: String, _active: Array, _passive: SkillDataScript) -> void:
	_refresh_all_slots()


func _on_cooldowns_updated(cds: Array, max_cds: Array) -> void:
	for i in range(mini(4, _slot_widgets.size())):
		var w: SkillSlotControl = _slot_widgets[i]
		w.cd_remaining = float(cds[i])
		w.cd_max = maxf(0.1, float(max_cds[i]))
		w.queue_redraw()


func _on_shield_changed(cur_sh: float, _max_sh: float) -> void:
	if _shield_bar_lbl == null:
		return
	if cur_sh > 0.5:
		_shield_bar_lbl.text = "🛡️ Khiên: %d" % int(ceil(cur_sh))
	else:
		_shield_bar_lbl.text = ""


func _on_status_effects_changed(snapshots: Array) -> void:
	if _status_strip == null:
		return
	for ch in _status_strip.get_children():
		ch.queue_free()
	for entry in snapshots:
		var ed: Dictionary = entry as Dictionary
		var chip := PanelContainer.new()
		var col: Color = ed.get("accent_color", Color.WHITE) as Color
		chip.add_theme_stylebox_override("panel", _make_style(Color(0.06, 0.08, 0.12, 0.90), col, 1, 6, 4))
		var lbl := Label.new()
		var st_cnt: int = int(ed.get("stacks", 1))
		var st_txt: String = (" x%d" % st_cnt) if st_cnt > 1 else ""
		var rem: float = float(ed.get("remaining", 0.0))
		lbl.text = "%s%s %.1fs" % [str(ed.get("icon_glyph", "✦")), st_txt, rem]
		lbl.add_theme_font_size_override("font_size", 11)
		lbl.add_theme_color_override("font_color", col.lightened(0.25))
		chip.tooltip_text = str(ed.get("display_name", ""))
		chip.add_child(lbl)
		_status_strip.add_child(chip)


func _on_milestone_alert(_lv: int, title: String, message: String) -> void:
	if _milestone_banner != null and _milestone_title_lbl != null and _milestone_desc_lbl != null:
		_milestone_title_lbl.text = title
		_milestone_desc_lbl.text = message
		_milestone_banner.visible = true
		_milestone_timer = 5.5
	_refresh_all_slots()


func _refresh_all_slots() -> void:
	if skill_manager == null:
		return
	var bname: String = SkillDataScript.get_branch_display_name(skill_manager.current_branch)
	var lv: int = skill_manager.get_hero_level()
	if _class_badge_lbl != null:
		if skill_manager.current_branch == SkillDataScript.JobBranch.NOVICE:
			_class_badge_lbl.text = "⚔️ Nghề: %s | Lv.%d (Mở Chuyển chức Lv.20 [U] · Ultimate Lv.50 [T])" % [bname, lv]
		elif lv < ClassSkillMgrScript.LEVEL_ULTIMATE_AWAKEN:
			_class_badge_lbl.text = "⚔️ Nghề: %s | Đổi nhánh [U] · Ultimate [T] mở tại Lv.50" % bname
		else:
			_class_badge_lbl.text = "⚡ THỨC TỈNH: %s | Ultimate [T] ĐÃ MỞ KHÓA!" % bname

	if _lv20_alert_btn != null:
		_lv20_alert_btn.visible = skill_manager.can_choose_job_class()

	for i in range(mini(4, _slot_widgets.size())):
		var w: SkillSlotControl = _slot_widgets[i]
		var sk: SkillDataScript = skill_manager.active_skills[i]
		if sk != null:
			w.glyph_text = sk.icon_glyph
			w.title_text = sk.skill_name
			w.mana_cost = sk.mana_cost
			w.accent_color = sk.accent_color
			w.icon_tex = sk.icon
			w.is_locked = not skill_manager.is_slot_unlocked(i)
			w.lock_level = sk.unlock_level
			w.is_low_mana = not skill_manager.has_enough_mana(i)
			w.cd_remaining = float(skill_manager.cooldowns[i])
			w.cd_max = maxf(0.1, float(skill_manager.max_cooldowns[i]))
			w.tooltip_text = "[%s] %s\nMP: %d | Hồi: %.1fs | Tỉ lệ: %s × %.2f\n%s" % [
				SkillDataScript.get_slot_hotkey(i), sk.skill_name, int(sk.mana_cost), sk.cooldown,
				SkillDataScript.get_scaling_label(sk.scaling_stat), sk.multiplier, sk.description
			]
			if i == 3 and skill_manager.current_branch == SkillDataScript.JobBranch.NOVICE and lv >= ClassSkillMgrScript.LEVEL_ULTIMATE_AWAKEN:
				w.tooltip_text = "[T] Chưa chọn nghề!\nBấm [U] để chọn nhánh nghề trước khi mở khóa Ultimate [T]!"
		w.queue_redraw()

	if _passive_widget != null and skill_manager.passive_skill != null:
		var ps: SkillDataScript = skill_manager.passive_skill
		_passive_widget.glyph_text = ps.icon_glyph
		_passive_widget.title_text = ps.skill_name
		_passive_widget.accent_color = ps.accent_color
		_passive_widget.icon_tex = ps.icon
		_passive_widget.tooltip_text = "[Nội Tại] %s\n%s" % [ps.skill_name, ps.description]
		_passive_widget.queue_redraw()
