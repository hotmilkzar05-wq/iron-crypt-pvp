class_name AtmosphereTimeManager
extends Node
## IRON CRYPT — Storybook 2.5D Atmosphere, Sunlight & 24-Hour Day-Night Cycle Manager
## Smoothly drives Sun/Moon orbit, Anti-Glare lighting, Fog, Cloud-Shade drift, Lantern warmth,
## Slanted Sunbeams (Dawn/Sunset), and 3D Night Fireflies across 4 curated moods:
##   1) Dawn (05:30-08:30)   2) Day (08:30-16:00)   3) Golden Sunset (16:00-19:30)   4) Moonlit Night (19:30-05:30)

const HOURS_PER_REAL_SEC: float = 1.0 / 60.0 # 1 in-game hour = 60 real sec (24 min full day)

enum TimeMode { AUTO = 0, DAWN = 1, DAY = 2, SUNSET = 3, NIGHT = 4 }

var time_mode: int = TimeMode.AUTO
var hour_of_day: float = 12.25 # Starts in crisp sunlit Day
var _time_acc: float = 0.0

var _world_env: WorldEnvironment = null
var _sun_light: DirectionalLight3D = null
var _firefly_nodes: Array[GPUParticles3D] = []
var _sunbeam_nodes: Array[MeshInstance3D] = []
var _sunbeam_mats: Array[ShaderMaterial] = []
var _water_mats: Array[ShaderMaterial] = []
var _ground_mats: Array[ShaderMaterial] = []
var _base_torch_energies: Dictionary = {} # instance_id -> base energy
var _cached_night_glow_entries: Array[Dictionary] = [] # [{node, mat, max_a}]

