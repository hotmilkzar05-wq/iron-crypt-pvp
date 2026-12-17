class_name WorldStarterWizardModal
extends RefCounted
## หุ่นเหล็กไหล — WATER IRON: AAA 5-Step Starter Showcase Wizard!
## - Step 1/5: 5 Full-Bleed Illustrated Vertical Class Banners (Male + Female back-to-back + Towering Rune-Mech)
##   with Accordion Focus Tween, Diagonal Sheen Sweep & Pop-Up Male/Female Selector directly beneath the clicked banner!
## - Steps 2-5/5: Atmospheric 3D Rune-Forge Sanctuary (twilight sky, fog, carved sandstone pillars, rotating Voronoi rune halo,
##   3-point lighting, real custom combat SFX, camera FOV kick, floating skill callout & live armor dye changes!).
## - 100% Native Sarabun Thai glyphs, PC (1280x720+) & Mobile iPhone 8 (667x375) zero-overlap safe!

const EquipReg := preload("res://scripts/data/equipment_registry.gd")
const MechReg := preload("res://scripts/data/mech_registry.gd")
const RigLoader := preload("res://scripts/systems/gothic_rig_loader.gd")
const SkillIcons := preload("res://scripts/ui/skill_icon_atlas.gd")
const RuneTheme := preload("res://scripts/ui/rune_ui_theme.gd")
const JuiceFX := preload("res://scripts/ui/ui_juice_fx.gd")
const QuestReg := preload("res://scripts/data/quest_registry.gd")

const COL_GOLD := Color(0.98, 0.82, 0.34)
const MINT_PORTRAIT := "res://assets/ui/portraits/npc_mint.png"

const BANNER_PATHS: Dictionary = {
	"cutlass":      "res://assets/ui/banners/banner_cutlass.png",
	"brass_hammer": "res://assets/ui/banners/banner_brass_hammer.png",
	"harpoon":      "res://assets/ui/banners/banner_harpoon.png",
	"steam_rifle":  "res://assets/ui/banners/banner_steam_rifle.png",
	"tide_staff":   "res://assets/ui/banners/banner_tide_staff.png",
}

const BANNER_HOOKS: Dictionary = {
	"cutlass":      "ฟันไว · ล้วงแนวหลัง",
	"brass_hammer": "แทงค์หนัก · ทุบเกราะแตก",
	"harpoon":      "โซ่ดึง · สตั๊นหมู่",
	"steam_rifle":  "สไนเปอร์ · เรลกันระเบิด",
	"tide_staff":   "ดูดฝูง · สายฟ้าเวท",
}

const STEPS: Array[Dictionary] = [
	{
		"slot": "weapon",
		"short": "1 อาวุธ",
		"title": "ขั้นที่ 1/5 · เลือกสายอาวุธคู่ใจ (เปลี่ยนร่างนักรบ + หุ่นรบเหล็กไหล!)",
		"mint_tip": "เจ๊มิ้น: “คลิกเลือกสายที่ชอบ แล้วเลือกร่างชายหรือหญิงด้านล่างได้เลย — อาวุธหลักจะกำหนดร่างและหุ่นรบเหล็กไหลของเธอ!”",
		"ids": ["cutlass", "brass_hammer", "harpoon", "steam_rifle", "tide_staff"],
	},
	{
		"slot": "head",
		"short": "2 หมวก",
		"title": "ขั้นที่ 2/5 · เลือกหมวก (สกิลเวทมนตร์ติดตัว Passive)",
		"mint_tip": "เจ๊มิ้น: “หมวกปรับสีและมอบพลัง Passive — ผสมข้ามสายอิสระ หรือเลือกชิ้นที่มีป้าย ★ ตรงสายแนะนำ!”",
		"ids": ["ghost_hood", "ironclad_helm", "captain_hat", "steam_goggles", "medic_tricorne"],
	},
	{
		"slot": "chest",
		"short": "3 เกราะ",
		"title": "ขั้นที่ 3/5 · เลือกชุดเกราะ (สกิลกดใช้ [C] & บัพปาร์ตี้)",
		"mint_tip": "เจ๊มิ้น: “ชุดเกราะปรับสีชุดและมอบเวทมนตร์กดใช้ [C] — แตะตัวละครเพื่อลองปล่อยสกิลสดๆ ได้เลย!”",
		"ids": ["pirate_coat", "bastion_cuirass", "brass_plate", "talisman_robe", "herbal_coat"],
	},
	{
		"slot": "boots",
		"short": "4 รองเท้า",
		"title": "ขั้นที่ 4/5 · เลือกรองเท้า (ท่าเอาตัวรอด [Space])",
		"mint_tip": "เจ๊มิ้น: “รองเท้ากำหนดท่า [Space] — ชอบพุ่งเร็ว พุ่งหมอก ปักหลัก หรือวิ่งฮีล เลือกผสมได้ตามใจ!”",
		"ids": ["captain_boots", "iron_anchor_boots", "wave_boots", "gear_boots", "medic_stride_boots"],
	},
	{
		"slot": "pet",
		"short": "5 สัตว์เลี้ยง",
		"title": "ขั้นที่ 5/5 · เลือกสัตว์เลี้ยงคู่ใจ (บินเก็บของ & โบนัสติดตัว)",
		"mint_tip": "เจ๊มิ้น: “เลือกภูตคู่ใจให้ครบชุดผจญภัย 5 ชิ้น! ส่วนอีก 19 ชิ้นไปฟาร์มวัตถุดิบหลอมที่ช่างเหล็กทมิฬได้เลย!”",
		"ids": ["gold_firefly", "mini_naga", "clockwork_parrot", "ghost_lantern"],
	},
]

const SHORT_NAMES: Dictionary = {
	"cutlass": "ดาบคู่", "brass_hammer": "ค้อนยักษ์", "harpoon": "เคียวโซ่", "steam_rifle": "ปืนยาว", "tide_staff": "คทาเวท",
	"ghost_hood": "ฮู้ดพราง", "ironclad_helm": "หมวกเหล็ก", "captain_hat": "มงกุฎล้างCC", "steam_goggles": "แว่นคริ/CD", "medic_tricorne": "หมวกฮีล",
	"pirate_coat": "คลุมดูดเลือด", "bastion_cuirass": "เกราะปราการ", "brass_plate": "เกราะสะท้อน", "talisman_robe": "อาภรณ์คลั่ง", "herbal_coat": "เสื้อวงฮีล",
	"captain_boots": "พุ่งเงา", "iron_anchor_boots": "ปักหลัก", "wave_boots": "พุ่งฮีล", "gear_boots": "พุ่งหมอก", "medic_stride_boots": "วิ่งฮีล",
	"clockwork_parrot": "แมวดำ(-CD)", "gold_firefly": "จิ้งจอก(คริ)", "mini_naga": "ราชสีห์(หุ่น)", "ghost_lantern": "นกฮูก(หุ่น++)",
}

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

const ROLE_COLORS: Dictionary = {
	"assassin": Color(0.94, 0.28, 0.36),
	"tank":     Color(0.98, 0.78, 0.24),
	"bruiser":  Color(0.70, 0.40, 0.98),
	"pierce":   Color(0.24, 0.84, 0.96),
	"healer":   Color(0.26, 0.92, 0.58),
}

const ROLE_NAMES_TH: Dictionary = {
	"assassin": "นักฆ่าเงา",
	"tank":     "พาลาดินเกราะ",
	"bruiser":  "ยมทูตศึก",
	"pierce":   "ล่าปีศาจ",
	"healer":   "จอมเวทรูน",
}

var root_ctrl: Control = null
var _combat = null
var _on_confirm: Callable = Callable()
var _on_closed: Callable = Callable()

var _step_idx: int = 0
var _preview_only: bool = false
var _gender: String = "m"
var _banner_clicked: bool = false
var _popup_sel_idx: int = -1
var _last_popup_vp_w: float = -1.0
var _sel: Dictionary = {
	"weapon": "cutlass",
	"head": "ghost_hood",
	"chest": "pirate_coat",
	"boots": "captain_boots",
	"pet": "gold_firefly",
}
var _is_mobile: bool = false
var _font_scale: float = 1.0
var _safe_insets: Dictionary = {}
var _time_acc: float = 0.0

# UI Refs
var _main_margin: MarginContainer = null
var _lbl_step_title: Label = null
var _lbl_mint_tip: Label = null
var _mint_portrait_box: PanelContainer = null
var _lbl_stage_hint: Label = null
var _hint_bg_panel: PanelContainer = null
var _callout_panel: PanelContainer = null
var _lbl_callout: Label = null
var _callout_t: float = 0.0
var _lbl_detail_name: Label = null
var _lbl_detail_desc: Label = null
var _detail_panel: PanelContainer = null
var _step_pills: Array[Button] = []
var _btn_hdr_male: Button = null
var _btn_hdr_female: Button = null
var _btn_close: Button = null
var _cards_hb: HBoxContainer = null
var _card_btns: Array[Dictionary] = []
var _act_hb: HBoxContainer = null
var _btn_back: Button = null
var _btn_next: Button = null
var _all_scaled: Array = []

# Step 1: 5 Illustrated Vertical Banners + Pop-Up Male/Female Choice Strip!
var _banner_stage: Control = null
var _banner_hb: HBoxContainer = null
var _banner_entries: Array[Dictionary] = [] # [{wid, card, tex_rect, sheen, role_lbl, mech_lbl, hook_lbl, role_col}]
var _gender_popup: PanelContainer = null
var _lbl_popup_class: Label = null
var _btn_pop_male: Button = null
var _btn_pop_female: Button = null
var _btn_pop_go: Button = null
var _btn_pop_quickstart: Button = null

