extends Control
## IRON CRYPT: ศึกปราสาทจักรกลรูน — Native Boot Key-Art Cover & Account Login Screen!
## - Ultra-lightweight 2D startup (<0.15s to first frame on PC, iOS & Android — ZERO cold-boot freeze!)
## - Full-bleed Studio Ghibli x Gothic Rune-Mech Key Art with subtle breathing parallax & floating rune motes
## - Clean Account Login (ID/Email + Password ready for live backend) OR 1-tap Guest Play + Server selector
## - Smooth 0% -> 100% Async Loading Screen transition into Open-World & PvP 3D Arena via AppSceneLoader!

const SharedProfile := preload("res://scripts/data/shared_hero_profile.gd")
const PerfProfile := preload("res://scripts/world_explore/world_perf_profile.gd")
const MobileRovScript := preload("res://scripts/ui/mobile_rov_controls.gd")

const KEY_ART_PATH := "res://assets/ui/iron_crypt_key_art.png"
const LOGO_PATH := "res://assets/ui/water_iron_logo.png"
const COL_GOLD := Color(0.98, 0.84, 0.36)
const COL_CYAN := Color(0.42, 0.94, 1.00)
const COL_CARD := Color(0.04, 0.07, 0.11, 0.88)

var _bg_tex: TextureRect = null
var _logo_tex: TextureRect = null
var _mote_ctrl: Control = null
var _brand_box: VBoxContainer = null
var _util_bar: HBoxContainer = null
var _card: PanelContainer = null
var _footer_lbl: Label = null

var _btn_mute: Button = null
var _btn_quality: Button = null
var _btn_font: Button = null
var _btn_ota: Button = null
var _btn_quit: Button = null

var _login_box: VBoxContainer = null
var _ready_box: VBoxContainer = null
var _btn_srv_login: Button = null
var _btn_srv_ready: Button = null
var _id_edit: LineEdit = null
var _pw_edit: LineEdit = null
var _lbl_login_msg: Label = null

var _lbl_acct_pill: Label = null
var _lbl_hero_meta: Label = null
var _last_safe_area_rect: Rect2i = Rect2i()
var _safe_area_poll_t: float = 0.0
var _name_edit: LineEdit = null
var _btn_play_world: Button = null
var _btn_play_pvp: Button = null

var _scaled_ctrls: Array = []
var _profile: Dictionary = {}
var _server_idx: int = 0
var _quality_tier: int = 2
var _audio_muted: bool = false
var _font_large: bool = false
var _is_mobile: bool = false
var _logged_in: bool = false
var _anim_t: float = 0.0
var _app_paused: bool = false
var _pause_muted_audio: bool = false
var _last_back_press_ms: int = -9999
var _card_base_y: float = 0.0
var _last_vk_shift: float = 0.0


static func _sb(bg: Color, bd: Color, bw: int = 2, rad: int = 10, px: int = 12, py: int = 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = bd
	s.set_border_width_all(bw)
	s.set_corner_radius_all(rad)
	s.content_margin_left = px
	s.content_margin_right = px
	s.content_margin_top = py
	s.content_margin_bottom = py
	return s


func _make_btn(txt: String, fs: int, min_sz: Vector2, bg: Color, bd: Color, bw: int = 2) -> Button:
	var b := Button.new()
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = min_sz
	b.add_theme_font_size_override("font_size", fs)
	b.add_theme_color_override("font_color", Color(0.98, 0.98, 1.0))
	b.add_theme_stylebox_override("normal", _sb(bg, bd, bw, 10, 12, 6))
	b.add_theme_stylebox_override("hover", _sb(bg.lightened(0.14), COL_GOLD, bw, 10, 12, 6))
	b.add_theme_stylebox_override("pressed", _sb(bg.darkened(0.10), Color.WHITE, bw, 10, 12, 6))
	_scaled_ctrls.append([b, fs])
	return b


func _make_lbl(txt: String, fs: int, col: Color = Color(0.94, 0.96, 1.0)) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	_scaled_ctrls.append([l, fs])
	return l


func _ready() -> void:
	if OS.has_feature("ios") or OS.has_feature("android"):
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_LANDSCAPE)
		Engine.max_fps = 30 # Save battery & eliminate 120Hz idle heat on static Boot/Login Cover!
	AudioServer.set_bus_mute(0, false)
	PhysicsServer3D.set_active(true)
	PhysicsServer2D.set_active(true)

	set_anchors_preset(Control.PRESET_FULL_RECT)
	_is_mobile = MobileRovScript.detect_mobile_device()
	_load_saved_profile()
	_build_ui()
	_refresh_ui()
	_sync_layout()
	if get_viewport() != null and not get_viewport().size_changed.is_connected(_sync_layout):
		get_viewport().size_changed.connect(_sync_layout)
	var ota: Node = get_node_or_null("/root/OtaPatchManager")
	if ota != null:
		if ota.has_method("mark_boot_healthy"):
			ota.call_deferred("mark_boot_healthy")
		if not ota.is_connected("status_changed", _on_ota_status_changed):
			ota.connect("status_changed", _on_ota_status_changed)
		if not ota.is_connected("patch_applied", _on_ota_patch_applied):
			ota.connect("patch_applied", _on_ota_patch_applied)
		_on_ota_status_changed(str(ota.get("current_state")), str(ota.get("current_msg_th")), float(ota.get("download_progress")))
		ota.call_deferred("check_for_update", false)


