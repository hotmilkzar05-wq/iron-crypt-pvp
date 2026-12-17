class_name PlaytestLobbyUI
extends RefCounted
## IRON CRYPT — Full-Screen 2-Step Wizard PvP Playtest Lobby with Crisp Weapon/Mech/Gear Icons!
## - Step 1: 5 LARGE Weapon & Mech Class Cards with crisp icons (click any weapon -> advances to Step 2!).
## - Step 2: BIG Mix & Match Gear Picker (5 Hats, 5 Chests, 5 Boots) — EVERY piece has its own custom icon + back button!
## - Big, clean, zero-emoji-tofu layout sized generously for BOTH PC (1280x720+) and Mobile (iPhone 8 667x375)!

const EquipReg := preload("res://scripts/data/equipment_registry.gd")
const MechReg := preload("res://scripts/data/mech_registry.gd")
const SkillIcons := preload("res://scripts/ui/skill_icon_atlas.gd")

const WEAPON_IDS: Array[String] = ["cutlass", "brass_hammer", "harpoon", "steam_rifle", "tide_staff"]
const HEAD_IDS: Array[String] = ["ghost_hood", "ironclad_helm", "captain_hat", "steam_goggles", "medic_tricorne"]
const CHEST_IDS: Array[String] = ["pirate_coat", "bastion_cuirass", "brass_plate", "talisman_robe", "herbal_coat"]
const BOOTS_IDS: Array[String] = ["captain_boots", "iron_anchor_boots", "wave_boots", "gear_boots", "medic_stride_boots"]

const WEAPON_META: Dictionary = {
	"cutlass":      {"lbl": "ดาบคู่",   "sub": "Assassin",  "icon": "na_cutlass",      "m_icon": "na_mech_blade",   "col": Color(1.00, 0.40, 0.34)},
	"brass_hammer": {"lbl": "ค้อนยักษ์", "sub": "Tank",      "icon": "na_brass_hammer", "m_icon": "na_mech_clanker", "col": Color(1.00, 0.76, 0.26)},
	"harpoon":      {"lbl": "เคียวโซ่",  "sub": "Hook",      "icon": "na_harpoon",      "m_icon": "na_mech_ranger",  "col": Color(0.76, 0.48, 1.00)},
	"steam_rifle":  {"lbl": "ปืนยาว",    "sub": "Marksman",  "icon": "na_steam_rifle",  "m_icon": "na_mech_plasma",  "col": Color(0.32, 0.86, 1.00)},
	"tide_staff":   {"lbl": "คทาเวท",   "sub": "Mage/Heal", "icon": "na_tide_staff",   "m_icon": "na_mech_orb",     "col": Color(0.32, 0.96, 0.58)},
}

const GEAR_ICONS: Dictionary = {
	"ghost_hood":         "head_vanish",
	"ironclad_helm":      "head_ironclad",
	"captain_hat":        "head_shield",
	"steam_goggles":      "head_focus",
	"medic_tricorne":     "head_medic",
	"pirate_coat":        "chest_lifesteal",
	"bastion_cuirass":    "chest_bastion",
	"brass_plate":        "chest_fortress",
	"talisman_robe":      "chest_frenzy",
	"herbal_coat":        "chest_heal_zone",
	"captain_boots":      "boot_dash",
	"iron_anchor_boots":  "buff_bastion",
	"wave_boots":         "boot_heal",
	"gear_boots":         "boot_smoke",
	"medic_stride_boots": "boot_medic_stride",
}


static func _sb(bg: Color, bd: Color, bw: int = 2, r: int = 12) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = bd
	s.set_border_width_all(bw)
	s.set_corner_radius_all(r)
	return s


static func _is_in_app_browser() -> bool:
	if not OS.has_feature("web"):
		return false
	return bool(JavaScriptBridge.eval("/Line\\/|FBAN|FBAV|Instagram|MicroMessenger|TikTok|BytedanceWebview|Musical_ly|Zalo|Discord|Twitter/i.test(navigator.userAgent)", true))


