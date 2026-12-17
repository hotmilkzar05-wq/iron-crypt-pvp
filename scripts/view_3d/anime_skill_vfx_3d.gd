class_name AnimeSkillVfx3D
extends Node3D
## IRON CRYPT — Minimalist Luminous Translucent Japanese Anime 3D Shader VFX Engine!
## - 100% matched 1:1 to approved minimal concept sheets (`preview_minimal_anime_vfx_melee` & `ranged_mage`):
##   * Airy `blend_add` luminous ribbons, slender clean magic circles, silky Fresnel domes, soft glowing halos
##   * ZERO heavy black comic outlines, ZERO cluttered cubes/smoke/spikes — hero stays 100% crystal-clear!
## - Covers ALL 5 Weapons & 5 Rune-Mechs, auto-capped (`MAX_ACTIVE_VFX = 28`) for 60 FPS in 100v100 GvG!

const Overlay := preload("res://scripts/view_3d/gothic_combat_overlay.gd")
const Landmarks := preload("res://scripts/view_3d/gothic_hub_landmarks.gd")
const RigLoader := preload("res://scripts/systems/gothic_rig_loader.gd")
const GvgArena := preload("res://scripts/view_3d/gvg_arena_builder.gd")
const MAX_ACTIVE_VFX: int = 44

var _last_hero_elev_y: float = 0.0
var flat_arena_mode: bool = false
var surface_y_sampler: Callable = Callable() # Optional custom open-world elevation sampler: (wx, wz) -> float
var _evicted_vids: Dictionary = {} # vid -> true (prevents evicted bot VFX from respawning & re-bursting sparks!)
var _scythe_pool_human: Array[Node3D] = []
var _scythe_pool_mech: Array[Node3D] = []
static var _vfx_std_mat_cache: Dictionary = {} # key -> StandardMaterial3D (eliminates Metal material churn in grenade_lob & chain_pull!)

func _acquire_thrown_scythe(is_m: bool) -> Node3D:
	var pool: Array[Node3D] = _scythe_pool_mech if is_m else _scythe_pool_human
	while not pool.is_empty():
		var nd: Node3D = pool.pop_back()
		if nd != null and is_instance_valid(nd):
			if nd.get_parent() != null:
				nd.get_parent().remove_child(nd)
			nd.visible = true
			nd.position = Vector3.ZERO
			nd.rotation = Vector3.ZERO
			var sp_r: Node3D = nd.get_node_or_null("SpinPivot") as Node3D
			if sp_r != null:
				sp_r.rotation = Vector3.ZERO
			return nd
	return RigLoader.build_thrown_scythe_model(is_m)

func _release_thrown_scythe(nd: Node3D, is_m: bool) -> void:
	if nd == null or not is_instance_valid(nd):
		return
	var pool: Array[Node3D] = _scythe_pool_mech if is_m else _scythe_pool_human
	if pool.size() >= 6:
		nd.queue_free()
		return
	if nd.get_parent() != null:
		nd.get_parent().remove_child(nd)
	nd.visible = false
	pool.append(nd)

func _exit_tree() -> void:
	for nd in _scythe_pool_human:
		if nd != null and is_instance_valid(nd):
			nd.queue_free()
	for nd in _scythe_pool_mech:
		if nd != null and is_instance_valid(nd):
			nd.queue_free()
	_scythe_pool_human.clear()
	_scythe_pool_mech.clear()

static func _get_cached_unshaded_mat(col: Color, alpha_blend: bool = true) -> StandardMaterial3D:
	var k: String = "u|%d|%d" % [col.to_rgba32(), 1 if alpha_blend else 0]
	if _vfx_std_mat_cache.has(k):
		return _vfx_std_mat_cache[k] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col
	if alpha_blend:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.set_meta("_shared_vfx_mat", true)
	if _vfx_std_mat_cache.size() < 128:
		_vfx_std_mat_cache[k] = m
	return m

static func _get_cached_lit_emissive_mat(alb: Color, emi: Color, emi_e: float, met: float, rgh: float) -> StandardMaterial3D:
	var k: String = "l|%d|%d|%.2f|%.2f|%.2f" % [alb.to_rgba32(), emi.to_rgba32(), emi_e, met, rgh]
	if _vfx_std_mat_cache.has(k):
		return _vfx_std_mat_cache[k] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_color = alb
	m.metallic = met
	m.roughness = rgh
	m.emission_enabled = true
	m.emission = emi
	m.emission_energy_multiplier = emi_e
	m.set_meta("_shared_vfx_mat", true)
	if _vfx_std_mat_cache.size() < 128:
		_vfx_std_mat_cache[k] = m
	return m

func _dispose_vfx_entry(ent: Dictionary) -> void:
	if str(ent.get("kind", "")) == "chain_pull":
		var sc_old: Node3D = ent.get("scythe_3d") as Node3D
		if sc_old != null and is_instance_valid(sc_old):
			_release_thrown_scythe(sc_old, bool(ent.get("is_mech", false)))
	var nd: Node3D = ent.get("root") as Node3D
	if nd != null and is_instance_valid(nd):
		nd.queue_free()

func _surf_y(sim_pos: Vector2, ref_y: float = -999.0) -> float:
	if surface_y_sampler.is_valid():
		return float(surface_y_sampler.call(sim_pos.x, sim_pos.y)) + 0.08
	if flat_arena_mode:
		return GvgArena.sample_arena_y(sim_pos) + 0.09 # Conforms to 3D Meadow Valley (raised +0.28m Shrine Plaza, +0.42m Arched Bridges, -0.46m Crystal Stream!)
	var ry: float = _last_hero_elev_y if ref_y < -500.0 else ref_y
	return Landmarks.sample_surface_y_sim(sim_pos, ry)

static var _sh_min_ribbon: Shader = null
static var _sh_min_dome: Shader = null
static var _sh_min_orb_blast: Shader = null
static var _sh_min_ring: Shader = null
static var _sh_min_flame: Shader = null
static var _sh_min_vortex: Shader = null
static var _sh_min_beam: Shader = null
static var _sh_telegraph: Shader = null
static var _sh_ground_scar: Shader = null
static var _sh_muzzle_flash: Shader = null
static var _sh_gpu_spark: Shader = null
static var _sh_rockman_orb: Shader = null
static var _sh_impact_rays: Shader = null
static var _sh_smoke_cloud: Shader = null
static var _tex_slash_brush: Texture2D = null
static var _tex_noise_voronoi: Texture2D = null
static var _tex_ground_crack: Texture2D = null
static var _tex_lightning_branch: Texture2D = null
static var _tex_muzzle_rail: Texture2D = null
static var _tex_spark_soft: Texture2D = null
static var _tex_vfx_loaded: bool = false
static var _mat_pebble: StandardMaterial3D = null
static var _mesh_pebble: SphereMesh = null
static var _mesh_funnel: ArrayMesh = null
static var _mesh_unit_plane: PlaneMesh = null
static var _mesh_unit_quad: QuadMesh = null
static var _mesh_unit_sphere: SphereMesh = null
static var _arc_ribbon_cache: Dictionary = {}
static var _prim_mesh_cache: Dictionary = {}
static var force_lite_vfx: bool = false
static var mobile_cool_vfx: bool = false


static func _cached_sphere(r: float, h: float, segs: int = 12, rings: int = 6) -> SphereMesh:
	var es: int = mini(segs, 10) if is_lite_vfx() else segs
	var er: int = mini(rings, 6) if is_lite_vfx() else rings
	var k: String = "sp|%.2f|%.2f|%d|%d" % [snappedf(r, 0.05), snappedf(h, 0.05), es, er]
	if _prim_mesh_cache.has(k):
		return _prim_mesh_cache[k] as SphereMesh
	var m := SphereMesh.new()
	m.radius = r; m.height = h; m.radial_segments = es; m.rings = er
	_prim_mesh_cache[k] = m
	return m


static func _cached_box(sz: Vector3) -> BoxMesh:
	var k: String = "bx|%.2f|%.2f|%.2f" % [snappedf(sz.x, 0.02), snappedf(sz.y, 0.02), snappedf(sz.z, 0.02)]
	if _prim_mesh_cache.has(k):
		return _prim_mesh_cache[k] as BoxMesh
	var m := BoxMesh.new()
	m.size = sz
	_prim_mesh_cache[k] = m
	return m


static func _cached_cyl(rt: float, rb: float, h: float, segs: int = 8) -> CylinderMesh:
	var es: int = mini(segs, 8) if is_lite_vfx() else segs
	var k: String = "cy|%.2f|%.2f|%.2f|%d" % [snappedf(rt, 0.05), snappedf(rb, 0.05), snappedf(h, 0.05), es]
	if _prim_mesh_cache.has(k):
		return _prim_mesh_cache[k] as CylinderMesh
	var m := CylinderMesh.new()
	m.top_radius = rt; m.bottom_radius = rb; m.height = h; m.radial_segments = es
	_prim_mesh_cache[k] = m
	return m


static func _cached_torus(ri: float, ro: float, rings: int = 20, rsegs: int = 6) -> TorusMesh:
	var er: int = mini(rings, 16) if is_lite_vfx() else rings
	var es: int = mini(rsegs, 6) if is_lite_vfx() else rsegs
	var k: String = "to|%.2f|%.2f|%d|%d" % [snappedf(ri, 0.05), snappedf(ro, 0.05), er, es]
	if _prim_mesh_cache.has(k):
		return _prim_mesh_cache[k] as TorusMesh
	var m := TorusMesh.new()
	m.inner_radius = ri; m.outer_radius = ro; m.rings = er; m.ring_segments = es
	_prim_mesh_cache[k] = m
	return m


static func is_lite_vfx() -> bool:
	return force_lite_vfx or OS.has_feature("web") or OS.has_feature("ios") or OS.has_feature("android") or OS.has_feature("mobile")

# Active 3D VFX instances keyed by sim `vid`: vid -> Dictionary
var _active: Dictionary = {}
# Active outbound 3D Thrown Scythes tied to Soul Chain (`pkind == "hook"`): key -> Dictionary
var _hook_scythes: Dictionary = {}
# Active 3D Priest/Healer Emerald Floor Sanctuary Zones (`sim.heal_zones`): key -> Dictionary
var _heal_zones_3d: Dictionary = {}
# Active 3D Depth-Tested Albion Fill-Up Ground Telegraphs (`sim.telegraphs`): pooled reusable slots (ZERO combat allocations!)
var _telegraphs_3d: Dictionary = {}
var _telegraph_pool: Array[Dictionary] = []
# Active 3D Unit Debuff Status Indicators (Stun Stars, Slow Frost Crystals, Cracked Armor Shield, Poison Bubbles, Taunt `!`): uid -> Dictionary
var _unit_debuffs_3d: Dictionary = {}
var _debuff_rig_pool: Array[Dictionary] = []
var _bullet_rain_pool: Array[Dictionary] = []
var _prewarm_root: Node3D = null
var _prewarm_queue: Array = []
var _prewarm_cam: Camera3D = null
var _prewarm_tick: int = 0
# GPU Single-Draw-Call MultiMesh Sparks / Embers / Debris (256 instances = 1 Draw Call for entire 200v200 battlefield!)
const MAX_GPU_SPARKS: int = 256
var _spark_mm_node: MultiMeshInstance3D = null
var _spark_mm: MultiMesh = null
var _spark_pool: Array[Dictionary] = []
var _spark_cursor: int = 0
var _active_spark_count: int = 0
var _last_step_t: float = 0.0
var _crowd_lod_tier: int = 0 # 0 = full 10/10, 1 = >16 fighters, 2 = >40 fighters (200v200 ZvZ mode)
# Zero-Allocation 24-Slot Ground Scar Pool (Molten Cracks, Scorched Burns, Crimson Slash Marks & Sniper Rail Streaks!)
const MAX_GROUND_SCARS: int = 24
var _ground_scars: Array[Dictionary] = []
var _scar_cursor: int = 0


func prewarm_web_shaders(cam_ref: Camera3D) -> void:
	## Prewarms ALL 14 VFX shaders + GPU Sparks/Scars + 2 Debuff Rigs so 1st hit & Mech [R] have ZERO shader hitch!
	_ensure_shared_assets()
	_ensure_gpu_sparks_and_scars()
	_ensure_telegraph_shader()
	while _debuff_rig_pool.size() < 2:
		var dr: Dictionary = _build_unit_debuff_rig()
		(dr["root"] as Node3D).visible = false
		_debuff_rig_pool.append(dr)
	if cam_ref == null:
		return
	_prewarm_cam = cam_ref
	_prewarm_queue = [
		_sh_min_ribbon, _sh_min_dome, _sh_min_orb_blast, _sh_min_ring,
		_sh_min_flame, _sh_min_vortex, _sh_min_beam, _sh_telegraph,
		_sh_impact_rays, _sh_muzzle_flash, _sh_ground_scar, _sh_gpu_spark, _sh_smoke_cloud, _sh_rockman_orb,
	]
	_prewarm_tick = 0


func _process(_dt: float) -> void:
	if _prewarm_root != null:
		_prewarm_tick -= 1
		if _prewarm_tick <= 0:
			_prewarm_root.queue_free()
			_prewarm_root = null
	if _prewarm_root == null and not _prewarm_queue.is_empty() and _prewarm_cam != null and is_instance_valid(_prewarm_cam):
		var sh: Shader = _prewarm_queue.pop_front() as Shader
		if sh != null:
			_prewarm_root = Node3D.new()
			_prewarm_root.name = "WebShaderPrewarm1"
			var qm := QuadMesh.new()
			qm.size = Vector2(0.02, 0.02)
			var sm := ShaderMaterial.new()
			sm.shader = sh
			var pw_pos: Vector3 = to_local(_prewarm_cam.global_position - _prewarm_cam.global_transform.basis.z * 3.0)
			if sh == _sh_gpu_spark:
				# Prewarm _sh_gpu_spark via real MultiMeshInstance3D so GLES3 compiles the USE_INSTANCING variant at boot!
				var mmi := MultiMeshInstance3D.new()
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.use_colors = true
				mm.use_custom_data = true
				mm.mesh = qm
				mm.instance_count = 1
				mm.set_instance_transform(0, Transform3D.IDENTITY)
				mm.set_instance_color(0, Color(1.0, 0.9, 0.5, 0.02))
				mm.set_instance_custom_data(0, Color(0.5, 0.0, 0.0, 0.0))
				mmi.multimesh = mm
				mmi.material_override = sm
				mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mmi.position = pw_pos
				_prewarm_root.add_child(mmi)
			else:
				var mi := MeshInstance3D.new()
				mi.mesh = qm
				mi.material_override = sm
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.position = pw_pos
				_prewarm_root.add_child(mi)
			add_child(_prewarm_root)
			_prewarm_tick = 2


static func _load_vfx_tex(res_path: String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		var res := ResourceLoader.load(res_path)
		if res is Texture2D:
			return res as Texture2D
	if FileAccess.file_exists(res_path):
		var buf: PackedByteArray = FileAccess.get_file_as_bytes(res_path)
		if not buf.is_empty():
			var im_b := Image.new()
			if im_b.load_png_from_buffer(buf) == OK:
				return ImageTexture.create_from_image(im_b)
	var abs_p: String = ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_p):
		var img := Image.load_from_file(abs_p)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null


static func _ensure_shared_assets() -> void:
	if not _tex_vfx_loaded:
		_tex_vfx_loaded = true
		_tex_slash_brush = _load_vfx_tex("res://assets/textures/vfx/vfx_slash_brush.png")
		_tex_noise_voronoi = _load_vfx_tex("res://assets/textures/vfx/vfx_noise_voronoi.png")
		_tex_ground_crack = _load_vfx_tex("res://assets/textures/vfx/vfx_ground_crack.png")
		_tex_lightning_branch = _load_vfx_tex("res://assets/textures/vfx/vfx_lightning_branch.png")
		_tex_muzzle_rail = _load_vfx_tex("res://assets/textures/vfx/vfx_muzzle_rail.png")
		_tex_spark_soft = _load_vfx_tex("res://assets/textures/vfx/vfx_spark_soft.png")

	if _sh_min_ribbon == null:
		_sh_min_ribbon = Shader.new()
		_sh_min_ribbon.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

uniform sampler2D tex_brush : source_color, hint_default_white;
uniform vec4 col_glow : source_color = vec4(1.00, 0.24, 0.34, 1.0);
uniform vec4 col_core : source_color = vec4(1.00, 0.94, 0.72, 1.0);
uniform float prog = 0.0;
uniform float intensity = 0.94;

void fragment() {
	// 10/10 Demon-Slayer Dark-Core + Neon-Rim Painterly Brushstroke Slash!
	float u = UV.x;
	float v = UV.y;
	float lead = smoothstep(0.0, 0.18, prog * 2.3 + 0.48 - u * 0.68);
	float tail_fade = smoothstep(prog * 0.90 - 0.18, prog * 0.90 + 0.20, u);
	float taper = sin(clamp(u, 0.0, 1.0) * 3.14159);
	float half_w = 0.48 * pow(max(0.001, taper), 0.56);
	float d = abs(v - 0.54);
	float body = smoothstep(half_w, half_w * 0.14, d);
	vec4 br = texture(tex_brush, vec2(clamp(u * 1.15 - prog * 0.25, 0.0, 1.0), v));
	float bristles = mix(0.62, 1.0, br.b);
	float edge_hi = smoothstep(0.62, 0.94, v) * smoothstep(half_w * 0.92, half_w * 0.10, d) + br.r * 0.45 * body;
	// Bold ink-black inner core contrast (keeps slashes razor-sharp on bright cobblestones — ZERO white washout!)
	float dark_core = smoothstep(0.68, 0.22, v) * smoothstep(half_w * 0.85, half_w * 0.12, d) * (0.58 + br.g * 0.42);
	float ink_rim = smoothstep(half_w * 0.46, half_w * 0.94, d) * smoothstep(half_w, half_w * 0.74, d);
	float a = body * lead * tail_fade * bristles * clamp((1.0 - prog) * 2.6, 0.0, 1.0) * intensity;
	if (a <= 0.006) discard;
	vec3 ink_col = mix(vec3(0.04, 0.015, 0.03), col_glow.rgb * 0.16, 0.45);
	vec3 rgb = mix(col_glow.rgb, col_core.rgb, clamp(edge_hi * 0.84, 0.0, 1.0));
	rgb = mix(rgb, ink_col, clamp(dark_core * 0.72 + ink_rim * 0.68, 0.0, 0.84));
	ALBEDO = rgb;
	ALPHA = clamp(a * (1.06 + ink_rim * 0.25), 0.0, 0.98);
}
"""

	if _sh_min_dome == null:
		_sh_min_dome = Shader.new()
		_sh_min_dome.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

uniform vec4 col_glow : source_color = vec4(1.00, 0.86, 0.46, 1.0);
uniform vec4 col_core : source_color = vec4(1.00, 0.99, 0.90, 1.0);
uniform float prog = 0.0;
uniform float intensity = 0.72;

void fragment() {
	// Airy translucent luminous Fresnel glass dome — character inside stays 100% crystal clear!
	float ndv = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float fres = 1.0 - ndv;
	float rim = pow(clamp(fres, 0.0, 1.0), 2.15);
	float crisp_edge = smoothstep(0.68, 0.96, fres);
	// Soft ground-rim shimmer
	float shimmer = 0.90 + 0.10 * sin(UV.x * 16.0 + UV.y * 12.0 - prog * 8.0);
	float fade = clamp((1.0 - prog) * 2.4, 0.0, 1.0);
	float a = (0.055 + rim * 0.56 + crisp_edge * 0.34) * shimmer * fade * intensity;
	if (a <= 0.005) {
		discard;
	}
	vec3 rgb = mix(col_glow.rgb, col_core.rgb, clamp(crisp_edge * 0.62, 0.0, 1.0));
	ALBEDO = rgb;
	ALPHA = a * 0.82;
}
"""

	if _sh_min_orb_blast == null:
		_sh_min_orb_blast = Shader.new()
		_sh_min_orb_blast.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, unshaded;

uniform vec4 col_glow : source_color = vec4(1.00, 0.68, 0.34, 1.0);
uniform vec4 col_core : source_color = vec4(1.00, 0.96, 0.86, 1.0);
uniform float prog = 0.0;
uniform float intensity = 1.0;

void fragment() {
	// Sheet 2 Top-Right: Smooth airy luminous energy orb with warm bright core & silky translucent Fresnel rim!
	float ndv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float core_hot = pow(ndv, 3.2);
	float rim_glow = pow(1.0 - ndv, 2.2) * 0.72;
	float soft_body = 0.24;
	float fade = clamp((1.0 - prog) * 2.5, 0.0, 1.0);
	float a = clamp(soft_body + core_hot * 0.65 + rim_glow, 0.0, 1.0) * fade * 0.86 * intensity;
	if (a <= 0.005) {
		discard;
	}
	vec3 rgb = mix(col_glow.rgb, col_core.rgb, clamp(core_hot * 0.75 + rim_glow * 0.35, 0.0, 1.0));
	ALBEDO = rgb;
	ALPHA = a * 0.82;
}
"""

	if _sh_min_ring == null:
		_sh_min_ring = Shader.new()
		_sh_min_ring.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

uniform vec4 col_main : source_color = vec4(0.40, 0.94, 1.00, 1.0);
uniform vec4 col_acc  : source_color = vec4(0.66, 0.44, 1.00, 1.0);
uniform float prog = 0.0;
uniform float pattern_type = 0.0; // 0=Single Clean Ring, 1=Hammer Double Ring + Hairline Cracks, 2=Slender 6-Pt Hexagram, 3=Faint Wind Sheen, 4=Minimal Double Concentric Magic Circle
uniform float intensity = 1.0;

float sd_tri(vec2 p, float r) {
	const float k = 1.7320508;
	p.x = abs(p.x) - r;
	p.y = p.y + r / k;
	if (p.x + k * p.y > 0.0) {
		p = vec2(p.x - k * p.y, -k * p.x - p.y) / 2.0;
	}
	p.x -= clamp(p.x, -2.0 * r, 0.0);
	return -length(p) * sign(p.y);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a_ang = atan(p.y, p.x);
	if (r > 0.99) {
		discard;
	}
	float glow = 0.0;
	float core = 0.0;
	vec3 rgb = col_main.rgb;

	if (pattern_type < 0.5) {
		// 0: Razor-Clean Slender Glowing Ring (Sonic Mach Ring / Rifle E Shockwave Ring)
		float d = abs(r - 0.80);
		glow = smoothstep(0.11, 0.0, d) * 0.72;
		core = smoothstep(0.032, 0.0, d);
		rgb = mix(col_main.rgb, vec3(1.0), core * 0.82);
	} else if (pattern_type < 1.5) {
		// 1: Hammer Quake — Clean Double Concentric Golden Rings + Delicate Hairline Cracks
		float d_out = abs(r - 0.86);
		float d_in  = abs(r - 0.44);
		float d_r = min(d_out, d_in);
		float c_ang = abs(sin(a_ang * 3.0 + sin(r * 12.0) * 0.25));
		float crack = (r > 0.14 && r < 0.62) ? smoothstep(0.045, 0.0, c_ang) * 0.42 : 0.0;
		glow = max(smoothstep(0.085, 0.0, d_r) * 0.62, crack);
		core = smoothstep(0.024, 0.0, d_r);
		rgb = mix(col_main.rgb, vec3(1.0, 0.98, 0.90), core * 0.85);
	} else if (pattern_type < 2.5) {
		// 2: Sheet 1 Bottom-Right — Slender Glowing 6-Point Hexagram Magic Circle (Tomb Seal)
		float rot = prog * 0.95;
		float ca = cos(rot); float sa = sin(rot);
		vec2 pr = vec2(p.x * ca - p.y * sa, p.x * sa + p.y * ca);
		float d_out = abs(r - 0.88);
		float d_mid = abs(r - 0.74);
		float t1 = abs(sd_tri(pr, 0.43));
		float t2 = abs(sd_tri(vec2(pr.x, -pr.y), 0.43));
		float d_hex = min(t1, t2);
		float d_all = min(min(d_out, d_mid), d_hex);
		glow = smoothstep(0.075, 0.0, d_all) * 0.65 + ((r < 0.88) ? 0.07 : 0.0);
		core = smoothstep(0.022, 0.0, d_all);
		rgb = mix(col_acc.rgb, col_main.rgb, smoothstep(0.06, 0.0, d_hex));
		rgb = mix(rgb, vec3(1.0), core * 0.78);
	} else if (pattern_type < 3.5) {
		// 3: Sheet 1 Top-Left — Faint Airy Circular Wind Sheen on Floor (Cutlass Whirlwind)
		float sw = sin(a_ang * 2.0 - r * 10.0 + prog * 12.0) * 0.5 + 0.5;
		float ring_m = smoothstep(0.32, 0.64, r) * smoothstep(0.96, 0.70, r);
		glow = ring_m * pow(sw, 2.2) * 0.34;
		core = ring_m * pow(sw, 6.0) * 0.28;
		rgb = mix(col_main.rgb, vec3(1.0, 0.96, 0.86), core);
	} else if (pattern_type < 4.5) {
		// 4: Sheet 2 Bottom — Minimal Sleek Double Concentric Magic Circle (Vortex Floor / Sky Circle / Lightning Ground Ripple)
		float d_out = abs(r - 0.86);
		float d_in  = abs(r - 0.66);
		// Small tasteful tick break on inner ring for authentic anime magic-circle silhouette
		float seg_m = smoothstep(-0.15, 0.25, cos(a_ang * 4.0 + prog * 2.2));
		float g_out = smoothstep(0.080, 0.0, d_out) * 0.68;
		float g_in  = smoothstep(0.060, 0.0, d_in) * (0.40 + 0.25 * seg_m);
		float c_out = smoothstep(0.024, 0.0, d_out);
		float c_in  = smoothstep(0.018, 0.0, d_in) * (0.55 + 0.45 * seg_m);
		glow = max(g_out, g_in) + ((r < 0.86) ? 0.045 : 0.0);
		core = max(c_out, c_in);
		rgb = mix(col_acc.rgb, col_main.rgb, clamp(g_in + core * 0.5, 0.0, 1.0));
		rgb = mix(rgb, vec3(1.0), core * 0.78);
	} else if (pattern_type < 5.5) {
		// 5: Paladin 8-Spoke Thorns Starburst (distinct spiny silhouette for Reflect Armor!)
		float thorn = 0.72 + 0.16 * pow(max(0.0, cos(a_ang * 8.0)), 3.0);
		float d_th = abs(r - thorn);
		float d_in = abs(r - 0.56);
		glow = max(smoothstep(0.065, 0.0, d_th) * 0.68, smoothstep(0.050, 0.0, d_in) * 0.42);
		core = max(smoothstep(0.020, 0.0, d_th), smoothstep(0.016, 0.0, d_in) * 0.65);
		rgb = mix(col_main.rgb, col_acc.rgb, smoothstep(0.76, 0.88, r));
		rgb = mix(rgb, vec3(1.0), core * 0.70);
	} else if (pattern_type < 6.5) {
		// 6: Fortress Octagon Bastion (8-sided fortified steel perimeter + 4 heavy corner brackets — ZERO hexagram!)
		float sec8 = 0.78539816;
		float a8 = mod(a_ang + 3.14159265, sec8) - sec8 * 0.5;
		float d_oct = r * cos(a8) / 0.9238795;
		float b_out = abs(d_oct - 0.86);
		float b_in  = abs(d_oct - 0.68);
		float corners = pow(max(0.0, cos(a_ang * 4.0 + 0.785398)), 8.0) * smoothstep(0.92, 0.84, d_oct) * smoothstep(0.60, 0.70, d_oct);
		glow = max(smoothstep(0.060, 0.0, b_out) * 0.65, smoothstep(0.045, 0.0, b_in) * 0.36) + corners * 0.55;
		core = max(smoothstep(0.018, 0.0, b_out), corners * 0.55);
		rgb = mix(col_main.rgb, col_acc.rgb, clamp(corners + core * 0.5, 0.0, 1.0));
	} else if (pattern_type < 7.5) {
		// 7: Priest Sacred Cathedral Cross (airy emerald sanctuary circle + gentle cathedral cross!)
		float d_out = abs(r - 0.88);
		float cross_h = smoothstep(0.075, 0.0, abs(p.y)) * smoothstep(0.74, 0.64, abs(p.x));
		float cross_v = smoothstep(0.075, 0.0, abs(p.x)) * smoothstep(0.74, 0.64, abs(p.y));
		float cross_m = max(cross_h, cross_v) * smoothstep(0.08, 0.16, r);
		glow = max(smoothstep(0.070, 0.0, d_out) * 0.56, cross_m * 0.42) + ((r < 0.88) ? 0.035 : 0.0);
		core = max(smoothstep(0.020, 0.0, d_out) * 0.75, cross_m * 0.32);
		rgb = mix(col_main.rgb, col_acc.rgb, clamp(cross_m * 0.75, 0.0, 1.0));
	} else if (pattern_type < 8.5) {
		// 8: Captain Hat 4-Way Shatter Cross-Burst (breaking shackle rays shooting out 4 directions!)
		float ray4 = pow(max(0.0, cos(a_ang * 4.0)), 14.0) * smoothstep(0.96, 0.40, r) * smoothstep(0.18, 0.36, r);
		float wave = smoothstep(0.065, 0.0, abs(r - (0.35 + prog * 0.58)));
		glow = max(ray4 * 0.82, wave * 0.62);
		core = max(ray4 * 0.65, wave * 0.55);
		rgb = mix(col_acc.rgb, col_main.rgb, clamp(ray4 * 0.6 + core * 0.4, 0.0, 1.0));
	} else {
		// 9: Rifle E Clockwork Time-Slow Gear Seal (crisp brass/cyan 12-tooth gear + slow ticking clock hands + center hub!)
		float rot_g = prog * 1.1;
		float teeth = 0.78 + 0.095 * smoothstep(-0.15, 0.20, sin((a_ang + rot_g) * 12.0));
		float d_gear = abs(r - teeth);
		float d_in = abs(r - 0.56);
		float ticks12 = pow(max(0.0, cos((a_ang - rot_g * 0.4) * 12.0)), 24.0) * smoothstep(0.68, 0.64, r) * smoothstep(0.56, 0.60, r);
		// Two sharp clock hands rotating slowly inside the gear ring + center pin!
		float ang_h1 = a_ang - prog * 1.8;
		float ang_h2 = a_ang + prog * 0.55 + 1.4;
		float h1 = smoothstep(0.068, 0.0, abs(sin(ang_h1)) * max(r, 0.14)) * step(0.0, cos(ang_h1)) * smoothstep(0.54, 0.46, r) * smoothstep(0.04, 0.09, r);
		float h2 = smoothstep(0.082, 0.0, abs(sin(ang_h2)) * max(r, 0.14)) * step(0.0, cos(ang_h2)) * smoothstep(0.38, 0.30, r) * smoothstep(0.04, 0.09, r);
		float hub = smoothstep(0.11, 0.05, r);
		float hands = max(max(h1, h2), hub);
		glow = max(max(smoothstep(0.065, 0.0, d_gear) * 0.80, smoothstep(0.048, 0.0, d_in) * 0.52), max(hands * 0.90, ticks12 * 0.70)) + ((r < 0.80) ? 0.05 : 0.0);
		core = max(smoothstep(0.024, 0.0, d_gear), max(hands * 0.82, ticks12 * 0.50));
		rgb = mix(col_main.rgb, vec3(1.0, 0.94, 0.68), clamp(hands * 0.90 + ticks12 * 0.55 + core * 0.35, 0.0, 1.0));
	}

	float fade = clamp((1.0 - prog) * 2.5, 0.0, 1.0);
	float al = clamp(glow * 0.56 + core * 0.44, 0.0, 0.74) * fade * intensity;
	if (al <= 0.005) {
		discard;
	}
	ALBEDO = rgb;
	ALPHA = al;
}
"""

	if _sh_min_flame == null:
		_sh_min_flame = Shader.new()
		_sh_min_flame.code = """
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform vec4 col_outer : source_color = vec4(0.56, 0.34, 1.00, 1.0);
uniform vec4 col_inner : source_color = vec4(0.42, 0.96, 1.00, 1.0);
uniform float prog = 0.0;
uniform float seed_f = 0.0;
uniform float intensity = 1.0;

void fragment() {
	// Sheet 1 Bottom-Right: Slender airy translucent soul flame wisps (ZERO black border!)
	float h = 1.0 - UV.y;
	float sway = sin(h * 6.5 - prog * 11.0 + seed_f) * 0.14 * h;
	float x = abs((UV.x - 0.5) * 2.0 - sway);
	float max_w = (1.0 - pow(clamp(h, 0.0, 1.0), 0.75)) * 0.72;
	float grow_h = clamp(prog * 3.5, 0.0, 1.0);
	if (h > grow_h || max_w < 0.04) {
		discard;
	}
	float halo = smoothstep(max_w * 1.15, 0.0, x) * smoothstep(grow_h, 0.0, h * 0.85);
	float core = smoothstep(max_w * 0.45, 0.0, x) * smoothstep(0.70, 0.0, h);
	float fade = clamp((1.0 - prog) * 2.6, 0.0, 1.0);
	float al = clamp(halo * 0.68 + core * 0.55, 0.0, 1.0) * fade * intensity;
	if (al <= 0.005) {
		discard;
	}
	vec3 rgb = mix(col_outer.rgb, col_inner.rgb, clamp(halo * 0.78, 0.0, 1.0));
	rgb = mix(rgb, vec3(0.96, 1.0, 1.0), core * 0.68);
	ALBEDO = rgb;
	ALPHA = al * 0.88;
}
"""

	if _sh_min_vortex == null:
		_sh_min_vortex = Shader.new()
		_sh_min_vortex.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

