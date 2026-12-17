extends RefCounted
class_name GvgArenaBuilder
## IRON CRYPT — 10/10 Sunlit Ancient Meadow Valley Arena ("หุบเขาทุ่งหญ้าวิหารโบราณ")!
## Art Direction: Albion Online x Genshin Mondstadt x Studio Ghibli (100% believable natural environment!)
## - TRUE 3D Sculpted Terrain Heightfield: Sunken winding turquoise mountain stream (y=-0.58m),
##   raised 6.0m ancient circular stone shrine plaza with 3 carved step tiers (y=+0.28m),
##   2 real curved 3D stone arch bridges (North & South, y=+0.42m crest), and terraced grassy mountain cliffs!
## - ZERO artificial neon circles, ZERO sci-fi '<' arrows, ZERO floating boxes, ZERO round ball flowers!
## - Believable natural covers: ivy-draped ruined temple stone walls, grass-capped rocky outcrops, mossy fallen logs.
## - 4 Natural Swaying Tall Meadow Reed Ambush Patches (RoV/LoL stealth tall grass) + 360 swaying 3D grass tufts + 180 sculpted 3D wildflowers!
## - Single Source of Truth enforced identically on Client (`CombatSim`) & Dedicated Server (`dedicated_room_server.gd`).

const ShaderBank := preload("res://scripts/systems/gothic_shader_bank.gd")
const MeshBatcher := preload("res://scripts/systems/static_mesh_batcher.gd")
const RigLoader := preload("res://scripts/systems/gothic_rig_loader.gd")
const Foliage := preload("res://scripts/systems/gothic_foliage_builder.gd")

const SIM_OFFSET := Vector2(52.0, 52.0)
const HALF_X: float = 25.2
const HALF_Z: float = 14.6
const ARENA_MIN := Vector2(26.8, 37.4)
const ARENA_MAX := Vector2(77.2, 66.6)
const BLUE_BASE := Vector2(30.8, 52.0)
const RED_BASE := Vector2(73.2, 52.0)
const BASE_SAFE_R: float = 4.5
const FLAG_POS := Vector2(52.0, 52.0)
const FLAG_RADIUS: float = 6.0

const COVER_PILLARS_SIM: Array[Vector2] = [
	Vector2(45.6, 48.5),
	Vector2(58.4, 55.5),
	Vector2(45.4, 55.8),
	Vector2(58.6, 48.2),
]
const COVER_PILLAR_R: float = 1.40

# 10 Waist-High 180°-Rotationally-Symmetric Natural Covers (ivy ruined masonry, grass-capped cliff outcrops, mossy logs)
# Format: [world_x, world_z, rot_deg, kind("ruin_wall"|"grass_outcrop"|"moss_log"), scale, col_r]
const TACTICAL_COVERS_WORLD: Array = [
	# 4 Long Curved/Angled Ancient Ruined Masonry Walls hugging the 6.0m Shrine Plaza
	[-7.2, -3.8,  34.0, "ruin_wall",     1.05, 1.22],
	[ 7.2,  3.8, 214.0, "ruin_wall",     1.05, 1.22],
	[-7.4,  4.0, -34.0, "ruin_wall",     1.05, 1.22],
	[ 7.4, -4.0, 146.0, "ruin_wall",     1.05, 1.22],
	# 2 Mid-Lane Base-Front Grass-Capped Cliff Outcrops (3-Exit Base Gates -> 0.0% Spawn Camp!)
	[-13.8,  0.0,  15.0, "grass_outcrop", 1.12, 1.50],
	[ 13.8,  0.0, 195.0, "grass_outcrop", 1.12, 1.50],
	# 4 Wing Natural Covers (Terraced Grassy Outcrops & Fallen Mossy Logs)
	[-12.2, -7.2,  24.0, "grass_outcrop", 1.00, 1.38],
	[ 12.2,  7.2, 204.0, "grass_outcrop", 1.00, 1.38],
	[ -4.2, -8.8, -16.0, "moss_log",      1.06, 1.30],
	[  4.2,  8.8, 164.0, "moss_log",      1.06, 1.30],
]

# 4 Natural Tall Meadow Reed Ambush Patches (nestled organically beside stream banks & ruin corners!)
const AMBUSH_BUSHES_WORLD: Array[Vector2] = [
	Vector2(-5.4, -7.4),
	Vector2( 5.4, -7.4),
	Vector2(-5.4,  7.4),
	Vector2( 5.4,  7.4),
]
const AMBUSH_BUSH_R: float = 2.05
const AMBUSH_REVEAL_PROX: float = 2.60

# North & South Curved Stone Arch Bridges spanning across the winding crystal stream
const BRIDGE_NORTH_Z: float = -10.2
const BRIDGE_SOUTH_Z: float =  10.2
const BRIDGE_HALF_LEN_X: float = 2.95
const BRIDGE_HALF_WID_Z: float = 1.65

static var _cached_obstacles: Array[Dictionary] = []
static var _reed_patch_mesh: ArrayMesh = null
static var _reed_patch_mat: ShaderMaterial = null


static func _stream_center_x(wz: float) -> float:
	return sin(wz * 0.19) * 1.65


static func sample_arena_y(sim_pos: Vector2) -> float:
	## Exact 3D Walkable Surface Elevation matching the sculpted terrain, raised 6.0m shrine steps,
	## curved North/South stone arch bridges, and shallow sunken mountain stream!
	var w: Vector2 = sim_pos - SIM_OFFSET
	var r_cen: float = w.length()
	# 1. Raised Circular 6.0m Ancient Stone Shrine Plaza (+0.28m with smooth 3-step ramp from r=6.95 -> 5.95)
	if r_cen <= 6.95:
		var plaza_u: float = clampf((6.95 - r_cen) / 1.00, 0.0, 1.0)
		var smooth_u: float = plaza_u * plaza_u * (3.0 - 2.0 * plaza_u)
		return smooth_u * 0.28

	# 2. Curved North & South Stone Arch Bridges spanning over the stream (parabolic arch peaking at +0.42m!)
	for bz in [BRIDGE_NORTH_Z, BRIDGE_SOUTH_Z]:
		var bx: float = _stream_center_x(bz)
		var dx: float = absf(w.x - bx)
		var dz: float = absf(w.y - bz)
		if dx <= BRIDGE_HALF_LEN_X and dz <= BRIDGE_HALF_WID_Z:
			var u: float = clampf(1.0 - (dx / BRIDGE_HALF_LEN_X), 0.0, 1.0)
			return 0.06 + sin(u * PI * 0.5) * 0.36

	# 3. Winding Sunken Crystal Stream Riverbed (gentle slope down to y=-0.46m riverbed; water surface sits at y=-0.20m!)
	var sx: float = _stream_center_x(w.y)
	var d_st: float = absf(w.x - sx)
	if d_st < 2.85:
		var bank_u: float = clampf((2.85 - d_st) / 1.45, 0.0, 1.0)
		var s_u: float = bank_u * bank_u * (3.0 - 2.0 * bank_u)
		# Blend cleanly near the 6.0m shrine plaza edge so stairs never clip water
		var plaza_fade: float = clampf((r_cen - 6.8) / 1.1, 0.0, 1.0)
		return -0.46 * s_u * plaza_fade

	return 0.0


static func _sample_terrain_mesh_y(wx: float, wz: float) -> float:
	## Sculpted terrain heightfield including sunken riverbed (-0.60m), raised plaza (+0.26m),
	## and terraced grassy mountain cliffs around the outer valley perimeter!
	var w := Vector2(wx, wz)
	var r_cen: float = w.length()
	var oval_d: float = Vector2(wx / 25.8, wz / 15.0).length()

	# Sunken stream trench (runs continuously from North spring to South valley under the bridges!)
	var sx: float = _stream_center_x(wz)
	var d_st: float = absf(wx - sx)
	var plaza_fade: float = clampf((r_cen - 6.3) / 1.2, 0.0, 1.0)
	var trench_y: float = 0.0
	if d_st < 3.0:
		var tu: float = clampf((3.0 - d_st) / 1.55, 0.0, 1.0)
		trench_y = -0.62 * (tu * tu * (3.0 - 2.0 * tu)) * plaza_fade

	# Gentle earthen mound under the raised circular center temple (stays slightly beneath the 3 carved stone step cylinders so grass NEVER pokes through!)
	var plaza_y: float = 0.0
	if r_cen < 7.5:
		var pu: float = clampf((7.5 - r_cen) / 1.45, 0.0, 1.0)
		plaza_y = 0.12 * (pu * pu * (3.0 - 2.0 * pu))

	# Terraced Grassy Mountain Cliffs along outer valley rim (tall sculpted cliffs on North/West/East backdrop, gentle drop on South foreground!)
	var rim_y: float = 0.0
	if oval_d > 0.98:
		var is_backdrop_f: float = clampf((3.5 - (wx * 0.62 + wz * 0.78)) / 9.0, 0.0, 1.0)
		var out_t: float = clampf((oval_d - 0.98) / 0.55, 0.0, 1.0)
		# Stepped cliff terraces (2 crisp grassy plateaus + rolling ridge!)
		var step1: float = smoothstep(0.02, 0.16, out_t) * 1.35
		var step2: float = smoothstep(0.32, 0.50, out_t) * 1.95
		var hill_wave: float = (sin(wx * 0.18 + wz * 0.14) * 0.5 + 0.5) * 1.45 * out_t
		var stream_cut: float = clampf((d_st - 1.8) / 2.2, 0.0, 1.0) # Keeps stream canyon carved cleanly through cliffs!
		var back_cliff: float = (step1 + step2 + hill_wave) * stream_cut
		var front_drop: float = -smoothstep(0.04, 0.30, out_t) * 1.65 * stream_cut
		rim_y = lerpf(front_drop, back_cliff, is_backdrop_f)

	# Subtle gentle organic meadow undulation outside paths
	var micro: float = sin(wx * 0.35 + cos(wz * 0.32)) * 0.04 * clampf((r_cen - 7.5) / 3.0, 0.0, 1.0) * clampf((d_st - 2.6) / 1.5, 0.0, 1.0)
	return plaza_y + trench_y + rim_y + micro


