class_name CombatSim
extends RefCounted
## Pure Server-Ready Combat & Party Dev Simulation Engine (V4 — Albion x Ragnarok Feel!).
## Features:
## - 2 Focused Skills per Weapon ([Q/1] Builder + [E/2] 3-Stack Burst Finisher) + Head/Chest/Boots + 1 Potion Slot!
## - Smooth Velocity Slide for Dash / Knockback / Pull / Backstep (ZERO 1-frame teleport snapping!)
## - Smooth 3D Visual Facing (`visual_facing` via lerp_angle), Input Buffer (0.16s), Dash Cancels Attack Recovery!
## - Stun/Pull/Knockback INTERRUPTS Monster Red Telegraphs (`⚡ ขัดสกิลสำเร็จ!`)
## - Soft Unit Separation (20 Mobs NEVER overlap into 1 blob!) + Synced Hit-Frames + Real Flying Projectiles!
## - Empty Wide Sandbox Map + Mass Mob Spawner by Level Range + Smart 5-Man Party AI!

const MonsterReg := preload("res://scripts/data/monster_registry.gd")
const MonsterSkills := preload("res://scripts/data/monster_skills_data.gd")
const EquipReg := preload("res://scripts/data/equipment_registry.gd")
const CraftSimScript := preload("res://scripts/sim/crafting_forge_sim.gd")
const RouletteScript := preload("res://scripts/sim/roulette_buff_sim.gd")
const WalkStyleScript := preload("res://scripts/sim/walk_style_sim.gd")
const GvgSimScript := preload("res://scripts/sim/gvg_siege_sim.gd")
const RoadSimScript := preload("res://scripts/sim/leveling_road_sim.gd")
const HumanBrain := preload("res://scripts/sim/human_fighter_brain.gd")
const TelemetryScript := preload("res://scripts/sim/combat_telemetry_logger.gd")
const DropData := preload("res://scripts/data/progression_drop_data.gd")
const SpatialGridScript := preload("res://scripts/sim/spatial_grid_2d.gd")
const StatAllocScript := preload("res://scripts/data/stat_allocation_data.gd")
const MechReg := preload("res://scripts/data/mech_registry.gd")

const ARENA_W: float = 24.0
const ARENA_H: float = 16.0
const ARENA_PAD: float = 0.85
const RIFLE_CHARGE_NARROW_ENABLED: bool = false # Classic wide fan by default; set true anytime to re-enable sniper-focus narrowing!
const DODGER_GRACE_SEC: float = 0.08 # +80ms Favor-the-Dodger!
const HITSTOP_SEC: float = 0.036     # Crisp local hit-stop (never Engine.time_scale!)
const OOC_REGEN_DELAY: float = 4.0
const PVP_OOC_REGEN_DELAY: float = 10.0 # Prevents 4s hit-and-run OOC regen cheese in PvP!
const _PLAYER_TIMER_KEYS: Array[String] = [
	"stand_left", "swing_lock_t", "whirlwind_t", "boot_anim_t", "chest_anim_t", "heal_anim_t", "perfect_dodge_cd", "perfect_counter_t", "hat_passive_cd",
	"buff_dash_sprint_t", "buff_next_hit_t", "anti_heal_t", "iframe_t", "combo_reset_t",
	"mech_active_t", "mech_transform_t", "overdrive_active_t", "buff_crit_t", "buff_vanish_t",
	"buff_lifesteal_t", "buff_dr_t", "buff_frenzy_t", "buff_swift_t"
]

const PILLARS: Array[Dictionary] = [
	{"pos": Vector2(6.5, 4.5), "r": 1.05},
	{"pos": Vector2(17.5, 4.5), "r": 1.05},
	{"pos": Vector2(6.5, 11.5), "r": 1.05},
	{"pos": Vector2(17.5, 11.5), "r": 1.05},
]

var craft_sim: CraftSimScript
var roulette: RouletteScript
var walk_style: WalkStyleScript
var gvg_sim: GvgSimScript
var road_sim: RoadSimScript
var telemetry: TelemetryScript
var spatial_grid: SpatialGridScript
var ro_stats: StatAllocScript
var _spatial_ready: bool = false
var _spatial_unit_count: int = -1
var _sep_scratch: Array = []
var _loadout_stats_cache: Dictionary = {}
var _hero_stats_cache: Dictionary = {}
var _hero_stats_key: String = ""
var _tick_parity: int = 0
var rng: RandomNumberGenerator = RandomNumberGenerator.new()

# Dynamic Arena Dimensions (24x16 normal rooms, 32x22 wide empty sandbox, 88x88 3D Island!)
var arena_w: float = 24.0
var arena_h: float = 16.0
var use_pillars: bool = true
var island_mode: bool = false
var external_obstacles: Array[Dictionary] = [] # [{pos: Vector2, r: float}]
var _obs_grid: Dictionary = {} # Vector2i(cell) -> PackedInt32Array of obstacle indices (O(1) collision!)
var _obs_pos: PackedVector2Array = PackedVector2Array()
var _obs_rad: PackedFloat32Array = PackedFloat32Array()
var _obs_grid_sig: int = -1
var landmark_collider: Callable = Callable() # Optional elevation-aware wall/bridge/water/chasm resolver!
var island_center: Vector2 = Vector2.ZERO
var island_radius: float = 0.0
var safe_zone_rect: Rect2 = Rect2()

# Control & Training Modes
var control_mode: String = "hero_vs_ai" # "hero_vs_ai" | "monster_vs_ai" | "ai_vs_ai" | "sandbox_dual"
var controlled_target: String = "hero"  # "hero" | "monster"
var controlled_monster_uid: int = -1
var player_unit_uid: int = 0            # 0 = original Hero, >0 = ANY Blue Ally or Red Fighter!
var sim_speed: float = 1.0
var free_cast_mode: bool = false
var show_hitboxes: bool = false
var show_pvp_dummy: bool = false
var active_affix_idx: int = -1
var combat_started: bool = false
var server_human_input_mode: bool = false # True on Live Online Server: players driven by NetProtocol commands, NOT local AI bots!
var party_stance: String = "follow"     # "follow" | "free"
var last_wave_band: String = "lv13_34"
var last_wave_count: int = 10

# Current Room State
var current_room_id: String = "duel_1v1"
var selected_duel_monster_id: String = "leaf_slime"

# Units & Active Combat Objects
var hero: Dictionary = {}
var pvp_dummy: Dictionary = {}
var party_allies: Array[Dictionary] = []
var monsters: Array[Dictionary] = []
var online_pvp_proxies: Array[Dictionary] = [] # Live remote PvP/GvG enemies for 1:1 exact skill hit detection!
var online_pvp_hits_out: Array[Dictionary] = [] # Drained by iron_crypt_main.gd -> online_ws.send_pvp_hit(...)
var online_pvp_scale: float = 0.80
var telegraphs: Array[Dictionary] = []
var active_channels: Array[Dictionary] = []
var pending_attacks: Array[Dictionary] = []
var projectiles: Array[Dictionary] = []
var heal_zones: Array[Dictionary] = [] # Active emerald healing zones (herbal_coat)
var rain_zones: Array[Dictionary] = [] # Active skyward bullet-rain + slow rune zones (rifle_e / plasma_cannon_e)
var player_charge_broken: bool = false
var slash_fx: Array[Dictionary] = []
var skill_vfx: Array[Dictionary] = []
var hit_sparks: Array[Dictionary] = []
var death_fx: Array[Dictionary] = []
var damage_numbers: Array[Dictionary] = []
var pending_visual_hits: Array[Dictionary] = [] # Lightweight staggered visual multi-hit digits (ZERO extra 3D VFX / hitboxes!)
var loot_drops: Array[Dictionary] = []
var loot_notifications: Array[Dictionary] = [] # Fed into RO Top Acquired Strip & Bottom-Left Loot Box!
var buff_orbs: Array[Dictionary] = []
var sfx_events: Array[String] = []
var pending_slot_spin: Dictionary = {}
var pet_state: Dictionary = {
	"pos": Vector2(4.0, 7.0), "vel": Vector2.ZERO, "bob": 0.0,
	"facing": 0.65, "bank": 0.0, "pitch": 0.0, "look_ang": 0.65, "look_t": 1.8,
	"swoop_target": Vector2(-1, -1),
}

# Live Metrics & Combat Log
var sim_time: float = 0.0
var fight_elapsed: float = 0.0
var total_hero_dmg: float = 0.0
var total_dodges: int = 0
var _next_mob_uid: int = 1
var _next_ally_uid: int = 1000
var _next_vfx_uid: int = 1
var _dmg_arc_toggle: int = 1
var _ro_combo_tracker: Dictionary = {}
var _affix_timer: float = 0.0
var recent_events: Array[String] = []
var auto_attack_uid: int = -1
var screen_shake_mag: float = 0.0

# === ACTION COMBAT JUICE STATE (Combo Style Rank, Multi-Kill, Witch-Time Flash, Zoom Pulse, Dying Mobs) ===
var combo_hits: int = 0
var combo_timer: float = 0.0
var combo_pop_t: float = 0.0
var combo_rank_tier: int = 0
var combo_rank_flash_t: float = 0.0
var multi_kill_count: int = 0
var multi_kill_timer: float = 0.0
var multi_kill_banner_txt: String = ""
var multi_kill_banner_t: float = 0.0
var multi_kill_banner_col: Color = Color(1.0, 0.86, 0.24)
var perfect_dodge_flash_t: float = 0.0
var cam_zoom_pulse_t: float = 0.0
var cam_zoom_pulse_dur: float = 0.34
var cam_zoom_pulse_amp: float = 0.0
var _last_zoom_pulse_t: float = -9.0
var dying_mobs: Array[Dictionary] = []


func _init() -> void:
	rng.seed = 20261204
	craft_sim = CraftSimScript.new()
	roulette = RouletteScript.new()
	walk_style = WalkStyleScript.new()
	gvg_sim = GvgSimScript.new()
	road_sim = RoadSimScript.new()
	telemetry = TelemetryScript.new()
	spatial_grid = SpatialGridScript.new(6.0)
	ro_stats = StatAllocScript.new()
	_init_hero()
	_init_pvp_dummy()
	load_room("duel_1v1", "leaf_slime")


func _alloc_unit_uid(is_ally: bool) -> int:
	if is_ally:
		var u: int = _next_ally_uid
		_next_ally_uid += 1
		return u
	var m_u: int = _next_mob_uid
	_next_mob_uid += 1
	return m_u


func _log_ev(msg: String) -> void:
	recent_events.push_front(msg)
	if recent_events.size() > 8:
		recent_events.resize(8)


func _push_sfx(sfx_id: String) -> void:
	if sfx_events.size() < 12:
		sfx_events.append(sfx_id)


func _push_skill_vfx(d: Dictionary) -> void:
	d["vid"] = _next_vfx_uid
	_next_vfx_uid += 1
	skill_vfx.append(d)


func _push_slash_fx(d: Dictionary) -> void:
	d["vid"] = _next_vfx_uid
	_next_vfx_uid += 1
	slash_fx.append(d)


static func _get_weapon_muzzle(u: Dictionary, aim_dir: Vector2, in_mech: bool, w_id: String) -> Dictionary:
	## Exact right-hand barrel / staff-tip / weapon-tip world spawn offset matching 3D Hero & Mech rigs!
	var upos: Vector2 = u["pos"] as Vector2
	var d_n: Vector2 = aim_dir.normalized() if aim_dir.length_squared() > 0.0001 else Vector2.RIGHT
	var right_d := Vector2(-d_n.y, d_n.x)
	var fwd_off: float = 0.70 if in_mech else 0.50
	var lat_off: float = 0.20 if in_mech else 0.14
	var my: float = (0.86 if w_id == "tide_staff" else 0.76) if in_mech else (0.64 if w_id == "tide_staff" else 0.52)
	return {"pos": upos + d_n * fwd_off + right_d * lat_off, "y": my}


static func compute_rifle_charge_focus(sid: String, base_range: float, base_rad: float, base_arc_deg: float, ch_r: float) -> Dictionary:
	## Reversible Rifle RMB/Q Sniper-Focus Charge (`RIFLE_CHARGE_NARROW_ENABLED`):
	## - Applies ONLY to Right-Click / Q Cone (`rifle_w` / `plasma_fan_q`): narrows fan angle (`92° -> ~33°`) while stretching reach up to `+32%`.
	## - Shift / E Shot (`rifle_e` / `plasma_cannon_e`) stays 100% classic!
	## - Damage cap stays 100% unchanged (`+15%` Stage 1 / `+35%` PvE or `+25%` PvP Stage 2 -> zero damage inflation!).
	var c: float = clampf(ch_r, 0.0, 1.0)
	if not RIFLE_CHARGE_NARROW_ENABLED:
		return {"active": false}
	if sid in ["rifle_w", "plasma_fan_q"]:
		return {
			"active": true,
			"range_eff": base_range * lerpf(1.00, 1.32, c),
			"rad_eff": base_rad * lerpf(1.00, 1.32, c),
			"arc_deg": lerpf(base_arc_deg, maxf(26.0, base_arc_deg * 0.36), c),
			"line_hw_scale": 1.0,
			"hit_rad": 0.72,
			"proj_speed_mult": 1.0,
		}
	return {"active": false}


static func _get_gvg_aoe_cap(sid: String) -> int:
	## GvG/PvP AoE Target Cap: Tank Hammer/Mech Vanguard AoE = 8 targets; DPS AoE = 6 targets (prevents 50v50+ instant clump melt!)
	if sid in ["hammer_w", "hammer_e", "mech_minigun_q", "mech_quake_e"]:
		return 8
	return 6


static func _set_skill_cd_hold(u: Dictionary, slot_idx: int, hold_sec: float) -> void:
	## Holds the cooldown countdown during the skill's release/channel animation so full CD begins right when the animation ends!
	if slot_idx < 0:
		return
	var holds: Array = u.get("skill_cd_hold", [])
	while holds.size() < 7:
		holds.append(0.0)
	if slot_idx < holds.size():
		holds[slot_idx] = maxf(0.0, hold_sec)
	u["skill_cd_hold"] = holds


func drain_sfx_events() -> Array[String]:
	if sfx_events.is_empty():
		return []
	var out: Array[String] = sfx_events.duplicate()
	sfx_events.clear()
	return out


func drain_loot_notifications() -> Array[Dictionary]:
	if loot_notifications.is_empty():
		return []
	var out: Array[Dictionary] = loot_notifications.duplicate()
	loot_notifications.clear()
	return out


func _spawn_hit_sparks(pos: Vector2, dir: Vector2, col: Color, count: int = 7, is_big: bool = false) -> void:
	if hit_sparks.size() > 64:
		return
	var base_a: float = dir.angle() if dir.length_squared() > 0.001 else 0.0
	hit_sparks.append({
		"kind": "ring", "pos": pos, "vel": Vector2.ZERO,
		"col": col, "size": 1.35 if is_big else 0.85, "life": 0.24, "max_life": 0.24,
	})
	for _i in range(count):
		var a: float = base_a + rng.randf_range(-1.35, 1.35)
		var spd: float = rng.randf_range(2.8, 6.8 if is_big else 5.0)
		hit_sparks.append({
			"kind": "spark", "pos": pos, "vel": Vector2(cos(a), sin(a)) * spd,
			"col": col.lerp(Color.WHITE, rng.randf_range(0.15, 0.65)),
			"size": rng.randf_range(3.0, 6.2 if is_big else 4.5),
			"life": rng.randf_range(0.18, 0.34), "max_life": 0.34,
		})


func _init_hero() -> void:
	var st: Dictionary = craft_sim.compute_hero_stats()
	var w_it: Dictionary = craft_sim.equipped["weapon"]
	hero = {
		"uid": 0, "team": "hero", "is_player_fighter": true, "guild_side": "blue",
		"name_th": "อัศวินผู้ปลุกหุ่นรูน",
		"weapon_id": str(w_it.get("item_id", "cutlass")),
		"head_id": str(craft_sim.equipped["head"].get("item_id", "ghost_hood")),
		"chest_id": str(craft_sim.equipped["chest"].get("item_id", "pirate_coat")),
		"boots_id": str(craft_sim.equipped["boots"].get("item_id", "captain_boots")),
		"pet_id": str(craft_sim.equipped["pet"].get("item_id", "clockwork_parrot")),
		"gear_tier": int(w_it.get("tier", 1)), "gear_plus": int(w_it.get("plus", 0)),
		"skills": (st["weapon_def"] as Dictionary).get("skills", []),
		"col": Color(0.26, 0.72, 1.0), "accent": (st["weapon_def"] as Dictionary).get("accent", Color(1.0, 0.84, 0.30)),
		"pos": Vector2(5.5, 8.0), "vel": Vector2.ZERO, "facing": 0.0, "visual_facing": 0.0, "radius": 0.55,
		"move_target": Vector2(-1.0, -1.0),
		"slide_vel": Vector2.ZERO, "slide_t": 0.0, "slide_wall_slam": false, "slide_attacker": {},
		"max_hp": int(st["max_hp"]), "hp": int(st["max_hp"]), "shield": 0.0,
		"dmg": float(st["dmg"]), "armor": float(st["armor"]), "move_spd": float(st["move_spd"]),
		"atk_cd_base": float(st["atk_cd"]), "atk_cd": 0.0, "atk_range": float(st["atk_range"]),
		"is_ranged": bool(st["is_ranged"]), "stand_time": float(st["stand_time"]), "stand_left": 0.0,
		"swing_lock_t": 0.0, "whirlwind_t": 0.0, "perfect_dodge_cd": 0.0, "perfect_counter_t": 0.0,
		"combo_step": 0, "combo_reset_t": 0.0,
		"hit_recoil_t": 0.0, "hit_recoil_dir": Vector2.ZERO, "hit_flash_t": 0.0,
		"mech_id": MechReg.get_mech_for_weapon(str(w_it.get("item_id", "cutlass"))), "mech_skin": 0, "mech_gauge": 0.0, "mech_active_t": 0.0, "mech_transform_t": 0.0, "mech_transform_swapped": false, "mech_max_t": 18.0, "mech_ready_announced": false,
		"atk_anim_t": 0.0, "atk_anim_dur": 0.42, "atk_anim_step": 1, "atk_cd_last": float(st["atk_cd"]),
		"skill_anim_t": 0.0, "skill_anim_dur": 0.45,
		"buffered_skill": -1, "buffered_aim": Vector2.ZERO, "buffered_t": 0.0,
		"skill_cds": [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0], # [0=Q, 1=E, 2=Compat, 3=Head, 4=Chest, 5=Dash, 6=Potion]
		"skill_cd_hold": [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0], # Holds CD countdown until release/channel animation finishes!
		"skill_max_cds": [4.4, 10.4, 1.0, 1.0, 18.5, 6.5, 14.0],
		"overdrive": 0.0, "overdrive_active_t": 0.0,
		"iframe_t": 0.0, "hitstop_t": 0.0, "hurt_flash": 0.0, "walk_phase": 0.0, "is_moving": false,
		"stun_t": 0.0, "slow_t": 0.0, "heavy_slow_t": 0.0, "armor_break_t": 0.0, "cc_dr_stack": 0, "cc_dr_t": 0.0, "cc_immune_t": 0.0,
		"buff_crit_t": 0.0, "buff_vanish_t": 0.0, "buff_lifesteal_t": 0.0,
		"buff_dr_t": 0.0, "buff_frenzy_t": 0.0, "buff_swift_t": 0.0,
		"buff_dash_sprint_t": 0.0, "hat_passive_cd": 0.0,
		"charging_slow": false, "charge_ratio": 0.0,
		"ai_charge_slot": -1, "ai_charge_t": 0.0, "ai_charge_goal": 0.0, "ai_charge_aim": Vector2.ZERO,
		"ai_strafe_dir": 1.0, "ai_strafe_t": 0.0, "lane_idx": 0, "casting_t": 0.0,
		"last_combat_t": -99.0, "afterimages": [], "alive": true,
	}
	pet_state["pos"] = hero["pos"] + Vector2(-0.72, 0.48)


func _init_pvp_dummy() -> void:
	pvp_dummy = {
		"uid": -10, "team": "dummy", "name_th": "ผู้เล่นจำลอง (เช็กชุด 100%)",
		"pos": Vector2(4.2, 4.2), "facing": 0.4, "visual_facing": 0.4, "radius": 0.55,
		"slide_vel": Vector2.ZERO, "slide_t": 0.0, "slide_wall_slam": false, "slide_attacker": {},
		"max_hp": 1400, "hp": 1400, "walk_phase": 0.0, "hurt_flash": 0.0,
		"loadout": {
			"weapon_id": "brass_hammer", "weapon_tier": 5, "weapon_plus": 10,
			"head_id": "steam_goggles", "chest_id": "brass_plate", "boots_id": "gear_boots",
			"pet_id": "mini_naga", "walk_style": "weapon_shoulder",
		},
	}


func get_hero_ro_bonuses() -> Dictionary:
	if ro_stats == null:
		return StatAllocScript.new().compute_bonuses(false)
	return ro_stats.compute_bonuses(_has_pvp_context())


func sync_hero_stats_from_gear(refill_hp: bool = false) -> void:
	var st: Dictionary = craft_sim.compute_hero_stats()
	var rb: Dictionary = get_hero_ro_bonuses()
	var wid_now: String = str(craft_sim.equipped["weapon"].get("item_id", ""))
	var ro_dmg_m: float = float(rb["magic_dmg_mult"]) if wid_now == "tide_staff" else (float(rb["ranged_dmg_mult"]) if wid_now == "steam_rifle" else (maxf(float(rb["melee_dmg_mult"]), float(rb["ranged_dmg_mult"])) if wid_now == "harpoon" else float(rb["melee_dmg_mult"])))
	var old_max: int = maxi(1, int(hero["max_hp"]))
	var ratio: float = float(hero["hp"]) / float(old_max)
	var lv_hp: int = road_sim.get_hero_level_bonus_hp() if road_sim != null else 0
	var lv_atk: float = road_sim.get_hero_level_bonus_atk() if road_sim != null else 0.0
	var gvg_hp_m: float = gvg_sim.SIEGE_HP_MULT if (gvg_sim != null and gvg_sim.active) else 1.0
	var new_max: int = int(round(float(int(st["max_hp"]) + lv_hp) * float(rb["hp_mult"]) * gvg_hp_m))
	hero["max_hp"] = new_max
	hero["hp"] = new_max if refill_hp else clampi(int(round(ratio * float(new_max))), 1, new_max)
	hero["dmg"] = (float(st["dmg"]) + lv_atk) * ro_dmg_m
	hero["armor"] = float(st["armor"]) + float(rb["armor_add"])
	hero["move_spd"] = float(st["move_spd"]) * float(rb["move_spd_mult"])
	hero["atk_cd_base"] = float(st["atk_cd"]) / maxf(0.5, float(rb["aspd_mult"]))
	hero["aspd_mult"] = float(rb["aspd_mult"])
	hero["atk_range"] = float(st["atk_range"])
	hero["is_ranged"] = bool(st["is_ranged"])
	hero["stand_time"] = float(st["stand_time"]) * float(rb["stand_trim_mult"])
	hero["weapon_id"] = str(craft_sim.equipped["weapon"].get("item_id", "cutlass"))
	hero["mech_id"] = MechReg.get_mech_for_weapon(str(hero["weapon_id"]))
	hero["head_id"] = str(craft_sim.equipped["head"].get("item_id", "ghost_hood"))
	hero["chest_id"] = str(craft_sim.equipped["chest"].get("item_id", "pirate_coat"))
	hero["boots_id"] = str(craft_sim.equipped["boots"].get("item_id", "captain_boots"))
	hero["pet_id"] = str(craft_sim.equipped["pet"].get("item_id", "clockwork_parrot"))
	hero["gear_tier"] = int(craft_sim.equipped["weapon"].get("tier", 1))
	hero["gear_plus"] = int(craft_sim.equipped["weapon"].get("plus", 0))
	hero["skills"] = (st["weapon_def"] as Dictionary).get("skills", [])
	hero["accent"] = (st["weapon_def"] as Dictionary).get("accent", Color(1.0, 0.84, 0.30))
	if not hero.has("skill_max_cds"):
		hero["skill_max_cds"] = [4.4, 10.4, 1.0, 1.0, 18.5, 6.5, 14.0]


func _spawn_monster_unit(monster_id: String, pos: Vector2, ench_tier: int = 0) -> Dictionary:
	var reg: Dictionary = MonsterReg.get_monster(monster_id)
	if reg.is_empty():
		reg = MonsterReg.get_monster("leaf_slime")
	var skills: Array[Dictionary] = MonsterSkills.get_skills_for(monster_id)
	var ench: Dictionary = MonsterReg.ENCHANTED_TIERS[clampi(ench_tier, 0, 4)]
	var cat: String = str(reg.get("category", "normal"))
	var base_hp: int = int(reg.get("base_hp", 180))
	# Fair 0-skill vs 1-skill HP rule + Robust Charge-Era PvE Tuning (keeps full 2-Stage Charge power while making mobs exciting!)
	var sk_hp_factor: float = 1.15 if (cat == "normal" and skills.is_empty()) else (0.85 if cat == "normal" else 1.0)
	var scaled_hp: int = int(round(float(base_hp) * 3.45 * sk_hp_factor * float(ench["hp_mult"])))
	if cat == "elite":
		scaled_hp = int(round(float(base_hp) * 4.25 * float(ench["hp_mult"])))
	elif cat == "boss":
		scaled_hp = clampi(int(round(float(base_hp) * 0.65)), 13500, 21500)
	var mob_lv: int = int(reg.get("lv_max", 5))
	var dmg_tier_m: float = 1.65 if cat == "elite" else (1.48 if (cat == "normal" and mob_lv >= 13) else (1.40 if cat == "boss" else 1.30))
	var base_dmg: float = float(reg.get("base_dmg", 18)) * float(ench["dmg_mult"]) * dmg_tier_m
	var uid: int = _next_mob_uid
	_next_mob_uid += 1
	var cds: Array[float] = []
	for si in range(skills.size()):
		# Stagger initial AI skill CDs (1.4-3.8s) so packs stay lively without overlapping 15 circles at once!
		cds.append(rng.randf_range(1.4, 3.8) + float(si) * 1.5)
	var m_rad: float = 0.95 if cat == "boss" else (0.72 if cat == "elite" else 0.54)
	var boss_p_mult: float = (1.0 + 0.25 * float(party_allies.size())) if (cat == "boss" and not gvg_sim.active) else 1.0
	var final_hp: int = int(round(float(scaled_hp) * boss_p_mult))
	var has_stagger: bool = (cat in ["elite", "boss"]) or (mob_lv >= 18) or (str(reg["id"]) in ["moss_shield_bear", "tusk_boar", "bamboo_spear_spirit"])
	var stag_max: float = 220.0 if cat == "boss" else (150.0 if cat == "elite" else (100.0 if has_stagger else 0.0))
	return {
		"uid": uid, "team": "monster", "monster_id": str(reg["id"]),
		"name_th": str(reg["name_th"]), "category": cat, "role": str(reg.get("role", "melee")),
		"lv": mob_lv,
		"shape": str(reg.get("placeholder_shape", "slime")),
		"col": reg.get("placeholder_color", Color(0.42, 0.88, 0.44)),
		"enchant_tier": ench_tier, "enchant_col": ench["aura_col"],
		"pos": pos, "home_pos": pos, "vel": Vector2.ZERO, "facing": PI, "visual_facing": PI, "radius": m_rad,
		"move_target": Vector2(-1.0, -1.0),
		"slide_vel": Vector2.ZERO, "slide_t": 0.0, "slide_wall_slam": false, "slide_attacker": {},
		"base_max_hp": scaled_hp, "max_hp": final_hp, "hp": final_hp, "dmg": base_dmg,
		"stagger_max": stag_max, "stagger_hp": stag_max, "broken_t": 0.0,
		"hit_recoil_t": 0.0, "hit_recoil_dir": Vector2.ZERO, "hit_flash_t": 0.0,
		"armor": 26.0 if cat == "boss" else (18.0 if cat == "elite" else 9.0),
		"move_spd": clampf(float(reg.get("move_spd", 2.8)) * (0.66 if str(reg.get("role", "")) in ["charger", "assassin", "fast"] else 0.58), 1.45, 2.05),
		"atk_cd_base": 1.28 if cat == "boss" else 1.35, "atk_cd": rng.randf_range(0.4, 0.9),
		"atk_range": 5.8 if str(reg.get("role", "")) == "ranged" else (2.6 if cat == "boss" else 1.85),
		"skills": skills, "skill_cds": cds,
		"enraged": false, "hitstop_t": 0.0, "hurt_flash": 0.0, "walk_phase": 0.0, "is_moving": false,
		"atk_anim_t": 0.0, "atk_anim_dur": 0.38,
		"stun_t": 0.0, "slow_t": 0.0, "heavy_slow_t": 0.0, "armor_break_t": 0.0, "cc_dr_stack": 0, "cc_dr_t": 0.0,
		"ai_state": "chase", "casting_t": 0.0, "alive": true, "aggro_radius": 999.0,
		"drops": reg.get("drops", []),
	}


# ==================== MASS MOB SPAWNER & 5-MAN PARTY AI SPAWNER ====================
func spawn_mob_wave(lv_band: String, count: int) -> String:
	last_wave_band = lv_band
	last_wave_count = count
	var pool: Array[String] = []
	for md in MonsterReg.get_all():
		var lv_max: int = int(md["lv_max"])
		var cat: String = str(md["category"])
		match lv_band:
			"lv1_12":
				if cat == "normal" and lv_max <= 12: pool.append(str(md["id"]))
			"lv13_34":
				if cat == "normal" and lv_max >= 13 and lv_max <= 34: pool.append(str(md["id"]))
			"lv35_46":
				if cat == "elite": pool.append(str(md["id"]))
			"lv47_55":
				if cat == "boss": pool.append(str(md["id"]))
			_:
				pool.append(str(md["id"]))
	if pool.is_empty():
		pool = ["leaf_slime"]

	var hpos: Vector2 = hero["pos"]
	var spawned: int = 0
	for i in range(count):
		if monsters.size() >= 36:
			break
		var mid: String = pool[(monsters.size() + i) % pool.size()]
		var ang: float = rng.randf_range(-0.95, 0.95)
		var dist: float = rng.randf_range(5.8, minf(12.5, arena_w * 0.44))
		var sp_p: Vector2 = Vector2(
			clampf(hpos.x + cos(ang) * dist, ARENA_PAD + 1.2, arena_w - ARENA_PAD - 1.2),
			clampf(hpos.y + sin(ang) * dist, ARENA_PAD + 1.2, arena_h - ARENA_PAD - 1.2)
		)
		var ench: int = 1 if (lv_band == "lv13_34" and rng.randf() < 0.20) else 0
		var m: Dictionary = _spawn_monster_unit(mid, sp_p, ench)
		monsters.append(m)
		spawned += 1
	if controlled_monster_uid < 0 and not monsters.is_empty():
		controlled_monster_uid = int(monsters[0]["uid"])
	var band_names: Dictionary = {"lv1_12": "Lv.1–12", "lv13_34": "Lv.13–34", "lv35_46": "อีลิท Lv.35–46", "lv47_55": "บอส Lv.47–55"}
	var msg: String = "🌊 เสกมอน %s เพิ่ม +%d ตัว! (รวมในสนาม %d ตัว)" % [str(band_names.get(lv_band, lv_band)), spawned, _count_alive_monsters()]
	_log_ev(msg)
	return msg


func clear_all_monsters() -> void:
	monsters.clear()
	telegraphs.clear()
	active_channels.clear()
	pending_attacks.clear()
	projectiles.clear()
	heal_zones.clear()
	rain_zones.clear()
	controlled_monster_uid = -1


func spawn_party_ally(weapon_id: String) -> Dictionary:
	if party_allies.size() >= 4:
		return {}
	var role_names: Dictionary = {
		"brass_hammer": "แทงค์ค้อน (เพื่อน)", "cutlass": "นักดาบ (เพื่อน)",
		"harpoon": "มือฉมวก (เพื่อน)", "steam_rifle": "มือปืน (เพื่อน)", "tide_staff": "จอมเวท (เพื่อน)"
	}
	var idx: int = party_allies.size()
	var off: Vector2 = Vector2(-1.8 - float(idx % 2) * 1.1, -2.0 + float(idx) * 1.4)
	var pos: Vector2 = Vector2(
		clampf((hero["pos"] as Vector2).x + off.x, ARENA_PAD + 1.0, arena_w - ARENA_PAD - 1.0),
		clampf((hero["pos"] as Vector2).y + off.y, ARENA_PAD + 1.0, arena_h - ARENA_PAD - 1.0)
	)
	var w_def: Dictionary = EquipReg.get_item_def("weapon", weapon_id)
	# Full Real-Player Fighter at Equal Tier 1 +0 Starter Class Gear!
	var ally: Dictionary = gvg_sim._make_gvg_fighter(self, "ally", weapon_id, str(role_names.get(weapon_id, "เพื่อน AI")), pos, idx % 3, w_def.get("color", Color(0.42, 0.88, 1.0)) as Color, false, 1, 0)
	ally["is_gvg_fighter"] = false
	ally["is_player_fighter"] = true
	ally["iframe_t"] = 0.0
	party_allies.append(ally)
	_sync_boss_party_scaling()
	return ally


func _sync_boss_party_scaling() -> void:
	## Dynamic Party Boss Scaling: Solo=1.0x HP, +25% per Party Ally (Party 5 = 2.0x HP) — zero side effects on Solo!
	if gvg_sim.active:
		return
	var p_mult: float = 1.0 + 0.25 * float(party_allies.size())
	for m in monsters:
		if str(m.get("category", "")) == "boss":
			var b_hp: int = int(m.get("base_max_hp", int(m["max_hp"])))
			var old_max: int = maxi(1, int(m["max_hp"]))
			var frac: float = float(m["hp"]) / float(old_max)
			var n_max: int = int(round(float(b_hp) * p_mult))
			m["max_hp"] = n_max
			m["hp"] = clampi(int(round(frac * float(n_max))), 1, n_max) if bool(m["alive"]) else 0


func spawn_full_party_5() -> String:
	clear_party()
	var my_w: String = str(craft_sim.equipped["weapon"].get("item_id", "cutlass"))
	var order: Array[String] = ["brass_hammer", "harpoon", "steam_rifle", "tide_staff", "cutlass"]
	for wid in order:
		if party_allies.size() >= 4:
			break
		if wid == my_w:
			continue
		spawn_party_ally(wid)
	_sync_boss_party_scaling()
	return "🤝 เสกปาร์ตี้ AI ครบทีม 5 คนพร้อมลุยแล้ว! (คุณ + เพื่อน AI 4 คน)"


func clear_party() -> void:
	party_allies.clear()
	_sync_boss_party_scaling()


func _count_alive_monsters() -> int:
	if _spatial_ready and spatial_grid != null:
		return spatial_grid.alive_red.size() + spatial_grid.alive_mob.size()
	var c: int = 0
	for m in monsters:
		if bool(m["alive"]): c += 1
	return c


func setup_island_3d_mode(w: float, h: float, center: Vector2, radius: float, obs_list: Array[Dictionary], safe_rect: Rect2, spawn_pos: Vector2) -> void:
	## Opt-in 3D Island Driver Mode — drives `samnam_island_3d.tscn` with 100% identical Combat Lab engine (ZERO impact on Combat Lab!)
	current_room_id = "island_3d"
	gvg_sim.active = false
	road_sim.active = false
	island_mode = true
	arena_w = w; arena_h = h; use_pillars = false
	island_center = center; island_radius = radius
	external_obstacles = obs_list
	safe_zone_rect = safe_rect
	clear_all_monsters()
	slash_fx.clear(); skill_vfx.clear(); hit_sparks.clear(); death_fx.clear()
	damage_numbers.clear()
	pending_visual_hits.clear(); pending_visual_hits.clear(); loot_drops.clear(); sfx_events.clear()
	auto_attack_uid = -1; _spatial_ready = false; combat_started = true
	reset_hero_full()
	hero["pos"] = spawn_pos
	hero["facing"] = -PI * 0.5; hero["visual_facing"] = -PI * 0.5
	pet_state["pos"] = spawn_pos + Vector2(1.45, -0.45)


func spawn_island_monster(monster_id: String, pos: Vector2, aggro_r: float = 8.5) -> Dictionary:
	var m: Dictionary = _spawn_monster_unit(monster_id, pos, 0)
	m["aggro_radius"] = aggro_r
	m["home_pos"] = pos
	m["respawn_t"] = 0.0
	monsters.append(m)
	_sync_boss_party_scaling()
	return m


func _is_in_island_safe_zone(pos: Vector2) -> bool:
	return island_mode and safe_zone_rect.size.x > 0.0 and safe_zone_rect.has_point(pos)


func load_room(room_id: String, duel_monster_id: String = "") -> void:
	island_mode = false
	external_obstacles = []
	island_radius = 0.0
	safe_zone_rect = Rect2()
	current_room_id = room_id
	if not duel_monster_id.is_empty():
		selected_duel_monster_id = duel_monster_id
	gvg_sim.active = false
	road_sim.active = false
	if room_id == "gvg_siege":
		arena_w = gvg_sim.GVG_W; arena_h = gvg_sim.GVG_H; use_pillars = false
	elif room_id == "leveling_road":
		arena_w = road_sim.ROAD_W; arena_h = road_sim.ROAD_H; use_pillars = false
	elif room_id == "empty_sandbox":
		arena_w = 32.0; arena_h = 22.0; use_pillars = false
	else:
		arena_w = ARENA_W; arena_h = ARENA_H; use_pillars = true

	monsters.clear()
	telegraphs.clear()
	active_channels.clear()
	pending_attacks.clear()
	projectiles.clear()
	heal_zones.clear()
	rain_zones.clear()
	slash_fx.clear()
	skill_vfx.clear()
	hit_sparks.clear()
	death_fx.clear()
	dying_mobs.clear()
	damage_numbers.clear()
	pending_visual_hits.clear()
	loot_drops.clear()
	sfx_events.clear()
	combo_hits = 0
	combo_timer = 0.0
	combo_pop_t = 0.0
	combo_rank_tier = 0
	combo_rank_flash_t = 0.0
	multi_kill_count = 0
	multi_kill_timer = 0.0
	multi_kill_banner_t = 0.0
	perfect_dodge_flash_t = 0.0
	cam_zoom_pulse_t = 0.0
	_last_zoom_pulse_t = -9.0
	fight_elapsed = 0.0
	total_hero_dmg = 0.0
	total_dodges = 0
	_affix_timer = 5.0
	combat_started = false
	auto_attack_uid = -1
	_spatial_ready = false
	reset_hero_full()

	# Clear GvG AI fighters when leaving GvG so normal PvE rooms don't inherit 11 GvG allies!
	if room_id != "gvg_siege":
		for i in range(party_allies.size() - 1, -1, -1):
			if bool(party_allies[i].get("is_gvg_fighter", false)):
				party_allies.remove_at(i)

	# Revive existing Party Allies beside Hero!
	for i in range(party_allies.size()):
		var al: Dictionary = party_allies[i]
		al["hp"] = int(al["max_hp"]); al["alive"] = true
		al["stun_t"] = 0.0; al["slow_t"] = 0.0; al["heavy_slow_t"] = 0.0; al["armor_break_t"] = 0.0; al["slide_t"] = 0.0
		al["pos"] = (hero["pos"] as Vector2) + Vector2(-1.6 - float(i % 2), -1.8 + float(i) * 1.3)

	var room_def: Dictionary = MonsterSkills.LAB_ROOMS[0]
	for rd in MonsterSkills.LAB_ROOMS:
		if str(rd["id"]) == room_id:
			room_def = rd
			break

	var mode: String = str(room_def.get("mode", "1v1"))
	if mode == "gvg":
		gvg_sim.start_match(self, gvg_sim.team_size)
	elif mode == "road":
		road_sim.start_road(self, true)
		for i in range(party_allies.size()):
			party_allies[i]["pos"] = (hero["pos"] as Vector2) + Vector2(-1.2 - float(i % 2) * 0.8, -1.6 + float(i) * 1.0)
	elif mode == "empty":
		hero["pos"] = Vector2(10.0, 11.0)
		pet_state["pos"] = hero["pos"] + Vector2(-1.2, 0.8)
		controlled_monster_uid = -1
		_log_ev("🏝 เข้าสนามเปล่าโล่งกว้าง 32×22! เปิดปุ่ม ③ เสกฝูงมอนและปาร์ตี้ AI ได้อิสระ!")
	elif mode == "1v1":
		var mob: Dictionary = _spawn_monster_unit(selected_duel_monster_id, Vector2(18.0, 8.0), 0)
		monsters.append(mob)
		controlled_monster_uid = int(mob["uid"])
		_log_ev("เข้าห้องดวล 1-1: %s vs %s" % [EquipReg.format_item_name(craft_sim.equipped["weapon"]), str(mob["name_th"])])
	elif mode == "boss_pick":
		var bid: String = selected_duel_monster_id
		var valid_bosses: Array = room_def.get("ids", [])
		if not valid_bosses.has(bid):
			bid = "sea_naga_leviathan"
			selected_duel_monster_id = bid
		var boss_m: Dictionary = _spawn_monster_unit(bid, Vector2(18.0, 8.0), 0)
		monsters.append(boss_m)
		controlled_monster_uid = int(boss_m["uid"])
		_log_ev("เข้าห้องบอสทะเล: ☠ %s (Lv.%d)" % [str(boss_m["name_th"]), int(boss_m["lv"])])
	else:
		var ids: Array = room_def.get("ids", ["leaf_slime"])
		var n: int = ids.size()
		for i in range(n):
			var row: int = i / 2
			var col_i: int = i % 2
			var px: float = 15.2 + float(col_i) * 4.4
			var py: float = 4.2 + float(row) * (7.8 / float(maxi(1, (n + 1) / 2 - 1))) if n > 2 else (6.0 + float(i) * 4.0)
			var et: int = 1 if (i == n - 1 and mode == "sandbox") else 0
			var m: Dictionary = _spawn_monster_unit(str(ids[i]), Vector2(px, clampf(py, 3.0, arena_h - 3.0)), et)
			monsters.append(m)
		if not monsters.is_empty():
			controlled_monster_uid = int(monsters[0]["uid"])
		_log_ev("เข้า %s (%d ตัว)" % [str(room_def["name_th"]), monsters.size()])


func reset_hero_full() -> void:
	sync_hero_stats_from_gear(true)
	hero["pos"] = Vector2(5.5, arena_h * 0.5)
	hero["facing"] = 0.0; hero["visual_facing"] = 0.0
	hero["move_target"] = Vector2(-1.0, -1.0)
	hero["slide_vel"] = Vector2.ZERO; hero["slide_t"] = 0.0
	hero["shield"] = 0.0; hero["atk_cd"] = 0.0
	hero["combo_step"] = 0
	hero["mech_gauge"] = 0.0; hero["mech_active_t"] = 0.0; hero["mech_ready_announced"] = false
	hero["atk_anim_t"] = 0.0; hero["skill_anim_t"] = 0.0
	hero["buffered_skill"] = -1; hero["buffered_t"] = 0.0
	hero["skill_cds"] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	hero["skill_cd_hold"] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	hero["overdrive"] = 0.0; hero["overdrive_active_t"] = 0.0
	hero["iframe_t"] = 0.0; hero["stun_t"] = 0.0; hero["slow_t"] = 0.0; hero["heavy_slow_t"] = 0.0; hero["cc_dr_stack"] = 0; hero["cc_immune_t"] = 0.0
	hero["armor_break_t"] = 0.0; hero["anti_heal_t"] = 0.0; hero["taunted_t"] = 0.0; hero["whirlwind_t"] = 0.0; hero["whirlwind_dur"] = 0.0
	hero["buff_crit_t"] = 0.0; hero["buff_vanish_t"] = 0.0; hero["buff_lifesteal_t"] = 0.0; hero["buff_next_hit_t"] = 0.0
	hero["buff_dr_t"] = 0.0; hero["buff_frenzy_t"] = 0.0; hero["buff_swift_t"] = 0.0; hero["buff_bastion_t"] = 0.0; hero["buff_anchor_t"] = 0.0; hero["buff_medic_sprint_t"] = 0.0; hero["buff_dash_sprint_t"] = 0.0
	hero["alive"] = true; hero["afterimages"] = []
	pet_state["pos"] = (hero["pos"] as Vector2) + Vector2(-1.2, 0.8)


func start_pvp_duel_1v1(enemy_weapon_id: String = "cutlass") -> String:
	## Spawns a 100% Equal Real-Player PvP Bot Fighter (Tier 1 +0 Class Starter Gear + Full Human Brain!)
	load_room("duel_1v1", "leaf_slime")
	monsters.clear()
	party_allies.clear()
	player_unit_uid = 0
	var wd: Dictionary = EquipReg.get_item_def("weapon", enemy_weapon_id)
	var bot_name: String = "⚔ คู่ดวล PvP (%s)" % str(wd.get("name_th", enemy_weapon_id))
	var bot: Dictionary = gvg_sim._make_gvg_fighter(self, "monster", enemy_weapon_id, bot_name, Vector2(17.5, 8.0), 0, Color(1.0, 0.34, 0.28), false, 1, 0)
	bot["is_pvp_duel_bot"] = true
	bot["iframe_t"] = 0.0
	bot["skill_cds"] = [0.6, 2.2, 0.0, 0.0, 0.0, 0.0, 0.0]
	bot["skill_cd_hold"] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	monsters.append(bot)
	controlled_monster_uid = int(bot["uid"])
	combat_started = true
	return "⚔ เริ่มซ้อมดวล PvP 1v1 (ขั้น 1 +0 เท่ากัน!) กับ %s!" % bot_name


func toggle_bicycle() -> String:
	## Pirate Clockwork Bicycle [B]: +65% move speed when out-of-combat (dismounts immediately on hit or attack!)
	if not bool(hero["alive"]):
		return "ต้องยังมีชีวิตอยู่ก่อนครับ"
	if bool(hero.get("on_bicycle", false)):
		hero["on_bicycle"] = false
		_push_sfx("equip")
		return "🚶 ลงจากจักรยานเฟือง"
	if gvg_sim.active:
		return "⚔ ในศึก GvG ขี่จักรยานไม่ได้ครับ!"
	if (sim_time - float(hero["last_combat_t"])) < 2.2:
		return "⚔ ยังติดการต่อสู้อยู่! (รอออกต่อสู้ 2 วิก่อนขึ้นจักรยาน)"
	hero["on_bicycle"] = true
	_push_sfx("dodge")
	return "🚲 ขึ้นจักรยานเฟืองโจรสลัด (+65% ความเร็ว! โดนตีตกทันที)"


func reset_arena() -> void:
	load_room(current_room_id, selected_duel_monster_id)
	_log_ev("🔄 รีเซ็ตเลือด คูลดาวน์ และตำแหน่งทั้งสนามแล้ว!")


func get_unit_side(u: Dictionary) -> String:
	## 3-Faction Separation: "blue" (Hero & Allies), "red" (Enemy Guild/PvP Players), "pve_mob" (Neutral Hostile PvE Monsters/Bosses!)
	var tm: String = str(u.get("team", "hero"))
	if tm == "hero" or tm == "ally":
		return "blue"
	if tm == "pve_mob" or (tm == "monster" and not bool(u.get("is_player_fighter", false))):
		return "pve_mob"
	return "red"


func are_enemies(a: Dictionary, b: Dictionary) -> bool:
	if a.is_empty() or b.is_empty():
		return false
	return get_unit_side(a) != get_unit_side(b)


func get_unit_by_uid(uid: int) -> Dictionary:
	if uid == 0:
		return hero
	if _spatial_ready and spatial_grid != null:
		var cached = spatial_grid.uid_map.get(uid)
		if cached != null:
			return cached as Dictionary
	for al in party_allies:
		if int(al.get("uid", -1)) == uid:
			return al
	for m in monsters:
		if int(m.get("uid", -1)) == uid:
			return m
	return {}


func get_player_unit() -> Dictionary:
	if player_unit_uid == 0:
		return hero
	var found: Dictionary = get_unit_by_uid(player_unit_uid)
	if not found.is_empty():
		return found
	player_unit_uid = 0
	return hero


func is_unit_player_controlled(u: Dictionary) -> bool:
	if u.is_empty() or not is_player_controlling_hero():
		return false
	return int(u.get("uid", -999)) == player_unit_uid


func get_enemy_targets(u: Dictionary) -> Array[Dictionary]:
	var my_side: String = get_unit_side(u)
	if _spatial_ready and spatial_grid != null:
		var out_c: Array[Dictionary] = []
		if my_side == "blue":
			out_c.append_array(spatial_grid.alive_red)
			out_c.append_array(spatial_grid.alive_mob)
			if show_pvp_dummy and int(u.get("uid", -1)) == player_unit_uid:
				out_c.append(pvp_dummy)
			if not online_pvp_proxies.is_empty() and int(u.get("uid", -1)) == player_unit_uid:
				out_c.append_array(online_pvp_proxies)
		elif my_side == "red":
			out_c.append_array(spatial_grid.alive_blue)
			out_c.append_array(spatial_grid.alive_mob)
		else:
			out_c.append_array(spatial_grid.alive_blue)
			out_c.append_array(spatial_grid.alive_red)
		return out_c
	var out: Array[Dictionary] = []
	if my_side == "blue":
		for m in monsters:
			if bool(m.get("alive", false)):
				out.append(m)
		if show_pvp_dummy and int(u.get("uid", -1)) == player_unit_uid:
			out.append(pvp_dummy)
		if not online_pvp_proxies.is_empty() and int(u.get("uid", -1)) == player_unit_uid:
			out.append_array(online_pvp_proxies)
	elif my_side == "red":
		if bool(hero.get("alive", false)):
			out.append(hero)
		for al in party_allies:
			if bool(al.get("alive", false)):
				out.append(al)
		for m in monsters:
			if bool(m.get("alive", false)) and get_unit_side(m) == "pve_mob":
				out.append(m)
	else: # "pve_mob" — hostile to BOTH Blue and Red players equally!
		if bool(hero.get("alive", false)):
			out.append(hero)
		for al in party_allies:
			if bool(al.get("alive", false)):
				out.append(al)
		for m in monsters:
			if bool(m.get("alive", false)) and get_unit_side(m) == "red":
				out.append(m)
	return out


func _ensure_spatial_synced() -> bool:
	if spatial_grid == null:
		return false
	var cur_total: int = 1 + party_allies.size() + monsters.size()
	if (not _spatial_ready) or cur_total != _spatial_unit_count:
		spatial_grid.rebuild_from_sim(self)
		_spatial_ready = true
		_spatial_unit_count = cur_total
	return true


func get_enemy_targets_in_radius(u: Dictionary, center: Vector2, radius: float) -> Array[Dictionary]:
	## O(1) Spatial Hash enemy lookup! Auto-syncs if a unit was spawned mid-tick.
	if radius < 60.0 and _ensure_spatial_synced():
		var my_side: String = get_unit_side(u)
		var out: Array[Dictionary] = spatial_grid.query_enemies_in_box(center, radius, my_side)
		if show_pvp_dummy and my_side == "blue" and int(u.get("uid", -1)) == player_unit_uid:
			if (pvp_dummy["pos"] as Vector2).distance_squared_to(center) <= (radius + 1.0) * (radius + 1.0):
				out.append(pvp_dummy)
		if not online_pvp_proxies.is_empty() and int(u.get("uid", -1)) == player_unit_uid:
			var r_pad2: float = (radius + 1.35) * (radius + 1.35)
			for px in online_pvp_proxies:
				if bool(px.get("alive", true)) and (px["pos"] as Vector2).distance_squared_to(center) <= r_pad2:
					out.append(px)
		return out
	return get_enemy_targets(u)


func get_ally_targets(u: Dictionary) -> Array[Dictionary]:
	var my_side: String = get_unit_side(u)
	if _spatial_ready and spatial_grid != null:
		if my_side == "blue":
			return spatial_grid.alive_blue
		if my_side == "red":
			return spatial_grid.alive_red
		return spatial_grid.alive_mob
	var out: Array[Dictionary] = []
	if my_side == "blue":
		if bool(hero.get("alive", false)):
			out.append(hero)
		for al in party_allies:
			if bool(al.get("alive", false)):
				out.append(al)
	else:
		for m in monsters:
			if bool(m.get("alive", false)) and get_unit_side(m) == my_side:
				out.append(m)
	return out


func get_ally_targets_in_radius(u: Dictionary, center: Vector2, radius: float) -> Array[Dictionary]:
	if radius < 60.0 and _ensure_spatial_synced():
		return spatial_grid.query_allies_in_box(center, radius, get_unit_side(u))
	return get_ally_targets(u)


func _has_pvp_context() -> bool:
	if gvg_sim.active or not online_pvp_proxies.is_empty():
		return true
	if _spatial_ready and spatial_grid != null:
		return not spatial_grid.alive_red.is_empty()
	for m in monsters:
		if bool(m.get("is_player_fighter", false)) and bool(m.get("alive", false)):
			return true
	return false


func _get_small_pvp_dampening_mult() -> float:
	## 1v1 / 2v2 Small-Arena Dampening (PvP ONLY, NEVER affects PvE or GvG!):
	## After 20s in a small duel (<= 6 fighters), reduces heals & shields by -5% every 4s (up to -50%) -> ZERO infinite stalls!
	if gvg_sim.active or road_sim.active or not _has_pvp_context():
		return 1.0
	if (1 + party_allies.size() + monsters.size()) > 6:
		return 1.0
	if fight_elapsed <= 20.0:
		return 1.0
	var steps_d: float = floor((fight_elapsed - 20.0) / 4.0) + 1.0
	return maxf(0.50, 1.0 - steps_d * 0.05)


func _grant_shield(target: Dictionary, raw_shield: float) -> void:
	var damp: float = _get_small_pvp_dampening_mult()
	var max_sh: float = float(target.get("max_hp", 1000)) * 0.35 # 200v200 Guardrail: Shield Cap 35% Max HP!
	var eff_sh: float = minf(max_sh, raw_shield * damp)
	target["shield"] = minf(max_sh, maxf(float(target.get("shield", 0.0)), eff_sh))


func _apply_heal(healer: Dictionary, target: Dictionary, raw_heal: float, is_aoe_heal: bool = false, tag_txt: String = "") -> int:
	if target.is_empty() or not bool(target.get("alive", false)) or raw_heal <= 0.0:
		return 0
	var h_mult: float = 1.0
	if not healer.is_empty():
		var h_st: Dictionary = get_unit_gear_defs(healer)
		h_mult += float((h_st["head_def"] as Dictionary).get("heal_bonus", 0.0))
		h_mult += float((h_st["chest_def"] as Dictionary).get("heal_bonus", 0.0))
		if int(healer.get("uid", -1)) == 0:
			h_mult *= float(get_hero_ro_bonuses()["heal_mult"])
	var eff: float = raw_heal * h_mult
	var is_pvp: bool = _has_pvp_context()
	# Counter Wheel: Pirate Coat Anti-Heal Debuff (-50% healing received!)
	if float(target.get("anti_heal_t", 0.0)) > 0.0:
		eff *= 0.50
	if is_pvp:
		eff *= _get_small_pvp_dampening_mult()
		# Safeguard #1: PvP Self-Heal Penalty (70% self / 100% ally) -> prevents 1v1 immortal healer stall!
		if not healer.is_empty() and int(healer.get("uid", -1)) == int(target.get("uid", -2)):
			eff *= 0.70
		# Safeguard #2 (200v200 Healing Sickness DR): 100% -> 60% -> 30% -> 15% across healers in 3.5s -> stops Multi-Healer Deathball!
		if is_aoe_heal and not healer.is_empty():
			var hrec: Dictionary = target.get("recent_healers", {})
			var huid: int = int(healer.get("uid", -1))
			for hk in hrec.keys():
				if sim_time - float(hrec[hk]) > 3.5:
					hrec.erase(hk)
			var other_cnt: int = 0
			for hk in hrec.keys():
				if int(hk) != huid:
					other_cnt += 1
			hrec[huid] = sim_time
			target["recent_healers"] = hrec
			if other_cnt == 1:
				eff *= 0.60
			elif other_cnt == 2:
				eff *= 0.30
			elif other_cnt >= 3:
				eff *= 0.15
		# Safeguard #3 (ZvZ Anti-Deathball): Max Heal Cap 7.5% Max HP / sec in PvP/GvG (PvE stays 100% uncapped!)
		var cap_per_sec: float = float(target["max_hp"]) * 0.075
		var hwin_t: float = float(target.get("pvp_heal_win_t", -99.0))
		var hwin_amt: float = float(target.get("pvp_heal_win_amt", 0.0))
		if sim_time - hwin_t >= 1.0:
			hwin_t = sim_time
			hwin_amt = 0.0
		var rem_cap: float = maxf(0.0, cap_per_sec - hwin_amt)
		eff = minf(eff, rem_cap)
		target["pvp_heal_win_t"] = hwin_t
		target["pvp_heal_win_amt"] = hwin_amt + eff
		if eff < 1.0:
			return 0
	var amt: int = maxi(1, int(round(eff)))
	var before: int = int(target["hp"])
	target["hp"] = mini(int(target["max_hp"]), before + amt)
	var actual: int = int(target["hp"]) - before
	if amt > 0 and ((not gvg_sim.active) or is_unit_player_controlled(target) or is_unit_player_controlled(healer)):
		# Pure Ragnarok-style green heal number EVEN when HP is already 100% full!
		_spawn_dmg_num(target["pos"] as Vector2, "+%d" % amt, Color(0.30, 0.98, 0.48), false, false, "heal")
	return actual


func get_unit_gear_defs(u: Dictionary) -> Dictionary:
	if int(u.get("uid", -1)) == 0:
		var ew: Dictionary = craft_sim.equipped["weapon"]
		var eh: Dictionary = craft_sim.equipped["head"]
		var ec: Dictionary = craft_sim.equipped["chest"]
		var eb: Dictionary = craft_sim.equipped["boots"]
		var ep: Dictionary = craft_sim.equipped["pet"]
		var hkey: String = "%s|%d|%d|%s|%d|%d|%s|%d|%d|%s|%d|%d|%s" % [
			str(ew.get("item_id", "")), int(ew.get("tier", 1)), int(ew.get("plus", 0)),
			str(eh.get("item_id", "")), int(eh.get("tier", 1)), int(eh.get("plus", 0)),
			str(ec.get("item_id", "")), int(ec.get("tier", 1)), int(ec.get("plus", 0)),
			str(eb.get("item_id", "")), int(eb.get("tier", 1)), int(eb.get("plus", 0)),
			str(ep.get("item_id", "")),
		]
		if hkey != _hero_stats_key or _hero_stats_cache.is_empty():
			_hero_stats_key = hkey
			_hero_stats_cache = craft_sim.compute_hero_stats()
		return _hero_stats_cache
	var wid: String = str(u.get("weapon_id", "cutlass"))
	var hid: String = str(u.get("head_id", "captain_hat"))
	var cid: String = str(u.get("chest_id", "pirate_coat"))
	var bid: String = str(u.get("boots_id", "captain_boots"))
	var pid: String = str(u.get("pet_id", "clockwork_parrot"))
	var u_cached = u.get("_gear_st")
	if u_cached != null and str(u.get("_gear_wid", "")) == wid and str(u.get("_gear_cid", "")) == cid and str(u.get("_gear_hid", "")) == hid and str(u.get("_gear_bid", "")) == bid and str(u.get("_gear_pid", "")) == pid:
		return u_cached as Dictionary
	var gt: int = int(u.get("gear_tier", 1))
	var gp: int = int(u.get("gear_plus", 0))
	var lkey: String = "%s|%s|%s|%s|%d|%d|%s" % [wid, hid, cid, bid, gt, gp, pid]
	var cached = _loadout_stats_cache.get(lkey)
	var res_st: Dictionary
	if cached != null:
		res_st = cached as Dictionary
	else:
		res_st = EquipReg.compute_loadout_stats(wid, hid, cid, bid, gt, gp, pid)
		_loadout_stats_cache[lkey] = res_st
	u["_gear_st"] = res_st
	u["_gear_wid"] = wid
	u["_gear_hid"] = hid
	u["_gear_cid"] = cid
	u["_gear_bid"] = bid
	u["_gear_pid"] = pid
	return res_st


func get_unit_crit_chance(u: Dictionary) -> float:
	var st: Dictionary = get_unit_gear_defs(u)
	var hat_crit: float = 0.14 if str(u.get("head_id", "")) == "steam_goggles" else 0.0
	var roul_c: float = roulette.get_crit_bonus(gvg_sim.active) if int(u.get("uid", -1)) == 0 else 0.0
	var ro_crit: float = float(get_hero_ro_bonuses()["crit_chance_add"]) if int(u.get("uid", -1)) == 0 else 0.0
	var style_c: float = float(get_style_rank_info().get("crit_add", 0.0)) if (int(u.get("uid", -1)) == 0 and not _has_pvp_context()) else 0.0
	return minf(0.85, float(st["crit_chance"]) + hat_crit + roul_c + ro_crit + style_c + (0.35 if float(u.get("buff_crit_t", 0.0)) > 0.0 else 0.0))


func get_unit_charge_speed_mult(u: Dictionary) -> float:
	var hat_ch: float = 0.12 if str(u.get("head_id", "")) == "steam_goggles" else 0.0
	var roul_ch: float = roulette.get_charge_spd_bonus(gvg_sim.active) if int(u.get("uid", -1)) == 0 else 0.0
	var ro_ch: float = float(get_hero_ro_bonuses()["charge_spd_add"]) if int(u.get("uid", -1)) == 0 else 0.0
	return minf(1.36, 1.0 + hat_ch + roul_ch + ro_ch)


func get_unit_eff_atk_range(u: Dictionary) -> float:
	## 100v100 Balanced Mech Rule: keep exact same weapon attack range in Mech form!
	return float(u.get("atk_range", 2.0))


func is_unit_eff_ranged(u: Dictionary) -> bool:
	## 100v100 Balanced Mech Rule: keep exact same weapon melee/ranged identity in Mech form!
	return bool(u.get("is_ranged", false))


func get_unit_eff_move_spd(u: Dictionary) -> float:
	var is_orig_hero: bool = (int(u.get("uid", -1)) == 0)
	var bike_m: float = 1.65 if bool(u.get("on_bicycle", false)) else 1.0
	var charge_m: float = (0.78 if str(u.get("weapon_id", "")) == "cutlass" else 0.65) if bool(u.get("charging_slow", false)) else 1.0
	var spin_m: float = 0.70 if float(u.get("whirlwind_t", 0.0)) > 0.0 else 1.0
	var mech_mv_m: float = MechReg.MECH_MOVE_MULT if float(u.get("mech_active_t", 0.0)) > 0.0 else 1.0
	var roul_spd: float = roulette.get_spd_bonus(gvg_sim.active) if is_orig_hero else 0.0
	var style_mv: float = float(get_style_rank_info().get("move_spd_add", 0.0)) if (is_orig_hero and not gvg_sim.active) else 0.0
	var road_haste: float = road_sim.get_haste_speed_mult(self) if is_orig_hero else 1.0
	var spd: float = float(u.get("move_spd", 1.7)) * bike_m * charge_m * spin_m * mech_mv_m * (
		1.0 + roul_spd + style_mv
		+ (0.18 if float(u.get("buff_swift_t", 0.0)) > 0.0 else 0.0)
		+ (0.30 if float(u.get("buff_dash_sprint_t", 0.0)) > 0.0 else 0.0)
		+ (0.45 if float(u.get("buff_medic_sprint_t", 0.0)) > 0.0 else 0.0)
		+ (0.40 if float(u.get("buff_vanish_t", 0.0)) > 0.0 else 0.0)
	) * road_haste
	if float(u.get("heavy_slow_t", 0.0)) > 0.0:
		spd *= 0.45
	elif float(u.get("slow_t", 0.0)) > 0.0:
		spd *= 0.65
	return spd


func get_all_switchable_fighters() -> Array[Dictionary]:
	var out: Array[Dictionary] = [hero]
	for al in party_allies:
		if bool(al.get("is_player_fighter", false)):
			out.append(al)
	for m in monsters:
		if bool(m.get("is_player_fighter", false)):
			out.append(m)
	return out


func switch_player_to_uid(uid: int) -> String:
	var target_u: Dictionary = get_unit_by_uid(uid)
	if target_u.is_empty():
		return "ไม่พบตัวละครที่เลือก"
	if not bool(target_u.get("is_player_fighter", false)):
		return "ตัวละครนี้ไม่ใช่สายผู้เล่น"
	HumanBrain.cancel_charge(target_u)
	player_unit_uid = uid
	control_mode = "hero_vs_ai"
	controlled_target = "hero"
	auto_attack_uid = -1
	target_u["move_target"] = Vector2(-1.0, -1.0)
	var side_icon: String = "🔵 ฝั่งน้ำเงิน" if get_unit_side(target_u) == "blue" else "🔴 ฝั่งแดง"
	var w_def: Dictionary = EquipReg.get_item_def("weapon", str(target_u.get("weapon_id", "cutlass")))
	var msg: String = "🔄 สลับมาคุม [%s] %s (%s ขั้น %d +%d)!" % [
		side_icon, str(target_u.get("name_th", "")), str(w_def.get("name_th", "")),
		int(target_u.get("gear_tier", 1)), int(target_u.get("gear_plus", 0))
	]
	_log_ev(msg)
	return msg


func return_to_original_hero() -> String:
	return switch_player_to_uid(0)


func cycle_player_unit(dir: int = 1) -> String:
	var fighters: Array[Dictionary] = get_all_switchable_fighters()
	if fighters.size() <= 1:
		return ""
	var cur_i: int = 0
	for i in range(fighters.size()):
		if int(fighters[i]["uid"]) == player_unit_uid:
			cur_i = i
			break
	for step_i in range(1, fighters.size() + 1):
		var cand: Dictionary = fighters[posmod(cur_i + step_i * dir, fighters.size())]
		if bool(cand.get("alive", false)) or step_i == fighters.size():
			return switch_player_to_uid(int(cand["uid"]))
	return ""


func get_controlled_monster() -> Dictionary:
	for m in monsters:
		if int(m["uid"]) == controlled_monster_uid and bool(m["alive"]):
			return m
	for m in monsters:
		if bool(m["alive"]):
			controlled_monster_uid = int(m["uid"])
			return m
	return {}


func is_player_controlling_monster() -> bool:
	return control_mode == "monster_vs_ai" or (control_mode == "sandbox_dual" and controlled_target == "monster")


func is_player_controlling_hero() -> bool:
	return control_mode == "hero_vs_ai" or (control_mode == "sandbox_dual" and controlled_target == "hero")


func toggle_possess_target() -> String:
	var fighters: Array[Dictionary] = get_all_switchable_fighters()
	if fighters.size() > 1:
		return cycle_player_unit(1)
	if control_mode == "hero_vs_ai":
		control_mode = "monster_vs_ai"; controlled_target = "monster"
	elif control_mode == "monster_vs_ai":
		control_mode = "hero_vs_ai"; controlled_target = "hero"
	elif control_mode == "sandbox_dual":
		controlled_target = "monster" if controlled_target == "hero" else "hero"
	else:
		control_mode = "hero_vs_ai"; controlled_target = "hero"
	if is_player_controlling_monster():
		var cm: Dictionary = get_controlled_monster()
		if not cm.is_empty():
			var c_arr: Array = cm["skill_cds"]
			for ci in range(c_arr.size()): c_arr[ci] = 0.0
		return "👹 สวมร่างคุมมอนสเตอร์: %s" % str(cm.get("name_th", "มอนสเตอร์"))
	return "⚔ คุมตัวละครฮีโร่: %s" % EquipReg.format_item_name(craft_sim.equipped["weapon"])


func click_select_unit(arena_pos: Vector2) -> String:
	for f in get_all_switchable_fighters():
		if bool(f.get("alive", false)) and arena_pos.distance_to(f["pos"] as Vector2) <= float(f["radius"]) + 0.75:
			return switch_player_to_uid(int(f["uid"]))
	for m in monsters:
		if bool(m["alive"]) and arena_pos.distance_to(m["pos"] as Vector2) <= float(m["radius"]) + 0.75:
			controlled_monster_uid = int(m["uid"])
			controlled_target = "monster"
			if control_mode == "hero_vs_ai": control_mode = "sandbox_dual"
			return "👹 สวมร่างคุม: %s" % str(m["name_th"])
	return ""


func _clamp_walk_target(arena_pos: Vector2) -> Vector2:
	var c := Vector2(clampf(arena_pos.x, ARENA_PAD, arena_w - ARENA_PAD), clampf(arena_pos.y, ARENA_PAD, arena_h - ARENA_PAD))
	if island_mode and island_radius > 1.0:
		var from_c: Vector2 = c - island_center
		var max_r: float = island_radius - 0.75
		if from_c.length_squared() > max_r * max_r:
			c = island_center + from_c.normalized() * max_r
	return c


func issue_right_click_move(arena_pos: Vector2) -> String:
	var clamped: Vector2 = _clamp_walk_target(arena_pos)
	if is_player_controlling_hero():
		var pu: Dictionary = get_player_unit()
		if not bool(pu.get("alive", false)): return ""
		var best_en: Dictionary = {}
		var best_d: float = 999.0
		for en in get_enemy_targets(pu):
			if bool(en["alive"]):
				var de: float = arena_pos.distance_to(en["pos"] as Vector2)
				if de <= float(en["radius"]) + 0.85 and de < best_d:
					best_d = de; best_en = en
		if not best_en.is_empty():
			auto_attack_uid = int(best_en["uid"])
			pu["move_target"] = Vector2(-1.0, -1.0)
			return "🎯 ล็อกเป้าตีอัตโนมัติ: %s" % str(best_en["name_th"])
		auto_attack_uid = -1
		pu["move_target"] = clamped
		pu["_move_stall_t"] = 0.0
	elif is_player_controlling_monster():
		var cm: Dictionary = get_controlled_monster()
		if not cm.is_empty():
			if bool(hero["alive"]) and arena_pos.distance_to(hero["pos"] as Vector2) <= 1.25:
				auto_attack_uid = 0; cm["move_target"] = Vector2(-1.0, -1.0)
				return "🎯 ล็อกเป้าไล่ตีฮีโร่อัตโนมัติ!"
			auto_attack_uid = -1; cm["move_target"] = clamped
	return ""


func issue_left_click_attack(arena_pos: Vector2) -> bool:
	var clamped: Vector2 = _clamp_walk_target(arena_pos)
	if is_player_controlling_hero():
		var pu: Dictionary = get_player_unit()
		if not bool(pu.get("alive", false)): return false
		var best_en: Dictionary = {}
		var best_d: float = 999.0
		for en in get_enemy_targets(pu):
			if bool(en["alive"]):
				var de: float = arena_pos.distance_to(en["pos"] as Vector2)
				if de <= float(en["radius"]) + 1.25 and de < best_d:
					best_d = de; best_en = en
		if not best_en.is_empty():
			var d: float = (pu["pos"] as Vector2).distance_to(best_en["pos"] as Vector2)
			auto_attack_uid = int(best_en["uid"])
			pu["move_target"] = Vector2(-1.0, -1.0)
			combat_started = true
			if d <= get_unit_eff_atk_range(pu) + float(best_en["radius"]) * 0.30:
				execute_fighter_normal_attack(pu, best_en["pos"] as Vector2)
			return true
		auto_attack_uid = -1
		pu["move_target"] = clamped
		pu["_move_stall_t"] = 0.0
		return false
	elif is_player_controlling_monster():
		var cm: Dictionary = get_controlled_monster()
		if not cm.is_empty():
			if bool(hero["alive"]) and arena_pos.distance_to(hero["pos"] as Vector2) <= 1.25:
				auto_attack_uid = 0; cm["move_target"] = Vector2(-1.0, -1.0)
				trigger_monster_normal_attack(cm, hero["pos"] as Vector2)
				return true
			auto_attack_uid = -1
			cm["move_target"] = clamped
	return false


func _ensure_obs_grid() -> void:
	var n: int = external_obstacles.size()
	if _obs_grid_sig == n:
		return
	_obs_grid_sig = n
	_obs_grid.clear()
	_obs_pos.resize(n)
	_obs_rad.resize(n)
	const INV_CELL: float = 0.125 # 8.0-unit spatial cells
	for idx in range(n):
		var ob: Dictionary = external_obstacles[idx]
		var op: Vector2 = ob["pos"] as Vector2
		var orad: float = float(ob["r"])
		_obs_pos[idx] = op
		_obs_rad[idx] = orad
		var pad: float = orad + 1.6
		var x0: int = int(floor((op.x - pad) * INV_CELL))
		var x1: int = int(floor((op.x + pad) * INV_CELL))
		var y0: int = int(floor((op.y - pad) * INV_CELL))
		var y1: int = int(floor((op.y + pad) * INV_CELL))
		for cy in range(y0, y1 + 1):
			for cx in range(x0, x1 + 1):
				var ck := Vector2i(cx, cy)
				if not _obs_grid.has(ck):
					_obs_grid[ck] = PackedInt32Array([idx])
				else:
					var arr: PackedInt32Array = _obs_grid[ck]
					arr.append(idx)
					_obs_grid[ck] = arr


func _move_with_collision(unit: Dictionary, delta_pos: Vector2) -> bool:
	var p: Vector2 = (unit["pos"] as Vector2) + delta_pos
	var r: float = float(unit.get("radius", 0.55))
	var hit_wall: bool = false
	if p.x < ARENA_PAD + r: p.x = ARENA_PAD + r; hit_wall = true
	if p.x > arena_w - ARENA_PAD - r: p.x = arena_w - ARENA_PAD - r; hit_wall = true
	if p.y < ARENA_PAD + r: p.y = ARENA_PAD + r; hit_wall = true
	if p.y > arena_h - ARENA_PAD - r: p.y = arena_h - ARENA_PAD - r; hit_wall = true
	if use_pillars:
		for pil in PILLARS:
			var pp: Vector2 = pil["pos"]
			var pr: float = float(pil["r"]) + r
			var dv: Vector2 = p - pp
			var d: float = dv.length()
			if d < pr:
				var nrm: Vector2 = (dv / maxf(0.001, d)) if d > 0.001 else Vector2(1.0, 0.0)
				p = pp + nrm * pr
				hit_wall = true
	if island_mode:
		_ensure_obs_grid()
		for _ipass in range(2):
			if island_radius > 0.0:
				var from_c: Vector2 = p - island_center
				var max_ir: float = island_radius - r
				if from_c.length_squared() > max_ir * max_ir:
					p = island_center + from_c.normalized() * max_ir
					hit_wall = true
			var pushed_i: bool = false
			var ck_p := Vector2i(int(floor(p.x * 0.125)), int(floor(p.y * 0.125)))
			if _obs_grid.has(ck_p):
				var cell_ids: PackedInt32Array = _obs_grid[ck_p]
				for o_idx in cell_ids:
					var op: Vector2 = _obs_pos[o_idx]
					var min_d: float = _obs_rad[o_idx] + r
					var dv_o: Vector2 = p - op
					var d2_o: float = dv_o.length_squared()
					if d2_o < min_d * min_d:
						var d_o: float = sqrt(maxf(0.0001, d2_o))
						var nrm_o: Vector2 = (dv_o / d_o) if d_o > 0.001 else Vector2(0.0, 1.0)
						p = op + nrm_o * min_d
						hit_wall = true
						pushed_i = true
			if not pushed_i:
				break
		if landmark_collider.is_valid():
			var lres: Dictionary = landmark_collider.call(p, r, float(unit.get("elev_y", 0.0)))
			p = lres.get("pos", p) as Vector2
			unit["elev_y"] = float(lres.get("elev_y", 0.0))
			if bool(lres.get("hit", false)):
				hit_wall = true
	unit["pos"] = p
	return hit_wall


func _start_slide(target: Dictionary, dir: Vector2, dist: float, dur: float, attacker: Dictionary = {}, allow_wall_slam: bool = false) -> void:
	## Smooth Velocity Slide (Replaces 1-frame teleportation for natural, butter-smooth motion!)
	if absf(dist) < 0.08 or dir.length_squared() < 0.0001:
		return
	var d_sec: float = clampf(dur, 0.12, 0.30)
	target["slide_vel"] = dir.normalized() * (dist / d_sec)
	target["slide_t"] = d_sec
	target["slide_wall_slam"] = allow_wall_slam and dist > 1.8
	target["slide_attacker"] = attacker


func _interrupt_unit_telegraphs(target: Dictionary) -> bool:
	## Interrupts any active Red Telegraph belonging to `target`!
	var uid: int = int(target.get("uid", -999))
	var cancelled: bool = false
	for i in range(telegraphs.size() - 1, -1, -1):
		if int(telegraphs[i].get("owner_uid", -998)) == uid:
			telegraphs.remove_at(i)
			cancelled = true
	if cancelled:
		target["casting_t"] = 0.0
		if telemetry != null: telemetry.record_interrupt()
		if not gvg_sim.active or str(target.get("team", "")) == "hero":
			_push_sfx("dodge")
			_spawn_hit_sparks(target["pos"] as Vector2, Vector2.UP, Color(1.0, 0.90, 0.30), 8, true)
	return cancelled


func _apply_knockback(target: Dictionary, dir: Vector2, dist: float, attacker: Dictionary, pull_center: Vector2 = Vector2(-999.0, -999.0)) -> void:
	if bool(target.get("is_net_proxy", false)):
		# Hook (`pull_center.x < -500`) yanks right in front of caster; Vortex (`pull_center.x > -500`) gathers cleanly into Vortex center `pull_center`!
		if dist < -0.5 and not attacker.is_empty():
			var pid_pull: int = int(target.get("net_peer_id", 0))
			var apos_p: Vector2 = attacker["pos"] as Vector2
			var pull_dir: Vector2 = dir.normalized() if dir.length_squared() > 0.001 else Vector2.RIGHT
			var pull_dst: Vector2 = apos_p + pull_dir * 1.45
			var is_vortex_pull: bool = (pull_center.x > -500.0)
			if is_vortex_pull:
				var t_cur_p: Vector2 = target.get("pos", pull_center) as Vector2
				var dv_vx: Vector2 = t_cur_p - pull_center
				var d_vx: float = dv_vx.length()
				var n_vx: Vector2 = (dv_vx / d_vx) if d_vx > 0.05 else pull_dir
				var stop_r: float = minf(d_vx, maxf(0.45, d_vx - absf(dist)))
				pull_dst = pull_center + n_vx * stop_r
			for hi in range(online_pvp_hits_out.size() - 1, -1, -1):
				if int(online_pvp_hits_out[hi]["to"]) == pid_pull:
					online_pvp_hits_out[hi]["px"] = snappedf(pull_dst.x, 0.05)
					online_pvp_hits_out[hi]["py"] = snappedf(pull_dst.y, 0.05)
					online_pvp_hits_out[hi]["cc"] = "slow" if is_vortex_pull else "stun"
					online_pvp_hits_out[hi]["cs"] = maxf(float(online_pvp_hits_out[hi]["cs"]), 0.55 if is_vortex_pull else 0.75)
					break
		return
	if absf(dist) < 0.05:
		return
	if float(target.get("cc_immune_t", 0.0)) > 0.0:
		return
	var t_team: String = str(target.get("team", ""))
	var t_side: String = get_unit_side(target)
	# ZERO Annoying PvE Monster Knockback Rule: NEVER push PvE mobs away (`dist > 0`), while GvG Blue & Red fighters are 100% symmetric!
	if t_side == "pve_mob" and dist > 0.0:
		return
	# Anti-Frustration Rule: Normal & Elite PvE mobs NEVER knock Hero backwards! Bosses push gently <= 0.85 tiles!
	var eff_dist: float = dist
	if pull_center.x > -500.0 and eff_dist < 0.0:
		# Clamp Vortex pull so targets gather at center (0.50m ring) and NEVER overshoot out the opposite side!
		var d_center: float = (target.get("pos", pull_center) as Vector2).distance_to(pull_center)
		eff_dist = -minf(absf(eff_dist), maxf(0.0, d_center - 0.50))
		if absf(eff_dist) < 0.05:
			return
	if t_team == "hero" and get_unit_side(attacker) == "pve_mob":
		if str(attacker.get("category", "")) != "boss":
			return
		eff_dist = clampf(dist, -0.85, 0.85)
	var dur: float = clampf(absf(eff_dist) * 0.08, 0.22, 0.36)
	_start_slide(target, dir, eff_dist, dur, attacker, false)
	if absf(eff_dist) >= 2.2 and t_side == "pve_mob":
		_interrupt_unit_telegraphs(target)


func _apply_cc(target: Dictionary, cc_type: String, sec: float) -> void:
	if cc_type == "none" or sec <= 0.0:
		return
	if bool(target.get("is_net_proxy", false)):
		var peer_id_cc: int = int(target.get("net_peer_id", 0))
		var net_cc: String = "stun" if cc_type in ["stun", "armor_stun", "pull"] else "slow"
		var net_cs: float = clampf(sec, 0.25, 1.5)
		for hi in range(online_pvp_hits_out.size() - 1, -1, -1):
			if int(online_pvp_hits_out[hi]["to"]) == peer_id_cc:
				online_pvp_hits_out[hi]["cc"] = net_cc
				online_pvp_hits_out[hi]["cs"] = maxf(float(online_pvp_hits_out[hi]["cs"]), net_cs)
				break
		return
	var is_p_tgt: bool = is_unit_player_controlled(target)
	var is_pf_tgt: bool = bool(target.get("is_player_fighter", false))
	var show_cc_txt: bool = (not gvg_sim.active) or is_p_tgt
	if float(target.get("cc_immune_t", 0.0)) > 0.0 and cc_type in ["stun", "armor_stun", "pull", "heavy_slow", "slow"]:
		return
	if float(target.get("whirlwind_t", 0.0)) > 0.0 and cc_type in ["slow", "heavy_slow"]:
		return
	# Captain Hat Automatic Passive: ALL real-player fighters (Hero, Blue & Red!) auto-cleanse stun + 16% shield / 20s!
	if is_pf_tgt and cc_type in ["stun", "armor_stun"]:
		var head_id_cc: String = str(craft_sim.equipped["head"].get("item_id", "")) if int(target.get("uid", -1)) == 0 else str(target.get("head_id", ""))
		if head_id_cc == "captain_hat" and float(target.get("hat_passive_cd", 0.0)) <= 0.0:
			target["hat_passive_cd"] = 20.0
			_grant_shield(target, float(target["max_hp"]) * 0.16)
			if show_cc_txt:
				_push_sfx("dodge")
			_set_skill_shout(target, "ตราอัศวินคุ้มภัย!", Color(0.56, 0.94, 1.00), 1.25)
			_push_skill_vfx({"kind": "hat_cleanse", "from": target["pos"] as Vector2, "to": target["pos"] as Vector2, "radius": 2.25, "col": Color(0.36, 0.88, 1.00), "owner_uid": int(target["uid"]), "life": 0.62, "max_life": 0.62})
			_spawn_hit_sparks(target["pos"] as Vector2, Vector2.UP, Color(0.42, 0.92, 1.0), 8, is_p_tgt)
			return
	if is_pf_tgt and cc_type in ["stun", "armor_stun"]:
		var min_sh_stun: float = float(target.get("max_hp", 1000)) * 0.10
		if float(target.get("shield", 0.0)) >= min_sh_stun:
			target["shield"] = maxf(0.0, float(target["shield"]) - float(target.get("max_hp", 1000)) * 0.08)
			return
	if cc_type in ["stun", "armor_stun", "pull"]:
		_interrupt_unit_telegraphs(target)
		if is_pf_tgt:
			HumanBrain.cancel_charge(target)
	if cc_type == "armor_stun":
		target["armor_break_t"] = maxf(float(target.get("armor_break_t", 0.0)), 5.0)
	var dr_stack: int = int(target.get("cc_dr_stack", 0))
	# Anti-Mono-Stack ZvZ CC Diminishing Returns + 2.5s Hard CC Immunity after 3 CCs!
	var dr_mult: float = 1.0 if dr_stack == 0 else (0.50 if dr_stack == 1 else (0.0 if gvg_sim.active else (0.25 if dr_stack == 2 else 0.0)))
	if dr_mult <= 0.0:
		target["cc_immune_t"] = maxf(float(target.get("cc_immune_t", 0.0)), 2.5)
		return
	var eff_s: float = sec * dr_mult
	# RO VIT CC Resist (-25% max) + Mech Form -15% CC Duration!
	if int(target.get("uid", -1)) == 0:
		eff_s *= (1.0 - float(get_hero_ro_bonuses()["cc_resist"]))
	if float(target.get("mech_active_t", 0.0)) > 0.0:
		eff_s *= (1.0 - MechReg.MECH_CC_REDUCE)
	if gvg_sim.active and cc_type in ["stun", "armor_stun"]:
		eff_s = minf(eff_s, 1.0)
	if cc_type == "stun" or cc_type == "armor_stun":
		target["stun_t"] = maxf(float(target["stun_t"]), eff_s)
		target["cc_dr_stack"] = dr_stack + 1
		target["cc_dr_t"] = 8.0
		if dr_stack + 1 >= 3:
			target["cc_immune_t"] = 2.5
		if float(target.get("whirlwind_t", 0.0)) > 0.0:
			target["whirlwind_t"] = 0.0
			target["whirlwind_dur"] = 0.0
			_set_skill_cd_hold(target, 1, 0.0)
			var st_uid: int = int(target.get("uid", -999))
			for vi in range(skill_vfx.size() - 1, -1, -1):
				if str(skill_vfx[vi].get("kind", "")) == "whirlwind" and int(skill_vfx[vi].get("owner_uid", -998)) == st_uid:
					skill_vfx.remove_at(vi)
		# Diegetic Stun: shown purely via 3D dizzy stagger & head wobble (ZERO floating status text!)
	elif cc_type == "pull":
		# 200v200 Anti-Chain-Hook Guardrail: being Hook-Pulled grants 2.5s Hard CC/Pull Immunity so 10 Scythes never ping-pong 1 player!
		target["cc_dr_stack"] = dr_stack + 1
		target["cc_dr_t"] = 8.0
		if _has_pvp_context():
			target["cc_immune_t"] = maxf(float(target.get("cc_immune_t", 0.0)), 2.5)
	elif cc_type == "heavy_slow":
		target["heavy_slow_t"] = maxf(float(target.get("heavy_slow_t", 0.0)), eff_s)
		target["slow_t"] = maxf(float(target["slow_t"]), eff_s)
		# Diegetic Slow: shown purely via 0.42x slow-motion trudge & frost tint (ZERO floating status text!)
	elif cc_type == "slow":
		target["slow_t"] = maxf(float(target["slow_t"]), eff_s)


func _spawn_dmg_num(pos: Vector2, txt: String, col: Color, is_crit: bool, small_ally: bool = false, kind: String = "", stack_idx: int = 0, stack_uid: int = -1) -> void:
	# Ragnarok-style floating numbers: capped at 30 on screen so 10v10 battlefield-wide damage & heals read clearly!
	const MAX_NUMS: int = 30
	var eff_kind: String = kind
	if eff_kind.is_empty():
		eff_kind = "crit" if is_crit else ("ally" if small_ally else "normal")
	var is_sub: bool = (eff_kind == "multi_sub")
	var is_tot: bool = (eff_kind == "total")

	# Pumping Growing Yellow Total: update the SINGLE yellow total per target IN-PLACE so it pumps bigger on every hit (100 -> 200 -> 300)!
	if is_tot and stack_uid != -1:
		for dn_prev in damage_numbers:
			if str(dn_prev.get("kind", "")) == "total" and int(dn_prev.get("stack_uid", -2)) == stack_uid:
				var new_life: float = 1.10 if stack_idx >= 3 else 0.96
				dn_prev["pos"] = pos
				dn_prev["txt"] = txt
				dn_prev["stack_idx"] = stack_idx
				dn_prev["life"] = new_life
				dn_prev["max_life"] = new_life
				dn_prev["pump_t"] = 0.24
				dn_prev["pump_max"] = 0.24
				return

	while damage_numbers.size() >= MAX_NUMS:
		damage_numbers.remove_at(0)
	_dmg_arc_toggle = -_dmg_arc_toggle
	var arc_side: float = float(_dmg_arc_toggle)
	var life_sec: float = 1.05 if is_tot else (0.38 if is_sub else (0.72 if eff_kind == "crit" else (0.58 if small_ally else 0.64)))
	var spread_px: float = 0.0 if is_tot else (rng.randf_range(16.0, 26.0) if is_sub else (rng.randf_range(30.0, 46.0) if eff_kind == "crit" else (rng.randf_range(24.0, 38.0) if eff_kind != "heal" else rng.randf_range(-10.0, 10.0))))
	var arc_h_px: float = 58.0 if is_tot else (26.0 if is_sub else (52.0 if eff_kind == "crit" else (32.0 if eff_kind == "heal" else 38.0)))
	var jitter: Vector2 = Vector2.ZERO if is_tot else Vector2(rng.randf_range(-0.18, 0.18), rng.randf_range(-0.12, 0.12))
	damage_numbers.append({
		"pos": pos + jitter,
		"vel": Vector2.ZERO,
		"txt": txt, "col": col, "is_crit": (eff_kind == "crit"), "small": small_ally,
		"kind": eff_kind, "stack_idx": stack_idx, "stack_uid": stack_uid,
		"pump_t": 0.22 if is_tot else 0.0, "pump_max": 0.22 if is_tot else 0.01,
		"arc_side": arc_side, "arc_spread": spread_px, "arc_height": arc_h_px,
		"life": life_sec, "max_life": life_sec,
	})


func _is_in_road_safe_campfire(pt: Vector2) -> bool:
	if not road_sim.active:
		return false
	var cy: float = arena_h * 0.5
	for z in road_sim.ZONES:
		var cx: float = float(z["camp_x"])
		if absf(pt.x - cx) <= 2.35 and pt.distance_to(Vector2(cx, cy)) <= 2.35:
			return true
	return false


func get_style_rank_info() -> Dictionary:
	## Anime Style Rank Progression (D -> C -> B -> A -> S -> SS -> SSS FEVER!) + PvE Momentum & Mech Gauge Bonus!
	if combo_hits >= 55:
		return {"tier": 6, "rank": "SSS", "title_th": "FEVER! ไร้เทียมทาน!", "col": Color(1.00, 0.96, 0.72), "acc": Color(1.00, 0.40, 0.88), "mech_mult": 1.40, "atk_spd_add": 0.24, "move_spd_add": 0.14, "crit_add": 0.18}
	if combo_hits >= 37:
		return {"tier": 5, "rank": "SS", "title_th": "พายุคมดาบสังหาร!", "col": Color(1.00, 0.34, 0.28), "acc": Color(1.00, 0.84, 0.24), "mech_mult": 1.32, "atk_spd_add": 0.18, "move_spd_add": 0.10, "crit_add": 0.12}
	if combo_hits >= 25:
		return {"tier": 4, "rank": "S", "title_th": "สะใจไร้ขีดจำกัด!", "col": Color(1.00, 0.56, 0.14), "acc": Color(1.00, 0.92, 0.36), "mech_mult": 1.25, "atk_spd_add": 0.12, "move_spd_add": 0.07, "crit_add": 0.06}
	if combo_hits >= 16:
		return {"tier": 3, "rank": "A", "title_th": "จังหวะเดือด!", "col": Color(1.00, 0.84, 0.22), "acc": Color(1.00, 0.98, 0.74), "mech_mult": 1.15, "atk_spd_add": 0.06, "move_spd_add": 0.04, "crit_add": 0.00}
	if combo_hits >= 9:
		return {"tier": 2, "rank": "B", "title_th": "คอมโบต่อเนื่อง!", "col": Color(0.28, 0.96, 0.58), "acc": Color(0.78, 1.00, 0.88), "mech_mult": 1.08, "atk_spd_add": 0.03, "move_spd_add": 0.02, "crit_add": 0.00}
	if combo_hits >= 4:
		return {"tier": 1, "rank": "C", "title_th": "กำลังเครื่องร้อน!", "col": Color(0.32, 0.88, 1.00), "acc": Color(0.84, 0.98, 1.00), "mech_mult": 1.04, "atk_spd_add": 0.00, "move_spd_add": 0.00, "crit_add": 0.00}
	return {"tier": 0, "rank": "D", "title_th": "เปิดฉาก!", "col": Color(0.76, 0.82, 0.92), "acc": Color(0.92, 0.95, 1.00), "mech_mult": 1.00, "atk_spd_add": 0.00, "move_spd_add": 0.00, "crit_add": 0.00}


func _trigger_cam_zoom_pulse(amp: float = -0.18, dur: float = 0.34) -> void:
	## Ultra-smooth subtle ortho zoom pulse with 0.45s anti-spam guard (ZERO jerky snap!)
	if sim_time - _last_zoom_pulse_t < 0.45 and absf(amp) <= absf(cam_zoom_pulse_amp):
		return
	_last_zoom_pulse_t = sim_time
	cam_zoom_pulse_amp = amp
	cam_zoom_pulse_dur = maxf(0.24, dur)
	cam_zoom_pulse_t = cam_zoom_pulse_dur


func _apply_stagger_damage(tgt: Dictionary, amt: float, attacker: Dictionary = {}, instant_break: bool = false) -> bool:
	## Golden Posture / Armor Break System for Tank, Elite & Boss Monsters!
	if amt <= 0.0 and not instant_break:
		return false
	if str(tgt.get("team", "")) != "monster" or bool(tgt.get("is_player_fighter", false)):
		return false
	if not bool(tgt.get("alive", false)):
		return false
	var smax: float = float(tgt.get("stagger_max", 0.0))
	if smax <= 0.5 or float(tgt.get("broken_t", 0.0)) > 0.0:
		return false
	var next_sh: float = 0.0 if instant_break else maxf(0.0, float(tgt.get("stagger_hp", smax)) - amt)
	tgt["stagger_hp"] = next_sh
	if next_sh <= 0.0:
		tgt["broken_t"] = 3.2
		tgt["stun_t"] = maxf(float(tgt.get("stun_t", 0.0)), 2.5)
		tgt["armor_break_t"] = maxf(float(tgt.get("armor_break_t", 0.0)), 3.2)
		tgt["hitstop_t"] = 0.055
		# Cancel active monster telegraphs cleanly on BREAK!
		var tuid_b: int = int(tgt.get("uid", -999))
		for ti_b in range(telegraphs.size() - 1, -1, -1):
			if int(telegraphs[ti_b].get("owner_uid", -1)) == tuid_b and str(telegraphs[ti_b].get("owner_team", "")) == "monster":
				telegraphs.remove_at(ti_b)
		tgt["casting_t"] = 0.0
		var bpos: Vector2 = tgt["pos"] as Vector2
		_push_sfx("armor_break")
		_trigger_cam_zoom_pulse(-0.22, 0.36)
		_spawn_hit_sparks(bpos, Vector2.UP, Color(1.0, 0.86, 0.22), 16, true)
		_push_skill_vfx({"kind": "armor_break", "from": bpos, "to": bpos, "radius": 2.4, "col": Color(1.0, 0.82, 0.20), "life": 0.56, "max_life": 0.56})
		_spawn_dmg_num(bpos, "💥 BREAK!", Color(1.0, 0.86, 0.20), false, false, "break")
		if not attacker.is_empty() and is_unit_player_controlled(attacker):
			add_mech_gauge(attacker, 14.0)
			_set_skill_shout(attacker, "💥 เกราะแตก! (+40% ดาเมจ)", Color(1.0, 0.88, 0.28), 1.45)
		return true
	return false


func _apply_damage(target: Dictionary, raw_dmg: float, attacker: Dictionary, is_crit: bool, prefix: String = "") -> float:
	if not bool(target.get("alive", true)):
		return 0.0
	var tgt_team: String = str(target.get("team", ""))
	if bool(target.get("gm_invincible", false)):
		return 0.0
	# Online PvP/GvG Remote Enemy Proxy: 100% exact CombatSim skill shapes/ticks/charge/projectiles + FULL 10/10 PvE Hit-Juice!
	if bool(target.get("is_net_proxy", false)):
		if attacker.is_empty() or not is_unit_player_controlled(attacker):
			return 0.0
		attacker["last_combat_t"] = sim_time
		var net_d: float = maxf(1.0, raw_dmg * online_pvp_scale)
		if float(attacker.get("buff_next_hit_t", 0.0)) > 0.0:
			attacker["buff_next_hit_t"] = 0.0
			net_d *= 1.25
		var est_arm: float = maxf(0.0, float(target.get("armor", 50.0)))
		var disp_d: int = maxi(1, int(round(net_d * (100.0 / (100.0 + est_arm)))))
		var tpos_n: Vector2 = target["pos"] as Vector2
		online_pvp_hits_out.append({
			"to": int(target.get("net_peer_id", 0)),
			"dmg": net_d, "crit": is_crit,
			"cc": "none", "cs": 0.0, "pos": tpos_n,
			"px": -999.0, "py": -999.0,
		})
		# Full 10/10 Hit-Juice Parity: Combo Counter, Style Rank, Hit-Stop, Finisher Burst, Multi-Hit Pumping Yellow Total & Lifesteal Orbs!
		combo_hits += 1
		combo_timer = 4.2
		var new_tier_p: int = int(get_style_rank_info()["tier"])
		if new_tier_p > combo_rank_tier:
			combo_rank_tier = new_tier_p
		if sim_time - float(attacker.get("last_hitstop_t", -9.0)) >= 0.24:
			attacker["last_hitstop_t"] = sim_time
			attacker["hitstop_t"] = maxf(float(attacker.get("hitstop_t", 0.0)), 0.044 if prefix == "คอมโบ3!" else 0.030)
		if float(attacker.get("buff_lifesteal_t", 0.0)) > 0.0:
			var ls_h: int = maxi(4, int(round(float(disp_d) * 0.22)))
			attacker["hp"] = mini(int(attacker["max_hp"]), int(attacker["hp"]) + ls_h)
			buff_orbs.append({
				"kind": "lifesteal_heal", "start": tpos_n, "col": Color(0.30, 0.98, 0.50),
				"t": 0.0, "dur": 0.22, "arc_side": 1.0 if (rng.randi() % 2 == 0) else -1.0,
				"is_lv2": false, "heal_amt": ls_h,
			})
		if float(attacker.get("mech_active_t", 0.0)) <= 0.0:
			add_mech_gauge(attacker, 4.2)
		var atk_dir_n: Vector2 = (tpos_n - (attacker["pos"] as Vector2)).normalized() if tpos_n.distance_squared_to(attacker["pos"] as Vector2) > 0.001 else Vector2.RIGHT
		if prefix == "คอมโบ3!":
			_push_sfx("finisher_hit")
			_spawn_hit_sparks(tpos_n, atk_dir_n, Color(1.0, 0.88, 0.28), 12, true)
			_push_skill_vfx({"kind": "finisher_burst", "from": tpos_n, "to": tpos_n, "radius": 1.25, "col": Color(1.0, 0.88, 0.30), "life": 0.24, "max_life": 0.24})
		elif is_crit:
			_push_sfx("crit")
			_spawn_hit_sparks(tpos_n, atk_dir_n, Color(1.0, 0.86, 0.24), 10, true)
		else:
			_push_sfx("hit")
			_spawn_hit_sparks(tpos_n, atk_dir_n, Color(0.98, 0.94, 0.72), 6, false)
		var t_uid_p: int = int(target.get("uid", -999))
		if prefix.begins_with("visual_multi:"):
			var vp_p: PackedStringArray = prefix.split(":")
			var vn_p: int = clampi(int(vp_p[1]) if vp_p.size() >= 2 else 3, 2, 5)
			var w_p: Array = [0.30, 0.33, 0.37] if vn_p == 3 else [0.45, 0.55]
			var s_p: int = 0
			for kp in range(vn_p):
				var wk_p: float = float(w_p[kp]) if kp < w_p.size() else (1.0 / float(vn_p))
				var vk_p: int = maxi(1, disp_d - s_p) if kp == vn_p - 1 else maxi(1, int(round(float(disp_d) * wk_p)))
				s_p += vk_p
				if kp == 0:
					_spawn_dmg_num(tpos_n, str(vk_p), Color.WHITE, false, false, "multi_sub", 1, t_uid_p)
					_spawn_dmg_num(tpos_n, str(s_p), Color(1.0, 0.96, 0.16), false, false, "total", 1, t_uid_p)
				elif pending_visual_hits.size() < 96:
					pending_visual_hits.append({"t": 0.08 * float(kp), "target": target, "pos": tpos_n, "t_uid": t_uid_p, "val": vk_p, "run_sum": s_p, "step": kp + 1})
		elif prefix.begins_with("multi_hit:"):
			var mp_p: PackedStringArray = prefix.split(":")
			var mhi: int = int(mp_p[1]) if mp_p.size() >= 2 else 1
			var mht: int = int(mp_p[2]) if mp_p.size() >= 3 else 2
			var trp: Dictionary = _ro_combo_tracker.get(t_uid_p, {}) as Dictionary
			if mhi <= 1 or trp.is_empty() or (sim_time - float(trp.get("last_t", -99.0))) > 1.8:
				trp = {"sum": 0, "hits": 0, "last_t": sim_time}
			trp["sum"] = int(trp["sum"]) + disp_d; trp["hits"] = int(trp["hits"]) + 1; trp["last_t"] = sim_time
			_spawn_dmg_num(tpos_n, str(disp_d), Color.WHITE, false, false, "multi_sub", mhi, t_uid_p)
			_spawn_dmg_num(tpos_n, str(int(trp["sum"])), Color(1.0, 0.96, 0.16), false, false, "total", int(trp["hits"]), t_uid_p)
			if mhi >= mht: _ro_combo_tracker.erase(t_uid_p)
			else: _ro_combo_tracker[t_uid_p] = trp
		else:
			var d_kind_p: String = "counter" if prefix == "counter" else ("crit" if is_crit else "normal")
			var d_col_p: Color = Color(0.46, 0.98, 1.0) if prefix == "counter" else (Color(1.0, 0.94, 0.32) if is_crit else Color(1.0, 1.0, 1.0))
			_spawn_dmg_num(tpos_n, str(disp_d), d_col_p, is_crit or prefix == "counter", false, d_kind_p)
		return net_d
	if tgt_team == "monster" and bool(target.get("leashing", false)):
		_spawn_dmg_num(target["pos"] as Vector2, "Miss", Color.WHITE, false, false, "miss")
		return 0.0
	var is_orig_hero_tgt: bool = (int(target.get("uid", -1)) == 0)
	var is_player_tgt: bool = is_unit_player_controlled(target)
	var is_pf_tgt: bool = bool(target.get("is_player_fighter", false))
	var is_player_atk: bool = not attacker.is_empty() and is_unit_player_controlled(attacker)
	var is_orig_hero_atk: bool = not attacker.is_empty() and int(attacker.get("uid", -1)) == 0
	var is_pf_atk: bool = not attacker.is_empty() and bool(attacker.get("is_player_fighter", false))

	if float(target.get("iframe_t", 0.0)) > 0.0:
		if is_pf_tgt:
			if is_player_tgt:
				total_dodges += 1
				_push_sfx("dodge")
			_spawn_hit_sparks(target["pos"] as Vector2, Vector2.RIGHT, Color(0.32, 0.98, 0.90), 10 if is_player_tgt else 4, is_player_tgt)
			if float(target.get("perfect_dodge_cd", 0.0)) <= 0.0:
				target["perfect_dodge_cd"] = 1.6
				var is_pvp_pd: bool = _has_pvp_context()
				var pd_cdr: float = 1.2 if is_pvp_pd else 1.8
				var tcds: Array = target.get("skill_cds", [])
				if tcds.size() >= 2:
					tcds[0] = maxf(0.0, float(tcds[0]) - pd_cdr)
					tcds[1] = maxf(0.0, float(tcds[1]) - pd_cdr)
				if is_pvp_pd:
					# PvP Fair Perfect Dodge: +25% next-hit bonus & -1.2s Q/E CD (NO free 100% Crit + Stage-2 Charge burst!)
					target["buff_next_hit_t"] = maxf(float(target.get("buff_next_hit_t", 0.0)), 3.0)
				if is_player_tgt:
					if not is_pvp_pd:
						# PvE PERFECT DODGE COUNTER ("หลบชั่วพริบตา!"): Witch-Time flash + Instant Max-Charge 100% Crit Counter!
						target["perfect_counter_t"] = 3.2
					perfect_dodge_flash_t = 0.24 if is_pvp_pd else 0.30
					add_mech_gauge(target, 8.0 if is_pvp_pd else 12.0)
					_push_sfx("perfect_dodge")
					_trigger_cam_zoom_pulse(-0.14 if is_pvp_pd else -0.18, 0.30 if is_pvp_pd else 0.34)
					var dpos: Vector2 = target["pos"] as Vector2
					_push_skill_vfx({"kind": "perfect_dodge", "from": dpos, "to": dpos, "radius": 2.4 if is_pvp_pd else 2.6, "col": Color(1.0, 0.88, 0.28), "owner_uid": int(target["uid"]), "life": 0.48, "max_life": 0.48})
					_set_skill_shout(target, "⚡ หลบพริบตา! (+25%)" if is_pvp_pd else "⚡ หลบพริบตา! COUNTER!", Color(1.0, 0.92, 0.32), 1.35)
					return 0.0
			if is_player_tgt:
				_spawn_dmg_num(target["pos"] as Vector2, "Miss", Color.WHITE, false, false, "miss")
		return 0.0
	var armor_v: float = float(target.get("armor", 0.0))
	if float(target.get("mech_active_t", 0.0)) > 0.0:
		armor_v *= MechReg.MECH_ARMOR_MULT
	if float(target.get("armor_break_t", 0.0)) > 0.0:
		armor_v *= 0.78
	# Counter Wheel: Talisman Robe Frenzy grants 28% Armor Penetration against heavy armor!
	if is_pf_atk and float(attacker.get("buff_frenzy_t", 0.0)) > 0.0:
		armor_v *= 0.72
	var mit: float = 100.0 / (100.0 + maxf(0.0, armor_v))
	var final_d: float = raw_dmg * mit
	# Armor-Broken Vulnerability (+40% Damage while Stagger-Broken!)
	if float(target.get("broken_t", 0.0)) > 0.0:
		final_d *= 1.40
	# Captain Boots Post-Dash Empowered Strike (+25% damage on next hit within 3s!)
	if is_pf_atk and float(attacker.get("buff_next_hit_t", 0.0)) > 0.0:
		attacker["buff_next_hit_t"] = 0.0
		final_d *= 1.25
	# Steam Rifle Smart Balance: +25% vs PvE mobs (keeps solo farming crisp without breaking PvP!)
	if is_pf_atk and str(attacker.get("weapon_id", "")) == "steam_rifle":
		if get_unit_side(target) == "pve_mob":
			final_d *= 1.25
	# Bastion Cuirass PvP Taunt Safeguard: attacking anyone OTHER than the tank deals -25% damage (never steals player movement!)
	if not attacker.is_empty() and float(attacker.get("taunted_t", 0.0)) > 0.0:
		var t_uid_b: int = int(attacker.get("taunted_by_uid", -1))
		if t_uid_b >= 0 and int(target.get("uid", -2)) != t_uid_b:
			final_d *= 0.75
	if is_crit and is_orig_hero_atk:
		var r_cdmg: float = roulette.get_crit_dmg_bonus(gvg_sim.active)
		if r_cdmg > 0.0:
			final_d *= (1.65 + r_cdmg) / 1.65
	# === PvP / GvG ANTI-MELT & ANTI-3-2-1 FOCUS-FIRE BALANCE ===
	var is_pvp_hit: bool = is_pf_tgt and is_pf_atk
	if gvg_sim.active:
		final_d *= gvg_sim.PVP_DMG_SCALE
		if not attacker.is_empty():
			final_d *= gvg_sim.get_mono_weapon_mult(self, attacker)
		var tgt_mono: float = gvg_sim.get_mono_weapon_mult(self, target)
		if tgt_mono < 1.0:
			final_d /= tgt_mono
		if is_crit:
			final_d *= (gvg_sim.PVP_CRIT_MULT / 1.65)
		if gvg_sim.is_on_home_flag(target):
			final_d *= gvg_sim.HOME_FLAG_DR
	if is_pvp_hit:
		# V25.5 Narrow High Bastion PvP-Only High-Ground Buff (0% effect vs/from PvE monsters; ALL skills still hit normally!)
		var atk_bastion: bool = bool(attacker.get("on_bastion_buff", false))
		var tgt_bastion: bool = bool(target.get("on_bastion_buff", false))
		if atk_bastion and not tgt_bastion:
			final_d *= gvg_sim.BASTION_PVP_DMG_BONUS
		elif tgt_bastion and not atk_bastion:
			final_d *= gvg_sim.BASTION_PVP_DMG_TAKEN
		# Deep Focus-Fire DR (works in ALL PvP/GvG 3v3-200v200: 3+ attackers -> down to 0.55x / -45% DR!)
		var rec: Dictionary = target.get("recent_attackers", {})
		rec[int(attacker.get("uid", -1))] = sim_time
		var active_cnt: int = 0
		for ak in rec.keys():
			if sim_time - float(rec[ak]) > 1.5:
				rec.erase(ak)
			else:
				active_cnt += 1
		target["recent_attackers"] = rec
		if active_cnt >= 3:
			var ff_dr: float = maxf(0.55, 1.0 - float(active_cnt - 2) * 0.11)
			final_d *= ff_dr
	if is_orig_hero_tgt:
		var r_dr: float = roulette.get_dr_bonus(gvg_sim.active)
		if r_dr > 0.0:
			final_d *= (1.0 - r_dr)
			var r_ref: float = roulette.get_reflect_bonus(gvg_sim.active)
			if r_ref > 0.0 and not attacker.is_empty() and are_enemies(target, attacker):
				attacker["hp"] = maxi(1, int(attacker["hp"]) - int(round(final_d * r_ref)))
	# Combined Armor+Boots DR Cap (MAX 50% DR -> Bastion 35% + Anchor 20% caps at 50%, NEVER 71%!)
	# Brass Plate: 32% DR + 15% Melee-Only Thorns (<= 3.5 tiles)!
	if is_pf_tgt:
		var chest_dr: float = 0.0
		if float(target.get("buff_bastion_t", 0.0)) > 0.0:
			chest_dr = 0.38
		elif float(target.get("buff_dr_t", 0.0)) > 0.0:
			chest_dr = 0.29
			if not attacker.is_empty() and are_enemies(target, attacker):
				if (attacker["pos"] as Vector2).distance_to(target["pos"] as Vector2) <= 3.5:
					var ref_d: int = maxi(1, int(round(final_d * 0.15)))
					attacker["hp"] = maxi(1, int(attacker["hp"]) - ref_d)
					attacker["hurt_flash"] = 0.14
					if is_player_tgt or (not gvg_sim.active):
						_spawn_hit_sparks(attacker["pos"] as Vector2, ((attacker["pos"] as Vector2) - (target["pos"] as Vector2)).normalized(), Color(0.46, 0.82, 1.0), 6, is_player_tgt)
		var boot_dr: float = 0.20 if float(target.get("buff_anchor_t", 0.0)) > 0.0 else 0.0
		var total_dr: float = minf(0.50, chest_dr + boot_dr)
		if total_dr > 0.0:
			final_d *= (1.0 - total_dr)
	# PvP Anti-One-Shot Burst Gate: within any 0.5s window, a player can take at most 65% Max HP (stops 0.2s Discord 3-2-1 deletes!)
	if is_pvp_hit and final_d > 0.0:
		var bw_t: float = float(target.get("pvp_burst_win_t", -99.0))
		var bw_d: float = float(target.get("pvp_burst_win_d", 0.0))
		if sim_time - bw_t >= 0.5:
			bw_t = sim_time
			bw_d = 0.0
		var max_burst: float = float(target["max_hp"]) * 0.65
		final_d = minf(final_d, maxf(0.0, max_burst - bw_d))
		target["pvp_burst_win_t"] = bw_t
		target["pvp_burst_win_d"] = bw_d + final_d
	if is_player_tgt and free_cast_mode:
		final_d = 0.0
	# RO LUK Crit Damage Bonus (PvP capped +15%) & Lucky Guard (reduces incoming crit dmg!)
	if is_crit and final_d > 0.0:
		if is_orig_hero_atk:
			final_d *= (1.0 + float(get_hero_ro_bonuses()["crit_dmg_add"]))
		if is_orig_hero_tgt:
			final_d *= (1.0 - float(get_hero_ro_bonuses()["crit_def_reduce"]))
	var dmg_i: int = maxi(1 if final_d > 0.0 else 0, int(round(final_d)))
	if float(target.get("shield", 0.0)) > 0.0 and dmg_i > 0:
		var sb_m: float = float(get_hero_ro_bonuses()["shield_break_mult"]) if is_orig_hero_atk else 1.0
		var sh_dmg: float = float(dmg_i) * sb_m
		var abs_sh: float = minf(float(target["shield"]), sh_dmg)
		target["shield"] = float(target["shield"]) - abs_sh
		dmg_i = maxi(0, dmg_i - int(round(abs_sh / maxf(1.0, sb_m))))
		target["block_hit_t"] = 0.24 # Triggers Aion-style Melee_Block_Hit emotion!
	var prev_hp_t: int = int(target["hp"])
	target["hp"] = maxi(0, prev_hp_t - dmg_i)
	target["hurt_flash"] = 0.18
	target["hit_flash_t"] = 0.085
	var hit_dir_rec: Vector2 = ((target["pos"] as Vector2) - (attacker.get("pos", target["pos"]) as Vector2)) if not attacker.is_empty() else Vector2.RIGHT
	if hit_dir_rec.length_squared() > 0.0001:
		target["hit_recoil_dir"] = hit_dir_rec.normalized()
	else:
		target["hit_recoil_dir"] = Vector2.RIGHT
	target["hit_recoil_t"] = 0.17 if (is_crit or prefix == "คอมโบ3!") else 0.13
	target["last_combat_t"] = sim_time
	# Ghost Hood Auto-Save Passive (<30% HP vanish) & Ironclad Helm Reactive Shield (>12% HP hit)!
	if is_pf_tgt and int(target["hp"]) > 0:
		var head_id_p: String = str(craft_sim.equipped["head"].get("item_id", "")) if is_orig_hero_tgt else str(target.get("head_id", ""))
		if head_id_p == "ghost_hood" and float(target["hp"]) < float(target["max_hp"]) * 0.30 and float(target.get("hat_passive_cd", 0.0)) <= 0.0:
			target["hat_passive_cd"] = 18.0
			target["buff_vanish_t"] = 2.0
			target["buff_next_hit_t"] = 3.5
			_grant_shield(target, float(target["max_hp"]) * 0.09)
			target["stun_t"] = 0.0; target["slow_t"] = 0.0; target["heavy_slow_t"] = 0.0
			if is_player_tgt:
				_push_sfx("dodge")
			_set_skill_shout(target, "ม่านหมอกรัตติกาล!", Color(1.00, 0.56, 0.78), 1.30)
			_push_skill_vfx({"kind": "hat_vanish", "from": target["pos"] as Vector2, "to": target["pos"] as Vector2, "radius": 2.1, "col": Color(0.86, 0.24, 0.44), "owner_uid": int(target["uid"]), "life": 0.68, "max_life": 0.68})
			_spawn_hit_sparks(target["pos"] as Vector2, Vector2.UP, Color(0.80, 0.52, 1.0), 10 if is_player_tgt else 5, is_player_tgt)
		elif head_id_p == "ironclad_helm" and float(dmg_i) >= float(target["max_hp"]) * 0.12 and float(target.get("hat_passive_cd", 0.0)) <= 0.0:
			target["hat_passive_cd"] = 18.0
			_grant_shield(target, float(target["max_hp"]) * 0.14)
			if is_player_tgt or (not gvg_sim.active):
				_push_sfx("shield_hit")
			_set_skill_shout(target, "ปราการเหล็กกอธิก!", Color(0.84, 0.92, 1.00), 1.25)
			_push_skill_vfx({"kind": "hat_iron_guard", "from": target["pos"] as Vector2, "to": target["pos"] as Vector2, "radius": 1.85, "col": Color(0.80, 0.88, 1.00), "owner_uid": int(target["uid"]), "life": 0.50, "max_life": 0.50})
			_spawn_hit_sparks(target["pos"] as Vector2, Vector2.UP, Color(0.84, 0.92, 1.00), 8, is_player_tgt)
	if is_orig_hero_tgt and bool(hero.get("on_bicycle", false)) and dmg_i > 0:
		hero["on_bicycle"] = false
	# Balanced Micro Hit-Stop (0.28s internal cooldown on all real-player fighters -> NEVER stun-freezes in 12v12!)
	if is_pf_tgt:
		if sim_time - float(target.get("last_hitstop_t", -9.0)) >= 0.28:
			target["last_hitstop_t"] = sim_time
			target["hitstop_t"] = 0.032
	else:
		target["hitstop_t"] = HITSTOP_SEC
	if not attacker.is_empty():
		attacker["last_combat_t"] = sim_time
		if is_pf_atk:
			if sim_time - float(attacker.get("last_hitstop_t", -9.0)) >= 0.28:
				attacker["last_hitstop_t"] = sim_time
				attacker["hitstop_t"] = 0.028
		else:
			attacker["hitstop_t"] = HITSTOP_SEC * 0.75
	combat_started = true

	var atk_team: String = str(attacker.get("team", ""))
	# Anti-Ranged Free-Snipe Provoke for PvE Monsters!
	if tgt_team == "monster" and not bool(target.get("is_player_fighter", false)) and (atk_team == "hero" or atk_team == "ally"):
		target["provoked_t"] = 9.0
		var tpos_ag: Vector2 = target["pos"]
		if road_sim.active:
			for pm in monsters:
				if bool(pm["alive"]) and not bool(pm.get("leashing", false)) and int(pm["uid"]) != int(target["uid"]):
					if (pm["pos"] as Vector2).distance_squared_to(tpos_ag) <= 3.2 * 3.2:
						pm["provoked_t"] = maxf(float(pm.get("provoked_t", 0.0)), 6.0)
	if is_pf_atk:
		if is_player_atk:
			total_hero_dmg += float(dmg_i)
			if dmg_i > 0:
				combo_hits += 1
				combo_timer = 4.6
				combo_pop_t = 0.24
				var sr_now: Dictionary = get_style_rank_info()
				var new_tier: int = int(sr_now.get("tier", 0))
				if new_tier > combo_rank_tier:
					combo_rank_tier = new_tier
					if new_tier >= 2:
						combo_rank_flash_t = 0.58
						_push_sfx("rank_up_%d" % new_tier)
				elif combo_rank_tier == 0 and new_tier > 0:
					combo_rank_tier = new_tier
				if new_tier >= 6:
					_spawn_hit_sparks(target["pos"] as Vector2, hit_dir_rec, Color(1.0, 0.48, 0.92), 6, false)
				# Chip Posture / Break Gauge on Tank, Elite & Boss Monsters!
				if tgt_team == "monster" and not is_pf_tgt:
					var stag_amt: float = 11.0
					if prefix == "คอมโบ3!":
						stag_amt = 26.0
					elif prefix == "counter":
						stag_amt = 34.0
					elif is_crit:
						stag_amt = 18.0
					_apply_stagger_damage(target, stag_amt, attacker, false)
		# Mech Core Gauge Gain (ICD 0.48s) -> NEVER auto-triggers on player! Waits for [R] Mech Transform!
		if sim_time - float(attacker.get("last_od_gain_t", -9.0)) >= 0.48 and float(attacker.get("mech_active_t", 0.0)) <= 0.0:
			attacker["last_od_gain_t"] = sim_time
			var ro_od_m: float = float(get_hero_ro_bonuses()["od_gain_mult"]) if is_orig_hero_atk else 1.0
			var style_od_m: float = float(get_style_rank_info().get("mech_mult", 1.0)) if (is_player_atk and not _has_pvp_context()) else 1.0
			var od_add: float = 10.5 * float(get_unit_gear_defs(attacker).get("od_mult", 1.0)) * ro_od_m * style_od_m
			add_mech_gauge(attacker, od_add)
		var ls_pct: float = (0.26 if float(attacker.get("buff_lifesteal_t", 0.0)) > 0.0 else 0.0) + (roulette.get_lifesteal_bonus(gvg_sim.active) if is_orig_hero_atk else 0.0)
		if ls_pct > 0.0 and dmg_i > 0:
			# Guardrail #5: Lifesteal Cap (max 6% Max HP/sec -> stops AGI60 immortal boss drain-tanking!)
			var ls_wt: float = float(attacker.get("ls_win_t", -9.0))
			var ls_wa: float = float(attacker.get("ls_win_amt", 0.0))
			if sim_time - ls_wt >= 1.0:
				ls_wt = sim_time
				ls_wa = 0.0
			var ls_cap: float = float(attacker.get("max_hp", 1000)) * 0.06
			var raw_ls: float = minf(float(dmg_i) * ls_pct, maxf(0.0, ls_cap - ls_wa))
			if raw_ls >= 1.0:
				attacker["ls_win_t"] = ls_wt
				attacker["ls_win_amt"] = ls_wa + raw_ls
				var ls_amt: int = maxi(1, int(round(raw_ls)))
				var old_hp_ls: int = int(attacker["hp"])
				attacker["hp"] = mini(int(attacker["max_hp"]), old_hp_ls + ls_amt)
				if ls_amt > 0:
					if is_orig_hero_atk:
						# Coalesce simultaneous AoE cleave hits cleanly into 1 crisp emerald heal orb + green +XX number (even at full HP!)
						var merged_ls: bool = false
						for ob_ex in buff_orbs:
							if str(ob_ex.get("kind", "")) == "lifesteal_heal" and float(ob_ex.get("t", 1.0)) < 0.06:
								ob_ex["heal_amt"] = int(ob_ex.get("heal_amt", 0)) + ls_amt
								merged_ls = true
								break
						if not merged_ls:
							buff_orbs.append({
								"kind": "lifesteal_heal",
								"start": target["pos"] as Vector2,
								"col": Color(0.30, 0.98, 0.50),
								"t": 0.0, "dur": 0.22,
								"arc_side": 1.0 if (rng.randi() % 2 == 0) else -1.0,
								"is_lv2": false,
								"heal_amt": ls_amt,
							})
					elif is_player_atk:
						_spawn_dmg_num(attacker["pos"] as Vector2, "+%d" % ls_amt, Color(0.30, 0.98, 0.48), false, false, "heal")

	var is_small_ai: bool = (not is_player_atk) and (not is_player_tgt)
	var is_exec_kill: bool = (is_player_atk and tgt_team == "monster" and not is_pf_tgt and int(target["hp"]) <= 0 and (is_crit or prefix == "คอมโบ3!" or prefix == "counter" or float(prev_hp_t) <= float(target.get("max_hp", 1)) * 0.25))
	var d_kind: String = "taken" if is_player_tgt else ("ally" if is_small_ai else ("execute" if is_exec_kill else ("counter" if prefix == "counter" else ("crit" if is_crit else "normal"))))
	var d_col: Color = Color(1.0, 0.30, 0.26) if is_player_tgt else (Color(0.84, 0.92, 1.0, 0.85) if is_small_ai else (Color(1.0, 0.42, 0.20) if is_exec_kill else (Color(0.46, 0.98, 1.0) if prefix == "counter" else (Color(1.0, 0.94, 0.32) if is_crit else Color(1.0, 1.0, 1.0)))))
	# Pure Ragnarok-style numbers ONLY (ZERO icons or long text prefixes!)
	var label_t: String = str(dmg_i)
	var hit_dir: Vector2 = ((target["pos"] as Vector2) - (attacker.get("pos", target["pos"]) as Vector2)) if not attacker.is_empty() else Vector2.RIGHT
	if is_exec_kill:
		_push_sfx("execute_finish")
		_trigger_cam_zoom_pulse(-0.12, 0.30)
		_spawn_hit_sparks(target["pos"] as Vector2, hit_dir, Color(1.0, 0.48, 0.18), 14, true)
		_push_skill_vfx({"kind": "finisher_burst", "from": target["pos"] as Vector2, "to": target["pos"] as Vector2, "radius": 1.45, "col": Color(1.0, 0.52, 0.18), "life": 0.28, "max_life": 0.28})
	elif prefix == "คอมโบ3!" and is_player_atk:
		_push_sfx("finisher_hit")
		target["hitstop_t"] = maxf(float(target.get("hitstop_t", 0.0)), 0.050)
		if not attacker.is_empty():
			attacker["hitstop_t"] = maxf(float(attacker.get("hitstop_t", 0.0)), 0.036)
		_spawn_hit_sparks(target["pos"] as Vector2, hit_dir, Color(1.0, 0.88, 0.28), 12, true)
		_push_skill_vfx({"kind": "finisher_burst", "from": target["pos"] as Vector2, "to": target["pos"] as Vector2, "radius": 1.25, "col": Color(1.0, 0.88, 0.30), "life": 0.24, "max_life": 0.24})
	elif is_crit and not is_small_ai:
		_push_sfx("crit")
		_push_sfx("crit_layer")
		_spawn_hit_sparks(target["pos"] as Vector2, hit_dir, Color(1.0, 0.86, 0.24), 10, true)
	elif not is_small_ai:
		_push_sfx("hit")
		_spawn_hit_sparks(target["pos"] as Vector2, hit_dir, Color(1.0, 0.56, 0.28) if is_player_tgt else Color(0.98, 0.94, 0.72), 6, false)
	else:
		_spawn_hit_sparks(target["pos"] as Vector2, hit_dir, Color(0.55, 0.90, 1.0), 3, false)
	# Multi-Hit Pumping Yellow Total:
	# - Sub-hits pop as FAST-FADING WHITE digits (`0.38s`) so they quickly get out of the way!
	# - ONLY the cumulative TOTAL is BRIGHT YELLOW, pumping in-place and growing bigger with every hit (100 -> 200 -> 300)!
	# - Normal single-hit clicks stay crisp white (or gold Crit starburst) with ZERO yellow total!
	var is_visual_multi: bool = prefix.begins_with("visual_multi:")
	var is_multi_hit: bool = prefix.begins_with("multi_hit:")
	var show_num_now: bool = (not gvg_sim.active) or is_player_tgt or is_player_atk
	if is_visual_multi and is_player_atk and dmg_i > 0:
		# Single-VFX Fake Multi-Hit: real damage applied ONCE (zero extra 3D meshes/hitboxes!), popped visually as N rapid staggered hits + pumping yellow total!
		var vm_parts: PackedStringArray = prefix.split(":")
		var vm_n: int = clampi(int(vm_parts[1]) if vm_parts.size() >= 2 else 3, 2, 5)
		var t_uid_vm: int = int(target.get("uid", -999))
		var t_pos_vm: Vector2 = target["pos"] as Vector2
		var weights: Array = [0.30, 0.33, 0.37] if vm_n == 3 else ([0.45, 0.55] if vm_n == 2 else [0.22, 0.24, 0.26, 0.28])
		var sum_so_far: int = 0
		for k in range(vm_n):
			var w_k: float = float(weights[k]) if k < weights.size() else (1.0 / float(vm_n))
			var val_k: int = maxi(1, dmg_i - sum_so_far) if k == vm_n - 1 else maxi(1, int(round(float(dmg_i) * w_k)))
			if k < vm_n - 1 and sum_so_far + val_k >= dmg_i:
				val_k = maxi(1, dmg_i - sum_so_far - (vm_n - 1 - k))
			sum_so_far += val_k
			if k == 0:
				_spawn_dmg_num(t_pos_vm, str(val_k), Color.WHITE, false, false, "multi_sub", 1, t_uid_vm)
				_spawn_dmg_num(t_pos_vm, str(sum_so_far), Color(1.0, 0.96, 0.16), false, false, "total", 1, t_uid_vm)
			elif pending_visual_hits.size() < 96:
				pending_visual_hits.append({
					"t": 0.08 * float(k), "target": target, "pos": t_pos_vm,
					"t_uid": t_uid_vm, "val": val_k, "run_sum": sum_so_far, "step": k + 1,
				})
	elif is_multi_hit and is_player_atk and dmg_i > 0:
		var m_parts: PackedStringArray = prefix.split(":")
		var mh_idx: int = int(m_parts[1]) if m_parts.size() >= 2 else 1
		var mh_tot: int = int(m_parts[2]) if m_parts.size() >= 3 else 2
		var t_uid: int = int(target.get("uid", -999))
		var tr: Dictionary = _ro_combo_tracker.get(t_uid, {}) as Dictionary
		if mh_idx <= 1 or tr.is_empty() or (sim_time - float(tr.get("last_t", -99.0))) > 1.8:
			tr = {"sum": 0, "hits": 0, "last_t": sim_time}
		tr["sum"] = int(tr["sum"]) + dmg_i
		tr["hits"] = int(tr["hits"]) + 1
		tr["last_t"] = sim_time
		# 1. Fast-fading white sub-hit digit below
		_spawn_dmg_num(target["pos"] as Vector2, str(dmg_i), Color.WHITE, false, false, "multi_sub", mh_idx, t_uid)
		# 2. Single Bright Yellow Total above — pumps and grows bigger with every hit (step 1 -> 2 -> 3)!
		_spawn_dmg_num(target["pos"] as Vector2, str(int(tr["sum"])), Color(1.0, 0.96, 0.16), false, false, "total", int(tr["hits"]), t_uid)
		if mh_idx >= mh_tot:
			_ro_combo_tracker.erase(t_uid)
		else:
			_ro_combo_tracker[t_uid] = tr
	elif show_num_now:
		_spawn_dmg_num(target["pos"] as Vector2, label_t, d_col, d_kind in ["crit", "execute", "counter"], is_small_ai, d_kind)

	if int(target["hp"]) <= 0:
		target["alive"] = false
		if is_pf_tgt:
			HumanBrain.cancel_charge(target)
		if gvg_sim.active:
			gvg_sim.on_unit_killed(self, target)
			# GvG Kill/Assist Recovery (+10% HP to killer + nearby winning teammates -> replaces unfair Flag Regen!)
			if not attacker.is_empty() and bool(attacker.get("alive", false)):
				var t_kpos: Vector2 = target["pos"] as Vector2
				for al_k in get_ally_targets_in_radius(attacker, t_kpos, 7.6):
					if (al_k["pos"] as Vector2).distance_squared_to(t_kpos) <= 7.5 * 7.5:
						var rec_hp: int = maxi(1, int(round(float(al_k["max_hp"]) * 0.10)))
						al_k["hp"] = mini(int(al_k["max_hp"]), int(al_k["hp"]) + rec_hp)
			death_fx.append({"pos": target["pos"] as Vector2, "col": target.get("col", Color.RED) as Color, "size": 22.0, "life": 0.45, "max_life": 0.45})
		elif get_unit_side(target) == "pve_mob":
			_on_monster_killed(target, attacker)
		elif is_orig_hero_tgt:
			_log_ev("☠ ฮีโร่ล้มลง! (กดปุ่ม '🔄 สู้รอบใหม่' หรือ [R])")
	elif tgt_team == "monster":
		var p2_glb: String = str(MonsterReg.get_monster(str(target.get("monster_id", target.get("mob_id", "")))).get("phase2_glb", ""))
		if not p2_glb.is_empty() and not bool(target.get("phase2_transformed", false)) and float(target["hp"]) <= float(target["max_hp"]) * 0.55:
			target["phase2_transformed"] = true
			target["dmg"] = float(target["dmg"]) * 1.18
			target["move_spd"] = float(target["move_spd"]) * 1.15
			_push_sfx("boss_roar")
			_spawn_hit_sparks(target["pos"] as Vector2, Vector2.RIGHT, Color(0.95, 0.26, 0.34), 14, true)
		if str(target.get("category", "")) == "boss" and not bool(target["enraged"]) and float(target["hp"]) <= float(target["max_hp"]) * 0.50:
			target["enraged"] = true
			target["dmg"] = float(target["dmg"]) * 1.25
			target["move_spd"] = float(target["move_spd"]) * 1.15
			_push_sfx("boss_roar")
			_spawn_hit_sparks(target["pos"] as Vector2, Vector2.RIGHT, Color(1.0, 0.28, 0.20), 14, true)
			_log_ev("🔥 %s เข้าสู่โหมดคลั่ง PHASE 2! (+25%% ดาเมจ)" % str(target["name_th"]))
	return float(dmg_i)


func _on_monster_killed(mob: Dictionary, killer: Dictionary = {}) -> void:
	# Cancel any lingering telegraphs & spawn satisfying 3D knock-launch + soul-ember shatter + Homing Soul Orbs!
	var uid: int = int(mob["uid"])
	for i in range(telegraphs.size() - 1, -1, -1):
		if int(telegraphs[i].get("owner_uid", -998)) == uid:
			telegraphs.remove_at(i)
	var mpos_k: Vector2 = mob["pos"] as Vector2
	var mcat_k: String = str(mob.get("category", "normal"))
	var mcol_k: Color = mob.get("col", Color(0.95, 0.36, 0.28)) as Color
	var kdir: Vector2 = mob.get("hit_recoil_dir", Vector2.RIGHT) as Vector2
	if kdir.length_squared() < 0.001:
		kdir = Vector2.RIGHT.rotated(rng.randf_range(0.0, TAU))
	else:
		kdir = kdir.normalized()
	death_fx.append({
		"pos": mpos_k, "col": mcol_k,
		"size": 34.0 if mcat_k == "boss" else 20.0,
		"life": 0.48, "max_life": 0.48,
	})
	# Keep slain monster rig alive briefly for 0.45s knock-launch & soul-shatter dissolve!
	if dying_mobs.size() < 18:
		dying_mobs.append({
			"uid": uid, "pos": mpos_k, "elev_y": float(mob.get("elev_y", 0.0)),
			"vel": kdir * (3.6 if mcat_k == "normal" else 2.2),
			"facing": float(mob.get("facing", 0.0)),
			"life": 0.44, "max_life": 0.44, "col": mcol_k,
		})
	_push_skill_vfx({
		"kind": "death_shatter", "from": mpos_k, "to": mpos_k + kdir * 1.4,
		"radius": 2.2 if mcat_k == "boss" else 1.35, "col": mcol_k,
		"life": 0.46, "max_life": 0.46,
	})
	if gvg_sim.active:
		return
	var killer_is_player: bool = (not killer.is_empty()) and is_unit_player_controlled(killer)
	if killer_is_player:
		# Multi-Kill Streak Callout (DOUBLE -> TRIPLE -> QUADRA -> PENTA -> MASSACRE!)
		multi_kill_count = (multi_kill_count + 1) if multi_kill_timer > 0.0 else 1
		multi_kill_timer = 3.4
		if multi_kill_count >= 2:
			_push_sfx("kill_burst")
			multi_kill_banner_t = 1.95
			if multi_kill_count == 2:
				multi_kill_banner_txt = "DOUBLE KILL! ×2"
				multi_kill_banner_col = Color(0.36, 0.94, 1.00)
			elif multi_kill_count == 3:
				multi_kill_banner_txt = "TRIPLE KILL! ×3"
				multi_kill_banner_col = Color(1.00, 0.86, 0.24)
			elif multi_kill_count == 4:
				multi_kill_banner_txt = "QUADRA KILL! ×4"
				multi_kill_banner_col = Color(1.00, 0.56, 0.16)
			elif multi_kill_count == 5:
				multi_kill_banner_txt = "PENTA KILL! ×5"
				multi_kill_banner_col = Color(1.00, 0.30, 0.36)
			else:
				multi_kill_banner_txt = "MASSACRE! ×%d" % multi_kill_count
				multi_kill_banner_col = Color(1.00, 0.92, 0.44)
		# Homing Soul Orbs arcing straight from slain mob into Hero -> visibly charges [R] Mech Core!
		if float(killer.get("mech_active_t", 0.0)) <= 0.0 and buff_orbs.size() < 24:
			var n_orbs: int = 3 if mcat_k == "boss" else (2 if (mcat_k == "elite" or float(mob.get("stagger_max", 0.0)) > 0.0) else 1)
			for oi in range(n_orbs):
				var o_ang: float = float(oi) * (TAU / float(maxi(1, n_orbs))) + rng.randf_range(-0.4, 0.4)
				buff_orbs.append({
					"kind": "soul_orb",
					"start": mpos_k + Vector2(cos(o_ang), sin(o_ang)) * 0.25,
					"col": Color(0.34, 0.96, 1.00) if (oi % 2 == 0) else Color(1.00, 0.84, 0.28),
					"t": -float(oi) * 0.06, "dur": 0.42,
					"arc_side": 1.0 if ((uid + oi) % 2 == 0) else -1.0,
					"is_lv2": n_orbs >= 2,
					"mech_gain": 4.8 * float(get_style_rank_info().get("mech_mult", 1.0)),
				})
	# PvE Leveling Mech Kill Extension (+1.5s per kill up to 30.0s remaining cap; PvP/GvG stays fixed 18.0s!)
	if not killer.is_empty() and float(killer.get("mech_active_t", 0.0)) > 0.0 and not _has_pvp_context():
		var next_mt: float = minf(MechReg.MECH_PVE_MAX_CAP_SEC, float(killer["mech_active_t"]) + MechReg.MECH_PVE_KILL_EXTEND_SEC)
		killer["mech_active_t"] = next_mt
		killer["mech_max_t"] = maxf(float(killer.get("mech_max_t", MechReg.MECH_DURATION_SEC)), next_mt)
		killer["overdrive_active_t"] = next_mt
		if is_unit_player_controlled(killer):
			_push_sfx("mech_computer")
	road_sim.on_monster_killed(self, mob)
	_log_ev("🏆 ปราบ %s (Lv.%d)!" % [str(mob["name_th"]), int(mob.get("lv", 1))])


func get_active_skills_for_unit(u: Dictionary) -> Array:
	## 100v100 Balanced Mech Rule: keep exact same weapon Q/E skills, radius & range (NO oversized Mech AoE!)
	var st: Dictionary = get_unit_gear_defs(u)
	return (st["weapon_def"] as Dictionary).get("skills", []) as Array


func add_mech_gauge(u: Dictionary, amount: float) -> void:
	if u.is_empty() or float(u.get("mech_active_t", 0.0)) > 0.0:
		return
	var eff_amt: float = amount
	# Rare & Epic PvP/GvG Mech [R]: ~2.5 transforms per 3-min match so transforming feels like a true clutch ultimate!
	if _has_pvp_context() and eff_amt > 0.0:
		eff_amt *= 0.33
	if int(u.get("uid", -1)) == 0 and roulette != null and eff_amt > 0.0:
		eff_amt *= roulette.get_mech_gauge_mult(gvg_sim.active)
	var prev_g: float = float(u.get("mech_gauge", 0.0))
	var next_g: float = clampf(prev_g + eff_amt, 0.0, 100.0)
	u["mech_gauge"] = next_g
	u["overdrive"] = next_g
	if eff_amt > 0.0:
		u["last_combat_t"] = sim_time
	if next_g >= 100.0 and not bool(u.get("mech_ready_announced", false)):
		u["mech_ready_announced"] = true
		if is_unit_player_controlled(u):
			_push_sfx("level_up")
			_log_ev("⚡ แกนหุ่นรูนเต็ม 100%! กด [R] เพื่อแปลงร่างหุ่นยนต์ 3D!")


func trigger_hero_mech_transform() -> bool:
	return trigger_fighter_mech_transform(get_player_unit())


func _set_skill_shout(u: Dictionary, txt: String, col: Color = Color(1.0, 0.96, 0.80), dur: float = 1.35) -> void:
	if u.is_empty() or txt.is_empty():
		return
	u["skill_shout_txt"] = txt
	u["skill_shout_col"] = col
	u["skill_shout_t"] = dur
	u["skill_shout_max"] = dur


func trigger_fighter_mech_transform(u: Dictionary) -> bool:
	if u.is_empty() or not bool(u.get("alive", false)):
		return false
	if float(u.get("mech_active_t", 0.0)) > 0.0:
		return false
	var is_player_u: bool = is_unit_player_controlled(u)
	var free_now: bool = (free_cast_mode and is_player_u)
	if not free_now and float(u.get("mech_gauge", 0.0)) < 100.0:
		return false
	var mid: String = MechReg.get_mech_for_weapon(str(u.get("weapon_id", "cutlass")))
	u["mech_id"] = mid
	var mdef: Dictionary = MechReg.get_mech(mid)
	u["mech_gauge"] = 0.0
	u["overdrive"] = 0.0
	u["mech_ready_announced"] = false
	var base_mech_dur: float = MechReg.MECH_PVP_DURATION_SEC if _has_pvp_context() else MechReg.MECH_DURATION_SEC
	var eff_mech_dur: float = base_mech_dur + (float(get_hero_ro_bonuses().get("mech_dur_add", 0.0)) if int(u.get("uid", -1)) == 0 else 0.0)
	u["mech_transform_t"] = MechReg.MECH_TRANSFORM_SEC
	u["mech_transform_swapped"] = false
	u["mech_active_t"] = eff_mech_dur + MechReg.MECH_TRANSFORM_SEC
	u["mech_max_t"] = eff_mech_dur
	u["mech_pvp_ext_used"] = 0.0
	u["overdrive_active_t"] = eff_mech_dur + MechReg.MECH_TRANSFORM_SEC
	u["was_mech_active"] = true
	u["stand_left"] = maxf(float(u.get("stand_left", 0.0)), MechReg.MECH_TRANSFORM_SEC)
	u["cc_immune_t"] = maxf(float(u.get("cc_immune_t", 0.0)), MechReg.MECH_TRANSFORM_SEC)
	u["iframe_t"] = maxf(float(u.get("iframe_t", 0.0)), 0.45)
	u["stun_t"] = 0.0; u["slow_t"] = 0.0; u["heavy_slow_t"] = 0.0
	u["on_bicycle"] = false
	# Instant Q & E Cooldown Reset on Transform -> unleash Mech combo IMMEDIATELY!
	var m_cds: Array = u.get("skill_cds", [])
	if m_cds.size() >= 2:
		m_cds[0] = 0.0
		m_cds[1] = 0.0
		u["skill_cds"] = m_cds
	_grant_shield(u, float(u["max_hp"]) * float(mdef.get("shield_pct", MechReg.MECH_SHIELD_PCT)))
	var upos: Vector2 = u["pos"] as Vector2
	var mcol: Color = mdef.get("aura_col", Color(1.0, 0.72, 0.20)) as Color
	_push_sfx("mech_computer")
	_spawn_hit_sparks(upos, Vector2.UP, mcol, 10, is_player_u)
	_push_skill_vfx({"kind": "mech_burst", "pos": upos, "radius": 2.6, "col": mcol, "life": 0.42, "max_life": 0.42})
	_set_skill_shout(u, "%s!" % str(mdef["name_th"]), mcol.lightened(0.28), 1.55)
	if is_player_u:
		_log_ev("🤖 กำลังแปลงร่าง [%s] (+15%% โจมตี/เกราะ/โล่ · -15%% CC)" % str(mdef["name_th"]))
	return true


func trigger_hero_normal_attack(aim_pos: Vector2) -> bool:
	return execute_fighter_normal_attack(get_player_unit(), aim_pos)


func execute_fighter_normal_attack(u: Dictionary, aim_pos: Vector2) -> bool:
	if u.is_empty() or not bool(u.get("alive", false)) or float(u.get("stun_t", 0.0)) > 0.0 or float(u.get("atk_cd", 0.0)) > 0.0:
		return false
	var is_orig_hero: bool = (int(u.get("uid", -1)) == 0)
	var is_player_u: bool = is_unit_player_controlled(u)
	if is_player_u and bool(u.get("charging_slow", false)):
		return false
	if road_sim.active and _is_in_road_safe_campfire(u["pos"] as Vector2):
		if is_player_u and sim_time - float(u.get("last_safe_warn_t", -9.0)) > 1.5:
			u["last_safe_warn_t"] = sim_time
			_spawn_dmg_num(u["pos"] as Vector2, "⛺ ออกนอกกองไฟก่อนโจมตี!", Color(1.0, 0.84, 0.34), false)
		return false
	var hpos: Vector2 = u["pos"]
	var aim_dir: Vector2 = (aim_pos - hpos)
	if aim_dir.length_squared() < 0.001:
		aim_dir = Vector2.RIGHT.rotated(float(u["facing"]))
	else:
		aim_dir = aim_dir.normalized()
		u["facing"] = aim_dir.angle()
		if is_player_u:
			u["visual_facing"] = u["facing"]
	if is_player_u and auto_attack_uid < 0:
		u["move_target"] = Vector2(-1.0, -1.0)

	var in_mech: bool = float(u.get("mech_active_t", 0.0)) > 0.0
	var mdef_na: Dictionary = MechReg.get_mech(str(u.get("mech_id", "blade_bot"))) if in_mech else {}
	var frenzy_m: float = 1.35 if float(u.get("buff_frenzy_t", 0.0)) > 0.0 else 1.0
	var roul_spd: float = (1.0 + roulette.get_atk_spd_bonus(gvg_sim.active)) if is_orig_hero else 1.0
	var style_aspd: float = (1.0 + float(get_style_rank_info().get("atk_spd_add", 0.0))) if (is_orig_hero and not gvg_sim.active) else 1.0
	var base_cd_na: float = float(mdef_na.get("atk_cd", u.get("atk_cd_base", 0.95))) if in_mech else float(u.get("atk_cd_base", 0.95))
	u["atk_cd"] = base_cd_na / (frenzy_m * roul_spd * style_aspd)
	u["atk_cd_last"] = float(u["atk_cd"])
	u["stand_left"] = float(u.get("stand_time", 0.12))
	u["on_bicycle"] = false
	u["last_combat_t"] = sim_time
	combat_started = true

	var step: int = (int(u.get("combo_step", 0)) % 3) + 1
	u["combo_step"] = step
	u["combo_reset_t"] = 1.6
	var anim_d: float = clampf(float(u["atk_cd"]) * 0.92, 0.34, 0.56)
	u["atk_anim_dur"] = anim_d
	u["atk_anim_t"] = anim_d
	u["atk_anim_step"] = step
	var step_mult: float = 1.0 if step == 1 else (1.12 if step == 2 else 1.48)
	var st: Dictionary = get_unit_gear_defs(u)
	var w_id: String = str(u.get("weapon_id", "cutlass"))
	if step == 3:
		add_mech_gauge(u, 8.0)
		if w_id == "cutlass":
			u["buff_swift_t"] = 2.0

	var roul_dmg: float = roulette.get_dmg_bonus(gvg_sim.active) if is_orig_hero else 0.0
	var mech_dmg_m: float = float(mdef_na.get("dmg_mult", 1.34)) if in_mech else 1.0
	var has_counter_na: bool = is_player_u and float(u.get("perfect_counter_t", 0.0)) > 0.0
	if has_counter_na:
		u["perfect_counter_t"] = 0.0
	var pvp_na_boost: float = 1.125 if _has_pvp_context() else 1.0
	var dmg_bonus: float = (1.0 + roul_dmg + (0.18 if float(u.get("buff_frenzy_t", 0.0)) > 0.0 else 0.0) + (0.30 if has_counter_na else 0.0)) * mech_dmg_m * pvp_na_boost
	var crit_c: float = 1.0 if has_counter_na else (get_unit_crit_chance(u) + (0.35 if (step == 3 and w_id == "steam_rifle" and not in_mech) else 0.0))
	var atk_r: float = float(mdef_na.get("atk_range", 2.3)) if in_mech else float(u.get("atk_range", 2.0))
	var p_col: Color = Color(1.0, 0.90, 0.28) if has_counter_na else ((mdef_na.get("accent", Color(1.0, 0.78, 0.24)) as Color) if in_mech else ((st["weapon_def"]["accent"] as Color) if get_unit_side(u) == "blue" else Color(1.0, 0.40, 0.32)))
	var ranged_now: bool = bool(mdef_na.get("is_ranged", false)) if in_mech else bool(u.get("is_ranged", false))

	if ranged_now:
		if is_player_u:
			if w_id == "steam_rifle":
				_push_sfx("rifle_na3" if step == 3 else "rifle_na")
			else:
				_push_sfx("staff_na")
		var p_spd: float = 16.5 if in_mech else (14.0 if w_id == "steam_rifle" else 11.5)
		var pre_cr: bool = has_counter_na or (rng.randf() <= crit_c)
		var mz: Dictionary = _get_weapon_muzzle(u, aim_dir, in_mech, w_id)
		var p_start: Vector2 = mz["pos"] as Vector2
		var p_my: float = float(mz["y"])
		projectiles.append({
			"owner_team": str(u["team"]), "owner_ref": u,
			"kind": "bullet" if (in_mech or w_id == "steam_rifle") else "orb",
			"w_id": w_id, "is_mech": in_mech, "pre_crit": pre_cr, "is_counter": has_counter_na,
			"origin": p_start, "pos": p_start, "muzzle_y": p_my, "dir": aim_dir, "speed": p_spd * (1.15 if pre_cr else 1.0),
			"max_dist": atk_r + 0.65, "traveled": 0.0, "pierce": false,
			"hit_uids": {}, "dmg": float(u["dmg"]) * step_mult * dmg_bonus,
			"crit_c": crit_c, "step": step, "col": p_col,
		})
		# Crisp Anime Muzzle Flash / Staff Cast Sparkle right at barrel / crystal tip!
		_push_skill_vfx({
			"kind": "muzzle_flash", "from": p_start, "to": p_start + aim_dir * 0.9,
			"muzzle_y": p_my, "col": Color(1.0, 0.88, 0.28) if pre_cr else p_col,
			"is_crit": pre_cr, "step": step, "is_mech": in_mech, "w_id": w_id,
			"life": 0.18 if (pre_cr or step == 3) else 0.12, "max_life": 0.18 if (pre_cr or step == 3) else 0.12,
		})
		return true

	# Weighty Synced 3D Melee Hit-Frame + Crisp Step-In Lunge on 3rd combo hit!
	var hit_delay: float = 0.19 if w_id == "brass_hammer" else (0.16 if w_id == "harpoon" else 0.13)
	u["swing_lock_t"] = hit_delay + 0.04
	if step == 3 or has_counter_na:
		_move_with_collision(u, aim_dir * (0.42 if has_counter_na else 0.36))
	pending_attacks.append({
		"delay": hit_delay, "owner_ref": u, "w_id": w_id, "aim_dir": aim_dir,
		"atk_r": atk_r, "step": step, "step_mult": step_mult,
		"dmg_bonus": dmg_bonus, "crit_c": crit_c, "col": p_col,
		"is_counter": has_counter_na,
		"in_mech": in_mech, "mech_sfx_atk": str(mdef_na.get("sfx_atk", "heavy_slam")),
	})
	return true


func _apply_same_skill_dr(tgt: Dictionary, skill_id: String, attacker_ref: Dictionary) -> float:
	## Albion/GW2 Anti-Mono-Stack Rule:
	## - Same skill_id hit by DIFFERENT players within 3.0s scales 100% -> 65% -> 40%!
	## - Zero penalty in 1v1, Solo PvE, or Balanced 5-Weapon Parties (each player has a distinct skill_id!).
	if skill_id.is_empty():
		return 1.0
	var base_sid: String = skill_id.replace("_2", "")
	var a_uid: int = int(attacker_ref.get("uid", -999))
	var rec_all: Dictionary = tgt.get("recent_skills", {})
	var arr: Array = rec_all.get(base_sid, [])
	var other_hits: int = 0
	var fresh: Array = []
	var seen_other_uids: Dictionary = {}
	for entry in arr:
		if sim_time - float(entry["t"]) <= 3.0:
			fresh.append(entry)
			var euid: int = int(entry["uid"])
			if euid != a_uid and not seen_other_uids.has(euid):
				seen_other_uids[euid] = true
				other_hits += 1
	fresh.append({"uid": a_uid, "t": sim_time})
	rec_all[base_sid] = fresh
	tgt["recent_skills"] = rec_all
	if other_hits == 0: return 1.0
	if base_sid.begins_with("auto_"):
		return 0.85 if other_hits == 1 else 0.72
	if other_hits == 1: return 0.65
	return 0.40


func _try_interrupt_unit(tgt: Dictionary, charge_stage: int = 0) -> bool:
	## 10/10 Counterplay + Elite/Boss Poise:
	## - Normal mobs & player fighters can be interrupted by any interrupt skill.
	## - Elite & Boss PvE monsters have Super-Armor Poise while casting Red Telegraphs -> MUST use Charged Stage 1-2 (`charge_stage >= 1`) to shatter Poise!
	var tuid: int = int(tgt.get("uid", -999))
	var is_poise_boss: bool = (not bool(tgt.get("is_player_fighter", false))) and str(tgt.get("category", "")) in ["elite", "boss"]
	var has_active_tg: bool = float(tgt.get("casting_t", 0.0)) > 0.0
	if not has_active_tg:
		for tg_chk in telegraphs:
			if int(tg_chk.get("owner_uid", -1)) == tuid and str(tg_chk.get("owner_team", "")) == str(tgt.get("team", "")):
				has_active_tg = true
				break
	if is_poise_boss and has_active_tg and charge_stage < 1:
		_push_sfx("shield_hit")
		return false

	var cancelled: bool = false
	for ti in range(telegraphs.size() - 1, -1, -1):
		var tg_i: Dictionary = telegraphs[ti]
		if int(tg_i.get("owner_uid", -1)) == tuid and str(tg_i.get("owner_team", "")) == str(tgt.get("team", "")):
			telegraphs.remove_at(ti)
			cancelled = true
	if float(tgt.get("casting_t", 0.0)) > 0.0:
		tgt["casting_t"] = 0.0
		cancelled = true
	if bool(tgt.get("charging_slow", false)) or int(tgt.get("ai_charge_slot", -1)) >= 0:
		HumanBrain.cancel_charge(tgt)
		if is_unit_player_controlled(tgt):
			player_charge_broken = true
		cancelled = true
	if cancelled:
		_push_sfx("wall_slam")
		_spawn_hit_sparks(tgt["pos"] as Vector2, Vector2.UP, Color(1.0, 0.88, 0.24), 10, true)
		# Interrupting an active monster telegraph shatters Posture / Armor Break immediately!
		if str(tgt.get("team", "")) == "monster" and not bool(tgt.get("is_player_fighter", false)):
			_apply_stagger_damage(tgt, 999.0, hero, true)
	return cancelled


func _resolve_pending_melee(pa: Dictionary) -> void:
	var owner_ref: Dictionary = pa["owner_ref"]
	if not bool(owner_ref.get("alive", false)):
		return
	var hpos: Vector2 = owner_ref["pos"]
	var aim_dir: Vector2 = pa["aim_dir"]
	var atk_r: float = float(pa["atk_r"])
	var step: int = int(pa["step"])
	var w_id: String = str(pa["w_id"])
	var is_player_owner: bool = is_unit_player_controlled(owner_ref)

	# Play Crisp Weapon-Matched Layered Sound & Slash Arc RIGHT on the 3D Swing Hit-Frame (same clean identity for Human & Mech!)
	if is_player_owner:
		if w_id == "brass_hammer":
			_push_sfx("hammer_na")
		elif w_id == "harpoon":
			_push_sfx("scythe_na")
		else:
			_push_sfx("sword_na3" if step == 3 else "sword_na")
	var is_m_na: bool = bool(pa.get("in_mech", false))
	# Visual slash radius matches ACTUAL blade swing & hit reach 1:1 (never overshoots past real hit distance!)
	var vis_r: float = atk_r * (0.78 if is_m_na else 0.72)
	_push_slash_fx({
		"kind": "arc", "w_id": w_id, "is_mech": is_m_na, "is_skill": false,
		"pos": hpos, "end": hpos + aim_dir * vis_r, "ang": aim_dir.angle(),
		"radius": vis_r, "y": 0.68 if is_m_na else 0.46,
		"col": pa["col"], "step": step, "life": 0.24, "max_life": 0.24,
	})

	var targets: Array[Dictionary] = get_enemy_targets_in_radius(owner_ref, hpos, atk_r + 1.5)

	# STRICT SINGLE-TARGET + Fair Connect Grace (`+0.25` tiles — prevents infinite backwards kite-slashing!)
	var best_tgt: Dictionary = {}
	var best_score: float = 9999.0
	for tgt in targets:
		var tpos: Vector2 = tgt["pos"]
		var dv: Vector2 = tpos - hpos
		var d: float = dv.length()
		if d > atk_r + float(tgt["radius"]) + 0.25:
			continue
		var ang_diff: float = absf(wrapf(dv.angle() - aim_dir.angle(), -PI, PI))
		var cone_lim: float = 1.15 if step == 3 else 0.92
		if ang_diff <= cone_lim or d < 1.1:
			var lock_bonus: float = -100.0 if (is_player_owner and auto_attack_uid >= 0 and int(tgt.get("uid", -1)) == auto_attack_uid) else 0.0
			var sc: float = d + ang_diff * 1.4 + lock_bonus
			if sc < best_score:
				best_score = sc
				best_tgt = tgt
	if not best_tgt.is_empty():
		var d_hit: float = (best_tgt["pos"] as Vector2).distance_to(hpos)
		var is_cnt_pa: bool = bool(pa.get("is_counter", false))
		var is_cr: bool = is_cnt_pa or (rng.randf() <= float(pa["crit_c"]))
		var tip_bonus: float = 1.20 if (w_id == "harpoon" and d_hit >= atk_r * 0.65) else 1.0
		var same_w_dr: float = _apply_same_skill_dr(best_tgt, "auto_" + w_id, owner_ref) if gvg_sim.active else 1.0
		var raw: float = float(owner_ref["dmg"]) * float(pa["step_mult"]) * float(pa["dmg_bonus"]) * tip_bonus * same_w_dr * (1.65 if is_cr else 1.0)
		var pfx_m: String = "counter" if is_cnt_pa else ("คอมโบ3!" if (step == 3 and is_player_owner) else "")
		_apply_damage(best_tgt, raw, owner_ref, is_cr, pfx_m)


func trigger_hero_skill(slot_idx: int, aim_pos: Vector2, charge_ratio: float = 0.0) -> bool:
	return execute_fighter_skill(get_player_unit(), slot_idx, aim_pos, charge_ratio)


func trigger_dash_cast_skill(u: Dictionary, skill_slot: int, dash_aim: Vector2, skill_aim_dir: Vector2, skill_aim_dist: float, charge_ratio: float = 0.0) -> bool:
	## Zero-Cancel Flash-Combo ("พุ่งแล้วปล่อยสกิล"):
	## - Only triggers when Boots (slot 5) is genuinely ready & fires! (Never cancels charge when Boots is on CD!)
	## - For Dash Boots: dashes immediately with full i-frames, then auto-fires the charged Q/E right on landing!
	## - For Non-Dash Boots (Anchor / Medic Stride): activates Boots buff AND fires the charged Q/E immediately!
	if u.is_empty() or not bool(u.get("alive", false)) or skill_slot < 0 or skill_slot > 1:
		return false
	if float(u.get("stun_t", 0.0)) > 0.0:
		return false
	var cds: Array = u.get("skill_cds", [])
	var is_player_u: bool = is_unit_player_controlled(u)
	var free_now: bool = (free_cast_mode and is_player_u)
	if not free_now and (cds.size() <= 5 or float(cds[5]) > 0.0):
		return false
	if not free_now and (cds.size() <= skill_slot or float(cds[skill_slot]) > 0.22):
		return false
	if not execute_fighter_skill(u, 5, dash_aim, 0.0):
		return false
	var s_dir: Vector2 = skill_aim_dir.normalized() if skill_aim_dir.length_squared() > 0.001 else Vector2.RIGHT.rotated(float(u.get("facing", 0.0)))
	var s_dist: float = maxf(0.5, skill_aim_dist)
	if float(u.get("slide_t", 0.0)) > 0.01:
		u["pending_dash_cast"] = {
			"slot": skill_slot, "dir": s_dir, "dist": s_dist, "charge_ratio": clampf(charge_ratio, 0.0, 1.0)
		}
	else:
		var upos_now: Vector2 = u["pos"] as Vector2
		execute_fighter_skill(u, skill_slot, upos_now + s_dir * s_dist, clampf(charge_ratio, 0.0, 1.0))
	return true


func execute_fighter_skill(u: Dictionary, slot_idx: int, aim_pos: Vector2, charge_ratio: float = 0.0) -> bool:
	## Unified Real-Player Skill Executor (used identically by Hero, Blue Teammates, Red Enemies, Party AI & 1v1 Duel Bot!)
	## slot_idx: 0=WeaponQ, 1=WeaponE, 3=Head(compat), 4=Chest, 5=BootsDash, 6=HealPotion
	if u.is_empty() or not bool(u.get("alive", false)):
		return false
	var ch_r: float = clampf(charge_ratio, 0.0, 1.0)
	var cds: Array = u.get("skill_cds", [])
	if slot_idx < 0 or slot_idx >= cds.size():
		return false
	var is_orig_hero: bool = (int(u.get("uid", -1)) == 0)
	var is_player_u: bool = is_unit_player_controlled(u)
	var free_now: bool = (free_cast_mode and is_player_u)

	var on_cd: bool = (not free_now and float(cds[slot_idx]) > 0.0)
	if on_cd:
		if is_player_u and float(cds[slot_idx]) <= 0.22:
			u["buffered_skill"] = slot_idx
			u["buffered_aim"] = aim_pos
			u["buffered_charge_ratio"] = ch_r
			u["buffered_t"] = 0.24
		return false
	if float(u.get("stun_t", 0.0)) > 0.0 and slot_idx != 3:
		return false

	var st: Dictionary = get_unit_gear_defs(u)
	var hpos: Vector2 = u["pos"]
	var aim_dir: Vector2 = aim_pos - hpos
	if aim_dir.length_squared() < 0.001:
		aim_dir = Vector2.RIGHT.rotated(float(u["facing"]))
	else:
		aim_dir = aim_dir.normalized()
		u["facing"] = aim_dir.angle()
		if is_player_u:
			u["visual_facing"] = u["facing"]
	if is_player_u:
		u["move_target"] = Vector2(-1.0, -1.0)
		if slot_idx == 5:
			auto_attack_uid = -1
	u["on_bicycle"] = false
	u["last_combat_t"] = sim_time
	combat_started = true

	var u_team: String = str(u["team"])
	var u_uid: int = int(u["uid"])
	var is_enemy_to_player: bool = are_enemies(u, get_player_unit())

	# 2 Focused Skills ([0]=Q, [1]=E — Automatically swaps to 3D Mech Skills while `mech_active_t > 0.0`!)
	if slot_idx <= 1:
		u["stand_left"] = 0.0
		u["swing_lock_t"] = 0.0
		if road_sim.active and _is_in_road_safe_campfire(hpos):
			if is_player_u:
				_spawn_dmg_num(hpos, "⛺ ออกนอกจุดเกิดก่อนใช้สกิล!", Color(1.0, 0.84, 0.34), false)
			return false
		var in_mech_sk: bool = float(u.get("mech_active_t", 0.0)) > 0.0
		var w_skills: Array = get_active_skills_for_unit(u)
		if slot_idx >= w_skills.size():
			return false
		var sk: Dictionary = w_skills[slot_idx]
		var sid: String = str(sk["id"])
		var delivery: String = str(sk.get("delivery", "ground_zone"))
		var head_id_u: String = str(craft_sim.equipped["head"].get("item_id", "")) if is_orig_hero else str(u.get("head_id", ""))
		var pet_id_u: String = str(craft_sim.equipped["pet"].get("item_id", "")) if is_orig_hero else str(u.get("pet_id", ""))
		var hat_cdr: float = 0.14 if head_id_u == "steam_goggles" else 0.0
		var pet_cdr: float = 0.05 if pet_id_u == "clockwork_parrot" else 0.0
		var roul_cdr: float = roulette.get_cdr_bonus(gvg_sim.active) if is_orig_hero else 0.0
		var ro_int_cdr: float = float(get_hero_ro_bonuses()["skill_cdr_add"]) if is_orig_hero else 0.0
		var cdr_mult: float = maxf(0.60, 1.0 - hat_cdr - pet_cdr - roul_cdr - ro_int_cdr)
		var pvp_cd_m: float = (1.05 if in_mech_sk else 1.45) if _has_pvp_context() else 1.0
		var eff_cd_v: float = 0.0 if free_now else float(sk["cd"]) * cdr_mult * pvp_cd_m
		cds[slot_idx] = eff_cd_v
		var mcds: Array = u.get("skill_max_cds", [4.4, 10.4, 1.0, 1.0, 18.5, 6.5, 14.0])
		if slot_idx < mcds.size():
			mcds[slot_idx] = maxf(0.1, eff_cd_v)
			u["skill_max_cds"] = mcds
		var shout_c_w: Color = Color(0.54, 0.96, 1.00) if in_mech_sk else Color(1.00, 0.96, 0.82)
		_set_skill_shout(u, "%s!" % str(sk.get("name_th", "")), shout_c_w, 1.35)
		u["skill_anim_dur"] = maxf(0.32, float(sk["windup"]) + 0.18)
		u["skill_anim_t"] = float(u["skill_anim_dur"])
		u["last_skill_slot"] = slot_idx
		u["last_skill_id"] = sid
		if is_player_u and sid in ["staff_e", "orb_emp_e"]:
			# Subtle arcane lightning windup cast ONLY for delayed sky-strike (other skills play their distinct sound right on launch/impact!)
			_push_sfx("staff_e_cast")

		# 10/10 2-Stage Charge Scaling + Perfect Dodge Instant Max-Charge Counter!
		var is_counter_sk: bool = is_player_u and float(u.get("perfect_counter_t", 0.0)) > 0.0
		if is_counter_sk:
			u["perfect_counter_t"] = 0.0
			ch_r = 1.0
		var ch_stage: int = 2 if ch_r >= 0.96 else (1 if ch_r >= 0.48 else 0)
		if is_player_u and ch_stage >= 2:
			_push_sfx("finisher_hit")
		var range_scale: float = 1.20 if ch_stage == 2 else (1.10 if ch_stage == 1 else 1.00)
		var charge_dmg_add: float = (0.25 if gvg_sim.active else 0.35) if ch_stage == 2 else (0.15 if ch_stage == 1 else 0.0)
		var rad_scale: float = (1.10 if ch_stage == 2 else (1.05 if ch_stage == 1 else 1.00)) if str(sk["shape"]) in ["cone", "circle", "ring", "vortex"] else 1.0
		var rng_s: float = float(sk["range"]) * range_scale
		var rad_s: float = float(sk["radius"]) * rad_scale
		var arc_deg_eff: float = float(sk.get("arc_deg", 95.0))
		var rifle_hit_rad: float = 0.72
		var rifle_spd_mult: float = 1.0 + 0.12 * ch_r
		var rf_focus: Dictionary = compute_rifle_charge_focus(sid, float(sk["range"]), float(sk["radius"]), arc_deg_eff, ch_r)
		if bool(rf_focus.get("active", false)):
			rng_s = float(rf_focus["range_eff"])
			rad_s = float(rf_focus["rad_eff"])
			arc_deg_eff = float(rf_focus["arc_deg"])
			rifle_hit_rad = float(rf_focus["hit_rad"])
			rifle_spd_mult = float(rf_focus["proj_speed_mult"])
		var cc_add: float = 0.30 if ch_stage == 2 else (0.12 if ch_stage == 1 else 0.0)
		var cc_sec_eff: float = float(sk.get("cc_sec", 0.0)) + (cc_add if float(sk.get("cc_sec", 0.0)) > 0.0 else 0.0)
		var eff_wu: float = float(sk["windup"]) * (0.76 if ch_stage == 2 else (0.88 if ch_stage == 1 else 1.00))
		if gvg_sim.active and slot_idx == 1 and str(sk.get("cc", "")) == "stun":
			eff_wu = maxf(0.45, eff_wu)

		var cast_target: Vector2 = hpos + aim_dir * minf(rng_s, hpos.distance_to(aim_pos))
		if str(sk["shape"]) in ["cone", "line", "pull_line", "dash_line", "ring"]:
			cast_target = hpos + aim_dir * rng_s

		var burst_txt: String = "counter" if is_counter_sk else ""
		if is_player_u:
			if telemetry != null:
				telemetry.record_skill(sid, ch_stage >= 2)
		if not in_mech_sk:
			var staff_bonus: float = 1.24 if str(u.get("weapon_id", "")) == "tide_staff" else 1.0
			add_mech_gauge(u, (9.0 if slot_idx == 0 else 13.5) * staff_bonus)

		var roul_d: float = roulette.get_dmg_bonus(gvg_sim.active) if is_orig_hero else 0.0
		var mech_sk_m: float = float(MechReg.get_mech(str(u.get("mech_id", "blade_bot"))).get("dmg_mult", 1.15)) if in_mech_sk else 1.0
		var dmg_bonus: float = (1.0 + roul_d + (0.18 if float(u.get("buff_frenzy_t", 0.0)) > 0.0 else 0.0)) * mech_sk_m
		var combo_mult: float = 1.0 + charge_dmg_add
		var w_raw: float = float(u["dmg"]) * float(sk["dmg_mult"]) * dmg_bonus * combo_mult
		if in_mech_sk and _has_pvp_context():
			w_raw *= 0.96
		var do_interrupt: bool = bool(sk.get("interrupts", false)) or is_counter_sk
		var tg_col: Color = Color(1.0, 0.24, 0.20, 0.86) if is_enemy_to_player else (
			Color(1.0, 0.58, 0.18, 0.92) if ch_stage == 2 else (Color(1.0, 0.84, 0.28, 0.88) if ch_stage == 1 else Color(0.26, 0.88, 1.0, 0.85))
		)
		var crit_u: float = 1.0 if is_counter_sk else get_unit_crit_chance(u)

		# === DELIVERY 1: ATTACHED MOBILE CHANNEL (cutlass_e / clanker_storm_e single continuous whirlwind, hammer_e / mech_quake_e single grand quake!) ===
		if delivery == "attached_channel":
			var is_ww_sk: bool = (sid in ["cutlass_e", "clanker_storm_e"])
			var n_ticks: int = maxi(1, int(sk.get("ticks", 3))) if (is_ww_sk or sid == "mech_quake_e") else 1
			var ch_dur: float = float(sk.get("channel_dur", 0.72))
			var first_d: float = maxf(0.14, eff_wu)
			if is_ww_sk:
				if bool(sk.get("anti_slow", false)):
					u["slow_t"] = 0.0; u["heavy_slow_t"] = 0.0
				u["whirlwind_t"] = ch_dur
				u["whirlwind_dur"] = ch_dur
				u["skill_anim_dur"] = ch_dur
				u["skill_anim_t"] = ch_dur
			else:
				u["stand_left"] = minf(0.20, first_d)
				u["swing_lock_t"] = first_d + 0.06
				u["skill_anim_dur"] = maxf(0.48, first_d + 0.26)
				u["skill_anim_t"] = float(u["skill_anim_dur"])
			active_channels.append({
				"owner_team": u_team, "owner_ref": u, "skill_id": sid,
				"burst_prefix": burst_txt, "radius": rad_s, "dmg_total": w_raw,
				"ticks_total": n_ticks, "ticks_done": 0, "channel_dur": ch_dur,
				"next_t": first_d, "interval": (ch_dur - first_d) / float(maxi(1, n_ticks - 1)) if n_ticks > 1 else 0.25,
				"cc": str(sk.get("cc", "none")), "cc_sec": cc_sec_eff,
				"interrupts": do_interrupt, "charge_ratio": ch_r, "charge_stage": ch_stage, "col": tg_col,
			})
			_set_skill_cd_hold(u, slot_idx, 0.0 if free_now else float(u["skill_anim_dur"]))
			return true

		# === DELIVERY 2: REAL SKILLSHOT PROJECTILE (harpoon_w / ranger_pull_q Hook, rifle_e / plasma_cannon_e Rocket!) ===
		if delivery == "skillshot" and sid in ["harpoon_w", "ranger_pull_q"]:
			u["stand_left"] = 0.14
			u["swing_lock_t"] = 0.20
			var hk_is_m: bool = (sid == "ranger_pull_q") or in_mech_sk
			if is_player_u: _push_sfx("scythe_q_throw")
			var h_spd: float = float(sk.get("proj_speed", 17.0)) * (1.0 + 0.16 * ch_r)
			var h_col: Color = Color(1.0, 0.34, 0.28) if is_enemy_to_player else (Color(0.32, 0.96, 1.00) if hk_is_m else Color(0.68, 0.42, 1.00))
			var hk_mz: Dictionary = _get_weapon_muzzle(u, aim_dir, hk_is_m, "harpoon")
			var hk_st: Vector2 = hk_mz["pos"] as Vector2
			projectiles.append({
				"owner_team": u_team, "owner_uid": u_uid, "owner_ref": u, "kind": "hook", "skill_id": sid,
				"w_id": "harpoon", "is_mech": hk_is_m,
				"origin": hk_st, "pos": hk_st, "muzzle_y": float(hk_mz["y"]), "dir": aim_dir,
				"speed": h_spd, "max_dist": rng_s, "traveled": 0.0,
				"pierce": false, "hit_uids": {}, "dmg": w_raw,
				"crit_c": crit_u, "step": 1, "col": h_col,
				"cc": "pull", "cc_sec": cc_sec_eff, "kb": float(sk.get("kb", -3.6)),
				"interrupts": true, "charge_stage": ch_stage, "burst_prefix": burst_txt, "hit_rad": maxf(0.70, rad_s * 0.78),
			})
			_set_skill_cd_hold(u, slot_idx, 0.0 if free_now else 0.36)
			return true

		# === DELIVERY 2B: LOBBED RUNE GRENADE / PLASMA BOMB + LINGERING SLOW ZONE (rifle_e / plasma_cannon_e) ===
		if delivery == "grenade_lob":
			var gb_is_m: bool = (sid == "plasma_cannon_e") or in_mech_sk
			var f_dur: float = float(sk.get("flight_dur", 0.34))
			var z_dur: float = float(sk.get("zone_dur", 3.20)) + (0.40 if ch_stage == 2 else (0.20 if ch_stage == 1 else 0.0))
			u["stand_left"] = 0.16
			u["swing_lock_t"] = 0.24
			u["skill_anim_dur"] = 0.54
			u["skill_anim_t"] = 0.54
			var gb_col: Color = Color(1.0, 0.30, 0.22) if is_enemy_to_player else (Color(0.28, 0.96, 1.00) if gb_is_m else Color(1.00, 0.66, 0.26))
			var gb_mz: Dictionary = _get_weapon_muzzle(u, aim_dir, gb_is_m, "steam_rifle")
			var gb_st: Vector2 = gb_mz["pos"] as Vector2
			var gb_my: float = float(gb_mz["y"])
			if is_player_u:
				_push_sfx("rifle_e_throw")
			_push_skill_vfx({
				"kind": "grenade_lob", "from": gb_st, "to": cast_target, "muzzle_y": gb_my,
				"radius": rad_s, "flight_dur": f_dur, "zone_dur": z_dur,
				"col": gb_col, "is_mech": gb_is_m, "life": f_dur + z_dur, "max_life": f_dur + z_dur,
			})
			rain_zones.append({
				"mode": "grenade",
				"owner_team": u_team, "owner_uid": u_uid, "owner_ref": u, "skill_id": sid,
				"pos": cast_target, "radius": rad_s, "dmg_total": w_raw,
				"ticks_total": 1, "ticks_done": 0,
				"next_wave_t": f_dur, "wave_interval": 0.26,
				"slow_tick_t": 0.0, "life": f_dur + z_dur, "max_life": f_dur + z_dur,
				"cc": str(sk.get("cc", "stun")), "cc_sec": cc_sec_eff,
				"interrupts": do_interrupt, "charge_stage": ch_stage,
				"burst_prefix": burst_txt, "is_mech": gb_is_m, "col": gb_col,
			})
			_set_skill_cd_hold(u, slot_idx, 0.0 if free_now else maxf(0.38, f_dur + 0.08))
			return true

		if delivery == "rain_zone":
			var rn_is_m: bool = (sid == "plasma_cannon_e") or in_mech_sk
			var n_waves: int = maxi(1, int(sk.get("ticks", 3)))
			var rain_dur: float = float(sk.get("channel_dur", 0.90))
			var z_dur: float = float(sk.get("zone_dur", 3.20)) + (0.40 if ch_stage == 2 else (0.20 if ch_stage == 1 else 0.0))
			u["stand_left"] = 0.22
			u["swing_lock_t"] = 0.34
			u["skill_anim_dur"] = maxf(0.84, rain_dur + 0.04)
			u["skill_anim_t"] = float(u["skill_anim_dur"])
			var rn_col: Color = Color(1.0, 0.30, 0.22) if is_enemy_to_player else (Color(0.28, 0.96, 1.00) if rn_is_m else Color(0.56, 0.90, 1.00))
			var rn_mz: Dictionary = _get_weapon_muzzle(u, aim_dir, rn_is_m, "steam_rifle")
			var rn_st: Vector2 = rn_mz["pos"] as Vector2
			var rn_my: float = float(rn_mz["y"])
			if is_player_u:
				_push_sfx("mech_laser_heavy" if rn_is_m else "gunshot")
			_push_skill_vfx({
				"kind": "muzzle_flash", "from": rn_st, "to": rn_st + aim_dir * 0.55,
				"muzzle_y": rn_my + 0.38, "col": rn_col, "is_crit": true, "step": 3, "is_mech": rn_is_m, "w_id": "steam_rifle",
				"life": 0.22, "max_life": 0.22,
			})
			_push_skill_vfx({
				"kind": "bullet_rain", "from": cast_target, "to": cast_target,
				"radius": rad_s, "rain_dur": rain_dur, "zone_dur": z_dur,
				"col": rn_col, "is_mech": rn_is_m, "life": z_dur, "max_life": z_dur,
			})
			rain_zones.append({
				"owner_team": u_team, "owner_uid": u_uid, "owner_ref": u, "skill_id": sid,
				"pos": cast_target, "radius": rad_s, "dmg_total": w_raw,
				"ticks_total": n_waves, "ticks_done": 0,
				"next_wave_t": 0.14, "wave_interval": (rain_dur - 0.14) / float(maxi(1, n_waves - 1)) if n_waves > 1 else 0.32,
				"slow_tick_t": 0.0, "life": z_dur, "max_life": z_dur,
				"cc": str(sk.get("cc", "heavy_slow")), "cc_sec": cc_sec_eff,
				"interrupts": do_interrupt, "charge_stage": ch_stage,
				"burst_prefix": burst_txt, "is_mech": rn_is_m, "col": rn_col,
			})
			_set_skill_cd_hold(u, slot_idx, 0.0 if free_now else rain_dur)
			return true

		if delivery == "skillshot" and sid in ["rifle_e", "plasma_cannon_e"]:
			u["stand_left"] = 0.12
			u["swing_lock_t"] = 0.18
			if is_player_u: _push_sfx("mech_laser_heavy" if sid == "plasma_cannon_e" else "gunshot")
			var cb_spd: float = float(sk.get("proj_speed", 18.0)) * rifle_spd_mult
			var cb_col: Color = Color(1.0, 0.30, 0.20) if is_enemy_to_player else (Color(0.26, 0.94, 1.0) if sid == "plasma_cannon_e" else Color(1.0, 0.58, 0.18))
			var cb_is_m: bool = (sid == "plasma_cannon_e")
			var cb_mz: Dictionary = _get_weapon_muzzle(u, aim_dir, cb_is_m, "steam_rifle")
			var cb_st: Vector2 = cb_mz["pos"] as Vector2
			var cb_my: float = float(cb_mz["y"])
			projectiles.append({
				"owner_team": u_team, "owner_ref": u, "kind": "cannonball_proj", "skill_id": sid,
				"w_id": "steam_rifle", "is_mech": cb_is_m, "pre_crit": true,
				"origin": cb_st, "target": cast_target, "pos": cb_st, "muzzle_y": cb_my, "dir": aim_dir,
				"speed": cb_spd, "max_dist": rng_s, "traveled": 0.0,
				"pierce": false, "hit_uids": {}, "dmg": w_raw,
				"crit_c": crit_u, "step": 3, "col": cb_col,
				"explode_rad": rad_s, "cc": str(sk.get("cc", "stun")), "cc_sec": cc_sec_eff,
				"interrupts": do_interrupt, "charge_stage": ch_stage,
				"burst_prefix": burst_txt, "hit_rad": rifle_hit_rad,
			})
			_push_skill_vfx({
				"kind": "muzzle_flash", "from": cb_st, "to": cb_st + aim_dir * 1.4,
				"muzzle_y": cb_my, "col": cb_col, "is_crit": true, "step": 3, "is_mech": cb_is_m, "w_id": "steam_rifle",
				"life": 0.24, "max_life": 0.24,
			})
			_set_skill_cd_hold(u, slot_idx, 0.0 if free_now else 0.34)
			return true

		# === DELIVERY 3: SNAP FRONT WAVE (cutlass_q / hammer_w / rifle_w / mech_minigun_q / clanker_slash_q / plasma_fan_q) ===
		if delivery == "instant_wave":
			u["stand_left"] = minf(0.14, eff_wu)
			u["swing_lock_t"] = eff_wu + 0.05
			if float(sk.get("q_lunge", 0.0)) > 0.0:
				# Smart Stop-Before-Target Lunge: never lunge PAST a close enemy so Cutlass Q ALWAYS lands cleanly!
				var lunge_d: float = float(sk["q_lunge"])
				var near_front: float = lunge_d + 2.0
				for en_l in get_enemy_targets_in_radius(u, hpos, lunge_d + 1.6):
					var dv_l: Vector2 = (en_l["pos"] as Vector2) - hpos
					var dl: float = dv_l.length()
					if dl > 0.05 and dl < near_front and (dv_l / dl).dot(aim_dir) >= 0.45:
						near_front = dl
				var eff_lunge: float = clampf(near_front - 1.05, 0.0, lunge_d)
				if eff_lunge > 0.05:
					_move_with_collision(u, aim_dir * eff_lunge)
				hpos = u["pos"]
				cast_target = hpos + aim_dir * rng_s
			if float(sk.get("self_backstep", 0.0)) > 0.0:
				_start_slide(u, -aim_dir, float(sk["self_backstep"]), 0.16, {}, false)
			telegraphs.append({
				"owner_team": u_team, "owner_uid": u_uid, "owner_ref": u,
				"skill_id": sid, "burst_prefix": burst_txt,
				"name_th": str(sk["name_th"]), "shape": str(sk["shape"]),
				"origin": hpos, "target": cast_target, "dir": aim_dir,
				"radius": rad_s, "range": rng_s, "arc_deg": arc_deg_eff,
				"dmg": w_raw, "cc": str(sk.get("cc", "none")), "cc_sec": cc_sec_eff,
				"kb": float(sk.get("kb", 0.0)), "interrupts": do_interrupt, "charge_stage": ch_stage,
				"shield_break": (sid in ["hammer_w", "mech_minigun_q"] and ch_stage >= 1),
				"elapsed": 0.0, "duration": maxf(0.12, eff_wu),
				"grace_left": 0.0,
				"resolved": false, "col": tg_col,
			})
			_set_skill_cd_hold(u, slot_idx, 0.0 if free_now else float(u["skill_anim_dur"]))
			return true

		# === DELIVERY 4: TACTICAL GROUND ZONE (SINGLE 3D VFX + Rapid 3-Hit Visual Numbers — ZERO double-circle lag!) ===
		u["stand_left"] = 0.12
		u["swing_lock_t"] = 0.18
		var is_big_e_zone: bool = (sid in ["staff_e", "orb_emp_e", "harpoon_e", "ranger_wing_e"])
		var s1_wu: float = (maxf(0.36, eff_wu) if gvg_sim.active else maxf(0.18, eff_wu)) if (sid in ["staff_e", "orb_emp_e"]) else maxf(0.18, eff_wu)
		if is_big_e_zone:
			u["skill_anim_dur"] = maxf(0.46, s1_wu + 0.24)
			u["skill_anim_t"] = float(u["skill_anim_dur"])
		telegraphs.append({
			"owner_team": u_team, "owner_uid": u_uid, "owner_ref": u,
			"skill_id": sid, "burst_prefix": ("visual_multi:3" if is_big_e_zone else burst_txt),
			"name_th": str(sk["name_th"]), "shape": str(sk["shape"]),
			"origin": hpos, "target": cast_target, "dir": aim_dir,
			"radius": rad_s, "range": rng_s, "arc_deg": float(sk.get("arc_deg", 90.0)),
			"dmg": w_raw,
			"cc": str(sk.get("cc", "stun" if is_big_e_zone else "none")),
			"cc_sec": cc_sec_eff,
			"kb": float(sk.get("kb", 0.0)), "interrupts": do_interrupt or is_big_e_zone, "charge_stage": ch_stage,
			"shield_break": false,
			"elapsed": 0.0, "duration": s1_wu,
			"grace_left": 0.0,
			"resolved": false, "col": tg_col,
		})
		_set_skill_cd_hold(u, slot_idx, 0.0 if free_now else float(u["skill_anim_dur"]))
		return true

	# Head Skill [3] (legacy compatibility — Hats are Automatic Passives!)
	if slot_idx == 3:
		return false

	# Chest Skill [4] (Pirate Coat Lifesteal / Brass Plate Fortress DR / Talisman Robe Frenzy)
	if slot_idx == 4:
		var csk: Dictionary = st["chest_def"]["skill"]
		var pvp_chest_m: float = 1.45 if _has_pvp_context() else 1.0
		var c_cd_v: float = 0.0 if free_now else float(csk["cd"]) * pvp_chest_m
		cds[4] = c_cd_v
		var mcds4: Array = u.get("skill_max_cds", [4.4, 10.4, 1.0, 1.0, 18.5, 6.5, 14.0])
		if mcds4.size() > 4: mcds4[4] = maxf(0.1, c_cd_v); u["skill_max_cds"] = mcds4
		u["chest_anim_t"] = 0.55
		_set_skill_cd_hold(u, 4, 0.0 if free_now else 0.55)
		u["chest_anim_id"] = str(csk["id"])
		var shout_c_ch: Color = (st["chest_def"].get("color", Color(1.0, 0.86, 0.42)) as Color).lightened(0.32)
		_set_skill_shout(u, "%s!" % str(csk.get("name_th", "")), shout_c_ch, 1.40)
		var eff: String = str(csk["effect"])
		if is_player_u:
			match eff:
				"lifesteal_push": _push_sfx("chest_blood")
				"damage_reduce":  _push_sfx("chest_paladin")
				"atk_frenzy":     _push_sfx("chest_frenzy")
				"heal_zone":      _push_sfx("chest_heal_zone")
				"bastion_taunt":  _push_sfx("chest_bastion")
				_:                _push_sfx("chest_paladin")
		if eff == "lifesteal_push":
			# Pirate Coat Counter Wheel: Lifesteal 22% + Slow + Anti-Heal (-50% for 5s, zero free tank shield)!
			u["buff_lifesteal_t"] = float(csk["dur"])
			_push_skill_vfx({"kind": "chest_pulse", "style": "blood_curse", "from": hpos, "to": hpos, "radius": 4.2, "col": Color(0.96, 0.24, 0.34), "owner_uid": u_uid, "life": 0.62, "max_life": 0.62})
			for en in get_enemy_targets_in_radius(u, hpos, 4.4):
				if (en["pos"] as Vector2).distance_to(hpos) <= 4.2:
					_apply_cc(en, "slow", 2.0)
					en["anti_heal_t"] = maxf(float(en.get("anti_heal_t", 0.0)), 5.0)
		elif eff == "damage_reduce":
			u["buff_dr_t"] = float(csk["dur"])
			_push_skill_vfx({"kind": "chest_pulse", "style": "thorns_aegis", "from": hpos, "to": hpos, "radius": 2.4, "col": Color(1.00, 0.82, 0.28), "owner_uid": u_uid, "life": 0.68, "max_life": 0.68})
		elif eff == "atk_frenzy":
			u["buff_frenzy_t"] = float(csk["dur"])
			_push_skill_vfx({"kind": "chest_pulse", "style": "frenzy_burst", "from": hpos, "to": hpos, "radius": 2.6, "col": Color(0.76, 0.42, 1.00), "owner_uid": u_uid, "life": 0.64, "max_life": 0.64})
		elif eff == "heal_zone":
			# Sea-Doctor Emerald Healing Sanctuary (4.0s, 4 ticks = 26% HP total + slow cleanse, Cap 5 in PvP/GvG!)
			u["slow_t"] = 0.0; u["heavy_slow_t"] = 0.0
			heal_zones.append({
				"owner_ref": u, "owner_side": get_unit_side(u), "pos": hpos, "radius": 3.8,
				"life": float(csk["dur"]), "max_life": float(csk["dur"]), "next_tick": 0.05,
				"heal_pct_per_tick": 0.065, "col": Color(0.28, 0.96, 0.56),
			})
		elif eff == "bastion_taunt":
			# Bastion Cuirass (Anti-Ignore-The-Tank): 18% Shield + 36% DR + 10% Ally Guard Shield + Slow/Taunt!
			u["buff_bastion_t"] = float(csk["dur"])
			_grant_shield(u, float(u["max_hp"]) * 0.18)
			_push_skill_vfx({"kind": "chest_pulse", "style": "bastion_taunt", "from": hpos, "to": hpos, "radius": 4.6, "col": Color(0.84, 0.90, 1.00), "owner_uid": u_uid, "life": 0.68, "max_life": 0.68})
			var sh_cnt: int = 0
			for al_g in get_ally_targets_in_radius(u, hpos, 4.6):
				if int(al_g["uid"]) != int(u["uid"]) and (al_g["pos"] as Vector2).distance_to(hpos) <= 4.5:
					_grant_shield(al_g, float(al_g["max_hp"]) * 0.10)
					_push_skill_vfx({"kind": "heal_pulse", "from": al_g["pos"] as Vector2, "to": al_g["pos"] as Vector2, "radius": 1.65, "col": Color(0.88, 0.92, 1.00), "owner_uid": int(al_g["uid"]), "life": 0.52, "max_life": 0.52})
					sh_cnt += 1
					if _has_pvp_context() and sh_cnt >= 5:
						break
			for en in get_enemy_targets_in_radius(u, hpos, 4.8):
				if (en["pos"] as Vector2).distance_to(hpos) <= 4.6:
					if get_unit_side(en) == "pve_mob":
						en["taunt_target_uid"] = int(u["uid"])
						en["taunt_t"] = 4.0
						en["provoked_t"] = 9.0
					else:
						en["taunted_by_uid"] = int(u["uid"])
						en["taunted_t"] = 4.0
						_apply_cc(en, "slow", 2.0)
		_spawn_hit_sparks(hpos, Vector2.UP, Color(1.0, 0.78, 0.32), 8 if is_player_u else 4, is_player_u)
		return true

	# Boots Skill [5] (Space — Supports BOTH Dash Boots AND Non-Dash Boots! RO AGI trims Dash CD up to -16%!)
	if slot_idx == 5:
		var bdef: Dictionary = st["boots_def"]
		var bsk: Dictionary = bdef["skill"]
		var dash_cdr_m: float = (1.0 - float(get_hero_ro_bonuses()["dash_cdr_add"])) if is_orig_hero else 1.0
		var pvp_boot_m: float = 1.55 if _has_pvp_context() else 1.0
		var b_cd_v: float = 0.0 if free_now else float(bsk["cd"]) * dash_cdr_m * pvp_boot_m
		cds[5] = b_cd_v
		var mcds5: Array = u.get("skill_max_cds", [4.4, 10.4, 1.0, 1.0, 18.5, 6.5, 14.0])
		if mcds5.size() > 5: mcds5[5] = maxf(0.1, b_cd_v); u["skill_max_cds"] = mcds5
		u["stand_left"] = 0.0
		u["swing_lock_t"] = 0.0
		var eff: String = str(bsk["effect"])
		var b_nm_clean: String = str(bsk.get("name_th", "")).replace(" (ไม่พุ่ง)", "")
		var shout_c_bt: Color = (bdef.get("color", Color(0.46, 0.94, 1.0)) as Color).lightened(0.34)
		_set_skill_shout(u, "%s!" % b_nm_clean, shout_c_bt, 1.25)
		var boost_ch: float = lerpf(1.00, 1.20, ch_r)
		if eff == "medic_stride":
			# NON-DASH HEALER BOOTS: +45% Sprint (3.2s) + AoE 11% Heal to self & nearby allies! (NO roll pose!)
			u["boot_anim_t"] = 0.34
			u["boot_anim_kind"] = "medic_stride"
			_set_skill_cd_hold(u, 5, 0.0 if free_now else 0.34)
			u["buff_medic_sprint_t"] = 3.2 * boost_ch
			u["slow_t"] = 0.0; u["heavy_slow_t"] = 0.0
			if is_player_u:
				_push_sfx("boot_medic")
			var ms_cnt: int = 0
			for al_h in get_ally_targets_in_radius(u, hpos, 4.4):
				if (al_h["pos"] as Vector2).distance_to(hpos) <= 4.2:
					_apply_heal(u, al_h, float(al_h["max_hp"]) * 0.11 * boost_ch, true, "")
					ms_cnt += 1
					if _has_pvp_context() and ms_cnt >= 5:
						break
			_spawn_hit_sparks(hpos, Vector2.UP, Color(0.32, 0.98, 0.60), 10 if is_player_u else 5, is_player_u)
			_push_skill_vfx({"kind": "heal_pulse", "from": hpos, "to": hpos, "radius": 4.2, "col": Color(0.28, 0.98, 0.58), "owner_uid": u_uid, "life": 0.66, "max_life": 0.66})
			return true
		elif eff == "iron_anchor":
			# NON-DASH IRONCLAD BOOTS: Plant Anchor -> 11% HP Shield + 20% DR (50% Cap) + 3.0s CC & Slow Immunity! (NO roll pose!)
			u["boot_anim_t"] = 0.36
			u["boot_anim_kind"] = "iron_anchor"
			_set_skill_cd_hold(u, 5, 0.0 if free_now else 0.36)
			_grant_shield(u, float(u["max_hp"]) * 0.11 * boost_ch)
			u["buff_anchor_t"] = 2.5 * boost_ch
			u["cc_immune_t"] = maxf(float(u.get("cc_immune_t", 0.0)), 3.0 * boost_ch)
			u["stun_t"] = 0.0; u["slow_t"] = 0.0; u["heavy_slow_t"] = 0.0
			if is_player_u:
				_push_sfx("boot_anchor")
			_spawn_hit_sparks(hpos, Vector2.UP, Color(0.86, 0.90, 0.98), 10 if is_player_u else 5, is_player_u)
			_push_skill_vfx({"kind": "anchor_seal", "from": hpos, "to": hpos, "radius": 2.35, "col": Color(0.86, 0.92, 1.00), "owner_uid": u_uid, "life": 0.74, "max_life": 0.74})
			return true

		# Standard Dash Boots
		if is_player_u: _push_sfx("dash")
		var dash_scale: float = boost_ch
		var dist: float = float(bsk["dist"]) * dash_scale
		var p_start: Vector2 = hpos
		if not u.has("afterimages"): u["afterimages"] = []
		var imgs: Array = u["afterimages"]
		for ai in range(3):
			imgs.append({"pos": p_start + aim_dir * (dist * float(ai) / 3.0), "alpha": 0.68 - float(ai) * 0.16})
		var dash_slide_dur: float = 0.30 + ch_r * 0.08
		_start_slide(u, aim_dir, dist, dash_slide_dur, {}, false)
		_set_skill_cd_hold(u, 5, 0.0 if free_now else dash_slide_dur)
		# +80ms Favor-the-Dodger PvP Grace on Dash (absorbs mobile 4G/Wi-Fi jitter edge-hits into clean Perfect Dodges!)
		var dodger_grace: float = 0.08 if _has_pvp_context() else 0.0
		u["iframe_t"] = float(bsk["iframe"]) + 0.08 + ch_r * 0.08 + dodger_grace
		if is_player_u:
			u["just_dashed_net"] = true
		u["move_target"] = Vector2(-1.0, -1.0)
		if is_player_u:
			auto_attack_uid = -1
		if eff == "dash_sprint":
			u["buff_dash_sprint_t"] = 2.0
			u["buff_next_hit_t"] = 3.0
		elif eff == "dash_smoke":
			u["buff_next_hit_t"] = 3.0
			_push_skill_vfx({"kind": "smoke_zone", "from": p_start, "to": p_start, "radius": 3.2, "col": Color(0.56, 0.42, 0.82), "life": 2.20, "max_life": 2.20})
			for en in get_enemy_targets_in_radius(u, p_start, 3.5):
				if (en["pos"] as Vector2).distance_to(p_start) <= 3.2:
					_apply_cc(en, "slow", 2.2)
		elif eff == "dash_heal":
			_apply_heal(u, u, float(u["max_hp"]) * 0.07, false, "")
			if is_player_u:
				_push_sfx("heal")
			_push_skill_vfx({"kind": "heal_pulse", "from": hpos, "to": hpos, "radius": 2.1, "col": Color(0.32, 0.96, 0.72), "owner_uid": u_uid, "life": 0.56, "max_life": 0.56})
		return true

	# Potion Slot [6] — Emergency Heal (+35% HP * VIT bonus + 14% Shield; 20s CD in PvP / 14s in PvE!)
	if slot_idx == 6:
		var base_pot_cd: float = 20.0 if _has_pvp_context() else 14.0
		var p_cd_v: float = 0.0 if free_now else base_pot_cd
		cds[6] = p_cd_v
		var mcds6: Array = u.get("skill_max_cds", [4.4, 10.4, 1.0, 1.0, 18.5, 6.5, 14.0])
		if mcds6.size() > 6: mcds6[6] = maxf(0.1, p_cd_v); u["skill_max_cds"] = mcds6
		u["heal_anim_t"] = 0.42
		_set_skill_cd_hold(u, 6, 0.0 if free_now else 0.42)
		var vit_pot_m: float = float(get_hero_ro_bonuses()["potion_heal_mult"]) if is_orig_hero else 1.0
		var pot_mult: float = (0.60 if float(u.get("anti_heal_t", 0.0)) > 0.0 else 1.0) * _get_small_pvp_dampening_mult() * vit_pot_m
		var heal_amt: int = int(round(float(u["max_hp"]) * 0.35 * pot_mult))
		u["hp"] = mini(int(u["max_hp"]), int(u["hp"]) + heal_amt)
		_grant_shield(u, float(u["max_hp"]) * 0.14)
		if is_player_u:
			_push_sfx("potion_heal")
			_spawn_dmg_num(hpos, "+%d" % heal_amt, Color(0.30, 0.98, 0.48), false, false, "heal")
		_push_skill_vfx({"kind": "heal_pulse", "from": hpos, "to": hpos, "radius": 1.85, "col": Color(0.30, 0.98, 0.52), "owner_uid": u_uid, "life": 0.62, "max_life": 0.62})
		_spawn_hit_sparks(hpos, Vector2.UP, Color(0.32, 1.0, 0.56), 10 if is_player_u else 5, is_player_u)
		return true
	return false


func get_hero_charge_speed_mult() -> float:
	return get_unit_charge_speed_mult(get_player_unit())


func trigger_hero_level_up() -> void:
	## Classic Ragnarok Level-Up Glory: Grand Heavenly Sky Light Pillar + Full HP + 15s ALL-BUFF Blessing (ZERO "LEVEL UP" text!)
	hero["hp"] = int(hero["max_hp"])
	if not _has_pvp_context():
		roulette.trigger_levelup_full_blessing(RouletteScript.LEVELUP_BLESSING_SEC)
		loot_notifications.append({
			"kind": "buff", "icon_id": "buff_overdrive",
			"name_th": "พรเลเวลอัพ! ได้รับบัพต่อสู้ครบ 7 ชนิด (+1 ขั้น · 15 วิ)",
			"qty": 7, "col": Color(1.0, 0.90, 0.34),
		})
	_push_sfx("level_up")
	var hpos: Vector2 = hero["pos"] as Vector2
	_spawn_hit_sparks(hpos, Vector2.UP, Color(1.0, 0.92, 0.36), 22, true)
	skill_vfx.append({"kind": "mech_burst", "pos": hpos, "radius": 4.2, "col": Color(1.0, 0.92, 0.40), "life": 0.85, "max_life": 0.85})


func trigger_roulette_spin(pickup_pos: Vector2 = Vector2(-999.0, -999.0), forced_buff_id: String = "") -> Dictionary:
	## Buff Orb Pickup matching the exact dropped buff color (launches 1 soft orb or 2 on Lv.2 arcing straight into Hero!)
	var luk_lv2: float = float(get_hero_ro_bonuses().get("buff_lv2_chance", 0.0))
	var res: Dictionary = roulette.pickup_random_buff_chest(road_sim.get_costume_bonus_sec(), luk_lv2, _has_pvp_context(), forced_buff_id)
	if bool(res.get("ok", false)):
		var sh_p: float = float(res.get("shield_pct", 0.0))
		if sh_p > 0.0:
			hero["shield"] = maxf(float(hero["shield"]), float(hero["max_hp"]) * sh_p)
		add_mech_gauge(hero, 18.0)
		_push_sfx("dodge")
		var orb_col: Color = res.get("col", roulette.get_aura_color()) as Color
		var is_lv2: bool = int(res.get("stack", 1)) >= 2
		var start_p: Vector2 = pickup_pos if pickup_pos.x > -900.0 else ((hero["pos"] as Vector2) + Vector2(1.2, -0.6))
		buff_orbs.append({
			"start": start_p, "col": orb_col, "t": 0.0, "dur": 0.34,
			"arc_side": 1.0, "is_lv2": is_lv2,
		})
		if is_lv2:
			buff_orbs.append({
				"start": start_p + Vector2(0.18, -0.14), "col": orb_col.lightened(0.22), "t": -0.07, "dur": 0.36,
				"arc_side": -1.0, "is_lv2": true,
			})
		pending_slot_spin = res
		var b_lv: int = int(res.get("stack", 1))
		var b_tag: String = "อัพขั้น" if b_lv >= 2 else "บัพ"
		var b_title: String = str(res.get("title_th", "บัพ"))
		var b_eff: String = str(res.get("effect_th", ""))
		var b_dur_i: int = int(round(float(res.get("dur", 25.0))))
		loot_notifications.append({
			"kind": "buff", "icon_id": "",
			"name_th": "%s [%s Lv.%d] %s (%d วิ)" % [b_tag, b_title, b_lv, b_eff, b_dur_i],
			"qty": b_lv, "col": orb_col,
		})
	return res


func trigger_jackpot_all_buff(pickup_pos: Vector2 = Vector2(-999.0, -999.0)) -> Dictionary:
	## Ultra-Rare ALL-BUFF JACKPOT Orb Pickup: launches 3 golden-prismatic homing orbs into Hero -> 25s ALL 8 BUFFS (PvE only!)
	var res: Dictionary = roulette.pickup_jackpot_all_buff(road_sim.get_costume_bonus_sec(), _has_pvp_context())
	if bool(res.get("ok", false)):
		var sh_p: float = float(res.get("shield_pct", 0.16))
		if sh_p > 0.0:
			hero["shield"] = maxf(float(hero["shield"]), float(hero["max_hp"]) * sh_p)
		add_mech_gauge(hero, 35.0)
		_push_sfx("level_up")
		var start_p: Vector2 = pickup_pos if pickup_pos.x > -900.0 else ((hero["pos"] as Vector2) + Vector2(1.2, -0.6))
		var jp_cols: Array[Color] = [Color(1.0, 0.88, 0.24), Color(0.32, 0.96, 1.0), Color(1.0, 0.46, 0.82)]
		for ji in range(3):
			var off_a: float = float(ji) * (TAU / 3.0)
			buff_orbs.append({
				"start": start_p + Vector2(cos(off_a), sin(off_a)) * 0.24,
				"col": jp_cols[ji], "t": -float(ji) * 0.06, "dur": 0.38,
				"arc_side": 1.0 if (ji % 2 == 0) else -1.0, "is_lv2": true,
			})
		pending_slot_spin = res
		loot_notifications.append({
			"kind": "buff", "icon_id": "",
			"name_th": "แจ็คพอต! บัพต่อสู้ครบ 7 ชนิด (+1 ขั้น · 25 วิ)",
			"qty": 7, "col": Color(1.0, 0.90, 0.34),
		})
	return res


func drain_pending_slot_spin() -> Dictionary:
	if pending_slot_spin.is_empty():
		return {}
	var out: Dictionary = pending_slot_spin
	pending_slot_spin = {}
	return out


func get_active_buff_chips() -> Array[Dictionary]:
	## Returns active Buff/Debuff icons (ZERO Drop-Rate Buff, ZERO Held Slot Box!)
	var out: Array[Dictionary] = []
	var paused: bool = road_sim.is_buff_paused(self)
	if road_sim.buff_exp_t > 0.0:
		out.append({"icon_id": "buff_exp", "badge": "EXP" if not paused else "พัก", "label": "EXP +35%" + (" (พักใน GvG)" if paused else ""), "sec": road_sim.buff_exp_t, "col": Color(0.32, 0.98, 0.48), "debuff": false})
	if road_sim.buff_haste_t > 0.0:
		out.append({"icon_id": "buff_haste", "badge": "ไว" if not paused else "พัก", "label": "วิ่งไว +20%" + (" (พักใน GvG)" if paused else ""), "sec": road_sim.buff_haste_t, "col": Color(0.30, 0.92, 1.0), "debuff": false})
	if roulette.time_left > 0.0 and not roulette.active_buff.is_empty():
		var pvp_tag: String = " (แคป GvG)" if gvg_sim.active else ""
		var r_ic: String = str(roulette.active_buff.get("icon", "roulette_slot"))
		out.append({"icon_id": r_ic, "badge": "Lv.%d" % roulette.stack_level, "label": "บัพสุ่ม Lv.%d%s\n%s" % [roulette.stack_level, pvp_tag, str(roulette.active_buff.get("name_th", "บัฟ"))], "sec": roulette.time_left, "col": roulette.get_aura_color(), "debuff": false})
	if float(hero.get("mech_active_t", 0.0)) > 0.0:
		var md_c: Dictionary = MechReg.get_mech(str(hero.get("mech_id", "blade_bot")))
		out.append({"icon_id": "buff_overdrive", "badge": "🤖", "label": "ร่างหุ่นรูน: %s" % str(md_c["name_th"]), "sec": float(hero["mech_active_t"]), "col": md_c.get("aura_col", Color(1.0, 0.72, 0.20)) as Color, "debuff": false})
	if float(hero["shield"]) > 1.0:
		out.append({"icon_id": "head_shield", "badge": "%d" % int(round(float(hero["shield"]))), "label": "โล่ป้องกัน %d" % int(round(float(hero["shield"]))), "sec": 0.0, "col": Color(0.38, 0.92, 1.0), "debuff": false})
	if float(hero["buff_crit_t"]) > 0.0:
		out.append({"icon_id": "head_focus", "badge": "คริ", "label": "คริ +35%", "sec": float(hero["buff_crit_t"]), "col": Color(1.0, 0.88, 0.28), "debuff": false})
	if float(hero["buff_vanish_t"]) > 0.0:
		out.append({"icon_id": "head_vanish", "badge": "พราง", "label": "พรางตัว วิ่งไว +40%", "sec": float(hero["buff_vanish_t"]), "col": Color(0.80, 0.52, 1.0), "debuff": false})
	if float(hero["buff_lifesteal_t"]) > 0.0:
		out.append({"icon_id": "chest_lifesteal", "badge": "ดูด", "label": "ตีดูดเลือด 25%", "sec": float(hero["buff_lifesteal_t"]), "col": Color(1.0, 0.34, 0.34), "debuff": false})
	if float(hero["buff_dr_t"]) > 0.0:
		out.append({"icon_id": "chest_fortress", "badge": "เกราะ", "label": "ลดดาเมจ 45% + สะท้อน", "sec": float(hero["buff_dr_t"]), "col": Color(0.96, 0.80, 0.30), "debuff": false})
	if float(hero["buff_frenzy_t"]) > 0.0:
		out.append({"icon_id": "chest_frenzy", "badge": "คลั่ง", "label": "ตีไว +35% แรง +18% เจาะเกราะ 28%", "sec": float(hero["buff_frenzy_t"]), "col": Color(0.76, 0.44, 1.0), "debuff": false})
	if float(hero["overdrive_active_t"]) > 0.0:
		out.append({"icon_id": "buff_overdrive", "badge": "OD", "label": "ออร่าชั้น 3 แรง +28%", "sec": float(hero["overdrive_active_t"]), "col": Color(1.0, 0.50, 0.16), "debuff": false})
	if gvg_sim.active and gvg_sim.clarity_mode:
		out.append({"icon_id": "buff_gvg_flag", "badge": "GvG", "label": "โหมดชัด GvG เปิดอยู่", "sec": 0.0, "col": Color(0.28, 0.72, 1.0), "debuff": false})
	var pu_ch: Dictionary = get_player_unit()
	if bool(pu_ch.get("on_bastion_buff", false)):
		out.append({"icon_id": "buff_bastion", "badge": "ป้อม", "label": "🏰 บนป้อมสูง PvP (+12% ตี / -15% รับดาเมจ)", "sec": 0.0, "col": Color(1.0, 0.84, 0.30), "debuff": false})
	if float(hero.get("anti_heal_t", 0.0)) > 0.0:
		out.append({"icon_id": "buff_armor_break", "badge": "-ฮีล", "label": "ติดตัดฮีล -40%", "sec": float(hero["anti_heal_t"]), "col": Color(0.96, 0.30, 0.62), "debuff": true})
	if float(hero.get("armor_break_t", 0.0)) > 0.0:
		out.append({"icon_id": "buff_armor_break", "badge": "-เกราะ", "label": "เกราะแตก -20%", "sec": float(hero["armor_break_t"]), "col": Color(1.0, 0.48, 0.22), "debuff": true})
	if float(hero["stun_t"]) > 0.0:
		out.append({"icon_id": "buff_stun", "badge": "มึน", "label": "ติดสตั๊น!", "sec": float(hero["stun_t"]), "col": Color(1.0, 0.28, 0.24), "debuff": true})
	if float(hero["slow_t"]) > 0.0 or float(hero.get("heavy_slow_t", 0.0)) > 0.0:
		var sl_t: float = maxf(float(hero["slow_t"]), float(hero.get("heavy_slow_t", 0.0)))
		out.append({"icon_id": "buff_slow", "badge": "ช้า", "label": "ติดสโลว์ เดินช้าลง", "sec": sl_t, "col": Color(0.46, 0.78, 1.0), "debuff": true})
	return out


func get_all_hero_right_strip_effects() -> Array[Dictionary]:
	## Unified Right-Edge Vertical Strip: ALL Roulette Buffs + ALL Combat/Gear/Skill Buffs + ALL Debuffs!
	var out: Array[Dictionary] = []
	var u: Dictionary = get_player_unit()
	if u.is_empty():
		u = hero
	# 1. Roulette Buffs (from buff chests / level-up blessing)
	for rb in roulette.get_display_buffs(gvg_sim.active):
		var d: Dictionary = rb.duplicate()
		d["debuff"] = false
		out.append(d)
	# 2. Road / World Buffs
	var paused: bool = road_sim.is_buff_paused(self)
	if road_sim.buff_exp_t > 0.0:
		out.append({"id": "road_exp", "title_th": "พรเร่ง EXP", "effect_th": "EXP +35%" + (" (พักใน GvG)" if paused else ""), "icon": "buff_exp", "col": Color(0.32, 0.98, 0.48), "sec": road_sim.buff_exp_t, "lv": 0, "debuff": false})
	if road_sim.buff_haste_t > 0.0:
		out.append({"id": "road_haste", "title_th": "สายลมโจรสลัด", "effect_th": "วิ่งไว +20%" + (" (พักใน GvG)" if paused else ""), "icon": "buff_haste", "col": Color(0.30, 0.92, 1.0), "sec": road_sim.buff_haste_t, "lv": 0, "debuff": false})
	# 3. Active Combat / Gear / Mech / Shield / Boots / Hat Buffs
	if float(u.get("mech_active_t", 0.0)) > 0.0:
		var md_c: Dictionary = MechReg.get_mech(str(u.get("mech_id", "blade_bot")))
		out.append({"id": "mech_active", "title_th": "ร่างหุ่นรูน: %s" % str(md_c.get("name_th", "หุ่นรูน")), "effect_th": "พลังโจมตี/เกราะ/โล่เพิ่มขึ้น + สกิลหุ่นรูน!", "icon": "buff_overdrive", "col": md_c.get("aura_col", Color(0.30, 0.92, 1.0)) as Color, "sec": float(u["mech_active_t"]), "lv": 0, "debuff": false})
	if float(u.get("shield", 0.0)) > 1.0:
		var sh_v: int = int(round(float(u["shield"])))
		out.append({"id": "hero_shield", "title_th": "โล่ป้องกัน", "effect_th": "ดูดซับดาเมจ %d หน่วย (กันสตั๊นเมื่อโล่ >= 10%% HP)" % sh_v, "icon": "head_shield", "col": Color(0.38, 0.92, 1.0), "sec": 0.0, "badge_txt": "%d" % sh_v, "lv": 0, "debuff": false})
	if float(u.get("perfect_counter_t", 0.0)) > 0.0:
		out.append({"id": "perfect_counter", "title_th": "หลบพริบตา COUNTER!", "effect_th": "สกิลหรือการโจมตีถัดไป คริ 100% + ชาร์จเต็มขั้น!", "icon": "buff_overdrive", "col": Color(1.0, 0.90, 0.28), "sec": float(u["perfect_counter_t"]), "lv": 0, "debuff": false})
	if float(u.get("buff_next_hit_t", 0.0)) > 0.0:
		out.append({"id": "buff_next_hit", "title_th": "เสริมพลังฮิตถัดไป", "effect_th": "การโจมตีครั้งถัดไปแรงขึ้น +25%", "icon": "cutlass_q", "col": Color(1.0, 0.78, 0.26), "sec": float(u["buff_next_hit_t"]), "lv": 0, "debuff": false})
	if float(u.get("buff_lifesteal_t", 0.0)) > 0.0:
		out.append({"id": "chest_lifesteal", "title_th": "คำสาปโลหิตดูดชีวิต", "effect_th": "โจมตีดูดเลือด 26% (สูงสุด 6% Max HP/วิ)", "icon": "chest_lifesteal", "col": Color(1.0, 0.30, 0.36), "sec": float(u["buff_lifesteal_t"]), "lv": 0, "debuff": false})
	if float(u.get("buff_dr_t", 0.0)) > 0.0:
		out.append({"id": "chest_dr", "title_th": "เกราะแสงสะท้อนบาป", "effect_th": "ลดดาเมจที่ได้รับ 26% + สะท้อนระยะประชิด 15%", "icon": "chest_fortress", "col": Color(0.96, 0.80, 0.30), "sec": float(u["buff_dr_t"]), "lv": 0, "debuff": false})
	if float(u.get("buff_bastion_t", 0.0)) > 0.0:
		out.append({"id": "chest_bastion", "title_th": "ป้อมปราการพิทักษ์", "effect_th": "ลดดาเมจที่ได้รับ 38% + แจกโล่เพื่อนรอบตัว", "icon": "chest_bastion", "col": Color(0.76, 0.86, 1.0), "sec": float(u["buff_bastion_t"]), "lv": 0, "debuff": false})
	if float(u.get("buff_frenzy_t", 0.0)) > 0.0:
		out.append({"id": "chest_frenzy", "title_th": "เร่งรูนคลั่งสังหาร", "effect_th": "ตีไว +35% + ดาเมจ +18% + เจาะเกราะ 28%", "icon": "chest_frenzy", "col": Color(0.78, 0.44, 1.0), "sec": float(u["buff_frenzy_t"]), "lv": 0, "debuff": false})
	if float(u.get("buff_anchor_t", 0.0)) > 0.0:
		out.append({"id": "boot_anchor", "title_th": "ปักหลักปราการเหล็ก", "effect_th": "ลดดาเมจเพิ่ม 20% (รวมสูงสุด 50%)", "icon": "boot_iron_anchor", "col": Color(0.78, 0.84, 0.94), "sec": float(u["buff_anchor_t"]), "lv": 0, "debuff": false})
	if float(u.get("cc_immune_t", 0.0)) > 0.0:
		out.append({"id": "cc_immune", "title_th": "อมตะต้านทาน CC", "effect_th": "ป้องกันสตั๊น, ดึงกระชาก และสโลว์ทั้งหมด", "icon": "head_ironclad", "col": Color(0.96, 0.90, 0.50), "sec": float(u["cc_immune_t"]), "lv": 0, "debuff": false})
	if float(u.get("buff_vanish_t", 0.0)) > 0.0:
		out.append({"id": "head_vanish", "title_th": "ม่านหมอกรัตติกาล", "effect_th": "พรางตัวในเงามืด + วิ่งไว +40%", "icon": "head_vanish", "col": Color(0.80, 0.50, 1.0), "sec": float(u["buff_vanish_t"]), "lv": 0, "debuff": false})
	if float(u.get("buff_dash_sprint_t", 0.0)) > 0.0 or float(u.get("buff_medic_sprint_t", 0.0)) > 0.0 or float(u.get("buff_swift_t", 0.0)) > 0.0:
		var sp_t: float = maxf(float(u.get("buff_dash_sprint_t", 0.0)), maxf(float(u.get("buff_medic_sprint_t", 0.0)), float(u.get("buff_swift_t", 0.0))))
		var sp_desc: String = "วิ่งไวขึ้น +45%" if float(u.get("buff_medic_sprint_t", 0.0)) > 0.0 else ("วิ่งไวขึ้น +30%" if float(u.get("buff_dash_sprint_t", 0.0)) > 0.0 else "วิ่งไวขึ้น +18%")
		out.append({"id": "buff_sprint", "title_th": "เร่งความเร็วเคลื่อนที่", "effect_th": sp_desc, "icon": "boot_dash", "col": Color(0.36, 0.94, 1.0), "sec": sp_t, "lv": 0, "debuff": false})
	if float(u.get("buff_crit_t", 0.0)) > 0.0:
		out.append({"id": "buff_crit", "title_th": "เนตรสังหาร", "effect_th": "โอกาสคริติคอล +35%", "icon": "head_focus", "col": Color(1.0, 0.88, 0.28), "sec": float(u["buff_crit_t"]), "lv": 0, "debuff": false})
	if bool(u.get("on_bastion_buff", false)):
		out.append({"id": "on_bastion", "title_th": "พื้นที่สูงป้อมปราการ", "effect_th": "โจมตี +12% / ลดดาเมจที่ได้รับ 15%", "icon": "buff_bastion", "col": Color(1.0, 0.84, 0.30), "sec": 0.0, "badge_txt": "ป้อม", "lv": 0, "debuff": false})
	# 4. ALL Active Debuffs (Crimson Border + Warning Tag!)
	if float(u.get("stun_t", 0.0)) > 0.0:
		out.append({"id": "debuff_stun", "title_th": "ดีบัพ: ติดสตั๊น!", "effect_th": "ไม่สามารถเคลื่อนที่หรือใช้สกิลได้ชั่วคราว", "icon": "buff_stun", "col": Color(1.0, 0.24, 0.22), "sec": float(u["stun_t"]), "lv": 0, "debuff": true})
	if float(u.get("heavy_slow_t", 0.0)) > 0.0:
		out.append({"id": "debuff_hslow", "title_th": "ดีบัพ: หน่วงหนัก!", "effect_th": "ความเร็วเคลื่อนที่ลดลงอย่างมาก (-45%)", "icon": "buff_slow", "col": Color(0.96, 0.34, 0.42), "sec": float(u["heavy_slow_t"]), "lv": 0, "debuff": true})
	elif float(u.get("slow_t", 0.0)) > 0.0:
		out.append({"id": "debuff_slow", "title_th": "ดีบัพ: ติดสโลว์", "effect_th": "ความเร็วเคลื่อนที่ลดลง (-35%)", "icon": "buff_slow", "col": Color(0.46, 0.78, 1.0), "sec": float(u["slow_t"]), "lv": 0, "debuff": true})
	if float(u.get("armor_break_t", 0.0)) > 0.0:
		out.append({"id": "debuff_armbrk", "title_th": "ดีบัพ: เกราะแตก!", "effect_th": "พลังป้องกันลดลง -22% รับดาเมจแรงขึ้น", "icon": "buff_armor_break", "col": Color(1.0, 0.44, 0.20), "sec": float(u["armor_break_t"]), "lv": 0, "debuff": true})
	if float(u.get("anti_heal_t", 0.0)) > 0.0:
		out.append({"id": "debuff_antiheal", "title_th": "ดีบัพ: คำสาปตัดฮีล!", "effect_th": "ฟื้นฟูเลือดและดื่มยาเบาลง -50%", "icon": "buff_anti_heal", "col": Color(0.96, 0.24, 0.56), "sec": float(u["anti_heal_t"]), "lv": 0, "debuff": true})
	if float(u.get("taunted_t", 0.0)) > 0.0:
		out.append({"id": "debuff_taunt", "title_th": "ดีบัพ: ถูกยั่วยุ!", "effect_th": "โจมตีเป้าหมายอื่นที่ไม่ใช่แทงก์เบาลง -25%", "icon": "chest_bastion", "col": Color(1.0, 0.38, 0.28), "sec": float(u["taunted_t"]), "lv": 0, "debuff": true})
	return out


func trigger_monster_normal_attack(mob: Dictionary, aim_pos: Vector2) -> bool:
	if mob.is_empty() or not bool(mob["alive"]) or float(mob["stun_t"]) > 0.0 or float(mob["atk_cd"]) > 0.0:
		return false
	var mpos: Vector2 = mob["pos"]
	var aim_dir: Vector2 = aim_pos - mpos
	if aim_dir.length_squared() < 0.001:
		aim_dir = Vector2.RIGHT.rotated(float(mob["facing"]))
	else:
		aim_dir = aim_dir.normalized()
		mob["facing"] = aim_dir.angle()
	mob["atk_cd"] = float(mob["atk_cd_base"])
	mob["atk_anim_dur"] = 0.36
	mob["atk_anim_t"] = 0.36
	_push_sfx("heavy_slam" if str(mob.get("category", "")) == "boss" else "slash")
	var atk_r: float = float(mob["atk_range"])
	# Melee Monster Micro-Lunge (`+0.30` tiles): closes the infinite kite-slash exploit fairly!
	if atk_r <= 3.5 and float(mob.get("stun_t", 0.0)) <= 0.0 and float(mob.get("slide_t", 0.0)) <= 0.0:
		if aim_pos.distance_to(mpos) > 0.95:
			_move_with_collision(mob, aim_dir * 0.30)
			mpos = mob["pos"]
	slash_fx.append({
		"kind": "shot" if atk_r > 3.5 else "arc",
		"pos": mpos, "end": mpos + aim_dir * atk_r, "ang": aim_dir.angle(),
		"radius": atk_r, "col": Color(1.0, 0.34, 0.24), "step": 1, "life": 0.24, "max_life": 0.24,
	})
	# Hit closest alive friendly unit (Hero or Party Ally!)
	var best_u: Dictionary = _find_nearest_friendly(mpos, atk_r + 0.95)
	if not best_u.is_empty():
		_apply_damage(best_u, float(mob["dmg"]), mob, false)
	return true


func trigger_monster_skill(mob: Dictionary, skill_idx: int, aim_pos: Vector2) -> bool:
	if mob.is_empty() or not bool(mob["alive"]) or float(mob["stun_t"]) > 0.0:
		return false
	var skills: Array = mob["skills"]
	if skill_idx < 0 or skill_idx >= skills.size():
		return false
	var cds: Array = mob["skill_cds"]
	if not free_cast_mode and float(cds[skill_idx]) > 0.0:
		return false
	var sk: Dictionary = skills[skill_idx]
	cds[skill_idx] = 0.0 if free_cast_mode else float(sk["cd"])
	var mpos: Vector2 = mob["pos"]
	var aim_dir: Vector2 = aim_pos - mpos
	if aim_dir.length_squared() < 0.001:
		aim_dir = Vector2.RIGHT.rotated(float(mob["facing"]))
	else:
		aim_dir = aim_dir.normalized()
		mob["facing"] = aim_dir.angle()

	var sh: String = str(sk["shape"])
	if sh == "self_heal" or sh == "ally_heal":
		var heal_pct: float = float(sk.get("heal_pct", 0.16))
		if sh == "self_heal":
			var ha: int = int(round(float(mob["max_hp"]) * heal_pct))
			mob["hp"] = mini(int(mob["max_hp"]), int(mob["hp"]) + ha)
			_spawn_dmg_num(mpos, "+%d" % ha, Color(0.30, 0.98, 0.48), false, false, "heal")
		else:
			for ally in monsters:
				if bool(ally["alive"]) and (ally["pos"] as Vector2).distance_to(mpos) <= float(sk["radius"]):
					var ha2: int = int(round(float(ally["max_hp"]) * heal_pct))
					ally["hp"] = mini(int(ally["max_hp"]), int(ally["hp"]) + ha2)
					_spawn_dmg_num(ally["pos"] as Vector2, "+%d" % ha2, Color(0.30, 0.98, 0.48), false, false, "heal")
		return true

	var rng_s: float = float(sk["range"])
	var cast_target: Vector2 = mpos + aim_dir * minf(rng_s, mpos.distance_to(aim_pos))
	if sh in ["cone", "line", "pull_line", "dash_line", "ring"]:
		cast_target = mpos + aim_dir * rng_s
	var w_sec: float = float(sk["windup"]) * 1.80 * (0.90 if bool(mob.get("enraged", false)) else 1.0)
	mob["casting_t"] = w_sec
	telegraphs.append({
		"owner_team": "monster", "owner_uid": int(mob["uid"]), "owner_ref": mob,
		"skill_id": "", "burst_prefix": "",
		"name_th": str(sk["name_th"]), "shape": sh,
		"origin": mpos, "target": cast_target, "dir": aim_dir,
		"radius": float(sk["radius"]), "range": rng_s, "arc_deg": float(sk.get("arc_deg", 95.0)),
		"dmg": float(mob["dmg"]) * float(sk["dmg_mult"]),
		"cc": str(sk.get("cc", "none")), "cc_sec": float(sk.get("cc_sec", 0.0)),
		"kb": float(sk.get("kb", 0.0)),
		"elapsed": 0.0, "duration": maxf(1.75, w_sec),
		"grace_left": DODGER_GRACE_SEC, "resolved": false,
		"col": Color(1.0, 0.22, 0.18, 0.92),
	})
	return true


func _is_point_in_telegraph(pt: Vector2, pad_r: float, tg: Dictionary) -> bool:
	var sh: String = str(tg["shape"])
	var org: Vector2 = tg["origin"]; var tgt: Vector2 = tg["target"]; var dir: Vector2 = tg["dir"]
	var rad: float = float(tg["radius"]); var rng_s: float = float(tg["range"])
	match sh:
		"circle", "vortex", "dash_circle":
			return pt.distance_to(tgt) <= rad + pad_r
		"ring":
			var d_r: float = pt.distance_to(org)
			return d_r <= rad + pad_r and d_r >= maxf(0.0, rad * 0.18 - pad_r)
		"cone":
			var dv: Vector2 = pt - org
			var d_c: float = dv.length()
			if d_c > rad + pad_r: return false
			if d_c <= 1.20: return true # Close-body blade sweep forgiveness so point-blank enemies never slip behind Cutlass Q!
			return absf(wrapf(dv.angle() - dir.angle(), -PI, PI)) <= deg_to_rad(float(tg.get("arc_deg", 95.0)) * 0.5)
		"line", "pull_line", "dash_line":
			var seg: Vector2 = tgt - org
			var proj: float = clampf((pt - org).dot(seg) / maxf(0.001, seg.length_squared()), 0.0, 1.0)
			return pt.distance_to(org + seg * proj) <= rad + pad_r
	return pt.distance_to(tgt) <= maxf(1.5, minf(rad, rng_s)) + pad_r


func _resolve_telegraph(tg: Dictionary) -> void:
	if bool(tg.get("net_visual_only", false)):
		return # Remote server bot red telegraph is purely visual; server resolves damage authoritatively!
	var owner_ref: Dictionary = tg["owner_ref"]
	if not bool(owner_ref.get("alive", false)):
		return
	if not bool(owner_ref.get("is_player_fighter", false)):
		owner_ref["atk_anim_dur"] = 0.42
		owner_ref["atk_anim_t"] = 0.42
	var sh: String = str(tg["shape"])
	var sid: String = str(tg.get("skill_id", ""))
	var org: Vector2 = tg["origin"]
	var tgt_c: Vector2 = tg["target"]

	# Spawn Signature Bold-Line 3D Anime Skill VFX for All 5 Weapons & 5 Signature Mechs!
	var vfx_mech: bool = sid in ["clanker_slash_q", "clanker_storm_e", "mech_minigun_q", "mech_quake_e", "ranger_pull_q", "ranger_wing_e", "ranger_wing_e_2", "plasma_fan_q", "plasma_cannon_e", "orb_vortex_q", "orb_emp_e", "orb_emp_e_2"]
	if sh == "pull_line":
		var ch_dir: Vector2 = (tgt_c - org).normalized() if org.distance_to(tgt_c) > 0.05 else Vector2.RIGHT
		var ch_mz: Dictionary = _get_weapon_muzzle({"pos": org}, ch_dir, vfx_mech, "harpoon")
		_push_skill_vfx({"kind": "chain_pull", "from": ch_mz["pos"] as Vector2, "to": tgt_c, "muzzle_y": float(ch_mz["y"]), "col": tg["col"] as Color, "is_mech": vfx_mech, "life": 0.44, "max_life": 0.44})
	elif sid in ["rifle_e", "plasma_cannon_e"]:
		var e_col: Color = Color(0.26, 0.94, 1.0) if sid == "plasma_cannon_e" else Color(1.0, 0.56, 0.18)
		_push_skill_vfx({"kind": "shockwave", "from": tgt_c, "to": tgt_c, "radius": float(tg["radius"]), "col": e_col, "is_mech": vfx_mech, "life": 0.52, "max_life": 0.52})
	elif sid in ["staff_e", "staff_e_2", "orb_emp_e", "orb_emp_e_2"]:
		var st_col: Color = Color(0.26, 0.98, 1.0) if sid in ["orb_emp_e", "orb_emp_e_2"] else Color(0.74, 0.46, 1.0)
		_push_skill_vfx({"kind": "lightning_strike", "from": tgt_c, "to": tgt_c, "radius": float(tg["radius"]), "col": st_col, "is_mech": vfx_mech, "life": 0.52, "max_life": 0.52})
	elif sid in ["harpoon_e", "harpoon_e_2", "ranger_wing_e", "ranger_wing_e_2"]:
		var he_col: Color = Color(0.30, 0.92, 1.0) if sid in ["ranger_wing_e", "ranger_wing_e_2"] else Color(0.72, 0.36, 1.0)
		_push_skill_vfx({"kind": "tomb_seal", "from": tgt_c, "to": tgt_c, "radius": float(tg["radius"]), "col": he_col, "is_mech": vfx_mech, "life": 0.62, "max_life": 0.62})
	elif sid in ["rifle_w", "plasma_fan_q"]:
		# Rifle Q / Plasma Fan Q: Bold-Ink 3D Triple Sonic Mach Rings + Piercing Blast Bolt (NEVER a sword arc!)
		var d_r: Vector2 = tg["dir"] as Vector2
		var r_r: float = float(tg["radius"])
		var r_mz: Dictionary = _get_weapon_muzzle({"pos": org}, d_r, vfx_mech, "steam_rifle")
		var r_col: Color = Color(0.24, 0.96, 1.0) if vfx_mech else Color(0.36, 0.96, 1.0)
		_push_skill_vfx({
			"kind": "sonic_shot", "from": r_mz["pos"] as Vector2, "to": org + d_r * r_r,
			"dir": d_r, "radius": r_r, "arc_deg": float(tg.get("arc_deg", 92.0)), "muzzle_y": float(r_mz["y"]),
			"col": r_col, "is_mech": vfx_mech, "life": 0.38, "max_life": 0.38,
		})
	elif sid in ["cutlass_q", "hammer_w", "mech_minigun_q", "clanker_slash_q"]:
		var d_w: Vector2 = tg["dir"] as Vector2
		var r_w: float = float(tg["radius"])
		var w_tag: String = "brass_hammer" if sid in ["hammer_w", "mech_minigun_q"] else "cutlass"
		_push_slash_fx({
			"kind": "arc", "w_id": w_tag, "is_skill": true, "pos": org, "end": org + d_w * r_w, "ang": d_w.angle(),
			"radius": r_w, "arc_deg": float(tg.get("arc_deg", 104.0)), "y": 0.64 if vfx_mech else 0.44,
			"col": tg["col"] as Color, "step": 3, "is_mech": vfx_mech, "life": 0.38, "max_life": 0.38,
		})
		if w_tag == "brass_hammer":
			_push_skill_vfx({"kind": "earth_shatter", "from": org + d_w * (r_w * 0.56), "to": org + d_w * r_w, "radius": r_w * 0.68, "col": Color(1.0, 0.84, 0.24), "is_mech": vfx_mech, "life": 0.48, "max_life": 0.48})
	elif sh == "vortex":
		var vx_col: Color = Color(0.26, 0.96, 0.88) if sid == "orb_vortex_q" else Color(0.64, 0.42, 1.0)
		_push_skill_vfx({"kind": "vortex", "from": tgt_c, "to": tgt_c, "radius": float(tg["radius"]), "col": vx_col, "is_mech": vfx_mech, "life": 0.72, "max_life": 0.72})
	elif sid in ["hammer_e", "mech_quake_e"] or sh == "ring":
		_push_skill_vfx({"kind": "earth_shatter", "from": org, "to": org, "radius": float(tg["radius"]), "col": Color(1.0, 0.84, 0.24), "is_mech": vfx_mech, "life": 0.58, "max_life": 0.58})
	elif sid in ["cutlass_e", "clanker_storm_e"]:
		_push_skill_vfx({"kind": "whirlwind", "from": org, "to": org, "radius": float(tg["radius"]), "col": Color(0.32, 0.96, 1.0) if sid == "clanker_storm_e" else Color(1.0, 0.34, 0.42), "is_mech": vfx_mech, "life": 0.50, "max_life": 0.50})

	if sid in ["staff_e", "staff_e_2", "orb_emp_e", "orb_emp_e_2"]:
		_push_sfx("lightning")
	elif sid in ["rifle_e", "plasma_cannon_e"]:
		_push_sfx("explosion")
	elif sid in ["harpoon_e", "harpoon_e_2", "ranger_wing_e", "ranger_wing_e_2"]:
		_push_sfx("scythe_e")
	elif sid in ["rifle_w", "plasma_fan_q"]:
		_push_sfx("rifle_q")
	elif sid in ["cutlass_q", "clanker_slash_q"]:
		_push_sfx("sword_q")
	elif sid in ["hammer_w", "mech_minigun_q"]:
		_push_sfx("hammer_q")
	elif sid in ["staff_w", "orb_vortex_q"]:
		_push_sfx("staff_q")
	else:
		_push_sfx("heavy_slam")
	_spawn_hit_sparks(tgt_c, tg["dir"] as Vector2, tg["col"] as Color, 9, true)

	# Attack-Dash Skills Removed: Players & AI cast weapon skills grounded with clean footwork!

	var tg_query_center: Vector2 = (org + tgt_c) * 0.5 if sh in ["line", "pull_line", "dash_line"] else (org if sh in ["cone", "ring"] else tgt_c)
	var tg_query_r: float = maxf(float(tg["radius"]), float(tg["range"]) * 0.55) + 1.8
	var targets: Array[Dictionary] = get_enemy_targets_in_radius(owner_ref, tg_query_center, tg_query_r)
	var owner_is_pf: bool = bool(owner_ref.get("is_player_fighter", false))
	var owner_crit_c: float = get_unit_crit_chance(owner_ref) if owner_is_pf else 0.0

	# AoE Target Cap (Tank Hammer/Mech = 8, DPS AoE = 6 in PvP/GvG, nearest first -> prevents instant Melee frontline melt!)
	var aoe_cap: int = _get_gvg_aoe_cap(sid)
	var hit_list: Array[Dictionary] = []
	for tgt in targets:
		var pt: Vector2 = tgt["pos"]
		if _is_point_in_telegraph(pt, float(tgt["radius"]) * 0.72, tg):
			hit_list.append(tgt)
	if gvg_sim.active and hit_list.size() > aoe_cap:
		hit_list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return (a["pos"] as Vector2).distance_squared_to(tgt_c) < (b["pos"] as Vector2).distance_squared_to(tgt_c)
		)
		hit_list.resize(aoe_cap)

	for tgt in hit_list:
		var pt: Vector2 = tgt["pos"]
		if true:
			var raw: float = float(tg["dmg"]) * _apply_same_skill_dr(tgt, sid, owner_ref)
			var tg_ch_st: int = int(tg.get("charge_stage", 0))
			if bool(tg.get("interrupts", false)) and _try_interrupt_unit(tgt, tg_ch_st):
				raw *= 1.25
			if bool(tg.get("shield_break", false)) and float(tgt.get("shield", 0.0)) > 0.0:
				tgt["shield"] = float(tgt["shield"]) * 0.40
			var is_cr: bool = owner_is_pf and (rng.randf() <= owner_crit_c)
			if is_cr: raw *= 1.60
			var dealt: float = _apply_damage(tgt, raw, owner_ref, is_cr, str(tg.get("burst_prefix", "")))
			if dealt > 0.0:
				# Heavy Monster Red Telegraph BREAKS greedy standing-charge!
				if (not owner_is_pf) and str(tg.get("owner_team", "")) == "monster" and (bool(tgt.get("charging_slow", false)) or int(tgt.get("ai_charge_slot", -1)) >= 0):
					HumanBrain.cancel_charge(tgt)
					if is_unit_player_controlled(tgt):
						player_charge_broken = true
					_push_sfx("wall_slam")
				_apply_cc(tgt, str(tg["cc"]), float(tg["cc_sec"]))
				var kb_v: float = float(tg["kb"])
				if absf(kb_v) > 0.1:
					var is_vx_sh: bool = (sh == "vortex")
					var kb_dir: Vector2 = (pt - (tgt_c if is_vx_sh else org))
					if kb_dir.length_squared() < 0.01: kb_dir = tg["dir"]
					_apply_knockback(tgt, kb_dir.normalized(), kb_v, owner_ref, tgt_c if is_vx_sh else Vector2(-999.0, -999.0))


func _tick_active_channels(dt: float) -> void:
	## 10/10 Mobile Attached Channels (cutlass_e 3-hit mobile whirlwind, hammer_e 2-wave earthquake!)
	## ALWAYS centered on owner_ref["pos"] every frame -> NEVER spawns behind the Hero!
	for i in range(active_channels.size() - 1, -1, -1):
		var ch: Dictionary = active_channels[i]
		var owner_ref: Dictionary = ch["owner_ref"]
		if not bool(owner_ref.get("alive", false)) or float(owner_ref.get("stun_t", 0.0)) > 0.0:
			owner_ref["whirlwind_t"] = 0.0
			owner_ref["whirlwind_dur"] = 0.0
			_set_skill_cd_hold(owner_ref, 1, 0.0)
			active_channels.remove_at(i)
			continue
		ch["next_t"] = float(ch["next_t"]) - dt
		if float(ch["next_t"]) > 0.0:
			continue
		var done_i: int = int(ch["ticks_done"])
		var total_n: int = int(ch["ticks_total"])
		var opos: Vector2 = owner_ref["pos"]
		var sid: String = str(ch["skill_id"])
		var rad_now: float = float(ch["radius"])
		var dmg_tick: float = float(ch["dmg_total"]) / float(maxi(1, total_n))
		var is_last: bool = (done_i + 1 >= total_n)

		if sid in ["hammer_e", "mech_quake_e"]:
			# Single Grand Earthquake VFX (ZERO 2-ring lag!) + Rapid 3-Hit Visual Numbers!
			rad_now = float(ch["radius"])
			dmg_tick = float(ch["dmg_total"])
			_push_skill_vfx({"kind": "earth_shatter", "from": opos, "to": opos, "radius": rad_now, "wave_idx": 0, "col": Color(1.0, 0.84, 0.24), "is_mech": (sid == "mech_quake_e"), "life": 0.62, "max_life": 0.62})
			_push_sfx("hammer_e")
		else:
			# Cutlass / Blade Bot Mobile Whirlwind: Spawn ONE continuous 3D whirlwind VFX on tick 0 (ZERO 3-mesh overlap lag!)
			if done_i == 0:
				var ww_col: Color = Color(0.32, 0.96, 1.0) if sid == "clanker_storm_e" else Color(1.0, 0.30, 0.38)
				var ww_life: float = maxf(0.55, float(ch.get("channel_dur", 0.85)))
				_push_skill_vfx({"kind": "whirlwind", "from": opos, "to": opos, "radius": rad_now, "wave_idx": 0, "owner_uid": int(owner_ref.get("uid", 0)), "col": ww_col, "is_mech": (sid == "clanker_storm_e"), "life": ww_life, "max_life": ww_life})
			_push_sfx("sword_e")

		_spawn_hit_sparks(opos, Vector2.RIGHT, ch["col"] as Color, 7, is_last)
		var targets: Array[Dictionary] = get_enemy_targets_in_radius(owner_ref, opos, rad_now + 1.5)
		var ch_crit_c: float = get_unit_crit_chance(owner_ref) if bool(owner_ref.get("is_player_fighter", false)) else 0.0
		var ch_hits: Array[Dictionary] = []
		for tgt in targets:
			var pt: Vector2 = tgt["pos"]
			if pt.distance_to(opos) <= rad_now + float(tgt["radius"]) * 0.72:
				ch_hits.append(tgt)
		var ch_cap: int = _get_gvg_aoe_cap(sid)
		if gvg_sim.active and ch_hits.size() > ch_cap:
			ch_hits.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
				return (a["pos"] as Vector2).distance_squared_to(opos) < (b["pos"] as Vector2).distance_squared_to(opos)
			)
			ch_hits.resize(ch_cap)
		for tgt in ch_hits:
			var raw_c: float = dmg_tick * _apply_same_skill_dr(tgt, sid, owner_ref)
			if bool(ch.get("interrupts", false)) and _try_interrupt_unit(tgt, int(ch.get("charge_stage", 0))):
				raw_c *= 1.25
			if sid in ["hammer_e", "mech_quake_e"] and done_i == 0 and float(tgt.get("shield", 0.0)) > 0.0:
				tgt["shield"] = float(tgt["shield"]) * 0.40
			var is_cr: bool = (ch_crit_c > 0.0) and (rng.randf() <= ch_crit_c)
			if is_cr: raw_c *= 1.60
			var mh_tag: String = "visual_multi:3" if (sid in ["hammer_e", "mech_quake_e"]) else (("multi_hit:%d:%d" % [done_i + 1, total_n]) if total_n >= 2 else "")
			var dealt: float = _apply_damage(tgt, raw_c, owner_ref, is_cr, mh_tag)
			if dealt > 0.0 and (done_i == 0 or is_last):
				_apply_cc(tgt, str(ch["cc"]), float(ch["cc_sec"]))

		ch["ticks_done"] = done_i + 1
		if int(ch["ticks_done"]) >= total_n:
			active_channels.remove_at(i)
		else:
			ch["next_t"] = float(ch["interval"])


func _tick_rain_zones(dt: float) -> void:
	## Lobbed Rune Grenade / Plasma Bomb (`mode == "grenade"`) & Bullet Rain Zones (`rifle_e` / `plasma_cannon_e`):
	## Handles impact detonation + lingering slow rune field (`-45% / -50%`).
	for i in range(rain_zones.size() - 1, -1, -1):
		var rz: Dictionary = rain_zones[i]
		rz["life"] = float(rz["life"]) - dt
		var owner_ref: Dictionary = rz["owner_ref"] as Dictionary
		var zpos: Vector2 = rz["pos"] as Vector2
		var rad_z: float = float(rz["radius"])
		var sid: String = str(rz["skill_id"])
		var is_m: bool = bool(rz.get("is_mech", false))
		var col_z: Color = rz.get("col", Color(0.56, 0.90, 1.0)) as Color
		var is_grenade: bool = (str(rz.get("mode", "rain")) == "grenade")

		# 1. Impact detonation (Grenade = 2 crisp AoE blasts 45% + 55% for pumping yellow total!) OR multi-wave rain bursts
		var done_w: int = int(rz["ticks_done"])
		var tot_w: int = int(rz["ticks_total"])
		if done_w < tot_w:
			rz["next_wave_t"] = float(rz["next_wave_t"]) - dt
			if float(rz["next_wave_t"]) <= 0.0:
				var w_share: float = (0.45 if done_w == 0 else 0.55) if (is_grenade and tot_w >= 2) else (1.0 if is_grenade else (0.36 if done_w == 0 else (0.64 / float(maxi(1, tot_w - 1)))))
				var dmg_w: float = float(rz["dmg_total"]) * w_share
				if is_grenade:
					var blast_r: float = rad_z * (1.0 if done_w == 0 else 1.06)
					_push_sfx("explosion")
					_push_skill_vfx({
						"kind": "shockwave", "from": zpos, "to": zpos, "radius": blast_r,
						"col": col_z.lightened(0.18 if done_w >= 1 else 0.0), "is_mech": is_m, "life": 0.52, "max_life": 0.52,
					})
					_spawn_hit_sparks(zpos, Vector2.RIGHT, col_z, 14 if done_w == 0 else 10, true)
				else:
					_push_sfx("gunshot")
					_spawn_hit_sparks(zpos, Vector2.RIGHT, col_z, 8, done_w == tot_w - 1)
				var r_crit_c: float = get_unit_crit_chance(owner_ref) if bool(owner_ref.get("is_player_fighter", false)) else 0.0
				var rz_hits: Array[Dictionary] = []
				for tgt in get_enemy_targets_in_radius(owner_ref, zpos, rad_z + 1.4):
					if zpos.distance_to(tgt["pos"] as Vector2) <= rad_z + float(tgt["radius"]) * 0.72:
						rz_hits.append(tgt)
				var rz_cap: int = _get_gvg_aoe_cap(sid)
				if gvg_sim.active and rz_hits.size() > rz_cap:
					rz_hits.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
						return (a["pos"] as Vector2).distance_squared_to(zpos) < (b["pos"] as Vector2).distance_squared_to(zpos)
					)
					rz_hits.resize(rz_cap)
				for tgt in rz_hits:
					var raw_w: float = dmg_w * _apply_same_skill_dr(tgt, sid, owner_ref)
					if done_w == 0 and bool(rz.get("interrupts", false)) and _try_interrupt_unit(tgt, int(rz.get("charge_stage", 0))):
						raw_w *= 1.25
					var is_cr_w: bool = (r_crit_c > 0.0) and (rng.randf() <= r_crit_c)
					if is_cr_w:
						raw_w *= 1.60
					var mh_w: String = "visual_multi:3" if is_grenade else ("multi_hit:%d:%d" % [done_w + 1, tot_w])
					var dealt_w: float = _apply_damage(tgt, raw_w, owner_ref, is_cr_w, mh_w)
					if dealt_w > 0.0:
						if is_grenade and done_w == 0 and str(rz.get("cc", "none")) == "stun":
							_apply_cc(tgt, "stun", float(rz.get("cc_sec", 0.45)))
						_apply_cc(tgt, "heavy_slow", 1.50 if is_m else 1.35)
				rz["ticks_done"] = done_w + 1
				rz["next_wave_t"] = float(rz["wave_interval"])

		# 2. Lingering Ground Slow Zone (active ONLY after grenade lands / during rain!)
		if not is_grenade or int(rz["ticks_done"]) >= 1:
			rz["slow_tick_t"] = float(rz["slow_tick_t"]) - dt
			if float(rz["slow_tick_t"]) <= 0.0:
				rz["slow_tick_t"] = 0.25
				for tgt in get_enemy_targets_in_radius(owner_ref, zpos, rad_z + 1.2):
					if zpos.distance_to(tgt["pos"] as Vector2) <= rad_z + float(tgt["radius"]) * 0.68:
						tgt["slow_t"] = maxf(float(tgt.get("slow_t", 0.0)), 0.55)
						tgt["heavy_slow_t"] = maxf(float(tgt.get("heavy_slow_t", 0.0)), 0.45)

		if float(rz["life"]) <= 0.0:
			rain_zones.remove_at(i)


func _find_nearest_friendly(from_p: Vector2, max_r: float = 999.0) -> Dictionary:
	# Tank AI Taunt Priority: Alive `brass_hammer` Party Ally draws monster aggro within 8.5 tiles!
	# Safe-Campfire Protection: Players resting inside a Safe Campfire ring NEVER draw monster aggro!
	var best: Dictionary = {}
	var best_score: float = max_r
	if bool(hero["alive"]) and float(hero["buff_vanish_t"]) <= 0.0 and not _is_in_road_safe_campfire(hero["pos"] as Vector2):
		var dh: float = from_p.distance_to(hero["pos"] as Vector2)
		if dh < best_score: best_score = dh; best = hero
	for al in party_allies:
		if bool(al["alive"]) and not _is_in_road_safe_campfire(al["pos"] as Vector2):
			var da: float = from_p.distance_to(al["pos"] as Vector2)
			if da <= max_r:
				var taunt_bonus: float = -4.5 if (str(al.get("weapon_id", "")) == "brass_hammer" and da <= 8.5) else 0.0
				var sc: float = da + taunt_bonus
				if sc < best_score: best_score = sc; best = al
	return best


func _tick_hero_ai(dt: float) -> void:
	HumanBrain.tick_fighter(self, hero, dt)


func _tick_party_ally_ai(ally: Dictionary, dt: float) -> void:
	HumanBrain.tick_fighter(self, ally, dt)


func _tick_monster_ai(mob: Dictionary, dt: float) -> void:
	if not combat_started or not bool(mob["alive"]) or float(mob["stun_t"]) > 0.0 or float(mob["casting_t"]) > 0.0:
		return
	# ALL GvG & 1v1 PvP Duel Enemy Fighters use the EXACT SAME Real-Player HumanFighterBrain (with 2-Stage Charge, Dash, Chest, Potion & 3 Hat Passives!)
	if bool(mob.get("is_player_fighter", false)):
		HumanBrain.tick_fighter(self, mob, dt)
		return
	var mpos: Vector2 = mob["pos"]

	# Leveling Road & 3D Island Aggro Radius + Safe-Zone Leash (16.5 tiles so Rifle kiting never resets mobs!)
	var max_aggro: float = float(mob.get("aggro_radius", 999.0))
	if road_sim.active or island_mode:
		var dist_home: float = mpos.distance_to(mob["home_pos"] as Vector2)
		var in_safe_m: bool = (road_sim.active and _is_in_road_safe_campfire(mpos)) or _is_in_island_safe_zone(mpos)
		if dist_home > 16.5 or in_safe_m:
			mob["leashing"] = true
			mob["provoked_t"] = 0.0
		if bool(mob.get("leashing", false)):
			var back_d: Vector2 = (mob["home_pos"] as Vector2) - mpos
			var heal_l: int = maxi(1, int(round(float(mob["max_hp"]) * 0.25 * dt)))
			mob["hp"] = mini(int(mob["max_hp"]), int(mob["hp"]) + heal_l)
			if back_d.length() <= 2.2:
				mob["hp"] = int(mob["max_hp"])
				mob["leashing"] = false
			else:
				_move_with_collision(mob, back_d.normalized() * float(mob["move_spd"]) * 1.45 * dt)
				mob["facing"] = back_d.angle(); mob["walk_phase"] = float(mob["walk_phase"]) + dt * 7.2; mob["is_moving"] = true
			return

	var eff_aggro: float = 16.5 if float(mob.get("provoked_t", 0.0)) > 0.0 else max_aggro
	var target_u: Dictionary = {}
	# PvE Bastion Taunt: forces mob to attack the Tank while taunt_t > 0!
	if float(mob.get("taunt_t", 0.0)) > 0.0:
		var tu_ref: Dictionary = get_unit_by_uid(int(mob.get("taunt_target_uid", -1)))
		if not tu_ref.is_empty() and bool(tu_ref.get("alive", false)) and not (road_sim.active and _is_in_road_safe_campfire(tu_ref["pos"] as Vector2)) and not _is_in_island_safe_zone(tu_ref["pos"] as Vector2):
			target_u = tu_ref
	if target_u.is_empty():
		var best_ed: float = eff_aggro
		for cand in get_enemy_targets(mob):
			if not bool(cand.get("alive", false)) or float(cand.get("buff_vanish_t", 0.0)) > 0.0:
				continue
			var cp: Vector2 = cand["pos"] as Vector2
			if (road_sim.active and _is_in_road_safe_campfire(cp)) or _is_in_island_safe_zone(cp):
				continue
			var cd_m: float = mpos.distance_to(cp)
			if cd_m < best_ed:
				best_ed = cd_m
				target_u = cand
	if target_u.is_empty():
		# If provoked player escaped into a Safe Zone, gently reset home if far!
		if (road_sim.active or island_mode) and mpos.distance_to(mob["home_pos"] as Vector2) > 4.0:
			mob["leashing"] = true
			mob["provoked_t"] = 0.0
		return
	var hpos: Vector2 = target_u["pos"]
	var dv: Vector2 = hpos - mpos
	var d: float = dv.length()
	mob["facing"] = dv.angle()

	# Anti-Free-Charge PvE AI + Staggered Pack Rhythm (max 2 active enemy telegraphs so player can dance & Perfect Dodge!)
	var tgt_charging: bool = bool(target_u.get("charging_slow", false))
	var active_mob_tgs: int = 0
	for tg_c in telegraphs:
		if str(tg_c.get("owner_team", "")) == "monster":
			active_mob_tgs += 1
	var skills: Array = mob["skills"]
	var cds: Array = mob["skill_cds"]
	if tgt_charging:
		for c_i in range(cds.size()):
			if float(cds[c_i]) > 0.0:
				cds[c_i] = maxf(0.0, float(cds[c_i]) - dt * 0.45)
	if active_mob_tgs < 2 or str(mob.get("category", "")) in ["elite", "boss"]:
		for si in range(skills.size() - 1, -1, -1):
			if float(cds[si]) <= 0.0:
				var sk: Dictionary = skills[si]
				var sh: String = str(sk["shape"])
				if sh == "self_heal" or sh == "ally_heal":
					if float(mob["hp"]) < float(mob["max_hp"]) * 0.72:
						trigger_monster_skill(mob, si, mpos); return
				elif d <= float(sk["range"]) * (1.12 if tgt_charging else 0.95):
					trigger_monster_skill(mob, si, hpos); return

	if d <= float(mob["atk_range"]) + float(target_u["radius"]) * 0.5:
		trigger_monster_normal_attack(mob, hpos)
	else:
		var slow_m: float = 0.45 if float(mob.get("heavy_slow_t", 0.0)) > 0.0 else (0.62 if float(mob["slow_t"]) > 0.0 else 1.0)
		var witch_m: float = 0.30 if (perfect_dodge_flash_t > 0.0 and not gvg_sim.active) else 1.0
		var charge_rush_m: float = 1.28 if (tgt_charging and str(mob.get("role", "")) != "ranged") else 1.0
		var spd: float = float(mob["move_spd"]) * slow_m * witch_m * charge_rush_m
		# Subtle pack flank weave when 2+ telegraphs are active so 12 mobs surround cleanly instead of clumping!
		var move_v: Vector2 = dv.normalized()
		if active_mob_tgs >= 2 and d < 4.2 and str(mob.get("role", "")) != "ranged":
			var flank_s: float = 1.0 if (int(mob.get("uid", 0)) % 2 == 0) else -1.0
			move_v = (move_v * 0.55 + Vector2(-move_v.y, move_v.x) * 0.45 * flank_s).normalized()
		_move_with_collision(mob, move_v * spd * dt)
		mob["walk_phase"] = float(mob["walk_phase"]) + dt * (7.2 if tgt_charging else 5.8) * witch_m; mob["is_moving"] = true


func _tick_unit_timers(u: Dictionary, dt: float) -> void:
	var was_moving: bool = bool(u.get("is_moving", false))
	u["is_moving"] = false
	if float(u.get("atk_cd", 0.0)) > 0.0: u["atk_cd"] = maxf(0.0, float(u["atk_cd"]) - dt)
	if float(u.get("atk_anim_t", 0.0)) > 0.0: u["atk_anim_t"] = maxf(0.0, float(u["atk_anim_t"]) - dt)
	if float(u.get("skill_anim_t", 0.0)) > 0.0: u["skill_anim_t"] = maxf(0.0, float(u["skill_anim_t"]) - dt)
	if float(u.get("skill_shout_t", 0.0)) > 0.0: u["skill_shout_t"] = maxf(0.0, float(u["skill_shout_t"]) - dt)
	if float(u.get("heal_anim_t", 0.0)) > 0.0: u["heal_anim_t"] = maxf(0.0, float(u["heal_anim_t"]) - dt)
	if float(u.get("chest_anim_t", 0.0)) > 0.0: u["chest_anim_t"] = maxf(0.0, float(u["chest_anim_t"]) - dt)
	if float(u.get("block_hit_t", 0.0)) > 0.0: u["block_hit_t"] = maxf(0.0, float(u["block_hit_t"]) - dt)
	if float(u.get("casting_t", 0.0)) > 0.0: u["casting_t"] = maxf(0.0, float(u["casting_t"]) - dt)
	if float(u.get("hurt_flash", 0.0)) > 0.0: u["hurt_flash"] = maxf(0.0, float(u["hurt_flash"]) - dt)
	if float(u.get("hit_flash_t", 0.0)) > 0.0: u["hit_flash_t"] = maxf(0.0, float(u["hit_flash_t"]) - dt)
	if float(u.get("hit_recoil_t", 0.0)) > 0.0: u["hit_recoil_t"] = maxf(0.0, float(u["hit_recoil_t"]) - dt)
	if float(u.get("broken_t", 0.0)) > 0.0:
		var next_bt: float = maxf(0.0, float(u["broken_t"]) - dt)
		u["broken_t"] = next_bt
		if next_bt <= 0.0 and float(u.get("stagger_max", 0.0)) > 0.0:
			u["stagger_hp"] = float(u["stagger_max"])
	if float(u.get("provoked_t", 0.0)) > 0.0: u["provoked_t"] = maxf(0.0, float(u["provoked_t"]) - dt)
	if float(u.get("leader_shield_cd", 0.0)) > 0.0: u["leader_shield_cd"] = maxf(0.0, float(u["leader_shield_cd"]) - dt)
	if float(u.get("leader_heal_cd", 0.0)) > 0.0: u["leader_heal_cd"] = maxf(0.0, float(u["leader_heal_cd"]) - dt)
	if float(u.get("iframe_t", 0.0)) > 0.0 and not bool(u.get("is_player_fighter", false)): u["iframe_t"] = maxf(0.0, float(u["iframe_t"]) - dt)
	if float(u.get("stun_t", 0.0)) > 0.0: u["stun_t"] = maxf(0.0, float(u["stun_t"]) - dt)
	if float(u.get("slow_t", 0.0)) > 0.0: u["slow_t"] = maxf(0.0, float(u["slow_t"]) - dt)
	if float(u.get("heavy_slow_t", 0.0)) > 0.0: u["heavy_slow_t"] = maxf(0.0, float(u["heavy_slow_t"]) - dt)
	if float(u.get("armor_break_t", 0.0)) > 0.0: u["armor_break_t"] = maxf(0.0, float(u["armor_break_t"]) - dt)
	if float(u.get("cc_dr_t", 0.0)) > 0.0:
		u["cc_dr_t"] = maxf(0.0, float(u["cc_dr_t"]) - dt)
		if float(u["cc_dr_t"]) <= 0.0: u["cc_dr_stack"] = 0
	if float(u.get("cc_immune_t", 0.0)) > 0.0:
		u["cc_immune_t"] = maxf(0.0, float(u["cc_immune_t"]) - dt)
	if float(u.get("buff_bastion_t", 0.0)) > 0.0: u["buff_bastion_t"] = maxf(0.0, float(u["buff_bastion_t"]) - dt)
	if float(u.get("buff_anchor_t", 0.0)) > 0.0: u["buff_anchor_t"] = maxf(0.0, float(u["buff_anchor_t"]) - dt)
	if float(u.get("buff_medic_sprint_t", 0.0)) > 0.0: u["buff_medic_sprint_t"] = maxf(0.0, float(u["buff_medic_sprint_t"]) - dt)
	if float(u.get("taunt_t", 0.0)) > 0.0: u["taunt_t"] = maxf(0.0, float(u["taunt_t"]) - dt)
	if float(u.get("taunted_t", 0.0)) > 0.0: u["taunted_t"] = maxf(0.0, float(u["taunted_t"]) - dt)
	# Medic Tricorne Automatic Passive: every 14s auto-heals self or lowest nearby ally (<55% HP) for 14% HP!
	if bool(u.get("is_player_fighter", false)) and bool(u.get("alive", false)) and float(u.get("hat_passive_cd", 0.0)) <= 0.0:
		var hid_m: String = str(craft_sim.equipped["head"].get("item_id", "")) if int(u.get("uid", -1)) == 0 else str(u.get("head_id", ""))
		if hid_m == "medic_tricorne":
			var low_tgt: Dictionary = {}
			var low_r: float = 0.55
			var up_m: Vector2 = u["pos"] as Vector2
			for al_m in get_ally_targets_in_radius(u, up_m, 6.6):
				if (al_m["pos"] as Vector2).distance_squared_to(up_m) <= 6.5 * 6.5:
					var rr_m: float = float(al_m["hp"]) / maxf(1.0, float(al_m["max_hp"]))
					if rr_m < low_r:
						low_r = rr_m
						low_tgt = al_m
			if not low_tgt.is_empty():
				u["hat_passive_cd"] = 18.0
				_apply_heal(u, low_tgt, float(low_tgt["max_hp"]) * 0.10, true, "🌿")
				if is_unit_player_controlled(u):
					_push_sfx("heal")
				_set_skill_shout(u, "พรวิหารศักดิ์สิทธิ์!", Color(0.42, 1.00, 0.68), 1.25)
				_push_skill_vfx({"kind": "hat_medic_beam", "from": up_m, "to": low_tgt["pos"] as Vector2, "radius": 1.65, "col": Color(0.28, 0.98, 0.58), "owner_uid": int(low_tgt["uid"]), "life": 0.62, "max_life": 0.62})
				_spawn_hit_sparks(low_tgt["pos"] as Vector2, Vector2.UP, Color(0.36, 1.0, 0.62), 6, false)
	# GvG Out-of-Combat Recovery + Narrow High Bastion PvP-Only Warmup State
	gvg_sim.tick_bastion_state(u, dt)
	if gvg_sim.active and bool(u.get("is_player_fighter", false)) and bool(u.get("alive", false)):
		if sim_time - float(u.get("last_combat_t", -99.0)) >= 5.0 and int(u["hp"]) < int(u["max_hp"]):
			u["hp"] = mini(int(u["max_hp"]), int(u["hp"]) + maxi(1, int(round(float(u["max_hp"]) * 0.04 * dt))))
	# Smooth Velocity Slide Motion (NO 1-frame teleportation!)
	if float(u.get("slide_t", 0.0)) > 0.0:
		var st_dt: float = minf(dt, float(u["slide_t"]))
		u["slide_t"] = maxf(0.0, float(u["slide_t"]) - dt)
		var hit_w: bool = _move_with_collision(u, (u["slide_vel"] as Vector2) * st_dt)
		if hit_w:
			u["slide_t"] = 0.0
			if bool(u.get("slide_wall_slam", false)):
				u["slide_wall_slam"] = false
				var atk_r: Dictionary = u.get("slide_attacker", {})
				_push_sfx("wall_slam")
				_spawn_hit_sparks(u["pos"] as Vector2, -(u["slide_vel"] as Vector2), Color(1.0, 0.72, 0.24), 12, true)
				var slam_d: float = maxf(18.0, float(atk_r.get("dmg", 35.0)) * 0.45)
				_apply_damage(u, slam_d, atk_r, true, "💥 ชนกำแพง!")
				_apply_cc(u, "stun", 1.0)
	# Smooth Visual Facing Interpolation (snappy 26/s while moving so 180° turns NEVER walk backwards!)
	var vf_spd: float = 26.0 if was_moving else 16.0
	u["visual_facing"] = lerp_angle(float(u.get("visual_facing", float(u.get("facing", 0.0)))), float(u.get("facing", 0.0)), minf(1.0, dt * vf_spd))
	var cds: Array = u.get("skill_cds", [])
	var holds: Array = u.get("skill_cd_hold", [])
	for i in range(cds.size()):
		if i < holds.size() and float(holds[i]) > 0.0:
			holds[i] = maxf(0.0, float(holds[i]) - dt)
			continue
		if float(cds[i]) > 0.0:
			cds[i] = maxf(0.0, float(cds[i]) - dt)


func _apply_soft_unit_separation(dt: float) -> void:
	## O(N) Spatial-Hash Soft Unit Separation (supports 100-400 fighters with ZERO O(N^2) blowup!)
	## Sleeps distant off-screen Leveling Road monsters (>20 tiles from Hero) for 60 FPS!
	var all_u: Array[Dictionary] = []
	var hpos_sep: Vector2 = hero["pos"]
	if bool(hero["alive"]): all_u.append(hero)
	for al in party_allies:
		if bool(al["alive"]): all_u.append(al)
	var sep_sleep_sq: float = 400.0 if road_sim.active else 576.0
	for m in monsters:
		if bool(m["alive"]):
			if (not gvg_sim.active) and not bool(m.get("is_player_fighter", false)) and (m["pos"] as Vector2).distance_squared_to(hpos_sep) > sep_sleep_sq and float(m.get("provoked_t", 0.0)) <= 0.0 and not bool(m.get("leashing", false)):
				continue
			all_u.append(m)
	var n: int = all_u.size()
	if n <= 1:
		return
	var push_scale: float = minf(0.45, dt * 7.5)
	var push_acc: Dictionary = {} # uid -> Vector2 (accumulated once per unit -> O(N) single collision check instead of O(pairs)!)
	var unit_by_uid: Dictionary = {}
	if _spatial_ready and spatial_grid != null and n >= 10:
		for i in range(n):
			var a: Dictionary = all_u[i]
			var a_uid: int = int(a["uid"])
			unit_by_uid[a_uid] = a
			var ap: Vector2 = a["pos"]
			var a_rad: float = float(a["radius"])
			spatial_grid.query_separation_neighbors(ap, 2.2, _sep_scratch)
			for nb in _sep_scratch:
				var b: Dictionary = nb
				var b_uid: int = int(b["uid"])
				if b_uid <= a_uid:
					continue
				var bp: Vector2 = b["pos"]
				if absf(bp.x - ap.x) > 2.2 or absf(bp.y - ap.y) > 2.2:
					continue
				var dv: Vector2 = bp - ap
				var min_d: float = a_rad + float(b["radius"]) + 0.42
				var d2: float = dv.length_squared()
				if d2 < min_d * min_d:
					var d: float = sqrt(maxf(0.0001, d2))
					var nrm: Vector2 = (dv / d) if d > 0.005 else Vector2(cos(float(a_uid * 37 + b_uid * 13)), sin(float(a_uid * 37 + b_uid * 13)))
					var push: float = (min_d - d) * push_scale
					var a_idle_p: bool = is_unit_player_controlled(a) and not bool(a.get("is_moving", false)) and str(a.get("team", "")) == str(b.get("team", ""))
					var b_idle_p: bool = is_unit_player_controlled(b) and not bool(b.get("is_moving", false)) and str(a.get("team", "")) == str(b.get("team", ""))
					unit_by_uid[b_uid] = b
					if a_idle_p:
						push_acc[b_uid] = (push_acc.get(b_uid, Vector2.ZERO) as Vector2) + nrm * push * 2.0
					elif b_idle_p:
						push_acc[a_uid] = (push_acc.get(a_uid, Vector2.ZERO) as Vector2) - nrm * push * 2.0
					else:
						push_acc[a_uid] = (push_acc.get(a_uid, Vector2.ZERO) as Vector2) - nrm * push
						push_acc[b_uid] = (push_acc.get(b_uid, Vector2.ZERO) as Vector2) + nrm * push
		for p_uid in push_acc.keys():
			var pv: Vector2 = push_acc[p_uid] as Vector2
			if pv.length_squared() > 0.00001:
				_move_with_collision(unit_by_uid[p_uid] as Dictionary, pv)
		return
	for i in range(n):
		var a: Dictionary = all_u[i]
		var a_uid2: int = int(a["uid"])
		unit_by_uid[a_uid2] = a
		var ap: Vector2 = a["pos"]
		for j in range(i + 1, n):
			var b: Dictionary = all_u[j]
			var b_uid2: int = int(b["uid"])
			var bp: Vector2 = b["pos"]
			# Fast AABB spatial reject + Wider Frontline Separation (+0.42 tiles so 3D characters NEVER overlap into a blob!)
			if absf(bp.x - ap.x) > 2.5 or absf(bp.y - ap.y) > 2.5:
				continue
			var dv: Vector2 = bp - ap
			var min_d: float = float(a["radius"]) + float(b["radius"]) + 0.42
			var d2: float = dv.length_squared()
			if d2 < min_d * min_d:
				var d: float = sqrt(maxf(0.0001, d2))
				var nrm: Vector2 = (dv / d) if d > 0.005 else Vector2(cos(float(i * 37 + j * 13)), sin(float(i * 37 + j * 13)))
				var push: float = (min_d - d) * push_scale
				var a_idle_p2: bool = is_unit_player_controlled(a) and not bool(a.get("is_moving", false)) and str(a.get("team", "")) == str(b.get("team", ""))
				var b_idle_p2: bool = is_unit_player_controlled(b) and not bool(b.get("is_moving", false)) and str(a.get("team", "")) == str(b.get("team", ""))
				unit_by_uid[b_uid2] = b
				if a_idle_p2:
					push_acc[b_uid2] = (push_acc.get(b_uid2, Vector2.ZERO) as Vector2) + nrm * push * 2.0
				elif b_idle_p2:
					push_acc[a_uid2] = (push_acc.get(a_uid2, Vector2.ZERO) as Vector2) - nrm * push * 2.0
				else:
					push_acc[a_uid2] = (push_acc.get(a_uid2, Vector2.ZERO) as Vector2) - nrm * push
					push_acc[b_uid2] = (push_acc.get(b_uid2, Vector2.ZERO) as Vector2) + nrm * push
	for p_uid2 in push_acc.keys():
		var pv2: Vector2 = push_acc[p_uid2] as Vector2
		if pv2.length_squared() > 0.00001:
			_move_with_collision(unit_by_uid[p_uid2] as Dictionary, pv2)


func is_unit_speed_boosted(u: Dictionary) -> bool:
	if u.is_empty() or not bool(u.get("alive", true)):
		return false
	if float(u.get("slow_t", 0.0)) > 0.02 or float(u.get("heavy_slow_t", 0.0)) > 0.02:
		return false
	if float(u.get("buff_dash_sprint_t", 0.0)) > 0.02 or float(u.get("buff_medic_sprint_t", 0.0)) > 0.02 or float(u.get("buff_swift_t", 0.0)) > 0.02:
		return true
	if int(u.get("uid", -1)) == 0 and roulette != null and roulette.get_spd_bonus(gvg_sim.active) > 0.01:
		return true
	return false


func _tick_player_fighter_timers(u: Dictionary, dt: float) -> void:
	for bk in _PLAYER_TIMER_KEYS:
		var v: float = float(u.get(bk, 0.0))
		if v > 0.0:
			u[bk] = maxf(0.0, v - dt)
	if float(u.get("buff_medic_sprint_t", 0.0)) > 0.0:
		u["buff_medic_sprint_t"] = maxf(0.0, float(u["buff_medic_sprint_t"]) - dt)
	# Lightweight Speed-Boost Trail (max 2 soft afterimages while moving; fades cleanly when idle!)
	var trail: Array = u.get("speed_trail", []) as Array
	for ti in range(trail.size() - 1, -1, -1):
		var tr_it: Dictionary = trail[ti]
		tr_it["life"] = float(tr_it.get("life", 0.0)) - dt
		if float(tr_it["life"]) <= 0.0:
			trail.remove_at(ti)
	var sp_cd: float = maxf(0.0, float(u.get("_speed_trail_cd", 0.0)) - dt)
	if is_unit_speed_boosted(u) and bool(u.get("is_moving", false)) and float(u.get("stun_t", 0.0)) <= 0.0:
		if sp_cd <= 0.0:
			sp_cd = 0.095
			trail.append({"pos": (u["pos"] as Vector2), "facing": float(u.get("facing", 0.0)), "life": 0.24, "max_life": 0.24})
			while trail.size() > 2:
				trail.remove_at(0)
	u["_speed_trail_cd"] = sp_cd
	u["speed_trail"] = trail
	# Out-of-Combat Gentle Mech Gauge Decay: after 8.0s without fighting, decays gently (-1.2%/sec) so walking back to flag doesn't punish players!
	if float(u.get("mech_active_t", 0.0)) <= 0.0 and float(u.get("mech_gauge", 0.0)) > 0.0 and not bool(u.get("gm_invincible", false)):
		if (sim_time - float(u.get("last_combat_t", -99.0))) >= 8.0:
			var next_dec: float = maxf(0.0, float(u["mech_gauge"]) - 1.2 * dt)
			u["mech_gauge"] = next_dec
			u["overdrive"] = next_dec
			if next_dec < 100.0:
				u["mech_ready_announced"] = false
	if float(u.get("combo_reset_t", 0.0)) <= 0.0: u["combo_step"] = 0
	# Dramatic 0.75s Mech Transformation midpoint burst + MECH DROP SHOCKWAVE (AoE impact + stagger + Zoom Pulse!)
	if bool(u.get("was_mech_active", false)) and not bool(u.get("mech_transform_swapped", true)) and float(u.get("mech_transform_t", 0.0)) <= MechReg.MECH_TRANSFORM_SWAP_AT:
		u["mech_transform_swapped"] = true
		var mdef_sw: Dictionary = MechReg.get_mech(str(u.get("mech_id", "blade_bot")))
		var mcol_sw: Color = mdef_sw.get("aura_col", Color(1.0, 0.72, 0.20)) as Color
		var upos_sw: Vector2 = u["pos"] as Vector2
		_push_sfx("mech_door_open")
		_push_sfx("mech_transform")
		_push_sfx("mech_drop_boom")
		_spawn_hit_sparks(upos_sw, Vector2.UP, mcol_sw, 22, is_unit_player_controlled(u))
		_push_skill_vfx({"kind": "mech_burst", "pos": upos_sw, "radius": 5.2, "col": mcol_sw, "life": 0.64, "max_life": 0.64})
		if is_unit_player_controlled(u):
			_trigger_cam_zoom_pulse(-0.36, 0.44)
			if not gvg_sim.active:
				var sw_rad: float = 3.8 if _has_pvp_context() else 5.2
				for en_m in get_enemy_targets_in_radius(u, upos_sw, sw_rad + 0.2):
					if not bool(en_m.get("alive", false)) or bool(en_m.get("is_player_fighter", false)):
						continue
					var d_em: Vector2 = (en_m["pos"] as Vector2) - upos_sw
					if d_em.length() <= sw_rad:
						_try_interrupt_unit(en_m, 2)
						var is_pvp_sw: bool = _has_pvp_context() or bool(en_m.get("is_net_proxy", false))
						if not is_pvp_sw:
							_apply_stagger_damage(en_m, 65.0, u, false)
						_apply_damage(en_m, float(u.get("dmg", 80.0)) * (0.95 if is_pvp_sw else 1.15), u, not is_pvp_sw, "" if is_pvp_sw else "counter")
						_apply_cc(en_m, "stun", 0.45 if is_pvp_sw else 1.1)
						if not is_pvp_sw and d_em.length_squared() > 0.001:
							_start_slide(en_m, d_em.normalized(), 1.5, 0.22, u, false)
	if bool(u.get("was_mech_active", false)) and float(u.get("mech_active_t", 0.0)) <= 0.0:
		u["was_mech_active"] = false
		u["overdrive_active_t"] = 0.0
		if is_unit_player_controlled(u):
			_push_sfx("mech_door_close")

	# Fire Queued Dash-Cast ("พุ่งแล้วปล่อยสกิล") right as the dash finishes!
	var pdc = u.get("pending_dash_cast")
	if pdc != null and typeof(pdc) == TYPE_DICTIONARY and not (pdc as Dictionary).is_empty():
		if not bool(u.get("alive", false)) or float(u.get("stun_t", 0.0)) > 0.0:
			u.erase("pending_dash_cast")
		elif float(u.get("slide_t", 0.0)) <= 0.0:
			var dc: Dictionary = pdc as Dictionary
			u.erase("pending_dash_cast")
			var upos_dc: Vector2 = u["pos"] as Vector2
			var dc_dir: Vector2 = dc.get("dir", Vector2.RIGHT.rotated(float(u.get("facing", 0.0)))) as Vector2
			var dc_dist: float = float(dc.get("dist", 3.2))
			execute_fighter_skill(u, int(dc.get("slot", 0)), upos_dc + dc_dir * dc_dist, float(dc.get("charge_ratio", 0.0)))

	# Fire Buffered Skill for the currently player-controlled fighter!
	if is_unit_player_controlled(u) and int(u.get("buffered_skill", -1)) >= 0:
		u["buffered_t"] = maxf(0.0, float(u.get("buffered_t", 0.0)) - dt)
		var bs: int = int(u["buffered_skill"])
		var ucds: Array = u.get("skill_cds", [])
		if float(u["buffered_t"]) <= 0.0:
			u["buffered_skill"] = -1
		elif bs >= 0 and bs < ucds.size() and float(ucds[bs]) <= 0.0:
			u["buffered_skill"] = -1
			execute_fighter_skill(u, bs, u["buffered_aim"] as Vector2, float(u.get("buffered_charge_ratio", 0.0)))

	# Out-of-Combat Fast Regen (4s in PvE -> full in 6s; 10s in PvP to block 4s hit-and-run kite cheese!)
	var ooc_req: float = PVP_OOC_REGEN_DELAY if _has_pvp_context() else OOC_REGEN_DELAY
	if bool(u.get("alive", false)) and int(u["hp"]) < int(u["max_hp"]) and (sim_time - float(u.get("last_combat_t", -99.0))) >= ooc_req:
		var regen: float = (float(u["max_hp"]) / 6.0) * dt
		u["hp"] = mini(int(u["max_hp"]), int(u["hp"]) + maxi(1, int(round(regen))))

	# Fade Dash Afterimages for ALL real-player fighters!
	var imgs: Array = u.get("afterimages", [])
	for i in range(imgs.size() - 1, -1, -1):
		imgs[i]["alpha"] = float(imgs[i]["alpha"]) - dt * 2.6
		if float(imgs[i]["alpha"]) <= 0.02: imgs.remove_at(i)


func _drive_player_fighter_movement(u: Dictionary, dt: float, player_wasd: Vector2) -> void:
	if not bool(u.get("alive", false)) or float(u.get("stun_t", 0.0)) > 0.0 or float(u.get("stand_left", 0.0)) > 0.0 or float(u.get("slide_t", 0.0)) > 0.0:
		return
	var mv: Vector2 = Vector2.ZERO
	var via_move_target: bool = false
	if player_wasd.length_squared() > 0.01:
		mv = player_wasd.normalized(); u["move_target"] = Vector2(-1.0, -1.0); auto_attack_uid = -1; u["_move_stall_t"] = 0.0
	elif auto_attack_uid >= 0 and not bool(u.get("charging_slow", false)):
		var aa_tgt: Dictionary = {}
		for en in get_enemy_targets(u):
			if int(en["uid"]) == auto_attack_uid and bool(en["alive"]): aa_tgt = en; break
		if aa_tgt.is_empty(): auto_attack_uid = -1
		else:
			var diff_aa: Vector2 = (aa_tgt["pos"] as Vector2) - (u["pos"] as Vector2)
			if diff_aa.length() <= get_unit_eff_atk_range(u) + float(aa_tgt["radius"]) * 0.30:
				execute_fighter_normal_attack(u, aa_tgt["pos"] as Vector2)
			else: mv = diff_aa.normalized()
	elif (u.get("move_target", Vector2(-1.0, -1.0)) as Vector2).x >= 0.0:
		var diff_m: Vector2 = (u["move_target"] as Vector2) - (u["pos"] as Vector2)
		if diff_m.length() < 0.25: u["move_target"] = Vector2(-1.0, -1.0); u["_move_stall_t"] = 0.0
		else: mv = diff_m.normalized(); via_move_target = true
	if mv.length_squared() > 0.01:
		var pre_p: Vector2 = u["pos"] as Vector2
		var spd_m: float = get_unit_eff_move_spd(u)
		var hit_obs: bool = _move_with_collision(u, mv * spd_m * dt)
		if via_move_target:
			var moved_d: float = (u["pos"] as Vector2).distance_to(pre_p)
			if hit_obs and moved_d < spd_m * dt * 0.22:
				u["_move_stall_t"] = float(u.get("_move_stall_t", 0.0)) + dt
				if float(u["_move_stall_t"]) >= 0.35:
					u["move_target"] = Vector2(-1.0, -1.0); u["_move_stall_t"] = 0.0
			else:
				u["_move_stall_t"] = 0.0
		if not bool(u.get("charging_slow", false)):
			u["swing_lock_t"] = 0.0
			var want_f: float = mv.angle()
			u["facing"] = want_f
			u["visual_facing"] = lerp_angle(float(u.get("visual_facing", want_f)), want_f, minf(1.0, dt * 32.0))
		u["walk_phase"] = float(u["walk_phase"]) + dt * 6.4
		u["is_moving"] = true


func _step_tick_blue_units(dt: float, player_wasd: Vector2) -> void:
	# 1. Original Hero (Player-Controlled when player_unit_uid == 0, else runs Real-Player HumanBrain!)
	if float(hero["hitstop_t"]) > 0.0:
		hero["hitstop_t"] = maxf(0.0, float(hero["hitstop_t"]) - dt)
	else:
		_tick_unit_timers(hero, dt)
		_tick_player_fighter_timers(hero, dt)
		if server_human_input_mode:
			_drive_player_fighter_movement(hero, dt, hero.get("net_wasd", Vector2.ZERO) as Vector2)
		elif is_unit_player_controlled(hero):
			_drive_player_fighter_movement(hero, dt, player_wasd)
		elif control_mode == "monster_vs_ai" or control_mode == "ai_vs_ai" or player_unit_uid != 0:
			HumanBrain.tick_fighter(self, hero, dt)

	# 2. Blue Teammates / Party Allies (Player-Controlled if swapped to them, else Real-Player HumanBrain!)
	for al in party_allies:
		if not bool(al["alive"]): continue
		if float(al["hitstop_t"]) > 0.0:
			al["hitstop_t"] = maxf(0.0, float(al["hitstop_t"]) - dt); continue
		_tick_unit_timers(al, dt)
		if bool(al.get("is_player_fighter", false)):
			_tick_player_fighter_timers(al, dt)
		if server_human_input_mode and bool(al.get("is_player_fighter", false)):
			_drive_player_fighter_movement(al, dt, al.get("net_wasd", Vector2.ZERO) as Vector2)
		elif is_unit_player_controlled(al):
			_drive_player_fighter_movement(al, dt, player_wasd)
		elif float(al["slide_t"]) <= 0.0:
			_tick_party_ally_ai(al, dt)


func _step_tick_red_and_mob_units(dt: float, player_wasd: Vector2) -> void:
	# 3. Red Enemy Fighters & PvE Monsters (Supports Playing ANY Red GvG Fighter seamlessly!)
	var hpos_m_cull: Vector2 = get_player_unit()["pos"]
	var sleep_r_sq: float = 400.0 if road_sim.active else 576.0
	for m in monsters:
		if not bool(m["alive"]): continue
		var is_p_fighter_ctrl: bool = is_unit_player_controlled(m)
		var is_possessed_mob: bool = is_player_controlling_monster() and int(m["uid"]) == controlled_monster_uid
		if (not gvg_sim.active) and not is_possessed_mob and not is_p_fighter_ctrl and not bool(m.get("is_player_fighter", false)) and float(m.get("provoked_t", 0.0)) <= 0.0 and not bool(m.get("leashing", false)):
			if (m["pos"] as Vector2).distance_squared_to(hpos_m_cull) > sleep_r_sq:
				continue
		if float(m["hitstop_t"]) > 0.0:
			m["hitstop_t"] = maxf(0.0, float(m["hitstop_t"]) - dt); continue
		_tick_unit_timers(m, dt)
		if bool(m.get("is_player_fighter", false)):
			_tick_player_fighter_timers(m, dt)
		if server_human_input_mode and bool(m.get("is_player_fighter", false)):
			_drive_player_fighter_movement(m, dt, m.get("net_wasd", Vector2.ZERO) as Vector2)
		elif is_p_fighter_ctrl:
			_drive_player_fighter_movement(m, dt, player_wasd)
		elif is_possessed_mob and float(m["stun_t"]) <= 0.0 and float(m["casting_t"]) <= 0.0 and float(m["slide_t"]) <= 0.0:
			var mv_m: Vector2 = Vector2.ZERO
			if player_wasd.length_squared() > 0.01:
				mv_m = player_wasd.normalized(); m["move_target"] = Vector2(-1.0, -1.0); auto_attack_uid = -1
			elif auto_attack_uid == 0 and bool(hero["alive"]):
				var diff_mh: Vector2 = (hero["pos"] as Vector2) - (m["pos"] as Vector2)
				if diff_mh.length() <= float(m["atk_range"]) + float(hero["radius"]) * 0.45:
					trigger_monster_normal_attack(m, hero["pos"] as Vector2)
				else: mv_m = diff_mh.normalized()
			elif (m["move_target"] as Vector2).x >= 0.0:
				var diff_mm: Vector2 = (m["move_target"] as Vector2) - (m["pos"] as Vector2)
				if diff_mm.length() < 0.28: m["move_target"] = Vector2(-1.0, -1.0)
				else: mv_m = diff_mm.normalized()
			if mv_m.length_squared() > 0.01:
				var spd_mm: float = float(m["move_spd"]) * (0.60 if float(m["slow_t"]) > 0.0 else 1.0)
				_move_with_collision(m, mv_m * spd_mm * dt)
				m["facing"] = mv_m.angle(); m["walk_phase"] = float(m["walk_phase"]) + dt * 9.0; m["is_moving"] = true
		elif (control_mode != "sandbox_dual" or not is_possessed_mob) and float(m["slide_t"]) <= 0.0:
			_tick_monster_ai(m, dt)


func step(raw_dt: float, player_wasd: Vector2 = Vector2.ZERO) -> void:
	var dt: float = raw_dt * sim_speed
	if dt <= 0.0:
		return
	sim_time += dt
	screen_shake_mag = 0.0 # V25.5 Permanent No Screen Shake!
	# Tick Action Combat Juice timers (Combo Style Rank, Multi-Kill, Witch-Time Flash, Zoom Pulse, Dying Mobs!)
	if combo_timer > 0.0:
		combo_timer = maxf(0.0, combo_timer - dt)
		if combo_timer <= 0.0:
			combo_hits = 0
			combo_rank_tier = 0
	if combo_pop_t > 0.0:
		combo_pop_t = maxf(0.0, combo_pop_t - dt)
	if combo_rank_flash_t > 0.0:
		combo_rank_flash_t = maxf(0.0, combo_rank_flash_t - dt)
	if multi_kill_timer > 0.0:
		multi_kill_timer = maxf(0.0, multi_kill_timer - dt)
		if multi_kill_timer <= 0.0:
			multi_kill_count = 0
	if multi_kill_banner_t > 0.0:
		multi_kill_banner_t = maxf(0.0, multi_kill_banner_t - dt)
	if perfect_dodge_flash_t > 0.0:
		perfect_dodge_flash_t = maxf(0.0, perfect_dodge_flash_t - dt)
	if cam_zoom_pulse_t > 0.0:
		cam_zoom_pulse_t = maxf(0.0, cam_zoom_pulse_t - dt)
	for dmi in range(dying_mobs.size() - 1, -1, -1):
		var dm_e: Dictionary = dying_mobs[dmi]
		dm_e["life"] = float(dm_e["life"]) - dt
		dm_e["pos"] = (dm_e["pos"] as Vector2) + (dm_e["vel"] as Vector2) * dt
		dm_e["vel"] = (dm_e["vel"] as Vector2) * maxf(0.0, 1.0 - dt * 6.5)
		if float(dm_e["life"]) <= 0.0:
			dying_mobs.remove_at(dmi)
	# Rebuild O(1) Spatial Hash Grid ONCE per tick before combat queries!
	if spatial_grid != null:
		spatial_grid.rebuild_from_sim(self)
		_spatial_ready = true
		_spatial_unit_count = 1 + party_allies.size() + monsters.size()
	var any_mob_alive: bool = (_count_alive_monsters() > 0)
	if combat_started and bool(hero["alive"]) and any_mob_alive:
		fight_elapsed += dt

	roulette.tick(dt, gvg_sim.active and str(roulette.active_buff.get("id", "")) == "exp_surge")
	gvg_sim.tick(self, dt)
	road_sim.tick(self, dt)
	# Tick active Emerald Healing Zones (herbal_coat) — O(1) Spatial Query + 5-target cap + 3rd+ overlapping zone DR (0.35x)!
	var zone_stack_by_uid: Dictionary = {}
	for hi in range(heal_zones.size() - 1, -1, -1):
		var hz: Dictionary = heal_zones[hi]
		hz["life"] = float(hz["life"]) - dt
		hz["next_tick"] = float(hz["next_tick"]) - dt
		if not bool(hz.get("visual_only", false)) and float(hz["next_tick"]) <= 0.0:
			hz["next_tick"] = 0.95
			var h_own: Dictionary = hz["owner_ref"]
			var h_pos: Vector2 = hz["pos"] as Vector2
			var h_rad: float = float(hz["radius"])
			var h_rad2: float = h_rad * h_rad
			var healed_cnt: int = 0
			for al_z in get_ally_targets_in_radius(h_own, h_pos, h_rad + 0.5):
				if (al_z["pos"] as Vector2).distance_squared_to(h_pos) <= h_rad2:
					var al_uid: int = int(al_z["uid"])
					var z_cnt: int = int(zone_stack_by_uid.get(al_uid, 0))
					zone_stack_by_uid[al_uid] = z_cnt + 1
					var overlap_m: float = 0.35 if (_has_pvp_context() and z_cnt >= 2) else 1.0
					_apply_heal(h_own, al_z, float(al_z["max_hp"]) * float(hz["heal_pct_per_tick"]) * overlap_m, true, "💚")
					al_z["slow_t"] = 0.0
					healed_cnt += 1
					if _has_pvp_context() and healed_cnt >= 5:
						break
		if float(hz["life"]) <= 0.0:
			heal_zones.remove_at(hi)
	if telemetry != null and gvg_sim.active and gvg_sim.winner != "":
		telemetry.maybe_flush_gvg_match(self)

	# Snapshot previous-frame `charging_slow` ONCE before anyone ticks AI -> 100% eliminates Same-Frame Interrupt Bias!
	hero["prev_charging_slow"] = bool(hero.get("charging_slow", false))
	for al_sn in party_allies:
		al_sn["prev_charging_slow"] = bool(al_sn.get("charging_slow", false))
	for m_sn in monsters:
		if bool(m_sn.get("is_player_fighter", false)):
			m_sn["prev_charging_slow"] = bool(m_sn.get("charging_slow", false))

	# Alternate Blue-first vs Red-first tick order every frame -> 100% symmetric 50/50 PvP/GvG fairness!
	_tick_parity = (_tick_parity + 1) & 1
	if _tick_parity == 0:
		_step_tick_blue_units(dt, player_wasd)
		_step_tick_red_and_mob_units(dt, player_wasd)
	else:
		_step_tick_red_and_mob_units(dt, player_wasd)
		_step_tick_blue_units(dt, player_wasd)

	# Soft Unit Separation so mobs NEVER clump into 1 single overlapping blob!
	_apply_soft_unit_separation(dt)

	# 4. Synced Melee Pending Impacts
	for i in range(pending_attacks.size() - 1, -1, -1):
		pending_attacks[i]["delay"] = float(pending_attacks[i]["delay"]) - dt
		if float(pending_attacks[i]["delay"]) <= 0.0:
			var pa: Dictionary = pending_attacks[i]
			pending_attacks.remove_at(i)
			_resolve_pending_melee(pa)

	# 4B. Attached Mobile Skill Channels (cutlass_e 3-hit whirlwind, hammer_e 2-wave earthquake!)
	_tick_active_channels(dt)
	# 4C. Skyward Bullet Rain & Slow Rune Zones (rifle_e / plasma_cannon_e)
	_tick_rain_zones(dt)

	# 5. Real Flying Projectiles (Steam Bullets, Tide Staff Arcane Orbs, Harpoon Brass Hook, Cannonball — O(1) Spatial Query!)
	for i in range(projectiles.size() - 1, -1, -1):
		var pr: Dictionary = projectiles[i]
		var pkind: String = str(pr.get("kind", "bullet"))
		var step_d: float = float(pr["speed"]) * dt
		pr["pos"] = (pr["pos"] as Vector2) + (pr["dir"] as Vector2) * step_d
		pr["traveled"] = float(pr["traveled"]) + step_d
		var ppos: Vector2 = pr["pos"]
		var done: bool = float(pr["traveled"]) >= float(pr["max_dist"]) or ppos.x < ARENA_PAD or ppos.x > arena_w - ARENA_PAD or ppos.y < ARENA_PAD or ppos.y > arena_h - ARENA_PAD
		var owner_p: Dictionary = pr["owner_ref"] as Dictionary
		if pkind == "cannonball_proj":
			var hit_direct: bool = false
			if not done:
				var h_pad_cb: float = float(pr.get("hit_rad", 0.72))
				for tgt in get_enemy_targets_in_radius(owner_p, ppos, h_pad_cb + 1.2):
					if ppos.distance_to(tgt["pos"] as Vector2) <= float(tgt["radius"]) + h_pad_cb:
						hit_direct = true; break
			if hit_direct or done:
				# Explode Cannonball / Plasma Rocket in full AoE right on contact OR at max range!
				var exp_r: float = float(pr.get("explode_rad", 2.7))
				var cb_sid: String = str(pr.get("skill_id", "rifle_e"))
				var cb_vfx_col: Color = pr.get("col", Color(1.0, 0.52, 0.18)) as Color
				_push_skill_vfx({"kind": "shockwave", "from": ppos, "to": ppos, "radius": exp_r, "col": cb_vfx_col, "is_mech": (cb_sid == "plasma_cannon_e"), "life": 0.54, "max_life": 0.54})
				_push_sfx("explosion")
				_spawn_hit_sparks(ppos, pr["dir"] as Vector2, cb_vfx_col, 12, true)
				var cb_hits: int = 0
				for tgt in get_enemy_targets_in_radius(owner_p, ppos, exp_r + 1.2):
					if ppos.distance_to(tgt["pos"] as Vector2) <= exp_r + float(tgt["radius"]) * 0.72:
						var is_cr_cb: bool = rng.randf() <= float(pr["crit_c"])
						var raw_cb: float = float(pr["dmg"]) * _apply_same_skill_dr(tgt, cb_sid, owner_p) * (1.60 if is_cr_cb else 1.0)
						if bool(pr.get("interrupts", false)) and _try_interrupt_unit(tgt, int(pr.get("charge_stage", 0))):
							raw_cb *= 1.25
						var dealt_cb: float = _apply_damage(tgt, raw_cb, owner_p, is_cr_cb, str(pr.get("burst_prefix", "")))
						if dealt_cb > 0.0:
							_apply_cc(tgt, str(pr.get("cc", "stun")), float(pr.get("cc_sec", 1.0)))
						cb_hits += 1
						if gvg_sim.active and cb_hits >= _get_gvg_aoe_cap(str(pr.get("skill_id", ""))):
							break
				done = true
		elif not done:
			var hit_u: Dictionary = pr["hit_uids"]
			var h_pad: float = float(pr.get("hit_rad", 0.42))
			for tgt in get_enemy_targets_in_radius(owner_p, ppos, h_pad + 1.2):
				var tuid: int = int(tgt["uid"])
				if hit_u.has(tuid): continue
				if ppos.distance_to(tgt["pos"] as Vector2) <= float(tgt["radius"]) + h_pad:
					hit_u[tuid] = true
					var is_cr: bool = bool(pr["pre_crit"]) if pr.has("pre_crit") else (rng.randf() <= float(pr["crit_c"]))
					var o_ref_p: Dictionary = pr["owner_ref"] as Dictionary
					var p_sid: String = str(pr.get("skill_id", "harpoon_w")) if pkind == "hook" else ("auto_" + str(o_ref_p.get("weapon_id", "ranged")))
					var same_p_dr: float = _apply_same_skill_dr(tgt, p_sid, o_ref_p) if gvg_sim.active else 1.0
					var raw: float = float(pr["dmg"]) * same_p_dr * (1.65 if is_cr else 1.0)
					if bool(pr.get("interrupts", false)) and _try_interrupt_unit(tgt, int(pr.get("charge_stage", 0))):
						raw *= 1.25
					var p_pfx: String = str(pr.get("burst_prefix", "")) if pkind == "hook" else ("counter" if bool(pr.get("is_counter", false)) else ("คอมโบ3!" if (int(pr["step"]) == 3 and str(pr["owner_team"]) == "hero") else ""))
					var dealt_p: float = _apply_damage(tgt, raw, pr["owner_ref"] as Dictionary, is_cr, p_pfx)
					if dealt_p > 0.0:
						if is_cr:
							skill_vfx.append({"kind": "crit_burst", "from": tgt["pos"] as Vector2, "to": tgt["pos"] as Vector2, "radius": 1.15, "col": Color(1.0, 0.86, 0.22), "life": 0.24, "max_life": 0.24})
						elif pkind == "orb" and int(pr.get("step", 1)) == 3:
							skill_vfx.append({"kind": "staff_finisher", "from": tgt["pos"] as Vector2, "to": tgt["pos"] as Vector2, "radius": 1.25, "col": pr.get("col", Color(0.72, 0.44, 1.0)) as Color, "life": 0.30, "max_life": 0.30})
					if pkind == "hook" and dealt_p > 0.0:
						pr["snagged"] = true
						tgt["armor_break_t"] = maxf(float(tgt.get("armor_break_t", 0.0)), 3.5)
						var o_ref: Dictionary = pr["owner_ref"]
						if is_unit_player_controlled(o_ref):
							_push_sfx("scythe_q_pull")
						var o_pos: Vector2 = o_ref["pos"] as Vector2
						var hook_dir: Vector2 = ((tgt["pos"] as Vector2) - o_pos).normalized() if o_pos.distance_to(tgt["pos"] as Vector2) > 0.05 else Vector2.RIGHT
						var hook_m: bool = bool(pr.get("is_mech", float(o_ref.get("mech_active_t", 0.0)) > 0.0))
						var hook_mz: Dictionary = _get_weapon_muzzle({"pos": o_pos}, hook_dir, hook_m, "harpoon")
						_push_skill_vfx({
							"kind": "chain_pull", "owner_uid": int(o_ref.get("uid", -1)), "owner_ref": o_ref,
							"from": hook_mz["pos"] as Vector2, "to": tgt["pos"] as Vector2, "muzzle_y": float(hook_mz["y"]),
							"col": pr.get("col", Color(0.72, 0.38, 1.0)) as Color, "is_mech": hook_m, "hit_snag": true,
							"life": 0.44, "max_life": 0.44,
						})
						_apply_cc(tgt, str(pr.get("cc", "pull")), float(pr.get("cc_sec", 0.7)))
						var kb_dir: Vector2 = ((tgt["pos"] as Vector2) - o_pos).normalized()
						if kb_dir.length_squared() > 0.01:
							_apply_knockback(tgt, kb_dir, float(pr.get("kb", -3.6)), o_ref)
					if not bool(pr["pierce"]):
						done = true; break
		if done:
			if pkind == "hook" and not bool(pr.get("snagged", false)):
				# Even on a miss, visibly reel the real 3D Scythe back into the caster's hand on its chain!
				var o_ref_m: Dictionary = pr["owner_ref"] as Dictionary
				if bool(o_ref_m.get("alive", false)):
					var o_pos_m: Vector2 = o_ref_m["pos"] as Vector2
					var h_dir_m: Vector2 = (ppos - o_pos_m).normalized() if o_pos_m.distance_to(ppos) > 0.05 else (pr["dir"] as Vector2)
					var h_is_m: bool = bool(pr.get("is_mech", float(o_ref_m.get("mech_active_t", 0.0)) > 0.0))
					var h_mz_m: Dictionary = _get_weapon_muzzle({"pos": o_pos_m}, h_dir_m, h_is_m, "harpoon")
					_push_skill_vfx({
						"kind": "chain_pull", "owner_uid": int(o_ref_m.get("uid", -1)), "owner_ref": o_ref_m,
						"from": h_mz_m["pos"] as Vector2, "to": ppos, "muzzle_y": float(h_mz_m["y"]),
						"col": pr.get("col", Color(0.72, 0.38, 1.0)) as Color, "is_mech": h_is_m, "hit_snag": false,
						"life": 0.24, "max_life": 0.24,
					})
			projectiles.remove_at(i)

	# 6. Optional Weekly Boss Affix
	if combat_started and active_affix_idx >= 0 and active_affix_idx < MonsterReg.WEEKLY_BOSS_AFFIXES.size() and any_mob_alive and bool(hero["alive"]):
		_affix_timer -= dt
		if _affix_timer <= 0.0:
			_affix_timer = 7.5
			var aff: Dictionary = MonsterReg.WEEKLY_BOSS_AFFIXES[active_affix_idx]
			var aid: String = str(aff["id"])
			telegraphs.append({
				"owner_team": "monster", "owner_uid": -99, "owner_ref": monsters[0],
				"skill_id": "", "burst_prefix": "", "name_th": str(aff["name_th"]),
				"shape": "vortex" if aid == "vortex_pull" else "circle",
				"origin": hero["pos"] as Vector2, "target": hero["pos"] as Vector2, "dir": Vector2.RIGHT,
				"radius": 2.8, "range": 2.8, "arc_deg": 360.0,
				"dmg": 65.0, "cc": "pull" if aid == "vortex_pull" else "slow", "cc_sec": 1.2,
				"kb": -2.8 if aid == "vortex_pull" else 0.0,
				"elapsed": 0.0, "duration": 1.25, "grace_left": DODGER_GRACE_SEC, "resolved": false,
				"col": Color(0.92, 0.34, 1.0, 0.90),
			})

	# 7. Tick Albion Fill-Up Telegraphs (+80ms Favor-the-Dodger Grace — Safe against Interrupt/Kill Mutation!)
	var ready_tgs: Array[Dictionary] = []
	for i in range(telegraphs.size() - 1, -1, -1):
		var tg: Dictionary = telegraphs[i]
		tg["elapsed"] = float(tg["elapsed"]) + dt
		if float(tg.get("elapsed", 0.0)) >= float(tg.get("duration", 0.5)):
			var gl_t: float = float(tg.get("grace_left", 0.0)) - dt
			tg["grace_left"] = gl_t
			if gl_t <= 0.0 and not bool(tg.get("resolved", false)):
				tg["resolved"] = true
				ready_tgs.append(tg)
				telegraphs.remove_at(i)
	for r_tg in ready_tgs:
		_resolve_telegraph(r_tg)

	# 8. Tightened Loot Pickup (`1.65` Direct Walk, `3.20` Pet Swoop) + 1-Hold Slot Box + Auto-Buff Overflow!
	pet_state["bob"] = float(pet_state["bob"]) + dt * 3.8
	var hpos_l: Vector2 = hero["pos"]
	for i in range(loot_drops.size() - 1, -1, -1):
		loot_drops[i]["life"] = float(loot_drops[i].get("life", 20.0)) - dt
		loot_drops[i]["age"] = float(loot_drops[i].get("age", 1.0)) + dt
		if float(loot_drops[i]["life"]) <= 0.0:
			loot_drops.remove_at(i)
			continue
		var ld_d: Dictionary = loot_drops[i]
		# Let the item finish its 0.42s pop-out bounce so the player clearly sees its rarity beam!
		if float(ld_d.get("age", 1.0)) < 0.42:
			continue
		var lpos: Vector2 = ld_d["pos"]
		if bool(hero["alive"]) and hpos_l.distance_to(lpos) <= DropData.DIRECT_PICKUP_RADIUS:
			if _collect_loot_drop(ld_d):
				loot_drops.remove_at(i)

	# Natural Close-Shoulder Floating Pet (`~0.85` tiles from hero, gentle figure-8 drift, 100% independent facing!)
	var bob_t: float = float(pet_state["bob"])
	var drift_off := Vector2(cos(bob_t * 0.34) * 0.16, sin(bob_t * 0.68) * 0.11)
	var pet_goal: Vector2 = hpos_l + Vector2(-0.68, 0.46) + drift_off
	var pet_target_idx: int = -1
	var best_pd: float = DropData.PET_LOOT_RADIUS
	for i in range(loot_drops.size()):
		var ld_p: Dictionary = loot_drops[i]
		# V25.5 Polite Pet Delay (1.65s): let the player clearly read every dropped 2D item before the pet collects it!
		if float(ld_p.get("age", 1.0)) < DropData.PET_PICKUP_DELAY_SEC:
			continue
		var d_h: float = hpos_l.distance_to(ld_p["pos"] as Vector2)
		if d_h <= best_pd:
			best_pd = d_h
			pet_target_idx = i
	if pet_target_idx >= 0:
		var ld_t: Dictionary = loot_drops[pet_target_idx]
		pet_goal = ld_t["pos"] as Vector2
		if (pet_state["pos"] as Vector2).distance_to(pet_goal) < 0.65:
			if _collect_loot_drop(ld_t):
				loot_drops.remove_at(pet_target_idx)
	var cur_pet_p: Vector2 = pet_state["pos"] as Vector2
	var cur_pet_v: Vector2 = pet_state.get("vel", Vector2.ZERO) as Vector2
	var to_goal: Vector2 = pet_goal - cur_pet_p
	var dist_g: float = to_goal.length()
	var max_pspd: float = DropData.PET_SWOOP_SPEED if pet_target_idx >= 0 else maxf(4.2, minf(DropData.PET_SWOOP_SPEED, dist_g * 3.8))
	var des_vel: Vector2 = (to_goal / dist_g) * minf(max_pspd, dist_g * 5.2) if dist_g > 0.02 else Vector2.ZERO
	cur_pet_v = cur_pet_v.lerp(des_vel, minf(1.0, dt * (7.5 if pet_target_idx >= 0 else 4.8)))
	cur_pet_p += cur_pet_v * dt
	# Soft safety leash if hero teleports far away
	if cur_pet_p.distance_to(hpos_l) > 9.0:
		cur_pet_p = hpos_l + Vector2(-0.72, 0.48)
		cur_pet_v = Vector2.ZERO
	pet_state["pos"] = cur_pet_p
	pet_state["vel"] = cur_pet_v

	# Independent Natural Flight Steering & Idle Look-Around (NEVER snaps to hero rotation!)
	var cur_pf: float = float(pet_state.get("facing", 0.65))
	var spd_p: float = cur_pet_v.length()
	var target_pf: float = cur_pf
	var turn_rate: float = 2.0
	if spd_p > 0.42:
		target_pf = cur_pet_v.angle()
		turn_rate = 5.4
	else:
		var lt: float = float(pet_state.get("look_t", 1.8)) - dt
		if lt <= 0.0:
			pet_state["look_ang"] = rng.randf_range(-PI, PI)
			lt = rng.randf_range(2.2, 4.4)
		pet_state["look_t"] = lt
		target_pf = float(pet_state.get("look_ang", cur_pf))
		turn_rate = 1.65
	var ang_delta: float = wrapf(target_pf - cur_pf, -PI, PI)
	var next_pf: float = cur_pf + ang_delta * minf(1.0, dt * turn_rate)
	pet_state["facing"] = next_pf
	var target_bank: float = clampf(-ang_delta * 0.42, -0.34, 0.34) if spd_p > 0.42 else sin(bob_t * 0.55) * 0.06
	var target_pitch: float = clampf(spd_p * 0.042, 0.0, 0.28)
	pet_state["bank"] = lerpf(float(pet_state.get("bank", 0.0)), target_bank, minf(1.0, dt * 6.0))
	pet_state["pitch"] = lerpf(float(pet_state.get("pitch", 0.0)), target_pitch, minf(1.0, dt * 6.0))

	# 9. Fade FX, Skill VFX, Hit Sparks, Death Dissolve & Damage Numbers
	for arr in [slash_fx, skill_vfx, death_fx]:
		for i in range(arr.size() - 1, -1, -1):
			arr[i]["life"] = float(arr[i]["life"]) - dt
			if float(arr[i]["life"]) <= 0.0: arr.remove_at(i)
	for i in range(hit_sparks.size() - 1, -1, -1):
		var sp: Dictionary = hit_sparks[i]
		sp["life"] = float(sp["life"]) - dt
		sp["pos"] = (sp["pos"] as Vector2) + (sp["vel"] as Vector2) * dt
		sp["vel"] = (sp["vel"] as Vector2) * (1.0 - minf(0.9, dt * 4.5))
		if float(sp["life"]) <= 0.0: hit_sparks.remove_at(i)
	for i in range(pending_visual_hits.size() - 1, -1, -1):
		var vh: Dictionary = pending_visual_hits[i]
		vh["t"] = float(vh["t"]) - dt
		if float(vh["t"]) <= 0.0:
			var v_tgt: Dictionary = vh.get("target", {}) as Dictionary
			var v_pos: Vector2 = (v_tgt["pos"] as Vector2) if (not v_tgt.is_empty() and v_tgt.has("pos")) else (vh["pos"] as Vector2)
			var v_uid: int = int(vh["t_uid"])
			var v_step: int = int(vh["step"])
			_spawn_dmg_num(v_pos, str(int(vh["val"])), Color.WHITE, false, false, "multi_sub", v_step, v_uid)
			_spawn_dmg_num(v_pos, str(int(vh["run_sum"])), Color(1.0, 0.96, 0.16), false, false, "total", v_step, v_uid)
			pending_visual_hits.remove_at(i)
	for i in range(damage_numbers.size() - 1, -1, -1):
		var dn: Dictionary = damage_numbers[i]
		dn["life"] = float(dn["life"]) - dt
		if float(dn.get("pump_t", 0.0)) > 0.0:
			dn["pump_t"] = maxf(0.0, float(dn["pump_t"]) - dt)
		if float(dn["life"]) <= 0.0: damage_numbers.remove_at(i)
	for i in range(buff_orbs.size() - 1, -1, -1):
		var ob: Dictionary = buff_orbs[i]
		ob["t"] = float(ob["t"]) + dt
		if float(ob["t"]) >= float(ob["dur"]):
			var oc: Color = ob.get("col", Color(1.0, 0.84, 0.24)) as Color
			var hp_o: Vector2 = hero["pos"] as Vector2
			if str(ob.get("kind", "")) == "lifesteal_heal":
				var h_amt: int = int(ob.get("heal_amt", 0))
				if h_amt > 0:
					_spawn_dmg_num(hp_o, "+%d" % h_amt, Color(0.30, 0.98, 0.48), false, false, "heal")
				_spawn_hit_sparks(hp_o, Vector2.UP, Color(0.32, 1.0, 0.56), 5, false)
			elif str(ob.get("kind", "")) == "soul_orb":
				var m_add: float = float(ob.get("mech_gain", 4.8))
				if float(hero.get("mech_active_t", 0.0)) <= 0.0:
					add_mech_gauge(hero, m_add)
				_push_sfx("soul_orb")
				_spawn_hit_sparks(hp_o, Vector2.UP, oc, 6, false)
			else:
				var is_l2: bool = bool(ob.get("is_lv2", false))
				skill_vfx.append({"kind": "buff_absorb", "pos": hp_o, "radius": 2.05 if is_l2 else 1.55, "col": oc, "life": 0.42, "max_life": 0.42})
				_spawn_hit_sparks(hp_o, Vector2.UP, oc, 12 if is_l2 else 8, is_l2)
			buff_orbs.remove_at(i)


func _collect_loot_drop(ld: Dictionary) -> bool:
	var kind: String = str(ld.get("kind", "material"))
	var lpos: Vector2 = ld["pos"]
	if kind == "slot_box_jackpot":
		return road_sim.try_pickup_jackpot_orb(self, lpos)
	if kind == "slot_box":
		var bid_orb: String = str(ld.get("buff_id", ""))
		return road_sim.try_pickup_slot_box(self, lpos, "" if bid_orb == "buff_slot_box" else bid_orb)
	if kind == "auto_buff":
		road_sim.apply_auto_buff_box(self, str(ld["buff_id"]), lpos)
		return true
	if kind == "silver":
		var sv: int = int(ld.get("silver", 0))
		craft_sim.silver += sv
		if sv > 0:
			_spawn_dmg_num(lpos, "%d" % sv, Color(1.0, 0.90, 0.20), false, false, "gold")
			loot_notifications.append({"kind": "gold", "icon_id": "", "name_th": "เหรียญทอง", "qty": sv, "col": Color(1.0, 0.88, 0.24)})
		return true
	var mid: String = str(ld.get("mat_id", ""))
	var qty: int = int(ld.get("qty", 1))
	var sv2: int = int(ld.get("silver", 0))
	if EquipReg.MATS.has(mid):
		craft_sim.add_loot_drop(mid, qty, sv2)
		loot_notifications.append({
			"kind": "item", "icon_id": mid,
			"name_th": str(EquipReg.MATS[mid]["name_th"]),
			"qty": qty, "col": ld.get("col", Color(0.96, 0.88, 0.42)) as Color,
		})
		if sv2 > 0:
			_spawn_dmg_num(lpos, "%d" % sv2, Color(1.0, 0.90, 0.20), false, false, "gold")
			loot_notifications.append({"kind": "gold", "icon_id": "", "name_th": "เหรียญทอง", "qty": sv2, "col": Color(1.0, 0.88, 0.24)})
	elif sv2 > 0:
		craft_sim.silver += sv2
		_spawn_dmg_num(lpos, "%d" % sv2, Color(1.0, 0.90, 0.20), false, false, "gold")
		loot_notifications.append({"kind": "gold", "icon_id": "", "name_th": "เหรียญทอง", "qty": sv2, "col": Color(1.0, 0.88, 0.24)})
	return true


func run_quick_balance_sim(rounds: int = 10) -> Dictionary:
	var hero_wins: int = 0; var mob_wins: int = 0; var draws: int = 0
	var sum_ttk: float = 0.0; var sum_dps: float = 0.0; var sum_dodges: int = 0
	var w_item: Dictionary = craft_sim.equipped["weapon"]
	var h_item: Dictionary = craft_sim.equipped["head"]
	var c_item: Dictionary = craft_sim.equipped["chest"]
	var b_item: Dictionary = craft_sim.equipped["boots"]
	var p_item: Dictionary = craft_sim.equipped["pet"]
	var ally_weapons: Array[String] = []
	for al in party_allies:
		ally_weapons.append(str(al["weapon_id"]))

	for r_i in range(rounds):
		var sim = get_script().new()
		sim.rng.seed = 9000 + r_i * 77
		sim.craft_sim.equipped["weapon"] = w_item.duplicate(true)
		sim.craft_sim.equipped["head"] = h_item.duplicate(true)
		sim.craft_sim.equipped["chest"] = c_item.duplicate(true)
		sim.craft_sim.equipped["boots"] = b_item.duplicate(true)
		sim.craft_sim.equipped["pet"] = p_item.duplicate(true)
		sim.control_mode = "ai_vs_ai"
		sim.active_affix_idx = active_affix_idx
		sim.load_room(current_room_id, selected_duel_monster_id)
		for aw in ally_weapons:
			sim.spawn_party_ally(aw)
		if sim.monsters.is_empty():
			sim.spawn_mob_wave("lv13_34", 6)
		sim.combat_started = true
		for _st in range(1200):
			sim.step(0.05)
			if not bool(sim.hero["alive"]) or sim._count_alive_monsters() == 0:
				break
		if bool(sim.hero["alive"]) and sim._count_alive_monsters() == 0: hero_wins += 1
		elif not bool(sim.hero["alive"]): mob_wins += 1
		else: draws += 1
		sum_ttk += maxf(0.1, sim.fight_elapsed)
		sum_dps += sim.total_hero_dmg / maxf(0.5, sim.fight_elapsed)
		sum_dodges += sim.total_dodges

	var wr: float = float(hero_wins) * 100.0 / float(maxi(1, rounds))
	var avg_ttk: float = sum_ttk / float(maxi(1, rounds))
	var avg_dps: float = sum_dps / float(maxi(1, rounds))
	var avg_dodge: float = float(sum_dodges) / float(maxi(1, rounds))
	var target_label: String = str(monsters[0]["name_th"]) if monsters.size() == 1 else ("%d ตัว (%s)" % [monsters.size(), current_room_id])
	return {
		"rounds": rounds, "hero_wins": hero_wins, "mob_wins": mob_wins, "draws": draws,
		"win_rate": wr, "avg_ttk": avg_ttk, "avg_dps": avg_dps, "avg_dodges": avg_dodge,
		"summary_th": "📊 ผลจำลอง AI vs AI (%d รอบ): %s (ปาร์ตี้ %d คน) vs %s\n• ฝั่งฮีโร่ชนะ: %d/%d รอบ (%.0f%%) | มอนชนะ: %d | เสมอ: %d\n• เวลาจบไฟต์เฉลี่ย: %.1f วิ | ดาเมจ/วิ เฉลี่ย: %.0f | หลบวงแดงสำเร็จ: %.1f ครั้ง/รอบ" % [
			rounds, EquipReg.format_item_name(w_item), 1 + ally_weapons.size(), target_label,
			hero_wins, rounds, wr, mob_wins, draws, avg_ttk, avg_dps, avg_dodge
		],
	}
