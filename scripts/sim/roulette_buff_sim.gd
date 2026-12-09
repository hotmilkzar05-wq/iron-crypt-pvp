class_name RouletteBuffSim
extends RefCounted
## IRON CRYPT — Individual Stackable Monster Buff Orbs + Level-Up / Jackpot All-8 (+1 Stack Each)!
## - ZERO combined "ALL-BUFF" icon or separate blessing timer!
## - Players can hold up to ALL 8 distinct buffs simultaneously, each stacking independently Lv.1 -> Lv.2 -> Lv.3 (1.00x / 1.25x / 1.50x).
## - Combined Jackpot Orb / Level-Up grants ALL 8 individual buffs +1 stack each (just like picking up all 8 normal orbs once!).
## - PvP / GvG Balance Shield: All PvE buff bonuses return 0.0 / 1.0x in PvP/GvG so 100v100 stays 100% fair!

const MAX_ACTIVE_CHEST_BUFFS: int = 7
const MAX_BUFF_LEVEL: int = 3
const CHEST_BUFF_DUR_SEC: float = 25.0
const JACKPOT_ALL_BUFF_SEC: float = 25.0
const LEVELUP_BLESSING_SEC: float = 15.0
const LEVELUP_PILLAR_SEC: float = 2.6

const BUFFS: Array[Dictionary] = [
	{"id": "mech_surge",   "weight": 15, "name_th": "แกนหุ่นโอเวอร์ไดรฟ์ (เกจหุ่น x2)", "short_th": "เกจหุ่น x2", "icon": "buff_overdrive",  "dur": 25.0, "mech_mult": 2.0, "col": Color(1.00, 0.50, 0.08)},
	{"id": "atk_fury",     "weight": 19, "name_th": "เพลิงโจมตี (+18% ดาเมจ)",          "short_th": "โจมตี+",    "icon": "cutlass_q",       "dur": 25.0, "dmg": 0.18, "col": Color(1.00, 0.22, 0.22)},
	{"id": "wind_haste",   "weight": 19, "name_th": "สายลมว่องไว (+20% วิ่ง/ตีไว)",     "short_th": "วิ่ง/ตีไว",  "icon": "buff_haste",      "dur": 25.0, "spd": 0.20, "atk_spd": 0.16, "col": Color(0.28, 0.92, 1.00)},
	{"id": "gear_cdr",     "weight": 15, "name_th": "แกนรูนเร่งสกิล (ลด CD -20%)",      "short_th": "ลด CD",     "icon": "steam_goggles",   "dur": 25.0, "cdr": 0.20, "charge_spd": 0.18, "col": Color(0.26, 0.52, 1.00)},
	{"id": "blood_pirate", "weight": 14, "name_th": "จอกโลหิต (+10% ดูดเลือด/โล่)",     "short_th": "ดูดเลือด",  "icon": "chest_lifesteal", "dur": 25.0, "lifesteal": 0.10, "shield_pct": 0.12, "col": Color(0.86, 0.34, 0.96)},
	{"id": "captain_crit", "weight": 10, "name_th": "เนตรคมกริบ (+20% คริ)",            "short_th": "คริ+",      "icon": "head_focus",      "dur": 25.0, "crit": 0.20, "crit_dmg": 0.16, "col": Color(1.00, 0.88, 0.18)},
	{"id": "iron_steam",   "weight":  8, "name_th": "เกราะเหล็กกล้า (-18% ดาเมจ)",      "short_th": "เกราะ+",    "icon": "chest_fortress",  "dur": 25.0, "dr": 0.18, "reflect": 0.12, "col": Color(0.88, 0.92, 0.98)},
]

# Up to ALL 8 active individual buffs: [{def, level (1..3), time_left, max_dur}]
var active_buffs: Array[Dictionary] = []
# Legacy fields kept synced with latest buff so any external reader stays 100% compatible
var active_buff: Dictionary = {}
var stack_level: int = 0
var time_left: float = 0.0
# Grand RO Heavenly Sky Light Pillar visual timer on Level-Up
var levelup_pillar_t: float = 0.0
var cooldown: float = 0.0
var channel_anim_t: float = 0.0
var last_result_msg: String = ""
var rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _init() -> void:
	rng.seed = 20261204


static func roll_weighted_buff_static(r: RandomNumberGenerator) -> Dictionary:
	var total_w: int = 0
	for b in BUFFS:
		total_w += int(b["weight"])
	var pick: int = r.randi_range(1, maxi(1, total_w))
	var acc: int = 0
	for b in BUFFS:
		acc += int(b["weight"])
		if pick <= acc:
			return b
	return BUFFS[0]


