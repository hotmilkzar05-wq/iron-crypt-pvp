class_name GothicCombatOverlay
extends RefCounted
## IRON CRYPT — Exact 1:1 Combat Lab Visual Overlay + Giant Non-Overlapping Warp Portal Titles!

const IconAtlas := preload("res://scripts/ui/item_icon_atlas.gd")
const SkillIcons := preload("res://scripts/ui/skill_icon_atlas.gd")
const MechReg := preload("res://scripts/data/mech_registry.gd")
const AnimeVfx := preload("res://scripts/view_3d/anime_vfx_drawer.gd")
const Landmarks := preload("res://scripts/view_3d/gothic_hub_landmarks.gd")

const SIM_OFFSET := Vector2(52.0, 52.0)

static var _plump_dmg_font: FontVariation = null


static func _get_plump_dmg_font(base_f: Font) -> Font:
	if _plump_dmg_font == null:
		_plump_dmg_font = FontVariation.new()
		_plump_dmg_font.base_font = base_f
		_plump_dmg_font.variation_embolden = 0.62
		_plump_dmg_font.spacing_glyph = 1
	return _plump_dmg_font


static func sim_to_3d(p2: Vector2, y: float = 0.0) -> Vector3:
	return Vector3(p2.x - SIM_OFFSET.x, y, p2.y - SIM_OFFSET.y)


static func world_to_sim(p3: Vector3) -> Vector2:
	return Vector2(p3.x + SIM_OFFSET.x, p3.z + SIM_OFFSET.y)


static func _draw_silky_border(ci: CanvasItem, pts: PackedVector2Array, col_main: Color, glow_w: float = 6.2, core_w: float = 2.0) -> void:
	if pts.size() < 2:
		return
	ci.draw_polyline(pts, Color(col_main.r, col_main.g, col_main.b, col_main.a * 0.24), glow_w, true)
	ci.draw_polyline(pts, col_main, core_w, true)
	ci.draw_polyline(pts, Color(1.0, 0.99, 0.92, col_main.a * 0.45), maxf(1.0, core_w * 0.50), true)


static func _proj_ring(cam: Camera3D, center_sim: Vector2, radius: float, segs: int = 36, y: float = 0.08) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(segs + 1):
		var a: float = float(i) / float(segs) * TAU
		var wp := sim_to_3d(center_sim + Vector2(cos(a) * radius, sin(a) * radius), y)
		if not cam.is_position_behind(wp):
			pts.append(cam.unproject_position(wp))
	return pts


static func _proj_cone(cam: Camera3D, origin_sim: Vector2, dir_2d: Vector2, radius: float, half_arc: float, segs: int = 20, y: float = 0.08) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var base_a: float = dir_2d.angle()
	var o3 := sim_to_3d(origin_sim, y)
	if not cam.is_position_behind(o3):
		pts.append(cam.unproject_position(o3))
	for i in range(segs + 1):
		var a: float = lerpf(base_a - half_arc, base_a + half_arc, float(i) / float(segs))
		var wp := sim_to_3d(origin_sim + Vector2(cos(a) * radius, sin(a) * radius), y)
		if not cam.is_position_behind(wp):
			pts.append(cam.unproject_position(wp))
	if pts.size() >= 3:
		pts.append(pts[0])
	return pts


static func _proj_arc(cam: Camera3D, center_sim: Vector2, radius: float, a0: float, a1: float, segs: int = 18, y: float = 0.48) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(segs + 1):
		var a: float = lerpf(a0, a1, float(i) / float(segs))
		var wp := sim_to_3d(center_sim + Vector2(cos(a) * radius, sin(a) * radius), y)
		if not cam.is_position_behind(wp):
			pts.append(cam.unproject_position(wp))
	return pts


static func _proj_box(cam: Camera3D, org: Vector2, tgt: Vector2, dir: Vector2, half_w: float, y: float = 0.08) -> PackedVector2Array:
	var perp := Vector2(-dir.y, dir.x) * half_w
	var c0 := sim_to_3d(org + perp, y)
	var c1 := sim_to_3d(tgt + perp, y)
	var c2 := sim_to_3d(tgt - perp, y)
	var c3 := sim_to_3d(org - perp, y)
	if cam.is_position_behind(c0) and cam.is_position_behind(c1):
		return PackedVector2Array()
	return PackedVector2Array([
		cam.unproject_position(c0), cam.unproject_position(c1),
		cam.unproject_position(c2), cam.unproject_position(c3), cam.unproject_position(c0)
	])


static func _draw_rov_hp_shield_bar(ci: CanvasItem, r: Rect2, hp_v: float, max_hp_v: float, shield_v: float, hp_col: Color, segs: int = 4) -> void:
	## Arena of Valor (RoV) Style HP + White Appended Shield Bar with crisp MOBA scale ticks!
	var mh: float = maxf(1.0, max_hp_v)
	var hp_c: float = clampf(hp_v, 0.0, mh)
	var sh_c: float = maxf(0.0, shield_v)
	var denom: float = maxf(mh, hp_c + sh_c)
	var hp_w: float = r.size.x * clampf(hp_c / denom, 0.0, 1.0)
	var sh_w: float = r.size.x * clampf(sh_c / denom, 0.0, maxf(0.0, 1.0 - hp_c / denom))

	# Outer dark frame
	ci.draw_rect(Rect2(r.position - Vector2(1.0, 1.0), r.size + Vector2(2.0, 2.0)), Color(0.04, 0.05, 0.08, 0.94))
	# HP Fill
	if hp_w > 0.5:
		ci.draw_rect(Rect2(r.position, Vector2(hp_w, r.size.y)), hp_col)
		ci.draw_rect(Rect2(r.position, Vector2(hp_w, maxf(1.0, r.size.y * 0.34))), Color(1.0, 1.0, 1.0, 0.20))
	# RoV Bright White Shield Fill appended seamlessly at right edge of HP!
	if sh_w > 0.5:
		var sx: float = r.position.x + hp_w
		ci.draw_rect(Rect2(Vector2(sx, r.position.y), Vector2(sh_w, r.size.y)), Color(0.95, 0.98, 1.0, 0.98))
		ci.draw_line(Vector2(sx, r.position.y), Vector2(sx, r.position.y + r.size.y), Color(0.18, 0.24, 0.34, 0.85), 1.0)
	# Crisp MOBA scale tick lines
	if segs > 1 and r.size.x >= 36.0:
		for i in range(1, segs):
			var tx: float = r.position.x + r.size.x * (float(i) / float(segs))
			ci.draw_line(Vector2(tx, r.position.y), Vector2(tx, r.position.y + r.size.y * 0.68), Color(0.04, 0.05, 0.08, 0.55), 1.0)


static func _draw_speed_boost_fx(_ci: CanvasItem, _cam: Camera3D, _sim, _u: Dictionary, _t_now: float) -> void:
	## Speed-boost wind ribbons are rendered in TRUE depth-tested 3D (`_boot_speed_lines_3d` in iron_crypt_main.gd)
	## so they NEVER clip/overlap on top of the 3D Hero and automatically elevate on bridges, walls & plateaus!
	return


