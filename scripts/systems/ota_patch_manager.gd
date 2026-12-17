extends Node
## IRON CRYPT / WATER IRON — Wireless OTA Hot-Patch (.pck) Manager!
## - Loads user://ota_patch.pck in _enter_tree() BEFORE Boot/Game scenes initialize!
## - Crash-Guard auto-rollback: if a patch ever fails to reach Boot Cover twice, it wipes itself safely!
## - Streams .pck patches over HTTPS with SHA-256 integrity verification & atomic swap!
## - 100% non-blocking: offline / timeout never delays entering the game!

signal status_changed(state: String, msg_th: String, progress: float)
signal patch_applied(new_version: int, label_th: String)

const BASE_BUILD_ID := "2026.12.16-ios-v2"
const BASE_BUILD_ID_ANDROID := "2026.12.16-android-v2"
const BASE_LABEL_TH := "v2.0"
const MANIFEST_URL := "https://raw.githubusercontent.com/hotmilkzar05-wq/water-iron-ota/main/version.json"
const PATCH_PCK_PATH := "user://ota_patch.pck"
const PATCH_PENDING_PATH := "user://ota_patch.pck.pending"
const PATCH_TMP_PATH := "user://ota_patch.pck.tmp"
const PATCH_BAK_PATH := "user://ota_patch.pck.bak"
const PATCH_META_PATH := "user://ota_patch_meta.json"
const PATCH_PENDING_META_PATH := "user://ota_patch_pending_meta.json"
const PATCH_META_TMP_PATH := "user://ota_patch_meta.json.tmp"

var installed_patch_version: int = 0
var installed_patch_label: String = BASE_LABEL_TH
var patch_mounted: bool = false
var current_state: String = "idle" # idle | checking | downloading | up_to_date | updated | offline | error
var current_msg_th: String = "แพทช์ %s" % BASE_LABEL_TH
var download_progress: float = 0.0

var _http_manifest: HTTPRequest = null
var _http_pck: HTTPRequest = null
var _pending_manifest: Dictionary = {}
var _busy: bool = false
var _last_emitted_pct: int = -1


static func get_base_build_id() -> String:
	return BASE_BUILD_ID_ANDROID if OS.has_feature("android") else BASE_BUILD_ID


func _enter_tree() -> void:
	_mount_existing_patch_if_valid()


var _boot_healthy_marked: bool = false


func _ready() -> void:
	# Disable per-frame _process() until an OTA download is actively in progress!
	set_process(false)
	# Crash-guard counter is NOT cleared here (Autoload _ready runs BEFORE main scenes load!).
	# Call mark_boot_healthy() from the main boot/world/arena scene once startup completes cleanly.


func mark_boot_healthy() -> void:
	## Called by BootCover / WorldExplore after scene startup completes cleanly without crashing!
	if _boot_healthy_marked:
		return
	_boot_healthy_marked = true
	if patch_mounted:
		var meta: Dictionary = _read_meta()
		if int(meta.get("boot_failures", 0)) > 0:
			meta["boot_failures"] = 0
			_write_meta(meta)


func get_display_version_text() -> String:
	if installed_patch_version > 0:
		return "%s (OTA #%d)" % [installed_patch_label, installed_patch_version]
	return "%s" % BASE_LABEL_TH


