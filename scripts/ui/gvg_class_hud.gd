class_name GvgClassHud
extends RefCounted
## IRON CRYPT — Modular 20v20 Single-Flag GvG Scoreboard HUD + 3D Central Capture Flag + 5-Role Weapon Class Picker Modal!
## Keeps `iron_crypt_main.gd` clean & modular while providing crisp touch-friendly iPhone + PC UI!

const EquipReg := preload("res://scripts/data/equipment_registry.gd")
const SkillIcons := preload("res://scripts/ui/skill_icon_atlas.gd")

const ROLE_CARDS: Array[Dictionary] = [
	{
		"wid": "cutlass", "icon": "na_cutlass", "col": Color(1.00, 0.42, 0.32),
		"title": "🗡 นักฆ่าดาบคู่ (Assassin)",
		"desc": "ล้วงแนวหลัง · ปั่นพายุ · ตีดูดเลือด 25% · พรางตัวอัตโนมัติ (<30% HP)",
		"gear": "ดาบคู่ + ฮู้ดเงา + เสื้อดูดเลือด + รองเท้าแดชไว",
	},
	{
		"wid": "brass_hammer", "icon": "na_hammer", "col": Color(1.00, 0.72, 0.24),
		"title": "🔨 แทงก์ค้อนยักษ์ (Frontline Tank)",
		"desc": "ยืนค้ำวงธงกลาง · ทุบแผ่นดินไหวสตั๊นหมู่ · ยั่วยุ + เกราะหนาสุด!",
		"gear": "ค้อนยักษ์ + หมวกเหล็ก + เกราะปราการ + รองเท้าสมอเหล็ก",
	},
	{
		"wid": "harpoon", "icon": "na_harpoon", "col": Color(0.76, 0.46, 1.00),
		"title": "🪝 นักเกี่ยวโซ่ (Hook Disruptor)",
		"desc": "เกี่ยวโซ่ดึงศัตรูออกจากธง · ตัดจังหวะชาร์จ · เกราะลดดาเมจ 45%",
		"gear": "เคียวเกี่ยวโซ่ + หมวกกัปตันล้างสถานะ + เกราะสะท้อน + รองเท้าคลื่น",
	},
	{
		"wid": "steam_rifle", "icon": "na_rifle", "col": Color(0.32, 0.86, 1.00),
		"title": "🔫 มือปืนยาว (Ranged Marksman)",
		"desc": "ยิงไกลคริแรง · ไคต์คุมโซน · โปรยฝนกระสุนสโลว์ใส่กลางวงธง",
		"gear": "ปืนยาวไอน้ำ + แว่นคริชาร์จไว + เสื้อนักดวล + รองเท้าเฟือง",
	},
	{
		"wid": "tide_staff", "icon": "na_staff", "col": Color(0.32, 0.96, 0.58),
		"title": "🌿 หมอ/เมจพายุ (Healer & Mage)",
		"desc": "กางวงฮีลหมู่ให้ทีมในวงธง · พายุน้ำ/สายฟ้าป่วนฝูง · แดชบัฟวิ่งไว",
		"gear": "คทาพายุ + หมวกหมอ + เสื้อสมุนไพรฮีลหมู่ + รองเท้าหมอ",
	},
]


static var _shared_team_ring_mesh: TorusMesh = null
static var _mat_ring_blue: StandardMaterial3D = null
static var _mat_ring_red: StandardMaterial3D = null
static var _mat_ring_self: StandardMaterial3D = null


static func create_team_ring_3d(kind: String = "blue") -> MeshInstance3D:
	## Zero-overhead shared 3D Team Ground Ring:
	## - Self = Radiant Unmistakable Gold (`alpha=0.98`, `render_priority=0`)
	## - Blue/Red = Sleek Soft Team Ring (`alpha=0.46..0.50`, `render_priority=-1` so it never outshines Self or clutters fights!)
	if _shared_team_ring_mesh == null:
		_shared_team_ring_mesh = TorusMesh.new()
		_shared_team_ring_mesh.inner_radius = 0.66
		_shared_team_ring_mesh.outer_radius = 0.82
		_shared_team_ring_mesh.rings = 16
		_shared_team_ring_mesh.ring_segments = 6
	if _mat_ring_blue == null:
		_mat_ring_blue = StandardMaterial3D.new()
		_mat_ring_blue.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat_ring_blue.albedo_color = Color(0.18, 0.72, 1.00, 0.46)
		_mat_ring_blue.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat_ring_blue.render_priority = -1
	if _mat_ring_red == null:
		_mat_ring_red = StandardMaterial3D.new()
		_mat_ring_red.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat_ring_red.albedo_color = Color(1.00, 0.20, 0.22, 0.50)
		_mat_ring_red.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat_ring_red.render_priority = -1
	if _mat_ring_self == null:
		_mat_ring_self = StandardMaterial3D.new()
		_mat_ring_self.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat_ring_self.albedo_color = Color(1.00, 0.88, 0.16, 0.99)
		_mat_ring_self.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat_ring_self.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		_mat_ring_self.render_priority = 1
	var mi := MeshInstance3D.new()
	mi.name = "TeamRing3D"
	mi.mesh = _shared_team_ring_mesh
	mi.position.y = 0.06
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.material_override = _mat_ring_self if kind == "self" else (_mat_ring_red if kind == "red" else _mat_ring_blue)
	return mi


