extends Control
## WATER IRON — Standalone Mobile-Legends-Style Graphics Settings Modal
## Shared 1:1 across BOTH Open-World & PvP 3D Arena (live zero-reload updates + unified SharedHeroProfile persistence!).
## Loaded strictly via preload() (no global class_name) for 100% iOS/Android OTA .pck compatibility!

const PerfProfile := preload("res://scripts/world_explore/world_perf_profile.gd")
const SharedProfile := preload("res://scripts/data/shared_hero_profile.gd")

const TIER_DESC_TH: Array[String] = [
	"ต่ำมาก: ลื่นสุด·ประหยัดแบตสุด (เห็นตัวละคร/บอทครบทุกตัว 100%)",
	"ต่ำ: เน้นลื่น·เครื่องเย็น หญ้า 40% พาร์ติเคิล 35% (เห็นครบทุกตัว)",
	"กลาง (แนะนำมือถือ): คมชัดสมดุล หญ้า 65% พาร์ติเคิล 60% ไม่ร้อน",
	"สูง: ภาพสวยคมชัด Bloom นุ่ม หญ้า/พาร์ติเคิล 85% VFX เต็ม (เลี่ยงตัวทำร้อนบนมือถือ)",
	"สูงสุด: ปลดล็อกสุดทุกอย่าง หญ้า/พาร์ติเคิล 100% ขอบฉาก+พื้นดิน 3x เต็มพิกัด!",
]

var _cfg: Dictionary = {}
var _on_apply: Callable = Callable()
var _panel: PanelContainer = null
var _lbl_summary: Label = null
var _lbl_tier_desc: Label = null
var _tier_btns: Array[Button] = []
var _fps_btns: Array[Button] = []
var _fps_values: Array[int] = []
var _sw_outline: Button = null
var _sw_shadow: Button = null
var _sw_hd: Button = null
var _sw_cam: Button = null
var _sw_shake: Button = null
var _sw_dmg_txt: Button = null
var _sw_vfx_dim: Button = null
var _sw_show_fps: Button = null

var _sb_panel: StyleBoxFlat
var _sb_card: StyleBoxFlat
var _sb_seg_off: StyleBoxFlat
var _sb_seg_on: StyleBoxFlat
var _sb_tog_on: StyleBoxFlat
var _sb_tog_off: StyleBoxFlat
var _sb_tog_mid: StyleBoxFlat
var _sb_close: StyleBoxFlat
var _sb_reset: StyleBoxFlat


func _sb(bg: Color, bdr: Color, bw: int = 2, rad: int = 10, pad_x: int = 10, pad_y: int = 6) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = bdr
	s.border_width_left = bw; s.border_width_right = bw
	s.border_width_top = bw; s.border_width_bottom = bw
	s.corner_radius_top_left = rad; s.corner_radius_top_right = rad
	s.corner_radius_bottom_left = rad; s.corner_radius_bottom_right = rad
	s.content_margin_left = pad_x; s.content_margin_right = pad_x
	s.content_margin_top = pad_y; s.content_margin_bottom = pad_y
	return s


