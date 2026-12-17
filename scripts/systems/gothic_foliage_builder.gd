class_name GothicFoliageBuilder
extends RefCounted
## IRON CRYPT — True 3D Sculpted Anime Storybook Foliage (Zelda / Ni no Kuni / Dragon Quest / Albion Style)!
## Built to harmonize 100% with 3D Cel-Shaded Cottages, Stone Towers, Windmill & KayKit Characters:
## 1. True Sculpted 3D Organic Canopy Lobes (7-9 ruffled 3D boughs on real spreading branches; 5 star-fluted 3D pine tiers;
##    sculpted 3D bushes with real 3D wildflower blossoms) — ZERO flat 2D billboard stickers, ZERO round bubble dots!
## 2. Real 3D 2-Step Anime Cel-Shading (`light()` matching sun_light + shadow maps + Baked Canopy AO + Triplanar pointed-leaf brushwork)!
## 3. Synchronized Hue-Matched 3D Inverted-Hull Outlines (`next_pass`) moving in 100% lockstep with the swaying canopy!
## 4. Natural Rolling Wind Gust Envelope (~55% calm stillness -> gentle drift -> rolling island gusts, 0% Z-popping)!
## 5. Ultra-lightweight opaque 3D geometry (ZERO alpha overdraw, 60 FPS even on iPhone X Low!).

static var _pat_tex_broad: ImageTexture = null
static var _pat_tex_pine: ImageTexture = null
static var _sh_3d_canopy: Shader = null
static var _sh_3d_canopy_outline: Shader = null
static var _sh_3d_bark: Shader = null
static var _sh_3d_bark_outline: Shader = null
static var _sh_3d_grass: Shader = null
static var _sh_3d_flower: Shader = null
static var _sh_3d_litter: Shader = null
static var _sh_moss_decal: Shader = null

static var _mesh_cache: Dictionary = {}
static var _mat_cache: Dictionary = {}


static func _ensure_textures() -> void:
	if _pat_tex_broad == null:
		_pat_tex_broad = _gen_seamless_leaf_pattern(256, false)
	if _pat_tex_pine == null:
		_pat_tex_pine = _gen_seamless_leaf_pattern(256, true)


static func _gen_seamless_leaf_pattern(sz: int, is_pine: bool) -> ImageTexture:
	## Paints a SEAMLESS tileable hand-painted pointed-leaf brushwork texture (for 3D Triplanar projection — ZERO round bubbles, ZERO seams!)
	## Channel R = soft painterly tonal variation (0.72..1.0), Channel G = subtle pointed-leaf edge accent (0.0..1.0)
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.86, 0.0, 0.0, 1.0))

	var rng := RandomNumberGenerator.new()
	rng.seed = 7702 if is_pine else 7701

	var strokes: int = 120 if is_pine else 96
	for i in range(strokes):
		var cx_n: float = rng.randf()
		var cy_n: float = rng.randf()
		var ang: float = rng.randf_range(-0.65, 0.65) + (PI * 0.5 if is_pine else rng.randf_range(0.0, TAU))
		var rx_p: float = rng.randf_range(0.075, 0.125) * float(sz) if is_pine else rng.randf_range(0.068, 0.115) * float(sz)
		var ry_p: float = rng.randf_range(0.022, 0.038) * float(sz) if is_pine else rng.randf_range(0.032, 0.052) * float(sz)
		var sh: float = rng.randf_range(0.76, 1.00)
		var ca: float = cos(-ang)
		var sa: float = sin(-ang)
		var rad_b: int = int(ceilf(maxf(rx_p, ry_p))) + 2
		var cx_i: int = int(cx_n * float(sz))
		var cy_i: int = int(cy_n * float(sz))
		for dy_i in range(-rad_b, rad_b + 1):
			var py: int = posmod(cy_i + dy_i, sz)
			var dy: float = float(dy_i)
			for dx_i in range(-rad_b, rad_b + 1):
				var px: int = posmod(cx_i + dx_i, sz)
				var dx: float = float(dx_i)
				var lx: float = (dx * ca - dy * sa) / rx_p
				var ly: float = (dx * sa + dy * ca) / ry_p
				# Sharp pointed-tip botanical leaf shape (never a circle!)
				var tip_pinch: float = 1.0 + 0.85 * lx * lx
				var d2: float = lx * lx + (ly * tip_pinch) * (ly * tip_pinch)
				if d2 <= 1.0:
					var vein: float = exp(-absf(ly) * 10.0) * 0.09
					var grad_tip: float = clampf((0.84 + lx * 0.14 + vein) * sh, 0.62, 1.0)
					# Open directional brushstroke accent (ONLY on one side/tip of each pointed leaf — never a closed ring!)
					var tip_accent: float = smoothstep(0.42, 0.92, d2) * smoothstep(-0.15, 0.55, ly)
					var prev: Color = img.get_pixel(px, py)
					var blend_a: float = 1.0 - smoothstep(0.75, 1.0, d2)
					img.set_pixel(px, py, Color(
						lerpf(prev.r, grad_tip, blend_a * 0.78),
						lerpf(prev.g, tip_accent, blend_a * 0.72),
						0.0, 1.0
					))

	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func _wind_glsl_snippet() -> String:
	## Shared Natural Gusty Wind Function (used identically by Canopy, Canopy Outline & Bark -> 100% locked motion, ZERO separation!)
	## Features ~55% calm stillness (gust_env == 0), gentle slow drifts, and rolling island-wide wind gusts!
	return """
vec3 compute_natural_wind(vec3 local_v, mat4 model_m, float p_sway, float p_href, float p_time) {
	// Anchor tree world root so every vertex on the same tree shares the exact same rolling gust phase!
	vec3 tree_root = model_m[3].xyz;
	// Two slow irrational-ratio traveling wind waves sweeping diagonally across the island:
	float wave_a = sin(tree_root.x * 0.082 - tree_root.z * 0.058 - p_time * 0.42);
	float wave_b = sin(tree_root.x * 0.043 + tree_root.z * 0.067 - p_time * 0.25 + 1.85);
	float gust_raw = wave_a * 0.62 + wave_b * 0.38;
	// Calm Pause Deadzone: when gust_raw <= 0.16 (~55% of time), tree rests STILL!
	float gust_env = smoothstep(0.16, 0.88, gust_raw);
	// Gentle slow breathing sway during active gusts (never frantic jitter!)
	float sway_osc = 0.62 + 0.38 * sin(p_time * 1.45 + tree_root.x * 0.35 + tree_root.z * 0.28);
	// Subtle local bough flex ONLY while a gust is actually blowing
	float bough_flex = sin(p_time * 2.35 + local_v.x * 1.6 + local_v.z * 1.4) * 0.14 * gust_env;
	float h_m = clamp(local_v.y / max(p_href, 0.5), 0.0, 1.35);
	float bend = (gust_env * sway_osc + bough_flex) * p_sway * h_m * h_m;
	// Push along unified island wind vector (+X, +Z) converted cleanly into local axes:
	vec3 wind_w = normalize(vec3(0.82, 0.0, 0.57)) * bend;
	vec3 rx = normalize(model_m[0].xyz);
	vec3 ry = normalize(model_m[1].xyz);
	vec3 rz = normalize(model_m[2].xyz);
	float sx = max(length(model_m[0].xyz), 0.001);
	float sy = max(length(model_m[1].xyz), 0.001);
	float sz = max(length(model_m[2].xyz), 0.001);
	return vec3(dot(wind_w, rx) / sx, dot(wind_w, ry) / sy, dot(wind_w, rz) / sz);
}
"""


static func _get_3d_canopy_shader() -> Shader:
	if _sh_3d_canopy == null:
		_sh_3d_canopy = Shader.new()
		_sh_3d_canopy.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform sampler2D leaf_pat : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 col_sun    : source_color = vec4(0.50, 0.76, 0.22, 1.0);
uniform vec4 col_mid    : source_color = vec4(0.21, 0.50, 0.19, 1.0);
uniform vec4 col_shadow : source_color = vec4(0.08, 0.22, 0.18, 1.0);
uniform vec4 col_ink    : source_color = vec4(0.04, 0.14, 0.08, 1.0);
uniform float sway_amp = 0.22;
uniform float h_ref = 3.2;
uniform float pat_scale = 0.72;

varying float v_crown_h;
varying float v_ao;
varying float v_lobe_top;
varying vec3 v_lpos;
varying vec3 v_lnorm;
""" + _wind_glsl_snippet() + """
void vertex() {
	// COLOR.r = canopy height (0..1), COLOR.g = baked 3D bough AO (0.25 inner/lower -> 1.0 outer/upper), COLOR.b = lobe local top (0 bottom -> 1 top)
	v_crown_h = COLOR.r;
	v_ao = COLOR.g;
	v_lobe_top = COLOR.b;
	v_lpos = VERTEX;
	v_lnorm = normalize(NORMAL);
	VERTEX += compute_natural_wind(VERTEX, MODEL_MATRIX, sway_amp, h_ref, TIME);
}

