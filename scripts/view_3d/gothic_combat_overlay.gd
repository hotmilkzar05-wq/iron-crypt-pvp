class_name GothicCombatOverlay
extends RefCounted
## IRON CRYPT — Exact 1:1 Combat Lab Visual Overlay + Giant Non-Overlapping Warp Portal Titles!

const IconAtlas := preload("res://scripts/ui/item_icon_atlas.gd")
const SkillIcons := preload("res://scripts/ui/skill_icon_atlas.gd")
const MechReg := preload("res://scripts/data/mech_registry.gd")
const AnimeVfx := preload("res://scripts/view_3d/anime_vfx_drawer.gd")
const Landmarks := preload("res://scripts/view_3d/gothic_hub_landmarks.gd")
const GvgArena := preload("res://scripts/view_3d/gvg_arena_builder.gd")
const PerfProfile := preload("res://scripts/world_explore/world_perf_profile.gd")

const SIM_OFFSET := Vector2(52.0, 52.0)

static var _plump_dmg_font: FontVariation = null
static var _cool_skill_font: FontVariation = null
static var _unit_hp_fx: Dictionary = {} # key -> {"prev_hp": float, "heal_flash_t": float, "heal_from_hp": float, "pillar_t": float}
static var _heal_arcs: Array[Dictionary] = [] # {"from": Vector2, "to": Vector2, "t": float, "dur": float}
static var _scr_prev_hp: float = -1.0
static var _scr_hit_flash: float = 0.0
static var _scr_hit_power: float = 0.0
static var _scr_heal_breath: float = 0.0
static var _last_fx_t: float = -1.0


static func _is_fast_mobile_overlay() -> bool:
	return OS.has_feature("web") or OS.has_feature("ios") or OS.has_feature("android") or OS.has_feature("mobile")


static func reset_static_state() -> void:
	_unit_hp_fx.clear()
	_heal_arcs.clear()
	_scr_prev_hp = -1.0
	_scr_hit_flash = 0.0
	_scr_hit_power = 0.0
	_scr_heal_breath = 0.0
	_last_fx_t = -1.0


static func _get_plump_dmg_font(base_f: Font) -> Font:
	if _plump_dmg_font == null:
		_plump_dmg_font = FontVariation.new()
		_plump_dmg_font.base_font = base_f
		_plump_dmg_font.variation_embolden = 0.30
		_plump_dmg_font.spacing_glyph = 1
	return _plump_dmg_font


static func _get_cool_skill_font(base_f: Font) -> Font:
	if _cool_skill_font == null:
		var sf := SystemFont.new()
		sf.font_names = PackedStringArray(["Bahnschrift", "Segoe UI", "Arial"])
		sf.font_weight = 700
		sf.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
		var fv := FontVariation.new()
		fv.base_font = sf
		fv.fallbacks = [base_f]
		fv.variation_embolden = 0.24
		fv.variation_transform = Transform2D(Vector2(1.06, 0.0), Vector2(-0.13, 1.0), Vector2.ZERO)
		fv.spacing_glyph = 2
		_cool_skill_font = fv
	return _cool_skill_font


static func _get_skill_branch_color(txt: String, is_mech_hint: bool = false) -> Color:
	## 6-Branch Futuristic High-Readability Overhead Skill Palette (clear at a glance on sunny cobblestones!):
	## Mech=#C4FBFF | Sword/Assassin=#FF5C72 | Hammer/Tank=#FFD447 | Scythe/Reaper=#C78BFF | Sniper=#4CEBFF | Staff/Heal=#4BFF9E
	var t: String = txt.to_lower()
	if is_mech_hint or t.contains("plasma") or t.contains("titan") or t.contains("grapple") or t.contains("astral") or t.contains("orbital") or t.contains("overdrive cyclone") or t.contains("หุ่น"):
		return Color(0.77, 0.98, 1.00) # Mech Hologram White-Cyan (#C4FBFF)
	if t.contains("crimson crescent") or t.contains("phantom crescent") or t.contains("bloodstorm") or t.contains("blood frenzy") or t.contains("shadow step"):
		return Color(1.00, 0.36, 0.45) # Sword / Assassin Coral-Crimson (#FF5C72)
	if t.contains("judgment") or t.contains("cataclysm") or t.contains("bastion") or t.contains("aegis") or t.contains("iron anchor") or t.contains("ปราการเหล็ก") or t.contains("ตราอัศวิน"):
		return Color(1.00, 0.83, 0.28) # Hammer / Paladin Amber-Gold (#FFD447)
	if t.contains("soul chain") or t.contains("tomb seal") or t.contains("shadow veil") or t.contains("blood surge") or t.contains("ม่านหมอก"):
		return Color(0.78, 0.55, 1.00) # Scythe / Reaper Neon-Amethyst (#C78BFF)
	if t.contains("railshot") or t.contains("railgun") or t.contains("rune grenade") or t.contains("rune overdrive") or t.contains("smoke dash"):
		return Color(0.30, 0.92, 1.00) # Sniper Cyber-Cyan (#4CEBFF)
	if t.contains("vortex") or t.contains("thunder") or t.contains("sanctuary") or t.contains("saint stride") or t.contains("พรวิหาร") or t.contains("sacred"):
		return Color(0.29, 1.00, 0.62) # Staff / Healer Emerald-Mint (#4BFF9E)
	return Color(0.96, 0.98, 1.00)


