class_name SkillIconAtlas
extends RefCounted
## Ragnarok-Online Style Vivid 56x56 Hand-Inked Skill Icon Generator (Cached Once!).
## Supports Asset-Swapping: Automatically loads `res://assets/skill_icons/<skill_id>.png` if present!

const IconAtlas := preload("res://scripts/ui/item_icon_atlas.gd")
const SZ: int = 56
const INK: Color = Color(0.10, 0.07, 0.06, 1.0)

static var _cache: Dictionary = {}


static func get_skill_icon(skill_id: String) -> Texture2D:
	if _cache.has(skill_id):
		return _cache[skill_id] as Texture2D
	var png_p: String = "res://assets/skill_icons/%s.png" % skill_id
	if ResourceLoader.exists(png_p):
		var ld: Texture2D = load(png_p) as Texture2D
		if ld != null:
			_cache[skill_id] = ld
			return ld
	var tex: Texture2D = _build_icon(skill_id)
	_cache[skill_id] = tex
	return tex


static func _build_icon(skill_id: String) -> ImageTexture:
	var fg := Image.create(SZ, SZ, false, Image.FORMAT_RGBA8)
	fg.fill(Color(0, 0, 0, 0))
	var bg_col: Color = _paint_skill(fg, skill_id)

	# Hand-ink dark border around painted emblem
	var out_fg := Image.create(SZ, SZ, false, Image.FORMAT_RGBA8)
	out_fg.fill(Color(0, 0, 0, 0))
	for y in range(SZ):
		for x in range(SZ):
			var p: Color = fg.get_pixel(x, y)
			if p.a > 0.35:
				out_fg.set_pixel(x, y, p)
			else:
				var near_s: bool = false
				for dy in range(-1, 2):
					for dx in range(-1, 2):
						var nx: int = x + dx; var ny: int = y + dy
						if nx >= 0 and ny >= 0 and nx < SZ and ny < SZ and fg.get_pixel(nx, ny).a > 0.45:
							near_s = true; break
					if near_s: break
				if near_s:
					out_fg.set_pixel(x, y, INK)

	# Rich Ragnarok-style glowing elemental square backdrop + inner bevel
	var img := Image.create(SZ, SZ, false, Image.FORMAT_RGBA8)
	var cen := Vector2(27.5, 27.5)
	var dark_bg: Color = bg_col.darkened(0.66)
	var hi_bg: Color = bg_col.lerp(Color(1.0, 0.96, 0.84), 0.25)
	for y in range(SZ):
		for x in range(SZ):
			var d: float = Vector2(float(x), float(y)).distance_to(cen) / 34.0
			var c: Color = dark_bg.lerp(hi_bg.darkened(0.18), clampf(1.0 - d * d, 0.0, 1.0) * 0.80)
			if x == 0 or y == 0 or x == SZ - 1 or y == SZ - 1:
				c = bg_col.lightened(0.25)
			elif x == 1 or y == 1:
				c = c.lightened(0.20)
			c.a = 1.0
			img.set_pixel(x, y, c)

	for y in range(SZ):
		for x in range(SZ):
			var p: Color = out_fg.get_pixel(x, y)
			if p.a > 0.01:
				var dst: Color = img.get_pixel(x, y)
				img.set_pixel(x, y, dst.lerp(Color(p.r, p.g, p.b, 1.0), p.a))

	return ImageTexture.create_from_image(img)


static func _px(img: Image, x: int, y: int, c: Color) -> void:
	if x < 0 or y < 0 or x >= SZ or y >= SZ: return
	var dst: Color = img.get_pixel(x, y)
	var oa: float = c.a + dst.a * (1.0 - c.a)
	if oa <= 0.001: return
	img.set_pixel(x, y, Color((c.r * c.a + dst.r * dst.a * (1.0 - c.a)) / oa, (c.g * c.a + dst.g * dst.a * (1.0 - c.a)) / oa, (c.b * c.a + dst.b * dst.a * (1.0 - c.a)) / oa, oa))


static func _cir(img: Image, cx: float, cy: float, r: float, c: Color) -> void:
	for y in range(maxi(0, int(floor(cy - r - 1))), mini(SZ, int(ceil(cy + r + 1)))):
		for x in range(maxi(0, int(floor(cx - r - 1))), mini(SZ, int(ceil(cx + r + 1)))):
			var d: float = Vector2(float(x) - cx, float(y) - cy).length()
			if d <= r:
				_px(img, x, y, Color(c.r, c.g, c.b, c.a * clampf((r - d) * 1.5, 0.0, 1.0)))


