class_name RoStatPanel
extends RefCounted
## Clean, Modular Ragnarok-Style 6-Stat Allocation Window (`STR / AGI / VIT / INT / DEX / LUK`)!
## - Designed for All Ages: Large clear buttons (`-`, `+`, `+5`), 5 One-Click Presets, Live Right-Side Combat Stat Readout!
## - Calls `on_changed.call()` whenever stats change so CombatSim & HUD update in real time!

const StatData := preload("res://scripts/data/stat_allocation_data.gd")
const COL_GOLD := Color(0.96, 0.78, 0.28)


static func _sb(bg: Color, border: Color, bw: int = 2, rad: int = 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg; s.border_color = border
	s.set_border_width_all(bw); s.set_corner_radius_all(rad)
	s.content_margin_left = 8; s.content_margin_right = 8
	s.content_margin_top = 4; s.content_margin_bottom = 4
	return s


static func _btn(txt: String, fs: int = 13, min_h: float = 32.0, bc: Color = Color(0.55, 0.70, 0.88), bg: Color = Color(0.14, 0.18, 0.28, 0.96)) -> Button:
	var b := Button.new()
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, min_h)
	b.add_theme_font_size_override("font_size", fs)
	b.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))
	b.add_theme_stylebox_override("normal", _sb(bg, bc, 1, 7))
	b.add_theme_stylebox_override("hover", _sb(bg.lightened(0.14), COL_GOLD, 2, 7))
	b.add_theme_stylebox_override("pressed", _sb(bg.darkened(0.12), Color.WHITE, 2, 7))
	return b


static func _lbl(txt: String, fs: int = 13, col: Color = Color(0.94, 0.96, 1.0)) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	return l


