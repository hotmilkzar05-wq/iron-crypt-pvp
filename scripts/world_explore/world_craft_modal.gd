class_name WorldCraftModal
extends RefCounted
## หุ่นเหล็กไหล — WATER IRON: AAA 2-Column Camp Blacksmith Forge & Ritual Workshop!
## - Top color-coded Resource Pill Strip + Category Tabs with Craftable Count Badges
## - Left: Scannable Recipe List with Ready/Missing/Owned badges | Right: Anvil Focus Card with Artwork/Icon Preview,
##   HFlowContainer Requirement Chips (Emerald met / Coral missing + zone hint), 0.65s Forge Ritual Animation
##   (hammer shake + molten glow + sheen + SFX) & Instant-Equip CTA ("★ สวมใส่ทันที!")!
## - 100% Native Sarabun Thai glyphs, PC (1280x720+) & Mobile iPhone 8 (667x375) safe!

const EquipReg := preload("res://scripts/data/equipment_registry.gd")
const MechReg := preload("res://scripts/data/mech_registry.gd")
const SkillIcons := preload("res://scripts/ui/skill_icon_atlas.gd")
const RuneTheme := preload("res://scripts/ui/rune_ui_theme.gd")
const JuiceFX := preload("res://scripts/ui/ui_juice_fx.gd")

const COL_GOLD := Color(0.98, 0.82, 0.34)

const CAT_DEFS: Array[Dictionary] = [
	{"slot": "weapon", "lbl": "อาวุธหลัก",   "ids": ["cutlass", "brass_hammer", "harpoon", "steam_rifle", "tide_staff"]},
	{"slot": "head",   "lbl": "หมวก",        "ids": ["ghost_hood", "ironclad_helm", "captain_hat", "steam_goggles", "medic_tricorne"]},
	{"slot": "chest",  "lbl": "ชุดเกราะ",     "ids": ["pirate_coat", "bastion_cuirass", "brass_plate", "talisman_robe", "herbal_coat"]},
	{"slot": "boots",  "lbl": "รองเท้า",      "ids": ["captain_boots", "iron_anchor_boots", "wave_boots", "gear_boots", "medic_stride_boots"]},
	{"slot": "pet",    "lbl": "สัตว์เลี้ยง",  "ids": ["clockwork_parrot", "gold_firefly", "mini_naga", "ghost_lantern"]},
]

const ITEM_ICONS: Dictionary = {
	"cutlass": "na_cutlass", "brass_hammer": "na_brass_hammer", "harpoon": "na_harpoon",
	"steam_rifle": "na_steam_rifle", "tide_staff": "na_tide_staff",
	"ghost_hood": "head_vanish", "ironclad_helm": "head_ironclad", "captain_hat": "head_shield",
	"steam_goggles": "head_focus", "medic_tricorne": "head_medic",
	"pirate_coat": "chest_lifesteal", "bastion_cuirass": "chest_bastion", "brass_plate": "chest_fortress",
	"talisman_robe": "chest_frenzy", "herbal_coat": "chest_heal_zone",
	"captain_boots": "boot_dash", "iron_anchor_boots": "boot_iron_anchor", "wave_boots": "boot_heal",
	"gear_boots": "boot_smoke", "medic_stride_boots": "boot_medic_stride",
	"clockwork_parrot": "buff_cdr", "gold_firefly": "buff_crit", "mini_naga": "buff_overdrive", "ghost_lantern": "buff_skill",
}

const BANNER_PATHS: Dictionary = {
	"cutlass":      "res://assets/ui/banners/banner_cutlass.png",
	"brass_hammer": "res://assets/ui/banners/banner_brass_hammer.png",
	"harpoon":      "res://assets/ui/banners/banner_harpoon.png",
	"steam_rifle":  "res://assets/ui/banners/banner_steam_rifle.png",
	"tide_staff":   "res://assets/ui/banners/banner_tide_staff.png",
}

var root_ctrl: Control = null
var panel: PanelContainer = null
var _combat = null
var _on_crafted: Callable = Callable()
var _on_equip_now: Callable = Callable()
var _on_closed: Callable = Callable()

var _cat_idx: int = 0
var _sel_item_id: String = ""
var _forging_busy: bool = false
var _just_crafted_key: String = ""
var _is_mobile: bool = false
var _font_scale: float = 1.0
var _safe_insets: Dictionary = {}

