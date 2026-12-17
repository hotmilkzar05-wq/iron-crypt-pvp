class_name WorldCharacterModal
extends RefCounted
## IRON CRYPT — Open-World Character, Mix-and-Match Gear, Material Bag & RO 6-Stat Allocation Modal!
## - 100% Native Sarabun Thai glyphs (ZERO missing emoji/tofu boxes!)
## - Responsive PC (1280x720+) & Mobile iPhone 8 (667x375) + +20% Large Font safe via ScrollContainers!

const EquipReg := preload("res://scripts/data/equipment_registry.gd")
const MasteryData := preload("res://scripts/data/equipment_mastery_data.gd")
const StatData := preload("res://scripts/data/stat_allocation_data.gd")
const SkillIcons := preload("res://scripts/ui/skill_icon_atlas.gd")
const RuneTheme := preload("res://scripts/ui/rune_ui_theme.gd")
const JuiceFX := preload("res://scripts/ui/ui_juice_fx.gd")
const QuestReg := preload("res://scripts/data/quest_registry.gd")

const COL_GOLD := Color(0.96, 0.80, 0.32)
const COL_BG := Color(0.05, 0.08, 0.12, 0.96)
const COL_CARD := Color(0.09, 0.13, 0.19, 0.94)

const SLOT_DEFS: Array[Dictionary] = [
	{"slot": "weapon", "title": "อาวุธหลัก (เปลี่ยนร่างนักรบ + พลังสาย + หุ่นรบเหล็กไหล)", "ids": ["cutlass", "brass_hammer", "harpoon", "steam_rifle", "tide_staff"]},
	{"slot": "head",   "title": "หมวก · ปรับแต่งพลังเวทมนตร์ติดตัว (Passive)",              "ids": ["ghost_hood", "ironclad_helm", "captain_hat", "steam_goggles", "medic_tricorne"]},
	{"slot": "chest",  "title": "ชุดเกราะ · ปรับแต่งเวทมนตร์กดใช้ [C] & บัพปาร์ตี้",          "ids": ["pirate_coat", "bastion_cuirass", "brass_plate", "talisman_robe", "herbal_coat"]},
	{"slot": "boots",  "title": "รองเท้า · ปรับแต่งท่าเอาตัวรอด [Space]",                     "ids": ["captain_boots", "iron_anchor_boots", "wave_boots", "gear_boots", "medic_stride_boots"]},
	{"slot": "pet",    "title": "สัตว์เลี้ยงคู่ใจ (บินเก็บของ & โบนัสติดตัว)",                 "ids": ["clockwork_parrot", "gold_firefly", "mini_naga", "ghost_lantern"]},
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

const SHORT_NAMES: Dictionary = {
	"cutlass": "ดาบคู่", "brass_hammer": "ค้อนยักษ์", "harpoon": "เคียวโซ่", "steam_rifle": "ปืนยาว", "tide_staff": "คทาเวท",
	"ghost_hood": "ฮู้ดพราง", "ironclad_helm": "หมวกเหล็ก", "captain_hat": "มงกุฎล้างCC", "steam_goggles": "แว่นคริ/CD", "medic_tricorne": "หมวกฮีล",
	"pirate_coat": "คลุมดูดเลือด", "bastion_cuirass": "เกราะปราการ", "brass_plate": "เกราะสะท้อน", "talisman_robe": "อาภรณ์คลั่ง", "herbal_coat": "เสื้อวงฮีล",
	"captain_boots": "พุ่งเงา", "iron_anchor_boots": "ปักหลัก", "wave_boots": "พุ่งฮีล", "gear_boots": "พุ่งหมอก", "medic_stride_boots": "วิ่งฮีล",
	"clockwork_parrot": "แมวดำ(-CD)", "gold_firefly": "จิ้งจอก(คริ)", "mini_naga": "ราชสีห์(หุ่น)", "ghost_lantern": "นกฮูก(หุ่น++)",
}

const PRESET_CLEAN: Array[Dictionary] = [
	{"id": "crit_agi",    "lbl": "ฟันไวคริ",    "col": Color(0.98, 0.36, 0.38)},
	{"id": "bruiser_str", "lbl": "กึ่งแทงค์",   "col": Color(0.98, 0.76, 0.26)},
	{"id": "sniper_dex",  "lbl": "ชาร์จยิงไว", "col": Color(0.76, 0.50, 1.00)},
	{"id": "medic_int",   "lbl": "หมอฮีลไว",   "col": Color(0.28, 0.94, 0.58)},
	{"id": "tank_vit",    "lbl": "แทงค์อมตะ",   "col": Color(0.42, 0.78, 1.00)},
]

var root_ctrl: Control = null
var panel: PanelContainer = null
var _combat = null
var _on_gear_changed: Callable = Callable()
var _on_stats_changed: Callable = Callable()
var _on_closed: Callable = Callable()
var _on_jump_craft: Callable = Callable()
var _active_tab: int = 0 # 0 = Gear & Bag, 1 = RO 6-Stats
var _armory_mode: bool = false
var _font_scale: float = 1.0
var _is_mobile: bool = false
var _slot_title_lbls: Array[Dictionary] = []

var _lbl_header: Label = null
var _mint_portrait: PanelContainer = null
var _name_row: HBoxContainer = null
var _btn_edit_name_toggle: Button = null
var _name_edit: LineEdit = null
var _btn_save_name: Button = null
var _btn_gender_toggle: Button = null
var _btn_tab_gear: Button = null
var _btn_tab_stats: Button = null
var _btn_tab_mastery: Button = null
var _btn_close: Button = null
var _tab_gear_box: Control = null
var _tab_stats_box: Control = null
var _tab_mastery_box: ScrollContainer = null
var _lbl_mastery_summary: Label = null
var _mastery_cards_vb: VBoxContainer = null

var _gear_btns: Dictionary = {} # "slot:id" -> {btn: Button, col: Color}
var _armory_banner_panel: PanelContainer = null
var _lbl_armory_banner: Label = null
var _lbl_vault_title: Label = null
var _vault_prog_bg: ColorRect = null
var _vault_prog_fill: ColorRect = null
var _lbl_vault_milestones: Label = null
var _socket_icons: Dictionary = {} # slot -> {panel, tex}
var _lbl_gear_warn: Label = null
var _status_row: HBoxContainer = null
var _lbl_status_banner: Label = null
var _btn_jump_craft: Button = null
var _jump_craft_cat: int = 0
var _jump_craft_id: String = ""
var _mat_lbls: Dictionary = {} # mat_id -> Label

var _lbl_ro_pts: Label = null
var _ro_val_lbls: Dictionary = {}
var _ro_cost_lbls: Dictionary = {}
var _lbl_ro_summary: Label = null
var _gear_grids: Array[GridContainer] = []
var _mat_grid: GridContainer = null
var _preset_grid: GridContainer = null
var _stats_body: HBoxContainer = null
var _all_scaled_lbls: Array[Array] = [] # [Control, base_fs]
var _safe_insets: Dictionary = {"left": 0.0, "right": 0.0, "top": 0.0, "bottom": 0.0}


static func _sb(bg: Color, bd: Color, bw: int = 2, rad: int = 10, pad_x: int = 10, pad_y: int = 6) -> StyleBoxFlat:
	return RuneTheme.make_plate(bg, bd, bw, mini(rad, 9), pad_x, pad_y, 6 if bw >= 2 else 0)


func _make_btn(txt: String, fs: int, min_sz: Vector2, bg: Color, bd: Color) -> Button:
	var b := Button.new()
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = min_sz
	b.add_theme_font_size_override("font_size", fs)
	b.add_theme_color_override("font_color", Color(0.97, 0.98, 1.0))
	b.add_theme_stylebox_override("normal", _sb(bg, bd, 1, 8, 8, 4))
	b.add_theme_stylebox_override("hover", _sb(bg.lightened(0.14), COL_GOLD, 2, 8, 8, 4))
	b.add_theme_stylebox_override("pressed", _sb(bg.darkened(0.10), Color.WHITE, 2, 8, 8, 4))
	_all_scaled_lbls.append([b, fs])
	return b


func _make_lbl(txt: String, fs: int, col: Color = Color(0.94, 0.96, 0.98)) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	_all_scaled_lbls.append([l, fs])
	return l


func setup(modal_layer: CanvasLayer, combat_ref, on_gear_changed: Callable, on_stats_changed: Callable, on_closed: Callable, on_jump_craft: Callable = Callable()) -> void:
	_combat = combat_ref
	_on_gear_changed = on_gear_changed
	_on_stats_changed = on_stats_changed
	_on_closed = on_closed
	_on_jump_craft = on_jump_craft

	root_ctrl = Control.new()
	root_ctrl.name = "WorldCharacterModalRoot"
	root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_ctrl.mouse_filter = Control.MOUSE_FILTER_STOP
	root_ctrl.visible = false
	modal_layer.add_child(root_ctrl)

	var bg := RuneTheme.make_vignette_backdrop(0.74)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	bg.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton:
			var mb := ev as InputEventMouseButton
			if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
				set_open(false)
	)
	root_ctrl.add_child(bg)

	panel = PanelContainer.new()
	panel.anchor_left = 0.5; panel.anchor_right = 0.5
	panel.anchor_top = 0.5; panel.anchor_bottom = 0.5
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.add_theme_stylebox_override("panel", RuneTheme.make_plate(RuneTheme.COL_OBSIDIAN, RuneTheme.COL_BRASS_HOT, 2, 10, 14, 12, 16))
	root_ctrl.add_child(panel)
	RuneTheme.attach_brass_corners(panel, RuneTheme.COL_BRASS_HOT, 14.0)

	var main_vb := VBoxContainer.new()
	main_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_vb.add_theme_constant_override("separation", 8)
	panel.add_child(main_vb)

	# Header Row
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	main_vb.add_child(hdr)

	_mint_portrait = RuneTheme.make_portrait_medallion("res://assets/ui/portraits/npc_mint.png", 44.0, RuneTheme.COL_EMERALD)
	_mint_portrait.visible = false
	hdr.add_child(_mint_portrait)

	_lbl_header = _make_lbl("◈ ตัวละคร & อุปกรณ์", 17, COL_GOLD)
	_lbl_header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lbl_header.clip_text = true
	_lbl_header.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hdr.add_child(_lbl_header)

	_btn_edit_name_toggle = _make_btn("แก้ชื่อ", 12, Vector2(64, 32), Color(0.11, 0.16, 0.22, 0.94), Color(0.45, 0.62, 0.78))
	_btn_edit_name_toggle.pressed.connect(func() -> void:
		if _name_row != null:
			_name_row.visible = not _name_row.visible
			if _name_row.visible and _name_edit != null:
				_name_edit.grab_focus()
	)
	hdr.add_child(_btn_edit_name_toggle)

	_btn_gender_toggle = _make_btn("ร่าง: ชาย", 12, Vector2(82, 32), Color(0.14, 0.22, 0.34, 0.95), Color(0.46, 0.86, 1.0))
	_btn_gender_toggle.pressed.connect(func() -> void:
		if _combat == null:
			return
		var nxt_g: String = "f" if _combat.hero_gender == "m" else "m"
		_combat.set_hero_gender(nxt_g)
		_show_modal_status("◆ เปลี่ยนรูปร่างนักรบเป็น: %s!" % ("หญิง" if nxt_g == "f" else "ชาย"), Color(0.56, 1.00, 0.84))
		refresh()
		if _on_gear_changed.is_valid():
			_on_gear_changed.call()
	)
	hdr.add_child(_btn_gender_toggle)

	_btn_tab_gear = _make_btn("◆ สวมใส่", 12, Vector2(82, 34), Color(0.14, 0.22, 0.30, 0.96), COL_GOLD)
	_btn_tab_gear.pressed.connect(func() -> void: _switch_tab(0))
	hdr.add_child(_btn_tab_gear)

	_btn_tab_stats = _make_btn("▲ สเตตัส RO", 12, Vector2(96, 34), Color(0.10, 0.16, 0.22, 0.94), Color(0.45, 0.65, 0.82))
	_btn_tab_stats.pressed.connect(func() -> void: _switch_tab(1))
	hdr.add_child(_btn_tab_stats)

	_btn_tab_mastery = _make_btn("★ ความชำนาญ", 12, Vector2(106, 34), Color(0.16, 0.12, 0.24, 0.94), Color(0.86, 0.64, 1.00))
	_btn_tab_mastery.pressed.connect(func() -> void: _switch_tab(2))
	hdr.add_child(_btn_tab_mastery)

	_btn_close = _make_btn("× ปิด", 13, Vector2(64, 34), Color(0.28, 0.10, 0.12, 0.95), Color(0.95, 0.42, 0.42))
	_btn_close.pressed.connect(func() -> void: set_open(false))
	hdr.add_child(_btn_close)

	# Collapsible Inline Character Name Bar (hidden by default to reclaim ~44px so ALL 5 gear slots fit cleanly!)
	_name_row = HBoxContainer.new()
	_name_row.add_theme_constant_override("separation", 8)
	_name_row.visible = false
	main_vb.add_child(_name_row)

	_name_row.add_child(_make_lbl("ชื่อตัวละคร:", 13, Color(0.84, 0.92, 0.98)))
	_name_edit = LineEdit.new()
	_name_edit.max_length = 16
	_name_edit.placeholder_text = "ตั้งชื่อผู้กล้า (ไม่เกิน 16 ตัวอักษร)"
	_name_edit.custom_minimum_size = Vector2(200, 32)
	_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_edit.add_theme_font_size_override("font_size", 14)
	_name_edit.add_theme_color_override("font_color", Color(1.0, 0.98, 0.90))
	_name_edit.add_theme_stylebox_override("normal", _sb(Color(0.08, 0.12, 0.17, 0.96), Color(0.45, 0.62, 0.78, 0.85), 1, 8, 10, 4))
	_name_edit.add_theme_stylebox_override("focus", _sb(Color(0.10, 0.16, 0.22, 0.98), COL_GOLD, 2, 8, 10, 4))
	_name_edit.text_submitted.connect(func(new_t: String) -> void:
		_commit_name(new_t)
		_name_edit.release_focus()
		DisplayServer.virtual_keyboard_hide()
		_name_row.visible = false
	)
	_all_scaled_lbls.append([_name_edit, 14])
	_name_row.add_child(_name_edit)

	_btn_save_name = _make_btn("» บันทึกชื่อ", 13, Vector2(98, 32), Color(0.12, 0.26, 0.20, 0.95), Color(0.42, 0.96, 0.64))
	_btn_save_name.pressed.connect(func() -> void:
		if _name_edit != null:
			_commit_name(_name_edit.text)
			_name_edit.release_focus()
			DisplayServer.virtual_keyboard_hide()
			_name_row.visible = false
	)
	_name_row.add_child(_btn_save_name)

	# Inline Modal Feedback Banner + 1-Click Jump to Blacksmith Craft Button!
	_status_row = HBoxContainer.new()
	_status_row.add_theme_constant_override("separation", 8)
	_status_row.visible = false
	main_vb.add_child(_status_row)
	_lbl_status_banner = _make_lbl("", 13, Color(0.46, 1.0, 0.66))
	_lbl_status_banner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lbl_status_banner.autowrap_mode = TextServer.AUTOWRAP_WORD
	_status_row.add_child(_lbl_status_banner)
	_btn_jump_craft = _make_btn("» ไปหลอมที่ช่างเหล็กทมิฬ", 12, Vector2(168, 30), Color(0.36, 0.20, 0.05, 0.96), COL_GOLD)
	_btn_jump_craft.visible = false
	_btn_jump_craft.pressed.connect(func() -> void:
		if _on_jump_craft.is_valid():
			var c_idx: int = _jump_craft_cat
			var c_id: String = _jump_craft_id
			set_open(false)
			_on_jump_craft.call(c_idx, c_id)
	)
	_status_row.add_child(_btn_jump_craft)

	_build_gear_tab(main_vb)
	_build_stats_tab(main_vb)
	_build_mastery_tab(main_vb)
	_switch_tab(0)


