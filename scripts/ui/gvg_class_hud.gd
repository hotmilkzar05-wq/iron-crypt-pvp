class_name GvgClassHud
extends RefCounted
## IRON CRYPT — Modular 20v20 Single-Flag GvG Scoreboard HUD + 3D Central Capture Flag + 5-Role Weapon Class Picker Modal!
## Keeps `iron_crypt_main.gd` clean & modular while providing crisp touch-friendly iPhone + PC UI!

const EquipReg := preload("res://scripts/data/equipment_registry.gd")
const SkillIcons := preload("res://scripts/ui/skill_icon_atlas.gd")

const ROLE_CARDS: Array[Dictionary] = [
	{
		"wid": "cutlass", "icon": "na_cutlass", "col": Color(0.96, 0.22, 0.31),
		"title": "🗡 นักฆ่าดาบคู่ (Assassin)",
		"desc": "ล้วงแนวหลัง · ปั่นพายุ · ตีดูดเลือด 25% · พรางตัวอัตโนมัติ (<30% HP)",
		"gear": "ดาบคู่ + ฮู้ดเงา + เสื้อดูดเลือด + รองเท้าแดชไว",
	},
	{
		"wid": "brass_hammer", "icon": "na_hammer", "col": Color(1.00, 0.80, 0.20),
		"title": "🔨 แทงก์ค้อนยักษ์ (Frontline Tank)",
		"desc": "ยืนค้ำวงธงกลาง · ทุบแผ่นดินไหวสตั๊นหมู่ · ยั่วยุ + เกราะหนาสุด!",
		"gear": "ค้อนยักษ์ + หมวกเหล็ก + เกราะปราการ + รองเท้าสมอเหล็ก",
	},
	{
		"wid": "harpoon", "icon": "na_harpoon", "col": Color(0.66, 0.33, 0.97),
		"title": "🪝 นักเกี่ยวโซ่ (Hook Disruptor)",
		"desc": "เกี่ยวโซ่ดึงศัตรูออกจากธง · ตัดจังหวะชาร์จ · เกราะลดดาเมจ 45%",
		"gear": "เคียวเกี่ยวโซ่ + หมวกกัปตันล้างสถานะ + เกราะสะท้อน + รองเท้าคลื่น",
	},
	{
		"wid": "steam_rifle", "icon": "na_rifle", "col": Color(0.16, 0.86, 1.00),
		"title": "🔫 มือปืนยาว (Ranged Marksman)",
		"desc": "ยิงไกลคริแรง · ไคต์คุมโซน · โปรยฝนกระสุนสโลว์ใส่กลางวงธง",
		"gear": "ปืนยาวไอน้ำ + แว่นคริชาร์จไว + เสื้อนักดวล + รองเท้าเฟือง",
	},
	{
		"wid": "tide_staff", "icon": "na_staff", "col": Color(0.18, 0.91, 0.48),
		"title": "🌿 หมอ/เมจพายุ (Healer & Mage)",
		"desc": "กางวงฮีลหมู่ให้ทีมในวงธง · พายุน้ำ/สายฟ้าป่วนฝูง · แดชบัฟวิ่งไว",
		"gear": "คทาพายุ + หมวกหมอ + เสื้อสมุนไพรฮีลหมู่ + รองเท้าหมอ",
	},
]


static var _shared_team_ring_mesh: QuadMesh = null
static var _rune_ring_shader: Shader = null
static var _mat_ring_blue: ShaderMaterial = null
static var _mat_ring_red: ShaderMaterial = null
static var _mat_ring_passive: ShaderMaterial = null
static var _mat_ring_self: ShaderMaterial = null


