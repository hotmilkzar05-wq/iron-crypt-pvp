class_name WorldChunkData
extends RefCounted
## IRON CRYPT — Map-Driven Chunk World Data (Heightmap + Splatmap + Moodmap + Monster Zone Registry)
## Designed as a modular 64m x 64m Chunk Architecture scalable from this Exploration Vertical Slice
## all the way to a 2,000-player seamless open world (16x16+ chunks)!
##
## PART 1 FOCUS — Chunk (0, 0) "Emerald Harbor Outpost & Sunlit Meadow":
##   * World bounds for Part 1 playable chunk: X in [-36, +36], Z in [-36, +36] (72m x 72m rich coastal valley!)
##   * Features:
##     - Sunlit Meadow Camp Outpost & Ancient Waystone (center-west, safe zone)
##     - Wide 6.5m Drivable Stepping-Stone Highway curving from West -> North-East (car-ready!)
##     - Deep Emerald Harbor Bay along South-East shoreline (y=-1.95m riverbed, water y=-0.32m, boat-ready!)
##     - Wooden Harbor Pier extending cleanly over the deep bay (dock at y=+0.38m)
##     - Shaded Dark-Jungle Edge & Reflective Rain Puddles on North-West rise (preview of Part 3 Deep Jungle!)
##     - Terraced Mossy Cliff Backdrop on North-West rim
##     - Defined Monster Zone Regions (ZERO monsters spawned yet — ready for later population!)

const CHUNK_SIZE: float = 132.0
const CHUNK_SIZE_X: float = 188.0
const CHUNK_CENTER_X: float = 34.0
const HALF_CHUNK: float = 66.0
const WALK_MIN_X: float = -24.0
const WALK_MAX_X: float = 76.5
const WALK_MIN_Z: float = -27.5
const WALK_MAX_Z: float = 21.5
const WATER_LEVEL_Y: float = -0.32
const PIER_DECK_Y: float = 0.36
const RIFT_PORTAL_POS := Vector2(-16.2, -11.4)

# Part 1 PvP & 10-Player Ranged-Friendly Battle Grounds (38m x 16m Open Northern Battlefield + Wide Coastal Cove!)
const MEADOW_ARENA_POS := Vector2(15.0, -14.8)
const MEADOW_ARENA_HALF := Vector2(6.6, 5.4) # East wing of the 38m open northern hunting ground (flat y = +0.26m!)
const MEADOW_ARENA_Y: float = 0.26
const NORTH_GLADE_POS := Vector2(1.0, -14.8) # Center wing ("ลานบอนไซป่าไผ่เหนือ" Lv.3-7) linking Dark Jungle <-> East Glade!
const NORTH_GLADE_HALF := Vector2(7.6, 5.4)
const JUNGLE_ARENA_POS := Vector2(-13.4, -9.2)
const JUNGLE_ARENA_R: float = 6.8 # West wing (~14m wide ancient temple courtyard in front of Dimensional Rift Portal!)
const JUNGLE_ARENA_Y: float = 0.26
const LAGOON_ARENA_POS := Vector2(-11.2, 16.8)
const LAGOON_ARENA_R: float = 6.2 # ~15m x 10m open coastal hunting cove connecting straight to Camp & West Highway!
const LAGOON_ARENA_Y: float = 0.12

# Part 2 Landmarks (Chunk 1,0 — Emerald Cascade Valley & PvP-Ready 2-Tier Wide Mesa Mountain!)
const WATERFALL_POOL_POS := Vector2(39.0, -17.0)
const MOUNTAIN_GATE_POS := Vector2(49.8, -4.4)
const SKY_DECK_POS := Vector2(65.6, -0.6)
const SKY_DECK_HALF := Vector2(2.5, 1.9) # Deck rect half-extents (x 63.1..68.1, z -2.5..+1.3) — juts 2.6m past the 4m cliff rim!
const SKY_DECK_Y: float = 4.04
const SUMMIT_PLAZA_POS := Vector2(68.2, -22.2)
const CAVERN_PORTAL_POS := Vector2(70.2, -26.4)
const BRIDGE_MIN_X: float = 33.4
const BRIDGE_MAX_X: float = 44.6
const BRIDGE_MIN_Z: float = -7.9
const BRIDGE_MAX_Z: float = -2.5

# ===== SINGLE SOURCE OF TRUTH: 2-Tier Wide Mesa Mountain (terrain, stairs, fences, NavGrid & minimap ALL read these!) =====
# Every higher tier sits NORTH (-Z) of the lower one -> 100% unobstructed SE isometric view. Plateaus are dead-flat (PvP-ready).
const TIER1_Y: float = 4.0
const TIER2_Y: float = 8.0
const TIER_CLIFF_W: float = 1.7 # Crisp cliff falloff width OUTSIDE each tier outline
# Tier 1 "Middle Overlook Plaza" (y = 4m, ~16m x 13m)
const TIER1_POLY: Array[Vector2] = [
	Vector2(58.6, -1.9), Vector2(62.5, -1.35), Vector2(68.5, -1.25), Vector2(74.6, -2.1), Vector2(75.1, -5.6),
	Vector2(74.9, -8.6), Vector2(74.0, -9.4), Vector2(74.0, -15.0), Vector2(58.8, -15.0), Vector2(58.4, -8.2),
]
# Tier 2 "Ancient Cavern Forecourt" (y = 8m, expanded PvP-ready ~18.5m x 11m = ~200m2 with Twin Flank Stairs!)
const TIER2_POLY: Array[Vector2] = [
	Vector2(57.8, -16.4), Vector2(65.5, -16.2), Vector2(75.4, -16.6), Vector2(76.0, -21.2),
	Vector2(75.4, -27.0), Vector2(66.0, -27.2), Vector2(58.0, -26.8), Vector2(57.6, -21.4),
]
# ONE continuous high rock mass (west shoulder + north ridge, merged -> zero crevices) rising INWARD from its outline.
# It also fills the dead-end pocket behind Stair A, so Stair A climbs alongside a real mountain wall.
const ROCK_POLY: Array[Vector2] = [
	Vector2(48.2, -19.0), Vector2(49.8, -12.6), Vector2(52.0, -7.3), Vector2(57.2, -7.1), Vector2(58.4, -8.2),
	Vector2(58.4, -15.0), Vector2(57.8, -16.4), Vector2(57.6, -21.4), Vector2(58.0, -26.8), Vector2(66.0, -27.2),
	Vector2(75.4, -27.0), Vector2(80.5, -26.4), Vector2(86.0, -36.0), Vector2(47.6, -36.0),
]
# Wide 4.0m carved stone staircases (straight flights, solid stone body & parapets): a -> b, ramp y ya -> yb.
const STAIR_HALF_W: float = 2.0
const STAIR_PARAPET_W: float = 0.45
const STAIR_LANDING: float = 1.2 # Flat carved stone landing slab continuing past each stair top onto the plateau
const MOUNTAIN_STAIRS: Array = [
	{"a": Vector2(51.4, -4.4), "b": Vector2(58.7, -4.4), "ya": 0.0, "yb": TIER1_Y}, # Stair A: Gate -> Tier 1 (due East)
	{"a": Vector2(71.6, -9.4), "b": Vector2(71.6, -16.8), "ya": TIER1_Y, "yb": TIER2_Y}, # Stair B: Tier 1 East -> Tier 2 (due North)
	{"a": Vector2(61.4, -9.4), "b": Vector2(61.4, -16.6), "ya": TIER1_Y, "yb": TIER2_Y}, # Stair C: Tier 1 West -> Tier 2 Twin Flank!
]
# Main painted mountain trail (Bridge -> Gate -> Stair A -> Tier 1 -> Twin Stairs B & C -> Tier 2 -> Cavern) + Sky Deck spur.
const MOUNTAIN_PATHS: Array = [
	[Vector2(44.6, -5.2), Vector2(49.8, -4.4), Vector2(58.7, -4.4), Vector2(62.5, -5.6), Vector2(67.5, -7.8),
	 Vector2(71.6, -9.4), Vector2(71.6, -16.8), Vector2(70.5, -20.6), Vector2(69.8, -23.6)],
	[Vector2(62.5, -5.6), Vector2(61.4, -9.4), Vector2(61.4, -16.6), Vector2(64.2, -20.8), Vector2(68.2, -22.2)],
	[Vector2(62.5, -5.6), Vector2(65.6, -2.4)],
]

# ===== NAVGRID (lazy-cached 0.25m walkability + terrain height cells; fences rasterized as solid lines) =====
const NAV_CELL: float = 0.25
const NAV_MIN_X: float = -25.0
const NAV_MIN_Z: float = -28.0
const NAV_W: int = 412 # covers x -25 .. +78
const NAV_H: int = 204 # covers z -28 .. +23
const FENCE_HALF_T: float = 0.22
static var _nav_state: PackedByteArray = PackedByteArray() # 0 = unknown, 1 = walkable, 2 = blocked
static var _nav_hgt: PackedFloat32Array = PackedFloat32Array()
static var _nav_hgt_ok: PackedByteArray = PackedByteArray()
static var _nav_walk_y: PackedFloat32Array = PackedFloat32Array()
static var _nav_walk_y_ok: PackedByteArray = PackedByteArray()
static var _fence_mask: PackedByteArray = PackedByteArray()
static var fence_segments: Array = [] # [[Vector2 a, Vector2 b], ...]
# Exact rendered terrain mesh heights (so feet sit EXACTLY on the visible ground triangles)
static var _gm_h: PackedFloat32Array = PackedFloat32Array()
static var _gm_nx: int = 0
static var _gm_nz: int = 0
static var _gm_x0: float = 0.0
static var _gm_z0: float = 0.0
static var _gm_dx: float = 1.0
static var _gm_dz: float = 1.0

# Unified Secondary Footpath Polylines (drives Splatmap road paint, smooth walkability & prop clearance everywhere!)
const FOOTPATH_POLYLINES: Array = [
	# 1. West Stepping-Stone Ford Spur (Highway -> Wide 5.5m West Ford Bank)
	[Vector2(29.8, -5.2), Vector2(31.8, -0.6), Vector2(35.0, 3.6)],
	# 2. East Stepping-Stone Ford Spur (Wide 5.5m East Ford Bank -> Mountain Stone Arch Gate!)
	[Vector2(44.0, 3.6), Vector2(46.8, 2.0), Vector2(49.8, -4.4)],
	# 3. Waterfall Overlook Scenic Spur (West Bridge Signpost -> Waterfall Sittable Log)
	[Vector2(30.4, -5.2), Vector2(31.8, -9.8), Vector2(32.6, -13.4)],
	# 4. Part 1 Dark Jungle Dungeon Portal Spur (Highway -> Temple Portal Stairs)
	[Vector2(-7.8, -3.0), Vector2(-11.2, -6.8), Vector2(-14.4, -9.6)],
	# 5. Part 1 Lagoon Beach Spur (Camp West -> Lagoon Signpost -> Coastal Battle Cove!)
	[Vector2(-7.2, 8.2), Vector2(-7.2, 11.4), Vector2(-7.8, 13.8), Vector2(-11.2, 16.8)],
	# 6. Part 1 Grand Northern Battlefield Connections (Highway -> North Glade <-> East Glade <-> Dark Jungle!)
	[Vector2(14.8, -5.8), Vector2(14.8, -14.8)],
	[Vector2(1.0, -5.2), Vector2(1.0, -14.8)],
	[Vector2(-10.5, -10.5), Vector2(1.0, -14.8), Vector2(15.0, -14.8)],
]