static func set_team_ring_kind(mi: MeshInstance3D, kind: String) -> void:
	if mi == null:
		return
	if _mat_ring_blue == null:
		var _tmp := create_team_ring_3d(kind)
		_tmp.free()
	mi.material_override = _mat_ring_self if kind == "self" else (_mat_ring_red if kind == "red" else _mat_ring_blue)


static func build_pvp_warp_modal(ui_layer: CanvasLayer, on_enter: Callable, on_open_class: Callable) -> Dictionary:
	## Dedicated Red Warp Portal Modal (`🚪 2. ศึกชิงธง PvP / GvG`) — ONLY place to enter PvP/GvG from Town!
	var overlay := PanelContainer.new()
	overlay.name = "PvpWarpModal"
	overlay.visible = false
	overlay.anchor_left = 0.5; overlay.anchor_right = 0.5
	overlay.anchor_top = 0.5; overlay.anchor_bottom = 0.5
	overlay.offset_left = -305; overlay.offset_right = 305
	overlay.offset_top = -268; overlay.offset_bottom = 268
	overlay.add_theme_stylebox_override("panel", _sb(Color(0.06, 0.05, 0.11, 0.97), Color(1.00, 0.34, 0.30), 2, 14))
	ui_layer.add_child(overlay)

	var mg := MarginContainer.new()
	mg.add_theme_constant_override("margin_left", 16); mg.add_theme_constant_override("margin_right", 16)
	mg.add_theme_constant_override("margin_top", 12); mg.add_theme_constant_override("margin_bottom", 12)
	overlay.add_child(mg)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	mg.add_child(vb)

	var hdr := HBoxContainer.new()
	vb.add_child(hdr)
	var ttl := Label.new()
	ttl.text = "🚪 ประตูวาปศึกชิงธง PvP / GvG (ธงเดียวกลางลาน)"
	ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ttl.add_theme_font_size_override("font_size", 16)
	ttl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.42))
	hdr.add_child(ttl)

	var b_cls := Button.new()
	b_cls.text = "✕ ปิด"
	b_cls.focus_mode = Control.FOCUS_NONE
	b_cls.custom_minimum_size = Vector2(68, 32)
	b_cls.add_theme_font_size_override("font_size", 13)
	b_cls.add_theme_stylebox_override("normal", _sb(Color(0.24, 0.08, 0.10, 0.94), Color(1.0, 0.45, 0.45), 1, 8))
	b_cls.pressed.connect(func(): overlay.visible = false)
	hdr.add_child(b_cls)

	var sub := Label.new()
	sub.text = "⚖ กติกาเท่าเทียม 100%: ทุกตัว Lv.20 · ของ +0 เท่ากันทุกสาย · กติกาหุ่น [R] เหมือนคนจริง!\n🔵 วงสีฟ้า = ฝ่ายเรา  |  🔴 วงสีแดง = ศัตรู  |  🚩 ชิงธงกลางครบ 150 คะแนนชนะ!"
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.add_theme_font_size_override("font_size", 12)
	sub.add_theme_color_override("font_color", Color(0.86, 0.92, 0.98))
	vb.add_child(sub)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	vb.add_child(grid)

	var modes: Array[Dictionary] = [
		{"txt": "⚔ ดวลเดือด 1 vs 1\n(วัดฝีมือ 1-1 · ฐานใกล้ 32m!)", "sz": 1, "spec": false, "col": Color(1.00, 0.88, 0.30)},
		{"txt": "⚔ ศึกย่อย 3 vs 3\n(ทีมไฟต์ชัดๆ · ฐานใกล้ 32m!)", "sz": 3, "spec": false, "col": Color(0.54, 0.88, 1.00)},
		{"txt": "⚔ เข้าศึก 5 vs 5\n(บอท 5 สาย + คนจริง · ลื่นสุด)", "sz": 5, "spec": false, "col": Color(0.28, 0.84, 1.0)},
		{"txt": "⚔ เข้าศึก 10 vs 10\n(ตะลุมบอนมันส์ · สมดุล)", "sz": 10, "spec": false, "col": Color(0.42, 0.96, 0.62)},
		{"txt": "⚔ เข้าศึก 20 vs 20\n(สงครามใหญ่ 40 คนเต็มสนาม!)", "sz": 20, "spec": false, "col": Color(1.00, 0.44, 0.34)},
		{"txt": "👥 ห้องคนจริงล้วน (0 บอท)\n(สูงสุด 20v20 · รอเพื่อนเข้าห้อง)", "sz": 0, "spec": false, "col": Color(0.86, 0.62, 1.0)},
		{"txt": "👁 ชมศึก บอท vs บอท (10v10)\n(โหมดผู้ชม · ดูบอทสู้กัน)", "sz": 10, "spec": true, "col": Color(1.00, 0.82, 0.32)},
		{"txt": "👁 ชมศึก บอท vs บอท (20v20)\n(โหมดผู้ชม · สงคราม 40 บอท!)", "sz": 20, "spec": true, "col": Color(1.00, 0.66, 0.24)},
	]
	for md in modes:
		var c: Color = md["col"] as Color
		var mb := Button.new()
		mb.text = str(md["txt"])
		mb.focus_mode = Control.FOCUS_NONE
		mb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mb.custom_minimum_size = Vector2(0, 50)
		mb.add_theme_font_size_override("font_size", 13)
		mb.add_theme_color_override("font_color", Color(0.98, 0.98, 1.0))
		mb.add_theme_stylebox_override("normal", _sb(Color(0.09, 0.11, 0.19, 0.94), c, 2, 10))
		mb.add_theme_stylebox_override("hover", _sb(Color(0.15, 0.19, 0.30, 0.96), c.lightened(0.22), 2, 10))
		var m_sz: int = int(md["sz"])
		var m_sp: bool = bool(md["spec"])
		mb.pressed.connect(func():
			overlay.visible = false
			on_enter.call(m_sz, m_sp)
		)
		grid.add_child(mb)

	var btn_cls_pick := Button.new()
	btn_cls_pick.text = "⚔ เลือกสายอาวุธ 5 แบบก่อนเข้าศึก (เปลี่ยนชุด+สกิล+หุ่น)"
	btn_cls_pick.focus_mode = Control.FOCUS_NONE
	btn_cls_pick.custom_minimum_size = Vector2(0, 40)
	btn_cls_pick.add_theme_font_size_override("font_size", 13)
	btn_cls_pick.add_theme_color_override("font_color", Color(1.0, 0.94, 0.56))
	btn_cls_pick.add_theme_stylebox_override("normal", _sb(Color(0.16, 0.12, 0.06, 0.95), Color(1.0, 0.82, 0.30), 2, 10))
	btn_cls_pick.pressed.connect(func():
		overlay.visible = false
		on_open_class.call()
	)
	vb.add_child(btn_cls_pick)

	return {"root": overlay}


