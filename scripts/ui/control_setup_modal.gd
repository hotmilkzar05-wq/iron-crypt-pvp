class_name ControlSetupModal
extends Panel
## Big Visual PC & Mobile Control Selector Modal (`1020x570`) — 100% Reusable for `combat_lab.tscn` & `main.tscn`!
## - Separated cleanly into 💻 PC (5 Presets) and 📱 Mobile (3 Touch Presets with live try-out joystick/buttons!).
## - Uses crystal-clear Hand/Finger Emojis (👈 👉 👍 👆 🖱 ⌨ 📱) + visual Keycap Pills so ANY player understands in 3 seconds!
## - Persists user choice to `user://controls_config.json`.

signal config_changed(platform: String, pc_preset: String, mobile_preset: String, space_instant: bool)
signal try_now_requested()

const CONFIG_PATH: String = "user://controls_config.json"
const COL_GOLD: Color = Color(0.96, 0.80, 0.34)
const COL_TEXT: Color = Color(0.98, 0.97, 0.92)

const PC_PRESETS: Array[Dictionary] = [
	{
		"id": "standard", "badge": "★ แนะนำทุกคน!", "accent": Color(1.0, 0.82, 0.28),
		"title": "🖱 โหมด 1: มาตรฐาน Hybrid (WASD + คลิกเดิน/คลิกมอนตีออโต้ + Q·E สกิล!)",
		"sub": "ใช้ง่ายสุดสำหรับทุกคน! เดินด้วย WASD หรือคลิกพื้นก็ได้ คลิกมอนเพื่อล็อกตีอัตโนมัติ สกิล Q / E กดทีเดียวออกเลย!",
		"left_hand": "👈 มือซ้าย (⌨)", "left_keys": ["W A S D = เดิน", "Q / E = สกิล 1·2 (ค้างชาร์จ!)", "F = เกราะ", "Z = ยา", "Space = พุ่ง"],
		"right_hand": "👉 มือขวา (🖱)", "right_keys": ["🖱 ซ้ายที่มอน = ล็อกตีออโต้", "🖱 ซ้าย/ขวาที่พื้น = เดิน"],
	},
	{
		"id": "wasd_mouse", "badge": "แอ็กชัน", "accent": Color(0.36, 0.88, 1.0),
		"title": "🖐 โหมด 2: WASD + เมาส์แอ็กชัน (สไตล์ V Rising / Hades)",
		"sub": "สายแอ็กชันล้วน! เดิน 8 ทิศตลอดไม่ต้องยกนิ้ว WASD — คลิกซ้ายตี คลิกขวาชาร์จสกิล 1 Shift/กลางชาร์จสกิล 2",
		"left_hand": "👈 มือซ้าย (⌨)", "left_keys": ["W A S D = เดิน 8 ทิศ", "👍 Space = พุ่งหลบ", "Q = เกราะ", "E / R = ยาฮีล"],
		"right_hand": "👉 มือขวา (🖱)", "right_keys": ["🖱 ซ้าย = ตีปกติ", "🖱 ขวา = สกิล 1 (ค้างชาร์จ)", "Shift / กลาง / ข้างเมาส์ = สกิล 2"],
	},
	{
		"id": "wasd_jkl", "badge": "2 มือ", "accent": Color(0.42, 0.96, 0.58),
		"title": "⌨ โหมด 3: คีย์บอร์ด 2 มือ (WASD ซ้าย + J K L ขวา)",
		"sub": "ไม่ต้องจับเมาส์เลย! มือซ้ายเดิน WASD ล้วนๆ มือขวาวางแถวกลาง J K L กดคอมโบรัว (ล็อกกัน Touchpad)",
		"left_hand": "👈 มือซ้าย (เดิน)", "left_keys": ["W A S D = เดิน 8 ทิศ", "👍 Space = พุ่งหลบ"],
		"right_hand": "👉 มือขวา (สู้)", "right_keys": ["J = ตีปกติ", "K = สกิล Q", "L = สกิล E", "U = เกราะ", "O = ยาฮีล"],
	},
]

