class_name StatAllocationData
extends RefCounted
## Ragnarok-Style 6-Stat Allocation System (`STR / AGI / VIT / INT / DEX / LUK`) tailored 100% for Samnam Online Action 2.5D!
## - Progressive RO Point Costs: 1-15=1pt, 16-30=2pt, 31-45=3pt, 46-60=4pt (Max 60/stat at Lv.55, 190 total points!)
## - Classic RO Every-10-Point Milestone Bonuses!
## - 6 Live-Server Anti-Exploit Guardrails Locked:
##   1) PvP LUK Crit DMG capped at +15% (combined with Burst Gate 65%/0.5s -> ZERO 1-shots!)
##   2) AGI grants ZERO PvP Move-Speed advantage (only ASPD + stand_time trim + Dash CDR -> prevents uncatchable ranged kite!)
##   3) DEX Stage-2 Charge Speed capped at +26% (min ~0.95s -> enemies can always react-dodge!)
##   4) Combined CDR (INT + Hat + Pet + Roulette + Mastery) hard-floored at 0.55x (max 45% CDR -> prevents perma-CC spam!)
##   5) Lifesteal capped at 6% Max HP/sec (prevents AGI60 brainless boss drain-tanking!)
##   6) LUK affects combat ONLY (Crit/CritDMG/LuckyGuard/Roulette) — NEVER forging/crafting/market drops (NO boring LUK mule alts!)

const SAVE_PATH := "user://ro_stats_v1.json"
const MIN_STAT: int = 1
const MAX_STAT: int = 60
const BASE_POINTS_LV1: int = 0
const POINTS_PER_LEVEL: float = 3.52 # Lv.1 = 0 pts (ALL stats 1!), Lv.2 = 3 pts, ..., Lv.55 = floor(54 * 3.52) = 190 total points!

const STAT_KEYS: Array[String] = ["STR", "AGI", "VIT", "INT", "DEX", "LUK"]

const STAT_META: Dictionary = {
	"STR": {
		"name_th": "พละกำลัง", "short_th": "ตีประชิด + ทลายโล่",
		"col": Color(0.98, 0.36, 0.32),
		"desc_th": "เพิ่มดาเมจ ดาบ/ค้อน/ฉมวก + ทลายโล่แรงขึ้น (ทุก 10 แต้ม +1.5% ดาเมจประชิด)",
	},
	"AGI": {
		"name_th": "ว่องไว", "short_th": "ตีไว ASPD + พุ่งถี่",
		"col": Color(0.32, 0.94, 0.62),
		"desc_th": "ฟันปกติไวขึ้น + เร่งท่าฟัน + ลด CD พุ่ง [Space] (PvP ไม่บวกความเร็ววิ่งกันปืนคิท!)",
	},
	"VIT": {
		"name_th": "อึดถึก", "short_th": "เลือด + กันสตั๊น + หุ่นนาน",
		"col": Color(0.98, 0.78, 0.26),
		"desc_th": "เพิ่ม Max HP + เกราะ + ดื่มยาแรง + กันสตั๊น + ยืดเวลาแปลงร่างหุ่น (+4วิ PvE / +2.5วิ PvP)",
	},
	"INT": {
		"name_th": "ปัญญาอาคม", "short_th": "คทา + ลด CD + เกจหุ่นไว",
		"col": Color(0.42, 0.76, 1.00),
		"desc_th": "เพิ่มดาเมจคทา + ฮีลหมู่แรงขึ้น + ลด CD สกิล Q/E + เร่งเกจหุ่นรูน (+24% PvE / +18% PvP)",
	},
	"DEX": {
		"name_th": "สมาธิแม่นยำ", "short_th": "ปืนแรง + ชาร์จสกิลไว",
		"col": Color(0.76, 0.50, 1.00),
		"desc_th": "เพิ่มดาเมจปืน/ฉมวก + กดค้างชาร์จขั้น 2 ไวขึ้นชัดเจน (ทุก 10 แต้มชาร์จไวขึ้น +2%)",
	},
	"LUK": {
		"name_th": "โชคโจรสลัด", "short_th": "คริ% + แรงคริ + ดวงกล่องบัฟ",
		"col": Color(1.00, 0.62, 0.84),
		"desc_th": "เพิ่มโอกาสคริ + แรงคริ + กันคริ + โอกาสได้บัฟ Lv.2 ทันทีจากกล่องมอน (ไม่เกี่ยวกับตีบวก/ตลาด)",
	},
}