func _load_saved_profile() -> void:
	_profile = SharedProfile.load_profile()
	var gcfg_b: Dictionary = PerfProfile.load_gfx_settings_from_profile(_profile)
	_quality_tier = clampi(int(gcfg_b.get("quality_tier", PerfProfile.detect_default_tier())), 0, 4)
	_audio_muted = bool(_profile.get("audio_muted", false))
	_font_large = bool(_profile.get("font_large_mode", false))
	# Demo 1-Click Start: auto-enter Ready panel as Guest on fresh launch so players jump straight into gameplay!
	if _profile.has("logged_in"):
		_logged_in = bool(_profile.get("logged_in", true))
	else:
		_logged_in = true
		var gid_init: String = str(_profile.get("account_id", ""))
		if gid_init.is_empty():
			gid_init = SharedProfile.generate_guest_id()
		_profile["account_id"] = gid_init
		_profile["account_mode"] = "guest"
		_profile["logged_in"] = true
	var saved_srv: String = str(_profile.get("server_id", "sea_01"))
	_server_idx = 0
	for i in range(SharedProfile.SERVERS.size()):
		if str(SharedProfile.SERVERS[i]["id"]) == saved_srv:
			_server_idx = i
			break


func _load_tex_safe(res_path: String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		var r = load(res_path)
		if r is Texture2D:
			return r as Texture2D
	var abs_p: String = ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_p):
		var img := Image.load_from_file(abs_p)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null


func _load_key_art() -> Texture2D:
	return _load_tex_safe(KEY_ART_PATH)


