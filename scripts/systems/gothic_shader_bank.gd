class_name GothicShaderBank
extends RefCounted
## IRON CRYPT — Atmospheric 3D Shader & Living World VFX Library!
## - World-Space GPU Wind Shader for Trees, Bushes, Swaying Grass & Castle Banners (zero root slip!)
## - Volumetric Moonlight God-Ray Shafts + Drifting Low-Lying Crypt Mist
## - Living Flickering 3D Torch Flames + Rising Golden Embers + Swirling Runic Warp Portals
## - Gothic Cobblestone / Mossy Forest Ground + Rotating Arcane/Mech Rune Circles + Boss Red Telegraphs!

static var _wind_foliage_shader: Shader = null
static var _wind_banner_shader: Shader = null
static var _ground_shader: Shader = null
static var _torch_flame_shader: Shader = null
static var _moonbeam_shader: Shader = null
static var _portal_shader: Shader = null
static var _mist_shader: Shader = null
static var _rune_circle_shader: Shader = null
static var _telegraph_shader: Shader = null
static var _island_terrain_shader: Shader = null
static var _rune_rift_shader: Shader = null
static var _water_shader: Shader = null
static var _chasm_mist_shader: Shader = null
static var _light_halo_shader: Shader = null
static var _ground_pool_shader: Shader = null
static var _pvp_arena_ground_shader: Shader = null
static var _pvp_arena_sdf_tex: ImageTexture = null

static var _wind_materials_registry: Array[WeakRef] = []
static var _wind_mat_cache: Dictionary = {}
static var _img_tex_cache: Dictionary = {}


static func clear_static_caches() -> void:
	## Reclaims transient instance-ID wind ShaderMaterials & strong Texture2D refs on scene switch!
	_wind_mat_cache.clear()
	_img_tex_cache.clear()
	_wind_materials_registry.clear()


static func _get_wind_foliage_shader() -> Shader:
	if _wind_foliage_shader == null:
		_wind_foliage_shader = Shader.new()
		_wind_foliage_shader.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_toon, specular_toon;

uniform sampler2D albedo_tex : source_color, hint_default_white, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float wind_strength = 1.0;
uniform float wind_speed = 1.65;
uniform float sway_amp = 0.16;
uniform float flutter_amp = 0.035;
uniform float height_ref = 2.2;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h_mask = clamp(VERTEX.y / max(0.25, height_ref), 0.0, 1.6);
	h_mask = h_mask * h_mask;
	float gust = sin(wp.x * 0.34 + wp.z * 0.22 + TIME * wind_speed) * 0.68
	           + cos(wp.z * 0.48 - wp.x * 0.19 + TIME * (wind_speed * 0.77)) * 0.32;
	float flutter = sin((wp.x + VERTEX.x) * 4.2 + (wp.y + VERTEX.y) * 5.1 + TIME * (wind_speed * 3.1)) * flutter_amp;
	float push = (gust * sway_amp + flutter) * h_mask * wind_strength;
	VERTEX.x += push;
	VERTEX.z += push * 0.55;
	VERTEX.y -= abs(push) * 0.08;
}

void fragment() {
	vec4 tx = texture(albedo_tex, UV);
	ALBEDO = tx.rgb * tint.rgb;
	ROUGHNESS = 0.84;
	SPECULAR = 0.12;
	RIM = 0.24;
	RIM_TINT = 0.65;
}
"""
	return _wind_foliage_shader


static func _get_wind_banner_shader() -> Shader:
	if _wind_banner_shader == null:
		_wind_banner_shader = Shader.new()
		_wind_banner_shader.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_toon, specular_toon;

uniform sampler2D albedo_tex : source_color, hint_default_white, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float wind_strength = 1.0;
uniform float top_y = 2.4;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float hang = clamp((top_y - VERTEX.y) / max(0.4, top_y), 0.0, 1.3);
	float wave = sin(wp.x * 0.5 + VERTEX.y * 2.6 - TIME * 3.2) * 0.11
	           + cos(wp.z * 0.4 + TIME * 2.1) * 0.05;
	VERTEX.z += wave * hang * wind_strength;
	VERTEX.x += wave * 0.42 * hang * wind_strength;
}

void fragment() {
	vec4 tx = texture(albedo_tex, UV);
	ALBEDO = tx.rgb * tint.rgb;
	ROUGHNESS = 0.80;
	RIM = 0.22;
}
"""
	return _wind_banner_shader


static func apply_wind_to_node_tree(root: Node, sway_amp: float = 0.16, height_ref: float = 2.2, is_banner: bool = false, tint: Color = Color.WHITE) -> void:
	## Converts all MeshInstance3D surfaces under `root` to GPU Wind Shader while keeping their exact KayKit/Kenney PNG texture!
	if root is MeshInstance3D:
		var mi := root as MeshInstance3D
		if mi.mesh != null:
			var aabb: AABB = mi.mesh.get_aabb()
			var top_y: float = aabb.position.y + aabb.size.y
			var h_eff: float = maxf(0.35, aabb.size.y) if height_ref <= 0.0 else height_ref
			for si in range(mi.mesh.get_surface_count()):
				var orig: Material = mi.get_active_material(si)
				var tex: Texture2D = null
				var base_col: Color = tint
				if orig is StandardMaterial3D:
					tex = (orig as StandardMaterial3D).albedo_texture
					base_col = (orig as StandardMaterial3D).albedo_color * tint
				var tex_id: int = tex.get_instance_id() if tex != null else 0
				var q_href: float = snappedf(top_y if is_banner else h_eff, 0.5)
				var m_key: String = "%s|%d|%.2f,%.2f,%.2f|%.2f|%.1f" % [
					"B" if is_banner else "F", tex_id,
					snappedf(base_col.r, 0.05), snappedf(base_col.g, 0.05), snappedf(base_col.b, 0.05),
					snappedf(sway_amp, 0.04), q_href
				]
				var sm: ShaderMaterial = _wind_mat_cache.get(m_key, null) as ShaderMaterial
				if sm == null:
					sm = ShaderMaterial.new()
					if is_banner:
						sm.shader = _get_wind_banner_shader()
						sm.set_shader_parameter("top_y", q_href)
					else:
						sm.shader = _get_wind_foliage_shader()
						sm.set_shader_parameter("sway_amp", snappedf(sway_amp, 0.04))
						sm.set_shader_parameter("height_ref", q_href)
					if tex != null:
						sm.set_shader_parameter("albedo_tex", tex)
					sm.set_shader_parameter("tint", base_col)
					sm.set_shader_parameter("wind_strength", 1.0)
					_wind_mat_cache[m_key] = sm
					_wind_materials_registry.append(weakref(sm))
				mi.set_surface_override_material(si, sm)
	for c in root.get_children():
		apply_wind_to_node_tree(c, sway_amp, height_ref, is_banner, tint)


static func set_global_wind_detail(strength: float, flutter_amp: float) -> void:
	for i in range(_wind_materials_registry.size() - 1, -1, -1):
		var wr: WeakRef = _wind_materials_registry[i]
		var obj = wr.get_ref() if wr != null else null
		if obj == null or not (obj is ShaderMaterial):
			_wind_materials_registry.remove_at(i)
			continue
		var sm: ShaderMaterial = obj as ShaderMaterial
		sm.set_shader_parameter("wind_strength", strength)
		if sm.shader == _wind_foliage_shader:
			sm.set_shader_parameter("flutter_amp", flutter_amp)