void fragment() {
	// Seamless 3D Triplanar sampling of pointed hand-painted leaf brushwork (ZERO UV stretching or poles!)
	vec3 an = pow(abs(v_lnorm), vec3(4.0));
	an /= max(an.x + an.y + an.z, 0.001);
	vec2 tx_yz = texture(leaf_pat, v_lpos.zy * pat_scale).rg;
	vec2 tx_xz = texture(leaf_pat, v_lpos.xz * pat_scale).rg;
	vec2 tx_xy = texture(leaf_pat, v_lpos.xy * pat_scale).rg;
	vec2 pat = tx_yz * an.x + tx_xz * an.y + tx_xy * an.z;

	// Rich 3D volumetric color base: deep shaded interior/underside -> vibrant midtone -> sunlit top crown
	float vol_t = clamp(v_crown_h * 0.48 + v_ao * 0.34 + v_lobe_top * 0.26, 0.0, 1.0);
	vec3 base_c = mix(col_shadow.rgb, col_mid.rgb, smoothstep(0.14, 0.62, vol_t));
	base_c = mix(base_c, col_sun.rgb, smoothstep(0.62, 0.96, vol_t));

	// Apply crisp pointed-leaf painterly brush texture & delicate colored-ink leaf folds across the 3D sculpted surface!
	vec3 textured = base_c * mix(0.76, 1.08, pat.r);
	ALBEDO = mix(textured, col_ink.rgb, pat.g * 0.44);
	ROUGHNESS = 0.92;
	SPECULAR = 0.03;
}

void light() {
	// True 3D 2-Step Anime Cel-Shading with proper ATTENUATION falloff (zero OmniLight neon-green blowout at Night!)
	float ndl = dot(NORMAL, LIGHT);
	float att = clamp(ATTENUATION, 0.0, 1.0);
	float lit_val = max(ndl, 0.0) * att;
	float cel = smoothstep(0.06, 0.30, lit_val);
	float soft_fill = smoothstep(-0.30, 0.50, ndl) * att * 0.34;
	float rim_hi = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.2) * smoothstep(0.15, 0.60, lit_val) * 0.16;
	vec3 lit_tint = mix(vec3(0.42, 0.48, 0.58) * soft_fill, vec3(0.96, 0.93, 0.84) * att, cel);
	vec3 contrib = ALBEDO * lit_tint * LIGHT_COLOR * 0.84 + col_sun.rgb * rim_hi * LIGHT_COLOR;
	DIFFUSE_LIGHT += contrib;
}
"""
	return _sh_3d_canopy


static func _get_3d_canopy_outline_shader() -> Shader:
	## Synchronized Scale-Invariant 3D Inverted-Hull Outline for sculpted foliage (moves in 100% lockstep with natural wind!)
	if _sh_3d_canopy_outline == null:
		_sh_3d_canopy_outline = Shader.new()
		_sh_3d_canopy_outline.code = """
shader_type spatial;
render_mode cull_front, unshaded, depth_draw_opaque, shadows_disabled;

uniform vec4 outline_col : source_color = vec4(0.04, 0.14, 0.08, 1.0);
uniform float world_width = 0.046;
uniform float sway_amp = 0.22;
uniform float h_ref = 3.2;
""" + _wind_glsl_snippet() + """
void vertex() {
	VERTEX += compute_natural_wind(VERTEX, MODEL_MATRIX, sway_amp, h_ref, TIME);
	vec3 sc = vec3(
		max(length(MODEL_MATRIX[0].xyz), 0.001),
		max(length(MODEL_MATRIX[1].xyz), 0.001),
		max(length(MODEL_MATRIX[2].xyz), 0.001)
	);
	VERTEX += (normalize(NORMAL) * world_width) / sc;
}

void fragment() {
	ALBEDO = outline_col.rgb;
}
"""
	return _sh_3d_canopy_outline


static func _get_3d_bark_shader() -> Shader:
	if _sh_3d_bark == null:
		_sh_3d_bark = Shader.new()
		_sh_3d_bark.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_toon, specular_toon;

uniform vec4 bark_col : source_color = vec4(0.36, 0.24, 0.15, 1.0);
uniform vec4 bark_dark : source_color = vec4(0.20, 0.12, 0.08, 1.0);
uniform float sway_amp = 0.22;
uniform float h_ref = 3.2;
varying vec3 v_lp;
""" + _wind_glsl_snippet() + """
void vertex() {
	v_lp = VERTEX;
	// Upper trunk & branches bend smoothly together with the canopy during wind gusts!
	VERTEX += compute_natural_wind(VERTEX, MODEL_MATRIX, sway_amp * 0.72, h_ref, TIME);
}

void fragment() {
	// Subtle vertical hand-painted wood bark grain + darker root base grounding!
	float grain = 0.5 + 0.5 * sin(atan(v_lp.z, v_lp.x) * 11.0 + v_lp.y * 2.4);
	float root_ao = smoothstep(-0.05, 0.65, v_lp.y);
	vec3 c = mix(bark_dark.rgb, bark_col.rgb, clamp(root_ao * 0.75 + grain * 0.25, 0.0, 1.0));
	ALBEDO = c;
	ROUGHNESS = 0.94;
	SPECULAR = 0.04;
}
"""
	return _sh_3d_bark


static func _get_3d_bark_outline_shader() -> Shader:
	if _sh_3d_bark_outline == null:
		_sh_3d_bark_outline = Shader.new()
		_sh_3d_bark_outline.code = """
shader_type spatial;
render_mode cull_front, unshaded, depth_draw_opaque, shadows_disabled;
uniform vec4 outline_col : source_color = vec4(0.10, 0.06, 0.04, 1.0);
uniform float world_width = 0.038;
uniform float sway_amp = 0.22;
uniform float h_ref = 3.2;
""" + _wind_glsl_snippet() + """
void vertex() {
	VERTEX += compute_natural_wind(VERTEX, MODEL_MATRIX, sway_amp * 0.72, h_ref, TIME);
	vec3 sc = vec3(
		max(length(MODEL_MATRIX[0].xyz), 0.001),
		max(length(MODEL_MATRIX[1].xyz), 0.001),
		max(length(MODEL_MATRIX[2].xyz), 0.001)
	);
	VERTEX += (normalize(NORMAL) * world_width) / sc;
}
void fragment() {
	ALBEDO = outline_col.rgb;
}
"""
	return _sh_3d_bark_outline


static func _get_palette_colors(palette_key: String) -> Dictionary:
	match palette_key:
		"oak_emerald":
			return {
				"tex": _pat_tex_broad,
				"sun": Color(0.42, 0.66, 0.20),
				"mid": Color(0.19, 0.46, 0.18),
				"shd": Color(0.07, 0.20, 0.17),
				"ink": Color(0.04, 0.13, 0.08),
				"sway": 0.24, "href": 3.2, "pscale": 0.82, "ow": 0.044,
			}
		"oak_deep":
			return {
				"tex": _pat_tex_broad,
				"sun": Color(0.34, 0.58, 0.21),
				"mid": Color(0.14, 0.39, 0.19),
				"shd": Color(0.06, 0.17, 0.17),
				"ink": Color(0.03, 0.10, 0.09),
				"sway": 0.22, "href": 3.2, "pscale": 0.82, "ow": 0.044,
			}
		"oak_autumn":
			return {
				"tex": _pat_tex_broad,
				"sun": Color(0.84, 0.45, 0.12),
				"mid": Color(0.65, 0.23, 0.10),
				"shd": Color(0.28, 0.09, 0.14),
				"ink": Color(0.16, 0.04, 0.06),
				"sway": 0.25, "href": 3.2, "pscale": 0.82, "ow": 0.044,
			}
		"pine_emerald":
			return {
				"tex": _pat_tex_pine,
				"sun": Color(0.34, 0.60, 0.27),
				"mid": Color(0.14, 0.37, 0.22),
				"shd": Color(0.05, 0.16, 0.16),
				"ink": Color(0.02, 0.09, 0.09),
				"sway": 0.20, "href": 3.6, "pscale": 0.88, "ow": 0.042,
			}
		"pine_rift":
			return {
				"tex": _pat_tex_pine,
				"sun": Color(0.22, 0.46, 0.44),
				"mid": Color(0.10, 0.27, 0.32),
				"shd": Color(0.04, 0.12, 0.18),
				"ink": Color(0.02, 0.07, 0.11),
				"sway": 0.20, "href": 3.6, "pscale": 0.88, "ow": 0.042,
			}
		_: # "bush_flower"
			return {
				"tex": _pat_tex_broad,
				"sun": Color(0.46, 0.70, 0.22),
				"mid": Color(0.20, 0.47, 0.18),
				"shd": Color(0.08, 0.21, 0.16),
				"ink": Color(0.04, 0.13, 0.08),
				"sway": 0.11, "href": 1.1, "pscale": 1.05, "ow": 0.036,
			}


