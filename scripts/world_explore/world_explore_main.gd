extends Node3D
## IRON CRYPT — Standalone Flagship World Exploration Map (Part 1: Chunk 0,0 — Emerald Harbor Outpost & Sunlit Meadow)
## - Map-Driven Chunk Engine (Heightmap + Splatmap + Macro Mood/Shadow/Wetness Map)
## - 2.5D Hand-Painted Ghibli Foliage Cards + Moss-Topped Triplanar Boulders + Wooden Harbor Pier + Reflective Rain Puddles
## - Defined Monster Zone Regions (ZERO monsters spawned yet — toggle [M] to inspect zone rings!)
## - Unified Isometric Camera (45° / -30°, Zoom 5.40..13.80) + Playable Emerald-Outlined Hero (WASD / Click) + [R] Rain Wetness Toggle!

const ChunkData := preload("res://scripts/world_explore/world_chunk_data.gd")
const BiomeKit := preload("res://scripts/world_explore/world_biome_kit.gd")
const ExploreAudio := preload("res://scripts/world_explore/world_explore_audio.gd")
const PerfProfile := preload("res://scripts/world_explore/world_perf_profile.gd")
const CombatBridge := preload("res://scripts/world_explore/world_combat_bridge.gd")
const CharModalScript := preload("res://scripts/world_explore/world_character_modal.gd")
const StarterWizardScript := preload("res://scripts/world_explore/world_starter_wizard_modal.gd")
const CraftModalScript := preload("res://scripts/world_explore/world_craft_modal.gd")
const TitleOverlayScript := preload("res://scripts/world_explore/world_title_overlay.gd")
const SharedProfile := preload("res://scripts/data/shared_hero_profile.gd")
const RigLoader := preload("res://scripts/systems/gothic_rig_loader.gd")
const ShaderBank := preload("res://scripts/systems/gothic_shader_bank.gd")
const MechReg := preload("res://scripts/data/mech_registry.gd")
const AnimeSkillVfx3DScript := preload("res://scripts/view_3d/anime_skill_vfx_3d.gd")
const GvgClassHud := preload("res://scripts/ui/gvg_class_hud.gd")
const MobileRovScript := preload("res://scripts/ui/mobile_rov_controls.gd")
const RuneTheme := preload("res://scripts/ui/rune_ui_theme.gd")
const JuiceFX := preload("res://scripts/ui/ui_juice_fx.gd")

const BENCH_POS := Vector2(-1.0, 10.0)
const CAMPFIRE_POS := Vector2(-0.8, 7.6)
const ARMORY_NPC_POS := Vector2(1.4, 9.3)
const WAR_BANNER_POS := Vector2(-5.4, 9.5)
const MINIMAP_WORLD_SPAN: float = 54.0

const CAM_PITCH_DEG: float = -30.0
const CAM_YAW_DEG: float = 45.0
const ZOOM_MIN: float = 5.20
const ZOOM_MAX: float = 8.20
const CAM_ZOOM_PC_DEF: float = 7.00
const CAM_ZOOM_MOB_DEF: float = 6.40
const HERO_MOVE_SPD: float = 6.2
const ENTITY_SCALE: float = 0.45

var world_root: Node3D
var cam_pivot: Node3D
var cam: Camera3D
var env_node: WorldEnvironment
var env_res: Environment
var sun_light: DirectionalLight3D

var terrain_mat: ShaderMaterial = null
var water_mat: ShaderMaterial = null
var rain_node: MultiMeshInstance3D = null
var wildlife_pack: Dictionary = {}
var atmo_pack: Dictionary = {}
var rift_pack: Dictionary = {}
var bridge_pack: Dictionary = {}
var stream_pack: Dictionary = {}
var cavern_pack: Dictionary = {}
var gate_pack: Dictionary = {}
var stairs_pack: Dictionary = {}
var sky_deck_pack: Dictionary = {}
var alt_mist_pack: Dictionary = {}
var p1_arenas_pack: Dictionary = {}
var audio_mgr: ExploreAudio = null
var pier_node: Node3D = null
var camp_node: Node3D = null
var hero_anchor: Node3D
var hero_ring: Node3D = null
var _hero_forge_aura: Node3D = null
var _hero_forge_aura_mat: StandardMaterial3D = null
var hero_rig: Dictionary = {}
var hero_mech_rig: Dictionary = {}
var _hero_mech_xray_mat: ShaderMaterial = null
var _hero_in_mech_vis: bool = false
var hero_transform_pillar: MeshInstance3D = null
var _transform_pillar_mat: StandardMaterial3D = null
var hero_levelup_pillar: Node3D = null
var _lu_beam_mat: ShaderMaterial = null
var _lu_ring_floor_mat: ShaderMaterial = null
var _lu_rings: Array[MeshInstance3D] = []
var _lu_ring_mats: Array[StandardMaterial3D] = []
var _paladin_shields_3d: Node3D = null
var _boot_speed_lines_3d: Node3D = null
var _aura_dome_mi: MeshInstance3D = null
var _aura_dome_mat: ShaderMaterial = null
var _wep_charge_glint_root: Node3D = null
var _wep_aura_mi: MeshInstance3D = null
var _wep_aura_mat: ShaderMaterial = null
var _wep_star_mi: MeshInstance3D = null
var _wep_star_mat: ShaderMaterial = null
var _wep_pulse_ring_mi: MeshInstance3D = null
var _wep_pulse_ring_mat: ShaderMaterial = null
var _wep_charge_light: OmniLight3D = null
var _aura_charge_mi: MeshInstance3D = null
var _aura_charge_mat: ShaderMaterial = null
var hero_aim_3d: Node3D = null
var _aim_cone_mi: MeshInstance3D = null
var _aim_cone_mat: ShaderMaterial = null
var _aim_line_mi: MeshInstance3D = null
var _aim_line_mat: ShaderMaterial = null
var _aim_circle_mi: MeshInstance3D = null
var _aim_circle_mat: ShaderMaterial = null
var _aim_range_mi: MeshInstance3D = null
var _aim_range_mat: ShaderMaterial = null
var _aura_floor_mi: MeshInstance3D = null
var _aura_floor_mat: ShaderMaterial = null
var _aura_wisp_mi: MeshInstance3D = null
var _aura_wisp_mat: ShaderMaterial = null
var _aura_mech_mi: MeshInstance3D = null
var _aura_mech_mat: ShaderMaterial = null
var _atk_range_ring_mi: MeshInstance3D = null
var _atk_range_ring_mat: ShaderMaterial = null
var hero_orbit_buffs_3d: Node3D = null
var _orbit_buff_slots: Array[Dictionary] = []
var pet_node_3d: Node3D = null
var _hero_pkey: String = ""
var _blob_shadow_mesh: QuadMesh = null
var _blob_shadow_mat: ShaderMaterial = null
var _last_sim_hero_pos := Vector2(-1.2, 8.2)
var combat: CombatBridge = null
var click_marker: MeshInstance3D = null
var npcs: Array[Dictionary] = []
var _nav_waypoints: Array[Vector2] = []
var _pending_talk_npc_id: String = ""
var _modal_scroll: ScrollContainer = null
var interact_spots: Array[Dictionary] = []
var _world_occluder_aabbs: Array[AABB] = []
var _hero_xray_mat: ShaderMaterial = null
var _hero_xray_alpha: float = 0.0
var _frame_tick: int = 0
var _slow_poll_t: float = 0.0
var _npc_lbl_t: float = 0.0
var _window_focused: bool = true
var _unfocused_audio_paused: bool = false
var _sit_regen_acc: float = 0.0
var hero_pos := Vector2(-1.2, 8.2)
var hero_facing: float = -0.78 # Faces NE straight toward the road & East Glade Lv.1-5 hunting ground!
var hero_move_target := Vector2(-9999.0, -9999.0)
var hero_is_moving: bool = false
var _click_stall_t: float = 0.0
var is_sitting_bench: bool = false
var is_vista_mode: bool = false
var vista_phase: float = 0.0
var sit_spots: Array[Dictionary] = []
var active_sit_spot: Dictionary = {}
var pre_sit_pos := Vector2(-1.2, 8.9)
var _all_omni_lights: Array[OmniLight3D] = []
var _last_zone_id: String = ""
var _last_pvp_mode: int = -1
var _prev_mob_ui: bool = false
var _last_sync_sig := Vector3(-1.0, -1.0, -1.0)
var _last_shader_hero_pos := Vector3(-9999.0, -9999.0, -9999.0)
var _hero_blob_shadow_nd: Node3D = null
var _last_xray_hpos := Vector3(-9999.0, -9999.0, -9999.0)
var _last_xray_cam_sz: float = -1.0
var _xray_post_prewarm_synced: bool = false
var _last_xray_attached_state: int = -1 # -1=unset, 0=off, 1=on (stops 30Hz redundant subtree walks!)
var _last_omni_max_l: int = -1
var _last_omni_focus := Vector2(-9999.0, -9999.0)
var _last_env_sig := Vector4(-1.0, -1.0, -1.0, -1.0) # (sunset, night, rain, dj)
var _env_settled: bool = false
var _last_zone_hero_pos := Vector2(-9999.0, -9999.0)
var _npc_w_cache: Dictionary = {}
var _last_click_target := Vector2(-9999.0, -9999.0)
var _cached_click_y: float = 0.0
var _last_prompt_state_sig: int = -1
var _cached_vault_gold_aura: bool = false
var _hero_anim_st: Dictionary = {}
const _NPC_IDLE_ANIM_ST: Dictionary = {"weapon_id": "cutlass", "in_mech": false, "alive": true, "is_moving": false, "weapon_thrown": true}
var _bg_prewarm_glbs: Array[String] = []
var modal_backdrop: ColorRect = null

var target_zoom: float = CAM_ZOOM_PC_DEF
var pc_scheme: String = "hybrid" # "hybrid" (Default: WASD + Click-Walk + Left-Click Auto-Attack), "action", "moba"
var _last_safe_area_rect: Rect2i = Rect2i()
var _safe_area_poll_t: float = 0.0
var _prev_boss_bar_vis: bool = false
var time_acc: float = 0.0
var rain_wetness: float = 0.0
var time_mode: int = 0 # 0 = บ่ายอุ่น (Afternoon), 1 = พลบค่ำ (Sunset), 2 = กลางคืน (Moonlit Night)
var _night_blend: float = 0.0
var _sunset_blend: float = 0.0
var show_monster_zones: bool = false
var quality_tier: int = PerfProfile.Tier.HIGH_PC
var perf_preset: Dictionary = {}

var overlay_layer: CanvasLayer
var ui_layer: CanvasLayer
var modal_layer: CanvasLayer
var zone_overlay: Control
var npc_label_overlay: Control
var lbl_zone_name: Label
var lbl_zone_sub: Label
var lbl_info: Label
var btn_zones: Button
var btn_rain: Button
var btn_time: Button
var btn_audio: Button
var btn_quality: Button
var btn_fps_cap: Button = null
var mobile_fps_60: bool = false
var btn_pvp: Button
var btn_pvp_arena_scene: Button = null
var btn_touch_mode: Button = null
var btn_btn_size: Button = null
var btn_reduce_motion: Button = null
var btn_font_size: Button = null
var btn_pc_scheme: Button = null
var btn_menu_toggle: Button = null
var btn_char_modal: Button = null
var btn_recall_camp: Button = null
var _recall_confirm_until_ms: int = 0
var char_modal = null # WorldCharacterModal
var starter_wizard = null # WorldStarterWizardModal
var craft_modal = null # WorldCraftModal
var title_overlay = null # WorldTitleOverlay
var is_title_open: bool = false
var _mech_gpu_prewarm_f: int = 0
var _title_cam_phase: float = 0.0
var _last_free_ro_pts: int = -1
var tool_scroll_box: ScrollContainer = null
var tool_grid_box: Control = null
var hint_panel_box: Control = null
var _debug_safe_insets_override: Dictionary = {}
var mobile_rov = null # MobileRovControls
var touch_ui_mode: bool = false
var mobile_btn_large: bool = false
var reduce_motion: bool = false
var font_large_mode: bool = false
var _font_scale: float = 1.0
var mobile_menu_expanded: bool = false
const CHARGE_MAX_SEC: float = 1.30
const CHARGE_HOLD_MAX_SEC: float = 2.80
const DASH_CHARGE_MAX_SEC: float = 0.65

var _lmb_held: bool = false
var _rmb_held: bool = false
var _mob_atk_held: bool = false
var _charge_slot: int = -1
var _charge_t: float = 0.0
var _charge_hold_t: float = 0.0
var _charge_ping_stage: int = 0
var _charge_from_hud: bool = false
var _charge_from_rmb: bool = false
var _charge_drag_dir: Vector2 = Vector2.ZERO
var _charge_drag_mag: float = 1.0
var _last_wasd_dir: Vector2 = Vector2.ZERO
var _last_wasd_t: float = 0.0
var _auto_chase_uid: int = -1
var _chase_stall_t: float = 0.0
var _web_audio_unlocked: bool = false
var btn_sit_prompt: Button
var dungeon_modal: PanelContainer = null
var lbl_modal_title: Label = null
var _modal_portrait_box: PanelContainer = null
var lbl_modal_desc: Label = null
var btn_modal_action: Button = null
var btn_modal_action2: Button = null
var btn_modal_craft: Button = null
var _wb_next_team_mode: int = 2
var btn_modal_close: Button = null
var dungeon_modal_open: bool = false
var active_interact_spot: Dictionary = {}
var minimap_ctrl: Control
var minimap_tex: ImageTexture = null
var defer_async_build: bool = false
var _world_built: bool = false


func _ready() -> void:
	# Lock native iOS & Android apps strictly to Sensor Landscape (auto-flips left/right on launch!)
	if OS.has_feature("ios") or OS.has_feature("android"):
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_LANDSCAPE)
	if not defer_async_build:
		_build_world_sync()


func _init_world_preferences() -> void:
	quality_tier = PerfProfile.detect_default_tier()
	var pref: Dictionary = SharedProfile.load_profile()
	if pref.has("quality_tier"):
		var q_s: int = int(pref["quality_tier"])
		if q_s >= 0 and q_s <= 2:
			quality_tier = q_s
	if pref.has("font_large_mode"):
		font_large_mode = bool(pref["font_large_mode"])
	if pref.has("mobile_fps_60"):
		mobile_fps_60 = bool(pref["mobile_fps_60"])
	PerfProfile.mobile_fps_override = 60 if mobile_fps_60 else 0
	BiomeKit.max_runtime_tex_dim = 512 if (quality_tier == PerfProfile.Tier.LOW_MOBILE or OS.has_feature("web") or OS.has_feature("ios") or OS.has_feature("android")) else 1024


func _finish_world_boot_common(skip_bg_prewarm: bool = false) -> void:
	_sync_hud_buttons()
	_rebuild_hero_rigs(combat.get_active_loadout_dict())
	_last_sim_hero_pos = hero_pos
	# Apply saved audio mute preference from Boot Cover / Login Screen cleanly!
	var pref: Dictionary = SharedProfile.load_profile()
	if bool(pref.get("audio_muted", false)):
		if audio_mgr != null:
			audio_mgr.set_muted(true)
		if combat != null:
			combat.sync_audio_muted(true)
	# Apply full hardware preset (100% lossless round-trip via [F3]!)
	_apply_quality_tier(quality_tier)
	_sync_rain_visuals(true)
	if get_viewport() != null and not get_viewport().size_changed.is_connected(_on_viewport_size_changed):
		get_viewport().size_changed.connect(_on_viewport_size_changed)
	var skip_t: bool = SharedProfile.skip_next_title_screen or OS.get_cmdline_user_args().has("--skip-title")
	SharedProfile.skip_next_title_screen = false
	if not skip_t:
		_set_title_screen_open(true)
	elif combat != null and not combat.starter_chosen:
		call_deferred("_open_starter_wizard", false)
	# Queue lightweight 1-per-frame background preload of Part 2 / Boss / Werewolf Phase-2 .glb PackedScenes (skip if build_world_async already loaded them!)
	if not skip_bg_prewarm and combat != null and combat.has_method("get_prewarm_monster_glb_paths"):
		var pw_ram: float = PerfProfile.get_physical_ram_gb()
		if pw_ram <= 0.1 or pw_ram >= 3.5:
			_bg_prewarm_glbs = combat.call("get_prewarm_monster_glb_paths") as Array[String]
	_world_built = true
	var ota_w: Node = get_node_or_null("/root/OtaPatchManager")
	if ota_w != null and ota_w.has_method("mark_boot_healthy"):
		ota_w.call_deferred("mark_boot_healthy")


func _build_world_sync() -> void:
	_init_world_preferences()
	world_root = Node3D.new()
	world_root.name = "ExploreWorldRoot"
	add_child(world_root)

	_setup_lighting_and_camera()
	_build_part1_chunk_harbor_meadow()
	_spawn_camp_npcs()
	_register_world_interactables()
	_cache_world_occluder_aabbs()
	_spawn_local_hero()
	_collect_omni_lights()
	AudioServer.set_bus_mute(0, false)
	# Open-World uses 100% analytic/NavGrid collision (0 PhysicsBody3D/2D nodes) -> disable idle physics ticks!
	PhysicsServer3D.set_active(false)
	PhysicsServer2D.set_active(false)
	RigLoader.reset_xray_strength()
	GothicCombatOverlay.reset_static_state()
	BiomeKit.sync_time_weather_materials(0.0, 0.0, 0.0)
	var pref_mute_init: bool = bool(SharedProfile.load_profile().get("audio_muted", false))
	audio_mgr = ExploreAudio.new()
	add_child(audio_mgr)
	if pref_mute_init:
		audio_mgr.set_muted(true)
	_build_hud()
	combat = CombatBridge.new()
	combat.setup(world_root, overlay_layer, ui_layer, hero_pos, _on_combat_slot, _on_combat_mech, _on_combat_class_switch)
	if pref_mute_init:
		combat.sync_audio_muted(true)
	combat.on_pvp_exit_cb = Callable(self, "_exit_pvp_mode")
	combat._on_slot_hold_cb = Callable(self, "_on_hud_slot_hold")
	combat.set_quest_nav_callback(Callable(self, "_on_quest_navigate"))
	if combat.skill_vfx_3d != null and cam != null and combat.skill_vfx_3d.has_method("prewarm_web_shaders"):
		combat.skill_vfx_3d.call("prewarm_web_shaders", cam)
	var pref_t1: Dictionary = SharedProfile.load_profile()
	var ov_t1: String = str(pref_t1.get("touch_ui_override", ""))
	touch_ui_mode = (ov_t1 == "touch") if (ov_t1 == "touch" or ov_t1 == "pc") else MobileRovScript.detect_mobile_device()
	target_zoom = CAM_ZOOM_MOB_DEF if touch_ui_mode else CAM_ZOOM_PC_DEF
	if cam != null:
		cam.size = target_zoom
	_setup_mobile_rov_controls()
	pc_scheme = combat._pc_scheme
	combat.sync_key_labels(pc_scheme)
	char_modal = CharModalScript.new()
	char_modal.setup(modal_layer, combat, _on_char_gear_changed, _on_char_stats_changed, _on_char_modal_closed, _open_craft_modal)
	starter_wizard = StarterWizardScript.new()
	starter_wizard.setup(modal_layer, combat, _on_starter_wizard_confirmed, _on_char_modal_closed)
	craft_modal = CraftModalScript.new()
	craft_modal.setup(modal_layer, combat, _on_craft_item_unlocked, _on_char_modal_closed, _on_char_gear_changed)
	title_overlay = TitleOverlayScript.new()
	title_overlay.setup(modal_layer, combat, _on_title_enter_world, _open_pvp_3d_arena_scene)
	_finish_world_boot_common()


func build_world_async(progress_cb: Callable = Callable()) -> void:
	## Smooth time-sliced async world builder driven by AppSceneLoader (animates 0% -> 100% with zero frozen frame!)
	var tree: SceneTree = get_tree()
	if progress_cb.is_valid(): progress_cb.call(0.05, "กำลังเตรียมแสงและภูมิประเทศหุบเขามรกต...")
	_init_world_preferences()
	world_root = Node3D.new()
	world_root.name = "ExploreWorldRoot"
	add_child(world_root)
	_setup_lighting_and_camera()
	await tree.process_frame

	if progress_cb.is_valid(): progress_cb.call(0.24, "กำลังสร้างท่าเรือ ป่ามรกต และน้ำตก...")
	await tree.process_frame
	_build_part1_chunk_harbor_meadow()
	await tree.process_frame

	if progress_cb.is_valid(): progress_cb.call(0.50, "กำลังอัญเชิญ NPC และจุดโต้ตอบในโลก...")
	await tree.process_frame
	_spawn_camp_npcs()
	_register_world_interactables()
	_cache_world_occluder_aabbs()
	_spawn_local_hero()
	_collect_omni_lights()
	AudioServer.set_bus_mute(0, false)
	# Open-World uses 100% analytic/NavGrid collision (0 PhysicsBody3D/2D nodes) -> disable idle physics ticks!
	PhysicsServer3D.set_active(false)
	PhysicsServer2D.set_active(false)
	RigLoader.reset_xray_strength()
	GothicCombatOverlay.reset_static_state()
	BiomeKit.sync_time_weather_materials(0.0, 0.0, 0.0)
	await tree.process_frame

	if progress_cb.is_valid(): progress_cb.call(0.68, "กำลังเตรียมเสียงบรรยากาศและดนตรีประกอบ...")
	await tree.process_frame
	var pref_mute_async: bool = bool(SharedProfile.load_profile().get("audio_muted", false))
	audio_mgr = ExploreAudio.new()
	add_child(audio_mgr)
	if pref_mute_async:
		audio_mgr.set_muted(true)
	await tree.process_frame

	if progress_cb.is_valid(): progress_cb.call(0.84, "กำลังเตรียมระบบต่อสู้ มอนสเตอร์ และหุ่นรูน...")
	await tree.process_frame
	_build_hud()
	combat = CombatBridge.new()
	combat.setup(world_root, overlay_layer, ui_layer, hero_pos, _on_combat_slot, _on_combat_mech, _on_combat_class_switch)
	if pref_mute_async:
		combat.sync_audio_muted(true)
	combat.on_pvp_exit_cb = Callable(self, "_exit_pvp_mode")
	combat._on_slot_hold_cb = Callable(self, "_on_hud_slot_hold")
	combat.set_quest_nav_callback(Callable(self, "_on_quest_navigate"))
	if combat.skill_vfx_3d != null and cam != null and combat.skill_vfx_3d.has_method("prewarm_web_shaders"):
		combat.skill_vfx_3d.call("prewarm_web_shaders", cam)
	var pref_t2: Dictionary = SharedProfile.load_profile()
	var ov_t2: String = str(pref_t2.get("touch_ui_override", ""))
	touch_ui_mode = (ov_t2 == "touch") if (ov_t2 == "touch" or ov_t2 == "pc") else MobileRovScript.detect_mobile_device()
	target_zoom = CAM_ZOOM_MOB_DEF if touch_ui_mode else CAM_ZOOM_PC_DEF
	if cam != null:
		cam.size = target_zoom
	_setup_mobile_rov_controls()
	pc_scheme = combat._pc_scheme
	combat.sync_key_labels(pc_scheme)
	char_modal = CharModalScript.new()
	char_modal.setup(modal_layer, combat, _on_char_gear_changed, _on_char_stats_changed, _on_char_modal_closed, _open_craft_modal)
	starter_wizard = StarterWizardScript.new()
	starter_wizard.setup(modal_layer, combat, _on_starter_wizard_confirmed, _on_char_modal_closed)
	craft_modal = CraftModalScript.new()
	craft_modal.setup(modal_layer, combat, _on_craft_item_unlocked, _on_char_modal_closed, _on_char_gear_changed)
	title_overlay = TitleOverlayScript.new()
	title_overlay.setup(modal_layer, combat, _on_title_enter_world, _open_pvp_3d_arena_scene)
	await tree.process_frame

	if progress_cb.is_valid(): progress_cb.call(0.92, "กำลังเตรียมโมเดลมอนสเตอร์และบอส...")
	var pw_ram_a: float = PerfProfile.get_physical_ram_gb()
	if combat != null and combat.has_method("get_prewarm_monster_glb_paths") and (pw_ram_a <= 0.1 or pw_ram_a >= 3.5):
		var pw_paths: Array[String] = combat.call("get_prewarm_monster_glb_paths") as Array[String]
		var pw_i: int = 0
		for gp in pw_paths:
			RigLoader.load_gltf_packed(gp)
			pw_i += 1
			if (pw_i % 3) == 0:
				await tree.process_frame
	if progress_cb.is_valid(): progress_cb.call(0.96, "กำลังปรับแต่งกราฟิกและเปิดประตูสู่โลก...")
	await tree.process_frame
	_finish_world_boot_common(true)
	if progress_cb.is_valid(): progress_cb.call(1.0, "พร้อมออกผจญภัย!")


func _exit_tree() -> void:
	if combat != null and combat._dirty_save:
		combat.save_progress()
	SharedProfile.flush_pending_io()
	BiomeKit.clear_static_caches()
	RigLoader.clear_non_hero_caches(false)
	ShaderBank.clear_static_caches()


func _on_viewport_size_changed() -> void:
	## Re-sync HUD clearance, HiDPI 3D render scaling cap (incl. iPhone 15/16 Pro), and centered modals cleanly on resize / F11!
	var vp: Viewport = get_viewport()
	if vp != null and (quality_tier != PerfProfile.Tier.HIGH_PC or PerfProfile.is_native_mobile()):
		var base_sc: float = float(perf_preset.get("scaling_3d", 0.88))
		vp.scaling_3d_scale = PerfProfile.compute_mobile_3d_scale(quality_tier, base_sc)
	_sync_mobile_ui_layout()
	if dungeon_modal_open and dungeon_modal != null:
		dungeon_modal.reset_size()
	var safe_s: Dictionary = _get_hud_safe_insets(touch_ui_mode)
	if char_modal != null:
		char_modal.sync_layout(touch_ui_mode, _font_scale, safe_s)
	if starter_wizard != null:
		starter_wizard.sync_layout(touch_ui_mode, _font_scale, safe_s)
	if craft_modal != null:
		craft_modal.sync_layout(touch_ui_mode, _font_scale, safe_s)
	if title_overlay != null:
		title_overlay.sync_layout(touch_ui_mode, _font_scale, safe_s)


func _setup_lighting_and_camera() -> void:
	env_node = WorldEnvironment.new()
	env_res = Environment.new()
	env_res.background_mode = Environment.BG_COLOR
	env_res.background_color = Color(0.14, 0.24, 0.28)
	env_res.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env_res.ambient_light_color = Color(0.38, 0.58, 0.74) # True Cool Studio Ghibli Sky-Blue-Teal Shadow Ambient!
	env_res.ambient_light_energy = 0.44
	env_res.tonemap_mode = Environment.TONE_MAPPER_ACES
	env_res.tonemap_exposure = 1.00
	env_res.adjustment_enabled = true
	env_res.adjustment_saturation = 0.96
	# Filmic Softlight Bloom so lanterns, torches, campfire, runes & rift portal radiate lush organic halos!
	env_res.glow_enabled = true
	env_res.glow_normalized = true
	env_res.glow_intensity = 0.42
	env_res.glow_strength = 0.85
	env_res.glow_bloom = 0.08
	env_res.glow_hdr_threshold = 1.08
	env_res.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	# Subtle Cool-Tinted Atmospheric Depth Fog for Studio Ghibli aerial perspective on the 8m mountain & distant cliffs!
	env_res.fog_enabled = true
	env_res.fog_mode = Environment.FOG_MODE_DEPTH
	env_res.fog_light_color = Color(0.56, 0.72, 0.78)
	env_res.fog_light_energy = 0.72
	env_res.fog_depth_begin = 64.0
	env_res.fog_depth_end = 132.0
	env_res.fog_density = 0.16
	env_node.environment = env_res
	add_child(env_node)

	sun_light = DirectionalLight3D.new()
	# Dramatic Golden-Hour Sideways Cross-Light (~83 deg off 45-deg camera!) -> casts LONG diagonal shadows showing TRUE 10m tree height!
	sun_light.rotation_degrees = Vector3(-34.0, -38.0, 0.0)
	sun_light.light_color = Color(1.00, 0.93, 0.80) # Balanced Warm Golden Afternoon Sun!
	sun_light.light_energy = 0.94
	sun_light.shadow_enabled = true
	sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	# Camera sits 48m from hero (visible ground spans 36..64m from camera) -> 92m covers hero + entire viewport + Vista Mode!
	sun_light.directional_shadow_max_distance = 92.0
	sun_light.shadow_bias = 0.05
	sun_light.shadow_normal_bias = 1.6
	add_child(sun_light)

	cam_pivot = Node3D.new()
	cam_pivot.rotation_degrees = Vector3(CAM_PITCH_DEG, CAM_YAW_DEG, 0.0)
	cam_pivot.position = Vector3(hero_pos.x, ChunkData.sample_walkable_y(hero_pos.x, hero_pos.y), hero_pos.y)
	add_child(cam_pivot)

	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = target_zoom
	cam.position = Vector3(0.0, 0.0, 48.0)
	cam.near = 0.5
	cam.far = 140.0
	cam_pivot.add_child(cam)
	cam.current = true


func _build_part1_chunk_harbor_meadow() -> void:
	## Build Chunk (0, 0): Emerald Harbor Outpost, 6.5m Drivable Highway, Wooden Pier, Dark-Jungle Edge & Monster Zone Landmarks!
	ChunkData.clear_colliders()
	BiomeKit.begin_world_batch()

	var maps: Dictionary = ChunkData.generate_chunk_textures(128 if PerfProfile.is_native_mobile() else 256)
	var ter: Dictionary = BiomeKit.build_chunk_terrain(world_root, maps)
	terrain_mat = ter["mat"] as ShaderMaterial

	var wat: Dictionary = BiomeKit.build_emerald_bay_water(world_root)
	water_mat = wat["mat"] as ShaderMaterial

	# 1. Modular Wooden Harbor Pier (with Boat-Boarding Steps & Rope Handrails) + Camp Rest Bay (with Canvas Tent!)
	pier_node = BiomeKit.build_wooden_harbor_pier(world_root)
	camp_node = BiomeKit.build_camp_outpost(world_root)
	# 1B. Deep Dark-Jungle Boss Dimensional Rift Portal + Sky-Piercing Vertical Light Pillar!
	rift_pack = BiomeKit.build_dimensional_rift(world_root, ChunkData.RIFT_PORTAL_POS)
	# 1C. Phase-2 Style PvP-Ready Part 1 Battle Arenas (Sunlit East Glade Terrace, Dark Jungle Temple Courtyard & Coastal Cove!)
	p1_arenas_pack = BiomeKit.build_part1_battle_arenas(world_root)

	# 2. Directional Wooden Territorial Signposts on open trail clearings pointing straight into each Monster Zone!
	var sign_spots: Array = [
		[Vector2( 11.4, -7.8), Color(0.92, 0.90, 0.34), ChunkData.MEADOW_ARENA_POS], # -> East Glade Terrace Arena Lv.1-5!
		[Vector2( -9.6, -3.4), Color(0.28, 0.88, 0.62), ChunkData.JUNGLE_ARENA_POS], # -> Dark Jungle Temple Arena Lv.6-12!
		[Vector2( -6.8, 13.8), Color(0.32, 0.84, 0.96), ChunkData.LAGOON_ARENA_POS], # -> Coastal Battle Cove Lv.4-8!
	]
	for ss in sign_spots:
		var sp2: Vector2 = ss[0] as Vector2
		var sy: float = ChunkData.sample_terrain_y(sp2.x, sp2.y)
		BiomeKit.build_zone_marker_post(world_root, Vector3(sp2.x, sy, sp2.y), ss[1] as Color, ss[2] as Vector2)

	# 3. Hand-Painted Moss-Topped Triplanar Boulders (ZERO car-highway obstruction, ZERO tree overlap + lush Lagoon Shore rocks!)
	var boulders: Array = [
		[Vector2(  4.5,  14.2), 1.05, true],
		[Vector2( -3.8,  16.4), 1.15, true],
		[Vector2(-19.8,  18.6), 1.25, true], # Cleanly outside SW Lagoon Coastal Fence (0% fence clip!)
		[Vector2(-16.2,  22.8), 1.12, true], # Cleanly south of Lagoon Coastal Fence!
		[Vector2( -4.2,  20.6), 0.98, true],
		[Vector2(  3.6, -22.5), 0.92, true], # North Glade backdrop boulder cleanly behind northern fence!
		[Vector2( -9.8,  -2.0), 1.05, true],
		[Vector2(-19.8,  -7.6), 1.16, true], # Outer west rim of Dark Jungle Temple Arena!
		[Vector2(-12.2, -17.4), 1.35, true],
		[Vector2(  7.6, -22.6), 1.18, true], # Cleanly behind North Fence (0% fence clip!)
		[Vector2( 23.8, -11.4), 1.22, true], # Cleanly east of East Glade!
		[Vector2( 17.6,   3.0), 0.95, true], # Cleanly on smoothed Harbor Bay rim (0% highway ZvZ pinch!)
		[Vector2(-21.2,   4.4), 1.25, true], # Cleanly off West Car Highway shoulder!
	]
	for b in boulders:
		var bp: Vector2 = b[0] as Vector2
		if ChunkData.bay_signed_dist(bp.x, bp.y) < 1.8:
			continue
		var by: float = ChunkData.sample_terrain_y(bp.x, bp.y)
		BiomeKit.build_mossy_boulder_cluster(world_root, Vector3(bp.x, by, bp.y), float(b[1]), bool(b[2]))

	# 4A. HERO BONSAI LANDMARK TREES — 2 AGE TIERS (Mature 7.5-9.5m + Mid-Growth Young 4.2-5.2m families!)
	var hero_bonsais: Array = [
		# [pos_xz, bonsai_kind (0=Silver Karst Pine, 1=Ancient Banyan-Bonsai, 2=Golden-Amber, 3=Blossoming), scale, yaw_deg]
		[Vector2(-12.4,   2.4), 0, 1.16,  20.0], # Mature Silver Karst Pine Bonsai overlooking Camp Outpost
		[Vector2(-15.2,   0.8), 0, 0.72, -35.0], # Mid-Growth Young Silver Pine Bonsai beside parent!
		[Vector2(  2.0, -22.2), 3, 1.24, -30.0], # Grand Blossoming Bonsai towering behind the 38m North Battlefield!
		[Vector2( -5.2, -22.4), 3, 0.74,  40.0], # Mid-Growth Blossoming Bonsai framing NW North Glade backdrop!
		[Vector2(-19.2,  14.2), 0, 1.12,  55.0], # Coastal Silver Karst Pine Bonsai cleanly outside Lagoon Cove!
		[Vector2(-17.8, -17.6), 1, 1.32, -25.0], # Grand Ancient Banyan-Bonsai framing NW backdrop of Temple Arena!
		[Vector2(-10.4, -18.8), 1, 0.70,  45.0], # Young Banyan-Bonsai framing NE backdrop of Temple Arena!
		[Vector2( 24.4, -18.4), 2, 1.22, -15.0], # Sunlit Golden-Amber Bonsai framing FAR EAST rim of East Glade Arena!
		[Vector2( 16.4, -22.6), 2, 0.72,  35.0], # Young Golden-Amber Bonsai framing NORTH backdrop!
	]
	for hb in hero_bonsais:
		var bp_h: Vector2 = hb[0] as Vector2
		if ChunkData.bay_signed_dist(bp_h.x, bp_h.y) < 3.0 or ChunkData.dist_to_highway(bp_h.x, bp_h.y) < 4.3:
			continue
		var by_h: float = ChunkData.sample_terrain_y(bp_h.x, bp_h.y)
		BiomeKit.build_bonsai_tree(world_root, Vector3(bp_h.x, by_h, bp_h.y), int(hb[1]), float(hb[2]), float(hb[3]))

	# 4B. RAINFOREST CANOPY TREES — 2 AGE TIERS (Mature 8-11m + Mid-Growth 4.8-5.8m) + 3 Canopy Species Variants!
	var canopy_trees: Array = [
		# Reduced duplicate golden/emerald canopy clones -> replaced with Golden Shower, Pink Tabebuia & Umbrella Rain Trees below!
		[Vector2(-23.0, -18.2), false, 1.26, true,  0],  # Mature Giant Primeval Banyan NW
		[Vector2(-16.2, -22.5), false, 1.18, true,  0],  # Mature Giant Primeval Banyan N-NW
		[Vector2(-26.0,  -8.8), false, 1.15, true,  1],  # Mature Giant Jade-Crown Rainforest Tree W
		[Vector2( -8.4, -22.2), false, 1.12, false, 0],  # Behind North Fence (0% fence clip!)
		[Vector2( -2.8, -23.6), false, 0.68, false, 1],  # Mid-Growth Young Jungle Tree cleanly spaced from Blossoming Bonsai!
		[Vector2(  6.8, -24.2), false, 1.06, false, 0],
		[Vector2(-24.8,  -0.8), false, 1.08, false, 1],
		[Vector2(-23.2,   9.0), false, 1.04, false, 0],
		[Vector2(-19.2,  15.6), false, 0.72, false, 1],  # Mid-Growth Young Coastal Canopy SW
		[Vector2(-20.8, -11.4), false, 1.05, false, 0],
		# Continuous SW & Outer Rim Rainforest Framing Trees
		[Vector2(-28.5,  14.5), false, 1.15, false, 0],
		[Vector2(-26.5,  21.5), false, 1.12, false, 1],
		[Vector2(-19.5,  24.5), false, 1.06, false, 0],
		[Vector2(-30.5,   4.5), false, 1.16, false, 2],
		# Sunlit Golden-Amber Highland Canopy Trees (cleanly clear of North/East Fence!)
		[Vector2( 23.2, -22.2), true,  1.18, false, 0],
		[Vector2( 25.2, -13.6), true,  1.08, false, 0],
	]
	for ct in canopy_trees:
		var cp_t: Vector2 = ct[0] as Vector2
		if ChunkData.bay_signed_dist(cp_t.x, cp_t.y) < 3.0 or ChunkData.dist_to_highway(cp_t.x, cp_t.y) < 4.3:
			continue
		var cy_t: float = ChunkData.sample_terrain_y(cp_t.x, cp_t.y)
		BiomeKit.build_rainforest_canopy_tree(world_root, Vector3(cp_t.x, cy_t, cp_t.y), bool(ct[1]), float(ct[2]), bool(ct[3]), int(ct[4]))

	# 4B2. NEW BOTANICAL VARIETY TREES IN PART 1 (Pink Tabebuia/Sakura, Golden Shower Ratchaphruek, Umbrella Rain Tree — 2 Ages!)
	for nt1 in [
		["sakura",    Vector2(  9.8, -22.0), true,  1.06,  20.0], # Pink Tabebuia framing NORTH backdrop of East Glade Arena!
		["sakura",    Vector2( -0.6, -24.8), false, 0.96, -25.0], # Young Mid-Growth Pink Tabebuia!
		["golden",    Vector2( 14.5, -23.4), true,  1.08,  15.0], # Mature Golden Shower Ratchaphruek NE!
		["golden",    Vector2( 24.6, -12.4), false, 0.96, -18.0], # Young Golden Shower East Meadow (100% clear of Glade SE corner!)
		["raintree",  Vector2( 23.0, -14.2), true,  1.06,  10.0], # Broad Umbrella Rain Tree framing EAST edge of Glade Arena!
		["raintree",  Vector2(-21.2,  -3.2), false, 0.96, -22.0], # Young Umbrella Rain Tree on West Jungle Edge!
	]:
		var ntp: Vector2 = nt1[1] as Vector2
		if ChunkData.bay_signed_dist(ntp.x, ntp.y) < 2.6 or ChunkData.dist_to_highway(ntp.x, ntp.y) < 4.2:
			continue
		var ntk: String = str(nt1[0])
		if ntk == "sakura":
			BiomeKit.build_pink_tabebuia_tree(world_root, Vector3(ntp.x, 0.0, ntp.y), bool(nt1[2]), float(nt1[3]), float(nt1[4]))
		elif ntk == "golden":
			BiomeKit.build_golden_shower_tree(world_root, Vector3(ntp.x, 0.0, ntp.y), bool(nt1[2]), float(nt1[3]), float(nt1[4]))
		elif ntk == "raintree":
			BiomeKit.build_rain_tree_umbrella(world_root, Vector3(ntp.x, 0.0, ntp.y), bool(nt1[2]), float(nt1[3]), float(nt1[4]))

	# 4C. SLENDER TROPICAL TREE-FERNS / JUNGLE PALMS — moved cleanly behind the 38m Northern Battlefield!
	for pf in [
		[Vector2(-16.0,  -3.6), 1.08, -25.0], # Mature
		[Vector2(-10.8, -22.8), 1.06,  15.0], # Mature behind North Fence (cleanly spaced from Canopy Tree!)
		[Vector2( -6.8, -22.0), 0.62, -55.0], # Mid-Growth Young Palm behind North Fence!
		[Vector2(  4.8, -22.6), 0.98, -45.0], # Mature behind North Glade Fence!
		[Vector2( 23.4,  -6.2), 0.66, 120.0], # Mid-Growth Young Palm!
	]:
		var pp: Vector2 = pf[0] as Vector2
		if ChunkData.bay_signed_dist(pp.x, pp.y) < 2.6 or ChunkData.dist_to_highway(pp.x, pp.y) < 4.3:
			continue
		var py: float = ChunkData.sample_terrain_y(pp.x, pp.y)
		BiomeKit.build_tree_fern_palm(world_root, Vector3(pp.x, py, pp.y), float(pf[1]), float(pf[2]))

	# 4D. THAI PAPAYA TREES (6 ต้น: 3 โตเต็มวัย + 3 กลางวัย — ลดความซ้ำให้พันธุ์ไม้ใหม่เด่นขึ้น!)
	for pap_t in [
		# [pos_xz, is_mature, scale]
		[Vector2( -9.0,   9.8), true,  1.04], # Mature Papaya behind Camp Tent (clear of Lagoon Spur!)
		[Vector2( -9.4,   7.4), false, 0.96], # Mid-Growth Young Papaya paired beside it!
		[Vector2( -1.6, -21.8), true,  1.00], # Mature Papaya behind North Glade Fence (0% ranged lane block!)
		[Vector2( -3.2, -22.2), false, 0.92], # Mid-Growth Young Papaya paired beside it!
		[Vector2( 11.8, -22.0), true,  1.02], # Mature Papaya behind East Glade North Fence!
		[Vector2( 13.4, -22.2), false, 0.94], # Mid-Growth Young Papaya paired beside it!
	]:
		var ptp: Vector2 = pap_t[0] as Vector2
		if ChunkData.bay_signed_dist(ptp.x, ptp.y) < 2.0 or ChunkData.dist_to_highway(ptp.x, ptp.y) < 3.9:
			continue
		BiomeKit.build_papaya_tree(world_root, Vector3(ptp.x, 0.0, ptp.y), bool(pap_t[1]), float(pap_t[2]))

	# 4E. COASTAL COCONUT PALMS (ต้นมะพร้าว โตเต็มวัย 3D โค้งรับลม + กลางวัย) spaced cleanly off coastal boulders!
	for coc in [
		# [pos_xz, is_mature, scale, lean_yaw_deg]
		[Vector2( -5.2,  18.4), true,  1.04,  42.0], # Mature 3D Curved Coconut Palm framing EAST shore of Lagoon Cove!
		[Vector2( -6.2,  16.6), false, 0.94,   0.0], # Mid-Growth Young Coconut Palm cleanly outside Lagoon Cove!
		[Vector2( 14.2,   2.8), true,  1.00,  48.0], # Mature 3D Curved Coconut Palm framing smoothed North-East Harbor Shore!
		[Vector2( 17.2,   2.8), false, 0.90,   0.0], # Mid-Growth Young Coconut Palm clear of 9m+ ZvZ boulevard!
		[Vector2(-18.6,  20.6), true,  1.06,  35.0], # Mature 3D Curved Coconut Palm cleanly OUTSIDE SW Lagoon Fence (0% clip!)
		[Vector2(  1.8,  14.2), false, 0.88,   0.0], # Mid-Growth Young Coconut Palm along SW Harbor Bank!
	]:
		var cp_c: Vector2 = coc[0] as Vector2
		if ChunkData.bay_signed_dist(cp_c.x, cp_c.y) < 1.2 or ChunkData.dist_to_highway(cp_c.x, cp_c.y) < 3.9:
			continue
		BiomeKit.build_coconut_palm(world_root, Vector3(cp_c.x, 0.0, cp_c.y), bool(coc[1]), float(coc[2]), float(coc[3]))

	# 5. Tall Hand-Painted Tropical Bamboo Groves — framing the OUTSIDE of East Glade Arena (100% open interior!)
	for bm in [
		[Vector2( 22.4, -11.4), 1.05], # Mature East Glade outer SE frame
		[Vector2( 23.4, -12.6), 0.66], # Mid-Growth Young Bamboo!
		[Vector2( 18.4, -22.2), 1.15], # Mature East Glade outer NE frame
		[Vector2( 11.2, -21.8), 0.68], # Mid-Growth Young Bamboo NW frame!
		[Vector2( 22.8, -19.0), 0.98], # Mature
		[Vector2(  6.2, -21.8), 0.94], # Mature behind North Fence!
		[Vector2( -0.2, -21.8), 0.66], # Mid-Growth Young Bamboo behind North Fence!
	]:
		var bmp: Vector2 = bm[0] as Vector2
		if ChunkData.dist_to_highway(bmp.x, bmp.y) < 4.4:
			continue
		var bmy: float = ChunkData.sample_terrain_y(bmp.x, bmp.y)
		BiomeKit.build_bamboo_grove(world_root, Vector3(bmp.x, bmy, bmp.y), float(bm[1]))

	# 6. Well-Spaced Splatmap-Aware Painted 2.5D Tropical Bushes (40 max + >=2.4m spacing -> ZERO cluttered fern pileups!)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20260701
	var placed: int = 0
	var bush_pts: Array[Vector2] = []
	for _i in range(260):
		if placed >= 40:
			break
		var bx: float = rng.randf_range(-27.0, 26.0)
		var bz: float = rng.randf_range(-25.0, 23.0)
		var bp_2 := Vector2(bx, bz)
		var too_close_b: bool = false
		for obp in bush_pts:
			if bp_2.distance_to(obp) < 2.45:
				too_close_b = true; break
		if too_close_b:
			continue
		var nav: String = ChunkData.get_nav_kind(bx, bz)
		if nav != "land":
			continue
		if ChunkData.bay_signed_dist(bx, bz) < 3.4:
			continue
		if ChunkData.dist_to_highway(bx, bz) < 4.2:
			continue
		# Keep Camp Rest Bay clearing, the ENTIRE 38m Northern Battlefield & Lagoon Coastal Cove 100% open for 10-player ranged combat!
		if Vector2(bx + 3.0, bz - 8.4).length() < 5.8:
			continue
		if bx > -18.5 and bx < 22.0 and bz > -20.8 and bz < -5.2:
			continue
		if Vector2(bx, bz).distance_to(ChunkData.LAGOON_ARENA_POS) < ChunkData.LAGOON_ARENA_R + 0.8:
			continue
		if Vector2(bx, bz).distance_to(ChunkData.RIFT_PORTAL_POS) < 3.6:
			continue
		var near_sign: bool = false
		for ss_c in sign_spots:
			if Vector2(bx, bz).distance_to(ss_c[0] as Vector2) < 2.5:
				near_sign = true; break
		if near_sign:
			continue
		# Don't bury puddle centers completely — hug puddle rims nicely!
		if ChunkData.puddle_factor(bx, bz) > 0.55:
			continue
		var by: float = ChunkData.sample_terrain_y(bx, bz)
		var dj: float = ChunkData.dark_jungle_factor(bx, bz)
		var d_bay: float = ChunkData.bay_signed_dist(bx, bz)
		var kind: int = 2 # Woodland Fern + Wildflowers in sunlit meadow
		var layers: int = 2
		var sc: float = rng.randf_range(0.76, 1.12)
		if d_bay < 5.2:
			kind = 1 # Tall Broad Elephant-Ear + Swamp Reeds hugging shoreline!
			layers = 3
			sc = rng.randf_range(0.90, 1.25)
		elif dj > 0.35:
			kind = 0 if (rng.randf() < 0.65) else 1 # Giant Ferns & Monstera thickets in Dark Jungle!
			layers = 3
			sc = rng.randf_range(0.95, 1.32)
		elif rng.randf() < 0.28:
			kind = 0
			layers = 2
		if rng.randf() < 0.56:
			# Mix in the 6 new lush hand-painted shrubs (Hibiscus, Alpine Berry, Bird's-Nest Fern, Dwarf Bamboo, Pink Azalea!)
			var sk: int = 2 if dj > 0.35 else ([0, 1, 4, 5, 2][rng.randi() % 5])
			BiomeKit.build_variety_shrub(world_root, Vector3(bx, by, bz), sk, rng.randf_range(0.84, 1.24), false)
		else:
			BiomeKit.build_painted_foliage_bush(world_root, Vector3(bx, by, bz), kind, sc, layers)
		bush_pts.append(bp_2)
		placed += 1

	# 7. Hand-Painted Floating Water-Lily & Pink Lotus Patches (clean clearance from Pier Pilings + varied scales!)
	for lp in [
		[Vector2(10.5,  13.8), 1.02],
		[Vector2(14.8,  16.4), 0.78],
		[Vector2( 6.8,  17.2), 0.94],
		[Vector2(18.6,   1.8), 0.72],
		[Vector2(23.2,   7.5), 1.18],
		[Vector2(12.2,  19.8), 0.86],
		[Vector2( 2.8,  21.5), 0.68],
		[Vector2(22.4,  13.4), 0.90],
	]:
		var lpos: Vector2 = lp[0] as Vector2
		if lpos.x > ChunkData.PIER_MIN_X - 1.5 and lpos.x < ChunkData.PIER_MAX_X + 1.8 and lpos.y > ChunkData.PIER_MIN_Z - 2.0 and lpos.y < ChunkData.PIER_MAX_Z + 2.0:
			continue
		BiomeKit.build_lotus_patch(world_root, Vector3(lpos.x, ChunkData.WATER_LEVEL_Y + 0.035, lpos.y), float(lp[1]))

	# 7B. Rich Diverse Small/Medium/Large Grass & Wildflower Tufts (9 distinct hand-painted species across Part 1!)
	var grng := RandomNumberGenerator.new()
	grng.seed = 884422
	var g_placed: int = 0
	var g_pts: Array[Vector2] = []
	for _gi in range(480):
		if g_placed >= 92:
			break
		var gx: float = grng.randf_range(-24.5, 24.5)
		var gz: float = grng.randf_range(-22.0, 20.5)
		if ChunkData.get_nav_kind(gx, gz) != "land":
			continue
		if ChunkData.bay_signed_dist(gx, gz) < 1.8:
			continue
		if ChunkData.dist_to_highway(gx, gz) < 3.4:
			continue
		if ChunkData.puddle_factor(gx, gz) > 0.25:
			continue
		if Vector2(gx + 3.0, gz - 8.4).length() < 5.6:
			continue
		if gx > -17.5 and gx < 20.6 and gz > -19.6 and gz < -6.2:
			continue
		if Vector2(gx, gz).distance_to(ChunkData.LAGOON_ARENA_POS) < ChunkData.LAGOON_ARENA_R - 0.5:
			continue
		var gp2 := Vector2(gx, gz)
		var clash_g: bool = false
		for og in g_pts:
			if gp2.distance_to(og) < 1.35:
				clash_g = true; break
		if clash_g:
			continue
		var gy: float = ChunkData.sample_terrain_y(gx, gz)
		BiomeKit.build_meadow_grass_tuft(Vector3(gx, gy, gz), grng.randf_range(0.74, 1.28), grng.randf_range(0.0, 360.0))
		g_pts.append(gp2)
		g_placed += 1

	# 7C. AAA Living Emerald Bay Aquatic Ecosystem:
	#     - Arched Stilt-Root Mangrove Trees — 2 AGE TIERS (Mature + Mid-Growth Young wading side-by-side!)
	for mg in [
		[Vector2(21.4,  2.0), 1.05,  25.0], # Mature East Bay Mangrove Flank
		[Vector2(23.4,  3.8), 0.66, -20.0], # Mid-Growth Young East Bay Mangrove!
		[Vector2( 1.2, 19.4), 1.10, -35.0], # Mature South-West Lagoon Mangrove
		[Vector2( 3.2, 19.8), 0.65,  50.0], # Mid-Growth Young SW Lagoon Mangrove!
		[Vector2(-0.4, 23.6), 1.02,  65.0], # Mature Far SW Mangrove Cove (100% clear sightline of Lagoon Coastal Arena!)
	]:
		BiomeKit.build_mangrove_water_tree(world_root, mg[0] as Vector2, float(mg[1]), float(mg[2]))

	#     - Giant Victoria Amazonica Water-Lily Pads (kind 0) + Floating Duckweed & Golden Water-Poppy Mats (kind 3)!
	for aq_f in [
		[Vector2( 8.6, 15.2), 0, 1.04], # Giant Victoria Lily Pads south of pier!
		[Vector2(19.6, 16.8), 0, 1.08],
		[Vector2(21.8,  5.6), 0, 0.94],
		[Vector2( 4.6, 18.6), 0, 0.98],
		[Vector2( 3.0, 14.4), 3, 0.85], # Floating Duckweed & Golden Water-Poppy Mats in quiet shore coves (pier flank kept clean!)
		[Vector2(17.4,  2.8), 3, 0.90],
		[Vector2( 0.4, 17.4), 3, 0.88],
	]:
		var afp: Vector2 = aq_f[0] as Vector2
		BiomeKit.build_aquatic_prop(world_root, Vector3(afp.x, ChunkData.WATER_LEVEL_Y + 0.03, afp.y), int(aq_f[1]), float(aq_f[2]))

	#     - Tall Graceful Papyrus Umbrella Reeds & Blooming Blue/Gold Water Iris (kind 1) in shallow water banks!
	for pap in [
		[Vector2( 6.8, 12.2), 0.94],
		[Vector2(14.8,  2.6), 1.00],
		[Vector2( 2.2, 16.4), 0.98],
		[Vector2(19.6,  0.4), 0.94],
		[Vector2(-1.8, 18.8), 0.98],
		[Vector2( 9.8,  4.2), 0.92],
	]:
		var pp2: Vector2 = pap[0] as Vector2
		var ppy: float = maxf(ChunkData.WATER_LEVEL_Y - 0.14, ChunkData.sample_terrain_y(pp2.x, pp2.y))
		BiomeKit.build_aquatic_prop(world_root, Vector3(pp2.x, ppy, pp2.y), 1, float(pap[1]))

	#     - Proportional Thai Floating Water-Hyacinth Mats (ผักตบชวา) + Blooming Pink & White-Gold Lotus (clean breathing room!)
	for lh in [
		# Balanced Floating Thai Water-Hyacinth Mats with clear emerald water breathing room!
		[Vector2( 5.8, 14.2), 0, 0.96], # Large Water-Hyacinth Mat south-west of pier!
		[Vector2(13.8,  3.1), 0, 0.88], # Large Water-Hyacinth Mat north of pier (clear of rope rail!)
		[Vector2( 3.0, 17.2), 0, 1.00], # Large Water-Hyacinth Mat near SW Mangrove!
		[Vector2(19.6,  3.8), 0, 0.92], # Large Water-Hyacinth Mat near East Mangrove!
		[Vector2(-0.8, 20.6), 0, 0.98], # Large Water-Hyacinth Mat in SW Lagoon Cove!
		[Vector2(10.6, 13.4), 1, 0.88], # Drifting Water-Hyacinth drifting past pier flank
		[Vector2(16.8,  3.0), 1, 0.90],
		[Vector2(20.0, 14.4), 1, 0.88],
		[Vector2(22.2,  9.2), 1, 0.92],
		# Blooming Pink & White-Gold Sacred Lotus Clusters (proportional to hero & rowboat!)
		[Vector2(11.8, 15.6), 2, 0.98], # Blooming Pink Lotus + Buds!
		[Vector2(17.2, 16.2), 3, 0.98], # Blooming White-Gold Lotus + Bud (cleanly clear of Rowboat!)
		[Vector2(21.4,  7.4), 2, 0.94], # Blooming Pink Lotus near East Bay!
		[Vector2( 7.2, 18.2), 3, 0.98], # Blooming White-Gold Lotus SW!
		[Vector2(14.6, 18.6), 2, 0.96], # Blooming Pink Lotus South!
		[Vector2(18.8,  1.2), 3, 0.88], # Blooming White-Gold Lotus North-East!
	]:
		var lhp: Vector2 = lh[0] as Vector2
		BiomeKit.build_lotus_hyacinth_prop(world_root, Vector3(lhp.x, ChunkData.WATER_LEVEL_Y, lhp.y), int(lh[1]), float(lh[2]))

	#     - Submerged Swaying Dark-Emerald Underwater Seagrass (kind 2) + Organic Seabed Rocks + Swimming Bay Fish School!
	for sg in [
		[Vector2( 8.6, 12.6), 0.95], [Vector2(11.6, 11.0), 0.88], [Vector2(13.8,  5.6), 0.92],
		[Vector2( 4.6, 16.2), 0.96], [Vector2(16.4,  4.2), 0.85], [Vector2( 9.6, 16.2), 1.02],
		[Vector2(19.0, 11.8), 0.90], [Vector2(14.8, 13.8), 0.94],
	]:
		var sgp: Vector2 = sg[0] as Vector2
		var sgy: float = minf(ChunkData.sample_terrain_y(sgp.x, sgp.y), ChunkData.WATER_LEVEL_Y - 0.55)
		BiomeKit.build_aquatic_prop(world_root, Vector3(sgp.x, sgy, sgp.y), 2, float(sg[1]))
	BiomeKit.build_underwater_seabed_rocks(world_root)
	BiomeKit.build_swimming_fish_school(world_root)

	# 8. Real Forest Floor Life (Sittable 3D Mossy Logs, Mossy Stumps, Side-Trunk Berry Shrubs & Wild Banana/Heliconia!)
	sit_spots.clear()
	sit_spots.append({
		"pos": BENCH_POS,
		"stand_pos": Vector2(-1.0, 9.02),
		"face_yaw": (CAMPFIRE_POS - BENCH_POS).angle(),
		"seat_y_off": 0.35,
		"prompt": "[E] นั่งผิงไฟ",
		"sitting_prompt": "กำลังนั่งผิงไฟ · กด [E] หรือเดินเพื่อลุก",
	})
	# 3 Handcrafted 3D Mossy Sittable Forest Logs tucked cleanly at the perimeter of each Part 1 Arena!
	for sl in [
		[Vector2( -7.4,  -9.6), 34.0, 1.02, ChunkData.RIFT_PORTAL_POS], # Temple Arena East Overlook Log (cleanly clear of cover pillar!)
		[Vector2(-19.2, -13.6), -24.0, 1.06, ChunkData.RIFT_PORTAL_POS], # Deep Dark Jungle overlook log (flat walkable ground, outside Rift 4.1m trigger!)
		[Vector2( 14.6, -19.2),  6.0, 0.98, ChunkData.MEADOW_ARENA_POS], # East Glade Arena North Fence Overlook Log!
	]:
		sit_spots.append(BiomeKit.build_sittable_forest_log(world_root, sl[0] as Vector2, float(sl[1]), float(sl[2]), sl[3] as Vector2))

	# Lush Perimeter Shrubs hugging the North Battlefield Backdrop Fence & Lagoon Cove Rim (0% interior obstruction!)
	for p1s in [
		[Vector2(-6.2, -21.2), 5, 1.02], [Vector2( 0.2, -21.2), 0, 1.00], # North Glade Backdrop Shrubs
		[Vector2( 5.0, -21.2), 1, 0.98], [Vector2(10.2, -21.2), 4, 0.96], # Center-North Backdrop
		[Vector2(15.2, -21.2), 5, 1.02], [Vector2(21.6, -19.6), 0, 0.98], # East Glade Backdrop
		[Vector2(-7.6,  -6.2), 2, 1.04], [Vector2(-19.2, -6.2), 2, 1.02], # Dark Jungle Temple Rim Bird's-Nest Ferns!
		[Vector2(-4.8,  19.2), 0, 0.98], [Vector2(-18.6, 16.4), 5, 0.98], # Lagoon Coastal Cove Outer Rim!
	]:
		var p1sp: Vector2 = p1s[0] as Vector2
		BiomeKit.build_variety_shrub(world_root, Vector3(p1sp.x, 0.0, p1sp.y), int(p1s[1]), float(p1s[2]), false)

	var forest_life: Array = [
		# [pos_xz, kind (1=Berry Shrub, 2=Mushroom Stump, 3=Banana/Heliconia), scale]
		[Vector2( -6.8,  -1.2), 2, 0.95], # Cute Mossy Mushroom Stump near Camp path
		[Vector2(-18.6,  -4.2), 2, 1.04], # Outside SW Temple Arena rim
		[Vector2(  4.2, -21.6), 2, 0.92], # Behind North Battlefield Fence!
		[Vector2( -2.2, -21.4), 1, 0.95], # Behind North Battlefield Fence!
		[Vector2(  9.2, -21.4), 1, 0.92],
		[Vector2( -7.4,  10.8), 1, 0.98],
		[Vector2( 22.0, -16.2), 1, 1.02],
		[Vector2( -7.2, -21.6), 3, 1.06], # Outer North Jungle Banana Clump!
		[Vector2( -5.8, -21.8), 3, 0.68],
		[Vector2(-18.6,  -1.6), 3, 1.08], # Outer West Dark Jungle Banana!
		[Vector2( -3.8, -22.0), 3, 1.04], # Behind North Glade Fence!
		[Vector2(  1.8, -22.2), 3, 0.98],
		[Vector2( 22.4, -19.2), 3, 1.04], # Outside East Glade NE!
		[Vector2( 17.6, -21.8), 3, 1.00], # Behind East Glade North Fence!
		[Vector2(-10.6,  10.8), 3, 1.02], # Camp Papaya Garden Banana!
		[Vector2( -2.2,  14.6), 3, 0.92], # SW Shore Banana!
	]
	for fl in forest_life:
		var fp: Vector2 = fl[0] as Vector2
		if ChunkData.bay_signed_dist(fp.x, fp.y) < 2.2:
			continue
		if ChunkData.dist_to_highway(fp.x, fp.y) < 4.2:
			continue
		var fy: float = ChunkData.sample_terrain_y(fp.x, fp.y)
		BiomeKit.build_forest_prop(world_root, Vector3(fp.x, fy, fp.y), int(fl[1]), float(fl[2]))

	# 9. Real Tropical Riverbank & Shoreline Life (Cattails/ธูปฤาษี, Driftwood+Pebbles, Water-Hyacinth/ผักตบชวา, Mooring Post+Fish-Trap!)
	var river_life: Array = [
		# [pos_xz, kind (0=Cattails, 1=Driftwood+Pebbles, 2=Marsh Grass+Water-Hyacinth, 3=Mooring Post+Fish-Trap), scale]
		[Vector2(  5.2,  11.6), 3, 0.96], # Rope Mooring Post & Woven Bamboo Fish-Trap right beside Stone Quay!
		[Vector2( 10.6,   3.6), 3, 0.94], # Second Fishing Basket & Post on North Pier Bank!
		[Vector2(  3.2,  13.2), 0, 1.05], # Tall Riverside Cattails hugging Emerald Bay banks!
		[Vector2(  0.4,  15.6), 0, 1.12],
		[Vector2( 12.8,   2.2), 0, 1.08],
		[Vector2( 16.6,   2.2), 0, 1.02],
		[Vector2( -5.2,  19.4), 0, 1.10],
		[Vector2(  1.6,  14.8), 1, 1.05], # Sun-Bleached Driftwood & Wet Mossy Pebbles on shoreline!
		[Vector2( -2.8,  17.8), 1, 1.12],
		[Vector2( 14.5,   1.2), 1, 1.00],
		[Vector2(  4.4,  12.8), 2, 0.98], # Shallow-Water Marsh Grass & Lavender Water-Hyacinth!
		[Vector2( -0.8,  17.2), 2, 1.08],
		[Vector2( 11.8,   3.2), 2, 1.02],
		[Vector2( 19.0,   1.6), 2, 1.05],
		[Vector2( -7.4,  21.2), 2, 1.10],
	]
	for rl in river_life:
		var rp: Vector2 = rl[0] as Vector2
		var ry: float = maxf(ChunkData.WATER_LEVEL_Y - 0.04, ChunkData.sample_terrain_y(rp.x, rp.y))
		BiomeKit.build_riverbank_prop(world_root, Vector3(rp.x, ry, rp.y), int(rl[1]), float(rl[2]))

	# 10. West Highway Roadblock Barricade (East Highway now opens seamlessly into Part 2 Cascade Valley & Mountain!)
	BiomeKit.build_roadblock_barricade(world_root, Vector2(-23.2, 6.8), 76.0)

	# 11. PART 2 SEAMLESS EXPANSION: Emerald Cascade Valley, Arched Bridge, 2-Tier Waterfall, 3-Tier Switchback & Ancient Cavern!
	_build_part2_cascade_valley_and_mountain()

	# Commit ALL batched foliage cards, forest/river props, meadow grass, lotus & contact shadows into GPU MultiMeshes!
	BiomeKit.commit_world_batches(world_root)
	# Rasterize every wooden fence & deck railing into the NavGrid as SOLID lines (single walkability truth).
	ChunkData.bake_fence_mask()
	rain_node = BiomeKit.build_rain_system(world_root)
	wildlife_pack = BiomeKit.build_living_wildlife(world_root)
	atmo_pack = BiomeKit.build_ghibli_atmosphere(world_root)
	click_marker = BiomeKit.build_click_target_marker(world_root)


func _build_part2_cascade_valley_and_mountain() -> void:
	## Seamless Part 2 AAA Overhaul (Chunk 1,0 — x in [24, 77]):
	##   - Continuous Arched Wooden Bridge + Crystal Stream (0% bay-mouth black seam!) + Connected Stepping-Stone Ford Loop!
	##   - 9-METER 3-TIER AMPHITHEATER MOUNTAIN (y = 0.2 -> 3.0 -> 6.0 -> 9.0m!) with ZERO front hills blocking the SE view!
	##   - Mountain Stone Arch Gate + Carved 3D Stone Staircases + Hairpin Lanterns + 6m Cantilevered Sky Viewing Deck!
	##   - Drifting Valley Mist below the 6m-9m Cliffs + Falling Crimson Maple Leaves + 9m Ancient Summit Cavern!
	##   - ALL 4 New 2-Age Tree Species + 3D Papayas, Bananas & 3D Curved Coconuts distributed EVERYWHERE (0% road blocking!)
	bridge_pack = BiomeKit.build_valley_arched_bridge(world_root)
	stream_pack = BiomeKit.build_valley_stream_and_waterfall(world_root)
	gate_pack = BiomeKit.build_mountain_stone_arch_gate(world_root, ChunkData.MOUNTAIN_GATE_POS)
	BiomeKit.build_standalone_waystone(world_root, Vector2(47.6, -7.2))
	stairs_pack = BiomeKit.build_mountain_stone_staircases(world_root)
	sky_deck_pack = BiomeKit.build_sky_viewing_deck(world_root)
	BiomeKit.build_sky_deck_spyglass(world_root)
	BiomeKit.build_mountain_polish_landmarks(world_root)
	cavern_pack = BiomeKit.build_mountain_cavern_entrance(world_root, ChunkData.CAVERN_PORTAL_POS)
	alt_mist_pack = BiomeKit.build_valley_altitude_mist_and_leaves(world_root)

	# Trail Signposts welcoming explorers into Cascade Valley, Ford Loop & 9m Mountain Ascent!
	for ss2 in [
		[Vector2(30.4, -8.8), Color(0.24, 0.90, 0.86), ChunkData.WATERFALL_POOL_POS],
		[Vector2(45.2, -7.6), Color(0.96, 0.56, 0.28), ChunkData.MOUNTAIN_GATE_POS],
	]:
		var sp2: Vector2 = ss2[0] as Vector2
		BiomeKit.build_zone_marker_post(world_root, Vector3(sp2.x, ChunkData.sample_terrain_y(sp2.x, sp2.y), sp2.y), ss2[1] as Color, ss2[2] as Vector2)

	# Sturdy Wooden Cliff Fences — auto-derived from the SAME tier outlines: ONLY where the ground truly drops (>= 1.2m),
	# hugging the rim 0.35m in, flowing straight into the stair parapets & Sky Deck railings (zero gaps, zero flat-grass fencing!)
	for run in ChunkData.compute_cliff_fence_runs():
		BiomeKit.build_wooden_cliff_fence(world_root, run as Array)

	# 2 Sittable 3D Mossy Forest Logs (Waterfall Overlook + 6m Sky-Cliff Terrace Overlook — wide off centerline & rail!)
	for sl2 in [
		[Vector2(32.4, -14.2), 34.0, 1.02, ChunkData.WATERFALL_POOL_POS], # Sit & watch the roaring 2-tier waterfall!
		[Vector2(66.4, -11.6), 8.0, 0.98, Vector2(65.6, 3.0)], # Tier 1 central cove log between Twin Stairs C & B (0% stair touch!)
	]:
		sit_spots.append(BiomeKit.build_sittable_forest_log(world_root, sl2[0] as Vector2, float(sl2[1]), float(sl2[2]), sl2[3] as Vector2))

	# 1. WEEPING EMERALD STREAM WILLOWS (6 ต้น: 3 โตเต็มวัย + 3 กลางวัย ริมลำธาร & แอ่งน้ำตก — เปิดช่องทางหินข้ามลำธาร 100%!)
	for wl in [
		[Vector2(33.2, -17.4), true,  1.08,  20.0],
		[Vector2(31.2, -15.6), false, 0.96, -30.0],
		[Vector2(44.8, -14.8), true,  1.06, -25.0],
		[Vector2(45.8, -12.4), false, 0.94,  35.0],
		[Vector2(32.4,   7.6), true,  1.00,  15.0], # South of 5.5m West Ford Spur (100% open flank lane!)
		[Vector2(45.6,   7.8), false, 0.96, -20.0], # South of 5.5m East Ford Spur (100% open flank exit!)
	]:
		var wp2: Vector2 = wl[0] as Vector2
		BiomeKit.build_willow_tree(world_root, Vector3(wp2.x, 0.0, wp2.y), bool(wl[1]), float(wl[2]), float(wl[3]))

	# 2. MIXED HIGHLAND CONIFERS — Cedars (4) + New Slender Highland Cypresses (4) on Rock Shoulder & Back Ridge (0% repeat fatigue!)
	for cd in [
		[Vector2(57.2, -24.6), false, 0.96, -15.0],
		[Vector2(64.8, -28.2), false, 1.00, -12.0],
		[Vector2(72.6, -29.4), false, 1.00, -18.0],
		[Vector2(54.8, -19.0), true,  1.06,  18.0], # Rock shoulder crest cleanly outside expanded Tier 2!
	]:
		var cp2: Vector2 = cd[0] as Vector2
		BiomeKit.build_mountain_cedar(world_root, Vector3(cp2.x, 0.0, cp2.y), bool(cd[1]), float(cd[2]), float(cd[3]))

	for cy in [
		[Vector2(54.2, -21.0), true,  1.08,  20.0], # Tall Blue-Teal Highland Cypress framing Waterfall Shoulder!
		[Vector2(52.0, -25.2), false, 0.94, -18.0], # Mid-Growth Cypress
		[Vector2(66.8, -29.4), true,  1.12,  15.0], # Back Ridge Spire Silhouette!
		[Vector2(76.4, -26.4), true,  1.06, -22.0], # Tier 2 Far NE corner (shifted clear of expanded Tier 2 & right Cavern torch!)
	]:
		var cyp: Vector2 = cy[0] as Vector2
		BiomeKit.build_highland_cypress_tree(world_root, Vector3(cyp.x, 0.0, cyp.y), bool(cy[1]), float(cy[2]), float(cy[3]))

	# 3. CRIMSON MAPLES (3) + NEW PINK TABEBUIA/SAKURA (3) + GOLDEN SHOWER RATCHAPHRUEK (3) + UMBRELLA RAIN TREE (2)
	for mp in [
		[Vector2(46.2, -11.4), false, 0.96,  35.0], # Flat Valley Floor North of Bridge
		[Vector2(67.8, -14.1), false, 0.92, -15.0], # Tier 1 back wall between Stair C & B (short, below Tier 2 sightline)
		[Vector2(58.8, -21.8), true,  1.04,  30.0], # Expanded Tier 2 far west flank against Rock Shoulder!
	]:
		var mp2: Vector2 = mp[0] as Vector2
		BiomeKit.build_crimson_maple(world_root, Vector3(mp2.x, 0.0, mp2.y), bool(mp[1]), float(mp[2]), float(mp[3]))

	for nt2 in [
		["sakura",   Vector2(46.8, -10.2), true,  1.06, -25.0], # Glowing Pink Sakura beside Arched Bridge & Gate!
		["sakura",   Vector2(59.0, -25.8), true,  1.04,  18.0], # Pink Mountain Sakura framing expanded Tier 2 NW Cavern Sanctuary!
		["sakura",   Vector2(58.8, -18.8), false, 0.94, -20.0], # Mid-Growth Pink Sakura on expanded Tier 2 west wall!
		["golden",   Vector2(27.2,  -0.4), true,  1.06, -20.0], # Golden Shower Ratchaphruek welcoming West Cascade Valley!
		["golden",   Vector2(69.8,   4.8), true,  1.04,  25.0], # Relocated SE of Tier 1 cliff -> 100% clear Mountain Gate & Stair A view!
		["golden",   Vector2(72.6,   4.4), false, 0.92, -15.0], # Young Golden Shower paired on outer SE meadow!
		["raintree", Vector2(28.5,  -7.5), true,  1.08,  12.0], # Broad Umbrella Rain Tree in West Cascade Valley!
		["raintree", Vector2(75.6,   2.2), false, 0.94, -18.0], # Young Umbrella Rain Tree on flat East Meadow below Tier 1!
	]:
		var n2p: Vector2 = nt2[1] as Vector2
		var n2k: String = str(nt2[0])
		if n2k == "sakura":
			BiomeKit.build_pink_tabebuia_tree(world_root, Vector3(n2p.x, 0.0, n2p.y), bool(nt2[2]), float(nt2[3]), float(nt2[4]))
		elif n2k == "golden":
			BiomeKit.build_golden_shower_tree(world_root, Vector3(n2p.x, 0.0, n2p.y), bool(nt2[2]), float(nt2[3]), float(nt2[4]))
		elif n2k == "raintree":
			BiomeKit.build_rain_tree_umbrella(world_root, Vector3(n2p.x, 0.0, n2p.y), bool(nt2[2]), float(nt2[3]), float(nt2[4]))

	# 4. GIANT WATERFALL TREE-FERNS (6 ต้น: 3 โตเต็มวัย + 3 กลางวัย โซนละอองน้ำตก — พื้นราบทั้งหมด slope < 22 deg!)
	for tf in [
		[Vector2(30.0, -12.8), true,  1.06,  20.0],
		[Vector2(31.2, -16.8), false, 0.94, -35.0], # Moved onto flat West Waterfall Bank!
		[Vector2(44.4, -16.0), true,  1.06, -20.0], # Moved onto flat East Waterfall Bank!
		[Vector2(43.2, -10.8), false, 0.92,  40.0],
		[Vector2(35.6,  -9.4), true,  1.00,  15.0],
		[Vector2(45.2, -10.4), false, 0.90, -25.0],
	]:
		var tfp: Vector2 = tf[0] as Vector2
		BiomeKit.build_waterfall_tree_fern(world_root, Vector3(tfp.x, 0.0, tfp.y), bool(tf[1]), float(tf[2]), float(tf[3]))

	# 5. TROPICAL SIGNATURE FLORA IN PART 2 (Balanced — no clone spam, 100% dry flat ground!)
	for pap2 in [
		[Vector2(27.6,  -9.8), true,  1.04], # West Valley Papaya Pair!
		[Vector2(29.2, -11.4), false, 0.94],
		[Vector2(62.2, -26.0), true,  1.02], # Expanded Tier 2 NW back-rim Papaya Pair (100% open PvP center!)
		[Vector2(63.5, -26.2), false, 0.90],
	]:
		var p2p: Vector2 = pap2[0] as Vector2
		BiomeKit.build_papaya_tree(world_root, Vector3(p2p.x, 0.0, p2p.y), bool(pap2[1]), float(pap2[2]))

	for coc2 in [
		[Vector2(31.8,   7.8), true,  1.06,  35.0], # West Stream-Mouth Curved Coconut Pair!
		[Vector2(30.2,   6.4), false, 0.92,   0.0],
		[Vector2(62.2,   6.6), true,  1.04, -35.0], # Relocated SE along coastal grass -> 0% Stair A / Mountain Gate camera occlusion!
		[Vector2(60.4,   7.2), false, 0.90,   0.0], # Paired cleanly clear of East Ford & Gate sightline!
		[Vector2(64.8,   5.8), true,  1.04,  30.0], # Dry Lower Meadow Curved Coconut Pair (0% Gate/Stair A camera ray!)
		[Vector2(66.4,   6.2), false, 0.90,   0.0], # 100% dry coastal grass (0% soaking in bay!)
		[Vector2(30.4, -18.0), true,  1.02,  28.0], # Tropical Waterfall Rim Coconut Pair!
		[Vector2(46.2, -16.8), false, 0.90,   0.0],
	]:
		var c2p: Vector2 = coc2[0] as Vector2
		if ChunkData.bay_signed_dist(c2p.x, c2p.y) < 1.6 or ChunkData.sample_terrain_y(c2p.x, c2p.y) < ChunkData.WATER_LEVEL_Y + 0.14:
			continue
		BiomeKit.build_coconut_palm(world_root, Vector3(c2p.x, 0.0, c2p.y), bool(coc2[1]), float(coc2[2]), float(coc2[3]))

	for ban2 in [
		[Vector2(26.0,  -1.8), 1.06], [Vector2(25.2,  -0.6), 0.68], # West Valley Bananas
		[Vector2(28.4, -11.4), 1.08], # Waterfall Trail Banana
		[Vector2(44.2, -11.6), 1.04], # Valley North Banana (spaced cleanly from Crimson Maple!)
		[Vector2(50.4,   4.2), 1.02], # Lower Mountain Meadow Banana (spaced cleanly from boulder!)
		[Vector2(65.0, -14.1), 0.98], # Tier 1 central cove back-wall Banana (between Stair C & B!)
		[Vector2(60.6, -25.8), 0.72], # Expanded Tier 2 NW rim Banana (spaced cleanly from Pink Sakura!)
	]:
		var bp2: Vector2 = ban2[0] as Vector2
		BiomeKit.build_forest_prop(world_root, Vector3(bp2.x, ChunkData.sample_terrain_y(bp2.x, bp2.y), bp2.y), 3, float(ban2[1]))

	# 5B. NEW VARIETY SHRUBS ON TIER 1, TIER 2 & CASCADE VALLEY (Hibiscus, Alpine Berry, Bird's-Nest Fern, Dwarf Bamboo, Pink Azalea!)
	# Placed strictly along plateau walls & fence corners -> 0% combat lane obstruction, 100% botanical richness!
	for sh2 in [
		[Vector2(64.6, -14.2), 5, 1.02], # Tier 1 central cove Pink Azalea (cleanly clear of Stair C!)
		[Vector2(66.4, -14.3), 1, 0.96], # Tier 1 North Alpine Berry
		[Vector2(68.2, -13.2), 4, 0.94], # Tier 1 Dwarf Mountain Bamboo beside Stair B
		[Vector2(73.2,  -2.6), 5, 0.92], # Tier 1 SE corner Pink Azalea tucked by fence
		[Vector2(58.4, -19.8), 5, 0.96], # Expanded Tier 2 SW Pink Azalea cleanly clear of Stair C & crystal!
		[Vector2(61.8, -26.3), 1, 0.98], # Expanded Tier 2 NW Alpine Berry
		[Vector2(74.8, -21.6), 4, 0.92], # Expanded Tier 2 East Dwarf Bamboo tucked by fence
		[Vector2(30.6,  -1.8), 0, 1.04], # West Valley Hibiscus!
		[Vector2(47.2,  -1.8), 0, 1.00], # East Valley Hibiscus beside Gate approach!
		[Vector2(33.4, -13.4), 2, 1.06], # Waterfall Bird's-Nest Fern!
		[Vector2(44.6, -13.4), 2, 1.02], # East Waterfall Bird's-Nest Fern!
		[Vector2(56.0,   2.8), 0, 1.02], # Meadow Hibiscus below Sky Deck!
		[Vector2(69.2,   2.4), 5, 1.04], # Meadow Azalea below Tier 1 cliff!
	]:
		var s2p: Vector2 = sh2[0] as Vector2
		BiomeKit.build_variety_shrub(world_root, Vector3(s2p.x, 0.0, s2p.y), int(sh2[1]), float(sh2[2]), false)

	# 6. Bamboo Groves (2-Age), Mossy Cliff Boulders, Lush Understory Bushes & Stream-Mouth Aquatic Life!
	for bm2 in [
		[Vector2(27.0, -14.8), 1.08], [Vector2(28.4, -16.2), 0.68],
		[Vector2(47.2, -19.2), 1.10], [Vector2(50.6,  -9.6), 0.98],
		[Vector2(49.4,  -8.4), 0.66], [Vector2(47.8, -13.8), 1.04], # Valley bamboo at the rock-wall foot
	]:
		var b2p: Vector2 = bm2[0] as Vector2
		BiomeKit.build_bamboo_grove(world_root, Vector3(b2p.x, ChunkData.sample_terrain_y(b2p.x, b2p.y), b2p.y), float(bm2[1]))

	for rk2 in [
		[Vector2(28.2,   3.6), 1.05], [Vector2(51.6,   5.8), 1.12], # Framing Ford Meadow & East Ford Trail Rail!
		[Vector2(34.6,   7.2), 1.15], [Vector2(44.2,   7.6), 1.08],
		[Vector2(45.2,  -9.2), 1.16], [Vector2(48.0,  -9.4), 1.14], # Natural mossy rock border sealing East Waterfall dead-end!
		[Vector2(59.8,   2.6), 1.32], [Vector2(70.6,   2.0), 1.38], # Dramatic Cliff-Foot Boulders anchoring the 4m Tier 1 rim!
		[Vector2(74.6,   1.4), 1.22], [Vector2(48.8, -11.4), 1.18], # East cliff-foot + valley pocket boulders
		[Vector2(53.6,   0.6), 1.10], [Vector2(58.4, -26.2), 1.12], # Tier 1 west cliff-foot + expanded Tier 2 NW rim boulders!
		[Vector2(26.0, -21.0), 1.26], # Natural mossy boulder sealing NE map corridor into Waterfall Cliff!
	]:
		var r2p: Vector2 = rk2[0] as Vector2
		BiomeKit.build_mossy_boulder_cluster(world_root, Vector3(r2p.x, ChunkData.sample_terrain_y(r2p.x, r2p.y), r2p.y), float(rk2[1]), true)

	# Stream-Mouth Blooming Lotuses, Water-Hyacinth & Cattails where Crystal Stream meets Emerald Bay!
	for st_aq in [
		[Vector2(35.8,  8.6), 0, 0.96], [Vector2(43.2,  9.0), 1, 0.92],
		[Vector2(37.6, 11.4), 2, 0.98], [Vector2(41.8, 12.0), 3, 0.96],
		[Vector2(36.6, -0.4), 1, 0.84], [Vector2(42.4, -0.5), 0, 0.86],
	]:
		var sap: Vector2 = st_aq[0] as Vector2
		BiomeKit.build_lotus_hyacinth_prop(world_root, Vector3(sap.x, ChunkData.WATER_LEVEL_Y + 0.02, sap.y), int(st_aq[1]), float(st_aq[2]))
	for st_cat in [
		Vector2(34.8, 7.3), Vector2(43.8, 7.3), Vector2(35.6, -9.8), Vector2(43.2, -10.2), Vector2(34.8, -16.2),
	]:
		var cy2: float = maxf(ChunkData.WATER_LEVEL_Y - 0.04, ChunkData.sample_terrain_y(st_cat.x, st_cat.y))
		BiomeKit.build_riverbank_prop(world_root, Vector3(st_cat.x, cy2, st_cat.y), 0, 1.02)

	# Diverse Small/Medium/Large Grass Tufts & Wildflowers across Part 2 Valley + Plateau Edges (all 9 species!)
	var rng2 := RandomNumberGenerator.new(); rng2.seed = 20261213
	var p2_b: int = 0
	for _i in range(380):
		if p2_b >= 96:
			break
		var bx: float = rng2.randf_range(26.0, 75.0)
		var bz: float = rng2.randf_range(-25.2, 10.5)
		var nk2: String = ChunkData.get_nav_kind(bx, bz)
		if nk2 != "land":
			continue
		if ChunkData.stream_signed_dist(bx, bz) < 1.6 or ChunkData.bay_signed_dist(bx, bz) < 1.6:
			continue
		if ChunkData.dist_to_highway(bx, bz) < 3.1:
			continue
		if Vector2(bx, bz).distance_to(ChunkData.CAVERN_PORTAL_POS) < 4.2 or Vector2(bx, bz).distance_to(ChunkData.SKY_DECK_POS) < 3.4:
			continue
		var by: float = ChunkData.sample_terrain_y(bx, bz)
		# On Tier 1 & Tier 2 plateaus, hug the outer perimeter (near fences & walls) so the central PvP arenas stay crisp & open!
		if by > 2.5:
			var tr_here: int = ChunkData.tier_at(bx, bz, 0.05)
			if tr_here == 0:
				continue
			var sdf_t: float = ChunkData.poly_sdf(ChunkData.TIER1_POLY if tr_here == 1 else ChunkData.TIER2_POLY, Vector2(bx, bz))
			if sdf_t < -2.35:
				continue # Leave interior combat arena clean!
		if p2_b % 7 == 0 and by < 1.2:
			BiomeKit.build_variety_shrub(world_root, Vector3(bx, by, bz), [0, 1, 2, 4, 5][rng2.randi() % 5], rng2.randf_range(0.76, 1.06), false)
		else:
			BiomeKit.build_meadow_grass_tuft(Vector3(bx, by, bz), rng2.randf_range(0.74, 1.26), rng2.randf_range(0.0, 360.0))
		p2_b += 1


func _spawn_camp_npcs() -> void:
	## 2 Friendly Living NPCs so Camp & Pier feel warmly inhabited (0 MB extra VRAM — reuses KayKit character rigs!)
	npcs.clear()
	var npc_defs: Array = [
		{
			"id": "somchai",
			"name": "ลุงสมชาย · นายพรานเฝ้าแคมป์",
			"short": "ลุงสมชาย",
			"arch": "barbarian",
			"pos": Vector2(-2.7, 7.1),
			"face_to": CAMPFIRE_POS,
			"dialog": "“ยินดีต้อนรับนักผจญภัย! นั่งพักตรงขอนไม้หรือกองไฟจะช่วยฟื้นเลือดเร็วขึ้น และแตะเสาหินรูน Waystone วาร์ปไปหน้าโซนภารกิจได้ทันที!”",
		},
		{
			"id": "blacksmith",
			"name": "ช่างเหล็กทมิฬ · ช่างตีอาวุธแคมป์",
			"short": "ช่างเหล็กทมิฬ",
			"arch": "knight",
			"weapon": "brass_hammer",
			"is_forge": true,
			"pos": Vector2(2.8, 5.8),
			"face_to": CAMPFIRE_POS,
			"dialog": "“เอาทอง G และหินหลอมที่ล่ามอนได้มาตีบวกอาวุธและชุดเกราะที่นี่ได้เลย! ตีบวกได้สูงสุดถึง +10 ยิ่งบวกสูงออร่าอาวุธยิ่งสว่าง!”",
		},
		{
			"id": "armory",
			"name": "เจ๊มิ้น · ผู้ดูแลคลังอาวุธ",
			"short": "เจ๊มิ้น (คลังอาวุธ)",
			"arch": "cleric",
			"weapon": "cutlass",
			"is_armory": true,
			"pos": ARMORY_NPC_POS,
			"face_to": CAMPFIRE_POS,
			"dialog": "“ชุดหมวก เกราะ รองเท้า และสัตว์เลี้ยงทุกชิ้น ปรับแต่งพลังเวทมนตร์เสริมได้อิสระ ส่วนอาวุธหลักจะเปลี่ยนร่างนักรบและหุ่นรบเหล็กไหลให้เป็นสายนั้นทันที!\nชิ้นที่ปลดล็อกแล้วมาเปลี่ยนที่ร้านเจ๊ได้ตลอดเวลา ส่วนชิ้นที่ยังล็อกให้ไปหลอมที่ช่างเหล็กทมิฬนะ!”",
		},
		{
			"id": "tamaen",
			"name": "ตาแม้น · ชาวประมงอ่าวมรกต",
			"short": "ตาแม้น",
			"arch": "rogue",
			"pos": Vector2(8.0, 6.3),
			"face_to": Vector2(12.0, 9.5),
			"dialog": "“วันนี้ปลากะพงอ่าวมรกตสดๆ เต็มลังเลยเจ้าหนุ่ม!\nเรือพายลุงผูกไว้ตรงบันไดด้านข้างท่าเรือเรียบร้อย\nรอเปิดเส้นทางข้ามเกาะเมื่อไหร่ ลุงจะพาออกเรือไปสำรวจเลย!”",
		},
		{
			"id": "kinn",
			"name": "อาจารย์คิน · นักสำรวจถ้ำโบราณ",
			"short": "อาจารย์คิน",
			"arch": "mage",
			"pos": Vector2(59.4, -17.6),
			"face_to": Vector2(68.5, -24.5),
			"dialog": "“ไต่บันไดหินขึ้นมาถึงยอดผาโบราณได้ยอดเยี่ยมมาก!\nซุ้มหินตรงหน้าคือปากถ้ำคลังแกนเหล็กไหลโบราณ พร้อมให้ท้าดวลบอสแล้ว!”",
		},
	]
	# Handcrafted 3D Camp PvP War Banner ("ธงศึกประลอง PvP") right in Camp Plaza — surfaces 1v1/5v5/20v20 & Online 10v10!
	var wb_y: float = ChunkData.sample_walkable_y(WAR_BANNER_POS.x, WAR_BANNER_POS.y)
	var wb_root := Node3D.new()
	wb_root.name = "CampPvpWarBanner3D"
	wb_root.position = Vector3(WAR_BANNER_POS.x, wb_y, WAR_BANNER_POS.y)
	world_root.add_child(wb_root)
	var wb_base := MeshInstance3D.new()
	var wb_bm := CylinderMesh.new(); wb_bm.top_radius = 0.42; wb_bm.bottom_radius = 0.56; wb_bm.height = 0.24; wb_bm.radial_segments = 8
	wb_base.mesh = wb_bm; wb_base.position = Vector3(0, 0.12, 0)
	var wb_stone := StandardMaterial3D.new(); wb_stone.albedo_color = Color(0.24, 0.22, 0.26); wb_stone.roughness = 0.85
	wb_base.material_override = wb_stone; wb_base.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; wb_root.add_child(wb_base)
	var wb_pole := MeshInstance3D.new()
	var wb_pm := CylinderMesh.new(); wb_pm.top_radius = 0.055; wb_pm.bottom_radius = 0.065; wb_pm.height = 2.65; wb_pm.radial_segments = 8
	wb_pole.mesh = wb_pm; wb_pole.position = Vector3(0, 1.42, 0)
	var wb_iron := StandardMaterial3D.new(); wb_iron.albedo_color = Color(0.32, 0.30, 0.34); wb_iron.metallic = 0.72; wb_iron.roughness = 0.35
	wb_pole.material_override = wb_iron; wb_pole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; wb_root.add_child(wb_pole)
	var wb_bar := MeshInstance3D.new()
	var wb_barm := BoxMesh.new(); wb_barm.size = Vector3(1.10, 0.07, 0.07)
	wb_bar.mesh = wb_barm; wb_bar.position = Vector3(0, 2.38, 0)
	var wb_gold := StandardMaterial3D.new(); wb_gold.albedo_color = Color(0.96, 0.78, 0.26); wb_gold.metallic = 0.78; wb_gold.roughness = 0.28; wb_gold.emission_enabled = true; wb_gold.emission = Color(0.96, 0.74, 0.22); wb_gold.emission_energy_multiplier = 0.65
	wb_bar.material_override = wb_gold; wb_bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; wb_root.add_child(wb_bar)
	var wb_cloth := MeshInstance3D.new()
	var wb_cm := BoxMesh.new(); wb_cm.size = Vector3(0.92, 1.38, 0.05)
	wb_cloth.mesh = wb_cm; wb_cloth.position = Vector3(0, 1.66, 0.04)
	var wb_red := StandardMaterial3D.new(); wb_red.albedo_color = Color(0.76, 0.12, 0.18); wb_red.roughness = 0.62; wb_red.emission_enabled = true; wb_red.emission = Color(0.92, 0.16, 0.22); wb_red.emission_energy_multiplier = 0.45
	wb_cloth.material_override = wb_red; wb_cloth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; wb_root.add_child(wb_cloth)
	var wb_emblem := MeshInstance3D.new()
	var wb_em := BoxMesh.new(); wb_em.size = Vector3(0.34, 0.34, 0.08)
	wb_emblem.mesh = wb_em; wb_emblem.position = Vector3(0, 1.76, 0.06); wb_emblem.rotation_degrees = Vector3(0, 0, 45.0)
	wb_emblem.material_override = wb_gold; wb_emblem.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; wb_root.add_child(wb_emblem)
	var wb_tip := MeshInstance3D.new()
	var wb_tm := CylinderMesh.new(); wb_tm.top_radius = 0.0; wb_tm.bottom_radius = 0.12; wb_tm.height = 0.34; wb_tm.radial_segments = 6
	wb_tip.mesh = wb_tm; wb_tip.position = Vector3(0, 2.86, 0)
	wb_tip.material_override = wb_gold; wb_tip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; wb_root.add_child(wb_tip)
	var wb_shad: MeshInstance3D = _make_blob_shadow_disc()
	wb_shad.name = "WarBannerBlobShadow3D"
	wb_shad.scale = Vector3(0.76, 1.0, 0.76)
	wb_root.add_child(wb_shad)

	for nd in npc_defs:
		var p2: Vector2 = nd["pos"] as Vector2
		var ny: float = ChunkData.sample_walkable_y(p2.x, p2.y)
		var anc := Node3D.new()
		anc.name = "ExploreNPC_" + str(nd["arch"])
		anc.scale = Vector3(ENTITY_SCALE, ENTITY_SCALE, ENTITY_SCALE)
		anc.position = Vector3(p2.x, ny, p2.y)
		var yaw_a: float = ((nd["face_to"] as Vector2) - p2).angle()
		anc.rotation.y = -yaw_a + PI * 0.5
		world_root.add_child(anc)
		ChunkData.add_collider(p2.x, p2.y, 0.45, true)
		var npc_shad: MeshInstance3D = _make_blob_shadow_disc()
		npc_shad.name = "NpcBlobShadow3D"
		anc.add_child(npc_shad)
		var rig: Dictionary = RigLoader.build_hero_rig(str(nd["arch"]), str(nd.get("weapon", "cutlass")), 0, "", "", "", false, false)
		if rig.has("root"):
			anc.add_child(rig["root"] as Node3D)
		npcs.append({
			"id": str(nd["id"]),
			"name": str(nd["name"]),
			"short": str(nd["short"]),
			"is_forge": bool(nd.get("is_forge", false)),
			"is_armory": bool(nd.get("is_armory", false)),
			"pos": p2,
			"anchor": anc,
			"rig": rig,
			"dialog": str(nd["dialog"]),
		})
	_build_blacksmith_anvil_station()
	_build_armory_gear_station()


func _build_blacksmith_anvil_station() -> void:
	## Handcrafted 3D Iron Forging Anvil + Glowing Ember Brazier beside the Camp Blacksmith!
	var ap2 := Vector2(1.8, 5.9)
	var ay: float = ChunkData.sample_walkable_y(ap2.x, ap2.y)
	var root := Node3D.new()
	root.name = "CampBlacksmithForge3D"
	root.position = Vector3(ap2.x, ay, ap2.y)
	world_root.add_child(root)
	ChunkData.add_collider(ap2.x, ap2.y, 0.56)

	var wood_m := StandardMaterial3D.new()
	wood_m.albedo_color = Color(0.28, 0.18, 0.11); wood_m.roughness = 0.88
	var iron_m := StandardMaterial3D.new()
	iron_m.albedo_color = Color(0.20, 0.22, 0.26); iron_m.metallic = 0.72; iron_m.roughness = 0.36
	var ember_m := StandardMaterial3D.new()
	ember_m.albedo_color = Color(1.0, 0.56, 0.16); ember_m.emission_enabled = true
	ember_m.emission = Color(1.0, 0.44, 0.08); ember_m.emission_energy_multiplier = 2.4

	# Heavy Oak Stump Base
	var stump := MeshInstance3D.new()
	var sm := CylinderMesh.new()
	sm.top_radius = 0.32; sm.bottom_radius = 0.38; sm.height = 0.48; sm.radial_segments = 10
	stump.mesh = sm; stump.material_override = wood_m; stump.position = Vector3(0.0, 0.24, 0.0)
	root.add_child(stump)
	# Cast-Iron Anvil Body + Tapered Horn
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = Vector3(0.56, 0.24, 0.30)
	body.mesh = bm; body.material_override = iron_m; body.position = Vector3(0.0, 0.58, 0.0)
	root.add_child(body)
	var horn := MeshInstance3D.new()
	var hm := CylinderMesh.new()
	hm.top_radius = 0.02; hm.bottom_radius = 0.11; hm.height = 0.34; hm.radial_segments = 8
	horn.mesh = hm; horn.material_override = iron_m
	horn.position = Vector3(-0.40, 0.62, 0.0); horn.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	root.add_child(horn)
	# Warm Glowing Coal Brazier Right Beside the Anvil
	var pot := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.26; pm.bottom_radius = 0.20; pm.height = 0.42; pm.radial_segments = 10
	pot.mesh = pm; pot.material_override = iron_m; pot.position = Vector3(0.68, 0.21, -0.32)
	root.add_child(pot)
	var coals := MeshInstance3D.new()
	var cm := SphereMesh.new(); cm.radius = 0.21; cm.height = 0.16; cm.radial_segments = 8; cm.rings = 4
	coals.mesh = cm; coals.material_override = ember_m; coals.position = Vector3(0.68, 0.43, -0.32)
	root.add_child(coals)
	var anvil_shad: MeshInstance3D = _make_blob_shadow_disc()
	anvil_shad.name = "AnvilBlobShadow3D"
	anvil_shad.position = Vector3(0.22, 0.035, -0.10)
	anvil_shad.scale = Vector3(0.86, 1.0, 0.68)
	root.add_child(anvil_shad)


func _build_armory_gear_station() -> void:
	## Handcrafted 3D Camp Armory Chest + Weapon Rack beside เจ๊มิ้น (cleanly clear of Pier ramp x>=3.2!)
	var rp2 := Vector2(2.25, 9.95)
	var ry: float = ChunkData.sample_walkable_y(rp2.x, rp2.y)
	var root := Node3D.new()
	root.name = "CampArmoryStation3D"
	root.position = Vector3(rp2.x, ry, rp2.y)
	root.rotation_degrees.y = -28.0
	world_root.add_child(root)
	ChunkData.add_collider(rp2.x, rp2.y, 0.54)

	var wood_m := StandardMaterial3D.new()
	wood_m.albedo_color = Color(0.32, 0.21, 0.12); wood_m.roughness = 0.84
	var trim_m := StandardMaterial3D.new()
	trim_m.albedo_color = Color(0.76, 0.62, 0.28); trim_m.metallic = 0.62; trim_m.roughness = 0.36
	var rune_m := StandardMaterial3D.new()
	rune_m.albedo_color = Color(0.28, 0.94, 0.80); rune_m.emission_enabled = true
	rune_m.emission = Color(0.22, 0.88, 0.74); rune_m.emission_energy_multiplier = 1.8

	# Iron-Banded Wooden Gear Chest
	var chest := MeshInstance3D.new()
	var cm := BoxMesh.new(); cm.size = Vector3(0.82, 0.46, 0.50)
	chest.mesh = cm; chest.material_override = wood_m; chest.position = Vector3(0.0, 0.23, 0.0)
	root.add_child(chest)
	var lid := MeshInstance3D.new()
	var lm := BoxMesh.new(); lm.size = Vector3(0.86, 0.10, 0.54)
	lid.mesh = lm; lid.material_override = trim_m; lid.position = Vector3(0.0, 0.48, 0.0)
	root.add_child(lid)
	var clasp := MeshInstance3D.new()
	var clm := BoxMesh.new(); clm.size = Vector3(0.14, 0.16, 0.06)
	clasp.mesh = clm; clasp.material_override = rune_m; clasp.position = Vector3(0.0, 0.40, 0.27)
	root.add_child(clasp)
	var arm_shad: MeshInstance3D = _make_blob_shadow_disc()
	arm_shad.name = "ArmoryBlobShadow3D"
	arm_shad.position = Vector3(0.0, 0.035, -0.10)
	arm_shad.scale = Vector3(0.72, 1.0, 0.58)
	root.add_child(arm_shad)

	# Upright Wooden Weapon Rack Posts & Crossbar Behind Chest
	for px in [-0.36, 0.36]:
		var post := MeshInstance3D.new()
		var pm := BoxMesh.new(); pm.size = Vector3(0.09, 1.18, 0.09)
		post.mesh = pm; post.material_override = wood_m; post.position = Vector3(px, 0.59, -0.34)
		root.add_child(post)
	var bar := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = Vector3(0.86, 0.08, 0.10)
	bar.mesh = bm; bar.material_override = trim_m; bar.position = Vector3(0.0, 1.06, -0.34)
	root.add_child(bar)
	var gem := MeshInstance3D.new()
	var gm := SphereMesh.new(); gm.radius = 0.09; gm.height = 0.18; gm.radial_segments = 8; gm.rings = 4
	gem.mesh = gm; gem.material_override = rune_m; gem.position = Vector3(0.0, 1.18, -0.34)
	root.add_child(gem)


func _register_world_interactables() -> void:
	## Unified Context [E] Interactables across Camp, Pier, Trails, NPCs & Dungeon Portal!
	interact_spots.clear()
	interact_spots.append({
		"pos": ChunkData.RIFT_PORTAL_POS, "radius": 4.1,
		"prompt": "[E] ประตูมิติ: รอยแยกป่าลึก",
		"title": "◆ ประตูมิติ: ดันเจี้ยนรอยแยกป่าลึก ◆",
		"desc": "ระดับแนะนำ: Lv.12–16  ·  บอสผู้พิทักษ์รูนเงา\nกดอัญเชิญเพื่อให้ มหาเนโครแมนเซอร์สุสานหลวง (Lv.15) ปรากฏตัวหน้าประตูมิติทันที!",
		"action": "» อัญเชิญบอส: มหาเนโครแมนเซอร์",
		"portal_kind": "rift",
		"border": Color(0.76, 0.46, 1.00, 0.92),
	})
	for n in npcs:
		if bool(n.get("is_forge", false)):
			interact_spots.append({
				"pos": n["pos"] as Vector2, "radius": 2.7,
				"npc_id": str(n.get("id", "")),
				"prompt": "[E] โรงตีเหล็ก · ตีบวกอาวุธ/เกราะ",
				"title": "◆ โรงตีเหล็กแคมป์ · ช่างเหล็กทมิฬ ◆",
				"desc": "",
				"action": "» ตีบวกอาวุธ",
				"is_forge": true,
				"border": Color(1.00, 0.68, 0.24, 0.95),
			})
		elif bool(n.get("is_armory", false)):
			interact_spots.append({
				"pos": n["pos"] as Vector2, "radius": 2.7,
				"npc_id": str(n.get("id", "")),
				"prompt": "[E] คลังอาวุธ · เปลี่ยนอาวุธ/ชุดเกราะ",
				"title": "◆ คลังอาวุธแคมป์ · เจ๊มิ้น ◆",
				"desc": str(n["dialog"]),
				"action": "» เปิดคลังเปลี่ยนอุปกรณ์",
				"is_armory": true,
				"border": Color(0.30, 0.92, 0.78, 0.95),
			})
		else:
			interact_spots.append({
				"pos": n["pos"] as Vector2, "radius": 2.4,
				"npc_id": str(n.get("id", "")),
				"prompt": "[E] คุยกับ " + str(n["short"]),
				"title": "◆ " + str(n["name"]),
				"desc": str(n["dialog"]),
				"action": "",
				"border": Color(0.92, 0.78, 0.36, 0.92),
			})
	interact_spots.append({
		"pos": WAR_BANNER_POS, "radius": 2.8,
		"prompt": "[E] ธงศึกประลอง PvP (1v1 / 5v5 / 20v20 / 10v10 ออนไลน์)",
		"title": "◆ ธงศึกประลอง PvP · ลานยุทธภพหุบเขามรกต ◆",
		"desc": "ทดสอบฝีมือแบบเท่าเทียม 100% (Lv.1 · RO=1 · +0 ทุกสาย!)\n• ดวลบอท 1v1 / 5v5 / 20v20 กลางแผนที่ หรือบุกลานประลอง 3D ออนไลน์ 10v10\n• จบศึกลาน PvP 3D ออนไลน์รับทอง + วัตถุดิบคราฟต์ส่งกลับคลังโลกเปิดทันที!",
		"action": "» ดวลเดี่ยว 1v1 (บอท)",
		"is_war_banner": true,
		"border": Color(0.98, 0.32, 0.36, 0.96),
	})
	interact_spots.append({
		"pos": Vector2(-6.0, 7.0), "radius": 2.6,
		"prompt": "[E] แตะเสาหินรูนนำทาง (Waystone)",
		"title": "◊ เสาหินรูนนำทาง · แคมป์ท่าเรือมรกต",
		"desc": "อักขระสีมรกตเปล่งประกายอุ่นๆ ออกมาจากเนื้อหินโบราณ\nกดวาร์ปเพื่อเดินทางสู่หน้าโซนภารกิจปัจจุบันได้ทันที (และบันทึกจุดเกิดที่ค่ายพัก)",
		"action": "» วาร์ปไปหน้าโซนภารกิจ",
		"warp_kind": "quest",
		"border": Color(0.28, 0.94, 0.76, 0.92),
	})
	interact_spots.append({
		"pos": Vector2(49.0, -7.2), "radius": 2.8,
		"prompt": "[E] เสาหินรูนวาร์ปกลับค่ายพัก",
		"title": "◊ เสาหินรูน · ซุ้มประตูภูเขา",
		"desc": "เสาหินรูนเชื่อมมิติกลับสู่แคมป์ท่าเรือมรกต (เขตปลอดภัย)\nเหมาะสำหรับวาร์ปกลับค่ายพักฟื้นเลือดหลังไต่เขาหรือปราบบอส",
		"action": "» วาร์ปกลับค่ายพัก",
		"warp_kind": "camp",
		"border": Color(0.28, 0.94, 0.76, 0.92),
	})
	interact_spots.append({
		"pos": Vector2(58.8, -19.2), "radius": 2.8,
		"prompt": "[E] เสาหินรูนยอดผา · วาร์ปกลับค่าย",
		"title": "◊ เสาหินรูน · ยอดผาปากถ้ำโบราณ",
		"desc": "เสาหินรูนเชื่อมมิติกลับสู่แคมป์ท่าเรือมรกตได้ทันที\nไม่ต้องเดินลงผากลับค่ายพักเองหลังปราบบอสหรือส่งเควสอาจารย์คิน!",
		"action": "» วาร์ปกลับค่ายพัก",
		"warp_kind": "camp",
		"border": Color(0.28, 0.94, 0.76, 0.92),
	})
	interact_spots.append({
		"pos": Vector2(15.8, 10.6), "radius": 2.8,
		"prompt": "[E] สำรวจเรือพายอ่าวมรกต",
		"title": "◊ เรือพายไม้อ่าวมรกต",
		"desc": "เรือพายไม้เนื้อแข็งพร้อมพายคู่ ผูกเชือกไว้อย่างดีตรงบันไดท่าเรือ\nรองรับการพายออกสำรวจเกาะและแม่น้ำในแผนที่ส่วนถัดไป",
		"action": "",
		"border": Color(0.36, 0.84, 0.96, 0.92),
	})
	interact_spots.append({
		"pos": ChunkData.SKY_DECK_POS + Vector2(1.15, ChunkData.SKY_DECK_HALF.y - 0.38), "radius": 2.6,
		"is_vista": true,
		"prompt": "[E] ส่องกล้องชมวิวหุบเขามรกต",
		"title": "◊ กล้องส่องทางไกล · ชานชมวิวผาหิน",
		"desc": "",
		"action": "",
		"border": Color(0.96, 0.80, 0.36, 0.92),
	})
	interact_spots.append({
		"pos": ChunkData.CAVERN_PORTAL_POS, "radius": 4.4,
		"prompt": "[E] ปากถ้ำภูเขาโบราณ",
		"title": "▲ ปากถ้ำภูเขาโบราณ · ดันเจี้ยนถ้ำลึก ▲",
		"desc": "ระดับแนะนำ: Lv.17–20  ·  โถงถ้ำภูเขาสูง & จอมดาบวิญญาณ\nกดอัญเชิญเพื่อให้ จอมดาบวิญญาณไร้พ่าย (Lv.20) ท้าดวลบนยอดผาโบราณทันที!",
		"action": "» อัญเชิญบอส: จอมดาบวิญญาณ",
		"portal_kind": "cavern",
		"border": Color(0.96, 0.62, 0.28, 0.92),
	})
	for sg in [
		[Vector2(11.4, -7.8), "ป้ายบอกทาง: ลานประลองทุ่งหญ้าตะวันออก", "ทิศเหนือขึ้นบันไดหิน → ลานประลองทุ่งหญ้าตะวันออก (โซนมอน Lv.1–5)\nลานสู้เปิดโล่งกว้างแดดอุ่น ล้อมรั้วไม้และธงนักสำรวจ เหมาะสำหรับฟาร์ม & ดวล PvP!"],
		[Vector2(-9.6, -3.4), "ป้ายบอกทาง: ลานซากวิหารประตูมิติป่าลึก", "ทิศตะวันตกเฉียงเหนือ → ลานซากวิหารประตูมิติป่าลึก (โซนมอน Lv.6–12)\nลานหินโบราณกว้างหน้าประตูเข้าดันเจี้ยน พร้อมเสาหินบังสกิลและคริสตัลรูนม่วง!"],
		[Vector2(-6.8, 13.8), "ป้ายบอกทาง: ลานหาดหินอ่าวมรกต", "ทิศใต้ → ลานหาดหินอ่าวมรกต (โซนมอน Lv.4–8)\nลานสู้ชายฝั่งเปิดโล่งริมอ่าว ล้อมรั้วไม้ท่าเรือและต้นมะพร้าวโค้งรับลม"],
		[Vector2(30.4, -8.8), "ป้ายบอกทาง: หุบเขาลำธารน้ำตก", "เบื้องหน้า → หุบเขาลำธารน้ำตก (โซนมอน Lv.8–14)\nข้ามได้ทั้งสะพานไม้โค้งและทางหินข้ามลำธารตื้น มีน้ำตกมรกต 2 ชั้นทางทิศเหนือ"],
		[Vector2(45.2, -7.6), "ป้ายบอกทาง: ผาหินสองชั้น & ปากถ้ำโบราณ", "ลอดซุ้มหิน → บันไดหินกว้างขึ้นลานชมวิวชั้น 1 (สูง 4 เมตร) & ชานไม้ยื่นผา\n→ บันไดหินขึ้นลานหน้าถ้ำชั้น 2 (สูง 8 เมตร) และปากถ้ำโบราณ!"],
		[Vector2(-23.2, 6.8), "ด่านกั้นทางฝั่งตะวันตก", "ถนนหินสายตะวันตก — กำลังขยายเส้นทางสู่แผนที่สำรวจส่วนถัดไป\n(รองรับการขับรถข้ามโซนในอนาคต)"],
	]:
		interact_spots.append({
			"pos": sg[0] as Vector2, "radius": 2.4,
			"prompt": "[E] อ่าน " + str(sg[1]),
			"title": "◊ " + str(sg[1]),
			"desc": str(sg[2]),
			"action": "",
			"border": Color(0.84, 0.72, 0.38, 0.92),
		})


func _spawn_local_hero() -> void:
	hero_anchor = Node3D.new()
	hero_anchor.name = "ExploreHeroAnchor"
	hero_anchor.scale = Vector3(ENTITY_SCALE, ENTITY_SCALE, ENTITY_SCALE)
	var hy: float = ChunkData.sample_walkable_y(hero_pos.x, hero_pos.y)
	hero_anchor.position = Vector3(hero_pos.x, hy, hero_pos.y)
	world_root.add_child(hero_anchor)

	hero_ring = GvgClassHud.create_team_ring_3d("self")
	if hero_ring is MeshInstance3D and (hero_ring as MeshInstance3D).material_override is ShaderMaterial:
		# High-Contrast Ice-Cyan-White Explore Ring -> crisp Figure-Ground separation on BOTH green grass & warm golden stone!
		var hr_mat := ((hero_ring as MeshInstance3D).material_override as ShaderMaterial).duplicate() as ShaderMaterial
		hr_mat.set_shader_parameter("tint", Color(0.36, 0.94, 1.00, 0.94))
		hr_mat.set_shader_parameter("core_tint", Color(0.98, 1.00, 1.00, 1.0))
		(hero_ring as MeshInstance3D).material_override = hr_mat
	hero_ring.scale = Vector3(1.58, 1.0, 1.58)
	hero_ring.position.y = 0.06
	hero_anchor.add_child(hero_ring)
	# Soft contact blob shadow under Hero (keeps hero grounded even on LOW_MOBILE with directional shadows off!)
	var h_shad: MeshInstance3D = _make_blob_shadow_disc()
	h_shad.name = "HeroBlobShadow3D"
	hero_anchor.add_child(h_shad)
	_build_hero_3d_vfx_attachments()


func _make_blob_shadow_disc() -> MeshInstance3D:
	if _blob_shadow_mesh == null:
		_blob_shadow_mesh = QuadMesh.new()
		_blob_shadow_mesh.size = Vector2(2.05, 2.05)
	if _blob_shadow_mat == null:
		var sh := Shader.new()
		sh.code = """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled;
void fragment() {
	float d = length((UV - vec2(0.5)) * 2.0);
	float a = smoothstep(1.0, 0.16, d) * 0.42;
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


func _build_hero_3d_vfx_attachments() -> void:
	## 1:1 Main Arena PvP 3D Hero Attachments: Mech Transform Pillar, 18m Heavenly Level-Up Sky Pillar,
	## 3 Orbiting Paladin Waist Shields, 3 Additive Boot Speed Lines, Fresnel Protective Dome & 3D Weapon Charge Glint!
	if hero_anchor == null or world_root == null:
		return
	# 1. 3 Compact Orbiting Paladin Reflect Waist Shields (during buff_dr_t > 0)
	_paladin_shields_3d = Node3D.new()
	_paladin_shields_3d.name = "PaladinReflectShields3D"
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
		var pbox := BoxMesh.new(); pbox.size = Vector3(0.46, 0.56, 0.06)
		plate.mesh = pbox; plate.position = Vector3(0.0, 1.08, 1.15)
		plate.material_override = sh_m; plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		spiv.add_child(plate)
		var gem := MeshInstance3D.new()
		var gbox := BoxMesh.new(); gbox.size = Vector3(0.16, 0.34, 0.08)
		gem.mesh = gbox; gem.position = Vector3(0.0, 1.08, 1.17)
		gem.material_override = sh_trim_m; gem.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		spiv.add_child(gem)
		_paladin_shields_3d.add_child(spiv)
	hero_anchor.add_child(_paladin_shields_3d)

	# 2. 3 Additive 3D Tapered Boot Speed Lines behind ankles while speed-boosted!
	_boot_speed_lines_3d = Node3D.new()
	_boot_speed_lines_3d.name = "BootSpeedLines3D"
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
	float v = UV.y;
	float u = abs(UV.x - 0.5) * 2.0;
	float taper = mix(1.0, 0.18, v);
	float width_mask = smoothstep(taper, taper * 0.15, u);
	float len_fade = smoothstep(0.0, 0.22, v) * smoothstep(1.0, 0.28, v);
	float flow = 0.65 + 0.35 * sin((v * 8.0 - TIME * 12.0) + phase_off);
	float core_m = smoothstep(taper * 0.48, 0.0, u);
	ALBEDO = mix(col_main.rgb, col_core.rgb, core_m * 0.72);
	ALPHA = width_mask * len_fade * flow * env_a;
}
"""
	for rs in [
		{"x": -0.34, "y": 0.20, "z": -0.92, "w": 0.13, "len": 1.15, "rot_z": 0.22, "ph": 0.0},
		{"x":  0.34, "y": 0.24, "z": -0.96, "w": 0.13, "len": 1.18, "rot_z": -0.22, "ph": 2.1},
		{"x":  0.00, "y": 0.14, "z": -1.06, "w": 0.10, "len": 1.02, "rot_z": 0.0, "ph": 4.2},
	]:
		var rmat := ShaderMaterial.new(); rmat.shader = sh_wind
		rmat.set_shader_parameter("phase_off", float(rs["ph"]))
		var pm_r := PlaneMesh.new(); pm_r.size = Vector2(float(rs["w"]), float(rs["len"]))
		var lmi := MeshInstance3D.new(); lmi.mesh = pm_r
		lmi.position = Vector3(float(rs["x"]), float(rs["y"]), float(rs["z"]))
		lmi.rotation = Vector3(0.0, 0.0, float(rs["rot_z"]))
		lmi.material_override = rmat; lmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_boot_speed_lines_3d.add_child(lmi)
	hero_anchor.add_child(_boot_speed_lines_3d)

	# 3. 3D Fresnel Protective Shield Dome (Bastion / Iron Anchor / Paladin DR when shield <= 0.5)
	var sh_ad := Shader.new()
	sh_ad.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, unshaded;
uniform vec4 col_rim : source_color = vec4(0.76, 0.88, 1.0, 1.0);
uniform vec4 col_hi : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float env_a = 0.0;
void fragment() {
	if (env_a <= 0.01) discard;
	float ndv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float fres = pow(1.0 - ndv, 2.35);
	float scan = pow(0.5 + 0.5 * sin(UV.y * 18.0 - TIME * 4.5), 4.0) * 0.20;
	float bot_fade = smoothstep(1.0, 0.78, UV.y);
	float al = clamp((fres * 0.56 + scan * fres) * bot_fade, 0.0, 0.62) * env_a;
	if (al <= 0.004) discard;
	ALBEDO = mix(col_rim.rgb, col_hi.rgb, fres * 0.45);
	ALPHA = al;
}
"""
	_aura_dome_mat = ShaderMaterial.new(); _aura_dome_mat.shader = sh_ad
	_aura_dome_mat.set_shader_parameter("env_a", 0.0)
	_aura_dome_mi = MeshInstance3D.new(); _aura_dome_mi.name = "HeroProtectiveDome3D"
	var sp_ad := SphereMesh.new(); sp_ad.radius = 1.0; sp_ad.height = 2.0; sp_ad.radial_segments = 24; sp_ad.rings = 12
	_aura_dome_mi.mesh = sp_ad; _aura_dome_mi.position = Vector3(0.0, 1.28, 0.0)
	_aura_dome_mi.material_override = _aura_dome_mat
	_aura_dome_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_aura_dome_mi.visible = false
	hero_anchor.add_child(_aura_dome_mi)

	# 4. Dramatic 8.5m 2-Phase Mech Transformation 3D Light Pillar
	hero_transform_pillar = MeshInstance3D.new()
	hero_transform_pillar.name = "HeroMechTransformPillar3D"
	var cyl_p := CylinderMesh.new()
	cyl_p.top_radius = 1.15; cyl_p.bottom_radius = 1.45; cyl_p.height = 8.5; cyl_p.radial_segments = 24
	hero_transform_pillar.mesh = cyl_p
	_transform_pillar_mat = StandardMaterial3D.new()
	_transform_pillar_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_transform_pillar_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_transform_pillar_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_transform_pillar_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_transform_pillar_mat.albedo_color = Color(0.40, 0.92, 1.0, 0.0)
	hero_transform_pillar.material_override = _transform_pillar_mat
	hero_transform_pillar.position = Vector3(0.0, 4.25, 0.0)
	hero_transform_pillar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hero_transform_pillar.visible = false
	hero_anchor.add_child(hero_transform_pillar)

	# 5. 18m Pure-White Heavenly Level-Up Sky Pillar + Floor Ring + 2 Ascending Halo Rings!
	hero_levelup_pillar = Node3D.new()
	hero_levelup_pillar.name = "HeroLevelUpPillar3D"
	hero_levelup_pillar.visible = false
	hero_anchor.add_child(hero_levelup_pillar)
	var lu_beam := MeshInstance3D.new()
	var cyl_lu := CylinderMesh.new()
	cyl_lu.top_radius = 1.15; cyl_lu.bottom_radius = 1.65; cyl_lu.height = 18.0; cyl_lu.radial_segments = 28
	cyl_lu.cap_top = false; cyl_lu.cap_bottom = false
	lu_beam.mesh = cyl_lu; lu_beam.position = Vector3(0.0, 9.0, 0.0)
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
	float v_fade = smoothstep(0.04, 0.70, UV.y) * smoothstep(1.0, 0.94, UV.y);
	float core_w = pow(ndv, 3.6);
	float al = edge_soft * v_fade * (0.42 + core_w * 0.24) * env_a;
	if (al <= 0.004) discard;
	ALBEDO = mix(col_edge.rgb, col_core.rgb, core_w * 0.80);
	ALPHA = al;
}
"""
	_lu_beam_mat = ShaderMaterial.new(); _lu_beam_mat.shader = sh_lu
	_lu_beam_mat.set_shader_parameter("env_a", 0.0)
	lu_beam.material_override = _lu_beam_mat
	hero_levelup_pillar.add_child(lu_beam)

	AnimeSkillVfx3DScript._ensure_shared_assets()
	_lu_ring_floor_mat = AnimeSkillVfx3DScript._make_ring_mat(Color(0.98, 0.99, 1.00), Color(0.82, 0.93, 1.00), 4.0)
	var lu_floor_mi := MeshInstance3D.new()
	var pm_lu := PlaneMesh.new(); pm_lu.size = Vector2(5.2, 5.2)
	lu_floor_mi.mesh = pm_lu; lu_floor_mi.position = Vector3(0.0, 0.09, 0.0)
	lu_floor_mi.material_override = _lu_ring_floor_mat
	lu_floor_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hero_levelup_pillar.add_child(lu_floor_mi)

	_lu_rings.clear(); _lu_ring_mats.clear()
	for ri in range(2):
		var r_mi := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 1.56 + float(ri) * 0.22; tm.outer_radius = 1.64 + float(ri) * 0.22
		tm.rings = 28; tm.ring_segments = 10
		r_mi.mesh = tm; r_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var rmat_lu := StandardMaterial3D.new()
		rmat_lu.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rmat_lu.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		rmat_lu.cull_mode = BaseMaterial3D.CULL_DISABLED
		rmat_lu.albedo_color = Color(0.98, 0.99, 1.00, 0.0)
		r_mi.material_override = rmat_lu
		hero_levelup_pillar.add_child(r_mi)
		_lu_rings.append(r_mi); _lu_ring_mats.append(rmat_lu)

	# 6. Diegetic 3D Weapon Charge Glint (4-Point Anime Star Flash + Shockwave Ring + Weapon Tip Light!)
	_wep_charge_glint_root = Node3D.new()
	_wep_charge_glint_root.name = "WeaponChargeGlint3D"
	_wep_charge_glint_root.visible = false
	world_root.add_child(_wep_charge_glint_root)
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
	float ray_h = exp(-abs(rp.y) * 24.0 - abs(rp.x) * (2.6 / max(0.35, ray_len)));
	float ray_v = exp(-abs(rp.x) * 24.0 - abs(rp.y) * (2.6 / max(0.35, ray_len)));
	vec2 dp = vec2(rp.x * 0.7071 - rp.y * 0.7071, rp.x * 0.7071 + rp.y * 0.7071);
	float diag = (exp(-abs(dp.y) * 32.0 - abs(dp.x) * 6.5) + exp(-abs(dp.x) * 32.0 - abs(dp.y) * 6.5)) * 0.52;
	float halo = exp(-r * r * 5.2) * 0.65 * smoothstep(1.0, 0.35, r);
	float core = exp(-r * r * 28.0);
	float al = clamp((ray_h + ray_v + diag) * smoothstep(1.0, 0.08, r) + halo + core * 1.25, 0.0, 1.0) * env_a;
	if (al <= 0.004) discard;
	ALBEDO = mix(col_main.rgb, vec3(1.0, 0.99, 0.94), clamp(core * 0.90 + (ray_h + ray_v) * 0.35, 0.0, 1.0));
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

	# 7. Shrinking 3D Floor Charge Ring under Hero Boots + Depth-Tested 3D Floor Aiming Decals (Cone / Line / Circle / Range)!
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
	if (r > 1.0 || env_a <= 0.01) discard;
	float ang = atan(p.y, p.x);
	float ring_m = smoothstep(0.95, 0.89, r) * smoothstep(0.79, 0.85, r);
	float swirl = pow(0.5 + 0.5 * sin(ang * 3.0 - TIME * 7.5 + r * 6.0), 4.0) * smoothstep(0.92, 0.55, r) * smoothstep(0.35, 0.65, r) * stage_hi;
	float h_d = (r - 0.87) * 8.0;
	float halo = exp(-(h_d * h_d)) * 0.30;
	float al = clamp(ring_m * 0.82 + swirl * 0.45 + halo, 0.0, 1.0) * env_a;
	if (al <= 0.004) discard;
	ALBEDO = mix(col_main.rgb, col_core.rgb, clamp(ring_m * 0.45 + swirl * 0.50, 0.0, 1.0));
	ALPHA = al;
}
"""
	_aura_charge_mat = ShaderMaterial.new(); _aura_charge_mat.shader = sh_ac
	_aura_charge_mat.set_shader_parameter("env_a", 0.0)
	_aura_charge_mi = MeshInstance3D.new(); _aura_charge_mi.name = "HeroChargeFloorRing3D"
	var pm_ac := PlaneMesh.new(); pm_ac.size = Vector2(4.40, 4.40)
	_aura_charge_mi.mesh = pm_ac; _aura_charge_mi.position = Vector3(0.0, 0.16, 0.0)
	_aura_charge_mi.material_override = _aura_charge_mat
	_aura_charge_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_aura_charge_mi.visible = false
	hero_anchor.add_child(_aura_charge_mi)

	hero_aim_3d = Node3D.new(); hero_aim_3d.name = "HeroAim3D"; hero_aim_3d.visible = false
	world_root.add_child(hero_aim_3d)
	var sh_cone := Shader.new()
	sh_cone.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;
uniform vec4 col_line : source_color = vec4(0.22, 0.92, 1.0, 1.0);
uniform float half_arc = 0.85;
uniform float wave_u = 0.0;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0 || r < 0.02) discard;
	float ang = abs(atan(p.x, p.y));
	if (ang > half_arc + 0.06) discard;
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
	if (al <= 0.005) discard;
	vec3 bright_c = mix(col_line.rgb, vec3(1.0, 0.99, 0.92), clamp(core_rim * 0.48 + wave * 0.70 + center_l * 0.55, 0.0, 1.0));
	ALBEDO = mix(vec3(0.03, 0.05, 0.09), bright_c, clamp(fill * 2.5 + core_rim * 1.15 + wave * 1.4 + center_l * 1.4, 0.0, 1.0));
	ALPHA = al;
}
"""
	_aim_cone_mat = ShaderMaterial.new(); _aim_cone_mat.shader = sh_cone; _aim_cone_mat.render_priority = 3
	_aim_cone_mi = MeshInstance3D.new(); var pm_co := PlaneMesh.new(); pm_co.size = Vector2(2.0, 2.0)
	_aim_cone_mi.mesh = pm_co; _aim_cone_mi.material_override = _aim_cone_mat
	_aim_cone_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _aim_cone_mi.visible = false
	hero_aim_3d.add_child(_aim_cone_mi)

	var sh_line := Shader.new()
	sh_line.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;
uniform vec4 col_line : source_color = vec4(0.22, 0.92, 1.0, 1.0);
uniform float wave_u = 0.0;
void fragment() {
	float x = abs(UV.x * 2.0 - 1.0);
	float y = UV.y;
	float is_tip = step(0.84, y);
	float tip_u = (y - 0.84) / 0.16;
	float max_x = mix(0.76, max(0.02, 1.0 - tip_u), is_tip);
	if (x > max_x + 0.09) discard;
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
	if (al <= 0.005) discard;
	vec3 bright_c = mix(col_line.rgb, vec3(1.0, 0.99, 0.92), clamp(core_edge * 0.46 + chev * 0.72 + tip_fill * 0.45, 0.0, 1.0));
	ALBEDO = mix(vec3(0.03, 0.05, 0.09), bright_c, clamp(fill * 2.5 + core_edge * 1.15 + chev * 1.4 + tip_fill * 1.2 + center_l, 0.0, 1.0));
	ALPHA = al;
}
"""
	_aim_line_mat = ShaderMaterial.new(); _aim_line_mat.shader = sh_line; _aim_line_mat.render_priority = 3
	_aim_line_mi = MeshInstance3D.new(); var pm_ln := PlaneMesh.new(); pm_ln.size = Vector2(1.0, 1.0)
	_aim_line_mi.mesh = pm_ln; _aim_line_mi.material_override = _aim_line_mat
	_aim_line_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _aim_line_mi.visible = false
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
	if (r > 1.0) discard;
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
	if (al <= 0.005) discard;
	vec3 bright_c = mix(col_line.rgb, vec3(1.0, 0.99, 0.92), clamp(core_rim * 0.46 + wave * 0.65 + outer_ticks * 0.6 + center_cross * 0.85 + center_dot, 0.0, 1.0));
	ALBEDO = mix(vec3(0.03, 0.05, 0.09), bright_c, clamp(fill * 2.5 + core_rim * 1.15 + wave * 1.4 + outer_ticks + center_cross + center_dot, 0.0, 1.0));
	ALPHA = al;
}
"""
	_aim_circle_mat = ShaderMaterial.new(); _aim_circle_mat.shader = sh_circ; _aim_circle_mat.render_priority = 3
	_aim_circle_mi = MeshInstance3D.new(); var pm_ci := PlaneMesh.new(); pm_ci.size = Vector2(2.0, 2.0)
	_aim_circle_mi.mesh = pm_ci; _aim_circle_mi.material_override = _aim_circle_mat
	_aim_circle_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _aim_circle_mi.visible = false
	hero_aim_3d.add_child(_aim_circle_mi)

	var sh_rng := Shader.new()
	sh_rng.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;
uniform vec4 col_line : source_color = vec4(0.86, 0.96, 1.0, 1.0);
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0 || r < 0.90) discard;
	float ang = atan(p.y, p.x);
	float dash = smoothstep(-0.12, 0.15, sin(ang * 24.0));
	float rim_d = abs(r - 0.965);
	float dark_h = smoothstep(0.042, 0.016, rim_d) * dash * 0.50;
	float core_r = smoothstep(0.022, 0.006, rim_d) * dash * 0.68;
	float al = max(dark_h, core_r);
	if (al <= 0.005) discard;
	ALBEDO = mix(vec3(0.04, 0.06, 0.10), col_line.rgb, clamp(core_r * 1.6, 0.0, 1.0));
	ALPHA = al;
}
"""
	_aim_range_mat = ShaderMaterial.new(); _aim_range_mat.shader = sh_rng; _aim_range_mat.render_priority = 2
	_aim_range_mi = MeshInstance3D.new(); var pm_rg := PlaneMesh.new(); pm_rg.size = Vector2(2.0, 2.0)
	_aim_range_mi.mesh = pm_rg; _aim_range_mi.material_override = _aim_range_mat
	_aim_range_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _aim_range_mi.visible = false
	hero_aim_3d.add_child(_aim_range_mi)

	# 8. 3D Floor Buff Auras (Vampire Cross-Fangs, Paladin Thorns, Fortress Octagon) + Mech Hex Ring + Rising Buff Wisps!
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
	if (r > 1.0 || env_a <= 0.01) discard;
	float ang = atan(p.y, p.x);
	float al = 0.0; float hi = 0.0;
	if (mode_id < 0.5) {
		float fang = 0.72 + 0.16 * pow(max(0.0, cos(ang * 4.0)), 6.0);
		float d_f = abs(r - fang);
		float cross_l = pow(max(0.0, cos(ang * 4.0)), 18.0) * smoothstep(0.88, 0.76, r) * smoothstep(0.28, 0.45, r);
		al = clamp(smoothstep(0.065, 0.0, d_f) * 0.74 + cross_l * 0.58 + smoothstep(0.84, 0.15, r) * 0.06, 0.0, 1.0);
		hi = clamp(cross_l + smoothstep(0.025, 0.0, d_f) * 0.5, 0.0, 1.0);
	} else if (mode_id < 1.5) {
		float th = 0.74 + 0.14 * pow(max(0.0, cos(ang * 8.0)), 3.0);
		float d_th = abs(r - th); float d_in = abs(r - 0.58);
		al = clamp(smoothstep(0.060, 0.0, d_th) * 0.76 + smoothstep(0.045, 0.0, d_in) * 0.44 + smoothstep(0.82, 0.15, r) * 0.05, 0.0, 1.0);
		hi = clamp(smoothstep(0.76, 0.88, r) + smoothstep(0.020, 0.0, d_in) * 0.5, 0.0, 1.0);
	} else {
		float sec8 = 0.78539816;
		float a8 = mod(ang + 3.14159265, sec8) - sec8 * 0.5;
		float d_oct = r * cos(a8) / 0.9238795;
		float b_out = abs(d_oct - 0.86); float b_in = abs(d_oct - 0.68);
		float crn = pow(max(0.0, cos(ang * 4.0 + 0.785398)), 8.0) * smoothstep(0.92, 0.84, d_oct) * smoothstep(0.60, 0.70, d_oct);
		al = clamp(smoothstep(0.060, 0.0, b_out) * 0.74 + smoothstep(0.045, 0.0, b_in) * 0.40 + crn * 0.58 + smoothstep(0.86, 0.15, d_oct) * 0.05, 0.0, 1.0);
		hi = clamp(crn + smoothstep(0.020, 0.0, b_out) * 0.5, 0.0, 1.0);
	}
	al *= env_a;
	if (al <= 0.004) discard;
	ALBEDO = mix(col_main.rgb, col_acc.rgb, hi);
	ALPHA = al;
}
"""
	_aura_floor_mat = ShaderMaterial.new(); _aura_floor_mat.shader = sh_af
	_aura_floor_mat.set_shader_parameter("env_a", 0.0)
	_aura_floor_mi = MeshInstance3D.new(); _aura_floor_mi.name = "HeroFloorAura3D"
	var pm_af := PlaneMesh.new(); pm_af.size = Vector2(3.35, 3.35)
	_aura_floor_mi.mesh = pm_af; _aura_floor_mi.position = Vector3(0.0, 0.16, 0.0)
	_aura_floor_mi.material_override = _aura_floor_mat
	_aura_floor_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _aura_floor_mi.visible = false
	hero_anchor.add_child(_aura_floor_mi)

	var sh_aw := Shader.new()
	sh_aw.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, unshaded;
uniform vec4 col_bot : source_color = vec4(0.94, 0.20, 0.32, 1.0);
uniform vec4 col_top : source_color = vec4(1.00, 0.56, 0.64, 1.0);
uniform float env_a = 0.0;
void fragment() {
	if (env_a <= 0.01) discard;
	float ndv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float edge_f = pow(ndv, 1.15) * pow(1.0 - ndv * 0.65, 1.2);
	float wisp1 = 0.5 + 0.5 * sin(UV.x * 25.1327 + UV.y * 8.0 + TIME * 5.2);
	float wisp2 = 0.5 + 0.5 * sin(UV.x * 37.6991 - UV.y * 11.0 + TIME * 7.4);
	float v_fade = smoothstep(0.04, 0.58, UV.y) * smoothstep(1.0, 0.86, UV.y);
	float al = edge_f * v_fade * (0.16 + (wisp1 * wisp2) * 0.38) * env_a;
	if (al <= 0.004) discard;
	ALBEDO = mix(col_top.rgb, col_bot.rgb, UV.y);
	ALPHA = al;
}
"""
	_aura_wisp_mat = ShaderMaterial.new(); _aura_wisp_mat.shader = sh_aw
	_aura_wisp_mat.set_shader_parameter("env_a", 0.0)
	_aura_wisp_mi = MeshInstance3D.new(); _aura_wisp_mi.name = "HeroBuffWisps3D"
	var cy_aw := CylinderMesh.new()
	cy_aw.top_radius = 1.24; cy_aw.bottom_radius = 0.90; cy_aw.height = 2.35; cy_aw.radial_segments = 24
	cy_aw.cap_top = false; cy_aw.cap_bottom = false
	_aura_wisp_mi.mesh = cy_aw; _aura_wisp_mi.position = Vector3(0.0, 1.45, 0.0)
	_aura_wisp_mi.material_override = _aura_wisp_mat
	_aura_wisp_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _aura_wisp_mi.visible = false
	hero_anchor.add_child(_aura_wisp_mi)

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
	if (r > 1.0 || env_a <= 0.01) discard;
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
	float sf_d = (d - 0.88) * 9.0;
	float soft_fill = smoothstep(0.90, 0.15, d) * 0.045 + exp(-(sf_d * sf_d)) * 0.15;
	float al = clamp(r_out * 0.72 + r_in * 0.42 + spokes * 0.56 + soft_fill, 0.0, 1.0) * env_a;
	if (al <= 0.004) discard;
	ALBEDO = mix(col_main.rgb, col_acc.rgb, clamp(spokes * 0.75 + r_in * 0.55, 0.0, 1.0));
	ALPHA = al;
}
"""
	_aura_mech_mat = ShaderMaterial.new(); _aura_mech_mat.shader = sh_am
	_aura_mech_mat.set_shader_parameter("env_a", 0.0)
	_aura_mech_mi = MeshInstance3D.new(); _aura_mech_mi.name = "HeroMechFloorRing3D"
	var pm_am := PlaneMesh.new(); pm_am.size = Vector2(4.75, 4.75)
	_aura_mech_mi.mesh = pm_am; _aura_mech_mi.position = Vector3(0.0, 0.13, 0.0)
	_aura_mech_mi.material_override = _aura_mech_mat
	_aura_mech_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _aura_mech_mi.visible = false
	hero_anchor.add_child(_aura_mech_mi)

	# 9. Hover-Only Whisper-Thin White Attack/Skill Range Ring on PC Hotbar Buttons!
	var sh_ar := Shader.new()
	sh_ar.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;
uniform vec4 col_line : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float env_a = 0.36;
uniform float line_px = 0.014;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0 || r < 0.86 || env_a <= 0.005) discard;
	float ang = atan(p.y, p.x);
	float dash = smoothstep(-0.22, 0.22, sin(ang * 36.0 + TIME * 0.45));
	float dr_ring = abs(r - 0.972);
	float ring = smoothstep(line_px, 0.0, dr_ring) * (0.54 + 0.46 * dash);
	float ink_edge = smoothstep(line_px * 2.2, line_px * 0.85, dr_ring) * (0.50 + 0.50 * dash) * 0.46;
	float ticks = pow(max(0.0, cos(ang * 4.0)), 44.0) * smoothstep(0.996, 0.984, r) * smoothstep(0.915, 0.942, r);
	float bright = clamp(ring * 0.92 + ticks * 0.96, 0.0, 1.0);
	float al = clamp(max(bright, ink_edge), 0.0, 1.0) * env_a;
	if (al <= 0.004) discard;
	vec3 fg = mix(col_line.rgb, vec3(1.0, 0.99, 0.94), ticks * 0.55);
	ALBEDO = mix(vec3(0.06, 0.05, 0.08), fg, clamp(bright / max(al / max(env_a, 0.01), 0.01), 0.0, 1.0));
	ALPHA = al;
}
"""
	_atk_range_ring_mat = ShaderMaterial.new(); _atk_range_ring_mat.shader = sh_ar
	_atk_range_ring_mi = MeshInstance3D.new(); _atk_range_ring_mi.name = "HeroHoverRangeRing3D"
	var pm_ar := PlaneMesh.new(); pm_ar.size = Vector2(2.0, 2.0)
	_atk_range_ring_mi.mesh = pm_ar; _atk_range_ring_mi.material_override = _atk_range_ring_mat
	_atk_range_ring_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _atk_range_ring_mi.visible = false
	world_root.add_child(_atk_range_ring_mi)

	# 10. True 3D Depth-Occluded Orbiting Star-Glow Buff Orbs + Tapered Comet Tails (up to 7 active combat/party buffs!)
	hero_orbit_buffs_3d = Node3D.new(); hero_orbit_buffs_3d.name = "HeroOrbitBuffs3D"; hero_orbit_buffs_3d.visible = false
	world_root.add_child(hero_orbit_buffs_3d)
	var sh_star := Shader.new()
	sh_star.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;
uniform vec4 col_main : source_color = vec4(1.0, 0.84, 0.24, 1.0);
uniform float alpha_mult = 1.0;
uniform float star_rot = 0.0;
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
	if (r > 1.0) discard;
	float pulse = 0.90 + 0.10 * sin(star_rot * 2.4);
	float halo = exp(-r * r * 4.8) * 0.82 * (1.0 - smoothstep(0.45, 1.0, r));
	float gem = exp(-r * r * 14.5) * 0.96 * pulse;
	float core = exp(-r * r * 36.0) * 1.15;
	float al = clamp(halo + gem * 0.65 + core * 0.85, 0.0, 1.0) * alpha_mult;
	if (al <= 0.004) discard;
	ALBEDO = mix(col_main.rgb, vec3(1.0), clamp(core * 0.82 + gem * 0.18, 0.0, 1.0));
	ALPHA = al;
}
"""
	var sh_tail := Shader.new()
	sh_tail.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;
uniform vec4 col_main : source_color = vec4(1.0, 0.84, 0.24, 1.0);
uniform float alpha_mult = 1.0;
void fragment() {
	float u = UV.x;
	float v = abs(UV.y - 0.5) * 2.0;
	float taper = mix(0.08, 1.0, u);
	float w = smoothstep(taper, taper * 0.15, v);
	float al = w * pow(u, 1.55) * 0.74 * alpha_mult;
	if (al <= 0.004) discard;
	ALBEDO = mix(col_main.rgb, vec3(1.0), smoothstep(0.65, 1.0, u) * 0.52);
	ALPHA = al;
}
"""
	var st_rib := SurfaceTool.new(); st_rib.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tail_arc: float = 0.74; var half_w_r: float = 0.085
	for ti in range(14):
		var u0: float = float(ti) / 14.0; var u1: float = float(ti + 1) / 14.0
		var a0: float = -tail_arc * (1.0 - u0); var a1: float = -tail_arc * (1.0 - u1)
		var p00 := Vector3(cos(a0), -half_w_r, sin(a0)); var p01 := Vector3(cos(a0), half_w_r, sin(a0))
		var p10 := Vector3(cos(a1), -half_w_r, sin(a1)); var p11 := Vector3(cos(a1), half_w_r, sin(a1))
		st_rib.set_uv(Vector2(u0, 0.0)); st_rib.add_vertex(p00); st_rib.set_uv(Vector2(u0, 1.0)); st_rib.add_vertex(p01); st_rib.set_uv(Vector2(u1, 1.0)); st_rib.add_vertex(p11)
		st_rib.set_uv(Vector2(u0, 0.0)); st_rib.add_vertex(p00); st_rib.set_uv(Vector2(u1, 1.0)); st_rib.add_vertex(p11); st_rib.set_uv(Vector2(u1, 0.0)); st_rib.add_vertex(p10)
	var tail_mesh: ArrayMesh = st_rib.commit()
	var orb_q := QuadMesh.new(); orb_q.size = Vector2(0.56, 0.56)
	_orbit_buff_slots.clear()
	for _si in range(7):
		var sm_o := ShaderMaterial.new(); sm_o.shader = sh_star
		var omi := MeshInstance3D.new(); omi.mesh = orb_q; omi.material_override = sm_o; omi.visible = false
		omi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hero_orbit_buffs_3d.add_child(omi)
		var sm_t := ShaderMaterial.new(); sm_t.shader = sh_tail
		var tmi := MeshInstance3D.new(); tmi.mesh = tail_mesh; tmi.material_override = sm_t; tmi.visible = false
		tmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hero_orbit_buffs_3d.add_child(tmi)
		_orbit_buff_slots.append({"node": omi, "orb_mat": sm_o, "tail_node": tmi, "tail_mat": sm_t})


func _update_hero_3d_vfx_attachments(active_pack: Dictionary, show_mech_now: bool) -> void:
	if combat == null or combat.sim == null:
		return
	var h: Dictionary = combat.sim.hero
	var alive_h: bool = bool(h.get("alive", true))

	# 1. 2-Phase 8.5m Mech Transformation Light Pillar
	if hero_transform_pillar != null and _transform_pillar_mat != null:
		var tr_t: float = float(h.get("mech_transform_t", 0.0))
		if tr_t > 0.01 and alive_h:
			var mdef: Dictionary = MechReg.get_mech(str(h.get("mech_id", "plasma_trooper")))
			var ac: Color = mdef.get("accent", Color(0.40, 0.92, 1.0)) as Color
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

	# 2. 18m Heavenly Pure-White Level-Up Sky Pillar + 2 Ascending Halo Rings
	if hero_levelup_pillar != null:
		var lu_t: float = float(combat.sim.roulette.levelup_pillar_t) if combat.sim.roulette != null else 0.0
		if lu_t > 0.01 and alive_h:
			hero_levelup_pillar.visible = true
			var max_lu: float = maxf(0.1, float(combat.sim.roulette.LEVELUP_PILLAR_SEC))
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
				_lu_ring_mats[ri].albedo_color = Color(0.98, 0.99, 1.00, sin(r_prog * PI) * env_a * 0.82)
		else:
			hero_levelup_pillar.visible = false

	# 3. 3 Orbiting Paladin Reflect Waist Shields
	if _paladin_shields_3d != null:
		var show_psh: bool = alive_h and float(h.get("buff_dr_t", 0.0)) > 0.02
		_paladin_shields_3d.visible = show_psh
		if show_psh:
			_paladin_shields_3d.rotation.y = time_acc * 2.4
			var psc: float = 1.18 if show_mech_now else 0.96
			_paladin_shields_3d.scale = Vector3(psc, psc, psc)

	# 4. 3 Additive 3D Boot Speed Lines behind Ankles
	if _boot_speed_lines_3d != null:
		var show_spd: bool = alive_h and hero_is_moving and combat.sim.is_unit_speed_boosted(h)
		_boot_speed_lines_3d.visible = show_spd
		if show_spd:
			var pulse_s: float = 0.80 + 0.28 * sin(time_acc * 18.0)
			_boot_speed_lines_3d.scale = Vector3(1.0, 1.0, pulse_s)

	# 5. 3D Protective Fresnel Dome (when Bastion/Anchor/DR active and shield <= 0.5)
	if _aura_dome_mi != null and _aura_dome_mat != null:
		var t_bast: float = float(h.get("buff_bastion_t", 0.0))
		var t_anch: float = float(h.get("buff_anchor_t", 0.0))
		var t_dr: float = float(h.get("buff_dr_t", 0.0))
		var sh_v: float = float(h.get("shield", 0.0))
		var show_dm: bool = alive_h and (sh_v <= 0.5) and (t_bast > 0.02 or t_anch > 0.02 or t_dr > 0.02)
		_aura_dome_mi.visible = show_dm
		if show_dm:
			var dm_t: float = maxf(maxf(t_bast, t_anch), t_dr)
			var dm_env: float = clampf(dm_t / 0.45, 0.0, 1.0) * (0.90 + 0.10 * sin(time_acc * 6.0))
			var is_pal: bool = (t_dr > 0.02 and t_bast <= 0.02 and t_anch <= 0.02)
			_aura_dome_mat.set_shader_parameter("col_rim", Color(0.30, 0.68, 1.00) if is_pal else Color(0.76, 0.88, 1.00))
			_aura_dome_mat.set_shader_parameter("col_hi", Color(1.00, 0.88, 0.46) if is_pal else Color.WHITE)
			_aura_dome_mat.set_shader_parameter("env_a", dm_env * (0.52 if is_pal else 0.58))
			var d_rad: float = 2.22 if show_mech_now else 1.78
			_aura_dome_mi.position.y = 1.68 if show_mech_now else 1.28
			_aura_dome_mi.scale = Vector3(d_rad, d_rad * 0.92, d_rad)

	# 6. 3D Weapon Charge Glint + Stage-1/2 Star Flash & Shockwave Ring!
	if _wep_charge_glint_root != null:
		var is_charging: bool = alive_h and (_charge_slot >= 0) and (combat.hero_charge_ratio > 0.03)
		var fl_t: float = combat.charge_ping_flash_t
		if not is_charging and fl_t <= 0.005:
			_wep_charge_glint_root.visible = false
		else:
			_wep_charge_glint_root.visible = true
			var is_dash: bool = (_charge_slot == 5)
			var cr: float = combat.hero_charge_ratio if is_charging else 0.0
			var stage: int = (2 if cr >= 0.96 else (1 if cr >= 0.48 else 0)) if not is_dash else (2 if cr >= 0.96 else 0)
			var anchor_w: Vector3 = hero_anchor.position + Vector3(0.0, 1.18 if show_mech_now else 0.80, 0.0)
			var wn: Node3D = active_pack.get("weapon_node", null) as Node3D
			if not is_dash and wn != null and is_instance_valid(wn) and wn.is_inside_tree():
				var w_xf: Transform3D = wn.global_transform
				var fwd_h := Vector3(cos(hero_facing), 0.0, sin(hero_facing))
				anchor_w = w_xf.origin + w_xf.basis.y.normalized() * (0.64 if show_mech_now else 0.46) + fwd_h * 0.22
				if stage >= 1 and is_charging:
					var tr_amp: float = 0.020 if stage == 2 else 0.010
					anchor_w += Vector3(sin(time_acc * 58.0), cos(time_acc * 64.0), sin(time_acc * 51.0)) * tr_amp
			elif is_dash:
				anchor_w = hero_anchor.position + Vector3(0.0, 0.42, 0.0)
			_wep_charge_glint_root.global_position = anchor_w
			var cur_col: Color = Color(1.00, 0.56, 0.16) if stage == 2 else (Color(1.00, 0.88, 0.28) if stage == 1 else Color(0.32, 0.94, 1.00))
			if is_charging:
				_wep_aura_mi.visible = true
				var pulse_a: float = 0.88 + 0.14 * sin(time_acc * (18.0 if stage == 2 else 10.0))
				var aura_sc: float = lerpf(0.36, 0.94 if stage == 2 else 0.74, cr) * (1.24 if show_mech_now else 1.0)
				_wep_aura_mi.scale = Vector3(aura_sc, aura_sc, 1.0)
				_wep_aura_mat.set_shader_parameter("col_main", cur_col)
				_wep_aura_mat.set_shader_parameter("env_a", clampf(0.24 + cr * 0.52, 0.0, 0.78) * pulse_a)
				_wep_aura_mat.set_shader_parameter("star_rot", time_acc * (3.4 if stage == 2 else 1.8))
				_wep_aura_mat.set_shader_parameter("ray_len", 1.05 if stage == 2 else (0.82 if stage == 1 else 0.52))
			else:
				_wep_aura_mi.visible = false
			if fl_t > 0.005:
				var fu: float = clampf(fl_t / 0.34, 0.0, 1.0)
				var fcol: Color = Color(1.00, 0.56, 0.16) if combat.charge_ping_stage >= 2 else Color(1.00, 0.90, 0.28)
				_wep_star_mi.visible = true
				var st_sc: float = lerpf(1.25, 0.55, 1.0 - fu)
				_wep_star_mi.scale = Vector3(st_sc, st_sc, 1.0)
				_wep_star_mat.set_shader_parameter("col_main", fcol)
				_wep_star_mat.set_shader_parameter("env_a", fu * 0.95)
				_wep_star_mat.set_shader_parameter("star_rot", (1.0 - fu) * 1.6)
				_wep_star_mat.set_shader_parameter("ray_len", 1.25)
				_wep_pulse_ring_mi.visible = true
				var r_sc_w: float = lerpf(0.35, 1.35, 1.0 - fu)
				_wep_pulse_ring_mi.scale = Vector3(r_sc_w, r_sc_w, 1.0)
				_wep_pulse_ring_mat.set_shader_parameter("col_main", fcol)
				_wep_pulse_ring_mat.set_shader_parameter("env_a", fu * 0.85)
			else:
				_wep_star_mi.visible = false
				_wep_pulse_ring_mi.visible = false
			if _wep_charge_light != null:
				_wep_charge_light.visible = (not OS.has_feature("web")) and (quality_tier != PerfProfile.Tier.LOW_MOBILE)
				if _wep_charge_light.visible:
					_wep_charge_light.light_color = cur_col
					_wep_charge_light.light_energy = clampf(0.25 + cr * 0.95 + fl_t * 1.4, 0.0, 1.6)

	# 7. Shrinking 3D Floor Charge Ring + Depth-Tested 3D Floor Aiming Indicators (Cone / Line / Circle / Range)!
	var show_aim_3d: bool = alive_h and (_charge_slot >= 0) and (not is_sitting_bench)
	if _aura_charge_mi != null and _aura_charge_mat != null:
		var ch_rv: float = combat.hero_charge_ratio if show_aim_3d else 0.0
		var show_ch: bool = show_aim_3d and (ch_rv > 0.01)
		_aura_charge_mi.visible = show_ch
		if show_ch:
			var is_s2_c: bool = (ch_rv >= 0.96); var is_s1_c: bool = (ch_rv >= 0.48)
			var c_ch: Color = Color(1.00, 0.56, 0.14) if is_s2_c else (Color(1.00, 0.86, 0.24) if is_s1_c else Color(0.36, 0.94, 1.00))
			_aura_charge_mat.set_shader_parameter("col_main", c_ch)
			_aura_charge_mat.set_shader_parameter("col_core", Color(1.0, 0.98, 0.86))
			_aura_charge_mat.set_shader_parameter("stage_hi", 1.0 if is_s2_c else (0.55 if is_s1_c else 0.0))
			_aura_charge_mat.set_shader_parameter("env_a", 0.54 if is_s2_c else 0.45)
			var ch_sc: float = lerpf(1.06, 0.66, ch_rv) * (1.16 if show_mech_now else 1.0)
			_aura_charge_mi.scale = Vector3(ch_sc, 1.0, ch_sc)
			_aura_charge_mi.rotation.y = -time_acc * (3.2 if is_s2_c else 1.8)
	if hero_aim_3d != null:
		hero_aim_3d.visible = show_aim_3d
		if show_aim_3d:
			_aim_cone_mi.visible = false; _aim_line_mi.visible = false
			_aim_circle_mi.visible = false; _aim_range_mi.visible = false
			var cr_a: float = combat.hero_charge_ratio
			var ch_st_a: int = 2 if cr_a >= 0.96 else (1 if cr_a >= 0.48 else 0)
			var col_a: Color = Color(1.0, 0.54, 0.16) if ch_st_a == 2 else (Color(1.0, 0.88, 0.28) if ch_st_a == 1 else Color(0.32, 0.94, 1.0))
			var wave_a: float = fposmod(time_acc * (1.5 + cr_a * 1.1), 1.0)
			var adir_a: Vector2 = combat.hero_aim_dir.normalized() if combat.hero_aim_dir.length_squared() > 0.01 else Vector2.from_angle(hero_facing)
			var hy_a: float = ChunkData.sample_walkable_y(hero_pos.x, hero_pos.y)
			if _charge_slot == 5:
				var bdef_a: Dictionary = EquipmentRegistry.get_item_def("boots", str(h.get("boots_id", "captain_boots")))
				var bsk_a: Dictionary = bdef_a.get("skill", {}) as Dictionary
				var base_bd: float = float(bsk_a.get("dist", 3.0))
				var is_dash_a: bool = bool(bdef_a.get("is_dash", true)) and base_bd > 0.05
				if not is_dash_a:
					_aim_circle_mi.visible = true
					_aim_circle_mi.position = Vector3(hero_pos.x, hy_a + 0.09, hero_pos.y)
					var self_r_a: float = 2.6 if str(bsk_a.get("effect", "")) == "medic_stride" else 1.6
					_aim_circle_mi.scale = Vector3(self_r_a, 1.0, self_r_a)
					_aim_circle_mat.set_shader_parameter("col_line", col_a)
					_aim_circle_mat.set_shader_parameter("wave_u", wave_a)
					_aim_circle_mat.set_shader_parameter("show_cross", 0.0)
				else:
					var d_len: float = base_bd * (1.0 + cr_a * 0.20)
					var tpos_d: Vector2 = hero_pos + adir_a * d_len
					var mid_d: Vector2 = hero_pos.lerp(tpos_d, 0.5)
					_aim_line_mi.visible = true
					var mid_dy_d: float = ChunkData.sample_walkable_y(mid_d.x, mid_d.y) - hy_a
					var aim_y_d: float = hy_a + (maxf(0.0, mid_dy_d) if absf(mid_dy_d) <= 2.2 else 0.0) + 0.09
					_aim_line_mi.position = Vector3(mid_d.x, aim_y_d, mid_d.y)
					_aim_line_mi.rotation.y = -adir_a.angle() + PI * 0.5
					_aim_line_mi.scale = Vector3(1.15, 1.0, d_len + 0.35)
					_aim_line_mat.set_shader_parameter("col_line", col_a)
					_aim_line_mat.set_shader_parameter("wave_u", wave_a)
			else:
				var sks_3d: Array = combat.sim.get_active_skills_for_unit(h)
				if _charge_slot < sks_3d.size():
					var sk_d: Dictionary = sks_3d[_charge_slot] as Dictionary
					var sk_id: String = str(sk_d.get("id", ""))
					var sk_sh: String = str(sk_d.get("shape", "circle"))
					var st_sc: float = 1.20 if cr_a >= 0.96 else (1.10 if cr_a >= 0.48 else 1.0)
					var raw_rng: float = float(sk_d.get("range", 5.5))
					var base_rng: float = maxf(2.0, raw_rng)
					var base_rad: float = maxf(0.45, float(sk_d.get("radius", 2.4)))
					var base_arc: float = float(sk_d.get("arc_deg", 84.0))
					var rng_a: float = base_rng * st_sc
					var rad_mult: float = 1.0 if sk_sh in ["line", "pull_line", "dash_line"] else (1.10 if cr_a >= 0.96 else (1.05 if cr_a >= 0.48 else 1.0))
					var rad_a: float = base_rad * rad_mult
					var lhw_sc: float = 1.0
					var rfoc: Dictionary = CombatBridge.CombatSimScript.compute_rifle_charge_focus(sk_id, base_rng, base_rad, base_arc, cr_a)
					if bool(rfoc.get("active", false)):
						rng_a = float(rfoc.get("range_eff", rng_a))
						rad_a = float(rfoc.get("rad_eff", rad_a))
						base_arc = float(rfoc.get("arc_deg", base_arc))
						lhw_sc = float(rfoc.get("line_hw_scale", 1.0))
						if base_arc <= 1.0 and sk_sh in ["cone", "arc"]:
							sk_sh = "line"
					var is_att_a: bool = bool(sk_d.get("attach_to_owner", false)) or (sk_sh == "circle" and raw_rng <= 0.6)
					if sk_sh in ["line", "pull_line", "dash_line"]:
						var is_rck: bool = (sk_id in ["rifle_e", "plasma_cannon_e"])
						var hw_a: float = (0.52 if is_rck else maxf(0.45, rad_a)) * lhw_sc
						var tpos_l: Vector2 = hero_pos + adir_a * rng_a
						var mid_l: Vector2 = hero_pos.lerp(tpos_l, 0.5)
						_aim_line_mi.visible = true
						var mid_dy_l: float = ChunkData.sample_walkable_y(mid_l.x, mid_l.y) - hy_a
						var aim_y_l: float = hy_a + (maxf(0.0, mid_dy_l) if absf(mid_dy_l) <= 2.2 else 0.0) + 0.09
						_aim_line_mi.position = Vector3(mid_l.x, aim_y_l, mid_l.y)
						_aim_line_mi.rotation.y = -adir_a.angle() + PI * 0.5
						_aim_line_mi.scale = Vector3(hw_a * 2.0, 1.0, rng_a + 0.35)
						_aim_line_mat.set_shader_parameter("col_line", col_a)
						_aim_line_mat.set_shader_parameter("wave_u", wave_a)
					elif sk_sh in ["cone", "arc"]:
						var ql_off: float = float(sk_d.get("q_lunge", 0.0)) * 0.55
						var cone_orig: Vector2 = hero_pos + adir_a * ql_off
						var cy_a: float = ChunkData.sample_walkable_y(cone_orig.x, cone_orig.y)
						_aim_cone_mi.visible = true
						_aim_cone_mi.position = Vector3(cone_orig.x, (cy_a if absf(cy_a - hy_a) <= 2.2 else hy_a) + 0.09, cone_orig.y)
						_aim_cone_mi.rotation.y = -adir_a.angle() + PI * 0.5
						_aim_cone_mi.scale = Vector3(rng_a, 1.0, rng_a)
						_aim_cone_mat.set_shader_parameter("col_line", col_a)
						_aim_cone_mat.set_shader_parameter("half_arc", deg_to_rad(base_arc * 0.5))
						_aim_cone_mat.set_shader_parameter("wave_u", wave_a)
					elif sk_sh == "ring" or is_att_a:
						_aim_circle_mi.visible = true
						_aim_circle_mi.position = Vector3(hero_pos.x, hy_a + 0.09, hero_pos.y)
						_aim_circle_mi.scale = Vector3(rad_a, 1.0, rad_a)
						_aim_circle_mat.set_shader_parameter("col_line", col_a)
						_aim_circle_mat.set_shader_parameter("wave_u", wave_a)
						_aim_circle_mat.set_shader_parameter("show_cross", 0.0)
					else:
						var tpos_c: Vector2 = combat.hero_aim_pos if combat.hero_aim_pos.x > -9000.0 else (hero_pos + adir_a * minf(rng_a, 5.5))
						if tpos_c.distance_to(hero_pos) > rng_a:
							tpos_c = hero_pos + (tpos_c - hero_pos).normalized() * rng_a
						if rng_a > rad_a + 0.5:
							_aim_range_mi.visible = true
							_aim_range_mi.position = Vector3(hero_pos.x, hy_a + 0.08, hero_pos.y)
							_aim_range_mi.scale = Vector3(rng_a, 1.0, rng_a)
						_aim_circle_mi.visible = true
						_aim_circle_mi.position = Vector3(tpos_c.x, ChunkData.sample_walkable_y(tpos_c.x, tpos_c.y) + 0.10, tpos_c.y)
						_aim_circle_mi.scale = Vector3(rad_a, 1.0, rad_a)
						_aim_circle_mat.set_shader_parameter("col_line", col_a)
						_aim_circle_mat.set_shader_parameter("wave_u", wave_a)
						_aim_circle_mat.set_shader_parameter("show_cross", 1.0)

	# 8. 3D Floor Buff Auras (Vampire Cross-Fangs, Paladin Thorns, Fortress Octagon) + Mech Hex Ring + Rising Buff Wisps!
	var t_ls: float = float(h.get("buff_lifesteal_t", 0.0))
	var t_fr: float = float(h.get("buff_frenzy_t", 0.0))
	var t_dr_a: float = float(h.get("buff_dr_t", 0.0))
	var t_ba_a: float = float(h.get("buff_bastion_t", 0.0))
	var t_an_a: float = float(h.get("buff_anchor_t", 0.0))
	var mech_sc_a: float = 1.24 if show_mech_now else 1.0
	if _aura_floor_mi != null and _aura_floor_mat != null:
		var fl_t: float = 0.0; var fl_mode: float = 2.0; var fl_spd: float = 0.5
		var fl_col := Color(0.72, 0.86, 1.0); var fl_acc := Color.WHITE
		if alive_h and not is_sitting_bench:
			if t_ls > 0.02:
				fl_col = Color(0.94, 0.20, 0.32); fl_acc = Color(1.00, 0.56, 0.62); fl_t = t_ls; fl_spd = -0.95; fl_mode = 0.0
			elif t_dr_a > 0.02:
				fl_col = Color(0.24, 0.62, 1.00); fl_acc = Color(1.00, 0.84, 0.36); fl_t = t_dr_a; fl_spd = 0.72; fl_mode = 1.0
			elif t_ba_a > 0.02 or t_an_a > 0.02:
				fl_col = Color(0.72, 0.86, 1.00); fl_acc = Color(0.96, 0.99, 1.00); fl_t = maxf(t_ba_a, t_an_a); fl_spd = 0.45; fl_mode = 2.0
		_aura_floor_mi.visible = fl_t > 0.02
		if _aura_floor_mi.visible:
			var fl_env: float = clampf(fl_t / 0.45, 0.0, 1.0) * (0.86 + 0.14 * sin(time_acc * 5.2))
			_aura_floor_mat.set_shader_parameter("col_main", fl_col)
			_aura_floor_mat.set_shader_parameter("col_acc", fl_acc)
			_aura_floor_mat.set_shader_parameter("mode_id", fl_mode)
			_aura_floor_mat.set_shader_parameter("env_a", fl_env * 0.44)
			_aura_floor_mi.rotation.y = time_acc * fl_spd
			_aura_floor_mi.scale = Vector3(mech_sc_a, 1.0, mech_sc_a)

	if _aura_mech_mi != null and _aura_mech_mat != null:
		var mg_a: float = float(h.get("mech_gauge", 0.0))
		var show_mr: bool = alive_h and (not is_sitting_bench) and (show_mech_now or mg_a >= 100.0) and (_aura_floor_mi == null or not _aura_floor_mi.visible)
		_aura_mech_mi.visible = show_mr
		if show_mr:
			var mdef_a: Dictionary = MechReg.get_mech(str(h.get("mech_id", "plasma_trooper")))
			_aura_mech_mat.set_shader_parameter("col_main", mdef_a.get("aura_col", Color(1.0, 0.76, 0.24)))
			_aura_mech_mat.set_shader_parameter("col_acc", mdef_a.get("accent", Color(1.0, 0.96, 0.72)))
			_aura_mech_mat.set_shader_parameter("is_hex", 1.0 if show_mech_now else 0.0)
			_aura_mech_mat.set_shader_parameter("env_a", (0.46 if show_mech_now else 0.40) * (0.90 + 0.10 * sin(time_acc * 4.8)))
			_aura_mech_mi.rotation.y = time_acc * (0.65 if show_mech_now else 0.85)
			var mrs: float = 0.98 if show_mech_now else 0.78
			_aura_mech_mi.scale = Vector3(mrs, 1.0, mrs)

	if _aura_wisp_mi != null and _aura_wisp_mat != null:
		var wt: float = maxf(t_ls, t_fr)
		_aura_wisp_mi.visible = alive_h and (not is_sitting_bench) and (wt > 0.02)
		if _aura_wisp_mi.visible:
			var wenv: float = clampf(wt / 0.45, 0.0, 1.0) * (0.88 + 0.12 * sin(time_acc * 8.0))
			var is_ls_w: bool = (t_ls >= t_fr)
			_aura_wisp_mat.set_shader_parameter("col_bot", Color(0.92, 0.16, 0.28) if is_ls_w else Color(1.00, 0.68, 0.12))
			_aura_wisp_mat.set_shader_parameter("col_top", Color(1.00, 0.50, 0.58) if is_ls_w else Color(1.00, 0.94, 0.52))
			_aura_wisp_mat.set_shader_parameter("env_a", wenv * 0.86)
			_aura_wisp_mi.position.y = 1.62 if show_mech_now else 1.24
			_aura_wisp_mi.scale = Vector3(mech_sc_a * 0.88, mech_sc_a * 0.88, mech_sc_a * 0.88)

	# 9. Hover-Only White Attack/Skill Range Ring on PC Hotbar Buttons!
	if _atk_range_ring_mi != null and _atk_range_ring_mat != null:
		var hov_r: float = -1.0
		if (not touch_ui_mode) and alive_h and (not is_sitting_bench) and (_charge_slot < 0):
			hov_r = combat.get_hovered_hotbar_slot_range()
		_atk_range_ring_mi.visible = hov_r > 0.5
		if _atk_range_ring_mi.visible:
			_atk_range_ring_mi.position = Vector3(hero_anchor.position.x, hero_anchor.position.y + 0.08, hero_anchor.position.z)
			_atk_range_ring_mi.scale = Vector3(hov_r, 1.0, hov_r)
			_atk_range_ring_mat.set_shader_parameter("col_line", Color(1.0, 1.0, 1.0))
			_atk_range_ring_mat.set_shader_parameter("env_a", 0.38)
			_atk_range_ring_mat.set_shader_parameter("line_px", clampf(0.044 / maxf(1.5, hov_r), 0.0075, 0.020))

	# 10. Real 3D Depth-Occluded Orbiting Star-Glow Buff Orbs + Comet Tails (for Chest/Boot/Party-Aura buffs!)
	if hero_orbit_buffs_3d != null:
		hero_orbit_buffs_3d.position = hero_anchor.position
		var orb_cols: Array[Color] = []
		if alive_h and not is_sitting_bench:
			if t_ls > 0.05: orb_cols.append(Color(0.96, 0.22, 0.34))
			if t_dr_a > 0.05: orb_cols.append(Color(0.70, 0.38, 0.96))
			if t_fr > 0.05: orb_cols.append(Color(0.24, 0.84, 0.96))
			if t_ba_a > 0.05: orb_cols.append(Color(0.98, 0.80, 0.28))
			if t_an_a > 0.05: orb_cols.append(Color(0.68, 0.84, 1.00))
			if float(h.get("buff_dash_sprint_t", 0.0)) > 0.05 or float(h.get("buff_swift_t", 0.0)) > 0.05: orb_cols.append(Color(0.36, 0.96, 0.78))
			if float(h.get("buff_next_hit_t", 0.0)) > 0.05: orb_cols.append(Color(1.00, 0.90, 0.28))
			if float(h.get("aura_blood_t", 0.0)) > 0.05 and t_ls <= 0.05: orb_cols.append(Color(0.96, 0.26, 0.36))
			if float(h.get("aura_aegis_t", 0.0)) > 0.05 and t_dr_a <= 0.05: orb_cols.append(Color(0.68, 0.38, 0.96))
			if float(h.get("aura_haste_t", 0.0)) > 0.05 and t_fr <= 0.05: orb_cols.append(Color(0.24, 0.84, 0.96))
			if float(h.get("aura_grace_t", 0.0)) > 0.05: orb_cols.append(Color(0.24, 0.94, 0.56))
			if float(h.get("aura_bastion_t", 0.0)) > 0.05 and t_ba_a <= 0.05: orb_cols.append(Color(0.98, 0.80, 0.28))
			if combat.pvp_mode == 0 and combat.sim.roulette != null and not combat.sim.roulette.active_buffs.is_empty():
				for r_en in combat.sim.roulette.active_buffs:
					var r_def: Dictionary = (r_en as Dictionary).get("def", {}) as Dictionary
					orb_cols.append(r_def.get("col", Color(1.0, 0.84, 0.24)) as Color)
		var n_orbs: int = mini(orb_cols.size(), _orbit_buff_slots.size())
		hero_orbit_buffs_3d.visible = n_orbs > 0
		if n_orbs > 0:
			var orb_r: float = 0.64 if n_orbs >= 4 else 0.60
			var base_y: float = 0.56 if show_mech_now else 0.42
			for si in range(_orbit_buff_slots.size()):
				var slot: Dictionary = _orbit_buff_slots[si]
				var nd: Node3D = slot["node"] as Node3D
				var t_nd: Node3D = slot["tail_node"] as Node3D
				if si >= n_orbs:
					nd.visible = false; t_nd.visible = false; continue
				var cur_a: float = time_acc * 2.25 + float(si) * (TAU / float(n_orbs))
				var oy: float = base_y + sin(cur_a * 2.0 + float(si) * 0.85) * 0.012
				nd.visible = true; nd.position = Vector3(cos(cur_a) * orb_r, oy, sin(cur_a) * orb_r)
				(slot["orb_mat"] as ShaderMaterial).set_shader_parameter("col_main", orb_cols[si])
				(slot["orb_mat"] as ShaderMaterial).set_shader_parameter("alpha_mult", 0.95)
				(slot["orb_mat"] as ShaderMaterial).set_shader_parameter("star_rot", time_acc * 1.4 + float(si) * 0.9)
				t_nd.visible = true; t_nd.position = Vector3(0.0, oy, 0.0); t_nd.rotation.y = -cur_a; t_nd.scale = Vector3(orb_r, 1.0, orb_r)
				(slot["tail_mat"] as ShaderMaterial).set_shader_parameter("col_main", orb_cols[si])
				(slot["tail_mat"] as ShaderMaterial).set_shader_parameter("alpha_mult", 0.90)

	# 11. 3D Floating Companion Pet beside Hero (visibly flies out to auto-collect dropped loot!)
	if pet_node_3d != null and is_instance_valid(pet_node_3d):
		pet_node_3d.visible = alive_h
		if alive_h:
			var ppos2: Vector2 = combat.sim.pet_state.get("pos", hero_pos) as Vector2
			var raw_pet_y: float = ChunkData.sample_walkable_y(ppos2.x, ppos2.y)
			var hero_gy_p: float = hero_anchor.position.y
			# Clamp extreme cliff-rim drops & smoothly lerp pet altitude (ZERO +/-4m-8m 1-frame snaps at Sky Deck/cliffs!)
			var tgt_pet_y: float = clampf(raw_pet_y, hero_gy_p - 1.6, hero_gy_p + 1.8) + (0.86 if show_mech_now else 0.62)
			var cur_pet_y: float = float(pet_node_3d.get_meta("_vis_y", tgt_pet_y))
			var pet_dt: float = clampf(get_process_delta_time(), 0.001, 0.05)
			cur_pet_y = lerpf(cur_pet_y, tgt_pet_y, 1.0 - exp(-8.5 * pet_dt))
			pet_node_3d.set_meta("_vis_y", cur_pet_y)
			pet_node_3d.position = Vector3(ppos2.x, cur_pet_y + sin(time_acc * 3.1) * 0.085, ppos2.y)
			var pf: float = float(combat.sim.pet_state.get("facing", hero_facing))
			pet_node_3d.rotation = Vector3(float(combat.sim.pet_state.get("pitch", 0.0)), -pf + PI * 0.5, float(combat.sim.pet_state.get("bank", 0.0)))


func _rebuild_hero_rigs(ld: Dictionary) -> void:
	if hero_rig.has("root") and is_instance_valid(hero_rig["root"]):
		(hero_rig["root"] as Node3D).queue_free()
	if hero_mech_rig.has("root") and is_instance_valid(hero_mech_rig["root"]):
		(hero_mech_rig["root"] as Node3D).queue_free()
	hero_rig = {}
	hero_mech_rig = {}
	_hero_xray_mat = null
	_hero_mech_xray_mat = null
	_last_xray_attached_state = -1
	if hero_anchor == null:
		return
	var wid: String = str(ld.get("wid", "steam_rifle"))
	var hid: String = str(ld.get("hid", ""))
	var cid: String = str(ld.get("cid", ""))
	var bid: String = str(ld.get("bid", ""))
	var mid: String = str(ld.get("mid", "plasma_trooper"))
	var hg: String = combat.hero_gender if combat != null else "m"
	var w_plus: int = combat.weapon_plus if combat != null else 0
	var arch: String = RigLoader.get_hero_archetype(wid, hg)
	hero_rig = RigLoader.build_hero_rig(arch, wid, w_plus, hid, cid, bid, true, false)
	if hero_rig.has("root"):
		var hr_nd: Node3D = hero_rig["root"] as Node3D
		hero_anchor.add_child(hr_nd)
		_hero_xray_mat = RigLoader.apply_hero_xray_silhouette(hr_nd)
		if _hero_xray_mat != null:
			_hero_xray_mat.set_meta("_is_hero_xray", true)
		if quality_tier == PerfProfile.Tier.LOW_MOBILE and combat != null:
			combat._set_tree_cast_shadow(hr_nd, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		if not bool(perf_preset.get("world_outline_pass", quality_tier > PerfProfile.Tier.MEDIUM)):
			PerfProfile.apply_outline_budget_to_subtree(hr_nd, false)
	hero_mech_rig = RigLoader.build_mech_rig(mid, 0, w_plus, true)
	if hero_mech_rig.has("root"):
		var mr_nd: Node3D = hero_mech_rig["root"] as Node3D
		# Render at 0.001 scale for 3 startup frames so GLES3 compiles Mech skinned+outline+X-Ray shaders BEFORE first [R] press!
		mr_nd.visible = true
		mr_nd.scale = Vector3(0.001, 0.001, 0.001)
		hero_anchor.add_child(mr_nd)
		_hero_mech_xray_mat = RigLoader.apply_hero_xray_silhouette(mr_nd)
		if _hero_mech_xray_mat != null:
			_hero_mech_xray_mat.set_meta("_is_hero_xray", true)
		if quality_tier == PerfProfile.Tier.LOW_MOBILE and combat != null:
			combat._set_tree_cast_shadow(mr_nd, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		if not bool(perf_preset.get("world_outline_pass", quality_tier > PerfProfile.Tier.MEDIUM)):
			PerfProfile.apply_outline_budget_to_subtree(mr_nd, false)
		_mech_gpu_prewarm_f = 3
		_xray_post_prewarm_synced = false
		_last_xray_hpos = Vector3(-9999.0, -9999.0, -9999.0)
		if hero_transform_pillar != null and is_instance_valid(hero_transform_pillar) and _transform_pillar_mat != null:
			_transform_pillar_mat.albedo_color = Color(0.40, 0.92, 1.0, 0.002)
			hero_transform_pillar.visible = true
	_hero_in_mech_vis = false
	var pid: String = str(ld.get("pet", "clockwork_parrot"))
	if pid != _hero_pkey or pet_node_3d == null or not is_instance_valid(pet_node_3d):
		if pet_node_3d != null and is_instance_valid(pet_node_3d):
			pet_node_3d.queue_free()
		pet_node_3d = RigLoader.build_pet_3d(pid)
		pet_node_3d.name = "HeroCompanionPet3D"
		pet_node_3d.scale = Vector3(ENTITY_SCALE, ENTITY_SCALE, ENTITY_SCALE)
		if world_root != null:
			world_root.add_child(pet_node_3d)
		_hero_pkey = pid
	_sync_hero_weapon_forge_aura()


func _sync_hero_weapon_forge_aura() -> void:
	## Luminous 3D Weapon Forge Glow Aura (+1..+3 Warm Gold, +4..+6 Ice Cyan, +7..+9 Royal Violet, +10 Solar Crimson!)
	if hero_anchor == null:
		return
	var wp: int = combat.weapon_plus if combat != null else 0
	var has_vault_gold: bool = (combat != null and combat.pvp_mode == 0 and bool(combat.get_vault_milestone_bonuses().get("gold_aura", false)))
	if wp <= 0 and not has_vault_gold:
		if _hero_forge_aura != null and is_instance_valid(_hero_forge_aura):
			_hero_forge_aura.visible = false
		return
	if _hero_forge_aura == null or not is_instance_valid(_hero_forge_aura):
		_hero_forge_aura = Node3D.new()
		_hero_forge_aura.name = "HeroWeaponForgeAura3D"
		_hero_forge_aura.position = Vector3(0.42, 0.92, 0.16)
		hero_anchor.add_child(_hero_forge_aura)
		_hero_forge_aura_mat = StandardMaterial3D.new()
		_hero_forge_aura_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_hero_forge_aura_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_hero_forge_aura_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_hero_forge_aura_mat.emission_enabled = true
		var ring_m := MeshInstance3D.new()
		var tm := TorusMesh.new(); tm.inner_radius = 0.24; tm.outer_radius = 0.32; tm.rings = 16; tm.ring_segments = 6
		ring_m.mesh = tm; ring_m.material_override = _hero_forge_aura_mat
		ring_m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_hero_forge_aura.add_child(ring_m)
		var core_m := MeshInstance3D.new()
		var cm := SphereMesh.new(); cm.radius = 0.14; cm.height = 0.28; cm.radial_segments = 8; cm.rings = 4
		core_m.mesh = cm; core_m.material_override = _hero_forge_aura_mat
		core_m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_hero_forge_aura.add_child(core_m)
	_hero_forge_aura.visible = not _hero_in_mech_vis
	var col: Color = Color(1.00, 0.78, 0.24, 0.78)
	var eng: float = 1.65
	var sc: float = 0.86 + float(wp) * 0.045
	if has_vault_gold and wp < 10:
		col = Color(1.00, 0.86, 0.26, 0.94); eng = 2.65; sc = maxf(sc, 1.18)
	elif wp >= 10:
		col = Color(1.00, 0.34, 0.18, 0.92); eng = 2.85
	elif wp >= 7:
		col = Color(0.84, 0.42, 1.00, 0.88); eng = 2.45
	elif wp >= 4:
		col = Color(0.28, 0.92, 1.00, 0.84); eng = 2.05
	_hero_forge_aura_mat.albedo_color = col
	_hero_forge_aura_mat.emission = col
	_hero_forge_aura_mat.emission_energy_multiplier = eng
	_hero_forge_aura.scale = Vector3(sc, sc, sc)


func _screen_dir_to_world_2d(scr_dir: Vector2) -> Vector2:
	## True Camera-Projected Isometric Direction (0.00 deg diagonal skew for WASD, Mobile Joystick & Skill Drag!)
	if scr_dir.length_squared() < 0.0001:
		return Vector2.ZERO
	if cam != null:
		var vp_c: Vector2 = get_viewport().get_visible_rect().size * 0.5
		var p0: Vector3 = cam.project_ray_origin(vp_c)
		var d0: Vector3 = cam.project_ray_normal(vp_c)
		var p1: Vector3 = cam.project_ray_origin(vp_c + scr_dir.normalized() * 120.0)
		var d1: Vector3 = cam.project_ray_normal(vp_c + scr_dir.normalized() * 120.0)
		if absf(d0.y) > 0.01 and absf(d1.y) > 0.01:
			var g0: Vector3 = p0 + d0 * (-p0.y / d0.y)
			var g1: Vector3 = p1 + d1 * (-p1.y / d1.y)
			var w2 := Vector2(g1.x - g0.x, g1.z - g0.z)
			if w2.length_squared() > 0.0001:
				return w2.normalized()
	return scr_dir.normalized().rotated(deg_to_rad(-CAM_YAW_DEG))


func _get_aim_world_pos() -> Vector2:
	if cam != null:
		var hit_p: Vector2 = _screen_to_ground(get_viewport().get_mouse_position())
		if hit_p.x > -9000.0:
			return hit_p
	return hero_pos + Vector2.from_angle(hero_facing) * 6.0


func _get_dash_move_dir(fallback_aim: Vector2) -> Vector2:
	var mv_d: Vector2 = _read_iso_wasd()
	if mv_d.length_squared() > 0.01:
		return mv_d.normalized()
	if mobile_rov != null and mobile_rov.active_mobile_mode and mobile_rov.joy_vector.length_squared() > 0.01:
		return _screen_dir_to_world_2d(mobile_rov.joy_vector as Vector2)
	if (time_acc - _last_wasd_t) <= 0.20 and _last_wasd_dir.length_squared() > 0.01:
		return _last_wasd_dir
	var to_a: Vector2 = fallback_aim - hero_pos
	if to_a.length_squared() > 0.01:
		return to_a.normalized()
	return Vector2.from_angle(hero_facing)


func _set_title_screen_open(open: bool) -> void:
	is_title_open = open
	if open:
		_cancel_active_charge()
		_lmb_held = false; _rmb_held = false; _mob_atk_held = false; _auto_chase_uid = -1
		hero_move_target = Vector2(-9999.0, -9999.0)
		if mobile_rov != null and mobile_rov.has_method("_reset_all_touches"):
			mobile_rov._reset_all_touches()
	if ui_layer != null:
		ui_layer.visible = not open
	if overlay_layer != null:
		overlay_layer.visible = not open
	if title_overlay != null:
		title_overlay.set_open(open)
		title_overlay.sync_layout(touch_ui_mode, _font_scale, _get_hud_safe_insets(touch_ui_mode))


func _on_title_enter_world() -> void:
	_set_title_screen_open(false)
	_unlock_audio_once()
	_sync_mobile_ui_layout()
	_sync_hud_buttons()
	if combat != null and combat.combat_audio != null and (audio_mgr == null or not audio_mgr.muted):
		combat.combat_audio.play_sfx("ui_click")
	if combat != null and not combat.starter_chosen:
		call_deferred("_open_starter_wizard", false)


func _is_char_modal_open() -> bool:
	return (char_modal != null and char_modal.is_open()) or (starter_wizard != null and starter_wizard.is_open()) or (craft_modal != null and craft_modal.is_open())


func _close_all_overlay_modals() -> void:
	if char_modal != null and char_modal.is_open():
		char_modal.set_open(false)
	if starter_wizard != null and starter_wizard.is_open():
		starter_wizard.set_open(false)
	if craft_modal != null and craft_modal.is_open():
		craft_modal.set_open(false)


func _open_starter_wizard(preview_only: bool = false) -> void:
	if starter_wizard == null or combat == null:
		return
	if combat.pvp_mode > 0:
		combat.show_toast("ห้ามเปิดคลังอาวุธระหว่างสู้ PvP!", Color(1.00, 0.42, 0.36), 2.2)
		return
	if dungeon_modal_open:
		_set_dungeon_modal(false)
	_close_all_overlay_modals()
	_cancel_active_charge()
	_lmb_held = false; _rmb_held = false; _mob_atk_held = false; _auto_chase_uid = -1
	hero_move_target = Vector2(-9999.0, -9999.0)
	_nav_waypoints.clear()
	_pending_talk_npc_id = ""
	if mobile_rov != null and mobile_rov.has_method("_reset_all_touches"):
		mobile_rov._reset_all_touches()
	starter_wizard.sync_layout(touch_ui_mode, _font_scale, _get_hud_safe_insets(touch_ui_mode))
	starter_wizard.set_open(true, preview_only)


func _open_craft_modal(cat_idx: int = 0, focus_item_id: String = "") -> void:
	if craft_modal == null or combat == null:
		return
	if combat.pvp_mode > 0:
		combat.show_toast("ห้ามเปิดโรงหลอมระหว่างสู้ PvP!", Color(1.00, 0.42, 0.36), 2.2)
		return
	if dungeon_modal_open:
		_set_dungeon_modal(false)
	_close_all_overlay_modals()
	_cancel_active_charge()
	_lmb_held = false; _rmb_held = false; _mob_atk_held = false; _auto_chase_uid = -1
	hero_move_target = Vector2(-9999.0, -9999.0)
	_nav_waypoints.clear()
	_pending_talk_npc_id = ""
	if mobile_rov != null and mobile_rov.has_method("_reset_all_touches"):
		mobile_rov._reset_all_touches()
	craft_modal.sync_layout(touch_ui_mode, _font_scale, _get_hud_safe_insets(touch_ui_mode))
	craft_modal.set_open(true, cat_idx, focus_item_id)


func _on_starter_wizard_confirmed(preview_only: bool, gender: String, gear_sel: Dictionary) -> void:
	if combat == null:
		return
	if preview_only:
		combat.set_hero_gender(gender)
		_rebuild_hero_rigs(combat.get_active_loadout_dict())
		combat.show_toast("◆ บันทึกรูปร่างนักรบ (%s) เรียบร้อย!" % ("หญิง" if gender == "f" else "ชาย"), Color(0.56, 1.00, 0.84), 2.4)
	else:
		var res: Dictionary = combat.complete_starter_wizard(gender, gear_sel)
		_rebuild_hero_rigs(res.get("loadout", combat.get_active_loadout_dict()) as Dictionary)
	_sync_hud_buttons()


func _on_craft_item_unlocked() -> void:
	_sync_hero_weapon_forge_aura()
	_sync_hud_buttons()


func _toggle_char_modal(tab_idx: int = -1, armory_mode: bool = false) -> void:
	if char_modal == null:
		return
	var next_open: bool = true if armory_mode else (not char_modal.is_open())
	if next_open:
		if combat != null and combat.pvp_mode > 0:
			var pvp_char_msg: String = "ห้ามเปิดหน้าต่างตัวละครระหว่างสู้ PvP!" if touch_ui_mode else "ห้ามเปิดหน้าต่างตัวละคร [K] ระหว่างสู้ PvP!"
			combat.show_toast(pvp_char_msg, Color(1.00, 0.42, 0.36), 2.2)
			return
		if dungeon_modal_open:
			_set_dungeon_modal(false)
		if combat != null:
			combat._mob_quest_expanded = false
		mobile_menu_expanded = false
		_sync_mobile_ui_layout()
		_cancel_active_charge()
		_lmb_held = false; _rmb_held = false; _mob_atk_held = false; _auto_chase_uid = -1
		hero_move_target = Vector2(-9999.0, -9999.0)
		_nav_waypoints.clear()
		_pending_talk_npc_id = ""
		if mobile_rov != null and mobile_rov.has_method("_reset_all_touches"):
			mobile_rov._reset_all_touches()
	char_modal.set_open(next_open, tab_idx, armory_mode)


func _on_char_gear_changed() -> void:
	if combat == null:
		return
	_cancel_active_charge()
	_rebuild_hero_rigs(combat.get_active_loadout_dict())
	if combat.combat_audio != null and (audio_mgr == null or not audio_mgr.muted):
		combat.combat_audio.play_sfx("ui_click")
	_sync_hud_buttons()


func _on_char_stats_changed() -> void:
	if combat != null and combat.combat_audio != null and (audio_mgr == null or not audio_mgr.muted):
		combat.combat_audio.play_sfx("ui_click")
	_sync_hud_buttons()


func _on_char_modal_closed() -> void:
	if combat != null:
		combat.armory_npc_unlocked = false
	_sync_hud_buttons()


func _open_pvp_3d_arena_scene() -> void:
	## Saves current shared hero profile, releases Open-World VRAM caches, restores cached outlines & switches via AppSceneLoader!
	var loader: Node = get_node_or_null("/root/AppSceneLoader")
	if loader != null and bool(loader.get("is_loading")):
		return
	if combat != null and combat.pvp_mode > 0:
		var chk_pvp: Dictionary = combat.can_change_pvp_mode(0, hero_pos)
		if not bool(chk_pvp["ok"]):
			combat.show_toast(str(chk_pvp["reason"]), Color(1.00, 0.42, 0.36), 2.4)
			return
	if combat != null:
		combat.save_progress()
	if audio_mgr != null:
		audio_mgr.set_muted(true)
	if combat != null:
		combat.sync_audio_muted(true)
	RigLoader.restore_cached_outlines()
	RigLoader.reset_xray_strength()
	GothicCombatOverlay.reset_static_state()
	BiomeKit.clear_static_caches()
	if loader != null and loader.has_method("transition_to_scene"):
		loader.call("transition_to_scene", "res://scenes/pvp_3d_arena.tscn", "กำลังเข้าสู่ลานประลอง PvP 3D (10v10)...")
	else:
		get_tree().change_scene_to_file("res://scenes/pvp_3d_arena.tscn")


func _return_to_boot_cover_scene() -> void:
	## Saves progress & returns cleanly to the Key-Art Boot / Login Cover screen!
	var loader: Node = get_node_or_null("/root/AppSceneLoader")
	if loader != null and bool(loader.get("is_loading")):
		return
	if combat != null and combat.pvp_mode > 0:
		var chk_ret: Dictionary = combat.can_change_pvp_mode(0, hero_pos)
		if not bool(chk_ret["ok"]):
			combat.show_toast(str(chk_ret["reason"]), Color(1.00, 0.42, 0.36), 2.4)
			return
	if combat != null:
		combat.save_progress()
	if audio_mgr != null:
		audio_mgr.set_muted(true)
	if combat != null:
		combat.sync_audio_muted(true)
	RigLoader.restore_cached_outlines()
	RigLoader.reset_xray_strength()
	GothicCombatOverlay.reset_static_state()
	BiomeKit.clear_static_caches()
	if loader != null and loader.has_method("transition_to_scene"):
		loader.call("transition_to_scene", "res://scenes/boot_cover_scene.tscn", "กำลังกลับสู่หน้าปกเกม & เข้าสู่ระบบ...")
	else:
		get_tree().change_scene_to_file("res://scenes/boot_cover_scene.tscn")


func _can_start_charge(slot_idx: int) -> bool:
	if combat == null or combat.sim == null or is_title_open or dungeon_modal_open or _is_char_modal_open() or is_vista_mode or is_sitting_bench:
		return false
	if not bool(combat.sim.hero.get("alive", true)) or float(combat.sim.hero.get("stun_t", 0.0)) > 0.02:
		return false
	var cds: Array = combat.sim.hero.get("skill_cds", []) as Array
	if slot_idx >= 0 and slot_idx < cds.size() and float(cds[slot_idx]) > 0.05:
		return false
	return true


func _can_buffer_skill_press(slot_idx: int) -> bool:
	if combat == null or combat.sim == null or is_title_open or dungeon_modal_open or _is_char_modal_open() or is_vista_mode or is_sitting_bench:
		return false
	if not bool(combat.sim.hero.get("alive", true)):
		return false
	var st_t: float = float(combat.sim.hero.get("stun_t", 0.0))
	if st_t > 0.24:
		return false
	var cds: Array = combat.sim.hero.get("skill_cds", []) as Array
	if slot_idx >= 0 and slot_idx < cds.size() and float(cds[slot_idx]) > 0.22:
		return false
	return (st_t > 0.02) or (slot_idx >= 0 and slot_idx < cds.size() and float(cds[slot_idx]) > 0.05)


func _cancel_active_charge(clear_shout: bool = true) -> void:
	var was_sk_charge: bool = (_charge_slot in [0, 1])
	_charge_slot = -1
	_charge_t = 0.0
	_charge_hold_t = 0.0
	_charge_ping_stage = 0
	_charge_from_hud = false
	_charge_from_rmb = false
	_charge_drag_dir = Vector2.ZERO
	_charge_drag_mag = 1.0
	if mobile_rov != null and mobile_rov.has_method("clear_skill_touch"):
		mobile_rov.clear_skill_touch()
	if combat != null:
		combat.hero_charge_slot = -1
		combat.hero_charge_ratio = 0.0
		combat.hero_aim_pos = Vector2(-9999.0, -9999.0)
		if combat.sim != null:
			combat.sim.hero["charging_slow"] = false
			combat.sim.hero["charge_ratio"] = 0.0
			combat.sim.hero["charge_stage"] = 0
			if was_sk_charge and clear_shout:
				combat.sim.hero["skill_shout_t"] = 0.0


func _begin_charge(slot_idx: int, from_hud: bool, from_rmb: bool = false) -> void:
	if not _can_start_charge(slot_idx):
		# Feed CombatSim's 0.22s CD / 0.24s Stun Input Buffer instead of dropping the player's Q/E press!
		if _can_buffer_skill_press(slot_idx):
			if mobile_rov != null and mobile_rov.has_method("clear_skill_touch"):
				mobile_rov.clear_skill_touch()
			_on_combat_slot(slot_idx, from_hud, 0.0)
		elif mobile_rov != null and mobile_rov.has_method("clear_skill_touch"):
			mobile_rov.clear_skill_touch()
		return
	if _charge_slot >= 0 and _charge_slot != slot_idx:
		_flush_active_charge(_charge_from_hud)
	_charge_slot = slot_idx
	_charge_t = 0.0
	_charge_hold_t = 0.0
	_charge_ping_stage = 0
	_charge_from_hud = from_hud
	_charge_from_rmb = from_rmb
	_charge_drag_dir = Vector2.ZERO
	_charge_drag_mag = 1.0
	combat.sim.player_charge_broken = false
	combat.sim.hero["charging_slow"] = (slot_idx <= 1)
	# Show instant overhead cast name on press just like PvP 3D Arena!
	if slot_idx in [0, 1]:
		var sks_b: Array = combat.sim.get_active_skills_for_unit(combat.sim.hero)
		if slot_idx < sks_b.size():
			var sk_nm: String = str((sks_b[slot_idx] as Dictionary).get("name_th", ""))
			if not sk_nm.is_empty():
				combat.sim.hero["skill_shout_txt"] = sk_nm
				combat.sim.hero["skill_shout_t"] = 1.05
				combat.sim.hero["skill_shout_max"] = 1.05


func _on_combat_slot(slot_idx: int, from_hud_btn: bool = false, charge_ratio: float = 0.0, custom_aim_dir: Vector2 = Vector2.ZERO, drag_mag: float = 1.0) -> void:
	if combat == null or combat.sim == null or is_title_open or dungeon_modal_open or _is_char_modal_open() or is_vista_mode:
		return
	if is_sitting_bench:
		_stand_up_from_sit()
	# Preserve active RMB steering when swinging in MOBA/Hybrid; clear stale walk waypoints on single taps!
	if not _rmb_held:
		hero_move_target = Vector2(-9999.0, -9999.0)
	if slot_idx == 5:
		# Cancel-safe 2.8s Charge: ONLY cancel active Q/E charge when Boots Dash is actually ready (never waste charge on CD!)
		var cds_d: Array = combat.sim.hero.get("skill_cds", []) as Array
		var dash_ready_now: bool = (cds_d.size() <= 5) or (float(cds_d[5]) <= 0.05)
		if _charge_slot in [0, 1]:
			if not dash_ready_now:
				return
			_cancel_active_charge()
		# Dash strictly follows drag / WASD / Mobile Joystick / Hero facing — NEVER dashes into nearest enemy!
		var d_dir: Vector2 = custom_aim_dir.normalized() if custom_aim_dir.length_squared() > 0.01 else _get_dash_move_dir(hero_pos + Vector2.from_angle(hero_facing) * 4.5)
		combat.sim.trigger_hero_skill(5, hero_pos + d_dir * (4.5 * (1.0 + charge_ratio * 0.20)), charge_ratio)
		return
	if slot_idx == 4 or slot_idx == 6:
		combat.sim.trigger_hero_skill(slot_idx, hero_pos, 0.0)
		return

	# Resolve real effective skill range for drag-distance scaling & PvP quick-tap lock snap!
	var sk_rng_eff: float = combat.get_hero_attack_range()
	if slot_idx in [0, 1]:
		var sks_e: Array = combat.sim.get_active_skills_for_unit(combat.sim.hero)
		if slot_idx < sks_e.size():
			sk_rng_eff = maxf(2.4, float((sks_e[slot_idx] as Dictionary).get("range", 5.5))) * (1.20 if charge_ratio >= 0.96 else (1.10 if charge_ratio >= 0.48 else 1.0))

	var aim_p: Vector2 = Vector2(-9999.0, -9999.0)
	if custom_aim_dir.length_squared() > 0.01:
		aim_p = hero_pos + custom_aim_dir.normalized() * (sk_rng_eff * clampf(drag_mag, 0.28, 1.0))
	elif from_hud_btn:
		# Clicked bottom HUD action button / Mobile Tap -> Smart Auto-Aim preferring Locked Target within range!
		var lk_h: Dictionary = combat.get_locked_target_unit()
		if not lk_h.is_empty() and hero_pos.distance_to(lk_h["pos"] as Vector2) <= sk_rng_eff + 2.2:
			aim_p = lk_h["pos"] as Vector2
		else:
			aim_p = combat.find_nearest_enemy_pos(hero_pos, maxf(10.0, sk_rng_eff + 2.5))
		if aim_p.x < -9000.0:
			aim_p = hero_pos + Vector2.from_angle(hero_facing) * minf(6.0, sk_rng_eff)
	else:
		# PC Mouse skills ALWAYS respect actual cursor aim direction (never hijacked by auto-lock!).
		# Snap to locked target ONLY for normal attacks or touch-mode quick-taps without mouse cursor.
		if slot_idx < 0 or (touch_ui_mode and slot_idx in [0, 1] and charge_ratio < 0.14):
			var lk_u: Dictionary = combat.get_locked_target_unit()
			var snap_lim: float = (combat.get_hero_attack_range() + 1.4) if slot_idx < 0 else (sk_rng_eff + 1.8)
			if not lk_u.is_empty() and hero_pos.distance_to(lk_u["pos"] as Vector2) <= snap_lim:
				aim_p = lk_u["pos"] as Vector2
		if aim_p.x < -9000.0:
			aim_p = _get_aim_world_pos()
	if slot_idx < 0:
		combat.sim.trigger_hero_normal_attack(aim_p, combat.locked_target_uid)
	else:
		combat.sim.trigger_hero_skill(slot_idx, aim_p, charge_ratio)
		if not from_hud_btn:
			combat.add_ground_click_marker(aim_p, "skill")


func _on_hud_slot_hold(slot_idx: int, is_down: bool) -> void:
	## Mouse-Only Hold-to-Charge for Q/E HUD buttons! Quick click casts instantly; hold >= 48%/96% charges Stage 1 & 2!
	_unlock_audio_once()
	if is_down:
		_begin_charge(slot_idx, true)
	else:
		if _charge_slot == slot_idx:
			_flush_active_charge(true)


func _flush_active_charge(from_hud_btn: bool, custom_aim_dir: Vector2 = Vector2.ZERO, drag_mag: float = 1.0) -> void:
	if _charge_slot < 0:
		return
	var rel_sl: int = _charge_slot
	var max_s: float = DASH_CHARGE_MAX_SEC if rel_sl == 5 else CHARGE_MAX_SEC
	var ch_r: float = clampf(_charge_t / max_s, 0.0, 1.0) if _charge_hold_t >= 0.16 else 0.0
	var eff_dir: Vector2 = custom_aim_dir if custom_aim_dir.length_squared() > 0.01 else _charge_drag_dir
	var eff_mag: float = drag_mag if custom_aim_dir.length_squared() > 0.01 else _charge_drag_mag
	_cancel_active_charge()
	_on_combat_slot(rel_sl, from_hud_btn, ch_r, eff_dir, eff_mag)


func _setup_mobile_rov_controls() -> void:
	mobile_rov = MobileRovScript.new()
	mobile_rov.name = "WorldMobileRovControls"
	ui_layer.add_child(mobile_rov)
	mobile_rov.attack_held_changed.connect(func(held: bool) -> void:
		_unlock_audio_once()
		_mob_atk_held = held
		if held:
			if combat != null:
				combat.sync_locked_target()
			_on_combat_slot(-1, true)
		else:
			_auto_chase_uid = -1
	)
	mobile_rov.skill_press_started.connect(func(sl: int) -> void:
		_unlock_audio_once()
		if sl == 5:
			# Cancel-safe 0ms Mobile Dash: breaks Q/E charge ONLY when Boots Dash is ready (never cancels charge on CD!)
			_on_combat_slot(5, true, 0.0)
			return
		if sl in [0, 1]:
			_begin_charge(sl, true)
	)
	mobile_rov.skill_drag_aim.connect(func(_sl: int, drag_d: Vector2) -> void:
		if _sl != _charge_slot:
			return
		var dlen: float = drag_d.length()
		if dlen <= 0.16:
			# Thumb returned inside center deadzone -> cleanly reset back to smart auto-aim!
			_charge_drag_dir = Vector2.ZERO
			_charge_drag_mag = 1.0
		elif combat != null and combat.sim != null:
			var aim_w: Vector2 = _screen_dir_to_world_2d(drag_d)
			_charge_drag_dir = aim_w
			_charge_drag_mag = clampf(dlen, 0.28, 1.0)
			hero_facing = aim_w.angle()
			combat.sim.hero["facing"] = hero_facing
			combat.sim.hero["visual_facing"] = hero_facing
	)
	mobile_rov.skill_released.connect(func(sl: int, drag_d: Vector2, cancelled: bool) -> void:
		_unlock_audio_once()
		if sl == 5:
			return # Mobile Dash already fired instantaneously on touch-down!
		if sl == 4 or sl == 6:
			# MobileRovControls emits skill_released immediately on touch-down for Chest [4] & Potion [6]!
			if not cancelled:
				_on_combat_slot(sl, true, 0.0)
			return
		if cancelled:
			if _charge_slot == sl:
				_cancel_active_charge()
			return
		var dlen_r: float = drag_d.length()
		var w_dir: Vector2 = _screen_dir_to_world_2d(drag_d) if dlen_r > 0.16 else _charge_drag_dir
		var w_mag: float = clampf(dlen_r, 0.28, 1.0) if dlen_r > 0.16 else _charge_drag_mag
		if _charge_slot == sl:
			_flush_active_charge(true, w_dir, w_mag)
		# If _charge_slot != sl (e.g. broken by stun/telegraph or already auto-released), never re-fire on finger lift!
	)
	mobile_rov.mech_pressed.connect(func() -> void:
		_unlock_audio_once()
		_on_combat_mech()
	)
	mobile_rov.camera_pinch_zoom.connect(func(ratio: float) -> void:
		if not is_vista_mode:
			target_zoom = clampf(target_zoom * ratio, ZOOM_MIN, ZOOM_MAX)
	)
	mobile_rov.world_tapped.connect(_on_mobile_world_tapped)


func _on_mobile_world_tapped(tap_pos: Vector2) -> void:
	## Mobile Tap-to-Lock Enemy & Tap-to-Talk NPC directly on the 3D viewport!
	if not _world_built or is_title_open or dungeon_modal_open or _is_char_modal_open() or (starter_wizard != null and starter_wizard.is_open()):
		return
	_unlock_audio_once()
	if is_vista_mode:
		is_vista_mode = false
		return
	if combat != null:
		var picked: Dictionary = combat.pick_enemy_at_screen_pos(cam, tap_pos)
		if not picked.is_empty():
			var puid: int = int(picked["uid"])
			combat.locked_target_uid = puid
			combat._lock_was_auto = false
			_pending_talk_npc_id = ""
			combat.add_ground_click_marker(picked["pos"] as Vector2, "attack")
			return
	var picked_npc: Dictionary = _pick_npc_at_screen_pos(tap_pos)
	if not picked_npc.is_empty():
		var nid_c: String = str(picked_npc.get("id", ""))
		var npos_c: Vector2 = picked_npc["pos"] as Vector2
		_auto_chase_uid = -1
		if hero_pos.distance_to(npos_c) <= 3.2:
			_open_npc_spot_by_id(nid_c)
		else:
			if is_sitting_bench:
				_stand_up_from_sit()
			_pending_talk_npc_id = nid_c
			var stop_dir: Vector2 = (npos_c - hero_pos).normalized()
			var talk_dest: Vector2 = npos_c - stop_dir * 1.55
			_nav_waypoints = _build_quest_waypoints(hero_pos, talk_dest)
			hero_move_target = _nav_waypoints.pop_front() if not _nav_waypoints.is_empty() else ChunkData.resolve_walkable_pos(talk_dest, talk_dest, 0.45)
			_click_stall_t = 0.0
			if combat != null:
				combat.add_ground_click_marker(npos_c, "walk")
		return
	# Also support tapping glowing Waystones, PvP War Banner, and Portals (when not mid-Boss/Gauntlet!)
	var in_boss_or_g: bool = (combat != null and (combat._active_boss_uid >= 0 or combat.gauntlet_active))
	var best_sp: Dictionary = {}
	var best_sp_px: float = 54.0
	for sp in interact_spots:
		if not str(sp.get("npc_id", "")).is_empty():
			continue
		if in_boss_or_g and not str(sp.get("portal_kind", "")).is_empty():
			continue
		if str(sp.get("portal_kind", "")).is_empty() and str(sp.get("warp_kind", "")).is_empty() and not bool(sp.get("is_war_banner", false)):
			continue
		var sp2: Vector2 = sp["pos"] as Vector2
		var sy: float = float(sp.get("_cached_y", ChunkData.sample_walkable_y(sp2.x, sp2.y)))
		var p3 := Vector3(sp2.x, sy + 0.9, sp2.y)
		if cam == null or cam.is_position_behind(p3):
			continue
		var px_d: float = cam.unproject_position(p3).distance_to(tap_pos)
		if px_d < best_sp_px:
			best_sp_px = px_d
			best_sp = sp
	if not best_sp.is_empty():
		var sp_p2: Vector2 = best_sp["pos"] as Vector2
		if hero_pos.distance_to(sp_p2) <= float(best_sp.get("radius", 2.8)) + 0.6:
			_set_dungeon_modal(true, best_sp)
		else:
			if is_sitting_bench:
				_stand_up_from_sit()
			_auto_chase_uid = -1
			_pending_talk_npc_id = ""
			var sdir: Vector2 = (sp_p2 - hero_pos).normalized()
			var dest_sp: Vector2 = sp_p2 - sdir * 1.4
			_nav_waypoints = _build_quest_waypoints(hero_pos, dest_sp)
			hero_move_target = _nav_waypoints.pop_front() if not _nav_waypoints.is_empty() else ChunkData.resolve_walkable_pos(dest_sp, dest_sp, 0.45)
			_click_stall_t = 0.0
			if combat != null:
				combat.add_ground_click_marker(sp_p2, "walk")


func _recall_to_camp() -> void:
	## Guarded Recall back to Emerald Harbor Camp:
	## - During active Boss/Gauntlet: requires 2nd confirmation tap within 3.5s (prevents accidental Boss/Wave-5 wipe!)
	## - During normal wild combat (<3.0s since combat): blocked cleanly (no free 1 HP god-escape!)
	if combat == null or combat.pvp_mode > 0 or (combat.sim != null and not bool(combat.sim.hero.get("alive", true))):
		return
	if is_title_open or dungeon_modal_open or _is_char_modal_open() or is_vista_mode:
		return
	_unlock_audio_once()
	var now_ms: int = Time.get_ticks_msec()
	var in_boss_g: bool = (combat._active_boss_uid >= 0 or combat.gauntlet_active)
	if in_boss_g:
		if now_ms > _recall_confirm_until_ms:
			_recall_confirm_until_ms = now_ms + 3500
			combat.show_toast("⚠ กำลังสู้บอส/หอคอย! แตะ [↩ ค่าย] อีกครั้งใน 3 วิเพื่อยืนยันกลับค่าย", Color(1.00, 0.78, 0.28), 3.2)
			return
		_recall_confirm_until_ms = 0
	elif combat.sim != null and (combat.sim.sim_time - float(combat.sim.hero.get("last_combat_t", -99.0))) < 3.0:
		combat.show_toast("◆ อยู่ระหว่างต่อสู้! ถอยออกจากการต่อสู้ 3 วิ ก่อนวาร์ปกลับค่าย", Color(1.00, 0.56, 0.34), 2.4)
		return
	_cancel_active_charge()
	_auto_chase_uid = -1
	_nav_waypoints.clear()
	_pending_talk_npc_id = ""
	if is_sitting_bench:
		_stand_up_from_sit()
	if combat._active_boss_uid >= 0:
		combat.despawn_portal_boss("บอสประจำประตูมิติล่าถอยกลับไปแล้ว")
	if combat.gauntlet_active:
		combat.cancel_rift_gauntlet("ยกเลิกหอคอยรอยแยกจากการวาร์ปกลับค่าย")
	var dest: Vector2 = ChunkData.resolve_walkable_pos(Vector2(-1.2, 8.2), Vector2(-1.2, 8.2), 0.52)
	hero_pos = dest
	_last_sim_hero_pos = dest
	hero_move_target = Vector2(-9999.0, -9999.0)
	if combat.sim != null:
		combat.sim.hero["pos"] = dest
		combat.sim.hero["elev_y"] = ChunkData.sample_walkable_y(dest.x, dest.y)
		combat.sim._spawn_dmg_num(dest, "✦ วาร์ปกลับแคมป์!", Color(0.32, 0.96, 0.88), true)
	combat.show_toast("✦ วาร์ปกลับแคมป์ท่าเรือมรกตแล้ว!", Color(0.36, 0.96, 0.82), 2.4)
	if combat.combat_audio != null and not combat.combat_audio.muted:
		combat.combat_audio.play_sfx("heal")
	_sync_hud_buttons()


func _unlock_audio_once() -> void:
	if _web_audio_unlocked:
		return
	var is_m_now: bool = (audio_mgr != null and audio_mgr.muted)
	if is_m_now:
		return # Never poison WebAudio unlock flag while muted; wait until unmuted gesture!
	_web_audio_unlocked = true
	if combat != null and combat.combat_audio != null and combat.combat_audio.has_method("unlock_web_audio"):
		combat.combat_audio.unlock_web_audio()
		if combat.combat_audio._ambient_player != null:
			combat.combat_audio._ambient_player.stop()
	if audio_mgr != null and not audio_mgr.muted:
		for ch_a in audio_mgr.get_children():
			if ch_a is AudioStreamPlayer and not (ch_a as AudioStreamPlayer).playing:
				(ch_a as AudioStreamPlayer).play()


func _get_hud_safe_insets(is_mob: bool) -> Dictionary:
	var ins: Dictionary = {"left": 0.0, "right": 0.0, "top": 0.0, "bottom": 0.0}
	if not is_mob:
		return ins
	var vp_sz: Vector2 = get_viewport().get_visible_rect().size
	var web_ins: Dictionary = MobileRovControls.get_web_safe_insets(vp_sz, true)
	ins["left"] = float(web_ins.get("left", 0.0))
	ins["right"] = float(web_ins.get("right", 0.0))
	ins["top"] = float(web_ins.get("top", 0.0))
	ins["bottom"] = float(web_ins.get("bottom", 0.0))
	if OS.has_feature("ios") or OS.has_feature("android"):
		var sa: Rect2i = DisplayServer.get_display_safe_area()
		var win_sz: Vector2i = DisplayServer.window_get_size()
		if win_sz.x > 0 and win_sz.y > 0 and sa.size.x > 0 and sa.size.y > 0:
			var sx: float = vp_sz.x / float(win_sz.x)
			var sy: float = vp_sz.y / float(win_sz.y)
			# Assign directly (NEVER maxf against stale side!) so 180-deg Dynamic Island / punch-hole flips cleanly!
			var nl: float = float(sa.position.x) * sx
			var nt: float = float(sa.position.y) * sy
			var nr: float = float(win_sz.x - sa.end.x) * sx
			var nb: float = float(win_sz.y - sa.end.y) * sy
			if nl > 1.0 or nr > 1.0 or nt > 1.0 or nb > 1.0:
				ins["left"] = clampf((nl + 6.0) if nl > 1.0 else 10.0, 0.0, 136.0)
				ins["top"] = clampf(nt, 0.0, 56.0)
				ins["right"] = clampf((nr + 6.0) if nr > 1.0 else 10.0, 0.0, 136.0)
				ins["bottom"] = clampf(maxf(8.0, nb + 4.0) if nb > 1.0 else 8.0, 0.0, 56.0)
	if not _debug_safe_insets_override.is_empty():
		ins["left"] = clampf(float(_debug_safe_insets_override.get("left", 0.0)), 0.0, 136.0)
		ins["top"] = clampf(float(_debug_safe_insets_override.get("top", 0.0)), 0.0, 56.0)
		ins["right"] = clampf(float(_debug_safe_insets_override.get("right", 0.0)), 0.0, 136.0)
		ins["bottom"] = clampf(float(_debug_safe_insets_override.get("bottom", 0.0)), 0.0, 56.0)
	return ins


func _sync_mobile_ui_layout() -> void:
	## Decoupled! Graphics tier [F3] NEVER hijacks PC mouse controls or cancels active PC Q/E charge!
	var is_mob_ui: bool = touch_ui_mode
	if is_mob_ui != _prev_mob_ui:
		_prev_mob_ui = is_mob_ui
		if not is_mob_ui and _charge_slot >= 0:
			_cancel_active_charge()
	var safe_ins: Dictionary = _get_hud_safe_insets(is_mob_ui)
	var safe_l: float = float(safe_ins["left"])
	var safe_r: float = float(safe_ins["right"])
	var safe_t: float = float(safe_ins["top"])
	var safe_b: float = float(safe_ins["bottom"])
	if mobile_rov != null:
		mobile_rov.lite_draw_mode = (quality_tier == PerfProfile.Tier.LOW_MOBILE) or (PerfProfile.is_native_mobile() and quality_tier <= PerfProfile.Tier.MEDIUM)
		mobile_rov.set_safe_insets(safe_ins)
		mobile_rov.set_mobile_mode(is_mob_ui)
		mobile_rov.set_user_scales(1.22 if mobile_btn_large else 1.00, 1.15 if mobile_btn_large else 1.00)
	if combat != null:
		combat.set_mobile_hud_mode(is_mob_ui, mobile_menu_expanded, safe_ins)
	# Compact Mobile Top Banner (auto-hidden during Mobile PvP so Scoreboard never overlaps!) & iPad/Phone Adaptive Minimap!
	var in_pvp_ui: bool = (combat != null and combat.pvp_mode > 0)
	var vp_sz_ui: Vector2 = get_viewport().get_visible_rect().size if get_viewport() != null else Vector2(1280.0, 720.0)
	var aspect_ui: float = vp_sz_ui.x / maxf(1.0, vp_sz_ui.y)
	# Under 1280x720 canvas_items+expand, phones always have vp.y==720 & aspect>=1.65; only 4:3/3:2 tablets (aspect<=1.55) use tablet sizing!
	var is_tablet_ui: bool = is_mob_ui and (aspect_ui <= 1.55 or minf(vp_sz_ui.x, vp_sz_ui.y) >= 780.0)
	if ui_layer != null:
		var top_b: PanelContainer = ui_layer.get_node_or_null("TopLocationBanner") as PanelContainer
		if top_b != null:
			top_b.visible = not (is_mob_ui and in_pvp_ui)
			if lbl_zone_sub != null:
				lbl_zone_sub.visible = not is_mob_ui
			var top_corners: Control = top_b.get_node_or_null("RuneBrassCorners") as Control
			if top_corners != null:
				top_corners.visible = not is_mob_ui
			if is_mob_ui:
				top_b.offset_left = -146; top_b.offset_right = 146
				top_b.offset_top = 8.0 + safe_t; top_b.offset_bottom = 44.0 + safe_t
				top_b.reset_size()
			else:
				top_b.offset_left = -215; top_b.offset_right = 215
				top_b.offset_top = 12; top_b.offset_bottom = 74
				top_b.reset_size()
		var tool_nd: Control = ui_layer.get_node_or_null("TopLeftSettingsBar") as Control
		if tool_nd != null:
			tool_nd.position = Vector2(14.0 + safe_l, 10.0 + safe_t) if is_mob_ui else Vector2(14.0, 14.0)
		var mm_b: PanelContainer = ui_layer.get_node_or_null("TopRightMinimapPanel") as PanelContainer
		if mm_b != null:
			mm_b.grow_horizontal = Control.GROW_DIRECTION_BEGIN
			var mm_px: float = 136.0 if is_tablet_ui else (104.0 if is_mob_ui else 160.0)
			if minimap_ctrl != null:
				minimap_ctrl.custom_minimum_size = Vector2(mm_px, mm_px)
			if is_mob_ui:
				mm_b.offset_left = -(mm_px + 20.0) - safe_r; mm_b.offset_right = -12.0 - safe_r
				mm_b.offset_top = 10.0 + safe_t; mm_b.offset_bottom = (mm_px + 18.0) + safe_t
			else:
				mm_b.offset_left = -182; mm_b.offset_right = -14
				mm_b.offset_top = 14; mm_b.offset_bottom = 182
			mm_b.reset_size()
			if minimap_ctrl != null:
				minimap_ctrl.queue_redraw()
	if btn_menu_toggle != null:
		btn_menu_toggle.visible = true # Unified clean [◆ ตั้งค่า] toggle on BOTH PC & Mobile (zero top-left clutter!)
		btn_menu_toggle.text = "× ปิดเมนู" if mobile_menu_expanded else "◆ ตั้งค่า"
	if tool_scroll_box != null:
		tool_scroll_box.visible = mobile_menu_expanded
		if mobile_menu_expanded:
			var vp_h_m: float = get_viewport().get_visible_rect().size.y if get_viewport() != null else 720.0
			var grid_min: Vector2 = tool_grid_box.get_combined_minimum_size() if tool_grid_box != null else Vector2(280.0, 280.0)
			# Keep Settings Drawer cleanly above the bottom edge & left joystick on short phones (360-375px / Large Font)!
			var avail_h: float = maxf(160.0, vp_h_m - (68.0 + safe_t + safe_b + (180.0 if is_mob_ui else 40.0)))
			var box_h: float = minf(grid_min.y + 8.0, avail_h)
			var box_w: float = maxf(grid_min.x + 16.0, 260.0)
			tool_scroll_box.custom_minimum_size = Vector2(box_w, box_h)
	elif tool_grid_box != null:
		tool_grid_box.visible = mobile_menu_expanded
	if hint_panel_box != null:
		var boss_vis_h: bool = (combat != null and combat._boss_bar_panel != null and combat._boss_bar_panel.visible)
		hint_panel_box.visible = (not is_mob_ui) and (not mobile_menu_expanded) and (not in_pvp_ui) and (not boss_vis_h)
		_reposition_hint_panel()
	if btn_sit_prompt != null:
		if is_mob_ui:
			# Centered at 0.44 & capped width (280px) so long Thai prompts NEVER collide with Left Joystick or Right [ยาฮีล] at 1.22x Large Buttons!
			btn_sit_prompt.grow_horizontal = Control.GROW_DIRECTION_END
			btn_sit_prompt.clip_text = true
			btn_sit_prompt.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			btn_sit_prompt.custom_minimum_size = Vector2(280, 42)
			btn_sit_prompt.anchor_left = 0.44; btn_sit_prompt.anchor_right = 0.44
			btn_sit_prompt.offset_left = -140; btn_sit_prompt.offset_right = 140
			btn_sit_prompt.offset_top = -156.0 - safe_b; btn_sit_prompt.offset_bottom = -114.0 - safe_b
		else:
			btn_sit_prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH
			btn_sit_prompt.clip_text = false
			btn_sit_prompt.custom_minimum_size = Vector2(0, 42)
			btn_sit_prompt.anchor_left = 0.5; btn_sit_prompt.anchor_right = 0.5
			btn_sit_prompt.offset_left = -165; btn_sit_prompt.offset_right = 165
			btn_sit_prompt.offset_top = -182; btn_sit_prompt.offset_bottom = -140
		btn_sit_prompt.reset_size()
	_apply_font_scale()
	_sync_hud_buttons()


func _apply_font_scale() -> void:
	## One-tap Accessibility Large Text (+20%) across HUD, Quest Card, Modals, Settings, and 2D Overlays!
	_font_scale = 1.20 if font_large_mode else 1.00
	var s: float = _font_scale
	if lbl_zone_name != null:
		lbl_zone_name.add_theme_font_size_override("font_size", int(round(19.0 * s)))
	if lbl_zone_sub != null:
		lbl_zone_sub.add_theme_font_size_override("font_size", int(round(13.0 * s)))
	if lbl_info != null:
		lbl_info.add_theme_font_size_override("font_size", int(round(13.0 * s)))
	if btn_sit_prompt != null:
		btn_sit_prompt.add_theme_font_size_override("font_size", int(round(16.0 * s)))
	if lbl_modal_title != null:
		lbl_modal_title.add_theme_font_size_override("font_size", int(round(19.0 * s)))
	if lbl_modal_desc != null:
		lbl_modal_desc.add_theme_font_size_override("font_size", int(round(15.0 * s)))
	for b_ctrl in [btn_menu_toggle, btn_char_modal, btn_recall_camp, btn_zones, btn_rain, btn_time, btn_audio, btn_quality, btn_fps_cap, btn_pvp, btn_pvp_arena_scene, btn_touch_mode, btn_btn_size, btn_reduce_motion, btn_font_size, btn_pc_scheme, btn_modal_action, btn_modal_action2, btn_modal_craft, btn_modal_close]:
		if b_ctrl != null:
			(b_ctrl as Button).add_theme_font_size_override("font_size", int(round(14.0 * s)))
	var safe_s: Dictionary = _get_hud_safe_insets(touch_ui_mode)
	if char_modal != null:
		char_modal.sync_layout(touch_ui_mode, s, safe_s)
	if title_overlay != null:
		title_overlay.sync_layout(touch_ui_mode, s, safe_s)
	if combat != null and combat.has_method("apply_font_scale"):
		combat.apply_font_scale(s)
	if mobile_rov != null and mobile_rov.has_method("set_font_scale"):
		mobile_rov.set_font_scale(s)
	if npc_label_overlay != null:
		npc_label_overlay.queue_redraw()
	if zone_overlay != null:
		zone_overlay.queue_redraw()
	if minimap_ctrl != null:
		minimap_ctrl.queue_redraw()
	_reposition_hint_panel()


func _reposition_hint_panel() -> void:
	## Keeps PC Keybind Hint Bar 100% clear of TopLocationBanner, PvP Scoreboard & Boss Bar on 1280x720, 4:3, 5:4 & +20% Large Font!
	if ui_layer == null:
		return
	var in_pvp_r: bool = (combat != null and combat.pvp_mode > 0)
	var top_b: Control = ui_layer.get_node_or_null("TopLocationBanner") as Control
	if top_b != null:
		top_b.visible = not (touch_ui_mode and in_pvp_r)
	if hint_panel_box == null:
		return
	var boss_vis_r: bool = (combat != null and combat._boss_bar_panel != null and combat._boss_bar_panel.visible)
	hint_panel_box.visible = (not touch_ui_mode) and (not mobile_menu_expanded) and (not in_pvp_r) and (not boss_vis_r)
	if not hint_panel_box.visible:
		return
	hint_panel_box.reset_size()
	var vp_w: float = get_viewport().get_visible_rect().size.x if get_viewport() != null else 1280.0
	var banner_w: float = maxf(430.0 * _font_scale, top_b.get_combined_minimum_size().x if top_b != null else 430.0)
	var banner_left: float = (vp_w - banner_w) * 0.5
	var banner_bot: float = (top_b.offset_top + maxf(62.0 * _font_scale, top_b.get_combined_minimum_size().y)) if top_b != null else (80.0 * _font_scale)
	var hint_w: float = maxf(hint_panel_box.get_combined_minimum_size().x, 300.0 * _font_scale)
	if 14.0 + hint_w + 14.0 > banner_left:
		hint_panel_box.position = Vector2(14.0, maxf(86.0, banner_bot + 10.0))
	else:
		hint_panel_box.position = Vector2(14.0, 62.0)


func _refresh_mobile_touch_exempt_rects() -> void:
	if mobile_rov == null or not mobile_rov.active_mobile_mode:
		return
	var rects: Array[Rect2] = []
	for ctrl in [btn_menu_toggle, btn_char_modal, btn_recall_camp, tool_scroll_box, tool_grid_box, btn_sit_prompt]:
		if ctrl != null and ctrl.is_visible_in_tree():
			rects.append((ctrl as Control).get_global_rect().grow(6.0))
	if ui_layer != null:
		var mm_ex: Control = ui_layer.get_node_or_null("TopRightMinimapPanel") as Control
		if mm_ex != null and mm_ex.is_visible_in_tree():
			rects.append(mm_ex.get_global_rect().grow(4.0))
	if combat != null:
		for cctrl in [combat._mob_weapon_btn, combat._mob_weapon_popup, combat._pvp_exit_btn, combat._btn_gauntlet_exit, combat._mob_quest_pill, combat._mob_quest_card]:
			if cctrl != null and cctrl.is_visible_in_tree():
				rects.append((cctrl as Control).get_global_rect().grow(6.0))
	mobile_rov.extra_ui_rects = rects


func _on_combat_mech() -> void:
	if combat == null or combat.sim == null or is_title_open or dungeon_modal_open or _is_char_modal_open() or is_vista_mode:
		return
	if combat.sim.trigger_hero_mech_transform():
		_cancel_active_charge()
		if is_sitting_bench:
			_stand_up_from_sit()
		hero_move_target = Vector2(-9999.0, -9999.0)
		_nav_waypoints.clear()
		_pending_talk_npc_id = ""
		combat.sync_quest_conditions()
		combat.refresh_hotbar_icons()


func _on_combat_class_switch(idx: int) -> void:
	if combat == null or is_title_open or dungeon_modal_open or _is_char_modal_open() or is_vista_mode:
		return
	var prev_idx: int = combat.active_class_idx
	var ld: Dictionary = combat.apply_class_loadout(idx)
	if combat.active_class_idx != prev_idx:
		_cancel_active_charge()
		_rebuild_hero_rigs(ld)
		if combat.combat_audio != null and (audio_mgr == null or not audio_mgr.muted):
			combat.combat_audio.play_sfx("ui_click")


func _cache_world_occluder_aabbs() -> void:
	## Uses exact tight trunk, upper crown, tent & waystone occluders registered by WorldBiomeKit
	## (ZERO giant empty-air bounding boxes -> 0.0% false green X-Ray on open road, camp or pier!)
	_world_occluder_aabbs.clear()
	for ab in BiomeKit.tight_occluders:
		_world_occluder_aabbs.append(ab)


func _update_hero_xray_occlusion(hpos3: Vector3, dt: float) -> void:
	## Exact PvP Orthographic Torso Raycast against tight tree/trunk/tent occluders (updates BOTH Human & Mech X-Ray!)
	if (_hero_xray_mat == null and _hero_mech_xray_mat == null) or cam == null:
		return
	var settled: bool = (_hero_xray_alpha <= 0.0 or _hero_xray_alpha >= 0.995) and _mech_gpu_prewarm_f <= 0 and _xray_post_prewarm_synced
	if settled and hpos3.distance_squared_to(_last_xray_hpos) < 0.0004 and absf(cam.size - _last_xray_cam_sz) < 0.02:
		return
	_last_xray_hpos = hpos3
	_last_xray_cam_sz = cam.size
	var cam_back: Vector3 = cam.global_transform.basis.z.normalized()
	var occluded: bool = false
	for hy_o in [0.55, 0.90]:
		var pt := Vector3(hpos3.x, hpos3.y + float(hy_o), hpos3.z)
		var r0: Vector3 = pt + cam_back * 45.0
		var r1: Vector3 = pt + cam_back * 0.55
		for ab in _world_occluder_aabbs:
			if ab.intersects_segment(r0, r1):
				occluded = true
				break
		if occluded:
			break
	# Terrain X-Ray: also reveal the hero when a cliff / plateau / rock wall sits between them and the camera (O(1) NavGrid heights).
	if not occluded:
		var tpt := Vector3(hpos3.x, hpos3.y + 0.7, hpos3.z)
		var dd: float = 0.8
		while dd < 18.0:
			var q: Vector3 = tpt + cam_back * dd
			if ChunkData.nav_height(q.x, q.z) > q.y + 0.12 or (q.x >= 48.0 and ChunkData.stair_surface_y(q.x, q.z) > q.y + 0.12):
				occluded = true
				break
			dd += 0.5
	var want_a: float = 1.0 if occluded else 0.0
	_hero_xray_alpha = lerpf(_hero_xray_alpha, want_a, minf(1.0, dt * 24.0))
	if _hero_xray_alpha < 0.01:
		_hero_xray_alpha = 0.0
	if _hero_xray_mat != null:
		_hero_xray_mat.set_shader_parameter("xray_strength", _hero_xray_alpha)
	if _hero_mech_xray_mat != null:
		_hero_mech_xray_mat.set_shader_parameter("xray_strength", _hero_xray_alpha)
	# Detach X-Ray next_pass ONLY when attachment state actually changes (eliminates 30Hz subtree walks!)
	if _mech_gpu_prewarm_f <= 0:
		_xray_post_prewarm_synced = true
		var want_xray_pass: bool = (_hero_xray_alpha > 0.01)
		var want_xi: int = 1 if want_xray_pass else 0
		if want_xi != _last_xray_attached_state:
			_last_xray_attached_state = want_xi
			if hero_rig.has("root"):
				RigLoader.set_hero_xray_attached(hero_rig["root"] as Node, want_xray_pass)
			if hero_mech_rig.has("root"):
				RigLoader.set_hero_xray_attached(hero_mech_rig["root"] as Node, want_xray_pass)


func _make_hud_pill_btn(txt: String) -> Button:
	var b := Button.new()
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 14)
	b.add_theme_color_override("font_color", RuneTheme.COL_IVORY)
	RuneTheme.make_btn_styles(b, Color(0.055, 0.088, 0.115, 0.88), RuneTheme.COL_BRASS, 2, 7, 11, 5)
	b.add_theme_color_override("font_disabled_color", Color(0.68, 0.66, 0.58, 0.78))
	return b


static var _cached_minimap_tex: ImageTexture = null


func _bake_minimap_texture() -> ImageTexture:
	## Fast cached 45-deg painted World Minimap (128x128 bilinear-filtered into 156px HUD = ~7x faster cold boot, 0ms on scene switch!)
	if _cached_minimap_tex != null:
		return _cached_minimap_tex
	var sz: int = 128
	var world_span: float = 232.0
	var world_cx: float = 26.0
	var im := Image.create(sz, sz, false, Image.FORMAT_RGB8)
	var half_s: float = world_span * 0.5
	var rot_rad: float = deg_to_rad(-CAM_YAW_DEG)
	var cos_r: float = cos(rot_rad)
	var sin_r: float = sin(rot_rad)
	var inv_sz: float = 2.0 / float(sz - 1)
	var ja_r2: float = (ChunkData.JUNGLE_ARENA_R - 0.5) * (ChunkData.JUNGLE_ARENA_R - 0.5)
	var la_r2: float = (ChunkData.LAGOON_ARENA_R - 0.5) * (ChunkData.LAGOON_ARENA_R - 0.5)
	for py in range(sz):
		var sy: float = (float(py) * inv_sz - 1.0) * half_s
		var sy_sin: float = -sy * sin_r
		var sy_cos: float = sy * cos_r
		for px in range(sz):
			var sx: float = (float(px) * inv_sz - 1.0) * half_s
			var wx: float = sx * cos_r + sy_sin + world_cx
			var wz: float = sx * sin_r + sy_cos
			var col: Color
			if ChunkData.is_on_pier(wx, wz) or ChunkData.is_on_valley_bridge(wx, wz) or ChunkData.is_on_sky_deck(wx, wz):
				col = Color(0.84, 0.60, 0.30)
			else:
				var d_bay: float = ChunkData.bay_signed_dist(wx, wz)
				var d_st: float = ChunkData.stream_signed_dist(wx, wz) if wx > 25.0 else 99.0
				if d_bay < 0.0 or d_st < 0.0:
					if ChunkData.is_on_ford_stones(wx, wz):
						col = Color(0.56, 0.72, 0.62) # Visible stepping-stone ford crossing on Minimap!
					else:
						var dp: float = clampf(-minf(d_bay, d_st) / 9.0, 0.0, 1.0)
						col = Color(0.22, 0.66, 0.64).lerp(Color(0.06, 0.26, 0.38), dp)
				elif minf(d_bay, d_st) < 1.2:
					col = Color(0.54, 0.58, 0.42)
				else:
					var d_road: float = ChunkData.dist_to_highway(wx, wz)
					var dx_c: float = wx + 3.0; var dz_c: float = wz - 8.4
					var camp_d2: float = dx_c * dx_c + dz_c * dz_c
					var in_p1_arena: bool = (wx > -7.0 and wx < 21.2 and wz > -20.2 and wz < -9.4)
					if not in_p1_arena:
						var dja_x: float = wx - ChunkData.JUNGLE_ARENA_POS.x; var dja_z: float = wz - ChunkData.JUNGLE_ARENA_POS.y
						var dla_x: float = wx - ChunkData.LAGOON_ARENA_POS.x; var dla_z: float = wz - ChunkData.LAGOON_ARENA_POS.y
						in_p1_arena = (dja_x * dja_x + dja_z * dja_z < ja_r2) or (dla_x * dla_x + dla_z * dla_z < la_r2)
					if d_road < 2.9 or camp_d2 < 23.04 or in_p1_arena:
						col = Color(0.82, 0.70, 0.44)
					else:
						var dj: float = ChunkData.dark_jungle_factor(wx, wz)
						var ty: float = ChunkData.sample_ground_y(wx, wz)
						var mt_t: float = clampf((ty - 1.2) / 8.0, 0.0, 1.0)
						col = Color(0.32, 0.56, 0.24).lerp(Color(0.14, 0.30, 0.22), dj).lerp(Color(0.36, 0.40, 0.44), mt_t * 0.78)
			if wx < ChunkData.WALK_MIN_X or wx > ChunkData.WALK_MAX_X or wz < ChunkData.WALK_MIN_Z or wz > ChunkData.WALK_MAX_Z:
				col = col.darkened(0.30)
			im.set_pixel(px, py, col)
	_cached_minimap_tex = ImageTexture.create_from_image(im)
	return _cached_minimap_tex


func _world_to_minimap_px(wp: Vector2, sz: float) -> Vector2:
	## Scrolling Hero-Centered 45-deg Minimap Projection (covers unlimited seamless chunks cleanly!)
	var rel: Vector2 = (wp - hero_pos).rotated(deg_to_rad(CAM_YAW_DEG))
	var u: float = (rel.x / MINIMAP_WORLD_SPAN) + 0.5
	var v: float = (rel.y / MINIMAP_WORLD_SPAN) + 0.5
	return Vector2(u * sz, v * sz)


func _draw_minimap() -> void:
	if minimap_ctrl == null or minimap_tex == null:
		return
	var sz: float = minimap_ctrl.size.x
	var tex_sz: float = float(minimap_tex.get_width())
	var world_span: float = 232.0
	var world_cx: float = 26.0
	var hero_s: Vector2 = (hero_pos - Vector2(world_cx, 0.0)).rotated(deg_to_rad(CAM_YAW_DEG))
	var h_tex := Vector2((hero_s.x / world_span + 0.5) * tex_sz, (hero_s.y / world_span + 0.5) * tex_sz)
	var view_tex: float = (MINIMAP_WORLD_SPAN / world_span) * tex_sz
	var sx0: float = clampf(h_tex.x - view_tex * 0.5, 0.0, tex_sz - view_tex)
	var sy0: float = clampf(h_tex.y - view_tex * 0.5, 0.0, tex_sz - view_tex)
	var src_rect := Rect2(sx0, sy0, view_tex, view_tex)
	minimap_ctrl.draw_texture_rect_region(minimap_tex, Rect2(Vector2.ZERO, Vector2(sz, sz)), src_rect)
	# Optional Monster Zone Rings on Scrolling Minimap!
	if show_monster_zones:
		var px_per_m: float = sz / MINIMAP_WORLD_SPAN
		for z in ChunkData.MONSTER_ZONES:
			var cp: Vector2 = _world_to_minimap_px(z["center"] as Vector2, sz)
			var r_px: float = float(z["radius"]) * px_per_m
			var col: Color = z["col"] as Color
			minimap_ctrl.draw_arc(cp, r_px, 0.0, TAU, 28, Color(col.r, col.g, col.b, 0.85), 1.8, true)
	# Landmarks inside Minimap Viewport (Campfire, Waystone, NPCs, Dungeon Rift, Waterfall & Mountain Cavern!)
	var clamp_in := func(p: Vector2) -> bool: return p.x >= 4.0 and p.x <= sz - 4.0 and p.y >= 4.0 and p.y <= sz - 4.0
	var fire_px: Vector2 = _world_to_minimap_px(CAMPFIRE_POS, sz)
	if clamp_in.call(fire_px):
		minimap_ctrl.draw_circle(fire_px, 4.2, Color(1.0, 0.58, 0.16))
	for way_p in [Vector2(-6.0, 7.0), Vector2(47.6, -7.2)]:
		var way_px: Vector2 = _world_to_minimap_px(way_p, sz)
		if clamp_in.call(way_px):
			minimap_ctrl.draw_circle(way_px, 3.2, Color(0.28, 0.96, 0.78))
	var wf_px: Vector2 = _world_to_minimap_px(ChunkData.WATERFALL_POOL_POS, sz)
	# Live Monster & PvP Team Blips on Minimap (Batched single-pass rects on LOW_MOBILE -> 40 blips = 1 Draw Call!)
	var mm_lite: bool = (quality_tier == PerfProfile.Tier.LOW_MOBILE) or (PerfProfile.is_native_mobile() and quality_tier <= PerfProfile.Tier.MEDIUM)
	if combat != null:
		for mb in combat.get_alive_monster_blips():
			var mpx: Vector2 = _world_to_minimap_px(mb["pos"] as Vector2, sz)
			if clamp_in.call(mpx):
				var mk: String = str(mb.get("kind", "mob"))
				if mm_lite:
					var mcol: Color = Color(1.0, 0.86, 0.22) if mk == "elite" else (Color(0.24, 0.82, 1.0) if mk == "blue" else Color(1.0, 0.24, 0.30))
					var mr: float = 4.0 if mk == "elite" else 2.8
					minimap_ctrl.draw_rect(Rect2(mpx.x - mr - 1.0, mpx.y - mr - 1.0, (mr + 1.0) * 2.0, (mr + 1.0) * 2.0), Color(0.04, 0.05, 0.08, 0.90))
					minimap_ctrl.draw_rect(Rect2(mpx.x - mr, mpx.y - mr, mr * 2.0, mr * 2.0), mcol)
				elif mk == "elite":
					minimap_ctrl.draw_circle(mpx, 5.4, Color(0.05, 0.04, 0.06, 0.95))
					minimap_ctrl.draw_circle(mpx, 4.4, Color(1.0, 0.86, 0.22))
					minimap_ctrl.draw_circle(mpx, 2.8, Color(0.98, 0.18, 0.24))
				elif mk == "blue":
					minimap_ctrl.draw_circle(mpx, 4.2, Color(0.04, 0.06, 0.10, 0.92))
					minimap_ctrl.draw_circle(mpx, 3.2, Color(0.24, 0.80, 1.00, 0.98))
				elif mk == "red":
					minimap_ctrl.draw_circle(mpx, 4.2, Color(0.06, 0.02, 0.03, 0.92))
					minimap_ctrl.draw_circle(mpx, 3.2, Color(1.00, 0.24, 0.30, 0.98))
				else:
					minimap_ctrl.draw_circle(mpx, 4.0, Color(0.05, 0.02, 0.03, 0.92))
					minimap_ctrl.draw_circle(mpx, 3.0, Color(1.00, 0.30, 0.26, 0.98))
	if clamp_in.call(wf_px):
		minimap_ctrl.draw_circle(wf_px, 4.0, Color(0.32, 0.92, 1.00))
	for n in npcs:
		var npx: Vector2 = _world_to_minimap_px(n["pos"] as Vector2, sz)
		if clamp_in.call(npx):
			var qm_mm: String = combat.get_npc_quest_marker(str(n.get("id", ""))) if combat != null else ""
			if qm_mm == "?":
				minimap_ctrl.draw_circle(npx, 5.2 + sin(time_acc * 5.0) * 0.8, Color(0.32, 0.98, 0.62, 0.38))
				minimap_ctrl.draw_circle(npx, 3.6, Color(0.36, 1.00, 0.68))
			elif qm_mm == "!":
				minimap_ctrl.draw_circle(npx, 5.2 + sin(time_acc * 5.0) * 0.8, Color(1.00, 0.88, 0.26, 0.38))
				minimap_ctrl.draw_circle(npx, 3.6, Color(1.00, 0.92, 0.32))
			elif bool(n.get("is_armory", false)):
				minimap_ctrl.draw_circle(npx, 3.4, Color(0.30, 0.96, 0.84))
			else:
				minimap_ctrl.draw_circle(npx, 3.0, Color(1.0, 0.88, 0.28))
	for portal_cfg in [[ChunkData.RIFT_PORTAL_POS, Color(0.86, 0.44, 1.00)], [ChunkData.CAVERN_PORTAL_POS, Color(1.00, 0.62, 0.22)]]:
		var p_px: Vector2 = _world_to_minimap_px(portal_cfg[0] as Vector2, sz)
		if clamp_in.call(p_px):
			var pcol: Color = portal_cfg[1] as Color
			var rp_r: float = 5.2 + sin(time_acc * 3.5) * 0.8
			minimap_ctrl.draw_circle(p_px, rp_r + 2.2, Color(pcol.r, pcol.g, pcol.b, 0.34))
			var dia := PackedVector2Array([
				p_px + Vector2(0.0, -rp_r), p_px + Vector2(rp_r * 0.82, 0.0),
				p_px + Vector2(0.0, rp_r), p_px + Vector2(-rp_r * 0.82, 0.0),
			])
			minimap_ctrl.draw_colored_polygon(dia, pcol)
			minimap_ctrl.draw_polyline(PackedVector2Array([dia[0], dia[1], dia[2], dia[3], dia[0]]), Color(1.0, 0.96, 0.92), 1.4, true)
	# Edge-Clamped Golden Quest Objective Arrow/Diamond on Scrolling Minimap (hidden during PvP Clash!)
	if combat != null and combat.pvp_mode == 0:
		var qo: Dictionary = combat.get_quest_objective()
		if bool(qo.get("active", false)):
			var q_wp: Vector2 = qo["pos"] as Vector2
			var q_px: Vector2 = _world_to_minimap_px(q_wp, sz)
			var ctr := Vector2(sz * 0.5, sz * 0.5)
			var pulse_q: float = 4.6 + sin(time_acc * 5.2) * 1.0
			if clamp_in.call(q_px):
				minimap_ctrl.draw_circle(q_px, pulse_q + 2.4, Color(1.0, 0.88, 0.24, 0.35))
				minimap_ctrl.draw_circle(q_px, pulse_q, Color(1.0, 0.92, 0.30))
			else:
				var qd: Vector2 = (q_px - ctr).normalized()
				var q_edge: Vector2 = ctr + qd * (sz * 0.5 - 9.0)
				var qp := Vector2(-qd.y, qd.x)
				var q_tri := PackedVector2Array([q_edge + qd * 6.5, q_edge - qd * 3.5 + qp * 4.5, q_edge - qd * 3.5 - qp * 4.5])
				minimap_ctrl.draw_colored_polygon(q_tri, Color(1.0, 0.90, 0.26))
				minimap_ctrl.draw_polyline(PackedVector2Array([q_tri[0], q_tri[1], q_tri[2], q_tri[0]]), Color(0.08, 0.06, 0.02), 1.4, true)
	# Live Rotating Player Direction Arrow (always centered in scrolling minimap!)
	var hp_px := Vector2(sz * 0.5, sz * 0.5)
	var dir_s: Vector2 = Vector2(cos(hero_facing), sin(hero_facing)).rotated(deg_to_rad(CAM_YAW_DEG)).normalized()
	var perp_s := Vector2(-dir_s.y, dir_s.x)
	var tri := PackedVector2Array([
		hp_px + dir_s * 8.5,
		hp_px - dir_s * 5.0 + perp_s * 5.2,
		hp_px - dir_s * 2.2,
		hp_px - dir_s * 5.0 - perp_s * 5.2,
	])
	minimap_ctrl.draw_colored_polygon(tri, Color(0.22, 1.0, 0.55))
	minimap_ctrl.draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[3], tri[0]]), Color(0.05, 0.15, 0.08), 1.6, true)
	# Crisp Compass "N" Badge (rotated to match 45-deg map north!)
	var fnt: Font = ThemeDB.fallback_font
	var fs_n: int = int(round(14.0 * _font_scale))
	minimap_ctrl.draw_string_outline(fnt, Vector2(sz - 20.0, 16.0), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, fs_n, 2, Color(0.04, 0.05, 0.07, 0.92))
	minimap_ctrl.draw_string(fnt, Vector2(sz - 20.0, 16.0), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, fs_n, Color(1.0, 0.90, 0.55))


func _toggle_zones() -> void:
	show_monster_zones = not show_monster_zones
	zone_overlay.queue_redraw()
	if minimap_ctrl != null:
		minimap_ctrl.queue_redraw()
	_sync_hud_buttons()


func _toggle_rain() -> void:
	rain_wetness = 0.85 if rain_wetness < 0.4 else 0.0
	_sync_rain_visuals()
	_sync_hud_buttons()


func _cycle_time_of_day() -> void:
	time_mode = (time_mode + 1) % 3
	_sync_rain_visuals()
	_sync_hud_buttons()


func _toggle_audio() -> void:
	var next_m: bool = true
	if audio_mgr != null:
		next_m = not audio_mgr.muted
		audio_mgr.set_muted(next_m)
	if combat != null:
		combat.sync_audio_muted(next_m)
	SharedProfile.patch_profile({"audio_muted": next_m})
	if not next_m:
		_web_audio_unlocked = false
		_unlock_audio_once()
	_sync_hud_buttons()


func _find_nearest_interact_spot() -> Dictionary:
	var best: Dictionary = {}
	var best_d: float = 999.0
	var hy_sp: float = ChunkData.sample_walkable_y(hero_pos.x, hero_pos.y)
	for sp in interact_spots:
		var sp_p: Vector2 = sp["pos"] as Vector2
		if not sp.has("_cached_y"):
			sp["_cached_y"] = ChunkData.sample_walkable_y(sp_p.x, sp_p.y)
		if absf(float(sp["_cached_y"]) - hy_sp) > 2.4:
			continue
		var r: float = float(sp.get("radius", 2.4))
		var d: float = hero_pos.distance_to(sp_p)
		if d <= r and d < best_d:
			best_d = d
			best = sp
	return best


func _find_nearest_sit_spot() -> Dictionary:
	var best: Dictionary = {}
	var best_d: float = 2.55
	var hy_st: float = ChunkData.sample_walkable_y(hero_pos.x, hero_pos.y)
	for sp in sit_spots:
		var sp_p: Vector2 = sp["pos"] as Vector2
		if not sp.has("_cached_y"):
			sp["_cached_y"] = ChunkData.sample_walkable_y(sp_p.x, sp_p.y)
		if absf(float(sp["_cached_y"]) - hy_st) > 2.4:
			continue
		var d: float = hero_pos.distance_to(sp_p)
		if d < best_d:
			best_d = d
			best = sp
	return best


func _stand_up_from_sit() -> void:
	if not is_sitting_bench:
		return
	is_sitting_bench = false
	var seat_p: Vector2 = active_sit_spot.get("pos", BENCH_POS) as Vector2
	var fallback_p: Vector2 = active_sit_spot.get("stand_pos", Vector2(-1.0, 9.02)) as Vector2
	var cand: Vector2 = pre_sit_pos
	if cand.distance_to(seat_p) < 0.90 or cand.distance_to(seat_p) > 3.2 or not ChunkData.is_nav_walkable(cand.x, cand.y):
		cand = fallback_p
	var resolved: Vector2 = ChunkData.resolve_walkable_pos(cand, cand, 0.52)
	if not ChunkData.is_nav_walkable(resolved.x, resolved.y):
		resolved = fallback_p
	hero_pos = resolved
	active_sit_spot = {}


func _toggle_sit_bench() -> void:
	if is_sitting_bench:
		_stand_up_from_sit()
		return
	if combat != null and (combat.pvp_mode > 0 or (combat.sim != null and not bool(combat.sim.hero.get("alive", true)))):
		return
	if combat != null and combat.sim != null and float(combat.sim.hero.get("mech_active_t", 0.0)) > 0.0:
		combat.show_toast("◆ กดปุ่มแปลงหุ่นเพื่อออกจากร่างหุ่นก่อนนั่งพัก", Color(1.00, 0.84, 0.36), 2.2)
		return
	var sp: Dictionary = _find_nearest_sit_spot()
	if not sp.is_empty():
		_cancel_active_charge()
		pre_sit_pos = hero_pos
		is_sitting_bench = true
		active_sit_spot = sp
		hero_move_target = Vector2(-9999.0, -9999.0)
		hero_is_moving = false
		hero_pos = sp["pos"] as Vector2
		hero_facing = float(sp.get("face_yaw", 0.0))


func _sync_hud_buttons() -> void:
	if btn_zones != null:
		btn_zones.text = "[M] โซน: %s" % ("เปิด" if show_monster_zones else "ปิด")
	if btn_rain != null:
		btn_rain.text = "[G] ฝน: %s" % ("ตก" if rain_wetness > 0.3 else "ปิด")
	if btn_time != null:
		var t_names: Array[String] = ["บ่าย", "ค่ำ", "มืด"]
		btn_time.text = "[T] เวลา: %s" % t_names[time_mode]
	if btn_audio != null:
		var is_m: bool = (audio_mgr != null and audio_mgr.muted)
		btn_audio.text = "[N] เสียง: %s" % ("ปิด" if is_m else "เปิด")
	if btn_quality != null:
		var q_short: Array[String] = ["มือถือ", "กลาง", "สูง"]
		btn_quality.text = "[F3] ภาพ: %s" % q_short[clampi(quality_tier, 0, 2)]
	if btn_fps_cap != null:
		btn_fps_cap.visible = PerfProfile.is_native_mobile() or touch_ui_mode
		btn_fps_cap.text = "FPS: 60 (ลื่น)" if mobile_fps_60 else "FPS: 30 (เย็น)"
	if btn_pvp != null:
		var pm: int = combat.pvp_mode if combat != null else 0
		btn_pvp.text = "PvP บอท: %s" % ("ปิด" if pm == 0 else CombatBridge.PVP_MODE_NAMES[pm])
	if btn_touch_mode != null:
		btn_touch_mode.text = "ปุ่มสัมผัส: %s" % ("เปิด" if touch_ui_mode else "ปิด")
	if btn_btn_size != null:
		btn_btn_size.text = "ขนาดปุ่ม: %s" % ("ใหญ่" if mobile_btn_large else "ปกติ")
	if btn_reduce_motion != null:
		btn_reduce_motion.text = "ลดสั่นจอ: %s" % ("เปิด" if reduce_motion else "ปิด")
	if btn_font_size != null:
		btn_font_size.text = "ตัวหนังสือ: %s" % ("ใหญ่ (+20%)" if font_large_mode else "ปกติ")
	if btn_char_modal != null:
		var fp_c: int = (0 if (combat != null and combat.pvp_mode > 0) else (combat.get_free_ro_points() if combat != null else 0))
		_last_free_ro_pts = fp_c
		btn_char_modal.text = (("◆ ตัวละคร +%d" % fp_c) if touch_ui_mode else ("[K] ตัวละคร +%d" % fp_c)) if fp_c > 0 else ("◆ ตัวละคร" if touch_ui_mode else "[K] ตัวละคร")
		var c_bg: Color = Color(0.10, 0.22, 0.16, 0.92) if fp_c > 0 else Color(0.055, 0.088, 0.115, 0.88)
		var c_bdr: Color = Color(0.42, 1.00, 0.62, 0.96) if fp_c > 0 else RuneTheme.COL_BRASS
		btn_char_modal.add_theme_stylebox_override("normal", RuneTheme.make_plate(c_bg, c_bdr, 2, 7, 10, 5, 6))
	if btn_recall_camp != null:
		var in_camp_now: bool = CombatBridge.CAMP_SAFE_RECT.has_point(hero_pos)
		var can_rec: bool = (not in_camp_now) and (combat != null and combat.pvp_mode == 0)
		btn_recall_camp.visible = can_rec
		btn_recall_camp.text = "↩ ค่าย" if touch_ui_mode else "↩ กลับค่าย"
	if btn_pc_scheme != null:
		var snm: String = "Hybrid (คลิกตี)" if pc_scheme == "hybrid" else ("Action (PvP)" if pc_scheme == "action" else "MOBA")
		btn_pc_scheme.text = "ผังปุ่ม: %s" % snm
	if lbl_info != null:
		if pc_scheme == "action":
			lbl_info.text = "WASD: เดิน · ซ้าย: ตี · ขวา/Q: สกิล1 · Shift: สกิล2\nE: เกราะ · Space: พุ่ง · V/F: ยา/คุย · R: หุ่น · F11: เต็มจอ"
		elif pc_scheme == "moba":
			lbl_info.text = "ขวา: เดิน · ซ้าย: ล็อกตีออโต้จนตาย · Q/W: สกิล1-2\nE: เกราะ · Space: พุ่ง · D/V/F: ยา/คุย · R: หุ่น · F11: เต็มจอ"
		else:
			lbl_info.text = "WASD/คลิกพื้น: เดิน · ซ้ายมอน: ตีออโต้จนตาย · Q/E: สกิล1-2\nC: เกราะ · Space: พุ่ง · V/F: ยา/คุย · R: หุ่น · F11: เต็มจอ"
	_reposition_hint_panel()


func _exit_pvp_mode() -> void:
	if combat == null or combat.pvp_mode == 0:
		return
	var chk_ex: Dictionary = combat.can_change_pvp_mode(0, hero_pos)
	if not bool(chk_ex["ok"]):
		combat.show_toast(str(chk_ex["reason"]), Color(1.0, 0.62, 0.28), 2.4)
		return
	_cancel_active_charge()
	var res: Dictionary = combat.set_pvp_mode(0, hero_pos)
	var tp: Vector2 = res.get("teleport", Vector2(-9999.0, -9999.0)) as Vector2
	if tp.x > -9000.0:
		hero_pos = tp
		_last_sim_hero_pos = tp
	combat.show_toast("ออกจากโหมด PvP กลับสู่โลกเปิด", Color(0.46, 0.94, 0.72), 2.2)
	_sync_hud_buttons()


func _cycle_pvp_mode() -> void:
	if combat == null:
		return
	var next_m: int = (combat.pvp_mode + 1) % CombatBridge.PVP_MODE_SIZES.size()
	var chk_cy: Dictionary = combat.can_change_pvp_mode(next_m, hero_pos)
	if not bool(chk_cy["ok"]):
		combat.show_toast(str(chk_cy["reason"]), Color(1.0, 0.62, 0.28), 2.4)
		return
	_cancel_active_charge()
	is_vista_mode = false
	if is_sitting_bench:
		_stand_up_from_sit()
	if dungeon_modal_open:
		_set_dungeon_modal(false)
	var res: Dictionary = combat.set_pvp_mode(next_m, hero_pos)
	var tp: Vector2 = res.get("teleport", Vector2(-9999.0, -9999.0)) as Vector2
	if tp.x > -9000.0:
		hero_pos = tp
		_last_sim_hero_pos = tp
	_sync_hud_buttons()


func _build_quest_waypoints(from_p: Vector2, to_p: Vector2) -> Array[Vector2]:
	## 13-Node Chokepoint BFS Router -> smoothly guides hero around fences, across Waterfall Bridge & up 4m/8m Cliff Stairs!
	var dist_direct: float = from_p.distance_to(to_p)
	var dy_direct: float = absf(ChunkData.sample_walkable_y(from_p.x, from_p.y) - ChunkData.sample_walkable_y(to_p.x, to_p.y))
	if dist_direct <= 6.5 and dy_direct < 1.2:
		return [ChunkData.resolve_walkable_pos(to_p, to_p, 0.45)]
	var nodes: Array[Vector2] = [
		Vector2(0.4, 9.2),    # 0: Camp Hub
		Vector2(5.2, -3.5),   # 1: North-East Road
		Vector2(9.4, -9.8),   # 2: East Glade Entrance
		Vector2(0.2, -10.5),  # 3: Bamboo Entrance
		Vector2(-7.6, -2.0),  # 4: Dark Jungle Entrance
		Vector2(-5.8, 12.2),  # 5: Emerald Lagoon Entrance
		Vector2(29.8, -7.8),  # 6: Bridge West
		Vector2(44.8, -5.2),  # 7: Bridge East
		Vector2(50.2, -4.4),  # 8: Stair A Bottom (0m)
		Vector2(59.6, -4.4),  # 9: Stair A Top (Tier 1 4m)
		Vector2(61.4, -7.4),  # 10: Tier 1 Plaza Mid (4m)
		Vector2(61.4, -9.4),  # 11: Stair C Bottom (4m)
		Vector2(61.4, -17.2), # 12: Stair C Top (Tier 2 8m Summit!)
	]
	var adj: Array = [
		[1, 5],       # 0: Camp -> NE Road, Lagoon
		[0, 2, 3, 4, 6], # 1: NE Road -> Camp, East, Bamboo, Jungle, Bridge W
		[1, 3],       # 2: East
		[1, 2, 4],    # 3: Bamboo
		[1, 3],       # 4: Jungle
		[0],          # 5: Lagoon
		[1, 7],       # 6: Bridge W -> Bridge E
		[6, 8],       # 7: Bridge E -> Stair A Bot
		[7, 9],       # 8: Stair A Bot -> Top
		[8, 10],      # 9: Stair A Top -> T1 Mid
		[9, 11],      # 10: T1 Mid -> Stair C Bot
		[10, 12],     # 11: Stair C Bot -> Top (8m)
		[11],         # 12: Tier 2 Summit
	]
	var find_nearest := func(p: Vector2) -> int:
		var py: float = ChunkData.sample_walkable_y(p.x, p.y)
		var best_i: int = 0
		var best_s: float = 1e12
		for i in range(nodes.size()):
			var ny: float = ChunkData.sample_walkable_y(nodes[i].x, nodes[i].y)
			var score: float = p.distance_to(nodes[i]) + absf(py - ny) * 9.0
			if score < best_s:
				best_s = score
				best_i = i
		return best_i
	var s_idx: int = find_nearest.call(from_p)
	var e_idx: int = find_nearest.call(to_p)
	var parent: Dictionary = {s_idx: -1}
	var q: Array[int] = [s_idx]
	var qi: int = 0
	while qi < q.size():
		var cur: int = q[qi]
		qi += 1
		if cur == e_idx:
			break
		for nb in adj[cur]:
			var nbi: int = int(nb)
			if not parent.has(nbi):
				parent[nbi] = cur
				q.append(nbi)
	var out: Array[Vector2] = []
	if parent.has(e_idx):
		var rev: Array[Vector2] = []
		var cur_b: int = e_idx
		while cur_b >= 0:
			rev.append(nodes[cur_b])
			cur_b = int(parent.get(cur_b, -1))
		rev.reverse()
		for wp in rev:
			if from_p.distance_to(wp) > 2.0 and wp.distance_to(to_p) > 1.8:
				out.append(wp)
	out.append(ChunkData.resolve_walkable_pos(to_p, to_p, 0.45))
	return out


func _pick_npc_at_screen_pos(screen_pos: Vector2) -> Dictionary:
	if cam == null or (combat != null and combat.pvp_mode > 0):
		return {}
	var best: Dictionary = {}
	var best_d: float = 54.0
	for n in npcs:
		var p2: Vector2 = n["pos"] as Vector2
		var p3 := Vector3(p2.x, ChunkData.sample_walkable_y(p2.x, p2.y) + 0.65, p2.y)
		if cam.is_position_behind(p3):
			continue
		var d: float = cam.unproject_position(p3).distance_to(screen_pos)
		if d < best_d:
			best_d = d
			best = n
	return best


func _open_npc_spot_by_id(npc_id: String) -> bool:
	for sp in interact_spots:
		if str(sp.get("npc_id", "")) == npc_id:
			_set_dungeon_modal(true, sp)
			return true
	return false


func _on_quest_navigate(qo: Dictionary) -> void:
	if combat == null or combat.pvp_mode > 0 or dungeon_modal_open or is_title_open or _is_char_modal_open():
		return
	if combat.sim != null and not bool(combat.sim.hero.get("alive", true)):
		return
	if not bool(qo.get("active", false)):
		return
	var q_stat: String = str(qo.get("status", ""))
	if q_stat == "active_stat":
		_toggle_char_modal(1)
		return
	var tgt: Vector2 = qo.get("pos", Vector2(-9999.0, -9999.0)) as Vector2
	if tgt.x <= -9000.0:
		return
	_cancel_active_charge()
	is_vista_mode = false
	if is_sitting_bench:
		_stand_up_from_sit()
	_auto_chase_uid = -1
	_pending_talk_npc_id = ""
	var is_npc_goal: bool = q_stat in ["available", "turnin", "bounty_avail", "bounty_turnin"]
	if is_npc_goal:
		for n in npcs:
			if (n["pos"] as Vector2).distance_to(tgt) < 0.8:
				_pending_talk_npc_id = str(n.get("id", ""))
				break
		if not _pending_talk_npc_id.is_empty() and hero_pos.distance_to(tgt) <= 2.7:
			_open_npc_spot_by_id(_pending_talk_npc_id)
			_pending_talk_npc_id = ""
			return
	var dist_q: float = hero_pos.distance_to(tgt)
	var stop_r: float = 1.65 if is_npc_goal else 0.5
	var dir_to: Vector2 = (tgt - hero_pos)
	var nav_dest: Vector2 = tgt - dir_to.normalized() * minf(stop_r, maxf(0.0, dist_q - 0.4)) if dist_q > 0.5 else tgt
	_nav_waypoints = _build_quest_waypoints(hero_pos, nav_dest)
	hero_move_target = _nav_waypoints.pop_front() if not _nav_waypoints.is_empty() else ChunkData.resolve_walkable_pos(nav_dest, nav_dest, 0.45)
	_click_stall_t = 0.0
	if dist_q > 24.0:
		combat.show_toast("◆ นำทางไปยังเป้าหมาย... (แตะเสาหินรูน Waystone วาร์ปไวได้!)", Color(0.42, 0.96, 0.88), 3.0)
	else:
		combat.show_toast("◆ กำลังนำทางไปยังเป้าหมายภารกิจ", Color(1.00, 0.92, 0.48), 2.0)


func _refresh_forge_modal_ui() -> void:
	if combat == null or combat.sim == null:
		return
	var h: Dictionary = combat.sim.hero
	var wp: int = combat.weapon_plus
	var ap: int = combat.armor_plus
	var w_eff: Dictionary = combat.get_forge_effective_cost("weapon", wp)
	var a_eff: Dictionary = combat.get_forge_effective_cost("armor", ap)
	var w_cost: int = int(w_eff["cost"])
	var a_cost: int = int(a_eff["cost"])
	var w_st_cnt: int = int(combat.materials.get("weapon_stone", 0))
	var a_st_cnt: int = int(combat.materials.get("armor_stone", 0))
	if dungeon_modal != null:
		var sb_f: StyleBoxFlat = dungeon_modal.get_theme_stylebox("panel") as StyleBoxFlat
		var fc := Color(1.00, 0.68, 0.24, 0.95)
		if sb_f != null:
			sb_f.border_color = fc
			sb_f.bg_color = Color(0.08, 0.065, 0.06, 0.94)
		if lbl_modal_title != null:
			lbl_modal_title.add_theme_color_override("font_color", fc.lightened(0.28))
	if lbl_modal_title != null:
		lbl_modal_title.text = "◆ โรงตีเหล็กแคมป์ · ช่างเหล็กทมิฬ ◆"
	if lbl_modal_desc != null:
		var ap_hp_shown: int = int(round(float(ap * 55) * CombatBridge.EquipReg.GLOBAL_STAT_SCALE))
		var q_hint_line: String = ""
		var qd_f: Dictionary = combat.get_npc_quest_dialog_payload("blacksmith")
		if bool(qd_f.get("has_quest", false)) and str(qd_f.get("mode", "")) == "progress":
			q_hint_line = "[ภารกิจกำลังทำ] ตีบวกอาวุธ/เกราะ หรือทำเป้าหมายให้ครบแล้วคุยกับช่างอีกครั้ง!\n\n"
		elif bool(qd_f.get("has_quest", false)) and str(qd_f.get("mode", "")) == "turnin":
			q_hint_line = "✦ ภารกิจสำเร็จแล้ว! ปิดแล้วคุยกับช่างเพื่อส่งภารกิจรับรางวัลได้เลย!\n\n"
		lbl_modal_desc.text = q_hint_line + "ทองที่มี: %d G  |  หินหลอมศัสตรา: %d  |  หินหลอมเกราะ: %d\nพลังโจมตี: %d · เลือดสูงสุด: %d · เกราะ: %d\nอาวุธ +%d (+%d%% DMG) · ชุดเกราะ +%d (+%d HP, +%d เกราะ)" % [
			combat.hero_gold, w_st_cnt, a_st_cnt,
			int(round(float(h.get("dmg", 40.0)))), int(h.get("max_hp", 1000)), int(round(float(h.get("armor", 40.0)))),
			wp, wp * 10, ap, ap_hp_shown, ap * 4
		]
	if btn_modal_action != null:
		btn_modal_action.visible = true
		if w_cost < 0:
			btn_modal_action.text = "อาวุธสูงสุด +10"
			btn_modal_action.disabled = true
		else:
			btn_modal_action.text = ("» อาวุธ +%d (-%d G · -25%%)" % [wp + 1, w_cost]) if bool(w_eff["uses_stone"]) else ("» ตีบวกอาวุธ +%d (-%d G)" % [wp + 1, w_cost])
			btn_modal_action.disabled = combat.hero_gold < w_cost
	if btn_modal_action2 != null:
		btn_modal_action2.visible = true
		if a_cost < 0:
			btn_modal_action2.text = "ชุดเกราะสูงสุด +10"
			btn_modal_action2.disabled = true
		else:
			btn_modal_action2.text = ("» เกราะ +%d (-%d G · -25%%)" % [ap + 1, a_cost]) if bool(a_eff["uses_stone"]) else ("» ตีบวกเกราะ +%d (-%d G)" % [ap + 1, a_cost])
			btn_modal_action2.disabled = combat.hero_gold < a_cost


func _on_modal_action_pressed() -> void:
	if combat == null or active_interact_spot.is_empty():
		_set_dungeon_modal(false)
		return
	var q_mode: String = str(active_interact_spot.get("_quest_mode", ""))
	var q_npc: String = str(active_interact_spot.get("_quest_npc", ""))
	if q_mode == "accept" and not q_npc.is_empty():
		combat.accept_npc_quest(q_npc)
		# Smooth UX: after accepting Ch.2 from Blacksmith, jump straight into Forge UI if still active!
		if bool(active_interact_spot.get("is_forge", false)) and combat.story_chapter == 1 and combat.story_state == "active":
			active_interact_spot["_quest_mode"] = ""
			active_interact_spot["_forge_bypass_btn2"] = false
			_refresh_forge_modal_ui()
			if dungeon_modal != null:
				dungeon_modal.reset_size()
			return
		_set_dungeon_modal(false)
		return
	if q_mode == "turnin" and not q_npc.is_empty():
		combat.turnin_npc_quest(q_npc)
		# If the SAME NPC immediately offers the next chapter or bounty, smoothly transition!
		var next_qd: Dictionary = combat.get_npc_quest_dialog_payload(q_npc)
		if bool(next_qd.get("has_quest", false)) and str(next_qd.get("mode", "")) == "accept":
			var clean_sp: Dictionary = active_interact_spot.duplicate()
			clean_sp.erase("_quest_mode")
			clean_sp.erase("_forge_bypass_btn2")
			_set_dungeon_modal(true, clean_sp)
			return
		_set_dungeon_modal(false)
		return
	if bool(active_interact_spot.get("is_forge", false)):
		if combat.pvp_mode > 0 or (combat.sim != null and not bool(combat.sim.hero.get("alive", true))):
			_set_dungeon_modal(false)
			return
		var res_w: Dictionary = combat.forge_upgrade("weapon")
		if bool(res_w.get("ok", false)):
			if combat.weapon_plus >= 5:
				_rebuild_hero_rigs(combat.get_active_loadout_dict())
			else:
				_sync_hero_weapon_forge_aura()
		elif str(res_w.get("reason", "")) == "in_mech":
			combat.show_toast("◆ กรุณารอออกจากร่างหุ่นรูนก่อนตีบวก!", Color(1.00, 0.72, 0.34), 2.4)
		_refresh_forge_modal_ui()
		return
	if bool(active_interact_spot.get("is_armory", false)):
		_set_dungeon_modal(false)
		if combat.pvp_mode > 0 or (combat.sim != null and not bool(combat.sim.hero.get("alive", true))):
			return
		_toggle_char_modal(0, true)
		return
	if bool(active_interact_spot.get("is_war_banner", false)):
		_set_dungeon_modal(false)
		var chk_wb1: Dictionary = combat.can_change_pvp_mode(1, hero_pos)
		if not bool(chk_wb1["ok"]):
			combat.show_toast(str(chk_wb1["reason"]), Color(1.00, 0.42, 0.36), 2.4)
			return
		var res_wb1: Dictionary = combat.set_pvp_mode(1, hero_pos)
		var tp_wb1: Vector2 = res_wb1.get("teleport", Vector2(-9999.0, -9999.0)) as Vector2
		if tp_wb1.x > -9000.0:
			hero_pos = tp_wb1; _last_sim_hero_pos = tp_wb1
		_sync_hud_buttons()
		return
	if bool(active_interact_spot.get("is_pvp_result", false)):
		var cur_m: int = maxi(1, combat.pvp_mode)
		combat.pvp_match_finished = false
		is_vista_mode = false
		if is_sitting_bench:
			_stand_up_from_sit()
		_set_dungeon_modal(false)
		var res_r: Dictionary = combat.set_pvp_mode(cur_m, hero_pos)
		var tp_r: Vector2 = res_r.get("teleport", Vector2(-9999.0, -9999.0)) as Vector2
		if tp_r.x > -9000.0:
			hero_pos = tp_r
			_last_sim_hero_pos = tp_r
		_sync_hud_buttons()
		return
	var pk: String = str(active_interact_spot.get("portal_kind", ""))
	var wk: String = str(active_interact_spot.get("warp_kind", ""))
	_set_dungeon_modal(false)
	if combat.pvp_mode > 0 or (combat.sim != null and not bool(combat.sim.hero.get("alive", true))):
		return
	if not pk.is_empty():
		combat.summon_portal_boss(pk)
		_sync_hud_buttons()
	elif not wk.is_empty():
		if combat._active_boss_uid >= 0:
			combat.despawn_portal_boss("บอสประจำประตูมิติล่าถอยกลับไปแล้ว")
		if combat.gauntlet_active:
			combat.cancel_rift_gauntlet("ยกเลิกหอคอยรอยแยกจากการวาร์ป")
		var dest := Vector2(-1.2, 8.2)
		if wk == "quest":
			var qo_w: Dictionary = combat.get_quest_objective()
			dest = qo_w.get("warp_pos", Vector2(9.4, -10.0)) as Vector2
		dest = ChunkData.resolve_walkable_pos(dest, dest, 0.52)
		hero_pos = dest
		_last_sim_hero_pos = dest
		hero_move_target = Vector2(-9999.0, -9999.0)
		if combat.sim != null:
			combat.sim.hero["pos"] = dest
			combat.sim.hero["elev_y"] = ChunkData.sample_walkable_y(dest.x, dest.y)
			combat.sim._spawn_dmg_num(dest, "◆ วาร์ปผ่านเสาหินรูน!", Color(0.32, 0.96, 0.88), true)
		if combat.combat_audio != null and not combat.combat_audio.muted:
			combat.combat_audio.play_sfx("heal")


func _on_modal_action2_pressed() -> void:
	if combat == null or active_interact_spot.is_empty():
		_set_dungeon_modal(false)
		return
	if bool(active_interact_spot.get("_forge_bypass_btn2", false)):
		active_interact_spot["_quest_mode"] = ""
		active_interact_spot["_forge_bypass_btn2"] = false
		_refresh_forge_modal_ui()
		if dungeon_modal != null:
			dungeon_modal.reset_size()
		return
	if bool(active_interact_spot.get("is_forge", false)):
		if combat.pvp_mode > 0 or (combat.sim != null and not bool(combat.sim.hero.get("alive", true))):
			_set_dungeon_modal(false)
			return
		var res_a: Dictionary = combat.forge_upgrade("armor")
		if not bool(res_a.get("ok", false)) and str(res_a.get("reason", "")) == "in_mech":
			combat.show_toast("◆ กรุณารอออกจากร่างหุ่นรูนก่อนตีบวก!", Color(1.00, 0.72, 0.34), 2.4)
		_refresh_forge_modal_ui()
		return
	if bool(active_interact_spot.get("is_armory", false)):
		_set_dungeon_modal(false)
		if combat.pvp_mode > 0 or (combat.sim != null and not bool(combat.sim.hero.get("alive", true))):
			return
		_open_starter_wizard(true)
		return
	if bool(active_interact_spot.get("is_war_banner", false)):
		_set_dungeon_modal(false)
		var want_team_m: int = _wb_next_team_mode
		_wb_next_team_mode = 3 if _wb_next_team_mode == 2 else 2
		var chk_wb2: Dictionary = combat.can_change_pvp_mode(want_team_m, hero_pos)
		if not bool(chk_wb2["ok"]):
			combat.show_toast(str(chk_wb2["reason"]), Color(1.00, 0.42, 0.36), 2.4)
			return
		var res_wb2: Dictionary = combat.set_pvp_mode(want_team_m, hero_pos)
		var tp_wb2: Vector2 = res_wb2.get("teleport", Vector2(-9999.0, -9999.0)) as Vector2
		if tp_wb2.x > -9000.0:
			hero_pos = tp_wb2; _last_sim_hero_pos = tp_wb2
		_sync_hud_buttons()
		return
	if bool(active_interact_spot.get("is_pvp_result", false)):
		_set_dungeon_modal(false)
		if combat.pvp_mode > 0:
			var res_ex2: Dictionary = combat.set_pvp_mode(0, hero_pos)
			var tp_ex2: Vector2 = res_ex2.get("teleport", Vector2(-9999.0, -9999.0)) as Vector2
			if tp_ex2.x > -9000.0:
				hero_pos = tp_ex2
				_last_sim_hero_pos = tp_ex2
		_sync_hud_buttons()
		return
	var pk2: String = str(active_interact_spot.get("portal_kind", ""))
	if not pk2.is_empty():
		_set_dungeon_modal(false)
		if combat.pvp_mode > 0 or (combat.sim != null and not bool(combat.sim.hero.get("alive", true))):
			return
		combat.start_rift_gauntlet(pk2)
		_sync_hud_buttons()
		return


func _on_modal_action3_pressed() -> void:
	if combat == null or active_interact_spot.is_empty():
		_set_dungeon_modal(false)
		return
	if bool(active_interact_spot.get("is_forge", false)):
		_open_craft_modal(0)
		return
	if bool(active_interact_spot.get("is_war_banner", false)):
		_set_dungeon_modal(false)
		_open_pvp_3d_arena_scene()
		return
	if bool(active_interact_spot.get("is_armory", false)):
		if combat.pvp_mode > 0:
			combat.show_toast("◆ ห้ามเรียกคู่หูระหว่างแข่ง PvP", Color(1.00, 0.42, 0.36), 2.2)
			return
		var new_lbl: String = combat.cycle_camp_companion()
		if btn_modal_craft != null:
			btn_modal_craft.text = "★ คู่หูร่วมรบ: %s" % new_lbl
		return


func _apply_quality_tier(tier: int) -> void:
	quality_tier = clampi(tier, 0, 2)
	perf_preset = PerfProfile.apply_to_world(
		quality_tier, get_viewport(), env_res, sun_light, world_root,
		rain_node, wildlife_pack, atmo_pack, alt_mist_pack
	)
	if terrain_mat != null:
		# Disable 2x2 Stochastic hex splat on LOW_MOBILE & MEDIUM (saves 4x terrain texture reads on Intel iGPU, GTX 750 Ti & phones!)
		terrain_mat.set_shader_parameter("u_stochastic_enabled", 0.0 if quality_tier <= PerfProfile.Tier.MEDIUM else 1.0)
	if combat != null:
		combat.sync_quality_tier(quality_tier)
	_update_nearest_omni_lights(hero_pos)
	_sync_mobile_ui_layout()
	_sync_hud_buttons()


func _cycle_quality_tier() -> void:
	_apply_quality_tier((quality_tier + 1) % 3)
	SharedProfile.patch_profile({"quality_tier": quality_tier})


func _draw_npc_nameplates() -> void:
	if cam == null or npc_label_overlay == null:
		return
	if combat != null and combat.pvp_mode > 0:
		return
	var font: Font = ThemeDB.fallback_font
	var vp_rect_npc: Rect2 = npc_label_overlay.get_viewport_rect().grow(96.0)
	var use_fast_npc: bool = PerfProfile.is_native_mobile() or OS.has_feature("web")
	var fs_npc: int = int(round(14.0 * _font_scale))
	for n in npcs:
		var p2: Vector2 = n["pos"] as Vector2
		if not n.has("_cached_y"):
			n["_cached_y"] = ChunkData.sample_walkable_y(p2.x, p2.y) + 1.38
		var p3 := Vector3(p2.x, float(n["_cached_y"]), p2.y)
		if cam.is_position_behind(p3):
			continue
		var sp: Vector2 = cam.unproject_position(p3)
		if not vp_rect_npc.has_point(sp):
			continue
		var nm: String = str(n["name"])
		var wk_n: String = "%d|%s" % [fs_npc, nm]
		var tw: float = float(_npc_w_cache.get(wk_n, -1.0))
		if tw < 0.0:
			tw = font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_npc).x
			_npc_w_cache[wk_n] = tw
		var nm_col: Color = Color(0.56, 1.00, 0.88) if bool(n.get("is_armory", false)) else Color(1.00, 0.92, 0.58)
		if use_fast_npc:
			npc_label_overlay.draw_string(font, Vector2(sp.x - tw * 0.5 + 1.2, sp.y + 1.2), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_npc, Color(0.04, 0.05, 0.06, 0.92))
		else:
			npc_label_overlay.draw_string_outline(font, Vector2(sp.x - tw * 0.5, sp.y), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_npc, 3, Color(0.04, 0.05, 0.06, 0.92))
		npc_label_overlay.draw_string(font, Vector2(sp.x - tw * 0.5, sp.y), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_npc, nm_col)
		# Bobbing Overhead Quest Beacon (! Gold = New Quest, ? Emerald = Turn In, ★ = Starter Armory Pick, ... Cyan = Active)!
		var qm: String = combat.get_npc_quest_marker(str(n.get("id", ""))) if combat != null else ""
		if qm.is_empty() and bool(n.get("is_armory", false)) and combat != null and not combat.starter_chosen:
			qm = "★"
		if not qm.is_empty():
			var bob: float = 0.0 if reduce_motion else (sin(time_acc * 4.6) * 4.2)
			var rad: float = (14.5 if qm != "..." else 12.0) * _font_scale
			var bc := Vector2(sp.x, sp.y - 26.0 * _font_scale + bob)
			var col_ring: Color = Color(0.32, 0.98, 0.62) if qm == "?" else (Color(1.00, 0.86, 0.24) if qm in ["!", "★"] else Color(0.62, 0.84, 0.98))
			var col_bg: Color = Color(0.06, 0.24, 0.14, 0.94) if qm == "?" else (Color(0.26, 0.18, 0.03, 0.94) if qm in ["!", "★"] else Color(0.08, 0.14, 0.20, 0.88))
			var pulse_r: float = rad + (3.2 if reduce_motion else (3.5 + sin(time_acc * 6.0) * 1.8))
			if qm != "...":
				npc_label_overlay.draw_circle(bc, pulse_r, Color(col_ring.r, col_ring.g, col_ring.b, 0.28))
			npc_label_overlay.draw_circle(bc, rad, col_bg)
			npc_label_overlay.draw_arc(bc, rad, 0.0, TAU, 20, col_ring, 2.2, true)
			var fs_qm: int = int(round((19.0 if qm != "..." else 13.0) * _font_scale))
			var wk_q: String = "%d|%s" % [fs_qm, qm]
			var qtw: float = float(_npc_w_cache.get(wk_q, -1.0))
			if qtw < 0.0:
				qtw = font.get_string_size(qm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_qm).x
				_npc_w_cache[wk_q] = qtw
			var qpos := Vector2(bc.x - qtw * 0.5, bc.y + float(fs_qm) * 0.34)
			if use_fast_npc:
				npc_label_overlay.draw_string(font, qpos + Vector2(1.2, 1.2), qm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_qm, Color(0.03, 0.03, 0.04, 0.96))
			else:
				npc_label_overlay.draw_string_outline(font, qpos, qm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_qm, 3, Color(0.03, 0.03, 0.04, 0.96))
			npc_label_overlay.draw_string(font, qpos, qm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_qm, col_ring.lightened(0.25))
	# Floating Nameplate over Camp PvP War Banner (culled when off-screen!)
	if not is_title_open and (combat == null or combat.pvp_mode == 0):
		var wb_p3 := Vector3(WAR_BANNER_POS.x, ChunkData.sample_walkable_y(WAR_BANNER_POS.x, WAR_BANNER_POS.y) + 2.95, WAR_BANNER_POS.y)
		if not cam.is_position_behind(wb_p3):
			var wb_sp: Vector2 = cam.unproject_position(wb_p3)
			if vp_rect_npc.has_point(wb_sp):
				var wb_nm: String = "◆ ธงศึกประลอง PvP"
				var wk_wb: String = "%d|%s" % [fs_npc, wb_nm]
				var tw_wb: float = float(_npc_w_cache.get(wk_wb, -1.0))
				if tw_wb < 0.0:
					tw_wb = font.get_string_size(wb_nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_npc).x
					_npc_w_cache[wk_wb] = tw_wb
				if use_fast_npc:
					npc_label_overlay.draw_string(font, Vector2(wb_sp.x - tw_wb * 0.5 + 1.2, wb_sp.y + 1.2), wb_nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_npc, Color(0.06, 0.02, 0.02, 0.94))
				else:
					npc_label_overlay.draw_string_outline(font, Vector2(wb_sp.x - tw_wb * 0.5, wb_sp.y), wb_nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_npc, 3, Color(0.06, 0.02, 0.02, 0.94))
				npc_label_overlay.draw_string(font, Vector2(wb_sp.x - tw_wb * 0.5, wb_sp.y), wb_nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_npc, Color(1.00, 0.48, 0.42))
	# Ground-Ring 3D-Projected Golden Quest Guidance Chevron around Hero's feet (points cleanly toward next waypoint / quest objective!)
	if combat != null and combat.pvp_mode == 0 and combat.sim != null and bool(combat.sim.hero.get("alive", true)) and not is_sitting_bench and not is_vista_mode and not is_title_open:
		var qo_g: Dictionary = combat.get_quest_objective()
		if bool(qo_g.get("active", false)):
			var g_tgt: Vector2 = hero_move_target if (not _nav_waypoints.is_empty() and hero_move_target.x > -9000.0) else (qo_g.get("pos", Vector2(-9999.0, -9999.0)) as Vector2)
			if g_tgt.x > -9000.0 and hero_pos.distance_to(g_tgt) > 2.6:
				var gdir: Vector2 = (g_tgt - hero_pos).normalized()
				var gperp := Vector2(-gdir.y, gdir.x)
				var g_off: float = 1.45 + (0.0 if reduce_motion else (sin(time_acc * 5.0) * 0.14))
				var gy: float = ChunkData.sample_walkable_y(hero_pos.x, hero_pos.y) + 0.14
				var tip3 := Vector3(hero_pos.x + gdir.x * (g_off + 0.58), gy, hero_pos.y + gdir.y * (g_off + 0.58))
				var l3 := Vector3(hero_pos.x + gdir.x * g_off + gperp.x * 0.34, gy, hero_pos.y + gdir.y * g_off + gperp.y * 0.34)
				var r3 := Vector3(hero_pos.x + gdir.x * g_off - gperp.x * 0.34, gy, hero_pos.y + gdir.y * g_off - gperp.y * 0.34)
				var mid3 := Vector3(hero_pos.x + gdir.x * (g_off + 0.16), gy, hero_pos.y + gdir.y * (g_off + 0.16))
				if not cam.is_position_behind(tip3) and not cam.is_position_behind(l3) and not cam.is_position_behind(r3):
					var is_ti: bool = str(qo_g.get("status", "")) in ["turnin", "bounty_turnin"]
					var gcol: Color = Color(0.34, 1.00, 0.66, 0.90) if is_ti else Color(1.00, 0.88, 0.30, 0.90)
					var gpts := PackedVector2Array([cam.unproject_position(tip3), cam.unproject_position(l3), cam.unproject_position(mid3), cam.unproject_position(r3)])
					npc_label_overlay.draw_colored_polygon(gpts, gcol)
					npc_label_overlay.draw_polyline(PackedVector2Array([gpts[0], gpts[1], gpts[2], gpts[3], gpts[0]]), Color(0.05, 0.04, 0.02, 0.92), 1.8, true)


func _build_hud() -> void:
	# Clean 3-Tier Z-Order: Layer 1 = World 2D Overlays (HP/Nameplates/Damage), Layer 2 = HUD/Minimap/ActionBar, Layer 3 = Modals!
	overlay_layer = CanvasLayer.new()
	overlay_layer.layer = 1
	add_child(overlay_layer)

	ui_layer = CanvasLayer.new()
	ui_layer.layer = 2
	add_child(ui_layer)

	modal_layer = CanvasLayer.new()
	modal_layer.layer = 3
	add_child(modal_layer)

	npc_label_overlay = Control.new()
	npc_label_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	npc_label_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	npc_label_overlay.draw.connect(_draw_npc_nameplates)
	overlay_layer.add_child(npc_label_overlay)

	zone_overlay = Control.new()
	zone_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	zone_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	zone_overlay.draw.connect(_draw_monster_zone_overlay)
	overlay_layer.add_child(zone_overlay)

	# 1. Accessible Top-Center Location Banner (RuneUITheme chamfered brass-obsidian plate!)
	var top_p := PanelContainer.new()
	top_p.name = "TopLocationBanner"
	top_p.anchor_left = 0.5; top_p.anchor_right = 0.5
	top_p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	top_p.offset_left = -215; top_p.offset_right = 215
	top_p.offset_top = 12; top_p.offset_bottom = 74
	top_p.add_theme_stylebox_override("panel", RuneTheme.make_plate(Color(0.052, 0.080, 0.115, 0.88), RuneTheme.COL_BRASS, 2, 8, 18, 4, 8))
	ui_layer.add_child(top_p)
	RuneTheme.attach_brass_corners(top_p, RuneTheme.COL_BRASS, 7.0)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	top_p.add_child(vb)

	lbl_zone_name = Label.new()
	lbl_zone_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_zone_name.add_theme_font_size_override("font_size", 19)
	lbl_zone_name.add_theme_color_override("font_color", Color(0.99, 0.95, 0.80))
	vb.add_child(lbl_zone_name)

	lbl_zone_sub = Label.new()
	lbl_zone_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_zone_sub.add_theme_font_size_override("font_size", 13)
	lbl_zone_sub.add_theme_color_override("font_color", Color(0.70, 0.92, 0.84))
	vb.add_child(lbl_zone_sub)

	# 2. Clickable Top-Left Accessible Toolbar (MOUSE_FILTER_STOP prevents gap click-through to world!)
	var tool_vb := VBoxContainer.new()
	tool_vb.name = "TopLeftSettingsBar"
	tool_vb.position = Vector2(14, 14)
	tool_vb.mouse_filter = Control.MOUSE_FILTER_STOP
	tool_vb.add_theme_constant_override("separation", 6)
	ui_layer.add_child(tool_vb)

	# Unified Clean Top-Left Bar: [◆ ตั้งค่า] + [◆ ตัวละคร] side-by-side (zero clutter, HIG >=40px height!)
	var top_btn_hb := HBoxContainer.new()
	top_btn_hb.add_theme_constant_override("separation", 6)
	top_btn_hb.mouse_filter = Control.MOUSE_FILTER_STOP
	tool_vb.add_child(top_btn_hb)

	btn_menu_toggle = _make_hud_pill_btn("◆ ตั้งค่า")
	btn_menu_toggle.custom_minimum_size = Vector2(94, 40)
	btn_menu_toggle.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	btn_menu_toggle.pressed.connect(func() -> void:
		mobile_menu_expanded = not mobile_menu_expanded
		_sync_mobile_ui_layout()
	)
	top_btn_hb.add_child(btn_menu_toggle)

	btn_char_modal = _make_hud_pill_btn("◆ ตัวละคร")
	btn_char_modal.custom_minimum_size = Vector2(106, 40)
	btn_char_modal.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	btn_char_modal.pressed.connect(func() -> void:
		_toggle_char_modal(-1)
	)
	top_btn_hb.add_child(btn_char_modal)

	btn_recall_camp = _make_hud_pill_btn("↩ กลับค่าย")
	btn_recall_camp.name = "TopLeftRecallCampBtn"
	btn_recall_camp.custom_minimum_size = Vector2(84, 40)
	btn_recall_camp.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	RuneTheme.make_btn_styles(btn_recall_camp, Color(0.07, 0.20, 0.22, 0.92), Color(0.32, 0.90, 0.80, 0.94), 2, 7, 10, 5)
	btn_recall_camp.visible = false
	btn_recall_camp.pressed.connect(_recall_to_camp)
	top_btn_hb.add_child(btn_recall_camp)

	var tool_sc := ScrollContainer.new()
	tool_scroll_box = tool_sc
	tool_sc.name = "TopLeftSettingsScroll"
	tool_sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tool_sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	tool_sc.mouse_filter = Control.MOUSE_FILTER_STOP
	tool_sc.visible = false
	tool_vb.add_child(tool_sc)

	var btn_hb := GridContainer.new()
	tool_grid_box = btn_hb
	btn_hb.columns = 2
	btn_hb.mouse_filter = Control.MOUSE_FILTER_STOP
	btn_hb.add_theme_constant_override("h_separation", 6)
	btn_hb.add_theme_constant_override("v_separation", 5)
	tool_sc.add_child(btn_hb)

	btn_zones = _make_hud_pill_btn("[M] โซน: ปิด")
	btn_zones.pressed.connect(_toggle_zones)
	btn_hb.add_child(btn_zones)

	btn_rain = _make_hud_pill_btn("ฝน: ปิด")
	btn_rain.pressed.connect(_toggle_rain)
	btn_hb.add_child(btn_rain)

	btn_time = _make_hud_pill_btn("เวลา: บ่าย")
	btn_time.pressed.connect(_cycle_time_of_day)
	btn_hb.add_child(btn_time)

	btn_audio = _make_hud_pill_btn("[N] เสียง: เปิด")
	btn_audio.pressed.connect(_toggle_audio)
	btn_hb.add_child(btn_audio)

	btn_quality = _make_hud_pill_btn("[F3] ภาพ: สูง")
	btn_quality.pressed.connect(_cycle_quality_tier)
	btn_hb.add_child(btn_quality)

	btn_fps_cap = _make_hud_pill_btn("FPS: 30 (เย็น)")
	btn_fps_cap.visible = PerfProfile.is_native_mobile() or touch_ui_mode
	btn_fps_cap.pressed.connect(func() -> void:
		mobile_fps_60 = not mobile_fps_60
		PerfProfile.mobile_fps_override = 60 if mobile_fps_60 else 0
		SharedProfile.patch_profile({"mobile_fps_60": mobile_fps_60})
		_apply_quality_tier(quality_tier)
		if combat != null:
			combat.show_toast("◆ ล็อกเฟรมเรต: %s" % ("60 FPS (ลื่นสุด · ใช้แบตเพิ่ม)" if mobile_fps_60 else "30 FPS (เย็นนิ่ง · ประหยัดแบต)"), Color(0.56, 1.00, 0.84), 2.2)
	)
	btn_hb.add_child(btn_fps_cap)

	# [TEST_BOT] Test PvP Bot Toggle — auto-hidden when EquipmentRegistry.TEST_BOTS_ENABLED is set false!
	btn_pvp = _make_hud_pill_btn("PvP บอทเทส: ปิด")
	btn_pvp.visible = EquipmentRegistry.TEST_BOTS_ENABLED
	btn_pvp.pressed.connect(_cycle_pvp_mode)
	btn_hb.add_child(btn_pvp)

	btn_pvp_arena_scene = _make_hud_pill_btn("» ลาน PvP 3D")
	btn_pvp_arena_scene.pressed.connect(_open_pvp_3d_arena_scene)
	btn_hb.add_child(btn_pvp_arena_scene)

	btn_touch_mode = _make_hud_pill_btn("ปุ่มสัมผัส: ปิด")
	btn_touch_mode.pressed.connect(func() -> void:
		touch_ui_mode = not touch_ui_mode
		SharedProfile.patch_profile({"touch_ui_override": "touch" if touch_ui_mode else "pc"})
		_sync_mobile_ui_layout()
	)
	btn_hb.add_child(btn_touch_mode)

	btn_btn_size = _make_hud_pill_btn("ขนาดปุ่ม: ปกติ")
	btn_btn_size.pressed.connect(func() -> void:
		mobile_btn_large = not mobile_btn_large
		_sync_mobile_ui_layout()
	)
	btn_hb.add_child(btn_btn_size)

	btn_reduce_motion = _make_hud_pill_btn("ลดสั่นจอ: ปิด")
	btn_reduce_motion.pressed.connect(func() -> void:
		reduce_motion = not reduce_motion
		_sync_hud_buttons()
	)
	btn_hb.add_child(btn_reduce_motion)

	btn_font_size = _make_hud_pill_btn("ตัวหนังสือ: ปกติ")
	btn_font_size.pressed.connect(func() -> void:
		font_large_mode = not font_large_mode
		SharedProfile.patch_profile({"font_large_mode": font_large_mode})
		_apply_font_scale()
		_sync_hud_buttons()
	)
	btn_hb.add_child(btn_font_size)

	btn_pc_scheme = _make_hud_pill_btn("ผังปุ่ม: Hybrid (คลิกตี)")
	btn_pc_scheme.pressed.connect(func() -> void:
		var order: Array[String] = ["hybrid", "action", "moba"]
		pc_scheme = order[(order.find(pc_scheme) + 1) % order.size()]
		if combat != null:
			combat.sync_key_labels(pc_scheme)
			combat.save_progress()
		_sync_hud_buttons()
	)
	btn_hb.add_child(btn_pc_scheme)

	var btn_cover_ret := _make_hud_pill_btn("« หน้าปก / Login")
	btn_cover_ret.pressed.connect(_return_to_boot_cover_scene)
	btn_hb.add_child(btn_cover_ret)

	var hint_p := PanelContainer.new()
	hint_p.name = "PCKeybindHintPanel"
	hint_panel_box = hint_p
	hint_p.position = Vector2(14, 62)
	hint_p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hsb := StyleBoxFlat.new()
	hsb.bg_color = Color(0.04, 0.07, 0.08, 0.68)
	hsb.set_corner_radius_all(6)
	hsb.content_margin_left = 9; hsb.content_margin_right = 9
	hsb.content_margin_top = 4; hsb.content_margin_bottom = 4
	hint_p.add_theme_stylebox_override("panel", hsb)
	ui_layer.add_child(hint_p)

	lbl_info = Label.new()
	lbl_info.text = "WASD: เดิน · ซ้าย: ตี/ล็อก · Q/E: สกิล(ค้างชาร์จ) · Space: พุ่ง · Tab: สลับเป้า · F: คุย"
	lbl_info.add_theme_font_size_override("font_size", 13)
	lbl_info.add_theme_color_override("font_color", Color(0.95, 0.97, 0.92))
	lbl_info.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.07, 0.92))
	lbl_info.add_theme_constant_override("outline_size", 2)
	hint_p.add_child(lbl_info)

	# 3. Screen-Aligned Real-Time Painted Minimap (RuneUITheme chamfered obsidian-brass frame!)
	minimap_tex = _bake_minimap_texture()
	var mm_p := PanelContainer.new()
	mm_p.name = "TopRightMinimapPanel"
	mm_p.anchor_left = 1.0; mm_p.anchor_right = 1.0
	mm_p.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	mm_p.offset_left = -182; mm_p.offset_right = -14
	mm_p.offset_top = 14; mm_p.offset_bottom = 182
	mm_p.add_theme_stylebox_override("panel", RuneTheme.make_plate(Color(0.050, 0.078, 0.112, 0.90), RuneTheme.COL_BRASS, 2, 8, 4, 4, 10))
	ui_layer.add_child(mm_p)
	RuneTheme.attach_brass_corners(mm_p, RuneTheme.COL_BRASS, 10.0)

	minimap_ctrl = Control.new()
	minimap_ctrl.custom_minimum_size = Vector2(160, 160)
	minimap_ctrl.clip_contents = true # Prevent [M] zone rings from EVER overflowing outside the Minimap frame!
	minimap_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	minimap_ctrl.draw.connect(_draw_minimap)
	mm_p.add_child(minimap_ctrl)

	# 4. Cozy Bottom-Center Context Prompt (GROW_DIRECTION_BOTH keeps long Vista text dead-centered!)
	btn_sit_prompt = _make_hud_pill_btn("[E] นั่งผิงไฟ")
	btn_sit_prompt.add_theme_font_size_override("font_size", 16)
	btn_sit_prompt.anchor_left = 0.5; btn_sit_prompt.anchor_right = 0.5
	btn_sit_prompt.anchor_top = 1.0; btn_sit_prompt.anchor_bottom = 1.0
	btn_sit_prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH
	btn_sit_prompt.offset_left = -165; btn_sit_prompt.offset_right = 165
	btn_sit_prompt.offset_top = -176; btn_sit_prompt.offset_bottom = -134
	btn_sit_prompt.visible = false
	btn_sit_prompt.pressed.connect(_on_interact_e)
	ui_layer.add_child(btn_sit_prompt)

	# 5. Full-Screen Vignette Modal Backdrop + Chamfered Brass-Steel Illustrated Portrait Dialog Card
	modal_backdrop = RuneTheme.make_vignette_backdrop(0.76)
	modal_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	modal_backdrop.visible = false
	modal_backdrop.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton:
			var mb := ev as InputEventMouseButton
			if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
				if not bool(active_interact_spot.get("is_pvp_result", false)):
					_set_dungeon_modal(false)
	)
	modal_layer.add_child(modal_backdrop)

	dungeon_modal = PanelContainer.new()
	dungeon_modal.anchor_left = 0.5; dungeon_modal.anchor_right = 0.5
	dungeon_modal.anchor_top = 0.5; dungeon_modal.anchor_bottom = 0.5
	dungeon_modal.grow_horizontal = Control.GROW_DIRECTION_BOTH
	dungeon_modal.grow_vertical = Control.GROW_DIRECTION_BOTH
	dungeon_modal.offset_left = -225; dungeon_modal.offset_right = 225
	dungeon_modal.offset_top = -86; dungeon_modal.offset_bottom = 86
	dungeon_modal.add_theme_stylebox_override("panel", RuneTheme.make_plate(RuneTheme.COL_OBSIDIAN, RuneTheme.COL_BRASS_HOT, 2, 10, 20, 16, 16))
	dungeon_modal.visible = false
	modal_layer.add_child(dungeon_modal)
	RuneTheme.attach_brass_corners(dungeon_modal, RuneTheme.COL_BRASS_HOT, 12.0)

	var d_vb := VBoxContainer.new()
	d_vb.add_theme_constant_override("separation", 10)
	dungeon_modal.add_child(d_vb)

	var d_hdr_hb := HBoxContainer.new()
	d_hdr_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	d_hdr_hb.add_theme_constant_override("separation", 12)
	d_vb.add_child(d_hdr_hb)

	_modal_portrait_box = RuneTheme.make_portrait_medallion("res://assets/ui/portraits/portal_rift.png", 58.0, RuneTheme.COL_BRASS_HOT)
	d_hdr_hb.add_child(_modal_portrait_box)

	var d_title := Label.new()
	d_title.text = "◆ ประตูมิติ: ดันเจี้ยนรอยแยกป่าลึก ◆"
	d_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	d_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	d_title.clip_text = true
	d_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	d_title.add_theme_font_size_override("font_size", 18)
	d_title.add_theme_color_override("font_color", Color(0.92, 0.76, 1.00))
	d_hdr_hb.add_child(d_title)
	lbl_modal_title = d_title

	_modal_scroll = ScrollContainer.new()
	_modal_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_modal_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_modal_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d_vb.add_child(_modal_scroll)

	var d_desc := Label.new()
	d_desc.text = "ระดับแนะนำ: Lv.12–16  ·  ปาร์ตี้ 1–4 คน\nด้านใน: ซากวิหารป่าดิบมืด & บอสผู้พิทักษ์รูนเงา"
	d_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	d_desc.autowrap_mode = TextServer.AUTOWRAP_WORD
	d_desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d_desc.custom_minimum_size = Vector2(420, 0)
	d_desc.add_theme_font_size_override("font_size", 15)
	d_desc.add_theme_color_override("font_color", Color(0.86, 0.90, 0.94))
	_modal_scroll.add_child(d_desc)
	lbl_modal_desc = d_desc

	var d_btn_vb := VBoxContainer.new()
	d_btn_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	d_btn_vb.add_theme_constant_override("separation", 8)
	d_vb.add_child(d_btn_vb)

	var d_btn_hb := HBoxContainer.new()
	d_btn_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	d_btn_hb.add_theme_constant_override("separation", 10)
	d_btn_vb.add_child(d_btn_hb)

	var btn_enter_d := _make_hud_pill_btn("» อัญเชิญบอส")
	btn_enter_d.custom_minimum_size = Vector2(140, 40)
	btn_enter_d.pressed.connect(_on_modal_action_pressed)
	d_btn_hb.add_child(btn_enter_d)
	btn_modal_action = btn_enter_d

	var btn_enter_d2 := _make_hud_pill_btn("» ตีบวกเกราะ")
	btn_enter_d2.custom_minimum_size = Vector2(140, 40)
	btn_enter_d2.visible = false
	btn_enter_d2.pressed.connect(_on_modal_action2_pressed)
	d_btn_hb.add_child(btn_enter_d2)
	btn_modal_action2 = btn_enter_d2

	var d_btn_row2 := HBoxContainer.new()
	d_btn_row2.alignment = BoxContainer.ALIGNMENT_CENTER
	d_btn_row2.add_theme_constant_override("separation", 10)
	d_btn_vb.add_child(d_btn_row2)

	var btn_craft_d := _make_hud_pill_btn("» คราฟต์อุปกรณ์ใหม่")
	btn_craft_d.custom_minimum_size = Vector2(158, 40)
	btn_craft_d.visible = false
	btn_craft_d.pressed.connect(_on_modal_action3_pressed)
	d_btn_row2.add_child(btn_craft_d)
	btn_modal_craft = btn_craft_d

	var btn_close_d := _make_hud_pill_btn("ปิด [F / ESC]")
	btn_close_d.custom_minimum_size = Vector2(120, 40)
	btn_close_d.pressed.connect(func() -> void: _set_dungeon_modal(false))
	d_btn_row2.add_child(btn_close_d)
	btn_modal_close = btn_close_d
	_sync_hud_buttons()


func _draw_monster_zone_overlay() -> void:
	if not show_monster_zones or cam == null:
		return
	var font: Font = ThemeDB.fallback_font
	for z in ChunkData.MONSTER_ZONES:
		var cen: Vector2 = z["center"] as Vector2
		var rad: float = float(z["radius"])
		var col: Color = z["col"] as Color
		var pts := PackedVector2Array()
		for i in range(41):
			var a: float = (float(i) / 40.0) * TAU
			var wx: float = cen.x + cos(a) * rad
			var wz: float = cen.y + sin(a) * rad
			var wy: float = maxf(ChunkData.WATER_LEVEL_Y + 0.08, ChunkData.sample_walkable_y(wx, wz) + 0.14)
			var p3 := Vector3(wx, wy, wz)
			if not cam.is_position_behind(p3):
				pts.append(cam.unproject_position(p3))
		if pts.size() >= 3:
			zone_overlay.draw_polyline(pts, Color(col.r, col.g, col.b, 0.78), 2.5, true)
		var c3 := Vector3(cen.x, ChunkData.sample_walkable_y(cen.x, cen.y) + 0.9, cen.y)
		if not cam.is_position_behind(c3):
			var sp: Vector2 = cam.unproject_position(c3)
			var title_s: String = "%s (%s)" % [str(z["name_th"]), "ปลอดภัย" if bool(z["is_safe"]) else ("Lv.%d-%d" % [int(z["lv_min"]), int(z["lv_max"])])]
			var fs_z: int = int(round(14.0 * _font_scale))
			var tw: float = font.get_string_size(title_s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_z).x
			zone_overlay.draw_string_outline(font, Vector2(sp.x - tw * 0.5, sp.y), title_s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_z, 3, Color(0.04, 0.05, 0.07, 0.92))
			zone_overlay.draw_string(font, Vector2(sp.x - tw * 0.5, sp.y), title_s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_z, col.lightened(0.25))
		if z.has("dungeon_portal_pos"):
			var rbp: Vector2 = z["dungeon_portal_pos"] as Vector2
			var rb3 := Vector3(rbp.x, ChunkData.sample_walkable_y(rbp.x, rbp.y) + 4.9, rbp.y)
			if not cam.is_position_behind(rb3):
				var rsp: Vector2 = cam.unproject_position(rb3)
				var r_lbl := "◆ ประตูมิติเข้าดันเจี้ยนป่าลึก (บอส Lv.15)"
				var fs_p: int = int(round(15.0 * _font_scale))
				var rtw: float = font.get_string_size(r_lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_p).x
				zone_overlay.draw_string_outline(font, Vector2(rsp.x - rtw * 0.5, rsp.y), r_lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_p, 3, Color(0.04, 0.05, 0.07, 0.92))
				zone_overlay.draw_string(font, Vector2(rsp.x - rtw * 0.5, rsp.y), r_lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_p, Color(0.96, 0.72, 1.00))
		if z.has("cavern_portal_pos"):
			var cbp: Vector2 = z["cavern_portal_pos"] as Vector2
			var cb3 := Vector3(cbp.x, ChunkData.sample_walkable_y(cbp.x, cbp.y) + 3.45, cbp.y)
			if not cam.is_position_behind(cb3):
				var csp: Vector2 = cam.unproject_position(cb3)
				var c_lbl := "▲ ปากถ้ำภูเขาโบราณ · ดันเจี้ยนถ้ำลึก (บอส Lv.20)"
				var fs_c: int = int(round(15.0 * _font_scale))
				var ctw: float = font.get_string_size(c_lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_c).x
				zone_overlay.draw_string_outline(font, Vector2(csp.x - ctw * 0.5, csp.y), c_lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_c, 3, Color(0.04, 0.05, 0.07, 0.92))
				zone_overlay.draw_string(font, Vector2(csp.x - ctw * 0.5, csp.y), c_lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_c, Color(1.00, 0.78, 0.42))


func _set_dungeon_modal(open: bool, spot: Dictionary = {}) -> void:
	if open and not spot.is_empty() and bool(spot.get("is_armory", false)) and combat != null and not combat.starter_chosen:
		_open_starter_wizard(false)
		return
	var was_pvp_res: bool = (not open) and dungeon_modal_open and bool(active_interact_spot.get("is_pvp_result", false))
	dungeon_modal_open = open
	active_interact_spot = spot.duplicate() if open else {}
	if open:
		_cancel_active_charge()
		_lmb_held = false
		_rmb_held = false
		_mob_atk_held = false
		_auto_chase_uid = -1
		_nav_waypoints.clear()
		_pending_talk_npc_id = ""
		hero_move_target = Vector2(-9999.0, -9999.0)
		if combat != null:
			combat._mob_quest_expanded = false
		if mobile_rov != null and mobile_rov.has_method("_reset_all_touches"):
			mobile_rov._reset_all_touches()
	if was_pvp_res and combat != null and combat.pvp_match_finished and combat.pvp_mode > 0:
		var res_dm: Dictionary = combat.set_pvp_mode(0, hero_pos)
		var tp_dm: Vector2 = res_dm.get("teleport", Vector2(-9999.0, -9999.0)) as Vector2
		if tp_dm.x > -9000.0:
			hero_pos = tp_dm
			_last_sim_hero_pos = tp_dm
		_sync_hud_buttons()
	if dungeon_modal != null:
		if open and not spot.is_empty():
			if btn_modal_action2 != null:
				btn_modal_action2.visible = false
				btn_modal_action2.disabled = false
			if btn_modal_craft != null:
				btn_modal_craft.visible = bool(spot.get("is_forge", false))
				btn_modal_craft.text = "» คราฟต์อุปกรณ์ใหม่"
			if btn_modal_close != null:
				btn_modal_close.visible = not bool(spot.get("is_pvp_result", false))
				btn_modal_close.text = "ปิด" if touch_ui_mode else "ปิด [F / ESC]"
			active_interact_spot["_quest_mode"] = ""
			active_interact_spot["_quest_npc"] = ""
			active_interact_spot["_forge_bypass_btn2"] = false
			var npc_id_m: String = str(spot.get("npc_id", ""))
			var qd_m: Dictionary = combat.get_npc_quest_dialog_payload(npc_id_m) if (combat != null and not npc_id_m.is_empty()) else {"has_quest": false, "mode": ""}
			var qm_mode: String = str(qd_m.get("mode", ""))
			var border_override: Color = spot.get("border", Color(0.92, 0.78, 0.36, 0.92)) as Color
			if bool(qd_m.get("has_quest", false)) and qm_mode in ["accept", "turnin"]:
				active_interact_spot["_quest_mode"] = qm_mode
				active_interact_spot["_quest_npc"] = npc_id_m
				border_override = qd_m.get("border", border_override) as Color
				if lbl_modal_title != null:
					lbl_modal_title.text = str(qd_m.get("title", ""))
				if lbl_modal_desc != null:
					lbl_modal_desc.text = str(qd_m.get("desc", ""))
				if btn_modal_action != null:
					btn_modal_action.visible = true; btn_modal_action.disabled = false
					btn_modal_action.text = str(qd_m.get("action_label", "» ยืนยัน"))
				if bool(spot.get("is_forge", false)) and btn_modal_action2 != null:
					active_interact_spot["_forge_bypass_btn2"] = true
					btn_modal_action2.visible = true; btn_modal_action2.disabled = false
					btn_modal_action2.text = "» เปิดโรงตีเหล็ก (+ตีบวก)"
			elif bool(spot.get("is_forge", false)):
				_refresh_forge_modal_ui()
			elif bool(spot.get("is_pvp_result", false)):
				if lbl_modal_title != null:
					lbl_modal_title.text = str(spot.get("title", ""))
				if lbl_modal_desc != null:
					lbl_modal_desc.text = str(spot.get("desc", ""))
				if btn_modal_action != null:
					btn_modal_action.visible = true; btn_modal_action.disabled = false
					btn_modal_action.text = str(spot.get("action", "» แข่งรอบใหม่"))
				if btn_modal_action2 != null:
					btn_modal_action2.visible = true; btn_modal_action2.disabled = false
					btn_modal_action2.text = str(spot.get("action2", "กลับโหมดผจญภัย"))
			elif bool(qd_m.get("has_quest", false)) and qm_mode == "progress":
				border_override = qd_m.get("border", border_override) as Color
				if lbl_modal_title != null:
					lbl_modal_title.text = str(qd_m.get("title", ""))
				if lbl_modal_desc != null:
					lbl_modal_desc.text = str(qd_m.get("desc", ""))
				if btn_modal_action != null:
					btn_modal_action.visible = false
					btn_modal_action.disabled = true
			else:
				if lbl_modal_title != null:
					lbl_modal_title.text = str(spot.get("title", ""))
				if lbl_modal_desc != null:
					lbl_modal_desc.text = str(spot.get("desc", ""))
				if btn_modal_action != null:
					var act_txt: String = str(spot.get("action", ""))
					var has_pk: bool = not str(spot.get("portal_kind", "")).is_empty()
					var has_wk: bool = not str(spot.get("warp_kind", "")).is_empty()
					var has_armory: bool = bool(spot.get("is_armory", false))
					var has_wb: bool = bool(spot.get("is_war_banner", false))
					btn_modal_action.visible = not act_txt.is_empty()
					btn_modal_action.disabled = not (has_pk or has_wk or has_armory or has_wb)
					btn_modal_action.text = act_txt
					if has_armory and btn_modal_action2 != null:
						btn_modal_action2.visible = true
						btn_modal_action2.disabled = false
						btn_modal_action2.text = "» ดูโชว์ 5 สาย & เปลี่ยนเพศ"
						if btn_modal_craft != null and combat != null:
							btn_modal_craft.visible = true
							btn_modal_craft.text = "★ คู่หูร่วมรบ: %s" % combat.get_active_companion_label()
					elif has_wb and btn_modal_action2 != null:
						btn_modal_action2.visible = true
						btn_modal_action2.disabled = false
						btn_modal_action2.text = "» ศึกทีม 5v5 (สลับ 20v20)" if _wb_next_team_mode == 2 else "» ศึกใหญ่ 20v20 (สลับ 5v5)"
						if btn_modal_craft != null:
							btn_modal_craft.visible = true
							btn_modal_craft.text = "★ ลานประลอง 3D ออนไลน์ (10v10)"
					elif has_pk and btn_modal_action2 != null:
						btn_modal_action2.visible = true
						btn_modal_action2.disabled = false
						var best_g_s: String = (" (สถิติ %s)" % CombatBridge.format_gauntlet_time(combat.gauntlet_best_sec)) if (combat != null and combat.gauntlet_best_sec > 0.01) else ""
						btn_modal_action2.text = "★ รอยแยกหอคอย 5 เวฟ%s" % best_g_s
						if lbl_modal_desc != null:
							lbl_modal_desc.text += "\n\n★ โหมดท้าทายใหม่: รอยแยกหอคอย 5 เวฟ (บอสหมาป่าแปลงร่าง 2 ร่าง + จอมราชันแวมไพร์ Lv.25 · รางวัล 1,000 G + วัตถุดิบทุกโซน x3!)"
			if _modal_portrait_box != null:
				var por_p: String = "res://assets/ui/portraits/portal_rift.png"
				if bool(spot.get("is_armory", false)) or npc_id_m == "armory":
					por_p = "res://assets/ui/portraits/npc_mint.png"
				elif bool(spot.get("is_forge", false)) or npc_id_m == "blacksmith":
					por_p = "res://assets/ui/portraits/npc_blacksmith.png"
				elif not npc_id_m.is_empty():
					por_p = "res://assets/ui/portraits/npc_somchai.png"
				var ptr: TextureRect = _modal_portrait_box.get_node_or_null("PortraitTex") as TextureRect
				if ptr != null:
					ptr.texture = RuneTheme.load_ui_texture(por_p)
				var psz_m: float = 46.0 if touch_ui_mode else 60.0
				_modal_portrait_box.custom_minimum_size = Vector2(psz_m, psz_m)
				_modal_portrait_box.add_theme_stylebox_override("panel", RuneTheme.make_plate(Color(0.05, 0.08, 0.11, 0.98), border_override, 2, 9, 3, 3, 6))
			var sb_m: StyleBoxFlat = dungeon_modal.get_theme_stylebox("panel") as StyleBoxFlat
			if sb_m != null:
				var bc: Color = border_override
				sb_m.border_color = bc
				sb_m.bg_color = Color(0.045 + bc.r * 0.035, 0.055 + bc.g * 0.030, 0.075 + bc.b * 0.045, 0.95)
				if lbl_modal_title != null:
					lbl_modal_title.add_theme_color_override("font_color", bc.lightened(0.32))
			var vp_sz_m: Vector2 = get_viewport().get_visible_rect().size
			var modal_w: float = minf(540.0, maxf(340.0, vp_sz_m.x - 44.0))
			if lbl_modal_title != null:
				lbl_modal_title.custom_minimum_size = Vector2(modal_w - 130.0, 0.0)
			if lbl_modal_desc != null:
				lbl_modal_desc.custom_minimum_size = Vector2(modal_w - 56.0, 0.0)
			if _modal_scroll != null:
				var max_sc_h: float = clampf(vp_sz_m.y - 230.0, 96.0, 260.0)
				var est_lines: int = maxi(2, lbl_modal_desc.text.count("\n") + 1 + int(ceil(float(lbl_modal_desc.text.length()) / 38.0)))
				var est_h: float = minf(max_sc_h, float(est_lines) * 23.0 * _font_scale + 12.0)
				_modal_scroll.custom_minimum_size = Vector2(modal_w - 44.0, est_h)
				_modal_scroll.scroll_vertical = 0
			dungeon_modal.offset_left = -modal_w * 0.5
			dungeon_modal.offset_right = modal_w * 0.5
			dungeon_modal.offset_top = -96
			dungeon_modal.offset_bottom = 96
			dungeon_modal.size = Vector2(modal_w, 0.0)
			dungeon_modal.reset_size()
			var mh_fin: float = dungeon_modal.size.y
			dungeon_modal.offset_top = -mh_fin * 0.5
			dungeon_modal.offset_bottom = mh_fin * 0.5
			JuiceFX.pop_open_modal(dungeon_modal, 0.18)
		dungeon_modal.visible = open
	if modal_backdrop != null:
		modal_backdrop.visible = open
	if open:
		hero_move_target = Vector2(-9999.0, -9999.0)
		hero_is_moving = false


func _choose_best_context_action() -> Dictionary:
	## Picks the genuinely CLOSEST spot when both an interactable and a sit spot are within reach (blocked in PvP or while dead!).
	if combat != null and (combat.pvp_mode > 0 or (combat.sim != null and not bool(combat.sim.hero.get("alive", true)))):
		return {}
	var isp: Dictionary = _find_nearest_interact_spot()
	var ssp: Dictionary = _find_nearest_sit_spot()
	if not isp.is_empty() and not ssp.is_empty():
		var di: float = hero_pos.distance_to(isp["pos"] as Vector2)
		var ds: float = hero_pos.distance_to(ssp["pos"] as Vector2)
		if ds < di - 0.15:
			return {"type": "sit", "spot": ssp}
		return {"type": "interact", "spot": isp}
	if not isp.is_empty():
		return {"type": "interact", "spot": isp}
	if not ssp.is_empty():
		return {"type": "sit", "spot": ssp}
	return {}


func _on_interact_e() -> void:
	if is_vista_mode:
		is_vista_mode = false
		return
	if dungeon_modal_open:
		_set_dungeon_modal(false)
		return
	if is_sitting_bench:
		_stand_up_from_sit()
		return
	var ctx: Dictionary = _choose_best_context_action()
	if ctx.is_empty():
		return
	if str(ctx["type"]) == "interact":
		var isp: Dictionary = ctx["spot"] as Dictionary
		hero_move_target = Vector2(-9999.0, -9999.0)
		hero_is_moving = false
		if bool(isp.get("is_vista", false)):
			is_vista_mode = true
			vista_phase = 0.0
			return
		_set_dungeon_modal(true, isp)
		return
	_toggle_sit_bench()


func _input(event: InputEvent) -> void:
	if not _world_built:
		return
	## 1. Priority Mobile Touch Routing in _input() so MOUSE_FILTER_STOP HUD panels never swallow thumb drags/releases!
	if (event is InputEventScreenTouch or event is InputEventScreenDrag) and mobile_rov != null and mobile_rov.active_mobile_mode:
		_unlock_audio_once()
		if not is_title_open and not dungeon_modal_open and not _is_char_modal_open():
			_refresh_mobile_touch_exempt_rects()
			if mobile_rov.handle_touch_input(event):
				get_viewport().set_input_as_handled()
				return
	## 2. Global Release Safety Net -> prevents sticky LMB/RMB/Q/W/E/Shift when released over HUD panels!
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if not mb.pressed:
			if mb.button_index == MOUSE_BUTTON_LEFT:
				_lmb_held = false
			elif mb.button_index == MOUSE_BUTTON_RIGHT:
				_rmb_held = false
				if _charge_slot == 0 and _charge_from_rmb:
					_flush_active_charge(false)
	elif event is InputEventKey:
		var ke := event as InputEventKey
		if not ke.pressed:
			var pk: Key = ke.physical_keycode
			var sk2_k: Key = KEY_SHIFT if pc_scheme == "action" else (KEY_W if pc_scheme == "moba" else KEY_E)
			if (pk == KEY_Q and _charge_slot == 0 and not _charge_from_rmb) or (pk == sk2_k and _charge_slot == 1):
				if not _charge_from_hud:
					_flush_active_charge(false)


func _unhandled_input(event: InputEvent) -> void:
	if not _world_built:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed:
			_unlock_audio_once()
		if mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed:
			_lmb_held = false
			return
		if mb.button_index == MOUSE_BUTTON_RIGHT and not mb.pressed:
			_rmb_held = false
			if _charge_slot == 0 and _charge_from_rmb:
				_flush_active_charge(false)
			return
		if is_title_open or dungeon_modal_open or _is_char_modal_open():
			return
		# In active Mobile Touch mode, ignore synthetic mouse-from-touch world taps so thumb controls own input cleanly!
		if mobile_rov != null and mobile_rov.active_mobile_mode and (mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_RIGHT):
			return
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			if not is_vista_mode:
				target_zoom = clampf(target_zoom * 0.90, ZOOM_MIN, ZOOM_MAX)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if not is_vista_mode:
				target_zoom = clampf(target_zoom * 1.11, ZOOM_MIN, ZOOM_MAX)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
			if is_vista_mode:
				is_vista_mode = false
				return
			if pc_scheme == "action":
				# 1:1 PvP Action Mode: RMB = Skill 1 (Hold to Charge, Release to Cast)!
				_begin_charge(0, false, true)
			else:
				if pc_scheme == "moba":
					var picked_r: Dictionary = combat.pick_enemy_at_screen_pos(cam, mb.position) if combat != null else {}
					if not picked_r.is_empty():
						_auto_chase_uid = int(picked_r["uid"])
						if hero_pos.distance_to(picked_r["pos"] as Vector2) <= combat.get_hero_attack_range() + 0.55:
							_on_combat_slot(-1, true)
						return
				_rmb_held = true
				_auto_chase_uid = -1
				var hit_p: Vector2 = _screen_to_ground(mb.position)
				if hit_p.x > -9000.0:
					if is_sitting_bench:
						_stand_up_from_sit()
					_nav_waypoints.clear()
					_pending_talk_npc_id = ""
					hero_move_target = hit_p
					_click_stall_t = 0.0
					if combat != null:
						combat.add_ground_click_marker(hit_p, "walk")
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			if is_vista_mode:
				is_vista_mode = false
				return
			var picked: Dictionary = combat.pick_enemy_at_screen_pos(cam, mb.position) if combat != null else {}
			if picked.is_empty():
				var picked_npc: Dictionary = _pick_npc_at_screen_pos(mb.position)
				if not picked_npc.is_empty():
					_lmb_held = false
					_auto_chase_uid = -1
					var nid_c: String = str(picked_npc.get("id", ""))
					var npos_c: Vector2 = picked_npc["pos"] as Vector2
					if hero_pos.distance_to(npos_c) <= 2.9:
						_open_npc_spot_by_id(nid_c)
					else:
						if is_sitting_bench:
							_stand_up_from_sit()
						_pending_talk_npc_id = nid_c
						var stop_dir: Vector2 = (npos_c - hero_pos).normalized()
						var talk_dest: Vector2 = npos_c - stop_dir * 1.55
						_nav_waypoints = _build_quest_waypoints(hero_pos, talk_dest)
						hero_move_target = _nav_waypoints.pop_front() if not _nav_waypoints.is_empty() else ChunkData.resolve_walkable_pos(talk_dest, talk_dest, 0.45)
						_click_stall_t = 0.0
					return
			if pc_scheme == "action":
				# 1:1 PvP Action Mode: LMB swings cleanly in place (no accidental auto-chase pull into danger!)
				_lmb_held = true
				_auto_chase_uid = -1
				_nav_waypoints.clear()
				_pending_talk_npc_id = ""
				_on_combat_slot(-1, false)
			elif not picked.is_empty():
				_lmb_held = true
				_auto_chase_uid = int(picked["uid"])
				_nav_waypoints.clear()
				_pending_talk_npc_id = ""
				hero_move_target = Vector2(-9999.0, -9999.0)
				if is_sitting_bench:
					_stand_up_from_sit()
				if combat != null:
					combat.locked_target_uid = _auto_chase_uid
					combat._lock_was_auto = false
					combat.add_ground_click_marker(picked["pos"] as Vector2, "attack")
				var dist_p: float = hero_pos.distance_to(picked["pos"] as Vector2)
				if dist_p <= combat.get_hero_attack_range() + 0.55:
					_on_combat_slot(-1, true)
			elif pc_scheme == "hybrid":
				# Hybrid Mode: LMB on empty ground walks cleanly (do NOT set _lmb_held so next frame never air-swings!)
				_lmb_held = false
				_auto_chase_uid = -1
				var hit_lh: Vector2 = _screen_to_ground(mb.position)
				if hit_lh.x > -9000.0:
					if is_sitting_bench:
						_stand_up_from_sit()
					_nav_waypoints.clear()
					_pending_talk_npc_id = ""
					hero_move_target = hit_lh
					_click_stall_t = 0.0
					if combat != null:
						combat.add_ground_click_marker(hit_lh, "walk")
			else:
				_lmb_held = true
				_auto_chase_uid = -1
				_on_combat_slot(-1)
	elif event is InputEventKey:
		var ke := event as InputEventKey
		var pk: Key = ke.physical_keycode
		if not ke.pressed:
			var sk2_rel: Key = KEY_SHIFT if pc_scheme == "action" else (KEY_W if pc_scheme == "moba" else KEY_E)
			if (pk == KEY_Q and _charge_slot == 0 and not _charge_from_rmb) or (pk == sk2_rel and _charge_slot == 1):
				if not _charge_from_hud:
					_flush_active_charge(false)
			return
		if ke.pressed and not ke.echo:
			# Native PC Fullscreen Toggle: [F11] or [Alt+Enter]
			if pk == KEY_F11 or ((pk == KEY_ENTER or pk == KEY_KP_ENTER) and ke.alt_pressed):
				var cur_wm: int = DisplayServer.window_get_mode()
				var next_wm: int = DisplayServer.WINDOW_MODE_WINDOWED if (cur_wm == DisplayServer.WINDOW_MODE_FULLSCREEN or cur_wm == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN) else DisplayServer.WINDOW_MODE_FULLSCREEN
				DisplayServer.window_set_mode(next_wm)
				get_viewport().set_input_as_handled()
				return
			# Title screen keyboard handling: Enter enters world when not editing name; ignore all gameplay hotkeys!
			if is_title_open:
				if (pk == KEY_ENTER or pk == KEY_KP_ENTER) and (title_overlay == null or not title_overlay.is_typing_text()):
					if title_overlay != null:
						title_overlay.trigger_enter_world()
					get_viewport().set_input_as_handled()
				return
			# Never steal typing keys while player is editing their character name!
			if char_modal != null and char_modal.is_typing_text():
				if pk == KEY_ESCAPE:
					char_modal.set_open(false)
					get_viewport().set_input_as_handled()
				return
			# Ignore OS / Desktop modifier combos (Alt+Tab, Win+G GameBar, Win+M Minimize, Win+D Desktop, Ctrl+C/V)
			if ke.alt_pressed or ke.ctrl_pressed or ke.meta_pressed:
				return
			_unlock_audio_once()
			# 1:1 PvP PC Schemes (Action / MOBA / Hybrid) — physical_keycode works on BOTH Thai & English layouts!
			if pk == KEY_ESCAPE:
				if _charge_slot >= 0:
					_cancel_active_charge()
				elif _is_char_modal_open():
					_close_all_overlay_modals()
				elif is_vista_mode:
					is_vista_mode = false
				elif dungeon_modal_open:
					_set_dungeon_modal(false)
				elif is_sitting_bench:
					_stand_up_from_sit()
				elif mobile_menu_expanded:
					mobile_menu_expanded = false
					_sync_mobile_ui_layout()
			elif pk == KEY_K and not dungeon_modal_open and not is_vista_mode and (starter_wizard == null or not starter_wizard.is_open()) and (craft_modal == null or not craft_modal.is_open()):
				_toggle_char_modal(-1)
			elif (pk == KEY_ENTER or pk == KEY_KP_ENTER) and dungeon_modal_open:
				if btn_modal_action != null and btn_modal_action.visible and not btn_modal_action.disabled:
					_on_modal_action_pressed()
			elif pk == KEY_F and not _is_char_modal_open():
				# Smart Context-Aware [F]: interacts when near NPC/Bench/Portal/Blacksmith; guards against burning 20s Heal Potion in Camp or approaching an NPC!
				if is_vista_mode or is_sitting_bench or dungeon_modal_open or (not _choose_best_context_action().is_empty()):
					_on_interact_e()
				else:
					var approach_sp: Dictionary = {}
					var best_app_d: float = 4.2
					if combat != null and combat.pvp_mode == 0:
						for sp_a in interact_spots:
							var da: float = hero_pos.distance_to(sp_a["pos"] as Vector2)
							if da < best_app_d:
								best_app_d = da
								approach_sp = sp_a
					if not approach_sp.is_empty():
						var app_npc: String = str(approach_sp.get("npc_id", ""))
						if not app_npc.is_empty():
							_pending_talk_npc_id = app_npc
						var app_pos: Vector2 = approach_sp["pos"] as Vector2
						var app_dest: Vector2 = app_pos - (app_pos - hero_pos).normalized() * 1.45
						_nav_waypoints = _build_quest_waypoints(hero_pos, app_dest)
						hero_move_target = _nav_waypoints.pop_front() if not _nav_waypoints.is_empty() else ChunkData.resolve_walkable_pos(app_dest, app_dest, 0.45)
					else:
						var in_camp_safe: bool = (combat != null and combat.pvp_mode == 0 and CombatBridge.CAMP_SAFE_RECT.has_point(hero_pos))
						var is_full_hp: bool = (combat != null and combat.sim != null and int(combat.sim.hero.get("hp", 0)) >= int(combat.sim.hero.get("max_hp", 1)))
						if not in_camp_safe and not is_full_hp:
							_on_combat_slot(6)
			elif not dungeon_modal_open and not _is_char_modal_open():
				var sk2_k: Key = KEY_SHIFT if pc_scheme == "action" else (KEY_W if pc_scheme == "moba" else KEY_E)
				var chest_k: Key = KEY_C if pc_scheme == "hybrid" else KEY_E
				if pk == KEY_TAB:
					if combat != null:
						combat.cycle_target_lock()
					get_viewport().set_input_as_handled()
				elif pk == KEY_HOME or pk == KEY_0:
					if not is_vista_mode:
						target_zoom = CAM_ZOOM_MOB_DEF if touch_ui_mode else CAM_ZOOM_PC_DEF
				elif pk == KEY_M:
					_toggle_zones()
				elif pk == KEY_G:
					_toggle_rain()
				elif pk == KEY_T:
					_cycle_time_of_day()
				elif pk == KEY_N:
					_toggle_audio()
				elif pk == KEY_F3:
					_cycle_quality_tier()
				elif pk == KEY_Q:
					_begin_charge(0, false, false)
				elif pk == sk2_k:
					_begin_charge(1, false, false)
				elif pk == chest_k:
					_on_combat_slot(4)
				elif pk == KEY_SPACE:
					# Cancel-safe Instant-On-Press Dash (0ms latency!): safely cancels active Q/E charge when Boots are ready so Hero never lunges back into Boss telegraphs!
					_on_combat_slot(5, false, 0.0)
				elif pk == KEY_V or (pc_scheme == "moba" and pk == KEY_D):
					_on_combat_slot(6)
				elif pk == KEY_R:
					_on_combat_mech()
				elif pk in [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5]:
					if combat != null and combat.pvp_mode == 0:
						combat.show_toast("◆ คุยกับ เจ๊มิ้น · ผู้ดูแลคลังอาวุธ ในแคมป์เพื่อเปลี่ยนอาวุธ/ชุดเกราะ", Color(1.0, 0.78, 0.34), 2.2)


func _screen_to_ground(scr_p: Vector2) -> Vector2:
	## Exact Ray-March + 6-Step Bisection against sample_walkable_y() -> <2cm click accuracy across 4m/8m mesa cliffs & stairs!
	if cam == null:
		return Vector2(-9999.0, -9999.0)
	var ro: Vector3 = cam.project_ray_origin(scr_p)
	var rd: Vector3 = cam.project_ray_normal(scr_p)
	if absf(rd.y) < 0.001:
		return Vector2(-9999.0, -9999.0)
	var t_hi: float = maxf(0.1, (12.5 - ro.y) / rd.y)
	var t_lo: float = maxf(t_hi + 0.5, (-2.5 - ro.y) / rd.y)
	var steps: int = 56
	var prev_t: float = t_hi
	var found: bool = false
	var hit_a: float = t_hi; var hit_b: float = t_lo
	for i in range(1, steps + 1):
		var t: float = lerpf(t_hi, t_lo, float(i) / float(steps))
		var p3: Vector3 = ro + rd * t
		var gy: float = ChunkData.sample_walkable_y(clampf(p3.x, -30.0, 84.0), clampf(p3.z, -32.0, 28.0))
		if p3.y <= gy:
			hit_a = prev_t; hit_b = t; found = true
			break
		prev_t = t
	if not found:
		var t_fb: float = (ChunkData.sample_walkable_y(hero_pos.x, hero_pos.y) - ro.y) / rd.y
		if t_fb <= 0.0:
			return Vector2(-9999.0, -9999.0)
		var pf: Vector3 = ro + rd * t_fb
		return Vector2(clampf(pf.x, -30.0, 82.0), clampf(pf.z, -30.0, 26.0))
	for _b in range(6):
		var tm: float = (hit_a + hit_b) * 0.5
		var pm: Vector3 = ro + rd * tm
		var gm: float = ChunkData.sample_walkable_y(clampf(pm.x, -30.0, 84.0), clampf(pm.z, -32.0, 28.0))
		if pm.y <= gm:
			hit_b = tm
		else:
			hit_a = tm
	var res3: Vector3 = ro + rd * ((hit_a + hit_b) * 0.5)
	return Vector2(clampf(res3.x, -30.0, 82.0), clampf(res3.z, -30.0, 26.0))


func _release_stuck_movement_keys() -> void:
	const MOVE_KEYS: Array[Key] = [KEY_W, KEY_A, KEY_S, KEY_D, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_Q, KEY_E, KEY_SHIFT, KEY_SPACE]
	for k in MOVE_KEYS:
		if Input.is_physical_key_pressed(k) or Input.is_key_pressed(k):
			var ev := InputEventKey.new()
			ev.keycode = k
			ev.physical_keycode = k
			ev.pressed = false
			Input.parse_input_event(ev)
	Input.flush_buffered_events()


func _notification(what: int) -> void:
	## Prevent Alt+Tab sticky movement keys, flush dirty quest saves, pause background audio, and protect single-player Hero!
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if combat != null and combat._dirty_save:
			combat.save_progress()
		SharedProfile.flush_pending_io()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_handle_android_back_button()
		return
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		if combat != null and combat._dirty_save:
			combat.save_progress()
		SharedProfile.flush_pending_io()
		_window_focused = false
		_lmb_held = false
		_rmb_held = false
		_mob_atk_held = false
		_auto_chase_uid = -1
		if combat != null and combat.sim != null:
			combat.sim.auto_attack_uid = -1
		_cancel_active_charge()
		if mobile_rov != null and mobile_rov.has_method("_reset_all_touches"):
			mobile_rov._reset_all_touches()
		_release_stuck_movement_keys()
		hero_move_target = Vector2(-9999.0, -9999.0)
		hero_is_moving = false
		if audio_mgr != null and not audio_mgr.muted:
			_unfocused_audio_paused = true
			audio_mgr.set_muted(true)
			if combat != null:
				combat.sync_audio_muted(true)
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_WM_WINDOW_FOCUS_IN or what == NOTIFICATION_APPLICATION_RESUMED:
		_window_focused = true
		_release_stuck_movement_keys()
		if _unfocused_audio_paused:
			_unfocused_audio_paused = false
			if audio_mgr != null:
				audio_mgr.set_muted(false)
			if combat != null:
				combat.sync_audio_muted(false)


var _last_back_ms: int = -9999

func _handle_android_back_button() -> void:
	## Android Back Gesture: close active overlays cleanly first; double-tap returns to Boot Cover with safe save flush!
	var foc_b: Control = get_viewport().gui_get_focus_owner() if get_viewport() != null else null
	if foc_b is LineEdit:
		foc_b.release_focus()
		DisplayServer.virtual_keyboard_hide()
		return
	if _is_char_modal_open():
		_close_all_overlay_modals()
		return
	if dungeon_modal_open:
		_set_dungeon_modal(false)
		return
	if mobile_menu_expanded:
		mobile_menu_expanded = false
		_sync_mobile_ui_layout()
		return
	if is_vista_mode:
		is_vista_mode = false
		return
	var now_ms: int = Time.get_ticks_msec()
	if now_ms - _last_back_ms <= 2400:
		_return_to_boot_cover_scene()
	else:
		_last_back_ms = now_ms
		if combat != null:
			combat.show_toast("◆ กดปุ่มย้อนกลับอีกครั้งเพื่อกลับหน้าหลัก", Color(1.00, 0.88, 0.42), 2.3)


func _read_iso_wasd() -> Vector2:
	if not _window_focused or not DisplayServer.window_is_focused() or is_title_open or dungeon_modal_open or _is_char_modal_open():
		return Vector2.ZERO
	var ix: float = 0.0; var iy: float = 0.0
	# In MOBA mode, W/D are skills — keep arrow keys active while RMB steers walk!
	if pc_scheme != "moba":
		if Input.is_physical_key_pressed(KEY_W): iy -= 1.0
		if Input.is_physical_key_pressed(KEY_S): iy += 1.0
		if Input.is_physical_key_pressed(KEY_A): ix -= 1.0
		if Input.is_physical_key_pressed(KEY_D): ix += 1.0
	if Input.is_key_pressed(KEY_UP):    iy -= 1.0
	if Input.is_key_pressed(KEY_DOWN):  iy += 1.0
	if Input.is_key_pressed(KEY_LEFT):  ix -= 1.0
	if Input.is_key_pressed(KEY_RIGHT): ix += 1.0
	if ix == 0.0 and iy == 0.0:
		return Vector2.ZERO
	return _screen_dir_to_world_2d(Vector2(ix, iy))


func _collect_omni_lights() -> void:
	_all_omni_lights.clear()
	var stack: Array[Node] = [world_root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is OmniLight3D and cur != _wep_charge_light:
			_all_omni_lights.append(cur as OmniLight3D)
		for ch in cur.get_children():
			stack.append(ch)


func _update_nearest_omni_lights(focus_xz: Vector2) -> void:
	## Keeps strictly the N closest OmniLight3Ds visible (LOW iPhone 8 = 2, MEDIUM = 4, HIGH PC = 8 -> GLES3 8-light/mesh budget safe!).
	## Reserves 1 hardware slot whenever the Hero's 3D Weapon Charge Light is active so total visible OmniLights NEVER exceed 8!
	var max_l: int = int(perf_preset.get("max_omni_lights", 8))
	if PerfProfile.is_native_mobile() and quality_tier <= PerfProfile.Tier.MEDIUM:
		# On iOS/Android, turn off terrain-shading point lights in bright afternoon daylight (emissive lanterns still glow!)
		if _night_blend < 0.08 and _sunset_blend < 0.15 and rain_wetness < 0.15:
			max_l = 0
		else:
			max_l = mini(max_l, 2)
	if _wep_charge_light != null and is_instance_valid(_wep_charge_light) and _wep_charge_light.visible:
		max_l = maxi(0, max_l - 1)
	if max_l <= 0:
		if _last_omni_max_l != 0:
			_last_omni_max_l = 0
			for l_off in _all_omni_lights:
				if is_instance_valid(l_off):
					l_off.visible = false
	elif _all_omni_lights.size() <= max_l:
		if _last_omni_max_l != max_l:
			_last_omni_max_l = max_l
			for l0 in _all_omni_lights:
				if is_instance_valid(l0):
					l0.visible = true
	elif _last_omni_max_l != max_l or focus_xz.distance_squared_to(_last_omni_focus) >= 1.0:
		_last_omni_max_l = max_l
		_last_omni_focus = focus_xz
		var scored: Array = []
		for l in _all_omni_lights:
			if not is_instance_valid(l): continue
			var lp: Vector3 = l.global_position
			var d2: float = focus_xz.distance_squared_to(Vector2(lp.x, lp.z))
			scored.append([d2, l])
		scored.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
		for i in range(scored.size()):
			(scored[i][1] as OmniLight3D).visible = (i < max_l)
	# Section 15 Restricted-Camera Zone Visibility Culling (expands smoothly on 21:9 & 32:9 Ultrawide -> ZERO edge pop-in!)
	var allow_cull: bool = not is_vista_mode
	var vp_s: Vector2 = get_viewport().get_visible_rect().size if get_viewport() != null else Vector2(1280.0, 720.0)
	var aspect_now: float = vp_s.x / maxf(1.0, vp_s.y)
	var uw_pad: float = maxf(0.0, (aspect_now - 1.78) * 14.0)
	if rift_pack.has("root") and is_instance_valid(rift_pack["root"]):
		(rift_pack["root"] as Node3D).visible = (not allow_cull) or (focus_xz.distance_to(ChunkData.RIFT_PORTAL_POS) < 36.0 + uw_pad)
	if camp_node != null and is_instance_valid(camp_node):
		camp_node.visible = (not allow_cull) or (focus_xz.x < 30.0 + uw_pad)
	if pier_node != null and is_instance_valid(pier_node):
		pier_node.visible = (not allow_cull) or (focus_xz.x < 36.0 + uw_pad)
	if stream_pack.has("root") and is_instance_valid(stream_pack["root"]):
		(stream_pack["root"] as Node3D).visible = (not allow_cull) or (focus_xz.x > 10.0 - uw_pad)
	if alt_mist_pack.has("root") and is_instance_valid(alt_mist_pack["root"]):
		(alt_mist_pack["root"] as Node3D).visible = (not allow_cull) or (focus_xz.x > 22.0 - uw_pad)
	if cavern_pack.has("root") and is_instance_valid(cavern_pack["root"]):
		(cavern_pack["root"] as Node3D).visible = (not allow_cull) or (focus_xz.x > 36.0 - uw_pad)


func _process(raw_dt: float) -> void:
	if not _world_built:
		return
	# Pause offline Open-World (incl. local bot PvP) when backgrounded/locked to protect Hero & prevent iOS 0x8badf00d GPU kill!
	if not _window_focused:
		return
	var dt: float = minf(raw_dt, 0.05) # Clamp dt -> ZERO low-FPS click-to-move overshoot oscillation!
	time_acc += dt
	var wiz_open: bool = (starter_wizard != null and starter_wizard.is_open())
	if world_root != null and is_instance_valid(world_root):
		var want_world_vis: bool = not wiz_open
		if world_root.visible != want_world_vis:
			world_root.visible = want_world_vis
	if wiz_open:
		starter_wizard.tick(dt)
		return
	# OS Release Polling Safety Net (never gets stuck if mouse/key released outside viewport, on 2nd monitor, or over HUD!)
	if _lmb_held and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_lmb_held = false
	if _rmb_held and not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		_rmb_held = false
	if _charge_slot >= 0 and (not touch_ui_mode or not _charge_from_hud):
		if _charge_from_hud:
			if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and _charge_hold_t > 0.06:
				_flush_active_charge(true)
		else:
			var sk2_poll: Key = KEY_SHIFT if pc_scheme == "action" else (KEY_W if pc_scheme == "moba" else KEY_E)
			var key_down: bool = (_charge_slot == 0 and ((_charge_from_rmb and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)) or ((not _charge_from_rmb) and Input.is_physical_key_pressed(KEY_Q)))) or (_charge_slot == 1 and Input.is_physical_key_pressed(sk2_poll))
			if not key_down and _charge_hold_t > 0.06:
				_flush_active_charge(false)
	# Poll 180-deg landscape flip safe-area changes & live Boss HP Bar visibility!
	_safe_area_poll_t += dt
	if _safe_area_poll_t >= 0.25:
		_safe_area_poll_t = 0.0
		if touch_ui_mode and (OS.has_feature("ios") or OS.has_feature("android")):
			var sa_now: Rect2i = DisplayServer.get_display_safe_area()
			if sa_now != _last_safe_area_rect:
				_last_safe_area_rect = sa_now
				_sync_mobile_ui_layout()
		var boss_vis_now: bool = (combat != null and combat._boss_bar_panel != null and combat._boss_bar_panel.visible)
		if boss_vis_now != _prev_boss_bar_vis:
			_prev_boss_bar_vis = boss_vis_now
			_reposition_hint_panel()

	var ui_blocked: bool = dungeon_modal_open or _is_char_modal_open() or is_title_open
	# Hold-RMB Continuous Steer (MOBA/Hybrid) + Hold-LMB / Mobile Hold-Attack (with Exact Target Auto-Chase!)
	if _rmb_held and pc_scheme != "action" and not ui_blocked and not is_vista_mode and _window_focused:
		var r_hit: Vector2 = _screen_to_ground(get_viewport().get_mouse_position())
		if r_hit.x > -9000.0:
			if is_sitting_bench:
				_stand_up_from_sit()
			hero_move_target = r_hit
			_click_stall_t = 0.0

	var chase_mv := Vector2.ZERO
	if (_lmb_held or _mob_atk_held or _auto_chase_uid >= 0) and not ui_blocked and not is_vista_mode and _window_focused and _charge_slot < 0 and combat != null and combat.sim != null:
		var eff_rng: float = combat.get_hero_attack_range()
		var atk_cd_now: float = float(combat.sim.hero.get("atk_cd", 0.0))
		if _mob_atk_held or _auto_chase_uid >= 0:
			var tgt_u: Dictionary = combat.get_enemy_by_uid(_auto_chase_uid) if _auto_chase_uid >= 0 else combat.get_locked_target_unit()
			if not tgt_u.is_empty() and bool(tgt_u.get("alive", false)):
				var tp_c: Vector2 = tgt_u["pos"] as Vector2
				var dc_t: float = hero_pos.distance_to(tp_c)
				if _auto_chase_uid >= 0 and dc_t > 24.0:
					_auto_chase_uid = -1
				else:
					var min_sep_stop: float = float(combat.sim.hero.get("radius", 0.55)) + float(tgt_u.get("radius", 0.55)) + 0.52
					var stop_r: float = maxf(eff_rng * 0.92, min_sep_stop)
					if dc_t > stop_r:
						chase_mv = (tp_c - hero_pos).normalized()
					elif atk_cd_now <= 0.02:
						# Continuous Click-to-Auto-Attack: keeps attacking until target dies or player moves away!
						_on_combat_slot(-1, true)
			else:
				_auto_chase_uid = -1
				if _mob_atk_held and atk_cd_now <= 0.02:
					_on_combat_slot(-1, true)
		elif _lmb_held and atk_cd_now <= 0.02:
			_on_combat_slot(-1, false)

	# 2-Stage Skill Charge Timer (1.30s + Charge Speed Mult on Q/E only + Unscaled 2.80s Auto-Release + Metallic Pings!)
	if _charge_slot >= 0 and combat != null and combat.sim != null:
		var h_st_c: Dictionary = combat.sim.hero
		if bool(combat.sim.player_charge_broken) or not bool(h_st_c.get("alive", true)) or float(h_st_c.get("stun_t", 0.0)) > 0.02 or ui_blocked or is_vista_mode or is_sitting_bench:
			combat.sim.player_charge_broken = false
			_cancel_active_charge()
		else:
			var max_c: float = DASH_CHARGE_MAX_SEC if _charge_slot == 5 else CHARGE_MAX_SEC
			var ch_mult: float = 1.0 if _charge_slot == 5 else combat.sim.get_hero_charge_speed_mult()
			_charge_hold_t += dt
			_charge_t = minf(max_c, _charge_t + dt * ch_mult)
			var ch_ratio: float = clampf(_charge_t / max_c, 0.0, 1.0)
			var ch_stage: int = 2 if ch_ratio >= 0.96 else (1 if ch_ratio >= 0.48 else 0)
			combat.hero_charge_slot = _charge_slot
			combat.hero_charge_ratio = ch_ratio
			h_st_c["charging_slow"] = (_charge_slot <= 1)
			h_st_c["charge_ratio"] = ch_ratio
			h_st_c["charge_stage"] = ch_stage
			if _charge_slot in [0, 1] and not str(h_st_c.get("skill_shout_txt", "")).is_empty():
				h_st_c["skill_shout_t"] = maxf(float(h_st_c.get("skill_shout_t", 0.0)), 0.45)
			# Update Live Ground Aim Preview & Face Cursor on PC (or Auto-Aim / Drag Direction on HUD/Mobile!)
			if _charge_from_hud:
				if _charge_drag_dir.length_squared() > 0.01:
					combat.hero_aim_dir = _charge_drag_dir
					var sks_dr: Array = combat.sim.get_active_skills_for_unit(h_st_c)
					var dr_rng: float = float((sks_dr[_charge_slot] as Dictionary).get("range", 5.8)) if (_charge_slot >= 0 and _charge_slot < sks_dr.size()) else 5.8
					combat.hero_aim_pos = hero_pos + _charge_drag_dir * (dr_rng * _charge_drag_mag)
				else:
					var np_a: Vector2 = combat.find_nearest_enemy_pos(hero_pos, 15.0)
					if np_a.x > -9000.0:
						combat.hero_aim_pos = np_a
						combat.hero_aim_dir = (np_a - hero_pos).normalized() if np_a.distance_to(hero_pos) > 0.05 else Vector2.from_angle(hero_facing)
						hero_facing = combat.hero_aim_dir.angle()
						h_st_c["facing"] = hero_facing
						h_st_c["visual_facing"] = hero_facing
					else:
						combat.hero_aim_dir = Vector2.from_angle(hero_facing)
						combat.hero_aim_pos = hero_pos + combat.hero_aim_dir * 5.5
			else:
				var aim_now: Vector2 = _get_aim_world_pos()
				combat.hero_aim_pos = aim_now
				var ad_v: Vector2 = aim_now - hero_pos
				if ad_v.length_squared() > 0.04:
					combat.hero_aim_dir = ad_v.normalized()
					hero_facing = combat.hero_aim_dir.angle()
					h_st_c["facing"] = hero_facing
					h_st_c["visual_facing"] = hero_facing
			# Stage-1 (48%) & Stage-2 (96%) Authentic PvP Metallic Pings + 4-Point Star Flash!
			if ch_stage > _charge_ping_stage:
				_charge_ping_stage = ch_stage
				combat.charge_ping_flash_t = 0.34
				combat.charge_ping_stage = ch_stage
				if combat.combat_audio != null and (audio_mgr == null or not audio_mgr.muted):
					combat.combat_audio.play_sfx("charge_ping_2" if ch_stage >= 2 else "charge_ping_1")
			if _charge_hold_t >= CHARGE_HOLD_MAX_SEC:
				_flush_active_charge(_charge_from_hud)
	elif combat != null:
		combat.hero_charge_slot = -1
		combat.hero_charge_ratio = 0.0
		if combat.sim != null:
			combat.sim.hero["charging_slow"] = false
			combat.sim.hero["charge_ratio"] = 0.0
			combat.sim.hero["charge_stage"] = 0

	var move_v: Vector2 = _read_iso_wasd()
	if move_v.length_squared() > 0.01:
		_last_wasd_dir = move_v.normalized()
		_last_wasd_t = time_acc
	# Blend Mobile RoV Analog Left Joystick cleanly using true isometric ground projection (0.00 deg skew!)
	if move_v.length_squared() < 0.01 and not ui_blocked and mobile_rov != null and mobile_rov.active_mobile_mode and mobile_rov.joy_vector.length_squared() > 0.01:
		move_v = _screen_dir_to_world_2d(mobile_rov.joy_vector as Vector2)
		if move_v.length_squared() > 0.01:
			_last_wasd_dir = move_v.normalized()
			_last_wasd_t = time_acc
	var is_click_move: bool = false
	if move_v.length_squared() > 0.01 and not ui_blocked:
		if is_vista_mode:
			is_vista_mode = false
		if is_sitting_bench:
			_stand_up_from_sit()
		hero_move_target = Vector2(-9999.0, -9999.0)
		_nav_waypoints.clear()
		_pending_talk_npc_id = ""
		_auto_chase_uid = -1
		_click_stall_t = 0.0
	elif chase_mv.length_squared() > 0.01:
		move_v = chase_mv
	elif hero_move_target.x > -9000.0 and not is_sitting_bench and not ui_blocked:
		var dv: Vector2 = hero_move_target - hero_pos
		var wp_tol: float = 0.65 if not _nav_waypoints.is_empty() else 0.28
		if dv.length() > wp_tol:
			move_v = dv.normalized()
			is_click_move = true
		elif not _nav_waypoints.is_empty():
			hero_move_target = _nav_waypoints.pop_front()
			_click_stall_t = 0.0
		else:
			hero_move_target = Vector2(-9999.0, -9999.0)
			_click_stall_t = 0.0
			if not _pending_talk_npc_id.is_empty():
				var talk_id: String = _pending_talk_npc_id
				_pending_talk_npc_id = ""
				_open_npc_spot_by_id(talk_id)

	var prev_pos: Vector2 = hero_pos
	var wants_move: bool = (not is_sitting_bench) and (not ui_blocked) and (move_v.length_squared() > 0.01)
	if combat != null and combat.sim != null:
		# Honor external hero_pos teleports (e.g. sitting/standing or QA scripts) before stepping CombatSim!
		if hero_pos.distance_squared_to(_last_sim_hero_pos) > 0.0001:
			combat.sim.hero["pos"] = hero_pos
			combat.sim.hero["elev_y"] = ChunkData.sample_walkable_y(hero_pos.x, hero_pos.y)
		var sim_mv: Vector2 = move_v if wants_move else Vector2.ZERO
		if is_sitting_bench and (combat.pvp_mode > 0 or not bool(combat.sim.hero.get("alive", true))):
			is_sitting_bench = false
			active_sit_spot = {}
		if is_vista_mode and (combat.pvp_mode > 0 or not bool(combat.sim.hero.get("alive", true))):
			is_vista_mode = false
		if combat.pvp_mode > 0 and _is_char_modal_open():
			_close_all_overlay_modals()
		if (is_sitting_bench or ui_blocked) and not bool(combat.sim.hero.get("slide_ease_out", false)):
			combat.sim.hero["slide_t"] = 0.0
		if is_sitting_bench and combat.pvp_mode == 0 and bool(combat.sim.hero.get("alive", true)):
			var h_hp: int = int(combat.sim.hero["hp"])
			var h_mhp: int = int(combat.sim.hero["max_hp"])
			if h_hp < h_mhp:
				_sit_regen_acc += float(h_mhp) * 0.12 * dt
				var sit_add: int = int(floor(_sit_regen_acc))
				if sit_add > 0:
					_sit_regen_acc -= float(sit_add)
					combat.sim.hero["hp"] = mini(h_mhp, h_hp + sit_add)
			else:
				_sit_regen_acc = 0.0
		else:
			_sit_regen_acc = 0.0
		combat.sim.hero["vista_immune"] = (is_vista_mode or is_title_open or (dungeon_modal_open and combat._active_boss_uid < 0)) and (combat.pvp_mode == 0)
		combat.step_and_sync(dt, sim_mv, cam, audio_mgr != null and audio_mgr.muted)
		# If Hero died while sitting on a wild log or reading an NPC modal, exit sit/modal immediately so Camp revive teleport is NEVER overwritten!
		if not bool(combat.sim.hero.get("alive", true)):
			if is_sitting_bench:
				is_sitting_bench = false
				active_sit_spot = {}
			if is_vista_mode:
				is_vista_mode = false
			if _is_char_modal_open():
				_close_all_overlay_modals()
			if dungeon_modal_open and not bool(active_interact_spot.get("is_pvp_result", false)):
				_set_dungeon_modal(false)
		var pvp_res: Dictionary = combat.poll_pvp_match_result()
		if not pvp_res.is_empty():
			is_vista_mode = false
			if is_sitting_bench:
				is_sitting_bench = false
				active_sit_spot = {}
			if _is_char_modal_open():
				_close_all_overlay_modals()
			var b_won: bool = bool(pvp_res.get("blue_won", false))
			_set_dungeon_modal(true, {
				"is_pvp_result": true,
				"pos": hero_pos, "radius": 999.0,
				"title": "◆ ฝ่ายน้ำเงินคว้าชัยชนะ! ◆" if b_won else "▲ ฝ่ายแดงชนะในรอบนี้ ▲",
				"desc": "สกอร์สุดท้าย: [น้ำเงิน] %d  —  %d [แดง]\nโหมด: PvP %s (แข่งถึง %d แต้ม)\nรางวัลที่ได้รับ: +%d EXP · +%d G" % [
					int(pvp_res["blue_score"]), int(pvp_res["red_score"]),
					str(pvp_res["mode_name"]), combat.get_pvp_win_score(),
					int(pvp_res["exp"]), int(pvp_res["gold"]),
				],
				"action": "» แข่งรอบใหม่",
				"action2": "กลับโหมดผจญภัย",
				"border": Color(0.32, 0.92, 1.00, 0.95) if b_won else Color(1.00, 0.42, 0.34, 0.95),
			})
		if not is_sitting_bench and not dungeon_modal_open:
			hero_pos = combat.sim.hero["pos"] as Vector2
			hero_facing = float(combat.sim.hero.get("visual_facing", combat.sim.hero.get("facing", hero_facing)))
		else:
			combat.sim.hero["pos"] = hero_pos
		_last_sim_hero_pos = hero_pos
	elif wants_move:
		hero_facing = move_v.angle()
		var step_dist: float = HERO_MOVE_SPD * dt
		if is_click_move:
			step_dist = minf(step_dist, hero_pos.distance_to(hero_move_target))
		var nxt: Vector2 = hero_pos + move_v * step_dist
		hero_pos = ChunkData.resolve_walkable_pos(hero_pos, nxt, 0.52)
	var moved_dist: float = hero_pos.distance_to(prev_pos)
	var move_spd_cur: float = moved_dist / maxf(0.0001, dt)
	hero_is_moving = wants_move and (move_spd_cur > 0.45)
	if is_click_move:
		if move_spd_cur < 0.50:
			_click_stall_t += dt
			if _click_stall_t >= 0.24:
				# Cancel unreachable click target cleanly -> ZERO infinite run-in-place or endless footsteps!
				hero_move_target = Vector2(-9999.0, -9999.0)
				_nav_waypoints.clear()
				_pending_talk_npc_id = ""
				_click_stall_t = 0.0
				hero_is_moving = false
		else:
			_click_stall_t = 0.0
	if _auto_chase_uid >= 0 and chase_mv.length_squared() > 0.01:
		if move_spd_cur < 0.45:
			_chase_stall_t += dt
			if _chase_stall_t >= 0.35:
				# Cancel Auto-Chase if blocked by cliff, fence, boulder, or bridge rail (ZERO infinite run-in-place!)
				_auto_chase_uid = -1
				_chase_stall_t = 0.0
				hero_is_moving = false
		else:
			_chase_stall_t = 0.0
	else:
		_chase_stall_t = 0.0

	var hy: float = ChunkData.sample_walkable_y(hero_pos.x, hero_pos.y)
	if is_sitting_bench:
		hy += float(active_sit_spot.get("seat_y_off", 0.35)) - 0.10
	var h3 := Vector3(hero_pos.x, hy, hero_pos.y)
	hero_anchor.position = h3
	hero_anchor.rotation.y = -hero_facing + PI * 0.5
	hero_anchor.scale = Vector3(ENTITY_SCALE, ENTITY_SCALE, ENTITY_SCALE)
	var hero_alive_v: bool = true if (combat == null or combat.sim == null) else bool(combat.sim.hero.get("alive", true))
	if btn_recall_camp != null:
		var want_rec: bool = hero_alive_v and (combat != null and combat.pvp_mode == 0) and (not CombatBridge.CAMP_SAFE_RECT.has_point(hero_pos))
		if btn_recall_camp.visible != want_rec:
			btn_recall_camp.visible = want_rec
			_refresh_mobile_touch_exempt_rects()
	if hero_ring != null:
		hero_ring.visible = hero_alive_v and (not is_sitting_bench)
	if _hero_blob_shadow_nd == null and hero_anchor != null:
		_hero_blob_shadow_nd = hero_anchor.get_node_or_null("HeroBlobShadow3D") as Node3D
	if _hero_blob_shadow_nd != null and is_instance_valid(_hero_blob_shadow_nd):
		var want_sh: bool = hero_alive_v and (not is_sitting_bench)
		if _hero_blob_shadow_nd.visible != want_sh:
			_hero_blob_shadow_nd.visible = want_sh
	if click_marker != null:
		var has_click: bool = (hero_move_target.x > -9000.0) and (not is_sitting_bench) and hero_alive_v
		if click_marker.visible != has_click:
			click_marker.visible = has_click
		if has_click:
			if hero_move_target.distance_squared_to(_last_click_target) > 0.0004:
				_last_click_target = hero_move_target
				_cached_click_y = ChunkData.sample_walkable_y(hero_move_target.x, hero_move_target.y) + 0.08
			click_marker.position = Vector3(hero_move_target.x, _cached_click_y, hero_move_target.y)

	# Finish 3-frame startup GPU shader prewarm for Hero Mech rig & transform pillar (ZERO hitch on first [R] press!)
	if _mech_gpu_prewarm_f > 0:
		_mech_gpu_prewarm_f -= 1
		if _mech_gpu_prewarm_f <= 0:
			if hero_mech_rig.has("root") and is_instance_valid(hero_mech_rig["root"]):
				var mr_fin: Node3D = hero_mech_rig["root"] as Node3D
				mr_fin.scale = Vector3.ONE
				mr_fin.visible = _hero_in_mech_vis
				RigLoader.set_rig_active(hero_mech_rig, _hero_in_mech_vis)
			if hero_transform_pillar != null and is_instance_valid(hero_transform_pillar) and (combat == null or combat.sim == null or float(combat.sim.hero.get("mech_transform_t", 0.0)) <= 0.01):
				hero_transform_pillar.visible = false

	# 1:1 CombatSim 2-Phase Hero / Rune-Mech Rig Swap (waits for MECH_TRANSFORM_SWAP_AT inside 8.5m 3D Light Pillar!)
	var hero_tr_t: float = float(combat.sim.hero.get("mech_transform_t", 0.0)) if (combat != null and combat.sim != null) else 0.0
	var show_mech: bool = (combat != null and combat.sim != null and float(combat.sim.hero.get("mech_active_t", 0.0)) > 0.0 and hero_tr_t <= MechReg.MECH_TRANSFORM_SWAP_AT and not is_sitting_bench)
	if show_mech != _hero_in_mech_vis:
		_hero_in_mech_vis = show_mech
		if hero_rig.has("root"):
			(hero_rig["root"] as Node3D).visible = not show_mech
			RigLoader.set_rig_active(hero_rig, not show_mech)
		if hero_mech_rig.has("root"):
			var mr_sw: Node3D = hero_mech_rig["root"] as Node3D
			mr_sw.scale = Vector3.ONE
			mr_sw.visible = show_mech
			RigLoader.set_rig_active(hero_mech_rig, show_mech)
		if combat != null: combat.refresh_hotbar_icons()
	if _hero_forge_aura != null and is_instance_valid(_hero_forge_aura):
		var show_vault_g: bool = (combat != null and combat.pvp_mode == 0 and _cached_vault_gold_aura)
		_hero_forge_aura.visible = hero_alive_v and (not show_mech) and (show_vault_g or (combat != null and combat.weapon_plus > 0))
		if _hero_forge_aura.visible:
			_hero_forge_aura.rotation.y += dt * 3.2
			_hero_forge_aura.rotation.x = sin(time_acc * 2.4) * 0.35
	var active_rig: Dictionary = hero_mech_rig if show_mech else hero_rig
	if not active_rig.is_empty():
		var h_st: Dictionary = combat.sim.hero if (combat != null and combat.sim != null) else {}
		var h_wid_s: String = str(h_st.get("weapon_id", "steam_rifle"))
		var hook_air: bool = false
		if h_wid_s == "harpoon" and combat != null and combat.sim != null:
			for pr_h in combat.sim.projectiles:
				if str(pr_h.get("kind", "")) == "hook":
					var oref_h = pr_h.get("owner_ref")
					if oref_h is Dictionary and int((oref_h as Dictionary).get("uid", -1)) == 0:
						hook_air = true; break
			if not hook_air:
				for sv_h in combat.sim.skill_vfx:
					if str(sv_h.get("kind", "")) == "chain_pull" and int(sv_h.get("owner_uid", -1)) == 0:
						hook_air = true; break
		_hero_anim_st["weapon_id"] = h_wid_s
		_hero_anim_st["in_mech"] = show_mech
		_hero_anim_st["mech_id"] = str(h_st.get("mech_id", "plasma_trooper"))
		_hero_anim_st["mech_transform_t"] = hero_tr_t
		_hero_anim_st["alive"] = bool(h_st.get("alive", true))
		_hero_anim_st["is_moving"] = hero_is_moving
		_hero_anim_st["is_sitting"] = is_sitting_bench
		_hero_anim_st["weapon_thrown"] = hook_air
		_hero_anim_st["charge_ratio"] = combat.hero_charge_ratio if (combat != null and _charge_slot >= 0) else 0.0
		_hero_anim_st["dash_t"] = float(h_st.get("slide_t", 0.0))
		_hero_anim_st["atk_t"] = float(h_st.get("atk_anim_t", 0.0))
		_hero_anim_st["atk_dur"] = float(h_st.get("atk_anim_dur", 0.40))
		_hero_anim_st["atk_step"] = int(h_st.get("atk_anim_step", 1))
		_hero_anim_st["combo_step"] = int(h_st.get("combo_step", 0))
		_hero_anim_st["skill_t"] = float(h_st.get("skill_anim_t", 0.0))
		_hero_anim_st["skill_dur"] = float(h_st.get("skill_anim_dur", 0.42))
		_hero_anim_st["skill_slot"] = int(h_st.get("last_skill_slot", 0))
		_hero_anim_st["skill_id"] = str(h_st.get("last_skill_id", ""))
		_hero_anim_st["whirlwind_t"] = float(h_st.get("whirlwind_t", 0.0))
		_hero_anim_st["whirlwind_dur"] = float(h_st.get("whirlwind_dur", 0.85))
		_hero_anim_st["boot_anim_t"] = float(h_st.get("boot_anim_t", 0.0))
		_hero_anim_st["boot_anim_kind"] = str(h_st.get("boot_anim_kind", ""))
		_hero_anim_st["chest_anim_t"] = float(h_st.get("chest_anim_t", 0.0))
		_hero_anim_st["chest_id"] = str(h_st.get("chest_id", ""))
		_hero_anim_st["chest_anim_id"] = str(h_st.get("chest_anim_id", ""))
		_hero_anim_st["heal_anim_t"] = float(h_st.get("heal_anim_t", 0.0))
		_hero_anim_st["heal_glow_t"] = float(h_st.get("heal_glow_t", 0.0))
		_hero_anim_st["hurt_t"] = float(h_st.get("hurt_flash", 0.0))
		_hero_anim_st["hit_recoil_t"] = float(h_st.get("hit_recoil_t", 0.0))
		_hero_anim_st["hit_flash_t"] = float(h_st.get("hit_flash_t", 0.0))
		_hero_anim_st["stun_t"] = float(h_st.get("stun_t", 0.0))
		_hero_anim_st["slow_t"] = maxf(float(h_st.get("slow_t", 0.0)), float(h_st.get("heavy_slow_t", 0.0)))
		_hero_anim_st["broken_t"] = maxf(float(h_st.get("broken_t", 0.0)), float(h_st.get("armor_break_t", 0.0)))
		_hero_anim_st["poison_t"] = float(h_st.get("anti_heal_t", 0.0))
		_hero_anim_st["vanish_t"] = float(h_st.get("buff_vanish_t", 0.0))
		_hero_anim_st["speed_boost"] = combat.sim.is_unit_speed_boosted(h_st) if (combat != null and combat.sim != null) else false
		_hero_anim_st["aspd_mult"] = float(h_st.get("aspd_mult", 1.0))
		_hero_anim_st["hitstop_t"] = float(h_st.get("hitstop_t", 0.0))
		RigLoader.animate_unit_rig(active_rig, time_acc, _hero_anim_st)
	_update_hero_3d_vfx_attachments(active_rig, show_mech)
	if mobile_rov != null and mobile_rov.active_mobile_mode and combat != null and combat.sim != null:
		mobile_rov.sync_from_hotbar(combat._last_hotbar_icon_ids, combat.sim)
		mobile_rov.sync_action_labels(combat._last_action_labels)
	# Section 15 Restricted-Camera Culling: animate NPC rigs ONLY when inside AOI & pause distant NPC AnimationPlayers!
	var npc_aoi_r: float = 24.0 if PerfProfile.is_native_mobile() else 36.0
	var npc_aoi_r2: float = npc_aoi_r * npc_aoi_r
	var npc_pvp_hide: bool = (combat != null and combat.pvp_mode > 0)
	for n in npcs:
		var nrig: Dictionary = n["rig"] as Dictionary
		var in_npc_vis: bool = (not npc_pvp_hide) and (hero_pos.distance_squared_to(n["pos"] as Vector2) <= npc_aoi_r2)
		if not nrig.is_empty():
			RigLoader.set_rig_active(nrig, in_npc_vis)
			if in_npc_vis:
				RigLoader.animate_unit_rig(nrig, time_acc + 1.3, _NPC_IDLE_ANIM_ST)
	if audio_mgr != null:
		audio_mgr.update_environment(hero_pos, hero_is_moving and (not _hero_in_mech_vis), rain_wetness, dt, _night_blend)
	if combat != null and combat.combat_audio != null and (audio_mgr == null or not audio_mgr.muted) and _hero_in_mech_vis:
		combat.combat_audio.tick_footstep(dt, hero_is_moving, true, "stone", str(combat.sim.hero.get("mech_id", "plasma_trooper")))

	if not _bg_prewarm_glbs.is_empty():
		var next_glb: String = _bg_prewarm_glbs.pop_front()
		if not next_glb.is_empty():
			RigLoader.load_gltf_packed(next_glb)
	# Feed live hero position into Reflective Puddles, Bay Water & Part 2 Crystal Stream ONLY when hero moves!
	if h3.distance_squared_to(_last_shader_hero_pos) > 0.0001:
		_last_shader_hero_pos = h3
		if terrain_mat != null:
			terrain_mat.set_shader_parameter("u_hero_pos", h3)
		if water_mat != null:
			water_mat.set_shader_parameter("u_hero_pos", h3)
		if stream_pack.has("stream_mat"):
			(stream_pack["stream_mat"] as ShaderMaterial).set_shader_parameter("u_hero_pos", h3)
	if cavern_pack.has("light"):
		var cl := cavern_pack["light"] as OmniLight3D
		if cl.visible:
			cl.light_energy = lerpf(1.75, 2.85, maxf(rain_wetness, _night_blend)) * (0.94 + 0.06 * sin(time_acc * 8.4))
	if pier_node != null and pier_node.visible and pier_node.has_meta("boat_node"):
		var b_nd := pier_node.get_meta("boat_node") as Node3D
		var by0: float = float(b_nd.get_meta("base_y", ChunkData.WATER_LEVEL_Y + 0.08))
		b_nd.position.y = by0 + sin(time_acc * 1.65) * 0.032
		b_nd.rotation_degrees.x = sin(time_acc * 1.35 + 0.7) * 1.45
		b_nd.rotation_degrees.z = cos(time_acc * 1.15) * 1.10
	if camp_node != null and camp_node.visible and camp_node.has_meta("fire_light"):
		var fl_l := camp_node.get_meta("fire_light") as OmniLight3D
		if fl_l.visible:
			var base_e: float = lerpf(1.45, 2.35, maxf(rain_wetness, _night_blend))
			var flick: float = 1.0 + sin(time_acc * 9.3) * 0.085 + sin(time_acc * 16.1 + 1.2) * 0.045
			fl_l.light_energy = base_e * flick
	if rift_pack.has("light"):
		var rl := rift_pack["light"] as OmniLight3D
		if rl.visible:
			var r_pulse: float = 1.0 + sin(time_acc * 2.8) * 0.12 + sin(time_acc * 6.4) * 0.04
			rl.light_energy = lerpf(2.0, 3.1, maxf(rain_wetness, _night_blend)) * r_pulse
	if rift_pack.has("sky_light"):
		var sl := rift_pack["sky_light"] as OmniLight3D
		if sl.visible:
			sl.light_energy = lerpf(1.65, 2.55, maxf(rain_wetness, _night_blend)) * (0.94 + 0.06 * sin(time_acc * 2.1))

	# Seamless Dynamic Zone, [T] Time-of-Day & [R] Rain Color-Science Lighting Lerp (dirty-checked -> 0 RenderingServer churn when settled!)
	var want_sunset: float = 1.0 if time_mode == 1 else 0.0
	var want_night: float = 1.0 if time_mode == 2 else 0.0
	_sunset_blend = want_sunset if absf(_sunset_blend - want_sunset) < 0.001 else lerpf(_sunset_blend, want_sunset, minf(1.0, dt * 3.5))
	_night_blend = want_night if absf(_night_blend - want_night) < 0.001 else lerpf(_night_blend, want_night, minf(1.0, dt * 3.5))
	var dj: float = ChunkData.dark_jungle_factor(hero_pos.x, hero_pos.y)
	var env_sig := Vector4(_sunset_blend, _night_blend, rain_wetness, dj)
	if (not _env_settled) or (not env_sig.is_equal_approx(_last_env_sig)):
		_last_env_sig = env_sig
		var day_e: float = lerpf(0.94, 0.74, dj)
		var tod_e: float = lerpf(lerpf(day_e, 0.84, _sunset_blend), 0.48, _night_blend)
		var target_sun_e: float = lerpf(tod_e, maxf(0.42, minf(tod_e, 0.48)), rain_wetness)
		var day_c := Color(1.00, 0.93, 0.80)
		var sun_c := day_c.lerp(Color(1.00, 0.72, 0.48), _sunset_blend).lerp(Color(0.58, 0.74, 1.00), _night_blend)
		var target_sun_c: Color = sun_c.lerp(Color(0.68, 0.78, 0.90), rain_wetness * (1.0 - _night_blend * 0.5))
		var amb_base: Color = Color(0.38, 0.58, 0.74).lerp(Color(0.32, 0.54, 0.66), dj)
		var amb_tod: Color = amb_base.lerp(Color(0.46, 0.44, 0.64), _sunset_blend).lerp(Color(0.20, 0.30, 0.50), _night_blend)
		var target_amb_c: Color = amb_tod.lerp(Color(0.34, 0.46, 0.58), rain_wetness * (1.0 - _night_blend * 0.5))
		var target_amb_e: float = lerpf(lerpf(0.44, 0.42, _sunset_blend), 0.30, _night_blend)
		target_amb_e = lerpf(target_amb_e, 0.38, rain_wetness * (1.0 - _night_blend * 0.6))
		var bg_tod: Color = Color(0.14, 0.24, 0.28).lerp(Color(0.26, 0.18, 0.24), _sunset_blend).lerp(Color(0.05, 0.09, 0.18), _night_blend)
		var fog_tod: Color = Color(0.56, 0.72, 0.78).lerp(Color(0.84, 0.56, 0.46), _sunset_blend).lerp(Color(0.14, 0.22, 0.42), _night_blend)
		fog_tod = fog_tod.lerp(Color(0.44, 0.54, 0.62), rain_wetness * (1.0 - _night_blend * 0.5))
		var target_sat: float = lerpf(lerpf(0.96, 0.86, _sunset_blend), 0.88, _night_blend)
		target_sat = lerpf(target_sat, 0.82, rain_wetness)
		var target_rx: float = lerpf(-34.0, -22.0, _sunset_blend)
		var target_fog_d: float = lerpf(0.16, 0.28, rain_wetness)
		var lr4: float = minf(1.0, dt * 4.0)
		sun_light.light_energy = lerpf(sun_light.light_energy, target_sun_e, lr4)
		sun_light.light_color = sun_light.light_color.lerp(target_sun_c, lr4)
		sun_light.rotation_degrees.x = lerpf(sun_light.rotation_degrees.x, target_rx, minf(1.0, dt * 3.5))
		env_res.ambient_light_color = env_res.ambient_light_color.lerp(target_amb_c, lr4)
		env_res.ambient_light_energy = lerpf(env_res.ambient_light_energy, target_amb_e, lr4)
		env_res.background_color = env_res.background_color.lerp(bg_tod, lr4)
		env_res.fog_light_color = env_res.fog_light_color.lerp(fog_tod, lr4)
		env_res.fog_density = lerpf(env_res.fog_density, target_fog_d, minf(1.0, dt * 3.0))
		env_res.adjustment_saturation = lerpf(env_res.adjustment_saturation, target_sat, lr4)
		var c_ok_sun: bool = absf(sun_light.light_color.r - target_sun_c.r) + absf(sun_light.light_color.g - target_sun_c.g) + absf(sun_light.light_color.b - target_sun_c.b) < 0.006
		var c_ok_amb: bool = absf(env_res.ambient_light_color.r - target_amb_c.r) + absf(env_res.ambient_light_color.g - target_amb_c.g) + absf(env_res.ambient_light_color.b - target_amb_c.b) < 0.006
		var c_ok_bg: bool = absf(env_res.background_color.r - bg_tod.r) + absf(env_res.background_color.g - bg_tod.g) + absf(env_res.background_color.b - bg_tod.b) < 0.006
		var c_ok_fog: bool = absf(env_res.fog_light_color.r - fog_tod.r) + absf(env_res.fog_light_color.g - fog_tod.g) + absf(env_res.fog_light_color.b - fog_tod.b) < 0.006
		_env_settled = (c_ok_sun and c_ok_amb and c_ok_bg and c_ok_fog and absf(env_res.adjustment_saturation - target_sat) < 0.004 and absf(sun_light.light_energy - target_sun_e) < 0.002 and absf(sun_light.rotation_degrees.x - target_rx) < 0.02 and absf(env_res.ambient_light_energy - target_amb_e) < 0.002 and absf(env_res.fog_density - target_fog_d) < 0.002 and absf(_sunset_blend - want_sunset) < 0.001 and absf(_night_blend - want_night) < 0.001)
		if _env_settled:
			sun_light.light_energy = target_sun_e; sun_light.light_color = target_sun_c; sun_light.rotation_degrees.x = target_rx
			env_res.ambient_light_color = target_amb_c; env_res.ambient_light_energy = target_amb_e
			env_res.background_color = bg_tod; env_res.fog_light_color = fog_tod; env_res.fog_density = target_fog_d; env_res.adjustment_saturation = target_sat

	# Smooth Framerate-Independent Isometric Camera Follow + Scenic Title Pan + Narrow 5:4/4:3 Horizontal FOV Compensation!
	if is_title_open:
		_title_cam_phase += dt * 0.24
		var t_focus := Vector3(
			lerpf(-3.2, 8.6, 0.5 + 0.5 * sin(_title_cam_phase)),
			0.9,
			lerpf(7.8, -1.6, 0.5 + 0.5 * cos(_title_cam_phase * 0.80))
		)
		cam_pivot.position = cam_pivot.position.lerp(t_focus, 1.0 - exp(-2.2 * dt))
		cam.size = lerpf(cam.size, 11.4, 1.0 - exp(-2.4 * dt))
	elif is_vista_mode:
		vista_phase += dt * 0.38
		var v_focus := Vector3(
			lerpf(42.0, 56.0, 0.5 + 0.5 * sin(vista_phase)),
			1.6,
			lerpf(-10.5, 4.5, 0.5 + 0.5 * cos(vista_phase * 0.85))
		)
		cam_pivot.position = cam_pivot.position.lerp(v_focus, 1.0 - exp(-2.8 * dt))
		cam.size = lerpf(cam.size, 18.8, 1.0 - exp(-3.0 * dt))
	else:
		cam_pivot.position = cam_pivot.position.lerp(h3, 1.0 - exp(-11.0 * dt))
		# Authentic PvP Smooth sin^2 Bell-Curve Zoom Punch (zp_amp is negative -> punches IN cleanly on crits/kills!)
		var zoom_punch: float = 0.0
		if not reduce_motion and combat != null and combat.sim != null:
			var zp_t: float = float(combat.sim.cam_zoom_pulse_t)
			if zp_t > 0.01:
				var zp_dur: float = maxf(0.05, float(combat.sim.cam_zoom_pulse_dur))
				var zp_u: float = clampf(1.0 - (zp_t / zp_dur), 0.0, 1.0)
				var zp_amp: float = float(combat.sim.cam_zoom_pulse_amp)
				zoom_punch = sin(zp_u * PI) * sin(zp_u * PI) * zp_amp
		var alt_zoom_boost: float = clampf((hy - 1.2) / 7.8, 0.0, 1.0) * 0.65
		var vp_sz_c: Vector2 = get_viewport().get_visible_rect().size if get_viewport() != null else Vector2(1280.0, 720.0)
		var vp_ar: float = vp_sz_c.x / maxf(1.0, vp_sz_c.y)
		var ar_boost: float = clampf(1.62 / maxf(1.0, vp_ar), 1.0, 1.48 if vp_ar < 1.25 else 1.32)
		# Fair PvP Ultrawide FOV cap: keeps 16:9 & 20:9 untouched while capping 32:9 floor at 0.80 so vertical view never crushes!
		var in_pvp_cam: bool = (combat != null and combat.pvp_mode > 0)
		var uw_pvp_cap: float = clampf(2.18 / maxf(1.0, vp_ar), 0.80, 1.0) if in_pvp_cam else 1.0
		var mech_zoom_boost: float = 0.45 if (combat != null and combat.sim != null and float(combat.sim.hero.get("mech_active_t", 0.0)) > 0.0) else 0.0
		var base_cam_sz: float = minf(target_zoom + alt_zoom_boost + mech_zoom_boost, 8.65)
		var goal_cam_sz: float = base_cam_sz * ar_boost * uw_pvp_cap + zoom_punch
		cam.size = lerpf(cam.size, goal_cam_sz, 1.0 - exp(-9.5 * dt))
	if rain_node != null and rain_node.visible:
		rain_node.position = Vector3(cam_pivot.position.x, cam_pivot.position.y, cam_pivot.position.z)
	_sync_rain_visuals(false)

	# Fixed-Rate 30Hz X-Ray Silhouette Tree Scanner, GLES3 8-OmniLight Culler & Minimap Redraw (identical at 15Hz & 360Hz!)
	_frame_tick += 1
	_slow_poll_t += dt
	var do_slow_poll: bool = (_slow_poll_t >= 0.033)
	if do_slow_poll:
		var poll_dt: float = _slow_poll_t
		_slow_poll_t = 0.0
		_update_hero_xray_occlusion(h3, poll_dt)
		_update_nearest_omni_lights(Vector2(cam_pivot.position.x, cam_pivot.position.z))
	_npc_lbl_t += dt
	var do_npc_tick: bool = (_npc_lbl_t >= 0.10)
	if do_npc_tick:
		_npc_lbl_t = 0.0
		if combat != null:
			_cached_vault_gold_aura = bool(combat.get_vault_milestone_bonuses().get("gold_aura", false))

	# Update Location HUD & PvP NPC visibility only when mode/zone changes (zero per-frame label churn!)
	if combat != null and combat.pvp_mode != _last_pvp_mode:
		_last_pvp_mode = combat.pvp_mode
		var show_npcs_now: bool = (combat.pvp_mode == 0)
		for n_vis in npcs:
			var n_anc: Node3D = n_vis.get("anchor") as Node3D
			if n_anc != null and is_instance_valid(n_anc):
				n_anc.visible = show_npcs_now
		if npc_label_overlay != null:
			npc_label_overlay.queue_redraw()
		_sync_hud_buttons()
	if combat != null and combat.get_free_ro_points() != _last_free_ro_pts:
		_sync_hud_buttons()
	var in_pvp_z: bool = (combat != null and combat.pvp_mode > 0)
	if hero_pos.distance_squared_to(_last_zone_hero_pos) >= 0.04 or _last_zone_id.is_empty() or _last_zone_id.ends_with("_1") != in_pvp_z:
		_last_zone_hero_pos = hero_pos
		var z: Dictionary = ChunkData.get_zone_at(hero_pos.x, hero_pos.y)
		var zid: String = "%s_%d" % [str(z.get("id", "")), 1 if in_pvp_z else 0]
		if zid != _last_zone_id:
			_last_zone_id = zid
			if in_pvp_z and bool(z.get("is_safe", false)):
				lbl_zone_name.text = "%s · โหมด PvP" % str(z.get("name_th", "แคมป์ท่าเรือมรกต"))
				lbl_zone_sub.text = "สนามต่อสู้เปิด · ไม่มีเขตปลอดภัยระหว่างแข่ง PvP"
			else:
				lbl_zone_name.text = str(z.get("name_th", "หุบเขามรกต"))
				lbl_zone_sub.text = str(z.get("sub_th", ""))
	var prompt_sig: int = (1 if dungeon_modal_open else 0) | (2 if _is_char_modal_open() else 0) | (4 if is_title_open else 0) | (8 if (combat != null and combat._mob_weapon_open) else 0) | (16 if is_vista_mode else 0) | (32 if is_sitting_bench else 0)
	if btn_sit_prompt != null and (do_npc_tick or prompt_sig != _last_prompt_state_sig):
		_last_prompt_state_sig = prompt_sig
		if dungeon_modal_open and not active_interact_spot.is_empty():
			var act_r: float = float(active_interact_spot.get("radius", 2.4)) + 0.8
			if hero_pos.distance_to(active_interact_spot["pos"] as Vector2) > act_r:
				_set_dungeon_modal(false)
		if dungeon_modal_open or _is_char_modal_open() or is_title_open or (combat != null and combat._mob_weapon_open):
			if btn_sit_prompt.visible:
				btn_sit_prompt.visible = false
		elif is_vista_mode:
			if not btn_sit_prompt.visible:
				btn_sit_prompt.visible = true
			var v_txt: String = "◊ แตะที่นี่เพื่อกลับจากโหมดชมวิว" if touch_ui_mode else "◊ กำลังชมวิวหุบเขามรกต · กด [F] / ESC หรือเดินเพื่อกลับ"
			if btn_sit_prompt.text != v_txt:
				btn_sit_prompt.text = v_txt
		elif is_sitting_bench:
			if not btn_sit_prompt.visible:
				btn_sit_prompt.visible = true
			var sp_s: String = str(active_sit_spot.get("sitting_prompt", "กำลังนั่งพัก (ฟื้นเลือด +12%/วิ)"))
			var sit_txt: String = "+ กำลังพักฟื้นเลือด · แตะเพื่อลุก" if touch_ui_mode else sp_s.replace("[E]", "[F]") + " · ฟื้นเลือด!"
			if btn_sit_prompt.text != sit_txt:
				btn_sit_prompt.text = sit_txt
		else:
			var ctx_p: Dictionary = _choose_best_context_action()
			var hide_portal_now: bool = (not ctx_p.is_empty()) and (combat != null and (combat._active_boss_uid >= 0 or combat.gauntlet_active)) and (not str((ctx_p["spot"] as Dictionary).get("portal_kind", "")).is_empty())
			if not ctx_p.is_empty() and not hide_portal_now:
				if not btn_sit_prompt.visible:
					btn_sit_prompt.visible = true
				var sp_c: Dictionary = ctx_p["spot"] as Dictionary
				var raw_p: String = str(sp_c.get("prompt", "[F] สำรวจ"))
				var qm_sp: String = combat.get_npc_quest_marker(str(sp_c.get("npc_id", ""))) if (combat != null and not str(sp_c.get("npc_id", "")).is_empty()) else ""
				var q_pref: String = "[! รับเควส] " if qm_sp == "!" else ("[? ส่งเควส] " if qm_sp == "?" else "")
				var ctx_txt: String = ("» แตะ: " + q_pref + raw_p.replace("[E] ", "").replace("[F] ", "")) if touch_ui_mode else (raw_p.replace("[E]", "[F]") + (" [! รับเควส]" if qm_sp == "!" else (" [? ส่งเควส]" if qm_sp == "?" else "")))
				if btn_sit_prompt.text != ctx_txt:
					btn_sit_prompt.text = ctx_txt
			elif btn_sit_prompt.visible:
				btn_sit_prompt.visible = false
	if npc_label_overlay != null and (combat == null or combat.pvp_mode == 0) and (hero_is_moving or is_vista_mode or do_npc_tick):
		npc_label_overlay.queue_redraw()
	if minimap_ctrl != null and (do_npc_tick or (not PerfProfile.is_native_mobile() and do_slow_poll)):
		minimap_ctrl.queue_redraw()
	if show_monster_zones and (hero_is_moving or is_vista_mode or do_npc_tick):
		zone_overlay.queue_redraw()


func _sync_rain_visuals(force: bool = false) -> void:
	# Smooth-lerped Mood Weights + dirty check (eliminates ~55 redundant shader uniform pushes/frame when settled!)
	var sunset_eff: float = _sunset_blend
	var night_eff: float = _night_blend
	var sig := Vector3(sunset_eff, night_eff, rain_wetness)
	if not force and sig.distance_squared_to(_last_sync_sig) < 0.000004:
		return
	_last_sync_sig = sig
	BiomeKit.sync_time_weather_materials(sunset_eff, night_eff, rain_wetness)
	if terrain_mat != null:
		terrain_mat.set_shader_parameter("u_rain_amount", rain_wetness)
		terrain_mat.set_shader_parameter("u_sunset_amount", sunset_eff)
		terrain_mat.set_shader_parameter("u_night_amount", night_eff)
	if water_mat != null:
		water_mat.set_shader_parameter("u_rain_amount", rain_wetness)
		water_mat.set_shader_parameter("u_sunset_amount", sunset_eff)
		water_mat.set_shader_parameter("u_night_amount", night_eff)
	if stream_pack.has("stream_mat"):
		var sm_s := stream_pack["stream_mat"] as ShaderMaterial
		sm_s.set_shader_parameter("u_rain_amount", rain_wetness)
		sm_s.set_shader_parameter("u_sunset_amount", sunset_eff)
		sm_s.set_shader_parameter("u_night_amount", night_eff)
	if stream_pack.has("wf_mat"):
		var sm_w := stream_pack["wf_mat"] as ShaderMaterial
		sm_w.set_shader_parameter("u_rain_amount", rain_wetness)
		sm_w.set_shader_parameter("u_sunset_amount", sunset_eff)
		sm_w.set_shader_parameter("u_night_amount", night_eff)
	if stream_pack.has("foam_mat"):
		var sm_f := stream_pack["foam_mat"] as ShaderMaterial
		sm_f.set_shader_parameter("u_rain_amount", rain_wetness)
		sm_f.set_shader_parameter("u_sunset_amount", sunset_eff)
		sm_f.set_shader_parameter("u_night_amount", night_eff)
	if stream_pack.has("spray_mat"):
		var sm_sp := stream_pack["spray_mat"] as ShaderMaterial
		sm_sp.set_shader_parameter("u_sunset_amount", sunset_eff)
		sm_sp.set_shader_parameter("u_night_amount", night_eff)
	if stream_pack.has("mist_mat"):
		var sm_m := stream_pack["mist_mat"] as ShaderMaterial
		sm_m.set_shader_parameter("u_sunset_amount", sunset_eff)
		sm_m.set_shader_parameter("u_night_amount", night_eff)
	if stream_pack.has("rainbow_mat"):
		var rb_a: float = clampf((1.0 - rain_wetness * 1.4) * (1.0 - night_eff * 1.5) * (1.0 - sunset_eff * 0.55), 0.0, 1.0)
		(stream_pack["rainbow_mat"] as ShaderMaterial).set_shader_parameter("u_rb_alpha", rb_a)
	if alt_mist_pack.has("mist_mat"):
		var am_m := alt_mist_pack["mist_mat"] as ShaderMaterial
		am_m.set_shader_parameter("u_night_amount", night_eff)
		am_m.set_shader_parameter("u_sunset_amount", sunset_eff)
	if alt_mist_pack.has("leaves_mat"):
		var am_l := alt_mist_pack["leaves_mat"] as ShaderMaterial
		am_l.set_shader_parameter("u_night_amount", night_eff)
		am_l.set_shader_parameter("u_sunset_amount", sunset_eff)
	for lp_pack in [bridge_pack, gate_pack, stairs_pack, sky_deck_pack, p1_arenas_pack]:
		if lp_pack.has("lights"):
			for bl in lp_pack["lights"]:
				(bl as OmniLight3D).light_energy = lerpf(1.45, 2.75, maxf(rain_wetness, maxf(night_eff, sunset_eff * 0.55)))
	var hide_day_fauna: bool = (rain_wetness >= 0.35) or (night_eff >= 0.55)
	if wildlife_pack.has("butterflies"):
		(wildlife_pack["butterflies"] as MultiMeshInstance3D).visible = not hide_day_fauna
	if wildlife_pack.has("birds"):
		(wildlife_pack["birds"] as MultiMeshInstance3D).visible = not hide_day_fauna
	if atmo_pack.has("pollen_petals"):
		(atmo_pack["pollen_petals"] as MultiMeshInstance3D).visible = not hide_day_fauna
	if atmo_pack.has("sunbeams") and atmo_pack.has("sunbeams_mat"):
		var s_a: float = clampf(1.0 - rain_wetness * 1.25, 0.0, 1.0) * clampf(1.0 - night_eff * 1.35, 0.0, 1.0) * lerpf(1.0, 0.72, sunset_eff)
		(atmo_pack["sunbeams"] as MultiMeshInstance3D).visible = (s_a > 0.02)
		(atmo_pack["sunbeams_mat"] as ShaderMaterial).set_shader_parameter("u_sun_alpha", s_a)
	if rift_pack.has("pillar_mat"):
		(rift_pack["pillar_mat"] as ShaderMaterial).set_shader_parameter("u_rain_boost", maxf(rain_wetness, night_eff * 0.9))
	if rain_node != null:
		rain_node.visible = (rain_wetness > 0.05)
		var rm: ShaderMaterial = rain_node.material_override as ShaderMaterial
		if rm != null:
			rm.set_shader_parameter("u_rain_alpha", rain_wetness)
	# Campfire flames & smoke react to Rain (DO NOT overwrite fl_l.light_energy so live flicker stays silky smooth!)
	if camp_node != null:
		if camp_node.has_meta("fire_flames"):
			var f_sc: Vector3 = Vector3(1.0, 1.0, 1.0).lerp(Vector3(0.76, 0.50, 0.76), rain_wetness)
			for fl in camp_node.get_meta("fire_flames"):
				(fl as Node3D).scale = f_sc
		if camp_node.has_meta("fire_smoke"):
			var sm_n := camp_node.get_meta("fire_smoke") as Node3D
			sm_n.scale = Vector3(1.0, 1.0, 1.0).lerp(Vector3(1.30, 1.35, 1.0), rain_wetness)
	if pier_node != null and pier_node.has_meta("lantern_lights"):
		for ll in pier_node.get_meta("lantern_lights"):
			(ll as OmniLight3D).light_energy = lerpf(1.65, 2.95, maxf(rain_wetness, maxf(night_eff, sunset_eff * 0.55)))
