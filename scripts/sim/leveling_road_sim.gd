class_name LevelingRoadSim
extends RefCounted
## Modular Long-Road Leveling Gauntlet (132x18 Corridor — ALL 32 Monsters from Lv.1 to Lv.55 Bosses!).
## Implements:
## - 7 Continuous Zones + Safe Campfires between zones + 1-Click Zone Warps
## - Real Player Level (1->55), EXP Bar, Level-Up Pillar + Full Heal + Soft Stats
## - 1-Hold Slot Box (`0/1`, press [G] to spin!) + Auto-Use Ground Buff Boxes (EXP/Drop/Haste)
## - Stackable Buff Timers + Buff Overflow Cascade (Full Buff -> Redirects to Next Buff -> HP/OD/EXP!)
## - Zero-P2W Flat +1s/Piece Costume Tester (0..6 pieces) + Monster Codex Tracker (X/32)!

const MonsterReg := preload("res://scripts/data/monster_registry.gd")
const DropData := preload("res://scripts/data/progression_drop_data.gd")

const ROAD_W: float = 160.0
const ROAD_H: float = 18.0

const ZONES: Array[Dictionary] = [
	{"idx": 0, "name_th": "โซน 1: ชานเมือง (Lv.1–12)", "short_th": "Lv.1 ชานเมือง", "x0": 2.0, "x1": 20.0, "camp_x": 4.2, "col": Color(0.32, 0.88, 0.44), "hint_th": "โซโล่สบาย", "ids": ["leaf_slime", "marsh_spirit_frog", "tusk_boar", "blade_mantis"], "per_id": 2},
	{"idx": 1, "name_th": "โซน 2: ป่ามรกตเหนือ (Lv.13–34)", "short_th": "Lv.13 ป่ามรกต", "x0": 20.0, "x1": 38.0, "camp_x": 21.2, "col": Color(0.24, 0.80, 0.36), "hint_th": "โซโล่ / ปาร์ตี้", "ids": ["orchard_monkey_raider", "bamboo_spear_spirit", "emerald_hornet", "moss_shield_bear"], "per_id": 2},
	{"idx": 2, "name_th": "โซน 3: นาเกลือผลึกออก (Lv.13–34)", "short_th": "Lv.18 ผลึกไอน้ำ", "x0": 38.0, "x1": 56.0, "camp_x": 39.2, "col": Color(0.38, 0.88, 1.00), "hint_th": "โซโล่ / ปาร์ตี้", "ids": ["salt_crystal_crab", "glass_scorpion", "steam_salt_golem", "prism_light_wisp"], "per_id": 2},
	{"idx": 3, "name_th": "โซน 4: อ่าวสำเภาทองใต้ (Lv.13–34)", "short_th": "Lv.22 อ่าวทอง", "x0": 56.0, "x1": 74.0, "camp_x": 57.2, "col": Color(0.98, 0.80, 0.28), "hint_th": "โซโล่ / ปาร์ตี้", "ids": ["boxer_mudskipper", "coral_armor_crab", "golden_bay_croc", "coastal_kraken_spawn"], "per_id": 2},
	{"idx": 4, "name_th": "โซน 5: ท่าเรือผีจันทราตก (Lv.13–34)", "short_th": "Lv.26 ผีจันทรา", "x0": 74.0, "x1": 92.0, "camp_x": 75.2, "col": Color(0.76, 0.42, 1.00), "hint_th": "โซโล่ / ปาร์ตี้", "ids": ["lantern_ghoul_wisp", "talisman_marionette", "mist_weretiger", "banyan_root_knight"], "per_id": 2},
	{"idx": 5, "name_th": "โซน 6: ป้อมชายแดน Elite (Lv.35–46)", "short_th": "Lv.35 เอลีท", "x0": 92.0, "x1": 108.0, "camp_x": 93.4, "col": Color(1.00, 0.58, 0.20), "hint_th": "แนะนำปาร์ตี้ 3+", "ids": ["firefly_weretiger", "windmill_garuda", "bone_pirate_captain", "golden_pearl_sovereign"], "per_id": 1},
	{"idx": 6, "name_th": "โซน 7: 8 บอสสมุทร (Lv.47–55)", "short_th": "Lv.47 โซนบอส", "x0": 108.0, "x1": 159.0, "camp_x": 109.6, "col": Color(1.00, 0.28, 0.26), "hint_th": "แนะนำปาร์ตี้ 5!", "ids": ["treant_sovereign", "steam_crystal_colossus", "abyssal_mackerel_king", "millennial_takian_matron", "ancient_banyan_overlord", "forbidden_crystal_emperor", "dread_mist_corsair", "sea_naga_leviathan"], "per_id": 1},
]