func _read_meta() -> Dictionary:
	if not FileAccess.file_exists(PATCH_META_PATH):
		return {}
	var f := FileAccess.open(PATCH_META_PATH, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	return (parsed as Dictionary) if parsed is Dictionary else {}


func _write_meta(meta: Dictionary, target_path: String = PATCH_META_PATH) -> void:
	var tmp_p: String = PATCH_META_TMP_PATH
	var f := FileAccess.open(tmp_p, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(meta))
	f.flush()
	f.close()
	var tmp_abs: String = ProjectSettings.globalize_path(tmp_p)
	var dst_abs: String = ProjectSettings.globalize_path(target_path)
	if FileAccess.file_exists(target_path):
		DirAccess.remove_absolute(dst_abs)
	if DirAccess.rename_absolute(tmp_abs, dst_abs) != OK:
		var f2 := FileAccess.open(target_path, FileAccess.WRITE)
		if f2 != null:
			f2.store_string(JSON.stringify(meta))
			f2.flush()
			f2.close()
		if FileAccess.file_exists(tmp_p):
			DirAccess.remove_absolute(tmp_abs)


func _wipe_patch_files() -> void:
	for p in [PATCH_PCK_PATH, PATCH_PENDING_PATH, PATCH_TMP_PATH, PATCH_BAK_PATH, PATCH_META_PATH, PATCH_PENDING_META_PATH, PATCH_META_TMP_PATH]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	installed_patch_version = 0
	installed_patch_label = BASE_LABEL_TH
	patch_mounted = false


func _promote_pending_patch_before_mount() -> void:
	## Safely swaps a staged .pending OTA patch into ota_patch.pck BEFORE Godot mounts any resource pack!
	if not FileAccess.file_exists(PATCH_PENDING_PATH):
		return
	var pend_abs: String = ProjectSettings.globalize_path(PATCH_PENDING_PATH)
	var dst_abs: String = ProjectSettings.globalize_path(PATCH_PCK_PATH)
	var bak_abs: String = ProjectSettings.globalize_path(PATCH_BAK_PATH)
	if FileAccess.file_exists(PATCH_PCK_PATH):
		if FileAccess.file_exists(PATCH_BAK_PATH):
			DirAccess.remove_absolute(bak_abs)
		DirAccess.rename_absolute(dst_abs, bak_abs)
	if DirAccess.rename_absolute(pend_abs, dst_abs) == OK:
		if FileAccess.file_exists(PATCH_PENDING_META_PATH):
			var pm_abs: String = ProjectSettings.globalize_path(PATCH_PENDING_META_PATH)
			var m_abs: String = ProjectSettings.globalize_path(PATCH_META_PATH)
			if FileAccess.file_exists(PATCH_META_PATH):
				DirAccess.remove_absolute(m_abs)
			DirAccess.rename_absolute(pm_abs, m_abs)
		if FileAccess.file_exists(PATCH_BAK_PATH):
			DirAccess.remove_absolute(bak_abs)
	else:
		if not FileAccess.file_exists(PATCH_PCK_PATH) and FileAccess.file_exists(PATCH_BAK_PATH):
			DirAccess.rename_absolute(bak_abs, dst_abs)


func _mount_existing_patch_if_valid() -> void:
	_promote_pending_patch_before_mount()
	var meta: Dictionary = _read_meta()
	if meta.is_empty():
		if FileAccess.file_exists(PATCH_PCK_PATH):
			_wipe_patch_files()
		return
	if str(meta.get("base_build", "")) != get_base_build_id():
		# Fresh .ipa/.apk build installed -> discard older base-build patch cleanly!
		_wipe_patch_files()
		return
	if not FileAccess.file_exists(PATCH_PCK_PATH):
		_wipe_patch_files()
		return
	var fails: int = int(meta.get("boot_failures", 0))
	if fails >= 2:
		# Crash-guard rollback!
		_wipe_patch_files()
		return
	meta["boot_failures"] = fails + 1
	_write_meta(meta)
	var ok: bool = ProjectSettings.load_resource_pack(PATCH_PCK_PATH, true)
	if ok:
		installed_patch_version = int(meta.get("patch_version", 0))
		installed_patch_label = str(meta.get("patch_label", BASE_LABEL_TH))
		patch_mounted = true
		current_msg_th = "แพทช์ %s (ล่าสุด)" % get_display_version_text()
	else:
		_wipe_patch_files()


func _set_state(st: String, msg: String, prog: float = 0.0) -> void:
	current_state = st
	current_msg_th = msg
	download_progress = prog
	status_changed.emit(st, msg, prog)


func check_for_update(manual: bool = false) -> void:
	if _busy:
		return
	# Skip live network calls during headless automated tests!
	if DisplayServer.get_name() == "headless" or OS.has_feature("web"):
		_set_state("up_to_date", "แพทช์ %s" % get_display_version_text(), 1.0)
		return
	_busy = true
	_set_state("checking", "กำลังเช็กแพทช์ใหม่..." if manual else "เช็กอัปเดต...", 0.05)
	if _http_manifest == null:
		_http_manifest = HTTPRequest.new()
		_http_manifest.timeout = 8.0
		_http_manifest.use_threads = true
		add_child(_http_manifest)
		_http_manifest.request_completed.connect(_on_manifest_completed)
	var sep: String = "&" if MANIFEST_URL.contains("?") else "?"
	var url_cb: String = "%s%st=%d" % [MANIFEST_URL, sep, int(Time.get_unix_time_from_system())]
	var hdrs := PackedStringArray(["Cache-Control: no-cache", "User-Agent: WaterIron-OTA/2.0"])
	var err: Error = _http_manifest.request(url_cb, hdrs, HTTPClient.METHOD_GET)
	if err != OK:
		_busy = false
		_set_state("offline", "ออฟไลน์ · %s" % get_display_version_text(), 0.0)


func _on_manifest_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
		_busy = false
		_set_state("offline", "ออฟไลน์ · %s" % get_display_version_text(), 0.0)
		return
	var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
	if not (parsed is Dictionary):
		_busy = false
		_set_state("up_to_date", "แพทช์ %s (ล่าสุด)" % get_display_version_text(), 1.0)
		return
	var man: Dictionary = parsed as Dictionary
	var my_base: String = get_base_build_id()
	# Support both flat manifest (v2.0 backwards-compatible) AND optional per-platform "builds" map!
	if man.has("builds") and man["builds"] is Dictionary:
		var builds_map: Dictionary = man["builds"] as Dictionary
		if builds_map.has(my_base) and builds_map[my_base] is Dictionary:
			man = builds_map[my_base] as Dictionary
	var rem_base: String = str(man.get("base_build", my_base))
	var rem_ver: int = int(man.get("patch_version", 0))
	var rem_url: String = str(man.get("pck_url", "")).strip_edges()
	var rem_lbl: String = str(man.get("patch_label", "v2.%d" % rem_ver))
	if rem_base != my_base or rem_ver <= installed_patch_version or not rem_url.begins_with("https://"):
		_busy = false
		_set_state("up_to_date", "แพทช์ %s (ล่าสุด)" % get_display_version_text(), 1.0)
		return
	_pending_manifest = man
	_last_emitted_pct = -1
	_start_pck_download(rem_url, rem_lbl)


func _start_pck_download(pck_url: String, rem_lbl: String) -> void:
	if _http_pck == null:
		_http_pck = HTTPRequest.new()
		_http_pck.timeout = 45.0
		_http_pck.use_threads = true
		add_child(_http_pck)
		_http_pck.request_completed.connect(_on_pck_completed)
	if FileAccess.file_exists(PATCH_TMP_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PATCH_TMP_PATH))
	_http_pck.download_file = PATCH_TMP_PATH
	set_process(true)
	_set_state("downloading", "กำลังโหลดแพทช์ %s..." % rem_lbl, 0.10)
	var hdrs := PackedStringArray(["Cache-Control: no-cache", "User-Agent: WaterIron-OTA/2.0"])
	var err: Error = _http_pck.request(pck_url, hdrs, HTTPClient.METHOD_GET)
	if err != OK:
		_busy = false
		set_process(false)
		_set_state("error", "โหลดแพทช์ไม่สำเร็จ · ใช้ %s" % get_display_version_text(), 0.0)