var _lbl_hdr: Label = null
var _lbl_bark: Label = null
var _smith_portrait: PanelContainer = null
var _res_hb: HFlowContainer = null
var _cat_btns: Array[Button] = []
var _list_vb: VBoxContainer = null
var _anvil_panel: PanelContainer = null
var _anvil_sheen: ColorRect = null
var _anvil_flash: ColorRect = null
var _anvil_art_box: PanelContainer = null
var _anvil_art_tex: TextureRect = null
var _anvil_icon_box: PanelContainer = null
var _anvil_icon_tex: TextureRect = null
var _lbl_anvil_name: Label = null
var _lbl_anvil_mech: Label = null
var _lbl_anvil_desc: Label = null
var _req_flow: HFlowContainer = null
var _lbl_anvil_status: Label = null
var _btn_forge: Button = null
var _btn_equip_now: Button = null
var _all_scaled: Array = []


func _sb(bg: Color, bdr: Color, bw: int = 2, rad: int = 9, px: int = 10, py: int = 6) -> StyleBoxFlat:
	return RuneTheme.make_plate(bg, bdr, bw, mini(rad, 9), px, py, 6 if bw >= 2 else 0)


func _make_lbl(txt: String, fs: int, col: Color) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.03, 0.94))
	l.add_theme_constant_override("outline_size", 2)
	_all_scaled.append([l, fs])
	return l


func _make_btn(txt: String, fs: int, min_sz: Vector2, bg: Color, bdr: Color) -> Button:
	var b := Button.new()
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = min_sz
	b.add_theme_font_size_override("font_size", fs)
	b.add_theme_color_override("font_color", RuneTheme.COL_IVORY)
	RuneTheme.make_btn_styles(b, bg, bdr, 2, 7, 10, 5)
	_all_scaled.append([b, fs])
	return b