var active: bool = false

# Player Level & Session Tracker (Persists cleanly across lab play!)
var player_lv: int = 1
var player_exp: int = 0
var costume_pieces_equipped: int = 0 # 0..6 (+1s buff duration per piece, 0 ATK/HP!)

# 1-Hold Slot Box + Auto-Use Ground Buffs (Paused inside GvG!)
var held_slot_boxes: int = 0 # Strictly 0 or 1!
var buff_exp_t: float = 0.0
var buff_drop_t: float = 0.0
var buff_haste_t: float = 0.0
var level_up_fx_t: float = 0.0
var hero_respawn_t: float = 0.0

# Session Stats & Monster Codex
var session_time: float = 0.0
var session_kills: int = 0
var session_exp_gained: int = 0
var session_boxes_looted: int = 0
var codex_killed: Dictionary = {} # monster_id -> kill_count

# Respawn Queue: [{monster_id, home_pos, zone_idx, timer}]
var respawn_queue: Array[Dictionary] = []


func start_road(sim, keep_progress: bool = true) -> void:
	active = true
	respawn_queue.clear()
	if not keep_progress:
		player_lv = 1
		player_exp = 0
		session_time = 0.0
		session_kills = 0
		session_exp_gained = 0
		session_boxes_looted = 0
		codex_killed.clear()

	sim.monsters.clear()
	sim.hero["pos"] = Vector2(4.2, ROAD_H * 0.5)
	sim.hero["facing"] = 0.0
	sim.hero["visual_facing"] = 0.0
	sim.pet_state["pos"] = (sim.hero["pos"] as Vector2) + Vector2(-1.0, 0.8)

	# Populate ALL 32 unique monsters cleanly along the 132x18 road!
	for z in ZONES:
		var ids: Array = z["ids"]
		var per_id: int = int(z["per_id"])
		var x_start: float = float(z["camp_x"]) + 2.8
		var x_end: float = float(z["x1"]) - 1.2
		var total_in_z: int = ids.size() * per_id
		var idx_in_z: int = 0
		for mid in ids:
			for c in range(per_id):
				var frac: float = float(idx_in_z) / float(maxi(1, total_in_z - 1)) if total_in_z > 1 else 0.5
				var px: float = lerpf(x_start, x_end, frac)
				var py: float = 4.6 + float(idx_in_z % 3) * 4.3 + sim.rng.randf_range(-0.6, 0.6)
				if str(mid) == "sea_naga_leviathan":
					px = 156.0; py = ROAD_H * 0.5
				var ench: int = 1 if (int(z["idx"]) >= 1 and int(z["idx"]) <= 4 and sim.rng.randf() < 0.16) else 0
				var m: Dictionary = sim._spawn_monster_unit(str(mid), Vector2(px, clampf(py, 2.8, ROAD_H - 2.8)), ench)
				m["road_zone"] = int(z["idx"])
				m["aggro_radius"] = 4.6 if str(m["category"]) == "normal" else 6.0
				sim.monsters.append(m)
				idx_in_z += 1

	sim.controlled_monster_uid = int(sim.monsters[0]["uid"]) if not sim.monsters.is_empty() else -1
	sim._log_ev("🛣 เข้าทางยาวเก็บเลเวล! มอนครบ 32 ชนิด (Lv.1→บอส Lv.55) | เก็บกล่อง Slot จากมอน = หมุนสุ่มบัพออโต้ทันที!")


