class_name WorldTitleOverlay
extends RefCounted
## IRON CRYPT: ศึกปราสาทจักรกลรูน — Live-3D-Background Main Title & Start Screen!
## - Displays over the live sunlit 3D Emerald Valley (zero duplicate loading, 0ms transition into gameplay!)
## - 100% Native Sarabun Thai glyphs (zero tofu boxes) & responsive on PC (1280x720+) & Mobile (iPhone 8 667x375)!

const COL_GOLD := Color(0.98, 0.84, 0.36)

var root_ctrl: Control = null
var card: PanelContainer = null
var _lbl_hero_meta: Label = null
var _name_edit: LineEdit = null
var _btn_play: Button = null
var _btn_pvp: Button = null
var _on_enter_world: Callable = Callable()
var _on_enter_pvp: Callable = Callable()
var _combat = null
var _is_mobile: bool = false
var _font_scale: float = 1.0
var _safe_insets: Dictionary = {"left": 0.0, "right": 0.0, "top": 0.0, "bottom": 0.0}
var _scroll: ScrollContainer = null
var _scaled_ctrls: Array = []


static func _sb(bg: Color, bd: Color, bw: int = 2, rad: int = 12, px: int = 14, py: int = 10) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg; s.border_color = bd
	s.set_border_width_all(bw); s.set_corner_radius_all(rad)
	s.content_margin_left = px; s.content_margin_right = px
	s.content_margin_top = py; s.content_margin_bottom = py
	return s


