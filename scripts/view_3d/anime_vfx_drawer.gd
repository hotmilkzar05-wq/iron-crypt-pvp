class_name AnimeVfxDrawer
extends RefCounted
## IRON CRYPT — Master 5-Sheet Japanese Anime Cel-Shaded VFX & Aura Renderer (60-120 FPS Vector Primitives!)
## Sheet 1: 5-Class Anime Skills (Tapered Brush Slash, Earth Shatter + Stone Shards, 6-Point Tomb Seal, Mach Rings, Branching Lightning)
## Sheet 2: Dual-Layer Foot Magic Circle / Hex Mech Ring, Orbiting Buff Orbs w/ Brush Comet Tails, Ultra-Rare ALL-BUFF Jackpot Sky Beam
## Sheet 3: 5-Class Normal Attack 3-Hit Progressions
## Sheet 4: Anime Step Dust, Dash Wind Burst, 5 Diegetic Statuses (Stun Stars, Ice Shards, Poison Bubbles, Armor Break, Hex Shield Dome)
## Sheet 5: Priest Emerald-Gold Sacred Heal Circle, Anime Aiming/2-Stage Charge Rings, Helical Golden CRIT Projectiles

const MechReg := preload("res://scripts/data/mech_registry.gd")
const Landmarks := preload("res://scripts/view_3d/gothic_hub_landmarks.gd")
const SIM_OFFSET := Vector2(52.0, 52.0)

static var _ref_elev_y: float = 0.0
static var surface_y_sampler: Callable = Callable()
static var sim_offset_override: Vector2 = SIM_OFFSET


static func _s3(p2: Vector2, y: float = 0.0) -> Vector3:
	var sy: float = float(surface_y_sampler.call(p2.x, p2.y)) if surface_y_sampler.is_valid() else Landmarks.sample_surface_y_sim(p2, _ref_elev_y)
	return Vector3(p2.x - sim_offset_override.x, sy + y, p2.y - sim_offset_override.y)


static func _proj_ring(cam: Camera3D, center_sim: Vector2, radius: float, segs: int = 32, y: float = 0.08) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(segs + 1):
		var a: float = float(i) / float(segs) * TAU
		var p3 := _s3(center_sim + Vector2(cos(a), sin(a)) * radius, y)
		if cam.is_position_behind(p3):
			return PackedVector2Array()
		pts.append(cam.unproject_position(p3))
	return pts


static func _proj_poly_n(cam: Camera3D, center_sim: Vector2, radius: float, sides: int, rot_a: float, y: float = 0.08) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(sides + 1):
		var a: float = rot_a + float(i % sides) / float(sides) * TAU
		var p3 := _s3(center_sim + Vector2(cos(a), sin(a)) * radius, y)
		if cam.is_position_behind(p3):
			return PackedVector2Array()
		pts.append(cam.unproject_position(p3))
	return pts


# ==============================================================================
# CORE ANIME PRIMITIVES (Ink-Outlined 4-Point Cross-Star `✦`, Diamond `◆`, Tapered Brush Ribbon)
# ==============================================================================

static func draw_anime_star4(ci: CanvasItem, cen: Vector2, rx: float, ry: float, col: Color, al: float = 1.0, rot_rad: float = 0.0) -> void:
	if al <= 0.02:
		return
	var pts := PackedVector2Array()
	var core := PackedVector2Array()
	var ix: float = maxf(2.0, rx * 0.22)
	var iy: float = maxf(2.0, ry * 0.22)
	var raw: Array[Vector2] = [
		Vector2(0.0, -ry), Vector2(ix, -iy),
		Vector2(rx, 0.0), Vector2(ix, iy),
		Vector2(0.0, ry), Vector2(-ix, iy),
		Vector2(-rx, 0.0), Vector2(-ix, -iy),
	]
	var ca: float = cos(rot_rad)
	var sa: float = sin(rot_rad)
	for v in raw:
		var rv := Vector2(v.x * ca - v.y * sa, v.x * sa + v.y * ca)
		pts.append(cen + rv)
		core.append(cen + rv * 0.56)
	ci.draw_circle(cen, maxf(rx, ry) * 0.52, Color(col.r, col.g, col.b, al * 0.22))
	ci.draw_colored_polygon(pts, Color(col.r, col.g, col.b, al * 0.78))
	ci.draw_colored_polygon(core, Color(1.0, 1.0, 1.0, al * 0.94))


static func draw_anime_diamond(ci: CanvasItem, cen: Vector2, r: float, col: Color, al: float = 1.0) -> void:
	if al <= 0.02:
		return
	var pts := PackedVector2Array([
		cen + Vector2(0.0, -r * 1.35),
		cen + Vector2(r * 0.85, 0.0),
		cen + Vector2(0.0, r * 1.35),
		cen + Vector2(-r * 0.85, 0.0),
	])
	ci.draw_circle(cen, r * 1.45, Color(col.r, col.g, col.b, al * 0.22))
	ci.draw_colored_polygon(pts, Color(col.r, col.g, col.b, al * 0.80))
	ci.draw_circle(cen, r * 0.42, Color(1.0, 1.0, 1.0, al * 0.92))


static func draw_tapered_arc_ribbon(
	ci: CanvasItem, cam: Camera3D, center_sim: Vector2, radius: float,
	a_start: float, a_end: float, max_thick_sim: float, y_h: float,
	col_main: Color, col_accent: Color, al: float, segs: int = 14
) -> void:
	## Authentic Japanese Anime Brush-Stroke Crescent: razor-thin base -> sweeping fat middle -> needle-sharp tip!
	## Drawn as 3 crisp cel-shaded layers: Dark Ink Rim -> Saturated Color -> Luminous White-Gold Core!
	if al <= 0.02 or segs < 3:
		return
	var outer_pts := PackedVector2Array()
	var inner_pts := PackedVector2Array()
	var core_out := PackedVector2Array()
	var core_in := PackedVector2Array()
	for i in range(segs + 1):
		var u: float = float(i) / float(segs)
		var a: float = lerpf(a_start, a_end, u)
		# Asymmetric anime brush taper: swells quickly to peak around u=0.62, snaps to a sharp needle at u=1.0!
		var taper: float = sin(pow(u, 0.82) * PI)
		var half_w: float = max_thick_sim * taper
		var dir2 := Vector2(cos(a), sin(a))
		var p_out := _s3(center_sim + dir2 * (radius + half_w * 0.60), y_h)
		var p_in := _s3(center_sim + dir2 * maxf(0.15, radius - half_w * 0.85), y_h)
		if cam.is_position_behind(p_out) or cam.is_position_behind(p_in):
			return
		var s_out := cam.unproject_position(p_out)
		var s_in := cam.unproject_position(p_in)
		outer_pts.append(s_out)
		inner_pts.append(s_in)
		var s_mid := s_out.lerp(s_in, 0.42)
		core_out.append(s_out.lerp(s_mid, 0.30))
		core_in.append(s_in.lerp(s_mid, 0.62))

	var body_poly := PackedVector2Array()
	for pt_o in outer_pts:
		if body_poly.is_empty() or body_poly[body_poly.size() - 1].distance_squared_to(pt_o) > 0.25:
			body_poly.append(pt_o)
	for i in range(segs, -1, -1):
		var pt_i: Vector2 = inner_pts[i]
		if body_poly.is_empty() or body_poly[body_poly.size() - 1].distance_squared_to(pt_i) > 0.25:
			body_poly.append(pt_i)
	if body_poly.size() >= 3 and body_poly[0].distance_squared_to(body_poly[body_poly.size() - 1]) <= 0.25:
		body_poly.resize(body_poly.size() - 1)
	var core_poly := PackedVector2Array()
	for pt_co in core_out:
		if core_poly.is_empty() or core_poly[core_poly.size() - 1].distance_squared_to(pt_co) > 0.25:
			core_poly.append(pt_co)
	for i in range(segs, -1, -1):
		var pt_ci: Vector2 = core_in[i]
		if core_poly.is_empty() or core_poly[core_poly.size() - 1].distance_squared_to(pt_ci) > 0.25:
			core_poly.append(pt_ci)
	if core_poly.size() >= 3 and core_poly[0].distance_squared_to(core_poly[core_poly.size() - 1]) <= 0.25:
		core_poly.resize(core_poly.size() - 1)
	# Minimalist Airy Translucent Luminous Slash (ZERO harsh black comic outline & ZERO triangulation error spam!)
	if body_poly.size() >= 3 and not Geometry2D.triangulate_polygon(body_poly).is_empty():
		ci.draw_colored_polygon(body_poly, Color(col_main.r, col_main.g, col_main.b, al * 0.42))
	if core_poly.size() >= 3 and not Geometry2D.triangulate_polygon(core_poly).is_empty():
		ci.draw_colored_polygon(core_poly, Color(col_accent.r, col_accent.g, col_accent.b, al * 0.68))
	ci.draw_polyline(outer_pts, Color(col_main.r, col_main.g, col_main.b, al * 0.36), 5.0, true)
	ci.draw_polyline(outer_pts, Color(1.0, 0.99, 0.94, al * 0.88), 2.0, true)