func setup(init_cfg: Dictionary, on_apply_cb: Callable) -> void:
	_cfg = PerfProfile.normalize_gfx_settings(init_cfg)
	_on_apply = on_apply_cb
	name = "GraphicsSettingsModal"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false

	_sb_panel = _sb(Color(0.05, 0.07, 0.13, 0.98), Color(0.95, 0.78, 0.34, 0.92), 2, 16, 16, 14)
	_sb_card = _sb(Color(0.09, 0.12, 0.20, 0.92), Color(0.28, 0.36, 0.54, 0.75), 1, 10, 10, 8)
	_sb_seg_off = _sb(Color(0.11, 0.14, 0.22, 0.96), Color(0.32, 0.40, 0.58, 0.78), 1, 8, 8, 7)
	_sb_seg_on = _sb(Color(0.18, 0.46, 0.34, 0.98), Color(0.46, 1.00, 0.72, 1.0), 2, 8, 8, 7)
	_sb_tog_on = _sb(Color(0.15, 0.48, 0.32, 0.98), Color(0.48, 1.00, 0.72, 1.0), 2, 8, 12, 6)
	_sb_tog_off = _sb(Color(0.16, 0.17, 0.22, 0.96), Color(0.42, 0.46, 0.56, 0.80), 1, 8, 12, 6)
	_sb_tog_mid = _sb(Color(0.22, 0.34, 0.54, 0.98), Color(0.56, 0.84, 1.00, 1.0), 2, 8, 12, 6)
	_sb_close = _sb(Color(0.36, 0.10, 0.12, 0.96), Color(1.00, 0.48, 0.48, 0.95), 2, 10, 12, 6)
	_sb_reset = _sb(Color(0.18, 0.20, 0.30, 0.96), Color(0.62, 0.72, 0.94, 0.85), 1, 10, 12, 7)

	# Dimmed click-outside backdrop
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.01, 0.02, 0.05, 0.72)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	bg.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
			close_modal()
		elif ev is InputEventScreenTouch and (ev as InputEventScreenTouch).pressed:
			close_modal()
	)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(640, 0)
	_panel.add_theme_stylebox_override("panel", _sb_panel)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	center.add_child(_panel)

	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size = Vector2(608, 540)
	_panel.add_child(sc)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 7)
	sc.add_child(vb)

	# --- Header ---
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	vb.add_child(hdr)

	var ttl := Label.new()
	ttl.text = "⚙ ตั้งค่ากราฟิก (Graphics)"
	ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ttl.add_theme_font_size_override("font_size", 21)
	ttl.add_theme_color_override("font_color", Color(1.00, 0.90, 0.44))
	hdr.add_child(ttl)

	_lbl_summary = Label.new()
	_lbl_summary.add_theme_font_size_override("font_size", 13)
	_lbl_summary.add_theme_color_override("font_color", Color(0.68, 0.92, 1.00))
	hdr.add_child(_lbl_summary)

	var b_close := Button.new()
	b_close.text = "✕ ปิด"
	b_close.focus_mode = Control.FOCUS_NONE
	b_close.custom_minimum_size = Vector2(84, 38)
	b_close.add_theme_font_size_override("font_size", 15)
	b_close.add_theme_stylebox_override("normal", _sb_close)
	b_close.add_theme_stylebox_override("hover", _sb_close)
	b_close.add_theme_stylebox_override("pressed", _sb_close)
	b_close.pressed.connect(close_modal)
	hdr.add_child(b_close)

	# --- 1. ระดับกราฟิก (5-Tier Segmented Bar) ---
	var card_q := PanelContainer.new()
	card_q.add_theme_stylebox_override("panel", _sb_card)
	vb.add_child(card_q)
	var vb_q := VBoxContainer.new()
	vb_q.add_theme_constant_override("separation", 6)
	card_q.add_child(vb_q)

	var lbl_q := Label.new()
	lbl_q.text = "ระดับกราฟิก (5 ระดับ · เห็นตัวละครและบอทครบทุกตัว)"
	lbl_q.add_theme_font_size_override("font_size", 15)
	lbl_q.add_theme_color_override("font_color", Color(0.95, 0.97, 1.00))
	vb_q.add_child(lbl_q)

	var hb_q := HBoxContainer.new()
	hb_q.add_theme_constant_override("separation", 6)
	vb_q.add_child(hb_q)
	_tier_btns.clear()
	for ti in range(5):
		var tb := Button.new()
		tb.text = PerfProfile.TIER_NAMES_TH[ti]
		tb.focus_mode = Control.FOCUS_NONE
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.custom_minimum_size = Vector2(0, 42)
		tb.add_theme_font_size_override("font_size", 14)
		var captured_ti: int = ti
		tb.pressed.connect(func() -> void:
			_cfg["quality_tier"] = captured_ti
			_commit_and_refresh()
		)
		hb_q.add_child(tb)
		_tier_btns.append(tb)

	_lbl_tier_desc = Label.new()
	_lbl_tier_desc.add_theme_font_size_override("font_size", 12)
	_lbl_tier_desc.add_theme_color_override("font_color", Color(0.76, 0.84, 0.96))
	_lbl_tier_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb_q.add_child(_lbl_tier_desc)

	# --- 2. เฟรมเรต FPS (Independent Segmented Bar) ---
	var card_f := PanelContainer.new()
	card_f.add_theme_stylebox_override("panel", _sb_card)
	vb.add_child(card_f)
	var vb_f := VBoxContainer.new()
	vb_f.add_theme_constant_override("separation", 6)
	card_f.add_child(vb_f)

	var lbl_f := Label.new()
	lbl_f.text = "อัตรารีเฟรช / เฟรมเรต (FPS · แยกอิสระจากระดับภาพ)"
	lbl_f.add_theme_font_size_override("font_size", 15)
	lbl_f.add_theme_color_override("font_color", Color(0.95, 0.97, 1.00))
	vb_f.add_child(lbl_f)

	var hb_f := HBoxContainer.new()
	hb_f.add_theme_constant_override("separation", 6)
	vb_f.add_child(hb_f)
	_fps_btns.clear()
	_fps_values.clear()
	var is_mob: bool = PerfProfile.is_native_mobile()
	var fps_defs: Array = [
		[30, "30 FPS (เย็น)"],
		[60, "60 FPS (ลื่น)"],
		[120, "120 FPS (โปร)"],
	]
	if not is_mob:
		fps_defs.append([0, "สูงสุดตามจอ"])
	for fd in fps_defs:
		var fv: int = int(fd[0])
		var fl: String = str(fd[1])
		var fb := Button.new()
		fb.text = fl
		fb.focus_mode = Control.FOCUS_NONE
		fb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fb.custom_minimum_size = Vector2(0, 40)
		fb.add_theme_font_size_override("font_size", 14)
		var cap_fv: int = fv
		fb.pressed.connect(func() -> void:
			_cfg["fps_cap"] = cap_fv
			_commit_and_refresh()
		)
		hb_f.add_child(fb)
		_fps_btns.append(fb)
		_fps_values.append(fv)

	# --- 3. 8 MLBB Live Switches (2-Column Grid) ---
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	vb.add_child(grid)

	_sw_outline = _add_switch_row(grid, "เส้นขอบตัวละคร", "ขอบหมึกอนิเมะรอบตัวละคร/อาวุธ", func() -> void:
		_cfg["char_outline"] = not bool(_cfg.get("char_outline", true))
		_commit_and_refresh()
	)
	_sw_shadow = _add_switch_row(grid, "เงา (Shadow)", "ปิด / ใต้เท้า (เบา 0%) / เงาจริง", func() -> void:
		_cfg["shadow_mode"] = (int(_cfg.get("shadow_mode", 1)) + 1) % 3
		_commit_and_refresh()
	)
	_sw_hd = _add_switch_row(grid, "โหมด HD", "ดันความคม 3D + สีสดใสขึ้น", func() -> void:
		_cfg["hd_mode"] = not bool(_cfg.get("hd_mode", false))
		_commit_and_refresh()
	)
	_sw_cam = _add_switch_row(grid, "ความสูงกล้อง", "ปกติ (ใกล้ชัด) / ไกล (เห็นกว้าง)", func() -> void:
		_cfg["camera_high"] = not bool(_cfg.get("camera_high", false))
		_commit_and_refresh()
	)
	_sw_shake = _add_switch_row(grid, "จอสั่น (Shake)", "สั่นหน้าจอเวลาคริติคอล/สกิลใหญ่", func() -> void:
		_cfg["screen_shake"] = not bool(_cfg.get("screen_shake", true))
		_commit_and_refresh()
	)
	_sw_dmg_txt = _add_switch_row(grid, "ตัวเลขดาเมจ", "แสดงตัวเลขเด้งเวลาโจมตี", func() -> void:
		_cfg["damage_text"] = not bool(_cfg.get("damage_text", true))
		_commit_and_refresh()
	)
	_sw_vfx_dim = _add_switch_row(grid, "เอฟเฟกต์คนอื่น", "ลดแสงสกิลบอท/คนอื่นตอน 20v20", func() -> void:
		_cfg["vfx_dim_others"] = not bool(_cfg.get("vfx_dim_others", false))
		_commit_and_refresh()
	)
	_sw_show_fps = _add_switch_row(grid, "แสดง FPS มุมจอ", "โชว์เลขเฟรมเรตสดๆ มุมจอ", func() -> void:
		_cfg["show_fps"] = not bool(_cfg.get("show_fps", false))
		_commit_and_refresh()
	)

	# --- Footer ---
	var ftr := HBoxContainer.new()
	ftr.add_theme_constant_override("separation", 10)
	vb.add_child(ftr)

	var b_rst := Button.new()
	b_rst.text = "↺ คืนค่าแนะนำเครื่องนี้"
	b_rst.focus_mode = Control.FOCUS_NONE
	b_rst.custom_minimum_size = Vector2(200, 42)
	b_rst.add_theme_font_size_override("font_size", 14)
	b_rst.add_theme_stylebox_override("normal", _sb_reset)
	b_rst.add_theme_stylebox_override("hover", _sb_reset)
	b_rst.add_theme_stylebox_override("pressed", _sb_reset)
	b_rst.pressed.connect(func() -> void:
		_cfg = PerfProfile.get_default_gfx_settings()
		_commit_and_refresh()
	)
	ftr.add_child(b_rst)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ftr.add_child(sp)

	var b_ok := Button.new()
	b_ok.text = "✓ เสร็จสิ้น"
	b_ok.focus_mode = Control.FOCUS_NONE
	b_ok.custom_minimum_size = Vector2(150, 42)
	b_ok.add_theme_font_size_override("font_size", 15)
	b_ok.add_theme_stylebox_override("normal", _sb_seg_on)
	b_ok.add_theme_stylebox_override("hover", _sb_seg_on)
	b_ok.add_theme_stylebox_override("pressed", _sb_seg_on)
	b_ok.pressed.connect(close_modal)
	ftr.add_child(b_ok)

	refresh_ui()