static func _sb(bg: Color, bd: Color, bw: int = 2, r: int = 10) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = bd
	s.set_border_width_all(bw)
	s.set_corner_radius_all(r)
	return s


static func build_class_picker_modal(ui_layer: CanvasLayer, on_pick: Callable) -> Dictionary:
	var overlay := PanelContainer.new()
	overlay.name = "ClassPickerModal"
	overlay.visible = false
	overlay.anchor_left = 0.5; overlay.anchor_right = 0.5
	overlay.anchor_top = 0.5; overlay.anchor_bottom = 0.5
	overlay.offset_left = -310; overlay.offset_right = 310
	overlay.offset_top = -225; overlay.offset_bottom = 225
	overlay.add_theme_stylebox_override("panel", _sb(Color(0.05, 0.06, 0.12, 0.96), Color(0.95, 0.78, 0.34), 2, 14))
	ui_layer.add_child(overlay)

	var mg := MarginContainer.new()
	mg.add_theme_constant_override("margin_left", 16); mg.add_theme_constant_override("margin_right", 16)
	mg.add_theme_constant_override("margin_top", 12); mg.add_theme_constant_override("margin_bottom", 12)
	overlay.add_child(mg)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	mg.add_child(vb)

	var hdr := HBoxContainer.new()
	vb.add_child(hdr)
	var ttl := Label.new()
	ttl.text = "⚔ เลือกสายอาวุธ (เปลี่ยนครบทั้งชุด + หุ่น + สกิลทันที)"
	ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ttl.add_theme_font_size_override("font_size", 16)
	ttl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.44))
	hdr.add_child(ttl)

	var btn_close := Button.new()
	btn_close.text = "✕ ปิด"
	btn_close.focus_mode = Control.FOCUS_NONE
	btn_close.custom_minimum_size = Vector2(68, 32)
	btn_close.add_theme_font_size_override("font_size", 13)
	btn_close.add_theme_stylebox_override("normal", _sb(Color(0.26, 0.08, 0.10, 0.94), Color(1.0, 0.45, 0.45), 1, 8))
	btn_close.pressed.connect(func(): overlay.visible = false)
	hdr.add_child(btn_close)

	var card_btns: Dictionary = {}
	for rc in ROLE_CARDS:
		var wid: String = str(rc["wid"])
		var col: Color = rc["col"] as Color
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0, 68)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_stylebox_override("normal", _sb(Color(0.08, 0.10, 0.18, 0.92), col.darkened(0.15), 2, 10))
		b.add_theme_stylebox_override("hover", _sb(Color(0.13, 0.16, 0.28, 0.96), col.lightened(0.18), 2, 10))
		b.add_theme_stylebox_override("pressed", _sb(col.darkened(0.55), Color(1.0, 0.94, 0.60), 2, 10))
		b.pressed.connect(func():
			overlay.visible = false
			on_pick.call(wid)
		)
		var hb := HBoxContainer.new()
		hb.set_anchors_preset(Control.PRESET_FULL_RECT)
		hb.offset_left = 10; hb.offset_right = -10; hb.offset_top = 6; hb.offset_bottom = -6
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_theme_constant_override("separation", 10)
		b.add_child(hb)

		var ic := TextureRect.new()
		ic.texture = SkillIcons.get_skill_icon(str(rc["icon"]))
		ic.custom_minimum_size = Vector2(46, 46)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(ic)

		var tv := VBoxContainer.new()
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tv.add_theme_constant_override("separation", 1)
		hb.add_child(tv)

		var l1 := Label.new()
		l1.text = str(rc["title"])
		l1.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l1.add_theme_font_size_override("font_size", 14)
		l1.add_theme_color_override("font_color", col.lightened(0.24))
		tv.add_child(l1)

		var l2 := Label.new()
		l2.text = str(rc["desc"])
		l2.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l2.add_theme_font_size_override("font_size", 11)
		l2.add_theme_color_override("font_color", Color(0.92, 0.94, 0.98))
		tv.add_child(l2)

		var l3 := Label.new()
		l3.text = str(rc["gear"])
		l3.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l3.add_theme_font_size_override("font_size", 10)
		l3.add_theme_color_override("font_color", Color(0.66, 0.72, 0.84))
		tv.add_child(l3)

		var tag := Label.new()
		tag.text = "เลือก"
		tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tag.add_theme_font_size_override("font_size", 12)
		tag.add_theme_color_override("font_color", Color(1.0, 0.90, 0.44))
		hb.add_child(tag)

		vb.add_child(b)
		card_btns[wid] = {"btn": b, "tag": tag, "col": col}

	return {"root": overlay, "cards": card_btns}