func setup(modal_layer: CanvasLayer, combat_ref, on_enter_world: Callable, on_enter_pvp: Callable) -> void:
	_combat = combat_ref
	_on_enter_world = on_enter_world
	_on_enter_pvp = on_enter_pvp

	root_ctrl = Control.new()
	root_ctrl.name = "WorldTitleOverlayRoot"
	root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_ctrl.mouse_filter = Control.MOUSE_FILTER_STOP
	root_ctrl.visible = false
	modal_layer.add_child(root_ctrl)

	# Subtle cinematic veil letting the sunlit 3D Campfire, Harbor & Emerald Valley shine through!
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.02, 0.04, 0.07, 0.42)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	root_ctrl.add_child(bg)

	# Centered Translucent Gold-Bordered Title Card
	card = PanelContainer.new()
	card.anchor_left = 0.5; card.anchor_right = 0.5
	card.anchor_top = 0.5; card.anchor_bottom = 0.5
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card.grow_vertical = Control.GROW_DIRECTION_BOTH
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.add_theme_stylebox_override("panel", _sb(Color(0.04, 0.07, 0.11, 0.88), COL_GOLD, 3, 18, 22, 16))
	root_ctrl.add_child(card)

	_scroll = ScrollContainer.new()
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	card.add_child(_scroll)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 8)
	_scroll.add_child(vb)

	var lbl_badge := Label.new()
	lbl_badge.text = "◆ WATER IRON · ACTION MMORPG ◆"
	lbl_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_badge.add_theme_font_size_override("font_size", 13)
	lbl_badge.add_theme_color_override("font_color", Color(0.46, 0.94, 0.98))
	vb.add_child(lbl_badge)
	_scaled_ctrls.append([lbl_badge, 13])

	var lbl_logo := Label.new()
	lbl_logo.text = "หุ่นเหล็กไหล"
	lbl_logo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_logo.add_theme_font_size_override("font_size", 40)
	lbl_logo.add_theme_color_override("font_color", Color(1.00, 0.94, 0.62))
	lbl_logo.add_theme_color_override("font_outline_color", Color(0.04, 0.03, 0.02, 0.98))
	lbl_logo.add_theme_constant_override("outline_size", 6)
	vb.add_child(lbl_logo)
	_scaled_ctrls.append([lbl_logo, 40])

	var lbl_sub := Label.new()
	lbl_sub.text = "WATER IRON"
	lbl_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_sub.add_theme_font_size_override("font_size", 18)
	lbl_sub.add_theme_color_override("font_color", Color(0.92, 0.96, 1.00))
	vb.add_child(lbl_sub)
	_scaled_ctrls.append([lbl_sub, 18])

	# Saved Hero Summary Pill
	var meta_p := PanelContainer.new()
	meta_p.add_theme_stylebox_override("panel", _sb(Color(0.07, 0.12, 0.17, 0.92), Color(0.38, 0.64, 0.78, 0.82), 1, 10, 12, 6))
	vb.add_child(meta_p)
	_lbl_hero_meta = Label.new()
	_lbl_hero_meta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_hero_meta.autowrap_mode = TextServer.AUTOWRAP_WORD
	_lbl_hero_meta.add_theme_font_size_override("font_size", 14)
	_lbl_hero_meta.add_theme_color_override("font_color", Color(0.84, 0.98, 0.92))
	meta_p.add_child(_lbl_hero_meta)
	_scaled_ctrls.append([_lbl_hero_meta, 14])

	# Quick Character Name Field
	var nm_hb := HBoxContainer.new()
	nm_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	nm_hb.add_theme_constant_override("separation", 8)
	vb.add_child(nm_hb)

	var nm_lbl := Label.new()
	nm_lbl.text = "ชื่อตัวละคร:"
	nm_lbl.add_theme_font_size_override("font_size", 14)
	nm_lbl.add_theme_color_override("font_color", Color(0.88, 0.92, 0.96))
	nm_hb.add_child(nm_lbl)
	_scaled_ctrls.append([nm_lbl, 14])

	_name_edit = LineEdit.new()
	_name_edit.max_length = 16
	_name_edit.placeholder_text = "ตั้งชื่อผู้กล้า..."
	_name_edit.custom_minimum_size = Vector2(160, 36)
	_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_edit.add_theme_font_size_override("font_size", 15)
	_name_edit.add_theme_color_override("font_color", Color(1.0, 0.98, 0.90))
	_name_edit.add_theme_stylebox_override("normal", _sb(Color(0.07, 0.11, 0.16, 0.96), Color(0.45, 0.64, 0.80, 0.85), 1, 9, 10, 4))
	_name_edit.add_theme_stylebox_override("focus", _sb(Color(0.10, 0.16, 0.22, 0.98), COL_GOLD, 2, 9, 10, 4))
	_name_edit.text_submitted.connect(func(_t: String) -> void: trigger_enter_world())
	nm_hb.add_child(_name_edit)
	_scaled_ctrls.append([_name_edit, 15])

	# Primary Action: Enter Open-World (0ms instant transition!)
	_btn_play = Button.new()
	_btn_play.text = "» เข้าสู่โลกผจญภัย (Open-World)"
	_btn_play.focus_mode = Control.FOCUS_NONE
	_btn_play.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_play.custom_minimum_size = Vector2(0, 48)
	_btn_play.add_theme_font_size_override("font_size", 18)
	_btn_play.add_theme_color_override("font_color", Color(1.00, 0.99, 0.90))
	_btn_play.add_theme_stylebox_override("normal", _sb(Color(0.10, 0.48, 0.28, 0.98), Color(0.48, 1.00, 0.68), 3, 12, 14, 6))
	_btn_play.add_theme_stylebox_override("hover", _sb(Color(0.14, 0.60, 0.36, 1.00), COL_GOLD, 3, 12, 14, 6))
	_btn_play.add_theme_stylebox_override("pressed", _sb(Color(0.08, 0.38, 0.22, 1.00), Color.WHITE, 3, 12, 14, 6))
	_btn_play.pressed.connect(trigger_enter_world)
	vb.add_child(_btn_play)
	_scaled_ctrls.append([_btn_play, 18])

	# Secondary Action: Direct Entry to PvP 3D Arena 10v10
	_btn_pvp = Button.new()
	_btn_pvp.text = "◆ เข้าลานประลอง PvP 3D (10v10)"
	_btn_pvp.focus_mode = Control.FOCUS_NONE
	_btn_pvp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_pvp.custom_minimum_size = Vector2(0, 42)
	_btn_pvp.add_theme_font_size_override("font_size", 15)
	_btn_pvp.add_theme_color_override("font_color", Color(0.96, 0.92, 1.00))
	_btn_pvp.add_theme_stylebox_override("normal", _sb(Color(0.16, 0.12, 0.28, 0.95), Color(0.76, 0.56, 1.00), 2, 11, 14, 5))
	_btn_pvp.add_theme_stylebox_override("hover", _sb(Color(0.24, 0.18, 0.40, 0.98), COL_GOLD, 2, 11, 14, 5))
	_btn_pvp.pressed.connect(trigger_enter_pvp)
	vb.add_child(_btn_pvp)
	_scaled_ctrls.append([_btn_pvp, 15])

	var lbl_foot := Label.new()
	lbl_foot.text = "รองรับเต็มรูปแบบ: PC · iOS · Android  |  5 สายอาวุธ + มิกซ์อุปกรณ์ + สเตตัส RO + หุ่นรูน [R]"
	lbl_foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_foot.autowrap_mode = TextServer.AUTOWRAP_WORD
	lbl_foot.add_theme_font_size_override("font_size", 12)
	lbl_foot.add_theme_color_override("font_color", Color(0.72, 0.80, 0.88))
	vb.add_child(lbl_foot)
	_scaled_ctrls.append([lbl_foot, 12])

	refresh()