static func _draw_fast_text(ci: CanvasItem, font: Font, pos: Vector2, txt: String, fs: int, col: Color, out_w: int, fast_web: bool) -> void:
	## On Web HTML5 / Mobile Safari, avoids CPU-heavy FreeType Stroker `draw_string_outline` atlas thrashing by drawing crisp 2-offset dark contrast shadows from the already-cached base glyph atlas!
	if fast_web:
		var d: float = 2.2 if fs >= 26 else 1.5
		ci.draw_string(font, pos + Vector2(d, d), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.01, 0.01, 0.03, col.a * 0.96))
		ci.draw_string(font, pos + Vector2(-1.0, -1.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.01, 0.01, 0.03, col.a * 0.84))
		ci.draw_string(font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
	else:
		ci.draw_string_outline(font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, out_w, Color(0.02, 0.02, 0.04, col.a * 0.98))
		ci.draw_string(font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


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


static func _draw_rov_hp_shield_bar(ci: CanvasItem, r: Rect2, hp_v: float, max_hp_v: float, shield_v: float, hp_col: Color, segs: int = 4, heal_flash_r: float = 0.0, heal_from_hp: float = -1.0) -> void:
	## Arena of Valor (RoV) Style HP + White Appended Shield Bar + Luminous Mint-White Heal-Surge Flash!
	var mh: float = maxf(1.0, max_hp_v)
	var hp_c: float = clampf(hp_v, 0.0, mh)
	var sh_c: float = maxf(0.0, shield_v)
	var denom: float = maxf(mh, hp_c + sh_c)
	var hp_w: float = r.size.x * clampf(hp_c / denom, 0.0, 1.0)
	var sh_w: float = r.size.x * clampf(sh_c / denom, 0.0, maxf(0.0, 1.0 - hp_c / denom))

	# Soft +1.5px pop when actively surging with a Heal!
	var pop_h: float = sin(clampf(heal_flash_r, 0.0, 1.0) * PI) * 1.6 if heal_flash_r > 0.01 else 0.0
	var rr := Rect2(r.position.x, r.position.y - pop_h * 0.5, r.size.x, r.size.y + pop_h)

	# Outer dark frame
	ci.draw_rect(Rect2(rr.position - Vector2(1.0, 1.0), rr.size + Vector2(2.0, 2.0)), Color(0.04, 0.05, 0.08, 0.94))
	# HP Fill
	if hp_w > 0.5:
		ci.draw_rect(Rect2(rr.position, Vector2(hp_w, rr.size.y)), hp_col)
		ci.draw_rect(Rect2(rr.position, Vector2(hp_w, maxf(1.0, rr.size.y * 0.34))), Color(1.0, 1.0, 1.0, 0.20))
	# Luminous Mint-White Heal-Surge Slice Flash! (clearly visualizes exact HP restored!)
	if heal_flash_r > 0.01 and hp_w > 0.5:
		var prev_w: float = r.size.x * clampf(maxf(0.0, heal_from_hp) / denom, 0.0, 1.0) if heal_from_hp >= 0.0 else (hp_w * 0.72)
		var sx_h: float = minf(prev_w, hp_w)
		var sw_h: float = maxf(4.0, hp_w - sx_h)
		if sx_h + sw_h > hp_w:
			sx_h = maxf(0.0, hp_w - sw_h)
		ci.draw_rect(Rect2(Vector2(rr.position.x + sx_h, rr.position.y), Vector2(sw_h, rr.size.y)), Color(0.84, 1.00, 0.92, clampf(heal_flash_r * 0.95, 0.0, 0.95)))
		# Soft full-bar mint gleam sweep
		ci.draw_rect(Rect2(rr.position, Vector2(hp_w, rr.size.y)), Color(0.76, 1.00, 0.88, clampf(heal_flash_r * 0.34, 0.0, 0.34)))
	# RoV Bright White Shield Fill appended seamlessly at right edge of HP!
	if sh_w > 0.5:
		var sx: float = rr.position.x + hp_w
		ci.draw_rect(Rect2(Vector2(sx, rr.position.y), Vector2(sh_w, rr.size.y)), Color(0.95, 0.98, 1.0, 0.98))
		ci.draw_line(Vector2(sx, rr.position.y), Vector2(sx, rr.position.y + rr.size.y), Color(0.18, 0.24, 0.34, 0.85), 1.0)
	# Crisp MOBA scale tick lines
	if segs > 1 and rr.size.x >= 36.0:
		for i in range(1, segs):
			var tx: float = rr.position.x + rr.size.x * (float(i) / float(segs))
			ci.draw_line(Vector2(tx, rr.position.y), Vector2(tx, rr.position.y + rr.size.y * 0.68), Color(0.04, 0.05, 0.08, 0.55), 1.0)


static func _draw_speed_boost_fx(_ci: CanvasItem, _cam: Camera3D, _sim, _u: Dictionary, _t_now: float) -> void:
	## Speed-boost wind ribbons are rendered in TRUE depth-tested 3D (`_boot_speed_lines_3d` in iron_crypt_main.gd)
	## so they NEVER clip/overlap on top of the 3D Hero and automatically elevate on bridges, walls & plateaus!
	return


static func _draw_class_emblem_badge(ci: CanvasItem, center: Vector2, wid: String, rad: float = 7.5) -> void:
	## Clean Uniform Circular Class Emblem directly IN FRONT OF (left of) the Under-Foot HP Bar for EVERY character:
	## - Same crisp circular badge for allies & enemies (zero extra frame clutter!)
	## - Color-coded by the 5 Royal Jewel-Tone Class Colors + crisp ivory Vector 2D weapon icon inside!
	var col: Color = Color(0.84, 0.24, 0.32) # cutlass Crimson Ruby
	match wid:
		"brass_hammer": col = Color(0.94, 0.74, 0.26) # Tank Royal Gold
		"harpoon":      col = Color(0.68, 0.40, 0.90) # Reaper Royal Orchid-Amethyst
		"steam_rifle":  col = Color(0.24, 0.76, 0.88) # Sniper Arctic Steel-Teal
		"tide_staff":   col = Color(0.22, 0.78, 0.52) # Mage/Heal Forest Jade
	var ico_col: Color = Color(0.97, 0.96, 0.93) # Crisp Ivory Silhouette
	# Midnight backing + crisp class-colored rim
	ci.draw_circle(center, rad + 1.2, Color(0.04, 0.05, 0.09, 0.96))
	ci.draw_circle(center, rad, Color(0.07, 0.09, 0.15, 0.95))
	ci.draw_arc(center, rad - 0.5, 0.0, TAU, 20, col, 1.85, true)
	var s: float = rad * 0.56
	match wid:
		"brass_hammer":
			# Bold War Hammer (heavy horizontal head + vertical handle)
			ci.draw_rect(Rect2(center.x - s * 0.85, center.y - s * 0.80, s * 1.70, s * 0.72), ico_col)
			ci.draw_line(center + Vector2(0.0, -s * 0.15), center + Vector2(0.0, s * 0.95), ico_col, 1.8, true)
		"harpoon":
			# Curved Scythe Crescent + Diagonal Handle
			ci.draw_line(center + Vector2(-s * 0.65, s * 0.85), center + Vector2(s * 0.50, -s * 0.72), ico_col, 1.6, true)
			ci.draw_arc(center + Vector2(s * 0.12, -s * 0.28), s * 0.66, -PI * 0.92, -PI * 0.10, 10, ico_col, 1.9, true)
		"steam_rifle":
			# Tactical Sniper Crosshair (circle + 4 cardinal ticks + dot)
			ci.draw_arc(center, s * 0.64, 0.0, TAU, 14, ico_col, 1.35, true)
			ci.draw_line(center + Vector2(-s * 1.02, 0.0), center + Vector2(-s * 0.34, 0.0), ico_col, 1.3, true)
			ci.draw_line(center + Vector2(s * 0.34, 0.0), center + Vector2(s * 1.02, 0.0), ico_col, 1.3, true)
			ci.draw_line(center + Vector2(0.0, -s * 1.02), center + Vector2(0.0, -s * 0.34), ico_col, 1.3, true)
			ci.draw_line(center + Vector2(0.0, s * 0.34), center + Vector2(0.0, s * 1.02), ico_col, 1.3, true)
			ci.draw_circle(center, 1.25, ico_col)
		"tide_staff":
			# 4-Pointed Arcane / Healer Star
			var pts := PackedVector2Array([
				center + Vector2(0.0, -s * 1.02), center + Vector2(s * 0.28, -s * 0.28),
				center + Vector2(s * 1.02, 0.0),  center + Vector2(s * 0.28, s * 0.28),
				center + Vector2(0.0, s * 1.02),  center + Vector2(-s * 0.28, s * 0.28),
				center + Vector2(-s * 1.02, 0.0), center + Vector2(-s * 0.28, -s * 0.28),
			])
			ci.draw_colored_polygon(pts, ico_col)
		_:
			# Assassin Diagonal Sword Blade + Crossguard
			ci.draw_line(center + Vector2(-s * 0.72, s * 0.72), center + Vector2(s * 0.80, -s * 0.80), ico_col, 2.0, true)
			ci.draw_line(center + Vector2(-s * 0.68, s * 0.14), center + Vector2(-s * 0.14, s * 0.68), ico_col, 1.6, true)


static func _track_unit_hp_fx(key: String, u: Dictionary, dt: float, healer_sources: Array[Vector2]) -> Dictionary:
	## Detects real meaningful heals (>= 5% Max HP, 0.85s cooldown) -> drives HP-bar Mint Surge + Rising Life Pillar + Healer Arc (ZERO green body wash!)
	var cur_hp: float = float(u.get("hp", 0.0))
	var cur_mhp: float = maxf(1.0, float(u.get("max_hp", 1.0)))
	if not _unit_hp_fx.has(key):
		_unit_hp_fx[key] = {"prev_hp": cur_hp, "heal_flash_t": 0.0, "heal_from_hp": cur_hp, "pillar_t": 0.0, "heal_cd_t": 0.0}
	var fx: Dictionary = _unit_hp_fx[key] as Dictionary
	var prev_hp: float = float(fx["prev_hp"])
	fx["heal_flash_t"] = maxf(0.0, float(fx["heal_flash_t"]) - dt)
	fx["pillar_t"] = maxf(0.0, float(fx["pillar_t"]) - dt)
	fx["heal_cd_t"] = maxf(0.0, float(fx.get("heal_cd_t", 0.0)) - dt)
	u["heal_glow_t"] = 0.0
	var delta_hp: float = cur_hp - prev_hp
	# Trigger ONLY on real burst heals (>= 5% Max HP, ignoring passive base regen / tiny lifesteal ticks / respawn jumps!)
	if prev_hp > 1.0 and float(fx["heal_cd_t"]) <= 0.0 and delta_hp >= maxf(35.0, cur_mhp * 0.05) and delta_hp < cur_mhp * 0.85:
		if float(fx["heal_flash_t"]) <= 0.04:
			fx["heal_from_hp"] = prev_hp
		fx["heal_flash_t"] = 0.40
		fx["pillar_t"] = 0.52
		fx["heal_cd_t"] = 0.85
		# Spawn a slender Golden-Emerald Healer-to-Target Light Arc if a nearby Healer/Sanctuary healed this unit!
		if u.has("pos") and _heal_arcs.size() < 12:
			var upos: Vector2 = u["pos"] as Vector2
			var best_src := Vector2.ZERO
			var best_d2: float = 64.0 # 8.0m radius
			for hs in healer_sources:
				var d2: float = upos.distance_squared_to(hs)
				if d2 > 0.36 and d2 < best_d2:
					best_d2 = d2
					best_src = hs
			if best_d2 < 64.0:
				_heal_arcs.append({"from": best_src, "to": upos, "t": 0.44, "dur": 0.44})
	fx["prev_hp"] = cur_hp
	return fx


static func _draw_unit_heal_surge(ci: CanvasItem, cam: Camera3D, u: Dictionary, pillar_t: float, t_now: float) -> void:
	## 5-Sense Heal Visual #1: Rising Translucent Jade-Gold Life Pillar + 5 Floating `+` & Diamond Motes wrapping UP around the healed character!
	if pillar_t <= 0.01 or not u.has("pos"):
		return
	var prog: float = clampf(1.0 - (pillar_t / 0.58), 0.0, 1.0)
	var al: float = clampf(prog / 0.14, 0.0, 1.0) if prog < 0.14 else clampf((1.0 - prog) / 0.86, 0.0, 1.0)
	if al <= 0.02:
		return
	var elev_u: float = float(u.get("elev_y", 0.0))
	var p_foot: Vector3 = sim_to_3d(u["pos"] as Vector2, elev_u + 0.08)
	var p_head: Vector3 = sim_to_3d(u["pos"] as Vector2, elev_u + 1.55)
	if cam.is_position_behind(p_foot) or cam.is_position_behind(p_head):
		return
	var sp_f: Vector2 = cam.unproject_position(p_foot)
	var sp_h: Vector2 = cam.unproject_position(p_head)
	var col_h: float = maxf(34.0, sp_f.y - sp_h.y)
	# Soft vertical translucent jade-gold life shaft rising cleanly through the character
	var top_y: float = lerpf(sp_f.y - col_h * 0.25, sp_h.y - 16.0, minf(1.0, prog * 1.45))
	ci.draw_line(Vector2(sp_f.x, sp_f.y), Vector2(sp_f.x, top_y), Color(0.24, 0.96, 0.62, al * 0.24), 24.0, true)
	ci.draw_line(Vector2(sp_f.x, sp_f.y), Vector2(sp_f.x, top_y), Color(0.96, 0.92, 0.56, al * 0.28), 9.0, true)
	# 5 crisp rising `+` cross & diamond light motes spiraling gently up past shoulders!
	var seed_off: float = float(int(u.get("uid", 0)) % 7) * 0.9
	for i in range(5):
		var fi: float = float(i)
		var ph: float = fmod(prog * 1.15 + fi * 0.17, 1.0)
		var ma: float = al * sin(ph * PI)
		if ma <= 0.05:
			continue
		var ang: float = seed_off + fi * 1.35 + t_now * 2.4
		var mx: float = sp_f.x + cos(ang) * (14.0 + fi * 2.2)
		var my: float = lerpf(sp_f.y - 4.0, sp_h.y - 18.0, ph)
		var mc := Color(0.86, 1.00, 0.90, ma * 0.95) if (i % 2 == 0) else Color(1.00, 0.92, 0.54, ma * 0.92)
		var sz: float = 4.2 if (i % 2 == 0) else 3.2
		if i % 2 == 0:
			# Crisp `+` healing cross mote
			ci.draw_line(Vector2(mx - sz, my), Vector2(mx + sz, my), mc, 1.8, true)
			ci.draw_line(Vector2(mx, my - sz), Vector2(mx, my + sz), mc, 1.8, true)
		else:
			# Glowing diamond mote
			var dp := PackedVector2Array([Vector2(mx, my - sz), Vector2(mx + sz * 0.7, my), Vector2(mx, my + sz), Vector2(mx - sz * 0.7, my)])
			ci.draw_colored_polygon(dp, mc)


static func _draw_heal_arcs(ci: CanvasItem, cam: Camera3D, dt: float) -> void:
	## 5-Sense Heal Visual #4: Slender Golden-Emerald Healer-to-Ally Light Arc + Travelling Orb!
	if _heal_arcs.is_empty():
		return
	var keep: Array[Dictionary] = []
	for arc in _heal_arcs:
		var rem: float = float(arc["t"]) - dt
		if rem <= 0.0:
			continue
		arc["t"] = rem
		keep.append(arc)
		var dur: float = maxf(0.1, float(arc["dur"]))
		var prog: float = clampf(1.0 - rem / dur, 0.0, 1.0)
		var al: float = sin(prog * PI)
		if al <= 0.03:
			continue
		var p0: Vector3 = sim_to_3d(arc["from"] as Vector2, 0.95)
		var p2: Vector3 = sim_to_3d(arc["to"] as Vector2, 0.95)
		var p1: Vector3 = (p0 + p2) * 0.5 + Vector3(0.0, 1.45, 0.0)
		if cam.is_position_behind(p0) and cam.is_position_behind(p2):
			continue
		var pts := PackedVector2Array()
		for si in range(11):
			var u_t: float = float(si) / 10.0
			var omt: float = 1.0 - u_t
			var wp: Vector3 = p0 * (omt * omt) + p1 * (2.0 * omt * u_t) + p2 * (u_t * u_t)
			if not cam.is_position_behind(wp):
				pts.append(cam.unproject_position(wp))
		if pts.size() >= 2:
			ci.draw_polyline(pts, Color(0.24, 0.96, 0.62, al * 0.34), 6.0, true)
			ci.draw_polyline(pts, Color(0.98, 0.94, 0.62, al * 0.88), 2.0, true)
			var orb_u: float = clampf(prog * 1.18, 0.0, 1.0)
			var omt_o: float = 1.0 - orb_u
			var orb_w: Vector3 = p0 * (omt_o * omt_o) + p1 * (2.0 * omt_o * orb_u) + p2 * (orb_u * orb_u)
			if not cam.is_position_behind(orb_w):
				var osp: Vector2 = cam.unproject_position(orb_w)
				ci.draw_circle(osp, 6.2, Color(0.28, 0.98, 0.64, al * 0.45))
				ci.draw_circle(osp, 3.0, Color(1.00, 0.99, 0.88, al * 0.98))
	_heal_arcs = keep


static func _draw_peripheral_screen_vignette(ci: CanvasItem, vp: Vector2, hero: Dictionary, t_now: float, dt: float) -> void:
	## Symmetrical Zero-Clutter Outer-7% Screen Edge Feedback (100% clear center view!):
	## - Hit Red Edge Flash (scales with hit damage!)
	## - Low-HP <25% Crimson Heartbeat Pulse
	## - Heal Emerald-Gold Life Breath (washes away redness when saved!)
	var cur_hp: float = float(hero.get("hp", 1.0))
	var max_hp: float = maxf(1.0, float(hero.get("max_hp", 1.0)))
	var alive: bool = bool(hero.get("alive", true))
	if _scr_prev_hp < 0.0:
		_scr_prev_hp = cur_hp
	var d_hp: float = cur_hp - _scr_prev_hp
	if alive and _scr_prev_hp > 1.0:
		if d_hp <= -maxf(6.0, max_hp * 0.008):
			var dmg_r: float = clampf((-d_hp) / max_hp, 0.0, 0.6)
			_scr_hit_flash = 1.0
			_scr_hit_power = maxf(_scr_hit_power, clampf(0.42 + dmg_r * 3.0, 0.42, 1.00))
		elif d_hp >= maxf(45.0, max_hp * 0.055) and d_hp < max_hp * 0.85:
			_scr_heal_breath = 1.0
	_scr_prev_hp = cur_hp

	_scr_hit_flash = maxf(0.0, _scr_hit_flash - dt / 0.26)
	if _scr_hit_flash <= 0.01:
		_scr_hit_power = 0.0
	_scr_heal_breath = maxf(0.0, _scr_heal_breath - dt / 0.40)

	var hp_ratio: float = clampf(cur_hp / max_hp, 0.0, 1.0)
	var low_hp_pulse: float = 0.0
	if alive and hp_ratio < 0.25 and hp_ratio > 0.001:
		var sev: float = clampf((0.25 - hp_ratio) / 0.20, 0.25, 1.0)
		var beat1: float = pow(maxf(0.0, sin(t_now * 4.6)), 4.0)
		var beat2: float = pow(maxf(0.0, sin(t_now * 4.6 - 0.62)), 6.0) * 0.55
		low_hp_pulse = sev * (0.22 + 0.52 * maxf(beat1, beat2))

	# Draw soft 4-step outer edge border (ONLY outer ~7% of viewport — center stays 100% crisp!)
	var red_a: float = maxf(_scr_hit_flash * _scr_hit_power * 0.52, low_hp_pulse * 0.44) * (1.0 - _scr_heal_breath * 0.70)
	var heal_a: float = sin(clampf(_scr_heal_breath, 0.0, 1.0) * PI) * 0.36
	var edge_w: float = clampf(minf(vp.x, vp.y) * 0.075, 26.0, 74.0)

	if red_a > 0.015:
		var rcol := Color(0.88, 0.10, 0.14, 1.0)
		for li in range(4):
			var frac: float = float(li + 1) / 4.0
			var th: float = edge_w * frac
			var la: float = red_a * (1.0 - float(li) * 0.24) * 0.38
			var rc := Color(rcol.r, rcol.g, rcol.b, la)
			ci.draw_rect(Rect2(0.0, 0.0, vp.x, th), rc)
			ci.draw_rect(Rect2(0.0, vp.y - th, vp.x, th), rc)
			ci.draw_rect(Rect2(0.0, th, th, maxf(0.0, vp.y - th * 2.0)), rc)
			ci.draw_rect(Rect2(vp.x - th, th, th, maxf(0.0, vp.y - th * 2.0)), rc)

	if heal_a > 0.015:
		var hcol := Color(0.28, 0.96, 0.62, 1.0).lerp(Color(0.96, 0.88, 0.48, 1.0), 0.30)
		for li in range(4):
			var frac_h: float = float(li + 1) / 4.0
			var th_h: float = edge_w * frac_h
			var la_h: float = heal_a * (1.0 - float(li) * 0.24) * 0.36
			var hc := Color(hcol.r, hcol.g, hcol.b, la_h)
			ci.draw_rect(Rect2(0.0, 0.0, vp.x, th_h), hc)
			ci.draw_rect(Rect2(0.0, vp.y - th_h, vp.x, th_h), hc)
			ci.draw_rect(Rect2(0.0, th_h, th_h, maxf(0.0, vp.y - th_h * 2.0)), hc)
			ci.draw_rect(Rect2(vp.x - th_h, th_h, th_h, maxf(0.0, vp.y - th_h * 2.0)), hc)


static func _draw_player_foot_hud(ci: CanvasItem, cam: Camera3D, font: Font, u: Dictionary, is_local: bool, is_enemy: bool, t_now: float, gvg_overhead: bool = false, gvg_team_col: String = "", is_spectator_view: bool = false, heal_flash_r: float = 0.0, heal_from_hp: float = -1.0, defer_txts: Variant = null) -> void:
	## Ragnarok Online Style:
	## - Class Emblem Badge directly IN FRONT OF (left of) HP + White Shield + Mech Bar UNDER FEET!
	## - Self=Green, Allies=Blue, Enemies=ALWAYS Red!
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
	if is_local:
		bw += 6.0
	var hp_h: float = (8.5 if gvg_overhead else 7.5) if is_local else (7.0 if gvg_overhead else 6.0)
	var badge_r: float = (8.0 if gvg_overhead else 7.5) if is_local else (7.5 if gvg_overhead else 7.0)
	var bx: float = foot_sp.x - bw * 0.5 + 5.0
	var by: float = foot_sp.y + 10.0

	# 0. Uniform Class Emblem Badge directly in front of (left of) Under-Foot HP + Mech Bar!
	var u_wid: String = str(u.get("weapon_id", "cutlass"))
	var bar_mid_y: float = by + (hp_h + 4.5) * 0.5
	_draw_class_emblem_badge(ci, Vector2(bx - badge_r - 3.0, bar_mid_y), u_wid, badge_r)

	# 1. RoV/RO Under-Feet HP + White Shield Bar:
	#    Self = Bright Emerald Green + Sleek Gold Outer Trim | Your Team = Bright Blue | Opponents = ALWAYS Blazing Red!
	#    (Spectator Bot-vs-Bot view shows Blue side vs Red side so both teams read clearly.)
	var hp_col: Color = Color(1.00, 0.18, 0.20) if is_enemy else (Color(0.24, 0.96, 0.48) if is_local else Color(0.18, 0.72, 1.00))
	if gvg_overhead and is_spectator_view:
		hp_col = Color(1.00, 0.18, 0.20) if gvg_team_col == "red" else Color(0.18, 0.72, 1.00)
	if is_local:
		ci.draw_rect(Rect2(bx - 2.2, by - 2.2, bw + 4.4, hp_h + 9.2), Color(0.96, 0.82, 0.42, 0.96), false, 1.6)
	_draw_rov_hp_shield_bar(
		ci, Rect2(bx, by, bw, hp_h),
		float(u.get("hp", 1)), float(u.get("max_hp", 1)), float(u.get("shield", 0.0)),
		hp_col, 4, heal_flash_r, heal_from_hp
	)

	# 2. Shared Mech Bar directly attached under HP Bar (4px — visible to ALL players!)
	var my: float = by + hp_h + 1.0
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
		# Dedicated Breakable Cyan Mech Armor Shield Bar right below Mech duration bar!
		var msh_m_ov: float = float(u.get("mech_shield_max", 0.0))
		var msh_ov: float = float(u.get("mech_shield", 0.0))
		if msh_m_ov > 0.5 and msh_ov > 0.0:
			var msy_ov: float = my + 5.0
			ci.draw_rect(Rect2(bx - 1.0, msy_ov - 1.0, bw + 2.0, 4.8), Color(0.04, 0.06, 0.11, 0.95))
			ci.draw_rect(Rect2(bx, msy_ov, bw * clampf(msh_ov / msh_m_ov, 0.0, 1.0), 3.0), Color(0.46, 0.96, 1.00))
	else:
		var mg: float = clampf(float(u.get("mech_gauge", 0.0)) / 100.0, 0.0, 1.0)
		var gc: Color = Color(0.28, 0.84, 1.00)
		if mg >= 0.999:
			var gp: float = 0.65 + 0.35 * sin(t_now * 10.0)
			gc = Color(1.0, 0.84 * gp + 0.16, 0.22)
		if mg > 0.01:
			ci.draw_rect(Rect2(bx, my, bw * mg, 3.5), gc)
		# Flashing "READY!" directly under our local character when Mech [R] reaches 100% (Fixed font_size=20 + GPU transform pulse -> 0 FreeType re-rasterization!)
		var fast_web_hud: bool = _is_fast_mobile_overlay()
		if is_local and mg >= 0.999:
			var rdy_wave: float = 0.5 + 0.5 * sin(t_now * 11.5)
			var rdy_fs: int = 20
			var rdy_sc: float = 1.0 + 0.10 * rdy_wave
			var rdy_txt: String = "READY!"
			var rdy_w: float = font.get_string_size(rdy_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, rdy_fs).x
			var rdy_center := Vector2(foot_sp.x, my + 16.0)
			var rdy_col: Color = Color(1.0, 0.82, 0.16).lerp(Color(1.0, 1.0, 0.95), rdy_wave)
			rdy_col.a = 0.78 + 0.22 * rdy_wave
			ci.draw_set_transform(rdy_center, 0.0, Vector2(rdy_sc, rdy_sc))
			ci.draw_rect(Rect2(-rdy_w * 0.5 - 7.0, -float(rdy_fs) * 0.5 - 2.0, rdy_w + 14.0, float(rdy_fs) + 5.0), Color(0.16, 0.10, 0.02, 0.72 * rdy_col.a))
			_draw_fast_text(ci, font, Vector2(-rdy_w * 0.5, float(rdy_fs) * 0.36), rdy_txt, rdy_fs, rdy_col, 6, fast_web_hud)
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	var fast_web_nm: bool = _is_fast_mobile_overlay()
	# 3. Clean Borderless Nameplate (ZERO black box!) — Pure White + Bold Black Outline by default; Vivid Red ONLY for active PvP enemies!
	var is_human: bool = is_local or (not bool(u.get("is_bot", true)))
	var nm: String = str(u.get("name_th", "อัศวินของคุณ" if is_local else "พันธมิตร"))
	var name_fs: int = 16 if gvg_overhead else 14
	var nw: float = font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, name_fs).x
	var ny: float = (head_sp.y - 6.0) if gvg_overhead else (my + (38.0 if (is_local and not in_mech and float(u.get("mech_gauge", 0.0)) >= 99.9) else 17.0))
	var show_red_nm: bool = (gvg_team_col == "red") if (gvg_overhead and is_spectator_view) else is_enemy
	var nc: Color = Color(1.0, 0.26, 0.24) if (show_red_nm and not is_local) else Color(1.0, 1.0, 1.0)
	var star_pad: float = 16.0 if (gvg_overhead and is_human) else 0.0
	var total_w: float = nw + star_pad
	var text_left: float = (head_sp.x if gvg_overhead else foot_sp.x) - total_w * 0.5
	if gvg_overhead and is_human:
		var sc_st := Vector2(text_left + 6.5, ny - float(name_fs) * 0.36)
		var pts := PackedVector2Array()
		for si in range(10):
			var sa: float = -PI * 0.5 + float(si) * (PI / 5.0)
			var sr: float = 6.2 if (si % 2 == 0) else 2.8
			pts.append(sc_st + Vector2(cos(sa) * sr, sin(sa) * sr))
		ci.draw_colored_polygon(pts, Color(1.0, 0.90, 0.24, 1.0))
	if defer_txts is Array and not is_local:
		(defer_txts as Array).append([Vector2(text_left + star_pad, ny), nm, name_fs, nc, 5, fast_web_nm])
	else:
		_draw_fast_text(ci, font, Vector2(text_left + star_pad, ny), nm, name_fs, nc, 5, fast_web_nm)

	# 3A. Self Crown Pointer (`▼` Bold Emerald-White Neon Chevron ONLY above OUR local hero's head -> 0.05s instant tracking in chaotic brawls!)
	if is_local:
		var bob_y: float = sin(t_now * 5.2) * 2.8
		var tip_y: float = ((ny - float(name_fs) - 14.0) if gvg_overhead else (head_sp.y - 28.0)) + bob_y
		var tip := Vector2(head_sp.x, tip_y)
		var out_tri := PackedVector2Array([
			tip + Vector2(0.0, 3.6),
			tip + Vector2(-16.0, -16.2),
			tip + Vector2(0.0, -10.6),
			tip + Vector2(16.0, -16.2),
		])
		var grn_tri := PackedVector2Array([
			tip,
			tip + Vector2(-12.6, -13.4),
			tip + Vector2(0.0, -8.8),
			tip + Vector2(12.6, -13.4),
		])
		var hi_tri := PackedVector2Array([
			tip + Vector2(0.0, -3.2),
			tip + Vector2(-6.6, -10.8),
			tip + Vector2(0.0, -8.2),
			tip + Vector2(6.6, -10.8),
		])
		ci.draw_colored_polygon(out_tri, Color(0.02, 0.05, 0.03, 0.98))
		ci.draw_colored_polygon(grn_tri, Color(0.16, 1.00, 0.44, 1.00))
		ci.draw_colored_polygon(hi_tri, Color(0.86, 1.00, 0.90, 0.98))

	# 3B. Clean Floating Pure-White Overhead Skill Name (ZERO charge-bar box!) + PvE-style 4-Point Anime Star Glint ("แสงปิ้ง ✦")!
	if not is_local:
		var sb_t: float = float(u.get("skill_bar_t", 0.0))
		var sb_txt: String = str(u.get("skill_bar_txt", ""))
		if sb_t > 0.02 and not sb_txt.is_empty():
			var sb_max: float = maxf(0.1, float(u.get("skill_bar_max", 1.15)))
			var sb_prog: float = clampf(1.0 - (sb_t / sb_max), 0.0, 1.0)
			var sb_a: float = clampf(sb_prog / 0.09, 0.0, 1.0) if sb_prog < 0.09 else (1.0 if sb_prog < 0.72 else clampf(1.0 - (sb_prog - 0.72) / 0.28, 0.0, 1.0))
			if sb_a > 0.02:
				# Crisp PvE-style 4-Point Anime Star Glint ("แสงปิ้ง ✦") right on the caster's weapon/chest at cast onset!
				if sb_prog < 0.38:
					var gu: float = sb_prog / 0.38
					var g_sc: float = sin(minf(gu * 2.2, 1.0) * PI * 0.5) * lerpf(1.0, 0.45, gu)
					var g_a: float = pow(1.0 - gu, 0.75) * 0.94
					var g_pos: Vector2 = head_sp.lerp(foot_sp, 0.40)
					var g_col: Color = Color(1.0, 0.90, 0.36) if show_red_nm else Color(0.60, 0.96, 1.0)
					AnimeVfx.draw_anime_star4(ci, g_pos, 26.0 * g_sc, 26.0 * g_sc, g_col, g_a, gu * 1.1)
				var sk_font: Font = _get_cool_skill_font(font)
				var sk_fs: int = 19
				var sk_sc: float = 1.0 + clampf(1.0 - sb_prog / 0.14, 0.0, 1.0) * 0.16
				var sk_sz: Vector2 = sk_font.get_string_size(sb_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sk_fs)
				var sk_anchor := Vector2(head_sp.x, ((ny - float(name_fs) - 10.0) if gvg_overhead else (head_sp.y - 12.0)) - minf(sb_prog * 14.0, 10.0))
				var sb_col: Color = _get_skill_branch_color(sb_txt, float(u.get("mech_active_t", 0.0)) > 0.0)
				ci.draw_set_transform(sk_anchor, 0.0, Vector2(sk_sc, sk_sc))
				if not fast_web_nm:
					ci.draw_string_outline(sk_font, Vector2(-sk_sz.x * 0.5 + 1.5, sk_sz.y * 0.25 + 2.5), sb_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sk_fs, 6, Color(0.0, 0.0, 0.0, sb_a * 0.56))
				_draw_fast_text(ci, sk_font, Vector2(-sk_sz.x * 0.5, sk_sz.y * 0.25), sb_txt, sk_fs, Color(sb_col.r, sb_col.g, sb_col.b, sb_a), 6, fast_web_nm)
				ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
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
	var is_gvg_clk: bool = ("_web_pvp_mode" in g and bool(g._web_pvp_mode)) or ("online_ws" in g and g.online_ws != null and bool(g.online_ws.gvg_active))
	var h_ey_clk: float = float(g.sim.hero.get("elev_y", 0.0))
	var mv_tgt: Vector2 = g.sim.hero.get("move_target", Vector2(-1.0, -1.0)) as Vector2
	if mv_tgt.x >= 0.0 and mv_tgt.distance_to(hpos) > 0.35:
		var mv_ey: float = GvgArena.sample_arena_y(mv_tgt) if is_gvg_clk else Landmarks.sample_surface_y_sim(mv_tgt, h_ey_clk)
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
		var c_ey: float = GvgArena.sample_arena_y(cpos) if is_gvg_clk else Landmarks.sample_surface_y_sim(cpos, h_ey_clk)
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
	ci.draw_colored_polygon(outer_pts, Color(0.94, 0.24, 0.08, al * 0.78))
	ci.draw_colored_polygon(inner_pts, Color(1.0, 0.64, 0.14, al * 0.76))
	var border_pts := PackedVector2Array(outer_pts)
	border_pts.append(outer_pts[0])
	ci.draw_polyline(border_pts, Color(0.14, 0.04, 0.02, al * 0.84), 1.5, true)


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

	# 0. Ground Facing Chevron + Perfect Dodge Counter Arc (Self-Beacon Emerald Ring is real depth-tested 3D under feet -> NEVER cuts across character body!)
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
			var f_col: Color = Color(0.32, 0.94, 1.0, 0.96) if g.aiming_slot >= 0 else Color(0.20, 1.00, 0.48, 0.96)
			ci.draw_colored_polygon(chev, f_col)
			ci.draw_polyline(PackedVector2Array([chev[0], chev[1], chev[2], chev[3], chev[0]]), Color(0.02, 0.06, 0.03, 0.92), 2.0, true)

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
				var ab_sc := cam.unproject_position(ab_p3)
				ci.draw_circle(ab_sc, 18.0 * sqrt(r_v), Color(vc.r, vc.g, vc.b, r_v * 0.36))
				ci.draw_circle(ab_sc, 9.0 * sqrt(r_v), Color(1.0, 1.0, 1.0, r_v * 0.72))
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
		if int(fx.get("vid", 0)) > 0 and str(fx.get("kind", "arc")) == "arc":
			continue # Rendered cleanly in 3D Dark-Core + Neon-Rim by AnimeSkillVfx3D (zero 2D+3D overlap!)
		AnimeVfx.draw_anime_slash(ci, cam, fx)

	# 3B. Crisp Directional Anime Speed-Line Sparks & Diamonds (Keep FULL 5-ray sparks + crit diamonds for player hits even in 10v10!)
	var fast_web_ov: bool = _is_fast_mobile_overlay()
	var mob_cool_ov: bool = ("_web_pvp_mode" in g and bool(g._web_pvp_mode)) and ("mobile_rov" in g and g.mobile_rov != null and g.mobile_rov.active_mobile_mode)
	var sp_max: int = 8 if mob_cool_ov else 26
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
		var rays: int = 5 if (is_big_s and not mob_cool_ov) else 3
		var base_ang: float = float(hs.get("ang", 0.0))
		var dist_s: float = (1.0 - hs_r) * (26.0 if is_big_s else 16.0)
		for ri in range(rays):
			var ra: float = base_ang + (float(ri) - float(rays - 1) * 0.5) * 0.55
			var rv := Vector2(cos(ra), sin(ra))
			var p1 := hs_sc + rv * (dist_s * 0.40)
			var p2 := hs_sc + rv * (dist_s + 9.0 * sqrt(hs_r))
			ci.draw_line(p1, p2, Color(0.04, 0.05, 0.09, hs_r * 0.82), 4.0 * sqrt(hs_r), true)
			ci.draw_line(p1, p2, Color(hs_c.r, hs_c.g, hs_c.b, hs_r * 0.96), 2.0 * sqrt(hs_r), true)
		if is_big_s and not mob_cool_ov:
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
		_draw_fast_text(ci, font, sp + Vector2(-tw * 0.5, 22), ltxt, 12, Color(1.0, 0.90, 0.42), 3, _is_fast_mobile_overlay())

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
	if not mob_cool_ov:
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

	# 5. RO Under-Feet HP + Shield + Mech Bar + 5-Sense Heal Surge + Always-On-Top Local Hero!
	var dt_fx: float = clampf(t_now - _last_fx_t, 0.0, 0.08) if _last_fx_t >= 0.0 else 0.016
	_last_fx_t = t_now
	var healer_sources: Array[Vector2] = []
	for sv_h in sim.skill_vfx:
		var vk_h: String = str(sv_h.get("kind", ""))
		if vk_h == "heal_pulse" or vk_h == "heal_zone":
			if sv_h.has("from"):
				healer_sources.append(sv_h["from"] as Vector2)
	if str(sim.hero.get("weapon_id", "")) == "tide_staff" or str(sim.hero.get("chest_id", "")) == "herbal_coat":
		healer_sources.append(sim.hero["pos"] as Vector2)
	if "online_ws" in g and g.online_ws != null:
		for rp_hv in g.online_ws.remote_players.values():
			if rp_hv is Dictionary and bool(rp_hv.get("alive", true)):
				if not g.online_ws.is_remote_enemy(rp_hv) and (str(rp_hv.get("weapon_id", "")) == "tide_staff" or str(rp_hv.get("chest_id", "")) == "herbal_coat"):
					healer_sources.append(rp_hv["pos"] as Vector2)

	var gvg_on_ov: bool = ("online_ws" in g and g.online_ws != null and bool(g.online_ws.gvg_active))
	var my_spec_ov: bool = (gvg_on_ov and bool(g.online_ws.my_spectator))
	# 2-Pass 2D Batch Split: draw all untextured HP/shield/mech rects first, then flush all fighter & monster text together!
	var deferred_ov_txts: Array = []
	var ally_i: int = 0
	for al in sim.party_allies:
		var al_uid: int = int(al.get("uid", ally_i))
		var al_fx: Dictionary = _track_unit_hp_fx("ally_%d" % al_uid, al, dt_fx, healer_sources)
		ally_i += 1
		_draw_unit_heal_surge(ci, cam, al, float(al_fx["pillar_t"]), t_now)
		_draw_player_foot_hud(ci, cam, font, al, false, false, t_now, false, "", false, clampf(float(al_fx["heal_flash_t"]) / 0.42, 0.0, 1.0), float(al_fx["heal_from_hp"]), deferred_ov_txts)
	if "online_ws" in g and g.online_ws != null:
		# Prune stale disconnected rp_* keys from _unit_hp_fx so long sessions never accumulate dead entries.
		if _unit_hp_fx.size() > 24:
			var active_rp_keys: Dictionary = {}
			for rk_live in g.online_ws.remote_players.keys():
				active_rp_keys["rp_%s" % str(rk_live)] = true
			for fx_k in _unit_hp_fx.keys():
				var fx_ks: String = str(fx_k)
				if fx_ks.begins_with("rp_") and not active_rp_keys.has(fx_ks):
					_unit_hp_fx.erase(fx_k)
		var is_crowd: bool = g.online_ws.remote_players.size() > 14
		var hpos_ov: Vector2 = sim.hero["pos"] as Vector2
		# Tight Camera-Frustum AOI Cull: skip 2D foot bars & statuses for any remote fighter outside the visible camera view!
		var cam_aoi_r: float = clampf(cam.size * 1.18 + 2.4, 9.5, 22.0)
		var cam_aoi_r2: float = cam_aoi_r * cam_aoi_r
		var vp_ov: Vector2 = ci.get_viewport_rect().size
		var scr_box := Rect2(-72.0, -72.0, vp_ov.x + 144.0, vp_ov.y + 144.0)
		for rp_k in g.online_ws.remote_players.keys():
			var rp_v = g.online_ws.remote_players[rp_k]
			if rp_v is Dictionary:
				var rp_d: Dictionary = rp_v as Dictionary
				if not bool(rp_d.get("alive", true)):
					continue
				if g.online_ws.is_remote_hidden_in_bush(rp_d, hpos_ov):
					continue
				var rp_p2: Vector2 = rp_d["pos"] as Vector2
				if not my_spec_ov and hpos_ov.distance_squared_to(rp_p2) > cam_aoi_r2:
					continue
				var rp_w3: Vector3 = sim_to_3d(rp_p2, float(rp_d.get("elev_y", 0.0)))
				if cam.is_position_behind(rp_w3) or not scr_box.has_point(cam.unproject_position(rp_w3)):
					continue
				var is_en_r: bool = g.online_ws.is_remote_enemy(rp_d)
				var rp_fx: Dictionary = _track_unit_hp_fx("rp_%s" % str(rp_k), rp_d, dt_fx, healer_sources if not is_en_r else ([] as Array[Vector2]))
				if not mob_cool_ov:
					AnimeVfx.draw_unit_anime_statuses(ci, cam, rp_d, t_now, is_crowd)
				_draw_unit_heal_surge(ci, cam, rp_d, float(rp_fx["pillar_t"]), t_now)
				_draw_player_foot_hud(ci, cam, font, rp_d, false, is_en_r, t_now, gvg_on_ov, str(rp_d.get("gvg_team", "")) if gvg_on_ov else "", my_spec_ov, clampf(float(rp_fx["heal_flash_t"]) / 0.42, 0.0, 1.0), float(rp_fx["heal_from_hp"]), deferred_ov_txts)
	# Slender Golden-Emerald Healer-to-Ally Light Arcs!
	_draw_heal_arcs(ci, cam, dt_fx)
	# (Local Hero HUD & Emerald Crown Pointer are drawn AFTER Damage Numbers below so numbers NEVER bury our own position in brawls!)
	var hero_fx_top: Dictionary = _track_unit_hp_fx("hero", sim.hero, dt_fx, healer_sources) if not my_spec_ov else {}

	# 6. Monsters & Bosses Overhead Names + Slim RoV HP/Shield Bars (2-Pass batched: bars first, text flushed in Pass 2!)
	var hide_pve_mobs: bool = ("online_ws" in g and g.online_ws != null and bool(g.online_ws.gvg_active))
	var fast_mob_ov: bool = _is_fast_mobile_overlay()
	var deferred_mob_pills: Array = []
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
		if fast_mob_ov:
			ci.draw_rect(Rect2(sp.x - nw * 0.5 - 3.0, sp.y - 16.0, nw + 6.0, 12.0), Color(0.02, 0.03, 0.06, 0.52))
		deferred_ov_txts.append([Vector2(sp.x - nw * 0.5, sp.y - 6), nm, 11, Color(1.0, 0.88, 0.88), 3, fast_mob_ov])
		deferred_mob_pills.append([sp.x, sp.y - 24.0, m])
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
				deferred_ov_txts.append([Vector2(sp.x - blw * 0.5, sy_b + 12.0), b_lbl, 10, Color(1.0, 0.88, 0.26), 3, fast_mob_ov])
			else:
				var st_r: float = clampf(float(m.get("stagger_hp", stag_max)) / stag_max, 0.0, 1.0)
				ci.draw_rect(Rect2(bx_s, sy_b, bw * st_r, 3.0), Color(1.0, 0.84, 0.24, 0.95))
	# Pass 2: Flush all fighter/monster text labels first, then status pills ON TOP so Stun/Break pills are never buried!
	for dt_it in deferred_ov_txts:
		_draw_fast_text(ci, font, dt_it[0] as Vector2, str(dt_it[1]), int(dt_it[2]), dt_it[3] as Color, int(dt_it[4]), bool(dt_it[5]))
	for mp_it in deferred_mob_pills:
		_draw_unit_status_pill(ci, font, float(mp_it[0]), float(mp_it[1]), mp_it[2] as Dictionary, t_now, false)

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

	# 8. Unified High-Contrast Battlefield Damage & Heal Numbers (100% IDENTICAL across PvE & PvP!)
	#    Your hits = crisp White / Gold Crit Starburst / Cyan Counter; Background bot hits = compact muted coral!
	#    LOCKED TO 3 FIXED FONT SIZES ONLY (28, 34, 42) + 100% GPU Transform Pop Scaling -> ZERO FreeType glyph rasterization spikes!
	var is_flat_pvp: bool = ("_web_pvp_mode" in g and bool(g._web_pvp_mode)) or gvg_on_ov
	var dmg_font: Font = _get_plump_dmg_font(font)
	var dn_total: int = sim.damage_numbers.size() if PerfProfile.damage_text_enabled else 0
	var max_dn_vis: int = 14 if mob_cool_ov else (22 if fast_web_ov else 30)
	var dn_start: int = maxi(0, dn_total - max_dn_vis)
	for di in range(dn_start, dn_total):
		var dn: Dictionary = sim.damage_numbers[di]
		var life_f: float = float(dn.get("life", 0.5))
		var max_l: float = maxf(0.1, float(dn.get("max_life", 0.62)))
		var prog: float = clampf(1.0 - life_f / max_l, 0.0, 1.0)
		var dn_p2: Vector2 = dn["pos"] as Vector2
		var dp: Vector3 = sim_to_3d(dn_p2, (GvgArena.sample_arena_y(dn_p2) if is_flat_pvp else Landmarks.sample_surface_y_sim(dn_p2, hero_ey)) + 0.95)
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
		var is_taken_n: bool = (kind_s == "taken" or kind_s == "enemy_hit" or kind_s == "player_hurt")
		var is_miss_n: bool = (kind_s == "miss")
		var is_remote_n: bool = (kind_s == "pvp_remote")
		var is_ally_n: bool = (kind_s == "ally" or is_remote_n) or bool(dn.get("small", false))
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

		# 100% GPU Transform Pop Scaling + Strictly 3 Fixed Integer Font Sizes (28, 34, 42)!
		var pop_sc: float = 1.0
		if is_total_n:
			var pt_f: float = float(dn.get("pump_t", 0.0))
			var pm_f: float = maxf(0.01, float(dn.get("pump_max", 0.22)))
			if pt_f > 0.0:
				var p_u: float = clampf(pt_f / pm_f, 0.0, 1.0)
				pop_sc = 1.0 + (0.14 + float(mini(stack_i, 3)) * 0.03) * sin(p_u * PI * 0.65)
		elif prog < 0.16:
			var pop_t: float = 1.0 - (prog / 0.16)
			pop_sc = 1.0 + (0.20 if is_crit_n else 0.12) * pop_t
		if is_remote_n:
			pop_sc *= 0.70
		elif is_heal_n:
			pop_sc *= 0.78

		var fs: int = 42 if (is_crit_n or is_total_n or is_brk_n) else (28 if (is_sub_n or is_ally_n or is_heal_n) else 34)
		var al: float = 1.0
		if is_sub_n:
			al = 0.94 if prog <= 0.38 else clampf((1.0 - (prog - 0.38) / 0.62) * 0.94, 0.0, 1.0)
		else:
			al = 1.0 if prog <= 0.72 else clampf(1.0 - (prog - 0.72) / 0.28, 0.0, 1.0)
		if is_remote_n:
			al *= 0.62
		var txt: String = str(dn.get("text", dn.get("txt", "")))
		var tsz: Vector2 = dmg_font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		var local_draw_p := Vector2(-tsz.x * 0.5 + (9.0 if is_gold_n else 0.0), tsz.y * 0.35)

		if is_crit_n and not (mob_cool_ov and (dn_total - dn_start) > 6):
			var burst_rx: float = maxf(tsz.x * 0.62 + (20.0 if is_exec_n else 16.0), 48.0 if is_exec_n else 44.0)
			var burst_ry: float = maxf(float(fs) * 0.85, 34.0 if is_exec_n else 30.0)
			_draw_ro_crit_starburst(ci, sp, burst_rx, burst_ry, al)
			if not mob_cool_ov and (is_exec_n or is_cnt_n):
				var fl_col_c: Color = Color(1.0, 0.42, 0.16) if is_exec_n else Color(0.36, 0.96, 1.0)
				AnimeVfx.draw_anime_star4(ci, sp, burst_rx * 0.92, burst_ry * 0.72, fl_col_c, al * 0.85, prog * 0.6)
		elif is_gold_n:
			var coin_c := Vector2(sp.x + local_draw_p.x - 13.0, sp.y - 1.0)
			ci.draw_circle(coin_c + Vector2(0.0, 2.0), 8.2, Color(0.0, 0.0, 0.0, al * 0.45))
			ci.draw_circle(coin_c, 8.2, Color(0.06, 0.04, 0.02, al * 0.96))
			ci.draw_circle(coin_c, 6.4, Color(1.0, 0.84, 0.16, al))
			ci.draw_circle(coin_c + Vector2(-1.6, -1.6), 2.4, Color(1.0, 0.99, 0.82, al * 0.95))

		var c: Color = dn.get("col", Color.WHITE) as Color
		if is_heal_n:
			c = Color(0.24, 1.00, 0.50)
		elif is_remote_n:
			c = Color(1.00, 0.46, 0.40)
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
		var out_w: int = 6 if is_heal_n else (8 if not is_crit_n else 9)
		ci.draw_set_transform(sp, 0.0, Vector2(pop_sc, pop_sc))
		if not fast_web_ov:
			ci.draw_string_outline(dmg_font, local_draw_p + Vector2(0.0, 3.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, out_w, Color(0.0, 0.0, 0.0, al * 0.45))
		_draw_fast_text(ci, dmg_font, local_draw_p, txt, fs, c, out_w, fast_web_ov)
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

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
				var lu_fs: int = 28
				var lu_sc: float = 1.0 + clampf(1.0 - lu_prog / 0.14, 0.0, 1.0) * 0.20
				var lu_txt: String = "LEVEL UP"
				var lu_sz: Vector2 = dmg_font.get_string_size(lu_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, lu_fs)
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
				ci.draw_set_transform(lu_sp, 0.0, Vector2(lu_sc, lu_sc))
				_draw_fast_text(ci, dmg_font, Vector2(-lu_sz.x * 0.5, lu_sz.y * 0.32), lu_txt, lu_fs, Color(1.0, 1.0, 1.0, lu_a), 8, fast_web_ov)
				ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 9B. TOPMOST Local Hero Self-HUD & Emerald Crown Pointer (ALWAYS ABOVE ALL Damage Numbers & Remote Units in 10v10/200v200 Brawls!)
	if not my_spec_ov and not hero_fx_top.is_empty():
		_draw_unit_heal_surge(ci, cam, sim.hero, float(hero_fx_top["pillar_t"]), t_now)
		_draw_player_foot_hud(ci, cam, font, sim.hero, true, false, t_now, gvg_on_ov, str(g.online_ws.my_team) if gvg_on_ov else "", false, clampf(float(hero_fx_top["heal_flash_t"]) / 0.42, 0.0, 1.0), float(hero_fx_top["heal_from_hp"]))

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
		var sh_y: float = float(su.get("elev_y", 0.0)) + (1.52 if su_mech else 1.20) + minf(sh_p * 0.10, 0.06)
		var sh_p3: Vector3 = sim_to_3d(su["pos"] as Vector2, sh_y)
		if cam.is_position_behind(sh_p3):
			continue
		var sk_font_h: Font = _get_cool_skill_font(font)
		var sh_sp: Vector2 = cam.unproject_position(sh_p3) + Vector2(0.0, (2.0 if (su_is_hero and has_lu_banner) else -6.0))
		var sh_fs: int = 22 if su_is_hero else 19
		var sh_sc: float = 1.0 + clampf(1.0 - sh_p / 0.12, 0.0, 1.0) * 0.16
		var sh_sz: Vector2 = sk_font_h.get_string_size(sh_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sh_fs)
		var sh_base: Color = _get_skill_branch_color(sh_txt, su_mech)
		var sh_col := Color(sh_base.r, sh_base.g, sh_base.b, sh_a)
		ci.draw_set_transform(sh_sp, 0.0, Vector2(sh_sc, sh_sc))
		if not fast_web_ov:
			ci.draw_string_outline(sk_font_h, Vector2(-sh_sz.x * 0.5 + 1.5, sh_sz.y * 0.30 + 2.5), sh_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sh_fs, 7, Color(0.0, 0.0, 0.0, sh_a * 0.58))
		_draw_fast_text(ci, sk_font_h, Vector2(-sh_sz.x * 0.5, sh_sz.y * 0.30), sh_txt, sh_fs, sh_col, 7, fast_web_ov)
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 12. Multi-Kill Streak Banner (`DOUBLE KILL!`, `TRIPLE KILL!`, `MASSACRE! x5`) — Combo Buff/Style Rank HUD REMOVED!
	var vp_sz_h: Vector2 = ci.get_viewport_rect().size
	if float(sim.multi_kill_banner_t) > 0.02 and not str(sim.multi_kill_banner_txt).is_empty():
		var mkt: float = float(sim.multi_kill_banner_t)
		var mk_p: float = clampf(1.0 - mkt / 1.95, 0.0, 1.0)
		var mk_a: float = clampf(mk_p / 0.09, 0.0, 1.0) if mk_p < 0.09 else (1.0 if mk_p < 0.72 else clampf(1.0 - (mk_p - 0.72) / 0.28, 0.0, 1.0))
		var mk_fs: int = 28
		var mk_sc: float = 1.0 + clampf(1.0 - mk_p / 0.14, 0.0, 1.0) * 0.22
		var mk_txt: String = str(sim.multi_kill_banner_txt)
		var mk_sz: Vector2 = dmg_font.get_string_size(mk_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, mk_fs)
		var mk_c := Vector2(vp_sz_h.x * 0.5, 140.0)
		var mk_col: Color = sim.multi_kill_banner_col as Color
		var mk_hw: float = mk_sz.x * 0.56 + 18.0
		ci.draw_line(Vector2(mk_c.x - mk_hw, mk_c.y - 4.0), Vector2(mk_c.x + mk_hw, mk_c.y - 4.0), Color(mk_col.r, mk_col.g, mk_col.b, 0.26 * mk_a), 20.0, true)
		ci.draw_set_transform(mk_c, 0.0, Vector2(mk_sc, mk_sc))
		_draw_fast_text(ci, dmg_font, Vector2(-mk_sz.x * 0.5, mk_sz.y * 0.28), mk_txt, mk_fs, Color(mk_col.r, mk_col.g, mk_col.b, mk_a), 8, fast_web_ov)
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 13. Symmetrical Peripheral Screen-Edge Vignette (Hit Red Edge + Low-HP <25% Heartbeat + Heal Jade-Gold Life Breath!)
	if not my_spec_ov:
		_draw_peripheral_screen_vignette(ci, vp_sz_h, sim.hero, t_now, dt_fx)