static func refresh_class_picker_active(refs: Dictionary, cur_wid: String) -> void:
	if refs.is_empty():
		return
	var cards: Dictionary = refs.get("cards", {}) as Dictionary
	for wid in cards.keys():
		var c: Dictionary = cards[wid] as Dictionary
		var active: bool = (str(wid) == cur_wid)
		var tag: Label = c["tag"] as Label
		tag.text = "✓ ใช้อยู่" if active else "เลือก ▶"
		tag.add_theme_color_override("font_color", Color(0.42, 1.0, 0.62) if active else Color(1.0, 0.90, 0.44))


static func build_gvg_scoreboard(ui_layer: CanvasLayer) -> Dictionary:
	var panel := PanelContainer.new()
	panel.name = "GvgScoreboardHUD"
	panel.visible = false
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.anchor_left = 0.5; panel.anchor_right = 0.5
	panel.anchor_top = 0.0; panel.anchor_bottom = 0.0
	panel.offset_left = -265; panel.offset_right = 265
	panel.offset_top = 6; panel.offset_bottom = 52
	panel.add_theme_stylebox_override("panel", _sb(Color(0.04, 0.05, 0.11, 0.90), Color(0.92, 0.76, 0.34), 2, 10))
	ui_layer.add_child(panel)

	var mg := MarginContainer.new()
	mg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mg.add_theme_constant_override("margin_left", 10); mg.add_theme_constant_override("margin_right", 10)
	mg.add_theme_constant_override("margin_top", 5); mg.add_theme_constant_override("margin_bottom", 5)
	panel.add_child(mg)

	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 4)
	mg.add_child(vb)

	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 8)
	vb.add_child(row)

	var lbl_blue := Label.new()
	lbl_blue.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl_blue.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl_blue.add_theme_font_size_override("font_size", 14)
	lbl_blue.add_theme_color_override("font_color", Color(0.42, 0.82, 1.0))
	row.add_child(lbl_blue)

	var lbl_mid := Label.new()
	lbl_mid.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_mid.custom_minimum_size = Vector2(150, 0)
	lbl_mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl_mid.add_theme_font_size_override("font_size", 13)
	lbl_mid.add_theme_color_override("font_color", Color(1.0, 0.90, 0.44))
	row.add_child(lbl_mid)

	var lbl_red := Label.new()
	lbl_red.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lbl_red.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl_red.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl_red.add_theme_font_size_override("font_size", 14)
	lbl_red.add_theme_color_override("font_color", Color(1.0, 0.46, 0.44))
	row.add_child(lbl_red)

	# Single Central Flag Progress Bar (-100 Red .. 0 .. +100 Blue)
	var bar_bg := ColorRect.new()
	bar_bg.custom_minimum_size = Vector2(0, 15)
	bar_bg.color = Color(0.10, 0.12, 0.18, 0.95)
	bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(bar_bg)

	var bar_fill := ColorRect.new()
	bar_fill.position = Vector2(0, 0)
	bar_fill.size = Vector2(250, 15)
	bar_fill.color = Color(0.95, 0.82, 0.34, 0.90)
	bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_bg.add_child(bar_fill)

	var lbl_flag := Label.new()
	lbl_flag.set_anchors_preset(Control.PRESET_FULL_RECT)
	lbl_flag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_flag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl_flag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl_flag.add_theme_font_size_override("font_size", 11)
	lbl_flag.add_theme_color_override("font_color", Color.WHITE)
	lbl_flag.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.05, 0.98))
	lbl_flag.add_theme_constant_override("outline_size", 3)
	bar_bg.add_child(lbl_flag)

	# Winner celebration banner
	var win_banner := PanelContainer.new()
	win_banner.visible = false
	win_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	win_banner.anchor_left = 0.5; win_banner.anchor_right = 0.5
	win_banner.anchor_top = 0.24; win_banner.anchor_bottom = 0.24
	win_banner.offset_left = -240; win_banner.offset_right = 240
	win_banner.offset_top = -36; win_banner.offset_bottom = 36
	win_banner.add_theme_stylebox_override("panel", _sb(Color(0.06, 0.05, 0.12, 0.94), Color(1.0, 0.84, 0.28), 3, 14))
	ui_layer.add_child(win_banner)

	var lbl_win := Label.new()
	lbl_win.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_win.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl_win.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl_win.add_theme_font_size_override("font_size", 20)
	lbl_win.add_theme_color_override("font_color", Color(1.0, 0.92, 0.44))
	win_banner.add_child(lbl_win)

	return {
		"root": panel, "lbl_blue": lbl_blue, "lbl_mid": lbl_mid, "lbl_red": lbl_red,
		"bar_bg": bar_bg, "bar_fill": bar_fill, "lbl_flag": lbl_flag,
		"win_banner": win_banner, "lbl_win": lbl_win,
	}