static func get_static_obstacles(_include_rich_3d: bool = true) -> Array[Dictionary]:
	## Single Source of Truth for ALL solid impassable boulders, long angled ruined walls & flag plinth!
	if not _cached_obstacles.is_empty():
		return _cached_obstacles
	var obs: Array[Dictionary] = [{"pos": FLAG_POS, "r": 0.78, "blocks_proj": false}]
	for c in TACTICAL_COVERS_WORLD:
		var wx: float = float(c[0])
		var wz: float = float(c[1])
		var ry_deg: float = float(c[2])
		var kind_s: String = str(c[3])
		var r_c: float = float(c[5])
		var cen_sim := Vector2(wx, wz) + SIM_OFFSET
		if kind_s == "ruin_wall":
			var rad_r: float = deg_to_rad(ry_deg)
			var axis := Vector2(cos(rad_r), -sin(rad_r)) * 0.94
			obs.append({"pos": cen_sim - axis, "r": r_c})
			obs.append({"pos": cen_sim + axis, "r": r_c})
		else:
			obs.append({"pos": cen_sim, "r": r_c})
	_cached_obstacles = obs
	return _cached_obstacles


static func get_ambush_bush_index(sim_pos: Vector2) -> int:
	var w: Vector2 = sim_pos - SIM_OFFSET
	var r2: float = AMBUSH_BUSH_R * AMBUSH_BUSH_R
	for i in range(AMBUSH_BUSHES_WORLD.size()):
		if w.distance_squared_to(AMBUSH_BUSHES_WORLD[i]) <= r2:
			return i
	return -1


static func is_on_breeze_trail(sim_pos: Vector2) -> bool:
	var w: Vector2 = sim_pos - SIM_OFFSET
	if absf(w.x) > 21.0:
		return false
	var arc_y_top: float = -10.2 + pow(w.x / 22.0, 2.0) * 5.6
	var arc_y_bot: float =  10.2 - pow(w.x / 22.0, 2.0) * 5.6
	return absf(w.y - arc_y_top) <= 1.80 or absf(w.y - arc_y_bot) <= 1.80


static func is_in_stream(sim_pos: Vector2) -> bool:
	var w: Vector2 = sim_pos - SIM_OFFSET
	if w.length() <= FLAG_RADIUS + 0.75:
		return false
	var sx: float = _stream_center_x(w.y)
	if absf(w.x - sx) > 1.85:
		return false
	for bz in [BRIDGE_NORTH_Z, BRIDGE_SOUTH_Z]:
		var bx: float = _stream_center_x(bz)
		if absf(w.y - bz) <= BRIDGE_HALF_WID_Z and absf(w.x - bx) <= BRIDGE_HALF_LEN_X:
			return false
	return true


static func _clamp_to_oval(pos: Vector2, unit_r: float) -> Vector2:
	var rel: Vector2 = pos - SIM_OFFSET
	var rx: float = maxf(2.0, HALF_X - unit_r)
	var rz: float = maxf(2.0, HALF_Z - unit_r)
	var nx: float = rel.x / rx
	var nz: float = rel.y / rz
	var d2: float = nx * nx + nz * nz
	if d2 > 1.0:
		var inv_d: float = 1.0 / sqrt(d2)
		rel.x *= inv_d
		rel.y *= inv_d
	return SIM_OFFSET + rel


static func clamp_pos_against_arena(pos: Vector2, unit_r: float = 0.55, include_rich_3d: bool = true) -> Vector2:
	var p: Vector2 = _clamp_to_oval(pos, unit_r)
	var obs: Array[Dictionary] = get_static_obstacles(include_rich_3d)
	for _pass in range(3):
		var hit_any: bool = false
		for ob in obs:
			var op: Vector2 = ob["pos"] as Vector2
			var min_d: float = float(ob["r"]) + unit_r
			var dv: Vector2 = p - op
			var d2: float = dv.length_squared()
			if d2 < min_d * min_d:
				var nrm: Vector2
				if d2 > 0.000001:
					nrm = dv / sqrt(d2)
				else:
					var to_flag: Vector2 = FLAG_POS - op
					nrm = to_flag.normalized() if to_flag.length_squared() > 0.0001 else Vector2(1.0, 0.0)
				p = _clamp_to_oval(op + nrm * min_d, unit_r)
				hit_any = true
		if not hit_any:
			break
	return p


static func raycast_obstacles(from_p: Vector2, to_p: Vector2, proj_r: float = 0.14, include_rich_3d: bool = true) -> Dictionary:
	var d: Vector2 = to_p - from_p
	var len_sq: float = d.length_squared()
	if len_sq < 0.00001:
		return {"hit": false, "pos": to_p, "t": 1.0}
	var best_t: float = 2.0
	var hit_any: bool = false
	var obs: Array[Dictionary] = get_static_obstacles(include_rich_3d)
	for ob in obs:
		if not bool(ob.get("blocks_proj", true)):
			continue
		var c: Vector2 = ob["pos"] as Vector2
		var r: float = maxf(0.15, float(ob["r"]) + proj_r - 0.12)
		var f: Vector2 = from_p - c
		var b: float = 2.0 * f.dot(d)
		var cv: float = f.dot(f) - r * r
		if cv <= 0.0:
			if f.dot(d) < 0.0:
				best_t = 0.0
				hit_any = true
				break
			continue
		var disc: float = b * b - 4.0 * len_sq * cv
		if disc < 0.0:
			continue
		var t_hit: float = (-b - sqrt(disc)) / (2.0 * len_sq)
		if t_hit >= 0.0 and t_hit <= 1.0 and t_hit < best_t:
			best_t = t_hit
			hit_any = true
	if hit_any:
		return {"hit": true, "pos": from_p + d * clampf(best_t, 0.0, 1.0), "t": best_t}
	return {"hit": false, "pos": to_p, "t": 1.0}


static func _make_stone_mat(col: Color, outline_w: float = 0.022) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.94
	m.metallic = 0.0
	var tex: Texture2D = ShaderBank._load_image_tex_safe("res://assets/textures/ground_cobble_plaza.jpg")
	if tex != null:
		m.albedo_texture = tex
		m.uv1_triplanar = true
		m.uv1_scale = Vector3(0.42, 0.42, 0.42)
	if outline_w > 0.001 and not OS.has_feature("web"):
		m.next_pass = RigLoader._get_building_outline_pass(outline_w, Color(0.08, 0.10, 0.08, 1.0))
	return m


static func _place_prop(parent: Node3D, path: String, pos: Vector3, rot_deg: float = 0.0, sc: Vector3 = Vector3.ONE, tint: Color = Color.WHITE, outline_w: float = 0.024, cast_sh: bool = false) -> Node3D:
	var nd: Node3D = RigLoader.instantiate_prop(path)
	if nd == null:
		return null
	nd.position = pos
	nd.rotation_degrees.y = rot_deg
	nd.scale = sc
	var st_s: Array[Node] = [nd]
	while not st_s.is_empty():
		var cur: Node = st_s.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_sh else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if tint != Color.WHITE:
				var m: Material = mi.get_active_material(0)
				if m is StandardMaterial3D:
					var dm: StandardMaterial3D = (m as StandardMaterial3D).duplicate()
					dm.albedo_color = dm.albedo_color * tint
					dm.roughness = 0.92
					mi.material_override = dm
		for ch in cur.get_children():
			st_s.append(ch)
	parent.add_child(nd)
	if outline_w > 0.001 and not OS.has_feature("web"):
		RigLoader.apply_building_outline(nd, outline_w, Color(0.08, 0.10, 0.08, 1.0))
	return nd