const MOBILE_PRESETS: Array[Dictionary] = [
	{
		"id": "mobile_right", "badge": "★ มาตรฐาน", "accent": Color(0.36, 0.94, 0.62),
		"title": "📱 แบบที่ 1: มือถือ 2 นิ้วโป้ง (สไตล์ RoV / Genshin)",
		"sub": "นิ้วโป้งซ้ายลากจอยสติ๊กเดิน 360° — นิ้วโป้งขวาแตะปุ่มตี & กดค้างปุ่มสกิล Q/E ชาร์จพลัง!",
		"left_hand": "👈 นิ้วโป้งซ้าย", "left_keys": ["🕹 จอยสติ๊กเดิน 360° (ลากนิ้วอิสระ)"],
		"right_hand": "👉 นิ้วโป้งขวา", "right_keys": ["⚔ ตีปกติใหญ่", "Q / E (กดค้างชาร์จ!)", "🛡 เกราะ", "💨 พุ่ง", "🧪 ยา"],
	},
	{
		"id": "mobile_tap", "badge": "มือเดียว/RO", "accent": Color(0.42, 0.88, 1.0),
		"title": "📱 แบบที่ 2: แตะพื้นเดิน & ตีออโต้ (สไตล์ RO / Albion Mobile)",
		"sub": "แตะตรงพื้นเพื่อเดิน แตะมอนเพื่อเดินเข้าตีอัตโนมัติ + ปุ่มสกิล 5 ปุ่มด้านขวา เล่นชิลๆ ได้!",
		"left_hand": "👆 แตะหน้าจอ", "left_keys": ["👆 แตะพื้น = เดิน", "👆 แตะมอน = เดินเข้าตีอัตโนมัติ"],
		"right_hand": "👉 นิ้วโป้งขวา", "right_keys": ["Q / E (กดค้างชาร์จ!)", "🛡 เกราะ", "💨 พุ่งหลบ", "🧪 ยาฮีล"],
	},
]

var active_platform: String = "pc"       # "pc" | "mobile"
var active_pc_preset: String = "standard"
var active_mobile_preset: String = "mobile_right"
var space_instant_dash: bool = false

var btn_tab_pc: Button
var btn_tab_mobile: Button
var cards_box: VBoxContainer
var btn_space_toggle: Button
var lbl_status_bar: Label


static func load_saved_config() -> Dictionary:
	var def := {"platform": "pc", "pc_preset": "standard", "mobile_preset": "mobile_right", "space_instant": false, "reduce_motion": true}
	if not FileAccess.file_exists(CONFIG_PATH):
		return def
	var f: FileAccess = FileAccess.open(CONFIG_PATH, FileAccess.READ)
	if f == null:
		return def
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Dictionary:
		var d: Dictionary = parsed as Dictionary
		def["platform"] = str(d.get("platform", "pc"))
		var saved_pc: String = str(d.get("pc_preset", "standard"))
		def["pc_preset"] = saved_pc if saved_pc in ["standard", "wasd_mouse", "wasd_jkl"] else "standard"
		var saved_mob: String = str(d.get("mobile_preset", "mobile_right"))
		def["mobile_preset"] = saved_mob if saved_mob in ["mobile_right", "mobile_tap"] else "mobile_right"
		def["space_instant"] = bool(d.get("space_instant", false))
		def["reduce_motion"] = true
	return def


static func save_config(platform: String, pc_preset: String, mobile_preset: String, space_instant: bool, reduce_motion: bool = false) -> void:
	var f: FileAccess = FileAccess.open(CONFIG_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({
		"platform": platform, "pc_preset": pc_preset,
		"mobile_preset": mobile_preset, "space_instant": space_instant,
		"reduce_motion": reduce_motion,
	}, "  "))
	f.close()


func _sb(bg: Color, border: Color, bw: int = 2, rad: int = 10) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg; s.border_color = border
	s.set_border_width_all(bw); s.set_corner_radius_all(rad)
	s.content_margin_left = 10; s.content_margin_right = 10
	s.content_margin_top = 6; s.content_margin_bottom = 6
	return s


func _lbl(txt: String, sz: int, col: Color) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.03, 0.03, 0.05, 0.92))
	l.add_theme_constant_override("outline_size", 2)
	return l


func _mk_btn(txt: String, sz: int, h: float, border_c: Color = Color(0.55, 0.65, 0.78), bg_c: Color = Color(0.14, 0.18, 0.25)) -> Button:
	var b := Button.new()
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, h)
	b.add_theme_font_size_override("font_size", sz)
	b.add_theme_color_override("font_color", COL_TEXT)
	b.add_theme_stylebox_override("normal", _sb(bg_c, border_c, 2, 9))
	b.add_theme_stylebox_override("hover", _sb(bg_c.lightened(0.14), COL_GOLD, 2, 9))
	b.add_theme_stylebox_override("pressed", _sb(bg_c.darkened(0.12), COL_GOLD, 3, 9))
	return b


