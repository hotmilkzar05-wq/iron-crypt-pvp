class_name GothicHubLandmarks
extends RefCounted
## IRON CRYPT — Expanded Test Sanctuary Island Landmarks (104x104, r=46m):
## 1) Walkable Stone City Wall & Watchtower Bastions (North, y=+2.4m, 2 wide stone stairs, open Vehicle Gate Arch underneath!)
## 2) Crystal Lagoon (South, y=-1.65m Anime Water + rocky shores + water lilies) & High Arched Stone Bridge (peak y=+2.25m!)
## 3) Abyssal Rune Chasm (East, y=-8.5m layered cliffs + swirling indigo mist) & Grand Chasm Bridge + Raised Eastern Plateau (y=+1.4m!)
## 4) 2-Lane Asphalt Vehicle Boulevard Street Lanterns & Lakeside Garden Overlook
## Plus exact deterministic `sample_surface_y()` and `resolve_landmark_collision()` for 100% glitch-free elevation physics!

const RigLoader := preload("res://scripts/systems/gothic_rig_loader.gd")
const ShaderBank := preload("res://scripts/systems/gothic_shader_bank.gd")
const Foliage := preload("res://scripts/systems/gothic_foliage_builder.gd")
const Overlay := preload("res://scripts/view_3d/gothic_combat_overlay.gd")

# --- Exact Shared Geometry Constants (3D World X, Z) ---
const WALL_Z := -24.5
const WALL_DECK_Y := 2.40
const WALL_X_MIN := -21.0
const WALL_X_MAX := 21.0
const GATE_HALF_W := 3.15
const STAIR_W_X := -11.5
const STAIR_E_X := 11.5
const STAIR_HALF_W := 1.45
const STAIR_Z_BOT := -18.2
const STAIR_Z_TOP := -23.0

const LAGOON_CENTER := Vector2(-4.0, 27.0)
const LAGOON_RAD := Vector2(15.6, 5.8)
const WATER_Y := -1.65
const WATER_BR_X := -4.0
const WATER_BR_HALF_W := 2.20
const WATER_BR_Z0 := 19.5
const WATER_BR_Z1 := 34.5
const WATER_BR_PEAK_Y := 2.25

const CHASM_BR_Z := 4.0
const CHASM_BR_HALF_W := 2.20
const CHASM_BR_X0 := 20.2
const CHASM_BR_X1 := 35.6
const EAST_PLATEAU_Y := 1.40


static func lagoon_sdf(xz: Vector2) -> float:
	var q := Vector2((xz.x - LAGOON_CENTER.x) / LAGOON_RAD.x, (xz.y - LAGOON_CENTER.y) / LAGOON_RAD.y)
	var wob: float = sin(xz.x * 0.24 + 0.5) * 0.09 + cos(xz.y * 0.36 - xz.x * 0.14) * 0.06
	return q.length() + wob - 1.0


static func chasm_center_x(z: float) -> float:
	return 28.0 + sin(z * 0.13) * 1.35 + cos(z * 0.31) * 0.45


static func chasm_half_w(z: float) -> float:
	return 5.15 + sin(z * 0.22 + 1.1) * 0.55


static func chasm_sdf(xz: Vector2) -> float:
	var dx: float = absf(xz.x - chasm_center_x(xz.y)) - chasm_half_w(xz.y)
	var dz: float = absf(xz.y - 3.0) - 20.5
	return maxf(dx, dz)


static func is_in_water_or_chasm_or_road(wpos: Vector3, pad: float = 0.0) -> bool:
	## Used by tree/bush/meadow spawners so zero flora spawns inside water, chasm, bridges, wall, or asphalt road!
	var xz := Vector2(wpos.x, wpos.z)
	if lagoon_sdf(xz) < 0.22 + pad * 0.08:
		return true
	if chasm_sdf(xz) < 2.2 + pad:
		return true
	# North City Wall & Stairs footprint
	if xz.x >= WALL_X_MIN - 2.6 - pad and xz.x <= WALL_X_MAX + 2.6 + pad and xz.y >= WALL_Z - 3.6 - pad and xz.y <= STAIR_Z_BOT + 1.6 + pad:
		return true
	# High Arch Water Bridge + South Horde Hunting Glade (keep wide open with zero random trees blocking South-East sightline!)
	if absf(xz.x - WATER_BR_X) <= WATER_BR_HALF_W + 1.8 + pad and xz.y >= WATER_BR_Z0 - 2.0 and xz.y <= WATER_BR_Z1 + 3.0:
		return true
	if xz.x >= -13.5 - pad and xz.x <= 9.5 + pad and xz.y >= 33.5 - pad and xz.y <= 45.0 + pad:
		return true
	# Grand Chasm Bridge + East Plateau edge
	if absf(xz.y - CHASM_BR_Z) <= CHASM_BR_HALF_W + 2.0 + pad and xz.x >= CHASM_BR_X0 - 2.0 and xz.x <= CHASM_BR_X1 + 2.5:
		return true
	# 2-Lane Asphalt Vehicle Boulevard clearance (half-width 3.2m + pad)
	var rw: float = 3.6 + pad
	if _seg_dist(xz, Vector2(-24.5, -30.5), Vector2(-24.5, 17.5)) < rw: return true
	if _seg_dist(xz, Vector2(-24.5, -30.5), Vector2( 18.0, -30.5)) < rw: return true
	if _seg_dist(xz, Vector2(  0.0, -16.8), Vector2(  0.0, -34.0)) < rw: return true
	if _seg_dist(xz, Vector2(-24.5,  17.5), Vector2( 19.2,  17.5)) < rw: return true
	if _seg_dist(xz, Vector2( -4.0,  17.5), Vector2( -4.0,  39.2)) < rw: return true
	if _seg_dist(xz, Vector2( 19.2,  17.5), Vector2( 19.2,   4.0)) < rw: return true
	if _seg_dist(xz, Vector2( 19.2,   4.0), Vector2( 23.0,   4.0)) < rw: return true
	return false


static func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ba: Vector2 = b - a
	var h: float = clampf((p - a).dot(ba) / maxf(0.0001, ba.dot(ba)), 0.0, 1.0)
	return (p - a - ba * h).length()