func warp_to_zone(sim, zone_idx: int) -> String:
	var zi: int = clampi(zone_idx, 0, ZONES.size() - 1)
	var z: Dictionary = ZONES[zi]
	# Spawn right at the outer edge of the safe campfire (facing mobs) so skills work immediately without confusion!
	var dest := Vector2(float(z["camp_x"]) + 3.4, ROAD_H * 0.5)
	sim.hero["pos"] = dest
	sim.hero["move_target"] = Vector2(-1.0, -1.0)
	sim.hero["slide_t"] = 0.0
	sim.pet_state["pos"] = dest + Vector2(-1.0, 0.8)
	for i in range(sim.party_allies.size()):
		var al: Dictionary = sim.party_allies[i]
		al["pos"] = dest + Vector2(-1.2 - float(i % 2) * 0.8, -1.8 + float(i) * 1.1)
		al["hp"] = int(al["max_hp"])
		al["alive"] = true
	var msg: String = "⛺ วาร์ปมาที่ %s (%s)" % [str(z["name_th"]), str(z["hint_th"])]
	sim._log_ev(msg)
	return msg


func get_zone_at_x(px: float) -> Dictionary:
	for z in ZONES:
		if px >= float(z["x0"]) and px <= float(z["x1"]):
			return z
	return ZONES[0]


func get_costume_bonus_sec() -> float:
	return DropData.get_costume_bonus_sec(costume_pieces_equipped)


func get_buff_cap_sec() -> float:
	return DropData.get_buff_cap_sec(costume_pieces_equipped)


func is_buff_paused(sim) -> bool:
	return sim.current_room_id == "gvg_siege"


func get_hero_level_bonus_hp() -> int:
	return int(round(float(player_lv - 1) * 12.0 * EquipmentRegistry.GLOBAL_STAT_SCALE))


func get_hero_level_bonus_atk() -> float:
	return float(player_lv - 1) * 1.2 * EquipmentRegistry.GLOBAL_STAT_SCALE


func get_haste_speed_mult(sim) -> float:
	if is_buff_paused(sim) or buff_haste_t <= 0.0:
		return 1.0
	return 1.20


func consume_held_slot_box() -> bool:
	if held_slot_boxes <= 0:
		return false
	held_slot_boxes = 0
	return true


func try_pickup_slot_box(sim, pos: Vector2, forced_buff_id: String = "") -> bool:
	## Buff Orb Pickup matching exact ground orb buff color (ZERO text popup!)
	session_boxes_looted += 1
	var rr: Dictionary = sim.trigger_roulette_spin(pos, forced_buff_id)
	if bool(rr.get("ok", false)):
		sim._push_sfx("dodge")
	return true


func try_pickup_jackpot_orb(sim, pos: Vector2) -> bool:
	## Ultra-Rare ALL-BUFF Jackpot Orb Pickup -> launches 3 golden-prismatic orbs into Hero + activates 25s ALL-8-BUFFS!
	session_boxes_looted += 1
	var rr: Dictionary = sim.trigger_jackpot_all_buff(pos)
	if bool(rr.get("ok", false)):
		sim._push_sfx("level_up")
	return true


