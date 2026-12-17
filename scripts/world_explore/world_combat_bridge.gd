class_name WorldCombatBridge
extends RefCounted
## IRON CRYPT — Modular 1:1 CombatSim <-> Open-World 3D Bridge (Phase 2.1 Vertical Slice)
## Wires the FULL CombatSim engine (5 weapons, skills, dash, mech transform, 3D Anime VFX,
## 3D flying projectiles, telegraphs, damage numbers, combat SFX & Bottom 7-Slot Action Bar)
## seamlessly into WorldChunkData's 0m -> 4m -> 8m Open World Map!

const ChunkData := preload("res://scripts/world_explore/world_chunk_data.gd")
const PerfProfile := preload("res://scripts/world_explore/world_perf_profile.gd")
const CombatSimScript := preload("res://scripts/sim/combat_sim.gd")
const EquipReg := preload("res://scripts/data/equipment_registry.gd")
const SharedProfile := preload("res://scripts/data/shared_hero_profile.gd")
const MasteryData := preload("res://scripts/data/equipment_mastery_data.gd")
const MechReg := preload("res://scripts/data/mech_registry.gd")
const AnimeSkillVfx3DScript := preload("res://scripts/view_3d/anime_skill_vfx_3d.gd")
const AnimeVfx := preload("res://scripts/view_3d/anime_vfx_drawer.gd")
const Overlay := preload("res://scripts/view_3d/gothic_combat_overlay.gd")
const RouletteBuff := preload("res://scripts/sim/roulette_buff_sim.gd")
const AudioMgrScript := preload("res://scripts/audio/gothic_audio_manager.gd")
const SkillIcons := preload("res://scripts/ui/skill_icon_atlas.gd")
const RigLoader := preload("res://scripts/systems/gothic_rig_loader.gd")
const GvgClassHud := preload("res://scripts/ui/gvg_class_hud.gd")
const QuestReg := preload("res://scripts/data/quest_registry.gd")
const RuneTheme := preload("res://scripts/ui/rune_ui_theme.gd")

const ENTITY_SCALE: float = 0.45
const SAVE_PATH: String = "user://world_explore_save.json"
const CAMP_SAFE_RECT := Rect2(-7.5, 4.2, 27.5, 8.2) # Covers Campfire Outpost + Wooden Harbor Pier (100% Monster-Free Safe Sanctuary!)
const PVP_MODE_NAMES: Array[String] = ["ปิด (PvE)", "1v1", "5v5", "20v20"]
const PVP_MODE_SIZES: Array[int] = [0, 1, 5, 20]
const PVP_WEAPONS: Array[String] = ["cutlass", "brass_hammer", "harpoon", "steam_rifle", "tide_staff"]
const PVP_ROLE_TH: Dictionary = {
	"cutlass": "นักดาบ", "brass_hammer": "แทงก์ค้อน", "harpoon": "มือเคียว",
	"steam_rifle": "มือปืน", "tide_staff": "หมอเวท",
}

# 38 Well-Spaced MMORPG Monsters across ALL 6 Open-World Zones (Lv.1-20, x0.35 Unified Power Scale + Anti-Swarm Passive/Aggro!)
const WORLD_MONSTER_SPAWNS: Array[Dictionary] = [
	# 1. East Sunlit Glade (Lv.1-5 Beginner Zone) — 7 PASSIVE Mobs (never swarm first; tougher 1v1 duels!)
	{"id": "leaf_slime",            "pos": Vector2(10.2, -11.4), "lv": 1,  "hp": 195,  "aggro": 4.2,  "leash": 10.5, "passive": true,  "respawn": 7.5,  "scale": 1.00},
	{"id": "leaf_slime",            "pos": Vector2(14.8, -10.6), "lv": 2,  "hp": 225,  "aggro": 4.2,  "leash": 10.5, "passive": true,  "respawn": 7.5,  "scale": 1.02},
	{"id": "leaf_slime",            "pos": Vector2(18.8, -11.2), "lv": 2,  "hp": 235,  "aggro": 4.2,  "leash": 10.5, "passive": true,  "respawn": 7.5,  "scale": 1.03},
	{"id": "forest_mushnub",        "pos": Vector2(12.2, -14.8), "lv": 3,  "hp": 285,  "aggro": 4.5,  "leash": 10.8, "passive": true,  "respawn": 8.0,  "scale": 1.02},
	{"id": "forest_mushnub",        "pos": Vector2(16.8, -14.4), "lv": 3,  "hp": 300,  "aggro": 4.5,  "leash": 10.8, "passive": true,  "respawn": 8.0,  "scale": 1.04},
	{"id": "marsh_spirit_frog",     "pos": Vector2(11.4, -18.0), "lv": 4,  "hp": 355,  "aggro": 4.8,  "leash": 11.0, "passive": true,  "respawn": 8.5,  "scale": 1.04},
	{"id": "marsh_spirit_frog",     "pos": Vector2(17.6, -17.8), "lv": 5,  "hp": 405,  "aggro": 4.8,  "leash": 11.0, "passive": true,  "respawn": 8.5,  "scale": 1.06},
	# 2. North Bonsai Bamboo Glade (Lv.4-7) — 6 Mobs (Passive Bulls Lv.4-5 + Aggressive Lv.6-7 Mantis/Bulls!)
	{"id": "tusk_boar",             "pos": Vector2(-4.8, -13.6), "lv": 4,  "hp": 380,  "aggro": 4.6,  "leash": 11.0, "passive": true,  "respawn": 8.5,  "scale": 1.04},
	{"id": "tusk_boar",             "pos": Vector2( 0.8, -12.4), "lv": 5,  "hp": 430,  "aggro": 4.6,  "leash": 11.0, "passive": true,  "respawn": 8.5,  "scale": 1.05},
	{"id": "tusk_boar",             "pos": Vector2(-5.4, -17.6), "lv": 6,  "hp": 480,  "aggro": 4.8,  "leash": 11.2, "passive": false, "respawn": 9.0,  "scale": 1.06},
	{"id": "tusk_boar",             "pos": Vector2( 4.6, -16.2), "lv": 6,  "hp": 495,  "aggro": 4.8,  "leash": 11.2, "passive": false, "respawn": 9.0,  "scale": 1.06},
	{"id": "blade_mantis",          "pos": Vector2(-0.6, -17.8), "lv": 7,  "hp": 520,  "aggro": 5.2,  "leash": 11.5, "passive": false, "respawn": 9.5,  "scale": 1.04},
	{"id": "blade_mantis",          "pos": Vector2( 3.2, -14.2), "lv": 7,  "hp": 540,  "aggro": 5.0,  "leash": 11.2, "passive": false, "respawn": 9.5,  "scale": 1.05},
	# 3. SW Emerald Lagoon Cove (Lv.5-8) — 6 Mobs (Coastal Battle Cove, tuned aggro so pulls engage 2-3 instead of 5!)
	{"id": "marsh_spirit_frog",     "pos": Vector2(-15.2, 13.4), "lv": 5,  "hp": 410,  "aggro": 4.4,  "leash": 11.0, "passive": true,  "respawn": 8.5,  "scale": 1.04},
	{"id": "marsh_spirit_frog",     "pos": Vector2(-10.8, 13.8), "lv": 6,  "hp": 465,  "aggro": 4.4,  "leash": 11.2, "passive": false, "respawn": 9.0,  "scale": 1.05},
	{"id": "marsh_spirit_frog",     "pos": Vector2(-14.6, 17.2), "lv": 6,  "hp": 475,  "aggro": 4.4,  "leash": 11.2, "passive": false, "respawn": 9.0,  "scale": 1.05},
	{"id": "orchard_monkey_raider", "pos": Vector2( -9.2, 16.8), "lv": 7,  "hp": 565,  "aggro": 4.6,  "leash": 11.5, "passive": false, "respawn": 9.5,  "scale": 1.06},
	{"id": "orchard_monkey_raider", "pos": Vector2(-12.6, 19.4), "lv": 8,  "hp": 635,  "aggro": 4.6,  "leash": 11.5, "passive": false, "respawn": 9.5,  "scale": 1.07},
	{"id": "orchard_monkey_raider", "pos": Vector2( -7.2, 19.0), "lv": 8,  "hp": 650,  "aggro": 4.6,  "leash": 11.5, "passive": false, "respawn": 10.0, "scale": 1.07},
	# 4. Dark Jungle Temple Courtyard (Lv.8-12) — 6 Mobs (Tuned aggro to avoid 6-mob instant dogpiles!)
	{"id": "bamboo_spear_spirit",   "pos": Vector2( -8.0, -12.6), "lv": 8, "hp": 660,  "aggro": 4.5,  "leash": 11.5, "passive": false, "respawn": 9.5,  "scale": 1.06},
	{"id": "bamboo_spear_spirit",   "pos": Vector2(-11.2,  -6.0), "lv": 8, "hp": 675,  "aggro": 4.5,  "leash": 11.5, "passive": false, "respawn": 9.5,  "scale": 1.06},
	{"id": "bamboo_spear_spirit",   "pos": Vector2(-15.0,  -6.4), "lv": 9, "hp": 740,  "aggro": 4.6,  "leash": 11.5, "passive": false, "respawn": 9.5,  "scale": 1.08},
	{"id": "emerald_hornet",        "pos": Vector2(-12.4, -12.0), "lv": 10,"hp": 760,  "aggro": 4.8,  "leash": 12.0, "passive": false, "respawn": 10.5, "scale": 1.06},
	{"id": "emerald_hornet",        "pos": Vector2(-16.8,  -8.4), "lv": 11,"hp": 825,  "aggro": 4.8,  "leash": 12.0, "passive": false, "respawn": 10.5, "scale": 1.08},
	{"id": "banyan_root_knight",    "pos": Vector2(-14.6, -10.2), "lv": 12,"hp": 1080, "aggro": 5.0,  "leash": 12.0, "passive": false, "respawn": 13.0, "scale": 1.15},
	# 5. Cascade Valley & Tier 1 Mountain Plaza (Lv.9-15) — 7 Mobs (#28 cleanly east of Valley Bridge deck!)
	{"id": "orchard_monkey_raider", "pos": Vector2(28.4, -10.4), "lv": 9,  "hp": 740,  "aggro": 4.8,  "leash": 11.5, "passive": false, "respawn": 9.5,  "scale": 1.06},
	{"id": "bamboo_spear_spirit",   "pos": Vector2(31.2,  -6.0), "lv": 10, "hp": 820,  "aggro": 4.8,  "leash": 11.5, "passive": false, "respawn": 9.5,  "scale": 1.08},
	{"id": "orchard_monkey_raider", "pos": Vector2(43.2,  -8.2), "lv": 11, "hp": 860,  "aggro": 4.8,  "leash": 11.5, "passive": false, "respawn": 10.0, "scale": 1.08},
	{"id": "emerald_hornet",        "pos": Vector2(46.2,  -5.4), "lv": 12, "hp": 900,  "aggro": 4.8,  "leash": 12.0, "passive": false, "respawn": 10.0, "scale": 1.08},
	{"id": "moss_shield_bear",      "pos": Vector2(61.2,  -7.8), "lv": 14, "hp": 1220, "aggro": 4.8,  "leash": 12.0, "passive": false, "respawn": 11.5, "scale": 1.14},
	{"id": "moss_shield_bear",      "pos": Vector2(66.2,  -5.8), "lv": 14, "hp": 1290, "aggro": 4.8,  "leash": 12.0, "passive": false, "respawn": 11.5, "scale": 1.15},
	{"id": "banyan_root_knight",    "pos": Vector2(69.8,  -8.2), "lv": 15, "hp": 1380, "aggro": 5.0,  "leash": 12.2, "passive": false, "respawn": 12.0, "scale": 1.16},
	# 6. Tier 2 Ancient Cavern Forecourt (Lv.16-20) — 6 Mobs (Tuned aggro so summit pulls are fair 2-3 fights!)
	{"id": "lantern_ghoul_wisp",    "pos": Vector2(63.6, -22.6), "lv": 17, "hp": 1360, "aggro": 4.6,  "leash": 12.5, "passive": false, "respawn": 11.5, "scale": 1.08},
	{"id": "lantern_ghoul_wisp",    "pos": Vector2(66.8, -23.4), "lv": 17, "hp": 1420, "aggro": 4.6,  "leash": 12.5, "passive": false, "respawn": 11.5, "scale": 1.08},
	{"id": "mist_weretiger",        "pos": Vector2(73.0, -20.6), "lv": 18, "hp": 1540, "aggro": 4.8,  "leash": 12.5, "passive": false, "respawn": 12.0, "scale": 1.12},
	{"id": "mist_weretiger",        "pos": Vector2(70.4, -18.4), "lv": 18, "hp": 1600, "aggro": 4.8,  "leash": 12.5, "passive": false, "respawn": 12.0, "scale": 1.12},
	{"id": "banyan_root_knight",    "pos": Vector2(66.4, -18.8), "lv": 19, "hp": 1720, "aggro": 4.8,  "leash": 12.5, "passive": false, "respawn": 12.5, "scale": 1.16},
	{"id": "bone_pirate_captain",   "pos": Vector2(69.4, -21.6), "lv": 20, "hp": 2550, "aggro": 5.0,  "leash": 13.0, "passive": false, "respawn": 18.0, "scale": 1.24},
]

const CLASS_LOADOUTS: Array[Dictionary] = [
	{"key": "1", "short": "ดาบคู่", "wid": "cutlass",      "hid": "ghost_hood",     "cid": "pirate_coat",     "bid": "captain_boots",      "mid": "blade_bot",      "pet": "clockwork_parrot", "col": Color(0.96, 0.28, 0.36), "q_lbl": "ฟันพุ่ง", "e_lbl": "พายุหมุน", "c_lbl": "ดูดเลือด", "b_lbl": "พุ่งเงา"},
	{"key": "2", "short": "ค้อน",   "wid": "brass_hammer", "hid": "ironclad_helm",  "cid": "bastion_cuirass", "bid": "iron_anchor_boots",  "mid": "clanker",        "pet": "mini_naga",        "col": Color(1.00, 0.80, 0.24), "q_lbl": "ทุบเกราะ", "e_lbl": "ธรณีไหว", "c_lbl": "โล่ปราการ", "b_lbl": "ปักหลัก"},
	{"key": "3", "short": "เคียว",  "wid": "harpoon",      "hid": "captain_hat",    "cid": "brass_plate",     "bid": "wave_boots",         "mid": "shotgun_bot",    "pet": "clockwork_parrot", "col": Color(0.72, 0.40, 1.00), "q_lbl": "เกี่ยวโซ่", "e_lbl": "ผนึกสุสาน", "c_lbl": "โล่สะท้อน", "b_lbl": "พุ่งฮีล"},
	{"key": "4", "short": "ปืนยาว", "wid": "steam_rifle",  "hid": "steam_goggles",  "cid": "talisman_robe",   "bid": "gear_boots",         "mid": "plasma_trooper", "pet": "clockwork_parrot", "col": Color(0.24, 0.88, 1.00), "q_lbl": "ยิงทะลุ", "e_lbl": "ระเบิดช้า", "c_lbl": "คลั่งรูน", "b_lbl": "พุ่งหมอก"},
	{"key": "5", "short": "คทา",    "wid": "tide_staff",   "hid": "medic_tricorne", "cid": "herbal_coat",     "bid": "medic_stride_boots", "mid": "arcane_orb",     "pet": "ghost_lantern",    "col": Color(0.26, 0.94, 0.56), "q_lbl": "วังวนดูด", "e_lbl": "ฟ้าผ่ารูน", "c_lbl": "วงฮีลหมู่", "b_lbl": "วิ่งฮีล"},
]

var sim = null # CombatSim
var skill_vfx_3d: Node3D = null # AnimeSkillVfx3D
var combat_audio = null # GothicAudioManager
var active_class_idx: int = 3 # Default: 4 = Steam Rifle Marksman
var hero_name: String = SharedProfile.DEFAULT_HERO_NAME
var hero_lv: int = 1
var hero_exp: int = 0
var hero_gold: int = 0
var weapon_plus: int = 0
var armor_plus: int = 0
var equipped_gear: Dictionary = {
	"weapon": "steam_rifle", "head": "steam_goggles", "chest": "talisman_robe", "boots": "gear_boots", "pet": "clockwork_parrot",
}
var materials: Dictionary = {
	"emerald_wood": 0, "steam_crystal": 0, "gold_scale": 0, "moon_talisman": 0, "weapon_stone": 0, "armor_stone": 0,
}
var _has_saved_custom_gear: bool = false
var _loaded_ro_stats: Dictionary = {}
const MAX_FORGE_PLUS: int = 10
const FORGE_COSTS: Array[int] = [100, 160, 240, 340, 460, 600, 760, 940, 1150, 1400]
var kills_total: int = 0
var exp_total: int = 0
var quest_stage: int = 0 # Legacy mirror (0..3) synced from story_chapter
var quest_east_kills: int = 0 # Legacy mirror
var story_chapter: int = 0 # 0..5 = Main Story Chapters 1..6, 6 = Story Complete
var story_state: String = "available" # available | active | turnin | completed
var quest_progress: Dictionary = {} # objective key -> int count
var bounty_active: bool = false
var bounty_idx: int = 0
var bounty_progress: int = 0
var bounty_done_count: int = 0
var _quest_sync_t: float = 0.0
var _on_quest_nav_cb: Callable = Callable()
var _hero_revive_t: float = 0.0
var _time_acc: float = 0.0
var _hud_sync_acc: float = 0.0
var _ov_redraw_acc: float = 0.0
var _quality_tier: int = PerfProfile.Tier.HIGH
var _last_class_swap_t: float = -10.0
var armory_npc_unlocked: bool = false
var armory_npc_pos: Vector2 = Vector2(1.4, 9.3)
var hero_gender: String = "m" # "m" = Male | "f" = Female (synced with 3D Hero rig & Starter Wizard!)
var starter_chosen: bool = false
var unlocked_gear: Dictionary = {
	"weapon": ["steam_rifle"],
	"head": ["steam_goggles"],
	"chest": ["talisman_robe"],
	"boots": ["gear_boots"],
	"pet": ["clockwork_parrot"],
}
var _bgm_mode: String = ""
var _spawn_rng := RandomNumberGenerator.new()

# 3D Ground Loot Drops (Gold Coins & Boss Rune Crystals — pooled MeshInstance3D!)
var _loot_root: Node3D = null
var _loot_drops: Array[Dictionary] = []
var _loot_pool: Array[MeshInstance3D] = []
var _loot_beam_pool: Array[MeshInstance3D] = []
var _coin_mesh: CylinderMesh = null
var _rune_mesh: SphereMesh = null
var _beam_mesh: CylinderMesh = null
var _gold_crown_mesh: SphereMesh = null
var _combo_panel: PanelContainer = null
var _combo_rank_lbl: Label = null
var _combo_hits_lbl: Label = null
var _combo_title_lbl: Label = null
var _combo_bar_fill: ColorRect = null
var _quest_panel: PanelContainer = null
var _quest_title_lbl: Label = null
var _quest_desc_lbl: Label = null
var _quest_prog_bg: ColorRect = null
var _quest_prog_fill: ColorRect = null
var _quest_nav_btn: Button = null
var _mob_quest_pill: Button = null
var _mob_quest_card: PanelContainer = null
var _mob_quest_title_lbl: Label = null
var _mob_quest_desc_lbl: Label = null
var _mob_quest_prog_fill: ColorRect = null
var _mob_quest_nav_btn: Button = null
var _mob_quest_expanded: bool = false
var _mob_mm_bottom_y: float = 122.0
var _last_quest_hud_sig: String = ""
var _last_mob_pill_sig: String = ""
var _exp_fill: ColorRect = null
var _lv_lbl: Label = null
var _slots_panel: Panel = null
var _top_hb: HBoxContainer = null
var _hp_bg: Panel = null
var _mg_bg: Panel = null
var _kb_p: Panel = null
var _mob_status_panel: PanelContainer = null
var _mob_hp_fill: ColorRect = null
var _mob_sh_fill: ColorRect = null
var _mob_hp_lbl: Label = null
var _mob_exp_fill: ColorRect = null
var _mob_lv_lbl: Label = null
var _toast_panel: PanelContainer = null
var _toast_lbl: Label = null
var _toast_t: float = 0.0
var _mob_weapon_btn: Button = null
var _mob_weapon_popup: PanelContainer = null
var _mob_weapon_opts: Array[Button] = []
var _mob_weapon_open: bool = false
var _is_mobile_ui: bool = false
var _mob_menu_open: bool = false
var _mob_safe_l: float = 0.0
var _mob_safe_r: float = 0.0
var _mob_safe_t: float = 0.0
var _mob_safe_b: float = 0.0
var _font_scale: float = 1.0
var _str_w_cache: Dictionary = {} # "fs|txt" -> float (eliminates 50-100+ Thai HarfBuzz shaping calls/frame!)
var _mob_anim_st: Dictionary = {"weapon_id": "cutlass", "in_mech": false, "mech_id": "", "alive": true, "atk_step": 1}
var _pvp_anim_st: Dictionary = {}
var _vfx_units_scratch: Array[Dictionary] = []
var _mob_by_uid_scratch: Dictionary = {}
var _last_pvp_score_sig: String = ""
var _last_boss_bar_sig: String = ""
var _last_mech_cd_txt: String = ""
var _last_mob_q_nav_txt: String = ""
var _last_combo_sig: String = ""
var _last_buff_sigs: Array[String] = []
var _last_gauntlet_sig: String = ""
var _slot_key_lbls: Array[Label] = []
var _mech_key_lbl: Label = null
var _buff_strip_box: HBoxContainer = null
var _buff_slots: Array[Dictionary] = []
var _last_fx_time: float = -1.0
var _unit_hp_fx: Dictionary = {} # key -> {prev_hp, heal_flash_t, heal_from_hp, pillar_t}
var _world_heal_arcs: Array[Dictionary] = [] # [{from: Vector2, to: Vector2, t: float, dur: float}]
var _last_hotbar_icon_ids: Array[String] = []
var _last_action_labels: Dictionary = {}
var _on_slot_hold_cb: Callable = Callable()
var hero_charge_ratio: float = 0.0
var hero_charge_slot: int = -1
var hero_aim_pos: Vector2 = Vector2(-9999.0, -9999.0)
var hero_aim_dir: Vector2 = Vector2.RIGHT
var charge_ping_flash_t: float = 0.0
var charge_ping_stage: int = 0
var locked_target_uid: int = -1
var auto_lock_enabled: bool = true
var _lock_was_auto: bool = false
var ground_click_markers: Array[Dictionary] = []

# Live Open-World PvP Bot Clash Mode (0=PvE, 1=1v1, 2=5v5, 3=20v20) + Portal Bosses!
const PVP_WIN_SCORE: int = 20
const PVP_WIN_SCORES: Array[int] = [20, 3, 15, 40]
var pvp_mode: int = 0
var pvp_blue_score: int = 0
var pvp_red_score: int = 0
var pvp_match_finished: bool = false
var pvp_winner: String = ""
var _pvp_result_pending: Dictionary = {}
var _hero_pvp_dead_counted: bool = false
var _pvp_hero_engaged: bool = false
var _pvp_start_hero_dmg: float = 0.0
var _pvp_start_hero_heal: float = 0.0
var _pve_snapshot: Dictionary = {}
var _prev_hero_in_mech: bool = false
var on_pvp_exit_cb: Callable = Callable()
var _pvp_anchor_blue := Vector2(1.0, -14.5)
var _pvp_anchor_red := Vector2(14.5, -14.5)
var _pvp_root: Node3D = null
var _pvp_nodes: Dictionary = {} # uid -> {anchor: Node3D, rig: Dictionary, ring: Node3D, is_blue: bool, respawn_t: float}
var _pvp_proxy_mm: MultiMeshInstance3D = null
var _pvp_proxy_uids: Dictionary = {} # uid -> true for AOI overflow proxy fighters so HP bars still render!
var _pvp_score_panel: PanelContainer = null
var _gauntlet_banner: PanelContainer = null
var _lbl_gauntlet: Label = null
var _btn_gauntlet_exit: Button = null
var gauntlet_active: bool = false
var gauntlet_wave: int = 0
var gauntlet_portal_kind: String = "rift"
var gauntlet_arena_center: Vector2 = Vector2(-13.6, -9.6)
var gauntlet_elapsed: float = 0.0
var gauntlet_wave_delay: float = 0.0
var gauntlet_uids: Array[int] = []
var gauntlet_best_sec: float = 0.0
var gauntlet_clears: int = 0
const CAMP_COMPANIONS: Array[Dictionary] = [
	{"id": "somchai", "gender": "m", "name_th": "ลุงสมชาย (พาลาดินเกราะ)", "weapon": "brass_hammer", "head": "ironclad_helm", "chest": "bastion_cuirass", "boots": "iron_anchor_boots", "pet": "mini_naga", "aura_th": "Bastion Guard (โล่ปาร์ตี้)"},
	{"id": "mint", "gender": "f", "name_th": "เจ๊มิ้น (จอมเวทรูนฮีล)", "weapon": "tide_staff", "head": "medic_tricorne", "chest": "herbal_coat", "boots": "medic_stride_boots", "pet": "ghost_lantern", "aura_th": "Sacred Grace (ฮีลหมู่+เร่งเกจ)"},
	{"id": "kinn", "gender": "m", "name_th": "อาจารย์คิน (นักฆ่าดาบคู่)", "weapon": "cutlass", "head": "ghost_hood", "chest": "pirate_coat", "boots": "captain_boots", "pet": "clockwork_parrot", "aura_th": "Blood Pact (ดูดเลือดปาร์ตี้)"},
]
var active_companion_id: String = ""
var _companion_revive_t: float = 0.0
var gear_mastery: Dictionary = {} # "slot:item_id" -> {"lv": 1..10, "xp": int, "branch": ""|"A"|"B"}
var _pvp_score_lbl: Label = null
var _pvp_exit_btn: Button = null
var _boss_bar_panel: PanelContainer = null
var _boss_bar_fill: ColorRect = null
var _boss_bar_lbl: Label = null
var _active_boss_uid: int = -1

# Living 3D Monsters (AOI-culled!)
var _mob_root: Node3D = null
var _mob_spawners: Array[Dictionary] = []
var _mob_nodes: Dictionary = {} # uid -> {anchor: Node3D, rig: Dictionary, ring: Node3D, death_fade: float}

# Pooled 3D Glowing Projectiles (bullets, arcane orbs, plasma bolts, cannonballs)
var _proj_root: Node3D = null
var _proj_pool: Array[MeshInstance3D] = []
var _proj_sphere: SphereMesh = null

# Bottom Combat HUD Controls
var _hud_bar: Control = null
var _overlay_ctrl: Control = null
var _hp_fill: ColorRect = null
var _hp_sh_fill: ColorRect = null
var _hp_lbl: Label = null
var _mech_fill: ColorRect = null
var _mech_lbl: Label = null
var _kill_lbl: Label = null
var _class_btns: Array[Button] = []
var _slot_btns: Array[Button] = []
var _slot_icons: Array[TextureRect] = []
var _slot_names: Array[Label] = []
var _slot_cd_rects: Array[ColorRect] = []
var _slot_cd_lbls: Array[Label] = []
var _slot_flash_rects: Array[ColorRect] = []
var _slot_prev_cd: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var _slot_ready_flash: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var _mech_cd_rect: ColorRect = null
var _mech_flash_rect: ColorRect = null
var _mech_was_ready: bool = false
var _mech_ready_flash: float = 0.0
var _kill_banner_refs: Dictionary = {}
var _hero_pvp_streak: int = 0
var _pc_scheme: String = "hybrid"
var _blob_shadow_mesh: QuadMesh = null
var _blob_shadow_mat: ShaderMaterial = null
var _last_bot_sfx_t: float = -1.0
var _bot_atk_seen: Dictionary = {} # uid -> last atk_anim_t
var _mech_btn: Button = null
var _mech_cd_lbl: Label = null

var _on_slot_cb: Callable = Callable()
var _on_mech_cb: Callable = Callable()
var _on_class_cb: Callable = Callable()
var _dirty_save: bool = false
var _dirty_save_t: float = 0.0


func setup(host_node: Node3D, overlay_layer: CanvasLayer, hud_layer: CanvasLayer, start_pos: Vector2, on_slot: Callable, on_mech: Callable, on_class: Callable) -> void:
	_on_slot_cb = on_slot
	_on_mech_cb = on_mech
	_on_class_cb = on_class

	# 1. Live CombatSim connected 1:1 to WorldChunkData (NavGrid + 4m Spatial Hash + 3D Cliff LOS + Camp Safe Zone!)
	sim = CombatSimScript.new()
	ChunkData.attach_to_combat_sim(sim)
	sim.island_mode = true
	sim.island_radius = 0.0
	sim.force_pvp_cooldowns = false # Snappy 1.0x PvE cooldowns in Open-World PvE (PvP activates 1.35x/1.45x/1.55x automatically!)
	sim.safe_zone_rect = CAMP_SAFE_RECT
	sim.monsters.clear()
	sim.party_allies.clear()
	sim.combat_started = true
	sim.hero["pos"] = start_pos
	sim.hero["elev_y"] = ChunkData.sample_walkable_y(start_pos.x, start_pos.y)
	_spawn_rng.seed = 20261213
	load_progress()
	if sim.ro_stats != null:
		sim.ro_stats.auto_persist = false
		sim.ro_stats.force_all_ones = false
		sim.ro_stats.hero_level = hero_lv
		# Everyone starts cleanly at ALL RO stats = 1 (never inherit legacy user://ro_stats_v1.json!)
		sim.ro_stats.reset_to_all_ones(false)
		if not _loaded_ro_stats.is_empty():
			for sk in ["STR", "AGI", "VIT", "INT", "DEX", "LUK"]:
				if _loaded_ro_stats.has(sk):
					sim.ro_stats.stats[sk] = clampi(int(_loaded_ro_stats[sk]), 1, 60)
		sim.ro_stats.clamp_to_level_budget()
	sim.hero["lv"] = hero_lv
	sim.hero["pvp_eq_lv"] = hero_lv
	sim.hero["pvp_equalized"] = false
	sim.hero["name_th"] = hero_name
	sim.hero["alive"] = true
	sim.hero["mech_gauge"] = 0.0
	sim.hero["mech_overheat_t"] = 0.0
	sim.hero["overdrive"] = 0.0
	sim.hero["mech_shield"] = 0.0
	sim.hero["mech_shield_max"] = 0.0
	apply_class_loadout(active_class_idx, true)

	# 2. Living 3D Monsters Root + PvP Bot Clash Root + 3D Ground Loot Root + 1-Draw-Call Overflow Proxy MultiMesh!
	_mob_root = Node3D.new()
	_mob_root.name = "WorldMonsters3D"
	host_node.add_child(_mob_root)
	_pvp_root = Node3D.new()
	_pvp_root.name = "WorldPvPFighters3D"
	host_node.add_child(_pvp_root)
	_loot_root = Node3D.new()
	_loot_root.name = "WorldLootDrops3D"
	host_node.add_child(_loot_root)
	_coin_mesh = CylinderMesh.new()
	_coin_mesh.top_radius = 0.24; _coin_mesh.bottom_radius = 0.24; _coin_mesh.height = 0.08; _coin_mesh.radial_segments = 10
	_rune_mesh = SphereMesh.new()
	_rune_mesh.radius = 0.24; _rune_mesh.height = 0.48; _rune_mesh.radial_segments = 6; _rune_mesh.rings = 3
	_beam_mesh = CylinderMesh.new()
	_beam_mesh.top_radius = 0.06; _beam_mesh.bottom_radius = 0.24; _beam_mesh.height = 5.2; _beam_mesh.radial_segments = 8
	_gold_crown_mesh = SphereMesh.new()
	_gold_crown_mesh.radius = 0.34; _gold_crown_mesh.height = 0.72; _gold_crown_mesh.radial_segments = 4; _gold_crown_mesh.rings = 2
	_setup_pvp_proxy_mm()
	_init_world_monsters()

	# 3. Live 3D Japanese Anime Skill VFX Engine — offset by +SIM_OFFSET (52, 52) so Overlay.sim_to_3d() lands 1:1 on World (wx, y, wz)!
	skill_vfx_3d = AnimeSkillVfx3DScript.new()
	skill_vfx_3d.name = "WorldAnimeSkillVfx3D"
	skill_vfx_3d.position = Vector3(Overlay.SIM_OFFSET.x, 0.0, Overlay.SIM_OFFSET.y)
	skill_vfx_3d.set("surface_y_sampler", Callable(ChunkData, "sample_walkable_y"))
	host_node.add_child(skill_vfx_3d)

	# 4. Pooled 3D Glowing Projectiles Node
	_proj_root = Node3D.new()
	_proj_root.name = "WorldCombatProjectiles3D"
	host_node.add_child(_proj_root)
	_proj_sphere = SphereMesh.new()
	_proj_sphere.radius = 0.16; _proj_sphere.height = 0.32
	_proj_sphere.radial_segments = 10; _proj_sphere.rings = 6

	# 5. Authentic Combat SFX + Exploration/Boss BGM (skip wasted 64k-sample procedural ambient synth since WorldExploreAudio owns ambience!)
	combat_audio = AudioMgrScript.new()
	combat_audio.name = "WorldCombatAudio"
	combat_audio.set_meta("skip_ambient_synth", true)
	host_node.add_child(combat_audio)
	combat_audio.set_sfx_volume_01(0.85)
	if combat_audio.has_method("prewarm_core_web_sfx"):
		combat_audio.prewarm_core_web_sfx()
	if combat_audio._ambient_player != null:
		combat_audio._ambient_player.stop()
	_sync_world_bgm("world_gothic")

	# 6. Combat 2D Overlay (layer 1: below HUD/Minimap/Modals!) + Bottom 7-Slot Action Bar (layer 2: below Modals!)
	_build_combat_hud(overlay_layer, hud_layer)
	refresh_hotbar_icons()
	_prewarm_mech_skill_icons()
	if not active_companion_id.is_empty():
		recruit_camp_companion(active_companion_id, true)


func sync_audio_muted(is_muted: bool) -> void:
	if combat_audio != null:
		combat_audio.muted = is_muted
		var active_p: AudioStreamPlayer = combat_audio._bgm_a if combat_audio._bgm_active_a else combat_audio._bgm_b
		var idle_p: AudioStreamPlayer = combat_audio._bgm_b if combat_audio._bgm_active_a else combat_audio._bgm_a
		if idle_p != null:
			idle_p.stop()
		if active_p != null:
			active_p.stream_paused = is_muted
		if combat_audio._ambient_player != null:
			combat_audio._ambient_player.stop()


func _sync_world_bgm(key: String) -> void:
	if combat_audio == null or key == _bgm_mode:
		return
	_bgm_mode = key
	if combat_audio.has_method("play_bgm"):
		combat_audio.play_bgm(key)


func add_ground_click_marker(pos: Vector2, kind: String = "walk") -> void:
	var col: Color = Color(1.00, 0.86, 0.30) if kind == "skill" else Color(0.32, 0.98, 0.74)
	ground_click_markers.append({"pos": pos, "kind": kind, "col": col, "life": 0.55, "max_life": 0.55})
	while ground_click_markers.size() > 8:
		ground_click_markers.remove_at(0)


func get_hero_attack_range() -> float:
	if sim == null:
		return 2.4
	return sim.get_unit_eff_atk_range(sim.hero)


func get_enemy_by_uid(uid: int) -> Dictionary:
	if sim == null or uid <= 0:
		return {}
	var m: Dictionary = sim.get_unit_by_uid(uid)
	if not m.is_empty() and sim.are_enemies(sim.hero, m):
		var hp_p: Vector2 = sim.hero["pos"] as Vector2
		var hero_ey: float = float(sim.hero.get("elev_y", 0.0))
		if _is_valid_lock_target(m, hp_p, hero_ey, 22.0):
			return m
	return {}


func _is_valid_lock_target(m: Dictionary, from_p: Vector2, hero_ey: float, max_r: float = 20.0) -> bool:
	if m.is_empty() or not bool(m.get("alive", false)) or bool(m.get("leashing", false)):
		return false
	if float(m.get("buff_vanish_t", 0.0)) > 0.02:
		return false
	if sim != null:
		# Melee weapons strictly lock enemies on reachable elevation (<=2.4m) so auto-chase never locks across 4m cliffs!
		if not bool(sim.hero.get("is_ranged", false)):
			if absf(float(m.get("elev_y", 0.0)) - hero_ey) > 2.4:
				return false
		elif not sim._proj_elev_ok(hero_ey, float(m.get("elev_y", 0.0)), sim.hero, m):
			return false
	elif absf(float(m.get("elev_y", 0.0)) - hero_ey) > 2.6:
		return false
	return from_p.distance_to(m["pos"] as Vector2) <= max_r


func get_locked_target_unit() -> Dictionary:
	if sim == null or locked_target_uid <= 0:
		return {}
	var m: Dictionary = sim.get_unit_by_uid(locked_target_uid)
	if not m.is_empty() and sim.are_enemies(sim.hero, m):
		var hp_p: Vector2 = sim.hero["pos"] as Vector2
		var hero_ey: float = float(sim.hero.get("elev_y", 0.0))
		var max_hold: float = maxf(12.0, get_hero_attack_range() + 4.5)
		if _is_valid_lock_target(m, hp_p, hero_ey, max_hold):
			return m
	return {}


func sync_locked_target() -> void:
	if sim == null:
		locked_target_uid = -1
		return
	var hp_p: Vector2 = sim.hero["pos"] as Vector2
	var hero_ey: float = float(sim.hero.get("elev_y", 0.0))
	var eff_r: float = get_hero_attack_range()
	# Expand Melee Auto-Acquire/Chase from 3.8m -> 6.5m so holding Attack on mobile/melee smoothly closes gaps!
	var acquire_r: float = clampf(eff_r + 2.40, 6.5, 9.0)
	var hold_r: float = acquire_r + 1.00
	var cur: Dictionary = get_locked_target_unit()
	if not cur.is_empty():
		var cur_d: float = hp_p.distance_to(cur["pos"] as Vector2)
		if not _lock_was_auto:
			return
		if cur_d <= eff_r + 0.65:
			return
		# Auto-lock target drifted past comfort range: release if past hold_r, or re-acquire a clearly closer enemy!
		if cur_d <= hold_r:
			var closer_u: Dictionary = {}
			var closer_d: float = cur_d - 0.35
			for m_c in sim.monsters:
				if int(m_c.get("uid", -1)) == locked_target_uid:
					continue
				if not _is_valid_lock_target(m_c, hp_p, hero_ey, minf(acquire_r, closer_d)):
					continue
				var dc: float = hp_p.distance_to(m_c["pos"] as Vector2)
				if dc < closer_d:
					closer_d = dc
					closer_u = m_c
			if not closer_u.is_empty():
				locked_target_uid = int(closer_u["uid"])
				_lock_was_auto = true
			return
	locked_target_uid = -1
	_lock_was_auto = false
	if not auto_lock_enabled:
		return
	var best_u: Dictionary = {}
	var best_d: float = acquire_r
	for m in sim.monsters:
		if not _is_valid_lock_target(m, hp_p, hero_ey, best_d):
			continue
		var d: float = hp_p.distance_to(m["pos"] as Vector2)
		if d < best_d:
			best_d = d
			best_u = m
	if not best_u.is_empty():
		locked_target_uid = int(best_u["uid"])
		_lock_was_auto = true


func cycle_target_lock() -> Dictionary:
	## [Tab] Target Lock Cycle through nearest alive visible enemies (sorted closest first)!
	if sim == null:
		return {}
	var hp_p: Vector2 = sim.hero["pos"] as Vector2
	var hero_ey: float = float(sim.hero.get("elev_y", 0.0))
	var cands: Array[Dictionary] = []
	for m in sim.monsters:
		if _is_valid_lock_target(m, hp_p, hero_ey, 18.0):
			cands.append(m)
	if cands.is_empty():
		locked_target_uid = -1
		return {}
	cands.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return hp_p.distance_squared_to(a["pos"] as Vector2) < hp_p.distance_squared_to(b["pos"] as Vector2)
	)
	var cur_idx: int = -1
	for i in range(cands.size()):
		if int(cands[i]["uid"]) == locked_target_uid:
			cur_idx = i; break
	var next_m: Dictionary = cands[(cur_idx + 1) % cands.size()]
	locked_target_uid = int(next_m["uid"])
	_lock_was_auto = false
	if combat_audio != null and not combat_audio.muted:
		combat_audio.play_sfx("ui_click")
	return next_m


func pick_enemy_at_screen_pos(cam: Camera3D, scr_p: Vector2, pick_px: float = 44.0) -> Dictionary:
	if sim == null or cam == null:
		return {}
	var hp_p: Vector2 = sim.hero["pos"] as Vector2
	var hero_ey: float = float(sim.hero.get("elev_y", 0.0))
	var best_m: Dictionary = {}
	var best_d: float = pick_px
	for m in sim.monsters:
		if not _is_valid_lock_target(m, hp_p, hero_ey, 20.0):
			continue
		var p3: Vector3 = _w3(m["pos"] as Vector2, 0.78)
		if cam.is_position_behind(p3):
			continue
		var d_px: float = cam.unproject_position(p3).distance_to(scr_p)
		if d_px < best_d:
			best_d = d_px
			best_m = m
	if not best_m.is_empty():
		locked_target_uid = int(best_m["uid"])
		_lock_was_auto = false
	return best_m


func find_nearest_enemy_pos(from_p: Vector2, max_r: float = 15.0) -> Vector2:
	## Smart Auto-Aim: prefers Locked Target first, then nearest alive non-vanished same-elevation enemy!
	if sim == null:
		return Vector2(-9999.0, -9999.0)
	var lk: Dictionary = get_locked_target_unit()
	if not lk.is_empty() and from_p.distance_to(lk["pos"] as Vector2) <= max_r:
		return lk["pos"] as Vector2
	var hero_ey: float = float(sim.hero.get("elev_y", 0.0))
	var best_p := Vector2(-9999.0, -9999.0)
	var best_d: float = max_r
	for m in sim.monsters:
		if not _is_valid_lock_target(m, from_p, hero_ey, best_d):
			continue
		var mp: Vector2 = m["pos"] as Vector2
		var d: float = from_p.distance_to(mp)
		if d < best_d:
			best_d = d
			best_p = mp
	return best_p


func exp_for_next_lv(lv: int) -> int:
	var n: float = float(maxi(1, lv) - 1)
	return int(round(100.0 + n * 75.0 + n * n * 14.0))


func get_forge_cost(cur_plus: int) -> int:
	if cur_plus >= MAX_FORGE_PLUS:
		return -1
	return FORGE_COSTS[clampi(cur_plus, 0, FORGE_COSTS.size() - 1)]


func get_forge_effective_cost(kind: String, cur_plus: int) -> Dictionary:
	var base_c: int = get_forge_cost(cur_plus)
	if base_c < 0:
		return {"cost": -1, "uses_stone": false, "stone_id": ""}
	var st_id: String = "weapon_stone" if kind == "weapon" else "armor_stone"
	var has_st: bool = int(materials.get(st_id, 0)) > 0
	var eff_c: int = int(round(float(base_c) * 0.75)) if has_st else base_c
	return {"cost": eff_c, "uses_stone": has_st, "stone_id": st_id}


func forge_upgrade(kind: String) -> Dictionary:
	## Blacksmith Forge (+1 -> +10): spends Gold G (and consumes 1 farmed Stone if owned for -25% discount!) for permanent Weapon/Armor upgrades!
	if sim == null:
		return {"ok": false, "reason": "no_sim"}
	if pvp_mode > 0:
		return {"ok": false, "reason": "pvp"}
	if not bool(sim.hero.get("alive", true)):
		return {"ok": false, "reason": "dead"}
	if float(sim.hero.get("mech_active_t", 0.0)) > 0.0:
		return {"ok": false, "reason": "in_mech"}
	var is_wp: bool = (kind == "weapon")
	var cur_p: int = weapon_plus if is_wp else armor_plus
	if cur_p >= MAX_FORGE_PLUS:
		return {"ok": false, "reason": "maxed", "plus": cur_p}
	var eff_d: Dictionary = get_forge_effective_cost(kind, cur_p)
	var cost: int = int(eff_d["cost"])
	var uses_st: bool = bool(eff_d["uses_stone"])
	var st_id: String = str(eff_d["stone_id"])
	if hero_gold < cost:
		return {"ok": false, "reason": "gold", "cost": cost, "gold": hero_gold}
	hero_gold -= cost
	if uses_st and int(materials.get(st_id, 0)) > 0:
		materials[st_id] = int(materials[st_id]) - 1
	var old_hp: int = int(sim.hero.get("hp", 1000))
	var old_max: int = int(sim.hero.get("max_hp", 1000))
	if is_wp:
		weapon_plus += 1
	else:
		armor_plus += 1
	sim.sync_hero_stats_from_gear(false)
	_apply_level_stat_bonus()
	_rescale_active_companion()
	var gained_hp: int = maxi(0, int(sim.hero["max_hp"]) - old_max)
	sim.hero["hp"] = clampi(old_hp + gained_hp, 1, int(sim.hero["max_hp"]))
	var hp_pos: Vector2 = sim.hero["pos"] as Vector2
	if is_wp:
		sim._spawn_dmg_num(hp_pos, "◆ ตีบวกอาวุธ +%d สำเร็จ! (+%d%% DMG)" % [weapon_plus, weapon_plus * 10], Color(1.00, 0.86, 0.28), true)
	else:
		var hp_per_lv: int = maxi(1, int(round(55.0 * EquipReg.GLOBAL_STAT_SCALE)))
		sim._spawn_dmg_num(hp_pos, "◆ ตีบวกเกราะ +%d สำเร็จ! (+%d HP · +4 เกราะ)" % [armor_plus, gained_hp if gained_hp > 0 else hp_per_lv], Color(0.36, 0.96, 0.88), true)
	sim._push_skill_vfx({
		"kind": "chest_pulse", "from": hp_pos, "to": hp_pos, "radius": 2.6,
		"col": Color(1.00, 0.82, 0.24) if is_wp else Color(0.34, 0.94, 0.88),
		"is_mech": false, "life": 0.56, "max_life": 0.56,
	})
	if combat_audio != null and not combat_audio.muted:
		combat_audio.play_sfx("level_up" if (weapon_plus >= 7 or armor_plus >= 7) else "hammer_q")
	sync_quest_conditions()
	save_progress()
	return {"ok": true, "kind": kind, "plus": weapon_plus if is_wp else armor_plus, "gold": hero_gold, "used_stone": uses_st}


func _apply_pvp_hero_matched_bot_stats(u: Dictionary) -> void:
	## Hero-Matched Open-World PvP Bot Scaling:
	## Keeps the Hero's REAL Level, RO Stats, Gear Tier/+Plus, Mastery & Vault build 100% intact,
	## and scales every PvP test bot 1:1 to the Hero's real power using exact Tier-1 class ratios (zero double-scaling!).
	var h_lv: int = maxi(1, hero_lv)
	var h_tier: int = clampi(int(sim.hero.get("gear_tier", 1)) if sim != null else 1, 1, 6)
	var h_plus: int = clampi(int(sim.hero.get("gear_plus", 0)) if sim != null else 0, 0, 10)
	u["lv"] = h_lv
	u["pvp_eq_lv"] = h_lv
	u["pvp_equalized"] = false
	u["gear_tier"] = h_tier
	u["gear_plus"] = h_plus
	u["forge_lv"] = weapon_plus
	var wid: String = str(u.get("weapon_id", "cutlass"))
	var hid: String = str(u.get("head_id", "ghost_hood"))
	var cid: String = str(u.get("chest_id", "pirate_coat"))
	var bid: String = str(u.get("boots_id", "captain_boots"))
	var pid: String = str(u.get("pet_id", "clockwork_parrot"))
	var b_base: Dictionary = EquipReg.compute_loadout_stats(wid, hid, cid, bid, 1, 0, pid)
	var h_wid: String = str(sim.hero.get("weapon_id", "cutlass")) if sim != null else "cutlass"
	var h_hid: String = str(sim.hero.get("head_id", "ghost_hood")) if sim != null else "ghost_hood"
	var h_cid: String = str(sim.hero.get("chest_id", "pirate_coat")) if sim != null else "pirate_coat"
	var h_bid: String = str(sim.hero.get("boots_id", "captain_boots")) if sim != null else "captain_boots"
	var h_pid: String = str(sim.hero.get("pet_id", "clockwork_parrot")) if sim != null else "clockwork_parrot"
	var h_base: Dictionary = EquipReg.compute_loadout_stats(h_wid, h_hid, h_cid, h_bid, 1, 0, h_pid)
	var hp_ratio: float = clampf(float(b_base["max_hp"]) / maxf(1.0, float(h_base["max_hp"])), 0.78, 1.28)
	var dmg_ratio: float = clampf(float(b_base["dmg"]) / maxf(1.0, float(h_base["dmg"])), 0.78, 1.25)
	var arm_ratio: float = clampf(float(b_base["armor"]) / maxf(1.0, float(h_base["armor"])), 0.75, 1.30)
	var h_mhp: float = float(maxi(100, int(sim.hero.get("max_hp", 400)))) if sim != null else 400.0
	var h_dmg: float = maxf(10.0, float(sim.hero.get("dmg", 30.0))) if sim != null else 30.0
	var h_arm: float = maxf(10.0, float(sim.hero.get("armor", 40.0))) if sim != null else 40.0
	var vm_b: Dictionary = get_vault_milestone_bonuses()
	var m_tot: Dictionary = get_active_mastery_totals()
	var mast_aspd: float = 1.0 + float(m_tot["aspd_pct"])
	var eq_mhp: int = maxi(100, int(round(h_mhp * hp_ratio)))
	u["max_hp"] = eq_mhp
	u["hp"] = eq_mhp
	u["dmg"] = h_dmg * dmg_ratio
	u["armor"] = clampf(h_arm * arm_ratio, 20.0, 140.0)
	u["atk_cd_base"] = maxf(0.34, float(b_base.get("atk_cd", 0.55)) / mast_aspd)
	u["aspd_mult"] = mast_aspd
	u["stand_time"] = float(b_base.get("stand_time", 0.22))
	u["move_spd"] = float(b_base.get("move_spd", 2.0)) * (1.0 + float(vm_b["move_pct"]) + float(m_tot["move_pct"]))
	u["crit_chance"] = minf(0.65, float(b_base.get("crit_chance", 0.16)) + float(m_tot["crit_add"]))
	u["vault_mech_dur_pct"] = float(vm_b["mech_dur_pct"])
	u["vault_gold_aura"] = false
	u["mastery_crit_add"] = float(m_tot["crit_add"])
	u["mastery_cdr_add"] = float(m_tot["cdr_add"])
	u["mastery_mech_gain_pct"] = float(m_tot["mech_gain_pct"])
	u["mastery_mech_dur_pct"] = float(m_tot["mastery_mech_dur_pct"] if m_tot.has("mastery_mech_dur_pct") else m_tot["mech_dur_pct"])


func get_active_mastery_totals() -> Dictionary:
	return MasteryData.compute_loadout_totals(gear_mastery, equipped_gear)


func get_item_mastery(slot: String, item_id: String) -> Dictionary:
	return MasteryData.get_entry(gear_mastery, slot, item_id)


func _resync_hero_stats_preserve_hp() -> void:
	## Resyncs Hero stats from gear + level/forge/mastery WITHOUT truncating Hero HP down to Lv.1 base HP!
	if sim == null:
		return
	var was_alive: bool = bool(sim.hero.get("alive", true))
	var old_max: int = maxi(1, int(sim.hero.get("max_hp", 1)))
	var old_hp: int = int(sim.hero.get("hp", old_max))
	var old_hp_pct: float = clampf(float(old_hp) / float(old_max), 0.0, 1.0)
	sim.sync_hero_stats_from_gear(false)
	_apply_level_stat_bonus()
	var new_max: int = maxi(1, int(sim.hero.get("max_hp", 1)))
	if not was_alive:
		sim.hero["hp"] = 0
	else:
		var restored_hp: int = clampi(int(round(old_hp_pct * float(new_max))), 1, new_max)
		# Never lose raw HP when max_hp grew or stayed equal!
		if new_max >= old_max and old_hp > 0:
			restored_hp = maxi(restored_hp, mini(old_hp, new_max))
		sim.hero["hp"] = restored_hp


func gain_equipped_mastery_xp(amt: int) -> void:
	## Awards Mastery XP to ALL 5 currently equipped items (PvE only — use-what-you-wear!).
	if amt <= 0 or pvp_mode > 0 or sim == null:
		return
	var any_lv_up: bool = false
	var branch_ready_names: PackedStringArray = []
	var lv_up_names: PackedStringArray = []
	for sl in MasteryData.SLOT_ORDER:
		var iid: String = str(equipped_gear.get(sl, ""))
		if iid.is_empty():
			continue
		var res: Dictionary = MasteryData.add_xp(gear_mastery, sl, iid, amt)
		if bool(res.get("leveled_up", false)):
			any_lv_up = true
			var inm: String = str(EquipReg.get_item_def(sl, iid).get("name_th", iid))
			lv_up_names.append("%s M.Lv.%d" % [inm, int(res["new_lv"])])
			if bool(res.get("unlocked_branch", false)):
				branch_ready_names.append(inm)
	_dirty_save = true
	if any_lv_up:
		_resync_hero_stats_preserve_hp()
		_dirty_save = true
		if not branch_ready_names.is_empty():
			show_toast(QuestReg.adapt_text_for_platform("★ ความชำนาญถึง M.Lv.6! ปลดล็อกเลือกสาย A / B: %s\n(เปิดหน้าตัวละคร [K] → แท็บ ★ ความชำนาญ)" % ", ".join(branch_ready_names), _is_mobile_ui), Color(1.00, 0.90, 0.34), 4.6)
			if combat_audio != null and not combat_audio.muted:
				combat_audio.play_sfx("level_up")
		elif not lv_up_names.is_empty():
			show_toast("★ อัปความชำนาญอุปกรณ์: %s" % " · ".join(lv_up_names), Color(0.54, 0.98, 0.86), 2.8)


func select_mastery_branch(slot: String, item_id: String, branch: String) -> Dictionary:
	if not (slot in MasteryData.SLOT_ORDER) or not _is_valid_gear_id(slot, item_id):
		return {"ok": false, "msg": "ไม่พบอุปกรณ์นี้"}
	if not (branch in ["A", "B"]):
		return {"ok": false, "msg": "กรุณาเลือกสาย A หรือ B"}
	if pvp_mode > 0:
		return {"ok": false, "msg": "ห้ามเปลี่ยนสายความชำนาญระหว่างแข่ง PvP"}
	var ent: Dictionary = MasteryData.get_entry(gear_mastery, slot, item_id)
	if int(ent["lv"]) < MasteryData.BRANCH_UNLOCK_LV:
		return {"ok": false, "msg": "ต้องมีความชำนาญอย่างน้อย M.Lv.%d จึงจะเลือกสายได้!" % MasteryData.BRANCH_UNLOCK_LV}
	ent["branch"] = branch
	gear_mastery[MasteryData.make_key(slot, item_id)] = ent
	if sim != null:
		_resync_hero_stats_preserve_hp()
	save_progress()
	if combat_audio != null and not combat_audio.muted:
		combat_audio.play_sfx("level_up")
	var b_nm: String = str(((MasteryData.BRANCH_DEFS[slot] as Dictionary)[branch] as Dictionary).get("name_th", "สาย " + branch))
	show_toast("★ เลือกสายความชำนาญสำเร็จ: %s!" % b_nm, Color(1.00, 0.88, 0.34), 3.0)
	return {"ok": true, "branch": branch, "name_th": b_nm}


func get_vault_milestone_bonuses() -> Dictionary:
	## Prestige Armory Vault Collection Milestones (PvE Only — NEVER leaks into equalized PvP!):
	## 10/24: +5% Move Speed | 16/24: +15% Mech Duration | 24/24: +8% PvE DMG + Golden Sovereign Aura!
	var unl: int = int(get_unlocked_gear_summary().get("unlocked", 5))
	return {
		"unlocked": unl,
		"move_pct": 0.05 if unl >= 10 else 0.0,
		"mech_dur_pct": 0.15 if unl >= 16 else 0.0,
		"dmg_pct": 0.08 if unl >= 24 else 0.0,
		"gold_aura": unl >= 24,
	}


func get_active_companion_label() -> String:
	for c in CAMP_COMPANIONS:
		if str(c["id"]) == active_companion_id:
			return str(c["name_th"])
	return "ไม่มี (โซโล่เดี่ยว)"


func dismiss_camp_companion(silent: bool = false) -> void:
	active_companion_id = ""
	_companion_revive_t = 0.0
	if sim != null and pvp_mode == 0:
		for i in range(sim.party_allies.size() - 1, -1, -1):
			var al: Dictionary = sim.party_allies[i]
			if bool(al.get("is_camp_companion", false)):
				var auid: int = int(al.get("uid", -1))
				sim.party_allies.remove_at(i)
				if _pvp_nodes.has(auid):
					var anc: Node3D = _pvp_nodes[auid].get("anchor") as Node3D
					if anc != null and is_instance_valid(anc): anc.queue_free()
					_pvp_nodes.erase(auid)
	if not silent:
		save_progress()
		show_toast("◆ ส่งคู่หูกลับพักที่แคมป์แล้ว (โหมดโซโล่เดี่ยว)", Color(0.84, 0.90, 0.96), 2.4)


func recruit_camp_companion(comp_id: String, silent: bool = false) -> bool:
	if sim == null or pvp_mode > 0:
		return false
	if comp_id.is_empty():
		dismiss_camp_companion(silent)
		return true
	var cdef: Dictionary = {}
	for c in CAMP_COMPANIONS:
		if str(c["id"]) == comp_id:
			cdef = c; break
	if cdef.is_empty():
		return false
	dismiss_camp_companion(true)
	active_companion_id = comp_id
	_companion_revive_t = 0.0
	var hp_p: Vector2 = sim.hero.get("pos", Vector2(-1.2, 8.2)) as Vector2
	var spawn_p: Vector2 = ChunkData.resolve_walkable_pos(hp_p, hp_p + Vector2(-1.6, 1.0), 0.45)
	var wid: String = str(cdef["weapon"])
	var w_def: Dictionary = EquipReg.get_item_def("weapon", wid)
	var ally: Dictionary = sim.gvg_sim._make_gvg_fighter(sim, "ally", wid, str(cdef["name_th"]), spawn_p, 1, w_def.get("color", Color(0.38, 0.94, 0.78)) as Color, false, 1, 0)
	ally["head_id"] = str(cdef["head"])
	ally["chest_id"] = str(cdef["chest"])
	ally["boots_id"] = str(cdef["boots"])
	ally["pet_id"] = str(cdef["pet"])
	ally["gender"] = str(cdef.get("gender", "m"))
	ally["is_gvg_fighter"] = false
	ally["is_player_fighter"] = true
	ally["is_camp_companion"] = true
	ally["companion_id"] = comp_id
	ally["lv"] = hero_lv
	ally["elev_y"] = ChunkData.sample_walkable_y(spawn_p.x, spawn_p.y)
	sim.party_allies.append(ally)
	_rescale_active_companion()
	ally["hp"] = int(ally["max_hp"])
	ally["iframe_t"] = 0.0
	_ensure_pvp_node_3d(ally, true)
	if not silent:
		save_progress()
		show_toast("★ เรียกคู่หู %s ร่วมรบ! (%s)" % [str(cdef["name_th"]), str(cdef["aura_th"])], Color(0.42, 1.00, 0.78), 3.4)
		if combat_audio != null and not combat_audio.muted:
			combat_audio.play_sfx("heal")
	return true


func _rescale_active_companion() -> void:
	if sim == null or active_companion_id.is_empty():
		return
	var cdef: Dictionary = {}
	for c in CAMP_COMPANIONS:
		if str(c["id"]) == active_companion_id:
			cdef = c; break
	if cdef.is_empty():
		return
	var st_c: Dictionary = EquipReg.compute_loadout_stats(str(cdef["weapon"]), str(cdef["head"]), str(cdef["chest"]), str(cdef["boots"]), 1, 0, str(cdef["pet"]))
	var blv_c: int = maxi(0, hero_lv - 1)
	var role_dmg_m: float = 0.65 if active_companion_id == "mint" else (1.00 if active_companion_id == "kinn" else 0.78)
	var c_hp: int = int(st_c.get("max_hp", 420)) + int(round(float(blv_c * 24 + armor_plus * 48) * EquipReg.GLOBAL_STAT_SCALE))
	var c_dmg: float = (float(st_c.get("dmg", 30.0)) + float(blv_c) * 2.4 * EquipReg.GLOBAL_STAT_SCALE) * (1.0 + float(weapon_plus) * 0.08) * role_dmg_m
	var c_arm: float = float(st_c.get("armor", 45.0)) + float(blv_c) * 0.7 + float(armor_plus) * 3.5
	for al in sim.party_allies:
		if bool(al.get("is_camp_companion", false)):
			al["companion_id"] = active_companion_id
			var prev_max: int = maxi(1, int(al.get("max_hp", c_hp)))
			var ratio: float = clampf(float(al.get("hp", c_hp)) / float(prev_max), 0.0, 1.0)
			al["lv"] = hero_lv
			al["max_hp"] = c_hp
			if bool(al.get("alive", true)):
				al["hp"] = clampi(int(round(float(c_hp) * ratio)), 1, c_hp)
			al["dmg"] = c_dmg
			al["armor"] = c_arm


func cycle_camp_companion() -> String:
	const ORDER := ["", "somchai", "mint", "kinn"]
	var cur_i: int = ORDER.find(active_companion_id)
	var nxt_id: String = ORDER[(cur_i + 1) % ORDER.size()]
	recruit_camp_companion(nxt_id, false)
	return get_active_companion_label()


func _apply_level_stat_bonus() -> void:
	if sim == null:
		return
	var bonus_lvs: int = maxi(0, hero_lv - 1)
	sim.hero["lv"] = hero_lv
	sim.hero["pvp_eq_lv"] = hero_lv
	# Apply RO HP/DMG multipliers across BOTH gear & Level/Forge bonuses so STR/DEX/INT/VIT scale cleanly to Lv.55 (parity with Pure LUK!)
	var rb_lv: Dictionary = sim.get_hero_ro_bonuses()
	var wid_lv: String = str(sim.hero.get("weapon_id", "cutlass"))
	var ro_dmg_lv: float = float(rb_lv["magic_dmg_mult"]) if wid_lv == "tide_staff" else (float(rb_lv["ranged_dmg_mult"]) if wid_lv == "steam_rifle" else (maxf(float(rb_lv["melee_dmg_mult"]), float(rb_lv["ranged_dmg_mult"])) if wid_lv == "harpoon" else float(rb_lv["melee_dmg_mult"])))
	var ro_hp_lv: float = float(rb_lv["hp_mult"])
	# Scaled identically by EquipmentRegistry.GLOBAL_STAT_SCALE (x0.35) so PvE & PvP stay on the same power scale!
	var extra_hp_lv: int = int(round(float(bonus_lvs * 26 + armor_plus * 55) * EquipReg.GLOBAL_STAT_SCALE * ro_hp_lv))
	var vm_b: Dictionary = get_vault_milestone_bonuses()
	var m_tot: Dictionary = get_active_mastery_totals()
	sim.hero["max_hp"] = int(round(float(int(sim.hero["max_hp"]) + extra_hp_lv) * (1.0 + float(m_tot["hp_pct"]))))
	var base_dmg: float = float(sim.hero["dmg"]) + float(bonus_lvs) * 2.8 * EquipReg.GLOBAL_STAT_SCALE * ro_dmg_lv
	sim.hero["dmg"] = base_dmg * (1.0 + float(weapon_plus) * 0.10) * (1.0 + float(vm_b["dmg_pct"]) + float(m_tot["dmg_pct"]))
	sim.hero["move_spd"] = float(sim.hero.get("move_spd", 2.0)) * (1.0 + float(vm_b["move_pct"]) + float(m_tot["move_pct"]))
	var mast_aspd_m: float = 1.0 + float(m_tot["aspd_pct"])
	sim.hero["aspd_mult"] = float(sim.hero.get("aspd_mult", 1.0)) * mast_aspd_m
	if mast_aspd_m > 1.0001:
		sim.hero["atk_cd_base"] = maxf(0.34, float(sim.hero.get("atk_cd_base", 0.90)) / mast_aspd_m)
	sim.hero["vault_mech_dur_pct"] = float(vm_b["mech_dur_pct"])
	sim.hero["vault_gold_aura"] = bool(vm_b["gold_aura"])
	sim.hero["mastery_crit_add"] = float(m_tot["crit_add"])
	sim.hero["mastery_cdr_add"] = float(m_tot["cdr_add"])
	sim.hero["mastery_mech_gain_pct"] = float(m_tot["mech_gain_pct"])
	sim.hero["mastery_mech_dur_pct"] = float(m_tot["mech_dur_pct"])
	sim.hero["armor"] = float(sim.hero.get("armor", 40.0)) + float(bonus_lvs) * 0.75 + float(armor_plus) * 4.0 + float(m_tot["armor_add"])


func set_hero_name(raw_name: String) -> String:
	hero_name = SharedProfile.sanitize_name(raw_name)
	if sim != null:
		sim.hero["name_th"] = hero_name
	save_progress()
	return hero_name


func save_progress() -> void:
	var ro_d: Dictionary = {}
	if sim != null and sim.ro_stats != null:
		ro_d = sim.ro_stats.stats.duplicate()
	var payload := {
		"version": 3,
		"hero_name": hero_name,
		"hero_lv": hero_lv,
		"hero_exp": hero_exp,
		"hero_gold": hero_gold,
		"weapon_plus": weapon_plus,
		"armor_plus": armor_plus,
		"kills_total": kills_total,
		"exp_total": exp_total,
		"quest_stage": quest_stage,
		"quest_east_kills": quest_east_kills,
		"story_chapter": story_chapter,
		"story_state": story_state,
		"quest_progress": quest_progress.duplicate(),
		"bounty_active": bounty_active,
		"bounty_idx": bounty_idx,
		"bounty_progress": bounty_progress,
		"bounty_done_count": bounty_done_count,
		"active_class_idx": active_class_idx,
		"pc_scheme": _pc_scheme,
		"hero_gender": hero_gender,
		"starter_chosen": starter_chosen,
		"unlocked_gear": unlocked_gear.duplicate(true),
		"equipped_gear": equipped_gear.duplicate(),
		"materials": materials.duplicate(),
		"ro_stats": ro_d,
		"gauntlet_best_sec": gauntlet_best_sec,
		"gauntlet_clears": gauntlet_clears,
		"active_companion_id": active_companion_id,
		"gear_mastery": gear_mastery.duplicate(true),
	}
	SharedProfile.patch_profile(payload)
	_dirty_save = false
	_dirty_save_t = 0.0


func _is_valid_gear_id(slot: String, item_id: String) -> bool:
	if item_id.is_empty():
		return false
	match slot:
		"weapon": return EquipReg.get_weapons().has(item_id)
		"head": return EquipReg.get_heads().has(item_id)
		"chest": return EquipReg.get_chests().has(item_id)
		"boots": return EquipReg.get_boots().has(item_id)
		"pet": return EquipReg.get_pets().has(item_id)
		_: return false


func _sync_class_idx_from_weapon() -> void:
	var wid: String = str(equipped_gear.get("weapon", ""))
	for ci in range(CLASS_LOADOUTS.size()):
		if str(CLASS_LOADOUTS[ci]["wid"]) == wid:
			active_class_idx = ci
			return


func is_hero_in_combat() -> bool:
	if sim == null:
		return false
	if pvp_mode == 0 and CAMP_SAFE_RECT.has_point(sim.hero.get("pos", Vector2.ZERO) as Vector2):
		return false
	var last_c: float = float(sim.hero.get("last_combat_t", -99.0))
	var tag_c: float = float(sim.hero.get("combat_tag_t", 0.0))
	return (sim.sim_time - last_c) < 5.0 or tag_c > 0.0


func can_modify_ro_stats() -> Dictionary:
	if sim == null or sim.ro_stats == null:
		return {"ok": false, "reason": "no_sim", "msg": "[!] ระบบสเตตัสยังไม่พร้อม"}
	if pvp_mode > 0:
		return {"ok": false, "reason": "pvp", "msg": "[!] โหมด PvP ใช้สเตตัสเท่าเทียม (1 ทั้งหมด) — ปรับได้ในโหมดผจญภัยเท่านั้น"}
	if not bool(sim.hero.get("alive", true)):
		return {"ok": false, "reason": "dead", "msg": "[!] ตัวละครกำลังฟื้นคืนชีพ — รอเกิดใหม่ก่อนปรับสเตตัส"}
	if float(sim.hero.get("mech_active_t", 0.0)) > 0.0:
		return {"ok": false, "reason": "in_mech", "msg": "[!] ออกจากร่างหุ่นรูนก่อนปรับสเตตัส RO"}
	if is_hero_in_combat():
		return {"ok": false, "reason": "combat", "msg": "[!] กำลังต่อสู้ — พักการต่อสู้ 5 วิ ก่อนปรับสเตตัส RO"}
	return {"ok": true, "reason": "", "msg": ""}


func can_swap_gear() -> Dictionary:
	if sim == null:
		return {"ok": false, "reason": "no_sim", "msg": "[!] ระบบอุปกรณ์ยังไม่พร้อม"}
	if not bool(sim.hero.get("alive", true)):
		return {"ok": false, "reason": "dead", "msg": "[!] รอเกิดใหม่ก่อนเปลี่ยนอุปกรณ์"}
	if float(sim.hero.get("mech_active_t", 0.0)) > 0.0:
		return {"ok": false, "reason": "in_mech", "msg": "[!] ออกจากร่างหุ่นก่อนเปลี่ยนอุปกรณ์"}
	if pvp_mode > 0:
		return {"ok": false, "reason": "pvp", "msg": "[!] ห้ามสับชุดกลางสมรภูมิ PvP — ออกจากโหมด PvP ก่อนเปลี่ยนชุด"}
	if not armory_npc_unlocked:
		return {"ok": false, "reason": "need_armory_npc", "msg": "[!] ต้องคุยกับ เจ๊มิ้น · ผู้ดูแลคลังอาวุธ ในแคมป์เพื่อเปลี่ยนอุปกรณ์"}
	var hp_sw: Vector2 = sim.hero["pos"] as Vector2
	if (not CAMP_SAFE_RECT.has_point(hp_sw)) and hp_sw.distance_to(armory_npc_pos) > 4.5:
		return {"ok": false, "reason": "need_armory_npc", "msg": "[!] ต้องอยู่ใกล้ เจ๊มิ้น · ผู้ดูแลคลังอาวุธ ในแคมป์เพื่อเปลี่ยนอุปกรณ์"}
	if is_hero_in_combat():
		return {"ok": false, "reason": "combat", "msg": "[!] กำลังต่อสู้ — พักการต่อสู้ 5 วิ ก่อนเปลี่ยนอุปกรณ์"}
	if (_time_acc - _last_class_swap_t) < 0.15:
		return {"ok": false, "reason": "cooldown", "msg": "[!] รอสักครู่ก่อนเปลี่ยนชิ้นถัดไป"}
	return {"ok": true, "reason": "", "msg": ""}


func load_progress() -> void:
	var d: Dictionary = SharedProfile.load_profile()
	if d.is_empty():
		return
	if true:
		if d.has("hero_name"):
			hero_name = SharedProfile.sanitize_name(str(d["hero_name"]))
		hero_lv = clampi(int(d.get("hero_lv", 1)), 1, 55)
		hero_exp = maxi(0, int(d.get("hero_exp", 0)))
		hero_gold = maxi(0, int(d.get("hero_gold", 0)))
		weapon_plus = clampi(int(d.get("weapon_plus", 0)), 0, MAX_FORGE_PLUS)
		armor_plus = clampi(int(d.get("armor_plus", 0)), 0, MAX_FORGE_PLUS)
		kills_total = maxi(0, int(d.get("kills_total", 0)))
		exp_total = maxi(0, int(d.get("exp_total", 0)))
		quest_stage = clampi(int(d.get("quest_stage", 0)), 0, 3)
		quest_east_kills = clampi(int(d.get("quest_east_kills", 0)), 0, 5)
		if d.has("story_chapter"):
			story_chapter = clampi(int(d.get("story_chapter", 0)), 0, 6)
			var st_s: String = str(d.get("story_state", "available"))
			story_state = st_s if st_s in ["available", "active", "turnin", "completed"] else ("completed" if story_chapter >= 6 else "available")
			if story_chapter >= 6:
				story_state = "completed"
			elif story_state == "completed":
				story_state = "available"
			quest_progress.clear()
			if d.get("quest_progress") is Dictionary:
				var qp_raw: Dictionary = d["quest_progress"] as Dictionary
				for qk in qp_raw.keys():
					var qv = qp_raw[qk]
					if qv is int or qv is float:
						quest_progress[str(qk)] = maxi(0, int(qv))
			bounty_active = bool(d.get("bounty_active", false))
			bounty_idx = maxi(0, int(d.get("bounty_idx", 0))) % 3
			bounty_progress = maxi(0, int(d.get("bounty_progress", 0)))
			bounty_done_count = maxi(0, int(d.get("bounty_done_count", 0)))
		else:
			# Clean backward migration from legacy 3-stage save!
			quest_progress.clear()
			bounty_active = false; bounty_idx = 0; bounty_progress = 0; bounty_done_count = 0
			match quest_stage:
				0: story_chapter = 0; story_state = "available"
				1: story_chapter = 4; story_state = "available"
				2: story_chapter = 5; story_state = "available"
				_: story_chapter = 6; story_state = "completed"
		_sync_legacy_quest_stage()
		active_class_idx = clampi(int(d.get("active_class_idx", active_class_idx)), 0, CLASS_LOADOUTS.size() - 1)
		var saved_sch: String = str(d.get("pc_scheme", _pc_scheme))
		if saved_sch in ["action", "moba", "hybrid"]:
			_pc_scheme = saved_sch
		var saved_g: String = str(d.get("hero_gender", "m"))
		hero_gender = "f" if saved_g == "f" else "m"
		if d.has("equipped_gear") and d["equipped_gear"] is Dictionary:
			var eq_s: Dictionary = d["equipped_gear"] as Dictionary
			var valid_slots: int = 0
			for sl_k in ["weapon", "head", "chest", "boots", "pet"]:
				var cand_id: String = str(eq_s.get(sl_k, ""))
				if _is_valid_gear_id(sl_k, cand_id):
					equipped_gear[sl_k] = cand_id
					valid_slots += 1
			if valid_slots > 0:
				_has_saved_custom_gear = true
				_sync_class_idx_from_weapon()
		# Load persistent unlocked_gear + safe backward migration for existing saves!
		if d.has("starter_chosen"):
			starter_chosen = bool(d.get("starter_chosen", false))
		else:
			starter_chosen = (hero_lv > 1) or (kills_total > 0) or _has_saved_custom_gear
		_reset_unlocked_gear_to_equipped()
		if d.has("unlocked_gear") and d["unlocked_gear"] is Dictionary:
			var ug_raw: Dictionary = d["unlocked_gear"] as Dictionary
			for sl_u in ["weapon", "head", "chest", "boots", "pet"]:
				if ug_raw.has(sl_u) and ug_raw[sl_u] is Array:
					for raw_id in (ug_raw[sl_u] as Array):
						var iid_u: String = str(raw_id)
						if _is_valid_gear_id(sl_u, iid_u):
							unlock_gear_item(sl_u, iid_u)
		if d.has("materials") and d["materials"] is Dictionary:
			var ms: Dictionary = d["materials"] as Dictionary
			for mk in materials.keys():
				if ms.has(mk):
					materials[mk] = maxi(0, int(ms[mk]))
		if d.has("ro_stats") and d["ro_stats"] is Dictionary:
			_loaded_ro_stats = (d["ro_stats"] as Dictionary).duplicate()
		gauntlet_best_sec = maxf(0.0, float(d.get("gauntlet_best_sec", 0.0)))
		gauntlet_clears = maxi(0, int(d.get("gauntlet_clears", 0)))
		var saved_cid: String = str(d.get("active_companion_id", ""))
		if saved_cid in ["somchai", "mint", "kinn"]:
			active_companion_id = saved_cid
		else:
			active_companion_id = ""
		if d.has("gear_mastery") and d["gear_mastery"] is Dictionary:
			gear_mastery = MasteryData.sanitize_map(d["gear_mastery"] as Dictionary)
		else:
			gear_mastery.clear()


func reset_progress() -> void:
	hero_lv = 1; hero_exp = 0; hero_gold = 0; weapon_plus = 0; armor_plus = 0
	kills_total = 0; exp_total = 0
	quest_stage = 0; quest_east_kills = 0
	story_chapter = 0; story_state = "available"; quest_progress.clear()
	bounty_active = false; bounty_idx = 0; bounty_progress = 0; bounty_done_count = 0
	for mk in materials.keys():
		materials[mk] = 0
	_loaded_ro_stats.clear()
	_has_saved_custom_gear = false
	starter_chosen = false
	dismiss_camp_companion(true)
	gauntlet_best_sec = 0.0
	gauntlet_clears = 0
	gear_mastery.clear()
	_reset_unlocked_gear_to_equipped()
	if sim != null:
		if pvp_mode > 0:
			set_pvp_mode(0, sim.hero["pos"] as Vector2)
		if sim.ro_stats != null:
			sim.ro_stats.hero_level = 1
			sim.ro_stats.force_all_ones = false
			sim.ro_stats.reset_to_all_ones(false)
		apply_class_loadout(active_class_idx, true)
	save_progress()


func get_free_ro_points() -> int:
	if sim == null or sim.ro_stats == null:
		return 0
	return sim.ro_stats.get_free_points()


func apply_ro_stats_live() -> Dictionary:
	var chk: Dictionary = can_modify_ro_stats()
	if not bool(chk["ok"]):
		return chk
	if sim.ro_stats != null:
		sim.ro_stats.hero_level = hero_lv
		sim.ro_stats.clamp_to_level_budget()
	var old_hp: int = int(sim.hero.get("hp", 1000))
	var old_max: int = maxi(1, int(sim.hero.get("max_hp", 1000)))
	var old_hp_pct: float = clampf(float(old_hp) / float(old_max), 0.0, 1.0)
	var was_alive: bool = bool(sim.hero.get("alive", true)) and old_hp > 0
	sim.sync_hero_stats_from_gear(false)
	_apply_level_stat_bonus()
	if was_alive:
		var scaled_hp: int = int(floor(float(sim.hero["max_hp"]) * old_hp_pct))
		sim.hero["hp"] = clampi(scaled_hp if old_hp > 1 else 1, 1, int(sim.hero["max_hp"]))
	else:
		sim.hero["hp"] = 0
		sim.hero["alive"] = false
	_refresh_slot_tooltips()
	sync_quest_conditions()
	save_progress()
	return {"ok": true, "reason": "", "msg": ""}


func get_active_loadout_dict() -> Dictionary:
	var wid: String = str(equipped_gear.get("weapon", "steam_rifle"))
	return {
		"wid": wid,
		"hid": str(equipped_gear.get("head", "steam_goggles")),
		"cid": str(equipped_gear.get("chest", "talisman_robe")),
		"bid": str(equipped_gear.get("boots", "gear_boots")),
		"mid": MechReg.get_mech_for_weapon(wid),
		"pet": str(equipped_gear.get("pet", "clockwork_parrot")),
	}


func _reset_unlocked_gear_to_equipped() -> void:
	unlocked_gear = {
		"weapon": [str(equipped_gear.get("weapon", "steam_rifle"))],
		"head": [str(equipped_gear.get("head", "steam_goggles"))],
		"chest": [str(equipped_gear.get("chest", "talisman_robe"))],
		"boots": [str(equipped_gear.get("boots", "gear_boots"))],
		"pet": [str(equipped_gear.get("pet", "clockwork_parrot"))],
	}


func is_gear_unlocked(slot: String, item_id: String) -> bool:
	if not unlocked_gear.has(slot):
		return false
	var arr: Array = unlocked_gear[slot] as Array
	return item_id in arr


func unlock_gear_item(slot: String, item_id: String) -> void:
	if not unlocked_gear.has(slot) or not _is_valid_gear_id(slot, item_id):
		return
	var arr: Array = unlocked_gear[slot] as Array
	if not (item_id in arr):
		arr.append(item_id)


func get_unlocked_gear_summary() -> Dictionary:
	var tot_u: int = 0
	for sl in ["weapon", "head", "chest", "boots", "pet"]:
		tot_u += (unlocked_gear.get(sl, []) as Array).size()
	return {"unlocked": tot_u, "total": 24}


func set_hero_gender(gender: String) -> void:
	var g: String = "f" if gender == "f" else "m"
	hero_gender = g
	save_progress()


func complete_starter_wizard(gender: String, gear_sel: Dictionary) -> Dictionary:
	## Unlocks & equips the player's 5 hand-picked starter adventure pieces (preserves any already-crafted items!)
	hero_gender = "f" if gender == "f" else "m"
	var had_extra_craft: bool = false
	for sl_c in ["weapon", "head", "chest", "boots", "pet"]:
		if (unlocked_gear.get(sl_c, []) as Array).size() > 1:
			had_extra_craft = true
			break
	for sl in ["weapon", "head", "chest", "boots", "pet"]:
		var iid: String = str(gear_sel.get(sl, equipped_gear.get(sl, "")))
		if _is_valid_gear_id(sl, iid):
			equipped_gear[sl] = iid
	if not starter_chosen and not had_extra_craft:
		_reset_unlocked_gear_to_equipped()
	else:
		for sl_u in ["weapon", "head", "chest", "boots", "pet"]:
			unlock_gear_item(sl_u, str(equipped_gear.get(sl_u, "")))
	starter_chosen = true
	_has_saved_custom_gear = true
	_sync_class_idx_from_weapon()
	_sync_equipped_gear_to_sim(false)
	save_progress()
	show_toast("★ รับชุดผจญภัยเริ่มต้น 5 ชิ้นเรียบร้อย! ออกล่ามอนฟาร์มวัตถุดิบคราฟต์อีก 19 ชิ้นที่ช่างเหล็ก!", Color(0.46, 1.00, 0.72), 3.6)
	if combat_audio != null and not combat_audio.muted:
		combat_audio.play_sfx("level_up")
	return {"ok": true, "loadout": get_active_loadout_dict()}


func can_craft_gear(slot: String, item_id: String) -> Dictionary:
	if not _is_valid_gear_id(slot, item_id):
		return {"ok": false, "reason": "invalid", "msg": "[!] ไม่พบสูตรอุปกรณ์ชิ้นนี้"}
	if is_gear_unlocked(slot, item_id):
		return {"ok": false, "reason": "unlocked", "msg": "ปลดล็อกอยู่ในคลังเจ๊มิ้นแล้ว"}
	if pvp_mode > 0:
		return {"ok": false, "reason": "pvp", "msg": "[!] ห้ามคราฟต์ระหว่างแข่ง PvP"}
	var rec: Dictionary = EquipReg.get_craft_recipe(slot, item_id)
	var need_gold: int = int(rec.get("gold", 120))
	var need_mats: Dictionary = rec.get("mats", {}) as Dictionary
	var missing: Array[String] = []
	if hero_gold < need_gold:
		missing.append("ทอง %d/%d G" % [hero_gold, need_gold])
	for mk in need_mats.keys():
		var req_q: int = int(need_mats[mk])
		var have_q: int = int(materials.get(mk, 0))
		if have_q < req_q:
			var m_nm: String = str((EquipReg.MATS.get(mk, {}) as Dictionary).get("name_th", mk))
			missing.append("%s %d/%d" % [m_nm, have_q, req_q])
	if not missing.is_empty():
		return {"ok": false, "reason": "missing_mats", "msg": "ยังขาด: " + ", ".join(missing), "recipe": rec}
	return {"ok": true, "reason": "", "msg": "พร้อมหลอมปลดล็อก!", "recipe": rec}


func craft_unlock_gear(slot: String, item_id: String) -> Dictionary:
	var chk: Dictionary = can_craft_gear(slot, item_id)
	if not bool(chk.get("ok", false)):
		return chk
	var rec: Dictionary = chk["recipe"] as Dictionary
	var need_gold: int = int(rec.get("gold", 120))
	var need_mats: Dictionary = rec.get("mats", {}) as Dictionary
	hero_gold = maxi(0, hero_gold - need_gold)
	for mk in need_mats.keys():
		materials[mk] = maxi(0, int(materials.get(mk, 0)) - int(need_mats[mk]))
	var prev_unl_c: int = int(get_unlocked_gear_summary().get("unlocked", 5))
	unlock_gear_item(slot, item_id)
	var new_unl_c: int = int(get_unlocked_gear_summary().get("unlocked", 5))
	if sim != null and pvp_mode == 0:
		_resync_hero_stats_preserve_hp()
	save_progress()
	var idef: Dictionary = EquipReg.get_item_def(slot, item_id)
	var inm: String = str(idef.get("name_th", item_id))
	var mile_extra: String = ""
	if prev_unl_c < 10 and new_unl_c >= 10:
		mile_extra = "\n★ ปลดล็อกโบนัสคลัง 10/24: วิ่งไว PvE +5%!"
	elif prev_unl_c < 16 and new_unl_c >= 16:
		mile_extra = "\n★ ปลดล็อกโบนัสคลัง 16/24: เวลาหุ่นเหล็กไหล PvE +15%!"
	elif prev_unl_c < 24 and new_unl_c >= 24:
		mile_extra = "\n★ ปลดล็อกจ้าวคลัง 24/24: ดาเมจ PvE +8% + ออร่าทอง!"
	show_toast("★ หลอมปลดล็อก [%s] สำเร็จ!%s" % [inm, mile_extra], Color(1.00, 0.88, 0.34), 3.8 if not mile_extra.is_empty() else 3.2)
	if combat_audio != null and not combat_audio.muted:
		combat_audio.play_sfx("level_up")
	return {"ok": true, "item_name": inm, "msg": "★ หลอมปลดล็อก [%s] เข้าคลังเจ๊มิ้นเรียบร้อย!" % inm}


func equip_custom_slot(slot: String, item_id: String) -> Dictionary:
	## Mix-and-Match Gear Equip (Weapon / Head / Chest / Boots / Pet) with Armory NPC, Unlock, PvP & combat validation!
	if sim == null or not equipped_gear.has(slot) or not _is_valid_gear_id(slot, item_id):
		return {"ok": false, "reason": "invalid", "msg": "[!] ไม่พบอุปกรณ์ชิ้นนี้ในระบบ"}
	if str(equipped_gear.get(slot, "")) == item_id:
		return {"ok": true, "changed": false, "loadout": get_active_loadout_dict(), "msg": ""}
	if not is_gear_unlocked(slot, item_id):
		return {"ok": false, "reason": "locked_gear", "msg": "[!] ยังไม่ปลดล็อกชิ้นนี้ — ฟาร์มวัตถุดิบไปคราฟต์ที่ ช่างเหล็กทมิฬ ในแคมป์ก่อน!"}
	var chk: Dictionary = can_swap_gear()
	if not bool(chk["ok"]):
		return {"ok": false, "reason": str(chk["reason"]), "msg": str(chk["msg"])}
	_last_class_swap_t = _time_acc
	equipped_gear[slot] = item_id
	_has_saved_custom_gear = true
	if slot == "weapon":
		_sync_class_idx_from_weapon()
	_sync_equipped_gear_to_sim(false)
	save_progress()
	return {"ok": true, "changed": true, "loadout": get_active_loadout_dict(), "msg": ""}


func gain_exp_and_gold(exp_amt: int, gold_amt: int, pop_pos: Vector2) -> void:
	if sim == null:
		return
	exp_total += maxi(0, exp_amt)
	hero_exp += maxi(0, exp_amt)
	hero_gold += maxi(0, gold_amt)
	var leveled: bool = false
	while hero_lv < 55 and hero_exp >= exp_for_next_lv(hero_lv):
		hero_exp -= exp_for_next_lv(hero_lv)
		hero_lv += 1
		leveled = true
	if leveled:
		if sim.ro_stats != null:
			sim.ro_stats.hero_level = hero_lv
		if pvp_mode == 0:
			sim.sync_hero_stats_from_gear(false)
			_apply_level_stat_bonus()
			_rescale_active_companion()
			if bool(sim.hero.get("alive", true)):
				sim.hero["hp"] = int(sim.hero["max_hp"])
				if sim.has_method("trigger_hero_level_up"):
					sim.trigger_hero_level_up()
		sim._spawn_dmg_num(sim.hero["pos"] as Vector2, "◆ LEVEL UP! Lv.%d!" % hero_lv, Color(1.00, 0.92, 0.30), true)
		var fp_lv: int = get_free_ro_points()
		if fp_lv > 0:
			show_toast("◆ เลเวล %d! มีแต้มสเตตัส RO คงเหลือ %d แต้ม (เปิด ◆ ตัวละคร)" % [hero_lv, fp_lv], Color(0.46, 1.00, 0.64), 3.0)
		if combat_audio != null and not combat_audio.muted:
			combat_audio.play_sfx("level_up")
		save_progress()
	elif gold_amt > 0:
		sim._spawn_dmg_num(pop_pos, "+%d G" % gold_amt, Color(1.00, 0.86, 0.28), false)


func _sync_legacy_quest_stage() -> void:
	if story_chapter >= 6 or story_state == "completed":
		quest_stage = 3
	elif story_chapter >= 5:
		quest_stage = 2
	elif story_chapter >= 4:
		quest_stage = 1
	else:
		quest_stage = 0
	quest_east_kills = int(quest_progress.get("east_kills", 0))


func set_quest_nav_callback(cb: Callable) -> void:
	_on_quest_nav_cb = cb


func _has_spent_any_ro_stat() -> bool:
	if sim == null or sim.ro_stats == null:
		return false
	for k in sim.ro_stats.stats.keys():
		if int(sim.ro_stats.stats[k]) > 1:
			return true
	return false


func _grant_quest_rewards(rew: Dictionary, banner_prefix: String) -> void:
	var ex: int = int(rew.get("exp", 0))
	var gd: int = int(rew.get("gold", 0))
	var mats: Dictionary = rew.get("mats", {}) as Dictionary
	for mk in mats.keys():
		var qty: int = int(mats[mk])
		if qty > 0:
			materials[str(mk)] = int(materials.get(str(mk), 0)) + qty
	var hp_p: Vector2 = (sim.hero["pos"] as Vector2) if sim != null else Vector2.ZERO
	if sim != null:
		sim._spawn_dmg_num(hp_p, "%s %s" % [banner_prefix, QuestReg.format_rewards_text(rew)], Color(0.42, 1.00, 0.72), true)
	gain_exp_and_gold(ex, gd, hp_p)
	if combat_audio != null and not combat_audio.muted:
		combat_audio.play_sfx("level_up")


func _are_chapter_objectives_met(ch: Dictionary) -> bool:
	var objs: Array = ch.get("objectives", []) as Array
	if objs.is_empty():
		return true
	for ob in objs:
		var k: String = str(ob["key"])
		var tgt: int = int(ob["target"])
		if int(quest_progress.get(k, 0)) < tgt:
			return false
	return true


func sync_quest_conditions() -> void:
	## Synchronizes non-kill objectives (Forge, RO Stat, Mech Transform [R]) and auto-promotes active -> turnin!
	if pvp_mode > 0 or sim == null:
		return
	if story_state == "active" and story_chapter < 6:
		var ch: Dictionary = QuestReg.get_main_chapter(story_chapter)
		if ch.is_empty():
			return
		var changed: bool = false
		if story_chapter == 1:
			if (weapon_plus >= 1 or armor_plus >= 1) and int(quest_progress.get("forge_done", 0)) < 1:
				quest_progress["forge_done"] = 1
				changed = true
			if _has_spent_any_ro_stat() and int(quest_progress.get("stat_done", 0)) < 1:
				quest_progress["stat_done"] = 1
				changed = true
		elif story_chapter == 2:
			if float(sim.hero.get("mech_active_t", 0.0)) > 0.0 and int(quest_progress.get("mech_used", 0)) < 1:
				quest_progress["mech_used"] = 1
				changed = true
				show_toast(QuestReg.adapt_text_for_platform("◆ ปลุกหุ่นเหล็กไหลสำเร็จ! (แปลงร่าง [R] ครบแล้ว)", _is_mobile_ui), Color(0.42, 0.96, 1.00), 3.0)
		if _are_chapter_objectives_met(ch):
			story_state = "turnin"
			_dirty_save = true
			var tn_nm: String = str(QuestReg.NPC_SHORT.get(str(ch["turnin_npc"]), "NPC"))
			show_toast("✦ ภารกิจสำเร็จ! กลับไปส่งเควสที่ %s เพื่อรับรางวัล!" % tn_nm, Color(0.42, 1.00, 0.72), 3.8)
			if combat_audio != null and not combat_audio.muted:
				combat_audio.play_sfx("level_up")
			_dirty_save = true
		elif changed:
			_dirty_save = true
	_sync_legacy_quest_stage()


func on_quest_monster_killed(mid_s: String, home_pos: Vector2, is_pb: bool) -> void:
	if pvp_mode > 0:
		return
	var zkeys: Array[String] = QuestReg.classify_kill_zones(home_pos)
	if story_state == "active" and story_chapter < 6:
		var ch: Dictionary = QuestReg.get_main_chapter(story_chapter)
		var objs: Array = ch.get("objectives", []) as Array
		var progressed: bool = false
		for ob in objs:
			var k: String = str(ob["key"])
			var tgt: int = int(ob["target"])
			var cur: int = int(quest_progress.get(k, 0))
			if cur >= tgt:
				continue
			var hit: bool = false
			if k == "rift_boss":
				hit = is_pb and mid_s == "millennial_takian_matron"
			elif k == "cavern_boss":
				hit = is_pb and mid_s == "dread_mist_corsair"
			elif k in zkeys:
				hit = true
			if hit:
				quest_progress[k] = mini(tgt, cur + 1)
				progressed = true
		if progressed:
			_dirty_save = true
			sync_quest_conditions()
	elif story_state == "completed" and bounty_active:
		var b: Dictionary = QuestReg.get_bounty(bounty_idx)
		var bk: String = str(b.get("key", ""))
		var btgt: int = int(b.get("target", 5))
		if bounty_progress < btgt and bk in zkeys:
			bounty_progress = mini(btgt, bounty_progress + 1)
			_dirty_save = true
			if bounty_progress >= btgt:
				show_toast("✦ ล่าค่าหัวครบแล้ว! กลับไปส่งเควสกับ ลุงสมชาย เพื่อรับรางวัล!", Color(0.42, 1.00, 0.72), 3.6)
				if combat_audio != null and not combat_audio.muted:
					combat_audio.play_sfx("level_up")
				_dirty_save = true


func get_npc_quest_marker(npc_id: String) -> String:
	## Returns "?" (Ready to Turn In), "!" (New Quest Available), "..." (Active In-Progress), or ""!
	if pvp_mode > 0:
		return ""
	if story_chapter < 6 and story_state != "completed":
		var ch: Dictionary = QuestReg.get_main_chapter(story_chapter)
		if ch.is_empty():
			return ""
		if story_state == "turnin" and str(ch["turnin_npc"]) == npc_id:
			return "?"
		if story_state == "available" and str(ch["giver_npc"]) == npc_id:
			return "!"
		if story_state == "active" and str(ch["turnin_npc"]) == npc_id:
			return "..."
		return ""
	# Post-story Repeatable Bounties at Uncle Somchai!
	var b: Dictionary = QuestReg.get_bounty(bounty_idx)
	if bounty_active:
		if bounty_progress >= int(b["target"]) and str(b["turnin_npc"]) == npc_id:
			return "?"
		if str(b["turnin_npc"]) == npc_id:
			return "..."
	elif str(b["giver_npc"]) == npc_id:
		return "!"
	return ""


func get_npc_quest_dialog_payload(npc_id: String) -> Dictionary:
	if pvp_mode > 0:
		return {"has_quest": false, "mode": ""}
	if story_chapter < 6 and story_state != "completed":
		var ch: Dictionary = QuestReg.get_main_chapter(story_chapter)
		if ch.is_empty():
			return {"has_quest": false, "mode": ""}
		var rew_s: String = QuestReg.format_rewards_text(ch.get("rewards", {}) as Dictionary)
		if story_state == "available" and str(ch["giver_npc"]) == npc_id:
			return {
				"has_quest": true, "mode": "accept",
				"title": QuestReg.adapt_text_for_platform("★ %s" % str(ch["title"]), _is_mobile_ui),
				"desc": "%s\n\n◆ รางวัลภารกิจ: %s" % [QuestReg.adapt_text_for_platform(str(ch["accept_dialog"]), _is_mobile_ui), rew_s],
				"action_label": "» รับภารกิจเนื้อเรื่อง",
				"border": Color(1.00, 0.84, 0.30, 0.96),
			}
		if story_state == "turnin" and str(ch["turnin_npc"]) == npc_id:
			return {
				"has_quest": true, "mode": "turnin",
				"title": QuestReg.adapt_text_for_platform("✦ ส่งภารกิจ · %s" % str(ch["title"]), _is_mobile_ui),
				"desc": "%s\n\n◆ รางวัลที่จะได้รับ: %s" % [QuestReg.adapt_text_for_platform(str(ch["turnin_dialog"]), _is_mobile_ui), rew_s],
				"action_label": "» ส่งภารกิจ รับรางวัล!",
				"border": Color(0.36, 0.96, 0.64, 0.96),
			}
		if story_state == "active" and str(ch["turnin_npc"]) == npc_id:
			var prog_lines: PackedStringArray = []
			for ob in ch.get("objectives", []) as Array:
				var c: int = int(quest_progress.get(str(ob["key"]), 0))
				var t: int = int(ob["target"])
				prog_lines.append("%s %s (%d/%d)" % ["[✓]" if c >= t else "[ ]", QuestReg.adapt_text_for_platform(str(ob["label"]), _is_mobile_ui), c, t])
			return {
				"has_quest": true, "mode": "progress",
				"title": QuestReg.adapt_text_for_platform("◆ %s (กำลังทำ)" % str(ch["title"]), _is_mobile_ui),
				"desc": "%s\n\n%s" % [QuestReg.adapt_text_for_platform(str(ch["progress_dialog"]), _is_mobile_ui), "\n".join(prog_lines)],
				"action_label": "",
				"border": Color(0.56, 0.82, 0.98, 0.92),
			}
		return {"has_quest": false, "mode": ""}
	# Post-Story Repeatable Bounties at Uncle Somchai
	var b: Dictionary = QuestReg.get_bounty(bounty_idx)
	var brew_s: String = QuestReg.format_rewards_text(b.get("rewards", {}) as Dictionary)
	if not bounty_active and str(b["giver_npc"]) == npc_id:
		return {
			"has_quest": true, "mode": "accept",
			"title": "★ %s (รอบที่ %d)" % [str(b["title"]), bounty_done_count + 1],
			"desc": "%s\n\n◆ รางวัลค่าหัว: %s" % [str(b["accept_dialog"]), brew_s],
			"action_label": "» รับป้ายล่าค่าหัว",
			"border": Color(1.00, 0.82, 0.28, 0.96),
		}
	if bounty_active and str(b["turnin_npc"]) == npc_id:
		var btgt: int = int(b["target"])
		if bounty_progress >= btgt:
			return {
				"has_quest": true, "mode": "turnin",
				"title": "✦ ส่งป้ายล่าค่าหัว · %s" % str(b["title"]),
				"desc": "%s\n\n◆ รางวัลที่จะได้รับ: %s" % [str(b["turnin_dialog"]), brew_s],
				"action_label": "» ส่งค่าหัว รับรางวัล!",
				"border": Color(0.36, 0.96, 0.64, 0.96),
			}
		return {
			"has_quest": true, "mode": "progress",
			"title": "◆ %s (กำลังล่า)" % str(b["title"]),
			"desc": "%s\n\n[ ] %s (%d/%d)" % [str(b["progress_dialog"]), str(b["label"]), bounty_progress, btgt],
			"action_label": "",
			"border": Color(0.56, 0.82, 0.98, 0.92),
		}
	return {"has_quest": false, "mode": ""}


func accept_npc_quest(npc_id: String) -> bool:
	if pvp_mode > 0:
		return false
	if story_chapter < 6 and story_state == "available":
		var ch: Dictionary = QuestReg.get_main_chapter(story_chapter)
		if ch.is_empty() or str(ch["giver_npc"]) != npc_id:
			return false
		quest_progress.clear()
		story_state = "active"
		if story_chapter == 2 and sim != null:
			# Give a thrilling "แกนเหล็กไหล" resonance boost when starting Chapter 3!
			sim.add_mech_gauge(sim.hero, 35.0, true)
		show_toast("★ รับภารกิจ: %s" % str(ch["title"]), Color(1.00, 0.90, 0.42), 3.2)
		if combat_audio != null and not combat_audio.muted:
			combat_audio.play_sfx("heal")
		sync_quest_conditions()
		save_progress()
		return true
	if story_state == "completed" and not bounty_active:
		var b: Dictionary = QuestReg.get_bounty(bounty_idx)
		if str(b["giver_npc"]) != npc_id:
			return false
		bounty_active = true
		bounty_progress = 0
		show_toast("★ รับป้ายล่าค่าหัว: %s" % str(b["title"]), Color(1.00, 0.88, 0.36), 3.0)
		if combat_audio != null and not combat_audio.muted:
			combat_audio.play_sfx("heal")
		save_progress()
		return true
	return false


func turnin_npc_quest(npc_id: String) -> bool:
	if pvp_mode > 0:
		return false
	if story_chapter < 6 and story_state == "turnin":
		var ch: Dictionary = QuestReg.get_main_chapter(story_chapter)
		if ch.is_empty() or str(ch["turnin_npc"]) != npc_id:
			return false
		_grant_quest_rewards(ch.get("rewards", {}) as Dictionary, "✦ จบ%s!" % str(ch["short_title"]))
		quest_progress.clear()
		story_chapter += 1
		if story_chapter >= 6:
			story_chapter = 6
			story_state = "completed"
			show_toast("★ พิชิตเนื้อเรื่องครบ 6 บท! ปลดล็อกป้ายล่าค่าหัวทำซ้ำได้ที่ ลุงสมชาย!", Color(1.00, 0.92, 0.36), 4.5)
		else:
			story_state = "available"
			var nxt: Dictionary = QuestReg.get_main_chapter(story_chapter)
			var nxt_npc: String = str(QuestReg.NPC_SHORT.get(str(nxt.get("giver_npc", "")), "NPC"))
			show_toast("◆ บทถัดไปพร้อมแล้ว! ไปคุยกับ %s (%s)" % [nxt_npc, str(nxt.get("short_title", ""))], Color(0.46, 0.96, 1.00), 3.8)
		_sync_legacy_quest_stage()
		save_progress()
		return true
	if story_state == "completed" and bounty_active:
		var b: Dictionary = QuestReg.get_bounty(bounty_idx)
		if str(b["turnin_npc"]) != npc_id or bounty_progress < int(b["target"]):
			return false
		_grant_quest_rewards(b.get("rewards", {}) as Dictionary, "✦ ล่าค่าหัวสำเร็จ!")
		bounty_done_count += 1
		bounty_idx = (bounty_idx + 1) % 3
		bounty_active = false
		bounty_progress = 0
		save_progress()
		return true
	return false


func get_quest_objective() -> Dictionary:
	# Priority Onboarding Step 0: guide new heroes straight to เจ๊มิ้น (Armory NPC) if they haven't picked their starter class & 5 pieces yet!
	if not starter_chosen:
		return {
			"title": "★ เลือกสายอาวุธ & หุ่นรูนเริ่มต้น (เจ๊มิ้น)",
			"short_title": "★ คุยเจ๊มิ้น เลือกสายอาวุธ!",
			"desc": "ไปคุยกับ เจ๊มิ้น [★] กลางแคมป์เพื่อเลือก 5 สายอาวุธ + เพศชาย/หญิง + ชุดผจญภัย 5 ชิ้นฟรี!",
			"pos": Vector2(1.4, 9.3),
			"warp_pos": Vector2(0.8, 9.0),
			"active": true, "progress_ratio": 0.0, "status": "available",
		}
	if story_chapter < 6 and story_state != "completed":
		var ch: Dictionary = QuestReg.get_main_chapter(story_chapter)
		if not ch.is_empty():
			var rew_s: String = QuestReg.format_rewards_text(ch.get("rewards", {}) as Dictionary)
			if story_state == "available":
				var gid: String = str(ch["giver_npc"])
				var gnm: String = str(QuestReg.NPC_SHORT.get(gid, "NPC"))
				return {
					"title": "★ %s" % str(ch["title"]),
					"short_title": "★ คุย %s (บท %d/6)" % [gnm, story_chapter + 1],
					"desc": "ไปคุยกับ %s [!] เพื่อรับภารกิจ\nรางวัล: %s" % [gnm, rew_s],
					"pos": QuestReg.NPC_POS.get(gid, Vector2(-2.7, 7.1)) as Vector2,
					"warp_pos": QuestReg.NPC_WARP_POS.get(gid, Vector2(-1.2, 8.2)) as Vector2,
					"active": true, "progress_ratio": 0.0, "status": "available",
				}
			if story_state == "turnin":
				var tid: String = str(ch["turnin_npc"])
				var tnm: String = str(QuestReg.NPC_SHORT.get(tid, "NPC"))
				return {
					"title": "✦ ส่งเควส · %s" % str(ch["short_title"]),
					"short_title": "✦ ส่งเควส! %s" % tnm,
					"desc": "ภารกิจสำเร็จ! กลับไปคุยกับ %s [?]\nรับรางวัล: %s" % [tnm, rew_s],
					"pos": QuestReg.NPC_POS.get(tid, Vector2(-2.7, 7.1)) as Vector2,
					"warp_pos": QuestReg.NPC_WARP_POS.get(tid, Vector2(-1.2, 8.2)) as Vector2,
					"active": true, "progress_ratio": 1.0, "status": "turnin",
				}
			# Active objectives (show FIRST incomplete objective in Mobile Pill so it NEVER falsely reads (4/4)!)
			var lines: PackedStringArray = []
			var done_f: float = 0.0
			var objs: Array = ch.get("objectives", []) as Array
			var show_cur: int = 0; var show_tgt: int = 1
			var picked_incomplete: bool = false
			for oi in range(objs.size()):
				var ob: Dictionary = objs[oi] as Dictionary
				var c: int = int(quest_progress.get(str(ob["key"]), 0))
				var t: int = maxi(1, int(ob["target"]))
				if (not picked_incomplete and c < t) or (oi == 0 and not picked_incomplete):
					show_cur = c; show_tgt = t
					if c < t:
						picked_incomplete = true
				done_f += clampf(float(c) / float(t), 0.0, 1.0)
				lines.append("%s %s (%d/%d)" % ["✓" if c >= t else "•", QuestReg.adapt_text_for_platform(str(ob["label"]), _is_mobile_ui), c, t])
			var ratio: float = done_f / maxf(1.0, float(objs.size()))
			var dyn_pos: Vector2 = ch.get("target_pos", Vector2(14.5, -14.5)) as Vector2
			var dyn_warp: Vector2 = ch.get("warp_pos", Vector2(9.4, -10.0)) as Vector2
			var dyn_status: String = "active"
			# Smart step-by-step targeting for multi-objective chapters (Ch.2 Stat / Ch.6 Summit Mobs -> Cavern Boss — ZERO cliff backtrack!)
			if story_chapter == 1 and int(quest_progress.get("forge_done", 0)) >= 1 and int(quest_progress.get("stat_done", 0)) < 1:
				dyn_status = "active_stat"
			elif story_chapter == 5 and int(quest_progress.get("summit_kills", 0)) < 3:
				dyn_pos = Vector2(66.5, -20.5)
				dyn_warp = Vector2(60.2, -16.8)
			return {
				"title": QuestReg.adapt_text_for_platform("◆ %s" % str(ch["title"]), _is_mobile_ui),
				"short_title": "◆ บท %d/6 (%d/%d)" % [story_chapter + 1, show_cur, show_tgt],
				"desc": "%s\nรางวัล: %s" % ["\n".join(lines), rew_s],
				"pos": dyn_pos,
				"warp_pos": dyn_warp,
				"active": true, "progress_ratio": ratio, "status": dyn_status,
			}
	# Post-Story Repeatable Bounties
	var b: Dictionary = QuestReg.get_bounty(bounty_idx)
	var brew_s: String = QuestReg.format_rewards_text(b.get("rewards", {}) as Dictionary)
	if not bounty_active:
		return {
			"title": "★ ป้ายล่าค่าหัว (รอบที่ %d)" % (bounty_done_count + 1),
			"short_title": "★ ล่าค่าหัว · ลุงสมชาย",
			"desc": "คุยกับ ลุงสมชาย [!] รับเควสล่าซ้ำ\nรางวัล: %s" % brew_s,
			"pos": QuestReg.NPC_POS["somchai"] as Vector2,
			"warp_pos": QuestReg.NPC_WARP_POS["somchai"] as Vector2,
			"active": true, "progress_ratio": 0.0, "status": "bounty_avail",
		}
	var btgt: int = maxi(1, int(b["target"]))
	if bounty_progress >= btgt:
		return {
			"title": "✦ ส่งค่าหัว · %s" % str(b["short_title"]),
			"short_title": "✦ ส่งค่าหัว! ลุงสมชาย",
			"desc": "ล่าครบแล้ว! คุยกับ ลุงสมชาย [?]\nรับรางวัล: %s" % brew_s,
			"pos": QuestReg.NPC_POS["somchai"] as Vector2,
			"warp_pos": QuestReg.NPC_WARP_POS["somchai"] as Vector2,
			"active": true, "progress_ratio": 1.0, "status": "bounty_turnin",
		}
	return {
		"title": "◆ %s" % str(b["title"]),
		"short_title": "◆ %s (%d/%d)" % [str(b["short_title"]), bounty_progress, btgt],
		"desc": "• %s (%d/%d)\nรางวัล: %s" % [str(b["label"]), bounty_progress, btgt, brew_s],
		"pos": b.get("target_pos", Vector2(-1.5, -15.2)) as Vector2,
		"warp_pos": b.get("warp_pos", Vector2(-0.5, -10.8)) as Vector2,
		"active": true, "progress_ratio": clampf(float(bounty_progress) / float(btgt), 0.0, 1.0), "status": "bounty_active",
	}


func _spawn_world_loot_drops(mpos: Vector2, lv: int, is_elite: bool, is_boss: bool, is_golden_rare: bool = false) -> void:
	var count: int = 4 if (is_boss or is_golden_rare) else (2 if is_elite else 1)
	var base_gold: int = (520 if is_boss else ((10 + lv * 3) * 5 if is_golden_rare else (65 if is_elite else 10 + lv * 3)))
	# Auto-collect Portal Boss gold immediately on kill so ranged players NEVER lose 520 G if recalling or closing!
	if is_boss and base_gold > 0:
		gain_exp_and_gold(0, base_gold, mpos)
		base_gold = 0
	for i in range(count):
		if _loot_drops.size() >= 30:
			var old: Dictionary = _loot_drops.pop_front()
			hero_gold += int(old.get("gold", 0))
			_dirty_save = true
		var ang: float = _spawn_rng.randf_range(0.0, TAU)
		var rad: float = _spawn_rng.randf_range(0.45, 1.35)
		var raw_p: Vector2 = mpos + Vector2(cos(ang), sin(ang)) * rad
		var p_ok: Vector2 = ChunkData.resolve_walkable_pos(mpos, raw_p, 0.30)
		var drop_kind: String = "gold"
		if (is_boss or is_golden_rare) and i == 0:
			drop_kind = "rare_beam"
		elif (is_boss or is_elite or is_golden_rare) and i == 1:
			drop_kind = "rune"
		_loot_drops.append({
			"pos": p_ok,
			"y": ChunkData.sample_walkable_y(p_ok.x, p_ok.y),
			"kind": drop_kind,
			"beam_col": Color(0.88, 0.44, 1.00) if is_boss else Color(1.00, 0.86, 0.22),
			"gold": maxi(5, int(round(float(base_gold) / float(count)))),
			"age": 0.0,
		})
	# Real Zone-Based Crafting Material Drops (6 authentic EquipmentRegistry materials -> usable in Bag & Blacksmith Forge!)
	if sim != null and pvp_mode == 0:
		var z_d: Dictionary = ChunkData.get_zone_at(mpos.x, mpos.y)
		var zid_m: String = str(z_d.get("id", ""))
		var mat_id: String = "emerald_wood"
		if zid_m.contains("jungle") or zid_m.contains("rift"):
			mat_id = "moon_talisman"
		elif zid_m.contains("lagoon") or zid_m.contains("cove") or zid_m.contains("harbor"):
			mat_id = "gold_scale"
		elif zid_m.contains("cascade") or zid_m.contains("mountain") or zid_m.contains("cavern") or mpos.x > 25.0:
			mat_id = "steam_crystal"
		var mat_qty: int = 4 if is_boss else (3 if is_golden_rare else (2 if is_elite else (1 if _spawn_rng.randf() < 0.72 else 0)))
		if mat_qty > 0:
			materials[mat_id] = int(materials.get(mat_id, 0)) + mat_qty
			_dirty_save = true
			var m_meta: Dictionary = EquipReg.MATS.get(mat_id, {}) as Dictionary
			if not m_meta.is_empty():
				sim._spawn_dmg_num(mpos + Vector2(0.0, -0.45), "+%d %s" % [mat_qty, str(m_meta["name_th"])], m_meta["col"] as Color, false)
		if is_boss:
			materials["weapon_stone"] = int(materials.get("weapon_stone", 0)) + 2
			materials["armor_stone"] = int(materials.get("armor_stone", 0)) + 2
			_dirty_save = true
		elif is_golden_rare or is_elite or _spawn_rng.randf() < 0.16:
			var st_drop: String = "weapon_stone" if (_spawn_rng.randf() < 0.5) else "armor_stone"
			materials[st_drop] = int(materials.get(st_drop, 0)) + 1
			if is_golden_rare:
				var st_meta: Dictionary = EquipReg.MATS.get(st_drop, {}) as Dictionary
				sim._spawn_dmg_num(mpos + Vector2(0.0, -0.85), "★ +1 %s!" % str(st_meta.get("name_th", "หินหลอม")), Color(1.00, 0.90, 0.30), true)
			_dirty_save = true
	# Batch H: Drop Authentic PvP/Arena Stackable Glowing Buff Orbs (7 types Lv.1->3 + Prismatic Boss Jackpot!)
	if sim != null and pvp_mode == 0:
		var orb_cnt: int = 2 if is_golden_rare else (1 if (is_boss or is_elite or (_spawn_rng.randf() < 0.48)) else 0)
		for oi in range(orb_cnt):
			if sim.loot_drops.size() >= 18:
				break
			var b_ang: float = _spawn_rng.randf_range(0.0, TAU)
			var b_pos: Vector2 = ChunkData.resolve_walkable_pos(mpos, mpos + Vector2(cos(b_ang), sin(b_ang)) * (1.15 + float(oi) * 0.45), 0.35)
			if is_boss:
				sim.loot_drops.append({
					"kind": "slot_box_jackpot", "pos": b_pos, "col": Color(1.0, 0.88, 0.24),
					"life": 30.0, "age": 0.0,
				})
			else:
				var bdef: Dictionary = RouletteBuff.roll_weighted_buff_static(_spawn_rng)
				sim.loot_drops.append({
					"kind": "slot_box", "buff_id": str(bdef["id"]), "pos": b_pos,
					"col": bdef["col"] as Color, "life": 28.0, "age": 0.0,
				})


func _tick_loot_drops(dt: float, hp_pos: Vector2) -> void:
	var collected_gold: int = 0
	for i in range(_loot_drops.size() - 1, -1, -1):
		var dr: Dictionary = _loot_drops[i]
		dr["age"] = float(dr["age"]) + dt
		var dp: Vector2 = dr["pos"] as Vector2
		var dist: float = dp.distance_to(hp_pos)
		if dist < 3.4:
			# Magnetic swoop straight into Hero!
			var pull_p: Vector2 = dp.lerp(hp_pos, minf(1.0, dt * 11.5))
			dr["pos"] = pull_p
			dr["y"] = ChunkData.sample_walkable_y(pull_p.x, pull_p.y)
			if pull_p.distance_to(hp_pos) < 0.85:
				collected_gold += int(dr["gold"])
				_loot_drops.remove_at(i)
				continue
		if float(dr["age"]) >= 35.0:
			_loot_drops.remove_at(i)
	# Magnetic swoop for glowing Buff Orbs in `sim.loot_drops` within 3.2m (after 0.42s pop-out bounce!)
	if sim != null:
		for sld in sim.loot_drops:
			var sk_l: String = str(sld.get("kind", ""))
			if sk_l in ["slot_box", "slot_box_jackpot"] and float(sld.get("age", 0.0)) >= 0.42:
				var sp_l: Vector2 = sld["pos"] as Vector2
				if sp_l.distance_to(hp_pos) < 3.2:
					sld["pos"] = sp_l.lerp(hp_pos, minf(1.0, dt * 9.5))
	if collected_gold > 0:
		hero_gold += collected_gold
		_dirty_save = true
		sim._spawn_dmg_num(hp_pos, "+%d G" % collected_gold, Color(1.00, 0.90, 0.22), false, false, "gold")
		if combat_audio != null and not combat_audio.muted:
			combat_audio.play_sfx("ui_click")

	# Sync split pooled 3D meshes (dedicated opaque coin/rune pool + dedicated additive beam pool -> ZERO transparency pipeline switches!)
	if _loot_root == null:
		return
	var opaque_drops: Array[Dictionary] = []
	var beam_drops: Array[Dictionary] = []
	for dr_s in _loot_drops:
		if str(dr_s.get("kind", "")) == "rare_beam":
			beam_drops.append(dr_s)
		else:
			opaque_drops.append(dr_s)
	var need_op: int = opaque_drops.size()
	while _loot_pool.size() < need_op:
		var mi := MeshInstance3D.new()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
		mat.emission_enabled = true
		mat.emission_energy_multiplier = 2.2
		mi.material_override = mat
		_loot_root.add_child(mi)
		_loot_pool.append(mi)
	for i in range(_loot_pool.size()):
		var mi: MeshInstance3D = _loot_pool[i]
		if i >= need_op:
			mi.visible = false
			continue
		var dr: Dictionary = opaque_drops[i]
		var dp: Vector2 = dr["pos"] as Vector2
		var is_rune: bool = (str(dr["kind"]) == "rune")
		mi.visible = true
		mi.mesh = _rune_mesh if is_rune else _coin_mesh
		mi.scale = Vector3.ONE
		var bob: float = 0.34 + 0.12 * sin(_time_acc * 4.5 + float(i) * 1.1)
		mi.position = Vector3(dp.x, float(dr["y"]) + bob, dp.y)
		mi.rotation = Vector3(0.0 if is_rune else PI * 0.5, _time_acc * 3.2 + float(i), 0.0)
		var col: Color = Color(0.84, 0.42, 1.00) if is_rune else Color(1.00, 0.84, 0.22)
		var mat: StandardMaterial3D = mi.material_override as StandardMaterial3D
		mat.albedo_color = col.lightened(0.25)
		mat.emission = col
	var need_bm: int = beam_drops.size()
	while _loot_beam_pool.size() < need_bm:
		var bmi := MeshInstance3D.new()
		bmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bmi.mesh = _beam_mesh
		var bmat := StandardMaterial3D.new()
		bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		bmat.emission_enabled = true
		bmat.emission_energy_multiplier = 2.6
		bmi.material_override = bmat
		_loot_root.add_child(bmi)
		_loot_beam_pool.append(bmi)
	for bi in range(_loot_beam_pool.size()):
		var bmi: MeshInstance3D = _loot_beam_pool[bi]
		if bi >= need_bm:
			bmi.visible = false
			continue
		var bdr: Dictionary = beam_drops[bi]
		var bdp: Vector2 = bdr["pos"] as Vector2
		bmi.visible = true
		var pulse_s: float = 0.88 + 0.16 * sin(_time_acc * 5.0 + float(bi))
		bmi.scale = Vector3(pulse_s, 1.0, pulse_s)
		bmi.position = Vector3(bdp.x, float(bdr["y"]) + 2.6, bdp.y)
		bmi.rotation = Vector3(0.0, _time_acc * 1.4, 0.0)
		var bcol: Color = bdr.get("beam_col", Color(1.00, 0.86, 0.22)) as Color
		var bmat: StandardMaterial3D = bmi.material_override as StandardMaterial3D
		bmat.albedo_color = Color(bcol.r, bcol.g, bcol.b, 0.42)
		bmat.emission = bcol


func apply_class_loadout(idx: int, is_init: bool = false) -> Dictionary:
	var next_idx: int = clampi(idx, 0, CLASS_LOADOUTS.size() - 1)
	if not is_init and sim != null:
		# Pressing the currently active class key [1..5] NEVER wipes Mix-and-Match gear or desyncs the 3D rig!
		if next_idx == active_class_idx:
			return get_active_loadout_dict()
		var chk: Dictionary = can_swap_gear()
		if not bool(chk["ok"]):
			if str(chk["reason"]) != "cooldown":
				sim._spawn_dmg_num(sim.hero["pos"] as Vector2, str(chk["msg"]), Color(1.0, 0.78, 0.28), false)
			return get_active_loadout_dict()
		_last_class_swap_t = _time_acc
	active_class_idx = next_idx
	var ld: Dictionary = CLASS_LOADOUTS[active_class_idx]
	if (not is_init) or (not _has_saved_custom_gear):
		equipped_gear["weapon"] = str(ld["wid"])
		equipped_gear["head"] = str(ld["hid"])
		equipped_gear["chest"] = str(ld["cid"])
		equipped_gear["boots"] = str(ld["bid"])
		equipped_gear["pet"] = str(ld.get("pet", "clockwork_parrot"))
	_sync_equipped_gear_to_sim(is_init)
	if not is_init:
		save_progress()
	return get_active_loadout_dict()


func _sync_equipped_gear_to_sim(is_init: bool) -> void:
	var ld: Dictionary = get_active_loadout_dict()
	var wid: String = str(ld["wid"])
	var hid: String = str(ld["hid"])
	var cid: String = str(ld["cid"])
	var bid: String = str(ld["bid"])
	var mid: String = str(ld["mid"])
	var pid: String = str(ld["pet"])
	if sim != null:
		var old_hp_i: int = int(sim.hero.get("hp", 1000))
		var old_max_i: int = maxi(1, int(sim.hero.get("max_hp", 1000)))
		var old_hp_pct: float = clampf(float(old_hp_i) / float(old_max_i), 0.0, 1.0)
		var old_gauge: float = float(sim.hero.get("mech_gauge", 0.0))
		var was_alive_sw: bool = bool(sim.hero.get("alive", true)) and old_hp_i > 0
		sim.craft_sim.equipped["weapon"]["item_id"] = wid
		sim.craft_sim.equipped["head"]["item_id"] = hid
		sim.craft_sim.equipped["chest"]["item_id"] = cid
		sim.craft_sim.equipped["boots"]["item_id"] = bid
		if sim.craft_sim.equipped.has("pet"):
			sim.craft_sim.equipped["pet"]["item_id"] = pid
		sim.hero["weapon_id"] = wid
		sim.hero["head_id"] = hid
		sim.hero["chest_id"] = cid
		sim.hero["boots_id"] = bid
		sim.hero["mech_id"] = mid
		sim.hero["pet_id"] = pid
		sim.hero["mech_active_t"] = 0.0
		sim.hero["mech_transform_t"] = 0.0
		# Purge class-specific defensive/channel/zone/projectile states on swap so Tank shields/Heal Zones NEVER carry over!
		if not is_init:
			sim.hero["shield"] = 0.0
			sim.hero["buff_dr_t"] = 0.0
			sim.hero["buff_bastion_t"] = 0.0
			sim.hero["buff_anchor_t"] = 0.0
			sim.hero["buff_lifesteal_t"] = 0.0
			sim.hero["buff_frenzy_t"] = 0.0
			sim.hero["buff_next_hit_t"] = 0.0
			sim.hero["buff_vanish_t"] = 0.0
			sim.hero["buff_dash_sprint_t"] = 0.0
			sim.hero["buff_medic_sprint_t"] = 0.0
			sim.hero["cc_immune_t"] = 0.0
			sim.hero["whirlwind_t"] = 0.0
			sim.hero["whirlwind_dur"] = 0.0
			sim.hero["pending_dash_cast"] = {}
			sim.hero["buffered_skill"] = -1
			sim.hero["buffered_t"] = 0.0
			for ci_sw in range(sim.active_channels.size() - 1, -1, -1):
				var ch_sw: Dictionary = sim.active_channels[ci_sw] as Dictionary
				var co_sw = ch_sw.get("owner_ref", null)
				if (co_sw is Dictionary and int((co_sw as Dictionary).get("uid", -1)) == 0) or int(ch_sw.get("owner_uid", -1)) == 0:
					sim.active_channels.remove_at(ci_sw)
			for hz_sw in range(sim.heal_zones.size() - 1, -1, -1):
				var hzd: Dictionary = sim.heal_zones[hz_sw] as Dictionary
				if int(hzd.get("owner_uid", 0)) == 0:
					sim.heal_zones.remove_at(hz_sw)
			for rz_sw in range(sim.rain_zones.size() - 1, -1, -1):
				var rzd: Dictionary = sim.rain_zones[rz_sw] as Dictionary
				if int(rzd.get("owner_uid", 0)) == 0:
					sim.rain_zones.remove_at(rz_sw)
			for pr_sw in range(sim.projectiles.size() - 1, -1, -1):
				var prd: Dictionary = sim.projectiles[pr_sw] as Dictionary
				if int(prd.get("owner_uid", -1)) == 0:
					sim.projectiles.remove_at(pr_sw)
			for vi_sw in range(sim.skill_vfx.size() - 1, -1, -1):
				var sv_sw: Dictionary = sim.skill_vfx[vi_sw] as Dictionary
				if str(sv_sw.get("kind", "")) == "whirlwind" and int(sv_sw.get("owner_uid", -1)) == 0:
					sim.skill_vfx.remove_at(vi_sw)
		sim.sync_hero_stats_from_gear(is_init)
		_apply_level_stat_bonus()
		if is_init:
			sim.hero["hp"] = int(sim.hero["max_hp"])
			sim.hero["mech_gauge"] = 0.0
			sim.hero["overdrive"] = 0.0
		else:
			sim.hero["mech_gauge"] = old_gauge
			if not was_alive_sw:
				sim.hero["hp"] = 0
				sim.hero["alive"] = false
			else:
				var sc_hp: int = int(floor(float(sim.hero["max_hp"]) * old_hp_pct))
				sim.hero["hp"] = clampi(sc_hp if old_hp_i > 1 else 1, 1, int(sim.hero["max_hp"]))
	refresh_hotbar_icons()


func sync_quality_tier(tier: int) -> void:
	## Enforces 5-Tier MLBB VFX, independent Character Outline & Shadow Mode budgets inside AnimeSkillVfx3D & 3D Monster/PvP Rigs!
	_quality_tier = clampi(tier, 0, 4)
	var preset_q: Dictionary = PerfProfile.get_effective_preset(_quality_tier)
	var lite_vfx: bool = (_quality_tier <= PerfProfile.Tier.LOW) or PerfProfile.vfx_dim_others_enabled
	var allow_char_out: bool = PerfProfile.char_outline_enabled
	var allow_mob_sh: bool = bool(preset_q.get("shadow_cast_mobs", false))
	var show_blobs: bool = (PerfProfile.shadow_mode_active >= PerfProfile.ShadowMode.BLOB)
	AnimeSkillVfx3DScript.force_lite_vfx = lite_vfx
	AnimeSkillVfx3DScript.mobile_cool_vfx = lite_vfx
	var mob_sh: int = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if allow_mob_sh else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for uid in _mob_nodes.keys():
		var ent: Dictionary = _mob_nodes[uid]
		var r_m: Dictionary = ent.get("rig", {}) as Dictionary
		var r_nd: Node3D = r_m.get("root", null) as Node3D
		if r_nd != null and is_instance_valid(r_nd):
			_set_tree_cast_shadow(r_nd, mob_sh)
			if allow_char_out:
				RigLoader.ensure_subtree_char_outlines(r_nd)
			PerfProfile.apply_outline_budget_to_subtree(r_nd, allow_char_out)
		var sh_m: Node3D = ent.get("shadow", null) as Node3D
		if sh_m != null and is_instance_valid(sh_m):
			sh_m.visible = show_blobs
	var pvp_sh: int = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if (_quality_tier <= PerfProfile.Tier.LOW or pvp_mode >= 3) else mob_sh
	for puid in _pvp_nodes.keys():
		var pent: Dictionary = _pvp_nodes[puid]
		for rk in ["rig", "mech_rig"]:
			var r_p: Dictionary = pent.get(rk, {}) as Dictionary
			var p_nd: Node3D = r_p.get("root", null) as Node3D
			if p_nd != null and is_instance_valid(p_nd):
				_set_tree_cast_shadow(p_nd, pvp_sh)
				if allow_char_out:
					RigLoader.ensure_subtree_char_outlines(p_nd)
				PerfProfile.apply_outline_budget_to_subtree(p_nd, allow_char_out)
		var sh_p: Node3D = pent.get("shadow", null) as Node3D
		if sh_p != null and is_instance_valid(sh_p):
			sh_p.visible = show_blobs and (pvp_mode < 3)


func _build_chibi_proxy_mesh() -> ArrayMesh:
	## 1-Draw-Call stylized armored Chibi Fighter silhouette (replaces bare CapsuleMesh pill in 20v20 overflow!)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var add_part := func(m: Mesh, xform: Transform3D, tint: Color) -> void:
		var arr: Array = m.surface_get_arrays(0)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var idxs: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var nb: Basis = xform.basis.inverse().transposed()
		if idxs.size() > 0:
			for ii in idxs:
				st.set_color(tint)
				st.set_normal((nb * norms[ii]).normalized())
				st.add_vertex(xform * verts[ii])
		else:
			for vi in range(verts.size()):
				st.set_color(tint)
				st.set_normal((nb * norms[vi]).normalized())
				st.add_vertex(xform * verts[vi])
	# 1. Grounded shadow/stance disc (dark slate)
	var base_c := CylinderMesh.new(); base_c.top_radius = 0.34; base_c.bottom_radius = 0.36; base_c.height = 0.04; base_c.radial_segments = 10; base_c.rings = 1
	add_part.call(base_c, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.02, 0.0)), Color(0.18, 0.22, 0.28, 1.0))
	# 2. Tapered armored tunic / legs (deep team tint)
	var body_c := CylinderMesh.new(); body_c.top_radius = 0.19; body_c.bottom_radius = 0.25; body_c.height = 0.48; body_c.radial_segments = 8; body_c.rings = 1
	add_part.call(body_c, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.28, 0.0)), Color(0.84, 0.88, 0.94, 1.0))
	# 3. Shoulder pauldrons (bright metallic team accent)
	var sh_b := BoxMesh.new(); sh_b.size = Vector3(0.50, 0.14, 0.24)
	add_part.call(sh_b, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.48, 0.0)), Color(1.0, 1.0, 1.0, 1.0))
	# 4. Chibi helmeted head (crisp light-tinted sphere so silhouette reads instantly as a warrior!)
	var head_s := SphereMesh.new(); head_s.radius = 0.23; head_s.height = 0.44; head_s.radial_segments = 10; head_s.rings = 5
	add_part.call(head_s, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.74, 0.0)), Color(0.96, 0.94, 0.90, 1.0))
	# 5. Helmet visor crest + right-hand weapon blade (gives unmistakable forward facing!)
	var crest_b := BoxMesh.new(); crest_b.size = Vector3(0.08, 0.12, 0.26)
	add_part.call(crest_b, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.96, -0.02)), Color(1.0, 0.90, 0.56, 1.0))
	var wep_b := BoxMesh.new(); wep_b.size = Vector3(0.07, 0.52, 0.09)
	add_part.call(wep_b, Transform3D(Basis(Vector3.RIGHT, -0.32), Vector3(0.30, 0.46, 0.14)), Color(0.92, 0.96, 1.0, 1.0))
	return st.commit()


func _setup_pvp_proxy_mm() -> void:
	## 1-Draw-Call MultiMesh for AOI overflow PvP fighters (stylized Chibi Armored Fighter silhouette for 20v20-200v200!)
	var fighter_mesh: ArrayMesh = _build_chibi_proxy_mesh()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.72
	mat.metallic = 0.12
	mat.emission_enabled = true
	mat.emission = Color(0.10, 0.13, 0.18)
	mat.emission_energy_multiplier = 0.28
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = fighter_mesh
	mm.instance_count = 64
	mm.visible_instance_count = 0
	_pvp_proxy_mm = MultiMeshInstance3D.new()
	_pvp_proxy_mm.name = "WorldPvPProxyOverflowMM"
	_pvp_proxy_mm.multimesh = mm
	_pvp_proxy_mm.material_override = mat
	_pvp_proxy_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pvp_proxy_mm.custom_aabb = AABB(Vector3(-30.0, -4.0, -32.0), Vector3(115.0, 20.0, 62.0))
	_pvp_root.add_child(_pvp_proxy_mm)


func _clear_pvp_bots() -> void:
	if sim != null:
		for al_c in sim.party_allies:
			al_c["alive"] = false
		sim.party_allies.clear()
		for i in range(sim.monsters.size() - 1, -1, -1):
			if bool(sim.monsters[i].get("is_player_fighter", false)):
				sim.monsters[i]["alive"] = false
				sim.monsters.remove_at(i)
		sim._spatial_ready = false
	for uid in _pvp_nodes.keys():
		var anc: Node3D = _pvp_nodes[uid].get("anchor") as Node3D
		if anc != null and is_instance_valid(anc):
			anc.queue_free()
	_pvp_nodes.clear()
	_pvp_proxy_uids.clear()
	_unit_hp_fx.clear()
	_bot_atk_seen.clear()
	if _pvp_proxy_mm != null and _pvp_proxy_mm.multimesh != null:
		_pvp_proxy_mm.multimesh.visible_instance_count = 0


func _clear_pve_monsters() -> void:
	if sim != null:
		for i in range(sim.monsters.size() - 1, -1, -1):
			if not bool(sim.monsters[i].get("is_player_fighter", false)):
				sim.monsters[i]["alive"] = false
				sim.monsters.remove_at(i)
		sim._spatial_ready = false
	for uid in _mob_nodes.keys():
		var anc: Node3D = _mob_nodes[uid].get("anchor") as Node3D
		if anc != null and is_instance_valid(anc):
			anc.queue_free()
	_mob_nodes.clear()
	_active_boss_uid = -1


func _is_pvp_spawn_valid(p: Vector2, ref_elev_y: float = -9999.0) -> bool:
	if not ChunkData.is_clear_of_colliders(p, 0.58):
		return false
	if CAMP_SAFE_RECT.has_point(p):
		return false
	# Never spawn PvP fighters jammed on the narrow 4.16m Arched Bridge or mid-staircase!
	if ChunkData.is_on_valley_bridge(p.x, p.y):
		return false
	if ChunkData.stair_surface_y(p.x, p.y) > -100.0:
		return false
	var sy: float = ChunkData.sample_walkable_y(p.x, p.y)
	if sy < ChunkData.WATER_LEVEL_Y + 0.22:
		return false
	if ref_elev_y > -9000.0 and absf(sy - ref_elev_y) > 1.8:
		return false
	return true


func _pick_walkable_near(rng: RandomNumberGenerator, center: Vector2, spread: float, ref_elev_y: float = -9999.0) -> Vector2:
	for _t in range(48):
		var cand: Vector2 = center + Vector2(rng.randf_range(-spread, spread), rng.randf_range(-spread, spread))
		if _is_pvp_spawn_valid(cand, ref_elev_y):
			var rp: Vector2 = ChunkData.resolve_walkable_pos(cand, cand, 0.58)
			if _is_pvp_spawn_valid(rp, ref_elev_y):
				return rp
	# Expanding-radius deterministic ring search so narrow coves/plateaus NEVER fall back into water, obstacles, or wrong tier!
	for ring_r in [1.8, 3.4, 5.4, 7.8, 10.8, 14.0]:
		for ai in range(16):
			var ang: float = float(ai) * (TAU / 16.0)
			var c2: Vector2 = center + Vector2(cos(ang) * ring_r, sin(ang) * ring_r)
			if _is_pvp_spawn_valid(c2, ref_elev_y):
				var rp2: Vector2 = ChunkData.resolve_walkable_pos(c2, c2, 0.58)
				if _is_pvp_spawn_valid(rp2, ref_elev_y):
					return rp2
	if _is_pvp_spawn_valid(center, ref_elev_y):
		return ChunkData.resolve_walkable_pos(center, center, 0.58)
	# Elevation-aware guaranteed dry open fallback (NEVER teleports Tier 1/2 units 39m down to East Meadow!)
	if ref_elev_y >= 5.8:
		return Vector2(66.5, -21.5)
	if ref_elev_y >= 2.2:
		return Vector2(66.5, -6.5)
	return Vector2(13.5, -14.5)


func _clear_transient_combat_fx() -> void:
	## Wipes stale telegraphs, projectiles, channels, rain/heal zones, pending attacks, visual multi-hits & loot cleanly on PvP mode switch / rematch / boss summon!
	locked_target_uid = -1
	_lock_was_auto = false
	_world_heal_arcs.clear()
	if sim != null:
		sim.skill_vfx.clear()
		sim.slash_fx.clear()
		sim.projectiles.clear()
		sim.telegraphs.clear()
		sim.heal_zones.clear()
		sim.rain_zones.clear()
		sim.hit_sparks.clear()
		sim.damage_numbers.clear()
		sim.dying_mobs.clear()
		sim.pending_attacks.clear()
		sim.pending_visual_hits.clear()
		sim._ro_combo_tracker.clear()
		sim.active_channels.clear()
		sim.loot_drops.clear()
		sim.buff_orbs.clear()


func _reset_fighter_respawn_state(u: Dictionary) -> void:
	u["alive"] = true
	u["hp"] = int(u["max_hp"])
	u["shield"] = 0.0
	u["shield_t"] = 0.0
	u["mech_active_t"] = 0.0
	u["mech_transform_t"] = 0.0
	u["was_mech_active"] = false
	u["overdrive_active_t"] = 0.0
	u["mech_shield"] = 0.0
	u["mech_shield_max"] = 0.0
	u["stun_t"] = 0.0; u["slow_t"] = 0.0; u["heavy_slow_t"] = 0.0
	u["anti_heal_t"] = 0.0; u["armor_break_t"] = 0.0; u["taunted_t"] = 0.0; u["taunt_t"] = 0.0
	u["buff_vanish_t"] = 0.0; u["cc_dr_stack"] = 0; u["cc_dr_t"] = 0.0; u["cc_immune_t"] = 0.0
	u["buff_dr_t"] = 0.0; u["buff_bastion_t"] = 0.0; u["buff_anchor_t"] = 0.0
	u["buff_lifesteal_t"] = 0.0; u["buff_frenzy_t"] = 0.0; u["buff_next_hit_t"] = 0.0
	u["buff_dash_sprint_t"] = 0.0; u["buff_medic_sprint_t"] = 0.0; u["buff_swift_t"] = 0.0
	u["aura_blood_t"] = 0.0; u["aura_aegis_t"] = 0.0; u["aura_haste_t"] = 0.0; u["aura_grace_t"] = 0.0; u["aura_bastion_t"] = 0.0
	u["slide_t"] = 0.0; u["slide_vel"] = Vector2.ZERO
	u["whirlwind_t"] = 0.0; u["whirlwind_dur"] = 0.0; u["stand_left"] = 0.0; u["swing_lock_t"] = 0.0
	u["pending_dash_cast"] = {}; u["buffered_skill"] = -1; u["buffered_t"] = 0.0
	u["last_hit_uid"] = -1; u["last_hit_t"] = -99.0; u["hero_hit_t"] = -99.0
	u["respawn_t"] = 0.0


func despawn_portal_boss(reason_toast: String = "") -> void:
	## Cleanly despawns an active Portal Boss on Hero death or Camp Waystone escape so Boss HP bar & battle BGM never stick!
	if _active_boss_uid < 0 or sim == null:
		return
	var buid: int = _active_boss_uid
	_active_boss_uid = -1
	for i in range(sim.monsters.size() - 1, -1, -1):
		if int(sim.monsters[i]["uid"]) == buid:
			sim.monsters[i]["alive"] = false
			sim.monsters.remove_at(i)
			sim._spatial_ready = false
			break
	if locked_target_uid == buid:
		locked_target_uid = -1
	if _mob_nodes.has(buid):
		var oa: Node3D = _mob_nodes[buid].get("anchor") as Node3D
		if oa != null and is_instance_valid(oa):
			oa.queue_free()
		_mob_nodes.erase(buid)
	_unit_hp_fx.erase("u_%d" % buid)
	for ti in range(sim.telegraphs.size() - 1, -1, -1):
		if int(sim.telegraphs[ti].get("owner_uid", -998)) == buid:
			sim.telegraphs.remove_at(ti)
	if pvp_mode == 0:
		_sync_world_bgm("world_gothic")
	if not reason_toast.is_empty():
		show_toast(reason_toast, Color(1.00, 0.72, 0.36), 2.4)


func _refresh_toast_anchor() -> void:
	if _toast_panel == null:
		return
	# Keep Mobile PvE toast cleanly below Boss HP Bar, Target Info Pill & 5-Wave Gauntlet Banner + safe_t!
	var mob_top: float = 144.0 if pvp_mode > 0 else (130.0 if gauntlet_active else 100.0)
	_toast_panel.offset_top = (mob_top + _mob_safe_t) if _is_mobile_ui else (164.0 if gauntlet_active else 184.0)
	_toast_panel.offset_bottom = (mob_top + 34.0 + _mob_safe_t) if _is_mobile_ui else (204.0 if gauntlet_active else 224.0)


func get_pvp_win_score() -> int:
	return PVP_WIN_SCORES[clampi(pvp_mode, 0, PVP_WIN_SCORES.size() - 1)]


func can_change_pvp_mode(next_mode: int, hero_cur_pos: Vector2) -> Dictionary:
	## Anti-Exploit Lock: blocks mid-combat boss-wipe, dead instant-revive & PvP 1->2 free-heal/CD-reset!
	if sim == null or sim.hero.is_empty():
		return {"ok": true, "reason": ""}
	if next_mode == 0 and pvp_match_finished:
		return {"ok": true, "reason": ""}
	if not bool(sim.hero.get("alive", true)):
		return {"ok": false, "reason": "ต้องรอคืนชีพก่อนจึงจะสลับโหมด PvP ได้!"}
	var in_camp: bool = CAMP_SAFE_RECT.has_point(hero_cur_pos) and pvp_mode == 0
	if in_camp:
		return {"ok": true, "reason": ""}
	var ooc_sec: float = sim.sim_time - float(sim.hero.get("last_combat_t", -99.0))
	if ooc_sec < 5.0:
		var wait_s: int = maxi(1, int(ceil(5.0 - ooc_sec)))
		return {"ok": false, "reason": "ห้ามสลับโหมด PvP กลางศึก! รอหลุดต่อสู้ %d วิ ก่อน" % wait_s}
	return {"ok": true, "reason": ""}


func set_pvp_mode(mode: int, hero_cur_pos: Vector2) -> Dictionary:
	## Cycles Open-World PvP Bot Clash: 0=PvE Monsters, 1=1v1, 2=5v5, 3=20v20 (real HumanFighterBrain + AOI Crowd Priority!)
	var prev_mode: int = pvp_mode
	var next_mode: int = clampi(mode, 0, PVP_MODE_SIZES.size() - 1)
	if prev_mode == 0 and next_mode > 0 and sim != null:
		var h_snap_hp: float = float(sim.hero.get("hp", 1)) / maxf(1.0, float(sim.hero.get("max_hp", 1)))
		_pve_snapshot = {
			"hp_ratio": clampf(h_snap_hp, 0.05, 1.0),
			"skill_cds": (sim.hero.get("skill_cds", [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]) as Array).duplicate(),
			"mech_gauge": float(sim.hero.get("mech_gauge", 0.0)),
		}
	pvp_mode = next_mode
	_clear_pvp_bots()
	_clear_transient_combat_fx()
	pvp_blue_score = 0
	pvp_red_score = 0
	pvp_match_finished = false
	pvp_winner = ""
	_pvp_result_pending = {}
	_hero_pvp_dead_counted = false
	_hero_pvp_streak = 0
	_pvp_hero_engaged = false
	if sim != null:
		sim.combat_started = true
		sim.fight_elapsed = 0.0
		_pvp_start_hero_dmg = sim.total_hero_dmg
		_pvp_start_hero_heal = float(sim.get("total_hero_heal")) if sim.get("total_hero_heal") != null else 0.0
	var per_side: int = PVP_MODE_SIZES[pvp_mode]
	var teleport_hero: Vector2 = Vector2(-9999.0, -9999.0)
	# [TEST_BOT] When test bots are disabled for live multiplayer, stay cleanly in PvE mode.
	if per_side > 0 and not EquipReg.TEST_BOTS_ENABLED:
		pvp_mode = 0
		per_side = 0
		show_toast("ปิดระบบบอททดสอบอยู่", Color(0.98, 0.76, 0.36), 2.4)

	if per_side <= 0:
		ChunkData.pvp_active_flag = false
		sim.gvg_sim.active = false
		sim.gvg_sim.open_world_mode = false
		sim.force_pvp_cooldowns = false
		sim.island_mode = true
		sim.safe_zone_rect = CAMP_SAFE_RECT
		sim.hero["pvp_equalized"] = false
		if sim.ro_stats != null:
			sim.ro_stats.force_all_ones = false
		sim.sync_hero_stats_from_gear(true)
		_apply_level_stat_bonus()
		# Always revive cleanly & scrub PvP Mech/CC/debuffs when exiting PvP, restoring pre-PvP HP/CDs so toggling PvP is NEVER a free heal!
		_reset_fighter_respawn_state(sim.hero)
		_hero_revive_t = 0.0
		if not _pve_snapshot.is_empty():
			sim.hero["hp"] = clampi(int(round(float(sim.hero["max_hp"]) * float(_pve_snapshot.get("hp_ratio", 1.0)))), 1, int(sim.hero["max_hp"]))
			sim.hero["skill_cds"] = (_pve_snapshot.get("skill_cds", [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]) as Array).duplicate()
			sim.hero["mech_gauge"] = clampf(float(_pve_snapshot.get("mech_gauge", 0.0)), 0.0, 100.0)
			sim.hero["overdrive"] = float(sim.hero["mech_gauge"])
			sim.hero["mech_ready_announced"] = float(sim.hero["mech_gauge"]) >= 100.0
			_pve_snapshot = {}
		else:
			sim.hero["skill_cds"] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
		sim.hero["skill_cd_hold"] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
		if sim.monsters.is_empty():
			_init_world_monsters()
		if not active_companion_id.is_empty():
			recruit_camp_companion(active_companion_id, true)
		if _pvp_score_panel != null:
			_pvp_score_panel.visible = false
		if _quest_panel != null:
			_quest_panel.visible = not _is_mobile_ui
			_quest_panel.reset_size()
		if _mob_quest_pill != null:
			_mob_quest_pill.visible = _is_mobile_ui and (not _mob_menu_open)
		if _mob_quest_card != null:
			_mob_quest_card.visible = _is_mobile_ui and _mob_quest_expanded and (not _mob_menu_open)
		_refresh_toast_anchor()
		refresh_hotbar_icons()
		_refresh_slot_tooltips()
		return {"mode": pvp_mode, "label": PVP_MODE_NAMES[pvp_mode], "teleport": teleport_hero}

	# Entering PvP Clash Mode -> keep Hero's REAL Level/RO/Gear/Mastery build & scale PvP Bots to match Hero! (0% Mech Gauge start for ALL!)
	if gauntlet_active:
		cancel_rift_gauntlet("")
	ChunkData.pvp_active_flag = true
	_clear_pve_monsters()
	sim.gvg_sim.active = true
	sim.gvg_sim.open_world_mode = true
	sim.force_pvp_cooldowns = true
	sim.gvg_sim.winner = ""
	sim.island_mode = false
	sim.safe_zone_rect = Rect2()
	sim.hero["pvp_equalized"] = false
	if sim.ro_stats != null:
		sim.ro_stats.force_all_ones = false
	sim.sync_hero_stats_from_gear(true)
	_apply_level_stat_bonus()
	sim.hero["hp"] = int(sim.hero["max_hp"])
	_reset_fighter_respawn_state(sim.hero)
	sim.hero["mech_gauge"] = 0.0
	sim.hero["mech_overheat_t"] = 0.0
	sim.hero["overdrive"] = 0.0
	sim.hero["mech_ready_announced"] = false
	sim.hero["iframe_t"] = 2.0
	sim.hero["skill_cds"] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	sim.hero["skill_cd_hold"] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	refresh_hotbar_icons()
	_refresh_slot_tooltips()

	# Choose best nearby walkable dry battlefield at Hero's elevation (NEVER splits teams across narrow bridge, water, or wrong elevation!)
	var hero_ey: float = ChunkData.sample_walkable_y(hero_cur_pos.x, hero_cur_pos.y)
	var b_ctr: Vector2 = hero_cur_pos
	var r_ctr: Vector2 = hero_cur_pos + Vector2(11.0, 0.0)
	var target_ey: float = hero_ey
	var plateau_spread_cap: float = 99.0
	if CAMP_SAFE_RECT.has_point(hero_cur_pos):
		b_ctr = Vector2(-1.5, -14.5)
		r_ctr = Vector2(13.5, -14.5)
		teleport_hero = b_ctr
		sim.hero["pos"] = b_ctr
		target_ey = ChunkData.sample_walkable_y(b_ctr.x, b_ctr.y)
		sim.hero["elev_y"] = target_ey
	elif hero_ey >= 5.8 or (hero_cur_pos.x > 58.0 and hero_cur_pos.y < -15.5):
		# Tier 2 Ancient Cavern Summit (8.0m — also catches Upper Stairs B & C cleanly!)
		b_ctr = Vector2(61.8, -21.5)
		r_ctr = Vector2(72.0, -21.5)
		target_ey = ChunkData.TIER2_Y
		plateau_spread_cap = 2.2 if per_side <= 5 else 3.0
	elif hero_ey >= 2.2 and hero_cur_pos.x >= 50.0:
		# Tier 1 Mountain Plaza (4.0m — tight spread keeps all fighters off Sky Deck & Stairs A/B/C!)
		b_ctr = Vector2(61.8, -6.2)
		r_ctr = Vector2(71.2, -6.2)
		target_ey = ChunkData.TIER1_Y
		plateau_spread_cap = 2.0 if per_side <= 5 else 2.6
	elif hero_cur_pos.x >= 44.5:
		# Ground East Bank / Mountain Gate / South of Stair A (hero_ey < 2.2):
		# Keep BOTH teams on the SAME side of the Crystal Stream (NEVER route to Tier 1 or split across the 4.16m Bridge!)
		if per_side <= 5:
			b_ctr = Vector2(48.8, -4.0)
			r_ctr = Vector2(46.2, 4.8)
			plateau_spread_cap = 1.8
		else:
			# 20v20 (40 fighters) needs the spacious West Cascade Meadow instead of the 6m East Gate bank!
			b_ctr = Vector2(26.0, -11.5)
			r_ctr = Vector2(31.5, -1.5)
			plateau_spread_cap = 3.2
		target_ey = ChunkData.sample_walkable_y(b_ctr.x, b_ctr.y)
	elif hero_cur_pos.x > 25.0 and hero_cur_pos.x < 44.5:
		# Cascade Valley / Bridge / Waterfall Overlook: BOTH teams clash on wide West Valley Meadow (ZERO narrow bridge bottleneck!)
		b_ctr = Vector2(26.5, -11.2)
		r_ctr = Vector2(31.8, -1.2)
		target_ey = ChunkData.sample_walkable_y(b_ctr.x, b_ctr.y)
		plateau_spread_cap = 2.6 if per_side <= 5 else 3.4
	else:
		# Open Field / Dark Jungle / Lagoon Cove clash -> probe multiple candidate offsets on dry land outside Camp!
		var off_candidates: Array[Vector2] = [
			Vector2(11.5 if hero_cur_pos.x < 10.0 else -11.5, 0.0),
			Vector2(0.0, -11.5 if hero_cur_pos.y > 0.0 else 11.5),
			Vector2(-11.5, -6.0),
			Vector2(11.5, -8.0),
			Vector2(-9.5, 6.0),
			Vector2(0.0, -14.0),
		]
		var found_r: bool = false
		for off_v in off_candidates:
			var cand_r: Vector2 = Vector2(clampf(hero_cur_pos.x + off_v.x, -21.0, 22.0), clampf(hero_cur_pos.y + off_v.y, -19.0, 17.5))
			if _is_pvp_spawn_valid(cand_r, target_ey):
				r_ctr = cand_r
				found_r = true
				break
		if not found_r:
			# Safe Open-Meadow arena fallback when fighting from tight Harbor/Lagoon peninsula
			b_ctr = Vector2(-1.5, -14.5)
			r_ctr = Vector2(13.5, -14.5)
			teleport_hero = b_ctr
			sim.hero["pos"] = b_ctr
			target_ey = ChunkData.sample_walkable_y(b_ctr.x, b_ctr.y)
			sim.hero["elev_y"] = target_ey
	if not _is_pvp_spawn_valid(b_ctr, target_ey):
		b_ctr = _pick_walkable_near(_spawn_rng, b_ctr, 2.6, target_ey)
	if not _is_pvp_spawn_valid(r_ctr, target_ey):
		r_ctr = _pick_walkable_near(_spawn_rng, r_ctr, 3.2, target_ey)
	# Anti-Collapse & Anti-Split Guard: Blue & Red anchors MUST be 8.5..24.0m apart on the SAME elevation!
	var pair_dist: float = b_ctr.distance_to(r_ctr)
	var pair_dy: float = absf(ChunkData.sample_walkable_y(b_ctr.x, b_ctr.y) - ChunkData.sample_walkable_y(r_ctr.x, r_ctr.y))
	if pair_dist < 8.5 or pair_dist > 26.0 or pair_dy > 1.8:
		b_ctr = Vector2(-1.5, -14.5)
		r_ctr = Vector2(13.5, -14.5)
		target_ey = ChunkData.sample_walkable_y(b_ctr.x, b_ctr.y)
	if hero_cur_pos.distance_to(r_ctr) < 7.5 or hero_cur_pos.distance_to(b_ctr) > 4.5 or absf(hero_ey - target_ey) > 1.8:
		teleport_hero = b_ctr
		sim.hero["pos"] = b_ctr
		sim.hero["elev_y"] = ChunkData.sample_walkable_y(b_ctr.x, b_ctr.y)
	_pvp_anchor_blue = b_ctr
	_pvp_anchor_red = r_ctr

	# [TEST_BOT] Spawn (per_side - 1) Blue Allies + per_side Red Enemies: STRICT Lv.1 / ALL RO Stats = 1 / Tier 1 +0 / Random Class!
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var spread: float = minf(plateau_spread_cap, 2.0 if per_side == 1 else (3.4 if per_side == 5 else 4.8))

	var clash_mid: Vector2 = (b_ctr + r_ctr) * 0.5
	var b_ey: float = ChunkData.sample_walkable_y(b_ctr.x, b_ctr.y)
	var r_ey: float = ChunkData.sample_walkable_y(r_ctr.x, r_ctr.y)
	var bot_igns: Array[String] = EquipReg.pick_unique_test_bot_names(rng, per_side * 2)
	var ign_i: int = 0
	for bi in range(per_side - 1):
		var wid: String = EquipReg.pick_random_starter_weapon(rng)
		var bp: Vector2 = _pick_walkable_near(rng, b_ctr, spread, b_ey)
		var nm: String = bot_igns[ign_i]
		ign_i += 1
		var f: Dictionary = sim.gvg_sim._make_gvg_fighter(sim, "ally", wid, nm, bp, bi % 3, Color(0.24, 0.72, 1.0), false, 1, 0)
		f["is_gvg_fighter"] = false; f["is_player_fighter"] = true; f["is_test_bot"] = true; f["guild_side"] = "blue"
		f["home_pos"] = clash_mid; f["retreat_anchor"] = _pvp_anchor_blue; f["elev_y"] = ChunkData.sample_walkable_y(bp.x, bp.y)
		f["respawn_t"] = 0.0
		_apply_pvp_hero_matched_bot_stats(f)
		sim.party_allies.append(f)

	for ri in range(per_side):
		var wid_r: String = EquipReg.pick_random_starter_weapon(rng)
		var rp: Vector2 = _pick_walkable_near(rng, r_ctr, spread, r_ey)
		var nm_r: String = bot_igns[ign_i]
		ign_i += 1
		var fr: Dictionary = sim.gvg_sim._make_gvg_fighter(sim, "monster", wid_r, nm_r, rp, ri % 3, Color(1.0, 0.28, 0.34), false, 1, 0)
		fr["is_gvg_fighter"] = false; fr["is_player_fighter"] = true; fr["is_test_bot"] = true; fr["guild_side"] = "red"
		fr["home_pos"] = clash_mid; fr["retreat_anchor"] = _pvp_anchor_red; fr["elev_y"] = ChunkData.sample_walkable_y(rp.x, rp.y)
		fr["respawn_t"] = 0.0
		_apply_pvp_hero_matched_bot_stats(fr)
		sim.monsters.append(fr)

	if _pvp_score_panel != null:
		_pvp_score_panel.visible = true
	if _quest_panel != null:
		_quest_panel.visible = false
	if _mob_quest_pill != null:
		_mob_quest_pill.visible = false
	if _mob_quest_card != null:
		_mob_quest_expanded = false
		_mob_quest_card.visible = false
	_refresh_toast_anchor()
	sim._spawn_dmg_num(sim.hero["pos"] as Vector2, "◆ เปิดศึก PvP %s (พลังจริง Lv.%d · เป้า %d คิล · เกจหุ่น 0%%)!" % [PVP_MODE_NAMES[pvp_mode], hero_lv, get_pvp_win_score()], Color(0.42, 0.94, 1.0), true)
	# Friendly transparency notice if player's team stacks too many duplicate weapons in 5v5/20v20!
	if per_side >= 5 and sim != null and sim.gvg_sim != null:
		sim.gvg_sim.rebuild_mono_weapon_cache(sim)
		if sim.gvg_sim.get_mono_weapon_mult(sim, sim.hero) < 0.99:
			show_toast("◆ ทีมมีอาวุธซ้ำหลายตัว — สกิลซ้ำจะติด Same-Skill DR (คละสายจะได้บัพตี้ครบ!)", Color(1.0, 0.84, 0.34), 3.6)
	return {"mode": pvp_mode, "label": PVP_MODE_NAMES[pvp_mode], "teleport": teleport_hero}


func _make_blob_shadow_disc() -> MeshInstance3D:
	if _blob_shadow_mesh == null:
		_blob_shadow_mesh = QuadMesh.new()
		_blob_shadow_mesh.size = Vector2(2.05, 2.05)
	if _blob_shadow_mat == null:
		var sh := Shader.new()
		sh.code = """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
void fragment() {
	float d = length((UV - vec2(0.5)) * 2.0);
	float a = smoothstep(1.0, 0.16, d) * 0.42;
	if (a < 0.01) discard;
	ALBEDO = vec3(0.02, 0.03, 0.06);
	ALPHA = a;
}
"""
		_blob_shadow_mat = ShaderMaterial.new()
		_blob_shadow_mat.shader = sh
	var mi := MeshInstance3D.new()
	mi.mesh = _blob_shadow_mesh
	mi.material_override = _blob_shadow_mat
	mi.rotation_degrees.x = -90.0
	mi.position.y = 0.045
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _ensure_pvp_node_3d(f: Dictionary, is_blue: bool) -> void:
	var uid: int = int(f["uid"])
	if _pvp_nodes.has(uid) or _pvp_root == null:
		return
	var anc := Node3D.new()
	anc.name = "WorldPvP_%s_%d" % ["B" if is_blue else "R", uid]
	anc.scale = Vector3(ENTITY_SCALE, ENTITY_SCALE, ENTITY_SCALE)
	var p2: Vector2 = f["pos"] as Vector2
	anc.position = Vector3(p2.x, ChunkData.sample_walkable_y(p2.x, p2.y), p2.y)
	_pvp_root.add_child(anc)

	var wid: String = str(f.get("weapon_id", "cutlass"))
	var f_gender: String = str(f.get("gender", "m" if (uid % 2 == 0) else "f"))
	var arch: String = RigLoader.get_hero_archetype(wid, f_gender)
	var low_bot: bool = (_quality_tier == PerfProfile.Tier.ULTRA_LOW) or (pvp_mode >= 3)
	# On LOW_MOBILE or 20v20+ Wars, skip decorative cosmetic gear sub-meshes + outlines + shadows on bots -> cuts ~1,400 Draw Calls while keeping Hero 100% sharp!
	var rig: Dictionary = RigLoader.build_hero_rig(
		arch, wid, 0,
		"" if low_bot else str(f.get("head_id", "")),
		"" if low_bot else str(f.get("chest_id", "")),
		"" if low_bot else str(f.get("boots_id", "")),
		false, not is_blue
	)
	if rig.has("root") and is_instance_valid(rig["root"]):
		var r_nd: Node3D = rig["root"] as Node3D
		anc.add_child(r_nd)
		var eff_p_bot: Dictionary = PerfProfile.get_effective_preset(_quality_tier)
		if low_bot or not bool(eff_p_bot.get("shadow_cast_mobs", false)):
			_set_tree_cast_shadow(r_nd, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		PerfProfile.apply_outline_budget_to_subtree(r_nd, PerfProfile.char_outline_enabled)

	var ring: Node3D = GvgClassHud.create_team_ring_3d("blue" if is_blue else "red")
	ring.scale = Vector3(1.52, 1.0, 1.52)
	ring.position.y = 0.06
	anc.add_child(ring)
	var bsh: MeshInstance3D = _make_blob_shadow_disc()
	bsh.visible = (not low_bot)
	anc.add_child(bsh)
	_pvp_nodes[uid] = {
		"anchor": anc, "rig": rig, "mech_rig": {}, "in_mech_vis": false,
		"mech_id": str(f.get("mech_id", MechReg.get_mech_for_weapon(wid))),
		"ring": ring, "shadow": bsh, "is_blue": is_blue, "respawn_t": 0.0, "death_fade": 0.0,
	}


func _calc_world_mob_dmg(lv: int, cat: String, is_portal_boss: bool = false) -> float:
	## Balanced MMORPG monster damage: wild mobs stay strictly below Portal Bosses (Lv.19 normal=76.9 < 84.0 Cavern Boss)!
	if is_portal_boss:
		return 68.0 if lv <= 16 else 84.0
	if cat == "elite" or cat == "boss":
		return 30.0 + float(lv) * 3.5
	return 18.0 + float(lv) * 3.1


func summon_portal_boss(portal_kind: String) -> String:
	## Summons a balanced 3D Dungeon/Cavern World Boss right outside the Rift Portal or Ancient Cavern!
	if sim == null:
		return ""
	if pvp_mode != 0:
		set_pvp_mode(0, sim.hero["pos"] as Vector2)
	if gauntlet_active:
		cancel_rift_gauntlet("")
	# Block mid-fight re-summon exploit while an active Portal Boss is alive and engaged!
	if _active_boss_uid >= 0:
		var boss_live_in_fight: bool = false
		for m_chk in sim.monsters:
			if int(m_chk.get("uid", -1)) == _active_boss_uid and bool(m_chk.get("alive", false)):
				if (sim.sim_time - float(sim.hero.get("last_combat_t", -99.0))) < 5.0 or int(m_chk.get("hp", 0)) < int(m_chk.get("max_hp", 1)):
					boss_live_in_fight = true
				break
		if boss_live_in_fight:
			show_toast("◆ บอสกำลังต่อสู้อยู่! ปราบบอสก่อนจึงจะอัญเชิญใหม่ได้", Color(1.00, 0.72, 0.36), 2.4)
			return ""
		despawn_portal_boss("")
	_clear_transient_combat_fx()

	var is_rift: bool = (portal_kind == "rift")
	var bid: String = "millennial_takian_matron" if is_rift else "dread_mist_corsair"
	var bpos_raw: Vector2 = Vector2(-13.6, -9.6) if is_rift else Vector2(68.4, -21.4)
	var bpos: Vector2 = ChunkData.resolve_walkable_pos(bpos_raw, bpos_raw, 0.85)

	# Clear nearby wild adds within 11m of the boss arena so the player gets a clean, fair Boss Duel (no 5-mob dogpile!)
	for i in range(sim.monsters.size() - 1, -1, -1):
		var m_ex: Dictionary = sim.monsters[i]
		if bool(m_ex.get("is_player_fighter", false)) or bool(m_ex.get("is_portal_boss", false)):
			continue
		if (m_ex["pos"] as Vector2).distance_to(bpos) <= 11.0:
			var euid: int = int(m_ex["uid"])
			m_ex["alive"] = false
			sim.monsters.remove_at(i)
			sim._spatial_ready = false
			if _mob_nodes.has(euid):
				var ea: Node3D = _mob_nodes[euid].get("anchor") as Node3D
				if ea != null and is_instance_valid(ea): ea.queue_free()
				_mob_nodes.erase(euid)
			for sp in _mob_spawners:
				if int(sp["uid"]) == euid:
					sp["uid"] = -1
					sp["dead_t"] = -25.0 # Keep arena clear while fighting boss!

	var bm: Dictionary = sim.spawn_island_monster(bid, bpos, 11.5)
	var b_lv: int = 15 if is_rift else 20
	# Solo Camp Companion does NOT bloat Portal Boss HP (keeps recruiting companions 100% rewarding!)
	var comp_hp_m: float = 1.0
	bm["lv"] = b_lv
	bm["max_hp"] = int(round(float(4200 if is_rift else 6800) * comp_hp_m))
	bm["base_max_hp"] = bm["max_hp"]
	bm["hp"] = bm["max_hp"]
	bm["boss_affix"] = "lightning_tide" if is_rift else "cursed_echo"
	bm["dmg"] = _calc_world_mob_dmg(b_lv, "boss", true)
	bm["passive"] = false
	bm["leash_radius"] = 14.5
	bm["elev_y"] = ChunkData.sample_walkable_y(bpos.x, bpos.y)
	bm["world_scale"] = 1.42
	bm["is_portal_boss"] = true
	bm["dead_boss_t"] = 0.0
	_active_boss_uid = int(bm["uid"])
	_ensure_monster_node_3d(bm)
	sim._spawn_dmg_num(bpos, "▲ บอสปรากฏตัว: %s!" % str(bm["name_th"]), Color(1.0, 0.34, 0.42), true)
	if combat_audio != null and not combat_audio.muted:
		combat_audio.play_sfx("lightning")
	_sync_world_bgm("pvp_siege")
	return str(bm["name_th"])


static func format_gauntlet_time(sec: float) -> String:
	var s: float = maxf(0.0, sec)
	var mins: int = int(floor(s / 60.0))
	var rem: float = s - float(mins) * 60.0
	return "%02d:%04.1f" % [mins, rem]


func start_rift_gauntlet(portal_kind: String) -> bool:
	## 5-Wave Endgame Rift Gauntlet ("รอยแยกหอคอยเหล็กไหล"): unused 32-monster roster + Phase-2 Morphing Werewolf Boss + Lv.25 Vampire Lord!
	if sim == null:
		return false
	if pvp_mode != 0:
		set_pvp_mode(0, sim.hero["pos"] as Vector2)
	if _active_boss_uid >= 0:
		despawn_portal_boss("")
	if gauntlet_active:
		cancel_rift_gauntlet("")
	_clear_transient_combat_fx()
	var is_rift: bool = (portal_kind == "rift")
	var raw_c: Vector2 = Vector2(-13.6, -9.6) if is_rift else Vector2(68.4, -21.4)
	gauntlet_arena_center = ChunkData.resolve_walkable_pos(raw_c, raw_c, 0.85)
	gauntlet_portal_kind = portal_kind
	# Clear wild adds within 13.5m for a crisp arena showdown
	for i in range(sim.monsters.size() - 1, -1, -1):
		var m_ex: Dictionary = sim.monsters[i]
		if bool(m_ex.get("is_player_fighter", false)):
			continue
		if (m_ex["pos"] as Vector2).distance_to(gauntlet_arena_center) <= 13.5:
			var euid: int = int(m_ex["uid"])
			m_ex["alive"] = false
			sim.monsters.remove_at(i)
			sim._spatial_ready = false
			if _mob_nodes.has(euid):
				var ea: Node3D = _mob_nodes[euid].get("anchor") as Node3D
				if ea != null and is_instance_valid(ea): ea.queue_free()
				_mob_nodes.erase(euid)
			for sp in _mob_spawners:
				if int(sp["uid"]) == euid:
					sp["uid"] = -1
					sp["dead_t"] = -40.0
	gauntlet_active = true
	gauntlet_wave = 0
	gauntlet_elapsed = 0.0
	gauntlet_wave_delay = 0.20
	gauntlet_uids.clear()
	if _gauntlet_banner != null:
		_gauntlet_banner.visible = true
	_refresh_toast_anchor()
	_sync_world_bgm("pvp_siege")
	if combat_audio != null and not combat_audio.muted:
		combat_audio.play_sfx("lightning")
	show_toast("★ เปิดรอยแยกหอคอยเหล็กไหล 5 เวฟ! เอาชนะให้ครบเพื่อรับรางวัลใหญ่!", Color(0.96, 0.72, 1.00), 3.2)
	return true


func cancel_rift_gauntlet(reason_toast: String = "") -> void:
	if not gauntlet_active and gauntlet_uids.is_empty():
		return
	gauntlet_active = false
	gauntlet_wave = 0
	gauntlet_wave_delay = 0.0
	if sim != null:
		# Flush both active wave mobs AND any lingering dead Wave 1-3 gauntlet mobs (0 leaks!)
		for i in range(sim.monsters.size() - 1, -1, -1):
			var mg_c: Dictionary = sim.monsters[i]
			var muid_c: int = int(mg_c.get("uid", -1))
			if (muid_c in gauntlet_uids) or bool(mg_c.get("is_gauntlet_mob", false)):
				mg_c["alive"] = false
				sim.monsters.remove_at(i)
				sim._spatial_ready = false
				if _mob_nodes.has(muid_c):
					var oa: Node3D = _mob_nodes[muid_c].get("anchor") as Node3D
					if oa != null and is_instance_valid(oa): oa.queue_free()
					_mob_nodes.erase(muid_c)
				_unit_hp_fx.erase("u_%d" % muid_c)
				for ti in range(sim.telegraphs.size() - 1, -1, -1):
					if int(sim.telegraphs[ti].get("owner_uid", -999)) == muid_c:
						sim.telegraphs.remove_at(ti)
	gauntlet_uids.clear()
	if _gauntlet_banner != null:
		_gauntlet_banner.visible = false
	_refresh_toast_anchor()
	if _active_boss_uid < 0 and pvp_mode == 0:
		_sync_world_bgm("world_gothic")
	if not reason_toast.is_empty():
		show_toast("◆ " + reason_toast, Color(1.00, 0.70, 0.36), 2.8)


func _spawn_gauntlet_wave(wave_num: int) -> void:
	if sim == null or not gauntlet_active:
		return
	gauntlet_wave = wave_num
	gauntlet_uids.clear()
	var wave_title: String = ""
	var specs: Array[Dictionary] = []
	match wave_num:
		1:
			wave_title = "แนวหน้าหอคอยน้ำแข็ง"
			specs = [
				{"id": "steam_salt_golem", "lv": 12, "hp": 840, "dmg": 46.0, "sc": 1.12, "boss": false},
				{"id": "salt_crystal_crab", "lv": 12, "hp": 560, "dmg": 40.0, "sc": 1.00, "boss": false},
				{"id": "salt_crystal_crab", "lv": 12, "hp": 560, "dmg": 40.0, "sc": 1.00, "boss": false},
			]
		2:
			wave_title = "กองร้อยสุสานต้องสาป"
			specs = [
				{"id": "boxer_mudskipper", "lv": 15, "hp": 720, "dmg": 50.0, "sc": 1.00, "boss": false},
				{"id": "talisman_marionette", "lv": 15, "hp": 780, "dmg": 54.0, "sc": 1.05, "boss": false},
				{"id": "coastal_kraken_spawn", "lv": 15, "hp": 820, "dmg": 52.0, "sc": 1.05, "boss": false},
				{"id": "golden_bay_croc", "lv": 15, "hp": 880, "dmg": 56.0, "sc": 1.08, "boss": false},
			]
		3:
			wave_title = "ศึกแม่ทัพอเวจี"
			specs = [
				{"id": "windmill_garuda", "lv": 18, "hp": 1750, "dmg": 64.0, "sc": 1.24, "boss": false},
				{"id": "golden_pearl_sovereign", "lv": 18, "hp": 2050, "dmg": 62.0, "sc": 1.26, "boss": false},
			]
		4:
			wave_title = "บอสหมาป่าโลหิต (แปลงร่าง 2 ร่าง!)"
			specs = [
				{"id": "ancient_banyan_overlord", "lv": 20, "hp": 4600, "dmg": 78.0, "sc": 1.42, "boss": true, "affix": "vortex_pull"},
			]
		_:
			wave_title = "จอมราชันแวมไพร์รัตติกาล (บอสใหญ่!)"
			specs = [
				{"id": "sea_naga_leviathan", "lv": 25, "hp": 7200, "dmg": 92.0, "sc": 1.48, "boss": true, "affix": "lightning_tide"},
			]
	# Solo Camp Companion does NOT bloat Gauntlet HP!
	var comp_wave_hp_m: float = 1.0
	var n_sp: int = specs.size()
	for i in range(n_sp):
		var sp: Dictionary = specs[i]
		var ang: float = TAU * float(i) / maxf(1.0, float(n_sp))
		var dist_off: float = 0.0 if n_sp == 1 else 2.8
		var raw_p: Vector2 = gauntlet_arena_center + Vector2(cos(ang), sin(ang)) * dist_off
		var mpos: Vector2 = ChunkData.resolve_walkable_pos(gauntlet_arena_center, raw_p, 0.72)
		var m: Dictionary = sim.spawn_island_monster(str(sp["id"]), mpos, 13.5)
		var sc_hp: int = int(round(float(int(sp["hp"])) * comp_wave_hp_m))
		m["lv"] = int(sp["lv"])
		m["max_hp"] = sc_hp
		m["base_max_hp"] = sc_hp
		m["hp"] = sc_hp
		m["dmg"] = float(sp["dmg"])
		m["passive"] = false
		m["leash_radius"] = 16.0
		m["elev_y"] = ChunkData.sample_walkable_y(mpos.x, mpos.y)
		m["world_scale"] = float(sp["sc"])
		m["is_gauntlet_mob"] = true
		m["dead_boss_t"] = 0.0
		if bool(sp.get("boss", false)):
			# Separate from `is_portal_boss` so Wave 4/5 do NOT double-pay 2x Portal Boss gold/stones or auto-clear Ch.5/Ch.6 quests!
			m["is_gauntlet_boss"] = true
			m["boss_affix"] = str(sp.get("affix", "lightning_tide"))
		gauntlet_uids.append(int(m["uid"]))
		# Let _sync_monsters_3d instantiate wave rigs staggered 1-2/frame -> eliminates 400-600ms Wave 2 freeze!
	sim._spawn_dmg_num(gauntlet_arena_center, "▲ เวฟ %d/5 · %s!" % [wave_num, wave_title], Color(1.00, 0.42, 0.56) if wave_num >= 4 else Color(0.96, 0.84, 0.36), true)
	sim._push_skill_vfx({"kind": "chest_pulse", "from": gauntlet_arena_center, "to": gauntlet_arena_center, "radius": 4.2, "col": Color(0.84, 0.36, 1.00), "is_mech": false, "life": 0.65, "max_life": 0.65})
	if combat_audio != null and not combat_audio.muted:
		combat_audio.play_sfx("boss_roar" if wave_num >= 4 else "lightning")


func _complete_rift_gauntlet() -> void:
	var clear_sec: float = gauntlet_elapsed
	gauntlet_active = false
	gauntlet_wave = 0
	gauntlet_uids.clear()
	gauntlet_clears += 1
	var is_new_rec: bool = (gauntlet_best_sec <= 0.01 or clear_sec < gauntlet_best_sec)
	if is_new_rec:
		gauntlet_best_sec = clear_sec
	if _gauntlet_banner != null:
		_gauntlet_banner.visible = false
	_refresh_toast_anchor()
	_sync_world_bgm("world_gothic")
	# Grand Endgame Rewards: 1,000 G + 1,500 EXP + all 4 zone mats x3 + Weapon/Armor Forge Stones!
	var hp_c: Vector2 = sim.hero.get("pos", gauntlet_arena_center) as Vector2
	gain_exp_and_gold(1500, 1000, hp_c)
	gain_equipped_mastery_xp(220)
	for mk in ["emerald_wood", "gold_scale", "moon_talisman", "steam_crystal"]:
		materials[mk] = int(materials.get(mk, 0)) + 3
	materials["weapon_stone"] = int(materials.get("weapon_stone", 0)) + 1
	materials["armor_stone"] = int(materials.get("armor_stone", 0)) + 1
	save_progress()
	if combat_audio != null and not combat_audio.muted:
		combat_audio.play_sfx("level_up")
	sim._push_skill_vfx({"kind": "chest_pulse", "from": hp_c, "to": hp_c, "radius": 5.0, "col": Color(1.00, 0.88, 0.28), "is_mech": false, "life": 0.85, "max_life": 0.85})
	sim._spawn_hit_sparks(hp_c, Vector2.UP, Color(1.00, 0.88, 0.30), 26, true)
	var rec_tag: String = " ★ สถิติใหม่!" if is_new_rec else ""
	show_toast("★ พิชิตหอคอย 5 เวฟสำเร็จ (%s)%s\n+1,000 G · +1,500 EXP · วัตถุดิบทุกโซน x3 · หินหลอม +2!" % [format_gauntlet_time(clear_sec), rec_tag], Color(1.00, 0.92, 0.36), 5.2)


func _tick_gauntlet(dt: float) -> void:
	if not gauntlet_active or sim == null:
		return
	if pvp_mode != 0 or not bool(sim.hero.get("alive", true)):
		cancel_rift_gauntlet("การท้าทายรอยแยกหอคอยสิ้นสุดลง!")
		return
	var hp_g: Vector2 = sim.hero["pos"] as Vector2
	if CAMP_SAFE_RECT.has_point(hp_g) or hp_g.distance_to(gauntlet_arena_center) > 28.0:
		cancel_rift_gauntlet("ออกจากลานรอยแยกหอคอย — ยกเลิกการท้าทาย")
		return
	gauntlet_elapsed += dt
	var alive_cnt: int = 0
	if gauntlet_wave > 0:
		for g_uid in gauntlet_uids:
			var gm: Dictionary = sim.get_unit_by_uid(int(g_uid))
			if not gm.is_empty() and bool(gm.get("alive", false)):
				alive_cnt += 1
	var g_decisec: int = int(gauntlet_elapsed * 10.0)
	var boss_vis_g: bool = (_boss_bar_panel != null and _boss_bar_panel.visible)
	var g_sig: String = "%d|%d|%d|%d|%d" % [gauntlet_wave, alive_cnt, g_decisec, int(_is_mobile_ui), int(boss_vis_g)]
	if g_sig != _last_gauntlet_sig:
		_last_gauntlet_sig = g_sig
		if _gauntlet_banner != null:
			var top_y: float = ((86.0 if boss_vis_g else 50.0) + _mob_safe_t) if _is_mobile_ui else (122.0 if boss_vis_g else 80.0)
			var ban_h: float = 32.0 if _is_mobile_ui else 34.0
			_gauntlet_banner.offset_top = top_y
			_gauntlet_banner.offset_bottom = top_y + ban_h
			var half_w: float = 188.0 if _is_mobile_ui else 255.0
			_gauntlet_banner.offset_left = -half_w
			_gauntlet_banner.offset_right = half_w
		if _lbl_gauntlet != null:
			var best_s: String = (" · สถิติ %s" % format_gauntlet_time(gauntlet_best_sec)) if (gauntlet_best_sec > 0.01 and not _is_mobile_ui) else ""
			_lbl_gauntlet.text = ("หอคอย W%d/5 · เหลือ %d · %s" % [maxi(1, gauntlet_wave), alive_cnt, format_gauntlet_time(gauntlet_elapsed)]) if _is_mobile_ui else ("◆ รอยแยกหอคอย · เวฟ %d/5 · เหลือ %d ตัว · %s%s" % [maxi(1, gauntlet_wave), alive_cnt, format_gauntlet_time(gauntlet_elapsed), best_s])
	if gauntlet_wave == 0 or alive_cnt == 0:
		if gauntlet_wave >= 5:
			_complete_rift_gauntlet()
			return
		if gauntlet_wave_delay <= 0.0:
			gauntlet_wave_delay = 1.65
			if gauntlet_wave > 0:
				var h_rec: int = maxi(1, int(round(float(sim.hero.get("max_hp", 500)) * 0.22)))
				sim.hero["hp"] = mini(int(sim.hero.get("max_hp", 500)), int(sim.hero.get("hp", 500)) + h_rec)
				sim._spawn_dmg_num(hp_g, "★ ผ่านเวฟ %d/5! +%d HP" % [gauntlet_wave, h_rec], Color(0.38, 1.00, 0.68), true)
		else:
			gauntlet_wave_delay -= dt
			if gauntlet_wave_delay <= 0.0:
				_spawn_gauntlet_wave(gauntlet_wave + 1)


func _set_tree_cast_shadow(nd: Node, mode: int) -> void:
	if nd is MeshInstance3D:
		var mi := nd as MeshInstance3D
		if not mi.has_meta("_orig_cast_shadow"):
			var orig_sh: int = int(mi.cast_shadow)
			var mat: Material = mi.material_override
			if mat == null and mi.mesh != null and mi.mesh.get_surface_count() > 0:
				mat = mi.get_surface_override_material(0)
			if mat is BaseMaterial3D:
				var bm := mat as BaseMaterial3D
				if bm.blend_mode == BaseMaterial3D.BLEND_MODE_ADD or bm.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
					orig_sh = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.set_meta("_orig_cast_shadow", orig_sh)
		if mode == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:
			mi.cast_shadow = int(mi.get_meta("_orig_cast_shadow"))
	for ch in nd.get_children():
		_set_tree_cast_shadow(ch, mode)


func _init_world_monsters() -> void:
	_mob_spawners.clear()
	for sd in WORLD_MONSTER_SPAWNS:
		var sp: Dictionary = sd.duplicate()
		sp["uid"] = -1
		sp["dead_t"] = 0.0
		_mob_spawners.append(sp)
		_spawn_from_spawner(sp)


func _count_alive_golden_rares() -> int:
	var n: int = 0
	if sim != null:
		for m in sim.monsters:
			if bool(m.get("alive", false)) and bool(m.get("is_golden_rare", false)):
				n += 1
	return n


func _spawn_from_spawner(sp: Dictionary, with_jitter: bool = false) -> void:
	if sim == null:
		return
	var p_raw: Vector2 = sp["pos"] as Vector2
	var p_ok: Vector2 = _pick_walkable_near(_spawn_rng, p_raw, 1.35) if with_jitter else ChunkData.resolve_walkable_pos(p_raw, p_raw, 0.55)
	if not ChunkData.is_nav_walkable(p_ok.x, p_ok.y) or CAMP_SAFE_RECT.has_point(p_ok):
		p_ok = _pick_walkable_near(_spawn_rng, p_raw, 2.6)
	var m: Dictionary = sim.spawn_island_monster(str(sp["id"]), p_ok, float(sp["aggro"]))
	var hp_v: int = int(sp["hp"])
	var lv_v: int = int(sp["lv"])
	var cat_s: String = str(m.get("category", "normal"))
	# Golden Rare Elite Roll: 1 guaranteed on initial world boot (East Glade Lv.5 frog) + 14% on wild respawn (max 3 active map-wide!)
	var make_golden: bool = false
	if cat_s == "normal" and _count_alive_golden_rares() < 3:
		if not with_jitter and str(sp["id"]) == "marsh_spirit_frog" and lv_v == 5 and p_raw.x > 10.0:
			make_golden = true
		elif with_jitter and _spawn_rng.randf() < 0.14:
			make_golden = true
	m["is_golden_rare"] = make_golden
	m["lv"] = lv_v
	m["max_hp"] = int(round(float(hp_v) * 1.65)) if make_golden else hp_v
	m["base_max_hp"] = m["max_hp"]
	m["hp"] = m["max_hp"]
	m["dmg"] = _calc_world_mob_dmg(lv_v, cat_s, false) * (1.20 if make_golden else 1.0)
	m["passive"] = bool(sp.get("passive", false))
	m["leash_radius"] = float(sp.get("leash", 11.5))
	m["elev_y"] = ChunkData.sample_walkable_y(p_ok.x, p_ok.y)
	m["world_scale"] = float(sp.get("scale", 1.0)) * (1.22 if make_golden else 1.0)
	if make_golden:
		m["name_th"] = "★ [แรร์สีทอง] " + str(m.get("name_th", "มอนสเตอร์"))
	sp["uid"] = int(m["uid"])
	sp["dead_t"] = 0.0
	# Batch D True Lazy-Load: DO NOT instantiate 3D .glb rig until player enters AOI (saves ~60-80MB VRAM on iPhone 8!)


func _ensure_monster_node_3d(m: Dictionary) -> void:
	var uid: int = int(m["uid"])
	if _mob_nodes.has(uid) or _mob_root == null:
		return
	var anc := Node3D.new()
	anc.name = "WorldMob_%d_%s" % [uid, str(m["monster_id"])]
	var sc: float = ENTITY_SCALE * float(m.get("world_scale", 1.0))
	anc.scale = Vector3(sc, sc, sc)
	var p2: Vector2 = m["pos"] as Vector2
	anc.position = Vector3(p2.x, ChunkData.sample_walkable_y(p2.x, p2.y), p2.y)
	_mob_root.add_child(anc)

	var rig: Dictionary = RigLoader.build_monster_rig(str(m["monster_id"]), false)
	if rig.has("root") and is_instance_valid(rig["root"]):
		var r_nd: Node3D = rig["root"] as Node3D
		anc.add_child(r_nd)
		var eff_p_mob: Dictionary = PerfProfile.get_effective_preset(_quality_tier)
		if not bool(eff_p_mob.get("shadow_cast_mobs", false)):
			_set_tree_cast_shadow(r_nd, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		PerfProfile.apply_outline_budget_to_subtree(r_nd, PerfProfile.char_outline_enabled)

	var is_gold_m: bool = bool(m.get("is_golden_rare", false))
	var init_ring_k: String = "gold" if is_gold_m else ("passive" if bool(m.get("passive", false)) else "red")
	var ring: Node3D = GvgClassHud.create_team_ring_3d("passive" if bool(m.get("passive", false)) else "red")
	var r_sc: float = 1.95 if (str(m.get("category", "normal")) == "elite" or is_gold_m) else 1.48
	ring.scale = Vector3(r_sc, 1.0, r_sc)
	ring.position.y = 0.06
	if is_gold_m and ring is MeshInstance3D and (ring as MeshInstance3D).material_override is ShaderMaterial:
		var gm := ((ring as MeshInstance3D).material_override as ShaderMaterial).duplicate() as ShaderMaterial
		gm.set_shader_parameter("tint", Color(1.00, 0.86, 0.22, 0.96))
		gm.set_shader_parameter("core_tint", Color(1.00, 0.98, 0.72, 1.0))
		(ring as MeshInstance3D).material_override = gm
	anc.add_child(ring)
	var crown_nd: MeshInstance3D = null
	if is_gold_m and _gold_crown_mesh != null:
		crown_nd = MeshInstance3D.new()
		crown_nd.name = "GoldenRareCrown"
		crown_nd.mesh = _gold_crown_mesh
		crown_nd.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var cmat := StandardMaterial3D.new()
		cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		cmat.albedo_color = Color(1.00, 0.96, 0.62)
		cmat.emission_enabled = true
		cmat.emission = Color(1.00, 0.82, 0.16)
		cmat.emission_energy_multiplier = 2.8
		crown_nd.material_override = cmat
		crown_nd.position = Vector3(0.0, 3.05, 0.0)
		anc.add_child(crown_nd)
	var msh: MeshInstance3D = _make_blob_shadow_disc()
	anc.add_child(msh)

	_mob_nodes[uid] = {"anchor": anc, "rig": rig, "ring": ring, "ring_kind": init_ring_k, "crown": crown_nd, "death_fade": 0.0}


func get_prewarm_monster_glb_paths() -> Array[String]:
	## Returns unique wild monster + Werewolf Phase-2 + Boss .glb paths for time-sliced preload (eliminates 409ms Waterfall & Phase-2 hitches!)
	var seen: Dictionary = {}
	var out: Array[String] = []
	var ids: Array[String] = ["ancient_banyan_overlord", "sea_naga_leviathan", "millennial_takian_matron", "dread_mist_corsair"]
	for sp in WORLD_MONSTER_SPAWNS:
		ids.append(str(sp["id"]))
	for mid in ids:
		var md: Dictionary = MonsterRegistry.get_monster(mid)
		for k in ["kaykit_glb", "phase2_glb"]:
			var p: String = str(md.get(k, ""))
			if not p.is_empty() and not seen.has(p):
				seen[p] = true
				out.append(p)
	return out


func get_alive_monster_blips() -> Array[Dictionary]:
	## Lightweight minimap blip feed: [{pos: Vector2, kind: "mob"|"elite"|"blue"|"red"}]
	var out: Array[Dictionary] = []
	if sim == null:
		return out
	for al in sim.party_allies:
		if bool(al.get("alive", false)):
			out.append({"pos": al["pos"] as Vector2, "kind": "blue"})
	for m in sim.monsters:
		if bool(m.get("alive", false)):
			var k: String = "red" if bool(m.get("is_player_fighter", false)) else ("elite" if str(m.get("category", "normal")) in ["elite", "boss"] else "mob")
			out.append({"pos": m["pos"] as Vector2, "kind": k})
	return out


func step_and_sync(dt: float, move_v: Vector2, cam: Camera3D, audio_muted: bool) -> void:
	if sim == null:
		return
	_time_acc += dt
	if not pvp_match_finished:
		sim.step(dt, move_v)

	# Campfire Safe-Zone Gentle Out-of-Combat HP Regen + 1:1 PvP/PvE Auto-Revive (paused when PvP match finished!)
	var hp_pos: Vector2 = sim.hero["pos"] as Vector2
	if not bool(sim.hero.get("alive", true)):
		if not pvp_match_finished:
			_hero_revive_t += dt
			var rev_wait: float = 4.0 if pvp_mode > 0 else 2.0
			if _hero_revive_t >= rev_wait:
				_hero_revive_t = 0.0
				_hero_pvp_streak = 0
				_reset_fighter_respawn_state(sim.hero)
				sim.hero["skill_cds"] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
				sim.hero["skill_cd_hold"] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
				sim.hero["iframe_t"] = 2.5 if pvp_mode > 0 else 1.5
				var rev_p: Vector2 = _pvp_anchor_blue if pvp_mode > 0 else Vector2(-1.2, 8.2)
				sim.hero["pos"] = rev_p
				sim.hero["elev_y"] = ChunkData.sample_walkable_y(rev_p.x, rev_p.y)
				if pvp_mode == 0 and _active_boss_uid >= 0:
					despawn_portal_boss("บอสประจำประตูมิติล่าถอยกลับไปแล้ว")
				if pvp_mode == 1:
					sim.fight_elapsed = 0.0
				# Clear any stale hero-owned pending attacks & active channels cleanly on revive!
				for pi in range(sim.pending_attacks.size() - 1, -1, -1):
					var pa: Dictionary = sim.pending_attacks[pi] as Dictionary
					var pa_o = pa.get("owner_ref", null)
					if (pa_o is Dictionary and int((pa_o as Dictionary).get("uid", -1)) == 0) or int(pa.get("owner_uid", -1)) == 0 or str(pa.get("team", "")) == "hero":
						sim.pending_attacks.remove_at(pi)
				for ci_ch in range(sim.active_channels.size() - 1, -1, -1):
					var ch_d: Dictionary = sim.active_channels[ci_ch] as Dictionary
					var ch_o = ch_d.get("owner_ref", null)
					if (ch_o is Dictionary and int((ch_o as Dictionary).get("uid", -1)) == 0) or int(ch_d.get("owner_uid", -1)) == 0:
						sim.active_channels.remove_at(ci_ch)
				if combat_audio != null and not audio_muted:
					combat_audio.play_sfx("heal")
				show_toast("◆ เกิดใหม่ที่ฐานทีมแล้ว! (อมตะ 2.5 วิ)" if pvp_mode > 0 else "◆ ฟื้นคืนชีพที่ค่ายพักแล้ว!", Color(0.42, 1.00, 0.68), 2.4)
	else:
		_hero_revive_t = 0.0
		if pvp_mode == 0 and CAMP_SAFE_RECT.has_point(hp_pos) and int(sim.hero["hp"]) < int(sim.hero["max_hp"]):
			var cf_acc: float = float(sim.hero.get("_camp_regen_acc", 0.0)) + float(sim.hero["max_hp"]) * 0.14 * dt
			var cf_add: int = int(floor(cf_acc))
			if cf_add > 0:
				sim.hero["hp"] = mini(int(sim.hero["max_hp"]), int(sim.hero["hp"]) + cf_add)
				cf_acc -= float(cf_add)
			sim.hero["_camp_regen_acc"] = cf_acc
	# Authentic Earned Mech Gauge: ZERO passive AFK auto-fill (both PvE & PvP earn Mech through real combat & skill plays!)
	if not _kill_banner_refs.is_empty():
		GvgClassHud.tick_kill_banner(_kill_banner_refs, dt)

	# Process Monster / PvP Bot Deaths, Kill/EXP Rewards & Timed Respawns!
	if pvp_mode > 0:
		_tick_pvp_lifecycle(dt)
	else:
		_tick_monster_lifecycle(dt)

	if pvp_mode > 0:
		_sync_world_bgm("pvp_siege")
	elif _active_boss_uid < 0 and not gauntlet_active:
		_sync_world_bgm("world_gothic")
	# Drain & play authentic combat SFX (GothicAudioManager._process already drains prewarm cleanly without double-stacking!)
	var sfx_list: Array = sim.drain_sfx_events()
	var spatial_sfx_list: Array = sim.drain_spatial_sfx_events() if sim.has_method("drain_spatial_sfx_events") else []
	if combat_audio != null and not audio_muted:
		for ev in sfx_list:
			if combat_audio.has_method("play_sfx_with_combo"):
				combat_audio.play_sfx_with_combo(str(ev), int(sim.combo_hits))
			else:
				combat_audio.play_sfx(str(ev))
		for sp_ev in spatial_sfx_list:
			if combat_audio.has_method("play_sfx_spatial"):
				combat_audio.play_sfx_spatial(str(sp_ev.get("id", "")), float(sp_ev.get("dist", 10.0)), 14.0, -6.5)
		if pvp_mode > 0:
			_tick_nearby_pvp_sfx(hp_pos)
	if charge_ping_flash_t > 0.0:
		charge_ping_flash_t = maxf(0.0, charge_ping_flash_t - dt)
	for gci in range(ground_click_markers.size() - 1, -1, -1):
		ground_click_markers[gci]["life"] = float(ground_click_markers[gci]["life"]) - dt
		if float(ground_click_markers[gci]["life"]) <= 0.0:
			ground_click_markers.remove_at(gci)
	sync_locked_target()
	# Prevent unbounded loot_notifications memory leak until Batch B renders 3D loot!
	if sim.has_method("drain_loot_notifications"):
		sim.drain_loot_notifications()

	# Sync AOI-Culled 3D Monster & PvP Fighter / Solo Companion Rigs!
	if pvp_mode > 0:
		_sync_pvp_fighters_3d(hp_pos, dt)
	else:
		_sync_monsters_3d(hp_pos, dt)
		if not sim.party_allies.is_empty():
			# Auto-revive defeated Camp Companion: 25s @ 60% HP during Boss/Gauntlet (stops AFK carry!), 10s @ 100% HP in open world/Camp!
			var in_boss_rev: bool = (_active_boss_uid >= 0) or gauntlet_active
			var rev_wait: float = 25.0 if in_boss_rev else 10.0
			for al_c in sim.party_allies:
				if bool(al_c.get("is_camp_companion", false)) and not bool(al_c.get("alive", true)):
					_companion_revive_t += dt
					var in_camp_rev: bool = CAMP_SAFE_RECT.has_point(hp_pos)
					if _companion_revive_t >= rev_wait or in_camp_rev:
						_companion_revive_t = 0.0
						_reset_fighter_respawn_state(al_c)
						if in_boss_rev and not in_camp_rev:
							al_c["hp"] = maxi(1, int(round(float(al_c.get("max_hp", 500)) * 0.60)))
						al_c["pos"] = ChunkData.resolve_walkable_pos(hp_pos, hp_pos + Vector2(-1.6, 1.0), 0.45)
						al_c["elev_y"] = ChunkData.sample_walkable_y((al_c["pos"] as Vector2).x, (al_c["pos"] as Vector2).y)
						show_toast("★ คู่หู %s ฟื้นพลังกลับมาช่วยรบแล้ว!" % str(al_c.get("name_th", "คู่หู")), Color(0.46, 1.00, 0.76), 2.4)
			_sync_pvp_fighters_3d(hp_pos, dt)

	# Sync 3D Anime Skill VFX (reuse scratch array to eliminate per-frame allocations!)
	if skill_vfx_3d != null:
		if pvp_mode > 0:
			_vfx_units_scratch.clear()
			for al_v in sim.party_allies:
				_vfx_units_scratch.append(al_v)
			for m_v in sim.monsters:
				if bool(m_v.get("is_player_fighter", false)):
					_vfx_units_scratch.append(m_v)
			skill_vfx_3d.call("sync_from_sim", sim, _vfx_units_scratch)
		else:
			skill_vfx_3d.call("sync_from_sim", sim, sim.party_allies)

	# Sync 3D Flying Projectiles & 3D Ground Loot Drops (Gold/Rune Magnetic Pickup!)
	_sync_projectiles_3d()
	_tick_loot_drops(dt, hp_pos)
	if _dirty_save:
		_dirty_save_t += dt
		var ooc_now: bool = (sim == null) or ((sim.sim_time - float(sim.hero.get("last_combat_t", -99.0))) >= 2.5)
		if (ooc_now and _dirty_save_t >= 3.0) or _dirty_save_t >= 18.0:
			save_progress()

	# Refresh Bottom HUD Cooldowns & HP/Mech Bars + 2D Skill Shout / Damage Numbers / Monster HP Overlay
	_hud_sync_acc += dt
	var hud_iv: float = 0.08 if PerfProfile.is_native_mobile() else 0.05
	if _hud_sync_acc >= hud_iv:
		var hud_dt: float = _hud_sync_acc
		_hud_sync_acc = 0.0
		_sync_combat_hud(hud_dt)
	if _overlay_ctrl != null:
		_overlay_ctrl.set_meta("_cam", cam)
		_ov_redraw_acc += dt
		var ov_busy: bool = (not sim.damage_numbers.is_empty()) or (not sim.projectiles.is_empty()) or (not sim.slash_fx.is_empty()) or (not sim.skill_vfx.is_empty()) or (not ground_click_markers.is_empty()) or (not sim.buff_orbs.is_empty()) or bool(sim.hero.get("is_moving", false))
		if ov_busy or (not PerfProfile.is_native_mobile()) or _ov_redraw_acc >= 0.05:
			_ov_redraw_acc = 0.0
			_overlay_ctrl.queue_redraw()


func _tick_nearby_pvp_sfx(hp_pos: Vector2) -> void:
	## Rate-limited nearby PvP Bot/Ally combat SFX so 5v5/20v20 skirmishes sound alive without clipping!
	if combat_audio == null or (_time_acc - _last_bot_sfx_t) < 0.24:
		return
	var all_pvp: Array[Dictionary] = []
	for al in sim.party_allies:
		all_pvp.append(al)
	for m in sim.monsters:
		if bool(m.get("is_player_fighter", false)):
			all_pvp.append(m)
	var played_sfx: bool = false
	for u in all_pvp:
		if not bool(u.get("alive", false)):
			continue
		var uid: int = int(u["uid"])
		var d2: float = hp_pos.distance_squared_to(u["pos"] as Vector2)
		if d2 > 11.5 * 11.5:
			continue
		var at: float = float(u.get("atk_anim_t", 0.0))
		var st: float = float(u.get("skill_anim_t", 0.0))
		var prev_at: float = float(_bot_atk_seen.get(uid, 0.0))
		var cur_t: float = maxf(at, st)
		_bot_atk_seen[uid] = cur_t
		if not played_sfx and cur_t > prev_at + 0.12:
			played_sfx = true
			_last_bot_sfx_t = _time_acc
			var wid: String = str(u.get("weapon_id", "cutlass"))
			var sfx_k: String = "rifle_na" if wid == "steam_rifle" else ("staff_na" if wid == "tide_staff" else ("hammer_q" if wid == "brass_hammer" else "slash"))
			if combat_audio.has_method("play_sfx_spatial"):
				combat_audio.play_sfx_spatial(sfx_k, sqrt(d2), 11.5)
			else:
				combat_audio.play_sfx(sfx_k)


func _tick_monster_lifecycle(dt: float) -> void:
	var dead_to_remove: Array[int] = []
	for m in sim.monsters:
		if bool(m.get("is_player_fighter", false)):
			continue
		if not bool(m.get("alive", false)) and not bool(m.get("_counted_dead", false)):
			m["_counted_dead"] = true
			kills_total += 1
			var is_pb: bool = bool(m.get("is_portal_boss", false))
			var is_gold: bool = bool(m.get("is_golden_rare", false))
			var is_el: bool = str(m.get("category", "normal")) in ["elite", "boss"]
			var m_lv: int = int(m.get("lv", 1))
			var m_pos: Vector2 = m["pos"] as Vector2
			# Rebalanced Mob Kill EXP (~+45% over v2.2; Gauntlet wave mobs scaled 0.55x so Gauntlet doesn't obsolete open-world!)
			var base_exp: int = (950 if m_lv <= 16 else 1500) if is_pb else (m_lv * 84 if is_el else 48 + m_lv * 34)
			if bool(m.get("is_gauntlet_mob", false)):
				base_exp = int(round(float(base_exp) * 0.55))
			var exp_g: int = int(round(float(base_exp) * 2.5)) if is_gold else base_exp
			sim.add_mech_gauge(sim.hero, 25.0 if is_pb else (15.0 if is_gold else (12.0 if is_el else 6.0)), true)
			# Snappy PvE Finishing-Blow Hitstop + Smooth Zoom Punch + Death Soul Burst VFX!
			if pvp_mode == 0 and bool(sim.hero.get("alive", true)):
				if is_pb or is_gold or is_el or not bool(sim.hero.get("is_ranged", false)):
					sim.hero["hitstop_t"] = maxf(float(sim.hero.get("hitstop_t", 0.0)), 0.052 if (is_pb or is_gold or is_el) else 0.032)
				sim._trigger_cam_zoom_pulse(-0.26 if (is_pb or is_gold) else -0.15, 0.28)
				var burst_col: Color = Color(1.00, 0.86, 0.24) if is_gold else (Color(0.86, 0.44, 1.00) if is_pb else Color(0.42, 0.98, 0.78))
				sim._push_skill_vfx({
					"kind": "chest_pulse", "from": m_pos, "to": m_pos,
					"radius": 2.8 if (is_pb or is_gold) else 1.55,
					"col": burst_col, "is_mech": false, "life": 0.42, "max_life": 0.42,
				})
				sim._spawn_hit_sparks(m_pos, Vector2.UP, burst_col, 16 if (is_pb or is_gold) else 8, true)
			var msg_pop: String = ("◆ ปราบบอสสำเร็จ! %d EXP" % exp_g) if is_pb else (("★ แรร์สีทอง! +%d EXP" % exp_g) if is_gold else ("%d EXP" % exp_g))
			sim._spawn_dmg_num(m_pos, msg_pop, Color(1.00, 0.92, 0.32) if is_gold else Color(1.00, 0.90, 0.48), is_gold or is_pb, not is_gold, "exp")
			_spawn_world_loot_drops(m_pos, m_lv, is_el, is_pb, is_gold)
			gain_exp_and_gold(exp_g, 0, m_pos)
			var is_gb_m: bool = bool(m.get("is_gauntlet_boss", false))
			var m_xp_gain: int = 180 if (is_pb or is_gb_m) else (65 if (is_gold or is_el) else 22)
			gain_equipped_mastery_xp(m_xp_gain)
			if is_gold:
				show_toast("★ ปราบมอนแรร์สีทองสำเร็จ! ดรอปทอง x5 + หินหลอมการันตี + บัพ 2 ลูก!", Color(1.00, 0.92, 0.34), 3.4)
			# Advance 6-Chapter Story Quest & Repeatable Bounties (use spawn home_pos so kiting still counts!)
			var mid_s: String = str(m.get("monster_id", ""))
			var q_pos: Vector2 = m.get("home_pos", m_pos) as Vector2
			on_quest_monster_killed(mid_s, q_pos, is_pb)
			if combat_audio != null and not combat_audio.muted:
				if is_pb or is_gold:
					combat_audio.play_sfx("level_up")
				elif is_el:
					combat_audio.play_sfx("kill_burst")
			if int(m["uid"]) == _active_boss_uid:
				_active_boss_uid = -1
				_sync_world_bgm("world_gothic")
				save_progress()
		elif not bool(m.get("alive", false)) and (bool(m.get("is_portal_boss", false)) or bool(m.get("is_gauntlet_mob", false))):
			m["dead_boss_t"] = float(m.get("dead_boss_t", 0.0)) + dt
			if float(m["dead_boss_t"]) >= 1.5:
				dead_to_remove.append(int(m["uid"]))

	var active_boss_pos := Vector2(-9999.0, -9999.0)
	if _active_boss_uid >= 0:
		var found_live_boss: bool = false
		for mb_p in sim.monsters:
			if int(mb_p["uid"]) == _active_boss_uid and bool(mb_p.get("alive", false)):
				active_boss_pos = mb_p["pos"] as Vector2
				found_live_boss = true
				break
		if found_live_boss and sim != null:
			var hp_now_b: Vector2 = sim.hero["pos"] as Vector2
			if CAMP_SAFE_RECT.has_point(hp_now_b) or hp_now_b.distance_to(active_boss_pos) > 26.0:
				despawn_portal_boss("บอสประจำประตูมิติล่าถอยกลับไปแล้ว")
				active_boss_pos = Vector2(-9999.0, -9999.0)
	_tick_gauntlet(dt)
	# O(N) lookup map reusing persistent scratch dict (zero per-frame Dictionary alloc!)
	_mob_by_uid_scratch.clear()
	for m_idx_d in sim.monsters:
		_mob_by_uid_scratch[int(m_idx_d["uid"])] = m_idx_d
	for sp in _mob_spawners:
		var uid: int = int(sp["uid"])
		var mob_ref: Dictionary = _mob_by_uid_scratch.get(uid, {}) as Dictionary
		if mob_ref.is_empty() or not bool(mob_ref.get("alive", false)):
			# Keep wild adds out of an active Portal Boss or 5-Wave Gauntlet arena!
			if (active_boss_pos.x > -9000.0 and (sp["pos"] as Vector2).distance_to(active_boss_pos) <= 12.0) or (gauntlet_active and (sp["pos"] as Vector2).distance_to(gauntlet_arena_center) <= 13.5):
				continue
			sp["dead_t"] = float(sp["dead_t"]) + dt
			if float(sp["dead_t"]) >= float(sp["respawn"]):
				if not mob_ref.is_empty():
					dead_to_remove.append(uid)
				_spawn_from_spawner(sp, true)

	if not dead_to_remove.is_empty():
		for i in range(sim.monsters.size() - 1, -1, -1):
			var duid: int = int(sim.monsters[i]["uid"])
			if dead_to_remove.has(duid):
				sim.monsters.remove_at(i)
				_unit_hp_fx.erase("u_%d" % duid)
				if _mob_nodes.has(duid):
					var anc: Node3D = _mob_nodes[duid].get("anchor") as Node3D
					if anc != null and is_instance_valid(anc):
						anc.queue_free()
					_mob_nodes.erase(duid)


func poll_pvp_match_result() -> Dictionary:
	if _pvp_result_pending.is_empty():
		return {}
	var res: Dictionary = _pvp_result_pending
	_pvp_result_pending = {}
	return res


func _finish_pvp_match(winner: String) -> void:
	if pvp_match_finished:
		return
	pvp_match_finished = true
	pvp_winner = winner
	var blue_won: bool = (winner == "blue")
	# Anti-AFK applies across ALL Open-World PvP modes (1v1/5v5/20v20) while crediting BOTH damage & ally healing!
	var afk_skip: bool = (pvp_mode >= 1 and not _pvp_hero_engaged)
	var win_gold_by_mode: int = 180 if pvp_mode == 1 else (280 if pvp_mode == 2 else 380)
	var lose_gold_by_mode: int = 75 if pvp_mode == 1 else (110 if pvp_mode == 2 else 150)
	var win_exp_by_mode: int = 260 if pvp_mode == 1 else (420 if pvp_mode == 2 else 600)
	var lose_exp_by_mode: int = 110 if pvp_mode == 1 else (180 if pvp_mode == 2 else 250)
	var rew_exp: int = 0 if afk_skip else (win_exp_by_mode if blue_won else lose_exp_by_mode)
	var rew_gold: int = 0 if afk_skip else (win_gold_by_mode if blue_won else lose_gold_by_mode)
	if sim != null:
		sim.telegraphs.clear()
		if not afk_skip:
			gain_exp_and_gold(rew_exp, rew_gold, sim.hero["pos"] as Vector2)
		else:
			show_toast("ไม่ได้เข้าร่วมต่อสู้ — ไม่ได้รับรางวัล AFK", Color(1.0, 0.72, 0.36), 3.0)
	save_progress()
	if combat_audio != null and not combat_audio.muted:
		combat_audio.play_sfx("level_up" if blue_won else "heavy_slam")
	_pvp_result_pending = {
		"winner": winner,
		"blue_won": blue_won,
		"blue_score": pvp_blue_score,
		"red_score": pvp_red_score,
		"mode_name": PVP_MODE_NAMES[clampi(pvp_mode, 0, PVP_MODE_NAMES.size() - 1)],
		"exp": rew_exp,
		"gold": rew_gold,
	}


func _tick_pvp_lifecycle(dt: float) -> void:
	if pvp_match_finished:
		return
	if sim != null:
		var cur_h_heal: float = float(sim.get("total_hero_heal")) if sim.get("total_hero_heal") != null else 0.0
		if sim.total_hero_dmg > _pvp_start_hero_dmg + 1.0 or cur_h_heal > _pvp_start_hero_heal + 1.0:
			_pvp_hero_engaged = true
	# Count Hero PvP deaths cleanly once per fall!
	if not bool(sim.hero.get("alive", true)):
		if not _hero_pvp_dead_counted:
			_hero_pvp_dead_counted = true
			_hero_pvp_streak = 0
			pvp_red_score += 1
			var hd_p: Vector2 = sim.hero["pos"] as Vector2
			sim._push_skill_vfx({"kind": "death_shatter", "from": hd_p, "to": hd_p, "dir": Vector2.RIGHT, "radius": 1.80, "col": Color(0.24, 0.78, 1.0), "soul_pillar": true, "life": 0.56, "max_life": 0.56})
			# 1:1 PvP Arena Death Rule: retain 80% Mech gauge on death + clear active mech/shield state + Respawn Toast!
			sim.hero["mech_active_t"] = 0.0
			sim.hero["mech_transform_t"] = 0.0
			sim.hero["was_mech_active"] = false
			sim.hero["overdrive_active_t"] = 0.0
			sim.hero["mech_shield"] = 0.0
			sim.hero["mech_shield_max"] = 0.0
			sim.hero["mech_gauge"] = float(sim.hero.get("mech_gauge", 0.0)) * 0.80
			sim.hero["overdrive"] = float(sim.hero["mech_gauge"])
			sim.hero["mech_ready_announced"] = false
			show_toast("ถูกสังหาร! เกิดใหม่ที่ฐานทีมใน 4 วิ...", Color(1.00, 0.48, 0.44), 3.6)
			GvgClassHud.show_kill_banner(_kill_banner_refs, {"kid": 999, "vid": 1, "knm": "ทีมแดง", "vnm": hero_name, "ktm": "red", "str": 1}, 1)
	else:
		_hero_pvp_dead_counted = false
	var rng: RandomNumberGenerator = _spawn_rng
	var hpos_k: Vector2 = sim.hero["pos"] as Vector2
	var b_resp_ey: float = ChunkData.sample_walkable_y(_pvp_anchor_blue.x, _pvp_anchor_blue.y)
	var r_resp_ey: float = ChunkData.sample_walkable_y(_pvp_anchor_red.x, _pvp_anchor_red.y)
	for al in sim.party_allies:
		if not bool(al.get("alive", false)):
			if not bool(al.get("_counted_dead", false)):
				al["_counted_dead"] = true
				al["respawn_t"] = 0.0
				pvp_red_score += 1
				var ap_d: Vector2 = al["pos"] as Vector2
				sim._push_skill_vfx({"kind": "death_shatter", "from": ap_d, "to": ap_d, "dir": Vector2.RIGHT, "radius": 1.65, "col": Color(0.24, 0.72, 1.0), "soul_pillar": false, "remote_bot": true, "life": 0.52, "max_life": 0.52})
			# Store respawn_t directly on fighter dict so AOI-culled / Proxy-overflow / unbuilt-rig bots ALWAYS respawn!
			al["respawn_t"] = float(al.get("respawn_t", 0.0)) + dt
			if float(al["respawn_t"]) >= 5.0:
				_reset_fighter_respawn_state(al)
				al["mech_gauge"] = float(al.get("mech_gauge", 0.0)) * 0.80
				al["overdrive"] = float(al["mech_gauge"])
				al["mech_ready_announced"] = false
				al["_counted_dead"] = false
				al["iframe_t"] = 2.0
				al["skill_cds"] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
				al["skill_cd_hold"] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
				var bp: Vector2 = _pick_walkable_near(rng, _pvp_anchor_blue, 3.8, b_resp_ey)
				al["pos"] = bp; al["elev_y"] = ChunkData.sample_walkable_y(bp.x, bp.y)
	for m in sim.monsters:
		if not bool(m.get("is_player_fighter", false)):
			continue
		var uid_r: int = int(m["uid"])
		if not bool(m.get("alive", false)):
			if not bool(m.get("_counted_dead", false)):
				m["_counted_dead"] = true
				m["respawn_t"] = 0.0
				pvp_blue_score += 1
				if pvp_mode == 1:
					sim.fight_elapsed = 0.0
				var mp_d: Vector2 = m["pos"] as Vector2
				sim._push_skill_vfx({"kind": "death_shatter", "from": mp_d, "to": mp_d, "dir": Vector2.RIGHT, "radius": 1.75, "col": Color(1.0, 0.28, 0.34), "soul_pillar": true, "remote_bot": true, "life": 0.54, "max_life": 0.54})
				var hero_part: bool = (int(m.get("last_hit_uid", -1)) == 0) or ((sim.sim_time - float(m.get("hero_hit_t", -99.0))) <= 6.0)
				if hero_part:
					_pvp_hero_engaged = true
					kills_total += 1
					_hero_pvp_streak += 1
					gain_exp_and_gold(60, 25, mp_d)
					var is_direct_kill: bool = (int(m.get("last_hit_uid", -1)) == 0)
					sim.add_mech_gauge(sim.hero, 10.0 if is_direct_kill else 5.0, true) # Earned PvP Kill (+10%) / Assist (+5%)!
					# 1:1 PvP Kill Reward: +12% HP heal, +2.5s PvP Mech Extend +8% Mech Shield (up to 2x), 60ms Hitstop & Kill Banner!
					if bool(sim.hero.get("alive", true)):
						sim.hero["hitstop_t"] = maxf(float(sim.hero.get("hitstop_t", 0.0)), 0.060)
						var heal_k: int = maxi(1, int(round(float(sim.hero["max_hp"]) * 0.12)))
						sim.hero["hp"] = mini(int(sim.hero["max_hp"]), int(sim.hero["hp"]) + heal_k)
						sim._spawn_dmg_num(hpos_k, "+%d" % heal_k, Color(0.24, 1.0, 0.52), false, false, "heal")
						var ma_cur: float = float(sim.hero.get("mech_active_t", 0.0))
						if ma_cur > 0.05:
							var ext_used: float = float(sim.hero.get("mech_pvp_ext_used", 0.0))
							var add_s: float = minf(MechReg.MECH_PVP_KILL_EXTEND_SEC, maxf(0.0, MechReg.MECH_PVP_MAX_EXTEND_SEC - ext_used))
							if add_s > 0.05:
								sim.hero["mech_active_t"] = ma_cur + add_s
								sim.hero["overdrive_active_t"] = ma_cur + add_s
								sim.hero["mech_pvp_ext_used"] = ext_used + add_s
								sim.hero["mech_max_t"] = maxf(float(sim.hero.get("mech_max_t", MechReg.MECH_PVP_DURATION_SEC)), ma_cur + add_s)
								var msh_cap: float = float(sim.hero.get("mech_shield_max", 0.0))
								if msh_cap > 0.0:
									sim.hero["mech_shield"] = minf(msh_cap, float(sim.hero.get("mech_shield", 0.0)) + float(sim.hero["max_hp"]) * MechReg.MECH_PVP_KILL_SHIELD_PCT)
								sim._set_skill_shout(sim.hero, "ต่อเวลาหุ่น +%.1f วิ!" % add_s, Color(0.36, 0.98, 1.0), 1.30)
					sim.cam_zoom_pulse_amp = -0.58; sim.cam_zoom_pulse_dur = 0.28; sim.cam_zoom_pulse_t = 0.28
					if combat_audio != null and not combat_audio.muted:
						combat_audio.play_sfx("execute_finish")
					GvgClassHud.show_kill_banner(_kill_banner_refs, {"kid": 1, "vid": uid_r, "knm": hero_name, "vnm": str(m.get("name_th", "ศัตรู")), "ktm": "blue", "str": _hero_pvp_streak}, 1)
			m["respawn_t"] = float(m.get("respawn_t", 0.0)) + dt
			if float(m["respawn_t"]) >= 5.0:
				_reset_fighter_respawn_state(m)
				m["mech_gauge"] = float(m.get("mech_gauge", 0.0)) * 0.80
				m["overdrive"] = float(m["mech_gauge"])
				m["mech_ready_announced"] = false
				m["_counted_dead"] = false
				m["iframe_t"] = 2.0
				m["skill_cds"] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
				m["skill_cd_hold"] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
				var rp: Vector2 = _pick_walkable_near(rng, _pvp_anchor_red, 3.8, r_resp_ey)
				m["pos"] = rp; m["elev_y"] = ChunkData.sample_walkable_y(rp.x, rp.y)
	var win_goal: int = get_pvp_win_score()
	if pvp_blue_score >= win_goal:
		_finish_pvp_match("blue")
	elif pvp_red_score >= win_goal:
		_finish_pvp_match("red")


func _sync_pvp_fighters_3d(hero_p: Vector2, dt: float) -> void:
	## Drives live PvP Bot 3D Rigs strictly through WorldPerfProfile.select_aoi_crowd()!
	## Uses get_effective_preset() so iOS/Android honors mobile aoi_radius & max_full_fighters caps!
	var preset: Dictionary = PerfProfile.get_effective_preset(_quality_tier)
	if pvp_mode >= 3 and int(preset.get("max_full_fighters", 120)) > 40:
		preset = preset.duplicate()
		preset["max_full_fighters"] = 40 # Caps 200v200 at 40 full rigs while keeping native mobile caps intact!
	var all_units: Array[Dictionary] = []
	for al in sim.party_allies:
		all_units.append(al)
	for m in sim.monsters:
		if bool(m.get("is_player_fighter", false)):
			all_units.append(m)

	var crowd_in: Array[Dictionary] = []
	for u in all_units:
		crowd_in.append({
			"uid": int(u["uid"]), "pos": u["pos"] as Vector2,
			"is_party": str(u.get("team", "")) == "ally",
			"attacking_me": str(u.get("team", "")) == "monster" and (u["pos"] as Vector2).distance_squared_to(hero_p) < 100.0,
			"is_boss": false,
		})
	var aoi: Dictionary = PerfProfile.select_aoi_crowd(crowd_in, hero_p, -1, preset)
	var full_set: Dictionary = {}
	for idx in (aoi["full_ids"] as PackedInt32Array):
		full_set[int(all_units[idx]["uid"])] = true
	var proxy_ids: PackedInt32Array = aoi["proxy_ids"] as PackedInt32Array

	# Index airborne hook projectiles by owner UID so Scythe Q hides weapon in hand while spinning in air!
	var hook_uids: Dictionary = {}
	for pr_h in sim.projectiles:
		if str(pr_h.get("kind", "")) == "hook":
			var o_h = pr_h.get("owner_ref", null)
			if o_h is Dictionary:
				hook_uids[int((o_h as Dictionary).get("uid", -1))] = true

	# Hide ONLY rigs outside full_set (eliminates ~1,170 per-frame visibility flip-flop notifications in 20v20!)
	for uid_k in _pvp_nodes:
		if not full_set.has(uid_k):
			var anc0: Node3D = _pvp_nodes[uid_k].get("anchor") as Node3D
			if anc0 != null and is_instance_valid(anc0) and anc0.visible:
				anc0.visible = false
			RigLoader.set_rig_active(_pvp_nodes[uid_k].get("rig", {}) as Dictionary, false)
			RigLoader.set_rig_active(_pvp_nodes[uid_k].get("mech_rig", {}) as Dictionary, false)

	var built_this_frame: int = 0
	var mech_built_this_frame: int = 0
	var mass_war: bool = (pvp_mode >= 3)
	for u in all_units:
		var uid: int = int(u["uid"])
		if not full_set.has(uid):
			continue
		var is_blue_u: bool = str(u.get("team", "")) == "ally"
		var alive_u: bool = bool(u.get("alive", false))
		if not _pvp_nodes.has(uid):
			if not alive_u or built_this_frame >= (3 if mass_war else 6):
				continue
			_ensure_pvp_node_3d(u, is_blue_u)
			built_this_frame += 1
		var ent: Dictionary = _pvp_nodes[uid]
		var anc: Node3D = ent["anchor"] as Node3D
		if anc == null or not is_instance_valid(anc):
			continue
		# Hide stealth-vanished enemy Red bots cleanly & pause their AnimationPlayers!
		if alive_u and (not is_blue_u) and float(u.get("buff_vanish_t", 0.0)) > 0.02:
			if anc.visible:
				anc.visible = false
				RigLoader.set_rig_active(ent.get("rig", {}) as Dictionary, false)
				RigLoader.set_rig_active(ent.get("mech_rig", {}) as Dictionary, false)
			continue
		if not alive_u:
			ent["death_fade"] = float(ent.get("death_fade", 0.0)) + dt
			if float(ent["death_fade"]) > 0.78:
				if anc.visible:
					anc.visible = false
					RigLoader.set_rig_active(ent.get("rig", {}) as Dictionary, false)
					RigLoader.set_rig_active(ent.get("mech_rig", {}) as Dictionary, false)
				continue
		else:
			ent["death_fade"] = 0.0
		if not anc.visible:
			anc.visible = true
		var up: Vector2 = u["pos"] as Vector2
		var d2_u: float = hero_p.distance_squared_to(up)
		var ring_u: Node3D = ent.get("ring") as Node3D
		if ring_u != null and is_instance_valid(ring_u):
			# In 20v20+, show floor rings only on nearby enemies/allies (<10m) to stop floor clutter & cut 40 alpha quads!
			ring_u.visible = alive_u and ((not mass_war) or ((not is_blue_u) and d2_u <= 100.0))
		var sh_u: Node3D = ent.get("shadow") as Node3D
		if sh_u != null and is_instance_valid(sh_u):
			sh_u.visible = alive_u and (not mass_war) and (PerfProfile.shadow_mode_active >= PerfProfile.ShadowMode.BLOB)
		var uy: float = ChunkData.sample_walkable_y(up.x, up.y)
		u["elev_y"] = uy
		anc.position = Vector3(up.x, uy, up.y)
		anc.rotation.y = -float(u.get("visual_facing", u.get("facing", 0.0))) + PI * 0.5

		# Lazy-build & swap PvP Bot Rune-Mech 3D Rig (strictly capped to 1/frame -> ZERO multi-bot transform hitch!)
		var tr_t_u: float = float(u.get("mech_transform_t", 0.0))
		var want_mech: bool = alive_u and float(u.get("mech_active_t", 0.0)) > 0.0 and (tr_t_u <= MechReg.MECH_TRANSFORM_SWAP_AT)
		var m_rig: Dictionary = ent.get("mech_rig", {}) as Dictionary
		if want_mech and m_rig.is_empty() and mech_built_this_frame < 1:
			mech_built_this_frame += 1
			var mid_u: String = str(u.get("mech_id", ent.get("mech_id", MechReg.get_mech_for_weapon(str(u.get("weapon_id", "cutlass"))))))
			m_rig = RigLoader.build_mech_rig(mid_u, 1 if not is_blue_u else 0, 0, false)
			if m_rig.has("root") and is_instance_valid(m_rig["root"]):
				var mr_nd: Node3D = m_rig["root"] as Node3D
				anc.add_child(mr_nd)
				var eff_p_mr: Dictionary = PerfProfile.get_effective_preset(_quality_tier)
				if mass_war or not bool(eff_p_mr.get("shadow_cast_mobs", false)):
					_set_tree_cast_shadow(mr_nd, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
				PerfProfile.apply_outline_budget_to_subtree(mr_nd, PerfProfile.char_outline_enabled)
			ent["mech_rig"] = m_rig
		# ONLY flip in_mech_vis when m_rig actually exists — fixes dual-active AnimationPlayer leak on concurrent transforms!
		var eff_show_mech: bool = want_mech and not m_rig.is_empty()
		if eff_show_mech != bool(ent.get("in_mech_vis", false)):
			ent["in_mech_vis"] = eff_show_mech
			var h_rig0: Dictionary = ent.get("rig", {}) as Dictionary
			if h_rig0.has("root") and is_instance_valid(h_rig0["root"]):
				(h_rig0["root"] as Node3D).visible = not eff_show_mech
				RigLoader.set_rig_active(h_rig0, not eff_show_mech)
			if m_rig.has("root") and is_instance_valid(m_rig["root"]):
				(m_rig["root"] as Node3D).visible = eff_show_mech
				RigLoader.set_rig_active(m_rig, eff_show_mech)
		var active_rig: Dictionary = m_rig if eff_show_mech else (ent["rig"] as Dictionary)
		RigLoader.set_rig_active(active_rig, true)
		var do_anim: bool = (not mass_war) or (d2_u <= 72.25) or (((Engine.get_process_frames() + uid) & 1) == 0)
		if do_anim and not active_rig.is_empty():
			var pst: Dictionary = _pvp_anim_st
			pst["weapon_id"] = str(u.get("weapon_id", "cutlass"))
			pst["in_mech"] = eff_show_mech
			pst["mech_id"] = str(u.get("mech_id", ent.get("mech_id", "blade_bot")))
			pst["mech_transform_t"] = tr_t_u
			pst["alive"] = alive_u
			pst["is_moving"] = bool(u.get("is_moving", false))
			pst["weapon_thrown"] = hook_uids.has(uid)
			pst["dash_t"] = float(u.get("slide_t", 0.0))
			pst["atk_t"] = float(u.get("atk_anim_t", 0.0))
			pst["atk_dur"] = float(u.get("atk_anim_dur", 0.40))
			pst["atk_step"] = int(u.get("atk_anim_step", 1))
			pst["combo_step"] = int(u.get("combo_step", 0))
			pst["skill_t"] = float(u.get("skill_anim_t", 0.0))
			pst["skill_dur"] = float(u.get("skill_anim_dur", 0.42))
			pst["skill_slot"] = int(u.get("last_skill_slot", 0))
			pst["skill_id"] = str(u.get("last_skill_id", ""))
			pst["whirlwind_t"] = float(u.get("whirlwind_t", 0.0))
			pst["whirlwind_dur"] = float(u.get("whirlwind_dur", 0.85))
			pst["boot_anim_t"] = float(u.get("boot_anim_t", 0.0))
			pst["boot_anim_kind"] = str(u.get("boot_anim_kind", ""))
			pst["chest_anim_t"] = float(u.get("chest_anim_t", 0.0))
			pst["chest_id"] = str(u.get("chest_id", ""))
			pst["chest_anim_id"] = str(u.get("chest_anim_id", ""))
			pst["heal_anim_t"] = float(u.get("heal_anim_t", 0.0))
			pst["heal_glow_t"] = float(u.get("heal_glow_t", 0.0))
			pst["hurt_t"] = float(u.get("hurt_flash", 0.0))
			pst["hit_recoil_t"] = float(u.get("hit_recoil_t", 0.0))
			pst["hit_flash_t"] = float(u.get("hit_flash_t", 0.0))
			pst["hitstop_t"] = float(u.get("hitstop_t", 0.0))
			pst["stun_t"] = float(u.get("stun_t", 0.0))
			pst["slow_t"] = maxf(float(u.get("slow_t", 0.0)), float(u.get("heavy_slow_t", 0.0)))
			pst["broken_t"] = maxf(float(u.get("broken_t", 0.0)), float(u.get("armor_break_t", 0.0)))
			pst["poison_t"] = float(u.get("anti_heal_t", 0.0))
			pst["vanish_t"] = float(u.get("buff_vanish_t", 0.0))
			pst["speed_boost"] = sim.is_unit_speed_boosted(u)
			pst["aspd_mult"] = float(u.get("aspd_mult", 1.0))
			RigLoader.animate_unit_rig(active_rig, _time_acc + float(uid) * 0.29, pst)

	# Render any AOI overflow fighters as lightweight 1-Draw-Call MultiMesh proxies!
	_pvp_proxy_uids.clear()
	if _pvp_proxy_mm != null and _pvp_proxy_mm.multimesh != null:
		var mm: MultiMesh = _pvp_proxy_mm.multimesh
		var p_cnt: int = 0
		for pidx in proxy_ids:
			if p_cnt >= mm.instance_count:
				break
			var pu: Dictionary = all_units[pidx]
			if not bool(pu.get("alive", false)):
				continue
			if str(pu.get("team", "")) != "ally" and float(pu.get("buff_vanish_t", 0.0)) > 0.02:
				continue
			var pp: Vector2 = pu["pos"] as Vector2
			var py: float = ChunkData.sample_walkable_y(pp.x, pp.y)
			var p_yaw: float = -float(pu.get("facing", 0.0)) + PI * 0.5
			var p_bob: float = absf(sin(_time_acc * 9.0 + float(pidx))) * 0.06 if bool(pu.get("is_moving", false)) else 0.0
			mm.set_instance_transform(p_cnt, Transform3D(Basis(Vector3.UP, p_yaw), Vector3(pp.x, py + p_bob, pp.y)))
			mm.set_instance_color(p_cnt, Color(0.28, 0.72, 0.98) if str(pu.get("team", "")) == "ally" else Color(0.95, 0.28, 0.30))
			_pvp_proxy_uids[int(pu["uid"])] = true
			p_cnt += 1
		mm.visible_instance_count = p_cnt


func _sync_monsters_3d(hero_p: Vector2, dt: float) -> void:
	var preset: Dictionary = PerfProfile.get_effective_preset(_quality_tier)
	var aoi_r: float = float(preset.get("aoi_radius", 22.0))
	var aoi_r2: float = aoi_r * aoi_r
	var max_vis_mobs: int = int(preset.get("max_world_mobs", 10 if _quality_tier == PerfProfile.Tier.ULTRA_LOW else (14 if _quality_tier <= PerfProfile.Tier.MEDIUM else 34)))

	# Index Dying Mobs for 1:1 Main Arena 0.44s 3D Knock-Launch, Tumble, White Flash & Shrink-Dissolve!
	var dying_by_uid: Dictionary = {}
	for dm_i in sim.dying_mobs:
		dying_by_uid[int(dm_i["uid"])] = dm_i

	# Nearest-first AOI priority + True Lazy-Load (instantiates .glb rigs ONLY when inside AOI & hardware cap!)
	var scored: Array = []
	for m in sim.monsters:
		if bool(m.get("is_player_fighter", false)):
			continue
		var d2: float = hero_p.distance_squared_to(m["pos"] as Vector2)
		var sort_prio: float = d2
		if bool(m.get("is_portal_boss", false)) or bool(m.get("is_gauntlet_boss", false)):
			sort_prio = -2.0 # Portal & Gauntlet Bosses ALWAYS have top visual priority!
		elif d2 <= aoi_r2 and bool(m.get("alive", false)) and (int(m.get("uid", -99)) == locked_target_uid or float(m.get("hit_recoil_t", 0.0)) > 0.01 or float(m.get("hurt_flash", 0.0)) > 0.01):
			sort_prio = -0.5 # Pin in-AOI engaged/locked monster inside mobile 10-mob cap without breaking AOI culling!
		scored.append([sort_prio, d2, m])
	scored.sort_custom(func(a, b): return float(a[0]) < float(b[0]))

	var vis_cnt: int = 0
	var mobs_built_frame: int = 0
	for pair in scored:
		var d2: float = float(pair[1])
		var m: Dictionary = pair[2] as Dictionary
		var uid: int = int(m["uid"])
		var alive_m: bool = bool(m.get("alive", false))
		var is_dying: bool = (not alive_m) and dying_by_uid.has(uid)
		var in_budget: bool = (d2 <= aoi_r2) and ((vis_cnt < max_vis_mobs) or is_dying)
		if not in_budget:
			if _mob_nodes.has(uid):
				var anc_h: Node3D = _mob_nodes[uid].get("anchor") as Node3D
				# On LOW_MOBILE & Native Mobile, pause hidden rigs and only evict far rigs (>1.9x AOI) so border kiting never thrashes!
				if (_quality_tier <= PerfProfile.Tier.LOW or PerfProfile.is_native_mobile()) and d2 > aoi_r2 * 3.60 and _mob_nodes.size() > max_vis_mobs + 8:
					if anc_h != null and is_instance_valid(anc_h):
						anc_h.queue_free()
					_mob_nodes.erase(uid)
				elif anc_h != null and is_instance_valid(anc_h):
					anc_h.visible = false
					RigLoader.set_rig_active(_mob_nodes[uid].get("rig", {}) as Dictionary, false)
			continue
		if not _mob_nodes.has(uid):
			if not alive_m:
				continue
			# Cap lazy 3D monster rig instantiation to <=1/frame on mobile (<=2/frame on PC) so zone entry & Gauntlet waves stay silky!
			var max_build_f: int = 1 if (PerfProfile.is_native_mobile() or _quality_tier <= PerfProfile.Tier.LOW) else 2
			if mobs_built_frame >= max_build_f and not bool(m.get("is_portal_boss", false)):
				continue
			mobs_built_frame += 1
			_ensure_monster_node_3d(m)
		var ent: Dictionary = _mob_nodes[uid]
		var anc: Node3D = ent["anchor"] as Node3D
		if anc == null or not is_instance_valid(anc):
			continue
		var ring: Node3D = ent["ring"] as Node3D
		var rig: Dictionary = ent["rig"] as Dictionary
		var base_sc: float = ENTITY_SCALE * float(m.get("world_scale", 1.0))
		if alive_m:
			vis_cnt += 1
			anc.visible = true
			RigLoader.set_rig_active(rig, true)
			# Live 3D Phase-2 Model Morph (e.g., Werewolf_Man.glb -> Werewolf_Wolf.glb at 55% HP!)
			if bool(m.get("phase2_transformed", false)) and not bool(ent.get("phase2_rig_swapped", false)):
				ent["phase2_rig_swapped"] = true
				var mid_m2: String = str(m.get("monster_id", m.get("mob_id", "")))
				var p2_g: String = str(MonsterRegistry.get_monster(mid_m2).get("phase2_glb", ""))
				if not p2_g.is_empty():
					if rig.has("root") and is_instance_valid(rig["root"]):
						(rig["root"] as Node3D).queue_free()
					var new_rig: Dictionary = RigLoader.build_monster_rig(mid_m2, true)
					if new_rig.has("root"):
						var nr_nd: Node3D = new_rig["root"] as Node3D
						anc.add_child(nr_nd)
						var eff_p_m2: Dictionary = PerfProfile.get_effective_preset(_quality_tier)
						if not bool(eff_p_m2.get("shadow_cast_mobs", false)):
							_set_tree_cast_shadow(nr_nd, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
						PerfProfile.apply_outline_budget_to_subtree(nr_nd, PerfProfile.char_outline_enabled)
						ent["rig"] = new_rig
						rig = new_rig
			var mp: Vector2 = m["pos"] as Vector2
			var my: float = ChunkData.sample_walkable_y(mp.x, mp.y)
			m["elev_y"] = my
			var p2_sc: float = base_sc * (1.24 if bool(m.get("phase2_transformed", false)) else 1.0)
			anc.scale = Vector3(p2_sc, p2_sc, p2_sc)
			anc.position = Vector3(mp.x, my, mp.y)
			anc.rotation = Vector3(0.0, -float(m.get("facing", 0.0)) + PI * 0.5, 0.0)
			if ring != null:
				ring.visible = true
				if not bool(m.get("is_golden_rare", false)):
					var want_rk: String = "passive" if (bool(m.get("passive", false)) and float(m.get("provoked_t", 0.0)) <= 0.0 and not bool(m.get("in_attack_slot", false))) else "red"
					if str(ent.get("ring_kind", "")) != want_rk and ring is MeshInstance3D:
						GvgClassHud.set_team_ring_kind(ring as MeshInstance3D, want_rk)
						ent["ring_kind"] = want_rk
			var crown_nd: Node3D = ent.get("crown") as Node3D
			if crown_nd != null and is_instance_valid(crown_nd):
				crown_nd.visible = true
				crown_nd.position.y = 3.05 + 0.24 * sin(_time_acc * 4.5 + float(uid))
				crown_nd.rotation.y = _time_acc * 2.8 + float(uid)
			if not rig.is_empty():
				_mob_anim_st["is_moving"] = bool(m.get("is_moving", false))
				_mob_anim_st["atk_t"] = maxf(float(m.get("atk_anim_t", 0.0)), 0.35 if float(m.get("casting_t", 0.0)) > 0.0 else 0.0)
				_mob_anim_st["atk_dur"] = float(m.get("atk_anim_dur", 0.38))
				_mob_anim_st["hurt_t"] = float(m.get("hurt_flash", 0.0))
				_mob_anim_st["hit_recoil_t"] = float(m.get("hit_recoil_t", 0.0))
				_mob_anim_st["hit_flash_t"] = float(m.get("hit_flash_t", 0.0))
				_mob_anim_st["hitstop_t"] = float(m.get("hitstop_t", 0.0))
				_mob_anim_st["stun_t"] = float(m.get("stun_t", 0.0))
				_mob_anim_st["slow_t"] = maxf(float(m.get("slow_t", 0.0)), float(m.get("heavy_slow_t", 0.0)))
				_mob_anim_st["broken_t"] = maxf(float(m.get("broken_t", 0.0)), float(m.get("armor_break_t", 0.0)))
				_mob_anim_st["poison_t"] = float(m.get("anti_heal_t", 0.0))
				RigLoader.animate_unit_rig(rig, _time_acc + float(uid) * 0.37, _mob_anim_st)
		elif is_dying:
			var dm_d: Dictionary = dying_by_uid[uid] as Dictionary
			var dm_p: float = 1.0 - clampf(float(dm_d["life"]) / maxf(0.05, float(dm_d["max_life"])), 0.0, 1.0)
			var dm_pos: Vector2 = dm_d["pos"] as Vector2
			var dm_y: float = ChunkData.sample_walkable_y(dm_pos.x, dm_pos.y) + sin(minf(dm_p * 1.4, 1.0) * PI) * 0.42
			anc.visible = true
			anc.position = Vector3(dm_pos.x, dm_y, dm_pos.y)
			anc.rotation = Vector3(-deg_to_rad(dm_p * 78.0), -float(dm_d.get("facing", 0.0)) + PI * 0.5, deg_to_rad(dm_p * 22.0))
			var shrink_s: float = base_sc * (1.0 if dm_p < 0.58 else clampf(1.0 - (dm_p - 0.58) / 0.42, 0.05, 1.0))
			anc.scale = Vector3(shrink_s, shrink_s, shrink_s)
			if ring != null:
				ring.visible = false
			var crown_dead: Node3D = ent.get("crown") as Node3D
			if crown_dead != null and is_instance_valid(crown_dead):
				crown_dead.visible = false
			if not rig.is_empty():
				RigLoader.animate_unit_rig(rig, _time_acc + float(uid) * 0.37, {
					"weapon_id": "cutlass", "in_mech": false, "mech_id": "",
					"alive": false, "hit_flash_t": 0.1 if dm_p < 0.28 else 0.0,
				})
		else:
			if anc.visible:
				anc.visible = false
			if not rig.is_empty():
				RigLoader.set_rig_active(rig, false)
			if ring != null and ring.visible:
				ring.visible = false
			var crown_dead: Node3D = ent.get("crown") as Node3D
			if crown_dead != null and is_instance_valid(crown_dead) and crown_dead.visible:
				crown_dead.visible = false


func _sync_projectiles_3d() -> void:
	# All projectiles (Rifle tracers, Crit spirals + Mach rings, Staff comets, Mech plasma darts, Scythe Q Soul Chain)
	# are rendered 1:1 with Main Arena PvP by AnimeVfx.draw_anime_projectile() + 3D spinning hook in AnimeSkillVfx3D!
	for mi in _proj_pool:
		if mi != null and is_instance_valid(mi):
			mi.visible = false


func _make_sb(bg: Color, bdr: Color, bw: int = 2, rad: int = 8) -> StyleBoxFlat:
	## Unified RuneUITheme chamfered 45-deg octagonal obsidian-brass plate style across all gameplay HUD elements!
	return RuneTheme.make_plate(bg, bdr, bw, mini(rad, 8), 0, 0, 6 if bw >= 2 else 0)


func _build_combat_hud(overlay_layer: CanvasLayer, hud_layer: CanvasLayer) -> void:
	# 1. Full-screen 2D Combat Overlay (Layer 1: strictly BELOW Minimap, Toolbar & Modals!)
	_overlay_ctrl = Control.new()
	_overlay_ctrl.name = "WorldCombatOverlay2D"
	_overlay_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay_ctrl.draw.connect(_draw_combat_overlay)
	overlay_layer.add_child(_overlay_ctrl)

	# 2. Bottom-Center Compact Combat Bar (Layer 2: below Modals, exact 592px width matching 7-slot panel -> ZERO dead margins!)
	_hud_bar = Control.new()
	_hud_bar.name = "WorldCombatActionBar"
	_hud_bar.anchor_left = 0.5; _hud_bar.anchor_right = 0.5
	_hud_bar.anchor_top = 1.0; _hud_bar.anchor_bottom = 1.0
	_hud_bar.offset_left = -296; _hud_bar.offset_right = 296
	_hud_bar.offset_top = -132; _hud_bar.offset_bottom = -8
	_hud_bar.mouse_filter = Control.MOUSE_FILTER_STOP
	hud_layer.add_child(_hud_bar)

	# Row 1 (Top of Bar): Clean Centered HP, Mech & Lv/EXP/Gold Gauges (field [1..5] weapon hot-swap removed — swap via Camp Armory NPC!)
	var top_hb := HBoxContainer.new()
	_top_hb = top_hb
	top_hb.position = Vector2(10, 0); top_hb.size = Vector2(572, 30)
	top_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	top_hb.add_theme_constant_override("separation", 6)
	_hud_bar.add_child(top_hb)

	_class_btns.clear()

	# Crisp Wide HP Bar + Mech Bar + Lv/EXP/Gold Pill aligned flush over the 572px Action Bar
	var hp_bg := Panel.new()
	_hp_bg = hp_bg
	hp_bg.custom_minimum_size = Vector2(200, 28)
	hp_bg.add_theme_stylebox_override("panel", _make_sb(Color(0.08, 0.05, 0.06, 0.92), Color(0.35, 0.85, 0.50, 0.85), 1, 6))
	top_hb.add_child(hp_bg)
	_hp_fill = ColorRect.new()
	_hp_fill.position = Vector2(2, 2); _hp_fill.size = Vector2(196, 24)
	_hp_fill.color = Color(0.18, 0.78, 0.40, 0.92)
	_hp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_bg.add_child(_hp_fill)
	_hp_sh_fill = ColorRect.new()
	_hp_sh_fill.position = Vector2(2, 2); _hp_sh_fill.size = Vector2(0, 24)
	_hp_sh_fill.color = Color(0.95, 0.98, 1.00, 0.86)
	_hp_sh_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_bg.add_child(_hp_sh_fill)
	_hp_lbl = Label.new()
	_hp_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hp_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hp_lbl.clip_text = true
	_hp_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_hp_lbl.add_theme_font_size_override("font_size", 13)
	_hp_lbl.add_theme_color_override("font_color", Color.WHITE)
	_hp_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	_hp_lbl.add_theme_constant_override("outline_size", 2)
	hp_bg.add_child(_hp_lbl)

	var mg_bg := Panel.new()
	_mg_bg = mg_bg
	mg_bg.custom_minimum_size = Vector2(156, 28)
	mg_bg.add_theme_stylebox_override("panel", _make_sb(Color(0.08, 0.07, 0.04, 0.92), Color(0.98, 0.76, 0.24, 0.88), 1, 6))
	top_hb.add_child(mg_bg)
	_mech_fill = ColorRect.new()
	_mech_fill.position = Vector2(2, 2); _mech_fill.size = Vector2(152, 24)
	_mech_fill.color = Color(0.96, 0.68, 0.16, 0.92)
	_mech_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mg_bg.add_child(_mech_fill)
	_mech_lbl = Label.new()
	_mech_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_mech_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mech_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_mech_lbl.clip_text = true
	_mech_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_mech_lbl.add_theme_font_size_override("font_size", 12)
	_mech_lbl.add_theme_color_override("font_color", Color.WHITE)
	_mech_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	_mech_lbl.add_theme_constant_override("outline_size", 2)
	mg_bg.add_child(_mech_lbl)

	# Compact Lv + EXP Bar + Gold Pill (replaces vanity XP counter!)
	var kb_p := Panel.new()
	_kb_p = kb_p
	kb_p.custom_minimum_size = Vector2(204, 28)
	kb_p.add_theme_stylebox_override("panel", _make_sb(Color(0.06, 0.08, 0.11, 0.94), Color(0.86, 0.72, 0.36, 0.88), 1, 6))
	top_hb.add_child(kb_p)
	_exp_fill = ColorRect.new()
	_exp_fill.position = Vector2(2, 22); _exp_fill.size = Vector2(0, 4)
	_exp_fill.color = Color(0.32, 0.88, 1.00, 0.95)
	_exp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	kb_p.add_child(_exp_fill)
	_kill_lbl = Label.new()
	_kill_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_kill_lbl.text = "Lv.1 · 0 G"
	_kill_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_kill_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_kill_lbl.clip_text = true
	_kill_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_kill_lbl.add_theme_font_size_override("font_size", 13)
	_kill_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.56))
	_kill_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	_kill_lbl.add_theme_constant_override("outline_size", 2)
	kb_p.add_child(_kill_lbl)
	_lv_lbl = _kill_lbl

	# Row 2: 7-Slot Action Bar (LMB, Q, E, C, Space, V, + Mech [R]) centered cleanly inside 592px bar!
	var slots_panel := Panel.new()
	_slots_panel = slots_panel
	slots_panel.position = Vector2(10, 34); slots_panel.size = Vector2(572, 86)
	slots_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	slots_panel.add_theme_stylebox_override("panel", RuneTheme.make_plate(Color(0.052, 0.080, 0.115, 0.92), RuneTheme.COL_BRASS, 2, 8, 0, 0, 10))
	_hud_bar.add_child(slots_panel)
	RuneTheme.attach_brass_corners(slots_panel, RuneTheme.COL_BRASS, 10.0)

	var slot_defs: Array = [
		[-1, "ซ้าย",  "โจมตี"],
		[ 0, "Q",     "สกิล 1"],
		[ 1, "E",     "สกิล 2"],
		[ 4, "C",     "เกราะ"],
		[ 5, "Space", "พุ่ง"],
		[ 6, "V",     "ยาฮีล"],
	]
	_kill_banner_refs = GvgClassHud.build_kill_banner(hud_layer)
	if _kill_banner_refs.has("root") and is_instance_valid(_kill_banner_refs["root"]):
		var kb_pn: Control = _kill_banner_refs["root"] as Control
		kb_pn.offset_top = 118.0; kb_pn.offset_bottom = 164.0
	_slot_btns.clear(); _slot_icons.clear(); _slot_names.clear(); _slot_key_lbls.clear(); _slot_cd_rects.clear(); _slot_cd_lbls.clear()
	for i in range(6):
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.position = Vector2(10 + i * 79, 6); b.size = Vector2(72, 74)
		b.add_theme_stylebox_override("normal", _make_sb(Color(0.10, 0.13, 0.16, 0.96), Color(0.84, 0.68, 0.30, 0.90), 2, 10))
		b.add_theme_stylebox_override("hover", _make_sb(Color(0.16, 0.22, 0.28, 0.98), Color(1.0, 0.88, 0.42), 2, 10))
		var cap_s: int = int(slot_defs[i][0])
		if cap_s == 0 or cap_s == 1:
			# Mouse-Only Hold-to-Charge support! Clicking quickly casts immediately; holding charges Boss Break!
			b.button_down.connect(func():
				if _on_slot_hold_cb.is_valid():
					_on_slot_hold_cb.call(cap_s, true)
			)
			b.button_up.connect(func():
				if _on_slot_hold_cb.is_valid():
					_on_slot_hold_cb.call(cap_s, false)
				elif _on_slot_cb.is_valid():
					_on_slot_cb.call(cap_s, true)
			)
		else:
			b.pressed.connect(func():
				if _on_slot_cb.is_valid():
					_on_slot_cb.call(cap_s, true)
			)
		slots_panel.add_child(b)
		_slot_btns.append(b)

		var ic := TextureRect.new()
		ic.position = Vector2(15, 6); ic.size = Vector2(42, 42)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(ic)
		_slot_icons.append(ic)

		var kl := Label.new()
		kl.text = str(slot_defs[i][1]); kl.position = Vector2(5, 2)
		kl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		kl.add_theme_font_size_override("font_size", 12)
		kl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.42))
		kl.add_theme_color_override("font_outline_color", Color.BLACK)
		kl.add_theme_constant_override("outline_size", 2)
		b.add_child(kl)
		_slot_key_lbls.append(kl)

		var nl := Label.new()
		nl.text = str(slot_defs[i][2]); nl.position = Vector2(1, 51); nl.size = Vector2(70, 20)
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nl.clip_text = true
		nl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		nl.add_theme_font_size_override("font_size", 12)
		nl.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
		nl.add_theme_color_override("font_outline_color", Color.BLACK)
		nl.add_theme_constant_override("outline_size", 2)
		b.add_child(nl)
		_slot_names.append(nl)

		var cd_r := ColorRect.new()
		cd_r.position = Vector2(2, 2); cd_r.size = Vector2(68, 0)
		cd_r.color = Color(0.01, 0.02, 0.05, 0.82)
		cd_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(cd_r)
		_slot_cd_rects.append(cd_r)

		var cd_l := Label.new()
		cd_l.set_anchors_preset(Control.PRESET_FULL_RECT)
		cd_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cd_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cd_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cd_l.add_theme_font_size_override("font_size", 22)
		cd_l.add_theme_color_override("font_color", Color(1.0, 0.94, 0.50))
		cd_l.add_theme_color_override("font_outline_color", Color.BLACK)
		cd_l.add_theme_constant_override("outline_size", 4)
		b.add_child(cd_l)
		_slot_cd_lbls.append(cd_l)

		var fl_r := ColorRect.new()
		fl_r.position = Vector2(2, 2); fl_r.size = Vector2(68, 70)
		fl_r.color = Color(1.0, 0.94, 0.52, 0.0)
		fl_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fl_r.visible = false
		b.add_child(fl_r)
		_slot_flash_rects.append(fl_r)

	# Slot 7: Rune-Mech Transform [R]
	_mech_btn = Button.new()
	_mech_btn.focus_mode = Control.FOCUS_NONE
	_mech_btn.position = Vector2(490, 6); _mech_btn.size = Vector2(72, 74)
	_mech_btn.add_theme_stylebox_override("normal", _make_sb(Color(0.14, 0.11, 0.06, 0.96), Color(1.0, 0.78, 0.24, 0.95), 2, 10))
	_mech_btn.add_theme_stylebox_override("hover", _make_sb(Color(0.24, 0.18, 0.08, 0.98), Color(1.0, 0.92, 0.46), 3, 10))
	_mech_btn.pressed.connect(func():
		if _on_mech_cb.is_valid():
			_on_mech_cb.call()
	)
	slots_panel.add_child(_mech_btn)

	var mic := TextureRect.new()
	mic.texture = SkillIcons.get_skill_icon("buff_overdrive")
	mic.position = Vector2(15, 6); mic.size = Vector2(42, 42)
	mic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mech_btn.add_child(mic)

	_mech_cd_rect = ColorRect.new()
	_mech_cd_rect.position = Vector2(2, 2); _mech_cd_rect.size = Vector2(68, 0)
	_mech_cd_rect.color = Color(0.01, 0.02, 0.05, 0.76)
	_mech_cd_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mech_cd_rect.visible = false
	_mech_btn.add_child(_mech_cd_rect)

	_mech_flash_rect = ColorRect.new()
	_mech_flash_rect.position = Vector2(2, 2); _mech_flash_rect.size = Vector2(68, 70)
	_mech_flash_rect.color = Color(1.0, 0.92, 0.42, 0.0)
	_mech_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mech_flash_rect.visible = false
	_mech_btn.add_child(_mech_flash_rect)

	var mkl := Label.new()
	mkl.text = "R"; mkl.position = Vector2(6, 2)
	mkl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mkl.add_theme_font_size_override("font_size", 12)
	mkl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.36))
	mkl.add_theme_color_override("font_outline_color", Color.BLACK)
	mkl.add_theme_constant_override("outline_size", 2)
	_mech_btn.add_child(mkl)
	_mech_key_lbl = mkl

	_mech_cd_lbl = Label.new()
	_mech_cd_lbl.text = "หุ่นรูน"
	_mech_cd_lbl.position = Vector2(1, 51); _mech_cd_lbl.size = Vector2(70, 20)
	_mech_cd_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mech_cd_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mech_cd_lbl.add_theme_font_size_override("font_size", 12)
	_mech_cd_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.56))
	_mech_cd_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	_mech_cd_lbl.add_theme_constant_override("outline_size", 2)
	_mech_btn.add_child(_mech_cd_lbl)

	# 3. Top-Center Compact PvP Scoreboard Pill + Quick Exit PvP Button (visible ONLY during PvP Clash!)
	_pvp_score_panel = PanelContainer.new()
	_pvp_score_panel.anchor_left = 0.5; _pvp_score_panel.anchor_right = 0.5
	_pvp_score_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_pvp_score_panel.offset_left = -210; _pvp_score_panel.offset_right = 210
	_pvp_score_panel.offset_top = 80; _pvp_score_panel.offset_bottom = 114
	var psb := _make_sb(Color(0.05, 0.07, 0.11, 0.90), Color(0.88, 0.74, 0.38, 0.90), 2, 9)
	psb.content_margin_left = 14; psb.content_margin_right = 10
	psb.content_margin_top = 3; psb.content_margin_bottom = 3
	_pvp_score_panel.add_theme_stylebox_override("panel", psb)
	_pvp_score_panel.visible = false
	hud_layer.add_child(_pvp_score_panel)
	var pvp_hb := HBoxContainer.new()
	pvp_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	pvp_hb.add_theme_constant_override("separation", 10)
	_pvp_score_panel.add_child(pvp_hb)
	_pvp_score_lbl = Label.new()
	_pvp_score_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pvp_score_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_pvp_score_lbl.add_theme_font_size_override("font_size", 15)
	_pvp_score_lbl.add_theme_color_override("font_color", Color(0.98, 0.96, 0.86))
	pvp_hb.add_child(_pvp_score_lbl)
	_pvp_exit_btn = Button.new()
	_pvp_exit_btn.text = "× ออก PvP"
	_pvp_exit_btn.focus_mode = Control.FOCUS_NONE
	_pvp_exit_btn.add_theme_font_size_override("font_size", 12)
	_pvp_exit_btn.add_theme_color_override("font_color", Color(1.0, 0.94, 0.92))
	var ex_sb := _make_sb(Color(0.46, 0.12, 0.16, 0.94), Color(1.0, 0.44, 0.44, 0.95), 1, 6)
	ex_sb.content_margin_left = 8; ex_sb.content_margin_right = 8
	ex_sb.content_margin_top = 2; ex_sb.content_margin_bottom = 2
	_pvp_exit_btn.add_theme_stylebox_override("normal", ex_sb)
	var ex_hov := _make_sb(Color(0.64, 0.16, 0.22, 0.98), Color(1.0, 0.68, 0.56, 1.0), 1, 6)
	ex_hov.content_margin_left = 8; ex_hov.content_margin_right = 8
	ex_hov.content_margin_top = 2; ex_hov.content_margin_bottom = 2
	_pvp_exit_btn.add_theme_stylebox_override("hover", ex_hov)
	_pvp_exit_btn.pressed.connect(func() -> void:
		if on_pvp_exit_cb.is_valid():
			on_pvp_exit_cb.call()
		elif sim != null:
			set_pvp_mode(0, sim.hero["pos"] as Vector2)
	)
	pvp_hb.add_child(_pvp_exit_btn)

	# 3B. Top-Center 5-Wave Rift Gauntlet HUD Banner (shifts cleanly below Boss HP bar on Boss waves!)
	_gauntlet_banner = PanelContainer.new()
	_gauntlet_banner.anchor_left = 0.5; _gauntlet_banner.anchor_right = 0.5
	_gauntlet_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_gauntlet_banner.offset_left = -255; _gauntlet_banner.offset_right = 255
	_gauntlet_banner.offset_top = 80; _gauntlet_banner.offset_bottom = 114
	var gsb := _make_sb(Color(0.08, 0.05, 0.14, 0.94), Color(0.84, 0.48, 1.00, 0.94), 2, 9)
	gsb.content_margin_left = 14; gsb.content_margin_right = 10
	gsb.content_margin_top = 3; gsb.content_margin_bottom = 3
	_gauntlet_banner.add_theme_stylebox_override("panel", gsb)
	_gauntlet_banner.visible = false
	hud_layer.add_child(_gauntlet_banner)
	var g_hb := HBoxContainer.new()
	g_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	g_hb.add_theme_constant_override("separation", 10)
	_gauntlet_banner.add_child(g_hb)
	_lbl_gauntlet = Label.new()
	_lbl_gauntlet.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_gauntlet.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lbl_gauntlet.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lbl_gauntlet.clip_text = true
	_lbl_gauntlet.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_lbl_gauntlet.add_theme_font_size_override("font_size", 14)
	_lbl_gauntlet.add_theme_color_override("font_color", Color(1.00, 0.92, 0.62))
	g_hb.add_child(_lbl_gauntlet)
	_btn_gauntlet_exit = Button.new()
	_btn_gauntlet_exit.text = "× ยอมแพ้"
	_btn_gauntlet_exit.focus_mode = Control.FOCUS_NONE
	_btn_gauntlet_exit.custom_minimum_size = Vector2(72, 28)
	_btn_gauntlet_exit.add_theme_font_size_override("font_size", 12)
	_btn_gauntlet_exit.add_theme_color_override("font_color", Color(1.0, 0.94, 0.92))
	_btn_gauntlet_exit.add_theme_stylebox_override("normal", ex_sb)
	_btn_gauntlet_exit.add_theme_stylebox_override("hover", ex_hov)
	_btn_gauntlet_exit.pressed.connect(func() -> void: cancel_rift_gauntlet("ยกเลิกการท้าทายรอยแยกหอคอย"))
	g_hb.add_child(_btn_gauntlet_exit)

	# 4. Top-Center Portal Boss HP Bar (visible ONLY when a Dungeon Rift / Cavern Boss is active!)
	_boss_bar_panel = PanelContainer.new()
	_boss_bar_panel.anchor_left = 0.5; _boss_bar_panel.anchor_right = 0.5
	_boss_bar_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_boss_bar_panel.offset_left = -236; _boss_bar_panel.offset_right = 236
	_boss_bar_panel.offset_top = 82; _boss_bar_panel.offset_bottom = 116
	var bsb := RuneTheme.make_plate(Color(0.10, 0.04, 0.08, 0.94), Color(1.0, 0.38, 0.44, 0.96), 2, 7, 2, 2, 10)
	_boss_bar_panel.add_theme_stylebox_override("panel", bsb)
	_boss_bar_panel.visible = false
	hud_layer.add_child(_boss_bar_panel)
	RuneTheme.attach_brass_corners(_boss_bar_panel, Color(1.0, 0.56, 0.42, 0.92), 8.0)
	var b_wrap := Control.new()
	b_wrap.name = "BossBarInner"
	b_wrap.clip_contents = true
	b_wrap.custom_minimum_size = Vector2(468, 30)
	_boss_bar_panel.add_child(b_wrap)
	_boss_bar_fill = ColorRect.new()
	_boss_bar_fill.position = Vector2(2, 2); _boss_bar_fill.size = Vector2(464, 26)
	_boss_bar_fill.color = Color(0.88, 0.16, 0.26, 0.92)
	b_wrap.add_child(_boss_bar_fill)
	_boss_bar_lbl = Label.new()
	_boss_bar_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_boss_bar_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_bar_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_boss_bar_lbl.clip_text = true
	_boss_bar_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_boss_bar_lbl.add_theme_font_size_override("font_size", 14)
	_boss_bar_lbl.add_theme_color_override("font_color", Color(1.0, 0.95, 0.82))
	_boss_bar_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	_boss_bar_lbl.add_theme_constant_override("outline_size", 3)
	b_wrap.add_child(_boss_bar_lbl)

	# 5. Senior-Legible Top-Right Guided Quest Card (PC: Progress Bar + Navigate Button, expands cleanly beneath Minimap!)
	_quest_panel = PanelContainer.new()
	_quest_panel.anchor_left = 1.0; _quest_panel.anchor_right = 1.0
	_quest_panel.grow_vertical = Control.GROW_DIRECTION_END
	_quest_panel.offset_left = -256; _quest_panel.offset_right = -14
	_quest_panel.offset_top = 188; _quest_panel.offset_bottom = 290
	var qsb := RuneTheme.make_plate(Color(0.052, 0.080, 0.118, 0.92), RuneTheme.COL_BRASS, 2, 8, 10, 7, 10)
	_quest_panel.add_theme_stylebox_override("panel", qsb)
	_quest_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_layer.add_child(_quest_panel)
	RuneTheme.attach_brass_corners(_quest_panel, RuneTheme.COL_BRASS, 9.0)
	var q_vb := VBoxContainer.new()
	q_vb.custom_minimum_size = Vector2(222, 0)
	q_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	q_vb.add_theme_constant_override("separation", 4)
	_quest_panel.add_child(q_vb)
	_quest_title_lbl = Label.new()
	_quest_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_quest_title_lbl.custom_minimum_size = Vector2(222, 0)
	_quest_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	_quest_title_lbl.add_theme_font_size_override("font_size", 14)
	_quest_title_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.44))
	_quest_title_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	_quest_title_lbl.add_theme_constant_override("outline_size", 2)
	q_vb.add_child(_quest_title_lbl)
	_quest_prog_bg = ColorRect.new()
	_quest_prog_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_quest_prog_bg.custom_minimum_size = Vector2(204, 6)
	_quest_prog_bg.color = Color(0.08, 0.12, 0.16, 0.94)
	q_vb.add_child(_quest_prog_bg)
	_quest_prog_fill = ColorRect.new()
	_quest_prog_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_quest_prog_fill.position = Vector2.ZERO; _quest_prog_fill.size = Vector2(0, 6)
	_quest_prog_fill.color = Color(0.36, 0.96, 0.64, 0.98)
	_quest_prog_bg.add_child(_quest_prog_fill)
	_quest_desc_lbl = Label.new()
	_quest_desc_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_quest_desc_lbl.custom_minimum_size = Vector2(222, 0)
	_quest_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	_quest_desc_lbl.add_theme_font_size_override("font_size", 13)
	_quest_desc_lbl.add_theme_color_override("font_color", Color(0.94, 0.97, 0.98))
	_quest_desc_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	_quest_desc_lbl.add_theme_constant_override("outline_size", 2)
	q_vb.add_child(_quest_desc_lbl)
	_quest_nav_btn = Button.new()
	_quest_nav_btn.focus_mode = Control.FOCUS_NONE
	_quest_nav_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	_quest_nav_btn.custom_minimum_size = Vector2(0, 28)
	_quest_nav_btn.text = "» นำทางไปยังเป้าหมาย"
	_quest_nav_btn.add_theme_font_size_override("font_size", 12)
	_quest_nav_btn.add_theme_color_override("font_color", Color(0.96, 0.98, 0.94))
	_quest_nav_btn.add_theme_stylebox_override("normal", _make_sb(Color(0.10, 0.24, 0.20, 0.94), Color(0.38, 0.92, 0.72, 0.90), 1, 7))
	_quest_nav_btn.add_theme_stylebox_override("hover", _make_sb(Color(0.14, 0.34, 0.28, 0.98), Color(1.0, 0.90, 0.44), 1, 7))
	_quest_nav_btn.pressed.connect(func() -> void:
		if _on_quest_nav_cb.is_valid():
			_on_quest_nav_cb.call(get_quest_objective())
	)
	q_vb.add_child(_quest_nav_btn)

	# 5B. Mobile Collapsible Quest Pill + Expandable Card (Top-Right cleanly BELOW compact Minimap — 0% overlap on iPhone 8 & iPad!)
	_mob_quest_pill = Button.new()
	_mob_quest_pill.name = "MobileQuestPill"
	_mob_quest_pill.focus_mode = Control.FOCUS_NONE
	_mob_quest_pill.anchor_left = 1.0; _mob_quest_pill.anchor_right = 1.0
	_mob_quest_pill.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_mob_quest_pill.offset_left = -168; _mob_quest_pill.offset_right = -12
	_mob_quest_pill.offset_top = 128; _mob_quest_pill.offset_bottom = 160
	_mob_quest_pill.text = "★ ภารกิจ ▼"
	_mob_quest_pill.add_theme_font_size_override("font_size", 13)
	_mob_quest_pill.add_theme_color_override("font_color", Color(1.0, 0.94, 0.54))
	_mob_quest_pill.add_theme_stylebox_override("normal", _make_sb(Color(0.05, 0.09, 0.12, 0.92), Color(0.92, 0.78, 0.36, 0.94), 2, 10))
	_mob_quest_pill.add_theme_stylebox_override("hover", _make_sb(Color(0.10, 0.16, 0.20, 0.96), Color(1.0, 0.90, 0.46), 2, 10))
	_mob_quest_pill.pressed.connect(func() -> void:
		_mob_quest_expanded = not _mob_quest_expanded
		if _mob_quest_card != null:
			_mob_quest_card.visible = _is_mobile_ui and _mob_quest_expanded and (pvp_mode == 0) and (not _mob_menu_open)
			_mob_quest_card.reset_size()
	)
	_mob_quest_pill.visible = false
	hud_layer.add_child(_mob_quest_pill)

	_mob_quest_card = PanelContainer.new()
	_mob_quest_card.name = "MobileQuestCard"
	_mob_quest_card.anchor_left = 1.0; _mob_quest_card.anchor_right = 1.0
	_mob_quest_card.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_mob_quest_card.grow_vertical = Control.GROW_DIRECTION_END
	_mob_quest_card.offset_left = -244; _mob_quest_card.offset_right = -12
	_mob_quest_card.offset_top = 164; _mob_quest_card.offset_bottom = 276
	var mqsb := _make_sb(Color(0.04, 0.08, 0.11, 0.95), Color(0.92, 0.78, 0.38, 0.94), 2, 10)
	mqsb.content_margin_left = 10; mqsb.content_margin_right = 10
	mqsb.content_margin_top = 7; mqsb.content_margin_bottom = 7
	_mob_quest_card.add_theme_stylebox_override("panel", mqsb)
	_mob_quest_card.visible = false
	hud_layer.add_child(_mob_quest_card)
	var mq_vb := VBoxContainer.new()
	mq_vb.add_theme_constant_override("separation", 4)
	_mob_quest_card.add_child(mq_vb)
	_mob_quest_title_lbl = Label.new()
	_mob_quest_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	_mob_quest_title_lbl.custom_minimum_size = Vector2(210, 0)
	_mob_quest_title_lbl.add_theme_font_size_override("font_size", 13)
	_mob_quest_title_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.44))
	mq_vb.add_child(_mob_quest_title_lbl)
	var mq_pb := ColorRect.new()
	mq_pb.custom_minimum_size = Vector2(210, 6)
	mq_pb.color = Color(0.08, 0.12, 0.16, 0.95)
	mq_vb.add_child(mq_pb)
	_mob_quest_prog_fill = ColorRect.new()
	_mob_quest_prog_fill.position = Vector2.ZERO; _mob_quest_prog_fill.size = Vector2(0, 6)
	_mob_quest_prog_fill.color = Color(0.36, 0.96, 0.64, 0.98)
	mq_pb.add_child(_mob_quest_prog_fill)
	_mob_quest_desc_lbl = Label.new()
	_mob_quest_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	_mob_quest_desc_lbl.custom_minimum_size = Vector2(210, 0)
	_mob_quest_desc_lbl.add_theme_font_size_override("font_size", 12)
	_mob_quest_desc_lbl.add_theme_color_override("font_color", Color(0.94, 0.97, 0.98))
	mq_vb.add_child(_mob_quest_desc_lbl)
	_mob_quest_nav_btn = Button.new()
	_mob_quest_nav_btn.focus_mode = Control.FOCUS_NONE
	_mob_quest_nav_btn.custom_minimum_size = Vector2(0, 36)
	_mob_quest_nav_btn.text = "» นำทางไปเป้าหมาย"
	_mob_quest_nav_btn.add_theme_font_size_override("font_size", 13)
	_mob_quest_nav_btn.add_theme_color_override("font_color", Color(0.96, 0.99, 0.95))
	_mob_quest_nav_btn.add_theme_stylebox_override("normal", _make_sb(Color(0.10, 0.30, 0.24, 0.96), Color(0.42, 0.96, 0.74, 0.94), 1, 8))
	_mob_quest_nav_btn.pressed.connect(func() -> void:
		_mob_quest_expanded = false
		if _mob_quest_card != null:
			_mob_quest_card.visible = false
		if _on_quest_nav_cb.is_valid():
			_on_quest_nav_cb.call(get_quest_objective())
	)
	mq_vb.add_child(_mob_quest_nav_btn)

	# 6. Legible Top-Left Mobile HP / Lv / EXP / Gold Status Strip (cleanly BELOW [◆ ตั้งค่า] so opening menu NEVER overlaps it!)
	_mob_status_panel = PanelContainer.new()
	_mob_status_panel.position = Vector2(14, 62)
	var msb := _make_sb(Color(0.05, 0.08, 0.10, 0.90), Color(0.84, 0.72, 0.38, 0.90), 2, 10)
	msb.content_margin_left = 10; msb.content_margin_right = 10
	msb.content_margin_top = 6; msb.content_margin_bottom = 6
	_mob_status_panel.add_theme_stylebox_override("panel", msb)
	_mob_status_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mob_status_panel.visible = false
	hud_layer.add_child(_mob_status_panel)
	var m_vb := VBoxContainer.new()
	m_vb.add_theme_constant_override("separation", 4)
	_mob_status_panel.add_child(m_vb)
	var m_top := HBoxContainer.new()
	m_top.add_theme_constant_override("separation", 8)
	m_vb.add_child(m_top)
	_mob_lv_lbl = Label.new()
	_mob_lv_lbl.text = "Lv.1 · 0 G"
	_mob_lv_lbl.add_theme_font_size_override("font_size", 15)
	_mob_lv_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.48))
	_mob_lv_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	_mob_lv_lbl.add_theme_constant_override("outline_size", 2)
	m_top.add_child(_mob_lv_lbl)
	var m_hp_bg := Panel.new()
	m_hp_bg.custom_minimum_size = Vector2(158, 26)
	m_hp_bg.add_theme_stylebox_override("panel", _make_sb(Color(0.08, 0.05, 0.06, 0.95), Color(0.35, 0.86, 0.50, 0.90), 1, 6))
	m_top.add_child(m_hp_bg)
	_mob_hp_fill = ColorRect.new()
	_mob_hp_fill.position = Vector2(2, 2); _mob_hp_fill.size = Vector2(154, 22)
	_mob_hp_fill.color = Color(0.18, 0.80, 0.42, 0.95)
	m_hp_bg.add_child(_mob_hp_fill)
	_mob_sh_fill = ColorRect.new()
	_mob_sh_fill.position = Vector2(156, 2); _mob_sh_fill.size = Vector2(0, 22)
	_mob_sh_fill.color = Color(0.95, 0.98, 1.00, 0.92)
	_mob_sh_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m_hp_bg.add_child(_mob_sh_fill)
	_mob_hp_lbl = Label.new()
	_mob_hp_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_mob_hp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mob_hp_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_mob_hp_lbl.add_theme_font_size_override("font_size", 14)
	_mob_hp_lbl.add_theme_color_override("font_color", Color.WHITE)
	_mob_hp_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	_mob_hp_lbl.add_theme_constant_override("outline_size", 2)
	m_hp_bg.add_child(_mob_hp_lbl)
	var m_exp_bg := ColorRect.new()
	m_exp_bg.custom_minimum_size = Vector2(256, 9)
	m_exp_bg.color = Color(0.08, 0.12, 0.16, 0.92)
	m_vb.add_child(m_exp_bg)
	_mob_exp_fill = ColorRect.new()
	_mob_exp_fill.position = Vector2.ZERO; _mob_exp_fill.size = Vector2(0, 9)
	_mob_exp_fill.color = Color(0.32, 0.88, 1.00, 0.98)
	m_exp_bg.add_child(_mob_exp_fill)

	# 7. HIG-Compliant Mobile Weapon Picker Pill (46px tall, grows horizontally cleanly for +20% Large Font!)
	_mob_weapon_btn = Button.new()
	_mob_weapon_btn.focus_mode = Control.FOCUS_NONE
	_mob_weapon_btn.anchor_left = 0.5; _mob_weapon_btn.anchor_right = 0.5
	_mob_weapon_btn.anchor_top = 1.0; _mob_weapon_btn.anchor_bottom = 1.0
	_mob_weapon_btn.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_mob_weapon_btn.offset_left = -94; _mob_weapon_btn.offset_right = 94
	_mob_weapon_btn.offset_top = -62; _mob_weapon_btn.offset_bottom = -16
	_mob_weapon_btn.text = "◆ อาวุธ: ปืนยาว ▼"
	_mob_weapon_btn.add_theme_font_size_override("font_size", 15)
	_mob_weapon_btn.add_theme_color_override("font_color", Color(0.98, 0.96, 0.88))
	_mob_weapon_btn.add_theme_stylebox_override("normal", _make_sb(Color(0.06, 0.10, 0.13, 0.92), Color(0.84, 0.72, 0.38, 0.92), 2, 12))
	_mob_weapon_btn.add_theme_stylebox_override("hover", _make_sb(Color(0.12, 0.18, 0.22, 0.96), Color(1.0, 0.88, 0.45), 2, 12))
	_mob_weapon_btn.pressed.connect(func() -> void:
		_mob_weapon_open = not _mob_weapon_open
		if _mob_weapon_popup != null:
			_mob_weapon_popup.visible = _mob_weapon_open
	)
	_mob_weapon_btn.visible = false
	hud_layer.add_child(_mob_weapon_btn)

	_mob_weapon_popup = PanelContainer.new()
	_mob_weapon_popup.anchor_left = 0.5; _mob_weapon_popup.anchor_right = 0.5
	_mob_weapon_popup.anchor_top = 1.0; _mob_weapon_popup.anchor_bottom = 1.0
	_mob_weapon_popup.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_mob_weapon_popup.offset_left = -220; _mob_weapon_popup.offset_right = 220
	_mob_weapon_popup.offset_top = -126; _mob_weapon_popup.offset_bottom = -68
	var wpsb := _make_sb(Color(0.04, 0.07, 0.10, 0.95), Color(0.88, 0.74, 0.38, 0.95), 2, 12)
	wpsb.content_margin_left = 8; wpsb.content_margin_right = 8
	wpsb.content_margin_top = 6; wpsb.content_margin_bottom = 6
	_mob_weapon_popup.add_theme_stylebox_override("panel", wpsb)
	_mob_weapon_popup.visible = false
	hud_layer.add_child(_mob_weapon_popup)
	var wp_hb := GridContainer.new()
	wp_hb.columns = 3
	wp_hb.add_theme_constant_override("h_separation", 5)
	wp_hb.add_theme_constant_override("v_separation", 5)
	_mob_weapon_popup.add_child(wp_hb)
	_mob_weapon_opts.clear()
	for mci in range(CLASS_LOADOUTS.size()):
		var mcl: Dictionary = CLASS_LOADOUTS[mci]
		var mb_w := Button.new()
		mb_w.focus_mode = Control.FOCUS_NONE
		mb_w.custom_minimum_size = Vector2(68, 36)
		mb_w.text = str(mcl["short"])
		mb_w.add_theme_font_size_override("font_size", 14)
		mb_w.add_theme_color_override("font_color", Color(0.98, 0.98, 0.98))
		mb_w.add_theme_stylebox_override("normal", _make_sb((mcl["col"] as Color).darkened(0.58), mcl["col"] as Color, 2, 9))
		var cap_mci: int = mci
		mb_w.pressed.connect(func() -> void:
			_mob_weapon_open = false
			_mob_weapon_popup.visible = false
			if _on_class_cb.is_valid():
				_on_class_cb.call(cap_mci)
		)
		wp_hb.add_child(mb_w)
		_mob_weapon_opts.append(mb_w)

	# 8. Active Buff & Debuff Icon Strip (Right Edge beneath Quest Card — 0% overlap on PC & iPhone 8!)
	_buff_strip_box = HBoxContainer.new()
	_buff_strip_box.name = "WorldActiveBuffStrip"
	_buff_strip_box.anchor_left = 1.0; _buff_strip_box.anchor_right = 1.0
	_buff_strip_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_buff_strip_box.offset_left = -354; _buff_strip_box.offset_right = -14
	_buff_strip_box.offset_top = 282; _buff_strip_box.offset_bottom = 326
	_buff_strip_box.alignment = BoxContainer.ALIGNMENT_END
	_buff_strip_box.add_theme_constant_override("separation", 5)
	_buff_strip_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_layer.add_child(_buff_strip_box)

	_buff_slots.clear()
	for _bi in range(7):
		var bp := Panel.new()
		bp.custom_minimum_size = Vector2(40, 40)
		bp.mouse_filter = Control.MOUSE_FILTER_PASS
		bp.visible = false
		var bsb_i := _make_sb(Color(0.05, 0.08, 0.12, 0.90), Color(0.96, 0.82, 0.34, 0.92), 2, 8)
		bp.add_theme_stylebox_override("panel", bsb_i)
		_buff_strip_box.add_child(bp)
		var bic := TextureRect.new()
		bic.position = Vector2(4, 4); bic.size = Vector2(32, 32)
		bic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		bic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bp.add_child(bic)
		var blv := Label.new()
		blv.position = Vector2(2, 0); blv.size = Vector2(36, 15)
		blv.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		blv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		blv.add_theme_font_size_override("font_size", 12)
		blv.add_theme_color_override("font_color", Color(1.0, 0.94, 0.42))
		blv.add_theme_color_override("font_outline_color", Color.BLACK)
		blv.add_theme_constant_override("outline_size", 2)
		bp.add_child(blv)
		var btm := Label.new()
		btm.position = Vector2(1, 22); btm.size = Vector2(38, 17)
		btm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		btm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btm.add_theme_font_size_override("font_size", 12)
		btm.add_theme_color_override("font_color", Color.WHITE)
		btm.add_theme_color_override("font_outline_color", Color.BLACK)
		btm.add_theme_constant_override("outline_size", 2)
		bp.add_child(btm)
		_buff_slots.append({"panel": bp, "sb": bsb_i, "icon": bic, "lv": blv, "sec": btm})

	# 9. Centered Non-Blocking Combat / Death / Respawn Toast Banner (cleanly below Top Location Banner!)
	_toast_panel = PanelContainer.new()
	_toast_panel.name = "WorldCombatToast"
	_toast_panel.anchor_left = 0.5; _toast_panel.anchor_right = 0.5
	_toast_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast_panel.offset_left = -190; _toast_panel.offset_right = 190
	_toast_panel.offset_top = 184; _toast_panel.offset_bottom = 224
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tsb := _make_sb(Color(0.05, 0.07, 0.11, 0.92), Color(0.94, 0.80, 0.42, 0.94), 2, 10)
	tsb.content_margin_left = 16; tsb.content_margin_right = 16
	tsb.content_margin_top = 6; tsb.content_margin_bottom = 6
	_toast_panel.add_theme_stylebox_override("panel", tsb)
	_toast_panel.visible = false
	hud_layer.add_child(_toast_panel)
	_toast_lbl = Label.new()
	_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_toast_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	_toast_lbl.custom_minimum_size = Vector2(280, 0)
	_toast_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_lbl.add_theme_font_size_override("font_size", 16)
	_toast_lbl.add_theme_color_override("font_color", Color(1.0, 0.94, 0.60))
	_toast_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	_toast_lbl.add_theme_constant_override("outline_size", 3)
	_toast_panel.add_child(_toast_lbl)

	# 10. Non-Blocking PvE Action Combo & Style Rank HUD (D -> SSS, auto-hidden when < 2 hits or in PvP!)
	_combo_panel = PanelContainer.new()
	_combo_panel.name = "WorldComboStylePanel"
	_combo_panel.anchor_left = 1.0; _combo_panel.anchor_right = 1.0
	_combo_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_combo_panel.offset_left = -196; _combo_panel.offset_right = -14
	_combo_panel.offset_top = 342; _combo_panel.offset_bottom = 408
	_combo_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var csb := _make_sb(Color(0.05, 0.07, 0.11, 0.88), Color(1.00, 0.84, 0.30, 0.92), 2, 10)
	csb.content_margin_left = 10; csb.content_margin_right = 10
	csb.content_margin_top = 5; csb.content_margin_bottom = 5
	_combo_panel.add_theme_stylebox_override("panel", csb)
	_combo_panel.visible = false
	hud_layer.add_child(_combo_panel)
	var c_vb := VBoxContainer.new()
	c_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c_vb.add_theme_constant_override("separation", 2)
	_combo_panel.add_child(c_vb)
	var c_top := HBoxContainer.new()
	c_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c_top.add_theme_constant_override("separation", 8)
	c_vb.add_child(c_top)
	_combo_rank_lbl = Label.new()
	_combo_rank_lbl.text = "S"
	_combo_rank_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_combo_rank_lbl.add_theme_font_size_override("font_size", 24)
	_combo_rank_lbl.add_theme_color_override("font_color", Color(1.00, 0.86, 0.24))
	_combo_rank_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	_combo_rank_lbl.add_theme_constant_override("outline_size", 4)
	c_top.add_child(_combo_rank_lbl)
	_combo_hits_lbl = Label.new()
	_combo_hits_lbl.text = "12 HIT"
	_combo_hits_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_combo_hits_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_combo_hits_lbl.add_theme_font_size_override("font_size", 16)
	_combo_hits_lbl.add_theme_color_override("font_color", Color(0.98, 0.98, 1.00))
	_combo_hits_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	_combo_hits_lbl.add_theme_constant_override("outline_size", 3)
	c_top.add_child(_combo_hits_lbl)
	_combo_title_lbl = Label.new()
	_combo_title_lbl.text = "คลั่งเหล็กไหล · +8% คริ"
	_combo_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_combo_title_lbl.add_theme_font_size_override("font_size", 12)
	_combo_title_lbl.add_theme_color_override("font_color", Color(0.92, 0.96, 1.00))
	_combo_title_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	_combo_title_lbl.add_theme_constant_override("outline_size", 2)
	c_vb.add_child(_combo_title_lbl)
	var c_bar_bg := ColorRect.new()
	c_bar_bg.custom_minimum_size = Vector2(142, 4)
	c_bar_bg.color = Color(0.10, 0.14, 0.18, 0.92)
	c_bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c_vb.add_child(c_bar_bg)
	_combo_bar_fill = ColorRect.new()
	_combo_bar_fill.position = Vector2.ZERO; _combo_bar_fill.size = Vector2(142, 4)
	_combo_bar_fill.color = Color(1.00, 0.86, 0.24)
	_combo_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c_bar_bg.add_child(_combo_bar_fill)


func show_toast(msg: String, col: Color = Color(1.0, 0.92, 0.56), dur: float = 2.6) -> void:
	if _toast_panel == null or _toast_lbl == null:
		return
	_toast_lbl.text = msg
	_toast_lbl.add_theme_color_override("font_color", col)
	var sb_t := _toast_panel.get_theme_stylebox("panel") as StyleBoxFlat
	if sb_t != null:
		sb_t.border_color = Color(col.r, col.g, col.b, 0.92)
	_toast_t = maxf(0.5, dur)
	_toast_panel.modulate.a = 1.0
	_toast_panel.visible = true


func _prewarm_mech_skill_icons() -> void:
	## Pre-renders Mech basic-attack & Q/E icons at boot so pressing [R] NEVER runs 85,000-pixel GDScript loops mid-combat!
	var mech_ids: Array[String] = ["blade_bot", "clanker", "shotgun_bot", "plasma_trooper", "arcane_orb"]
	var na_ids: Array[String] = ["na_mech_blade", "na_mech_clanker", "na_mech_ranger", "na_mech_plasma", "na_mech_orb"]
	for ni in na_ids:
		SkillIcons.get_skill_icon(ni)
	for mid in mech_ids:
		var md: Dictionary = MechReg.get_mech(mid)
		for sk in (md.get("skills", []) as Array):
			var sid: String = str((sk as Dictionary).get("id", ""))
			if not sid.is_empty():
				SkillIcons.get_skill_icon(sid)


func refresh_hotbar_icons() -> void:
	if sim == null or _slot_icons.size() < 6:
		return
	var wid: String = str(sim.hero.get("weapon_id", "steam_rifle"))
	var cid: String = str(sim.hero.get("chest_id", "pirate_coat"))
	var bid: String = str(sim.hero.get("boots_id", "gear_boots"))
	var mid: String = str(sim.hero.get("mech_id", "plasma_trooper"))
	var in_m: bool = float(sim.hero.get("mech_active_t", 0.0)) > 0.0
	var wdef: Dictionary = EquipReg.get_item_def("weapon", wid)
	var cdef: Dictionary = EquipReg.get_item_def("chest", cid)
	var bdef: Dictionary = EquipReg.get_item_def("boots", bid)
	var mdef: Dictionary = MechReg.get_mech(mid)
	var sks: Array = sim.get_active_skills_for_unit(sim.hero)
	var q_id: String = str((sks[0] as Dictionary).get("id", "rifle_w")) if sks.size() > 0 else "rifle_w"
	var e_id: String = str((sks[1] as Dictionary).get("id", "rifle_e")) if sks.size() > 1 else "rifle_e"
	var c_id: String = str((cdef.get("skill", {}) as Dictionary).get("id", "chest_lifesteal"))
	var b_id: String = str((bdef.get("skill", {}) as Dictionary).get("id", "dash_sprint"))

	var na_ic: String = "na_steam_rifle"
	if in_m:
		match mid:
			"blade_bot": na_ic = "na_mech_blade"
			"clanker": na_ic = "na_mech_clanker"
			"shotgun_bot": na_ic = "na_mech_ranger"
			"plasma_trooper": na_ic = "na_mech_plasma"
			"arcane_orb": na_ic = "na_mech_orb"
	else:
		match wid:
			"cutlass": na_ic = "na_cutlass"
			"brass_hammer": na_ic = "na_brass_hammer"
			"harpoon": na_ic = "na_harpoon"
			"steam_rifle": na_ic = "na_steam_rifle"
			"tide_staff": na_ic = "na_tide_staff"

	_slot_icons[0].texture = SkillIcons.get_skill_icon(na_ic)
	_slot_icons[1].texture = SkillIcons.get_skill_icon(q_id)
	_slot_icons[2].texture = SkillIcons.get_skill_icon(e_id)
	_slot_icons[3].texture = SkillIcons.get_skill_icon(c_id)
	_slot_icons[4].texture = SkillIcons.get_skill_icon(b_id)
	_slot_icons[5].texture = SkillIcons.get_skill_icon("potion_heal")
	_last_hotbar_icon_ids = [na_ic, q_id, e_id, c_id, b_id, "potion_heal"]
	var cur_ld: Dictionary = CLASS_LOADOUTS[active_class_idx]
	const MECH_SKILL_SHORT_TH := {
		"clanker_slash_q": "คลื่นแสง", "clanker_storm_e": "พายุดาบแสง",
		"mech_minigun_q": "ค้อนทลาย", "mech_quake_e": "สั่นปฐพี",
		"ranger_pull_q": "ตะขอแสง", "ranger_wing_e": "ผนึกสตั๊น",
		"plasma_fan_q": "เรลกัน", "plasma_cannon_e": "ระเบิดรูน",
		"orb_vortex_q": "หลุมดูด", "orb_emp_e": "ผ่า EMP",
	}
	var q_short: String = str(MECH_SKILL_SHORT_TH.get(q_id, cur_ld.get("q_lbl", "สกิล 1"))) if in_m else str(cur_ld.get("q_lbl", "สกิล 1"))
	var e_short: String = str(MECH_SKILL_SHORT_TH.get(e_id, cur_ld.get("e_lbl", "สกิล 2"))) if in_m else str(cur_ld.get("e_lbl", "สกิล 2"))
	if q_short.length() > 10: q_short = q_short.substr(0, 10)
	if e_short.length() > 10: e_short = e_short.substr(0, 10)
	const CHEST_LBLS := {
		"pirate_coat": "ดูดเลือด", "bastion_cuirass": "โล่ปราการ", "brass_plate": "โล่สะท้อน",
		"talisman_robe": "คลั่งรูน", "herbal_coat": "วงฮีลหมู่",
	}
	const BOOTS_LBLS := {
		"captain_boots": "พุ่งเงา", "iron_anchor_boots": "ปักหลัก", "wave_boots": "พุ่งฮีล",
		"gear_boots": "พุ่งหมอก", "medic_stride_boots": "วิ่งฮีล",
	}
	var c_short: String = str(CHEST_LBLS.get(str(equipped_gear.get("chest", "")), str(cur_ld.get("c_lbl", "เกราะ"))))
	var b_short: String = str(BOOTS_LBLS.get(str(equipped_gear.get("boots", "")), str(cur_ld.get("b_lbl", "พุ่ง"))))
	_last_action_labels = {"atk": "โจมตี", "q": q_short, "e": e_short, "chest": c_short, "dash": b_short, "pot": "ยาฮีล"}
	if _slot_names.size() >= 6:
		_slot_names[0].text = "โจมตี"
		_slot_names[1].text = q_short
		_slot_names[2].text = e_short
		_slot_names[3].text = c_short
		_slot_names[4].text = b_short
		_slot_names[5].text = "ยาฮีล"
	sync_key_labels(_pc_scheme)
	if _mob_weapon_btn != null:
		_mob_weapon_btn.text = "◆ อาวุธ: %s ▼" % str(cur_ld["short"])
	_refresh_slot_tooltips()
	for ci in range(_class_btns.size()):
		var cl: Dictionary = CLASS_LOADOUTS[ci]
		var col: Color = cl["col"] as Color
		var is_sel: bool = (ci == active_class_idx)
		var cwdef: Dictionary = EquipReg.get_item_def("weapon", str(cl["wid"]))
		_class_btns[ci].tooltip_text = "[%s] %s · %s\n%s" % [str(cl["key"]), str(cl["short"]), str(cwdef.get("role_tag_th", "")), str(cwdef.get("short_stat_th", ""))]
		_class_btns[ci].add_theme_stylebox_override("normal", _make_sb(
			col.darkened(0.55) if is_sel else Color(0.06, 0.09, 0.11, 0.86),
			col if is_sel else Color(0.45, 0.52, 0.55, 0.55), 2 if is_sel else 1, 7
		))


func get_hovered_hotbar_slot_range() -> float:
	## Returns exact world range (m) for whichever PC bottom hotbar button the mouse currently hovers (for 3D white range ring)!
	if sim == null or _is_mobile_ui or _slot_btns.size() < 6:
		return -1.0
	var map_idx: Array[int] = [-1, 0, 1, 4, 5, 6]
	for i in range(6):
		var b: Button = _slot_btns[i]
		if b != null and b.is_visible_in_tree() and b.is_hovered():
			var si: int = map_idx[i]
			if si < 0:
				return get_hero_attack_range()
			if si in [0, 1]:
				var sks: Array = sim.get_active_skills_for_unit(sim.hero)
				if si < sks.size():
					var sd: Dictionary = sks[si] as Dictionary
					var rng_h: float = float(sd.get("range", 0.0))
					var rad_h: float = float(sd.get("radius", 2.4))
					return maxf(rad_h, rng_h)
			if si == 4:
				var cid_h: String = str(sim.hero.get("chest_id", "pirate_coat"))
				return 4.2 if cid_h in ["herbal_coat", "bastion_cuirass"] else 5.5
			if si == 5:
				var bid_h: String = str(sim.hero.get("boots_id", "gear_boots"))
				if bid_h == "medic_stride_boots":
					return 4.2
				var bdef_h: Dictionary = EquipReg.get_item_def("boots", bid_h)
				var bsk_h: Dictionary = bdef_h.get("skill", {}) as Dictionary
				return float(bsk_h.get("dist", 4.6))
			return -1.0
	return -1.0


func _refresh_slot_tooltips() -> void:
	## Rich PC Hover Tooltips reflecting active pc_scheme keys, Mech form, AND real gear/pet/RO CDR!
	if sim == null or _slot_btns.size() < 6:
		return
	var wid: String = str(sim.hero.get("weapon_id", "steam_rifle"))
	var cid: String = str(sim.hero.get("chest_id", "pirate_coat"))
	var bid: String = str(sim.hero.get("boots_id", "gear_boots"))
	var mid: String = str(sim.hero.get("mech_id", "plasma_trooper"))
	var in_m: bool = float(sim.hero.get("mech_active_t", 0.0)) > 0.0
	var wdef: Dictionary = EquipReg.get_item_def("weapon", wid)
	var cdef: Dictionary = EquipReg.get_item_def("chest", cid)
	var bdef: Dictionary = EquipReg.get_item_def("boots", bid)
	var mdef: Dictionary = MechReg.get_mech(mid)
	var sks: Array = sim.get_active_skills_for_unit(sim.hero)
	var sk0: Dictionary = (sks[0] as Dictionary) if sks.size() > 0 else {}
	var sk1: Dictionary = (sks[1] as Dictionary) if sks.size() > 1 else {}
	var csk: Dictionary = cdef.get("skill", {}) as Dictionary
	var bsk: Dictionary = bdef.get("skill", {}) as Dictionary
	var cur_ld: Dictionary = CLASS_LOADOUTS[active_class_idx]
	# Compute exact CDR matching CombatSim.trigger_hero_skill (including force_pvp_cooldowns parity)!
	var head_id_u: String = str(sim.craft_sim.equipped["head"].get("item_id", ""))
	var pet_id_u: String = str(sim.craft_sim.equipped["pet"].get("item_id", ""))
	var hat_cdr: float = 0.10 if head_id_u == "steam_goggles" else 0.0
	var pet_cdr: float = 0.05 if pet_id_u == "clockwork_parrot" else 0.0
	var roul_cdr: float = sim.roulette.get_cdr_bonus(sim.gvg_sim.active) if sim.roulette != null else 0.0
	var ro_bon: Dictionary = sim.get_hero_ro_bonuses()
	var mast_cdr_tt: float = 0.0 if (pvp_mode > 0) else float(sim.hero.get("mastery_cdr_add", 0.0))
	var cdr_mult: float = maxf(0.55, 1.0 - hat_cdr - pet_cdr - roul_cdr - float(ro_bon.get("skill_cdr_add", 0.0)) - mast_cdr_tt)
	var chest_cdr: float = maxf(0.65, 1.0 - hat_cdr - pet_cdr)
	var dash_cdr: float = maxf(0.55, 1.0 - float(ro_bon.get("dash_cdr_add", 0.0)))
	var is_pvp_tt: bool = (pvp_mode > 0)
	var use_pvp_cd: bool = is_pvp_tt or sim.force_pvp_cooldowns
	var mode_tag: String = " · PvP" if is_pvp_tt else ""
	var pvp_q_m: float = (1.35 if in_m else 1.45) if use_pvp_cd else 1.0
	var pvp_e_m: float = (1.35 if in_m else 1.45) if use_pvp_cd else (0.72 if in_m else 1.0)
	var pvp_bt_m: float = 1.55 if use_pvp_cd else 1.0
	var k_q: String = "ขวา/Q" if _pc_scheme == "action" else "Q"
	var k_e: String = "Shift" if _pc_scheme == "action" else ("W" if _pc_scheme == "moba" else "E")
	var k_c: String = "C" if _pc_scheme == "hybrid" else "E"
	var k_p: String = "D/V" if _pc_scheme == "moba" else "V/F"
	var m_sh_pct: int = int(round(float(mdef.get("shield_pct", MechReg.MECH_SHIELD_PCT)) * 100.0))
	var m_cc_pct: int = int(round(float(mdef.get("cc_reduce", MechReg.MECH_CC_REDUCE)) * 100.0))
	var ch_tip: String = "เคล็ดลับ: กดค้าง >=0.5 วิ เพื่อเพิ่มระยะและดาเมจ!" if is_pvp_tt else "เคล็ดลับ: กดค้าง >=0.5 วิ เพื่อชาร์จขัดจังหวะบอส!"
	if in_m:
		_slot_btns[0].tooltip_text = "[ร่างหุ่น] %s\nพลังโจมตี +15%% · เกราะ +15%% · วิ่งไว +10%% · ลด CC -%d%%\nคลิกซ้ายค้าง = โจมตีต่อเนื่อง" % [str(mdef.get("name_th", "หุ่นรูน")), m_cc_pct]
	else:
		_slot_btns[0].tooltip_text = "%s (%s)\n%s\nคลิกซ้ายค้าง = โจมตีต่อเนื่อง" % [str(wdef.get("name_th", "โจมตี")), str(wdef.get("role_tag_th", "")), str(wdef.get("desc_th", ""))]
	_slot_btns[1].tooltip_text = "[%s] %s (CD %.1f วิ%s)\n%s\n%s" % [k_q, str(sk0.get("name_th", cur_ld.get("q_lbl", "สกิล 1"))), float(sk0.get("cd", 5.0)) * cdr_mult * pvp_q_m, mode_tag, str(sk0.get("desc_th", "")), ch_tip]
	_slot_btns[2].tooltip_text = "[%s] %s (CD %.1f วิ%s)\n%s\n%s" % [k_e, str(sk1.get("name_th", cur_ld.get("e_lbl", "สกิล 2"))), float(sk1.get("cd", 10.0)) * cdr_mult * pvp_e_m, mode_tag, str(sk1.get("desc_th", "")), ch_tip]
	_slot_btns[3].tooltip_text = "[%s] %s · %s (CD %.1f วิ%s)\n%s" % [k_c, str(csk.get("name_th", cur_ld.get("c_lbl", "เกราะ"))), str(cdef.get("name_th", "")), float(csk.get("cd", 18.0)) * chest_cdr, mode_tag, str(csk.get("desc_th", ""))]
	_slot_btns[4].tooltip_text = "[Space] %s (CD %.1f วิ%s)\n%s" % [str(bsk.get("name_th", cur_ld.get("b_lbl", "พุ่ง"))), float(bsk.get("cd", 7.0)) * dash_cdr * pvp_bt_m, mode_tag, str(bsk.get("desc_th", ""))]
	var pot_cd_tt: int = 20 if use_pvp_cd else 14
	var pot_desc_tt: String = "ฟื้นเลือดทันที 24%% + กางโล่ 8%% (โดนผลตัดฮีลใน PvP)" if is_pvp_tt else "ฟื้นเลือดทันที 35%% + กางโล่ 14%%"
	_slot_btns[5].tooltip_text = "[%s] ยาฟื้นพลังฉุกเฉิน (CD %d วิ%s)\n%s" % [k_p, pot_cd_tt, mode_tag, pot_desc_tt]
	if _mech_btn != null:
		if in_m:
			_mech_btn.tooltip_text = "[R] ระเบิดแกนเหล็กไหล! (Core Overload)\nกด [R] ซ้ำเพื่อระเบิดพลาสมารอบตัวแรงจัด (แรงขึ้น +35%% ใส่ศัตรูเลือด <40%%) แล้วดีดตัวกลับร่างคน!"
		else:
			_mech_btn.tooltip_text = "[R] ลงหุ่นเหล็กไหล: %s\nเกจ 100%% → ลงหุ่นล้าง CC + ช็อกเวฟรอบตัว + ปลดล็อกสกิลหุ่น + เกราะหุ่น %d%% (ตีแตก = ดีดออก!)" % [str(mdef.get("name_th", "หุ่นรูน")), m_sh_pct]


func sync_key_labels(scheme: String) -> void:
	_pc_scheme = scheme
	if _slot_key_lbls.size() < 6:
		return
	var ks: Array[String] = ["ซ้าย", "ขวา/Q", "Shift", "E", "Space", "V/F"]
	if scheme == "moba":
		ks = ["ซ้าย", "Q", "W", "E", "Space", "D/V"]
	elif scheme == "hybrid":
		ks = ["ซ้าย", "Q", "E", "C", "Space", "V/F"]
	for i in range(6):
		_slot_key_lbls[i].text = ks[i]
	_refresh_slot_tooltips()


func set_mobile_hud_mode(is_mob: bool, menu_open: bool = false, safe_insets: Dictionary = {}) -> void:
	## Mobile Mode (iPhone 8 667x375 & Notch-Safe Zero-Overlap Layout!):
	## - Hides Top-Left Status Strip & Buff Strip while Settings Drawer is open; restores both cleanly when Touch Mode toggles OFF!
	## - Compacts Boss HP Bar & 3x2 Weapon Picker Grid so ZERO panels overlap Joystick, RoV Arc, or Status Strip!
	_is_mobile_ui = is_mob
	_mob_menu_open = menu_open
	var safe_l: float = float(safe_insets.get("left", 0.0)) if is_mob else 0.0
	var safe_r: float = float(safe_insets.get("right", 0.0)) if is_mob else 0.0
	var safe_t: float = float(safe_insets.get("top", 0.0)) if is_mob else 0.0
	var safe_b: float = float(safe_insets.get("bottom", 0.0))
	if not is_mob and (OS.has_feature("ios") or OS.has_feature("android")) and safe_b <= 0.0:
		# iPad/iPhone user toggled to PC controls -> still keep bottom Hotbar clear of iOS Home Indicator!
		safe_b = 24.0 if OS.has_feature("ios") else 12.0
	_mob_safe_l = safe_l
	_mob_safe_r = safe_r
	_mob_safe_t = safe_t
	_mob_safe_b = safe_b
	if _hud_bar != null:
		_hud_bar.visible = not is_mob
		var pc_bot_pad: float = safe_b if (OS.has_feature("ios") or OS.has_feature("android")) else 0.0
		_hud_bar.offset_top = -132.0 - pc_bot_pad
		_hud_bar.offset_bottom = -8.0 - pc_bot_pad
	if _slots_panel != null:
		_slots_panel.visible = not is_mob
	if _mob_status_panel != null:
		_mob_status_panel.visible = is_mob and (not menu_open)
		if is_mob:
			_mob_status_panel.offset_left = 12.0 + safe_l; _mob_status_panel.offset_right = 198.0 + safe_l
			_mob_status_panel.offset_top = 56.0 + safe_t; _mob_status_panel.offset_bottom = 110.0 + safe_t
	if _quest_panel != null:
		_quest_panel.visible = (not is_mob) and (pvp_mode == 0)
	if _mob_quest_pill != null:
		if menu_open or not is_mob or pvp_mode != 0:
			_mob_quest_expanded = false
		var show_mq: bool = is_mob and (pvp_mode == 0) and (not menu_open)
		_mob_quest_pill.visible = show_mq
		if is_mob:
			var vp_q: Vector2 = _mob_quest_pill.get_viewport().get_visible_rect().size if _mob_quest_pill.get_viewport() != null else Vector2(1280.0, 720.0)
			var is_tab_q: bool = (vp_q.x / maxf(1.0, vp_q.y)) <= 1.55 or minf(vp_q.x, vp_q.y) >= 780.0
			var mm_px_q: float = 136.0 if is_tab_q else 104.0
			var mm_bot_q: float = (mm_px_q + 18.0) + safe_t
			_mob_mm_bottom_y = mm_bot_q
			_mob_quest_pill.offset_right = -12.0 - safe_r
			_mob_quest_pill.offset_left = -172.0 - safe_r
			_mob_quest_pill.offset_top = mm_bot_q + 6.0
			_mob_quest_pill.offset_bottom = mm_bot_q + 44.0
			_mob_quest_pill.reset_size()
			if _mob_quest_card != null:
				_mob_quest_card.visible = show_mq and _mob_quest_expanded
				if is_tab_q:
					# 4:3 iPad has 190px+ clear below the pill above Dash!
					_mob_quest_card.offset_right = -12.0 - safe_r
					_mob_quest_card.offset_left = -244.0 - safe_r
					_mob_quest_card.offset_top = mm_bot_q + 48.0
					_mob_quest_card.offset_bottom = mm_bot_q + 168.0
				else:
					# Phones (iPhone 8 / Notch / 1.22x Large Buttons): open cleanly LEFT of BOTH Minimap & Quest Pill (ZERO overlap even at +20% Large Font!)
					var pill_w_m: float = maxf(178.0, _mob_quest_pill.size.x)
					var card_r_x: float = -(pill_w_m + 20.0) - safe_r
					_mob_quest_card.offset_right = card_r_x
					_mob_quest_card.offset_left = card_r_x - 232.0
					_mob_quest_card.offset_top = 48.0 + safe_t
					_mob_quest_card.offset_bottom = 172.0 + safe_t
				_mob_quest_card.reset_size()
		elif _mob_quest_card != null:
			_mob_quest_expanded = false
			_mob_quest_card.visible = false
	# Field mobile weapon quick-swap permanently hidden (gear swapping is Camp Armory NPC only!)
	if _mob_weapon_btn != null:
		_mob_weapon_btn.visible = false
	if _mob_weapon_popup != null:
		_mob_weapon_open = false
		_mob_weapon_popup.visible = false
	if _boss_bar_panel != null:
		var b_in: Control = _boss_bar_panel.get_node_or_null("BossBarInner") as Control
		if is_mob:
			if b_in != null:
				b_in.custom_minimum_size = Vector2(344, 28)
			_boss_bar_panel.offset_left = -176; _boss_bar_panel.offset_right = 176
			_boss_bar_panel.offset_top = 50.0 + safe_t; _boss_bar_panel.offset_bottom = 82.0 + safe_t
			_boss_bar_panel.reset_size()
		else:
			if b_in != null:
				b_in.custom_minimum_size = Vector2(468, 30)
			_boss_bar_panel.offset_left = -236; _boss_bar_panel.offset_right = 236
			_boss_bar_panel.offset_top = 82; _boss_bar_panel.offset_bottom = 116
			_boss_bar_panel.reset_size()
	if _gauntlet_banner != null:
		if _lbl_gauntlet != null:
			_lbl_gauntlet.add_theme_font_size_override("font_size", 12 if is_mob else int(round(14.0 * _font_scale)))
		if _btn_gauntlet_exit != null:
			_btn_gauntlet_exit.custom_minimum_size = Vector2(68, 30) if is_mob else Vector2(72, 26)
			_btn_gauntlet_exit.add_theme_font_size_override("font_size", 12 if is_mob else int(round(12.0 * _font_scale)))
	if _buff_strip_box != null:
		_buff_strip_box.visible = (not is_mob) or (not menu_open)
		if is_mob:
			_buff_strip_box.anchor_left = 0.0; _buff_strip_box.anchor_right = 0.0
			_buff_strip_box.grow_horizontal = Control.GROW_DIRECTION_END
			_buff_strip_box.alignment = BoxContainer.ALIGNMENT_BEGIN
			var b_left_m: float = 12.0 + safe_l
			_buff_strip_box.offset_left = b_left_m; _buff_strip_box.offset_right = b_left_m + 260.0
			_buff_strip_box.offset_top = 114.0 + safe_t; _buff_strip_box.offset_bottom = 156.0 + safe_t
		else:
			_buff_strip_box.anchor_left = 1.0; _buff_strip_box.anchor_right = 1.0
			_buff_strip_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
			_buff_strip_box.alignment = BoxContainer.ALIGNMENT_END
			_buff_strip_box.offset_left = -354; _buff_strip_box.offset_right = -14
			_buff_strip_box.offset_top = 282; _buff_strip_box.offset_bottom = 326
	if _pvp_score_panel != null:
		if is_mob:
			_pvp_score_panel.offset_left = -150; _pvp_score_panel.offset_right = 150
			_pvp_score_panel.offset_top = 8.0 + safe_t; _pvp_score_panel.offset_bottom = 38.0 + safe_t
			if _pvp_score_lbl != null:
				_pvp_score_lbl.add_theme_font_size_override("font_size", 12)
		else:
			_pvp_score_panel.offset_left = -210; _pvp_score_panel.offset_right = 210
			_pvp_score_panel.offset_top = 80.0; _pvp_score_panel.offset_bottom = 114.0
			if _pvp_score_lbl != null:
				_pvp_score_lbl.add_theme_font_size_override("font_size", int(round(15.0 * _font_scale)))
		_pvp_score_panel.reset_size()
	if not _kill_banner_refs.is_empty() and _kill_banner_refs.has("root"):
		var kb_r: Control = _kill_banner_refs["root"] as Control
		if kb_r != null:
			kb_r.offset_top = (92.0 + safe_t) if is_mob else 118.0
			kb_r.offset_bottom = (136.0 + safe_t) if is_mob else 164.0
	_refresh_toast_anchor()


func apply_font_scale(mult: float) -> void:
	## Accessibility Font Scale (+20% Large Text Mode for seniors 52-65+ & 4.7" iPhone 8 screens!)
	_font_scale = clampf(mult, 1.0, 1.35)
	_str_w_cache.clear()
	var s_ui: float = _font_scale
	var s_bar: float = lerpf(1.0, _font_scale, 0.65) # Tight action-bar pills scale gracefully without overflowing 72px slots!
	for cb in _class_btns:
		if cb != null:
			cb.add_theme_font_size_override("font_size", int(round(13.0 * s_bar)))
	if _hp_lbl != null:
		_hp_lbl.add_theme_font_size_override("font_size", int(round(13.0 * s_bar)))
	if _mech_lbl != null:
		_mech_lbl.add_theme_font_size_override("font_size", int(round(12.0 * s_bar)))
	if _kill_lbl != null:
		_kill_lbl.add_theme_font_size_override("font_size", int(round(13.0 * s_bar)))
	for kl in _slot_key_lbls:
		if kl != null:
			kl.add_theme_font_size_override("font_size", int(round(12.0 * s_bar)))
	for nl in _slot_names:
		if nl != null:
			nl.add_theme_font_size_override("font_size", int(round(12.0 * s_bar)))
	if _mech_key_lbl != null:
		_mech_key_lbl.add_theme_font_size_override("font_size", int(round(12.0 * s_bar)))
	if _mech_cd_lbl != null:
		_mech_cd_lbl.add_theme_font_size_override("font_size", int(round(12.0 * s_bar)))
	if _pvp_score_lbl != null:
		var pvp_fs: int = int(round(12.0 * lerpf(1.0, s_ui, 0.45))) if _is_mobile_ui else int(round(15.0 * s_ui))
		_pvp_score_lbl.add_theme_font_size_override("font_size", pvp_fs)
	if _boss_bar_lbl != null:
		_boss_bar_lbl.add_theme_font_size_override("font_size", int(round(14.0 * s_ui)))
	if _quest_title_lbl != null:
		_quest_title_lbl.add_theme_font_size_override("font_size", int(round(14.0 * s_ui)))
	if _quest_desc_lbl != null:
		_quest_desc_lbl.add_theme_font_size_override("font_size", int(round(13.0 * s_ui)))
	if _quest_nav_btn != null:
		_quest_nav_btn.add_theme_font_size_override("font_size", int(round(12.0 * s_ui)))
	if _quest_panel != null:
		var qw: float = 286.0 if _font_scale > 1.08 else 244.0
		_quest_panel.offset_left = -14.0 - qw
		_quest_panel.offset_right = -14.0
		_quest_panel.reset_size()
	if _mob_quest_pill != null:
		_mob_quest_pill.add_theme_font_size_override("font_size", int(round(13.0 * s_bar)))
	if _mob_quest_title_lbl != null:
		_mob_quest_title_lbl.add_theme_font_size_override("font_size", int(round(13.0 * s_bar)))
	if _mob_quest_desc_lbl != null:
		_mob_quest_desc_lbl.add_theme_font_size_override("font_size", int(round(12.0 * s_bar)))
	if _mob_quest_nav_btn != null:
		_mob_quest_nav_btn.add_theme_font_size_override("font_size", int(round(13.0 * s_bar)))
	if _mob_lv_lbl != null:
		_mob_lv_lbl.add_theme_font_size_override("font_size", int(round(15.0 * s_ui)))
	if _mob_hp_lbl != null:
		_mob_hp_lbl.add_theme_font_size_override("font_size", int(round(14.0 * s_ui)))
	if _mob_weapon_btn != null:
		_mob_weapon_btn.add_theme_font_size_override("font_size", int(round(15.0 * s_ui)))
	for mb_w in _mob_weapon_opts:
		if mb_w != null:
			mb_w.add_theme_font_size_override("font_size", int(round(14.0 * s_ui)))
	if _toast_lbl != null:
		_toast_lbl.add_theme_font_size_override("font_size", int(round(16.0 * s_ui)))
	for cdl in _slot_cd_lbls:
		if cdl != null:
			cdl.add_theme_font_size_override("font_size", int(round(22.0 * s_bar)))
	for bsl in _buff_slots:
		var blv_f: Label = bsl.get("lv") as Label
		var bsc_f: Label = bsl.get("sec") as Label
		if blv_f != null: blv_f.add_theme_font_size_override("font_size", int(round(12.0 * s_bar)))
		if bsc_f != null: bsc_f.add_theme_font_size_override("font_size", int(round(12.0 * s_bar)))
	if not _kill_banner_refs.is_empty():
		var kb_top: Label = _kill_banner_refs.get("top") as Label
		var kb_sub: Label = _kill_banner_refs.get("sub") as Label
		if kb_top != null: kb_top.add_theme_font_size_override("font_size", int(round(15.0 * s_bar)))
		if kb_sub != null: kb_sub.add_theme_font_size_override("font_size", int(round(13.0 * s_bar)))
	if _overlay_ctrl != null:
		_overlay_ctrl.queue_redraw()


func _sync_combat_hud(dt: float = 0.016) -> void:
	if sim == null or _slot_cd_rects.size() < 6:
		return
	var h: Dictionary = sim.hero
	var hp_c: float = float(h.get("hp", 100))
	var hp_m: float = maxf(1.0, float(h.get("max_hp", 100)))
	var msh_c: float = maxf(0.0, float(h.get("mech_shield", 0.0)))
	var sh_c: float = maxf(0.0, float(h.get("shield", 0.0))) + msh_c
	var hp_denom: float = maxf(hp_m, hp_c + sh_c)
	if _hp_fill != null:
		_hp_fill.size.x = 196.0 * clampf(hp_c / hp_denom, 0.0, 1.0)
	if _hp_sh_fill != null:
		_hp_sh_fill.position.x = 2.0 + _hp_fill.size.x
		_hp_sh_fill.size.x = 196.0 * clampf(sh_c / hp_denom, 0.0, 1.0)
		_hp_sh_fill.color = Color(0.42, 0.96, 1.0, 0.94) if msh_c > 0.5 else Color(0.92, 0.96, 1.0, 0.88)
	if _hp_lbl != null:
		var hp_txt_n: String = ("HP %d+%d" % [int(hp_c), int(sh_c)]) if sh_c >= 4.0 else ("HP %d/%d" % [int(hp_c), int(hp_m)])
		if _hp_lbl.text != hp_txt_n:
			_hp_lbl.text = hp_txt_n
	if _mob_sh_fill != null:
		_mob_sh_fill.color = Color(0.42, 0.96, 1.0, 0.94) if msh_c > 0.5 else Color(0.92, 0.96, 1.0, 0.88)
	if _mob_weapon_btn != null and _mob_weapon_btn.visible:
		_mob_weapon_btn.visible = false
	if _mob_weapon_popup != null and _mob_weapon_popup.visible:
		_mob_weapon_open = false
		_mob_weapon_popup.visible = false

	var mg: float = float(h.get("mech_gauge", 0.0))
	var ma: float = float(h.get("mech_active_t", 0.0))
	var oh_t: float = float(h.get("mech_overheat_t", 0.0))
	var m_max: float = maxf(1.0, float(h.get("mech_max_t", MechReg.MECH_PVP_DURATION_SEC if pvp_mode > 0 else MechReg.MECH_DURATION_SEC)))
	if _mech_fill != null:
		if ma > 0.0:
			_mech_fill.size.x = 152.0 * clampf(ma / m_max, 0.0, 1.0)
			_mech_fill.color = Color(0.28, 0.92, 1.0, 0.94)
		elif oh_t > 0.05:
			_mech_fill.size.x = 152.0 * clampf(oh_t / MechReg.MECH_OVERHEAT_COOLDOWN_SEC, 0.0, 1.0)
			_mech_fill.color = Color(0.86, 0.34, 0.24, 0.88)
		else:
			_mech_fill.size.x = 152.0 * clampf(mg / 100.0, 0.0, 1.0)
			_mech_fill.color = Color(1.0, 0.80, 0.20, 0.96) if mg >= 100.0 else Color(0.75, 0.54, 0.20, 0.88)
	if _mech_lbl != null:
		var m_txt_n: String = ("หุ่น %.1fs" % ma) if ma > 0.0 else (("พัก %ds" % int(ceil(oh_t))) if oh_t > 0.05 else ("หุ่น %d%%" % int(mg)))
		if _mech_lbl.text != m_txt_n:
			_mech_lbl.text = m_txt_n
	var lv_txt: String = ("Lv.%d +%d · %d G" % [hero_lv, weapon_plus, hero_gold]) if weapon_plus > 0 else ("Lv.%d · %d G" % [hero_lv, hero_gold])
	if _kill_lbl != null and _kill_lbl.text != lv_txt:
		_kill_lbl.text = lv_txt
	var need_xp: float = maxf(1.0, float(exp_for_next_lv(hero_lv)))
	var xp_frac: float = clampf(float(hero_exp) / need_xp, 0.0, 1.0)
	if _exp_fill != null:
		_exp_fill.size.x = 200.0 * xp_frac
	if _mob_status_panel != null and _mob_status_panel.visible:
		if _mob_lv_lbl != null and _mob_lv_lbl.text != lv_txt:
			_mob_lv_lbl.text = lv_txt
		if _mob_hp_fill != null:
			_mob_hp_fill.size.x = 154.0 * clampf(hp_c / hp_denom, 0.0, 1.0)
		if _mob_sh_fill != null:
			_mob_sh_fill.position.x = 2.0 + (_mob_hp_fill.size.x if _mob_hp_fill != null else 0.0)
			_mob_sh_fill.size.x = 154.0 * clampf(sh_c / hp_denom, 0.0, 1.0)
		if _mob_hp_lbl != null:
			var mhp_txt_n: String = ("HP %d+%d" % [int(hp_c), int(sh_c)]) if sh_c >= 10.0 else ("HP %d/%d" % [int(hp_c), int(hp_m)])
			if _mob_hp_lbl.text != mhp_txt_n:
				_mob_hp_lbl.text = mhp_txt_n
		if _mob_exp_fill != null:
			var exp_par: Control = _mob_exp_fill.get_parent() as Control
			var exp_w: float = maxf(200.0, exp_par.size.x) if exp_par != null else 256.0
			_mob_exp_fill.size.x = exp_w * xp_frac
	_quest_sync_t += dt
	if _quest_sync_t >= 0.25:
		_quest_sync_t = 0.0
		sync_quest_conditions()
	var qo: Dictionary = get_quest_objective()
	var q_ratio: float = clampf(float(qo.get("progress_ratio", 0.0)), 0.0, 1.0)
	var q_stat: String = str(qo.get("status", "active"))
	var is_turnin_q: bool = q_stat in ["turnin", "bounty_turnin"]
	var is_avail_q: bool = q_stat in ["available", "bounty_avail"]
	var q_accent: Color = Color(0.36, 0.98, 0.64) if is_turnin_q else (Color(1.00, 0.88, 0.34) if is_avail_q else Color(0.42, 0.92, 1.00))
	var q_sig: String = "%s|%s|%s" % [str(qo["title"]), str(qo["desc"]), q_stat]
	if _quest_title_lbl != null and _quest_desc_lbl != null:
		if q_sig != _last_quest_hud_sig:
			_last_quest_hud_sig = q_sig
			_quest_title_lbl.text = str(qo["title"])
			_quest_title_lbl.add_theme_color_override("font_color", q_accent)
			_quest_desc_lbl.text = str(qo["desc"])
			if _quest_nav_btn != null:
				_quest_nav_btn.text = "» เปิดหน้าต่าง ◆ ตัวละคร" if q_stat == "active_stat" else "» นำทางไปยังเป้าหมาย"
			if _quest_panel != null:
				_quest_panel.offset_bottom = _quest_panel.offset_top
				_quest_panel.size.y = 0.0
				_quest_panel.reset_size()
	if _quest_prog_fill != null and _quest_prog_bg != null:
		var pw_q: float = maxf(180.0, _quest_prog_bg.size.x)
		_quest_prog_fill.size.x = pw_q * q_ratio
		_quest_prog_fill.color = q_accent
	if _quest_nav_btn != null:
		_quest_nav_btn.visible = bool(qo.get("active", false))
	if _mob_quest_pill != null:
		_mob_quest_pill.visible = _is_mobile_ui and (pvp_mode == 0) and (not _mob_menu_open)
		var arr_q: String = " ▲" if _mob_quest_expanded else " ▼"
		var pill_txt: String = str(qo.get("short_title", "★ ภารกิจ")) + arr_q
		if pill_txt != _last_mob_pill_sig:
			_last_mob_pill_sig = pill_txt
			_mob_quest_pill.text = pill_txt
			_mob_quest_pill.add_theme_color_override("font_color", q_accent)
			_mob_quest_pill.reset_size()
	if _mob_quest_card != null:
		_mob_quest_card.visible = _is_mobile_ui and _mob_quest_expanded and (pvp_mode == 0) and (not _mob_menu_open)
		if _mob_quest_title_lbl != null and _mob_quest_title_lbl.text != str(qo["title"]):
			_mob_quest_title_lbl.text = str(qo["title"])
			_mob_quest_title_lbl.add_theme_color_override("font_color", q_accent)
		if _mob_quest_desc_lbl != null and _mob_quest_desc_lbl.text != str(qo["desc"]):
			_mob_quest_desc_lbl.text = str(qo["desc"])
			_mob_quest_card.reset_size()
		if _mob_quest_nav_btn != null:
			var mq_nt: String = "» เปิด ◆ ตัวละคร" if q_stat == "active_stat" else "» นำทางไปเป้าหมาย"
			if mq_nt != _last_mob_q_nav_txt:
				_last_mob_q_nav_txt = mq_nt
				_mob_quest_nav_btn.text = mq_nt
		if _mob_quest_prog_fill != null:
			var mp_par: Control = _mob_quest_prog_fill.get_parent() as Control
			var mp_w: float = maxf(180.0, mp_par.size.x) if mp_par != null else 210.0
			_mob_quest_prog_fill.size.x = mp_w * q_ratio
			_mob_quest_prog_fill.color = q_accent
	if _pvp_score_panel != null and _pvp_score_panel.visible and _pvp_score_lbl != null:
		var ps_txt: String = "◆ PvP %s (เป้า %d)  |  [น้ำเงิน] %d  —  %d [แดง]" % [PVP_MODE_NAMES[pvp_mode], get_pvp_win_score(), pvp_blue_score, pvp_red_score]
		if ps_txt != _last_pvp_score_sig:
			_last_pvp_score_sig = ps_txt
			_pvp_score_lbl.text = ps_txt
	if _quest_panel != null:
		_quest_panel.visible = (not _is_mobile_ui) and (pvp_mode == 0)
	var in_mech_now: bool = (ma > 0.0)
	if in_mech_now != _prev_hero_in_mech:
		_prev_hero_in_mech = in_mech_now
		refresh_hotbar_icons()
		_refresh_slot_tooltips()
	if _boss_bar_panel != null:
		var boss_ref: Dictionary = {}
		if _active_boss_uid >= 0:
			for mb in sim.monsters:
				if int(mb["uid"]) == _active_boss_uid and bool(mb.get("alive", false)):
					boss_ref = mb; break
		if boss_ref.is_empty() and gauntlet_active:
			for mb2 in sim.monsters:
				if int(mb2["uid"]) in gauntlet_uids and bool(mb2.get("alive", false)) and str(mb2.get("category", "")) == "boss":
					boss_ref = mb2; break
		_boss_bar_panel.visible = not boss_ref.is_empty()
		if not boss_ref.is_empty():
			var bhp: float = float(boss_ref["hp"])
			var bmax: float = maxf(1.0, float(boss_ref["max_hp"]))
			var bsh: float = float(boss_ref.get("shield", 0.0))
			var b_par: Control = _boss_bar_fill.get_parent() as Control
			var b_full_w: float = maxf(120.0, b_par.size.x - 4.0) if (b_par != null and b_par.size.x > 60.0) else (236.0 if _is_mobile_ui else 396.0)
			_boss_bar_fill.size.x = b_full_w * clampf(bhp / bmax, 0.0, 1.0)
			_boss_bar_fill.color = Color(0.96, 0.68, 0.16, 0.96) if bsh > 1.0 else Color(0.88, 0.16, 0.26, 0.92)
			var sh_tag: String = (" · โล่รูน %d!" % int(round(bsh))) if bsh > 1.0 else (" · เฟส 2!" if bool(boss_ref.get("enraged", false)) else "")
			var bb_txt: String = "▲ Lv.%d %s (%d/%d)%s" % [int(boss_ref.get("lv", 22)), str(boss_ref["name_th"]), int(bhp), int(bmax), sh_tag]
			if bb_txt != _last_boss_bar_sig:
				_last_boss_bar_sig = bb_txt
				_boss_bar_lbl.text = bb_txt
	var can_overload_now: bool = sim.can_trigger_mech_overload(h)
	if _mech_cd_lbl != null:
		var mc_txt: String = ("ระเบิด!" if can_overload_now else ("%.1fs" % ma)) if ma > 0.0 else (("พัก %ds" % int(ceil(oh_t))) if oh_t > 0.05 else ("พร้อม!" if mg >= 100.0 else "%d%%" % int(mg)))
		if mc_txt != _last_mech_cd_txt:
			_last_mech_cd_txt = mc_txt
			_mech_cd_lbl.text = mc_txt
	var mech_ready_now: bool = (ma <= 0.0 and oh_t <= 0.05 and mg >= 100.0)
	if mech_ready_now and not _mech_was_ready:
		_mech_ready_flash = 0.55
	_mech_was_ready = mech_ready_now
	if _mech_ready_flash > 0.0:
		_mech_ready_flash = maxf(0.0, _mech_ready_flash - dt)
	if _mech_cd_rect != null:
		if ma <= 0.0 and oh_t > 0.05:
			_mech_cd_rect.visible = true
			_mech_cd_rect.size.y = 70.0 * clampf(oh_t / MechReg.MECH_OVERHEAT_COOLDOWN_SEC, 0.0, 1.0)
		elif ma <= 0.0 and mg < 100.0:
			_mech_cd_rect.visible = true
			_mech_cd_rect.size.y = 70.0 * clampf(1.0 - (mg / 100.0), 0.0, 1.0)
		else:
			_mech_cd_rect.visible = false
	if _mech_flash_rect != null:
		if _mech_ready_flash > 0.01:
			_mech_flash_rect.visible = true
			_mech_flash_rect.color = Color(1.0, 0.92, 0.42, clampf(_mech_ready_flash / 0.55, 0.0, 1.0) * 0.55)
		else:
			_mech_flash_rect.visible = false
	if _mech_btn != null:
		if can_overload_now:
			var opulse: float = 0.78 + 0.22 * sin(_time_acc * 12.0)
			_mech_btn.modulate = Color(1.0, 0.62 + 0.30 * opulse, 0.30 + 0.22 * opulse, 1.0)
		elif ma > 0.0:
			_mech_btn.modulate = Color(0.84, 0.98, 1.0, 1.0)
		elif mg >= 100.0:
			var mpulse: float = 0.88 + 0.12 * sin(_time_acc * 10.0)
			_mech_btn.modulate = Color(1.0, 0.95 * mpulse + 0.05, 0.65 + 0.35 * mpulse, 1.0)
		else:
			_mech_btn.modulate = Color(0.78, 0.78, 0.82, 0.94)

	var cds: Array = h.get("skill_cds", [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]) as Array
	var mcds: Array = h.get("skill_max_cds", [4.4, 10.4, 1.0, 1.0, 18.5, 6.5, 20.0]) as Array
	var holds: Array = h.get("skill_cd_hold", [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]) as Array
	var map_idx: Array[int] = [-1, 0, 1, 4, 5, 6]
	for i in range(6):
		var si: int = map_idx[i]
		var cd_v: float = float(h.get("atk_cd", 0.0)) if si < 0 else (float(cds[si]) if si < cds.size() else 0.0)
		var cd_m: float = maxf(0.1, float(h.get("atk_cd_last", 0.5)) if si < 0 else (float(mcds[si]) if si < mcds.size() else 5.0))
		var hold_v: float = float(holds[si]) if (si >= 0 and si < holds.size()) else 0.0
		if _slot_prev_cd[i] > 0.12 and cd_v <= 0.04 and si >= 0:
			_slot_ready_flash[i] = 0.45
		_slot_prev_cd[i] = cd_v
		if _slot_ready_flash[i] > 0.0:
			_slot_ready_flash[i] = maxf(0.0, _slot_ready_flash[i] - dt)
		# Check active buff hold BEFORE cooldown curtain so active chest/boot buffs glow bright cyan-gold instead of dimming!
		if hold_v > 0.02:
			_slot_cd_rects[i].visible = false
			_slot_cd_lbls[i].visible = false
			var hpulse: float = 0.86 + 0.14 * sin(_time_acc * 9.0)
			_slot_icons[i].modulate = Color(0.72 * hpulse + 0.28, 1.00, 1.00, 1.0)
		elif cd_v > 0.04:
			_slot_cd_rects[i].visible = (si >= 0) or (cd_v > 0.12)
			_slot_cd_rects[i].size.y = 70.0 * clampf(cd_v / cd_m, 0.0, 1.0)
			# Hide flashing "0.4" countdown text on Normal Attack slot 0 (1:1 PvP clean LMB slot!)
			if si < 0:
				_slot_cd_lbls[i].visible = false
				_slot_icons[i].modulate = Color(0.86, 0.90, 0.94, 0.96)
			else:
				_slot_cd_lbls[i].visible = true
				var sc_txt: String = ("%.1f" % cd_v) if cd_v < 2.0 else ("%d" % int(ceil(cd_v)))
				if _slot_cd_lbls[i].text != sc_txt:
					_slot_cd_lbls[i].text = sc_txt
				_slot_icons[i].modulate = Color(0.50, 0.54, 0.60, 0.85)
		else:
			_slot_cd_rects[i].visible = false
			_slot_cd_lbls[i].visible = false
			if _slot_ready_flash[i] > 0.01:
				var rf: float = _slot_ready_flash[i] / 0.45
				_slot_icons[i].modulate = Color(1.0 + rf * 0.42, 1.0 + rf * 0.34, 0.72 + rf * 0.28, 1.0)
			else:
				_slot_icons[i].modulate = Color.WHITE
		if i < _slot_flash_rects.size():
			if _slot_ready_flash[i] > 0.01:
				_slot_flash_rects[i].visible = true
				_slot_flash_rects[i].color = Color(1.0, 0.94, 0.52, clampf(_slot_ready_flash[i] / 0.45, 0.0, 1.0) * 0.50)
			else:
				_slot_flash_rects[i].visible = false

	if _toast_panel != null and _toast_panel.visible:
		_toast_t -= dt
		if _toast_t <= 0.0:
			_toast_panel.visible = false
		elif _toast_t < 0.45:
			_toast_panel.modulate.a = clampf(_toast_t / 0.45, 0.0, 1.0)
		else:
			_toast_panel.modulate.a = 1.0

	# Sync Active Buff & Debuff Icon Strip (right edge below Quest Card in PvE, or cleanly below Minimap in PvP!)
	if _buff_strip_box != null and _buff_slots.size() > 0:
		if not _is_mobile_ui and _quest_panel != null:
			var q_bot: float = (_quest_panel.offset_top + maxf(76.0, _quest_panel.size.y)) if _quest_panel.visible else 184.0
			_buff_strip_box.offset_top = q_bot + 8.0
			_buff_strip_box.offset_bottom = q_bot + 52.0
		elif _is_mobile_ui and _mob_status_panel != null:
			_buff_strip_box.visible = _mob_status_panel.visible and (not _mob_menu_open)
			var m_bot: float = _mob_status_panel.position.y + maxf(50.0, _mob_status_panel.size.y)
			var b_left_sync: float = 12.0 + _mob_safe_l
			_buff_strip_box.offset_left = b_left_sync
			_buff_strip_box.offset_right = b_left_sync + 260.0
			_buff_strip_box.offset_top = m_bot + 4.0
			_buff_strip_box.offset_bottom = m_bot + 46.0
		var effs: Array[Dictionary] = sim.get_all_hero_right_strip_effects()
		for bi in range(_buff_slots.size()):
			var sl: Dictionary = _buff_slots[bi]
			var bp: Panel = sl["panel"] as Panel
			if bi >= effs.size():
				bp.visible = false
				continue
			var ef: Dictionary = effs[bi]
			var is_deb: bool = bool(ef.get("debuff", false))
			var col_e: Color = Color(1.0, 0.28, 0.24) if is_deb else (ef.get("col", Color(0.96, 0.82, 0.34)) as Color)
			var lv_i: int = int(ef.get("lv", 0))
			var bdg: String = str(ef.get("badge_txt", ""))
			var sec_f: float = float(ef.get("sec", 0.0))
			var sec_i: int = int(ceil(sec_f))
			var ic_key: String = str(ef.get("icon", "buff_overdrive"))
			var lv_s: String = ("Lv%d" % lv_i) if lv_i > 0 else bdg
			var sec_s: String = ("%d:%02d" % [sec_i / 60, sec_i % 60]) if sec_i >= 60 else (("%ds" % sec_i) if sec_f > 0.05 else "")
			var b_sig: String = "%s|%s|%s|%s|%d" % [str(ef.get("id", "")), ic_key, lv_s, sec_s, 1 if is_deb else 0]
			while _last_buff_sigs.size() <= bi:
				_last_buff_sigs.append("")
			if _last_buff_sigs[bi] != b_sig or not bp.visible:
				_last_buff_sigs[bi] = b_sig
				var bsb_i: StyleBoxFlat = sl["sb"] as StyleBoxFlat
				bsb_i.border_color = col_e
				bsb_i.bg_color = Color(0.18, 0.04, 0.05, 0.92) if is_deb else Color(0.05, 0.08, 0.12, 0.90)
				(sl["icon"] as TextureRect).texture = SkillIcons.get_skill_icon(ic_key)
				(sl["lv"] as Label).text = lv_s
				(sl["sec"] as Label).text = sec_s
				bp.tooltip_text = "%s\n%s" % [str(ef.get("title_th", "บัพ")), str(ef.get("effect_th", ""))]
				bp.visible = true

	# Sync PvE Combo & Style Rank HUD + Multi-Kill Banner (zero overlap on PC & Mobile!)
	if _combo_panel != null:
		var show_combo: bool = (pvp_mode == 0) and (not _mob_menu_open) and (sim.combo_hits >= 2) and (sim.combo_timer > 0.0)
		_combo_panel.visible = show_combo
		if show_combo:
			var sr: Dictionary = sim.get_style_rank_info()
			var r_txt: String = str(sr.get("rank", ""))
			var r_col: Color = sr.get("col", Color(0.84, 0.92, 1.00)) as Color
			var r_crit: int = int(round(float(sr.get("crit_add", 0.0)) * 100.0))
			var c_sig: String = "%s|%d|%d" % [r_txt, sim.combo_hits, r_crit]
			if c_sig != _last_combo_sig:
				_last_combo_sig = c_sig
				if _combo_rank_lbl != null:
					_combo_rank_lbl.visible = not r_txt.is_empty()
					_combo_rank_lbl.text = r_txt
					_combo_rank_lbl.add_theme_color_override("font_color", r_col)
				if _combo_hits_lbl != null:
					_combo_hits_lbl.text = "%d HIT" % sim.combo_hits
				if _combo_title_lbl != null:
					_combo_title_lbl.visible = not r_txt.is_empty()
					_combo_title_lbl.text = "%s · +%d%% คริ" % [str(sr.get("title_th", "")), r_crit]
					_combo_title_lbl.add_theme_color_override("font_color", (sr.get("acc", Color.WHITE) as Color))
				var csb_l: StyleBoxFlat = _combo_panel.get_theme_stylebox("panel") as StyleBoxFlat
				if csb_l != null:
					csb_l.border_color = r_col
			if _combo_bar_fill != null:
				var cb_par: Control = _combo_bar_fill.get_parent() as Control
				var cb_w: float = maxf(110.0, cb_par.size.x) if cb_par != null else 142.0
				_combo_bar_fill.size.x = cb_w * clampf(sim.combo_timer / 4.6, 0.0, 1.0)
				_combo_bar_fill.color = r_col
			if _is_mobile_ui:
				var has_vis_buff: bool = false
				for sl_chk in _buff_slots:
					var bp_chk: Panel = sl_chk["panel"] as Panel
					if bp_chk != null and bp_chk.visible:
						has_vis_buff = true
						break
				var m_top_cb: float = (160.0 if has_vis_buff else 116.0) + _mob_safe_t
				_combo_panel.anchor_left = 0.0; _combo_panel.anchor_right = 0.0
				_combo_panel.grow_horizontal = Control.GROW_DIRECTION_END
				_combo_panel.offset_left = 12.0 + _mob_safe_l; _combo_panel.offset_right = 180.0 + _mob_safe_l
				_combo_panel.offset_top = m_top_cb; _combo_panel.offset_bottom = m_top_cb + 62.0
			else:
				var c_top_y: float = (_buff_strip_box.offset_bottom + 8.0) if (_buff_strip_box != null and _buff_strip_box.visible) else 340.0
				_combo_panel.anchor_left = 1.0; _combo_panel.anchor_right = 1.0
				_combo_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
				_combo_panel.offset_left = -204.0; _combo_panel.offset_right = -14.0
				_combo_panel.offset_top = c_top_y; _combo_panel.offset_bottom = c_top_y + 66.0


func _cached_str_width(font: Font, txt: String, fs: int) -> float:
	var ck: String = "%d|%d|%s" % [font.get_instance_id(), fs, txt]
	if _str_w_cache.has(ck):
		return float(_str_w_cache[ck])
	if _str_w_cache.size() >= 256:
		_str_w_cache.clear()
	var w: float = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	_str_w_cache[ck] = w
	return w


func _w3(p2: Vector2, y_off: float = 0.0) -> Vector3:
	return Vector3(p2.x, ChunkData._fast_walk_y(p2.x, p2.y) + y_off, p2.y)


func _proj_world_ring(cam: Camera3D, cen: Vector2, radius: float, segs: int = 28, y_off: float = 0.09) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(segs + 1):
		var a: float = (float(i) / float(segs)) * TAU
		var wp: Vector3 = _w3(cen + Vector2(cos(a) * radius, sin(a) * radius), y_off)
		if not cam.is_position_behind(wp):
			pts.append(cam.unproject_position(wp))
	return pts


func _track_hp_fx(key: String, u: Dictionary, dt: float, healer_sources: Array[Vector2] = []) -> Dictionary:
	var cur_hp: float = float(u.get("hp", 1.0))
	var max_hp: float = maxf(1.0, float(u.get("max_hp", 1.0)))
	if not _unit_hp_fx.has(key):
		_unit_hp_fx[key] = {"prev_hp": cur_hp, "heal_flash_t": 0.0, "heal_from_hp": cur_hp, "pillar_t": 0.0, "heal_cd_t": 0.0}
	var st: Dictionary = _unit_hp_fx[key] as Dictionary
	var prev_hp: float = float(st["prev_hp"])
	var gain: float = cur_hp - prev_hp
	st["heal_cd_t"] = maxf(0.0, float(st.get("heal_cd_t", 0.0)) - dt)
	if bool(u.get("alive", true)) and gain >= maxf(32.0, max_hp * 0.04) and gain < max_hp * 0.90:
		st["heal_from_hp"] = prev_hp
		st["heal_flash_t"] = 0.42
		if float(st["heal_cd_t"]) <= 0.01:
			st["pillar_t"] = 0.72
			st["heal_cd_t"] = 0.85 # 0.85s 1:1 PvP cooldown prevents HoT ticks from spamming heal pillars!
			if not healer_sources.is_empty() and u.has("pos") and _world_heal_arcs.size() < 12:
				var up2: Vector2 = u["pos"] as Vector2
				var best_src := Vector2.ZERO
				var best_d: float = 9.5
				for hs_p in healer_sources:
					var hd: float = hs_p.distance_to(up2)
					if hd > 0.75 and hd < best_d:
						best_d = hd; best_src = hs_p
				if best_d < 9.5:
					_world_heal_arcs.append({"from": best_src, "to": up2, "t": 0.44, "dur": 0.44})
	st["prev_hp"] = cur_hp
	st["heal_flash_t"] = maxf(0.0, float(st["heal_flash_t"]) - dt)
	st["pillar_t"] = maxf(0.0, float(st["pillar_t"]) - dt)
	return st


func _draw_world_heal_arcs(ci: CanvasItem, cam: Camera3D, dt: float) -> void:
	## 1:1 PvP Golden-Emerald Healer-to-Ally Light Arc + Travelling Healing Orb!
	if _world_heal_arcs.is_empty():
		return
	var keep: Array[Dictionary] = []
	for arc in _world_heal_arcs:
		var rem: float = float(arc["t"]) - dt
		if rem <= 0.0:
			continue
		arc["t"] = rem
		keep.append(arc)
		var dur: float = maxf(0.1, float(arc["dur"]))
		var prog: float = clampf(1.0 - rem / dur, 0.0, 1.0)
		var al: float = sin(prog * PI)
		if al <= 0.03:
			continue
		var p0: Vector3 = _w3(arc["from"] as Vector2, 0.95)
		var p2: Vector3 = _w3(arc["to"] as Vector2, 0.95)
		var p1: Vector3 = (p0 + p2) * 0.5 + Vector3(0.0, 1.45, 0.0)
		if cam.is_position_behind(p0) and cam.is_position_behind(p2):
			continue
		var pts := PackedVector2Array()
		for si in range(11):
			var u_t: float = float(si) / 10.0
			var omt: float = 1.0 - u_t
			var wp: Vector3 = p0 * (omt * omt) + p1 * (2.0 * omt * u_t) + p2 * (u_t * u_t)
			if not cam.is_position_behind(wp):
				pts.append(cam.unproject_position(wp))
		if pts.size() >= 2:
			ci.draw_polyline(pts, Color(0.24, 0.96, 0.62, al * 0.34), 6.0, true)
			ci.draw_polyline(pts, Color(0.98, 0.94, 0.62, al * 0.88), 2.0, true)
			var orb_u: float = clampf(prog * 1.18, 0.0, 1.0)
			var omt_o: float = 1.0 - orb_u
			var orb_w: Vector3 = p0 * (omt_o * omt_o) + p1 * (2.0 * omt_o * orb_u) + p2 * (orb_u * orb_u)
			if not cam.is_position_behind(orb_w):
				var osp: Vector2 = cam.unproject_position(orb_w)
				ci.draw_circle(osp, 6.2, Color(0.28, 0.98, 0.64, al * 0.45))
				ci.draw_circle(osp, 3.0, Color(1.00, 0.99, 0.88, al * 0.98))
	_world_heal_arcs = keep


func _draw_world_heal_surge(ci: CanvasItem, cam: Camera3D, u: Dictionary, pillar_t: float) -> void:
	if pillar_t <= 0.01 or not u.has("pos"):
		return
	var u2: Vector2 = u["pos"] as Vector2
	var bp3: Vector3 = _w3(u2, 0.08)
	var tp3: Vector3 = _w3(u2, 2.05)
	if cam.is_position_behind(bp3) or cam.is_position_behind(tp3):
		return
	var bsp: Vector2 = cam.unproject_position(bp3)
	var tsp: Vector2 = cam.unproject_position(tp3)
	var u_p: float = clampf(1.0 - (pillar_t / 0.72), 0.0, 1.0)
	var al: float = sin(u_p * PI) * 0.78
	var col := Color(0.26, 0.98, 0.62, al)
	var shaft_top: Vector2 = bsp.lerp(tsp, clampf(0.35 + u_p * 0.85, 0.0, 1.0))
	ci.draw_line(bsp, shaft_top, Color(col.r, col.g, col.b, al * 0.28), 30.0 * (1.0 - u_p * 0.30), true)
	ci.draw_line(bsp, shaft_top, Color(0.92, 1.0, 0.76, al * 0.56), 11.0 * (1.0 - u_p * 0.25), true)
	ci.draw_line(bsp, shaft_top, Color(1.0, 1.0, 0.95, al * 0.72), 3.6 * (1.0 - u_p * 0.20), true)
	for mi in range(5):
		var mp_u: float = fmod(u_p * 1.4 + float(mi) * 0.21, 1.0)
		var mx: float = sin(_time_acc * 5.0 + float(mi) * 1.8) * 16.0
		var mp2 := bsp.lerp(tsp, mp_u) + Vector2(mx, 0.0)
		var ma: float = sin(mp_u * PI) * al
		if mi % 2 == 0:
			var mc := Color(0.86, 1.00, 0.90, ma * 0.95)
			ci.draw_line(mp2 + Vector2(-4.4, 0.0), mp2 + Vector2(4.4, 0.0), mc, 1.9, true)
			ci.draw_line(mp2 + Vector2(0.0, -4.4), mp2 + Vector2(0.0, 4.4), mc, 1.9, true)
		else:
			AnimeVfx.draw_anime_diamond(ci, mp2, 4.0, Color(1.00, 0.92, 0.54), ma)


func _draw_world_status_pill(ci: CanvasItem, font: Font, cx: float, top_y: float, u: Dictionary) -> void:
	## 100% Native Sarabun Glyph Status Pills (ZERO tofu emojis!)
	var st_t: float = float(u.get("stun_t", 0.0))
	var sl_t: float = maxf(float(u.get("slow_t", 0.0)), float(u.get("heavy_slow_t", 0.0)))
	var van_t: float = float(u.get("buff_vanish_t", 0.0))
	var ab_t: float = float(u.get("armor_break_t", 0.0))
	var txt: String = ""
	var bg_col := Color(0.10, 0.06, 0.02, 0.90)
	var bd_col := Color(1.00, 0.84, 0.22)
	var txt_col := Color(1.00, 0.96, 0.70)
	var ratio: float = 0.0
	if st_t > 0.04:
		txt = "! สตั๊น %.1f" % st_t
		bg_col = Color(0.24, 0.12, 0.02, 0.92); bd_col = Color(1.00, 0.86, 0.20); txt_col = Color(1.00, 0.95, 0.44)
		ratio = clampf(st_t / 1.5, 0.0, 1.0)
	elif ab_t > 0.04:
		txt = "▲ เกราะแตก"
		bg_col = Color(0.26, 0.05, 0.05, 0.90); bd_col = Color(1.00, 0.44, 0.22); txt_col = Color(1.00, 0.84, 0.68)
		ratio = clampf(ab_t / 5.0, 0.0, 1.0)
	elif sl_t > 0.04:
		txt = "◊ สโลว์"
		bg_col = Color(0.04, 0.14, 0.24, 0.88); bd_col = Color(0.36, 0.90, 1.00); txt_col = Color(0.76, 0.97, 1.00)
		ratio = clampf(sl_t / 1.8, 0.0, 1.0)
	elif van_t > 0.04:
		txt = "◊ พรางตัว"
		bg_col = Color(0.14, 0.05, 0.24, 0.88); bd_col = Color(0.78, 0.44, 1.00); txt_col = Color(0.92, 0.82, 1.00)
		ratio = clampf(van_t / 2.0, 0.0, 1.0)
	else:
		return
	var fs: int = int(round(12.0 * _font_scale))
	var tw: float = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var pw: float = maxf(58.0, tw + 12.0)
	var ph: float = float(fs) + 8.0
	var rx: float = cx - pw * 0.5
	var ry: float = top_y - ph * 0.5
	ci.draw_rect(Rect2(rx, ry, pw, ph), bg_col)
	ci.draw_rect(Rect2(rx, ry, pw, ph), bd_col, false, 1.6)
	ci.draw_rect(Rect2(rx + 2.0, ry + ph - 3.5, (pw - 4.0) * ratio, 2.5), bd_col)
	ci.draw_string(font, Vector2(cx - tw * 0.5, ry + ph - 6.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, txt_col)


func _draw_combat_overlay() -> void:
	if _overlay_ctrl == null or sim == null or not _overlay_ctrl.has_meta("_cam"):
		return
	var cam: Camera3D = _overlay_ctrl.get_meta("_cam") as Camera3D
	if cam == null:
		return
	var ci: CanvasItem = _overlay_ctrl
	var font: Font = ThemeDB.fallback_font
	var dmg_font: Font = Overlay._get_plump_dmg_font(font)
	var sk_font: Font = Overlay._get_cool_skill_font(font)
	var fast_web: bool = OS.has_feature("web") or PerfProfile.is_native_mobile()
	var mob_lite: bool = _is_mobile_ui and (_quality_tier <= PerfProfile.Tier.LOW or PerfProfile.is_native_mobile())
	var dt_fx: float = clampf(_time_acc - _last_fx_time, 0.0, 0.08) if _last_fx_time >= 0.0 else 0.016
	_last_fx_time = _time_acc
	var hp_ctr: Vector2 = sim.hero["pos"] as Vector2
	var in_mech_h: bool = float(sim.hero.get("mech_active_t", 0.0)) > 0.0
	var aoi_r2: float = pow(float(PerfProfile.get_effective_preset(_quality_tier).get("aoi_radius", 28.0)), 2.0)

	# Bind World-Coordinate Bridge for 1:1 AnimeVfxDrawer calls (restored cleanly at end of draw!)
	var prev_vfx_sampler: Callable = AnimeVfx.surface_y_sampler
	var prev_vfx_offset: Vector2 = AnimeVfx.sim_offset_override
	AnimeVfx.surface_y_sampler = Callable(ChunkData, "sample_walkable_y")
	AnimeVfx.sim_offset_override = Vector2.ZERO

	# 1. Ground Facing Chevron + Golden Perfect-Dodge Counter Ring around Hero
	if bool(sim.hero.get("alive", true)):
		var fang: float = float(sim.hero.get("visual_facing", sim.hero.get("facing", -PI * 0.5)))
		var fdir := Vector2(cos(fang), sin(fang))
		var fperp := Vector2(-fdir.y, fdir.x)
		var dist_m: float = 1.00 if in_mech_h else 0.76
		if float(sim.hero.get("perfect_counter_t", 0.0)) > 0.02:
			var pct_a: float = 0.65 + 0.35 * sin(_time_acc * 16.0)
			var c_ring := _proj_world_ring(cam, hp_ctr, 0.96 if in_mech_h else 0.76, 26, 0.10)
			if c_ring.size() >= 4:
				Overlay._draw_silky_border(ci, c_ring, Color(1.0, 0.90, 0.28, pct_a), 7.0, 2.4)
		var p_tip: Vector3 = _w3(hp_ctr + fdir * dist_m, 0.10)
		var p_l: Vector3 = _w3(hp_ctr + fdir * (dist_m - 0.34) + fperp * 0.24, 0.10)
		var p_n: Vector3 = _w3(hp_ctr + fdir * (dist_m - 0.24), 0.10)
		var p_r: Vector3 = _w3(hp_ctr + fdir * (dist_m - 0.34) - fperp * 0.24, 0.10)
		if not cam.is_position_behind(p_tip) and not cam.is_position_behind(p_l) and not cam.is_position_behind(p_n) and not cam.is_position_behind(p_r):
			var chev := PackedVector2Array([cam.unproject_position(p_tip), cam.unproject_position(p_l), cam.unproject_position(p_n), cam.unproject_position(p_r)])
			var f_col := Color(0.28, 0.96, 1.00, 0.96) if hero_charge_slot >= 0 else Color(0.24, 1.00, 0.52, 0.94)
			if not Geometry2D.triangulate_polygon(chev).is_empty():
				ci.draw_colored_polygon(chev, f_col)
			ci.draw_polyline(PackedVector2Array([chev[0], chev[1], chev[2], chev[3], chev[0]]), Color(0.02, 0.06, 0.03, 0.92), 1.8, true)

	# 1B. Animated Ground Click Ripples & Bouncing Pin Arrow (1:1 PvP Walk/Skill Click Feedback!)
	for gcm in ground_click_markers:
		var glf: float = float(gcm.get("life", 0.0))
		var gml: float = maxf(0.05, float(gcm.get("max_life", 0.55)))
		var gprog: float = clampf(1.0 - glf / gml, 0.0, 1.0)
		var gal: float = clampf(1.0 - gprog, 0.0, 1.0)
		var gpos: Vector2 = gcm["pos"] as Vector2
		var gcol: Color = gcm.get("col", Color(0.32, 0.98, 0.74)) as Color
		var is_wlk: bool = str(gcm.get("kind", "walk")) == "walk"
		var pts_o := _proj_world_ring(cam, gpos, lerpf(0.22, 0.88 if is_wlk else 0.72, gprog), 22, 0.09)
		var pts_i := _proj_world_ring(cam, gpos, lerpf(0.54, 0.14, gprog), 18, 0.09)
		if pts_o.size() >= 3:
			Overlay._draw_silky_border(ci, pts_o, Color(gcol.r, gcol.g, gcol.b, gal * 0.88), 4.6, 1.9)
		if pts_i.size() >= 3:
			ci.draw_polyline(pts_i, Color(1.0, 0.98, 0.85, gal * 0.72), 1.4, true)
		var gp3: Vector3 = _w3(gpos, 0.10)
		if not cam.is_position_behind(gp3):
			var gsp: Vector2 = cam.unproject_position(gp3)
			var tip_g := Vector2(gsp.x, gsp.y - 2.0 - (1.0 - gprog) * 6.5)
			var tri_g := PackedVector2Array([tip_g, tip_g + Vector2(-6.0, -10.5), tip_g + Vector2(6.0, -10.5)])
			ci.draw_colored_polygon(tri_g, Color(gcol.r, gcol.g, gcol.b, gal * 0.94))
			ci.draw_polyline(PackedVector2Array([tri_g[0], tri_g[1], tri_g[2], tri_g[0]]), Color(0.04, 0.06, 0.09, gal), 1.5, true)

	# 1C. 3D Floor Aiming Decals, Shrinking Charge Ring & Stage-1/2 Weapon Star Flash are rendered in true depth-tested 3D by world_explore_main.gd!

	# 2. Sakuga 2D Peak Impact Accents (paired with 3D AnimeSkillVfx3D!) + Hit Sparks + Buff Absorb Rings
	var mass_war_2d: bool = (pvp_mode >= 3)
	for sv in sim.skill_vfx:
		if bool(sv.get("remote_mirror", false)) or bool(sv.get("remote_bot", false)):
			continue
		var r_v: float = clampf(float(sv.get("life", 0.0)) / maxf(0.01, float(sv.get("max_life", 0.3))), 0.0, 1.0)
		var vk: String = str(sv.get("kind", ""))
		var vc: Color = sv.get("col", Color(1.0, 0.84, 0.30)) as Color
		vc.a = r_v
		if vk == "buff_absorb":
			var p_mb: Vector2 = sv.get("pos", hp_ctr) as Vector2
			var rad_mb: float = float(sv.get("radius", 2.2)) * (1.15 - r_v * 0.72)
			var mb_pts := _proj_world_ring(cam, p_mb, rad_mb, 28, 0.14)
			if mb_pts.size() >= 4:
				var mb_open := mb_pts.slice(0, mb_pts.size() - 1)
				if mb_open.size() >= 3 and not Geometry2D.triangulate_polygon(mb_open).is_empty():
					ci.draw_colored_polygon(mb_open, Color(vc.r, vc.g, vc.b, r_v * 0.24))
				ci.draw_polyline(mb_pts, Color(0.04, 0.05, 0.09, r_v * 0.82), 6.0 * sqrt(r_v), true)
				ci.draw_polyline(mb_pts, vc, 3.8 * sqrt(r_v), true)
			var ab_p3 := _w3(p_mb, 0.72)
			if not cam.is_position_behind(ab_p3):
				var ab_sc := cam.unproject_position(ab_p3)
				ci.draw_circle(ab_sc, 16.0 * sqrt(r_v), Color(vc.r, vc.g, vc.b, r_v * 0.34))
				ci.draw_circle(ab_sc, 8.0 * sqrt(r_v), Color(1.0, 1.0, 1.0, r_v * 0.74))
		elif vk == "mech_burst" and r_v > 0.55:
			var mp3 := _w3(sv.get("pos", hp_ctr) as Vector2, 0.82)
			if not cam.is_position_behind(mp3):
				AnimeVfx.draw_anime_star4(ci, cam.unproject_position(mp3), 34.0 * r_v, 24.0 * r_v, vc.lightened(0.25), r_v)
		elif vk == "crit_burst" and sv.has("from"):
			var cp3 := _w3(sv["from"] as Vector2, 0.72)
			if not cam.is_position_behind(cp3):
				var csp := cam.unproject_position(cp3)
				var bs_c: float = sqrt(r_v)
				AnimeVfx.draw_anime_star4(ci, csp, 28.0 * bs_c, 22.0 * bs_c, Color(1.0, 0.30, 0.14), r_v, 0.35)
				AnimeVfx.draw_anime_star4(ci, csp, 20.0 * bs_c, 20.0 * bs_c, Color(1.0, 0.92, 0.28), r_v, 1.12)
		elif vk in ["earth_shatter", "lightning_strike", "shockwave"] and r_v > 0.70 and sv.has("from"):
			var imp3 := _w3(sv["from"] as Vector2, 0.42)
			if not cam.is_position_behind(imp3):
				var bs_i: float = sqrt(r_v) * 0.75
				AnimeVfx.draw_anime_star4(ci, cam.unproject_position(imp3), 22.0 * bs_i, 15.0 * bs_i, vc.lightened(0.30), r_v * 0.78)
		elif vk == "chain_pull" and sv.has("to"):
			var tp3 := _w3(sv["to"] as Vector2, 0.66)
			if not cam.is_position_behind(tp3):
				AnimeVfx.draw_anime_star4(ci, cam.unproject_position(tp3), 22.0 * sqrt(r_v), 18.0 * sqrt(r_v), Color(0.45, 0.98, 1.0), r_v)
		elif vk == "muzzle_flash" and sv.has("from"):
			AnimeVfx.draw_muzzle_flash(ci, cam, sv, r_v)
		elif vk == "sonic_shot" and sv.has("from"):
			AnimeVfx.draw_muzzle_flash(ci, cam, sv, r_v)
		elif vk == "staff_finisher" and sv.has("from"):
			var sf_v: Vector2 = sv["from"] as Vector2
			var sf_r: float = float(sv.get("radius", 1.25)) * (1.05 - r_v * 0.35)
			var sf_pts := _proj_world_ring(cam, sf_v, sf_r, 24, 0.14)
			if sf_pts.size() >= 4:
				ci.draw_polyline(sf_pts, Color(0.05, 0.03, 0.12, r_v * 0.88), 5.0 * sqrt(r_v), true)
				ci.draw_polyline(sf_pts, vc, 2.6 * sqrt(r_v), true)
			var sfp3 := _w3(sf_v, 0.68)
			if not cam.is_position_behind(sfp3):
				AnimeVfx.draw_anime_star4(ci, cam.unproject_position(sfp3), 20.0 * sqrt(r_v), 20.0 * sqrt(r_v), vc.lightened(0.25), r_v)

	# 2A. 1:1 PvP Anime Projectiles (capped cleanly in 20v20+ wars!)
	var proj_drawn: int = 0
	var proj_cap: int = 6 if (mob_lite and pvp_mode >= 2) else (16 if mass_war_2d else 48)
	for pr in sim.projectiles:
		if proj_drawn >= proj_cap:
			break
		var pr_p: Vector2 = pr.get("pos", hp_ctr) as Vector2
		if hp_ctr.distance_squared_to(pr_p) <= aoi_r2 * 1.45:
			AnimeVfx.draw_anime_projectile(ci, cam, pr, _time_acc)
			proj_drawn += 1

	# 2A2. 1:1 PvP Anime Slashes & Monster Melee/Shot FX (skips remote bot slashes to keep 20v20 razor-clean!)
	var sl_drawn: int = 0
	var sl_cap: int = 4 if (mob_lite and pvp_mode >= 2) else (12 if mass_war_2d else 32)
	for fx in sim.slash_fx:
		if sl_drawn >= sl_cap:
			break
		if bool(fx.get("remote_mirror", false)) or bool(fx.get("remote_bot", false)):
			continue
		if int(fx.get("vid", 0)) > 0 and str(fx.get("kind", "arc")) == "arc":
			continue
		var fx_p: Vector2 = fx.get("pos", hp_ctr) as Vector2
		if hp_ctr.distance_squared_to(fx_p) <= aoi_r2 * 1.35:
			AnimeVfx.draw_anime_slash(ci, cam, fx)
			sl_drawn += 1

	# 2A3. Sheet-4 Anime Footstep Dust Puffs (Hero + nearby allies; skip bot dust in 20v20+!)
	if not mob_lite:
		AnimeVfx.draw_step_dust(ci, cam, sim.hero, _time_acc)
		if not mass_war_2d:
			for al_sd in sim.party_allies:
				if hp_ctr.distance_squared_to(al_sd["pos"] as Vector2) <= 18.0 * 18.0:
					AnimeVfx.draw_step_dust(ci, cam, al_sd, _time_acc)

	# 2B. Crisp Directional Anime Speed-Line Hit Sparks & Crit Diamonds (skip bot sparks in 20v20+!)
	var sp_max: int = 6 if (mob_lite or mass_war_2d) else 26
	var sp_aa: bool = (not mob_lite) and (not mass_war_2d)
	var sp_start: int = maxi(0, sim.hit_sparks.size() - sp_max)
	for spi in range(sp_start, sim.hit_sparks.size()):
		var hs: Dictionary = sim.hit_sparks[spi]
		if bool(hs.get("remote_mirror", false)) or (mass_war_2d and not bool(hs.get("big", false))):
			continue
		var hs_r: float = clampf(float(hs.get("life", 0.0)) / maxf(0.01, float(hs.get("max_life", 0.22))), 0.0, 1.0)
		var hs_p3: Vector3 = _w3(hs["pos"] as Vector2, 0.66)
		if cam.is_position_behind(hs_p3):
			continue
		var hs_sc: Vector2 = cam.unproject_position(hs_p3)
		var hs_c: Color = hs.get("col", Color(1.0, 0.92, 0.52)) as Color
		var is_big_s: bool = bool(hs.get("big", false))
		var rays: int = 5 if (is_big_s and not mob_lite) else 3
		var base_ang: float = float(hs.get("ang", 0.0))
		var dist_s: float = (1.0 - hs_r) * (26.0 if is_big_s else 16.0)
		for ri in range(rays):
			var ra: float = base_ang + (float(ri) - float(rays - 1) * 0.5) * 0.55
			var rv := Vector2(cos(ra), sin(ra))
			var p1 := hs_sc + rv * (dist_s * 0.40)
			var p2 := hs_sc + rv * (dist_s + 9.0 * sqrt(hs_r))
			ci.draw_line(p1, p2, Color(0.04, 0.05, 0.09, hs_r * 0.82), 4.0 * sqrt(hs_r), sp_aa)
			ci.draw_line(p1, p2, Color(hs_c.r, hs_c.g, hs_c.b, hs_r * 0.96), 2.0 * sqrt(hs_r), sp_aa)
		if is_big_s and not mob_lite:
			AnimeVfx.draw_anime_diamond(ci, hs_sc + Vector2(cos(base_ang), sin(base_ang)) * (dist_s * 0.85), 4.2 * sqrt(hs_r), hs_c, hs_r)

	# 3. 1:1 PvP Ground Glowing Buff Orbs (AnimeVfx Ground & Prismatic Jackpot Sky Beam!) + Homing Comets + Orbiting Orbs!
	for ld in sim.loot_drops:
		var lk: String = str(ld.get("kind", ""))
		if lk != "slot_box" and lk != "slot_box_jackpot":
			continue
		var lp2: Vector2 = ld["pos"] as Vector2
		if hp_ctr.distance_squared_to(lp2) > aoi_r2 * 1.4:
			continue
		if lk == "slot_box_jackpot":
			AnimeVfx.draw_jackpot_ground_orb(ci, cam, lp2, _time_acc)
		else:
			var oc_g: Color = ld.get("col", Color(1.0, 0.84, 0.24)) as Color
			AnimeVfx.draw_ground_buff_orb(ci, cam, lp2, oc_g, _time_acc)

	for ob in sim.buff_orbs:
		var ot: float = float(ob.get("t", 0.0))
		var odur: float = maxf(0.05, float(ob.get("dur", 0.34)))
		if ot < 0.0:
			continue
		var p_now: float = clampf(ot / odur, 0.0, 1.0)
		var oc: Color = ob.get("col", Color(1.0, 0.50, 0.08)) as Color
		var st_p: Vector2 = ob["start"] as Vector2
		var dir_v: Vector2 = hp_ctr - st_p
		var perp_v: Vector2 = Vector2(-dir_v.y, dir_v.x).normalized() if dir_v.length_squared() > 0.01 else Vector2(0.0, -1.0)
		var side_v: float = float(ob.get("arc_side", 1.0))
		var ctrl_p: Vector2 = st_p.lerp(hp_ctr, 0.45) + perp_v * (0.95 * side_v)
		var st_gy: float = ChunkData.sample_walkable_y(st_p.x, st_p.y)
		var hp_gy: float = ChunkData.sample_walkable_y(hp_ctr.x, hp_ctr.y)
		var trail_pts := PackedVector2Array()
		for si in range(7):
			var st_u: float = clampf(p_now - float(6 - si) * 0.045, 0.0, 1.0)
			var pos_u: Vector2 = st_p.lerp(ctrl_p, st_u).lerp(ctrl_p.lerp(hp_ctr, st_u), st_u)
			var y_u: float = lerpf(st_gy + 0.45, hp_gy + 0.78, st_u) + sin(st_u * PI) * 1.05
			var w3_u := Vector3(pos_u.x, y_u, pos_u.y)
			if not cam.is_position_behind(w3_u):
				trail_pts.append(cam.unproject_position(w3_u))
		if trail_pts.size() >= 2:
			ci.draw_polyline(trail_pts, Color(oc.r, oc.g, oc.b, 0.45), 9.0, true)
			ci.draw_polyline(trail_pts, Color(oc.r, oc.g, oc.b, 0.92), 4.4, true)
			ci.draw_polyline(trail_pts, Color(1.0, 1.0, 1.0, 0.88), 2.0, true)
			var head_sc: Vector2 = trail_pts[trail_pts.size() - 1]
			ci.draw_circle(head_sc, 15.0, Color(oc.r, oc.g, oc.b, 0.34))
			ci.draw_circle(head_sc, 8.8, oc)
			ci.draw_circle(head_sc, 4.8, Color.WHITE)

	# 3B. Orbiting Active Buff Orbs (including Roulette buffs!) are rendered in true depth-occluded 3D by world_explore_main.gd (`hero_orbit_buffs_3d`)!

	# 4. AOI-Culled RoV HP + White Shield Bars, Golden Boss BREAK Gauge, PvP Under-Foot Bars & Overhead Nameplates!
	var healer_srcs: Array[Vector2] = []
	for sv_h in sim.skill_vfx:
		var vk_h: String = str(sv_h.get("kind", ""))
		if (vk_h == "heal_pulse" or vk_h == "heal_zone") and sv_h.has("from"):
			healer_srcs.append(sv_h["from"] as Vector2)
	if str(sim.hero.get("weapon_id", "")) == "tide_staff" or str(sim.hero.get("chest_id", "")) == "herbal_coat":
		healer_srcs.append(hp_ctr)
	for al_h in sim.party_allies:
		if bool(al_h.get("alive", false)) and (str(al_h.get("weapon_id", "")) == "tide_staff" or str(al_h.get("chest_id", "")) == "herbal_coat"):
			healer_srcs.append(al_h["pos"] as Vector2)

	var hp_units: Array[Dictionary] = []
	for al in sim.party_allies:
		if bool(al.get("alive", false)):
			hp_units.append(al)
	for m in sim.monsters:
		if bool(m.get("alive", false)):
			hp_units.append(m)
	# 2-Pass Batched Unit Bars -> Deferred Text Pass (eliminates 60+ untextured<->font GL batch breaks per frame!)
	var pending_unit_txts: Array[Array] = [] # [pos, txt, fs, col, out_w]
	var pending_status_pills: Array[Array] = [] # [cx, y, unit_dict]
	var fast_txt_u: bool = fast_web or mob_lite
	for m in hp_units:
		var mp: Vector2 = m["pos"] as Vector2
		if hp_ctr.distance_squared_to(mp) > aoi_r2:
			continue
		var is_pf: bool = bool(m.get("is_player_fighter", false))
		var is_blue_pf: bool = is_pf and str(m.get("team", "")) == "ally"
		if is_pf and (not is_blue_pf) and float(m.get("buff_vanish_t", 0.0)) > 0.02:
			continue # Vanished enemy PvP bot hides HP bar & nameplate!
		if is_pf:
			var puid_o: int = int(m["uid"])
			var is_proxy_vis: bool = _pvp_proxy_uids.has(puid_o)
			if not is_proxy_vis:
				if not _pvp_nodes.has(puid_o):
					continue
				var panc_o: Node3D = _pvp_nodes[puid_o].get("anchor") as Node3D
				if panc_o == null or not panc_o.visible:
					continue
		else:
			var muid_o: int = int(m["uid"])
			if not _mob_nodes.has(muid_o):
				continue
			var anc_o: Node3D = _mob_nodes[muid_o].get("anchor") as Node3D
			if anc_o == null or not anc_o.visible:
				continue
		var is_el: bool = (not is_pf) and str(m.get("category", "normal")) in ["elite", "boss"]
		var in_mech_pf: bool = is_pf and float(m.get("mech_active_t", 0.0)) > 0.0
		var ufx: Dictionary = _track_hp_fx("u_%d" % int(m.get("uid", 0)), m, dt_fx, healer_srcs if is_blue_pf else ([] as Array[Vector2]))
		if float(ufx["pillar_t"]) > 0.01 and not (mob_lite and pvp_mode >= 2):
			_draw_world_heal_surge(ci, cam, m, float(ufx["pillar_t"]))
		var m_ey_v: float = float(m.get("elev_y", ChunkData._fast_walk_y(mp.x, mp.y)))
		if is_pf:
			# Clean PvP Foot HUD: uses exact unit elev_y (zero 0.25m stair jitter or Sky Deck/Pier edge drop!)
			var pf_foot3 := Vector3(mp.x, m_ey_v + 0.05, mp.y)
			var pf_head3 := Vector3(mp.x, m_ey_v + (1.82 if in_mech_pf else 1.48), mp.y)
			var slim_war_pf: bool = (pvp_mode >= 3)
			var d2_pf: float = hp_ctr.distance_squared_to(mp)
			if not cam.is_position_behind(pf_foot3):
				var fsp_pf: Vector2 = cam.unproject_position(pf_foot3)
				var bw_pf: float = (52.0 if in_mech_pf else 42.0) if slim_war_pf else (68.0 if in_mech_pf else 56.0)
				var bh_pf: float = 5.2 if slim_war_pf else 7.0
				var bx_pf: float = fsp_pf.x - bw_pf * 0.5 + (0.0 if (mob_lite or slim_war_pf) else 4.0)
				var by_pf: float = fsp_pf.y + (7.0 if slim_war_pf else 10.0)
				var col_pf: Color = Color(0.20, 0.78, 1.0, 0.78 if slim_war_pf else 1.0) if is_blue_pf else Color(0.98, 0.22, 0.26)
				if not mob_lite and not slim_war_pf:
					Overlay._draw_class_emblem_badge(ci, Vector2(bx_pf - 9.5, by_pf + (bh_pf + 4.0) * 0.5), str(m.get("weapon_id", "cutlass")), 6.8)
				Overlay._draw_rov_hp_shield_bar(
					ci, Rect2(bx_pf, by_pf, bw_pf, bh_pf),
					float(m["hp"]), float(m["max_hp"]), float(m.get("shield", 0.0)),
					col_pf, 3 if slim_war_pf else 4, clampf(float(ufx["heal_flash_t"]) / 0.42, 0.0, 1.0), float(ufx["heal_from_hp"])
				)
				if not slim_war_pf or in_mech_pf:
					var my_pf: float = by_pf + bh_pf + 1.0
					ci.draw_rect(Rect2(bx_pf - 1.0, my_pf - 1.0, bw_pf + 2.0, 4.8), Color(0.04, 0.05, 0.09, 0.92))
					if in_mech_pf:
						var pf_mmax: float = maxf(1.0, float(m.get("mech_max_t", MechReg.MECH_PVP_DURATION_SEC)))
						var ma_pf: float = float(m.get("mech_active_t", 0.0))
						var mr_pf: float = clampf(ma_pf / pf_mmax, 0.0, 1.0)
						var pf_mdef: Dictionary = MechReg.get_mech(str(m.get("mech_id", "plasma_trooper")))
						var mcol_pf: Color = pf_mdef.get("aura_col", Color(0.32, 0.94, 1.00)) as Color
						if ma_pf < 3.0:
							mcol_pf = mcol_pf.lerp(Color(1.0, 0.32, 0.20), 0.5 + 0.5 * sin(_time_acc * 18.0))
						ci.draw_rect(Rect2(bx_pf, my_pf, bw_pf * mr_pf, 2.8), mcol_pf)
						# Dedicated Breakable Mech Armor Shield Bar right below duration bar!
						var pf_msh_m: float = float(m.get("mech_shield_max", 0.0))
						var pf_msh: float = float(m.get("mech_shield", 0.0))
						if pf_msh_m > 0.5 and pf_msh > 0.0:
							var ms_y: float = my_pf + 4.4
							ci.draw_rect(Rect2(bx_pf - 1.0, ms_y - 1.0, bw_pf + 2.0, 4.6), Color(0.04, 0.06, 0.11, 0.94))
							ci.draw_rect(Rect2(bx_pf, ms_y, bw_pf * clampf(pf_msh / pf_msh_m, 0.0, 1.0), 2.8), Color(0.46, 0.94, 1.00))
					else:
						var mg_pf: float = clampf(float(m.get("mech_gauge", 0.0)) / 100.0, 0.0, 1.0)
						if mg_pf > 0.01:
							var gcol_pf: Color = Color(1.0, 0.80 + 0.20 * sin(_time_acc * 11.0), 0.24) if mg_pf >= 0.999 else Color(0.32, 0.82, 1.00)
							ci.draw_rect(Rect2(bx_pf, my_pf, bw_pf * mg_pf, 2.8), gcol_pf)
			# Show overhead player IGN for ALL fighters (both Blue allies & Red enemies) within camera range -> every fighter feels like a real player!
			var nm_rad2: float = (13.0 * 13.0) if (mob_lite and pvp_mode >= 2) else (18.5 * 18.5)
			if d2_pf <= nm_rad2 and not cam.is_position_behind(pf_head3):
				var hsp_pf: Vector2 = cam.unproject_position(pf_head3)
				var nm_pf: String = str(m.get("name_th", ""))
				var fs_pf: int = int(round((12.0 if slim_war_pf else 13.0) * _font_scale))
				var tw_pf: float = _cached_str_width(font, nm_pf, fs_pf)
				var ncol_pf: Color = Color(0.56, 0.88, 1.00) if is_blue_pf else Color(1.00, 0.30, 0.28)
				pending_unit_txts.append([Vector2(hsp_pf.x - tw_pf * 0.5, hsp_pf.y - 6.0), nm_pf, fs_pf, ncol_pf, 3])
			continue

		var p3m := Vector3(mp.x, m_ey_v + (2.05 if is_el else 1.55), mp.y)
		if cam.is_position_behind(p3m):
			continue
		var spm: Vector2 = cam.unproject_position(p3m)
		var bw: float = 78.0 if is_el else 56.0
		var bh: float = 7.5 if is_el else 6.0
		var bar_col: Color = Color(1.00, 0.42, 0.14) if is_el else Color(0.98, 0.22, 0.28)
		Overlay._draw_rov_hp_shield_bar(
			ci, Rect2(spm.x - bw * 0.5, spm.y, bw, bh),
			float(m["hp"]), float(m["max_hp"]), float(m.get("shield", 0.0)),
			bar_col, 4 if is_el else 2, clampf(float(ufx["heal_flash_t"]) / 0.42, 0.0, 1.0), float(ufx["heal_from_hp"])
		)
		# Golden Posture / BREAK! Gauge Bar for Elites & Bosses!
		var stag_max: float = float(m.get("stagger_max", 0.0))
		if stag_max > 0.5:
			var sy_b: float = spm.y + bh + 1.5
			var bx_s: float = spm.x - bw * 0.5
			ci.draw_rect(Rect2(bx_s - 1.0, sy_b - 1.0, bw + 2.0, 5.0), Color(0.04, 0.04, 0.07, 0.92))
			var brk_t: float = float(m.get("broken_t", 0.0))
			if brk_t > 0.02:
				var fl_b: float = 0.55 + 0.45 * absf(sin(_time_acc * 16.0))
				ci.draw_rect(Rect2(bx_s, sy_b, bw * clampf(brk_t / 3.2, 0.0, 1.0), 3.0), Color(1.0, 0.44 * fl_b + 0.14, 0.12, 0.98))
				var b_lbl: String = "! BREAK !"
				var bfs: int = int(round(12.0 * _font_scale))
				var blw: float = _cached_str_width(font, b_lbl, bfs)
				pending_unit_txts.append([Vector2(spm.x - blw * 0.5, sy_b + 13.0), b_lbl, bfs, Color(1.0, 0.90, 0.28), 3])
			else:
				var st_r: float = clampf(float(m.get("stagger_hp", stag_max)) / stag_max, 0.0, 1.0)
				ci.draw_rect(Rect2(bx_s, sy_b, bw * st_r, 3.0), Color(1.0, 0.84, 0.24, 0.95))
		pending_status_pills.append([spm.x, spm.y - 24.0, m])
		var nm_m: String = str(m.get("_disp_name", ""))
		if nm_m.is_empty():
			nm_m = ("%s Lv.%d %s" % ["◆" if is_el else "", int(m.get("lv", 1)), str(m.get("name_th", ""))]).strip_edges()
			m["_disp_name"] = nm_m
		var fs_nm: int = int(round((15.0 if is_el else 13.0) * _font_scale))
		var out_nm: int = 3 if fs_nm >= 16 else 2
		var twm: float = _cached_str_width(font, nm_m, fs_nm)
		var ncol: Color = Color(1.00, 0.84, 0.38) if is_el else Color(0.98, 0.92, 0.88)
		pending_unit_txts.append([Vector2(spm.x - twm * 0.5, spm.y - 4.0), nm_m, fs_nm, ncol, out_nm])

	# Flush unit nameplates BEFORE status pills so active Stun/Armor-Break pills ALWAYS render cleanly on top!
	for ut in pending_unit_txts:
		Overlay._draw_fast_text(ci, font, ut[0] as Vector2, str(ut[1]), int(ut[2]), ut[3] as Color, int(ut[4]), fast_txt_u)
	for sp_it in pending_status_pills:
		_draw_world_status_pill(ci, font, float(sp_it[0]), float(sp_it[1]), sp_it[2] as Dictionary)

	# 5 & 6. 2D Monster Cast Bar & 2D Hero Charge Bar removed (1:1 PvP Arena cleanliness: telegraphs & 2-stage charge are rendered cleanly in 3D!)

	# 6B. Iconic RO Pure-White Notched Target-Lock Cursor + Compact Top Target Info Pill!
	var lk_u: Dictionary = get_locked_target_unit()
	if not lk_u.is_empty():
		var is_b_lk: bool = str(lk_u.get("category", "")) in ["elite", "boss"]
		var lk_p2: Vector2 = lk_u["pos"] as Vector2
		var lk_ey: float = float(lk_u.get("elev_y", ChunkData._fast_walk_y(lk_p2.x, lk_p2.y)))
		var lk_p3 := Vector3(lk_p2.x, lk_ey + (2.35 if is_b_lk else 1.72) + sin(_time_acc * 7.2) * 0.08, lk_p2.y)
		if not cam.is_position_behind(lk_p3):
			var hsp_l: Vector2 = cam.unproject_position(lk_p3) + Vector2(0.0, -18.0)
			var arr_l := PackedVector2Array([
				hsp_l + Vector2(0.0, 0.0), hsp_l + Vector2(-10.5, -13.5), hsp_l + Vector2(-4.2, -12.0),
				hsp_l + Vector2(-4.2, -21.0), hsp_l + Vector2(4.2, -21.0), hsp_l + Vector2(4.2, -12.0), hsp_l + Vector2(10.5, -13.5),
			])
			var arr_sh := PackedVector2Array()
			for pt_l in arr_l:
				arr_sh.append(pt_l + Vector2(0.0, 2.0))
			var arr_out := PackedVector2Array(arr_l); arr_out.append(arr_l[0])
			ci.draw_colored_polygon(arr_sh, Color(0.0, 0.0, 0.0, 0.45))
			ci.draw_colored_polygon(arr_l, Color(1.0, 1.0, 1.0, 0.99))
			ci.draw_polyline(arr_out, Color(0.04, 0.05, 0.08, 0.98), 2.2, true)
		# Compact Top-Center Target Info Pill (only when PvP Scoreboard, Gauntlet Banner & Portal Boss Bar are hidden!)
		var top_busy: bool = (pvp_mode > 0) or gauntlet_active or (_boss_bar_panel != null and _boss_bar_panel.visible)
		if not top_busy:
			var vp_w_t: float = ci.get_viewport_rect().size.x
			var fw_t: float = minf(212.0, vp_w_t * 0.34) if _is_mobile_ui else (264.0 * lerpf(1.0, _font_scale, 0.6))
			var fh_t: float = 40.0 if _is_mobile_ui else (48.0 if _font_scale > 1.05 else 44.0)
			var min_x_t: float = 208.0 + _mob_safe_l
			var max_x_t: float = maxf(min_x_t, vp_w_t - (134.0 + _mob_safe_r) - fw_t)
			var fx_t: float = clampf(vp_w_t * 0.5 - fw_t * 0.5, min_x_t, max_x_t) if _is_mobile_ui else (vp_w_t * 0.5 - fw_t * 0.5)
			# Cleanly below Mobile TopLocationBanner (8..44 + safe_t + shadow) with zero overlap!
			var fy_t: float = (54.0 + _mob_safe_t) if _is_mobile_ui else 82.0
			# RuneUITheme Obsidian-Brass Chamfered Target Info Plate (replaces flat debug white box!)
			var ch_t: float = 6.0
			var t_poly := PackedVector2Array([
				Vector2(fx_t + ch_t, fy_t), Vector2(fx_t + fw_t - ch_t, fy_t),
				Vector2(fx_t + fw_t, fy_t + ch_t), Vector2(fx_t + fw_t, fy_t + fh_t - ch_t),
				Vector2(fx_t + fw_t - ch_t, fy_t + fh_t), Vector2(fx_t + ch_t, fy_t + fh_t),
				Vector2(fx_t, fy_t + fh_t - ch_t), Vector2(fx_t, fy_t + ch_t),
			])
			var t_sh := PackedVector2Array()
			for pt_t in t_poly:
				t_sh.append(pt_t + Vector2(0.0, 3.0))
			ci.draw_colored_polygon(t_sh, Color(0.0, 0.0, 0.0, 0.42))
			ci.draw_colored_polygon(t_poly, Color(0.055, 0.082, 0.122, 0.92))
			var t_bdr := PackedVector2Array(t_poly); t_bdr.append(t_poly[0])
			ci.draw_polyline(t_bdr, Color(0.89, 0.76, 0.45, 0.92), 1.8, true)
			ci.draw_line(Vector2(fx_t + ch_t + 4.0, fy_t + 2.0), Vector2(fx_t + fw_t - ch_t - 4.0, fy_t + 2.0), Color(1.0, 0.96, 0.82, 0.26), 1.2, true)
			var tag_lk: String = "ออโต้" if _lock_was_auto else ("ล็อกเป้า" if _is_mobile_ui else "ล็อกเป้า [Tab]")
			var t_ttl: String = "%s · Lv.%d %s" % [tag_lk, int(lk_u.get("lv", 1)), str(lk_u.get("name_th", "เป้าหมาย"))]
			var fs_tt: int = int(round((11.5 if _is_mobile_ui else 12.0) * _font_scale))
			Overlay._draw_fast_text(ci, font, Vector2(fx_t + 10.0, fy_t + (14.5 if _is_mobile_ui else 16.0)), t_ttl, fs_tt, RuneTheme.COL_IVORY, 2, fast_txt_u)
			var bar_y_t: float = fy_t + (20.0 if _is_mobile_ui else (24.0 if _font_scale > 1.05 else 22.0))
			var bar_h_t: float = 13.0 if _is_mobile_ui else (16.0 if _font_scale > 1.05 else 14.0)
			Overlay._draw_rov_hp_shield_bar(
				ci, Rect2(fx_t + 10.0, bar_y_t, fw_t - 20.0, bar_h_t),
				float(lk_u.get("hp", 1)), float(lk_u.get("max_hp", 1)), float(lk_u.get("shield", 0.0)),
				Color(0.94, 0.24, 0.28), 5
			)
			var hp_s_t: String = "%d / %d" % [int(lk_u.get("hp", 0)), int(lk_u.get("max_hp", 1))]
			var fs_thp: int = int(round((11.0 if _is_mobile_ui else 12.0) * lerpf(1.0, _font_scale, 0.75)))
			var htw_t: float = _cached_str_width(font, hp_s_t, fs_thp)
			Overlay._draw_fast_text(ci, font, Vector2(fx_t + fw_t * 0.5 - htw_t * 0.5, bar_y_t + bar_h_t - 1.5), hp_s_t, fs_thp, Color.WHITE, 2, fast_txt_u)

	# 6C. Off-Screen Boss / Locked Target Edge Pointer (keeps tight Option-1 camera 100% readable for ranged/Boss kiting!)
	var edge_u: Dictionary = {}
	var edge_is_boss: bool = false
	if _active_boss_uid >= 0:
		for m_eb in sim.monsters:
			if int(m_eb.get("uid", -1)) == _active_boss_uid and bool(m_eb.get("alive", false)):
				edge_u = m_eb; edge_is_boss = true; break
	if edge_u.is_empty() and not lk_u.is_empty():
		edge_u = lk_u
		edge_is_boss = str(lk_u.get("category", "")) == "boss" or bool(lk_u.get("is_portal_boss", false))
	if not edge_u.is_empty():
		var eu_p2: Vector2 = edge_u["pos"] as Vector2
		var eu_p3: Vector3 = _w3(eu_p2, 1.0)
		var vp_r_e: Rect2 = ci.get_viewport_rect()
		var sp_e: Vector2 = cam.unproject_position(eu_p3)
		var behind_e: bool = cam.is_position_behind(eu_p3)
		if behind_e:
			sp_e = vp_r_e.size - sp_e
		var pad_e: float = 34.0
		var in_scr_e: bool = (not behind_e) and (sp_e.x >= pad_e and sp_e.x <= vp_r_e.size.x - pad_e and sp_e.y >= pad_e + 40.0 and sp_e.y <= vp_r_e.size.y - pad_e)
		if not in_scr_e:
			var ctr_e: Vector2 = vp_r_e.size * 0.5
			var dir_e: Vector2 = (sp_e - ctr_e).normalized()
			if dir_e.length_squared() < 0.001:
				dir_e = Vector2.RIGHT
			var lx_e: float = _mob_safe_l + 44.0 if _is_mobile_ui else 48.0
			var rx_e: float = vp_r_e.size.x - (_mob_safe_r + 44.0 if _is_mobile_ui else 48.0)
			var ty_e: float = (_mob_safe_t + 96.0) if _is_mobile_ui else 96.0
			var by_e: float = vp_r_e.size.y - (_mob_safe_b + 54.0 if _is_mobile_ui else 142.0)
			var half_w_e: float = maxf(40.0, (rx_e - lx_e) * 0.5)
			var half_h_e: float = maxf(40.0, (by_e - ty_e) * 0.5)
			var box_ctr: Vector2 = Vector2((lx_e + rx_e) * 0.5, (ty_e + by_e) * 0.5)
			var tx_s: float = half_w_e / maxf(0.001, absf(dir_e.x))
			var ty_s: float = half_h_e / maxf(0.001, absf(dir_e.y))
			var pin_p: Vector2 = box_ctr + dir_e * minf(tx_s, ty_s)
			var ang_e: float = dir_e.angle()
			var perp_e: Vector2 = Vector2(-dir_e.y, dir_e.x)
			var ecol: Color = Color(1.00, 0.30, 0.36, 0.96) if edge_is_boss else Color(1.00, 0.84, 0.34, 0.94)
			var tri_e := PackedVector2Array([pin_p + dir_e * 14.0, pin_p - dir_e * 8.0 + perp_e * 10.0, pin_p - dir_e * 8.0 - perp_e * 10.0])
			ci.draw_colored_polygon(tri_e, ecol)
			ci.draw_polyline(PackedVector2Array([tri_e[0], tri_e[1], tri_e[2], tri_e[0]]), Color(0.04, 0.05, 0.08, 0.96), 2.0, true)
			var dist_m: int = int(round(hp_ctr.distance_to(eu_p2)))
			var elbl: String = ("บอส %dm" % dist_m) if edge_is_boss else ("%dm" % dist_m)
			var efs: int = int(round(12.0 * _font_scale))
			var etw: float = _cached_str_width(font, elbl, efs)
			Overlay._draw_fast_text(ci, font, pin_p - dir_e * 24.0 + Vector2(-etw * 0.5, 4.0), elbl, efs, ecol.lightened(0.25), 2, fast_txt_u)

	# 7. 1:1 PvP / RO Plump High-Contrast Damage & Heal Numbers + RO Crit Starburst + Gold Coin + Batched Pop Scaling!
	var dn_total: int = sim.damage_numbers.size() if PerfProfile.damage_text_enabled else 0
	var max_dn_vis: int = (10 if pvp_mode >= 2 else 14) if mob_lite else 30
	var dn_start: int = maxi(0, dn_total - max_dn_vis)
	for di in range(dn_start, dn_total):
		var dn: Dictionary = sim.damage_numbers[di]
		var life_f: float = float(dn.get("life", 0.5))
		var max_l: float = maxf(0.1, float(dn.get("max_life", 0.62)))
		var prog: float = clampf(1.0 - life_f / max_l, 0.0, 1.0)
		var dn_p2: Vector2 = dn.get("pos", hp_ctr) as Vector2
		var dp: Vector3 = _w3(dn_p2, 1.15)
		if cam.is_position_behind(dp):
			continue
		var base_sp: Vector2 = cam.unproject_position(dp)
		var kind_s: String = str(dn.get("kind", "crit" if bool(dn.get("is_crit", false)) else "normal"))
		var is_exec_n: bool = (kind_s == "execute")
		var is_cnt_n: bool = (kind_s == "counter")
		var is_brk_n: bool = (kind_s == "break")
		var is_crit_n: bool = (kind_s == "crit") or is_exec_n or is_cnt_n
		var is_sub_n: bool = (kind_s == "multi_sub")
		var is_total_n: bool = (kind_s == "total")
		var is_heal_n: bool = (kind_s == "heal")
		var is_gold_n: bool = (kind_s == "gold")
		var is_exp_n: bool = (kind_s == "exp")
		var is_taken_n: bool = (kind_s == "taken" or kind_s == "enemy_hit" or kind_s == "player_hurt")
		var is_miss_n: bool = (kind_s == "miss")
		var is_pvp_rem: bool = (kind_s == "pvp_remote")
		var is_ally_n: bool = (kind_s == "ally" or is_pvp_rem) or bool(dn.get("small", false))
		var stack_i: int = maxi(1, int(dn.get("stack_idx", 1)))
		var txt: String = str(dn.get("text", dn.get("txt", "")))
		var is_thai_msg: bool = (not is_exp_n) and txt.length() > 7 and not is_gold_n and not is_total_n and not is_brk_n

		var arc_side: float = float(dn.get("arc_side", 1.0 if (di % 2 == 0) else -1.0))
		var arc_spread: float = float(dn.get("arc_spread", 36.0))
		var arc_h: float = float(dn.get("arc_height", 64.0 if is_total_n else (28.0 if is_sub_n else (76.0 if is_brk_n else (60.0 if is_crit_n else (42.0 if (is_heal_n or is_gold_n or is_miss_n) else 46.0))))))
		var off_x: float = 0.0
		var off_y: float = 0.0
		if is_exp_n:
			off_x = 0.0
			off_y = -22.0 - 34.0 * prog
		elif is_sub_n:
			off_x = arc_side * (16.0 + arc_spread * prog)
			off_y = -14.0 - 26.0 * prog
		elif is_total_n:
			var rise_t: float = 1.0 - pow(1.0 - prog, 2.2)
			off_x = 0.0
			off_y = -(60.0 + float(mini(stack_i - 1, 3)) * 10.0) - 26.0 * rise_t
		elif is_thai_msg:
			off_x = arc_side * (8.0 + prog * 12.0)
			off_y = -34.0 - 44.0 * prog
		else:
			off_x = (arc_spread * prog * 0.45) if (is_heal_n or is_gold_n) else (arc_side * (18.0 + arc_spread * prog))
			off_y = -arc_h * (1.0 - pow(1.0 - prog, 2.2)) if (is_heal_n or is_gold_n or is_miss_n) else (-arc_h * sin(prog * PI * 0.86) + 18.0 * prog * prog)
		var sp: Vector2 = base_sp + Vector2(off_x, off_y)

		var pop_sc: float = _font_scale
		if is_total_n:
			var pt_f: float = float(dn.get("pump_t", 0.0))
			var pm_f: float = maxf(0.01, float(dn.get("pump_max", 0.22)))
			if pt_f > 0.0:
				pop_sc *= 1.0 + (0.14 + float(mini(stack_i, 3)) * 0.03) * sin(clampf(pt_f / pm_f, 0.0, 1.0) * PI * 0.65)
		elif not is_exp_n and prog < 0.16:
			pop_sc *= 1.0 + (0.20 if is_crit_n else 0.12) * (1.0 - (prog / 0.16))
		if is_heal_n:
			pop_sc *= 0.80
		elif is_pvp_rem:
			pop_sc *= 0.70

		# Crisp, uncluttered combat numbers (14px EXP, 16px Thai notices, 20/25/32px punchy numbers that NEVER bury enemy animations!)
		var use_f: Font = font if (is_exp_n or is_thai_msg) else dmg_font
		var fs: int = 14 if is_exp_n else (16 if is_thai_msg else (32 if (is_crit_n or is_total_n or is_brk_n) else (20 if (is_sub_n or is_ally_n or is_heal_n or is_gold_n) else 25)))
		var al: float = (0.94 if prog <= 0.38 else clampf((1.0 - (prog - 0.38) / 0.62) * 0.94, 0.0, 1.0)) if is_sub_n else (1.0 if prog <= 0.72 else clampf(1.0 - (prog - 0.72) / 0.28, 0.0, 1.0))
		if is_pvp_rem:
			al *= 0.62
		var tsz_w: float = _cached_str_width(use_f, txt, fs)
		var tsz := Vector2(tsz_w, float(fs) * 1.15)
		var local_draw_p := Vector2(-tsz.x * 0.5 + (9.0 if is_gold_n else 0.0), tsz.y * 0.35)

		if is_crit_n and not is_exp_n and not is_thai_msg and not is_pvp_rem and not (mob_lite and (dn_total - dn_start) > 6):
			var burst_rx: float = maxf(tsz.x * 0.52 + (14.0 if is_exec_n else 11.0), 36.0 if is_exec_n else 32.0) * _font_scale
			var burst_ry: float = maxf(float(fs) * 0.70, 26.0 if is_exec_n else 22.0) * _font_scale
			Overlay._draw_ro_crit_starburst(ci, sp, burst_rx, burst_ry, al)
			if not mob_lite and (is_exec_n or is_cnt_n):
				var fl_col_c: Color = Color(1.0, 0.42, 0.16) if is_exec_n else Color(0.36, 0.96, 1.0)
				AnimeVfx.draw_anime_star4(ci, sp, burst_rx * 0.92, burst_ry * 0.72, fl_col_c, al * 0.85, prog * 0.6)
		elif is_gold_n:
			var coin_c := Vector2(sp.x + local_draw_p.x * _font_scale - 13.0, sp.y - 1.0)
			ci.draw_circle(coin_c + Vector2(0.0, 2.0), 8.2, Color(0.0, 0.0, 0.0, al * 0.45))
			ci.draw_circle(coin_c, 8.2, Color(0.06, 0.04, 0.02, al * 0.96))
			ci.draw_circle(coin_c, 6.4, Color(1.0, 0.84, 0.16, al))
			ci.draw_circle(coin_c + Vector2(-1.6, -1.6), 2.4, Color(1.0, 0.99, 0.82, al * 0.95))

		var c: Color = dn.get("col", Color.WHITE) as Color
		if is_exp_n:
			c = Color(1.00, 0.90, 0.48)
		elif not is_thai_msg:
			if is_heal_n: c = Color(0.24, 1.00, 0.50)
			elif is_gold_n: c = Color(1.0, 0.90, 0.22)
			elif is_total_n: c = Color(1.0, 0.96, 0.14)
			elif is_sub_n: c = Color(1.0, 1.0, 1.0)
			elif is_exec_n: c = Color(1.0, 0.86, 0.24)
			elif is_cnt_n: c = Color(0.76, 1.0, 1.0)
			elif is_brk_n: c = Color(1.0, 0.88, 0.22)
			elif is_crit_n: c = Color(1.0, 0.95, 0.36)
			elif is_taken_n: c = Color(1.0, 0.24, 0.20)
			elif is_miss_n: c = Color.WHITE
			if is_pvp_rem:
				c = c.lerp(Color(1.00, 0.66, 0.62), 0.38)
		c.a = al
		var out_w: int = 2 if (is_exp_n or is_thai_msg) else (4 if is_heal_n else (5 if not is_crit_n else 6))
		if absf(pop_sc - 1.0) < 0.04:
			if not fast_txt_u and not is_thai_msg and not is_exp_n:
				ci.draw_string_outline(use_f, sp + local_draw_p + Vector2(0.0, 3.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, out_w, Color(0.0, 0.0, 0.0, al * 0.45))
			Overlay._draw_fast_text(ci, use_f, sp + local_draw_p, txt, fs, c, out_w, fast_txt_u)
		else:
			ci.draw_set_transform(sp, 0.0, Vector2(pop_sc, pop_sc))
			if not fast_txt_u and not is_thai_msg and not is_exp_n:
				ci.draw_string_outline(use_f, local_draw_p + Vector2(0.0, 3.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, out_w, Color(0.0, 0.0, 0.0, al * 0.45))
			Overlay._draw_fast_text(ci, use_f, local_draw_p, txt, fs, c, out_w, fast_txt_u)
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 8. Topmost Local Hero Under-Foot RoV HP + Shield + Mech Bar + Flashing READY! + Emerald Crown Pointer (`▼`) + Heal Surge & Arcs!
	_draw_world_heal_arcs(ci, cam, dt_fx)
	if bool(sim.hero.get("alive", true)):
		var hfx: Dictionary = _track_hp_fx("hero", sim.hero, dt_fx, healer_srcs)
		if float(hfx["pillar_t"]) > 0.01:
			_draw_world_heal_surge(ci, cam, sim.hero, float(hfx["pillar_t"]))
		var foot_p3: Vector3 = _w3(hp_ctr, 0.05)
		var head_p3: Vector3 = _w3(hp_ctr, 1.72 if in_mech_h else 1.48)
		if not cam.is_position_behind(foot_p3):
			var foot_sp: Vector2 = cam.unproject_position(foot_p3)
			var head_sp: Vector2 = cam.unproject_position(head_p3) if not cam.is_position_behind(head_p3) else (foot_sp + Vector2(0.0, -56.0))
			var hbw: float = 70.0 if in_mech_h else 62.0
			var hbh: float = 7.5
			var hbx: float = foot_sp.x - hbw * 0.5 + 5.0
			var hby: float = foot_sp.y + 10.0
			Overlay._draw_class_emblem_badge(ci, Vector2(hbx - 10.5, hby + (hbh + 4.5) * 0.5), str(sim.hero.get("weapon_id", "steam_rifle")), 7.5)
			ci.draw_rect(Rect2(hbx - 2.0, hby - 2.0, hbw + 4.0, hbh + 9.0), Color(0.96, 0.82, 0.42, 0.94), false, 1.5)
			Overlay._draw_rov_hp_shield_bar(
				ci, Rect2(hbx, hby, hbw, hbh),
				float(sim.hero.get("hp", 1)), float(sim.hero.get("max_hp", 1)), float(sim.hero.get("shield", 0.0)),
				Color(0.24, 0.96, 0.48), 4, clampf(float(hfx["heal_flash_t"]) / 0.42, 0.0, 1.0), float(hfx["heal_from_hp"])
			)
			var hmy: float = hby + hbh + 1.0
			ci.draw_rect(Rect2(hbx - 1.0, hmy - 1.0, hbw + 2.0, 5.5), Color(0.04, 0.05, 0.09, 0.94))
			if in_mech_h:
				var h_mmax: float = maxf(1.0, float(sim.hero.get("mech_max_t", MechReg.MECH_PVP_DURATION_SEC if pvp_mode > 0 else MechReg.MECH_DURATION_SEC)))
				var ma_h: float = float(sim.hero.get("mech_active_t", 0.0))
				var mr_h: float = clampf(ma_h / h_mmax, 0.0, 1.0)
				var h_mdef: Dictionary = MechReg.get_mech(str(sim.hero.get("mech_id", "plasma_trooper")))
				var mcol_h: Color = h_mdef.get("aura_col", Color(0.30, 0.94, 1.00)) as Color
				if ma_h < 3.0:
					mcol_h = mcol_h.lerp(Color(1.0, 0.30, 0.18), 0.5 + 0.5 * sin(_time_acc * 18.0))
				ci.draw_rect(Rect2(hbx, hmy, hbw * mr_h, 3.5), mcol_h)
				var h_msh_m: float = float(sim.hero.get("mech_shield_max", 0.0))
				var h_msh: float = float(sim.hero.get("mech_shield", 0.0))
				if h_msh_m > 0.5 and h_msh > 0.0:
					var hms_y: float = hmy + 5.2
					ci.draw_rect(Rect2(hbx - 1.0, hms_y - 1.0, hbw + 2.0, 5.2), Color(0.04, 0.06, 0.11, 0.95))
					ci.draw_rect(Rect2(hbx, hms_y, hbw * clampf(h_msh / h_msh_m, 0.0, 1.0), 3.4), Color(0.46, 0.96, 1.00))
			else:
				var mg_h: float = clampf(float(sim.hero.get("mech_gauge", 0.0)) / 100.0, 0.0, 1.0)
				var gc_h: Color = Color(1.0, 0.82 + 0.18 * sin(_time_acc * 10.0), 0.22) if mg_h >= 0.999 else Color(0.28, 0.84, 1.00)
				if mg_h > 0.01:
					ci.draw_rect(Rect2(hbx, hmy, hbw * mg_h, 3.5), gc_h)
				if mg_h >= 0.999:
					var rw: float = 0.5 + 0.5 * sin(_time_acc * 11.5)
					var rdy_fs: int = 20
					var rdy_sc: float = (1.0 + 0.10 * rw) * _font_scale
					var rdy_txt: String = "READY!"
					var rdy_w: float = _cached_str_width(dmg_font, rdy_txt, rdy_fs)
					var rdy_col: Color = Color(1.0, 0.82, 0.16).lerp(Color(1.0, 1.0, 0.95), rw)
					rdy_col.a = 0.84 + 0.16 * rw
					ci.draw_set_transform(Vector2(foot_sp.x, hmy + 18.0), 0.0, Vector2(rdy_sc, rdy_sc))
					Overlay._draw_fast_text(ci, dmg_font, Vector2(-rdy_w * 0.5, float(rdy_fs) * 0.34), rdy_txt, rdy_fs, rdy_col, 6, fast_txt_u)
					ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			# PvP Self Crown Pointer (`▼`) + Nameplate (hidden in PvE to eliminate center-screen clutter around the Hero!)
			if pvp_mode > 0:
				var tip := Vector2(head_sp.x, head_sp.y - 16.0 + sin(_time_acc * 5.2) * 2.8)
				ci.draw_colored_polygon(PackedVector2Array([tip + Vector2(0.0, 3.5), tip + Vector2(-14.0, -14.0), tip + Vector2(0.0, -9.5), tip + Vector2(14.0, -14.0)]), Color(0.02, 0.05, 0.03, 0.96))
				ci.draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-11.0, -11.5), tip + Vector2(0.0, -7.5), tip + Vector2(11.0, -11.5)]), Color(0.16, 1.00, 0.44, 1.00))
				ci.draw_colored_polygon(PackedVector2Array([tip + Vector2(0.0, -2.5), tip + Vector2(-5.8, -9.0), tip + Vector2(0.0, -6.8), tip + Vector2(5.8, -9.0)]), Color(0.86, 1.00, 0.90, 0.98))
				var h_nm: String = str(sim.hero.get("name_th", "คุณ"))
				var fs_hn: int = int(round(13.0 * _font_scale))
				var tw_hn: float = _cached_str_width(font, h_nm, fs_hn)
				Overlay._draw_fast_text(ci, font, Vector2(head_sp.x - tw_hn * 0.5, head_sp.y - 2.0), h_nm, fs_hn, Color(0.82, 1.00, 0.88), 3, fast_txt_u)

	# 9. Radiant Pure-White "LEVEL UP" Overhead Banner above Hero!
	var has_lu_banner: bool = (sim.roulette != null and float(sim.roulette.levelup_pillar_t) > 0.01 and bool(sim.hero.get("alive", true)))
	if has_lu_banner:
		var lu_t: float = float(sim.roulette.levelup_pillar_t)
		var lu_prog: float = clampf(1.0 - (lu_t / maxf(0.1, float(sim.roulette.LEVELUP_PILLAR_SEC))), 0.0, 1.0)
		var lu_a: float = clampf(lu_prog / 0.09, 0.0, 1.0) if lu_prog < 0.09 else (1.0 if lu_prog < 0.68 else clampf(1.0 - (lu_prog - 0.68) / 0.32, 0.0, 1.0))
		var lu_p3: Vector3 = _w3(hp_ctr, (2.25 if in_mech_h else 1.75) + minf(lu_prog * 0.60, 0.38))
		if lu_a > 0.02 and not cam.is_position_behind(lu_p3):
			var lu_sp: Vector2 = cam.unproject_position(lu_p3) + Vector2(0.0, -22.0)
			var lu_fs: int = 28
			var lu_sc: float = (1.0 + clampf(1.0 - lu_prog / 0.14, 0.0, 1.0) * 0.20) * _font_scale
			var lu_txt: String = "LEVEL UP"
			var lu_sz: Vector2 = dmg_font.get_string_size(lu_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, lu_fs)
			var half_w: float = (lu_sz.x * 0.58 + 12.0) * _font_scale
			ci.draw_line(Vector2(lu_sp.x - half_w, lu_sp.y - 2.0), Vector2(lu_sp.x + half_w, lu_sp.y - 2.0), Color(0.92, 0.97, 1.0, lu_a * 0.24), 18.0, true)
			ci.draw_line(Vector2(lu_sp.x - half_w * 0.82, lu_sp.y - 2.0), Vector2(lu_sp.x + half_w * 0.82, lu_sp.y - 2.0), Color(1.0, 1.0, 1.0, lu_a * 0.34), 7.0, true)
			var twk_lu: float = 0.82 + 0.18 * sin(_time_acc * 14.0)
			for sgn_lu in [-1.0, 1.0]:
				var sc_lu := Vector2(lu_sp.x + sgn_lu * (lu_sz.x * 0.5 * _font_scale + 15.0), lu_sp.y - 4.0)
				var sr_lu: float = 6.5 * twk_lu
				ci.draw_line(sc_lu + Vector2(-sr_lu, 0.0), sc_lu + Vector2(sr_lu, 0.0), Color(1.0, 1.0, 1.0, lu_a * 0.95), 2.2, true)
				ci.draw_line(sc_lu + Vector2(0.0, -sr_lu * 1.25), sc_lu + Vector2(0.0, sr_lu * 1.25), Color(1.0, 1.0, 1.0, lu_a * 0.95), 2.2, true)
				ci.draw_circle(sc_lu, 2.2, Color(1.0, 1.0, 1.0, lu_a))
			ci.draw_set_transform(lu_sp, 0.0, Vector2(lu_sc, lu_sc))
			Overlay._draw_fast_text(ci, dmg_font, Vector2(-lu_sz.x * 0.5, lu_sz.y * 0.32), lu_txt, lu_fs, Color(1.0, 1.0, 1.0, lu_a), 8, fast_txt_u)
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 10. Slanted 6-Branch Color-Coded Overhead Skill Name Shouts (ALWAYS capped in 5v5/20v20+ wars on ALL devices!)
	var shout_units: Array[Dictionary] = [sim.hero]
	if pvp_mode == 1:
		for ms_pvp in sim.monsters:
			if bool(ms_pvp.get("is_player_fighter", false)):
				shout_units.append(ms_pvp)
	elif pvp_mode >= 2:
		# In 5v5/20v20+, show ONLY Hero shout + up to 2 closest active enemies within 8.5m -> ZERO text-wall chaos!
		var enemy_shouts_added: int = 0
		for ms_pvp in sim.monsters:
			if bool(ms_pvp.get("is_player_fighter", false)) and bool(ms_pvp.get("alive", false)) and hp_ctr.distance_squared_to(ms_pvp["pos"] as Vector2) <= 72.25:
				shout_units.append(ms_pvp)
				enemy_shouts_added += 1
				if enemy_shouts_added >= 2:
					break
	for su in shout_units:
		if not bool(su.get("alive", false)):
			continue
		if hp_ctr.distance_squared_to(su["pos"] as Vector2) > aoi_r2:
			continue
		var su_is_enemy_pvp: bool = bool(su.get("is_player_fighter", false)) and str(su.get("team", "")) != "ally"
		if su_is_enemy_pvp and float(su.get("buff_vanish_t", 0.0)) > 0.02:
			continue
		var sh_t: float = float(su.get("skill_shout_t", 0.0))
		var sh_txt: String = str(su.get("skill_shout_txt", ""))
		var sh_max: float = maxf(0.1, float(su.get("skill_shout_max", 1.35)))
		var su_is_hero: bool = (int(su.get("uid", -1)) == 0)
		if (sh_t <= 0.02 or sh_txt.is_empty()) and (not su_is_hero):
			sh_t = float(su.get("skill_bar_t", 0.0))
			sh_txt = str(su.get("skill_bar_txt", ""))
			sh_max = maxf(0.1, float(su.get("skill_bar_max", 0.85)))
		if sh_t <= 0.02 or sh_txt.is_empty():
			continue
		var sh_p: float = clampf(1.0 - (sh_t / sh_max), 0.0, 1.0)
		var sh_a: float = clampf(sh_p / 0.09, 0.0, 1.0) if sh_p < 0.09 else (1.0 if sh_p < 0.70 else clampf(1.0 - (sh_p - 0.70) / 0.30, 0.0, 1.0))
		if sh_a <= 0.02:
			continue
		var su_mech: bool = float(su.get("mech_active_t", 0.0)) > 0.0
		var sh_p3: Vector3 = _w3(su["pos"] as Vector2, (1.58 if su_mech else 1.24) + minf(sh_p * 0.10, 0.06))
		if cam.is_position_behind(sh_p3):
			continue
		var sh_sp: Vector2 = cam.unproject_position(sh_p3) + Vector2(0.0, 2.0 if (su_is_hero and has_lu_banner) else -6.0)
		if (not su_is_hero) and (not mob_lite) and pvp_mode <= 1 and sh_p < 0.36:
			var gu: float = sh_p / 0.36
			var gp3: Vector3 = _w3(su["pos"] as Vector2, 0.85)
			if not cam.is_position_behind(gp3):
				var gl_c: Color = Color(1.0, 0.42, 0.36) if su_is_enemy_pvp else Color(0.60, 0.96, 1.0)
				AnimeVfx.draw_anime_star4(ci, cam.unproject_position(gp3), 24.0 * (1.0 - gu * 0.5), 24.0 * (1.0 - gu * 0.5), gl_c, (1.0 - gu) * 0.92, gu * 1.1)
		var sh_fs: int = 22 if su_is_hero else 16
		var sh_sc: float = (1.0 + clampf(1.0 - sh_p / 0.12, 0.0, 1.0) * 0.16) * _font_scale
		var sh_sz := Vector2(_cached_str_width(sk_font, sh_txt, sh_fs), float(sh_fs) * 1.15)
		var sh_base: Color = Overlay._get_skill_branch_color(sh_txt, su_mech)
		if absf(sh_sc - 1.0) < 0.04:
			Overlay._draw_fast_text(ci, sk_font, sh_sp + Vector2(-sh_sz.x * 0.5, sh_sz.y * 0.30), sh_txt, sh_fs, Color(sh_base.r, sh_base.g, sh_base.b, sh_a), 5, fast_txt_u)
		else:
			ci.draw_set_transform(sh_sp, 0.0, Vector2(sh_sc, sh_sc))
			Overlay._draw_fast_text(ci, sk_font, Vector2(-sh_sz.x * 0.5, sh_sz.y * 0.30), sh_txt, sh_fs, Color(sh_base.r, sh_base.g, sh_base.b, sh_a), 5, fast_txt_u)
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 11. Top-Center Multi-Kill Streak Banner (`DOUBLE KILL!`, `TRIPLE KILL!`, `MASSACRE!`)
	var vp_sz_h: Vector2 = ci.get_viewport_rect().size
	if float(sim.multi_kill_banner_t) > 0.02 and not str(sim.multi_kill_banner_txt).is_empty():
		var mkt: float = float(sim.multi_kill_banner_t)
		var mk_p: float = clampf(1.0 - mkt / 1.95, 0.0, 1.0)
		var mk_a: float = clampf(mk_p / 0.09, 0.0, 1.0) if mk_p < 0.09 else (1.0 if mk_p < 0.72 else clampf(1.0 - (mk_p - 0.72) / 0.28, 0.0, 1.0))
		var mk_fs: int = 28
		var mk_sc: float = (1.0 + clampf(1.0 - mk_p / 0.14, 0.0, 1.0) * 0.22) * _font_scale
		var mk_txt: String = str(sim.multi_kill_banner_txt)
		var mk_sz: Vector2 = dmg_font.get_string_size(mk_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, mk_fs)
		var kb_vis: bool = (not _kill_banner_refs.is_empty()) and _kill_banner_refs.has("root") and (_kill_banner_refs["root"] as Control).visible
		var mk_c := Vector2(vp_sz_h.x * 0.5, 180.0 if kb_vis else 138.0)
		var mk_col: Color = sim.multi_kill_banner_col as Color
		var mk_hw: float = (mk_sz.x * 0.56 + 18.0) * _font_scale
		ci.draw_line(Vector2(mk_c.x - mk_hw, mk_c.y - 4.0), Vector2(mk_c.x + mk_hw, mk_c.y - 4.0), Color(mk_col.r, mk_col.g, mk_col.b, 0.28 * mk_a), 20.0, true)
		ci.draw_set_transform(mk_c, 0.0, Vector2(mk_sc, mk_sc))
		Overlay._draw_fast_text(ci, dmg_font, Vector2(-mk_sz.x * 0.5, mk_sz.y * 0.28), mk_txt, mk_fs, Color(mk_col.r, mk_col.g, mk_col.b, mk_a), 8, fast_txt_u)
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 12. Outer-7% Peripheral Screen-Edge Vignette (Hit Red Flash + Low-HP <25% Heartbeat + Heal Emerald-Gold Breath!)
	Overlay._draw_peripheral_screen_vignette(ci, vp_sz_h, sim.hero, _time_acc, dt_fx)

	# Restore AnimeVfx static coordinate overrides so Main Arena / PvP remain 100% untouched!
	AnimeVfx.surface_y_sampler = prev_vfx_sampler
	AnimeVfx.sim_offset_override = prev_vfx_offset