static func build_panel(parent_ui: Control, sim: Object, on_changed: Callable) -> Dictionary:
	var p := Panel.new()
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.offset_left = -395; p.offset_right = 395
	p.offset_top = -248; p.offset_bottom = 248
	p.add_theme_stylebox_override("panel", _sb(Color(0.06, 0.08, 0.14, 0.97), COL_GOLD, 2, 12))
	p.visible = false
	parent_ui.add_child(p)

	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 14; v.offset_right = -14; v.offset_top = 10; v.offset_bottom = -10
	v.add_theme_constant_override("separation", 8)
	p.add_child(v)

	# Header Row
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	v.add_child(hdr)
	var title := _lbl("📊 สเตตัสตัวละคร (แบบ Ragnarok — มิกซ์สายอิสระ)", 16, COL_GOLD)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title)
	var lbl_pts := _lbl("แต้มคงเหลือ: 0 / 190", 14, Color(0.42, 1.0, 0.58))
	hdr.add_child(lbl_pts)
	var b_rst := _btn("↺ รีเซ็ตฟรี", 13, 30, Color(1.0, 0.54, 0.44), Color(0.28, 0.12, 0.14, 0.95))
	hdr.add_child(b_rst)
	var b_cls := _btn("✕ ปิด", 13, 30, Color(0.90, 0.42, 0.42), Color(0.24, 0.10, 0.12, 0.95))
	b_cls.pressed.connect(func() -> void: p.visible = false)
	hdr.add_child(b_cls)

	# 1-Click Presets Row
	var pre_row := HBoxContainer.new()
	pre_row.add_theme_constant_override("separation", 6)
	v.add_child(pre_row)
	pre_row.add_child(_lbl("จัดสายไว 1 คลิก:", 12, Color(0.76, 0.84, 0.94)))

	var state_refs := {
		"panel": p,
		"lbl_pts": lbl_pts,
		"row_labels": {},
		"cost_labels": {},
		"lbl_summary": null,
	}

	var refresh_fn: Callable
	refresh_fn = func() -> void:
		var ro = sim.ro_stats
		if ro == null:
			return
		var free_p: int = ro.get_free_points()
		var tot_p: int = ro.get_total_points_for_level()
		lbl_pts.text = "แต้มเหลือ: %d / %d" % [free_p, tot_p]
		lbl_pts.add_theme_color_override("font_color", Color(0.42, 1.0, 0.58) if free_p > 0 else Color(0.74, 0.80, 0.88))
		for sk in StatData.STAT_KEYS:
			var val: int = int(ro.stats.get(sk, 1))
			var lv_lbl: Label = (state_refs["row_labels"] as Dictionary).get(sk, null)
			var cs_lbl: Label = (state_refs["cost_labels"] as Dictionary).get(sk, null)
			if lv_lbl != null:
				lv_lbl.text = "%2d" % val
			if cs_lbl != null:
				cs_lbl.text = "MAX" if val >= StatData.MAX_STAT else "ใช้ %d" % StatData.step_cost(val)
		var sum_l: Label = state_refs["lbl_summary"] as Label
		if sum_l != null:
			var rb: Dictionary = sim.get_hero_ro_bonuses()
			var h: Dictionary = sim.hero
			var atk_cd: float = float(h.get("atk_cd_base", 0.87))
			var chg_s: float = 1.30 / maxf(0.5, sim.get_unit_charge_speed_mult(h))
			var crit_pct: float = sim.get_unit_crit_chance(h) * 100.0
			var base_cm: float = 1.40 if sim._has_pvp_context() else 1.65
			var crit_m: float = base_cm * (1.0 + float(rb["crit_dmg_add"]))
			sum_l.text = (
				"⚔ พลังโจมตี (ATK):  %d\n" % int(round(float(h.get("dmg", 80.0)))) +
				"⚡ ตีปกติ (ASPD):  %.2f วิ/ที  (+%.0f%%)\n" % [atk_cd, (float(rb["aspd_mult"]) - 1.0) * 100.0] +
				"🎯 ชาร์จขั้น 2 เต็ม:  %.2f วิ  (+%.0f%%)\n" % [chg_s, float(rb["charge_spd_add"]) * 100.0] +
				"❤ เลือดสูงสุด (HP):  %d  (+%.0f%%)\n" % [int(h.get("max_hp", 520)), (float(rb["hp_mult"]) - 1.0) * 100.0] +
				"🛡 เกราะ (Armor):  %.1f  |  กันสตั๊น -%.0f%%\n" % [float(h.get("armor", 0.0)), float(rb["cc_resist"]) * 100.0] +
				"💥 คริ / แรงคริ:  %.0f%%  /  %.2fx\n" % [crit_pct, crit_m] +
				"⏱ ลด CD สกิล:  -%.0f%%  |  ลด CD พุ่ง: -%.0f%%\n" % [float(rb["skill_cdr_add"]) * 100.0, float(rb["dash_cdr_add"]) * 100.0] +
				"💚 พลังฮีล:  +%.0f%%  |  ดื่มยา [F/D]: +%.0f%%\n\n" % [(float(rb["heal_mult"]) - 1.0) * 100.0, (float(rb["potion_heal_mult"]) - 1.0) * 100.0] +
				"🔒 เกราะกันโกงเซิร์ฟจริงเปิดอยู่:\n" +
				"• PvP Burst ≤65% HP | DR ≤50% | โล่ ≤35%\n" +
				"• CDR รวม ≤45% | ดูดเลือด 8%/4% (เกราะ) | AGI ไม่บวกวิ่ง PvP"
			)

	var can_edit_ro := func() -> bool:
		if sim == null or sim.ro_stats == null or sim.hero.is_empty():
			return false
		if bool(sim.hero.get("pvp_equalized", false)) or sim._has_pvp_context():
			return false
		if not bool(sim.hero.get("alive", true)):
			return false
		if (sim.sim_time - float(sim.hero.get("last_combat_t", -99.0))) < 5.0:
			return false
		return true

	for pr in StatData.PRESETS:
		var pid: String = str(pr["id"])
		var bp := _btn(str(pr["lbl"]), 12, 30, pr["col"] as Color)
		bp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bp.pressed.connect(func() -> void:
			if not can_edit_ro.call(): return
			sim.ro_stats.apply_preset(pid)
			sim.sync_hero_stats_from_gear(false)
			refresh_fn.call()
			if on_changed.is_valid(): on_changed.call()
		)
		pre_row.add_child(bp)

	b_rst.pressed.connect(func() -> void:
		if not can_edit_ro.call(): return
		sim.ro_stats.reset_all()
		sim.sync_hero_stats_from_gear(false)
		refresh_fn.call()
		if on_changed.is_valid(): on_changed.call()
	)

	# Main 2-Column Body: Left 6 RO Stat Rows | Right Live Real Combat Readout
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	v.add_child(body)

	var left_v := VBoxContainer.new()
	left_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_v.size_flags_stretch_ratio = 1.35
	left_v.add_theme_constant_override("separation", 6)
	body.add_child(left_v)

	for sk in StatData.STAT_KEYS:
		var meta: Dictionary = StatData.STAT_META[sk]
		var col: Color = meta["col"] as Color
		var card := Panel.new()
		card.custom_minimum_size = Vector2(0, 54)
		card.add_theme_stylebox_override("panel", _sb(Color(0.10, 0.13, 0.20, 0.94), col.darkened(0.25), 1, 8))
		left_v.add_child(card)

		var rh := HBoxContainer.new()
		rh.set_anchors_preset(Control.PRESET_FULL_RECT)
		rh.offset_left = 10; rh.offset_right = -10; rh.offset_top = 4; rh.offset_bottom = -4
		rh.add_theme_constant_override("separation", 6)
		card.add_child(rh)

		var badge := _lbl(sk, 16, col)
		badge.custom_minimum_size = Vector2(44, 0)
		rh.add_child(badge)

		var info_v := VBoxContainer.new()
		info_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_v.add_theme_constant_override("separation", 1)
		rh.add_child(info_v)
		info_v.add_child(_lbl("%s (%s)" % [str(meta["name_th"]), str(meta["short_th"])], 13, Color(0.96, 0.98, 1.0)))
		var sub_l := _lbl(str(meta["desc_th"]), 10, Color(0.70, 0.78, 0.88))
		sub_l.clip_text = true
		sub_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		info_v.add_child(sub_l)

		var val_l := _lbl(" 1", 18, COL_GOLD)
		val_l.custom_minimum_size = Vector2(34, 0)
		val_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rh.add_child(val_l)
		(state_refs["row_labels"] as Dictionary)[sk] = val_l

		var cst_l := _lbl("ใช้ 1", 11, Color(0.68, 0.82, 0.94))
		cst_l.custom_minimum_size = Vector2(42, 0)
		cst_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rh.add_child(cst_l)
		(state_refs["cost_labels"] as Dictionary)[sk] = cst_l

		var sk_c: String = sk
		var bm := _btn("-", 15, 32, Color(0.84, 0.44, 0.44), Color(0.24, 0.12, 0.14, 0.95))
		bm.custom_minimum_size = Vector2(30, 32)
		bm.pressed.connect(func() -> void:
			if not can_edit_ro.call(): return
			if sim.ro_stats.sub_stat(sk_c, 1) > 0:
				sim.sync_hero_stats_from_gear(false); refresh_fn.call()
				if on_changed.is_valid(): on_changed.call()
		)
		rh.add_child(bm)

		var bp1 := _btn("+", 15, 32, col, Color(0.14, 0.24, 0.18, 0.96))
		bp1.custom_minimum_size = Vector2(32, 32)
		bp1.pressed.connect(func() -> void:
			if not can_edit_ro.call(): return
			if sim.ro_stats.add_stat(sk_c, 1) > 0:
				sim.sync_hero_stats_from_gear(false); refresh_fn.call()
				if on_changed.is_valid(): on_changed.call()
		)
		rh.add_child(bp1)

		var bp5 := _btn("+5", 13, 32, COL_GOLD, Color(0.22, 0.18, 0.10, 0.96))
		bp5.custom_minimum_size = Vector2(36, 32)
		bp5.pressed.connect(func() -> void:
			if not can_edit_ro.call(): return
			if sim.ro_stats.add_stat(sk_c, 5) > 0:
				sim.sync_hero_stats_from_gear(false); refresh_fn.call()
				if on_changed.is_valid(): on_changed.call()
		)
		rh.add_child(bp5)

	# Right Column: Live Calculated Combat Stats!
	var right_p := Panel.new()
	right_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_p.size_flags_stretch_ratio = 0.82
	right_p.add_theme_stylebox_override("panel", _sb(Color(0.08, 0.11, 0.18, 0.95), Color(0.36, 0.78, 0.96, 0.75), 1, 10))
	body.add_child(right_p)

	var rv := VBoxContainer.new()
	rv.set_anchors_preset(Control.PRESET_FULL_RECT)
	rv.offset_left = 12; rv.offset_right = -12; rv.offset_top = 10; rv.offset_bottom = -10
	rv.add_theme_constant_override("separation", 6)
	right_p.add_child(rv)

	rv.add_child(_lbl("⚡ ผลลัพธ์ค่าพลังจริง (สด)", 14, Color(0.46, 0.92, 1.0)))
	var sum_lbl := _lbl("", 12, Color(0.92, 0.96, 1.0))
	sum_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sum_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rv.add_child(sum_lbl)
	state_refs["lbl_summary"] = sum_lbl

	refresh_fn.call()
	state_refs["refresh"] = refresh_fn
	return state_refs