static func get_gothic_ground_material(col_a: Color, col_b: Color, stone_ratio: float = 1.0, scale_f: float = 0.34) -> ShaderMaterial:
	if _ground_shader == null:
		_ground_shader = Shader.new()
		_ground_shader.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform vec4 col_a : source_color = vec4(0.14, 0.15, 0.20, 1.0);
uniform vec4 col_b : source_color = vec4(0.22, 0.24, 0.31, 1.0);
uniform float stone_ratio = 1.0;
uniform float scale_f = 0.34;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz * scale_f;
	float n1 = sin(p.x * 2.3 + cos(p.y * 2.1)) * 0.5 + 0.5;
	float n2 = cos(p.x * 5.1 - p.y * 4.3 + sin(p.x * 1.4)) * 0.5 + 0.5;
	float patch = clamp(n1 * 0.62 + n2 * 0.38, 0.0, 1.0);
	vec3 col = mix(col_a.rgb, col_b.rgb, patch);

	// Cobblestone tiles with subtle moss & moonlight sheen in courtyard center
	vec2 tile_uv = wpos.xz * 0.62;
	float row_off = floor(tile_uv.y) * 0.5;
	vec2 brick = abs(fract(vec2(tile_uv.x + row_off, tile_uv.y)) - 0.5);
	float mortar = smoothstep(0.42, 0.49, max(brick.x, brick.y));
	vec3 stone_col = col * (1.0 - mortar * 0.32);
	float moss = smoothstep(0.66, 0.92, sin(wpos.x * 0.55) * cos(wpos.z * 0.52)) * mortar;
	stone_col = mix(stone_col, vec3(0.14, 0.32, 0.22), moss * 0.45);

	// Soft grass wind-shimmer outside stone courtyard
	float grass_wave = sin(wpos.x * 1.8 + TIME * 1.9 + cos(wpos.z * 1.5)) * 0.5 + 0.5;
	vec3 grass_col = mix(col, col_b.rgb * 1.18, smoothstep(0.65, 0.96, grass_wave) * 0.24);

	ALBEDO = mix(grass_col, stone_col, clamp(stone_ratio, 0.0, 1.0));
	ROUGHNESS = mix(0.92, 0.72, stone_ratio * (1.0 - mortar));
	SPECULAR = mix(0.08, 0.26, stone_ratio);
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = _ground_shader
	mat.set_shader_parameter("col_a", col_a)
	mat.set_shader_parameter("col_b", col_b)
	mat.set_shader_parameter("stone_ratio", stone_ratio)
	mat.set_shader_parameter("scale_f", scale_f)
	return mat


static func make_sanctuary_island_ground_material() -> ShaderMaterial:
	## Concept-Art-Matched Seamless Hand-Painted Island Ground:
	## - Warm Hand-Painted Cobblestone Town Plaza + Winding Organic Stone Paths (`ground_cobble_plaza.jpg`)
	## - Sunlit Velvet Emerald Meadow (`ground_velvet_grass.jpg`) with soft sun-dapple & gentle wind shimmer
	## - Organic Twilight Dark-Forest Transition in the NE Rune-Rift Zone (`concept_03_full_world_panorama`!)
	if _island_terrain_shader == null:
		_island_terrain_shader = Shader.new()
		_island_terrain_shader.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform sampler2D tex_cobble : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_grass  : source_color, filter_linear_mipmap, repeat_enable;
uniform float cloud_phase = 0.0;
uniform float cloud_strength = 0.08;
uniform float night_warmth = 0.08;

varying vec3 wpos;

float seg_dist(vec2 p, vec2 a, vec2 b) {
	vec2 ba = b - a;
	float h = clamp(dot(p - a, ba) / max(0.0001, dot(ba, ba)), 0.0, 1.0);
	return length(p - a - ba * h);
}

float lagoon_sdf(vec2 xz) {
	// Organic curved South-SW Crystal Lagoon centered at (-4.0, 27.0)
	vec2 q = (xz - vec2(-4.0, 27.0)) / vec2(15.6, 5.8);
	float wob = sin(xz.x * 0.24 + 0.5) * 0.09 + cos(xz.y * 0.36 - xz.x * 0.14) * 0.06;
	return length(q) + wob - 1.0;
}

