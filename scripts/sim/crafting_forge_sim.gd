class_name CraftingForgeSim
extends RefCounted
## Pure Server-Ready Inventory, 5-Slot Equipment, Crafting (+15% City Return), Pity Forge (+1..+10) & Evolution (T4+10 -> T5+10).
## Zero gear break / zero downgrade / unique `item_uid` / Favorite Lock / 100% Visible Gear Sync Packet!

const EquipReg := preload("res://scripts/data/equipment_registry.gd")

var silver: int = 12000
var materials: Dictionary = {
	"emerald_wood": 40,
	"steam_crystal": 40,
	"gold_scale": 40,
	"moon_talisman": 40,
	"weapon_stone": 24,
	"armor_stone": 24,
}

var _next_uid: int = 1001
var inventory: Array[Dictionary] = []
var equipped: Dictionary = {
	"weapon": {},
	"head": {},
	"chest": {},
	"boots": {},
	"pet": {},
}
var rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _init() -> void:
	rng.seed = 20261202
	_setup_starter_loadout()


func _make_item(slot: String, item_id: String, tier: int = 1, plus: int = 0) -> Dictionary:
	var uid: int = _next_uid
	_next_uid += 1
	return {
		"item_uid": "itm_%d" % uid,
		"slot": slot,
		"item_id": item_id,
		"tier": clampi(tier, 1, 6),
		"plus": clampi(plus, 0, 10),
		"pity": 0.0,
		"bond": 0,
		"locked": false,
	}


func _setup_starter_loadout() -> void:
	## Equal Fair Starter Standard: ALL characters start at Tier 1 +0 with their class 4-piece gear!
	inventory.clear()
	var w0: Dictionary = _make_item("weapon", "cutlass", 1, 0)
	var h0: Dictionary = _make_item("head", "ghost_hood", 1, 0)
	var c0: Dictionary = _make_item("chest", "pirate_coat", 1, 0)
	var b0: Dictionary = _make_item("boots", "captain_boots", 1, 0)
	var p0: Dictionary = _make_item("pet", "clockwork_parrot", 1, 0)
	equipped["weapon"] = w0
	equipped["head"] = h0
	equipped["chest"] = c0
	equipped["boots"] = b0
	equipped["pet"] = p0
	# Put all other class starter items (Tier 1 +0) & pets in bag for instant swapping in Combat Lab!
	for wid in ["harpoon", "steam_rifle", "brass_hammer", "tide_staff"]:
		inventory.append(_make_item("weapon", wid, 1, 0))
	for pid in ["gold_firefly", "mini_naga", "ghost_lantern"]:
		inventory.append(_make_item("pet", pid, 1, 0))
	inventory.append(_make_item("head", "captain_hat", 1, 0))
	inventory.append(_make_item("head", "steam_goggles", 1, 0))
	inventory.append(_make_item("head", "medic_tricorne", 1, 0))
	inventory.append(_make_item("head", "ironclad_helm", 1, 0))
	inventory.append(_make_item("chest", "brass_plate", 1, 0))
	inventory.append(_make_item("chest", "talisman_robe", 1, 0))
	inventory.append(_make_item("chest", "herbal_coat", 1, 0))
	inventory.append(_make_item("chest", "bastion_cuirass", 1, 0))
	inventory.append(_make_item("boots", "gear_boots", 1, 0))
	inventory.append(_make_item("boots", "wave_boots", 1, 0))
	inventory.append(_make_item("boots", "medic_stride_boots", 1, 0))
	inventory.append(_make_item("boots", "iron_anchor_boots", 1, 0))


func grant_lab_materials() -> void:
	silver += 25000
	for mk in materials.keys():
		materials[mk] = int(materials[mk]) + 60


func add_loot_drop(mat_id: String, qty: int, bonus_silver: int = 0) -> void:
	if materials.has(mat_id):
		materials[mat_id] = int(materials[mat_id]) + qty
	silver += bonus_silver


func toggle_lock(item: Dictionary) -> bool:
	if item.is_empty():
		return false
	item["locked"] = not bool(item.get("locked", false))
	return bool(item["locked"])


func equip_from_inventory(uid: String) -> Dictionary:
	for i in range(inventory.size()):
		var it: Dictionary = inventory[i]
		if str(it.get("item_uid", "")) == uid:
			var slot: String = str(it.get("slot", ""))
			if not equipped.has(slot):
				return {"ok": false, "msg": "ช่องสวมใส่ไม่ถูกต้อง"}
			var prev: Dictionary = equipped[slot]
			equipped[slot] = it
			inventory.remove_at(i)
			if not prev.is_empty():
				inventory.append(prev)
			return {"ok": true, "msg": "สวมใส่ %s แล้ว!" % EquipReg.format_item_name(it), "item": it}
	return {"ok": false, "msg": "ไม่พบไอเทมในกระเป๋า"}


