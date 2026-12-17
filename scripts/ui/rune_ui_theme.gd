class_name RuneUITheme
extends RefCounted
## หุ่นเหล็กไหล — WATER IRON: Unified AAA Sci-Fi Fantasy Brushed-Brass & Obsidian-Steel UI Kit!
## - Chamfered 45-deg octagonal metallic plates (matching water_iron_logo.png)
## - Real elevation shadows, top specular highlight + dark bottom bevel, 4-corner brass diamond brackets
## - Runtime-safe PNG/Resource texture loader + Circular/Chamfered NPC Portrait Medallions

const SHADER_PATH := "res://shaders/ui_rune_plate.gdshader"

const COL_OBSIDIAN := Color(0.055, 0.080, 0.120, 0.96)
const COL_SLATE := Color(0.095, 0.135, 0.195, 0.95)
const COL_FORGE_BG := Color(0.080, 0.058, 0.055, 0.96)
const COL_BRASS := Color(0.89, 0.76, 0.45, 0.96)
const COL_BRASS_HOT := Color(1.00, 0.86, 0.42, 1.00)
const COL_BRASS_DARK := Color(0.46, 0.35, 0.16, 0.92)
const COL_IVORY := Color(0.96, 0.95, 0.91, 1.00)
const COL_MIST := Color(0.68, 0.76, 0.85, 1.00)
const COL_EMERALD := Color(0.30, 0.92, 0.66, 1.00)
const COL_EMBER := Color(1.00, 0.62, 0.22, 1.00)

static var _tex_cache: Dictionary = {}
static var _plate_shader: Shader = null


static func load_ui_texture(res_path: String) -> Texture2D:
	if res_path.is_empty():
		return null
	if _tex_cache.has(res_path):
		return _tex_cache[res_path] as Texture2D
	var tex: Texture2D = null
	if ResourceLoader.exists(res_path):
		tex = load(res_path) as Texture2D
	if tex == null:
		var abs_p: String = ProjectSettings.globalize_path(res_path)
		if FileAccess.file_exists(abs_p):
			var img := Image.new()
			if img.load(abs_p) == OK:
				tex = ImageTexture.create_from_image(img)
	if tex != null:
		_tex_cache[res_path] = tex
	return tex


static func evict_ui_texture(res_path: String) -> void:
	## Releases large temporary modal textures (e.g. 5x Wizard Banners ~25-30MB VRAM) when modal closes!
	if _tex_cache.has(res_path):
		_tex_cache.erase(res_path)


static func get_plate_shader() -> Shader:
	if _plate_shader == null and ResourceLoader.exists(SHADER_PATH):
		_plate_shader = load(SHADER_PATH) as Shader
	return _plate_shader


static func make_plate(bg: Color = COL_OBSIDIAN, bdr: Color = COL_BRASS, bw: int = 2, chamfer: int = 8, px: int = 12, py: int = 8, shadow_px: int = 12) -> StyleBoxFlat:
	## Chamfered 45-deg octagonal metallic plate with 3D bottom lip & elevation shadow!
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = bdr
	s.border_width_left = bw
	s.border_width_right = bw
	s.border_width_top = bw
	s.border_width_bottom = bw + (2 if bw >= 2 else 1)
	s.border_blend = true
	s.corner_radius_top_left = chamfer
	s.corner_radius_top_right = chamfer
	s.corner_radius_bottom_left = chamfer
	s.corner_radius_bottom_right = chamfer
	s.corner_detail = 1 # Crisp 45-degree chamfered octagonal corners!
	s.content_margin_left = px; s.content_margin_right = px
	s.content_margin_top = py; s.content_margin_bottom = py
	if shadow_px > 0:
		s.shadow_color = Color(0.0, 0.0, 0.0, 0.56)
		s.shadow_size = shadow_px
		s.shadow_offset = Vector2(0, 4)
	return s


static func make_btn_styles(btn: Button, bg: Color, bdr: Color, bw: int = 2, chamfer: int = 7, px: int = 12, py: int = 6) -> void:
	btn.add_theme_stylebox_override("normal", make_plate(bg, bdr, bw, chamfer, px, py, 6))
	btn.add_theme_stylebox_override("hover", make_plate(bg.lightened(0.14), bdr.lightened(0.24), bw, chamfer, px, py, 8))
	btn.add_theme_stylebox_override("pressed", make_plate(bg.darkened(0.14), Color.WHITE, bw, chamfer, px, py, 2))
	btn.add_theme_stylebox_override("disabled", make_plate(Color(0.08, 0.10, 0.13, 0.85), Color(0.28, 0.32, 0.38, 0.72), 1, chamfer, px, py, 0))