float chasm_sdf(vec2 xz) {
	// Dramatic East Abyssal Chasm trench centered along x = 28.0 + bend(z), z = -18..+24
	float cx = 28.0 + sin(xz.y * 0.13) * 1.35 + cos(xz.y * 0.31) * 0.45;
	float hw = 5.15 + sin(xz.y * 0.22 + 1.1) * 0.55;
	float dx = abs(xz.x - cx) - hw;
	float dz = abs(xz.y - 3.0) - 20.5;
	return max(dx, dz);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 xz = wpos.xz;
	// Cut clean true-3D holes for the sunken Crystal Lagoon & deep Abyssal Chasm!
	float d_lag = lagoon_sdf(xz);
	float d_chs = chasm_sdf(xz);
	if (d_lag < 0.0 || d_chs < 0.0) {
		discard;
	}

	// Organic low-frequency warp so plaza & village paths look hand-laid stone merging naturally into grass!
	float warp1 = sin(xz.x * 0.38 + cos(xz.y * 0.34)) * 0.85 + cos(xz.y * 0.62 - xz.x * 0.29) * 0.45;
	float warp2 = sin(xz.x * 1.15 - xz.y * 0.95) * 0.28;
	float w_tot = warp1 + warp2;

	// 1. Central Town Courtyard Plaza (around (0, 0.2), organic oval radius ~10.8m)
	float d_plaza = length((xz - vec2(0.0, 0.2)) * vec2(0.92, 1.02)) + w_tot * 0.95;
	float m_plaza = smoothstep(11.6, 9.2, d_plaza);

	// 2. Winding Village Cobblestone Paths
	float d_p_n  = seg_dist(xz, vec2(0.0, -2.0),  vec2(0.0, -16.5)) + warp2 * 0.55;
	float d_p_nw = seg_dist(xz, vec2(-2.0, -1.5), vec2(-13.8, -5.6)) + warp2 * 0.55;
	float d_p_ne = seg_dist(xz, vec2(2.0, -1.5),  vec2(17.5, -9.5)) + warp2 * 0.65;
	float d_p_se = seg_dist(xz, vec2(2.0, 2.0),   vec2(13.5, 7.6)) + warp2 * 0.55;
	float d_p_sw = seg_dist(xz, vec2(-2.0, 2.5),  vec2(-11.0, 7.2)) + warp2 * 0.55;
	float d_road = min(min(min(d_p_n, d_p_nw), min(d_p_ne, d_p_se)), d_p_sw);
	float m_road = smoothstep(2.35, 1.45, d_road);

	// 2B. Crisp 2-Lane Asphalt Vehicle Boulevard (West Loop + North Gate Axis + South Bridge Road + East Chasm Link!)
	float vr_west   = seg_dist(xz, vec2(-24.5, -30.5), vec2(-24.5, 17.5));
	float vr_north  = seg_dist(xz, vec2(-24.5, -30.5), vec2( 18.0, -30.5));
	float vr_gate   = seg_dist(xz, vec2(  0.0, -16.8), vec2(  0.0, -34.0));
	float vr_south  = seg_dist(xz, vec2(-24.5,  17.5), vec2( 19.2,  17.5));
	float vr_sbr1   = seg_dist(xz, vec2( -4.0,  17.5), vec2( -4.0,  21.8));
	float vr_sbr2   = seg_dist(xz, vec2( -4.0,  32.6), vec2( -4.0,  39.2));
	float vr_east1  = seg_dist(xz, vec2( 19.2,  17.5), vec2( 19.2,   4.0));
	float vr_east2  = seg_dist(xz, vec2( 19.2,   4.0), vec2( 23.0,   4.0));
	float d_vroad = min(min(min(vr_west, vr_north), min(vr_gate, vr_south)), min(min(vr_sbr1, vr_sbr2), min(vr_east1, vr_east2)));
	float m_asphalt = smoothstep(2.75, 2.50, d_vroad);
	float m_curb    = smoothstep(3.15, 2.90, d_vroad) * (1.0 - m_asphalt);

	// Soft sandy dirt border hugging stone edges & lagoon shoreline
	float m_shore_sand = smoothstep(0.24, 0.02, d_lag);
	float m_chasm_rock = smoothstep(2.10, 0.15, d_chs);
	float m_dirt_edge = clamp(smoothstep(13.0, 10.0, d_plaza) + smoothstep(3.1, 1.9, d_road) + m_shore_sand * 0.85, 0.0, 1.0);
	float cobble_raw = max(m_plaza, m_road);

	// Sample real hand-painted seamless textures
	vec3 tx_c1 = texture(tex_cobble, xz * 0.175).rgb;
	vec3 tx_c2 = texture(tex_cobble, xz * 0.072 + vec2(0.37, 0.19)).rgb;
	vec3 raw_cob = mix(tx_c1, tx_c2, 0.26);
	vec3 col_cobble = mix(vec3(0.44, 0.38, 0.32), raw_cob, 0.72) * vec3(0.76, 0.71, 0.62);

	vec3 tx_g1 = texture(tex_grass, xz * 0.140).rgb;
	vec3 tx_g2 = texture(tex_grass, xz * 0.052 + vec2(0.41, 0.63)).rgb;
	float gr_luma = dot(mix(tx_g1, tx_g2, 0.35), vec3(0.30, 0.55, 0.15));
	float sun_dapple = sin(xz.x * 0.16 + xz.y * 0.12) * 0.5 + 0.5;
	float dapple2 = cos(xz.x * 0.29 - xz.y * 0.23) * 0.5 + 0.5;
	float dap = clamp(sun_dapple * 0.62 + dapple2 * 0.38, 0.0, 1.0);
	vec3 meadow_shd = vec3(0.15, 0.39, 0.18);
	vec3 meadow_mid = vec3(0.24, 0.52, 0.19);
	vec3 meadow_sun = vec3(0.39, 0.65, 0.22);
	vec3 meadow_tint = mix(meadow_shd, meadow_mid, smoothstep(0.15, 0.62, dap));
	meadow_tint = mix(meadow_tint, meadow_sun, smoothstep(0.58, 0.94, dap));
	vec3 col_grass = meadow_tint * mix(0.80, 1.14, gr_luma);

	vec3 col_dirt = mix(vec3(0.48, 0.39, 0.26), col_cobble * vec3(0.95, 0.86, 0.70), 0.45) * mix(0.86, 1.08, gr_luma);
	vec3 col_chasm_rim = vec3(0.22, 0.20, 0.28) * mix(0.76, 1.12, dot(tx_c1, vec3(0.33, 0.45, 0.22)));

	float stone_luma = dot(tx_c1, vec3(0.33, 0.45, 0.22));
	float cobble_blend = smoothstep(0.28, 0.72, cobble_raw + (stone_luma - 0.52) * 0.42);

	vec3 base_col = mix(col_grass, col_dirt, m_dirt_edge * (1.0 - cobble_blend) * 0.76);
	base_col = mix(base_col, col_cobble, cobble_blend);

	// 3. NE Twilight Rift Forest Ground
	float rift_coord = (xz.x * 0.78 - xz.y * 0.62) + warp1 * 1.8;
	float rift_mask = smoothstep(10.5, 20.5, rift_coord);
	vec3 rift_soil = mix(vec3(0.12, 0.23, 0.27), vec3(0.20, 0.26, 0.34), dap) * mix(0.82, 1.12, gr_luma);
	vec3 rift_col = mix(rift_soil, col_cobble * vec3(0.68, 0.72, 0.82), cobble_blend * 0.85);
	base_col = mix(base_col, rift_col, rift_mask * 0.84);

	// Blend rocky volcanic rim along the Abyssal Chasm edge
	base_col = mix(base_col, col_chasm_rim, m_chasm_rock * 0.85);

	// 4. Paint 2-Lane Vehicle Asphalt Road + Stone Curbs + Warm-Gold Dashed Centerline!
	float grain = mix(0.92, 1.08, dot(tx_c1, vec3(0.35, 0.40, 0.25)));
	vec3 asphalt_col = vec3(0.23, 0.24, 0.27) * grain;
	// Subtle dashed lane divider along straight segments
	float dash_h = smoothstep(0.14, 0.05, abs(xz.y - 17.5)) * step(0.15, sin(xz.x * 1.35)) * step(-23.0, xz.x) * step(xz.x, 18.0);
	float dash_n = smoothstep(0.14, 0.05, abs(xz.y + 30.5)) * step(0.15, sin(xz.x * 1.35)) * step(-23.0, xz.x) * step(xz.x, 17.0);
	float dash_w = smoothstep(0.14, 0.05, abs(xz.x + 24.5)) * step(0.15, sin(xz.y * 1.35)) * step(-29.0, xz.y) * step(xz.y, 16.0);
	float dash_g = smoothstep(0.14, 0.05, abs(xz.x))        * step(0.15, sin(xz.y * 1.35)) * step(-33.5, xz.y) * step(xz.y, -17.5);
	float dash_m = clamp(dash_h + dash_n + dash_w + dash_g, 0.0, 1.0);
	// Crisp crosswalk stripes right in front of the Grand City Gate Arch (z = -28.0 & z = -20.6)!
	float cw_band = max(smoothstep(0.65, 0.45, abs(xz.y + 28.0)), smoothstep(0.65, 0.45, abs(xz.y + 20.6)));
	float cw_stripes = cw_band * step(0.1, sin(xz.x * 5.2)) * step(abs(xz.x), 2.25);
	// Crisp stone shoulder edge line
	float edge_line = smoothstep(2.46, 2.34, d_vroad) * smoothstep(2.14, 2.26, d_vroad) * 0.45;
	asphalt_col = mix(asphalt_col, vec3(0.84, 0.72, 0.36), dash_m * 0.76);
	asphalt_col = mix(asphalt_col, vec3(0.84, 0.82, 0.76), clamp(edge_line + cw_stripes * 0.65, 0.0, 0.85));
	vec3 curb_col = vec3(0.56, 0.54, 0.49) * grain;
	base_col = mix(base_col, curb_col, m_curb * 0.92);
	base_col = mix(base_col, asphalt_col, m_asphalt);

	// 5. Drifting Soft Sky-Cloud Shadows across the sunlit island (zero flicker!)
	float cld = sin(xz.x * 0.065 + cloud_phase) * cos(xz.y * 0.055 - cloud_phase * 0.72) * 0.5 + 0.5;
	base_col *= (1.0 - smoothstep(0.45, 0.88, cld) * cloud_strength);

	// Gentle outer edge vignette past r > 46
	float edge_v = smoothstep(46.0, 68.0, length(xz));
	base_col = mix(base_col, base_col * vec3(0.62, 0.70, 0.66), edge_v);

	ALBEDO = base_col;
	ROUGHNESS = mix(mix(0.94, 0.80, cobble_blend), 0.86, m_asphalt);
	SPECULAR = mix(mix(0.05, 0.16, cobble_blend), 0.12, m_asphalt);
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = _island_terrain_shader
	var t_cob: Texture2D = _load_image_tex_safe("res://assets/textures/ground_cobble_plaza.jpg")
	var t_grs: Texture2D = _load_image_tex_safe("res://assets/textures/ground_velvet_grass.jpg")
	if t_cob != null:
		sm.set_shader_parameter("tex_cobble", t_cob)
	if t_grs != null:
		sm.set_shader_parameter("tex_grass", t_grs)
	return sm


static func _load_image_tex_safe(res_path: String) -> Texture2D:
	if _img_tex_cache.has(res_path):
		return _img_tex_cache[res_path] as Texture2D
	if ResourceLoader.exists(res_path):
		var r := load(res_path) as Texture2D
		if r != null:
			_img_tex_cache[res_path] = r
			return r
	var read_p: String = res_path if FileAccess.file_exists(res_path) else ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(read_p):
		var img := Image.new()
		if img.load(read_p) == OK:
			if OS.has_feature("web") and (img.get_width() > 512 or img.get_height() > 512):
				img.resize(mini(512, img.get_width()), mini(512, img.get_height()), Image.INTERPOLATE_BILINEAR)
			img.generate_mipmaps()
			var itx := ImageTexture.create_from_image(img)
			_img_tex_cache[res_path] = itx
			return itx
	return null


static func make_rune_rift_fissure(col_glow: Color, radius: float = 2.8, beam_h: float = 6.2) -> Node3D:
	## Concept Art Top-Right Signature: Glowing Cracked Rune Ground Fissure + Slender Rising Energy Pillar (Gold / Cyan / Violet!)
	if _rune_rift_shader == null:
		_rune_rift_shader = Shader.new()
		_rune_rift_shader.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;
uniform vec4 col_glow : source_color = vec4(1.0, 0.82, 0.24, 1.0);
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) {
		discard;
	}
	float ang = atan(p.y, p.x);
	float jag = sin(ang * 5.0 + sin(r * 9.0) * 0.7) * 0.5 + 0.5;
	float crack = smoothstep(0.18, 0.0, abs(sin(ang * 3.0 + r * 3.8 + sin(ang * 7.0) * 0.35))) * smoothstep(0.95, 0.22, r);
	float pit = smoothstep(0.46, 0.14, r + jag * 0.08);
	float dark_rim = smoothstep(0.75, 0.38, r) * (1.0 - pit) * 0.55;
	float glow = clamp(pit * 0.92 + crack * 0.78, 0.0, 1.0);
	float pulse = 0.88 + 0.12 * sin(TIME * 3.6 + r * 4.0);
	float al = clamp(glow * pulse + dark_rim * 0.65, 0.0, 0.95);
	if (al <= 0.01) {
		discard;
	}
	vec3 rgb = mix(vec3(0.06, 0.07, 0.10), col_glow.rgb, clamp(glow * 1.15, 0.0, 1.0));
	rgb = mix(rgb, vec3(1.0, 0.99, 0.95), smoothstep(0.26, 0.04, r) * 0.85);
	ALBEDO = rgb;
	ALPHA = al;
}
"""
	var holder := Node3D.new()
	var sm := ShaderMaterial.new()
	sm.shader = _rune_rift_shader
	sm.set_shader_parameter("col_glow", col_glow)
	var fissure := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(radius * 2.0, radius * 2.0)
	fissure.mesh = pm
	fissure.position.y = 0.06
	fissure.material_override = sm
	fissure.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(fissure)

	var shaft := make_moonbeam_shaft(radius * 0.65, beam_h, Color(col_glow.r, col_glow.g, col_glow.b, 0.24))
	shaft.position.y = beam_h * 0.48
	holder.add_child(shaft)
	return holder


static func make_torch_flame_material(core_col: Color = Color(1.0, 0.82, 0.28), rim_col: Color = Color(1.0, 0.34, 0.08)) -> ShaderMaterial:
	if _torch_flame_shader == null:
		_torch_flame_shader = Shader.new()
		_torch_flame_shader.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

uniform vec4 core_col : source_color = vec4(1.0, 0.85, 0.32, 1.0);
uniform vec4 rim_col  : source_color = vec4(1.0, 0.32, 0.06, 1.0);
uniform float phase_seed = 0.0;

void vertex() {
	// Billboard toward camera + organic flame tongue sway
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		INV_VIEW_MATRIX[0],
		vec4(0.0, 1.0, 0.0, 0.0),
		INV_VIEW_MATRIX[2],
		MODEL_MATRIX[3]
	);
	float h = clamp(1.0 - UV.y, 0.0, 1.0);
	VERTEX.x += sin(TIME * 9.5 + phase_seed + h * 4.0) * 0.07 * h;
	VERTEX.y *= (0.92 + 0.14 * sin(TIME * 12.0 + phase_seed * 1.7));
}

void fragment() {
	vec2 p = vec2((UV.x - 0.5) * 2.0, 1.0 - UV.y);
	float taper = mix(0.75, 0.06, clamp(p.y, 0.0, 1.0));
	float wob = sin(p.y * 8.0 - TIME * 11.0 + phase_seed) * 0.10 * p.y;
	float d = abs(p.x + wob) / max(0.05, taper);
	float body = smoothstep(1.0, 0.15, d) * smoothstep(0.0, 0.14, p.y) * smoothstep(1.0, 0.35, p.y);
	float inner = smoothstep(0.55, 0.0, d) * smoothstep(0.75, 0.12, p.y);
	vec3 col = mix(rim_col.rgb, core_col.rgb, clamp(inner * 1.25, 0.0, 1.0));
	col = mix(col, vec3(1.0, 0.98, 0.90), inner * 0.55);
	ALBEDO = col;
	ALPHA = clamp(body * 0.95, 0.0, 1.0);
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = _torch_flame_shader
	sm.set_shader_parameter("core_col", core_col)
	sm.set_shader_parameter("rim_col", rim_col)
	sm.set_shader_parameter("phase_seed", randf() * 20.0)
	return sm


static func make_moonbeam_shaft(width: float = 3.2, height: float = 9.0, col: Color = Color(0.52, 0.74, 1.0, 0.14)) -> MeshInstance3D:
	if _moonbeam_shader == null:
		_moonbeam_shader = Shader.new()
		_moonbeam_shader.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

uniform vec4 beam_col : source_color = vec4(0.52, 0.74, 1.0, 0.14);

void fragment() {
	float cx = 1.0 - abs(UV.x - 0.5) * 2.0;
	float edge = smoothstep(0.0, 0.65, cx);
	float vfade = smoothstep(0.0, 0.22, UV.y) * smoothstep(1.0, 0.12, UV.y);
	float dust = 0.88 + 0.12 * sin(UV.y * 14.0 - TIME * 0.9 + UV.x * 6.0);
	ALBEDO = beam_col.rgb;
	ALPHA = edge * vfade * dust * beam_col.a;
}
"""
	var root := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(width, height)
	root.mesh = q
	var sm := ShaderMaterial.new()
	sm.shader = _moonbeam_shader
	sm.set_shader_parameter("beam_col", col)
	root.material_override = sm
	root.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_to_group("tier_moonbeam")
	return root