static func sync_gvg_scoreboard(refs: Dictionary, gvg_on: bool, st: Dictionary, my_team: String) -> void:
	if refs.is_empty():
		return
	var panel: PanelContainer = refs["root"] as PanelContainer
	var win_b: PanelContainer = refs["win_banner"] as PanelContainer
	panel.visible = gvg_on
	if not gvg_on:
		win_b.visible = false
		return
	var bs: int = int(round(float(st.get("bs", 0.0))))
	var rs: int = int(round(float(st.get("rs", 0.0))))
	var ws: int = int(round(float(st.get("ws", 150.0))))
	var bc: int = int(st.get("bc", 0))
	var rc: int = int(st.get("rc", 0))
	var bk: int = int(st.get("bk", 0))
	var rk: int = int(st.get("rk", 0))
	var tl: int = maxi(0, int(ceil(float(st.get("tl", 180.0)))))
	var fo: String = str(st.get("fo", "neutral"))
	var fp: float = float(st.get("fp", 0.0))
	var fc: bool = bool(st.get("fc", false))
	var wn: String = str(st.get("wn", ""))
	var rt: int = maxi(0, int(ceil(float(st.get("rt", 0.0)))))

	var b_me: String = " [คุณ]" if my_team == "blue" else ""
	var r_me: String = "[คุณ] " if my_team == "red" else ""
	(refs["lbl_blue"] as Label).text = "น้ำเงิน(%d)%s · %d/%d (K:%d)" % [bc, b_me, bs, ws, bk]
	(refs["lbl_red"] as Label).text = "(K:%d) %d/%d · %sแดง(%d)" % [rk, rs, ws, r_me, rc]
	(refs["lbl_mid"] as Label).text = "%02d:%02d · ธงกลาง" % [tl / 60, tl % 60]

	var bg_w: float = maxf(200.0, (refs["bar_bg"] as ColorRect).size.x)
	var fill: ColorRect = refs["bar_fill"] as ColorRect
	var ratio: float = clampf(absf(fp) / 100.0, 0.0, 1.0)
	if fp >= 0.0:
		fill.position.x = 0.0
		fill.size = Vector2(bg_w * (0.5 + 0.5 * ratio) if fo == "blue" else bg_w * ratio, 15.0)
		fill.color = Color(0.22, 0.64, 1.0, 0.92) if not fc else Color(0.92, 0.68, 0.12, 0.95)
	else:
		var w_r: float = bg_w * (0.5 + 0.5 * ratio) if fo == "red" else bg_w * ratio
		fill.position.x = bg_w - w_r
		fill.size = Vector2(w_r, 15.0)
		fill.color = Color(0.96, 0.26, 0.24, 0.92) if not fc else Color(0.92, 0.68, 0.12, 0.95)

	var flbl: Label = refs["lbl_flag"] as Label
	if fc:
		flbl.text = "กำลังชิงธงกลาง (Contested!)"
	elif fo == "blue":
		flbl.text = "ทีมน้ำเงินครองธง (+2/วิ)"
	elif fo == "red":
		flbl.text = "ทีมแดงครองธง (+2/วิ)"
	else:
		flbl.text = "ธงกลางว่าง (%d%%) — เข้าวงกลางลานเพื่อยึด!" % int(absf(fp))

	if not wn.is_empty():
		win_b.visible = true
		var wtxt: String = "[WIN] ทีมน้ำเงินชนะศึก GvG!" if wn == "blue" else ("[WIN] ทีมแดงชนะศึก GvG!" if wn == "red" else "ศึก GvG เสมอกัน!")
		(refs["lbl_win"] as Label).text = "%s\nเริ่มรอบใหม่ใน %d วินาที..." % [wtxt, rt]
	else:
		win_b.visible = false


