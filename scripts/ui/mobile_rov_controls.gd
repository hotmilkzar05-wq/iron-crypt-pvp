class_name MobileRovControls
extends Control
## IRON CRYPT — Auto-Fit Responsive RoV Touch Controls (All Phone Sizes & Aspects) + GM Touch Camera!
## - Dynamically scales joystick, curved thumb arc buttons & safe-area margins for EVERY phone (iPhone SE -> 12 Pro Max -> Android 21:9 -> iPad!)
## - Camera orbit/pinch gestures ONLY activate when `allow_camera_gestures = true` (GM Mode ON) so normal gameplay camera stays 100% locked & rock-steady!

signal attack_held_changed(held: bool)
signal skill_press_started(slot_idx: int)
signal skill_drag_aim(slot_idx: int, drag_dir: Vector2)
signal skill_released(slot_idx: int, drag_dir: Vector2, cancelled: bool)
signal mech_pressed()
signal camera_orbit_drag(delta_px: Vector2)
signal camera_pinch_zoom(scale_ratio: float)
signal world_tapped(screen_pos: Vector2)

const SkillIcons := preload("res://scripts/ui/skill_icon_atlas.gd")

const BASE_JOY_RADIUS: float = 76.0
const JOY_DEADZONE: float = 0.08
const BASE_AIM_DRAG_RADIUS: float = 88.0
const BASE_CANCEL_RADIUS: float = 44.0

var active_mobile_mode: bool = false
var spectator_mode: bool = false # Hides right-side attack/skill buttons while keeping Left Joystick + Pinch Zoom!
var allow_camera_gestures: bool = false # Strictly unlocked ONLY in GM Mode!
var lite_draw_mode: bool = false # Batched non-AA arcs on LOW_MOBILE (saves ~45+ 2D GL draw calls!)
var user_btn_scale: float = 1.00 # User-configurable RoV button size (0.70..1.30)
var user_joy_scale: float = 1.00 # User-configurable left joystick size (0.75..1.25)
var user_font_scale: float = 1.00 # User-configurable Thai text scale (1.00 or 1.20)
var joy_vector: Vector2 = Vector2.ZERO
var attack_held: bool = false

var _joy_touch_id: int = -1
var _joy_origin: Vector2 = Vector2(168.0, 560.0)
var _joy_knob: Vector2 = Vector2(168.0, 560.0)
var _joy_default_origin: Vector2 = Vector2(168.0, 560.0)
var _joy_tap_start: Vector2 = Vector2.ZERO
var _joy_tap_moved: bool = false

var _atk_touch_id: int = -1
var _skill_touch_id: int = -1
var _skill_touch_slot: int = -1
var _skill_touch_origin: Vector2 = Vector2.ZERO
var _skill_touch_cur: Vector2 = Vector2.ZERO
var _skill_drag_vec: Vector2 = Vector2.ZERO
var _skill_in_cancel: bool = false
var _cam_touches: Dictionary = {} # touch_id -> Vector2 last pos
var _cam_tap_start: Dictionary = {} # touch_id -> Vector2 start pos for Tap-to-Talk / Tap-to-Lock
var _cam_tap_moved: Dictionary = {} # touch_id -> bool (dragged or pinched)
var _cam_prev_pinch_dist: float = 0.0

var _buttons: Array[Dictionary] = []
var extra_ui_rects: Array[Rect2] = [] # Caller-provided HUD button rects exempt from touch joystick/camera capture!
var external_safe_insets: Dictionary = {} # Native iOS/Android DisplayServer safe-area insets passed by parent HUD
var _time_acc: float = 0.0
var _redraw_acc: float = 0.0
var _dirty_redraw: bool = true
var _last_sync_sig: String = ""


static func detect_mobile_device() -> bool:
	if OS.has_feature("web_android") or OS.has_feature("web_ios") or OS.has_feature("android") or OS.has_feature("ios"):
		return true
	if OS.has_feature("web"):
		# Unified PC vs Mobile/iPad detection (matches window.__icIsMob in index.html -> catches iPadOS 13-18 Pro 12.9"/13" & Android tablets while ignoring Windows desktops!)
		var is_mob_js: Variant = JavaScriptBridge.eval("(typeof window.__icIsMob==='boolean') ? window.__icIsMob : ((/Mobi|Android|iPhone|iPad|iPod/i.test(navigator.userAgent)) || ((navigator.maxTouchPoints||0)>1 && /Macintosh/i.test(navigator.userAgent)) || !!(window.matchMedia && window.matchMedia('(pointer: coarse)').matches && (navigator.maxTouchPoints||0)>1 && Math.min(screen.width||999, screen.height||999)<1100))", true)
		return bool(is_mob_js)
	return false


static func is_ios_web() -> bool:
	if not OS.has_feature("web"):
		return false
	return bool(JavaScriptBridge.eval("/iPhone|iPad|iPod/i.test(navigator.userAgent) || ((navigator.maxTouchPoints||0)>1 && /Macintosh/i.test(navigator.userAgent))", true))


static var _cached_sa_ms: int = -9999
static var _cached_sa_vp: Vector2 = Vector2.ZERO
static var _cached_sa_mob: bool = false
static var _cached_sa_raw: Rect2i = Rect2i()
static var _cached_sa_dict: Dictionary = {}