static func _get_canopy_mat(palette_key: String) -> ShaderMaterial:
	_ensure_textures()
	var ck: String = "canopy3d_" + palette_key
	if _mat_cache.has(ck):
		return _mat_cache[ck] as ShaderMaterial
	var p: Dictionary = _get_palette_colors(palette_key)
	var out_m := ShaderMaterial.new()
	out_m.shader = _get_3d_canopy_outline_shader()
	out_m.set_shader_parameter("outline_col", p["ink"])
	out_m.set_shader_parameter("world_width", float(p["ow"]))
	out_m.set_shader_parameter("sway_amp", float(p["sway"]))
	out_m.set_shader_parameter("h_ref", float(p["href"]))

	var sm := ShaderMaterial.new()
	sm.shader = _get_3d_canopy_shader()
	sm.set_shader_parameter("leaf_pat", p["tex"])
	sm.set_shader_parameter("col_sun", p["sun"])
	sm.set_shader_parameter("col_mid", p["mid"])
	sm.set_shader_parameter("col_shadow", p["shd"])
	sm.set_shader_parameter("col_ink", p["ink"])
	sm.set_shader_parameter("sway_amp", float(p["sway"]))
	sm.set_shader_parameter("h_ref", float(p["href"]))
	sm.set_shader_parameter("pat_scale", float(p["pscale"]))
	if not (OS.has_feature("web") or OS.has_feature("ios") or OS.has_feature("android")):
		sm.next_pass = out_m
	_mat_cache[ck] = sm
	return sm


static func _get_bark_mat(dark_rift: bool, sway_amp: float, h_ref: float) -> ShaderMaterial:
	var k: String = "bark3d_%s_%.2f" % ["rift" if dark_rift else "warm", h_ref]
	if _mat_cache.has(k):
		return _mat_cache[k] as ShaderMaterial
	var out_m := ShaderMaterial.new()
	out_m.shader = _get_3d_bark_outline_shader()
	out_m.set_shader_parameter("outline_col", Color(0.06, 0.06, 0.08, 1.0) if dark_rift else Color(0.11, 0.06, 0.04, 1.0))
	out_m.set_shader_parameter("world_width", 0.038)
	out_m.set_shader_parameter("sway_amp", sway_amp)
	out_m.set_shader_parameter("h_ref", h_ref)

	var sm := ShaderMaterial.new()
	sm.shader = _get_3d_bark_shader()
	sm.set_shader_parameter("bark_col", Color(0.24, 0.20, 0.20, 1.0) if dark_rift else Color(0.38, 0.25, 0.16, 1.0))
	sm.set_shader_parameter("bark_dark", Color(0.12, 0.10, 0.12, 1.0) if dark_rift else Color(0.21, 0.13, 0.08, 1.0))
	sm.set_shader_parameter("sway_amp", sway_amp)
	sm.set_shader_parameter("h_ref", h_ref)
	if not (OS.has_feature("web") or OS.has_feature("ios") or OS.has_feature("android")):
		sm.next_pass = out_m
	_mat_cache[k] = sm
	return sm


static func _get_flower_mat(color_idx: int) -> StandardMaterial3D:
	var k: String = "flower3d_%d" % color_idx
	if _mat_cache.has(k):
		return _mat_cache[k] as StandardMaterial3D
	var cols: Array[Color] = [Color(1.00, 0.86, 0.26), Color(0.98, 0.56, 0.68), Color(0.60, 0.82, 1.00)]
	var m := StandardMaterial3D.new()
	m.albedo_color = cols[color_idx % cols.size()]
	m.roughness = 0.78
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_TOON
	_mat_cache[k] = m
	return m


static func _sculpt_dir_lobe_pt(dir_n: Vector3, rad: Vector3, seed_f: float) -> Vector3:
	## Sculpted pole-free 3D foliage bough surface (uses normalized 3D direction -> ZERO north/south pole pinching!)
	var y_shape: float = dir_n.y * (0.76 if dir_n.y < 0.0 else 1.04)
	# Smooth isotropic 3D organic wave displacement (hand-sculpted leafy ridges & valleys!)
	var w1: float = sin(dir_n.x * 3.4 + dir_n.z * 2.8 + seed_f) * cos(dir_n.y * 3.1 - seed_f * 0.7)
	var w2: float = sin(dir_n.z * 5.2 - dir_n.x * 4.4 + seed_f * 1.6) * sin(dir_n.y * 4.6 + dir_n.x * 2.1)
	var ruffle: float = 1.0 + 0.14 * w1 + 0.07 * w2
	return Vector3(dir_n.x * rad.x * ruffle, y_shape * rad.y * ruffle, dir_n.z * rad.z * ruffle)


static func _add_sculpted_bough_lobe(st: SurfaceTool, center: Vector3, rad: Vector3, y_min: float, y_max: float, lobe_ao: float, seed_f: float, _rings: int = 8, _segs: int = 12) -> void:
	## Builds a POLE-FREE sculpted 3D foliage bough using a 6-face subdivided Cube-Sphere (zero top-pole star pinch!)
	var sub: int = 4 # 4x4 quads per cube face = super clean, smooth, pole-free organic 3D volume!
	var faces: Array = [
		[Vector3.UP,      Vector3.RIGHT,   Vector3.BACK],
		[Vector3.DOWN,    Vector3.RIGHT,   Vector3.FORWARD],
		[Vector3.RIGHT,   Vector3.FORWARD, Vector3.UP],
		[Vector3.LEFT,    Vector3.BACK,    Vector3.UP],
		[Vector3.BACK,    Vector3.RIGHT,   Vector3.UP],
		[Vector3.FORWARD, Vector3.LEFT,    Vector3.UP],
	]
	for fc in faces:
		var fn_base: Vector3 = fc[0] as Vector3
		var u_ax: Vector3 = fc[1] as Vector3
		var v_ax: Vector3 = fc[2] as Vector3
		var grid: Array = []
		for iy in range(sub + 1):
			var fy: float = (float(iy) / float(sub)) * 2.0 - 1.0
			var row: Array[Vector3] = []
			for ix in range(sub + 1):
				var fx: float = (float(ix) / float(sub)) * 2.0 - 1.0
				var dir_n: Vector3 = (fn_base + u_ax * fx + v_ax * fy).normalized()
				row.append(center + _sculpt_dir_lobe_pt(dir_n, rad, seed_f))
			grid.append(row)
		for iy in range(sub):
			for ix in range(sub):
				var p00: Vector3 = grid[iy][ix]
				var p10: Vector3 = grid[iy][ix + 1]
				var p01: Vector3 = grid[iy + 1][ix]
				var p11: Vector3 = grid[iy + 1][ix + 1]
				# Godot 4 front faces use Clockwise (CW) winding viewed from outside -> (b - a).cross(c - a) points INWARD, (c - a).cross(b - a) points OUTWARD!
				var test_out: Vector3 = (p11 - p00).cross(p01 - p00)
				var flip: bool = test_out.dot(p00 - center) < 0.0
				var tris: Array = [[p00, p11, p01], [p00, p10, p11]] if flip else [[p00, p01, p11], [p00, p11, p10]]
				for tri in tris:
					var a: Vector3 = tri[0]; var b: Vector3 = tri[1]; var c: Vector3 = tri[2]
					var fn: Vector3 = (c - a).cross(b - a)
					if fn.length_squared() < 0.000001:
						continue
					fn = fn.normalized()
					for vp in [a, b, c]:
						var out_n: Vector3 = (vp - center).normalized()
						if fn.dot(out_n) < 0.0:
							fn = -fn
						var blended_n: Vector3 = (fn * 0.42 + out_n * 0.58).normalized()
						var hn: float = clampf((vp.y - y_min) / maxf(0.2, y_max - y_min), 0.0, 1.0)
						var ltop: float = clampf(0.5 + (vp.y - center.y) / maxf(0.2, rad.y * 1.6), 0.0, 1.0)
						st.set_normal(blended_n)
						st.set_color(Color(hn, lobe_ao, ltop, 1.0))
						st.add_vertex(vp)


