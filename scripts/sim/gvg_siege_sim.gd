class_name GvgSiegeSim
extends RefCounted
## Modular GvG Citadel Siege Simulator (36x24 Arena, 5v5 / 8v8 / 12v12!).
## - 3 Capture Points: Central Roundabout Flag (+2 pts/s) + North/South Bastions (+1 pt/s)
## - Blue Guild (Player + AI Guildmates) vs Red Enemy Guild (Full AI Squad across 5 weapons!)
## - Shotcaller Gold Star Ping (`Alt+Click`) rallies Blue AI Guildmates to target point!
## - Progressive Respawn (5s -> 10s), Match Timer (180s) & GvG Clarity Mode (`[V]`).

const EquipReg := preload("res://scripts/data/equipment_registry.gd")
const MechReg := preload("res://scripts/data/mech_registry.gd")

const GVG_W: float = 36.0
const GVG_H: float = 24.0
const BLUE_BASE: Vector2 = Vector2(3.6, 12.0)
const RED_BASE: Vector2 = Vector2(32.4, 12.0)
const WIN_SCORE: float = 100.0
const MATCH_DURATION: float = 180.0
const PVP_DMG_SCALE: float = 0.78       # Crisp real-human GvG TTK (balanced for all fighters having Potion + Dash + Hat Passives!)
const PVP_CRIT_MULT: float = 1.40       # Softer PvP crit (vs 1.65x PvE) -> zero 1-shot lucky crits!
const SIEGE_HP_MULT: float = 1.18       # +18% Siege Vitality Max HP for all combatants in GvG!
const SPAWN_PROTECT_SEC: float = 2.5    # 2.5s Spawn Protection at base!
const HOME_FLAG_DR: float = 0.88        # -12% dmg taken while defending your own guild's flag!
const HOME_FLAG_REGEN_PCT: float = 0.0  # ZERO free flag regen! Healing comes from Base, Potions, Kill Recovery (+10%), or Healer Set!
# V25.5 Narrow High Bastion PvP-Only Towers (3.6 x 3.0 tiles, South stone ramp, 1.5s warmup, ZERO effect on PvE mobs!)
const BASTION_WARMUP_SEC: float = 1.5
const BASTION_PVP_DMG_BONUS: float = 1.12  # +12% PvP damage vs lower-ground players
const BASTION_PVP_DMG_TAKEN: float = 0.85  # -15% PvP damage taken from lower-ground players
const HIGH_BASTIONS: Array[Dictionary] = [
	{"id": "north_bastion", "name_th": "ป้อมสูงเหนือ", "pos": Vector2(18.0, 4.4), "half_w": 1.8, "half_h": 1.5},
	{"id": "south_bastion", "name_th": "ป้อมสูงใต้", "pos": Vector2(18.0, 19.6), "half_w": 1.8, "half_h": 1.5},
]

var active: bool = false
var team_size: int = 8 # Configurable: 5, 8, or 12 per side!
var clarity_mode: bool = false

var blue_score: float = 0.0
var red_score: float = 0.0
var match_time_left: float = MATCH_DURATION
var winner: String = "" # "" | "blue" | "red" | "draw"
var blue_kills: int = 0
var red_kills: int = 0
var hero_deaths: int = 0
var hero_respawn_t: float = 0.0

# Shotcaller Gold Star Ping (`Alt+Click`)
var ping_pos: Vector2 = Vector2(-1.0, -1.0)
var ping_timer: float = 0.0
var ping_label: String = ""

# 3 Siege Capture Flags
var flags: Array[Dictionary] = []

# Per-tick O(1) cache for Anti-Mono-Weapon Redundancy Fatigue (`side -> {weapon_id: mult}`)
var _mono_mult_cache: Dictionary = {}
var _mono_cache_valid: bool = false