static func get_web_safe_insets(vp: Vector2, is_mob_mode: bool) -> Dictionary:
	## Reads Native iOS/Android DisplayServer.get_display_safe_area() + Dynamic Island / Notch / Home-Bar floors (up to 136px, instant 180-deg flip refresh!)
	var now_ms: int = Time.get_ticks_msec()
	var is_nat_mob: bool = (OS.has_feature("ios") or OS.has_feature("android")) and is_mob_mode
	var sa_live: Rect2i = DisplayServer.get_display_safe_area() if is_nat_mob else Rect2i()
	if not _cached_sa_dict.is_empty() and _cached_sa_mob == is_mob_mode and _cached_sa_vp.is_equal_approx(vp) and (not is_nat_mob or sa_live == _cached_sa_raw) and (now_ms - _cached_sa_ms) < 400:
		return _cached_sa_dict
	var aspect: float = vp.x / maxf(1.0, vp.y)
	var def_x: float = (vp.x * 0.032) if (is_mob_mode and aspect > 1.85) else 10.0
	var def_b: float = maxf(10.0, vp.y * 0.024) if is_mob_mode else 8.0
	var sl: float = def_x
	var sr: float = def_x
	var st: float = 0.0
	var sb: float = def_b
	var has_native_sa: bool = false
	if (OS.has_feature("ios") or OS.has_feature("android")) and is_mob_mode:
		var sa: Rect2i = DisplayServer.get_display_safe_area()
		var win_sz: Vector2i = DisplayServer.window_get_size()
		if win_sz.x > 0 and win_sz.y > 0 and sa.size.x > 0 and sa.size.y > 0:
			var sx_n: float = vp.x / float(win_sz.x)
			var sy_n: float = vp.y / float(win_sz.y)
			var nl: float = float(sa.position.x) * sx_n
			var nt: float = float(sa.position.y) * sy_n
			var nr: float = float(win_sz.x - sa.end.x) * sx_n
			var nb: float = float(win_sz.y - sa.end.y) * sy_n
			if nl > 1.0 or nr > 1.0 or nt > 1.0 or nb > 1.0:
				has_native_sa = true
				sl = (nl + 6.0) if nl > 1.0 else 10.0
				st = nt
				sr = (nr + 6.0) if nr > 1.0 else 10.0
				sb = maxf(def_b, nb + 4.0) if nb > 1.0 else def_b
		if not has_native_sa and aspect > 1.92:
			var floor_n: float = 48.0 if OS.has_feature("ios") else 28.0
			sl = maxf(sl, floor_n)
			sr = maxf(sr, floor_n)
	elif OS.has_feature("web") and is_mob_mode:
		var raw_s: Variant = JavaScriptBridge.eval("window.__icSafeInsets ? window.__icSafeInsets() : '0|0|0|960|540'", true)
		var pts: PackedStringArray = str(raw_s).split("|")
		if pts.size() >= 5:
			var iw: float = maxf(1.0, float(pts[3]))
			var ih: float = maxf(1.0, float(pts[4]))
			var sx_u: float = vp.x / iw
			var sy_u: float = vp.y / ih
			var css_l: float = clampf(float(pts[0]) * sx_u, 0.0, 108.0)
			var css_r: float = clampf(float(pts[1]) * sx_u, 0.0, 108.0)
			var css_b: float = clampf(float(pts[2]) * sy_u, 0.0, 48.0)
			sl = maxf(sl, css_l + 6.0 if css_l > 1.0 else sl)
			sr = maxf(sr, css_r + 6.0 if css_r > 1.0 else sr)
			sb = maxf(sb, css_b + 6.0 if css_b > 1.0 else sb)
		if aspect > 1.92:
			var floor_x: float = 38.0 if is_ios_web() else 22.0
			sl = maxf(sl, floor_x)
			sr = maxf(sr, floor_x)
	var out_sa: Dictionary = {"left": clampf(sl, 8.0, 136.0), "right": clampf(sr, 8.0, 136.0), "top": clampf(st, 0.0, 56.0), "bottom": clampf(sb, 8.0, 56.0)}
	_cached_sa_ms = now_ms
	_cached_sa_vp = vp
	_cached_sa_mob = is_mob_mode
	_cached_sa_raw = sa_live
	_cached_sa_dict = out_sa
	return _cached_sa_dict


static func toggle_fullscreen() -> String:
	if OS.has_feature("web"):
		var supported: bool = bool(JavaScriptBridge.eval("!!(document.documentElement.requestFullscreen || document.documentElement.webkitRequestFullscreen)", true))
		var is_standalone: bool = bool(JavaScriptBridge.eval("!!(window.navigator.standalone || (window.matchMedia && window.matchMedia('(display-mode: standalone)').matches))", true))
		if is_ios_web() and not supported and not is_standalone:
			JavaScriptBridge.eval("window.scrollTo(0, 1);", true)
			return "ios_pwa_hint"
		JavaScriptBridge.eval("""
			(function() {
				var doc = document;
				var el = doc.documentElement;
				var isFs = !!(doc.fullscreenElement || doc.webkitFullscreenElement);
				if (!isFs) {
					var req = el.requestFullscreen || el.webkitRequestFullscreen || el.msRequestFullscreen;
					if (req) {
						try {
							var p = req.call(el);
							if (p && p.then) {
								p.then(function() {
									if (screen.orientation && screen.orientation.lock) {
										screen.orientation.lock('landscape').catch(function(){});
									}
								}).catch(function(){});
							}
						} catch(e) {}
					}
				} else {
					var ex = doc.exitFullscreen || doc.webkitExitFullscreen || doc.msExitFullscreen;
					if (ex) { try { ex.call(doc); } catch(e) {} }
				}
			})();
		""", true)
		return "toggled"
	var cur_mode: DisplayServer.WindowMode = DisplayServer.window_get_mode()
	if cur_mode == DisplayServer.WINDOW_MODE_FULLSCREEN or cur_mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	return "toggled"


static func is_fullscreen_now() -> bool:
	if OS.has_feature("web"):
		return bool(JavaScriptBridge.eval("!!(document.fullscreenElement || document.webkitFullscreenElement || window.navigator.standalone)", true))
	var m: DisplayServer.WindowMode = DisplayServer.window_get_mode()
	return m == DisplayServer.WINDOW_MODE_FULLSCREEN or m == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_init_buttons()
	set_mobile_mode(detect_mobile_device())


func _init_buttons() -> void:
	## All-Ages Zero-Overlap 7-Button RoV Layout (HIG-compliant >=7.2mm targets on iPhone 8, pure Thai labels!):
	## - Inner thumb arc around Attack: [สกิล 1] [สกิล 2] [พุ่ง]
	## - Outer utility arc with >=28px clear separation: [เกราะ] [แปลงหุ่น] [ยาฮีล] (ZERO hitbox overlap!)
	_buttons = [
		{"id": "atk",   "slot": -1, "off": Vector2(-84,  -84),  "rad": 56.0, "lbl": "โจมตี",   "col": Color(1.00, 0.80, 0.28)},
		{"id": "q",     "slot": 0,  "off": Vector2(-202, -68),  "rad": 41.0, "lbl": "สกิล 1",  "col": Color(0.96, 0.42, 0.34)},
		{"id": "e",     "slot": 1,  "off": Vector2(-180, -178), "rad": 41.0, "lbl": "สกิล 2",  "col": Color(0.84, 0.48, 1.00)},
		{"id": "dash",  "slot": 5,  "off": Vector2(-72,  -212), "rad": 41.0, "lbl": "พุ่ง",    "col": Color(0.32, 0.92, 1.00)},
		{"id": "chest", "slot": 4,  "off": Vector2(-242, -280), "rad": 37.0, "lbl": "เกราะ",   "col": Color(0.36, 0.82, 1.00)},
		{"id": "mech",  "slot": 99, "off": Vector2(-302, -178), "rad": 39.0, "lbl": "แปลงหุ่น", "col": Color(1.00, 0.72, 0.22)},
		{"id": "pot",   "slot": 6,  "off": Vector2(-304, -64),  "rad": 37.0, "lbl": "ยาฮีล",   "col": Color(0.30, 0.96, 0.54)},
	]
	for b in _buttons:
		b["icon_tex"] = null
		b["cd_v"] = 0.0
		b["cd_max"] = 1.0
		b["hold_v"] = 0.0
		b["glow_ready"] = false
		b["prev_cd"] = 0.0
		b["prev_glow"] = false
		b["ready_flash_t"] = 0.0
		b["mech_ratio"] = 0.0