func _commit_pending_name() -> void:
	if _combat != null and _name_edit != null:
		var raw: String = _name_edit.text.strip_edges()
		if not raw.is_empty():
			_combat.set_hero_name(raw)


func trigger_enter_world() -> void:
	_commit_pending_name()
	if _name_edit != null:
		_name_edit.release_focus()
	set_open(false)
	if _on_enter_world.is_valid():
		_on_enter_world.call()


func trigger_enter_pvp() -> void:
	_commit_pending_name()
	if _name_edit != null:
		_name_edit.release_focus()
	if _on_enter_pvp.is_valid():
		_on_enter_pvp.call()


func set_open(open: bool) -> void:
	if root_ctrl == null:
		return
	root_ctrl.visible = open
	if open:
		refresh()
		sync_layout(_is_mobile, _font_scale, _safe_insets)


func is_open() -> bool:
	return root_ctrl != null and root_ctrl.visible


func is_typing_text() -> bool:
	return _name_edit != null and _name_edit.has_focus()


func sync_layout(is_mobile: bool, font_scale: float = 1.0, safe_ins: Dictionary = {}) -> void:
	_is_mobile = is_mobile
	_font_scale = clampf(font_scale, 1.0, 1.30)
	if not safe_ins.is_empty():
		_safe_insets = safe_ins.duplicate()
	for pair in _scaled_ctrls:
		var ctrl: Control = pair[0] as Control
		var bfs: int = int(pair[1])
		if ctrl != null and is_instance_valid(ctrl):
			var eff: int = int(round(float(bfs) * _font_scale * (0.90 if is_mobile else 1.0)))
			ctrl.add_theme_font_size_override("font_size", eff)
	if card == null or root_ctrl == null or root_ctrl.get_viewport() == null:
		return
	var vp: Vector2 = root_ctrl.get_viewport().get_visible_rect().size
	var sl: float = float(_safe_insets.get("left", 0.0))
	var sr: float = float(_safe_insets.get("right", 0.0))
	var st: float = float(_safe_insets.get("top", 0.0))
	var sb: float = float(_safe_insets.get("bottom", 0.0))
	var cw: float = maxf(300.0, minf(vp.x - (24.0 if is_mobile else 80.0) - sl - sr, 540.0))
	var ch: float = maxf(240.0, minf(vp.y - (18.0 if is_mobile else 56.0) - st - sb, 430.0))
	var sx: float = (sl - sr) * 0.5
	var sy: float = (st - sb) * 0.5
	card.custom_minimum_size = Vector2(cw, ch)
	card.offset_left = -cw * 0.5 + sx; card.offset_right = cw * 0.5 + sx
	card.offset_top = -ch * 0.5 + sy; card.offset_bottom = ch * 0.5 + sy
	card.reset_size()


func refresh() -> void:
	if _combat == null:
		return
	if _name_edit != null and not _name_edit.has_focus():
		_name_edit.text = _combat.hero_name
	var fp: int = _combat.get_free_ro_points()
	if _lbl_hero_meta != null:
		var pt_s: String = (" · แต้ม RO เหลือ +%d" % fp) if fp > 0 else ""
		_lbl_hero_meta.text = "◆ %s · Lv.%d · %d G · ตีบวก +%d/+%d%s" % [
			_combat.hero_name, _combat.hero_lv, _combat.hero_gold, _combat.weapon_plus, _combat.armor_plus, pt_s
		]
	if _btn_play != null:
		_btn_play.text = ("» เล่นต่อ — ผจญภัยหุบเขามรกต (Lv.%d)" % _combat.hero_lv) if _combat.hero_lv > 1 else "» เริ่มผจญภัยหุบเขามรกต (Open-World)"