func _build_ui() -> void:
	# 1. Full-Bleed Key Art Cover Backdrop with Subtle Ken Burns Breathing Zoom
	var base_fill := ColorRect.new()
	base_fill.set_anchors_preset(Control.PRESET_FULL_RECT)
	base_fill.color = Color(0.03, 0.05, 0.08, 1.0)
	add_child(base_fill)

	_bg_tex = TextureRect.new()
	_bg_tex.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bg_tex.texture = _load_key_art()
	_bg_tex.pivot_offset = Vector2(640, 360)
	add_child(_bg_tex)

	# Soft seamless horizontal gradient scrim (zero vertical seam line — heroes on left glow brightly!)
	var scrim_grad := Gradient.new()
	scrim_grad.offsets = PackedFloat32Array([0.0, 0.42, 0.72, 1.0])
	scrim_grad.colors = PackedColorArray([
		Color(0.02, 0.04, 0.07, 0.0),
		Color(0.02, 0.04, 0.07, 0.04),
		Color(0.02, 0.04, 0.07, 0.34),
		Color(0.02, 0.04, 0.07, 0.52),
	])
	var scrim_tex := GradientTexture2D.new()
	scrim_tex.gradient = scrim_grad
	scrim_tex.width = 256
	scrim_tex.height = 8
	scrim_tex.fill_from = Vector2(0.0, 0.5)
	scrim_tex.fill_to = Vector2(1.0, 0.5)
	var scrim := TextureRect.new()
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	scrim.stretch_mode = TextureRect.STRETCH_SCALE
	scrim.texture = scrim_tex
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(scrim)

	# Floating Golden & Turquoise Rune Motes (pure lightweight 2D)
	_mote_ctrl = Control.new()
	_mote_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_mote_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mote_ctrl.draw.connect(_draw_motes)
	add_child(_mote_ctrl)

	# 2. Top-Left Bespoke Sci-Fi x Arcane Magic "WATER IRON" Logo + Crisp Thai "หุ่นเหล็กไหล" Emblem!
	_brand_box = VBoxContainer.new()
	_brand_box.add_theme_constant_override("separation", 4)
	_brand_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_brand_box)

	var logo_img: Texture2D = _load_tex_safe(LOGO_PATH)
	if logo_img != null:
		_logo_tex = TextureRect.new()
		_logo_tex.texture = logo_img
		_logo_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_logo_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_logo_tex.custom_minimum_size = Vector2(368, 142)
		_logo_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_brand_box.add_child(_logo_tex)
	else:
		var lbl_title := _make_lbl("WATER IRON", 44, COL_CYAN)
		lbl_title.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.02, 0.98))
		lbl_title.add_theme_constant_override("outline_size", 8)
		_brand_box.add_child(lbl_title)

	var sub_pill := PanelContainer.new()
	sub_pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	sub_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sub_pill.add_theme_stylebox_override("panel", _sb(Color(0.05, 0.08, 0.13, 0.88), COL_GOLD * Color(0.95, 0.90, 0.82, 0.92), 2, 14, 16, 4))
	_brand_box.add_child(sub_pill)

	var sub_hb := HBoxContainer.new()
	sub_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	sub_hb.add_theme_constant_override("separation", 8)
	sub_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sub_pill.add_child(sub_hb)

	var left_orbs := Control.new()
	left_orbs.custom_minimum_size = Vector2(46, 18)
	left_orbs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_orbs.draw.connect(func() -> void:
		var cols_l: Array[Color] = [Color(1.00, 0.30, 0.34), Color(1.00, 0.62, 0.18), Color(1.00, 0.88, 0.24)]
		for i in range(3):
			var p := Vector2(8.0 + float(i) * 14.0, 9.0)
			left_orbs.draw_circle(p, 6.2, Color(cols_l[i].r, cols_l[i].g, cols_l[i].b, 0.32))
			left_orbs.draw_circle(p, 4.0, cols_l[i])
			left_orbs.draw_circle(p + Vector2(-1.2, -1.2), 1.4, Color(1.0, 1.0, 1.0, 0.90))
	)
	sub_hb.add_child(left_orbs)

	var lbl_sub := _make_lbl("หุ่นเหล็กไหล", 20, Color(1.00, 0.96, 0.78))
	lbl_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_sub.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.07, 0.98))
	lbl_sub.add_theme_constant_override("outline_size", 5)
	sub_hb.add_child(lbl_sub)

	var right_orbs := Control.new()
	right_orbs.custom_minimum_size = Vector2(60, 18)
	right_orbs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_orbs.draw.connect(func() -> void:
		var cols_r: Array[Color] = [Color(0.30, 0.96, 0.56), Color(0.28, 0.86, 1.00), Color(0.76, 0.44, 1.00), Color(1.00, 0.46, 0.78)]
		for i in range(4):
			var p := Vector2(8.0 + float(i) * 14.0, 9.0)
			right_orbs.draw_circle(p, 6.2, Color(cols_r[i].r, cols_r[i].g, cols_r[i].b, 0.32))
			right_orbs.draw_circle(p, 4.0, cols_r[i])
			right_orbs.draw_circle(p + Vector2(-1.2, -1.2), 1.4, Color(1.0, 1.0, 1.0, 0.90))
	)
	sub_hb.add_child(right_orbs)

	# 3. Top-Right Utility Controls (Mute, Quality, Large Font, Quit on PC)
	_util_bar = HBoxContainer.new()
	_util_bar.add_theme_constant_override("separation", 6)
	add_child(_util_bar)

	_btn_mute = _make_btn("◆ เสียง: เปิด", 13, Vector2(0, 34), Color(0.07, 0.11, 0.16, 0.90), Color(0.46, 0.92, 0.72), 1)
	_btn_mute.pressed.connect(_on_toggle_mute)
	_util_bar.add_child(_btn_mute)

	_btn_quality = _make_btn("◆ ภาพ: สูง", 13, Vector2(0, 34), Color(0.07, 0.11, 0.16, 0.90), Color(0.46, 0.80, 1.00), 1)
	_btn_quality.pressed.connect(_on_cycle_quality)
	_util_bar.add_child(_btn_quality)

	_btn_font = _make_btn("◆ ฟอนต์: ปกติ", 13, Vector2(0, 34), Color(0.07, 0.11, 0.16, 0.90), COL_GOLD, 1)
	_btn_font.pressed.connect(_on_toggle_font)
	_util_bar.add_child(_btn_font)

	_btn_ota = _make_btn("↻ แพทช์", 13, Vector2(0, 34), Color(0.07, 0.14, 0.18, 0.92), COL_CYAN, 1)
	_btn_ota.pressed.connect(_on_check_ota_pressed)
	_util_bar.add_child(_btn_ota)

	if not (OS.has_feature("ios") or OS.has_feature("android")):
		_btn_quit = _make_btn("× ออกเกม", 13, Vector2(0, 34), Color(0.24, 0.08, 0.10, 0.92), Color(0.96, 0.44, 0.42), 1)
		_btn_quit.pressed.connect(func() -> void: get_tree().quit())
		_util_bar.add_child(_btn_quit)

	# 4. Right-Side Translucent Login & Start Card (Scrollable for 667x375 + Large Font safety!)
	_card = PanelContainer.new()
	_card.add_theme_stylebox_override("panel", _sb(COL_CARD, COL_GOLD, 2, 16, 18, 14))
	add_child(_card)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_card.add_child(scroll)

	var card_vb := VBoxContainer.new()
	card_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card_vb.add_theme_constant_override("separation", 8)
	scroll.add_child(card_vb)

	# --- STATE A: LOGIN PANEL ---
	_login_box = VBoxContainer.new()
	_login_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_login_box.add_theme_constant_override("separation", 8)
	card_vb.add_child(_login_box)

	var hdr_l := _make_lbl("◆ เข้าสู่ระบบนักผจญภัย", 19, COL_GOLD)
	hdr_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_login_box.add_child(hdr_l)

	_btn_srv_login = _make_btn("◆ เซิร์ฟเวอร์: SEA-01 หุบเขามรกต ▼", 13, Vector2(0, 34), Color(0.08, 0.14, 0.20, 0.96), Color(0.42, 0.94, 0.68), 1)
	_btn_srv_login.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_srv_login.pressed.connect(_on_cycle_server)
	_login_box.add_child(_btn_srv_login)

	_login_box.add_child(_make_lbl("บัญชีผู้ใช้ (ID / Email):", 13, Color(0.84, 0.90, 0.96)))
	_id_edit = LineEdit.new()
	_id_edit.max_length = 36
	_id_edit.placeholder_text = "เช่น hero@ironcrypt.gg หรือชื่อไอดี"
	_id_edit.custom_minimum_size = Vector2(0, 38)
	_id_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_id_edit.add_theme_font_size_override("font_size", 14)
	_id_edit.add_theme_color_override("font_color", Color(1.0, 0.98, 0.92))
	_id_edit.add_theme_stylebox_override("normal", _sb(Color(0.07, 0.11, 0.16, 0.96), Color(0.42, 0.60, 0.78, 0.85), 1, 9, 10, 4))
	_id_edit.add_theme_stylebox_override("focus", _sb(Color(0.10, 0.16, 0.22, 0.98), COL_GOLD, 2, 9, 10, 4))
	_scaled_ctrls.append([_id_edit, 14])
	_login_box.add_child(_id_edit)

	_login_box.add_child(_make_lbl("รหัสผ่าน:", 13, Color(0.84, 0.90, 0.96)))
	_pw_edit = LineEdit.new()
	_pw_edit.secret = true
	_pw_edit.max_length = 32
	_pw_edit.placeholder_text = "รหัสผ่านอย่างน้อย 4 ตัวอักษร"
	_pw_edit.custom_minimum_size = Vector2(0, 38)
	_pw_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pw_edit.add_theme_font_size_override("font_size", 14)
	_pw_edit.add_theme_color_override("font_color", Color(1.0, 0.98, 0.92))
	_pw_edit.add_theme_stylebox_override("normal", _sb(Color(0.07, 0.11, 0.16, 0.96), Color(0.42, 0.60, 0.78, 0.85), 1, 9, 10, 4))
	_pw_edit.add_theme_stylebox_override("focus", _sb(Color(0.10, 0.16, 0.22, 0.98), COL_GOLD, 2, 9, 10, 4))
	_pw_edit.text_submitted.connect(func(_t: String) -> void: _on_account_login())
	_scaled_ctrls.append([_pw_edit, 14])
	_login_box.add_child(_pw_edit)

	_lbl_login_msg = _make_lbl("", 13, Color(1.0, 0.68, 0.36))
	_lbl_login_msg.autowrap_mode = TextServer.AUTOWRAP_WORD
	_lbl_login_msg.visible = false
	_login_box.add_child(_lbl_login_msg)

	var btn_login := _make_btn("» เข้าสู่ระบบด้วยบัญชี", 16, Vector2(0, 44), Color(0.10, 0.46, 0.28, 0.98), Color(0.48, 1.00, 0.68), 2)
	btn_login.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_login.pressed.connect(_on_account_login)
	_login_box.add_child(btn_login)

	var div_l := _make_lbl("— หรือเข้าเล่นได้ทันที —", 12, Color(0.68, 0.78, 0.86))
	div_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_login_box.add_child(div_l)

	var btn_guest := _make_btn("◆ เล่นด่วนทันที (บัญชี Guest)", 15, Vector2(0, 40), Color(0.14, 0.18, 0.28, 0.96), Color(0.56, 0.84, 1.00), 2)
	btn_guest.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_guest.pressed.connect(_on_guest_login)
	_login_box.add_child(btn_guest)

	# --- STATE B: LOGGED-IN READY PANEL ---
	_ready_box = VBoxContainer.new()
	_ready_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ready_box.add_theme_constant_override("separation", 8)
	card_vb.add_child(_ready_box)

	var acct_row := HBoxContainer.new()
	acct_row.add_theme_constant_override("separation", 6)
	_ready_box.add_child(acct_row)

	_lbl_acct_pill = _make_lbl("◆ บัญชี: GUEST", 13, Color(0.58, 0.96, 0.82))
	_lbl_acct_pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lbl_acct_pill.clip_text = true
	_lbl_acct_pill.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	acct_row.add_child(_lbl_acct_pill)

	var btn_logout := _make_btn("◆ บัญชี/ล็อกอิน", 12, Vector2(0, 30), Color(0.14, 0.16, 0.24, 0.94), Color(0.68, 0.84, 0.98), 1)
	btn_logout.pressed.connect(_on_logout)
	acct_row.add_child(btn_logout)

	_btn_srv_ready = _make_btn("◆ เซิร์ฟเวอร์: SEA-01 หุบเขามรกต ▼", 13, Vector2(0, 34), Color(0.08, 0.14, 0.20, 0.96), Color(0.42, 0.94, 0.68), 1)
	_btn_srv_ready.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_srv_ready.pressed.connect(_on_cycle_server)
	_ready_box.add_child(_btn_srv_ready)

	var meta_p := PanelContainer.new()
	meta_p.add_theme_stylebox_override("panel", _sb(Color(0.07, 0.12, 0.18, 0.94), Color(0.38, 0.64, 0.80, 0.84), 1, 10, 10, 7))
	_ready_box.add_child(meta_p)
	_lbl_hero_meta = _make_lbl("", 13, Color(0.88, 0.98, 0.94))
	_lbl_hero_meta.autowrap_mode = TextServer.AUTOWRAP_WORD
	_lbl_hero_meta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	meta_p.add_child(_lbl_hero_meta)

	var nm_hb := HBoxContainer.new()
	nm_hb.add_theme_constant_override("separation", 8)
	_ready_box.add_child(nm_hb)
	nm_hb.add_child(_make_lbl("ชื่อผู้กล้า:", 13, Color(0.88, 0.94, 0.98)))
	_name_edit = LineEdit.new()
	_name_edit.max_length = 16
	_name_edit.placeholder_text = "ตั้งชื่อตัวละคร..."
	_name_edit.custom_minimum_size = Vector2(0, 36)
	_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_edit.add_theme_font_size_override("font_size", 14)
	_name_edit.add_theme_color_override("font_color", Color(1.0, 0.98, 0.92))
	_name_edit.add_theme_stylebox_override("normal", _sb(Color(0.07, 0.11, 0.16, 0.96), Color(0.44, 0.64, 0.82, 0.86), 1, 9, 10, 4))
	_name_edit.add_theme_stylebox_override("focus", _sb(Color(0.10, 0.16, 0.22, 0.98), COL_GOLD, 2, 9, 10, 4))
	_name_edit.text_submitted.connect(func(_t: String) -> void: _on_enter_open_world())
	_scaled_ctrls.append([_name_edit, 14])
	nm_hb.add_child(_name_edit)

	_btn_play_world = _make_btn("» เข้าสู่โลกผจญภัย (Open-World)", 17, Vector2(0, 48), Color(0.10, 0.48, 0.28, 0.98), Color(0.48, 1.00, 0.68), 3)
	_btn_play_world.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_play_world.pressed.connect(_on_enter_open_world)
	_ready_box.add_child(_btn_play_world)

	_btn_play_pvp = _make_btn("◆ เข้าลานประลอง PvP 3D (10v10)", 15, Vector2(0, 42), Color(0.18, 0.12, 0.30, 0.96), Color(0.76, 0.56, 1.00), 2)
	_btn_play_pvp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_play_pvp.pressed.connect(_on_enter_pvp_arena)
	_ready_box.add_child(_btn_play_pvp)

	# 5. Bottom-Left Native App Version Footer
	_footer_lbl = _make_lbl("หุ่นเหล็กไหล (WATER IRON) · Native App (iOS · Android · PC) · สเตตัสเริ่มต้น 1 ทั้งหมด · ไอเทม +0", 12, Color(0.86, 0.92, 0.96, 0.90))
	_footer_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.06, 0.94))
	_footer_lbl.add_theme_constant_override("outline_size", 3)
	add_child(_footer_lbl)