static func sample_surface_y_world(xz: Vector2, cur_y: float = 0.0) -> float:
	## Exact deterministic 3D walkable surface elevation at world (x, z), respecting 2-level Gatehouse Arch & East Cliff Plateau!
	# 1. City Wall Stair Ramps (West & East)
	if xz.y >= STAIR_Z_TOP - 0.35 and xz.y <= STAIR_Z_BOT + 0.35:
		if absf(xz.x - STAIR_W_X) <= STAIR_HALF_W + 0.25 or absf(xz.x - STAIR_E_X) <= STAIR_HALF_W + 0.25:
			var t_st: float = clampf((STAIR_Z_BOT - xz.y) / (STAIR_Z_BOT - STAIR_Z_TOP), 0.0, 1.0)
			return t_st * WALL_DECK_Y

	# 2. City Wall Top Walkway & Bastions (2-layer over Gatehouse Arch!)
	var in_wall_band: bool = (xz.x >= WALL_X_MIN - 0.6 and xz.x <= WALL_X_MAX + 0.6 and xz.y >= WALL_Z - 2.3 and xz.y <= WALL_Z + 2.3)
	if in_wall_band:
		if absf(xz.x) < GATE_HALF_W + 0.2:
			return WALL_DECK_Y if cur_y >= 1.15 else 0.0
		if cur_y >= 0.85:
			return WALL_DECK_Y

	# 3. High Arched Stone Water Bridge (South Lagoon)
	if absf(xz.x - WATER_BR_X) <= WATER_BR_HALF_W + 0.25 and xz.y >= WATER_BR_Z0 and xz.y <= WATER_BR_Z1:
		var u_w: float = clampf((xz.y - WATER_BR_Z0) / (WATER_BR_Z1 - WATER_BR_Z0), 0.0, 1.0)
		return sin(u_w * PI) * WATER_BR_PEAK_Y

	# 4. Grand Chasm Bridge (East Abyss)
	if absf(xz.y - CHASM_BR_Z) <= CHASM_BR_HALF_W + 0.25 and xz.x >= CHASM_BR_X0 and xz.x <= CHASM_BR_X1:
		var u_c: float = clampf((xz.x - CHASM_BR_X0) / (CHASM_BR_X1 - CHASM_BR_X0), 0.0, 1.0)
		return u_c * EAST_PLATEAU_Y + sin(u_c * PI) * 0.45

	# 5. Raised Eastern Cliff Citadel Plateau (Matches exact 3D plateau mesh x=34.4..46.0, z=-15.0..+21.0!)
	if xz.x >= 34.4 and xz.x <= 46.2 and xz.y >= -15.0 and xz.y <= 21.0:
		return EAST_PLATEAU_Y

	return 0.0


static func sample_surface_y_sim(sim_pos: Vector2, cur_y: float = 0.0) -> float:
	var w3: Vector3 = Overlay.sim_to_3d(sim_pos, 0.0)
	return sample_surface_y_world(Vector2(w3.x, w3.z), cur_y)