static func build_kill_banner(ui_layer: CanvasLayer) -> Dictionary:
	## Compact click-through Kill & Streak Pill tucked cleanly below top scoreboard (never blocks center-screen fighters!)
	var panel := PanelContainer.new()
	panel.name = "GvgKillBanner"
	panel.visible = false
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.anchor_left = 0.5; panel.anchor_right = 0.5
	panel.anchor_top = 0.0; panel.anchor_bottom = 0.0
	panel.offset_left = -170; panel.offset_right = 170
	panel.offset_top = 54; panel.offset_bottom = 94
	panel.add_theme_stylebox_override("panel", _sb(Color(0.05, 0.05, 0.11, 0.78), Color(1.0, 0.82, 0.30), 1, 10))
	ui_layer.add_child(panel)

	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 0)
	panel.add_child(vb)

	var lbl_top := Label.new()
	lbl_top.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl_top.add_theme_font_size_override("font_size", 13)
	lbl_top.add_theme_color_override("font_color", Color(1.0, 0.92, 0.42))
	vb.add_child(lbl_top)

	var lbl_sub := Label.new()
	lbl_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl_sub.add_theme_font_size_override("font_size", 11)
	lbl_sub.add_theme_color_override("font_color", Color(0.94, 0.96, 1.0))
	vb.add_child(lbl_sub)

	return {"root": panel, "top": lbl_top, "sub": lbl_sub, "t": 0.0, "dur": 2.0}