func _add_switch_row(parent_grid: GridContainer, title_th: String, sub_th: String, on_press: Callable) -> Button:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", _sb_card)
	parent_grid.add_child(card)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	card.add_child(hb)

	var tvb := VBoxContainer.new()
	tvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tvb.add_theme_constant_override("separation", 2)
	hb.add_child(tvb)

	var lt := Label.new()
	lt.text = title_th
	lt.add_theme_font_size_override("font_size", 14)
	lt.add_theme_color_override("font_color", Color(0.96, 0.98, 1.00))
	tvb.add_child(lt)

	var ls := Label.new()
	ls.text = sub_th
	ls.add_theme_font_size_override("font_size", 11)
	ls.add_theme_color_override("font_color", Color(0.66, 0.74, 0.86))
	tvb.add_child(ls)

	var btn := Button.new()
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = Vector2(92, 38)
	btn.add_theme_font_size_override("font_size", 13)
	btn.pressed.connect(on_press)
	hb.add_child(btn)
	return btn


func _style_btn(b: Button, sb: StyleBoxFlat, txt_col: Color) -> void:
	if b == null:
		return
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", sb)
	b.add_theme_stylebox_override("pressed", sb)
	b.add_theme_color_override("font_color", txt_col)


func open_modal(current_cfg: Dictionary = {}) -> void:
	if not current_cfg.is_empty():
		_cfg = PerfProfile.normalize_gfx_settings(current_cfg)
	sync_viewport_layout()
	refresh_ui()
	visible = true