static func resolve_landmark_collision_sim(sim_pos: Vector2, radius: float, cur_y: float) -> Dictionary:
	## Watertight Spatially-Isolated Elevation-Aware Guardrails (ZERO Cross-Zone Teleports!):
	## - Zone A (z <= -16.4): North City Wall, 2 Stone Stair Ramps & Open 2-Level Vehicle Gate Arch
	## - Zone B (z >= +16.0): South Crystal Lagoon Water Basin & High Arched Stone Bridge
	## - Zone C (x >= +18.0): East Abyssal Chasm, Grand Chasm Bridge & Raised Eastern Cliff Plateau
	var w3: Vector3 = Overlay.sim_to_3d(sim_pos, 0.0)
	var xz := Vector2(w3.x, w3.z)
	var hit: bool = false

	# --- ZONE A: Walkable North City Wall & 2 Stone Stair Ramps (STRICTLY inside North Wall region!) ---
	var in_wall_region: bool = (xz.y <= STAIR_Z_BOT + 1.8) and (xz.x >= WALL_X_MIN - 2.8) and (xz.x <= WALL_X_MAX + 2.8)
	if in_wall_region:
		var handled_stair: bool = false
		# Check both Stone Stair Ramps (z between WALL_Z+1.25 and STAIR_Z_BOT)
		if xz.y > WALL_Z + 1.25 and xz.y < STAIR_Z_BOT - 0.05:
			for sx_s in [STAIR_W_X, STAIR_E_X]:
				if absf(xz.x - sx_s) < STAIR_HALF_W + 0.40 + radius:
					var st_h: float = clampf((STAIR_Z_BOT - xz.y) / (STAIR_Z_BOT - STAIR_Z_TOP), 0.0, 1.0) * WALL_DECK_Y
					var on_stair_deck: bool = (absf(xz.x - sx_s) <= STAIR_HALF_W + 0.15) and (cur_y >= st_h - 0.75 or xz.y >= STAIR_Z_BOT - 1.10)
					if on_stair_deck:
						var x_min_s: float = sx_s - STAIR_HALF_W + radius * 0.55
						var x_max_s: float = sx_s + STAIR_HALF_W - radius * 0.55
						if xz.x < x_min_s: xz.x = x_min_s; hit = true
						elif xz.x > x_max_s: xz.x = x_max_s; hit = true
						handled_stair = true
					else:
						# Ground unit pushing against solid brick side flank of stair -> push cleanly outside!
						var sgn_st: float = -1.0 if xz.x < sx_s else 1.0
						xz.x = sx_s + sgn_st * (STAIR_HALF_W + 0.40 + radius)
						hit = true
						handled_stair = true
					break

		if not handled_stair:
			if cur_y >= 1.15 and xz.y <= WALL_Z + 2.5:
				# Unit is ON TOP of the +2.4m City Wall Walkway / Bastions!
				var in_bastion: bool = (xz.x <= WALL_X_MIN + 4.4) or (xz.x >= WALL_X_MAX - 4.4)
				var z_north_lim: float = (WALL_Z - 2.0 + radius) if in_bastion else (WALL_Z - 1.35 + radius)
				var z_south_lim: float = (WALL_Z + 2.0 - radius) if in_bastion else (WALL_Z + 1.35 - radius)
				var at_stair_top: bool = (absf(xz.x - STAIR_W_X) <= STAIR_HALF_W - radius * 0.45) or (absf(xz.x - STAIR_E_X) <= STAIR_HALF_W - radius * 0.45)
				if xz.x < WALL_X_MIN + radius:
					xz.x = WALL_X_MIN + radius; hit = true
				elif xz.x > WALL_X_MAX - radius:
					xz.x = WALL_X_MAX - radius; hit = true
				if xz.y < z_north_lim:
					xz.y = z_north_lim; hit = true
				elif xz.y > z_south_lim and not at_stair_top:
					xz.y = z_south_lim; hit = true
			elif cur_y < 1.15:
				# Ground level: solid wall masonry blocks EXCEPT Open Vehicle Gate Arch (|x| < 3.15) & Stair entrances!
				var z_min_w: float = WALL_Z - 1.85 - radius
				var z_max_w: float = WALL_Z + 1.85 + radius
				var on_st_entry: bool = (xz.y > WALL_Z) and ((absf(xz.x - STAIR_W_X) <= STAIR_HALF_W - radius * 0.35) or (absf(xz.x - STAIR_E_X) <= STAIR_HALF_W - radius * 0.35))
				if xz.y > z_min_w and xz.y < z_max_w and xz.x > WALL_X_MIN - 0.8 - radius and xz.x < WALL_X_MAX + 0.8 + radius:
					if not on_st_entry and absf(xz.x) >= GATE_HALF_W - radius:
						var d_n: float = absf(xz.y - z_min_w)
						var d_s: float = absf(z_max_w - xz.y)
						var d_g: float = absf(absf(xz.x) - (GATE_HALF_W - radius))
						if d_g < d_n and d_g < d_s and absf(xz.x) < GATE_HALF_W + 1.8:
							xz.x = signf(xz.x) * (GATE_HALF_W - radius)
						elif d_n < d_s:
							xz.y = z_min_w
						else:
							xz.y = z_max_w
						hit = true

	# --- ZONE B: South Crystal Lagoon Water Basin & High Arched Stone Bridge ---
	if xz.y >= 16.0:
		var on_wb_deck: bool = false
		if xz.y >= WATER_BR_Z0 + 0.25 and xz.y <= WATER_BR_Z1 - 0.25:
			var wb_u: float = clampf((xz.y - WATER_BR_Z0) / (WATER_BR_Z1 - WATER_BR_Z0), 0.0, 1.0)
			var wb_h: float = sin(wb_u * PI) * WATER_BR_PEAK_Y
			var near_end_w: bool = (xz.y <= WATER_BR_Z0 + 1.45) or (xz.y >= WATER_BR_Z1 - 1.45)
			if absf(xz.x - WATER_BR_X) <= WATER_BR_HALF_W + 0.15 and (cur_y >= wb_h - 0.80 or near_end_w):
				on_wb_deck = true
				var bx_min: float = WATER_BR_X - WATER_BR_HALF_W + radius * 0.65
				var bx_max: float = WATER_BR_X + WATER_BR_HALF_W - radius * 0.65
				if xz.x < bx_min: xz.x = bx_min; hit = true
				elif xz.x > bx_max: xz.x = bx_max; hit = true
			elif cur_y > 0.30 and absf(xz.x - WATER_BR_X) <= WATER_BR_HALF_W + radius + 0.65:
				on_wb_deck = true
				xz.x = clampf(xz.x, WATER_BR_X - WATER_BR_HALF_W + radius * 0.65, WATER_BR_X + WATER_BR_HALF_W - radius * 0.65)
				hit = true
			elif absf(xz.x - WATER_BR_X) < WATER_BR_HALF_W + 0.35 + radius:
				# Ground unit hitting side stone wall of the bridge ramp -> push cleanly outside!
				var sgn_wb: float = -1.0 if xz.x < WATER_BR_X else 1.0
				xz.x = WATER_BR_X + sgn_wb * (WATER_BR_HALF_W + 0.35 + radius)
				hit = true

		if not on_wb_deck:
			var d_lag: float = lagoon_sdf(xz)
			if d_lag < 0.06:
				var dir_l := Vector2((xz.x - LAGOON_CENTER.x) / (LAGOON_RAD.x * LAGOON_RAD.x), (xz.y - LAGOON_CENTER.y) / (LAGOON_RAD.y * LAGOON_RAD.y))
				if dir_l.length_squared() < 0.0001:
					dir_l = Vector2(0.0, -1.0)
				xz += dir_l.normalized() * ((0.08 - d_lag) * 5.8)
				hit = true

	# --- ZONE C: East Abyssal Chasm, Grand Chasm Bridge & Raised Eastern Cliff Plateau ---
	if xz.x >= 18.0:
		var on_cb_deck: bool = false
		if xz.x >= CHASM_BR_X0 + 0.25 and xz.x <= CHASM_BR_X1 - 0.25:
			var cb_u: float = clampf((xz.x - CHASM_BR_X0) / (CHASM_BR_X1 - CHASM_BR_X0), 0.0, 1.0)
			var cb_h: float = cb_u * EAST_PLATEAU_Y + sin(cb_u * PI) * 0.45
			var near_end_c: bool = (xz.x <= CHASM_BR_X0 + 1.45) or (xz.x >= CHASM_BR_X1 - 1.45)
			if absf(xz.y - CHASM_BR_Z) <= CHASM_BR_HALF_W + 0.15 and (cur_y >= cb_h - 0.80 or near_end_c):
				on_cb_deck = true
				var bz_min: float = CHASM_BR_Z - CHASM_BR_HALF_W + radius * 0.65
				var bz_max: float = CHASM_BR_Z + CHASM_BR_HALF_W - radius * 0.65
				if xz.y < bz_min: xz.y = bz_min; hit = true
				elif xz.y > bz_max: xz.y = bz_max; hit = true
			elif cur_y > 0.30 and absf(xz.y - CHASM_BR_Z) <= CHASM_BR_HALF_W + radius + 0.65:
				on_cb_deck = true
				xz.y = clampf(xz.y, CHASM_BR_Z - CHASM_BR_HALF_W + radius * 0.65, CHASM_BR_Z + CHASM_BR_HALF_W - radius * 0.65)
				hit = true
			elif absf(xz.y - CHASM_BR_Z) < CHASM_BR_HALF_W + 0.35 + radius:
				var sgn_cb: float = -1.0 if xz.y < CHASM_BR_Z else 1.0
				xz.y = CHASM_BR_Z + sgn_cb * (CHASM_BR_HALF_W + 0.35 + radius)
				hit = true

		# Raised Eastern Cliff Citadel Plateau guardrails (x in [34.4..46.0], z in [-15.0..+21.0], y=+1.4m!)
		if not on_cb_deck:
			if xz.x >= 34.4 and cur_y >= 0.75:
				# On top of the raised East Plateau: keep safely inside cliff edges (exit ONLY via Grand Chasm Bridge!)
				var at_br_mouth: bool = absf(xz.y - CHASM_BR_Z) <= CHASM_BR_HALF_W - radius * 0.55
				if xz.x < 34.8 + radius and not at_br_mouth:
					xz.x = 34.8 + radius; hit = true
				if xz.x > 45.2 - radius:
					xz.x = 45.2 - radius; hit = true
				if xz.y < -14.2 + radius:
					xz.y = -14.2 + radius; hit = true
				elif xz.y > 20.2 - radius:
					xz.y = 20.2 - radius; hit = true
			elif cur_y < 0.75 and xz.x > 34.4 - radius and xz.y > -15.2 - radius and xz.y < 21.2 + radius:
				# Ground unit hitting North/South outer cliff walls of East Plateau -> push cleanly outside!
				var d_pn: float = absf(xz.y - (-15.2 - radius))
				var d_ps: float = absf((21.2 + radius) - xz.y)
				if d_pn < d_ps:
					xz.y = -15.2 - radius
				else:
					xz.y = 21.2 + radius
				hit = true

			var d_chs: float = chasm_sdf(xz)
			if d_chs < 0.40 + radius:
				var cx: float = chasm_center_x(xz.y)
				var hw: float = chasm_half_w(xz.y) + 0.45 + radius
				if absf(xz.y - 3.0) > 19.6:
					xz.y = 3.0 + signf(xz.y - 3.0) * (20.95 + radius)
				else:
					xz.x = cx + (-hw if xz.x < cx else hw)
				hit = true

	var new_y: float = sample_surface_y_world(xz, cur_y)
	return {"pos": Overlay.world_to_sim(Vector3(xz.x, 0.0, xz.y)), "hit": hit, "elev_y": new_y}