static func make_portal_vortex(width: float, height: float, col_outer: Color, col_core: Color) -> MeshInstance3D:
	if _portal_shader == null:
		_portal_shader = Shader.new()
		_portal_shader.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

uniform vec4 col_outer : source_color = vec4(0.52, 0.24, 1.0, 0.90);
uniform vec4 col_core  : source_color = vec4(0.36, 0.95, 1.0, 0.95);

void fragment() {
	vec2 p = (UV - vec2(0.5, 0.52)) * vec2(2.15, 1.95);
	float r = length(p);
	if (r > 1.0) discard;
	float a = atan(p.y, p.x);
	float swirl = sin(a * 5.0 - r * 9.5 + TIME * 3.4) * 0.5 + 0.5;
	float runes = step(0.48, sin((a + TIME * 1.1) * 14.0)) * smoothstep(0.94, 0.82, r) * smoothstep(0.66, 0.76, r);
	float rim = smoothstep(0.98, 0.80, r) * smoothstep(0.45, 0.78, r);
	float core = smoothstep(0.68, 0.0, r);
	vec3 c = mix(col_outer.rgb, col_core.rgb, clamp(swirl * 0.55 + core * 0.65, 0.0, 1.0));
	c = mix(c, vec3(1.0, 0.98, 0.94), runes * 0.65 + core * 0.35);
	float alpha = clamp((rim * 0.85 + core * 0.72 + swirl * 0.28 + runes * 0.55) * (1.0 - smoothstep(0.86, 1.0, r)), 0.0, 0.96);
	ALBEDO = c;
	ALPHA = alpha * col_outer.a;
}
"""
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(width, height)
	mi.mesh = q
	var sm := ShaderMaterial.new()
	sm.shader = _portal_shader
	sm.set_shader_parameter("col_outer", col_outer)
	sm.set_shader_parameter("col_core", col_core)
	mi.material_override = sm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func make_drifting_mist_quad(size_xz: Vector2, y_pos: float, col: Color = Color(0.42, 0.52, 0.78, 0.13)) -> MeshInstance3D:
	if _mist_shader == null:
		_mist_shader = Shader.new()
		_mist_shader.code = """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;