# ==============================================================================
# SHEET 2: DUAL-LAYER ANIME FOOT MAGIC CIRCLE / HEX MECH RING & ORBITING BUFF ORBS
# ==============================================================================

static func draw_foot_magic_aura(ci: CanvasItem, cam: Camera3D, pos: Vector2, in_mech: bool, aura_col: Color, accent_col: Color, t_now: float) -> void:
	if in_mech:
		# Sleek Cyan/Class Hexagonal Tech Power Ring (Sheet 2 Top-Left Right!)
		var r_out: float = 1.12 + 0.03 * sin(t_now * 4.8)
		var r_in: float = 0.78
		var rot_h: float = t_now * 0.75
		var hex_o := _proj_poly_n(cam, pos, r_out, 6, rot_h, 0.07)
		var hex_i := _proj_poly_n(cam, pos, r_in, 6, -rot_h * 1.15, 0.07)
		if hex_o.size() >= 6:
			ci.draw_colored_polygon(hex_o, Color(aura_col.r, aura_col.g, aura_col.b, 0.12))
			ci.draw_polyline(hex_o, Color(0.03, 0.05, 0.09, 0.85), 5.6, true)
			ci.draw_polyline(hex_o, Color(aura_col.r, aura_col.g, aura_col.b, 0.92), 2.8, true)
			ci.draw_polyline(hex_o, Color(1.0, 1.0, 1.0, 0.55), 1.1, true)
		if hex_i.size() >= 6:
			ci.draw_polyline(hex_i, Color(0.03, 0.05, 0.09, 0.72), 3.6, true)
			ci.draw_polyline(hex_i, Color(accent_col.r, accent_col.g, accent_col.b, 0.88), 1.8, true)
		for hi in range(6):
			var ha: float = rot_h + float(hi) * (TAU / 6.0)
			var hp3 := _s3(pos + Vector2(cos(ha), sin(ha)) * r_out, 0.08)
			if not cam.is_position_behind(hp3):
				draw_anime_diamond(ci, cam.unproject_position(hp3), 3.6, accent_col, 0.92)
		return

	# Human [R] Ready: Dual-Layer Counter-Rotating Crimson/Class Anime Magic Circle + 4 Star Glyphs!
	var r1: float = 0.96 + 0.03 * sin(t_now * 5.0)
	var r2: float = 0.68
	var spin1: float = t_now * 0.95
	var ring1 := _proj_ring(cam, pos, r1, 32, 0.07)
	var ring2 := _proj_ring(cam, pos, r2, 26, 0.07)
	var tri_a := _proj_poly_n(cam, pos, r2 * 0.98, 3, spin1, 0.07)
	var tri_b := _proj_poly_n(cam, pos, r2 * 0.98, 3, spin1 + PI, 0.07)
	if ring1.size() >= 4:
		ci.draw_colored_polygon(ring1, Color(aura_col.r, aura_col.g, aura_col.b, 0.11))
		ci.draw_polyline(ring1, Color(0.04, 0.03, 0.07, 0.85), 5.0, true)
		ci.draw_polyline(ring1, Color(aura_col.r, aura_col.g, aura_col.b, 0.92), 2.4, true)
	if ring2.size() >= 4:
		ci.draw_polyline(ring2, Color(accent_col.r, accent_col.g, accent_col.b, 0.82), 1.6, true)
	if tri_a.size() >= 4:
		ci.draw_polyline(tri_a, Color(accent_col.r, accent_col.g, accent_col.b, 0.72), 1.5, true)
	if tri_b.size() >= 4:
		ci.draw_polyline(tri_b, Color(aura_col.r, aura_col.g, aura_col.b, 0.72), 1.5, true)
	for gi in range(4):
		var ga: float = -spin1 * 0.7 + float(gi) * (PI * 0.5)
		var gp3 := _s3(pos + Vector2(cos(ga), sin(ga)) * r1, 0.08)
		if not cam.is_position_behind(gp3):
			draw_anime_star4(ci, cam.unproject_position(gp3), 6.2, 6.2, accent_col, 0.94, ga)


static func _draw_soft_anime_light_orb(ci: CanvasItem, cen: Vector2, r_core: float, col: Color, al: float, has_glint: bool = true, glint_rot: float = 0.0) -> void:
	## Soft Ethereal Luminous Japanese Anime Light Wisp (ZERO harsh black borders — soft glowing aura + radiant white core + delicate star glint!)
	if al <= 0.02:
		return
	# 3-layer soft translucent anime light falloff
	ci.draw_circle(cen, r_core * 2.45, Color(col.r, col.g, col.b, al * 0.14))
	ci.draw_circle(cen, r_core * 1.65, Color(col.r, col.g, col.b, al * 0.30))
	ci.draw_circle(cen, r_core * 1.10, Color(col.r, col.g, col.b, al * 0.68))
	ci.draw_circle(cen, r_core * 0.62, Color(1.0, 1.0, 1.0, al * 0.94))
	if has_glint:
		# Smooth soft inner jewel halo ring (ZERO '+' cross lines!)
		ci.draw_circle(cen, r_core * 1.32, Color(col.r, col.g, col.b, al * 0.24))
		ci.draw_circle(cen, r_core * 0.42, Color(1.0, 1.0, 1.0, al * 0.92))