static func _make_stone_mat(col: Color, rough: float = 0.88) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = maxf(0.80, rough)
	m.metallic_specular = 0.12
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	m.rim_enabled = true
	m.rim = 0.06
	var tex: Texture2D = ShaderBank._load_image_tex_safe("res://assets/textures/ground_cobble_plaza.jpg")
	if tex != null:
		m.albedo_texture = tex
		m.uv1_triplanar = true
		m.uv1_scale = Vector3(0.32, 0.32, 0.32)
	return m


static func _add_box(parent: Node3D, pos: Vector3, sz: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	parent.add_child(mi)
	return mi


static func _add_extruded_arch_mesh(parent: Node3D, pts: Array[Vector3], half_w: float, top_off: float, bot_off: float, along_z: bool, mat: Material) -> MeshInstance3D:
	## Builds a SINGLE continuous watertight extruded 3D bridge/parapet ArrayMesh along curved points!
	## Guarantees 100% ZERO overlapping coplanar faces and ZERO Z-fighting flicker across all camera angles!
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lat := Vector3(half_w, 0.0, 0.0) if along_z else Vector3(0.0, 0.0, half_w)
	var n: int = pts.size()
	var add_quad := func(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
		var nrm: Vector3 = (b - a).cross(c - a).normalized()
		if nrm.length_squared() < 0.0001:
			nrm = Vector3.UP
		st.set_normal(nrm); st.set_uv(Vector2(0, 0)); st.add_vertex(a)
		st.set_normal(nrm); st.set_uv(Vector2(1, 0)); st.add_vertex(b)
		st.set_normal(nrm); st.set_uv(Vector2(1, 1)); st.add_vertex(c)
		st.set_normal(nrm); st.set_uv(Vector2(0, 0)); st.add_vertex(a)
		st.set_normal(nrm); st.set_uv(Vector2(1, 1)); st.add_vertex(c)
		st.set_normal(nrm); st.set_uv(Vector2(0, 1)); st.add_vertex(d)
	for i in range(n - 1):
		var p0: Vector3 = pts[i]
		var p1: Vector3 = pts[i + 1]
		var tl0 := p0 - lat + Vector3(0.0, top_off, 0.0)
		var tr0 := p0 + lat + Vector3(0.0, top_off, 0.0)
		var tl1 := p1 - lat + Vector3(0.0, top_off, 0.0)
		var tr1 := p1 + lat + Vector3(0.0, top_off, 0.0)
		var bl0 := p0 - lat + Vector3(0.0, bot_off, 0.0)
		var br0 := p0 + lat + Vector3(0.0, bot_off, 0.0)
		var bl1 := p1 - lat + Vector3(0.0, bot_off, 0.0)
		var br1 := p1 + lat + Vector3(0.0, bot_off, 0.0)
		if along_z:
			add_quad.call(tl0, tr0, tr1, tl1) # Top
			add_quad.call(bl1, br1, br0, bl0) # Bottom
			add_quad.call(tl1, bl1, bl0, tl0) # Left (-X)
			add_quad.call(tr0, br0, br1, tr1) # Right (+X)
		else:
			add_quad.call(tl1, tr1, tr0, tl0) # Top
			add_quad.call(bl0, br0, br1, bl1) # Bottom
			add_quad.call(tl0, bl0, bl1, tl1) # North (-Z)
			add_quad.call(tr1, br1, br0, tr0) # South (+Z)
	# End caps
	var p_s: Vector3 = pts[0]
	var p_e: Vector3 = pts[n - 1]
	var stl := p_s - lat + Vector3(0.0, top_off, 0.0); var str_ := p_s + lat + Vector3(0.0, top_off, 0.0)
	var sbl := p_s - lat + Vector3(0.0, bot_off, 0.0); var sbr := p_s + lat + Vector3(0.0, bot_off, 0.0)
	var etl := p_e - lat + Vector3(0.0, top_off, 0.0); var etr := p_e + lat + Vector3(0.0, top_off, 0.0)
	var ebl := p_e - lat + Vector3(0.0, bot_off, 0.0); var ebr := p_e + lat + Vector3(0.0, bot_off, 0.0)
	if along_z:
		add_quad.call(stl, sbl, sbr, str_)
		add_quad.call(etr, ebr, ebl, etl)
	else:
		add_quad.call(str_, sbr, sbl, stl)
		add_quad.call(etl, ebl, ebr, etr)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	parent.add_child(mi)
	return mi


static func build_all_landmarks(hub: Node3D, obstacles: Array[Dictionary]) -> Dictionary:
	var stone_wall_m := _make_stone_mat(Color(0.62, 0.60, 0.56), 0.90)
	var stone_dark_m := _make_stone_mat(Color(0.38, 0.37, 0.38), 0.92)
	var stone_trim_m := _make_stone_mat(Color(0.76, 0.72, 0.64), 0.88)
	var chasm_cliff_m := _make_stone_mat(Color(0.22, 0.20, 0.28), 0.94)
	var lagoon_bank_m := _make_stone_mat(Color(0.46, 0.42, 0.34), 0.94)
	var wood_dark_m := StandardMaterial3D.new()
	wood_dark_m.albedo_color = Color(0.36, 0.24, 0.14); wood_dark_m.roughness = 0.90
	wood_dark_m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON; wood_dark_m.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX

	# =========================================================================
	# 1. WALKABLE NORTH CITY WALL, BASTIONS, GATEHOUSE ARCH & 2 STONE STAIR RAMPS
	# =========================================================================
	var wall_root := Node3D.new()
	wall_root.name = "WalkableCityWall"
	hub.add_child(wall_root)

	# Solid Left & Right Wall Bodies (stop strictly BELOW the 0.28m stone walkway cap -> ZERO top-face Z-fighting!)
	var wall_body_h: float = WALL_DECK_Y - 0.28
	_add_box(wall_root, Vector3(-12.3, wall_body_h * 0.5, WALL_Z), Vector3(17.8, wall_body_h, 3.2), stone_wall_m)
	_add_box(wall_root, Vector3( 12.3, wall_body_h * 0.5, WALL_Z), Vector3(17.8, wall_body_h, 3.2), stone_wall_m)
	# Paved top walkway stone cap across ENTIRE span (including OVER the Gatehouse Arch!)
	_add_box(wall_root, Vector3(0.0, WALL_DECK_Y - 0.14, WALL_Z), Vector3(33.4, 0.28, 3.35), stone_trim_m)

	# Grand City Gatehouse Arch Framing (Twin thick piers + Arch lintel + Banner + Torches!)
	for sgn in [-1.0, 1.0]:
		var gx: float = sgn * (GATE_HALF_W + 0.75)
		_add_box(wall_root, Vector3(gx, 2.25, WALL_Z), Vector3(1.50, 4.50, 3.85), stone_dark_m)
		_add_box(wall_root, Vector3(gx, 4.62, WALL_Z), Vector3(1.80, 0.36, 4.15), stone_trim_m)
		ShaderBank.spawn_living_torch_flame(wall_root, Vector3(gx, 2.75, WALL_Z + 2.05), Color(1.00, 0.68, 0.22), 13.0, true, 2.75, 6.4)
		ShaderBank.spawn_living_torch_flame(wall_root, Vector3(gx, 2.75, WALL_Z - 2.05), Color(1.00, 0.68, 0.22), 13.0, true, 2.75, 6.4)
		var bnr: Node3D = RigLoader.instantiate_prop("res://assets/models/dungeon/banner_patternA_blue.gltf")
		if bnr != null:
			bnr.position = Vector3(gx, 3.45, WALL_Z + 2.02)
			bnr.scale = Vector3(0.86, 0.92, 0.86)
			ShaderBank.apply_wind_to_node_tree(bnr, 0.14, 2.2, true)
			wall_root.add_child(bnr)
	# Upper Gate Arch Bridge Deck & Decorative Overhead Keystones
	_add_box(wall_root, Vector3(0.0, WALL_DECK_Y - 0.32, WALL_Z + 1.52), Vector3(6.6, 0.55, 0.38), stone_dark_m)
	_add_box(wall_root, Vector3(0.0, WALL_DECK_Y - 0.32, WALL_Z - 1.52), Vector3(6.6, 0.55, 0.38), stone_dark_m)

	# Outer (North) & Inner (South) Battlement Crenellations (ใบเสมาหิน!)
	for bi in range(-20, 21, 2):
		var bx: float = float(bi)
		# North parapet (continuous outer battlements)
		_add_box(wall_root, Vector3(bx, WALL_DECK_Y + 0.42, WALL_Z - 1.48), Vector3(1.15, 0.84, 0.36), stone_wall_m)
		_add_box(wall_root, Vector3(bx, WALL_DECK_Y + 0.88, WALL_Z - 1.48), Vector3(1.25, 0.14, 0.44), stone_trim_m)
		# South low safety curb (open strictly at the 2 Stair Ramp tops!)
		if absf(bx - STAIR_W_X) > STAIR_HALF_W + 0.55 and absf(bx - STAIR_E_X) > STAIR_HALF_W + 0.55:
			_add_box(wall_root, Vector3(bx, WALL_DECK_Y + 0.28, WALL_Z + 1.48), Vector3(1.92, 0.56, 0.30), stone_wall_m)

	# West & East Corner Watchtower Bastions (`4.8x4.8m` platforms at y=+2.4m with flags & braziers — ZERO Z-fighting with wall cap!)
	for b_sgn in [-1.0, 1.0]:
		var bsx: float = b_sgn * 19.2
		var bast_body_h: float = WALL_DECK_Y - 0.26
		_add_box(wall_root, Vector3(bsx, bast_body_h * 0.5, WALL_Z), Vector3(5.0, bast_body_h, 5.0), stone_dark_m)
		_add_box(wall_root, Vector3(bsx, WALL_DECK_Y - 0.125, WALL_Z), Vector3(5.25, 0.26, 5.25), stone_trim_m)
		# Corner battlements + warm brazier flame
		for cx_o in [-2.15, 2.15]:
			for cz_o in [-2.15, 2.15]:
				if (b_sgn < 0.0 and cx_o > 0.0 and absf(cz_o) < 1.6) or (b_sgn > 0.0 and cx_o < 0.0 and absf(cz_o) < 1.6):
					continue
				_add_box(wall_root, Vector3(bsx + cx_o, WALL_DECK_Y + 0.525, WALL_Z + cz_o), Vector3(0.85, 1.04, 0.85), stone_wall_m)
		ShaderBank.spawn_living_torch_flame(wall_root, Vector3(bsx, WALL_DECK_Y + 0.90, WALL_Z - 1.95), Color(1.00, 0.64, 0.20), 13.0, true, 0.90, 5.6)
		var flg: Node3D = RigLoader.instantiate_prop("res://assets/models/castle/flag-banner-long.glb")
		if flg != null:
			flg.position = Vector3(bsx + b_sgn * 1.95, WALL_DECK_Y + 0.85, WALL_Z - 1.95)
			flg.scale = Vector3(1.65, 1.85, 1.65)
			ShaderBank.apply_wind_to_node_tree(flg, 0.16, 2.6, true)
			wall_root.add_child(flg)

	# 2 Wide Walkable Stone Stair Ramps (West x=-11.5, East x=+11.5, exact non-overlapping steps -> ZERO side Z-fighting!)
	for sx_st in [STAIR_W_X, STAIR_E_X]:
		var n_steps: int = 12
		var z_span: float = STAIR_Z_BOT - STAIR_Z_TOP
		var step_d: float = z_span / float(n_steps)
		for si in range(n_steps):
			var u0: float = float(si) / float(n_steps)
			var u1: float = float(si + 1) / float(n_steps)
			var sh: float = maxf(0.18, u1 * (WALL_DECK_Y - 0.02))
			var sz_pos: float = lerpf(STAIR_Z_BOT, STAIR_Z_TOP, (u0 + u1) * 0.5)
			_add_box(wall_root, Vector3(sx_st, sh * 0.5, sz_pos), Vector3(STAIR_HALF_W * 2.0 - 0.04, sh, step_d - 0.004), stone_trim_m if (si % 2 == 0) else stone_wall_m)
		# Crisp stone side balustrades flanking each stair ramp (cleanly outside step width!)
		for side_s in [-1.0, 1.0]:
			var rx: float = sx_st + side_s * (STAIR_HALF_W + 0.20)
			_add_box(wall_root, Vector3(rx, WALL_DECK_Y * 0.5 + 0.25, (STAIR_Z_BOT + STAIR_Z_TOP) * 0.5), Vector3(0.32, 0.62, z_span + 0.36), stone_dark_m, Vector3(26.5, 0.0, 0.0))
		ShaderBank.spawn_living_torch_flame(wall_root, Vector3(sx_st + 1.65, 1.25, STAIR_Z_BOT + 0.15), Color(1.00, 0.72, 0.26), 11.5, true, 1.25, 5.4)
	# Extra Wall-Top Torch Stands illuminating the +2.4m Walkable Ramparts at Night!
	for wx_t in [-11.5, -5.8, 5.8, 11.5]:
		ShaderBank.spawn_torch_stand(wall_root, Vector3(wx_t, WALL_DECK_Y, WALL_Z - 1.02), Color(1.00, 0.64, 0.20), 12.0, false)

	# =========================================================================
	# 2. CRYSTAL LAGOON WATER BASIN & HIGH ARCHED STONE BRIDGE (SOUTH)
	# =========================================================================
	var lagoon_root := Node3D.new()
	lagoon_root.name = "CrystalLagoonAndHighBridge"
	hub.add_child(lagoon_root)

	# Sunken Sandy/Pebble Riverbed (`y = -2.45m`) + Animated Anime Water Plane (`y = -1.65m`)
	var bed_mi := MeshInstance3D.new()
	var bed_pm := PlaneMesh.new()
	bed_pm.size = Vector2(40.0, 20.0)
	bed_mi.mesh = bed_pm
	bed_mi.position = Vector3(LAGOON_CENTER.x, -2.45, LAGOON_CENTER.y)
	bed_mi.material_override = lagoon_bank_m
	lagoon_root.add_child(bed_mi)

	var water_mat: ShaderMaterial = ShaderBank.make_anime_water_material()
	var water_mi := MeshInstance3D.new()
	var water_pm := PlaneMesh.new()
	water_pm.size = Vector2(38.0, 18.0)
	water_pm.subdivide_width = 36
	water_pm.subdivide_depth = 20
	water_mi.mesh = water_pm
	water_mi.position = Vector3(LAGOON_CENTER.x, WATER_Y, LAGOON_CENTER.y)
	water_mi.material_override = water_mat
	water_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lagoon_root.add_child(water_mi)

	# Natural 3D Rocky Bank Rim tucking cleanly BELOW y=0.0 (`-0.06 -> -2.5m`) so grass frames sparkling turquoise water cleanly!
	var rng_l := RandomNumberGenerator.new()
	rng_l.seed = 90421
	var lily_m := StandardMaterial3D.new()
	lily_m.albedo_color = Color(0.22, 0.56, 0.24); lily_m.roughness = 0.85; lily_m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	var lotus_m := StandardMaterial3D.new()
	lotus_m.albedo_color = Color(0.98, 0.62, 0.74); lotus_m.roughness = 0.78; lotus_m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	var shore_rock_m := StandardMaterial3D.new()
	shore_rock_m.albedo_color = Color(0.28, 0.27, 0.21); shore_rock_m.roughness = 0.96
	shore_rock_m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON; shore_rock_m.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	var bank_cyl := CylinderMesh.new()
	bank_cyl.top_radius = 1.20; bank_cyl.bottom_radius = 1.75; bank_cyl.height = 2.45; bank_cyl.radial_segments = 8
	for bi in range(64):
		var ba: float = float(bi) / 64.0 * TAU
		var bx: float = LAGOON_CENTER.x + cos(ba) * LAGOON_RAD.x * 1.03
		var bz: float = LAGOON_CENTER.y + sin(ba) * LAGOON_RAD.y * 1.03
		if absf(bx - WATER_BR_X) < WATER_BR_HALF_W + 0.9:
			continue # Leave clean passage under the High Arch Bridge piers!
		var bnk := MeshInstance3D.new()
		bnk.mesh = bank_cyl
		bnk.material_override = shore_rock_m
		bnk.position = Vector3(bx, -1.30, bz)
		bnk.scale = Vector3(rng_l.randf_range(0.95, 1.25), 1.0, rng_l.randf_range(0.95, 1.25))
		bnk.rotation.y = rng_l.randf() * TAU
		lagoon_root.add_child(bnk)
	# Floating Water Lilies & Pink Lotus Blossoms on the Crystal Lagoon!
	var lp_cyl := CylinderMesh.new(); lp_cyl.top_radius = 0.42; lp_cyl.bottom_radius = 0.42; lp_cyl.height = 0.04; lp_cyl.radial_segments = 10
	var fl_sp := SphereMesh.new(); fl_sp.radius = 0.14; fl_sp.height = 0.20; fl_sp.radial_segments = 8; fl_sp.rings = 5
	for li in range(18):
		var la: float = rng_l.randf() * TAU
		var lr: float = rng_l.randf_range(0.35, 0.78)
		var lx: float = LAGOON_CENTER.x + cos(la) * LAGOON_RAD.x * lr
		var lz: float = LAGOON_CENTER.y + sin(la) * LAGOON_RAD.y * lr
		if absf(lx - WATER_BR_X) < WATER_BR_HALF_W + 1.1:
			continue
		var lp := MeshInstance3D.new()
		lp.mesh = lp_cyl; lp.material_override = lily_m
		lp.position = Vector3(lx, WATER_Y + 0.05, lz)
		lp.scale = Vector3(rng_l.randf_range(0.75, 1.35), 1.0, rng_l.randf_range(0.75, 1.35))
		lagoon_root.add_child(lp)
		if li % 3 == 0:
			var lf := MeshInstance3D.new()
			lf.mesh = fl_sp; lf.material_override = lotus_m
			lf.position = Vector3(lx, WATER_Y + 0.14, lz)
			lagoon_root.add_child(lf)

	# HIGH ARCHED STONE BRIDGE (`x = -4.0, z = 19.5..34.5, Peak y = +2.25m`) — SINGLE CONTINUOUS ArrayMesh (ZERO Z-fighting!)
	var w_pts: Array[Vector3] = []
	var n_bseg: int = 18
	for bi in range(n_bseg + 1):
		var ub: float = float(bi) / float(n_bseg)
		w_pts.append(Vector3(WATER_BR_X, sin(ub * PI) * WATER_BR_PEAK_Y, lerpf(WATER_BR_Z0, WATER_BR_Z1, ub)))
	_add_extruded_arch_mesh(lagoon_root, w_pts, WATER_BR_HALF_W, 0.0, -0.46, true, stone_trim_m)
	_add_extruded_arch_mesh(lagoon_root, w_pts, WATER_BR_HALF_W * 0.92, -0.47, -0.92, true, stone_dark_m)
	for side_b in [-1.0, 1.0]:
		var rail_pts: Array[Vector3] = []
		for wp in w_pts:
			rail_pts.append(wp + Vector3(side_b * (WATER_BR_HALF_W - 0.16), 0.0, 0.0))
		_add_extruded_arch_mesh(lagoon_root, rail_pts, 0.16, 0.84, 0.005, true, stone_wall_m)
	# Massive Stone Support Piers plunging down into the Crystal Lagoon (stop strictly below underbelly -> ZERO Z-fighting!)
	for pz_u in [0.16, 0.50, 0.84]:
		var pz: float = lerpf(WATER_BR_Z0, WATER_BR_Z1, pz_u)
		var py: float = sin(pz_u * PI) * WATER_BR_PEAK_Y
		if pz_u != 0.50:
			var pier_top: float = py - 0.88
			var pier_h: float = maxf(0.5, pier_top - (-2.55))
			_add_box(lagoon_root, Vector3(WATER_BR_X, -2.55 + pier_h * 0.5, pz), Vector3(WATER_BR_HALF_W * 1.72, pier_h, 1.10), stone_dark_m)
		for side_b in [-1.0, 1.0]:
			var px: float = WATER_BR_X + side_b * (WATER_BR_HALF_W - 0.16)
			_add_box(lagoon_root, Vector3(px, py + 0.72, pz), Vector3(0.56, 1.44, 0.56), stone_trim_m)
			ShaderBank.spawn_living_torch_flame(lagoon_root, Vector3(px, py + 1.56, pz), Color(1.00, 0.78, 0.32), 8.2, pz_u == 0.50)

	# Lakeside South Garden Overlook (Trees strictly on WEST/NW rim -> 100% OPEN South-East combat sightline for the 12-Mob Swarm!)
	for lt_cfg in [
		["oak_emerald", Vector3(-16.8, 0.0, 35.8), 1.24],
		["oak_autumn",  Vector3(-15.2, 0.0, 41.0), 1.18],
		["pine_emerald",Vector3(-11.8, 0.0, 43.2), 1.18],
		["oak_deep",    Vector3( 11.4, 0.0, 36.4), 1.18],
	]:
		var pal_l: String = str(lt_cfg[0])
		var ltr: Node3D = Foliage.build_ghibli_pine(pal_l, 77) if pal_l.begins_with("pine_") else Foliage.build_ghibli_oak(pal_l, 77)
		ltr.position = lt_cfg[1] as Vector3
		var lsc: float = float(lt_cfg[2])
		ltr.scale = Vector3(lsc, lsc, lsc)
		lagoon_root.add_child(ltr)
		_add_obs_l(obstacles, lt_cfg[1] as Vector3, 0.75 * lsc)

	# =========================================================================
	# 3. ABYSSAL RUNE CHASM (-8.5m), GRAND CHASM BRIDGE & RAISED EASTERN PLATEAU (+1.4m)
	# =========================================================================
	var chasm_root := Node3D.new()
	chasm_root.name = "AbyssalChasmAndBridge"
	hub.add_child(chasm_root)

	# Dark Obsidian Floor way down at y = -8.8m (extra wide so ZERO sky gap ever peeks through!) + 2 Swirling Abyssal Mist Sheets!
	var abyss_floor := MeshInstance3D.new()
	var af_pm := PlaneMesh.new()
	af_pm.size = Vector2(36.0, 62.0)
	abyss_floor.mesh = af_pm
	abyss_floor.position = Vector3(28.0, -8.8, 3.0)
	var abyss_m := StandardMaterial3D.new()
	abyss_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	abyss_m.albedo_color = Color(0.05, 0.05, 0.13)
	abyss_floor.material_override = abyss_m
	chasm_root.add_child(abyss_floor)

	var mist1 := MeshInstance3D.new()
	var m1_pm := PlaneMesh.new(); m1_pm.size = Vector2(26.0, 52.0)
	mist1.mesh = m1_pm; mist1.position = Vector3(28.0, -3.4, 3.0)
	mist1.material_override = ShaderBank.make_chasm_mist_material(Color(0.18, 0.14, 0.44, 0.72), Color(0.36, 0.78, 1.00, 0.80))
	mist1.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	chasm_root.add_child(mist1)

	var mist2 := MeshInstance3D.new()
	var m2_pm := PlaneMesh.new(); m2_pm.size = Vector2(30.0, 56.0)
	mist2.mesh = m2_pm; mist2.position = Vector3(28.0, -5.8, 3.0)
	mist2.material_override = ShaderBank.make_chasm_mist_material(Color(0.12, 0.09, 0.34, 0.92), Color(0.58, 0.34, 0.98, 0.76))
	mist2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	chasm_root.add_child(mist2)

	# Glowing Deep-Chasm Rune Crystal Clusters jutting from the cliff walls down inside the abyss!
	var cry_m := CylinderMesh.new()
	cry_m.top_radius = 0.04; cry_m.bottom_radius = 0.28; cry_m.height = 1.65; cry_m.radial_segments = 5
	var cry_mat := StandardMaterial3D.new()
	cry_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cry_mat.albedo_color = Color(0.46, 0.86, 1.00)
	for cz_c in [-7.0, -1.5, 9.5, 15.0]:
		var cx_c: float = chasm_center_x(cz_c)
		var hw_c: float = chasm_half_w(cz_c)
		for sc_c in [-1.0, 1.0]:
			var c_nd := MeshInstance3D.new()
			c_nd.mesh = cry_m; c_nd.material_override = cry_mat
			c_nd.position = Vector3(cx_c + sc_c * (hw_c - 0.55), -3.6, cz_c)
			c_nd.rotation = Vector3(0.18, float(cz_c), sc_c * 0.55)
			c_nd.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			chasm_root.add_child(c_nd)

	# Tightly Sealed Layered Dark Cliff Walls lining BOTH sides of the -8.5m Chasm (zero gaps!)
	var cliff_b := CylinderMesh.new()
	cliff_b.top_radius = 2.05; cliff_b.bottom_radius = 2.85; cliff_b.height = 9.8; cliff_b.radial_segments = 7
	for ci_z in range(-19, 25, 2):
		var zc: float = float(ci_z)
		var cx: float = chasm_center_x(zc)
		var hw: float = chasm_half_w(zc)
		for side_c in [-1.0, 1.0]:
			var wx: float = cx + side_c * (hw + 0.95)
			var top_y: float = EAST_PLATEAU_Y if side_c > 0.0 else 0.0
			var cmi := MeshInstance3D.new()
			cmi.mesh = cliff_b
			cmi.material_override = chasm_cliff_m
			cmi.position = Vector3(wx, top_y - 4.98, zc)
			cmi.rotation.y = float(ci_z) * 0.7 + side_c
			chasm_root.add_child(cmi)

	# Raised Eastern Cliff Citadel Plateau (`x = 34.4..45.5, z = -16..+22, y = +1.40m`) — Cliff base stops STRICTLY BELOW grass slab (-0.24m) -> ZERO top-plane Z-fighting!
	var plat_grass_m := StandardMaterial3D.new()
	plat_grass_m.albedo_texture = ShaderBank._load_image_tex_safe("res://assets/textures/ground_velvet_grass.jpg")
	plat_grass_m.albedo_color = Color(0.32, 0.54, 0.24)
	plat_grass_m.uv1_triplanar = true; plat_grass_m.uv1_scale = Vector3(0.24, 0.24, 0.24)
	plat_grass_m.roughness = 0.94; plat_grass_m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	var plat_cliff_h: float = EAST_PLATEAU_Y - 0.24
	_add_box(chasm_root, Vector3(40.2, plat_cliff_h * 0.5, 3.0), Vector3(11.6, plat_cliff_h, 36.0), chasm_cliff_m)
	_add_box(chasm_root, Vector3(40.2, EAST_PLATEAU_Y - 0.12, 3.0), Vector3(11.8, 0.24, 36.4), plat_grass_m)
	# Ancient Glowing Cliffside Shrine Plinth on the East Plateau
	var sh_pos := Vector3(40.2, EAST_PLATEAU_Y, 4.0)
	var sh_disc := ShaderBank.make_rune_circle_disc(4.6, Color(0.34, 0.88, 1.00, 0.54), 0.55, 0.06)
	sh_disc.position = sh_pos + Vector3(0.0, 0.06, 0.0)
	chasm_root.add_child(sh_disc)
	var ob_e: Node3D = RigLoader.instantiate_prop("res://assets/models/dungeon/pillar_decorated.gltf")
	if ob_e != null:
		ob_e.position = sh_pos + Vector3(1.8, 0.0, -3.2)
		ob_e.scale = Vector3(1.05, 1.55, 1.05)
		RigLoader.apply_storybook_building_detail(ob_e, 0.038, Color(0.11, 0.08, 0.08, 1.0))
		chasm_root.add_child(ob_e)
		_add_obs_l(obstacles, sh_pos + Vector3(1.8, 0.0, -3.2), 0.95)
	ShaderBank.spawn_living_torch_flame(chasm_root, sh_pos + Vector3(1.8, 3.25, -3.2), Color(0.38, 0.88, 1.00), 9.0, true)

	# GRAND STONE CHASM BRIDGE (`z = +4.0, x = 20.2..35.6`) — SINGLE CONTINUOUS ArrayMesh (ZERO Z-fighting!)
	var c_pts: Array[Vector3] = []
	var n_cseg: int = 16
	for ci in range(n_cseg + 1):
		var uc: float = float(ci) / float(n_cseg)
		c_pts.append(Vector3(lerpf(CHASM_BR_X0, CHASM_BR_X1, uc), uc * EAST_PLATEAU_Y + sin(uc * PI) * 0.45, CHASM_BR_Z))
	_add_extruded_arch_mesh(chasm_root, c_pts, CHASM_BR_HALF_W, 0.0, -0.50, false, stone_trim_m)
	_add_extruded_arch_mesh(chasm_root, c_pts, CHASM_BR_HALF_W * 0.90, -0.51, -0.98, false, stone_dark_m)
	for side_z in [-1.0, 1.0]:
		var crail_pts: Array[Vector3] = []
		for cp in c_pts:
			crail_pts.append(cp + Vector3(0.0, 0.0, side_z * (CHASM_BR_HALF_W - 0.17)))
		_add_extruded_arch_mesh(chasm_root, crail_pts, 0.17, 0.92, 0.005, false, stone_wall_m)

	# Towering Chasm Support Piers plunging -9m straight down into the glowing abyss mist (stop strictly below underbelly!)
	for px_u in [0.02, 0.34, 0.66, 0.98]:
		var px: float = lerpf(CHASM_BR_X0, CHASM_BR_X1, px_u)
		var py: float = px_u * EAST_PLATEAU_Y + sin(px_u * PI) * 0.45
		if px_u > 0.10 and px_u < 0.90:
			var ptop_c: float = py - 0.94
			var ph: float = maxf(0.5, ptop_c - (-8.8))
			_add_box(chasm_root, Vector3(px, -8.8 + ph * 0.5, CHASM_BR_Z), Vector3(1.30, ph, CHASM_BR_HALF_W * 1.70), chasm_cliff_m)
		for side_z in [-1.0, 1.0]:
			var pz: float = CHASM_BR_Z + side_z * (CHASM_BR_HALF_W - 0.17)
			var is_end: bool = (px_u < 0.10 or px_u > 0.90)
			var col_h: float = 2.65 if is_end else 1.55
			_add_box(chasm_root, Vector3(px, py + col_h * 0.5, pz), Vector3(0.72 if is_end else 0.56, col_h, 0.72 if is_end else 0.56), stone_dark_m if is_end else stone_trim_m)
			ShaderBank.spawn_living_torch_flame(chasm_root, Vector3(px, py + col_h + 0.18, pz), Color(0.42, 0.90, 1.00) if not is_end else Color(1.00, 0.72, 0.26), 8.5, is_end)

	# =========================================================================
	# 4. 2-LANE VEHICLE BOULEVARD STREET LANTERNS (glowing warm golden pools on dark asphalt at Night!)
	# =========================================================================
	var road_lanterns: Array[Vector3] = [
		Vector3(-28.0, 0.0, -28.0), Vector3(-28.0, 0.0, -16.0), Vector3(-28.0, 0.0, -4.0), Vector3(-28.0, 0.0, 8.0), Vector3(-28.0, 0.0, 18.0),
		Vector3(-21.0, 0.0, -20.0), Vector3(-21.0, 0.0,  2.0), Vector3(-21.0, 0.0, 14.0),
		Vector3(-14.0, 0.0, -34.0), Vector3( -4.2, 0.0, -34.0), Vector3(  4.2, 0.0, -34.0), Vector3( 14.0, 0.0, -34.0),
		Vector3(-12.0, 0.0,  14.0), Vector3(  0.0, 0.0,  14.0), Vector3(  9.5, 0.0,  14.0), Vector3( 16.0, 0.0,  14.0),
		Vector3( 16.0, 0.0,   4.0), Vector3( -7.8, 0.0,  36.2), Vector3(  0.2, 0.0,  36.2),
	]
	for rl in road_lanterns:
		var lnd: Node3D = RigLoader.instantiate_prop("res://assets/models/town/lantern.glb")
		if lnd != null:
			lnd.position = rl
			lnd.scale = Vector3(1.50, 1.65, 1.50)
			RigLoader.apply_storybook_building_detail(lnd, 0.032, Color(0.11, 0.08, 0.08, 1.0))
			hub.add_child(lnd)
			_add_obs_l(obstacles, rl, 0.42)
			ShaderBank.spawn_living_torch_flame(hub, rl + Vector3(0.0, 1.82, 0.0), Color(1.00, 0.72, 0.28), 13.0, true, 1.82, 6.4)

	return {
		"water_mat": water_mat,
	}


static func _add_obs_l(arr: Array[Dictionary], wpos: Vector3, radius: float) -> void:
	arr.append({"pos": Overlay.world_to_sim(wpos), "r": radius})