func start_match(sim, size: int = 8) -> void:
	team_size = clampi(size, 2, 200)
	_mono_cache_valid = false
	active = true
	blue_score = 0.0
	red_score = 0.0
	match_time_left = MATCH_DURATION
	winner = ""
	blue_kills = 0
	red_kills = 0
	hero_deaths = 0
	hero_respawn_t = 0.0
	ping_pos = Vector2(-1.0, -1.0)
	ping_timer = 0.0
	ping_label = ""

	flags = [
		{"id": "center", "name_th": "ธงวงเวียนกลาง", "pos": Vector2(18.0, 12.0), "r": 4.4, "pts_per_s": 1.1, "owner": "neutral", "progress": 0.0, "contested": false},
		{"id": "north", "name_th": "ป้อมเหนือ", "pos": Vector2(18.0, 4.4), "r": 3.8, "pts_per_s": 0.55, "owner": "neutral", "progress": 0.0, "contested": false},
		{"id": "south", "name_th": "ป้อมใต้", "pos": Vector2(18.0, 19.6), "r": 3.8, "pts_per_s": 0.55, "owner": "neutral", "progress": 0.0, "contested": false},
	]

	# Place Hero at Blue Base (slot 0, lane 0) with Siege Vitality HP + 2.5s Spawn Protection!
	sim.sync_hero_stats_from_gear(true)
	sim.hero["pos"] = BLUE_BASE + Vector2(1.6, 0.0)
	sim.hero["facing"] = 0.0
	sim.hero["visual_facing"] = 0.0
	sim.hero["iframe_t"] = SPAWN_PROTECT_SEC
	sim.hero["lane_idx"] = 0
	sim.hero["gvg_slot_idx"] = 0
	sim.pet_state["pos"] = (sim.hero["pos"] as Vector2) + Vector2(-1.0, 0.8)

	# Spawn Blue Guild AI Allies (team_size - 1) & Red Enemy Guild Fighters (team_size)
	# 100% Symmetric Lanes (`[4,4,4]` in 12v12, `[3,3,2]` in 8v8), Mirrored Spawn Y & Equal 5-Weapon Distribution!
	sim.party_allies.clear()
	sim.monsters.clear()
	sim.player_unit_uid = 0
	var hero_wid: String = str(sim.craft_sim.equipped["weapon"].get("item_id", "cutlass"))
	var all_weapons: Array[String] = ["brass_hammer", "cutlass", "harpoon", "steam_rifle", "tide_staff"]
	var blue_weapons: Array[String] = []
	for w_opt in all_weapons:
		if w_opt != hero_wid:
			blue_weapons.append(w_opt)
	blue_weapons.append(hero_wid)
	var blue_names: Array[String] = ["กัปตันค้อนน้ำเงิน", "ดาบสลัดน้ำเงิน", "ฉมวกสมุทรน้ำเงิน", "พลปืนไอน้ำเงิน", "จอมเวทอ่าวทอง", "อัศวินเรือหลวง", "แนวหน้าอ่าวทอง", "มือปืนสำเภา", "จอมยุทธ์คลื่น", "หน่วยทะลวงฟัน", "องครักษ์ธง"]
	var red_names: Array[String] = ["แม่ทัพค้อนแดง", "โจรสลัดดาบแดง", "มือฉมวกแดง", "พลปืนอสูรแดง", "หมอผีจันทราแดง", "ขุนพลสำเภาผี", "นักรบเพลิงแดง", "สไนเปอร์ไอน้ำ", "จอมอาคมแดง", "ทัพหน้าอสูร", "หน่วยล่าธงแดง", "มือสังหารอ่าวผี"]

	for bi in range(team_size - 1):
		var slot_b: int = bi + 1
		var wid: String = blue_weapons[bi % blue_weapons.size()]
		var lane: int = slot_b % 3
		var sp: Vector2 = BLUE_BASE + Vector2(rng_off(sim.rng, 0.6, 2.8), -5.0 + float(slot_b % 6) * 2.0)
		var al: Dictionary = _make_gvg_fighter(sim, "ally", wid, blue_names[bi % blue_names.size()], sp, lane, Color(0.24, 0.62, 1.0), false)
		al["gvg_slot_idx"] = slot_b
		sim.party_allies.append(al)

	for ri in range(team_size):
		var wid_r: String = hero_wid if ri == 0 else blue_weapons[(ri - 1) % blue_weapons.size()]
		var lane_r: int = ri % 3
		var is_ldr: bool = (ri == 0)
		var r_name: String = "★ แม่ทัพกิลด์แดง" if is_ldr else red_names[ri % red_names.size()]
		var sp_r: Vector2 = (RED_BASE + Vector2(-1.6, 0.0)) if ri == 0 else (RED_BASE + Vector2(-rng_off(sim.rng, 0.6, 2.8), -5.0 + float(ri % 6) * 2.0))
		var en: Dictionary = _make_gvg_fighter(sim, "monster", wid_r, r_name, sp_r, lane_r, Color(0.96, 0.28, 0.26), is_ldr)
		en["gvg_slot_idx"] = ri
		sim.monsters.append(en)

	sim.controlled_monster_uid = int(sim.monsters[0]["uid"]) if not sim.monsters.is_empty() else -1
	sim._log_ev("⚔ เปิดศึก GvG ชิงเมือง %dv%d (ทุกตัว ขั้น 1 +0 สมองผู้เล่นจริง 100%%)! กด [Tab] หรือคลิกชื่อเพื่อสลับเล่นฝั่งไหนก็ได้!" % [team_size, team_size])