static func _draw_player_foot_hud(ci: CanvasItem, cam: Camera3D, font: Font, u: Dictionary, is_local: bool, is_enemy: bool, t_now: float, gvg_overhead: bool = false, gvg_team_col: String = "", is_spectator_view: bool = false) -> void:
	## Ragnarok Online Style:
	## - HP + White Shield + Mech Bar sits cleanly UNDER FEET (Self=Green, Allies=Blue, Enemies=ALWAYS Red!)
	## - BIG Overhead Nameplate (15px) + Glowing 5-Pointed Vector Gold Star (★) for Real Human Players sits ABOVE HEAD!
	if not bool(u.get("alive", true)):
		return
	var in_mech: bool = float(u.get("mech_active_t", 0.0)) > 0.0
	var elev_u: float = float(u.get("elev_y", 0.0))
	var foot_p3: Vector3 = sim_to_3d(u["pos"] as Vector2, elev_u)
	if cam.is_position_behind(foot_p3):
		return
	var foot_sp: Vector2 = cam.unproject_position(foot_p3)
	var head_y_off: float = 1.48 if in_mech else 1.24
	var head_p3: Vector3 = sim_to_3d(u["pos"] as Vector2, elev_u + head_y_off)
	var head_sp: Vector2 = cam.unproject_position(head_p3) if not cam.is_position_behind(head_p3) else (foot_sp + Vector2(0.0, -56.0))

	var bw: float = 68.0 if in_mech else (58.0 if gvg_overhead else 56.0)
	var bx: float = foot_sp.x - bw * 0.5
	var by: float = foot_sp.y + 10.0

	# 1. RoV/RO Under-Feet HP + White Shield Bar:
	#    Self = Bright Emerald Green | Your Team = Bright Blue | Opponents = ALWAYS Blazing Red!
	#    (Spectator Bot-vs-Bot view shows Blue side vs Red side so both teams read clearly.)
	var hp_col: Color = Color(1.00, 0.18, 0.20) if is_enemy else (Color(0.24, 0.96, 0.48) if is_local else Color(0.18, 0.72, 1.00))
	if gvg_overhead and is_spectator_view:
		hp_col = Color(1.00, 0.18, 0.20) if gvg_team_col == "red" else Color(0.18, 0.72, 1.00)
	_draw_rov_hp_shield_bar(
		ci, Rect2(bx, by, bw, 7.0 if gvg_overhead else 6.0),
		float(u.get("hp", 1)), float(u.get("max_hp", 1)), float(u.get("shield", 0.0)),
		hp_col, 4
	)

	# 2. Shared Mech Bar directly attached under HP Bar (4px — visible to ALL players!)
	var my: float = by + (8.0 if gvg_overhead else 7.0)
	ci.draw_rect(Rect2(bx - 1.0, my - 1.0, bw + 2.0, 5.5), Color(0.04, 0.05, 0.09, 0.94))
	if in_mech:
		var mt: float = float(u.get("mech_active_t", 0.0))
		var mmax: float = maxf(1.0, float(u.get("mech_max_t", 10.0 if gvg_overhead else 18.0)))
		var mr: float = clampf(mt / mmax, 0.0, 1.0)
		var mdef: Dictionary = MechReg.get_mech(str(u.get("mech_id", "blade_bot")))
		var mc: Color = mdef.get("aura_col", Color(1.0, 0.74, 0.20)) as Color
		if mt < 3.0:
			var fl: float = 0.55 + 0.45 * absf(sin(t_now * 14.0))
			mc = mc.lerp(Color(1.0, 0.96, 0.72), fl)
		ci.draw_rect(Rect2(bx, my, bw * mr, 3.5), mc)
	else:
		var mg: float = clampf(float(u.get("mech_gauge", 0.0)) / 100.0, 0.0, 1.0)
		var gc: Color = Color(0.28, 0.84, 1.00)
		if mg >= 0.999:
			var gp: float = 0.65 + 0.35 * sin(t_now * 10.0)
			gc = Color(1.0, 0.84 * gp + 0.16, 0.22)
		if mg > 0.01:
			ci.draw_rect(Rect2(bx, my, bw * mg, 3.5), gc)
		# Flashing "READY!" directly under our local character when Mech [R] reaches 100%!
		if is_local and mg >= 0.999:
			var rdy_wave: float = 0.5 + 0.5 * sin(t_now * 11.5)
			var rdy_fs: int = 20 + int(round(rdy_wave * 2.0))
			var rdy_txt: String = "READY!"
			var rdy_w: float = font.get_string_size(rdy_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, rdy_fs).x
			var rdy_y: float = my + 23.0
			var rdy_col: Color = Color(1.0, 0.82, 0.16).lerp(Color(1.0, 1.0, 0.95), rdy_wave)
			rdy_col.a = 0.78 + 0.22 * rdy_wave
			ci.draw_rect(Rect2(foot_sp.x - rdy_w * 0.5 - 7.0, rdy_y - float(rdy_fs) + 1.0, rdy_w + 14.0, float(rdy_fs) + 5.0), Color(0.16, 0.10, 0.02, 0.72 * rdy_col.a))
			ci.draw_string_outline(font, Vector2(foot_sp.x - rdy_w * 0.5, rdy_y), rdy_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, rdy_fs, 6, Color(0.02, 0.02, 0.05, 0.98))
			ci.draw_string(font, Vector2(foot_sp.x - rdy_w * 0.5, rdy_y), rdy_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, rdy_fs, rdy_col)

	# 3. BIG Crisp Overhead Nameplate (16px!) + Real Glowing 5-Pointed Vector Gold Star ONLY on Real Human Players!
	var is_human: bool = is_local or (not bool(u.get("is_bot", true)))
	var nm: String = str(u.get("name_th", "อัศวินของคุณ" if is_local else "พันธมิตร"))
	var name_fs: int = 16 if gvg_overhead else 14
	var nw: float = font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, name_fs).x
	var ny: float = (head_sp.y - 6.0) if gvg_overhead else (my + (38.0 if (is_local and not in_mech and float(u.get("mech_gauge", 0.0)) >= 99.9) else 17.0))
	var show_red_nm: bool = (gvg_team_col == "red") if (gvg_overhead and is_spectator_view) else is_enemy
	var nc: Color = Color(1.0, 0.95, 0.46) if is_human else (Color(1.0, 0.58, 0.56) if show_red_nm else Color(0.78, 0.94, 1.0))
	var star_pad: float = 18.0 if (gvg_overhead and is_human) else 0.0
	var pill_w: float = nw + star_pad + 16.0
	var pill_h: float = float(name_fs) + 7.0
	var pill_x: float = (head_sp.x if gvg_overhead else foot_sp.x) - pill_w * 0.5
	ci.draw_rect(Rect2(pill_x, ny - float(name_fs) - 1.0, pill_w, pill_h), Color(0.03, 0.04, 0.08, 0.86))
	if gvg_overhead and is_human:
		var sc_st := Vector2(pill_x + 11.0, ny - float(name_fs) * 0.36)
		var pts := PackedVector2Array()
		for si in range(10):
			var sa: float = -PI * 0.5 + float(si) * (PI / 5.0)
			var sr: float = 6.5 if (si % 2 == 0) else 3.0
			pts.append(sc_st + Vector2(cos(sa) * sr, sin(sa) * sr))
		ci.draw_colored_polygon(pts, Color(1.0, 0.90, 0.24, 1.0))
	ci.draw_string_outline(font, Vector2(pill_x + 8.0 + star_pad, ny), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, name_fs, 4, Color(0.01, 0.02, 0.05, 0.96))
	ci.draw_string(font, Vector2(pill_x + 8.0 + star_pad, ny), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, name_fs, nc)

	# 3B. Overhead Skill Bar on ALL Other Players & Bots whenever they cast a skill!
	if not is_local:
		var sb_t: float = float(u.get("skill_bar_t", 0.0))
		var sb_txt: String = str(u.get("skill_bar_txt", ""))
		if sb_t > 0.02 and not sb_txt.is_empty():
			var sb_max: float = maxf(0.1, float(u.get("skill_bar_max", 1.15)))
			var sb_prog: float = clampf(1.0 - (sb_t / sb_max), 0.0, 1.0)
			var sb_a: float = clampf(sb_t / 0.22, 0.0, 1.0)
			var fill_r: float = clampf(sb_prog / 0.38, 0.22, 1.0)
			var sk_fs: int = 15
			var sk_tw: float = font.get_string_size(sb_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sk_fs).x
			var sb_w: float = maxf(92.0, sk_tw + 20.0)
			var sb_h: float = 23.0
			var sb_cx: float = head_sp.x
			var sb_top: float = (ny - float(name_fs) - sb_h - 5.0) if gvg_overhead else (head_sp.y - sb_h - 6.0)
			var sb_x: float = sb_cx - sb_w * 0.5
			var fill_c: Color = Color(0.92, 0.22, 0.20, 0.88 * sb_a) if show_red_nm else Color(0.18, 0.64, 0.98, 0.86 * sb_a)
			var bd_c: Color = Color(1.0, 0.64, 0.36, 0.98 * sb_a) if show_red_nm else Color(0.58, 0.94, 1.0, 0.98 * sb_a)
			ci.draw_rect(Rect2(sb_x, sb_top, sb_w, sb_h), Color(0.03, 0.04, 0.09, 0.94 * sb_a))
			ci.draw_rect(Rect2(sb_x + 2.0, sb_top + 2.0, (sb_w - 4.0) * fill_r, sb_h - 4.0), fill_c)
			ci.draw_rect(Rect2(sb_x, sb_top, sb_w, sb_h), bd_c, false, 2.0)
			var sk_tx_p := Vector2(sb_cx - sk_tw * 0.5, sb_top + sb_h - 6.0)
			ci.draw_string_outline(font, sk_tx_p, sb_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sk_fs, 4, Color(0.01, 0.02, 0.05, 0.98 * sb_a))
			ci.draw_string(font, sk_tx_p, sb_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sk_fs, Color(1.0, 0.98, 0.86, sb_a))
	# 4. Zero redundant floating status text boxes in PvP/GvG (full-body status tint + 3D posture already show Slow/Stun/Vanish cleanly!)
	if not is_local and not gvg_overhead:
		_draw_unit_status_pill(ci, font, foot_sp.x, by - 18.0, u, t_now, false)


static func _draw_unit_status_pill(ci: CanvasItem, font: Font, cx: float, top_y: float, u: Dictionary, t_now: float, is_local: bool = false) -> void:
	var st_t: float = float(u.get("stun_t", 0.0))
	var sl_t: float = maxf(float(u.get("slow_t", 0.0)), float(u.get("heavy_slow_t", 0.0)))
	var van_t: float = float(u.get("buff_vanish_t", 0.0))
	var ab_t: float = float(u.get("armor_break_t", 0.0))
	var txt: String = ""
	var bg_col := Color(0.10, 0.06, 0.02, 0.90)
	var bd_col := Color(1.00, 0.84, 0.22)
	var txt_col := Color(1.00, 0.96, 0.70)
	var ratio: float = 0.0
	if st_t > 0.04:
		txt = "⚡ สตั๊น! %.1f" % st_t
		var fl: float = 0.78 + 0.22 * absf(sin(t_now * 16.0))
		bg_col = Color(0.24, 0.12, 0.02, 0.92)
		bd_col = Color(1.00, 0.82 * fl + 0.14, 0.18)
		txt_col = Color(1.00, 0.95, 0.42)
		ratio = clampf(st_t / 1.2, 0.0, 1.0)
	elif ab_t > 0.04:
		txt = "💥 เกราะแตก"
		bg_col = Color(0.26, 0.05, 0.05, 0.90)
		bd_col = Color(1.00, 0.44, 0.22)
		txt_col = Color(1.00, 0.82, 0.66)
		ratio = clampf(ab_t / 5.0, 0.0, 1.0)
	elif sl_t > 0.04:
		txt = "❄ สโลว์"
		bg_col = Color(0.04, 0.14, 0.24, 0.88)
		bd_col = Color(0.36, 0.90, 1.00)
		txt_col = Color(0.76, 0.97, 1.00)
		ratio = clampf(sl_t / 1.8, 0.0, 1.0)
	elif van_t > 0.04:
		txt = "👻 หายตัว"
		bg_col = Color(0.14, 0.05, 0.24, 0.88)
		bd_col = Color(0.78, 0.44, 1.00)
		txt_col = Color(0.92, 0.82, 1.00)
		ratio = clampf(van_t / 2.0, 0.0, 1.0)
	else:
		return
	var fs: int = 12 if (is_local or st_t > 0.04) else 10
	var tw: float = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var pw: float = maxf(54.0, tw + 12.0)
	var ph: float = float(fs) + 8.0
	var rx: float = cx - pw * 0.5
	var ry: float = top_y - ph * 0.5
	ci.draw_rect(Rect2(rx, ry, pw, ph), bg_col)
	ci.draw_rect(Rect2(rx, ry, pw, ph), bd_col, false, 1.8)
	# Crisp bottom countdown progress bar!
	ci.draw_rect(Rect2(rx + 2.0, ry + ph - 3.5, (pw - 4.0) * ratio, 2.5), bd_col)
	ci.draw_string(font, Vector2(cx - tw * 0.5, ry + ph - 6.5), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, txt_col)