static func create_team_ring_3d(kind: String = "blue") -> MeshInstance3D:
	## Zero-overhead shared PvE-Style 3D Glowing 6-Pointed Rune Gear Circle under feet:
	## - Self = Luminous Emerald-Mint Rune Circle (`render_priority=1`)
	## - Blue = PvE-Exact Cyan Rune Circle (`render_priority=-1`)
	## - Red  = Blazing Crimson Rune Circle (`render_priority=-1`)
	if _shared_team_ring_mesh == null:
		_shared_team_ring_mesh = QuadMesh.new()
		_shared_team_ring_mesh.size = Vector2(1.76, 1.76)
		_shared_team_ring_mesh.orientation = PlaneMesh.FACE_Y
	if _rune_ring_shader == null:
		_rune_ring_shader = Shader.new()
		_rune_ring_shader.code = """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;

uniform vec4 tint : source_color = vec4(0.36, 0.90, 1.0, 0.72);
uniform vec4 core_tint : source_color = vec4(0.92, 1.0, 0.98, 1.0);
uniform float spin_speed = 0.85;
uniform float is_enemy_reticle = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) discard;
	float a1 = atan(p.y, p.x) + TIME * spin_speed;
	float a2 = atan(p.y, p.x) - TIME * spin_speed * 1.4;
	float r_out = smoothstep(0.99, 0.93, r) * smoothstep(0.84, 0.90, r);
	float enemy_spikes = 0.0;
	if (is_enemy_reticle > 0.5) {
		// Enemy 4-Chevron Tactical Targeting Ring: distinct shape + color vs smooth ally/self circles!
		r_out = smoothstep(0.86, 0.81, r) * smoothstep(0.73, 0.78, r) * 1.15;
		float sec = mod(a1 + 0.785398, 1.570796) - 0.785398;
		float half_w = clamp((0.995 - r) * 1.25, 0.0, 0.26);
		enemy_spikes = smoothstep(half_w + 0.025, half_w - 0.010, abs(sec)) * smoothstep(0.77, 0.81, r) * smoothstep(1.00, 0.96, r) * 1.20;
	}
	float r_mid = smoothstep(0.72, 0.67, r) * smoothstep(0.61, 0.66, r);
	float r_in  = smoothstep(0.38, 0.33, r) * smoothstep(0.27, 0.32, r);
	float gear_teeth = step(0.35, sin(a1 * 18.0)) * smoothstep(0.89, 0.84, r) * smoothstep(0.73, 0.77, r) * (1.0 - is_enemy_reticle * 0.55);
	float hex_star = smoothstep(0.055, 0.012, abs(r - (0.50 + 0.14 * cos(a2 * 6.0))));
	float glow = (1.0 - smoothstep(0.0, 0.96, r)) * (is_enemy_reticle > 0.5 ? 0.22 : 0.18);
	float m = clamp(r_out * 1.05 + enemy_spikes + r_mid * 0.82 + r_in * 0.74 + gear_teeth * 0.72 + hex_star * 0.86 + glow, 0.0, 1.0);
	float al = m * tint.a * (0.90 + 0.10 * sin(TIME * 3.8));
	if (al <= 0.008) discard;
	ALBEDO = mix(tint.rgb, core_tint.rgb, clamp(r_out * 0.50 + enemy_spikes * 0.65 + hex_star * 0.45, 0.0, 1.0));
	ALPHA = clamp(al, 0.0, 0.96);
}
"""
	if _mat_ring_blue == null:
		_mat_ring_blue = ShaderMaterial.new()
		_mat_ring_blue.shader = _rune_ring_shader
		_mat_ring_blue.set_shader_parameter("tint", Color(0.24, 0.65, 0.95, 0.56)) # Calm Cerulean Ally Ring (56% alpha -> never competes with Self!)
		_mat_ring_blue.set_shader_parameter("core_tint", Color(0.76, 0.92, 1.00, 1.0))
		_mat_ring_blue.set_shader_parameter("spin_speed", 0.75)
		_mat_ring_blue.set_shader_parameter("is_enemy_reticle", 0.0)
		_mat_ring_blue.render_priority = -1
	if _mat_ring_red == null:
		_mat_ring_red = ShaderMaterial.new()
		_mat_ring_red.shader = _rune_ring_shader
		_mat_ring_red.set_shader_parameter("tint", Color(0.94, 0.23, 0.28, 0.86)) # Coral-Scarlet 4-Chevron Enemy Ring!
		_mat_ring_red.set_shader_parameter("core_tint", Color(1.00, 0.84, 0.80, 1.0))
		_mat_ring_red.set_shader_parameter("spin_speed", -0.75)
		_mat_ring_red.set_shader_parameter("is_enemy_reticle", 1.0)
		_mat_ring_red.render_priority = -1
	if _mat_ring_passive == null:
		_mat_ring_passive = ShaderMaterial.new()
		_mat_ring_passive.shader = _rune_ring_shader
		_mat_ring_passive.set_shader_parameter("tint", Color(0.96, 0.78, 0.24, 0.62)) # Calm Amber-Gold Passive Mob Ring (no hostile chevrons!)
		_mat_ring_passive.set_shader_parameter("core_tint", Color(1.00, 0.94, 0.72, 1.0))
		_mat_ring_passive.set_shader_parameter("spin_speed", 0.45)
		_mat_ring_passive.set_shader_parameter("is_enemy_reticle", 0.0)
		_mat_ring_passive.render_priority = -1
	if _mat_ring_self == null:
		_mat_ring_self = ShaderMaterial.new()
		_mat_ring_self.shader = _rune_ring_shader
		_mat_ring_self.set_shader_parameter("tint", Color(0.16, 1.00, 0.46, 0.92)) # Crisp Emerald-Green 3D Floor Self Ring (stands cleanly UNDER feet!)
		_mat_ring_self.set_shader_parameter("core_tint", Color(0.84, 1.00, 0.90, 1.0))
		_mat_ring_self.set_shader_parameter("spin_speed", 0.90)
		_mat_ring_self.set_shader_parameter("is_enemy_reticle", 0.0)
		_mat_ring_self.render_priority = 1
	var mi := MeshInstance3D.new()
	mi.name = "TeamRing3D"
	mi.mesh = _shared_team_ring_mesh
	mi.position.y = 0.055
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.material_override = _mat_ring_self if kind == "self" else (_mat_ring_red if kind == "red" else (_mat_ring_passive if kind == "passive" else _mat_ring_blue))
	return mi