func _build_mastery_tab(parent_vb: VBoxContainer) -> void:
	var sc := ScrollContainer.new()
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	parent_vb.add_child(sc)
	_tab_mastery_box = sc

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 8)
	sc.add_child(vb)

	var sum_p := PanelContainer.new()
	sum_p.add_theme_stylebox_override("panel", _sb(Color(0.09, 0.08, 0.16, 0.96), Color(0.86, 0.62, 1.00, 0.92), 2, 10, 12, 8))
	vb.add_child(sum_p)
	var sum_vb := VBoxContainer.new()
	sum_vb.add_theme_constant_override("separation", 3)
	sum_p.add_child(sum_vb)
	var sum_hdr := _make_lbl("★ ความชำนาญอุปกรณ์แยกสาย (ใช้ชิ้นไหนเก่งชิ้นนั้น · PvE Only)", 14, COL_GOLD)
	sum_vb.add_child(sum_hdr)
	var sum_rule := _make_lbl("M.Lv 1–5 บวกค่าพลังกลางๆ ตามการใช้งานจริง  →  M.Lv 6+ ปลดล็อกเลือกพัฒนาแยกสาย A หรือ B อิสระ!", 12, Color(0.84, 0.90, 0.98))
	sum_rule.autowrap_mode = TextServer.AUTOWRAP_WORD
	sum_vb.add_child(sum_rule)
	_lbl_mastery_summary = _make_lbl("รวมโบนัสความชำนาญที่ใส่: ยังไม่มีโบนัส", 12, Color(0.46, 1.00, 0.78))
	_lbl_mastery_summary.autowrap_mode = TextServer.AUTOWRAP_WORD
	sum_vb.add_child(_lbl_mastery_summary)

	_mastery_cards_vb = VBoxContainer.new()
	_mastery_cards_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mastery_cards_vb.add_theme_constant_override("separation", 8)
	vb.add_child(_mastery_cards_vb)


