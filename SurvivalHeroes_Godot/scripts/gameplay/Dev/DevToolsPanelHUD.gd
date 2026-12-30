extends Control
class_name DevToolsPanelHUD

const StatConfigScript = preload("res://scripts/gameplay/Stats/StatConfig.gd")
const SkillDataScript = preload("res://scripts/gameplay/Combat/SkillData.gd")

## ============================================================================
## BẢNG CÔNG CỤ DÀNH RIÊNG CHO DEVELOPER ("DEV") — GỌN NHẸ TẠI GÓC TRÊN PHẢI
## ============================================================================
## - Mặc định thu gọn thành nút nhỏ `🛠️ DEV` ở góc trên bên phải (không chắn màn hình).
## - Khi mở rộng (Click `🛠️ DEV` hoặc bấm phím `` ` `` / `F12`): nằm gọn ở góc trên phải
##   phía trên Minimap, gom toàn bộ công cụ Dev/Test:
##   1. Chế độ Test: Bất Tử + 10x Dame, Không Hồi Chiêu (0s CD), Hồi Đầy Máu/MP, +10k Vàng, Đủ 6 Bùa Boss.
##   2. Cấp độ: Nhảy nhanh +5 Lv / Lv.20 / Lv.50 / Lv.80 / Lv.1 hoặc chọn chính xác cấp bất kỳ (1–80).
##   3. Lấy nhanh 4 Nhánh Nghề (Đấu Sĩ / Pháp Sư / Sát Thủ / Hộ Vệ) ngay lập tức.
##   4. Dịch chuyển nhanh Khu 1–6 & 6 Boss.
##   5. Lưu [F5] / Nạp [F8] / Tạo Mới [F10] & Bật/Tắt hiển thị Debug (Nhãn 3D, Thang xám).

var _controller: Node = null
var _toggle_btn: Button = null
var _drawer_panel: PanelContainer = null
var _god_btn: Button = null
var _nocd_btn: Button = null
var _level_spin: SpinBox = null


func setup(controller: Node, parent_hud: Control) -> void:
	_controller = controller
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent_hud.add_child(self)
	_build_ui()


func _make_style(bg: Color, border: Color, bw: int = 1, rad: int = 8, pad: int = 6) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(rad)
	s.set_content_margin_all(pad)
	return s


func _make_mini_btn(text_val: String, cb: Callable, col: Color = Color(0.90, 0.94, 1.0)) -> Button:
	var b := Button.new()
	b.text = text_val
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(0.0, 26.0)
	b.add_theme_font_size_override("font_size", 11)
	b.add_theme_color_override("font_color", col)
	b.pressed.connect(cb)
	return b


func _add_section_lbl(parent: VBoxContainer, txt: String) -> void:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", 11)
	l.add_theme_color_override("font_color", Color(1.0, 0.84, 0.36))
	parent.add_child(l)