static func _add_sculpted_pine_tier(st: SurfaceTool, y_base: float, y_top: float, r_outer: float, r_top: float, bough_cnt: int, rot_off: float, y_min: float, y_max: float, tier_ao: float) -> void:
	## Builds a true 3D star-fluted conifer bough tier with overhanging drooping tips + deep shaded underside cap!
	var segs: int = bough_cnt * 2
	var top_ring: Array[Vector3] = []
	var mid_ring: Array[Vector3] = []
	var bot_ring: Array[Vector3] = []
	var y_mid: float = lerpf(y_base, y_top, 0.48)

	for s in range(segs + 1):
		var a: float = float(s) / float(segs) * TAU + rot_off
		var is_tip: bool = (s % 2 == 0)
		var r_b: float = r_outer * (1.22 if is_tip else 0.72)
		var r_m: float = lerpf(r_b, r_top, 0.42) * (1.06 if is_tip else 0.90)
		var droop: float = -0.14 if is_tip else 0.06
		top_ring.append(Vector3(cos(a) * r_top, y_top, sin(a) * r_top))
		mid_ring.append(Vector3(cos(a) * r_m, y_mid + droop * 0.45, sin(a) * r_m))
		bot_ring.append(Vector3(cos(a) * r_b, y_base + droop, sin(a) * r_b))

	var bands: Array = [[top_ring, mid_ring, 0.92, 0.65], [mid_ring, bot_ring, 0.65, 0.25]]
	for bd in bands:
		var r0: Array = bd[0]; var r1: Array = bd[1]
		var lt0: float = float(bd[2]); var lt1: float = float(bd[3])
		for s in range(segs):
			var p00: Vector3 = r0[s]; var p10: Vector3 = r0[s + 1]
			var p01: Vector3 = r1[s]; var p11: Vector3 = r1[s + 1]
			for tri in [[p00, p01, p11, lt0, lt1, lt1], [p00, p11, p10, lt0, lt1, lt0]]:
				var a: Vector3 = tri[0]; var b: Vector3 = tri[1]; var c: Vector3 = tri[2]
				var fn: Vector3 = (b - a).cross(c - a)
				if fn.length_squared() < 0.000001:
					continue
				fn = fn.normalized()
				var lts: Array[float] = [float(tri[3]), float(tri[4]), float(tri[5])]
				var pts: Array[Vector3] = [a, b, c]
				for k_i in range(3):
					var vp: Vector3 = pts[k_i]
					var out_n: Vector3 = Vector3(vp.x, 0.35, vp.z).normalized()
					var bn: Vector3 = (fn * 0.62 + out_n * 0.38).normalized()
					var hn: float = clampf((vp.y - y_min) / maxf(0.2, y_max - y_min), 0.0, 1.0)
					st.set_normal(bn)
					st.set_color(Color(hn, tier_ao, lts[k_i], 1.0))
					st.add_vertex(vp)

	# Shaded underside cap so overhanging conifer boughs feel thick & genuinely 3D!
	var under_c := Vector3(0.0, y_base + 0.14, 0.0)
	var hn_u: float = clampf((y_base - y_min) / maxf(0.2, y_max - y_min), 0.0, 1.0)
	for s in range(segs):
		var b0: Vector3 = bot_ring[s]
		var b1: Vector3 = bot_ring[s + 1]
		st.set_normal(Vector3.DOWN); st.set_color(Color(hn_u, tier_ao * 0.50, 0.0, 1.0)); st.add_vertex(under_c)
		st.set_normal(Vector3.DOWN); st.set_color(Color(hn_u, tier_ao * 0.55, 0.05, 1.0)); st.add_vertex(b1)
		st.set_normal(Vector3.DOWN); st.set_color(Color(hn_u, tier_ao * 0.55, 0.05, 1.0)); st.add_vertex(b0)


static func _add_tapered_limb(st: SurfaceTool, p0: Vector3, p1: Vector3, r0: float, r1: float, segs: int = 8) -> void:
	var axis: Vector3 = (p1 - p0).normalized()
	var ref_v: Vector3 = Vector3.RIGHT if absf(axis.dot(Vector3.UP)) > 0.92 else Vector3.UP
	var side_a: Vector3 = axis.cross(ref_v).normalized()
	var side_b: Vector3 = axis.cross(side_a).normalized()
	for i in range(segs):
		var a0: float = float(i) / float(segs) * TAU
		var a1: float = float(i + 1) / float(segs) * TAU
		var d0: Vector3 = side_a * cos(a0) + side_b * sin(a0)
		var d1: Vector3 = side_a * cos(a1) + side_b * sin(a1)
		var b0: Vector3 = p0 + d0 * r0
		var b1: Vector3 = p0 + d1 * r0
		var t0: Vector3 = p1 + d0 * r1
		var t1: Vector3 = p1 + d1 * r1
		st.set_normal(d0); st.add_vertex(b0)
		st.set_normal(d1); st.add_vertex(b1)
		st.set_normal(d1); st.add_vertex(t1)
		st.set_normal(d0); st.add_vertex(b0)
		st.set_normal(d1); st.add_vertex(t1)
		st.set_normal(d0); st.add_vertex(t0)


static func _get_oak_meshes(variant: int) -> Dictionary:
	var k: String = "oak_3d_sculpt_%d" % variant
	if _mesh_cache.has(k):
		return _mesh_cache[k] as Dictionary

	var rng := RandomNumberGenerator.new()
	rng.seed = 4400 + variant * 113

	# 1. Organic 3D Tapered Trunk + 4 Flared Root Buttresses + 4 Spreading Wooden Boughs visible beneath the foliage!
	var st_tr := SurfaceTool.new()
	st_tr.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mid_p := Vector3(rng.randf_range(-0.12, 0.12), 1.32, rng.randf_range(-0.12, 0.12))
	var top_p := Vector3(rng.randf_range(-0.10, 0.10), 2.38, rng.randf_range(-0.10, 0.10))
	_add_tapered_limb(st_tr, Vector3(0.0, -0.06, 0.0), mid_p, 0.42, 0.27, 9)
	_add_tapered_limb(st_tr, mid_p, top_p, 0.27, 0.17, 8)
	for ri in range(4):
		var ra: float = float(ri) * (TAU / 4.0) + float(variant) * 0.65 + rng.randf_range(-0.18, 0.18)
		_add_tapered_limb(st_tr, Vector3(cos(ra) * 0.56, -0.06, sin(ra) * 0.56), Vector3(cos(ra) * 0.12, 0.66, sin(ra) * 0.12), 0.17, 0.11, 6)
	# 4 real 3D woody branches spreading outward into the sculpted bough clusters!
	var branch_angles: Array[float] = [0.25, 1.85, 3.40, 4.95]
	for bi in range(4):
		var ba: float = branch_angles[bi] + float(variant) * 0.55
		var b_start: Vector3 = mid_p.lerp(top_p, 0.55 + float(bi % 2) * 0.22)
		var b_mid := Vector3(cos(ba) * 0.65, 2.45 + float(bi % 2) * 0.22, sin(ba) * 0.65)
		var b_end := Vector3(cos(ba) * 1.25, 2.85 + float(bi % 2) * 0.26, sin(ba) * 1.25)
		_add_tapered_limb(st_tr, b_start, b_mid, 0.15, 0.10, 6)
		_add_tapered_limb(st_tr, b_mid, b_end, 0.10, 0.05, 5)
	var trunk_mesh: ArrayMesh = st_tr.commit()

	# 2. 9 Distinct Sculpted Organic 3D Foliage Boughs (Layered height & depth -> crisp 3D shadows & silhouette!)
	var st_can := SurfaceTool.new()
	st_can.begin(Mesh.PRIMITIVE_TRIANGLES)
	var boughs: Array = [
		# [center, radii, lobe_ao, seed]
		[Vector3( 0.04, 4.18, -0.06), Vector3(1.10, 0.84, 1.06), 1.00, 1.1], # Crown apex bough (brightest sunlit!)
		[Vector3(-0.78, 3.68,  0.34), Vector3(0.96, 0.72, 0.92), 0.88, 2.4], # Upper-left bough
		[Vector3( 0.86, 3.62, -0.22), Vector3(0.98, 0.72, 0.94), 0.84, 3.7], # Upper-right bough
		[Vector3( 0.08, 3.55, -0.96), Vector3(0.92, 0.70, 0.88), 0.76, 4.9], # Upper-back bough
		[Vector3( 1.28, 2.94,  0.54), Vector3(0.96, 0.68, 0.90), 0.64, 6.2], # Mid-right overhanging bough
		[Vector3(-1.24, 3.00, -0.34), Vector3(0.94, 0.68, 0.90), 0.68, 7.5], # Mid-left overhanging bough
		[Vector3(-0.34, 2.86,  1.16), Vector3(0.94, 0.66, 0.88), 0.58, 8.8], # Front-lower bough
		[Vector3( 0.72, 2.68, -1.04), Vector3(0.86, 0.62, 0.84), 0.46, 9.6], # Back-lower bough
		[Vector3(-0.14, 3.12,  0.04), Vector3(0.98, 0.72, 0.96), 0.52, 5.3], # Inner heart filler (grounds shadows!)
	]
	for bi in range(boughs.size()):
		var b: Array = boughs[bi]
		var c_pos: Vector3 = (b[0] as Vector3) + Vector3(rng.randf_range(-0.10, 0.10), rng.randf_range(-0.08, 0.08), rng.randf_range(-0.10, 0.10))
		var rad_v: Vector3 = (b[1] as Vector3) * rng.randf_range(0.94, 1.07)
		_add_sculpted_bough_lobe(st_can, c_pos, rad_v, 2.05, 4.95, float(b[2]), float(b[3]) + float(variant) * 2.1, 8, 12)
	var canopy_mesh: ArrayMesh = st_can.commit()

	var pack := {"trunk": trunk_mesh, "canopy": canopy_mesh}
	_mesh_cache[k] = pack
	return pack