static func set_team_ring_kind(mi: MeshInstance3D, kind: String) -> void:
	if mi == null:
		return
	if _mat_ring_blue == null or _mat_ring_passive == null:
		var _tmp := create_team_ring_3d(kind)
		_tmp.free()
	mi.material_override = _mat_ring_self if kind == "self" else (_mat_ring_red if kind == "red" else (_mat_ring_passive if kind == "passive" else _mat_ring_blue))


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
	sub.text = "◆ กติกาเท่าเทียม 100%: ทุกตัว Lv.1 · สเตตัส 1 · ของขั้น 1 +0 เท่ากันทุกสาย · กติกาหุ่น [R] เหมือนคนจริง!\nวงสีฟ้า = ฝ่ายเรา  |  วงสีแดง = ศัตรู  |  ชิงธงกลางครบ 150 คะแนนชนะ!"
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


static func build_class_picker_modal(ui_layer: CanvasLayer, on_pick: Callable, on_gender_pick: Callable = Callable()) -> Dictionary:
	var overlay := PanelContainer.new()
	overlay.name = "ClassPickerModal"
	overlay.visible = false
	overlay.anchor_left = 0.5; overlay.anchor_right = 0.5
	overlay.anchor_top = 0.5; overlay.anchor_bottom = 0.5
	overlay.offset_left = -310; overlay.offset_right = 310
	overlay.offset_top = -238; overlay.offset_bottom = 238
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
	hdr.add_theme_constant_override("separation", 6)
	vb.add_child(hdr)
	var ttl := Label.new()
	ttl.text = "⚔ เลือกสายอาวุธ & เพศตัวละคร"
	ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ttl.add_theme_font_size_override("font_size", 16)
	ttl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.44))
	hdr.add_child(ttl)

	var btn_gm := Button.new()
	btn_gm.text = "♂ ชาย"
	btn_gm.focus_mode = Control.FOCUS_NONE
	btn_gm.custom_minimum_size = Vector2(68, 32)
	btn_gm.add_theme_font_size_override("font_size", 13)
	hdr.add_child(btn_gm)

	var btn_gf := Button.new()
	btn_gf.text = "♀ หญิง"
	btn_gf.focus_mode = Control.FOCUS_NONE
	btn_gf.custom_minimum_size = Vector2(68, 32)
	btn_gf.add_theme_font_size_override("font_size", 13)
	hdr.add_child(btn_gf)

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

	var refs := {"root": overlay, "cards": card_btns, "btn_gm": btn_gm, "btn_gf": btn_gf}
	btn_gm.pressed.connect(func():
		if on_gender_pick.is_valid():
			on_gender_pick.call("m")
		refresh_class_picker_active(refs, "", "m")
	)
	btn_gf.pressed.connect(func():
		if on_gender_pick.is_valid():
			on_gender_pick.call("f")
		refresh_class_picker_active(refs, "", "f")
	)
	return refs