func unequip_slot(slot: String) -> Dictionary:
	if not equipped.has(slot):
		return {"ok": false, "msg": "ช่องสวมใส่ไม่ถูกต้อง"}
	var prev: Dictionary = equipped[slot]
	if prev.is_empty():
		return {"ok": true, "msg": "ช่องนี้ถอดอยู่แล้ว"}
	inventory.append(prev)
	equipped[slot] = {}
	return {"ok": true, "msg": "ถอด %s ออกแล้ว!" % EquipReg.format_item_name(prev)}


func unequip_all() -> void:
	for s in ["weapon", "head", "chest", "boots", "pet"]:
		unequip_slot(s)


func quick_set_equipped_weapon(weapon_id: String, tier: int = -1, plus: int = -1) -> void:
	if equipped["weapon"].is_empty():
		equipped["weapon"] = _make_item("weapon", weapon_id, maxi(1, tier), maxi(0, plus))
		return
	var cur: Dictionary = equipped["weapon"]
	var t_use: int = clampi(tier if tier > 0 else int(cur.get("tier", 1)), 1, 6)
	var p_use: int = clampi(plus if plus >= 0 else int(cur.get("plus", 0)), 0, 10)
	cur["item_id"] = weapon_id
	cur["tier"] = t_use
	cur["plus"] = p_use


func quick_set_tier_and_plus(tier: int, plus: int) -> void:
	for s in ["weapon", "head", "chest", "boots"]:
		if not equipped[s].is_empty():
			equipped[s]["tier"] = clampi(tier, 1, 6)
			equipped[s]["plus"] = clampi(plus, 0, 10)


func craft_stone(stone_id: String) -> Dictionary:
	if stone_id == "weapon_stone":
		if int(materials["steam_crystal"]) < 2 or int(materials["moon_talisman"]) < 2 or silver < 100:
			var m1: String = str(EquipReg.MATS.get("steam_crystal", {}).get("name_th", "ผลึกแกนรูน"))
			var m2: String = str(EquipReg.MATS.get("moon_talisman", {}).get("name_th", "ตรารัตติกาล"))
			return {"ok": false, "msg": "ต้องการ %s ×2 + %s ×2 + 100 Silver" % [m1, m2]}
		materials["steam_crystal"] = int(materials["steam_crystal"]) - 2
		materials["moon_talisman"] = int(materials["moon_talisman"]) - 2
		silver -= 100
		materials["weapon_stone"] = int(materials["weapon_stone"]) + 1
		return {"ok": true, "msg": "คราฟ หินตีอาวุธ ×1 สำเร็จ!"}
	elif stone_id == "armor_stone":
		if int(materials["emerald_wood"]) < 2 or int(materials["gold_scale"]) < 2 or silver < 100:
			var m3: String = str(EquipReg.MATS.get("emerald_wood", {}).get("name_th", "ไม้โอ๊กต้องสาป"))
			var m4: String = str(EquipReg.MATS.get("gold_scale", {}).get("name_th", "โลหะเงินศักดิ์สิทธิ์"))
			return {"ok": false, "msg": "ต้องการ %s ×2 + %s ×2 + 100 Silver" % [m3, m4]}
		materials["emerald_wood"] = int(materials["emerald_wood"]) - 2
		materials["gold_scale"] = int(materials["gold_scale"]) - 2
		silver -= 100
		materials["armor_stone"] = int(materials["armor_stone"]) + 1
		return {"ok": true, "msg": "คราฟ หินตีเกราะ ×1 สำเร็จ!"}
	return {"ok": false, "msg": "ชนิดหินไม่ถูกต้อง"}