func setup(parent_layer: CanvasLayer, combat_bridge, on_crafted: Callable, on_closed: Callable, on_equip_now: Callable = Callable()) -> void:
	_combat = combat_bridge
	_on_crafted = on_crafted
	_on_closed = on_closed
	_on_equip_now = on_equip_now
	_all_scaled.clear()

	root_ctrl = Control.new()
	root_ctrl.name = "WorldCraftModalRoot"
	root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_ctrl.mouse_filter = Control.MOUSE_FILTER_STOP
	root_ctrl.visible = false
	parent_layer.add_child(root_ctrl)

	var backdrop := RuneTheme.make_vignette_backdrop(0.78)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	backdrop.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and not _forging_busy:
			var mb := ev as InputEventMouseButton
			if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
				set_open(false)
	)
	root_ctrl.add_child(backdrop)

	panel = PanelContainer.new()
	panel.anchor_left = 0.5; panel.anchor_right = 0.5
	panel.anchor_top = 0.5; panel.anchor_bottom = 0.5
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.add_theme_stylebox_override("panel", RuneTheme.make_plate(RuneTheme.COL_FORGE_BG, RuneTheme.COL_EMBER, 2, 10, 14, 10, 16))
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	root_ctrl.add_child(panel)
	RuneTheme.attach_brass_corners(panel, RuneTheme.COL_EMBER, 14.0)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 6)
	panel.add_child(vb)

	# 1. Header Row: Blacksmith Portrait + Title & Reactive 1-Line Bark + Close
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	vb.add_child(hdr)
	_smith_portrait = RuneTheme.make_portrait_medallion("res://assets/ui/portraits/npc_blacksmith.png", 46.0, RuneTheme.COL_EMBER)
	hdr.add_child(_smith_portrait)

	var hdr_vb := VBoxContainer.new()
	hdr_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr_vb.add_theme_constant_override("separation", 1)
	hdr.add_child(hdr_vb)
	_lbl_hdr = _make_lbl("◈ โรงหลอมช่างเหล็กทมิฬ · คราฟต์ปลดล็อกอุปกรณ์ (5/24)", 16, COL_GOLD)
	_lbl_hdr.clip_text = true
	_lbl_hdr.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hdr_vb.add_child(_lbl_hdr)
	_lbl_bark = _make_lbl("ช่างเหล็กทมิฬ: “เลือกชิ้นที่อยากหลอมได้เลย — วัตถุดิบครบเมื่อไหร่ค้อนพร้อมตี!”", 12, Color(1.00, 0.84, 0.62))
	_lbl_bark.clip_text = true
	_lbl_bark.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hdr_vb.add_child(_lbl_bark)

	var btn_close := _make_btn("× ปิด", 13, Vector2(68, 34), Color(0.28, 0.09, 0.11, 0.95), Color(0.96, 0.42, 0.42))
	btn_close.pressed.connect(func() -> void:
		if not _forging_busy:
			set_open(false)
	)
	hdr.add_child(btn_close)

	# 2. Compact Color-Coded Resource Pill Chips (Gold + 4 Zone Materials)
	_res_hb = HFlowContainer.new()
	_res_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_res_hb.add_theme_constant_override("h_separation", 6)
	_res_hb.add_theme_constant_override("v_separation", 4)
	vb.add_child(_res_hb)

	# 3. 5 Category Tabs with Craftable Count Badges
	var cat_hb := HBoxContainer.new()
	cat_hb.add_theme_constant_override("separation", 5)
	vb.add_child(cat_hb)
	_cat_btns.clear()
	for ci in range(CAT_DEFS.size()):
		var cap_ci: int = ci
		var cb := _make_btn(str(CAT_DEFS[ci]["lbl"]), 12, Vector2(0, 30), Color(0.10, 0.11, 0.15, 0.94), Color(0.38, 0.46, 0.58))
		cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cb.pressed.connect(func() -> void:
			if _forging_busy:
				return
			_cat_idx = cap_ci
			_sel_item_id = ""
			_just_crafted_key = ""
			refresh()
		)
		cat_hb.add_child(cb)
		_cat_btns.append(cb)

	# 4. 2-Column Split Body (Left: Compact Recipe List | Right: Anvil Focus & Ritual Card!)
	var split := HBoxContainer.new()
	split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 10)
	vb.add_child(split)

	var list_scroll := ScrollContainer.new()
	list_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_scroll.size_flags_stretch_ratio = 1.05
	list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	split.add_child(list_scroll)

	_list_vb = VBoxContainer.new()
	_list_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_vb.add_theme_constant_override("separation", 5)
	list_scroll.add_child(_list_vb)

	# Right Column: The Anvil Focus Card (Scrollable internally so iPhone 8 + 20% font NEVER clips!)
	_anvil_panel = PanelContainer.new()
	_anvil_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_anvil_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_anvil_panel.size_flags_stretch_ratio = 1.0
	_anvil_panel.clip_contents = true
	_anvil_panel.add_theme_stylebox_override("panel", RuneTheme.make_plate(Color(0.09, 0.08, 0.11, 0.96), RuneTheme.COL_BRASS, 2, 9, 10, 8, 10))
	split.add_child(_anvil_panel)

	var anvil_wrap := Control.new()
	anvil_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	anvil_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	anvil_wrap.clip_contents = true
	_anvil_panel.add_child(anvil_wrap)

	var anvil_scroll := ScrollContainer.new()
	anvil_scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	anvil_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	anvil_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	anvil_wrap.add_child(anvil_scroll)

	var a_vb := VBoxContainer.new()
	a_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	a_vb.add_theme_constant_override("separation", 6)
	anvil_scroll.add_child(a_vb)

	# Anvil Preview Strip (Banner art for Weapons, Glowing Icon Socket for Armor/Pets!)
	var prev_hb := HBoxContainer.new()
	prev_hb.add_theme_constant_override("separation", 10)
	a_vb.add_child(prev_hb)

	_anvil_art_box = PanelContainer.new()
	_anvil_art_box.custom_minimum_size = Vector2(76, 108)
	_anvil_art_box.clip_contents = true
	_anvil_art_box.add_theme_stylebox_override("panel", RuneTheme.make_plate(Color(0.04, 0.06, 0.09, 0.98), COL_GOLD, 2, 7, 2, 2, 6))
	prev_hb.add_child(_anvil_art_box)
	_anvil_art_tex = TextureRect.new()
	_anvil_art_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_anvil_art_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_anvil_art_box.add_child(_anvil_art_tex)

	_anvil_icon_box = PanelContainer.new()
	_anvil_icon_box.custom_minimum_size = Vector2(64, 64)
	_anvil_icon_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_anvil_icon_box.add_theme_stylebox_override("panel", RuneTheme.make_plate(Color(0.08, 0.12, 0.18, 0.98), COL_GOLD, 2, 8, 6, 6, 6))
	prev_hb.add_child(_anvil_icon_box)
	_anvil_icon_tex = TextureRect.new()
	_anvil_icon_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_anvil_icon_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_anvil_icon_box.add_child(_anvil_icon_tex)

	var pv_txt := VBoxContainer.new()
	pv_txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pv_txt.add_theme_constant_override("separation", 3)
	prev_hb.add_child(pv_txt)
	_lbl_anvil_name = _make_lbl("", 15, COL_GOLD)
	_lbl_anvil_name.autowrap_mode = TextServer.AUTOWRAP_WORD
	pv_txt.add_child(_lbl_anvil_name)
	_lbl_anvil_mech = _make_lbl("", 12, RuneTheme.COL_EMERALD)
	_lbl_anvil_mech.autowrap_mode = TextServer.AUTOWRAP_WORD
	pv_txt.add_child(_lbl_anvil_mech)
	_lbl_anvil_desc = _make_lbl("", 12, RuneTheme.COL_IVORY)
	_lbl_anvil_desc.autowrap_mode = TextServer.AUTOWRAP_WORD
	pv_txt.add_child(_lbl_anvil_desc)

	var req_hdr := _make_lbl("◈ วัตถุดิบที่ใช้หลอม:", 12, RuneTheme.COL_BRASS)
	a_vb.add_child(req_hdr)

	_req_flow = HFlowContainer.new()
	_req_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_req_flow.add_theme_constant_override("h_separation", 6)
	_req_flow.add_theme_constant_override("v_separation", 5)
	a_vb.add_child(_req_flow)

	_lbl_anvil_status = _make_lbl("", 12, RuneTheme.COL_EMERALD)
	_lbl_anvil_status.autowrap_mode = TextServer.AUTOWRAP_WORD
	_lbl_anvil_status.visible = false
	a_vb.add_child(_lbl_anvil_status)

	var cta_hb := HBoxContainer.new()
	cta_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	cta_hb.add_theme_constant_override("separation", 8)
	a_vb.add_child(cta_hb)

	_btn_forge = _make_btn("» ตีหลอมปลดล็อก", 14, Vector2(160, 40), Color(0.38, 0.22, 0.05, 0.98), COL_GOLD)
	_btn_forge.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_forge.pressed.connect(_on_forge_pressed)
	cta_hb.add_child(_btn_forge)

	_btn_equip_now = _make_btn("★ สวมใส่ทันที!", 14, Vector2(138, 40), Color(0.10, 0.34, 0.24, 0.98), RuneTheme.COL_EMERALD)
	_btn_equip_now.visible = false
	_btn_equip_now.pressed.connect(_on_equip_now_pressed)
	cta_hb.add_child(_btn_equip_now)

	# Molten Sheen & Climax Flash Overlays on top of Anvil Card
	_anvil_sheen = JuiceFX.attach_sheen_overlay(anvil_wrap, Color(1.0, 0.88, 0.42, 0.56))
	_anvil_flash = ColorRect.new()
	_anvil_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_anvil_flash.color = Color(1.0, 0.90, 0.52, 0.0)
	_anvil_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	anvil_wrap.add_child(_anvil_flash)