func close_modal() -> void:
	visible = false


func sync_viewport_layout() -> void:
	if _panel == null:
		return
	var vp: Vector2 = get_viewport_rect().size
	if vp.x <= 10.0 or vp.y <= 10.0:
		return
	var target_w: float = clampf(vp.x - 40.0, 480.0, 680.0)
	var target_h: float = clampf(vp.y - 28.0, 320.0, 636.0)
	_panel.custom_minimum_size = Vector2(target_w, 0.0)
	var sc: ScrollContainer = _panel.get_child(0) as ScrollContainer
	if sc != null:
		sc.custom_minimum_size = Vector2(target_w - 32.0, minf(target_h - 28.0, 588.0))


func refresh_ui() -> void:
	var qt: int = clampi(int(_cfg.get("quality_tier", 2)), 0, 4)
	var fc: int = int(_cfg.get("fps_cap", 30))
	for i in range(_tier_btns.size()):
		var act: bool = (i == qt)
		_style_btn(_tier_btns[i], _sb_seg_on if act else _sb_seg_off, Color(1.0, 1.0, 0.92) if act else Color(0.78, 0.84, 0.94))
	if _lbl_tier_desc != null:
		_lbl_tier_desc.text = TIER_DESC_TH[qt]

	for i in range(_fps_btns.size()):
		var act_f: bool = (_fps_values[i] == fc)
		_style_btn(_fps_btns[i], _sb_seg_on if act_f else _sb_seg_off, Color(1.0, 1.0, 0.92) if act_f else Color(0.78, 0.84, 0.94))

	var fps_lbl: String = "จอสูงสุด" if fc <= 0 else ("%d FPS" % fc)
	if _lbl_summary != null:
		_lbl_summary.text = "%s · %s" % [PerfProfile.TIER_NAMES_TH[qt], fps_lbl]

	var b_out: bool = bool(_cfg.get("char_outline", true))
	_sw_outline.text = "เปิด" if b_out else "ปิด"
	_style_btn(_sw_outline, _sb_tog_on if b_out else _sb_tog_off, Color.WHITE if b_out else Color(0.76, 0.80, 0.88))

	var sm: int = clampi(int(_cfg.get("shadow_mode", 1)), 0, 2)
	_sw_shadow.text = PerfProfile.SHADOW_MODE_NAMES_TH[sm]
	_style_btn(_sw_shadow, _sb_tog_off if sm == 0 else (_sb_tog_on if sm == 1 else _sb_tog_mid), Color.WHITE if sm > 0 else Color(0.76, 0.80, 0.88))

	var b_hd: bool = bool(_cfg.get("hd_mode", false))
	_sw_hd.text = "เปิด" if b_hd else "ปิด"
	_style_btn(_sw_hd, _sb_tog_on if b_hd else _sb_tog_off, Color.WHITE if b_hd else Color(0.76, 0.80, 0.88))

	var b_cam: bool = bool(_cfg.get("camera_high", false))
	_sw_cam.text = "ไกล" if b_cam else "ปกติ"
	_style_btn(_sw_cam, _sb_tog_mid if b_cam else _sb_tog_off, Color.WHITE)

	var b_shk: bool = bool(_cfg.get("screen_shake", true))
	_sw_shake.text = "เปิด" if b_shk else "ปิด"
	_style_btn(_sw_shake, _sb_tog_on if b_shk else _sb_tog_off, Color.WHITE if b_shk else Color(0.76, 0.80, 0.88))

	var b_dmg: bool = bool(_cfg.get("damage_text", true))
	_sw_dmg_txt.text = "เปิด" if b_dmg else "ปิด"
	_style_btn(_sw_dmg_txt, _sb_tog_on if b_dmg else _sb_tog_off, Color.WHITE if b_dmg else Color(0.76, 0.80, 0.88))

	var b_vfx: bool = bool(_cfg.get("vfx_dim_others", false))
	_sw_vfx_dim.text = "ลดแสง" if b_vfx else "เต็ม"
	_style_btn(_sw_vfx_dim, _sb_tog_mid if b_vfx else _sb_tog_on, Color.WHITE)

	var b_fps: bool = bool(_cfg.get("show_fps", false))
	_sw_show_fps.text = "เปิด" if b_fps else "ปิด"
	_style_btn(_sw_show_fps, _sb_tog_on if b_fps else _sb_tog_off, Color.WHITE if b_fps else Color(0.76, 0.80, 0.88))


func _commit_and_refresh() -> void:
	_cfg = PerfProfile.normalize_gfx_settings(_cfg)
	PerfProfile.sync_runtime_flags(_cfg)
	SharedProfile.patch_profile({
		"gfx_settings": _cfg.duplicate(true),
		"quality_tier": int(_cfg["quality_tier"]),
		"mobile_fps_60": int(_cfg["fps_cap"]) >= 60 or int(_cfg["fps_cap"]) == 0,
		"reduce_motion": not bool(_cfg["screen_shake"]),
	})
	refresh_ui()
	if _on_apply.is_valid():
		_on_apply.call(_cfg.duplicate(true))