static func get_buff_by_id(bid: String) -> Dictionary:
	for b in BUFFS:
		if str(b["id"]) == bid:
			return b
	return {}


func _roll_weighted_buff() -> Dictionary:
	return roll_weighted_buff_static(rng)


func _sync_legacy_fields() -> void:
	if active_buffs.is_empty():
		active_buff = {}
		stack_level = 0
		time_left = 0.0
		return
	var top: Dictionary = active_buffs[active_buffs.size() - 1]
	active_buff = top["def"] as Dictionary
	stack_level = int(top["level"])
	time_left = float(top["time_left"])


func _grant_individual_buff(bdef: Dictionary, dur: float, add_lv: int = 1) -> int:
	var bid: String = str(bdef["id"])
	for i in range(active_buffs.size()):
		if str((active_buffs[i]["def"] as Dictionary).get("id", "")) == bid:
			var new_lv: int = clampi(int(active_buffs[i]["level"]) + add_lv, 1, MAX_BUFF_LEVEL)
			var new_t: float = maxf(float(active_buffs[i]["time_left"]), dur)
			active_buffs[i]["level"] = new_lv
			active_buffs[i]["time_left"] = new_t
			active_buffs[i]["max_dur"] = maxf(float(active_buffs[i].get("max_dur", dur)), new_t)
			return new_lv
	var start_lv: int = clampi(add_lv, 1, MAX_BUFF_LEVEL)
	active_buffs.append({"def": bdef, "level": start_lv, "time_left": dur, "max_dur": dur})
	while active_buffs.size() > MAX_ACTIVE_CHEST_BUFFS:
		active_buffs.remove_at(0)
	return start_lv


func pickup_random_buff_chest(bonus_sec: float = 0.0, luk_lv2_chance: float = 0.0, is_pvp: bool = false, forced_buff_id: String = "") -> Dictionary:
	## Instant individual Monster Buff Orb (+1 stack up to Lv.3, up to all 8 distinct buffs active simultaneously; PvE only!)
	if is_pvp:
		return {"ok": false}
	channel_anim_t = 0.85
	var rolled: Dictionary = get_buff_by_id(forced_buff_id) if not forced_buff_id.is_empty() else {}
	if rolled.is_empty():
		rolled = _roll_weighted_buff()
	var bid: String = str(rolled["id"])
	var dur: float = CHEST_BUFF_DUR_SEC + maxf(0.0, bonus_sec)
	var already_has: bool = false
	for entry in active_buffs:
		if str((entry["def"] as Dictionary).get("id", "")) == bid:
			already_has = true
			break
	var add_lv: int = 1
	if not already_has and luk_lv2_chance > 0.0 and rng.randf() <= luk_lv2_chance:
		add_lv = 2
	var new_lv: int = _grant_individual_buff(rolled, dur, add_lv)

	_sync_legacy_fields()
	var title_th: String = get_buff_title_th(rolled)
	var eff_th: String = format_buff_effect_th(rolled, new_lv)
	last_result_msg = "%s Lv.%d" % [str(rolled["short_th"]), new_lv]
	return {
		"ok": true,
		"event": "upgrade" if new_lv >= 2 else "roll",
		"buff_id": bid,
		"title_th": title_th,
		"effect_th": eff_th,
		"dur": dur,
		"col": rolled.get("col", Color(1.0, 0.84, 0.24)) as Color,
		"shield_pct": float(rolled.get("shield_pct", 0.0)) * _lv_mult(new_lv),
		"stack": new_lv,
		"msg": last_result_msg,
	}


func trigger_auto_box_spin(bonus_sec: float = 0.0, luk_lv2_chance: float = 0.0, is_pvp: bool = false) -> Dictionary:
	return pickup_random_buff_chest(bonus_sec, luk_lv2_chance, is_pvp)


func trigger_key_g(bonus_sec: float = 0.0) -> Dictionary:
	return pickup_random_buff_chest(bonus_sec, 0.0, false)


func trigger_levelup_full_blessing(dur: float = LEVELUP_BLESSING_SEC) -> void:
	## Classic Ragnarok Level-Up Glory: Grand Sky Pillar + grants ALL 8 individual buffs +1 stack each (PvE only!)
	for bdef in BUFFS:
		_grant_individual_buff(bdef, dur, 1)
	levelup_pillar_t = LEVELUP_PILLAR_SEC
	channel_anim_t = 1.0
	_sync_legacy_fields()