func set_user_scales(btn_s: float, joy_s: float) -> void:
	user_btn_scale = clampf(btn_s, 0.70, 1.30)
	user_joy_scale = clampf(joy_s, 0.75, 1.25)
	_dirty_redraw = true
	queue_redraw()


func set_font_scale(fs_mult: float) -> void:
	user_font_scale = clampf(fs_mult, 1.0, 1.35)
	_dirty_redraw = true
	queue_redraw()


func set_safe_insets(ins: Dictionary) -> void:
	external_safe_insets = ins.duplicate()
	_dirty_redraw = true
	queue_redraw()


func _safe_insets_resolved() -> Dictionary:
	# Short-circuit BEFORE calling get_web_safe_insets() so static _cached_sa_dict is NEVER mutated in-place!
	if not external_safe_insets.is_empty():
		return {
			"left": clampf(float(external_safe_insets.get("left", 8.0)), 8.0, 136.0),
			"right": clampf(float(external_safe_insets.get("right", 8.0)), 8.0, 136.0),
			"top": clampf(float(external_safe_insets.get("top", 0.0)), 0.0, 56.0),
			"bottom": clampf(float(external_safe_insets.get("bottom", 8.0)), 8.0, 56.0),
		}
	var vp: Vector2 = get_viewport_rect().size
	return get_web_safe_insets(vp, active_mobile_mode)


func _ui_scale() -> float:
	var vp: Vector2 = get_viewport_rect().size
	var short_side: float = minf(vp.x, vp.y)
	var aspect: float = vp.x / maxf(1.0, vp.y)
	var by_h: float = short_side / 680.0
	var by_w: float = vp.x / 1140.0
	var max_sc: float = 1.00 if aspect <= 1.55 else 1.12
	return clampf(minf(by_h, by_w * 1.05), 0.68, max_sc)


func _safe_pad() -> Vector2:
	var ins: Dictionary = _safe_insets_resolved()
	return Vector2(maxf(float(ins["left"]), float(ins["right"])), float(ins["bottom"]))


func _joy_rad() -> float:
	return BASE_JOY_RADIUS * _ui_scale() * user_joy_scale


func _aim_rad() -> float:
	return BASE_AIM_DRAG_RADIUS * _ui_scale()


func _cancel_rad() -> float:
	return BASE_CANCEL_RADIUS * _ui_scale()


func _btn_rad(b: Dictionary) -> float:
	return float(b["rad"]) * _ui_scale() * user_btn_scale


func _btn_center(b: Dictionary) -> Vector2:
	var vp: Vector2 = get_viewport_rect().size
	var s: float = _ui_scale()
	var ins: Dictionary = _safe_insets_resolved()
	var sr: float = float(ins["right"])
	var sb: float = float(ins["bottom"])
	var r: float = _btn_rad(b)
	var off: Vector2 = (b["off"] as Vector2) * s * lerpf(1.0, user_btn_scale, 0.90)
	var cx: float = vp.x - sr + off.x
	var cy: float = vp.y - sb + off.y
	# Reserve label-pill clearance below button radius (scaled by font_scale!) so "ยาฮีล" never clips into the iOS Home Indicator!
	var max_cy: float = maxf(r + 64.0, vp.y - sb - r - 24.0 * s * maxf(1.0, user_font_scale))
	return Vector2(maxf(r + 12.0, cx), clampf(cy, r + 64.0, max_cy))


func _cancel_center() -> Vector2:
	var vp: Vector2 = get_viewport_rect().size
	var s: float = _ui_scale()
	var ins: Dictionary = _safe_insets_resolved()
	var sr: float = float(ins["right"])
	var st: float = float(ins["top"])
	var sb: float = float(ins["bottom"])
	var cr: float = _cancel_rad()
	# RoV / Wild Rift Upper-Right Cancel Pill directly above Dash — 100% clear of Skill 2's NW drag-aim lane & Mobile Minimap!
	var dash_c := Vector2(vp.x - sr - 74.0 * s, vp.y - sb - 220.0 * s)
	var dash_r: float = 42.0 * s * user_btn_scale
	for b in _buttons:
		if str(b.get("id", "")) == "dash":
			dash_c = _btn_center(b)
			dash_r = _btn_rad(b)
			break
	var cx: float = clampf(dash_c.x - 4.0 * s, vp.x * 0.62, vp.x - sr - cr - 10.0 * s)
	var min_cy: float = st + cr + 132.0
	var cy: float = clampf(dash_c.y - dash_r - cr - 22.0 * s, min_cy, maxf(min_cy, vp.y * 0.56))
	return Vector2(cx, cy)


func sync_action_labels(lbl_map: Dictionary) -> void:
	for b in _buttons:
		var bid: String = str(b["id"])
		if lbl_map.has(bid):
			var nl: String = str(lbl_map[bid])
			if str(b.get("lbl", "")) != nl:
				b["lbl"] = nl
				_dirty_redraw = true


func set_mobile_mode(enabled: bool) -> void:
	active_mobile_mode = enabled
	visible = enabled
	if not enabled:
		_reset_all_touches()
	queue_redraw()


func clear_skill_touch() -> void:
	## Clears ONLY active skill-aim touch (e.g. on stun/charge-break/auto-release) without interrupting movement joystick!
	if _skill_touch_id >= 0 or _skill_touch_slot >= 0:
		_skill_touch_id = -1
		_skill_touch_slot = -1
		_skill_drag_vec = Vector2.ZERO
		_skill_in_cancel = false
		_dirty_redraw = true
		queue_redraw()