func apply_auto_buff_box(sim, buff_id: String, pos: Vector2) -> void:
	## Auto-activates on pickup! Stacks duration up to cap; if full -> OVERFLOWS to next unfull buff!
	session_boxes_looted += 1
	var cap_s: float = get_buff_cap_sec()
	var cos_s: float = get_costume_bonus_sec()
	var chosen: String = buff_id
	var redirected_from: String = ""

	# Check Overflow Cascade (at most 3 hops: EXP -> Drop -> Haste -> Full Fallback!)
	var found_slot: bool = false
	for _hop in range(3):
		if _get_buff_t(chosen) < cap_s - 0.5:
			found_slot = true
			break
		if redirected_from == "":
			redirected_from = chosen
		chosen = str(DropData.AUTO_BUFF_DEFS[chosen]["overflow_next"])

	if found_slot:
		var bdef: Dictionary = DropData.AUTO_BUFF_DEFS[chosen]
		var add_s: float = float(bdef["base_dur"]) + cos_s
		var new_t: float = minf(cap_s, _get_buff_t(chosen) + add_s)
		_set_buff_t(chosen, new_t)
		if chosen == "buff_haste":
			var h_amt: int = int(round(float(sim.hero["max_hp"]) * float(bdef.get("heal_pct", 0.25))))
			sim.hero["hp"] = mini(int(sim.hero["max_hp"]), int(sim.hero["hp"]) + h_amt)
		sim._push_sfx("dodge")
		var cos_tag: String = (" (%dวิชุด)" % int(cos_s)) if cos_s > 0.0 else ""
		if redirected_from != "":
			var f_name: String = str(DropData.AUTO_BUFF_DEFS[redirected_from]["short_th"])
			var t_name: String = str(bdef["short_th"])
			sim._spawn_dmg_num(pos, "♻ %s เต็ม → เด้ง %s!" % [f_name, t_name], bdef["col"] as Color, true)
			sim._log_ev("♻ %s เต็มเพดาน → เด้งเป็น %s (%.0fวิ%s)!" % [f_name, t_name, add_s, cos_tag])
		else:
			sim._spawn_dmg_num(pos, "📦 %s %.0fวิ%s" % [str(bdef["short_th"]), add_s, cos_tag], bdef["col"] as Color, true)
	else:
		# ALL 3 Buffs are at Max Cap -> Zero-Inflation Fallback (Heal + Overdrive + Bonus EXP, NO raw Silver!)
		var heal_f: int = int(round(float(sim.hero["max_hp"]) * 0.25))
		sim.hero["hp"] = mini(int(sim.hero["max_hp"]), int(sim.hero["hp"]) + heal_f)
		sim.add_mech_gauge(sim.hero, 30.0)
		grant_exp(sim, 35 + player_lv * 6, pos, false)
		sim._push_sfx("dodge")
		sim._spawn_dmg_num(pos, "✨ บัฟเต็มครบ! ฟื้น HP & แกนหุ่นรูน 30%!", Color(1.0, 0.90, 0.42), true)


func _get_buff_t(bid: String) -> float:
	match bid:
		"buff_exp": return buff_exp_t
		"buff_drop": return buff_drop_t
		"buff_haste": return buff_haste_t
	return 0.0


func _set_buff_t(bid: String, v: float) -> void:
	match bid:
		"buff_exp": buff_exp_t = v
		"buff_drop": buff_drop_t = v
		"buff_haste": buff_haste_t = v