func set_open(open: bool, cat_idx: int = -1, focus_item_id: String = "") -> void:
	if root_ctrl == null:
		return
	root_ctrl.visible = open
	if open:
		_forging_busy = false
		_just_crafted_key = ""
		if cat_idx >= 0:
			_cat_idx = clampi(cat_idx, 0, CAT_DEFS.size() - 1)
		_sel_item_id = focus_item_id
		refresh()
		sync_layout(_is_mobile, _font_scale, _safe_insets)
		JuiceFX.pop_open_modal(panel, 0.20)
	else:
		if _on_closed.is_valid():
			_on_closed.call()


func is_open() -> bool:
	return root_ctrl != null and root_ctrl.visible


func sync_layout(is_mobile: bool, font_scale: float, safe_ins: Dictionary = {}) -> void:
	_is_mobile = is_mobile
	_font_scale = clampf(font_scale, 1.0, 1.25)
	if not safe_ins.is_empty():
		_safe_insets = safe_ins.duplicate()
	if _smith_portrait != null:
		var psz: float = 34.0 if is_mobile else 48.0
		_smith_portrait.custom_minimum_size = Vector2(psz, psz)
	if _anvil_art_box != null:
		_anvil_art_box.custom_minimum_size = Vector2(54, 78) if is_mobile else Vector2(78, 112)
	if _anvil_icon_box != null:
		_anvil_icon_box.custom_minimum_size = Vector2(46, 46) if is_mobile else Vector2(64, 64)
	for pair in _all_scaled:
		var c: Control = pair[0] as Control
		var bfs: int = int(pair[1])
		if c != null and is_instance_valid(c):
			c.add_theme_font_size_override("font_size", maxi(10, int(round(float(bfs) * _font_scale * (0.86 if is_mobile else 1.0)))))
	if panel != null and root_ctrl != null and root_ctrl.get_viewport() != null:
		var vp: Vector2 = root_ctrl.get_viewport().get_visible_rect().size
		var sl: float = float(_safe_insets.get("left", 0.0))
		var sr: float = float(_safe_insets.get("right", 0.0))
		var st: float = float(_safe_insets.get("top", 0.0))
		var sb_f: float = float(_safe_insets.get("bottom", 0.0))
		var pw: float = maxf(320.0, minf(vp.x - ((16.0 if is_mobile else 56.0) + sl + sr), 880.0))
		var ph: float = maxf(240.0, minf(vp.y - ((14.0 if is_mobile else 48.0) + st + sb_f), 590.0))
		var sx: float = (sl - sr) * 0.5
		var sy: float = (st - sb_f) * 0.5
		panel.offset_left = -pw * 0.5 + sx; panel.offset_right = pw * 0.5 + sx
		panel.offset_top = -ph * 0.5 + sy; panel.offset_bottom = ph * 0.5 + sy
		panel.custom_minimum_size = Vector2(pw, ph)
		panel.size = Vector2(pw, ph)


