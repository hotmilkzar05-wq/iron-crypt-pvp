class_name WebLoadingOverlay
extends RefCounted
## IRON CRYPT — Clean Big-Text Loading Bar (0% -> 100%) + Auto Device Spec Detector!
## - Silently preloads sprites/shaders/SFX in background while player browses Lobby.
## - When clicking Start Game, displays a big crisp progress bar, finishes 100% of Hero+Mech sheets,
##   performs a 1-frame real WebGL2 shader warm-up draw behind the curtain, and unlocks mobile audio!

static func _sb(bg: Color, bd: Color, bw: int = 3, r: int = 16) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = bd
	s.set_border_width_all(bw)
	s.set_corner_radius_all(r)
	return s


static func detect_optimal_spec(is_mob: bool) -> Dictionary:
	var tier: String = "pc_high"
	var sheet_px: int = 1152
	var max_fps: int = 60
	var scale_3d: float = 1.00
	var lite_vfx: bool = false
	var mob_cool_vfx: bool = false
	var label_th: String = "PC ภาพคมลื่น 60 FPS"

	var gpu_nm: String = RenderingServer.get_video_adapter_name().to_lower()
	var is_igpu: bool = gpu_nm.contains("intel") or gpu_nm.contains("hd graphics") or gpu_nm.contains("uhd") or gpu_nm.contains("r5 ") or gpu_nm.contains("swiftshader") or gpu_nm.contains("llvmpipe")
	var cores: int = OS.get_processor_count()
	var sw: int = 1280
	var dpr: float = 1.0
	var mem_gb: float = 0.0

	if OS.has_feature("web"):
		var js_info: Variant = JavaScriptBridge.eval("""
			(function() {
				var sw = Math.min(window.screen.width || 999, window.screen.height || 999);
				var dpr = window.devicePixelRatio || 1.0;
				var mem = navigator.deviceMemory || 0;
				var hc = navigator.hardwareConcurrency || 4;
				return sw + '|' + dpr + '|' + mem + '|' + hc;
			})()
		""", true)
		var parts: PackedStringArray = str(js_info).split("|")
		if parts.size() >= 4:
			sw = int(parts[0])
			dpr = float(parts[1])
			mem_gb = float(parts[2])
			cores = maxi(1, int(parts[3]))

	if is_mob or OS.get_cmdline_user_args().has("--iphone8"):
		var is_ultra_low: bool = (sw <= 380) or (mem_gb > 0.0 and mem_gb <= 2.0) or OS.get_cmdline_user_args().has("--iphone8")
		var is_pro_max: bool = (not is_ultra_low) and (sw >= 420) and (mem_gb == 0.0 or mem_gb >= 6.0) and (cores >= 6)
		if is_ultra_low:
			tier = "ultra_low"
			sheet_px = 576
			max_fps = 30
			scale_3d = 1.00
			lite_vfx = true
			mob_cool_vfx = true
			label_th = "โหมดเบาพิเศษ (ประหยัด RAM · 30 FPS)"
		elif is_pro_max:
			tier = "mobile_flagship"
			sheet_px = 768
			max_fps = 30
			scale_3d = 1.00
			lite_vfx = true
			mob_cool_vfx = true
			label_th = "โหมดมือถือเครื่องเย็น (30 FPS)"
		else:
			# iPhone 12 / 13 / 14 & Mid Android -> 768px sheets (-30 MB VRAM) + Hardware 30 FPS + Single-FBO Direct Render -> ICE-COOL!
			tier = "mobile_cool"
			sheet_px = 768
			max_fps = 30
			scale_3d = 1.00
			lite_vfx = true
			mob_cool_vfx = true
			label_th = "โหมดมือถือเครื่องเย็น (30 FPS)"
	else:
		if is_igpu or (mem_gb > 0.0 and mem_gb <= 4.0) or cores <= 4:
			tier = "pc_low"
			sheet_px = 1152
			max_fps = 60
			scale_3d = 1.00
			lite_vfx = true
			mob_cool_vfx = false
			label_th = "โหมดลื่นพิเศษ (60 FPS)"
		else:
			tier = "pc_high"
			sheet_px = 1152
			max_fps = 60
			scale_3d = 1.00
			lite_vfx = false
			mob_cool_vfx = false
			label_th = "โหมดคมชัดสูงสุด (60 FPS)"

	return {
		"tier": tier,
		"sheet_px": sheet_px,
		"max_fps": max_fps,
		"scale_3d": scale_3d,
		"lite_vfx": lite_vfx,
		"mob_cool_vfx": mob_cool_vfx,
		"label_th": label_th,
	}


static func build_overlay(ui_layer: CanvasLayer) -> Dictionary:
	var bg := ColorRect.new()
	bg.name = "WebLoadingOverlayRoot"
	bg.visible = false
	bg.z_index = 60
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.03, 0.04, 0.08, 0.98)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	ui_layer.add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(480, 210)
	card.add_theme_stylebox_override("panel", _sb(Color(0.07, 0.09, 0.17, 0.99), Color(1.0, 0.84, 0.30), 3, 18))
	center.add_child(card)

	var mg := MarginContainer.new()
	mg.add_theme_constant_override("margin_left", 28)
	mg.add_theme_constant_override("margin_right", 28)
	mg.add_theme_constant_override("margin_top", 24)
	mg.add_theme_constant_override("margin_bottom", 24)
	card.add_child(mg)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 14)
	mg.add_child(vb)

	var lbl_pct := Label.new()
	lbl_pct.text = "กำลังโหลด 0%"
	lbl_pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_pct.add_theme_font_size_override("font_size", 28)
	lbl_pct.add_theme_color_override("font_color", Color(1.0, 0.92, 0.42))
	vb.add_child(lbl_pct)

	var bar_bg := Panel.new()
	bar_bg.custom_minimum_size = Vector2(420, 32)
	bar_bg.add_theme_stylebox_override("panel", _sb(Color(0.04, 0.05, 0.10, 1.0), Color(0.36, 0.52, 0.78), 2, 12))
	vb.add_child(bar_bg)

	var bar_fill := ColorRect.new()
	bar_fill.position = Vector2(4, 4)
	bar_fill.size = Vector2(0, 24)
	bar_fill.color = Color(0.24, 0.92, 0.54, 0.98)
	bar_bg.add_child(bar_fill)

	var lbl_spec := Label.new()
	lbl_spec.text = "ตรวจสเป็คเครื่องอัตโนมัติ..."
	lbl_spec.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_spec.add_theme_font_size_override("font_size", 18)
	lbl_spec.add_theme_color_override("font_color", Color(0.56, 0.96, 0.74))
	vb.add_child(lbl_spec)

	return {
		"root": bg,
		"lbl_pct": lbl_pct,
		"bar_bg": bar_bg,
		"bar_fill": bar_fill,
		"lbl_spec": lbl_spec,
	}


static func update_progress(refs: Dictionary, ratio: float, spec_txt: String) -> void:
	if refs.is_empty() or not refs.has("root"):
		return
	var r: float = clampf(ratio, 0.0, 1.0)
	var pct: int = int(round(r * 100.0))
	(refs["lbl_pct"] as Label).text = "กำลังโหลด %d%%" % pct
	var max_w: float = maxf(412.0, (refs["bar_bg"] as Control).size.x - 8.0)
	(refs["bar_fill"] as ColorRect).size.x = max_w * r
	if not spec_txt.is_empty():
		(refs["lbl_spec"] as Label).text = spec_txt