func on_monster_killed(sim, mob: Dictionary) -> void:
	var mid: String = str(mob.get("monster_id", ""))
	var cat: String = str(mob.get("category", "normal"))
	var mob_lv: int = int(mob.get("lv", 1))
	var reg: Dictionary = MonsterReg.get_monster(mid)
	var biome_id: int = int(reg.get("biome_id", 0))
	var ench_i: int = int(mob.get("enchant_tier", 0))
	var ench_mult: float = float(MonsterReg.ENCHANTED_TIERS[clampi(ench_i, 0, 4)]["reward_mult"])

	session_kills += 1
	codex_killed[mid] = int(codex_killed.get(mid, 0)) + 1

	# 1. Shared Party EXP + EXP Buff (+35%) + Grey-Mob Penalty + Anti-PowerLevel Level-Gap Cap!
	var eff_exp_lv: int = mini(mob_lv, player_lv + 12) if (mob_lv > player_lv + 15) else mob_lv
	var base_xp: int = DropData.monster_base_exp(cat, eff_exp_lv, ench_mult)
	if DropData.is_grey_mob(player_lv, mob_lv):
		base_xp = maxi(5, int(round(float(base_xp) * DropData.GREY_MOB_EXP_MULT)))
	var party_bonus: float = 1.0 + float(mini(4, sim.party_allies.size())) * DropData.PARTY_EXP_BONUS_PER_ALLY
	var exp_buff_m: float = (1.35 if (buff_exp_t > 0.0 and not is_buff_paused(sim)) else 1.0) + sim.roulette.get_exp_bonus(sim.gvg_sim.active)
	var final_xp: int = maxi(5, int(round(float(base_xp) * party_bonus * exp_buff_m)))
	if mob_lv > player_lv + 15:
		# Anti-PowerLeveling Cap: leeching a +15lv Boss grants at most 1.5 levels of EXP per kill!
		final_xp = mini(final_xp, int(round(float(DropData.exp_needed_for_level(player_lv)) * 1.5)))
	grant_exp(sim, final_xp, mob["pos"] as Vector2, true)

	# 2. Balanced Anti-Inflation Drops (ZERO Drop-Rate Buff! Pure Mats, Stones & Auto-Spin Buff Boxes!)
	var rolled: Array[Dictionary] = DropData.roll_monster_drops(sim.rng, cat, biome_id, mob_lv, player_lv, ench_mult, false)
	var mpos: Vector2 = mob["pos"]
	for i in range(rolled.size()):
		var dr: Dictionary = rolled[i]
		var ang: float = float(i) * 1.45 + sim.rng.randf_range(-0.3, 0.3)
		var off: Vector2 = Vector2(cos(ang), sin(ang)) * (0.45 + float(i) * 0.25)
		var dpos := Vector2(clampf(mpos.x + off.x * 1.45, 1.2, sim.arena_w - 1.2), clampf(mpos.y + off.y * 1.45, 1.2, sim.arena_h - 1.2))
		var dk: String = str(dr["kind"])
		var ttl: float = DropData.SLOT_BOX_GROUND_TTL if dk in ["slot_box", "slot_box_jackpot"] else 28.0
		var mid_d: String = str(dr["mat_id"])
		var rar: String = "mythic" if dk == "slot_box_jackpot" else ("legendary" if dk == "slot_box" else ("epic" if dk == "auto_buff" else ("rare" if mid_d in ["weapon_stone", "armor_stone"] else "common")))
		sim.loot_drops.append({
			"kind": dk, "rarity": rar, "src_pos": mpos, "pos": dpos, "age": 0.0,
			"mat_id": mid_d, "qty": int(dr["qty"]),
			"silver": int(dr["silver"]), "buff_id": str(dr["buff_id"]),
			"col": dr["col"], "life": ttl,
		})

	# 3. Dynamic Respawn in Leveling Road (Faster `4.5s` when busy zone / party >= 3 so players NEVER starve!)
	if active:
		var z_cur: int = int(mob.get("road_zone", 0))
		var q_in_z: int = 0
		for rq0 in respawn_queue:
			if int(rq0.get("zone_idx", -1)) == z_cur: q_in_z += 1
		var busy_zone: bool = (q_in_z >= 2 or sim.party_allies.size() >= 2)
		var r_sec: float = (18.0 if busy_zone else 24.0) if cat == "boss" else ((11.0 if busy_zone else 15.0) if cat == "elite" else (4.5 if busy_zone else 8.0))
		respawn_queue.append({
			"monster_id": mid,
			"home_pos": mob.get("home_pos", mpos),
			"zone_idx": z_cur,
			"timer": r_sec,
		})


func grant_exp(sim, amount: int, _pos: Vector2, show_popup: bool = true) -> void:
	session_exp_gained += amount
	if show_popup and amount > 0:
		sim.loot_notifications.append({"kind": "exp", "icon_id": "", "name_th": "EXP", "qty": amount, "col": Color(0.46, 0.98, 0.62)})
	if player_lv >= DropData.MAX_LEVEL:
		return
	player_exp += amount
	var leveled: bool = false
	while player_lv < DropData.MAX_LEVEL and player_exp >= DropData.exp_needed_for_level(player_lv):
		player_exp -= DropData.exp_needed_for_level(player_lv)
		player_lv += 1
		leveled = true
	if leveled:
		level_up_fx_t = 2.6
		sim.sync_hero_stats_from_gear(true)
		sim.trigger_hero_level_up()