func _count_craftable_in_cat(ci: int) -> int:
	if _combat == null:
		return 0
	var cd: Dictionary = CAT_DEFS[ci]
	var sl: String = str(cd["slot"])
	var cnt: int = 0
	for iid_v in (cd["ids"] as Array):
		if bool(_combat.can_craft_gear(sl, str(iid_v)).get("ok", false)):
			cnt += 1
	return cnt


func _make_pill_chip(txt: String, col: Color, bg: Color) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", RuneTheme.make_plate(bg, col, 1, 6, 8, 3, 0))
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", maxi(10, int(round((11.0 if _is_mobile else 12.0) * _font_scale))))
	l.add_theme_color_override("font_color", col.lightened(0.32))
	p.add_child(l)
	return p


func refresh() -> void:
	if _combat == null or _list_vb == null:
		return
	var u_sum: Dictionary = _combat.get_unlocked_gear_summary()
	if _lbl_hdr != null:
		_lbl_hdr.text = "◈ โรงหลอมช่างเหล็กทมิฬ · คราฟต์ปลดล็อกอุปกรณ์ (%d/%d ชิ้น)" % [int(u_sum["unlocked"]), int(u_sum["total"])]

	# 1. Top Color-Coded Resource Pill Chips
	if _res_hb != null:
		for ch in _res_hb.get_children():
			ch.queue_free()
		_res_hb.add_child(_make_pill_chip("◆ ทอง: %d G" % int(_combat.hero_gold), COL_GOLD, Color(0.16, 0.13, 0.05, 0.94)))
		for mk in ["emerald_wood", "gold_scale", "moon_talisman", "steam_crystal"]:
			var md: Dictionary = EquipReg.MATS[mk]
			var mc: Color = md["col"] as Color
			_res_hb.add_child(_make_pill_chip("● %s: %d" % [str(md["name_th"]), int(_combat.materials.get(mk, 0))], mc, mc.darkened(0.76)))

	# 2. Category Tabs with Craftable Count Badges
	var total_ready: int = 0
	for ci in range(_cat_btns.size()):
		var act: bool = (ci == _cat_idx)
		var rdy_c: int = _count_craftable_in_cat(ci)
		total_ready += rdy_c
		var base_l: String = str(CAT_DEFS[ci]["lbl"])
		_cat_btns[ci].text = ("%s (+%d)" % [base_l, rdy_c]) if rdy_c > 0 else base_l
		var bdr_c: Color = COL_GOLD if act else (RuneTheme.COL_EMERALD if rdy_c > 0 else Color(0.36, 0.44, 0.56))
		RuneTheme.make_btn_styles(_cat_btns[ci], Color(0.28, 0.16, 0.05, 0.98) if act else Color(0.09, 0.11, 0.16, 0.92), bdr_c, 2 if (act or rdy_c > 0) else 1, 7, 6, 4)

	if _lbl_bark != null and _just_crafted_key.is_empty():
		if total_ready > 0:
			_lbl_bark.text = "ช่างเหล็กทมิฬ: “ของพร้อมหลอมตั้ง %d ชิ้น! จะให้ข้าตีชิ้นไหนก่อนดี?”" % total_ready
		else:
			_lbl_bark.text = "ช่างเหล็กทมิฬ: “%sดูแต่ละชิ้นเพื่อเช็คโซนฟาร์มวัตถุดิบ — แรร์สีทองดรอป x3!”" % ("แตะ" if _is_mobile else "คลิก")

	# 3. Left Column Compact Scannable Recipe List
	for ch in _list_vb.get_children():
		ch.queue_free()
	var cdef: Dictionary = CAT_DEFS[_cat_idx]
	var sl: String = str(cdef["slot"])
	var ids: Array = cdef["ids"] as Array
	if _sel_item_id.is_empty() or not (_sel_item_id in ids):
		# Auto-pick first craftable locked item, else first locked item, else first item!
		var pick_id: String = str(ids[0])
		for cand in ids:
			if bool(_combat.can_craft_gear(sl, str(cand)).get("ok", false)):
				pick_id = str(cand); break
		if _combat.is_gear_unlocked(sl, pick_id):
			for cand2 in ids:
				if not _combat.is_gear_unlocked(sl, str(cand2)):
					pick_id = str(cand2); break
		_sel_item_id = pick_id

	var fs_r: int = maxi(10, int(round((11.0 if _is_mobile else 13.0) * _font_scale)))
	for iid_v in ids:
		var iid: String = str(iid_v)
		var idef: Dictionary = EquipReg.get_item_def(sl, iid)
		var icol: Color = idef.get("color", COL_GOLD) as Color
		var is_unl: bool = _combat.is_gear_unlocked(sl, iid)
		var can_ok: bool = bool(_combat.can_craft_gear(sl, iid).get("ok", false))
		var is_sel: bool = (iid == _sel_item_id)

		var row_btn := Button.new()
		row_btn.focus_mode = Control.FOCUS_NONE
		row_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row_btn.custom_minimum_size = Vector2(0, 42 if _is_mobile else 50)
		row_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row_btn.clip_text = true
		row_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		row_btn.icon = SkillIcons.get_skill_icon(str(ITEM_ICONS.get(iid, "na_cutlass")))
		row_btn.expand_icon = true
		var stat_tag: String = "✓ ปลดล็อกแล้ว" if is_unl else ("★ พร้อมหลอม!" if can_ok else "· วัตถุดิบยังไม่ครบ")
		row_btn.text = "%s\n%s" % [str(idef.get("name_th", iid)), stat_tag]
		row_btn.add_theme_font_size_override("font_size", fs_r)
		row_btn.add_theme_color_override("font_color", RuneTheme.COL_EMERALD if is_unl else (COL_GOLD if can_ok else RuneTheme.COL_IVORY))
		var rbg: Color = icol.darkened(0.46) if is_sel else (Color(0.07, 0.14, 0.11, 0.92) if is_unl else Color(0.08, 0.10, 0.14, 0.92))
		var rbdr: Color = Color.WHITE if is_sel else (COL_GOLD if can_ok else (RuneTheme.COL_EMERALD.darkened(0.25) if is_unl else icol.darkened(0.35)))
		RuneTheme.make_btn_styles(row_btn, rbg, rbdr, 3 if is_sel else (2 if can_ok else 1), 8, 8, 4)
		var cap_id: String = iid
		row_btn.pressed.connect(func() -> void:
			if _forging_busy:
				return
			_sel_item_id = cap_id
			_just_crafted_key = ""
			JuiceFX.spring_tap(row_btn)
			_refresh_anvil_focus()
			refresh()
		)
		_list_vb.add_child(row_btn)

	_refresh_anvil_focus()