# Steps 2-5: Atmospheric 3D Sanctuary Stage
var _stage_frame: PanelContainer = null
var _vp_container: SubViewportContainer = null
var _sub_vp: SubViewport = null
var _stage_root: Node3D = null
var _cam: Camera3D = null
var _cam_base_fov: float = 34.0
var _cam_kick_t: float = 0.0
var _spot_light: OmniLight3D = null
var _vfx_light: OmniLight3D = null
var _halo_ring: MeshInstance3D = null
var _halo_mat: StandardMaterial3D = null

var _focus_node: Node3D = null
var _focus_hero_anc: Node3D = null
var _focus_hero_rig: Dictionary = {}
var _focus_mech_anc: Node3D = null
var _focus_mech_rig: Dictionary = {}
var _focus_pet_anc: Node3D = null
var _focus_pet_node: Node3D = null
var _focus_ped_mat: StandardMaterial3D = null
var _focus_atk_t: float = 0.0
var _focus_atk_step: int = 1
var _focus_dash_t: float = 0.0
var _stage_built: bool = false

# 3D Skill Burst VFX Nodes (textured ground crack + slash ring + dome + pillar)
var _vfx_root: Node3D = null
var _vfx_crack: MeshInstance3D = null
var _vfx_crack_mat: StandardMaterial3D = null
var _vfx_ring: MeshInstance3D = null
var _vfx_ring_mat: StandardMaterial3D = null
var _vfx_dome: MeshInstance3D = null
var _vfx_dome_mat: StandardMaterial3D = null
var _vfx_pillar: MeshInstance3D = null
var _vfx_pillar_mat: StandardMaterial3D = null
var _vfx_t: float = 0.0
var _vfx_dur: float = 0.78
var _vfx_col: Color = COL_GOLD
var _vfx_kind: String = "weapon"


func _make_lbl(txt: String, fs: int, col: Color) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.04, 0.96))
	l.add_theme_constant_override("outline_size", 2)
	_all_scaled.append([l, fs])
	return l


func _make_btn(txt: String, fs: int, min_sz: Vector2, bg: Color, bdr: Color, bw: int = 2) -> Button:
	var b := Button.new()
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = min_sz
	b.add_theme_font_size_override("font_size", fs)
	b.add_theme_color_override("font_color", RuneTheme.COL_IVORY)
	RuneTheme.make_btn_styles(b, bg, bdr, bw, 7, 10, 5)
	_all_scaled.append([b, fs])
	return b


func setup(parent_layer: CanvasLayer, combat_bridge, on_confirm: Callable, on_closed: Callable) -> void:
	_combat = combat_bridge
	_on_confirm = on_confirm
	_on_closed = on_closed
	_all_scaled.clear()

	root_ctrl = Control.new()
	root_ctrl.name = "WorldStarterWizardRoot"
	root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_ctrl.mouse_filter = Control.MOUSE_FILTER_STOP
	root_ctrl.visible = false
	parent_layer.add_child(root_ctrl)

	var solid_bg := ColorRect.new()
	solid_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	solid_bg.color = Color(0.02, 0.032, 0.055, 0.96)
	solid_bg.mouse_filter = Control.MOUSE_FILTER_STOP
	root_ctrl.add_child(solid_bg)

	var bg := RuneTheme.make_vignette_backdrop(0.88)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctrl.add_child(bg)

	_main_margin = MarginContainer.new()
	_main_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	_main_margin.add_theme_constant_override("margin_left", 16)
	_main_margin.add_theme_constant_override("margin_right", 16)
	_main_margin.add_theme_constant_override("margin_top", 8)
	_main_margin.add_theme_constant_override("margin_bottom", 8)
	root_ctrl.add_child(_main_margin)

	var root_vb := VBoxContainer.new()
	root_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vb.add_theme_constant_override("separation", 6)
	_main_margin.add_child(root_vb)

	# 1. Compact 1-Row Header: Step Title + Inline 5-Step Pills + (Steps 2-5 Gender Toggle) + Close
	var hdr_hb := HBoxContainer.new()
	hdr_hb.add_theme_constant_override("separation", 6)
	root_vb.add_child(hdr_hb)

	_lbl_step_title = _make_lbl("◈ ขั้นที่ 1/5 · เลือกสายอาวุธคู่ใจ", 16, RuneTheme.COL_BRASS_HOT)
	_lbl_step_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lbl_step_title.clip_text = true
	_lbl_step_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hdr_hb.add_child(_lbl_step_title)

	_step_pills.clear()
	for si in range(STEPS.size()):
		var cap_si: int = si
		var pb := _make_btn(str(STEPS[si]["short"]), 11, Vector2(58, 28), Color(0.08, 0.11, 0.16, 0.92), Color(0.32, 0.44, 0.56), 1)
		pb.pressed.connect(func() -> void: _go_step(cap_si))
		hdr_hb.add_child(pb)
		_step_pills.append(pb)

	_btn_hdr_male = _make_btn("◆ ชาย", 12, Vector2(68, 30), Color(0.12, 0.24, 0.36, 0.96), Color(0.42, 0.86, 1.0))
	_btn_hdr_male.pressed.connect(func() -> void: _set_gender("m"))
	hdr_hb.add_child(_btn_hdr_male)

	_btn_hdr_female = _make_btn("◆ หญิง", 12, Vector2(68, 30), Color(0.28, 0.12, 0.24, 0.96), Color(1.00, 0.56, 0.82))
	_btn_hdr_female.pressed.connect(func() -> void: _set_gender("f"))
	hdr_hb.add_child(_btn_hdr_female)

	_btn_close = _make_btn("× ปิด", 12, Vector2(64, 30), Color(0.28, 0.09, 0.11, 0.95), Color(0.96, 0.42, 0.42))
	_btn_close.pressed.connect(func() -> void: set_open(false))
	hdr_hb.add_child(_btn_close)

	# 2. Compact เจ๊มิ้น Portrait + 1-Line Guidance Bar
	var tip_panel := PanelContainer.new()
	tip_panel.add_theme_stylebox_override("panel", RuneTheme.make_plate(Color(0.06, 0.12, 0.15, 0.95), Color(0.32, 0.86, 0.76, 0.88), 1, 7, 8, 4, 6))
	root_vb.add_child(tip_panel)
	var tip_hb := HBoxContainer.new()
	tip_hb.add_theme_constant_override("separation", 10)
	tip_panel.add_child(tip_hb)
	_mint_portrait_box = RuneTheme.make_portrait_medallion(MINT_PORTRAIT, 42.0, RuneTheme.COL_EMERALD)
	tip_hb.add_child(_mint_portrait_box)
	_lbl_mint_tip = _make_lbl("", 13, Color(0.84, 1.00, 0.94))
	_lbl_mint_tip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lbl_mint_tip.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lbl_mint_tip.autowrap_mode = TextServer.AUTOWRAP_WORD
	tip_hb.add_child(_lbl_mint_tip)

	# 3A. STEP 1 STAGE: 5 Full-Bleed Illustrated Vertical Class Banners + Pop-Up Gender Selector Beneath!
	_banner_stage = Control.new()
	_banner_stage.name = "FiveIllustratedBannersStage"
	_banner_stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_banner_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vb.add_child(_banner_stage)

	var b_vb := VBoxContainer.new()
	b_vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	b_vb.add_theme_constant_override("separation", 8)
	_banner_stage.add_child(b_vb)

	_banner_hb = HBoxContainer.new()
	_banner_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_banner_hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_banner_hb.add_theme_constant_override("separation", 8)
	b_vb.add_child(_banner_hb)

	_build_five_illustrated_banners()

	# Floating Contextual Male / Female Choice Popup Tray (Anchored cleanly directly underneath the clicked banner!)
	var pop_dock := Control.new()
	pop_dock.custom_minimum_size = Vector2(0, 62)
	pop_dock.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_vb.add_child(pop_dock)

	_gender_popup = PanelContainer.new()
	_gender_popup.name = "ContextualGenderPopup"
	_gender_popup.add_theme_stylebox_override("panel", RuneTheme.make_plate(Color(0.07, 0.11, 0.17, 0.98), RuneTheme.COL_BRASS_HOT, 2, 9, 14, 7, 14))
	_gender_popup.visible = false
	pop_dock.add_child(_gender_popup)
	RuneTheme.attach_brass_corners(_gender_popup, RuneTheme.COL_BRASS_HOT, 10.0)

	var pop_hb := HBoxContainer.new()
	pop_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	pop_hb.add_theme_constant_override("separation", 10)
	_gender_popup.add_child(pop_hb)

	_lbl_popup_class = _make_lbl("◆ นักฆ่าเงา · เลือกร่าง:", 14, RuneTheme.COL_BRASS_HOT)
	pop_hb.add_child(_lbl_popup_class)

	_btn_pop_male = _make_btn("◆ นักรบชาย", 14, Vector2(118, 40), Color(0.11, 0.26, 0.42, 0.98), Color(0.42, 0.88, 1.00))
	_btn_pop_male.pressed.connect(func() -> void:
		_set_gender("m")
		JuiceFX.spring_tap(_btn_pop_male)
	)
	pop_hb.add_child(_btn_pop_male)

	_btn_pop_female = _make_btn("◆ นักรบหญิง", 14, Vector2(118, 40), Color(0.38, 0.13, 0.30, 0.98), Color(1.00, 0.56, 0.84))
	_btn_pop_female.pressed.connect(func() -> void:
		_set_gender("f")
		JuiceFX.spring_tap(_btn_pop_female)
	)
	pop_hb.add_child(_btn_pop_female)

	_btn_pop_go = _make_btn("» แต่งชุดสายนี้ (2/5)", 14, Vector2(168, 40), Color(0.12, 0.28, 0.36, 0.98), Color(0.46, 0.90, 1.00))
	_btn_pop_go.pressed.connect(func() -> void:
		JuiceFX.spring_tap(_btn_pop_go)
		_go_step(1)
	)
	pop_hb.add_child(_btn_pop_go)

	_btn_pop_quickstart = _make_btn("★ เริ่มลุยทันที (ชุดแนะนำ)", 14, Vector2(184, 40), Color(0.14, 0.38, 0.22, 0.98), RuneTheme.COL_EMERALD)
	_btn_pop_quickstart.pressed.connect(func() -> void:
		JuiceFX.spring_tap(_btn_pop_quickstart)
		_quick_start_with_recommended()
	)
	pop_hb.add_child(_btn_pop_quickstart)

	# 3B. STEPS 2-5 STAGE: Atmospheric 3D Rune-Forge Sanctuary (Hidden on Step 1 -> 0% GPU cost!)
	_stage_frame = PanelContainer.new()
	_stage_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stage_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_stage_frame.add_theme_stylebox_override("panel", RuneTheme.make_plate(Color(0.03, 0.05, 0.08, 1.0), RuneTheme.COL_BRASS, 2, 10, 3, 3, 12))
	_stage_frame.visible = false
	root_vb.add_child(_stage_frame)
	RuneTheme.attach_brass_corners(_stage_frame, RuneTheme.COL_BRASS, 14.0)

	var stage_holder := Control.new()
	stage_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage_holder.clip_contents = true
	_stage_frame.add_child(stage_holder)

	var is_mob_wiz: bool = OS.has_feature("ios") or OS.has_feature("android") or OS.has_feature("mobile") or OS.has_feature("web")
	_vp_container = SubViewportContainer.new()
	_vp_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vp_container.stretch = true
	_vp_container.stretch_shrink = 2 if is_mob_wiz else 1
	_vp_container.mouse_filter = Control.MOUSE_FILTER_STOP
	_vp_container.gui_input.connect(_on_stage_gui_input)
	stage_holder.add_child(_vp_container)

	_sub_vp = SubViewport.new()
	_sub_vp.own_world_3d = true
	_sub_vp.transparent_bg = false
	_sub_vp.msaa_3d = Viewport.MSAA_DISABLED if is_mob_wiz else Viewport.MSAA_2X
	_sub_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_sub_vp.size = Vector2i(640, 260) if is_mob_wiz else Vector2i(960, 380)
	_vp_container.add_child(_sub_vp)

	# Floating Skill Callout Toast inside Upper-Center of 3D Sanctuary!
	_callout_panel = PanelContainer.new()
	_callout_panel.anchor_left = 0.5; _callout_panel.anchor_right = 0.5
	_callout_panel.anchor_top = 0.0; _callout_panel.anchor_bottom = 0.0
	_callout_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_callout_panel.offset_left = -160; _callout_panel.offset_right = 160
	_callout_panel.offset_top = 12; _callout_panel.offset_bottom = 44
	_callout_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_callout_panel.add_theme_stylebox_override("panel", RuneTheme.make_plate(Color(0.05, 0.09, 0.14, 0.88), COL_GOLD, 2, 8, 12, 4, 8))
	_callout_panel.visible = false
	stage_holder.add_child(_callout_panel)
	_lbl_callout = _make_lbl("", 14, COL_GOLD)
	_lbl_callout.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_callout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_callout_panel.add_child(_lbl_callout)

	# Floating Click-to-Cast Hint inside Bottom-Left of 3D Sanctuary
	_hint_bg_panel = PanelContainer.new()
	_hint_bg_panel.anchor_left = 0.0; _hint_bg_panel.anchor_right = 0.0
	_hint_bg_panel.anchor_top = 1.0; _hint_bg_panel.anchor_bottom = 1.0
	_hint_bg_panel.offset_left = 10; _hint_bg_panel.offset_right = 310
	_hint_bg_panel.offset_top = -34; _hint_bg_panel.offset_bottom = -8
	_hint_bg_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_bg_panel.add_theme_stylebox_override("panel", RuneTheme.make_plate(Color(0.04, 0.06, 0.10, 0.82), RuneTheme.COL_BRASS, 1, 6, 10, 3, 4))
	stage_holder.add_child(_hint_bg_panel)
	_lbl_stage_hint = _make_lbl("คลิกที่ตัวละครเพื่อลองปล่อยสกิล & ดูสีชุดสด!", 12, Color(1.0, 0.94, 0.72))
	_lbl_stage_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_bg_panel.add_child(_lbl_stage_hint)

	# 4. Steps 2-5 Bottom Detail + 5 Vivid Cards + Back/Next Row (Hidden on Step 1!)
	_detail_panel = PanelContainer.new()
	_detail_panel.add_theme_stylebox_override("panel", RuneTheme.make_plate(RuneTheme.COL_SLATE, Color(0.46, 0.64, 0.80, 0.88), 1, 8, 10, 5, 6))
	root_vb.add_child(_detail_panel)
	var d_vb := VBoxContainer.new()
	d_vb.add_theme_constant_override("separation", 2)
	_detail_panel.add_child(d_vb)
	_lbl_detail_name = _make_lbl("", 14, COL_GOLD)
	_lbl_detail_name.autowrap_mode = TextServer.AUTOWRAP_WORD
	d_vb.add_child(_lbl_detail_name)
	_lbl_detail_desc = _make_lbl("", 12, RuneTheme.COL_IVORY)
	_lbl_detail_desc.autowrap_mode = TextServer.AUTOWRAP_WORD
	d_vb.add_child(_lbl_detail_desc)

	_cards_hb = HBoxContainer.new()
	_cards_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cards_hb.add_theme_constant_override("separation", 6)
	root_vb.add_child(_cards_hb)

	_act_hb = HBoxContainer.new()
	_act_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	_act_hb.add_theme_constant_override("separation", 12)
	root_vb.add_child(_act_hb)

	_btn_back = _make_btn("« ย้อนกลับ", 14, Vector2(130, 38), Color(0.12, 0.16, 0.22, 0.95), Color(0.54, 0.66, 0.78))
	_btn_back.pressed.connect(func() -> void:
		if _step_idx > 0:
			_go_step(_step_idx - 1)
	)
	_act_hb.add_child(_btn_back)

	_btn_next = _make_btn("» ถัดไป: เลือกหมวก (2/5)", 15, Vector2(260, 38), Color(0.12, 0.34, 0.24, 0.98), RuneTheme.COL_EMERALD)
	_btn_next.pressed.connect(_on_next_or_confirm_pressed)
	_act_hb.add_child(_btn_next)