func pickup_jackpot_all_buff(bonus_sec: float = 0.0, is_pvp: bool = false) -> Dictionary:
	## Ultra-Rare Combined Orb: grants ALL 8 individual buffs +1 stack each (1 -> 2 -> 3, just like picking up all 8 normal orbs once; PvE only!)
	if is_pvp:
		return {"ok": false}
	var dur: float = JACKPOT_ALL_BUFF_SEC + maxf(0.0, bonus_sec)
	var max_lv: int = 1
	for bdef in BUFFS:
		var lv_now: int = _grant_individual_buff(bdef, dur, 1)
		if lv_now > max_lv:
			max_lv = lv_now
	channel_anim_t = 1.0
	_sync_legacy_fields()
	last_result_msg = "บัพครบ 7 ชนิด (+1 ขั้น)"
	return {
		"ok": true,
		"event": "jackpot_all",
		"buff_id": "all_individual",
		"col": Color(1.0, 0.92, 0.34),
		"shield_pct": 0.12 * _lv_mult(max_lv),
		"stack": max_lv,
		"msg": last_result_msg,
	}


func tick(dt: float, paused: bool = false) -> void:
	if cooldown > 0.0:
		cooldown = maxf(0.0, cooldown - dt)
	if channel_anim_t > 0.0:
		channel_anim_t = maxf(0.0, channel_anim_t - dt * 1.8)
	if levelup_pillar_t > 0.0:
		levelup_pillar_t = maxf(0.0, levelup_pillar_t - dt)
	if not paused:
		for i in range(active_buffs.size() - 1, -1, -1):
			active_buffs[i]["time_left"] = float(active_buffs[i]["time_left"]) - dt
			if float(active_buffs[i]["time_left"]) <= 0.0:
				active_buffs.remove_at(i)
	_sync_legacy_fields()


static func _lv_mult(lv: int) -> float:
	if lv >= 3:
		return 1.50
	if lv == 2:
		return 1.25
	return 1.0


func _stat_bonus(stat_key: String, cap_pve: float, is_pvp: bool) -> float:
	# 100% Fair PvP/GvG Shield: Monster orb & Level-Up PvE buffs NEVER affect PvP/GvG!
	if is_pvp:
		return 0.0
	var best: float = 0.0
	for entry in active_buffs:
		var def: Dictionary = entry["def"] as Dictionary
		var v: float = float(def.get(stat_key, 0.0)) * _lv_mult(int(entry["level"]))
		if v > best:
			best = v
	return minf(best, cap_pve)


func get_dmg_bonus(is_pvp: bool = false) -> float:
	return _stat_bonus("dmg", 0.28, is_pvp)

func get_spd_bonus(is_pvp: bool = false) -> float:
	return _stat_bonus("spd", 0.32, is_pvp)

func get_atk_spd_bonus(is_pvp: bool = false) -> float:
	return _stat_bonus("atk_spd", 0.24, is_pvp)

func get_cdr_bonus(is_pvp: bool = false) -> float:
	return _stat_bonus("cdr", 0.30, is_pvp)

func get_charge_spd_bonus(is_pvp: bool = false) -> float:
	return _stat_bonus("charge_spd", 0.28, is_pvp)

func get_lifesteal_bonus(is_pvp: bool = false) -> float:
	return _stat_bonus("lifesteal", 0.16, is_pvp)

func get_exp_bonus(is_pvp: bool = false) -> float:
	return _stat_bonus("exp", 0.54, is_pvp)

func get_crit_bonus(is_pvp: bool = false) -> float:
	return _stat_bonus("crit", 0.30, is_pvp)

func get_crit_dmg_bonus(is_pvp: bool = false) -> float:
	return _stat_bonus("crit_dmg", 0.24, is_pvp)

func get_dr_bonus(is_pvp: bool = false) -> float:
	return _stat_bonus("dr", 0.28, is_pvp)

func get_reflect_bonus(is_pvp: bool = false) -> float:
	return _stat_bonus("reflect", 0.18, is_pvp)

func get_mech_gauge_mult(is_pvp: bool = false) -> float:
	## Orange Mech Surge Buff: Lv.1 -> x2.0, Lv.2 -> x2.35, Lv.3 -> x2.70 (1.0x in PvP/GvG!)
	if is_pvp:
		return 1.0
	var best: float = 1.0
	for entry in active_buffs:
		var def: Dictionary = entry["def"] as Dictionary
		var mm: float = float(def.get("mech_mult", 1.0))
		if mm > 1.0:
			var lv: int = int(entry["level"])
			var eff: float = 2.70 if lv >= 3 else (2.35 if lv == 2 else mm)
			if eff > best:
				best = eff
	return best