func _refresh_anvil_focus() -> void:
	if _combat == null or _sel_item_id.is_empty():
		return
	var sl: String = str(CAT_DEFS[_cat_idx]["slot"])
	var iid: String = _sel_item_id
	var idef: Dictionary = EquipReg.get_item_def(sl, iid)
	var icol: Color = idef.get("color", COL_GOLD) as Color
	var is_unl: bool = _combat.is_gear_unlocked(sl, iid)
	var chk: Dictionary = _combat.can_craft_gear(sl, iid)
	var can_ok: bool = bool(chk.get("ok", false))
	var rec: Dictionary = EquipReg.get_craft_recipe(sl, iid)
	var need_g: int = int(rec.get("gold", 120))
	var need_m: Dictionary = rec.get("mats", {}) as Dictionary

	var is_wep: bool = (sl == "weapon")
	if _anvil_art_box != null and _anvil_art_tex != null:
		_anvil_art_box.visible = is_wep
		if is_wep:
			_anvil_art_tex.texture = RuneTheme.load_ui_texture(str(BANNER_PATHS.get(iid, "")))
			_anvil_art_box.add_theme_stylebox_override("panel", RuneTheme.make_plate(Color(0.04, 0.06, 0.09, 0.98), icol.lightened(0.15), 2, 7, 2, 2, 6))
	if _anvil_icon_box != null and _anvil_icon_tex != null:
		_anvil_icon_box.visible = not is_wep
		if not is_wep:
			_anvil_icon_tex.texture = SkillIcons.get_skill_icon(str(ITEM_ICONS.get(iid, "na_cutlass")))
			_anvil_icon_box.add_theme_stylebox_override("panel", RuneTheme.make_plate(icol.darkened(0.60), icol.lightened(0.20), 2, 8, 6, 6, 6))

	if _lbl_anvil_name != null:
		_lbl_anvil_name.text = "◈ " + str(idef.get("name_th", iid))
		_lbl_anvil_name.add_theme_color_override("font_color", RuneTheme.COL_EMERALD if is_unl else icol.lightened(0.32))
	if _lbl_anvil_mech != null:
		if is_wep:
			var mdef: Dictionary = MechReg.get_mech(MechReg.get_mech_for_weapon(iid))
			_lbl_anvil_mech.visible = true
			_lbl_anvil_mech.text = "★ ปลดล็อกร่างนักรบ + หุ่น: %s" % str(mdef.get("name_th", "หุ่นรูน"))
		else:
			_lbl_anvil_mech.visible = true
			_lbl_anvil_mech.text = "◆ สาย: %s · %s" % [str(idef.get("role_tag_th", "")), str(idef.get("short_stat_th", ""))]
	if _lbl_anvil_desc != null:
		var d_txt: String = str(idef.get("desc_th", idef.get("short_stat_th", "")))
		var cur_w_id: String = str(_combat.equipped_gear.get("weapon", "steam_rifle"))
		var cur_w_ranged: bool = bool(EquipReg.get_item_def("weapon", cur_w_id).get("is_ranged", false))
		if sl == "chest" and cur_w_ranged and iid in ["brass_plate", "bastion_cuirass"]:
			d_txt += "\n[!] คำเตือนสายยิงไกล: สวมเกราะหนักนี้จะโดนลดดาเมจ -20% และความเร็ว -8%"
		_lbl_anvil_desc.text = d_txt

	# Requirement Pills via HFlowContainer
	if _req_flow != null:
		for ch in _req_flow.get_children():
			ch.queue_free()
		var g_ok: bool = int(_combat.hero_gold) >= need_g
		_req_flow.add_child(_make_pill_chip(
			("ทอง %d/%d G ✓" if g_ok else "ทอง %d/%d G") % [int(_combat.hero_gold), need_g],
			RuneTheme.COL_EMERALD if g_ok else RuneTheme.COL_EMBER,
			Color(0.07, 0.18, 0.12, 0.94) if g_ok else Color(0.20, 0.10, 0.06, 0.94)
		))
		for mk in need_m.keys():
			var req_q: int = int(need_m[mk])
			var have_q: int = int(_combat.materials.get(mk, 0))
			var m_ok: bool = have_q >= req_q
			var m_nm: String = str((EquipReg.MATS.get(mk, {}) as Dictionary).get("name_th", mk))
			var chip_txt: String = ("%s %d/%d ✓" % [m_nm, have_q, req_q]) if m_ok else ("%s %d/%d · %s" % [m_nm, have_q, req_q, EquipReg.get_mat_zone_hint_th(str(mk))])
			_req_flow.add_child(_make_pill_chip(
				chip_txt,
				RuneTheme.COL_EMERALD if m_ok else Color(1.00, 0.56, 0.36),
				Color(0.07, 0.18, 0.12, 0.94) if m_ok else Color(0.20, 0.08, 0.07, 0.94)
			))

	var just_hit: bool = (_just_crafted_key == "%s:%s" % [sl, iid])
	if _lbl_anvil_status != null:
		if just_hit:
			_lbl_anvil_status.visible = true
			_lbl_anvil_status.text = "★ หลอมสำเร็จ!! ปลดล็อกเข้าคลังเจ๊มิ้นแล้ว — กดสวมใส่ทันทีได้เลย!"
			_lbl_anvil_status.add_theme_color_override("font_color", COL_GOLD)
		elif is_unl:
			_lbl_anvil_status.visible = true
			_lbl_anvil_status.text = "✓ ชิ้นนี้ปลดล็อกอยู่ในคลังแล้ว (กดสวมใส่ทันที หรือไปเปลี่ยนที่เจ๊มิ้นได้ตลอด!)"
			_lbl_anvil_status.add_theme_color_override("font_color", RuneTheme.COL_EMERALD)
		else:
			_lbl_anvil_status.visible = false

	if _btn_forge != null:
		_btn_forge.visible = not is_unl
		_btn_forge.disabled = (not can_ok) or _forging_busy
		_btn_forge.text = ("» ตีหลอมปลดล็อก (-%d G)" % need_g) if can_ok else "วัตถุดิบยังไม่ครบ"
		RuneTheme.make_btn_styles(_btn_forge, Color(0.42, 0.24, 0.05, 0.98) if can_ok else Color(0.11, 0.12, 0.15, 0.90), COL_GOLD if can_ok else Color(0.32, 0.36, 0.42), 2, 8, 10, 6)
	if _btn_equip_now != null:
		var is_cur_eq: bool = (str(_combat.equipped_gear.get(sl, "")) == iid)
		_btn_equip_now.visible = is_unl
		_btn_equip_now.disabled = is_cur_eq
		_btn_equip_now.text = "✓ สวมใส่อยู่แล้ว" if is_cur_eq else "★ สวมใส่ทันที!"


