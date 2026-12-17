class_name EquipmentMasteryData
extends RefCounted
## IRON CRYPT — Equipment Mastery & Branch Specialization System (ALL 5 Slots: Weapon, Head, Chest, Boots, Pet!)
## - Use-what-you-wear: ALL 5 equipped pieces gain Mastery XP together on kills, bosses & 5-Wave Gauntlet clears!
## - M.Lv 1..5: Balanced general growth ("บวกกลางๆ")
## - M.Lv 6..10: Unlock free Branch Specialization — สาย A (Offense/Burst/Speed) vs สาย B (Tank/CDR/Control)!
## - PvE Only (100% zeroed in equalized PvP for fair competitive balance!)

const MAX_MASTERY_LV: int = 10
const BRANCH_UNLOCK_LV: int = 6

const XP_CURVE: Array[int] = [
	0,     # M.Lv 1 -> 2 uses index 1
	80,    # 1 -> 2
	140,   # 2 -> 3
	220,   # 3 -> 4
	320,   # 4 -> 5
	450,   # 5 -> 6 (Branch Awakening!)
	600,   # 6 -> 7
	800,   # 7 -> 8
	1050,  # 8 -> 9
	1350,  # 9 -> 10
]

const SLOT_ORDER: Array[String] = ["weapon", "head", "chest", "boots", "pet"]

const SLOT_LABELS_TH: Dictionary = {
	"weapon": "อาวุธหลัก",
	"head": "หมวก",
	"chest": "ชุดเกราะ",
	"boots": "รองเท้า",
	"pet": "สัตว์เลี้ยง",
}

const BRANCH_DEFS: Dictionary = {
	"weapon": {
		"A": {
			"name_th": "สาย A · จอมสังหาร",
			"tag_th": "รุกฆาต / คริแรง",
			"col": Color(0.98, 0.34, 0.38),
			"base": {"crit_add": 0.04, "dmg_pct": 0.05},
			"per_lv": {"crit_add": 0.015, "dmg_pct": 0.015},
		},
		"B": {
			"name_th": "สาย B · ปรมาจารย์หุ่นรูน",
			"tag_th": "ลด CD / เร่งเกจหุ่น",
			"col": Color(0.28, 0.88, 1.00),
			"base": {"cdr_add": 0.05, "mech_gain_pct": 0.10},
			"per_lv": {"cdr_add": 0.01, "mech_gain_pct": 0.035},
		},
	},
	"head": {
		"A": {
			"name_th": "สาย A · เนตรคมคริติคอล",
			"tag_th": "คริ+ / ดาเมจ+",
			"col": Color(1.00, 0.56, 0.24),
			"base": {"crit_add": 0.035, "dmg_pct": 0.035},
			"per_lv": {"crit_add": 0.01, "dmg_pct": 0.012},
		},
		"B": {
			"name_th": "สาย B · ปราการจิตมั่นคง",
			"tag_th": "เกราะ+ / ลด CD",
			"col": Color(0.32, 0.94, 0.72),
			"base": {"hp_pct": 0.04, "armor_add": 4.0, "cdr_add": 0.02},
			"per_lv": {"hp_pct": 0.012, "armor_add": 1.5, "cdr_add": 0.01},
		},
	},
	"chest": {
		"A": {
			"name_th": "สาย A · เกราะคลั่งรุกฆาต",
			"tag_th": "ดาเมจ+ / ตีไว+",
			"col": Color(0.96, 0.30, 0.48),
			"base": {"dmg_pct": 0.04, "aspd_pct": 0.04},
			"per_lv": {"dmg_pct": 0.015, "aspd_pct": 0.015},
		},
		"B": {
			"name_th": "สาย B · ปราการเหล็กไหล",
			"tag_th": "เลือด++ / เกราะ++",
			"col": Color(0.96, 0.78, 0.28),
			"base": {"hp_pct": 0.06, "armor_add": 7.0},
			"per_lv": {"hp_pct": 0.018, "armor_add": 3.0},
		},
	},
	"boots": {
		"A": {
			"name_th": "สาย A · ก้าวลมสังหาร",
			"tag_th": "วิ่งไว+ / ตีไว+",
			"col": Color(0.36, 0.96, 0.92),
			"base": {"move_pct": 0.04, "aspd_pct": 0.045},
			"per_lv": {"move_pct": 0.015, "aspd_pct": 0.015},
		},
		"B": {
			"name_th": "สาย B · ฝีเท้าไร้เงา",
			"tag_th": "ลด CD+ / เลือด+",
			"col": Color(0.72, 0.46, 1.00),
			"base": {"cdr_add": 0.03, "hp_pct": 0.04},
			"per_lv": {"cdr_add": 0.01, "hp_pct": 0.012},
		},
	},
	"pet": {
		"A": {
			"name_th": "สาย A · จิตวิญญาณเร่งหุ่น",
			"tag_th": "เกจหุ่น++ / คริ+",
			"col": Color(1.00, 0.74, 0.24),
			"base": {"mech_gain_pct": 0.12, "crit_add": 0.03},
			"per_lv": {"mech_gain_pct": 0.035, "crit_add": 0.01},
		},
		"B": {
			"name_th": "สาย B · ภูตคุ้มครองนิรันดร์",
			"tag_th": "เลือด+ / หุ่นนาน+",
			"col": Color(0.34, 0.96, 0.64),
			"base": {"hp_pct": 0.045, "mech_dur_pct": 0.06},
			"per_lv": {"hp_pct": 0.015, "mech_dur_pct": 0.02},
		},
	},
}