static func make_vignette_backdrop(strength: float = 0.72) -> ColorRect:
	var cr := ColorRect.new()
	cr.set_anchors_preset(Control.PRESET_FULL_RECT)
	cr.color = Color(0.02, 0.03, 0.05, 0.76)
	var sh: Shader = get_plate_shader()
	if sh != null:
		var mat := ShaderMaterial.new()
		mat.shader = sh
		mat.set_shader_parameter("vignette_strength", strength)
		cr.material = mat
	return cr


static func attach_brass_corners(host: Control, accent: Color = COL_BRASS, corner_len: float = 12.0) -> Control:
	## Lightweight procedural 4-corner brass diamond filigree & top hairline sheen (0 extra textures!)
	var dec := Control.new()
	dec.name = "RuneBrassCorners"
	dec.set_anchors_preset(Control.PRESET_FULL_RECT)
	dec.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dec.draw.connect(func() -> void:
		var sz: Vector2 = dec.size
		if sz.x < 32.0 or sz.y < 24.0:
			return
		var cl: float = minf(corner_len, minf(sz.x, sz.y) * 0.22)
		var col_hi := accent.lightened(0.24)
		var col_lo := Color(accent.r, accent.g, accent.b, 0.55)
		# Top 1px specular sheen hairline
		dec.draw_line(Vector2(cl + 6.0, 2.0), Vector2(sz.x - cl - 6.0, 2.0), Color(1.0, 0.96, 0.82, 0.24), 1.5, true)
		# 4 Chamfered Brass L-Brackets + Tiny Corner Diamonds
		var pad: float = 4.0
		var corners: Array = [
			[Vector2(pad, pad + cl), Vector2(pad, pad), Vector2(pad + cl, pad)],
			[Vector2(sz.x - pad - cl, pad), Vector2(sz.x - pad, pad), Vector2(sz.x - pad, pad + cl)],
			[Vector2(pad, sz.y - pad - cl), Vector2(pad, sz.y - pad), Vector2(pad + cl, sz.y - pad)],
			[Vector2(sz.x - pad - cl, sz.y - pad), Vector2(sz.x - pad, sz.y - pad), Vector2(sz.x - pad, sz.y - pad - cl)],
		]
		for pts in corners:
			dec.draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2]]), col_hi, 2.0, true)
		# Center-top tiny brass diamond ornament
		var cx: float = sz.x * 0.5
		var dia := PackedVector2Array([Vector2(cx, 1.0), Vector2(cx + 5.0, 4.5), Vector2(cx, 8.0), Vector2(cx - 5.0, 4.5)])
		dec.draw_colored_polygon(dia, col_hi)
		dec.draw_polyline(PackedVector2Array([dia[0], dia[1], dia[2], dia[3], dia[0]]), col_lo, 1.0, true)
	)
	host.add_child(dec)
	return dec


static func make_portrait_medallion(res_path: String, px_size: float = 64.0, trim_col: Color = COL_BRASS) -> PanelContainer:
	## Chamfered Brass Medallion Frame displaying an illustrated NPC/Portal portrait bust!
	var wrap := PanelContainer.new()
	wrap.custom_minimum_size = Vector2(px_size, px_size)
	wrap.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	wrap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_theme_stylebox_override("panel", make_plate(Color(0.05, 0.08, 0.11, 0.98), trim_col, 2, 10, 3, 3, 6))
	var tr := TextureRect.new()
	tr.name = "PortraitTex"
	tr.texture = load_ui_texture(res_path)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tr.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_child(tr)
	return wrap


static func make_gradient_scrim(top_col: Color, bot_col: Color) -> TextureRect:
	var grad := Gradient.new()
	grad.set_color(0, top_col)
	grad.set_color(1, bot_col)
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill_from = Vector2(0.5, 0.0)
	gt.fill_to = Vector2(0.5, 1.0)
	gt.width = 4; gt.height = 64
	var tr := TextureRect.new()
	tr.texture = gt
	tr.set_anchors_preset(Control.PRESET_FULL_RECT)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr
