class_name PlaytestLobbyUI
extends RefCounted
## IRON CRYPT — Easy, Big-Button PvP Playtest Lobby Overlay (iPhone 8 + Old PC + Gaming PC Ready!)
## - Clearly labeled `🧪 IRON CRYPT — เซิร์ฟเวอร์ทดสอบเกม (PVP PLAYTEST)`
## - Mix & Match 5 Weapons + 5 Heads + 5 Chests + 5 Boots with Live English Skill Summary!
## - Big `🚩 เข้าศึก 10v10 ทันที` button + `⚔ ที่เก็บเลเวล (🚧 กำลังปรับสมดุลเร็วๆ นี้)` placeholder!
## - Auto-warns LINE / Facebook / IG In-App Browsers to open in Safari/Chrome for 60 FPS!

const EquipReg := preload("res://scripts/data/equipment_registry.gd")
const MechReg := preload("res://scripts/data/mech_registry.gd")

const WEAPON_IDS: Array[String] = ["cutlass", "brass_hammer", "harpoon", "steam_rifle", "tide_staff"]
const HEAD_IDS: Array[String] = ["ghost_hood", "ironclad_helm", "captain_hat", "steam_goggles", "medic_tricorne"]
const CHEST_IDS: Array[String] = ["pirate_coat", "bastion_cuirass", "brass_plate", "talisman_robe", "herbal_coat"]
const BOOTS_IDS: Array[String] = ["captain_boots", "iron_anchor_boots", "wave_boots", "gear_boots", "medic_stride_boots"]

const WEAPON_SHORT: Dictionary = {
	"cutlass":      {"lbl": "ดาบคู่",   "sub": "Assassin",  "col": Color(1.00, 0.40, 0.34)},
	"brass_hammer": {"lbl": "ค้อนยักษ์", "sub": "Tank",      "col": Color(1.00, 0.76, 0.26)},
	"harpoon":      {"lbl": "เคียวโซ่",  "sub": "Hook",      "col": Color(0.76, 0.48, 1.00)},
	"steam_rifle":  {"lbl": "ปืนยาว",    "sub": "Marksman",  "col": Color(0.32, 0.86, 1.00)},
	"tide_staff":   {"lbl": "คทาเวท",   "sub": "Mage/Heal", "col": Color(0.32, 0.96, 0.58)},
}


static func _sb(bg: Color, bd: Color, bw: int = 2, r: int = 10) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = bd
	s.set_border_width_all(bw)
	s.set_corner_radius_all(r)
	return s