uniform sampler2D tex_noise : source_color, hint_default_white;
uniform vec4 col_outer : source_color = vec4(0.58, 0.26, 1.00, 1.0);
uniform vec4 col_mid   : source_color = vec4(0.32, 0.94, 1.00, 1.0);
uniform float prog = 0.0;
uniform float intensity = 1.0;

void fragment() {
	// 10/10 Dark-Core Abyssal Gravity Vortex + Vivid Voronoi Violet-Cyan Swirl Rim!
	float u = UV.x;
	float v = UV.y;
	vec3 ns = texture(tex_noise, vec2(fract(u * 2.0 - prog * 1.4), fract(v * 1.5 - prog * 1.8))).rgb;
	float sp1 = fract(u * 2.0 + v * 2.6 - prog * 3.4 + ns.r * 0.22);
	float sp2 = fract(u * 3.0 + v * 1.8 - prog * 2.6 + 0.35);
	float rib1 = smoothstep(0.28, 0.0, abs(sp1 - 0.5));
	float rib2 = smoothstep(0.22, 0.0, abs(sp2 - 0.5)) * 0.62;
	float dark_band = smoothstep(0.42, 0.14, abs(sp1 - 0.5)) * (1.0 - rib1 * 0.75);
	float env = smoothstep(0.0, 0.12, v) * smoothstep(1.0, 0.76, v);
	float fade = clamp((1.0 - prog) * 2.6, 0.0, 1.0);
	float al = clamp((rib1 * 0.78 + rib2 * 0.45 + dark_band * 0.65 + ns.g * 0.28) * env, 0.0, 0.96) * fade * intensity;
	if (al <= 0.006) discard;
	vec3 dark_c = vec3(0.04, 0.015, 0.10);
	vec3 neon_c = mix(col_outer.rgb, col_mid.rgb, clamp(v * 0.52 + rib1 * 0.42 + ns.b * 0.25, 0.0, 1.0));
	vec3 rgb = mix(dark_c, neon_c, clamp(rib1 * 0.92 + rib2 * 0.65 + ns.g * 0.45, 0.0, 1.0));
	rgb = mix(rgb, vec3(0.96, 0.99, 1.0), pow(rib1, 3.2) * 0.58);
	ALBEDO = rgb;
	ALPHA = al;
}
"""

	if _sh_min_beam == null:
		_sh_min_beam = Shader.new()
		_sh_min_beam.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

uniform sampler2D tex_bolt : source_color, hint_default_white;
uniform vec4 col_outer : source_color = vec4(0.24, 0.88, 1.00, 1.0);
uniform vec4 col_core  : source_color = vec4(1.00, 1.00, 1.00, 1.0);
uniform float prog = 0.0;
uniform float jag_amp = 0.18;
uniform float use_bolt_tex = 0.0;
uniform float dark_rim = 0.45;
uniform float intensity = 1.0;

void fragment() {
	float end_taper = smoothstep(0.0, 0.04, UV.y) * smoothstep(1.0, 0.95, UV.y);
	float fade = clamp((1.0 - prog) * 2.8, 0.0, 1.0);
	if (use_bolt_tex > 0.5) {
		// 10/10 Textured 3-Branch Forked Lightning Bolt (Razor white core + vivid crimson/violet halo!)
		vec4 bt = texture(tex_bolt, vec2(UV.x, fract(UV.y + prog * 0.15)));
		float flicker = 0.84 + 0.16 * sin(TIME * 62.0 + UV.y * 12.0);
		float al = clamp(bt.a * 1.15, 0.0, 1.0) * end_taper * fade * flicker * intensity;
		if (al <= 0.008) discard;
		vec3 rgb = mix(col_outer.rgb * 0.32, col_outer.rgb, smoothstep(0.10, 0.55, bt.r));
		rgb = mix(rgb, col_core.rgb, clamp(bt.g * 1.15, 0.0, 1.0));
		ALBEDO = rgb;
		ALPHA = al;
	} else {
		// 10/10 Dark-Rimmed Sniper Railgun / Energy Beam (deep contrast outer edge + blazing pure-white core!)
		float jag = sin(UV.y * 18.0 + prog * 14.0) * jag_amp + cos(UV.y * 37.0) * (jag_amp * 0.38);
		float dx = abs((UV.x - 0.5) * 2.0 - jag);
		float w_sc = mix(1.0, 0.42, prog);
		float outer_m = smoothstep(0.82 * w_sc, 0.20 * w_sc, dx);
		float rim_dark = smoothstep(0.82 * w_sc, 0.58 * w_sc, dx) * smoothstep(0.28 * w_sc, 0.56 * w_sc, dx) * dark_rim;
		float halo = smoothstep(0.62 * w_sc, 0.0, dx) * 0.88;
		float core = smoothstep(0.24 * w_sc, 0.0, dx);
		float al = clamp(max(outer_m * 0.82, halo + core * 0.85), 0.0, 0.98) * end_taper * fade * intensity;
		if (al <= 0.006) discard;
		vec3 dark_edge_c = col_outer.rgb * 0.18;
		vec3 rgb = mix(col_outer.rgb, col_core.rgb, clamp(core * 0.92, 0.0, 1.0));
		rgb = mix(rgb, dark_edge_c, clamp(rim_dark * 0.85, 0.0, 0.78));
		ALBEDO = rgb;
		ALPHA = al;
	}
}
"""

	if _sh_ground_scar == null:
		_sh_ground_scar = Shader.new()
		_sh_ground_scar.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

uniform sampler2D tex_crack : source_color, hint_default_white;
uniform sampler2D tex_slash : source_color, hint_default_white;
uniform vec4 col_glow : source_color = vec4(1.00, 0.68, 0.16, 1.0);
uniform float prog = 0.0;
uniform float mode_id = 0.0; // 0 = Radial Crack, 1 = Slash/Rail Streak, 2 = Paladin Radiant Halo, 3 = Electric Arc Scorch

void fragment() {
	float fade = clamp((1.0 - prog) * 1.9, 0.0, 1.0);
	float hot = clamp((1.0 - prog * 1.45), 0.0, 1.0);
	if (mode_id < 0.5) {
		vec4 ck = texture(tex_crack, UV);
		float al = ck.a * fade * 0.68;
		if (al <= 0.008) discard;
		vec3 scorch = vec3(0.08, 0.05, 0.04);
		vec3 ember = mix(col_glow.rgb, vec3(1.0, 0.97, 0.84), ck.b * hot * 0.74);
		ALBEDO = mix(scorch, ember, clamp(ck.r * (0.28 + hot * 0.88), 0.0, 1.0));
		ALPHA = al;
	} else if (mode_id < 1.5) {
		vec4 sl = texture(tex_slash, vec2(UV.y, UV.x));
		float edge_x = smoothstep(0.50, 0.12, abs(UV.x - 0.5));
		float edge_y = smoothstep(0.0, 0.10, UV.y) * smoothstep(1.0, 0.82, UV.y);
		float al = clamp(edge_x * edge_y * (0.42 + sl.a * 0.58), 0.0, 0.72) * fade * 0.66;
		if (al <= 0.008) discard;
		vec3 dark_sc = vec3(0.06, 0.07, 0.10);
		vec3 glow_sc = mix(col_glow.rgb, vec3(1.0, 0.98, 0.92), sl.r * hot * 0.72);
		ALBEDO = mix(dark_sc, glow_sc, clamp(sl.r * (0.22 + hot * 0.82), 0.0, 1.0));
		ALPHA = al;
	} else if (mode_id < 2.5) {
		// Mode 2: Paladin Golden Judgment Halo (Crisp 8-point Sacred Sunburst + Concentric Halo — ZERO spiderweb!)
		vec2 p = UV * 2.0 - 1.0;
		float r = length(p);
		if (r > 1.0) discard;
		float ang = atan(p.y, p.x);
		float ray8 = pow(abs(cos(ang * 4.0)), 14.0) * smoothstep(0.95, 0.12, r) * smoothstep(0.06, 0.18, r);
		float ring_out = smoothstep(0.055, 0.0, abs(r - 0.82));
		float ring_in = smoothstep(0.045, 0.0, abs(r - 0.44));
		float core_d = smoothstep(0.32, 0.0, r) * 0.55;
		float pat = clamp(ray8 * 0.92 + ring_out * 0.88 + ring_in * 0.68 + core_d, 0.0, 1.0);
		float al = pat * fade * 0.78;
		if (al <= 0.01) discard;
		vec3 gold_c = mix(col_glow.rgb, vec3(1.0, 0.98, 0.86), clamp(hot * 0.75 + ring_out * 0.35, 0.0, 1.0));
		ALBEDO = gold_c;
		ALPHA = al;
	} else {
		// Mode 3: Crimson Thunder Electric Arc Scorch (Charred plasma core + jagged high-voltage arc rings!)
		vec2 p = UV * 2.0 - 1.0;
		float r = length(p);
		if (r > 1.0) discard;
		float ang = atan(p.y, p.x);
		float jag = sin(ang * 13.0 + prog * 18.0) * 0.045 + cos(ang * 23.0 - prog * 12.0) * 0.025;
		float arc1 = smoothstep(0.042, 0.0, abs(r - (0.76 + jag)));
		float arc2 = smoothstep(0.036, 0.0, abs(r - (0.46 - jag * 0.8)));
		float char_core = smoothstep(0.54, 0.05, r) * 0.48;
		float bolts = pow(abs(sin(ang * 6.0 + r * 9.0)), 18.0) * smoothstep(0.86, 0.15, r);
		float al = clamp(char_core + arc1 * 0.95 + arc2 * 0.75 + bolts * 0.85, 0.0, 1.0) * fade * 0.82;
		if (al <= 0.01) discard;
		vec3 scorch_c = vec3(0.09, 0.03, 0.05);
		vec3 arc_c = mix(col_glow.rgb, vec3(1.0, 0.96, 0.94), clamp((arc1 + bolts) * hot * 0.85, 0.0, 1.0));
		ALBEDO = mix(scorch_c, arc_c, clamp(arc1 + arc2 + bolts, 0.0, 1.0));
		ALPHA = al;
	}
}
"""

	if _sh_muzzle_flash == null:
		_sh_muzzle_flash = Shader.new()
		_sh_muzzle_flash.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

uniform sampler2D tex_muzzle : source_color, hint_default_white;
uniform vec4 col_glow : source_color = vec4(0.32, 0.94, 1.00, 1.0);
uniform float prog = 0.0;
uniform float intensity = 1.0;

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
	vec4 mz = texture(tex_muzzle, UV);
	float fade = clamp((1.0 - prog * 1.9), 0.0, 1.0);
	float al = mz.a * fade * intensity;
	if (al <= 0.01) discard;
	ALBEDO = mix(col_glow.rgb, vec3(1.0, 0.99, 0.96), clamp(mz.g * 1.15, 0.0, 1.0));
	ALPHA = al;
}
"""

	if _sh_gpu_spark == null:
		_sh_gpu_spark = Shader.new()
		_sh_gpu_spark.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

uniform sampler2D tex_spark : source_color, hint_default_white;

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
	vec4 sp = texture(tex_spark, UV);
	float al = sp.a * COLOR.a;
	if (al <= 0.01) discard;
	ALBEDO = mix(COLOR.rgb, vec3(1.0, 0.99, 0.94), sp.g * 0.55);
	ALPHA = al;
}
"""

	if _sh_impact_rays == null:
		_sh_impact_rays = Shader.new()
		_sh_impact_rays.code = """
shader_type spatial;
render_mode blend_add, depth_draw_never, depth_test_disabled, cull_disabled, unshaded, shadows_disabled;

uniform vec4 col_glow : source_color = vec4(1.00, 0.82, 0.28, 1.0);
uniform vec4 col_core : source_color = vec4(1.00, 0.99, 0.96, 1.0);
uniform float prog = 0.0;
uniform float beam_ang = 0.0;
uniform float is_heavy = 0.0;

void vertex() {
	// Proven camera-facing spherical billboard pulled slightly toward camera so rays burst cleanly OUT of character body!
	vec4 world_pos = MODEL_MATRIX[3];
	world_pos.xyz += INV_VIEW_MATRIX[2].xyz * 0.40;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		vec4(normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[2].xyz)), 0.0),
		vec4(INV_VIEW_MATRIX[1].xyz, 0.0),
		vec4(INV_VIEW_MATRIX[2].xyz, 0.0),
		world_pos
	);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(
		vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
		vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
		vec4(0.0, 0.0, 0.0, 1.0)
	);
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) { discard; }
	float ca = cos(beam_ang);
	float sa = sin(beam_ang);
	vec2 rp = vec2(p.x * ca - p.y * sa, p.x * sa + p.y * ca);
	// 1. Long Razor-Sharp Piercing Directional Light-Beam shooting FAR OUT through the struck body!
	float main_w = mix(0.088, 0.024, prog) * (1.0 + is_heavy * 0.28);
	float main_len = mix(0.68, 0.99, min(1.0, prog * 2.2));
	float main_ray = (1.0 - smoothstep(0.0, main_w, abs(rp.y))) * (1.0 - smoothstep(0.08, main_len, abs(rp.x)));
	// 2. Long Crisp 4-Point Anime Starburst Light-Rays shooting past shoulders + 4 fine cross rays!
	float a_loc = atan(rp.y, rp.x);
	float star4 = pow(abs(sin(a_loc * 2.0)), 18.0) * (1.0 - smoothstep(0.04, 0.96, r));
	float star8 = pow(abs(cos(a_loc * 4.0)), 28.0) * (1.0 - smoothstep(0.04, 0.78, r)) * (0.60 + is_heavy * 0.40);
	// 3. Tight Blazing Core Spark + Razor-Thin Expanding Shock Ring (never obscures character face!)
	float core_rad = max(0.05, 0.16 * (1.0 - prog * 0.45));
	float core_f = 1.0 - smoothstep(0.0, core_rad, r);
	float ring_r = mix(0.18, 0.72, pow(max(prog, 0.001), 0.55));
	float shock_r = (1.0 - smoothstep(0.0, 0.036, abs(r - ring_r))) * (0.25 + is_heavy * 0.65);
	float fade = clamp((1.0 - prog) * 2.1, 0.0, 1.0);
	float shape = clamp(main_ray * 1.35 + star4 * 1.15 + star8 * 0.85 + core_f * 1.05 + shock_r * 0.75, 0.0, 1.0);
	float al = shape * fade * (0.94 + is_heavy * 0.06);
	if (al <= 0.015) { discard; }
	float hot_core = clamp(core_f * 1.0 + main_ray * 0.68 + star4 * 0.42, 0.0, 1.0);
	ALBEDO = mix(col_glow.rgb * 1.35, col_core.rgb, hot_core);
	ALPHA = al;
}
"""

	if _sh_smoke_cloud == null:
		_sh_smoke_cloud = Shader.new()
		_sh_smoke_cloud.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

uniform sampler2D tex_noise : source_color, hint_default_white;
uniform vec4 col_dark : source_color = vec4(0.10, 0.13, 0.24, 1.0);
uniform vec4 col_rim  : source_color = vec4(0.32, 0.82, 0.96, 1.0);
uniform float prog = 0.0;
uniform float spin = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) discard;
	float c = cos(spin); float s = sin(spin);
	vec2 uv1 = vec2(p.x * c - p.y * s, p.x * s + p.y * c) * 0.5 + 0.5;
	vec2 uv2 = vec2(p.x * c + p.y * s, -p.x * s + p.y * c) * 0.65 + vec2(0.5 + prog * 0.22, 0.5 - prog * 0.14);
	float n1 = texture(tex_noise, uv1).r;
	float n2 = texture(tex_noise, uv2).r;
	float cloud = smoothstep(0.28, 0.78, n1 * 0.58 + n2 * 0.42);
	float mask = smoothstep(0.98, 0.38, r);
	float rim = smoothstep(0.68, 0.92, r) * smoothstep(1.0, 0.86, r) * (0.55 + n1 * 0.45);
	float fade = clamp(prog * 7.5, 0.0, 1.0) * clamp((1.0 - prog) * 3.0, 0.0, 1.0);
	float al = clamp(cloud * mask * 0.74 + rim * 0.68, 0.0, 0.84) * fade;
	if (al <= 0.01) discard;
	ALBEDO = mix(col_dark.rgb, col_rim.rgb, clamp(rim * 0.85 + (1.0 - n1) * 0.24, 0.0, 1.0));
	ALPHA = al;
}
"""

	if _mat_pebble == null:
		_mat_pebble = StandardMaterial3D.new()
		_mat_pebble.albedo_color = Color(0.68, 0.62, 0.50, 0.88)
		_mat_pebble.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat_pebble.roughness = 0.85

	if _mesh_pebble == null:
		_mesh_pebble = SphereMesh.new()
		_mesh_pebble.radius = 0.085
		_mesh_pebble.height = 0.14
		_mesh_pebble.radial_segments = 6
		_mesh_pebble.rings = 3

	if _mesh_funnel == null:
		_mesh_funnel = _build_tornado_funnel_mesh(14 if is_lite_vfx() else 18, 8 if is_lite_vfx() else 12)
	if _mesh_unit_plane == null:
		_mesh_unit_plane = PlaneMesh.new()
		_mesh_unit_plane.size = Vector2(1.0, 1.0)
	if _mesh_unit_quad == null:
		_mesh_unit_quad = QuadMesh.new()
		_mesh_unit_quad.size = Vector2(1.0, 1.0)
	if _mesh_unit_sphere == null:
		_mesh_unit_sphere = SphereMesh.new()
		_mesh_unit_sphere.radius = 1.0
		_mesh_unit_sphere.height = 2.0
		_mesh_unit_sphere.radial_segments = 16 if is_lite_vfx() else 24
		_mesh_unit_sphere.rings = 8 if is_lite_vfx() else 12


static func _build_arc_ribbon_mesh(r_inner: float, r_outer: float, arc_rad: float, segs: int = 20) -> ArrayMesh:
	var eff_segs: int = mini(segs, 12) if is_lite_vfx() else segs
	var ck: String = "%.1f|%.1f|%.1f|%d" % [snappedf(r_inner, 0.1), snappedf(r_outer, 0.1), snappedf(arc_rad, 0.15), eff_segs]
	if _arc_ribbon_cache.has(ck):
		return _arc_ribbon_cache[ck] as ArrayMesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half_a: float = arc_rad * 0.5
	for i in range(eff_segs):
		var u0: float = float(i) / float(eff_segs)
		var u1: float = float(i + 1) / float(eff_segs)
		var a0: float = lerpf(-half_a, half_a, u0)
		var a1: float = lerpf(-half_a, half_a, u1)
		var p00 := Vector3(sin(a0) * r_inner, 0.0, cos(a0) * r_inner)
		var p01 := Vector3(sin(a0) * r_outer, 0.0, cos(a0) * r_outer)
		var p10 := Vector3(sin(a1) * r_inner, 0.0, cos(a1) * r_inner)
		var p11 := Vector3(sin(a1) * r_outer, 0.0, cos(a1) * r_outer)
		st.set_normal(Vector3.UP); st.set_uv(Vector2(u0, 0.0)); st.add_vertex(p00)
		st.set_normal(Vector3.UP); st.set_uv(Vector2(u0, 1.0)); st.add_vertex(p01)
		st.set_normal(Vector3.UP); st.set_uv(Vector2(u1, 1.0)); st.add_vertex(p11)
		st.set_normal(Vector3.UP); st.set_uv(Vector2(u0, 0.0)); st.add_vertex(p00)
		st.set_normal(Vector3.UP); st.set_uv(Vector2(u1, 1.0)); st.add_vertex(p11)
		st.set_normal(Vector3.UP); st.set_uv(Vector2(u1, 0.0)); st.add_vertex(p10)
	var built: ArrayMesh = st.commit()
	_arc_ribbon_cache[ck] = built
	return built


static func _build_tornado_funnel_mesh(segs_r: int = 18, segs_h: int = 12) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in range(segs_h):
		var v0: float = float(j) / float(segs_h)
		var v1: float = float(j + 1) / float(segs_h)
		var r0: float = lerpf(0.18, 0.96, pow(v0, 0.68))
		var r1: float = lerpf(0.18, 0.96, pow(v1, 0.68))
		var y0: float = v0 * 2.35
		var y1: float = v1 * 2.35
		for i in range(segs_r):
			var u0: float = float(i) / float(segs_r)
			var u1: float = float(i + 1) / float(segs_r)
			var a0: float = u0 * TAU
			var a1: float = u1 * TAU
			var p00 := Vector3(cos(a0) * r0, y0, sin(a0) * r0)
			var p10 := Vector3(cos(a1) * r0, y0, sin(a1) * r0)
			var p01 := Vector3(cos(a0) * r1, y1, sin(a0) * r1)
			var p11 := Vector3(cos(a1) * r1, y1, sin(a1) * r1)
			st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
			st.set_uv(Vector2(u1, v0)); st.add_vertex(p10)
			st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)
			st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
			st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)
			st.set_uv(Vector2(u0, v1)); st.add_vertex(p01)
	return st.commit()


static func _make_ground_quad(sz: float, mat: ShaderMaterial, y_pos: float = 0.08) -> MeshInstance3D:
	if mat != null:
		mat.render_priority = -2
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh_unit_plane
	mi.scale = Vector3(sz, 1.0, sz)
	mi.set_meta("_base_sz", sz)
	mi.material_override = mat
	mi.position.y = y_pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func _scale_xz_base(n: Node3D, mult: float) -> void:
	var s: float = float(n.get_meta("_base_sz", 1.0)) * mult
	n.scale = Vector3(s, 1.0, s)


