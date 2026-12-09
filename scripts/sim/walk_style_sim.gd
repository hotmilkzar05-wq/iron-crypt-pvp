class_name WalkStyleSim
extends RefCounted
## Switchable Walk-Style Wheel [T] — 6 Pure-Cosmetic Walk Styles!
## Identical movement speed & hitbox for 100% PvP fairness; auto-switches to Battle Stance during combat!

const STYLES: Array[Dictionary] = [
	{"id": "captain_swagger", "name_th": "กัปตันมาดเท่", "bob_amp": 3.0, "sway_amp": 2.4, "lean": 0.06, "weapon_shoulder": false, "desc_th": "เดินอกผายไหล่ผึ่งสไตล์กัปตันเรือ"},
	{"id": "stealth_run", "name_th": "ย่องนินจา", "bob_amp": 1.4, "sway_amp": 0.6, "lean": 0.28, "weapon_shoulder": false, "desc_th": "โน้มตัวต่ำพุ่งไวแบบนักฆ่า"},
	{"id": "weapon_shoulder", "name_th": "พาดอาวุธบ่า", "bob_amp": 2.6, "sway_amp": 1.6, "lean": -0.05, "weapon_shoulder": true, "desc_th": "พาดดาบ/ค้อนบนบ่าเดินชิลล์ๆ"},
	{"id": "cheerful_bounce", "name_th": "เดินเด้งร่าเริง", "bob_amp": 5.4, "sway_amp": 1.8, "lean": 0.02, "weapon_shoulder": false, "desc_th": "ก้าวเด้งดึ๋งอารมณ์ดี"},
	{"id": "pirate_sway", "name_th": "สลัดเมาคลื่น", "bob_amp": 2.4, "sway_amp": 4.8, "lean": 0.10, "weapon_shoulder": false, "desc_th": "โยกซ้ายขวาเหมือนเดินบนดาดฟ้าเรือ"},
	{"id": "mystic_glide", "name_th": "ลอยอาคม", "bob_amp": 3.2, "sway_amp": 1.0, "lean": 0.0, "float_y": 7.5, "weapon_shoulder": false, "desc_th": "ลอยเหนือพื้นนุ่มนวลแบบจอมอาคม"},
]

var selected_idx: int = 0


func cycle_next() -> Dictionary:
	selected_idx = (selected_idx + 1) % STYLES.size()
	return get_current_style()


func set_style_by_index(idx: int) -> Dictionary:
	selected_idx = clampi(idx, 0, STYLES.size() - 1)
	return get_current_style()


func get_current_style() -> Dictionary:
	return STYLES[selected_idx]


func compute_pose_offset(phase: float, is_moving: bool, in_combat: bool) -> Dictionary:
	# Auto-switch to crisp Battle Stance during combat so PvP aiming is 100% fair & predictable!
	if in_combat:
		var cbob: float = absf(sin(phase * 1.2)) * (2.6 if is_moving else 0.8)
		return {
			"offset": Vector2(0.0, -cbob),
			"tilt": 0.14 if is_moving else 0.06,
			"weapon_shoulder": false,
			"stance_name": "ท่าพร้อมสู้ (Battle Stance)",
		}
	var st: Dictionary = get_current_style()
	var float_y: float = float(st.get("float_y", 0.0))
	if not is_moving:
		var idle_b: float = sin(phase * 0.5) * (2.2 if float_y > 0.0 else 0.8)
		return {
			"offset": Vector2(0.0, -float_y - idle_b),
			"tilt": 0.0,
			"weapon_shoulder": bool(st.get("weapon_shoulder", false)),
			"stance_name": str(st["name_th"]),
		}
	var bob: float = absf(sin(phase)) * float(st["bob_amp"])
	var sway: float = sin(phase) * float(st["sway_amp"])
	return {
		"offset": Vector2(sway, -float_y - bob),
		"tilt": float(st["lean"]) + sin(phase) * 0.04,
		"weapon_shoulder": bool(st.get("weapon_shoulder", false)),
		"stance_name": str(st["name_th"]),
	}