func _process(_dt: float) -> void:
	if _busy and current_state == "downloading" and _http_pck != null:
		var got_b: int = _http_pck.get_downloaded_bytes()
		var tot_b: int = maxi(_http_pck.get_body_size(), int(_pending_manifest.get("size_bytes", 0)))
		if tot_b > 0:
			var pct: float = clampf(float(got_b) / float(tot_b), 0.05, 0.99)
			var pct_i: int = int(round(pct * 100.0))
			if pct_i != _last_emitted_pct:
				_last_emitted_pct = pct_i
				var rem_lbl: String = str(_pending_manifest.get("patch_label", "ใหม่"))
				_set_state("downloading", "โหลดแพทช์ %s (%d%%)" % [rem_lbl, pct_i], pct)


static func _stream_copy_file(src_path: String, dst_path: String) -> bool:
	## 256 KB streaming file copy (ZERO OOM risk on 2GB RAM phones!)
	var fr := FileAccess.open(src_path, FileAccess.READ)
	if fr == null:
		return false
	var fw := FileAccess.open(dst_path, FileAccess.WRITE)
	if fw == null:
		fr.close()
		return false
	while not fr.eof_reached():
		var chunk: PackedByteArray = fr.get_buffer(262144)
		if chunk.is_empty():
			break
		fw.store_buffer(chunk)
	fw.flush()
	var w_ok: bool = (fw.get_error() == OK)
	fw.close()
	fr.close()
	return w_ok