func _build_gear_tab(parent_vb: VBoxContainer) -> void:
	var sc := ScrollContainer.new()
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	parent_vb.add_child(sc)
	_tab_gear_box = sc

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 8)
	sc.add_child(vb)

	# Armory Unlock / Field Read-Only Status Banner
	_armory_banner_panel = PanelContainer.new()
	_armory_banner_panel.add_theme_stylebox_override("panel", _sb(Color(0.16, 0.11, 0.04, 0.94), Color(0.96, 0.72, 0.24, 0.92), 2, 10, 12, 7))
	vb.add_child(_armory_banner_panel)
	_lbl_armory_banner = _make_lbl("[ล็อกเปลี่ยนของกลางแมพ] คุยกับ เจ๊มิ้น · ผู้ดูแลคลังอาวุธ ในแคมป์เพื่อเปลี่ยนอุปกรณ์", 13, Color(1.0, 0.86, 0.44))
	_lbl_armory_banner.autowrap_mode = TextServer.AUTOWRAP_WORD
	_armory_banner_panel.add_child(_lbl_armory_banner)

	# Compact Prestige Vault Progress + 5 Equipped Socket Icons Strip (replaces bulky 2-line summary!)
	var vault_p := PanelContainer.new()
	vault_p.add_theme_stylebox_override("panel", _sb(COL_CARD, Color(0.44, 0.62, 0.78, 0.85), 1, 9, 10, 6))
	vb.add_child(vault_p)
	var vault_vb := VBoxContainer.new()
	vault_vb.add_theme_constant_override("separation", 4)
	vault_p.add_child(vault_vb)
	var vault_hb := HBoxContainer.new()
	vault_hb.add_theme_constant_override("separation", 10)
	vault_vb.add_child(vault_hb)

	var v_left := VBoxContainer.new()
	v_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v_left.add_theme_constant_override("separation", 3)
	vault_hb.add_child(v_left)
	_lbl_vault_title = _make_lbl("★ คลังหุ่นเหล็กไหล 5/24 · นักผจญภัยฝึกหัด", 13, COL_GOLD)
	v_left.add_child(_lbl_vault_title)
	_vault_prog_bg = ColorRect.new()
	_vault_prog_bg.custom_minimum_size = Vector2(180, 7)
	_vault_prog_bg.color = Color(0.06, 0.09, 0.14, 0.96)
	v_left.add_child(_vault_prog_bg)
	_vault_prog_fill = ColorRect.new()
	_vault_prog_fill.position = Vector2.ZERO; _vault_prog_fill.size = Vector2(40, 7)
	_vault_prog_fill.color = COL_GOLD
	_vault_prog_bg.add_child(_vault_prog_fill)
	_lbl_vault_milestones = _make_lbl("", 11, Color(0.76, 0.88, 0.94))
	_lbl_vault_milestones.autowrap_mode = TextServer.AUTOWRAP_WORD
	v_left.add_child(_lbl_vault_milestones)

	var sock_hb := HBoxContainer.new()
	sock_hb.add_theme_constant_override("separation", 5)
	vault_hb.add_child(sock_hb)
	_socket_icons.clear()
	for sl_s in ["weapon", "head", "chest", "boots", "pet"]:
		var sp := PanelContainer.new()
		sp.custom_minimum_size = Vector2(36, 36)
		sp.add_theme_stylebox_override("panel", _sb(Color(0.08, 0.12, 0.18, 0.96), COL_GOLD, 2, 7, 3, 3))
		var stx := TextureRect.new()
		stx.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		stx.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		sp.add_child(stx)
		sock_hb.add_child(sp)
		_socket_icons[sl_s] = {"panel": sp, "tex": stx}

	_lbl_gear_warn = _make_lbl("", 12, Color(1.0, 0.76, 0.34))
	_lbl_gear_warn.autowrap_mode = TextServer.AUTOWRAP_WORD
	_lbl_gear_warn.visible = false
	vault_vb.add_child(_lbl_gear_warn)

	# 5 Mix-and-Match Gear Slot Rows
	for sd in SLOT_DEFS:
		var sl: String = str(sd["slot"])
		var row_p := PanelContainer.new()
		row_p.add_theme_stylebox_override("panel", _sb(Color(0.08, 0.11, 0.16, 0.92), Color(0.26, 0.36, 0.48, 0.72), 1, 10, 10, 7))
		vb.add_child(row_p)

		var rvb := VBoxContainer.new()
		rvb.add_theme_constant_override("separation", 5)
		row_p.add_child(rvb)

		var raw_title: String = "◆ " + str(sd["title"])
		var sl_lbl := _make_lbl(QuestReg.adapt_text_for_platform(raw_title, _is_mobile), 13, Color(0.84, 0.92, 0.98))
		_slot_title_lbls.append({"lbl": sl_lbl, "raw": raw_title})
		rvb.add_child(sl_lbl)

		var grid := GridContainer.new()
		grid.columns = 5
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_theme_constant_override("h_separation", 6)
		grid.add_theme_constant_override("v_separation", 6)
		rvb.add_child(grid)
		_gear_grids.append(grid)

		for iid_v in (sd["ids"] as Array):
			var iid: String = str(iid_v)
			var idef: Dictionary = EquipReg.get_item_def(sl, iid)
			var icol: Color = idef.get("color", Color(0.45, 0.72, 0.95)) as Color
			var b := _make_btn(str(SHORT_NAMES.get(iid, iid)), 13, Vector2(0, 38), icol.darkened(0.68), icol.darkened(0.12))
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.clip_text = true
			b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			var ic_key: String = str(ITEM_ICONS.get(iid, "na_cutlass"))
			b.icon = SkillIcons.get_skill_icon(ic_key)
			b.expand_icon = true
			b.tooltip_text = "%s\n%s" % [str(idef.get("name_th", iid)), str(idef.get("desc_th", ""))]
			var cap_sl: String = sl
			var cap_id: String = iid
			var cap_b: Button = b
			b.pressed.connect(func() -> void:
				if _combat != null:
					var res: Dictionary = _combat.equip_custom_slot(cap_sl, cap_id)
					if bool(res.get("ok", false)):
						if bool(res.get("changed", false)):
							var muted_now: bool = (_combat.combat_audio != null and _combat.combat_audio.muted)
							JuiceFX.play_item_sfx(root_ctrl, cap_id, cap_sl, muted_now)
							JuiceFX.spring_tap(cap_b)
							_show_modal_status("★ เปลี่ยนสวมใส่ [%s] เรียบร้อย!" % str(SHORT_NAMES.get(cap_id, cap_id)), Color(0.46, 1.0, 0.66))
							refresh()
							if _on_gear_changed.is_valid():
								_on_gear_changed.call()
					elif str(res.get("reason", "")) == "locked_gear":
						var c_chk: Dictionary = _combat.can_craft_gear(cap_sl, cap_id)
						var c_msg: String = "★ วัตถุดิบครบพร้อมหลอมแล้ว! กดปุ่มขวาไปตีหลอมได้เลย" if bool(c_chk.get("ok", false)) else ("ยังไม่ปลดล็อก — " + str(c_chk.get("msg", "ไปหลอมที่ช่างเหล็กทมิฬ")))
						_show_locked_craft_hint(cap_sl, cap_id, c_msg, bool(c_chk.get("ok", false)))
					else:
						_show_modal_status(str(res.get("msg", "[!] ยังไม่สามารถเปลี่ยนอุปกรณ์ได้ตอนนี้")), Color(1.0, 0.68, 0.34))
			)
			grid.add_child(b)
			_gear_btns["%s:%s" % [sl, iid]] = {"btn": b, "col": icol, "def": idef}

	# Material Bag Section (6 Farmed Zone Materials)
	var mat_p := PanelContainer.new()
	mat_p.add_theme_stylebox_override("panel", _sb(Color(0.07, 0.11, 0.14, 0.94), Color(0.32, 0.76, 0.68, 0.80), 1, 10, 12, 8))
	vb.add_child(mat_p)
	var mvb := VBoxContainer.new()
	mvb.add_theme_constant_override("separation", 6)
	mat_p.add_child(mvb)
	var mat_hdr := _make_lbl("◆ กระเป๋าวัตถุดิบฟาร์ม (ดรอปจากมอน/บอสแต่ละโซน · ใช้หินหลอมลดค่าตีบวก -25%)", 13, Color(0.56, 0.96, 0.84))
	mat_hdr.autowrap_mode = TextServer.AUTOWRAP_WORD
	mvb.add_child(mat_hdr)

	var mgrid := GridContainer.new()
	mgrid.columns = 3
	mgrid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mgrid.add_theme_constant_override("h_separation", 8)
	mgrid.add_theme_constant_override("v_separation", 6)
	mvb.add_child(mgrid)
	_mat_grid = mgrid

	for mk in ["emerald_wood", "steam_crystal", "gold_scale", "moon_talisman", "weapon_stone", "armor_stone"]:
		var md: Dictionary = EquipReg.MATS[mk]
		var mc: Color = md["col"] as Color
		var mp := PanelContainer.new()
		mp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mp.add_theme_stylebox_override("panel", _sb(Color(0.05, 0.08, 0.11, 0.92), mc.darkened(0.25), 1, 8, 8, 5))
		mgrid.add_child(mp)
		var ml := _make_lbl("%s: 0" % str(md["name_th"]), 13, mc.lightened(0.22))
		ml.clip_text = true
		ml.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		mp.add_child(ml)
		_mat_lbls[mk] = ml


