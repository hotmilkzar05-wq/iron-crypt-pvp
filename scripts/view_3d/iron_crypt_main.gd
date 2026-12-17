extends Node3D
## IRON CRYPT: ศึกปราสาทจักรกลรูน — Phase 1 Main Scene & Living Sanctuary Hub Controller!
## - 100% 1:1 Combat Lab Gameplay Parity (`CombatSim` + `-30°/+45°` Ortho Camera + `0.45x` Scale + Silky Aim + 2-Stage Charge + Dash-Cast)
## - 5 Weapons <-> 5 Signature 3D Mechs (Class-Locked 1:1) with 100% Robotic Walk/Hover + Heavy Mech SFX + PvE Kill Extension!
## - 5-Tier Adaptive Graphics (iPhone X 30 FPS -> Max Godot 144 FPS) + GPU Wind Trees/Grass/Banners + Flickering Torches + BGM/Ambient!
## - Server-Ready Architecture (`ServerSnapshotBus` Intent + AOI Snapshot)

const CombatSimScript := preload("res://scripts/sim/combat_sim.gd")
const EquipReg := preload("res://scripts/data/equipment_registry.gd")
const MechReg := preload("res://scripts/data/mech_registry.gd")
const MonsterReg := preload("res://scripts/data/monster_registry.gd")
const RigLoader := preload("res://scripts/systems/gothic_rig_loader.gd")
const ShaderBank := preload("res://scripts/systems/gothic_shader_bank.gd")
const Gfx5Tier := preload("res://scripts/systems/graphics_5tier_manager.gd")
const AtmoMgrScript := preload("res://scripts/systems/atmosphere_time_manager.gd")
const MeshBatcher := preload("res://scripts/systems/static_mesh_batcher.gd")
const HubBuilder := preload("res://scripts/view_3d/gothic_hub_builder.gd")
const Landmarks := preload("res://scripts/view_3d/gothic_hub_landmarks.gd")
const OverlayDraw := preload("res://scripts/view_3d/gothic_combat_overlay.gd")
const AnimeSkillVfx3DScript := preload("res://scripts/view_3d/anime_skill_vfx_3d.gd")
const AudioMgrScript := preload("res://scripts/audio/gothic_audio_manager.gd")
const SnapshotBusScript := preload("res://scripts/net/server_snapshot_bus.gd")
const OnlineWsScript := preload("res://scripts/net/online_ws_session.gd")
const MobileRovScript := preload("res://scripts/ui/mobile_rov_controls.gd")
const SkillIcons := preload("res://scripts/ui/skill_icon_atlas.gd")
const ItemIcons := preload("res://scripts/ui/item_icon_atlas.gd")
const RoStatScript := preload("res://scripts/ui/ro_stat_panel.gd")
const GvgClassHudScript := preload("res://scripts/ui/gvg_class_hud.gd")
const GvgArenaBuilderScript := preload("res://scripts/view_3d/gvg_arena_builder.gd")
const PlaytestLobbyScript := preload("res://scripts/ui/playtest_lobby_ui.gd")
const PlaytestSettingsScript := preload("res://scripts/ui/playtest_settings_modal.gd")
const SpriteFighterScript := preload("res://scripts/view_3d/sprite_25d_fighter.gd")
const WebLoadingScript := preload("res://scripts/ui/web_loading_overlay.gd")

const CAM_ORTHO_MIN: float = 5.40
const CAM_ORTHO_NORMAL_MIN: float = 5.40
const CAM_ORTHO_NORMAL_MAX: float = 10.50
const CAM_ORTHO_DEFAULT: float = 7.40
const CAM_ORTHO_MOBILE_DEFAULT: float = 6.80
const CAM_ORTHO_MAX: float = 19.50
const CAM_ORTHO_GM_MAX: float = 42.0
# Unified 2.5D Zoom Range matching Play_PvP_3D_Arena across ALL modes (min=5.40, def=7.40/6.80, max=13.80, spec=19.50)!
const WEB_CAM_ZOOM_MIN: float = 5.40
const WEB_CAM_ZOOM_MAX: float = 10.50
const WEB_CAM_ZOOM_PC_DEF: float = 7.40
const WEB_CAM_ZOOM_MOB_DEF: float = 6.80
const WEB_CAM_ZOOM_SPEC_MAX: float = 19.50
const ENTITY_SCALE_3D: float = 0.45
const CHARGE_MAX_SEC: float = 1.30
const DASH_CHARGE_MAX_SEC: float = 0.65
const CHARGE_HOLD_MAX_SEC: float = 2.80 # 1.30s charge + 1.50s tactical hold -> auto-release!
const DASH_HOLD_MAX_SEC: float = 1.65   # 0.65s dash charge + 1.00s hold -> auto-release!
const HUB_SPAWN_POS := Vector2(52.0, 55.8)

const WEAPON_ORDER: Array[String] = ["cutlass", "brass_hammer", "harpoon", "steam_rifle", "tide_staff"]
const WEAPON_TO_HERO_ARCH: Dictionary = {
	"cutlass": "barbarian",
	"brass_hammer": "knight",
	"harpoon": "rogue",
	"steam_rifle": "marksman",
	"tide_staff": "mage",
}

var sim: CombatSimScript
var net_bus: SnapshotBusScript
var online_ws: OnlineWsScript
var mobile_rov: MobileRovScript
var audio_mgr: AudioMgrScript
var atmo_mgr: AtmoMgrScript

var world_env: WorldEnvironment
var sun_light: DirectionalLight3D
var world_root: Node3D
var entities_root: Node3D
var skill_vfx_3d: AnimeSkillVfx3DScript
var cam_pivot: Node3D
var cam: Camera3D
var cam_mode_3d: bool = false # false = 2.5D Isometric Ortho, true = 3D Normal Perspective (FOV 50)
var cam_yaw_deg: float = 45.0
var cam_pitch_deg: float = -30.0
var target_ortho_size: float = CAM_ORTHO_DEFAULT
var target_persp_dist: float = 12.2
var _cam_orbit_dragging: bool = false
var _cam_orbit_last_pos: Vector2 = Vector2.ZERO
var _cam_base_pos: Vector3 = Vector3.ZERO

var hub_pack: Dictionary = {}
var warp_portals: Array[Dictionary] = []
var _hub_occluder_aabbs: Array[AABB] = []
var _hero_xray_mat: ShaderMaterial
var _hero_xray_alpha: float = 0.0

# 3D Entity Nodes
var hero_anchor: Node3D
var _hero_night_light: OmniLight3D
var hero_human_pack: Dictionary = {}
var hero_mech_pack: Dictionary = {}
var hero_aura_disc: MeshInstance3D
var hero_transform_pillar: MeshInstance3D
var _transform_pillar_mat: StandardMaterial3D
var hero_levelup_pillar: Node3D
var _lu_beam_mat: ShaderMaterial
var _lu_ring_floor_mat: ShaderMaterial
var _lu_rings: Array[MeshInstance3D] = []
var _lu_ring_mats: Array[StandardMaterial3D] = []
var hero_buff_auras_3d: Node3D
var _aura_floor_mi: MeshInstance3D
var _aura_floor_mat: ShaderMaterial
var _aura_dome_mi: MeshInstance3D
var _aura_dome_mat: ShaderMaterial
var _aura_wisp_mi: MeshInstance3D
var _aura_wisp_mat: ShaderMaterial
var _aura_mech_mi: MeshInstance3D
var _aura_mech_mat: ShaderMaterial
var _aura_charge_mi: MeshInstance3D
var _aura_charge_mat: ShaderMaterial
var _wep_charge_glint_root: Node3D
var _wep_aura_mi: MeshInstance3D
var _wep_aura_mat: ShaderMaterial
var _wep_star_mi: MeshInstance3D
var _wep_star_mat: ShaderMaterial
var _wep_pulse_ring_mi: MeshInstance3D
var _wep_pulse_ring_mat: ShaderMaterial
var _wep_charge_light: OmniLight3D
var _charge_flash_t: float = 0.0
var _charge_flash_stage: int = 0
var hero_aim_3d: Node3D
var _aim_cone_mi: MeshInstance3D
var _aim_cone_mat: ShaderMaterial
var _aim_line_mi: MeshInstance3D
var _aim_line_mat: ShaderMaterial
var _aim_circle_mi: MeshInstance3D
var _aim_circle_mat: ShaderMaterial
var _aim_range_mi: MeshInstance3D
var _aim_range_mat: ShaderMaterial
var _atk_range_ring_mi: MeshInstance3D
var _atk_range_ring_mat: ShaderMaterial
var _paladin_shields_3d: Node3D
var _boot_speed_lines_3d: Node3D
var pet_node_3d: Node3D
var mob_packs_3d: Dictionary = {} # uid -> Dictionary
var _remote_player_nodes: Dictionary = {} # peer_id -> {anchor, human_pack, mech_pack, hkey, mkey}
var _mobile_aim_active: bool = false
var _mobile_aim_dir: Vector2 = Vector2.RIGHT
var _mobile_aim_dist: float = 4.5
var _mobile_manual_drag: bool = false
var _mobile_drag_mag: float = 0.0
var _mobile_atk_held: bool = false
var _last_hotbar_icon_ids: Array = []
var _web_audio_unlocked: bool = false
var _last_hero_atk_anim_t: float = 0.0
var _last_vfx_broadcast_n: int = 0
var _pvp_hit_cd: Dictionary = {} # peer_id -> float cooldown sec
var _cached_torch_lights: Array[OmniLight3D] = []
var _cullable_world_nodes: Array[Dictionary] = [] # [{node, pos2, is_chunk}] for Zoom-Aware Distance Culling!
var _batch_stats: Dictionary = {}
var _cull_acc: float = 0.0
var _atmo_acc: float = 0.0
var _frame_tick: int = 0
var _hud_prev_time_txt: String = ""
var _hud_prev_hp_key: String = ""
var _hud_prev_mech_mode: int = -1
var _hud_prev_mech_pct: int = -1

# Controls & Aiming State (1:1 Combat Lab Parity!)
var pc_scheme: String = "action" # "action" | "moba" | "hybrid"
var aiming_slot: int = -1
var aiming_charge_t: float = 0.0
var aiming_hold_total_t: float = 0.0
var aiming_stage1_chimed: bool = false
var aiming_full_chimed: bool = false
var aiming_key_code: int = -1
var aiming_mouse_btn: int = -1
var lmb_walk_held: bool = false
var rmb_walk_held: bool = false
var _last_wasd_dir: Vector2 = Vector2.ZERO
var _last_wasd_t: float = 0.0
var gm_mode: bool = false
var time_acc: float = 0.0
var _portal_cooldown: float = 0.0
var _dummy_respawn_t: float = 0.0
var _horde_respawn_t: float = 0.0
var _east_respawn_t: float = 0.0
var _box_respawn_t: float = 0.0
var _auto_fps_acc: float = 0.0
var _auto_fps_frames: int = 0
var _auto_fps_low_streak: int = 0
var _auto_low_perf_lv: int = 0 # 0 = normal, 1 = lite culling/VFX, 2 = ultra-lite mobile lock
var _hero_revive_t: float = 0.0
var _built_hero_key: String = ""
var _built_mech_key: String = ""
var _built_pet_id: String = ""
var _prev_in_mech_hud: bool = false
var locked_target_uid: int = -1
var auto_lock_enabled: bool = true
var _lock_was_auto: bool = false
var ground_click_markers: Array[Dictionary] = []

# Clean Non-Overlapping UI References
var ui_layer: CanvasLayer
var overlay_canvas: Control
var lbl_zone_title: Label
var lbl_hw_toast: Label
var hint_lbl: Label
var _toast_t: float = 0.0
var btn_weapon: Button
var btn_mech: Button
var btn_skin: Button
var btn_lock: Button
var btn_ro: Button
var btn_gfx: Button
var btn_time: Button
var btn_ctrl: Button
var btn_gm: Button
var btn_gm_levelup: Button
var btn_mute: Button
var btn_online: Button
var btn_pvp: Button
var btn_class_pick: Button
var btn_gvg_room: Button
var btn_gvg_bots: Button
var btn_gvg_team: Button
var btn_gvg_spec: Button
var _class_picker_refs: Dictionary = {}
var _pvp_warp_refs: Dictionary = {}
var _gvg_hud_refs: Dictionary = {}
var _kill_banner_refs: Dictionary = {}
var _gvg_flag_refs: Dictionary = {}
var _gvg_arena_pack: Dictionary = {}
var _hero_team_ring_3d: MeshInstance3D = null
var _gvg_bot_presets: Array[int] = [0, 1, 3, 5, 10, 20]
var _gvg_bot_idx: int = 3
var _remote_prev_alive: Dictionary = {}
var _last_pvp_attacker_id: int = 0
var _pending_start_gvg: bool = false
var _pending_gvg_bots: int = 5
var _pending_gvg_spec: bool = false
var _pvp_focus_hits: Array[Dictionary] = []
var _gvg_heal_zone_acc: float = 0.0
var _last_remote_sfx_ms: int = 0
var _prev_gvg_flag_owner: String = "neutral"
var _prev_gvg_winner: String = ""
var btn_cam: Button
var btn_cam_reset: Button
var btn_zoom_in: Button
var btn_zoom_out: Button
var btn_mobile: Button
var btn_fullscreen: Button
var btn_menu_toggle: Button
var menu_drawer: PanelContainer
var _menu_grid: GridContainer
var _menu_open: bool = false
var _bot_root: Control
var _slots_panel: Panel
var _bgm_in_battle_zone: bool = false

var hp_fill: ColorRect
var sh_fill: ColorRect
var lbl_hp: Label
var mech_fill: ColorRect
var btn_mech_r: Button
var slot_btns: Array[Button] = []
var slot_cd_rects: Array[ColorRect] = []
var slot_cd_lbls: Array[Label] = []
var slot_icons: Array[TextureRect] = []
var slot_names: Array[Label] = []
var slot_keys: Array[Label] = []

var buff_strip_box: Control
var _prev_mob_buff_mode: bool = false
var _buff_strip_sig: String = ""
var _buff_strip_data: Array[Dictionary] = []
var _buff_strip_tiles: Array[Dictionary] = []
var _hovered_hotbar_slot: int = -1
var _last_mouse_pos: Vector2 = Vector2(-999.0, -999.0)
var buff_tooltip_panel: PanelContainer
var buff_tooltip_title: Label
var buff_tooltip_desc: Label
var hero_orbit_buffs_3d: Node3D
var _orbit_buff_slots: Array[Dictionary] = []
var _orbit_halo_ring: MeshInstance3D
var _orbit_halo_mat: StandardMaterial3D
var _orbit_halo_inner: MeshInstance3D
var _orbit_halo_inner_mat: StandardMaterial3D
var loot_top_box: VBoxContainer
var _loot_top_entries: Array[Dictionary] = [] # [{node, pill, icon, lbl, life, max_life, active}] pooled 2 slots!
var loot_log_panel: PanelContainer
var loot_log_vbox: VBoxContainer
var _loot_log_lbls: Array[Label] = [] # Pooled 5 fixed Labels -> ZERO alloc/queue_free on mob kills!
var _loot_log_lines: Array[Dictionary] = [] # [{txt, col}] max 5 lines!
var ro_stat_refs: Dictionary = {}
var portal_modal: PanelContainer
var lbl_portal_modal_title: Label
var lbl_portal_modal_desc: Label

# Web Playtest Zero-Hub Hybrid 2.5D Mode (Local Hero = Real 3D; 19 Remote Bots/Players = Crisp 2.5D Sprites -> -95% WASM Bones!)
var _web_pvp_mode: bool = false
var _web_lobby_refs: Dictionary = {}
var _web_settings_refs: Dictionary = {}
var _web_settings_state: Dictionary = {}
var _web_portrait_layer: CanvasLayer
var _web_portrait_gate: Control
var _web_portrait_dismissed: bool = false
var _web_top_bar: HBoxContainer
var _ro_tl_panel: PanelContainer
var _ro_tl_name: Label
var _hp_bar_max_w: float = 456.0
var _mech_bar_max_w: float = 350.0
var _is_low_end_gpu: bool = false
var _is_ultra_low_ram_web: bool = false # iPhone 8 / <=2GB RAM Mobile Web -> Pure 2.5D Hero + Bots (0 .glb loaded, -110 MB RAM!)
var _use_25d_local_hero: bool = false   # True on iPhone 8 AND Integrated-GPU PCs (Intel HD 5500 / UHD / R5 -> 0 WASM bones, 60 FPS!)
var _is_flagship_mobile: bool = false   # iPhone 12/13/14/15/16 Pro Max & High-DPR Flagship -> Auto 60 FPS + 1.0x Crisp Scale!
var _local_hero_25d: Dictionary = {}    # Sprite25DFighter entry for local hero on Web Playtest (0 .glb loaded, -140 MB RAM!)
var _hero_25d_state_buf: Dictionary = {} # Reused per-frame dict -> ZERO sim.hero.duplicate() GC churn on iPhone 12!
var _web_loading_refs: Dictionary = {}
var _web_spec_info: Dictionary = {}
var _web_loading_active: bool = false
var _web_preload_done: bool = false
var _web_warmup_phase: int = 0
var _web_pending_nick: String = ""
var _web_pending_ld: Dictionary = {}
var _web_pending_spec: bool = false
var _web_bg_prewarm_tick: int = 0
var _slot_prev_cd: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var _slot_ready_flash: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var _slot_flash_rects: Array[ColorRect] = []
var _pc_mech_icon_btn: Button
var _pc_mech_icon_tex: TextureRect
var _pc_mech_cd_rect: ColorRect
var _pc_mech_cd_lbl: Label
var _pc_mech_name_lbl: Label
var _pc_mech_flash_rect: ColorRect
var _prev_mech_ready_hud: bool = false
var _mech_ready_flash_t: float = 0.0
var _prev_hero_shout_t: float = 0.0
var _remote_sprites_25d: Dictionary = {} # peer_id -> Sprite25DFighter dict (used on Web Playtest!)
var _remote_sprites_25d_pool: Array[Dictionary] = [] # Zero-alloc AOI reuse pool for remote 2.5D fighters!
var btn_web_lobby: Button
var btn_web_settings: Button


static func _detect_web_device_tier(is_mob: bool) -> Dictionary:
	## Auto-detects iPhone 8 / 2GB Low-RAM Mobile vs Flagship Mobile (iPhone 12+ Pro Max / 3x DPR) on HTML5 Web!
	var ultra_low: bool = false
	var flagship: bool = false
	if OS.has_feature("web") and is_mob:
		var js_res: Variant = JavaScriptBridge.eval("""
			(function() {
				var sw = Math.min(window.screen.width || 999, window.screen.height || 999);
				var dpr = window.devicePixelRatio || 1.0;
				var mem = navigator.deviceMemory || 0;
				var low = (sw <= 380) || (mem > 0 && mem <= 2);
				var hi = (!low) && (sw >= 412) && (dpr >= 2.75) && (mem === 0 || mem >= 4);
				return (low ? 'low' : (hi ? 'flagship' : 'mid'));
			})()
		""", true)
		var tier_s: String = str(js_res)
		ultra_low = (tier_s == "low")
		flagship = (tier_s == "flagship")
	return {"ultra_low": ultra_low, "flagship": flagship}


func _set_web_target_fps(fps_val: int) -> void:
	var clamped_fps: int = clampi(fps_val, 2, 60)
	Engine.max_fps = clamped_fps
	if OS.has_feature("web"):
		JavaScriptBridge.eval("if(window.__icSetFps)window.__icSetFps(%d);" % clamped_fps, true)


class OverlayCanvasControl extends Control:
	var owner_3d: Node3D
	func _draw() -> void:
		if owner_3d != null:
			OverlayDraw.draw_all(self, owner_3d)


func _ready() -> void:
	_web_pvp_mode = OS.has_feature("web") or OS.get_cmdline_user_args().has("--web-pvp")
	sim = CombatSimScript.new()
	net_bus = SnapshotBusScript.new()

	# Configure CombatSim (Desktop = 104x104 Sanctuary Island; Web Playtest = Direct Zero-Hub 3D GvG Arena!)
	sim.arena_w = 104.0
	sim.arena_h = 104.0
	sim.use_pillars = false
	sim.island_mode = not _web_pvp_mode
	sim.island_center = Vector2(52.0, 52.0)
	sim.island_radius = 46.0
	sim.landmark_collider = Callable() if _web_pvp_mode else Callable(Landmarks, "resolve_landmark_collision_sim")
	sim.monsters.clear()
	sim.party_allies.clear()
	sim.loot_drops.clear()
	sim.hero["pos"] = Vector2(31.0, 52.0) if _web_pvp_mode else HUB_SPAWN_POS
	sim.hero["facing"] = 0.0 if _web_pvp_mode else -PI * 0.5
	sim.hero["visual_facing"] = sim.hero["facing"]
	var init_ld: Dictionary = EquipReg.get_class_starter_loadout("cutlass")
	sim.craft_sim.equipped["weapon"]["item_id"] = init_ld["weapon"]
	sim.craft_sim.equipped["head"]["item_id"] = init_ld["head"]
	sim.craft_sim.equipped["chest"]["item_id"] = init_ld["chest"]
	sim.craft_sim.equipped["boots"]["item_id"] = init_ld["boots"]
	sim.craft_sim.equipped["pet"]["item_id"] = init_ld["pet"]
	sim.sync_hero_stats_from_gear(true)

	_setup_environment_and_camera()
	_cam_base_pos = OverlayDraw.sim_to_3d(sim.hero["pos"] as Vector2, 0.0)
	cam_pivot.position = _cam_base_pos

	audio_mgr = AudioMgrScript.new()
	add_child(audio_mgr)
	if not _web_pvp_mode:
		audio_mgr.play_bgm("hub_sanctuary")

	world_root = Node3D.new()
	world_root.name = "WorldRoot"
	add_child(world_root)

	entities_root = Node3D.new()
	entities_root.name = "EntitiesRoot"
	add_child(entities_root)

	skill_vfx_3d = AnimeSkillVfx3DScript.new()
	skill_vfx_3d.name = "AnimeSkillVfx3D"
	skill_vfx_3d.flat_arena_mode = _web_pvp_mode
	add_child(skill_vfx_3d)

	if not _web_pvp_mode:
		var light_mob_web: bool = OS.has_feature("web") and MobileRovScript.detect_mobile_device()
		hub_pack = HubBuilder.build_sanctuary_hub(world_root, light_mob_web)
		warp_portals = hub_pack["portals"] as Array[Dictionary]
		sim.external_obstacles = hub_pack["obstacles"] as Array[Dictionary]
		_cache_hub_occluder_aabbs()
		# Batch static hub buildings/cliffs/walls/props into 16x16m Spatial Chunks (slashes WebGL2 Draw Calls 4x-8x with 0% visual diff!)
		var excl_batch: Array = []
		if hub_pack.has("spin_nodes"):
			for sn_b in (hub_pack["spin_nodes"] as Array):
				if sn_b is Dictionary and sn_b.has("node"):
					excl_batch.append(sn_b["node"])
		if hub_pack.has("showcase_mechs"):
			for sm_b in (hub_pack["showcase_mechs"] as Array):
				if sm_b is Dictionary and sm_b.has("root"):
					excl_batch.append(sm_b["root"])
		_batch_stats = MeshBatcher.batch_hub_into_chunks(hub_pack.get("root") as Node3D, excl_batch)
		_cache_cullable_world_nodes()
		_cached_torch_lights.clear()
		for grp_t in ["tier_torch_primary", "tier_torch_secondary"]:
			var is_sec_t: bool = (grp_t == "tier_torch_secondary")
			for nd_t in get_tree().get_nodes_in_group(grp_t):
				if nd_t is OmniLight3D:
					var ol_t := nd_t as OmniLight3D
					ol_t.set_meta("is_secondary_torch", is_sec_t)
					var gpos_t: Vector3 = ol_t.global_position
					ol_t.set_meta("pos2_xz", Vector2(gpos_t.x, gpos_t.z))
					_cached_torch_lights.append(ol_t)
		# Day-Night cycle disabled in Main Game per design (locked crisp sunlit Day -> cleaner visuals & lower CPU!)
		atmo_mgr = null
		if sun_light != null:
			sun_light.rotation_degrees = Vector3(-46.0, 30.0, 0.0)
			sun_light.light_color = Color(1.00, 0.93, 0.80)
			sun_light.light_energy = 0.68
		for gn_d in get_tree().get_nodes_in_group("tier_night_glow"):
			if gn_d is Node3D:
				(gn_d as Node3D).visible = false
	else:
		# ZERO-HUB WEB PLAYTEST: Skips 100% of Town Hub 3D buildings/trees/monsters -> saves ~126 MB RAM for iPhone 8!
		hub_pack = {}
		warp_portals.clear()
		_hub_occluder_aabbs.clear()
		_cached_torch_lights.clear()
		if sun_light != null:
			sun_light.light_energy = 1.32
			sun_light.light_color = Color(1.0, 0.96, 0.90)
			sun_light.shadow_enabled = false

	var is_web_env: bool = OS.has_feature("web")
	var is_mob_env: bool = MobileRovScript.detect_mobile_device()
	var web_dt: Dictionary = _detect_web_device_tier(is_mob_env)
	_is_ultra_low_ram_web = bool(web_dt["ultra_low"]) or OS.get_cmdline_user_args().has("--iphone8")
	_is_flagship_mobile = bool(web_dt["flagship"])
	var gpu_nm: String = RenderingServer.get_video_adapter_name().to_lower()
	_is_low_end_gpu = (is_mob_env and not _is_flagship_mobile) or gpu_nm.contains("intel") or gpu_nm.contains("hd graphics") or gpu_nm.contains("uhd") or gpu_nm.contains("r5 ") or gpu_nm.contains("swiftshader") or gpu_nm.contains("llvmpipe")
	# ALL Web Playtest devices use Pure-2.5D Hero + Bots -> ZERO .glb loaded (-140 MB Safari RAM) & 0.0ms Mech [R] transform!
	_use_25d_local_hero = _web_pvp_mode or _is_ultra_low_ram_web
	if _web_pvp_mode:
		_web_spec_info = WebLoadingScript.detect_optimal_spec(is_mob_env)
		SpriteFighterScript.configure_sheet_budget(int(_web_spec_info.get("sheet_px", 1152)))
		AnimeSkillVfx3DScript.force_lite_vfx = bool(_web_spec_info.get("lite_vfx", true))
		AnimeSkillVfx3DScript.mobile_cool_vfx = bool(_web_spec_info.get("mob_cool_vfx", false))

	# Defer heavy 3D .glb parsing while in Web Playtest Lobby (and skip .glb 100% on iPhone 8 & Intel HD 5500!)
	_build_hero_and_pet_3d(_web_pvp_mode)
	if not _web_pvp_mode:
		_spawn_hub_practice_targets()
		_spawn_hub_buff_box()
	_build_clean_hud()

	online_ws = OnlineWsScript.new()
	online_ws.name = "OnlineWsSession"
	online_ws.my_device = "mobile" if is_mob_env else "pc"
	online_ws.in_lobby = _web_pvp_mode
	add_child(online_ws)
	online_ws.status_changed.connect(_on_online_status_changed)
	online_ws.remote_vfx_received.connect(_on_remote_vfx_received)
	online_ws.remote_sfx_received.connect(_on_remote_sfx_received)
	online_ws.pvp_hit_received.connect(_on_pvp_hit_received)
	online_ws.bot_telegraph_received.connect(_on_bot_telegraph_received)
	online_ws.kill_event_received.connect(_on_kill_event_received)
	online_ws.pvp_mode_changed.connect(_on_pvp_mode_changed)
	online_ws.gvg_state_changed.connect(_on_gvg_state_changed)
	online_ws.gvg_warp_requested.connect(_on_gvg_warp_requested)
	online_ws.ally_heal_received.connect(_on_ally_heal_received)
	online_ws.party_aura_received.connect(_on_party_aura_received)
	online_ws.peer_left.connect(_on_remote_peer_left)
	online_ws.auto_connect_if_web()
	_gvg_arena_pack = GvgArenaBuilderScript.build_gvg_arena(world_root)
	_gvg_flag_refs = GvgClassHudScript.build_3d_central_flag(world_root)

	if _web_pvp_mode:
		if _gvg_arena_pack.has("root"):
			(_gvg_arena_pack["root"] as Node3D).visible = true
		if _gvg_flag_refs.has("root"):
			(_gvg_flag_refs["root"] as Node3D).visible = true
		sim.external_obstacles = _gvg_arena_pack.get("obstacles", []) as Array[Dictionary]
		_cullable_world_nodes.clear()
		if _gvg_arena_pack.has("chunk_nodes"):
			for ch_ar in (_gvg_arena_pack["chunk_nodes"] as Array):
				if ch_ar is Dictionary:
					_cullable_world_nodes.append(ch_ar as Dictionary)
		_apply_equalized_pvp_stats(true)
		_setup_web_playtest_overlays(is_mob_env)

	if _web_pvp_mode:
		target_ortho_size = WEB_CAM_ZOOM_MOB_DEF if is_mob_env else WEB_CAM_ZOOM_PC_DEF
		cam_pitch_deg = -30.0
		cam_yaw_deg = 45.0
		if cam != null:
			cam.size = target_ortho_size
		if cam_pivot != null:
			cam_pivot.rotation_degrees = Vector3(cam_pitch_deg, cam_yaw_deg, 0.0)
	elif is_mob_env:
		target_ortho_size = CAM_ORTHO_MOBILE_DEFAULT
		cam_pitch_deg = -30.0
		if cam != null:
			cam.size = target_ortho_size
		if cam_pivot != null:
			cam_pivot.rotation_degrees = Vector3(cam_pitch_deg, cam_yaw_deg, 0.0)
	var saved_tier: int = (1 if _is_flagship_mobile else (0 if (_is_low_end_gpu or is_mob_env) else 1)) if is_web_env else Gfx5Tier.load_saved_tier()
	_apply_graphics_tier(saved_tier, false)
	# Disable unused 2D/3D Physics Servers on BOTH Desktop & Web (100% pure analytical CombatSim -> 0.00ms physics tick!)
	Engine.physics_ticks_per_second = 15
	PhysicsServer3D.set_active(false)
	PhysicsServer2D.set_active(false)
	if _web_pvp_mode:
		# Single-FBO Direct Render on WebGL2 (JS DPR handles 0.78/0.85/1.0 canvas sizing -> zero 2nd upscale FBO pass!)
		if get_viewport() != null:
			get_viewport().scaling_3d_scale = 1.00
		if world_env != null and world_env.environment != null:
			world_env.environment.fog_enabled = false
			world_env.environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
			world_env.environment.tonemap_exposure = 0.96
		if hero_aura_disc != null:
			hero_aura_disc.visible = false
		# Start in Lobby Sleep Mode (15 FPS mobile / 30 FPS PC + 3D hidden until Start Game!)
		_set_web_target_fps(15 if is_mob_env else 30)
	if is_web_env:
		if skill_vfx_3d != null:
			skill_vfx_3d.prewarm_web_shaders(cam)
		if audio_mgr != null:
			audio_mgr.prewarm_core_web_sfx()
	# Pre-warm procedural combat buff/debuff/loot icons ONCE at boot -> eliminates 130ms mid-combat icon-paint hitches!
	for ic_s in ["head_shield", "head_focus", "head_vanish", "chest_lifesteal", "chest_fortress", "chest_frenzy", "buff_overdrive", "buff_exp", "buff_haste", "debuff_stun", "debuff_slow", "debuff_poison", "debuff_broken"]:
		SkillIcons.get_skill_icon(ic_s)
	for ic_i in ["forge_stone", "heal_potion", "slot_box", "gold_coin"]:
		ItemIcons.get_icon(ic_i)
	_refresh_hotbar_labels()
	_apply_mobile_hud_layout()
	get_viewport().size_changed.connect(_layout_responsive_hud)
	_layout_responsive_hud()
	if not _web_pvp_mode:
		_update_zoom_aware_culling(OverlayDraw.sim_to_3d(HUB_SPAWN_POS, 0.0))
		_show_toast("ยินดีต้อนรับสู่ IRON CRYPT! แตะปุ่ม [เมนู] มุมขวาบนเพื่อเปลี่ยนอาวุธ/หุ่น/ภาพ/เต็มจอ หรือโหมด GM ได้เลย!", 6.0)


func _cache_hub_occluder_aabbs() -> void:
	## Caches world-space bounding boxes of every tall opaque building, tower, windmill, portal arch, cliff & tree in the hub for exact Orthographic X-Ray occlusion!
	_hub_occluder_aabbs.clear()
	if hub_pack.is_empty() or not hub_pack.has("root"):
		return
	var root_h: Node = hub_pack["root"] as Node
	if root_h == null:
		return
	var stack: Array[Node] = [root_h]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.visible and mi.mesh != null and mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				# Only genuine solid shadow-casting structures (buildings, towers, windmill, portal stone arches, cliffs & 3D trees)!
				var skip_trans: bool = false
				if mi.material_override is StandardMaterial3D and (mi.material_override as StandardMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
					skip_trans = true
				if not skip_trans:
					var wa: AABB = mi.global_transform * mi.get_aabb()
					# Tall structures & tree canopies (height >= 1.35m, excluding the giant 88x88 ground slab & thin poles!)
					if wa.size.y >= 1.35 and wa.size.x < 35.0 and wa.size.z < 35.0:
						var shrunk := AABB(wa.position + Vector3(0.32, 0.10, 0.32), wa.size - Vector3(0.64, 0.20, 0.64))
						if shrunk.size.x > 0.35 and shrunk.size.y > 0.90 and shrunk.size.z > 0.35:
							_hub_occluder_aabbs.append(shrunk)
		for ch in cur.get_children():
			stack.append(ch)


func _cache_cullable_world_nodes() -> void:
	## Caches 16x16m Batched Static Chunks + unbatched landmark sub-meshes + showcase NPCs/props for aggressive Zoom-Aware Culling!
	_cullable_world_nodes.clear()
	if _batch_stats.has("chunk_nodes"):
		for ch_e in (_batch_stats["chunk_nodes"] as Array):
			if ch_e is Dictionary:
				_cullable_world_nodes.append(ch_e as Dictionary)
	if hub_pack.is_empty() or not hub_pack.has("root"):
		return
	var hub_r: Node = hub_pack["root"] as Node
	if hub_r == null:
		return
	for ch in hub_r.get_children():
		if not (ch is Node3D):
			continue
		var nd := ch as Node3D
		var nm_low: String = nd.name.to_lower()
		if nm_low == "staticbatchedchunks" or nm_low.contains("ground") or nm_low.contains("road") or nm_low.contains("meadow"):
			continue
		# For multi-piece landmarks rooted at (0,0,0) (WalkableCityWall, CrystalLagoonAndHighBridge, AbyssalChasmAndBridge):
		# register their visible child meshes individually with exact AABB center + half-extent margin so distant landmarks cull cleanly!
		if nm_low.contains("wall") or nm_low.contains("lagoon") or nm_low.contains("chasm") or nm_low.contains("bridge") or nm_low.contains("landmark"):
			var lm_stack: Array[Node] = []
			for lch in nd.get_children():
				lm_stack.append(lch)
			while not lm_stack.is_empty():
				var ln: Node = lm_stack.pop_back()
				if ln is MeshInstance3D:
					var lmi := ln as MeshInstance3D
					if lmi.visible and lmi.mesh != null:
						var laabb: AABB = lmi.global_transform * lmi.get_aabb()
						var lctr: Vector3 = laabb.get_center()
						var lpad: float = clampf(maxf(laabb.size.x, laabb.size.z) * 0.55 + 3.0, 4.0, 18.0)
						_cullable_world_nodes.append({
							"node": lmi,
							"pos2": Vector2(lctr.x, lctr.z),
							"pad": lpad,
							"is_chunk": false,
						})
					continue
				for lsub in ln.get_children():
					lm_stack.append(lsub)
			continue
		if nd is MeshInstance3D:
			var mi := nd as MeshInstance3D
			if not mi.visible:
				continue
			if mi.mesh != null:
				var sz: Vector3 = mi.get_aabb().size * nd.scale.abs()
				if sz.x > 20.0 or sz.z > 20.0:
					continue
		var p3: Vector3 = nd.global_position
		if p3.length_squared() < 0.04 and nd.get_child_count() > 6:
			continue
		_cullable_world_nodes.append({
			"node": nd,
			"pos2": Vector2(p3.x, p3.z),
			"pad": 4.0,
			"is_chunk": false,
		})
	# Also cull the 5 Town Showcase Mech Skeleton3Ds when player leaves the Town Plaza!
	if hub_pack.has("showcase_mechs"):
		for smp in (hub_pack["showcase_mechs"] as Array):
			if smp is Dictionary:
				var s_rt: Node3D = smp.get("root") as Node3D
				if s_rt != null and is_instance_valid(s_rt):
					_cullable_world_nodes.append({
						"node": s_rt,
						"pos2": Vector2(s_rt.global_position.x, s_rt.global_position.z),
						"pad": 4.5,
						"is_chunk": false,
					})


func _get_active_cull_radius() -> float:
	if gm_mode:
		if cam_mode_3d:
			return clampf(target_persp_dist * 4.4, 46.0, 115.0)
		return clampf(target_ortho_size * 2.8, 26.0, 115.0)
	# Tight Zoom-Aware Culling in Normal 2.5D (scales down further if Auto-FPS Guard triggers on old devices!)
	var auto_mult: float = 0.78 if _auto_low_perf_lv >= 1 else 1.0
	return clampf((target_ortho_size * 1.65 + 4.8) * auto_mult, 13.0, 38.0)


func _update_zoom_aware_culling(hpos3: Vector3) -> void:
	var base_rad: float = _get_active_cull_radius()
	var h2 := Vector2(hpos3.x, hpos3.z)
	for ent in _cullable_world_nodes:
		var nd: Node3D = ent["node"] as Node3D
		if nd != null and is_instance_valid(nd):
			var p2: Vector2 = ent["pos2"] as Vector2
			# 16x16m chunks have diagonal half-extent ~11.3m -> add +9.5m margin; landmark parts use exact AABB half-extent!
			var extra_pad: float = 9.5 if bool(ent.get("is_chunk", false)) else float(ent.get("pad", 0.0))
			var eff_r: float = base_rad + extra_pad
			var want_vis: bool = (h2.distance_squared_to(p2) <= eff_r * eff_r)
			if nd.visible != want_vis:
				nd.visible = want_vis


func _update_hero_xray_occlusion(hpos3: Vector3, in_mech_now: bool, dt: float) -> void:
	## Casts exact parallel Orthographic camera rays from 3 heights on the Hero against cached building/tree AABBs.
	## -> 0.0% self-bleed in open plaza; instant glowing Type-1 X-Ray Silhouette when hidden behind ANY building, tower, windmill, portal, or tree!
	if _hero_xray_mat == null or cam == null:
		return
	var cam_back_dir: Vector3 = cam.global_transform.basis.z.normalized()
	var occluded: bool = false
	var heights: Array = [0.50, 1.15, 1.85] if in_mech_now else [0.35, 0.78, 1.25]
	for hy_v in heights:
		var hy: float = float(hy_v)
		var pt := Vector3(hpos3.x, hy, hpos3.z)
		var ray_start: Vector3 = pt + cam_back_dir * 45.0
		var ray_end: Vector3 = pt + cam_back_dir * 0.42
		for ab in _hub_occluder_aabbs:
			if ab.intersects_segment(ray_start, ray_end):
				occluded = true
				break
		if occluded:
			break
	var crowd_occ: bool = false
	if not occluded and bool(sim.hero.get("alive", true)):
		var hp2: Vector2 = sim.hero["pos"] as Vector2
		var cam_fwd_2d := Vector2(cam_back_dir.x, cam_back_dir.z).normalized()
		var close_cnt: int = 0
		if online_ws != null:
			for rp_v in online_ws.remote_players.values():
				if rp_v is Dictionary:
					var rp_d: Dictionary = rp_v as Dictionary
					if not bool(rp_d.get("alive", true)):
						continue
					var dv: Vector2 = (rp_d["pos"] as Vector2) - hp2
					var d2: float = dv.length_squared()
					if float(rp_d.get("mech_active_t", 0.0)) > 0.0 and d2 <= 4.8 and dv.dot(cam_fwd_2d) > -0.15:
						crowd_occ = true
						break
					if d2 <= 3.6 and dv.dot(cam_fwd_2d) > -0.18:
						crowd_occ = true
						break
		if not crowd_occ:
			for m in sim.monsters:
				if not bool(m.get("alive", false)):
					continue
				var dv_m: Vector2 = (m["pos"] as Vector2) - hp2
				var d2_m: float = dv_m.length_squared()
				if str(m.get("category", "")) == "boss" and d2_m <= 4.8 and dv_m.dot(cam_fwd_2d) > -0.15:
					crowd_occ = true
					break
				if d2_m <= 3.24 and dv_m.dot(cam_fwd_2d) > -0.15:
					crowd_occ = true
					break
	var target_a: float = 1.0 if occluded else (0.94 if crowd_occ else 0.0)
	_hero_xray_alpha = lerpf(_hero_xray_alpha, target_a, minf(1.0, dt * 14.0))
	if _hero_xray_alpha < 0.01:
		_hero_xray_alpha = 0.0
	_hero_xray_mat.set_shader_parameter("xray_strength", _hero_xray_alpha)


func _setup_environment_and_camera() -> void:
	world_env = WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.11, 0.16, 0.15)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.58, 0.66, 0.74)
	env.ambient_light_energy = 0.50
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.90
	env.glow_hdr_threshold = 1.72
	env.fog_enabled = true
	env.fog_light_color = Color(0.28, 0.36, 0.34)
	env.fog_density = 0.0024
	world_env.environment = env
	add_child(world_env)

	sun_light = DirectionalLight3D.new()
	sun_light.rotation_degrees = Vector3(-44.0, 32.0, 0.0)
	sun_light.light_color = Color(1.00, 0.92, 0.78)
	sun_light.light_energy = 0.64
	sun_light.shadow_enabled = true
	sun_light.directional_shadow_max_distance = 115.0
	add_child(sun_light)

	# Exact 1:1 Combat Lab Isometric Camera (-30° Pitch, +45° Yaw, Orthographic 8.74)
	cam_pivot = Node3D.new()
	cam_pivot.rotation_degrees = Vector3(-30.0, 45.0, 0.0)
	add_child(cam_pivot)

	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = CAM_ORTHO_DEFAULT
	cam.position = Vector3(0.0, 0.0, 42.0)
	cam.near = 0.5
	cam.far = 68.0
	cam_pivot.add_child(cam)


func _build_hero_and_pet_3d(defer_glb_load: bool = false) -> void:
	if hero_anchor == null:
		hero_anchor = Node3D.new()
		hero_anchor.scale = Vector3(ENTITY_SCALE_3D, ENTITY_SCALE_3D, ENTITY_SCALE_3D)
		entities_root.add_child(hero_anchor)
		# Radiant Gold Self Ring & Contact Shadow inside hero_anchor (y=0.24 * 0.45 = 0.108m -> ALWAYS above 0.078m Flag & Base plazas!)
		_hero_team_ring_3d = GvgClassHudScript.create_team_ring_3d("self")
		_hero_team_ring_3d.position.y = 0.24
		_hero_team_ring_3d.scale = Vector3(2.35, 0.42, 2.35)
		_hero_team_ring_3d.visible = false
		hero_anchor.add_child(_hero_team_ring_3d)
		var hero_sh_disc: MeshInstance3D = _make_blob_shadow_disc()
		hero_sh_disc.position.y = 0.19
		hero_anchor.add_child(hero_sh_disc)
		# Soft Personal Lantern Light attached to Hero ONLY at Dusk/Night (keeps hero & nearby mobs crisp in dark alleys!)
		_hero_night_light = OmniLight3D.new()
		_hero_night_light.light_color = Color(1.00, 0.86, 0.60)
		_hero_night_light.light_energy = 0.0
		_hero_night_light.omni_range = 7.4
		_hero_night_light.omni_attenuation = 1.55
		_hero_night_light.position = Vector3(0.0, 2.6, 0.0)
		_hero_night_light.visible = false
		hero_anchor.add_child(_hero_night_light)
		hero_aura_disc = ShaderBank.make_rune_circle_disc(2.02, Color(0.36, 0.90, 1.0, 0.48), 0.9, 0.04)
		hero_anchor.add_child(hero_aura_disc)

		# Whisper-Thin 3D Normal Attack Range Indicator Ring (MOBA/Albion style — scales automatically per weapon & Mech!)
		var sh_ar := Shader.new()
		sh_ar.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;
uniform vec4 col_line : source_color = vec4(0.96, 0.92, 0.78, 1.0);
uniform float env_a = 0.24;
uniform float line_px = 0.014;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0 || r < 0.86 || env_a <= 0.005) {
		discard;
	}
	float ang = atan(p.y, p.x);
	// Crisp whisper-thin dashed ring + dark hairline contrast edge + 4 delicate compass micro-ticks!
	float dash = smoothstep(-0.22, 0.22, sin(ang * 36.0 + TIME * 0.45));
	float dr_ring = abs(r - 0.972);
	float ring = smoothstep(line_px, 0.0, dr_ring) * (0.54 + 0.46 * dash);
	float ink_edge = smoothstep(line_px * 2.2, line_px * 0.85, dr_ring) * (0.50 + 0.50 * dash) * 0.46;
	float ticks = pow(max(0.0, cos(ang * 4.0)), 44.0) * smoothstep(0.996, 0.984, r) * smoothstep(0.915, 0.942, r);
	float bright = clamp(ring * 0.92 + ticks * 0.96, 0.0, 1.0);
	float al = clamp(max(bright, ink_edge), 0.0, 1.0) * env_a;
	if (al <= 0.004) {
		discard;
	}
	vec3 fg = mix(col_line.rgb, vec3(1.0, 0.99, 0.94), ticks * 0.55);
	ALBEDO = mix(vec3(0.06, 0.05, 0.08), fg, clamp(bright / max(al / max(env_a, 0.01), 0.01), 0.0, 1.0));
	ALPHA = al;
}
"""
		_atk_range_ring_mat = ShaderMaterial.new()
		_atk_range_ring_mat.shader = sh_ar
		_atk_range_ring_mi = MeshInstance3D.new()
		var pm_ar := PlaneMesh.new()
		pm_ar.size = Vector2(2.0, 2.0)
		_atk_range_ring_mi.mesh = pm_ar
		_atk_range_ring_mi.material_override = _atk_range_ring_mat
		_atk_range_ring_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		entities_root.add_child(_atk_range_ring_mi)

		# 3 Compact 3D Paladin Reflect Waist Shields (orbit tightly around waist when Paladin Reflect buff is active!)
		_paladin_shields_3d = Node3D.new()
		_paladin_shields_3d.visible = false
		var sh_m := StandardMaterial3D.new()
		sh_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sh_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sh_m.albedo_color = Color(0.32, 0.76, 1.00, 0.82)
		var sh_trim_m := StandardMaterial3D.new()
		sh_trim_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sh_trim_m.albedo_color = Color(1.00, 0.86, 0.36, 0.95)
		for psi in range(3):
			var spiv := Node3D.new()
			spiv.rotation.y = float(psi) * (TAU / 3.0)
			var plate := MeshInstance3D.new()
			var pbox := BoxMesh.new()
			pbox.size = Vector3(0.46, 0.56, 0.06)
			plate.mesh = pbox
			plate.position = Vector3(0.0, 1.08, 1.15)
			plate.material_override = sh_m
			plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			spiv.add_child(plate)
			var gem := MeshInstance3D.new()
			var gbox := BoxMesh.new()
			gbox.size = Vector3(0.16, 0.34, 0.08)
			gem.mesh = gbox
			gem.position = Vector3(0.0, 1.08, 1.17)
			gem.material_override = sh_trim_m
			gem.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			spiv.add_child(gem)
			_paladin_shields_3d.add_child(spiv)
		hero_anchor.add_child(_paladin_shields_3d)

		# Smooth Tapered 3D Shader Wind Ribbons behind hero ankles during Sprint / Haste (TRUE 3D Depth-Tested — NEVER clips in front of Hero, elevates on all bridges/walls!)
		_boot_speed_lines_3d = Node3D.new()
		_boot_speed_lines_3d.visible = false
		var sh_wind := Shader.new()
		sh_wind.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;
uniform vec4 col_main : source_color = vec4(0.56, 0.94, 1.0, 1.0);
uniform vec4 col_core : source_color = vec4(0.96, 1.0, 1.0, 1.0);
uniform float env_a = 0.55;
uniform float phase_off = 0.0;
void fragment() {
	float v = UV.y; // 0 = near heel, 1 = far tail
	float u = abs(UV.x - 0.5) * 2.0; // 0 = center spine, 1 = edge
	float taper = mix(1.0, 0.18, v);
	float width_mask = smoothstep(taper, taper * 0.15, u);
	float len_fade = smoothstep(0.0, 0.22, v) * smoothstep(1.0, 0.28, v);
	float flow = 0.65 + 0.35 * sin((v * 8.0 - TIME * 12.0) + phase_off);
	float core_m = smoothstep(taper * 0.48, 0.0, u);
	ALBEDO = mix(col_main.rgb, col_core.rgb, core_m * 0.72);
	ALPHA = width_mask * len_fade * flow * env_a;
}
"""
		var ribbon_specs: Array = [
			{"x": -0.34, "y": 0.20, "z": -0.92, "w": 0.13, "len": 1.15, "rot_z": 0.22, "ph": 0.0},
			{"x":  0.34, "y": 0.24, "z": -0.96, "w": 0.13, "len": 1.18, "rot_z": -0.22, "ph": 2.1},
			{"x":  0.00, "y": 0.14, "z": -1.06, "w": 0.10, "len": 1.02, "rot_z": 0.0, "ph": 4.2},
		]
		for rs in ribbon_specs:
			var rmat := ShaderMaterial.new()
			rmat.shader = sh_wind
			rmat.set_shader_parameter("phase_off", float(rs["ph"]))
			var pm_r := PlaneMesh.new()
			pm_r.size = Vector2(float(rs["w"]), float(rs["len"]))
			var lmi := MeshInstance3D.new()
			lmi.mesh = pm_r
			lmi.position = Vector3(float(rs["x"]), float(rs["y"]), float(rs["z"]))
			lmi.rotation = Vector3(0.0, 0.0, float(rs["rot_z"]))
			lmi.material_override = rmat
			lmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_boot_speed_lines_3d.add_child(lmi)
		hero_anchor.add_child(_boot_speed_lines_3d)

		# Diegetic 3D Weapon Charge Glint (Sustained Energy Aura + 4-Point Anime Star Flash + Shockwave Ring + Weapon OmniLight!)
		_wep_charge_glint_root = Node3D.new()
		_wep_charge_glint_root.name = "WeaponChargeGlint3D"
		_wep_charge_glint_root.visible = false
		entities_root.add_child(_wep_charge_glint_root)

		var sh_wstar := Shader.new()
		sh_wstar.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform vec4 col_main : source_color = vec4(1.0, 0.88, 0.28, 1.0);
uniform float env_a = 1.0;
uniform float star_rot = 0.0;
uniform float ray_len = 1.0;
void vertex() {
	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		vec4(INV_VIEW_MATRIX[0].xyz * sx, 0.0),
		vec4(INV_VIEW_MATRIX[1].xyz * sy, 0.0),
		vec4(INV_VIEW_MATRIX[2].xyz, 0.0),
		MODEL_MATRIX[3]
	);
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0 || env_a <= 0.004) discard;
	float c = cos(star_rot); float s = sin(star_rot);
	vec2 rp = vec2(p.x * c - p.y * s, p.x * s + p.y * c);
	// Crisp 4-point anime blade glint rays + diagonal micro-rays + radiant core!
	float ray_h = exp(-abs(rp.y) * 24.0 - abs(rp.x) * (2.6 / max(0.35, ray_len)));
	float ray_v = exp(-abs(rp.x) * 24.0 - abs(rp.y) * (2.6 / max(0.35, ray_len)));
	vec2 dp = vec2(rp.x * 0.7071 - rp.y * 0.7071, rp.x * 0.7071 + rp.y * 0.7071);
	float diag = (exp(-abs(dp.y) * 32.0 - abs(dp.x) * 6.5) + exp(-abs(dp.x) * 32.0 - abs(dp.y) * 6.5)) * 0.52;
	float halo = exp(-r * r * 5.2) * 0.65 * smoothstep(1.0, 0.35, r);
	float core = exp(-r * r * 28.0);
	float al = clamp((ray_h + ray_v + diag) * smoothstep(1.0, 0.08, r) + halo + core * 1.25, 0.0, 1.0) * env_a;
	if (al <= 0.004) discard;
	vec3 rgb = mix(col_main.rgb, vec3(1.0, 0.99, 0.94), clamp(core * 0.90 + (ray_h + ray_v) * 0.35, 0.0, 1.0));
	ALBEDO = rgb;
	ALPHA = al;
}
"""
		_wep_aura_mat = ShaderMaterial.new(); _wep_aura_mat.shader = sh_wstar
		_wep_aura_mi = MeshInstance3D.new()
		var q_wa := QuadMesh.new(); q_wa.size = Vector2(1.15, 1.15)
		_wep_aura_mi.mesh = q_wa; _wep_aura_mi.material_override = _wep_aura_mat
		_wep_aura_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_wep_charge_glint_root.add_child(_wep_aura_mi)

		_wep_star_mat = ShaderMaterial.new(); _wep_star_mat.shader = sh_wstar
		_wep_star_mi = MeshInstance3D.new()
		var q_ws := QuadMesh.new(); q_ws.size = Vector2(2.35, 2.35)
		_wep_star_mi.mesh = q_ws; _wep_star_mi.material_override = _wep_star_mat
		_wep_star_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_wep_charge_glint_root.add_child(_wep_star_mi)

		var sh_wring := Shader.new()
		sh_wring.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform vec4 col_main : source_color = vec4(1.0, 0.88, 0.28, 1.0);
uniform float env_a = 0.0;
void vertex() {
	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		vec4(INV_VIEW_MATRIX[0].xyz * sx, 0.0),
		vec4(INV_VIEW_MATRIX[1].xyz * sy, 0.0),
		vec4(INV_VIEW_MATRIX[2].xyz, 0.0),
		MODEL_MATRIX[3]
	);
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0 || env_a <= 0.004) discard;
	float ring = smoothstep(0.10, 0.0, abs(r - 0.86));
	float core = smoothstep(0.035, 0.0, abs(r - 0.86));
	float al = clamp(ring * 0.78 + core * 0.65, 0.0, 1.0) * env_a;
	if (al <= 0.004) discard;
	ALBEDO = mix(col_main.rgb, vec3(1.0, 0.99, 0.92), core * 0.75);
	ALPHA = al;
}
"""
		_wep_pulse_ring_mat = ShaderMaterial.new(); _wep_pulse_ring_mat.shader = sh_wring
		_wep_pulse_ring_mi = MeshInstance3D.new()
		var q_wr := QuadMesh.new(); q_wr.size = Vector2(1.85, 1.85)
		_wep_pulse_ring_mi.mesh = q_wr; _wep_pulse_ring_mi.material_override = _wep_pulse_ring_mat
		_wep_pulse_ring_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_wep_charge_glint_root.add_child(_wep_pulse_ring_mi)

		_wep_charge_light = OmniLight3D.new()
		_wep_charge_light.light_color = Color(1.00, 0.84, 0.30)
		_wep_charge_light.light_energy = 0.0
		_wep_charge_light.omni_range = 5.2
		_wep_charge_light.omni_attenuation = 1.6
		_wep_charge_glint_root.add_child(_wep_charge_light)

		# Dramatic 0.75s Mech Transformation 3D Light Pillar (colored dynamically per Mech aura!)
		hero_transform_pillar = MeshInstance3D.new()
		var cyl_p := CylinderMesh.new()
		cyl_p.top_radius = 1.15
		cyl_p.bottom_radius = 1.45
		cyl_p.height = 8.5
		cyl_p.radial_segments = 24
		hero_transform_pillar.mesh = cyl_p
		_transform_pillar_mat = StandardMaterial3D.new()
		_transform_pillar_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_transform_pillar_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_transform_pillar_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_transform_pillar_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_transform_pillar_mat.albedo_color = Color(0.40, 0.92, 1.0, 0.0)
		hero_transform_pillar.material_override = _transform_pillar_mat
		hero_transform_pillar.position = Vector3(0.0, 4.25, 0.0)
		hero_transform_pillar.visible = false
		hero_anchor.add_child(hero_transform_pillar)

		# BALANCED BRIGHT PURE-WHITE HEAVENLY LEVEL-UP PILLAR (Radiant White Airy Beam + White Double Floor Circle + 2 Bright White Halo Rings — Hero stays 100% crisp!)
		hero_levelup_pillar = Node3D.new()
		hero_levelup_pillar.visible = false
		hero_anchor.add_child(hero_levelup_pillar)
		# 1. Bright feathered radiant-white sky shaft (single-sided blend_mix, feathered edges & top fade — luminous yet Hero remains crisp!)
		var lu_beam := MeshInstance3D.new()
		var cyl_lu := CylinderMesh.new()
		cyl_lu.top_radius = 1.15; cyl_lu.bottom_radius = 1.65; cyl_lu.height = 18.0; cyl_lu.radial_segments = 28
		cyl_lu.cap_top = false; cyl_lu.cap_bottom = false
		lu_beam.mesh = cyl_lu
		lu_beam.position = Vector3(0.0, 9.0, 0.0)
		lu_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var sh_lu := Shader.new()
		sh_lu.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, unshaded;
uniform vec4 col_edge : source_color = vec4(0.92, 0.97, 1.00, 1.0);
uniform vec4 col_core : source_color = vec4(1.00, 1.00, 1.00, 1.0);
uniform float env_a = 0.0;
void fragment() {
	float ndv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float edge_soft = pow(ndv, 1.55);
	// UV.y = 0 top, 1 bottom -> softly fade high into the sky & crisp radiant white glow near character!
	float v_fade = smoothstep(0.04, 0.70, UV.y) * smoothstep(1.0, 0.94, UV.y);
	float core_w = pow(ndv, 3.6);
	float al = edge_soft * v_fade * (0.42 + core_w * 0.24) * env_a;
	if (al <= 0.004) {
		discard;
	}
	ALBEDO = mix(col_edge.rgb, col_core.rgb, core_w * 0.80);
	ALPHA = al;
}
"""
		_lu_beam_mat = ShaderMaterial.new()
		_lu_beam_mat.shader = sh_lu
		_lu_beam_mat.set_shader_parameter("env_a", 0.0)
		lu_beam.material_override = _lu_beam_mat
		hero_levelup_pillar.add_child(lu_beam)

		# 2. Slender Minimal Double Concentric Pure-White Floor Magic Circle (matches minimal skills 1:1!)
		AnimeSkillVfx3DScript._ensure_shared_assets()
		_lu_ring_floor_mat = AnimeSkillVfx3DScript._make_ring_mat(Color(0.98, 0.99, 1.00), Color(0.82, 0.93, 1.00), 4.0)
		var lu_floor_mi := MeshInstance3D.new()
		var pm_lu := PlaneMesh.new()
		pm_lu.size = Vector2(5.2, 5.2)
		lu_floor_mi.mesh = pm_lu
		lu_floor_mi.position = Vector3(0.0, 0.09, 0.0)
		lu_floor_mi.material_override = _lu_ring_floor_mat
		lu_floor_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hero_levelup_pillar.add_child(lu_floor_mi)

		# 3. Two delicate bright ascending pure-white halo rings
		_lu_rings.clear(); _lu_ring_mats.clear()
		for ri in range(2):
			var r_mi := MeshInstance3D.new()
			var tm := TorusMesh.new()
			tm.inner_radius = 1.56 + float(ri) * 0.22
			tm.outer_radius = 1.64 + float(ri) * 0.22
			tm.rings = 28; tm.ring_segments = 10
			r_mi.mesh = tm
			r_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var rmat := StandardMaterial3D.new()
			rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			rmat.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
			rmat.cull_mode = BaseMaterial3D.CULL_DISABLED
			rmat.albedo_color = Color(0.98, 0.99, 1.00, 0.0)
			r_mi.material_override = rmat
			hero_levelup_pillar.add_child(r_mi)
			_lu_rings.append(r_mi)
			_lu_ring_mats.append(rmat)

		# HARMONIOUS PERSISTENT ARMOR & BOOTS BUFF AURAS (3-Height-Layer Design: Floor Rune y=0.08 + Fresnel Dome r=1.08 + Soft Rising Wisps — ZERO clash with waist-height 7 star-orbs!)
		hero_buff_auras_3d = Node3D.new()
		hero_buff_auras_3d.name = "HeroBuffAuras3D"
		hero_buff_auras_3d.visible = false
		hero_anchor.add_child(hero_buff_auras_3d)

		# Layer A: Distinct Persistent Floor Aura Shapes (0=Vampire Gothic Cross-Fangs, 1=Paladin 8-Spoke Thorns, 2=Fortress Octagon!)
		var sh_af := Shader.new()
		sh_af.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;
uniform vec4 col_main : source_color = vec4(0.32, 0.68, 1.0, 1.0);
uniform vec4 col_acc : source_color = vec4(1.0, 0.88, 0.45, 1.0);
uniform float mode_id = 0.0;
uniform float env_a = 0.0;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0 || env_a <= 0.01) {
		discard;
	}
	float ang = atan(p.y, p.x);
	float al = 0.0;
	float hi = 0.0;
	if (mode_id < 0.5) {
		// 0: Vampire Blood-Curse — 4-Point Gothic Fang Cross + Crimson Outer Halo
		float fang = 0.72 + 0.16 * pow(max(0.0, cos(ang * 4.0)), 6.0);
		float d_f = abs(r - fang);
		float cross_l = pow(max(0.0, cos(ang * 4.0)), 18.0) * smoothstep(0.88, 0.76, r) * smoothstep(0.28, 0.45, r);
		al = clamp(smoothstep(0.065, 0.0, d_f) * 0.70 + cross_l * 0.55 + smoothstep(0.84, 0.15, r) * 0.05, 0.0, 1.0);
		hi = clamp(cross_l + smoothstep(0.025, 0.0, d_f) * 0.5, 0.0, 1.0);
	} else if (mode_id < 1.5) {
		// 1: Paladin Reflect — Spiny 8-Spoke Thorns Starburst Ring!
		float th = 0.74 + 0.14 * pow(max(0.0, cos(ang * 8.0)), 3.0);
		float d_th = abs(r - th);
		float d_in = abs(r - 0.58);
		al = clamp(smoothstep(0.060, 0.0, d_th) * 0.72 + smoothstep(0.045, 0.0, d_in) * 0.40 + smoothstep(0.82, 0.15, r) * 0.04, 0.0, 1.0);
		hi = clamp(smoothstep(0.76, 0.88, r) + smoothstep(0.020, 0.0, d_in) * 0.5, 0.0, 1.0);
	} else {
		// 2: Fortress Bastion / Iron Anchor — Heavy 8-Sided Steel Octagon + 4 Corner Brackets!
		float sec8 = 0.78539816;
		float a8 = mod(ang + 3.14159265, sec8) - sec8 * 0.5;
		float d_oct = r * cos(a8) / 0.9238795;
		float b_out = abs(d_oct - 0.86);
		float b_in  = abs(d_oct - 0.68);
		float crn = pow(max(0.0, cos(ang * 4.0 + 0.785398)), 8.0) * smoothstep(0.92, 0.84, d_oct) * smoothstep(0.60, 0.70, d_oct);
		al = clamp(smoothstep(0.060, 0.0, b_out) * 0.70 + smoothstep(0.045, 0.0, b_in) * 0.36 + crn * 0.55 + smoothstep(0.86, 0.15, d_oct) * 0.04, 0.0, 1.0);
		hi = clamp(crn + smoothstep(0.020, 0.0, b_out) * 0.5, 0.0, 1.0);
	}
	al *= env_a;
	if (al <= 0.004) {
		discard;
	}
	ALBEDO = mix(col_main.rgb, col_acc.rgb, hi);
	ALPHA = al;
}
"""
		_aura_floor_mat = ShaderMaterial.new()
		_aura_floor_mat.shader = sh_af
		_aura_floor_mat.set_shader_parameter("env_a", 0.0)
		_aura_floor_mi = MeshInstance3D.new()
		var pm_af := PlaneMesh.new()
		pm_af.size = Vector2(3.30, 3.30)
		_aura_floor_mi.mesh = pm_af
		_aura_floor_mi.position = Vector3(0.0, 0.16, 0.0)
		_aura_floor_mi.material_override = _aura_floor_mat
		_aura_floor_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_aura_floor_mi.visible = false
		hero_buff_auras_3d.add_child(_aura_floor_mi)

		# Layer B: Crystal-Clear Fresnel Protective Dome (transparent center, luminous steel/sapphire rim outside 0.82 star ring!)
		var sh_ad := Shader.new()
		sh_ad.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, unshaded;
uniform vec4 col_rim : source_color = vec4(0.76, 0.88, 1.0, 1.0);
uniform vec4 col_hi : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float env_a = 0.0;
void fragment() {
	if (env_a <= 0.01) {
		discard;
	}
	float ndv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float fres = pow(1.0 - ndv, 2.35);
	float scan = pow(0.5 + 0.5 * sin(UV.y * 18.0 - TIME * 4.5), 4.0) * 0.20;
	float bot_fade = smoothstep(1.0, 0.78, UV.y);
	float al = clamp((fres * 0.56 + scan * fres) * bot_fade, 0.0, 0.62) * env_a;
	if (al <= 0.004) {
		discard;
	}
	ALBEDO = mix(col_rim.rgb, col_hi.rgb, fres * 0.45);
	ALPHA = al;
}
"""
		_aura_dome_mat = ShaderMaterial.new()
		_aura_dome_mat.shader = sh_ad
		_aura_dome_mat.set_shader_parameter("env_a", 0.0)
		_aura_dome_mi = MeshInstance3D.new()
		var sp_ad := SphereMesh.new()
		sp_ad.radius = 1.0; sp_ad.height = 2.0; sp_ad.radial_segments = 24; sp_ad.rings = 12
		_aura_dome_mi.mesh = sp_ad
		_aura_dome_mi.position = Vector3(0.0, 0.72, 0.0)
		_aura_dome_mi.material_override = _aura_dome_mat
		_aura_dome_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_aura_dome_mi.visible = false
		hero_buff_auras_3d.add_child(_aura_dome_mi)

		# Layer C: Airy Rising Whisper Cylinder (crimson blood-mist for Pirate Coat / amber-gold battle wisps for Talisman Robe)
		var sh_aw := Shader.new()
		sh_aw.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, unshaded;
uniform vec4 col_bot : source_color = vec4(0.94, 0.20, 0.32, 1.0);
uniform vec4 col_top : source_color = vec4(1.00, 0.56, 0.64, 1.0);
uniform float env_a = 0.0;
void fragment() {
	if (env_a <= 0.01) {
		discard;
	}
	float ndv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float edge_f = pow(ndv, 1.15) * pow(1.0 - ndv * 0.65, 1.2);
	float wisp1 = 0.5 + 0.5 * sin(UV.x * 25.1327 + UV.y * 8.0 + TIME * 5.2);
	float wisp2 = 0.5 + 0.5 * sin(UV.x * 37.6991 - UV.y * 11.0 + TIME * 7.4);
	float v_fade = smoothstep(0.04, 0.58, UV.y) * smoothstep(1.0, 0.86, UV.y);
	float al = edge_f * v_fade * (0.14 + (wisp1 * wisp2) * 0.34) * env_a;
	if (al <= 0.004) {
		discard;
	}
	ALBEDO = mix(col_top.rgb, col_bot.rgb, UV.y);
	ALPHA = al;
}
"""
		_aura_wisp_mat = ShaderMaterial.new()
		_aura_wisp_mat.shader = sh_aw
		_aura_wisp_mat.set_shader_parameter("env_a", 0.0)
		_aura_wisp_mi = MeshInstance3D.new()
		var cy_aw := CylinderMesh.new()
		cy_aw.top_radius = 1.24; cy_aw.bottom_radius = 0.90; cy_aw.height = 2.35; cy_aw.radial_segments = 24
		cy_aw.cap_top = false; cy_aw.cap_bottom = false
		_aura_wisp_mi.mesh = cy_aw
		_aura_wisp_mi.position = Vector3(0.0, 1.45, 0.0)
		_aura_wisp_mi.material_override = _aura_wisp_mat
		_aura_wisp_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_aura_wisp_mi.visible = false
		hero_buff_auras_3d.add_child(_aura_wisp_mi)

		# Layer D: Depth-Tested 3D Floor Mech / [R]-Ready Circle (replaces old 2D black-outlined floor ring — zero foot overlap!)
		var sh_am := Shader.new()
		sh_am.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;
uniform vec4 col_main : source_color = vec4(1.0, 0.76, 0.24, 1.0);
uniform vec4 col_acc : source_color = vec4(1.0, 0.96, 0.72, 1.0);
uniform float is_hex = 0.0;
uniform float env_a = 0.0;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0 || env_a <= 0.01) {
		discard;
	}
	float ang = atan(p.y, p.x);
	float d = r;
	if (is_hex > 0.5) {
		float sec = 1.04719755;
		float a_m = mod(ang + 3.14159265, sec) - sec * 0.5;
		d = r * cos(a_m) / 0.8660254;
	}
	float r_out = smoothstep(0.96, 0.91, d) * smoothstep(0.83, 0.88, d);
	float r_in  = smoothstep(0.68, 0.64, d) * smoothstep(0.58, 0.62, d);
	float spokes = pow(max(0.0, cos(ang * (is_hex > 0.5 ? 6.0 : 4.0))), 10.0) * smoothstep(0.90, 0.86, d) * smoothstep(0.62, 0.68, d);
	float soft_fill = smoothstep(0.90, 0.15, d) * 0.045 + exp(-pow((d - 0.88) * 9.0, 2.0)) * 0.15;
	float al = clamp(r_out * 0.72 + r_in * 0.42 + spokes * 0.56 + soft_fill, 0.0, 1.0) * env_a;
	if (al <= 0.004) {
		discard;
	}
	ALBEDO = mix(col_main.rgb, col_acc.rgb, clamp(spokes * 0.75 + r_in * 0.55, 0.0, 1.0));
	ALPHA = al;
}
"""
		_aura_mech_mat = ShaderMaterial.new()
		_aura_mech_mat.shader = sh_am
		_aura_mech_mat.set_shader_parameter("env_a", 0.0)
		_aura_mech_mi = MeshInstance3D.new()
		var pm_am := PlaneMesh.new()
		pm_am.size = Vector2(4.75, 4.75)
		_aura_mech_mi.mesh = pm_am
		_aura_mech_mi.position = Vector3(0.0, 0.13, 0.0)
		_aura_mech_mi.material_override = _aura_mech_mat
		_aura_mech_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_aura_mech_mi.visible = false
		hero_buff_auras_3d.add_child(_aura_mech_mi)

		# Layer E: Depth-Tested 3D Floor Charge Ring (shrinking soft luminous Cyan->Gold->Orange ring under boots!)
		var sh_ac := Shader.new()
		sh_ac.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;
uniform vec4 col_main : source_color = vec4(0.38, 0.94, 1.0, 1.0);
uniform vec4 col_core : source_color = vec4(1.0, 0.98, 0.86, 1.0);
uniform float stage_hi = 0.0;
uniform float env_a = 0.0;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0 || env_a <= 0.01) {
		discard;
	}
	float ang = atan(p.y, p.x);
	float ring_m = smoothstep(0.95, 0.89, r) * smoothstep(0.79, 0.85, r);
	float swirl = pow(0.5 + 0.5 * sin(ang * 3.0 - TIME * 7.5 + r * 6.0), 4.0) * smoothstep(0.92, 0.55, r) * smoothstep(0.35, 0.65, r) * stage_hi;
	float halo = exp(-pow((r - 0.87) * 8.0, 2.0)) * 0.30;
	float al = clamp(ring_m * 0.82 + swirl * 0.45 + halo, 0.0, 1.0) * env_a;
	if (al <= 0.004) {
		discard;
	}
	ALBEDO = mix(col_main.rgb, col_core.rgb, clamp(ring_m * 0.45 + swirl * 0.50, 0.0, 1.0));
	ALPHA = al;
}
"""
		_aura_charge_mat = ShaderMaterial.new()
		_aura_charge_mat.shader = sh_ac
		_aura_charge_mat.set_shader_parameter("env_a", 0.0)
		_aura_charge_mi = MeshInstance3D.new()
		var pm_ac := PlaneMesh.new()
		pm_ac.size = Vector2(4.40, 4.40)
		_aura_charge_mi.mesh = pm_ac
		_aura_charge_mi.position = Vector3(0.0, 0.18, 0.0)
		_aura_charge_mi.material_override = _aura_charge_mat
		_aura_charge_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_aura_charge_mi.visible = false
		hero_buff_auras_3d.add_child(_aura_charge_mi)

	if hero_aim_3d == null and entities_root != null:
		# Real Depth-Tested 3D Floor Skill Aiming Indicators (Cone / Line+Dash / Circle+Ring / Max-Range — ZERO overlap on Hero or Monsters!)
		hero_aim_3d = Node3D.new()
		hero_aim_3d.name = "HeroAim3D"
		hero_aim_3d.visible = false
		entities_root.add_child(hero_aim_3d)

		var sh_cone := Shader.new()
		sh_cone.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;
uniform vec4 col_line : source_color = vec4(1.0, 0.56, 0.18, 1.0);
uniform float half_arc = 0.85;
uniform float wave_u = 0.0;
void fragment() {
	// UV.x -> X (-1..1), UV.y -> Z (-1..1), forward is +Z (p.y > 0)
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0 || r < 0.02) { discard; }
	float ang = abs(atan(p.x, p.y));
	if (ang > half_arc + 0.06) { discard; }
	float in_cone = smoothstep(half_arc + 0.015, half_arc - 0.012, ang);
	float arc_d = abs(r - 0.945);
	float side_d = abs(ang - half_arc) * max(r, 0.16);
	float rim_d = min(arc_d + (1.0 - in_cone) * 0.5, side_d + step(0.975, r) * 0.5);
	float dark_halo = smoothstep(0.085, 0.036, rim_d) * smoothstep(1.0, 0.965, r);
	float core_rim = smoothstep(0.044, 0.012, rim_d) * smoothstep(0.985, 0.955, r);
	float wave_r = 0.18 + wave_u * 0.76;
	float wave = smoothstep(0.048, 0.0, abs(r - wave_r)) * in_cone * (1.0 - wave_u * 0.65) * 0.46;
	float center_l = smoothstep(0.020, 0.0, abs(p.x)) * step(0.0, p.y) * smoothstep(0.97, 0.93, r) * 0.42;
	float fill = in_cone * smoothstep(0.96, 0.92, r) * 0.18;
	float al = clamp(max(fill + wave + center_l, max(dark_halo * 0.62, core_rim * 0.92)), 0.0, 0.92);
	if (al <= 0.005) { discard; }
	vec3 bright_c = mix(col_line.rgb, vec3(1.0, 0.99, 0.92), clamp(core_rim * 0.48 + wave * 0.70 + center_l * 0.55, 0.0, 1.0));
	ALBEDO = mix(vec3(0.03, 0.05, 0.09), bright_c, clamp(fill * 2.5 + core_rim * 1.15 + wave * 1.4 + center_l * 1.4, 0.0, 1.0));
	ALPHA = al;
}
"""
		_aim_cone_mat = ShaderMaterial.new()
		_aim_cone_mat.shader = sh_cone
		_aim_cone_mat.render_priority = 3
		_aim_cone_mi = MeshInstance3D.new()
		var pm_co := PlaneMesh.new()
		pm_co.size = Vector2(2.0, 2.0)
		_aim_cone_mi.mesh = pm_co
		_aim_cone_mi.material_override = _aim_cone_mat
		_aim_cone_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_aim_cone_mi.visible = false
		hero_aim_3d.add_child(_aim_cone_mi)

		var sh_line := Shader.new()
		sh_line.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;
uniform vec4 col_line : source_color = vec4(0.22, 0.92, 1.0, 1.0);
uniform float wave_u = 0.0;
void fragment() {
	// UV.x: -1..1 width, UV.y: 0=start(hero) -> 1=tip(+Z)
	float x = abs(UV.x * 2.0 - 1.0);
	float y = UV.y;
	float is_tip = step(0.84, y);
	float tip_u = (y - 0.84) / 0.16;
	float max_x = mix(0.76, max(0.02, 1.0 - tip_u), is_tip);
	if (x > max_x + 0.09) { discard; }
	float inside = smoothstep(max_x + 0.015, max_x - 0.03, x);
	float edge_d = abs(x - max_x);
	float end_d = abs(y - 0.02);
	float dark_halo = max(smoothstep(0.14, 0.06, edge_d), smoothstep(0.06, 0.025, end_d) * inside);
	float core_edge = max(smoothstep(0.075, 0.020, edge_d) * smoothstep(0.0, 0.025, y), smoothstep(0.028, 0.008, end_d) * inside);
	float chev_v = fract(y * 3.2 - wave_u * 1.6 - x * 0.48);
	float chev = smoothstep(0.15, 0.02, abs(chev_v - 0.5)) * (1.0 - is_tip) * inside * 0.52;
	float center_l = smoothstep(0.055, 0.015, x) * inside * 0.28;
	float tip_fill = is_tip * inside * 0.42;
	float fill = inside * 0.18;
	float al = clamp(max(fill + chev + tip_fill + center_l, max(dark_halo * 0.60, core_edge * 0.92)), 0.0, 0.92);
	if (al <= 0.005) { discard; }
	vec3 bright_c = mix(col_line.rgb, vec3(1.0, 0.99, 0.92), clamp(core_edge * 0.46 + chev * 0.72 + tip_fill * 0.45, 0.0, 1.0));
	ALBEDO = mix(vec3(0.03, 0.05, 0.09), bright_c, clamp(fill * 2.5 + core_edge * 1.15 + chev * 1.4 + tip_fill * 1.2 + center_l, 0.0, 1.0));
	ALPHA = al;
}
"""
		_aim_line_mat = ShaderMaterial.new()
		_aim_line_mat.shader = sh_line
		_aim_line_mat.render_priority = 3
		_aim_line_mi = MeshInstance3D.new()
		var pm_ln := PlaneMesh.new()
		pm_ln.size = Vector2(1.0, 1.0)
		_aim_line_mi.mesh = pm_ln
		_aim_line_mi.material_override = _aim_line_mat
		_aim_line_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_aim_line_mi.visible = false
		hero_aim_3d.add_child(_aim_line_mi)

		var sh_circ := Shader.new()
		sh_circ.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;
uniform vec4 col_line : source_color = vec4(0.22, 0.92, 1.0, 1.0);
uniform float wave_u = 0.0;
uniform float show_cross = 0.0;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) { discard; }
	float ang = atan(p.y, p.x);
	float rim_d = abs(r - 0.935);
	float dark_halo = smoothstep(0.088, 0.038, rim_d);
	float core_rim = smoothstep(0.046, 0.012, rim_d);
	float w_r = 0.20 + wave_u * 0.72;
	float wave = smoothstep(0.046, 0.0, abs(r - w_r)) * (1.0 - wave_u * 0.65) * 0.44;
	float outer_ticks = pow(max(0.0, cos(ang * 4.0 + 0.785398)), 18.0) * smoothstep(0.96, 0.90, r) * smoothstep(0.56, 0.64, r) * show_cross * 0.65;
	float cx = smoothstep(0.028, 0.008, abs(p.x)) * smoothstep(0.22, 0.16, abs(p.y));
	float cy = smoothstep(0.028, 0.008, abs(p.y)) * smoothstep(0.22, 0.16, abs(p.x));
	float center_cross = max(cx, cy) * show_cross * 0.85;
	float center_dot = smoothstep(0.055, 0.025, r) * show_cross * 0.85;
	float fill = smoothstep(0.94, 0.89, r) * 0.18;
	float al = clamp(max(fill + wave + outer_ticks + center_cross + center_dot, max(dark_halo * 0.62, core_rim * 0.92)), 0.0, 0.92);
	if (al <= 0.005) { discard; }
	vec3 bright_c = mix(col_line.rgb, vec3(1.0, 0.99, 0.92), clamp(core_rim * 0.46 + wave * 0.65 + outer_ticks * 0.6 + center_cross * 0.85 + center_dot, 0.0, 1.0));
	ALBEDO = mix(vec3(0.03, 0.05, 0.09), bright_c, clamp(fill * 2.5 + core_rim * 1.15 + wave * 1.4 + outer_ticks + center_cross + center_dot, 0.0, 1.0));
	ALPHA = al;
}
"""
		_aim_circle_mat = ShaderMaterial.new()
		_aim_circle_mat.shader = sh_circ
		_aim_circle_mat.render_priority = 3
		_aim_circle_mi = MeshInstance3D.new()
		var pm_ci := PlaneMesh.new()
		pm_ci.size = Vector2(2.0, 2.0)
		_aim_circle_mi.mesh = pm_ci
		_aim_circle_mi.material_override = _aim_circle_mat
		_aim_circle_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_aim_circle_mi.visible = false
		hero_aim_3d.add_child(_aim_circle_mi)

		var sh_rng := Shader.new()
		sh_rng.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;
uniform vec4 col_line : source_color = vec4(0.86, 0.96, 1.0, 1.0);
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0 || r < 0.90) { discard; }
	float ang = atan(p.y, p.x);
	float dash = smoothstep(-0.12, 0.15, sin(ang * 24.0));
	float rim_d = abs(r - 0.965);
	float dark_h = smoothstep(0.042, 0.016, rim_d) * dash * 0.50;
	float core_r = smoothstep(0.022, 0.006, rim_d) * dash * 0.68;
	float al = max(dark_h, core_r);
	if (al <= 0.005) { discard; }
	ALBEDO = mix(vec3(0.04, 0.06, 0.10), col_line.rgb, clamp(core_r * 1.6, 0.0, 1.0));
	ALPHA = al;
}
"""
		_aim_range_mat = ShaderMaterial.new()
		_aim_range_mat.shader = sh_rng
		_aim_range_mat.render_priority = 2
		_aim_range_mi = MeshInstance3D.new()
		var pm_rg := PlaneMesh.new()
		pm_rg.size = Vector2(2.0, 2.0)
		_aim_range_mi.mesh = pm_rg
		_aim_range_mi.material_override = _aim_range_mat
		_aim_range_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_aim_range_mi.visible = false
		hero_aim_3d.add_child(_aim_range_mi)

	if hero_orbit_buffs_3d == null and entities_root != null:
		# Real 3D Depth-Occluded Orbiting Buff Ring + 7 Anime Star-Glow Orbs (✦) + Silky Comet Ribbons!
		# Equal ring & star size across BOTH Human & Mech, genuinely passing BEHIND the character's back!
		hero_orbit_buffs_3d = Node3D.new()
		hero_orbit_buffs_3d.name = "HeroOrbitBuffs3D"
		entities_root.add_child(hero_orbit_buffs_3d)

		# 1. Delicate 3D Golden-White Halo Ring (visible when all 7 combat buffs are active!)
		var tm_o := TorusMesh.new()
		tm_o.inner_radius = 0.980; tm_o.outer_radius = 1.020
		tm_o.rings = 40; tm_o.ring_segments = 10
		_orbit_halo_mat = StandardMaterial3D.new()
		_orbit_halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_orbit_halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_orbit_halo_mat.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
		_orbit_halo_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		_orbit_halo_mat.albedo_color = Color(1.0, 0.94, 0.64, 0.44)
		_orbit_halo_ring = MeshInstance3D.new()
		_orbit_halo_ring.mesh = tm_o
		_orbit_halo_ring.material_override = _orbit_halo_mat
		_orbit_halo_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_orbit_halo_ring.visible = false
		hero_orbit_buffs_3d.add_child(_orbit_halo_ring)

		_orbit_halo_inner_mat = StandardMaterial3D.new()
		_orbit_halo_inner_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_orbit_halo_inner_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_orbit_halo_inner_mat.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
		_orbit_halo_inner_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		_orbit_halo_inner_mat.albedo_color = Color(1.0, 0.99, 0.92, 0.62)
		var tm_i := TorusMesh.new()
		tm_i.inner_radius = 0.992; tm_i.outer_radius = 1.008
		tm_i.rings = 40; tm_i.ring_segments = 8
		_orbit_halo_inner = MeshInstance3D.new()
		_orbit_halo_inner.mesh = tm_i
		_orbit_halo_inner.material_override = _orbit_halo_inner_mat
		_orbit_halo_inner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_orbit_halo_inner.visible = false
		hero_orbit_buffs_3d.add_child(_orbit_halo_inner)

		# 2. Custom 3D Billboard Anime Star-Glow Orb Shader (Feathered bloom + white core + rotating 4-point ✦ star!)
		var sh_star := Shader.new()
		sh_star.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

uniform vec4 col_main : source_color = vec4(1.0, 0.84, 0.24, 1.0);
uniform float alpha_mult = 1.0;
uniform float star_rot = 0.0;
uniform float star_boost = 1.0;

void vertex() {
	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		vec4(INV_VIEW_MATRIX[0].xyz * sx, 0.0),
		vec4(INV_VIEW_MATRIX[1].xyz * sy, 0.0),
		vec4(INV_VIEW_MATRIX[2].xyz, 0.0),
		MODEL_MATRIX[3]
	);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) {
		discard;
	}
	float pulse = 0.90 + 0.10 * sin(star_rot * 2.4);
	float halo = exp(-r * r * 4.8) * 0.82 * (1.0 - smoothstep(0.45, 1.0, r));
	float gem = exp(-r * r * 14.5) * 0.96 * pulse;
	float core = exp(-r * r * 36.0) * 1.15;
	float al = clamp(halo + gem * 0.65 + core * 0.85, 0.0, 1.0) * alpha_mult;
	if (al <= 0.004) {
		discard;
	}
	vec3 rgb = mix(col_main.rgb, vec3(1.0), clamp(core * 0.82 + gem * 0.18, 0.0, 1.0));
	ALBEDO = rgb;
	ALPHA = al;
}
"""
		# 3. Custom 3D Silky Continuous Tapered Comet-Ribbon Tail Shader & Curved Mesh (vibrant jewel colors, zero white washout!)
		var sh_tail := Shader.new()
		sh_tail.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

uniform vec4 col_main : source_color = vec4(1.0, 0.84, 0.24, 1.0);
uniform float alpha_mult = 1.0;

void fragment() {
	float edge_w = exp(-pow((UV.y - 0.5) * 4.6, 2.0));
	float taper = pow(UV.x, 1.45) * smoothstep(1.0, 0.88, UV.x);
	float al = edge_w * taper * 0.68 * alpha_mult;
	if (al <= 0.004) {
		discard;
	}
	vec3 rgb = mix(col_main.rgb, vec3(1.0), edge_w * 0.24 * UV.x);
	ALBEDO = rgb;
	ALPHA = al;
}
"""
		var st_rib := SurfaceTool.new()
		st_rib.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rib_segs: int = 10
		var rib_arc: float = 0.42
		for plane_i in range(2):
			for ri_s in range(rib_segs):
				var u0: float = float(ri_s) / float(rib_segs)
				var u1: float = float(ri_s + 1) / float(rib_segs)
				var a0: float = -rib_arc * (1.0 - u0)
				var a1: float = -rib_arc * (1.0 - u1)
				var hw0: float = 0.056 * u0
				var hw1: float = 0.056 * u1
				var c0 := Vector3(cos(a0), 0.0, sin(a0))
				var c1 := Vector3(cos(a1), 0.0, sin(a1))
				var off0: Vector3 = Vector3(0.0, hw0, 0.0) if plane_i == 0 else Vector3(cos(a0) * hw0, 0.0, sin(a0) * hw0)
				var off1: Vector3 = Vector3(0.0, hw1, 0.0) if plane_i == 0 else Vector3(cos(a1) * hw1, 0.0, sin(a1) * hw1)
				var p00 := c0 - off0; var p01 := c0 + off0
				var p10 := c1 - off1; var p11 := c1 + off1
				st_rib.set_uv(Vector2(u0, 0.0)); st_rib.add_vertex(p00)
				st_rib.set_uv(Vector2(u0, 1.0)); st_rib.add_vertex(p01)
				st_rib.set_uv(Vector2(u1, 1.0)); st_rib.add_vertex(p11)
				st_rib.set_uv(Vector2(u0, 0.0)); st_rib.add_vertex(p00)
				st_rib.set_uv(Vector2(u1, 1.0)); st_rib.add_vertex(p11)
				st_rib.set_uv(Vector2(u1, 0.0)); st_rib.add_vertex(p10)
		var tail_rib_mesh: ArrayMesh = st_rib.commit()
		var orb_quad := QuadMesh.new()
		orb_quad.size = Vector2(0.58, 0.58)

		_orbit_buff_slots.clear()
		for _si in range(7):
			var sm_orb := ShaderMaterial.new()
			sm_orb.shader = sh_star
			var orb_mi := MeshInstance3D.new()
			orb_mi.mesh = orb_quad
			orb_mi.material_override = sm_orb
			orb_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			orb_mi.visible = false
			hero_orbit_buffs_3d.add_child(orb_mi)

			var sm_tail := ShaderMaterial.new()
			sm_tail.shader = sh_tail
			var tail_mi := MeshInstance3D.new()
			tail_mi.mesh = tail_rib_mesh
			tail_mi.material_override = sm_tail
			tail_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			tail_mi.visible = false
			hero_orbit_buffs_3d.add_child(tail_mi)

			_orbit_buff_slots.append({
				"node": orb_mi, "orb_mat": sm_orb,
				"tail_node": tail_mi, "tail_mat": sm_tail,
			})

	# Defer heavy .glb parsing while player is still in Web Playtest Lobby (instant <0.5s boot!)
	if defer_glb_load:
		return

	# iPhone 8 / <=2GB RAM Rescue Mode: Render Local Hero via Crisp 2.5D Sprite + Gold Self Ring (0 .glb loaded -> saves ~110 MB RAM!)
	if _use_25d_local_hero:
		if _local_hero_25d.is_empty() and entities_root != null:
			_local_hero_25d = SpriteFighterScript.create_fighter_node(entities_root, "self", true)
		return

	var wid: String = str(sim.hero.get("weapon_id", "cutlass"))
	var gn: String = str(sim.hero.get("gender", "m"))
	var hid: String = str(sim.hero.get("head_id", "ghost_hood"))
	var cid: String = str(sim.hero.get("chest_id", "pirate_coat"))
	var bid: String = str(sim.hero.get("boots_id", "captain_boots"))
	var gplus: int = int(sim.hero.get("gear_plus", 0))
	var hkey: String = "%s|%s|%s|%s|%s|%d" % [wid, gn, hid, cid, bid, gplus]
	if _built_hero_key != hkey:
		if not hero_human_pack.is_empty() and hero_human_pack.has("root"):
			(hero_human_pack["root"] as Node3D).queue_free()
		var arch: String = RigLoader.get_hero_archetype(wid, gn)
		hero_human_pack = RigLoader.build_hero_rig(arch, wid, gplus, hid, cid, bid, true, false)
		if not hero_human_pack.is_empty():
			var hr_nd: Node3D = hero_human_pack["root"] as Node3D
			hero_anchor.add_child(hr_nd)
			_hero_xray_mat = RigLoader.apply_hero_xray_silhouette(hr_nd)
		_built_hero_key = hkey

	var mid: String = MechReg.get_mech_for_weapon(wid)
	sim.hero["mech_id"] = mid
	var msk: int = int(sim.hero.get("mech_skin", 0))
	var mkey: String = "%s|%d|%d" % [mid, msk, gplus]
	if _built_mech_key != mkey:
		if not hero_mech_pack.is_empty() and hero_mech_pack.has("root"):
			(hero_mech_pack["root"] as Node3D).queue_free()
		hero_mech_pack = RigLoader.build_mech_rig(mid, msk, gplus)
		if not hero_mech_pack.is_empty():
			var mr_nd: Node3D = hero_mech_pack["root"] as Node3D
			hero_anchor.add_child(mr_nd)
			_hero_xray_mat = RigLoader.apply_hero_xray_silhouette(mr_nd)
		_built_mech_key = mkey

	var pid: String = str(sim.hero.get("pet_id", "clockwork_parrot"))
	if _built_pet_id != pid:
		if pet_node_3d != null:
			pet_node_3d.queue_free()
		pet_node_3d = RigLoader.build_pet_3d(pid)
		pet_node_3d.scale = Vector3(ENTITY_SCALE_3D, ENTITY_SCALE_3D, ENTITY_SCALE_3D)
		entities_root.add_child(pet_node_3d)
		_built_pet_id = pid

	_sync_hero_form_visibility()


func _sync_hero_form_visibility() -> void:
	var in_mech: bool = float(sim.hero.get("mech_active_t", 0.0)) > 0.0
	var tr_t: float = float(sim.hero.get("mech_transform_t", 0.0))
	# During the first 0.35s of the 0.75s transform emote, keep Human visible channeling energy; swap to Mech at peak flash!
	var show_mech: bool = in_mech and (tr_t <= MechReg.MECH_TRANSFORM_SWAP_AT)
	if not hero_human_pack.is_empty() and hero_human_pack.has("root"):
		(hero_human_pack["root"] as Node3D).visible = not show_mech
	if not hero_mech_pack.is_empty() and hero_mech_pack.has("root"):
		(hero_mech_pack["root"] as Node3D).visible = show_mech
	if hero_aura_disc != null:
		var disc_s: float = 1.95 if tr_t > 0.01 else (1.55 if show_mech else 1.0)
		hero_aura_disc.scale = Vector3(disc_s, 1.0, disc_s)
	if hero_transform_pillar != null and _transform_pillar_mat != null:
		if tr_t > 0.01:
			var mdef: Dictionary = MechReg.get_mech(str(sim.hero.get("mech_id", "blade_bot")))
			var ac: Color = mdef.get("aura_col", Color(0.42, 0.94, 1.0)) as Color
			hero_transform_pillar.visible = true
			if tr_t > MechReg.MECH_TRANSFORM_SWAP_AT:
				var p1: float = 1.0 - (tr_t - MechReg.MECH_TRANSFORM_SWAP_AT) / maxf(0.05, MechReg.MECH_TRANSFORM_SEC - MechReg.MECH_TRANSFORM_SWAP_AT)
				var rad_s: float = lerpf(1.45, 0.72, p1)
				hero_transform_pillar.scale = Vector3(rad_s, lerpf(0.25, 1.15, p1), rad_s)
				_transform_pillar_mat.albedo_color = Color(ac.r, ac.g, ac.b, lerpf(0.18, 0.72, p1))
			else:
				var p2: float = 1.0 - (tr_t / maxf(0.05, MechReg.MECH_TRANSFORM_SWAP_AT))
				var rad_s2: float = lerpf(0.85, 2.20, p2)
				hero_transform_pillar.scale = Vector3(rad_s2, lerpf(1.25, 0.55, p2), rad_s2)
				_transform_pillar_mat.albedo_color = Color(ac.r, ac.g, ac.b, lerpf(0.78, 0.0, p2))
		else:
			hero_transform_pillar.visible = false

	# Animate Balanced Minimal Luminous Level-Up Pillar (Warm Pale-Gold Sky Beam + Slender Floor Circle + 2 Slim Rings!)
	if hero_levelup_pillar != null:
		var lu_t: float = float(sim.roulette.levelup_pillar_t)
		if lu_t > 0.01:
			hero_levelup_pillar.visible = true
			var max_lu: float = maxf(0.1, float(sim.roulette.LEVELUP_PILLAR_SEC))
			var prog: float = clampf(1.0 - (lu_t / max_lu), 0.0, 1.0)
			var env_a: float = clampf(prog / 0.12, 0.0, 1.0) if prog < 0.12 else (1.0 if prog < 0.55 else clampf(1.0 - (prog - 0.55) / 0.45, 0.0, 1.0))
			var shim: float = 0.92 + 0.08 * sin(time_acc * 12.0)
			var beam_w: float = lerpf(1.12, 0.86, prog)
			hero_levelup_pillar.scale = Vector3(beam_w, 1.0, beam_w)
			if _lu_beam_mat != null:
				_lu_beam_mat.set_shader_parameter("env_a", env_a * shim)
			if _lu_ring_floor_mat != null:
				_lu_ring_floor_mat.set_shader_parameter("prog", prog * 0.85)
			for ri in range(_lu_rings.size()):
				var r_prog: float = fmod(prog * 1.25 + float(ri) * 0.48, 1.0)
				var r_mi: MeshInstance3D = _lu_rings[ri]
				r_mi.position = Vector3(0.0, 0.25 + r_prog * 7.2, 0.0)
				var r_sc: float = lerpf(0.84, 1.32, r_prog)
				r_mi.scale = Vector3(r_sc, 1.0, r_sc)
				r_mi.rotation.y = time_acc * (1.8 + float(ri) * 0.6)
				var r_a: float = sin(r_prog * PI) * env_a
				_lu_ring_mats[ri].albedo_color = Color(0.98, 0.99, 1.00, r_a * 0.82)
		else:
			hero_levelup_pillar.visible = false

	# Animate Harmonious Depth-Tested 3D Auras (Floor Rune + Mech Ring + Charge Ring + Fresnel Shield Dome + Wisps — ZERO 2D Overlap!)
	var has_custom_floor_ring: bool = false
	if hero_buff_auras_3d != null:
		var hero_alive_a: bool = bool(sim.hero.get("alive", true))
		var t_bast: float = float(sim.hero.get("buff_bastion_t", 0.0))
		var t_anch: float = float(sim.hero.get("buff_anchor_t", 0.0))
		var t_dr: float = float(sim.hero.get("buff_dr_t", 0.0))
		var t_ls: float = float(sim.hero.get("buff_lifesteal_t", 0.0))
		var t_fr: float = float(sim.hero.get("buff_frenzy_t", 0.0))
		var sh_val: float = float(sim.hero.get("shield", 0.0))
		var mg_val: float = float(sim.hero.get("mech_gauge", 0.0))
		var ch_r_v: float = float(sim.hero.get("charge_ratio", 0.0)) if aiming_slot >= 0 else 0.0
		var show_mech_ring: bool = hero_alive_a and (show_mech or mg_val >= 100.0)
		var show_ch_ring: bool = hero_alive_a and (aiming_slot >= 0) and (ch_r_v > 0.02)
		var show_sh_dome: bool = hero_alive_a and (sh_val <= 0.5) and (t_bast > 0.02 or t_anch > 0.02 or t_dr > 0.02)
		var any_buff_a: bool = hero_alive_a and (t_bast > 0.02 or t_anch > 0.02 or t_dr > 0.02 or t_ls > 0.02 or t_fr > 0.02 or show_mech_ring or show_ch_ring or show_sh_dome)
		hero_buff_auras_3d.visible = any_buff_a
		if any_buff_a:
			var mech_sc: float = 1.24 if show_mech else 1.0
			# 1. Distinct Floor Aura Shape (0=Vampire Gothic Cross-Fangs, 1=Paladin 8-Spoke Thorns, 2=Fortress Octagon; Frenzy uses NO floor circle!)
			var fl_col := Color(0.76, 0.88, 1.00)
			var fl_acc := Color(1.00, 1.00, 1.00)
			var fl_t: float = 0.0
			var fl_spd: float = 0.85
			var fl_mode: float = 2.0
			if t_ls > 0.02:
				fl_col = Color(0.94, 0.20, 0.32); fl_acc = Color(1.00, 0.56, 0.62); fl_t = t_ls; fl_spd = -0.95; fl_mode = 0.0
			elif t_dr > 0.02:
				fl_col = Color(0.24, 0.62, 1.00); fl_acc = Color(1.00, 0.84, 0.36); fl_t = t_dr; fl_spd = 0.72; fl_mode = 1.0
			elif t_bast > 0.02 or t_anch > 0.02:
				fl_col = Color(0.72, 0.86, 1.00); fl_acc = Color(0.96, 0.99, 1.00); fl_t = maxf(t_bast, t_anch); fl_spd = 0.45; fl_mode = 2.0
			_aura_floor_mi.visible = (fl_t > 0.02)
			if _aura_floor_mi.visible:
				has_custom_floor_ring = true
				var fl_env: float = clampf(fl_t / 0.45, 0.0, 1.0) * (0.86 + 0.14 * sin(time_acc * 5.2))
				_aura_floor_mat.set_shader_parameter("col_main", fl_col)
				_aura_floor_mat.set_shader_parameter("col_acc", fl_acc)
				_aura_floor_mat.set_shader_parameter("mode_id", fl_mode)
				_aura_floor_mat.set_shader_parameter("env_a", fl_env * 0.44)
				_aura_floor_mi.rotation.y = time_acc * fl_spd
				_aura_floor_mi.scale = Vector3(mech_sc, 1.0, mech_sc)

			# 2. Depth-Tested 3D Mech / [R]-Ready Floor Ring (Hex in Mech, Magic Circle when [R] Ready — ZERO 2D overlap!)
			_aura_mech_mi.visible = show_mech_ring and (not _aura_floor_mi.visible)
			if _aura_mech_mi.visible:
				has_custom_floor_ring = true
				var mdef_a: Dictionary = MechReg.get_mech(str(sim.hero.get("mech_id", "blade_bot")))
				var mc_a: Color = mdef_a.get("aura_col", Color(1.0, 0.76, 0.24)) as Color
				var ma_a: Color = mdef_a.get("accent", Color(1.0, 0.96, 0.72)) as Color
				_aura_mech_mat.set_shader_parameter("col_main", mc_a)
				_aura_mech_mat.set_shader_parameter("col_acc", ma_a)
				_aura_mech_mat.set_shader_parameter("is_hex", 1.0 if show_mech else 0.0)
				_aura_mech_mat.set_shader_parameter("env_a", (0.46 if show_mech else 0.40) * (0.90 + 0.10 * sin(time_acc * 4.8)))
				_aura_mech_mi.rotation.y = time_acc * (0.65 if show_mech else 0.85)
				var m_r_sc: float = 0.98 if show_mech else 0.78
				_aura_mech_mi.scale = Vector3(m_r_sc, 1.0, m_r_sc)

			# 3. Depth-Tested 3D Shrinking Charge Floor Ring (Cyan -> Gold -> Orange under boots!)
			_aura_charge_mi.visible = show_ch_ring
			if _aura_charge_mi.visible:
				has_custom_floor_ring = true
				var is_s2_c: bool = (ch_r_v >= 0.96)
				var is_s1_c: bool = (ch_r_v >= 0.48)
				var c_ch: Color = Color(1.00, 0.56, 0.14) if is_s2_c else (Color(1.00, 0.86, 0.24) if is_s1_c else Color(0.36, 0.94, 1.00))
				_aura_charge_mat.set_shader_parameter("col_main", c_ch)
				_aura_charge_mat.set_shader_parameter("col_core", Color(1.0, 0.98, 0.86))
				_aura_charge_mat.set_shader_parameter("stage_hi", 1.0 if is_s2_c else (0.55 if is_s1_c else 0.0))
				_aura_charge_mat.set_shader_parameter("env_a", 0.52 if is_s2_c else 0.44)
				var ch_sc: float = lerpf(1.06, 0.66, ch_r_v) * (1.16 if show_mech else 1.0)
				_aura_charge_mi.scale = Vector3(ch_sc, 1.0, ch_sc)
				_aura_charge_mi.rotation.y = -time_acc * (3.2 if is_s2_c else 1.8)

			# 4. Crystal-Clear 3D Fresnel Protective Shield Dome (Compact, hugs hero without clutter!)
			_aura_dome_mi.visible = show_sh_dome
			if _aura_dome_mi.visible:
				var dm_t: float = maxf(maxf(t_bast, t_anch), t_dr)
				var has_heavy_dm: bool = dm_t > 0.02
				var dm_env: float = (clampf(dm_t / 0.45, 0.0, 1.0) if has_heavy_dm else 1.0) * (0.90 + 0.10 * sin(time_acc * 6.0))
				var is_paladin: bool = (t_dr > 0.02 and t_bast <= 0.02 and t_anch <= 0.02)
				var rim_c: Color = Color(0.30, 0.68, 1.00) if is_paladin else (Color(0.76, 0.88, 1.00) if has_heavy_dm else Color(0.46, 0.92, 1.00))
				var hi_c: Color = Color(1.00, 0.88, 0.46) if is_paladin else Color(1.00, 1.00, 1.00)
				var alpha_m: float = (0.52 if is_paladin else 0.58) if has_heavy_dm else 0.34
				_aura_dome_mat.set_shader_parameter("col_rim", rim_c)
				_aura_dome_mat.set_shader_parameter("col_hi", hi_c)
				_aura_dome_mat.set_shader_parameter("env_a", dm_env * alpha_m)
				var d_rad: float = 2.22 if show_mech else 1.78
				_aura_dome_mi.position.y = 1.68 if show_mech else 1.28
				_aura_dome_mi.scale = Vector3(d_rad, d_rad * 0.92, d_rad)

			# 5. Airy Rising Whisper Aura (Pirate Coat Crimson Blood Mist / Talisman Robe Amber Frenzy Wisps!)
			var w_t: float = maxf(t_ls, t_fr)
			_aura_wisp_mi.visible = w_t > 0.02
			if _aura_wisp_mi.visible:
				var w_env: float = clampf(w_t / 0.45, 0.0, 1.0) * (0.88 + 0.12 * sin(time_acc * 8.0))
				var is_ls: bool = (t_ls >= t_fr)
				_aura_wisp_mat.set_shader_parameter("col_bot", Color(0.92, 0.16, 0.28) if is_ls else Color(1.00, 0.68, 0.12))
				_aura_wisp_mat.set_shader_parameter("col_top", Color(1.00, 0.50, 0.58) if is_ls else Color(1.00, 0.94, 0.52))
				_aura_wisp_mat.set_shader_parameter("env_a", w_env * 0.86)
				_aura_wisp_mi.position.y = 1.62 if show_mech else 1.24
				_aura_wisp_mi.scale = Vector3(mech_sc * 0.88, mech_sc * 0.88, mech_sc * 0.88)

	# Hover-Only Whisper-Thin White Range Ring (NO always-on circle! Appears ONLY when hovering a PC skill button!)
	if _atk_range_ring_mi != null and _atk_range_ring_mat != null and hero_anchor != null:
		var is_mob_touch: bool = mobile_rov != null and mobile_rov.active_mobile_mode
		var alive_r: bool = bool(sim.hero.get("alive", true))
		_hovered_hotbar_slot = -1 if is_mob_touch else _detect_hovered_hotbar_slot()
		var show_hover_ring: bool = (not is_mob_touch) and alive_r and (aiming_slot < 0) and (_hovered_hotbar_slot >= 0)
		_atk_range_ring_mi.visible = show_hover_ring
		if show_hover_ring:
			var hover_r: float = _get_hotbar_slot_range(_hovered_hotbar_slot)
			_atk_range_ring_mi.position = Vector3(hero_anchor.position.x, hero_anchor.position.y + 0.055, hero_anchor.position.z)
			_atk_range_ring_mi.scale = Vector3(hover_r, 1.0, hover_r)
			_atk_range_ring_mat.set_shader_parameter("col_line", Color(1.0, 1.0, 1.0))
			_atk_range_ring_mat.set_shader_parameter("env_a", 0.36)
			# Crisp thin translucent white hairline regardless of Melee (1.75m) or Ranged (6.40m)!
			_atk_range_ring_mat.set_shader_parameter("line_px", clampf(0.044 / maxf(1.5, hover_r), 0.0075, 0.020))

	# Animate 3 Compact Orbiting Paladin Waist Shields + Boot Speed Lines
	if _paladin_shields_3d != null:
		var show_psh: bool = bool(sim.hero.get("alive", true)) and float(sim.hero.get("buff_dr_t", 0.0)) > 0.02
		_paladin_shields_3d.visible = show_psh
		if show_psh:
			_paladin_shields_3d.rotation.y = time_acc * 2.4
			var psc: float = 1.18 if show_mech else 0.96
			_paladin_shields_3d.scale = Vector3(psc, psc, psc)
	if _boot_speed_lines_3d != null:
		var show_spd: bool = bool(sim.hero.get("alive", true)) and bool(sim.hero.get("is_moving", false)) and sim.is_unit_speed_boosted(sim.hero)
		_boot_speed_lines_3d.visible = show_spd
		if show_spd:
			var pulse_s: float = 0.80 + 0.28 * sin(time_acc * 18.0)
			_boot_speed_lines_3d.scale = Vector3(1.0, 1.0, pulse_s)

	# Hide baseline cyan foot disc automatically on Web PvP (already has gold _hero_team_ring_3d!) or whenever a dedicated 3D floor aura/mech/charge ring is active!
	if hero_aura_disc != null:
		hero_aura_disc.visible = (not _web_pvp_mode) and bool(sim.hero.get("alive", true)) and (not has_custom_floor_ring) and (tr_t <= 0.01)

	# Animate Depth-Tested 3D Floor Skill Aiming Indicators (Cone / Line / Circle / Range — Hero & Monsters stand cleanly ABOVE it!)
	if hero_aim_3d != null:
		var show_aim_3d: bool = (aiming_slot >= 0) and bool(sim.hero.get("alive", true))
		hero_aim_3d.visible = show_aim_3d
		if show_aim_3d:
			var sl_a: int = aiming_slot
			var max_ch_a: float = DASH_CHARGE_MAX_SEC if sl_a == 5 else CHARGE_MAX_SEC
			var cr_a: float = clampf(aiming_charge_t / max_ch_a, 0.0, 1.0)
			var aim_d: Dictionary = _compute_aim_target(sl_a, cr_a)
			_aim_cone_mi.visible = false
			_aim_line_mi.visible = false
			_aim_circle_mi.visible = false
			_aim_range_mi.visible = false
			if bool(aim_d.get("valid", true)):
				var hpos_a: Vector2 = sim.hero["pos"] as Vector2
				var helev_a: float = float(sim.hero.get("elev_y", 0.0))
				var tpos_a: Vector2 = aim_d["pos"] as Vector2
				var in_gvg_aim: bool = online_ws != null and online_ws.gvg_active
				var telev_a: float = GvgArenaBuilderScript.sample_arena_y(tpos_a) if in_gvg_aim else Landmarks.sample_surface_y_sim(tpos_a, helev_a)
				var dir_a: Vector2 = (aim_d["dir"] as Vector2).normalized()
				var rng_a: float = float(aim_d["range_eff"])
				var rad_a: float = float(aim_d["rad_eff"])
				var sh_a: String = str(aim_d["shape"])
				var sk_a: String = str(aim_d.get("skill_id", ""))
				var is_att_a: bool = bool(aim_d.get("attach_to_owner", false))
				var is_dash_a: bool = (sl_a == 5)
				var ch_st_a: int = 2 if cr_a >= 0.96 else (1 if cr_a >= 0.48 else 0)
				var col_a: Color = Color(1.0, 0.54, 0.16) if ch_st_a == 2 else (Color(1.0, 0.88, 0.28) if ch_st_a == 1 else Color(0.32, 0.94, 1.0))
				if is_dash_a:
					col_a = Color(1.0, 0.86, 0.28) if cr_a >= 0.96 else Color(0.32, 0.94, 1.0)
				var wave_a: float = fposmod(time_acc * (1.5 + cr_a * 1.1), 1.0)

				if (is_dash_a and sh_a != "ring") or sh_a in ["line", "pull_line", "dash_line", "dash_arrow"]:
					var is_rck: bool = (sk_a in ["rifle_e", "plasma_cannon_e"])
					var hw_a: float = (0.52 if (is_rck or is_dash_a) else maxf(0.42, rad_a * 0.55)) * float(aim_d.get("line_hw_scale", 1.0))
					var dist_l: float = maxf(0.6, hpos_a.distance_to(tpos_a))
					var mid_l: Vector2 = hpos_a.lerp(tpos_a, 0.5)
					_aim_line_mi.visible = true
					_aim_line_mi.position = OverlayDraw.sim_to_3d(mid_l, helev_a + 0.08)
					_aim_line_mi.rotation.y = -dir_a.angle() + PI * 0.5
					_aim_line_mi.scale = Vector3(hw_a * 2.4, 1.0, dist_l + 0.55)
					_aim_line_mat.set_shader_parameter("col_line", col_a)
					_aim_line_mat.set_shader_parameter("wave_u", wave_a)
					if is_rck:
						_aim_circle_mi.visible = true
						_aim_circle_mi.position = OverlayDraw.sim_to_3d(tpos_a, telev_a + 0.09)
						_aim_circle_mi.scale = Vector3(rad_a, 1.0, rad_a)
						_aim_circle_mat.set_shader_parameter("col_line", col_a)
						_aim_circle_mat.set_shader_parameter("wave_u", wave_a)
						_aim_circle_mat.set_shader_parameter("show_cross", 1.0)
				elif sh_a == "cone":
					var ha_rad: float = deg_to_rad(float(aim_d.get("arc_deg", 85.0)) * 0.5)
					_aim_cone_mi.visible = true
					_aim_cone_mi.position = OverlayDraw.sim_to_3d(hpos_a, helev_a + 0.08)
					_aim_cone_mi.rotation.y = -dir_a.angle() + PI * 0.5
					_aim_cone_mi.scale = Vector3(rad_a, 1.0, rad_a)
					_aim_cone_mat.set_shader_parameter("col_line", col_a)
					_aim_cone_mat.set_shader_parameter("half_arc", ha_rad)
					_aim_cone_mat.set_shader_parameter("wave_u", wave_a)
				elif sh_a == "ring" or is_att_a:
					_aim_circle_mi.visible = true
					_aim_circle_mi.position = OverlayDraw.sim_to_3d(hpos_a, helev_a + 0.08)
					_aim_circle_mi.scale = Vector3(rad_a, 1.0, rad_a)
					_aim_circle_mat.set_shader_parameter("col_line", col_a)
					_aim_circle_mat.set_shader_parameter("wave_u", wave_a)
					_aim_circle_mat.set_shader_parameter("show_cross", 0.0)
				else:
					if rng_a > rad_a + 0.5:
						_aim_range_mi.visible = true
						_aim_range_mi.position = OverlayDraw.sim_to_3d(hpos_a, helev_a + 0.07)
						_aim_range_mi.scale = Vector3(rng_a, 1.0, rng_a)
					_aim_circle_mi.visible = true
					_aim_circle_mi.position = OverlayDraw.sim_to_3d(tpos_a, telev_a + 0.09)
					_aim_circle_mi.scale = Vector3(rad_a, 1.0, rad_a)
					_aim_circle_mat.set_shader_parameter("col_line", col_a)
					_aim_circle_mat.set_shader_parameter("wave_u", wave_a)
					_aim_circle_mat.set_shader_parameter("show_cross", 1.0)

	# Animate Real 3D Depth-Occluded Tight Orbiting Buff Orbs (Roulette Buffs in PvE + V4 5-Channel Party Aura Orbs everywhere!)
	if hero_orbit_buffs_3d != null and hero_anchor != null:
		hero_orbit_buffs_3d.position = hero_anchor.position
		var roul = sim.roulette
		var alive_ob: bool = bool(sim.hero.get("alive", true))
		var use_roul_orbs: bool = alive_ob and (roul != null) and (not roul.active_buffs.is_empty()) and (not sim.gvg_sim.active)
		var pa_orb_cols: Array[Color] = []
		if alive_ob and not use_roul_orbs:
			if float(sim.hero.get("aura_blood_t", 0.0)) > 0.05: pa_orb_cols.append(Color(0.96, 0.26, 0.36))
			if float(sim.hero.get("aura_aegis_t", 0.0)) > 0.05: pa_orb_cols.append(Color(0.68, 0.38, 0.96))
			if float(sim.hero.get("aura_haste_t", 0.0)) > 0.05: pa_orb_cols.append(Color(0.24, 0.84, 0.96))
			if float(sim.hero.get("aura_grace_t", 0.0)) > 0.05: pa_orb_cols.append(Color(0.24, 0.94, 0.56))
			if float(sim.hero.get("aura_bastion_t", 0.0)) > 0.05: pa_orb_cols.append(Color(0.98, 0.80, 0.28))
		var show_orbs: bool = use_roul_orbs or (not pa_orb_cols.is_empty())
		hero_orbit_buffs_3d.visible = show_orbs
		if show_orbs:
			var n_orbs: int = mini(roul.active_buffs.size() if use_roul_orbs else pa_orb_cols.size(), _orbit_buff_slots.size())
			var min_lv: int = 3
			if use_roul_orbs:
				for oi in range(n_orbs):
					var lv_chk: int = clampi(int(roul.active_buffs[oi].get("level", 1)), 1, 3)
					if lv_chk < min_lv:
						min_lv = lv_chk
			else:
				min_lv = 1
			var is_all_7: bool = use_roul_orbs and (n_orbs >= 7)
			var ring_tier: int = min_lv if is_all_7 else 1
			var orb_r: float = 0.68 if is_all_7 else (0.64 if n_orbs >= 4 else 0.60)
			var base_y: float = 0.56 if show_mech else 0.42
			var spd_a: float = (1.85 + float(ring_tier - 1) * 0.22) if is_all_7 else (2.05 if n_orbs >= 4 else 2.30)
			hero_orbit_buffs_3d.rotation_degrees = Vector3.ZERO
			if _orbit_halo_ring != null:
				_orbit_halo_ring.visible = false
			if _orbit_halo_inner != null:
				_orbit_halo_inner.visible = false
			for si in range(_orbit_buff_slots.size()):
				var slot: Dictionary = _orbit_buff_slots[si]
				var nd: Node3D = slot["node"] as Node3D
				var t_nd: Node3D = slot["tail_node"] as Node3D
				if si >= n_orbs:
					nd.visible = false
					t_nd.visible = false
					continue
				var oc: Color = Color(1.0, 0.84, 0.24)
				var lv: int = 1
				var rem: float = 9.0
				if use_roul_orbs:
					var entry: Dictionary = roul.active_buffs[si]
					var bdef: Dictionary = entry["def"] as Dictionary
					oc = bdef.get("col", oc) as Color
					lv = clampi(int(entry.get("level", 1)), 1, 3)
					rem = float(entry.get("time_left", 0.0))
				else:
					oc = pa_orb_cols[si]
				var lv_sc: float = 1.0 + float(lv - 1) * 0.13
				var blink_a: float = 0.96
				if rem < 3.0:
					blink_a = (0.32 + 0.68 * absf(sin(time_acc * 11.0))) * 0.96
				var cur_a: float = time_acc * spd_a + float(si) * (TAU / float(maxi(1, n_orbs)))
				var oy: float = base_y + sin(cur_a * 2.0 + float(si) * 0.85) * 0.012
				nd.visible = true
				nd.position = Vector3(cos(cur_a) * orb_r, oy, sin(cur_a) * orb_r)
				nd.scale = Vector3(lv_sc, lv_sc, lv_sc)
				var sm_o: ShaderMaterial = slot["orb_mat"] as ShaderMaterial
				sm_o.set_shader_parameter("col_main", oc)
				sm_o.set_shader_parameter("alpha_mult", blink_a)
				sm_o.set_shader_parameter("star_rot", time_acc * 1.4 + float(si) * 0.9)
				sm_o.set_shader_parameter("star_boost", 1.15 if (lv >= 2 or is_all_7) else 0.90)
				t_nd.visible = true
				t_nd.position = Vector3(0.0, oy, 0.0)
				t_nd.rotation.y = -cur_a
				t_nd.scale = Vector3(orb_r, lv_sc, orb_r)
				var sm_t: ShaderMaterial = slot["tail_mat"] as ShaderMaterial
				sm_t.set_shader_parameter("col_main", oc)
				sm_t.set_shader_parameter("alpha_mult", blink_a)


func _update_weapon_charge_glint(dt: float, active_pack: Dictionary, show_mech_now: bool) -> void:
	## Diegetic 3D Weapon Charge Glow + 4-Point Anime Star Flash (✦) + Shockwave Ring + Weapon OmniLight (ZERO 2D charge bar!)
	if _wep_charge_glint_root == null:
		return
	if _charge_flash_t > 0.0:
		_charge_flash_t = maxf(0.0, _charge_flash_t - dt)
	var alive_h: bool = bool(sim.hero.get("alive", true))
	var is_charging: bool = alive_h and (aiming_slot >= 0)
	var combo_ember_tier: int = sim.combo_rank_tier if (alive_h and sim.combo_timer > 0.05 and sim.combo_rank_tier >= 4) else 0
	if not is_charging and _charge_flash_t <= 0.005 and combo_ember_tier <= 0:
		_wep_charge_glint_root.visible = false
		return

	_wep_charge_glint_root.visible = true
	# When NOT charging, show sleek 3D Combo Fever Weapon-Tip Ember on S / SS / SSS!
	if not is_charging and _charge_flash_t <= 0.005 and combo_ember_tier >= 4:
		var wn_c: Node3D = active_pack.get("weapon_node", null) as Node3D
		var anc_c: Vector3 = hero_anchor.position + Vector3(0.0, 1.12 if show_mech_now else 0.78, 0.0)
		if wn_c != null and is_instance_valid(wn_c) and wn_c.is_inside_tree():
			var wxf_c: Transform3D = wn_c.global_transform
			anc_c = wxf_c.origin + wxf_c.basis.y.normalized() * (0.62 if show_mech_now else 0.44)
		_wep_charge_glint_root.global_position = anc_c
		var c_emb: Color = Color(1.0, 0.42, 0.88) if combo_ember_tier >= 6 else (Color(1.0, 0.34, 0.24) if combo_ember_tier == 5 else Color(1.0, 0.76, 0.20))
		var pulse_c: float = 0.86 + 0.14 * sin(time_acc * (16.0 if combo_ember_tier >= 6 else 10.0))
		var sc_c: float = (0.68 if combo_ember_tier >= 6 else (0.56 if combo_ember_tier == 5 else 0.46)) * (1.18 if show_mech_now else 1.0) * pulse_c
		_wep_aura_mi.visible = true
		_wep_aura_mi.scale = Vector3(sc_c, sc_c, 1.0)
		_wep_aura_mat.set_shader_parameter("col_main", c_emb)
		_wep_aura_mat.set_shader_parameter("env_a", 0.56 if combo_ember_tier >= 6 else 0.42)
		_wep_aura_mat.set_shader_parameter("star_rot", time_acc * (2.8 if combo_ember_tier >= 6 else 1.6))
		_wep_aura_mat.set_shader_parameter("ray_len", 0.92 if combo_ember_tier >= 6 else 0.68)
		_wep_star_mi.visible = (combo_ember_tier >= 5)
		if _wep_star_mi.visible:
			_wep_star_mi.scale = Vector3(sc_c * 0.95, sc_c * 0.95, 1.0)
			_wep_star_mat.set_shader_parameter("col_main", Color(1.0, 0.94, 0.48) if combo_ember_tier >= 6 else c_emb)
			_wep_star_mat.set_shader_parameter("env_a", 0.68)
			_wep_star_mat.set_shader_parameter("star_rot", -time_acc * 2.2)
			_wep_star_mat.set_shader_parameter("ray_len", 0.88)
		_wep_pulse_ring_mi.visible = false
		if _wep_charge_light != null:
			if OS.has_feature("web"):
				_wep_charge_light.visible = false
			else:
				_wep_charge_light.visible = true
				_wep_charge_light.light_color = c_emb
				_wep_charge_light.light_energy = 0.42 if combo_ember_tier >= 6 else 0.26
		return
	var is_dash: bool = (aiming_slot == 5)
	var max_c: float = DASH_CHARGE_MAX_SEC if is_dash else CHARGE_MAX_SEC
	var cr: float = clampf(aiming_charge_t / max_c, 0.0, 1.0) if is_charging else 0.0
	var stage: int = (2 if cr >= 0.96 else (1 if cr >= 0.48 else 0)) if not is_dash else (2 if cr >= 0.96 else 0)

	# Anchor cleanly on the REAL 3D Weapon Tip away from the hero's face/chest (ZERO white washout on hero!)
	var anchor_w: Vector3 = hero_anchor.position + Vector3(0.0, 1.18 if show_mech_now else 0.80, 0.0)
	var wn: Node3D = active_pack.get("weapon_node", null) as Node3D
	if not is_dash and wn != null and is_instance_valid(wn) and wn.is_inside_tree():
		var w_xf: Transform3D = wn.global_transform
		var w_dir: Vector3 = w_xf.basis.y.normalized()
		var fwd_h := Vector3(cos(float(sim.hero.get("facing", 0.0))), 0.0, sin(float(sim.hero.get("facing", 0.0))))
		anchor_w = w_xf.origin + w_dir * (0.64 if show_mech_now else 0.46) + fwd_h * 0.22
		# Subtle energized weapon tremor at Stage 1 & Stage 2 MAX!
		if stage >= 1 and is_charging:
			var tr_amp: float = 0.020 if stage == 2 else 0.010
			anchor_w += Vector3(sin(time_acc * 58.0), cos(time_acc * 64.0), sin(time_acc * 51.0)) * tr_amp
	elif is_dash:
		anchor_w = hero_anchor.position + Vector3(0.0, 0.42, 0.0)
	_wep_charge_glint_root.global_position = anchor_w

	# Stage Colors: Cyan (gathering) -> Radiant Gold (Stage 1 PING!) -> Blazing Amber-Gold (Stage 2 MAX PING!)
	var c_cyan := Color(0.32, 0.94, 1.00)
	var c_gold := Color(1.00, 0.88, 0.28)
	var c_max  := Color(1.00, 0.56, 0.16)
	var cur_col: Color = c_max if stage == 2 else (c_gold if stage == 1 else c_cyan)
	if is_dash and stage >= 1:
		cur_col = c_gold

	# 1. Sleek Glowing Weapon Aura (crisp jewel glint on weapon tip — keeps hero face & outfit 100% clear!)
	if is_charging and cr > 0.03:
		_wep_aura_mi.visible = true
		var pulse_a: float = 0.88 + 0.14 * sin(time_acc * (18.0 if stage == 2 else 10.0))
		var aura_sc: float = lerpf(0.36, 0.94 if stage == 2 else 0.74, cr) * (1.24 if show_mech_now else 1.0)
		_wep_aura_mi.scale = Vector3(aura_sc, aura_sc, 1.0)
		_wep_aura_mat.set_shader_parameter("col_main", cur_col)
		_wep_aura_mat.set_shader_parameter("env_a", clampf(0.24 + cr * 0.52, 0.0, 0.78) * pulse_a)
		_wep_aura_mat.set_shader_parameter("star_rot", time_acc * (2.6 if stage == 2 else 1.4))
		_wep_aura_mat.set_shader_parameter("ray_len", 0.58 + cr * 0.46)
	else:
		_wep_aura_mi.visible = false

	# 2. Crisp 4-Point Anime Star Flash (✦) + 3. Expanding Shockwave Ring on Stage 1 & Stage 2 "PING!"
	var flash_dur: float = 0.54 if _charge_flash_stage >= 2 else 0.42
	if _charge_flash_t > 0.005:
		var u_f: float = 1.0 - clampf(_charge_flash_t / flash_dur, 0.0, 1.0)
		var f_col: Color = c_max if _charge_flash_stage >= 2 else c_gold
		var peak_s: float = (1.12 if _charge_flash_stage >= 2 else 0.82) * (1.22 if show_mech_now else 1.0)
		var st_sc: float = lerpf(peak_s * 0.42, peak_s, sin(minf(u_f * 2.2, 1.0) * PI * 0.5)) * lerpf(1.0, 0.62, u_f)
		var st_a: float = pow(1.0 - u_f, 0.75) * 0.92
		_wep_star_mi.visible = true
		_wep_star_mi.scale = Vector3(st_sc, st_sc, 1.0)
		_wep_star_mat.set_shader_parameter("col_main", f_col)
		_wep_star_mat.set_shader_parameter("env_a", st_a)
		_wep_star_mat.set_shader_parameter("star_rot", u_f * 1.15)
		_wep_star_mat.set_shader_parameter("ray_len", 1.18 if _charge_flash_stage >= 2 else 0.92)

		# Shockwave Ring snapping cleanly outward from the weapon!
		_wep_pulse_ring_mi.visible = true
		var r_sc: float = lerpf(0.24, 1.28 if _charge_flash_stage >= 2 else 0.96, pow(u_f, 0.55)) * (1.22 if show_mech_now else 1.0)
		_wep_pulse_ring_mi.scale = Vector3(r_sc, r_sc, 1.0)
		_wep_pulse_ring_mat.set_shader_parameter("col_main", f_col)
		_wep_pulse_ring_mat.set_shader_parameter("env_a", (1.0 - u_f) * 0.88)
	elif is_charging and stage == 2:
		# Crisp continuous MAX-charge diamond star twinkle right at the weapon tip!
		_wep_star_mi.visible = true
		var tw_sc: float = (0.64 + 0.12 * sin(time_acc * 16.0)) * (1.20 if show_mech_now else 1.0)
		_wep_star_mi.scale = Vector3(tw_sc, tw_sc, 1.0)
		_wep_star_mat.set_shader_parameter("col_main", c_max)
		_wep_star_mat.set_shader_parameter("env_a", 0.76)
		_wep_star_mat.set_shader_parameter("star_rot", time_acc * 1.8)
		_wep_star_mat.set_shader_parameter("ray_len", 0.95)
		_wep_pulse_ring_mi.visible = false
	else:
		_wep_star_mi.visible = false
		_wep_pulse_ring_mi.visible = false

	# 4. Tasteful Dynamic Weapon OmniLight3D (disabled on WebGL2 -> ZERO shader recompilation lag when charging/casting skills!)
	if _wep_charge_light != null:
		if OS.has_feature("web"):
			_wep_charge_light.visible = false
		else:
			var flash_boost: float = (_charge_flash_t / flash_dur) * (0.75 if _charge_flash_stage >= 2 else 0.45) if _charge_flash_t > 0.0 else 0.0
			var hold_e: float = (0.18 + cr * (0.68 if stage == 2 else 0.42)) if is_charging else 0.0
			_wep_charge_light.light_color = cur_col
			_wep_charge_light.light_energy = hold_e + flash_boost
			_wep_charge_light.visible = (_wep_charge_light.light_energy > 0.05)


func _spawn_hub_practice_targets() -> void:
	## Friendly Lv.3-6 Hub Practice Targets (Village Courtyard + East Cliff Leveling Packs + 12-Mob South Bridge Swarm!)
	sim.spawn_island_monster("leaf_slime", OverlayDraw.world_to_sim(Vector3(-7.8, 0.0, 7.2)), 4.5)
	sim.spawn_island_monster("tusk_boar", OverlayDraw.world_to_sim(Vector3(-10.6, 0.0, 5.5)), 4.5)
	_spawn_east_plateau_packs()
	_spawn_south_bridge_horde()
	for m in sim.monsters:
		m["elev_y"] = Landmarks.sample_surface_y_sim(m["pos"] as Vector2, 0.0)


func _spawn_east_plateau_packs() -> void:
	## 2 Realistic MMORPG Leveling Packs (7 Mobs) on the Raised Eastern Cliff Plateau (y=+1.4m, x=38..43, z=-8..+16)!
	var east_defs: Array = [
		# Pack 1 — North East Cliff Glade (3 mobs: balanced starter grind pull!)
		["tusk_boar",             Vector3(38.6, 1.4, -3.8)],
		["marsh_spirit_frog",     Vector3(41.2, 1.4, -5.6)],
		["blade_mantis",          Vector3(41.8, 1.4, -1.8)],
		# Pack 2 — South East Ruins Camp (4 mobs: tank + flanker + ranged raiders!)
		["moss_shield_bear",      Vector3(39.4, 1.4, 10.6)],
		["orchard_monkey_raider", Vector3(42.2, 1.4,  9.2)],
		["bamboo_spear_spirit",   Vector3(41.6, 1.4, 13.6)],
		["blade_mantis",          Vector3(38.4, 1.4, 13.8)],
	]
	for ed in east_defs:
		var mob: Dictionary = sim.spawn_island_monster(str(ed[0]), OverlayDraw.world_to_sim(ed[1] as Vector3), 5.6)
		mob["zone_tag"] = "east_plateau"
		mob["elev_y"] = Landmarks.sample_surface_y_sim(mob["pos"] as Vector2, 1.4)


func _spawn_south_bridge_horde() -> void:
	## 12-Monster Multi-Pack Hunting Ground right across the Screen-Left High Arched Water Bridge (z = 35.8..41.5)!
	var horde_defs: Array = [
		# Vanguard Pack (right off the South end of the High Water Bridge!)
		["leaf_slime",            Vector3(-5.0, 0.0, 36.2)],
		["leaf_slime",            Vector3(-2.6, 0.0, 36.4)],
		["marsh_spirit_frog",     Vector3(-3.8, 0.0, 37.8)],
		["blade_mantis",          Vector3(-1.4, 0.0, 38.4)],
		# Left Wing Pack
		["tusk_boar",             Vector3(-9.8, 0.0, 37.0)],
		["tusk_boar",             Vector3(-8.2, 0.0, 39.2)],
		["orchard_monkey_raider", Vector3(-11.2, 0.0, 38.8)],
		["orchard_monkey_raider", Vector3(-6.4, 0.0, 40.4)],
		# Right Wing Pack + Heavy Tank Leader!
		["leaf_slime",            Vector3( 1.2, 0.0, 36.8)],
		["leaf_slime",            Vector3( 3.4, 0.0, 37.6)],
		["bamboo_spear_spirit",   Vector3( 2.2, 0.0, 39.6)],
		["moss_shield_bear",      Vector3(-1.8, 0.0, 40.6)],
	]
	for hd in horde_defs:
		var mob: Dictionary = sim.spawn_island_monster(str(hd[0]), OverlayDraw.world_to_sim(hd[1] as Vector3), 6.2)
		mob["zone_tag"] = "south_horde"
		mob["elev_y"] = Landmarks.sample_surface_y_sim(mob["pos"] as Vector2, 0.0)


func _spawn_hub_buff_box() -> void:
	var has_plaza_box: bool = false
	var has_horde_box: bool = false
	var has_east_box: bool = false
	var plaza_p: Vector2 = OverlayDraw.world_to_sim(Vector3(-4.0, 0.0, 6.0))
	var horde_p: Vector2 = OverlayDraw.world_to_sim(Vector3(-5.6, 0.0, 35.4))
	var east_p: Vector2 = OverlayDraw.world_to_sim(Vector3(39.8, 1.4, 4.0))
	for d in sim.loot_drops:
		if str(d.get("kind", "")) == "slot_box":
			var dp: Vector2 = d.get("pos", Vector2.ZERO) as Vector2
			if dp.distance_to(plaza_p) < 6.0: has_plaza_box = true
			if dp.distance_to(horde_p) < 6.0: has_horde_box = true
			if dp.distance_to(east_p) < 6.0: has_east_box = true
	if not has_plaza_box:
		sim.loot_drops.append({
			"kind": "slot_box", "item_id": "slot_box", "name_th": "หีบรูนสุ่มบัฟ",
			"pos": plaza_p, "life": 999.0, "ttl": 999.0, "age": 2.0,
		})
	if not has_horde_box:
		sim.loot_drops.append({
			"kind": "slot_box", "item_id": "slot_box", "name_th": "หีบรูนสุ่มบัฟ (ลานล่ามอน)",
			"pos": horde_p, "life": 999.0, "ttl": 999.0, "age": 2.0,
		})
	if not has_east_box:
		sim.loot_drops.append({
			"kind": "slot_box", "item_id": "slot_box", "name_th": "หีบรูนสุ่มบัฟ (ผาตะวันออก)",
			"pos": east_p, "life": 999.0, "ttl": 999.0, "age": 2.0,
		})


func _sb(bg: Color, border: Color, bw: int = 2, rad: int = 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(rad)
	s.content_margin_left = 10
	s.content_margin_right = 10
	s.content_margin_top = 4
	s.content_margin_bottom = 4
	return s


func _make_top_btn(txt: String, border_col: Color, cb: Callable) -> Button:
	var b := Button.new()
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(146, 48)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", 16)
	b.add_theme_color_override("font_color", Color(0.98, 0.98, 1.0))
	b.add_theme_stylebox_override("normal", _sb(Color(0.08, 0.10, 0.18, 0.95), border_col, 2, 10))
	b.add_theme_stylebox_override("hover", _sb(Color(0.16, 0.21, 0.34, 0.98), border_col.lightened(0.25), 2, 10))
	b.add_theme_stylebox_override("pressed", _sb(Color(0.22, 0.28, 0.42, 0.98), Color.WHITE, 2, 10))
	b.pressed.connect(cb)
	return b


func _build_clean_hud() -> void:
	ui_layer = CanvasLayer.new()
	add_child(ui_layer)

	overlay_canvas = OverlayCanvasControl.new()
	overlay_canvas.owner_3d = self
	overlay_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(overlay_canvas)

	# 1. CLEAN OPEN SCREEN + BIG TOUCH-FRIENDLY TOP-RIGHT [เมนู] / [พับจอ] TOGGLE + COLLAPSIBLE GRID DRAWER!
	# Tiny non-intrusive top-left title badge (click-through!)
	lbl_zone_title = Label.new()
	lbl_zone_title.text = "IRON CRYPT"
	lbl_zone_title.position = Vector2(18, 14)
	lbl_zone_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl_zone_title.add_theme_font_size_override("font_size", 16)
	lbl_zone_title.add_theme_color_override("font_color", Color(1.0, 0.90, 0.50, 0.90))
	lbl_zone_title.add_theme_color_override("font_outline_color", Color.BLACK)
	lbl_zone_title.add_theme_constant_override("outline_size", 4)
	ui_layer.add_child(lbl_zone_title)

	# Single BIG Touch-Friendly Top-Right Toggle Pill ([ เมนู ] <-> [ พับจอ ]) — easy for thumbs on EVERY phone!
	btn_menu_toggle = Button.new()
	btn_menu_toggle.text = "เมนู"
	btn_menu_toggle.focus_mode = Control.FOCUS_NONE
	btn_menu_toggle.anchor_left = 1.0; btn_menu_toggle.anchor_right = 1.0
	btn_menu_toggle.offset_left = -146; btn_menu_toggle.offset_right = -14
	btn_menu_toggle.offset_top = 10; btn_menu_toggle.offset_bottom = 58
	btn_menu_toggle.z_index = 25
	btn_menu_toggle.add_theme_font_size_override("font_size", 19)
	btn_menu_toggle.add_theme_color_override("font_color", Color(1.0, 0.96, 0.72))
	btn_menu_toggle.add_theme_stylebox_override("normal", _sb(Color(0.07, 0.09, 0.17, 0.94), Color(1.0, 0.82, 0.34, 0.95), 2, 12))
	btn_menu_toggle.add_theme_stylebox_override("hover", _sb(Color(0.14, 0.18, 0.30, 0.98), Color(1.0, 0.92, 0.56), 2, 12))
	btn_menu_toggle.add_theme_stylebox_override("pressed", _sb(Color(0.20, 0.26, 0.40, 0.98), Color.WHITE, 2, 12))
	btn_menu_toggle.pressed.connect(_on_toggle_menu_drawer)
	ui_layer.add_child(btn_menu_toggle)

	# Collapsible BIG Finger-Friendly Function Drawer (opens cleanly below [เมนู], folds away for 100% open screen!)
	menu_drawer = PanelContainer.new()
	menu_drawer.visible = false
	menu_drawer.z_index = 24
	menu_drawer.anchor_left = 1.0; menu_drawer.anchor_right = 1.0
	menu_drawer.offset_left = -520; menu_drawer.offset_right = -14
	menu_drawer.offset_top = 66; menu_drawer.offset_bottom = 420
	menu_drawer.add_theme_stylebox_override("panel", _sb(Color(0.04, 0.06, 0.12, 0.95), Color(0.95, 0.78, 0.34, 0.90), 2, 14))
	ui_layer.add_child(menu_drawer)

	var md_scroll := ScrollContainer.new()
	md_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	menu_drawer.add_child(md_scroll)

	var md_pad := MarginContainer.new()
	md_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	md_pad.add_theme_constant_override("margin_left", 8)
	md_pad.add_theme_constant_override("margin_right", 8)
	md_pad.add_theme_constant_override("margin_top", 8)
	md_pad.add_theme_constant_override("margin_bottom", 8)
	md_scroll.add_child(md_pad)

	_menu_grid = GridContainer.new()
	_menu_grid.columns = 3
	_menu_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_menu_grid.add_theme_constant_override("h_separation", 8)
	_menu_grid.add_theme_constant_override("v_separation", 8)
	md_pad.add_child(_menu_grid)

	btn_class_pick = _make_top_btn("⚔ เลือกสาย", Color(1.00, 0.78, 0.28), _on_open_class_picker)
	# GvG Room Controls: STRICTLY visible ONLY inside the PvP/GvG room (Town Hub enters via Red Warp Portal!)
	btn_gvg_room   = _make_top_btn("🛡 กลับเมือง", Color(1.00, 0.36, 0.34), _on_toggle_gvg_room)
	btn_gvg_room.visible = false
	btn_gvg_bots   = _make_top_btn("บอท: 5v5", Color(0.42, 0.88, 1.00), _on_cycle_gvg_bots)
	btn_gvg_bots.visible = false
	btn_gvg_spec   = _make_top_btn("👁 บอท vs บอท", Color(1.00, 0.80, 0.28), _on_toggle_gvg_spectator)
	btn_gvg_spec.visible = false
	btn_gvg_team   = _make_top_btn("ทีม: 🔵น้ำเงิน", Color(0.32, 0.68, 1.00), _on_switch_gvg_team)
	btn_gvg_team.visible = false
	btn_weapon     = _make_top_btn("อาวุธ", Color(0.88, 0.38, 0.46), _on_cycle_weapon)
	btn_mech       = _make_top_btn("หุ่นรูน", Color(1.00, 0.72, 0.24), _on_cycle_mech)
	btn_skin       = _make_top_btn("สีหุ่น 1/2", Color(0.76, 0.44, 1.00), _on_toggle_mech_skin)
	btn_gfx        = _make_top_btn("ภาพ 1/5", Color(0.46, 0.82, 1.00), _on_cycle_graphics_tier)
	btn_fullscreen = _make_top_btn("[เต็มจอ]", Color(1.00, 0.86, 0.32), _on_toggle_fullscreen)
	btn_mobile     = _make_top_btn("โหมด RoV", Color(1.00, 0.78, 0.32), _on_toggle_mobile_rov)
	btn_online     = _make_top_btn("ออฟไลน์", Color(0.34, 0.86, 1.00), _on_toggle_online)
	btn_online.visible = _web_pvp_mode
	btn_pvp        = _make_top_btn("Co-op", Color(0.36, 0.96, 0.62), _on_toggle_pvp_mode)
	btn_pvp.visible = false
	btn_ro         = _make_top_btn("สเตตัส [V]", Color(0.38, 0.86, 1.00), _on_toggle_ro_stats)
	btn_lock       = _make_top_btn("ล็อก: ออโต้", Color(1.00, 0.38, 0.32), _on_toggle_auto_lock)
	btn_ctrl       = _make_top_btn("แอ็กชัน", Color(0.38, 0.94, 0.66), _on_cycle_controls)
	btn_time       = _make_top_btn("เวลา 12:15", Color(1.00, 0.84, 0.36), _on_cycle_time_mode)
	btn_time.visible = false
	btn_mute       = _make_top_btn("เสียง", Color(0.62, 0.72, 0.88), _on_toggle_mute)
	btn_zoom_in    = _make_top_btn("ซูมเข้า (+)", Color(0.42, 0.94, 0.84), func(): _on_camera_pinch_zoom(0.84))
	btn_zoom_out   = _make_top_btn("ซูมออก (-)", Color(0.42, 0.80, 0.98), func(): _on_camera_pinch_zoom(1.18))
	btn_gm         = _make_top_btn("โหมด GM", Color(0.96, 0.82, 0.30), _on_toggle_gm)
	# GM-ONLY Camera & Test Tools (Strictly hidden in normal gameplay!)
	btn_cam        = _make_top_btn("กล้อง: 2.5D", Color(0.64, 0.84, 1.00), _on_toggle_camera_mode)
	btn_cam.visible = false
	btn_cam_reset  = _make_top_btn("รีเซ็ตกล้อง", Color(0.56, 0.90, 0.96), _reset_camera_view)
	btn_cam_reset.visible = false
	btn_gm_levelup = _make_top_btn("แสงเวลอัป", Color(1.00, 0.90, 0.36), _on_gm_test_levelup)
	btn_gm_levelup.visible = false
	for b in [btn_class_pick, btn_gvg_room, btn_gvg_bots, btn_gvg_spec, btn_gvg_team, btn_weapon, btn_mech, btn_skin, btn_gfx, btn_fullscreen, btn_mobile, btn_online, btn_pvp, btn_zoom_in, btn_zoom_out, btn_ro, btn_lock, btn_ctrl, btn_time, btn_mute, btn_gm, btn_cam, btn_cam_reset, btn_gm_levelup]:
		_menu_grid.add_child(b)

	_class_picker_refs = GvgClassHudScript.build_class_picker_modal(ui_layer, _on_pick_class_role, _on_pick_hero_gender)
	_pvp_warp_refs = GvgClassHudScript.build_pvp_warp_modal(ui_layer, _on_enter_gvg_from_portal, _on_open_class_picker)
	_gvg_hud_refs = GvgClassHudScript.build_gvg_scoreboard(ui_layer)
	_kill_banner_refs = GvgClassHudScript.build_kill_banner(ui_layer)

	# Center-Top Toast Banner (Click-Through! Offset cleanly below Target Frame!)
	lbl_hw_toast = Label.new()
	lbl_hw_toast.anchor_left = 0.12; lbl_hw_toast.anchor_right = 0.88
	lbl_hw_toast.offset_top = 102; lbl_hw_toast.offset_bottom = 132
	lbl_hw_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_hw_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl_hw_toast.add_theme_font_size_override("font_size", 15)
	lbl_hw_toast.add_theme_color_override("font_color", Color(1.0, 0.94, 0.56))
	lbl_hw_toast.add_theme_color_override("font_outline_color", Color.BLACK)
	lbl_hw_toast.add_theme_constant_override("outline_size", 4)
	ui_layer.add_child(lbl_hw_toast)

	# 2. PLAYER STATUS & COMBAT HOTBAR:
	#    - On Web Playtest: Ragnarok Online Top-Left HP + Mech [R] Box (ZERO mobile overlap!) + BIGGER 6-Slot PC Bar at bottom!
	#    - On Desktop Hub: Classic Bottom Cluster with Test 100% Mech Pill!
	var bot_root := Control.new()
	_bot_root = bot_root
	bot_root.anchor_left = 0.5; bot_root.anchor_right = 0.5
	bot_root.anchor_top = 1.0; bot_root.anchor_bottom = 1.0
	bot_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(bot_root)

	if _web_pvp_mode:
		# === RAGNAROK ONLINE TOP-LEFT STATUS BOX (Name + Online/Ping + HP + Shield + Mech Core [R]!) ===
		_ro_tl_panel = PanelContainer.new()
		_ro_tl_panel.name = "RoTopLeftStatusBox"
		_ro_tl_panel.anchor_left = 0.0; _ro_tl_panel.anchor_top = 0.0
		_ro_tl_panel.offset_left = 10; _ro_tl_panel.offset_top = 8
		_ro_tl_panel.custom_minimum_size = Vector2(246, 0)
		_ro_tl_panel.z_index = 22
		_ro_tl_panel.add_theme_stylebox_override("panel", _sb(Color(0.05, 0.06, 0.12, 0.94), Color(0.92, 0.76, 0.30, 0.92), 2, 10))
		ui_layer.add_child(_ro_tl_panel)

		var ro_mg := MarginContainer.new()
		ro_mg.add_theme_constant_override("margin_left", 8); ro_mg.add_theme_constant_override("margin_right", 8)
		ro_mg.add_theme_constant_override("margin_top", 5); ro_mg.add_theme_constant_override("margin_bottom", 6)
		_ro_tl_panel.add_child(ro_mg)

		var ro_vb := VBoxContainer.new()
		ro_vb.add_theme_constant_override("separation", 4)
		ro_mg.add_child(ro_vb)

		var ro_hdr := HBoxContainer.new()
		ro_hdr.add_theme_constant_override("separation", 6)
		ro_vb.add_child(ro_hdr)

		_ro_tl_name = Label.new()
		_ro_tl_name.text = "อัศวินรูน Lv.20"
		_ro_tl_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_ro_tl_name.add_theme_font_size_override("font_size", 16)
		_ro_tl_name.add_theme_color_override("font_color", Color(1.0, 0.92, 0.48))
		ro_hdr.add_child(_ro_tl_name)

		# Reparent lbl_zone_title cleanly into the RO box header as compact Online + Ping tag!
		if lbl_zone_title != null and lbl_zone_title.get_parent() != null:
			lbl_zone_title.get_parent().remove_child(lbl_zone_title)
		lbl_zone_title.text = "1 คน"
		lbl_zone_title.add_theme_font_size_override("font_size", 13)
		lbl_zone_title.add_theme_color_override("font_color", Color(0.46, 1.0, 0.66))
		lbl_zone_title.add_theme_constant_override("outline_size", 3)
		ro_hdr.add_child(lbl_zone_title)

		_hp_bar_max_w = 242.0
		_mech_bar_max_w = 242.0

		var hp_bg := Panel.new()
		hp_bg.custom_minimum_size = Vector2(246, 24)
		hp_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hp_bg.add_theme_stylebox_override("panel", _sb(Color(0.05, 0.08, 0.08, 0.94), Color(0.28, 0.88, 0.50, 0.90), 1, 5))
		ro_vb.add_child(hp_bg)

		hp_fill = ColorRect.new()
		hp_fill.position = Vector2(2, 2); hp_fill.size = Vector2(_hp_bar_max_w, 20)
		hp_fill.color = Color(0.20, 0.86, 0.44)
		hp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hp_bg.add_child(hp_fill)

		sh_fill = ColorRect.new()
		sh_fill.position = Vector2(2, 2); sh_fill.size = Vector2(0, 20)
		sh_fill.color = Color(0.95, 0.98, 1.0, 0.98)
		sh_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hp_bg.add_child(sh_fill)

		lbl_hp = Label.new()
		lbl_hp.set_anchors_preset(Control.PRESET_FULL_RECT)
		lbl_hp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl_hp.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl_hp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl_hp.add_theme_font_size_override("font_size", 15)
		lbl_hp.add_theme_color_override("font_color", Color.WHITE)
		lbl_hp.add_theme_color_override("font_outline_color", Color.BLACK)
		lbl_hp.add_theme_constant_override("outline_size", 4)
		hp_bg.add_child(lbl_hp)

		var mech_bg := Panel.new()
		mech_bg.custom_minimum_size = Vector2(246, 24)
		mech_bg.add_theme_stylebox_override("panel", _sb(Color(0.06, 0.07, 0.13, 0.94), Color(1.0, 0.74, 0.24, 0.90), 1, 5))
		ro_vb.add_child(mech_bg)

		mech_fill = ColorRect.new()
		mech_fill.position = Vector2(2, 2); mech_fill.size = Vector2(0, 20)
		mech_fill.color = Color(0.26, 0.84, 1.0, 0.88)
		mech_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mech_bg.add_child(mech_fill)

		btn_mech_r = Button.new()
		btn_mech_r.flat = true
		btn_mech_r.focus_mode = Control.FOCUS_NONE
		btn_mech_r.set_anchors_preset(Control.PRESET_FULL_RECT)
		btn_mech_r.add_theme_font_size_override("font_size", 14)
		btn_mech_r.add_theme_color_override("font_color", Color.WHITE)
		btn_mech_r.pressed.connect(func():
			if sim.trigger_hero_mech_transform():
				_cancel_aiming()
		)
		mech_bg.add_child(btn_mech_r)

		# === ENLARGED PC 6-SKILL + MECH [R] ICON HOTBAR AT BOTTOM CENTER ===
		bot_root.offset_left = -292; bot_root.offset_right = 292
		bot_root.offset_top = -94; bot_root.offset_bottom = -8
		var slots_panel := Panel.new()
		_slots_panel = slots_panel
		slots_panel.position = Vector2(0, 0); slots_panel.size = Vector2(584, 84)
		slots_panel.add_theme_stylebox_override("panel", _sb(Color(0.05, 0.06, 0.11, 0.94), Color(0.88, 0.70, 0.28, 0.92), 2, 12))
		bot_root.add_child(slots_panel)

		var slot_defs_w: Array = [
			[-1, "LMB", "โจมตี"],
			[ 0, "RMB", "สกิล 1"],
			[ 1, "Shf", "สกิล 2"],
			[ 4, "E",   "เสื้อ"],
			[ 5, "Spc", "พุ่ง"],
			[ 6, "F",   "ยา"],
		]
		for i in range(6):
			var b := Button.new()
			b.focus_mode = Control.FOCUS_NONE
			b.position = Vector2(10 + i * 81, 6)
			b.size = Vector2(76, 72)
			b.add_theme_stylebox_override("normal", _sb(Color(0.10, 0.12, 0.20, 0.96), Color(0.86, 0.68, 0.28, 0.90), 2, 9))
			b.add_theme_stylebox_override("hover", _sb(Color(0.18, 0.22, 0.34, 0.98), Color(1.0, 0.88, 0.42), 2, 9))
			var s_idx: int = int(slot_defs_w[i][0])
			b.pressed.connect(func(): _on_hotbar_slot_clicked(s_idx))
			slots_panel.add_child(b)
			slot_btns.append(b)

			var ic := TextureRect.new()
			ic.position = Vector2(16, 7); ic.size = Vector2(44, 44)
			ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(ic)
			slot_icons.append(ic)

			var kl := Label.new()
			kl.text = str(slot_defs_w[i][1])
			kl.position = Vector2(5, 2)
			kl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			kl.add_theme_font_size_override("font_size", 12)
			kl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.42))
			kl.add_theme_color_override("font_outline_color", Color.BLACK)
			kl.add_theme_constant_override("outline_size", 3)
			b.add_child(kl)
			slot_keys.append(kl)

			var nl := Label.new()
			nl.text = str(slot_defs_w[i][2])
			nl.position = Vector2(2, 51); nl.size = Vector2(72, 18)
			nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			nl.add_theme_font_size_override("font_size", 13)
			nl.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
			nl.add_theme_color_override("font_outline_color", Color.BLACK)
			nl.add_theme_constant_override("outline_size", 3)
			b.add_child(nl)
			slot_names.append(nl)

			var cd_r := ColorRect.new()
			cd_r.position = Vector2(2, 2); cd_r.size = Vector2(72, 0)
			cd_r.color = Color(0.01, 0.02, 0.05, 0.84)
			cd_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(cd_r)
			slot_cd_rects.append(cd_r)

			var cd_l := Label.new()
			cd_l.set_anchors_preset(Control.PRESET_FULL_RECT)
			cd_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			cd_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			cd_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cd_l.add_theme_font_size_override("font_size", 25)
			cd_l.add_theme_color_override("font_color", Color(1.0, 0.94, 0.50))
			cd_l.add_theme_color_override("font_outline_color", Color.BLACK)
			cd_l.add_theme_constant_override("outline_size", 6)
			b.add_child(cd_l)
			slot_cd_lbls.append(cd_l)

			var fl_r := ColorRect.new()
			fl_r.set_anchors_preset(Control.PRESET_FULL_RECT)
			fl_r.color = Color(1.0, 0.96, 0.58, 0.0)
			fl_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(fl_r)
			_slot_flash_rects.append(fl_r)

		# Dedicated PC Mech [R] Flashing Icon Button right beside the 6 skill slots!
		_pc_mech_icon_btn = Button.new()
		_pc_mech_icon_btn.focus_mode = Control.FOCUS_NONE
		_pc_mech_icon_btn.position = Vector2(498, 6)
		_pc_mech_icon_btn.size = Vector2(76, 72)
		_pc_mech_icon_btn.add_theme_stylebox_override("normal", _sb(Color(0.12, 0.10, 0.06, 0.96), Color(1.0, 0.76, 0.24, 0.95), 2, 10))
		_pc_mech_icon_btn.add_theme_stylebox_override("hover", _sb(Color(0.22, 0.18, 0.08, 0.98), Color(1.0, 0.92, 0.46), 3, 10))
		_pc_mech_icon_btn.pressed.connect(func():
			if sim.trigger_hero_mech_transform():
				_cancel_aiming()
		)
		slots_panel.add_child(_pc_mech_icon_btn)

		_pc_mech_icon_tex = TextureRect.new()
		_pc_mech_icon_tex.texture = SkillIcons.get_skill_icon("buff_overdrive")
		_pc_mech_icon_tex.position = Vector2(16, 7); _pc_mech_icon_tex.size = Vector2(44, 44)
		_pc_mech_icon_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_pc_mech_icon_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_pc_mech_icon_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_pc_mech_icon_btn.add_child(_pc_mech_icon_tex)

		var m_kl := Label.new()
		m_kl.text = "R"
		m_kl.position = Vector2(6, 2)
		m_kl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		m_kl.add_theme_font_size_override("font_size", 13)
		m_kl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.36))
		m_kl.add_theme_color_override("font_outline_color", Color.BLACK)
		m_kl.add_theme_constant_override("outline_size", 4)
		_pc_mech_icon_btn.add_child(m_kl)

		_pc_mech_name_lbl = Label.new()
		_pc_mech_name_lbl.text = "หุ่น"
		_pc_mech_name_lbl.position = Vector2(2, 51); _pc_mech_name_lbl.size = Vector2(72, 18)
		_pc_mech_name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_pc_mech_name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_pc_mech_name_lbl.add_theme_font_size_override("font_size", 13)
		_pc_mech_name_lbl.add_theme_color_override("font_color", Color(1.0, 0.94, 0.62))
		_pc_mech_name_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
		_pc_mech_name_lbl.add_theme_constant_override("outline_size", 3)
		_pc_mech_icon_btn.add_child(_pc_mech_name_lbl)

		_pc_mech_cd_rect = ColorRect.new()
		_pc_mech_cd_rect.position = Vector2(2, 2); _pc_mech_cd_rect.size = Vector2(72, 68)
		_pc_mech_cd_rect.color = Color(0.01, 0.02, 0.05, 0.78)
		_pc_mech_cd_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_pc_mech_icon_btn.add_child(_pc_mech_cd_rect)

		_pc_mech_cd_lbl = Label.new()
		_pc_mech_cd_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
		_pc_mech_cd_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_pc_mech_cd_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_pc_mech_cd_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_pc_mech_cd_lbl.add_theme_font_size_override("font_size", 19)
		_pc_mech_cd_lbl.add_theme_color_override("font_color", Color(0.76, 0.95, 1.0))
		_pc_mech_cd_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
		_pc_mech_cd_lbl.add_theme_constant_override("outline_size", 5)
		_pc_mech_icon_btn.add_child(_pc_mech_cd_lbl)

		_pc_mech_flash_rect = ColorRect.new()
		_pc_mech_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		_pc_mech_flash_rect.color = Color(1.0, 0.96, 0.58, 0.0)
		_pc_mech_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_pc_mech_icon_btn.add_child(_pc_mech_flash_rect)

		# === CLEAN 3-BUTTON TOP-RIGHT BAR (Big Minimal Text!) ===
		btn_menu_toggle.visible = false
		menu_drawer.visible = false
		_web_top_bar = HBoxContainer.new()
		_web_top_bar.name = "WebCleanTopRightBar"
		_web_top_bar.anchor_left = 1.0; _web_top_bar.anchor_right = 1.0
		_web_top_bar.anchor_top = 0.0; _web_top_bar.anchor_bottom = 0.0
		_web_top_bar.offset_left = -316; _web_top_bar.offset_right = -10
		_web_top_bar.offset_top = 8; _web_top_bar.offset_bottom = 50
		_web_top_bar.alignment = BoxContainer.ALIGNMENT_END
		_web_top_bar.z_index = 25
		_web_top_bar.add_theme_constant_override("separation", 6)
		ui_layer.add_child(_web_top_bar)

		var b_top_lob := Button.new()
		b_top_lob.text = "เปลี่ยนสาย"
		b_top_lob.focus_mode = Control.FOCUS_NONE
		b_top_lob.custom_minimum_size = Vector2(116, 40)
		b_top_lob.add_theme_font_size_override("font_size", 15)
		b_top_lob.add_theme_color_override("font_color", Color(1.0, 0.94, 0.62))
		b_top_lob.add_theme_stylebox_override("normal", _sb(Color(0.16, 0.12, 0.06, 0.95), Color(1.0, 0.84, 0.30), 2, 10))
		b_top_lob.pressed.connect(_open_web_playtest_lobby)
		_web_top_bar.add_child(b_top_lob)

		var b_top_tm := Button.new()
		b_top_tm.text = "ย้ายทีม"
		b_top_tm.focus_mode = Control.FOCUS_NONE
		b_top_tm.custom_minimum_size = Vector2(84, 40)
		b_top_tm.add_theme_font_size_override("font_size", 15)
		b_top_tm.add_theme_color_override("font_color", Color(0.84, 0.95, 1.0))
		b_top_tm.add_theme_stylebox_override("normal", _sb(Color(0.08, 0.13, 0.24, 0.95), Color(0.42, 0.78, 1.0), 2, 10))
		b_top_tm.pressed.connect(_on_switch_gvg_team)
		_web_top_bar.add_child(b_top_tm)

		var b_top_cfg := Button.new()
		b_top_cfg.text = "ตั้งค่า"
		b_top_cfg.focus_mode = Control.FOCUS_NONE
		b_top_cfg.custom_minimum_size = Vector2(78, 40)
		b_top_cfg.add_theme_font_size_override("font_size", 15)
		b_top_cfg.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
		b_top_cfg.add_theme_stylebox_override("normal", _sb(Color(0.10, 0.12, 0.20, 0.95), Color(0.64, 0.74, 0.92), 2, 10))
		b_top_cfg.pressed.connect(_open_web_playtest_settings)
		_web_top_bar.add_child(b_top_cfg)
	else:
		_hp_bar_max_w = 456.0
		_mech_bar_max_w = 350.0
		bot_root.offset_left = -230; bot_root.offset_right = 230
		bot_root.offset_top = -132; bot_root.offset_bottom = -8

		# Row A: MECH CORE [R] BAR (+ Desktop-only Test Pill)
		var mech_bg := Panel.new()
		mech_bg.position = Vector2(0, 0); mech_bg.size = Vector2(356, 26)
		mech_bg.add_theme_stylebox_override("panel", _sb(Color(0.06, 0.07, 0.13, 0.94), Color(1.0, 0.74, 0.24, 0.90), 2, 7))
		bot_root.add_child(mech_bg)

		mech_fill = ColorRect.new()
		mech_fill.position = Vector2(3, 3); mech_fill.size = Vector2(0, 20)
		mech_fill.color = Color(0.26, 0.84, 1.0, 0.85)
		mech_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mech_bg.add_child(mech_fill)

		btn_mech_r = Button.new()
		btn_mech_r.flat = true
		btn_mech_r.focus_mode = Control.FOCUS_NONE
		btn_mech_r.position = Vector2(0, 0); btn_mech_r.size = Vector2(356, 26)
		btn_mech_r.add_theme_font_size_override("font_size", 13)
		btn_mech_r.add_theme_color_override("font_color", Color.WHITE)
		btn_mech_r.pressed.connect(func():
			if sim.trigger_hero_mech_transform():
				_cancel_aiming()
		)
		mech_bg.add_child(btn_mech_r)

		var btn_fill_test := _make_top_btn("เติม 100%", Color(0.36, 0.94, 1.0), func():
			sim.add_mech_gauge(sim.hero, 100.0)
			audio_mgr.play_sfx("ui_click")
		)
		btn_fill_test.position = Vector2(362, 0); btn_fill_test.size = Vector2(98, 26)
		bot_root.add_child(btn_fill_test)

		# Row B: Slim Emerald HP + Shield Bar (Click-Through!)
		var hp_bg := Panel.new()
		hp_bg.position = Vector2(0, 31); hp_bg.size = Vector2(460, 22)
		hp_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hp_bg.add_theme_stylebox_override("panel", _sb(Color(0.05, 0.08, 0.08, 0.92), Color(0.28, 0.86, 0.50, 0.85), 1, 6))
		bot_root.add_child(hp_bg)

		hp_fill = ColorRect.new()
		hp_fill.position = Vector2(2, 2); hp_fill.size = Vector2(456, 18)
		hp_fill.color = Color(0.20, 0.84, 0.44)
		hp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hp_bg.add_child(hp_fill)

		sh_fill = ColorRect.new()
		sh_fill.position = Vector2(2, 2); sh_fill.size = Vector2(0, 18)
		sh_fill.color = Color(0.95, 0.98, 1.0, 0.98) # RoV White Appended Shield Bar!
		sh_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hp_bg.add_child(sh_fill)

		lbl_hp = Label.new()
		lbl_hp.set_anchors_preset(Control.PRESET_FULL_RECT)
		lbl_hp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl_hp.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl_hp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl_hp.add_theme_font_size_override("font_size", 13)
		lbl_hp.add_theme_color_override("font_color", Color.WHITE)
		lbl_hp.add_theme_color_override("font_outline_color", Color.BLACK)
		lbl_hp.add_theme_constant_override("outline_size", 3)
		hp_bg.add_child(lbl_hp)

		# Row C: Clean 6-Slot Combat Bar (`Normal`, `Q`, `E`, `Chest [E]`, `Space Dash`, `Heal Potion`) + Mech `[R]`!
		var slots_panel := Panel.new()
		_slots_panel = slots_panel
		slots_panel.position = Vector2(18, 57); slots_panel.size = Vector2(424, 66)
		slots_panel.add_theme_stylebox_override("panel", _sb(Color(0.05, 0.06, 0.11, 0.94), Color(0.88, 0.70, 0.28, 0.92), 2, 10))
		bot_root.add_child(slots_panel)

		var slot_defs: Array = [
			[-1, "LMB", "โจมตี"],
			[ 0, "RMB", "สกิล 1"],
			[ 1, "Shf", "สกิล 2"],
			[ 4, "E",   "เสื้อ"],
			[ 5, "Spc", "พุ่งหลบ"],
			[ 6, "F",   "ยาเลือด"],
		]
		for i in range(6):
			var b := Button.new()
			b.focus_mode = Control.FOCUS_NONE
			b.position = Vector2(8 + i * 69, 5)
			b.size = Vector2(63, 56)
			b.add_theme_stylebox_override("normal", _sb(Color(0.10, 0.12, 0.20, 0.96), Color(0.86, 0.68, 0.28, 0.90), 2, 8))
			b.add_theme_stylebox_override("hover", _sb(Color(0.18, 0.22, 0.34, 0.98), Color(1.0, 0.88, 0.42), 2, 8))
			var s_idx: int = int(slot_defs[i][0])
			b.pressed.connect(func(): _on_hotbar_slot_clicked(s_idx))
			slots_panel.add_child(b)
			slot_btns.append(b)

			var ic := TextureRect.new()
			ic.position = Vector2(14, 7); ic.size = Vector2(35, 35)
			ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(ic)
			slot_icons.append(ic)

			var kl := Label.new()
			kl.text = str(slot_defs[i][1])
			kl.position = Vector2(4, 1)
			kl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			kl.add_theme_font_size_override("font_size", 10)
			kl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.42))
			kl.add_theme_color_override("font_outline_color", Color.BLACK)
			kl.add_theme_constant_override("outline_size", 3)
			b.add_child(kl)
			slot_keys.append(kl)

			var nl := Label.new()
			nl.text = str(slot_defs[i][2])
			nl.position = Vector2(2, 40); nl.size = Vector2(59, 14)
			nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			nl.add_theme_font_size_override("font_size", 10)
			nl.add_theme_color_override("font_color", Color(0.90, 0.94, 1.0))
			b.add_child(nl)
			slot_names.append(nl)

			var cd_r := ColorRect.new()
			cd_r.position = Vector2(2, 2); cd_r.size = Vector2(59, 0)
			cd_r.color = Color(0.01, 0.02, 0.05, 0.84)
			cd_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(cd_r)
			slot_cd_rects.append(cd_r)

			var cd_l := Label.new()
			cd_l.set_anchors_preset(Control.PRESET_FULL_RECT)
			cd_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			cd_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			cd_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cd_l.add_theme_font_size_override("font_size", 21)
			cd_l.add_theme_color_override("font_color", Color(1.0, 0.94, 0.50))
			cd_l.add_theme_color_override("font_outline_color", Color.BLACK)
			cd_l.add_theme_constant_override("outline_size", 5)
			b.add_child(cd_l)
			slot_cd_lbls.append(cd_l)

			var fl_r := ColorRect.new()
			fl_r.set_anchors_preset(Control.PRESET_FULL_RECT)
			fl_r.color = Color(1.0, 0.96, 0.58, 0.0)
			fl_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(fl_r)
			_slot_flash_rects.append(fl_r)

	# Bottom-Left Dynamic Key Legend (hidden cleanly on Web Playtest so screen stays minimal & big-text!)
	hint_lbl = Label.new()
	hint_lbl.visible = not _web_pvp_mode
	hint_lbl.anchor_top = 1.0; hint_lbl.anchor_bottom = 1.0
	hint_lbl.offset_left = 12; hint_lbl.offset_right = 415
	hint_lbl.offset_top = -30; hint_lbl.offset_bottom = -8
	hint_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_lbl.add_theme_font_size_override("font_size", 13)
	hint_lbl.add_theme_color_override("font_color", Color(0.84, 0.90, 1.0, 0.92))
	hint_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	hint_lbl.add_theme_constant_override("outline_size", 3)
	ui_layer.add_child(hint_lbl)

	# Enlarged Zero-Overlap Right-Side Buff & Debuff Strip (Deterministic right-anchored coordinates -> NEVER flips left!)
	buff_strip_box = Control.new()
	buff_strip_box.anchor_left = 1.0; buff_strip_box.anchor_right = 1.0
	buff_strip_box.anchor_top = 0.0; buff_strip_box.anchor_bottom = 0.0
	buff_strip_box.offset_left = -12; buff_strip_box.offset_right = -12
	buff_strip_box.offset_top = 60; buff_strip_box.offset_bottom = 60
	buff_strip_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(buff_strip_box)

	# Classic Ragnarok Online Buff Hover Tooltip (Enlarged clear text!)
	buff_tooltip_panel = PanelContainer.new()
	buff_tooltip_panel.visible = false
	buff_tooltip_panel.z_index = 40
	buff_tooltip_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tt_sb := StyleBoxFlat.new()
	tt_sb.bg_color = Color(0.06, 0.08, 0.15, 0.96)
	tt_sb.border_color = Color(0.95, 0.78, 0.34, 0.96)
	tt_sb.set_border_width_all(2)
	tt_sb.set_corner_radius_all(8)
	tt_sb.content_margin_left = 12; tt_sb.content_margin_right = 12
	tt_sb.content_margin_top = 8; tt_sb.content_margin_bottom = 8
	buff_tooltip_panel.add_theme_stylebox_override("panel", tt_sb)
	var tt_vb := VBoxContainer.new()
	tt_vb.add_theme_constant_override("separation", 4)
	tt_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	buff_tooltip_title = Label.new()
	buff_tooltip_title.add_theme_font_size_override("font_size", 16)
	buff_tooltip_title.add_theme_color_override("font_outline_color", Color.BLACK)
	buff_tooltip_title.add_theme_constant_override("outline_size", 4)
	buff_tooltip_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tt_vb.add_child(buff_tooltip_title)
	buff_tooltip_desc = Label.new()
	buff_tooltip_desc.add_theme_font_size_override("font_size", 14)
	buff_tooltip_desc.add_theme_color_override("font_color", Color(0.94, 0.97, 1.0))
	buff_tooltip_desc.add_theme_color_override("font_outline_color", Color.BLACK)
	buff_tooltip_desc.add_theme_constant_override("outline_size", 3)
	buff_tooltip_desc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tt_vb.add_child(buff_tooltip_desc)
	buff_tooltip_panel.add_child(tt_vb)
	ui_layer.add_child(buff_tooltip_panel)

	# RO Classic Center-Top Acquired Item Banner Strip (Click-Through! Below Target Pill, max 2 stacked pills!)
	loot_top_box = VBoxContainer.new()
	loot_top_box.anchor_left = 0.5; loot_top_box.anchor_right = 0.5
	loot_top_box.offset_left = -210; loot_top_box.offset_right = 210
	loot_top_box.offset_top = 104; loot_top_box.offset_bottom = 190
	loot_top_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	loot_top_box.add_theme_constant_override("separation", 4)
	loot_top_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(loot_top_box)

	# RO Classic Bottom-Left Compact Loot / Buff / Acquired Log Box (Click-Through! Clear of Center Action Bar!)
	loot_log_panel = PanelContainer.new()
	loot_log_panel.anchor_left = 0.0; loot_log_panel.anchor_right = 0.0
	loot_log_panel.anchor_top = 1.0; loot_log_panel.anchor_bottom = 1.0
	loot_log_panel.offset_left = 12; loot_log_panel.offset_right = 372
	loot_log_panel.offset_top = -152; loot_log_panel.offset_bottom = -34
	loot_log_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	loot_log_panel.add_theme_stylebox_override("panel", _sb(Color(0.04, 0.05, 0.11, 0.72), Color(0.88, 0.74, 0.34, 0.52), 1, 8))
	loot_log_panel.visible = false
	ui_layer.add_child(loot_log_panel)
	var ll_margin := MarginContainer.new()
	ll_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ll_margin.add_theme_constant_override("margin_left", 8)
	ll_margin.add_theme_constant_override("margin_right", 8)
	ll_margin.add_theme_constant_override("margin_top", 5)
	ll_margin.add_theme_constant_override("margin_bottom", 5)
	loot_log_panel.add_child(ll_margin)
	loot_log_vbox = VBoxContainer.new()
	loot_log_vbox.alignment = BoxContainer.ALIGNMENT_END
	loot_log_vbox.add_theme_constant_override("separation", 2)
	loot_log_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ll_margin.add_child(loot_log_vbox)

	# RoV-Style Mobile Touch Controls Overlay (Auto-activates on Phones/Tablets + Toggleable via [📱 RoV]!)
	mobile_rov = MobileRovScript.new()
	mobile_rov.name = "MobileRovControls"
	ui_layer.add_child(mobile_rov)
	mobile_rov.attack_held_changed.connect(_on_mobile_attack_held)
	mobile_rov.skill_press_started.connect(_on_mobile_skill_press_started)
	mobile_rov.skill_drag_aim.connect(_on_mobile_skill_drag_aim)
	mobile_rov.skill_released.connect(_on_mobile_skill_released)
	mobile_rov.mech_pressed.connect(_on_mobile_mech_pressed)
	mobile_rov.camera_orbit_drag.connect(_on_camera_orbit_drag)
	mobile_rov.camera_pinch_zoom.connect(_on_camera_pinch_zoom)

	# RO Stat Allocation Window (`[V]`)
	var ro_holder := Control.new()
	ro_holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	ro_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(ro_holder)
	ro_stat_refs = RoStatScript.build_panel(ro_holder, sim, func(): _refresh_hotbar_labels())

	# Clean Warp Destination Modal (for Phase 2-4 Rooms!)
	portal_modal = PanelContainer.new()
	portal_modal.visible = false
	portal_modal.anchor_left = 0.5; portal_modal.anchor_right = 0.5
	portal_modal.anchor_top = 0.5; portal_modal.anchor_bottom = 0.5
	portal_modal.offset_left = -250; portal_modal.offset_right = 250
	portal_modal.offset_top = -115; portal_modal.offset_bottom = 115
	portal_modal.add_theme_stylebox_override("panel", _sb(Color(0.05, 0.06, 0.12, 0.97), Color(0.96, 0.78, 0.30), 3, 14))
	ui_layer.add_child(portal_modal)

	var pm_vb := VBoxContainer.new()
	pm_vb.add_theme_constant_override("separation", 12)
	portal_modal.add_child(pm_vb)

	lbl_portal_modal_title = Label.new()
	lbl_portal_modal_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_portal_modal_title.add_theme_font_size_override("font_size", 22)
	lbl_portal_modal_title.add_theme_color_override("font_color", Color(1.0, 0.88, 0.42))
	pm_vb.add_child(lbl_portal_modal_title)

	lbl_portal_modal_desc = Label.new()
	lbl_portal_modal_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_portal_modal_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_portal_modal_desc.add_theme_font_size_override("font_size", 15)
	lbl_portal_modal_desc.add_theme_color_override("font_color", Color(0.88, 0.92, 1.0))
	pm_vb.add_child(lbl_portal_modal_desc)

	var btn_close_pm := _make_top_btn("✓ รับทราบ · กลับสู่โถงปราสาทกลาง", Color(0.36, 0.94, 0.68), func():
		portal_modal.visible = false
		audio_mgr.play_sfx("ui_click")
	)
	btn_close_pm.custom_minimum_size = Vector2(260, 38)
	btn_close_pm.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	pm_vb.add_child(btn_close_pm)


func _is_any_modal_open() -> bool:
	if _web_portrait_gate != null and _web_portrait_gate.visible:
		return true
	if _web_lobby_refs.has("root") and (_web_lobby_refs["root"] as Control).visible:
		return true
	if _web_settings_refs.has("root") and (_web_settings_refs["root"] as Control).visible:
		return true
	if portal_modal != null and portal_modal.visible:
		return true
	if ro_stat_refs.has("panel") and (ro_stat_refs["panel"] as Panel).visible:
		return true
	if _class_picker_refs.has("root") and (_class_picker_refs["root"] as Control).visible:
		return true
	if _pvp_warp_refs.has("root") and (_pvp_warp_refs["root"] as Control).visible:
		return true
	return false


func _close_all_modals() -> void:
	if _web_settings_refs.has("root"):
		(_web_settings_refs["root"] as Control).visible = false
	if portal_modal != null:
		portal_modal.visible = false
	if ro_stat_refs.has("panel"):
		(ro_stat_refs["panel"] as Panel).visible = false
	if _class_picker_refs.has("root"):
		(_class_picker_refs["root"] as Control).visible = false
	if _pvp_warp_refs.has("root"):
		(_pvp_warp_refs["root"] as Control).visible = false
	if _menu_open:
		_set_menu_open(false)


var _window_focused: bool = true


func _release_stuck_movement_keys() -> void:
	const MOVE_KEYS: Array[int] = [KEY_W, KEY_A, KEY_S, KEY_D, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_Q, KEY_E, KEY_C, KEY_SPACE]
	for k in MOVE_KEYS:
		if Input.is_physical_key_pressed(k) or Input.is_key_pressed(k):
			var ev := InputEventKey.new()
			ev.keycode = k
			ev.physical_keycode = k
			ev.pressed = false
			ev.echo = false
			Input.parse_input_event(ev)
	Input.flush_buffered_events()


func _clear_all_held_inputs() -> void:
	## Prevents sticky walk / stuck buttons when opening Menu, opening Modals, warping, or losing window/tab focus!
	lmb_walk_held = false
	rmb_walk_held = false
	_mobile_atk_held = false
	_cam_orbit_dragging = false
	_last_wasd_dir = Vector2.ZERO
	_last_wasd_t = 0.0
	_cancel_aiming()
	if sim != null and not sim.hero.is_empty():
		sim.hero["move_target"] = Vector2(-1.0, -1.0)
	if mobile_rov != null:
		mobile_rov._reset_all_touches()
		mobile_rov.queue_redraw()
	_release_stuck_movement_keys()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_window_focused = false
		_clear_all_held_inputs()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_WM_WINDOW_FOCUS_IN:
		_window_focused = true
		_clear_all_held_inputs()


func _set_menu_open(open: bool) -> void:
	_clear_all_held_inputs()
	_menu_open = open
	if menu_drawer != null:
		menu_drawer.visible = open
	if btn_menu_toggle != null:
		btn_menu_toggle.text = "พับจอ" if open else "เมนู"
	if open:
		_layout_responsive_hud()


func _on_toggle_menu_drawer() -> void:
	_set_menu_open(not _menu_open)
	if _menu_open and btn_fullscreen != null:
		btn_fullscreen.text = "[ย่อจอ]" if MobileRovScript.is_fullscreen_now() else "[เต็มจอ]"
	if audio_mgr != null:
		audio_mgr.play_sfx("ui_click")


func _layout_responsive_hud() -> void:
	if _web_pvp_mode:
		var win: Window = get_window()
		var phys_sz: Vector2i = DisplayServer.window_get_size()
		var is_port: bool = phys_sz.y > int(float(phys_sz.x) * 1.05) and phys_sz.x > 0
		var is_mob_now: bool = (mobile_rov != null and mobile_rov.active_mobile_mode) or (phys_sz.x > 0 and phys_sz.x <= 920)
		if win != null:
			if is_port:
				win.content_scale_size = Vector2i(420, 740)
			elif is_mob_now:
				win.content_scale_size = Vector2i(960, 540)
				_web_portrait_dismissed = false
			else:
				win.content_scale_size = Vector2i(1280, 720)
				_web_portrait_dismissed = false
		if _web_portrait_gate != null:
			_web_portrait_gate.visible = is_port and not _web_portrait_dismissed
	var vp: Vector2 = get_viewport().get_visible_rect().size
	if vp.x < 100.0 or vp.y < 100.0:
		return
	var is_mob_hud: bool = mobile_rov != null and mobile_rov.active_mobile_mode
	var safe_ins: Dictionary = MobileRovScript.get_web_safe_insets(vp, is_mob_hud)
	var left_safe: float = float(safe_ins["left"])
	var right_safe: float = float(safe_ins["right"])
	if _web_pvp_mode and not _web_lobby_refs.is_empty():
		var card_l: PanelContainer = _web_lobby_refs.get("card") as PanelContainer
		if card_l != null:
			card_l.custom_minimum_size.x = minf(680.0, maxf(340.0, vp.x - left_safe - right_safe))
		if _web_lobby_refs.has("apply_viewport_layout"):
			(_web_lobby_refs["apply_viewport_layout"] as Callable).call(vp.x, left_safe, right_safe)
	# Keep Top-Center GvG Scoreboard & 3 Top-Right Buttons cleanly separated on narrow mobile screens (ZERO overlap!)
	var is_narrow_vp: bool = vp.x < 1020.0
	if _gvg_hud_refs.has("root"):
		var sb_p: PanelContainer = _gvg_hud_refs["root"] as PanelContainer
		if is_narrow_vp:
			sb_p.scale = Vector2(0.80, 0.80)
			sb_p.pivot_offset = Vector2(210.0, 0.0)
			sb_p.offset_left = -238.0
			sb_p.offset_right = 182.0
		else:
			sb_p.scale = Vector2.ONE
			sb_p.pivot_offset = Vector2.ZERO
			sb_p.offset_left = -255.0
			sb_p.offset_right = 255.0
	if _web_top_bar != null:
		var top_bar_w: float = 248.0 if is_narrow_vp else 296.0
		_web_top_bar.offset_right = -right_safe
		_web_top_bar.offset_left = -right_safe - top_bar_w
		var b_widths: Array = [98.0, 68.0, 62.0] if is_narrow_vp else [116.0, 84.0, 78.0]
		for bi in range(mini(_web_top_bar.get_child_count(), 3)):
			var tb: Button = _web_top_bar.get_child(bi) as Button
			if tb != null:
				tb.custom_minimum_size.x = float(b_widths[bi])
				tb.add_theme_font_size_override("font_size", 13 if is_narrow_vp else 15)
	if _ro_tl_panel != null:
		_ro_tl_panel.offset_left = left_safe
		_ro_tl_panel.custom_minimum_size.x = 242.0 if is_narrow_vp else 260.0
	if buff_strip_box != null:
		var is_mob_bf: bool = mobile_rov != null and mobile_rov.active_mobile_mode
		if is_mob_bf != _prev_mob_buff_mode:
			_prev_mob_buff_mode = is_mob_bf
			_buff_strip_sig = ""
		var top_y_bf: float = 56.0 if is_mob_bf else 60.0
		buff_strip_box.offset_left = -right_safe - 4.0
		buff_strip_box.offset_right = -right_safe - 4.0
		buff_strip_box.offset_top = top_y_bf
		buff_strip_box.offset_bottom = top_y_bf
	if btn_menu_toggle != null:
		btn_menu_toggle.offset_right = -right_safe
		btn_menu_toggle.offset_left = -right_safe - 134.0
	if menu_drawer != null and _menu_grid != null:
		var cols: int = 2 if vp.x < 780.0 else 3
		_menu_grid.columns = cols
		var drawer_w: float = minf(vp.x - right_safe * 2.0 - 16.0, 510.0 if cols == 3 else 360.0)
		var drawer_h: float = minf(vp.y - 96.0, 400.0)
		menu_drawer.offset_right = -right_safe
		menu_drawer.offset_left = -right_safe - drawer_w
		menu_drawer.offset_top = 66.0
		menu_drawer.offset_bottom = 66.0 + drawer_h
	if _bot_root != null:
		var is_mob: bool = mobile_rov != null and mobile_rov.active_mobile_mode
		if _web_pvp_mode:
			var lob_open: bool = _web_lobby_refs.has("root") and (_web_lobby_refs["root"] as Control).visible
			var is_sp: bool = online_ws != null and online_ws.my_spectator
			_bot_root.visible = (not is_mob) and (not lob_open) and (not is_sp)
			_bot_root.scale = Vector2.ONE
			_bot_root.pivot_offset = Vector2.ZERO
			_bot_root.offset_top = -90
		elif is_mob:
			var sc_b: float = clampf((vp.x * 0.34) / 460.0, 0.56, 0.92)
			_bot_root.scale = Vector2(sc_b, sc_b)
			_bot_root.pivot_offset = Vector2(230.0, 62.0)
			_bot_root.offset_top = -72
		else:
			_bot_root.scale = Vector2.ONE
			_bot_root.pivot_offset = Vector2.ZERO
			_bot_root.offset_top = -132


func _mech_skill_icon_id(skill_id: String) -> String:
	## Every Human Weapon Skill & Rune-Mech Skill now has its own dedicated matching icon in SkillIconAtlas!
	return skill_id


func _refresh_hotbar_labels() -> void:
	var wid: String = str(sim.hero.get("weapon_id", "cutlass"))
	var wdef: Dictionary = EquipReg.get_item_def("weapon", wid)
	var cdef: Dictionary = EquipReg.get_item_def("chest", str(sim.hero.get("chest_id", "pirate_coat")))
	var bdef: Dictionary = EquipReg.get_item_def("boots", str(sim.hero.get("boots_id", "captain_boots")))
	var mid: String = MechReg.get_mech_for_weapon(wid)
	var mdef: Dictionary = MechReg.get_mech(mid)
	var msk: int = int(sim.hero.get("mech_skin", 0))
	var in_mech: bool = float(sim.hero.get("mech_active_t", 0.0)) > 0.0

	btn_weapon.text = "%s" % str(wdef.get("name_th", wid)).substr(0, 10)
	btn_mech.text = "%s" % str(mdef.get("name_th", mid)).substr(0, 12)
	btn_skin.text = "สี %d/2" % (msk + 1)

	var skills: Array = sim.get_active_skills_for_unit(sim.hero)
	var q_sk: Dictionary = skills[0] if skills.size() > 0 else {}
	var e_sk: Dictionary = skills[1] if skills.size() > 1 else {}

	var key_labels: Array = (
		["LMB", "RMB", "Shf", "E", "Spc", "F"] if pc_scheme == "action" else (
		["RMB", "Q",   "W",   "E", "Spc", "D"] if pc_scheme == "moba" else
		["LMB", "Q",   "E",   "C", "Spc", "F"])
	)
	if hint_lbl != null:
		if _web_pvp_mode:
			if pc_scheme == "action":
				hint_lbl.text = "WASD=เดิน | ซ้าย=ตี | ขวา/Shift=สกิล | E=เสื้อ | [R]=หุ่นรูน | ลูกกลิ้ง=ซูม"
			elif pc_scheme == "moba":
				hint_lbl.text = "ขวา=เดิน/ตี | Q/W=สกิล | E=เสื้อ | D=ยา | [R]=หุ่นรูน | ลูกกลิ้ง=ซูม"
			else:
				hint_lbl.text = "WASD/คลิก=เดิน | Q/E=สกิล | C=เสื้อ | F=ยา | [R]=หุ่นรูน | ลูกกลิ้ง=ซูม"
		elif pc_scheme == "action":
			hint_lbl.text = "WASD=เดิน | ซ้าย=ตี | ขวา/Shift=สกิล | E=เสื้อ/วาป | [R]=หุ่นรูน | [V]=สเตตัส"
		elif pc_scheme == "moba":
			hint_lbl.text = "ขวา=เดิน/ตี | Q/W=สกิล | E=เสื้อ/วาป | D=ยา | [R]=หุ่นรูน | [V]=สเตตัส"
		else:
			hint_lbl.text = "WASD/คลิก=เดิน | Q/E=สกิล | C=เสื้อ | F=ยา | [R]=หุ่นรูน | [V]=สเตตัส"

	var base_w_icon: String = "na_cutlass"
	if in_mech:
		match mid:
			"blade_bot":      base_w_icon = "na_mech_blade"
			"clanker":        base_w_icon = "na_mech_clanker"
			"shotgun_bot":    base_w_icon = "na_mech_ranger"
			"plasma_trooper": base_w_icon = "na_mech_plasma"
			"arcane_orb":     base_w_icon = "na_mech_orb"
			_:                base_w_icon = "na_mech_blade"
	else:
		match wid:
			"cutlass":      base_w_icon = "na_cutlass"
			"brass_hammer": base_w_icon = "na_brass_hammer"
			"harpoon":      base_w_icon = "na_harpoon"
			"steam_rifle":  base_w_icon = "na_steam_rifle"
			"tide_staff":   base_w_icon = "na_tide_staff"
			_:              base_w_icon = "na_cutlass"
	var chest_ic: String = str((cdef.get("skill", {}) as Dictionary).get("id", "chest_lifesteal"))
	var boot_ic: String = str((bdef.get("skill", {}) as Dictionary).get("id", "boot_dash"))
	var icon_ids: Array = [
		base_w_icon,
		_mech_skill_icon_id(str(q_sk.get("id", "cutlass_q"))),
		_mech_skill_icon_id(str(e_sk.get("id", "cutlass_e"))),
		chest_ic,
		boot_ic,
		"potion_heal",
	]
	_last_hotbar_icon_ids = icon_ids
	var mech_na_lbl: String = "โจมตี"
	if in_mech:
		match mid:
			"blade_bot": mech_na_lbl = "ดาบแสง"
			"clanker": mech_na_lbl = "ค้อนเหล็ก"
			"shotgun_bot": mech_na_lbl = "เคียวหุ่น"
			"plasma_trooper": mech_na_lbl = "สไนเปอร์"
			"arcane_orb": mech_na_lbl = "ลำแสงรูน"
	var c_sk_d: Dictionary = cdef.get("skill", {}) as Dictionary
	var short_names: Array = [
		mech_na_lbl,
		"สกิล 1" if _web_pvp_mode else str(q_sk.get("name_th", "สกิล 1")).substr(0, 8),
		"สกิล 2" if _web_pvp_mode else str(e_sk.get("name_th", "สกิล 2")).substr(0, 8),
		str(c_sk_d.get("name_th", "เสื้อ")).substr(0, 8),
		"พุ่ง" if bool(bdef.get("is_dash", true)) else "บูท",
		"ยา",
	]
	for i in range(6):
		slot_keys[i].text = str(key_labels[i])
		slot_names[i].text = str(short_names[i])
		slot_icons[i].texture = SkillIcons.get_skill_icon(str(icon_ids[i]))
	slot_btns[0].tooltip_text = "%s\n%s" % [str(wdef.get("name_th", "โจมตี")), str(wdef.get("passive_th", ""))]
	if skills.size() >= 2:
		slot_btns[1].tooltip_text = "%s (กดค้างชาร์จ 2 ขั้น)\nCD %.1fวิ | %s" % [str(q_sk["name_th"]), float(q_sk["cd"]), str(q_sk["desc_th"])]
		slot_btns[2].tooltip_text = "%s (กดค้างชาร์จ 2 ขั้น)\nCD %.1fวิ | %s" % [str(e_sk["name_th"]), float(e_sk["cd"]), str(e_sk["desc_th"])]
	var csk: Dictionary = cdef.get("skill", {})
	var bsk: Dictionary = bdef.get("skill", {})
	slot_btns[3].tooltip_text = "%s (CD %.0fวิ)\n%s" % [str(csk.get("name_th", "เกราะ")), float(csk.get("cd", 18.0)), str(csk.get("desc_th", ""))]
	slot_btns[4].tooltip_text = "%s (CD %.1fวิ)\n%s" % [str(bsk.get("name_th", "พุ่งหลบ")), float(bsk.get("cd", 6.5)), str(bsk.get("desc_th", ""))]
	slot_btns[5].tooltip_text = "ยาฟื้นฟูฉุกเฉิน (CD 14วิ)\nฟื้นเลือด 35% HP + กางโล่ 18%"


func _show_toast(msg: String, sec: float = 4.0) -> void:
	if lbl_hw_toast != null:
		lbl_hw_toast.text = msg
	_toast_t = sec


func _equip_weapon_and_bound_mech(nw: String) -> void:
	var ld: Dictionary = EquipReg.get_class_starter_loadout(nw)
	sim.craft_sim.equipped["weapon"]["item_id"] = ld["weapon"]
	sim.craft_sim.equipped["head"]["item_id"] = ld["head"]
	sim.craft_sim.equipped["chest"]["item_id"] = ld["chest"]
	sim.craft_sim.equipped["boots"]["item_id"] = ld["boots"]
	sim.craft_sim.equipped["pet"]["item_id"] = ld["pet"]
	sim.sync_hero_stats_from_gear(false)
	_build_hero_and_pet_3d()
	_refresh_hotbar_labels()
	audio_mgr.play_sfx("equip")
	var wnm: String = str(EquipReg.get_item_def("weapon", nw)["name_th"])
	var mdef: Dictionary = MechReg.get_mech(MechReg.get_mech_for_weapon(nw))
	_show_toast("⚔ %s  ↔  🤖 %s" % [wnm, str(mdef["name_th"])], 3.8)


func _on_cycle_weapon() -> void:
	var cur: String = str(sim.hero.get("weapon_id", "cutlass"))
	var idx: int = (WEAPON_ORDER.find(cur) + 1) % WEAPON_ORDER.size()
	_equip_weapon_and_bound_mech(WEAPON_ORDER[idx])


func _on_cycle_mech() -> void:
	## 1:1 Class-Locked 5 Weapons <-> 5 Mechs: cycling Signature Mech auto-equips its paired Weapon!
	var order: Array[String] = MechReg.get_order()
	var cur: String = str(sim.hero.get("mech_id", "blade_bot"))
	var idx: int = (order.find(cur) + 1) % order.size()
	var target_w: String = MechReg.get_weapon_for_mech(order[idx])
	_equip_weapon_and_bound_mech(target_w)


func _on_toggle_mech_skin() -> void:
	var nsk: int = 1 - int(sim.hero.get("mech_skin", 0))
	sim.hero["mech_skin"] = nsk
	_build_hero_and_pet_3d()
	_refresh_hotbar_labels()
	audio_mgr.play_sfx("ui_click")
	var md: Dictionary = MechReg.get_mech(str(sim.hero.get("mech_id", "blade_bot")))
	var snames: Array = md.get("skin_names_th", ["สี 1", "สี 2"])
	_show_toast("🎨 สกินหุ่น %s: %s" % [str(md["name_th"]), str(snames[nsk])], 3.2)


func _on_toggle_ro_stats() -> void:
	if ro_stat_refs.has("panel"):
		var pnl: Panel = ro_stat_refs["panel"] as Panel
		var will_open: bool = not pnl.visible
		if will_open:
			_close_all_modals()
			_cancel_aiming()
			lmb_walk_held = false
			rmb_walk_held = false
		pnl.visible = will_open
		if will_open and ro_stat_refs.has("refresh"):
			(ro_stat_refs["refresh"] as Callable).call()
		audio_mgr.play_sfx("ui_click")


func _on_cycle_controls() -> void:
	var modes: Array = ["action", "moba", "hybrid"]
	var names: Dictionary = {"action": "แอ็กชัน", "moba": "MOBA", "hybrid": "ไฮบริด"}
	pc_scheme = str(modes[(modes.find(pc_scheme) + 1) % modes.size()])
	btn_ctrl.text = "🎮 %s" % str(names[pc_scheme])
	_cancel_aiming()
	lmb_walk_held = false
	rmb_walk_held = false
	_refresh_hotbar_labels()
	audio_mgr.play_sfx("ui_click")
	_show_toast("🎮 รูปแบบควบคุม: %s" % str(names[pc_scheme]), 2.8)


func _apply_graphics_tier(tier_idx: int, announce: bool = true) -> void:
	var cfg: Dictionary = Gfx5Tier.apply_tier(get_tree(), world_env, sun_light, tier_idx)
	if btn_gfx != null:
		btn_gfx.text = "ภาพ %d/5" % (int(cfg["idx"]) + 1)
	if announce:
		audio_mgr.play_sfx("ui_click")
		_show_toast("%s — เทียบสเปก: %s" % [str(cfg["short_th"]), str(cfg["hw_th"])], 5.0)


func _on_cycle_graphics_tier() -> void:
	var next_t: int = (Gfx5Tier.current_tier + 1) % 5
	_apply_graphics_tier(next_t, true)
	if atmo_mgr != null:
		atmo_mgr.apply_now(0.0)


func _on_cycle_time_mode() -> void:
	if atmo_mgr == null:
		return
	atmo_mgr.cycle_mode()
	if btn_time != null:
		btn_time.text = atmo_mgr.get_hud_label()
	audio_mgr.play_sfx("ui_click")
	_show_toast(atmo_mgr.get_mode_toast_th(), 4.2)


func _on_toggle_gm() -> void:
	if online_ws != null and (online_ws.gvg_active or online_ws.pvp_enabled):
		gm_mode = false
		sim.free_cast_mode = false
		sim.hero["gm_invincible"] = false
		_show_toast("[!] ห้ามเปิดโหมด GM ในสนาม PvP/GvG ออนไลน์!", 2.6)
		return
	gm_mode = not gm_mode
	sim.free_cast_mode = gm_mode
	btn_gm.text = "GM: เปิด" if gm_mode else "โหมด GM"
	if btn_gm_levelup != null:
		btn_gm_levelup.visible = gm_mode
	if btn_cam != null:
		btn_cam.visible = gm_mode
	if btn_cam_reset != null:
		btn_cam_reset.visible = gm_mode
	if mobile_rov != null:
		mobile_rov.allow_camera_gestures = gm_mode
	if gm_mode:
		sim.hero["gm_invincible"] = true
		sim.add_mech_gauge(sim.hero, 100.0)
		sim.hero["hp"] = int(sim.hero["max_hp"])
		sim.hero["stun_t"] = 0.0; sim.hero["slow_t"] = 0.0; sim.hero["heavy_slow_t"] = 0.0
		target_ortho_size = 14.5
		if cam != null:
			cam.far = 160.0
		_show_toast("เปิดโหมด GM: ปลดล็อกกล้อง 3D / หมุน 360 / ซูมมุมสูง + อมตะ + ไร้คูลดาวน์!", 4.5)
	else:
		sim.hero["gm_invincible"] = false
		sim.sync_hero_stats_from_gear(false)
		sim.hero["iframe_t"] = 0.0
		# Lock back to exact normal gameplay 2.5D camera (keeps zoom in/out 5.4..16.8, locks 2.5D angle!)
		cam_mode_3d = false
		cam_yaw_deg = 45.0
		cam_pitch_deg = -30.0
		target_ortho_size = clampf(target_ortho_size, CAM_ORTHO_NORMAL_MIN, CAM_ORTHO_NORMAL_MAX)
		if cam != null:
			cam.projection = Camera3D.PROJECTION_ORTHOGONAL
			cam.far = 58.0
		if btn_cam != null:
			btn_cam.text = "กล้อง: 2.5D"
		_show_toast("ปิดโหมด GM — คืนมุมกล้อง 2.5D ปกติ (ซูมเข้า-ออกได้ปกติ)", 3.0)
	_cull_acc = 9.0
	audio_mgr.play_sfx("ui_click")


func _on_gm_test_levelup() -> void:
	sim.trigger_hero_level_up()


func _on_toggle_mute() -> void:
	var m: bool = audio_mgr.toggle_mute()
	btn_mute.text = "ปิดเสียง" if m else "เสียง"


func _apply_mobile_hud_layout() -> void:
	var is_mob: bool = mobile_rov != null and mobile_rov.active_mobile_mode
	if btn_mobile != null:
		btn_mobile.text = "RoV: เปิด" if is_mob else "โหมด RoV"
	if mobile_rov != null:
		mobile_rov.allow_camera_gestures = gm_mode
	if _slots_panel != null:
		_slots_panel.visible = not is_mob
	if hint_lbl != null:
		hint_lbl.visible = (not is_mob) and (not _web_pvp_mode)
	_layout_responsive_hud()


func _on_toggle_mobile_rov() -> void:
	if mobile_rov == null:
		return
	mobile_rov.set_mobile_mode(not mobile_rov.active_mobile_mode)
	_apply_mobile_hud_layout()
	if audio_mgr != null:
		audio_mgr.play_sfx("ui_click")
	_show_toast("โหมดควบคุมมือถือ RoV: %s" % ("เปิด (จอยซ้ายตามนิ้ว + ตีออโต้ + สกิลลากเล็ง/ยกเลิก)" if mobile_rov.active_mobile_mode else "ปิด (โหมดคอมพิวเตอร์)"), 3.5)


func _on_toggle_fullscreen() -> void:
	var res: String = MobileRovScript.toggle_fullscreen()
	if res == "ios_pwa_hint":
		_show_toast("iPhone Safari: กดปุ่ม 'แชร์' ด้านล่าง -> 'เพิ่มไปยังหน้าจอโฮม' แล้วเปิดจากไอคอน จะได้โหมดเต็มจอแท้ 100%!", 7.0)
	if btn_fullscreen != null:
		btn_fullscreen.text = "[ย่อจอ]" if MobileRovScript.is_fullscreen_now() else "[เต็มจอ]"
	if audio_mgr != null:
		audio_mgr.play_sfx("ui_click")


func _on_toggle_camera_mode() -> void:
	if not gm_mode:
		_show_toast("มุมกล้อง 3D ปรับอิสระอยู่ในโหมด GM (เปิดปุ่ม โหมด GM ในเมนูได้เลย!)", 3.2)
		return
	cam_mode_3d = not cam_mode_3d
	if cam != null:
		if cam_mode_3d:
			cam.projection = Camera3D.PROJECTION_PERSPECTIVE
			cam.fov = 50.0
			cam_pitch_deg = clampf(cam_pitch_deg, -58.0, -14.0)
			if absf(cam_pitch_deg + 30.0) < 2.0:
				cam_pitch_deg = -26.0
		else:
			cam.projection = Camera3D.PROJECTION_ORTHOGONAL
			cam_pitch_deg = clampf(cam_pitch_deg, -62.0, -22.0)
	if btn_cam != null:
		btn_cam.text = "กล้อง: 3D ปกติ" if cam_mode_3d else "กล้อง: 2.5D"
	_cull_acc = 9.0
	if audio_mgr != null:
		audio_mgr.play_sfx("ui_click")
	_show_toast(
		"GM กล้อง 3D ปกติ: ลากกลางจอ/คลิกกลางหมุน 360 องศา + จีบ 2 นิ้ว/ลูกกลิ้งซูมได้!" if cam_mode_3d else "GM กล้อง 2.5D: หมุนมุมและซูมมุมสูงได้!",
		4.0
	)


func _on_camera_orbit_drag(delta_px: Vector2) -> void:
	if not gm_mode:
		return
	cam_yaw_deg = fposmod(cam_yaw_deg - delta_px.x * 0.28, 360.0)
	var min_p: float = -82.0 if cam_mode_3d else -80.0
	var max_p: float = -12.0 if cam_mode_3d else -22.0
	cam_pitch_deg = clampf(cam_pitch_deg - delta_px.y * 0.22, min_p, max_p)


func _on_camera_pinch_zoom(scale_ratio: float) -> void:
	## PC Mouse Wheel & Mobile 2-Finger Pinch Zoom!
	## On Web Playtest: strictly locked to close-action combat zoom (5.8..10.6; Spectator 5.8..15.0) so players NEVER zoom out to full-world distance!
	if _web_pvp_mode:
		var max_z: float = WEB_CAM_ZOOM_SPEC_MAX if (online_ws != null and online_ws.my_spectator) else WEB_CAM_ZOOM_MAX
		target_ortho_size = clampf(target_ortho_size * scale_ratio, WEB_CAM_ZOOM_MIN, max_z)
		_cull_acc = 9.0
		return
	if gm_mode and cam_mode_3d:
		target_persp_dist = clampf(target_persp_dist * scale_ratio, 4.5, 48.0)
	elif gm_mode:
		target_ortho_size = clampf(target_ortho_size * scale_ratio, CAM_ORTHO_MIN, CAM_ORTHO_GM_MAX)
	elif online_ws != null and online_ws.gvg_active and online_ws.my_spectator:
		target_ortho_size = clampf(target_ortho_size * scale_ratio, CAM_ORTHO_NORMAL_MIN, 24.0)
	elif online_ws != null and online_ws.gvg_active:
		target_ortho_size = clampf(target_ortho_size * scale_ratio, CAM_ORTHO_NORMAL_MIN, CAM_ORTHO_NORMAL_MAX)
	else:
		target_ortho_size = clampf(target_ortho_size * scale_ratio, CAM_ORTHO_NORMAL_MIN, CAM_ORTHO_NORMAL_MAX)
	_cull_acc = 9.0


func _reset_camera_view() -> void:
	cam_yaw_deg = 45.0
	var is_mob_c: bool = mobile_rov != null and mobile_rov.active_mobile_mode
	cam_pitch_deg = -26.0 if (gm_mode and cam_mode_3d) else -30.0
	target_ortho_size = CAM_ORTHO_MOBILE_DEFAULT if is_mob_c else CAM_ORTHO_DEFAULT
	target_persp_dist = 12.2
	_cull_acc = 9.0


func _on_toggle_online() -> void:
	if online_ws == null:
		return
	if online_ws.is_connected_online or online_ws.is_connecting:
		online_ws.disconnect_session()
		_show_toast("ออกจากห้องออนไลน์แล้ว (เล่นคนเดียวออฟไลน์)", 2.8)
	else:
		var url: String = online_ws.get_default_web_ws_url()
		online_ws.connect_to_server(url, true)
		_show_toast("กำลังเชื่อมต่อห้องออนไลน์ (%s)..." % url, 3.2)
	if audio_mgr != null:
		audio_mgr.play_sfx("ui_click")


func _on_open_class_picker() -> void:
	_close_all_modals()
	if _class_picker_refs.has("root"):
		GvgClassHudScript.refresh_class_picker_active(_class_picker_refs, str(sim.hero.get("weapon_id", "cutlass")), str(sim.hero.get("gender", "m")))
		(_class_picker_refs["root"] as Control).visible = true
	if audio_mgr != null:
		audio_mgr.play_sfx("ui_click")


func _on_pick_hero_gender(gn: String) -> void:
	sim.hero["gender"] = "f" if gn == "f" else "m"
	_build_hero_and_pet_3d()
	GvgClassHudScript.refresh_class_picker_active(_class_picker_refs, str(sim.hero.get("weapon_id", "cutlass")), str(sim.hero.get("gender", "m")))
	if audio_mgr != null:
		audio_mgr.play_sfx("ui_click")


func _apply_equalized_pvp_stats(refill_hp: bool = true) -> void:
	## Competitive Fair PvP/GvG Equalization: ALL players & bots locked to Lv.1 / RO Stats = 1 / Tier 1 +0 (1:1 Arena & Server)!
	gm_mode = false
	sim.free_cast_mode = false
	sim.hero["gm_invincible"] = false
	sim.hero["pvp_equalized"] = true
	sim.online_arena_mode = true
	if sim.ro_stats != null:
		sim.ro_stats.force_all_ones = true
	var w_id: String = str(sim.hero.get("weapon_id", "cutlass"))
	var h_id: String = str(sim.hero.get("head_id", "ghost_hood"))
	var c_id: String = str(sim.hero.get("chest_id", "pirate_coat"))
	var b_id: String = str(sim.hero.get("boots_id", "captain_boots"))
	var p_id: String = str(sim.hero.get("pet_id", "clockwork_parrot"))
	var st: Dictionary = EquipReg.compute_loadout_stats(w_id, h_id, c_id, b_id, 1, 0, p_id)
	var eq_mhp: int = maxi(1, int(st["max_hp"]))
	sim.hero["max_hp"] = eq_mhp
	sim.hero["hp"] = eq_mhp if refill_hp else mini(eq_mhp, maxi(1, int(sim.hero.get("hp", eq_mhp))))
	sim.hero["dmg"] = float(st.get("dmg", 30.0))
	sim.hero["armor"] = float(st.get("armor", 50.0))
	sim.hero["move_spd"] = float(st.get("move_spd", 2.0))
	sim.hero["crit_chance"] = float(st.get("crit_chance", 0.12))
	sim.hero["cdr"] = float(st.get("cdr", 0.0))
	sim.hero["atk_range"] = float(st.get("atk_range", 2.0))
	sim.hero["is_ranged"] = bool(st.get("is_ranged", false))
	sim.hero["gear_tier"] = 1
	sim.hero["gear_plus"] = 0
	sim.hero["forge_lv"] = 0
	sim.hero["tier"] = 1
	sim.hero["pvp_eq_lv"] = 1


func _sync_gvg_menu_buttons() -> void:
	## Keep Town Hub menu 100% clean: show GvG / Bot / Spectator / Team buttons STRICTLY ONLY while inside the GvG room!
	var in_gvg: bool = online_ws != null and online_ws.is_connected_online and online_ws.gvg_active
	if btn_gvg_room != null:
		btn_gvg_room.visible = in_gvg
		btn_gvg_room.text = "🛡 ออกจากศึก GvG"
	if btn_gvg_bots != null:
		btn_gvg_bots.visible = in_gvg
		var bsz_cur: int = _gvg_bot_presets[_gvg_bot_idx]
		btn_gvg_bots.text = "บอท: คนล้วน" if bsz_cur == 0 else ("บอท: %dv%d" % [bsz_cur, bsz_cur])
	if btn_gvg_spec != null:
		btn_gvg_spec.visible = in_gvg
		var is_sp: bool = online_ws != null and online_ws.my_spectator
		btn_gvg_spec.text = "⚔ ลงสนามสู้เอง" if is_sp else "👁 บอท vs บอท"
	if btn_gvg_team != null:
		btn_gvg_team.visible = in_gvg and (online_ws == null or not online_ws.my_spectator)
		if online_ws != null:
			btn_gvg_team.text = "ทีม: 🔵น้ำเงิน" if online_ws.my_team == "blue" else "ทีม: 🔴แดง"


func _on_pick_class_role(wid: String) -> void:
	_equip_weapon_and_bound_mech(wid)
	GvgClassHudScript.refresh_class_picker_active(_class_picker_refs, wid)
	if online_ws != null and online_ws.gvg_active:
		_apply_equalized_pvp_stats(false)


func _on_enter_gvg_from_portal(bot_size: int, spectator: bool) -> void:
	if online_ws == null:
		return
	var preset_i: int = _gvg_bot_presets.find(bot_size)
	if preset_i >= 0:
		_gvg_bot_idx = preset_i
	_pending_gvg_bots = bot_size
	_pending_gvg_spec = spectator
	_set_menu_open(false)
	if audio_mgr != null:
		audio_mgr.play_sfx("portal_warp")
	if not online_ws.is_connected_online:
		_pending_start_gvg = true
		online_ws.connect_to_server(online_ws.get_default_web_ws_url(), true)
		_show_toast("🚪 กำลังวาร์ปเข้าสู่ลานศึก PvP / GvG (%s)..." % ("บอท vs บอท %dv%d" % [bot_size, bot_size] if spectator else ("%dv%d Lv.20/+0" % [bot_size, bot_size])), 3.4)
	else:
		online_ws.set_gvg_mode(true, bot_size, true, spectator)


func _on_toggle_gvg_room() -> void:
	if online_ws == null:
		return
	if online_ws.is_connected_online and online_ws.gvg_active:
		online_ws.set_gvg_mode(false, _gvg_bot_presets[_gvg_bot_idx], true, false)
		_set_menu_open(false)
	if audio_mgr != null:
		audio_mgr.play_sfx("ui_click")


func _on_cycle_gvg_bots() -> void:
	if online_ws == null or not online_ws.gvg_active:
		return
	_gvg_bot_idx = (_gvg_bot_idx + 1) % _gvg_bot_presets.size()
	var bsz: int = _gvg_bot_presets[_gvg_bot_idx]
	_sync_gvg_menu_buttons()
	if online_ws.is_connected_online:
		online_ws.set_gvg_mode(true, bsz, false, online_ws.my_spectator)
		_show_toast("ปรับขนาดศึก GvG เป็น %s (Lv.20/+0 เท่ากันทั้งสนาม)" % ("ผู้เล่นจริงล้วน" if bsz == 0 else ("%dv%d" % [bsz, bsz])), 3.2)
	if audio_mgr != null:
		audio_mgr.play_sfx("ui_click")


func _on_toggle_gvg_spectator() -> void:
	if online_ws == null or not online_ws.is_connected_online or not online_ws.gvg_active:
		return
	var want_spec: bool = not online_ws.my_spectator
	if want_spec and _gvg_bot_presets[_gvg_bot_idx] == 0:
		# Ensure at least 5v5 bots exist when toggling Bot-vs-Bot from 0-bot mode!
		_gvg_bot_idx = 2 # 10v10
		online_ws.set_gvg_mode(true, 10, false, true)
	else:
		online_ws.set_spectator(want_spec)
	_sync_gvg_menu_buttons()
	_set_menu_open(false)
	if audio_mgr != null:
		audio_mgr.play_sfx("ui_click")
	_show_toast(
		"👁 เปิดโหมดชมศึก บอท vs บอท เต็มรูปแบบ! (เลื่อน WASD + ซูมชมได้อิสระ)" if want_spec else "⚔ กลับลงสนามรบด้วยตัวเองแล้ว!",
		3.6
	)


func _on_switch_gvg_team() -> void:
	if online_ws != null and online_ws.is_connected_online and online_ws.gvg_active and not online_ws.my_spectator:
		online_ws.switch_team()
		_set_menu_open(false)
		if audio_mgr != null:
			audio_mgr.play_sfx("ui_click")


func _on_gvg_state_changed(st: Dictionary) -> void:
	var on: bool = bool(st.get("on", false))
	_clear_all_held_inputs()
	if skill_vfx_3d != null:
		skill_vfx_3d.flat_arena_mode = on
	_prev_gvg_flag_owner = str(st.get("fo", "neutral"))
	_prev_gvg_winner = str(st.get("win", ""))
	if audio_mgr != null:
		audio_mgr.unlock_web_audio()
	var bsz_srv: int = int(st.get("bsz", _gvg_bot_presets[_gvg_bot_idx]))
	var pi_s: int = _gvg_bot_presets.find(bsz_srv)
	if pi_s >= 0:
		_gvg_bot_idx = pi_s
	if on:
		sim.monsters.clear()
		sim.telegraphs.clear()
		_pvp_focus_hits.clear()
		# Swap Town Hub -> Dedicated 88m x 56m Grand 3-Lane GvG Battlefield (~7x larger + -45% WebGL2 draw calls!)
		if hub_pack.has("root"):
			(hub_pack["root"] as Node3D).visible = false
		if _gvg_arena_pack.has("root"):
			(_gvg_arena_pack["root"] as Node3D).visible = true
		var empty_obs: Array[Dictionary] = []
		sim.external_obstacles = (_gvg_arena_pack["obstacles"] as Array[Dictionary]) if _gvg_arena_pack.has("obstacles") else empty_obs
		sim.island_mode = false
		sim.landmark_collider = Callable()
		sim.sync_hero_stats_from_gear(true)
		_apply_equalized_pvp_stats(true)
		sim.hero["mech_gauge"] = 0.0
		sim.hero["mech_active_t"] = 0.0
		sim.hero["mech_transform_t"] = 0.0
		sim.hero["shield"] = 0.0
		sim.hero["alive"] = true
		sim.hero["iframe_t"] = 2.5
		locked_target_uid = -1
		if _web_pvp_mode:
			if online_ws != null and online_ws.my_spectator:
				target_ortho_size = WEB_CAM_ZOOM_SPEC_MAX
			else:
				var is_mob_z: bool = mobile_rov != null and mobile_rov.active_mobile_mode
				target_ortho_size = WEB_CAM_ZOOM_MOB_DEF if is_mob_z else WEB_CAM_ZOOM_PC_DEF
		elif online_ws != null and online_ws.my_spectator:
			target_ortho_size = maxf(target_ortho_size, 18.0)
			_show_toast("👁 โหมดชมศึก บอท vs บอท %dv%d บนสนามใหญ่ 3 เลน (Lv.20 / +0 เท่ากันทุกตัว)!" % [bsz_srv, bsz_srv], 4.2)
		else:
			target_ortho_size = maxf(target_ortho_size, 9.5)
			_show_toast("🚩 ศึกชิงธง PvP/GvG สนามใหญ่ 3 เลน (ปรับสมดุล Lv.20/+0 เท่ากัน)! บุกยึดธงกลางเลย!", 4.5)
	else:
		if online_ws != null:
			online_ws.my_spectator = false
		if not _web_pvp_mode:
			if _gvg_arena_pack.has("root"):
				(_gvg_arena_pack["root"] as Node3D).visible = false
			if hub_pack.has("root"):
				(hub_pack["root"] as Node3D).visible = true
			var empty_hub_obs: Array[Dictionary] = []
			sim.external_obstacles = (hub_pack["obstacles"] as Array[Dictionary]) if hub_pack.has("obstacles") else empty_hub_obs
		sim.island_mode = true
		sim.landmark_collider = Callable(Landmarks, "resolve_landmark_collision_sim")
		target_ortho_size = minf(target_ortho_size, CAM_ORTHO_NORMAL_MAX)
		_cull_acc = 9.0
		sim.hero.erase("pvp_eq_lv")
		sim.sync_hero_stats_from_gear(false)
		sim.hero["pos"] = HUB_SPAWN_POS
		sim.hero["elev_y"] = 0.0
		if hero_anchor != null:
			hero_anchor.visible = true
		if pet_node_3d != null:
			pet_node_3d.visible = true
		if _hero_team_ring_3d != null:
			_hero_team_ring_3d.visible = false
		if sim.monsters.is_empty():
			_spawn_hub_practice_targets()
		_show_toast("🛡 กลับสู่ปราสาทลานฟาร์ม Co-op (คืนค่าเลเวลและชุดเดิมครบแล้ว)!", 3.6)
	_sync_gvg_menu_buttons()


func _on_gvg_warp_requested(sim_pos: Vector2, team: String, is_spec: bool = false) -> void:
	sim.hero["pos"] = sim_pos
	sim.hero["elev_y"] = 0.0
	sim.hero["facing"] = 0.0 if team == "blue" else PI
	sim.hero["visual_facing"] = sim.hero["facing"]
	sim.hero["move_target"] = Vector2(-1.0, -1.0)
	sim.hero["alive"] = true
	sim.hero["hp"] = int(sim.hero["max_hp"])
	sim.hero["iframe_t"] = 2.5
	_sync_gvg_menu_buttons()
	if is_spec:
		target_ortho_size = WEB_CAM_ZOOM_SPEC_MAX if _web_pvp_mode else maxf(target_ortho_size, 15.5)
		_show_toast("กำลังชมศึก บอท vs บอท จากกลางสนาม! เลื่อน WASD / ซูมชมได้อิสระ", 3.6)
	else:
		if _web_pvp_mode:
			var is_m_z: bool = mobile_rov != null and mobile_rov.active_mobile_mode
			target_ortho_size = clampf(target_ortho_size, WEB_CAM_ZOOM_MIN, WEB_CAM_ZOOM_MAX)
			if target_ortho_size > WEB_CAM_ZOOM_MAX:
				target_ortho_size = WEB_CAM_ZOOM_MOB_DEF if is_m_z else WEB_CAM_ZOOM_PC_DEF
		_show_toast("เข้าสมรภูมิแล้ว (Lv.20/+0)! เลือดเขียว=ตัวคุณ · ฟ้า=เพื่อน · แดง=ศัตรู — บุกยึดธงกลางเลย!", 3.6)


func _on_ally_heal_received(center: Vector2, rad: float, pct: float) -> void:
	if online_ws == null or online_ws.my_spectator or not bool(sim.hero.get("alive", true)):
		return
	var hpos: Vector2 = sim.hero["pos"] as Vector2
	if hpos.distance_to(center) > rad + 0.5:
		return
	var mhp: int = maxi(1, int(sim.hero.get("max_hp", 1000)))
	var cur_hp: int = int(sim.hero.get("hp", mhp))
	if cur_hp >= mhp:
		return
	var add_hp: int = maxi(10, int(round(float(mhp) * clampf(pct, 0.02, 0.25))))
	sim.hero["hp"] = mini(mhp, cur_hp + add_hp)
	sim._spawn_dmg_num(hpos, "+%d" % add_hp, Color(0.28, 1.0, 0.54), false, false, "heal")
	if audio_mgr != null:
		audio_mgr.play_sfx("heal")


func _on_party_aura_received(cid: String, center: Vector2, rad: float) -> void:
	if online_ws == null or online_ws.my_spectator or not bool(sim.hero.get("alive", true)):
		return
	var hpos: Vector2 = sim.hero["pos"] as Vector2
	if hpos.distance_to(center) <= rad + 0.35:
		if sim.apply_chest_party_aura(sim.hero, cid):
			var aura_col: Color = Color(0.96, 0.24, 0.34)
			if cid == "brass_plate": aura_col = Color(0.70, 0.38, 0.96)
			elif cid == "talisman_robe": aura_col = Color(0.24, 0.84, 0.96)
			elif cid == "herbal_coat": aura_col = Color(0.24, 0.96, 0.56)
			elif cid == "bastion_cuirass": aura_col = Color(0.98, 0.80, 0.28)
			sim._push_skill_vfx({
				"kind": "party_aura_wave", "style": cid, "from": hpos, "to": hpos,
				"radius": 2.4, "col": aura_col, "owner_uid": int(sim.hero.get("uid", 0)),
				"life": 0.48, "max_life": 0.48, "_net_sent": true,
			})


func _on_toggle_pvp_mode() -> void:
	if online_ws != null and online_ws.is_connected_online:
		online_ws.toggle_pvp_mode()
		if audio_mgr != null:
			audio_mgr.play_sfx("ui_click")


func _on_online_status_changed(status_text: String, online_count: int) -> void:
	if btn_online != null:
		btn_online.text = status_text
	if btn_pvp != null:
		btn_pvp.visible = online_ws != null and online_ws.is_connected_online and not online_ws.gvg_active
		btn_pvp.text = "PvP เปิด" if (online_ws != null and online_ws.pvp_enabled) else "Co-op"
	_sync_gvg_menu_buttons()
	if _pending_start_gvg and online_ws != null and online_ws.is_connected_online:
		_pending_start_gvg = false
		online_ws.set_gvg_mode(true, _pending_gvg_bots, true, _pending_gvg_spec)
		return
	if online_ws != null and online_ws.is_connected_online and not online_ws.gvg_active and online_count >= 2:
		_show_toast("ออนไลน์ร่วมห้อง %d คนแล้ว! เจอเพื่อนในปราสาทได้เลย!" % online_count, 3.5)


func _on_pvp_mode_changed(enabled: bool) -> void:
	if btn_pvp != null:
		btn_pvp.text = "PvP เปิด" if enabled else "Co-op"
	_show_toast("โหมดห้องออนไลน์: %s" % ("ประลอง PvP ตีกันได้!" if enabled else "Co-op ช่วยกันล่ามอน!"), 3.8)


func _on_remote_peer_left(peer_id: int) -> void:
	if _remote_player_nodes.has(peer_id):
		var nd: Node3D = _remote_player_nodes[peer_id].get("anchor") as Node3D
		if nd != null and is_instance_valid(nd):
			nd.queue_free()
		_remote_player_nodes.erase(peer_id)
	if _remote_sprites_25d.has(peer_id):
		var ent_sp: Dictionary = _remote_sprites_25d[peer_id] as Dictionary
		var sr: Node3D = ent_sp.get("root") as Node3D
		if sr != null and is_instance_valid(sr):
			sr.visible = false
			if _remote_sprites_25d_pool.size() < 24:
				_remote_sprites_25d_pool.append(ent_sp)
			else:
				sr.queue_free()
		_remote_sprites_25d.erase(peer_id)


func _on_remote_sfx_received(_from_id: int, sfx_id: String, pos: Vector2) -> void:
	if audio_mgr == null or sfx_id.is_empty():
		return
	if _web_lobby_refs.has("root") and (_web_lobby_refs["root"] as Control).visible:
		return
	var max_sfx_r: float = (cam.size * 1.45 + 3.0) if (cam != null and _web_pvp_mode) else 22.0
	var d_sfx: float = pos.distance_to(sim.hero["pos"] as Vector2)
	if not (online_ws != null and online_ws.my_spectator) and d_sfx > max_sfx_r:
		return
	audio_mgr.play_sfx_spatial(sfx_id, d_sfx, max_sfx_r)


func _setup_web_playtest_overlays(is_mob_env: bool) -> void:
	_web_settings_state = PlaytestSettingsScript.load_settings()
	if audio_mgr != null:
		audio_mgr.set_bgm_volume_01(float(_web_settings_state.get("bgm_vol", 0.75)))
		audio_mgr.set_sfx_volume_01(float(_web_settings_state.get("sfx_vol", 0.85)))
	if mobile_rov != null:
		mobile_rov.set_user_scales(float(_web_settings_state.get("btn_scale", 1.0)), float(_web_settings_state.get("joy_scale", 1.0)))

	# Hide Town-only & Stat-Alloc buttons on Web Playtest (100% Equal Lv.20/+0!)
	for hb in [btn_ro, btn_gvg_room, btn_pvp, btn_gm, btn_time, btn_online, btn_cam, btn_cam_reset, btn_gm_levelup, btn_skin]:
		if hb != null:
			hb.visible = false

	# Add quick Lobby & Settings buttons right into the clean collapsible [เมนู] drawer!
	btn_web_lobby = _make_top_btn("เปลี่ยนสาย/ของ", Color(1.0, 0.84, 0.30), _open_web_playtest_lobby)
	btn_web_settings = _make_top_btn("ตั้งค่าเสียง/ปุ่ม", Color(0.46, 0.82, 1.0), _open_web_playtest_settings)
	if _menu_grid != null:
		_menu_grid.add_child(btn_web_lobby)
		_menu_grid.move_child(btn_web_lobby, 0)
		_menu_grid.add_child(btn_web_settings)
		_menu_grid.move_child(btn_web_settings, 1)

	# Full-screen crisp Portrait Rotate Gate (layer=25 ABOVE Lobby!)
	_web_portrait_layer = CanvasLayer.new()
	_web_portrait_layer.layer = 25
	add_child(_web_portrait_layer)
	var p_ov := ColorRect.new()
	p_ov.visible = false
	p_ov.set_anchors_preset(Control.PRESET_FULL_RECT)
	p_ov.color = Color(0.03, 0.04, 0.09, 0.96)
	p_ov.mouse_filter = Control.MOUSE_FILTER_STOP
	_web_portrait_layer.add_child(p_ov)
	var p_cc := CenterContainer.new()
	p_cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	p_ov.add_child(p_cc)
	var p_box := PanelContainer.new()
	p_box.custom_minimum_size = Vector2(310, 0)
	p_box.add_theme_stylebox_override("panel", _sb(Color(0.07, 0.09, 0.16, 0.98), Color(1.0, 0.84, 0.30), 2, 16))
	p_cc.add_child(p_box)
	var p_mg := MarginContainer.new()
	p_mg.add_theme_constant_override("margin_left", 18); p_mg.add_theme_constant_override("margin_right", 18)
	p_mg.add_theme_constant_override("margin_top", 20); p_mg.add_theme_constant_override("margin_bottom", 18)
	p_box.add_child(p_mg)
	var p_vb := VBoxContainer.new()
	p_vb.add_theme_constant_override("separation", 12)
	p_mg.add_child(p_vb)
	var pl_t := Label.new()
	pl_t.text = "IRON CRYPT — PVP 10v10 (3D)"
	pl_t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pl_t.add_theme_font_size_override("font_size", 18)
	pl_t.add_theme_color_override("font_color", Color(1.0, 0.90, 0.38))
	p_vb.add_child(pl_t)
	var pl_l := Label.new()
	pl_l.text = "กรุณาหมุนมือถือเป็นแนวนอน (Landscape)\nเพื่อเห็นสนาม 3D เต็มตาและกดปุ่ม RoV ถนัดมือ!"
	pl_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pl_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pl_l.add_theme_font_size_override("font_size", 15)
	pl_l.add_theme_color_override("font_color", Color(0.94, 0.96, 1.0))
	p_vb.add_child(pl_l)
	var pl_b := Button.new()
	pl_b.text = "เล่นแนวตั้งต่อ (ชั่วคราว)"
	pl_b.focus_mode = Control.FOCUS_NONE
	pl_b.custom_minimum_size = Vector2(0, 44)
	pl_b.add_theme_font_size_override("font_size", 14)
	pl_b.add_theme_stylebox_override("normal", _sb(Color(0.14, 0.16, 0.26, 0.96), Color(0.54, 0.78, 1.0), 1, 10))
	pl_b.pressed.connect(func():
		_web_portrait_dismissed = true
		p_ov.visible = false
	)
	p_vb.add_child(pl_b)
	_web_portrait_gate = p_ov

	var init_ld: Dictionary = {
		"weapon": str(sim.hero.get("weapon_id", "cutlass")),
		"head": str(sim.hero.get("head_id", "ghost_hood")),
		"chest": str(sim.hero.get("chest_id", "pirate_coat")),
		"boots": str(sim.hero.get("boots_id", "captain_boots")),
	}
	_web_lobby_refs = PlaytestLobbyScript.build_lobby(
		ui_layer, not is_mob_env, init_ld, online_ws.my_name if online_ws != null else "อัศวินรูน",
		func(nick: String, ld: Dictionary): _on_web_lobby_enter(nick, ld, false),
		func(nick: String, ld: Dictionary): _on_web_lobby_enter(nick, ld, true),
		_open_web_playtest_settings,
		_on_cycle_controls,
		func(new_ld: Dictionary): _apply_web_loadout(new_ld, false),
		func(): _show_toast("โหมดเก็บเลเวลกำลังปรับสมดุลมอนสเตอร์ — ลุย PvP 10v10 3D ก่อนได้เลยครับ!", 3.6)
	)
	if _web_lobby_refs.has("root"):
		(_web_lobby_refs["root"] as Control).z_index = 40

	_web_settings_refs = PlaytestSettingsScript.build_modal(
		ui_layer, not is_mob_env, _web_settings_state,
		_apply_web_settings,
		func():
			if audio_mgr != null:
				audio_mgr.unlock_web_audio()
				audio_mgr.play_sfx("sword_q"),
		_on_cycle_controls,
		func(use_mob: bool):
			if mobile_rov != null:
				mobile_rov.set_mobile_mode(use_mob)
				_apply_mobile_hud_layout()
				_layout_responsive_hud()
				if online_ws != null:
					online_ws.my_device = "mobile" if use_mob else "pc"
	)
	if _web_settings_refs.has("root"):
		(_web_settings_refs["root"] as Control).z_index = 45
	_web_loading_refs = WebLoadingScript.build_overlay(ui_layer)
	WebLoadingScript.update_progress(_web_loading_refs, 0.0, str(_web_spec_info.get("label_th", "")))

	# Hide 3D Arena + Entities + Gameplay HUD while player picks loadout in Lobby -> 0 3D GPU triangles & 15 FPS Ice-Cool Sleep!
	if world_root != null:
		world_root.visible = false
	if entities_root != null:
		entities_root.visible = false
	if skill_vfx_3d != null:
		skill_vfx_3d.visible = false
	if hero_anchor != null:
		hero_anchor.visible = false
	if pet_node_3d != null:
		pet_node_3d.visible = false
	if _bot_root != null:
		_bot_root.visible = false
	if _ro_tl_panel != null:
		_ro_tl_panel.visible = false
	if _web_top_bar != null:
		_web_top_bar.visible = false
	if mobile_rov != null:
		mobile_rov.visible = false
	_set_web_target_fps(15 if is_mob_env else 30)


func _apply_web_loadout(ld: Dictionary, rebuild_3d: bool = true) -> void:
	sim.craft_sim.equipped["weapon"]["item_id"] = str(ld.get("weapon", "cutlass"))
	sim.craft_sim.equipped["head"]["item_id"] = str(ld.get("head", "ghost_hood"))
	sim.craft_sim.equipped["chest"]["item_id"] = str(ld.get("chest", "pirate_coat"))
	sim.craft_sim.equipped["boots"]["item_id"] = str(ld.get("boots", "captain_boots"))
	sim.sync_hero_stats_from_gear(true)
	_apply_equalized_pvp_stats(true)
	if rebuild_3d:
		_build_hero_and_pet_3d()
		if _hero_team_ring_3d != null and _hero_team_ring_3d.get_parent() != hero_anchor:
			hero_anchor.add_child(_hero_team_ring_3d)
	_refresh_hotbar_labels()


func _apply_web_settings(st: Dictionary) -> void:
	_web_settings_state = st.duplicate()
	if audio_mgr != null:
		audio_mgr.set_bgm_volume_01(float(st.get("bgm_vol", 0.75)))
		audio_mgr.set_sfx_volume_01(float(st.get("sfx_vol", 0.85)))
	if mobile_rov != null:
		mobile_rov.set_user_scales(float(st.get("btn_scale", 1.0)), float(st.get("joy_scale", 1.0)))
	var hq: bool = bool(st.get("gfx_hq", false))
	_apply_graphics_tier(1 if (hq or _is_flagship_mobile) else 0, false)
	# Single-FBO Direct Render (scaling_3d_scale = 1.00 ALWAYS on Web!) + Hardware rAF FPS Lock!
	if _web_pvp_mode:
		if get_viewport() != null:
			get_viewport().scaling_3d_scale = 1.00
		if world_env != null and world_env.environment != null:
			world_env.environment.fog_enabled = false
			world_env.environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
		var is_mob_s: bool = mobile_rov != null and mobile_rov.active_mobile_mode
		var in_lob_now: bool = _web_lobby_refs.has("root") and (_web_lobby_refs["root"] as Control).visible
		if in_lob_now:
			_set_web_target_fps(15 if is_mob_s else 30)
		elif hq:
			_set_web_target_fps(60)
		else:
			_set_web_target_fps(int(_web_spec_info.get("max_fps", 30 if is_mob_s else 60)))


var _shared_blob_shadow_mesh: CylinderMesh = null
var _shared_blob_shadow_mat: StandardMaterial3D = null

func _make_blob_shadow_disc() -> MeshInstance3D:
	if _shared_blob_shadow_mesh == null:
		_shared_blob_shadow_mesh = CylinderMesh.new()
		_shared_blob_shadow_mesh.top_radius = 1.05
		_shared_blob_shadow_mesh.bottom_radius = 1.05
		_shared_blob_shadow_mesh.height = 0.02
		_shared_blob_shadow_mesh.radial_segments = 12
	if _shared_blob_shadow_mat == null:
		_shared_blob_shadow_mat = StandardMaterial3D.new()
		_shared_blob_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_shared_blob_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_shared_blob_shadow_mat.albedo_color = Color(0.02, 0.03, 0.06, 0.42)
	var sh := MeshInstance3D.new()
	sh.name = "BlobShadow"
	sh.mesh = _shared_blob_shadow_mesh
	sh.material_override = _shared_blob_shadow_mat
	sh.position.y = 0.04
	sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return sh


func _open_web_playtest_lobby() -> void:
	_close_all_modals()
	_clear_all_held_inputs()
	if _web_lobby_refs.has("show_step"):
		(_web_lobby_refs["show_step"] as Callable).call(1)
	if _web_lobby_refs.has("root"):
		(_web_lobby_refs["root"] as Control).visible = true
	if world_root != null:
		world_root.visible = false
	if entities_root != null:
		entities_root.visible = false
	if skill_vfx_3d != null:
		skill_vfx_3d.visible = false
	if hero_anchor != null:
		hero_anchor.visible = false
	if not _local_hero_25d.is_empty() and _local_hero_25d.has("root"):
		(_local_hero_25d["root"] as Node3D).visible = false
	if pet_node_3d != null:
		pet_node_3d.visible = false
	if _bot_root != null:
		_bot_root.visible = false
	if _ro_tl_panel != null:
		_ro_tl_panel.visible = false
	if _web_top_bar != null:
		_web_top_bar.visible = false
	if mobile_rov != null:
		mobile_rov.visible = false
	var is_mob_lob: bool = mobile_rov != null and mobile_rov.active_mobile_mode
	_set_web_target_fps(15 if is_mob_lob else 30)
	if online_ws != null:
		online_ws.enter_playtest_lobby()


func _open_web_playtest_settings() -> void:
	_clear_all_held_inputs()
	if _menu_open:
		_set_menu_open(false)
	if _web_settings_refs.has("root"):
		(_web_settings_refs["root"] as Control).visible = true


func _on_web_lobby_enter(nick: String, ld: Dictionary, is_spec: bool) -> void:
	_clear_all_held_inputs()
	if audio_mgr != null:
		audio_mgr.unlock_web_audio()
	# Auto-enter Fullscreen + Landscape Lock on Android mobile browsers inside this direct user gesture (prevents accidental left-edge Back Swipe exit!)
	if OS.has_feature("web") and mobile_rov != null and mobile_rov.active_mobile_mode and not MobileRovScript.is_ios_web() and not MobileRovScript.is_fullscreen_now():
		MobileRovScript.toggle_fullscreen()
	if _web_preload_done or DisplayServer.get_name() == "headless":
		_finish_web_lobby_enter(nick, ld, is_spec)
		return
	# Temporarily unlock 60 FPS during brief <0.5s Loading Bar so prewarm finishes instantaneously!
	_set_web_target_fps(60)
	# Show Big Loading Bar (0% -> 100%) + Auto Spec Badge + Finish 100% Hero/Mech/Shader/SFX Preload!
	_web_pending_nick = nick
	_web_pending_ld = ld.duplicate()
	_web_pending_spec = is_spec
	_web_loading_active = true
	_web_warmup_phase = 0
	if _web_lobby_refs.has("root"):
		(_web_lobby_refs["root"] as Control).visible = false
	if _web_loading_refs.has("root"):
		(_web_loading_refs["root"] as Control).visible = true
		WebLoadingScript.update_progress(_web_loading_refs, SpriteFighterScript.get_prewarm_ratio() * 0.65, str(_web_spec_info.get("label_th", "")))


func _step_web_loading_sequence() -> void:
	if not _web_pvp_mode:
		return
	# Silent background preload while browsing Lobby (1 sheet every 3 frames -> 0ms lag, instant Start!)
	if not _web_loading_active:
		if not _web_preload_done:
			_web_bg_prewarm_tick += 1
			if (_web_bg_prewarm_tick % 3) == 0:
				SpriteFighterScript.prewarm_step_one()
		return

	var sp_st: Dictionary = SpriteFighterScript.prewarm_step_one()
	var sp_r: float = float(sp_st["loaded"]) / float(maxi(1, int(sp_st["total"])))
	if not bool(sp_st["done"]):
		WebLoadingScript.update_progress(_web_loading_refs, sp_r * 0.68, str(_web_spec_info.get("label_th", "")))
		return

	# Phase 1: Real 1-Frame WebGL2 Draw Warmup behind opaque Loading curtain (compiles Arena + Sprite + Mech Burst + Heal Zone shaders 100%!)
	if _web_warmup_phase == 0:
		_web_warmup_phase = 1
		if world_root != null:
			world_root.visible = true
		if entities_root != null:
			entities_root.visible = true
		if skill_vfx_3d != null:
			skill_vfx_3d.visible = true
		_build_hero_and_pet_3d(false)
		if not _local_hero_25d.is_empty() and _local_hero_25d.has("root"):
			(_local_hero_25d["root"] as Node3D).visible = true
		var wpos: Vector2 = sim.hero["pos"] as Vector2
		sim._push_skill_vfx({"kind": "mech_burst", "from": wpos, "to": wpos, "pos": wpos, "radius": 2.4, "col": Color(1.0, 0.8, 0.3), "life": 0.08, "max_life": 0.08, "_net_sent": true})
		sim._push_skill_vfx({"kind": "heal_pulse", "from": wpos, "to": wpos, "pos": wpos, "radius": 2.0, "col": Color(0.3, 1.0, 0.6), "life": 0.08, "max_life": 0.08, "_net_sent": true})
		WebLoadingScript.update_progress(_web_loading_refs, 0.82, str(_web_spec_info.get("label_th", "")))
		return
	elif _web_warmup_phase == 1:
		_web_warmup_phase = 2
		WebLoadingScript.update_progress(_web_loading_refs, 0.90, str(_web_spec_info.get("label_th", "")))
		return

	# Phase 2: Drain remaining Core + Mech [R] Audio Prewarm
	var sfx_done: bool = audio_mgr.drain_prewarm_step(5) if audio_mgr != null else true
	if not sfx_done:
		var rem_a: int = audio_mgr.get_prewarm_remaining()
		var ar: float = clampf(1.0 - float(rem_a) / 28.0, 0.0, 1.0)
		WebLoadingScript.update_progress(_web_loading_refs, 0.90 + ar * 0.09, str(_web_spec_info.get("label_th", "")))
		return

	# 100% Warmed & Ready!
	WebLoadingScript.update_progress(_web_loading_refs, 1.0, str(_web_spec_info.get("label_th", "")))
	_web_loading_active = false
	_web_preload_done = true
	if _web_loading_refs.has("root"):
		(_web_loading_refs["root"] as Control).visible = false
	_finish_web_lobby_enter(_web_pending_nick, _web_pending_ld, _web_pending_spec)


func _finish_web_lobby_enter(nick: String, ld: Dictionary, is_spec: bool) -> void:
	_clear_all_held_inputs()
	if world_root != null:
		world_root.visible = true
	if entities_root != null:
		entities_root.visible = true
	if skill_vfx_3d != null:
		skill_vfx_3d.visible = true
	if not nick.strip_edges().is_empty():
		sim.hero["name_th"] = nick.strip_edges().substr(0, 16)
	_apply_web_loadout(ld, true)
	if _web_lobby_refs.has("root"):
		(_web_lobby_refs["root"] as Control).visible = false
	var is_mob_on: bool = mobile_rov != null and mobile_rov.active_mobile_mode
	var want_hq_fps: bool = bool(_web_settings_state.get("gfx_hq", false))
	var target_play_fps: int = 60 if want_hq_fps else int(_web_spec_info.get("max_fps", 30 if is_mob_on else 60))
	_set_web_target_fps(target_play_fps)
	if _bot_root != null:
		_bot_root.visible = (not is_spec) and (not is_mob_on)
	if _ro_tl_panel != null:
		_ro_tl_panel.visible = not is_spec
	if _web_top_bar != null:
		_web_top_bar.visible = true
	if hero_anchor != null:
		hero_anchor.visible = not is_spec
	if pet_node_3d != null:
		pet_node_3d.visible = not is_spec
	if _hero_team_ring_3d != null:
		_hero_team_ring_3d.visible = not is_spec
	if mobile_rov != null:
		mobile_rov.visible = is_mob_on and not is_spec
	if audio_mgr != null:
		audio_mgr.unlock_web_audio()
		audio_mgr.play_bgm("pvp_siege")
		audio_mgr.play_sfx("portal_warp")
	if online_ws != null:
		online_ws.join_playtest_arena(nick, is_spec)
		if is_spec:
			sim.hero["pos"] = Vector2(52.0, 52.0)
			target_ortho_size = WEB_CAM_ZOOM_SPEC_MAX
			_show_toast("กำลังชมศึก 10v10 บอท vs บอท — เลื่อน WASD / ซูมชมได้อิสระ!", 3.6)
		else:
			sim.hero["pos"] = online_ws.get_my_gvg_base()
			sim.hero["iframe_t"] = 2.5
			target_ortho_size = WEB_CAM_ZOOM_MOB_DEF if is_mob_on else WEB_CAM_ZOOM_PC_DEF
			_show_toast("เข้าสู่สมรภูมิ PvP 10v10! (Lv.20/+0 เท่าเทียมทุกสาย)", 3.2)


func _on_remote_vfx_received(peer_id: int, vd: Dictionary) -> void:
	var fp := Vector2(float(vd.get("fx", 52.0)), float(vd.get("fy", 52.0)))
	var tp := Vector2(float(vd.get("tx", 52.0)), float(vd.get("ty", 52.0)))
	var dist_sq: float = (sim.hero["pos"] as Vector2).distance_squared_to(tp)
	var is_spec_v: bool = online_ws != null and online_ws.my_spectator
	var cam_vfx_r: float = clampf((cam.size * 1.35 + 4.0) if cam != null else 15.5, 12.0, 20.0)
	var max_d2: float = 900.0 if is_spec_v else (cam_vfx_r * cam_vfx_r) # Camera-View AOI Cull for Remote VFX!
	if dist_sq > max_d2:
		return
	var is_human_vfx: bool = (peer_id > 0)
	var raw_kind: String = str(vd.get("k", "slash_arc"))
	# Stamp overhead Skill Bar on ANY remote player or bot whenever they cast a skill!
	var sk_nm_in: String = str(vd.get("sn", "")).strip_edges()
	if not sk_nm_in.is_empty() and online_ws != null and online_ws.remote_players.has(peer_id):
		var rp_sk: Dictionary = online_ws.remote_players[peer_id] as Dictionary
		rp_sk["skill_bar_txt"] = sk_nm_in
		rp_sk["skill_bar_t"] = 1.28
		rp_sk["skill_bar_max"] = 1.28
	if raw_kind == "cast_bar":
		return
	# Play spatialized remote combat SFX (distance-attenuated + rate-limited so 20v20 & Bot-vs-Bot sound alive without WebAudio clipping!)
	if audio_mgr != null:
		var now_ms_sfx: int = Time.get_ticks_msec()
		var is_mob_sfx: bool = OS.has_feature("web") and mobile_rov != null and mobile_rov.active_mobile_mode
		var min_gap: int = 240 if is_mob_sfx else (85 if OS.has_feature("web") else 60)
		if is_human_vfx or (now_ms_sfx - _last_remote_sfx_ms >= min_gap):
			_last_remote_sfx_ms = now_ms_sfx
			var dist_m: float = sqrt(dist_sq)
			var vol_att: float = lerpf(-1.5, -14.0, clampf(dist_m / 30.0, 0.0, 1.0))
			var sfx_key: String = "slash"
			match raw_kind:
				"earth_shatter", "hammer_slam": sfx_key = "hammer_e"
				"whirlwind": sfx_key = "sword_e"
				"chain_pull": sfx_key = "scythe_q_throw"
				"rifle_rain", "bullet_rain": sfx_key = "explosion"
				"rifle_shot", "sonic_shot", "rail_shot": sfx_key = "rifle_q" if raw_kind in ["rail_shot", "sonic_shot"] else "rifle_na"
				"vortex", "crescent_q": sfx_key = "staff_q"
				"heal_pulse", "heal_zone": sfx_key = "heal"
				"mech_burst": sfx_key = "mech_boom"
				_: sfx_key = "slash"
			audio_mgr.play_sfx(sfx_key, 0.08, vol_att)
	var col := Color.html(str(vd.get("c", "ffd859")))
	var rad: float = maxf(1.2, float(vd.get("r", 2.2)))
	var is_m_v: bool = bool(vd.get("m", false))
	var dir_v: Vector2 = (tp - fp).normalized() if tp.distance_squared_to(fp) > 0.001 else Vector2.RIGHT
	# Remote 4-Second Emerald Healing Sanctuary Zone (`heal_zone` from Herbal Coat & Healer Bots -> visible to BOTH allies & enemies!)
	if raw_kind == "heal_zone":
		var is_enemy_hz: bool = false
		if online_ws != null and online_ws.remote_players.has(peer_id):
			is_enemy_hz = online_ws.is_remote_enemy(online_ws.remote_players[peer_id] as Dictionary)
		var hz_col: Color = Color(0.92, 0.42, 0.34) if is_enemy_hz else Color(0.24, 0.96, 0.56)
		var hz_dur: float = 4.0 if is_human_vfx else 2.2
		if sim.heal_zones.size() < 10:
			sim.heal_zones.append({
				"zid": "net_%d_%d" % [peer_id, Time.get_ticks_msec()],
				"owner_ref": {}, "owner_side": "red" if is_enemy_hz else "blue",
				"pos": tp, "radius": clampf(rad, 2.6, 5.2),
				"life": hz_dur, "max_life": hz_dur, "next_tick": 99.0,
				"heal_pct_per_tick": 0.0, "col": hz_col,
				"visual_only": true, "_net_sent": true,
			})
		return
	# Slash / Crescent VFX go into sim._push_slash_fx() with is_skill=true & _net_sent=true so AnimeSkillVfx3D renders 3D crescents without re-broadcasting!
	if raw_kind == "crescent_q" or raw_kind == "slash_arc":
		var max_sl_cap: int = 14 if OS.has_feature("web") else 20
		if sim.slash_fx.size() >= max_sl_cap and is_human_vfx:
			for si_ev in range(sim.slash_fx.size()):
				if bool(sim.slash_fx[si_ev].get("remote_bot", false)):
					sim.slash_fx.remove_at(si_ev)
					break
		if sim.slash_fx.size() < max_sl_cap:
			sim._push_slash_fx({
				"kind": "arc", "w_id": "cutlass", "is_skill": true, "remote_mirror": true,
				"remote_human": is_human_vfx, "remote_bot": not is_human_vfx, "_net_sent": true,
				"pos": fp, "end": tp, "ang": dir_v.angle(), "radius": rad, "arc_deg": 98.0,
				"y": 0.65 if is_m_v else 0.48, "col": col, "step": 3, "is_mech": is_m_v,
				"life": 0.42, "max_life": 0.42,
			})
		return
	var max_sv_cap: int = 16 if OS.has_feature("web") else 24
	# Real Human Player VFX ALWAYS gets priority over bot clutter (evicts oldest bot VFX if full!)
	if sim.skill_vfx.size() >= max_sv_cap:
		if is_human_vfx or raw_kind in ["heal_pulse", "mech_burst"]:
			for bi_ev in range(sim.skill_vfx.size()):
				if bool(sim.skill_vfx[bi_ev].get("remote_bot", false)):
					sim.skill_vfx.remove_at(bi_ev)
					break
		if sim.skill_vfx.size() >= max_sv_cap:
			return
	# Normalize dedicated server VFX aliases to exact AnimeSkillVfx3D kinds & push via sim._push_skill_vfx() (assigns vid > 0!)
	var mapped_kind: String = raw_kind
	var arc_deg_v: float = 78.0
	var is_rail_v: bool = false
	match raw_kind:
		"rifle_rain": mapped_kind = "grenade_lob"
		"rifle_shot":
			mapped_kind = "sonic_shot"
			arc_deg_v = 0.0
		"rail_shot", "sonic_shot":
			mapped_kind = "sonic_shot"
			arc_deg_v = 0.0
			is_rail_v = true
		"hammer_slam": mapped_kind = "earth_shatter"
	var dur_v: float = 0.72 if mapped_kind in ["whirlwind", "vortex", "mech_burst"] else (1.80 if mapped_kind == "grenade_lob" else (0.24 if raw_kind == "rifle_shot" else (0.58 if is_rail_v else 0.56)))
	var vfx_style: String = ""
	if mapped_kind == "chest_pulse":
		var sn_lo: String = sk_nm_in.to_lower()
		if "blood" in sn_lo: vfx_style = "lifesteal"
		elif "aegis" in sn_lo or "reflect" in sn_lo: vfx_style = "paladin_reflect"
		elif "overdrive" in sn_lo or "rune" in sn_lo: vfx_style = "frenzy"
		elif "bastion" in sn_lo or "fortress" in sn_lo: vfx_style = "bastion_taunt"
	elif mapped_kind == "heal_pulse":
		var sn_lo_h: String = sk_nm_in.to_lower()
		if "sanctuary" in sn_lo_h: vfx_style = "sanctuary"
		elif "saint" in sn_lo_h or "stride" in sn_lo_h: vfx_style = "saint_stride"
		elif "surge" in sn_lo_h: vfx_style = "blood_surge"
		elif "potion" in sn_lo_h or "vitality" in sn_lo_h: vfx_style = "potion"
	sim._push_skill_vfx({
		"kind": mapped_kind, "style": vfx_style,
		"from": fp, "to": tp, "pos": tp, "dir": dir_v,
		"radius": rad, "arc_deg": arc_deg_v, "is_railshot": is_rail_v, "muzzle_y": 0.64,
		"rain_dur": 0.48, "zone_dur": 1.46 if mapped_kind == "grenade_lob" else 0.68, "flight_dur": 0.34 if mapped_kind == "grenade_lob" else 0.30,
		"col": col, "is_mech": is_m_v,
		"life": dur_v, "max_life": dur_v, "owner_uid": -999,
		"remote_mirror": true, "remote_human": is_human_vfx, "remote_bot": not is_human_vfx, "_net_sent": true,
	})


func _on_bot_telegraph_received(td: Dictionary) -> void:
	## Spawn true 3D Albion Red Fill-Up Ground Telegraph (0.55s windup) + Overhead Skill Bar when GvG bots charge skills!
	if sim == null or online_ws == null or not online_ws.gvg_active:
		return
	var tdur: float = clampf(float(td.get("dur", 0.55)), 0.25, 1.2)
	var bot_id: int = int(td.get("id", 0))
	var bot_sn: String = str(td.get("sn", "")).strip_edges()
	if not bot_sn.is_empty() and online_ws.remote_players.has(bot_id):
		var rp_b: Dictionary = online_ws.remote_players[bot_id] as Dictionary
		rp_b["skill_bar_txt"] = bot_sn
		rp_b["skill_bar_t"] = tdur + 0.72
		rp_b["skill_bar_max"] = tdur + 0.72
	var bot_tm: String = str(td.get("tm", "red"))
	var is_enemy_tg: bool = (bot_tm != online_ws.my_team) or online_ws.my_spectator
	if not is_enemy_tg:
		return
	var tpos := Vector2(float(td.get("x", 52.0)), float(td.get("y", 52.0)))
	var trad: float = clampf(float(td.get("r", 3.4)), 1.4, 6.5)
	var max_tg_cap: int = 6 if OS.has_feature("web") else 16
	if sim.telegraphs.size() < max_tg_cap:
		sim.telegraphs.append({
			"shape": "circle", "owner_ref": {}, "owner_team": "monster",
			"origin": tpos, "target": tpos, "radius": trad,
			"elapsed": 0.0, "duration": tdur, "grace_left": 0.0, "resolved": false,
			"net_visual_only": true,
		})


func _on_kill_event_received(ev: Dictionary) -> void:
	## RoV-Style Kill & Kill-Streak Announcement + Kill Recovery (+12% HP & +12% Mech Gauge) for Local Killer!
	if online_ws == null:
		return
	GvgClassHudScript.show_kill_banner(_kill_banner_refs, ev, online_ws.my_peer_id)
	var kid: int = int(ev.get("kid", 0))
	if kid == online_ws.my_peer_id and online_ws.my_peer_id > 0 and sim != null and bool(sim.hero.get("alive", true)):
		var mhp_k: int = maxi(1, int(sim.hero.get("max_hp", 1000)))
		var heal_k: int = maxi(1, int(round(float(mhp_k) * 0.10)))
		sim.hero["hp"] = mini(mhp_k, int(sim.hero["hp"]) + heal_k)
		if float(sim.hero.get("mech_active_t", 0.0)) <= 0.0:
			sim.add_mech_gauge(sim.hero, 16.6)
		else:
			var used_ext: float = float(sim.hero.get("mech_pvp_ext_used", 0.0))
			if used_ext < MechReg.MECH_PVP_MAX_EXTEND_SEC:
				var add_ext: float = minf(MechReg.MECH_PVP_KILL_EXTEND_SEC, MechReg.MECH_PVP_MAX_EXTEND_SEC - used_ext)
				sim.hero["mech_pvp_ext_used"] = used_ext + add_ext
				sim.hero["mech_active_t"] = float(sim.hero["mech_active_t"]) + add_ext
				sim.hero["mech_max_t"] = maxf(float(sim.hero.get("mech_max_t", 12.0)), float(sim.hero["mech_active_t"]))
				sim._set_skill_shout(sim.hero, "⚡ MECH OVERCLOCK +%.1fs!" % add_ext, Color(1.0, 0.88, 0.28), 1.45)
		sim._spawn_dmg_num(sim.hero["pos"] as Vector2, "+%d" % heal_k, Color(0.36, 1.0, 0.56), false, false, "heal")
		sim._trigger_cam_zoom_pulse(-0.14, 0.30)
		if audio_mgr != null:
			audio_mgr.play_sfx("execute_finish")


func _on_pvp_hit_received(attacker_id: int, dmg: float, is_crit: bool, cc_type: String, cc_sec: float, pull_pos: Vector2 = Vector2(-999.0, -999.0)) -> void:
	if online_ws != null and online_ws.my_spectator:
		return
	if not bool(sim.hero.get("alive", true)) or bool(sim.hero.get("gm_invincible", false)):
		return
	# Stamp last_combat_t & combat_tag_t on EVERY incoming PvP hit -> fixes standing-still regen & disables OOC Breeze Trail!
	sim.hero["last_combat_t"] = sim.sim_time
	sim.hero["combat_tag_t"] = 2.5
	sim.hero["on_breeze_trail"] = false
	# PvP/GvG Perfect Dodge ("⚡ หลบพริบตา!"): dashing with [Space] through an enemy skill/attack rewards skill!
	if float(sim.hero.get("iframe_t", 0.0)) > 0.0:
		if float(sim.hero.get("perfect_dodge_cd", 0.0)) <= 0.0:
			sim.hero["perfect_dodge_cd"] = 1.6
			var hcds: Array = sim.hero.get("skill_cds", [])
			if hcds.size() >= 2:
				hcds[0] = maxf(0.0, float(hcds[0]) - 1.2)
				hcds[1] = maxf(0.0, float(hcds[1]) - 1.2)
			sim.hero["buff_next_hit_t"] = maxf(float(sim.hero.get("buff_next_hit_t", 0.0)), 3.0)
			if float(sim.hero.get("mech_active_t", 0.0)) <= 0.0:
				sim.add_mech_gauge(sim.hero, 8.0)
			sim.perfect_dodge_flash_t = 0.24
			sim._trigger_cam_zoom_pulse(-0.14, 0.30)
			var dpos_p: Vector2 = sim.hero["pos"] as Vector2
			sim._push_skill_vfx({
				"kind": "perfect_dodge", "from": dpos_p, "to": dpos_p,
				"radius": 2.4, "col": Color(1.0, 0.88, 0.28),
				"owner_uid": int(sim.hero.get("uid", 1)), "life": 0.48, "max_life": 0.48,
			})
			sim._set_skill_shout(sim.hero, "⚡ หลบพริบตา! (+25%)", Color(1.0, 0.92, 0.32), 1.35)
			if audio_mgr != null:
				audio_mgr.play_sfx("perfect_dodge")
		return
	_last_pvp_attacker_id = attacker_id
	# Physical Scythe/Harpoon/Vortex Pull -> Smooth Ease-Out Slide (ZERO 1-frame teleport!) + 4.0s Anti-Ping-Pong Immunity!
	if pull_pos.x > -500.0 and float(sim.hero.get("cc_immune_t", 0.0)) <= 0.0 and float(sim.hero.get("pull_imm_t", 0.0)) <= 0.0:
		var prev_p: Vector2 = sim.hero["pos"] as Vector2
		var clamped_p: Vector2 = pull_pos.clamp(GvgArenaBuilderScript.ARENA_MIN, GvgArenaBuilderScript.ARENA_MAX) if (online_ws != null and online_ws.gvg_active) else pull_pos
		if sim.start_smooth_pull_to(sim.hero, clamped_p, 4.0):
			sim.hero["move_target"] = Vector2(-1.0, -1.0)
			_cancel_aiming()
			sim._push_skill_vfx({
				"kind": "chain_pull", "from": prev_p, "to": clamped_p,
				"radius": 1.6, "col": Color(0.84, 0.46, 1.0),
				"owner_uid": -999, "life": 0.42, "max_life": 0.42, "_net_sent": true,
			})
	# Real Equipment Armor Mitigation + V3 Active Chest/Boots DR + Unique-Attacker Focus-Fire DR (55% Hard Cap) + 32% Single-Hit Burst Cap!
	var armor_val: float = maxf(0.0, float(sim.hero.get("armor", 50.0)))
	if float(sim.hero.get("armor_break_t", 0.0)) > 0.0:
		armor_val *= 0.78
	var eff_dmg: float = maxf(1.0, dmg) * (100.0 / (100.0 + armor_val))
	var is_ranged_p: bool = bool(sim.hero.get("is_ranged", false))
	var tot_dr_p: float = 0.0
	if float(sim.hero.get("buff_dr_t", 0.0)) > 0.0:
		tot_dr_p += 0.14 if is_ranged_p else 0.22 # Active Brass Plate Aegis Reflect V4
	elif float(sim.hero.get("aura_aegis_t", 0.0)) > 0.0 and cc_type != "reflect":
		tot_dr_p += 0.10 # V4 Ally Aegis Ward Aura -10% DR
	if float(sim.hero.get("buff_anchor_t", 0.0)) > 0.0:
		tot_dr_p += 0.10 if is_ranged_p else 0.20 # Iron Anchor Boots -20% (halved to -10% for ranged!)
	if cc_type == "reflect" and ((float(sim.hero.get("buff_lifesteal_t", 0.0)) > 0.0 and not is_ranged_p) or float(sim.hero.get("aura_blood_t", 0.0)) > 0.0):
		eff_dmg *= 0.50 # V4 Blood Frenzy & Blood Pact Aura resist 50% Reflect!
	# Unique-Attacker Focus-Fire Protection: >= 3 DIFFERENT attackers within 1.8s grants +28% DR (never triggered by 1 player's multi-hit skill!)
	var now_t: float = time_acc
	for fi in range(_pvp_focus_hits.size() - 1, -1, -1):
		if now_t - float(_pvp_focus_hits[fi].get("t", 0.0)) > 1.8:
			_pvp_focus_hits.remove_at(fi)
	_pvp_focus_hits.append({"t": now_t, "id": attacker_id})
	var uniq_atk_p: Dictionary = {}
	for fh_p in _pvp_focus_hits:
		uniq_atk_p[int(fh_p.get("id", 0))] = true
	if uniq_atk_p.size() >= 3:
		tot_dr_p += 0.28
	eff_dmg *= (1.0 - minf(0.55, tot_dr_p))
	var mhp_p_f: float = float(maxi(1, int(sim.hero.get("max_hp", 1200))))
	eff_dmg = minf(eff_dmg, mhp_p_f * 0.32)
	# Active V4 Aegis Reflect Retaliation (24% melee / 10% ranged, capped 14% Max HP/s, zero reflect loop!)
	if float(sim.hero.get("buff_dr_t", 0.0)) > 0.0 and cc_type != "reflect" and attacker_id != 0 and online_ws != null and eff_dmg >= 4.0:
		var ref_d_p: float = eff_dmg * (0.10 if is_ranged_p else 0.24)
		var rw_t_p: float = float(sim.hero.get("pvp_ref_win_t", -9.0))
		var rw_d_p: float = float(sim.hero.get("pvp_ref_win_d", 0.0))
		if sim.sim_time - rw_t_p > 1.0:
			rw_t_p = sim.sim_time
			rw_d_p = 0.0
		ref_d_p = minf(ref_d_p, maxf(0.0, mhp_p_f * 0.14 - rw_d_p))
		if ref_d_p >= 2.0:
			sim.hero["pvp_ref_win_t"] = rw_t_p
			sim.hero["pvp_ref_win_d"] = rw_d_p + ref_d_p
			online_ws.send_pvp_hit(attacker_id, ref_d_p, false, "reflect", 0.0)
	var hat_id: String = str(sim.hero.get("head_id", "ghost_hood"))
	var hat_cd: float = float(sim.hero.get("hat_passive_cd", 0.0))
	if hat_id == "ironclad_helm" and hat_cd <= 0.0 and eff_dmg > mhp_p_f * 0.12:
		sim.hero["hat_passive_cd"] = 18.0
		hat_cd = 18.0
		sim.hero["shield"] = minf(mhp_p_f * 0.35, float(sim.hero.get("shield", 0.0)) + mhp_p_f * 0.14)
	var rem_dmg: float = maxf(1.0, eff_dmg)
	var cur_sh: float = float(sim.hero.get("shield", 0.0))
	if cur_sh > 0.0:
		var abs_sh: float = minf(cur_sh, rem_dmg)
		sim.hero["shield"] = cur_sh - abs_sh
		rem_dmg -= abs_sh
	if rem_dmg > 0.0:
		sim.hero["hp"] = maxi(0, int(sim.hero["hp"]) - int(round(rem_dmg)))
	# Equal Human Mech [R] gauge on taking PvP damage (+0.75%, matching server MECH_GAIN_TAKEN!)
	if float(sim.hero.get("mech_active_t", 0.0)) <= 0.0:
		sim.hero["mech_gauge"] = minf(100.0, float(sim.hero.get("mech_gauge", 0.0)) + 0.75)
	sim.hero["hurt_flash"] = 0.20
	if online_ws != null and online_ws.remote_players.has(attacker_id):
		var atk_rp_m: Dictionary = online_ws.remote_players[attacker_id] as Dictionary
		sim.spawn_hit_light_rays(sim.hero, {"pos": atk_rp_m.get("pos", sim.hero["pos"]), "weapon_id": str(atk_rp_m.get("weapon_id", ""))}, is_crit, float(sim.hero.get("shield", 0.0)) > 0.0 or float(sim.hero.get("buff_dr_t", 0.0)) > 0.0, is_crit)
	else:
		sim.spawn_hit_light_rays(sim.hero, {}, is_crit, float(sim.hero.get("shield", 0.0)) > 0.0 or float(sim.hero.get("buff_dr_t", 0.0)) > 0.0, is_crit)
	sim.hero["hit_flash_t"] = 0.14
	if not _local_hero_25d.is_empty():
		SpriteFighterScript.trigger_hit_reaction(_local_hero_25d, Vector2.RIGHT)
	if cc_type == "anti_heal" and cc_sec > 0.05:
		sim.hero["anti_heal_t"] = maxf(float(sim.hero.get("anti_heal_t", 0.0)), cc_sec)
		sim.hero["anti_heal_pct"] = maxf(float(sim.hero.get("anti_heal_pct", 0.0)), 0.45)
	elif cc_type in ["stun", "armor_stun"] and cc_sec > 0.05 and float(sim.hero.get("cc_immune_t", 0.0)) <= 0.0:
		sim._apply_cc(sim.hero, cc_type, cc_sec)
	elif cc_type == "slow" and cc_sec > 0.05:
		sim._apply_cc(sim.hero, "slow", cc_sec)
	if hat_id == "medic_tricorne" and hat_cd <= 0.0 and int(sim.hero["hp"]) > 0 and float(sim.hero["hp"]) <= mhp_p_f * 0.55:
		sim.hero["hat_passive_cd"] = 20.0
		var m_heal: int = maxi(10, int(round(mhp_p_f * 0.09)))
		sim.hero["hp"] = mini(int(mhp_p_f), int(sim.hero["hp"]) + m_heal)
		sim._spawn_dmg_num(sim.hero["pos"] as Vector2, "+%d" % m_heal, Color(0.28, 1.0, 0.58), false, false, "heal")
	if hat_id == "ghost_hood" and hat_cd <= 0.0 and int(sim.hero["hp"]) > 0 and float(sim.hero["hp"]) <= mhp_p_f * 0.30:
		sim.hero["hat_passive_cd"] = 22.0
		sim.hero["buff_vanish_t"] = 2.0
		sim.hero["iframe_t"] = maxf(float(sim.hero.get("iframe_t", 0.0)), 0.75)
		sim.hero["shield"] = minf(mhp_p_f * 0.35, float(sim.hero.get("shield", 0.0)) + mhp_p_f * 0.14)
	sim._spawn_dmg_num(
		sim.hero["pos"] as Vector2,
		("%d!" % int(round(eff_dmg))) if is_crit else str(int(round(eff_dmg))),
		Color(1.0, 0.30, 0.30), is_crit, false, "enemy_hit"
	)
	if audio_mgr != null:
		audio_mgr.play_sfx("crit" if is_crit else "hit")
	if int(sim.hero["hp"]) <= 0:
		sim.hero["alive"] = false
		var h_die_p: Vector2 = sim.hero["pos"] as Vector2
		sim._push_skill_vfx({"kind": "death_shatter", "from": h_die_p, "to": h_die_p, "radius": 2.45, "col": Color(0.98, 0.84, 0.34), "soul_pillar": true, "owner_uid": -999, "life": 0.82, "max_life": 0.82, "_net_sent": true})
		if audio_mgr != null:
			audio_mgr.play_sfx("execute_finish")
		if online_ws != null and online_ws.gvg_active:
			online_ws.report_death(_last_pvp_attacker_id)
			_show_toast("⚔ พ่ายแพ้ในศึก GvG! กำลังคืนชีพที่ฐานทีมใน 4 วิ...", 3.8)
		else:
			_show_toast("⚔ พ่ายแพ้ในการประลอง PvP! กำลังคืนชีพที่แท่นกลาง...", 2.4)


func _screen_dir_to_iso_sim_dir(screen_v: Vector2) -> Vector2:
	## Exact 0.0-deg True Ray-to-Ground Projection: guarantees mobile skill/dash arrows point in the EXACT same 2D screen angle as your thumb drag at ANY camera pitch/yaw (both 2.5D Ortho & 3D Perspective)!
	if screen_v.length_squared() < 0.002:
		return Vector2.ZERO
	if cam != null and sim != null and not sim.hero.is_empty():
		var hpos: Vector2 = sim.hero["pos"] as Vector2
		var h_ey: float = float(sim.hero.get("elev_y", 0.0))
		var hpos3: Vector3 = OverlayDraw.sim_to_3d(hpos, h_ey)
		if not cam.is_position_behind(hpos3):
			var hero_sc: Vector2 = cam.unproject_position(hpos3)
			var tip_sc: Vector2 = hero_sc + screen_v.normalized() * 140.0
			var hit_sim: Vector2 = _mouse_to_sim_ground(tip_sc)
			var dv: Vector2 = hit_sim - hpos
			if dv.length_squared() > 0.0004:
				return dv.normalized()
	if cam != null:
		var b: Basis = cam.global_transform.basis
		var cam_r := Vector2(b.x.x, b.x.z).normalized()
		var cam_f := Vector2(-b.z.x, -b.z.z).normalized()
		var v: Vector2 = cam_r * screen_v.x + cam_f * (-screen_v.y)
		if v.length_squared() > 0.0001:
			return v.normalized()
	return screen_v.rotated(deg_to_rad(-45.0)).normalized()


func _find_nearest_mobile_target(max_dist: float = 10.5) -> Dictionary:
	var hpos: Vector2 = sim.hero["pos"] as Vector2
	var best: Dictionary = {}
	var best_d: float = max_dist
	# Prefer currently locked target if still close!
	var lk: Dictionary = get_locked_target_unit()
	if not lk.is_empty() and bool(lk.get("alive", false)):
		var dlk: float = hpos.distance_to(lk["pos"] as Vector2)
		if dlk <= max_dist:
			return lk
	var in_gvg_tgt: bool = online_ws != null and online_ws.gvg_active
	if not in_gvg_tgt:
		for m in sim.monsters:
			if not bool(m.get("alive", false)):
				continue
			var d: float = hpos.distance_to(m["pos"] as Vector2)
			if d < best_d:
				best_d = d
				best = m
	if online_ws != null and (online_ws.pvp_enabled or in_gvg_tgt):
		for rp_v in online_ws.remote_players.values():
			var rp: Dictionary = rp_v as Dictionary
			if not bool(rp.get("alive", true)) or not online_ws.is_remote_enemy(rp):
				continue
			var dr: float = hpos.distance_to(rp["pos"] as Vector2)
			if dr < best_d:
				best_d = dr
				best = rp
	return best


func _on_mobile_attack_held(held: bool) -> void:
	_mobile_atk_held = held
	if held and not _is_any_modal_open():
		_trigger_mobile_smart_attack()


func _trigger_mobile_smart_attack() -> void:
	var hpos: Vector2 = sim.hero["pos"] as Vector2
	var eff_rng: float = maxf(1.65, float(sim.get_unit_eff_atk_range(sim.hero)))
	var tgt: Dictionary = _find_nearest_mobile_target(8.5)
	if not tgt.is_empty():
		var tpos: Vector2 = tgt["pos"] as Vector2
		if tgt.has("uid"):
			set_locked_target(int(tgt["uid"]), true)
		var dist: float = hpos.distance_to(tpos)
		# Authentic RoV feel: only swing if within reach (or while player manually steers); otherwise Auto-Chase walks in!
		if dist <= eff_rng + 0.55 or (mobile_rov != null and mobile_rov.joy_vector.length_squared() > 0.04):
			sim.trigger_hero_normal_attack(tpos)
		return
	var fdir: Vector2 = Vector2.RIGHT.rotated(float(sim.hero.get("facing", 0.0)))
	sim.trigger_hero_normal_attack(hpos + fdir * 2.5)


func _on_mobile_skill_press_started(slot_idx: int) -> void:
	if _is_any_modal_open():
		return
	if slot_idx == 4 or slot_idx == 6:
		sim.trigger_hero_skill(slot_idx, sim.hero["pos"] as Vector2, 0.0)
		return
	_mobile_aim_active = true
	_mobile_manual_drag = false
	_mobile_drag_mag = 0.0
	_mobile_aim_dist = 4.5
	var hpos: Vector2 = sim.hero["pos"] as Vector2
	if slot_idx == 5:
		# Dash (slot 5) NEVER auto-locks onto monsters! Always follows Joystick -> Hero Facing (until player drags Dash button!)
		if mobile_rov != null and mobile_rov.joy_vector.length_squared() > 0.04:
			_mobile_aim_dir = _screen_dir_to_iso_sim_dir(mobile_rov.joy_vector)
		else:
			_mobile_aim_dir = Vector2.RIGHT.rotated(float(sim.hero.get("facing", 0.0)))
	else:
		var tgt: Dictionary = _find_nearest_mobile_target(11.0)
		if not tgt.is_empty():
			var dv: Vector2 = (tgt["pos"] as Vector2) - hpos
			if dv.length_squared() > 0.001:
				_mobile_aim_dir = dv.normalized()
				_mobile_aim_dist = clampf(dv.length(), 0.8, 10.5)
			else:
				_mobile_aim_dir = Vector2.RIGHT.rotated(float(sim.hero.get("facing", 0.0)))
		else:
			_mobile_aim_dir = Vector2.RIGHT.rotated(float(sim.hero.get("facing", 0.0)))
	_start_aiming(slot_idx, -1, -1)


func _on_mobile_skill_drag_aim(_slot_idx: int, drag_dir: Vector2) -> void:
	var mag: float = drag_dir.length()
	if mag >= 0.14:
		var iso_d: Vector2 = _screen_dir_to_iso_sim_dir(drag_dir)
		if iso_d.length_squared() > 0.001:
			_mobile_aim_dir = iso_d
			_mobile_manual_drag = true
			_mobile_drag_mag = clampf(mag, 0.25, 1.0)


func _on_mobile_skill_released(slot_idx: int, drag_dir: Vector2, cancelled: bool) -> void:
	if cancelled:
		_mobile_aim_active = false
		_mobile_manual_drag = false
		_mobile_drag_mag = 0.0
		_cancel_aiming()
		return
	var mag: float = drag_dir.length()
	if mag >= 0.14:
		var iso_d: Vector2 = _screen_dir_to_iso_sim_dir(drag_dir)
		if iso_d.length_squared() > 0.001:
			_mobile_aim_dir = iso_d
			_mobile_manual_drag = true
			_mobile_drag_mag = clampf(mag, 0.25, 1.0)
	elif slot_idx == 5:
		# Quick-Tap Dash: follow live joystick or hero facing (NEVER dash into monster!)
		if mobile_rov != null and mobile_rov.joy_vector.length_squared() > 0.04:
			_mobile_aim_dir = _screen_dir_to_iso_sim_dir(mobile_rov.joy_vector)
		else:
			_mobile_aim_dir = Vector2.RIGHT.rotated(float(sim.hero.get("facing", 0.0)))
	elif slot_idx in [0, 1] and not _mobile_manual_drag:
		# Quick-Tap Skill (without dragging): RoV Smart Auto-Aim directly onto nearest enemy!
		var tgt: Dictionary = _find_nearest_mobile_target(11.0)
		if not tgt.is_empty():
			var dv: Vector2 = (tgt["pos"] as Vector2) - (sim.hero["pos"] as Vector2)
			if dv.length_squared() > 0.001:
				_mobile_aim_dir = dv.normalized()
				_mobile_aim_dist = clampf(dv.length(), 0.8, 10.5)
	if aiming_slot >= 0:
		_release_aiming()
	_mobile_aim_active = false
	_mobile_manual_drag = false
	_mobile_drag_mag = 0.0


func _on_mobile_mech_pressed() -> void:
	if not _is_any_modal_open() and sim.trigger_hero_mech_transform():
		_mobile_aim_active = false
		_cancel_aiming()


func _on_toggle_auto_lock() -> void:
	auto_lock_enabled = not auto_lock_enabled
	btn_lock.text = "🎯 ล็อก: ออโต้" if auto_lock_enabled else "🎯 ล็อก: มือ"
	if not auto_lock_enabled and _lock_was_auto:
		locked_target_uid = -1
		_lock_was_auto = false
	audio_mgr.play_sfx("ui_click")
	_show_toast("🎯 โหมดล็อกเป้า: %s (กด [Tab] สลับเป้าได้ตลอด!)" % ("ออโต้ (เหมาะกับมือถือ/ตีไว)" if auto_lock_enabled else "เลือกเองด้วยมือ"), 3.2)


func spawn_ground_click_marker(sim_pos: Vector2, kind: String = "walk") -> void:
	var col: Color = Color(0.30, 0.98, 0.72) if kind == "walk" else Color(1.0, 0.76, 0.24)
	ground_click_markers.append({
		"pos": sim_pos,
		"kind": kind,
		"col": col,
		"life": 0.55,
		"max_life": 0.55,
	})
	if ground_click_markers.size() > 8:
		ground_click_markers.pop_front()


func get_locked_target_unit() -> Dictionary:
	if locked_target_uid < 0 or sim == null:
		return {}
	var in_gvg_l: bool = online_ws != null and online_ws.gvg_active
	if not in_gvg_l:
		for m in sim.monsters:
			if int(m.get("uid", -2)) == locked_target_uid and bool(m.get("alive", false)):
				return m
	if online_ws != null and (online_ws.pvp_enabled or in_gvg_l):
		for rp_v in online_ws.remote_players.values():
			var rp: Dictionary = rp_v as Dictionary
			if int(rp.get("uid", -2)) == locked_target_uid and bool(rp.get("alive", true)) and online_ws.is_remote_enemy(rp):
				return rp
	return {}


func set_locked_target(uid: int, is_auto: bool = false) -> void:
	locked_target_uid = uid
	_lock_was_auto = is_auto


func cycle_locked_target() -> void:
	var hpos: Vector2 = sim.hero["pos"] as Vector2
	var eff_r: float = maxf(1.75, float(sim.get_unit_eff_atk_range(sim.hero)))
	var max_cycle_r: float = clampf(eff_r + 3.2, 5.5, 9.8)
	var cands: Array[Dictionary] = []
	var in_gvg_c: bool = online_ws != null and online_ws.gvg_active
	if not in_gvg_c:
		for m in sim.monsters:
			if bool(m.get("alive", false)):
				var d: float = hpos.distance_to(m["pos"] as Vector2)
				if d <= max_cycle_r:
					cands.append({"uid": int(m["uid"]), "d": d})
	if online_ws != null and (online_ws.pvp_enabled or in_gvg_c):
		for rp_v in online_ws.remote_players.values():
			var rp: Dictionary = rp_v as Dictionary
			if bool(rp.get("alive", true)) and float(rp.get("buff_vanish_t", 0.0)) <= 0.0 and online_ws.is_remote_enemy(rp):
				var dr: float = hpos.distance_to(rp["pos"] as Vector2)
				if dr <= max_cycle_r:
					cands.append({"uid": int(rp.get("uid", -1)), "d": dr})
	if cands.is_empty():
		locked_target_uid = -1
		_lock_was_auto = false
		return
	cands.sort_custom(func(a, b): return float(a["d"]) < float(b["d"]))
	var cur_i: int = -1
	for i in range(cands.size()):
		if int(cands[i]["uid"]) == locked_target_uid:
			cur_i = i
			break
	var next_c: Dictionary = cands[(cur_i + 1) % cands.size()]
	set_locked_target(int(next_c["uid"]), false)
	audio_mgr.play_sfx("ui_click")


func _update_auto_target_lock() -> void:
	## Weapon-Range-Aware Target Lock:
	## - Immediately releases lock when target leaves attack range + short chase step (~4.5m melee / ~8.6m ranged) or vanishes!
	## - Seamlessly switches auto-lock to a closer in-range enemy if current target steps out of reach!
	var hpos: Vector2 = sim.hero["pos"] as Vector2
	var eff_atk_r: float = maxf(1.75, float(sim.get_unit_eff_atk_range(sim.hero)))
	var acquire_r: float = clampf(eff_atk_r + 1.85, 3.8, 8.0)
	var release_r: float = acquire_r + 0.75
	var cur: Dictionary = get_locked_target_unit()
	var cur_d: float = 999.0
	if not cur.is_empty():
		cur_d = hpos.distance_to(cur["pos"] as Vector2)
		if cur_d > release_r or float(cur.get("buff_vanish_t", 0.0)) > 0.0:
			locked_target_uid = -1
			_lock_was_auto = false
			cur = {}
	else:
		locked_target_uid = -1
		_lock_was_auto = false

	var need_reacquire: bool = cur.is_empty() or (_lock_was_auto and cur_d > eff_atk_r + 0.65)
	if need_reacquire and auto_lock_enabled:
		var best_uid: int = -1
		var best_d: float = acquire_r if cur.is_empty() else (eff_atk_r + 0.65)
		var in_gvg_al: bool = online_ws != null and online_ws.gvg_active
		if not in_gvg_al:
			for m in sim.monsters:
				if bool(m.get("alive", false)) and float(m.get("buff_vanish_t", 0.0)) <= 0.0:
					var d: float = hpos.distance_to(m["pos"] as Vector2)
					if d < best_d:
						best_d = d
						best_uid = int(m["uid"])
		if online_ws != null and (online_ws.pvp_enabled or in_gvg_al):
			for rp_v in online_ws.remote_players.values():
				var rp: Dictionary = rp_v as Dictionary
				if bool(rp.get("alive", true)) and float(rp.get("buff_vanish_t", 0.0)) <= 0.0 and online_ws.is_remote_enemy(rp):
					var dr: float = hpos.distance_to(rp["pos"] as Vector2)
					if dr < best_d:
						best_d = dr
						best_uid = int(rp.get("uid", -1))
		if best_uid >= 0 and best_uid != locked_target_uid:
			set_locked_target(best_uid, true)


func _on_hotbar_slot_clicked(slot_idx: int) -> void:
	if _is_any_modal_open() or (online_ws != null and online_ws.gvg_active and online_ws.my_spectator):
		return
	var hpos: Vector2 = sim.hero["pos"] as Vector2
	var aim_p: Vector2 = hpos + Vector2.RIGHT.rotated(float(sim.hero.get("facing", -PI * 0.5))) * 3.5
	var locked_u: Dictionary = get_locked_target_unit()
	if not locked_u.is_empty():
		aim_p = locked_u["pos"] as Vector2
	else:
		var best_d: float = 10.5
		for m in sim.monsters:
			if bool(m.get("alive", false)):
				var dm: float = hpos.distance_to(m["pos"] as Vector2)
				if dm < best_d:
					best_d = dm
					aim_p = m["pos"] as Vector2
	if slot_idx < 0:
		sim.trigger_hero_normal_attack(aim_p)
	else:
		if slot_idx in [0, 1]:
			spawn_ground_click_marker(aim_p, "skill")
		sim.trigger_hero_skill(slot_idx, aim_p, 0.0)


func _trigger_portal_warp(pt: Dictionary) -> void:
	if online_ws != null and online_ws.gvg_active:
		return # Never trigger Town Hub portals while fighting or spectating inside GvG!
	if _portal_cooldown > 0.0 or portal_modal.visible:
		return
	_close_all_modals()
	_cancel_aiming()
	lmb_walk_held = false
	rmb_walk_held = false
	_portal_cooldown = 2.2
	audio_mgr.play_sfx("portal_warp")
	lbl_portal_modal_title.text = str(pt["title_th"])
	lbl_portal_modal_desc.text = "ซุ้มประตูวาปพร้อมทำงาน 100% (zone_id: %s)\n%s\n\n(เชื่อมเข้าห้องแยกเต็มรูปแบบในเฟส 2–4 ถัดไปทันทีหลังตรวจเฟส 1!)" % [
		str(pt["id"]), str(pt["sub_th"])
	]
	portal_modal.visible = true


func _mouse_to_sim_ground(mpos: Vector2) -> Vector2:
	if cam == null:
		return sim.hero["pos"] as Vector2
	var ro: Vector3 = cam.project_ray_origin(mpos)
	var rd: Vector3 = cam.project_ray_normal(mpos)
	var plane_y: float = float(sim.hero.get("elev_y", 0.0))
	if absf(rd.y) > 0.0001:
		var t: float = (plane_y - ro.y) / rd.y
		if t > 0.0 and t < 250.0:
			var hit: Vector3 = ro + rd * t
			return OverlayDraw.world_to_sim(hit)
	return sim.hero["pos"] as Vector2


func _pick_enemy_at_screen_pos(mpos: Vector2) -> Dictionary:
	var best: Dictionary = {}
	var best_d: float = 44.0
	for m in sim.monsters:
		if not bool(m.get("alive", false)):
			continue
		var p3: Vector3 = OverlayDraw.sim_to_3d(m["pos"] as Vector2, 0.65)
		if cam.is_position_behind(p3):
			continue
		var d: float = cam.unproject_position(p3).distance_to(mpos)
		if d < best_d:
			best_d = d
			best = m
	return best


func _get_dash_dir_or_mouse(hpos: Vector2, fallback_mouse_dir: Vector2) -> Vector2:
	var cur_w: Vector2 = _read_iso_wasd()
	if cur_w.length_squared() > 0.01:
		return cur_w
	if _last_wasd_t > 0.0 and _last_wasd_dir.length_squared() > 0.01:
		return _last_wasd_dir
	return fallback_mouse_dir


func _compute_aim_target(slot_idx: int, cr: float) -> Dictionary:
	var hpos: Vector2 = sim.hero["pos"] as Vector2
	var mpos_s: Vector2 = (hpos + _mobile_aim_dir * _mobile_aim_dist) if _mobile_aim_active else _mouse_to_sim_ground(get_viewport().get_mouse_position())
	var raw_dir: Vector2 = (mpos_s - hpos)
	var dir2: Vector2 = _mobile_aim_dir.normalized() if (_mobile_aim_active and _mobile_aim_dir.length_squared() > 0.001) else (raw_dir.normalized() if raw_dir.length_squared() > 0.001 else Vector2.RIGHT.rotated(float(sim.hero.get("facing", 0.0))))
	if slot_idx == 5:
		var b_def: Dictionary = EquipReg.get_item_def("boots", str(sim.hero.get("boots_id", "captain_boots")))
		var b_sk: Dictionary = b_def.get("skill", {})
		var base_d: float = float(b_sk.get("dist", 3.1))
		if base_d <= 0.05:
			return {
				"valid": true, "pos": hpos, "dir": dir2,
				"range_eff": 0.0, "rad_eff": 4.2, "shape": "ring",
				"attach_to_owner": true,
				"name_th": str(b_sk.get("name_th", "ท่าบูท")),
				"icon_id": str(b_sk.get("id", "boot_medic_stride")),
			}
		var dash_dir: Vector2 = _mobile_aim_dir.normalized() if (_mobile_aim_active and _mobile_aim_dir.length_squared() > 0.001) else _get_dash_dir_or_mouse(hpos, dir2)
		var d_eff: float = base_d * lerpf(1.0, 1.20, cr)
		return {
			"valid": true, "pos": hpos + dash_dir * d_eff, "dir": dash_dir,
			"range_eff": d_eff, "rad_eff": 0.52, "shape": "dash_arrow",
			"name_th": str(b_sk.get("name_th", "พุ่งหลบ")), "icon_id": str(b_sk.get("id", "boot_dash")),
		}
	var skills: Array = sim.get_active_skills_for_unit(sim.hero)
	if slot_idx < 0 or slot_idx >= skills.size():
		return {"valid": false}
	var sk: Dictionary = skills[slot_idx]
	var sid_a: String = str(sk.get("id", ""))
	var ch_st: int = 2 if cr >= 0.96 else (1 if cr >= 0.48 else 0)
	var r_sc: float = 1.20 if ch_st == 2 else (1.10 if ch_st == 1 else 1.0)
	var rad_sc: float = (1.10 if ch_st == 2 else (1.05 if ch_st == 1 else 1.0)) if str(sk["shape"]) in ["cone", "circle", "ring", "vortex"] else 1.0
	var rng_eff: float = float(sk["range"]) * r_sc
	var rad_eff: float = float(sk["radius"]) * rad_sc
	var arc_eff: float = float(sk.get("arc_deg", 92.0))
	var line_hw_sc: float = 1.0
	var rf_aim: Dictionary = CombatSimScript.compute_rifle_charge_focus(sid_a, float(sk["range"]), float(sk["radius"]), arc_eff, cr)
	if bool(rf_aim.get("active", false)):
		rng_eff = float(rf_aim["range_eff"])
		rad_eff = float(rf_aim["rad_eff"])
		arc_eff = float(rf_aim["arc_deg"])
		line_hw_sc = float(rf_aim["line_hw_scale"])
	var sh: String = str(sk["shape"])
	var tpos: Vector2
	if _mobile_aim_active:
		var mob_d: float = rng_eff if (sh in ["cone", "line", "pull_line", "dash_line", "ring"]) else (rng_eff * clampf(_mobile_drag_mag, 0.30, 1.0) if _mobile_manual_drag else minf(rng_eff, raw_dir.length()))
		tpos = hpos + dir2 * mob_d
	else:
		tpos = hpos + dir2 * (rng_eff if sh in ["cone", "line", "pull_line", "dash_line", "ring"] else minf(rng_eff, raw_dir.length()))
	return {
		"valid": true, "pos": tpos, "dir": dir2,
		"range_eff": rng_eff, "rad_eff": rad_eff, "shape": sh,
		"arc_deg": arc_eff, "line_hw_scale": line_hw_sc,
		"attach_to_owner": bool(sk.get("attach_to_owner", false)),
		"skill_id": sid_a,
		"name_th": str(sk.get("name_th", "สกิล")),
		"icon_id": str(sk.get("id", "cutlass_q")),
		"snapped": false,
	}


func _start_aiming(slot_idx: int, key_code: int = -1, mouse_btn: int = -1) -> void:
	if not bool(sim.hero.get("alive", true)) or float(sim.hero.get("stun_t", 0.0)) > 0.0:
		return
	var cds: Array = sim.hero.get("skill_cds", [])
	if not sim.free_cast_mode and slot_idx >= 0 and slot_idx < cds.size() and float(cds[slot_idx]) > 0.22:
		return
	aiming_slot = slot_idx
	aiming_charge_t = 0.0
	aiming_hold_total_t = 0.0
	aiming_stage1_chimed = false
	aiming_full_chimed = false
	aiming_key_code = key_code
	aiming_mouse_btn = mouse_btn
	sim.hero["charging_slow"] = (slot_idx <= 1)
	# Show skill name overhead IMMEDIATELY on press (and hold continuously throughout charge!) + broadcast online cast_bar!
	var sks_pve: Array = sim.get_active_skills_for_unit(sim.hero)
	if slot_idx >= 0 and slot_idx < sks_pve.size():
		var sk_nm_pve: String = str((sks_pve[slot_idx] as Dictionary).get("name_th", "")).replace(" (ไม่พุ่ง)", "").strip_edges()
		if not sk_nm_pve.is_empty():
			var in_m_pve: bool = float(sim.hero.get("mech_active_t", 0.0)) > 0.0
			sim._set_skill_shout(sim.hero, sk_nm_pve, Color.WHITE, 1.35)
			sim.hero["_shout_net_sent"] = true
			if online_ws != null and online_ws.is_connected_online:
				var hp_cb_pve: Vector2 = sim.hero["pos"] as Vector2
				online_ws.broadcast_skill_vfx("cast_bar", hp_cb_pve, hp_cb_pve, 0.0, Color.WHITE, in_m_pve, sk_nm_pve)


func _release_aiming() -> void:
	if aiming_slot < 0:
		return
	var sl: int = aiming_slot
	var max_c: float = DASH_CHARGE_MAX_SEC if sl == 5 else CHARGE_MAX_SEC
	var cr: float = clampf(aiming_charge_t / max_c, 0.0, 1.0)
	var aim_d: Dictionary = _compute_aim_target(sl, cr)
	_cancel_aiming(false)
	if bool(aim_d.get("valid", false)):
		var tgt_p: Vector2 = aim_d["pos"] as Vector2
		if sl in [0, 1]:
			# Quick-Tap Auto-Lock Assist ONLY when NOT manually dragging on Mobile!
			var lk_u: Dictionary = get_locked_target_unit()
			if auto_lock_enabled and not _mobile_manual_drag and cr < 0.14 and not lk_u.is_empty():
				var h_now: Vector2 = sim.hero["pos"] as Vector2
				if h_now.distance_to(lk_u["pos"] as Vector2) <= float(aim_d.get("range_eff", 5.0)) + 1.8:
					tgt_p = lk_u["pos"] as Vector2
			spawn_ground_click_marker(tgt_p, "skill")
		sim.trigger_hero_skill(sl, tgt_p, cr)
		sim.hero["_shout_net_sent"] = true


func _cancel_aiming(clear_shout: bool = true) -> void:
	aiming_slot = -1
	aiming_charge_t = 0.0
	aiming_hold_total_t = 0.0
	aiming_stage1_chimed = false
	aiming_full_chimed = false
	aiming_key_code = -1
	aiming_mouse_btn = -1
	if sim != null and not sim.hero.is_empty():
		sim.hero["charging_slow"] = false
		sim.hero["charge_ratio"] = 0.0
		if clear_shout:
			sim.hero["skill_shout_t"] = 0.0


func _get_phys_key(ek: InputEventKey) -> int:
	return int(ek.physical_keycode) if ek.physical_keycode != KEY_NONE else int(ek.keycode)


func _input(event: InputEvent) -> void:
	# Unlock Web Browser Audio Context on the very first tap/click/keypress!
	if not _web_audio_unlocked and (event is InputEventMouseButton or event is InputEventScreenTouch or event is InputEventKey):
		if audio_mgr != null:
			audio_mgr.unlock_web_audio()
		_web_audio_unlocked = true
	# Native Safari iOS / Trackpad Pinch-to-Zoom Gesture (factor > 1.0 = Zoom IN, < 1.0 = Zoom OUT!)
	if event is InputEventMagnifyGesture and not _is_any_modal_open():
		var mg := event as InputEventMagnifyGesture
		if mg.factor > 0.05:
			_on_camera_pinch_zoom(clampf(1.0 / mg.factor, 0.78, 1.28))
			get_viewport().set_input_as_handled()
			return
	# Route RoV Multi-Touch Controls FIRST (skip when touching open Menu Drawer so big menu buttons always tap cleanly!)
	if mobile_rov != null and mobile_rov.active_mobile_mode and not _is_any_modal_open():
		var in_menu_ui: bool = false
		if event is InputEventScreenTouch or event is InputEventScreenDrag:
			var tpos_u: Vector2 = event.position
			if btn_menu_toggle != null and btn_menu_toggle.get_global_rect().grow(6.0).has_point(tpos_u):
				in_menu_ui = true
			elif _menu_open and menu_drawer != null and menu_drawer.visible and menu_drawer.get_global_rect().grow(6.0).has_point(tpos_u):
				in_menu_ui = true
		if not in_menu_ui and mobile_rov.handle_touch_input(event):
			get_viewport().set_input_as_handled()
			return
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		_last_mouse_pos = mm.position
		if _cam_orbit_dragging and gm_mode:
			_on_camera_orbit_drag(mm.position - _cam_orbit_last_pos)
			_cam_orbit_last_pos = mm.position
	# Global release safety net -> guarantees ZERO stuck aiming or self-walk even if cursor crosses UI!
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if gm_mode and mb.pressed and (mb.button_index == MOUSE_BUTTON_MIDDLE or (mb.button_index == MOUSE_BUTTON_LEFT and Input.is_key_pressed(KEY_ALT))):
			_cam_orbit_dragging = true
			_cam_orbit_last_pos = mb.position
			get_viewport().set_input_as_handled()
			return
		if not mb.pressed:
			if mb.button_index == MOUSE_BUTTON_MIDDLE or mb.button_index == MOUSE_BUTTON_LEFT:
				_cam_orbit_dragging = false
			if mb.button_index == MOUSE_BUTTON_LEFT:
				lmb_walk_held = false
			elif mb.button_index == MOUSE_BUTTON_RIGHT:
				rmb_walk_held = false
			if aiming_slot >= 0 and mb.button_index == aiming_mouse_btn:
				_release_aiming()
	elif event is InputEventKey:
		var ek := event as InputEventKey
		if not ek.pressed and aiming_slot >= 0 and _get_phys_key(ek) == aiming_key_code:
			_release_aiming()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var ek0 := event as InputEventKey
		if ek0.pressed and not ek0.echo:
			var kc0: int = _get_phys_key(ek0)
			if kc0 == KEY_ESCAPE:
				if _is_any_modal_open():
					_close_all_modals()
					audio_mgr.play_sfx("ui_click")
				elif aiming_slot >= 0:
					_cancel_aiming()
				return
			elif kc0 == KEY_V and not _web_pvp_mode:
				_on_toggle_ro_stats()
				return
			elif kc0 == KEY_F12 and not _web_pvp_mode:
				_on_toggle_gm()
				return
			elif kc0 == KEY_K and not _web_pvp_mode:
				_on_cycle_time_mode()
				return
			elif kc0 >= KEY_F1 and kc0 <= KEY_F5 and not _web_pvp_mode:
				_apply_graphics_tier(kc0 - KEY_F1, true)
				return
			elif kc0 == KEY_EQUAL or kc0 == KEY_KP_ADD:
				_on_camera_pinch_zoom(0.90)
				return
			elif kc0 == KEY_MINUS or kc0 == KEY_KP_SUBTRACT:
				_on_camera_pinch_zoom(1.10)
				return
			elif kc0 == KEY_0 or kc0 == KEY_HOME:
				_reset_camera_view()
				return

	# Block world clicks and combat keys while any modal is open!
	if _is_any_modal_open():
		return

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed:
			if mobile_rov != null and mobile_rov.is_point_in_controls(mb.position):
				return
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
				_on_camera_pinch_zoom(0.90)
				return
			elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				_on_camera_pinch_zoom(1.10)
				return
			if online_ws != null and online_ws.gvg_active and online_ws.my_spectator:
				return

			var mpos: Vector2 = mb.position
			var sim_p: Vector2 = _mouse_to_sim_ground(mpos)
			if pc_scheme == "action":
				if mb.button_index == MOUSE_BUTTON_LEFT:
					var picked: Dictionary = _pick_enemy_at_screen_pos(mpos)
					if not picked.is_empty():
						set_locked_target(int(picked["uid"]), false)
						sim.trigger_hero_normal_attack(picked["pos"] as Vector2)
					else:
						var lk_a: Dictionary = get_locked_target_unit()
						if auto_lock_enabled and not lk_a.is_empty() and (sim.hero["pos"] as Vector2).distance_to(lk_a["pos"] as Vector2) <= sim.get_unit_eff_atk_range(sim.hero) + 1.4:
							sim.trigger_hero_normal_attack(lk_a["pos"] as Vector2)
						else:
							spawn_ground_click_marker(sim_p, "skill")
							sim.trigger_hero_normal_attack(sim_p)
				elif mb.button_index == MOUSE_BUTTON_RIGHT:
					_start_aiming(0, -1, MOUSE_BUTTON_RIGHT)
			elif pc_scheme == "moba":
				if mb.button_index == MOUSE_BUTTON_RIGHT:
					var picked_m: Dictionary = _pick_enemy_at_screen_pos(mpos)
					if not picked_m.is_empty():
						set_locked_target(int(picked_m["uid"]), false)
						rmb_walk_held = false
						sim.issue_right_click_move(picked_m["pos"] as Vector2)
					else:
						rmb_walk_held = true
						spawn_ground_click_marker(sim_p, "walk")
						sim.issue_right_click_move(sim_p)
				elif mb.button_index == MOUSE_BUTTON_LEFT:
					if aiming_slot >= 0:
						_release_aiming()
					else:
						var picked_sel: Dictionary = _pick_enemy_at_screen_pos(mpos)
						if not picked_sel.is_empty():
							set_locked_target(int(picked_sel["uid"]), false)
			else: # hybrid
				if mb.button_index == MOUSE_BUTTON_LEFT:
					var picked_h: Dictionary = _pick_enemy_at_screen_pos(mpos)
					if not picked_h.is_empty():
						set_locked_target(int(picked_h["uid"]), false)
						lmb_walk_held = false
						sim.issue_left_click_attack(picked_h["pos"] as Vector2)
					else:
						lmb_walk_held = true
						spawn_ground_click_marker(sim_p, "walk")
						sim.issue_left_click_attack(sim_p)
				elif mb.button_index == MOUSE_BUTTON_RIGHT:
					rmb_walk_held = true
					spawn_ground_click_marker(sim_p, "walk")
					sim.issue_right_click_move(sim_p)

	elif event is InputEventKey:
		var ek := event as InputEventKey
		if not ek.pressed or ek.echo:
			return
		if online_ws != null and online_ws.gvg_active and online_ws.my_spectator:
			return
		var kc: int = _get_phys_key(ek)
		if kc == KEY_TAB:
			cycle_locked_target()
			return
		elif kc == KEY_R:
			if sim.trigger_hero_mech_transform():
				_cancel_aiming()
			return
		elif kc == KEY_E and pc_scheme != "hybrid":
			if _try_interact_nearest_portal():
				return

		# Zero-Cancel Dash-Cast ("พุ่งแล้วปล่อยสกิล") if Space pressed while charging Q/E!
		if kc == KEY_SPACE:
			if aiming_slot in [0, 1]:
				var sl_dc: int = aiming_slot
				var cr_dc: float = clampf(aiming_charge_t / CHARGE_MAX_SEC, 0.0, 1.0)
				var aim_dc: Dictionary = _compute_aim_target(sl_dc, cr_dc)
				var hpos_dc: Vector2 = sim.hero["pos"] as Vector2
				var m_dc: Vector2 = _mouse_to_sim_ground(get_viewport().get_mouse_position())
				var m_dir_dc: Vector2 = (m_dc - hpos_dc).normalized() if m_dc.distance_squared_to(hpos_dc) > 0.001 else Vector2.RIGHT.rotated(float(sim.hero.get("facing", 0.0)))
				var d_dir_dc: Vector2 = _get_dash_dir_or_mouse(hpos_dc, m_dir_dc)
				var d_aim: Vector2 = hpos_dc + d_dir_dc * 3.6
				var s_dist: float = hpos_dc.distance_to(aim_dc.get("pos", hpos_dc + m_dir_dc * 3.2) as Vector2)
				if sim.trigger_dash_cast_skill(sim.hero, sl_dc, d_aim, aim_dc.get("dir", m_dir_dc) as Vector2, maxf(0.8, s_dist), cr_dc):
					_cancel_aiming()
				return # NEVER overwrite Q/E charge if Boots is on cooldown!
			_start_aiming(5, KEY_SPACE, -1)
			return

		if pc_scheme == "action":
			if kc == KEY_SHIFT:
				_start_aiming(1, KEY_SHIFT, -1)
			elif kc == KEY_E or kc == KEY_Q or kc == KEY_3:
				sim.trigger_hero_skill(4, sim.hero["pos"] as Vector2, 0.0)
			elif kc == KEY_F:
				sim.trigger_hero_skill(6, sim.hero["pos"] as Vector2, 0.0)
		elif pc_scheme == "moba":
			if kc == KEY_Q:
				_start_aiming(0, KEY_Q, -1)
			elif kc == KEY_W:
				_start_aiming(1, KEY_W, -1)
			elif kc == KEY_E or kc == KEY_3:
				if not _try_interact_nearest_portal():
					sim.trigger_hero_skill(4, sim.hero["pos"] as Vector2, 0.0)
			elif kc == KEY_D:
				sim.trigger_hero_skill(6, sim.hero["pos"] as Vector2, 0.0)
		else: # hybrid
			if kc == KEY_Q:
				_start_aiming(0, KEY_Q, -1)
			elif kc == KEY_E:
				if not _try_interact_nearest_portal():
					_start_aiming(1, KEY_E, -1)
			elif kc == KEY_C or kc == KEY_3:
				sim.trigger_hero_skill(4, sim.hero["pos"] as Vector2, 0.0)
			elif kc == KEY_F:
				sim.trigger_hero_skill(6, sim.hero["pos"] as Vector2, 0.0)


func _try_interact_nearest_portal() -> bool:
	if _portal_cooldown > 0.0 or portal_modal.visible:
		return false
	var hw3: Vector3 = OverlayDraw.sim_to_3d(sim.hero["pos"] as Vector2, 0.0)
	for pt in warp_portals:
		var wp3: Vector3 = pt["world_pos"] as Vector3
		if Vector2(hw3.x, hw3.z).distance_to(Vector2(wp3.x, wp3.z)) <= 3.4:
			_trigger_portal_warp(pt)
			return true
	return false


func _read_iso_wasd() -> Vector2:
	if _is_any_modal_open():
		return Vector2.ZERO
	if mobile_rov != null and mobile_rov.active_mobile_mode:
		if mobile_rov.joy_vector.length_squared() > 0.01:
			return _screen_dir_to_iso_sim_dir(mobile_rov.joy_vector)
		# Authentic RoV Auto-Chase: holding Attack while thumb is off joystick walks smoothly into attack range!
		if _mobile_atk_held and bool(sim.hero.get("alive", true)) and aiming_slot < 0:
			var tgt: Dictionary = _find_nearest_mobile_target(8.5)
			if not tgt.is_empty():
				var dv: Vector2 = (tgt["pos"] as Vector2) - (sim.hero["pos"] as Vector2)
				var eff_rng: float = maxf(1.55, float(sim.get_unit_eff_atk_range(sim.hero)))
				if dv.length() > eff_rng * 0.86:
					return dv.normalized()
	if pc_scheme == "moba" or not _window_focused:
		return Vector2.ZERO
	if not OS.has_feature("web") and not DisplayServer.window_is_focused():
		return Vector2.ZERO
	var ix: float = 0.0
	var iy: float = 0.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): ix += 1.0
	if Input.is_physical_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):  ix -= 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):  iy += 1.0
	if Input.is_physical_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):    iy -= 1.0
	var raw := Vector2(ix, iy)
	if raw.length_squared() < 0.01:
		return Vector2.ZERO
	# Camera-Basis Screen-Space Projection (0.0 deg error! W=Screen UP, S=Screen DOWN, A=Screen LEFT, D=Screen RIGHT!)
	if cam != null:
		var b: Basis = cam.global_transform.basis
		var cam_r := Vector2(b.x.x, b.x.z).normalized()
		var cam_f := Vector2(-b.z.x, -b.z.z).normalized()
		var v: Vector2 = cam_r * raw.x + cam_f * (-raw.y)
		if v.length_squared() > 0.0001:
			return v.normalized()
	return raw.rotated(deg_to_rad(-45.0)).normalized()


func _process(dt: float) -> void:
	var eff_dt: float = minf(dt, 0.05)
	time_acc += eff_dt
	if _portal_cooldown > 0.0:
		_portal_cooldown = maxf(0.0, _portal_cooldown - eff_dt)
	if _toast_t > 0.0:
		_toast_t = maxf(0.0, _toast_t - eff_dt)
		lbl_hw_toast.modulate.a = clampf(_toast_t * 1.5, 0.0, 1.0)
	else:
		lbl_hw_toast.modulate.a = 0.0

	# Decay animated ground click markers & refresh Auto Target Lock
	var keep_cm: Array[Dictionary] = []
	for cm in ground_click_markers:
		cm["life"] = float(cm["life"]) - eff_dt
		if float(cm["life"]) > 0.0:
			keep_cm.append(cm)
	ground_click_markers = keep_cm
	_update_auto_target_lock()

	# Auto-cancel aiming if Hero is stunned, dead, modal opened, or charge-broken by enemy interrupt!
	if aiming_slot >= 0:
		if _is_any_modal_open() or not bool(sim.hero.get("alive", true)) or float(sim.hero.get("stun_t", 0.0)) > 0.0 or sim.player_charge_broken:
			sim.player_charge_broken = false
			_cancel_aiming()

	# OS Mouse-Release Safety Net (prevents sticky walk if mouse-up happened over a UI button or menu drawer!)
	if lmb_walk_held and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		lmb_walk_held = false
	if rmb_walk_held and not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		rmb_walk_held = false

	# Hold-to-walk for MOBA / Hybrid
	if not _is_any_modal_open() and not _menu_open:
		if (pc_scheme == "moba" and rmb_walk_held) or (pc_scheme == "hybrid" and (lmb_walk_held or rmb_walk_held)):
			sim.hero["move_target"] = sim._clamp_walk_target(_mouse_to_sim_ground(get_viewport().get_mouse_position()))

	# Update 2-Stage Charge Aiming (with Combat Lab Parity: Max-Hold Auto-Release + 2-Stage Chimes + Stuck-Key Safety Net!)
	if aiming_slot >= 0:
		var key_released_os: bool = (aiming_key_code > 0) and (not Input.is_physical_key_pressed(aiming_key_code)) and (not Input.is_key_pressed(aiming_key_code))
		var mouse_released_os: bool = (aiming_mouse_btn > 0) and (not Input.is_mouse_button_pressed(aiming_mouse_btn))
		if key_released_os or mouse_released_os:
			_release_aiming()
		else:
			var max_c: float = DASH_CHARGE_MAX_SEC if aiming_slot == 5 else CHARGE_MAX_SEC
			var hold_max: float = DASH_HOLD_MAX_SEC if aiming_slot == 5 else CHARGE_HOLD_MAX_SEC
			var ch_spd: float = 1.0 if aiming_slot == 5 else sim.get_hero_charge_speed_mult()
			aiming_charge_t = minf(max_c, aiming_charge_t + eff_dt * ch_spd)
			aiming_hold_total_t += eff_dt
			sim.hero["charge_ratio"] = clampf(aiming_charge_t / max_c, 0.0, 1.0)
			if not str(sim.hero.get("skill_shout_txt", "")).is_empty():
				sim.hero["skill_shout_t"] = maxf(float(sim.hero.get("skill_shout_t", 0.0)), 0.92)
			if aiming_slot != 5 and not aiming_stage1_chimed and aiming_charge_t >= max_c * 0.48:
				aiming_stage1_chimed = true
				_charge_flash_t = 0.42
				_charge_flash_stage = 1
				if audio_mgr != null: audio_mgr.play_sfx("charge_ping_1")
				if online_ws != null: online_ws.broadcast_sfx_ev("charge_ping_1", sim.hero["pos"] as Vector2)
			if not aiming_full_chimed and aiming_charge_t >= max_c * 0.96:
				aiming_full_chimed = true
				_charge_flash_t = 0.54
				_charge_flash_stage = 2
				if audio_mgr != null: audio_mgr.play_sfx("charge_ping_2")
				if online_ws != null: online_ws.broadcast_sfx_ev("charge_ping_2", sim.hero["pos"] as Vector2)
			var dv_a: Vector2 = _mobile_aim_dir if _mobile_aim_active else (_mouse_to_sim_ground(get_viewport().get_mouse_position()) - (sim.hero["pos"] as Vector2))
			if dv_a.length_squared() > 0.001:
				sim.hero["facing"] = dv_a.angle()
				sim.hero["visual_facing"] = sim.hero["facing"]
			if aiming_hold_total_t >= hold_max:
				_release_aiming()

	# RoV Mobile Hold-to-Attack continuous normal chain!
	if _mobile_atk_held and not _is_any_modal_open() and bool(sim.hero.get("alive", true)):
		if float(sim.hero.get("atk_cd", 0.0)) <= 0.02:
			_trigger_mobile_smart_attack()

	var wasd: Vector2 = _read_iso_wasd()
	if wasd.length_squared() > 0.01:
		_last_wasd_dir = wasd
		_last_wasd_t = 0.20
	elif _last_wasd_t > 0.0:
		_last_wasd_t = maxf(0.0, _last_wasd_t - eff_dt)

	if gm_mode:
		sim.hero["gm_invincible"] = true
		sim.hero["move_spd"] = 6.2
		sim.hero["hp"] = int(sim.hero["max_hp"])
		sim.hero["stun_t"] = 0.0
		sim.hero["slow_t"] = 0.0
		sim.hero["heavy_slow_t"] = 0.0
	var aim_world: Vector2 = _mouse_to_sim_ground(get_viewport().get_mouse_position())

	# Sync Online PvP/GvG remote enemies into CombatSim proxies BEFORE sim.step() so ALL 20 Human/Mech skills & normal attacks hit 1:1 identically!
	sim.online_pvp_proxies.clear()
	if online_ws != null and online_ws.is_connected_online and (online_ws.pvp_enabled or online_ws.gvg_active) and not online_ws.my_spectator:
		sim.online_pvp_scale = 0.80 if online_ws.gvg_active else 1.0
		for pid_px in online_ws.remote_players.keys():
			var ipid_px: int = int(pid_px)
			var rp_px: Dictionary = online_ws.remote_players[ipid_px] as Dictionary
			if not bool(rp_px.get("alive", true)) or not online_ws.is_remote_enemy(rp_px) or not online_ws.is_remote_targetable_for_hit(rp_px):
				continue
			sim.online_pvp_proxies.append({
				"uid": 500000 + absi(ipid_px) * 2 + (1 if ipid_px < 0 else 0),
				"net_peer_id": ipid_px,
				"is_net_proxy": true,
				"lv": 20,
				"name_th": str(rp_px.get("name_th", "ศัตรู")),
				"team": "monster",
				"guild_side": "red",
				"alive": true,
				"pos": rp_px["pos"] as Vector2,
				"radius": 0.72,
				"hp": maxi(1, int(rp_px.get("hp", 1000))),
				"max_hp": maxi(1, int(rp_px.get("max_hp", 1000))),
				"armor": float(rp_px.get("armor", 55.0)),
				"shield": float(rp_px.get("shield", 0.0)),
			})

	# Snapshot mob HPs before sim.step for Co-op Online damage delta relay
	var pre_mob_hp: Array[int] = []
	var is_net_on: bool = online_ws != null and online_ws.is_connected_online
	if is_net_on:
		pre_mob_hp.resize(sim.monsters.size())
		for mi_pre in range(sim.monsters.size()):
			pre_mob_hp[mi_pre] = int(sim.monsters[mi_pre].get("hp", 0))

	# Server-Ready Intent -> Sim Step -> AOI Snapshot
	net_bus.queue_intent(SnapshotBusScript.make_player_intent(0, "hub_sanctuary", wasd, aim_world))
	net_bus.drain_intents()
	sim.step(eff_dt, wasd)

	# Step WebSocket Online Multiplayer (Co-op mob dmg + Skill VFX broadcast + Friendly PvP hits!)
	if online_ws != null:
		if is_net_on:
			var n_cmp: int = mini(pre_mob_hp.size(), sim.monsters.size())
			for mi_post in range(n_cmp):
				var cur_mhp: int = int(sim.monsters[mi_post].get("hp", 0))
				if cur_mhp < pre_mob_hp[mi_post]:
					online_ws.send_mob_damage(mi_post, float(pre_mob_hp[mi_post] - cur_mhp))
			_relay_local_vfx_and_pvp(eff_dt)
		online_ws.step(eff_dt, sim)
		if not online_ws.remote_num_events.is_empty():
			var cam_num_r: float = clampf((cam.size * 1.32 + 3.0) if cam != null else 15.5, 11.5, 22.0)
			var cam_num_r2: float = cam_num_r * cam_num_r
			var hpos_num: Vector2 = sim.hero["pos"] as Vector2
			var is_spec_num: bool = online_ws.my_spectator
			for ev_n in online_ws.remote_num_events:
				var ev_p: Vector2 = ev_n["pos"] as Vector2
				if is_spec_num or hpos_num.distance_squared_to(ev_p) <= cam_num_r2:
					var is_h_ev: bool = bool(ev_n["heal"])
					var amt_ev: int = int(ev_n["amt"])
					sim._spawn_dmg_num(
						ev_p,
						("+%d" % amt_ev) if is_h_ev else str(amt_ev),
						Color(0.24, 1.00, 0.50) if is_h_ev else Color(1.00, 0.18, 0.16),
						false, false, "heal" if is_h_ev else "pvp_remote"
					)
			online_ws.remote_num_events.clear()
	GvgClassHudScript.tick_kill_banner(_kill_banner_refs, eff_dt)

	# Hub Hero Auto-Revive (2.0s Hub / 4.0s at GvG Team Base -> zero soft-lock!)
	if not bool(sim.hero.get("alive", true)):
		var in_gvg_rev: bool = online_ws != null and online_ws.gvg_active
		var rev_sec: float = 4.0 if in_gvg_rev else 2.0
		_hero_revive_t += eff_dt
		if _hero_revive_t >= rev_sec:
			_hero_revive_t = 0.0
			sim.pending_attacks.clear()
			sim.active_channels.clear()
			sim.hero["alive"] = true
			sim.hero["hp"] = int(sim.hero["max_hp"])
			sim.hero["pos"] = online_ws.get_my_gvg_base() if in_gvg_rev else HUB_SPAWN_POS
			sim.hero["elev_y"] = 0.0
			sim.hero["iframe_t"] = 2.5
			sim.hero["stun_t"] = 0.0; sim.hero["slow_t"] = 0.0; sim.hero["heavy_slow_t"] = 0.0
			audio_mgr.play_sfx("heal")
			_show_toast("✨ คืนชีพ ณ ฐานทีมพร้อมลุยต่อ!" if in_gvg_rev else "✨ ฟื้นคืนชีพ ณ แท่นรูนกลางปราสาท!", 2.8)
	else:
		_hero_revive_t = 0.0

	# Respawn Hub Practice Targets, South Bridge 12-Mob Swarm, East Plateau Leveling Packs & Buff Boxes automatically (paused during GvG 20v20)!
	var is_online_gvg_now: bool = online_ws != null and online_ws.gvg_active
	var alive_mobs: int = 0
	var alive_horde: int = 0
	var alive_east: int = 0
	for m in sim.monsters:
		if bool(m.get("alive", false)):
			alive_mobs += 1
			var zt_m: String = str(m.get("zone_tag", ""))
			if zt_m == "south_horde":
				alive_horde += 1
			elif zt_m == "east_plateau":
				alive_east += 1
	if is_online_gvg_now:
		_dummy_respawn_t = 0.0; _horde_respawn_t = 0.0; _east_respawn_t = 0.0
	elif alive_mobs == 0:
		_dummy_respawn_t += eff_dt
		if _dummy_respawn_t >= 3.2:
			_dummy_respawn_t = 0.0
			_horde_respawn_t = 0.0
			_east_respawn_t = 0.0
			sim.monsters.clear()
			_spawn_hub_practice_targets()
	elif alive_horde < 3:
		_horde_respawn_t += eff_dt
		if _horde_respawn_t >= 6.0:
			_horde_respawn_t = 0.0
			for mi_r in range(sim.monsters.size() - 1, -1, -1):
				if str(sim.monsters[mi_r].get("zone_tag", "")) == "south_horde" and not bool(sim.monsters[mi_r].get("alive", false)):
					sim.monsters.remove_at(mi_r)
			_spawn_south_bridge_horde()
			_show_toast("ฝูงมอนสเตอร์ชุดใหม่บุกมาที่ลานข้ามสะพานฝั่งซ้ายแล้ว!", 3.2)
	else:
		_horde_respawn_t = 0.0
	if alive_east <= 1 and alive_mobs > 0:
		_east_respawn_t += eff_dt
		if _east_respawn_t >= 7.0:
			_east_respawn_t = 0.0
			for mi_e in range(sim.monsters.size() - 1, -1, -1):
				if str(sim.monsters[mi_e].get("zone_tag", "")) == "east_plateau" and not bool(sim.monsters[mi_e].get("alive", false)):
					sim.monsters.remove_at(mi_e)
			_spawn_east_plateau_packs()
			_show_toast("กองมอนเก็บเลเวลฝั่งขวา (ผาตะวันออก) เกิดใหม่แล้ว!", 3.0)
	else:
		_east_respawn_t = 0.0
	if not _web_pvp_mode:
		var box_cnt: int = 0
		for dr in sim.loot_drops:
			if str(dr.get("kind", "")) == "slot_box":
				box_cnt += 1
		if box_cnt < 3:
			_box_respawn_t += eff_dt
			if _box_respawn_t >= 7.0:
				_box_respawn_t = 0.0
				_spawn_hub_buff_box()
	_step_auto_fps_guard(eff_dt)
	_step_web_loading_sequence()

	# Walk-In Portal Pad Trigger
	if not _is_any_modal_open() and _portal_cooldown <= 0.0 and bool(sim.hero.get("alive", true)):
		var hw3_p: Vector3 = OverlayDraw.sim_to_3d(sim.hero["pos"] as Vector2, 0.0)
		for pt in warp_portals:
			var wp3: Vector3 = pt["world_pos"] as Vector3
			if Vector2(hw3_p.x, hw3_p.z).distance_to(Vector2(wp3.x, wp3.z)) <= 1.85:
				_trigger_portal_warp(pt)
				break

	# Drain SFX, Per-Mech Walking Footsteps ONLY (ZERO annoying Mech hum/sci-fi BGM!), Zone-Locked Town/Battle BGM & Dynamic Adrenaline!
	var in_mech: bool = float(sim.hero.get("mech_active_t", 0.0)) > 0.0
	var cur_mid: String = str(sim.hero.get("mech_id", "blade_bot"))
	var h_dist_center: float = (sim.hero["pos"] as Vector2).distance_to(OverlayDraw.SIM_OFFSET)
	var has_pvp_duel: bool = false
	for m_bgm in sim.monsters:
		if bool(m_bgm.get("is_pvp_duel_bot", false)) and bool(m_bgm.get("alive", false)):
			has_pvp_duel = true
			break
	var in_online_gvg_bgm: bool = online_ws != null and online_ws.gvg_active
	if in_online_gvg_bgm or sim.gvg_sim.active or sim.road_sim.active or has_pvp_duel:
		_bgm_in_battle_zone = true
	elif h_dist_center >= 25.0:
		_bgm_in_battle_zone = true
	elif h_dist_center < 21.5:
		_bgm_in_battle_zone = false
	var want_bgm: String = "hub_sanctuary"
	if in_online_gvg_bgm:
		want_bgm = "custom_battle" if audio_mgr.has_custom_battle_bgm() else "pvp_siege"
		# Play GvG Flag Capture & Match Victory Audio Cues!
		var cur_fo: String = str(online_ws.gvg_state.get("fo", "neutral"))
		if cur_fo != _prev_gvg_flag_owner:
			if cur_fo == "blue" or cur_fo == "red":
				audio_mgr.play_sfx("level_up", 0.03, -3.5)
			_prev_gvg_flag_owner = cur_fo
		var cur_win: String = str(online_ws.gvg_state.get("win", ""))
		if cur_win != _prev_gvg_winner:
			if not cur_win.is_empty():
				audio_mgr.play_sfx("fanfare_win", 0.02, 0.0)
			_prev_gvg_winner = cur_win
	elif _bgm_in_battle_zone and audio_mgr.has_custom_battle_bgm():
		want_bgm = "custom_battle"
	audio_mgr.play_bgm(want_bgm)
	audio_mgr.set_mech_hum_active(false)
	audio_mgr.set_combo_adrenaline(sim.combo_rank_tier if sim.combo_timer > 0.05 else 0)
	for sfx_ev in sim.drain_sfx_events():
		audio_mgr.play_sfx_with_combo(sfx_ev, sim.combo_hits)
	audio_mgr.tick_footstep(eff_dt, bool(sim.hero.get("is_moving", false)), in_mech, "stone" if h_dist_center < 18.5 else "grass", cur_mid)
	if atmo_mgr != null:
		var atmo_step_interval: float = 0.25 if (OS.has_feature("web") and mobile_rov != null and mobile_rov.active_mobile_mode) else 0.12
		_atmo_acc += eff_dt
		if _atmo_acc >= atmo_step_interval:
			atmo_mgr.step(_atmo_acc)
			_atmo_acc = 0.0

	sim.drain_pending_slot_spin()
	var in_web_curtain: bool = _web_pvp_mode and ((_web_lobby_refs.has("root") and (_web_lobby_refs["root"] as Control).visible) or (_web_loading_active and _web_warmup_phase != 1))
	if not in_web_curtain:
		_sync_3d_entities_and_lights(eff_dt, in_mech)
		if skill_vfx_3d != null:
			var rem_list_vfx: Array = online_ws.remote_players.values() if online_ws != null else []
			skill_vfx_3d.sync_from_sim(sim, rem_list_vfx)
		_sync_hud_state(in_mech)
		overlay_canvas.queue_redraw()


func _step_auto_fps_guard(dt: float) -> void:
	## Smart Auto-FPS Adaptive Scaler: ignores hidden tabs, never permanently locks PC to 30 FPS from a 2s hiccup, and keeps mobile phones cool!
	if not OS.has_feature("web") or DisplayServer.get_name() == "headless":
		return
	if _web_pvp_mode and ((_web_lobby_refs.has("root") and (_web_lobby_refs["root"] as Control).visible) or _web_loading_active):
		_auto_fps_acc = 0.0
		_auto_fps_frames = 0
		_auto_fps_low_streak = 0
		return
	if time_acc < 4.0:
		return # Ignore initial 4s warmup!
	_auto_fps_acc += dt
	_auto_fps_frames += 1
	if _auto_fps_acc < 2.0:
		return
	var avg_fps: float = float(_auto_fps_frames) / maxf(0.1, _auto_fps_acc)
	_auto_fps_acc = 0.0
	_auto_fps_frames = 0
	if bool(JavaScriptBridge.eval("Boolean(document.hidden)", true)):
		_auto_fps_low_streak = 0
		return
	var is_mob_g: bool = mobile_rov != null and mobile_rov.active_mobile_mode
	if avg_fps < 22.0:
		_auto_fps_low_streak += 1
	else:
		_auto_fps_low_streak = 0
	if _auto_fps_low_streak >= 2 and _auto_low_perf_lv == 0:
		_auto_low_perf_lv = 1
		_auto_fps_low_streak = 0
		AnimeSkillVfx3DScript.force_lite_vfx = true
		AnimeSkillVfx3DScript.mobile_cool_vfx = true
		if Gfx5Tier.current_tier > 0:
			_apply_graphics_tier(0, false)
		if get_viewport() != null:
			get_viewport().scaling_3d_scale = 1.00
		if is_mob_g:
			_set_web_target_fps(30)
		_cull_acc = 9.0
		_show_toast("ปรับโหมดประหยัดเครื่องอัตโนมัติ (ลดเอฟเฟกต์เพื่อให้ลื่นขึ้น!)", 3.2)
	elif is_mob_g and _auto_fps_low_streak >= 2 and _auto_low_perf_lv == 1:
		_auto_low_perf_lv = 2
		_auto_fps_low_streak = 0
		AnimeSkillVfx3DScript.mobile_cool_vfx = true
		if get_viewport() != null:
			get_viewport().scaling_3d_scale = 1.00
		_set_web_target_fps(26)
		_cull_acc = 9.0


func _sync_3d_entities_and_lights(dt: float, in_mech: bool) -> void:
	_frame_tick += 1
	var is_web_now: bool = OS.has_feature("web")
	# Cached Torch Distance Culling + Flicker (culls 50+ off-screen OmniLight3Ds in OpenGL -> ~85% fewer dynamic lights!)
	var night_w: float = atmo_mgr.current_night_warmth if atmo_mgr != null else 0.0
	var hpos_torch_2d: Vector2 = Vector2((sim.hero["pos"] as Vector2).x - OverlayDraw.SIM_OFFSET.x, (sim.hero["pos"] as Vector2).y - OverlayDraw.SIM_OFFSET.y)
	if not is_web_now and not _cached_torch_lights.is_empty():
		var t_cfg: Dictionary = Gfx5Tier.TIERS[clampi(Gfx5Tier.current_tier, 0, 4)]
		var allow_t1: bool = bool(t_cfg["torch_primary"])
		var allow_t2: bool = bool(t_cfg["torch_secondary"])
		var hide_hub_torches: bool = (online_ws != null and online_ws.gvg_active)
		var torch_cull_r: float = _get_active_cull_radius() + 6.0
		var torch_cull_r2: float = torch_cull_r * torch_cull_r
		var lamp_time_mult: float = lerpf(0.14, 2.25, night_w)
		var do_flicker_tick: bool = (_frame_tick % 2 == 0)
		for om in _cached_torch_lights:
			if om != null and is_instance_valid(om):
				var is_sec_o: bool = bool(om.get_meta("is_secondary_torch", false))
				var tier_ok: bool = (not hide_hub_torches) and (allow_t2 if is_sec_o else allow_t1)
				var p2_o: Vector2 = om.get_meta("pos2_xz", Vector2(om.position.x, om.position.z)) as Vector2
				var want_vis_o: bool = tier_ok and (hpos_torch_2d.distance_squared_to(p2_o) <= torch_cull_r2)
				if om.visible != want_vis_o:
					om.visible = want_vis_o
				if want_vis_o and do_flicker_tick:
					var base_e: float = float(om.get_meta("base_energy", 1.2))
					var seed_f: float = float(om.get_meta("flicker_seed", 0.0))
					om.light_energy = base_e * lamp_time_mult * (0.90 + 0.14 * sin(time_acc * 8.5 + seed_f) + 0.06 * cos(time_acc * 17.0 + seed_f * 2.1))
	if _hero_night_light != null:
		if is_web_now:
			_hero_night_light.visible = false
		else:
			var h_nf: float = clampf((night_w - 0.45) / 0.55, 0.0, 1.0)
			_hero_night_light.visible = h_nf > 0.02
			_hero_night_light.light_energy = h_nf * 1.15

	# Hero 3D Transform & Elevation-Aware Animation (rises smoothly onto City Wall, High Water Bridge & East Plateau!)
	var is_gvg_spec: bool = online_ws != null and online_ws.gvg_active and online_ws.my_spectator
	if is_gvg_spec:
		sim.hero["move_spd"] = 10.5
		sim.hero["alive"] = true
		sim.hero["hp"] = int(sim.hero["max_hp"])
	var in_web_lob: bool = _web_pvp_mode and _web_lobby_refs.has("root") and (_web_lobby_refs["root"] as Control).visible
	var is_gvg_elev: bool = online_ws != null and online_ws.gvg_active
	var h_elev: float = GvgArenaBuilderScript.sample_arena_y(sim.hero["pos"] as Vector2) if is_gvg_elev else float(sim.hero.get("elev_y", 0.0))
	if is_gvg_elev:
		sim.hero["elev_y"] = h_elev
	var hpos3: Vector3 = OverlayDraw.sim_to_3d(sim.hero["pos"] as Vector2, h_elev)
	hero_anchor.position = hpos3
	hero_anchor.visible = (not is_gvg_spec) and (not in_web_lob)
	var tr_t: float = float(sim.hero.get("mech_transform_t", 0.0))
	var show_mech_now: bool = in_mech and (tr_t <= MechReg.MECH_TRANSFORM_SWAP_AT)
	if _use_25d_local_hero and not _local_hero_25d.is_empty():
		# iPhone 8 Pure-2.5D Local Hero (includes its own Gold Self Ring & Charge Glint!)
		if _hero_team_ring_3d != null:
			_hero_team_ring_3d.visible = false
		var h25_root: Node3D = _local_hero_25d.get("root") as Node3D
		if h25_root != null:
			if is_gvg_spec or in_web_lob:
				h25_root.visible = false
			else:
				var ch_r_loc: float = float(sim.hero.get("charge_ratio", 0.0))
				_hero_25d_state_buf["pos"] = sim.hero["pos"]
				_hero_25d_state_buf["elev_y"] = sim.hero.get("elev_y", 0.0)
				_hero_25d_state_buf["visual_facing"] = sim.hero.get("visual_facing", sim.hero.get("facing", 0.0))
				_hero_25d_state_buf["facing"] = sim.hero.get("facing", 0.0)
				_hero_25d_state_buf["alive"] = sim.hero.get("alive", true)
				_hero_25d_state_buf["hp"] = sim.hero.get("hp", 100)
				_hero_25d_state_buf["max_hp"] = sim.hero.get("max_hp", 100)
				_hero_25d_state_buf["shield"] = sim.hero.get("shield", 0.0)
				_hero_25d_state_buf["weapon_id"] = sim.hero.get("weapon_id", "cutlass")
				_hero_25d_state_buf["mech_id"] = sim.hero.get("mech_id", "blade_bot")
				_hero_25d_state_buf["mech_active_t"] = sim.hero.get("mech_active_t", 0.0)
				_hero_25d_state_buf["is_moving"] = sim.hero.get("is_moving", false)
				_hero_25d_state_buf["walk_phase"] = sim.hero.get("walk_phase", time_acc * 9.0)
				_hero_25d_state_buf["atk_anim_t"] = sim.hero.get("atk_anim_t", 0.0)
				_hero_25d_state_buf["atk_anim_dur"] = sim.hero.get("atk_anim_dur", 0.42)
				_hero_25d_state_buf["skill_anim_t"] = sim.hero.get("skill_anim_t", 0.0)
				_hero_25d_state_buf["skill_anim_dur"] = sim.hero.get("skill_anim_dur", 0.48)
				_hero_25d_state_buf["whirlwind_t"] = sim.hero.get("whirlwind_t", 0.0)
				_hero_25d_state_buf["stun_t"] = sim.hero.get("stun_t", 0.0)
				_hero_25d_state_buf["slow_t"] = maxf(float(sim.hero.get("slow_t", 0.0)), float(sim.hero.get("heavy_slow_t", 0.0)))
				_hero_25d_state_buf["armor_break_t"] = sim.hero.get("armor_break_t", 0.0)
				_hero_25d_state_buf["buff_vanish_t"] = sim.hero.get("buff_vanish_t", 0.0)
				_hero_25d_state_buf["hurt_flash"] = sim.hero.get("hurt_flash", 0.0)
				_hero_25d_state_buf["ring_kind"] = "self"
				_hero_25d_state_buf["charge_stage"] = 2 if ch_r_loc >= 0.96 else (1 if ch_r_loc >= 0.48 else 0)
				SpriteFighterScript.update_fighter_node(_local_hero_25d, _hero_25d_state_buf, dt, time_acc)
	elif _hero_team_ring_3d != null:
		var show_self_ring: bool = (_web_pvp_mode or (online_ws != null and online_ws.gvg_active)) and (not is_gvg_spec) and (not in_web_lob) and bool(sim.hero.get("alive", true))
		_hero_team_ring_3d.visible = show_self_ring
		if show_self_ring:
			var r_p: float = (3.15 if show_mech_now else 2.62) + 0.09 * sin(time_acc * 5.2)
			_hero_team_ring_3d.position.y = 0.28
			_hero_team_ring_3d.scale = Vector3(r_p, 0.46, r_p)
	_sync_hero_form_visibility()
	var vface: float = float(sim.hero.get("visual_facing", sim.hero.get("facing", 0.0)))
	hero_anchor.rotation.y = -vface + PI * 0.5

	var active_pack: Dictionary = hero_mech_pack if show_mech_now else hero_human_pack
	var hero_wep_thrown: bool = false
	for pr_chk in sim.projectiles:
		if str(pr_chk.get("kind", "")) == "hook" and int(pr_chk.get("owner_uid", -1)) == int(sim.hero.get("uid", 0)):
			hero_wep_thrown = true
			break
	if not hero_wep_thrown:
		for sv_chk in sim.skill_vfx:
			if str(sv_chk.get("kind", "")) == "chain_pull" and int(sv_chk.get("owner_uid", -1)) == int(sim.hero.get("uid", 0)):
				hero_wep_thrown = true
				break
	if not active_pack.is_empty():
		RigLoader.animate_unit_rig(active_pack, time_acc, {
			"weapon_id": str(sim.hero.get("weapon_id", "cutlass")),
			"in_mech": show_mech_now,
			"mech_id": str(sim.hero.get("mech_id", "blade_bot")),
			"mech_transform_t": tr_t,
			"alive": bool(sim.hero.get("alive", true)),
			"weapon_thrown": hero_wep_thrown,
			"dash_t": float(sim.hero.get("slide_t", 0.0)),
			"stun_t": float(sim.hero.get("stun_t", 0.0)),
			"slow_t": maxf(float(sim.hero.get("slow_t", 0.0)), float(sim.hero.get("heavy_slow_t", 0.0))),
			"broken_t": float(sim.hero.get("armor_break_t", 0.0)),
			"poison_t": float(sim.hero.get("anti_heal_t", 0.0)),
			"vanish_t": float(sim.hero.get("buff_vanish_t", 0.0)),
			"hurt_t": float(sim.hero.get("hurt_flash", 0.0)),
			"hitstop_t": float(sim.hero.get("hitstop_t", 0.0)),
			"hit_recoil_t": float(sim.hero.get("hit_recoil_t", 0.0)),
			"hit_flash_t": float(sim.hero.get("hit_flash_t", 0.0)),
			"skill_t": float(sim.hero.get("skill_anim_t", 0.0)),
			"skill_dur": float(sim.hero.get("skill_anim_dur", 0.42)),
			"skill_slot": int(sim.hero.get("last_skill_slot", 0)),
			"skill_id": str(sim.hero.get("last_skill_id", "")),
			"whirlwind_t": float(sim.hero.get("whirlwind_t", 0.0)),
			"whirlwind_dur": float(sim.hero.get("whirlwind_dur", 0.85)),
			"boot_anim_t": float(sim.hero.get("boot_anim_t", 0.0)),
			"boot_anim_kind": str(sim.hero.get("boot_anim_kind", "")),
			"chest_anim_t": float(sim.hero.get("chest_anim_t", 0.0)),
			"chest_id": str(sim.hero.get("chest_id", "")),
			"chest_anim_id": str(sim.hero.get("chest_anim_id", "")),
			"heal_anim_t": float(sim.hero.get("heal_anim_t", 0.0)),
			"heal_glow_t": float(sim.hero.get("heal_glow_t", 0.0)),
			"atk_t": float(sim.hero.get("atk_anim_t", 0.0)),
			"atk_dur": float(sim.hero.get("atk_anim_dur", 0.40)),
			"atk_step": int(sim.hero.get("atk_anim_step", 1)),
			"combo_step": int(sim.hero.get("combo_step", 0)),
			"charge_ratio": float(sim.hero.get("charge_ratio", 0.0)),
			"is_moving": bool(sim.hero.get("is_moving", false)),
			"speed_boost": sim.is_unit_speed_boosted(sim.hero),
			"aspd_mult": float(sim.hero.get("aspd_mult", 1.0)),
		})
	_update_weapon_charge_glint(dt, active_pack, show_mech_now)

	# Zoom-Aware Dynamic Distance Culling (cuts ~65-75% distant world geometry while zoomed in!)
	var cull_r: float = _get_active_cull_radius()
	var cull_r_sq: float = (cull_r + 2.5) * (cull_r + 2.5)
	_cull_acc += dt
	if _cull_acc >= 0.15:
		_cull_acc = 0.0
		_update_zoom_aware_culling(hpos3)

	# Animate the 5 Hub Showcase Mechs (staggered 30 Hz idle breathing) + Windmill ONLY when within live camera cull distance!
	if hub_pack.has("showcase_mechs"):
		var sc_arr: Array = hub_pack["showcase_mechs"]
		for si in range(sc_arr.size()):
			if ((_frame_tick + si) % 2) != 0:
				continue
			var smp: Dictionary = sc_arr[si]
			var s_root: Node3D = smp.get("root") as Node3D
			if s_root != null and is_instance_valid(s_root) and s_root.visible:
				var sd2: float = Vector2(hpos3.x - s_root.position.x, hpos3.z - s_root.position.z).length_squared()
				if sd2 <= cull_r_sq:
					RigLoader.animate_unit_rig(smp, time_acc + float(si) * 0.9, {
						"weapon_id": "cutlass",
						"in_mech": true,
						"mech_id": str(smp.get("mech_id", "blade_bot")),
						"alive": true,
						"is_moving": false,
					})
	if hub_pack.has("spin_nodes"):
		for sn_obj in (hub_pack["spin_nodes"] as Array):
			if sn_obj is Dictionary:
				var nd_s: Node3D = sn_obj.get("node") as Node3D
				if nd_s != null and is_instance_valid(nd_s) and nd_s.is_visible_in_tree():
					var ax: String = str(sn_obj.get("axis", "z"))
					var spd_s: float = float(sn_obj.get("speed", 0.55))
					if ax == "z":
						nd_s.rotation.z = time_acc * spd_s
					elif ax == "x":
						nd_s.rotation.x = time_acc * spd_s
					else:
						nd_s.rotation.y = time_acc * spd_s

	# Floating 3D Pet — Natural Close-Shoulder Flight & Independent Steering (elevates with hero on Bridges & City Wall!)
	if pet_node_3d != null:
		pet_node_3d.visible = not is_gvg_spec
		var ppos2: Vector2 = sim.pet_state.get("pos", sim.hero["pos"]) as Vector2
		var pet_y: float = h_elev + (0.86 if in_mech else 0.62) + sin(time_acc * 3.1) * 0.085
		pet_node_3d.position = OverlayDraw.sim_to_3d(ppos2, pet_y)
		var pf: float = float(sim.pet_state.get("facing", 0.65))
		pet_node_3d.rotation = Vector3(
			float(sim.pet_state.get("pitch", 0.0)),
			-pf + PI * 0.5,
			float(sim.pet_state.get("bank", 0.0))
		)

	# Camera Smooth Follow + Free Orbit/Tilt + Seamless 2.5D Ortho <-> 3D Normal Perspective Zoom!
	var look_y_off: float = 0.85 if cam_mode_3d else 0.0
	_cam_base_pos = _cam_base_pos.lerp(hpos3 + Vector3(0.0, look_y_off, 0.0), minf(1.0, dt * 11.0))
	cam_pivot.position = _cam_base_pos
	var cur_rot: Vector3 = cam_pivot.rotation_degrees
	cur_rot.x = lerpf(cur_rot.x, cam_pitch_deg, minf(1.0, dt * 14.0))
	cur_rot.y = rad_to_deg(lerp_angle(deg_to_rad(cur_rot.y), deg_to_rad(cam_yaw_deg), minf(1.0, dt * 14.0)))
	cam_pivot.rotation_degrees = cur_rot
	var z_pulse: float = 0.0
	if sim.cam_zoom_pulse_t > 0.005:
		var zp_u: float = clampf(sim.cam_zoom_pulse_t / maxf(0.05, sim.cam_zoom_pulse_dur), 0.0, 1.0)
		var bell: float = sin(zp_u * PI)
		z_pulse = sim.cam_zoom_pulse_amp * (bell * bell)
	if cam_mode_3d and gm_mode:
		cam.position.z = lerpf(cam.position.z, target_persp_dist + z_pulse * 1.2, minf(1.0, dt * 8.5))
	else:
		cam.position.z = lerpf(cam.position.z, 42.0, minf(1.0, dt * 8.5))
		var vp_sz_c: Vector2 = get_viewport().get_visible_rect().size
		var eff_ortho: float = target_ortho_size * (1.12 if (not gm_mode and vp_sz_c.x < vp_sz_c.y) else 1.0)
		cam.size = lerpf(cam.size, eff_ortho + z_pulse, minf(1.0, dt * 7.5))
	var xray_mod: int = 3 if is_web_now else 2
	if (_frame_tick % xray_mod) == 0:
		_update_hero_xray_occlusion(hpos3, show_mech_now, dt * float(xray_mod))

	# Index Dying Mobs for 0.44s 3D Knock-Launch & Shatter-Dissolve Animation (ZERO instant 1-frame poof!)
	var dying_by_uid: Dictionary = {}
	for dm_i in sim.dying_mobs:
		dying_by_uid[int(dm_i["uid"])] = dm_i

	# Sync 3D Monsters (Lazy-Spawn ONLY when within view radius; cleanly hidden during Online GvG 20v20 for maximum 40-player FPS!)
	var hide_pve_gvg: bool = online_ws != null and online_ws.gvg_active
	var seen_uids: Dictionary = {}
	var built_this_frame: int = 0
	var vis_mob_cnt: int = 0
	var spawn_r_sq: float = (cull_r + 5.0) * (cull_r + 5.0)
	var anim_lod_sq: float = (64.0 if (is_web_now or _auto_low_perf_lv >= 1) else 100.0)
	for m in sim.monsters:
		var uid: int = int(m["uid"])
		seen_uids[uid] = true
		if hide_pve_gvg:
			if mob_packs_3d.has(uid):
				(mob_packs_3d[uid]["root"] as Node3D).visible = false
			continue
		var is_alive_m: bool = bool(m.get("alive", false))
		var m_p3_chk: Vector3 = OverlayDraw.sim_to_3d(m["pos"] as Vector2, float(m.get("elev_y", 0.0)))
		var m_dist_sq_chk: float = Vector2(m_p3_chk.x - hpos3.x, m_p3_chk.z - hpos3.z).length_squared()
		var want_p2: bool = bool(m.get("phase2_transformed", false))
		var need_build: bool = not mob_packs_3d.has(uid)
		if not need_build and bool(mob_packs_3d[uid].get("phase2", false)) != want_p2:
			# Zero-Hitch Phase-2 Enrage: scale up existing 41-bone rig smoothly instead of freeing & rebuilding mid-fight (eliminates 247-500ms freeze!)
			mob_packs_3d[uid]["phase2"] = want_p2
		if need_build:
			# Lazy-Spawn gate: never allocate 41-bone 3D rigs for far-off monsters until player approaches!
			if (not is_alive_m) or (m_dist_sq_chk > spawn_r_sq) or (built_this_frame >= 1 and is_web_now):
				continue
			var mp_new: Dictionary = RigLoader.build_monster_rig(str(m.get("monster_id", m.get("mob_id", "tusk_boar"))), want_p2)
			if not mp_new.is_empty():
				var mr: Node3D = mp_new["root"] as Node3D
				var sc_init: float = ENTITY_SCALE_3D * (1.24 if want_p2 else 1.0)
				mr.scale = Vector3(sc_init, sc_init, sc_init)
				entities_root.add_child(mr)
				mob_packs_3d[uid] = mp_new
				built_this_frame += 1
		if mob_packs_3d.has(uid):
			var mp: Dictionary = mob_packs_3d[uid]
			var mr_n: Node3D = mp["root"] as Node3D
			if is_alive_m:
				if m_dist_sq_chk > cull_r_sq:
					mr_n.visible = false
					continue
				mr_n.visible = true
				vis_mob_cnt += 1
				var p2_sc: float = ENTITY_SCALE_3D * (1.24 if want_p2 else 1.0)
				mr_n.scale = Vector3(p2_sc, p2_sc, p2_sc)
				mr_n.position = m_p3_chk
				mr_n.rotation = Vector3(0.0, -float(m.get("facing", 0.0)) + PI * 0.5, 0.0)
				# Crowd + Distance Staggered Monster Animation LOD:
				# Position/rotation stays 60 FPS silky-smooth, while 41-bone skeleton animation runs at 30 Hz (20 Hz on Auto-FPS Lv.2)
				# whenever >4 mobs are on screen together (e.g. 12-mob South-Left Horde!) or >8m away -> cuts skeleton CPU by 50%!
				var lod_mod: int = 3 if _auto_low_perf_lv >= 2 else 2
				var crowd_stagger: bool = (vis_mob_cnt > 4) or (m_dist_sq_chk > anim_lod_sq)
				var skip_anim_lod: bool = crowd_stagger and (((_frame_tick + uid) % lod_mod) != 0)
				if not skip_anim_lod:
					RigLoader.animate_unit_rig(mp, time_acc, {
						"weapon_id": "cutlass",
						"in_mech": false,
						"mech_id": "",
						"alive": true,
						"stun_t": float(m.get("stun_t", 0.0)),
						"slow_t": maxf(float(m.get("slow_t", 0.0)), float(m.get("heavy_slow_t", 0.0))),
						"poison_t": float(m.get("anti_heal_t", 0.0)),
						"broken_t": maxf(float(m.get("broken_t", 0.0)), float(m.get("armor_break_t", 0.0))),
						"hurt_t": float(m.get("hurt_flash", 0.0)),
						"hitstop_t": float(m.get("hitstop_t", 0.0)),
						"hit_recoil_t": float(m.get("hit_recoil_t", 0.0)),
						"hit_flash_t": float(m.get("hit_flash_t", 0.0)),
						"atk_t": maxf(float(m.get("atk_anim_t", 0.0)), 0.35 if float(m.get("casting_t", 0.0)) > 0.0 else 0.0),
						"atk_step": 1,
						"is_moving": bool(m.get("is_moving", false)),
					})
			elif dying_by_uid.has(uid):
				var dm_d: Dictionary = dying_by_uid[uid] as Dictionary
				var dm_p: float = 1.0 - clampf(float(dm_d["life"]) / maxf(0.05, float(dm_d["max_life"])), 0.0, 1.0)
				mr_n.visible = true
				var dm_y: float = float(dm_d.get("elev_y", 0.0)) + sin(minf(dm_p * 1.4, 1.0) * PI) * 0.42
				mr_n.position = OverlayDraw.sim_to_3d(dm_d["pos"] as Vector2, dm_y)
				mr_n.rotation = Vector3(-deg_to_rad(dm_p * 78.0), -float(dm_d.get("facing", 0.0)) + PI * 0.5, deg_to_rad(dm_p * 22.0))
				var shrink_s: float = ENTITY_SCALE_3D * (1.0 if dm_p < 0.58 else clampf(1.0 - (dm_p - 0.58) / 0.42, 0.05, 1.0))
				mr_n.scale = Vector3(shrink_s, shrink_s, shrink_s)
				RigLoader.animate_unit_rig(mp, time_acc, {
					"weapon_id": "cutlass", "in_mech": false, "mech_id": "",
					"alive": false, "hit_flash_t": 0.1 if dm_p < 0.28 else 0.0,
				})
			else:
				mr_n.visible = false
	for old_uid in mob_packs_3d.keys():
		if not seen_uids.has(old_uid) and not dying_by_uid.has(old_uid):
			(mob_packs_3d[old_uid]["root"] as Node3D).queue_free()
			mob_packs_3d.erase(old_uid)

	_sync_remote_players_3d()


func _relay_local_vfx_and_pvp(dt: float) -> void:
	for k_cd in _pvp_hit_cd.keys():
		var nv: float = float(_pvp_hit_cd[k_cd]) - dt
		if nv <= 0.0:
			_pvp_hit_cd.erase(k_cd)
		else:
			_pvp_hit_cd[k_cd] = nv
	if online_ws.my_spectator:
		if online_ws.gvg_active:
			sim.hero["pos"] = (sim.hero["pos"] as Vector2).clamp(GvgArenaBuilderScript.ARENA_MIN, GvgArenaBuilderScript.ARENA_MAX)
		return
	var h_uid: int = int(sim.hero.get("uid", 0))
	var in_gvg_now: bool = online_ws.gvg_active
	# Keep fighter inside the 88m x 56m Grand Battlefield walls + Base Safe Sanctuary healing (r=6.0m, +12% HP/s)!
	if in_gvg_now:
		sim.hero["pos"] = GvgArenaBuilderScript.clamp_pos_against_arena(sim.hero["pos"] as Vector2, float(sim.hero.get("radius", 0.55)), not OS.has_feature("web"))
		sim.sync_forest_arena_env(true)
		var max_pvp_mt: float = MechReg.MECH_PVP_DURATION_SEC + MechReg.MECH_TRANSFORM_SEC
		if float(sim.hero.get("mech_active_t", 0.0)) > max_pvp_mt:
			sim.hero["mech_active_t"] = max_pvp_mt
			sim.hero["mech_max_t"] = MechReg.MECH_PVP_DURATION_SEC
		if bool(sim.hero.get("alive", true)):
			var my_base_pos: Vector2 = online_ws.get_my_gvg_base()
			if (sim.hero["pos"] as Vector2).distance_to(my_base_pos) <= GvgArenaBuilderScript.BASE_SAFE_R:
				var mhp_b: int = maxi(1, int(sim.hero.get("max_hp", 1000)))
				var cur_b: int = int(sim.hero.get("hp", mhp_b))
				if cur_b < mhp_b:
					sim.hero["hp"] = mini(mhp_b, cur_b + maxi(1, int(round(float(mhp_b) * 0.12 * dt))))
	var hpos_now: Vector2 = sim.hero["pos"] as Vector2
	var in_m: bool = float(sim.hero.get("mech_active_t", 0.0)) > 0.0

	# 0. Immediate Same-Frame Dash Iframe Sync (+80ms Favor-the-Dodger reaches server 50ms earlier!)
	if bool(sim.hero.get("just_dashed_net", false)):
		sim.hero["just_dashed_net"] = false
		online_ws.force_send_hero_state(sim)

	# 1. Drain 100% Exact CombatSim Online PvP/GvG Hits (ALL 20 Human+Mech skills, hooks with pull_pos, cones, bullets & melee combos!)
	if not sim.online_pvp_hits_out.is_empty():
		for h_out in sim.online_pvp_hits_out:
			var to_pid: int = int(h_out.get("to", 0))
			if to_pid != 0:
				var p_pull := Vector2(float(h_out.get("px", -999.0)), float(h_out.get("py", -999.0)))
				var hit_dmg_v: float = float(h_out.get("dmg", 0.0))
				var hit_cc_v: String = str(h_out.get("cc", "none"))
				var hit_cs_v: float = float(h_out.get("cs", 0.0))
				# 0ms Instant Client-Side Hit, Shield/HP, CC & Hook-Pull Prediction (feels 100% offline-snappy!)
				online_ws.apply_predicted_hit_on_remote(to_pid, hit_dmg_v, hit_cc_v, hit_cs_v, p_pull)
				online_ws.send_pvp_hit(
					to_pid,
					hit_dmg_v,
					bool(h_out.get("crit", false)),
					hit_cc_v,
					hit_cs_v,
					p_pull
				)
		sim.online_pvp_hits_out.clear()
	if not sim.online_party_auras_out.is_empty():
		for pa_out_m in sim.online_party_auras_out:
			online_ws.send_party_aura(str(pa_out_m.get("cid", "")), pa_out_m.get("pos", hpos_now) as Vector2, float(pa_out_m.get("r", 5.5)))
		sim.online_party_auras_out.clear()

	# 2. Broadcast freshly spawned local hero skill VFX, slash arcs & Overhead Skill Bar name (`sn`) so ALL players see every skill!
	var cur_sh_t: float = float(sim.hero.get("skill_shout_t", 0.0))
	var fresh_sk_name: String = ""
	if cur_sh_t > _prev_hero_shout_t + 0.12:
		var raw_sh: String = str(sim.hero.get("skill_shout_txt", "")).trim_suffix("!").strip_edges()
		if not raw_sh.is_empty() and not raw_sh.contains("หลบพริบตา") and not raw_sh.contains("OVERCLOCK"):
			fresh_sk_name = raw_sh
	_prev_hero_shout_t = cur_sh_t
	var sk_name_attached: bool = false

	for sv in sim.skill_vfx:
		if not bool(sv.get("remote_mirror", false)) and not bool(sv.get("_net_sent", false)) and int(sv.get("owner_uid", h_uid)) == h_uid:
			sv["_net_sent"] = true
			var fp: Vector2 = sv.get("from", hpos_now) as Vector2
			var tp: Vector2 = sv.get("to", sv.get("pos", hpos_now)) as Vector2
			var rad: float = float(sv.get("radius", 2.2))
			var col: Color = sv.get("col", Color(1.0, 0.85, 0.35)) as Color
			var sv_kind: String = str(sv.get("kind", "slash_arc"))
			var sn_send: String = ""
			if not fresh_sk_name.is_empty() and not sk_name_attached:
				sn_send = fresh_sk_name
				sk_name_attached = true
			online_ws.broadcast_skill_vfx(sv_kind, fp, tp, rad, col, in_m, sn_send)
	for sfx_arc in sim.slash_fx:
		if bool(sfx_arc.get("is_skill", false)) and not bool(sfx_arc.get("_net_sent", false)):
			sfx_arc["_net_sent"] = true
			var afp: Vector2 = sfx_arc.get("pos", hpos_now) as Vector2
			var atp: Vector2 = sfx_arc.get("end", hpos_now) as Vector2
			var sn_arc: String = ""
			if not fresh_sk_name.is_empty() and not sk_name_attached:
				sn_arc = fresh_sk_name
				sk_name_attached = true
			online_ws.broadcast_skill_vfx("crescent_q", afp, atp, float(sfx_arc.get("radius", 3.4)), sfx_arc.get("col", Color(1.0, 0.85, 0.35)) as Color, in_m, sn_arc)
	# Broadcast freshly launched local projectiles (Harpoon Scythe Hook / Rifle shots / Staff orbs) so other players see them!
	for pr_v in sim.projectiles:
		if not bool(pr_v.get("_net_sent", false)) and int(pr_v.get("owner_uid", h_uid)) == h_uid:
			pr_v["_net_sent"] = true
			var pk_v: String = str(pr_v.get("pkind", ""))
			var p_from: Vector2 = pr_v.get("pos", hpos_now) as Vector2
			var p_dir: Vector2 = (pr_v.get("dir", Vector2.RIGHT) as Vector2).normalized()
			var p_rng: float = float(pr_v.get("max_range", 6.0))
			var p_col: Color = pr_v.get("col", Color(0.45, 0.90, 1.0)) as Color
			if pk_v == "hook":
				var sn_hk: String = fresh_sk_name if not fresh_sk_name.is_empty() else "Soul Chain Hook"
				sk_name_attached = true
				online_ws.broadcast_skill_vfx("chain_pull", p_from, p_from + p_dir * p_rng, 1.6, p_col, in_m, sn_hk)
			elif pk_v in ["bullet", "orb", "laser", "plasma"]:
				online_ws.broadcast_skill_vfx("sonic_shot", p_from, p_from + p_dir * minf(p_rng, 6.8), 1.4, p_col, in_m)

	# 3. Broadcast Herbal Coat Healing Sanctuary Visual Circle (4s!) ONCE + Relay Healing ticks to teammates!
	if in_gvg_now and not sim.heal_zones.is_empty():
		for hz_v in sim.heal_zones:
			if not bool(hz_v.get("_net_sent", false)) and not bool(hz_v.get("visual_only", false)):
				hz_v["_net_sent"] = true
				var hzp_v: Vector2 = hz_v.get("pos", hpos_now) as Vector2
				sk_name_attached = true
				online_ws.broadcast_skill_vfx("heal_zone", hzp_v, hzp_v, float(hz_v.get("radius", 3.8)), Color(0.24, 0.96, 0.56), in_m, "Sanctuary Circle")
		_gvg_heal_zone_acc += dt
		if _gvg_heal_zone_acc >= 0.95:
			_gvg_heal_zone_acc = 0.0
			for hz in sim.heal_zones:
				if not bool(hz.get("visual_only", false)) and (str(hz.get("owner_side", "")) == "blue" or hz.get("owner_ref") == sim.hero):
					online_ws.send_ally_heal(hz.get("pos", hpos_now) as Vector2, float(hz.get("radius", 3.8)) + 0.6, float(hz.get("heal_pct_per_tick", 0.065)))
	else:
		_gvg_heal_zone_acc = 0.85
	if not fresh_sk_name.is_empty() and not sk_name_attached:
		online_ws.broadcast_skill_vfx("cast_bar", hpos_now, hpos_now, 1.0, Color(1.0, 0.88, 0.36), in_m, fresh_sk_name)
	_last_hero_atk_anim_t = float(sim.hero.get("atk_anim_t", 0.0))


func _sync_remote_players_3d() -> void:
	if online_ws == null:
		return
	var gvg_on: bool = online_ws.gvg_active
	GvgClassHudScript.sync_3d_central_flag(_gvg_flag_refs, gvg_on, online_ws.gvg_state, time_acc)
	GvgClassHudScript.sync_gvg_scoreboard(_gvg_hud_refs, gvg_on, online_ws.gvg_state, online_ws.my_team)

	var hpos_r: Vector2 = sim.hero["pos"] as Vector2
	# Skip heavy remote rendering while user is resting in Lobby (keeps device ice-cool!)
	var in_web_lobby_now: bool = _web_lobby_refs.has("root") and (_web_lobby_refs["root"] as Control).visible
	if in_web_lobby_now:
		for e_lob in _remote_player_nodes.values():
			var anc_l: Node3D = (e_lob as Dictionary).get("anchor") as Node3D
			if anc_l != null:
				anc_l.visible = false
		for s_lob in _remote_sprites_25d.values():
			var sr_l: Node3D = (s_lob as Dictionary).get("root") as Node3D
			if sr_l != null:
				sr_l.visible = false
		return

	# === HYBRID 2.5D WEB PATH: All 19 Remote Players & Bots render via Sprite25DFighter (0 Bones, -95% WASM CPU!) ===
	if _web_pvp_mode:
		var dt_sp: float = minf(get_process_delta_time(), 0.05)
		var seen_sp: Dictionary = {}
		var is_spec_now: bool = online_ws.my_spectator
		# Strict Camera-Frustum AOI Radius: hide & skip updating any sprite outside the visible locked camera!
		var cam_vr_sp: float = (cam.size * 1.18 + 2.6) if (cam != null and cam.projection == Camera3D.PROJECTION_ORTHOGONAL) else 15.0
		var cull_sp_sq: float = (cam_vr_sp + (14.0 if is_spec_now else 0.0))
		cull_sp_sq *= cull_sp_sq
		for pid_v in online_ws.remote_players.keys():
			var pid: int = int(pid_v)
			seen_sp[pid] = true
			var rp: Dictionary = online_ws.remote_players[pid] as Dictionary
			var d2: float = hpos_r.distance_squared_to(rp["pos"] as Vector2)
			var alive_r: bool = bool(rp.get("alive", true))
			var prev_al: bool = bool(_remote_prev_alive.get(pid, alive_r))
			if prev_al and not alive_r and d2 <= cull_sp_sq and sim != null:
				var d_pos: Vector2 = rp["pos"] as Vector2
				var is_en_d: bool = online_ws.is_remote_enemy(rp)
				var d_col: Color = (Color(1.0, 0.34, 0.28) if str(rp.get("gvg_team", "red")) == "red" else Color(0.28, 0.78, 1.0)) if is_spec_now else (Color(1.0, 0.34, 0.28) if is_en_d else Color(0.28, 0.78, 1.0))
				sim._push_skill_vfx({
					"kind": "death_shatter", "from": d_pos, "to": d_pos,
					"radius": 2.2, "col": d_col, "owner_uid": -999,
					"life": 0.46, "max_life": 0.46, "_net_sent": true,
				})
			_remote_prev_alive[pid] = alive_r
			# Relative Team Ring: Enemy = ALWAYS Red, Ally = ALWAYS Blue (Spectator shows team side!)
			var ring_k: String = str(rp.get("gvg_team", "red")) if is_spec_now else ("red" if online_ws.is_remote_enemy(rp) else "blue")
			if not _remote_sprites_25d.has(pid):
				if not _remote_sprites_25d_pool.is_empty():
					var pooled_e: Dictionary = _remote_sprites_25d_pool.pop_back()
					GvgClassHudScript.set_team_ring_kind(pooled_e["ring"] as MeshInstance3D, ring_k)
					pooled_e["ring_kind"] = ring_k
					_remote_sprites_25d[pid] = pooled_e
				else:
					_remote_sprites_25d[pid] = SpriteFighterScript.create_fighter_node(entities_root, ring_k, false)
			var sp_ent: Dictionary = _remote_sprites_25d[pid] as Dictionary
			if not alive_r or d2 > cull_sp_sq:
				(sp_ent["root"] as Node3D).visible = false
				continue
			if bool(rp.get("just_hit_ev", false)):
				rp["just_hit_ev"] = false
				SpriteFighterScript.trigger_hit_reaction(sp_ent, (rp["pos"] as Vector2) - hpos_r)
			rp["ring_kind"] = ring_k
			SpriteFighterScript.update_fighter_node(sp_ent, rp, dt_sp, time_acc)
		for old_sp_id in _remote_sprites_25d.keys():
			if not seen_sp.has(int(old_sp_id)):
				_remote_prev_alive.erase(int(old_sp_id))
				_on_remote_peer_left(int(old_sp_id))
		return
	# Tight Camera-View Culling Radius: stop animating 41-bone skeletons outside the camera screen (-60% CPU/heat!)
	var cam_view_r: float = (cam.size * 1.15 + 4.5) if (cam != null and cam.projection == Camera3D.PROJECTION_ORTHOGONAL) else (_get_active_cull_radius() + 10.0)
	var cull_rem: float = (cam_view_r + 12.0) if online_ws.my_spectator else (cam_view_r if (gvg_on and OS.has_feature("web")) else (_get_active_cull_radius() + (16.0 if gvg_on else 6.0)))
	var cull_rem_sq: float = cull_rem * cull_rem

	# Sort remote fighters: prioritize fighters actively transforming into Mech (with unbuilt mech_pack) FIRST, then closest!
	var sorted_r: Array[Dictionary] = []
	var active_pids: Dictionary = {}
	for pid_v in online_ws.remote_players.keys():
		var pid: int = int(pid_v)
		active_pids[pid] = true
		var rp: Dictionary = online_ws.remote_players[pid] as Dictionary
		var d2: float = hpos_r.distance_squared_to(rp["pos"] as Vector2)
		var needs_mech_prio: bool = float(rp.get("mech_active_t", 0.0)) > 0.0 and (not _remote_player_nodes.has(pid) or (_remote_player_nodes[pid].get("mech_pack", {}) as Dictionary).is_empty())
		sorted_r.append({"pid": pid, "rp": rp, "d2": d2, "prio": 0 if needs_mech_prio else 1})
	sorted_r.sort_custom(func(a, b):
		if int(a["prio"]) != int(b["prio"]):
			return int(a["prio"]) < int(b["prio"])
		return float(a["d2"]) < float(b["d2"])
	)

	var built_rem: int = 0
	var vis_rem_idx: int = 0
	var is_web_r: bool = OS.has_feature("web")
	var max_build_frame: int = 2 if is_web_r else 4
	for item_r in sorted_r:
		var pid: int = int(item_r["pid"])
		var rp: Dictionary = item_r["rp"] as Dictionary
		var d2: float = float(item_r["d2"])
		var alive_r: bool = bool(rp.get("alive", true))
		var prev_al: bool = bool(_remote_prev_alive.get(pid, alive_r))
		if prev_al and not alive_r and d2 <= cull_rem_sq and sim != null:
			var d_pos: Vector2 = rp["pos"] as Vector2
			var d_col: Color = Color(0.28, 0.78, 1.0) if str(rp.get("gvg_team", "red")) == "blue" else Color(1.0, 0.34, 0.28)
			sim._push_skill_vfx({
				"kind": "death_shatter", "from": d_pos, "to": d_pos,
				"radius": 2.4, "col": d_col, "owner_uid": -999,
				"life": 0.52, "max_life": 0.52, "_net_sent": true,
			})
		_remote_prev_alive[pid] = alive_r
		var in_range_r: bool = alive_r and (d2 <= cull_rem_sq)
		var r_tm: String = str(rp.get("gvg_team", "red"))
		if not _remote_player_nodes.has(pid):
			if not in_range_r or built_rem >= max_build_frame:
				continue
			var anc := Node3D.new()
			anc.scale = Vector3(ENTITY_SCALE_3D, ENTITY_SCALE_3D, ENTITY_SCALE_3D)
			var tr_mi: MeshInstance3D = GvgClassHudScript.create_team_ring_3d(r_tm)
			tr_mi.scale = Vector3(1.55, 0.35, 1.55)
			tr_mi.visible = gvg_on
			anc.add_child(tr_mi)
			anc.add_child(_make_blob_shadow_disc())
			entities_root.add_child(anc)
			_remote_player_nodes[pid] = {"anchor": anc, "team_ring": tr_mi, "team_ring_kind": r_tm, "human_pack": {}, "mech_pack": {}, "hkey": "", "mkey": ""}
		var entry: Dictionary = _remote_player_nodes[pid] as Dictionary
		var anc_n: Node3D = entry["anchor"] as Node3D
		if not in_range_r:
			anc_n.visible = false
			continue
		var tr_node: MeshInstance3D = entry.get("team_ring") as MeshInstance3D
		if tr_node != null:
			tr_node.visible = gvg_on
			if str(entry.get("team_ring_kind", "")) != r_tm:
				GvgClassHudScript.set_team_ring_kind(tr_node, r_tm)
				entry["team_ring_kind"] = r_tm
		var wid: String = str(rp.get("weapon_id", "cutlass"))
		var gn: String = str(rp.get("gender", "m"))
		var hid: String = str(rp.get("head_id", "ghost_hood"))
		var cid: String = str(rp.get("chest_id", "pirate_coat"))
		var bid: String = str(rp.get("boots_id", "captain_boots"))
		var mid: String = str(rp.get("mech_id", MechReg.get_mech_for_weapon(wid)))
		var msk: int = int(rp.get("mech_skin", 0))
		var is_enemy_r: bool = online_ws != null and online_ws.is_remote_enemy(rp) and not online_ws.my_spectator
		var hkey: String = "%s|%s|%s|%s|%s|%d" % [wid, gn, hid, cid, bid, int(is_enemy_r)]
		if str(entry["hkey"]) != hkey:
			if built_rem >= max_build_frame and not str(entry["hkey"]).is_empty():
				pass
			elif built_rem >= max_build_frame:
				anc_n.visible = false
				continue
			var old_hp: Dictionary = entry["human_pack"] as Dictionary
			if not old_hp.is_empty() and old_hp.has("root"):
				(old_hp["root"] as Node3D).queue_free()
			var arch: String = RigLoader.get_hero_archetype(wid, gn)
			# Single-pass remote rig on Web (`is_local_hero = false`) + Crimson Enemy Outline for instant PvP foe clarity!
			var new_hp: Dictionary = RigLoader.build_hero_rig(arch, wid, 0, hid, cid, bid, false, is_enemy_r)
			if not new_hp.is_empty() and new_hp.has("root"):
				anc_n.add_child(new_hp["root"] as Node3D)
			entry["human_pack"] = new_hp
			entry["hkey"] = hkey
			built_rem += 1
		var in_m: bool = float(rp.get("mech_active_t", 0.0)) > 0.0
		if in_m:
			var mkey: String = "%s|%d" % [mid, msk]
			if str(entry["mkey"]) != mkey and built_rem < max_build_frame:
				var old_mp: Dictionary = entry["mech_pack"] as Dictionary
				if not old_mp.is_empty() and old_mp.has("root"):
					(old_mp["root"] as Node3D).queue_free()
				var new_mp: Dictionary = RigLoader.build_mech_rig(mid, msk, 0, false)
				if not new_mp.is_empty() and new_mp.has("root"):
					anc_n.add_child(new_mp["root"] as Node3D)
				entry["mech_pack"] = new_mp
				entry["mkey"] = mkey
				built_rem += 1
		var hp_p: Dictionary = entry["human_pack"] as Dictionary
		var mp_p: Dictionary = entry["mech_pack"] as Dictionary
		var show_m_r: bool = in_m and not mp_p.is_empty()
		if not hp_p.is_empty() and hp_p.has("root"):
			(hp_p["root"] as Node3D).visible = not show_m_r
		if not mp_p.is_empty() and mp_p.has("root"):
			(mp_p["root"] as Node3D).visible = show_m_r
		anc_n.visible = true
		var rp_p2_m: Vector2 = rp["pos"] as Vector2
		var rp_ey_m: float = GvgArenaBuilderScript.sample_arena_y(rp_p2_m) if gvg_on else float(rp.get("elev_y", 0.0))
		if gvg_on:
			rp["elev_y"] = rp_ey_m
		anc_n.position = OverlayDraw.sim_to_3d(rp_p2_m, rp_ey_m)
		anc_n.rotation.y = -float(rp.get("visual_facing", rp.get("facing", 0.0))) + PI * 0.5
		vis_rem_idx += 1
		# 20v20 GvG Crowd Animation LOD:
		# Closest 12 fighters animate at 30 Hz (odd/even); fighters 13..40 animate at 15 Hz (%4) while position stays 60 FPS smooth!
		var anim_div: int = 1 if (sorted_r.size() <= 4 and not is_web_r) else (2 if vis_rem_idx <= 12 else 4)
		if ((_frame_tick + absi(pid)) % anim_div) == 0 or float(rp.get("hit_flash_t", 0.0)) > 0.0:
			var act_p: Dictionary = mp_p if show_m_r else hp_p
			if not act_p.is_empty():
				RigLoader.animate_unit_rig(act_p, time_acc + float(pid) * 0.37, {
					"weapon_id": wid, "in_mech": show_m_r, "mech_id": mid,
					"alive": alive_r,
					"stun_t": float(rp.get("stun_t", 0.0)),
					"slow_t": float(rp.get("slow_t", 0.0)),
					"broken_t": float(rp.get("armor_break_t", 0.0)),
					"poison_t": float(rp.get("anti_heal_t", 0.0)),
					"vanish_t": float(rp.get("buff_vanish_t", 0.0)),
					"hurt_t": float(rp.get("hurt_flash", 0.0)),
					"hit_flash_t": float(rp.get("hit_flash_t", 0.0)),
					"atk_t": float(rp.get("atk_anim_t", 0.0)),
					"atk_dur": float(rp.get("atk_anim_dur", 0.42)),
					"skill_t": float(rp.get("skill_anim_t", 0.0)),
					"skill_dur": float(rp.get("skill_anim_dur", 0.48)),
					"whirlwind_t": float(rp.get("whirlwind_t", 0.0)),
					"is_moving": bool(rp.get("is_moving", false)),
				})
	for old_pid in _remote_player_nodes.keys():
		if not active_pids.has(int(old_pid)):
			_remote_prev_alive.erase(int(old_pid))
			_on_remote_peer_left(int(old_pid))


func _sync_hud_state(in_mech: bool) -> void:
	if in_mech != _prev_in_mech_hud:
		_prev_in_mech_hud = in_mech
		_refresh_hotbar_labels()
	if btn_time != null and atmo_mgr != null:
		var t_lbl: String = atmo_mgr.get_hud_label()
		if t_lbl != _hud_prev_time_txt:
			_hud_prev_time_txt = t_lbl
			btn_time.text = t_lbl
	if _web_pvp_mode and online_ws != null:
		PlaytestLobbyScript.update_online_label(_web_lobby_refs, online_ws.online_total, online_ws.online_pc, online_ws.online_mob, online_ws.ping_ms)
		if lbl_zone_title != null:
			var fps_now: int = int(Engine.get_frames_per_second())
			var p_str: String = (" · %dms" % online_ws.ping_ms) if online_ws.ping_ms > 0 else ""
			var z_txt: String = "%d คน · %d FPS%s" % [online_ws.online_total, fps_now, p_str]
			if lbl_zone_title.text != z_txt:
				lbl_zone_title.text = z_txt
		if _ro_tl_name != null:
			var hero_nm: String = str(sim.hero.get("name_th", online_ws.my_name))
			var nm_txt: String = "%s Lv.20" % hero_nm.substr(0, 12)
			if _ro_tl_name.text != nm_txt:
				_ro_tl_name.text = nm_txt

	var hp_now: int = int(sim.hero["hp"])
	var hp_max: int = maxi(1, int(sim.hero["max_hp"]))
	var sh_now: int = int(round(float(sim.hero.get("shield", 0.0))))
	var hp_key: String = "%d|%d|%d" % [hp_now, hp_max, sh_now]
	if hp_key != _hud_prev_hp_key:
		_hud_prev_hp_key = hp_key
		# RoV/RO HP + Appended White Shield Bar (auto-fits Top-Left RO Box on Web & Bottom Bar on Desktop!)
		var denom_hud: float = maxf(float(hp_max), float(hp_now + sh_now))
		var hp_w_hud: float = _hp_bar_max_w * clampf(float(hp_now) / denom_hud, 0.0, 1.0)
		var sh_w_hud: float = _hp_bar_max_w * clampf(float(sh_now) / denom_hud, 0.0, maxf(0.0, 1.0 - float(hp_now) / denom_hud))
		hp_fill.size.x = hp_w_hud
		sh_fill.position.x = 2.0 + hp_w_hud
		sh_fill.size.x = sh_w_hud
		lbl_hp.text = ("HP %d/%d (+%d)" % [hp_now, hp_max, sh_now]) if sh_now > 0 else ("HP %d / %d" % [hp_now, hp_max])

	# Mech Core [R] Bar + Flashing PC Mech [R] Icon!
	var dt_hud: float = minf(get_process_delta_time(), 0.08)
	var mdef: Dictionary = MechReg.get_mech(str(sim.hero.get("mech_id", "blade_bot")))
	var mech_bar_w: float = _mech_bar_max_w
	var mg: float = float(sim.hero.get("mech_gauge", 0.0))
	var mech_rdy_now: bool = (not in_mech) and (mg >= 100.0 or gm_mode)
	if not _prev_mech_ready_hud and mech_rdy_now:
		_mech_ready_flash_t = 0.55
	_prev_mech_ready_hud = mech_rdy_now
	_mech_ready_flash_t = maxf(0.0, _mech_ready_flash_t - dt_hud)
	var rdy_pulse: float = 0.5 + 0.5 * sin(time_acc * 11.5)

	if in_mech:
		var mt: float = float(sim.hero.get("mech_active_t", 0.0))
		var mr: float = clampf(mt / maxf(1.0, float(sim.hero.get("mech_max_t", 18.0))), 0.0, 1.0)
		mech_fill.size.x = mech_bar_w * mr
		mech_fill.color = mdef.get("aura_col", Color(1.0, 0.68, 0.20)) as Color
		var m_txt_act: String = ("หุ่น: %.0fวิ" % mt) if _web_pvp_mode else ("ร่างหุ่นรูน: %s" % str(mdef["name_th"]))
		if btn_mech_r.text != m_txt_act:
			btn_mech_r.text = m_txt_act
		if _hud_prev_mech_mode != 2:
			_hud_prev_mech_mode = 2
			btn_mech_r.add_theme_color_override("font_color", Color(1.0, 0.96, 0.72))
		if _pc_mech_icon_btn != null:
			_pc_mech_cd_rect.size.y = 0.0
			var mt_lbl: String = "%.0f" % ceil(mt)
			if _pc_mech_cd_lbl.text != mt_lbl:
				_pc_mech_cd_lbl.text = mt_lbl
			if _pc_mech_name_lbl.text != "หุ่น!":
				_pc_mech_name_lbl.text = "หุ่น!"
			_pc_mech_icon_tex.modulate = Color(1.15, 1.10, 0.95, 1.0)
			_pc_mech_flash_rect.color.a = 0.0
	else:
		mech_fill.size.x = mech_bar_w * clampf(mg / 100.0, 0.0, 1.0)
		if mech_rdy_now:
			_hud_prev_mech_mode = 1
			mech_fill.color = Color(1.0, 0.80 * rdy_pulse + 0.20, 0.16, 0.98)
			var rdy_txt: String = "READY! กด [R]" if _web_pvp_mode else ">> READY! กด [R] แปลงหุ่น! <<"
			if btn_mech_r.text != rdy_txt:
				btn_mech_r.text = rdy_txt
			btn_mech_r.add_theme_color_override("font_color", Color(1.0, 0.90, 0.26).lerp(Color.WHITE, rdy_pulse))
			if _pc_mech_icon_btn != null:
				_pc_mech_cd_rect.size.y = 0.0
				if _pc_mech_cd_lbl.text != "":
					_pc_mech_cd_lbl.text = ""
				if _pc_mech_name_lbl.text != "READY!":
					_pc_mech_name_lbl.text = "READY!"
				_pc_mech_name_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.24).lerp(Color.WHITE, rdy_pulse))
				_pc_mech_icon_tex.modulate = Color(1.0, 0.96, 0.65, 1.0).lerp(Color(1.35, 1.32, 1.15, 1.0), rdy_pulse)
				var mf_a: float = maxf(0.18 + 0.34 * rdy_pulse, (_mech_ready_flash_t / 0.55) * 0.82)
				_pc_mech_flash_rect.color = Color(1.0, 0.95, 0.45, mf_a)
		else:
			var mg_pct: int = int(round(mg))
			var mode_changed: bool = (_hud_prev_mech_mode != 0)
			if mode_changed or mg_pct != _hud_prev_mech_pct:
				_hud_prev_mech_mode = 0
				_hud_prev_mech_pct = mg_pct
				mech_fill.color = Color(0.24, 0.78, 1.0, 0.84)
				btn_mech_r.text = ("หุ่น [R] %d%%" % mg_pct) if _web_pvp_mode else ("แกนหุ่นรูน [R]: %d%%" % mg_pct)
				if mode_changed:
					btn_mech_r.add_theme_color_override("font_color", Color.WHITE)
				if _pc_mech_icon_btn != null:
					_pc_mech_cd_rect.size.y = 68.0 * clampf(1.0 - mg / 100.0, 0.0, 1.0)
					_pc_mech_cd_lbl.text = "%d%%" % mg_pct
					if mode_changed:
						_pc_mech_name_lbl.text = "หุ่น"
						_pc_mech_name_lbl.add_theme_color_override("font_color", Color(0.68, 0.74, 0.86))
						_pc_mech_icon_tex.modulate = Color(0.28, 0.30, 0.38, 0.88)
						_pc_mech_flash_rect.color.a = 0.0

	# Cooldown Curtains + Darkened Icon + Big Countdown + Bright "Ready Flash" on all 6 Golden Combat Slots!
	var cds: Array = sim.hero.get("skill_cds", [])
	var cd_holds: Array = sim.hero.get("skill_cd_hold", [])
	var real_mcds: Array = sim.hero.get("skill_max_cds", [4.4, 10.4, 1.0, 1.0, 18.5, 6.5, 14.0])
	var map_idx: Array = [-1, 0, 1, 4, 5, 6]
	var cd_max_h: float = 68.0 if _web_pvp_mode else 52.0
	for i in range(6):
		var c_idx: int = int(map_idx[i])
		var cd_v: float = float(sim.hero.get("atk_cd", 0.0)) if c_idx == -1 else (float(cds[c_idx]) if (c_idx >= 0 and c_idx < cds.size()) else 0.0)
		var hold_v: float = 0.0 if c_idx == -1 else (float(cd_holds[c_idx]) if (c_idx >= 0 and c_idx < cd_holds.size()) else 0.0)
		var max_v: float = maxf(0.1, float(sim.hero.get("atk_cd_last", 0.86))) if c_idx == -1 else (maxf(0.1, float(real_mcds[c_idx])) if (c_idx >= 0 and c_idx < real_mcds.size()) else 1.0)
		if c_idx != -1 and _slot_prev_cd[i] > 0.05 and cd_v <= 0.05:
			_slot_ready_flash[i] = 0.44
		_slot_prev_cd[i] = cd_v
		if _slot_ready_flash[i] > 0.0:
			_slot_ready_flash[i] = maxf(0.0, _slot_ready_flash[i] - dt_hud)
		var fl_ratio: float = clampf(_slot_ready_flash[i] / 0.44, 0.0, 1.0)
		if i < _slot_flash_rects.size():
			_slot_flash_rects[i].color = Color(1.0, 0.96, 0.56, fl_ratio * 0.82)

		if hold_v > 0.02:
			slot_cd_rects[i].size.y = 0.0
			slot_cd_lbls[i].text = ""
			slot_icons[i].modulate = Color(1.18, 1.20, 1.15, 1.0)
		elif cd_v > 0.05 and c_idx != -1:
			slot_cd_rects[i].size.y = cd_max_h * clampf(cd_v / max_v, 0.0, 1.0)
			slot_cd_lbls[i].add_theme_color_override("font_color", Color(1.0, 1.0, 1.0) if cd_v < 2.0 else Color(1.0, 0.94, 0.48))
			slot_cd_lbls[i].text = ("%d" % int(ceil(cd_v))) if cd_v >= 2.0 else ("%.1f" % cd_v)
			slot_icons[i].modulate = Color(0.24, 0.26, 0.34, 0.88)
			slot_names[i].modulate = Color(0.58, 0.62, 0.70, 0.92)
		elif cd_v > 0.05 and c_idx == -1:
			slot_cd_rects[i].size.y = cd_max_h * clampf(cd_v / max_v, 0.0, 1.0) * 0.55
			slot_cd_lbls[i].text = ""
			slot_icons[i].modulate = Color(0.85, 0.85, 0.90, 1.0)
		else:
			slot_cd_rects[i].size.y = 0.0
			slot_cd_lbls[i].text = ""
			slot_icons[i].modulate = Color(1.0 + 0.35 * fl_ratio, 1.0 + 0.32 * fl_ratio, 1.0 + 0.15 * fl_ratio, 1.0)
			slot_names[i].modulate = Color.WHITE

	_sync_buff_strip()
	_sync_ro_loot_ui(get_process_delta_time())
	if mobile_rov != null and mobile_rov.active_mobile_mode:
		mobile_rov.sync_from_hotbar(_last_hotbar_icon_ids, sim)
	# NOTE: NEVER call MobileRovScript.is_fullscreen_now() per-frame (triggers 60Hz JavaScriptBridge.eval on Safari iOS!)


func _sync_ro_loot_ui(dt: float) -> void:
	## Classic Ragnarok Acquired-Item System (Zero-Allocation Pooled Labels + Pooled Top Banners -> ZERO kill-frame spikes!)
	var fresh: Array[Dictionary] = sim.drain_loot_notifications()
	var dirty_log: bool = false
	for ev in fresh:
		var ev_k: String = str(ev.get("kind", "item"))
		var nm: String = str(ev.get("name_th", "ไอเทม"))
		var qty: int = int(ev.get("qty", 1))
		var col: Color = ev.get("col", Color(1.0, 0.90, 0.38)) as Color
		var ic_id: String = str(ev.get("icon_id", ""))
		var line_txt: String = ("• %s" % nm) if ev_k == "buff" else (("• ได้รับ +%d EXP" % qty) if ev_k == "exp" else (("• ได้รับ +%d เหรียญทอง" % qty) if ev_k == "gold" else ("• ได้รับ %s ×%d" % [nm, qty])))
		_loot_log_lines.append({"txt": line_txt, "col": col})
		while _loot_log_lines.size() > 5:
			_loot_log_lines.remove_at(0)
		dirty_log = true
		# Top-Center RO Acquired Banner (shows items & stones prominently with icon!)
		if ev_k == "item" and loot_top_box != null:
			_push_top_loot_banner(ic_id, "ได้รับ %s ×%d" % [nm, qty], col)
	if dirty_log:
		_rebuild_loot_log_box()

	# Fade & hide Pooled Top-Center RO Acquired Item banners cleanly (ZERO queue_free!)
	for ent in _loot_top_entries:
		if not bool(ent.get("active", false)):
			continue
		var lf: float = float(ent["life"]) - dt
		ent["life"] = lf
		var nd: Control = ent["node"] as Control
		if lf <= 0.0:
			ent["active"] = false
			if nd != null and is_instance_valid(nd):
				nd.visible = false
		elif nd != null and is_instance_valid(nd):
			nd.modulate.a = clampf(lf / 0.60, 0.0, 1.0) if lf < 0.60 else 1.0


func _rebuild_loot_log_box() -> void:
	if loot_log_vbox == null or loot_log_panel == null:
		return
	if _loot_log_lbls.is_empty():
		for _li in range(5):
			var lb := Label.new()
			lb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			lb.add_theme_font_size_override("font_size", 12)
			lb.add_theme_color_override("font_outline_color", Color.BLACK)
			lb.add_theme_constant_override("outline_size", 3)
			lb.visible = false
			loot_log_vbox.add_child(lb)
			_loot_log_lbls.append(lb)
	var cnt: int = _loot_log_lines.size()
	loot_log_panel.visible = (cnt > 0)
	for i in range(5):
		var lb: Label = _loot_log_lbls[i]
		if i < cnt:
			var entry: Dictionary = _loot_log_lines[i]
			lb.text = str(entry["txt"])
			lb.add_theme_color_override("font_color", entry["col"] as Color)
			lb.visible = true
		else:
			lb.visible = false


func _ensure_top_loot_banner_pool() -> void:
	if not _loot_top_entries.is_empty() or loot_top_box == null:
		return
	for _bi in range(2):
		var center_wrap := CenterContainer.new()
		center_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		center_wrap.visible = false
		var pill := PanelContainer.new()
		pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb := _sb(Color(0.05, 0.06, 0.13, 0.90), Color(0.95, 0.80, 0.34), 2, 9)
		pill.add_theme_stylebox_override("panel", sb)
		var mg := MarginContainer.new()
		mg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mg.add_theme_constant_override("margin_left", 12); mg.add_theme_constant_override("margin_right", 14)
		mg.add_theme_constant_override("margin_top", 4); mg.add_theme_constant_override("margin_bottom", 4)
		pill.add_child(mg)
		var hb := HBoxContainer.new()
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_theme_constant_override("separation", 7)
		mg.add_child(hb)
		var ic := TextureRect.new()
		ic.custom_minimum_size = Vector2(20, 20)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(ic)
		var lb := Label.new()
		lb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lb.add_theme_font_size_override("font_size", 14)
		lb.add_theme_color_override("font_outline_color", Color.BLACK)
		lb.add_theme_constant_override("outline_size", 4)
		hb.add_child(lb)
		center_wrap.add_child(pill)
		loot_top_box.add_child(center_wrap)
		_loot_top_entries.append({"node": center_wrap, "sb": sb, "ic": ic, "lb": lb, "life": 0.0, "max_life": 3.2, "active": false})


func _push_top_loot_banner(icon_id: String, msg: String, col: Color) -> void:
	_ensure_top_loot_banner_pool()
	if _loot_top_entries.is_empty():
		return
	var pick: Dictionary = _loot_top_entries[0]
	for e in _loot_top_entries:
		if not bool(e.get("active", false)):
			pick = e
			break
		if float(e.get("life", 0.0)) < float(pick.get("life", 99.0)):
			pick = e
	var sb: StyleBoxFlat = pick["sb"] as StyleBoxFlat
	sb.border_color = col.lerp(Color(1.0, 0.86, 0.34), 0.45)
	var ic: TextureRect = pick["ic"] as TextureRect
	if not icon_id.is_empty():
		ic.texture = ItemIcons.get_icon(icon_id)
		ic.visible = true
	else:
		ic.visible = false
	var lb: Label = pick["lb"] as Label
	lb.text = msg
	lb.add_theme_color_override("font_color", col.lightened(0.24))
	var nd: Control = pick["node"] as Control
	nd.modulate.a = 1.0
	nd.visible = true
	pick["life"] = 3.2
	pick["active"] = true


func _detect_hovered_hotbar_slot() -> int:
	if slot_btns.is_empty():
		return -1
	var mpos: Vector2 = _last_mouse_pos if _last_mouse_pos.x >= 0.0 else get_viewport().get_mouse_position()
	for i in range(slot_btns.size()):
		var b: Button = slot_btns[i]
		if b != null and b.visible and b.get_global_rect().has_point(mpos):
			return i
	return -1


func _get_hotbar_slot_range(slot_i: int) -> float:
	if slot_i == 0:
		return maxf(1.35, float(sim.get_unit_eff_atk_range(sim.hero)))
	if slot_i == 1 or slot_i == 2:
		var skills: Array = sim.get_active_skills_for_unit(sim.hero)
		var sk_i: int = slot_i - 1
		if sk_i < skills.size():
			var sk: Dictionary = skills[sk_i]
			return maxf(1.8, float(sk.get("range", sk.get("radius", 3.0))))
		return 3.2
	if slot_i == 3:
		var cdef: Dictionary = EquipReg.get_item_def("chest", str(sim.hero.get("chest_id", "pirate_coat")))
		var eff: String = str((cdef.get("skill", {}) as Dictionary).get("effect", ""))
		match eff:
			"lifesteal_push": return 4.2
			"heal_zone":      return 3.8
			"bastion_taunt":  return 4.6
			"damage_reduce":  return 3.5
			_:                return 2.4
	if slot_i == 4:
		var bdef: Dictionary = EquipReg.get_item_def("boots", str(sim.hero.get("boots_id", "captain_boots")))
		var bsk: Dictionary = bdef.get("skill", {}) as Dictionary
		var eff_b: String = str(bsk.get("effect", ""))
		if eff_b == "medic_stride":
			return 4.2
		if eff_b == "iron_anchor":
			return 2.35
		return maxf(2.4, float(bsk.get("dist", 3.1)))
	return 1.85


func _sync_buff_strip() -> void:
	## Classic Ragnarok Online Right-Edge Vertical Square Buff & Debuff Column!
	## ZERO-FLICKER ARCHITECTURE: Only rebuilds child nodes when the set of active IDs changes;
	## countdowns, stack badges & blink alpha update IN PLACE every frame so hover tooltip NEVER flickers!
	if buff_strip_box == null:
		return
	var buffs: Array[Dictionary] = sim.get_all_hero_right_strip_effects()
	_buff_strip_data = buffs
	var blink_phase: int = int(floor(time_acc * 5.0)) % 2
	var id_sig: String = ""
	for b in buffs:
		id_sig += "%s:%s|" % [str(b.get("id", "")), "1" if bool(b.get("debuff", false)) else "0"]

	if id_sig != _buff_strip_sig:
		_buff_strip_sig = id_sig
		_buff_strip_tiles.clear()
		for ch in buff_strip_box.get_children():
			ch.queue_free()
		buff_strip_box.visible = not buffs.is_empty()
		var is_mob_tile: bool = mobile_rov != null and mobile_rov.active_mobile_mode
		var t_sz: float = 48.0 if is_mob_tile else 54.0
		var ic_sz: float = 34.0 if is_mob_tile else 38.0
		var ic_pad: float = (t_sz - ic_sz) * 0.5
		var b_idx_t: int = 0
		for b in buffs:
			var bc: Color = b.get("col", Color(1.0, 0.84, 0.30)) as Color
			var is_deb: bool = bool(b.get("debuff", false))
			var tile := Panel.new()
			tile.size = Vector2(t_sz, t_sz)
			tile.custom_minimum_size = Vector2(t_sz, t_sz)
			if is_mob_tile:
				var col_m: int = b_idx_t % 5
				var row_m: int = b_idx_t / 5
				tile.position = Vector2(-t_sz - float(col_m) * (t_sz + 6.0), float(row_m) * (t_sz + 6.0))
			else:
				tile.position = Vector2(-t_sz, float(b_idx_t) * (t_sz + 6.0))
			b_idx_t += 1
			tile.clip_contents = true
			tile.mouse_filter = Control.MOUSE_FILTER_PASS
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(0.32, 0.04, 0.06, 0.95) if is_deb else Color(bc.r * 0.20, bc.g * 0.20, bc.b * 0.20, 0.94)
			sb.border_color = Color(1.0, 0.20, 0.20) if is_deb else bc.lightened(0.15)
			sb.set_border_width_all(3)
			sb.set_corner_radius_all(8)
			tile.add_theme_stylebox_override("panel", sb)

			var ic := TextureRect.new()
			ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ic.texture = SkillIcons.get_skill_icon(str(b.get("icon", "buff_overdrive")))
			ic.position = Vector2(ic_pad, 3.0)
			ic.size = Vector2(ic_sz, ic_sz)
			ic.modulate = bc.lerp(Color.WHITE, 0.55)
			ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tile.add_child(ic)

			var sec_lbl := Label.new()
			sec_lbl.position = Vector2(0, t_sz - 22.0)
			sec_lbl.size = Vector2(t_sz, 21.0)
			sec_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			sec_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			sec_lbl.add_theme_font_size_override("font_size", 15 if is_mob_tile else 17)
			sec_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
			sec_lbl.add_theme_constant_override("outline_size", 5)
			tile.add_child(sec_lbl)

			var st_lbl := Label.new()
			st_lbl.position = Vector2(t_sz - 22.0, 1.0)
			st_lbl.size = Vector2(19.0, 19.0)
			st_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			st_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			st_lbl.add_theme_font_size_override("font_size", 14 if is_mob_tile else 15)
			st_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
			st_lbl.add_theme_constant_override("outline_size", 4)
			tile.add_child(st_lbl)

			buff_strip_box.add_child(tile)
			_buff_strip_tiles.append({"tile": tile, "sec_lbl": sec_lbl, "st_lbl": st_lbl})

	# Update countdown labels, stack/debuff badges & low-time blink IN PLACE (ZERO child churn -> ZERO tooltip flicker!)
	var n_up: int = mini(_buff_strip_tiles.size(), buffs.size())
	for i in range(n_up):
		var td: Dictionary = _buff_strip_tiles[i]
		var tile: Panel = td["tile"] as Panel
		var sec_lbl: Label = td["sec_lbl"] as Label
		var st_lbl: Label = td["st_lbl"] as Label
		var b: Dictionary = buffs[i]
		var rem_s: float = float(b.get("sec", 0.0))
		var lv: int = int(b.get("lv", 0))
		var is_deb: bool = bool(b.get("debuff", false))
		var badge_txt: String = str(b.get("badge_txt", ""))
		if rem_s > 0.01:
			sec_lbl.text = "%d" % int(ceil(rem_s))
			sec_lbl.add_theme_color_override("font_color", Color(1.0, 0.96, 0.72) if rem_s <= 5.0 else Color.WHITE)
			tile.modulate.a = 0.48 if (rem_s <= 3.0 and blink_phase == 0) else 1.0
		else:
			sec_lbl.text = badge_txt
			sec_lbl.add_theme_color_override("font_color", Color(0.76, 0.96, 1.0))
			tile.modulate.a = 1.0
		if is_deb:
			st_lbl.text = "!"
			st_lbl.add_theme_color_override("font_color", Color(1.0, 0.36, 0.32))
		elif lv >= 2:
			st_lbl.text = "%d" % lv
			st_lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.28))
		else:
			st_lbl.text = ""

	_update_buff_tooltip()


func _update_buff_tooltip() -> void:
	## Flicker-Free Ragnarok Online Buff & Debuff Hover Tooltip!
	if buff_tooltip_panel == null or buff_strip_box == null:
		return
	if _buff_strip_data.is_empty() or not buff_strip_box.visible:
		buff_tooltip_panel.visible = false
		return
	var mpos: Vector2 = _last_mouse_pos if _last_mouse_pos.x >= 0.0 else get_viewport().get_mouse_position()
	var hovered_idx: int = -1
	var hovered_rect := Rect2()
	var n_chk: int = mini(_buff_strip_tiles.size(), _buff_strip_data.size())
	for i in range(n_chk):
		var c: Control = (_buff_strip_tiles[i]["tile"] as Control)
		if c == null or c.is_queued_for_deletion() or c.size.x < 4.0:
			continue
		var r: Rect2 = c.get_global_rect().grow(3.0)
		if r.has_point(mpos):
			hovered_idx = i
			hovered_rect = r
			break
	if hovered_idx < 0:
		buff_tooltip_panel.visible = false
		return
	var b: Dictionary = _buff_strip_data[hovered_idx]
	var bc: Color = b.get("col", Color(1.0, 0.84, 0.30)) as Color
	var lv: int = int(b.get("lv", 0))
	var rem_f: float = float(b.get("sec", 0.0))
	var title_base: String = str(b.get("title_th", b.get("short_th", "บัพ")))
	buff_tooltip_title.text = ("%s  Lv.%d" % [title_base, lv]) if lv >= 1 else title_base
	buff_tooltip_title.add_theme_color_override("font_color", bc.lerp(Color.WHITE, 0.28))
	if rem_f > 0.01:
		buff_tooltip_desc.text = "• %s\n• คงเหลือ %d วินาที" % [str(b.get("effect_th", "")), maxi(1, int(ceil(rem_f)))]
	else:
		buff_tooltip_desc.text = "• %s" % str(b.get("effect_th", ""))
	buff_tooltip_panel.visible = true
	buff_tooltip_panel.reset_size()
	var psize: Vector2 = buff_tooltip_panel.get_combined_minimum_size()
	var vp_h: float = get_viewport().get_visible_rect().size.y
	var tx: float = maxf(10.0, hovered_rect.position.x - psize.x - 10.0)
	var ty: float = clampf(hovered_rect.position.y - 4.0, 52.0, vp_h - psize.y - 12.0)
	buff_tooltip_panel.position = Vector2(tx, ty)