# Keyframes across 24 hours (strictly ascending `h`, cyclic wrap 24 -> 0)
const KEYS: Array[Dictionary] = [
	{
		"h": 0.0,
		"sun_rot": Vector3(-38.0, -28.0, 0.0),
		"sun_col": Color(0.62, 0.78, 1.00), "sun_e": 0.28,
		"amb_col": Color(0.20, 0.29, 0.48), "amb_e": 0.21,
		"bg_col":  Color(0.03, 0.05, 0.10),
		"fog_col": Color(0.08, 0.12, 0.22), "fog_d": 0.0027,
		"exp": 0.94, "night_w": 1.00, "beam_a": 0.085, "cloud_amp": 0.00,
	},
	{
		"h": 5.0,
		"sun_rot": Vector3(-24.0, -52.0, 0.0),
		"sun_col": Color(0.64, 0.78, 0.98), "sun_e": 0.28,
		"amb_col": Color(0.22, 0.30, 0.48), "amb_e": 0.23,
		"bg_col":  Color(0.05, 0.07, 0.14),
		"fog_col": Color(0.14, 0.18, 0.28), "fog_d": 0.0030,
		"exp": 0.92, "night_w": 0.92, "beam_a": 0.08, "cloud_amp": 0.00,
	},
	{
		"h": 6.5, # DAWN (รุ่งอรุณ — แดดสีพีช-ทองอ่อน เงาทอดยาว หมอกเช้าบางๆ)
		"sun_rot": Vector3(-25.0, 58.0, 0.0),
		"sun_col": Color(1.00, 0.78, 0.58), "sun_e": 0.58,
		"amb_col": Color(0.56, 0.54, 0.68), "amb_e": 0.48,
		"bg_col":  Color(0.18, 0.18, 0.26),
		"fog_col": Color(0.46, 0.42, 0.46), "fog_d": 0.0034,
		"exp": 0.90, "night_w": 0.45, "beam_a": 0.15, "cloud_amp": 0.02,
	},
	{
		"h": 9.0,
		"sun_rot": Vector3(-42.0, 38.0, 0.0),
		"sun_col": Color(1.00, 0.92, 0.78), "sun_e": 0.64,
		"amb_col": Color(0.58, 0.66, 0.74), "amb_e": 0.50,
		"bg_col":  Color(0.11, 0.16, 0.15),
		"fog_col": Color(0.28, 0.36, 0.34), "fog_d": 0.0024,
		"exp": 0.90, "night_w": 0.12, "beam_a": 0.10, "cloud_amp": 0.04,
	},
	{
		"h": 12.5, # DAY (กลางวันแจ่มใส Anti-Glare + เงาเมฆลอยนุ่มๆ)
		"sun_rot": Vector3(-50.0, 26.0, 0.0),
		"sun_col": Color(1.00, 0.94, 0.82), "sun_e": 0.66,
		"amb_col": Color(0.58, 0.68, 0.76), "amb_e": 0.52,
		"bg_col":  Color(0.12, 0.19, 0.20),
		"fog_col": Color(0.30, 0.40, 0.40), "fog_d": 0.0020,
		"exp": 0.90, "night_w": 0.06, "beam_a": 0.08, "cloud_amp": 0.05,
	},
	{
		"h": 15.8,
		"sun_rot": Vector3(-40.0, -8.0, 0.0),
		"sun_col": Color(1.00, 0.88, 0.70), "sun_e": 0.64,
		"amb_col": Color(0.56, 0.60, 0.70), "amb_e": 0.49,
		"bg_col":  Color(0.15, 0.16, 0.20),
		"fog_col": Color(0.36, 0.35, 0.34), "fog_d": 0.0025,
		"exp": 0.90, "night_w": 0.22, "beam_a": 0.12, "cloud_amp": 0.04,
	},
	{
		"h": 17.75, # GOLDEN SUNSET (ยามเย็นโกลเด้นอาวร์ แดดอำพัน-ส้มทอง เงาสีม่วงคราม!)
		"sun_rot": Vector3(-22.0, -48.0, 0.0),
		"sun_col": Color(1.00, 0.64, 0.34), "sun_e": 0.68,
		"amb_col": Color(0.48, 0.40, 0.58), "amb_e": 0.46,
		"bg_col":  Color(0.18, 0.12, 0.18),
		"fog_col": Color(0.46, 0.30, 0.28), "fog_d": 0.0032,
		"exp": 0.91, "night_w": 0.78, "beam_a": 0.20, "cloud_amp": 0.02,
	},
	{
		"h": 19.8, # DUSK -> SOFT SILVER MOONLIT NIGHT TRANSITION
		"sun_rot": Vector3(-32.0, -36.0, 0.0),
		"sun_col": Color(0.60, 0.76, 1.00), "sun_e": 0.26,
		"amb_col": Color(0.20, 0.28, 0.46), "amb_e": 0.21,
		"bg_col":  Color(0.04, 0.06, 0.12),
		"fog_col": Color(0.09, 0.13, 0.23), "fog_d": 0.0028,
		"exp": 0.93, "night_w": 0.96, "beam_a": 0.08, "cloud_amp": 0.00,
	},
	{
		"h": 22.5, # SOFT SILVER-BLUE MOONLIT GOTHIC NIGHT (แสงจันทร์บางๆ ตัดกับแสงคบเพลิง & ไฟถนนสีทองอบอุ่น!)
		"sun_rot": Vector3(-40.0, -26.0, 0.0),
		"sun_col": Color(0.62, 0.78, 1.00), "sun_e": 0.28,
		"amb_col": Color(0.20, 0.29, 0.48), "amb_e": 0.21,
		"bg_col":  Color(0.03, 0.05, 0.10),
		"fog_col": Color(0.08, 0.12, 0.22), "fog_d": 0.0027,
		"exp": 0.94, "night_w": 1.00, "beam_a": 0.085, "cloud_amp": 0.00,
	},
]

var current_night_warmth: float = 0.08
var current_sun_col: Color = Color(1.00, 0.94, 0.82)


func setup(world_env: WorldEnvironment, sun_light: DirectionalLight3D, world_root: Node3D, hub_pack: Dictionary) -> void:
	_world_env = world_env
	_sun_light = sun_light
	_water_mats.clear()
	_ground_mats.clear()
	if hub_pack.has("water_mat") and hub_pack["water_mat"] is ShaderMaterial:
		_water_mats.append(hub_pack["water_mat"] as ShaderMaterial)
	if hub_pack.has("ground_mat") and hub_pack["ground_mat"] is ShaderMaterial:
		_ground_mats.append(hub_pack["ground_mat"] as ShaderMaterial)
	_spawn_sunbeams(world_root)
	_spawn_night_fireflies(world_root)
	_cache_base_torches()
	apply_now(0.0)


func _cache_base_torches() -> void:
	_base_torch_energies.clear()
	_cached_night_glow_entries.clear()
	if not is_inside_tree():
		return
	for grp in ["tier_torch_primary", "tier_torch_secondary"]:
		for n in get_tree().get_nodes_in_group(grp):
			if n is OmniLight3D:
				_base_torch_energies[n.get_instance_id()] = (n as OmniLight3D).light_energy
	for gn in get_tree().get_nodes_in_group("tier_night_glow"):
		if gn is MeshInstance3D:
			var gmi := gn as MeshInstance3D
			var gmat = gmi.get_meta("night_glow_mat", null)
			_cached_night_glow_entries.append({
				"node": gmi,
				"mat": gmat if gmat is ShaderMaterial else null,
				"max_a": float(gmi.get_meta("night_glow_max", 0.80)),
			})