func rng_off(rng: RandomNumberGenerator, lo: float, hi: float) -> float:
	return rng.randf_range(lo, hi)


func is_pos_on_bastion(pos: Vector2) -> bool:
	for b in HIGH_BASTIONS:
		var bp: Vector2 = b["pos"] as Vector2
		if absf(pos.x - bp.x) <= float(b["half_w"]) and absf(pos.y - bp.y) <= float(b["half_h"]):
			return true
	return false


func tick_bastion_state(u: Dictionary, dt: float) -> void:
	## Narrow High Bastion PvP-Only tracker: standing continuously on a bastion deck for 1.5s activates `on_bastion_buff`.
	if not active or not bool(u.get("is_player_fighter", false)) or not bool(u.get("alive", false)):
		u["on_bastion"] = false
		u["bastion_warmup_t"] = 0.0
		u["on_bastion_buff"] = false
		return
	var on_b: bool = is_pos_on_bastion(u["pos"] as Vector2)
	u["on_bastion"] = on_b
	if on_b:
		var wt: float = minf(BASTION_WARMUP_SEC + 0.5, float(u.get("bastion_warmup_t", 0.0)) + dt)
		u["bastion_warmup_t"] = wt
		u["on_bastion_buff"] = (wt >= BASTION_WARMUP_SEC)
	else:
		u["bastion_warmup_t"] = 0.0
		u["on_bastion_buff"] = false