uniform vec4 mist_col : source_color = vec4(0.42, 0.52, 0.78, 0.13);

varying vec3 wp;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 u1 = wp.xz * 0.08 + vec2(TIME * 0.035, TIME * 0.018);
	vec2 u2 = wp.xz * 0.13 - vec2(TIME * 0.022, TIME * 0.029);
	float m1 = sin(u1.x * 3.1 + cos(u1.y * 2.7)) * 0.5 + 0.5;
	float m2 = cos(u2.x * 2.5 - sin(u2.y * 3.3)) * 0.5 + 0.5;
	float edge = smoothstep(0.0, 0.22, UV.x) * smoothstep(1.0, 0.78, UV.x) * smoothstep(0.0, 0.22, UV.y) * smoothstep(1.0, 0.78, UV.y);
	float density = smoothstep(0.32, 0.88, m1 * 0.58 + m2 * 0.42) * edge;
	ALBEDO = mist_col.rgb;
	ALPHA = density * mist_col.a;
}
"""
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = size_xz
	mi.mesh = pm
	var sm := ShaderMaterial.new()
	sm.shader = _mist_shader
	sm.set_shader_parameter("mist_col", col)
	mi.material_override = sm
	mi.position.y = y_pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.add_to_group("tier_mist")
	return mi


static func make_rune_circle_disc(diameter: float, col: Color, spin_spd: float = 0.75, y_offset: float = 0.05) -> MeshInstance3D:
	if _rune_circle_shader == null:
		_rune_circle_shader = Shader.new()
		_rune_circle_shader.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

uniform vec4 tint : source_color = vec4(0.38, 0.90, 1.0, 0.85);
uniform float spin_speed = 0.75;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) discard;
	float a1 = atan(p.y, p.x) + TIME * spin_speed;
	float a2 = atan(p.y, p.x) - TIME * spin_speed * 1.4;
	float r_out = smoothstep(0.99, 0.94, r) * smoothstep(0.86, 0.91, r);
	float r_mid = smoothstep(0.72, 0.68, r) * smoothstep(0.62, 0.66, r);
	float r_in  = smoothstep(0.38, 0.34, r) * smoothstep(0.28, 0.32, r);
	float gear_teeth = step(0.35, sin(a1 * 18.0)) * smoothstep(0.89, 0.84, r) * smoothstep(0.73, 0.77, r);
	float hex_star = smoothstep(0.05, 0.012, abs(r - (0.50 + 0.14 * cos(a2 * 6.0))));
	float glow = (1.0 - smoothstep(0.0, 0.95, r)) * 0.22;
	float m = clamp(r_out + r_mid * 0.85 + r_in * 0.8 + gear_teeth * 0.75 + hex_star * 0.85 + glow, 0.0, 1.0);
	ALBEDO = mix(tint.rgb, vec3(1.0, 0.98, 0.92), clamp(r_out + hex_star, 0.0, 1.0) * 0.45);
	ALPHA = m * tint.a * (0.88 + 0.12 * sin(TIME * 3.8));
}
"""
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(diameter, diameter)
	q.orientation = PlaneMesh.FACE_Y
	mi.mesh = q
	var sm := ShaderMaterial.new()
	sm.shader = _rune_circle_shader
	sm.set_shader_parameter("tint", col)
	sm.set_shader_parameter("spin_speed", spin_spd)
	mi.material_override = sm
	mi.position.y = y_offset
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func _make_light_halo_mat(col: Color) -> ShaderMaterial:
	if _light_halo_shader == null:
		_light_halo_shader = Shader.new()
		_light_halo_shader.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform vec4 col_glow : source_color = vec4(1.0, 0.72, 0.28, 1.0);
uniform float glow_alpha = 0.75;
void vertex() {
	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		vec4(INV_VIEW_MATRIX[0].xyz * sx, 0.0),
		vec4(INV_VIEW_MATRIX[1].xyz * sy, 0.0),
		vec4(INV_VIEW_MATRIX[2].xyz, 0.0),
		MODEL_MATRIX[3]
	);
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0 || glow_alpha <= 0.005) discard;
	float halo = exp(-r * r * 4.4) * smoothstep(1.0, 0.35, r);
	float core = exp(-r * r * 18.0);
	float al = clamp(halo * 0.56 + core * 0.65, 0.0, 1.0) * glow_alpha;
	if (al <= 0.004) discard;
	ALBEDO = mix(col_glow.rgb, vec3(1.0, 0.96, 0.82), core * 0.65);
	ALPHA = al;
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = _light_halo_shader
	sm.set_shader_parameter("col_glow", col)
	sm.set_shader_parameter("glow_alpha", 0.0)
	return sm


static func _make_ground_pool_mat(col: Color) -> ShaderMaterial:
	if _ground_pool_shader == null:
		_ground_pool_shader = Shader.new()
		_ground_pool_shader.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform vec4 col_glow : source_color = vec4(1.0, 0.68, 0.24, 1.0);
uniform float glow_alpha = 0.55;
uniform float phase_seed = 0.0;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0 || glow_alpha <= 0.005) discard;
	float flick = 0.92 + 0.08 * sin(TIME * 6.5 + phase_seed) + 0.04 * cos(TIME * 13.0 + phase_seed * 1.7);
	float pool = exp(-r * r * 3.2) * smoothstep(1.0, 0.20, r);
	float al = pool * 0.42 * glow_alpha * flick;
	if (al <= 0.003) discard;
	ALBEDO = mix(col_glow.rgb, vec3(1.0, 0.92, 0.68), exp(-r * r * 9.0) * 0.45);
	ALPHA = al;
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = _ground_pool_shader
	sm.set_shader_parameter("col_glow", col)
	sm.set_shader_parameter("glow_alpha", 0.0)
	sm.set_shader_parameter("phase_seed", randf() * 24.0)
	return sm