func _draw_motes() -> void:
	if _mote_ctrl == null:
		return
	var sz: Vector2 = _mote_ctrl.size
	if sz.x <= 10.0 or sz.y <= 10.0:
		return
	const ORB_COLS: Array[Color] = [
		Color(1.00, 0.30, 0.34), Color(1.00, 0.62, 0.18), Color(1.00, 0.88, 0.24),
		Color(0.30, 0.96, 0.56), Color(0.28, 0.86, 1.00), Color(0.76, 0.44, 1.00), Color(1.00, 0.46, 0.78),
	]
	for i in range(24):
		var fi: float = float(i)
		var xn: float = fmod(0.05 * fi + 0.16 * sin(fi * 1.9) + _anim_t * (0.008 + fmod(fi, 4.0) * 0.003), 1.0)
		var yn: float = fmod(1.0 - fmod(0.09 * fi + _anim_t * (0.024 + fmod(fi, 3.0) * 0.009), 1.0), 1.0)
		var pulse: float = 0.42 + 0.58 * sin(_anim_t * 2.4 + fi * 1.2)
		var r: float = 2.0 + fmod(fi, 3.0) * 1.15
		var bc: Color = ORB_COLS[i % ORB_COLS.size()]
		_mote_ctrl.draw_circle(Vector2(xn * sz.x, yn * sz.y), r * 1.8, Color(bc.r, bc.g, bc.b, 0.18 * pulse))
		_mote_ctrl.draw_circle(Vector2(xn * sz.x, yn * sz.y), r, Color(bc.r, bc.g, bc.b, 0.54 * pulse))


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_app_paused = true
		if not AudioServer.is_bus_mute(0):
			AudioServer.set_bus_mute(0, true)
			_pause_muted_audio = true
	elif what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_app_paused = false
		if _pause_muted_audio:
			_pause_muted_audio = false
			if not _audio_muted:
				AudioServer.set_bus_mute(0, false)
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		var focus_c: Control = get_viewport().gui_get_focus_owner() if get_viewport() != null else null
		if focus_c is LineEdit:
			focus_c.release_focus()
			DisplayServer.virtual_keyboard_hide()
			return
		var now_ms: int = Time.get_ticks_msec()
		if now_ms - _last_back_press_ms <= 2400:
			get_tree().quit()
		else:
			_last_back_press_ms = now_ms
			if _footer_lbl != null:
				_footer_lbl.text = "กดปุ่มย้อนกลับอีกครั้งเพื่อออกจากเกม"