func _build_five_illustrated_banners() -> void:
	for ch in _banner_hb.get_children():
		ch.queue_free()
	_banner_entries.clear()
	var wids: Array = STEPS[0]["ids"] as Array
	for i in range(wids.size()):
		var wid: String = str(wids[i])
		var wdef: Dictionary = EquipReg.get_item_def("weapon", wid)
		var role_id: String = str(wdef.get("role_id", "bruiser"))
		var rcol: Color = ROLE_COLORS.get(role_id, COL_GOLD) as Color
		var mdef: Dictionary = MechReg.get_mech(MechReg.get_mech_for_weapon(wid))

		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card.size_flags_stretch_ratio = 1.0
		card.clip_contents = true
		card.mouse_filter = Control.MOUSE_FILTER_STOP
		card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		card.add_theme_stylebox_override("panel", RuneTheme.make_plate(rcol.darkened(0.75), rcol.darkened(0.25), 2, 10, 2, 2, 10))
		_banner_hb.add_child(card)

		var inner := Control.new()
		inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		inner.size_flags_vertical = Control.SIZE_EXPAND_FILL
		inner.clip_contents = true
		inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(inner)

		var art := TextureRect.new()
		art.set_anchors_preset(Control.PRESET_FULL_RECT)
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		# Lazy-loaded inside set_open(true) & released on set_open(false) -> saves ~25-30 MB VRAM during gameplay!
		art.texture = null
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(art)

		# Top & Bottom atmospheric gradient scrims so text pops effortlessly over rich artwork!
		var top_scrim := RuneTheme.make_gradient_scrim(Color(0.02, 0.03, 0.06, 0.72), Color(0.02, 0.03, 0.06, 0.0))
		top_scrim.anchor_bottom = 0.28
		inner.add_child(top_scrim)

		var bot_scrim := RuneTheme.make_gradient_scrim(Color(0.02, 0.03, 0.06, 0.0), Color(0.02, 0.03, 0.06, 0.90))
		bot_scrim.anchor_top = 0.56
		inner.add_child(bot_scrim)

		# Diagonal Metallic Sheen Sweep Overlay
		var sheen := JuiceFX.attach_sheen_overlay(inner, Color(rcol.r, rcol.g, rcol.b, 0.45).lerp(Color(1.0, 0.92, 0.60, 0.45), 0.5))

		# Top Role Crest Strip (Icon + Role Name)
		var top_hb := HBoxContainer.new()
		top_hb.anchor_left = 0.0; top_hb.anchor_right = 1.0
		top_hb.anchor_top = 0.0; top_hb.anchor_bottom = 0.0
		top_hb.offset_left = 8; top_hb.offset_right = -8; top_hb.offset_top = 8; top_hb.offset_bottom = 42
		top_hb.add_theme_constant_override("separation", 6)
		top_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(top_hb)

		var ic_box := PanelContainer.new()
		ic_box.custom_minimum_size = Vector2(32, 32)
		ic_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ic_box.add_theme_stylebox_override("panel", RuneTheme.make_plate(rcol.darkened(0.55), rcol.lightened(0.25), 2, 6, 3, 3, 4))
		top_hb.add_child(ic_box)
		var ic := TextureRect.new()
		ic.texture = SkillIcons.get_skill_icon(str(ITEM_ICONS.get(wid, "na_cutlass")))
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ic_box.add_child(ic)

		var role_lbl := _make_lbl(str(ROLE_NAMES_TH.get(role_id, "")), 14, rcol.lightened(0.38))
		role_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		role_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		role_lbl.clip_text = true
		role_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		role_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_hb.add_child(role_lbl)

		# Bottom Class & Rune-Mech Title Overlay
		var bot_vb := VBoxContainer.new()
		bot_vb.anchor_left = 0.0; bot_vb.anchor_right = 1.0
		bot_vb.anchor_top = 1.0; bot_vb.anchor_bottom = 1.0
		bot_vb.offset_left = 8; bot_vb.offset_right = -8
		bot_vb.offset_top = -78; bot_vb.offset_bottom = -8
		bot_vb.alignment = BoxContainer.ALIGNMENT_END
		bot_vb.add_theme_constant_override("separation", 2)
		bot_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(bot_vb)

		var w_lbl := _make_lbl("◆ " + str(SHORT_NAMES.get(wid, wid)), 15, RuneTheme.COL_IVORY)
		w_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		w_lbl.clip_text = true
		w_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		w_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bot_vb.add_child(w_lbl)

		var mech_lbl := _make_lbl(str(mdef.get("name_th", "หุ่นรูน")), 11, COL_GOLD)
		mech_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mech_lbl.clip_text = true
		mech_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		mech_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bot_vb.add_child(mech_lbl)

		var hook_lbl := _make_lbl(str(BANNER_HOOKS.get(wid, "")), 11, RuneTheme.COL_MIST)
		hook_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hook_lbl.clip_text = true
		hook_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		hook_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bot_vb.add_child(hook_lbl)

		var cap_wid: String = wid
		var cap_i: int = i
		card.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton:
				var mb := ev as InputEventMouseButton
				if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
					_on_banner_clicked(cap_wid, cap_i)
		)

		_banner_entries.append({
			"wid": wid, "card": card, "art": art, "sheen": sheen,
			"role_lbl": role_lbl, "w_lbl": w_lbl, "mech_lbl": mech_lbl, "hook_lbl": hook_lbl,
			"role_col": rcol, "role_id": role_id,
		})