func _make_gvg_fighter(sim, team: String, weapon_id: String, name_th: String, pos: Vector2, lane_idx: int, guild_col: Color, is_leader: bool = false, gear_tier: int = 1, gear_plus: int = 0) -> Dictionary:
	## Creates a 100% Real-Player Fighter with full Class Starter Loadout (Tier 1 +0 by default!)
	## Identical stats, HP, damage, armor, speed, 3 Hat Passives, Chest Active, Boots Dash, Potion & 2-Stage Charge!
	var ld: Dictionary = EquipReg.get_class_starter_loadout(weapon_id)
	var head_id: String = str(ld["head"])
	var chest_id: String = str(ld["chest"])
	var boots_id: String = str(ld["boots"])
	var pet_id: String = str(ld["pet"])
	var st: Dictionary = EquipReg.compute_loadout_stats(weapon_id, head_id, chest_id, boots_id, gear_tier, gear_plus, pet_id)
	var w_def: Dictionary = st["weapon_def"]
	var siege_m: float = SIEGE_HP_MULT if active else 1.0
	var max_hp: int = int(round(float(st["max_hp"]) * siege_m))
	var uid: int = sim._alloc_unit_uid(team == "ally")
	return {
		"uid": uid, "team": team, "is_gvg_fighter": true, "is_player_fighter": true, "is_guild_leader": is_leader,
		"guild_side": "blue" if team == "ally" else "red",
		"guild_col": guild_col,
		"weapon_id": weapon_id, "head_id": head_id, "chest_id": chest_id, "boots_id": boots_id, "pet_id": pet_id,
		"gear_tier": gear_tier, "gear_plus": gear_plus,
		"monster_id": "gvg_%s" % weapon_id,
		"name_th": name_th, "category": "gvg", "role": "ranged" if bool(st["is_ranged"]) else "melee",
		"lv": 40, "shape": "gvg_human", "col": guild_col,
		"accent": w_def.get("accent", Color(1.0, 0.84, 0.30)),
		"enchant_tier": 0, "enchant_col": Color(0, 0, 0, 0),
		"pos": pos, "home_pos": BLUE_BASE if team == "ally" else RED_BASE,
		"vel": Vector2.ZERO, "facing": 0.0 if team == "ally" else PI, "visual_facing": 0.0 if team == "ally" else PI,
		"radius": 0.54, "move_target": Vector2(-1.0, -1.0),
		"slide_vel": Vector2.ZERO, "slide_t": 0.0, "slide_wall_slam": false, "slide_attacker": {},
		"max_hp": max_hp, "hp": max_hp, "shield": 0.0,
		"dmg": float(st["dmg"]),
		"armor": float(st["armor"]),
		"armor_break_t": 0.0,
		"move_spd": float(st["move_spd"]),
		"atk_cd_base": float(st["atk_cd"]), "atk_cd": sim.rng.randf_range(0.15, 0.45),
		"atk_range": float(st["atk_range"]),
		"is_ranged": bool(st["is_ranged"]),
		"stand_time": float(st["stand_time"]), "stand_left": 0.0,
		"swing_lock_t": 0.0, "whirlwind_t": 0.0, "perfect_dodge_cd": 0.0,
		"combo_step": 0, "combo_reset_t": 0.0,
		"mech_id": MechReg.get_mech_for_weapon(weapon_id),
		"mech_skin": absi(uid) % 2,
		"mech_gauge": 0.0, "mech_active_t": 0.0, "mech_max_t": 18.0, "mech_ready_announced": false,
		"skills": w_def.get("skills", []),
		"skill_cds": [sim.rng.randf_range(0.5, 2.0), sim.rng.randf_range(2.0, 4.5), 0.0, 0.0, 0.0, 0.0, 0.0],
		"overdrive": 0.0, "overdrive_active_t": 0.0,
		"hat_passive_cd": 0.0, "buff_crit_t": 0.0, "buff_vanish_t": 0.0, "buff_lifesteal_t": 0.0,
		"buff_dr_t": 0.0, "buff_frenzy_t": 0.0, "buff_swift_t": 0.0, "buff_dash_sprint_t": 0.0,
		"charging_slow": false, "charge_ratio": 0.0,
		"ai_charge_slot": -1, "ai_charge_t": 0.0, "ai_charge_goal": 0.0, "ai_charge_aim": Vector2.ZERO,
		"ai_strafe_dir": 1.0 if (uid % 2 == 0) else -1.0, "ai_strafe_t": 0.0,
		"last_combat_t": -99.0, "afterimages": [], "buffered_skill": -1, "buffered_aim": Vector2.ZERO, "buffered_t": 0.0,
		"lane_idx": lane_idx, "respawn_t": 0.0, "deaths": 0,
		"enraged": false, "iframe_t": SPAWN_PROTECT_SEC if active else 0.0, "hitstop_t": 0.0, "hurt_flash": 0.0,
		"walk_phase": 0.0, "is_moving": false, "atk_anim_t": 0.0, "atk_anim_dur": 0.40, "atk_anim_step": 1,
		"skill_anim_t": 0.0, "skill_anim_dur": 0.42,
		"stun_t": 0.0, "slow_t": 0.0, "heavy_slow_t": 0.0, "cc_dr_stack": 0, "cc_dr_t": 0.0, "cc_immune_t": 0.0,
		"ai_state": "capture", "casting_t": 0.0, "alive": true, "drops": [],
	}


func set_shotcaller_ping(sim, world_pos: Vector2) -> void:
	if not active:
		return
	ping_pos = Vector2(clampf(world_pos.x, 1.5, GVG_W - 1.5), clampf(world_pos.y, 1.5, GVG_H - 1.5))
	ping_timer = 12.0
	ping_label = "★ รวมพล!"
	for fl in flags:
		if ping_pos.distance_to(fl["pos"] as Vector2) <= float(fl["r"]) + 2.2:
			ping_pos = fl["pos"] as Vector2
			ping_label = "★ ยึด %s!" % str(fl["name_th"])
			break
	sim._push_sfx("dodge")
	sim._spawn_dmg_num(ping_pos, ping_label, Color(1.0, 0.88, 0.22), true)
	sim._log_ev("⭐ แม่ทัพสั่งการ: %s (เพื่อนกิลด์น้ำเงินกำลังกรูเข้าจุด!)" % ping_label)