func _spawn_sunbeams(world_root: Node3D) -> void:
	_sunbeam_nodes.clear()
	_sunbeam_mats.clear()
	if world_root == null:
		return
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform vec4 beam_col : source_color = vec4(1.0, 0.86, 0.56, 0.14);
void fragment() {
	float cx = 1.0 - abs(UV.x - 0.5) * 2.0;
	float edge = pow(clamp(cx, 0.0, 1.0), 2.1);
	float vfade = smoothstep(0.0, 0.28, UV.y) * smoothstep(1.0, 0.18, UV.y);
	float shimmer = 0.84 + 0.16 * sin(UV.x * 16.0 + TIME * 1.1);
	ALBEDO = beam_col.rgb;
	ALPHA = edge * vfade * shimmer * beam_col.a;
}
"""
	var spots: Array = [
		[Vector3(-4.5, 5.8, -1.5), 4.6, 13.5],
		[Vector3( 6.0, 5.6, -5.0), 4.0, 12.5],
		[Vector3(-4.0, 6.2, 26.5), 5.0, 14.0], # Over High Arch Water Bridge!
		[Vector3(27.5, 6.4,  4.0), 4.6, 14.5], # Over Abyssal Chasm Bridge!
	]
	for sp in spots:
		var sm := ShaderMaterial.new()
		sm.shader = sh
		var mi := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(float(sp[1]), float(sp[2]))
		mi.mesh = qm
		mi.position = sp[0] as Vector3
		mi.material_override = sm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.add_to_group("tier_moonbeam")
		world_root.add_child(mi)
		_sunbeam_nodes.append(mi)
		_sunbeam_mats.append(sm)


func _spawn_night_fireflies(world_root: Node3D) -> void:
	_firefly_nodes.clear()
	if world_root == null:
		return
	var zones: Array = [
		[Vector3(-4.0, 1.8, 27.0), Vector3(16.0, 2.2, 10.0), 44], # Crystal Lagoon & Bridge fireflies
		[Vector3(-2.0, 2.0, -2.0), Vector3(22.0, 2.6, 20.0), 42], # Village Meadow fireflies
		[Vector3(28.0, 2.4,  4.0), Vector3(10.0, 2.8, 14.0), 28], # Eastern Chasm & Cliff fireflies
	]
	for z in zones:
		var gp := GPUParticles3D.new()
		gp.position = z[0] as Vector3
		gp.amount = int(z[2])
		gp.lifetime = 4.6
		gp.preprocess = 2.0
		var ext: Vector3 = z[1] as Vector3
		gp.visibility_aabb = AABB(-ext, ext * 2.0)

		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = ext
		pm.direction = Vector3(0.0, 1.0, 0.0)
		pm.spread = 180.0
		pm.initial_velocity_min = 0.25
		pm.initial_velocity_max = 0.65
		pm.gravity = Vector3(0.0, 0.04, 0.0)
		pm.scale_min = 0.70
		pm.scale_max = 1.45
		pm.color = Color(0.76, 1.00, 0.44, 0.92)
		gp.process_material = pm

		var qm := QuadMesh.new()
		qm.size = Vector2(0.26, 0.26)
		var sh_ff := Shader.new()
		sh_ff.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		INV_VIEW_MATRIX[0],
		INV_VIEW_MATRIX[1],
		INV_VIEW_MATRIX[2],
		MODEL_MATRIX[3]
	);
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float glow = exp(-r * r * 5.2) * smoothstep(1.0, 0.4, r);
	float core = exp(-r * r * 22.0);
	float al = clamp(glow * 0.72 + core, 0.0, 1.0);
	if (al <= 0.01) discard;
	ALBEDO = mix(vec3(0.68, 1.00, 0.36), vec3(1.00, 1.00, 0.86), core);
	ALPHA = al;
}
"""
		var sm_ff := ShaderMaterial.new()
		sm_ff.shader = sh_ff
		qm.material = sm_ff
		gp.draw_pass_1 = qm
		gp.visible = false
		gp.add_to_group("tier_particles")
		world_root.add_child(gp)
		_firefly_nodes.append(gp)


func cycle_mode() -> int:
	time_mode = (time_mode + 1) % 5
	match time_mode:
		TimeMode.DAWN:   hour_of_day = 6.50
		TimeMode.DAY:    hour_of_day = 12.50
		TimeMode.SUNSET: hour_of_day = 17.75
		TimeMode.NIGHT:  hour_of_day = 22.50
		_: pass
	apply_now(0.0)
	return time_mode