static func draw_ground_buff_orb(ci: CanvasItem, cam: Camera3D, pos: Vector2, orb_col: Color, t_now: float) -> void:
	## Soft Luminous Ground Buff Orb matching the EXACT color of the dropped buff (same ethereal anime light look as orbiting orbs!)
	var bob_y: float = 0.44 + sin(t_now * 4.0 + pos.x * 1.3) * 0.11
	var dp_o: Vector3 = _s3(pos, bob_y)
	if cam.is_position_behind(dp_o):
		return
	var sp_o: Vector2 = cam.unproject_position(dp_o)
	var pulse_s: float = 1.0 + 0.12 * sin(t_now * 5.8)
	# Soft luminous anime ground light disc + delicate outer ring
	var g_ring := _proj_ring(cam, pos, 0.48 * pulse_s, 22, 0.06)
	if g_ring.size() >= 4:
		var fill_ring := g_ring.slice(0, g_ring.size() - 1) if g_ring[0].distance_squared_to(g_ring[g_ring.size() - 1]) < 0.01 else g_ring
		if fill_ring.size() >= 3 and not Geometry2D.triangulate_polygon(fill_ring).is_empty():
			ci.draw_colored_polygon(fill_ring, Color(orb_col.r, orb_col.g, orb_col.b, 0.18))
		ci.draw_polyline(g_ring, Color(orb_col.r, orb_col.g, orb_col.b, 0.52), 1.8, true)
	# Soft vertical light wisp rising gently from the ground ring into the orb
	var gp3 := _s3(pos, 0.06)
	if not cam.is_position_behind(gp3):
		var sp_g := cam.unproject_position(gp3)
		ci.draw_line(sp_g, sp_o, Color(orb_col.r, orb_col.g, orb_col.b, 0.28), 8.0 * pulse_s, true)
		ci.draw_line(sp_g, sp_o, Color(1.0, 1.0, 1.0, 0.36), 3.0 * pulse_s, true)
	_draw_soft_anime_light_orb(ci, sp_o, 8.2 * pulse_s, orb_col, 0.94, true, t_now * 0.8)
	# 2 tiny delicate orbiting light motes of the same buff color
	for mi in range(2):
		var ma: float = t_now * 3.0 + float(mi) * PI
		var mp_o := sp_o + Vector2(cos(ma) * 14.5, sin(ma) * 8.0)
		ci.draw_circle(mp_o, 4.2, Color(orb_col.r, orb_col.g, orb_col.b, 0.32))
		ci.draw_circle(mp_o, 2.0, Color(1.0, 1.0, 1.0, 0.86))


static func draw_orbiting_buff_orbs(_ci: CanvasItem, _cam: Camera3D, _sim, _hpos: Vector2, _in_mech: bool, _t_now: float) -> void:
	## Orbiting Buff Orbs & 7-Buff Halo Ring are now rendered as REAL 3D depth-occluded meshes in `iron_crypt_main.gd`
	## (`hero_orbit_buffs_3d`) so they orbit tighter around both Human & Mech AND genuinely pass BEHIND the character!
	return


static func draw_jackpot_ground_orb(ci: CanvasItem, cam: Camera3D, pos: Vector2, t_now: float) -> void:
	## Ultra-Rare ALL-BUFF JACKPOT Orb on Ground: Ethereal Golden-Rainbow Prismatic Light Orb + Soft Soaring Sky Beam (ZERO harsh black rings!)
	const JP_PALETTE: Array[Color] = [
		Color(1.00, 0.50, 0.08), Color(1.00, 0.22, 0.22), Color(0.28, 0.92, 1.00), Color(0.26, 0.52, 1.00),
		Color(0.86, 0.34, 0.96), Color(0.24, 0.96, 0.44), Color(1.00, 0.88, 0.18), Color(0.92, 0.96, 1.00),
	]
	var pulse_s: float = 1.0 + 0.12 * sin(t_now * 5.2)
	var bob_y: float = 0.62 + sin(t_now * 3.6) * 0.14
	var p3_orb := _s3(pos, bob_y)
	var p3_sky := _s3(pos, 5.2)
	if cam.is_position_behind(p3_orb):
		return
	var sp_o := cam.unproject_position(p3_orb)

	# 1. Soft Luminous Golden Ground Magic Circle (translucent anime glow!)
	var g_r1 := _proj_ring(cam, pos, 0.78 * pulse_s, 30, 0.07)
	var g_t1 := _proj_poly_n(cam, pos, 0.68 * pulse_s, 3, t_now * 1.0, 0.07)
	var g_t2 := _proj_poly_n(cam, pos, 0.68 * pulse_s, 3, t_now * 1.0 + PI, 0.07)
	if g_r1.size() >= 4:
		ci.draw_colored_polygon(g_r1, Color(1.0, 0.88, 0.32, 0.18))
		ci.draw_polyline(g_r1, Color(1.0, 0.92, 0.44, 0.65), 3.6, true)
		ci.draw_polyline(g_r1, Color(1.0, 1.0, 1.0, 0.68), 1.4, true)
	if g_t1.size() >= 4:
		ci.draw_polyline(g_t1, Color(1.0, 0.95, 0.64, 0.58), 1.6, true)
	if g_t2.size() >= 4:
		ci.draw_polyline(g_t2, Color(0.56, 0.96, 1.0, 0.52), 1.6, true)

	# 2. Soft Soaring Golden-Prismatic Anime Needle Sky Beam!
	if not cam.is_position_behind(p3_sky):
		var sp_sky := cam.unproject_position(p3_sky)
		var beam_w: float = 16.0 * pulse_s
		var b_poly := PackedVector2Array([
			sp_o + Vector2(-beam_w, 0.0), sp_o + Vector2(beam_w, 0.0),
			sp_sky + Vector2(2.0, 0.0), sp_sky + Vector2(-2.0, 0.0),
		])
		var b_core := PackedVector2Array([
			sp_o + Vector2(-beam_w * 0.42, 0.0), sp_o + Vector2(beam_w * 0.42, 0.0),
			sp_sky + Vector2(1.0, 0.0), sp_sky + Vector2(-1.0, 0.0),
		])
		ci.draw_colored_polygon(b_poly, Color(1.0, 0.88, 0.34, 0.28))
		ci.draw_colored_polygon(b_core, Color(1.0, 0.99, 0.90, 0.56))

	# 3. Soft Radiant Prismatic Golden-White Core Orb + 4 Tiny Orbiting Multi-Color Light Motes!
	_draw_soft_anime_light_orb(ci, sp_o, 12.5 * pulse_s, Color(1.0, 0.90, 0.38), 0.96, true, t_now * 1.1)
	for mi in range(4):
		var ma: float = t_now * 2.8 + float(mi) * (PI * 0.5)
		var mp := sp_o + Vector2(cos(ma) * 24.0, sin(ma) * 12.0)
		var mc: Color = JP_PALETTE[(mi * 2 + int(t_now * 2.0)) % JP_PALETTE.size()]
		_draw_soft_anime_light_orb(ci, mp, 3.6, mc, 0.88, false, 0.0)


# ==============================================================================
# SHEET 1: 5-CLASS ANIME SIGNATURE SKILL VFX
# ==============================================================================