func craft_item(slot: String, item_id: String, tier: int, city_bonus: bool = true) -> Dictionary:
	if not (slot in ["weapon", "head", "chest", "boots"]):
		return {"ok": false, "msg": "ช่องสวมใส่ไม่รองรับการคราฟ"}
	var valid_map: Dictionary = EquipReg.get_weapons() if slot == "weapon" else (EquipReg.get_heads() if slot == "head" else (EquipReg.get_chests() if slot == "chest" else EquipReg.get_boots()))
	if not valid_map.has(item_id):
		return {"ok": false, "msg": "ไม่พบรหัสไอเทมที่ต้องการคราฟ"}
	tier = clampi(tier, 1, 6)
	var cost: Dictionary = EquipReg.get_craft_cost(slot, item_id, tier)
	var req_mats: Dictionary = cost["mats"]
	var req_silver: int = int(cost["silver"])
	if silver < req_silver:
		return {"ok": false, "msg": "Silver ไม่พอ (ต้องการ %d)" % req_silver}
	for mk in req_mats.keys():
		if int(materials.get(mk, 0)) < int(req_mats[mk]):
			var mname: String = str(EquipReg.MATS.get(mk, {}).get("name_th", mk))
			return {"ok": false, "msg": "%s ไม่พอ (ต้องการ %d)" % [mname, int(req_mats[mk])]}
	silver -= req_silver
	var returned_cnt: int = 0
	for mk in req_mats.keys():
		var spend: int = int(req_mats[mk])
		materials[mk] = int(materials[mk]) - spend
		if city_bonus:
			var ret: int = int(floor(float(spend) * 0.15 + 0.35))
			if ret > 0:
				materials[mk] = int(materials[mk]) + ret
				returned_cnt += ret
	var new_item: Dictionary = _make_item(slot, item_id, tier, 0)
	inventory.append(new_item)
	var bonus_txt: String = " (คืนวัตถุดิบเมือง +%d ชิ้น!)" % returned_cnt if returned_cnt > 0 else ""
	return {
		"ok": true, "item": new_item,
		"msg": "คราฟ %s สำเร็จ!%s" % [EquipReg.format_item_name(new_item), bonus_txt]
	}


func forge_item(item: Dictionary) -> Dictionary:
	# +1..+10 Pity Forge: NEVER breaks or downgrades!
	if item.is_empty():
		return {"ok": false, "msg": "ไม่พบไอเทม"}
	var slot: String = str(item.get("slot", ""))
	if slot == "pet":
		return {"ok": false, "msg": "สัตว์เลี้ยงบินไม่ต้องตีบวกครับ"}
	var cur_p: int = maxi(0, int(item.get("plus", 0)))
	if cur_p >= 10:
		return {"ok": false, "msg": "ตีบวกสูงสุด +10 แล้ว! สามารถกด 'อัปขั้น (Evolution)' ได้เลย"}
	var next_p: int = cur_p + 1
	var stone_id: String = "weapon_stone" if slot == "weapon" else "armor_stone"
	var stone_req: int = 1 if next_p <= 4 else (2 if next_p <= 7 else 3)
	var silver_req: int = 150 * next_p
	if int(materials.get(stone_id, 0)) < stone_req:
		var sname: String = str(EquipReg.MATS[stone_id]["name_th"])
		return {"ok": false, "msg": "%s ไม่พอ (ต้องการ %d ก้อน)" % [sname, stone_req]}
	if silver < silver_req:
		return {"ok": false, "msg": "Silver ไม่พอ (ต้องการ %d)" % silver_req}

	materials[stone_id] = int(materials[stone_id]) - stone_req
	silver -= silver_req

	var pity: float = float(item.get("pity", 0.0))
	var rate: float = EquipReg.FORGE_SUCCESS_RATES[next_p]
	var success: bool = (pity >= 1.0) or (rng.randf() <= rate)
	if success:
		item["plus"] = next_p
		item["pity"] = 0.0
		item["bond"] = int(item.get("bond", 0)) + 10
		return {"ok": true, "success": true, "msg": "✨ ตีบวกติด! ได้ %s (ของไม่แตก!)" % EquipReg.format_item_name(item)}
	else:
		var new_pity: float = minf(1.0, pity + EquipReg.FORGE_PITY_GAIN[next_p])
		item["pity"] = new_pity
		return {
			"ok": true, "success": false,
			"msg": "ไม่ติด (ของไม่ลดขั้น!) — สะสม Pity เป็น %d%%" % int(round(new_pity * 100.0))
		}