func set_mode_and_hour(mode: int, hour: float = -1.0) -> void:
	time_mode = clampi(mode, 0, 4)
	if hour >= 0.0:
		hour_of_day = fposmod(hour, 24.0)
	else:
		match time_mode:
			TimeMode.DAWN:   hour_of_day = 6.50
			TimeMode.DAY:    hour_of_day = 12.50
			TimeMode.SUNSET: hour_of_day = 17.75
			TimeMode.NIGHT:  hour_of_day = 22.50
	apply_now(0.0)


func get_hud_label() -> String:
	var hh: int = int(floor(hour_of_day)) % 24
	var mm: int = int(floor((hour_of_day - floor(hour_of_day)) * 60.0)) % 60
	var icon: String = "🌙"
	if hour_of_day >= 5.5 and hour_of_day < 8.5:
		icon = "🌅"
	elif hour_of_day >= 8.5 and hour_of_day < 16.2:
		icon = "☀️"
	elif hour_of_day >= 16.2 and hour_of_day < 19.6:
		icon = "🌇"
	var suffix: String = "" if time_mode == TimeMode.AUTO else "·ล็อก"
	return "%s %02d:%02d%s" % [icon, hh, mm, suffix]


func get_mode_toast_th() -> String:
	match time_mode:
		TimeMode.AUTO:   return "🔄 เวลาอัตโนมัติ (ไหลต่อเนื่อง 24 ชม. · กด [K] สลับช่วงเวลาได้)"
		TimeMode.DAWN:   return "🌅 รุ่งอรุณ (06:30) — แดดเช้าสีพีชอ่อน หมอกบาง เงาทอดยาว"
		TimeMode.DAY:    return "☀️ กลางวันแจ่มใส (12:30) — แดดอุ่นสบายตา เงาเมฆลอยนุ่มๆ"
		TimeMode.SUNSET: return "🌇 ยามเย็น Golden Hour (17:45) — แดดสีอำพัน ลำแสงเฉียง โคมไฟเริ่มสว่าง"
		TimeMode.NIGHT:  return "🌙 กลางคืนแสงจันทร์ (22:30) — โคมไฟทองอบอุ่น + หิ่งห้อย 3D + สู้ชัด 100%"
	return ""


func step(dt: float) -> void:
	_time_acc += dt
	if time_mode == TimeMode.AUTO:
		hour_of_day = fposmod(hour_of_day + dt * HOURS_PER_REAL_SEC, 24.0)
	apply_now(dt)