func _reset_all_touches() -> void:
	_joy_touch_id = -1
	joy_vector = Vector2.ZERO
	_atk_touch_id = -1
	if attack_held:
		attack_held = false
		attack_held_changed.emit(false)
	_skill_touch_id = -1
	_skill_touch_slot = -1
	_skill_drag_vec = Vector2.ZERO
	_skill_in_cancel = false
	_cam_touches.clear()
	_cam_tap_start.clear()
	_cam_tap_moved.clear()
	_cam_prev_pinch_dist = 0.0


func set_spectator_mode(en: bool) -> void:
	if spectator_mode == en:
		return
	spectator_mode = en
	if en:
		_atk_touch_id = -1
		if attack_held:
			attack_held = false
			attack_held_changed.emit(false)
		if _skill_touch_id >= 0:
			var sl_c: int = _skill_touch_slot
			_skill_touch_id = -1
			_skill_touch_slot = -1
			_skill_drag_vec = Vector2.ZERO
			_skill_in_cancel = false
			skill_released.emit(sl_c, Vector2.ZERO, true)
	_dirty_redraw = true
	queue_redraw()


func sync_from_hotbar(icon_ids: Array, sim) -> void:
	if not active_mobile_mode or spectator_mode or sim == null:
		return
	var cds: Array = sim.hero.get("skill_cds", [])
	var holds: Array = sim.hero.get("skill_cd_hold", [])
	var mcds: Array = sim.hero.get("skill_max_cds", [4.4, 10.4, 1.0, 1.0, 18.5, 6.5, 14.0])
	var mg: float = float(sim.hero.get("mech_gauge", 0.0))
	var ma: float = float(sim.hero.get("mech_active_t", 0.0))
	var oh_t: float = float(sim.hero.get("mech_overheat_t", 0.0))
	var m_max: float = maxf(1.0, float(sim.hero.get("mech_max_t", 12.0)))
	var in_m: bool = ma > 0.0
	var is_5slot: bool = (icon_ids.size() == 5)
	var idx_to_icon: Dictionary = {
		"atk":   str(icon_ids[0]) if icon_ids.size() > 0 else "na_cutlass",
		"q":     str(icon_ids[1]) if icon_ids.size() > 1 else "cutlass_q",
		"e":     str(icon_ids[2]) if icon_ids.size() > 2 else "cutlass_e",
		"chest": str(icon_ids[3]) if (not is_5slot and icon_ids.size() > 3) else "chest_lifesteal",
		"dash":  str(icon_ids[3 if is_5slot else 4]) if icon_ids.size() > (3 if is_5slot else 4) else "boot_dash",
		"pot":   str(icon_ids[4 if is_5slot else 5]) if icon_ids.size() > (4 if is_5slot else 5) else "potion_heal",
		"mech":  "buff_overdrive",
	}
	var can_ov_m: bool = sim.can_trigger_mech_overload(sim.hero) if sim.has_method("can_trigger_mech_overload") else false
	var sig: String = "%d|%d|%d|%d|%d|" % [int(round(mg)), 1 if in_m else 0, int(ceil(ma * 2.0)), 1 if can_ov_m else 0, int(ceil(oh_t))]
	for b in _buttons:
		var bid: String = str(b["id"])
		var ic_k: String = str(idx_to_icon.get(bid, "na_cutlass"))
		if str(b.get("_ic_k", "")) != ic_k:
			b["_ic_k"] = ic_k
			b["icon_tex"] = SkillIcons.get_skill_icon(ic_k)
			_dirty_redraw = true
		var sl: int = int(b["slot"])
		if sl == -1:
			b["cd_v"] = float(sim.hero.get("atk_cd", 0.0))
			b["cd_max"] = maxf(0.1, float(sim.hero.get("atk_cd_last", 0.85)))
			b["hold_v"] = 0.0
		elif sl == 99:
			var now_glow: bool = (mg >= 100.0) and (oh_t <= 0.05) and not in_m
			if not bool(b.get("prev_glow", false)) and now_glow:
				b["ready_flash_t"] = 0.55
				_dirty_redraw = true
			b["prev_glow"] = now_glow
			b["cd_v"] = 0.0 if (now_glow or in_m) else (100.0 - mg)
			b["cd_max"] = 100.0
			b["hold_v"] = 1.0 if in_m else 0.0
			b["glow_ready"] = now_glow
			b["can_overload"] = can_ov_m
			b["mech_ratio"] = clampf(mg / 100.0, 0.0, 1.0)
			b["mech_active_t"] = ma
			b["mech_overheat_t"] = oh_t
			b["mech_max_t"] = m_max
			b["lbl"] = ("ระเบิด!" if can_ov_m else "ร่างหุ่น") if in_m else (("พักแกน" if oh_t > 0.05 else ("พร้อม!" if now_glow else "แปลงหุ่น")))
		elif sl >= 0 and sl < cds.size():
			var new_cd_s: float = float(cds[sl])
			if float(b.get("prev_cd", 0.0)) > 0.05 and new_cd_s <= 0.05:
				b["ready_flash_t"] = 0.45
				_dirty_redraw = true
			b["prev_cd"] = new_cd_s
			b["cd_v"] = new_cd_s
			b["cd_max"] = maxf(0.1, float(mcds[sl])) if sl < mcds.size() else 1.0
			b["hold_v"] = float(holds[sl]) if sl < holds.size() else 0.0
		sig += "%d:%d|" % [int(round(float(b["cd_v"]) * 10.0)), 1 if float(b["hold_v"]) > 0.02 else 0]
	if sig != _last_sync_sig:
		_last_sync_sig = sig
		_dirty_redraw = true