static func _build_sculpted_meadow_terrain(use_rich: bool) -> MeshInstance3D:
	## True 3D Sculpted Heightfield Mesh (116x88 grid, 132x100m full valley span -> ZERO empty corner void!)
	## with real sunken stream trench, raised circular stone shrine plateau, and mossy terraced mountain cliffs!
	var nx: int = 116 if use_rich else 68
	var nz: int = 88 if use_rich else 52
	var span_x: float = 132.0
	var span_z: float = 100.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var grid_p: Array = []
	for iz in range(nz + 1):
		var row: Array[Vector3] = []
		var wz: float = (float(iz) / float(nz) - 0.5) * span_z
		for ix in range(nx + 1):
			var wx: float = (float(ix) / float(nx) - 0.5) * span_x
			row.append(Vector3(wx, _sample_terrain_mesh_y(wx, wz), wz))
		grid_p.append(row)

	for iz in range(nz):
		var v0: float = float(iz) / float(nz)
		var v1: float = float(iz + 1) / float(nz)
		for ix in range(nx):
			var u0: float = float(ix) / float(nx)
			var u1: float = float(ix + 1) / float(nx)
			var p00: Vector3 = grid_p[iz][ix]
			var p10: Vector3 = grid_p[iz][ix + 1]
			var p01: Vector3 = grid_p[iz + 1][ix]
			var p11: Vector3 = grid_p[iz + 1][ix + 1]
			st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
			st.set_uv(Vector2(u1, v0)); st.add_vertex(p10)
			st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)
			st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
			st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)
			st.set_uv(Vector2(u0, v1)); st.add_vertex(p01)
	st.generate_normals()

	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode specular_disabled;

uniform sampler2D tex_grass : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_stone : source_color, filter_linear_mipmap, repeat_enable;

varying vec3 v_world_pos;
varying vec3 v_world_nrm;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 w = v_world_pos.xz;
	float h_y = v_world_pos.y;
	float slope = clamp(1.0 - v_world_nrm.y, 0.0, 1.0);
	float r_cen = length(w);
	float oval_d = length(vec2(w.x / 25.8, w.y / 15.0));

	// Hand-painted real grass & stone textures blended softly
	vec3 g_tex = texture(tex_grass, w * 0.16).rgb;
	vec3 s_tex = texture(tex_stone, w * 0.25).rgb;
	float g_luma = clamp(dot(g_tex, vec3(0.3, 0.6, 0.1)) * 1.15, 0.68, 1.16);
	float s_luma = clamp(dot(s_tex, vec3(0.33, 0.34, 0.33)) * 1.08, 0.70, 1.14);

	// 1. Rich Sunlit Ghibli / Mondstadt Meadow Palette (Cool Emerald Forest West -> Warm Golden-Olive Autumn East!)
	float zone_t = clamp((w.x + 19.0) / 38.0, 0.0, 1.0);
	float n1 = sin(w.x * 0.22 + cos(w.y * 0.25)) * 0.5 + 0.5;
	float n2 = sin(w.x * 0.55 - w.y * 0.48) * cos(w.y * 0.52 + w.x * 0.35) * 0.5 + 0.5;
	float n3 = sin(w.x * 1.15 + w.y * 0.92) * 0.5 + 0.5;
	float dapple = n1 * 0.52 + n2 * 0.33 + n3 * 0.15;

	vec3 meadow_west = mix(vec3(0.18, 0.38, 0.15), vec3(0.30, 0.52, 0.20), dapple);
	vec3 meadow_mid  = mix(vec3(0.24, 0.44, 0.16), vec3(0.38, 0.56, 0.21), dapple);
	vec3 meadow_east = mix(vec3(0.38, 0.42, 0.16), vec3(0.55, 0.48, 0.19), dapple);
	vec3 grass_c = zone_t < 0.5
		? mix(meadow_west, meadow_mid, smoothstep(0.14, 0.48, zone_t))
		: mix(meadow_mid, meadow_east, smoothstep(0.52, 0.86, zone_t));
	grass_c *= mix(0.82, 1.14, g_luma);

	// 2. Organic Sunlit Dirt Footpaths (Center + Upper & Lower Curved Flank Trails — ZERO sci-fi arrows!)
	float wob_mid = sin(w.x * 0.26) * 0.55;
	float road_mid = 1.0 - smoothstep(1.35, 3.05, abs(w.y - wob_mid));
	float arc_y_top = -10.2 + pow(w.x / 22.0, 2.0) * 5.6;
	float arc_y_bot =  10.2 - pow(w.x / 22.0, 2.0) * 5.6;
	float road_top = 1.0 - smoothstep(0.95, 2.35, abs(w.y - arc_y_top));
	float road_bot = 1.0 - smoothstep(1.05, 2.45, abs(w.y - arc_y_bot));
	float road_m = clamp(max(road_mid, max(road_top, road_bot)) * (1.0 - smoothstep(20.5, 24.5, abs(w.x))), 0.0, 1.0);
	vec3 dirt_c = mix(vec3(0.45, 0.36, 0.23), vec3(0.58, 0.47, 0.31), dapple) * mix(0.86, 1.10, s_luma);
	vec3 col = mix(grass_c, dirt_c, road_m * 0.82);

	// 3. Sunken Pebble Riverbed & Dark Mossy Wet Banks inside Stream Trench!
	float sx = sin(w.y * 0.19) * 1.65;
	float d_st = abs(w.x - sx);
	float in_bed = (1.0 - smoothstep(1.55, 2.95, d_st)) * smoothstep(6.2, 7.2, r_cen);
	vec3 bed_c = mix(vec3(0.12, 0.24, 0.22), vec3(0.32, 0.36, 0.26), smoothstep(0.8, 2.6, d_st)) * s_luma;
	col = mix(col, bed_c, in_bed * 0.92);

	// 4. Steep Cliff Rock Shading (turns terraced mountain cliff walls into weathered mossy limestone!)
	float rock_m = smoothstep(0.08, 0.24, slope);
	vec3 cliff_c = mix(vec3(0.24, 0.27, 0.23), vec3(0.42, 0.43, 0.36), s_luma * 0.78 + dapple * 0.22);
	col = mix(col, cliff_c, rock_m * 0.94);

	// 5. Raised Circular 6.0m Ancient Stone Shrine Plaza (weathered sunlit mossy flagstones!)
	float in_plaza = 1.0 - smoothstep(5.85, 6.45, r_cen);
	vec2 st_p = w * 0.62;
	st_p.x += mod(floor(st_p.y), 2.0) * 0.5;
	vec2 f_uv = fract(st_p);
	float seam = max(1.0 - smoothstep(0.0, 0.06, min(f_uv.x, 1.0 - f_uv.x)), 1.0 - smoothstep(0.0, 0.06, min(f_uv.y, 1.0 - f_uv.y)));
	float cell_v = (hash21(floor(st_p)) - 0.5) * 0.07;
	vec3 shrine_stone = (vec3(0.46, 0.47, 0.41) + cell_v) * mix(0.85, 1.10, s_luma);
	vec3 moss_joint = mix(vec3(0.24, 0.38, 0.18), vec3(0.22, 0.24, 0.20), smoothstep(5.8, 2.2, r_cen));
	shrine_stone = mix(shrine_stone, moss_joint, seam * 0.60);
	float r_out = 1.0 - smoothstep(0.0, 0.16, abs(r_cen - 5.88));
	float r_in  = 1.0 - smoothstep(0.0, 0.12, abs(r_cen - 3.35));
	shrine_stone = mix(shrine_stone, vec3(0.62, 0.56, 0.36), clamp(r_out * 0.48 + r_in * 0.34, 0.0, 0.62));
	col = mix(col, shrine_stone, in_plaza * 0.96);

	// 6. Soft Natural Blue & Red Base Sanctuary Clearings
	float d_blue = length(w - vec2(-21.2, 0.0));
	float d_red  = length(w - vec2( 21.2, 0.0));
	col = mix(col, vec3(0.34, 0.46, 0.52) * s_luma, (1.0 - smoothstep(3.4, 4.5, d_blue)) * 0.54);
	col = mix(col, vec3(0.54, 0.38, 0.30) * s_luma, (1.0 - smoothstep(3.4, 4.5, d_red))  * 0.54);

	// 7. Gentle Deep-Forest Canopy Shadow Vignette on Outer Valley Rim
	float outer_sh = smoothstep(1.04, 1.52, oval_d);
	col *= mix(1.0, 0.64, outer_sh);
	col *= (1.0 + clamp(h_y * 0.03, -0.10, 0.10));

	ALBEDO = col;
	ROUGHNESS = 0.95;
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	var t_gr: Texture2D = ShaderBank._load_image_tex_safe("res://assets/textures/ground_velvet_grass.jpg")
	var t_st: Texture2D = ShaderBank._load_image_tex_safe("res://assets/textures/ground_cobble_plaza.jpg")
	if t_gr != null:
		sm.set_shader_parameter("tex_grass", t_gr)
	if t_st != null:
		sm.set_shader_parameter("tex_stone", t_st)

	var mi := MeshInstance3D.new()
	mi.name = "SculptedMeadowTerrain"
	mi.mesh = st.commit()
	mi.material_override = sm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func _build_crystal_stream_water(parent: Node3D) -> MeshInstance3D:
	## Animated Translucent Crystal-Turquoise Mountain Stream flowing inside the sunken riverbed (y=-0.20m)
	## with sparkling sunlit ripples, whitewater foam along banks, and depth color gradient!
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var z_steps: int = 80
	var z_min: float = -48.0
	var z_max: float =  48.0
	var half_w: float = 2.65
	for i in range(z_steps):
		var v0: float = float(i) / float(z_steps)
		var v1: float = float(i + 1) / float(z_steps)
		var z0: float = lerpf(z_min, z_max, v0)
		var z1: float = lerpf(z_min, z_max, v1)
		var x0: float = _stream_center_x(z0)
		var x1: float = _stream_center_x(z1)
		var p00 := Vector3(x0 - half_w, -0.20, z0)
		var p10 := Vector3(x0 + half_w, -0.20, z0)
		var p01 := Vector3(x1 - half_w, -0.20, z1)
		var p11 := Vector3(x1 + half_w, -0.20, z1)
		st.set_normal(Vector3.UP); st.set_uv(Vector2(0.0, v0 * 14.0)); st.add_vertex(p00)
		st.set_normal(Vector3.UP); st.set_uv(Vector2(1.0, v0 * 14.0)); st.add_vertex(p10)
		st.set_normal(Vector3.UP); st.set_uv(Vector2(1.0, v1 * 14.0)); st.add_vertex(p11)
		st.set_normal(Vector3.UP); st.set_uv(Vector2(0.0, v0 * 14.0)); st.add_vertex(p00)
		st.set_normal(Vector3.UP); st.set_uv(Vector2(1.0, v1 * 14.0)); st.add_vertex(p11)
		st.set_normal(Vector3.UP); st.set_uv(Vector2(0.0, v1 * 14.0)); st.add_vertex(p01)

	var sh_w := Shader.new()
	sh_w.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