func _on_forge_pressed() -> void:
	if _combat == null or _forging_busy or _sel_item_id.is_empty():
		return
	var sl: String = str(CAT_DEFS[_cat_idx]["slot"])
	var iid: String = _sel_item_id
	var chk: Dictionary = _combat.can_craft_gear(sl, iid)
	if not bool(chk.get("ok", false)):
		return
	_forging_busy = true
	if _btn_forge != null:
		_btn_forge.disabled = true
		_btn_forge.text = "◆ กำลังตีเหล็กหลอม..."
	if _lbl_bark != null:
		_lbl_bark.text = "ช่างเหล็กทมิฬ: “เปรี้ยง!! เหล็กไหลกำลังหลอมประสานวิญญาณ!”"
	var muted_now: bool = (_combat.combat_audio != null and _combat.combat_audio.muted)
	JuiceFX.play_item_sfx(root_ctrl, "brass_hammer", "weapon", muted_now)

	# 0.60s Tactile Forge Ritual Animation (Heat border -> 2 hammer strikes -> Molten Flash -> Unlock Climax!)
	if _anvil_panel != null and _anvil_panel.get_tree() != null:
		var orig_x: float = _anvil_panel.position.x
		var tw: Tween = _anvil_panel.create_tween()
		tw.tween_property(_anvil_panel, "position:x", orig_x + 5.0, 0.06)
		tw.tween_property(_anvil_panel, "position:x", orig_x - 5.0, 0.06)
		tw.tween_property(_anvil_panel, "position:x", orig_x + 4.0, 0.06)
		tw.tween_property(_anvil_panel, "position:x", orig_x, 0.08)
		tw.tween_callback(func() -> void:
			JuiceFX.play_item_sfx(root_ctrl, "brass_hammer", "weapon", muted_now)
			if _anvil_flash != null:
				_anvil_flash.color = Color(1.0, 0.88, 0.44, 0.72)
				var ftw: Tween = _anvil_flash.create_tween()
				ftw.tween_property(_anvil_flash, "color:a", 0.0, 0.36).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			JuiceFX.flash_sheen(_anvil_sheen, Color(1.0, 0.92, 0.56, 0.65), 0.45)
			_complete_forge_commit(sl, iid, muted_now)
		)
	else:
		_complete_forge_commit(sl, iid, muted_now)


