class_name ProgressionDropData
extends RefCounted
## Single-Source-of-Truth Balance Registry for Leveling Curve (Lv.1-55),
## Anti-Inflation Drop Rates, 1-Slot Box Rule, Auto-Buff Boxes + Overflow Cascade,
## Tight Pickup Radii & Zero-P2W Flat +1s/Piece Costumes!
## Synced 1:1 with `docs/PROGRESSION_DROP_COSTUME_BALANCE.md`.

const RouletteSim := preload("res://scripts/sim/roulette_buff_sim.gd")
const MAX_LEVEL: int = 55
const DIRECT_PICKUP_RADIUS: float = 1.65
const PET_LOOT_RADIUS: float = 2.35       # Tight polite radius so players see what dropped first!
const PET_PICKUP_DELAY_SEC: float = 1.65  # Pet waits 1.65s after drop so player can clearly read every item!
const PET_SWOOP_SPEED: float = 4.2        # Gentle visible glide (tiles/sec) instead of instant teleport vacuum!
const SLOT_BOX_GROUND_TTL: float = 45.0
const PARTY_EXP_SHARE_RADIUS: float = 35.0
const PARTY_EXP_BONUS_PER_ALLY: float = 0.08 # Up to +32% for 5-man party!
const GREY_MOB_LEVEL_DIFF: int = 10
const GREY_MOB_EXP_MULT: float = 0.30
const GREY_MOB_BOX_MULT: float = 0.15

const BUFF_BASE_CAP_SEC: float = 180.0 # Stack up to 3 min (+3s per costume piece on cap)

const AUTO_BUFF_DEFS: Dictionary = {
	"buff_exp": {
		"id": "buff_exp", "name_th": "EXP +35%", "short_th": "EXP +35%",
		"base_dur": 60.0, "exp_mult": 0.35, "col": Color(0.32, 0.98, 0.48),
		"overflow_next": "buff_haste",
	},
	"buff_haste": {
		"id": "buff_haste", "name_th": "ไอน้ำวิ่งไว +20%", "short_th": "วิ่งไว +20%",
		"base_dur": 35.0, "spd_mult": 0.20, "heal_pct": 0.25, "col": Color(0.30, 0.92, 1.0),
		"overflow_next": "buff_exp",
	},
}

# 6 Zero-P2W Costume Slots — EVERY piece gives flat +1s Buff Duration (0 ATK/HP/DEF!)
const COSTUME_PIECES: Array[Dictionary] = [
	{"slot": "cos_hat", "name_th": "หมวกกัปตันแฟชั่น", "bonus_sec": 1.0},
	{"slot": "cos_face", "name_th": "แว่นตาทองเหลือง", "bonus_sec": 1.0},
	{"slot": "cos_body", "name_th": "ชุดคลุมโจรสลัดอ่าวทอง", "bonus_sec": 1.0},
	{"slot": "cos_back", "name_th": "ผ้าคลุมเฟืองไอน้ำ", "bonus_sec": 1.0},
	{"slot": "cos_weapon", "name_th": "สกินอาวุธประกายมรกต", "bonus_sec": 1.0},
	{"slot": "cos_pet", "name_th": "หมวกจิ๋วสัตว์เลี้ยง", "bonus_sec": 1.0},
]

# Balanced Drop Rates by Monster Category (SLOT-BOX ONLY! ZERO separate ground buff drops, ZERO Drop-Rate Buff!)
const DROP_RATES: Dictionary = {
	"normal": {
		"mat_chance": 0.36, "mat_min": 1, "mat_max": 2,
		"stone_chance": 0.07, "stone_min": 1, "stone_max": 1,
		"slot_box_chance": 0.12,
		"jackpot_orb_chance": 0.008,
		"buff_exp_chance": 0.0,
		"buff_haste_chance": 0.0,
		"silver_base": 6, "silver_per_lv": 1.8,
	},
	"elite": {
		"mat_chance": 1.00, "mat_min": 3, "mat_max": 5,
		"stone_chance": 0.45, "stone_min": 1, "stone_max": 2,
		"slot_box_chance": 0.55,
		"jackpot_orb_chance": 0.025,
		"buff_exp_chance": 0.0,
		"buff_haste_chance": 0.0,
		"silver_base": 45, "silver_per_lv": 4.5,
	},
	"boss": {
		"mat_chance": 1.00, "mat_min": 8, "mat_max": 14,
		"stone_chance": 1.00, "stone_min": 2, "stone_max": 4,
		"slot_box_chance": 1.00,
		"jackpot_orb_chance": 0.060,
		"buff_exp_chance": 0.0,
		"buff_haste_chance": 0.0,
		"silver_base": 220, "silver_per_lv": 10.0,
	},
}


static func exp_needed_for_level(lv: int) -> int:
	var c_lv: int = clampi(lv, 1, MAX_LEVEL)
	return maxi(100, int(round(120.0 * pow(float(c_lv), 1.78))))


static func monster_base_exp(cat: String, mob_lv: int, enchant_mult: float = 1.0) -> int:
	var lv: float = float(maxi(1, mob_lv))
	var base: float = 28.0 + lv * 11.5 + pow(lv, 1.38) * 1.4
	if cat == "elite":
		base *= 4.8
	elif cat == "boss":
		base *= 16.5
	return maxi(15, int(round(base * maxf(1.0, enchant_mult))))