varying vec3 v_wp;

void vertex() {
	v_wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float edge_d = abs(UV.x - 0.5) * 2.0; // 0=center, 1=bank edge
	float r_cen = length(v_wp.xz);
	// Hide cleanly underneath the raised 6.0m center stone temple island
	if (r_cen < 5.75) discard;
	float flow_v = UV.y - TIME * 0.52;
	float r1 = sin(flow_v * 5.2 + UV.x * 7.0) * cos(UV.x * 9.0 - flow_v * 3.4) * 0.5 + 0.5;
	float r2 = sin(flow_v * 8.4 - UV.x * 11.0 + TIME * 1.4) * 0.5 + 0.5;
	float sparkle = pow(r1 * r2, 3.2);
	float bank_foam = smoothstep(0.56, 0.80, edge_d) * (1.0 - smoothstep(0.84, 0.99, edge_d)) * (0.45 + 0.55 * r1);
	float streak = pow(sin(UV.x * 18.0 + sin(flow_v * 3.2) * 1.4) * 0.5 + 0.5, 6.0) * (1.0 - edge_d) * 0.34;
	vec3 deep_c = vec3(0.09, 0.42, 0.48);
	vec3 shal_c = vec3(0.22, 0.66, 0.64);
	vec3 col = mix(deep_c, shal_c, smoothstep(0.10, 0.78, edge_d) * 0.72 + r1 * 0.28);
	col = mix(col, vec3(0.90, 0.98, 0.98), clamp(bank_foam * 0.74 + streak + sparkle * 0.80, 0.0, 0.90));
	float alpha = (1.0 - smoothstep(0.76, 1.0, edge_d)) * smoothstep(5.75, 6.45, r_cen) * 0.86;
	if (alpha <= 0.01) discard;
	ALBEDO = col;
	ALPHA = alpha;
}
"""
	var sm_w := ShaderMaterial.new()
	sm_w.shader = sh_w
	var mi := MeshInstance3D.new()
	mi.name = "CrystalMountainStream"
	mi.mesh = st.commit()
	mi.material_override = sm_w
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func _build_stream_lilypads_and_rocks(parent: Node3D, use_rich: bool) -> void:
	## Floating 3D Emerald Lily Pads (with occasional pink/cream blossoms!) + Smooth Wet River Stones!
	var pad_mat := StandardMaterial3D.new()
	pad_mat.albedo_color = Color(0.28, 0.64, 0.26)
	pad_mat.roughness = 0.75
	pad_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	var pad_mesh := CylinderMesh.new()
	pad_mesh.top_radius = 0.32; pad_mesh.bottom_radius = 0.30; pad_mesh.height = 0.03; pad_mesh.radial_segments = 10

	var lotus_mat := StandardMaterial3D.new()
	lotus_mat.albedo_color = Color(1.0, 0.82, 0.88)
	lotus_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var lotus_mesh := SphereMesh.new()
	lotus_mesh.radius = 0.10; lotus_mesh.height = 0.08; lotus_mesh.radial_segments = 6; lotus_mesh.rings = 3

	var pad_zs: Array[float] = [-13.4, -12.6, -8.3, -7.4, 7.2, 8.2, 12.6, 13.6]
	if use_rich:
		pad_zs.append_array([-14.8, -6.9, 6.8, 14.8])
	for pi in range(pad_zs.size()):
		var pz: float = pad_zs[pi]
		var px: float = _stream_center_x(pz) + (-0.68 if (pi % 2 == 0) else 0.62)
		var pad := MeshInstance3D.new()
		pad.mesh = pad_mesh
		var psc: float = 0.82 + float(pi % 3) * 0.24
		pad.scale = Vector3(psc, 1.0, psc)
		pad.position = Vector3(px, -0.18, pz)
		pad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pad.material_override = pad_mat
		parent.add_child(pad)
		if pi % 3 == 0:
			var lt := MeshInstance3D.new()
			lt.mesh = lotus_mesh
			lt.position = Vector3(px, -0.13, pz)
			lt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			lt.material_override = lotus_mat
			parent.add_child(lt)

	# Smooth mossy river stones half-submerged along banks (outside bridges!)
	for ri in range(10):
		var rz: float = (-13.0 + float(ri) * 2.8) if ri < 5 else (7.0 + float(ri - 5) * 1.9)
		if absf(rz) < 6.8 or absf(rz - BRIDGE_NORTH_Z) < 2.2 or absf(rz - BRIDGE_SOUTH_Z) < 2.2:
			continue
		var rx: float = _stream_center_x(rz) + (1.55 if (ri % 2 == 0) else -1.55)
		_place_prop(parent, "res://assets/models/nature_emerald/Rock_2_A_Color1.gltf", Vector3(rx, -0.36, rz), float(ri) * 55.0, Vector3(1.15, 0.78, 1.05), Color(0.54, 0.60, 0.54), 0.018)


static func _build_raised_shrine_plaza(parent: Node3D) -> void:
	## Raised Circular Ancient Stone Shrine Island (r=6.0m, y=+0.28m) with 3 Concentric Carved Stone Step Tiers,
	## 4 Asymmetric Weathered Mossy Temple Columns on diagonal corners!
	var step_mat := _make_stone_mat(Color(0.56, 0.58, 0.50), 0.022)
	var trim_mat := _make_stone_mat(Color(0.46, 0.50, 0.43), 0.022)
	var col_mat := _make_stone_mat(Color(0.52, 0.55, 0.48), 0.022)
	var moss_cap_m := StandardMaterial3D.new()
	moss_cap_m.albedo_color = Color(0.24, 0.46, 0.19)
	moss_cap_m.roughness = 0.92
	# 3 Concentric Carved Stone Step Tiers (r=6.78 / 6.42 / 6.06 rising cleanly above meadow & stream!)
	for tier in [
		[6.78, 0.22, -0.02, trim_mat],
		[6.42, 0.24,  0.08, step_mat],
		[6.06, 0.22,  0.17, step_mat],
	]:
		var cyl := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = float(tier[0]); cm.bottom_radius = float(tier[0]) + 0.14
		cm.height = float(tier[1]); cm.radial_segments = 40
		cyl.mesh = cm
		cyl.position = Vector3(0.0, float(tier[2]), 0.0)
		cyl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cyl.material_override = tier[3] as Material
		parent.add_child(cyl)

	# 4 Asymmetric Weathered Ancient Carved Stone Temple Columns on outer rim (r=6.10m -> ZERO obstruction inside 6.0m fight ring!)
	var col_specs: Array = [
		[deg_to_rad( 42.0), 1.05], # Low broken stump on camera-facing SE corner (never blocks heroes!)
		[deg_to_rad(142.0), 1.35],
		[deg_to_rad(220.0), 2.15], # Tallest ancient column on NW backdrop (just like concept art!)
		[deg_to_rad(318.0), 1.62],
	]
	for cs in col_specs:
		var ang: float = float(cs[0])
		var ch_h: float = float(cs[1])
		var px: float = cos(ang) * 6.10
		var pz: float = sin(ang) * 6.10
		# Square carved base plinth
		var base_b := MeshInstance3D.new()
		var bbm := BoxMesh.new()
		bbm.size = Vector3(0.92, 0.28, 0.92)
		base_b.mesh = bbm
		base_b.position = Vector3(px, 0.36, pz)
		base_b.rotation.y = ang
		base_b.material_override = trim_mat
		base_b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(base_b)
		# Weathered ancient fluted stone shaft
		var shaft := MeshInstance3D.new()
		var scm := CylinderMesh.new()
		scm.top_radius = 0.30; scm.bottom_radius = 0.35; scm.height = ch_h; scm.radial_segments = 10
		shaft.mesh = scm
		shaft.position = Vector3(px, 0.44 + ch_h * 0.5, pz)
		shaft.material_override = col_mat
		shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		parent.add_child(shaft)
		# Weathered broken mossy capital stone
		var cap_b := MeshInstance3D.new()
		var cbm := BoxMesh.new()
		cbm.size = Vector3(0.76, 0.18, 0.76)
		cap_b.mesh = cbm
		cap_b.position = Vector3(px, 0.46 + ch_h, pz)
		cap_b.rotation = Vector3(0.05, ang + 0.2, -0.04)
		cap_b.material_override = trim_mat
		cap_b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(cap_b)
		# Tiny organic moss tuft on column crown
		var ms := MeshInstance3D.new()
		var msm := SphereMesh.new()
		msm.radius = 0.24; msm.height = 0.16; msm.radial_segments = 7; msm.rings = 3
		ms.mesh = msm
		ms.position = Vector3(px + 0.12, 0.56 + ch_h, pz - 0.08)
		ms.material_override = moss_cap_m
		ms.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(ms)


static func _build_curved_arch_bridge(parent: Node3D, pos: Vector3, length_x: float = 5.8, width_z: float = 2.95) -> void:
	## Sculpted 3D Parabolic Curved Stone Arch Bridge with real open arch underside over the turquoise stream!
	var holder := Node3D.new()
	holder.position = pos
	parent.add_child(holder)

	var stone_deck_m := _make_stone_mat(Color(0.58, 0.59, 0.51), 0.022)
	var stone_curb_m := _make_stone_mat(Color(0.46, 0.49, 0.42), 0.020)

	# Build smooth 10-segment arched stone deck + arch underside ribs!
	var segs: int = 10
	var hw: float = width_z * 0.5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(segs):
		var u0: float = float(i) / float(segs)
		var u1: float = float(i + 1) / float(segs)
		var x0: float = (u0 - 0.5) * length_x
		var x1: float = (u1 - 0.5) * length_x
		var y0_top: float = 0.04 + sin(u0 * PI) * 0.38
		var y1_top: float = 0.04 + sin(u1 * PI) * 0.38
		var y0_bot: float = -0.34 + sin(u0 * PI) * 0.52
		var y1_bot: float = -0.34 + sin(u1 * PI) * 0.52
		# Top walkable deck quad
		var t00 := Vector3(x0, y0_top, -hw); var t10 := Vector3(x1, y1_top, -hw)
		var t01 := Vector3(x0, y0_top,  hw); var t11 := Vector3(x1, y1_top,  hw)
		st.set_uv(Vector2(u0 * 3.0, 0.0)); st.add_vertex(t00)
		st.set_uv(Vector2(u1 * 3.0, 0.0)); st.add_vertex(t10)
		st.set_uv(Vector2(u1 * 3.0, 1.5)); st.add_vertex(t11)
		st.set_uv(Vector2(u0 * 3.0, 0.0)); st.add_vertex(t00)
		st.set_uv(Vector2(u1 * 3.0, 1.5)); st.add_vertex(t11)
		st.set_uv(Vector2(u0 * 3.0, 1.5)); st.add_vertex(t01)
		# Front & Back curved stone arch facades!
		for sz in [-1.0, 1.0]:
			var zf: float = sz * hw
			var a0 := Vector3(x0, y0_top, zf); var a1 := Vector3(x1, y1_top, zf)
			var b0 := Vector3(x0, y0_bot, zf); var b1 := Vector3(x1, y1_bot, zf)
			if sz > 0.0:
				st.set_uv(Vector2(u0 * 3.0, 0.0)); st.add_vertex(a0)
				st.set_uv(Vector2(u1 * 3.0, 0.0)); st.add_vertex(a1)
				st.set_uv(Vector2(u1 * 3.0, 0.6)); st.add_vertex(b1)
				st.set_uv(Vector2(u0 * 3.0, 0.0)); st.add_vertex(a0)
				st.set_uv(Vector2(u1 * 3.0, 0.6)); st.add_vertex(b1)
				st.set_uv(Vector2(u0 * 3.0, 0.6)); st.add_vertex(b0)
			else:
				st.set_uv(Vector2(u0 * 3.0, 0.0)); st.add_vertex(a1)
				st.set_uv(Vector2(u1 * 3.0, 0.0)); st.add_vertex(a0)
				st.set_uv(Vector2(u1 * 3.0, 0.6)); st.add_vertex(b0)
				st.set_uv(Vector2(u0 * 3.0, 0.0)); st.add_vertex(a1)
				st.set_uv(Vector2(u1 * 3.0, 0.6)); st.add_vertex(b0)
				st.set_uv(Vector2(u0 * 3.0, 0.6)); st.add_vertex(b1)
	st.generate_normals()
	var arch_mi := MeshInstance3D.new()
	arch_mi.mesh = st.commit()
	arch_mi.material_override = stone_deck_m
	arch_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(arch_mi)

	# Curved low weathered stone curb blocks & 4 mossy corner end-posts (low ~0.34m above deck -> NEVER obscures heroes!)
	for sz in [-1.0, 1.0]:
		for i in range(6):
			var u: float = (float(i) + 0.5) / 6.0
			var bx: float = (u - 0.5) * (length_x - 0.45)
			var by: float = 0.04 + sin(u * PI) * 0.38
			var slope_a: float = cos(u * PI) * 0.24
			var blk := MeshInstance3D.new()
			var bbm := BoxMesh.new()
			bbm.size = Vector3((length_x - 0.45) / 6.0 - 0.06, 0.26, 0.28)
			blk.mesh = bbm
			blk.position = Vector3(bx, by + 0.13, sz * (hw - 0.14))
			blk.rotation.z = slope_a
			blk.material_override = stone_curb_m
			blk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			holder.add_child(blk)
		for sx in [-1.0, 1.0]:
			var post := MeshInstance3D.new()
			var pbm := BoxMesh.new()
			pbm.size = Vector3(0.42, 0.46, 0.42)
			post.mesh = pbm
			post.position = Vector3(sx * (length_x * 0.5 - 0.18), 0.24, sz * (hw - 0.14))
			post.material_override = stone_curb_m
			post.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			holder.add_child(post)


static func _build_ruined_masonry_wall(parent: Node3D, live_grp: Node3D, pos: Vector3, rot_deg: float, sc: float) -> void:
	## Believable Stepped Ancient Ruined Stone Masonry Wall (half-sunk into grass, tumbled rubble, mossy ivy cap — ZERO boxes!)
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation_degrees.y = rot_deg
	parent.add_child(holder)

	var st_m1 := _make_stone_mat(Color(0.55, 0.57, 0.49), 0.022)
	var st_m2 := _make_stone_mat(Color(0.46, 0.50, 0.42), 0.020)
	var ivy_m := StandardMaterial3D.new()
	ivy_m.albedo_color = Color(0.22, 0.48, 0.19)
	ivy_m.roughness = 0.90

	# Stepped organic masonry blocks: tallest in center (~1.05m), crumbled down to ~0.48m at both ends!
	var blocks: Array = [
		[Vector3(-1.28, 0.26,  0.02), Vector3(0.76, 0.56, 0.58),  0.04, st_m2],
		[Vector3(-0.56, 0.44, -0.02), Vector3(0.82, 0.92, 0.62), -0.02, st_m1],
		[Vector3( 0.22, 0.50,  0.01), Vector3(0.86, 1.04, 0.64),  0.02, st_m1],
		[Vector3( 0.96, 0.36, -0.02), Vector3(0.78, 0.76, 0.60), -0.05, st_m2],
		[Vector3( 1.54, 0.20,  0.04), Vector3(0.54, 0.44, 0.52),  0.08, st_m2],
		# Broken weathered cap stone tilted slightly on top
		[Vector3( 0.16, 1.04,  0.00), Vector3(0.76, 0.16, 0.68),  0.06, st_m2],
	]
	for bl in blocks:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = (bl[1] as Vector3) * sc
		mi.mesh = bm
		mi.position = (bl[0] as Vector3) * sc
		mi.rotation.z = float(bl[2])
		mi.material_override = bl[3] as Material
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(mi)

	# Creeping emerald ivy cushion draped over the ruined masonry crest!
	var ivy := MeshInstance3D.new()
	var ism := SphereMesh.new()
	ism.radius = 0.42 * sc; ism.height = 0.32 * sc; ism.radial_segments = 8; ism.rings = 4
	ivy.mesh = ism
	ivy.position = Vector3(-0.45 * sc, 0.92 * sc, 0.18 * sc)
	ivy.scale = Vector3(1.35, 0.75, 0.85)
	ivy.material_override = ivy_m
	ivy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(ivy)

	# Natural tumbled rubble stones & grass fern at wall base
	var rad_r: float = deg_to_rad(rot_deg)
	var ax := Vector3(cos(rad_r), 0.0, -sin(rad_r))
	_place_prop(parent, "res://assets/models/nature_emerald/Rock_2_A_Color1.gltf", pos + ax * (1.65 * sc), rot_deg + 40.0, Vector3(1.45, 1.05, 1.35), Color(0.58, 0.62, 0.54), 0.018)
	var b_nd: Node3D = Foliage.build_ghibli_bush(0)
	b_nd.position = pos - ax * (1.58 * sc)
	b_nd.scale = Vector3(0.42, 0.36, 0.42)
	live_grp.add_child(b_nd)


static func _build_grass_capped_outcrop(parent: Node3D, live_grp: Node3D, pos: Vector3, rot_deg: float, sc: float, is_autumn: bool) -> void:
	## Organic Layered Jagged Mossy Boulder Cluster + Fallen Mossy Timber & Ferns (ZERO flat discs/pancakes!)
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation_degrees.y = rot_deg
	parent.add_child(holder)

	var rock_tint_a: Color = Color(0.58, 0.59, 0.50) if is_autumn else Color(0.52, 0.57, 0.50)
	var rock_tint_b: Color = Color(0.48, 0.50, 0.43) if is_autumn else Color(0.44, 0.50, 0.44)
	# Layered asymmetric jagged cliff boulders clustered naturally together
	_place_prop(holder, "res://assets/models/nature_emerald/Rock_1_A_Color1.gltf", Vector3(-0.22 * sc, -0.05, 0.0), 12.0, Vector3(sc * 2.35, sc * 1.55, sc * 2.05), rock_tint_a, 0.022, true)
	_place_prop(holder, "res://assets/models/nature_emerald/Rock_3_B_Color1.gltf", Vector3(0.88 * sc, -0.06, 0.32 * sc), 68.0, Vector3(sc * 1.85, sc * 1.18, sc * 1.65), rock_tint_b, 0.020, true)
	_place_prop(holder, "res://assets/models/nature_emerald/Rock_2_A_Color1.gltf", Vector3(-0.92 * sc, -0.08, -0.35 * sc), 145.0, Vector3(sc * 1.45, sc * 0.92, sc * 1.38), rock_tint_b, 0.018)
	# Weathered mossy branch / timber resting against the boulder shoulder
	_place_prop(holder, "res://assets/models/castle/tree-log.glb", Vector3(0.32 * sc, 0.14 * sc, -0.62 * sc), 28.0, Vector3(sc * 1.45, sc * 1.15, sc * 1.15), Color(0.58, 0.54, 0.42), 0.020)

	# Lush Ghibli fern/shrub tufts growing organically around the boulder cracks!
	for bi in range(2):
		var b_nd: Node3D = Foliage.build_ghibli_bush((1 if is_autumn else 0) + bi)
		var off_b := Vector3(-0.78 * sc, 0.0, 0.58 * sc) if bi == 0 else Vector3(0.65 * sc, 0.0, -0.45 * sc)
		b_nd.position = pos + off_b
		var bs: float = (0.48 if bi == 0 else 0.36) * sc
		b_nd.scale = Vector3(bs, bs * 0.85, bs)
		live_grp.add_child(b_nd)


static func _ensure_tall_reed_assets() -> void:
	if _reed_patch_mesh == null:
		## Sculpted Natural Tall Meadow Reed & Golden-Tip Grass Ambush Patch (52 graceful curved tapered blades — ZERO broccoli balls!)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rng := RandomNumberGenerator.new()
		rng.seed = 7742
		for bi in range(52):
			var r_d: float = sqrt(rng.randf()) * (AMBUSH_BUSH_R * 0.86)
			var th: float = rng.randf() * TAU
			var base := Vector3(cos(th) * r_d, -0.04, sin(th) * r_d)
			var lean_a: float = th + rng.randf_range(-0.65, 0.65)
			var b_dir := Vector3(cos(lean_a), 0.0, sin(lean_a))
			var b_side := Vector3(-sin(lean_a), 0.0, cos(lean_a))
			var center_boost: float = 1.0 - (r_d / (AMBUSH_BUSH_R * 0.92)) * 0.34
			var h: float = rng.randf_range(0.84, 1.24) * center_boost
			var w0: float = rng.randf_range(0.085, 0.125)
			var w1: float = w0 * 0.58
			var lean: float = rng.randf_range(0.22, 0.42)

			var p0l: Vector3 = base - b_side * w0
			var p0r: Vector3 = base + b_side * w0
			var p1l: Vector3 = base + b_dir * (lean * 0.45) + Vector3(0.0, h * 0.56, 0.0) - b_side * w1
			var p1r: Vector3 = base + b_dir * (lean * 0.45) + Vector3(0.0, h * 0.56, 0.0) + b_side * w1
			var p_tip: Vector3 = base + b_dir * lean + Vector3(0.0, h, 0.0)
			var n_up: Vector3 = (Vector3.UP * 0.84 + b_dir * 0.16).normalized()
			var col_var: float = rng.randf() # packed into UV.x for blade tint variety

			st.set_normal(n_up); st.set_uv(Vector2(col_var, 0.0)); st.add_vertex(p0l)
			st.set_normal(n_up); st.set_uv(Vector2(col_var, 0.0)); st.add_vertex(p0r)
			st.set_normal(n_up); st.set_uv(Vector2(col_var, 0.55)); st.add_vertex(p1r)
			st.set_normal(n_up); st.set_uv(Vector2(col_var, 0.0)); st.add_vertex(p0l)
			st.set_normal(n_up); st.set_uv(Vector2(col_var, 0.55)); st.add_vertex(p1r)
			st.set_normal(n_up); st.set_uv(Vector2(col_var, 0.55)); st.add_vertex(p1l)

			st.set_normal(n_up); st.set_uv(Vector2(col_var, 0.55)); st.add_vertex(p1l)
			st.set_normal(n_up); st.set_uv(Vector2(col_var, 0.55)); st.add_vertex(p1r)
			st.set_normal(n_up); st.set_uv(Vector2(col_var, 1.0)); st.add_vertex(p_tip)
		_reed_patch_mesh = st.commit()

	if _reed_patch_mat == null:
		var sh := Shader.new()
		sh.code = """