func on_unit_killed(sim, victim: Dictionary) -> void:
	if not active:
		return
	var v_team: String = str(victim.get("team", ""))
	if v_team == "hero":
		hero_deaths += 1
		hero_respawn_t = minf(10.0, 5.0 + float(hero_deaths - 1) * 1.5)
		red_kills += 1
		red_score = minf(WIN_SCORE, red_score + (3.5 if team_size <= 5 else (2.2 if team_size <= 8 else 1.5)))
		sim._log_ev("☠ คุณล้มในศึก GvG! เกิดใหม่ที่ฐานน้ำเงินใน %.0f วิ..." % hero_respawn_t)
	elif v_team == "ally":
		victim["deaths"] = int(victim.get("deaths", 0)) + 1
		victim["respawn_t"] = minf(10.0, 5.0 + float(int(victim["deaths"]) - 1) * 1.5)
		red_kills += 1
		red_score = minf(WIN_SCORE, red_score + (3.5 if team_size <= 5 else (2.2 if team_size <= 8 else 1.5)))
	elif v_team == "monster":
		victim["deaths"] = int(victim.get("deaths", 0)) + 1
		victim["respawn_t"] = minf(10.0, 5.0 + float(int(victim["deaths"]) - 1) * 1.5)
		blue_kills += 1
		blue_score = minf(WIN_SCORE, blue_score + (3.5 if team_size <= 5 else (2.2 if team_size <= 8 else 1.5)))