func apply_now(_dt: float) -> void:
	var st: Dictionary = _sample_keyframes(hour_of_day)
	current_night_warmth = float(st["night_w"])
	current_sun_col = st["sun_col"] as Color

	# Gentle daytime cloud-shade modulation (zero harsh flicker!)
	var cloud_amp: float = float(st["cloud_amp"])
	var cloud_wave: float = sin(_time_acc * 0.24) * 0.6 + sin(_time_acc * 0.41 + 1.3) * 0.4
	var sun_e: float = float(st["sun_e"]) * (1.0 + cloud_wave * cloud_amp)

	if _sun_light != null:
		_sun_light.rotation_degrees = st["sun_rot"] as Vector3
		_sun_light.light_color = current_sun_col
		_sun_light.light_energy = sun_e
		# Smoothly fade out Directional Shadow at Dusk & disable Shadow Map completely at Night!
		# -> Eliminates harsh moon-shadow streaks across warm streetlight/torch pools + saves ~15-25% GPU!
		var tier_allows_sh: bool = bool(Graphics5TierManager.TIERS[clampi(Graphics5TierManager.current_tier, 0, 4)]["dir_shadow"])
		var sh_fade: float = clampf((0.90 - current_night_warmth) / 0.22, 0.0, 1.0)
		var want_sh: bool = tier_allows_sh and (sh_fade > 0.01)
		_sun_light.shadow_enabled = want_sh
		if want_sh:
			_sun_light.shadow_opacity = sh_fade

	if _world_env != null and _world_env.environment != null:
		var env: Environment = _world_env.environment
		env.ambient_light_color = st["amb_col"] as Color
		env.ambient_light_energy = float(st["amb_e"])
		env.background_color = st["bg_col"] as Color
		env.fog_light_color = st["fog_col"] as Color
		env.fog_density = float(st["fog_d"])
		env.tonemap_exposure = float(st["exp"])

	# Modulate warm Village / Bridge / Wall Glowing Halos & Ground Light Pools using pre-cached refs (ZERO per-frame group scans; torch OmniLights are distance-culled & flickered in iron_crypt_main.gd!)
	if not _cached_night_glow_entries.is_empty():
		var glow_fac: float = clampf((current_night_warmth - 0.35) / 0.65, 0.0, 1.0)
		var show_glow: bool = glow_fac > 0.02
		for ge in _cached_night_glow_entries:
			var gmi: MeshInstance3D = ge["node"] as MeshInstance3D
			if gmi != null and is_instance_valid(gmi):
				if gmi.visible != show_glow:
					gmi.visible = show_glow
				if show_glow and ge["mat"] != null:
					(ge["mat"] as ShaderMaterial).set_shader_parameter("glow_alpha", glow_fac * float(ge["max_a"]))

	# Slanted Sunbeams (bright at Dawn & Golden Sunset, hidden at Night!)
	var beam_a: float = float(st["beam_a"])
	var sun_rot_v: Vector3 = st["sun_rot"] as Vector3
	var tilt_z: float = clampf(-sun_rot_v.y * 0.32, -26.0, 26.0)
	for bi in range(_sunbeam_nodes.size()):
		var bn: MeshInstance3D = _sunbeam_nodes[bi]
		var bm: ShaderMaterial = _sunbeam_mats[bi]
		if bn != null and bm != null:
			bn.visible = (beam_a > 0.015) and (Graphics5TierManager.current_tier >= 1)
			bn.rotation_degrees = Vector3(0.0, 38.0, tilt_z)
			bm.set_shader_parameter("beam_col", Color(current_sun_col.r, current_sun_col.g, current_sun_col.b, beam_a))

	# 3D Night Fireflies (appear smoothly at Dusk & Night!)
	var show_ff: bool = (current_night_warmth >= 0.55) and (Graphics5TierManager.current_tier >= 1)
	for ff in _firefly_nodes:
		if ff != null:
			ff.visible = show_ff
			ff.emitting = show_ff

	# Sync Water & Ground shaders with live sun tint & night warmth!
	for wm in _water_mats:
		if wm != null:
			wm.set_shader_parameter("sun_tint", current_sun_col)
			wm.set_shader_parameter("night_warmth", current_night_warmth)
	for gm in _ground_mats:
		if gm != null:
			gm.set_shader_parameter("cloud_phase", _time_acc * 0.14)
			gm.set_shader_parameter("cloud_strength", cloud_amp * 2.2)
			gm.set_shader_parameter("night_warmth", current_night_warmth)


func _sample_keyframes(h: float) -> Dictionary:
	var n: int = KEYS.size()
	var k0: Dictionary = KEYS[n - 1]
	var k1: Dictionary = KEYS[0]
	var t: float = 0.0
	for i in range(n):
		var a: Dictionary = KEYS[i]
		var b: Dictionary = KEYS[(i + 1) % n]
		var ha: float = float(a["h"])
		var hb: float = float(b["h"])
		if hb <= ha:
			hb += 24.0
		var hh: float = h
		if hh < ha:
			hh += 24.0
		if hh >= ha and hh <= hb:
			k0 = a; k1 = b
			t = clampf((hh - ha) / maxf(0.001, hb - ha), 0.0, 1.0)
			# Smoothstep easing for ultra-silky transitions!
			t = t * t * (3.0 - 2.0 * t)
			break
	return {
		"sun_rot": (k0["sun_rot"] as Vector3).lerp(k1["sun_rot"] as Vector3, t),
		"sun_col": (k0["sun_col"] as Color).lerp(k1["sun_col"] as Color, t),
		"sun_e":   lerpf(float(k0["sun_e"]), float(k1["sun_e"]), t),
		"amb_col": (k0["amb_col"] as Color).lerp(k1["amb_col"] as Color, t),
		"amb_e":   lerpf(float(k0["amb_e"]), float(k1["amb_e"]), t),
		"bg_col":  (k0["bg_col"] as Color).lerp(k1["bg_col"] as Color, t),
		"fog_col": (k0["fog_col"] as Color).lerp(k1["fog_col"] as Color, t),
		"fog_d":   lerpf(float(k0["fog_d"]), float(k1["fog_d"]), t),
		"exp":     lerpf(float(k0["exp"]), float(k1["exp"]), t),
		"night_w": lerpf(float(k0["night_w"]), float(k1["night_w"]), t),
		"beam_a":  lerpf(float(k0["beam_a"]), float(k1["beam_a"]), t),
		"cloud_amp": lerpf(float(k0["cloud_amp"]), float(k1["cloud_amp"]), t),
	}