const PRESETS: Array[Dictionary] = [
	{"id": "crit_agi", "lbl": "» ฟันไวคริ", "col": Color(0.98, 0.36, 0.38), "weights": {"AGI": 42, "LUK": 34, "STR": 28, "VIT": 18, "DEX": 1, "INT": 1}},
	{"id": "bruiser_str", "lbl": "» กึ่งแทงค์", "col": Color(0.98, 0.76, 0.26), "weights": {"STR": 40, "VIT": 36, "AGI": 28, "LUK": 18, "DEX": 1, "INT": 1}},
	{"id": "sniper_dex", "lbl": "» ชาร์จยิงไว", "col": Color(0.76, 0.50, 1.00), "weights": {"DEX": 44, "LUK": 32, "AGI": 28, "VIT": 18, "STR": 1, "INT": 1}},
	{"id": "medic_int", "lbl": "» หมอฮีลไว", "col": Color(0.28, 0.94, 0.58), "weights": {"INT": 44, "DEX": 34, "VIT": 32, "AGI": 14, "STR": 1, "LUK": 1}},
	{"id": "tank_vit", "lbl": "» แทงค์อมตะ", "col": Color(0.42, 0.78, 1.00), "weights": {"VIT": 50, "STR": 30, "INT": 24, "AGI": 16, "DEX": 1, "LUK": 1}},
]

var stats: Dictionary = {"STR": 1, "AGI": 1, "VIT": 1, "INT": 1, "DEX": 1, "LUK": 1}
var hero_level: int = 1
var auto_persist: bool = true
var force_all_ones: bool = false


func _init(load_disk: bool = true) -> void:
	if load_disk:
		load_saved()


func reset_to_all_ones(save_disk: bool = false) -> void:
	for k in STAT_KEYS:
		stats[k] = MIN_STAT
	if save_disk and auto_persist:
		save_stats()


func clamp_to_level_budget() -> void:
	var max_pts: int = get_total_points_for_level()
	while get_spent_points() > max_pts:
		var trimmed: bool = false
		for k in ["LUK", "DEX", "INT", "VIT", "AGI", "STR"]:
			if int(stats.get(k, MIN_STAT)) > MIN_STAT:
				stats[k] = int(stats[k]) - 1
				trimmed = true
				break
		if not trimmed:
			break


static func step_cost(cur_val: int) -> int:
	## Cost to raise a stat from `cur_val` to `cur_val + 1` (Classic RO Progressive Step Cost!)
	var next_v: int = cur_val + 1
	if next_v <= 15: return 1
	if next_v <= 30: return 2
	if next_v <= 45: return 3
	return 4


static func total_cost_for_value(val: int) -> int:
	var c: int = 0
	for v in range(MIN_STAT, clampi(val, MIN_STAT, MAX_STAT)):
		c += step_cost(v)
	return c


func get_total_points_for_level(lv: int = -1) -> int:
	var use_lv: int = clampi(lv if lv > 0 else hero_level, 1, 55)
	return BASE_POINTS_LV1 + int(floor(float(use_lv - 1) * POINTS_PER_LEVEL))


func get_spent_points() -> int:
	var s: int = 0
	for k in STAT_KEYS:
		s += total_cost_for_value(int(stats.get(k, MIN_STAT)))
	return s


func get_free_points() -> int:
	return maxi(0, get_total_points_for_level() - get_spent_points())


func add_stat(key: String, count: int = 1) -> int:
	if not stats.has(key):
		return 0
	var added: int = 0
	for _i in range(maxi(1, count)):
		var cur: int = int(stats[key])
		if cur >= MAX_STAT:
			break
		var cost: int = step_cost(cur)
		if get_free_points() < cost:
			break
		stats[key] = cur + 1
		added += 1
	if added > 0 and auto_persist:
		save_stats()
	return added


func sub_stat(key: String, count: int = 1) -> int:
	if not stats.has(key):
		return 0
	var removed: int = 0
	for _i in range(maxi(1, count)):
		var cur: int = int(stats[key])
		if cur <= MIN_STAT:
			break
		stats[key] = cur - 1
		removed += 1
	if removed > 0 and auto_persist:
		save_stats()
	return removed