static func draw_earth_shatter(ci: CanvasItem, cam: Camera3D, center_sim: Vector2, rad_base: float, r_v: float, col: Color, is_mech: bool, crowd_heavy: bool) -> void:
	## Sheet 1 Top-Center: Hammer Golden Ground-Shatter Cracks + Cel-Shaded Flying Triangle Stone Shards!
	var prog: float = 1.0 - r_v
	var bold: float = sqrt(r_v)
	var wb: float = 1.25 if is_mech else 1.0
	var rad_t: float = rad_base * (1.06 - r_v * 0.44)
	var spts := _proj_ring(cam, center_sim, rad_t, 30, 0.12)
	if spts.size() >= 4:
		ci.draw_colored_polygon(spts, Color(col.r, col.g, col.b, r_v * 0.16))
		ci.draw_polyline(spts, Color(0.05, 0.04, 0.02, r_v * 0.92), 8.6 * bold * wb, true)
		ci.draw_polyline(spts, Color(col.r, col.g, col.b, r_v * 0.96), 5.0 * bold * wb, true)
		ci.draw_polyline(spts, Color(1.0, 0.99, 0.90, r_v * 0.92), 2.0 * bold * wb, true)
	# 6 Branching Jagged Golden Lightning Ground Cracks!
	var crack_n: int = 4 if crowd_heavy else 6
	for ci_r in range(crack_n):
		var base_a: float = float(ci_r) * (TAU / float(crack_n)) + 0.28
		var cpts := PackedVector2Array()
		for step_k in range(5):
			var u: float = float(step_k) / 4.0
			var zig: float = sin(float(ci_r) * 5.3 + float(step_k) * 3.1) * 0.24 * u
			var w3 := _s3(center_sim + Vector2(cos(base_a + zig), sin(base_a + zig)) * (rad_t * (0.14 + u * 0.92)), 0.10)
			if not cam.is_position_behind(w3):
				cpts.append(cam.unproject_position(w3))
		if cpts.size() >= 2:
			ci.draw_polyline(cpts, Color(0.05, 0.04, 0.02, r_v * 0.90), 5.6 * bold * wb, true)
			ci.draw_polyline(cpts, Color(col.r, col.g, col.b, r_v * 0.96), 3.0 * bold * wb, true)
			ci.draw_polyline(cpts, Color(1.0, 0.99, 0.90, r_v * 0.92), 1.3 * bold * wb, true)
	# Cel-Shaded Flying Triangle Stone Shards arcing up & down!
	if not crowd_heavy:
		for si in range(6):
			var sa: float = float(si) * (TAU / 6.0) + 0.65
			var dist_sh: float = rad_base * (0.28 + prog * 0.68)
			var y_sh: float = sin(prog * PI) * (1.25 + float(si % 2) * 0.45) + 0.12
			var sp3 := _s3(center_sim + Vector2(cos(sa), sin(sa)) * dist_sh, y_sh)
			if not cam.is_position_behind(sp3):
				var sc := cam.unproject_position(sp3)
				var s_sz: float = (9.5 if is_mech else 7.5) * bold
				var r_a: float = prog * 5.5 + float(si)
				var tri := PackedVector2Array([
					sc + Vector2(cos(r_a), sin(r_a)) * s_sz,
					sc + Vector2(cos(r_a + 2.2), sin(r_a + 2.2)) * s_sz * 0.85,
					sc + Vector2(cos(r_a + 4.3), sin(r_a + 4.3)) * s_sz * 0.72,
				])
				var t_out := PackedVector2Array(tri); t_out.append(tri[0])
				ci.draw_colored_polygon(tri, Color(0.58, 0.56, 0.62, r_v * 0.95))
				ci.draw_polyline(t_out, Color(0.04, 0.04, 0.08, r_v * 0.94), 1.8, true)


static func draw_tomb_seal(ci: CanvasItem, cam: Camera3D, center_sim: Vector2, rad_base: float, r_v: float, col: Color, is_mech: bool) -> void:
	## Sheet 1 Top-Right: Reaper Scythe 6-Point Anime Hexagram Rune Seal + Violet-Cyan Soul Flames!
	var prog: float = 1.0 - r_v
	var bold: float = sqrt(r_v)
	var wb: float = 1.22 if is_mech else 1.0
	var rad_s: float = rad_base * (0.94 + prog * 0.10)
	var rot_s: float = prog * 1.4
	var outer_r := _proj_ring(cam, center_sim, rad_s, 32, 0.11)
	var inner_r := _proj_ring(cam, center_sim, rad_s * 0.76, 26, 0.11)
	var tri1 := _proj_poly_n(cam, center_sim, rad_s * 0.95, 3, rot_s, 0.12)
	var tri2 := _proj_poly_n(cam, center_sim, rad_s * 0.95, 3, rot_s + PI, 0.12)
	if outer_r.size() >= 4:
		ci.draw_colored_polygon(outer_r, Color(col.r, col.g, col.b, r_v * 0.22))
		ci.draw_polyline(outer_r, Color(0.04, 0.03, 0.10, r_v * 0.90), 6.8 * bold * wb, true)
		ci.draw_polyline(outer_r, Color(col.r, col.g, col.b, r_v * 0.96), 3.4 * bold * wb, true)
	if inner_r.size() >= 4:
		ci.draw_polyline(inner_r, Color(0.42, 0.96, 1.0, r_v * 0.88), 2.0 * bold, true)
	for tr in [tri1, tri2]:
		if tr.size() >= 4:
			ci.draw_polyline(tr, Color(0.04, 0.03, 0.10, r_v * 0.84), 5.2 * bold, true)
			ci.draw_polyline(tr, Color(0.50, 0.96, 1.0, r_v * 0.94), 2.4 * bold, true)
	# Rising Anime Soul Flame Tongues around seal rim!
	for fi in range(6):
		var fa: float = rot_s + float(fi) * (TAU / 6.0)
		var f_base := _s3(center_sim + Vector2(cos(fa), sin(fa)) * (rad_s * 0.85), 0.14)
		var f_tip := _s3(center_sim + Vector2(cos(fa), sin(fa)) * (rad_s * 0.78), 0.55 + prog * 1.15)
		if not cam.is_position_behind(f_base) and not cam.is_position_behind(f_tip):
			var sb := cam.unproject_position(f_base)
			var st := cam.unproject_position(f_tip)
			var fw: float = 9.0 * bold
			var fl_poly := PackedVector2Array([sb + Vector2(-fw, 0), st, sb + Vector2(fw, 0), sb + Vector2(0, 4.0)])
			ci.draw_colored_polygon(fl_poly, Color(col.r, col.g, col.b, r_v * 0.80))
			var fl_core := PackedVector2Array([sb + Vector2(-fw * 0.45, 0), sb.lerp(st, 0.72), sb + Vector2(fw * 0.45, 0)])
			ci.draw_colored_polygon(fl_core, Color(0.55, 0.98, 1.0, r_v * 0.92))