func _build_ui() -> void:
	# 1. Nút nhỏ gọn "DEV" nằm dính ở góc trên bên phải (không chắn góc nhìn chiến đấu)
	_toggle_btn = Button.new()
	_toggle_btn.name = "DevToggleBtn"
	_toggle_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_toggle_btn.offset_left = -108.0
	_toggle_btn.offset_right = -14.0
	_toggle_btn.offset_top = 14.0
	_toggle_btn.offset_bottom = 44.0
	_toggle_btn.focus_mode = Control.FOCUS_NONE
	_toggle_btn.text = "🛠️ DEV [`]"
	_toggle_btn.tooltip_text = "Mở / Thu gọn bảng công cụ Developer (Phím ` hoặc F12)"
	_toggle_btn.add_theme_font_size_override("font_size", 12)
	_toggle_btn.add_theme_color_override("font_color", Color(1.0, 0.88, 0.38))
	_toggle_btn.add_theme_stylebox_override("normal", _make_style(Color(0.08, 0.10, 0.16, 0.90), Color(1.0, 0.78, 0.24, 0.88), 2, 8, 4))
	_toggle_btn.pressed.connect(toggle_drawer)
	add_child(_toggle_btn)

	# 2. Bảng DEV gọn nhẹ nằm ở góc trên bên phải (phía trên Minimap, tuyệt đối không che giữa màn hình)
	_drawer_panel = PanelContainer.new()
	_drawer_panel.name = "DevPanel"
	_drawer_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_drawer_panel.offset_left = -282.0
	_drawer_panel.offset_right = -14.0
	_drawer_panel.offset_top = 48.0
	_drawer_panel.offset_bottom = 516.0
	_drawer_panel.visible = false
	_drawer_panel.add_theme_stylebox_override("panel", _make_style(Color(0.05, 0.07, 0.12, 0.93), Color(1.0, 0.78, 0.24, 0.85), 2, 10, 8))
	add_child(_drawer_panel)

	var outer_vb := VBoxContainer.new()
	outer_vb.add_theme_constant_override("separation", 6)
	_drawer_panel.add_child(outer_vb)

	# Thanh tiêu đề "DEV"
	var hdr := HBoxContainer.new()
	outer_vb.add_child(hdr)

	var title := Label.new()
	title.text = "🛠️ DEV"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 14)
	title.add_theme_color_override("font_color", Color(1.0, 0.86, 0.34))
	hdr.add_child(title)

	var close_b := Button.new()
	close_b.text = "— Thu gọn"
	close_b.focus_mode = Control.FOCUS_NONE
	close_b.add_theme_font_size_override("font_size", 11)
	close_b.pressed.connect(close_drawer)
	hdr.add_child(close_b)

	# Vùng cuộn gọn nhẹ giữ bảng không bao giờ đụng xuống Minimap
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer_vb.add_child(scroll)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 6)
	scroll.add_child(vb)

	# --- NHÓM 1: CHẾ ĐỘ TEST CHIẾN ĐẤU ---
	_add_section_lbl(vb, "1. Chế độ Test chiến đấu")
	var row_god := HBoxContainer.new()
	row_god.add_theme_constant_override("separation", 4)
	vb.add_child(row_god)

	_god_btn = _make_mini_btn("🛡️ Bất Tử + 10x", func() -> void:
		if _controller != null:
			_controller.call("toggle_god_mode")
			refresh_state()
	)
	row_god.add_child(_god_btn)

	_nocd_btn = _make_mini_btn("⚡ 0s Hồi Chiêu", func() -> void:
		if _controller != null:
			_controller.call("toggle_no_cooldown_mode")
			refresh_state()
	)
	row_god.add_child(_nocd_btn)

	var row_res := HBoxContainer.new()
	row_res.add_theme_constant_override("separation", 4)
	vb.add_child(row_res)
	row_res.add_child(_make_mini_btn("💚 Đầy HP/MP", func() -> void:
		if _controller != null: _controller.call("dev_full_restore")
	, Color(0.45, 1.0, 0.62)))
	row_res.add_child(_make_mini_btn("💰 +10k Vàng", func() -> void:
		if _controller != null: _controller.call("dev_add_gold", 10000)
	, Color(1.0, 0.88, 0.35)))
	row_res.add_child(_make_mini_btn("🏆 6 Bùa", func() -> void:
		if _controller != null: _controller.call("dev_grant_all_boss_buffs")
	, Color(1.0, 0.72, 0.32)))

	# --- NHÓM 2: CHỈNH CẤP ĐỘ (LV 1 -> 80) ---
	_add_section_lbl(vb, "2. Nhảy cấp độ (Lv.1 – Lv.80)")
	var row_lv_quick := HBoxContainer.new()
	row_lv_quick.add_theme_constant_override("separation", 4)
	vb.add_child(row_lv_quick)
	row_lv_quick.add_child(_make_mini_btn("+5 Lv", func() -> void:
		if _controller != null: _controller.call("_boost_hero_levels", 5)
	))
	for target_lv in [20, 50, 80]:
		var cap_lv: int = target_lv
		row_lv_quick.add_child(_make_mini_btn("Lv.%d" % cap_lv, func() -> void:
			if _controller != null: _controller.call("dev_set_exact_level", cap_lv)
		, Color(0.46, 0.94, 1.0)))

	var row_lv_exact := HBoxContainer.new()
	row_lv_exact.add_theme_constant_override("separation", 4)
	vb.add_child(row_lv_exact)
	_level_spin = SpinBox.new()
	_level_spin.min_value = StatConfigScript.MIN_LEVEL
	_level_spin.max_value = StatConfigScript.MAX_LEVEL
	_level_spin.value = 20
	_level_spin.step = 1
	_level_spin.prefix = "Lv."
	_level_spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row_lv_exact.add_child(_level_spin)
	row_lv_exact.add_child(_make_mini_btn("Đặt Cấp", func() -> void:
		if _controller != null:
			_controller.call("dev_set_exact_level", int(_level_spin.value))
	, Color(1.0, 0.90, 0.42)))

	# --- NHÓM 3: LẤY / ĐỔI NHANH 4 NHÁNH NGHỀ ---
	_add_section_lbl(vb, "3. Lấy nhanh nghề (bỏ qua giới hạn cấp)")
	var class_grid := GridContainer.new()
	class_grid.columns = 2
	class_grid.add_theme_constant_override("h_separation", 4)
	class_grid.add_theme_constant_override("v_separation", 4)
	vb.add_child(class_grid)

	var jobs: Array[Dictionary] = [
		{"id": SkillDataScript.JobBranch.WARRIOR, "lbl": "⚔️ Đấu Sĩ", "col": Color(1.0, 0.52, 0.28)},
		{"id": SkillDataScript.JobBranch.MAGE, "lbl": "🔥 Pháp Sư", "col": Color(0.42, 0.84, 1.0)},
		{"id": SkillDataScript.JobBranch.ASSASSIN, "lbl": "🗡️ Sát Thủ", "col": Color(0.86, 0.44, 1.0)},
		{"id": SkillDataScript.JobBranch.GUARDIAN, "lbl": "🛡️ Hộ Vệ", "col": Color(0.44, 0.96, 0.64)},
	]
	for jb in jobs:
		var cid: int = int(jb["id"])
		class_grid.add_child(_make_mini_btn(str(jb["lbl"]), func() -> void:
			if _controller != null: _controller.call("dev_force_select_class", cid)
		, jb["col"] as Color))

	# --- NHÓM 4: DỊCH CHUYỂN NHANH 6 KHU & 6 BOSS ---
	_add_section_lbl(vb, "4. Dịch chuyển Khu 1–6 (hoặc click Minimap)")
	var tp_grid := GridContainer.new()
	tp_grid.columns = 2
	tp_grid.add_theme_constant_override("h_separation", 4)
	tp_grid.add_theme_constant_override("v_separation", 4)
	vb.add_child(tp_grid)
	var zone_names: Array[String] = [
		"[1] Thành Cổ", "[2] Ngục Tối",
		"[3] Mỏ Vàng", "[4] Di Tích",
		"[5] Giáo Đường", "[6] Thần Điện",
	]
	for zi in range(zone_names.size()):
		var cap_z: int = zi
		tp_grid.add_child(_make_mini_btn(zone_names[zi], func() -> void:
			if _controller != null: _controller.call("teleport_to_zone_outpost", cap_z)
		))

	var boss_grid := GridContainer.new()
	boss_grid.columns = 3
	boss_grid.add_theme_constant_override("h_separation", 4)
	boss_grid.add_theme_constant_override("v_separation", 4)
	vb.add_child(boss_grid)
	for bi in range(6):
		var cap_b: int = bi
		boss_grid.add_child(_make_mini_btn("💀 Boss %d" % (bi + 1), func() -> void:
			if _controller != null: _controller.call("dev_teleport_to_boss", cap_b)
		, Color(1.0, 0.56, 0.52)))

	# --- NHÓM 5: LƯU / NẠP / DEBUG ---
	_add_section_lbl(vb, "5. Dữ liệu & Hiển thị Debug")
	var row_save := HBoxContainer.new()
	row_save.add_theme_constant_override("separation", 4)
	vb.add_child(row_save)
	row_save.add_child(_make_mini_btn("💾 Lưu", func() -> void:
		if _controller != null: _controller.call("save_game_progress", false)
	))
	row_save.add_child(_make_mini_btn("📂 Nạp", func() -> void:
		if _controller != null: _controller.call("load_game_progress", true)
	))
	row_save.add_child(_make_mini_btn("🌱 Mới", func() -> void:
		if _controller != null: _controller.call("reset_new_game_progress")
	, Color(1.0, 0.62, 0.55)))

	var row_dbg := HBoxContainer.new()
	row_dbg.add_theme_constant_override("separation", 4)
	vb.add_child(row_dbg)
	row_dbg.add_child(_make_mini_btn("🏷️ Nhãn 3D [L]", func() -> void:
		if _controller != null: _controller.call("dev_toggle_poi_labels")
	))
	row_dbg.add_child(_make_mini_btn("🎞️ Xám [G]", func() -> void:
		if _controller != null: _controller.call("dev_toggle_grayscale")
	))


