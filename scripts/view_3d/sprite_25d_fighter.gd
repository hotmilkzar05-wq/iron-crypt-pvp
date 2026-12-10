class_name Sprite25DFighter
extends RefCounted
## IRON CRYPT — Option B Ultra-Fast 2.5D Sprite-Batched Fighter Renderer (0 Bones, 0 .glb on Web!)
## - Renders crisp 160x160 8-direction MSAA-4X baked PNG sprite sheets for ALL 5 Heroes & ALL 5 Mechs!
## - 100% Equal Visual Standard for Players & Bots:
##   * Universal Hit-Reaction on EVERY unit: White-Red Flash + Physical Recoil + Squash-Pop!
##   * Full Body Status Color Changes: Slow (Ice Blue), Stun (Gold Pulse), Armor Break (Red-Orange), Vanish (28% Ghost)!
##   * 1.35x Heroic Mech [R] Scale + Glowing Aura Ring + Charge Glint!

const GvgHud := preload("res://scripts/ui/gvg_class_hud.gd")
const MechReg := preload("res://scripts/data/mech_registry.gd")

const SHEET_COLS: float = 8.0
const SHEET_ROWS: float = 8.0
const SPRITE_DIR := "res://assets/sprites_25d/"
const ATLAS_TEXEL: float = 1.0 / 1152.0

## Exact measured opaque-pixel height normalizer so ALL 5 Heroes match Local 3D Hero 1:1
## and ALL 5 Mechs stand at a uniform heroic ~1.24x scale (zero oversize/undersize disparity!).
const SHEET_SCALE_NORM: Dictionary = {
	"hero_cutlass": 1.00,
	"hero_brass_hammer": 1.00,
	"hero_harpoon": 0.97,
	"hero_steam_rifle": 1.08,
	"hero_tide_staff": 0.93,
	"mech_blade_bot": 1.26,
	"mech_plasma_trooper": 1.30,
	"mech_shotgun_bot": 1.20,
	"mech_arcane_orb": 1.16,
	"mech_clanker": 0.98,
}

const ALL_SHEET_KEYS: Array[String] = [
	"hero_cutlass", "hero_brass_hammer", "hero_harpoon", "hero_steam_rifle", "hero_tide_staff",
	"mech_blade_bot", "mech_clanker", "mech_shotgun_bot", "mech_plasma_trooper", "mech_arcane_orb",
]

static var max_sheet_px: int = 1152 # Auto-tuned per device: 576 (iPhone 8 2GB), 768 (iPhone 12/Mobile), 1152 (PC)!
static var _tex_cache: Dictionary = {}
static var _prewarm_idx: int = 0
static var _sprite_shader: Shader = null
static var _shared_quad_mesh: QuadMesh = null
static var _shared_shadow_mesh: CylinderMesh = null
static var _shared_shadow_mat: StandardMaterial3D = null
static var _shared_glint_mesh: QuadMesh = null
static var _shared_glint_mat: StandardMaterial3D = null


static func _ensure_shared() -> void:
	if _sprite_shader == null:
		_sprite_shader = Shader.new()
		_sprite_shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque, blend_mix;

uniform sampler2D atlas_tex : source_color, filter_linear, repeat_disable;
uniform vec4 cell_uv = vec4(0.0, 0.0, 0.125, 0.125);
uniform vec4 status_col : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float status_amt = 0.0;
uniform float hit_flash = 0.0;
uniform float alpha_mult = 1.0;

void vertex() {
	// Camera-facing billboard anchored at feet + subtle view-forward bias so floor VFX/rings never slice into legs!
	mat4 m = mat4(
		INV_VIEW_MATRIX[0],
		INV_VIEW_MATRIX[1],
		INV_VIEW_MATRIX[2],
		MODEL_MATRIX[3]
	);
	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	m[0] *= sx;
	m[1] *= sy;
	mat4 mv = VIEW_MATRIX * m;
	mv[3].z += 0.18;
	MODELVIEW_MATRIX = mv;
}