static func show_kill_banner(refs: Dictionary, ev: Dictionary, my_peer_id: int) -> void:
	if refs.is_empty():
		return
	var kid: int = int(ev.get("kid", 0))
	var vid: int = int(ev.get("vid", 0))
	var knm: String = str(ev.get("knm", "นักรบ"))
	var vnm: String = str(ev.get("vnm", "ศัตรู"))
	var ktm: String = str(ev.get("ktm", "blue"))
	var streak: int = int(ev.get("str", 1))
	var is_me: bool = (kid == my_peer_id and my_peer_id > 0)
	var is_on_me: bool = (vid == my_peer_id and my_peer_id > 0)
	# Only show center kill banner for YOUR kills/deaths or big Multi-Kill streaks (>=3), so bot-vs-bot spam never blocks characters!
	if not is_me and not is_on_me and streak < 3:
		return
	if not is_me and float(refs.get("t", 0.0)) > 0.6 and bool(refs.get("mine", false)):
		return
	var badge: String = "สังหารศัตรู!" if is_me else "สังหาร!"
	var border_col: Color = Color(0.32, 0.78, 1.0) if ktm == "blue" else Color(1.0, 0.34, 0.32)
	if streak >= 5:
		badge = "RAMPAGE!! (%d คิลรวด!)" % streak
		border_col = Color(1.0, 0.24, 0.68)
	elif streak == 4:
		badge = "ULTRA KILL! (4 คิลรวด!)"
		border_col = Color(1.0, 0.68, 0.16)
	elif streak == 3:
		badge = "TRIPLE KILL! (3 คิลรวด!)"
		border_col = Color(1.0, 0.88, 0.24)
	elif streak == 2:
		badge = "DOUBLE KILL! (2 คิลรวด!)"
		border_col = Color(1.0, 0.56, 0.22)
	elif is_me:
		border_col = Color(1.0, 0.90, 0.36)
	var panel: PanelContainer = refs["root"] as PanelContainer
	panel.add_theme_stylebox_override("panel", _sb(Color(0.06, 0.05, 0.12, 0.92), border_col, 2, 12))
	(refs["top"] as Label).text = badge
	(refs["top"] as Label).add_theme_color_override("font_color", border_col.lightened(0.28))
	var rec_txt: String = "  ·  +12% HP / +12% หุ่น!" if is_me else ""
	(refs["sub"] as Label).text = "%s  VS  %s%s" % [knm, vnm, rec_txt]
	panel.visible = true
	panel.modulate = Color(1.0, 1.0, 1.0, 1.0)
	refs["t"] = 2.6 if (is_me or streak >= 2) else 1.8
	refs["dur"] = float(refs["t"])
	refs["mine"] = is_me


static func tick_kill_banner(refs: Dictionary, dt: float) -> void:
	if refs.is_empty():
		return
	var t: float = float(refs.get("t", 0.0))
	if t <= 0.0:
		return
	t = maxf(0.0, t - dt)
	refs["t"] = t
	var panel: PanelContainer = refs["root"] as PanelContainer
	if t <= 0.0:
		panel.visible = false
		refs["mine"] = false
	elif t < 0.45:
		panel.modulate.a = clampf(t / 0.45, 0.0, 1.0)


