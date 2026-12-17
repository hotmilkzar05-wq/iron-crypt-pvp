class_name SharedHeroProfile
extends RefCounted
## IRON CRYPT — Unified Save Profile Shared Between Open-World & PvP 3D Arena!
## Reads/patches `user://world_explore_save.json` safely so switching scenes NEVER loses level, gold, materials, mix-match gear, or RO 6-stats!

const SAVE_PATH := "user://world_explore_save.json"
const SAVE_TMP_PATH := "user://world_explore_save.json.tmp"
const SAVE_BAK_PATH := "user://world_explore_save.json.bak"
const DEFAULT_HERO_NAME := "ผู้กล้าหุบเขา"
const MAX_NAME_LEN: int = 16
const KEY_ART_PATH := "res://assets/ui/iron_crypt_key_art.png"

const SERVERS: Array[Dictionary] = [
	{"id": "sea_01", "name_th": "SEA-01 หุบเขามรกต", "status_th": "ปกติ · 24ms", "col": Color(0.42, 0.96, 0.64)},
	{"id": "sea_02", "name_th": "SEA-02 ปราสาทจักรกลรูน", "status_th": "คนหนาแน่น · 31ms", "col": Color(1.00, 0.80, 0.34)},
	{"id": "th_01",  "name_th": "TH-01 แดนตะวันออก", "status_th": "เปิดใหม่ · 18ms", "col": Color(0.46, 0.88, 1.00)},
]

static var skip_next_title_screen: bool = false
static var _mem_cache: Dictionary = {}
static var _mem_loaded: bool = false
static var _last_saved_payload: String = ""


static func invalidate_cache() -> void:
	_mem_cache.clear()
	_mem_loaded = false
	_last_saved_payload = ""


static func sanitize_account_id(raw_id: String) -> String:
	var s: String = raw_id.strip_edges().replace("\n", "").replace("\r", "")
	if s.length() > 36:
		s = s.substr(0, 36)
	return s


static func get_server_info(server_id: String) -> Dictionary:
	for sv in SERVERS:
		if str(sv["id"]) == server_id:
			return sv
	return SERVERS[0]


static func generate_guest_id() -> String:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	return "GUEST-%04d" % rng.randi_range(1000, 9999)


static func sanitize_name(raw_name: String) -> String:
	var s: String = raw_name.strip_edges().replace("\n", "").replace("\r", "")
	if s.length() > MAX_NAME_LEN:
		s = s.substr(0, MAX_NAME_LEN)
	return DEFAULT_HERO_NAME if s.is_empty() else s


static func _read_json_dict(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var txt: String = f.get_as_text()
	f.close()
	if txt.strip_edges().is_empty():
		return {}
	var parsed = JSON.parse_string(txt)
	if parsed is Dictionary and not (parsed as Dictionary).is_empty():
		return (parsed as Dictionary).duplicate(true)
	return {}


static func load_profile() -> Dictionary:
	if _mem_loaded:
		return _mem_cache.duplicate(true)
	var primary: Dictionary = _read_json_dict(SAVE_PATH)
	if not primary.is_empty():
		_mem_cache = primary.duplicate(true)
		_mem_loaded = true
		return primary
	# Automatic .bak recovery if primary save was truncated/corrupted by an OS kill mid-write!
	var backup: Dictionary = _read_json_dict(SAVE_BAK_PATH)
	if not backup.is_empty():
		_mem_cache = backup.duplicate(true)
		_mem_loaded = true
		return backup
	_mem_cache = {}
	_mem_loaded = true
	return {}


static func _write_atomic_json(data: Dictionary) -> void:
	## Crash-safe atomic save: flushes .tmp, never deletes .bak before safe swap, and only caches _last_saved_payload on verified disk write!
	_mem_cache = data.duplicate(true)
	_mem_loaded = true
	var payload: String = JSON.stringify(data)
	if payload == _last_saved_payload and FileAccess.file_exists(SAVE_PATH):
		return
	var tmp_abs: String = ProjectSettings.globalize_path(SAVE_TMP_PATH)
	var save_abs: String = ProjectSettings.globalize_path(SAVE_PATH)
	var bak_abs: String = ProjectSettings.globalize_path(SAVE_BAK_PATH)
	var ft := FileAccess.open(SAVE_TMP_PATH, FileAccess.WRITE)
	if ft == null:
		return
	ft.store_string(payload)
	ft.flush()
	var tmp_err: Error = ft.get_error()
	ft.close()
	if tmp_err != OK:
		return
	# Preserve existing valid save in .bak BEFORE replacing SAVE_PATH (never leave 0 copies on disk!)
	if FileAccess.file_exists(SAVE_PATH):
		var old_raw: String = FileAccess.get_file_as_string(SAVE_PATH)
		if old_raw.length() > 12:
			var fb := FileAccess.open(SAVE_BAK_PATH, FileAccess.WRITE)
			if fb != null:
				fb.store_string(old_raw)
				fb.flush()
				fb.close()
	var wrote_ok: bool = false
	# On Windows, rename_absolute fails if target exists; remove target ONLY when valid .tmp AND .bak exist!
	var err: Error = DirAccess.rename_absolute(tmp_abs, save_abs)
	if err != OK and FileAccess.file_exists(SAVE_BAK_PATH):
		if FileAccess.file_exists(SAVE_PATH):
			DirAccess.remove_absolute(save_abs)
		err = DirAccess.rename_absolute(tmp_abs, save_abs)
	if err == OK:
		wrote_ok = true
	else:
		var fd := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
		if fd != null:
			fd.store_string(payload)
			fd.flush()
			wrote_ok = (fd.get_error() == OK)
			fd.close()
		if FileAccess.file_exists(SAVE_TMP_PATH):
			DirAccess.remove_absolute(tmp_abs)
	if wrote_ok:
		if not FileAccess.file_exists(SAVE_BAK_PATH):
			var fb2 := FileAccess.open(SAVE_BAK_PATH, FileAccess.WRITE)
			if fb2 != null:
				fb2.store_string(payload)
				fb2.flush()
				fb2.close()
		_last_saved_payload = payload
	var _unused_bak := bak_abs


static func patch_profile(updates: Dictionary) -> Dictionary:
	## Merges partial fields (e.g. hero_name, equipped_gear, pc_scheme, ro_stats) into the shared save without wiping other progress!
	var data: Dictionary = load_profile()
	if data.is_empty():
		data = {"version": 3}
	for k in updates.keys():
		if k == "hero_name":
			data[k] = sanitize_name(str(updates[k]))
		elif k in ["quest_progress", "unlocked_gear", "gear_mastery"] and updates[k] is Dictionary:
			# Replace quest_progress / unlocked_gear / gear_mastery wholesale so reset/advance NEVER resurrects stale disk state!
			data[k] = (updates[k] as Dictionary).duplicate(true)
		elif updates[k] is Dictionary:
			var sub: Dictionary = (data.get(k, {}) as Dictionary).duplicate(true) if data.get(k) is Dictionary else {}
			var src: Dictionary = updates[k] as Dictionary
			for sk in src.keys():
				sub[sk] = src[sk]
			data[k] = sub
		else:
			data[k] = updates[k]
	data["version"] = maxi(3, int(data.get("version", 3)))
	_write_atomic_json(data)
	return data