func _on_banner_clicked(wid: String, idx: int) -> void:
	_banner_clicked = true
	var prev_w: String = str(_sel.get("weapon", ""))
	_sel["weapon"] = wid
	if wid != prev_w:
		var r_id: String = _get_selected_weapon_role()
		_sel["head"] = _get_role_matched_id("head", r_id)
		_sel["chest"] = _get_role_matched_id("chest", r_id)
		_sel["boots"] = _get_role_matched_id("boots", r_id)
		_sel["pet"] = _get_role_matched_id("pet", r_id)
	var muted_now: bool = (_combat != null and _combat.combat_audio != null and _combat.combat_audio.muted)
	JuiceFX.play_item_sfx(root_ctrl, wid, "weapon", muted_now)
	_animate_banner_focus(idx, true)
	_show_gender_popup_under_banner(idx, true)
	_refresh_ui()


func _animate_banner_focus(sel_idx: int, play_sheen: bool) -> void:
	var exp_ratio: float = 1.38 if _is_mobile else 1.56
	for i in range(_banner_entries.size()):
		var ent: Dictionary = _banner_entries[i]
		var card: PanelContainer = ent["card"] as PanelContainer
		var rcol: Color = ent["role_col"] as Color
		var is_s: bool = (i == sel_idx)
		var target_r: float = exp_ratio if is_s else 0.90
		var target_mod: Color = Color.WHITE if is_s else Color(0.68, 0.72, 0.78, 0.96)
		card.add_theme_stylebox_override("panel", RuneTheme.make_plate(
			rcol.darkened(0.55) if is_s else rcol.darkened(0.80),
			COL_GOLD if is_s else rcol.darkened(0.32),
			3 if is_s else 1, 10, 2, 2, 14 if is_s else 4
		))
		if card.get_tree() != null:
			var tw: Tween = card.create_tween().set_parallel(true)
			tw.tween_property(card, "size_flags_stretch_ratio", target_r, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			tw.tween_property(card, "modulate", target_mod, 0.20)
		else:
			card.size_flags_stretch_ratio = target_r
			card.modulate = target_mod
		# On compact mobile iPhone 8, show Mech & Hook text cleanly on selected banner only!
		var ml: Label = ent["mech_lbl"] as Label
		var hl: Label = ent["hook_lbl"] as Label
		if ml != null:
			ml.visible = (not _is_mobile) or is_s
		if hl != null:
			hl.visible = (not _is_mobile) or is_s
		if is_s and play_sheen:
			JuiceFX.flash_sheen(ent["sheen"] as ColorRect, Color(rcol.r, rcol.g, rcol.b, 0.52).lerp(Color(1.0, 0.92, 0.60, 0.52), 0.55), 0.45)


func _show_gender_popup_under_banner(sel_idx: int, animate: bool) -> void:
	if _gender_popup == null or sel_idx < 0 or sel_idx >= _banner_entries.size():
		return
	_popup_sel_idx = sel_idx
	var ent: Dictionary = _banner_entries[sel_idx]
	var rcol: Color = ent["role_col"] as Color
	var role_th: String = str(ROLE_NAMES_TH.get(str(ent["role_id"]), ""))
	var w_short: String = str(SHORT_NAMES.get(str(ent["wid"]), ""))
	if _lbl_popup_class != null:
		_lbl_popup_class.text = "◆ %s (%s) · เลือกร่าง:" % [role_th, w_short]
		_lbl_popup_class.add_theme_color_override("font_color", rcol.lightened(0.36))
	_gender_popup.add_theme_stylebox_override("panel", RuneTheme.make_plate(Color(0.06, 0.10, 0.16, 0.98), rcol.lerp(COL_GOLD, 0.45), 2, 9, 12, 6, 14))
	_gender_popup.visible = true
	_position_gender_popup_deferred.call_deferred(sel_idx, animate)


func _position_gender_popup_deferred(sel_idx: int, animate: bool) -> void:
	if _gender_popup == null or not _gender_popup.visible or sel_idx < 0 or sel_idx >= _banner_entries.size():
		return
	var dock: Control = _gender_popup.get_parent() as Control
	var card: Control = (_banner_entries[sel_idx]["card"] as Control)
	if dock == null or card == null:
		return
	_gender_popup.reset_size()
	var pw: float = _gender_popup.size.x
	var dw: float = maxf(pw, dock.size.x)
	var card_cx: float = card.position.x + card.size.x * 0.5
	var tx: float = clampf(card_cx - pw * 0.5, 4.0, maxf(4.0, dw - pw - 4.0))
	_gender_popup.position = Vector2(tx, 2.0)
	if animate:
		JuiceFX.pop_tray_up(_gender_popup, 0.20)


func _ensure_3d_stage_built() -> void:
	if _stage_built:
		return
	_stage_built = true
	_stage_root = Node3D.new()
	_stage_root.name = "WizardSanctuary3D"
	_sub_vp.add_child(_stage_root)

	# Atmospheric Rune-Forge Twilight Sanctuary Sky + Soft Distance Fog (replaces empty black void!)
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.05, 0.11, 0.18)
	sky_mat.sky_horizon_color = Color(0.16, 0.28, 0.34)
	sky_mat.ground_bottom_color = Color(0.04, 0.06, 0.10)
	sky_mat.ground_horizon_color = Color(0.11, 0.19, 0.24)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.58, 0.68, 0.80)
	env.ambient_light_energy = 0.72
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.12, 0.21, 0.28)
	env.fog_density = 0.028
	var we := WorldEnvironment.new()
	we.environment = env
	_stage_root.add_child(we)

	# Warm 3-Point Studio + Sanctuary Lighting so Armor Dye Colors POP!
	var key_l := DirectionalLight3D.new()
	key_l.light_color = Color(1.00, 0.94, 0.84)
	key_l.light_energy = 1.38
	key_l.rotation_degrees = Vector3(-32.0, 24.0, 0.0)
	_stage_root.add_child(key_l)

	var rim_l := DirectionalLight3D.new()
	rim_l.light_color = Color(0.42, 0.84, 1.00)
	rim_l.light_energy = 0.82
	rim_l.rotation_degrees = Vector3(-16.0, -148.0, 0.0)
	_stage_root.add_child(rim_l)

	_spot_light = OmniLight3D.new()
	_spot_light.light_color = Color(1.00, 0.90, 0.56)
	_spot_light.light_energy = 2.8
	_spot_light.omni_range = 7.0
	_spot_light.position = Vector3(-0.2, 2.6, 2.0)
	_stage_root.add_child(_spot_light)

	_vfx_light = OmniLight3D.new()
	_vfx_light.light_color = COL_GOLD
	_vfx_light.light_energy = 0.0
	_vfx_light.omni_range = 6.0
	_vfx_light.position = Vector3(-0.35, 1.2, 0.6)
	_stage_root.add_child(_vfx_light)

	# Polished Temple Stone Floor + 4 Carved Ruin Pillars with Warm Amber Braziers!
	var stone_tex: Texture2D = RuneTheme.load_ui_texture("res://assets/textures/rainforest_flagship/stone_temple_sandstone.png")
	var stone_mat := StandardMaterial3D.new()
	stone_mat.albedo_color = Color(0.32, 0.36, 0.42)
	stone_mat.albedo_texture = stone_tex
	stone_mat.uv1_scale = Vector3(4.0, 4.0, 4.0)
	stone_mat.roughness = 0.42; stone_mat.metallic = 0.18

	var fl := MeshInstance3D.new()
	var flm := CylinderMesh.new()
	flm.top_radius = 11.0; flm.bottom_radius = 11.5; flm.height = 0.24; flm.radial_segments = 24
	fl.mesh = flm; fl.material_override = stone_mat; fl.position = Vector3(0.0, -0.12, -1.2)
	_stage_root.add_child(fl)

	var pil_mat := StandardMaterial3D.new()
	pil_mat.albedo_color = Color(0.46, 0.44, 0.40)
	pil_mat.albedo_texture = stone_tex
	pil_mat.roughness = 0.72
	var brass_mat := StandardMaterial3D.new()
	brass_mat.albedo_color = Color(0.74, 0.58, 0.26); brass_mat.metallic = 0.75; brass_mat.roughness = 0.34
	var brazier_mat := StandardMaterial3D.new()
	brazier_mat.albedo_color = Color(1.0, 0.68, 0.24); brazier_mat.emission_enabled = true
	brazier_mat.emission = Color(1.0, 0.56, 0.16); brazier_mat.emission_energy_multiplier = 2.4

	for p_cfg in [Vector3(-3.8, 0.0, -2.6), Vector3(3.9, 0.0, -2.6), Vector3(-5.2, 0.0, -5.2), Vector3(5.3, 0.0, -5.2)]:
		var p_nd := Node3D.new()
		p_nd.position = p_cfg
		_stage_root.add_child(p_nd)
		var col_mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.36; cm.bottom_radius = 0.44; cm.height = 4.6; cm.radial_segments = 8
		col_mi.mesh = cm; col_mi.material_override = pil_mat; col_mi.position.y = 2.3
		p_nd.add_child(col_mi)
		var cap_mi := MeshInstance3D.new()
		var capm := CylinderMesh.new()
		capm.top_radius = 0.52; capm.bottom_radius = 0.42; capm.height = 0.22; capm.radial_segments = 8
		cap_mi.mesh = capm; cap_mi.material_override = brass_mat; cap_mi.position.y = 1.95
		p_nd.add_child(cap_mi)
		var orb := MeshInstance3D.new()
		var om := SphereMesh.new(); om.radius = 0.16; om.height = 0.32; om.radial_segments = 8; om.rings = 4
		orb.mesh = om; orb.material_override = brazier_mat; orb.position = Vector3(0.0, 2.20, 0.42)
		p_nd.add_child(orb)

	_cam = Camera3D.new()
	_cam.fov = _cam_base_fov
	_cam.near = 0.1
	_cam.far = 45.0
	_stage_root.add_child(_cam)
	_cam.position = Vector3(0.0, 2.08, 6.75)
	_cam.look_at(Vector3(0.02, 1.38, -0.20), Vector3.UP)

	# 3-Tier Carved Octagonal Rune Pedestal + Glowing Rotating Halo Ring!
	_focus_node = Node3D.new()
	_focus_node.name = "HeroSanctuaryFocus"
	_stage_root.add_child(_focus_node)

	var tier1 := MeshInstance3D.new()
	var t1m := CylinderMesh.new(); t1m.top_radius = 2.25; t1m.bottom_radius = 2.45; t1m.height = 0.12; t1m.radial_segments = 8
	tier1.mesh = t1m; tier1.material_override = pil_mat; tier1.position = Vector3(0.0, 0.04, 0.10)
	_focus_node.add_child(tier1)

	var tier2 := MeshInstance3D.new()
	var t2m := CylinderMesh.new(); t2m.top_radius = 1.72; t2m.bottom_radius = 1.88; t2m.height = 0.12; t2m.radial_segments = 8
	_focus_ped_mat = StandardMaterial3D.new()
	_focus_ped_mat.albedo_color = Color(0.22, 0.28, 0.36)
	_focus_ped_mat.albedo_texture = stone_tex
	_focus_ped_mat.emission_enabled = true; _focus_ped_mat.emission = COL_GOLD; _focus_ped_mat.emission_energy_multiplier = 0.50
	tier2.mesh = t2m; tier2.material_override = _focus_ped_mat; tier2.position = Vector3(0.0, 0.12, 0.15)
	_focus_node.add_child(tier2)

	var rim_brass := MeshInstance3D.new()
	var rbm := TorusMesh.new(); rbm.inner_radius = 1.66; rbm.outer_radius = 1.78; rbm.rings = 16; rbm.ring_segments = 8
	rim_brass.mesh = rbm; rim_brass.material_override = brass_mat; rim_brass.position = Vector3(0.0, 0.18, 0.15)
	_focus_node.add_child(rim_brass)

	_halo_ring = MeshInstance3D.new()
	var hrm := TorusMesh.new(); hrm.inner_radius = 1.94; hrm.outer_radius = 2.02; hrm.rings = 24; hrm.ring_segments = 8
	_halo_mat = StandardMaterial3D.new()
	_halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_halo_mat.albedo_texture = RuneTheme.load_ui_texture("res://assets/textures/vfx/vfx_noise_voronoi.png")
	_halo_mat.albedo_color = Color(0.98, 0.82, 0.34, 0.72)
	_halo_ring.mesh = hrm; _halo_ring.material_override = _halo_mat; _halo_ring.position = Vector3(0.0, 0.26, 0.15)
	_focus_node.add_child(_halo_ring)

	_focus_hero_anc = Node3D.new()
	_focus_hero_anc.position = Vector3(-0.35, 0.18, 0.45)
	_focus_hero_anc.rotation_degrees.y = 14.0
	_focus_hero_anc.scale = Vector3(1.32, 1.32, 1.32)
	_focus_node.add_child(_focus_hero_anc)

	_focus_mech_anc = Node3D.new()
	_focus_mech_anc.position = Vector3(1.38, 0.14, -1.25)
	_focus_mech_anc.rotation_degrees.y = -16.0
	_focus_mech_anc.scale = Vector3(1.12, 1.12, 1.12)
	_focus_node.add_child(_focus_mech_anc)

	_focus_pet_anc = Node3D.new()
	_focus_pet_anc.position = Vector3(-1.82, 1.24, 0.35)
	_focus_pet_anc.scale = Vector3(1.32, 1.32, 1.32)
	_focus_node.add_child(_focus_pet_anc)

	# Upgraded Textured 3D Skill Showcase VFX (Ground Crack + Slash Ring + Aura Dome + Flash Pillar)
	_vfx_root = Node3D.new()
	_vfx_root.visible = false
	_stage_root.add_child(_vfx_root)

	_vfx_crack = MeshInstance3D.new()
	var cqm := QuadMesh.new(); cqm.size = Vector2(2.6, 2.6)
	_vfx_crack_mat = StandardMaterial3D.new()
	_vfx_crack_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_vfx_crack_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_vfx_crack_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_vfx_crack_mat.albedo_texture = RuneTheme.load_ui_texture("res://assets/textures/vfx/vfx_ground_crack.png")
	_vfx_crack_mat.albedo_color = Color(1.0, 0.85, 0.35, 0.90)
	_vfx_crack.mesh = cqm; _vfx_crack.material_override = _vfx_crack_mat
	_vfx_crack.rotation_degrees.x = -90.0; _vfx_crack.position.y = 0.06
	_vfx_root.add_child(_vfx_crack)

	_vfx_ring = MeshInstance3D.new()
	var rm := CylinderMesh.new(); rm.top_radius = 1.05; rm.bottom_radius = 1.05; rm.height = 0.14; rm.radial_segments = 24
	_vfx_ring_mat = StandardMaterial3D.new()
	_vfx_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_vfx_ring_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_vfx_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_vfx_ring_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_vfx_ring_mat.albedo_texture = RuneTheme.load_ui_texture("res://assets/textures/vfx/vfx_slash_brush.png")
	_vfx_ring_mat.albedo_color = Color(1.0, 0.82, 0.32, 0.78)
	_vfx_ring.mesh = rm; _vfx_ring.material_override = _vfx_ring_mat; _vfx_ring.position.y = 0.65
	_vfx_root.add_child(_vfx_ring)

	_vfx_dome = MeshInstance3D.new()
	var dm := SphereMesh.new(); dm.radius = 1.0; dm.height = 2.0; dm.radial_segments = 16; dm.rings = 8
	_vfx_dome_mat = StandardMaterial3D.new()
	_vfx_dome_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_vfx_dome_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_vfx_dome_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_vfx_dome_mat.albedo_texture = RuneTheme.load_ui_texture("res://assets/textures/vfx/vfx_noise_voronoi.png")
	_vfx_dome_mat.albedo_color = Color(0.4, 0.9, 1.0, 0.30)
	_vfx_dome.mesh = dm; _vfx_dome.material_override = _vfx_dome_mat; _vfx_dome.position.y = 1.05
	_vfx_root.add_child(_vfx_dome)

	_vfx_pillar = MeshInstance3D.new()
	var pm := CylinderMesh.new(); pm.top_radius = 0.35; pm.bottom_radius = 0.62; pm.height = 3.2; pm.radial_segments = 14
	_vfx_pillar_mat = StandardMaterial3D.new()
	_vfx_pillar_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_vfx_pillar_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_vfx_pillar_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_vfx_pillar_mat.albedo_color = Color(1.0, 0.9, 0.5, 0.28)
	_vfx_pillar.mesh = pm; _vfx_pillar.material_override = _vfx_pillar_mat; _vfx_pillar.position.y = 1.65
	_vfx_root.add_child(_vfx_pillar)