func evolve_item(item: Dictionary) -> Dictionary:
	# Evolution (T_n +10 -> T_{n+1} +10): Preserves +10 & Bond while consuming 1 base T_{n+1} +0 item from inventory!
	if item.is_empty():
		return {"ok": false, "msg": "ไม่พบไอเทม"}
	var cur_t: int = int(item.get("tier", 1))
	var cur_p: int = int(item.get("plus", 0))
	if cur_p < 10:
		return {"ok": false, "msg": "ต้องตีบวกถึง +10 ก่อนจึงจะอัปขั้นได้ครับ"}
	if cur_t >= 6:
		return {"ok": false, "msg": "อยู่ขั้นสูงสุด T6 +10 แล้วครับ!"}
	var next_t: int = cur_t + 1
	var slot: String = str(item.get("slot", ""))
	if slot == "pet" or not (slot in ["weapon", "head", "chest", "boots"]):
		return {"ok": false, "msg": "ไอเทมประเภทนี้ไม่สามารถอัปขั้นได้"}
	var iid: String = str(item["item_id"])
	var sacrifice_idx: int = -1
	for i in range(inventory.size()):
		var cand: Dictionary = inventory[i]
		if str(cand.get("slot", "")) == slot and str(cand.get("item_id", "")) == iid and int(cand.get("tier", 0)) == next_t and int(cand.get("plus", 0)) == 0 and not bool(cand.get("locked", false)):
			sacrifice_idx = i
			break
	if sacrifice_idx < 0:
		var def_n: String = str(EquipReg.get_item_def(slot, iid).get("name_th", iid))
		return {"ok": false, "msg": "ต้องมี T%d %s (+0 ไม่ล็อก) ในกระเป๋า 1 ชิ้นเพื่อใช้อัปขั้น!" % [next_t, def_n]}
	inventory.remove_at(sacrifice_idx)
	item["tier"] = next_t
	item["plus"] = 10
	item["pity"] = 0.0
	item["bond"] = int(item.get("bond", 0)) + 50
	return {"ok": true, "msg": "🔥 อัปขั้นสำเร็จ! กลายเป็น %s (รักษา +10 และ Bond 100%%!)" % EquipReg.format_item_name(item)}