shader_type spatial;
render_mode cull_disabled, diffuse_toon, specular_disabled;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float sway = pow(UV.y, 1.65) * 0.16;
	float wave = sin(TIME * 2.4 + wp.x * 0.75 + wp.z * 0.65);
	VERTEX.x += wave * sway;
	VERTEX.z += cos(TIME * 2.0 + wp.z * 0.80) * sway * 0.65;
}

void fragment() {
	// Lush deep forest-emerald roots -> warm sunlit lime-gold reed tips (100% Zelda/Ghibli natural stealth grass!)
	vec3 root_c = vec3(0.14, 0.34, 0.16);
	vec3 mid_c  = mix(vec3(0.28, 0.56, 0.22), vec3(0.42, 0.60, 0.22), UV.x);
	vec3 tip_c  = mix(vec3(0.56, 0.76, 0.28), vec3(0.84, 0.78, 0.36), UV.x);
	vec3 col = UV.y < 0.5
		? mix(root_c, mid_c, UV.y * 2.0)
		: mix(mid_c, tip_c, (UV.y - 0.5) * 2.0);
	ALBEDO = col;
	ROUGHNESS = 0.88;
}
"""
		_reed_patch_mat = ShaderMaterial.new()
		_reed_patch_mat.shader = sh


static func _build_tall_reed_ambush_patch(parent: Node3D, pos: Vector3, seed_i: int) -> Node3D:
	## Natural Swaying Tall Meadow Reed Ambush Patch (ZERO neon circle, ZERO floating firefly spheres!)
	_ensure_tall_reed_assets()
	var holder := Node3D.new()
	holder.name = "AmbushBush_%d" % seed_i
	holder.position = pos
	parent.add_child(holder)

	# Soft natural mossy ground shadow patch under the reeds (subtle dark forest moss -> reads organically!)
	var sh_disc := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(AMBUSH_BUSH_R * 2.05, AMBUSH_BUSH_R * 2.05)
	sh_disc.mesh = pm
	sh_disc.position.y = 0.025
	sh_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sh_m := Shader.new()
	sh_m.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;
void fragment() {
	float r = length(UV * 2.0 - 1.0);
	if (r > 1.0) discard;
	float al = (1.0 - smoothstep(0.45, 0.98, r)) * 0.32;
	ALBEDO = vec3(0.11, 0.24, 0.12);
	ALPHA = al;
}
"""
	var sm_d := ShaderMaterial.new()
	sm_d.shader = sh_m
	sh_disc.material_override = sm_d
	holder.add_child(sh_disc)

	var mi := MeshInstance3D.new()
	mi.mesh = _reed_patch_mesh
	mi.rotation.y = float(seed_i) * 1.42
	mi.material_override = _reed_patch_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(mi)
	return holder