static func _draw_ground_click_markers(ci: CanvasItem, cam: Camera3D, g: Node3D, hpos: Vector2, t_now: float) -> void:
	## Crisp Ground Click / Tap Feedback (Walking Destination Ring + Animated Click Ripples & Pin Arrows!)
	var h_ey_clk: float = float(g.sim.hero.get("elev_y", 0.0))
	var mv_tgt: Vector2 = g.sim.hero.get("move_target", Vector2(-1.0, -1.0)) as Vector2
	if mv_tgt.x >= 0.0 and mv_tgt.distance_to(hpos) > 0.35:
		var mv_ey: float = Landmarks.sample_surface_y_sim(mv_tgt, h_ey_clk)
		var pulse_r: float = 0.42 + 0.08 * sin(t_now * 7.5)
		var pts_dst := _proj_ring(cam, mv_tgt, pulse_r, 24, mv_ey + 0.06)
		_draw_silky_border(ci, pts_dst, Color(0.32, 0.96, 0.72, 0.78), 4.5, 1.8)
		var p3_d: Vector3 = sim_to_3d(mv_tgt, mv_ey + 0.06)
		if not cam.is_position_behind(p3_d):
			var sp_d: Vector2 = cam.unproject_position(p3_d)
			ci.draw_circle(sp_d, 3.2, Color(0.45, 1.0, 0.82, 0.90))

	if not ("ground_click_markers" in g):
		return
	for cm in g.ground_click_markers:
		var lf: float = float(cm.get("life", 0.0))
		var ml: float = maxf(0.05, float(cm.get("max_life", 0.55)))
		var prog: float = clampf(1.0 - lf / ml, 0.0, 1.0)
		var al: float = clampf(1.0 - prog, 0.0, 1.0)
		var cpos: Vector2 = cm["pos"] as Vector2
		var c_ey: float = Landmarks.sample_surface_y_sim(cpos, h_ey_clk)
		var col: Color = cm.get("col", Color(0.34, 0.98, 0.74)) as Color
		var is_walk: bool = str(cm.get("kind", "walk")) == "walk"

		# Expanding outer ring + shrinking inner target ring
		var r_out: float = lerpf(0.22, 0.88 if is_walk else 0.72, prog)
		var r_in: float = lerpf(0.54, 0.14, prog)
		var pts_o := _proj_ring(cam, cpos, r_out, 24, c_ey + 0.07)
		var pts_i := _proj_ring(cam, cpos, r_in, 20, c_ey + 0.07)
		_draw_silky_border(ci, pts_o, Color(col.r, col.g, col.b, al * 0.88), 5.0, 2.0)
		if pts_i.size() >= 2:
			ci.draw_polyline(pts_i, Color(1.0, 0.98, 0.85, al * 0.75), 1.5, true)

		# Bouncing downward pin arrow right onto the exact clicked ground point!
		var p3: Vector3 = sim_to_3d(cpos, c_ey + 0.08)
		if not cam.is_position_behind(p3):
			var sp: Vector2 = cam.unproject_position(p3)
			var drop_y: float = (1.0 - prog) * 18.0
			var tip := Vector2(sp.x, sp.y - 2.0 - drop_y * 0.35)
			var tri := PackedVector2Array([
				tip,
				tip + Vector2(-6.5, -11.0),
				tip + Vector2( 6.5, -11.0),
			])
			ci.draw_colored_polygon(tri, Color(col.r, col.g, col.b, al * 0.95))
			ci.draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), Color(0.05, 0.06, 0.10, al), 1.6, true)


static func _draw_ro_crit_starburst(ci: CanvasItem, center: Vector2, rx: float, ry: float, al: float) -> void:
	## Classic Ragnarok Online jagged starburst behind Critical Hit digits (compact & GvG-safe!)
	const SPIKES: int = 8
	var outer_pts := PackedVector2Array()
	var inner_pts := PackedVector2Array()
	for i in range(SPIKES * 2):
		var a: float = float(i) / float(SPIKES * 2) * TAU - PI * 0.5
		var is_tip: bool = (i % 2 == 0)
		var sc: float = 1.0 if is_tip else 0.62
		var p := Vector2(center.x + cos(a) * rx * sc, center.y + sin(a) * ry * sc)
		outer_pts.append(p)
		inner_pts.append(Vector2(center.x + cos(a) * rx * sc * 0.72, center.y + sin(a) * ry * sc * 0.72))
	ci.draw_colored_polygon(outer_pts, Color(0.96, 0.24, 0.06, al * 0.90))
	ci.draw_colored_polygon(inner_pts, Color(1.0, 0.62, 0.12, al * 0.88))
	var border_pts := PackedVector2Array(outer_pts)
	border_pts.append(outer_pts[0])
	ci.draw_polyline(border_pts, Color(0.14, 0.03, 0.02, al * 0.94), 1.8, true)