static func build_lobby(
	ui_layer: CanvasLayer,
	is_pc: bool,
	init_loadout: Dictionary,
	init_name: String,
	on_enter_pvp: Callable,
	on_watch_bots: Callable,
	on_open_settings: Callable,
	on_open_pc_keys: Callable,
	on_loadout_changed: Callable,
	on_leveling_soon: Callable
) -> Dictionary:
	var bg := ColorRect.new()
	bg.name = "PlaytestLobbyRoot"
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.03, 0.04, 0.08, 0.92)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	ui_layer.add_child(bg)

	var is_mob: bool = not is_pc

	# Full-Area Responsive Lobby Container (fills ~96% of screen cleanly on PC & Mobile with PINNED Sticky Start Footer!)
	var outer_mg := MarginContainer.new()
	outer_mg.set_anchors_preset(Control.PRESET_FULL_RECT)
	outer_mg.add_theme_constant_override("margin_left", 8 if is_mob else 16)
	outer_mg.add_theme_constant_override("margin_right", 8 if is_mob else 16)
	outer_mg.add_theme_constant_override("margin_top", 6 if is_mob else 12)
	outer_mg.add_theme_constant_override("margin_bottom", 6 if is_mob else 12)
	bg.add_child(outer_mg)

	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", _sb(Color(0.06, 0.07, 0.14, 0.98), Color(0.96, 0.78, 0.30), 3, 14 if is_mob else 18))
	outer_mg.add_child(card)

	var card_vb := VBoxContainer.new()
	card_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card_vb.add_theme_constant_override("separation", 0)
	card.add_child(card_vb)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	card_vb.add_child(scroll)

	var mg := MarginContainer.new()
	mg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mg.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mg.add_theme_constant_override("margin_left", 10 if is_mob else 20)
	mg.add_theme_constant_override("margin_right", 10 if is_mob else 20)
	mg.add_theme_constant_override("margin_top", 8 if is_mob else 14)
	mg.add_theme_constant_override("margin_bottom", 8 if is_mob else 12)
	scroll.add_child(mg)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 6 if is_mob else 10)
	mg.add_child(vb)

	# === TOP HEADER: Clear Playtest Title + Live Online Count ===
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8 if is_mob else 10)
	vb.add_child(hdr)

	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_box.add_theme_constant_override("separation", 2)
	hdr.add_child(title_box)

	var lbl_title := Label.new()
	lbl_title.text = "หุ่นเหล็กไหล (WATER IRON) · PVP 10v10"
	lbl_title.add_theme_font_size_override("font_size", 20 if is_mob else 26)
	lbl_title.add_theme_color_override("font_color", Color(1.0, 0.90, 0.38))
	title_box.add_child(lbl_title)

	var online_pill := PanelContainer.new()
	online_pill.add_theme_stylebox_override("panel", _sb(Color(0.06, 0.14, 0.10, 0.96), Color(0.32, 0.92, 0.56), 2, 10))
	hdr.add_child(online_pill)
	var om := MarginContainer.new()
	om.add_theme_constant_override("margin_left", 10 if is_mob else 14); om.add_theme_constant_override("margin_right", 10 if is_mob else 14)
	om.add_theme_constant_override("margin_top", 5 if is_mob else 7); om.add_theme_constant_override("margin_bottom", 5 if is_mob else 7)
	online_pill.add_child(om)
	var lbl_online := Label.new()
	lbl_online.text = "ออนไลน์ 1 คน"
	lbl_online.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl_online.add_theme_font_size_override("font_size", 15 if is_mob else 17)
	lbl_online.add_theme_color_override("font_color", Color(0.46, 1.0, 0.66))
	om.add_child(lbl_online)

	if _is_in_app_browser():
		var warn := PanelContainer.new()
		warn.add_theme_stylebox_override("panel", _sb(Color(0.32, 0.10, 0.08, 0.96), Color(1.0, 0.45, 0.30), 2, 10))
		var wl := Label.new()
		wl.text = "[!] แนะนำกดมุมขวาเลือก 'เปิดใน Safari / Chrome' เพื่อความลื่น!"
		wl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		wl.add_theme_font_size_override("font_size", 15)
		wl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.72))
		warn.add_child(wl)
		vb.add_child(warn)

	# === NICKNAME & SETTINGS BAR ===
	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 8 if is_mob else 10)
	vb.add_child(top_bar)

	var lbl_nm := Label.new()
	lbl_nm.text = "ชื่อ:"
	lbl_nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl_nm.add_theme_font_size_override("font_size", 16 if is_mob else 18)
	lbl_nm.add_theme_color_override("font_color", Color(1.0, 0.90, 0.44))
	top_bar.add_child(lbl_nm)

	var inp_name := LineEdit.new()
	inp_name.text = init_name
	inp_name.max_length = 16
	inp_name.placeholder_text = "ชื่อผู้เล่น"
	inp_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inp_name.custom_minimum_size = Vector2(120, 38 if is_mob else 46)
	inp_name.add_theme_font_size_override("font_size", 16 if is_mob else 18)
	top_bar.add_child(inp_name)

	if is_mob and OS.has_feature("web"):
		# Native mobile prompt avoids Godot Web virtual keyboard bugs & iOS Safari canvas viewport zoom/scroll lock!
		inp_name.editable = false
		var open_mob_prompt: Callable = func():
			var cur_js: String = JSON.stringify(inp_name.text)
			var ans: Variant = JavaScriptBridge.eval("window.prompt('ตั้งชื่อผู้เล่น (ไม่เกิน 16 ตัวอักษร):', %s)" % cur_js, true)
			if ans != null and typeof(ans) == TYPE_STRING:
				var cl: String = str(ans).strip_edges().substr(0, 16)
				if not cl.is_empty():
					inp_name.text = cl
		inp_name.gui_input.connect(func(ev: InputEvent):
			if (ev is InputEventScreenTouch and (ev as InputEventScreenTouch).pressed) or (ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT):
				open_mob_prompt.call()
		)
		var btn_edit_nm := Button.new()
		btn_edit_nm.text = "แก้ชื่อ"
		btn_edit_nm.focus_mode = Control.FOCUS_NONE
		btn_edit_nm.custom_minimum_size = Vector2(78, 38)
		btn_edit_nm.add_theme_font_size_override("font_size", 15)
		btn_edit_nm.add_theme_color_override("font_color", Color(1.0, 0.94, 0.62))
		btn_edit_nm.add_theme_stylebox_override("normal", _sb(Color(0.16, 0.14, 0.24, 0.96), Color(1.0, 0.82, 0.34), 2, 10))
		btn_edit_nm.pressed.connect(open_mob_prompt)
		top_bar.add_child(btn_edit_nm)

	var btn_cfg := Button.new()
	btn_cfg.text = "ตั้งค่า"
	btn_cfg.focus_mode = Control.FOCUS_NONE
	btn_cfg.custom_minimum_size = Vector2(104 if is_mob else 132, 38 if is_mob else 46)
	btn_cfg.add_theme_font_size_override("font_size", 16 if is_mob else 17)
	btn_cfg.add_theme_stylebox_override("normal", _sb(Color(0.11, 0.15, 0.26, 0.96), Color(0.46, 0.78, 1.0), 2, 10))
	btn_cfg.pressed.connect(on_open_settings)
	top_bar.add_child(btn_cfg)

	var btn_pck := Button.new()
	btn_pck.text = "ปุ่ม PC"
	btn_pck.focus_mode = Control.FOCUS_NONE
	btn_pck.custom_minimum_size = Vector2(104 if is_mob else 118, 38 if is_mob else 46)
	btn_pck.add_theme_font_size_override("font_size", 16 if is_mob else 17)
	btn_pck.add_theme_stylebox_override("normal", _sb(Color(0.15, 0.12, 0.26, 0.96), Color(0.84, 0.62, 1.0), 2, 10))
	btn_pck.pressed.connect(on_open_pc_keys)
	btn_pck.visible = is_pc
	top_bar.add_child(btn_pck)

	var state: Dictionary = {
		"weapon": str(init_loadout.get("weapon", "cutlass")),
		"head": str(init_loadout.get("head", "ghost_hood")),
		"chest": str(init_loadout.get("chest", "pirate_coat")),
		"boots": str(init_loadout.get("boots", "captain_boots")),
		"pet": str(init_loadout.get("pet", "clockwork_parrot")),
		"gender": str(init_loadout.get("gender", "m")),
	}
	var btn_groups: Dictionary = {"weapon": {}, "head": {}, "chest": {}, "boots": {}}

	# Male / Female Character Gender Toggle right in Lobby Top Bar (clean 2-pill switcher!)
	var btn_gen_m := Button.new()
	btn_gen_m.text = "ชาย"
	btn_gen_m.focus_mode = Control.FOCUS_NONE
	btn_gen_m.custom_minimum_size = Vector2(56 if is_mob else 68, 38 if is_mob else 46)
	btn_gen_m.add_theme_font_size_override("font_size", 15 if is_mob else 17)
	top_bar.add_child(btn_gen_m)

	var btn_gen_f := Button.new()
	btn_gen_f.text = "หญิง"
	btn_gen_f.focus_mode = Control.FOCUS_NONE
	btn_gen_f.custom_minimum_size = Vector2(56 if is_mob else 68, 38 if is_mob else 46)
	btn_gen_f.add_theme_font_size_override("font_size", 15 if is_mob else 17)
	top_bar.add_child(btn_gen_f)

	# === TWO WIZARD PAGES ===
	var page_weapons := VBoxContainer.new()
	page_weapons.name = "Step1WeaponsPage"
	page_weapons.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page_weapons.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page_weapons.add_theme_constant_override("separation", 12)
	vb.add_child(page_weapons)

	var page_gear := VBoxContainer.new()
	page_gear.name = "Step2GearPage"
	page_gear.visible = false
	page_gear.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page_gear.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page_gear.add_theme_constant_override("separation", 10)
	vb.add_child(page_gear)

	# Dynamic references updated by refresh_ui
	var step2_w_icon := TextureRect.new()
	var step2_m_icon := TextureRect.new()
	var step2_title := Label.new()

	# Dynamic sticky footer rows (PINNED at bottom outside ScrollContainer -> ALWAYS visible on Mobile & PC!)
	var footer_panel := PanelContainer.new()
	footer_panel.add_theme_stylebox_override("panel", _sb(Color(0.05, 0.06, 0.12, 0.99), Color(0.96, 0.78, 0.30, 0.75), 2, 12))
	var f_mg := MarginContainer.new()
	f_mg.add_theme_constant_override("margin_left", 10 if is_mob else 18)
	f_mg.add_theme_constant_override("margin_right", 10 if is_mob else 18)
	f_mg.add_theme_constant_override("margin_top", 6 if is_mob else 10)
	f_mg.add_theme_constant_override("margin_bottom", 6 if is_mob else 10)
	footer_panel.add_child(f_mg)
	var f_stack := VBoxContainer.new()
	f_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	f_mg.add_child(f_stack)

	var p1_act := HBoxContainer.new()
	p1_act.add_theme_constant_override("separation", 8 if is_mob else 10)
	f_stack.add_child(p1_act)

	var p2_act := HBoxContainer.new()
	p2_act.visible = false
	p2_act.add_theme_constant_override("separation", 8 if is_mob else 12)
	f_stack.add_child(p2_act)

	var show_step: Callable = func(step_idx: int):
		page_weapons.visible = (step_idx == 1)
		page_gear.visible = (step_idx == 2)
		p1_act.visible = (step_idx == 1)
		p2_act.visible = (step_idx == 2)
		scroll.scroll_vertical = 0

	var refresh_ui: Callable = func():
		var cur_w: String = str(state["weapon"])
		var wm_cur: Dictionary = WEAPON_META.get(cur_w, WEAPON_META["cutlass"]) as Dictionary
		step2_w_icon.texture = SkillIcons.get_skill_icon(str(wm_cur["icon"]))
		step2_m_icon.texture = SkillIcons.get_skill_icon(str(wm_cur["m_icon"]))
		var is_f: bool = (str(state.get("gender", "m")) == "f")
		btn_gen_m.add_theme_stylebox_override("normal", _sb(Color(0.10, 0.24, 0.42, 0.98) if not is_f else Color(0.08, 0.10, 0.17, 0.94), Color(0.32, 0.86, 1.0) if not is_f else Color(0.30, 0.36, 0.48), 3 if not is_f else 2, 10))
		btn_gen_m.add_theme_color_override("font_color", Color(0.86, 0.98, 1.0) if not is_f else Color(0.68, 0.72, 0.82))
		btn_gen_f.add_theme_stylebox_override("normal", _sb(Color(0.36, 0.12, 0.26, 0.98) if is_f else Color(0.08, 0.10, 0.17, 0.94), Color(1.0, 0.50, 0.78) if is_f else Color(0.30, 0.36, 0.48), 3 if is_f else 2, 10))
		btn_gen_f.add_theme_color_override("font_color", Color(1.0, 0.90, 0.96) if is_f else Color(0.68, 0.72, 0.82))
		step2_title.text = "จัดสาย — %s (%s · %s)" % [str(wm_cur["lbl"]), str(wm_cur["sub"]), "หญิง" if is_f else "ชาย"]

		for slot_k in ["weapon", "head", "chest", "boots"]:
			var cur_id: String = str(state[slot_k])
			var grp: Dictionary = btn_groups[slot_k] as Dictionary
			for iid in grp.keys():
				var b_it: Button = grp[iid] as Button
				var sel: bool = (str(iid) == cur_id)
				var accent: Color = Color(1.0, 0.86, 0.26) if sel else (
					(WEAPON_META[iid]["col"] as Color).darkened(0.20) if slot_k == "weapon" else Color(0.32, 0.40, 0.56)
				)
				var bg_c: Color = Color(0.22, 0.17, 0.06, 0.98) if sel else Color(0.09, 0.11, 0.19, 0.95)
				b_it.add_theme_stylebox_override("normal", _sb(bg_c, accent, 3 if sel else 2, 12))
				b_it.add_theme_stylebox_override("hover", _sb(bg_c.lightened(0.08), accent.lightened(0.20), 3, 12))
		on_loadout_changed.call(state.duplicate())

	btn_gen_m.pressed.connect(func():
		state["gender"] = "m"
		refresh_ui.call()
	)
	btn_gen_f.pressed.connect(func():
		state["gender"] = "f"
		refresh_ui.call()
	)

	# =========================================================================
	# PAGE 1: STEP 1/2 — 5 LARGE WEAPON & MECH CLASS CARDS (BIG MINIMAL TEXT!)
	# =========================================================================
	var lbl_s1 := Label.new()
	lbl_s1.text = "เลือกอาวุธ"
	lbl_s1.add_theme_font_size_override("font_size", 19 if is_mob else 23)
	lbl_s1.add_theme_color_override("font_color", Color(1.0, 0.88, 0.44))
	page_weapons.add_child(lbl_s1)

	var w_row := GridContainer.new()
	w_row.columns = 5
	w_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	w_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	w_row.add_theme_constant_override("h_separation", 8 if is_mob else 10)
	w_row.add_theme_constant_override("v_separation", 8 if is_mob else 10)
	page_weapons.add_child(w_row)

	for wid in WEAPON_IDS:
		var wm: Dictionary = WEAPON_META[wid] as Dictionary
		var wcol: Color = wm["col"] as Color

		var wb := Button.new()
		wb.focus_mode = Control.FOCUS_NONE
		wb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		wb.size_flags_vertical = Control.SIZE_EXPAND_FILL
		wb.custom_minimum_size = Vector2(0, 152 if is_mob else 210)
		wb.add_theme_stylebox_override("normal", _sb(Color(0.09, 0.11, 0.19, 0.96), wcol.darkened(0.15), 2, 14))
		wb.add_theme_stylebox_override("hover", _sb(Color(0.15, 0.18, 0.30, 0.98), wcol.lightened(0.18), 3, 14))
		wb.add_theme_stylebox_override("pressed", _sb(Color(0.24, 0.18, 0.08, 0.98), Color(1.0, 0.92, 0.42), 3, 14))

		var cm := MarginContainer.new()
		cm.set_anchors_preset(Control.PRESET_FULL_RECT)
		cm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cm.add_theme_constant_override("margin_left", 6 if is_mob else 10); cm.add_theme_constant_override("margin_right", 6 if is_mob else 10)
		cm.add_theme_constant_override("margin_top", 8 if is_mob else 14); cm.add_theme_constant_override("margin_bottom", 8 if is_mob else 14)
		wb.add_child(cm)

		var cv := VBoxContainer.new()
		cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cv.alignment = BoxContainer.ALIGNMENT_CENTER
		cv.add_theme_constant_override("separation", 5 if is_mob else 8)
		cm.add_child(cv)

		# Large Weapon Icon + Signature Mech Mini-Icon side-by-side!
		var ic_row := HBoxContainer.new()
		ic_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ic_row.alignment = BoxContainer.ALIGNMENT_CENTER
		ic_row.add_theme_constant_override("separation", 5 if is_mob else 10)
		cv.add_child(ic_row)

		var ic_w := TextureRect.new()
		ic_w.texture = SkillIcons.get_skill_icon(str(wm["icon"]))
		ic_w.custom_minimum_size = Vector2(54, 54) if is_mob else Vector2(78, 78)
		ic_w.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic_w.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic_w.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ic_row.add_child(ic_w)

		var ic_m := TextureRect.new()
		ic_m.texture = SkillIcons.get_skill_icon(str(wm["m_icon"]))
		ic_m.custom_minimum_size = Vector2(32, 32) if is_mob else Vector2(46, 46)
		ic_m.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic_m.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic_m.size_flags_vertical = Control.SIZE_SHRINK_END
		ic_m.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ic_row.add_child(ic_m)

		var l_nm := Label.new()
		l_nm.text = str(wm["lbl"])
		l_nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l_nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l_nm.add_theme_font_size_override("font_size", 21 if is_mob else 25)
		l_nm.add_theme_color_override("font_color", wcol.lightened(0.28))
		cv.add_child(l_nm)

		var l_role := Label.new()
		l_role.text = str(wm["sub"])
		l_role.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l_role.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l_role.add_theme_font_size_override("font_size", 15 if is_mob else 18)
		l_role.add_theme_color_override("font_color", Color(0.94, 0.96, 1.0))
		cv.add_child(l_role)

		var l_cta := Label.new()
		l_cta.text = "เลือก >"
		l_cta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l_cta.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l_cta.add_theme_font_size_override("font_size", 15 if is_mob else 17)
		l_cta.add_theme_color_override("font_color", Color(1.0, 0.92, 0.42))
		cv.add_child(l_cta)

		var wid_c: String = wid
		wb.pressed.connect(func():
			var ld: Dictionary = EquipReg.get_class_starter_loadout(wid_c)
			state["weapon"] = wid_c
			state["head"] = str(ld["head"])
			state["chest"] = str(ld["chest"])
			state["boots"] = str(ld["boots"])
			refresh_ui.call()
			show_step.call(2)
		)
		w_row.add_child(wb)
		(btn_groups["weapon"] as Dictionary)[wid] = wb

	# Page 1 Sticky Bottom Bar (PINNED outside ScrollContainer -> ALWAYS visible!)
	var btn_quick := Button.new()
	btn_quick.text = "เริ่มเกม >>"
	btn_quick.focus_mode = Control.FOCUS_NONE
	btn_quick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_quick.size_flags_stretch_ratio = 2.2
	btn_quick.custom_minimum_size = Vector2(0, 50 if is_mob else 58)
	btn_quick.add_theme_font_size_override("font_size", 20 if is_mob else 23)
	btn_quick.add_theme_color_override("font_color", Color(1.0, 0.98, 0.84))
	btn_quick.add_theme_stylebox_override("normal", _sb(Color(0.10, 0.56, 0.28, 0.98), Color(0.54, 1.0, 0.68), 3, 12))
	btn_quick.add_theme_stylebox_override("hover", _sb(Color(0.14, 0.68, 0.34, 1.0), Color(0.76, 1.0, 0.84), 3, 12))
	btn_quick.pressed.connect(func():
		on_enter_pvp.call(inp_name.text.strip_edges(), state.duplicate())
	)
	p1_act.add_child(btn_quick)

	var btn_watch := Button.new()
	btn_watch.text = "ชมบอท"
	btn_watch.focus_mode = Control.FOCUS_NONE
	btn_watch.custom_minimum_size = Vector2(106 if is_mob else 148, 50 if is_mob else 58)
	btn_watch.add_theme_font_size_override("font_size", 16 if is_mob else 18)
	btn_watch.add_theme_color_override("font_color", Color(1.0, 0.92, 0.54))
	btn_watch.add_theme_stylebox_override("normal", _sb(Color(0.16, 0.14, 0.08, 0.96), Color(1.0, 0.78, 0.28), 2, 12))
	btn_watch.pressed.connect(func():
		on_watch_bots.call(inp_name.text.strip_edges(), state.duplicate())
	)
	p1_act.add_child(btn_watch)

	var btn_lv := Button.new()
	btn_lv.text = "« โลก Open-World"
	btn_lv.focus_mode = Control.FOCUS_NONE
	btn_lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_lv.custom_minimum_size = Vector2(126 if is_mob else 178, 50 if is_mob else 58)
	btn_lv.add_theme_font_size_override("font_size", 15 if is_mob else 17)
	btn_lv.add_theme_color_override("font_color", Color(0.56, 1.00, 0.74))
	btn_lv.add_theme_stylebox_override("normal", _sb(Color(0.08, 0.20, 0.16, 0.96), Color(0.36, 0.92, 0.62), 2, 12))
	btn_lv.add_theme_stylebox_override("hover", _sb(Color(0.12, 0.28, 0.22, 1.0), Color(0.58, 1.00, 0.78), 2, 12))
	btn_lv.pressed.connect(on_leveling_soon)
	p1_act.add_child(btn_lv)

	# =========================================================================
	# PAGE 2: STEP 2/2 — BIG CLEAN GEAR BUILD MENU + PINNED START GAME FOOTER!
	# =========================================================================
	var s2_hdr := HBoxContainer.new()
	s2_hdr.add_theme_constant_override("separation", 8 if is_mob else 12)
	page_gear.add_child(s2_hdr)

	step2_w_icon.custom_minimum_size = Vector2(38, 38) if is_mob else Vector2(48, 48)
	step2_w_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	step2_w_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	s2_hdr.add_child(step2_w_icon)

	step2_m_icon.custom_minimum_size = Vector2(30, 30) if is_mob else Vector2(40, 40)
	step2_m_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	step2_m_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	s2_hdr.add_child(step2_m_icon)

	step2_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	step2_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	step2_title.add_theme_font_size_override("font_size", 18 if is_mob else 22)
	step2_title.add_theme_color_override("font_color", Color(1.0, 0.88, 0.42))
	s2_hdr.add_child(step2_title)

	# 3 Big Clean Gear Rows (Head / Chest / Boots) — zero long paragraphs!
	var gear_rows: Array[Dictionary] = [
		{"slot": "head",  "ttl": "หมวก",    "ids": HEAD_IDS},
		{"slot": "chest", "ttl": "เกราะ",   "ids": CHEST_IDS},
		{"slot": "boots", "ttl": "รองเท้า", "ids": BOOTS_IDS},
	]
	var gear_grids: Array[GridContainer] = []
	for gr in gear_rows:
		var slot_k: String = str(gr["slot"])
		var gl := Label.new()
		gl.text = str(gr["ttl"])
		gl.add_theme_font_size_override("font_size", 15 if is_mob else 18)
		gl.add_theme_color_override("font_color", Color(0.82, 0.92, 1.0))
		page_gear.add_child(gl)

		var row_g := GridContainer.new()
		row_g.columns = 5
		row_g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row_g.add_theme_constant_override("h_separation", 6 if is_mob else 8)
		row_g.add_theme_constant_override("v_separation", 6 if is_mob else 8)
		page_gear.add_child(row_g)
		gear_grids.append(row_g)
		for iid in (gr["ids"] as Array):
			var sid: String = str(iid)
			var gd: Dictionary = EquipReg.get_item_def(slot_k, sid)
			var gb := Button.new()
			gb.focus_mode = Control.FOCUS_NONE
			gb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			gb.custom_minimum_size = Vector2(0, 58 if is_mob else 74)

			var g_hb := HBoxContainer.new()
			g_hb.set_anchors_preset(Control.PRESET_FULL_RECT)
			g_hb.offset_left = 6 if is_mob else 10; g_hb.offset_right = -6 if is_mob else -10
			g_hb.offset_top = 4 if is_mob else 6; g_hb.offset_bottom = -4 if is_mob else -6
			g_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			g_hb.add_theme_constant_override("separation", 6 if is_mob else 8)
			gb.add_child(g_hb)

			var g_ic := TextureRect.new()
			g_ic.texture = SkillIcons.get_skill_icon(str(GEAR_ICONS.get(sid, "head_shield")))
			g_ic.custom_minimum_size = Vector2(34, 34) if is_mob else Vector2(44, 44)
			g_ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			g_ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			g_ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			g_ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
			g_hb.add_child(g_ic)

			var g_tv := VBoxContainer.new()
			g_tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			g_tv.alignment = BoxContainer.ALIGNMENT_CENTER
			g_tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
			g_tv.add_theme_constant_override("separation", 1 if is_mob else 2)
			g_hb.add_child(g_tv)

			var g_l1 := Label.new()
			g_l1.text = str(gd["skill"]["name_th"])
			g_l1.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			g_l1.mouse_filter = Control.MOUSE_FILTER_IGNORE
			g_l1.add_theme_font_size_override("font_size", 14 if is_mob else 16)
			g_l1.add_theme_color_override("font_color", Color(1.0, 0.94, 0.72))
			g_tv.add_child(g_l1)

			var g_l2 := Label.new()
			g_l2.text = str(gd.get("short_stat_th", ""))
			g_l2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			g_l2.mouse_filter = Control.MOUSE_FILTER_IGNORE
			g_l2.add_theme_font_size_override("font_size", 12 if is_mob else 13)
			g_l2.add_theme_color_override("font_color", Color(0.80, 0.88, 0.98))
			g_tv.add_child(g_l2)

			var sk_c: String = slot_k
			var sid_c: String = sid
			gb.pressed.connect(func():
				state[sk_c] = sid_c
				refresh_ui.call()
			)
			row_g.add_child(gb)
			(btn_groups[slot_k] as Dictionary)[sid] = gb

	# Page 2 PINNED Sticky Bottom Bar: Left Back Button + Giant Bright Emerald-Gold Start Game Button!
	var btn_back := Button.new()
	btn_back.text = "< อาวุธ"
	btn_back.focus_mode = Control.FOCUS_NONE
	btn_back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_back.size_flags_stretch_ratio = 0.28
	btn_back.custom_minimum_size = Vector2(116 if is_mob else 164, 52 if is_mob else 60)
	btn_back.add_theme_font_size_override("font_size", 17 if is_mob else 19)
	btn_back.add_theme_color_override("font_color", Color(1.0, 0.94, 0.62))
	btn_back.add_theme_stylebox_override("normal", _sb(Color(0.14, 0.13, 0.24, 0.98), Color(0.64, 0.78, 1.0), 2, 12))
	btn_back.pressed.connect(func(): show_step.call(1))
	p2_act.add_child(btn_back)

	var btn_go := Button.new()
	btn_go.text = "เริ่มเกม >>"
	btn_go.focus_mode = Control.FOCUS_NONE
	btn_go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_go.size_flags_stretch_ratio = 0.72
	btn_go.custom_minimum_size = Vector2(0, 52 if is_mob else 60)
	btn_go.add_theme_font_size_override("font_size", 21 if is_mob else 24)
	btn_go.add_theme_color_override("font_color", Color(1.0, 0.99, 0.88))
	btn_go.add_theme_stylebox_override("normal", _sb(Color(0.10, 0.58, 0.28, 0.99), Color(0.56, 1.0, 0.68), 3, 14))
	btn_go.add_theme_stylebox_override("hover", _sb(Color(0.15, 0.72, 0.36, 1.0), Color(0.78, 1.0, 0.86), 3, 14))
	btn_go.pressed.connect(func():
		on_enter_pvp.call(inp_name.text.strip_edges(), state.duplicate())
	)
	p2_act.add_child(btn_go)

	# Attach PINNED Sticky Footer OUTSIDE ScrollContainer at the very bottom of card_vb!
	card_vb.add_child(footer_panel)

	var apply_viewport_layout: Callable = func(vp_w: float, left_pad: float, right_pad: float, top_pad: float = 0.0, bot_pad: float = 0.0):
		var narrow_cols: int = 2 if vp_w < 580.0 else 5
		w_row.columns = narrow_cols
		for gg in gear_grids:
			gg.columns = narrow_cols
		outer_mg.add_theme_constant_override("margin_left", maxi(8 if is_mob else 16, int(round(left_pad))))
		outer_mg.add_theme_constant_override("margin_right", maxi(8 if is_mob else 16, int(round(right_pad))))
		outer_mg.add_theme_constant_override("margin_top", maxi(6 if is_mob else 12, int(round(top_pad))))
		outer_mg.add_theme_constant_override("margin_bottom", maxi(6 if is_mob else 12, int(round(bot_pad))))

	refresh_ui.call()
	show_step.call(1)
	return {
		"root": bg,
		"hdr": hdr,
		"online_pill": online_pill,
		"lbl_online": lbl_online,
		"inp_name": inp_name,
		"btn_pc_keys": btn_pck,
		"state": state,
		"show_step": show_step,
		"apply_viewport_layout": apply_viewport_layout,
	}


static func update_online_label(refs: Dictionary, tot: int, _pc_cnt: int, _mob_cnt: int, ping_ms: int, is_connected: bool = true, is_connecting: bool = false) -> void:
	if refs.is_empty() or not refs.has("lbl_online"):
		return
	var lbl: Label = refs["lbl_online"] as Label
	if lbl == null or not is_instance_valid(lbl):
		return
	var txt: String
	var col: Color
	if not is_connected:
		txt = "กำลังเชื่อมต่อ..." if is_connecting else "ออฟไลน์ (กำลังเชื่อมใหม่...)"
		col = Color(1.0, 0.82, 0.36) if is_connecting else Color(1.0, 0.56, 0.52)
	else:
		var p_txt: String = (" · %dms" % ping_ms) if ping_ms > 0 else ""
		txt = "ออนไลน์ %d คน%s" % [maxi(1, tot), p_txt]
		col = Color(0.55, 0.98, 0.72)
	if lbl.text == txt:
		return
	lbl.text = txt
	lbl.add_theme_color_override("font_color", col)