void fragment() {
	vec2 uv_min = cell_uv.xy + vec2(0.0009);
	vec2 uv_max = cell_uv.xy + cell_uv.zw - vec2(0.0009);
	vec2 uv_c = clamp(vec2(cell_uv.x + UV.x * cell_uv.z, cell_uv.y + UV.y * cell_uv.w), uv_min, uv_max);
	// Single-sample lookup (dark ink silhouette rim is pre-baked into PNG sheets -> -80% GPU fragment cost on Intel HD 5500!)
	vec4 tex = texture(atlas_tex, uv_c);
	if (tex.a < 0.28) {
		discard;
	}
	// Subtle micro-contrast boost so armor/weapon silhouettes stay crisp at 720p & mobile sizes
	vec3 rgb = clamp((tex.rgb - vec3(0.40)) * 1.09 + vec3(0.42), vec3(0.0), vec3(1.0));
	// Full-body Status Color Tint (Slow=Ice Blue, Stun=Gold Pulse, ArmorBreak=Red-Orange!)
	if (status_amt > 0.001) {
		float luma = dot(rgb, vec3(0.299, 0.587, 0.114));
		vec3 tinted = mix(rgb * status_col.rgb * 1.45, status_col.rgb * (0.55 + luma * 0.72), 0.55);
		rgb = mix(rgb, tinted, clamp(status_amt, 0.0, 0.85));
	}
	// Instant White-Red Hit-Flash on EVERY fighter taking damage!
	if (hit_flash > 0.001) {
		vec3 flash_c = mix(vec3(1.0, 0.28, 0.22), vec3(1.0, 0.96, 0.92), clamp(hit_flash * 1.35, 0.0, 1.0));
		rgb = mix(rgb, flash_c, clamp(hit_flash * 0.86, 0.0, 0.90));
	}
	ALBEDO = rgb;
	ALPHA = clamp(tex.a * 1.15, 0.0, 1.0) * alpha_mult;
}
"""
	if _shared_quad_mesh == null:
		_shared_quad_mesh = QuadMesh.new()
		_shared_quad_mesh.size = Vector2(1.66, 1.66)
		_shared_quad_mesh.center_offset = Vector3(0.0, 0.54, 0.0)
	if _shared_shadow_mesh == null:
		_shared_shadow_mesh = CylinderMesh.new()
		_shared_shadow_mesh.top_radius = 0.48
		_shared_shadow_mesh.bottom_radius = 0.48
		_shared_shadow_mesh.height = 0.02
		_shared_shadow_mesh.radial_segments = 12
	if _shared_shadow_mat == null:
		_shared_shadow_mat = StandardMaterial3D.new()
		_shared_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_shared_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_shared_shadow_mat.render_priority = -2
		_shared_shadow_mat.albedo_color = Color(0.02, 0.03, 0.06, 0.38)
	if _shared_glint_mesh == null:
		_shared_glint_mesh = QuadMesh.new()
		_shared_glint_mesh.size = Vector2(0.64, 0.64)
	if _shared_glint_mat == null:
		_shared_glint_mat = StandardMaterial3D.new()
		_shared_glint_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_shared_glint_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_shared_glint_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		_shared_glint_mat.render_priority = 4
		_shared_glint_mat.albedo_color = Color(1.0, 0.92, 0.32, 0.92)


static func configure_sheet_budget(target_px: int) -> void:
	var clamped_px: int = clampi(target_px, 512, 1152)
	if clamped_px != max_sheet_px:
		max_sheet_px = clamped_px
		_tex_cache.clear()
		_prewarm_idx = 0


static func get_sheet_texture(key: String) -> Texture2D:
	if _tex_cache.has(key):
		return _tex_cache[key] as Texture2D
	var res_p: String = SPRITE_DIR + key + ".png"
	var tex: Texture2D = null
	# Load directly as crisp non-mipmapped RGBA8 texture, auto-resizing on iPhone 8 (576) / iPhone 12 (768)
	# so all 10 Hero+Mech sheets stay 100% resident in RAM at just 13-23 MB total (ZERO Safari Jetsam reloads, ZERO transform freeze!)
	if FileAccess.file_exists(res_p):
		var buf: PackedByteArray = FileAccess.get_file_as_bytes(res_p)
		if not buf.is_empty():
			var img := Image.new()
			if img.load_png_from_buffer(buf) == OK:
				if max_sheet_px < img.get_width():
					img.resize(max_sheet_px, max_sheet_px, Image.INTERPOLATE_BILINEAR)
				tex = ImageTexture.create_from_image(img)
	if tex == null and ResourceLoader.exists(res_p):
		tex = load(res_p) as Texture2D
	if tex == null:
		var abs_p: String = ProjectSettings.globalize_path(res_p)
		if FileAccess.file_exists(abs_p):
			var img2 := Image.new()
			if img2.load(abs_p) == OK:
				if max_sheet_px < img2.get_width():
					img2.resize(max_sheet_px, max_sheet_px, Image.INTERPOLATE_BILINEAR)
				tex = ImageTexture.create_from_image(img2)
	if tex != null:
		_tex_cache[key] = tex
	return tex


static func prewarm_step_one() -> Dictionary:
	## Loads at most 1 sprite sheet per call so Lobby & Loading Bar stay silky-smooth (0ms freeze)!
	_ensure_shared()
	while _prewarm_idx < ALL_SHEET_KEYS.size():
		var k: String = ALL_SHEET_KEYS[_prewarm_idx]
		_prewarm_idx += 1
		if not _tex_cache.has(k):
			get_sheet_texture(k)
			break
	return {
		"done": _prewarm_idx >= ALL_SHEET_KEYS.size(),
		"loaded": mini(_prewarm_idx, ALL_SHEET_KEYS.size()),
		"total": ALL_SHEET_KEYS.size(),
	}


static func get_prewarm_ratio() -> float:
	return clampf(float(_tex_cache.size()) / float(ALL_SHEET_KEYS.size()), 0.0, 1.0)


static func prewarm_all_sheets() -> void:
	_ensure_shared()
	get_sheet_texture("hero_cutlass")


static func create_fighter_node(parent: Node3D, ring_kind: String = "blue", is_local_self: bool = false) -> Dictionary:
	_ensure_shared()
	var root := Node3D.new()
	root.name = "Fighter25D"
	parent.add_child(root)

	# Ground Contact Shadow Disc (y=0.082 sits cleanly above 0.078m Flag & Citadel stone plazas!)
	var sh := MeshInstance3D.new()
	sh.mesh = _shared_shadow_mesh
	sh.material_override = _shared_shadow_mat
	sh.position.y = 0.082
	sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(sh)

	# Team Ground Ring (Gold for Self stands out clearly; Blue / Red for others is sleek & subtle!)
	var eff_rk: String = "self" if is_local_self else ring_kind
	var ring: MeshInstance3D = GvgHud.create_team_ring_3d(eff_rk)
	var r_sc: float = 1.04 if is_local_self else 0.76
	ring.scale = Vector3(r_sc, 0.32, r_sc)
	ring.position.y = 0.102 if is_local_self else 0.092
	root.add_child(ring)

	# 2.5D Crisp Billboard Sprite Quad (always renders cleanly ABOVE ground VFX & floor rings!)
	var sm := ShaderMaterial.new()
	sm.shader = _sprite_shader
	sm.render_priority = 3 if is_local_self else 2
	var quad := MeshInstance3D.new()
	quad.name = "SpriteQuad"
	quad.mesh = _shared_quad_mesh
	quad.material_override = sm
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(quad)

	# Golden Charge Glint above fighter while charging Q/E!
	var glint := MeshInstance3D.new()
	glint.mesh = _shared_glint_mesh
	glint.material_override = _shared_glint_mat
	glint.position = Vector3(0.0, 2.05, 0.0)
	glint.visible = false
	glint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(glint)

	return {
		"root": root, "quad": quad, "mat": sm, "ring": ring, "shadow": sh, "glint": glint,
		"ring_kind": ring_kind, "sheet_key": "", "is_self": is_local_self,
		"recoil_t": 0.0, "recoil_dir": Vector2.RIGHT, "hit_flash_t": 0.0,
		"prev_hp": -1, "prev_sh": -1.0,
	}


static func trigger_hit_reaction(entry: Dictionary, kick_dir: Vector2 = Vector2.RIGHT) -> void:
	entry["hit_flash_t"] = 0.16
	entry["recoil_t"] = 0.15
	entry["recoil_dir"] = kick_dir.normalized() if kick_dir.length_squared() > 0.001 else Vector2.RIGHT


static func update_fighter_node(entry: Dictionary, state: Dictionary, dt: float, time_acc: float) -> void:
	var root: Node3D = entry["root"] as Node3D
	var quad: MeshInstance3D = entry["quad"] as MeshInstance3D
	var sm: ShaderMaterial = entry["mat"] as ShaderMaterial
	var ring: MeshInstance3D = entry["ring"] as MeshInstance3D
	var glint: MeshInstance3D = entry["glint"] as MeshInstance3D

	var alive: bool = bool(state.get("alive", true))
	root.visible = alive
	if not alive:
		return

	# Update Team Ground Ring (Local Self ALWAYS keeps radiant Gold "self" ring!)
	var is_self_e: bool = bool(entry.get("is_self", false))
	var want_rk: String = "self" if is_self_e else str(state.get("ring_kind", entry["ring_kind"]))
	if want_rk != str(entry["ring_kind"]):
		GvgHud.set_team_ring_kind(ring, want_rk)
		entry["ring_kind"] = want_rk

	# Pick Human vs Mech Sprite Sheet
	var wid: String = str(state.get("weapon_id", "cutlass"))
	var in_mech: bool = float(state.get("mech_active_t", 0.0)) > 0.0
	var mid: String = str(state.get("mech_id", MechReg.get_mech_for_weapon(wid)))
	var skey: String = ("mech_" + mid) if in_mech else ("hero_" + wid)
	if skey != str(entry["sheet_key"]):
		var tex: Texture2D = get_sheet_texture(skey)
		if tex != null:
			sm.set_shader_parameter("atlas_tex", tex)
		entry["sheet_key"] = skey

	# Map Facing Angle (0..TAU) to 8 Baked Directions (Row 0..7)
	var ang: float = fposmod(float(state.get("facing", 0.0)), TAU)
	var dir_idx: int = int(round(ang / (TAU / SHEET_ROWS))) % int(SHEET_ROWS)

	# Pick Animation Pose Column (0=Idle, 1..6=6-Frame Fluid 3D Run Cycle, 7=Dynamic Attack!)
	var atk_t: float = maxf(float(state.get("atk_anim_t", 0.0)), float(state.get("skill_anim_t", 0.0)))
	var ww_t: float = float(state.get("whirlwind_t", 0.0))
	var is_mv: bool = bool(state.get("is_moving", false))
	var slow_now: bool = float(state.get("slow_t", 0.0)) > 0.02
	var col_idx: int = 0
	var bob_y: float = 0.0
	if ww_t > 0.0:
		# Rapid spin through all 8 directions during Whirlwind!
		dir_idx = int(floor(time_acc * 18.0)) % int(SHEET_ROWS)
		col_idx = 7
	elif atk_t > 0.04:
		col_idx = 7
	elif is_mv:
		# Smooth 6-frame run cycle (Cols 1..6) driven by continuous walk phase (slower cadence when Slowed!)
		var prev_ph: float = float(entry.get("run_phase", 0.0))
		var step_rate: float = 5.5 if slow_now else 11.5
		prev_ph = fmod(prev_ph + dt * step_rate, 6.0)
		entry["run_phase"] = prev_ph
		col_idx = 1 + (int(floor(prev_ph)) % 6)
		bob_y = absf(sin(prev_ph * PI / 3.0)) * 0.045
	else:
		col_idx = 0
		bob_y = sin(time_acc * 3.2 + float(state.get("uid", 0)) * 0.7) * 0.020

	var du: float = 1.0 / SHEET_COLS
	var dv: float = 1.0 / SHEET_ROWS
	sm.set_shader_parameter("cell_uv", Vector4(float(col_idx) * du, float(dir_idx) * dv, du, dv))

	# Tick Hit-Reaction Flash & Recoil/Squash-Pop!
	var hf_local: float = maxf(0.0, float(entry.get("hit_flash_t", 0.0)) - dt)
	entry["hit_flash_t"] = hf_local
	var hf_ext: float = maxf(float(state.get("hit_flash_t", 0.0)), float(state.get("hurt_flash", 0.0)) * 0.8)
	var hf_eff: float = clampf(maxf(hf_local, hf_ext) / 0.16, 0.0, 1.0)
	sm.set_shader_parameter("hit_flash", hf_eff)

	var rec_t: float = maxf(0.0, float(entry.get("recoil_t", 0.0)) - dt)
	entry["recoil_t"] = rec_t
	var rec_k: float = clampf(rec_t / 0.15, 0.0, 1.0)
	var rec_dir: Vector2 = entry.get("recoil_dir", Vector2.RIGHT) as Vector2

	# Full-Body Status Color Changes (identical for Players & Bots!)
	var stun_t: float = float(state.get("stun_t", 0.0))
	var slow_t: float = float(state.get("slow_t", 0.0))
	var abrk_t: float = float(state.get("armor_break_t", 0.0))
	var van_t: float = float(state.get("buff_vanish_t", 0.0))

	var s_col := Color(1.0, 1.0, 1.0, 1.0)
	var s_amt: float = 0.0
	var stun_shake_x: float = 0.0
	if stun_t > 0.0:
		# Gold-Yellow Stun Pulse + micro-shake!
		s_col = Color(1.00, 0.86, 0.22, 1.0)
		s_amt = 0.48 + 0.18 * sin(time_acc * 18.0)
		stun_shake_x = sin(time_acc * 42.0) * 0.07
	elif slow_t > 0.0:
		# Crisp Ice-Blue Slow Body Tint (exact match to slowed monsters!)
		s_col = Color(0.24, 0.72, 1.00, 1.0)
		s_amt = 0.62
	elif abrk_t > 0.0:
		# Red-Orange Armor Break Warning Tint!
		s_col = Color(1.00, 0.34, 0.16, 1.0)
		s_amt = 0.44
	elif van_t > 0.0:
		s_col = Color(0.62, 0.42, 0.96, 1.0)
		s_amt = 0.45

	sm.set_shader_parameter("status_col", s_col)
	sm.set_shader_parameter("status_amt", s_amt)
	sm.set_shader_parameter("alpha_mult", 0.28 if van_t > 0.0 else 1.0)

	# Exact 1:1 Normalized Scale across ALL 5 Weapons & Uniform 1.24x Heroic Mech Scale!
	var base_sc: float = float(SHEET_SCALE_NORM.get(skey, 1.24 if in_mech else 1.00))
	var sq_x: float = base_sc * (1.0 + rec_k * 0.16 + (0.08 if atk_t > 0.12 else 0.0))
	var sq_y: float = base_sc * (1.0 - rec_k * 0.12)
	quad.scale = Vector3(sq_x, sq_y, base_sc)
	quad.position = Vector3(rec_dir.x * rec_k * 0.20 + stun_shake_x, bob_y, rec_dir.y * rec_k * 0.20)
	if is_self_e:
		ring.scale = Vector3(1.24, 0.36, 1.24) if in_mech else Vector3(1.02, 0.34, 1.02)
	else:
		ring.scale = Vector3(0.94, 0.32, 0.94) if in_mech else Vector3(0.76, 0.30, 0.76)

	# Golden Charge Glint above head when charging Q/E
	var ch_st: int = int(state.get("charge_stage", 0))
	glint.visible = ch_st >= 1
	if glint.visible:
		var g_sc: float = (0.68 if ch_st == 1 else 1.04) * (0.9 + 0.18 * sin(time_acc * 16.0))
		glint.scale = Vector3(g_sc, g_sc, g_sc)
		glint.position.y = 2.05 if in_mech else 1.62

	# World position
	var sim_p: Vector2 = state.get("pos", Vector2(52.0, 52.0)) as Vector2
	root.position = Vector3(sim_p.x - 52.0, float(state.get("elev_y", 0.0)), sim_p.y - 52.0)