static func draw_anime_vortex(ci: CanvasItem, cam: Camera3D, center_sim: Vector2, rad_vx: float, r_v: float, col: Color, is_mech: bool) -> void:
	## Sheet 1 Bottom-Right Base: Dual-Layer Counter-Rotating Magic Circle + 3 Inward Brush Spirals!
	var prog: float = 1.0 - r_v
	var bold: float = sqrt(r_v)
	var wb: float = 1.22 if is_mech else 1.0
	var r_cur: float = rad_vx * (1.0 - prog * 0.14)
	var ring_o := _proj_ring(cam, center_sim, r_cur, 32, 0.10)
	var ring_i := _proj_ring(cam, center_sim, r_cur * 0.62, 24, 0.10)
	var hex_v := _proj_poly_n(cam, center_sim, r_cur * 0.94, 6, -prog * 2.4, 0.10)
	if ring_o.size() >= 4:
		ci.draw_colored_polygon(ring_o, Color(col.r, col.g, col.b, r_v * 0.16))
		ci.draw_polyline(ring_o, Color(0.04, 0.03, 0.09, r_v * 0.88), 6.0 * bold * wb, true)
		ci.draw_polyline(ring_o, Color(col.r, col.g, col.b, r_v * 0.95), 3.0 * bold * wb, true)
	if hex_v.size() >= 6:
		ci.draw_polyline(hex_v, Color(0.46, 0.96, 1.0, r_v * 0.80), 1.8 * bold, true)
	if ring_i.size() >= 4:
		ci.draw_polyline(ring_i, Color(0.55, 0.96, 1.0, r_v * 0.86), 2.2 * bold, true)
	for arm in range(3):
		var arm_pts := PackedVector2Array()
		var base_a: float = float(arm) * (TAU / 3.0) + prog * 5.8
		for si in range(9):
			var u_s: float = float(si) / 8.0
			var r_arm: float = lerpf(r_cur * 0.96, 0.16, u_s)
			var a_arm: float = base_a + u_s * 2.3
			var w3_a := _s3(center_sim + Vector2(cos(a_arm), sin(a_arm)) * r_arm, 0.14)
			if not cam.is_position_behind(w3_a):
				arm_pts.append(cam.unproject_position(w3_a))
		if arm_pts.size() >= 2:
			ci.draw_polyline(arm_pts, Color(0.04, 0.04, 0.09, r_v * 0.84), 5.6 * bold * wb, true)
			ci.draw_polyline(arm_pts, Color(col.r, col.g, col.b, r_v * 0.95), 2.8 * bold * wb, true)
			ci.draw_polyline(arm_pts, Color(1.0, 1.0, 1.0, r_v * 0.85), 1.2 * bold, true)
	var cen3 := _s3(center_sim, 0.16)
	if not cam.is_position_behind(cen3):
		draw_anime_star4(ci, cam.unproject_position(cen3), 16.0 * bold, 12.0 * bold, Color(0.52, 0.96, 1.0), r_v, prog * 3.0)


static func draw_branching_lightning(ci: CanvasItem, cam: Camera3D, center_sim: Vector2, rad_l: float, r_v: float, col: Color, is_mech: bool) -> void:
	## Sheet 1 Bottom-Right: Dramatic Branching Sky-to-Ground Anime Lightning Bolt + Magic Impact Ring!
	var bold: float = sqrt(r_v)
	var wb: float = 1.26 if is_mech else 1.0
	var r_now: float = rad_l * (1.06 - r_v * 0.40)
	var lpts := _proj_ring(cam, center_sim, r_now, 30, 0.12)
	var lpts_in := _proj_ring(cam, center_sim, r_now * 0.58, 24, 0.12)
	if lpts.size() >= 4:
		ci.draw_colored_polygon(lpts, Color(col.r, col.g, col.b, r_v * 0.18))
		ci.draw_polyline(lpts, Color(0.04, 0.04, 0.09, r_v * 0.92), 7.8 * bold * wb, true)
		ci.draw_polyline(lpts, Color(col.r, col.g, col.b, r_v * 0.96), 4.4 * bold * wb, true)
	if lpts_in.size() >= 4:
		ci.draw_polyline(lpts_in, Color(0.55, 0.96, 1.0, r_v * 0.85), 2.2 * bold, true)

	var g_p3 := _s3(center_sim, 0.12)
	var sky_p3 := _s3(center_sim, 5.8)
	if cam.is_position_behind(g_p3) or cam.is_position_behind(sky_p3):
		return
	var sp_g := cam.unproject_position(g_p3)
	var sp_sky := cam.unproject_position(sky_p3)
	var bolt := PackedVector2Array([sp_sky])
	var seed_b: float = center_sim.x * 13.7 + center_sim.y * 7.3
	for bi in range(1, 7):
		var bu: float = float(bi) / 7.0
		var zig: float = sin(seed_b + float(bi) * 3.4) * (22.0 if is_mech else 16.0) * (1.0 - bu * 0.25)
		bolt.append(sp_sky.lerp(sp_g, bu) + Vector2(zig, 0.0))
	bolt.append(sp_g)
	ci.draw_polyline(bolt, Color(0.04, 0.03, 0.10, r_v * 0.94), 15.0 * bold * wb, true)
	ci.draw_polyline(bolt, Color(col.r, col.g, col.b, r_v * 0.98), 8.6 * bold * wb, true)
	ci.draw_polyline(bolt, Color(1.0, 1.0, 1.0, r_v * 0.99), 3.8 * bold * wb, true)
	# 2 Sharp Branching Side Forks (Signature Anime Lightning!)
	for fi in [2, 4]:
		var fork_origin: Vector2 = bolt[fi]
		var side_s: float = -1.0 if fi == 2 else 1.0
		var f1 := fork_origin + Vector2(side_s * 24.0, 26.0)
		var f2 := f1 + Vector2(side_s * 18.0, 32.0)
		var fork_pts := PackedVector2Array([fork_origin, f1, f2])
		ci.draw_polyline(fork_pts, Color(0.04, 0.03, 0.10, r_v * 0.85), 6.2 * bold, true)
		ci.draw_polyline(fork_pts, Color(col.r, col.g, col.b, r_v * 0.94), 3.2 * bold, true)
		ci.draw_polyline(fork_pts, Color(1.0, 1.0, 1.0, r_v * 0.95), 1.4 * bold, true)
	draw_anime_star4(ci, sp_g, 28.0 * bold * wb, 18.0 * bold * wb, col, r_v)


static func draw_anime_whirlwind(ci: CanvasItem, cam: Camera3D, center_sim: Vector2, rad_w: float, r_v: float, col: Color, is_mech: bool) -> void:
	## Sheet 1 Top-Left: 3 Tapered Brush-Stroke Crescent Blade Ribbons + Orbiting Diamond Embers!
	var prog: float = 1.0 - r_v
	var spin_w: float = prog * TAU * 1.65
	var acc_c: Color = Color(0.75, 1.0, 1.0) if is_mech else Color(1.0, 0.88, 0.32)
	for ai in range(3):
		var a0: float = spin_w + float(ai) * (TAU / 3.0)
		var y_layer: float = 0.42 + float(ai) * 0.14
		var r_layer: float = rad_w * (0.86 + float(ai) * 0.08)
		draw_tapered_arc_ribbon(ci, cam, center_sim, r_layer, a0, a0 + 1.75, 0.34 if is_mech else 0.28, y_layer, col, acc_c, r_v, 12)
		# Orbiting Diamond Ember (`◆`) at blade tip!
		var tip_a: float = a0 + 1.82
		var tp3 := _s3(center_sim + Vector2(cos(tip_a), sin(tip_a)) * (r_layer + 0.12), y_layer + 0.12)
		if not cam.is_position_behind(tp3):
			draw_anime_diamond(ci, cam.unproject_position(tp3), 5.2 * sqrt(r_v), acc_c, r_v)