static func _build_meadow_grass_and_wildflowers(parent: Node3D, use_rich: bool) -> void:
	## Lush GPU-Instanced 3D Swaying Grass Blade Clumps + Sculpted 5-Petal White/Gold Wildflowers (ZERO round spheres!)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261212
	var g_xforms: Array[Transform3D] = []
	var g_cols: Array[Color] = []
	var f_xforms: Array[Transform3D] = []
	var f_cols: Array[Color] = []

	var grass_target: int = 480 if use_rich else 160
	var flower_target: int = 220 if use_rich else 75
	var fl_palette: Array[Color] = [
		Color(1.00, 0.98, 0.90), # White meadow daisy
		Color(1.00, 0.88, 0.28), # Warm buttercup gold
		Color(0.98, 0.94, 0.68), # Soft cream blossom
		Color(0.84, 0.94, 1.00), # Tiny sky forget-me-not
	]

	for _i in range(grass_target * 2):
		if g_xforms.size() >= grass_target:
			break
		var wx: float = rng.randf_range(-25.0, 25.0)
		var wz: float = rng.randf_range(-14.5, 14.5)
		var w := Vector2(wx, wz)
		if w.length() < 6.8:
			continue
		if Vector2(wx / 25.4, wz / 14.8).length() > 1.02:
			continue
		if absf(wx - _stream_center_x(wz)) < 2.1:
			continue
		# Avoid dense center of dirt paths so footpaths read cleanly
		var arc_top: float = -10.2 + pow(wx / 22.0, 2.0) * 5.6
		var arc_bot: float =  10.2 - pow(wx / 22.0, 2.0) * 5.6
		if absf(wz) < 1.8 or absf(wz - arc_top) < 1.1 or absf(wz - arc_bot) < 1.1:
			continue
		var gy: float = _sample_terrain_mesh_y(wx, wz)
		var sc: float = rng.randf_range(0.75, 1.25)
		var xf := Transform3D(Basis.IDENTITY.rotated(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc * rng.randf_range(0.82, 1.15), sc)), Vector3(wx, gy - 0.02, wz))
		g_xforms.append(xf)
		var is_east: bool = wx > 4.0
		g_cols.append(Color(0.68, 0.72, 0.28) if is_east else Color(0.42, 0.74, 0.30))

	for _j in range(flower_target * 2):
		if f_xforms.size() >= flower_target:
			break
		var fx: float = rng.randf_range(-24.0, 24.0)
		var fz: float = rng.randf_range(-14.0, 14.0)
		var fw := Vector2(fx, fz)
		if fw.length() < 6.9 or Vector2(fx / 24.8, fz / 14.4).length() > 1.0:
			continue
		if absf(fx - _stream_center_x(fz)) < 2.2:
			continue
		var fy: float = _sample_terrain_mesh_y(fx, fz)
		var fsc: float = rng.randf_range(0.72, 1.12)
		var fxf := Transform3D(Basis.IDENTITY.rotated(Vector3.UP, rng.randf() * TAU).scaled(Vector3(fsc, fsc, fsc)), Vector3(fx, fy - 0.01, fz))
		f_xforms.append(fxf)
		f_cols.append(fl_palette[f_xforms.size() % fl_palette.size()])

	Foliage._create_mm_node(parent, "MeadowGrassTuftsMM", Foliage._get_grass_tuft_mesh(), Foliage._get_3d_grass_mat(), g_xforms, g_cols)
	Foliage._create_mm_node(parent, "MeadowWildflowersMM", Foliage._get_wildflower_mesh(), Foliage._get_3d_flower_mat(), f_xforms, f_cols)