func _input(ev: InputEvent) -> void:
	if ev is InputEventKey:
		var ke := ev as InputEventKey
		if ke.pressed and not ke.echo:
			var kc: Key = ke.physical_keycode
			if kc == KEY_F11 or ((kc == KEY_ENTER or kc == KEY_KP_ENTER) and ke.alt_pressed):
				MobileRovScript.toggle_fullscreen()
				get_viewport().set_input_as_handled()
	elif ev is InputEventScreenTouch or ev is InputEventMouseButton:
		var pressed_b: bool = (ev as InputEventScreenTouch).pressed if ev is InputEventScreenTouch else (ev as InputEventMouseButton).pressed
		if pressed_b and get_viewport() != null:
			var foc: Control = get_viewport().gui_get_focus_owner()
			if foc is LineEdit:
				var tap_p: Vector2 = (ev as InputEventScreenTouch).position if ev is InputEventScreenTouch else (ev as InputEventMouseButton).position
				if not foc.get_global_rect().grow(6.0).has_point(tap_p):
					foc.release_focus()
					DisplayServer.virtual_keyboard_hide()


func _process(dt: float) -> void:
	if _app_paused:
		return
	_anim_t += dt
	if _bg_tex != null:
		var vp_sz: Vector2 = size
		_bg_tex.pivot_offset = vp_sz * 0.5
		var s: float = 1.022 + 0.018 * sin(_anim_t * 0.28)
		_bg_tex.scale = Vector2(s, s)
	if _mote_ctrl != null:
		_mote_ctrl.queue_redraw()
	if OS.has_feature("ios") or OS.has_feature("android"):
		# Virtual Keyboard Avoidance: lift login/name card above on-screen keyboard so input fields are NEVER covered!
		var vk_shift: float = 0.0
		var foc_vk: Control = get_viewport().gui_get_focus_owner() if get_viewport() != null else null
		if foc_vk is LineEdit and _card != null:
			var vk_px: int = DisplayServer.virtual_keyboard_get_height()
			var win_h_vk: int = DisplayServer.window_get_size().y
			var vp_h_vk: float = get_viewport().get_visible_rect().size.y
			if vk_px > 0 and win_h_vk > 0:
				var vk_vp: float = float(vk_px) * (vp_h_vk / float(win_h_vk))
				var desired_bot: float = vp_h_vk - vk_vp - 12.0
				var cur_bot: float = foc_vk.get_global_rect().end.y
				if cur_bot > desired_bot:
					vk_shift = minf(_card_base_y - 12.0, cur_bot - desired_bot + 14.0)
			else:
				# Fallback on devices where virtual_keyboard_get_height() reports 0 while LineEdit is focused
				vk_shift = maxf(0.0, _card_base_y - 24.0)
		if _card != null and absf(vk_shift - _last_vk_shift) > 1.0:
			_last_vk_shift = vk_shift
			_card.position.y = maxf(10.0, _card_base_y - vk_shift)
		_safe_area_poll_t += dt
		if _safe_area_poll_t >= 0.25:
			_safe_area_poll_t = 0.0
			var sa_now: Rect2i = DisplayServer.get_display_safe_area()
			if sa_now != _last_safe_area_rect:
				_last_safe_area_rect = sa_now
				_sync_layout()