# Wooden Harbor Pier + Stone Quay footprint (world XZ) for exact walkable elevation!
const PIER_RAMP_START_X: float = 3.2
const PIER_MIN_X: float = 4.4
const PIER_MAX_X: float = 19.6
const PIER_MIN_Z: float = 5.0
const PIER_MAX_Z: float = 11.0

# Solid static obstacle colliders populated by the chunk builder: [{"pos": Vector2, "r": float}]
static var static_colliders: Array[Dictionary] = []
# O(1) 4.0m Spatial Hash Grid for static_colliders -> scales smoothly to 200+ ZvZ fighters @ 60 FPS!
const COL_CELL: float = 4.0
const COL_INV_CELL: float = 0.25
static var _col_grid: Dictionary = {} # int cell_key (cx + cz * 4096) -> PackedInt32Array
static var _col_pos: PackedVector2Array = PackedVector2Array()
static var _col_rad: PackedFloat32Array = PackedFloat32Array()
static var _col_y: PackedFloat32Array = PackedFloat32Array()
static var _col_npc: PackedByteArray = PackedByteArray()
static var _col_dirty: bool = true
static var pvp_active_flag: bool = false

static func clear_colliders() -> void:
	static_colliders.clear()
	fence_segments.clear()
	_col_grid.clear()
	_col_pos = PackedVector2Array()
	_col_rad = PackedFloat32Array()
	_col_y = PackedFloat32Array()
	_col_npc = PackedByteArray()
	_col_dirty = true
	_gm_h = PackedFloat32Array()
	_gm_nx = 0
	_gm_nz = 0
	_reset_nav_caches()

static func add_collider(wx: float, wz: float, radius: float, is_npc: bool = false) -> void:
	static_colliders.append({"pos": Vector2(wx, wz), "r": radius, "is_npc": is_npc})
	_col_dirty = true

static func _ensure_col_grid() -> void:
	if not _col_dirty:
		return
	_col_dirty = false
	_col_grid.clear()
	var n: int = static_colliders.size()
	_col_pos.resize(n)
	_col_rad.resize(n)
	_col_y.resize(n)
	_col_npc.resize(n)
	var pad: float = 1.25 # covers max hero/boss unit_r + margin so single-cell lookup is 100% exact!
	for idx in range(n):
		var c: Dictionary = static_colliders[idx]
		var cp: Vector2 = c["pos"] as Vector2
		var cr: float = float(c["r"])
		_col_pos[idx] = cp
		_col_rad[idx] = cr
		_col_y[idx] = sample_walkable_y(cp.x, cp.y)
		_col_npc[idx] = 1 if bool(c.get("is_npc", false)) else 0
		var ext: float = cr + pad
		var x0: int = int(floor((cp.x - ext) * COL_INV_CELL))
		var x1: int = int(floor((cp.x + ext) * COL_INV_CELL))
		var z0: int = int(floor((cp.y - ext) * COL_INV_CELL))
		var z1: int = int(floor((cp.y + ext) * COL_INV_CELL))
		for cz in range(z0, z1 + 1):
			var row_k: int = cz * 4096
			for cx in range(x0, x1 + 1):
				var ck: int = cx + row_k
				if not _col_grid.has(ck):
					_col_grid[ck] = PackedInt32Array([idx])
				else:
					var arr: PackedInt32Array = _col_grid[ck]
					arr.append(idx)
					_col_grid[ck] = arr

static func add_fence_segment(a: Vector2, b: Vector2) -> void:
	fence_segments.append([a, b])

# Reflective Rainforest Puddle centers: [wx, wz, radius]
const RAIN_PUDDLES: Array = [
	[-11.5, -10.8, 3.15],
	[-16.2,  -4.6, 2.65],
	[ -5.8, -14.2, 2.45],
	[  3.2,  -9.6, 2.25],
	[ -4.2,  -2.4, 2.15],
	[  2.4,   1.8, 2.05],
]

# Monster Zone Registry (Defined Regions — NO monsters spawned yet!)
# Each zone stores id, Thai title, level band, biome mood, center XZ, radius, and future spawn anchor points.
const MONSTER_ZONES: Array[Dictionary] = [
	{
		"id": "zone_safe_camp",
		"name_th": "แคมป์ท่าเรือมรกต",
		"sub_th": "เขตปลอดภัย · แคมป์พัก & ท่าเรือ",
		"lv_min": 0, "lv_max": 0, "is_safe": true,
		"biome": "sunlit_meadow",
		"center": Vector2(-2.2, 8.2), "radius": 8.0,
		"col": Color(0.32, 0.92, 0.68),
		"spawn_points": [],
	},
	{
		"id": "zone_meadow_glade",
		"name_th": "ลานประลองทุ่งหญ้าตะวันออก",
		"sub_th": "โซนมอนสเตอร์ Lv.1–5 · สนามเปิดกว้าง 10 คน (สายยิงไกล Kite สบาย)",
		"lv_min": 1, "lv_max": 5, "is_safe": false,
		"biome": "sunlit_meadow",
		"center": MEADOW_ARENA_POS, "radius": 9.2,
		"col": Color(0.86, 0.88, 0.34),
		"spawn_points": [Vector2(11.0, -13.2), Vector2(18.0, -13.2), Vector2(11.5, -17.4), Vector2(17.8, -17.4)],
	},
	{
		"id": "zone_north_bonsai_glade",
		"name_th": "ลานบอนไซป่าไผ่เหนือ",
		"sub_th": "โซนมอนสเตอร์ Lv.3–7 · สนามกลางเชื่อมป่าลึก–ทุ่งหญ้า",
		"lv_min": 3, "lv_max": 7, "is_safe": false,
		"biome": "sunlit_meadow",
		"center": NORTH_GLADE_POS, "radius": 8.4,
		"col": Color(0.56, 0.92, 0.42),
		"spawn_points": [Vector2(-3.0, -14.0), Vector2(1.0, -16.8), Vector2(4.8, -13.8), Vector2(0.8, -12.0)],
	},
	{
		"id": "zone_dark_jungle_edge",
		"name_th": "ลานซากวิหารประตูมิติป่าลึก",
		"sub_th": "โซนมอนสเตอร์ Lv.6–12 · ลานสู้กว้างหน้าดันเจี้ยนป่าลึก",
		"lv_min": 6, "lv_max": 12, "is_safe": false,
		"biome": "dark_jungle",
		"center": JUNGLE_ARENA_POS, "radius": 9.8,
		"col": Color(0.68, 0.42, 1.00),
		"dungeon_portal_pos": RIFT_PORTAL_POS,
		"spawn_points": [Vector2(-10.5, -8.5), Vector2(-14.5, -6.5), Vector2(-15.5, -10.5), Vector2(-12.5, -11.8)],
	},
	{
		"id": "zone_lagoon_shore",
		"name_th": "ลานหาดหินอ่าวมรกต",
		"sub_th": "โซนมอนสเตอร์ Lv.4–8 · ลานสู้ชายฝั่งเปิดกว้าง",
		"lv_min": 4, "lv_max": 8, "is_safe": false,
		"biome": "emerald_shore",
		"center": LAGOON_ARENA_POS, "radius": 7.8,
		"col": Color(0.30, 0.80, 0.92),
		"spawn_points": [Vector2(-14.0, 15.8), Vector2(-9.0, 17.0), Vector2(-11.4, 19.2)],
	},
	{
		"id": "zone_cascade_valley",
		"name_th": "หุบเขาลำธารน้ำตก",
		"sub_th": "โซนมอนสเตอร์ Lv.8–14 · สะพานไม้ & น้ำตกมรกต",
		"lv_min": 8, "lv_max": 14, "is_safe": false,
		"biome": "cascade_valley",
		"center": Vector2(39.0, -7.0), "radius": 12.2,
		"col": Color(0.24, 0.90, 0.86),
		"spawn_points": [Vector2(31.5, -11.0), Vector2(45.5, -12.5), Vector2(33.5, 3.5), Vector2(46.5, 3.0)],
	},
	{
		"id": "zone_mountain_cavern",
		"name_th": "ผาหินสองชั้น & ปากถ้ำโบราณ",
		"sub_th": "โซนมอนสเตอร์ Lv.14–20 · ลานผาสูง 8m & ปากถ้ำลึก",
		"lv_min": 14, "lv_max": 20, "is_safe": false,
		"biome": "mountain_highland",
		"center": Vector2(65.5, -12.0), "radius": 16.5,
		"col": Color(0.96, 0.56, 0.28),
		"cavern_portal_pos": CAVERN_PORTAL_POS,
		"spawn_points": [Vector2(62.5, -9.5), Vector2(68.5, -5.5), Vector2(64.5, -21.0), Vector2(72.5, -20.5)],
	},
]


