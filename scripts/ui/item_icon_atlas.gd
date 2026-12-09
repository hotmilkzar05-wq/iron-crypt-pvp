class_name ItemIconAtlas
extends RefCounted
## High-Detail Hand-Inked 64x64 Procedural RPG Item Icon Atlas (Cached Once!).
## Supports 100% Asset-Swapping: Automatically loads `res://assets/icons/<item_id>.png` if present,
## otherwise paints a rich multi-layered shaded + inked RPG icon for ALL 24 items!

const ICON_SIZE: int = 64
const INK_COL: Color = Color(0.11, 0.08, 0.07, 1.0)

static var _cache: Dictionary = {}


static func get_icon(item_id: String, bg_tint: Color = Color(0.16, 0.20, 0.28)) -> Texture2D:
	var key: String = item_id
	if _cache.has(key):
		return _cache[key] as Texture2D

	# Asset-swappable custom PNG override!
	var png_path: String = "res://assets/icons/%s.png" % item_id
	if ResourceLoader.exists(png_path):
		var loaded: Texture2D = load(png_path) as Texture2D
		if loaded != null:
			_cache[key] = loaded
			return loaded

	var tex: Texture2D = _render_icon(item_id, bg_tint)
	_cache[key] = tex
	return tex


static func get_icon_sized(item_id: String, sz: int = 28, bg_tint: Color = Color(0.16, 0.20, 0.28)) -> Texture2D:
	var skey: String = "%s_%d" % [item_id, sz]
	if _cache.has(skey):
		return _cache[skey] as Texture2D
	var base: Texture2D = get_icon(item_id, bg_tint)
	if base == null:
		return null
	var img: Image = base.get_image().duplicate()
	img.resize(sz, sz, Image.INTERPOLATE_LANCZOS)
	var stex := ImageTexture.create_from_image(img)
	_cache[skey] = stex
	return stex


static func _render_icon(item_id: String, bg_tint: Color) -> ImageTexture:
	var fg := Image.create(ICON_SIZE, ICON_SIZE, false, Image.FORMAT_RGBA8)
	fg.fill(Color(0, 0, 0, 0))

	var accent: Color = _paint_foreground(fg, item_id)
	var outlined: Image = _apply_hand_ink_outline(fg, INK_COL)

	# Paint rich RPG studio vignette backdrop + subtle radial rim glow
	var final_img := Image.create(ICON_SIZE, ICON_SIZE, false, Image.FORMAT_RGBA8)
	var cen := Vector2(31.5, 31.5)
	var base_dark: Color = bg_tint.darkened(0.55)
	var glow_col: Color = accent.lerp(Color(1.0, 0.96, 0.84), 0.22)
	for y in range(ICON_SIZE):
		for x in range(ICON_SIZE):
			var d: float = Vector2(float(x), float(y)).distance_to(cen) / 38.0
			var g_f: float = clampf(1.0 - d * d, 0.0, 1.0)
			var c: Color = base_dark.lerp(glow_col.darkened(0.28), g_f * 0.65)
			# Subtle diagonal studio sheen
			var sheen: float = clampf(1.0 - absf(float(x + y) - 42.0) / 36.0, 0.0, 1.0) * 0.12
			c = c.lightened(sheen)
			c.a = 1.0
			final_img.set_pixel(x, y, c)

	# Soft drop shadow under icon silhouette
	for y in range(ICON_SIZE):
		for x in range(ICON_SIZE):
			var sx: int = x - 2
			var sy: int = y - 3
			if sx >= 0 and sy >= 0 and sx < ICON_SIZE and sy < ICON_SIZE:
				var sa: float = outlined.get_pixel(sx, sy).a
				if sa > 0.2:
					var cur: Color = final_img.get_pixel(x, y)
					final_img.set_pixel(x, y, cur.lerp(Color(0.03, 0.03, 0.05, 1.0), sa * 0.42))

	# Composite outlined icon onto backdrop
	for y in range(ICON_SIZE):
		for x in range(ICON_SIZE):
			var p: Color = outlined.get_pixel(x, y)
			if p.a > 0.01:
				var dst: Color = final_img.get_pixel(x, y)
				final_img.set_pixel(x, y, dst.lerp(Color(p.r, p.g, p.b, 1.0), p.a))

	return ImageTexture.create_from_image(final_img)


static func _apply_hand_ink_outline(src: Image, ink: Color) -> Image:
	var out := Image.create(ICON_SIZE, ICON_SIZE, false, Image.FORMAT_RGBA8)
	out.fill(Color(0, 0, 0, 0))
	for y in range(ICON_SIZE):
		for x in range(ICON_SIZE):
			var p: Color = src.get_pixel(x, y)
			if p.a > 0.35:
				out.set_pixel(x, y, p)
			else:
				var near_solid: bool = false
				for dy in range(-1, 2):
					for dx in range(-1, 2):
						if dx == 0 and dy == 0:
							continue
						var nx: int = x + dx
						var ny: int = y + dy
						if nx >= 0 and ny >= 0 and nx < ICON_SIZE and ny < ICON_SIZE:
							if src.get_pixel(nx, ny).a > 0.45:
								near_solid = true
								break
					if near_solid:
						break
				if near_solid:
					out.set_pixel(x, y, ink)
	return out


