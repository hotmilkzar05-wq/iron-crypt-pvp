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

static var _tex_cache: Dictionary = {}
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
	// Camera-facing billboard anchored at feet (matches exact locked 2.5D Isometric angle!)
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
	MODELVIEW_MATRIX = VIEW_MATRIX * m;
}

void fragment() {
	vec2 uv_c = vec2(cell_uv.x + UV.x * cell_uv.z, cell_uv.y + UV.y * cell_uv.w);
	vec4 tex = texture(atlas_tex, uv_c);
	if (tex.a < 0.18) {
		discard;
	}
	vec3 rgb = tex.rgb;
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
	ALPHA = tex.a * alpha_mult;
}
"""
	if _shared_quad_mesh == null:
		_shared_quad_mesh = QuadMesh.new()
		_shared_quad_mesh.size = Vector2(2.65, 2.65)
		_shared_quad_mesh.center_offset = Vector3(0.0, 0.80, 0.0)
	if _shared_shadow_mesh == null:
		_shared_shadow_mesh = CylinderMesh.new()
		_shared_shadow_mesh.top_radius = 0.58
		_shared_shadow_mesh.bottom_radius = 0.58
		_shared_shadow_mesh.height = 0.02
		_shared_shadow_mesh.radial_segments = 12
	if _shared_shadow_mat == null:
		_shared_shadow_mat = StandardMaterial3D.new()
		_shared_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_shared_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_shared_shadow_mat.albedo_color = Color(0.02, 0.03, 0.06, 0.42)
	if _shared_glint_mesh == null:
		_shared_glint_mesh = QuadMesh.new()
		_shared_glint_mesh.size = Vector2(0.72, 0.72)
	if _shared_glint_mat == null:
		_shared_glint_mat = StandardMaterial3D.new()
		_shared_glint_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_shared_glint_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_shared_glint_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		_shared_glint_mat.albedo_color = Color(1.0, 0.92, 0.32, 0.92)


static func get_sheet_texture(key: String) -> Texture2D:
	if _tex_cache.has(key):
		return _tex_cache[key] as Texture2D
	var res_p: String = SPRITE_DIR + key + ".png"
	var tex: Texture2D = null
	if ResourceLoader.exists(res_p):
		tex = load(res_p) as Texture2D
	if tex == null:
		var abs_p: String = ProjectSettings.globalize_path(res_p)
		if FileAccess.file_exists(abs_p):
			var img := Image.new()
			if img.load(abs_p) == OK:
				img.generate_mipmaps()
				tex = ImageTexture.create_from_image(img)
	if tex != null:
		_tex_cache[key] = tex
	return tex


static func prewarm_all_sheets() -> void:
	_ensure_shared()
	# Prewarm ONLY the 5 Hero sheets at boot (~26 MB total -> ultra-safe for iPhone 8 2 GB RAM!);
	# Mech sheets lazy-load instantly on first [R] transform!
	for k in [
		"hero_cutlass", "hero_brass_hammer", "hero_harpoon", "hero_steam_rifle", "hero_tide_staff",
	]:
		get_sheet_texture(k)


static func create_fighter_node(parent: Node3D, ring_kind: String = "blue", is_local_self: bool = false) -> Dictionary:
	_ensure_shared()
	var root := Node3D.new()
	root.name = "Fighter25D"
	parent.add_child(root)

	# Ground Contact Shadow Disc
	var sh := MeshInstance3D.new()
	sh.mesh = _shared_shadow_mesh
	sh.material_override = _shared_shadow_mat
	sh.position.y = 0.03
	sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(sh)

	# Team Ground Ring (Blue / Red / Gold for Self!)
	var ring: MeshInstance3D = GvgHud.create_team_ring_3d(ring_kind)
	ring.scale = Vector3(0.95, 0.35, 0.95)
	ring.position.y = 0.05
	root.add_child(ring)

	# 2.5D Crisp Billboard Sprite Quad
	var sm := ShaderMaterial.new()
	sm.shader = _sprite_shader
	if is_local_self:
		sm.render_priority = 2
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

	# Update Team Ground Ring
	var want_rk: String = str(state.get("ring_kind", entry["ring_kind"]))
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

	# Heroic 1.35x Mech Scale + Crisp Squash-Pop on Attack/Hit!
	var base_sc: float = 1.36 if in_mech else 1.00
	var sq_x: float = base_sc * (1.0 + rec_k * 0.16 + (0.08 if atk_t > 0.12 else 0.0))
	var sq_y: float = base_sc * (1.0 - rec_k * 0.12)
	quad.scale = Vector3(sq_x, sq_y, base_sc)
	quad.position = Vector3(rec_dir.x * rec_k * 0.22 + stun_shake_x, bob_y, rec_dir.y * rec_k * 0.22)
	ring.scale = Vector3(1.22, 0.38, 1.22) if in_mech else Vector3(0.95, 0.35, 0.95)

	# Golden Charge Glint above head when charging Q/E
	var ch_st: int = int(state.get("charge_stage", 0))
	glint.visible = ch_st >= 1
	if glint.visible:
		var g_sc: float = (0.72 if ch_st == 1 else 1.12) * (0.9 + 0.18 * sin(time_acc * 16.0))
		glint.scale = Vector3(g_sc, g_sc, g_sc)
		glint.position.y = 2.45 if in_mech else 1.95

	# World position
	var sim_p: Vector2 = state.get("pos", Vector2(52.0, 52.0)) as Vector2
	root.position = Vector3(sim_p.x - 52.0, float(state.get("elev_y", 0.0)), sim_p.y - 52.0)