static func build_gvg_arena(world_root: Node3D, rich_3d_props: bool = true) -> Dictionary:
	var root := Node3D.new()
	root.name = "GvgGrandArenaRoot"
	root.visible = false
	world_root.add_child(root)
	var use_rich_models: bool = rich_3d_props and (not OS.has_feature("web"))

	# 1. TRUE 3D Sculpted Sunlit Meadow-Valley Terrain (Sunken Stream + Raised Plaza + Terraced Grassy Cliffs!)
	var turf_floor: MeshInstance3D = _build_sculpted_meadow_terrain(use_rich_models)
	root.add_child(turf_floor)

	# Dynamic / Animated Foliage, Water, Tall Reeds & Wildflowers Container (never merged into static chunks!)
	var live_fx_grp := Node3D.new()
	live_fx_grp.name = "LiveMeadowWaterAndFoliage"
	root.add_child(live_fx_grp)

	# Static Batchable Ruins, Bridges, Shrine Steps & Boulders Container
	var static_grp := Node3D.new()
	static_grp.name = "ValleyShrineAndBridges3D"
	root.add_child(static_grp)

	# 2. Animated Sparkling Crystal Mountain Stream + Floating 3D Lily Pads & River Stones!
	_build_crystal_stream_water(live_fx_grp)
	_build_stream_lilypads_and_rocks(static_grp, use_rich_models)

	# 3. Raised Circular 6.0m Ancient Stone Shrine Plaza (3 Step Tiers + 4 Broken Temple Columns!)
	_build_raised_shrine_plaza(static_grp)

	# 4. Two Sculpted Curved 3D Stone Arch Bridges crossing North & South Flanks!
	_build_curved_arch_bridge(static_grp, Vector3(_stream_center_x(BRIDGE_NORTH_Z), 0.0, BRIDGE_NORTH_Z), 5.8, 2.95)
	_build_curved_arch_bridge(static_grp, Vector3(_stream_center_x(BRIDGE_SOUTH_Z), 0.0, BRIDGE_SOUTH_Z), 5.8, 2.95)

	# 5. Four Natural Swaying Tall Meadow Reed Ambush Patches (RoV/LoL Stealth Tall Grass — ZERO neon UI circles!)
	var bush_nodes: Array[Node3D] = []
	for bi in range(AMBUSH_BUSHES_WORLD.size()):
		var bp: Vector2 = AMBUSH_BUSHES_WORLD[bi]
		var by: float = _sample_terrain_mesh_y(bp.x, bp.y)
		bush_nodes.append(_build_tall_reed_ambush_patch(live_fx_grp, Vector3(bp.x, by, bp.y), bi))

	# 6. Ten Natural 180°-Symmetric Tactical Covers (Ivy Ruined Masonry Walls, Grass-Capped Outcrops, Mossy Logs!)
	for c in TACTICAL_COVERS_WORLD:
		var wx: float = float(c[0])
		var wz: float = float(c[1])
		var ry: float = float(c[2])
		var k: String = str(c[3])
		var sc: float = float(c[4])
		var cy: float = maxf(-0.08, _sample_terrain_mesh_y(wx, wz))
		if k == "ruin_wall":
			_build_ruined_masonry_wall(static_grp, live_fx_grp, Vector3(wx, cy, wz), ry, sc)
		elif k == "grass_outcrop":
			_build_grass_capped_outcrop(static_grp, live_fx_grp, Vector3(wx, cy, wz), ry, sc, wx > 3.0)
		else:
			_place_prop(static_grp, "res://assets/models/castle/tree-log.glb", Vector3(wx, cy, wz), ry, Vector3(sc * 2.35, sc * 1.60, sc * 1.60), Color(0.58, 0.54, 0.42), 0.022, true)
			_place_prop(static_grp, "res://assets/models/nature_emerald/Rock_2_B_Color1.gltf", Vector3(wx + 0.9, cy, wz + 0.4), ry, Vector3(1.85, 1.32, 1.85), Color(0.54, 0.58, 0.50), 0.020)

	# 7. Lush 360° Ghibli Forest Canopy perched organically atop the Terraced Grassy Cliffs (Full Backdrop + Open South Foreground!)
	var n_rim: int = 56 if use_rich_models else 30
	for i in range(n_rim):
		var a: float = (float(i) / float(n_rim)) * TAU
		var rx: float = cos(a) * 27.4
		var rz: float = sin(a) * 16.2
		# Keep the crystal stream canyon inlet & outlet open!
		if absf(rx - _stream_center_x(rz)) < 3.4:
			continue
		var is_backdrop: bool = (rx * 0.50 + rz * 0.86) < 7.8
		var is_red_side: bool = rx > 3.5
		var ry_cliff: float = _sample_terrain_mesh_y(rx, rz)

		# Weathered mossy cliff boulders along the terraced bank edges
		var rock_p: String = "res://assets/models/nature_emerald/Rock_%d_%s_Color1.gltf" % [(i % 3) + 1, "A" if (i % 2 == 0) else "B"]
		_place_prop(static_grp, rock_p, Vector3(rx * 0.96, maxf(-0.4, ry_cliff - 0.16), rz * 0.96), float(i) * 37.0, Vector3(2.25, 1.32 if not is_backdrop else 1.95, 2.25), Color(0.52, 0.56, 0.48), 0.020)

		if is_backdrop:
			var pal_oak: String = "oak_autumn" if (is_red_side and i % 2 == 0) else ("oak_emerald" if i % 2 == 0 else "oak_sage")
			var pal_pine: String = "pine_autumn" if (is_red_side and i % 3 == 0) else "pine_emerald"
			var tr_nd: Node3D = Foliage.build_ghibli_pine(pal_pine, i % 3) if (i % 3 == 0) else Foliage.build_ghibli_oak(pal_oak, i % 3)
			var tsc: float = 0.96 + float(i % 3) * 0.16
			tr_nd.position = Vector3(rx * 1.03, ry_cliff - 0.14, rz * 1.04)
			tr_nd.rotation.y = float(i) * 1.37
			tr_nd.scale = Vector3(tsc, tsc, tsc)
			live_fx_grp.add_child(tr_nd)
			if use_rich_models:
				var rx2: float = rx * (1.20 + float(i % 2) * 0.12)
				var rz2: float = rz * (1.22 + float(i % 2) * 0.12)
				var ry2: float = _sample_terrain_mesh_y(rx2, rz2)
				var tr2: Node3D = Foliage.build_ghibli_oak(pal_oak, (i + 1) % 3) if (i % 2 == 0) else Foliage.build_ghibli_pine(pal_pine, (i + 1) % 3)
				var tsc2: float = 1.15 + float(i % 2) * 0.22
				tr2.position = Vector3(rx2, ry2 - 0.16, rz2)
				tr2.rotation.y = float(i) * 2.11
				tr2.scale = Vector3(tsc2, tsc2, tsc2)
				live_fx_grp.add_child(tr2)
		else:
			# Foreground cliff drop-off: lush sunlit bushes + lower valley treetops framing bottom edge WITHOUT ever blocking gameplay!
			var bsh: Node3D = Foliage.build_ghibli_bush(i % 3)
			bsh.position = Vector3(rx * 0.98, ry_cliff - 0.05, rz * 0.99)
			bsh.rotation.y = float(i) * 1.1
			var bsc: float = 0.72 + float(i % 2) * 0.14
			bsh.scale = Vector3(bsc, bsc * 0.78, bsc)
			live_fx_grp.add_child(bsh)
			if use_rich_models and i % 2 == 0:
				var pal_f: String = "oak_autumn" if (is_red_side and i % 4 == 0) else "pine_emerald"
				var low_t: Node3D = Foliage.build_ghibli_oak(pal_f, i % 3) if (is_red_side and i % 4 == 0) else Foliage.build_ghibli_pine(pal_f, i % 2)
				low_t.position = Vector3(rx * 1.18, ry_cliff - 1.45, rz * 1.22)
				low_t.scale = Vector3(0.82, 0.72, 0.82)
				live_fx_grp.add_child(low_t)

	# 7B. Frame the North Mountain Stream Canyon Inlet with terraced pines & mossy cliff boulders!
	for cs_p in [
		[Vector2(-4.2, -19.2), "pine_emerald", 1.15],
		[Vector2(-6.8, -21.5), "oak_emerald",  1.22],
		[Vector2( 6.6, -18.8), "pine_emerald", 1.18],
		[Vector2( 9.4, -20.6), "oak_autumn",   1.20],
		[Vector2(12.2, -18.4), "pine_autumn",  1.10],
		[Vector2( 4.2, -23.0), "pine_emerald", 1.25],
	]:
		var cp2: Vector2 = cs_p[0] as Vector2
		var cpy: float = _sample_terrain_mesh_y(cp2.x, cp2.y)
		var pal_c: String = str(cs_p[1])
		var sc_c: float = float(cs_p[2])
		var ct_nd: Node3D = Foliage.build_ghibli_pine(pal_c, 1) if pal_c.begins_with("pine") else Foliage.build_ghibli_oak(pal_c, 2)
		ct_nd.position = Vector3(cp2.x, cpy - 0.14, cp2.y)
		ct_nd.scale = Vector3(sc_c, sc_c, sc_c)
		live_fx_grp.add_child(ct_nd)
		_place_prop(static_grp, "res://assets/models/nature_emerald/Rock_1_A_Color1.gltf", Vector3(cp2.x * 0.90, maxf(-0.3, cpy - 0.22), cp2.y * 0.92), cp2.x * 23.0, Vector3(2.0, 1.4, 2.0), Color(0.50, 0.54, 0.46), 0.020)

	# 8. Standing Weathered Stone Sanctuary Team Banners on West (Blue) & East (Red) Clearings
	var pole_mat := _make_stone_mat(Color(0.72, 0.62, 0.36), 0.018)
	for bf in [
		[Vector3(-24.4, 0.0, -3.4), Color(0.28, 0.66, 1.0), 45.0],
		[Vector3(-24.4, 0.0,  3.4), Color(0.28, 0.66, 1.0), 45.0],
		[Vector3( 24.4, 0.0, -3.4), Color(0.96, 0.32, 0.28), 225.0],
		[Vector3( 24.4, 0.0,  3.4), Color(0.96, 0.32, 0.28), 225.0],
	]:
		var bp_f: Vector3 = bf[0] as Vector3
		var by_f: float = _sample_terrain_mesh_y(bp_f.x, bp_f.z)
		var fp_m := MeshInstance3D.new()
		var fp_c := CylinderMesh.new()
		fp_c.top_radius = 0.08; fp_c.bottom_radius = 0.12; fp_c.height = 3.4; fp_c.radial_segments = 10
		fp_m.mesh = fp_c
		fp_m.position = Vector3(bp_f.x, by_f + 1.7, bp_f.z)
		fp_m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fp_m.material_override = pole_mat
		static_grp.add_child(fp_m)
		_place_prop(static_grp, "res://assets/models/castle/flag-wide.glb", Vector3(bp_f.x, by_f + 2.65, bp_f.z), float(bf[2]), Vector3(1.75, 1.75, 1.75), bf[1] as Color, 0.018)

	# 9. Lush GPU-Instanced 3D Swaying Meadow Grass Blades + Sculpted 5-Petal White/Gold Wildflowers!
	_build_meadow_grass_and_wildflowers(live_fx_grp, use_rich_models)

	# 10. Batch static ruins, bridges, steps & boulders into spatial chunks while keeping sculpted terrain, water, reeds & grass live!
	var batch_st: Dictionary = MeshBatcher.batch_hub_into_chunks(root, [turf_floor, live_fx_grp])
	return {
		"root": root,
		"obstacles": get_static_obstacles(true),
		"chunk_nodes": batch_st.get("chunk_nodes", []),
		"bush_nodes": bush_nodes,
	}