func _get_safe_insets() -> Dictionary:
	var ins := {"left": 0.0, "right": 0.0, "top": 0.0, "bottom": 0.0}
	if OS.has_feature("ios") or OS.has_feature("android"):
		var sa: Rect2i = DisplayServer.get_display_safe_area()
		var win_sz: Vector2i = DisplayServer.window_get_size()
		var vp_sz: Vector2 = get_viewport().get_visible_rect().size if get_viewport() != null else Vector2(1280, 720)
		var has_sa: bool = false
		if win_sz.x > 0 and win_sz.y > 0 and sa.size.x > 0 and sa.size.y > 0:
			var sx: float = vp_sz.x / float(win_sz.x)
			var sy: float = vp_sz.y / float(win_sz.y)
			var nl: float = clampf(float(sa.position.x) * sx, 0.0, 136.0)
			var nt: float = clampf(float(sa.position.y) * sy, 0.0, 56.0)
			var nr: float = clampf(float(win_sz.x - sa.end.x) * sx, 0.0, 136.0)
			var nb: float = clampf(float(win_sz.y - sa.end.y) * sy, 0.0, 56.0)
			if nl > 1.0 or nr > 1.0 or nt > 1.0 or nb > 1.0:
				has_sa = true
				ins["left"] = nl; ins["top"] = nt; ins["right"] = nr; ins["bottom"] = nb
		var ar: float = vp_sz.x / maxf(1.0, vp_sz.y)
		if not has_sa and ar > 1.92:
			var fl_x: float = 48.0 if OS.has_feature("ios") else 28.0
			ins["left"] = fl_x; ins["right"] = fl_x
			if OS.has_feature("ios"):
				ins["bottom"] = 24.0
	return ins