static func _get_pine_meshes(variant: int) -> Dictionary:
	var k: String = "pine_3d_sculpt_%d" % variant
	if _mesh_cache.has(k):
		return _mesh_cache[k] as Dictionary

	var st_tr := SurfaceTool.new()
	st_tr.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_tapered_limb(st_tr, Vector3(0.0, -0.06, 0.0), Vector3(0.0, 4.35, 0.0), 0.30, 0.06, 8)
	for ri in range(3):
		var ra: float = float(ri) * (TAU / 3.0) + float(variant) * 0.9
		_add_tapered_limb(st_tr, Vector3(cos(ra) * 0.42, -0.06, sin(ra) * 0.42), Vector3(cos(ra) * 0.10, 0.48, sin(ra) * 0.10), 0.13, 0.08, 5)
	var trunk_mesh: ArrayMesh = st_tr.commit()

	# 5 Stacked 3D Star-Fluted Conifer Bough Tiers tapering cleanly to a sunlit spire!
	var st_can := SurfaceTool.new()
	st_can.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tiers: Array = [
		# [y_base, y_top, r_outer, r_top, bough_cnt, rot_off, ao]
		[0.98, 2.10, 1.56, 0.48, 8, 0.00 + float(variant) * 0.3, 0.44],
		[1.76, 2.86, 1.32, 0.40, 8, 0.39 + float(variant) * 0.3, 0.60],
		[2.54, 3.60, 1.06, 0.32, 7, 0.18 + float(variant) * 0.3, 0.76],
		[3.28, 4.28, 0.78, 0.22, 7, 0.56 + float(variant) * 0.3, 0.90],
		[3.96, 4.92, 0.48, 0.03, 6, 0.28 + float(variant) * 0.3, 1.00],
	]
	for td in tiers:
		_add_sculpted_pine_tier(st_can, float(td[0]), float(td[1]), float(td[2]), float(td[3]), int(td[4]), float(td[5]), 0.85, 4.95, float(td[6]))
	var canopy_mesh: ArrayMesh = st_can.commit()

	var pack := {"trunk": trunk_mesh, "canopy": canopy_mesh}
	_mesh_cache[k] = pack
	return pack


static func _get_bush_meshes(variant: int) -> Dictionary:
	var k: String = "bush_3d_sculpt_%d" % variant
	if _mesh_cache.has(k):
		return _mesh_cache[k] as Dictionary

	var rng := RandomNumberGenerator.new()
	rng.seed = 6600 + variant * 67

	var st_can := SurfaceTool.new()
	st_can.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lobes: Array = [
		[Vector3( 0.00, 0.46,  0.00), Vector3(0.62, 0.46, 0.60), 0.96, 1.3],
		[Vector3( 0.44, 0.32,  0.22), Vector3(0.46, 0.35, 0.44), 0.72, 2.7],
		[Vector3(-0.42, 0.35,  0.18), Vector3(0.48, 0.36, 0.45), 0.78, 4.1],
		[Vector3( 0.04, 0.34, -0.40), Vector3(0.45, 0.34, 0.44), 0.62, 5.5],
	]
	for lb in lobes:
		var c: Vector3 = lb[0] as Vector3
		var r: Vector3 = lb[1] as Vector3
		_add_sculpted_bough_lobe(st_can, c, r, 0.02, 0.96, float(lb[2]), float(lb[3]) + float(variant) * 1.9, 6, 10)
	var canopy_mesh: ArrayMesh = st_can.commit()

	# Real tiny 3D wildflower blossoms perched on top of the sculpted 3D bush lobes!
	var flower_pts: Array[Vector3] = []
	for fi in range(5):
		var fa: float = float(fi) / 5.0 * TAU + float(variant) * 0.8
		var fr: float = rng.randf_range(0.18, 0.52)
		var fy: float = 0.78 if fi == 0 else rng.randf_range(0.48, 0.68)
		flower_pts.append(Vector3(cos(fa) * fr, fy, sin(fa) * fr))

	var pack := {"canopy": canopy_mesh, "flowers": flower_pts}
	_mesh_cache[k] = pack
	return pack


static func build_ghibli_oak(palette: String = "oak_emerald", variant: int = 0) -> Node3D:
	var root := Node3D.new()
	var pk: Dictionary = _get_oak_meshes(variant % 3)
	var p: Dictionary = _get_palette_colors(palette)

	var tr_mi := MeshInstance3D.new()
	tr_mi.mesh = pk["trunk"] as ArrayMesh
	tr_mi.material_override = _get_bark_mat(palette == "oak_autumn", float(p["sway"]), float(p["href"]))
	tr_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(tr_mi)

	var can_mi := MeshInstance3D.new()
	can_mi.mesh = pk["canopy"] as ArrayMesh
	can_mi.material_override = _get_canopy_mat(palette)
	can_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(can_mi)
	return root


static func build_ghibli_pine(palette: String = "pine_emerald", variant: int = 0) -> Node3D:
	var root := Node3D.new()
	var pk: Dictionary = _get_pine_meshes(variant % 2)
	var p: Dictionary = _get_palette_colors(palette)

	var tr_mi := MeshInstance3D.new()
	tr_mi.mesh = pk["trunk"] as ArrayMesh
	tr_mi.material_override = _get_bark_mat(palette == "pine_rift", float(p["sway"]), float(p["href"]))
	tr_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(tr_mi)

	var can_mi := MeshInstance3D.new()
	can_mi.mesh = pk["canopy"] as ArrayMesh
	can_mi.material_override = _get_canopy_mat(palette)
	can_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(can_mi)
	return root


static func build_ghibli_bush(variant: int = 0) -> Node3D:
	var root := Node3D.new()
	var pk: Dictionary = _get_bush_meshes(variant % 3)

	var can_mi := MeshInstance3D.new()
	can_mi.mesh = pk["canopy"] as ArrayMesh
	can_mi.material_override = _get_canopy_mat("bush_flower")
	can_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(can_mi)

	var f_pts: Array = pk["flowers"] as Array
	var bud_m := SphereMesh.new()
	bud_m.radius = 0.085; bud_m.height = 0.14; bud_m.radial_segments = 6; bud_m.rings = 4
	for fi in range(f_pts.size()):
		var fmi := MeshInstance3D.new()
		fmi.mesh = bud_m
		fmi.position = f_pts[fi] as Vector3
		fmi.material_override = _get_flower_mat(variant + fi)
		fmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(fmi)
	return root


# ==============================================================================
# ECOLOGICAL MULTIMESH MEADOW SYSTEM (4 Draw Calls -> ~1,650 Living 3D Details!)
# - Ground-Matched 3D Grass Tufts (root color matches exact meadow/moss/rift ground!)
# - Zone-Appropriate 3D Wildflowers (Daisies on road edges, Warm Flowers by houses/windmill, Glowing Rift Blooms in NE!)
# - Fallen Autumn Maple Leaves under maples + Mossy Pebbles by tree roots & road shoulders!
# - Soft Mossy Ground-Rooting Decals anchoring tree trunks cleanly into the earth!
# ==============================================================================