static func spawn_living_torch_flame(parent: Node3D, local_pos: Vector3, light_col: Color = Color(1.0, 0.64, 0.24), omni_range: float = 11.5, is_primary_light: bool = false, ground_drop_y: float = -1.0, pool_radius: float = 5.4) -> Node3D:
	var holder := Node3D.new()
	holder.position = local_pos
	parent.add_child(holder)

	var flame := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.46, 0.68)
	flame.mesh = q
	flame.material_override = make_torch_flame_material(
		light_col.lerp(Color(1.0, 0.95, 0.65), 0.55),
		light_col.lerp(Color(1.0, 0.22, 0.05), 0.55)
	)
	flame.position.y = 0.24
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(flame)

	# Warm Glowing Lantern Halo (auto-brightens smoothly at Sunset & Night!)
	var halo_mi := MeshInstance3D.new()
	var hq := QuadMesh.new()
	hq.size = Vector2(2.4, 2.4)
	halo_mi.mesh = hq
	var hmat := _make_light_halo_mat(light_col)
	halo_mi.material_override = hmat
	halo_mi.position.y = 0.26
	halo_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	halo_mi.set_meta("night_glow_mat", hmat)
	halo_mi.set_meta("night_glow_max", 0.72)
	halo_mi.add_to_group("tier_night_glow")
	holder.add_child(halo_mi)

	# Optional Warm Amber Ground Light Pool directly beneath Streetlamps & Torches!
	if ground_drop_y >= 0.0:
		var pool_mi := MeshInstance3D.new()
		var pq := PlaneMesh.new()
		pq.size = Vector2(pool_radius * 2.0, pool_radius * 2.0)
		pool_mi.mesh = pq
		var pmat := _make_ground_pool_mat(light_col)
		pool_mi.material_override = pmat
		pool_mi.position.y = -ground_drop_y + 0.06
		pool_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pool_mi.set_meta("night_glow_mat", pmat)
		pool_mi.set_meta("night_glow_max", 0.88)
		pool_mi.add_to_group("tier_night_glow")
		holder.add_child(pool_mi)

	var omni := OmniLight3D.new()
	omni.light_color = light_col
	omni.light_energy = 1.45 if is_primary_light else 1.15
	omni.omni_range = maxf(omni_range, 11.0)
	omni.omni_attenuation = 1.38
	omni.position.y = 0.42
	omni.set_meta("base_energy", omni.light_energy)
	omni.set_meta("flicker_seed", randf() * 30.0)
	omni.add_to_group("tier_torch_primary" if is_primary_light else "tier_torch_secondary")
	holder.add_child(omni)
	return holder


static func spawn_torch_stand(parent: Node3D, pos: Vector3, light_col: Color = Color(1.00, 0.64, 0.22), omni_range: float = 12.0, is_primary_light: bool = true) -> Node3D:
	## Sculpted 3D Gothic Wrought-Iron & Stone Torch Brazier Stand with living flame, warm halo, ground pool & real OmniLight3D!
	var stand := Node3D.new()
	stand.position = pos
	parent.add_child(stand)

	var iron_m := StandardMaterial3D.new()
	iron_m.albedo_color = Color(0.18, 0.19, 0.22); iron_m.roughness = 0.76; iron_m.metallic = 0.35
	iron_m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON; iron_m.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	var base_m := StandardMaterial3D.new()
	base_m.albedo_color = Color(0.42, 0.40, 0.37); base_m.roughness = 0.90; base_m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON

	# Stone Plinth Base
	var b_mi := MeshInstance3D.new()
	var b_cyl := CylinderMesh.new(); b_cyl.top_radius = 0.22; b_cyl.bottom_radius = 0.30; b_cyl.height = 0.26; b_cyl.radial_segments = 8
	b_mi.mesh = b_cyl; b_mi.position.y = 0.13; b_mi.material_override = base_m
	stand.add_child(b_mi)

	# Dark Iron Post
	var p_mi := MeshInstance3D.new()
	var p_cyl := CylinderMesh.new(); p_cyl.top_radius = 0.065; p_cyl.bottom_radius = 0.085; p_cyl.height = 1.32; p_cyl.radial_segments = 8
	p_mi.mesh = p_cyl; p_mi.position.y = 0.82; p_mi.material_override = iron_m
	stand.add_child(p_mi)

	# Flared Iron Brazier Cup
	var c_mi := MeshInstance3D.new()
	var c_cyl := CylinderMesh.new(); c_cyl.top_radius = 0.24; c_cyl.bottom_radius = 0.10; c_cyl.height = 0.24; c_cyl.radial_segments = 8
	c_mi.mesh = c_cyl; c_mi.position.y = 1.50; c_mi.material_override = iron_m
	stand.add_child(c_mi)

	# Glowing Ember Core inside Cup
	var e_mi := MeshInstance3D.new()
	var e_sp := SphereMesh.new(); e_sp.radius = 0.16; e_sp.height = 0.18; e_sp.radial_segments = 8; e_sp.rings = 5
	var e_mat := StandardMaterial3D.new(); e_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; e_mat.albedo_color = light_col.lightened(0.25)
	e_mi.mesh = e_sp; e_mi.position.y = 1.60; e_mi.material_override = e_mat; e_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stand.add_child(e_mi)

	spawn_living_torch_flame(stand, Vector3(0.0, 1.58, 0.0), light_col, omni_range, is_primary_light, 1.58, 6.0)
	return stand


static func make_anime_water_material() -> ShaderMaterial:
	## Storybook 2.5D Crystal Lagoon Water Shader — turquoise-emerald depth, animated caustics, shore foam, live Day-Night tint!
	if _water_shader == null:
		_water_shader = Shader.new()
		_water_shader.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform vec4 sun_tint : source_color = vec4(1.00, 0.94, 0.82, 1.0);
uniform float night_warmth = 0.08;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += sin(wpos.x * 0.65 + TIME * 1.8) * 0.045 + cos(wpos.z * 0.80 - TIME * 1.4) * 0.035;
}

