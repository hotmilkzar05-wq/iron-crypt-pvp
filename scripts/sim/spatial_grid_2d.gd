class_name SpatialGrid2D
extends RefCounted
## O(1) Spatial Hash Grid for Server-Ready Combat & Open-World AOI Interest Management.
## - Used by CombatSim (cell_size = 4.0) to eliminate O(N^2) separation, targeting, AoE, projectile & flag scans.
## - Used by Open-World Server AOI (cell_size = 16.0, +/-18 tiles) to stream ONLY nearby entities to each client.
## - Pure RefCounted, zero SceneTree nodes, zero string/Vector2i key allocations (packed 32-bit int cell keys).

const KEY_BIAS: int = 32768
const KEY_MASK: int = 0xFFFF

var cell_size: float = 4.0
var inv_cell_size: float = 0.25

# Packed cell_key -> Array[Dictionary] (bucket arrays are pooled and cleared in-place each tick -> ZERO per-tick GC churn!)
var _all_buckets: Dictionary = {}
var _blue_buckets: Dictionary = {}
var _red_buckets: Dictionary = {}
var _mob_buckets: Dictionary = {}
var _used_buckets: Array[Array] = []

# Per-tick flat alive caches (rebuilt once in O(N), avoids allocating fresh arrays on full-arena queries)
var alive_all: Array[Dictionary] = []
var alive_blue: Array[Dictionary] = []
var alive_red: Array[Dictionary] = []
var alive_mob: Array[Dictionary] = []
var uid_map: Dictionary = {}


func _init(p_cell_size: float = 4.0) -> void:
	set_cell_size(p_cell_size)


func set_cell_size(p_cell_size: float) -> void:
	cell_size = maxf(0.5, p_cell_size)
	inv_cell_size = 1.0 / cell_size


func clear() -> void:
	for b in _used_buckets:
		b.clear()
	_used_buckets.clear()
	# Periodically prune stale empty cell keys only if grid grew very large (e.g. open-world travel across >512 cells)
	if _all_buckets.size() > 512:
		_all_buckets.clear()
		_blue_buckets.clear()
		_red_buckets.clear()
		_mob_buckets.clear()
	alive_all.clear()
	alive_blue.clear()
	alive_red.clear()
	alive_mob.clear()
	uid_map.clear()


func _cell_key(cx: int, cy: int) -> int:
	return ((cx + KEY_BIAS) << 16) | ((cy + KEY_BIAS) & KEY_MASK)


func _insert_bucket(table: Dictionary, key: int, unit: Dictionary) -> void:
	var arr = table.get(key)
	if arr == null:
		var nb: Array = [unit]
		table[key] = nb
		_used_buckets.append(nb)
	else:
		var a: Array = arr as Array
		if a.is_empty():
			_used_buckets.append(a)
		a.append(unit)


func insert_unit(unit: Dictionary, side: String) -> void:
	var p: Vector2 = unit["pos"]
	var cx: int = int(floor(p.x * inv_cell_size))
	var cy: int = int(floor(p.y * inv_cell_size))
	var key: int = ((cx + KEY_BIAS) << 16) | ((cy + KEY_BIAS) & KEY_MASK)
	_insert_bucket(_all_buckets, key, unit)
	alive_all.append(unit)
	uid_map[int(unit["uid"])] = unit
	if side == "blue":
		_insert_bucket(_blue_buckets, key, unit)
		alive_blue.append(unit)
	elif side == "red":
		_insert_bucket(_red_buckets, key, unit)
		alive_red.append(unit)
	else:
		_insert_bucket(_mob_buckets, key, unit)
		alive_mob.append(unit)


func rebuild_from_sim(sim) -> void:
	clear()
	if bool(sim.hero.get("alive", false)):
		insert_unit(sim.hero, "blue")
	else:
		uid_map[0] = sim.hero
	for al in sim.party_allies:
		var a_uid: int = int(al.get("uid", -1))
		if bool(al.get("alive", false)):
			insert_unit(al, "blue")
		else:
			uid_map[a_uid] = al
	for m in sim.monsters:
		var m_uid: int = int(m.get("uid", -1))
		if bool(m.get("alive", false)):
			var s: String = "red" if bool(m.get("is_player_fighter", false)) else "pve_mob"
			insert_unit(m, s)
		else:
			uid_map[m_uid] = m