func _build_stats_tab(parent_vb: VBoxContainer) -> void:
	var sc := ScrollContainer.new()
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	sc.visible = false
	parent_vb.add_child(sc)
	_tab_stats_box = sc

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 8)
	sc.add_child(vb)

	# Top Points & Presets Row
	var top_r := HBoxContainer.new()
	top_r.add_theme_constant_override("separation", 8)
	vb.add_child(top_r)

	_lbl_ro_pts = _make_lbl("แต้มคงเหลือ: 0 / 12", 16, Color(0.42, 1.0, 0.58))
	_lbl_ro_pts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_r.add_child(_lbl_ro_pts)

	var b_rst := _make_btn("« รีเซ็ตฟรี", 13, Vector2(96, 36), Color(0.28, 0.12, 0.14, 0.95), Color(1.0, 0.54, 0.44))
	b_rst.pressed.connect(func() -> void:
		if _combat != null and _combat.sim != null and _combat.sim.ro_stats != null:
			var chk: Dictionary = _combat.can_modify_ro_stats()
			if not bool(chk.get("ok", false)):
				_show_modal_status(str(chk.get("msg", "[!] ปรับสเตตัสไม่ได้ตอนนี้")), Color(1.0, 0.68, 0.34))
				return
			var before_st: Dictionary = _combat.sim.ro_stats.stats.duplicate()
			_combat.sim.ro_stats.reset_all()
			if _combat.sim.ro_stats.stats != before_st:
				_apply_stats_and_refresh()
			else:
				_show_modal_status("◆ สเตตัสอยู่ที่ค่าเริ่มต้นทั้งหมดแล้ว", Color(0.76, 0.86, 0.94))
	)
	top_r.add_child(b_rst)

	var pre_grid := GridContainer.new()
	pre_grid.columns = 5
	pre_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pre_grid.add_theme_constant_override("h_separation", 6)
	pre_grid.add_theme_constant_override("v_separation", 5)
	vb.add_child(pre_grid)
	_preset_grid = pre_grid

	for pr in PRESET_CLEAN:
		var pid: String = str(pr["id"])
		var pcol: Color = pr["col"] as Color
		var bp := _make_btn("» " + str(pr["lbl"]), 13, Vector2(0, 34), pcol.darkened(0.65), pcol)
		bp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bp.clip_text = true
		bp.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		bp.pressed.connect(func() -> void:
			if _combat != null and _combat.sim != null and _combat.sim.ro_stats != null:
				var chk: Dictionary = _combat.can_modify_ro_stats()
				if not bool(chk.get("ok", false)):
					_show_modal_status(str(chk.get("msg", "[!] ปรับสเตตัสไม่ได้ตอนนี้")), Color(1.0, 0.68, 0.34))
					return
				var before_st2: Dictionary = _combat.sim.ro_stats.stats.duplicate()
				_combat.sim.ro_stats.apply_preset(pid)
				if _combat.sim.ro_stats.stats != before_st2:
					_apply_stats_and_refresh()
				else:
					_show_modal_status("◆ ยังไม่มีแต้มสเตตัสเพิ่มสำหรับสายนี้", Color(0.76, 0.86, 0.94))
		)
		pre_grid.add_child(bp)

	# 2-Column Body: Left 6 RO Stat Rows | Right Live Combat Readout
	var body := HBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 10)
	vb.add_child(body)
	_stats_body = body

	var left_v := VBoxContainer.new()
	left_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_v.size_flags_stretch_ratio = 1.40
	left_v.add_theme_constant_override("separation", 6)
	body.add_child(left_v)

	for sk in StatData.STAT_KEYS:
		var meta: Dictionary = StatData.STAT_META[sk]
		var col: Color = meta["col"] as Color
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _sb(COL_CARD, col.darkened(0.22), 1, 8, 8, 5))
		left_v.add_child(card)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		card.add_child(row)

		var tag_vb := VBoxContainer.new()
		tag_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tag_vb.add_theme_constant_override("separation", 1)
		row.add_child(tag_vb)
		var title_s := _make_lbl("%s · %s" % [sk, str(meta["name_th"])], 14, col.lightened(0.15))
		title_s.clip_text = true
		tag_vb.add_child(title_s)
		var sub_l := _make_lbl(str(meta["short_th"]), 12, Color(0.76, 0.84, 0.92))
		sub_l.clip_text = true
		tag_vb.add_child(sub_l)

		var vl := _make_lbl(" 1", 18, Color.WHITE)
		vl.custom_minimum_size = Vector2(36, 0)
		vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(vl)
		_ro_val_lbls[sk] = vl

		var cl := _make_lbl("ใช้ 1", 12, Color(0.72, 0.80, 0.88))
		cl.custom_minimum_size = Vector2(44, 0)
		cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(cl)
		_ro_cost_lbls[sk] = cl

		var cap_sk: String = sk
		var bm := _make_btn("-", 15, Vector2(34, 34), Color(0.24, 0.14, 0.16, 0.95), Color(0.84, 0.42, 0.42))
		bm.pressed.connect(func() -> void:
			if _combat != null and _combat.sim != null and _combat.sim.ro_stats != null:
				var chk: Dictionary = _combat.can_modify_ro_stats()
				if not bool(chk.get("ok", false)):
					_show_modal_status(str(chk.get("msg", "[!] ปรับสเตตัสไม่ได้ตอนนี้")), Color(1.0, 0.68, 0.34))
					return
				if _combat.sim.ro_stats.sub_stat(cap_sk, 1) > 0:
					_apply_stats_and_refresh()
		)
		row.add_child(bm)

		var bp1 := _make_btn("+1", 14, Vector2(40, 34), col.darkened(0.58), col)
		bp1.pressed.connect(func() -> void:
			if _combat != null and _combat.sim != null and _combat.sim.ro_stats != null:
				var chk: Dictionary = _combat.can_modify_ro_stats()
				if not bool(chk.get("ok", false)):
					_show_modal_status(str(chk.get("msg", "[!] ปรับสเตตัสไม่ได้ตอนนี้")), Color(1.0, 0.68, 0.34))
					return
				if _combat.sim.ro_stats.add_stat(cap_sk, 1) > 0:
					_apply_stats_and_refresh()
		)
		row.add_child(bp1)

		var bp5 := _make_btn("+5", 14, Vector2(40, 34), col.darkened(0.48), col.lightened(0.18))
		bp5.pressed.connect(func() -> void:
			if _combat != null and _combat.sim != null and _combat.sim.ro_stats != null:
				var chk: Dictionary = _combat.can_modify_ro_stats()
				if not bool(chk.get("ok", false)):
					_show_modal_status(str(chk.get("msg", "[!] ปรับสเตตัสไม่ได้ตอนนี้")), Color(1.0, 0.68, 0.34))
					return
				if _combat.sim.ro_stats.add_stat(cap_sk, 5) > 0:
					_apply_stats_and_refresh()
		)
		row.add_child(bp5)

	var right_p := PanelContainer.new()
	right_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_p.size_flags_stretch_ratio = 0.95
	right_p.add_theme_stylebox_override("panel", _sb(Color(0.07, 0.10, 0.15, 0.95), Color(0.38, 0.62, 0.80, 0.85), 1, 10, 12, 10))
	body.add_child(right_p)

	_lbl_ro_summary = _make_lbl("", 13, Color(0.92, 0.96, 1.0))
	_lbl_ro_summary.autowrap_mode = TextServer.AUTOWRAP_WORD
	right_p.add_child(_lbl_ro_summary)