func _process(dt: float) -> void:
	if not active_mobile_mode:
		return
	_time_acc += dt
	var vp: Vector2 = get_viewport_rect().size
	var s: float = _ui_scale()
	var ins_j: Dictionary = _safe_insets_resolved()
	var sl_j: float = float(ins_j["left"])
	var sb_j: float = float(ins_j["bottom"])
	var new_joy_def := Vector2(sl_j + 132.0 * s, vp.y - sb_j - 126.0 * s)
	if not new_joy_def.is_equal_approx(_joy_default_origin):
		_joy_default_origin = new_joy_def
		_dirty_redraw = true
	if _joy_touch_id < 0:
		_joy_origin = _joy_default_origin
		_joy_knob = _joy_default_origin
	var has_anim_fx: bool = false
	for b_fx in _buttons:
		var rf_cur: float = float(b_fx.get("ready_flash_t", 0.0))
		if rf_cur > 0.0:
			var rf_next: float = maxf(0.0, rf_cur - dt)
			b_fx["ready_flash_t"] = rf_next
			if rf_next <= 0.0:
				_dirty_redraw = true # Guarantee final flash-off frame redraws cleanly!
			else:
				has_anim_fx = true
		elif bool(b_fx.get("glow_ready", false)):
			has_anim_fx = true
	# Smart Dirty-Redraw: 0 idle redraws when untouched & no animations active; 15 Hz pulse on Mech Ready!
	_redraw_acc += dt
	var active_touch: bool = (_joy_touch_id >= 0) or (_atk_touch_id >= 0) or (_skill_touch_id >= 0)
	if _dirty_redraw or active_touch or (has_anim_fx and _redraw_acc >= 0.066):
		_redraw_acc = 0.0
		_dirty_redraw = false
		queue_redraw()


func is_point_in_controls(pos: Vector2) -> bool:
	if not active_mobile_mode:
		return false
	# Leave top-right Menu button area free (y <= 68), consume everything below cleanly!
	if pos.y > 68.0:
		return true
	return false


func handle_touch_input(event: InputEvent) -> bool:
	if not active_mobile_mode:
		return false
	var vp: Vector2 = get_viewport_rect().size
	var s: float = _ui_scale()
	var ins_t: Dictionary = _safe_insets_resolved()
	var sp := Vector2(float(ins_t["left"]), float(ins_t["bottom"]))
	var st_t: float = float(ins_t["top"])
	var jrad: float = _joy_rad()
	var arad: float = _aim_rad()

	if event is InputEventScreenTouch:
		var te := event as InputEventScreenTouch
		var tid: int = te.index
		var pos: Vector2 = te.position
		if te.pressed:
			# Reserve top-right HUD buttons & caller-registered UI rects so tapping HUD buttons NEVER leaks into joystick/camera!
			if pos.y <= st_t + 68.0 and pos.x >= vp.x - 360.0:
				return false
			for ur in extra_ui_rects:
				if ur.has_point(pos):
					return false
			# 1. Right-Side Auto-Scaled RoV Curved Thumb Buttons (disabled cleanly in Spectator Mode!)
			if not spectator_mode:
				for b in _buttons:
					var c: Vector2 = _btn_center(b)
					var bid_h: String = str(b["id"])
					var pad_h: float = 4.0 * s if (bid_h in ["pot", "mech", "chest"]) else 7.0 * s
					var rad: float = _btn_rad(b) + pad_h
					if pos.distance_to(c) <= rad:
						var bid: String = str(b["id"])
						if bid == "atk":
							if _atk_touch_id < 0:
								_atk_touch_id = tid
								attack_held = true
								attack_held_changed.emit(true)
							return true
						if bid == "mech":
							mech_pressed.emit()
							return true
						var sl: int = int(b["slot"])
						if sl == 4 or sl == 6:
							# Instant touch-down activation for Self-Buff Armor & Emergency Heal Potion (0ms release delay!)
							skill_released.emit(sl, Vector2.ZERO, false)
							return true
						if sl == 5:
							# Instant 0ms Dash on touch-down without capturing _skill_touch_id (prevents stuck aim/cancel UI & blocked Q/E!)
							skill_press_started.emit(5)
							return true
						if sl >= 0 and _skill_touch_id < 0:
							# Allow taps inside the 0.22s CombatSim input-buffer window; ignore deeper cooldown taps!
							if float(b.get("cd_v", 0.0)) > 0.22:
								return true
							_skill_touch_id = tid
							_skill_touch_slot = sl
							_skill_touch_origin = pos
							_skill_touch_cur = pos
							_skill_drag_vec = Vector2.ZERO
							_skill_in_cancel = false
							skill_press_started.emit(sl)
							return true
			# 2. Generous Left-Lower Floating Follow-Thumb Joystick (clean taps without drag pass through as world_tapped!)
			if pos.x < vp.x * 0.44 and pos.y > vp.y * 0.30 and _joy_touch_id < 0:
				_joy_touch_id = tid
				_joy_tap_start = pos
				_joy_tap_moved = false
				_joy_origin = Vector2(
					clampf(pos.x, sp.x + jrad + 14.0, vp.x * 0.42),
					clampf(pos.y, vp.y * 0.30, vp.y - sp.y - jrad - 10.0)
				)
				_joy_knob = _joy_origin
				joy_vector = Vector2.ZERO
				_dirty_redraw = true
				return true
			# 3. If 1 finger is already on viewport for Pinch-to-Zoom, let the 2nd finger join Pinch Zoom!
			if _cam_touches.size() == 1 and pos.y > st_t + 68.0:
				_cam_touches[tid] = pos
				_cam_tap_start[tid] = pos
				for k_t in _cam_touches.keys():
					_cam_tap_moved[k_t] = true
				var pts_p: Array = _cam_touches.values()
				_cam_prev_pinch_dist = (pts_p[0] as Vector2).distance_to(pts_p[1] as Vector2)
				return true
			# 4. Empty Viewport Area -> 2-Finger Pinch Zoom ALWAYS works; Clean 1-Finger Tap emits world_tapped (Tap-to-Talk NPC / Tap-to-Lock Enemy)!
			if pos.y > st_t + 68.0 and _cam_touches.size() < 2:
				_cam_touches[tid] = pos
				_cam_tap_start[tid] = pos
				_cam_tap_moved[tid] = (_cam_touches.size() > 1)
				if _cam_touches.size() == 2:
					for k_t in _cam_touches.keys():
						_cam_tap_moved[k_t] = true
					var pts: Array = _cam_touches.values()
					_cam_prev_pinch_dist = (pts[0] as Vector2).distance_to(pts[1] as Vector2)
				return true
		else:
			if _cam_touches.has(tid):
				var was_clean_tap: bool = (not bool(_cam_tap_moved.get(tid, true))) and (not te.canceled)
				var tap_p: Vector2 = _cam_tap_start.get(tid, pos) as Vector2
				_cam_touches.erase(tid)
				_cam_tap_start.erase(tid)
				_cam_tap_moved.erase(tid)
				_cam_prev_pinch_dist = 0.0
				if was_clean_tap and tap_p.distance_to(pos) <= 22.0 * s:
					world_tapped.emit(pos)
				return true
			if tid == _joy_touch_id:
				var was_joy_tap: bool = (not _joy_tap_moved) and (not te.canceled) and _joy_tap_start.distance_to(pos) <= 20.0 * s
				_joy_touch_id = -1
				_joy_tap_moved = false
				joy_vector = Vector2.ZERO
				_joy_knob = _joy_default_origin
				if was_joy_tap:
					world_tapped.emit(pos)
				return true
			if tid == _atk_touch_id:
				_atk_touch_id = -1
				attack_held = false
				attack_held_changed.emit(false)
				return true
			if tid == _skill_touch_id:
				var rel_slot: int = _skill_touch_slot
				var rel_dir: Vector2 = _skill_drag_vec if (_skill_touch_cur.distance_to(_skill_touch_origin) >= 18.0 * s) else Vector2.ZERO
				var was_cancel: bool = _skill_in_cancel or te.canceled
				_skill_touch_id = -1
				_skill_touch_slot = -1
				_skill_drag_vec = Vector2.ZERO
				_skill_in_cancel = false
				skill_released.emit(rel_slot, rel_dir, was_cancel)
				return true

	elif event is InputEventScreenDrag:
		var de := event as InputEventScreenDrag
		var tid: int = de.index
		var pos: Vector2 = de.position
		if _cam_touches.has(tid):
			var prev_p: Vector2 = _cam_touches[tid] as Vector2
			_cam_touches[tid] = pos
			if _cam_tap_start.has(tid) and (_cam_tap_start[tid] as Vector2).distance_to(pos) > 16.0 * s:
				_cam_tap_moved[tid] = true
			if _cam_touches.size() == 1:
				if allow_camera_gestures:
					var d_cam: Vector2 = pos - prev_p
					if d_cam.length_squared() > 0.01:
						camera_orbit_drag.emit(d_cam)
			elif _cam_touches.size() == 2:
				var pts2: Array = _cam_touches.values()
				var new_d: float = (pts2[0] as Vector2).distance_to(pts2[1] as Vector2)
				if _cam_prev_pinch_dist > 8.0 and new_d > 8.0:
					# Snappy symmetric Zoom IN (spread -> <1.0) AND Zoom OUT (pinch -> >1.0)!
					var raw_ratio: float = _cam_prev_pinch_dist / new_d
					var eff_ratio: float = clampf(pow(raw_ratio, 1.35), 0.78, 1.28)
					camera_pinch_zoom.emit(eff_ratio)
				_cam_prev_pinch_dist = new_d
			return true
		if tid == _joy_touch_id:
			if _joy_tap_start.distance_to(pos) > 14.0 * s:
				_joy_tap_moved = true
			var delta: Vector2 = pos - _joy_origin
			var dist: float = delta.length()
			if dist > jrad * 1.15:
				var pull_to: Vector2 = pos - delta.normalized() * jrad
				_joy_origin = Vector2(
					clampf(pull_to.x, sp.x + jrad + 10.0, vp.x * 0.44),
					clampf(pull_to.y, st_t + 116.0, vp.y - sp.y - jrad - 8.0)
				)
				delta = pos - _joy_origin
				dist = delta.length()
			if dist > jrad:
				delta = delta.normalized() * jrad
			_joy_knob = _joy_origin + delta
			var ratio: float = clampf(dist / maxf(1.0, jrad), 0.0, 1.0)
			joy_vector = (delta / maxf(1.0, jrad)) if ratio >= JOY_DEADZONE else Vector2.ZERO
			return true
		if tid == _skill_touch_id:
			_skill_touch_cur = pos
			_skill_in_cancel = (_skill_touch_slot in [0, 1, 5]) and (pos.distance_to(_cancel_center()) <= _cancel_rad() + 14.0 * s)
			var s_delta: Vector2 = pos - _skill_touch_origin
			var s_dist: float = s_delta.length()
			if s_dist > arad:
				s_delta = s_delta.normalized() * arad
			if s_dist < 14.0 * s:
				# Returning thumb inside center deadzone resets drag vector cleanly back to smart auto-aim!
				_skill_drag_vec = Vector2.ZERO
			else:
				_skill_drag_vec = s_delta / maxf(1.0, arad)
			if not _skill_in_cancel:
				skill_drag_aim.emit(_skill_touch_slot, _skill_drag_vec)
			return true
	return false