func _rebuild_focus_rigs() -> void:
	if _focus_hero_anc == null:
		return
	for ch in _focus_hero_anc.get_children():
		ch.queue_free()
	for ch in _focus_mech_anc.get_children():
		ch.queue_free()
	for ch in _focus_pet_anc.get_children():
		ch.queue_free()
	var wid: String = str(_sel.get("weapon", "cutlass"))
	var hid: String = str(_sel.get("head", "ghost_hood"))
	var cid: String = str(_sel.get("chest", "pirate_coat"))
	var bid: String = str(_sel.get("boots", "captain_boots"))
	var pid: String = str(_sel.get("pet", "gold_firefly"))
	var mid: String = MechReg.get_mech_for_weapon(wid)
	var arch: String = RigLoader.get_hero_archetype(wid, _gender)

	_focus_hero_rig = RigLoader.build_hero_rig(arch, wid, 0, hid, cid, bid, false, false)
	if _focus_hero_rig.has("root"):
		_focus_hero_anc.add_child(_focus_hero_rig["root"] as Node3D)

	_focus_mech_rig = RigLoader.build_mech_rig(mid, 0, 0, false)
	if _focus_mech_rig.has("root"):
		_focus_mech_anc.add_child(_focus_mech_rig["root"] as Node3D)

	_focus_pet_node = RigLoader.build_pet_3d(pid)
	if _focus_pet_node != null:
		_focus_pet_anc.add_child(_focus_pet_node)
	_focus_pet_anc.visible = (_step_idx >= 4)


