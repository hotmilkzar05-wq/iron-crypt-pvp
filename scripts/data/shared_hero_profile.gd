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
static var _io_mutex: Mutex = Mutex.new()
static var _pending_payload: String = ""
static var _io_task_running: bool = false
static var _io_task_id: int = -1
static var _io_paths_cached: bool = false
static var _tmp_abs: String = ""
static var _save_abs: String = ""
static var _bak_abs: String = ""


static func flush_pending_io() -> void:
	## Synchronously waits for & reaps any in-flight WorkerThreadPool save task (call on pause, close, scene exit, or cache reload!).
	var tid: int = -1
	_io_mutex.lock()
	tid = _io_task_id
	_io_mutex.unlock()
	if tid >= 0:
		WorkerThreadPool.wait_for_task_completion(tid)
		_io_mutex.lock()
		if _io_task_id == tid:
			_io_task_id = -1
		_io_mutex.unlock()


static func invalidate_cache() -> void:
	flush_pending_io()
	_mem_cache.clear()
	_mem_loaded = false
	_io_mutex.lock()
	_last_saved_payload = ""
	_io_mutex.unlock()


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
	flush_pending_io()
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


static func _ensure_io_paths() -> void:
	if _io_paths_cached:
		return
	_tmp_abs = ProjectSettings.globalize_path(SAVE_TMP_PATH)
	_save_abs = ProjectSettings.globalize_path(SAVE_PATH)
	_bak_abs = ProjectSettings.globalize_path(SAVE_BAK_PATH)
	_io_paths_cached = true


static func _write_payload_to_disk(payload: String, tmp_abs: String, save_abs: String, bak_abs: String) -> bool:
	## Crash-safe atomic write with zero redundant file copy / double-fsync:
	## 1) Write & flush .tmp (guaranteed complete valid copy on disk!)
	## 2) Rotate existing save -> .bak safely (never truncating save if rotation fails!)
	## 3) Rename .tmp -> save!
	var ft := FileAccess.open(tmp_abs, FileAccess.WRITE)
	if ft == null:
		return false
	ft.store_string(payload)
	ft.flush()
	var tmp_err: Error = ft.get_error()
	ft.close()
	if tmp_err != OK:
		return false
	var has_existing: bool = FileAccess.file_exists(save_abs)
	if has_existing:
		# Keep .bak untouched if save_abs is locked; only rotate when .tmp is verified on disk!
		var bak_old: String = bak_abs + ".old"
		if FileAccess.file_exists(bak_abs):
			if FileAccess.file_exists(bak_old):
				DirAccess.remove_absolute(bak_old)
			DirAccess.rename_absolute(bak_abs, bak_old)
		var rot_err: Error = DirAccess.rename_absolute(save_abs, bak_abs)
		if rot_err != OK:
			# Restore previous .bak if save_abs couldn't be moved (e.g., Windows AV lock) & bail so caller can retry!
			if FileAccess.file_exists(bak_old) and not FileAccess.file_exists(bak_abs):
				DirAccess.rename_absolute(bak_old, bak_abs)
			return false
		if FileAccess.file_exists(bak_old):
			DirAccess.remove_absolute(bak_old)
	var err: Error = DirAccess.rename_absolute(tmp_abs, save_abs)
	if err == OK:
		return true
	# Only fallback direct-write if a valid .bak exists (so disk NEVER has 0 valid copies!)
	if FileAccess.file_exists(bak_abs) or not has_existing:
		var fd := FileAccess.open(save_abs, FileAccess.WRITE)
		var ok_fb: bool = false
		if fd != null:
			fd.store_string(payload)
			fd.flush()
			ok_fb = (fd.get_error() == OK)
			fd.close()
		if ok_fb and FileAccess.file_exists(tmp_abs):
			DirAccess.remove_absolute(tmp_abs)
		return ok_fb
	return false


static func _drain_io_worker() -> void:
	while true:
		_io_mutex.lock()
		var next_p: String = _pending_payload
		_pending_payload = ""
		if next_p.is_empty():
			_io_task_running = false
			_io_mutex.unlock()
			return
		var t_a: String = _tmp_abs
		var s_a: String = _save_abs
		var b_a: String = _bak_abs
		_io_mutex.unlock()
		var ok_w: bool = _write_payload_to_disk(next_p, t_a, s_a, b_a)
		if ok_w:
			_io_mutex.lock()
			_last_saved_payload = next_p
			_io_mutex.unlock()


static func _write_atomic_json(data: Dictionary) -> void:
	## Non-blocking crash-safe atomic save via WorkerThreadPool (zero 15-80ms mid-combat disk hitches + reaped TaskIDs!).
	_mem_cache = data.duplicate(true)
	_mem_loaded = true
	var payload: String = JSON.stringify(data)
	_ensure_io_paths()
	if OS.has_feature("web") or DisplayServer.get_name() == "headless":
		if payload == _last_saved_payload and FileAccess.file_exists(SAVE_PATH):
			return
		if _write_payload_to_disk(payload, _tmp_abs, _save_abs, _bak_abs):
			_last_saved_payload = payload
		return
	var reap_tid: int = -1
	_io_mutex.lock()
	if not _io_task_running and _pending_payload.is_empty() and payload == _last_saved_payload:
		_io_mutex.unlock()
		return
	_pending_payload = payload
	var need_spawn: bool = not _io_task_running
	if need_spawn:
		if _io_task_id >= 0:
			reap_tid = _io_task_id
			_io_task_id = -1
		_io_task_running = true
	_io_mutex.unlock()
	if reap_tid >= 0:
		WorkerThreadPool.wait_for_task_completion(reap_tid)
	if need_spawn:
		var new_tid: int = WorkerThreadPool.add_task(Callable(SharedHeroProfile, "_drain_io_worker"), false, "SharedHeroProfileSave")
		_io_mutex.lock()
		_io_task_id = new_tid
		_io_mutex.unlock()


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