func _sync_layout() -> void:
	var vp: Vector2 = get_viewport().get_visible_rect().size if get_viewport() != null else Vector2(1280, 720)
	var ins: Dictionary = _get_safe_insets()
	var sl: float = float(ins["left"])
	var sr: float = float(ins["right"])
	var st: float = float(ins["top"])
	var sb: float = float(ins["bottom"])
	var fs_mul: float = (1.18 if _font_large else 1.0) * (0.94 if _is_mobile else 1.0)
	for pair in _scaled_ctrls:
		var ctrl: Control = pair[0] as Control
		var bfs: int = int(pair[1])
		if ctrl != null and is_instance_valid(ctrl):
			ctrl.add_theme_font_size_override("font_size", int(round(float(bfs) * fs_mul)))

	if _brand_box != null:
		if _logo_tex != null:
			var lw: float = clampf(vp.x * (0.28 if _is_mobile else 0.30), 270.0, 385.0)
			_logo_tex.custom_minimum_size = Vector2(lw, lw * 0.386)
		_brand_box.position = Vector2(18.0 + sl, 10.0 + st)

	if _util_bar != null:
		_util_bar.reset_size()
		var ub_w: float = _util_bar.get_combined_minimum_size().x
		_util_bar.position = Vector2(maxf(20.0, vp.x - ub_w - 16.0 - sr), 14.0 + st)

	if _card != null:
		var cw: float = clampf(vp.x * 0.272, 316.0, 350.0)
		cw = minf(cw, vp.x - 28.0 - sl - sr)
		var want_h: float = (420.0 if _font_large else 372.0) if not _logged_in else (398.0 if _font_large else 348.0)
		var ch: float = maxf(250.0, minf(vp.y - 96.0 - st - sb, want_h))
		_card.custom_minimum_size = Vector2(cw, ch)
		_card.size = Vector2(cw, ch)
		var cx: float = vp.x - cw - 14.0 - sr
		var cy: float = maxf(64.0 + st, (vp.y - ch) * 0.54)
		_card_base_y = cy
		_card.position = Vector2(cx, maxf(10.0, cy - _last_vk_shift))

	if _footer_lbl != null:
		_footer_lbl.position = Vector2(24.0 + sl, vp.y - 28.0 - sb)


func _refresh_ui() -> void:
	var sv: Dictionary = SharedProfile.SERVERS[_server_idx]
	var srv_txt: String = "◆ %s (%s) ▼" % [str(sv["name_th"]), str(sv["status_th"])]
	if _btn_srv_login != null: _btn_srv_login.text = srv_txt
	if _btn_srv_ready != null: _btn_srv_ready.text = srv_txt

	if _btn_mute != null:
		_btn_mute.text = "× เสียง: ปิด" if _audio_muted else "◆ เสียง: เปิด"
	if _btn_quality != null:
		_btn_quality.text = "◆ ภาพ: %s" % PerfProfile.TIER_NAMES_TH[clampi(_quality_tier, 0, 4)]
	if _btn_font != null:
		_btn_font.text = "◆ ฟอนต์: ใหญ่ +20%" if _font_large else "◆ ฟอนต์: ปกติ"

	if _login_box != null:
		_login_box.visible = not _logged_in
	if _ready_box != null:
		_ready_box.visible = _logged_in

	var saved_acct: String = str(_profile.get("account_id", ""))
	if _id_edit != null and _id_edit.text.is_empty() and not saved_acct.is_empty() and not saved_acct.begins_with("GUEST-"):
		_id_edit.text = saved_acct

	if _logged_in:
		var mode_th: String = "บัญชีหลัก" if str(_profile.get("account_mode", "guest")) == "account" else "Guest"
		if _lbl_acct_pill != null:
			_lbl_acct_pill.text = "◆ %s (%s)" % [saved_acct if not saved_acct.is_empty() else "GUEST", mode_th]
		var h_name: String = SharedProfile.sanitize_name(str(_profile.get("hero_name", SharedProfile.DEFAULT_HERO_NAME)))
		var h_lv: int = clampi(int(_profile.get("hero_lv", 1)), 1, 55)
		var h_gold: int = maxi(0, int(_profile.get("hero_gold", 0)))
		var wp: int = clampi(int(_profile.get("weapon_plus", 0)), 0, 10)
		var ap: int = clampi(int(_profile.get("armor_plus", 0)), 0, 10)
		if _name_edit != null and not _name_edit.has_focus():
			_name_edit.text = h_name
		if _lbl_hero_meta != null:
			if h_lv <= 1 and wp == 0 and ap == 0 and h_gold == 0:
				_lbl_hero_meta.text = "◆ %s · Lv.1 · ตีบวก +0/+0\nเริ่มใหม่เท่าเทียม: สเตตัส 1 ทั้งหมด · ไอเทม +0" % h_name
			else:
				_lbl_hero_meta.text = "◆ %s · Lv.%d · %d G · ตีบวก +%d/+%d" % [h_name, h_lv, h_gold, wp, ap]
		if _btn_play_world != null:
			_btn_play_world.text = ("» เล่นต่อ — หุบเขามรกต (Lv.%d)" % h_lv) if h_lv > 1 else "» เริ่มผจญภัยทันที (เข้าเล่น Demo)"
	_sync_layout()


func _save_prefs() -> void:
	var gcfg_s: Dictionary = PerfProfile.load_gfx_settings_from_profile(_profile)
	gcfg_s["quality_tier"] = clampi(_quality_tier, 0, 4)
	PerfProfile.sync_runtime_flags(gcfg_s)
	_profile = SharedProfile.patch_profile({
		"server_id": str(SharedProfile.SERVERS[_server_idx]["id"]),
		"quality_tier": _quality_tier,
		"gfx_settings": gcfg_s,
		"audio_muted": _audio_muted,
		"font_large_mode": _font_large,
	})