func _mk_keycap(txt: String, border_c: Color) -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.12, 0.15, 0.22, 0.98)
	s.border_color = border_c
	s.set_border_width_all(2)
	s.border_width_bottom = 4 # Tactile 3D keycap edge!
	s.set_corner_radius_all(6)
	s.content_margin_left = 8; s.content_margin_right = 8
	s.content_margin_top = 3; s.content_margin_bottom = 3
	p.add_theme_stylebox_override("panel", s)
	var l := _lbl(txt, 13, Color(1.0, 0.96, 0.80))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(l)
	return p


func setup(init_platform: String, init_pc: String, init_mobile: String, init_space: bool) -> void:
	active_platform = init_platform
	active_pc_preset = init_pc
	active_mobile_preset = init_mobile
	space_instant_dash = init_space

	set_anchors_preset(Control.PRESET_CENTER)
	offset_left = -515.0; offset_right = 515.0
	offset_top = -292.0; offset_bottom = 292.0
	add_theme_stylebox_override("panel", _sb(Color(0.06, 0.08, 0.12, 0.98), COL_GOLD, 3, 14))
	visible = false

	var root_v := VBoxContainer.new()
	root_v.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_v.offset_left = 16; root_v.offset_right = -16; root_v.offset_top = 12; root_v.offset_bottom = -12
	root_v.add_theme_constant_override("separation", 10)
	add_child(root_v)

	# 1. Header Row
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	root_v.add_child(hdr)
	var title := _lbl("🖐 เลือกวิธีบังคับตัวละคร (แยก PC & มือถือ — เลือกแล้วลองเล่นได้ทันที!)", 20, COL_GOLD)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title)
	var b_x := _mk_btn("✖ ปิด", 15, 36, Color(0.95, 0.36, 0.32), Color(0.28, 0.10, 0.12))
	b_x.custom_minimum_size = Vector2(92, 36)
	b_x.pressed.connect(func() -> void: visible = false)
	hdr.add_child(b_x)

	# 2. Big Platform Switch Tabs (💻 PC vs 📱 Mobile)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 12)
	root_v.add_child(tabs)

	btn_tab_pc = _mk_btn("💻 คอมพิวเตอร์ (PC — คีย์บอร์ด & เมาส์ · 5 โหมด)", 17, 46, COL_GOLD)
	btn_tab_pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_tab_pc.pressed.connect(func() -> void:
		active_platform = "pc"
		_emit_and_refresh()
	)
	tabs.add_child(btn_tab_pc)

	btn_tab_mobile = _mk_btn("📱 มือถือ / แท็บเล็ต (Mobile — ทัชสกรีนลองกดบนจอได้จริง · 3 โหมด)", 17, 46, Color(0.36, 0.92, 0.62))
	btn_tab_mobile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_tab_mobile.pressed.connect(func() -> void:
		active_platform = "mobile"
		_emit_and_refresh()
	)
	tabs.add_child(btn_tab_mobile)

	# 3. Scrollable Visual Preset Cards Area
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root_v.add_child(sc)
	cards_box = VBoxContainer.new()
	cards_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cards_box.add_theme_constant_override("separation", 9)
	sc.add_child(cards_box)

	# 4. Bottom Action Bar (Space Dash Toggle + Try Now!)
	var bot := HBoxContainer.new()
	bot.add_theme_constant_override("separation", 10)
	root_v.add_child(bot)

	btn_space_toggle = _mk_btn("💨 Space พุ่งหลบ: กดค้างชาร์จพุ่งไกล (1.0×→1.2×)", 14, 42, Color(0.82, 0.54, 1.0))
	btn_space_toggle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_space_toggle.pressed.connect(func() -> void:
		space_instant_dash = not space_instant_dash
		_emit_and_refresh()
	)
	bot.add_child(btn_space_toggle)

	lbl_status_bar = _lbl("", 14, Color(0.68, 0.94, 1.0))
	bot.add_child(lbl_status_bar)

	var b_try := _mk_btn("▶ ลองบังคับตัวละครเลย!", 17, 44, Color(0.36, 1.0, 0.58), Color(0.10, 0.34, 0.20))
	b_try.custom_minimum_size = Vector2(240, 44)
	b_try.pressed.connect(func() -> void:
		visible = false
		try_now_requested.emit()
	)
	bot.add_child(b_try)

	_refresh_ui()