static func refresh_class_picker_active(refs: Dictionary, cur_wid: String, cur_gender: String = "") -> void:
	if refs.is_empty():
		return
	if not cur_wid.is_empty():
		var cards: Dictionary = refs.get("cards", {}) as Dictionary
		for wid in cards.keys():
			var c: Dictionary = cards[wid] as Dictionary
			var active: bool = (str(wid) == cur_wid)
			var tag: Label = c["tag"] as Label
			tag.text = "✓ ใช้อยู่" if active else "เลือก ▶"
			tag.add_theme_color_override("font_color", Color(0.42, 1.0, 0.62) if active else Color(1.0, 0.90, 0.44))
	if not cur_gender.is_empty() and refs.has("btn_gm") and refs.has("btn_gf"):
		var is_m: bool = (cur_gender != "f")
		var bm: Button = refs["btn_gm"] as Button
		var bf: Button = refs["btn_gf"] as Button
		bm.add_theme_stylebox_override("normal", _sb(Color(0.14, 0.24, 0.42, 0.96) if is_m else Color(0.08, 0.10, 0.16, 0.88), Color(0.36, 0.84, 1.00) if is_m else Color(0.28, 0.34, 0.46), 2 if is_m else 1, 8))
		bf.add_theme_stylebox_override("normal", _sb(Color(0.38, 0.14, 0.28, 0.96) if not is_m else Color(0.08, 0.10, 0.16, 0.88), Color(1.00, 0.50, 0.78) if not is_m else Color(0.28, 0.34, 0.46), 2 if not is_m else 1, 8))