static func build_3d_central_flag(parent: Node3D) -> Dictionary:
	var root := Node3D.new()
	root.name = "GvgCentralFlag3D"
	root.visible = false
	parent.add_child(root)

	# Low Sleek Brass-Stone Flag Base (never buries nearby characters' legs or ground rings!)
	var ped := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.42; pm.bottom_radius = 0.56; pm.height = 0.14; pm.radial_segments = 12
	ped.mesh = pm
	ped.position.y = 0.11
	var ped_m := StandardMaterial3D.new()
	ped_m.albedo_color = Color(0.28, 0.30, 0.36)
	ped_m.roughness = 0.85
	ped.material_override = ped_m
	root.add_child(ped)

	# Tall Brass Flagpole
	var pole := MeshInstance3D.new()
	var pole_m := CylinderMesh.new()
	pole_m.top_radius = 0.08; pole_m.bottom_radius = 0.11; pole_m.height = 5.4; pole_m.radial_segments = 8
	pole.mesh = pole_m
	pole.position.y = 2.9
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color(0.92, 0.76, 0.32)
	brass.metallic = 0.65; brass.roughness = 0.30
	pole.material_override = brass
	root.add_child(pole)

	# Glowing Flag Cloth (changes color by owner!)
	var cloth := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(1.85, 1.05, 0.08)
	cloth.mesh = cm
	cloth.position = Vector3(0.95, 4.75, 0.0)
	var cloth_mat := StandardMaterial3D.new()
	cloth_mat.albedo_color = Color(0.96, 0.84, 0.36)
	cloth_mat.emission_enabled = true
	cloth_mat.emission = Color(0.96, 0.84, 0.36)
	cloth_mat.emission_energy_multiplier = 0.85
	cloth.material_override = cloth_mat
	cloth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(cloth)

	# Ground Capture Zone Ring (Compact 54x36m Arena: tight r = 4.8m for intense brawls!)
	var ring := MeshInstance3D.new()
	var rm := TorusMesh.new()
	rm.inner_radius = 4.58; rm.outer_radius = 4.86; rm.rings = 32; rm.ring_segments = 8
	ring.mesh = rm
	ring.position.y = 0.14
	var ring_mat := StandardMaterial3D.new()
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.albedo_color = Color(1.0, 0.86, 0.32, 0.78)
	ring.material_override = ring_mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(ring)

	# Blue Base Safe Sanctuary Ring + Red Base Safe Sanctuary Ring (compact x = +-21.0, r = 4.6m!)
	var blue_ring: MeshInstance3D = null
	var red_ring: MeshInstance3D = null
	for b_cfg in [
		{"nm": "BlueSafeBaseRing", "x": -21.0, "col": Color(0.18, 0.68, 1.0, 0.74)},
		{"nm": "RedSafeBaseRing",  "x":  21.0, "col": Color(1.00, 0.24, 0.24, 0.74)},
	]:
		var br := MeshInstance3D.new()
		br.name = str(b_cfg["nm"])
		var brm := TorusMesh.new()
		brm.inner_radius = 4.35; brm.outer_radius = 4.62; brm.rings = 28; brm.ring_segments = 6
		br.mesh = brm
		br.position = Vector3(float(b_cfg["x"]), 0.14, 0.0)
		var bmat := StandardMaterial3D.new()
		bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bmat.albedo_color = b_cfg["col"] as Color
		br.material_override = bmat
		br.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(br)
		if str(b_cfg["nm"]) == "BlueSafeBaseRing":
			blue_ring = br
		else:
			red_ring = br

	return {
		"root": root, "cloth": cloth, "cloth_mat": cloth_mat, "ring_mat": ring_mat,
		"blue_ring": blue_ring, "red_ring": red_ring,
	}


static func sync_3d_central_flag(refs: Dictionary, gvg_on: bool, st: Dictionary, time_acc: float) -> void:
	if refs.is_empty():
		return
	var root: Node3D = refs["root"] as Node3D
	root.visible = gvg_on
	if not gvg_on:
		return
	var br_node: MeshInstance3D = refs.get("blue_ring", null) as MeshInstance3D
	if br_node != null:
		br_node.position.x = float(st.get("bx", 31.0)) - 52.0
	var rr_node: MeshInstance3D = refs.get("red_ring", null) as MeshInstance3D
	if rr_node != null:
		rr_node.position.x = float(st.get("rx", 73.0)) - 52.0
	var fo: String = str(st.get("fo", "neutral"))
	var fc: bool = bool(st.get("fc", false))
	var col: Color = Color(0.98, 0.86, 0.36)
	if fc:
		col = Color(1.0, 0.88, 0.22) if (int(floor(time_acc * 5.0)) % 2 == 0) else Color(1.0, 0.34, 0.24)
	elif fo == "blue":
		col = Color(0.24, 0.68, 1.0)
	elif fo == "red":
		col = Color(1.0, 0.28, 0.26)
	var cm: StandardMaterial3D = refs["cloth_mat"] as StandardMaterial3D
	cm.albedo_color = col
	cm.emission = col
	var rm: StandardMaterial3D = refs["ring_mat"] as StandardMaterial3D
	rm.albedo_color = Color(col.r, col.g, col.b, 0.72 + 0.16 * sin(time_acc * 4.5))
	var cloth: Node3D = refs["cloth"] as Node3D
	cloth.rotation.y = sin(time_acc * 3.4) * 0.18