func _complete_forge_commit(sl: String, iid: String, muted_now: bool) -> void:
	_forging_busy = false
	var res: Dictionary = _combat.craft_unlock_gear(sl, iid)
	if bool(res.get("ok", false)):
		_just_crafted_key = "%s:%s" % [sl, iid]
		JuiceFX.play_item_sfx(root_ctrl, "confirm", "confirm", muted_now)
		if _lbl_bark != null:
			_lbl_bark.text = "ช่างเหล็กทมิฬ: “สำเร็จ!! [%s] หลอมเสร็จสมบูรณ์ — กดสวมใส่ทันทีได้เลย!”" % str(res.get("item_name", iid))
		if _on_crafted.is_valid():
			_on_crafted.call()
	refresh()


func _on_equip_now_pressed() -> void:
	if _combat == null or _sel_item_id.is_empty():
		return
	var sl: String = str(CAT_DEFS[_cat_idx]["slot"])
	var iid: String = _sel_item_id
	var prev_unl: bool = _combat.armory_npc_unlocked
	_combat.armory_npc_unlocked = true
	var res: Dictionary = _combat.equip_custom_slot(sl, iid)
	_combat.armory_npc_unlocked = prev_unl
	if bool(res.get("ok", false)):
		var muted_now: bool = (_combat.combat_audio != null and _combat.combat_audio.muted)
		JuiceFX.play_item_sfx(root_ctrl, iid, sl, muted_now)
		if _on_equip_now.is_valid():
			_on_equip_now.call()
		if _lbl_anvil_status != null:
			_lbl_anvil_status.visible = true
			_lbl_anvil_status.text = "★ สวมใส่เรียบร้อย! ตัวละครและสกิลอัปเดตพร้อมลุยแล้ว!"
			_lbl_anvil_status.add_theme_color_override("font_color", RuneTheme.COL_EMERALD)
	refresh()