func _query_table_rect(table: Dictionary, center: Vector2, radius: float, out_arr: Array[Dictionary]) -> void:
	if table.is_empty():
		return
	var min_cx: int = int(floor((center.x - radius) * inv_cell_size))
	var max_cx: int = int(floor((center.x + radius) * inv_cell_size))
	var min_cy: int = int(floor((center.y - radius) * inv_cell_size))
	var max_cy: int = int(floor((center.y + radius) * inv_cell_size))
	for cx in range(min_cx, max_cx + 1):
		var col_hi: int = (cx + KEY_BIAS) << 16
		for cy in range(min_cy, max_cy + 1):
			var bucket = table.get(col_hi | ((cy + KEY_BIAS) & KEY_MASK))
			if bucket != null:
				for u in (bucket as Array):
					out_arr.append(u)


func query_all_in_box(center: Vector2, radius: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	_query_table_rect(_all_buckets, center, radius, out)
	return out


func query_enemies_in_box(center: Vector2, radius: float, my_side: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if my_side == "blue":
		if not alive_red.is_empty(): _query_table_rect(_red_buckets, center, radius, out)
		if not alive_mob.is_empty(): _query_table_rect(_mob_buckets, center, radius, out)
	elif my_side == "red":
		if not alive_blue.is_empty(): _query_table_rect(_blue_buckets, center, radius, out)
		if not alive_mob.is_empty(): _query_table_rect(_mob_buckets, center, radius, out)
	else: # pve_mob
		if not alive_blue.is_empty(): _query_table_rect(_blue_buckets, center, radius, out)
		if not alive_red.is_empty(): _query_table_rect(_red_buckets, center, radius, out)
	return out


func query_allies_in_box(center: Vector2, radius: float, my_side: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if my_side == "blue":
		if not alive_blue.is_empty(): _query_table_rect(_blue_buckets, center, radius, out)
	elif my_side == "red":
		if not alive_red.is_empty(): _query_table_rect(_red_buckets, center, radius, out)
	else:
		if not alive_mob.is_empty(): _query_table_rect(_mob_buckets, center, radius, out)
	return out


func query_aoi_radius(center: Vector2, half_extent: float = 18.0) -> Array[Dictionary]:
	## Server AOI Interest Management query: returns ONLY alive entities within circular radius `half_extent`.
	var out: Array[Dictionary] = []
	var r2: float = half_extent * half_extent
	var cx0: float = center.x
	var cy0: float = center.y
	var min_cx: int = int(floor((cx0 - half_extent) * inv_cell_size))
	var max_cx: int = int(floor((cx0 + half_extent) * inv_cell_size))
	var min_cy: int = int(floor((cy0 - half_extent) * inv_cell_size))
	var max_cy: int = int(floor((cy0 + half_extent) * inv_cell_size))
	for cx in range(min_cx, max_cx + 1):
		var col_hi: int = (cx + KEY_BIAS) << 16
		for cy in range(min_cy, max_cy + 1):
			var bucket = _all_buckets.get(col_hi | ((cy + KEY_BIAS) & KEY_MASK))
			if bucket != null:
				for u in (bucket as Array):
					var up: Vector2 = u["pos"]
					var dx: float = up.x - cx0
					var dy: float = up.y - cy0
					if dx * dx + dy * dy <= r2:
						out.append(u)
	return out


func query_separation_neighbors(unit_pos: Vector2, radius: float, out_arr: Array) -> void:
	## Zero-allocation neighbor collector into caller-supplied reusable array!
	out_arr.clear()
	var min_cx: int = int(floor((unit_pos.x - radius) * inv_cell_size))
	var max_cx: int = int(floor((unit_pos.x + radius) * inv_cell_size))
	var min_cy: int = int(floor((unit_pos.y - radius) * inv_cell_size))
	var max_cy: int = int(floor((unit_pos.y + radius) * inv_cell_size))
	for cx in range(min_cx, max_cx + 1):
		var col_hi: int = (cx + KEY_BIAS) << 16
		for cy in range(min_cy, max_cy + 1):
			var bucket = _all_buckets.get(col_hi | ((cy + KEY_BIAS) & KEY_MASK))
			if bucket != null:
				for u in (bucket as Array):
					out_arr.append(u)


func get_stats() -> Dictionary:
	var max_occ: int = 0
	for k in _all_buckets.keys():
		var sz: int = (_all_buckets[k] as Array).size()
		if sz > max_occ:
			max_occ = sz
	return {
		"cell_size": cell_size,
		"alive_units": alive_all.size(),
		"active_cells": _all_buckets.size(),
		"max_bucket_occupancy": max_occ,
	}