static func _draw_target_lock(ci: CanvasItem, cam: Camera3D, font: Font, g: Node3D, _hpos: Vector2, t_now: float) -> void:
	## Ragnarok Online Pure-White Target Cursor ONLY (NO ground circle, NO dashed tether line!) + Compact Top Target Pill!
	if not g.has_method("get_locked_target_unit"):
		return
	var tgt: Dictionary = g.get_locked_target_unit()
	if tgt.is_empty() or not bool(tgt.get("alive", false)):
		return
	var tpos: Vector2 = tgt["pos"] as Vector2
	var is_auto: bool = bool(g.get("auto_lock_enabled")) and bool(g.get("_lock_was_auto"))

	# 1. Iconic Pure-White Ragnarok Floating Downward Cursor above Locked Target's head (clear on EVERY biome!)
	var is_b: bool = str(tgt.get("category", "")) == "boss"
	var head_p3: Vector3 = sim_to_3d(tpos, float(tgt.get("elev_y", 0.0)) + (1.98 if is_b else 1.44) + sin(t_now * 7.2) * 0.09)
	if not cam.is_position_behind(head_p3):
		var hsp: Vector2 = cam.unproject_position(head_p3) + Vector2(0.0, -22.0)
		# Crisp classic RO notched downward pointer (pure white fill + thick black contrast outline)
		var arrow_pts := PackedVector2Array([
			hsp + Vector2( 0.0,   0.0),  # Sharp bottom tip
			hsp + Vector2(-11.0, -14.0), # Left wing tip
			hsp + Vector2( -4.5, -12.5), # Left inner notch
			hsp + Vector2( -4.5, -22.0), # Top-left stem
			hsp + Vector2(  4.5, -22.0), # Top-right stem
			hsp + Vector2(  4.5, -12.5), # Right inner notch
			hsp + Vector2( 11.0, -14.0), # Right wing tip
		])
		var outline_pts := PackedVector2Array(arrow_pts)
		outline_pts.append(arrow_pts[0])
		# Soft drop shadow + razor-sharp pure white body + bold black outline
		var shadow_pts := PackedVector2Array()
		for pt in arrow_pts:
			shadow_pts.append(pt + Vector2(0.0, 2.0))
		ci.draw_colored_polygon(shadow_pts, Color(0.0, 0.0, 0.0, 0.45))
		ci.draw_colored_polygon(arrow_pts, Color(1.0, 1.0, 1.0, 0.99))
		ci.draw_polyline(outline_pts, Color(0.04, 0.05, 0.08, 0.98), 2.4, true)

	# 2. Compact Top-Center Target Info Pill (PvE Monsters/Bosses ONLY — in PvP/GvG every enemy already has an under-feet Red HP bar, keeping upper screen 100% open!)
	if ("_web_pvp_mode" in g and bool(g._web_pvp_mode)) or ("online_ws" in g and g.online_ws != null and bool(g.online_ws.gvg_active)):
		return
	var vp_w: float = ci.get_viewport_rect().size.x
	var fw: float = 252.0
	var fh: float = 42.0
	var fx: float = vp_w * 0.5 - fw * 0.5
	var fy: float = 54.0
	ci.draw_rect(Rect2(fx, fy, fw, fh), Color(0.05, 0.06, 0.12, 0.90))
	ci.draw_rect(Rect2(fx, fy, fw, fh), Color(0.92, 0.94, 0.98, 0.85), false, 1.8)
	var tag_s: String = "ออโต้" if is_auto else "ล็อกเป้า"
	var t_title: String = "%s · Lv.%d %s" % [tag_s, int(tgt.get("lv", 1)), str(tgt.get("name_th", "เป้าหมาย"))]
	ci.draw_string_outline(font, Vector2(fx + 10.0, fy + 16.0), t_title, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 3, Color.BLACK)
	ci.draw_string(font, Vector2(fx + 10.0, fy + 16.0), t_title, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)
	_draw_rov_hp_shield_bar(
		ci, Rect2(fx + 10.0, fy + 22.0, fw - 20.0, 13.0),
		float(tgt.get("hp", 1)), float(tgt.get("max_hp", 1)), float(tgt.get("shield", 0.0)),
		Color(0.96, 0.24, 0.28), 5
	)
	var hp_txt: String = "%d / %d" % [int(tgt.get("hp", 0)), int(tgt.get("max_hp", 1))]
	var htw: float = font.get_string_size(hp_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
	ci.draw_string_outline(font, Vector2(fx + fw * 0.5 - htw * 0.5, fy + 33.0), hp_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, 3, Color.BLACK)
	ci.draw_string(font, Vector2(fx + fw * 0.5 - htw * 0.5, fy + 33.0), hp_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color.WHITE)


static func draw_all(ci: CanvasItem, g: Node3D) -> void:
	var cam: Camera3D = g.cam
	if cam == null:
		return
	var font: Font = ThemeDB.fallback_font
	var sim = g.sim
	var t_now: float = float(g.time_acc)
	var hpos_0: Vector2 = sim.hero["pos"] as Vector2
	var hero_ey: float = float(sim.hero.get("elev_y", 0.0))
	AnimeVfx._ref_elev_y = hero_ey
	var in_mech_hero: bool = float(sim.hero.get("mech_active_t", 0.0)) > 0.0

	# 0. Exact Combat Lab 4-Point Notched Ground Facing Chevron + Perfect Dodge Counter Ready Golden Arc!
	if bool(sim.hero.get("alive", true)):
		var fang: float = float(sim.hero.get("facing", -PI * 0.5))
		var fdir := Vector2(cos(fang), sin(fang))
		var fperp := Vector2(-fdir.y, fdir.x)
		var dist_m: float = 1.02 if in_mech_hero else 0.78
		var h_elev_0: float = float(sim.hero.get("elev_y", 0.0)) + 0.08
		if float(sim.hero.get("perfect_counter_t", 0.0)) > 0.02:
			var pct_a: float = 0.65 + 0.35 * sin(t_now * 16.0)
			var c_ring := _proj_ring(cam, hpos_0, 0.96 if in_mech_hero else 0.76, 28, h_elev_0)
			if c_ring.size() >= 4:
				_draw_silky_border(ci, c_ring, Color(1.0, 0.90, 0.28, pct_a), 7.5, 2.6)
		var p_tip: Vector3 = sim_to_3d(hpos_0 + fdir * dist_m, h_elev_0)
		var p_l: Vector3 = sim_to_3d(hpos_0 + fdir * (dist_m - 0.34) + fperp * 0.24, h_elev_0)
		var p_n: Vector3 = sim_to_3d(hpos_0 + fdir * (dist_m - 0.24), h_elev_0)
		var p_r: Vector3 = sim_to_3d(hpos_0 + fdir * (dist_m - 0.34) - fperp * 0.24, h_elev_0)
		if not cam.is_position_behind(p_tip):
			var chev := PackedVector2Array([cam.unproject_position(p_tip), cam.unproject_position(p_l), cam.unproject_position(p_n), cam.unproject_position(p_r)])
			var f_col: Color = Color(0.32, 0.94, 1.0, 0.94) if g.aiming_slot >= 0 else (Color(1.0, 0.68, 0.22, 0.95) if in_mech_hero else Color(1.0, 0.88, 0.30, 0.92))
			ci.draw_colored_polygon(chev, f_col)
			ci.draw_polyline(PackedVector2Array([chev[0], chev[1], chev[2], chev[3], chev[0]]), Color(0.06, 0.06, 0.09, 0.88), 1.8, true)

	# 0B. Priest/Healer Healing Zones are now rendered as real depth-tested 3D Shaders in AnimeSkillVfx3D (`_sync_heal_zones_3d`)!

	# 1. Ground Telegraphs are now rendered in TRUE 3D Depth-Tested Shader (`AnimeSkillVfx3D._sync_telegraphs_3d`)
	#    so Characters & Monsters always stand ABOVE the warning zone (ZERO 2D overlay covering characters!) and elevate on bridges/walls!

	# 2. Skill Charge Feedback is now 100% Diegetic 3D (Weapon Glow + 4-Point Anime Star Flash + Crisp Metallic PING! — ZERO 2D charge bar!)

	# 3. 2D Bold-Line Sakuga Impact Accents (3D Skill VFX handled cleanly by AnimeSkillVfx3D with real depth!)
	#    Skip 2D CanvasLayer overlays for `remote_mirror` bots so 19 bots fighting NEVER paint 2D flashes on top of characters!
	var crowd_heavy: bool = (sim.party_allies.size() + sim.monsters.size()) > 15 or ("online_ws" in g and g.online_ws != null and g.online_ws.remote_players.size() > 10)
	for sv in sim.skill_vfx:
		if bool(sv.get("remote_mirror", false)):
			continue
		var r_v: float = clampf(float(sv["life"]) / maxf(0.01, float(sv["max_life"])), 0.0, 1.0)
		var vk: String = str(sv.get("kind", ""))
		var is_m_vfx: bool = bool(sv.get("is_mech", false))
		var vc: Color = sv.get("col", Color(1.0, 0.84, 0.30)) as Color
		vc.a = r_v
		if vk == "buff_absorb":
			var p_mb: Vector2 = sv.get("pos", hpos_0) as Vector2
			var mb_ey: float = Landmarks.sample_surface_y_sim(p_mb, hero_ey)
			var rad_mb: float = float(sv.get("radius", 3.6)) * (1.15 - r_v * 0.75)
			var mb_pts := _proj_ring(cam, p_mb, rad_mb, 36, mb_ey + 0.14)
			if mb_pts.size() >= 4:
				ci.draw_colored_polygon(mb_pts, Color(vc.r, vc.g, vc.b, r_v * 0.26))
				ci.draw_polyline(mb_pts, Color(0.04, 0.05, 0.09, r_v * 0.86), 7.0 * sqrt(r_v), true)
				ci.draw_polyline(mb_pts, vc, 4.6 * sqrt(r_v), true)
			var ab_p3 := sim_to_3d(p_mb, mb_ey + 0.72)
			if not cam.is_position_behind(ab_p3):
				AnimeVfx.draw_anime_star4(ci, cam.unproject_position(ab_p3), 24.0 * sqrt(r_v), 24.0 * sqrt(r_v), vc, r_v)
			continue
		if vk == "mech_burst":
			# 3D Dome + Ground Ring handled by AnimeSkillVfx3D; add crisp 2D peak Sakuga impact flash!
			if r_v > 0.60:
				var p_m2: Vector2 = sv.get("pos", hpos_0) as Vector2
				var mp3 := sim_to_3d(p_m2, Landmarks.sample_surface_y_sim(p_m2, hero_ey) + 0.78)
				if not cam.is_position_behind(mp3):
					AnimeVfx.draw_anime_star4(ci, cam.unproject_position(mp3), 34.0 * r_v, 24.0 * r_v, vc.lightened(0.25), r_v)
			continue
		if not sv.has("from") or not sv.has("to"):
			continue
		var from_v: Vector2 = sv["from"] as Vector2
		var to_v: Vector2 = sv["to"] as Vector2
		if vk == "muzzle_flash":
			AnimeVfx.draw_muzzle_flash(ci, cam, sv, r_v)
		elif vk == "sonic_shot":
			# 3D Rail Bolt + 3 Tilted Sonic Mach Rings handled by AnimeSkillVfx3D; draw crisp starburst right at gun muzzle!
			AnimeVfx.draw_muzzle_flash(ci, cam, {
				"from": from_v, "to": to_v, "muzzle_y": float(sv.get("muzzle_y", 0.56)),
				"col": Color(1.0, 0.90, 0.30) if not is_m_vfx else Color(0.32, 0.96, 1.0),
				"is_crit": true, "step": 3,
			}, r_v)
		elif vk in ["earth_shatter", "lightning_strike", "shockwave"]:
			# Rendered 100% cleanly in 3D by AnimeSkillVfx3D; whisper-soft subtle center flash only at peak!
			if r_v > 0.72:
				var imp3 := sim_to_3d(from_v, Landmarks.sample_surface_y_sim(from_v, hero_ey) + 0.38)
				if not cam.is_position_behind(imp3):
					var bs_i: float = sqrt(r_v) * 0.72
					AnimeVfx.draw_anime_star4(ci, cam.unproject_position(imp3), 20.0 * bs_i, 14.0 * bs_i, vc.lightened(0.30), r_v * 0.75)
		elif vk == "chain_pull":
			# 3D Soul Chain + Helical Rings handled by AnimeSkillVfx3D; crisp impact star at hook target!
			var tp3 := sim_to_3d(to_v, Landmarks.sample_surface_y_sim(to_v, hero_ey) + 0.62)
			if not cam.is_position_behind(tp3):
				AnimeVfx.draw_anime_star4(ci, cam.unproject_position(tp3), 22.0 * sqrt(r_v), 18.0 * sqrt(r_v), Color(0.45, 0.98, 1.0), r_v)
		elif vk in ["tomb_seal", "vortex", "whirlwind"]:
			# 100% Rendered in true 3D depth by AnimeSkillVfx3D (zero 2D double-draw clutter!)
			pass
		elif vk == "crit_burst":
			var cp3 := sim_to_3d(from_v, Landmarks.sample_surface_y_sim(from_v, hero_ey) + 0.68)
			if not cam.is_position_behind(cp3):
				var csp := cam.unproject_position(cp3)
				var bs_c: float = sqrt(r_v)
				AnimeVfx.draw_anime_star4(ci, csp, 28.0 * bs_c, 22.0 * bs_c, Color(1.0, 0.30, 0.14), r_v, 0.35)
				AnimeVfx.draw_anime_star4(ci, csp, 20.0 * bs_c, 20.0 * bs_c, Color(1.0, 0.92, 0.28), r_v, 1.12)
		elif vk == "staff_finisher":
			var sf_ey: float = Landmarks.sample_surface_y_sim(from_v, hero_ey)
			var sf_r: float = float(sv.get("radius", 1.25)) * (1.05 - r_v * 0.35)
			var sf_pts := _proj_ring(cam, from_v, sf_r, 24, sf_ey + 0.14)
			if sf_pts.size() >= 4:
				ci.draw_polyline(sf_pts, Color(0.05, 0.03, 0.12, r_v * 0.88), 5.0 * sqrt(r_v), true)
				ci.draw_polyline(sf_pts, vc, 2.6 * sqrt(r_v), true)
			var sfp3 := sim_to_3d(from_v, sf_ey + 0.68)
			if not cam.is_position_behind(sfp3):
				AnimeVfx.draw_anime_star4(ci, cam.unproject_position(sfp3), 20.0 * sqrt(r_v), 20.0 * sqrt(r_v), vc.lightened(0.25), r_v)

	for pr in sim.projectiles:
		AnimeVfx.draw_anime_projectile(ci, cam, pr, t_now)

	for fx in sim.slash_fx:
		if bool(fx.get("remote_mirror", false)):
			continue
		AnimeVfx.draw_anime_slash(ci, cam, fx)

	# 3B. Crisp Directional Anime Speed-Line Sparks & Diamonds (auto-reduced in >15 crowd GvG!)
	var sp_max: int = 10 if crowd_heavy else 26
	var sp_start: int = maxi(0, sim.hit_sparks.size() - sp_max)
	for spi in range(sp_start, sim.hit_sparks.size()):
		var hs: Dictionary = sim.hit_sparks[spi]
		if bool(hs.get("remote_mirror", false)):
			continue
		var hs_r: float = clampf(float(hs.get("life", 0.0)) / maxf(0.01, float(hs.get("max_life", 0.22))), 0.0, 1.0)
		var hs_p2: Vector2 = hs["pos"] as Vector2
		var hs_p3 := sim_to_3d(hs_p2, Landmarks.sample_surface_y_sim(hs_p2, hero_ey) + 0.64)
		if cam.is_position_behind(hs_p3): continue
		var hs_sc := cam.unproject_position(hs_p3)
		var hs_c: Color = hs.get("col", Color(1.0, 0.92, 0.52)) as Color
		var is_big_s: bool = bool(hs.get("big", false))
		var rays: int = 5 if (is_big_s and not crowd_heavy) else 3
		var base_ang: float = float(hs.get("ang", 0.0))
		var dist_s: float = (1.0 - hs_r) * (26.0 if is_big_s else 16.0)
		for ri in range(rays):
			var ra: float = base_ang + (float(ri) - float(rays - 1) * 0.5) * 0.55
			var rv := Vector2(cos(ra), sin(ra))
			var p1 := hs_sc + rv * (dist_s * 0.40)
			var p2 := hs_sc + rv * (dist_s + 9.0 * sqrt(hs_r))
			ci.draw_line(p1, p2, Color(0.04, 0.05, 0.09, hs_r * 0.82), 4.0 * sqrt(hs_r), true)
			ci.draw_line(p1, p2, Color(hs_c.r, hs_c.g, hs_c.b, hs_r * 0.96), 2.0 * sqrt(hs_r), true)
		if is_big_s and not crowd_heavy:
			AnimeVfx.draw_anime_diamond(ci, hs_sc + Vector2(cos(base_ang), sin(base_ang)) * (dist_s * 0.85), 4.2 * sqrt(hs_r), hs_c, hs_r)

	# 4. Ground Loot & Type-A Multicolor Glowing Buff Orbs (ZERO text label!) + Homing Absorption Arc!
	const ORB_PALETTE: Array[Color] = [
		Color(1.00, 0.50, 0.08), # Orange (Mech x2)
		Color(1.00, 0.22, 0.22), # Red (ATK)
		Color(0.28, 0.92, 1.00), # Cyan (Haste)
		Color(0.26, 0.52, 1.00), # Deep Blue (CDR)
		Color(0.86, 0.34, 0.96), # Violet-Pink (Lifesteal)
		Color(0.24, 0.96, 0.44), # Emerald (EXP)
		Color(1.00, 0.88, 0.18), # Gold (Crit)
		Color(0.88, 0.92, 0.98), # Silver-White (Armor)
	]
	for dr in sim.loot_drops:
		var dkind_s: String = str(dr.get("kind", ""))
		if dkind_s == "slot_box_jackpot":
			AnimeVfx.draw_jackpot_ground_orb(ci, cam, dr["pos"] as Vector2, t_now)
			continue
		if dkind_s == "slot_box":
			# Exact Soft Luminous Anime Light Orb matching the exact dropped buff's color!
			var orb_c_dr: Color = dr.get("col", Color(1.0, 0.84, 0.24)) as Color
			AnimeVfx.draw_ground_buff_orb(ci, cam, dr["pos"] as Vector2, orb_c_dr, t_now)
			continue
		var dr_p2: Vector2 = dr["pos"] as Vector2
		var dp: Vector3 = sim_to_3d(dr_p2, Landmarks.sample_surface_y_sim(dr_p2, hero_ey) + 0.28)
		if cam.is_position_behind(dp): continue
		var sp: Vector2 = cam.unproject_position(dp)
		var tex: Texture2D = IconAtlas.get_icon(str(dr.get("item_id", "iron_ore")))
		if tex != null:
			ci.draw_texture_rect(tex, Rect2(sp - Vector2(14, 14), Vector2(28, 28)), false)
		var ltxt: String = str(dr.get("name_th", "ไอเทมรูน"))
		var tw: float = font.get_string_size(ltxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		if not OS.has_feature("web"):
			ci.draw_string_outline(font, sp + Vector2(-tw * 0.5, 22), ltxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 3, Color.BLACK)
		ci.draw_string(font, sp + Vector2(-tw * 0.5, 22), ltxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1.0, 0.90, 0.42))

	# 4a. Homing Colored Buff Orbs arcing smoothly from pickup point straight into Hero!
	for ob in sim.buff_orbs:
		var ot: float = float(ob.get("t", 0.0))
		var odur: float = maxf(0.05, float(ob.get("dur", 0.34)))
		if ot < 0.0: continue
		var p_now: float = clampf(ot / odur, 0.0, 1.0)
		var oc: Color = ob.get("col", Color(1.0, 0.50, 0.08)) as Color
		var st_p: Vector2 = ob["start"] as Vector2
		var dir_v: Vector2 = hpos_0 - st_p
		var perp_v: Vector2 = Vector2(-dir_v.y, dir_v.x).normalized() if dir_v.length_squared() > 0.01 else Vector2(0.0, -1.0)
		var side_v: float = float(ob.get("arc_side", 1.0))
		var ctrl_p: Vector2 = st_p.lerp(hpos_0, 0.45) + perp_v * (0.95 * side_v)
		var st_ey: float = Landmarks.sample_surface_y_sim(st_p, hero_ey)
		# Draw glowing 6-segment comet trail behind the flying orb!
		var trail_pts := PackedVector2Array()
		for si in range(7):
			var st_u: float = clampf(p_now - float(6 - si) * 0.045, 0.0, 1.0)
			var q0: Vector2 = st_p.lerp(ctrl_p, st_u)
			var q1: Vector2 = ctrl_p.lerp(hpos_0, st_u)
			var pos_u: Vector2 = q0.lerp(q1, st_u)
			var y_u: float = lerpf(st_ey + 0.45, hero_ey + 0.72, st_u) + sin(st_u * PI) * 1.05
			var w3_u: Vector3 = sim_to_3d(pos_u, y_u)
			if not cam.is_position_behind(w3_u):
				trail_pts.append(cam.unproject_position(w3_u))
		if trail_pts.size() >= 2:
			ci.draw_polyline(trail_pts, Color(oc.r, oc.g, oc.b, 0.45), 9.0, true)
			ci.draw_polyline(trail_pts, Color(oc.r, oc.g, oc.b, 0.92), 4.4, true)
			ci.draw_polyline(trail_pts, Color(1.0, 1.0, 1.0, 0.88), 2.0, true)
			var head_sc: Vector2 = trail_pts[trail_pts.size() - 1]
			ci.draw_circle(head_sc, 16.0, Color(oc.r, oc.g, oc.b, 0.34))
			ci.draw_circle(head_sc, 9.5, oc)
			ci.draw_circle(head_sc, 5.2, Color.WHITE)

	# 4b. Sheet-2 Orbiting Active Buff Orbs, Sheet-4 Step Dust & 5 Diegetic Anime Statuses, Speed-Boost & RO Target Lock!
	AnimeVfx.draw_orbiting_buff_orbs(ci, cam, sim, hpos_0, in_mech_hero, t_now)
	AnimeVfx.draw_step_dust(ci, cam, sim.hero, t_now)
	AnimeVfx.draw_unit_anime_statuses(ci, cam, sim.hero, t_now, crowd_heavy)
	for al_st in sim.party_allies:
		AnimeVfx.draw_unit_anime_statuses(ci, cam, al_st, t_now, crowd_heavy)
	for m_st in sim.monsters:
		AnimeVfx.draw_unit_anime_statuses(ci, cam, m_st, t_now, crowd_heavy)
	_draw_ground_click_markers(ci, cam, g, hpos_0, t_now)
	_draw_speed_boost_fx(ci, cam, sim, sim.hero, t_now)
	for al_sp in sim.party_allies:
		_draw_speed_boost_fx(ci, cam, sim, al_sp, t_now)
	_draw_target_lock(ci, cam, font, g, hpos_0, t_now)

	# 5. RO Under-Feet HP + Shield + Mech Bar + BIG Overhead Nameplate (Enemies ALWAYS Red on ANY team!)
	var gvg_on_ov: bool = ("online_ws" in g and g.online_ws != null and bool(g.online_ws.gvg_active))
	var my_spec_ov: bool = (gvg_on_ov and bool(g.online_ws.my_spectator))
	if not my_spec_ov:
		_draw_player_foot_hud(ci, cam, font, sim.hero, true, false, t_now, gvg_on_ov, str(g.online_ws.my_team) if gvg_on_ov else "", false)
	for al in sim.party_allies:
		_draw_player_foot_hud(ci, cam, font, al, false, false, t_now)
	if "online_ws" in g and g.online_ws != null:
		var is_crowd: bool = g.online_ws.remote_players.size() > 14
		var hpos_ov: Vector2 = sim.hero["pos"] as Vector2
		# Tight Camera-Frustum AOI Cull: skip 2D foot bars & statuses for any remote fighter outside the visible camera view!
		var cam_aoi_r: float = clampf(cam.size * 1.18 + 2.4, 9.5, 22.0)
		var cam_aoi_r2: float = cam_aoi_r * cam_aoi_r
		var vp_ov: Vector2 = ci.get_viewport_rect().size
		var scr_box := Rect2(-72.0, -72.0, vp_ov.x + 144.0, vp_ov.y + 144.0)
		for rp_v in g.online_ws.remote_players.values():
			if rp_v is Dictionary:
				var rp_d: Dictionary = rp_v as Dictionary
				if not bool(rp_d.get("alive", true)):
					continue
				var rp_p2: Vector2 = rp_d["pos"] as Vector2
				if not my_spec_ov and hpos_ov.distance_squared_to(rp_p2) > cam_aoi_r2:
					continue
				var rp_w3: Vector3 = sim_to_3d(rp_p2, float(rp_d.get("elev_y", 0.0)))
				if cam.is_position_behind(rp_w3) or not scr_box.has_point(cam.unproject_position(rp_w3)):
					continue
				var is_en_r: bool = g.online_ws.is_remote_enemy(rp_d)
				AnimeVfx.draw_unit_anime_statuses(ci, cam, rp_d, t_now, is_crowd)
				_draw_player_foot_hud(ci, cam, font, rp_d, false, is_en_r, t_now, gvg_on_ov, str(rp_d.get("gvg_team", "")) if gvg_on_ov else "", my_spec_ov)

	# 6. Monsters & Bosses Overhead Names + Slim RoV HP/Shield Bars (hidden during Online GvG 20v20!)
	var hide_pve_mobs: bool = ("online_ws" in g and g.online_ws != null and bool(g.online_ws.gvg_active))
	for m in ([] if hide_pve_mobs else sim.monsters):
		if not bool(m.get("alive", false)): continue
		var is_b: bool = str(m.get("category", "")) == "boss"
		var mp: Vector3 = sim_to_3d(m["pos"] as Vector2, float(m.get("elev_y", 0.0)) + (1.62 if is_b else 1.08))
		if cam.is_position_behind(mp): continue
		var sp: Vector2 = cam.unproject_position(mp)
		var bw: float = 76.0 if is_b else 52.0
		var bh: float = 6.0 if is_b else 5.0
		var nm: String = "Lv.%d %s" % [int(m.get("lv", 1)), str(m.get("name_th", ""))]
		var nw: float = font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		if not OS.has_feature("web"):
			ci.draw_string_outline(font, Vector2(sp.x - nw * 0.5, sp.y - 6), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 3, Color.BLACK)
		else:
			ci.draw_rect(Rect2(sp.x - nw * 0.5 - 3.0, sp.y - 16.0, nw + 6.0, 12.0), Color(0.02, 0.03, 0.06, 0.52))
		ci.draw_string(font, Vector2(sp.x - nw * 0.5, sp.y - 6), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1.0, 0.88, 0.88))
		_draw_unit_status_pill(ci, font, sp.x, sp.y - 24.0, m, t_now, false)
		_draw_rov_hp_shield_bar(
			ci, Rect2(sp.x - bw * 0.5, sp.y - 1.0, bw, bh),
			float(m["hp"]), float(m["max_hp"]), float(m.get("shield", 0.0)),
			Color(0.96, 0.22, 0.26), 4 if is_b else 2
		)
		# Golden Posture / Break Gauge Bar for Tank, Elite & Boss Monsters!
		var stag_max: float = float(m.get("stagger_max", 0.0))
		if stag_max > 0.5:
			var sy_b: float = sp.y + bh + 1.0
			var bx_s: float = sp.x - bw * 0.5
			ci.draw_rect(Rect2(bx_s - 1.0, sy_b - 1.0, bw + 2.0, 5.0), Color(0.04, 0.04, 0.07, 0.92))
			var brk_t: float = float(m.get("broken_t", 0.0))
			if brk_t > 0.02:
				var fl_b: float = 0.55 + 0.45 * absf(sin(t_now * 16.0))
				ci.draw_rect(Rect2(bx_s, sy_b, bw * clampf(brk_t / 3.2, 0.0, 1.0), 3.0), Color(1.0, 0.44 * fl_b + 0.14, 0.12, 0.98))
				var b_lbl: String = "💥 BREAK!"
				var blw: float = font.get_string_size(b_lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
				ci.draw_string_outline(font, Vector2(sp.x - blw * 0.5, sy_b + 12.0), b_lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, 3, Color.BLACK)
				ci.draw_string(font, Vector2(sp.x - blw * 0.5, sy_b + 12.0), b_lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1.0, 0.88, 0.26))
			else:
				var st_r: float = clampf(float(m.get("stagger_hp", stag_max)) / stag_max, 0.0, 1.0)
				ci.draw_rect(Rect2(bx_s, sy_b, bw * st_r, 3.0), Color(1.0, 0.84, 0.24, 0.95))

	# 7. HUGE CRISP WARP PORTAL BANNERS (Town Hub ONLY — hidden cleanly while fighting/spectating inside GvG Arena!)
	var hero_w3: Vector3 = sim_to_3d(hpos_0, 0.0)
	for pt in ([] if gvg_on_ov else g.warp_portals):
		var wp3: Vector3 = pt["world_pos"] as Vector3
		var sign_p3 := wp3 + Vector3(0.0, 2.85, 0.0)
		if cam.is_position_behind(sign_p3):
			continue
		var dist_h: float = Vector2(hero_w3.x, hero_w3.z).distance_to(Vector2(wp3.x, wp3.z))
		if dist_h > 26.0 and not g.gm_mode:
			continue
		var sp: Vector2 = cam.unproject_position(sign_p3)
		var vp_sz: Vector2 = ci.get_viewport_rect().size
		if not Rect2(-40.0, 30.0, vp_sz.x + 80.0, vp_sz.y - 150.0).has_point(sp):
			continue
		var pcol: Color = pt["col"] as Color
		var title_s: String = str(pt["title_th"])
		var sub_s: String = ("[กด E หรือเดินเข้าวาป!] " if dist_h <= 3.3 else "") + str(pt["sub_th"])
		var fs_t: int = 19 if dist_h <= 7.5 else 16
		var tw_t: float = font.get_string_size(title_s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_t).x
		var tw_s: float = font.get_string_size(sub_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		var box_w: float = maxf(tw_t, tw_s) + 24.0
		var box_h: float = 46.0
		var bx: float = clampf(sp.x - box_w * 0.5, 12.0, vp_sz.x - box_w - 12.0)
		var by: float = clampf(sp.y - box_h * 0.5, 88.0, vp_sz.y - 196.0)
		var cx_b: float = bx + box_w * 0.5
		ci.draw_rect(Rect2(bx, by, box_w, box_h), Color(0.04, 0.05, 0.10, 0.88))
		ci.draw_rect(Rect2(bx, by, box_w, box_h), pcol.lightened(0.25 if dist_h <= 3.3 else 0.0), false, 2.4 if dist_h <= 3.3 else 1.6)
		ci.draw_string_outline(font, Vector2(cx_b - tw_t * 0.5, by + 21), title_s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_t, 4, Color.BLACK)
		ci.draw_string(font, Vector2(cx_b - tw_t * 0.5, by + 21), title_s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_t, pcol.lightened(0.32))
		ci.draw_string_outline(font, Vector2(cx_b - tw_s * 0.5, by + 39), sub_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 3, Color.BLACK)
		ci.draw_string(font, Vector2(cx_b - tw_s * 0.5, by + 39), sub_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1.0, 0.96, 0.68) if dist_h <= 3.3 else Color(0.84, 0.88, 0.96))

	# 8. BIG High-Contrast Battlefield Damage & Heal Numbers (PvP/GvG Mode = 100% VIVID RED Damage + Emerald Green Heals!)
	var is_pvp_red_mode: bool = ("_web_pvp_mode" in g and bool(g._web_pvp_mode)) or gvg_on_ov
	var dmg_font: Font = _get_plump_dmg_font(font)
	var dn_total: int = sim.damage_numbers.size()
	var dn_start: int = maxi(0, dn_total - 30)
	for di in range(dn_start, dn_total):
		var dn: Dictionary = sim.damage_numbers[di]
		var life_f: float = float(dn.get("life", 0.5))
		var max_l: float = maxf(0.1, float(dn.get("max_life", 0.62)))
		var prog: float = clampf(1.0 - life_f / max_l, 0.0, 1.0)
		var dn_p2: Vector2 = dn["pos"] as Vector2
		var dp: Vector3 = sim_to_3d(dn_p2, Landmarks.sample_surface_y_sim(dn_p2, hero_ey) + 0.95)
		if cam.is_position_behind(dp): continue
		var base_sp: Vector2 = cam.unproject_position(dp)
		var kind_s: String = str(dn.get("kind", "crit" if bool(dn.get("is_crit", false)) else "normal"))
		var is_exec_n: bool = (kind_s == "execute")
		var is_cnt_n: bool = (kind_s == "counter")
		var is_brk_n: bool = (kind_s == "break")
		var is_crit_n: bool = (kind_s == "crit") or is_exec_n or is_cnt_n
		var is_sub_n: bool = (kind_s == "multi_sub")
		var is_total_n: bool = (kind_s == "total")
		var is_heal_n: bool = (kind_s == "heal")
		var is_gold_n: bool = (kind_s == "gold")
		var is_taken_n: bool = (kind_s == "taken" or kind_s == "enemy_hit")
		var is_miss_n: bool = (kind_s == "miss")
		var is_ally_n: bool = (kind_s == "ally" or kind_s == "pvp_remote") or bool(dn.get("small", false))
		var stack_i: int = maxi(1, int(dn.get("stack_idx", 1)))

		var arc_side: float = float(dn.get("arc_side", 1.0 if (di % 2 == 0) else -1.0))
		var arc_spread: float = float(dn.get("arc_spread", 38.0))
		var arc_h: float = float(dn.get("arc_height", 66.0 if is_total_n else (30.0 if is_sub_n else (80.0 if is_brk_n else (62.0 if is_crit_n else (42.0 if (is_heal_n or is_gold_n or is_miss_n) else 46.0))))))
		var off_x: float = 0.0
		var off_y: float = 0.0
		if is_sub_n:
			off_x = arc_side * (16.0 + arc_spread * prog)
			off_y = -14.0 - 26.0 * prog
		elif is_total_n:
			var rise_t: float = 1.0 - pow(1.0 - prog, 2.2)
			var step_lift: float = float(mini(stack_i - 1, 3)) * 10.0
			off_x = 0.0
			off_y = -(62.0 + step_lift) - 26.0 * rise_t
		else:
			off_x = (arc_spread * prog * 0.45) if (is_heal_n or is_gold_n) else (arc_side * (18.0 + arc_spread * prog))
			off_y = -arc_h * (1.0 - pow(1.0 - prog, 2.2)) if (is_heal_n or is_gold_n or is_miss_n) else (-arc_h * sin(prog * PI * 0.86) + 18.0 * prog * prog)
		var sp: Vector2 = base_sp + Vector2(off_x, off_y)

		# Enlarged Big-Text Damage & Heal Sizing (~35% larger across PC & Mobile!):
		var pop_add: int = 0
		if is_total_n:
			var pt_f: float = float(dn.get("pump_t", 0.0))
			var pm_f: float = maxf(0.01, float(dn.get("pump_max", 0.22)))
			if pt_f > 0.0:
				var p_u: float = clampf(pt_f / pm_f, 0.0, 1.0)
				pop_add = int(round((5.5 + float(mini(stack_i, 3)) * 0.8) * sin(p_u * PI * 0.65)))
		elif prog < 0.16:
			var pop_t: float = 1.0 - (prog / 0.16)
			pop_add = int(round((7.0 if is_crit_n else 4.0) * pop_t))

		var base_fs: int = (26 + mini(stack_i, 3) * 6) if is_total_n else (44 if is_exec_n else (42 if is_cnt_n else (36 if is_brk_n else (41 if is_crit_n else (28 if is_sub_n else (32 if (is_heal_n or is_gold_n or is_miss_n) else (34 if is_taken_n else (30 if is_ally_n else 34))))))))
		var fs: int = base_fs + pop_add
		var al: float = 1.0
		if is_sub_n:
			al = 0.94 if prog <= 0.38 else clampf((1.0 - (prog - 0.38) / 0.62) * 0.94, 0.0, 1.0)
		else:
			al = 1.0 if prog <= 0.72 else clampf(1.0 - (prog - 0.72) / 0.28, 0.0, 1.0)
		var txt: String = str(dn.get("text", dn.get("txt", "")))
		var tsz: Vector2 = dmg_font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		var draw_p := Vector2(sp.x - tsz.x * 0.5 + (9.0 if is_gold_n else 0.0), sp.y + tsz.y * 0.35)

		if is_crit_n:
			var burst_rx: float = maxf(tsz.x * 0.62 + (20.0 if is_exec_n else 16.0), 48.0 if is_exec_n else 44.0)
			var burst_ry: float = maxf(float(fs) * 0.85, 34.0 if is_exec_n else 30.0)
			if is_pvp_red_mode:
				# High-contrast golden-amber starburst behind vivid Red PvP Crit numbers!
				AnimeVfx.draw_anime_star4(ci, sp, burst_rx * 0.96, burst_ry * 0.78, Color(1.0, 0.88, 0.24), al * 0.90, prog * 0.5)
			else:
				_draw_ro_crit_starburst(ci, sp, burst_rx, burst_ry, al)
			if is_exec_n or is_cnt_n:
				var fl_col_c: Color = Color(1.0, 0.42, 0.16) if is_exec_n else Color(0.36, 0.96, 1.0)
				AnimeVfx.draw_anime_star4(ci, sp, burst_rx * 0.92, burst_ry * 0.72, fl_col_c, al * 0.85, prog * 0.6)
		elif is_gold_n:
			var coin_c := Vector2(draw_p.x - 13.0, sp.y - 1.0)
			ci.draw_circle(coin_c + Vector2(0.0, 2.0), 8.2, Color(0.0, 0.0, 0.0, al * 0.45))
			ci.draw_circle(coin_c, 8.2, Color(0.06, 0.04, 0.02, al * 0.96))
			ci.draw_circle(coin_c, 6.4, Color(1.0, 0.84, 0.16, al))
			ci.draw_circle(coin_c + Vector2(-1.6, -1.6), 2.4, Color(1.0, 0.99, 0.82, al * 0.95))

		var c: Color = dn.get("col", Color.WHITE) as Color
		if is_heal_n:
			c = Color(0.24, 1.00, 0.50)
		elif is_pvp_red_mode and not is_miss_n and not is_gold_n:
			# ALL damage numbers in PvP/GvG mode are VIVID RED!
			c = Color(1.00, 0.24, 0.20) if (is_crit_n or is_total_n) else Color(1.00, 0.18, 0.16)
		elif is_gold_n:
			c = Color(1.0, 0.90, 0.22)
		elif is_total_n:
			c = Color(1.0, 0.96, 0.14)
		elif is_sub_n:
			c = Color(1.0, 1.0, 1.0)
		elif is_exec_n:
			c = Color(1.0, 0.86, 0.24)
		elif is_cnt_n:
			c = Color(0.76, 1.0, 1.0)
		elif is_brk_n:
			c = Color(1.0, 0.88, 0.22)
		elif is_crit_n:
			c = Color(1.0, 0.95, 0.36)
		elif is_taken_n:
			c = Color(1.0, 0.24, 0.20)
		elif is_miss_n:
			c = Color.WHITE
		c.a = al
		var out_w: int = 6 if OS.has_feature("web") else ((10 if stack_i >= 3 else 9) if is_total_n else (9 if is_crit_n else 8))
		if not OS.has_feature("web"):
			ci.draw_string_outline(dmg_font, draw_p + Vector2(0.0, 3.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, out_w, Color(0.0, 0.0, 0.0, al * 0.45))
		ci.draw_string_outline(dmg_font, draw_p, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, out_w, Color(0.02, 0.02, 0.04, al * 0.99))
		ci.draw_string(dmg_font, draw_p, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, c)

	# 10. Radiant Pure-White "LEVEL UP" Overhead Banner floating cleanly above Hero / Mech head!
	if sim.roulette != null and float(sim.roulette.levelup_pillar_t) > 0.01 and bool(sim.hero.get("alive", true)):
		var lu_t: float = float(sim.roulette.levelup_pillar_t)
		var max_lu: float = maxf(0.1, float(sim.roulette.LEVELUP_PILLAR_SEC))
		var lu_prog: float = clampf(1.0 - (lu_t / max_lu), 0.0, 1.0)
		var lu_a: float = clampf(lu_prog / 0.09, 0.0, 1.0) if lu_prog < 0.09 else (1.0 if lu_prog < 0.68 else clampf(1.0 - (lu_prog - 0.68) / 0.32, 0.0, 1.0))
		if lu_a > 0.02:
			var rise_y: float = hero_ey + (2.15 if in_mech_hero else 1.56) + minf(lu_prog * 0.62, 0.40)
			var lu_p3: Vector3 = sim_to_3d(hpos_0, rise_y)
			if not cam.is_position_behind(lu_p3):
				var lu_sp: Vector2 = cam.unproject_position(lu_p3) + Vector2(0.0, -28.0)
				var pop_px: int = int(roundf(clampf(1.0 - lu_prog / 0.14, 0.0, 1.0) * 6.0))
				var lu_fs: int = 27 + pop_px
				var lu_txt: String = "LEVEL UP"
				var lu_sz: Vector2 = dmg_font.get_string_size(lu_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, lu_fs)
				var lu_draw := Vector2(lu_sp.x - lu_sz.x * 0.5, lu_sp.y + lu_sz.y * 0.32)
				# Subtle radiant white aura line behind the banner + 2 crisp white 4-point sparkles flanking it!
				var half_w: float = lu_sz.x * 0.58 + 12.0
				var mid_y: float = lu_sp.y - 2.0
				ci.draw_line(Vector2(lu_sp.x - half_w, mid_y), Vector2(lu_sp.x + half_w, mid_y), Color(0.92, 0.97, 1.0, lu_a * 0.22), 18.0, true)
				ci.draw_line(Vector2(lu_sp.x - half_w * 0.82, mid_y), Vector2(lu_sp.x + half_w * 0.82, mid_y), Color(1.0, 1.0, 1.0, lu_a * 0.32), 7.0, true)
				var twk: float = 0.82 + 0.18 * sin(t_now * 14.0)
				for sgn in [-1.0, 1.0]:
					var sc_p := Vector2(lu_sp.x + sgn * (lu_sz.x * 0.5 + 15.0), mid_y - 2.0)
					var sr: float = 6.5 * twk
					ci.draw_line(sc_p + Vector2(-sr, 0.0), sc_p + Vector2(sr, 0.0), Color(1.0, 1.0, 1.0, lu_a * 0.95), 2.2, true)
					ci.draw_line(sc_p + Vector2(0.0, -sr * 1.25), sc_p + Vector2(0.0, sr * 1.25), Color(1.0, 1.0, 1.0, lu_a * 0.95), 2.2, true)
					ci.draw_circle(sc_p, 2.2, Color(1.0, 1.0, 1.0, lu_a))
				# Soft dark shadow + bold dark outline + pure radiant white fill!
				ci.draw_string_outline(dmg_font, lu_draw + Vector2(0.0, 3.0), lu_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, lu_fs, 9, Color(0.0, 0.0, 0.0, lu_a * 0.45))
				ci.draw_string_outline(dmg_font, lu_draw, lu_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, lu_fs, 8, Color(0.04, 0.06, 0.12, lu_a * 0.96))
				ci.draw_string(dmg_font, lu_draw, lu_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, lu_fs, Color(1.0, 1.0, 1.0, lu_a))

	# 11. Classic Ragnarok Online Overhead Skill Name Shouts (`ชื่อสกิลขึ้นเหนือหัวตอนใช้` — 1 crisp line, follows Hero!)
	var shout_units: Array[Dictionary] = [sim.hero]
	if not sim.gvg_sim.active:
		for al_s in sim.party_allies:
			shout_units.append(al_s)
	var has_lu_banner: bool = (sim.roulette != null and float(sim.roulette.levelup_pillar_t) > 0.01)
	for su in shout_units:
		if not bool(su.get("alive", false)):
			continue
		var sh_t: float = float(su.get("skill_shout_t", 0.0))
		if sh_t <= 0.01:
			continue
		var sh_txt: String = str(su.get("skill_shout_txt", ""))
		if sh_txt.is_empty():
			continue
		var sh_max: float = maxf(0.1, float(su.get("skill_shout_max", 1.35)))
		var sh_p: float = clampf(1.0 - (sh_t / sh_max), 0.0, 1.0)
		var sh_a: float = clampf(sh_p / 0.09, 0.0, 1.0) if sh_p < 0.09 else (1.0 if sh_p < 0.70 else clampf(1.0 - (sh_p - 0.70) / 0.30, 0.0, 1.0))
		if sh_a <= 0.02:
			continue
		var su_mech: bool = float(su.get("mech_active_t", 0.0)) > 0.0
		var su_is_hero: bool = (int(su.get("uid", -1)) == 0)
		var sh_y: float = float(su.get("elev_y", 0.0)) + (1.68 if su_mech else 1.38) + minf(sh_p * 0.18, 0.12)
		var sh_p3: Vector3 = sim_to_3d(su["pos"] as Vector2, sh_y)
		if cam.is_position_behind(sh_p3):
			continue
		var sh_sp: Vector2 = cam.unproject_position(sh_p3) + Vector2(0.0, (-2.0 if (su_is_hero and has_lu_banner) else -14.0))
		var pop_s: int = int(roundf(clampf(1.0 - sh_p / 0.12, 0.0, 1.0) * 3.0))
		var sh_fs: int = (21 if su_is_hero else 16) + pop_s
		var sh_sz: Vector2 = font.get_string_size(sh_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sh_fs)
		var sh_draw := Vector2(sh_sp.x - sh_sz.x * 0.5, sh_sp.y + sh_sz.y * 0.30)
		var sh_col: Color = su.get("skill_shout_col", Color(1.0, 0.96, 0.80)) as Color
		sh_col.a = sh_a
		# Crisp RO classic overhead shout (NO dark rectangle box — pure floating bold-outlined text matching LEVEL UP!)
		ci.draw_string_outline(font, sh_draw + Vector2(0.0, 2.5), sh_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sh_fs, 7, Color(0.0, 0.0, 0.0, sh_a * 0.45))
		ci.draw_string_outline(font, sh_draw, sh_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sh_fs, 6, Color(0.02, 0.03, 0.06, sh_a * 0.98))
		ci.draw_string(font, sh_draw, sh_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sh_fs, sh_col)

	# 12. Sleek Anime Combo Counter & Style Rank (`D -> C -> B -> A -> S -> SS -> SSS FEVER!`) + Adrenaline Edge Glow!
	var vp_sz_h: Vector2 = ci.get_viewport_rect().size
	if int(sim.combo_hits) >= 2 and float(sim.combo_timer) > 0.02:
		var sr: Dictionary = sim.get_style_rank_info()
		var r_tier: int = int(sr.get("tier", 0))
		var r_str: String = str(sr["rank"])
		var r_col: Color = sr["col"] as Color
		var r_acc: Color = sr["acc"] as Color
		var r_fade: float = clampf(float(sim.combo_timer) / 0.65, 0.0, 1.0)
		var pop_u: float = clampf(float(sim.combo_pop_t) / 0.24, 0.0, 1.0)
		var pop_px_r: int = int(roundf(sin(pop_u * PI) * 11.0))

		# 12A. Translucent Adrenaline Screen-Edge Glow (`S / SS / SSS`) + Corner Anime Speed Lines (`SSS FEVER!`) — 100% open center!
		if r_tier >= 4:
			var pulse_e: float = 0.78 + 0.22 * sin(t_now * (10.0 if r_tier >= 6 else (7.0 if r_tier == 5 else 4.8)))
			var e_col: Color = Color(1.00, 0.36, 0.82) if r_tier >= 6 else (Color(1.00, 0.32, 0.16) if r_tier == 5 else Color(1.00, 0.72, 0.18))
			var base_ea: float = (0.20 if r_tier >= 6 else (0.14 if r_tier == 5 else 0.09)) * pulse_e * r_fade
			var thick_b: float = 34.0 if r_tier >= 6 else (24.0 if r_tier == 5 else 16.0)
			# Soft layered border strips along all 4 screen edges (never blocks center action!)
			for li in range(2):
				var w_l: float = thick_b * (1.0 - float(li) * 0.55)
				var a_l: float = base_ea * (0.55 if li == 0 else 0.85)
				var ec := Color(e_col.r, e_col.g, e_col.b, a_l)
				ci.draw_rect(Rect2(0.0, 0.0, vp_sz_h.x, w_l), ec)
				ci.draw_rect(Rect2(0.0, vp_sz_h.y - w_l, vp_sz_h.x, w_l), ec)
				ci.draw_rect(Rect2(0.0, 0.0, w_l, vp_sz_h.y), ec)
				ci.draw_rect(Rect2(vp_sz_h.x - w_l, 0.0, w_l, vp_sz_h.y), ec)
			# At SSS FEVER! (tier 6): crisp translucent anime speed lines radiating cleanly from the 4 corners!
			if r_tier >= 6:
				var scr_c: Vector2 = vp_sz_h * 0.5
				var diag_r: float = scr_c.length()
				for sli in range(20):
					var base_a: float = float(sli) * (TAU / 20.0) + 0.14
					# Concentrate speed lines near the 4 corners (skip horizontal/vertical HUD bands!)
					if absf(sin(base_a)) < 0.28 or absf(cos(base_a)) < 0.28:
						continue
					var ph_sl: float = fmod(t_now * 4.5 + float(sli) * 0.31, 1.0)
					var dir_sl := Vector2(cos(base_a), sin(base_a))
					var p_out: Vector2 = scr_c + dir_sl * (diag_r * 1.04)
					var p_in: Vector2 = scr_c + dir_sl * (diag_r * lerpf(0.84, 0.72, ph_sl))
					var sl_a: float = sin(ph_sl * PI) * 0.34 * r_fade
					var sl_c: Color = Color(1.0, 0.94, 0.58, sl_a) if (sli % 2 == 0) else Color(1.0, 0.48, 0.88, sl_a)
					ci.draw_line(p_out, p_in, sl_c, 2.4, true)

		# Keep 96px clear from the right viewport edge so the Enlarged 54px Right-Edge Buff/Debuff strip NEVER overlaps Style Rank!
		var rx_edge: float = vp_sz_h.x - 96.0
		var ry_base: float = vp_sz_h.y * 0.36
		var shiver_off := Vector2.ZERO
		if r_tier >= 5:
			var sh_amp: float = 1.9 if r_tier >= 6 else 1.0
			shiver_off = Vector2(sin(t_now * 58.0) * sh_amp, cos(t_now * 67.0) * sh_amp)

		# Rank-Up Horizontal Light-Beam Flash Sweep when climbing tiers!
		var rf_t: float = float(sim.combo_rank_flash_t)
		if rf_t > 0.01:
			var rf_u: float = 1.0 - clampf(rf_t / 0.58, 0.0, 1.0)
			var rf_a: float = pow(1.0 - rf_u, 1.3) * r_fade
			var sw_len: float = lerpf(110.0, 290.0, pow(rf_u, 0.5))
			ci.draw_line(Vector2(rx_edge - sw_len, ry_base - 16.0), Vector2(rx_edge + 18.0, ry_base - 16.0), Color(r_acc.r, r_acc.g, r_acc.b, 0.65 * rf_a), 28.0 * (1.0 - rf_u * 0.6), true)
			ci.draw_line(Vector2(rx_edge - sw_len * 0.9, ry_base - 16.0), Vector2(rx_edge + 12.0, ry_base - 16.0), Color(1.0, 1.0, 1.0, 0.92 * rf_a), 7.0 * (1.0 - rf_u * 0.5), true)

		# Subtle angled accent glow streak behind the Style Rank letter (zero bulky box!)
		var bar_w: float = 148.0
		var bx0: float = rx_edge - bar_w
		ci.draw_line(Vector2(bx0 - 12.0, ry_base - 14.0), Vector2(rx_edge + 4.0, ry_base - 14.0), Color(r_col.r, r_col.g, r_col.b, (0.34 if r_tier >= 5 else 0.24) * r_fade), 26.0, true)
		ci.draw_line(Vector2(bx0, ry_base - 14.0), Vector2(rx_edge, ry_base - 14.0), Color(r_acc.r, r_acc.g, r_acc.b, (0.62 if r_tier >= 5 else 0.48) * r_fade), 4.5, true)

		# Giant Style Rank Letter (`D`..`SSS`) with fiery shiver + sparkle stars on SS/SSS!
		var rank_fs: int = (46 if r_str.length() == 1 else (40 if r_str.length() == 2 else 36)) + pop_px_r
		var rank_sz: Vector2 = dmg_font.get_string_size(r_str, HORIZONTAL_ALIGNMENT_LEFT, -1, rank_fs)
		var rank_pos := Vector2(rx_edge - rank_sz.x, ry_base) + shiver_off
		var rc_d := Color(r_col.r, r_col.g, r_col.b, r_fade)
		ci.draw_string_outline(dmg_font, rank_pos + Vector2(0.0, 3.0), r_str, HORIZONTAL_ALIGNMENT_LEFT, -1, rank_fs, 10, Color(0.0, 0.0, 0.0, 0.50 * r_fade))
		ci.draw_string_outline(dmg_font, rank_pos, r_str, HORIZONTAL_ALIGNMENT_LEFT, -1, rank_fs, 9, Color(0.03, 0.04, 0.08, 0.98 * r_fade))
		ci.draw_string(dmg_font, rank_pos, r_str, HORIZONTAL_ALIGNMENT_LEFT, -1, rank_fs, rc_d)
		if r_tier >= 5:
			var st_p := Vector2(rank_pos.x - 14.0, ry_base - 18.0)
			var st_r: float = (12.0 if r_tier >= 6 else 8.5) * (0.85 + 0.15 * sin(t_now * 16.0))
			AnimeVfx.draw_anime_star4(ci, st_p, st_r, st_r, r_acc, r_fade, t_now * 1.4)

		# Hit Count (`24 HITS!`)
		var hit_txt: String = "%d HITS" % int(sim.combo_hits)
		var hit_fs: int = 21 + int(roundf(sin(pop_u * PI) * 4.0))
		var hit_sz: Vector2 = dmg_font.get_string_size(hit_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, hit_fs)
		var hit_pos := Vector2(rx_edge - hit_sz.x, ry_base + 24.0)
		ci.draw_string_outline(dmg_font, hit_pos, hit_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, hit_fs, 6, Color(0.02, 0.03, 0.06, 0.96 * r_fade))
		ci.draw_string(dmg_font, hit_pos, hit_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, hit_fs, Color(1.0, 0.98, 0.90, r_fade))

		# Slim Draining Combo Bar
		var t_rat: float = clampf(float(sim.combo_timer) / 4.6, 0.0, 1.0)
		var bar_y: float = ry_base + 32.0
		ci.draw_rect(Rect2(bx0, bar_y, bar_w, 5.0), Color(0.04, 0.05, 0.09, 0.86 * r_fade))
		ci.draw_rect(Rect2(bx0 + bar_w * (1.0 - t_rat), bar_y, bar_w * t_rat, 5.0), rc_d)

		# Thai Hype Title + Live PvE Momentum Stat Pill!
		var sub_r: String = str(sr["title_th"])
		var sub_sz: Vector2 = font.get_string_size(sub_r, HORIZONTAL_ALIGNMENT_LEFT, -1, 12)
		var sub_pos := Vector2(rx_edge - sub_sz.x, bar_y + 18.0)
		ci.draw_string_outline(font, sub_pos, sub_r, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 4, Color(0.0, 0.0, 0.0, 0.95 * r_fade))
		ci.draw_string(font, sub_pos, sub_r, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(r_acc.r, r_acc.g, r_acc.b, r_fade))
		var m_pct: int = int(round((float(sr.get("mech_mult", 1.0)) - 1.0) * 100.0))
		var spd_pct: int = int(round(float(sr.get("atk_spd_add", 0.0)) * 100.0))
		var cr_pct: int = int(round(float(sr.get("crit_add", 0.0)) * 100.0))
		if m_pct > 0 or spd_pct > 0:
			var stat_parts: PackedStringArray = PackedStringArray()
			if spd_pct > 0: stat_parts.append("ไว+%d%%" % spd_pct)
			if cr_pct > 0: stat_parts.append("คริ+%d%%" % cr_pct)
			if m_pct > 0: stat_parts.append("หุ่น+%d%%" % m_pct)
			var stat_s: String = "⚡ " + " · ".join(stat_parts)
			var st_sz: Vector2 = font.get_string_size(stat_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
			var st_pos := Vector2(rx_edge - st_sz.x, bar_y + 33.0)
			ci.draw_string_outline(font, st_pos, stat_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 4, Color(0.0, 0.0, 0.0, 0.94 * r_fade))
			ci.draw_string(font, st_pos, stat_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1.0, 0.94, 0.54, r_fade))

	# 13. Multi-Kill Streak Banner (`DOUBLE KILL!`, `TRIPLE KILL!`, `MASSACRE! ×5`) cleanly below Target Pill!
	if float(sim.multi_kill_banner_t) > 0.02 and not str(sim.multi_kill_banner_txt).is_empty():
		var mkt: float = float(sim.multi_kill_banner_t)
		var mk_p: float = clampf(1.0 - mkt / 1.95, 0.0, 1.0)
		var mk_a: float = clampf(mk_p / 0.09, 0.0, 1.0) if mk_p < 0.09 else (1.0 if mk_p < 0.72 else clampf(1.0 - (mk_p - 0.72) / 0.28, 0.0, 1.0))
		var mk_pop: int = int(roundf(clampf(1.0 - mk_p / 0.14, 0.0, 1.0) * 8.0))
		var mk_fs: int = 24 + mk_pop
		var mk_txt: String = str(sim.multi_kill_banner_txt)
		var mk_sz: Vector2 = dmg_font.get_string_size(mk_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, mk_fs)
		var mk_c := Vector2(vp_sz_h.x * 0.5, 140.0)
		var mk_col: Color = sim.multi_kill_banner_col as Color
		var mk_hw: float = mk_sz.x * 0.56 + 18.0
		ci.draw_line(Vector2(mk_c.x - mk_hw, mk_c.y - 4.0), Vector2(mk_c.x + mk_hw, mk_c.y - 4.0), Color(mk_col.r, mk_col.g, mk_col.b, 0.26 * mk_a), 20.0, true)
		var mk_draw := Vector2(mk_c.x - mk_sz.x * 0.5, mk_c.y + mk_sz.y * 0.28)
		ci.draw_string_outline(dmg_font, mk_draw + Vector2(0.0, 3.0), mk_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, mk_fs, 9, Color(0.0, 0.0, 0.0, 0.45 * mk_a))
		ci.draw_string_outline(dmg_font, mk_draw, mk_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, mk_fs, 8, Color(0.03, 0.03, 0.07, 0.98 * mk_a))
		ci.draw_string(dmg_font, mk_draw, mk_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, mk_fs, Color(mk_col.r, mk_col.g, mk_col.b, mk_a))