static func _is_in_app_browser() -> bool:
	if not OS.has_feature("web"):
		return false
	return bool(JavaScriptBridge.eval("/Line\\/|FBAN|FBAV|Instagram|MicroMessenger/i.test(navigator.userAgent)", true))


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
	bg.color = Color(0.03, 0.04, 0.08, 0.90)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	ui_layer.add_child(bg)

	var scroll := ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	bg.add_child(scroll)

	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(620, 0)
	card.add_theme_stylebox_override("panel", _sb(Color(0.06, 0.07, 0.13, 0.98), Color(0.96, 0.78, 0.30), 2, 16))
	center.add_child(card)

	var mg := MarginContainer.new()
	mg.add_theme_constant_override("margin_left", 16)
	mg.add_theme_constant_override("margin_right", 16)
	mg.add_theme_constant_override("margin_top", 12)
	mg.add_theme_constant_override("margin_bottom", 14)
	card.add_child(mg)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	mg.add_child(vb)

	# 1. Clear TEST BUILD Banner + Live Online Count!
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	vb.add_child(hdr)

	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_box.add_theme_constant_override("separation", 2)
	hdr.add_child(title_box)

	var lbl_title := Label.new()
	lbl_title.text = "[PLAYTEST] IRON CRYPT — เซิร์ฟเวอร์ทดสอบเกม (PVP 10v10)"
	lbl_title.add_theme_font_size_override("font_size", 18)
	lbl_title.add_theme_color_override("font_color", Color(1.0, 0.90, 0.38))
	title_box.add_child(lbl_title)

	var lbl_sub := Label.new()
	lbl_sub.text = "สเตตัสเท่าเทียม Lv.20 / +0 ทุกคน (อัปสเตตัสไม่ได้) · บอทสู้ 10v10 อัตโนมัติ · ดาวทอง = ผู้เล่นจริง"
	lbl_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_sub.add_theme_font_size_override("font_size", 12)
	lbl_sub.add_theme_color_override("font_color", Color(0.84, 0.90, 0.98))
	title_box.add_child(lbl_sub)

	var lbl_online := Label.new()
	lbl_online.text = "[ONLINE] 1 คน"
	lbl_online.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl_online.add_theme_font_size_override("font_size", 14)
	lbl_online.add_theme_color_override("font_color", Color(0.42, 1.0, 0.62))
	hdr.add_child(lbl_online)

	# LINE / Facebook In-App Browser warning
	if _is_in_app_browser():
		var warn := PanelContainer.new()
		warn.add_theme_stylebox_override("panel", _sb(Color(0.32, 0.10, 0.08, 0.96), Color(1.0, 0.45, 0.30), 2, 10))
		var wl := Label.new()
		wl.text = "[!] คุณกำลังเปิดผ่านแอป LINE/Facebook — แนะนำกดจุด 3 จุดมุมขวา แล้วเลือก 'เปิดใน Safari / Chrome' เพื่อความลื่น 60 FPS และเสียงครบ!"
		wl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		wl.add_theme_font_size_override("font_size", 12)
		wl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.72))
		warn.add_child(wl)
		vb.add_child(warn)

	# 2. Nickname + Settings Row
	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 8)
	vb.add_child(top_bar)

	var lbl_nm := Label.new()
	lbl_nm.text = "* ชื่อผู้เล่น:"
	lbl_nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl_nm.add_theme_font_size_override("font_size", 14)
	lbl_nm.add_theme_color_override("font_color", Color(1.0, 0.90, 0.44))
	top_bar.add_child(lbl_nm)

	var inp_name := LineEdit.new()
	inp_name.text = init_name
	inp_name.max_length = 16
	inp_name.placeholder_text = "ตั้งชื่อเล่น (ไม่บังคับ)"
	inp_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inp_name.custom_minimum_size = Vector2(160, 38)
	inp_name.add_theme_font_size_override("font_size", 14)
	top_bar.add_child(inp_name)

	var btn_cfg := Button.new()
	btn_cfg.text = "ตั้งค่าเสียง / ปุ่ม"
	btn_cfg.focus_mode = Control.FOCUS_NONE
	btn_cfg.custom_minimum_size = Vector2(150, 38)
	btn_cfg.add_theme_font_size_override("font_size", 14)
	btn_cfg.add_theme_stylebox_override("normal", _sb(Color(0.11, 0.14, 0.24, 0.96), Color(0.46, 0.78, 1.0), 2, 10))
	btn_cfg.pressed.connect(on_open_settings)
	top_bar.add_child(btn_cfg)

	if is_pc:
		var btn_pck := Button.new()
		btn_pck.text = "ปุ่มคอม (PC)"
		btn_pck.focus_mode = Control.FOCUS_NONE
		btn_pck.custom_minimum_size = Vector2(114, 38)
		btn_pck.add_theme_font_size_override("font_size", 14)
		btn_pck.add_theme_stylebox_override("normal", _sb(Color(0.14, 0.12, 0.24, 0.96), Color(0.84, 0.62, 1.0), 2, 10))
		btn_pck.pressed.connect(on_open_pc_keys)
		top_bar.add_child(btn_pck)

	var state: Dictionary = {
		"weapon": str(init_loadout.get("weapon", "cutlass")),
		"head": str(init_loadout.get("head", "ghost_hood")),
		"chest": str(init_loadout.get("chest", "pirate_coat")),
		"boots": str(init_loadout.get("boots", "captain_boots")),
	}
	var btn_groups: Dictionary = {"weapon": {}, "head": {}, "chest": {}, "boots": {}}

	var lbl_summary := Label.new()
	lbl_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_summary.add_theme_font_size_override("font_size", 12)
	lbl_summary.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))

	var refresh_ui: Callable = func():
		for slot_k in ["weapon", "head", "chest", "boots"]:
			var cur_id: String = str(state[slot_k])
			var grp: Dictionary = btn_groups[slot_k] as Dictionary
			for iid in grp.keys():
				var b_it: Button = grp[iid] as Button
				var sel: bool = (str(iid) == cur_id)
				var accent: Color = Color(1.0, 0.86, 0.26) if sel else Color(0.32, 0.38, 0.52)
				var bg_c: Color = Color(0.22, 0.17, 0.07, 0.98) if sel else Color(0.09, 0.11, 0.18, 0.94)
				b_it.add_theme_stylebox_override("normal", _sb(bg_c, accent, 3 if sel else 1, 10))
				b_it.add_theme_color_override("font_color", Color(1.0, 0.96, 0.72) if sel else Color(0.88, 0.92, 0.98))
		var w_d: Dictionary = EquipReg.get_item_def("weapon", str(state["weapon"]))
		var h_d: Dictionary = EquipReg.get_item_def("head", str(state["head"]))
		var c_d: Dictionary = EquipReg.get_item_def("chest", str(state["chest"]))
		var b_d: Dictionary = EquipReg.get_item_def("boots", str(state["boots"]))
		var wsk: Array = w_d.get("skills", []) as Array
		var q_nm: String = str(wsk[0]["name_th"]) if wsk.size() >= 1 else "Q"
		var e_nm: String = str(wsk[1]["name_th"]) if wsk.size() >= 2 else "E"
		var m_nm: String = str(MechReg.get_mech(MechReg.get_mech_for_weapon(str(state["weapon"]))).get("sub_th", "Mech")).split("·")[0].strip_edges()
		lbl_summary.text = "สกิลชุดนี้:  [Q] %s  |  [E] %s  |  [R] %s\nหมวก: %s (%s)  ·  เกราะ: %s (%s)  ·  รองเท้า: %s (%s)" % [
			q_nm, e_nm, m_nm,
			str(h_d["skill"]["name_th"]), str(h_d.get("short_stat_th", "")),
			str(c_d["skill"]["name_th"]), str(c_d.get("short_stat_th", "")),
			str(b_d["skill"]["name_th"]), str(b_d.get("short_stat_th", "")),
		]
		on_loadout_changed.call(state.duplicate())

	# 3. Weapon Class Picker (5 BIG Buttons — auto-fills matching gear preset, then player can mix!)
	var lbl_w := Label.new()
	lbl_w.text = "1. เลือกสายอาวุธ & หุ่นรูน [R] (กดปุ๊บจัดเซ็ตให้ทันที)"
	lbl_w.add_theme_font_size_override("font_size", 14)
	lbl_w.add_theme_color_override("font_color", Color(1.0, 0.88, 0.44))
	vb.add_child(lbl_w)

	var w_row := HBoxContainer.new()
	w_row.add_theme_constant_override("separation", 6)
	vb.add_child(w_row)
	for wid in WEAPON_IDS:
		var wm: Dictionary = WEAPON_SHORT[wid] as Dictionary
		var wb := Button.new()
		wb.text = "%s\n%s" % [str(wm["lbl"]), str(wm["sub"])]
		wb.focus_mode = Control.FOCUS_NONE
		wb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		wb.custom_minimum_size = Vector2(0, 48)
		wb.add_theme_font_size_override("font_size", 13)
		var wid_c: String = wid
		wb.pressed.connect(func():
			var ld: Dictionary = EquipReg.get_class_starter_loadout(wid_c)
			state["weapon"] = wid_c
			state["head"] = str(ld["head"])
			state["chest"] = str(ld["chest"])
			state["boots"] = str(ld["boots"])
			refresh_ui.call()
		)
		w_row.add_child(wb)
		(btn_groups["weapon"] as Dictionary)[wid] = wb

	# 4. Mix & Match Gear Pieces (Head / Chest / Boots — BIG easy pills!)
	var gear_rows: Array[Dictionary] = [
		{"slot": "head",  "ttl": "2. หมวก (Passive ออโต้):", "ids": HEAD_IDS},
		{"slot": "chest", "ttl": "3. เสื้อเกราะ (สกิลเกราะ [F]):", "ids": CHEST_IDS},
		{"slot": "boots", "ttl": "4. รองเท้า (สกิลพุ่ง [Space]):", "ids": BOOTS_IDS},
	]
	for gr in gear_rows:
		var slot_k: String = str(gr["slot"])
		var gl := Label.new()
		gl.text = str(gr["ttl"])
		gl.add_theme_font_size_override("font_size", 12)
		gl.add_theme_color_override("font_color", Color(0.76, 0.86, 0.98))
		vb.add_child(gl)

		var row_g := HBoxContainer.new()
		row_g.add_theme_constant_override("separation", 5)
		vb.add_child(row_g)
		for iid in (gr["ids"] as Array):
			var sid: String = str(iid)
			var gd: Dictionary = EquipReg.get_item_def(slot_k, sid)
			var gb := Button.new()
			gb.text = "%s\n%s" % [str(gd["skill"]["name_th"]), str(gd.get("short_stat_th", ""))]
			gb.focus_mode = Control.FOCUS_NONE
			gb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			gb.custom_minimum_size = Vector2(0, 40)
			gb.add_theme_font_size_override("font_size", 11)
			gb.pressed.connect(func():
				state[slot_k] = sid
				refresh_ui.call()
			)
			row_g.add_child(gb)
			(btn_groups[slot_k] as Dictionary)[sid] = gb

	# Live Skill Summary Strip
	var sum_p := PanelContainer.new()
	sum_p.add_theme_stylebox_override("panel", _sb(Color(0.05, 0.08, 0.14, 0.96), Color(0.28, 0.56, 0.86), 1, 8))
	var sum_m := MarginContainer.new()
	sum_m.add_theme_constant_override("margin_left", 10); sum_m.add_theme_constant_override("margin_right", 10)
	sum_m.add_theme_constant_override("margin_top", 6); sum_m.add_theme_constant_override("margin_bottom", 6)
	sum_p.add_child(sum_m)
	sum_m.add_child(lbl_summary)
	vb.add_child(sum_p)

	# 5. BIG MODE ENTRY BUTTONS (PvP 10v10 Active + Leveling Coming Soon Placeholder!)
	var act_row := HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 10)
	vb.add_child(act_row)

	var btn_go := Button.new()
	btn_go.text = ">> เข้าศึก PvP 10 vs 10 ทันที!\n(3D เต็มระบบ · ปุ่ม RoV + แสงสีเสียงครบ)"
	btn_go.focus_mode = Control.FOCUS_NONE
	btn_go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_go.size_flags_stretch_ratio = 1.65
	btn_go.custom_minimum_size = Vector2(0, 56)
	btn_go.add_theme_font_size_override("font_size", 15)
	btn_go.add_theme_color_override("font_color", Color(1.0, 0.98, 0.86))
	btn_go.add_theme_stylebox_override("normal", _sb(Color(0.68, 0.18, 0.14, 0.98), Color(1.0, 0.82, 0.30), 3, 12))
	btn_go.add_theme_stylebox_override("hover", _sb(Color(0.84, 0.24, 0.18, 0.98), Color(1.0, 0.94, 0.56), 3, 12))
	btn_go.pressed.connect(func():
		on_enter_pvp.call(inp_name.text.strip_edges(), state.duplicate())
	)
	act_row.add_child(btn_go)

	var btn_watch := Button.new()
	btn_watch.text = "ชมบอท 10v10\n(โหมดผู้ชม)"
	btn_watch.focus_mode = Control.FOCUS_NONE
	btn_watch.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_watch.size_flags_stretch_ratio = 0.72
	btn_watch.custom_minimum_size = Vector2(0, 56)
	btn_watch.add_theme_font_size_override("font_size", 14)
	btn_watch.add_theme_color_override("font_color", Color(1.0, 0.92, 0.52))
	btn_watch.add_theme_stylebox_override("normal", _sb(Color(0.16, 0.14, 0.08, 0.96), Color(1.0, 0.78, 0.28), 2, 12))
	btn_watch.pressed.connect(func():
		on_watch_bots.call(inp_name.text.strip_edges(), state.duplicate())
	)
	act_row.add_child(btn_watch)

	var btn_pve := Button.new()
	btn_pve.text = "ที่เก็บเลเวล & ตีมอนสเตอร์\n(กำลังปรับสมดุลเร็วๆ นี้)"
	btn_pve.focus_mode = Control.FOCUS_NONE
	btn_pve.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_pve.size_flags_stretch_ratio = 1.0
	btn_pve.custom_minimum_size = Vector2(0, 56)
	btn_pve.add_theme_font_size_override("font_size", 13)
	btn_pve.add_theme_color_override("font_color", Color(0.66, 0.72, 0.80))
	btn_pve.add_theme_stylebox_override("normal", _sb(Color(0.10, 0.12, 0.16, 0.86), Color(0.36, 0.42, 0.52), 1, 12))
	btn_pve.pressed.connect(on_leveling_soon)
	act_row.add_child(btn_pve)

	refresh_ui.call()

	return {
		"root": bg, "card": card, "lbl_online": lbl_online,
		"inp_name": inp_name, "state": state, "refresh": refresh_ui,
	}


static func update_online_label(refs: Dictionary, tot: int, pc_c: int, mob_c: int, ping_ms: int) -> void:
	if refs.is_empty():
		return
	var lbl: Label = refs.get("lbl_online") as Label
	if lbl != null:
		var p_txt: String = (" · %dms" % ping_ms) if ping_ms > 0 else ""
		lbl.text = "ออนไลน์: %d คน (PC %d | มือถือ %d)%s" % [maxi(1, tot), pc_c, mob_c, p_txt]