static func _lin(img: Image, a: Vector2, b: Vector2, th: float, c: Color) -> void:
	var st: int = maxi(2, int(ceil(a.distance_to(b) * 2.2)))
	for i in range(st + 1):
		var p: Vector2 = a.lerp(b, float(i) / float(st))
		_cir(img, p.x, p.y, maxf(0.8, th * 0.5), c)


static func _arc(img: Image, cx: float, cy: float, r: float, a0: float, a1: float, th: float, c: Color) -> void:
	var st: int = 24
	for i in range(st + 1):
		var a: float = lerpf(a0, a1, float(i) / float(st))
		_cir(img, cx + cos(a) * r, cy + sin(a) * r, th * 0.5, c)


static func _paint_skill(img: Image, sid: String) -> Color:
	var gold := Color(1.0, 0.84, 0.26)
	var fire := Color(1.0, 0.44, 0.16)
	var cyan := Color(0.28, 0.94, 1.0)
	var emerald := Color(0.30, 0.92, 0.46)
	var crimson := Color(0.96, 0.24, 0.26)
	var violet := Color(0.76, 0.42, 1.0)
	var white := Color(0.98, 0.99, 1.0)

	var silver := Color(0.84, 0.90, 0.98)
	var steel := Color(0.54, 0.60, 0.70)
	var dark_red := Color(0.74, 0.14, 0.24)

	match sid:
		# === 5 DEDICATED WEAPON NORMAL ATTACK ICONS (Slot 0 — NEVER duplicates Slot 1 Q!) ===
		"na_cutlass": # Dark Runeblade Knight Sword!
			_lin(img, Vector2(12, 44), Vector2(44, 12), 6.2, silver)
			_lin(img, Vector2(14, 42), Vector2(43, 13), 2.4, white)
			_lin(img, Vector2(16, 28), Vector2(28, 40), 5.2, crimson)
			_lin(img, Vector2(10, 46), Vector2(18, 38), 5.4, gold)
			_cir(img, 22, 34, 3.6, gold)
			return crimson
		"na_harpoon": # Grim Reaper Violet Scythe!
			_lin(img, Vector2(14, 46), Vector2(36, 12), 5.0, Color(0.46, 0.34, 0.62))
			_arc(img, 24, 24, 18.0, -1.35, 0.35, 6.8, violet)
			_arc(img, 24, 24, 18.0, -1.25, 0.25, 2.6, white)
			_cir(img, 35, 13, 4.2, cyan)
			return violet
		"na_steam_rifle": # Silver Demon-Hunter Rifle!
			_lin(img, Vector2(10, 38), Vector2(44, 16), 6.0, silver)
			_lin(img, Vector2(12, 36), Vector2(43, 16), 2.2, white)
			_lin(img, Vector2(10, 38), Vector2(18, 44), 6.2, Color(0.56, 0.36, 0.22))
			_cir(img, 45, 15, 5.2, cyan)
			_cir(img, 45, 15, 2.4, white)
			return Color(0.46, 0.72, 0.96)
		"na_brass_hammer": # Golden Paladin War-Hammer / Mace!
			_lin(img, Vector2(12, 44), Vector2(34, 22), 5.2, Color(0.62, 0.44, 0.20))
			_lin(img, Vector2(26, 12), Vector2(44, 30), 10.5, gold)
			_lin(img, Vector2(28, 14), Vector2(42, 28), 4.2, white)
			_cir(img, 35, 21, 4.5, cyan)
			return gold
		"na_tide_staff": # Nocturne Arcane Rune Staff!
			_lin(img, Vector2(14, 46), Vector2(36, 18), 4.8, Color(0.48, 0.36, 0.66))
			_arc(img, 37, 17, 10.0, -PI * 0.8, PI * 0.9, 4.4, gold)
			_cir(img, 37, 17, 6.2, violet)
			_cir(img, 37, 17, 3.0, cyan)
			return violet

		# === 5 RUNE-MECH NORMAL ATTACK ICONS (Cyan-Core Powered!) ===
		"na_mech_blade":
			_lin(img, Vector2(10, 44), Vector2(44, 10), 7.2, cyan)
			_lin(img, Vector2(13, 41), Vector2(43, 11), 3.0, white)
			_lin(img, Vector2(16, 28), Vector2(28, 40), 5.5, gold)
			_cir(img, 22, 34, 4.2, white)
			return cyan
		"na_mech_clanker":
			_lin(img, Vector2(12, 44), Vector2(34, 22), 5.6, steel)
			_lin(img, Vector2(24, 12), Vector2(44, 32), 11.5, cyan)
			_lin(img, Vector2(27, 15), Vector2(41, 29), 4.5, gold)
			_cir(img, 34, 22, 4.6, white)
			return cyan
		"na_mech_ranger":
			_lin(img, Vector2(13, 46), Vector2(36, 12), 5.2, steel)
			_arc(img, 24, 24, 18.5, -1.35, 0.38, 7.2, cyan)
			_arc(img, 24, 24, 18.5, -1.20, 0.25, 2.8, white)
			_cir(img, 36, 12, 4.5, gold)
			return cyan
		"na_mech_plasma":
			_lin(img, Vector2(10, 38), Vector2(42, 16), 6.8, steel)
			_lin(img, Vector2(14, 35), Vector2(42, 16), 3.0, cyan)
			_cir(img, 45, 14, 6.8, cyan)
			_cir(img, 45, 14, 3.2, white)
			return cyan
		"na_mech_orb":
			_arc(img, 28, 28, 17.0, 0.0, TAU, 4.0, cyan)
			_cir(img, 28, 28, 9.5, violet)
			_cir(img, 28, 28, 5.2, cyan)
			_cir(img, 28, 28, 2.6, white)
			return cyan

		# === 10 GOTHIC WEAPON SKILL ICONS (100% Matched to Actual Weapon & Visual VFX!) ===
		"cutlass_q": # ผ่าเสี้ยวรัตติกาล — Crimson-Silver Crescent Blade Slash!
			_arc(img, 23, 31, 19.0, -1.55, 0.85, 7.5, crimson)
			_arc(img, 23, 31, 19.0, -1.45, 0.75, 3.2, white)
			_lin(img, Vector2(10, 44), Vector2(38, 16), 5.2, silver)
			_lin(img, Vector2(12, 42), Vector2(37, 17), 2.2, white)
			return crimson
		"cutlass_e": # พายุดาบโลหิต — Crimson Blood Blade Whirlwind!
			_arc(img, 28, 28, 20.0, 0.0, TAU * 0.82, 6.5, crimson)
			_arc(img, 28, 28, 13.0, 1.4, TAU + 0.6, 5.5, dark_red)
			_arc(img, 28, 28, 20.0, 0.25, TAU * 0.70, 2.5, white)
			_cir(img, 28, 28, 5.2, gold)
			return crimson
		"harpoon_w": # โซ่ตรวนกระชากวิญญาณ — Violet Chain + Reaper Scythe Hook!
			for i in range(5):
				var p: Vector2 = Vector2(10, 46).lerp(Vector2(34, 22), float(i) / 4.0)
				_cir(img, p.x, p.y, 4.4, silver)
				_cir(img, p.x, p.y, 2.0, INK)
			_arc(img, 32, 22, 14.0, -1.8, 0.3, 6.2, violet)
			_arc(img, 32, 22, 14.0, -1.6, 0.15, 2.4, cyan)
			_cir(img, 35, 19, 3.6, white)
			return violet
		"harpoon_e": # ตราผนึกสุสาน — Violet-Cyan Hexagram Tomb Seal (NOT pirate anchor!)
			_arc(img, 28, 28, 19.0, 0.0, TAU, 4.4, violet)
			_lin(img, Vector2(28, 9), Vector2(12, 37), 3.6, cyan)
			_lin(img, Vector2(12, 37), Vector2(44, 37), 3.6, cyan)
			_lin(img, Vector2(44, 37), Vector2(28, 9), 3.6, cyan)
			_lin(img, Vector2(28, 47), Vector2(12, 19), 3.0, violet)
			_lin(img, Vector2(12, 19), Vector2(44, 19), 3.0, violet)
			_lin(img, Vector2(44, 19), Vector2(28, 47), 3.0, violet)
			_cir(img, 28, 28, 5.0, white)
			return violet
		"rifle_w": # Silver Railshot — Single Piercing Sniper Railgun Beam + Sonic Boom Rings!
			_lin(img, Vector2(9, 44), Vector2(47, 11), 6.2, cyan)
			_lin(img, Vector2(9, 44), Vector2(47, 11), 2.6, white)
			_arc(img, 24, 31, 8.5, 0.0, TAU, 2.8, cyan)
			_arc(img, 36, 20, 6.2, 0.0, TAU, 2.4, white)
			_cir(img, 11, 42, 5.8, gold)
			_cir(img, 11, 42, 2.8, white)
			return cyan
		"rifle_e": # โยนระเบิดรูนหน่วงเวลา — Glowing Amber Rune Bomb + Slow Zone Ring!
			_arc(img, 28, 36, 17.0, 0.0, TAU, 4.0, cyan)
			_cir(img, 28, 28, 12.5, fire)
			_cir(img, 28, 28, 7.5, gold)
			_cir(img, 28, 28, 3.6, white)
			_lin(img, Vector2(28, 8), Vector2(28, 16), 4.0, gold)
			_cir(img, 28, 9, 4.0, white)
			return fire
		"hammer_w": # ค้อนพิพากษาแตกเกราะ — Golden Paladin Hammer Shattering Shield!
			_lin(img, Vector2(10, 44), Vector2(30, 24), 5.4, Color(0.68, 0.48, 0.20))
			_lin(img, Vector2(22, 12), Vector2(40, 30), 10.0, gold)
			_lin(img, Vector2(24, 14), Vector2(38, 28), 3.8, white)
			_arc(img, 36, 26, 15.0, -0.7, 1.0, 4.8, fire)
			_lin(img, Vector2(38, 14), Vector2(46, 20), 3.6, white)
			return gold
		"hammer_e": # วิหารสะเทือนปฐพี — Golden Holy Quake Ring + Impact Pillar!
			_arc(img, 28, 33, 20.0, 0.0, TAU, 5.0, gold)
			_arc(img, 28, 33, 12.0, 0.0, TAU, 4.2, fire)
			_lin(img, Vector2(28, 8), Vector2(28, 31), 6.2, gold)
			_lin(img, Vector2(28, 10), Vector2(28, 30), 2.6, white)
			_cir(img, 28, 33, 5.5, white)
			return gold
		"staff_w": # วังวนเนโครดูดฝูง — Swirling Violet-Cyan Arcane Vortex!
			for t in range(32):
				var u: float = float(t) / 31.0
				var a: float = u * TAU * 1.85
				var r: float = lerpf(21.0, 3.0, u)
				_cir(img, 28 + cos(a) * r, 28 + sin(a) * r, 3.2, cyan.lerp(violet, u))
			_cir(img, 28, 28, 4.8, white)
			return violet
		"staff_e": # ทัณฑ์สายฟ้ารัตติกาล — Nocturne Sky Lightning Bolt!
			_lin(img, Vector2(34, 7), Vector2(20, 26), 6.4, violet)
			_lin(img, Vector2(20, 26), Vector2(34, 28), 6.4, cyan)
			_lin(img, Vector2(34, 28), Vector2(18, 48), 6.4, violet)
			_lin(img, Vector2(33, 9), Vector2(21, 26), 2.6, white)
			_lin(img, Vector2(33, 28), Vector2(19, 46), 2.6, white)
			return violet

		# === 10 RUNE-MECH SKILL ICONS (Cyan-Core Upgraded Visuals!) ===
		"clanker_slash_q":
			_arc(img, 23, 31, 19.0, -1.55, 0.85, 7.6, cyan)
			_arc(img, 23, 31, 19.0, -1.45, 0.75, 3.2, white)
			_lin(img, Vector2(10, 44), Vector2(39, 15), 5.4, gold)
			return cyan
		"clanker_storm_e":
			_arc(img, 28, 28, 20.0, 0.0, TAU * 0.85, 6.5, cyan)
			_arc(img, 28, 28, 12.5, 1.2, TAU + 0.5, 5.5, Color(0.18, 0.56, 1.0))
			_cir(img, 28, 28, 5.8, white)
			return cyan
		"mech_minigun_q": # หุ่นพาลาดิน Q — Rune Hammer Crush (FIXED: no longer rifle icon!)
			_lin(img, Vector2(10, 44), Vector2(30, 24), 5.6, steel)
			_lin(img, Vector2(22, 12), Vector2(40, 30), 10.5, cyan)
			_lin(img, Vector2(25, 15), Vector2(37, 27), 4.0, gold)
			_arc(img, 36, 26, 16.0, -0.7, 1.0, 4.8, white)
			return cyan
		"mech_quake_e":
			_arc(img, 28, 33, 20.0, 0.0, TAU, 5.2, cyan)
			_arc(img, 28, 33, 12.0, 0.0, TAU, 4.2, gold)
			_lin(img, Vector2(28, 8), Vector2(28, 31), 6.5, cyan)
			_cir(img, 28, 33, 5.8, white)
			return cyan
		"ranger_pull_q":
			for i in range(5):
				var p: Vector2 = Vector2(10, 46).lerp(Vector2(34, 22), float(i) / 4.0)
				_cir(img, p.x, p.y, 4.4, cyan)
				_cir(img, p.x, p.y, 2.0, INK)
			_arc(img, 32, 22, 14.5, -1.8, 0.3, 6.5, cyan)
			_arc(img, 32, 22, 14.5, -1.6, 0.15, 2.6, white)
			return cyan
		"ranger_wing_e":
			_arc(img, 28, 28, 19.0, 0.0, TAU, 4.6, cyan)
			_lin(img, Vector2(28, 9), Vector2(12, 37), 3.8, white)
			_lin(img, Vector2(12, 37), Vector2(44, 37), 3.8, white)
			_lin(img, Vector2(44, 37), Vector2(28, 9), 3.8, white)
			_cir(img, 28, 28, 5.6, cyan)
			return cyan
		"plasma_fan_q": # Plasma Railgun — Heavy Piercing Cyan-White Mech Rail Beam + Sonic Rings!
			_lin(img, Vector2(9, 44), Vector2(47, 11), 7.2, cyan)
			_lin(img, Vector2(9, 44), Vector2(47, 11), 3.0, white)
			_arc(img, 23, 32, 9.2, 0.0, TAU, 3.0, cyan)
			_arc(img, 36, 20, 6.8, 0.0, TAU, 2.6, white)
			_cir(img, 11, 42, 6.4, cyan)
			_cir(img, 11, 42, 3.0, white)
			return cyan
		"plasma_cannon_e":
			_arc(img, 28, 36, 17.5, 0.0, TAU, 4.2, cyan)
			_cir(img, 28, 28, 13.0, Color(0.18, 0.66, 1.0))
			_cir(img, 28, 28, 8.0, cyan)
			_cir(img, 28, 28, 4.0, white)
			return cyan
		"orb_vortex_q":
			for t in range(32):
				var u: float = float(t) / 31.0
				var a: float = u * TAU * 1.85
				var r: float = lerpf(21.0, 3.0, u)
				_cir(img, 28 + cos(a) * r, 28 + sin(a) * r, 3.4, white.lerp(cyan, u))
			_cir(img, 28, 28, 5.2, cyan)
			return cyan
		"orb_emp_e":
			_arc(img, 28, 28, 18.0, 0.0, TAU, 4.0, cyan)
			_lin(img, Vector2(34, 7), Vector2(20, 26), 6.5, cyan)
			_lin(img, Vector2(20, 26), Vector2(34, 28), 6.5, white)
			_lin(img, Vector2(34, 28), Vector2(18, 48), 6.5, cyan)
			return cyan
		"head_shield": # Captain Shield!
			_cir(img, 28, 28, 18.0, cyan)
			_cir(img, 28, 28, 12.5, Color(0.16, 0.36, 0.62))
			_lin(img, Vector2(28, 14), Vector2(28, 42), 4.0, gold)
			_lin(img, Vector2(16, 28), Vector2(40, 28), 4.0, gold)
			return cyan
		"head_focus": # Hawk Eye Crit!
			_arc(img, 28, 28, 16.0, 0.0, TAU, 4.2, gold)
			_lin(img, Vector2(8, 28), Vector2(48, 28), 3.0, cyan)
			_lin(img, Vector2(28, 8), Vector2(28, 48), 3.0, cyan)
			_cir(img, 28, 28, 5.0, fire)
			return gold
		"head_vanish": # Ghost Mist Vanish!
			_cir(img, 28, 26, 15.0, violet)
			_cir(img, 22, 24, 3.2, cyan)
			_cir(img, 34, 24, 3.2, cyan)
			_arc(img, 28, 38, 14.0, 0.2, PI - 0.2, 5.0, Color(0.86, 0.72, 1.0))
			return violet
		"head_medic": # Sea-Doctor Emerald Herbal Pulse!
			_cir(img, 28, 28, 17.0, emerald)
			_cir(img, 28, 28, 12.0, Color(0.10, 0.34, 0.26))
			_lin(img, Vector2(28, 16), Vector2(28, 40), 5.2, white)
			_lin(img, Vector2(16, 28), Vector2(40, 28), 5.2, white)
			return emerald
		"head_ironclad": # Heavy Ironclad Reactive Shield!
			_cir(img, 28, 28, 18.0, Color(0.72, 0.78, 0.86))
			_cir(img, 28, 28, 12.0, Color(0.24, 0.28, 0.36))
			_arc(img, 28, 28, 15.0, -PI * 0.8, PI * 0.2, 4.5, gold)
			_cir(img, 28, 28, 4.8, gold)
			return gold
		"chest_lifesteal": # Pirate Blood Fury!
			_cir(img, 28, 34, 13.0, crimson)
			_lin(img, Vector2(28, 10), Vector2(18, 30), 7.0, crimson)
			_lin(img, Vector2(28, 10), Vector2(38, 30), 7.0, crimson)
			_cir(img, 24, 31, 4.0, Color(1.0, 0.68, 0.68))
			return crimson
		"chest_fortress": # Paladin Spiked Thorns Shield!
			_cir(img, 28, 28, 18.0, Color(0.24, 0.54, 0.96))
			_cir(img, 28, 28, 12.5, Color(0.14, 0.24, 0.44))
			_lin(img, Vector2(28, 8), Vector2(28, 48), 4.2, gold)
			_lin(img, Vector2(8, 28), Vector2(48, 28), 4.2, gold)
			_cir(img, 28, 28, 5.5, white)
			return Color(0.28, 0.60, 1.0)
		"chest_frenzy": # Dark Rune Frenzy Blades!
			_lin(img, Vector2(12, 42), Vector2(28, 14), 6.0, violet)
			_lin(img, Vector2(26, 44), Vector2(42, 14), 6.0, gold)
			_cir(img, 36, 14, 5.0, white)
			return violet
		"chest_heal_zone": # Emerald Healing Sanctuary Ring!
			_arc(img, 28, 30, 19.0, 0.0, TAU, 4.8, emerald)
			_arc(img, 28, 30, 12.0, 0.0, TAU, 3.6, Color(0.72, 1.0, 0.82))
			_lin(img, Vector2(28, 17), Vector2(28, 41), 5.0, white)
			_lin(img, Vector2(16, 29), Vector2(40, 29), 5.0, white)
			return emerald
		"chest_bastion": # Bastion Steel Fortress + Taunt Crest!
			_cir(img, 28, 28, 19.0, Color(0.68, 0.74, 0.82))
			_cir(img, 28, 28, 13.5, Color(0.22, 0.26, 0.34))
			_lin(img, Vector2(18, 18), Vector2(38, 38), 4.5, gold)
			_lin(img, Vector2(38, 18), Vector2(18, 38), 4.5, gold)
			_cir(img, 28, 28, 6.0, fire)
			return gold
		"boot_dash": # Nocturne Shadow Boots: Crimson-Gold Blink Step!
			_lin(img, Vector2(10, 38), Vector2(36, 22), 7.0, crimson)
			_lin(img, Vector2(16, 44), Vector2(46, 26), 5.0, gold)
			_lin(img, Vector2(44, 20), Vector2(30, 12), 4.6, white)
			_lin(img, Vector2(44, 20), Vector2(34, 34), 4.6, white)
			_cir(img, 14, 38, 5.2, crimson)
			return crimson
		"boot_smoke": # Dark-Rune Smoke Step Boots!
			_cir(img, 18, 36, 10.0, Color(0.58, 0.54, 0.68))
			_cir(img, 30, 38, 11.0, Color(0.72, 0.66, 0.82))
			_cir(img, 38, 28, 9.5, Color(0.52, 0.48, 0.62))
			_cir(img, 24, 22, 10.5, gold)
			_cir(img, 24, 22, 5.0, Color(0.24, 0.18, 0.10))
			_lin(img, Vector2(12, 22), Vector2(36, 22), 3.2, gold)
			_lin(img, Vector2(24, 10), Vector2(24, 34), 3.2, gold)
			return violet
		"boot_heal": # Holy Blood-Step Boots (Gothic Crimson-Silver Dash + Heal Cross!)
			_lin(img, Vector2(10, 40), Vector2(32, 26), 6.8, Color(0.28, 0.58, 1.0))
			_lin(img, Vector2(14, 44), Vector2(38, 30), 4.2, white)
			_cir(img, 38, 20, 10.5, emerald)
			_lin(img, Vector2(38, 13), Vector2(38, 27), 3.8, white)
			_lin(img, Vector2(31, 20), Vector2(45, 20), 3.8, white)
			return emerald
		"buff_bastion": # High Bastion PvP Tower Crest!
			for y in range(22, 46):
				for x in range(14, 42):
					_px(img, x, y, Color(0.46, 0.52, 0.62))
			for bx in [14, 24, 34]:
				for y in range(13, 23):
					for x in range(bx, bx + 7):
						_px(img, x, y, gold)
			_lin(img, Vector2(14, 22), Vector2(42, 22), 3.5, gold)
			_lin(img, Vector2(28, 28), Vector2(28, 42), 5.0, cyan)
			return gold
		"boot_medic_stride": # Non-Dash Healer Sprint Aura!
			_arc(img, 28, 34, 17.0, 0.0, TAU, 4.2, emerald)
			_lin(img, Vector2(14, 24), Vector2(38, 16), 5.2, Color(0.56, 1.0, 0.72))
			_lin(img, Vector2(28, 24), Vector2(28, 44), 4.8, white)
			_lin(img, Vector2(18, 34), Vector2(38, 34), 4.8, white)
			return emerald
		"boot_iron_anchor": # Non-Dash Gothic Ironclad Fortress Boot (NO Pirate Anchor!)
			_cir(img, 28, 28, 18.0, Color(0.68, 0.74, 0.84))
			_cir(img, 28, 28, 12.0, Color(0.24, 0.28, 0.36))
			_lin(img, Vector2(28, 12), Vector2(28, 44), 5.0, gold)
			_lin(img, Vector2(16, 32), Vector2(40, 32), 5.2, gold)
			_cir(img, 28, 22, 4.8, white)
			return gold
		"buff_anti_heal": # Broken Crimson Heart / Cross (Anti-Heal -50% Debuff!)
			_cir(img, 28, 28, 16.0, Color(0.66, 0.14, 0.34))
			_lin(img, Vector2(28, 16), Vector2(28, 40), 4.8, Color(0.96, 0.54, 0.68))
			_lin(img, Vector2(16, 28), Vector2(40, 28), 4.8, Color(0.96, 0.54, 0.68))
			_lin(img, Vector2(12, 12), Vector2(44, 44), 5.0, crimson)
			_lin(img, Vector2(14, 14), Vector2(42, 42), 2.0, white)
			return crimson
		"potion_heal": # Ruby-Gold Healing & Shield Potion!
			_cir(img, 28, 34, 14.0, crimson)
			_cir(img, 24, 30, 4.5, Color(1.0, 0.72, 0.72))
			_lin(img, Vector2(28, 12), Vector2(28, 22), 7.5, Color(0.84, 0.94, 1.0))
			_lin(img, Vector2(22, 12), Vector2(34, 12), 4.5, gold)
			_lin(img, Vector2(28, 28), Vector2(28, 40), 3.2, white)
			_lin(img, Vector2(22, 34), Vector2(34, 34), 3.2, white)
			return crimson
		"roulette_slot": # Golden Steampunk Slot Machine [G]!
			_lin(img, Vector2(12, 16), Vector2(44, 16), 7.0, gold)
			_lin(img, Vector2(12, 38), Vector2(44, 38), 7.0, gold)
			_lin(img, Vector2(12, 16), Vector2(12, 38), 6.0, gold)
			_lin(img, Vector2(44, 16), Vector2(44, 38), 6.0, gold)
			_cir(img, 20, 27, 4.2, crimson)
			_cir(img, 28, 27, 4.2, cyan)
			_cir(img, 36, 27, 4.2, emerald)
			return gold
		"walk_style": # Captain Boot / Swagger Walk!
			_cir(img, 28, 16, 7.0, gold)
			_lin(img, Vector2(28, 24), Vector2(18, 44), 5.4, white)
			_lin(img, Vector2(28, 24), Vector2(38, 44), 5.4, cyan)
			return Color(0.42, 0.78, 0.94)
		"mob_atk":
			_lin(img, Vector2(12, 14), Vector2(42, 44), 5.6, crimson)
			_lin(img, Vector2(20, 10), Vector2(46, 36), 5.0, fire)
			_lin(img, Vector2(10, 24), Vector2(34, 46), 4.6, gold)
			return crimson
		"mob_sk1":
			_cir(img, 28, 28, 16.0, fire)
			_cir(img, 28, 28, 9.0, gold)
			_cir(img, 28, 28, 4.0, white)
			return fire
		"mob_sk2":
			_arc(img, 28, 28, 18.0, 0.0, TAU, 5.6, crimson)
			_lin(img, Vector2(14, 14), Vector2(42, 42), 5.2, gold)
			_lin(img, Vector2(42, 14), Vector2(14, 42), 5.2, gold)
			return crimson
		"buff_exp": # Distinct Glowing Emerald Up-Arrow + Golden Star (EXP Boost!)
			_lin(img, Vector2(28, 46), Vector2(28, 12), 8.5, emerald)
			_lin(img, Vector2(28, 10), Vector2(14, 24), 7.0, emerald)
			_lin(img, Vector2(28, 10), Vector2(42, 24), 7.0, emerald)
			_lin(img, Vector2(28, 43), Vector2(28, 16), 3.0, white)
			_cir(img, 42, 14, 5.2, gold)
			_cir(img, 42, 14, 2.2, white)
			return emerald
		"buff_drop": # Distinct Golden Treasure Chest Overflowing with Ruby & Coins (Drop Boost!)
			for y in range(24, 45):
				for x in range(11, 45):
					_px(img, x, y, Color(0.62, 0.36, 0.14))
			_lin(img, Vector2(11, 24), Vector2(45, 24), 5.0, gold)
			_lin(img, Vector2(11, 44), Vector2(45, 44), 4.2, gold)
			_lin(img, Vector2(28, 24), Vector2(28, 44), 5.0, gold)
			_cir(img, 19, 17, 5.2, gold)
			_cir(img, 28, 14, 6.0, Color(1.0, 0.32, 0.36))
			_cir(img, 37, 17, 5.2, cyan)
			_cir(img, 28, 33, 3.8, white)
			return gold
		"buff_haste": # Distinct Winged Brass Steam Boot + Wind Streaks (Speed + Heal!)
			_lin(img, Vector2(12, 38), Vector2(36, 38), 7.5, cyan)
			_lin(img, Vector2(16, 22), Vector2(20, 38), 7.5, cyan)
			_lin(img, Vector2(22, 18), Vector2(44, 12), 5.2, white)
			_lin(img, Vector2(26, 26), Vector2(46, 21), 4.6, gold)
			_lin(img, Vector2(8, 28), Vector2(14, 28), 3.0, white)
			_lin(img, Vector2(6, 36), Vector2(11, 36), 3.0, white)
			return cyan
		"buff_slot_box": # Distinct Golden 777 Slot Crate (Hold 1/1 -> Press [G]!)
			for y in range(12, 44):
				for x in range(10, 46):
					_px(img, x, y, Color(0.46, 0.24, 0.10))
			_lin(img, Vector2(10, 12), Vector2(46, 12), 4.6, gold)
			_lin(img, Vector2(10, 44), Vector2(46, 44), 4.6, gold)
			_lin(img, Vector2(10, 12), Vector2(10, 44), 4.6, gold)
			_lin(img, Vector2(46, 12), Vector2(46, 44), 4.6, gold)
			_cir(img, 19, 28, 4.6, crimson)
			_cir(img, 28, 28, 4.6, gold)
			_cir(img, 37, 28, 4.6, emerald)
			_cir(img, 28, 12, 4.5, white)
			return Color(1.0, 0.72, 0.16)
		"buff_overdrive": # Distinct Blazing Sun-Dragon Flame Aura (Overdrive Layer 3!)
			_arc(img, 28, 28, 19.0, 0.0, TAU, 5.2, fire)
			_cir(img, 28, 30, 12.0, fire)
			_lin(img, Vector2(28, 8), Vector2(20, 28), 6.2, gold)
			_lin(img, Vector2(28, 8), Vector2(36, 28), 6.2, gold)
			_cir(img, 28, 28, 6.2, white)
			return fire
		"buff_stacks": # Distinct 3 Glowing Amber Diamonds (Weapon Combo Stacks!)
			_cir(img, 16, 34, 6.5, gold)
			_cir(img, 40, 34, 6.5, gold)
			_cir(img, 28, 17, 7.5, fire)
			_cir(img, 28, 17, 3.2, white)
			return Color(1.0, 0.66, 0.18)
		"buff_armor_break": # Distinct Cracked Shield (Armor Break -20%!)
			_cir(img, 28, 28, 17.0, Color(0.55, 0.42, 0.24))
			_lin(img, Vector2(24, 10), Vector2(30, 24), 4.5, crimson)
			_lin(img, Vector2(30, 24), Vector2(22, 34), 4.5, crimson)
			_lin(img, Vector2(22, 34), Vector2(34, 46), 4.5, crimson)
			_lin(img, Vector2(24, 12), Vector2(29, 24), 1.8, white)
			return Color(0.92, 0.42, 0.18)
		"buff_stun": # Distinct Yellow Lightning Stars Halo (Stunned Debuff!)
			_arc(img, 28, 28, 16.0, 0.2, TAU - 0.4, 3.8, gold)
			_cir(img, 16, 18, 5.2, gold)
			_cir(img, 40, 20, 5.2, white)
			_cir(img, 28, 42, 5.2, crimson)
			_lin(img, Vector2(30, 12), Vector2(22, 28), 4.2, white)
			_lin(img, Vector2(22, 28), Vector2(32, 30), 4.2, gold)
			return Color(1.0, 0.34, 0.22)
		"buff_slow": # Distinct Ice Snowflake Crystal (Slow Debuff!)
			_lin(img, Vector2(28, 8), Vector2(28, 48), 4.6, cyan)
			_lin(img, Vector2(10, 18), Vector2(46, 38), 4.6, cyan)
			_lin(img, Vector2(46, 18), Vector2(10, 38), 4.6, cyan)
			_cir(img, 28, 28, 6.2, white)
			return Color(0.32, 0.72, 1.0)
		"buff_gvg_flag": # Distinct Crossed Guild Battle Flag (GvG Clarity / Siege!)
			_lin(img, Vector2(16, 46), Vector2(16, 10), 4.6, gold)
			for y in range(11, 29):
				for x in range(18, 44):
					if x < 44 - abs(y - 20):
						_px(img, x, y, Color(0.24, 0.62, 1.0))
			_cir(img, 28, 20, 4.8, gold)
			return Color(0.26, 0.60, 1.0)
		_:
			return IconAtlas._paint_foreground(img, sid)
	return gold