func _show_modal_status(msg: String, col: Color = Color(0.46, 1.0, 0.66)) -> void:
	if _lbl_status_banner == null or _status_row == null:
		return
	_lbl_status_banner.text = msg
	_lbl_status_banner.add_theme_color_override("font_color", col)
	if _btn_jump_craft != null:
		_btn_jump_craft.visible = false
	_status_row.visible = not msg.is_empty()


func _show_locked_craft_hint(slot: String, item_id: String, msg: String, ready_to_craft: bool) -> void:
	if _lbl_status_banner == null or _status_row == null:
		return
	var sl_order: Array[String] = ["weapon", "head", "chest", "boots", "pet"]
	_jump_craft_cat = maxi(0, sl_order.find(slot))
	_jump_craft_id = item_id
	_lbl_status_banner.text = msg
	_lbl_status_banner.add_theme_color_override("font_color", COL_GOLD if ready_to_craft else Color(1.0, 0.72, 0.42))
	if _btn_jump_craft != null:
		_btn_jump_craft.visible = _armory_mode and _on_jump_craft.is_valid()
		_btn_jump_craft.text = "» ไปหลอมทันที!" if ready_to_craft else "» ดูสูตรที่ช่างเหล็ก"
	_status_row.visible = true


func _apply_stats_and_refresh() -> void:
	if _combat != null:
		var res: Dictionary = _combat.apply_ro_stats_live()
		if not bool(res.get("ok", false)):
			_show_modal_status(str(res.get("msg", "[!] ปรับสเตตัสไม่ได้ตอนนี้")), Color(1.0, 0.68, 0.34))
			refresh()
			return
	_show_modal_status("◆ อัปเดตสเตตัส RO แล้ว!", Color(0.46, 1.0, 0.66))
	refresh()
	if _on_stats_changed.is_valid():
		_on_stats_changed.call()


func _switch_tab(idx: int) -> void:
	_active_tab = idx
	if _tab_gear_box != null:
		_tab_gear_box.visible = (idx == 0)
	if _tab_stats_box != null:
		_tab_stats_box.visible = (idx == 1)
	if _tab_mastery_box != null:
		_tab_mastery_box.visible = (idx == 2)
	if _btn_tab_gear != null:
		var act0: bool = (idx == 0)
		_btn_tab_gear.add_theme_stylebox_override("normal", _sb(Color(0.16, 0.26, 0.36, 0.98) if act0 else Color(0.09, 0.13, 0.18, 0.92), COL_GOLD if act0 else Color(0.36, 0.48, 0.60), 2 if act0 else 1, 8, 8, 4))
	if _btn_tab_stats != null:
		var act1: bool = (idx == 1)
		_btn_tab_stats.add_theme_stylebox_override("normal", _sb(Color(0.14, 0.28, 0.24, 0.98) if act1 else Color(0.09, 0.13, 0.18, 0.92), Color(0.42, 1.0, 0.62) if act1 else Color(0.36, 0.48, 0.60), 2 if act1 else 1, 8, 8, 4))
	if _btn_tab_mastery != null:
		var act2: bool = (idx == 2)
		_btn_tab_mastery.add_theme_stylebox_override("normal", _sb(Color(0.24, 0.14, 0.34, 0.98) if act2 else Color(0.09, 0.13, 0.18, 0.92), Color(0.92, 0.68, 1.00) if act2 else Color(0.36, 0.48, 0.60), 2 if act2 else 1, 8, 8, 4))
	refresh()


func set_open(open: bool, tab_idx: int = -1, armory_mode: bool = false) -> void:
	if root_ctrl == null:
		return
	_armory_mode = open and armory_mode
	if _combat != null:
		_combat.armory_npc_unlocked = _armory_mode
	root_ctrl.visible = open
	if open:
		if _name_row != null:
			_name_row.visible = false
		_show_modal_status("")
		if tab_idx >= 0:
			_switch_tab(tab_idx)
		else:
			refresh()
		sync_layout(_is_mobile, _font_scale, _safe_insets)
		JuiceFX.pop_open_modal(panel, 0.20)
	else:
		if _name_edit != null:
			if _combat != null:
				var pending_nm: String = _name_edit.text.strip_edges()
				if not pending_nm.is_empty() and pending_nm != _combat.hero_name:
					_combat.set_hero_name(pending_nm)
					if _on_stats_changed.is_valid():
						_on_stats_changed.call()
			_name_edit.release_focus()
		if _on_closed.is_valid():
			_on_closed.call()


func _commit_name(raw_t: String) -> void:
	if _combat == null:
		return
	var clean_n: String = _combat.set_hero_name(raw_t)
	if _name_edit != null:
		_name_edit.text = clean_n
		_name_edit.release_focus()
	_show_modal_status("◆ บันทึกชื่อตัวละคร: %s" % clean_n, Color(0.46, 1.0, 0.66))
	if _combat.has_method("show_toast"):
		_combat.show_toast("◆ บันทึกชื่อตัวละคร: %s" % clean_n, Color(0.46, 1.0, 0.66), 2.2)
	refresh()
	if _on_stats_changed.is_valid():
		_on_stats_changed.call()


func is_typing_text() -> bool:
	return _name_edit != null and _name_edit.has_focus()


func is_open() -> bool:
	return root_ctrl != null and root_ctrl.visible


func sync_layout(is_mobile: bool, font_scale: float, safe_ins: Dictionary = {}) -> void:
	_is_mobile = is_mobile
	_font_scale = clampf(font_scale, 1.0, 1.30)
	if not safe_ins.is_empty():
		_safe_insets = safe_ins.duplicate()
	for pair in _all_scaled_lbls:
		var ctrl: Control = pair[0] as Control
		var bfs: int = int(pair[1])
		if ctrl != null and is_instance_valid(ctrl):
			var eff_fs: int = int(round(float(bfs) * (_font_scale * (0.94 if is_mobile else 1.0))))
			ctrl.add_theme_font_size_override("font_size", eff_fs)
	for st_row in _slot_title_lbls:
		var sl_l: Label = st_row.get("lbl") as Label
		if sl_l != null and is_instance_valid(sl_l):
			sl_l.text = QuestReg.adapt_text_for_platform(str(st_row.get("raw", "")), is_mobile)
	if panel != null and root_ctrl != null and root_ctrl.get_viewport() != null:
		var vp: Vector2 = root_ctrl.get_viewport().get_visible_rect().size
		var sl: float = float(_safe_insets.get("left", 0.0))
		var sr: float = float(_safe_insets.get("right", 0.0))
		var st: float = float(_safe_insets.get("top", 0.0))
		var sb: float = float(_safe_insets.get("bottom", 0.0))
		var pad_x: float = (20.0 if is_mobile else 64.0) + sl + sr
		var pad_y: float = (18.0 if is_mobile else 56.0) + st + sb
		var pw: float = maxf(320.0, minf(vp.x - pad_x, 860.0))
		var ph: float = maxf(240.0, minf(vp.y - pad_y, 590.0))
		# Compact grid columns on phones (including 1280x720 canvas_items+expand where pw==860) so gear buttons NEVER squeeze into truncated stubs!
		var aspect_m: float = vp.x / maxf(1.0, vp.y)
		var compact_w: bool = (pw < 690.0) or (is_mobile and aspect_m > 1.55)
		for gg in _gear_grids:
			if gg != null and is_instance_valid(gg):
				gg.columns = 3 if compact_w else 5
		if _mat_grid != null and is_instance_valid(_mat_grid):
			_mat_grid.columns = 2 if compact_w else 3
		if _preset_grid != null and is_instance_valid(_preset_grid):
			_preset_grid.columns = 3 if compact_w else 5
		if _tab_gear_box != null:
			_tab_gear_box.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
		if _tab_stats_box != null:
			_tab_stats_box.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
		if _tab_mastery_box != null:
			_tab_mastery_box.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
		var shift_x: float = (sl - sr) * 0.5
		var shift_y: float = (st - sb) * 0.5
		panel.offset_left = -pw * 0.5 + shift_x; panel.offset_right = pw * 0.5 + shift_x
		panel.offset_top = -ph * 0.5 + shift_y; panel.offset_bottom = ph * 0.5 + shift_y
		panel.custom_minimum_size = Vector2(pw, ph)
		panel.size = Vector2(pw, ph)