# === PIXEL PAINTING PRIMITIVES ===
static func _blend_px(img: Image, x: int, y: int, col: Color) -> void:
	if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
		return
	if col.a >= 0.99:
		img.set_pixel(x, y, col)
		return
	var dst: Color = img.get_pixel(x, y)
	var out_a: float = col.a + dst.a * (1.0 - col.a)
	if out_a <= 0.001:
		return
	var r: float = (col.r * col.a + dst.r * dst.a * (1.0 - col.a)) / out_a
	var g: float = (col.g * col.a + dst.g * dst.a * (1.0 - col.a)) / out_a
	var b: float = (col.b * col.a + dst.b * dst.a * (1.0 - col.a)) / out_a
	img.set_pixel(x, y, Color(r, g, b, out_a))


static func _circle(img: Image, cx: float, cy: float, r: float, col: Color) -> void:
	var x0: int = maxi(0, int(floor(cx - r - 1.0)))
	var x1: int = mini(ICON_SIZE - 1, int(ceil(cx + r + 1.0)))
	var y0: int = maxi(0, int(floor(cy - r - 1.0)))
	var y1: int = mini(ICON_SIZE - 1, int(ceil(cy + r + 1.0)))
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var d: float = Vector2(float(x) - cx, float(y) - cy).length()
			if d <= r:
				var aa: float = clampf((r - d) * 1.6, 0.0, 1.0)
				_blend_px(img, x, y, Color(col.r, col.g, col.b, col.a * aa))


static func _ellipse(img: Image, cx: float, cy: float, rx: float, ry: float, col: Color) -> void:
	var x0: int = maxi(0, int(floor(cx - rx - 1.0)))
	var x1: int = mini(ICON_SIZE - 1, int(ceil(cx + rx + 1.0)))
	var y0: int = maxi(0, int(floor(cy - ry - 1.0)))
	var y1: int = mini(ICON_SIZE - 1, int(ceil(cy + ry + 1.0)))
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var nx: float = (float(x) - cx) / maxf(0.1, rx)
			var ny: float = (float(y) - cy) / maxf(0.1, ry)
			var d: float = sqrt(nx * nx + ny * ny)
			if d <= 1.0:
				var aa: float = clampf((1.0 - d) * 4.0, 0.0, 1.0)
				_blend_px(img, x, y, Color(col.r, col.g, col.b, col.a * aa))


static func _rect(img: Image, x0: int, y0: int, w: int, h: int, col: Color) -> void:
	for y in range(maxi(0, y0), mini(ICON_SIZE, y0 + h)):
		for x in range(maxi(0, x0), mini(ICON_SIZE, x0 + w)):
			_blend_px(img, x, y, col)


static func _line(img: Image, a: Vector2, b: Vector2, thick: float, col: Color) -> void:
	var dist: float = a.distance_to(b)
	var steps: int = maxi(2, int(ceil(dist * 2.2)))
	var r: float = maxf(0.7, thick * 0.5)
	for i in range(steps + 1):
		var p: Vector2 = a.lerp(b, float(i) / float(steps))
		_circle(img, p.x, p.y, r, col)


static func _poly(img: Image, pts: Array, col: Color) -> void:
	if pts.size() < 3:
		return
	var min_x: int = ICON_SIZE; var max_x: int = 0
	var min_y: int = ICON_SIZE; var max_y: int = 0
	for p in pts:
		var v: Vector2 = p
		min_x = mini(min_x, int(floor(v.x)))
		max_x = maxi(max_x, int(ceil(v.x)))
		min_y = mini(min_y, int(floor(v.y)))
		max_y = maxi(max_y, int(ceil(v.y)))
	min_x = clampi(min_x, 0, ICON_SIZE - 1); max_x = clampi(max_x, 0, ICON_SIZE - 1)
	min_y = clampi(min_y, 0, ICON_SIZE - 1); max_y = clampi(max_y, 0, ICON_SIZE - 1)
	var n: int = pts.size()
	for y in range(min_y, max_y + 1):
		for x in range(min_x, max_x + 1):
			var inside: bool = false
			var j: int = n - 1
			for i in range(n):
				var pi: Vector2 = pts[i]
				var pj: Vector2 = pts[j]
				if ((pi.y > float(y)) != (pj.y > float(y))) and (float(x) < (pj.x - pi.x) * (float(y) - pi.y) / maxf(0.0001, (pj.y - pi.y)) + pi.x):
					inside = not inside
				j = i
			if inside:
				_blend_px(img, x, y, col)


static func _sparkle(img: Image, cx: float, cy: float, r: float, col: Color) -> void:
	_line(img, Vector2(cx - r, cy), Vector2(cx + r, cy), 1.4, col)
	_line(img, Vector2(cx, cy - r), Vector2(cx, cy + r), 1.4, col)
	_circle(img, cx, cy, 1.5, Color(1.0, 1.0, 1.0, col.a))


