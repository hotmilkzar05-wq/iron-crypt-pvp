class_name PlaytestSettingsModal
extends RefCounted
## IRON CRYPT — Big, Touch-Friendly Audio + RoV Mobile Button Size + PC Keybind Settings Modal!
## Persists cleanly to `user://playtest_settings.cfg`.

const CFG_PATH := "user://playtest_settings.cfg"


static func _sb(bg: Color, bd: Color, bw: int = 2, r: int = 10) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = bd
	s.set_border_width_all(bw)
	s.set_corner_radius_all(r)
	return s


static func load_settings() -> Dictionary:
	var out: Dictionary = {
		"bgm_vol": 0.75,
		"sfx_vol": 0.85,
		"muted": false,
		"btn_scale": 1.00,
		"joy_scale": 1.00,
		"gfx_hq": false,
	}
	var cfg := ConfigFile.new()
	if cfg.load(CFG_PATH) == OK:
		out["bgm_vol"] = clampf(float(cfg.get_value("audio", "bgm_vol", 0.75)), 0.0, 1.0)
		out["sfx_vol"] = clampf(float(cfg.get_value("audio", "sfx_vol", 0.85)), 0.0, 1.0)
		out["muted"] = bool(cfg.get_value("audio", "muted", false))
		out["btn_scale"] = clampf(float(cfg.get_value("mobile", "btn_scale", 1.00)), 0.70, 1.30)
		out["joy_scale"] = clampf(float(cfg.get_value("mobile", "joy_scale", 1.00)), 0.75, 1.25)
		out["gfx_hq"] = bool(cfg.get_value("video", "gfx_hq", false))
	return out


static func save_settings(st: Dictionary) -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "bgm_vol", float(st.get("bgm_vol", 0.75)))
	cfg.set_value("audio", "sfx_vol", float(st.get("sfx_vol", 0.85)))
	cfg.set_value("audio", "muted", bool(st.get("muted", false)))
	cfg.set_value("mobile", "btn_scale", float(st.get("btn_scale", 1.00)))
	cfg.set_value("mobile", "joy_scale", float(st.get("joy_scale", 1.00)))
	cfg.set_value("video", "gfx_hq", bool(st.get("gfx_hq", false)))
	cfg.save(CFG_PATH)