static func make_key(slot: String, item_id: String) -> String:
	return "%s:%s" % [slot, item_id]


static func xp_for_next_lv(cur_lv: int) -> int:
	if cur_lv >= MAX_MASTERY_LV:
		return 0
	var idx: int = clampi(cur_lv, 1, XP_CURVE.size() - 1)
	return XP_CURVE[idx]


static func get_entry(mastery_map: Dictionary, slot: String, item_id: String) -> Dictionary:
	var k: String = make_key(slot, item_id)
	if mastery_map.has(k) and mastery_map[k] is Dictionary:
		var raw: Dictionary = mastery_map[k] as Dictionary
		var lv: int = clampi(int(raw.get("lv", 1)), 1, MAX_MASTERY_LV)
		var xp: int = maxi(0, int(raw.get("xp", 0)))
		var br: String = str(raw.get("branch", ""))
		if not (br in ["A", "B"]) or lv < BRANCH_UNLOCK_LV:
			br = ""
		return {"lv": lv, "xp": xp, "branch": br}
	return {"lv": 1, "xp": 0, "branch": ""}


static func sanitize_map(raw_map: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for k in raw_map.keys():
		var ks: String = str(k)
		var parts: PackedStringArray = ks.split(":")
		if parts.size() != 2 or not (parts[0] in SLOT_ORDER):
			continue
		if raw_map[k] is Dictionary:
			var r: Dictionary = raw_map[k] as Dictionary
			var lv: int = clampi(int(r.get("lv", 1)), 1, MAX_MASTERY_LV)
			var xp: int = maxi(0, int(r.get("xp", 0)))
			var br: String = str(r.get("branch", ""))
			if not (br in ["A", "B"]) or lv < BRANCH_UNLOCK_LV:
				br = ""
			out[ks] = {"lv": lv, "xp": xp, "branch": br}
	return out


static func get_slot_max_lv(mastery_map: Dictionary, slot: String) -> int:
	var best_lv: int = 1
	var pfx: String = slot + ":"
	for k in mastery_map.keys():
		if str(k).begins_with(pfx) and mastery_map[k] is Dictionary:
			best_lv = maxi(best_lv, clampi(int((mastery_map[k] as Dictionary).get("lv", 1)), 1, MAX_MASTERY_LV))
	return best_lv


static func add_xp(mastery_map: Dictionary, slot: String, item_id: String, amt: int) -> Dictionary:
	## Adds Mastery XP with fair 3x Catch-Up ONLY for levels strictly below the slot's highest M.Lv (zero leapfrog exploit!).
	var ent: Dictionary = get_entry(mastery_map, slot, item_id)
	var lv: int = int(ent["lv"])
	var xp: int = int(ent["xp"])
	var br: String = str(ent["branch"])
	if amt <= 0 or lv >= MAX_MASTERY_LV:
		return {"leveled_up": false, "new_lv": lv, "unlocked_branch": false, "catchup": false}
	var slot_max_lv: int = get_slot_max_lv(mastery_map, slot)
	var is_catchup: bool = lv < slot_max_lv
	var old_lv: int = lv
	var rem_raw: int = amt
	while rem_raw > 0 and lv < MAX_MASTERY_LV:
		var mult: int = 3 if lv < slot_max_lv else 1
		var need: int = xp_for_next_lv(lv)
		var xp_left_for_lv: int = maxi(1, need - xp)
		var raw_to_lv: int = int(ceil(float(xp_left_for_lv) / float(mult)))
		if rem_raw >= raw_to_lv:
			rem_raw -= raw_to_lv
			xp = 0
			lv += 1
		else:
			xp += rem_raw * mult
			rem_raw = 0
	if lv >= MAX_MASTERY_LV:
		xp = 0
	mastery_map[make_key(slot, item_id)] = {"lv": lv, "xp": xp, "branch": br}
	return {
		"leveled_up": lv > old_lv,
		"new_lv": lv,
		"unlocked_branch": (old_lv < BRANCH_UNLOCK_LV and lv >= BRANCH_UNLOCK_LV),
		"catchup": is_catchup,
	}


static func compute_item_bonuses(slot: String, entry: Dictionary) -> Dictionary:
	## Computes both M.Lv 1..10 general bonuses and M.Lv 6+ chosen Branch (A/B) bonuses for a single item!
	var b := {
		"dmg_pct": 0.0, "hp_pct": 0.0, "armor_add": 0.0, "aspd_pct": 0.0,
		"move_pct": 0.0, "crit_add": 0.0, "cdr_add": 0.0,
		"mech_gain_pct": 0.0, "mech_dur_pct": 0.0,
	}
	var lv: int = clampi(int(entry.get("lv", 1)), 1, MAX_MASTERY_LV)
	var g: float = float(lv - 1)
	# 1. General balanced bonuses ("บวกกลางๆ") from M.Lv 2..10
	match slot:
		"weapon":
			b["dmg_pct"] += g * 0.012
			b["aspd_pct"] += g * 0.005
		"head":
			b["hp_pct"] += g * 0.009
			b["crit_add"] += g * 0.004
		"chest":
			b["hp_pct"] += g * 0.011
			b["armor_add"] += g * 1.0
		"boots":
			b["move_pct"] += g * 0.007
			b["hp_pct"] += g * 0.007
		"pet":
			b["mech_gain_pct"] += g * 0.014
			b["dmg_pct"] += g * 0.006

	# 2. Branch specialization bonuses unlocked at M.Lv 6+ (scales further through M.Lv 10!)
	var br: String = str(entry.get("branch", ""))
	if lv >= BRANCH_UNLOCK_LV and br in ["A", "B"] and BRANCH_DEFS.has(slot):
		var bdef: Dictionary = (BRANCH_DEFS[slot] as Dictionary)[br] as Dictionary
		var extra_lv: float = float(lv - BRANCH_UNLOCK_LV) # 0 at Lv.6 .. 4 at Lv.10
		var base_d: Dictionary = bdef["base"] as Dictionary
		var per_d: Dictionary = bdef["per_lv"] as Dictionary
		for sk in base_d.keys():
			b[sk] = float(b.get(sk, 0.0)) + float(base_d[sk]) + float(per_d.get(sk, 0.0)) * extra_lv
	return b


static func compute_loadout_totals(mastery_map: Dictionary, equipped_gear: Dictionary) -> Dictionary:
	var tot := {
		"dmg_pct": 0.0, "hp_pct": 0.0, "armor_add": 0.0, "aspd_pct": 0.0,
		"move_pct": 0.0, "crit_add": 0.0, "cdr_add": 0.0,
		"mech_gain_pct": 0.0, "mech_dur_pct": 0.0,
		"pending_branches": 0,
	}
	for sl in SLOT_ORDER:
		var iid: String = str(equipped_gear.get(sl, ""))
		if iid.is_empty():
			continue
		var ent: Dictionary = get_entry(mastery_map, sl, iid)
		if int(ent["lv"]) >= BRANCH_UNLOCK_LV and str(ent["branch"]).is_empty():
			tot["pending_branches"] = int(tot["pending_branches"]) + 1
		var ib: Dictionary = compute_item_bonuses(sl, ent)
		for k in ["dmg_pct", "hp_pct", "armor_add", "aspd_pct", "move_pct", "crit_add", "cdr_add", "mech_gain_pct", "mech_dur_pct"]:
			tot[k] = float(tot[k]) + float(ib[k])
	# Fair PvE caps so maxed M.Lv 10 feels awesome without breaking game math!
	tot["hp_pct"] = minf(0.45, float(tot["hp_pct"]))
	tot["dmg_pct"] = minf(0.40, float(tot["dmg_pct"]))
	tot["crit_add"] = minf(0.25, float(tot["crit_add"]))
	tot["cdr_add"] = minf(0.22, float(tot["cdr_add"]))
	tot["move_pct"] = minf(0.20, float(tot["move_pct"]))
	return tot


static func format_bonus_short_th(b: Dictionary) -> String:
	var parts: PackedStringArray = []
	if float(b.get("dmg_pct", 0.0)) > 0.001:
		parts.append("ดาเมจ +%.1f%%" % (float(b["dmg_pct"]) * 100.0))
	if float(b.get("hp_pct", 0.0)) > 0.001:
		parts.append("HP +%.1f%%" % (float(b["hp_pct"]) * 100.0))
	if float(b.get("armor_add", 0.0)) > 0.05:
		parts.append("เกราะ +%.0f" % float(b["armor_add"]))
	if float(b.get("crit_add", 0.0)) > 0.001:
		parts.append("คริ +%.1f%%" % (float(b["crit_add"]) * 100.0))
	if float(b.get("aspd_pct", 0.0)) > 0.001:
		parts.append("ตีไว +%.1f%%" % (float(b["aspd_pct"]) * 100.0))
	if float(b.get("move_pct", 0.0)) > 0.001:
		parts.append("วิ่งไว +%.1f%%" % (float(b["move_pct"]) * 100.0))
	if float(b.get("cdr_add", 0.0)) > 0.001:
		parts.append("ลด CD -%.1f%%" % (float(b["cdr_add"]) * 100.0))
	if float(b.get("mech_gain_pct", 0.0)) > 0.001:
		parts.append("เกจหุ่น +%.0f%%" % (float(b["mech_gain_pct"]) * 100.0))
	if float(b.get("mech_dur_pct", 0.0)) > 0.001:
		parts.append("หุ่นนาน +%.0f%%" % (float(b["mech_dur_pct"]) * 100.0))
	return " · ".join(parts) if not parts.is_empty() else "ยังไม่มีโบนัส (ล่ามอนเพื่อสะสม M.Lv!)"


static func format_branch_preview_th(slot: String, branch: String, cur_lv: int) -> String:
	if not BRANCH_DEFS.has(slot) or not (branch in ["A", "B"]):
		return ""
	var bdef: Dictionary = (BRANCH_DEFS[slot] as Dictionary)[branch] as Dictionary
	var extra_lv: float = float(maxi(0, cur_lv - BRANCH_UNLOCK_LV))
	var base_d: Dictionary = bdef["base"] as Dictionary
	var per_d: Dictionary = bdef["per_lv"] as Dictionary
	var tmp: Dictionary = {}
	for sk in base_d.keys():
		tmp[sk] = float(base_d[sk]) + float(per_d.get(sk, 0.0)) * extra_lv
	return format_bonus_short_th(tmp)