func refresh() -> void:
	if _combat == null or _combat.sim == null:
		return
	var sim = _combat.sim
	var eq: Dictionary = _combat.equipped_gear
	var ro = sim.ro_stats
	var free_p: int = (0 if _combat.pvp_mode > 0 else ro.get_free_points()) if ro != null else 0
	var tot_p: int = ro.get_total_points_for_level() if ro != null else 12

	var unlocked_armory: bool = _armory_mode and bool(_combat.armory_npc_unlocked)
	if _mint_portrait != null:
		_mint_portrait.visible = unlocked_armory
		if unlocked_armory:
			var mtr: TextureRect = _mint_portrait.get_node_or_null("PortraitTex") as TextureRect
			if mtr != null and mtr.texture == null:
				mtr.texture = RuneTheme.load_ui_texture("res://assets/ui/portraits/npc_mint.png")
	var u_sum: Dictionary = _combat.get_unlocked_gear_summary()
	if _lbl_header != null:
		var hdr_pre: String = "✦ คลังอาวุธแคมป์ · " if unlocked_armory else "◆ "
		_lbl_header.text = "%s%s (Lv.%d · %d G · คลัง %d/%d)" % [hdr_pre, _combat.hero_name, _combat.hero_lv, _combat.hero_gold, int(u_sum["unlocked"]), int(u_sum["total"])]
	if _btn_gender_toggle != null:
		var is_f: bool = (_combat.hero_gender == "f")
		_btn_gender_toggle.text = "ร่าง: หญิง" if is_f else "ร่าง: ชาย"
		_btn_gender_toggle.add_theme_stylebox_override("normal", _sb(Color(0.36, 0.14, 0.28, 0.95) if is_f else Color(0.12, 0.24, 0.36, 0.95), Color(1.00, 0.58, 0.84) if is_f else Color(0.44, 0.86, 1.00), 2, 8, 8, 4))
	if _armory_banner_panel != null and _lbl_armory_banner != null:
		if unlocked_armory:
			_armory_banner_panel.add_theme_stylebox_override("panel", _sb(Color(0.06, 0.20, 0.16, 0.96), Color(0.32, 0.96, 0.74, 0.95), 2, 9, 10, 5))
			_lbl_armory_banner.text = "เจ๊มิ้น: “ชิ้นที่สีสว่าง%sสวมใส่ได้ตลอดเลย! ส่วนชิ้นสีหม่น%sดูสูตรหรือไปหลอมที่ช่างเหล็กทมิฬนะ!”" % ["แตะ" if _is_mobile else "กด", "แตะ" if _is_mobile else "คลิก"]
			_lbl_armory_banner.add_theme_color_override("font_color", Color(0.76, 1.00, 0.92))
		else:
			_armory_banner_panel.add_theme_stylebox_override("panel", _sb(Color(0.18, 0.12, 0.04, 0.95), Color(0.96, 0.72, 0.24, 0.92), 2, 9, 10, 5))
			_lbl_armory_banner.text = "[โหมดดูข้อมูล] คุยกับ เจ๊มิ้น ในแคมป์เพื่อเปลี่ยนอุปกรณ์ (อัปสเตตัส RO / เปลี่ยนชื่อได้ปกติ)"
			_lbl_armory_banner.add_theme_color_override("font_color", Color(1.00, 0.86, 0.44))
	if _name_edit != null and not _name_edit.has_focus():
		_name_edit.text = _combat.hero_name
	if _btn_tab_stats != null:
		_btn_tab_stats.text = ("▲ สเตตัส RO (+%d)" % free_p) if free_p > 0 else "▲ สเตตัส RO"
		if free_p > 0 and _active_tab != 1:
			_btn_tab_stats.add_theme_stylebox_override("normal", _sb(Color(0.10, 0.24, 0.18, 0.96), Color(0.42, 1.0, 0.64), 2, 8, 8, 4))
	var m_tot_r: Dictionary = _combat.get_active_mastery_totals()
	var pend_br: int = int(m_tot_r.get("pending_branches", 0))
	if _btn_tab_mastery != null:
		_btn_tab_mastery.text = ("★ ความชำนาญ (!%d)" % pend_br) if pend_br > 0 else "★ ความชำนาญ"
		if pend_br > 0 and _active_tab != 2:
			_btn_tab_mastery.add_theme_stylebox_override("normal", _sb(Color(0.32, 0.20, 0.06, 0.98), COL_GOLD, 2, 8, 8, 4))
	_refresh_mastery_tab(eq, m_tot_r)

	# Refresh Prestige Vault Progress Bar & 5 Equipped Socket Icons!
	var unl_c: int = int(u_sum["unlocked"])
	var tot_c: int = maxi(1, int(u_sum["total"]))
	var rank_th: String = "จ้าวคลังเหล็กไหล" if unl_c >= 24 else ("ปรมาจารย์คลังเหล็ก" if unl_c >= 18 else ("นักสะสมรูน" if unl_c >= 10 else "นักผจญภัยฝึกหัด"))
	if _lbl_vault_title != null:
		_lbl_vault_title.text = "★ คลังหุ่นเหล็กไหล %d / %d ชิ้น · ยศ: %s" % [unl_c, tot_c, rank_th]
	if _vault_prog_fill != null and _vault_prog_bg != null:
		var bw_v: float = maxf(160.0, _vault_prog_bg.size.x)
		_vault_prog_fill.size.x = bw_v * clampf(float(unl_c) / float(tot_c), 0.0, 1.0)
	if _lbl_vault_milestones != null:
		var m10: String = "✓ 10/24 วิ่งไว+5%" if unl_c >= 10 else "○ 10/24 วิ่งไว+5%"
		var m16: String = "✓ 16/24 หุ่นนาน+15%" if unl_c >= 16 else "○ 16/24 หุ่นนาน+15%"
		var m24: String = "✓ 24/24 ดาเมจ+8%&ออร่าทอง" if unl_c >= 24 else "○ 24/24 ดาเมจ+8%&ออร่าทอง"
		_lbl_vault_milestones.text = "โบนัสคลัง (PvE):  %s   ·   %s   ·   %s" % [m10, m16, m24]
		_lbl_vault_milestones.add_theme_color_override("font_color", Color(0.46, 1.00, 0.72) if unl_c >= 10 else Color(0.74, 0.84, 0.92))
	for sl_s in _socket_icons.keys():
		var eq_id: String = str(eq.get(sl_s, ""))
		var sdef: Dictionary = EquipReg.get_item_def(sl_s, eq_id)
		var scol: Color = sdef.get("color", COL_GOLD) as Color
		var s_ent: Dictionary = _socket_icons[sl_s] as Dictionary
		var sp: PanelContainer = s_ent["panel"] as PanelContainer
		var stx: TextureRect = s_ent["tex"] as TextureRect
		if stx != null:
			stx.texture = SkillIcons.get_skill_icon(str(ITEM_ICONS.get(eq_id, "na_cutlass")))
		if sp != null:
			sp.add_theme_stylebox_override("panel", _sb(scol.darkened(0.62), scol.lightened(0.18), 2, 7, 3, 3))
			sp.tooltip_text = str(sdef.get("name_th", eq_id))

	# Refresh Gear Tiles (ZERO "[ล็อก]" text truncation! Clean aspirational slots + amber rim if craftable now!)
	for k in _gear_btns.keys():
		var parts: PackedStringArray = str(k).split(":")
		var sl: String = parts[0]
		var iid: String = parts[1]
		var info: Dictionary = _gear_btns[k]
		var b: Button = info["btn"] as Button
		var col: Color = info["col"] as Color
		var is_eq: bool = (str(eq.get(sl, "")) == iid)
		var is_unl: bool = _combat.is_gear_unlocked(sl, iid)
		var base_nm: String = str(SHORT_NAMES.get(iid, iid))
		if is_unl:
			b.text = ("★ " + base_nm) if is_eq else base_nm
			b.add_theme_stylebox_override(
				"normal",
				_sb(col.darkened(0.30) if is_eq else col.darkened(0.68), COL_GOLD if is_eq else col.darkened(0.10), 3 if is_eq else 1, 8, 6, 4)
			)
			b.modulate = Color.WHITE if (unlocked_armory or is_eq) else Color(0.72, 0.76, 0.82, 0.86)
		else:
			var craft_rdy: bool = bool(_combat.can_craft_gear(sl, iid).get("ok", false))
			b.text = ("+ " + base_nm) if craft_rdy else base_nm
			b.add_theme_stylebox_override(
				"normal",
				_sb(Color(0.12, 0.10, 0.06, 0.90) if craft_rdy else Color(0.06, 0.08, 0.11, 0.88), Color(0.96, 0.74, 0.28, 0.88) if craft_rdy else Color(0.24, 0.28, 0.34, 0.72), 2 if craft_rdy else 1, 8, 6, 4)
			)
			b.modulate = Color(0.84, 0.80, 0.68, 0.90) if craft_rdy else Color(0.44, 0.48, 0.54, 0.74)

	var w_def: Dictionary = EquipReg.get_item_def("weapon", str(eq.get("weapon", "steam_rifle")))
	if _lbl_gear_warn != null:
		var is_ranged_heavy: bool = bool(w_def.get("is_ranged", false)) and str(eq.get("chest", "")) in ["bastion_cuirass", "brass_plate"]
		_lbl_gear_warn.visible = is_ranged_heavy
		if is_ranged_heavy:
			_lbl_gear_warn.text = "[!] กฎสมดุลสายตีไกลสวมเกราะหนัก: ลดดาเมจอาวุธ -20% และความเร็ววิ่ง -8%"

	# Refresh Material Bag Counts
	for mk in _mat_lbls.keys():
		var ml: Label = _mat_lbls[mk] as Label
		var md: Dictionary = EquipReg.MATS[mk]
		var cnt: int = int(_combat.materials.get(mk, 0))
		ml.text = "• %s: %d" % [str(md["name_th"]), cnt]

	# Refresh RO 6-Stats Tab
	if ro != null:
		if _lbl_ro_pts != null:
			if _combat.pvp_mode > 0:
				_lbl_ro_pts.text = "โหมด PvP เท่าเทียม: สเตตัส 1 ทั้งหมด · ไอเทม +0 (ปรับได้ในโหมดผจญภัย)"
				_lbl_ro_pts.add_theme_color_override("font_color", Color(1.0, 0.78, 0.36))
			else:
				_lbl_ro_pts.text = "แต้มสเตตัสคงเหลือ: %d / %d (ตามเลเวล %d)" % [free_p, tot_p, ro.hero_level]
				_lbl_ro_pts.add_theme_color_override("font_color", Color(0.42, 1.0, 0.58) if free_p > 0 else Color(0.74, 0.82, 0.90))
		for sk in StatData.STAT_KEYS:
			var val: int = 1 if _combat.pvp_mode > 0 else int(ro.stats.get(sk, 1))
			if _ro_val_lbls.has(sk):
				(_ro_val_lbls[sk] as Label).text = "%2d" % val
			if _ro_cost_lbls.has(sk):
				(_ro_cost_lbls[sk] as Label).text = "PvP=1" if _combat.pvp_mode > 0 else ("MAX" if val >= StatData.MAX_STAT else "ใช้ %d" % StatData.step_cost(val))
		if _lbl_ro_summary != null:
			var rb: Dictionary = sim.get_hero_ro_bonuses()
			var h: Dictionary = sim.hero
			var atk_cd: float = float(h.get("atk_cd_base", 0.87))
			var chg_m: float = sim.get_unit_charge_speed_mult(h)
			var chg_s: float = 1.30 / maxf(0.5, chg_m)
			var crit_pct: float = sim.get_unit_crit_chance(h) * 100.0
			var base_crit: float = 1.40 if _combat.pvp_mode > 0 else 1.65
			var pet_d_ro: Dictionary = sim.get_unit_gear_defs(h).get("pet_def", {}) as Dictionary
			var pet_cdmg_ro: float = float(pet_d_ro.get("bonus_crit_dmg_pvp", 0.0)) if _combat.pvp_mode > 0 else float(pet_d_ro.get("bonus_crit_dmg_pve", 0.0))
			var ov_cdmg_ro: float = 0.0 if _combat.pvp_mode > 0 else sim.get_unit_crit_overflow_dmg(h)
			var crit_m: float = (base_crit + ov_cdmg_ro) * (1.0 + float(rb["crit_dmg_add"])) * (1.0 + pet_cdmg_ro)
			var head_id_ro: String = str(sim.craft_sim.equipped["head"].get("item_id", ""))
			var pet_id_ro: String = str(sim.craft_sim.equipped["pet"].get("item_id", ""))
			var gear_cdr_ro: float = (0.10 if head_id_ro == "steam_goggles" else 0.0) + (0.05 if pet_id_ro == "clockwork_parrot" else 0.0)
			var tot_cdr_ro: float = minf(45.0, (float(rb["skill_cdr_add"]) + gear_cdr_ro + (0.0 if _combat.pvp_mode > 0 else float(h.get("mastery_cdr_add", 0.0)))) * 100.0)
			_lbl_ro_summary.text = (
				"◆ ค่าพลังต่อสู้จริง (อัปเดตสด)\n" +
				"» พลังโจมตี (ATK): %d\n" % int(round(float(h.get("dmg", 80.0)))) +
				"» ความเร็วตี (ASPD): %.2f วิ/ที (+%.0f%%)\n" % [atk_cd, (float(h.get("aspd_mult", rb["aspd_mult"])) - 1.0) * 100.0] +
				"» ชาร์จขั้น 2 เต็ม: %.2f วิ (+%.0f%%)\n" % [chg_s, (chg_m - 1.0) * 100.0] +
				"» เลือดสูงสุด (HP): %d (+%.0f%%)\n" % [int(h.get("max_hp", 520)), (float(rb["hp_mult"]) - 1.0) * 100.0] +
				"» เกราะ (Armor): %.1f · กันสตั๊น -%.0f%%\n" % [float(h.get("armor", 0.0)), float(rb["cc_resist"]) * 100.0] +
				"» คริ / แรงคริ: %.0f%% / %.2fx\n" % [crit_pct, crit_m] +
				"» ลด CD สกิล: -%.0f%% · ลด CD พุ่ง: -%.0f%%\n" % [tot_cdr_ro, float(rb["dash_cdr_add"]) * 100.0] +
				"» พลังฮีล: +%.0f%% · ยาฟื้นเลือด: +%.0f%%\n\n" % [(float(rb["heal_mult"]) - 1.0) * 100.0, (float(rb["potion_heal_mult"]) - 1.0) * 100.0] +
				"◆ กติกาสมดุล PvP:\n" +
				"• Burst ≤65% HP · DR ≤50% · โล่ ≤35%\n" +
				"• ลด CD รวม ≤45% · ดูดเลือด 8%/4% (เกราะ) · 4.5%/2.5% (พาสซีฟ)"
			)