static func build_modal(
	ui_layer: CanvasLayer,
	is_pc: bool,
	init_st: Dictionary,
	on_apply: Callable,
	on_test_sfx: Callable,
	on_open_pc_keys: Callable,
	on_toggle_mobile: Callable = Callable()
) -> Dictionary:
	var overlay := ColorRect.new()
	overlay.name = "PlaytestSettingsOverlay"
	overlay.visible = false
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.color = Color(0.0, 0.0, 0.0, 0.68)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	ui_layer.add_child(overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(510, 0)
	panel.add_theme_stylebox_override("panel", _sb(Color(0.06, 0.07, 0.14, 0.98), Color(0.46, 0.82, 1.0), 2, 16))
	center.add_child(panel)

	var mg := MarginContainer.new()
	mg.add_theme_constant_override("margin_left", 18); mg.add_theme_constant_override("margin_right", 18)
	mg.add_theme_constant_override("margin_top", 14); mg.add_theme_constant_override("margin_bottom", 14)
	panel.add_child(mg)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	mg.add_child(vb)

	var hdr := HBoxContainer.new()
	vb.add_child(hdr)
	var ttl := Label.new()
	ttl.text = "ตั้งค่า"
	ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ttl.add_theme_font_size_override("font_size", 22)
	ttl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.42))
	hdr.add_child(ttl)

	var b_cls := Button.new()
	b_cls.text = "X ปิด"
	b_cls.focus_mode = Control.FOCUS_NONE
	b_cls.custom_minimum_size = Vector2(92, 42)
	b_cls.add_theme_font_size_override("font_size", 16)
	b_cls.add_theme_stylebox_override("normal", _sb(Color(0.28, 0.09, 0.10, 0.96), Color(1.0, 0.44, 0.44), 2, 10))
	b_cls.pressed.connect(func(): overlay.visible = false)
	hdr.add_child(b_cls)

	var st: Dictionary = init_st.duplicate()

	# --- 1. BGM Volume ---
	var lbl_bgm := Label.new()
	lbl_bgm.text = "เพลง: %d%%" % int(round(float(st["bgm_vol"]) * 100.0))
	lbl_bgm.add_theme_font_size_override("font_size", 17)
	lbl_bgm.add_theme_color_override("font_color", Color(0.90, 0.94, 1.0))
	vb.add_child(lbl_bgm)

	var sl_bgm := HSlider.new()
	sl_bgm.min_value = 0.0; sl_bgm.max_value = 1.0; sl_bgm.step = 0.05
	sl_bgm.value = float(st["bgm_vol"])
	sl_bgm.custom_minimum_size = Vector2(0, 32)
	sl_bgm.focus_mode = Control.FOCUS_NONE
	sl_bgm.value_changed.connect(func(v: float):
		st["bgm_vol"] = v
		lbl_bgm.text = "เพลง: %d%%" % int(round(v * 100.0))
		save_settings(st)
		on_apply.call(st)
	)
	vb.add_child(sl_bgm)

	# --- 2. SFX Volume + Test Button ---
	var sfx_hdr := HBoxContainer.new()
	vb.add_child(sfx_hdr)
	var lbl_sfx := Label.new()
	lbl_sfx.text = "เสียงสกิล: %d%%" % int(round(float(st["sfx_vol"]) * 100.0))
	lbl_sfx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl_sfx.add_theme_font_size_override("font_size", 17)
	lbl_sfx.add_theme_color_override("font_color", Color(0.90, 0.94, 1.0))
	sfx_hdr.add_child(lbl_sfx)

	var b_tst := Button.new()
	b_tst.text = "เทสเสียง"
	b_tst.focus_mode = Control.FOCUS_NONE
	b_tst.custom_minimum_size = Vector2(118, 38)
	b_tst.add_theme_font_size_override("font_size", 16)
	b_tst.add_theme_stylebox_override("normal", _sb(Color(0.12, 0.22, 0.16, 0.96), Color(0.36, 0.96, 0.62), 1, 8))
	b_tst.pressed.connect(on_test_sfx)
	sfx_hdr.add_child(b_tst)

	var sl_sfx := HSlider.new()
	sl_sfx.min_value = 0.0; sl_sfx.max_value = 1.0; sl_sfx.step = 0.05
	sl_sfx.value = float(st["sfx_vol"])
	sl_sfx.custom_minimum_size = Vector2(0, 32)
	sl_sfx.focus_mode = Control.FOCUS_NONE
	sl_sfx.value_changed.connect(func(v: float):
		st["sfx_vol"] = v
		lbl_sfx.text = "เสียงสกิล: %d%%" % int(round(v * 100.0))
		save_settings(st)
		on_apply.call(st)
	)
	vb.add_child(sl_sfx)

	# --- 3. RoV Mobile Button Size & Joystick Size (shown on Mobile!) ---
	if not is_pc:
		var lbl_bs := Label.new()
		lbl_bs.text = "ขนาดปุ่ม: %d%%" % int(round(float(st["btn_scale"]) * 100.0))
		lbl_bs.add_theme_font_size_override("font_size", 17)
		lbl_bs.add_theme_color_override("font_color", Color(1.0, 0.90, 0.48))
		vb.add_child(lbl_bs)

		var sl_bs := HSlider.new()
		sl_bs.min_value = 0.70; sl_bs.max_value = 1.30; sl_bs.step = 0.05
		sl_bs.value = float(st["btn_scale"])
		sl_bs.custom_minimum_size = Vector2(0, 32)
		sl_bs.focus_mode = Control.FOCUS_NONE
		sl_bs.value_changed.connect(func(v: float):
			st["btn_scale"] = v
			lbl_bs.text = "ขนาดปุ่ม: %d%%" % int(round(v * 100.0))
			save_settings(st)
			on_apply.call(st)
		)
		vb.add_child(sl_bs)

		var pre_row := HBoxContainer.new()
		pre_row.add_theme_constant_override("separation", 8)
		vb.add_child(pre_row)
		for pr in [["เล็ก", 0.80], ["กลาง", 1.00], ["ใหญ่", 1.20]]:
			var pb := Button.new()
			pb.text = str(pr[0])
			pb.focus_mode = Control.FOCUS_NONE
			pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			pb.custom_minimum_size = Vector2(0, 42)
			pb.add_theme_font_size_override("font_size", 16)
			pb.add_theme_stylebox_override("normal", _sb(Color(0.11, 0.14, 0.24, 0.96), Color(0.46, 0.78, 1.0), 1, 8))
			var pv: float = float(pr[1])
			pb.pressed.connect(func():
				sl_bs.value = pv
			)
			pre_row.add_child(pb)

		var lbl_js := Label.new()
		lbl_js.text = "ขนาดจอย: %d%%" % int(round(float(st["joy_scale"]) * 100.0))
		lbl_js.add_theme_font_size_override("font_size", 17)
		lbl_js.add_theme_color_override("font_color", Color(0.84, 0.92, 1.0))
		vb.add_child(lbl_js)

		var sl_js := HSlider.new()
		sl_js.min_value = 0.75; sl_js.max_value = 1.25; sl_js.step = 0.05
		sl_js.value = float(st["joy_scale"])
		sl_js.custom_minimum_size = Vector2(0, 32)
		sl_js.focus_mode = Control.FOCUS_NONE
		sl_js.value_changed.connect(func(v: float):
			st["joy_scale"] = v
			lbl_js.text = "ขนาดจอย: %d%%" % int(round(v * 100.0))
			save_settings(st)
			on_apply.call(st)
		)
		vb.add_child(sl_js)

	# PC / iPad Hardware Keyboard Control Preset Button (always reachable when using PC / Keyboard mode!)
	var b_pck := Button.new()
	b_pck.text = "ปุ่มคีย์บอร์ด & เมาส์"
	b_pck.focus_mode = Control.FOCUS_NONE
	b_pck.custom_minimum_size = Vector2(0, 44 if not is_pc else 48)
	b_pck.add_theme_font_size_override("font_size", 16 if not is_pc else 17)
	b_pck.add_theme_color_override("font_color", Color(1.0, 0.94, 0.62))
	b_pck.add_theme_stylebox_override("normal", _sb(Color(0.14, 0.12, 0.26, 0.96), Color(0.76, 0.56, 1.0), 2, 10))
	b_pck.pressed.connect(func():
		overlay.visible = false
		on_open_pc_keys.call()
	)
	vb.add_child(b_pck)

	# --- 4. Graphics Clarity Toggle ---
	var b_gfx := Button.new()
	b_gfx.focus_mode = Control.FOCUS_NONE
	b_gfx.custom_minimum_size = Vector2(0, 46)
	b_gfx.add_theme_font_size_override("font_size", 17)
	var upd_gfx_txt: Callable = func():
		var hq: bool = bool(st.get("gfx_hq", false))
		b_gfx.text = "ภาพ: ลื่น 60 FPS (เครื่องแรง)" if hq else "ภาพ: ประหยัดแบต / เครื่องเย็น"
		b_gfx.add_theme_stylebox_override("normal", _sb(Color(0.10, 0.18, 0.14, 0.96) if not hq else Color(0.14, 0.14, 0.26, 0.96), Color(0.36, 0.96, 0.62) if not hq else Color(0.46, 0.80, 1.0), 2, 10))
	upd_gfx_txt.call()
	b_gfx.pressed.connect(func():
		st["gfx_hq"] = not bool(st.get("gfx_hq", false))
		upd_gfx_txt.call()
		save_settings(st)
		on_apply.call(st)
	)
	vb.add_child(b_gfx)

	# --- 5. Manual Control Mode Switch ---
	if on_toggle_mobile.is_valid():
		var ctrl_state: Dictionary = {"mob": not is_pc}
		var b_ctrl := Button.new()
		b_ctrl.focus_mode = Control.FOCUS_NONE
		b_ctrl.custom_minimum_size = Vector2(0, 46)
		b_ctrl.add_theme_font_size_override("font_size", 17)
		var upd_ctrl_txt: Callable = func():
			var m_on: bool = bool(ctrl_state["mob"])
			b_ctrl.text = "ควบคุม: ปุ่มมือถือ (กดสลับ PC)" if m_on else "ควบคุม: คอม PC (กดสลับมือถือ)"
			b_ctrl.add_theme_stylebox_override("normal", _sb(Color(0.14, 0.12, 0.22, 0.96), Color(0.96, 0.78, 0.34) if m_on else Color(0.46, 0.78, 1.0), 2, 10))
		upd_ctrl_txt.call()
		b_ctrl.pressed.connect(func():
			ctrl_state["mob"] = not bool(ctrl_state["mob"])
			upd_ctrl_txt.call()
			on_toggle_mobile.call(bool(ctrl_state["mob"]))
		)
		vb.add_child(b_ctrl)

	return {"root": overlay, "state": st}