func compute_hero_stats() -> Dictionary:
	var w_item: Dictionary = equipped["weapon"]
	var h_item: Dictionary = equipped["head"]
	var c_item: Dictionary = equipped["chest"]
	var b_item: Dictionary = equipped["boots"]
	var p_item: Dictionary = equipped["pet"]

	var has_w: bool = not w_item.is_empty() and not str(w_item.get("item_id", "")).is_empty()
	var has_h: bool = not h_item.is_empty() and not str(h_item.get("item_id", "")).is_empty()
	var has_c: bool = not c_item.is_empty() and not str(c_item.get("item_id", "")).is_empty()
	var has_b: bool = not b_item.is_empty() and not str(b_item.get("item_id", "")).is_empty()
	var has_p: bool = not p_item.is_empty() and not str(p_item.get("item_id", "")).is_empty()

	var bare_w: Dictionary = {
		"id": "", "slot": "weapon", "name_th": "มือเปล่า", "family": "Unarmed",
		"base_dmg": 38, "atk_cd": 0.78, "atk_range": 1.60, "is_ranged": false, "stand_time": 0.10,
		"bonus_hp": 0, "bonus_armor": 0, "move_bonus": 0.10, "color": Color(0.92, 0.84, 0.72), "accent": Color(1.0, 0.92, 0.72),
		"skills": [],
	}
	var empty_slot: Dictionary = {"id": "", "name_th": "ไม่ได้ใส่", "bonus_hp": 0, "bonus_armor": 0, "dmg_mult_mod": 1.0, "move_bonus": 0.0, "bonus_crit": 0.0, "bonus_od": 1.0, "skill": {}}

	var w_def: Dictionary = EquipReg.get_item_def("weapon", str(w_item["item_id"])) if has_w else bare_w
	var h_def: Dictionary = EquipReg.get_item_def("head", str(h_item["item_id"])) if has_h else empty_slot
	var c_def: Dictionary = EquipReg.get_item_def("chest", str(c_item["item_id"])) if has_c else empty_slot
	var b_def: Dictionary = EquipReg.get_item_def("boots", str(b_item["item_id"])) if has_b else empty_slot
	var p_def: Dictionary = EquipReg.get_item_def("pet", str(p_item["item_id"])) if has_p else empty_slot

	var w_m: float = EquipReg.calc_stat_mult(int(w_item.get("tier", 1)), int(w_item.get("plus", 0))) if has_w else 1.0
	var h_m: float = EquipReg.calc_stat_mult(int(h_item.get("tier", 1)), int(h_item.get("plus", 0))) if has_h else 1.0
	var c_m: float = EquipReg.calc_stat_mult(int(c_item.get("tier", 1)), int(c_item.get("plus", 0))) if has_c else 1.0
	var b_m: float = EquipReg.calc_stat_mult(int(b_item.get("tier", 1)), int(b_item.get("plus", 0))) if has_b else 1.0
	var w_am: float = EquipReg.calc_armor_mult(int(w_item.get("tier", 1)), int(w_item.get("plus", 0))) if has_w else 1.0
	var h_am: float = EquipReg.calc_armor_mult(int(h_item.get("tier", 1)), int(h_item.get("plus", 0))) if has_h else 1.0
	var c_am: float = EquipReg.calc_armor_mult(int(c_item.get("tier", 1)), int(c_item.get("plus", 0))) if has_c else 1.0
	var b_am: float = EquipReg.calc_armor_mult(int(b_item.get("tier", 1)), int(b_item.get("plus", 0))) if has_b else 1.0

	var raw_hp: float = (
		520.0
		+ float(w_def.get("bonus_hp", 0)) * w_m
		+ float(h_def.get("bonus_hp", 0)) * h_m
		+ float(c_def.get("bonus_hp", 0)) * c_m
		+ float(b_def.get("bonus_hp", 0)) * b_m
	)
	var max_hp: int = maxi(1, int(round(raw_hp * EquipReg.GLOBAL_STAT_SCALE)))
	# Exact 1:1 parity with EquipmentRegistry.compute_loadout_stats (Unified x0.35 Scale + Anti-Ranged-Tank Rule!)
	var cid_s: String = str(c_item.get("item_id", "")) if has_c else ""
	var ranged_tank_pen: float = 0.80 if (bool(w_def.get("is_ranged", false)) and cid_s in ["bastion_cuirass", "brass_plate"]) else 1.0
	var ranged_plate_spd: float = 0.92 if (bool(w_def.get("is_ranged", false)) and cid_s in ["bastion_cuirass", "brass_plate"]) else 1.0
	var dmg: float = float(w_def.get("base_dmg", 38)) * w_m * float(c_def.get("dmg_mult_mod", 1.0)) * ranged_tank_pen * EquipReg.GLOBAL_STAT_SCALE
	var armor: float = (
		float(w_def.get("bonus_armor", 0)) * w_am
		+ float(h_def.get("bonus_armor", 0)) * h_am
		+ float(c_def.get("bonus_armor", 0)) * c_am
		+ float(b_def.get("bonus_armor", 0)) * b_am
	)
	var move_spd: float = (1.62 + float(w_def.get("move_bonus", 0.0)) * 0.65 + float(b_def.get("move_bonus", 0.0)) * 0.65) * ranged_plate_spd
	var crit_chance: float = 0.12 + float(p_def.get("bonus_crit", 0.0))
	var ip_sum: int = (EquipReg.calc_item_ip(w_item) if has_w else 0) + (EquipReg.calc_item_ip(h_item) if has_h else 0) + (EquipReg.calc_item_ip(c_item) if has_c else 0) + (EquipReg.calc_item_ip(b_item) if has_b else 0)
	var avg_ip: int = int(round(float(ip_sum) / 4.0))

	return {
		"max_hp": max_hp,
		"dmg": dmg,
		"armor": armor,
		"move_spd": move_spd,
		"atk_cd": float(w_def.get("atk_cd", 0.78)),
		"atk_range": float(w_def.get("atk_range", 1.60)),
		"is_ranged": bool(w_def.get("is_ranged", false)),
		"stand_time": float(w_def.get("stand_time", 0.10)),
		"crit_chance": crit_chance,
		"od_mult": float(p_def.get("bonus_od", 1.0)),
		"ip": avg_ip,
		"weapon_plus": int(w_item.get("plus", 0)) if has_w else 0,
		"weapon_tier": int(w_item.get("tier", 1)) if has_w else 0,
		"weapon_def": w_def,
		"head_def": h_def,
		"chest_def": c_def,
		"boots_def": b_def,
		"pet_def": p_def,
	}


func get_visual_loadout_packet(walk_style_id: String = "captain_swagger") -> Dictionary:
	# Tiny ~20-byte-equivalent online sync packet -> 100% Visible Equipped/Unequipped Gear for all remote players!
	return {
		"weapon_id": str(equipped["weapon"].get("item_id", "")),
		"weapon_tier": int(equipped["weapon"].get("tier", 1)) if not equipped["weapon"].is_empty() else 0,
		"weapon_plus": int(equipped["weapon"].get("plus", 0)) if not equipped["weapon"].is_empty() else 0,
		"head_id": str(equipped["head"].get("item_id", "")),
		"chest_id": str(equipped["chest"].get("item_id", "")),
		"boots_id": str(equipped["boots"].get("item_id", "")),
		"pet_id": str(equipped["pet"].get("item_id", "")),
		"walk_style": walk_style_id,
	}