static func get_buff_title_th(bdef: Dictionary) -> String:
	var nm: String = str(bdef.get("name_th", bdef.get("short_th", "บัพ")))
	var p_idx: int = nm.find("(")
	if p_idx > 0:
		return nm.substr(0, p_idx).strip_edges()
	return nm


static func format_buff_effect_th(bdef: Dictionary, lv: int) -> String:
	## Formats exact scaled bonus stats for Lv.1 / Lv.2 / Lv.3 for RO Hover Tooltip & Bottom-Left Log!
	var m: float = _lv_mult(lv)
	var parts: Array[String] = []
	if float(bdef.get("mech_mult", 1.0)) > 1.0:
		var mm_eff: float = 2.70 if lv >= 3 else (2.35 if lv == 2 else float(bdef["mech_mult"]))
		parts.append("เก็บเกจหุ่น [R] ไวขึ้น x%.2f" % mm_eff)
	if float(bdef.get("dmg", 0.0)) > 0.0:
		parts.append("ดาเมจโจมตี +%d%%" % int(round(float(bdef["dmg"]) * m * 100.0)))
	if float(bdef.get("spd", 0.0)) > 0.0:
		parts.append("วิ่งไว +%d%%" % int(round(float(bdef["spd"]) * m * 100.0)))
	if float(bdef.get("atk_spd", 0.0)) > 0.0:
		parts.append("ตีไว +%d%%" % int(round(float(bdef["atk_spd"]) * m * 100.0)))
	if float(bdef.get("cdr", 0.0)) > 0.0:
		parts.append("ลดคูลดาวน์ -%d%%" % int(round(float(bdef["cdr"]) * m * 100.0)))
	if float(bdef.get("charge_spd", 0.0)) > 0.0:
		parts.append("ชาร์จไว +%d%%" % int(round(float(bdef["charge_spd"]) * m * 100.0)))
	if float(bdef.get("lifesteal", 0.0)) > 0.0:
		parts.append("ดูดเลือด +%d%%" % int(round(float(bdef["lifesteal"]) * m * 100.0)))
	if float(bdef.get("shield_pct", 0.0)) > 0.0:
		parts.append("โล่ %d%% HP" % int(round(float(bdef["shield_pct"]) * m * 100.0)))
	if float(bdef.get("crit", 0.0)) > 0.0:
		parts.append("คริติคอล +%d%%" % int(round(float(bdef["crit"]) * m * 100.0)))
	if float(bdef.get("crit_dmg", 0.0)) > 0.0:
		parts.append("ดาเมจคริ +%d%%" % int(round(float(bdef["crit_dmg"]) * m * 100.0)))
	if float(bdef.get("dr", 0.0)) > 0.0:
		parts.append("ลดดาเมจ -%d%%" % int(round(float(bdef["dr"]) * m * 100.0)))
	if float(bdef.get("reflect", 0.0)) > 0.0:
		parts.append("สะท้อน %d%%" % int(round(float(bdef["reflect"]) * m * 100.0)))
	return " · ".join(parts) if not parts.is_empty() else str(bdef.get("name_th", "บัพต่อสู้"))


func get_display_buffs(is_pvp: bool = false) -> Array[Dictionary]:
	## Compact Right-Edge RO Vertical Buff Icon Column data (every active individual buff separately — ZERO combined ALL-BUFF icon!)
	var out: Array[Dictionary] = []
	if is_pvp:
		return out
	for entry in active_buffs:
		var d: Dictionary = entry["def"] as Dictionary
		var lv_i: int = int(entry["level"])
		out.append({
			"id": str(d["id"]), "icon": str(d.get("icon", "buff_overdrive")),
			"short_th": str(d.get("short_th", "บัฟ")),
			"title_th": get_buff_title_th(d),
			"effect_th": format_buff_effect_th(d, lv_i),
			"lv": lv_i, "sec": float(entry["time_left"]),
			"max_dur": float(entry.get("max_dur", CHEST_BUFF_DUR_SEC)),
			"col": d.get("col", Color(1.0, 0.84, 0.24)) as Color, "is_all": false,
		})
	return out


func get_aura_color() -> Color:
	if active_buffs.size() >= BUFFS.size():
		return Color(1.0, 0.90, 0.34)
	if active_buffs.is_empty():
		return Color(0, 0, 0, 0)
	var top_def: Dictionary = active_buffs[active_buffs.size() - 1]["def"] as Dictionary
	return top_def.get("col", Color(1.0, 0.84, 0.24)) as Color