func _refresh_mastery_tab(eq: Dictionary, m_tot: Dictionary) -> void:
	if _mastery_cards_vb == null or _combat == null:
		return
	if _lbl_mastery_summary != null:
		_lbl_mastery_summary.text = "รวมโบนัสความชำนาญ (5 ชิ้นที่ใส่): " + MasteryData.format_bonus_short_th(m_tot)
	for ch in _mastery_cards_vb.get_children():
		ch.queue_free()

	var fs_mul: float = _font_scale * (0.92 if _is_mobile else 1.0)
	var fs_t: int = maxi(11, int(round(13.0 * fs_mul)))
	var fs_s: int = maxi(10, int(round(11.5 * fs_mul)))

	for sl in MasteryData.SLOT_ORDER:
		var iid: String = str(eq.get(sl, ""))
		if iid.is_empty():
			continue
		var idef: Dictionary = EquipReg.get_item_def(sl, iid)
		var icol: Color = idef.get("color", COL_GOLD) as Color
		var ent: Dictionary = _combat.get_item_mastery(sl, iid)
		var lv: int = int(ent["lv"])
		var xp: int = int(ent["xp"])
		var need: int = MasteryData.xp_for_next_lv(lv)
		var br: String = str(ent["branch"])
		var ibon: Dictionary = MasteryData.compute_item_bonuses(sl, ent)
		var can_branch: bool = (lv >= MasteryData.BRANCH_UNLOCK_LV)

		var card := PanelContainer.new()
		var card_bdr: Color = COL_GOLD if (can_branch and br.is_empty()) else (icol.lightened(0.15) if can_branch else Color(0.28, 0.38, 0.50, 0.85))
		card.add_theme_stylebox_override("panel", _sb(Color(0.07, 0.10, 0.15, 0.94), card_bdr, 2 if can_branch else 1, 10, 10, 8))
		_mastery_cards_vb.add_child(card)

		var cvb := VBoxContainer.new()
		cvb.add_theme_constant_override("separation", 6)
		card.add_child(cvb)

		# Top Header Row: Icon + Slot/Name + M.Lv Badge + XP Bar
		var top_hb := HBoxContainer.new()
		top_hb.add_theme_constant_override("separation", 10)
		cvb.add_child(top_hb)

		var ic_p := PanelContainer.new()
		ic_p.custom_minimum_size = Vector2(38, 38)
		ic_p.add_theme_stylebox_override("panel", _sb(icol.darkened(0.58), icol.lightened(0.20), 2, 7, 3, 3))
		var ic_t := TextureRect.new()
		ic_t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic_t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic_t.texture = SkillIcons.get_skill_icon(str(ITEM_ICONS.get(iid, "na_cutlass")))
		ic_p.add_child(ic_t)
		top_hb.add_child(ic_p)

		var info_vb := VBoxContainer.new()
		info_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_vb.add_theme_constant_override("separation", 2)
		top_hb.add_child(info_vb)

		var ttl_hb := HBoxContainer.new()
		ttl_hb.add_theme_constant_override("separation", 8)
		info_vb.add_child(ttl_hb)

		var nm_lbl := Label.new()
		var slot_hi_lv: int = MasteryData.get_slot_max_lv(_combat.gear_mastery, sl)
		var catchup_tag: String = "  [⚡XP x3 ตามทัน]" if lv < slot_hi_lv else ""
		nm_lbl.text = "%s: %s%s" % [str(MasteryData.SLOT_LABELS_TH.get(sl, sl)), str(idef.get("name_th", iid)), catchup_tag]
		nm_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm_lbl.clip_text = true
		nm_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		nm_lbl.add_theme_font_size_override("font_size", fs_t)
		nm_lbl.add_theme_color_override("font_color", icol.lightened(0.35))
		ttl_hb.add_child(nm_lbl)

		var lv_lbl := Label.new()
		var br_tag: String = (" · สาย " + br) if not br.is_empty() else (" · พร้อมเลือกสาย!" if can_branch else "")
		lv_lbl.text = "M.Lv %d / %d%s" % [lv, MasteryData.MAX_MASTERY_LV, br_tag]
		lv_lbl.add_theme_font_size_override("font_size", fs_t)
		lv_lbl.add_theme_color_override("font_color", COL_GOLD if can_branch else Color(0.76, 0.90, 0.98))
		ttl_hb.add_child(lv_lbl)

		var xp_hb := HBoxContainer.new()
		xp_hb.add_theme_constant_override("separation", 8)
		info_vb.add_child(xp_hb)

		var bar_bg := ColorRect.new()
		bar_bg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar_bg.custom_minimum_size = Vector2(120, 7)
		bar_bg.color = Color(0.05, 0.08, 0.12, 0.96)
		xp_hb.add_child(bar_bg)
		var bar_fill := ColorRect.new()
		bar_fill.anchor_left = 0.0; bar_fill.anchor_top = 0.0; bar_fill.anchor_bottom = 1.0
		bar_fill.anchor_right = 1.0 if need <= 0 else clampf(float(xp) / float(need), 0.0, 1.0)
		bar_fill.color = COL_GOLD if can_branch else Color(0.32, 0.92, 0.80)
		bar_bg.add_child(bar_fill)

		var xp_lbl := Label.new()
		xp_lbl.text = "MAX" if need <= 0 else "%d / %d XP" % [xp, need]
		xp_lbl.add_theme_font_size_override("font_size", fs_s)
		xp_lbl.add_theme_color_override("font_color", Color(0.72, 0.84, 0.92))
		xp_hb.add_child(xp_lbl)

		var bon_lbl := Label.new()
		bon_lbl.text = "พลังปัจจุบัน: " + MasteryData.format_bonus_short_th(ibon)
		bon_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
		bon_lbl.add_theme_font_size_override("font_size", fs_s)
		bon_lbl.add_theme_color_override("font_color", Color(0.48, 0.98, 0.76) if lv > 1 else Color(0.68, 0.78, 0.86))
		cvb.add_child(bon_lbl)

		# Branch Selection Row (Locked preview < M.Lv 6 | Live A vs B choice >= M.Lv 6!)
		var br_hb := HBoxContainer.new()
		br_hb.add_theme_constant_override("separation", 8)
		cvb.add_child(br_hb)
		var br_defs: Dictionary = MasteryData.BRANCH_DEFS.get(sl, {}) as Dictionary
		for b_key in ["A", "B"]:
			var bdef: Dictionary = br_defs.get(b_key, {}) as Dictionary
			var bcol: Color = bdef.get("col", COL_GOLD) as Color
			var is_sel_b: bool = (br == b_key)
			var prev_lv: int = maxi(MasteryData.BRANCH_UNLOCK_LV, lv)
			var prev_s: String = MasteryData.format_branch_preview_th(sl, b_key, prev_lv)
			var b_btn := Button.new()
			b_btn.focus_mode = Control.FOCUS_NONE
			b_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b_btn.custom_minimum_size = Vector2(0, 44 if _is_mobile else 48)
			b_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b_btn.clip_text = true
			b_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			b_btn.disabled = (not can_branch) or (_combat.pvp_mode > 0)
			var st_tag: String = "  ✓ ใช้งานอยู่" if is_sel_b else ("" if can_branch else "  [ปลดที่ M.Lv.6]")
			b_btn.text = "%s%s\n%s" % [str(bdef.get("name_th", "สาย " + b_key)), st_tag, prev_s]
			b_btn.add_theme_font_size_override("font_size", fs_s)
			b_btn.add_theme_color_override("font_color", Color.WHITE if is_sel_b else (bcol.lightened(0.32) if can_branch else Color(0.56, 0.64, 0.72)))
			b_btn.add_theme_color_override("font_disabled_color", Color(0.52, 0.60, 0.68))
			var bg_b: Color = bcol.darkened(0.38) if is_sel_b else (bcol.darkened(0.72) if can_branch else Color(0.06, 0.08, 0.12, 0.84))
			var bdr_b: Color = COL_GOLD if is_sel_b else (bcol.lightened(0.10) if can_branch else Color(0.24, 0.30, 0.38, 0.70))
			RuneTheme.make_btn_styles(b_btn, bg_b, bdr_b, 3 if is_sel_b else (2 if can_branch else 1), 8, 10, 4)
			var cap_sl: String = sl
			var cap_iid: String = iid
			var cap_bk: String = b_key
			b_btn.pressed.connect(func() -> void:
				var res_b: Dictionary = _combat.select_mastery_branch(cap_sl, cap_iid, cap_bk)
				if bool(res_b.get("ok", false)):
					JuiceFX.spring_tap(b_btn)
					_show_modal_status("★ เปิดใช้งาน %s เรียบร้อย!" % str(res_b.get("name_th", cap_bk)), COL_GOLD)
					refresh()
					if _on_stats_changed.is_valid():
						_on_stats_changed.call()
				else:
					_show_modal_status(str(res_b.get("msg", "")), Color(1.00, 0.66, 0.34))
			)
			br_hb.add_child(b_btn)