func tick(sim, dt: float) -> void:
	if level_up_fx_t > 0.0:
		level_up_fx_t = maxf(0.0, level_up_fx_t - dt)

	# Pause PvE farm buff timers cleanly inside GvG Siege!
	if not is_buff_paused(sim):
		if buff_exp_t > 0.0: buff_exp_t = maxf(0.0, buff_exp_t - dt)
		if buff_drop_t > 0.0: buff_drop_t = maxf(0.0, buff_drop_t - dt)
		if buff_haste_t > 0.0: buff_haste_t = maxf(0.0, buff_haste_t - dt)

	if not active:
		return
	if sim.combat_started:
		session_time += dt

	# CITY-ONLY RESPAWN (NO Campfire Respawn!): On death, Hero & Party respawn at Capital Port City (`x=4.2`)!
	if not bool(sim.hero["alive"]):
		if hero_respawn_t <= 0.0:
			hero_respawn_t = 3.5
		else:
			hero_respawn_t = maxf(0.0, hero_respawn_t - dt)
			if hero_respawn_t <= 0.0:
				var city_p := Vector2(4.2, ROAD_H * 0.5)
				sim.hero["alive"] = true
				sim.hero["hp"] = int(sim.hero["max_hp"])
				sim.hero["shield"] = float(sim.hero["max_hp"]) * 0.22
				sim.hero["iframe_t"] = 2.5
				sim.hero["stun_t"] = 0.0; sim.hero["slow_t"] = 0.0; sim.hero["heavy_slow_t"] = 0.0
				sim.hero["on_bicycle"] = false
				sim.hero["pos"] = city_p
				sim.hero["move_target"] = Vector2(-1.0, -1.0)
				for al_r in sim.party_allies:
					al_r["alive"] = true; al_r["hp"] = int(al_r["max_hp"])
					al_r["pos"] = city_p + Vector2(-1.2, sim.rng.randf_range(-1.4, 1.4))
				sim._spawn_dmg_num(city_p, "🏰 ฟื้นคืนชีพที่เมืองท่าหลวง!", Color(0.42, 1.0, 0.62), true)
	else:
		hero_respawn_t = 0.0
		for al_d in sim.party_allies:
			if not bool(al_d["alive"]):
				var rt_a: float = float(al_d.get("road_respawn_t", 6.0)) - dt
				if rt_a <= 0.0:
					al_d["alive"] = true
					al_d["hp"] = int(al_d["max_hp"])
					al_d["road_respawn_t"] = 6.0
					al_d["pos"] = Vector2(4.2, ROAD_H * 0.5) + Vector2(-1.2, sim.rng.randf_range(-1.4, 1.4))
					sim._spawn_dmg_num(al_d["pos"] as Vector2, "🏰 เพื่อนตี้เกิดใหม่ที่เมือง!", Color(0.42, 0.90, 1.0), false)
				else:
					al_d["road_respawn_t"] = rt_a

	# Safe Campfire Gentle Regen (18% HP/s within r=2.4 of any zone campfire!)
	var hpos: Vector2 = sim.hero["pos"]
	for z in ZONES:
		var cpos := Vector2(float(z["camp_x"]), ROAD_H * 0.5)
		if bool(sim.hero["alive"]) and hpos.distance_to(cpos) <= 2.5 and int(sim.hero["hp"]) < int(sim.hero["max_hp"]):
			sim.hero["hp"] = mini(int(sim.hero["max_hp"]), int(sim.hero["hp"]) + maxi(1, int(round(float(sim.hero["max_hp"]) * 0.18 * dt))))
		for al in sim.party_allies:
			if bool(al["alive"]) and (al["pos"] as Vector2).distance_to(cpos) <= 2.8 and int(al["hp"]) < int(al["max_hp"]):
				al["hp"] = mini(int(al["max_hp"]), int(al["hp"]) + maxi(1, int(round(float(al["max_hp"]) * 0.18 * dt))))

	# Respawn Dead Road Monsters
	for i in range(respawn_queue.size() - 1, -1, -1):
		respawn_queue[i]["timer"] = float(respawn_queue[i]["timer"]) - dt
		if float(respawn_queue[i]["timer"]) <= 0.0:
			var rq: Dictionary = respawn_queue[i]
			respawn_queue.remove_at(i)
			var zi: int = int(rq["zone_idx"])
			var ench: int = 1 if (zi >= 1 and zi <= 4 and sim.rng.randf() < 0.18) else 0
			var m: Dictionary = sim._spawn_monster_unit(str(rq["monster_id"]), rq["home_pos"] as Vector2, ench)
			m["road_zone"] = zi
			m["aggro_radius"] = 4.6 if str(m["category"]) == "normal" else 6.0
			sim.monsters.append(m)


func get_exp_per_min() -> int:
	if session_time < 3.0:
		return 0
	return int(round(float(session_exp_gained) / (session_time / 60.0)))