func _emit_and_refresh() -> void:
	save_config(active_platform, active_pc_preset, active_mobile_preset, space_instant_dash)
	_refresh_ui()
	config_changed.emit(active_platform, active_pc_preset, active_mobile_preset, space_instant_dash)


func _refresh_ui() -> void:
	var is_pc: bool = (active_platform == "pc")
	btn_tab_pc.add_theme_stylebox_override("normal", _sb(Color(0.24, 0.20, 0.08) if is_pc else Color(0.11, 0.13, 0.18), COL_GOLD if is_pc else Color(0.40, 0.48, 0.58), 3 if is_pc else 2, 10))
	btn_tab_mobile.add_theme_stylebox_override("normal", _sb(Color(0.08, 0.26, 0.18) if not is_pc else Color(0.11, 0.13, 0.18), Color(0.36, 1.0, 0.62) if not is_pc else Color(0.40, 0.48, 0.58), 3 if not is_pc else 2, 10))

	btn_space_toggle.visible = is_pc
	btn_space_toggle.text = "💨 Space พุ่งหลบ: พุ่งทันทีตอนกดลง!" if space_instant_dash else "💨 Space พุ่งหลบ: กดค้างชาร์จพุ่งไกล (1.0×→1.2×)"
	lbl_status_bar.text = "✅ บันทึกอัตโนมัติ"

	for ch in cards_box.get_children():
		ch.queue_free()

	var list: Array[Dictionary] = PC_PRESETS if is_pc else MOBILE_PRESETS
	var cur_id: String = active_pc_preset if is_pc else active_mobile_preset
	for item in list:
		var pid: String = str(item["id"])
		var is_sel: bool = (pid == cur_id)
		var acc: Color = item["accent"] as Color

		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _sb(
			Color(0.14, 0.17, 0.24, 0.98) if is_sel else Color(0.09, 0.11, 0.16, 0.96),
			COL_GOLD if is_sel else acc.darkened(0.35),
			3 if is_sel else 2, 11
		))
		cards_box.add_child(card)

		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 6)
		card.add_child(cv)

		# Card Header Row
		var top_r := HBoxContainer.new()
		top_r.add_theme_constant_override("separation", 8)
		cv.add_child(top_r)

		var t_lbl := _lbl(str(item["title"]), 16, COL_GOLD if is_sel else COL_TEXT)
		t_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top_r.add_child(t_lbl)

		var b_pick := _mk_btn(
			"✅ กำลังใช้อยู่" if is_sel else "👆 เลือกโหมดนี้",
			14, 34,
			Color(0.36, 1.0, 0.58) if is_sel else acc,
			Color(0.10, 0.30, 0.18) if is_sel else Color(0.15, 0.19, 0.27)
		)
		b_pick.custom_minimum_size = Vector2(146, 34)
		b_pick.pressed.connect(func() -> void:
			if is_pc:
				active_pc_preset = pid
			else:
				active_mobile_preset = pid
			_emit_and_refresh()
		)
		top_r.add_child(b_pick)

		var sub_l := _lbl(str(item["sub"]), 13, Color(0.80, 0.88, 0.96))
		cv.add_child(sub_l)

		# Visual Left-Hand (Row 1) & Right-Hand (Row 2) Keycap Diagram — ZERO horizontal overflow!
		var hands_v := VBoxContainer.new()
		hands_v.add_theme_constant_override("separation", 5)
		cv.add_child(hands_v)

		for side_pair in [[str(item["left_hand"]), item["left_keys"]], [str(item["right_hand"]), item["right_keys"]]]:
			var box_s := HBoxContainer.new()
			box_s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			box_s.add_theme_constant_override("separation", 6)
			hands_v.add_child(box_s)
			var sh_l := _lbl(str(side_pair[0]) + ":", 13, acc)
			sh_l.custom_minimum_size = Vector2(148, 0)
			box_s.add_child(sh_l)
			for ktxt in (side_pair[1] as Array):
				box_s.add_child(_mk_keycap(str(ktxt), acc.darkened(0.15)))