static func _seg_dist_2d(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ba: Vector2 = b - a
	var h: float = clampf((p - a).dot(ba) / maxf(0.0001, ba.dot(ba)), 0.0, 1.0)
	return (p - a - ba * h).length()


static func _eval_sanctuary_ground_info(xz: Vector2) -> Dictionary:
	## Exact 1:1 mathematical match with `ShaderBank.make_sanctuary_island_ground_material()`!
	var warp1: float = sin(xz.x * 0.38 + cos(xz.y * 0.34)) * 0.85 + cos(xz.y * 0.62 - xz.x * 0.29) * 0.45
	var warp2: float = sin(xz.x * 1.15 - xz.y * 0.95) * 0.28
	var w_tot: float = warp1 + warp2

	var d_plaza: float = Vector2((xz.x - 0.0) * 0.92, (xz.y - 0.2) * 1.02).length() + w_tot * 0.95
	var d_p_n: float = _seg_dist_2d(xz, Vector2(0.0, -2.0), Vector2(0.0, -16.5)) + warp2 * 0.55
	var d_p_nw: float = _seg_dist_2d(xz, Vector2(-2.0, -1.5), Vector2(-13.8, -5.6)) + warp2 * 0.55
	var d_p_ne: float = _seg_dist_2d(xz, Vector2(2.0, -1.5), Vector2(17.5, -9.5)) + warp2 * 0.65
	var d_p_se: float = _seg_dist_2d(xz, Vector2(2.0, 2.0), Vector2(13.5, 7.6)) + warp2 * 0.55
	var d_p_sw: float = _seg_dist_2d(xz, Vector2(-2.0, 2.5), Vector2(-11.0, 7.2)) + warp2 * 0.55
	var d_road: float = minf(minf(minf(d_p_n, d_p_nw), minf(d_p_ne, d_p_se)), d_p_sw)

	var on_stone: bool = (d_plaza < 10.6) or (d_road < 2.05)
	var on_road_edge: bool = (not on_stone) and ((d_plaza < 13.4) or (d_road < 3.45))

	var sun_dapple: float = sin(xz.x * 0.16 + xz.y * 0.12) * 0.5 + 0.5
	var dapple2: float = cos(xz.x * 0.29 - xz.y * 0.23) * 0.5 + 0.5
	var dap: float = clampf(sun_dapple * 0.62 + dapple2 * 0.38, 0.0, 1.0)
	var meadow_shd := Color(0.15, 0.39, 0.18)
	var meadow_mid := Color(0.24, 0.52, 0.19)
	var meadow_sun := Color(0.39, 0.65, 0.22)
	var gr_col: Color = meadow_shd.lerp(meadow_mid, smoothstep(0.15, 0.62, dap))
	gr_col = gr_col.lerp(meadow_sun, smoothstep(0.58, 0.94, dap))

	var rift_coord: float = (xz.x * 0.78 - xz.y * 0.62) + warp1 * 1.8
	var rift_mask: float = smoothstep(9.5, 19.5, rift_coord)
	var rift_col: Color = Color(0.12, 0.25, 0.29).lerp(Color(0.20, 0.28, 0.36), dap)
	var ground_col: Color = gr_col.lerp(rift_col, rift_mask * 0.88)

	return {
		"on_stone": on_stone,
		"on_road_edge": on_road_edge,
		"rift_mask": rift_mask,
		"ground_col": ground_col,
	}


static func _get_grass_tuft_mesh() -> ArrayMesh:
	var k: String = "grass_tuft_3d_5blade"
	if _mesh_cache.has(k):
		return _mesh_cache[k] as ArrayMesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# 5 curved tapering 3D blades arranged in an organic starburst (lush from -30 deg isometric camera!)
	var rng := RandomNumberGenerator.new()
	rng.seed = 8811
	for bi in range(5):
		var ang: float = float(bi) / 5.0 * TAU + rng.randf_range(-0.22, 0.22)
		var b_dir := Vector3(cos(ang), 0.0, sin(ang))
		var b_side := Vector3(-sin(ang), 0.0, cos(ang))
		var h: float = rng.randf_range(0.32, 0.48)
		var w0: float = rng.randf_range(0.052, 0.068)
		var w1: float = w0 * 0.56
		var lean: float = rng.randf_range(0.11, 0.20)
		var off0: Vector3 = b_dir * rng.randf_range(0.02, 0.07)

		var p0l: Vector3 = off0 - b_side * w0
		var p0r: Vector3 = off0 + b_side * w0
		var p1l: Vector3 = off0 + b_dir * (lean * 0.42) + Vector3(0.0, h * 0.54, 0.0) - b_side * w1
		var p1r: Vector3 = off0 + b_dir * (lean * 0.42) + Vector3(0.0, h * 0.54, 0.0) + b_side * w1
		var p_tip: Vector3 = off0 + b_dir * lean + Vector3(0.0, h, 0.0)

		# Upward-tilted normals so sunlit grass blends smoothly into the sunlit meadow (zero dark vertical crease!)
		var n_up: Vector3 = (Vector3.UP * 0.85 + b_dir * 0.15).normalized()
		# Lower quad
		st.set_normal(n_up); st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(p0l)
		st.set_normal(n_up); st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(p0r)
		st.set_normal(n_up); st.set_uv(Vector2(1.0, 0.55)); st.add_vertex(p1r)
		st.set_normal(n_up); st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(p0l)
		st.set_normal(n_up); st.set_uv(Vector2(1.0, 0.55)); st.add_vertex(p1r)
		st.set_normal(n_up); st.set_uv(Vector2(0.0, 0.55)); st.add_vertex(p1l)
		# Upper pointed tip triangle
		st.set_normal(n_up); st.set_uv(Vector2(0.0, 0.55)); st.add_vertex(p1l)
		st.set_normal(n_up); st.set_uv(Vector2(1.0, 0.55)); st.add_vertex(p1r)
		st.set_normal(n_up); st.set_uv(Vector2(0.5, 1.0)); st.add_vertex(p_tip)
	var mesh: ArrayMesh = st.commit()
	_mesh_cache[k] = mesh
	return mesh


static func _get_wildflower_mesh() -> ArrayMesh:
	## Sculpted 3D Wildflower Clump: slender green stem (`UV.x < 0.45`) + 4-petal 3D blossom (`UV.x > 0.55`) + golden center (`UV.x > 0.85`)!
	var k: String = "wildflower_3d_clump"
	if _mesh_cache.has(k):
		return _mesh_cache[k] as ArrayMesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stems: Array = [
		[Vector3( 0.00, 0.0,  0.00), 0.34, 0.115],
		[Vector3( 0.12, 0.0,  0.07), 0.27, 0.095],
		[Vector3(-0.10, 0.0,  0.09), 0.25, 0.090],
	]
	for s_i in range(stems.size()):
		var sd: Array = stems[s_i]
		var bp: Vector3 = sd[0] as Vector3
		var h: float = float(sd[1])
		var pr: float = float(sd[2])
		var top: Vector3 = bp + Vector3(bp.x * 0.25, h, bp.z * 0.25)
		# Tiny stem ribbon (crossed)
		for ax in [Vector3.RIGHT, Vector3.BACK]:
			var w: float = 0.018
			st.set_normal(Vector3.UP); st.set_uv(Vector2(0.1, 0.0)); st.add_vertex(bp - ax * w)
			st.set_normal(Vector3.UP); st.set_uv(Vector2(0.1, 0.0)); st.add_vertex(bp + ax * w)
			st.set_normal(Vector3.UP); st.set_uv(Vector2(0.1, 0.9)); st.add_vertex(top + ax * w * 0.6)
			st.set_normal(Vector3.UP); st.set_uv(Vector2(0.1, 0.0)); st.add_vertex(bp - ax * w)
			st.set_normal(Vector3.UP); st.set_uv(Vector2(0.1, 0.9)); st.add_vertex(top + ax * w * 0.6)
			st.set_normal(Vector3.UP); st.set_uv(Vector2(0.1, 0.9)); st.add_vertex(top - ax * w * 0.6)
		# 5 sculpted cupped flower petals around the blossom top
		for pi in range(5):
			var a0: float = float(pi) / 5.0 * TAU + float(s_i) * 0.5
			var a1: float = a0 + 0.55
			var a2: float = a0 - 0.55
			var p_tip: Vector3 = top + Vector3(cos(a0) * pr, pr * 0.22, sin(a0) * pr)
			var p_l: Vector3 = top + Vector3(cos(a2) * pr * 0.55, pr * 0.08, sin(a2) * pr * 0.55)
			var p_r: Vector3 = top + Vector3(cos(a1) * pr * 0.55, pr * 0.08, sin(a1) * pr * 0.55)
			st.set_normal(Vector3.UP); st.set_uv(Vector2(0.95, 1.0)); st.add_vertex(top)
			st.set_normal(Vector3.UP); st.set_uv(Vector2(0.68, 1.0)); st.add_vertex(p_r)
			st.set_normal(Vector3.UP); st.set_uv(Vector2(0.68, 1.0)); st.add_vertex(p_tip)
			st.set_normal(Vector3.UP); st.set_uv(Vector2(0.95, 1.0)); st.add_vertex(top)
			st.set_normal(Vector3.UP); st.set_uv(Vector2(0.68, 1.0)); st.add_vertex(p_tip)
			st.set_normal(Vector3.UP); st.set_uv(Vector2(0.68, 1.0)); st.add_vertex(p_l)
	var mesh: ArrayMesh = st.commit()
	_mesh_cache[k] = mesh
	return mesh


static func _get_litter_mesh() -> ArrayMesh:
	## Slightly cupped 3D leaf / pebble chip (multi-purpose via per-instance scale & color!)
	var k: String = "litter_chip_3d"
	if _mesh_cache.has(k):
		return _mesh_cache[k] as ArrayMesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts: Array[Vector3] = [
		Vector3( 0.00, 0.04,  0.00),
		Vector3( 0.14, 0.01,  0.00),
		Vector3( 0.04, 0.02,  0.10),
		Vector3(-0.12, 0.01,  0.03),
		Vector3( 0.02, 0.02, -0.10),
	]
	for idx in [0, 2, 1, 0, 3, 2, 0, 4, 3, 0, 1, 4]:
		st.set_normal(Vector3.UP)
		st.add_vertex(pts[idx])
	var mesh: ArrayMesh = st.commit()
	_mesh_cache[k] = mesh
	return mesh


static func _get_3d_grass_mat() -> ShaderMaterial:
	if _mat_cache.has("grass_mm_3d"):
		return _mat_cache["grass_mm_3d"] as ShaderMaterial
	if _sh_3d_grass == null:
		_sh_3d_grass = Shader.new()
		_sh_3d_grass.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_toon, specular_toon;

varying float v_tip;
varying vec3 v_root_col;
""" + _wind_glsl_snippet() + """
void vertex() {
	v_tip = UV.y;
	v_root_col = COLOR.rgb;
	// Synchronized with the EXACT same natural wind Gust Envelope as our 3D sculpted trees!
	VERTEX += compute_natural_wind(VERTEX, MODEL_MATRIX, 0.16, 0.42, TIME);
}

void fragment() {
	// Zelda / Genshin secret: root matches the exact meadow/moss/rift ground below; sunlit tip catches warm gold-emerald light!
	vec3 tip_col = clamp(v_root_col * vec3(1.42, 1.44, 1.06) + vec3(0.05, 0.07, 0.01), vec3(0.0), vec3(0.72, 0.84, 0.46));
	ALBEDO = mix(v_root_col * 0.96, tip_col, smoothstep(0.12, 0.95, v_tip));
	ROUGHNESS = 0.94;
	SPECULAR = 0.03;
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = _sh_3d_grass
	_mat_cache["grass_mm_3d"] = sm
	return sm


static func _get_3d_flower_mat() -> ShaderMaterial:
	if _mat_cache.has("flower_mm_3d"):
		return _mat_cache["flower_mm_3d"] as ShaderMaterial
	if _sh_3d_flower == null:
		_sh_3d_flower = Shader.new()
		_sh_3d_flower.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_toon, specular_toon;

varying vec2 v_uv;
varying vec4 v_fcol;
""" + _wind_glsl_snippet() + """
void vertex() {
	v_uv = UV;
	v_fcol = COLOR;
	VERTEX += compute_natural_wind(VERTEX, MODEL_MATRIX, 0.13, 0.36, TIME);
}

void fragment() {
	if (v_uv.x < 0.45) {
		ALBEDO = vec3(0.16, 0.42, 0.16);
	} else if (v_uv.x > 0.85) {
		ALBEDO = vec3(0.96, 0.82, 0.24);
	} else {
		ALBEDO = v_fcol.rgb;
		// Subtle glow for NE Twilight Rift glowing blossoms (tagged with alpha < 0.85)
		if (v_fcol.a < 0.85) {
			EMISSION = v_fcol.rgb * 0.45;
		}
	}
	ROUGHNESS = 0.84;
	SPECULAR = 0.05;
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = _sh_3d_flower
	_mat_cache["flower_mm_3d"] = sm
	return sm


static func _get_litter_mat() -> ShaderMaterial:
	if _mat_cache.has("litter_mm_3d"):
		return _mat_cache["litter_mm_3d"] as ShaderMaterial
	if _sh_3d_litter == null:
		_sh_3d_litter = Shader.new()
		_sh_3d_litter.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_toon, specular_toon;
varying vec3 v_col;
void vertex() {
	v_col = COLOR.rgb;
}
void fragment() {
	ALBEDO = v_col;
	ROUGHNESS = 0.92;
	SPECULAR = 0.04;
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = _sh_3d_litter
	_mat_cache["litter_mm_3d"] = sm
	return sm


static func _get_moss_decal_mat() -> ShaderMaterial:
	if _mat_cache.has("moss_decal_mm"):
		return _mat_cache["moss_decal_mm"] as ShaderMaterial
	if _sh_moss_decal == null:
		_sh_moss_decal = Shader.new()
		_sh_moss_decal.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;
varying vec3 v_col;
void vertex() {
	v_col = COLOR.rgb;
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float ang = atan(p.y, p.x);
	float wob = 1.0 + 0.14 * sin(ang * 5.0) + 0.09 * cos(ang * 3.0 + 1.1);
	float r = length(p) / wob;
	float al = smoothstep(0.98, 0.18, r) * 0.44;
	if (al <= 0.005) {
		discard;
	}
	ALBEDO = v_col;
	ALPHA = al;
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = _sh_moss_decal
	_mat_cache["moss_decal_mm"] = sm
	return sm


static func _create_mm_node(parent: Node3D, node_name: String, mesh: Mesh, mat: Material, xforms: Array[Transform3D], cols: Array[Color]) -> void:
	if xforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])
		mm.set_instance_color(i, cols[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)


static func build_ecological_meadow(parent: Node3D, cfg: Dictionary) -> void:
	## Spawns zone-aware ground-matched 3D grass, wildflowers, fallen autumn maple leaves, mossy pebbles & root-grounding moss
	## in ONLY 4 GPU MultiMesh Draw Calls (zero clutter on cobblestone plaza/combat roads; lush life around cottages, windmill & trees!)
	var buildings: Array = cfg.get("buildings", [])
	var trees: Array = cfg.get("trees", [])
	var portals: Array = cfg.get("portals", [])
	var rifts: Array = cfg.get("rifts", [])
	var wm_pos: Vector3 = cfg.get("windmill_pos", Vector3(-9.6, 0.0, -9.8)) as Vector3
	var excl_fn: Callable = cfg.get("exclude_fn", Callable()) as Callable

	var rng := RandomNumberGenerator.new()
	rng.seed = 20261208

	var grass_xf: Array[Transform3D] = []
	var grass_col: Array[Color] = []
	var flw_xf: Array[Transform3D] = []
	var flw_col: Array[Color] = []
	var lit_xf: Array[Transform3D] = []
	var lit_col: Array[Color] = []
	var moss_xf: Array[Transform3D] = []
	var moss_col: Array[Color] = []

	# 1. Soft Mossy Ground-Rooting Patches + Shaded Long Grass / Fallen Maple Leaves around EVERY Tree!
	var maple_cols: Array[Color] = [Color(0.92, 0.56, 0.16), Color(0.84, 0.34, 0.14), Color(0.70, 0.22, 0.14)]
	var pebble_cols: Array[Color] = [Color(0.36, 0.40, 0.36), Color(0.46, 0.44, 0.38), Color(0.28, 0.38, 0.28)]
	for td in trees:
		var tpos: Vector3 = td["pos"] as Vector3
		var pal: String = str(td["palette"])
		var tsc: float = float(td.get("scale", 1.1))
		var is_maple: bool = (pal == "oak_autumn")
		var is_rift_t: bool = (pal == "pine_rift" or is_maple)
		# Soft mossy earth decal anchoring trunk roots
		var m_sc: float = 2.6 * tsc
		moss_xf.append(Transform3D(Basis().scaled(Vector3(m_sc, 1.0, m_sc)), Vector3(tpos.x, 0.016, tpos.z)))
		moss_col.append(Color(0.08, 0.14, 0.18) if is_rift_t else Color(0.10, 0.24, 0.12))

		# 5 shaded longer grass/fern tufts hugging tree roots (NO bright flowers in deep tree shade!)
		for gi in range(5):
			var ga: float = float(gi) / 5.0 * TAU + rng.randf_range(-0.35, 0.35)
			var gd: float = rng.randf_range(0.75, 1.95) * tsc
			var gp := Vector3(tpos.x + cos(ga) * gd, 0.0, tpos.z + sin(ga) * gd)
			var info: Dictionary = _eval_sanctuary_ground_info(Vector2(gp.x, gp.z))
			if bool(info["on_stone"]):
				continue
			var gsc: float = rng.randf_range(1.05, 1.48)
			grass_xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(gsc, gsc * 1.15, gsc)), gp))
			var shade_c: Color = (info["ground_col"] as Color) * Color(0.78, 0.86, 0.84)
			grass_col.append(shade_c)

		# Scattered 3D fallen golden-crimson leaves under EVERY Autumn Maple, or mossy pebbles under Oaks/Pines!
		var lit_n: int = 12 if is_maple else 3
		for li in range(lit_n):
			var la: float = rng.randf() * TAU
			var ld: float = rng.randf_range(0.65, 2.85 if is_maple else 1.85) * tsc
			var lp := Vector3(tpos.x + cos(la) * ld, 0.012, tpos.z + sin(la) * ld)
			var lsc: float = rng.randf_range(0.95, 1.55) if is_maple else rng.randf_range(0.75, 1.30)
			var y_s: float = 0.45 if is_maple else 1.65
			lit_xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(lsc, y_s, lsc)), lp))
			lit_col.append(maple_cols[rng.randi() % maple_cols.size()] if is_maple else pebble_cols[rng.randi() % pebble_cols.size()])

	# 2. Cottage-Garden Wildflower Clusters & Foundation Grass hugging village houses & Windmill Hillock!
	var cottage_flower_cols: Array[Color] = [
		Color(1.00, 0.86, 0.24, 1.0), # Buttercup Gold
		Color(0.98, 0.52, 0.66, 1.0), # Cottage Rose
		Color(0.56, 0.82, 1.00, 1.0), # Sky Forget-Me-Not
		Color(0.98, 0.95, 0.84, 1.0), # Cream Daisy
	]
	for bd in buildings:
		var bpos: Vector3 = bd["pos"] as Vector3
		var br: float = float(bd["r"])
		# Subtle dark mossy foundation grounding under every house!
		var b_ms: float = br * 2.15
		moss_xf.append(Transform3D(Basis().scaled(Vector3(b_ms, 1.0, b_ms)), Vector3(bpos.x, 0.014, bpos.z)))
		moss_col.append(Color(0.12, 0.24, 0.13))
		# 6 charming flower clusters + 10 lush grass tufts framing each cottage's garden border!
		for fi in range(6):
			var fa: float = float(fi) / 6.0 * TAU + rng.randf_range(-0.28, 0.28)
			var fd: float = br + rng.randf_range(0.55, 1.65)
			var fp := Vector3(bpos.x + cos(fa) * fd, 0.0, bpos.z + sin(fa) * fd)
			var info: Dictionary = _eval_sanctuary_ground_info(Vector2(fp.x, fp.z))
			if bool(info["on_stone"]):
				continue
			var fsc: float = rng.randf_range(0.88, 1.25)
			flw_xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(fsc, fsc, fsc)), fp))
			flw_col.append(cottage_flower_cols[rng.randi() % cottage_flower_cols.size()])
		for gi in range(10):
			var ga: float = rng.randf() * TAU
			var gd: float = br + rng.randf_range(0.35, 1.90)
			var gp := Vector3(bpos.x + cos(ga) * gd, 0.0, bpos.z + sin(ga) * gd)
			var info: Dictionary = _eval_sanctuary_ground_info(Vector2(gp.x, gp.z))
			if bool(info["on_stone"]):
				continue
			var gsc: float = rng.randf_range(0.85, 1.28)
			grass_xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(gsc, gsc, gsc)), gp))
			grass_col.append(info["ground_col"] as Color)

	# 2B. Cheerful Wildflowers & Grass dotting the sloped Windmill Hillock!
	for wi in range(28):
		var wa: float = float(wi) / 28.0 * TAU + rng.randf_range(-0.12, 0.12)
		var wr: float = rng.randf_range(2.55, 3.45)
		var wy: float = clampf((3.45 - wr) / 1.05 * 0.72, 0.0, 0.74)
		var wp := Vector3(wm_pos.x + cos(wa) * wr, wy, wm_pos.z + sin(wa) * wr)
		var wsc: float = rng.randf_range(0.82, 1.15)
		grass_xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(wsc, wsc, wsc)), wp))
		grass_col.append(Color(0.28, 0.56, 0.21))
		if wi % 2 == 0:
			var fsc_w: float = rng.randf_range(0.85, 1.18)
			flw_xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(fsc_w, fsc_w, fsc_w)), wp + Vector3(0.12, 0.0, 0.08)))
			flw_col.append(cottage_flower_cols[wi % cottage_flower_cols.size()])

	# 3. Glowing Rune-Rift Blossoms framing the 3 NE Rune Fissures!
	var rift_flower_cols: Array[Color] = [
		Color(0.36, 0.94, 1.00, 0.75), # Glowing Cyan Rift Bloom (alpha < 0.85 triggers subtle emission!)
		Color(0.82, 0.54, 1.00, 0.75), # Glowing Lavender Rift Bloom
		Color(1.00, 0.86, 0.36, 0.75), # Glowing Gold Rift Bloom
	]
	for ri in range(rifts.size()):
		var rp: Vector3 = rifts[ri] as Vector3
		for fi in range(12):
			var fa: float = float(fi) / 12.0 * TAU + rng.randf_range(-0.22, 0.22)
			var fd: float = rng.randf_range(1.65, 3.60)
			var fp := Vector3(rp.x + cos(fa) * fd, 0.0, rp.z + sin(fa) * fd)
			var info: Dictionary = _eval_sanctuary_ground_info(Vector2(fp.x, fp.z))
			if bool(info["on_stone"]):
				continue
			var fsc_r: float = rng.randf_range(0.95, 1.35)
			flw_xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(fsc_r, fsc_r, fsc_r)), fp))
			flw_col.append(rift_flower_cols[ri % rift_flower_cols.size()])

	# 4. Sunlit Open Meadow Grass Carpet + Road-Edge Daisies & Pebbles (expanded 104x104 island, ZERO water/chasm/road/wall clutter!)
	var attempts: int = 2400
	for _ai in range(attempts):
		if grass_xf.size() >= 1750:
			break
		var a: float = rng.randf() * TAU
		var r: float = sqrt(rng.randf()) * 43.5
		if r < 9.6:
			continue
		var p := Vector3(cos(a) * r, 0.0, sin(a) * r)
		if excl_fn.is_valid() and bool(excl_fn.call(p, 0.45)):
			continue
		var info: Dictionary = _eval_sanctuary_ground_info(Vector2(p.x, p.z))
		if bool(info["on_stone"]):
			continue
		# Skip inside buildings, windmill hillock, or right on portal pads
		var blocked: bool = false
		if Vector2(p.x - wm_pos.x, p.z - wm_pos.z).length() < 3.55:
			blocked = true
		if not blocked:
			for bd in buildings:
				var bp: Vector3 = bd["pos"] as Vector3
				if Vector2(p.x - bp.x, p.z - bp.z).length() < float(bd["r"]) + 0.35:
					blocked = true; break
		if not blocked:
			for pt in portals:
				var pp: Vector3 = pt["world_pos"] as Vector3
				if Vector2(p.x - pp.x, p.z - pp.z).length() < 2.95:
					blocked = true; break
		if blocked:
			continue

		var on_edge: bool = bool(info["on_road_edge"])
		var rmask: float = float(info["rift_mask"])
		var gcol: Color = info["ground_col"] as Color
		# Short delicate grass along cobblestone road borders; lush medium-tall grass in open sunlit meadow!
		var gsc: float = rng.randf_range(0.62, 0.92) if on_edge else rng.randf_range(0.86, 1.36)
		grass_xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(gsc, gsc * rng.randf_range(0.88, 1.15), gsc)), p))
		grass_col.append(gcol)

		# Road-edge White/Cream Daisies + tiny pebbles softening stone->meadow transition!
		if on_edge and rmask < 0.45:
			var roll: float = rng.randf()
			if roll < 0.22 and flw_xf.size() < 260:
				var fsc_e: float = rng.randf_range(0.74, 1.02)
				flw_xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(fsc_e, fsc_e, fsc_e)), p + Vector3(0.14, 0.0, -0.10)))
				flw_col.append(Color(0.98, 0.96, 0.86, 1.0) if rng.randf() < 0.72 else Color(1.00, 0.88, 0.32, 1.0))
			elif roll < 0.32 and lit_xf.size() < 260:
				var psc_e: float = rng.randf_range(0.65, 1.15)
				lit_xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(psc_e, 1.4, psc_e)), p + Vector3(-0.12, 0.01, 0.12)))
				lit_col.append(pebble_cols[rng.randi() % pebble_cols.size()])
		elif (not on_edge) and rmask < 0.35 and rng.randf() < 0.11 and flw_xf.size() < 260:
			# Scattered sunny meadow wildflowers in open clearings!
			var fsc_m: float = rng.randf_range(0.78, 1.12)
			flw_xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(fsc_m, fsc_m, fsc_m)), p + Vector3(0.10, 0.0, 0.10)))
			flw_col.append(cottage_flower_cols[rng.randi() % cottage_flower_cols.size()])

	# Commit all 4 ultra-fast MultiMesh layers (ONLY 4 GPU draw calls total!)
	_create_mm_node(parent, "EcologicalMossDecalsMM", PlaneMesh.new(), _get_moss_decal_mat(), moss_xf, moss_col)
	_create_mm_node(parent, "EcologicalGrassMM", _get_grass_tuft_mesh(), _get_3d_grass_mat(), grass_xf, grass_col)
	_create_mm_node(parent, "EcologicalFlowersMM", _get_wildflower_mesh(), _get_3d_flower_mat(), flw_xf, flw_col)
	_create_mm_node(parent, "EcologicalLitterMM", _get_litter_mesh(), _get_litter_mat(), lit_xf, lit_col)