func _on_pck_completed(result: int, response_code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	_busy = false
	set_process(false)
	if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
		if FileAccess.file_exists(PATCH_TMP_PATH):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(PATCH_TMP_PATH))
		_set_state("error", "โหลดแพทช์ไม่สำเร็จ · ใช้ %s" % get_display_version_text(), 0.0)
		return
	if not FileAccess.file_exists(PATCH_TMP_PATH):
		_set_state("error", "ไม่พบไฟล์แพทช์ · ใช้ %s" % get_display_version_text(), 0.0)
		return
	var f_chk := FileAccess.open(PATCH_TMP_PATH, FileAccess.READ)
	var f_len: int = f_chk.get_length() if f_chk != null else 0
	if f_chk != null:
		f_chk.close()
	if f_len < 64:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PATCH_TMP_PATH))
		_set_state("error", "ไฟล์แพทช์ไม่สมบูรณ์ · ใช้ %s" % get_display_version_text(), 0.0)
		return
	var exp_sha: String = str(_pending_manifest.get("sha256", "")).strip_edges().to_lower()
	if not exp_sha.is_empty():
		var got_sha: String = FileAccess.get_sha256(PATCH_TMP_PATH).to_lower()
		if got_sha != exp_sha:
			DirAccess.remove_absolute(ProjectSettings.globalize_path(PATCH_TMP_PATH))
			_set_state("error", "ตรวจ SHA-256 ไม่ผ่าน · ใช้ %s" % get_display_version_text(), 0.0)
			return

	var new_ver: int = int(_pending_manifest.get("patch_version", installed_patch_version + 1))
	var new_lbl: String = str(_pending_manifest.get("patch_label", "v2.%d" % new_ver))
	var tmp_abs: String = ProjectSettings.globalize_path(PATCH_TMP_PATH)
	var meta_new := {
		"base_build": get_base_build_id(),
		"patch_version": new_ver,
		"patch_label": new_lbl,
		"sha256": exp_sha,
		"boot_failures": 0,
		"updated_at": int(Time.get_unix_time_from_system()),
	}
	# If an OTA patch is ALREADY mounted OR player already left BootCover, NEVER overwrite the mounted .pck in-place!
	var tree_cur: Node = get_tree().current_scene if get_tree() != null else null
	var on_boot_cover: bool = (tree_cur != null and tree_cur.scene_file_path.contains("boot_cover"))
	if patch_mounted or not on_boot_cover:
		var pend_abs: String = ProjectSettings.globalize_path(PATCH_PENDING_PATH)
		if FileAccess.file_exists(PATCH_PENDING_PATH):
			DirAccess.remove_absolute(pend_abs)
		var st_err: Error = DirAccess.rename_absolute(tmp_abs, pend_abs)
		if st_err != OK:
			var cp_ok: bool = _stream_copy_file(PATCH_TMP_PATH, PATCH_PENDING_PATH)
			if FileAccess.file_exists(PATCH_TMP_PATH):
				DirAccess.remove_absolute(tmp_abs)
			if not cp_ok:
				_set_state("error", "พื้นที่ไม่พอ · ใช้ %s เดิม" % get_display_version_text(), 0.0)
				return
		_write_meta(meta_new, PATCH_PENDING_META_PATH)
		installed_patch_version = new_ver
		installed_patch_label = new_lbl
		var note_p: String = str(_pending_manifest.get("notes_th", ""))
		var done_p: String = "โหลด %s แล้ว! ปิด-เปิดแอปเพื่อเริ่มใช้" % new_lbl if note_p.is_empty() else "โหลด %s (%s) · ปิด-เปิดแอปเพื่อใช้" % [new_lbl, note_p]
		_set_state("updated", done_p, 1.0)
		patch_applied.emit(new_ver, new_lbl)
		return

	var dst_abs: String = ProjectSettings.globalize_path(PATCH_PCK_PATH)
	var bak_abs: String = ProjectSettings.globalize_path(PATCH_BAK_PATH)
	var had_prev: bool = FileAccess.file_exists(PATCH_PCK_PATH)
	if had_prev:
		if FileAccess.file_exists(PATCH_BAK_PATH):
			DirAccess.remove_absolute(bak_abs)
		DirAccess.rename_absolute(dst_abs, bak_abs)
	var ren_err: Error = DirAccess.rename_absolute(tmp_abs, dst_abs)
	if ren_err != OK:
		var copied_ok: bool = _stream_copy_file(PATCH_TMP_PATH, PATCH_PCK_PATH)
		if FileAccess.file_exists(PATCH_TMP_PATH):
			DirAccess.remove_absolute(tmp_abs)
		if not copied_ok:
			if had_prev and FileAccess.file_exists(PATCH_BAK_PATH):
				if FileAccess.file_exists(PATCH_PCK_PATH):
					DirAccess.remove_absolute(dst_abs)
				DirAccess.rename_absolute(bak_abs, dst_abs)
			_set_state("error", "พื้นที่ไม่พอ · ใช้ %s เดิม" % get_display_version_text(), 0.0)
			return

	var mounted_now: bool = ProjectSettings.load_resource_pack(PATCH_PCK_PATH, true)
	if mounted_now:
		if FileAccess.file_exists(PATCH_BAK_PATH):
			DirAccess.remove_absolute(bak_abs)
		_write_meta(meta_new)
		installed_patch_version = new_ver
		installed_patch_label = new_lbl
		patch_mounted = true
		var note_th: String = str(_pending_manifest.get("notes_th", ""))
		var msg_ok: String = "★ อัปแพทช์ %s สำเร็จ! พร้อมเล่นทันที" % get_display_version_text()
		if not note_th.is_empty():
			msg_ok += " (%s)" % note_th
		_set_state("updated", msg_ok, 1.0)
		patch_applied.emit(new_ver, new_lbl)
	else:
		DirAccess.remove_absolute(dst_abs)
		if had_prev and FileAccess.file_exists(PATCH_BAK_PATH):
			DirAccess.rename_absolute(bak_abs, dst_abs)
		else:
			_wipe_patch_files()
		_set_state("error", "ติดตั้งแพทช์ไม่สำเร็จ · คืนค่าเดิมแล้ว", 0.0)