static func draw_muzzle_flash(ci: CanvasItem, cam: Camera3D, sv: Dictionary, r_v: float) -> void:
	## Minimalist Luminous Star Glint strictly at weapon barrel / staff crystal tip (Sheet 2 Top-Left)!
	var from_v: Vector2 = sv["from"] as Vector2
	var my: float = float(sv.get("muzzle_y", 0.56))
	var f3 := _s3(from_v, my)
	if cam.is_position_behind(f3):
		return
	var p_f := cam.unproject_position(f3)
	var col: Color = sv.get("col", Color(1.0, 0.92, 0.52)) as Color
	var is_cr: bool = bool(sv.get("is_crit", false))
	var step_i: int = int(sv.get("step", 1))
	var bold: float = sqrt(r_v)
	var sz: float = (18.0 if is_cr else (14.0 if step_i == 3 else 10.0)) * bold
	draw_anime_star4(ci, p_f, sz, sz * 0.85, col, r_v * 0.90, 0.35)
	if is_cr or step_i == 3:
		draw_anime_star4(ci, p_f, sz * 0.65, sz * 0.65, Color(1.0, 0.98, 0.82), r_v * 0.92, 1.12)


# ==============================================================================
# SHEET 3 & SHEET 5: TIGHT 1:1 ANIME NORMAL SLASHES & BOLD-INK PROJECTILES
# ==============================================================================

static func draw_anime_slash(ci: CanvasItem, cam: Camera3D, fx: Dictionary) -> void:
	## Tight 1:1 Blade-Matched Normal Attack Slashes (NEVER overshoots past real hit reach!)
	## Q Skills (`is_skill == true`) are rendered in full 3D by AnimeSkillVfx3D; only add crisp cutting-tip glint!
	var ratio: float = clampf(float(fx["life"]) / maxf(0.01, float(fx["max_life"])), 0.0, 1.0)
	var scol: Color = fx.get("col", Color(1.0, 0.86, 0.36)) as Color
	var w_id: String = str(fx.get("w_id", "cutlass"))
	var step_i: int = int(fx.get("step", 1))
	var is_mech: bool = bool(fx.get("is_mech", false))
	var is_sk: bool = bool(fx.get("is_skill", false))
	var c_sim: Vector2 = fx["pos"] as Vector2
	var dir_a: float = float(fx.get("ang", 0.0))
	var y_h: float = float(fx.get("y", 0.68 if is_mech else 0.46))
	var bold: float = sqrt(ratio)

	if is_sk:
		# Q Skill sleek 3D luminous crescent rendered 100% cleanly by AnimeSkillVfx3D (ZERO extra 2D clutter!)
		return

	var rad_s: float = float(fx.get("radius", 1.28)) * (1.02 - ratio * 0.08)

	if str(fx.get("kind", "arc")) == "shot":
		var p_st := _s3(c_sim, y_h)
		var p_en := _s3(fx.get("end", c_sim) as Vector2, y_h)
		if not (cam.is_position_behind(p_st) and cam.is_position_behind(p_en)):
			var s_st := cam.unproject_position(p_st)
			var s_en := cam.unproject_position(p_en)
			ci.draw_line(s_st, s_en, Color(scol.r, scol.g, scol.b, ratio * 0.34), 6.5 * bold, true)
			ci.draw_line(s_st, s_en, Color(scol.r, scol.g, scol.b, ratio * 0.82), 3.0 * bold, true)
			ci.draw_line(s_st, s_en, Color(1.0, 1.0, 1.0, ratio * 0.92), 1.4 * bold, true)
		return

	# Harpoon Hit 1: Sleek Minimal Translucent Violet-Cyan Needle Thrust strictly within blade reach!
	if w_id == "harpoon" and step_i == 1:
		var p_st := _s3(c_sim + Vector2(cos(dir_a), sin(dir_a)) * 0.32, y_h)
		var p_en := _s3(c_sim + Vector2(cos(dir_a), sin(dir_a)) * rad_s, y_h)
		if not cam.is_position_behind(p_st) and not cam.is_position_behind(p_en):
			var s1 := cam.unproject_position(p_st)
			var s2 := cam.unproject_position(p_en)
			var d2 := (s2 - s1).normalized() if s1.distance_to(s2) > 1.0 else Vector2.RIGHT
			var perp := Vector2(-d2.y, d2.x)
			var mid_n := s1.lerp(s2, 0.65)
			var needle := PackedVector2Array([s1, mid_n + perp * (6.5 * bold), s2, mid_n - perp * (6.5 * bold)])
			if s1.distance_squared_to(s2) > 9.0:
				ci.draw_colored_polygon(needle, Color(0.58, 0.42, 1.0, ratio * 0.52))
			ci.draw_line(s1, s2, Color(0.55, 0.98, 1.0, ratio * 0.88), 2.8 * bold, true)
			ci.draw_line(s1.lerp(s2, 0.3), s2, Color(1.0, 1.0, 1.0, ratio * 0.92), 1.3 * bold, true)
		return

	# Tight 1:1 Normal Swing Ribbon (exact blade arc & cone: ±0.74 rad Hit 1-2, ±0.96 rad Hit 3!)
	var half_a: float = 0.96 if step_i >= 3 else 0.74
	var flip_s: float = -1.0 if (step_i == 2) else 1.0
	var a_start: float = dir_a - half_a * flip_s
	var a_end: float = lerpf(a_start, dir_a + half_a * flip_s, minf(1.0, (1.0 - ratio) * 2.6 + 0.38))
	var main_c: Color = scol
	var core_c: Color = Color(1.0, 0.96, 0.72)
	var thick_s: float = 0.24 if step_i >= 3 else 0.17
	if w_id == "cutlass":
		main_c = Color(0.96, 0.20, 0.26) if not is_mech else Color(0.20, 0.84, 1.0)
		core_c = Color(1.0, 0.90, 0.34) if not is_mech else Color(0.90, 1.0, 1.0)
	elif w_id == "brass_hammer":
		main_c = Color(1.0, 0.76, 0.18)
		core_c = Color(1.0, 0.98, 0.78)
	elif w_id == "harpoon":
		main_c = Color(0.62, 0.30, 1.0)
		core_c = Color(0.46, 0.98, 1.0)

	# Keep outer blade edge strictly <= rad_s (center ribbon at rad_s - thick_s * 0.45 so it NEVER overshoots hit distance!)
	var r_center: float = maxf(0.45, rad_s - thick_s * 0.45)
	draw_tapered_arc_ribbon(ci, cam, c_sim, r_center, a_start, a_end, thick_s * (1.16 if is_mech else 1.0), y_h, main_c, core_c, ratio, 14)

	# Hit-3 Finisher Signature Flourish strictly at blade tip!
	if step_i >= 3:
		if w_id == "harpoon":
			draw_tapered_arc_ribbon(ci, cam, c_sim, r_center * 0.78, a_start + 0.14 * flip_s, a_end, thick_s * 0.65, y_h - 0.06, core_c, Color.WHITE, ratio * 0.92, 10)
		var tip_p3 := _s3(c_sim + Vector2(cos(a_end), sin(a_end)) * rad_s, y_h)
		if not cam.is_position_behind(tip_p3):
			var tip_sc := cam.unproject_position(tip_p3)
			if w_id == "brass_hammer":
				draw_anime_star4(ci, tip_sc, 16.0 * bold, 12.0 * bold, Color(1.0, 0.88, 0.28), ratio)
				for chi in range(3):
					var ca: float = -PI * 0.8 + float(chi) * 0.75
					var cp := tip_sc + Vector2(cos(ca), sin(ca)) * (10.0 + (1.0 - ratio) * 14.0)
					draw_anime_diamond(ci, cp, 3.8 * bold, Color(0.76, 0.72, 0.62), ratio)
			else:
				draw_anime_star4(ci, tip_sc, 18.0 * bold, 16.0 * bold, core_c, ratio, 0.35)