static func _scale_xy_base(n: Node3D, mult: float, z_scale: float = 1.0) -> void:
	var s: float = float(n.get_meta("_base_sz", 1.0)) * mult
	n.scale = Vector3(s, s, z_scale)


static func _make_ring_mat(col_main: Color, col_acc: Color, pat: float) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = _sh_min_ring
	sm.set_shader_parameter("col_main", col_main)
	sm.set_shader_parameter("col_acc", col_acc)
	sm.set_shader_parameter("pattern_type", pat)
	sm.set_shader_parameter("prog", 0.0)
	return sm


static func _make_ribbon_mat(col_glow: Color, col_core: Color, intens: float = 0.92) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = _sh_min_ribbon
	if _tex_slash_brush != null:
		sm.set_shader_parameter("tex_brush", _tex_slash_brush)
	sm.set_shader_parameter("col_glow", col_glow)
	sm.set_shader_parameter("col_core", col_core)
	sm.set_shader_parameter("intensity", intens)
	sm.set_shader_parameter("prog", 0.0)
	return sm


static func _make_dome_mat(col_glow: Color, col_core: Color, intens: float = 0.72) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = _sh_min_dome
	sm.set_shader_parameter("col_glow", col_glow)
	sm.set_shader_parameter("col_core", col_core)
	sm.set_shader_parameter("intensity", intens)
	sm.set_shader_parameter("prog", 0.0)
	return sm


static func _make_beam_cross(width: float, length: float, col_outer: Color, col_core: Color, jag_amp: float, use_bolt_tex: bool = false, dark_rim_v: float = 0.45, shared_mat: ShaderMaterial = null) -> Dictionary:
	var holder := Node3D.new()
	var sm: ShaderMaterial = shared_mat
	if sm == null:
		sm = ShaderMaterial.new()
		sm.shader = _sh_min_beam
		if _tex_lightning_branch != null:
			sm.set_shader_parameter("tex_bolt", _tex_lightning_branch)
		sm.set_shader_parameter("col_outer", col_outer)
		sm.set_shader_parameter("col_core", col_core)
		sm.set_shader_parameter("jag_amp", jag_amp)
		sm.set_shader_parameter("use_bolt_tex", 1.0 if use_bolt_tex else 0.0)
		sm.set_shader_parameter("dark_rim", dark_rim_v)
		sm.set_shader_parameter("prog", 0.0)
	for ai in range(2):
		var mi := MeshInstance3D.new()
		mi.mesh = _mesh_unit_quad
		mi.scale = Vector3(width, length, 1.0)
		mi.material_override = sm
		mi.rotation.y = float(ai) * (PI * 0.5)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(mi)
	return {"node": holder, "mat": sm}


static func _dim_remote_vfx_entry(entry: Dictionary, mult: float = 0.40) -> void:
	## Softens remote bots' 3D VFX opacity & pushes render_priority behind characters so 19 bots fighting NEVER obscure character silhouettes!
	## Deduplicates shared material instances so multi-mesh effects (Paladin Reflect 6 plates, Chain Pull 14 links) are NEVER dimmed mult^N to invisibility!
	var root: Node3D = entry.get("root") as Node3D
	if root == null or not is_instance_valid(root):
		return
	var visited_mats: Dictionary = {}
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		for ch in cur.get_children():
			stack.append(ch)
		if cur is MeshInstance3D:
			var mi: MeshInstance3D = cur as MeshInstance3D
			var mat: Material = mi.material_override
			if mat == null:
				continue
			var mid_key: int = mat.get_instance_id()
			# NEVER mutate cached static _vfx_std_mat_cache materials in place (would fade Hero + Bot VFX to alpha=0!)
			if mat is StandardMaterial3D and mat.has_meta("_shared_vfx_mat"):
				var dim_k: String = "dim|%d|%d" % [mid_key, int(round(mult * 100.0))]
				var dim_m: StandardMaterial3D
				if _vfx_std_mat_cache.has(dim_k):
					dim_m = _vfx_std_mat_cache[dim_k] as StandardMaterial3D
				else:
					dim_m = (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
					dim_m.albedo_color.a *= mult
					dim_m.render_priority = mini(dim_m.render_priority, -1)
					dim_m.set_meta("_shared_vfx_mat", true)
					if _vfx_std_mat_cache.size() < 256:
						_vfx_std_mat_cache[dim_k] = dim_m
				mi.material_override = dim_m
				continue
			if visited_mats.has(mid_key):
				continue
			visited_mats[mid_key] = true
			if mat is ShaderMaterial:
				var sm: ShaderMaterial = mat as ShaderMaterial
				var cur_i = sm.get_shader_parameter("intensity")
				var base_i: float = float(cur_i) if (cur_i is float or cur_i is int) else 0.85
				if base_i <= 0.001:
					base_i = 0.85
				sm.set_shader_parameter("intensity", base_i * mult)
				sm.render_priority = mini(sm.render_priority, -1)
			elif mat is StandardMaterial3D:
				# Mutate instance-owned StandardMaterial3D in place (ZERO .duplicate() Metal/WebGL2 driver memory churn!)
				var st_m: StandardMaterial3D = mat as StandardMaterial3D
				st_m.albedo_color.a *= mult
				st_m.render_priority = mini(st_m.render_priority, -1)


func sync_from_sim(sim, remote_units: Array = []) -> void:
	_ensure_shared_assets()
	_ensure_gpu_sparks_and_scars()
	_last_hero_elev_y = float(sim.hero.get("elev_y", 0.0)) if not sim.hero.is_empty() else 0.0
	var now_t_v: float = float(sim.sim_time)
	var dt_v: float = clampf(now_t_v - _last_step_t, 0.0, 0.05) if _last_step_t > 0.0 else 0.016
	_last_step_t = now_t_v
	# 3-Tier ZvZ Auto-LOD Priority (Tier 0 = full 10/10, Tier 1 = >=10 fighters, Tier 2 = >=20 fighters = 20v20+ War!)
	_crowd_lod_tier = 2 if remote_units.size() >= 20 else (1 if remote_units.size() >= 10 else 0)
	var hpos_lod: Vector2 = sim.hero.get("pos", Vector2(52.0, 52.0)) as Vector2 if not sim.hero.is_empty() else Vector2(52.0, 52.0)
	var seen: Dictionary = {}
	var is_pvp_vfx_ctx: bool = (sim.gvg_sim != null and bool(sim.gvg_sim.active))
	var vfx_cap: int = 8 if mobile_cool_vfx else (16 if is_lite_vfx() else (20 if (is_pvp_vfx_ctx and _crowd_lod_tier >= 2) else MAX_ACTIVE_VFX))
	var bot_vfx_cap: int = 4 if mobile_cool_vfx else (9 if (is_pvp_vfx_ctx and _crowd_lod_tier >= 2) else (16 if is_pvp_vfx_ctx else vfx_cap))

	for sv in sim.skill_vfx:
		var vid: int = int(sv.get("vid", 0))
		if vid <= 0:
			continue
		var vk: String = str(sv.get("kind", ""))
		if not (vk in ["whirlwind", "earth_shatter", "tomb_seal", "vortex", "lightning_strike", "shockwave", "sonic_shot", "muzzle_flash", "chain_pull", "mech_burst", "bullet_rain", "grenade_lob", "chest_pulse", "party_aura_wave", "smoke_zone", "heal_pulse", "anchor_seal", "dash_burst", "hat_cleanse", "hat_vanish", "hat_medic_beam", "hat_iron_guard", "perfect_dodge", "armor_break", "death_shatter", "finisher_burst", "hit_light_burst"]):
			continue
		var sv_ouid: int = int(sv.get("owner_uid", -1))
		var is_bot_v: bool = bool(sv.get("remote_bot", false)) or (is_pvp_vfx_ctx and sv_ouid > 0)
		# 20v20+ War Clarity & 60 FPS LOD: skip noisy minor bot VFX; keep ONLY Hero VFX (100%) + major nearby skills!
		if is_pvp_vfx_ctx and is_bot_v:
			if _crowd_lod_tier >= 2:
				if vk in ["muzzle_flash", "hit_light_burst", "finisher_burst", "dash_burst", "chest_pulse", "party_aura_wave", "hat_cleanse", "hat_vanish", "hat_medic_beam", "hat_iron_guard", "armor_break"]:
					continue
				if vk == "sonic_shot" and not bool(sv.get("is_railshot", false)):
					continue
				var fp_l2: Vector2 = sv.get("from", sv.get("pos", hpos_lod)) as Vector2
				if hpos_lod.distance_squared_to(fp_l2) > 13.5 * 13.5:
					continue
			elif vk == "sonic_shot" and not bool(sv.get("is_railshot", false)):
				var fp_l: Vector2 = sv.get("from", sv.get("pos", hpos_lod)) as Vector2
				if hpos_lod.distance_squared_to(fp_l) > 14.0 * 14.0:
					continue
		seen[vid] = true
		if not _active.has(vid) and not _evicted_vids.has(vid):
			if is_bot_v and _active.size() >= bot_vfx_cap:
				continue
			if _active.size() >= vfx_cap:
				if is_bot_v:
					continue
				var evict_k: Variant = null
				for act_k in _active.keys():
					if bool(_active[act_k].get("remote_bot", false)):
						evict_k = act_k
						break
				if evict_k == null and not _active.is_empty():
					evict_k = _active.keys()[0]
				if evict_k != null:
					_dispose_vfx_entry(_active[evict_k] as Dictionary)
					_active.erase(evict_k)
					_evicted_vids[evict_k] = true
			var entry: Dictionary = _spawn_skill_vfx_3d(sv)
			if not entry.is_empty():
				entry["remote_bot"] = is_bot_v
				if bool(sv.get("remote_mirror", false)) or is_bot_v:
					var bot_m: float = 0.28 if _crowd_lod_tier >= 2 else (0.42 if is_pvp_vfx_ctx else 0.52)
					var r_mult: float = 0.72 if (bool(sv.get("remote_human", false)) or vk in ["heal_pulse", "mech_burst"]) else bot_m
					_dim_remote_vfx_entry(entry, r_mult)
				_active[vid] = entry
		if _active.has(vid):
			_update_vfx_3d(_active[vid], sv, sim)

	for fx in sim.slash_fx:
		var is_sk_sl: bool = bool(fx.get("is_skill", false))
		var vid: int = int(fx.get("vid", 0))
		if vid <= 0:
			continue
		if not is_sk_sl and str(fx.get("kind", "arc")) != "arc":
			continue
		var fx_ouid: int = int(fx.get("owner_uid", -1))
		var is_bot_sl: bool = bool(fx.get("remote_bot", false)) or (is_pvp_vfx_ctx and fx_ouid > 0)
		# In 20v20+ wars, skip bot normal-attack slash arcs completely (huge readability + draw-call win!)
		if is_pvp_vfx_ctx and is_bot_sl and _crowd_lod_tier >= 2 and not is_sk_sl:
			continue
		seen[vid] = true
		if not _active.has(vid) and not _evicted_vids.has(vid):
			if is_bot_sl and _active.size() >= bot_vfx_cap:
				continue
			if _active.size() >= vfx_cap:
				if is_bot_sl:
					continue
				var evict_k2: Variant = null
				for act_k2 in _active.keys():
					if bool(_active[act_k2].get("remote_bot", false)):
						evict_k2 = act_k2
						break
				if evict_k2 == null and not _active.is_empty():
					evict_k2 = _active.keys()[0]
				if evict_k2 != null:
					_dispose_vfx_entry(_active[evict_k2] as Dictionary)
					_active.erase(evict_k2)
					_evicted_vids[evict_k2] = true
			var entry_s: Dictionary = _spawn_crescent_slash_3d(fx) if is_sk_sl else _spawn_normal_slash_3d(fx)
			if not entry_s.is_empty():
				entry_s["remote_bot"] = is_bot_sl
				if bool(fx.get("remote_mirror", false)) or is_bot_sl:
					var sl_mult: float = (0.72 if bool(fx.get("remote_human", false)) else (0.30 if _crowd_lod_tier >= 2 else 0.46)) if is_sk_sl else 0.34
					_dim_remote_vfx_entry(entry_s, sl_mult)
				_active[vid] = entry_s
		if _active.has(vid):
			_update_vfx_3d(_active[vid], fx, sim)

	for old_vid in _active.keys():
		if not seen.has(old_vid):
			var old_ent: Dictionary = _active[old_vid] as Dictionary
			var nd: Node3D = old_ent.get("root") as Node3D
			if str(old_ent.get("kind", "")) == "bullet_rain" and not bool(old_ent.get("remote_bot", false)) and not bool(old_ent.get("remote_mirror", false)) and _bullet_rain_pool.size() < 2 and nd != null and is_instance_valid(nd):
				nd.visible = false
				_bullet_rain_pool.append(old_ent)
			else:
				_dispose_vfx_entry(old_ent)
			_active.erase(old_vid)
	for old_ev in _evicted_vids.keys():
		if not seen.has(old_ev):
			_evicted_vids.erase(old_ev)

	_sync_hook_scythes_3d(sim)
	_sync_heal_zones_3d(sim)
	_sync_telegraphs_3d(sim)
	_sync_unit_debuffs_3d(sim, remote_units)
	_step_gpu_sparks_and_scars(dt_v)


func _ensure_gpu_sparks_and_scars() -> void:
	if _spark_mm_node == null:
		_spark_mm = MultiMesh.new()
		_spark_mm.transform_format = MultiMesh.TRANSFORM_3D
		_spark_mm.use_colors = true
		_spark_mm.instance_count = MAX_GPU_SPARKS
		_spark_mm.mesh = _mesh_unit_quad
		var zero_xf := Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO), Vector3(0.0, -99.0, 0.0))
		_spark_pool.clear()
		for i in range(MAX_GPU_SPARKS):
			_spark_mm.set_instance_transform(i, zero_xf)
			_spark_mm.set_instance_color(i, Color(1, 1, 1, 0))
			_spark_pool.append({"active": false, "pos": Vector3.ZERO, "vel": Vector3.ZERO, "life": 0.0, "max_life": 0.5, "sz": 0.2, "col": Color.WHITE, "grav": 8.0})
		_spark_mm_node = MultiMeshInstance3D.new()
		_spark_mm_node.name = "GpuSparksMultiMesh"
		_spark_mm_node.multimesh = _spark_mm
		_spark_mm_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var sm_sp := ShaderMaterial.new()
		sm_sp.shader = _sh_gpu_spark
		if _tex_spark_soft != null:
			sm_sp.set_shader_parameter("tex_spark", _tex_spark_soft)
		_spark_mm_node.material_override = sm_sp
		add_child(_spark_mm_node)

	if _ground_scars.is_empty():
		for _gi in range(MAX_GROUND_SCARS):
			var sm_sc := ShaderMaterial.new()
			sm_sc.shader = _sh_ground_scar
			if _tex_ground_crack != null:
				sm_sc.set_shader_parameter("tex_crack", _tex_ground_crack)
			if _tex_slash_brush != null:
				sm_sc.set_shader_parameter("tex_slash", _tex_slash_brush)
			sm_sc.set_shader_parameter("prog", 1.0)
			var qm_sc := MeshInstance3D.new()
			qm_sc.mesh = _mesh_unit_plane
			qm_sc.material_override = sm_sc
			qm_sc.visible = false
			qm_sc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(qm_sc)
			_ground_scars.append({"node": qm_sc, "mat": sm_sc, "life": 0.0, "max_life": 2.4})


func _burst_gpu_sparks(pos3: Vector3, col_a: Color, col_b: Color, count: int, spd: float = 4.6, up_bias: float = 3.2, sz: float = 0.28, grav: float = 9.5) -> void:
	if _spark_pool.is_empty() or mobile_cool_vfx:
		return
	# Sample floor elevation ONCE per burst instead of up to 256 Callable.call(sample_walkable_y) every frame!
	var burst_fl_y: float = _surf_y(Vector2(pos3.x + Overlay.SIM_OFFSET.x, pos3.z + Overlay.SIM_OFFSET.y)) if surface_y_sampler.is_valid() else 0.08
	var eff_cnt: int = maxi(1, int(round(float(count) * (0.45 if _crowd_lod_tier >= 2 else (0.72 if _crowd_lod_tier == 1 else 1.0)))))
	for i in range(eff_cnt):
		var idx: int = _spark_cursor
		_spark_cursor = (_spark_cursor + 1) % MAX_GPU_SPARKS
		var ang: float = randf() * TAU
		var r_sp: float = spd * randf_range(0.42, 1.15)
		var sp_d: Dictionary = _spark_pool[idx]
		if not bool(sp_d["active"]):
			_active_spark_count += 1
		sp_d["active"] = true
		sp_d["pos"] = pos3 + Vector3(cos(ang) * 0.14, randf_range(0.05, 0.30), sin(ang) * 0.14)
		sp_d["vel"] = Vector3(cos(ang) * r_sp, up_bias * randf_range(0.55, 1.35), sin(ang) * r_sp)
		var lf: float = randf_range(0.32, 0.62)
		sp_d["life"] = lf
		sp_d["max_life"] = lf
		sp_d["sz"] = sz * randf_range(0.68, 1.35)
		sp_d["col"] = col_a if (i % 2 == 0) else col_b
		sp_d["grav"] = grav
		sp_d["floor_y"] = burst_fl_y


func _spawn_ground_scar(sim_pos: Vector2, rot_y: float, sz_x: float, sz_z: float, col_glow: Color, dur: float = 2.4, mode_id: float = 0.0) -> void:
	if _ground_scars.is_empty() or mobile_cool_vfx:
		return
	var idx: int = _scar_cursor
	_scar_cursor = (_scar_cursor + 1) % MAX_GROUND_SCARS
	var sc: Dictionary = _ground_scars[idx]
	var nd: MeshInstance3D = sc["node"] as MeshInstance3D
	var sm: ShaderMaterial = sc["mat"] as ShaderMaterial
	nd.position = Overlay.sim_to_3d(sim_pos, _surf_y(sim_pos) + 0.035)
	nd.rotation = Vector3(0.0, rot_y, 0.0)
	nd.scale = Vector3(sz_x, 1.0, sz_z)
	nd.visible = true
	sm.set_shader_parameter("col_glow", col_glow)
	sm.set_shader_parameter("mode_id", mode_id)
	sm.set_shader_parameter("prog", 0.0)
	sc["life"] = dur
	sc["max_life"] = dur


func _step_gpu_sparks_and_scars(dt: float) -> void:
	if _spark_mm != null and _active_spark_count > 0 and not _spark_pool.is_empty():
		var zero_xf := Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO), Vector3(0.0, -99.0, 0.0))
		for i in range(MAX_GPU_SPARKS):
			var sp_d: Dictionary = _spark_pool[i]
			if not bool(sp_d["active"]):
				continue
			var lf: float = float(sp_d["life"]) - dt
			if lf <= 0.0:
				sp_d["active"] = false
				_active_spark_count = maxi(0, _active_spark_count - 1)
				_spark_mm.set_instance_transform(i, zero_xf)
				_spark_mm.set_instance_color(i, Color(1, 1, 1, 0))
				continue
			sp_d["life"] = lf
			var vel: Vector3 = sp_d["vel"] as Vector3
			vel.y -= float(sp_d["grav"]) * dt
			var pos: Vector3 = (sp_d["pos"] as Vector3) + vel * dt
			var fl_y: float = float(sp_d.get("floor_y", 0.08))
			if pos.y < fl_y:
				pos.y = fl_y
				vel.y = absf(vel.y) * 0.32
				vel.x *= 0.72; vel.z *= 0.72
			sp_d["pos"] = pos
			sp_d["vel"] = vel
			var u: float = 1.0 - clampf(lf / maxf(0.05, float(sp_d["max_life"])), 0.0, 1.0)
			var cur_sz: float = float(sp_d["sz"]) * lerpf(1.15, 0.18, u)
			_spark_mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3(cur_sz, cur_sz, cur_sz)), pos))
			var col_s: Color = sp_d["col"] as Color
			_spark_mm.set_instance_color(i, Color(col_s.r, col_s.g, col_s.b, clampf((1.0 - u) * 1.35, 0.0, 1.0)))

	for sc in _ground_scars:
		var slf: float = float(sc["life"])
		if slf <= 0.0:
			continue
		slf -= dt
		sc["life"] = slf
		var nd: MeshInstance3D = sc["node"] as MeshInstance3D
		if slf <= 0.0:
			nd.visible = false
		else:
			var pr: float = 1.0 - clampf(slf / maxf(0.1, float(sc["max_life"])), 0.0, 1.0)
			(sc["mat"] as ShaderMaterial).set_shader_parameter("prog", pr)


static func _ensure_telegraph_shader() -> Shader:
	if _sh_telegraph == null:
		_sh_telegraph = Shader.new()
		_sh_telegraph.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;