func _get_role_matched_id(slot: String, role_id: String) -> String:
	var target_role: String = "bruiser" if (slot == "pet" and role_id == "tank") else role_id
	for st in STEPS:
		if str(st["slot"]) == slot:
			for iid_v in (st["ids"] as Array):
				var iid: String = str(iid_v)
				var idef: Dictionary = EquipReg.get_item_def(slot, iid)
				if str(idef.get("role_id", "")) == target_role:
					return iid
			return str((st["ids"] as Array)[0])
	return ""


func _get_selected_weapon_role() -> String:
	var wdef: Dictionary = EquipReg.get_item_def("weapon", str(_sel.get("weapon", "cutlass")))
	return str(wdef.get("role_id", "assassin"))


func _get_active_weapon_idx() -> int:
	var wid: String = str(_sel.get("weapon", "cutlass"))
	var wids: Array = STEPS[0]["ids"] as Array
	for i in range(wids.size()):
		if str(wids[i]) == wid:
			return i
	return 0


func _trigger_skill_showcase(col: Color, kind: String, item_id: String = "") -> void:
	_vfx_col = col
	_vfx_kind = kind
	_vfx_dur = 0.78
	_vfx_t = _vfx_dur
	_cam_kick_t = 0.28
	_focus_atk_step = 2 if _focus_atk_step == 1 else 1
	_focus_atk_t = 0.65
	if kind == "boots":
		_focus_dash_t = 0.48
	if _vfx_root != null:
		_vfx_root.position = Vector3(-0.35, 0.18, 0.45)
		_vfx_root.visible = true
	if _callout_panel != null and _lbl_callout != null and not item_id.is_empty():
		var idef: Dictionary = EquipReg.get_item_def(kind, item_id)
		var k_lbl: String = "[C] " if kind == "chest" else ("[Space] " if kind == "boots" else ("[Passive] " if kind == "head" else "★ "))
		_lbl_callout.text = QuestReg.adapt_text_for_platform("◈ %s%s" % [k_lbl, str(idef.get("name_th", item_id))], _is_mobile)
		_lbl_callout.add_theme_color_override("font_color", col.lightened(0.35))
		_callout_panel.add_theme_stylebox_override("panel", RuneTheme.make_plate(Color(0.05, 0.08, 0.13, 0.90), col, 2, 8, 12, 4, 8))
		_callout_panel.visible = true
		_callout_t = 1.25
		JuiceFX.pop_open_modal(_callout_panel, 0.16)
	var muted_now: bool = (_combat != null and _combat.combat_audio != null and _combat.combat_audio.muted)
	JuiceFX.play_item_sfx(root_ctrl, item_id, kind, muted_now)


func _on_stage_gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and _step_idx > 0:
			var sl: String = str(STEPS[_step_idx]["slot"])
			var iid: String = str(_sel.get(sl, ""))
			var idef: Dictionary = EquipReg.get_item_def(sl, iid)
			var rcol: Color = ROLE_COLORS.get(str(idef.get("role_id", "bruiser")), COL_GOLD) as Color
			_trigger_skill_showcase(rcol, sl, iid)


func _set_gender(g: String) -> void:
	var ng: String = "f" if g == "f" else "m"
	_gender = ng
	if _preview_only and _combat != null:
		_combat.set_hero_gender(_gender)
	if _step_idx > 0 and _stage_built:
		_rebuild_focus_rigs()
		var sl: String = str(STEPS[_step_idx]["slot"])
		var iid: String = str(_sel.get(sl, ""))
		var idef: Dictionary = EquipReg.get_item_def(sl, iid)
		_trigger_skill_showcase(ROLE_COLORS.get(str(idef.get("role_id", "assassin")), COL_GOLD) as Color, sl, iid)
	else:
		var muted_now: bool = (_combat != null and _combat.combat_audio != null and _combat.combat_audio.muted)
		JuiceFX.play_item_sfx(root_ctrl, "head", "head", muted_now)
	_refresh_ui()


func _select_item_for_current_step(item_id: String) -> void:
	var sl: String = str(STEPS[_step_idx]["slot"])
	_sel[sl] = item_id
	if _step_idx > 0:
		_rebuild_focus_rigs()
		var idef: Dictionary = EquipReg.get_item_def(sl, item_id)
		var rcol: Color = ROLE_COLORS.get(str(idef.get("role_id", "bruiser")), COL_GOLD) as Color
		_trigger_skill_showcase(rcol, sl, item_id)
	_refresh_ui()


func _go_step(idx: int) -> void:
	_step_idx = clampi(idx, 0, STEPS.size() - 1)
	var is_step1: bool = (_step_idx == 0)
	if _banner_stage != null:
		_banner_stage.visible = is_step1
	if _stage_frame != null:
		_stage_frame.visible = not is_step1
	if _detail_panel != null:
		_detail_panel.visible = not is_step1
	if _cards_hb != null:
		_cards_hb.visible = not is_step1
	if _act_hb != null:
		_act_hb.visible = not is_step1
	if _btn_hdr_male != null:
		_btn_hdr_male.visible = not is_step1
	if _btn_hdr_female != null:
		_btn_hdr_female.visible = not is_step1

	if is_step1:
		if _sub_vp != null:
			_sub_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		if not _focus_hero_rig.is_empty():
			RigLoader.set_rig_active(_focus_hero_rig, false)
		if not _focus_mech_rig.is_empty():
			RigLoader.set_rig_active(_focus_mech_rig, false)
		var wi: int = _get_active_weapon_idx()
		_animate_banner_focus(wi, false)
		if _banner_clicked:
			_show_gender_popup_under_banner(wi, false)
	else:
		_ensure_3d_stage_built()
		if _sub_vp != null:
			_sub_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		_rebuild_focus_rigs()
		var sl: String = str(STEPS[_step_idx]["slot"])
		var iid: String = str(_sel.get(sl, ""))
		var idef: Dictionary = EquipReg.get_item_def(sl, iid)
		var rcol: Color = ROLE_COLORS.get(str(idef.get("role_id", "bruiser")), COL_GOLD) as Color
		_trigger_skill_showcase(rcol, sl, iid)
	_refresh_ui()


func _quick_start_with_recommended() -> void:
	## 1-Tap Quick-Start from Step 1: equips the full recommended 5-piece set for the chosen class & enters Camp immediately!
	var cur_w: String = str(_sel.get("weapon", "cutlass"))
	var rec: Dictionary = EquipReg.get_class_starter_loadout(cur_w)
	for k in rec.keys():
		_sel[k] = rec[k]
	var muted_now: bool = (_combat != null and _combat.combat_audio != null and _combat.combat_audio.muted)
	JuiceFX.play_item_sfx(root_ctrl, "confirm", "confirm", muted_now)
	if _on_confirm.is_valid():
		_on_confirm.call(false, _gender, _sel.duplicate())
	set_open(false)


func _on_next_or_confirm_pressed() -> void:
	if _preview_only:
		if _combat != null:
			_combat.set_hero_gender(_gender)
		if _on_confirm.is_valid():
			_on_confirm.call(true, _gender, _sel.duplicate())
		set_open(false)
		return
	if _step_idx < STEPS.size() - 1:
		_go_step(_step_idx + 1)
		return
	var muted_now: bool = (_combat != null and _combat.combat_audio != null and _combat.combat_audio.muted)
	JuiceFX.play_item_sfx(root_ctrl, "confirm", "confirm", muted_now)
	if _on_confirm.is_valid():
		_on_confirm.call(false, _gender, _sel.duplicate())
	set_open(false)