static func draw_anime_projectile(ci: CanvasItem, cam: Camera3D, pr: Dictionary, t_now: float) -> void:
	## Bold Thick-Ink Anime Projectiles strictly aligned to exact weapon muzzle height (`muzzle_y`)!
	var p_tile: Vector2 = pr["pos"] as Vector2
	var pcol: Color = pr.get("col", Color(1.0, 0.86, 0.34)) as Color
	var d2: Vector2 = (pr.get("dir", Vector2.RIGHT) as Vector2).normalized()
	var my: float = float(pr.get("muzzle_y", 0.56))
	var pp3 := _s3(p_tile, my)
	if cam.is_position_behind(pp3):
		return
	var psc := cam.unproject_position(pp3)
	var prev_sc := cam.unproject_position(_s3(p_tile - d2 * 0.65, my))
	var v_s: Vector2 = (psc - prev_sc).normalized() if psc.distance_to(prev_sc) > 0.5 else Vector2.RIGHT
	var perp := Vector2(-v_s.y, v_s.x)
	var pkind: String = str(pr.get("kind", "bullet"))
	var is_m: bool = bool(pr.get("is_mech", false))
	var is_cr: bool = bool(pr.get("pre_crit", false)) or pkind == "cannonball_proj"
	var step_i: int = int(pr.get("step", 1))

	if pkind == "hook":
		# SCYTHE HOOK Q (Human & Mech): Live Taut Luminous Soul Chain + Metallic Link Beads tied straight to the flying REAL 3D Scythe!
		var c_main := Color(0.34, 0.96, 1.00) if is_m else Color(0.66, 0.44, 1.00)
		var c_edge := Color(0.92, 1.00, 1.00) if is_m else Color(0.56, 0.96, 1.00)
		var o_pos: Vector2 = pr.get("origin", p_tile) as Vector2
		if pr.has("owner_ref") and (pr["owner_ref"] is Dictionary):
			var oref: Dictionary = pr["owner_ref"] as Dictionary
			if oref.has("pos"):
				var right_d := Vector2(-d2.y, d2.x)
				o_pos = (oref["pos"] as Vector2) + d2 * (0.62 if is_m else 0.46) + right_d * (0.18 if is_m else 0.13)
		var op3 := _s3(o_pos, my)
		if not cam.is_position_behind(op3):
			var osc := cam.unproject_position(op3)
			# Taut glowing soul chain tether from caster's right hand straight to the flying 3D Scythe handle!
			ci.draw_line(osc, psc, Color(c_main.r, c_main.g, c_main.b, 0.36), 6.5, true)
			ci.draw_line(osc, psc, Color(c_edge.r, c_edge.g, c_edge.b, 0.88), 2.4, true)
			var seg_len: float = osc.distance_to(psc)
			var n_links: int = clampi(int(seg_len / 15.0), 3, 16)
			for li in range(1, n_links):
				var lu: float = float(li) / float(n_links)
				var lp: Vector2 = osc.lerp(psc, lu)
				ci.draw_circle(lp, 3.8, Color(c_main.r, c_main.g, c_main.b, 0.56))
				ci.draw_circle(lp, 1.9, Color(1.0, 1.0, 1.0, 0.92))
		# Crisp glowing chain-knot star where the Soul Chain binds to the spinning 3D Scythe!
		draw_anime_star4(ci, psc, 10.5 * (1.15 if is_m else 1.0), 8.5 * (1.15 if is_m else 1.0), c_edge, 0.88, t_now * 6.5)
		return

	if is_cr:
		# EMPOWERED CRIT / CANNONBALL: Sleek Minimal Luminous Gold/Cyan Energy Streak + Delicate Halo Ring (ZERO harsh black outline!)
		var c_body := Color(0.36, 0.94, 1.0) if is_m else Color(1.0, 0.72, 0.32)
		var c_rib  := Color(0.74, 0.99, 1.0) if is_m else Color(1.0, 0.95, 0.64)
		var tail_len: float = 42.0 if pkind == "cannonball_proj" else 34.0
		var tail_st := psc - v_s * tail_len
		ci.draw_line(tail_st, psc + v_s * 6.0, Color(c_body.r, c_body.g, c_body.b, 0.32), 11.0, true)
		ci.draw_line(tail_st.lerp(psc, 0.22), psc + v_s * 7.0, Color(c_rib.r, c_rib.g, c_rib.b, 0.78), 4.8, true)
		ci.draw_line(tail_st.lerp(psc, 0.42), psc + v_s * 6.0, Color(1.0, 1.0, 1.0, 0.96), 2.2, true)
		# Delicate spiraling light wisp
		var hel_pts := PackedVector2Array()
		for hi in range(11):
			var hu: float = float(hi) / 10.0
			var wave: float = sin(hu * TAU * 1.5 - t_now * 26.0) * (7.8 * (0.35 + hu * 0.65))
			hel_pts.append(tail_st.lerp(psc, hu) + perp * wave)
		ci.draw_polyline(hel_pts, Color(c_rib.r, c_rib.g, c_rib.b, 0.68), 2.0, true)
		# Subtle slender Mach light ring
		var ring_c := psc - v_s * 14.0
		var m_pts := PackedVector2Array()
		for mi in range(15):
			var ma: float = float(mi) / 14.0 * TAU
			m_pts.append(ring_c + v_s * (cos(ma) * 3.8) + perp * (sin(ma) * 11.5))
		ci.draw_polyline(m_pts, Color(c_body.r, c_body.g, c_body.b, 0.36), 4.0, true)
		ci.draw_polyline(m_pts, Color(1.0, 0.98, 0.88, 0.84), 1.6, true)
		draw_anime_star4(ci, psc + v_s * 3.0, 11.0, 9.0, c_rib, 0.90)
		return

	if pkind == "orb":
		# Minimal Luminous Curved Arcane Comet Orb (soft glow halo + crisp white core!)
		var curve_s: float = -1.0 if step_i == 1 else (1.0 if step_i == 2 else 0.0)
		var o_pts := PackedVector2Array()
		for oi in range(8):
			var ou: float = float(oi) / 7.0
			var bend: float = sin(ou * PI) * 6.5 * curve_s
			o_pts.append((psc - v_s * 24.0).lerp(psc, ou) + perp * bend)
		ci.draw_polyline(o_pts, Color(pcol.r, pcol.g, pcol.b, 0.30), 9.0 if step_i == 3 else 6.8, true)
		ci.draw_polyline(o_pts, Color(pcol.r, pcol.g, pcol.b, 0.72), 4.2 if step_i == 3 else 3.0, true)
		ci.draw_polyline(o_pts, Color(1.0, 1.0, 1.0, 0.88), 1.6, true)
		var r_orb: float = 6.8 if step_i == 3 else 5.2
		_draw_soft_anime_light_orb(ci, psc, r_orb, pcol, 0.92, step_i == 3, t_now * 3.5)
		return

	if is_m:
		# Plasma Trooper Mech Normal Shot: Sleek Luminous Cyan Energy Dart!
		var tail_p := psc - v_s * 28.0
		ci.draw_line(tail_p, psc + v_s * 5.0, Color(0.28, 0.94, 1.0, 0.28), 8.0, true)
		ci.draw_line(tail_p, psc + v_s * 5.0, Color(0.42, 0.98, 1.0, 0.82), 3.2, true)
		ci.draw_line(tail_p.lerp(psc, 0.40), psc + v_s * 6.0, Color.WHITE, 1.6, true)
		return

	# Human Steam Rifle Normal Bullet: Sleek Clean White-Gold High-Velocity Tracer!
	var tail_b := psc - v_s * 24.0
	ci.draw_line(tail_b, psc + v_s * 5.0, Color(1.0, 0.84, 0.44, 0.28), 6.5, true)
	ci.draw_line(tail_b, psc + v_s * 5.0, Color(1.0, 0.92, 0.62, 0.82), 2.8, true)
	ci.draw_line(tail_b.lerp(psc, 0.45), psc + v_s * 6.0, Color.WHITE, 1.4, true)