func _draw_btn_txt(font: Font, pos: Vector2, txt: String, fs: int, col: Color, out_w: int, fast_web: bool) -> void:
	if fast_web:
		var d: float = 2.0 if fs >= 20 else 1.5
		draw_string(font, pos + Vector2(d, d), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.01, 0.01, 0.03, 0.98))
		draw_string(font, pos + Vector2(-1.0, -1.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.01, 0.01, 0.03, 0.85))
		draw_string(font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
	else:
		draw_string_outline(font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, out_w, Color(0.01, 0.01, 0.03, 0.99))
		draw_string(font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


func _draw() -> void:
	if not active_mobile_mode:
		return
	var fast_web: bool = OS.has_feature("web") or OS.has_feature("ios") or OS.has_feature("android") or OS.has_feature("mobile")
	var font: Font = ThemeDB.fallback_font
	var s: float = _ui_scale()
	var jrad: float = _joy_rad()
	var arad: float = _aim_rad()

	# 1. Left-Side Auto-Scaled RoV Floating Joystick
	var use_aa: bool = not lite_draw_mode
	var joy_a: float = 0.90 if _joy_touch_id >= 0 else 0.48
	draw_circle(_joy_origin, jrad, Color(0.05, 0.08, 0.15, 0.46 * joy_a))
	draw_circle(_joy_knob, 30.0 * s, Color(0.96, 0.82, 0.42, 0.34 * joy_a))
	draw_circle(_joy_knob, 23.0 * s, Color(0.98, 0.93, 0.76, 0.88 * joy_a))
	draw_arc(_joy_origin, jrad, 0.0, TAU, 32 if lite_draw_mode else 36, Color(0.96, 0.82, 0.42, 0.88 * joy_a), 2.8 * s, use_aa)
	draw_arc(_joy_origin, jrad * 0.50, 0.0, TAU, 20 if lite_draw_mode else 24, Color(1.0, 1.0, 1.0, 0.22 * joy_a), 1.4 * s, use_aa)

	if spectator_mode:
		return

	# 2. Multi-Pass Batched RoV Thumb Buttons (Pass A: Bases -> Pass B: Icons -> Pass C: CD/Arcs/Pills -> Pass D: All Text!)
	var fs_lbl: int = maxi(13, int(round(15.0 * s * user_font_scale)))
	var fs_cd: int = maxi(20, int(round(25.0 * s * user_font_scale)))
	var out_lbl: int = 3 if fs_lbl >= 16 else 2
	var p_g: float = 0.5 + 0.5 * sin(_time_acc * 11.5)
	var b_states: Array[Dictionary] = []
	var pending_txts: Array[Array] = [] # [pos, txt, fs, col, out_w]

	# Pass A: All button outer glows & dark circular bases (1 batched untextured pass!)
	for b in _buttons:
		var c: Vector2 = _btn_center(b)
		var r: float = _btn_rad(b)
		var col: Color = b["col"] as Color
		var sl_i: int = int(b["slot"])
		var is_mech_b: bool = (sl_i == 99)
		var cd_v: float = float(b.get("cd_v", 0.0))
		var cd_m: float = maxf(0.1, float(b.get("cd_max", 1.0)))
		var hold_v: float = float(b.get("hold_v", 0.0))
		var rf_t: float = float(b.get("ready_flash_t", 0.0))
		var is_pressed_b: bool = (str(b["id"]) == "atk" and attack_held) or (sl_i == _skill_touch_slot and _skill_touch_id >= 0)
		var glow_r: bool = bool(b.get("glow_ready", false))
		var on_cd_now: bool = (not is_mech_b and sl_i != -1 and cd_v > 0.05 and hold_v <= 0.02)
		var mech_wait_now: bool = (is_mech_b and not glow_r and hold_v <= 0.02)
		if glow_r:
			draw_circle(c, r + (5.0 + 7.5 * p_g) * s, Color(1.0, 0.86, 0.18, 0.34 + 0.42 * p_g))
		elif is_pressed_b:
			draw_circle(c, r + 6.0 * s, Color(col.r, col.g, col.b, 0.48))
		draw_circle(c, r, Color(0.05, 0.07, 0.13, 0.92))
		b_states.append({
			"b": b, "c": c, "r": r, "col": col, "sl_i": sl_i, "is_mech_b": is_mech_b,
			"cd_v": cd_v, "cd_m": cd_m, "hold_v": hold_v, "rf_t": rf_t,
			"is_pressed_b": is_pressed_b, "glow_r": glow_r, "on_cd_now": on_cd_now, "mech_wait_now": mech_wait_now,
		})

	# Pass B: All 7 Skill Icon Textures together
	for st in b_states:
		var b: Dictionary = st["b"]
		var tex: Texture2D = b.get("icon_tex") as Texture2D
		if tex != null:
			var c: Vector2 = st["c"]
			var r: float = st["r"]
			var glow_r: bool = st["glow_r"]
			var rf_t: float = st["rf_t"]
			var ic_mult: float = (1.28 + 0.12 * p_g) if glow_r else (1.24 + (0.14 * (rf_t / 0.45) if rf_t > 0.0 else 0.0))
			var ic_s: float = r * ic_mult
			var ic_mod: Color = Color(0.26, 0.28, 0.35, 0.88) if (st["on_cd_now"] or st["mech_wait_now"]) else (Color(1.0, 1.0, 1.0).lerp(Color(1.0, 0.94, 0.45), p_g) if glow_r else Color(1, 1, 1, 0.98))
			draw_texture_rect(tex, Rect2(c - Vector2(ic_s * 0.5, ic_s * 0.5), Vector2(ic_s, ic_s)), false, ic_mod)

	# Pass C: All Cooldown Veils, Flash Discs, Label Backing Pills & Rim Arcs (batched untextured pass!)
	for st in b_states:
		var b: Dictionary = st["b"]
		var c: Vector2 = st["c"]
		var r: float = st["r"]
		var col: Color = st["col"]
		var sl_i: int = st["sl_i"]
		var is_mech_b: bool = st["is_mech_b"]
		var cd_v: float = st["cd_v"]
		var cd_m: float = st["cd_m"]
		var hold_v: float = st["hold_v"]
		var rf_t: float = st["rf_t"]
		var glow_r: bool = st["glow_r"]
		var on_cd_now: bool = st["on_cd_now"]
		var mech_wait_now: bool = st["mech_wait_now"]
		if is_mech_b:
			if glow_r:
				draw_circle(c, r, Color(1.0, 0.92, 0.32, 0.14 + 0.26 * p_g))
				draw_arc(c, r + 3.0 * s, 0.0, TAU, 28, Color(1.0, 0.96, 0.52, 0.65 + 0.35 * p_g), 4.0 * s, use_aa)
			elif hold_v <= 0.02:
				draw_circle(c, r - 2.0, Color(0.02, 0.03, 0.06, 0.78))
				var oh_v: float = float(b.get("mech_overheat_t", 0.0))
				if oh_v > 0.05:
					var oh_r: float = clampf(oh_v / 20.0, 0.0, 1.0)
					draw_arc(c, r - 2.5, -PI * 0.5, -PI * 0.5 + TAU * oh_r, 24, Color(0.96, 0.42, 0.24, 0.95), 3.8 * s, use_aa)
					var oh_txt: String = "%ds" % int(ceil(oh_v))
					var osz: Vector2 = font.get_string_size(oh_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_lbl + 2)
					pending_txts.append([c + Vector2(-osz.x * 0.5, osz.y * 0.32), oh_txt, fs_lbl + 2, Color(1.0, 0.68, 0.42), 4])
				else:
					var mr_g: float = float(b.get("mech_ratio", 0.0))
					if mr_g > 0.01:
						draw_arc(c, r - 2.5, -PI * 0.5, -PI * 0.5 + TAU * mr_g, 24, Color(0.28, 0.86, 1.0, 0.95), 3.8 * s, use_aa)
					var pct_txt: String = "%d%%" % int(round(mr_g * 100.0))
					var psz: Vector2 = font.get_string_size(pct_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_lbl + 2)
					pending_txts.append([c + Vector2(-psz.x * 0.5, psz.y * 0.32), pct_txt, fs_lbl + 2, Color(0.76, 0.95, 1.0), 4])
			else:
				var ma_v: float = float(b.get("mech_active_t", 0.0))
				var ma_m: float = maxf(1.0, float(b.get("mech_max_t", 18.0)))
				var ma_r: float = clampf(ma_v / ma_m, 0.0, 1.0)
				var is_ov_rdy: bool = bool(b.get("can_overload", false))
				if is_ov_rdy:
					draw_circle(c, r, Color(1.0, 0.48, 0.16, 0.16 + 0.24 * p_g))
					draw_arc(c, r + 3.0 * s, 0.0, TAU, 28, Color(1.0, 0.68, 0.24, 0.70 + 0.30 * p_g), 4.0 * s, use_aa)
				var m_arc_c: Color = Color(1.0, 0.44, 0.24, 0.98) if (ma_v < 3.0 or is_ov_rdy) else Color(0.32, 0.96, 1.0, 0.98)
				draw_arc(c, r + 2.0 * s, -PI * 0.5, -PI * 0.5 + TAU * ma_r, 26, m_arc_c, 4.0 * s, use_aa)
				var rem_txt: String = "%.0fs" % ceil(ma_v)
				var rsz: Vector2 = font.get_string_size(rem_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_cd - 2)
				pending_txts.append([c + Vector2(-rsz.x * 0.5, rsz.y * 0.32), rem_txt, fs_cd - 2, Color(1.0, 0.94, 0.72) if is_ov_rdy else Color(0.92, 1.0, 1.0), 5])
		elif hold_v > 0.02:
			draw_arc(c, r + 2.5 * s, 0.0, TAU, 28, Color(0.45, 1.0, 0.95, 0.96), 3.6 * s, use_aa)
		elif cd_v > 0.05 and sl_i != -1:
			draw_circle(c, r - 1.5, Color(0.01, 0.02, 0.05, 0.82))
			var ratio_c: float = clampf(cd_v / cd_m, 0.0, 1.0)
			draw_arc(c, r - 2.0, -PI * 0.5, -PI * 0.5 + TAU * ratio_c, 24, Color(1.0, 0.88, 0.32, 0.96), 4.0 * s, use_aa)
			var cd_txt: String = ("%d" % int(ceil(cd_v))) if cd_v >= 2.0 else ("%.1f" % cd_v)
			var tsz: Vector2 = font.get_string_size(cd_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_cd)
			pending_txts.append([c + Vector2(-tsz.x * 0.5, tsz.y * 0.32), cd_txt, fs_cd, Color(1.0, 1.0, 1.0) if cd_v < 2.0 else Color(1.0, 0.94, 0.48), 5])
		if rf_t > 0.005:
			var rf_u: float = clampf(rf_t / 0.45, 0.0, 1.0)
			draw_circle(c, r, Color(1.0, 0.97, 0.64, rf_u * 0.78))
			draw_arc(c, r + (1.0 - rf_u) * 18.0 * s, 0.0, TAU, 28, Color(1.0, 0.95, 0.48, rf_u * 0.98), (2.8 + 3.4 * rf_u) * s, use_aa)
		var rim_c: Color = Color(0.28, 0.32, 0.42, 0.85) if (on_cd_now or mech_wait_now) else (Color(1.0, 0.96, 0.48) if glow_r else col.lightened(0.28 if st["is_pressed_b"] else 0.05))
		draw_arc(c, r, 0.0, TAU, 28, rim_c, 3.2 * s, use_aa)
		var lbl: String = str(b.get("lbl", ""))
		if not lbl.is_empty():
			var l_col: Color = Color(1.0, 0.92, 0.32).lerp(Color.WHITE, p_g) if glow_r else (Color(0.76, 0.80, 0.86) if on_cd_now else Color(0.99, 0.97, 0.92))
			var lsz: Vector2 = font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_lbl)
			var bg_y: float = c.y + r + 1.5 * s
			draw_rect(Rect2(c.x - lsz.x * 0.5 - 6.0, bg_y, lsz.x + 12.0, lsz.y + 2.0), Color(0.03, 0.05, 0.08, 0.82), true)
			pending_txts.append([Vector2(c.x - lsz.x * 0.5, bg_y + lsz.y - 3.5), lbl, fs_lbl, l_col, out_lbl])

	# Pass D: All button labels & countdown numbers in ONE contiguous font batch!
	var use_fast_txt: bool = fast_web or lite_draw_mode
	for pt in pending_txts:
		_draw_btn_txt(font, pt[0] as Vector2, str(pt[1]), int(pt[2]), pt[3] as Color, int(pt[4]), use_fast_txt)

	# 3. Active RoV Skill Drag-Aim Reticle + Red [X ยกเลิก] Cancel Button!
	if _skill_touch_id >= 0 and _skill_touch_slot in [0, 1, 5]:
		var drag_tip: Vector2 = _skill_touch_origin + _skill_drag_vec * arad
		var ring_col: Color = Color(1.0, 0.32, 0.32, 0.65) if _skill_in_cancel else Color(1.0, 0.92, 0.54, 0.52)
		draw_arc(_skill_touch_origin, arad, 0.0, TAU, 28, ring_col, 2.4 * s, use_aa)
		draw_line(_skill_touch_origin, drag_tip, ring_col.lightened(0.2), 3.0 * s, use_aa)
		draw_circle(drag_tip, 15.0 * s, ring_col.lightened(0.15))

		var cc: Vector2 = _cancel_center()
		var crad: float = _cancel_rad()
		var c_bg: Color = Color(0.95, 0.16, 0.20, 0.94) if _skill_in_cancel else Color(0.32, 0.06, 0.08, 0.84)
		var c_bd: Color = Color(1.0, 0.88, 0.88, 1.0) if _skill_in_cancel else Color(1.0, 0.36, 0.36, 0.90)
		var c_rad_eff: float = crad + (6.0 * s if _skill_in_cancel else 0.0)
		draw_circle(cc, c_rad_eff, c_bg)
		draw_arc(cc, c_rad_eff, 0.0, TAU, 24, c_bd, 2.8 * s, use_aa)
		var x_txt: String = "X ยกเลิก"
		var xsz: Vector2 = font.get_string_size(x_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_lbl + 1)
		_draw_btn_txt(font, cc + Vector2(-xsz.x * 0.5, xsz.y * 0.30), x_txt, fs_lbl + 1, Color.WHITE, 3, use_fast_txt)