func _refresh_ui() -> void:
	var st: Dictionary = STEPS[_step_idx]
	var sl: String = str(st["slot"])
	var w_role: String = _get_selected_weapon_role()
	var w_role_th: String = str(ROLE_NAMES_TH.get(w_role, ""))
	var cur_id: String = str(_sel.get(sl, ""))

	if _lbl_step_title != null:
		var pre: String = "[ดูโชว์ 5 สาย & เปลี่ยนเพศ] " if _preview_only else "◈ "
		_lbl_step_title.text = QuestReg.adapt_text_for_platform(pre + str(st["title"]), _is_mobile)
	if _lbl_mint_tip != null:
		_lbl_mint_tip.text = QuestReg.adapt_text_for_platform(str(st["mint_tip"]), _is_mobile)
	if _lbl_stage_hint != null:
		_lbl_stage_hint.text = "แตะที่ตัวละครเพื่อลองปล่อยสกิล & ดูสีชุดสด!" if _is_mobile else "คลิกที่ตัวละครเพื่อลองปล่อยสกิล & ดูสีชุดสด!"

	var is_m: bool = (_gender == "m")
	for pair_g in [[_btn_hdr_male, _btn_hdr_female], [_btn_pop_male, _btn_pop_female]]:
		var bm: Button = pair_g[0] as Button
		var bf: Button = pair_g[1] as Button
		if bm != null:
			RuneTheme.make_btn_styles(bm, Color(0.14, 0.36, 0.56, 0.98) if is_m else Color(0.08, 0.12, 0.16, 0.90), Color(0.46, 0.92, 1.0) if is_m else Color(0.32, 0.42, 0.50), 3 if is_m else 1, 7, 10, 4)
		if bf != null:
			RuneTheme.make_btn_styles(bf, Color(0.48, 0.16, 0.38, 0.98) if not is_m else Color(0.08, 0.12, 0.16, 0.90), Color(1.00, 0.62, 0.86) if not is_m else Color(0.32, 0.42, 0.50), 3 if not is_m else 1, 7, 10, 4)

	if _btn_pop_go != null:
		var g_s: String = "หญิง" if not is_m else "ชาย"
		_btn_pop_go.text = ("» ดูร่าง %s 3D (2/5)" % g_s) if _preview_only else ("» แต่งชุดร่าง%s (2/5)" % g_s)
	if _btn_pop_quickstart != null:
		_btn_pop_quickstart.visible = not _preview_only

	for pi in range(_step_pills.size()):
		var act_p: bool = (pi == _step_idx)
		var done_p: bool = (pi < _step_idx)
		var pbg: Color = Color(0.22, 0.28, 0.14, 0.98) if act_p else (Color(0.08, 0.22, 0.16, 0.92) if done_p else Color(0.08, 0.11, 0.16, 0.88))
		var pbdr: Color = COL_GOLD if act_p else (RuneTheme.COL_EMERALD if done_p else Color(0.30, 0.40, 0.52))
		RuneTheme.make_btn_styles(_step_pills[pi], pbg, pbdr, 2 if act_p else 1, 6, 6, 3)

	if _step_idx == 0:
		return

	# Steps 2-5 Detail Strip + 5 Vivid Item Cards
	var idef: Dictionary = EquipReg.get_item_def(sl, cur_id)
	var ir_id: String = str(idef.get("role_id", "bruiser"))
	var rcol: Color = ROLE_COLORS.get(ir_id, COL_GOLD) as Color
	var is_rec: bool = (ir_id == w_role or (sl == "pet" and w_role == "tank" and ir_id == "bruiser"))
	if _lbl_detail_name != null:
		var rec_tag: String = "  ★ ตรงสายแนะนำ (%s)!" % w_role_th if is_rec else "  · ผสมข้ามสายอิสระ (%s)" % str(ROLE_NAMES_TH.get(ir_id, ""))
		_lbl_detail_name.text = "◈ %s%s" % [str(idef.get("name_th", cur_id)), rec_tag]
		_lbl_detail_name.add_theme_color_override("font_color", COL_GOLD if is_rec else rcol.lightened(0.32))
	if _lbl_detail_desc != null:
		var wd_txt: String = str(idef.get("desc_th", idef.get("short_stat_th", "")))
		var sel_w_ranged: bool = bool(EquipReg.get_item_def("weapon", str(_sel.get("weapon", "steam_rifle"))).get("is_ranged", false))
		if sl == "chest" and sel_w_ranged and cur_id in ["brass_plate", "bastion_cuirass"]:
			wd_txt += "\n[!] คำเตือนสายยิงไกล: สวมเกราะหนักนี้จะโดนลดดาเมจ -20% และความเร็ว -8%"
		_lbl_detail_desc.text = wd_txt

	for ch in _cards_hb.get_children():
		ch.queue_free()
	_card_btns.clear()
	var ids: Array = st["ids"] as Array
	var fs_card: int = int(round((11.0 if _is_mobile else 13.0) * _font_scale))
	var card_h: float = 44.0 if _is_mobile else 56.0
	for iid_v in ids:
		var iid: String = str(iid_v)
		var cdef: Dictionary = EquipReg.get_item_def(sl, iid)
		var cr_id: String = str(cdef.get("role_id", "bruiser"))
		var ccol: Color = ROLE_COLORS.get(cr_id, COL_GOLD) as Color
		var is_sel_c: bool = (iid == cur_id)
		var is_rec_c: bool = (cr_id == w_role or (sl == "pet" and w_role == "tank" and cr_id == "bruiser"))

		var btn := Button.new()
		btn.focus_mode = Control.FOCUS_NONE
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, card_h)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.clip_text = true
		btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		btn.icon = SkillIcons.get_skill_icon(str(ITEM_ICONS.get(iid, "na_cutlass")))
		btn.expand_icon = true
		var sname: String = str(SHORT_NAMES.get(iid, iid))
		var sub_tag: String = "★ ตรงสายแนะนำ" if is_rec_c else str(ROLE_NAMES_TH.get(cr_id, ""))
		btn.text = "%s\n%s" % [sname, sub_tag]
		btn.add_theme_font_size_override("font_size", fs_card)
		btn.add_theme_color_override("font_color", Color.WHITE if is_sel_c else (Color(1.0, 0.94, 0.62) if is_rec_c else RuneTheme.COL_IVORY))
		var bg_c: Color = ccol.darkened(0.28) if is_sel_c else ccol.darkened(0.66)
		var bdr_c: Color = Color.WHITE if is_sel_c else (COL_GOLD if is_rec_c else ccol.lightened(0.10))
		RuneTheme.make_btn_styles(btn, bg_c, bdr_c, 3 if (is_sel_c or is_rec_c) else 2, 8, 8, 4)
		var cap_id: String = iid
		btn.pressed.connect(func() -> void:
			_select_item_for_current_step(cap_id)
			JuiceFX.spring_tap(btn)
		)
		_cards_hb.add_child(btn)
		_card_btns.append({"id": iid, "btn": btn})

	if _btn_back != null:
		_btn_back.visible = (_step_idx > 0)
	if _btn_next != null:
		if _preview_only:
			var g_lbl: String = "หญิง" if _gender == "f" else "ชาย"
			_btn_next.text = "★ บันทึกเพศ [%s] & กลับแคมป์" % g_lbl
			RuneTheme.make_btn_styles(_btn_next, Color(0.14, 0.34, 0.24, 0.98), COL_GOLD, 2, 8, 14, 6)
		elif _step_idx < STEPS.size() - 1:
			var nxt_short: String = str(STEPS[_step_idx + 1]["short"])
			_btn_next.text = "» ถัดไป: %s (%d/5)" % [nxt_short, _step_idx + 2]
			RuneTheme.make_btn_styles(_btn_next, Color(0.12, 0.34, 0.24, 0.98), RuneTheme.COL_EMERALD, 2, 8, 14, 6)
		else:
			_btn_next.text = "★ ยืนยันรับชุดผจญภัย 5 ชิ้นนี้!"
			RuneTheme.make_btn_styles(_btn_next, Color(0.42, 0.28, 0.06, 0.98), COL_GOLD, 3, 8, 14, 6)

	if _spot_light != null:
		_spot_light.light_color = rcol.lerp(Color.WHITE, 0.45)
	if _focus_ped_mat != null:
		_focus_ped_mat.emission = rcol
	if _halo_mat != null:
		_halo_mat.albedo_color = Color(rcol.r, rcol.g, rcol.b, 0.78)


func set_open(open: bool, preview_only: bool = false) -> void:
	if root_ctrl == null:
		return
	root_ctrl.visible = open
	if open:
		_preview_only = preview_only
		_banner_clicked = false
		if _gender_popup != null:
			_gender_popup.visible = false
		if _combat != null:
			_gender = _combat.hero_gender
			for sl in ["weapon", "head", "chest", "boots", "pet"]:
				_sel[sl] = str(_combat.equipped_gear.get(sl, _sel[sl]))
		# Reload any newly generated banner/portrait textures seamlessly!
		for ent in _banner_entries:
			var art_tr: TextureRect = ent["art"] as TextureRect
			if art_tr != null and art_tr.texture == null:
				art_tr.texture = RuneTheme.load_ui_texture(str(BANNER_PATHS.get(str(ent["wid"]), "")))
		if _mint_portrait_box != null:
			var mtr: TextureRect = _mint_portrait_box.get_node_or_null("PortraitTex") as TextureRect
			if mtr != null and mtr.texture == null:
				mtr.texture = RuneTheme.load_ui_texture(MINT_PORTRAIT)
		if _btn_close != null:
			_btn_close.visible = true
			_btn_close.text = "× ปิด" if _preview_only else "× ไว้ก่อน"
		_go_step(0)
		sync_layout(_is_mobile, _font_scale, _safe_insets)
		# Immediately show contextual Male/Female tray under current banner so players see how to proceed on first glance!
		var init_bi: int = 0
		var init_wid: String = str(_sel.get("weapon", "cutlass"))
		for bi in range(_banner_entries.size()):
			if str(_banner_entries[bi]["wid"]) == init_wid:
				init_bi = bi
				break
		_show_gender_popup_under_banner(init_bi, false)
		JuiceFX.pop_open_modal(root_ctrl, 0.20)
	else:
		if _sub_vp != null:
			_sub_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		# Stop both 23-bone preview AnimationPlayers so closed Starter Wizard consumes ZERO CPU during gameplay!
		if not _focus_hero_rig.is_empty():
			RigLoader.set_rig_active(_focus_hero_rig, false)
		if not _focus_mech_rig.is_empty():
			RigLoader.set_rig_active(_focus_mech_rig, false)
		# Release all 5 large full-bleed class banners from UI & RuneTheme cache (~25-30 MB VRAM freed during gameplay!)
		for ent_cl in _banner_entries:
			var art_cl: TextureRect = ent_cl.get("art") as TextureRect
			if art_cl != null:
				art_cl.texture = null
			RuneTheme.evict_ui_texture(str(BANNER_PATHS.get(str(ent_cl.get("wid", "")), "")))
		if _on_closed.is_valid():
			_on_closed.call()


