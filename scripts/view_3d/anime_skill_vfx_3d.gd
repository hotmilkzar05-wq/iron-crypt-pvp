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
const MAX_ACTIVE_VFX: int = 28

var _last_hero_elev_y: float = 0.0
var flat_arena_mode: bool = false

func _surf_y(sim_pos: Vector2, ref_y: float = -999.0) -> float:
	if flat_arena_mode:
		return 0.09 # Flush above flat 88x56m GvG Battlefield floor (never sinks into Town Lagoon or floats on East Plateau!)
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
	return force_lite_vfx or OS.has_feature("web")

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
var _prewarm_root: Node3D = null
var _prewarm_queue: Array = []
var _prewarm_cam: Camera3D = null
var _prewarm_tick: int = 0


func prewarm_web_shaders(cam_ref: Camera3D) -> void:
	## Staggered 1-shader-per-2-frames WebGL2 prewarm (ZERO Windows GPU TDR freeze on frame 1!)
	_ensure_shared_assets()
	if cam_ref == null:
		return
	_prewarm_cam = cam_ref
	_prewarm_queue = [
		_sh_min_ribbon, _sh_min_dome, _sh_min_orb_blast, _sh_min_ring,
		_sh_min_flame, _sh_min_vortex, _sh_min_beam, _sh_telegraph,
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
			var mi := MeshInstance3D.new()
			mi.mesh = qm
			mi.material_override = sm
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.position = _prewarm_cam.global_position - _prewarm_cam.global_transform.basis.z * 3.0
			_prewarm_root.add_child(mi)
			add_child(_prewarm_root)
			_prewarm_tick = 2


static func _ensure_shared_assets() -> void:
	if _sh_min_ribbon == null:
		_sh_min_ribbon = Shader.new()
		_sh_min_ribbon.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

uniform vec4 col_glow : source_color = vec4(1.00, 0.72, 0.36, 1.0);
uniform vec4 col_core : source_color = vec4(1.00, 0.98, 0.92, 1.0);
uniform float prog = 0.0;
uniform float intensity = 0.85;

void fragment() {
	// UV.x = 0 (tail) -> 1 (leading tip), UV.y = 0 (inner) -> 1 (outer cutting edge)
	float u = UV.x;
	float v = UV.y;
	float lead = smoothstep(0.0, 0.20, prog * 2.2 + 0.45 - u * 0.65);
	float tail_fade = smoothstep(prog * 0.88 - 0.16, prog * 0.88 + 0.22, u);
	// Razor-sleek tapered crescent profile
	float taper = sin(clamp(u, 0.0, 1.0) * 3.14159);
	float half_w = 0.46 * pow(max(0.001, taper), 0.60);
	float d = abs(v - 0.56);
	float body = smoothstep(half_w, half_w * 0.18, d);
	// Bright silky outer cutting highlight
	float edge_hi = smoothstep(0.55, 0.92, v) * smoothstep(half_w * 0.92, half_w * 0.12, d);
	// Crisp Anime Ink-Edged Stylized Slash (dark hue contrast rim + vivid saturated body + razor-white cutting edge!)
	float ink_edge = smoothstep(half_w * 0.45, half_w * 0.92, d) * smoothstep(half_w, half_w * 0.72, d);
	float streak = 0.84 + 0.16 * sin(v * 22.0 + u * 8.0);
	float a = body * lead * tail_fade * streak * clamp((1.0 - prog) * 2.6, 0.0, 1.0) * intensity;
	if (a <= 0.006) {
		discard;
	}
	vec3 ink_col = col_glow.rgb * 0.22;
	vec3 rgb = mix(col_glow.rgb, col_core.rgb, clamp(edge_hi * 0.78, 0.0, 1.0));
	rgb = mix(rgb, ink_col, clamp(ink_edge * 0.72, 0.0, 0.75));
	ALBEDO = rgb;
	ALPHA = clamp(a * (1.0 + ink_edge * 0.30), 0.0, 0.96);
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
	float al = clamp(glow * 0.75 + core * 0.55, 0.0, 1.0) * fade * intensity;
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
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform vec4 col_outer : source_color = vec4(0.58, 0.36, 1.00, 1.0);
uniform vec4 col_mid   : source_color = vec4(0.38, 0.94, 1.00, 1.0);
uniform float prog = 0.0;
uniform float intensity = 1.0;

void fragment() {
	// Sheet 2 Bottom-Left: Airy translucent swirling violet-cyan light-ribbon funnel!
	float u = UV.x;
	float v = UV.y;
	float sp1 = fract(u * 2.0 + v * 2.4 - prog * 3.2);
	float sp2 = fract(u * 3.0 + v * 1.6 - prog * 2.4 + 0.35);
	float rib1 = smoothstep(0.24, 0.0, abs(sp1 - 0.5));
	float rib2 = smoothstep(0.18, 0.0, abs(sp2 - 0.5)) * 0.55;
	float env = smoothstep(0.0, 0.14, v) * smoothstep(1.0, 0.80, v);
	float fade = clamp((1.0 - prog) * 2.5, 0.0, 1.0);
	float al = clamp((rib1 * 0.55 + rib2 * 0.35) * env, 0.0, 1.0) * fade * intensity;
	if (al <= 0.006) {
		discard;
	}
	vec3 rgb = mix(col_outer.rgb, col_mid.rgb, clamp(v * 0.58 + rib1 * 0.35, 0.0, 1.0));
	rgb = mix(rgb, vec3(0.95, 1.0, 1.0), pow(rib1, 3.0) * 0.55);
	ALBEDO = rgb;
	ALPHA = al * 0.92;
}
"""

	if _sh_min_beam == null:
		_sh_min_beam = Shader.new()
		_sh_min_beam.code = """
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform vec4 col_outer : source_color = vec4(0.34, 0.94, 1.00, 1.0);
uniform vec4 col_core  : source_color = vec4(1.00, 1.00, 1.00, 1.0);
uniform float prog = 0.0;
uniform float jag_amp = 0.18;
uniform float intensity = 1.0;

void fragment() {
	// Sheet 2 Top-Left & Bottom-Right: Razor-clean luminous beam / slender branching lightning bolt!
	float jag = sin(UV.y * 18.0 + prog * 14.0) * jag_amp + cos(UV.y * 37.0) * (jag_amp * 0.38);
	float dx = abs((UV.x - 0.5) * 2.0 - jag);
	float w_sc = mix(1.0, 0.45, prog);
	float halo = smoothstep(0.58 * w_sc, 0.0, dx) * 0.72;
	float core = smoothstep(0.20 * w_sc, 0.0, dx);
	float end_taper = smoothstep(0.0, 0.06, UV.y) * smoothstep(1.0, 0.94, UV.y);
	float fade = clamp((1.0 - prog) * 2.8, 0.0, 1.0);
	float al = clamp(halo + core * 0.75, 0.0, 1.0) * end_taper * fade * intensity;
	if (al <= 0.005) {
		discard;
	}
	vec3 rgb = mix(col_outer.rgb, col_core.rgb, core * 0.78);
	ALBEDO = rgb;
	ALPHA = al * 0.94;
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
	mi.material_override = mat
	mi.position.y = y_pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func _make_ring_mat(col_main: Color, col_acc: Color, pat: float) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = _sh_min_ring
	sm.set_shader_parameter("col_main", col_main)
	sm.set_shader_parameter("col_acc", col_acc)
	sm.set_shader_parameter("pattern_type", pat)
	sm.set_shader_parameter("prog", 0.0)
	return sm


static func _make_ribbon_mat(col_glow: Color, col_core: Color, intens: float = 0.84) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = _sh_min_ribbon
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


static func _make_beam_cross(width: float, length: float, col_outer: Color, col_core: Color, jag_amp: float) -> Dictionary:
	var holder := Node3D.new()
	var sm := ShaderMaterial.new()
	sm.shader = _sh_min_beam
	sm.set_shader_parameter("col_outer", col_outer)
	sm.set_shader_parameter("col_core", col_core)
	sm.set_shader_parameter("jag_amp", jag_amp)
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
	var root: Node3D = entry.get("root") as Node3D
	if root == null or not is_instance_valid(root):
		return
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		for ch in cur.get_children():
			stack.append(ch)
		if cur is MeshInstance3D:
			var mi: MeshInstance3D = cur as MeshInstance3D
			var mat: Material = mi.material_override
			if mat is ShaderMaterial:
				var sm: ShaderMaterial = mat as ShaderMaterial
				var cur_i = sm.get_shader_parameter("intensity")
				var base_i: float = float(cur_i) if (cur_i is float or cur_i is int) else 0.85
				if base_i <= 0.001:
					base_i = 0.85
				sm.set_shader_parameter("intensity", base_i * mult)
				sm.render_priority = mini(sm.render_priority, -1)
			elif mat is StandardMaterial3D:
				# Mutate instance-owned StandardMaterial3D in place (ZERO .duplicate() Metal/WebGL2 driver memory churn on iPhone 12!)
				var st_m: StandardMaterial3D = mat as StandardMaterial3D
				st_m.albedo_color.a *= mult
				st_m.render_priority = mini(st_m.render_priority, -1)


func sync_from_sim(sim, remote_units: Array = []) -> void:
	_ensure_shared_assets()
	_last_hero_elev_y = float(sim.hero.get("elev_y", 0.0)) if not sim.hero.is_empty() else 0.0
	var seen: Dictionary = {}
	var vfx_cap: int = 5 if mobile_cool_vfx else (18 if is_lite_vfx() else MAX_ACTIVE_VFX)

	for sv in sim.skill_vfx:
		var vid: int = int(sv.get("vid", 0))
		if vid <= 0:
			continue
		var vk: String = str(sv.get("kind", ""))
		if not (vk in ["whirlwind", "earth_shatter", "tomb_seal", "vortex", "lightning_strike", "shockwave", "sonic_shot", "chain_pull", "mech_burst", "bullet_rain", "grenade_lob", "chest_pulse", "smoke_zone", "heal_pulse", "anchor_seal", "hat_cleanse", "hat_vanish", "hat_medic_beam", "hat_iron_guard", "perfect_dodge", "armor_break", "death_shatter", "finisher_burst"]):
			continue
		seen[vid] = true
		if not _active.has(vid):
			var is_bot_v: bool = bool(sv.get("remote_bot", false))
			if _active.size() >= vfx_cap and not is_bot_v:
				for act_k in _active.keys():
					if bool(_active[act_k].get("remote_bot", false)):
						var ev_nd: Node3D = _active[act_k].get("root") as Node3D
						if ev_nd != null and is_instance_valid(ev_nd):
							ev_nd.queue_free()
						_active.erase(act_k)
						break
			if _active.size() >= vfx_cap:
				continue
			var entry: Dictionary = _spawn_skill_vfx_3d(sv)
			if not entry.is_empty():
				entry["remote_bot"] = is_bot_v
				if bool(sv.get("remote_mirror", false)):
					var r_mult: float = 0.86 if (bool(sv.get("remote_human", false)) or vk in ["heal_pulse", "mech_burst"]) else 0.62
					_dim_remote_vfx_entry(entry, r_mult)
				_active[vid] = entry
		if _active.has(vid):
			_update_vfx_3d(_active[vid], sv, sim)

	for fx in sim.slash_fx:
		if not bool(fx.get("is_skill", false)):
			continue
		var vid: int = int(fx.get("vid", 0))
		if vid <= 0:
			continue
		seen[vid] = true
		if not _active.has(vid):
			var is_bot_sl: bool = bool(fx.get("remote_bot", false))
			if _active.size() >= vfx_cap and not is_bot_sl:
				for act_k2 in _active.keys():
					if bool(_active[act_k2].get("remote_bot", false)):
						var ev_nd2: Node3D = _active[act_k2].get("root") as Node3D
						if ev_nd2 != null and is_instance_valid(ev_nd2):
							ev_nd2.queue_free()
						_active.erase(act_k2)
						break
			if _active.size() >= vfx_cap:
				continue
			var entry_s: Dictionary = _spawn_crescent_slash_3d(fx)
			if not entry_s.is_empty():
				entry_s["remote_bot"] = is_bot_sl
				if bool(fx.get("remote_mirror", false)):
					var sl_mult: float = 0.86 if bool(fx.get("remote_human", false)) else 0.62
					_dim_remote_vfx_entry(entry_s, sl_mult)
				_active[vid] = entry_s
		if _active.has(vid):
			_update_vfx_3d(_active[vid], fx, sim)

	for old_vid in _active.keys():
		if not seen.has(old_vid):
			var nd: Node3D = _active[old_vid].get("root") as Node3D
			if nd != null and is_instance_valid(nd):
				nd.queue_free()
			_active.erase(old_vid)

	_sync_hook_scythes_3d(sim)
	_sync_heal_zones_3d(sim)
	_sync_telegraphs_3d(sim)
	_sync_unit_debuffs_3d(sim, remote_units)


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
		float outer_dark = smoothstep(0.92, 0.96, d);
		float outer_rim = smoothstep(0.935, 0.965, d) * smoothstep(1.0, 0.985, d);
		float fill_wave = step(d, max(0.05, prog));
		float wave_edge = smoothstep(0.045, 0.0, abs(d - max(0.05, prog)));
		a = col_fill.a + fill_wave * (col_fill.a * 1.15);
		rgb = mix(col_fill.rgb, col_rim.rgb, fill_wave * 0.45 + wave_edge * 0.55);
		rgb = mix(rgb, vec3(0.05, 0.02, 0.02), outer_dark * 0.85);
		a = max(a, outer_dark * 0.88);
		rgb = mix(rgb, col_rim.rgb, outer_rim);
		a = max(a, outer_rim * col_rim.a);
	} else if (shape_type == 1) {
		vec2 p = (UV - vec2(0.5)) * 2.0;
		float d = length(p);
		if (d > 1.0) discard;
		float ang = abs(atan(p.x, p.y)); // 0 along +Y(UV) -> +Z(world)
		if (ang > half_arc_rad) discard;
		float arc_edge = smoothstep(0.93, 0.97, d);
		float side_edge = smoothstep(half_arc_rad - 0.055, half_arc_rad, ang) * step(0.08, d);
		float rim = max(arc_edge, side_edge);
		float fill_wave = step(d, max(0.05, prog));
		a = col_fill.a + fill_wave * (col_fill.a * 1.15);
		rgb = mix(col_fill.rgb, col_rim.rgb, fill_wave * 0.45);
		rgb = mix(rgb, col_rim.rgb, rim);
		a = max(a, rim * col_rim.a);
	} else {
		// Box / Line: UV.x in [0,1] across width, UV.y in [0,1] along length (0=origin -> 1=target)
		float ex = min(UV.x, 1.0 - UV.x);
		float ey = min(UV.y, 1.0 - UV.y);
		float edge_d = min(ex, ey);
		float rim = smoothstep(0.06, 0.02, edge_d);
		float fill_wave = step(UV.y, max(0.04, prog));
		a = col_fill.a + fill_wave * (col_fill.a * 1.15);
		rgb = mix(col_fill.rgb, col_rim.rgb, fill_wave * 0.45);
		rgb = mix(rgb, col_rim.rgb, rim);
		a = max(a, rim * col_rim.a);
	}
	ALBEDO = rgb;
	ALPHA = clamp(a, 0.0, 0.95);
}
"""
	return _sh_telegraph


func _sync_telegraphs_3d(sim) -> void:
	## True 3D Depth-Tested Albion Fill-Up Ground Telegraphs (Zero-Allocation Object Pool!).
	## Reuses pooled PlaneMesh + ShaderMaterial slots across all monster casts -> ZERO mid-combat GC/driver hitches!
	_ensure_shared_assets()
	var sh_tg: Shader = _ensure_telegraph_shader()
	var n_tg: int = sim.telegraphs.size()
	while _telegraph_pool.size() < n_tg:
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
	_telegraphs_3d.clear()
	for ti in range(n_tg):
		var tg: Dictionary = sim.telegraphs[ti]
		var sh: String = str(tg.get("shape", "circle"))
		var oref_t: Dictionary = tg.get("owner_ref", {})
		var is_enemy: bool = sim.are_enemies(oref_t, sim.hero) if not oref_t.is_empty() else (str(tg.get("owner_team", "")) == "monster")
		var prog: float = clampf(float(tg.get("elapsed", 0.0)) / maxf(0.05, float(tg.get("duration", 0.5))), 0.0, 1.0)
		var org_t: Vector2 = tg.get("origin", tg.get("target", Vector2.ZERO)) as Vector2
		var tgt_t: Vector2 = tg.get("target", org_t) as Vector2
		var rad: float = maxf(0.4, float(tg.get("radius", 3.0)))
		var te: Dictionary = _telegraph_pool[ti]
		_telegraphs_3d[ti] = te
		var mi_t: MeshInstance3D = te["mi"] as MeshInstance3D
		var sm_t: ShaderMaterial = te["mat"] as ShaderMaterial
		mi_t.visible = true
		var col_fill: Color = Color(0.98, 0.16, 0.14, 0.28) if is_enemy else Color(0.32, 0.92, 1.0, 0.16)
		var col_rim: Color = Color(1.0, 0.26, 0.20, 0.92) if is_enemy else Color(0.68, 0.96, 1.0, 0.72)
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
			mi_t.position = Overlay.sim_to_3d(org_t, _surf_y(org_t) + 0.065)
			mi_t.rotation = Vector3(0.0, -dv.angle() + PI * 0.5, 0.0)
			mi_t.scale = Vector3(rad * 2.0, 1.0, rad * 2.0)
		elif sh in ["line", "pull_line", "dash_line"]:
			var dv_l: Vector2 = tgt_t - org_t
			var ln_len: float = maxf(0.8, dv_l.length())
			var d_n: Vector2 = (dv_l / ln_len) if ln_len > 0.01 else Vector2.RIGHT
			var hw: float = maxf(0.45, rad)
			var mid_p: Vector2 = (org_t + tgt_t) * 0.5
			sm_t.set_shader_parameter("shape_type", 2)
			mi_t.position = Overlay.sim_to_3d(mid_p, _surf_y(mid_p) + 0.065)
			mi_t.rotation = Vector3(0.0, -d_n.angle() + PI * 0.5, 0.0)
			mi_t.scale = Vector3(hw * 2.0, 1.0, ln_len)
		else:
			var cen_t: Vector2 = org_t if sh == "ring" else tgt_t
			sm_t.set_shader_parameter("shape_type", 0)
			mi_t.position = Overlay.sim_to_3d(cen_t, _surf_y(cen_t) + 0.065)
			mi_t.rotation = Vector3.ZERO
			mi_t.scale = Vector3(rad * 2.0, 1.0, rad * 2.0)

	for pi in range(n_tg, _telegraph_pool.size()):
		(_telegraph_pool[pi]["mi"] as MeshInstance3D).visible = false


func _sync_heal_zones_3d(sim) -> void:
	## Depth-tested 3D Emerald-Gold Sacred Heal Zones (characters walk ABOVE the floor circle, zero 2D overlap!)
	var seen_z: Dictionary = {}
	var hz_cap: int = 3 if mobile_cool_vfx else 10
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
		var hkey: String = "%d_%d_%s" % [int(pr.get("owner_uid", -1)), pi, "m" if is_m else "h"]
		seen_h[hkey] = true
		if not _hook_scythes.has(hkey):
			var sc_root: Node3D = RigLoader.build_thrown_scythe_model(is_m)
			add_child(sc_root)
			_hook_scythes[hkey] = {"root": sc_root, "is_mech": is_m}
		var he: Dictionary = _hook_scythes[hkey]
		var sroot: Node3D = he["root"] as Node3D
		var p_tile: Vector2 = pr.get("pos", Vector2.ZERO) as Vector2
		var d2: Vector2 = (pr.get("dir", Vector2.RIGHT) as Vector2).normalized()
		var my: float = float(pr.get("muzzle_y", 0.72 if is_m else 0.52))
		var trav: float = float(pr.get("traveled", 0.0))
		sroot.position = Overlay.sim_to_3d(p_tile, _surf_y(p_tile) + my)
		sroot.rotation.y = -d2.angle() + PI * 0.5
		var sp_p: Node3D = sroot.get_node_or_null("SpinPivot") as Node3D
		if sp_p != null:
			# Crisp spinning reaper scythe hurtling outward at the end of the chain!
			sp_p.rotation.y = trav * 4.8
	for old_hk in _hook_scythes.keys():
		if not seen_h.has(old_hk):
			var hnd: Node3D = _hook_scythes[old_hk].get("root") as Node3D
			if hnd != null and is_instance_valid(hnd):
				hnd.queue_free()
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

	var sm_main := _make_ribbon_mat(c_glow, c_core, 0.92)
	var mi := MeshInstance3D.new()
	mi.mesh = _build_arc_ribbon_mesh(rad * 0.58, rad * 1.00, arc_rad, 22)
	mi.material_override = sm_main
	mi.position.y = y_h
	mi.rotation.z = -0.06
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	var mats_q: Array[ShaderMaterial] = [sm_main]
	# Secondary crisp inner anime blade trail for Cutlass & Hammer Q!
	var sm_sub := _make_ribbon_mat(c_core, c_glow, 0.68)
	mats_q.append(sm_sub)
	var mi2 := MeshInstance3D.new()
	mi2.mesh = _build_arc_ribbon_mesh(rad * 0.44, rad * 0.82, arc_rad * 0.88, 18)
	mi2.material_override = sm_sub
	mi2.position.y = y_h + 0.12
	mi2.rotation.z = 0.08
	mi2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi2)
	# Hammer Q adds bold golden radial ground fissure rays!
	if w_id == "brass_hammer":
		var sm_crk := _make_ring_mat(Color(1.00, 0.82, 0.24), Color(1.00, 0.96, 0.78), 1.0)
		mats_q.append(sm_crk)
		var q_crk := _make_ground_quad(rad * 1.45, sm_crk, 0.09)
		q_crk.position.z = rad * 0.48
		root.add_child(q_crk)
	return {"root": root, "kind": "crescent_q", "mats": mats_q, "slash_node": mi}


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
		## Cutlass E — 3 Sleek Layered Crimson-Ruby / Ink-Edged Spiral Blades (leaves center open so hero stays crystal clear!)
		var c1 := Color(0.24, 0.90, 1.00) if is_m else Color(0.94, 0.18, 0.30)
		var c2 := Color(0.84, 0.98, 1.00) if is_m else Color(1.00, 0.78, 0.38)
		var c3 := Color(0.46, 0.96, 1.00) if is_m else Color(0.76, 0.12, 0.24)
		var spin_pivot := Node3D.new()
		root.add_child(spin_pivot)
		var tilts: Array = [Vector3(0.20, 0.0, 0.15), Vector3(-0.18, 2.1, -0.14), Vector3(0.14, 4.2, -0.16)]
		var cols_r: Array = [c1, c2, c3]
		var heights: Array[float] = [0.44, 0.68, 0.92]
		for bi in range(3):
			var sm_b := _make_ribbon_mat(cols_r[bi] as Color, Color(1.0, 0.98, 0.92), 0.86 if bi < 2 else 0.72)
			mats.append(sm_b)
			var rib := MeshInstance3D.new()
			var r_b: float = rad * (0.84 + float(bi) * 0.07)
			rib.mesh = _build_arc_ribbon_mesh(r_b * 0.68, r_b * 1.00, 2.85, 20)
			rib.material_override = sm_b
			rib.position.y = heights[bi] * (1.18 if is_m else 1.0)
			rib.rotation = tilts[bi] as Vector3
			rib.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			spin_pivot.add_child(rib)
		var sm_w := _make_ring_mat(c1, c2, 3.0)
		mats.append(sm_w)
		root.add_child(_make_ground_quad(rad * 2.05, sm_w, 0.08))
		return {"root": root, "kind": vk, "mats": mats, "spin_pivot": spin_pivot, "owner_uid": int(sv.get("owner_uid", -1))}

	if vk == "earth_shatter":
		## Brass Hammer E — Golden Holy Quake Dome + Double Shockwave Rings + 8 Sculpted Angular 3D Rock Shards!
		## On Mobile Cool Mode, skip giant 3D sphere dome on remote bots (-75% TBDR alpha overdraw!) while keeping crisp ground shockwave ring!
		var dome: MeshInstance3D = null
		if not (mobile_cool_vfx and bool(sv.get("remote_bot", false))):
			var sm_dome := _make_dome_mat(Color(1.00, 0.82, 0.34), Color(1.00, 0.99, 0.90), 0.70)
			mats.append(sm_dome)
			dome = MeshInstance3D.new()
			dome.mesh = _mesh_unit_sphere
			dome.material_override = sm_dome
			dome.position.y = 0.0
			dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(dome)

		var sm_ring := _make_ring_mat(Color(1.00, 0.84, 0.36), Color(1.00, 0.68, 0.22), 1.0)
		mats.append(sm_ring)
		var ring_mi := _make_ground_quad(rad * 1.98, sm_ring, 0.09)
		root.add_child(ring_mi)

		# 8 sculpted faceted 3D rock spikes (skipped on Web/Mobile Lite VFX -> 0 per-cast CylinderMesh/Mat allocs!)
		var pebbles: Array[Dictionary] = []
		if not is_lite_vfx():
			var shard_m := CylinderMesh.new()
			shard_m.top_radius = 0.03; shard_m.bottom_radius = 0.16; shard_m.height = 0.54; shard_m.radial_segments = 5
			var shard_mat := StandardMaterial3D.new()
			shard_mat.albedo_color = Color(0.28, 0.25, 0.24)
			shard_mat.roughness = 0.85
			shard_mat.emission_enabled = true; shard_mat.emission = Color(1.00, 0.72, 0.18); shard_mat.emission_energy_multiplier = 0.32
			for bi in range(8):
				var pm := MeshInstance3D.new()
				pm.mesh = shard_m
				pm.material_override = shard_mat
				var ba: float = float(bi) * (TAU / 8.0) + 0.35
				pm.rotation = Vector3(-sin(ba) * 0.42, -ba, cos(ba) * 0.42)
				pm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				root.add_child(pm)
				pebbles.append({"node": pm, "ang": ba, "r0": rad * 0.46, "r1": rad * 0.96, "peak_y": 0.68 + float(bi % 3) * 0.22})
		return {"root": root, "kind": vk, "mats": mats, "dome": dome, "ring_mi": ring_mi, "pebbles": pebbles, "base_rad": rad}

	if vk == "tomb_seal":
		## Harpoon/Scythe E — Slender Violet-Cyan 6-Point Hexagram + 6 Rising 3D Carved Rune Monolith Spikes + Soul Flames!
		var c_main := Color(0.46, 0.96, 1.00)
		var c_acc := Color(0.66, 0.38, 1.00) if not is_m else Color(0.30, 0.78, 1.00)
		var sm_seal := _make_ring_mat(c_main, c_acc, 2.0)
		mats.append(sm_seal)
		var seal_mi := _make_ground_quad(rad * 1.98, sm_seal, 0.09)
		root.add_child(seal_mi)

		# 6 crisp 3D obsidian-slate carved rune monolith pillars (skipped on Web/Mobile Lite VFX -> zero per-cast Cylinder/Torus allocs!)
		if not is_lite_vfx():
			var spike_m := CylinderMesh.new()
			spike_m.top_radius = 0.04; spike_m.bottom_radius = 0.16; spike_m.height = 0.92; spike_m.radial_segments = 5
			var spike_mat := StandardMaterial3D.new()
			spike_mat.albedo_color = Color(0.14, 0.12, 0.20)
			spike_mat.roughness = 0.82
			spike_mat.emission_enabled = true; spike_mat.emission = c_acc; spike_mat.emission_energy_multiplier = 0.26
			var collar_m := TorusMesh.new()
			collar_m.inner_radius = 0.10; collar_m.outer_radius = 0.15; collar_m.rings = 10; collar_m.ring_segments = 5
			var collar_mat := StandardMaterial3D.new()
			collar_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			collar_mat.albedo_color = c_main
			for si_t in range(6):
				var sa_t: float = float(si_t) * (TAU / 6.0)
				var smi_t := MeshInstance3D.new()
				smi_t.mesh = spike_m
				smi_t.material_override = spike_mat
				smi_t.position = Vector3(cos(sa_t) * rad * 0.86, 0.38, sin(sa_t) * rad * 0.86)
				smi_t.rotation = Vector3(-sin(sa_t) * 0.20, -sa_t, cos(sa_t) * 0.20)
				smi_t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				var c_ring := MeshInstance3D.new()
				c_ring.mesh = collar_m
				c_ring.material_override = collar_mat
				c_ring.position.y = -0.06
				c_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				smi_t.add_child(c_ring)
				root.add_child(smi_t)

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
		return {"root": root, "kind": vk, "mats": mats, "seal_mi": seal_mi, "reap_mi": reap_mi}

	if vk == "sonic_shot":
		## Rifle RMB / Mech Q: Wide 5-Beam Translucent Shotgun Fan + Airy Ground Cone Arc + Muzzle Rings (screams AoE fan!)
		var d2: Vector2 = (sv.get("dir", Vector2.RIGHT) as Vector2).normalized()
		var my: float = float(sv.get("muzzle_y", 0.76 if is_m else 0.52))
		var shot_len: float = maxf(2.6, p_from.distance_to(p_to))
		var arc_deg: float = float(sv.get("arc_deg", 0.0))
		root.position = Overlay.sim_to_3d(p_from, base_ey + my)
		root.rotation.y = -d2.angle() + PI * 0.5

		var c_beam: Color = Color(0.42, 0.96, 1.00) if is_m else Color(0.74, 0.92, 1.00)
		var c_core: Color = Color.WHITE
		if arc_deg > 20.0:
			var half_rad: float = deg_to_rad(arc_deg * 0.5) * 0.86
			for si in range(5):
				var t_ray: float = (float(si) / 4.0) * 2.0 - 1.0
				var yaw_r: float = t_ray * half_rad
				var ray_len: float = shot_len * (1.0 - absf(t_ray) * 0.10)
				var ray_w: float = (0.14 if is_m else 0.11) * (1.15 if si == 2 else 0.88)
				var b_pk := _make_beam_cross(ray_w, ray_len, c_beam, c_core, 0.0)
				var r_holder := Node3D.new()
				r_holder.rotation.y = yaw_r
				var bn: Node3D = b_pk["node"] as Node3D
				bn.rotation.x = PI * 0.5
				bn.position.z = ray_len * 0.5
				r_holder.add_child(bn)
				root.add_child(r_holder)
				mats.append(b_pk["mat"] as ShaderMaterial)
			# Airy translucent sweeping cone ribbon right across the actual hit fan!
			var sm_fan := _make_ribbon_mat(c_beam, c_core, 0.68)
			mats.append(sm_fan)
			var fan_mi := MeshInstance3D.new()
			fan_mi.mesh = _build_arc_ribbon_mesh(shot_len * 0.52, shot_len * 0.98, deg_to_rad(arc_deg), 20)
			fan_mi.material_override = sm_fan
			fan_mi.position.y = -my + 0.14
			fan_mi.rotation.y = 0.0
			fan_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(fan_mi)
		else:
			var beam_pk := _make_beam_cross(0.18 if is_m else 0.14, shot_len, Color(1.00, 0.88, 0.54) if not is_m else Color(0.42, 0.96, 1.00), Color.WHITE, 0.0)
			var b_node: Node3D = beam_pk["node"] as Node3D
			b_node.rotation.x = PI * 0.5
			b_node.position.z = shot_len * 0.5
			root.add_child(b_node)
			mats.append(beam_pk["mat"] as ShaderMaterial)

		var rings: Array[Dictionary] = []
		for ri in range(2):
			var sm_mr := _make_ring_mat(Color(0.38, 0.96, 1.00), Color.WHITE, 0.0)
			mats.append(sm_mr)
			var rmi := MeshInstance3D.new()
			var qm := QuadMesh.new()
			var r_sz: float = 0.86 + float(ri) * 0.26
			qm.size = Vector2(r_sz, r_sz)
			rmi.mesh = qm
			rmi.material_override = sm_mr
			rmi.position.z = shot_len * (0.20 + float(ri) * 0.28)
			rmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(rmi)
			rings.append({"node": rmi, "z0": rmi.position.z, "idx": ri})
		return {"root": root, "kind": vk, "mats": mats, "rings": rings}

	if vk == "grenade_lob":
		## Rifle Shift / Mech E: Lobbed 3D Rune Grenade / Plasma Bomb arcing cleanly from caster -> Explosion + Lingering Slow Rune Field!
		var f_dur: float = maxf(0.14, float(sv.get("flight_dur", 0.34)))
		var z_dur: float = maxf(0.80, float(sv.get("zone_dur", 3.20)))
		var my: float = float(sv.get("muzzle_y", 0.78 if is_m else 0.56))
		var from3: Vector3 = Overlay.sim_to_3d(p_from, base_ey + my)
		var to3: Vector3 = Overlay.sim_to_3d(p_to, _surf_y(p_to, base_ey) + 0.14)
		root.position = Vector3.ZERO
		var c_glow: Color = Color(0.32, 0.96, 1.00) if is_m else Color(1.00, 0.72, 0.30)
		var c_zone: Color = Color(0.30, 0.94, 1.00) if is_m else Color(0.56, 0.90, 1.00)
		var c_acc: Color = Color(0.92, 1.00, 1.00) if is_m else Color(1.00, 0.94, 0.76)

		# 1. Real 3D Spinning Rune Grenade / Plasma Capsule Mesh
		var bomb := Node3D.new()
		bomb.position = from3
		var b_sc: float = 1.22 if is_m else 1.00
		var body_mi := MeshInstance3D.new()
		body_mi.mesh = _cached_sphere(0.22 * b_sc, 0.44 * b_sc, 12, 6)
		var body_mat := StandardMaterial3D.new()
		body_mat.albedo_color = Color(0.18, 0.24, 0.34) if is_m else Color(0.22, 0.20, 0.26)
		body_mat.metallic = 0.55; body_mat.roughness = 0.35
		body_mat.emission_enabled = true; body_mat.emission = c_glow * 0.45
		body_mi.material_override = body_mat
		body_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bomb.add_child(body_mi)

		var band_mi := MeshInstance3D.new()
		band_mi.mesh = _cached_cyl(0.245 * b_sc, 0.245 * b_sc, 0.085 * b_sc, 10)
		var band_mat := StandardMaterial3D.new()
		band_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		band_mat.albedo_color = c_glow
		band_mi.material_override = band_mat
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
		var halo_mat := StandardMaterial3D.new()
		halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		halo_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		halo_mat.albedo_color = Color(c_glow.r, c_glow.g, c_glow.b, 0.34)
		halo_mi.material_override = halo_mat
		halo_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bomb.add_child(halo_mi)
		root.add_child(bomb)

		# 2. 7 Luminous Parabolic Trail Motes following the grenade arc!
		var trail_dots: Array[MeshInstance3D] = []
		var dot_mesh: SphereMesh = _cached_sphere(0.095 * b_sc, 0.19 * b_sc, 8, 4)
		for ti in range(7):
			var td := MeshInstance3D.new()
			td.mesh = dot_mesh
			var tmat := StandardMaterial3D.new()
			tmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			tmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			tmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
			var ta: float = clampf(0.84 - float(ti) * 0.10, 0.16, 0.84)
			tmat.albedo_color = Color(c_acc.r, c_acc.g, c_acc.b, ta)
			td.material_override = tmat
			var ts: float = clampf(1.0 - float(ti) * 0.11, 0.28, 1.0)
			td.scale = Vector3(ts, ts, ts)
			td.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(td)
			trail_dots.append(td)

		# 3. Subtle landing preview ring during arc flight
		var pre_mat := _make_ring_mat(c_glow, c_acc, 0.0)
		var pre_ring := _make_ground_quad(rad * 1.98, pre_mat, 0.10)
		pre_ring.position.x = to3.x; pre_ring.position.z = to3.z
		root.add_child(pre_ring)

		# 4. Post-Impact Rotating Clockwork Time-Slow Gear Field (pattern 9.0 = gear teeth + ticking clock hands!)
		var zone_holder := Node3D.new()
		zone_holder.position = Vector3(to3.x, 0.0, to3.z)
		zone_holder.visible = false
		var zone_mats: Array[ShaderMaterial] = []
		var sm_seal := _make_ring_mat(c_zone, c_acc, 9.0)
		zone_mats.append(sm_seal)
		var seal_mi := _make_ground_quad(rad * 2.02, sm_seal, 0.09)
		zone_holder.add_child(seal_mi)
		var sm_outer := _make_ring_mat(c_acc, c_zone, 0.0)
		zone_mats.append(sm_outer)
		var outer_mi := _make_ground_quad(rad * 2.06, sm_outer, 0.11)
		zone_holder.add_child(outer_mi)
		root.add_child(zone_holder)

		# 5. 8 Outward-Arcing Luminous Shrapnel Sparks bursting on detonation!
		var sparks: Array[Dictionary] = []
		var spk_mesh: SphereMesh = _cached_sphere(0.09, 0.18, 6, 4)
		var spk_mat := StandardMaterial3D.new()
		spk_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		spk_mat.albedo_color = c_glow.lightened(0.25)
		for ki in range(8):
			var ka: float = float(ki) / 8.0 * TAU + 0.25
			var smi := MeshInstance3D.new()
			smi.mesh = spk_mesh
			smi.material_override = spk_mat
			smi.visible = false
			smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			zone_holder.add_child(smi)
			sparks.append({"node": smi, "ang": ka, "r1": rad * (0.72 + float(ki % 3) * 0.14), "peak_y": 1.05 + float(ki % 2) * 0.45})

		var arc_h: float = 2.35 + from3.distance_to(to3) * 0.14
		return {
			"root": root, "kind": vk, "mats": [],
			"bomb": bomb, "trail_dots": trail_dots, "pre_ring": pre_ring, "pre_mat": pre_mat,
			"zone_holder": zone_holder, "zone_mats": zone_mats, "seal_mi": seal_mi, "outer_mi": outer_mi,
			"sparks": sparks, "from3": from3, "to3": to3, "arc_h": arc_h,
			"flight_dur": f_dur, "zone_dur": z_dur,
		}

	if vk == "bullet_rain":
		## Rifle Shift / Mech E: Silver-Rune Bullet Rain / Plasma Sky Barrage + Lingering Slow Rune Field (Minimalist Translucent 3D!)
		var rain_dur: float = float(sv.get("rain_dur", 0.90))
		var zone_dur: float = maxf(1.0, float(sv.get("zone_dur", 3.20)))
		var c_zone: Color = Color(0.30, 0.94, 1.00) if is_m else Color(0.56, 0.88, 1.00)
		var c_acc: Color = Color(0.88, 1.00, 1.00) if is_m else Color(0.92, 0.96, 1.00)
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
		# 2. 30 crisp slender falling luminous silver/plasma bullet streaks across 3 unmistakable waves!
		var streaks: Array[Dictionary] = []
		var c_streak: Color = Color(0.36, 0.96, 1.00) if is_m else Color(0.76, 0.94, 1.00)
		for si in range(30):
			var wave_i: int = si / 10
			var in_w: int = si % 10
			var ang_s: float = float(si) * 2.39996 + float(wave_i) * 0.45
			var dist_s: float = rad * (0.12 + 0.80 * sqrt(float(in_w + 1) / 10.2))
			var sx: float = cos(ang_s) * dist_s
			var sz: float = sin(ang_s) * dist_s
			var st_pk := _make_beam_cross(0.165 if is_m else 0.145, 2.35 if is_m else 2.15, c_streak, Color.WHITE, 0.0)
			var sn: Node3D = st_pk["node"] as Node3D
			sn.position = Vector3(sx, 6.2, sz)
			sn.rotation.x = 0.22
			sn.visible = false
			root.add_child(sn)
			var t0: float = float(wave_i) * (rain_dur * 0.34) + float(in_w) * 0.022
			streaks.append({"node": sn, "mat": st_pk["mat"] as ShaderMaterial, "x": sx, "z": sz, "t0": t0, "dur": 0.38})
		# 3. 12 crisp ground impact splash rings synced to the 3 rain waves!
		var splashes: Array[Dictionary] = []
		for pi_s in range(12):
			var w_sp: int = pi_s / 4
			var k_sp: int = pi_s % 4
			var a_sp: float = float(pi_s) * 2.15 + 0.3
			var r_sp: float = rad * (0.20 + 0.62 * (float(k_sp) / 3.2))
			var sm_sp := _make_ring_mat(c_acc, c_zone, 0.0)
			var sp_mi := _make_ground_quad(1.22 if is_m else 1.04, sm_sp, 0.13)
			sp_mi.position.x = cos(a_sp) * r_sp
			sp_mi.position.z = sin(a_sp) * r_sp
			sp_mi.visible = false
			root.add_child(sp_mi)
			var ts0: float = float(w_sp) * (rain_dur * 0.34) + 0.14 + float(k_sp) * 0.04
			splashes.append({"node": sp_mi, "mat": sm_sp, "t0": ts0, "dur": 0.34})
		return {
			"root": root, "kind": vk, "mats": [], "zone_mats": zone_mats,
			"seal_mi": seal_mi, "outer_mi": outer_mi,
			"streaks": streaks, "splashes": splashes, "zone_dur": zone_dur,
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

		# Dark obsidian-violet gravity singularity core + tilted glowing Event Horizon accretion ring!
		var core_orb := MeshInstance3D.new()
		core_orb.mesh = _cached_sphere(0.32, 0.64, 12, 6)
		var cmat := StandardMaterial3D.new()
		cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		cmat.albedo_color = Color(0.06, 0.03, 0.14)
		core_orb.material_override = cmat
		core_orb.position.y = 0.68
		core_orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var acc_ring := MeshInstance3D.new()
		var acc_m := StandardMaterial3D.new()
		acc_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		acc_m.albedo_color = c_mid
		acc_ring.mesh = _cached_torus(0.38, 0.45, 20, 6); acc_ring.material_override = acc_m
		acc_ring.rotation = Vector3(0.45, 0.0, 0.28)
		acc_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		core_orb.add_child(acc_ring)
		root.add_child(core_orb)

		var sm_fun := ShaderMaterial.new()
		sm_fun.shader = _sh_min_vortex
		sm_fun.set_shader_parameter("col_outer", c_out)
		sm_fun.set_shader_parameter("col_mid", c_mid)
		sm_fun.set_shader_parameter("prog", 0.0)
		mats.append(sm_fun)
		var funnel := MeshInstance3D.new()
		funnel.mesh = _mesh_funnel
		funnel.material_override = sm_fun
		funnel.scale = Vector3(rad * 0.58, 1.05 if is_m else 0.92, rad * 0.58)
		funnel.position.y = 0.12
		funnel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(funnel)
		return {"root": root, "kind": vk, "mats": mats, "funnel": funnel}

	if vk == "lightning_strike":
		## Tide Staff E — Hovering Sky Circle + True 3D Segmented Zigzag Lightning Bolt (Violet Halo + Razor White Core) + Ground Ripple!
		var c_main := Color(0.46, 0.94, 1.00)
		var c_acc := Color(0.34, 0.72, 1.00) if is_m else Color(0.68, 0.36, 1.00)
		var sky_y: float = 4.25

		var sm_sky := _make_ring_mat(c_main, c_acc, 4.0)
		mats.append(sm_sky)
		var sky_disc := _make_ground_quad(rad * 1.25, sm_sky, sky_y)
		root.add_child(sky_disc)

		var sm_grd := _make_ring_mat(c_main, c_acc, 4.0)
		mats.append(sm_grd)
		var grd_disc := _make_ground_quad(rad * 1.72, sm_grd, 0.09)
		root.add_child(grd_disc)

		var bolt_pk := _make_beam_cross(0.56 if is_m else 0.46, sky_y, c_acc, Color.WHITE, 0.28)
		var bolt_n: Node3D = bolt_pk["node"] as Node3D
		bolt_n.position.y = sky_y * 0.5
		root.add_child(bolt_n)
		mats.append(bolt_pk["mat"] as ShaderMaterial)

		# True 3D Segmented Zigzag White-Hot Lightning Core inside the violet glow!
		var zig_m := StandardMaterial3D.new()
		zig_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		zig_m.albedo_color = Color(0.96, 0.98, 1.00)
		var zig_pts: Array[Vector3] = [
			Vector3(0.0, sky_y, 0.0),
			Vector3(0.24, sky_y * 0.78, -0.14),
			Vector3(-0.22, sky_y * 0.56, 0.18),
			Vector3(0.26, sky_y * 0.34, 0.08),
			Vector3(-0.14, sky_y * 0.16, -0.12),
			Vector3(0.0, 0.08, 0.0),
		]
		for zi in range(zig_pts.size() - 1):
			var p0: Vector3 = zig_pts[zi]
			var p1: Vector3 = zig_pts[zi + 1]
			var seg_len: float = p0.distance_to(p1)
			var seg_mi := MeshInstance3D.new()
			seg_mi.mesh = _cached_cyl(0.055, 0.055, seg_len, 6)
			seg_mi.material_override = zig_m
			seg_mi.position = (p0 + p1) * 0.5 - Vector3(0.0, sky_y * 0.5, 0.0)
			var dir_z: Vector3 = (p1 - p0).normalized()
			var ax_z: Vector3 = Vector3.UP.cross(dir_z)
			if ax_z.length_squared() > 0.0001:
				seg_mi.quaternion = Quaternion(ax_z.normalized(), acos(clampf(Vector3.UP.dot(dir_z), -1.0, 1.0)))
			seg_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			bolt_n.add_child(seg_mi)

		# 2 Sharp Side Lightning Forks
		for fki in range(2):
			var fk_pk := _make_beam_cross(0.22, 1.65, c_main, Color.WHITE, 0.20)
			var fk_n: Node3D = fk_pk["node"] as Node3D
			var sgn: float = 1.0 if fki == 0 else -1.0
			fk_n.position = Vector3(0.36 * sgn, sky_y * (0.46 if fki == 0 else 0.30), 0.16 * sgn)
			fk_n.rotation = Vector3(0.0, 0.5 + float(fki) * 1.4, 0.38 * sgn)
			root.add_child(fk_n)
			mats.append(fk_pk["mat"] as ShaderMaterial)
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
		# Interlocking 3D Metallic Soul-Chain Link Rings spaced cleanly along the tether!
		var link_tm: TorusMesh = _cached_torus(0.075, 0.115, 10, 6)
		var link_m := StandardMaterial3D.new()
		link_m.albedo_color = Color(0.28, 0.24, 0.36)
		link_m.emission_enabled = true; link_m.emission = c_edge; link_m.emission_energy_multiplier = 0.55
		var n_links: int = clampi(int(dist_c / 0.42), 3, 14)
		for li in range(n_links):
			var lmi := MeshInstance3D.new()
			lmi.mesh = link_tm
			lmi.material_override = link_m
			lmi.position = Vector3(0.0, (float(li) + 0.5) / float(n_links) * dist_c - dist_c * 0.5, 0.0)
			lmi.rotation = Vector3(PI * 0.5, float(li % 2) * (PI * 0.5), 0.0)
			lmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			ch_n.add_child(lmi)
		# 2. Character's REAL 3D Scythe Model hooked at the tip of the chain & yanked cleanly back into hand!
		var scythe_3d: Node3D = RigLoader.build_thrown_scythe_model(is_m)
		scythe_3d.position = Vector3(0.0, 0.02, dist_c)
		root.add_child(scythe_3d)
		# 3. Crisp Snag Ripple Ring at hook point (only when a target was snagged!)
		var sm_sn := _make_ring_mat(c_edge, c_ch, 0.0)
		mats.append(sm_sn)
		var snag_ring := _make_ground_quad(1.45 if is_m else 1.20, sm_sn, -my + 0.10)
		snag_ring.position.z = dist_c
		snag_ring.visible = hit_snag
		root.add_child(snag_ring)
		return {
			"root": root, "kind": vk, "mats": mats, "chain_node": ch_n,
			"scythe_3d": scythe_3d, "snag_ring": snag_ring, "dist_c": dist_c,
			"owner_ref": sv.get("owner_ref", null), "my": my, "p_to": p_to, "is_mech": is_m,
		}

	if vk == "chest_pulse":
		## Distinct Minimalist 3D Armor Skills (ZERO duplicate hexagrams!):
		## blood_curse=Crimson Fang Ring, thorns_aegis=8-Spoke Paladin Thorns, frenzy_burst=Soaring Amber Rings (no floor circle!), bastion_taunt=Octagon Fortress!
		var style_s: String = str(sv.get("style", "blood_curse"))
		var c_main: Color = col
		var c_acc: Color = Color(1.00, 0.86, 0.36) if style_s == "thorns_aegis" else col.lightened(0.42)
		var grd_mi: Node3D = null
		var out_mi: Node3D = null
		if style_s != "frenzy_burst":
			var pat: float = 5.0 if style_s == "thorns_aegis" else (6.0 if style_s == "bastion_taunt" else 1.0)
			var sm_g := _make_ring_mat(c_main, c_acc, pat)
			mats.append(sm_g)
			grd_mi = _make_ground_quad(rad * 2.02, sm_g, 0.10)
			root.add_child(grd_mi)
			var sm_o := _make_ring_mat(c_acc, c_main, 0.0)
			mats.append(sm_o)
			out_mi = _make_ground_quad(rad * 2.06, sm_o, 0.12)
			root.add_child(out_mi)
		var dome_n: Node3D = null
		if style_s in ["thorns_aegis", "bastion_taunt"]:
			var sm_dm := _make_dome_mat(c_main, Color.WHITE, 0.52)
			mats.append(sm_dm)
			var dm := MeshInstance3D.new()
			dm.mesh = _mesh_unit_sphere; dm.material_override = sm_dm
			dm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(dm)
			dome_n = dm
		var rise_rings: Array[Dictionary] = []
		var n_rr: int = 3 if style_s == "frenzy_burst" else 1
		for ri in range(n_rr):
			var tm: TorusMesh = _cached_torus(0.72 + float(ri) * 0.14, 0.78 + float(ri) * 0.14, 24, 6)
			var rmat := StandardMaterial3D.new()
			rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			rmat.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
			rmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
			rmat.albedo_color = Color(c_acc.r, c_acc.g, c_acc.b, 0.68)
			var rmi := MeshInstance3D.new()
			rmi.mesh = tm; rmi.material_override = rmat
			rmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(rmi)
			rise_rings.append({"node": rmi, "mat": rmat, "idx": ri, "col": c_acc})
		return {
			"root": root, "kind": vk, "mats": mats, "style": style_s,
			"grd_mi": grd_mi, "out_mi": out_mi, "dome": dome_n,
			"rise_rings": rise_rings, "owner_uid": int(sv.get("owner_uid", -1)),
		}

	if vk == "smoke_zone":
		## Gear Boots Dark Mist Slow Zone (`rad 3.2`, lasts `2.2s` clearly showing slowed area!)
		var c_mist := Color(0.56, 0.42, 0.84)
		var c_edge := Color(0.84, 0.76, 1.00)
		var zone_mats: Array[ShaderMaterial] = []
		var sm_s := _make_ring_mat(c_mist, c_edge, 1.0)
		zone_mats.append(sm_s)
		var seal_mi := _make_ground_quad(rad * 2.02, sm_s, 0.09)
		root.add_child(seal_mi)
		var sm_o := _make_ring_mat(c_edge, c_mist, 0.0)
		zone_mats.append(sm_o)
		var outer_mi := _make_ground_quad(rad * 2.06, sm_o, 0.11)
		root.add_child(outer_mi)
		var puffs: Array[Dictionary] = []
		var pm_s: SphereMesh = _cached_sphere(0.56, 0.72, 10, 6)
		for pi in range(5):
			var pa: float = float(pi) * (TAU / 5.0) + 0.3
			var pr_d: float = rad * (0.28 if pi == 0 else 0.54)
			var pmat := StandardMaterial3D.new()
			pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			pmat.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
			pmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
			pmat.albedo_color = Color(0.46, 0.36, 0.68, 0.28)
			var pmi := MeshInstance3D.new()
			pmi.mesh = pm_s; pmi.material_override = pmat
			pmi.position = Vector3(cos(pa) * pr_d, 0.32, sin(pa) * pr_d)
			pmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(pmi)
			puffs.append({"node": pmi, "mat": pmat, "ang": pa, "r": pr_d})
		return {
			"root": root, "kind": vk, "mats": [], "zone_mats": zone_mats,
			"seal_mi": seal_mi, "outer_mi": outer_mi, "puffs": puffs,
			"zone_dur": float(sv.get("max_life", 2.2)),
		}

	if vk == "heal_pulse":
		## Minimalist Emerald-Gold Heal Ring Wave + 2 Ascending Translucent Halo Rings (Potion / Medic Stride / Wave Boots!)
		var c_h: Color = col
		var c_ha: Color = col.lightened(0.45)
		var sm_r := _make_ring_mat(c_h, c_ha, 0.0)
		mats.append(sm_r)
		var ring_mi := _make_ground_quad(rad * 2.02, sm_r, 0.10)
		root.add_child(ring_mi)
		var rise_rings: Array[Dictionary] = []
		for ri in range(2):
			var tm: TorusMesh = _cached_torus(0.72 + float(ri) * 0.14, 0.77 + float(ri) * 0.14, 24, 6)
			var rmat := StandardMaterial3D.new()
			rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			rmat.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
			rmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
			rmat.albedo_color = Color(c_ha.r, c_ha.g, c_ha.b, 0.74)
			var rmi := MeshInstance3D.new()
			rmi.mesh = tm; rmi.material_override = rmat
			rmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(rmi)
			rise_rings.append({"node": rmi, "mat": rmat, "idx": ri, "col": c_ha})
		return {
			"root": root, "kind": vk, "mats": mats, "ring_mi": ring_mi,
			"rise_rings": rise_rings, "owner_uid": int(sv.get("owner_uid", -1)),
		}

	if vk == "anchor_seal":
		## Iron Anchor Boots: Grounded Silver-Steel Octagon Fortress Seal (ZERO hexagram!) + Protective Steel Dome!
		var c_a := Color(0.84, 0.90, 1.00)
		var c_g := Color(1.00, 0.88, 0.46)
		var sm_s := _make_ring_mat(c_a, c_g, 6.0)
		mats.append(sm_s)
		var seal_mi := _make_ground_quad(rad * 2.02, sm_s, 0.10)
		root.add_child(seal_mi)
		var sm_dm := _make_dome_mat(c_a, Color.WHITE, 0.50)
		mats.append(sm_dm)
		var dm := MeshInstance3D.new()
		dm.mesh = _mesh_unit_sphere; dm.material_override = sm_dm
		dm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(dm)
		return {
			"root": root, "kind": vk, "mats": mats, "seal_mi": seal_mi,
			"dome": dm, "owner_uid": int(sv.get("owner_uid", -1)),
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
		## Ghost Hood Auto-Vanish: Pure Curling Violet-Crimson Shadow Smoke Burst (NO generic floor circle!)
		var puffs: Array[Dictionary] = []
		var pm_s: SphereMesh = _cached_sphere(0.48, 0.64, 10, 6)
		for pi in range(6):
			var pa: float = float(pi) * (TAU / 6.0) + 0.2
			var pmat := StandardMaterial3D.new()
			pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			pmat.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
			pmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
			pmat.albedo_color = Color(0.50, 0.14, 0.42, 0.46)
			var pmi := MeshInstance3D.new()
			pmi.mesh = pm_s; pmi.material_override = pmat
			pmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(pmi)
			puffs.append({"node": pmi, "mat": pmat, "ang": pa})
		return {"root": root, "kind": vk, "mats": mats, "seal_mi": null, "puffs": puffs}

	if vk == "hat_medic_beam":
		## Medic Tricorne Auto-Heal: Slender Emerald-White Healing Beam from Caster to Ally (or Self Halo) + Emerald Floor Ring at Healed Target!
		var c_h := Color(0.28, 0.98, 0.58)
		var c_ha := Color(0.86, 1.00, 0.92)
		var d2_m: Vector2 = p_to - p_from
		var dist_m: float = d2_m.length()
		var to_off: Vector3 = Overlay.sim_to_3d(p_to, 0.0) - Overlay.sim_to_3d(p_from, 0.0)
		var sm_r := _make_ring_mat(c_h, c_ha, 0.0)
		mats.append(sm_r)
		var ring_mi := _make_ground_quad(rad * 1.85, sm_r, 0.10)
		ring_mi.position = Vector3(to_off.x, 0.10, to_off.z)
		root.add_child(ring_mi)
		var beam_n: Node3D = null
		if dist_m > 0.45:
			var from_rel := Vector3(0.0, 0.68, 0.0)
			var to_rel := Vector3(to_off.x, 0.68, to_off.z)
			var b_pk := _make_beam_cross(0.24, dist_m, c_h, c_ha, 0.03)
			beam_n = b_pk["node"] as Node3D
			beam_n.position = (from_rel + to_rel) * 0.5
			var ang_m: float = atan2(to_rel.x - from_rel.x, to_rel.z - from_rel.z)
			beam_n.rotation = Vector3(PI * 0.5, ang_m, 0.0)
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
			rmi.position = Vector3(to_off.x, 0.2, to_off.z)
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
		## Poise Shatter: Exploding Golden-White Crystal Shards + Dual Ground Shockwave!
		var sm_br := _make_ring_mat(Color(1.0, 0.84, 0.22), Color(1.0, 0.42, 0.16), 8.0)
		mats.append(sm_br)
		var br_mi := _make_ground_quad(rad * 2.0, sm_br, 0.12)
		root.add_child(br_mi)
		var shards: Array[Dictionary] = []
		var sh_m: BoxMesh = _cached_box(Vector3(0.14, 0.34, 0.08))
		for si in range(8):
			var sa: float = float(si) * (TAU / 8.0) + 0.18
			var smat := StandardMaterial3D.new()
			smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			smat.albedo_color = Color(1.0, 0.90, 0.32, 0.96) if (si % 2 == 0) else Color(1.0, 0.98, 0.88, 0.96)
			var smi := MeshInstance3D.new()
			smi.mesh = sh_m; smi.material_override = smat
			smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(smi)
			shards.append({"node": smi, "mat": smat, "ang": sa, "r1": 1.45 + float(si % 3) * 0.38, "peak_y": 1.35 + float(si % 2) * 0.45})
		return {"root": root, "kind": vk, "mats": mats, "ring_n": br_mi, "shards": shards}

	if vk == "death_shatter":
		## 3D Soul-Ember Shatter Burst when a monster/fighter is slain (7 glowing diamond embers + floor ring!)
		var sm_ds := _make_ring_mat(col.lightened(0.28), Color(0.36, 0.96, 1.0), 0.0)
		mats.append(sm_ds)
		var ds_mi := _make_ground_quad(rad * 1.75, sm_ds, 0.10)
		root.add_child(ds_mi)
		var shards_d: Array[Dictionary] = []
		var dm_box: BoxMesh = _cached_box(Vector3(0.13, 0.13, 0.13))
		for di in range(7):
			var da: float = float(di) * (TAU / 7.0) + 0.3
			var dmat := StandardMaterial3D.new()
			dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			dmat.albedo_color = Color(0.40, 0.96, 1.0, 0.95) if (di % 2 == 0) else col.lightened(0.35)
			var dmi := MeshInstance3D.new()
			dmi.mesh = dm_box; dmi.material_override = dmat
			dmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(dmi)
			shards_d.append({"node": dmi, "mat": dmat, "ang": da, "r1": 1.15 + float(di % 3) * 0.42, "peak_y": 1.25 + float(di % 2) * 0.40})
		return {"root": root, "kind": vk, "mats": mats, "ring_n": ds_mi, "shards": shards_d}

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
		return {"root": root, "kind": vk, "mats": mats, "dome": dm_n, "ring_n": r_n, "base_rad": rad}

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
	elif vk == "whirlwind":
		var ouid: int = int(entry.get("owner_uid", -1))
		if ouid == int(sim.hero.get("uid", 0)):
			root.position = Overlay.sim_to_3d(sim.hero["pos"] as Vector2, float(sim.hero.get("elev_y", 0.0)))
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
		ring_mi.scale = Vector3(r_sc, 1.0, r_sc)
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
				root.position = Overlay.sim_to_3d(hand_p, float(entry.get("my", 0.56)))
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
		sr.scale = Vector3(s_sc, 1.0, s_sc)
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
			pre_r.scale = Vector3(p_sc, 1.0, p_sc)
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
			for sp in entry["sparks"]:
				var smi: Node3D = sp["node"] as Node3D
				if post_t < 0.46:
					var us: float = post_t / 0.46
					smi.visible = true
					var ang_k: float = float(sp["ang"])
					var rk: float = lerpf(0.18, float(sp["r1"]), pow(us, 0.65))
					var yk: float = maxf(0.08, sin(us * PI) * float(sp["peak_y"]) + 0.12)
					smi.position = Vector3(cos(ang_k) * rk, yk, sin(ang_k) * rk)
					var ss: float = lerpf(1.2, 0.15, us)
					smi.scale = Vector3(ss, ss, ss)
				else:
					smi.visible = false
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
		for st in entry["streaks"]:
			var t0: float = float(st["t0"])
			var sdur: float = float(st["dur"])
			var sn: Node3D = st["node"] as Node3D
			if elapsed_r >= t0 and elapsed_r <= t0 + sdur:
				var u_s: float = (elapsed_r - t0) / sdur
				sn.visible = true
				sn.position = Vector3(float(st["x"]), lerpf(6.2, 0.35, u_s), float(st["z"]) - (1.0 - u_s) * 1.15)
				(st["mat"] as ShaderMaterial).set_shader_parameter("prog", u_s * 0.82)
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
				spn.scale = Vector3(sc_sp, 1.0, sc_sp)
				(sp["mat"] as ShaderMaterial).set_shader_parameter("prog", u_sp)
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
		r1.scale = Vector3(r_sc, 1.0, r_sc)
	elif vk == "vortex":
		var fn: Node3D = entry["funnel"] as Node3D
		fn.rotation.y = -prog * TAU * 2.1
	elif vk == "lightning_strike":
		var sky_d: Node3D = entry["sky_disc"] as Node3D
		sky_d.rotation.y = prog * 1.4
		var grd_d: Node3D = entry["grd_disc"] as Node3D
		var g_sc: float = lerpf(0.52, 1.06, pow(prog, 0.42))
		grd_d.scale = Vector3(g_sc, 1.0, g_sc)
		var bn: Node3D = entry["bolt_n"] as Node3D
		var bw: float = lerpf(1.12, 0.42, prog)
		bn.scale = Vector3(bw, 1.0, bw)
	elif vk == "chest_pulse":
		if int(entry.get("owner_uid", -1)) == int(sim.hero.get("uid", 0)):
			root.position = Overlay.sim_to_3d(sim.hero["pos"] as Vector2, float(sim.hero.get("elev_y", 0.0)))
		var g_sc: float = lerpf(0.32, 1.04, pow(prog, 0.44))
		if entry.get("grd_mi") != null:
			var gmi: Node3D = entry["grd_mi"] as Node3D
			gmi.scale = Vector3(g_sc, 1.0, g_sc)
			gmi.rotation.y = prog * 0.9
		if entry.get("out_mi") != null:
			var omi: Node3D = entry["out_mi"] as Node3D
			var o_sc: float = lerpf(0.38, 1.12, pow(prog, 0.48))
			omi.scale = Vector3(o_sc, 1.0, o_sc)
		if entry.get("dome") != null:
			var dm: Node3D = entry["dome"] as Node3D
			var d_sc: float = lerpf(0.55, 1.18, pow(prog, 0.42))
			dm.scale = Vector3(d_sc, d_sc * 0.85, d_sc)
			dm.position.y = 0.52
		for rr in entry["rise_rings"]:
			var rmi: Node3D = rr["node"] as Node3D
			var rp: float = clampf(prog * 1.25 - float(rr["idx"]) * 0.18, 0.0, 1.0)
			rmi.position.y = 0.18 + rp * 1.65
			var rsc: float = lerpf(0.76, 1.18, rp)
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
		(entry["seal_mi"] as Node3D).rotation.y = el_m * 0.42
		(entry["outer_mi"] as Node3D).rotation.y = -el_m * 0.28
		var puff_env: float = clampf(el_m / 0.18, 0.0, 1.0) * clampf((zdur - el_m) / 0.45, 0.0, 1.0)
		for pf in entry["puffs"]:
			var pmi: Node3D = pf["node"] as Node3D
			var pa: float = float(pf["ang"]) + el_m * 0.55
			var pr: float = float(pf["r"]) * lerpf(0.85, 1.08, prog)
			pmi.position = Vector3(cos(pa) * pr, 0.28 + sin(el_m * 2.8 + pa) * 0.09, sin(pa) * pr)
			var psc: float = lerpf(0.82, 1.24, prog)
			pmi.scale = Vector3(psc, psc * 0.72, psc)
			(pf["mat"] as StandardMaterial3D).albedo_color = Color(0.46, 0.36, 0.70, 0.26 * puff_env)
	elif vk == "heal_pulse":
		if int(entry.get("owner_uid", -1)) == int(sim.hero.get("uid", 0)):
			root.position = Overlay.sim_to_3d(sim.hero["pos"] as Vector2, float(sim.hero.get("elev_y", 0.0)))
		var rmi_g: Node3D = entry["ring_mi"] as Node3D
		var r_sc: float = lerpf(0.35, 1.08, pow(prog, 0.45))
		rmi_g.scale = Vector3(r_sc, 1.0, r_sc)
		for rr in entry["rise_rings"]:
			var rn: Node3D = rr["node"] as Node3D
			var rp: float = clampf(prog * 1.28 - float(rr["idx"]) * 0.20, 0.0, 1.0)
			rn.position.y = 0.14 + rp * 1.75
			var sc_h: float = lerpf(0.82, 1.12, rp)
			rn.scale = Vector3(sc_h, 1.0, sc_h)
			var rc: Color = rr["col"] as Color
			(rr["mat"] as StandardMaterial3D).albedo_color = Color(rc.r, rc.g, rc.b, sin(rp * PI) * 0.76)
	elif vk == "anchor_seal":
		if int(entry.get("owner_uid", -1)) == int(sim.hero.get("uid", 0)):
			root.position = Overlay.sim_to_3d(sim.hero["pos"] as Vector2, float(sim.hero.get("elev_y", 0.0)))
		var smi: Node3D = entry["seal_mi"] as Node3D
		var asc: float = lerpf(0.55, 1.05, pow(prog, 0.35))
		smi.scale = Vector3(asc, 1.0, asc)
		smi.rotation.y = prog * 0.8
		var dm_a: Node3D = entry["dome"] as Node3D
		var dsc_a: float = lerpf(0.65, 1.16, pow(prog, 0.40))
		dm_a.scale = Vector3(dsc_a, dsc_a * 0.85, dsc_a)
		dm_a.position.y = 0.50
	elif vk == "hat_cleanse":
		if int(entry.get("owner_uid", -1)) == int(sim.hero.get("uid", 0)):
			root.position = Overlay.sim_to_3d(sim.hero["pos"] as Vector2, float(sim.hero.get("elev_y", 0.0)))
		var rmi_c: Node3D = entry["ring_mi"] as Node3D
		var sc_c: float = lerpf(0.32, 1.12, pow(prog, 0.42))
		rmi_c.scale = Vector3(sc_c, 1.0, sc_c)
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
			root.position = Overlay.sim_to_3d(sim.hero["pos"] as Vector2, float(sim.hero.get("elev_y", 0.0)))
		if entry.get("seal_mi") != null:
			var smi_v: Node3D = entry["seal_mi"] as Node3D
			var sc_v: float = lerpf(0.45, 1.15, pow(prog, 0.46))
			smi_v.scale = Vector3(sc_v, 1.0, sc_v)
			smi_v.rotation.y = -prog * 1.6
		var env_v: float = clampf(prog / 0.14, 0.0, 1.0) * clampf((1.0 - prog) / 0.55, 0.0, 1.0)
		for pf in entry["puffs"]:
			var pmi: Node3D = pf["node"] as Node3D
			var pa: float = float(pf["ang"]) + prog * 1.15
			var pr: float = lerpf(0.28, 1.35, pow(prog, 0.62))
			pmi.position = Vector3(cos(pa) * pr, 0.25 + prog * 0.95, sin(pa) * pr)
			var psc: float = lerpf(0.65, 1.38, prog)
			pmi.scale = Vector3(psc, psc * 0.78, psc)
			(pf["mat"] as StandardMaterial3D).albedo_color = Color(0.56, 0.16, 0.44, 0.44 * env_v)
	elif vk == "hat_medic_beam":
		if int(entry.get("owner_uid", -1)) == int(sim.hero.get("uid", 0)):
			root.position = Overlay.sim_to_3d(sim.hero["pos"] as Vector2, float(sim.hero.get("elev_y", 0.0)))
		var rmi_m: Node3D = entry["ring_mi"] as Node3D
		var sc_m: float = lerpf(0.40, 1.08, pow(prog, 0.44))
		rmi_m.scale = Vector3(sc_m, 1.0, sc_m)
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
			root.position = Overlay.sim_to_3d(sim.hero["pos"] as Vector2, float(sim.hero.get("elev_y", 0.0)))
		if entry.get("ring_mi") != null:
			var rmi_i: Node3D = entry["ring_mi"] as Node3D
			var sc_i: float = lerpf(0.48, 1.08, pow(prog, 0.36))
			rmi_i.scale = Vector3(sc_i, 1.0, sc_i)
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
		rn_p.scale = Vector3(rs_p, 1.0, rs_p)
		rn_p.rotation.y = prog * 1.8
	elif vk in ["armor_break", "death_shatter"]:
		var rn_s: Node3D = entry["ring_n"] as Node3D
		var rs_s: float = lerpf(0.36, 1.18, pow(prog, 0.45))
		rn_s.scale = Vector3(rs_s, 1.0, rs_s)
		var al_s: float = clampf((1.0 - prog) * 1.8, 0.0, 1.0)
		for sh in entry["shards"]:
			var sn_s: Node3D = sh["node"] as Node3D
			var sa_s: float = float(sh["ang"])
			var rr_s: float = lerpf(0.18, float(sh["r1"]), pow(prog, 0.58))
			var yy_s: float = maxf(0.12, 0.58 + sin(prog * PI) * float(sh["peak_y"]) - prog * 0.35)
			sn_s.position = Vector3(cos(sa_s) * rr_s, yy_s, sin(sa_s) * rr_s)
			sn_s.rotation = Vector3(prog * 7.5, sa_s + prog * 4.0, prog * 5.2)
			var sc_sh: float = lerpf(1.15, 0.18, prog)
			sn_s.scale = Vector3(sc_sh, sc_sh, sc_sh)
			var sm_sh: StandardMaterial3D = sh["mat"] as StandardMaterial3D
			sm_sh.albedo_color.a = al_s
	elif vk == "finisher_burst":
		var rn_f: Node3D = entry["ring_n"] as Node3D
		var rs_f: float = lerpf(0.45, 1.26, pow(prog, 0.35))
		rn_f.scale = Vector3(rs_f, 1.0, rs_f)
	elif vk == "mech_burst":
		if int(entry.get("owner_uid", 0)) == int(sim.hero.get("uid", 0)):
			root.position = Overlay.sim_to_3d(sim.hero["pos"] as Vector2, float(sim.hero.get("elev_y", 0.0)))
		var br: float = float(entry["base_rad"])
		var dn: Node3D = entry.get("dome") as Node3D
		if dn != null:
			var ds: float = lerpf(0.35, br * 0.64, pow(prog, 0.42))
			dn.scale = Vector3(ds, ds * 0.72, ds)
		var rn: Node3D = entry["ring_n"] as Node3D
		var rs: float = lerpf(0.38, 1.12, pow(prog, 0.45))
		rn.scale = Vector3(rs, 1.0, rs)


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

	# 3. Shoulder-Hovering Split Cracked Armor-Break Shield (Orange-Gold Face + Dark Bronze Rim!)
	var ab_piv := Node3D.new()
	ab_piv.visible = false
	var ab_m := StandardMaterial3D.new()
	ab_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ab_m.albedo_color = Color(1.00, 0.58, 0.20)
	var ab_back_m := StandardMaterial3D.new()
	ab_back_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ab_back_m.albedo_color = Color(0.24, 0.10, 0.06)
	var ab_b := BoxMesh.new(); ab_b.size = Vector3(0.11, 0.27, 0.04)
	var ab_bk := BoxMesh.new(); ab_bk.size = Vector3(0.145, 0.305, 0.025)
	for abi in range(2):
		var sgn: float = -1.0 if abi == 0 else 1.0
		var half_nd := Node3D.new()
		half_nd.position = Vector3(sgn * 0.11, 0.0, 0.0)
		half_nd.rotation.z = sgn * -0.26
		var hmi := MeshInstance3D.new(); hmi.mesh = ab_b; hmi.material_override = ab_m; hmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var bmi_s := MeshInstance3D.new(); bmi_s.mesh = ab_bk; bmi_s.material_override = ab_back_m; bmi_s.position.z = -0.015; bmi_s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		half_nd.add_child(bmi_s); half_nd.add_child(hmi)
		ab_piv.add_child(half_nd)
	root.add_child(ab_piv)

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
		"ab": ab_piv, "poison": pois_piv, "bubbles": bubbles, "taunt": taunt_piv,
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
	var db_cap: int = 6 if mobile_cool_vfx else 24
	for u in units:
		if not bool(u.get("alive", false)):
			continue
		var has_stun: bool = float(u.get("stun_t", 0.0)) > 0.04
		var has_slow: bool = maxf(float(u.get("slow_t", 0.0)), float(u.get("heavy_slow_t", 0.0))) > 0.04
		var has_ab: bool = float(u.get("armor_break_t", 0.0)) > 0.04
		var has_pois: bool = float(u.get("anti_heal_t", 0.0)) > 0.04
		var has_taunt: bool = float(u.get("taunted_t", 0.0)) > 0.04
		if not (has_stun or has_slow or has_ab or has_pois or has_taunt):
			continue
		var upos_db: Vector2 = u["pos"] as Vector2
		if mobile_cool_vfx and hpos_db.distance_squared_to(upos_db) > (13.5 * 13.5):
			continue
		var uid: int = int(u.get("uid", u.get("peer_id", -1)))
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
		r_nd.position = Overlay.sim_to_3d(upos_db, float(u.get("elev_y", 0.0)) + (0.08 if flat_arena_mode else 0.0))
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

		var ab_n: Node3D = dr["ab"] as Node3D
		ab_n.visible = has_ab
		if has_ab:
			var aba: float = t_now * 2.6
			ab_n.position = Vector3(cos(aba) * 0.58, head_y * 0.68, sin(aba) * 0.58)
			ab_n.rotation.y = -aba + PI * 0.5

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