func tick(sim, dt: float) -> void:
	if not active or not sim.combat_started or winner != "":
		return

	rebuild_mono_weapon_cache(sim)

	if ping_timer > 0.0:
		ping_timer = maxf(0.0, ping_timer - dt)

	# 1. Progressive Respawn Timers (with 2.5s Spawn Protection!)
	if not bool(sim.hero["alive"]):
		hero_respawn_t = maxf(0.0, hero_respawn_t - dt)
		if hero_respawn_t <= 0.0:
			sim.hero["alive"] = true
			sim.hero["hp"] = int(sim.hero["max_hp"])
			sim.hero["shield"] = float(sim.hero["max_hp"]) * 0.18
			sim.hero["iframe_t"] = SPAWN_PROTECT_SEC
			sim.hero["stun_t"] = 0.0; sim.hero["slow_t"] = 0.0; sim.hero["heavy_slow_t"] = 0.0
			sim.hero["armor_break_t"] = 0.0; sim.hero["slide_t"] = 0.0
			sim.hero["ai_charge_slot"] = -1; sim.hero["ai_charge_t"] = 0.0; sim.hero["charging_slow"] = false; sim.hero["charge_ratio"] = 0.0
			sim.hero["whirlwind_t"] = 0.0; sim.hero["stand_left"] = 0.0; sim.hero["swing_lock_t"] = 0.0
			sim.hero.erase("pending_dash_cast")
			sim.hero["pos"] = BLUE_BASE + Vector2(1.6, sim.rng.randf_range(-2.5, 2.5))
			sim._spawn_dmg_num(sim.hero["pos"] as Vector2, "⚔ เกิดใหม่ (เกราะฐาน 2.5วิ)!", Color(0.32, 0.88, 1.0), true)

	for al in sim.party_allies:
		if not bool(al["alive"]):
			al["respawn_t"] = maxf(0.0, float(al.get("respawn_t", 0.0)) - dt)
			if float(al["respawn_t"]) <= 0.0:
				_respawn_fighter(sim, al, BLUE_BASE)

	for en in sim.monsters:
		if not bool(en["alive"]):
			en["respawn_t"] = maxf(0.0, float(en.get("respawn_t", 0.0)) - dt)
			if float(en["respawn_t"]) <= 0.0:
				_respawn_fighter(sim, en, RED_BASE)

	# 1B. Anti-Spawn-Camp Base Sanctuary Aura (Fast Home Regen + Defense Turret Burn on Invaders!)
	if bool(sim.hero["alive"]):
		var hp_g: Vector2 = sim.hero["pos"]
		if hp_g.distance_to(BLUE_BASE) <= 3.0 and int(sim.hero["hp"]) < int(sim.hero["max_hp"]):
			sim.hero["hp"] = mini(int(sim.hero["max_hp"]), int(sim.hero["hp"]) + maxi(1, int(round(float(sim.hero["max_hp"]) * 0.18 * dt))))
		elif hp_g.distance_to(RED_BASE) <= 3.2 and float(sim.hero.get("iframe_t", 0.0)) <= 0.0:
			var burn_h: int = maxi(1, int(round(float(sim.hero["max_hp"]) * 0.22 * dt)))
			sim.hero["hp"] = maxi(0, int(sim.hero["hp"]) - burn_h)
			if int(sim.hero["hp"]) <= 0:
				sim.hero["alive"] = false; on_unit_killed(sim, sim.hero)
			elif sim.rng.randf() < dt * 2.2:
				sim._spawn_dmg_num(hp_g, "⚡ ป้อมฐานแดงยิงไล่!", Color(1.0, 0.34, 0.26), true)
	for al in sim.party_allies:
		if not bool(al["alive"]): continue
		var ap_g: Vector2 = al["pos"]
		if ap_g.distance_to(BLUE_BASE) <= 3.0:
			al["hp"] = mini(int(al["max_hp"]), int(al["hp"]) + maxi(1, int(round(float(al["max_hp"]) * 0.18 * dt))))
		elif ap_g.distance_to(RED_BASE) <= 3.2:
			al["hp"] = maxi(0, int(al["hp"]) - maxi(1, int(round(float(al["max_hp"]) * 0.24 * dt))))
			if int(al["hp"]) <= 0: al["alive"] = false; on_unit_killed(sim, al)
	for en in sim.monsters:
		if not bool(en["alive"]): continue
		var ep_g: Vector2 = en["pos"]
		if ep_g.distance_to(RED_BASE) <= 3.0:
			en["hp"] = mini(int(en["max_hp"]), int(en["hp"]) + maxi(1, int(round(float(en["max_hp"]) * 0.18 * dt))))
		elif ep_g.distance_to(BLUE_BASE) <= 3.2:
			en["hp"] = maxi(0, int(en["hp"]) - maxi(1, int(round(float(en["max_hp"]) * 0.24 * dt))))
			if int(en["hp"]) <= 0: en["alive"] = false; on_unit_killed(sim, en)
			elif sim.rng.randf() < dt * 2.0:
				sim._spawn_dmg_num(ep_g, "⚡ ป้อมฐานน้ำเงินยิงไล่!", Color(0.32, 0.84, 1.0), false, true)

	# 2. Flag Capture Mechanics & Score Ticks (O(1) Spatial Query + 100% Equal 1.0 weight per real player on BOTH teams!)
	var use_grid: bool = sim._spatial_ready and sim.spatial_grid != null
	for fl in flags:
		var fpos: Vector2 = fl["pos"]
		var fr: float = float(fl["r"])
		var fr2: float = fr * fr
		var b_cnt: float = 0.0
		var r_cnt: float = 0.0
		if use_grid:
			for bu in sim.spatial_grid.query_allies_in_box(fpos, fr, "blue"):
				if (bu["pos"] as Vector2).distance_squared_to(fpos) <= fr2:
					b_cnt += get_mono_weapon_mult(sim, bu)
			for ru in sim.spatial_grid.query_allies_in_box(fpos, fr, "red"):
				if (ru["pos"] as Vector2).distance_squared_to(fpos) <= fr2:
					r_cnt += get_mono_weapon_mult(sim, ru)
		else:
			if bool(sim.hero["alive"]) and (sim.hero["pos"] as Vector2).distance_squared_to(fpos) <= fr2:
				b_cnt += get_mono_weapon_mult(sim, sim.hero)
			for al in sim.party_allies:
				if bool(al["alive"]) and (al["pos"] as Vector2).distance_squared_to(fpos) <= fr2:
					b_cnt += get_mono_weapon_mult(sim, al)
			for en in sim.monsters:
				if bool(en["alive"]) and (en["pos"] as Vector2).distance_squared_to(fpos) <= fr2:
					r_cnt += get_mono_weapon_mult(sim, en)
		fl["contested"] = (b_cnt > 0.0 and r_cnt > 0.0) or (str(fl["owner"]) == "blue" and r_cnt > b_cnt) or (str(fl["owner"]) == "red" and b_cnt > r_cnt)

		var diff: float = b_cnt - r_cnt
		if absf(diff) > 0.05:
			var prev_owner: String = str(fl["owner"])
			var rate: float = clampf(diff * 13.0, -40.0, 40.0)
			fl["progress"] = clampf(float(fl["progress"]) + rate * dt, -100.0, 100.0)
			if float(fl["progress"]) >= 100.0 and prev_owner != "blue":
				fl["owner"] = "blue"
				sim._push_sfx("level_up")
				sim._spawn_dmg_num(fpos, "🚩 กิลด์น้ำเงินยึด %s!" % str(fl["name_th"]), Color(0.30, 0.78, 1.0), true)
				sim._log_ev("🚩 กิลด์น้ำเงินยึด %s สำเร็จ!" % str(fl["name_th"]))
			elif float(fl["progress"]) <= -100.0 and prev_owner != "red":
				fl["owner"] = "red"
				sim._push_sfx("boss_roar")
				sim._spawn_dmg_num(fpos, "🚩 กิลด์แดงยึด %s!" % str(fl["name_th"]), Color(1.0, 0.34, 0.30), true)
				sim._log_ev("⚠ กิลด์แดงชิง %s ไปแล้ว!" % str(fl["name_th"]))
			elif absf(float(fl["progress"])) < 10.0 and prev_owner != "neutral":
				fl["owner"] = "neutral"

		var cur_own: String = str(fl["owner"])
		if cur_own == "blue":
			blue_score = minf(WIN_SCORE, blue_score + float(fl["pts_per_s"]) * dt)
		elif cur_own == "red":
			red_score = minf(WIN_SCORE, red_score + float(fl["pts_per_s"]) * dt)

	# 3. Match Clock & Win Condition
	match_time_left = maxf(0.0, match_time_left - dt)
	if blue_score >= WIN_SCORE:
		winner = "blue"
		sim._push_sfx("level_up")
		sim._log_ev("🏆 กิลด์น้ำเงินชนะศึก GvG ชิงเมืองสำเร็จ! (%.0f - %.0f)" % [blue_score, red_score])
	elif red_score >= WIN_SCORE:
		winner = "red"
		sim._push_sfx("boss_roar")
		sim._log_ev("☠ กิลด์แดงยึดเมืองไปครอง! (%.0f - %.0f)" % [blue_score, red_score])
	elif match_time_left <= 0.0:
		winner = "blue" if blue_score > red_score else ("red" if red_score > blue_score else "draw")
		sim._log_ev("⏱ หมดเวลาศึก GvG! ผลคะแนน น้ำเงิน %.0f - แดง %.0f" % [blue_score, red_score])