func is_drawer_open() -> bool:
	return _drawer_panel != null and _drawer_panel.visible


func toggle_drawer() -> void:
	if is_drawer_open():
		close_drawer()
	else:
		open_drawer()


func open_drawer() -> void:
	if _drawer_panel == null:
		return
	_drawer_panel.visible = true
	refresh_state()


func close_drawer() -> void:
	if _drawer_panel != null:
		_drawer_panel.visible = false


func refresh_state() -> void:
	if _controller == null:
		return
	var is_god: bool = bool(_controller.get("god_mode"))
	var is_nocd: bool = bool(_controller.get("no_cooldown_mode"))
	if _god_btn != null:
		_god_btn.text = "🛡️ BẤT TỬ: BẬT" if is_god else "🛡️ Bất Tử + 10x"
		_god_btn.add_theme_color_override("font_color", Color(1.0, 0.88, 0.28) if is_god else Color(0.90, 0.94, 1.0))
	if _nocd_btn != null:
		_nocd_btn.text = "⚡ 0s CD: BẬT" if is_nocd else "⚡ 0s Hồi Chiêu"
		_nocd_btn.add_theme_color_override("font_color", Color(0.38, 1.0, 0.72) if is_nocd else Color(0.90, 0.94, 1.0))
	if _level_spin != null:
		_level_spin.value = int(_controller.get("hero_level"))