// shape_type: 0 = circle/ring, 1 = cone (forward = +Z, UV.y=0.5 is center, UV.y=1 is +Z), 2 = line/box (UV.y=0..1 along length)
uniform int shape_type = 0;
uniform float prog = 0.5;
uniform float half_arc_rad = 0.7;
uniform vec4 col_fill : source_color = vec4(0.98, 0.16, 0.14, 0.28);
uniform vec4 col_rim  : source_color = vec4(1.00, 0.26, 0.20, 0.92);
void fragment() {
	vec3 rgb = col_fill.rgb;
	float a = 0.0;
	if (shape_type == 0) {
		vec2 p = (UV - vec2(0.5)) * 2.0;
		float d = length(p);
		if (d > 1.0) discard;
		// Deuteranopia / Sunlight-Safe High-Luminance Enemy Telegraph (dark outer contrast halo + bright amber-white fill wave!)
		float dark_halo = smoothstep(0.955, 0.988, d) * smoothstep(1.0, 0.992, d);
		float outer_rim = smoothstep(0.895, 0.950, d) * smoothstep(0.985, 0.955, d);
		float fill_wave = step(d, max(0.05, prog));
		float wave_edge = smoothstep(0.065, 0.0, abs(d - max(0.05, prog)));
		a = col_fill.a * 0.65 + fill_wave * (col_fill.a * 0.55) + wave_edge * 0.55;
		rgb = mix(col_fill.rgb, vec3(1.00, 0.88, 0.36), wave_edge * 0.85 + fill_wave * 0.16);
		rgb = mix(rgb, mix(col_rim.rgb, vec3(1.0, 0.95, 0.78), 0.35), outer_rim);
		rgb = mix(rgb, vec3(0.08, 0.02, 0.02), dark_halo * 0.85);
		a = max(a, max(outer_rim * 0.94, dark_halo * 0.88));
	} else if (shape_type == 1) {
		vec2 p = (UV - vec2(0.5)) * 2.0;
		float d = length(p);
		if (d > 1.0) discard;
		float ang = abs(atan(p.x, p.y)); // 0 along +Y(UV) -> +Z(world)
		if (ang > half_arc_rad) discard;
		float arc_edge = smoothstep(0.935, 0.975, d);
		float side_edge = smoothstep(half_arc_rad - 0.048, half_arc_rad, ang) * step(0.08, d);
		float rim = max(arc_edge, side_edge);
		float fill_wave = step(d, max(0.05, prog));
		a = col_fill.a * 0.48 + fill_wave * (col_fill.a * 0.46);
		rgb = mix(col_fill.rgb, col_rim.rgb, fill_wave * 0.38);
		rgb = mix(rgb, col_rim.rgb, rim);
		a = max(a, rim * (col_rim.a * 0.62));
	} else {
		// Box / Line: UV.x in [0,1] across width, UV.y in [0,1] along length (0=origin -> 1=target)
		float ex = min(UV.x, 1.0 - UV.x);
		float ey = min(UV.y, 1.0 - UV.y);
		float edge_d = min(ex, ey);
		float rim = smoothstep(0.055, 0.02, edge_d);
		float fill_wave = step(UV.y, max(0.04, prog));
		a = col_fill.a * 0.48 + fill_wave * (col_fill.a * 0.46);
		rgb = mix(col_fill.rgb, col_rim.rgb, fill_wave * 0.38);
		rgb = mix(rgb, col_rim.rgb, rim);
		a = max(a, rim * (col_rim.a * 0.62));
	}
	ALBEDO = rgb;
	ALPHA = clamp(a, 0.0, 0.86);
}
"""
	return _sh_telegraph


func _sync_telegraphs_3d(sim) -> void:
	## True 3D Depth-Tested Albion Fill-Up Ground Telegraphs (Zero-Allocation Object Pool + 20v20 Readability Filter!).
	_ensure_shared_assets()
	var sh_tg: Shader = _ensure_telegraph_shader()
	var is_pvp_tg: bool = (sim.gvg_sim != null and bool(sim.gvg_sim.active))
	var hpos_tg: Vector2 = sim.hero.get("pos", Vector2.ZERO) as Vector2 if not sim.hero.is_empty() else Vector2.ZERO
	var max_show: int = 12 if (is_pvp_tg and _crowd_lod_tier >= 2) else 20
	var drawn_i: int = 0
	_telegraphs_3d.clear()
	for ti in range(sim.telegraphs.size()):
		if drawn_i >= max_show:
			break
		var tg: Dictionary = sim.telegraphs[ti]
		var oref_t: Dictionary = tg.get("owner_ref", {})
		var is_enemy: bool = sim.are_enemies(oref_t, sim.hero) if not oref_t.is_empty() else (str(tg.get("owner_team", "")) == "monster")
		var o_uid: int = int(oref_t.get("uid", -1)) if not oref_t.is_empty() else -1
		# In PvP wars, hide non-hero ally telegraphs & cull distant enemy telegraphs > 15m -> crystal-clear battlefield!
		if is_pvp_tg:
			if not is_enemy and o_uid != 0:
				continue
			var tgt_chk: Vector2 = tg.get("target", tg.get("origin", Vector2.ZERO)) as Vector2
			if o_uid != 0 and hpos_tg.distance_squared_to(tgt_chk) > 15.0 * 15.0:
				continue
		while _telegraph_pool.size() <= drawn_i:
			var mi := MeshInstance3D.new()
			mi.mesh = _mesh_unit_plane
			var sm := ShaderMaterial.new()
			sm.shader = sh_tg
			sm.render_priority = -2
			mi.material_override = sm
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visible = false
			add_child(mi)
			_telegraph_pool.append({"mi": mi, "mat": sm})
		var sh: String = str(tg.get("shape", "circle"))
		var prog: float = clampf(float(tg.get("elapsed", 0.0)) / maxf(0.05, float(tg.get("duration", 0.5))), 0.0, 1.0)
		var org_t: Vector2 = tg.get("origin", tg.get("target", Vector2.ZERO)) as Vector2
		var tgt_t: Vector2 = tg.get("target", org_t) as Vector2
		var rad: float = maxf(0.4, float(tg.get("radius", 3.0)))
		var te: Dictionary = _telegraph_pool[drawn_i]
		_telegraphs_3d[drawn_i] = te
		var mi_t: MeshInstance3D = te["mi"] as MeshInstance3D
		var sm_t: ShaderMaterial = te["mat"] as ShaderMaterial
		mi_t.visible = true
		var col_fill: Color = Color(1.00, 0.16, 0.14, 0.28 if is_pvp_tg else 0.32) if is_enemy else Color(0.32, 0.92, 1.0, 0.18)
		var col_rim: Color = Color(1.0, 0.28, 0.18, 0.92 if is_pvp_tg else 0.98) if is_enemy else Color(0.68, 0.96, 1.0, 0.80)
		sm_t.set_shader_parameter("prog", prog)
		sm_t.set_shader_parameter("col_fill", col_fill)
		sm_t.set_shader_parameter("col_rim", col_rim)
		if sh == "cone":
			var dv: Vector2 = tg.get("dir", Vector2.ZERO) as Vector2
			if dv.length_squared() < 0.001:
				dv = (tgt_t - org_t).normalized() if tgt_t.distance_squared_to(org_t) > 0.001 else Vector2.RIGHT
			var ha: float = deg_to_rad(float(tg.get("arc_deg", 75.0)) * 0.5)
			sm_t.set_shader_parameter("shape_type", 1)
			sm_t.set_shader_parameter("half_arc_rad", ha)
			_align_telegraph_mesh(mi_t, org_t, -dv.angle() + PI * 0.5, Vector3(rad * 2.0, 1.0, rad * 2.0), is_pvp_tg)
		elif sh in ["line", "pull_line", "dash_line"]:
			var dv_l: Vector2 = tgt_t - org_t
			var ln_len: float = maxf(0.8, dv_l.length())
			var d_n: Vector2 = (dv_l / ln_len) if ln_len > 0.01 else Vector2.RIGHT
			var hw: float = maxf(0.45, rad)
			var mid_p: Vector2 = (org_t + tgt_t) * 0.5
			sm_t.set_shader_parameter("shape_type", 2)
			_align_telegraph_mesh(mi_t, mid_p, -d_n.angle() + PI * 0.5, Vector3(hw * 2.0, 1.0, ln_len), is_pvp_tg)
		else:
			var cen_t: Vector2 = org_t if sh == "ring" else tgt_t
			sm_t.set_shader_parameter("shape_type", 0)
			_align_telegraph_mesh(mi_t, cen_t, 0.0, Vector3(rad * 2.0, 1.0, rad * 2.0), is_pvp_tg)
		drawn_i += 1

	for pi in range(drawn_i, _telegraph_pool.size()):
		(_telegraph_pool[pi]["mi"] as MeshInstance3D).visible = false


func _align_telegraph_mesh(mi: MeshInstance3D, c2: Vector2, yaw_rad: float, sc: Vector3, fast_flat: bool = false) -> void:
	var yc: float = _surf_y(c2)
	if flat_arena_mode or (fast_flat and _crowd_lod_tier >= 2 and not surface_y_sampler.is_valid()):
		mi.position = Overlay.sim_to_3d(c2, yc + 0.08)
		var fwd_f := Vector3(sin(yaw_rad), 0.0, cos(yaw_rad))
		var right_f := Vector3(cos(yaw_rad), 0.0, -sin(yaw_rad))
		mi.basis = Basis(right_f * sc.x, Vector3.UP * sc.y, fwd_f * sc.z)
		return
	var d_s: float = 0.75
	var yx1: float = _surf_y(c2 + Vector2(d_s, 0.0))
	var yx0: float = _surf_y(c2 - Vector2(d_s, 0.0))
	var yz1: float = _surf_y(c2 + Vector2(0.0, d_s))
	var yz0: float = _surf_y(c2 - Vector2(0.0, d_s))
	var nrm := Vector3(-(yx1 - yx0) / (2.0 * d_s), 1.0, -(yz1 - yz0) / (2.0 * d_s)).normalized()
	var slope_t: float = clampf(1.0 - nrm.y, 0.0, 1.0)
	mi.position = Overlay.sim_to_3d(c2, yc + (0.14 if slope_t > 0.08 else 0.065))
	var fwd := Vector3(sin(yaw_rad), 0.0, cos(yaw_rad))
	var right_v: Vector3 = nrm.cross(fwd)
	if right_v.length_squared() < 0.001:
		right_v = Vector3.RIGHT
	right_v = right_v.normalized()
	var fwd_s: Vector3 = right_v.cross(nrm).normalized()
	mi.basis = Basis(right_v * sc.x, nrm * sc.y, fwd_s * sc.z)


func _sync_heal_zones_3d(sim) -> void:
	## Depth-tested 3D Emerald-Gold Sacred Heal Zones (characters walk ABOVE the floor circle, zero 2D overlap!)
	var seen_z: Dictionary = {}
	var hz_cap: int = 3 if (mobile_cool_vfx or _crowd_lod_tier >= 2) else 10
	for hi in range(sim.heal_zones.size()):
		var hz: Dictionary = sim.heal_zones[hi]
		var hp: Vector2 = hz["pos"] as Vector2
		var hr: float = float(hz.get("radius", 3.8))
		var hlife: float = float(hz.get("life", 1.0))
		var hmax: float = maxf(0.1, float(hz.get("max_life", 4.0)))
		var hkey: String = str(hz.get("zid", "%d_%.2f_%.2f" % [hi, hp.x, hp.y]))
		if not _heal_zones_3d.has(hkey) and _heal_zones_3d.size() >= hz_cap:
			continue
		seen_z[hkey] = true
		if not _heal_zones_3d.has(hkey):
			var zroot := Node3D.new()
			zroot.position = Overlay.sim_to_3d(hp, _surf_y(hp))
			add_child(zroot)
			var c_em: Color = hz.get("col", Color(0.24, 0.96, 0.56)) as Color
			var c_gd: Color = c_em.lightened(0.55)
			var sm_in := _make_ring_mat(c_em, c_gd, 7.0)
			var q_in := _make_ground_quad(hr * 1.98, sm_in, 0.08)
			zroot.add_child(q_in)
			var sm_out := _make_ring_mat(c_em, c_gd, 0.0)
			var q_out := _make_ground_quad(hr * 2.02, sm_out, 0.10)
			zroot.add_child(q_out)
			var rise_rings: Array[Dictionary] = []
			for ri in range(0 if mobile_cool_vfx else 2):
				var tm: TorusMesh = _cached_torus(hr * (0.46 + float(ri) * 0.24), hr * (0.46 + float(ri) * 0.24) + 0.055, 24, 6)
				var rmat := StandardMaterial3D.new()
				rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				rmat.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
				rmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
				rmat.albedo_color = Color(c_gd.r, c_gd.g, c_gd.b, 0.0)
				var rmi := MeshInstance3D.new()
				rmi.mesh = tm; rmi.material_override = rmat
				rmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				zroot.add_child(rmi)
				rise_rings.append({"node": rmi, "mat": rmat, "idx": ri, "col": c_em if ri == 0 else c_gd})
			_heal_zones_3d[hkey] = {"root": zroot, "sm_in": sm_in, "sm_out": sm_out, "q_in": q_in, "q_out": q_out, "rise_rings": rise_rings}
		var ze: Dictionary = _heal_zones_3d[hkey]
		var el: float = hmax - hlife
		var zp: float = 0.78
		if el < 0.22:
			zp = lerpf(0.96, 0.78, el / 0.22)
		elif hlife < 0.48:
			zp = lerpf(0.78, 1.00, 1.0 - hlife / 0.48)
		(ze["sm_in"] as ShaderMaterial).set_shader_parameter("prog", zp)
		(ze["sm_out"] as ShaderMaterial).set_shader_parameter("prog", zp)
		(ze["q_in"] as Node3D).rotation.y = el * 0.52
		(ze["q_out"] as Node3D).rotation.y = -el * 0.34
		var env_z: float = clampf(el / 0.22, 0.0, 1.0) * clampf(hlife / 0.48, 0.0, 1.0)
		for rr in ze["rise_rings"]:
			var rn: Node3D = rr["node"] as Node3D
			var cyc: float = fposmod(el * 0.65 + float(rr["idx"]) * 0.5, 1.0)
			rn.position.y = 0.14 + cyc * 1.35
			var sc_r: float = lerpf(0.92, 1.08, cyc)
			rn.scale = Vector3(sc_r, 1.0, sc_r)
			var rc: Color = rr["col"] as Color
			(rr["mat"] as StandardMaterial3D).albedo_color = Color(rc.r, rc.g, rc.b, sin(cyc * PI) * 0.24 * env_z)

	for old_zk in _heal_zones_3d.keys():
		if not seen_z.has(old_zk):
			var znd: Node3D = _heal_zones_3d[old_zk].get("root") as Node3D
			if znd != null and is_instance_valid(znd):
				znd.queue_free()
			_heal_zones_3d.erase(old_zk)


func _sync_hook_scythes_3d(sim) -> void:
	## Keeps each active Scythe Q `hook` projectile rendered as the character's REAL 3D Scythe spinning at the tip of the chain!
	var seen_h: Dictionary = {}
	for pi in range(sim.projectiles.size()):
		var pr: Dictionary = sim.projectiles[pi]
		if str(pr.get("kind", "")) != "hook":
			continue
		var is_m: bool = bool(pr.get("is_mech", false))
		var hkey: String = "%d_%d_%s" % [int(pr.get("owner_uid", -1)), int(pr.get("pid", pi)), "m" if is_m else "h"]
		seen_h[hkey] = true
		if not _hook_scythes.has(hkey):
			var sc_root: Node3D = _acquire_thrown_scythe(is_m)
			add_child(sc_root)
			_hook_scythes[hkey] = {"root": sc_root, "is_mech": is_m, "spin_p": sc_root.get_node_or_null("SpinPivot")}
		var he: Dictionary = _hook_scythes[hkey]
		var sroot: Node3D = he["root"] as Node3D
		var p_tile: Vector2 = pr.get("pos", Vector2.ZERO) as Vector2
		var d2: Vector2 = (pr.get("dir", Vector2.RIGHT) as Vector2).normalized()
		var my: float = float(pr.get("muzzle_y", 0.72 if is_m else 0.52))
		var trav: float = float(pr.get("traveled", 0.0))
		sroot.position = Overlay.sim_to_3d(p_tile, _surf_y(p_tile) + my)
		sroot.rotation.y = -d2.angle() + PI * 0.5
		var sp_p: Node3D = he.get("spin_p") as Node3D
		if sp_p != null and is_instance_valid(sp_p):
			# Crisp spinning reaper scythe hurtling outward at the end of the chain!
			sp_p.rotation.y = trav * 4.8
	for old_hk in _hook_scythes.keys():
		if not seen_h.has(old_hk):
			var old_he: Dictionary = _hook_scythes[old_hk] as Dictionary
			var hnd: Node3D = old_he.get("root") as Node3D
			if hnd != null and is_instance_valid(hnd):
				_release_thrown_scythe(hnd, bool(old_he.get("is_mech", false)))
			_hook_scythes.erase(old_hk)


func _spawn_crescent_slash_3d(fx: Dictionary) -> Dictionary:
	## Sheet 1 Top-Right: Single sleek slender translucent glowing crescent slash (ZERO spikes, ZERO clutter!)
	var root := Node3D.new()
	var pos2: Vector2 = fx["pos"] as Vector2
	var y_h: float = float(fx.get("y", 0.44))
	var ang: float = float(fx.get("ang", 0.0))
	var rad: float = float(fx.get("radius", 3.2))
	var w_id: String = str(fx.get("w_id", "cutlass"))
	var is_m: bool = bool(fx.get("is_mech", false))
	var arc_rad: float = deg_to_rad(float(fx.get("arc_deg", 118.0)))

	root.position = Overlay.sim_to_3d(pos2, _surf_y(pos2))
	root.rotation.y = -ang + PI * 0.5
	add_child(root)

	var c_glow := Color(0.96, 0.24, 0.36) # Cutlass Crimson-Ruby Anime Slash!
	var c_core := Color(1.00, 0.96, 0.92)
	if w_id == "brass_hammer":
		c_glow = Color(1.00, 0.78, 0.22); c_core = Color(1.00, 0.98, 0.86)
	elif w_id == "harpoon":
		c_glow = Color(0.66, 0.36, 0.98); c_core = Color(0.46, 0.98, 0.94)
	elif is_m:
		c_glow = Color(0.28, 0.90, 1.00); c_core = Color(0.94, 1.00, 1.00)

	var sm_main := _make_ribbon_mat(c_glow, c_core, 0.88)
	var mi := MeshInstance3D.new()
	var mats_q: Array[ShaderMaterial] = [sm_main]
	var is_bot_q: bool = bool(fx.get("remote_bot", false))
	var dir_q := Vector2(cos(ang), sin(ang))
	if w_id == "brass_hammer":
		# Distinct Paladin Hammer Q: Vertical Overhead Golden Crush Shockwave + Forward Light Burst (100% distinct from Cutlass horizontal slash!)
		mi.mesh = _build_arc_ribbon_mesh(rad * 0.42, rad * 0.94, deg_to_rad(106.0), 18)
		mi.material_override = sm_main
		mi.position = Vector3(0.0, y_h + 0.42, rad * 0.24)
		mi.rotation = Vector3(0.0, 0.0, deg_to_rad(84.0)) # Crisp vertical overhead slam arc!
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		var b_hm := _make_beam_cross(0.55, rad * 0.92, c_glow, c_core, 0.0, false, 0.22)
		var b_hn: Node3D = b_hm["node"] as Node3D
		b_hn.rotation.x = PI * 0.5
		b_hn.position = Vector3(0.0, 0.26, rad * 0.48)
		root.add_child(b_hn)
		mats_q.append(b_hm["mat"] as ShaderMaterial)
		var sm_crk := _make_ring_mat(Color(1.00, 0.82, 0.24), Color(1.00, 0.96, 0.78), 1.0)
		mats_q.append(sm_crk)
		var q_crk := _make_ground_quad(rad * 1.42, sm_crk, 0.09)
		q_crk.position.z = rad * 0.52
		root.add_child(q_crk)
		_spawn_ground_scar(pos2 + dir_q * (rad * 0.56), -ang + PI * 0.5, rad * 1.35, rad * 1.35, Color(1.0, 0.78, 0.22), 2.2, 2.0)
		if not is_bot_q:
			_burst_gpu_sparks(Overlay.sim_to_3d(pos2 + dir_q * (rad * 0.56), _surf_y(pos2) + 0.28), Color(1.0, 0.88, 0.34), Color.WHITE, 12, 4.4, 3.6, 0.26, 7.0)
	else:
		# Upgraded Ink-Edged Anime Razor Crescent (vivid crimson body + dark ink edge + pure-white leading razor blade!)
		sm_main.set_shader_parameter("intensity", 1.06)
		mi.mesh = _build_arc_ribbon_mesh(rad * 0.50, rad * 1.04, arc_rad, 24)
		mi.material_override = sm_main
		mi.position.y = y_h
		mi.rotation.z = -0.05
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		var sm_razor := _make_ribbon_mat(Color(1.0, 0.98, 0.94), c_glow, 0.96)
		mats_q.append(sm_razor)
		var mi_r := MeshInstance3D.new()
		mi_r.mesh = _build_arc_ribbon_mesh(rad * 0.82, rad * 1.05, arc_rad * 0.94, 20)
		mi_r.material_override = sm_razor
		mi_r.position.y = y_h + 0.07
		mi_r.rotation.z = -0.04
		mi_r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi_r)
		var sm_sub := _make_ribbon_mat(Color(0.24, 0.02, 0.06), c_glow, 0.78)
		mats_q.append(sm_sub)
		var mi2 := MeshInstance3D.new()
		mi2.mesh = _build_arc_ribbon_mesh(rad * 0.42, rad * 0.76, arc_rad * 0.86, 18)
		mi2.material_override = sm_sub
		mi2.position.y = y_h + 0.14
		mi2.rotation.z = 0.08
		mi2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi2)
		_spawn_ground_scar(pos2 + dir_q * (rad * 0.52), -ang + PI * 0.5, rad * 0.60, rad * 1.12, c_glow, 1.8, 1.0)
		if not is_bot_q:
			_burst_gpu_sparks(Overlay.sim_to_3d(pos2 + dir_q * (rad * 0.55), _surf_y(pos2) + 0.45), c_glow, Color(1.0, 0.84, 0.32), 12, 5.2, 2.4, 0.24, 7.5)
	return {"root": root, "kind": "crescent_q", "mats": mats_q, "slash_node": mi}


func _spawn_normal_slash_3d(fx: Dictionary) -> Dictionary:
	## 10/10 Clean Eye-Friendly 3D Dark-Core + Neon-Rim Normal 3-Hit Combo Slashes!
	## - Hit 1 & 2: Single sleek tilted brushstroke ribbon (+22 deg -> -20 deg reverse), zero floor clutter!
	## - Hit 3 Finisher: Signature weapon payoff (Cutlass X-Cross, Hammer Golden Slam + Crack, Scythe Wide Twin-Crescent)!
	var root := Node3D.new()
	var pos2: Vector2 = fx["pos"] as Vector2
	var y_h: float = float(fx.get("y", 0.48))
	var ang: float = float(fx.get("ang", 0.0))
	var rad: float = maxf(1.25, float(fx.get("radius", 1.65)))
	var w_id: String = str(fx.get("w_id", "cutlass"))
	var step: int = clampi(int(fx.get("step", 1)), 1, 3)
	var is_m: bool = bool(fx.get("is_mech", false))
	var is_bot: bool = bool(fx.get("remote_bot", false))

	root.position = Overlay.sim_to_3d(pos2, _surf_y(pos2))
	root.rotation.y = -ang + PI * 0.5
	add_child(root)

	var c_glow := Color(0.94, 0.24, 0.36) # Cutlass Crimson-Ruby
	var c_core := Color(1.00, 0.95, 0.86)
	if w_id == "brass_hammer":
		c_glow = Color(1.00, 0.78, 0.24); c_core = Color(1.00, 0.98, 0.88)
	elif w_id == "harpoon":
		c_glow = Color(0.64, 0.36, 0.98); c_core = Color(0.46, 0.96, 0.94)
	if is_m:
		c_glow = Color(0.26, 0.90, 1.00); c_core = Color(0.95, 1.00, 1.00)

	var mats_n: Array[ShaderMaterial] = []
	var sweep_node := Node3D.new()
	sweep_node.position.y = y_h
	root.add_child(sweep_node)

	var arc_deg: float = (188.0 if w_id == "harpoon" else (142.0 if w_id == "cutlass" else 132.0)) if step == 3 else (128.0 if w_id == "harpoon" else 108.0)
	var arc_rad: float = deg_to_rad(arc_deg)
	var r_in_f: float = 0.62 if step == 3 else 0.68
	var intens: float = (0.84 if step == 3 else 0.74) * (0.68 if is_bot else 1.0)

	# Primary sleek Dark-Core brushstroke arc (alternates tilt & sweep direction on Hit 1 vs Hit 2!)
	var sm1 := _make_ribbon_mat(c_glow, c_core, intens)
	mats_n.append(sm1)
	var m1 := MeshInstance3D.new()
	m1.mesh = _build_arc_ribbon_mesh(rad * r_in_f, rad * 1.04, arc_rad, 18)
	m1.material_override = sm1
	if step == 1:
		m1.rotation.z = deg_to_rad(22.0)
	elif step == 2:
		m1.rotation.z = deg_to_rad(-20.0)
		m1.scale.x = -1.0 # Clean reverse backhand sweep!
	else:
		m1.rotation.z = deg_to_rad(24.0 if w_id == "cutlass" else (10.0 if w_id == "harpoon" else 6.0))
	m1.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sweep_node.add_child(m1)

	var dir_n := Vector2(cos(ang), sin(ang))
	var hit_pt: Vector2 = pos2 + dir_n * (rad * 0.78)
	if step == 3 and not is_bot:
		if w_id == "cutlass":
			# Signature Hit 3 X-Cross Twin Brushstroke Slash (crisp, airy, never blinds!)
			var sm2 := _make_ribbon_mat(Color(1.00, 0.74, 0.28) if not is_m else c_core, c_glow, 0.72)
			mats_n.append(sm2)
			var m2 := MeshInstance3D.new()
			m2.mesh = _build_arc_ribbon_mesh(rad * 0.58, rad * 1.00, deg_to_rad(136.0), 16)
			m2.material_override = sm2
			m2.rotation.z = deg_to_rad(-24.0)
			m2.scale.x = -1.0
			m2.position.y = 0.08
			m2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			sweep_node.add_child(m2)
			_spawn_ground_scar(hit_pt, -ang + PI * 0.5, rad * 0.46, rad * 0.88, c_glow, 1.25, 1.0)
			_burst_gpu_sparks(Overlay.sim_to_3d(hit_pt, _surf_y(hit_pt) + 0.42), c_glow, Color(1.0, 0.86, 0.34), 8, 4.6, 2.2, 0.22, 7.5)
		elif w_id == "brass_hammer":
			# Signature Hit 3 Paladin Golden Impact Ring + Subtle Molten Floor Crack!
			var sm_hr := _make_ring_mat(c_glow, c_core, 1.0)
			mats_n.append(sm_hr)
			var q_hr := _make_ground_quad(rad * 1.28, sm_hr, 0.09)
			q_hr.position.z = rad * 0.62
			root.add_child(q_hr)
			_spawn_ground_scar(hit_pt, randf() * TAU, rad * 1.15, rad * 1.15, Color(1.0, 0.70, 0.16), 1.45, 0.0)
			_burst_gpu_sparks(Overlay.sim_to_3d(hit_pt, _surf_y(hit_pt) + 0.20), c_glow, Color(0.32, 0.26, 0.22), 10, 4.0, 3.4, 0.26, 11.0)
		else:
			# Signature Hit 3 Reaper Wide Twin-Layer Crescent + Spirit Embers!
			var sm2h := _make_ribbon_mat(c_core, c_glow, 0.64)
			mats_n.append(sm2h)
			var m2h := MeshInstance3D.new()
			m2h.mesh = _build_arc_ribbon_mesh(rad * 0.46, rad * 0.84, deg_to_rad(176.0), 16)
			m2h.material_override = sm2h
			m2h.rotation.z = deg_to_rad(-12.0)
			m2h.position.y = 0.09
			m2h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			sweep_node.add_child(m2h)
			_spawn_ground_scar(hit_pt, -ang + PI * 0.5, rad * 0.50, rad * 0.92, c_glow, 1.25, 1.0)
			_burst_gpu_sparks(Overlay.sim_to_3d(hit_pt, _surf_y(hit_pt) + 0.40), c_core, c_glow, 8, 4.2, 2.5, 0.22, 6.5)
	elif not is_bot and _crowd_lod_tier < 2:
		# Subtle 4-spark directional gleam on Hit 1 & 2 (clean & crisp, ZERO screen clutter!)
		_burst_gpu_sparks(Overlay.sim_to_3d(hit_pt, _surf_y(hit_pt) + 0.40), c_glow, c_core, 4, 3.4, 1.7, 0.18, 8.0)

	return {"root": root, "kind": "normal_slash", "mats": mats_n, "sweep_node": sweep_node, "step": step}


func _spawn_skill_vfx_3d(sv: Dictionary) -> Dictionary:
	var vk: String = str(sv.get("kind", ""))
	var is_m: bool = bool(sv.get("is_mech", false))
	var col: Color = sv.get("col", Color(1.0, 0.84, 0.38)) as Color
	var rad: float = float(sv.get("radius", 2.8))
	var p_from: Vector2 = sv.get("from", sv.get("pos", Vector2(32.0, 32.0))) as Vector2
	var p_to: Vector2 = sv.get("to", p_from) as Vector2

	var root := Node3D.new()
	var base_ey: float = _surf_y(p_from)
	root.position = Overlay.sim_to_3d(p_from, base_ey)
	add_child(root)
	var mats: Array[ShaderMaterial] = []

	if vk == "whirlwind":
		## Cutlass E — Bold 3-Layer Ink-Edged Crimson-Ruby Razor Storm Blades (crystal-clear silhouette in 10v10!)
		var c1 := Color(0.24, 0.90, 1.00) if is_m else Color(0.96, 0.14, 0.28)
		var c2 := Color(0.92, 1.00, 1.00) if is_m else Color(1.00, 0.86, 0.44)
		var c3 := Color(0.46, 0.96, 1.00) if is_m else Color(0.84, 0.10, 0.24)
		var spin_pivot := Node3D.new()
		root.add_child(spin_pivot)
		var tilts: Array = [Vector3(0.22, 0.0, 0.16), Vector3(-0.20, 2.1, -0.15), Vector3(0.16, 4.2, -0.18)]
		var cols_r: Array = [c1, c2, c3]
		var heights: Array[float] = [0.42, 0.68, 0.94]
		for bi in range(3):
			var sm_b := _make_ribbon_mat(cols_r[bi] as Color, Color(1.0, 0.98, 0.94), 1.06 if bi < 2 else 0.90)
			mats.append(sm_b)
			var rib := MeshInstance3D.new()
			var r_b: float = rad * (0.88 + float(bi) * 0.07)
			rib.mesh = _build_arc_ribbon_mesh(r_b * 0.50, r_b * 1.04, 3.25, 22)
			rib.material_override = sm_b
			rib.position.y = heights[bi] * (1.18 if is_m else 1.0)
			rib.rotation = tilts[bi] as Vector3
			rib.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			spin_pivot.add_child(rib)
		var sm_w := _make_ring_mat(c1, c2, 0.0)
		mats.append(sm_w)
		root.add_child(_make_ground_quad(rad * 2.08, sm_w, 0.09))
		if not bool(sv.get("remote_bot", false)):
			_burst_gpu_sparks(Overlay.sim_to_3d(p_from, base_ey + 0.52), c1, Color(1.0, 0.82, 0.32), 14, 5.5, 2.6, 0.26, 7.0)
		return {"root": root, "kind": vk, "mats": mats, "spin_pivot": spin_pivot, "owner_uid": int(sv.get("owner_uid", -1))}

	if vk == "earth_shatter":
		## Brass Hammer E — 10/10 Paladin Cataclysm Quake: Radiant Golden Sky Pillar + Molten Lava Ground Cracks + Flying Rock Chunks & Sparks!
		var dome: MeshInstance3D = null
		if not (mobile_cool_vfx and bool(sv.get("remote_bot", false))):
			var sm_dome := _make_dome_mat(Color(1.00, 0.82, 0.34), Color(1.00, 0.99, 0.90), 0.74)
			mats.append(sm_dome)
			dome = MeshInstance3D.new()
			dome.mesh = _mesh_unit_sphere
			dome.material_override = sm_dome
			dome.position.y = 0.0
			dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(dome)
		# Radiant Golden-White Sky Light Pillar (matches Panel 3 of Concept Sheet 1!)
		var pil_pk := _make_beam_cross(rad * 0.44, 6.2, Color(1.00, 0.78, 0.22), Color(1.00, 0.99, 0.90), 0.0, false, 0.15)
		var pil_n: Node3D = pil_pk["node"] as Node3D
		pil_n.position.y = 3.1
		root.add_child(pil_n)
		mats.append(pil_pk["mat"] as ShaderMaterial)

		var sm_ring := _make_ring_mat(Color(1.00, 0.84, 0.36), Color(1.00, 0.68, 0.22), 1.0)
		mats.append(sm_ring)
		var ring_mi := _make_ground_quad(rad * 1.98, sm_ring, 0.09)
		root.add_child(ring_mi)
		# Persistent 2.4s Paladin Radiant Judgment Sunburst Halo (mode 2.0 — ZERO spiderweb crack!)
		_spawn_ground_scar(p_from, randf() * TAU, rad * 2.05, rad * 2.05, Color(1.00, 0.78, 0.24), 2.4, 2.0)
		_burst_gpu_sparks(Overlay.sim_to_3d(p_from, base_ey + 0.28), Color(1.00, 0.90, 0.36), Color.WHITE, 18, 4.4, 4.2, 0.26, 4.5)

		# 4 Sleek Outward-Radiating Golden Brushstroke Energy Rays (100% shader-driven, zero low-poly cones!)
		var pebbles: Array[Dictionary] = []
		if not is_lite_vfx():
			for ri_g in range(4):
				var ga: float = float(ri_g) * (PI * 0.5) + 0.38
				var ray_pk := _make_beam_cross(0.32, rad * 0.95, Color(1.00, 0.80, 0.24), Color(1.00, 0.99, 0.90), 0.0, false, 0.14)
				var rn_g: Node3D = ray_pk["node"] as Node3D
				rn_g.rotation = Vector3(PI * 0.5, ga, 0.0)
				rn_g.position = Vector3(sin(ga) * rad * 0.42, 0.24, cos(ga) * rad * 0.42)
				root.add_child(rn_g)
				mats.append(ray_pk["mat"] as ShaderMaterial)
		return {"root": root, "kind": vk, "mats": mats, "dome": dome, "ring_mi": ring_mi, "pebbles": pebbles, "base_rad": rad}

	if vk == "tomb_seal":
		## Harpoon/Scythe E — Slender Violet-Cyan 6-Point Hexagram + 6 Translucent Rising Spirit Light Beams (ZERO solid cone spikes!) + Scythe Cleave!
		var c_main := Color(0.46, 0.96, 1.00)
		var c_acc := Color(0.66, 0.38, 1.00) if not is_m else Color(0.30, 0.78, 1.00)
		var sm_seal := _make_ring_mat(c_main, c_acc, 2.0)
		mats.append(sm_seal)
		var seal_mi := _make_ground_quad(rad * 1.98, sm_seal, 0.09)
		root.add_child(seal_mi)

		# 6 Translucent Rising Spirit Light Pillars around the Hexagram vertices (zero clunky CylinderMesh cones!)
		if not is_lite_vfx():
			for si_t in range(6):
				var sa_t: float = float(si_t) * (TAU / 6.0)
				var sp_pk := _make_beam_cross(0.24, 1.65, c_acc, c_main, 0.03, false, 0.16)
				var sp_n: Node3D = sp_pk["node"] as Node3D
				sp_n.position = Vector3(cos(sa_t) * rad * 0.84, 0.88, sin(sa_t) * rad * 0.84)
				root.add_child(sp_n)
				mats.append(sp_pk["mat"] as ShaderMaterial)

		for fi in range(4):
			var fa: float = float(fi) * (PI * 0.5)
			var f_holder := Node3D.new()
			f_holder.position = Vector3(cos(fa) * rad * 0.84, 0.0, sin(fa) * rad * 0.84)
			var sm_f := ShaderMaterial.new()
			sm_f.shader = _sh_min_flame
			sm_f.set_shader_parameter("col_outer", c_acc)
			sm_f.set_shader_parameter("col_inner", c_main)
			sm_f.set_shader_parameter("seed_f", float(fi) * 1.7)
			sm_f.set_shader_parameter("prog", 0.0)
			mats.append(sm_f)
			var fh: float = 1.48 if is_m else 1.25
			for ci_p in range(2):
				var fmi := MeshInstance3D.new()
				var qf := QuadMesh.new()
				qf.size = Vector2(0.56, fh)
				fmi.mesh = qf
				fmi.material_override = sm_f
				fmi.position.y = fh * 0.5 + 0.05
				fmi.rotation.y = fa + float(ci_p) * (PI * 0.5)
				fmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				f_holder.add_child(fmi)
			root.add_child(f_holder)
		# Curved 3D Reaper Scythe Reap Crescent slicing cleanly down into the Tomb Seal center!
		var sm_reap := _make_ribbon_mat(c_acc, c_main, 0.90)
		mats.append(sm_reap)
		var reap_mi := MeshInstance3D.new()
		reap_mi.mesh = _build_arc_ribbon_mesh(rad * 0.42, rad * 0.94, 2.55, 20)
		reap_mi.material_override = sm_reap
		reap_mi.position.y = 0.72
		reap_mi.rotation = Vector3(0.52, 0.4, -0.35)
		reap_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(reap_mi)
		# Crisp pure 6-point purple hexagram seal (spiderweb crack removed for razor-clean readability!)
		_burst_gpu_sparks(Overlay.sim_to_3d(p_from, base_ey + 0.32), c_main, c_acc, 14, 4.0, 3.6, 0.28, 6.5)
		return {"root": root, "kind": vk, "mats": mats, "seal_mi": seal_mi, "reap_mi": reap_mi}

	if vk == "sonic_shot":
		## 10/10 SNIPER RIFLE "SILVER RAILSHOT" (Single Piercing Dark-Edged Cyan/White Railgun + Anime Muzzle Flash + 3 Sonic Boom Rings + Ground Scorch!)
		## & Clean Slim Sniper Tracer for Normal Attacks (`not is_railshot and arc_deg <= 20.0`)!
		var d2: Vector2 = (sv.get("dir", Vector2.RIGHT) as Vector2).normalized()
		var my: float = float(sv.get("muzzle_y", 0.76 if is_m else 0.54))
		var shot_len: float = maxf(2.2, p_from.distance_to(p_to))
		var arc_deg: float = float(sv.get("arc_deg", 0.0))
		var is_rail: bool = bool(sv.get("is_railshot", false)) or (arc_deg > 20.0)
		root.position = Overlay.sim_to_3d(p_from, base_ey + my)
		root.rotation.y = -d2.angle() + PI * 0.5

		var c_beam: Color = Color(0.24, 0.94, 1.00) if is_m else Color(0.32, 0.90, 1.00)
		var c_core: Color = Color.WHITE
		var beam_w: float = (0.42 if is_m else 0.34) if is_rail else (0.15 if is_m else 0.11)
		var beam_pk := _make_beam_cross(beam_w, shot_len, c_beam if is_rail else Color(1.00, 0.88, 0.52), c_core, 0.0, false, 0.72 if is_rail else 0.35)
		var b_node: Node3D = beam_pk["node"] as Node3D
		b_node.rotation.x = PI * 0.5
		b_node.position.z = shot_len * 0.5
		root.add_child(b_node)
		mats.append(beam_pk["mat"] as ShaderMaterial)

		# Anime Starburst Muzzle Flash at Gun Barrel Tip (crossed horizontal+vertical quads so it pops crisp from ALL 360° camera angles!)
		var sm_mz := ShaderMaterial.new()
		sm_mz.shader = _sh_muzzle_flash
		if _tex_muzzle_rail != null:
			sm_mz.set_shader_parameter("tex_muzzle", _tex_muzzle_rail)
		sm_mz.set_shader_parameter("col_glow", c_beam if is_rail else Color(1.00, 0.82, 0.34))
		sm_mz.set_shader_parameter("prog", 0.0)
		sm_mz.set_shader_parameter("intensity", 1.25 if is_rail else 0.90)
		mats.append(sm_mz)
		var mz_sz: float = (1.55 if is_m else 1.25) if is_rail else 0.52
		for mqi in range(2):
			var mz_mi := MeshInstance3D.new()
			mz_mi.mesh = _mesh_unit_quad
			mz_mi.scale = Vector3(mz_sz, mz_sz, 1.0)
			mz_mi.position.z = 0.16
			mz_mi.rotation.x = 0.0 if mqi == 0 else PI * 0.5
			mz_mi.material_override = sm_mz
			mz_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(mz_mi)

		var rings: Array[Dictionary] = []
		if is_rail:
			# 3 Concentric Sonic Boom Shockwave Rings expanding along the piercing rail path!
			for ri in range(3):
				var sm_mr := _make_ring_mat(Color(0.32, 0.96, 1.00), Color(0.06, 0.14, 0.30), 0.0)
				mats.append(sm_mr)
				var rmi := MeshInstance3D.new()
				var qm := QuadMesh.new()
				var r_sz: float = 0.92 + float(ri) * 0.24
				qm.size = Vector2(r_sz, r_sz)
				rmi.mesh = qm
				rmi.material_override = sm_mr
				rmi.position.z = shot_len * (0.18 + float(ri) * 0.26)
				rmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				root.add_child(rmi)
				rings.append({"node": rmi, "z0": rmi.position.z, "idx": ri})
			# Ground scorch streak + GPU MultiMesh cyan-white rail sparks!
			var mid_rail: Vector2 = p_from.lerp(p_to, 0.5)
			_spawn_ground_scar(mid_rail, -d2.angle() + PI * 0.5, 0.85, shot_len * 0.96, Color(0.24, 0.92, 1.0), 2.3, 1.0)
			_burst_gpu_sparks(Overlay.sim_to_3d(p_to, base_ey + my), Color(0.32, 0.96, 1.0), Color.WHITE, 14, 5.4, 2.8, 0.26, 7.5)
		else:
			if not bool(sv.get("remote_bot", false)):
				_burst_gpu_sparks(Overlay.sim_to_3d(p_to, base_ey + my), Color(1.0, 0.86, 0.42), Color.WHITE, 4, 3.6, 1.8, 0.18, 8.0)
		return {"root": root, "kind": vk, "mats": mats, "rings": rings}

	if vk == "muzzle_flash":
		## Clean 3D Normal Attack Muzzle Starburst (Rifle) & Arcane Cast Ring (Staff) — Hit 3 / Crit gets signature payoff!
		var d2_m: Vector2 = (p_to - p_from).normalized() if p_from.distance_squared_to(p_to) > 0.001 else Vector2.RIGHT
		var my_m: float = float(sv.get("muzzle_y", 0.72 if is_m else 0.52))
		var w_mf: String = str(sv.get("w_id", "steam_rifle"))
		var step_m: int = clampi(int(sv.get("step", 1)), 1, 3)
		var is_cr_m: bool = bool(sv.get("is_crit", false))
		var is_hi: bool = (step_m == 3 or is_cr_m)
		root.position = Overlay.sim_to_3d(p_from, base_ey + my_m)
		root.rotation.y = -d2_m.angle() + PI * 0.5
		if w_mf == "tide_staff" and not is_m:
			var c_st := Color(0.76, 0.42, 1.00) if not is_hi else Color(0.42, 0.96, 1.00)
			var sm_sr := _make_ring_mat(c_st, Color(1.0, 0.96, 1.0), 4.0)
			mats.append(sm_sr)
			var q_sr := MeshInstance3D.new()
			q_sr.mesh = _mesh_unit_quad
			var sz_sr: float = 0.92 if is_hi else 0.54
			q_sr.scale = Vector3(sz_sr, sz_sr, 1.0)
			q_sr.set_meta("_base_sz", sz_sr)
			q_sr.position.z = 0.12
			q_sr.material_override = sm_sr
			q_sr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(q_sr)
			if is_hi and _crowd_lod_tier < 2:
				_burst_gpu_sparks(Overlay.sim_to_3d(p_from, base_ey + my_m), c_st, Color(0.95, 0.98, 1.0), 6, 3.2, 1.6, 0.18, 4.5)
			return {"root": root, "kind": vk, "mats": mats, "flash_node": q_sr}
		else:
			var c_rf := Color(0.32, 0.96, 1.00) if (is_m or is_hi) else Color(1.00, 0.86, 0.42)
			var sm_rf := ShaderMaterial.new()
			sm_rf.shader = _sh_muzzle_flash
			if _tex_muzzle_rail != null:
				sm_rf.set_shader_parameter("tex_muzzle", _tex_muzzle_rail)
			sm_rf.set_shader_parameter("col_glow", c_rf)
			sm_rf.set_shader_parameter("prog", 0.0)
			sm_rf.set_shader_parameter("intensity", 1.05 if is_hi else 0.78)
			mats.append(sm_rf)
			var f_sz: float = 0.84 if is_hi else 0.46
			var f_hold := Node3D.new()
			for mqi in range(2):
				var fmi := MeshInstance3D.new()
				fmi.mesh = _mesh_unit_quad
				fmi.scale = Vector3(f_sz, f_sz, 1.0)
				fmi.position.z = 0.10
				fmi.rotation.x = 0.0 if mqi == 0 else PI * 0.5
				fmi.material_override = sm_rf
				fmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				f_hold.add_child(fmi)
			root.add_child(f_hold)
			var s_ring: MeshInstance3D = null
			if is_hi:
				var sm_s1 := _make_ring_mat(c_rf, Color(0.06, 0.14, 0.30), 0.0)
				mats.append(sm_s1)
				s_ring = MeshInstance3D.new()
				s_ring.mesh = _mesh_unit_quad
				s_ring.scale = Vector3(0.76, 0.76, 1.0)
				s_ring.set_meta("_base_sz", 0.76)
				s_ring.position.z = 0.55
				s_ring.material_override = sm_s1
				s_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				root.add_child(s_ring)
				if _crowd_lod_tier < 2:
					_burst_gpu_sparks(Overlay.sim_to_3d(p_from, base_ey + my_m), c_rf, Color.WHITE, 6, 4.0, 1.8, 0.18, 7.5)
			return {"root": root, "kind": vk, "mats": mats, "flash_node": f_hold, "sonic_ring": s_ring}

	if vk == "grenade_lob":
		## Rifle Shift / Mech E: Lobbed 3D Rune Grenade / Plasma Bomb arcing cleanly from caster -> Explosion + Lingering Slow Rune Field!
		var f_dur: float = maxf(0.14, float(sv.get("flight_dur", 0.34)))
		var z_dur: float = maxf(0.80, float(sv.get("zone_dur", 3.20)))
		var my: float = float(sv.get("muzzle_y", 0.78 if is_m else 0.56))
		var from3: Vector3 = Overlay.sim_to_3d(p_from, base_ey + my)
		var to3: Vector3 = Overlay.sim_to_3d(p_to, _surf_y(p_to, base_ey) + 0.14)
		root.position = Vector3.ZERO
		var c_glow: Color = Color(0.32, 0.96, 1.00) if is_m else Color(1.00, 0.74, 0.26)
		var c_zone: Color = Color(0.24, 0.92, 1.00)
		var c_acc: Color = Color(0.94, 1.00, 1.00)

		# 1. Real 3D Spinning Rune Grenade / Plasma Capsule Mesh (cached static Materials -> ZERO Metal material churn!)
		var bomb := Node3D.new()
		bomb.position = from3
		var b_sc: float = 1.48 if is_m else 1.28
		var body_mi := MeshInstance3D.new()
		body_mi.mesh = _cached_sphere(0.22 * b_sc, 0.44 * b_sc, 12, 6)
		var body_mat: StandardMaterial3D = _get_cached_lit_emissive_mat(Color(0.18, 0.24, 0.34) if is_m else Color(0.22, 0.20, 0.26), c_glow * 0.45, 1.0, 0.55, 0.35)
		body_mi.material_override = body_mat
		body_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bomb.add_child(body_mi)

		var band_mi := MeshInstance3D.new()
		band_mi.mesh = _cached_cyl(0.245 * b_sc, 0.245 * b_sc, 0.085 * b_sc, 10)
		band_mi.material_override = _get_cached_unshaded_mat(c_glow, false)
		band_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bomb.add_child(band_mi)

		var cap_mi := MeshInstance3D.new()
		cap_mi.mesh = _cached_cyl(0.08 * b_sc, 0.11 * b_sc, 0.14 * b_sc, 8)
		cap_mi.position.y = 0.23 * b_sc
		cap_mi.material_override = body_mat
		cap_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bomb.add_child(cap_mi)

		var halo_mi := MeshInstance3D.new()
		halo_mi.mesh = _cached_sphere(0.36 * b_sc, 0.72 * b_sc, 10, 6)
		halo_mi.material_override = _get_cached_unshaded_mat(Color(c_glow.r, c_glow.g, c_glow.b, 0.34), true)
		halo_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bomb.add_child(halo_mi)
		root.add_child(bomb)

		# 2. 7 Luminous Parabolic Trail Motes using cached shared materials!
		var trail_dots: Array[MeshInstance3D] = []
		var dot_mesh: SphereMesh = _cached_sphere(0.095 * b_sc, 0.19 * b_sc, 8, 4)
		for ti in range(7):
			var td := MeshInstance3D.new()
			td.mesh = dot_mesh
			var ta: float = clampf(0.84 - float(ti) * 0.10, 0.16, 0.84)
			td.material_override = _get_cached_unshaded_mat(Color(c_acc.r, c_acc.g, c_acc.b, ta), true)
			var ts: float = clampf(1.0 - float(ti) * 0.11, 0.28, 1.0)
			td.scale = Vector3(ts, ts, ts)
			td.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(td)
			trail_dots.append(td)

		# 3. Subtle landing preview ring during arc flight (strictly anchored to target surface elevation to3.y!)
		var pre_mat := _make_ring_mat(c_glow, c_acc, 0.0)
		var pre_ring := _make_ground_quad(rad * 1.98, pre_mat, to3.y - 0.04)
		pre_ring.position.x = to3.x; pre_ring.position.z = to3.z
		root.add_child(pre_ring)

		# 4. Post-Impact High-Visibility Rotating Cyan Cyber-Rune Slow Field (anchored to 4m/8m cliff elevation!)
		var zone_holder := Node3D.new()
		zone_holder.position = Vector3(to3.x, to3.y - 0.14, to3.z)
		zone_holder.visible = false
		var zone_mats: Array[ShaderMaterial] = []
		var sm_seal := _make_ring_mat(c_zone, c_acc, 9.0)
		zone_mats.append(sm_seal)
		var seal_mi := _make_ground_quad(rad * 2.04, sm_seal, 0.10)
		zone_holder.add_child(seal_mi)
		var sm_outer := _make_ring_mat(Color(0.18, 0.86, 1.00), c_glow, 0.0)
		zone_mats.append(sm_outer)
		var outer_mi := _make_ground_quad(rad * 2.08, sm_outer, 0.12)
		zone_holder.add_child(outer_mi)
		root.add_child(zone_holder)

		# 5. Bold 3D Starburst Plasma Detonation Flash + GPU Sparks (1.45x larger!)
		var sm_gb := ShaderMaterial.new()
		sm_gb.shader = _sh_muzzle_flash
		if _tex_muzzle_rail != null:
			sm_gb.set_shader_parameter("tex_muzzle", _tex_muzzle_rail)
		sm_gb.set_shader_parameter("col_glow", c_glow)
		sm_gb.set_shader_parameter("prog", 0.0)
		sm_gb.set_shader_parameter("intensity", 1.38)
		var burst_fl := MeshInstance3D.new()
		burst_fl.mesh = _mesh_unit_quad
		burst_fl.scale = Vector3(rad * 1.52, rad * 1.52, 1.0)
		burst_fl.position.y = 0.62
		burst_fl.material_override = sm_gb
		burst_fl.visible = false
		burst_fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		zone_holder.add_child(burst_fl)

		var arc_h: float = 2.35 + from3.distance_to(to3) * 0.14
		return {
			"root": root, "kind": vk, "mats": [],
			"bomb": bomb, "trail_dots": trail_dots, "pre_ring": pre_ring, "pre_mat": pre_mat,
			"zone_holder": zone_holder, "zone_mats": zone_mats, "seal_mi": seal_mi, "outer_mi": outer_mi,
			"burst_fl": burst_fl, "burst_mat": sm_gb, "det_fired": false, "det_col": c_glow,
			"from3": from3, "to3": to3, "arc_h": arc_h,
			"flight_dur": f_dur, "zone_dur": z_dur,
		}

	if vk == "bullet_rain":
		## Rifle Shift / Mech E: Silver-Rune Bullet Rain / Plasma Sky Barrage + Lingering Slow Rune Field (Wave-Shared Mats + Pooled Rig!)
		var rain_dur: float = float(sv.get("rain_dur", 0.90))
		var zone_dur: float = maxf(1.0, float(sv.get("zone_dur", 3.20)))
		var c_zone: Color = Color(0.30, 0.94, 1.00) if is_m else Color(0.56, 0.88, 1.00)
		var c_acc: Color = Color(0.88, 1.00, 1.00) if is_m else Color(0.92, 0.96, 1.00)
		var c_streak: Color = Color(0.36, 0.96, 1.00) if is_m else Color(0.76, 0.94, 1.00)
		# Reuse pooled bullet_rain rig strictly for local casts (never let remote/bot dimmed rigs hijack or poison local pool!)
		var is_local_br: bool = (not bool(sv.get("remote_mirror", false))) and (int(sv.get("owner_uid", 0)) == 0)
		if is_local_br and not _bullet_rain_pool.is_empty():
			var rec: Dictionary = _bullet_rain_pool.pop_back() as Dictionary
			var rec_root: Node3D = rec.get("root") as Node3D
			if rec_root != null and is_instance_valid(rec_root):
				rec_root.position = root.position
				root.queue_free()
				rec_root.rotation = Vector3.ZERO
				rec_root.visible = true
				rec["zone_dur"] = zone_dur
				rec["rain_dur"] = rain_dur
				# Exact _sh_min_ring uniforms: col_main, col_acc, intensity (NOT col_core/col_glow/opacity_mult!)
				var rec_zm: Array = rec["zone_mats"] as Array
				if rec_zm.size() >= 2:
					(rec_zm[0] as ShaderMaterial).set_shader_parameter("col_main", c_zone)
					(rec_zm[0] as ShaderMaterial).set_shader_parameter("col_acc", c_acc)
					(rec_zm[0] as ShaderMaterial).set_shader_parameter("intensity", 1.0)
					(rec_zm[1] as ShaderMaterial).set_shader_parameter("col_main", c_acc)
					(rec_zm[1] as ShaderMaterial).set_shader_parameter("col_acc", c_zone)
					(rec_zm[1] as ShaderMaterial).set_shader_parameter("intensity", 1.0)
				# Exact _sh_min_beam uniforms: col_outer, intensity
				for wm_s in (rec.get("wave_streak_mats", []) as Array):
					(wm_s as ShaderMaterial).set_shader_parameter("col_outer", c_streak)
					(wm_s as ShaderMaterial).set_shader_parameter("intensity", 1.0)
				for wm_p in (rec.get("wave_splash_mats", []) as Array):
					(wm_p as ShaderMaterial).set_shader_parameter("col_main", c_acc)
					(wm_p as ShaderMaterial).set_shader_parameter("col_acc", c_zone)
					(wm_p as ShaderMaterial).set_shader_parameter("intensity", 1.0)
				var base_r_rec: float = maxf(0.5, float(rec.get("base_rad", rad)))
				var r_sc_rec: float = rad / base_r_rec
				rec_root.scale = Vector3(r_sc_rec, 1.0, r_sc_rec)
				var rec_sts: Array = rec["streaks"] as Array
				var pw_sr: int = maxi(1, rec_sts.size() / 3)
				for si_r in range(rec_sts.size()):
					var st_r: Dictionary = rec_sts[si_r] as Dictionary
					(st_r["node"] as Node3D).visible = false
					st_r["t0"] = float(mini(2, si_r / pw_sr)) * (rain_dur * 0.34) + float(si_r % pw_sr) * 0.018
				var rec_sps: Array = rec["splashes"] as Array
				var pw_spr: int = maxi(1, rec_sps.size() / 3)
				for spi_r in range(rec_sps.size()):
					var sp_r: Dictionary = rec_sps[spi_r] as Dictionary
					(sp_r["node"] as Node3D).visible = false
					sp_r["t0"] = float(mini(2, spi_r / pw_spr)) * (rain_dur * 0.34) + 0.14 + float(spi_r % pw_spr) * 0.022
				return rec
		var zone_mats: Array[ShaderMaterial] = []
		# 1. Rotating Clockwork Time-Slow Gear Seal (pattern 9.0!)
		var sm_seal := _make_ring_mat(c_zone, c_acc, 9.0)
		zone_mats.append(sm_seal)
		var seal_mi := _make_ground_quad(rad * 2.02, sm_seal, 0.09)
		root.add_child(seal_mi)
		var sm_outer := _make_ring_mat(c_acc, c_zone, 0.0)
		zone_mats.append(sm_outer)
		var outer_mi := _make_ground_quad(rad * 2.06, sm_outer, 0.11)
		root.add_child(outer_mi)
		# 2. Share 1 ShaderMaterial per wave (3 streak mats + 3 splash mats = 6 mats instead of 42!)
		var lite_br: bool = is_lite_vfx()
		var n_streaks: int = 15 if lite_br else 24
		var per_wave_s: int = n_streaks / 3
		var wave_streak_mats: Array[ShaderMaterial] = []
		for _wi in range(3):
			var wsm := ShaderMaterial.new()
			wsm.shader = _sh_min_beam
			if _tex_lightning_branch != null:
				wsm.set_shader_parameter("tex_bolt", _tex_lightning_branch)
			wsm.set_shader_parameter("col_outer", c_streak)
			wsm.set_shader_parameter("col_core", Color.WHITE)
			wsm.set_shader_parameter("jag_amp", 0.0)
			wsm.set_shader_parameter("use_bolt_tex", 0.0)
			wsm.set_shader_parameter("dark_rim", 0.45)
			wsm.set_shader_parameter("prog", 0.0)
			wave_streak_mats.append(wsm)
		var streaks: Array[Dictionary] = []
		for si in range(n_streaks):
			var wave_i: int = mini(2, si / per_wave_s)
			var in_w: int = si % per_wave_s
			var ang_s: float = float(si) * 2.39996 + float(wave_i) * 0.45
			var dist_s: float = rad * (0.12 + 0.80 * sqrt(float(in_w + 1) / float(per_wave_s + 0.2)))
			var sx: float = cos(ang_s) * dist_s
			var sz: float = sin(ang_s) * dist_s
			var st_pk := _make_beam_cross(0.165 if is_m else 0.145, 2.35 if is_m else 2.15, c_streak, Color.WHITE, 0.0, false, 0.45, wave_streak_mats[wave_i])
			var sn: Node3D = st_pk["node"] as Node3D
			sn.position = Vector3(sx, 6.2, sz)
			sn.rotation.x = 0.22
			sn.visible = false
			root.add_child(sn)
			var t0: float = float(wave_i) * (rain_dur * 0.34) + float(in_w) * 0.022
			streaks.append({"node": sn, "mat": wave_streak_mats[wave_i], "wave_i": wave_i, "x": sx, "z": sz, "t0": t0, "dur": 0.38})
		# 3. Ground impact splash rings synced to the 3 rain waves (3 shared wave mats!)
		var n_splashes: int = 6 if lite_br else 9
		var per_wave_sp: int = n_splashes / 3
		var wave_splash_mats: Array[ShaderMaterial] = []
		for _wi2 in range(3):
			wave_splash_mats.append(_make_ring_mat(c_acc, c_zone, 0.0))
		var splashes: Array[Dictionary] = []
		for pi_s in range(n_splashes):
			var w_sp: int = mini(2, pi_s / per_wave_sp)
			var k_sp: int = pi_s % per_wave_sp
			var a_sp: float = float(pi_s) * 2.15 + 0.3
			var r_sp: float = rad * (0.20 + 0.62 * (float(k_sp) / maxf(1.0, float(per_wave_sp))))
			var sp_mi := _make_ground_quad(1.22 if is_m else 1.04, wave_splash_mats[w_sp], 0.13)
			sp_mi.position.x = cos(a_sp) * r_sp
			sp_mi.position.z = sin(a_sp) * r_sp
			sp_mi.visible = false
			root.add_child(sp_mi)
			var ts0: float = float(w_sp) * (rain_dur * 0.34) + 0.14 + float(k_sp) * 0.03
			splashes.append({"node": sp_mi, "mat": wave_splash_mats[w_sp], "wave_i": w_sp, "t0": ts0, "dur": 0.34})
		return {
			"root": root, "kind": vk, "mats": [], "zone_mats": zone_mats,
			"wave_streak_mats": wave_streak_mats, "wave_splash_mats": wave_splash_mats,
			"seal_mi": seal_mi, "outer_mi": outer_mi, "base_rad": rad,
			"streaks": streaks, "splashes": splashes, "zone_dur": zone_dur, "rain_dur": rain_dur,
			"remote_mirror": bool(sv.get("remote_mirror", false)),
		}

	if vk == "shockwave":
		## Sheet 2 Top-Right: 1 Smooth Airy Luminous Energy Orb + 1 Razor-Clean Thin Expanding Floor Ring (ZERO spikes/smoke!)
		var c_glow := Color(0.36, 0.92, 1.00) if is_m else Color(1.00, 0.72, 0.38)
		var c_core := Color(0.95, 1.00, 1.00) if is_m else Color(1.00, 0.96, 0.86)
		var sm_orb := ShaderMaterial.new()
		sm_orb.shader = _sh_min_orb_blast
		sm_orb.set_shader_parameter("col_glow", c_glow)
		sm_orb.set_shader_parameter("col_core", c_core)
		sm_orb.set_shader_parameter("prog", 0.0)
		mats.append(sm_orb)
		var orb := MeshInstance3D.new()
		orb.mesh = _mesh_unit_sphere
		orb.material_override = sm_orb
		orb.position.y = rad * 0.34
		orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(orb)

		var sm_r1 := _make_ring_mat(c_core, c_glow, 0.0)
		mats.append(sm_r1)
		var ring1 := _make_ground_quad(rad * 2.05, sm_r1, 0.09)
		root.add_child(ring1)
		return {"root": root, "kind": vk, "mats": mats, "orb": orb, "ring1": ring1, "base_rad": rad}

	if vk == "vortex":
		## Tide Staff Q — Swirling Nebula-Violet & Lunar-Cyan Black-Hole Funnel + Dark Core + 3 Inward-Suction Rings!
		var c_out := Color(0.34, 0.82, 1.00) if is_m else Color(0.62, 0.36, 1.00)
		var c_mid := Color(0.46, 0.96, 1.00)
		var sm_base := _make_ring_mat(c_mid, c_out, 4.0)
		mats.append(sm_base)
		root.add_child(_make_ground_quad(rad * 1.92, sm_base, 0.08))

		# Jet-black abyssal gravity singularity core + glowing Event Horizon accretion ring + Voronoi Dark-Core funnel!
		var core_orb := MeshInstance3D.new()
		core_orb.mesh = _cached_sphere(0.48, 0.96, 14, 8)
		var cmat := StandardMaterial3D.new()
		cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		cmat.albedo_color = Color(0.02, 0.01, 0.05)
		core_orb.material_override = cmat
		core_orb.position.y = 0.72
		core_orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var acc_ring := MeshInstance3D.new()
		var acc_m := StandardMaterial3D.new()
		acc_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		acc_m.albedo_color = c_mid
		acc_ring.mesh = _cached_torus(0.54, 0.62, 22, 6); acc_ring.material_override = acc_m
		acc_ring.rotation = Vector3(0.45, 0.0, 0.28)
		acc_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		core_orb.add_child(acc_ring)
		root.add_child(core_orb)

		var sm_fun := ShaderMaterial.new()
		sm_fun.shader = _sh_min_vortex
		if _tex_noise_voronoi != null:
			sm_fun.set_shader_parameter("tex_noise", _tex_noise_voronoi)
		sm_fun.set_shader_parameter("col_outer", c_out)
		sm_fun.set_shader_parameter("col_mid", c_mid)
		sm_fun.set_shader_parameter("prog", 0.0)
		mats.append(sm_fun)
		var funnel := MeshInstance3D.new()
		funnel.mesh = _mesh_funnel
		funnel.material_override = sm_fun
		funnel.scale = Vector3(rad * 0.64, 1.05 if is_m else 0.92, rad * 0.64)
		funnel.position.y = 0.12
		funnel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(funnel)
		_burst_gpu_sparks(Overlay.sim_to_3d(p_from, base_ey + 0.50), c_out, c_mid, 12, 3.8, 2.2, 0.24, 3.5)
		return {"root": root, "kind": vk, "mats": mats, "funnel": funnel}

	if vk == "lightning_strike":
		## Tide Staff E "CRIMSON THUNDER" — 10/10 3-Branch Forked Crimson-Red & Pure-White Textured Sky Lightning + Scorched Red Cracks!
		var c_main := Color(0.46, 0.94, 1.00) if is_m else Color(1.00, 0.22, 0.26)
		var c_acc := Color(0.34, 0.72, 1.00) if is_m else Color(1.00, 0.42, 0.34)
		var sky_y: float = 5.4

		var sm_sky := _make_ring_mat(c_main, c_acc, 4.0)
		mats.append(sm_sky)
		var sky_disc := _make_ground_quad(rad * 1.25, sm_sky, sky_y)
		root.add_child(sky_disc)

		var sm_grd := _make_ring_mat(c_main, c_acc, 4.0)
		mats.append(sm_grd)
		var grd_disc := _make_ground_quad(rad * 1.78, sm_grd, 0.09)
		root.add_child(grd_disc)

		# Razor-sharp 3-branch forked lightning bolt using vfx_lightning_branch.png!
		var bolt_pk := _make_beam_cross(2.15 if is_m else 1.85, sky_y, c_main, Color.WHITE, 0.0, true, 0.35)
		var bolt_n: Node3D = bolt_pk["node"] as Node3D
		bolt_n.position.y = sky_y * 0.5
		root.add_child(bolt_n)
		mats.append(bolt_pk["mat"] as ShaderMaterial)

		# Persistent 2.8s Crimson Electric Arc Scorch (mode 3.0 — ZERO spiderweb root crack!)
		_spawn_ground_scar(p_from, randf() * TAU, rad * 1.95, rad * 1.95, c_main, 2.8, 3.0)
		_burst_gpu_sparks(Overlay.sim_to_3d(p_from, base_ey + 0.30), c_main, Color.WHITE, 16, 5.8, 4.2, 0.26, 9.0)
		return {"root": root, "kind": vk, "mats": mats, "sky_disc": sky_disc, "grd_disc": grd_disc, "bolt_n": bolt_n}

	if vk == "chain_pull":
		## Harpoon/Scythe Q — Taut Luminous Soul Chain + Real 3D Interlocking Chain Link Rings + 3D Scythe reeling back!
		var my: float = float(sv.get("muzzle_y", 0.74 if is_m else 0.54))
		var d2: Vector2 = p_to - p_from
		var dist_c: float = maxf(0.8, d2.length())
		var ang_c: float = d2.angle() if dist_c > 0.05 else 0.0
		var hit_snag: bool = bool(sv.get("hit_snag", true))
		root.position = Overlay.sim_to_3d(p_from, base_ey + my)
		root.rotation.y = -ang_c + PI * 0.5
		var c_ch := Color(0.38, 0.96, 1.00) if is_m else Color(0.68, 0.44, 1.00)
		var c_edge := Color(0.94, 1.00, 1.00) if is_m else Color(0.54, 0.96, 1.00)
		var ch_pk := _make_beam_cross(0.16, dist_c, c_ch, c_edge, 0.04)
		var ch_n: Node3D = ch_pk["node"] as Node3D
		ch_n.rotation.x = PI * 0.5
		ch_n.position.z = dist_c * 0.5
		root.add_child(ch_n)
		mats.append(ch_pk["mat"] as ShaderMaterial)
		# Interlocking 3D Metallic Soul-Chain Link Rings using cached static Material!
		var link_tm: TorusMesh = _cached_torus(0.075, 0.115, 10, 6)
		var link_m: StandardMaterial3D = _get_cached_lit_emissive_mat(Color(0.28, 0.24, 0.36), c_edge, 0.55, 0.4, 0.5)
		var n_links: int = clampi(int(dist_c / 0.42), 3, 14)
		for li in range(n_links):
			var lmi := MeshInstance3D.new()
			lmi.mesh = link_tm
			lmi.material_override = link_m
			lmi.position = Vector3(0.0, (float(li) + 0.5) / float(n_links) * dist_c - dist_c * 0.5, 0.0)
			lmi.rotation = Vector3(PI * 0.5, float(li % 2) * (PI * 0.5), 0.0)
			lmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			ch_n.add_child(lmi)
		# 2. Pooled REAL 3D Scythe Model hooked at the tip of the chain (zero GLTF instantiate/free hitch!)
		var scythe_3d: Node3D = _acquire_thrown_scythe(is_m)
		scythe_3d.position = Vector3(0.0, 0.02, dist_c)
		root.add_child(scythe_3d)
		# 3. Crisp Snag Ripple Ring at hook point (only when a target was snagged!)
		var sm_sn := _make_ring_mat(c_edge, c_ch, 0.0)
		mats.append(sm_sn)
		var snag_dy: float = (_surf_y(p_to) - base_ey)
		var snag_ring := _make_ground_quad(1.45 if is_m else 1.20, sm_sn, -my + snag_dy + 0.10)
		snag_ring.position.z = dist_c
		snag_ring.visible = hit_snag
		root.add_child(snag_ring)
		return {
			"root": root, "kind": vk, "mats": mats, "chain_node": ch_n,
			"scythe_3d": scythe_3d, "snag_ring": snag_ring, "dist_c": dist_c,
			"owner_ref": sv.get("owner_ref", null), "my": my, "p_to": p_to, "is_mech": is_m,
		}

	if vk == "party_aura_wave":
		# Crisp lightweight expanding 5.5m team aura ring (1 quad — 60 FPS safe in 200v200 ZvZ!)
		var pa_c: Color = sv.get("col", Color(0.36, 0.92, 1.0)) as Color
		var sm_pa := _make_ring_mat(pa_c, pa_c.lightened(0.45), 6.0)
		sm_pa.set_shader_parameter("intensity", 0.55)
		mats.append(sm_pa)
		var pa_q := _make_ground_quad(rad * 2.0, sm_pa, 0.085)
		root.add_child(pa_q)
		return {
			"root": root, "kind": vk, "mats": mats, "pa_q": pa_q,
			"owner_uid": int(sv.get("owner_uid", -1)),
		}

	if vk == "chest_pulse":
		## 100% Visually Unique 3D Active Chest Skills (ZERO duplicates, ZERO clunky domes!):
		## lifesteal=Twin Blood Helix Ribbons | paladin_reflect=6 Angled Mirror Shield Panels | frenzy=3 Floating Counter-Rotating Sci-Fi Rings | bastion_taunt=6 Hologram Fortress Pillars + Golden Taunt Wave!
		var style_s: String = str(sv.get("style", "lifesteal"))
		var grd_mi: Node3D = null
		var out_mi: Node3D = null
		var spin_n: Node3D = null
		var rise_rings: Array[Dictionary] = []

		if style_s in ["lifesteal", "blood_curse"]:
			# Pirate Coat Blood Frenzy: Twin Crimson-Ink Blood Helix Ribbons spiraling upward + Ruby Embers!
			spin_n = Node3D.new()
			root.add_child(spin_n)
			for bi in range(2):
				var sm_bh := _make_ribbon_mat(Color(0.96, 0.16, 0.30), Color(1.00, 0.82, 0.72), 0.84)
				mats.append(sm_bh)
				var r_bh := MeshInstance3D.new()
				r_bh.mesh = _build_arc_ribbon_mesh(0.85, 1.38, 2.75, 18)
				r_bh.material_override = sm_bh
				r_bh.position.y = 0.35 + float(bi) * 0.42
				r_bh.rotation = Vector3(0.34 if bi == 0 else -0.34, float(bi) * PI, 0.22)
				r_bh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				spin_n.add_child(r_bh)
			_burst_gpu_sparks(Overlay.sim_to_3d(p_from, base_ey + 0.45), Color(0.98, 0.22, 0.36), Color(1.0, 0.76, 0.42), 12, 3.8, 3.4, 0.22, 3.5)
		elif style_s in ["paladin_reflect", "thorns_aegis"]:
			# Brass Plate Aegis Reflect: 6 Angled Reflective Gold-Cyan Mirror Shield Plates around waist + 8-Spoke Rim!
			var sm_g := _make_ring_mat(Color(0.36, 0.84, 1.0), Color(1.0, 0.86, 0.36), 5.0)
			mats.append(sm_g)
			grd_mi = _make_ground_quad(rad * 1.65, sm_g, 0.09)
			root.add_child(grd_mi)
			spin_n = Node3D.new()
			root.add_child(spin_n)
			var sm_pl := _make_ribbon_mat(Color(0.36, 0.88, 1.00), Color(1.00, 0.94, 0.62), 0.86)
			mats.append(sm_pl)
			for pi_r in range(6):
				var pa_r: float = float(pi_r) * (TAU / 6.0)
				var p_mi := MeshInstance3D.new()
				p_mi.mesh = _mesh_unit_quad
				p_mi.scale = Vector3(0.56, 0.76, 1.0)
				p_mi.position = Vector3(cos(pa_r) * 1.12, 0.68, sin(pa_r) * 1.12)
				p_mi.rotation = Vector3(-0.22, -pa_r + PI * 0.5, 0.0)
				p_mi.material_override = sm_pl
				p_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				spin_n.add_child(p_mi)
			_burst_gpu_sparks(Overlay.sim_to_3d(p_from, base_ey + 0.65), Color(0.42, 0.90, 1.0), Color(1.0, 0.90, 0.44), 10, 4.2, 2.2, 0.20, 4.5)
		elif style_s in ["frenzy", "frenzy_burst"]:
			# Talisman Robe Rune Overdrive: 3 Floating Counter-Rotating Sci-Fi Gold-Violet Halo Rings (ZERO floor clutter!)
			for ri in range(3):
				var tm: TorusMesh = _cached_torus(0.68 + float(ri) * 0.16, 0.73 + float(ri) * 0.16, 24, 6)
				var rmat := StandardMaterial3D.new()
				rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				rmat.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
				rmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
				var rc_f: Color = Color(1.00, 0.84, 0.26) if (ri % 2 == 0) else Color(0.76, 0.42, 1.00)
				rmat.albedo_color = Color(rc_f.r, rc_f.g, rc_f.b, 0.74)
				var rmi := MeshInstance3D.new()
				rmi.mesh = tm; rmi.material_override = rmat
				rmi.rotation = Vector3(0.32 if ri == 1 else -0.28, 0.0, 0.22 * float(ri - 1))
				rmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				root.add_child(rmi)
				rise_rings.append({"node": rmi, "mat": rmat, "idx": ri, "col": rc_f})
			_burst_gpu_sparks(Overlay.sim_to_3d(p_from, base_ey + 0.55), Color(1.0, 0.86, 0.28), Color(0.78, 0.42, 1.0), 12, 4.4, 3.8, 0.22, 3.0)
		else:
			# Bastion Cuirass Bastion Fortress: 6 Tall Angled Royal-Gold Hologram Hex-Shield Panels + Bold Golden Taunt Wave (ZERO stiff neon rods!)
			var sm_o := _make_ring_mat(Color(1.00, 0.86, 0.32), Color(1.00, 0.98, 0.78), 1.0)
			mats.append(sm_o)
			out_mi = _make_ground_quad(rad * 1.98, sm_o, 0.10)
			root.add_child(out_mi)
			spin_n = Node3D.new()
			root.add_child(spin_n)
			var p_rad: float = minf(1.85, rad * 0.58)
			var sm_hex := _make_ribbon_mat(Color(1.00, 0.80, 0.24), Color(1.00, 0.98, 0.84), 0.98)
			mats.append(sm_hex)
			for fi_b in range(6):
				var fa_b: float = float(fi_b) * (TAU / 6.0)
				var sh_mi := MeshInstance3D.new()
				sh_mi.mesh = _mesh_unit_quad
				sh_mi.scale = Vector3(1.02, 1.28, 1.0)
				sh_mi.position = Vector3(cos(fa_b) * p_rad, 0.84, sin(fa_b) * p_rad)
				sh_mi.rotation = Vector3(-0.20, -fa_b + PI * 0.5, 0.0)
				sh_mi.material_override = sm_hex
				sh_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				spin_n.add_child(sh_mi)
			_burst_gpu_sparks(Overlay.sim_to_3d(p_from, base_ey + 0.45), Color(1.00, 0.84, 0.30), Color(1.00, 0.96, 0.76), 12, 4.6, 2.8, 0.22, 4.5)
		return {
			"root": root, "kind": vk, "mats": mats, "style": style_s,
			"grd_mi": grd_mi, "out_mi": out_mi, "out_base": rad * 1.98, "spin_n": spin_n,
			"rise_rings": rise_rings, "owner_uid": int(sv.get("owner_uid", -1)),
		}

	if vk == "smoke_zone":
		## Gear Boots Smoke Dash: Dense 3-Layer Midnight-Indigo + Cyan-Rim Tactical Smoke Bank (ZERO soap bubbles!)
		var c_mist := Color(0.24, 0.74, 0.96)
		var c_edge := Color(0.68, 0.92, 1.00)
		var zone_mats: Array[ShaderMaterial] = []
		var sm_s := _make_ring_mat(c_mist, c_edge, 0.0)
		zone_mats.append(sm_s)
		var seal_mi := _make_ground_quad(rad * 2.02, sm_s, 0.09)
		root.add_child(seal_mi)
		var cloud_holder := Node3D.new()
		root.add_child(cloud_holder)
		for ci_s in range(3):
			var sm_c := ShaderMaterial.new()
			sm_c.shader = _sh_smoke_cloud
			if _tex_noise_voronoi != null:
				sm_c.set_shader_parameter("tex_noise", _tex_noise_voronoi)
			sm_c.set_shader_parameter("col_dark", Color(0.08, 0.11, 0.22) if ci_s == 0 else Color(0.14, 0.20, 0.34))
			sm_c.set_shader_parameter("col_rim", c_mist if ci_s < 2 else c_edge)
			sm_c.set_shader_parameter("prog", 0.0)
			sm_c.set_shader_parameter("spin", float(ci_s) * 2.1)
			zone_mats.append(sm_c)
			var q_cl := _make_ground_quad(rad * (1.96 - float(ci_s) * 0.22), sm_c, 0.14 + float(ci_s) * 0.18)
			cloud_holder.add_child(q_cl)
		_burst_gpu_sparks(Overlay.sim_to_3d(p_from, base_ey + 0.35), c_mist, c_edge, 10, 3.6, 2.0, 0.24, 2.0)
		return {
			"root": root, "kind": vk, "mats": [], "zone_mats": zone_mats,
			"seal_mi": seal_mi, "mist_fun": cloud_holder,
			"zone_dur": float(sv.get("max_life", 2.2)),
		}

	if vk == "heal_pulse":
		## 4 Distinct Eye-Friendly Heal / Support VFX by `style`:
		## sanctuary=Emerald Sanctuary Ring + Rising Light | saint_stride=Twin Mint-Gold Wind Wings | blood_surge=Crimson-Mint Forward Dash Crescent | potion=Soft Rising Healing Sparkles!
		var h_style: String = str(sv.get("style", "sanctuary"))
		var c_h: Color = col
		var c_ha: Color = col.lightened(0.45)
		var ring_mi: Node3D = null
		var wing_n: Node3D = null
		var rise_rings: Array[Dictionary] = []
		if h_style == "saint_stride":
			# Medic Stride Boots: Twin Swept Mint-Gold Wind Wings behind caster + speed motes (ZERO dome!)
			var d_ms: Vector2 = (sv.get("dir", Vector2.RIGHT) as Vector2).normalized()
			root.rotation.y = -d_ms.angle() + PI * 0.5
			wing_n = Node3D.new()
			wing_n.position.y = 0.68
			root.add_child(wing_n)
			for wi in range(2):
				var sgn_w: float = -1.0 if wi == 0 else 1.0
				var sm_w := _make_ribbon_mat(Color(0.28, 0.98, 0.62), Color(1.0, 0.96, 0.64), 0.84)
				mats.append(sm_w)
				var wmi := MeshInstance3D.new()
				wmi.mesh = _build_arc_ribbon_mesh(0.55, 1.48, 1.55, 14)
				wmi.material_override = sm_w
				wmi.scale.x = sgn_w
				wmi.rotation = Vector3(0.48, sgn_w * 0.65, sgn_w * -0.32)
				wmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				wing_n.add_child(wmi)
			_burst_gpu_sparks(Overlay.sim_to_3d(p_from, base_ey + 0.45), Color(0.30, 1.0, 0.64), Color(1.0, 0.94, 0.56), 12, 4.2, 2.4, 0.22, 1.5)
		elif h_style == "blood_surge":
			# Wave Boots Blood Surge: Crimson-Mint Forward Surge Crescent + Healing Motes!
			var d_bs: Vector2 = (sv.get("dir", Vector2.RIGHT) as Vector2).normalized()
			root.rotation.y = -d_bs.angle() + PI * 0.5
			wing_n = Node3D.new()
			wing_n.position.y = 0.52
			root.add_child(wing_n)
			var sm_bs := _make_ribbon_mat(Color(0.96, 0.24, 0.44), Color(0.34, 1.00, 0.70), 0.84)
			mats.append(sm_bs)
			var bs_mi := MeshInstance3D.new()
			bs_mi.mesh = _build_arc_ribbon_mesh(0.68, 1.35, 2.15, 16)
			bs_mi.material_override = sm_bs
			bs_mi.rotation.x = 0.24
			bs_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			wing_n.add_child(bs_mi)
			_burst_gpu_sparks(Overlay.sim_to_3d(p_from, base_ey + 0.45), Color(0.98, 0.28, 0.46), Color(0.32, 1.0, 0.68), 10, 4.4, 2.6, 0.20, 2.5)
		elif h_style == "potion":
			# Potion [F]: Gentle Rising Emerald-White Sparkles + Slim Foot Halo (never mimics chest skills!)
			var sm_p := _make_ring_mat(Color(0.32, 0.98, 0.56), Color(0.90, 1.0, 0.94), 0.0)
			mats.append(sm_p)
			ring_mi = _make_ground_quad(rad * 1.45, sm_p, 0.10)
			root.add_child(ring_mi)
			_burst_gpu_sparks(Overlay.sim_to_3d(p_from, base_ey + 0.28), Color(0.32, 1.0, 0.58), Color.WHITE, 12, 1.6, 3.2, 0.20, -1.5)
		else:
			# Herbal Coat Sanctuary Circle: High-Contrast Warm-Gold Outer Trim + Luminous Emerald-Gold Sanctuary Runes (NEVER blends into green grass!)
			var sm_r := _make_ring_mat(Color(1.00, 0.88, 0.36), Color(0.28, 1.00, 0.64), 7.0)
			mats.append(sm_r)
			ring_mi = _make_ground_quad(rad * 2.06, sm_r, 0.11)
			root.add_child(ring_mi)
			var sm_gold_rim := _make_ring_mat(Color(1.00, 0.90, 0.42), Color(1.00, 0.98, 0.82), 0.0)
			mats.append(sm_gold_rim)
			root.add_child(_make_ground_quad(rad * 2.10, sm_gold_rim, 0.13))
			for ri in range(2):
				var tm: TorusMesh = _cached_torus(0.74 + float(ri) * 0.24, 0.79 + float(ri) * 0.24, 24, 6)
				var rmat := StandardMaterial3D.new()
				rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				rmat.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
				rmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
				rmat.albedo_color = Color(c_ha.r, c_ha.g, c_ha.b, 0.58)
				var rmi := MeshInstance3D.new()
				rmi.mesh = tm; rmi.material_override = rmat
				rmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				root.add_child(rmi)
				rise_rings.append({"node": rmi, "mat": rmat, "idx": ri, "col": c_ha})
			_burst_gpu_sparks(Overlay.sim_to_3d(p_from, base_ey + 0.25), Color(0.30, 1.0, 0.58), Color(1.0, 0.94, 0.56), 14, 2.8, 3.0, 0.22, -1.8)
		return {
			"root": root, "kind": vk, "mats": mats, "ring_mi": ring_mi, "wing_n": wing_n,
			"rise_rings": rise_rings, "owner_uid": int(sv.get("owner_uid", -1)), "base_rad": rad,
		}

	if vk == "dash_burst":
		## Captain Boots Shadow Step: Razor-Sleek Crimson-Ink Wind Slipstream Ribbons (ZERO clunky BoxMesh bars!)
		var d_v: Vector2 = (p_to - p_from).normalized() if p_to.distance_squared_to(p_from) > 0.001 else (sv.get("dir", Vector2.RIGHT) as Vector2).normalized()
		root.rotation.y = -d_v.angle() + PI * 0.5
		var c_w := Color(0.96, 0.26, 0.40)
		var c_hi := Color(1.00, 0.90, 0.86)
		var sm_d := _make_ring_mat(c_w, c_hi, 0.0)
		mats.append(sm_d)
		var ring_d := _make_ground_quad(rad * 1.65, sm_d, 0.10)
		root.add_child(ring_d)
		var streaks: Array[Dictionary] = []
		var sm_st := _make_ribbon_mat(c_w, c_hi, 1.04)
		mats.append(sm_st)
		for si in range(3):
			var q_st := MeshInstance3D.new()
			q_st.mesh = _mesh_unit_quad
			q_st.scale = Vector3(0.36, 2.55, 1.0)
			q_st.rotation = Vector3(PI * 0.5, 0.0, 0.0)
			q_st.material_override = sm_st
			var ox: float = (float(si) - 1.0) * 0.44
			var oy: float = 0.36 + float(si % 2) * 0.24
			q_st.position = Vector3(ox, oy, 0.72)
			q_st.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(q_st)
			streaks.append({"node": q_st, "ox": ox, "oy": oy})
		_burst_gpu_sparks(Overlay.sim_to_3d(p_from, base_ey + 0.40), c_w, c_hi, 8, 4.6, 1.8, 0.18, 6.0)
		return {"root": root, "kind": vk, "mats": mats, "ring_mi": ring_d, "streaks": streaks}

	if vk == "anchor_seal":
		## Iron Anchor Boots: Vertical Planted Silver-Gold Anchor Spike + 4 Ground-Tether Light Chains (100% distinct from Bastion Chest!)
		var c_a := Color(0.84, 0.90, 1.00)
		var c_g := Color(1.00, 0.86, 0.40)
		var sm_s := _make_ring_mat(c_g, c_a, 1.0)
		mats.append(sm_s)
		var seal_mi := _make_ground_quad(rad * 1.45, sm_s, 0.10)
		root.add_child(seal_mi)
		# Vertical Anchor Light Spike slamming down into the center!
		var an_pk := _make_beam_cross(0.46, 2.8, c_g, Color.WHITE, 0.0, false, 0.18)
		var an_n: Node3D = an_pk["node"] as Node3D
		an_n.position.y = 1.4
		root.add_child(an_n)
		mats.append(an_pk["mat"] as ShaderMaterial)
		# 4 Diagonal Glowing Stance-Lock Ground Chains anchoring hero to the floor!
		for ci_a in range(4):
			var ca_a: float = float(ci_a) * (PI * 0.5) + PI * 0.25
			var ch_pk := _make_beam_cross(0.16, rad * 1.05, c_a, c_g, 0.02, false, 0.20)
			var ch_n: Node3D = ch_pk["node"] as Node3D
			ch_n.rotation = Vector3(PI * 0.34, ca_a, 0.0)
			ch_n.position = Vector3(sin(ca_a) * rad * 0.44, 0.46, cos(ca_a) * rad * 0.44)
			root.add_child(ch_n)
			mats.append(ch_pk["mat"] as ShaderMaterial)
		_spawn_ground_scar(p_from, randf() * TAU, rad * 1.15, rad * 1.15, c_g, 1.6, 0.0)
		_burst_gpu_sparks(Overlay.sim_to_3d(p_from, base_ey + 0.25), c_g, c_a, 12, 3.8, 3.2, 0.22, 9.0)
		return {
			"root": root, "kind": vk, "mats": mats, "seal_mi": seal_mi,
			"anchor_n": an_n, "owner_uid": int(sv.get("owner_uid", -1)),
		}

	if vk == "hat_cleanse":
		## Captain Hat Auto-Cleanse: 4-Way Shatter Cross-Burst (Sky-Blue & White) + Brief Translucent Barrier!
		var c_sky := Color(0.36, 0.88, 1.00)
		var c_w := Color(0.95, 0.99, 1.00)
		var sm_r := _make_ring_mat(c_w, c_sky, 8.0)
		mats.append(sm_r)
		var ring_mi := _make_ground_quad(rad * 2.15, sm_r, 0.12)
		root.add_child(ring_mi)
		var sm_dm := _make_dome_mat(c_sky, c_w, 0.44)
		mats.append(sm_dm)
		var dm := MeshInstance3D.new()
		dm.mesh = _mesh_unit_sphere; dm.material_override = sm_dm
		dm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(dm)
		var rise_rings: Array[Dictionary] = []
		return {
			"root": root, "kind": vk, "mats": mats, "ring_mi": ring_mi,
			"dome": dm, "rise_rings": rise_rings, "owner_uid": int(sv.get("owner_uid", -1)),
		}

	if vk == "hat_vanish":
		## Ghost Hood Auto-Vanish: Silky Voronoi Shadow Swirl + Violet-Crimson Mist Sparks (ZERO clunky solid sphere blobs!)
		var sm_v := ShaderMaterial.new()
		sm_v.shader = _sh_min_vortex
		if _tex_noise_voronoi != null:
			sm_v.set_shader_parameter("tex_noise", _tex_noise_voronoi)
		sm_v.set_shader_parameter("col_outer", Color(0.46, 0.10, 0.36))
		sm_v.set_shader_parameter("col_mid", Color(0.88, 0.36, 0.72))
		sm_v.set_shader_parameter("prog", 0.0)
		mats.append(sm_v)
		var v_fun := MeshInstance3D.new()
		v_fun.mesh = _mesh_funnel
		v_fun.material_override = sm_v
		v_fun.scale = Vector3(1.18, 0.75, 1.18)
		v_fun.position.y = 0.08
		v_fun.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(v_fun)
		_burst_gpu_sparks(Overlay.sim_to_3d(p_from, base_ey + 0.50), Color(0.76, 0.24, 0.62), Color(0.14, 0.06, 0.18), 14, 3.6, 2.8, 0.24, 2.0)
		return {"root": root, "kind": vk, "mats": mats, "v_fun": v_fun, "owner_uid": int(sv.get("owner_uid", -1))}

	if vk == "hat_medic_beam":
		## Medic Tricorne Auto-Heal: Slender Emerald-White Healing Beam from Caster to Ally (or Self Halo) + Emerald Floor Ring at Healed Target!
		var c_h := Color(0.28, 0.98, 0.58)
		var c_ha := Color(0.86, 1.00, 0.92)
		var d2_m: Vector2 = p_to - p_from
		var dist_m: float = d2_m.length()
		var to_dy: float = _surf_y(p_to) - base_ey
		var to_off: Vector3 = Overlay.sim_to_3d(p_to, to_dy) - Overlay.sim_to_3d(p_from, 0.0)
		var sm_r := _make_ring_mat(c_h, c_ha, 0.0)
		mats.append(sm_r)
		var ring_mi := _make_ground_quad(rad * 1.85, sm_r, 0.10)
		ring_mi.position = Vector3(to_off.x, to_off.y + 0.10, to_off.z)
		root.add_child(ring_mi)
		var beam_n: Node3D = null
		if dist_m > 0.45:
			var from_rel := Vector3(0.0, 0.68, 0.0)
			var to_rel := Vector3(to_off.x, to_off.y + 0.68, to_off.z)
			var delta_3d: Vector3 = to_rel - from_rel
			var len_3d: float = maxf(0.1, delta_3d.length())
			var b_pk := _make_beam_cross(0.24, len_3d, c_h, c_ha, 0.03)
			beam_n = b_pk["node"] as Node3D
			beam_n.position = (from_rel + to_rel) * 0.5
			var ang_m: float = atan2(delta_3d.x, delta_3d.z)
			var pitch_m: float = atan2(delta_3d.y, maxf(0.01, Vector2(delta_3d.x, delta_3d.z).length()))
			beam_n.rotation = Vector3(PI * 0.5 - pitch_m, ang_m, 0.0)
			root.add_child(beam_n)
			mats.append(b_pk["mat"] as ShaderMaterial)
		var rise_rings: Array[Dictionary] = []
		for ri in range(2):
			var tm: TorusMesh = _cached_torus(0.66 + float(ri) * 0.14, 0.71 + float(ri) * 0.14, 20, 6)
			var rmat := StandardMaterial3D.new()
			rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			rmat.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
			rmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
			rmat.albedo_color = Color(c_ha.r, c_ha.g, c_ha.b, 0.74)
			var rmi := MeshInstance3D.new()
			rmi.mesh = tm; rmi.material_override = rmat
			rmi.position = Vector3(to_off.x, to_off.y + 0.2, to_off.z)
			rmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(rmi)
			rise_rings.append({"node": rmi, "mat": rmat, "idx": ri, "col": c_ha})
		return {
			"root": root, "kind": vk, "mats": mats, "ring_mi": ring_mi,
			"beam_n": beam_n, "rise_rings": rise_rings, "owner_uid": int(sv.get("owner_uid", -1)),
		}

	if vk == "hat_iron_guard":
		## Ironclad Helm Reactive Shield: Pure Crisp Silver-Blue Fresnel Impact Dome (NO duplicate floor hexagram!)
		var c_st := Color(0.76, 0.88, 1.00)
		var c_w := Color(0.96, 0.99, 1.00)
		var sm_dm := _make_dome_mat(c_st, c_w, 0.64)
		mats.append(sm_dm)
		var dm := MeshInstance3D.new()
		dm.mesh = _mesh_unit_sphere; dm.material_override = sm_dm
		dm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(dm)
		return {
			"root": root, "kind": vk, "mats": mats, "ring_mi": null,
			"dome": dm, "owner_uid": int(sv.get("owner_uid", -1)),
		}

	if vk == "perfect_dodge":
		## Witch-Time Golden Clock Ring + Translucent Time-Distortion Dome on Perfect Dodge!
		var sm_clk := _make_ring_mat(Color(1.0, 0.90, 0.30), Color(0.36, 0.96, 1.0), 9.0)
		mats.append(sm_clk)
		var clk_mi := _make_ground_quad(rad * 2.1, sm_clk, 0.11)
		root.add_child(clk_mi)
		var sm_pd := _make_dome_mat(Color(1.0, 0.88, 0.32), Color(1.0, 0.99, 0.90), 0.56)
		mats.append(sm_pd)
		var pd_dm := MeshInstance3D.new()
		pd_dm.mesh = _mesh_unit_sphere; pd_dm.material_override = sm_pd
		pd_dm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(pd_dm)
		return {"root": root, "kind": vk, "mats": mats, "ring_n": clk_mi, "dome": pd_dm, "base_rad": rad}

	if vk == "armor_break":
		## Crisp Golden-Orange Armor Shatter Starburst + Soft Shockwave + GPU Sparks (ZERO clunky BoxMesh cubes!)
		var sm_br := _make_ring_mat(Color(1.0, 0.68, 0.20), Color(1.0, 0.94, 0.48), 8.0)
		mats.append(sm_br)
		var br_mi := _make_ground_quad(rad * 1.75, sm_br, 0.12)
		root.add_child(br_mi)
		var sm_fl := ShaderMaterial.new()
		sm_fl.shader = _sh_muzzle_flash
		if _tex_muzzle_rail != null:
			sm_fl.set_shader_parameter("tex_muzzle", _tex_muzzle_rail)
		sm_fl.set_shader_parameter("col_glow", Color(1.00, 0.70, 0.22))
		sm_fl.set_shader_parameter("prog", 0.0)
		sm_fl.set_shader_parameter("intensity", 1.05)
		mats.append(sm_fl)
		var fl_mi := MeshInstance3D.new()
		fl_mi.mesh = _mesh_unit_quad
		fl_mi.scale = Vector3(1.55, 1.55, 1.0)
		fl_mi.set_meta("_base_sz", 1.55)
		fl_mi.position.y = 0.72
		fl_mi.material_override = sm_fl
		fl_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(fl_mi)
		_burst_gpu_sparks(Overlay.sim_to_3d(p_from, base_ey + 0.65), Color(1.0, 0.78, 0.26), Color.WHITE, 14, 5.0, 3.4, 0.22, 8.5)
		return {"root": root, "kind": vk, "mats": mats, "ring_n": br_mi, "flash_n": fl_mi, "pillar_n": null}

	if vk == "death_shatter":
		## Zero-Hitch GPU-MultiMesh Death Burst (2 meshes + 16 GPU MultiMesh orbs instead of 18 MeshInstance3D + 18 ShaderMaterials!)
		var c_ds: Color = col.lightened(0.24)
		var sm_ds := _make_ring_mat(c_ds, Color(1.0, 0.98, 0.90), 0.0)
		mats.append(sm_ds)
		var ds_mi := _make_ground_quad(rad * 1.55, sm_ds, 0.10)
		root.add_child(ds_mi)
		var sm_df := ShaderMaterial.new()
		sm_df.shader = _sh_muzzle_flash
		if _tex_muzzle_rail != null:
			sm_df.set_shader_parameter("tex_muzzle", _tex_muzzle_rail)
		sm_df.set_shader_parameter("col_glow", c_ds)
		sm_df.set_shader_parameter("prog", 0.0)
		sm_df.set_shader_parameter("intensity", 1.35)
		mats.append(sm_df)
		var df_mi := MeshInstance3D.new()
		df_mi.mesh = _mesh_unit_quad
		df_mi.scale = Vector3(rad * 1.25, rad * 1.25, 1.0)
		df_mi.set_meta("_base_sz", rad * 1.25)
		df_mi.position.y = 0.72
		df_mi.material_override = sm_df
		df_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(df_mi)
		var orb_cnt: int = 8 if (_crowd_lod_tier >= 2 or is_lite_vfx()) else 16
		_burst_gpu_sparks(Overlay.sim_to_3d(p_from, base_ey + 0.72), c_ds, Color(1.0, 0.99, 0.95), orb_cnt, rad * 3.8, 2.8, 0.38, 4.2)
		return {"root": root, "kind": vk, "mats": mats, "ring_n": ds_mi, "flash_n": df_mi, "pillar_n": null}

	if vk == "hit_light_burst":
		## Directional Anime Impact Light-Rays bursting cleanly out of struck body (Hero Hit Out & Hero Hit In — 1 quad, 60 FPS safe!)
		var is_hvy: bool = bool(sv.get("heavy", false))
		var h_dir: Vector2 = (sv.get("dir", Vector2.RIGHT) as Vector2).normalized()
		var sm_ir := ShaderMaterial.new()
		sm_ir.shader = _sh_impact_rays
		sm_ir.set_shader_parameter("col_glow", col)
		sm_ir.set_shader_parameter("col_core", Color(1.0, 0.99, 0.95))
		sm_ir.set_shader_parameter("prog", 0.0)
		sm_ir.set_shader_parameter("beam_ang", -h_dir.angle())
		sm_ir.set_shader_parameter("is_heavy", 1.0 if is_hvy else 0.0)
		sm_ir.render_priority = 6
		mats.append(sm_ir)
		var q_ir := MeshInstance3D.new()
		q_ir.mesh = _mesh_unit_quad
		var base_sz_ir: float = (3.10 if is_hvy else 2.40) * clampf(rad, 0.80, 1.40)
		q_ir.scale = Vector3(base_sz_ir, base_sz_ir, base_sz_ir)
		q_ir.position.y = 0.76
		q_ir.material_override = sm_ir
		q_ir.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(q_ir)
		return {"root": root, "kind": vk, "mats": mats, "ray_q": q_ir, "base_sz": base_sz_ir}

	if vk == "finisher_burst":
		## Bold Crossed X-Slash 3D Anime Flash for Hit-3 Finisher & Execution Kills!
		var sm_fb := _make_ring_mat(col, Color(1.0, 0.98, 0.86), 8.0)
		mats.append(sm_fb)
		var fb_mi := _make_ground_quad(rad * 1.75, sm_fb, 0.62)
		fb_mi.rotation = Vector3(deg_to_rad(52.0), 0.35, 0.0)
		root.add_child(fb_mi)
		return {"root": root, "kind": vk, "mats": mats, "ring_n": fb_mi}

	if vk == "mech_burst":
		## Minimal Airy Translucent Mech Transform Burst Dome + Clean Expanding Ring!
		## On Mobile Cool Mode, skip giant 3D sphere dome on remote bots (-75% TBDR alpha overdraw!) while keeping expanding floor ring!
		var dm_n: MeshInstance3D = null
		if not (mobile_cool_vfx and bool(sv.get("remote_bot", false))):
			var sm_d := _make_dome_mat(col, Color.WHITE, 0.65)
			mats.append(sm_d)
			dm_n = MeshInstance3D.new()
			dm_n.mesh = _mesh_unit_sphere
			dm_n.material_override = sm_d
			dm_n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(dm_n)
		var sm_r := _make_ring_mat(col.lightened(0.28), col, 0.0)
		mats.append(sm_r)
		var r_n := _make_ground_quad(rad * 1.95, sm_r, 0.09)
		root.add_child(r_n)
		return {"root": root, "kind": vk, "owner_uid": int(sv.get("owner_uid", -1)), "mats": mats, "dome": dm_n, "ring_n": r_n, "base_rad": rad}

	root.queue_free()
	return {}


func _update_vfx_3d(entry: Dictionary, ev: Dictionary, sim) -> void:
	var life: float = float(ev.get("life", 0.0))
	var max_l: float = maxf(0.01, float(ev.get("max_life", 0.4)))
	var prog: float = clampf(1.0 - (life / max_l), 0.0, 1.0)
	var mats: Array = entry.get("mats", [])
	for m in mats:
		(m as ShaderMaterial).set_shader_parameter("prog", prog)

	var vk: String = str(entry.get("kind", ""))
	var root: Node3D = entry["root"] as Node3D

	if vk == "crescent_q":
		var sn: Node3D = entry["slash_node"] as Node3D
		var sc: float = lerpf(0.86, 1.06, minf(1.0, prog * 2.2))
		sn.scale = Vector3(sc, 1.0, sc)
	elif vk == "normal_slash":
		var swn: Node3D = entry["sweep_node"] as Node3D
		var stp_n: int = int(entry.get("step", 1))
		var sc_n: float = lerpf(0.84, 1.08 if stp_n == 3 else 1.03, minf(1.0, prog * 2.6))
		swn.scale = Vector3(sc_n, 1.0, sc_n)
	elif vk == "muzzle_flash":
		var fn: Node3D = entry.get("flash_node") as Node3D
		if fn != null:
			var fsc: float = lerpf(0.82, 1.18, minf(1.0, prog * 2.5))
			if fn.has_meta("_base_sz"):
				_scale_xy_base(fn, fsc, 1.0)
			else:
				fn.scale = Vector3(fsc, fsc, fsc)
		var sr_m: Node3D = entry.get("sonic_ring") as Node3D
		if sr_m != null:
			var ssc: float = lerpf(0.60, 1.38, pow(prog, 0.65))
			_scale_xy_base(sr_m, ssc, 1.0)
			sr_m.position.z = 0.45 + prog * 1.15
	elif vk == "whirlwind":
		var ouid: int = int(entry.get("owner_uid", -1))
		if ouid == int(sim.hero.get("uid", 0)):
			var hp_w: Vector2 = sim.hero["pos"] as Vector2
			root.position = Overlay.sim_to_3d(hp_w, _surf_y(hp_w, float(sim.hero.get("elev_y", 0.0))))
		var sp: Node3D = entry["spin_pivot"] as Node3D
		sp.rotation.y = prog * TAU * 1.95
	elif vk == "earth_shatter":
		var base_r: float = float(entry["base_rad"])
		var dome: Node3D = entry.get("dome") as Node3D
		if dome != null:
			var d_sc: float = lerpf(0.42, 0.96, pow(prog, 0.45))
			dome.scale = Vector3(base_r * 0.72 * d_sc, base_r * 0.56 * d_sc, base_r * 0.72 * d_sc)
		var ring_mi: Node3D = entry["ring_mi"] as Node3D
		var r_sc: float = lerpf(0.50, 1.04, pow(prog, 0.48))
		_scale_xz_base(ring_mi, r_sc)
		for b in entry["pebbles"]:
			var bn: Node3D = b["node"] as Node3D
			var ba: float = float(b["ang"])
			var rr: float = lerpf(float(b["r0"]), float(b["r1"]), prog)
			var yy: float = maxf(0.08, sin(prog * PI) * float(b["peak_y"]) + 0.08)
			bn.position = Vector3(cos(ba) * rr, yy, sin(ba) * rr)
			bn.rotation = Vector3(prog * 4.2, ba, prog * 3.1)
	elif vk == "tomb_seal":
		var smi: Node3D = entry["seal_mi"] as Node3D
		smi.rotation.y = prog * 0.9
		if entry.has("reap_mi"):
			var rmi: Node3D = entry["reap_mi"] as Node3D
			rmi.rotation.y = 0.4 + prog * 2.4
			var rsc: float = lerpf(0.85, 1.08, minf(1.0, prog * 2.5))
			rmi.scale = Vector3(rsc, 1.0, rsc)
	elif vk == "chain_pull":
		var dc: float = float(entry.get("dist_c", 3.0))
		# Follow live caster hand so the chain stays anchored to them even if they step!
		var oref = entry.get("owner_ref", null)
		if oref is Dictionary and (oref as Dictionary).has("pos"):
			var opos_c: Vector2 = (oref as Dictionary)["pos"] as Vector2
			var pt_c: Vector2 = entry.get("p_to", opos_c + Vector2.RIGHT) as Vector2
			var dv_c: Vector2 = pt_c - opos_c
			if dv_c.length() > 0.15:
				dc = dv_c.length()
				var d_n: Vector2 = dv_c / dc
				var is_mc: bool = bool(entry.get("is_mech", false))
				var right_c := Vector2(-d_n.y, d_n.x)
				var hand_p: Vector2 = opos_c + d_n * (0.58 if is_mc else 0.44) + right_c * (0.18 if is_mc else 0.13)
				var hand_ey: float = _surf_y(hand_p, float((oref as Dictionary).get("elev_y", 0.0)))
				root.position = Overlay.sim_to_3d(hand_p, hand_ey + float(entry.get("my", 0.56)))
				root.rotation.y = -d_n.angle() + PI * 0.5
		var pull_u: float = clampf(pow(prog, 0.82), 0.0, 1.0)
		var cur_z: float = lerpf(dc, 0.14, pull_u)
		var ch_n: Node3D = entry["chain_node"] as Node3D
		ch_n.position.z = cur_z * 0.5
		ch_n.scale = Vector3(1.0, maxf(0.06, cur_z / maxf(0.5, float(entry.get("dist_c", 3.0)))), 1.0)
		var sc3d: Node3D = entry["scythe_3d"] as Node3D
		sc3d.position.z = cur_z
		var sp_c: Node3D = sc3d.get_node_or_null("SpinPivot") as Node3D
		if sp_c != null:
			# Hooked blade locks sharply inward then spins home into the hand!
			sp_c.rotation.y = PI * 0.85 - pull_u * 2.2
		var sr: Node3D = entry["snag_ring"] as Node3D
		var s_sc: float = lerpf(0.65, 1.25, prog)
		_scale_xz_base(sr, s_sc)
	elif vk == "grenade_lob":
		var f_dur: float = float(entry.get("flight_dur", 0.34))
		var z_dur: float = float(entry.get("zone_dur", 3.20))
		var tot_dur: float = f_dur + z_dur
		var el: float = prog * tot_dur
		var bomb: Node3D = entry["bomb"] as Node3D
		var pre_r: Node3D = entry["pre_ring"] as Node3D
		var z_hold: Node3D = entry["zone_holder"] as Node3D
		var f3: Vector3 = entry["from3"] as Vector3
		var t3: Vector3 = entry["to3"] as Vector3
		var ah: float = float(entry.get("arc_h", 2.8))
		if el < f_dur:
			# Phase 1: Spinning 3D Grenade arcing cleanly through the air + glowing trail!
			var u: float = clampf(el / f_dur, 0.0, 1.0)
			bomb.visible = true
			pre_r.visible = true
			z_hold.visible = false
			var bp: Vector3 = f3.lerp(t3, u)
			bp.y += sin(u * PI) * ah
			bomb.position = bp
			bomb.rotation = Vector3(u * 10.5, u * 4.2, u * 7.4)
			var pre_m: ShaderMaterial = entry["pre_mat"] as ShaderMaterial
			pre_m.set_shader_parameter("prog", lerpf(0.08, 0.38, u))
			var p_sc: float = lerpf(0.75, 1.02, u)
			_scale_xz_base(pre_r, p_sc)
			var dots: Array = entry["trail_dots"]
			for di in range(dots.size()):
				var td: MeshInstance3D = dots[di] as MeshInstance3D
				var ud: float = u - float(di + 1) * 0.048
				if ud > 0.0:
					td.visible = true
					var dp: Vector3 = f3.lerp(t3, ud)
					dp.y += sin(ud * PI) * ah
					td.position = dp
				else:
					td.visible = false
		else:
			# Phase 2: Impact Burst Shrapnel + Rotating Translucent Slow Rune Field!
			bomb.visible = false
			pre_r.visible = false
			for td in entry["trail_dots"]:
				(td as MeshInstance3D).visible = false
			z_hold.visible = true
			var post_t: float = el - f_dur
			var z_prog: float = 0.28
			if post_t < 0.16:
				z_prog = lerpf(0.04, 0.28, post_t / 0.16)
			elif z_dur - post_t < 0.48:
				z_prog = lerpf(0.28, 1.00, 1.0 - (z_dur - post_t) / 0.48)
			for zm in entry["zone_mats"]:
				(zm as ShaderMaterial).set_shader_parameter("prog", z_prog)
			(entry["seal_mi"] as Node3D).rotation.y = post_t * 0.58
			(entry["outer_mi"] as Node3D).rotation.y = -post_t * 0.36
			if not bool(entry.get("det_fired", false)):
				entry["det_fired"] = true
				var dcol_g: Color = entry.get("det_col", Color(1.0, 0.72, 0.30)) as Color
				_burst_gpu_sparks((entry["to3"] as Vector3) + Vector3(0.0, 0.30, 0.0), dcol_g, Color.WHITE, 14, 5.2, 3.6, 0.24, 8.5)
			var bfl: Node3D = entry.get("burst_fl") as Node3D
			var bmt: ShaderMaterial = entry.get("burst_mat") as ShaderMaterial
			if bfl != null and bmt != null:
				if post_t < 0.34:
					bfl.visible = true
					bmt.set_shader_parameter("prog", post_t / 0.34)
				else:
					bfl.visible = false
	elif vk == "bullet_rain":
		var zdur: float = float(entry.get("zone_dur", 3.20))
		var elapsed_r: float = prog * zdur
		# Keep the translucent slow-rune ground zone smoothly readable across the ENTIRE 3.2s, fading gently at the end!
		var z_prog: float = 0.28
		if elapsed_r < 0.20:
			z_prog = lerpf(0.04, 0.28, elapsed_r / 0.20)
		elif zdur - elapsed_r < 0.48:
			z_prog = lerpf(0.28, 1.00, 1.0 - (zdur - elapsed_r) / 0.48)
		for zm in entry["zone_mats"]:
			(zm as ShaderMaterial).set_shader_parameter("prog", z_prog)
		(entry["seal_mi"] as Node3D).rotation.y = elapsed_r * 0.55
		(entry["outer_mi"] as Node3D).rotation.y = -elapsed_r * 0.35
		# Update each wave's shared ShaderMaterial prog ONCE cleanly (eliminates intra-wave backwards prog popping!)
		var rdur_u: float = float(entry.get("rain_dur", 0.90))
		var w_smats: Array = entry.get("wave_streak_mats", []) as Array
		for wi_s in range(w_smats.size()):
			var wt0: float = float(wi_s) * (rdur_u * 0.34)
			var wu: float = clampf((elapsed_r - wt0) / 0.42, 0.0, 1.0)
			(w_smats[wi_s] as ShaderMaterial).set_shader_parameter("prog", wu * 0.85)
		var w_pmats: Array = entry.get("wave_splash_mats", []) as Array
		for wi_p in range(w_pmats.size()):
			var pt0: float = float(wi_p) * (rdur_u * 0.34) + 0.14
			var pu: float = clampf((elapsed_r - pt0) / 0.38, 0.0, 1.0)
			(w_pmats[wi_p] as ShaderMaterial).set_shader_parameter("prog", pu)
		for st in entry["streaks"]:
			var t0: float = float(st["t0"])
			var sdur: float = float(st["dur"])
			var sn: Node3D = st["node"] as Node3D
			if elapsed_r >= t0 and elapsed_r <= t0 + sdur:
				var u_s: float = (elapsed_r - t0) / sdur
				sn.visible = true
				sn.position = Vector3(float(st["x"]), lerpf(6.2, 0.35, u_s), float(st["z"]) - (1.0 - u_s) * 1.15)
			else:
				sn.visible = false
		for sp in entry["splashes"]:
			var ts0: float = float(sp["t0"])
			var spdur: float = float(sp["dur"])
			var spn: Node3D = sp["node"] as Node3D
			if elapsed_r >= ts0 and elapsed_r <= ts0 + spdur:
				var u_sp: float = (elapsed_r - ts0) / spdur
				spn.visible = true
				var sc_sp: float = lerpf(0.32, 1.18, u_sp)
				_scale_xz_base(spn, sc_sp)
			else:
				spn.visible = false
	elif vk == "sonic_shot":
		for r in entry["rings"]:
			var rn: Node3D = r["node"] as Node3D
			var idx: int = int(r["idx"])
			var local_p: float = clampf(prog * 1.4 - float(idx) * 0.16, 0.0, 1.0)
			var sc_r: float = lerpf(0.65, 1.24, local_p)
			rn.scale = Vector3(sc_r, sc_r, 1.0)
			rn.position.z = float(r["z0"]) + local_p * 0.42
	elif vk == "shockwave":
		var br: float = float(entry["base_rad"])
		var orb: Node3D = entry["orb"] as Node3D
		var o_sc: float = br * 0.44 * lerpf(0.55, 1.08, pow(prog, 0.42))
		orb.scale = Vector3(o_sc, o_sc, o_sc)
		var r1: Node3D = entry["ring1"] as Node3D
		var r_sc: float = lerpf(0.38, 1.12, pow(prog, 0.45))
		_scale_xz_base(r1, r_sc)
	elif vk == "vortex":
		var fn: Node3D = entry["funnel"] as Node3D
		fn.rotation.y = -prog * TAU * 2.1
	elif vk == "lightning_strike":
		var sky_d: Node3D = entry["sky_disc"] as Node3D
		sky_d.rotation.y = prog * 1.4
		var grd_d: Node3D = entry["grd_disc"] as Node3D
		var g_sc: float = lerpf(0.52, 1.06, pow(prog, 0.42))
		_scale_xz_base(grd_d, g_sc)
		var bn: Node3D = entry["bolt_n"] as Node3D
		var bw: float = lerpf(1.12, 0.42, prog)
		bn.scale = Vector3(bw, 1.0, bw)
	elif vk == "party_aura_wave":
		if entry.get("pa_q") != null:
			var pa_q: Node3D = entry["pa_q"] as Node3D
			var sc_pa: float = lerpf(0.22, 1.04, 1.0 - pow(1.0 - prog, 2.2))
			_scale_xz_base(pa_q, sc_pa)
			pa_q.rotation.y = prog * 0.55
	elif vk == "chest_pulse":
		if int(entry.get("owner_uid", -1)) == int(sim.hero.get("uid", 0)):
			var hp_cp: Vector2 = sim.hero["pos"] as Vector2
			root.position = Overlay.sim_to_3d(hp_cp, _surf_y(hp_cp, float(sim.hero.get("elev_y", 0.0))))
		var g_sc: float = lerpf(0.32, 1.04, pow(prog, 0.44))
		if entry.get("grd_mi") != null:
			var gmi: Node3D = entry["grd_mi"] as Node3D
			_scale_xz_base(gmi, g_sc)
			gmi.rotation.y = prog * 0.9
		if entry.get("out_mi") != null:
			var omi: Node3D = entry["out_mi"] as Node3D
			var ob_sz: float = float(entry.get("out_base", 1.0))
			var o_sc: float = ob_sz * lerpf(0.36, 1.12, pow(prog, 0.46))
			omi.scale = Vector3(o_sc, 1.0, o_sc)
		if entry.get("spin_n") != null:
			var spn: Node3D = entry["spin_n"] as Node3D
			var st_c: String = str(entry.get("style", ""))
			if st_c in ["lifesteal", "blood_curse"]:
				spn.rotation.y = prog * TAU * 1.45
				spn.position.y = prog * 0.52
			elif st_c in ["paladin_reflect", "thorns_aegis"]:
				spn.rotation.y = prog * 1.6
				var psc_r: float = lerpf(0.68, 1.08, pow(prog, 0.35))
				spn.scale = Vector3(psc_r, 1.0, psc_r)
			else:
				spn.rotation.y = prog * 0.45
				var h_sc: float = lerpf(0.25, 1.05, minf(1.0, prog * 2.4))
				spn.scale = Vector3(1.0, h_sc, 1.0)
		for rr in entry["rise_rings"]:
			var rmi: Node3D = rr["node"] as Node3D
			var ridx: int = int(rr["idx"])
			var rp: float = clampf(prog * 1.25 - float(ridx) * 0.16, 0.0, 1.0)
			rmi.position.y = 0.24 + rp * 1.55
			rmi.rotation.y = (1.0 if ridx % 2 == 0 else -1.0) * prog * 4.2
			var rsc: float = lerpf(0.76, 1.16, rp)
			rmi.scale = Vector3(rsc, 1.0, rsc)
			var rc: Color = rr["col"] as Color
			(rr["mat"] as StandardMaterial3D).albedo_color = Color(rc.r, rc.g, rc.b, sin(rp * PI) * 0.72)
	elif vk == "smoke_zone":
		var zdur: float = float(entry.get("zone_dur", 2.20))
		var el_m: float = prog * zdur
		var z_prog: float = 0.26
		if el_m < 0.16:
			z_prog = lerpf(0.05, 0.26, el_m / 0.16)
		elif zdur - el_m < 0.45:
			z_prog = lerpf(0.26, 1.00, 1.0 - (zdur - el_m) / 0.45)
		for zm in entry["zone_mats"]:
			(zm as ShaderMaterial).set_shader_parameter("prog", z_prog)
		(entry["seal_mi"] as Node3D).rotation.y = el_m * 0.36
		if entry.get("mist_fun") != null:
			(entry["mist_fun"] as Node3D).rotation.y = -el_m * 1.4
	elif vk == "heal_pulse":
		if int(entry.get("owner_uid", -1)) == int(sim.hero.get("uid", 0)):
			var hp_hl: Vector2 = sim.hero["pos"] as Vector2
			root.position = Overlay.sim_to_3d(hp_hl, _surf_y(hp_hl, float(sim.hero.get("elev_y", 0.0))))
		if entry.get("ring_mi") != null:
			var rmi_g: Node3D = entry["ring_mi"] as Node3D
			var r_sc: float = lerpf(0.38, 1.08, pow(prog, 0.42))
			_scale_xz_base(rmi_g, r_sc)
			rmi_g.rotation.y = prog * 0.9
		if entry.get("wing_n") != null:
			var wn: Node3D = entry["wing_n"] as Node3D
			var wsc: float = lerpf(0.65, 1.18, pow(prog, 0.40))
			wn.scale = Vector3(wsc, wsc, wsc)
		for rr in entry["rise_rings"]:
			var rn: Node3D = rr["node"] as Node3D
			var rp: float = clampf(prog * 1.32 - float(rr["idx"]) * 0.18, 0.0, 1.0)
			rn.position.y = 0.18 + rp * 1.75
			var sc_h: float = lerpf(0.84, 1.16, rp)
			rn.scale = Vector3(sc_h, 1.0, sc_h)
			var rc: Color = rr["col"] as Color
			(rr["mat"] as StandardMaterial3D).albedo_color = Color(rc.r, rc.g, rc.b, sin(rp * PI) * 0.62)
	elif vk == "dash_burst":
		var rmi_d: Node3D = entry["ring_mi"] as Node3D
		var dsc: float = lerpf(0.45, 1.25, pow(prog, 0.42))
		_scale_xz_base(rmi_d, dsc)
		for st_d in entry["streaks"]:
			var s_nd: Node3D = st_d["node"] as Node3D
			s_nd.position = Vector3(float(st_d["ox"]), float(st_d["oy"]), lerpf(0.35, 2.35, pow(prog, 0.55)))
			var sl_s: float = lerpf(1.75, 0.55, prog)
			s_nd.scale = Vector3(0.24, sl_s, 1.0)
	elif vk == "anchor_seal":
		if int(entry.get("owner_uid", -1)) == int(sim.hero.get("uid", 0)):
			var hp_an: Vector2 = sim.hero["pos"] as Vector2
			root.position = Overlay.sim_to_3d(hp_an, _surf_y(hp_an, float(sim.hero.get("elev_y", 0.0))))
		var smi: Node3D = entry["seal_mi"] as Node3D
		var asc: float = lerpf(0.55, 1.05, pow(prog, 0.35))
		_scale_xz_base(smi, asc)
		if entry.get("anchor_n") != null:
			var an_nd: Node3D = entry["anchor_n"] as Node3D
			var aw: float = lerpf(1.25, 0.42, prog)
			an_nd.scale = Vector3(aw, 1.0, aw)
	elif vk == "hat_cleanse":
		if int(entry.get("owner_uid", -1)) == int(sim.hero.get("uid", 0)):
			var hp_hc: Vector2 = sim.hero["pos"] as Vector2
			root.position = Overlay.sim_to_3d(hp_hc, _surf_y(hp_hc, float(sim.hero.get("elev_y", 0.0))))
		var rmi_c: Node3D = entry["ring_mi"] as Node3D
		var sc_c: float = lerpf(0.32, 1.12, pow(prog, 0.42))
		_scale_xz_base(rmi_c, sc_c)
		rmi_c.rotation.y = prog * 1.3
		var dm_c: Node3D = entry["dome"] as Node3D
		var dsc_c: float = lerpf(0.62, 1.24, pow(prog, 0.38))
		dm_c.scale = Vector3(dsc_c, dsc_c * 0.90, dsc_c)
		dm_c.position.y = 0.56
		for rr in entry["rise_rings"]:
			var rn: Node3D = rr["node"] as Node3D
			var rp: float = clampf(prog * 1.35 - float(rr["idx"]) * 0.16, 0.0, 1.0)
			rn.position.y = 0.45 + rp * 1.45
			var sc_r: float = lerpf(0.75, 1.45, rp)
			rn.scale = Vector3(sc_r, 1.0, sc_r)
			var rc: Color = rr["col"] as Color
			(rr["mat"] as StandardMaterial3D).albedo_color = Color(rc.r, rc.g, rc.b, sin(rp * PI) * 0.80)
	elif vk == "hat_vanish":
		if int(entry.get("owner_uid", -1)) == int(sim.hero.get("uid", 0)):
			var hp_hv: Vector2 = sim.hero["pos"] as Vector2
			root.position = Overlay.sim_to_3d(hp_hv, _surf_y(hp_hv, float(sim.hero.get("elev_y", 0.0))))
		if entry.get("v_fun") != null:
			var vf: Node3D = entry["v_fun"] as Node3D
			vf.rotation.y = prog * 4.5
			var vsc: float = lerpf(0.85, 1.38, prog)
			vf.scale = Vector3(vsc, lerpf(0.75, 1.15, prog), vsc)
	elif vk == "hat_medic_beam":
		if int(entry.get("owner_uid", -1)) == int(sim.hero.get("uid", 0)):
			var hp_hm: Vector2 = sim.hero["pos"] as Vector2
			root.position = Overlay.sim_to_3d(hp_hm, _surf_y(hp_hm, float(sim.hero.get("elev_y", 0.0))))
		var rmi_m: Node3D = entry["ring_mi"] as Node3D
		var sc_m: float = lerpf(0.40, 1.08, pow(prog, 0.44))
		_scale_xz_base(rmi_m, sc_m)
		for rr in entry["rise_rings"]:
			var rn: Node3D = rr["node"] as Node3D
			var rp: float = clampf(prog * 1.30 - float(rr["idx"]) * 0.18, 0.0, 1.0)
			rn.position.y = 0.16 + rp * 1.60
			var sc_h: float = lerpf(0.84, 1.10, rp)
			rn.scale = Vector3(sc_h, 1.0, sc_h)
			var rc: Color = rr["col"] as Color
			(rr["mat"] as StandardMaterial3D).albedo_color = Color(rc.r, rc.g, rc.b, sin(rp * PI) * 0.74)
	elif vk == "hat_iron_guard":
		if int(entry.get("owner_uid", -1)) == int(sim.hero.get("uid", 0)):
			var hp_hi: Vector2 = sim.hero["pos"] as Vector2
			root.position = Overlay.sim_to_3d(hp_hi, _surf_y(hp_hi, float(sim.hero.get("elev_y", 0.0))))
		if entry.get("ring_mi") != null:
			var rmi_i: Node3D = entry["ring_mi"] as Node3D
			var sc_i: float = lerpf(0.48, 1.08, pow(prog, 0.36))
			_scale_xz_base(rmi_i, sc_i)
			rmi_i.rotation.y = prog * 0.75
		var dm_i: Node3D = entry["dome"] as Node3D
		var dsc_i: float = lerpf(0.74, 1.18, pow(prog, 0.36))
		dm_i.scale = Vector3(dsc_i, dsc_i * 0.90, dsc_i)
		dm_i.position.y = 0.56
	elif vk == "perfect_dodge":
		var br_p: float = float(entry["base_rad"])
		var dn_p: Node3D = entry["dome"] as Node3D
		var ds_p: float = lerpf(0.32, br_p * 0.72, pow(prog, 0.38))
		dn_p.scale = Vector3(ds_p, ds_p * 0.78, ds_p)
		dn_p.position.y = 0.52
		var rn_p: Node3D = entry["ring_n"] as Node3D
		var rs_p: float = lerpf(0.35, 1.16, pow(prog, 0.40))
		_scale_xz_base(rn_p, rs_p)
		rn_p.rotation.y = prog * 1.8
	elif vk in ["armor_break", "death_shatter"]:
		var rn_s: Node3D = entry["ring_n"] as Node3D
		var rs_s: float = lerpf(0.32, 1.24, pow(prog, 0.42))
		_scale_xz_base(rn_s, rs_s)
		if entry.get("flash_n") != null:
			var fl_n: Node3D = entry["flash_n"] as Node3D
			if vk == "death_shatter":
				var fp_d: float = clampf(prog * 3.6, 0.0, 1.0)
				fl_n.visible = prog < 0.30
				var f_sc_d: float = lerpf(0.65, 1.55, fp_d)
				_scale_xy_base(fl_n, f_sc_d, 1.0)
			else:
				var f_sc: float = lerpf(0.75, 1.35, minf(1.0, prog * 2.6))
				_scale_xy_base(fl_n, f_sc, 1.0)
		if entry.has("rockman_orbs"):
			var orbs_a: Array = entry["rockman_orbs"] as Array
			var ease_out: float = 1.0 - pow(1.0 - prog, 1.65)
			var shrink_end: float = 1.0 - smoothstep(0.74, 1.0, prog)
			for ob in orbs_a:
				var omi: MeshInstance3D = ob["mi"] as MeshInstance3D
				var od: Vector3 = ob["dir"] as Vector3
				var odist: float = float(ob["dist"]) * ease_out
				var olift: float = float(ob["lift"]) * sin(prog * PI * 0.72)
				omi.position = Vector3(od.x * odist, 0.72 + olift, od.z * odist)
				var pulse_sz: float = float(ob["sz"]) * (0.82 + 0.30 * absf(sin(prog * 22.0 + float(ob["ph"])))) * shrink_end
				omi.scale = Vector3(pulse_sz, pulse_sz, pulse_sz)
		if entry.get("pillar_n") != null:
			var pl_n: Node3D = entry["pillar_n"] as Node3D
			var pw_s: float = lerpf(1.18, 0.22, prog)
			pl_n.scale = Vector3(pw_s, lerpf(0.55, 1.25, minf(1.0, prog * 2.2)), pw_s)
	elif vk == "hit_light_burst":
		var rq_i: Node3D = entry.get("ray_q") as Node3D
		if rq_i != null:
			var bsz_i: float = float(entry.get("base_sz", 1.6))
			var sc_i: float = bsz_i * lerpf(0.68, 1.24, 1.0 - pow(1.0 - prog, 2.2))
			rq_i.scale = Vector3(sc_i, sc_i, sc_i)
	elif vk == "finisher_burst":
		var rn_f: Node3D = entry["ring_n"] as Node3D
		var rs_f: float = lerpf(0.45, 1.26, pow(prog, 0.35))
		_scale_xz_base(rn_f, rs_f)
	elif vk == "mech_burst":
		if int(entry.get("owner_uid", -1)) == int(sim.hero.get("uid", 0)):
			var hp_mb: Vector2 = sim.hero["pos"] as Vector2
			root.position = Overlay.sim_to_3d(hp_mb, _surf_y(hp_mb) + 0.08)
		var br: float = float(entry["base_rad"])
		var dn: Node3D = entry.get("dome") as Node3D
		if dn != null:
			var ds: float = lerpf(0.35, br * 0.64, pow(prog, 0.42))
			dn.scale = Vector3(ds, ds * 0.72, ds)
		var rn: Node3D = entry["ring_n"] as Node3D
		var rs: float = lerpf(0.38, 1.12, pow(prog, 0.45))
		_scale_xz_base(rn, rs)


func _build_unit_debuff_rig() -> Dictionary:
	## Builds a lightweight reusable 3D Debuff Indicator Bundle for any Hero/Monster (5 unmistakable 3D states!):
	## 1) Stun: 3 golden 3D stars orbiting overhead
	## 2) Slow: 4 icy cyan frost crystals gripping ankles
	## 3) Armor Break: cracked split golden-crimson 3D shield rotating beside shoulder
	## 4) Poison / Anti-Heal: 4 rising toxic violet-emerald bubbles
	## 5) Taunt: pulsing crimson 3D `!` mark overhead
	var root := Node3D.new()
	add_child(root)

	# 1. Overhead Spinning Golden 4-Point Anime Stun Stars + Delicate Halo Ring
	var stun_piv := Node3D.new()
	stun_piv.visible = false
	var st_m := StandardMaterial3D.new()
	st_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	st_m.albedo_color = Color(1.00, 0.90, 0.26)
	var st_halo_m := StandardMaterial3D.new()
	st_halo_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	st_halo_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	st_halo_m.albedo_color = Color(1.00, 0.88, 0.32, 0.72)
	var st_halo_mi := MeshInstance3D.new()
	var st_tm := TorusMesh.new()
	st_tm.inner_radius = 0.30; st_tm.outer_radius = 0.335; st_tm.rings = 22; st_tm.ring_segments = 6
	st_halo_mi.mesh = st_tm; st_halo_mi.material_override = st_halo_m
	st_halo_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stun_piv.add_child(st_halo_mi)
	var st_bar_h := BoxMesh.new(); st_bar_h.size = Vector3(0.22, 0.055, 0.055)
	var st_bar_v := BoxMesh.new(); st_bar_v.size = Vector3(0.055, 0.22, 0.055)
	for si in range(3):
		var a: float = float(si) * (TAU / 3.0)
		var star_nd := Node3D.new()
		star_nd.position = Vector3(cos(a) * 0.33, 0.04, sin(a) * 0.33)
		star_nd.rotation.y = -a + PI * 0.5
		var s1 := MeshInstance3D.new(); s1.mesh = st_bar_h; s1.material_override = st_m; s1.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var s2 := MeshInstance3D.new(); s2.mesh = st_bar_v; s2.material_override = st_m; s2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		star_nd.add_child(s1); star_nd.add_child(s2)
		stun_piv.add_child(star_nd)
	root.add_child(stun_piv)

	# 2. Sleek Faceted Ankle Icy Frost Crystals + Frost Floor Ring (Slow / Heavy Slow)
	var slow_piv := Node3D.new()
	slow_piv.visible = false
	var sl_m := StandardMaterial3D.new()
	sl_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sl_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sl_m.albedo_color = Color(0.50, 0.92, 1.00, 0.88)
	var sl_ring_mi := MeshInstance3D.new()
	var sl_tm := TorusMesh.new()
	sl_tm.inner_radius = 0.34; sl_tm.outer_radius = 0.39; sl_tm.rings = 22; sl_tm.ring_segments = 6
	sl_ring_mi.mesh = sl_tm; sl_ring_mi.material_override = sl_m; sl_ring_mi.position.y = 0.06
	sl_ring_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	slow_piv.add_child(sl_ring_mi)
	var sl_cyl := CylinderMesh.new()
	sl_cyl.top_radius = 0.012; sl_cyl.bottom_radius = 0.055; sl_cyl.height = 0.24; sl_cyl.radial_segments = 5
	for fi in range(4):
		var a: float = float(fi) * (PI * 0.5) + 0.4
		var cmi := MeshInstance3D.new()
		cmi.mesh = sl_cyl
		cmi.material_override = sl_m
		cmi.position = Vector3(cos(a) * 0.37, 0.13, sin(a) * 0.37)
		cmi.rotation = Vector3(-sin(a) * 0.36, -a, cos(a) * 0.36)
		cmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		slow_piv.add_child(cmi)
	root.add_child(slow_piv)

	# 3. Persistent 3D Fresnel Shield Barrier Dome + Rotating Floor Shield Ring (Stays active on ANY unit while `shield > 0.5`!)
	# (Tiny shoulder armor-break box removed — Armor Break is now an unmistakable fiery orange-red body color recolor!)
	var sh_piv := Node3D.new()
	sh_piv.visible = false
	var sh_dome_mat := _make_dome_mat(Color(0.46, 0.90, 1.00), Color(0.95, 0.99, 1.00), 0.78)
	sh_dome_mat.set_shader_parameter("prog", 0.34)
	var sh_dome_mi := MeshInstance3D.new()
	sh_dome_mi.mesh = _mesh_unit_sphere
	sh_dome_mi.material_override = sh_dome_mat
	sh_dome_mi.position.y = 0.56
	sh_dome_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sh_piv.add_child(sh_dome_mi)
	var sh_ring_m := StandardMaterial3D.new()
	sh_ring_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sh_ring_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sh_ring_m.albedo_color = Color(0.54, 0.94, 1.00, 0.84)
	var sh_ring_mi := MeshInstance3D.new()
	var sh_tm := TorusMesh.new()
	sh_tm.inner_radius = 0.62; sh_tm.outer_radius = 0.70; sh_tm.rings = 24; sh_tm.ring_segments = 6
	sh_ring_mi.mesh = sh_tm; sh_ring_mi.material_override = sh_ring_m
	sh_ring_mi.position.y = 0.10
	sh_ring_mi.scale = Vector3(1.0, 0.35, 1.0)
	sh_ring_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sh_piv.add_child(sh_ring_mi)
	root.add_child(sh_piv)

	# 4. Rising Toxic Poison / Anti-Heal Bubbles
	var pois_piv := Node3D.new()
	pois_piv.visible = false
	var ps_m1 := StandardMaterial3D.new()
	ps_m1.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ps_m1.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ps_m1.albedo_color = Color(0.56, 0.94, 0.26, 0.85)
	var ps_m2 := StandardMaterial3D.new()
	ps_m2.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ps_m2.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ps_m2.albedo_color = Color(0.74, 0.28, 0.96, 0.85)
	var ps_sp := SphereMesh.new()
	ps_sp.radius = 0.09; ps_sp.height = 0.18; ps_sp.radial_segments = 8; ps_sp.rings = 4
	var bubbles: Array[MeshInstance3D] = []
	for pbi in range(4):
		var bmi := MeshInstance3D.new()
		bmi.mesh = ps_sp
		bmi.material_override = ps_m1 if (pbi % 2 == 0) else ps_m2
		bmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pois_piv.add_child(bmi)
		bubbles.append(bmi)
	root.add_child(pois_piv)

	# 5. Overhead Pulsing Crimson `!` Taunt Mark
	var taunt_piv := Node3D.new()
	taunt_piv.visible = false
	var tn_m := StandardMaterial3D.new()
	tn_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tn_m.albedo_color = Color(1.00, 0.24, 0.28)
	var bar_m := MeshInstance3D.new()
	var bar_b := BoxMesh.new(); bar_b.size = Vector3(0.09, 0.30, 0.09)
	bar_m.mesh = bar_b; bar_m.material_override = tn_m; bar_m.position.y = 0.20
	bar_m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	taunt_piv.add_child(bar_m)
	var dot_m := MeshInstance3D.new()
	var dot_b := BoxMesh.new(); dot_b.size = Vector3(0.09, 0.09, 0.09)
	dot_m.mesh = dot_b; dot_m.material_override = tn_m; dot_m.position.y = -0.02
	dot_m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	taunt_piv.add_child(dot_m)
	root.add_child(taunt_piv)

	return {
		"root": root, "stun": stun_piv, "slow": slow_piv,
		"shield": sh_piv, "shield_dome": sh_dome_mi, "shield_ring": sh_ring_mi,
		"poison": pois_piv, "bubbles": bubbles, "taunt": taunt_piv,
	}


func _sync_unit_debuffs_3d(sim, remote_units: Array = []) -> void:
	## Keeps crisp 3D Debuff Status Indicators (Stun Stars, Slow Crystals, Cracked Armor Shield, Poison Bubbles, Taunt `!`) synced via ZERO-ALLOCATION Object Pool!
	var units: Array[Dictionary] = []
	var hpos_db: Vector2 = sim.hero.get("pos", Vector2(52.0, 52.0)) as Vector2 if not sim.hero.is_empty() else Vector2(52.0, 52.0)
	if not sim.hero.is_empty():
		units.append(sim.hero)
	for m in sim.monsters:
		units.append(m)
	for ru in remote_units:
		if ru is Dictionary:
			units.append(ru as Dictionary)

	var seen_u: Dictionary = {}
	var t_now: float = float(sim.sim_time)
	var db_cap: int = 6 if mobile_cool_vfx else (8 if _crowd_lod_tier >= 2 else 24)
	for u in units:
		if not bool(u.get("alive", false)):
			continue
		# Never leak 3D shield domes / frost / stun / poison / taunt on vanished enemy PvP fighters!
		if bool(u.get("is_player_fighter", false)) and str(u.get("team", "")) != "ally" and float(u.get("buff_vanish_t", 0.0)) > 0.02:
			continue
		var has_stun: bool = float(u.get("stun_t", 0.0)) > 0.04
		var has_slow: bool = maxf(float(u.get("slow_t", 0.0)), float(u.get("heavy_slow_t", 0.0))) > 0.04
		var has_shield: bool = float(u.get("shield", 0.0)) > 0.5
		var has_pois: bool = float(u.get("anti_heal_t", 0.0)) > 0.04
		var has_taunt: bool = float(u.get("taunted_t", 0.0)) > 0.04
		if not (has_stun or has_slow or has_shield or has_pois or has_taunt):
			continue
		var upos_db: Vector2 = u["pos"] as Vector2
		var uid: int = int(u.get("uid", u.get("peer_id", -1)))
		if uid != 0 and (mobile_cool_vfx or _crowd_lod_tier >= 2) and hpos_db.distance_squared_to(upos_db) > (12.0 * 12.0):
			continue
		if not _unit_debuffs_3d.has(uid) and seen_u.size() >= db_cap:
			continue
		seen_u[uid] = true
		if not _unit_debuffs_3d.has(uid):
			var pooled_rig: Dictionary = _debuff_rig_pool.pop_back() if not _debuff_rig_pool.is_empty() else _build_unit_debuff_rig()
			var pr_nd: Node3D = pooled_rig["root"] as Node3D
			pr_nd.visible = true
			_unit_debuffs_3d[uid] = pooled_rig
		var dr: Dictionary = _unit_debuffs_3d[uid]
		var r_nd: Node3D = dr["root"] as Node3D
		var db_y: float = float(surface_y_sampler.call(upos_db.x, upos_db.y)) if surface_y_sampler.is_valid() else (float(u.get("elev_y", 0.0)) + (0.08 if flat_arena_mode else 0.0))
		r_nd.position = Overlay.sim_to_3d(upos_db, db_y)
		var is_big: bool = (float(u.get("mech_active_t", 0.0)) > 0.0) or (float(u.get("radius", 0.55)) > 0.90)
		var head_y: float = 1.92 if is_big else 1.32

		var stun_n: Node3D = dr["stun"] as Node3D
		stun_n.visible = has_stun
		if has_stun:
			stun_n.position.y = head_y + 0.18
			stun_n.scale = Vector3(1.38, 1.38, 1.38)
			stun_n.rotation.y = t_now * 5.6

		var slow_n: Node3D = dr["slow"] as Node3D
		slow_n.visible = has_slow
		if has_slow:
			slow_n.scale = Vector3(1.22, 1.22, 1.22)
			slow_n.rotation.y = -t_now * 1.6

		var sh_n: Node3D = dr["shield"] as Node3D
		sh_n.visible = has_shield
		if has_shield:
			var sh_pulse: float = 0.96 + 0.05 * sin(t_now * 6.5)
			var sh_sc: float = (1.36 if is_big else 0.98) * sh_pulse
			var sh_dm: Node3D = dr["shield_dome"] as Node3D
			sh_dm.position.y = 0.86 if is_big else 0.62
			sh_dm.scale = Vector3(sh_sc * 0.88, sh_sc * 0.82, sh_sc * 0.88)
			var sh_rn: Node3D = dr["shield_ring"] as Node3D
			sh_rn.scale = Vector3(sh_sc * 1.10, 0.35, sh_sc * 1.10)
			sh_rn.rotation.y = t_now * 2.2

		var pois_n: Node3D = dr["poison"] as Node3D
		pois_n.visible = has_pois
		if has_pois:
			var b_arr: Array = dr["bubbles"] as Array
			for pbi in range(b_arr.size()):
				var bmi: MeshInstance3D = b_arr[pbi] as MeshInstance3D
				var ph: float = fmod(t_now * 1.15 + float(pbi) * 0.25, 1.0)
				var ang_p: float = float(pbi) * (PI * 0.5) + t_now * 1.4
				bmi.position = Vector3(cos(ang_p) * 0.36, 0.20 + ph * 1.05, sin(ang_p) * 0.36)
				var bsc: float = sin(ph * PI) * 1.15
				bmi.scale = Vector3(bsc, bsc, bsc)

		var taunt_n: Node3D = dr["taunt"] as Node3D
		taunt_n.visible = has_taunt
		if has_taunt:
			taunt_n.position.y = head_y + (0.48 if has_stun else 0.18) + sin(t_now * 10.0) * 0.06
			taunt_n.rotation.y = t_now * 2.5

	for old_uid in _unit_debuffs_3d.keys():
		if not seen_u.has(old_uid):
			var old_rig: Dictionary = _unit_debuffs_3d[old_uid]
			var rnd: Node3D = old_rig.get("root") as Node3D
			if rnd != null and is_instance_valid(rnd):
				rnd.visible = false
				_debuff_rig_pool.append(old_rig)
			_unit_debuffs_3d.erase(old_uid)