func is_open() -> bool:
	return root_ctrl != null and root_ctrl.visible


func sync_layout(is_mobile: bool, font_scale: float, safe_ins: Dictionary = {}) -> void:
	_is_mobile = is_mobile
	_font_scale = clampf(font_scale, 1.0, 1.25)
	if not safe_ins.is_empty():
		_safe_insets = safe_ins.duplicate()
	if _main_margin != null:
		var sl: int = int(float(_safe_insets.get("left", 0.0)))
		var sr: int = int(float(_safe_insets.get("right", 0.0)))
		var st: int = int(float(_safe_insets.get("top", 0.0)))
		var sb_i: int = int(float(_safe_insets.get("bottom", 0.0)))
		_main_margin.add_theme_constant_override("margin_left", (6 if is_mobile else 16) + sl)
		_main_margin.add_theme_constant_override("margin_right", (6 if is_mobile else 16) + sr)
		_main_margin.add_theme_constant_override("margin_top", (4 if is_mobile else 8) + st)
		_main_margin.add_theme_constant_override("margin_bottom", (4 if is_mobile else 8) + sb_i)
	if _mint_portrait_box != null:
		var psz: float = 32.0 if is_mobile else 44.0
		_mint_portrait_box.custom_minimum_size = Vector2(psz, psz)
	for pi in range(_step_pills.size()):
		_step_pills[pi].custom_minimum_size = Vector2(44 if is_mobile else 64, 24 if is_mobile else 28)
	var m_mult: float = 0.84 if is_mobile else 1.0
	for pair in _all_scaled:
		var c: Control = pair[0] as Control
		var bfs: int = int(pair[1])
		if c != null and is_instance_valid(c):
			c.add_theme_font_size_override("font_size", maxi(10, int(round(float(bfs) * _font_scale * m_mult))))
	if _btn_pop_male != null:
		_btn_pop_male.custom_minimum_size = Vector2(96 if is_mobile else 124, 34 if is_mobile else 40)
	if _btn_pop_female != null:
		_btn_pop_female.custom_minimum_size = Vector2(96 if is_mobile else 124, 34 if is_mobile else 40)
	if _btn_pop_go != null:
		_btn_pop_go.custom_minimum_size = Vector2(142 if is_mobile else 184, 34 if is_mobile else 40)
	if _btn_pop_quickstart != null:
		_btn_pop_quickstart.custom_minimum_size = Vector2(158 if is_mobile else 190, 34 if is_mobile else 40)
	if _btn_next != null:
		_btn_next.custom_minimum_size = Vector2(200 if is_mobile else 270, 32 if is_mobile else 40)
	if _btn_back != null:
		_btn_back.custom_minimum_size = Vector2(94 if is_mobile else 132, 32 if is_mobile else 40)
	if root_ctrl != null and root_ctrl.visible:
		if _step_idx == 0:
			var wi: int = _get_active_weapon_idx()
			_animate_banner_focus(wi, false)
			if _gender_popup != null and _gender_popup.visible:
				_position_gender_popup_deferred.call_deferred(wi, false)
		_refresh_ui()


func tick(dt: float) -> void:
	if not is_open():
		return
	_time_acc += dt
	if _step_idx == 0:
		if _gender_popup != null and _gender_popup.visible and _popup_sel_idx >= 0 and _popup_sel_idx < _banner_entries.size() and root_ctrl != null and root_ctrl.get_viewport() != null:
			var cur_w: float = root_ctrl.get_viewport().get_visible_rect().size.x
			if absf(cur_w - _last_popup_vp_w) > 1.0:
				_last_popup_vp_w = cur_w
				_position_gender_popup_deferred(_popup_sel_idx, false)
		return
	if not _stage_built:
		return

	_focus_atk_t = maxf(0.0, _focus_atk_t - dt)
	_focus_dash_t = maxf(0.0, _focus_dash_t - dt)
	var wid: String = str(_sel.get("weapon", "cutlass"))
	var mid: String = MechReg.get_mech_for_weapon(wid)

	if _halo_ring != null:
		_halo_ring.rotation.y += dt * 0.95
		_halo_ring.position.y = 0.25 + sin(_time_acc * 2.6) * 0.04

	if _cam != null:
		if _cam_kick_t > 0.0:
			_cam_kick_t = maxf(0.0, _cam_kick_t - dt)
			var ku: float = sin(clampf(_cam_kick_t / 0.28, 0.0, 1.0) * PI)
			_cam.fov = _cam_base_fov - ku * 2.6
			_cam.position.x = sin(_time_acc * 58.0) * 0.04 * ku
		else:
			_cam.fov = lerpf(_cam.fov, _cam_base_fov, minf(1.0, dt * 10.0))
			_cam.position.x = lerpf(_cam.position.x, 0.0, minf(1.0, dt * 10.0))

	if _callout_panel != null and _callout_panel.visible:
		_callout_t -= dt
		if _callout_t <= 0.0:
			_callout_panel.visible = false
		elif _callout_t < 0.30:
			_callout_panel.modulate.a = clampf(_callout_t / 0.30, 0.0, 1.0)

	if _focus_hero_anc != null:
		var d_u: float = sin((1.0 - clampf(_focus_dash_t / 0.48, 0.0, 1.0)) * PI) if _focus_dash_t > 0.01 else 0.0
		_focus_hero_anc.position.z = 0.45 + d_u * 0.55
		_focus_hero_anc.position.y = 0.18 + d_u * 0.24
		_focus_hero_anc.rotation_degrees.y = 14.0 + sin(_time_acc * 1.10) * 9.0
	if not _focus_hero_rig.is_empty():
		RigLoader.animate_unit_rig(_focus_hero_rig, _time_acc, {
			"weapon_id": wid, "in_mech": false, "mech_id": "", "alive": true,
			"is_moving": (_focus_dash_t > 0.05), "atk_t": _focus_atk_t, "atk_dur": 0.65, "atk_step": _focus_atk_step,
		})
	if not _focus_mech_rig.is_empty():
		RigLoader.animate_unit_rig(_focus_mech_rig, _time_acc * 0.9, {
			"weapon_id": wid, "in_mech": true, "mech_id": mid, "alive": true,
			"is_moving": false, "atk_t": _focus_atk_t * 0.75, "atk_dur": 0.65, "atk_step": 1,
		})
	if _focus_pet_anc != null and _focus_pet_anc.visible:
		_focus_pet_anc.position.y = 1.24 + sin(_time_acc * 3.4) * 0.16
		_focus_pet_anc.rotation_degrees.y = 28.0 + sin(_time_acc * 2.0) * 18.0

	if _vfx_t > 0.0 and _vfx_root != null:
		_vfx_t = maxf(0.0, _vfx_t - dt)
		var u: float = 1.0 - clampf(_vfx_t / maxf(0.05, _vfx_dur), 0.0, 1.0)
		var fade: float = clampf(1.0 - u, 0.0, 1.0)
		var c_sc: float = 0.55 + u * 1.25
		_vfx_crack.scale = Vector3(c_sc, c_sc, 1.0)
		_vfx_crack_mat.albedo_color = Color(_vfx_col.r, _vfx_col.g, _vfx_col.b, fade * 0.90)
		var r_sc: float = 0.55 + u * 2.10
		_vfx_ring.scale = Vector3(r_sc, 1.0 + u * 0.6, r_sc)
		_vfx_ring.rotation.y += dt * 7.5
		_vfx_ring_mat.albedo_color = Color(_vfx_col.r, _vfx_col.g, _vfx_col.b, fade * 0.85)
		var show_dome: bool = (_vfx_kind in ["head", "chest", "pet"])
		_vfx_dome.visible = show_dome
		if show_dome:
			var d_sc: float = 0.65 + sin(u * PI) * 0.76
			_vfx_dome.scale = Vector3(d_sc, d_sc, d_sc)
			_vfx_dome.rotation.y -= dt * 3.2
			_vfx_dome_mat.albedo_color = Color(_vfx_col.r, _vfx_col.g, _vfx_col.b, fade * 0.36)
		var p_sc: float = 0.55 + u * 0.95
		_vfx_pillar.scale = Vector3(p_sc, 1.0 + u * 0.45, p_sc)
		_vfx_pillar_mat.albedo_color = Color(_vfx_col.r, _vfx_col.g, _vfx_col.b, fade * 0.34)
		if _vfx_light != null:
			_vfx_light.position = _vfx_root.position + Vector3(0.0, 1.25, 0.55)
			_vfx_light.light_color = _vfx_col
			_vfx_light.light_energy = fade * 5.0
		if _vfx_t <= 0.0:
			_vfx_root.visible = false
			if _vfx_light != null:
				_vfx_light.light_energy = 0.0