# ==============================================================================
# SHEET 4: ANIME STEP DUST, DASH WIND & 5 DIEGETIC STATUS EFFECTS
# ==============================================================================

static func draw_unit_anime_statuses(_ci: CanvasItem, _cam: Camera3D, _u: Dictionary, _t_now: float, _crowd_heavy: bool) -> void:
	## All 5 status effects (Stun Stars, Slow Frost Crystals, Poison Bubbles, Cracked Armor Shield, Taunt `!`, and Shield Dome)
	## are now rendered as true depth-tested 3D indicators in `anime_skill_vfx_3d.gd` & `iron_crypt_main.gd` (zero duplicate 2D overlap!).
	return


static func draw_step_dust(ci: CanvasItem, cam: Camera3D, u: Dictionary, t_now: float) -> void:
	## Sheet 4 Top-Left: Subtle Cream Anime Cel-Shaded Footstep Dust Puffs while running!
	if not bool(u.get("alive", false)) or not bool(u.get("is_moving", false)):
		return
	var upos: Vector2 = u["pos"] as Vector2
	var fang: float = float(u.get("facing", 0.0))
	var back_d := -Vector2(cos(fang), sin(fang))
	var perp_d := Vector2(-back_d.y, back_d.x)
	for di in range(2):
		var cyc: float = fmod(t_now * 3.4 + float(di) * 0.5, 1.0)
		var dp2: Vector2 = upos + back_d * (0.30 + cyc * 0.55) + perp_d * ((0.18 if di == 0 else -0.18))
		var dp3 := _s3(dp2, 0.08 + cyc * 0.14)
		if cam.is_position_behind(dp3):
			continue
		var dsp := cam.unproject_position(dp3)
		var al: float = (1.0 - cyc) * 0.72
		var dr: float = (5.5 + cyc * 4.5) * (1.0 - cyc * 0.35)
		ci.draw_circle(dsp, dr + 1.4, Color(0.18, 0.16, 0.14, al * 0.55))
		ci.draw_circle(dsp, dr, Color(0.95, 0.91, 0.82, al))


# ==============================================================================
# SHEET 5: PRIEST EMERALD-GOLD SACRED HEALING CIRCLE & ANIME 2-STAGE CHARGE RING
# ==============================================================================

static func draw_priest_heal_zone(ci: CanvasItem, cam: Camera3D, pos: Vector2, radius: float, t_now: float) -> void:
	## Sheet 5 Top-Left: Luminous Emerald-Gold Dual-Layer Sacred Magic Circle + Rising Blessing Ribbons & Petals!
	var r_out := _proj_ring(cam, pos, radius, 34, 0.07)
	var r_in := _proj_ring(cam, pos, radius * 0.66, 26, 0.07)
	var tri1 := _proj_poly_n(cam, pos, radius * 0.92, 3, t_now * 0.72, 0.08)
	var tri2 := _proj_poly_n(cam, pos, radius * 0.92, 3, t_now * 0.72 + PI, 0.08)
	if r_out.size() >= 4:
		ci.draw_colored_polygon(r_out, Color(0.18, 0.94, 0.54, 0.16))
		ci.draw_polyline(r_out, Color(0.04, 0.12, 0.08, 0.80), 5.0, true)
		ci.draw_polyline(r_out, Color(0.32, 1.0, 0.64, 0.92), 2.5, true)
	if r_in.size() >= 4:
		ci.draw_polyline(r_in, Color(1.0, 0.90, 0.42, 0.88), 2.0, true)
	for tr in [tri1, tri2]:
		if tr.size() >= 4:
			ci.draw_polyline(tr, Color(1.0, 0.92, 0.48, 0.72), 1.6, true)
	# Ascending Emerald-Gold Healing Light Motes!
	for pi in range(5):
		var cyc: float = fmod(t_now * 0.95 + float(pi) * 0.20, 1.0)
		var pa: float = t_now * 1.4 + float(pi) * (TAU / 5.0)
		var pr_d: float = radius * (0.45 + 0.35 * sin(float(pi) * 2.1))
		var p3 := _s3(pos + Vector2(cos(pa), sin(pa)) * pr_d, 0.15 + cyc * 1.65)
		if not cam.is_position_behind(p3):
			var al_p: float = sin(cyc * PI)
			var pcol: Color = Color(1.0, 0.92, 0.44) if (pi % 2 == 0) else Color(0.36, 1.0, 0.66)
			draw_anime_star4(ci, cam.unproject_position(p3), 6.2, 6.2, pcol, al_p * 0.92)


static func draw_anime_charge_ring(ci: CanvasItem, cam: Camera3D, hpos: Vector2, charge_r: float, t_now: float) -> void:
	## Sheet 5 Top-Right: Stage-1 Gold Rune Ring -> Stage-2 Blazing Swirling Wind Overcharge Ring + `✦` Glint!
	if charge_r <= 0.02:
		return
	var is_s2: bool = (charge_r >= 0.96)
	var is_s1: bool = (charge_r >= 0.48)
	var c_col: Color = Color(1.0, 0.62, 0.14) if is_s2 else (Color(1.0, 0.88, 0.26) if is_s1 else Color(0.38, 0.94, 1.0))
	var r_ch: float = lerpf(1.25, 0.76, minf(1.0, charge_r))
	var ring_c := _proj_ring(cam, hpos, r_ch, 28, 0.10)
	if ring_c.size() >= 4:
		ci.draw_polyline(ring_c, Color(0.05, 0.04, 0.02, 0.82), 5.6 if is_s2 else 4.2, true)
		ci.draw_polyline(ring_c, Color(c_col.r, c_col.g, c_col.b, 0.95), 3.0 if is_s2 else 2.2, true)
	if is_s1:
		# Swirling inward wind ribbons signaling Stage 1 / Stage 2 charge!
		var arms: int = 3 if is_s2 else 2
		for ai in range(arms):
			var a0: float = t_now * (5.2 if is_s2 else 3.2) + float(ai) * (TAU / float(arms))
			draw_tapered_arc_ribbon(ci, cam, hpos, r_ch + 0.16, a0, a0 + 1.35, 0.16 if is_s2 else 0.11, 0.12, c_col, Color(1.0, 0.98, 0.80), 0.92, 10)
	if is_s2:
		var g_p3 := _s3(hpos, 0.96)
		if not cam.is_position_behind(g_p3):
			var pulse_s: float = 19.0 + 5.0 * sin(t_now * 16.0)
			draw_anime_star4(ci, cam.unproject_position(g_p3), pulse_s, pulse_s, Color(1.0, 0.92, 0.34), 0.98)