func reset_all() -> void:
	for k in STAT_KEYS:
		stats[k] = MIN_STAT
	if auto_persist:
		save_stats()


func apply_preset(preset_id: String) -> bool:
	var found: Dictionary = {}
	for p in PRESETS:
		if str(p["id"]) == preset_id:
			found = p
			break
	if found.is_empty():
		return false
	for k in STAT_KEYS:
		stats[k] = MIN_STAT
	var targets: Dictionary = found["weights"] as Dictionary
	# Round-robin fill up to target weights within available points!
	var progressed: bool = true
	while progressed and get_free_points() > 0:
		progressed = false
		for k in STAT_KEYS:
			var tgt: int = int(targets.get(k, MIN_STAT))
			var cur: int = int(stats[k])
			if cur < tgt and cur < MAX_STAT and get_free_points() >= step_cost(cur):
				stats[k] = cur + 1
				progressed = true
	if auto_persist:
		save_stats()
	return true


var _bonus_sig_pve: int = -1
var _bonus_cache_pve: Dictionary = {}
var _bonus_sig_pvp: int = -1
var _bonus_cache_pvp: Dictionary = {}


func compute_bonuses(is_pvp: bool = false) -> Dictionary:
	var str_v: int = MIN_STAT if force_all_ones else clampi(int(stats.get("STR", 1)), MIN_STAT, MAX_STAT)
	var agi_v: int = MIN_STAT if force_all_ones else clampi(int(stats.get("AGI", 1)), MIN_STAT, MAX_STAT)
	var vit_v: int = MIN_STAT if force_all_ones else clampi(int(stats.get("VIT", 1)), MIN_STAT, MAX_STAT)
	var int_v: int = MIN_STAT if force_all_ones else clampi(int(stats.get("INT", 1)), MIN_STAT, MAX_STAT)
	var dex_v: int = MIN_STAT if force_all_ones else clampi(int(stats.get("DEX", 1)), MIN_STAT, MAX_STAT)
	var luk_v: int = MIN_STAT if force_all_ones else clampi(int(stats.get("LUK", 1)), MIN_STAT, MAX_STAT)
	var sig: int = str_v | (agi_v << 7) | (vit_v << 14) | (int_v << 21) | (dex_v << 28) | (luk_v << 35)
	if is_pvp:
		if sig == _bonus_sig_pvp:
			return _bonus_cache_pvp
	else:
		if sig == _bonus_sig_pve:
			return _bonus_cache_pve

	# STR: Melee Damage + Shield Break (Soft-capped +26%)
	var melee_dmg_mult: float = 1.0 + minf(0.26, float(str_v - 1) * 0.0034 + floor(float(str_v) / 10.0) * 0.015)
	var shield_break_mult: float = 1.0 + minf(0.30, float(str_v - 1) * 0.0050)

	# AGI: ASPD (+30% PvP / +38% PvE) + Stand-Time trim + Dash CDR (-16%)
	# GUARDRAIL #2: ZERO PvP Move Speed from AGI so ranged rifles cannot permanently kite melee!
	var aspd_mult: float = 1.0 + minf(0.30 if is_pvp else 0.38, float(agi_v - 1) * 0.0046 + floor(float(agi_v) / 10.0) * 0.015)
	var move_spd_mult: float = 1.0 if is_pvp else (1.0 + minf(0.10, float(agi_v - 1) * 0.0018))
	var dash_cdr_add: float = minf(0.16, float(agi_v - 1) * 0.0028)
	var stand_trim_mult: float = maxf(0.72, 1.0 - float(agi_v - 1) * 0.0048)

	# VIT: Max HP (+22% PvP / +28% PvE) + Diminishing Armor (+12 max) + CC Resist (-25% max) + Potion Heal (+24%) + Mech Duration (+4.0s PvE / +2.5s PvP!)
	var hp_cap: float = 0.22 if is_pvp else 0.28
	var hp_mult: float = 1.0 + minf(hp_cap, float(vit_v - 1) * (0.0029 if is_pvp else 0.0036) + floor(float(vit_v) / 10.0) * (0.012 if is_pvp else 0.015))
	var armor_add: float = minf(12.0, float(mini(vit_v - 1, 34)) * 0.26 + float(maxi(0, vit_v - 35)) * 0.12)
	var cc_resist: float = minf(0.25, float(vit_v - 1) * 0.0042)
	var potion_heal_mult: float = 1.0 + minf(0.24, float(vit_v - 1) * 0.0040)
	var mech_dur_add: float = minf(2.5 if is_pvp else 4.0, float(vit_v - 1) * (0.0424 if is_pvp else 0.0678))

	# INT: Magic Damage (+20% PvP / +26% PvE) + Heal Power (+22% PvP / +32% PvE) + Skill CDR (-11% PvP / -14% PvE) + Mech Gauge Gain (+24% PvE / +18% PvP!)
	var magic_dmg_mult: float = 1.0 + minf(0.20 if is_pvp else 0.26, float(int_v - 1) * (0.0026 if is_pvp else 0.0034) + floor(float(int_v) / 10.0) * (0.011 if is_pvp else 0.015))
	var heal_mult: float = 1.0 + minf(0.22 if is_pvp else 0.32, float(int_v - 1) * 0.0036 + floor(float(int_v) / 10.0) * 0.015)
	var skill_cdr_add: float = minf(0.11 if is_pvp else 0.14, float(int_v - 1) * (0.0019 if is_pvp else 0.0024))
	var od_gain_mult: float = 1.0 + minf(0.18 if is_pvp else 0.24, float(int_v - 1) * (0.0031 if is_pvp else 0.0040))

	# DEX: Ranged/Scythe Damage (+28%) + Stage-2 Charge Speed (+26% cap -> min ~0.95s so enemies can dodge!)
	var ranged_dmg_mult: float = 1.0 + minf(0.28, float(dex_v - 1) * 0.0037 + floor(float(dex_v) / 10.0) * 0.015)
	var charge_spd_add: float = minf(0.26, float(dex_v - 1) * 0.0034 + floor(float(dex_v) / 10.0) * 0.020)

	# LUK: Crit Chance (+20%) + Crit DMG (+15% PvP Guardrail #1 / +22% PvE) + Lucky Guard + PvE Monster Buff Chest Instant Lv.2 Chance!
	# GUARDRAIL #6: Combat ONLY — ZERO Forge/Craft/Market Drop bonus!
	var crit_chance_add: float = minf(0.20, float(luk_v - 1) * 0.0034)
	var crit_dmg_add: float = minf(0.15 if is_pvp else 0.22, float(luk_v - 1) * (0.0018 if is_pvp else 0.0022) + floor(float(luk_v) / 10.0) * (0.010 if is_pvp else 0.015))
	var crit_def_reduce: float = minf(0.18, float(luk_v - 1) * 0.0030)
	var buff_lv2_chance: float = 0.0 if is_pvp else minf(0.45, float(luk_v - 1) * 0.0076)

	var res_b: Dictionary = {
		"melee_dmg_mult": melee_dmg_mult,
		"shield_break_mult": shield_break_mult,
		"aspd_mult": aspd_mult,
		"move_spd_mult": move_spd_mult,
		"dash_cdr_add": dash_cdr_add,
		"stand_trim_mult": stand_trim_mult,
		"hp_mult": hp_mult,
		"armor_add": armor_add,
		"cc_resist": cc_resist,
		"potion_heal_mult": potion_heal_mult,
		"mech_dur_add": mech_dur_add,
		"magic_dmg_mult": magic_dmg_mult,
		"heal_mult": heal_mult,
		"skill_cdr_add": skill_cdr_add,
		"od_gain_mult": od_gain_mult,
		"ranged_dmg_mult": ranged_dmg_mult,
		"charge_spd_add": charge_spd_add,
		"crit_chance_add": crit_chance_add,
		"crit_dmg_add": crit_dmg_add,
		"crit_def_reduce": crit_def_reduce,
		"buff_lv2_chance": buff_lv2_chance,
	}
	if is_pvp:
		_bonus_sig_pvp = sig
		_bonus_cache_pvp = res_b
	else:
		_bonus_sig_pve = sig
		_bonus_cache_pve = res_b
	return res_b


func save_stats() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({"stats": stats, "hero_level": hero_level}))
	f.close()


func load_saved() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Dictionary:
		var sd: Dictionary = parsed.get("stats", {})
		for k in STAT_KEYS:
			if sd.has(k):
				stats[k] = clampi(int(sd[k]), MIN_STAT, MAX_STAT)
		# Guard against over-allocated corrupt saves
		clamp_to_level_budget()