void fragment() {
	vec2 xz = wpos.xz;
	vec2 q = (xz - vec2(-4.0, 27.0)) / vec2(15.6, 5.8);
	float wob = sin(xz.x * 0.24 + 0.5) * 0.09 + cos(xz.y * 0.36 - xz.x * 0.14) * 0.06;
	float shore_r = length(q) + wob;

	// Animated dual-layer anime water ripples & sun caustics
	float w1 = sin(xz.x * 1.45 + TIME * 1.7 + sin(xz.y * 0.95) * 1.2) * 0.5 + 0.5;
	float w2 = cos(xz.y * 1.85 - TIME * 1.3 + cos(xz.x * 1.15) * 1.1) * 0.5 + 0.5;
	float caustic = smoothstep(0.68, 0.94, w1 * w2);
	float sparkle = pow(max(0.0, sin(xz.x * 3.8 + TIME * 2.6) * cos(xz.y * 4.2 - TIME * 2.1)), 10.0);

	// Depth color: bright emerald-turquoise near shallow shores -> rich sapphire-teal in center
	vec3 shallow_day = vec3(0.20, 0.68, 0.66);
	vec3 deep_day    = vec3(0.08, 0.36, 0.52);
	vec3 shallow_ngt = vec3(0.10, 0.34, 0.48);
	vec3 deep_ngt    = vec3(0.05, 0.16, 0.32);
	vec3 c_shal = mix(shallow_day, shallow_ngt, night_warmth * 0.72);
	vec3 c_deep = mix(deep_day, deep_ngt, night_warmth * 0.72);
	vec3 col = mix(c_deep, c_shal, smoothstep(0.35, 0.96, shore_r));

	// Tint ripples & sparkles gently by Sun / Sunset / Moon color!
	col = mix(col, sun_tint.rgb * 0.92, caustic * 0.30 + sparkle * 0.45);

	// Animated crisp white anime shoreline foam hugging the lagoon banks!
	float foam_w = sin(xz.x * 2.4 + xz.y * 1.9 - TIME * 2.8) * 0.04;
	float foam = smoothstep(0.86, 0.97, shore_r + foam_w) * 0.78;
	col = mix(col, mix(vec3(0.88, 0.96, 0.98), sun_tint.rgb, 0.28), foam);

	ALBEDO = col;
	ROUGHNESS = 0.28;
	SPECULAR = 0.32;
	ALPHA = 0.90;
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = _water_shader
	return sm


static func make_chasm_mist_material(col_deep: Color = Color(0.16, 0.14, 0.36, 0.72), col_glow: Color = Color(0.38, 0.62, 0.98, 0.55)) -> ShaderMaterial:
	## Swirling Abyssal Rune Chasm Mist filling the -8.5m deep eastern gorge!
	if _chasm_mist_shader == null:
		_chasm_mist_shader = Shader.new()
		_chasm_mist_shader.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

uniform vec4 col_deep : source_color = vec4(0.16, 0.14, 0.36, 0.72);
uniform vec4 col_glow : source_color = vec4(0.38, 0.62, 0.98, 0.55);

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = wpos.xz * 0.14;
	float n1 = sin(uv.x * 2.4 + TIME * 0.38 + cos(uv.y * 2.1 - TIME * 0.24)) * 0.5 + 0.5;
	float n2 = cos(uv.y * 3.1 - TIME * 0.30 + sin(uv.x * 1.9 + TIME * 0.18)) * 0.5 + 0.5;
	float wisp = n1 * 0.58 + n2 * 0.42;
	float edge_x = smoothstep(0.0, 0.18, UV.x) * smoothstep(1.0, 0.82, UV.x);
	float edge_y = smoothstep(0.0, 0.14, UV.y) * smoothstep(1.0, 0.86, UV.y);
	vec3 col = mix(col_deep.rgb, col_glow.rgb, smoothstep(0.38, 0.84, wisp));
	ALBEDO = col;
	ALPHA = clamp((0.36 + wisp * 0.56) * edge_x * edge_y * col_deep.a, 0.0, 0.90);
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = _chasm_mist_shader
	sm.set_shader_parameter("col_deep", col_deep)
	sm.set_shader_parameter("col_glow", col_glow)
	return sm


static func _seg_dist_2d(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ba: Vector2 = b - a
	var denom: float = maxf(0.0001, ba.dot(ba))
	var h: float = clampf((p - a).dot(ba) / denom, 0.0, 1.0)
	return (p - a - ba * h).length()


static func _sstep_f(e0: float, e1: float, x: float) -> float:
	var t: float = clampf((x - e0) / (e1 - e0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


static func _get_pvp_arena_sdf_tex() -> ImageTexture:
	## Pre-bakes all 11 static PvP 3D Arena road/plaza SDFs into a single 256x192 RGBA8 LUT once (0.25m/texel)!
	## Eliminates 8 seg_dist() + 3 trig warps per pixel every single frame on mobile GPUs!
	if _pvp_arena_sdf_tex != null:
		return _pvp_arena_sdf_tex
	const W: int = 256
	const H: int = 192
	var im := Image.create(W, H, false, Image.FORMAT_RGBA8)
	var a_mid := Vector2(-21.0, 0.0); var b_mid := Vector2(21.0, 0.0)
	var a_n := Vector2(-14.2, -12.2); var b_n := Vector2(14.2, -12.2)
	var a_s := Vector2(-14.2, 12.2); var b_s := Vector2(14.2, 12.2)
	var a_c := Vector2(0.0, -12.2); var b_c := Vector2(0.0, 12.2)
	var a_nw := Vector2(-20.2, -1.2); var b_nw := Vector2(-14.0, -12.0)
	var a_sw := Vector2(-20.2, 1.2); var b_sw := Vector2(-14.0, 12.0)
	var a_ne := Vector2(20.2, -1.2); var b_ne := Vector2(14.0, -12.0)
	var a_se := Vector2(20.2, 1.2); var b_se := Vector2(14.0, 12.0)
	var c_blue := Vector2(-21.0, 0.0)
	var c_red := Vector2(21.0, 0.0)
	for iy in range(H):
		var wz: float = -24.0 + (float(iy) + 0.5) * (48.0 / float(H))
		for ix in range(W):
			var wx: float = -32.0 + (float(ix) + 0.5) * (64.0 / float(W))
			var p := Vector2(wx, wz)
			var edge_w: float = sin(wx * 1.35 + cos(wz * 1.25)) * 0.24 + cos(wz * 2.7 - wx * 2.1) * 0.11
			var d_cp: float = p.length() - 5.55
			var d_bb: float = (p - c_blue).length() - 5.15
			var d_rb: float = (p - c_red).length() - 5.15
			var d_plazas: float = minf(d_cp, minf(d_bb, d_rb))
			var d_r: float = minf(
				minf(_seg_dist_2d(p, a_mid, b_mid) - 2.95, _seg_dist_2d(p, a_c, b_c) - 1.95),
				minf(
					minf(_seg_dist_2d(p, a_n, b_n) - 1.85, _seg_dist_2d(p, a_s, b_s) - 1.85),
					minf(
						minf(_seg_dist_2d(p, a_nw, b_nw) - 1.72, _seg_dist_2d(p, a_sw, b_sw) - 1.72),
						minf(_seg_dist_2d(p, a_ne, b_ne) - 1.72, _seg_dist_2d(p, a_se, b_se) - 1.72)
					)
				)
			)
			var d_all: float = minf(d_plazas, d_r) + edge_w
			var stone_m: float = _sstep_f(0.32, -0.28, d_all)
			var curb_m: float = _sstep_f(0.62, 0.14, absf(d_all))
			var dirt_m: float = _sstep_f(1.35, 0.15, d_all) * (1.0 - stone_m)
			var d_enc: float = clampf((d_all + 1.5) * 0.5, 0.0, 1.0)
			im.set_pixel(ix, iy, Color(stone_m, dirt_m, curb_m, d_enc))
	_pvp_arena_sdf_tex = ImageTexture.create_from_image(im)
	return _pvp_arena_sdf_tex


static func make_pvp_3d_ground_material() -> ShaderMaterial:
	## 3D Relief PvP Battlefield Terrain Shader tuned for 0.45x heroes (1:1 main game) Walking Optic Flow (1 step ~ 0.53m, 1 stone ~ 0.85m):
	## - Pre-baked 256x192 Road/Plaza SDF Mask LUT (replaces 8 seg_dist + 3 trig warps/pixel with 1 texture fetch!)
	## - True view-space NORMAL bevel perturbation on chiseled 0.85m ashlar road/plaza flagstones + mortar Ambient Occlusion!
	## - High-frequency 1.45m emerald grass micro-relief + wind-dapple scaled to the 0.45x hero stride!
	if _pvp_arena_ground_shader == null:
		_pvp_arena_ground_shader = Shader.new()
		_pvp_arena_ground_shader.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform sampler2D tex_cobble : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_grass  : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_sdf    : filter_linear, repeat_disable;

varying vec3 wpos;

// Surface pattern density vs 0.72x-tuned original: 0.72 / 0.45 = 1.6 -> stones/grass match the 0.45x hero stride (lane geometry stays in real meters!)
const float PAT = 1.6;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

// Analytical 3D ashlar stone heightfield (1.35m stride scale -> crisp optic flow under feet!)
vec4 stone_relief(vec2 xz) {
	vec2 uv = xz * vec2(0.76, 0.92);
	float row = floor(uv.y);
	uv.x += mod(row, 2.0) * 0.5 + (hash21(vec2(row, 3.7)) - 0.5) * 0.18;
	vec2 cell = floor(uv);
	vec2 f = fract(uv) - 0.5;
	float rnd = hash21(cell);
	// Beveled stone plateau + recessed mortar groove
	float bx = smoothstep(0.49, 0.39, abs(f.x));
	float by = smoothstep(0.49, 0.38, abs(f.y));
	float micro = sin(xz.x * 5.8 + rnd * 6.2) * cos(xz.y * 5.4 - rnd * 4.1) * 0.08;
	float h = bx * by * (0.88 + rnd * 0.22) + micro * bx * by;
	// Analytical bevel slope for crisp 3D sun-lit stone edges!
	float gx = -sign(f.x) * (1.0 - smoothstep(0.36, 0.49, abs(f.x))) * smoothstep(0.33, 0.42, abs(f.x)) * by * 1.45;
	float gz = -sign(f.y) * (1.0 - smoothstep(0.35, 0.49, abs(f.y))) * smoothstep(0.32, 0.42, abs(f.y)) * bx * 1.45;
	return vec4(h, gx, gz, rnd);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 xz = wpos.xz;
	vec2 xp = xz * PAT;
	// Single LUT lookup replaces all 11 road/plaza SDFs & edge warp trigonometry!
	vec2 sdf_uv = clamp((xz + vec2(32.0, 24.0)) / vec2(64.0, 48.0), vec2(0.0), vec2(1.0));
	vec4 smsk = texture(tex_sdf, sdf_uv);
	float stone_m = smsk.r;
	float dirt_m  = smsk.g;
	float curb_m  = smsk.b;
	float d_all   = smsk.a * 2.0 - 1.5;

	float d_center_plaza = length(xz) - 5.55;
	float d_blue_base = length(xz - vec2(-21.0, 0.0)) - 5.15;
	float d_red_base  = length(xz - vec2( 21.0, 0.0)) - 5.15;

	// 1) Crisp 1.35m 3D Carved Stone Flagstones (only compute stone_relief when stone_m > 0.01!)
	vec4 sr = (stone_m > 0.01) ? stone_relief(xp) : vec4(1.0, 0.0, 0.0, 0.5);
	float sh = sr.x;
	float mortar = 1.0 - clamp(sh, 0.0, 1.0);
	vec3 tx_c = texture(tex_cobble, xp * 0.44).rgb;
	vec3 stone_tint = mix(vec3(0.56, 0.57, 0.63), vec3(0.76, 0.75, 0.79), sr.w);
	// Warm golden plaza stone near center flag, cool sapphire/crimson subtle tint at team bases
	float plaza_m = smoothstep(0.4, -0.4, d_center_plaza);
	float b_base_m = smoothstep(0.4, -0.6, d_blue_base);
	float r_base_m = smoothstep(0.4, -0.6, d_red_base);
	stone_tint = mix(stone_tint, vec3(0.80, 0.77, 0.70), plaza_m * 0.55);
	stone_tint = mix(stone_tint, vec3(0.56, 0.68, 0.86), b_base_m * 0.42);
	stone_tint = mix(stone_tint, vec3(0.82, 0.60, 0.60), r_base_m * 0.42);
	vec3 stone_col = mix(tx_c, stone_tint, 0.46) * (0.64 + 0.44 * sh);
	// Moss nestled inside stone mortar joints near grass edges
	float edge_moss = mortar * smoothstep(-1.4, 0.25, d_all);
	stone_col = mix(stone_col, vec3(0.24, 0.44, 0.26), edge_moss * 0.62);
	// Crisp lighter kerb highlight along road borders
	stone_col = mix(stone_col, stone_col * 1.16 + vec3(0.04), curb_m * stone_m * 0.65);

	// 2) Crisp 2.2m Multi-Scale Emerald Meadow Turf + Earth Shoulder (fast visual stride cues!)
	vec3 g_hi = texture(tex_grass, xp * 0.46).rgb;
	vec3 g_lo = texture(tex_grass, xp * 0.17 + vec2(0.37, 0.61)).rgb;
	vec3 grass_col = mix(g_hi, g_lo, 0.36) * vec3(0.80, 0.94, 0.74);
	// Crisp 1.6m clover/tuft rhythm patches so grass visibly scrolls past feet at walking speed!
	float tuft = sin(xp.x * 2.35 + cos(xp.y * 2.15)) * cos(xp.y * 2.55 - sin(xp.x * 1.95));
	float blade = sin(xp.x * 6.4 + xp.y * 2.2 + TIME * 1.6) * 0.5 + 0.5;
	grass_col = mix(grass_col * 0.86, grass_col * 1.16 + vec3(0.03, 0.06, 0.01), smoothstep(-0.35, 0.55, tuft));
	grass_col += vec3(0.02, 0.035, 0.01) * smoothstep(0.62, 0.96, blade);
	// Trodden warm earth & gravel shoulder bordering stone roads
	vec3 dirt_col = mix(vec3(0.40, 0.34, 0.26), tx_c * vec3(0.68, 0.60, 0.50), 0.45);
	grass_col = mix(grass_col, dirt_col, dirt_m * 0.78);

	// 3) Combine Albedo, AO, Roughness & View-Space 3D Relief Normal!
	vec3 final_col = mix(grass_col, stone_col, stone_m);
	// Subtle carved Flag Capture Ring inlay at r = 4.8m
	float flag_inlay = smoothstep(0.18, 0.04, abs(length(xz) - 4.85));
	final_col = mix(final_col, vec3(0.92, 0.78, 0.36), flag_inlay * 0.55);

	float g_nx = cos(xp.x * 4.8 + xp.y * 1.7) * 0.16;
	float g_nz = sin(xp.y * 4.6 - xp.x * 1.9) * 0.16;
	float nx = mix(g_nx, sr.y * 0.55, stone_m);
	float nz = mix(g_nz, sr.z * 0.55, stone_m);
	vec3 world_n = normalize(vec3(-nx, 1.0, -nz));
	NORMAL = normalize((VIEW_MATRIX * vec4(world_n, 0.0)).xyz);

	ALBEDO = final_col;
	AO = mix(1.0, 0.58 + 0.42 * clamp(sh, 0.0, 1.0), stone_m);
	AO_LIGHT_AFFECT = 0.72;
	ROUGHNESS = mix(0.91, mix(0.95, 0.68, clamp(sh, 0.0, 1.0)), stone_m);
	SPECULAR = mix(0.10, 0.28 * clamp(sh, 0.0, 1.0), stone_m);
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = _pvp_arena_ground_shader
	var tc: Texture2D = _load_image_tex_safe("res://assets/textures/ground_cobble_plaza.jpg")
	var tg: Texture2D = _load_image_tex_safe("res://assets/textures/ground_velvet_grass.jpg")
	if tc != null:
		sm.set_shader_parameter("tex_cobble", tc)
	if tg != null:
		sm.set_shader_parameter("tex_grass", tg)
	sm.set_shader_parameter("tex_sdf", _get_pvp_arena_sdf_tex())
	return sm