func _respawn_fighter(sim, u: Dictionary, base_pos: Vector2) -> void:
	u["alive"] = true
	u["hp"] = int(u["max_hp"])
	u["shield"] = float(u["max_hp"]) * 0.18
	u["iframe_t"] = SPAWN_PROTECT_SEC
	u["stun_t"] = 0.0; u["slow_t"] = 0.0; u["heavy_slow_t"] = 0.0
	u["armor_break_t"] = 0.0; u["slide_t"] = 0.0
	u["ai_charge_slot"] = -1; u["ai_charge_t"] = 0.0; u["charging_slow"] = false; u["charge_ratio"] = 0.0
	u["whirlwind_t"] = 0.0; u["stand_left"] = 0.0; u["swing_lock_t"] = 0.0
	u.erase("pending_dash_cast")
	var dir_x: float = 1.6 if base_pos.x < 10.0 else -1.6
	u["pos"] = base_pos + Vector2(dir_x, sim.rng.randf_range(-3.5, 3.5))


func is_on_home_flag(u: Dictionary) -> bool:
	if not active:
		return false
	var side: String = "blue" if str(u.get("team", "")) in ["hero", "ally"] else "red"
	var upos: Vector2 = u["pos"]
	for fl in flags:
		if str(fl["owner"]) == side and upos.distance_to(fl["pos"] as Vector2) <= float(fl["r"]):
			return true
	return false