static func build_gvg_scoreboard(ui_layer: CanvasLayer) -> Dictionary:
	var panel := PanelContainer.new()
	panel.name = "GvgScoreboardHUD"
	panel.visible = false
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.anchor_left = 0.5; panel.anchor_right = 0.5
	panel.anchor_top = 0.0; panel.anchor_bottom = 0.0
	panel.offset_left = -255; panel.offset_right = 255
	panel.offset_top = 6; panel.offset_bottom = 58
	panel.add_theme_stylebox_override("panel", _sb(Color(0.04, 0.05, 0.11, 0.92), Color(0.92, 0.76, 0.34), 2, 10))
	ui_layer.add_child(panel)

	var mg := MarginContainer.new()
	mg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mg.add_theme_constant_override("margin_left", 12); mg.add_theme_constant_override("margin_right", 12)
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
	lbl_blue.add_theme_font_size_override("font_size", 17)
	lbl_blue.add_theme_color_override("font_color", Color(0.46, 0.86, 1.0))
	row.add_child(lbl_blue)

	var lbl_mid := Label.new()
	lbl_mid.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_mid.custom_minimum_size = Vector2(104, 0)
	lbl_mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl_mid.add_theme_font_size_override("font_size", 17)
	lbl_mid.add_theme_color_override("font_color", Color(1.0, 0.92, 0.44))
	row.add_child(lbl_mid)

	var lbl_red := Label.new()
	lbl_red.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lbl_red.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl_red.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl_red.add_theme_font_size_override("font_size", 17)
	lbl_red.add_theme_color_override("font_color", Color(1.0, 0.48, 0.46))
	row.add_child(lbl_red)

	# Single Central Flag Progress Bar (-100 Red .. 0 .. +100 Blue)
	var bar_bg := ColorRect.new()
	bar_bg.custom_minimum_size = Vector2(0, 19)
	bar_bg.color = Color(0.10, 0.12, 0.18, 0.96)
	bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(bar_bg)

	var bar_fill := ColorRect.new()
	bar_fill.position = Vector2(0, 0)
	bar_fill.size = Vector2(250, 19)
	bar_fill.color = Color(0.95, 0.82, 0.34, 0.92)
	bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_bg.add_child(bar_fill)

	var lbl_flag := Label.new()
	lbl_flag.set_anchors_preset(Control.PRESET_FULL_RECT)
	lbl_flag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_flag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl_flag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl_flag.add_theme_font_size_override("font_size", 14)
	lbl_flag.add_theme_color_override("font_color", Color.WHITE)
	lbl_flag.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.05, 0.98))
	lbl_flag.add_theme_constant_override("outline_size", 4)
	bar_bg.add_child(lbl_flag)

	# Winner celebration banner
	var win_banner := PanelContainer.new()
	win_banner.visible = false
	win_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	win_banner.anchor_left = 0.5; win_banner.anchor_right = 0.5
	win_banner.anchor_top = 0.24; win_banner.anchor_bottom = 0.24
	win_banner.offset_left = -250; win_banner.offset_right = 250
	win_banner.offset_top = -42; win_banner.offset_bottom = 42
	win_banner.add_theme_stylebox_override("panel", _sb(Color(0.06, 0.05, 0.12, 0.94), Color(1.0, 0.84, 0.28), 3, 14))
	ui_layer.add_child(win_banner)

	var lbl_win := Label.new()
	lbl_win.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_win.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl_win.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl_win.add_theme_font_size_override("font_size", 24)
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

	var b_me: String = " (เรา)" if my_team == "blue" else ""
	var r_me: String = "(เรา) " if my_team == "red" else ""
	var b_txt: String = "ฟ้า %d/%d%s" % [bs, ws, b_me]
	var r_txt: String = "%s%d/%d แดง" % [r_me, rs, ws]
	var m_txt: String = "%02d:%02d" % [tl / 60, tl % 60]
	var lb: Label = refs["lbl_blue"] as Label
	if lb.text != b_txt: lb.text = b_txt
	var lr: Label = refs["lbl_red"] as Label
	if lr.text != r_txt: lr.text = r_txt
	var lm: Label = refs["lbl_mid"] as Label
	if lm.text != m_txt: lm.text = m_txt

	var bg_w: float = maxf(200.0, (refs["bar_bg"] as ColorRect).size.x)
	var fill: ColorRect = refs["bar_fill"] as ColorRect
	var ratio: float = clampf(absf(fp) / 100.0, 0.0, 1.0)
	if fp >= 0.0:
		fill.position.x = 0.0
		fill.size = Vector2(bg_w * (0.5 + 0.5 * ratio) if fo == "blue" else bg_w * ratio, 19.0)
		fill.color = Color(0.22, 0.64, 1.0, 0.92) if not fc else Color(0.92, 0.68, 0.12, 0.95)
	else:
		var w_r: float = bg_w * (0.5 + 0.5 * ratio) if fo == "red" else bg_w * ratio
		fill.position.x = bg_w - w_r
		fill.size = Vector2(w_r, 19.0)
		fill.color = Color(0.96, 0.26, 0.24, 0.92) if not fc else Color(0.92, 0.68, 0.12, 0.95)

	var flbl: Label = refs["lbl_flag"] as Label
	var fl_txt: String = "ชิงธง!" if fc else ("ฟ้าครองธง" if fo == "blue" else ("แดงครองธง" if fo == "red" else ("ธงกลาง %d%%" % int(absf(fp)))))
	if flbl.text != fl_txt:
		flbl.text = fl_txt

	if not wn.is_empty():
		win_b.visible = true
		var wtxt: String = "ทีมฟ้าชนะ!" if wn == "blue" else ("ทีมแดงชนะ!" if wn == "red" else "เสมอกัน!")
		var wf_txt: String = "%s (%dวิ)" % [wtxt, rt]
		var lw: Label = refs["lbl_win"] as Label
		if lw.text != wf_txt: lw.text = wf_txt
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
	panel.offset_left = -185; panel.offset_right = 185
	panel.offset_top = 60; panel.offset_bottom = 106
	panel.add_theme_stylebox_override("panel", _sb(Color(0.05, 0.05, 0.11, 0.82), Color(1.0, 0.82, 0.30), 2, 10))
	ui_layer.add_child(panel)

	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 0)
	panel.add_child(vb)

	var lbl_top := Label.new()
	lbl_top.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl_top.add_theme_font_size_override("font_size", 16)
	lbl_top.add_theme_color_override("font_color", Color(1.0, 0.92, 0.42))
	vb.add_child(lbl_top)

	var lbl_sub := Label.new()
	lbl_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl_sub.add_theme_font_size_override("font_size", 14)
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

	# Low Sleek Brass-Stone Flag Base (sits cleanly atop the +0.28m raised circular Ancient Shrine Plaza!)
	var plaza_y: float = 0.28
	var ped := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.42; pm.bottom_radius = 0.56; pm.height = 0.14; pm.radial_segments = 12
	ped.mesh = pm
	ped.position.y = plaza_y + 0.08
	var ped_m := StandardMaterial3D.new()
	ped_m.albedo_color = Color(0.58, 0.55, 0.48)
	ped_m.roughness = 0.85
	ped.material_override = ped_m
	root.add_child(ped)

	# Tall Brass Flagpole
	var pole := MeshInstance3D.new()
	var pole_m := CylinderMesh.new()
	pole_m.top_radius = 0.08; pole_m.bottom_radius = 0.11; pole_m.height = 5.4; pole_m.radial_segments = 8
	pole.mesh = pole_m
	pole.position.y = plaza_y + 2.82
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
	cloth.position = Vector3(0.95, plaza_y + 4.65, 0.0)
	var cloth_mat := StandardMaterial3D.new()
	cloth_mat.albedo_color = Color(0.96, 0.84, 0.36)
	cloth_mat.emission_enabled = true
	cloth_mat.emission = Color(0.96, 0.84, 0.36)
	cloth_mat.emission_energy_multiplier = 0.85
	cloth.material_override = cloth_mat
	cloth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(cloth)

	# Ground Capture Zone Ring (Slender translucent 14cm glowing ring flushed gently atop the +0.28m 6.0m Shrine Plaza!)
	var ring := MeshInstance3D.new()
	var rm := TorusMesh.new()
	rm.inner_radius = 5.88; rm.outer_radius = 6.02; rm.rings = 40; rm.ring_segments = 8
	ring.mesh = rm
	ring.position.y = plaza_y + 0.07
	var ring_mat := StandardMaterial3D.new()
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	ring_mat.render_priority = -2
	ring_mat.albedo_color = Color(0.92, 0.82, 0.50, 0.40)
	ring.material_override = ring_mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(ring)

	# Blue Base Safe Sanctuary Ring + Red Base Safe Sanctuary Ring (slender soft translucent borders!)
	var blue_ring: MeshInstance3D = null
	var red_ring: MeshInstance3D = null
	for b_cfg in [
		{"nm": "BlueSafeBaseRing", "x": -21.0, "col": Color(0.36, 0.72, 0.96, 0.38)},
		{"nm": "RedSafeBaseRing",  "x":  21.0, "col": Color(0.90, 0.36, 0.38, 0.38)},
	]:
		var br := MeshInstance3D.new()
		br.name = str(b_cfg["nm"])
		var brm := TorusMesh.new()
		brm.inner_radius = 4.42; brm.outer_radius = 4.54; brm.rings = 32; brm.ring_segments = 6
		br.mesh = brm
		br.position = Vector3(float(b_cfg["x"]), 0.09, 0.0)
		var bmat := StandardMaterial3D.new()
		bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		bmat.render_priority = -2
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
	var col: Color = Color(0.92, 0.82, 0.50)
	var ring_col: Color = col
	if fc:
		# Smooth gentle gold-coral breath when contested (ZERO harsh 5Hz red/yellow strobe!)
		var br_u: float = 0.5 + 0.5 * sin(time_acc * 2.4)
		col = Color(0.94, 0.84, 0.44).lerp(Color(0.94, 0.48, 0.42), br_u)
		ring_col = col
	elif fo == "blue":
		col = Color(0.32, 0.72, 0.98)
		ring_col = Color(0.38, 0.74, 0.96)
	elif fo == "red":
		col = Color(0.94, 0.36, 0.36)
		ring_col = Color(0.90, 0.38, 0.40)
	var cm: StandardMaterial3D = refs["cloth_mat"] as StandardMaterial3D
	cm.albedo_color = col
	cm.emission = col
	var rm: StandardMaterial3D = refs["ring_mat"] as StandardMaterial3D
	rm.albedo_color = Color(ring_col.r, ring_col.g, ring_col.b, 0.38 + 0.08 * sin(time_acc * 2.2))
	var cloth: Node3D = refs["cloth"] as Node3D
	cloth.rotation.y = sin(time_acc * 3.4) * 0.18