# === INDIVIDUAL HIGH-DETAIL ITEM PAINTERS ===
static func _paint_foreground(img: Image, item_id: String) -> Color:
	var gold := Color(0.98, 0.80, 0.28)
	var brass := Color(0.84, 0.62, 0.24)
	var brass_hi := Color(1.0, 0.90, 0.52)
	var steel := Color(0.82, 0.88, 0.94)
	var steel_dk := Color(0.50, 0.58, 0.68)
	var wood := Color(0.54, 0.34, 0.18)
	var leather := Color(0.42, 0.24, 0.14)
	var cyan := Color(0.32, 0.92, 1.0)
	var emerald := Color(0.28, 0.88, 0.44)
	var crimson := Color(0.84, 0.20, 0.24)
	var violet := Color(0.68, 0.38, 0.98)

	match item_id:
		# ==================== 5 WEAPONS ====================
		"cutlass":
			# Curved Pirate Cutlass Blade (thick belly + gleaming edge!)
			var blade_poly := [
				Vector2(21, 41), Vector2(35, 25), Vector2(49, 12), Vector2(54, 10),
				Vector2(52, 19), Vector2(41, 32), Vector2(26, 45)
			]
			_poly(img, blade_poly, steel)
			# Dark fuller spine
			_line(img, Vector2(23, 41), Vector2(49, 14), 3.0, steel_dk)
			# Gleaming white razor edge
			_line(img, Vector2(27, 44), Vector2(52, 18), 2.2, Color(0.98, 0.99, 1.0))
			_line(img, Vector2(52, 18), Vector2(54, 11), 2.0, Color(1.0, 1.0, 1.0))
			# Ornate Golden Brass D-Guard Basket
			_line(img, Vector2(18, 37), Vector2(29, 48), 5.0, brass)
			_line(img, Vector2(19, 38), Vector2(28, 47), 2.4, brass_hi)
			_line(img, Vector2(27, 47), Vector2(22, 54), 3.2, gold)
			_line(img, Vector2(22, 54), Vector2(14, 51), 3.2, gold)
			# Leather Grip + Ruby Pommel
			_line(img, Vector2(21, 43), Vector2(13, 51), 5.0, leather)
			_line(img, Vector2(19, 45), Vector2(16, 48), 2.0, wood.lightened(0.2))
			_circle(img, 12, 52, 4.0, gold)
			_circle(img, 12, 52, 2.0, crimson)
			_sparkle(img, 48, 15, 4.5, Color(1.0, 0.96, 0.72))
			return gold

		"harpoon":
			# Sea-Steel Shaft + Coiled Brass Rings
			_line(img, Vector2(11, 53), Vector2(44, 20), 4.6, wood)
			_line(img, Vector2(12, 52), Vector2(43, 21), 2.0, wood.lightened(0.2))
			for t in [0.22, 0.45, 0.68]:
				var rp: Vector2 = Vector2(11, 53).lerp(Vector2(44, 20), t)
				_circle(img, rp.x, rp.y, 3.3, brass)
				_circle(img, rp.x - 0.8, rp.y - 0.8, 1.2, brass_hi)
			# Trident / Barbed Harpoon Head with Glowing Aqua Edge!
			var tip_main := [Vector2(38, 22), Vector2(54, 10), Vector2(46, 26), Vector2(41, 24)]
			_poly(img, tip_main, cyan)
			_line(img, Vector2(42, 22), Vector2(53, 11), 2.4, Color(0.92, 1.0, 1.0))
			# Side Barbs
			_poly(img, [Vector2(36, 26), Vector2(44, 10), Vector2(41, 21)], steel)
			_poly(img, [Vector2(39, 28), Vector2(54, 20), Vector2(43, 24)], steel)
			# Brass Chain hanging from grip
			for ci in range(4):
				_circle(img, 16 + ci * 4, 52 + (ci % 2) * 2, 2.3, gold)
			_sparkle(img, 51, 13, 4.2, cyan)
			return cyan

		"steam_rifle":
			# Carved Wooden Stock
			_poly(img, [Vector2(8, 49), Vector2(24, 36), Vector2(28, 42), Vector2(14, 55), Vector2(9, 53)], wood)
			_line(img, Vector2(11, 49), Vector2(23, 39), 2.2, wood.lightened(0.22))
			# Heavy Brass Steam Barrel + Flared Blunderbuss Muzzle
			_line(img, Vector2(23, 39), Vector2(51, 16), 7.4, brass)
			_line(img, Vector2(24, 38), Vector2(50, 16), 3.0, brass_hi)
			_poly(img, [Vector2(47, 13), Vector2(54, 11), Vector2(55, 20), Vector2(49, 20)], gold)
			# Glowing Cyan Steam Pressure Boiler Tube Under Barrel
			_line(img, Vector2(28, 41), Vector2(46, 26), 5.6, cyan)
			_line(img, Vector2(29, 40), Vector2(45, 26), 2.0, Color(0.92, 1.0, 1.0))
			# Brass Gear Mechanism & Trigger Guard
			_circle(img, 26, 39, 5.2, gold)
			_circle(img, 26, 39, 2.2, leather)
			_circle(img, 23, 45, 3.0, brass)
			_sparkle(img, 54, 12, 4.8, cyan)
			return Color(0.92, 0.68, 0.30)

		"brass_hammer":
			# Riveted Heavy Oak Handle
			_line(img, Vector2(12, 52), Vector2(40, 24), 5.6, wood)
			_line(img, Vector2(13, 51), Vector2(39, 25), 2.0, wood.lightened(0.18))
			_circle(img, 12, 52, 4.2, brass)
			# Massive Twin-Faced Steampunk Brass Warhammer Head!
			var hhead := [
				Vector2(26, 17), Vector2(38, 9), Vector2(55, 26), Vector2(47, 38),
				Vector2(40, 34), Vector2(30, 24)
			]
			_poly(img, hhead, brass)
			# Polished Top Bevel & Steel Impact Plates
			_poly(img, [Vector2(27, 17), Vector2(37, 10), Vector2(42, 15), Vector2(32, 22)], brass_hi)
			_line(img, Vector2(27, 18), Vector2(38, 10), 4.0, steel)
			_line(img, Vector2(46, 37), Vector2(54, 26), 4.0, steel)
			# Glowing Molten-Steam Core Gear in Center of Hammer
			_circle(img, 40, 24, 6.2, Color(0.32, 0.20, 0.10))
			_circle(img, 40, 24, 4.4, Color(1.0, 0.46, 0.16))
			_circle(img, 40, 24, 2.0, Color(1.0, 0.92, 0.56))
			_sparkle(img, 40, 24, 5.0, Color(1.0, 0.80, 0.32))
			return Color(1.0, 0.62, 0.20)

		"tide_staff":
			# Curved Mystic Sea-Wood Staff
			_line(img, Vector2(12, 54), Vector2(40, 26), 4.8, Color(0.34, 0.24, 0.44))
			_line(img, Vector2(13, 53), Vector2(39, 27), 2.0, Color(0.52, 0.40, 0.66))
			# Fluttering Red & Gold Talisman Ribbon
			_poly(img, [Vector2(34, 32), Vector2(40, 34), Vector2(44, 49), Vector2(37, 46)], crimson)
			_line(img, Vector2(38, 35), Vector2(41, 45), 1.8, gold)
			# Golden Crescent Fin Cradle
			_circle(img, 45, 19, 10.5, gold)
			_circle(img, 48, 16, 8.2, Color(0, 0, 0, 0))
			# Floating Arcane Violet-Cyan Tide Orb
			_circle(img, 46, 18, 7.2, violet)
			_circle(img, 46, 18, 5.2, cyan)
			_circle(img, 44, 16, 2.5, Color(1.0, 1.0, 1.0))
			_sparkle(img, 49, 13, 4.5, Color(0.86, 0.68, 1.0))
			return violet

		# ==================== 3 HEADS ====================
		"captain_hat":
			# Dramatic Crimson Feather Plume!
			_poly(img, [Vector2(42, 22), Vector2(56, 9), Vector2(57, 17), Vector2(46, 28)], crimson)
			_line(img, Vector2(44, 24), Vector2(54, 12), 1.8, Color(1.0, 0.64, 0.56))
			# Tricorn Navy Pirate Crown
			var crown := [Vector2(14, 34), Vector2(22, 16), Vector2(32, 14), Vector2(44, 18), Vector2(50, 34)]
			_poly(img, crown, Color(0.16, 0.22, 0.36))
			_poly(img, [Vector2(20, 20), Vector2(32, 16), Vector2(41, 20), Vector2(36, 30), Vector2(24, 30)], Color(0.24, 0.32, 0.48))
			# Wide Upturned Pirate Brim + Thick Gold Trim
			_ellipse(img, 32, 39, 25, 9, Color(0.14, 0.18, 0.30))
			_line(img, Vector2(8, 39), Vector2(32, 46), 3.2, gold)
			_line(img, Vector2(32, 46), Vector2(56, 39), 3.2, gold)
			_line(img, Vector2(15, 32), Vector2(49, 32), 3.6, crimson)
			# Golden Compass/Skull Emblem in Front
			_circle(img, 32, 27, 5.4, gold)
			_circle(img, 32, 27, 3.0, brass_hi)
			_circle(img, 32, 27, 1.4, crimson)
			return gold

		"steam_goggles":
			# Stitched Leather Aviator Cap
			_ellipse(img, 32, 30, 21, 18, leather)
			_ellipse(img, 32, 25, 16, 11, wood.lightened(0.1))
			# Strap & Brass Gear Sideplate
			_rect(img, 9, 30, 46, 8, leather.darkened(0.2))
			_circle(img, 12, 34, 4.5, brass)
			_circle(img, 52, 34, 4.5, brass)
			# Twin Big Brass-Rimmed Glowing Cyan Optical Lenses!
			for gx in [22.0, 42.0]:
				_circle(img, gx, 34, 9.5, brass)
				_circle(img, gx, 34, 7.4, Color(0.10, 0.24, 0.32))
				_circle(img, gx, 34, 6.2, cyan)
				_circle(img, gx - 2.2, 31.8, 2.4, Color(0.95, 1.0, 1.0))
			_line(img, Vector2(30, 34), Vector2(34, 34), 3.6, gold)
			_sparkle(img, 45, 29, 3.5, Color(1.0, 1.0, 1.0))
			return cyan

		"ghost_hood":
			# Mystic Violet Draped Hood + Mantle
			_poly(img, [Vector2(10, 52), Vector2(15, 22), Vector2(32, 10), Vector2(49, 22), Vector2(54, 52), Vector2(32, 56)], Color(0.32, 0.18, 0.50))
			_poly(img, [Vector2(18, 24), Vector2(32, 14), Vector2(46, 24), Vector2(44, 46), Vector2(20, 46)], Color(0.14, 0.08, 0.24))
			# Glowing Spectral Eyes inside Hood
			_ellipse(img, 26, 33, 3.2, 2.0, cyan)
			_ellipse(img, 38, 33, 3.2, 2.0, cyan)
			# Golden Trim & Talisman Brow Seal
			_line(img, Vector2(16, 24), Vector2(32, 12), 2.8, gold)
			_line(img, Vector2(32, 12), Vector2(48, 24), 2.8, gold)
			_rect(img, 29, 14, 6, 10, gold)
			_rect(img, 30, 16, 4, 6, crimson)
			_sparkle(img, 14, 18, 3.6, violet)
			_sparkle(img, 50, 18, 3.6, cyan)
			return violet

		# ==================== 3 CHESTS ====================
		"pirate_coat":
			# Crimson Pirate Captain Longcoat with Flair!
			_poly(img, [Vector2(16, 16), Vector2(48, 16), Vector2(54, 54), Vector2(36, 54), Vector2(32, 42), Vector2(28, 54), Vector2(10, 54)], crimson)
			# Sleeves
			_poly(img, [Vector2(16, 16), Vector2(7, 36), Vector2(14, 40), Vector2(21, 25)], crimson.darkened(0.14))
			_poly(img, [Vector2(48, 16), Vector2(57, 36), Vector2(50, 40), Vector2(43, 25)], crimson.darkened(0.14))
			# White Cravat + Gold Lapels
			_poly(img, [Vector2(26, 15), Vector2(38, 15), Vector2(32, 30)], Color(0.96, 0.95, 0.90))
			_line(img, Vector2(23, 18), Vector2(29, 34), 3.0, gold)
			_line(img, Vector2(41, 18), Vector2(35, 34), 3.0, gold)
			# Golden Shoulder Epaulets
			_ellipse(img, 16, 18, 6.5, 3.8, gold)
			_ellipse(img, 48, 18, 6.5, 3.8, gold)
			# Leather Sash Belt + Brass Buckle + Buttons
			_rect(img, 18, 35, 28, 6, leather)
			_rect(img, 28, 34, 8, 8, gold)
			_rect(img, 30, 36, 4, 4, leather)
			for by in [24, 30]:
				_circle(img, 25, by, 1.8, brass_hi)
				_circle(img, 39, by, 1.8, brass_hi)
			return crimson

		"brass_plate":
			# Heavy Steampunk Brass Cuirass + Shoulder Pauldrons
			_poly(img, [Vector2(17, 16), Vector2(47, 16), Vector2(44, 52), Vector2(32, 56), Vector2(20, 52)], brass)
			_poly(img, [Vector2(20, 19), Vector2(44, 19), Vector2(41, 36), Vector2(23, 36)], brass_hi)
			# Twin Rounded Layered Pauldrons
			_circle(img, 14, 22, 9.0, brass)
			_circle(img, 14, 20, 6.0, brass_hi)
			_circle(img, 50, 22, 9.0, brass)
			_circle(img, 50, 20, 6.0, brass_hi)
			# Armored Rib Plates
			for ry in [39, 45, 50]:
				_line(img, Vector2(21, ry), Vector2(43, ry), 2.5, steel_dk)
			# Glowing Cyan Steam-Gear Reactor in Chest!
			_circle(img, 32, 28, 7.4, Color(0.28, 0.22, 0.14))
			_circle(img, 32, 28, 5.2, gold)
			_circle(img, 32, 28, 3.2, cyan)
			_circle(img, 31, 27, 1.3, Color.WHITE)
			return gold

		"talisman_robe":
			# Indigo Mystic Eastern Robe
			_poly(img, [Vector2(18, 15), Vector2(46, 15), Vector2(54, 54), Vector2(10, 54)], Color(0.22, 0.28, 0.56))
			_poly(img, [Vector2(18, 15), Vector2(6, 36), Vector2(16, 42), Vector2(23, 25)], Color(0.28, 0.34, 0.66))
			_poly(img, [Vector2(46, 15), Vector2(58, 36), Vector2(48, 42), Vector2(41, 25)], Color(0.28, 0.34, 0.66))
			# Diagonal Collar & Glowing Arcane Sash
			_line(img, Vector2(24, 15), Vector2(36, 32), 4.0, violet)
			_line(img, Vector2(40, 15), Vector2(28, 32), 4.0, Color(0.88, 0.72, 1.0))
			_rect(img, 17, 34, 30, 7, violet)
			# Yellow & Red Spirit Talisman Strips Hanging from Belt!
			for tx in [22, 30, 38]:
				_rect(img, tx, 38, 5, 14, Color(0.98, 0.84, 0.34))
				_line(img, Vector2(tx + 2.5, 40), Vector2(tx + 2.5, 50), 1.6, crimson)
			_sparkle(img, 32, 24, 4.0, cyan)
			return violet

		# ==================== 3 BOOTS ====================
		"captain_boots":
			# Pair of Tall Folded-Cuff Pirate Boots!
			for ox in [-10, 10]:
				var cx: int = 32 + ox
				_rect(img, cx - 7, 16, 14, 28, leather)
				_poly(img, [Vector2(cx - 8, 40), Vector2(cx + 12, 42), Vector2(cx + 13, 50), Vector2(cx - 8, 50)], leather.darkened(0.18))
				# Folded Top Cuff
				_poly(img, [Vector2(cx - 9, 14), Vector2(cx + 9, 14), Vector2(cx + 8, 24), Vector2(cx - 8, 24)], wood)
				# Gold Buckle & Trim
				_rect(img, cx - 6, 35, 13, 4, gold)
				_rect(img, cx - 2, 34, 5, 6, brass_hi)
			return wood

		"gear_boots":
			# Steampunk Armored Brass Boots with Steam Jets!
			for ox in [-10, 10]:
				var cx: int = 32 + ox
				_rect(img, cx - 7, 16, 14, 28, brass)
				_rect(img, cx - 5, 18, 6, 22, brass_hi)
				_poly(img, [Vector2(cx - 8, 40), Vector2(cx + 12, 42), Vector2(cx + 13, 50), Vector2(cx - 8, 50)], steel_dk)
				# Spinning Cog Ankle-Guard + Steam Plume!
				_circle(img, cx - 6, 36, 5.2, gold)
				_circle(img, cx - 6, 36, 2.2, cyan)
			_sparkle(img, 16, 46, 3.8, cyan)
			return brass

		"wave_boots":
			# Aquatic Teal Boots with Glowing Wave-Fins!
			for ox in [-10, 10]:
				var cx: int = 32 + ox
				_rect(img, cx - 6, 18, 13, 26, Color(0.16, 0.56, 0.74))
				_poly(img, [Vector2(cx - 7, 40), Vector2(cx + 12, 43), Vector2(cx + 12, 50), Vector2(cx - 7, 50)], Color(0.12, 0.42, 0.62))
				# Winged Wave Fin on Heel
				_poly(img, [Vector2(cx - 6, 24), Vector2(cx - 15, 15), Vector2(cx - 13, 28), Vector2(cx - 6, 32)], cyan)
				_line(img, Vector2(cx - 6, 20), Vector2(cx + 7, 20), 3.0, Color(0.92, 0.98, 1.0))
			_sparkle(img, 42, 18, 4.0, cyan)
			return cyan

		# ==================== 4 FLYING PETS ====================
		"clockwork_parrot":
			# Mechanical Wings (Emerald + Gold)
			_poly(img, [Vector2(26, 32), Vector2(7, 20), Vector2(10, 35), Vector2(24, 40)], emerald)
			_poly(img, [Vector2(38, 32), Vector2(57, 20), Vector2(54, 35), Vector2(40, 40)], emerald)
			# Golden Brass Body & Cute Head
			_ellipse(img, 32, 36, 12, 14, gold)
			_circle(img, 32, 22, 10.5, brass_hi)
			# Red Crest Feathers
			_poly(img, [Vector2(28, 13), Vector2(32, 5), Vector2(37, 13)], crimson)
			# Curved Hooked Beak
			_poly(img, [Vector2(30, 23), Vector2(38, 25), Vector2(33, 30)], Color(0.98, 0.56, 0.16))
			# Expressive Eye & Belly Gear
			_circle(img, 28, 21, 3.0, Color.WHITE)
			_circle(img, 28.5, 21, 1.8, INK_COL)
			_circle(img, 32, 39, 5.0, brass)
			_circle(img, 32, 39, 2.2, cyan)
			return gold

		"gold_firefly":
			# Shimmering Sunlit Wings
			_ellipse(img, 19, 24, 13, 7, Color(1.0, 0.96, 0.68, 0.88))
			_ellipse(img, 45, 24, 13, 7, Color(1.0, 0.96, 0.68, 0.88))
			# Radiant Lantern Tail + Cute Golden Body
			_circle(img, 32, 43, 10.5, Color(1.0, 0.84, 0.22))
			_circle(img, 32, 43, 6.8, Color(1.0, 0.98, 0.72))
			_circle(img, 32, 27, 9.0, Color(0.96, 0.68, 0.20))
			_circle(img, 28.5, 26, 2.3, INK_COL)
			_circle(img, 35.5, 26, 2.3, INK_COL)
			_circle(img, 28, 25, 0.9, Color.WHITE)
			_circle(img, 35, 25, 0.9, Color.WHITE)
			_sparkle(img, 32, 43, 6.0, Color.WHITE)
			return Color(1.0, 0.88, 0.26)

		"mini_naga":
			# Curled Emerald Dragon Body
			_line(img, Vector2(18, 48), Vector2(44, 48), 8.5, Color(0.14, 0.78, 0.64))
			_line(img, Vector2(44, 48), Vector2(46, 36), 8.0, Color(0.16, 0.84, 0.68))
			_line(img, Vector2(46, 36), Vector2(32, 32), 9.0, Color(0.20, 0.92, 0.76))
			# Golden Belly Scales
			_line(img, Vector2(22, 48), Vector2(42, 48), 3.4, gold)
			# Cute Naga Head + Golden Horns + Crimson Fin Crest
			_circle(img, 29, 25, 11.0, Color(0.20, 0.90, 0.74))
			_poly(img, [Vector2(21, 17), Vector2(16, 7), Vector2(25, 14)], gold)
			_poly(img, [Vector2(37, 17), Vector2(42, 7), Vector2(33, 14)], gold)
			_poly(img, [Vector2(26, 15), Vector2(29, 8), Vector2(32, 15)], crimson)
			# Big Bright Gold Eyes
			_circle(img, 24.5, 24, 3.2, Color(1.0, 0.94, 0.36))
			_circle(img, 33.5, 24, 3.2, Color(1.0, 0.94, 0.36))
			_circle(img, 24.5, 24, 1.5, INK_COL)
			_circle(img, 33.5, 24, 1.5, INK_COL)
			_sparkle(img, 48, 22, 4.0, cyan)
			return Color(0.20, 0.92, 0.76)

		"ghost_lantern":
			# Floating Spectral Paper Lantern with Flame Halo!
			_circle(img, 32, 33, 18.0, Color(0.76, 0.36, 1.0, 0.35))
			_ellipse(img, 32, 33, 14, 16, violet)
			_ellipse(img, 32, 33, 10, 12, Color(0.86, 0.66, 1.0))
			# Golden Caps + Hanging Tassel
			_rect(img, 22, 14, 20, 5, gold)
			_rect(img, 24, 47, 16, 4, gold)
			_line(img, Vector2(32, 51), Vector2(32, 58), 3.4, crimson)
			# Playful Glowing Eyes
			_ellipse(img, 27, 32, 2.8, 3.6, cyan)
			_ellipse(img, 37, 32, 2.8, 3.6, cyan)
			_sparkle(img, 16, 20, 4.0, cyan)
			return violet

		"medic_tricorne":
			# Sea-Doctor Emerald Tricorne Hat with Crisp White Healing Cross!
			_ellipse(img, 32, 42, 24, 9, Color(0.14, 0.44, 0.34))
			_poly(img, [Vector2(14, 40), Vector2(22, 16), Vector2(42, 16), Vector2(50, 40)], Color(0.18, 0.54, 0.42))
			_rect(img, 18, 34, 28, 5, gold)
			_line(img, Vector2(32, 20), Vector2(32, 32), 4.0, Color.WHITE)
			_line(img, Vector2(26, 26), Vector2(38, 26), 4.0, Color.WHITE)
			_sparkle(img, 46, 16, 4.0, emerald)
			return emerald

		"ironclad_helm":
			# Heavy Steel Bastion Greathelm with Golden Visor Trim!
			_rect(img, 16, 16, 32, 34, steel_dk)
			_poly(img, [Vector2(16, 20), Vector2(32, 10), Vector2(48, 20), Vector2(46, 48), Vector2(18, 48)], steel)
			_rect(img, 20, 28, 24, 5, Color(0.10, 0.12, 0.16))
			_line(img, Vector2(32, 12), Vector2(32, 48), 3.6, gold)
			_line(img, Vector2(18, 26), Vector2(46, 26), 2.8, gold)
			_sparkle(img, 44, 14, 3.8, brass_hi)
			return gold

		"herbal_coat":
			# Sea-Doctor Emerald Coat with Herbal Satchel & Healing Cross!
			_poly(img, [Vector2(16, 14), Vector2(48, 14), Vector2(54, 50), Vector2(10, 50)], Color(0.14, 0.50, 0.38))
			_poly(img, [Vector2(24, 14), Vector2(40, 14), Vector2(37, 50), Vector2(27, 50)], Color(0.88, 0.96, 0.90))
			_line(img, Vector2(32, 22), Vector2(32, 38), 4.4, emerald)
			_line(img, Vector2(24, 30), Vector2(40, 30), 4.4, emerald)
			_rect(img, 14, 38, 36, 5, leather)
			_circle(img, 32, 40, 3.8, gold)
			return emerald

		"bastion_cuirass":
			# Ultra-Heavy Riveted Steel & Brass Fortress Plate Armor!
			_poly(img, [Vector2(12, 14), Vector2(52, 14), Vector2(46, 50), Vector2(18, 50)], steel_dk)
			_poly(img, [Vector2(16, 18), Vector2(48, 18), Vector2(43, 46), Vector2(21, 46)], steel)
			_circle(img, 14, 20, 8.0, brass)
			_circle(img, 50, 20, 8.0, brass)
			_line(img, Vector2(32, 18), Vector2(32, 46), 4.2, gold)
			_line(img, Vector2(18, 30), Vector2(46, 30), 4.2, gold)
			_circle(img, 32, 30, 5.5, gold)
			return gold

		"medic_stride_boots":
			# Non-Dash Emerald Healer Stride Boots with Leaf Wings!
			_poly(img, [Vector2(20, 14), Vector2(36, 14), Vector2(36, 40), Vector2(52, 42), Vector2(52, 50), Vector2(18, 50)], Color(0.16, 0.54, 0.40))
			_rect(img, 19, 14, 18, 6, gold)
			_line(img, Vector2(28, 25), Vector2(28, 35), 3.4, Color.WHITE)
			_line(img, Vector2(23, 30), Vector2(33, 30), 3.4, Color.WHITE)
			_poly(img, [Vector2(18, 24), Vector2(8, 16), Vector2(16, 32)], emerald.lightened(0.2))
			return emerald

		"iron_anchor_boots":
			# Non-Dash Heavy Ironclad Anchor Greaves!
			_poly(img, [Vector2(18, 12), Vector2(38, 12), Vector2(38, 38), Vector2(52, 40), Vector2(52, 52), Vector2(16, 52)], steel_dk)
			_poly(img, [Vector2(21, 16), Vector2(35, 16), Vector2(35, 42), Vector2(48, 44), Vector2(48, 49), Vector2(20, 49)], steel)
			_rect(img, 18, 12, 20, 6, gold)
			_rect(img, 16, 46, 36, 6, brass)
			_circle(img, 28, 30, 4.2, gold)
			return gold

		# ==================== 6 MATERIALS & FORGE STONES ====================
		"emerald_wood":
			# Stacked Glowing Emerald Timber Logs + Leaf Sprout
			for pos_l in [Vector2(24, 42), Vector2(40, 42), Vector2(32, 30)]:
				_line(img, pos_l + Vector2(-12, 4), pos_l + Vector2(10, -8), 11.0, Color(0.32, 0.56, 0.28))
				_circle(img, pos_l.x + 10, pos_l.y - 8, 5.6, Color(0.84, 0.78, 0.48))
				_circle(img, pos_l.x + 10, pos_l.y - 8, 2.8, emerald)
			_poly(img, [Vector2(30, 22), Vector2(22, 10), Vector2(35, 14)], emerald.lightened(0.2))
			_sparkle(img, 42, 16, 4.0, emerald)
			return emerald

		"steam_crystal":
			# Faceted Cyan Crystal Cluster!
			_poly(img, [Vector2(18, 48), Vector2(12, 26), Vector2(20, 18), Vector2(28, 48)], cyan.darkened(0.15))
			_poly(img, [Vector2(36, 48), Vector2(44, 22), Vector2(52, 28), Vector2(46, 48)], cyan.darkened(0.10))
			_poly(img, [Vector2(24, 52), Vector2(26, 16), Vector2(33, 8), Vector2(41, 18), Vector2(40, 52)], cyan)
			_poly(img, [Vector2(27, 46), Vector2(28, 18), Vector2(33, 11), Vector2(34, 46)], Color(0.86, 0.99, 1.0))
			_sparkle(img, 33, 12, 5.0, Color.WHITE)
			return cyan

		"gold_scale":
			# Overlapping Radiant Sea-Dragon Golden Scales
			for row_i in range(3):
				for col_i in range(2 + (row_i % 2)):
					var sx: float = 24.0 + float(col_i) * 16.0 - float(row_i % 2) * 8.0
					var sy: float = 22.0 + float(row_i) * 12.0
					_circle(img, sx, sy, 10.0, brass)
					_circle(img, sx, sy - 1.5, 8.0, gold)
					_circle(img, sx - 2.0, sy - 3.0, 3.5, brass_hi)
			_sparkle(img, 36, 20, 5.0, Color.WHITE)
			return gold

		"moon_talisman":
			# Glowing Arcane Eastern Spirit Scroll + Crescent Moon
			_poly(img, [Vector2(20, 10), Vector2(44, 10), Vector2(44, 54), Vector2(20, 54)], Color(0.98, 0.86, 0.42))
			_rect(img, 23, 13, 18, 38, Color(0.32, 0.16, 0.52))
			# Crescent Moon & Arcane Sigil
			_circle(img, 32, 25, 7.0, gold)
			_circle(img, 35, 23, 5.6, Color(0.32, 0.16, 0.52))
			_line(img, Vector2(26, 38), Vector2(38, 38), 2.5, crimson)
			_line(img, Vector2(32, 34), Vector2(32, 48), 2.5, crimson)
			_sparkle(img, 45, 16, 4.5, violet)
			return violet

		"weapon_stone":
			# Fiery-Orange Faceted Weapon Forge Gem + Mini Sword Rune!
			_poly(img, [Vector2(32, 8), Vector2(52, 26), Vector2(45, 52), Vector2(19, 52), Vector2(12, 26)], Color(0.98, 0.46, 0.14))
			_poly(img, [Vector2(32, 12), Vector2(46, 26), Vector2(32, 48), Vector2(18, 26)], Color(1.0, 0.72, 0.24))
			_line(img, Vector2(24, 42), Vector2(40, 22), 3.6, Color.WHITE)
			_line(img, Vector2(25, 34), Vector2(32, 41), 3.0, Color.WHITE)
			_sparkle(img, 44, 16, 5.0, Color(1.0, 0.96, 0.70))
			return Color(1.0, 0.54, 0.18)

		"armor_stone":
			# Radiant Emerald-Teal Shield Forge Gem + Mini Shield Rune!
			_poly(img, [Vector2(32, 8), Vector2(52, 24), Vector2(46, 50), Vector2(32, 56), Vector2(18, 50), Vector2(12, 24)], Color(0.18, 0.80, 0.66))
			_poly(img, [Vector2(32, 14), Vector2(44, 24), Vector2(40, 44), Vector2(32, 50), Vector2(24, 44), Vector2(20, 24)], Color(0.56, 0.98, 0.88))
			_poly(img, [Vector2(32, 21), Vector2(40, 26), Vector2(38, 38), Vector2(32, 43), Vector2(26, 38), Vector2(24, 26)], Color.WHITE)
			_sparkle(img, 46, 16, 5.0, Color.WHITE)
			return Color(0.34, 0.94, 0.78)

	# Generic Fallback Gem
	_circle(img, 32, 32, 16.0, gold)
	_sparkle(img, 32, 32, 6.0, Color.WHITE)
	return gold