func pick_objective_for_fighter(u: Dictionary, is_blue: bool) -> Vector2:
	# 100% Left-Right Mirrored Tactical Arc around each flag using `gvg_slot_idx` (ZERO Blue vs Red geometric bias!)
	var slot_i: int = int(u.get("gvg_slot_idx", int(u.get("uid", 0))))
	var base_a: float = float(slot_i % 7) * 0.90
	var arc_off := Vector2((-cos(base_a) if is_blue else cos(base_a)) * 1.75, sin(base_a) * 1.65)
	# Smart Split-Lane Shotcaller Ping: Assault Squad (~60%) rallies to Gold Star Ping ★,
	# while Bastion Defenders (~40%) hold North & South Bastions so Red never steals both for free in 12v12!
	var is_assault: bool = (team_size <= 5) or ((slot_i % 5) < 3) or (str(u.get("team", "")) == "hero")
	if is_blue and is_assault and ping_timer > 0.0 and ping_pos.x >= 0.0:
		return ping_pos + arc_off * 0.75
	var lane: int = int(u.get("lane_idx", 0)) % maxi(1, flags.size())
	var my_flag: Dictionary = flags[lane]
	var my_side: String = "blue" if is_blue else "red"
	if str(my_flag["owner"]) != my_side:
		return (my_flag["pos"] as Vector2) + arc_off
	# Otherwise help capture any unowned flag, prioritizing center!
	for fl in flags:
		if str(fl["owner"]) != my_side:
			return (fl["pos"] as Vector2) + arc_off
	# All flags owned -> defend assigned lane or center roundabout!
	return (my_flag["pos"] as Vector2) + Vector2(1.8 if is_blue else -1.8, 0.0) + arc_off * 0.75


func count_flags_owned(side: String) -> int:
	var c: int = 0
	for fl in flags:
		if str(fl["owner"]) == side:
			c += 1
	return c


func rebuild_mono_weapon_cache(sim) -> void:
	## Rebuilds per-side weapon redundancy multipliers ONCE per tick in O(N) instead of O(N^2) per hit!
	var blue_counts: Dictionary = {}
	var red_counts: Dictionary = {}
	var blue_total: int = 1
	var h_wid: String = str(sim.hero.get("weapon_id", ""))
	if not h_wid.is_empty():
		blue_counts[h_wid] = 1
	for al in sim.party_allies:
		blue_total += 1
		var aw: String = str(al.get("weapon_id", ""))
		if not aw.is_empty():
			blue_counts[aw] = int(blue_counts.get(aw, 0)) + 1
	var red_total: int = 0
	for en in sim.monsters:
		if not bool(en.get("is_player_fighter", false)):
			continue
		red_total += 1
		var rw: String = str(en.get("weapon_id", ""))
		if not rw.is_empty():
			red_counts[rw] = int(red_counts.get(rw, 0)) + 1

	var blue_mults: Dictionary = {}
	var b_cap: int = maxi(2, int(floor(float(blue_total) * 0.40)))
	for wid in blue_counts.keys():
		var cnt: int = int(blue_counts[wid])
		blue_mults[wid] = 1.0 if cnt <= b_cap else maxf(0.62, 1.0 - float(cnt - b_cap) * 0.13)

	var red_mults: Dictionary = {}
	var r_cap: int = maxi(2, int(floor(float(red_total) * 0.40)))
	for wid in red_counts.keys():
		var cnt_r: int = int(red_counts[wid])
		red_mults[wid] = 1.0 if cnt_r <= r_cap else maxf(0.62, 1.0 - float(cnt_r - r_cap) * 0.13)

	_mono_mult_cache = {"blue": blue_mults, "red": red_mults}
	_mono_cache_valid = true


func get_mono_weapon_mult(sim, u: Dictionary) -> float:
	## Anti-Mono-Stack GvG Guild Synergy (O(1) cached lookup):
	## - Up to 40% of a guild using the same weapon (e.g. 2/5 in 5v5, 3/8 in 8v8, 4/12 in 12v12) = 1.00x (ZERO penalty!)
	## - Stacking 60%-100% of one weapon applies Redundancy Fatigue (down to 0.62x)!
	if not active or u.is_empty():
		return 1.0
	var side: String = sim.get_unit_side(u)
	var wid: String = str(u.get("weapon_id", ""))
	if wid.is_empty() or (side != "blue" and side != "red"):
		return 1.0
	if not _mono_cache_valid:
		rebuild_mono_weapon_cache(sim)
	var side_map: Dictionary = _mono_mult_cache.get(side, {})
	return float(side_map.get(wid, 1.0))