static func _smoothstep_f(e0: float, e1: float, x: float) -> float:
	var t: float = clampf((x - e0) / maxf(0.0001, e1 - e0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


static func highway_center_z(wx: float) -> float:
	## Smooth S-curve 6.5m Drivable Stepping-Stone Highway from West Entry -> Outpost -> Bridge Approach -> Part 2 Valley!
	var p1_z: float = 3.4 - sin((wx + 6.0) * 0.072) * 8.2 - clampf((wx - 8.0) * 0.14, 0.0, 5.5)
	if wx <= 21.0:
		return p1_z
	var t_br: float = _smoothstep_f(21.0, 32.0, wx)
	return lerpf(p1_z, -5.2, t_br)


static func stream_center_x(wz: float) -> float:
	## Winding Crystal Mountain Stream flowing from Waterfall Pool (39.0, -17.0) -> Arched Bridge -> Shallow Ford -> Emerald Bay!
	return 39.0 + sin(wz * 0.14 + 0.5) * 1.35 + _smoothstep_f(2.0, 14.0, wz) * 1.4


static func stream_signed_dist(wx: float, wz: float) -> float:
	## Signed distance to Crystal Valley Stream & Waterfall Plunge Pool (< 0 = inside stream/pool water!)
	var d_pool: float = Vector2(wx - WATERFALL_POOL_POS.x, wz - WATERFALL_POOL_POS.y).length() - 4.75
	if wz < -18.5:
		return d_pool
	var half_w: float = 3.15 + _smoothstep_f(1.0, 12.0, wz) * 1.45
	var d_chan: float = absf(wx - stream_center_x(wz)) - half_w
	return minf(d_pool, d_chan)


static func poly_sdf(poly: Array[Vector2], p: Vector2) -> float:
	## Exact signed distance to a closed polygon outline (< 0 = inside). Single source for terrain, fences & NavGrid!
	var n: int = poly.size()
	var d: float = (p - poly[0]).length_squared()
	var s: float = 1.0
	var j: int = n - 1
	for i in range(n):
		var vi: Vector2 = poly[i]
		var vj: Vector2 = poly[j]
		var e: Vector2 = vj - vi
		var w: Vector2 = p - vi
		var b: Vector2 = w - e * clampf(w.dot(e) / maxf(0.000001, e.dot(e)), 0.0, 1.0)
		d = minf(d, b.dot(b))
		var c1: bool = p.y >= vi.y
		var c2: bool = p.y < vj.y
		var c3: bool = e.x * w.y > e.y * w.x
		if (c1 and c2 and c3) or ((not c1) and (not c2) and (not c3)):
			s = -s
		j = i
	return s * sqrt(d)


static func stair_local(idx: int, wx: float, wz: float) -> Vector3:
	## Returns Vector3(t along flight 0..1, signed lateral offset, exact ramp height) for MOUNTAIN_STAIRS[idx].
	var st: Dictionary = MOUNTAIN_STAIRS[idx]
	var a: Vector2 = st["a"] as Vector2
	var b: Vector2 = st["b"] as Vector2
	var ab: Vector2 = b - a
	var L: float = maxf(0.001, ab.length())
	var fwd: Vector2 = ab / L
	var rel := Vector2(wx, wz) - a
	var t: float = rel.dot(fwd) / L
	var lat: float = rel.x * fwd.y - rel.y * fwd.x
	var ry: float = lerpf(float(st["ya"]), float(st["yb"]), clampf(t, 0.0, 1.0))
	return Vector3(t, lat, ry)


static func stair_at(wx: float, wz: float, lat_max: float = STAIR_HALF_W + STAIR_PARAPET_W) -> int:
	## Index of the staircase whose footprint (incl. parapets by default) contains (wx, wz), else -1.
	for i in range(MOUNTAIN_STAIRS.size()):
		var sl: Vector3 = stair_local(i, wx, wz)
		if sl.x >= 0.0 and sl.x <= 1.0 and absf(sl.y) <= lat_max:
			return i
	return -1


static func stair_surface_y(wx: float, wz: float) -> float:
	## Walk height on a staircase tread OR its top landing slab; returns -INF when not on any stair.
	for i in range(MOUNTAIN_STAIRS.size()):
		var sl: Vector3 = stair_local(i, wx, wz)
		var st: Dictionary = MOUNTAIN_STAIRS[i]
		var L: float = maxf(0.001, (st["a"] as Vector2).distance_to(st["b"] as Vector2))
		if sl.x >= -0.002 and sl.x <= 1.0 + STAIR_LANDING / L and absf(sl.y) <= STAIR_HALF_W + STAIR_PARAPET_W:
			# Smoothly blend the +0.04m tread lip across the first 6% of the flight so bottom entry has ZERO abrupt curb!
			var lip: float = 0.04 * clampf(sl.x / 0.06, 0.0, 1.0)
			return sl.z + lip
	return -INF


static func tier_at(wx: float, wz: float, margin: float = 0.05) -> int:
	## 2 = on Tier 2 plateau top, 1 = on Tier 1 plateau top, 0 = neither.
	var p := Vector2(wx, wz)
	if poly_sdf(TIER2_POLY, p) <= -margin:
		return 2
	if poly_sdf(TIER1_POLY, p) <= -margin:
		return 1
	return 0


static func is_on_sky_deck(wx: float, wz: float) -> bool:
	return absf(wx - SKY_DECK_POS.x) <= SKY_DECK_HALF.x and absf(wz - SKY_DECK_POS.y) <= SKY_DECK_HALF.y


static func dist_to_mountain_path(wx: float, wz: float) -> float:
	var p := Vector2(wx, wz)
	var best: float = 9999.0
	for poly in MOUNTAIN_PATHS:
		var pts: Array = poly as Array
		for i in range(pts.size() - 1):
			var a: Vector2 = pts[i] as Vector2
			var b: Vector2 = pts[i + 1] as Vector2
			var ab: Vector2 = b - a
			var t: float = clampf((p - a).dot(ab) / maxf(0.001, ab.length_squared()), 0.0, 1.0)
			best = minf(best, p.distance_to(a + ab * t))
	return best


static func sample_massif_y(wx: float, wz: float) -> float:
	## 2-Tier Wide Mesa: dead-flat 4m & 8m plateaus with crisp natural crag cliffs + high rock shoulder & back ridge walls.
	## Fast AABB early-outs skip polygon SDF loops for out-of-range cells (cuts map load time by ~3x with 0.000mm visual change!).
	if wx < 45.8 or wz > 0.6:
		return 0.0
	var p := Vector2(wx, wz)
	var m1: float = 0.0
	if wx >= 56.0 and wx <= 77.6 and wz >= -17.5 and wz <= 0.8:
		m1 = 1.0 - _smoothstep_f(0.0, TIER_CLIFF_W, poly_sdf(TIER1_POLY, p))
	var m2: float = 0.0
	# Full TIER2_POLY + TIER_CLIFF_W bounds (x 55.9..77.7, z -28.9..-14.5) -> ZERO western 8m chasm or plunging fence posts!
	if wx >= 55.4 and wx <= 78.2 and wz >= -29.4 and wz <= -14.0:
		m2 = 1.0 - _smoothstep_f(0.0, TIER_CLIFF_W, poly_sdf(TIER2_POLY, p))
	var crag: float = (sin(wx * 1.37 + wz * 0.61) * 0.5 + cos(wx * 0.53 - wz * 1.29) * 0.5) if (m1 > 0.001 or m2 > 0.001) else 0.0
	var h: float = maxf(TIER1_Y * m1 + crag * 0.35 * m1 * (1.0 - m1) * 4.0, TIER2_Y * m2 + crag * 0.45 * m2 * (1.0 - m2) * 4.0)
	if wx >= 47.4 and wx <= 86.5 and wz <= -6.8:
		var sd_rk: float = poly_sdf(ROCK_POLY, p)
		if sd_rk < 0.0:
			var rock_n: float = sin(wx * 0.41 + wz * 0.33) * 0.6 + cos(wx * 0.27 - wz * 0.52) * 0.5
			var mrk: float = _smoothstep_f(0.0, 2.6, -sd_rk)
			h = maxf(h, mrk * (10.4 + rock_n + clampf((-wz - 24.0) / 6.0, 0.0, 1.0) * 1.8))
	return h


static func dist_to_footpaths(wx: float, wz: float) -> float:
	## Shortest distance to ANY secondary footpath spline (with fast AABB early-out!).
	if wx < -20.0 or wx > 54.0 or wz < -18.0 or wz > 24.0:
		return 99.0
	var p := Vector2(wx, wz)
	var best: float = 9999.0
	for poly in FOOTPATH_POLYLINES:
		var pts: Array = poly as Array
		for i in range(pts.size() - 1):
			var a: Vector2 = pts[i] as Vector2
			var b: Vector2 = pts[i + 1] as Vector2
			var ab: Vector2 = b - a
			var t: float = clampf((p - a).dot(ab) / maxf(0.001, ab.length_squared()), 0.0, 1.0)
			best = minf(best, p.distance_to(a + ab * t))
	return best


static func dist_to_highway(wx: float, wz: float) -> float:
	## Approximate shortest distance to Main Highway + Pier Spur + 9m Mountain Trail + ALL Unified Secondary Footpaths!
	var d_main: float = absf(wz - highway_center_z(wx)) * 0.92
	if wx > 45.2:
		d_main = 99.0 # Past East Bridge, the trail switches smoothly to the 9m Amphitheater Mountain Ascent!
	var p := Vector2(wx, wz)
	var a1 := Vector2(-3.5, 2.2)
	var b1 := Vector2(-3.0, 8.2)
	var ab1: Vector2 = b1 - a1
	var t1: float = clampf((p - a1).dot(ab1) / maxf(0.001, ab1.length_squared()), 0.0, 1.0)
	var d_sp1: float = p.distance_to(a1 + ab1 * t1)
	var a2 := Vector2(-3.0, 8.2)
	var b2 := Vector2(5.8, 8.0)
	var ab2: Vector2 = b2 - a2
	var t2: float = clampf((p - a2).dot(ab2) / maxf(0.001, ab2.length_squared()), 0.0, 1.0)
	var d_sp2: float = p.distance_to(a2 + ab2 * t2)
	var d_mt: float = (dist_to_mountain_path(wx, wz) + 1.0) if wx > 39.0 else 99.0
	var d_fp: float = dist_to_footpaths(wx, wz) + 0.85
	return minf(minf(minf(d_main, d_mt), d_fp), minf(d_sp1, d_sp2) + 0.55)


static func bay_signed_dist(wx: float, wz: float) -> float:
	## Signed distance to the Deep Emerald Harbor Bay shoreline (< 0 = inside bay water, > 0 = dry land!)
	## Smooths the NE bay pinch at x in [11..23], z < +3.5 (giving 200+ ZvZ armies a clean 9m+ boulevard) while leaving Pier & SW Lagoon 100% untouched!
	var shore_curve: float = 14.5 - sin(wx * 0.11 + 0.4) * 3.2 - cos(wz * 0.09) * 2.4
	var diag: float = wx * 0.68 + wz * 0.73
	var east_shore_shift: float = _smoothstep_f(18.0, 28.0, wx) * ((wx - 18.0) * 0.68 + 8.6)
	var pinch_relief: float = _smoothstep_f(10.5, 16.5, wx) * (1.0 - _smoothstep_f(20.5, 27.0, wx)) * (1.0 - _smoothstep_f(-1.2, 3.8, wz)) * 4.2
	return shore_curve - diag + east_shore_shift + pinch_relief


static func puddle_factor(wx: float, wz: float) -> float:
	var best: float = 0.0
	for pd in RAIN_PUDDLES:
		var dx: float = wx - float(pd[0])
		var dz: float = wz - float(pd[1])
		var r: float = float(pd[2])
		var wob: float = 1.0 + sin(atan2(dz, dx) * 3.0 + float(pd[0])) * 0.18 + cos(atan2(dz, dx) * 5.0) * 0.09
		var d: float = sqrt(dx * dx + dz * dz) / maxf(0.2, r * wob)
		best = maxf(best, 1.0 - _smoothstep_f(0.42, 1.0, d))
	return best


static func dark_jungle_factor(wx: float, wz: float) -> float:
	## Deep primeval dark rainforest shade concentrating in the North-West quadrant (low sunlight, cool teal shade!)
	var d_nw: float = Vector2(wx + 19.0, wz + 15.0).length()
	var base: float = 1.0 - _smoothstep_f(9.5, 24.5, d_nw)
	# Also mild canopy overhang along far West & North forest rim
	var rim_w: float = 1.0 - _smoothstep_f(-22.0, -14.0, wx)
	var rim_n: float = 1.0 - _smoothstep_f(-22.0, -14.0, wz)
	return clampf(maxf(base, maxf(rim_w, rim_n) * 0.72), 0.0, 1.0)


static func sample_terrain_y(wx: float, wz: float) -> float:
	## Raw sculpted terrain ground height (WITHOUT wooden pier deck). Used by Terrain Heightmap Mesh!
	var d_bay: float = bay_signed_dist(wx, wz)
	var d_road: float = dist_to_highway(wx, wz)
	var road_flat: float = 1.0 - _smoothstep_f(3.0, 5.2, d_road)

	# 1. Deep Emerald Harbor Bay Basin (drops smoothly from beach bank into -1.95m navigable deep water!)
	var bay_y: float = 0.0
	if d_bay < 3.6:
		var t_shore: float = 1.0 - _smoothstep_f(-4.5, 3.6, d_bay)
		bay_y = -1.98 * t_shore

	# 2. Gentle organic rolling meadow hills + raised Camp Rest Bay terrace (+0.20m) beside Pier!
	var camp_d: float = Vector2(wx + 3.0, wz - 8.2).length()
	var camp_lift: float = (1.0 - _smoothstep_f(4.8, 9.5, camp_d)) * 0.20
	var hills: float = (sin(wx * 0.11 + 0.6) * cos(wz * 0.10 - 0.3) * 0.36 + sin(wx * 0.23 - wz * 0.19) * 0.12)
	hills *= _smoothstep_f(-0.5, 4.5, d_bay) * (1.0 - road_flat * 0.78)

	# 3. Raised Terraced Mossy Jungle Cliff Backdrop along North-West / North outer valley rim!
	var cliff_y: float = 0.0
	var nw_push: float = maxf(0.0, -(wx * 0.58 + wz * 0.81) - 21.5)
	if nw_push > 0.0 and wx < 28.0:
		var nw_fade: float = 1.0 - _smoothstep_f(18.0, 28.0, wx)
		var t1: float = _smoothstep_f(0.2, 4.0, nw_push) * 1.55
		var t2: float = _smoothstep_f(5.5, 10.5, nw_push) * 1.85
		var crag: float = (sin(wx * 0.28 + wz * 0.22) * 0.5 + 0.5) * 0.55 * _smoothstep_f(0.5, 5.0, nw_push)
		cliff_y = (t1 + t2 + crag) * (1.0 - road_flat * 0.92) * nw_fade

	# 4. Slight rain-puddle hollows in dark jungle edge
	var pud_dip: float = -puddle_factor(wx, wz) * 0.075 * _smoothstep_f(1.0, 4.0, d_bay)

	var base_y: float = camp_lift + hills + cliff_y + pud_dip
	# Keep roadbed gently leveled around +0.10m (smoothly rising to +0.18m into West Bridge end -> ZERO 8cm lip!)
	var p1_road_w: float = road_flat * _smoothstep_f(0.4, 3.2, d_bay) * (1.0 - _smoothstep_f(44.5, 48.5, wx))
	var target_rd_y: float = lerpf(0.10, 0.18, _smoothstep_f(29.5, 33.4, wx))
	var y_out: float = lerpf(base_y, maxf(target_rd_y, base_y * 0.35 + target_rd_y), p1_road_w) + bay_y

	# 4B. PART 1 DEAD-FLAT 10-PLAYER RANGED-FRIENDLY BATTLEGROUNDS (38m x 16m Northern Field + Wide Coastal Cove!)
	if wx < 25.5:
		# (a) Continuous Dead-Flat 38m Northern Hunting Ground (North Bonsai Glade <-> East Sunlit Glade, y = +0.26m!)
		if wx > -10.0 and wx < 24.5 and wz > -23.5 and wz < -6.8:
			var dx_m: float = maxf(0.0, absf(wx - 7.5) - 14.0) # spans x in [-6.5, +21.5] seamlessly!
			var dz_m: float = maxf(0.0, absf(wz - (-14.8)) - 5.4) # spans z in [-20.2, -9.4]!
			var d_ma: float = sqrt(dx_m * dx_m + dz_m * dz_m)
			var m_w: float = 1.0 - _smoothstep_f(0.0, 2.2, d_ma)
			if m_w > 0.001:
				y_out = lerpf(y_out, MEADOW_ARENA_Y, m_w)
		# (b) Dark Jungle Ancient Temple Sanctuary Courtyard (flat y = +0.26m -> seamless flush join with North Glade!)
		if wx > -22.5 and wx < -4.0 and wz > -18.5 and wz < 0.8:
			var d_ja: float = Vector2(wx - JUNGLE_ARENA_POS.x, wz - JUNGLE_ARENA_POS.y).length()
			var j_w: float = 1.0 - _smoothstep_f(JUNGLE_ARENA_R - 0.5, JUNGLE_ARENA_R + 2.4, d_ja)
			if j_w > 0.001:
				y_out = lerpf(y_out, JUNGLE_ARENA_Y, j_w)
		# (c) Emerald Lagoon Coastal Battle Cove (flat y = +0.12m, strictly dry above bay!)
		if wx > -20.5 and wx < -2.5 and wz > 9.5 and wz < 24.5 and d_bay > 1.2:
			var d_la: float = Vector2(wx - LAGOON_ARENA_POS.x, wz - LAGOON_ARENA_POS.y).length()
			var l_w: float = (1.0 - _smoothstep_f(LAGOON_ARENA_R - 0.5, LAGOON_ARENA_R + 2.2, d_la)) * _smoothstep_f(1.2, 3.2, d_bay)
			if l_w > 0.001:
				y_out = lerpf(y_out, LAGOON_ARENA_Y, l_w)

	# --- PART 2 SCULPTING (strictly faded in for wx > 24.0 -> 0.000mm shift to Part 1!) ---
	if wx > 24.0:
		var p2_w: float = _smoothstep_f(24.0, 30.0, wx)
		# 5A. Crystal Mountain Stream Channel + Waterfall Plunge Pool + Wide 5.5m Walkable Shallow Stepping-Stone Ford (z ~ +0.85..+6.35!)
		var d_st: float = stream_signed_dist(wx, wz)
		if d_st < 2.4:
			var st_t: float = 1.0 - _smoothstep_f(-1.6, 2.4, d_st)
			var is_ford: float = _smoothstep_f(-0.4, 1.2, wz) * (1.0 - _smoothstep_f(6.0, 7.8, wz))
			var bed_depth: float = lerpf(-0.92, -0.44, is_ford)
			y_out = lerpf(y_out, bed_depth, st_t * p2_w)

		# 5B. Dramatic 2-Tier Mossy Waterfall Cliff Backdrop (north of plunge pool wz < -18.5!)
		if wz < -17.5 and wx < 54.0:
			var wf_x: float = _smoothstep_f(25.0, 32.0, wx) * (1.0 - _smoothstep_f(48.0, 54.0, wx))
			var wf_z: float = maxf(0.0, -18.2 - wz)
			var tier1: float = _smoothstep_f(0.4, 2.4, wf_z) * 2.75
			var tier2: float = _smoothstep_f(3.2, 5.8, wf_z) * 2.85
			var wf_crag: float = (sin(wx * 0.42) * 0.35 + 0.35) * _smoothstep_f(0.5, 3.0, wf_z)
			y_out = maxf(y_out, (tier1 + tier2 + wf_crag) * wf_x)

		# 5C. PvP-READY 2-TIER WIDE MESA MOUNTAIN (4m Overlook Plaza + 8m Cavern Forecourt, rising NORTH away from the SE camera)
		if wx > 46.5:
			var my: float = sample_massif_y(wx, wz)
			if my > 0.001:
				y_out = maxf(y_out, my)
			# Carve (never raise) the ground beneath the solid stone staircases so NO cliff/crag ever pokes through a step!
			for si in range(MOUNTAIN_STAIRS.size()):
				var sl: Vector3 = stair_local(si, wx, wz)
				if sl.x >= 0.0 and sl.x <= 1.0 and absf(sl.y) <= STAIR_HALF_W + STAIR_PARAPET_W + 0.05:
					y_out = minf(y_out, sl.z - 0.15)

	return y_out


static func is_on_valley_bridge(wx: float, wz: float) -> bool:
	return wx >= BRIDGE_MIN_X and wx <= BRIDGE_MAX_X and wz >= BRIDGE_MIN_Z and wz <= BRIDGE_MAX_Z


static func sample_valley_bridge_y(wx: float) -> float:
	var u: float = clampf((wx - BRIDGE_MIN_X) / maxf(0.1, BRIDGE_MAX_X - BRIDGE_MIN_X), 0.0, 1.0)
	return 0.18 + sin(u * PI) * 0.86


static func is_on_boat_steps(wx: float, wz: float) -> bool:
	return wx >= (PIER_MAX_X - 5.15) and wx <= (PIER_MAX_X - 2.65) and wz > PIER_MAX_Z - 0.15 and wz <= (PIER_MAX_Z + 1.05)


static func is_on_pier(wx: float, wz: float) -> bool:
	return (wx >= PIER_RAMP_START_X and wx <= PIER_MAX_X and wz >= PIER_MIN_Z and wz <= PIER_MAX_Z) or is_on_boat_steps(wx, wz)


static func is_on_ford_stones(wx: float, wz: float) -> bool:
	# Wide 5.5m Dual-Lane ZvZ Stepping-Stone Ford (z in [0.85 .. 6.35], x in [35.0 .. 44.2])!
	return wx >= 35.0 and wx <= 44.2 and absf(wz - 3.6) <= 2.75


static func set_ground_mesh_cache(heights: PackedFloat32Array, nx: int, nz: int, x0: float, z0: float, dx: float, dz: float) -> void:
	## Called by the terrain mesh builder: stores the EXACT rendered vertex heights (nx+1 by nz+1 grid).
	_gm_h = heights
	_gm_nx = nx
	_gm_nz = nz
	_gm_x0 = x0
	_gm_z0 = z0
	_gm_dx = dx
	_gm_dz = dz


static func sample_ground_y(wx: float, wz: float) -> float:
	## Height of the VISIBLE rendered terrain triangle under (wx, wz) -> feet never float or sink on cliffs/slopes.
	if _gm_h.is_empty():
		return sample_terrain_y(wx, wz)
	var fx: float = clampf((wx - _gm_x0) / _gm_dx, 0.0, float(_gm_nx) - 0.0001)
	var fz: float = clampf((wz - _gm_z0) / _gm_dz, 0.0, float(_gm_nz) - 0.0001)
	var ix: int = int(fx)
	var iz: int = int(fz)
	var u: float = fx - float(ix)
	var v: float = fz - float(iz)
	var row: int = _gm_nx + 1
	var y00: float = _gm_h[iz * row + ix]
	var y10: float = _gm_h[iz * row + ix + 1]
	var y01: float = _gm_h[(iz + 1) * row + ix]
	var y11: float = _gm_h[(iz + 1) * row + ix + 1]
	# Same triangle split as the mesh: (p00, p10, p11) & (p00, p11, p01)
	if u >= v:
		return y00 + u * (y10 - y00) + v * (y11 - y10)
	return y00 + v * (y01 - y00) + u * (y11 - y01)


static func sample_walkable_y(wx: float, wz: float) -> float:
	## Exact 3D surface elevation for Heroes, NPCs, Monsters & Props (stairs, pier, boat steps, arched bridge, ford stones, sky deck!)
	if wx >= 48.0:
		var ssy: float = stair_surface_y(wx, wz)
		if ssy > -1000.0:
			return ssy
		if wx >= 62.5 and wx <= 69.0 and wz >= -3.0 and wz <= 1.8 and is_on_sky_deck(wx, wz):
			return SKY_DECK_Y
	var ty: float = sample_ground_y(wx, wz)
	if wx >= 33.2 and wx <= 44.8:
		if wz >= -8.1 and wz <= -2.3 and is_on_valley_bridge(wx, wz):
			return maxf(ty, sample_valley_bridge_y(wx))
		if wz >= 0.4 and wz <= 6.8 and is_on_ford_stones(wx, wz):
			# Walk cleanly ON TOP of all 5.5m raised mossy stepping stones (West to East Bank Exit Stones!)
			var edge_f: float = (1.0 - _smoothstep_f(2.20, 2.75, absf(wz - 3.6))) * _smoothstep_f(35.0, 36.0, wx) * (1.0 - _smoothstep_f(43.3, 44.2, wx))
			return maxf(ty, lerpf(ty, WATER_LEVEL_Y + 0.14, edge_f))
	elif wx >= 3.0 and wx <= 20.0 and wz >= 4.8 and wz <= 12.2:
		if is_on_boat_steps(wx, wz):
			var su: float = clampf((wz - PIER_MAX_Z) / 1.00, 0.0, 1.0)
			return lerpf(PIER_DECK_Y, PIER_DECK_Y - 0.34, su)
		if is_on_pier(wx, wz):
			var ramp_u: float = clampf((wx - PIER_RAMP_START_X) / maxf(0.1, 5.6 - PIER_RAMP_START_X), 0.0, 1.0)
			var start_y: float = sample_ground_y(PIER_RAMP_START_X, clampf(wz, PIER_MIN_Z, PIER_MAX_Z))
			var pier_y: float = lerpf(start_y, PIER_DECK_Y, ramp_u)
			return maxf(ty, pier_y)
	return ty


# ===================== NAVGRID (single walkability truth for Explore, PvP CombatSim & Online Server) =====================

static func _reset_nav_caches() -> void:
	var n: int = NAV_W * NAV_H
	_nav_state = PackedByteArray(); _nav_state.resize(n); _nav_state.fill(0)
	_nav_hgt = PackedFloat32Array(); _nav_hgt.resize(n)
	_nav_hgt_ok = PackedByteArray(); _nav_hgt_ok.resize(n); _nav_hgt_ok.fill(0)
	_nav_walk_y = PackedFloat32Array(); _nav_walk_y.resize(n)
	_nav_walk_y_ok = PackedByteArray(); _nav_walk_y_ok.resize(n); _nav_walk_y_ok.fill(0)
	_fence_mask = PackedByteArray(); _fence_mask.resize(n); _fence_mask.fill(0)


static func _nav_idx(wx: float, wz: float) -> int:
	var ix: int = int(floor((wx - NAV_MIN_X) / NAV_CELL))
	var iz: int = int(floor((wz - NAV_MIN_Z) / NAV_CELL))
	if ix < 0 or iz < 0 or ix >= NAV_W or iz >= NAV_H:
		return -1
	return iz * NAV_W + ix


static func bake_fence_mask() -> void:
	## Rasterizes every registered wooden fence / deck railing segment as a SOLID 0.44m-thick line (zero gaps, zero tunneling).
	if _fence_mask.size() != NAV_W * NAV_H:
		_reset_nav_caches()
	_fence_mask.fill(0)
	for seg in fence_segments:
		var a: Vector2 = seg[0] as Vector2
		var b: Vector2 = seg[1] as Vector2
		var mn := Vector2(minf(a.x, b.x), minf(a.y, b.y)) - Vector2.ONE * (FENCE_HALF_T + NAV_CELL)
		var mx := Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) + Vector2.ONE * (FENCE_HALF_T + NAV_CELL)
		var ab: Vector2 = b - a
		var ab2: float = maxf(0.000001, ab.length_squared())
		var x: float = mn.x
		while x <= mx.x:
			var z: float = mn.y
			while z <= mx.y:
				var c := Vector2(floor((x - NAV_MIN_X) / NAV_CELL) * NAV_CELL + NAV_MIN_X + NAV_CELL * 0.5, floor((z - NAV_MIN_Z) / NAV_CELL) * NAV_CELL + NAV_MIN_Z + NAV_CELL * 0.5)
				var t: float = clampf((c - a).dot(ab) / ab2, 0.0, 1.0)
				if c.distance_to(a + ab * t) <= FENCE_HALF_T + NAV_CELL * 0.5:
					var idx: int = _nav_idx(c.x, c.y)
					if idx >= 0:
						_fence_mask[idx] = 1
				z += NAV_CELL * 0.5
			x += NAV_CELL * 0.5


static func _analytic_walkable(wx: float, wz: float) -> bool:
	if wx < WALK_MIN_X or wx > WALK_MAX_X or wz < WALK_MIN_Z or wz > WALK_MAX_Z:
		return false
	if is_on_pier(wx, wz) or is_on_valley_bridge(wx, wz) or is_on_sky_deck(wx, wz):
		return true
	# Carved stone staircases + top landing slabs: tread walkable, solid stone parapets blocked.
	for si in range(MOUNTAIN_STAIRS.size()):
		var sl: Vector3 = stair_local(si, wx, wz)
		var st_d: Dictionary = MOUNTAIN_STAIRS[si]
		var st_len: float = maxf(0.001, (st_d["a"] as Vector2).distance_to(st_d["b"] as Vector2))
		if sl.x >= 0.0 and sl.x <= 1.0 + STAIR_LANDING / st_len:
			if absf(sl.y) <= STAIR_HALF_W:
				return true
			if sl.x <= 1.0 and absf(sl.y) <= STAIR_HALF_W + STAIR_PARAPET_W:
				return false
	if is_on_ford_stones(wx, wz):
		return true
	var ty: float = sample_terrain_y(wx, wz)
	# Strict water-wading prevention (0 deep/shallow water wading off ford stones!)
	if ty < WATER_LEVEL_Y - 0.08:
		return false
	# Close ONLY the 4 genuinely pointless off-map dead zones (all matched with visible boulders, hedges & wooden fences!):
	if wx < 29.0 and wz < -20.8:
		return false # Behind the continuous Northern Wooden Fence, NE boulder seal & Waterfall Cliff backdrop
	if wx > 48.8 and wz > 1.6 and ty < 1.2:
		return false # Pointless SE meadow strip under Sky Deck & Tier 1 cliff foot
	if wx > 52.8 and wz > -1.2 and ty < 1.2:
		return false
	if wx > 43.0 and wx < 51.0 and wz < -8.8:
		return false # Dead-end bamboo pocket east of Waterfall
	if wx < -18.2 and wz > 13.8:
		return false # Far SW map corner outside Lagoon Coastal Fence
	if wx < -22.2 and wz > -1.0:
		return false # Behind West Highway Roadblock Barricade
	if wx >= 46.5:
		# Mountain: ONLY the two flat plateaus are walkable up high; every cliff, crag, shoulder & ridge is solid.
		var tr: int = tier_at(wx, wz)
		if tr == 2:
			return absf(ty - TIER2_Y) <= 0.35
		if tr == 1:
			return absf(ty - TIER1_Y) <= 0.35
		if ty > 1.0:
			return false
	elif ty > 1.35:
		return false
	var in_ford_bank: bool = (wx >= 32.5 and wx <= 46.8 and wz >= 0.2 and wz <= 7.2)
	if not in_ford_bank:
		var gx: float = sample_terrain_y(wx + 0.5, wz) - sample_terrain_y(wx - 0.5, wz)
		var gz: float = sample_terrain_y(wx, wz + 0.5) - sample_terrain_y(wx, wz - 0.5)
		if sqrt(gx * gx + gz * gz) > 0.64:
			return false
	return true


static func is_nav_walkable(wx: float, wz: float) -> bool:
	## O(1) lazy-cached NavGrid lookup (cell = 0.25m). Fences are solid; everything else comes from the analytic map truth.
	var idx: int = _nav_idx(wx, wz)
	if idx < 0:
		return false
	if _nav_state.size() != NAV_W * NAV_H:
		_reset_nav_caches()
	if _fence_mask[idx] != 0:
		return false
	var s: int = _nav_state[idx]
	if s == 0:
		var cx: float = NAV_MIN_X + (float(idx % NAV_W) + 0.5) * NAV_CELL
		var cz: float = NAV_MIN_Z + (float(idx / NAV_W) + 0.5) * NAV_CELL
		s = 1 if _analytic_walkable(cx, cz) else 2
		_nav_state[idx] = s
	return s == 1


static func nav_height(wx: float, wz: float) -> float:
	## O(1) lazy-cached terrain height (used by the terrain X-Ray occlusion march & AI line-of-sight).
	var idx: int = _nav_idx(wx, wz)
	if idx < 0:
		return sample_terrain_y(wx, wz)
	if _nav_hgt.size() != NAV_W * NAV_H:
		_reset_nav_caches()
	if _nav_hgt_ok[idx] == 0:
		var cx: float = NAV_MIN_X + (float(idx % NAV_W) + 0.5) * NAV_CELL
		var cz: float = NAV_MIN_Z + (float(idx / NAV_W) + 0.5) * NAV_CELL
		_nav_hgt[idx] = sample_terrain_y(cx, cz)
		_nav_hgt_ok[idx] = 1
	return _nav_hgt[idx]


static func _fast_walk_y(wx: float, wz: float) -> float:
	## O(1) lazy-cached walkable elevation on 0.25m NavGrid (eliminates per-step stair/pier/bridge/mesh math for 200+ ZvZ!).
	var ix: int = int(floor((wx - NAV_MIN_X) * 4.0))
	var iz: int = int(floor((wz - NAV_MIN_Z) * 4.0))
	if ix < 0 or iz < 0 or ix >= NAV_W or iz >= NAV_H:
		return sample_walkable_y(wx, wz)
	if _nav_walk_y_ok.size() != NAV_W * NAV_H:
		_reset_nav_caches()
	var idx: int = iz * NAV_W + ix
	if _nav_walk_y_ok[idx] == 0:
		_nav_walk_y[idx] = sample_walkable_y(NAV_MIN_X + (float(ix) + 0.5) * NAV_CELL, NAV_MIN_Z + (float(iz) + 0.5) * NAV_CELL)
		_nav_walk_y_ok[idx] = 1
	return _nav_walk_y[idx]


static func _eval_nav_cell(cell_idx: int) -> int:
	var s: int = _nav_state[cell_idx]
	if s == 0:
		var cx: float = NAV_MIN_X + (float(cell_idx % NAV_W) + 0.5) * NAV_CELL
		var cz: float = NAV_MIN_Z + (float(cell_idx / NAV_W) + 0.5) * NAV_CELL
		s = 1 if _analytic_walkable(cx, cz) else 2
		_nav_state[cell_idx] = s
	return s


static func _can_stand_move_fast(a: Vector2, ya: float, b: Vector2) -> bool:
	var bx: float = b.x
	var bz: float = b.y
	var ix: int = int(floor((bx - NAV_MIN_X) * 4.0))
	var iz: int = int(floor((bz - NAV_MIN_Z) * 4.0))
	if ix <= 0 or iz <= 0 or ix >= NAV_W - 1 or iz >= NAV_H - 1:
		return false
	if _nav_state.size() != NAV_W * NAV_H:
		_reset_nav_caches()
	var idx: int = iz * NAV_W + ix
	# Fast O(1) 5-cell footprint check (center + +/-0.25m cross): checks & populates the exact 5 cells by index!
	if _fence_mask[idx] != 0 or _fence_mask[idx - 1] != 0 or _fence_mask[idx + 1] != 0 or _fence_mask[idx - NAV_W] != 0 or _fence_mask[idx + NAV_W] != 0:
		return false
	var s0: int = _nav_state[idx]
	var sl: int = _nav_state[idx - 1]
	var sr: int = _nav_state[idx + 1]
	var su: int = _nav_state[idx - NAV_W]
	var sd: int = _nav_state[idx + NAV_W]
	if s0 == 2 or sl == 2 or sr == 2 or su == 2 or sd == 2:
		return false
	if s0 == 0 and _eval_nav_cell(idx) != 1:
		return false
	if sl == 0 and _eval_nav_cell(idx - 1) != 1:
		return false
	if sr == 0 and _eval_nav_cell(idx + 1) != 1:
		return false
	if su == 0 and _eval_nav_cell(idx - NAV_W) != 1:
		return false
	if sd == 0 and _eval_nav_cell(idx + NAV_W) != 1:
		return false
	var yb: float = _nav_walk_y[idx]
	if _nav_walk_y_ok[idx] == 0:
		yb = sample_walkable_y(NAV_MIN_X + (float(ix) + 0.5) * NAV_CELL, NAV_MIN_Z + (float(iz) + 0.5) * NAV_CELL)
		_nav_walk_y[idx] = yb
		_nav_walk_y_ok[idx] = 1
	# 0.24m cell-quantization slack prevents 144Hz+/slow invisible walls on Stair A/B/C first step while still 100% blocking real cliffs (>= 1.0m)!
	return absf(yb - ya) <= 0.24 + 1.15 * a.distance_to(b)


static func _can_stand_move(a: Vector2, b: Vector2) -> bool:
	return _can_stand_move_fast(a, _fast_walk_y(a.x, a.y), b)


static func _clamp_deck_rails(cur_p: Vector2, p: Vector2) -> Vector2:
	var px: float = clampf(p.x, WALK_MIN_X, WALK_MAX_X)
	var pz: float = clampf(p.y, WALK_MIN_Z, WALK_MAX_Z)
	p = Vector2(px, pz)
	# Fast AABB rejection: 95% of map is far from Pier & Bridge -> skip 6 function calls!
	var near_pier: bool = (cur_p.x >= 2.8 and cur_p.x <= 20.4 and cur_p.y >= 4.4 and cur_p.y <= 12.6) or (px >= 2.8 and px <= 20.4 and pz >= 4.4 and pz <= 12.6)
	if near_pier:
		var was_on_pier: bool = is_on_pier(cur_p.x, cur_p.y) and cur_p.x > PIER_MIN_X + 0.3
		if was_on_pier:
			if p.x > PIER_MIN_X + 0.3:
				# If ALREADY standing on the boat-boarding steps, lock X inside the stair gate FIRST -> ZERO 1.2m lateral teleport through pier railing!
				var was_on_steps: bool = cur_p.y > PIER_MAX_Z - 0.22
				if was_on_steps:
					p.x = clampf(p.x, PIER_MAX_X - 4.95, PIER_MAX_X - 2.85)
				var in_gate_x: bool = (p.x >= PIER_MAX_X - 4.95 and p.x <= PIER_MAX_X - 2.85)
				var max_z_allow: float = (PIER_MAX_Z + 0.56) if in_gate_x else (PIER_MAX_Z - 0.65)
				p.y = clampf(p.y, PIER_MIN_Z + 0.62, max_z_allow)
				if p.y > PIER_MAX_Z - 0.22:
					p.x = clampf(p.x, PIER_MAX_X - 4.95, PIER_MAX_X - 2.85)
				else:
					p.x = minf(p.x, PIER_MAX_X - 0.52)
		elif is_on_pier(p.x, p.y) and p.x > PIER_MIN_X + 0.6:
			p = cur_p
	var near_br: bool = (cur_p.x >= 32.8 and cur_p.x <= 45.2 and cur_p.y >= -8.6 and cur_p.y <= -1.8) or (px >= 32.8 and px <= 45.2 and pz >= -8.6 and pz <= -1.8)
	if near_br:
		var was_on_br: bool = is_on_valley_bridge(cur_p.x, cur_p.y) and cur_p.x > BRIDGE_MIN_X + 0.05 and cur_p.x < BRIDGE_MAX_X - 0.05
		if was_on_br:
			if p.x > BRIDGE_MIN_X + 0.05 and p.x < BRIDGE_MAX_X - 0.05:
				p.y = clampf(p.y, BRIDGE_MIN_Z + 0.62, BRIDGE_MAX_Z - 0.62)
		elif is_on_valley_bridge(p.x, p.y):
			# Only enter bridge cleanly through its open West/East mouths (NEVER hop over side railings at the corners!)
			if p.x > BRIDGE_MIN_X + 0.35 and p.x < BRIDGE_MAX_X - 0.35:
				p = cur_p
			else:
				p.y = clampf(p.y, BRIDGE_MIN_Z + 0.62, BRIDGE_MAX_Z - 0.62)
	return p


static func is_clear_of_colliders(p: Vector2, unit_r: float = 0.58) -> bool:
	## Exact O(1) spawn & placement validator: checks 5-cell NavGrid footprint AND elevation-aware static_colliders clearance!
	var py: float = _fast_walk_y(p.x, p.y)
	if not _can_stand_move_fast(p, py, p):
		return false
	if static_colliders.is_empty():
		return true
	if _col_dirty:
		_ensure_col_grid()
	var ck: int = int(floor(p.x * COL_INV_CELL)) + int(floor(p.y * COL_INV_CELL)) * 4096
	if not _col_grid.has(ck):
		return true
	var ids: PackedInt32Array = _col_grid[ck]
	for idx in ids:
		if pvp_active_flag and _col_npc[idx] != 0:
			continue
		if absf(_col_y[idx] - py) > 2.6:
			continue
		var min_d: float = _col_rad[idx] + unit_r
		if p.distance_squared_to(_col_pos[idx]) < min_d * min_d:
			return false
	return true


static func _constrain_step(cur_p: Vector2, target_p: Vector2, unit_r: float) -> Vector2:
	## Bounds + Pier/Bridge side-rail clamps + Elevation-Aware O(1) Spatial-Hashed circle colliders (supports 200+ ZvZ units @ 60 FPS!).
	var p: Vector2 = _clamp_deck_rails(cur_p, target_p)
	if static_colliders.is_empty():
		return p
	if _col_dirty:
		_ensure_col_grid()
	var walker_y: float = _fast_walk_y(cur_p.x, cur_p.y)
	for _it in range(3):
		var ck: int = int(floor(p.x * COL_INV_CELL)) + int(floor(p.y * COL_INV_CELL)) * 4096
		if not _col_grid.has(ck):
			break
		var ids: PackedInt32Array = _col_grid[ck]
		var hit: bool = false
		for idx in ids:
			if pvp_active_flag and _col_npc[idx] != 0:
				continue
			if absf(_col_y[idx] - walker_y) > 2.6:
				continue
			var cp: Vector2 = _col_pos[idx]
			var min_d: float = _col_rad[idx] + unit_r
			var dv: Vector2 = p - cp
			var d2: float = dv.length_squared()
			if d2 < min_d * min_d:
				var nrm: Vector2 = (dv / sqrt(d2)) if d2 > 0.00001 else (cur_p - cp).normalized()
				if nrm.length_squared() < 0.01:
					nrm = Vector2(1.0, 0.0)
				p = cp + nrm * min_d
				hit = true
		if not hit:
			break
		p = _clamp_deck_rails(cur_p, p)
	return p


# Precomputed cos*cos and sin*cos for wall-glide angles (30, -30, 55, -55, 78, -78 deg) -> 0 trig & 0 Array allocs per step!
const _GLIDE_CC: Array[float] = [0.75, 0.75, 0.3289899, 0.3289899, 0.0432273, 0.0432273]
const _GLIDE_SC: Array[float] = [0.4330127, -0.4330127, 0.4698463, -0.4698463, 0.2033683, -0.2033683]

static func _try_nav_step(p: Vector2, step: Vector2, unit_r: float) -> Dictionary:
	var step_len2: float = step.length_squared()
	var want: Vector2 = p + step
	var cand: Vector2 = _constrain_step(p, want, unit_r)
	var ya: float = _fast_walk_y(p.x, p.y)
	var hit_eps: float = maxf(0.0015, sqrt(step_len2) * 0.15)
	if _can_stand_move_fast(p, ya, cand):
		return {"pos": cand, "hit": cand.distance_squared_to(want) > hit_eps * hit_eps, "stuck": false}
	if step_len2 < 0.00000025:
		return {"pos": p, "hit": true, "stuck": true}
	# Framerate-independent wall-glide (zero trig & zero Array allocation -> 60/144/240 FPS + 220-unit ZvZ!)
	var min_tv2: float = maxf(0.000001, step_len2 * 0.015)
	var sx: float = step.x
	var sz: float = step.y
	# Try dominant axis first, then minor axis
	var t1: Vector2 = Vector2(sx, 0.0) if absf(sx) >= absf(sz) else Vector2(0.0, sz)
	var t2: Vector2 = Vector2(0.0, sz) if absf(sx) >= absf(sz) else Vector2(sx, 0.0)
	if t1.length_squared() >= min_tv2:
		var c1: Vector2 = _constrain_step(p, p + t1, unit_r)
		if _can_stand_move_fast(p, ya, c1):
			return {"pos": c1, "hit": true, "stuck": false}
	if t2.length_squared() >= min_tv2:
		var c2: Vector2 = _constrain_step(p, p + t2, unit_r)
		if _can_stand_move_fast(p, ya, c2):
			return {"pos": c2, "hit": true, "stuck": false}
	for k in range(6):
		var cc: float = _GLIDE_CC[k]
		var sc: float = _GLIDE_SC[k]
		var tv := Vector2(sx * cc - sz * sc, sx * sc + sz * cc)
		if tv.length_squared() < min_tv2:
			continue
		var ck_p: Vector2 = _constrain_step(p, p + tv, unit_r)
		if _can_stand_move_fast(p, ya, ck_p):
			return {"pos": ck_p, "hit": true, "stuck": false}
	return {"pos": p, "hit": true, "stuck": true}


static func nav_wall_normal(p: Vector2, unit_r: float = 0.52) -> Vector2:
	## Outward wall normal (NavGrid cliffs/fences + O(1) Spatial-Hashed PvP Cover Pillars + Pier/Bridge rails!).
	var acc := Vector2.ZERO
	# 1. Static circle colliders (Elevation-Aware O(1) spatial hash lookup!)
	if not static_colliders.is_empty():
		if _col_dirty:
			_ensure_col_grid()
		var p_y: float = _fast_walk_y(p.x, p.y)
		var ck: int = int(floor(p.x * COL_INV_CELL)) + int(floor(p.y * COL_INV_CELL)) * 4096
		if _col_grid.has(ck):
			for idx in (_col_grid[ck] as PackedInt32Array):
				if pvp_active_flag and _col_npc[idx] != 0:
					continue
				if absf(_col_y[idx] - p_y) > 2.6:
					continue
				var cp: Vector2 = _col_pos[idx]
				var d: float = p.distance_to(cp)
				var thresh: float = _col_rad[idx] + unit_r + 0.16
				if d < thresh and d > 0.0001:
					acc += ((p - cp) / d) * 2.0
	# 2. Pier & Bridge side rails
	if is_on_pier(p.x, p.y) and p.x > PIER_MIN_X + 0.3:
		if p.y <= PIER_MIN_Z + 0.72: acc += Vector2(0.0, 1.5)
		if p.y >= PIER_MAX_Z - 0.75 and not is_on_boat_steps(p.x, p.y): acc += Vector2(0.0, -1.5)
		if p.x >= PIER_MAX_X - 0.62: acc += Vector2(-1.5, 0.0)
	if is_on_valley_bridge(p.x, p.y) and p.x > BRIDGE_MIN_X + 0.1 and p.x < BRIDGE_MAX_X - 0.1:
		if p.y <= BRIDGE_MIN_Z + 0.72: acc += Vector2(0.0, 1.5)
		if p.y >= BRIDGE_MAX_Z - 0.72: acc += Vector2(0.0, -1.5)
	# 3. NavGrid solid barriers (cliffs, fences, water banks, stair parapets)
	for k in range(8):
		var dir := Vector2.RIGHT.rotated(float(k) * TAU / 8.0)
		if is_nav_walkable(p.x + dir.x * 0.5, p.y + dir.y * 0.5):
			acc += dir
	return acc.normalized() if acc.length_squared() > 0.0001 else Vector2.ZERO


static func resolve_move(cur_p: Vector2, target_p: Vector2, unit_r: float = 0.52) -> Dictionary:
	## Swept sub-stepped movement (<= 0.20m per step) -> Walk, Click-Move, Dash, Knockback & Chain-Pull can NEVER tunnel
	## through fences, parapets, cliffs or deep water at ANY framerate. Returns {pos, elev_y, hit, normal}.
	var total: Vector2 = target_p - cur_p
	var total_len2: float = total.length_squared()
	# Zero-alloc single-step fast path (covers 98% of 60Hz walk/kite frames -> 220+ ZvZ fighters @ 60 FPS!)
	if total_len2 <= 0.04:
		var cand: Vector2 = _constrain_step(cur_p, target_p, unit_r)
		var ya: float = _fast_walk_y(cur_p.x, cur_p.y)
		if _can_stand_move_fast(cur_p, ya, cand):
			var hit_eps: float = maxf(0.0015, sqrt(total_len2) * 0.15)
			var did_hit: bool = cand.distance_squared_to(target_p) > hit_eps * hit_eps
			return {"pos": cand, "elev_y": sample_walkable_y(cand.x, cand.y), "hit": did_hit, "normal": nav_wall_normal(cand, unit_r) if did_hit else Vector2.ZERO}
		var r1: Dictionary = _try_nav_step(cur_p, total, unit_r)
		var p1: Vector2 = r1["pos"] as Vector2
		var h1: bool = bool(r1["hit"])
		return {"pos": p1, "elev_y": sample_walkable_y(p1.x, p1.y), "hit": h1, "normal": nav_wall_normal(p1, unit_r) if h1 else Vector2.ZERO}
	var n: int = maxi(1, int(ceil(sqrt(total_len2) * 5.0)))
	var step: Vector2 = total / float(n)
	var p: Vector2 = cur_p
	var hit: bool = false
	for _i in range(n):
		var r: Dictionary = _try_nav_step(p, step, unit_r)
		p = r["pos"] as Vector2
		if bool(r["hit"]):
			hit = true
		if bool(r["stuck"]):
			break
	return {"pos": p, "elev_y": sample_walkable_y(p.x, p.y), "hit": hit, "normal": nav_wall_normal(p, unit_r) if hit else Vector2.ZERO}


static func resolve_walkable_pos(cur_p: Vector2, target_p: Vector2, unit_r: float = 0.52) -> Vector2:
	return resolve_move(cur_p, target_p, unit_r)["pos"] as Vector2


static func resolve_pvp_step(cur_p: Vector2, target_p: Vector2, unit_r: float = 0.55) -> Dictionary:
	## Drop-in 1:1 CombatSim movement/dash/knockback/pull resolver: {pos, elev_y, hit, normal}.
	return resolve_move(cur_p, target_p, unit_r)


static func export_pvp_obstacles() -> Array[Dictionary]:
	## Exports solid world cover pillars, boulders, temple gates & tree trunks for CombatSim.external_obstacles!
	var out: Array[Dictionary] = []
	for c in static_colliders:
		var cr: float = float(c["r"])
		if cr >= 0.40:
			out.append({"pos": c["pos"] as Vector2, "r": cr, "blocks_proj": true})
	return out


static func raycast_pvp_los(from_p: Vector2, to_p: Vector2, proj_r: float = 0.12) -> Dictionary:
	## 3D Elevation-Aware Line-of-Sight Raycast for PvP Projectiles, Sniper Beams & Hooks:
	##   - Blocks shots/pulls that intersect 4m/8m mesa cliffs or rock massifs (0 cliff shooting exploits!)
	##   - Allows genuine high-ground -> low-ground shots when the ray clears the cliff rim!
	##   - Blocks shots hitting solid cover pillars, temple columns & large boulders via O(1) Spatial Hash!
	var d: Vector2 = to_p - from_p
	var dist: float = d.length()
	if dist < 0.05:
		return {"hit": false, "pos": to_p, "t": 1.0, "reason": ""}
	if _col_dirty and not static_colliders.is_empty():
		_ensure_col_grid()
	var y0: float = _fast_walk_y(from_p.x, from_p.y) + 1.08
	var y1: float = _fast_walk_y(to_p.x, to_p.y) + 1.08
	var steps: int = maxi(2, int(ceil(dist / 0.60)))
	var inv_steps: float = 1.0 / float(steps)
	var last_ck: int = -99999999
	var best_t: float = 2.0
	var hit_reason: String = ""
	var len_sq: float = d.length_squared()
	var dx: float = d.x
	var dz: float = d.y
	var fx0: float = from_p.x
	var fz0: float = from_p.y
	var dy_tot: float = y1 - y0

	for i in range(1, steps + 1):
		var t: float = float(i) * inv_steps
		if t >= best_t:
			break
		var px: float = fx0 + dx * t
		var pz: float = fz0 + dz * t
		var ray_y: float = y0 + dy_tot * t
		# 1. Check 3D terrain cliff occlusion (nav_height O(1) cache!)
		if i < steps:
			var terr_y: float = nav_height(px, pz)
			if terr_y > ray_y + 0.30:
				best_t = t
				hit_reason = "cliff"
				break
		# 2. Check solid cover pillars / boulders / trees inside the traversed 4m spatial-hash cell (0 Dict alloc!)
		var ck: int = int(floor(px * COL_INV_CELL)) + int(floor(pz * COL_INV_CELL)) * 4096
		if ck != last_ck:
			last_ck = ck
			if _col_grid.has(ck):
				for idx in (_col_grid[ck] as PackedInt32Array):
					var cr: float = _col_rad[idx]
					if cr < 0.44:
						continue # Small fence/lantern posts don't block high projectiles; pillars/boulders/trees (>=0.44m) DO!
					var cp: Vector2 = _col_pos[idx]
					var rr: float = maxf(0.18, cr + proj_r - 0.08)
					var fx: float = fx0 - cp.x
					var fz: float = fz0 - cp.y
					var b: float = 2.0 * (fx * dx + fz * dz)
					var cv: float = fx * fx + fz * fz - rr * rr
					if cv <= 0.0:
						if fx * dx + fz * dz < 0.0:
							best_t = 0.0; hit_reason = "cover"; break
						continue
					var disc: float = b * b - 4.0 * len_sq * cv
					if disc >= 0.0:
						var t_hit: float = (-b - sqrt(disc)) / (2.0 * len_sq)
						if t_hit >= 0.0 and t_hit <= 1.0 and t_hit < best_t:
							# Only block if obstacle base elevation is near the shot's altitude!
							var cy: float = _col_y[idx]
							var ry_at: float = y0 + dy_tot * t_hit
							if ry_at >= cy - 0.25 and ry_at <= cy + 3.6:
								best_t = t_hit; hit_reason = "cover"
	if best_t <= 1.0:
		return {"hit": true, "pos": from_p + d * clampf(best_t, 0.0, 1.0), "t": best_t, "reason": hit_reason}
	return {"hit": false, "pos": to_p, "t": 1.0, "reason": ""}


static func attach_to_combat_sim(sim: Object) -> void:
	## 1-Line Drop-In Bridge: connects this World Map 100% 1:1 to any CombatSim instance (movement, dash, wall-slam, pull, negative-safe bounds & 3D cliff LOS)!
	if sim == null:
		return
	sim.set("use_pillars", false)
	sim.set("world_step_resolver", Callable(WorldChunkData, "resolve_pvp_step"))
	sim.set("world_los_raycaster", Callable(WorldChunkData, "raycast_pvp_los"))
	sim.set("world_surface_y_sampler", Callable(WorldChunkData, "sample_walkable_y"))
	sim.set("world_bounds", Rect2(WALK_MIN_X, WALK_MIN_Z, WALK_MAX_X - WALK_MIN_X, WALK_MAX_Z - WALK_MIN_Z))
	sim.set("external_obstacles", []) # Handled natively in O(1) + 3D elevation by world_step_resolver & world_los_raycaster!


static func get_nav_kind(wx: float, wz: float) -> String:
	## Surface kind (footstep audio, prop placement). Walkability itself is decided by is_nav_walkable().
	if is_on_pier(wx, wz):
		return "pier"
	if is_on_valley_bridge(wx, wz) or is_on_sky_deck(wx, wz):
		return "bridge"
	if stair_at(wx, wz, STAIR_HALF_W) >= 0:
		return "road"
	if stair_at(wx, wz) >= 0:
		return "cliff"
	if is_on_ford_stones(wx, wz):
		return "shallow_water"
	var ty: float = sample_terrain_y(wx, wz)
	if ty < WATER_LEVEL_Y - 0.36:
		return "deep_water"
	if ty < WATER_LEVEL_Y + 0.06:
		return "shallow_water"
	if wx >= 46.5:
		var tr: int = tier_at(wx, wz)
		if tr > 0 and absf(ty - (TIER2_Y if tr == 2 else TIER1_Y)) <= 0.35:
			return "road" if dist_to_mountain_path(wx, wz) < 1.6 else "land"
		if ty > 1.0:
			return "cliff"
	elif ty > 1.35:
		return "cliff"
	var in_ford_bank: bool = (wx >= 32.5 and wx <= 46.8 and wz >= 0.2 and wz <= 7.2)
	if not in_ford_bank:
		var gx: float = sample_terrain_y(wx + 0.5, wz) - sample_terrain_y(wx - 0.5, wz)
		var gz: float = sample_terrain_y(wx, wz + 0.5) - sample_terrain_y(wx, wz - 0.5)
		if sqrt(gx * gx + gz * gz) > 0.64:
			return "cliff"
	if dist_to_highway(wx, wz) <= 3.35:
		return "road"
	return "land"


static func _near_stair_mouth(fp: Vector2) -> bool:
	## Stair flight + its landing + a small margin -> never fence across a stair mouth.
	for i in range(MOUNTAIN_STAIRS.size()):
		var sl: Vector3 = stair_local(i, fp.x, fp.y)
		var st: Dictionary = MOUNTAIN_STAIRS[i]
		var L: float = maxf(0.001, (st["a"] as Vector2).distance_to(st["b"] as Vector2))
		if absf(sl.y) <= STAIR_HALF_W + STAIR_PARAPET_W + 0.05 and sl.x >= -0.05 and sl.x <= 1.0 + (STAIR_LANDING + 0.4) / L:
			return true
	return false


static func compute_cliff_fence_runs() -> Array:
	## Auto-derives wooden fence polylines from the SAME tier outlines: fence ONLY where the outside truly drops >= 1.2m,
	## skipping stair mouths & the Sky Deck. Inset 0.35m onto the flat plateau top. Returns Array of Array[Vector2].
	var runs: Array = []
	for tier_def in [[TIER1_POLY, TIER1_Y], [TIER2_POLY, TIER2_Y]]:
		var poly: Array[Vector2] = tier_def[0]
		var ty0: float = float(tier_def[1])
		var samples: Array = [] # [Vector2 fence_pt, bool fenced]
		var n: int = poly.size()
		for i in range(n):
			var a: Vector2 = poly[i]
			var b: Vector2 = poly[(i + 1) % n]
			var e: Vector2 = b - a
			var L: float = e.length()
			var nrm := Vector2(e.y, -e.x).normalized()
			if poly_sdf(poly, (a + b) * 0.5 + nrm * 0.1) < 0.0:
				nrm = -nrm # make nrm point OUTWARD
			var steps: int = maxi(1, int(ceil(L / 0.25)))
			for k in range(steps):
				var q: Vector2 = a + e * (float(k) / float(steps))
				var fp: Vector2 = q - nrm * 0.35
				var outside_y: float = sample_terrain_y(q.x + nrm.x * 2.3, q.y + nrm.y * 2.3)
				var fenced: bool = outside_y < ty0 - 1.2
				if _near_stair_mouth(fp):
					fenced = false
				if absf(fp.x - SKY_DECK_POS.x) <= SKY_DECK_HALF.x + 0.12 and absf(fp.y - SKY_DECK_POS.y) <= SKY_DECK_HALF.y + 0.6:
					fenced = false
				samples.append([fp, fenced])
		var m: int = samples.size()
		var start: int = -1
		for k in range(m):
			if not bool(samples[k][1]):
				start = k
				break
		if start < 0:
			var loop: Array = []
			for k in range(m):
				loop.append(samples[k][0])
			loop.append(samples[0][0])
			runs.append(loop)
			continue
		var cur: Array = []
		for kk in range(1, m + 1):
			var s: Array = samples[(start + kk) % m]
			if bool(s[1]):
				cur.append(s[0])
			else:
				if cur.size() >= 2:
					runs.append(cur)
				cur = []
		if cur.size() >= 2:
			runs.append(cur)
	return runs


static func get_zone_at(wx: float, wz: float) -> Dictionary:
	# Entire Wooden Harbor Pier & Boat Boarding Steps always belong to Safe Emerald Harbor Outpost!
	if is_on_pier(wx, wz):
		return MONSTER_ZONES[0]
	var p := Vector2(wx, wz)
	var best_z: Dictionary = {}
	var best_d: float = 9999.0
	for z in MONSTER_ZONES:
		var d: float = p.distance_to(z["center"] as Vector2)
		if d <= float(z["radius"]) and d < best_d:
			best_d = d
			best_z = z
	if best_z.is_empty():
		var dj: float = dark_jungle_factor(wx, wz)
		if dj > 0.42:
			return {"id": "wild_dark_jungle", "name_th": "ป่าดิบดงดิบมืด", "sub_th": "เขตสำรวจป่าลึก", "lv_min": 6, "lv_max": 12, "is_safe": false, "biome": "dark_jungle"}
		return {"id": "wild_meadow", "name_th": "หุบเขาทุ่งหญ้ามรกต", "sub_th": "ถนนหลัก & เส้นทางสำรวจ", "lv_min": 1, "lv_max": 5, "is_safe": false, "biome": "sunlit_meadow"}
	return best_z


static func generate_chunk_textures(res: int = 256) -> Dictionary:
	## Generates the 3 Map-Driven Chunk Data Textures (Splatmap RGBA, Macro Mood/Shadow/Wetness/AO RGBA)
	## covering BOTH Part 1 (Chunk 0,0) & Part 2 (Chunk 1,0) seamlessly in ONE ultra-fast GPU shader pass!
	var res_x: int = int(res * 1.4)
	var splat := Image.create(res_x, res, false, Image.FORMAT_RGBA8)
	var macro := Image.create(res_x, res, false, Image.FORMAT_RGBA8)

	for iy in range(res):
		var vz: float = (float(iy) / float(res - 1) - 0.5) * CHUNK_SIZE
		for ix in range(res_x):
			var vx: float = CHUNK_CENTER_X + (float(ix) / float(res_x - 1) - 0.5) * CHUNK_SIZE_X
			var ty: float = sample_terrain_y(vx, vz)
			var d_road: float = dist_to_highway(vx, vz)
			var d_bay: float = bay_signed_dist(vx, vz)
			var d_st: float = stream_signed_dist(vx, vz) if vx > 25.0 else 99.0
			var d_wat: float = minf(d_bay, d_st)
			var camp_d: float = Vector2(vx + 3.0, vz - 8.2).length()
			var dj: float = dark_jungle_factor(vx, vz)
			var pud: float = puddle_factor(vx, vz)

			# --- SPLATMAP RGBA ---
			# R = Mossy Jungle Floor, G = Drivable Stepping-Stone Highway & Switchback, B = Outpost/Cavern Stone Plaza, A = Wet Beach/Stream Bed
			var w_road: float = (1.0 - _smoothstep_f(2.45, 4.15, d_road)) * _smoothstep_f(-0.2, 2.2, d_wat)
			var w_plaza: float = (1.0 - _smoothstep_f(4.2, 6.2, camp_d)) * 0.94
			var cav_d: float = Vector2(vx - SUMMIT_PLAZA_POS.x, vz - SUMMIT_PLAZA_POS.y).length()
			w_plaza = maxf(w_plaza, (1.0 - _smoothstep_f(3.2, 5.5, cav_d)) * 0.94)
			var gate_d: float = Vector2(vx - MOUNTAIN_GATE_POS.x, vz - MOUNTAIN_GATE_POS.y).length()
			w_plaza = maxf(w_plaza, (1.0 - _smoothstep_f(2.4, 4.2, gate_d)) * 0.72)
			# Seamless stone apron linking Camp Rest Bay straight into the Pier Ramp (ZERO grass gap!)
			var d_quay_seg: float = Vector2(vx - clampf(vx, -2.5, 5.8), vz - 8.0).length()
			w_plaza = maxf(w_plaza, (1.0 - _smoothstep_f(2.1, 3.5, d_quay_seg)) * 0.92 * _smoothstep_f(-0.2, 2.4, d_bay))
			# Part 1 10-Player Open Battlegrounds: crisp arena/glade paving across East Glade, North Glade, Dark Jungle & Lagoon!
			var dx_ma: float = maxf(0.0, absf(vx - MEADOW_ARENA_POS.x) - (MEADOW_ARENA_HALF.x - 0.8))
			var dz_ma: float = maxf(0.0, absf(vz - MEADOW_ARENA_POS.y) - (MEADOW_ARENA_HALF.y - 0.8))
			var d_ma_p: float = sqrt(dx_ma * dx_ma + dz_ma * dz_ma)
			w_road = maxf(w_road, (1.0 - _smoothstep_f(0.0, 1.6, d_ma_p)) * 0.72)
			var dx_ng: float = maxf(0.0, absf(vx - NORTH_GLADE_POS.x) - (NORTH_GLADE_HALF.x - 1.2))
			var dz_ng: float = maxf(0.0, absf(vz - NORTH_GLADE_POS.y) - (NORTH_GLADE_HALF.y - 1.2))
			var d_ng_p: float = sqrt(dx_ng * dx_ng + dz_ng * dz_ng)
			w_road = maxf(w_road, (1.0 - _smoothstep_f(0.0, 1.8, d_ng_p)) * 0.52)
			var d_ja_p: float = Vector2(vx - JUNGLE_ARENA_POS.x, vz - JUNGLE_ARENA_POS.y).length()
			w_plaza = maxf(w_plaza, (1.0 - _smoothstep_f(JUNGLE_ARENA_R - 0.8, JUNGLE_ARENA_R + 1.2, d_ja_p)) * 0.90)
			var d_la_p: float = Vector2(vx - LAGOON_ARENA_POS.x, vz - LAGOON_ARENA_POS.y).length()
			w_road = maxf(w_road, (1.0 - _smoothstep_f(LAGOON_ARENA_R - 0.8, LAGOON_ARENA_R + 1.2, d_la_p)) * 0.76 * _smoothstep_f(0.8, 2.6, d_bay))
			var w_shore: float = clampf((1.0 - _smoothstep_f(-0.4, 2.8, d_wat)) + pud * 0.55, 0.0, 1.0)
			var w_grass: float = maxf(0.05, 1.0 - clampf(w_road + w_plaza + w_shore * 0.85, 0.0, 0.98))
			var s_sum: float = maxf(0.001, w_grass + w_road + w_plaza + w_shore)
			splat.set_pixel(ix, iy, Color(w_grass / s_sum, w_road / s_sum, w_plaza / s_sum, w_shore / s_sum))

			# --- MACRO MOOD / SHADOW / WETNESS / AO MAP ---
			var d1: float = sin(vx * 0.21 + vz * 0.17 + cos(vx * 0.13 - vz * 0.19) * 1.6) * 0.5 + 0.5
			var d2: float = cos(vx * 0.37 - vz * 0.29 + 0.9) * 0.5 + 0.5
			var sun_shaft: float = _smoothstep_f(0.58, 0.94, d1 * 0.62 + d2 * 0.38) * 0.32
			var canopy_light: float = clampf(lerpf(0.98, 0.56 + sun_shaft, dj), 0.54, 1.0)
			var shore_wet: float = (1.0 - _smoothstep_f(-0.3, 1.8, d_wat)) * 0.68
			var wet_v: float = clampf(maxf(pud, shore_wet), 0.0, 1.0)
			var ao_v: float = 1.0
			if vx > PIER_MIN_X - 0.8 and vx < PIER_MAX_X + 0.8 and vz > PIER_MIN_Z - 1.2 and vz < PIER_MAX_Z + 1.2:
				ao_v *= 0.62
			if vx > BRIDGE_MIN_X - 0.5 and vx < BRIDGE_MAX_X + 0.5 and vz > BRIDGE_MIN_Z - 0.8 and vz < BRIDGE_MAX_Z + 0.8:
				ao_v *= 0.68
			if ty < WATER_LEVEL_Y:
				ao_v *= clampf(0.55 + (ty - (-1.98)) * 0.25, 0.45, 0.95)
			var warm_v: float = clampf((vx + 16.0) / 48.0 - dj * 0.45, 0.0, 1.0)
			macro.set_pixel(ix, iy, Color(canopy_light, wet_v, ao_v, warm_v))

	return {
		"splat_tex": ImageTexture.create_from_image(splat),
		"macro_tex": ImageTexture.create_from_image(macro),
	}