static func is_grey_mob(player_lv: int, mob_lv: int) -> bool:
	return (player_lv - mob_lv) >= GREY_MOB_LEVEL_DIFF


static func get_costume_bonus_sec(equipped_count: int) -> float:
	return float(clampi(equipped_count, 0, COSTUME_PIECES.size())) * 1.0


static func get_buff_cap_sec(equipped_costumes: int) -> float:
	return BUFF_BASE_CAP_SEC + get_costume_bonus_sec(equipped_costumes) * 3.0


static func biome_to_regional_mat(biome_id: int) -> String:
	match biome_id:
		0, 1: return "emerald_wood"
		2, 4: return "steam_crystal"
		3, 8: return "gold_scale"
		5, 6, 7: return "moon_talisman"
		_: return "emerald_wood"


static func biome_to_stone(biome_id: int) -> String:
	# Per AGENTS.md: East/West -> Weapon Stone, North/South -> Armor Stone
	if biome_id in [2, 4, 5, 6, 7]:
		return "weapon_stone"
	return "armor_stone"


static func roll_monster_drops(
	rng: RandomNumberGenerator,
	cat: String,
	biome_id: int,
	mob_lv: int,
	player_lv: int,
	enchant_mult: float,
	drop_buff_active: bool
) -> Array[Dictionary]:
	## Returns balanced list of drop dicts: {kind, mat_id, qty, silver, buff_id, col, name_th}
	## IMPORTANT Anti-Inflation Rule: `drop_buff_active` (+25%) ONLY boosts mats & stones, NEVER Buff Boxes!
	var rates: Dictionary = DROP_RATES.get(cat, DROP_RATES["normal"])
	var out: Array[Dictionary] = []
	var grey: bool = is_grey_mob(player_lv, mob_lv)
	var grey_mat_m: float = 0.35 if grey else 1.0
	var drop_buff_m: float = 1.25 if drop_buff_active else 1.0
	var mat_mult: float = maxf(1.0, enchant_mult * 0.85) * drop_buff_m * grey_mat_m
	var box_mult: float = (GREY_MOB_BOX_MULT if grey else 1.0) * (1.0 + (enchant_mult - 1.0) * 0.45)

	# 1. Silver + Regional Material Drop
	var silver_amt: int = maxi(2, int(round((float(rates["silver_base"]) + float(mob_lv) * float(rates["silver_per_lv"])) * (0.45 if grey else 1.0) * maxf(1.0, enchant_mult * 0.75))))
	var mat_ch: float = minf(1.0, float(rates["mat_chance"]) * mat_mult)
	if rng.randf() <= mat_ch:
		var mid: String = biome_to_regional_mat(biome_id)
		var q_min: int = int(rates["mat_min"])
		var q_max: int = int(rates["mat_max"])
		var qty: int = rng.randi_range(q_min, q_max)
		if enchant_mult >= 2.0:
			qty = int(round(float(qty) * (1.0 + (enchant_mult - 1.0) * 0.4)))
		out.append({
			"kind": "material", "mat_id": mid, "qty": maxi(1, qty), "silver": silver_amt,
			"buff_id": "", "col": Color(0.96, 0.86, 0.36),
		})
	else:
		# Small Silver pouch only
		out.append({
			"kind": "silver", "mat_id": "", "qty": 0, "silver": silver_amt,
			"buff_id": "", "col": Color(0.98, 0.88, 0.42),
		})

	# 2. Weapon / Armor Forge Stone
	var st_ch: float = minf(1.0, float(rates["stone_chance"]) * mat_mult)
	if rng.randf() <= st_ch:
		var sid: String = biome_to_stone(biome_id)
		var sqty: int = rng.randi_range(int(rates["stone_min"]), int(rates["stone_max"]))
		out.append({
			"kind": "material", "mat_id": sid, "qty": maxi(1, sqty), "silver": 0,
			"buff_id": "", "col": Color(0.42, 0.94, 0.84) if sid == "armor_stone" else Color(1.0, 0.58, 0.24),
		})

	# 3. Normal Multicolor Buff Orb + Ultra-Rare ALL-BUFF JACKPOT Orb (0.8% Normal / 2.5% Elite / 6% Boss!)
	if rng.randf() <= minf(0.18, float(rates.get("jackpot_orb_chance", 0.008)) * (GREY_MOB_BOX_MULT if grey else 1.0)):
		out.append({
			"kind": "slot_box_jackpot", "mat_id": "", "qty": 1, "silver": 0,
			"buff_id": "buff_jackpot_all", "col": Color(1.0, 0.94, 0.38),
		})
	elif rng.randf() <= minf(1.0, float(rates["slot_box_chance"]) * box_mult):
		var b_pick: Dictionary = RouletteSim.roll_weighted_buff_static(rng)
		out.append({
			"kind": "slot_box", "mat_id": "", "qty": 1, "silver": 0,
			"buff_id": str(b_pick["id"]), "col": b_pick.get("col", Color(1.0, 0.84, 0.18)) as Color,
		})

	return out