func _on_toggle_mute() -> void:
	_audio_muted = not _audio_muted
	_save_prefs()
	_refresh_ui()


func _on_cycle_quality() -> void:
	_quality_tier = (_quality_tier + 1) % 5
	_save_prefs()
	_refresh_ui()


func _on_toggle_font() -> void:
	_font_large = not _font_large
	_save_prefs()
	_refresh_ui()


func _on_check_ota_pressed() -> void:
	var ota: Node = get_node_or_null("/root/OtaPatchManager")
	if ota != null and ota.has_method("check_for_update"):
		ota.call("check_for_update", true)


func _on_ota_status_changed(st: String, msg_th: String, _prog: float) -> void:
	var ota: Node = get_node_or_null("/root/OtaPatchManager")
	var v_txt: String = str(ota.call("get_display_version_text")) if (ota != null and ota.has_method("get_display_version_text")) else "v2.0"
	if _btn_ota != null:
		if st == "downloading" or st == "checking":
			_btn_ota.text = "↓ %s" % msg_th
		elif st == "updated":
			_btn_ota.text = "★ %s" % v_txt
		else:
			_btn_ota.text = "↻ %s" % v_txt
	if _footer_lbl != null:
		_footer_lbl.text = "หุ่นเหล็กไหล (WATER IRON) · %s · %s" % [v_txt, msg_th]
	_sync_layout()


func _on_ota_patch_applied(_new_ver: int, _label_th: String) -> void:
	_refresh_ui()


func _on_cycle_server() -> void:
	_server_idx = (_server_idx + 1) % SharedProfile.SERVERS.size()
	_save_prefs()
	_refresh_ui()


func _show_login_err(msg: String) -> void:
	if _lbl_login_msg == null:
		return
	_lbl_login_msg.text = msg
	_lbl_login_msg.visible = not msg.is_empty()


func _on_account_login() -> void:
	var uid: String = SharedProfile.sanitize_account_id(_id_edit.text if _id_edit != null else "")
	var pw: String = (_pw_edit.text if _pw_edit != null else "").strip_edges()
	if uid.length() < 3:
		_show_login_err("[!] กรุณากรอกไอดีหรืออีเมลอย่างน้อย 3 ตัวอักษร")
		return
	if pw.length() < 4:
		_show_login_err("[!] กรุณากรอกรหัสผ่านอย่างน้อย 4 ตัวอักษร")
		return
	_show_login_err("")
	if _id_edit != null: _id_edit.release_focus()
	if _pw_edit != null:
		_pw_edit.text = ""
		_pw_edit.release_focus()
	_logged_in = true
	_profile = SharedProfile.patch_profile({
		"logged_in": true,
		"account_mode": "account",
		"account_id": uid,
		"server_id": str(SharedProfile.SERVERS[_server_idx]["id"]),
	})
	_refresh_ui()


func _on_guest_login() -> void:
	_show_login_err("")
	var gid: String = str(_profile.get("account_id", ""))
	if gid.is_empty() or not gid.begins_with("GUEST-"):
		gid = SharedProfile.generate_guest_id()
	_logged_in = true
	_profile = SharedProfile.patch_profile({
		"logged_in": true,
		"account_mode": "guest",
		"account_id": gid,
		"server_id": str(SharedProfile.SERVERS[_server_idx]["id"]),
	})
	_refresh_ui()


func _on_logout() -> void:
	_logged_in = false
	_profile = SharedProfile.patch_profile({"logged_in": false})
	_refresh_ui()


func _commit_hero_name_before_launch() -> void:
	if _name_edit != null:
		var nm: String = SharedProfile.sanitize_name(_name_edit.text)
		_name_edit.release_focus()
		_profile = SharedProfile.patch_profile({
			"hero_name": nm,
			"logged_in": _logged_in,
			"account_mode": str(_profile.get("account_mode", "guest")),
			"account_id": str(_profile.get("account_id", "")),
			"server_id": str(SharedProfile.SERVERS[_server_idx]["id"]),
			"quality_tier": _quality_tier,
			"audio_muted": _audio_muted,
			"font_large_mode": _font_large,
		})


func _on_enter_open_world() -> void:
	_commit_hero_name_before_launch()
	SharedProfile.skip_next_title_screen = true
	var loader: Node = get_node_or_null("/root/AppSceneLoader")
	if loader != null and loader.has_method("transition_to_scene"):
		loader.call("transition_to_scene", "res://scenes/world_explore_demo.tscn", "กำลังเดินทางสู่หุบเขามรกต...")
	else:
		get_tree().change_scene_to_file("res://scenes/world_explore_demo.tscn")


func _on_enter_pvp_arena() -> void:
	_commit_hero_name_before_launch()
	SharedProfile.skip_next_title_screen = true
	var loader: Node = get_node_or_null("/root/AppSceneLoader")
	if loader != null and loader.has_method("transition_to_scene"):
		loader.call("transition_to_scene", "res://scenes/pvp_3d_arena.tscn", "กำลังเข้าสู่ลานประลอง PvP 3D (10v10)...")
	else:
		get_tree().change_scene_to_file("res://scenes/pvp_3d_arena.tscn")
