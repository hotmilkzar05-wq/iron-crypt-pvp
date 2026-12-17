extends Node3D
## IRON CRYPT — Standalone Native 3D PvP / GvG Arena (PC / Android / iOS Ready!)
## - 100% Real 3D Rigged Heroes, 3D Rune-Mechs, 3D Weapons & Real 3D Castle Battlefield (ZERO 2.5D Sprites, ZERO Town Hub, ZERO Day-Night overhead!)
## - 100% Gameplay & Balance Parity: Equalized Lv.20 / +0, Passive Chests (Clean 6-Button Type-B Layout on BOTH Mobile & PC!),
##   0ms Client Hit/CC/Hook Prediction, 0.55s Bot Telegraphs, Perfect Dodge, Kill Streaks & Online 10v10 Render Server!

const CombatSimScript := preload("res://scripts/sim/combat_sim.gd")
const EquipReg := preload("res://scripts/data/equipment_registry.gd")
const MasteryData := preload("res://scripts/data/equipment_mastery_data.gd")
const SharedProfile := preload("res://scripts/data/shared_hero_profile.gd")
const MechReg := preload("res://scripts/data/mech_registry.gd")
const OnlineWsScript := preload("res://scripts/net/online_ws_session.gd")
const GvgArenaBuilder := preload("res://scripts/view_3d/gvg_arena_builder.gd")
const GvgClassHud := preload("res://scripts/ui/gvg_class_hud.gd")
const RigLoader := preload("res://scripts/systems/gothic_rig_loader.gd")
const ShaderBank := preload("res://scripts/systems/gothic_shader_bank.gd")
const AnimeSkillVfx3DScript := preload("res://scripts/view_3d/anime_skill_vfx_3d.gd")
const OverlayDraw := preload("res://scripts/view_3d/gothic_combat_overlay.gd")
const AudioMgrScript := preload("res://scripts/audio/gothic_audio_manager.gd")
const SkillIcons := preload("res://scripts/ui/skill_icon_atlas.gd")
const MobileRovScript := preload("res://scripts/ui/mobile_rov_controls.gd")
const LobbyUI := preload("res://scripts/ui/playtest_lobby_ui.gd")
const SettingsUI := preload("res://scripts/ui/playtest_settings_modal.gd")
const Gfx5Tier := preload("res://scripts/systems/graphics_5tier_manager.gd")
const WorldPerfProfile := preload("res://scripts/world_explore/world_perf_profile.gd")
const GfxModalScript := preload("res://scripts/ui/graphics_settings_modal.gd")

const PROD_RENDER_WS_URL: String = "wss://iron-crypt-pvp.onrender.com/ws"
const SIM_OFFSET := Vector2(52.0, 52.0)
const ENTITY_SCALE_3D: float = 0.45 # EXACT 1:1 with main game (iron_crypt_main.gd ENTITY_SCALE_3D)
const PVP_MOVE_SPD_MULT: float = 1.00 # EXACT 1:1 with main game PvP (AGI/Style give ZERO move speed in PvP)
const CAM_PITCH_DEG: float = -30.0
const CAM_YAW_DEG: float = 45.0
const CAM_ZOOM_MIN: float = 5.20
const CAM_ZOOM_MAX: float = 8.20
const CAM_ZOOM_SPEC_MAX: float = 19.50
const CAM_ZOOM_PC_DEF: float = 7.00
const CAM_ZOOM_MOB_DEF: float = 6.40
const CHARGE_MAX_SEC: float = 1.30
const DASH_CHARGE_MAX_SEC: float = 0.65
const CHARGE_HOLD_MAX_SEC: float = 2.80
const PC_CTRL_CFG := "user://pvp3d_pc_controls.cfg"

const WEAPON_TO_HERO_ARCH: Dictionary = {
	"cutlass":      "barbarian",
	"brass_hammer": "knight",
	"harpoon":      "rogue",
	"steam_rifle":  "marksman",
	"tide_staff":   "mage",
}

# Properties read by GothicCombatOverlay.draw_all(ci, self)
var sim: CombatSim
var online_ws: OnlineWsSession
var cam: Camera3D
var mobile_rov: MobileRovControls
var time_acc: float = 0.0
var aiming_slot: int = -1
var gm_mode: bool = false
var _web_pvp_mode: bool = true
var warp_portals: Array[Dictionary] = []
var ground_click_markers: Array[Dictionary] = []
var auto_lock_enabled: bool = true
var _lock_was_auto: bool = false

# World & 3D Rig Nodes
var world_root: Node3D
var entities_root: Node3D
var cam_pivot: Node3D
var world_env: WorldEnvironment
var sun_light: DirectionalLight3D
var hero_anchor: Node3D
var hero_human_pack: Dictionary = {}
var hero_mech_pack: Dictionary = {}
var _hero_team_ring: MeshInstance3D
var _aura_charge_mi: MeshInstance3D
var _aura_charge_mat: ShaderMaterial
var hero_aim_3d: Node3D
var _aim_cone_mi: MeshInstance3D
var _aim_cone_mat: ShaderMaterial
var _aim_line_mi: MeshInstance3D
var _aim_line_mat: ShaderMaterial
var _aim_circle_mi: MeshInstance3D
var _aim_circle_mat: ShaderMaterial
var _aim_range_mi: MeshInstance3D
var _aim_range_mat: ShaderMaterial
var _blob_shadow_mesh: QuadMesh
var _blob_shadow_mat: ShaderMaterial
var hero_buff_auras_3d: Node3D
var _aura_floor_mi: MeshInstance3D
var _aura_floor_mat: ShaderMaterial
var _aura_wisp_mi: MeshInstance3D
var _aura_wisp_mat: ShaderMaterial
var _aura_mech_mi: MeshInstance3D
var _aura_mech_mat: ShaderMaterial
var _paladin_shields_3d: Node3D
var _boot_speed_lines_3d: Node3D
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
var hero_transform_pillar: MeshInstance3D
var _transform_pillar_mat: StandardMaterial3D
var _atk_range_ring_mi: MeshInstance3D
var _atk_range_ring_mat: ShaderMaterial
var _hero_xray_mat: ShaderMaterial
var _hero_xray_alpha: float = 0.0
var _arena_occluder_aabbs: Array[AABB] = []
var pet_node_3d: Node3D
var _hero_pkey: String = ""
var hero_orbit_buffs_3d: Node3D
var _orbit_buff_slots: Array[Dictionary] = []
var _last_remote_ping_ms: int = 0
var _sh_aura_floor_shared: Shader
var _sh_aura_wisp_shared: Shader
var _sh_wind_shared: Shader

var _gvg_arena_pack: Dictionary = {}
var _gvg_flag_refs: Dictionary = {}
var _prev_hero_bush_idx: int = -1
var _bush_rustle_t: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _gvg_hud_refs: Dictionary = {}
var _kill_banner_refs: Dictionary = {}
var _lobby_refs: Dictionary = {}
var _settings_refs: Dictionary = {}
var _pc_keys_modal: Control = null
var _remote_player_nodes: Dictionary = {} # pid -> {anchor, team_ring, team_ring_kind, human_pack, mech_pack, hkey, mkey}
var _remote_prev_alive: Dictionary = {}
var _remote_dying: Dictionary = {} # pid -> {pos, vel, facing, life, max_life} — dramatic knockback fall & dissolve 1:1 with main game monsters!
var _chase_attack_pid: int = 0 # Active click-to-attack chase target in hybrid / moba PC schemes!

# Audio & 3D VFX
var audio_mgr: GothicAudioManager
var skill_vfx_3d: AnimeSkillVfx3D

# UI & HUD (Type-B Clean 6-Button Layout: 5 Slots + Mech [R]!)
var ui_layer: CanvasLayer
var overlay_ctrl: Control
var _hud_root: Control
var _tl_box: Panel
var _tr_bar: HBoxContainer
var _bot_pc_bar: Control
var _hud_net_acc: float = 0.0
var _xray_acc: float = 0.0
var _buff_acc: float = 0.0
var _focus_muted_audio: bool = false
var _was_online_toast_shown: bool = false
var _prev_spec_hud_on: bool = false
var _ws_wait_overlay: PanelContainer = null
var _ws_wait_lbl: Label = null
var _ws_wait_sec: float = 0.0
var _spec_exit_btn: Button = null
var _prof_lv: int = 1
var _prof_wplus: int = 0
var _prof_aplus: int = 0
var _prof_gear_mastery: Dictionary = {}
var _prof_ro_stats: Dictionary = {}
var _lbl_online_hud: Label
var _btn_team: Button
var _btn_mute: Button
var _btn_lobby_mute: Button
var _tr_menu_btn: Button
var _tr_menu_drawer: PanelContainer
var _tr_menu_open: bool = false
var _lbl_toast: Label
var _buff_strip_vbox: BoxContainer
var _buff_strip_slots: Array[Dictionary] = []
var _hero_anim_st: Dictionary = {}
var _rem_anim_st: Dictionary = {}
var _last_arena_xray_attached: int = -1
static var _rem_fx_floor_mesh: PlaneMesh = null
static var _rem_fx_wisp_mesh: CylinderMesh = null
static var _rem_fx_plate_mesh: BoxMesh = null
static var _rem_fx_gem_mesh: BoxMesh = null
static var _rem_fx_plate_mat: StandardMaterial3D = null
static var _rem_fx_gem_mat: StandardMaterial3D = null
static var _rem_fx_wind_mesh: PlaneMesh = null
static var _rem_fx_wind_mat_l: ShaderMaterial = null
static var _rem_fx_wind_mat_r: ShaderMaterial = null
static var _rem_fx_pillar_mesh: CylinderMesh = null
var _toast_t: float = 0.0
var _hp_fill: ColorRect
var _sh_fill: ColorRect
var _lbl_hp: Label
var _mech_fill: ColorRect
var _btn_mech_r: Button
var _pc_mech_btn: Button
var _pc_mech_icon: TextureRect
var _pc_mech_cd_rect: ColorRect
var _pc_mech_cd_lbl: Label
var _pc_mech_name_lbl: Label
var _pc_mech_flash_rect: ColorRect
var _slot_btns: Array[Button] = []
var _slot_cd_rects: Array[ColorRect] = []
var _slot_cd_lbls: Array[Label] = []
var _slot_icons: Array[TextureRect] = []
var _slot_keys: Array[Label] = []
var _slot_names: Array[Label] = []
var _slot_flash_rects: Array[ColorRect] = []
var _slot_prev_cd: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var _slot_ready_flash: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var _hotbar_icon_ids: Array[String] = ["na_cutlass", "cutlass_q", "cutlass_e", "chest_lifesteal", "boot_dash", "potion_heal"]

# State
var is_mobile_device: bool = false
var pc_scheme: String = "hybrid" # "hybrid" | "action" | "moba"
var settings_state: Dictionary = {}
var loadout: Dictionary = {
	"weapon": "cutlass", "head": "ghost_hood", "chest": "pirate_coat", "boots": "captain_boots", "pet": "clockwork_parrot"
}
var in_lobby: bool = true
var target_zoom: float = CAM_ZOOM_PC_DEF
var _cam_base_pos: Vector3 = Vector3.ZERO
var _frame_tick: int = 0
var _hero_revive_t: float = 0.0
var _prev_in_mech: bool = false
var _prev_mech_ready: bool = false
var _mech_ready_flash_t: float = 0.0
var _prev_flag_owner: String = "neutral"
var _prev_winner: String = ""
var _match_reward_paid: bool = false
var _last_vfx_broadcast_n: int = 0
var _last_remote_sfx_ms: int = 0
var _pvp_focus_hits: Array[Dictionary] = []
var _hud_prev_hp_key: String = ""
var _hud_prev_mech_mode: int = -1
var _hud_prev_mech_pct: int = -1
var _hud_prev_online_txt: String = ""

# Input & Aiming State
var aiming_charge_t: float = 0.0
var aiming_hold_total_t: float = 0.0
var aiming_stage1_chimed: bool = false
var aiming_full_chimed: bool = false
var aiming_key_code: int = -1
var aiming_mouse_btn: int = -1
var _mobile_aim_active: bool = false
var _mobile_aim_dir: Vector2 = Vector2.RIGHT
var _mobile_aim_dist: float = 4.5
var _mobile_manual_drag: bool = false
var _mobile_drag_mag: float = 0.0
var _mobile_atk_held: bool = false
var _lmb_atk_held: bool = false
var _last_aim_cancel_t: float = -99.0
var _last_safe_area_rect: Rect2i = Rect2i()
var _safe_area_poll_t: float = 0.0
var lmb_walk_held: bool = false
var rmb_walk_held: bool = false
var _last_wasd_dir: Vector2 = Vector2.ZERO
var _last_wasd_t: float = 0.0
var _window_focused: bool = true
var locked_target_uid: int = -1
var _hero_hkey: String = ""
var _hero_mkey: String = ""
var _mech_gpu_prewarm_f: int = 0


func _sb(bg: Color, bd: Color, bw: int = 2, r: int = 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = bd
	s.set_border_width_all(bw)
	s.set_corner_radius_all(r)
	return s


var _gfx_cfg: Dictionary = {}
var _gfx_modal = null # GraphicsSettingsModal
var _fps_hud_pill: PanelContainer = null
var _lbl_fps_hud: Label = null
var _fps_hud_acc: float = 0.0

func _make_blob_shadow_disc() -> MeshInstance3D:
	if _blob_shadow_mesh == null:
		_blob_shadow_mesh = QuadMesh.new()
		_blob_shadow_mesh.size = Vector2(2.05, 2.05)
	if _blob_shadow_mat == null:
		var sh := Shader.new()
		sh.code = """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;
void fragment() {
	float d = length((UV - vec2(0.5)) * 2.0);
	float a = smoothstep(1.0, 0.16, d) * 0.44;
	ALBEDO = vec3(0.02, 0.03, 0.06);
	ALPHA = a;
}
"""
		_blob_shadow_mat = ShaderMaterial.new()
		_blob_shadow_mat.shader = sh
	var mi := MeshInstance3D.new()
	mi.name = "BlobShadowDisc"
	mi.mesh = _blob_shadow_mesh
	mi.material_override = _blob_shadow_mat
	mi.rotation_degrees.x = -90.0
	mi.position.y = 0.045
	mi.visible = (WorldPerfProfile.shadow_mode_active >= WorldPerfProfile.ShadowMode.BLOB)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _ready() -> void:
	# Pure analytical CombatSim -> disable unused 2D/3D Physics Servers (0.00ms physics tick!)
	Engine.physics_ticks_per_second = 15
	PhysicsServer3D.set_active(false)
	PhysicsServer2D.set_active(false)

	is_mobile_device = MobileRovScript.detect_mobile_device()
	# Release Boot Cover's 30 FPS idle cap on capable devices (only keep 30 FPS if user/auto picked lowest HQ=off tier!)
	Engine.max_fps = 60 if is_mobile_device else 0
	target_zoom = CAM_ZOOM_MOB_DEF if is_mobile_device else CAM_ZOOM_PC_DEF
	settings_state = SettingsUI.load_settings()
	if is_mobile_device and not bool(settings_state.get("gfx_hq", true)):
		Engine.max_fps = 30
	_load_pc_controls()
	# Reset any leaked Open-World static visual/VFX/outline state before building PvP 3D Arena!
	RigLoader.restore_cached_outlines()
	RigLoader.reset_xray_strength()
	OverlayDraw.reset_static_state()
	AnimeSkillVfx3DScript.force_lite_vfx = false
	AnimeSkillVfx3DScript.mobile_cool_vfx = is_mobile_device

	# Load Unified Shared Hero Profile (Real Open-World Level, RO Stats, Forge +Plus & Mastery + Loadout!)
	var shared_prof: Dictionary = SharedProfile.load_profile()
	if not shared_prof.is_empty():
		var src_gear: Dictionary = {}
		if shared_prof.has("equipped_gear") and shared_prof["equipped_gear"] is Dictionary and not (shared_prof["equipped_gear"] as Dictionary).is_empty():
			src_gear = shared_prof["equipped_gear"] as Dictionary
		elif shared_prof.has("pvp_loadout") and shared_prof["pvp_loadout"] is Dictionary:
			src_gear = shared_prof["pvp_loadout"] as Dictionary
		for sl_sh in ["weapon", "head", "chest", "boots", "pet"]:
			var cand_sh: String = str(src_gear.get(sl_sh, ""))
			if _is_valid_pvp_gear(sl_sh, cand_sh):
				loadout[sl_sh] = cand_sh
		if shared_prof.has("hero_gender") and str(shared_prof["hero_gender"]) in ["m", "f"]:
			loadout["gender"] = str(shared_prof["hero_gender"])
		_prof_lv = clampi(int(shared_prof.get("hero_lv", 1)), 1, 55)
		_prof_wplus = clampi(int(shared_prof.get("weapon_plus", 0)), 0, 10)
		_prof_aplus = clampi(int(shared_prof.get("armor_plus", 0)), 0, 10)
		if shared_prof.get("gear_mastery") is Dictionary:
			_prof_gear_mastery = (shared_prof["gear_mastery"] as Dictionary).duplicate(true)
		if shared_prof.get("ro_stats") is Dictionary:
			_prof_ro_stats = (shared_prof["ro_stats"] as Dictionary).duplicate()
		if shared_prof.has("hero_name") and not str(shared_prof["hero_name"]).is_empty():
			settings_state["nick"] = SharedProfile.sanitize_name(str(shared_prof["hero_name"]))
		var sh_sch: String = str(shared_prof.get("pc_scheme", ""))
		if sh_sch in ["action", "moba", "hybrid"]:
			pc_scheme = sh_sch
		if shared_prof.has("audio_muted"):
			settings_state["muted"] = bool(shared_prof["audio_muted"])

	# 1. Core Simulation (Real Open-World Build + Full Competitive PvP Balance Guardrails!)
	sim = CombatSimScript.new()
	if sim.ro_stats != null:
		sim.ro_stats.auto_persist = false
		sim.ro_stats.hero_level = _prof_lv
		sim.ro_stats.reset_to_all_ones(false)
		sim.ro_stats.force_all_ones = false
		for rk in _prof_ro_stats.keys():
			if sim.ro_stats.stats.has(rk):
				sim.ro_stats.stats[rk] = clampi(int(_prof_ro_stats[rk]), 1, 99)
	sim.hero["pvp_equalized"] = false
	sim.online_arena_mode = true # Locks ALL PvP/GvG guardrails 100% permanently (PVP_DMG_SCALE, 1.40x Crit, 32% Single-Hit Cap, 65% Burst Gate, Same-Skill DR, Focus-Fire DR!)
	sim.arena_w = 104.0
	sim.arena_h = 104.0
	sim.use_pillars = false
	sim.island_mode = false
	sim.combat_started = true
	sim.hero["pos"] = GvgArenaBuilder.BLUE_BASE
	sim.hero["elev_y"] = 0.0

	# 2. World, Crisp Sunlit 3D Lighting & Isometric Camera
	world_root = Node3D.new()
	world_root.name = "PvP3DWorldRoot"
	add_child(world_root)

	entities_root = Node3D.new()
	entities_root.name = "PvP3DEntitiesRoot"
	add_child(entities_root)

	_setup_lighting_and_camera()

	# 3. Upgraded Real-Game 3D Gothic Castle Battlefield (Exact 3-Lane Layout + 16x16m Static Batching!)
	_gvg_arena_pack = GvgArenaBuilder.build_gvg_arena(world_root, true)
	if _gvg_arena_pack.has("root"):
		(_gvg_arena_pack["root"] as Node3D).visible = true
	if _gvg_arena_pack.has("obstacles"):
		sim.external_obstacles = _gvg_arena_pack["obstacles"] as Array[Dictionary]
		_arena_occluder_aabbs.clear()
		for ob in sim.external_obstacles:
			var op2: Vector2 = ob["pos"] as Vector2
			var orad: float = float(ob.get("r", 1.2))
			var op3: Vector3 = OverlayDraw.sim_to_3d(op2, 0.0)
			var oh: float = 4.6 if orad >= 1.5 else 3.2
			_arena_occluder_aabbs.append(AABB(Vector3(op3.x - orad, 0.0, op3.z - orad), Vector3(orad * 2.0, oh, orad * 2.0)))

	_gvg_flag_refs = GvgClassHud.build_3d_central_flag(world_root)

	# 4. 3D VFX & Real Spatial Audio
	skill_vfx_3d = AnimeSkillVfx3DScript.new()
	skill_vfx_3d.name = "AnimeSkillVfx3D"
	skill_vfx_3d.flat_arena_mode = true
	add_child(skill_vfx_3d)
	if cam != null and skill_vfx_3d.has_method("prewarm_web_shaders"):
		skill_vfx_3d.call("prewarm_web_shaders", cam)

	audio_mgr = AudioMgrScript.new()
	audio_mgr.name = "GothicAudioManager"
	add_child(audio_mgr)
	_apply_audio_settings()
	if audio_mgr.has_method("prewarm_core_web_sfx"):
		audio_mgr.prewarm_core_web_sfx()

	# 5. Real 3D Local Hero Rig + Gold Self Ring + Blob Shadow
	hero_anchor = Node3D.new()
	hero_anchor.name = "LocalHero3DAnchor"
	hero_anchor.scale = Vector3(ENTITY_SCALE_3D, ENTITY_SCALE_3D, ENTITY_SCALE_3D)
	entities_root.add_child(hero_anchor)
	_hero_team_ring = GvgClassHud.create_team_ring_3d("self")
	_hero_team_ring.scale = Vector3(1.58, 1.0, 1.58)
	_hero_team_ring.position.y = 0.055
	hero_anchor.add_child(_hero_team_ring)
	hero_anchor.add_child(_make_blob_shadow_disc())
	_build_3d_charge_and_aim_rings()
	_build_hero_buff_auras_3d()
	_build_weapon_charge_glint_3d()
	_build_pve_hero_extras_3d()

	# Resolve unified 5-Tier MLBB Graphics Settings BEFORE _apply_loadout / _precache_core_3d_models!
	_gfx_cfg = WorldPerfProfile.load_gfx_settings_from_profile(shared_prof)
	var saved_tier: int = clampi(int(_gfx_cfg.get("quality_tier", 2)), 0, 4)
	Gfx5Tier.current_tier = saved_tier
	if bool(_gfx_cfg.get("camera_high", false)):
		target_zoom = clampf(target_zoom + 1.25, CAM_ZOOM_MIN, CAM_ZOOM_MAX)

	_apply_loadout(loadout)
	_precache_core_3d_models()

	# 6. UI Layer: 2D Combat Overlay + Clean 6-Button HUD + RoV Mobile Controls + Lobby + Settings
	ui_layer = CanvasLayer.new()
	ui_layer.layer = 5
	add_child(ui_layer)

	overlay_ctrl = Control.new()
	overlay_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay_ctrl.draw.connect(func():
		if not in_lobby:
			OverlayDraw.draw_all(overlay_ctrl, self)
	)
	ui_layer.add_child(overlay_ctrl)

	mobile_rov = MobileRovScript.new()
	mobile_rov.name = "MobileRovControls"
	mobile_rov.set_mobile_mode(is_mobile_device)
	mobile_rov.set_user_scales(float(settings_state.get("btn_scale", 1.0)), float(settings_state.get("joy_scale", 1.0)))
	mobile_rov.attack_held_changed.connect(func(h: bool):
		_mobile_atk_held = h
		if not h and sim != null:
			sim.auto_attack_uid = -1
			_set_hero_move_target(Vector2(-1.0, -1.0))
	)
	mobile_rov.skill_press_started.connect(_on_mobile_skill_pressed)
	mobile_rov.skill_drag_aim.connect(_on_mobile_skill_drag)
	mobile_rov.skill_released.connect(_on_mobile_skill_released)
	mobile_rov.mech_pressed.connect(_on_trigger_mech_transform)
	mobile_rov.camera_pinch_zoom.connect(_on_pinch_zoom)
	ui_layer.add_child(mobile_rov)

	_build_hud()
	_gvg_hud_refs = GvgClassHud.build_gvg_scoreboard(ui_layer)
	_kill_banner_refs = GvgClassHud.build_kill_banner(ui_layer)

	var rng_nm := RandomNumberGenerator.new()
	rng_nm.randomize()
	var init_nick: String = str(settings_state.get("nick", "อัศวิน#%d" % rng_nm.randi_range(100, 999)))

	_lobby_refs = LobbyUI.build_lobby(
		ui_layer,
		not is_mobile_device,
		loadout,
		init_nick,
		_on_lobby_enter_pvp,
		_on_lobby_watch_bots,
		_on_open_settings,
		_on_open_pc_keys,
		_on_lobby_loadout_changed,
		_return_to_open_world
	)
	if _lobby_refs.has("hdr"):
		# Dock cleanly inside Lobby header HBox right before online_pill -> NEVER overlaps on any phone, iPad or Foldable!
		var btn_lobby_gfx: Button = _make_hud_btn("⚙ กราฟิก", Color(0.42, 0.86, 1.0), _open_gfx_modal)
		btn_lobby_gfx.custom_minimum_size = Vector2(96, 34)
		_btn_lobby_mute = _make_hud_btn("◆ เสียง", Color(0.46, 0.96, 0.72), _on_toggle_mute)
		_btn_lobby_mute.custom_minimum_size = Vector2(92, 34)
		var l_hdr: HBoxContainer = _lobby_refs["hdr"] as HBoxContainer
		l_hdr.add_child(btn_lobby_gfx)
		l_hdr.add_child(_btn_lobby_mute)
		if _lobby_refs.has("online_pill"):
			var op_idx: int = (_lobby_refs["online_pill"] as Control).get_index()
			l_hdr.move_child(btn_lobby_gfx, op_idx)
			l_hdr.move_child(_btn_lobby_mute, op_idx + 1)
	elif _lobby_refs.has("root"):
		_btn_lobby_mute = _make_hud_btn("◆ เสียง", Color(0.46, 0.96, 0.72), _on_toggle_mute)
		(_lobby_refs["root"] as Control).add_child(_btn_lobby_mute)
	_sync_mute_ui()
	_settings_refs = SettingsUI.build_modal(
		ui_layer,
		not is_mobile_device,
		settings_state,
		_on_settings_applied,
		func():
			if audio_mgr != null: audio_mgr.play_sfx("finisher_hit")
			_show_toast("ทดสอบเสียง SFX!", 1.6),
		_on_open_pc_keys,
		_on_toggle_mobile_controls
	)
	_build_pc_keys_modal()
	_gfx_modal = GfxModalScript.new()
	_gfx_modal.setup(_gfx_cfg, _on_gfx_settings_changed)
	ui_layer.add_child(_gfx_modal)

	_fps_hud_pill = PanelContainer.new()
	_fps_hud_pill.name = "LiveFpsHudBadge"
	_fps_hud_pill.anchor_left = 1.0; _fps_hud_pill.anchor_right = 1.0
	_fps_hud_pill.offset_left = -104; _fps_hud_pill.offset_right = -14
	_fps_hud_pill.offset_top = 64; _fps_hud_pill.offset_bottom = 90
	_fps_hud_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fps_hud_pill.visible = WorldPerfProfile.show_fps_enabled
	var fps_sb_p := StyleBoxFlat.new()
	fps_sb_p.bg_color = Color(0.03, 0.05, 0.10, 0.80)
	fps_sb_p.border_color = Color(0.42, 0.96, 0.66, 0.85)
	fps_sb_p.set_border_width_all(1)
	fps_sb_p.set_corner_radius_all(8)
	fps_sb_p.content_margin_left = 8; fps_sb_p.content_margin_right = 8
	fps_sb_p.content_margin_top = 2; fps_sb_p.content_margin_bottom = 2
	_fps_hud_pill.add_theme_stylebox_override("panel", fps_sb_p)
	_lbl_fps_hud = Label.new()
	_lbl_fps_hud.text = "FPS: 60"
	_lbl_fps_hud.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_fps_hud.add_theme_font_size_override("font_size", 13)
	_lbl_fps_hud.add_theme_color_override("font_color", Color(0.48, 1.00, 0.70))
	_fps_hud_pill.add_child(_lbl_fps_hud)
	ui_layer.add_child(_fps_hud_pill)

	# 7. Apply Unified 5-Tier MLBB Graphics Settings!
	_apply_pvp_gfx_settings(_gfx_cfg, false)
	var ota_a: Node = get_node_or_null("/root/OtaPatchManager")
	if ota_a != null and ota_a.has_method("mark_boot_healthy"):
		ota_a.call_deferred("mark_boot_healthy")
	if world_env != null and world_env.environment != null:
		world_env.environment.fog_enabled = false
		world_env.environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
		world_env.environment.tonemap_exposure = 1.00
	if get_viewport() != null and not get_viewport().size_changed.is_connected(_sync_safe_area_layout):
		get_viewport().size_changed.connect(_sync_safe_area_layout)
	var ov_mob_pvp: String = str(shared_prof.get("touch_ui_override", ""))
	if (ov_mob_pvp == "pc" or ov_mob_pvp == "touch") and mobile_rov != null:
		var want_t: bool = (ov_mob_pvp == "touch")
		mobile_rov.set_mobile_mode(want_t)
		mobile_rov.visible = want_t and (not in_lobby)
		if _bot_pc_bar != null:
			_bot_pc_bar.visible = not want_t
		if _lobby_refs.has("btn_pc_keys") and _lobby_refs["btn_pc_keys"] != null:
			(_lobby_refs["btn_pc_keys"] as Control).visible = not want_t
	_sync_safe_area_layout()

	# 8. Connect to Live Online 10v10 Render Singapore Server (or --local-ws for local dev server!)
	online_ws = OnlineWsScript.new()
	online_ws.name = "OnlineWsSession"
	online_ws.my_device = "mobile" if is_mobile_device else "pc"
	online_ws.my_name = init_nick
	online_ws.in_lobby = true
	add_child(online_ws)
	online_ws.status_changed.connect(_on_online_status_changed)
	online_ws.remote_vfx_received.connect(_on_remote_vfx_received)
	online_ws.remote_sfx_received.connect(_on_remote_sfx_received)
	online_ws.pvp_hit_received.connect(_on_pvp_hit_received)
	online_ws.bot_telegraph_received.connect(_on_bot_telegraph_received)
	online_ws.kill_event_received.connect(_on_kill_event_received)
	online_ws.gvg_state_changed.connect(_on_gvg_state_changed)
	online_ws.gvg_warp_requested.connect(_on_gvg_warp_requested)
	online_ws.ally_heal_received.connect(_on_ally_heal_received)
	online_ws.party_aura_received.connect(_on_party_aura_received)
	online_ws.lobby_denied.connect(_on_lobby_denied)
	online_ws.peer_left.connect(_on_remote_peer_left)

	var ws_url: String = _resolve_ws_url()
	online_ws.connect_to_server(ws_url, true)

	_set_lobby_visible(true)
	_refresh_hotbar_labels()
	audio_mgr.play_bgm("hub_sanctuary")


func _resolve_ws_url() -> String:
	var uargs: PackedStringArray = OS.get_cmdline_user_args()
	for i in range(uargs.size()):
		if uargs[i] == "--local-ws":
			return "ws://127.0.0.1:8080/ws"
		if uargs[i].begins_with("--ws="):
			return uargs[i].substr(5)
	if OS.has_feature("web"):
		return online_ws.get_default_web_ws_url()
	return PROD_RENDER_WS_URL


func _setup_lighting_and_camera() -> void:
	world_env = WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.10, 0.14, 0.18)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.70, 0.78)
	env.ambient_light_energy = 0.44
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.tonemap_exposure = 1.00
	env.fog_enabled = false
	world_env.environment = env
	add_child(world_env)

	sun_light = DirectionalLight3D.new()
	sun_light.rotation_degrees = Vector3(-46.0, 32.0, 0.0)
	sun_light.light_color = Color(1.00, 0.95, 0.86)
	sun_light.light_energy = 0.92
	sun_light.shadow_enabled = false
	add_child(sun_light)

	cam_pivot = Node3D.new()
	cam_pivot.rotation_degrees = Vector3(CAM_PITCH_DEG, CAM_YAW_DEG, 0.0)
	add_child(cam_pivot)

	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = target_zoom
	cam.position = Vector3(0.0, 0.0, 42.0)
	cam.near = 0.5
	cam.far = 76.0
	cam_pivot.add_child(cam)


func _precache_core_3d_models() -> void:
	# Skip bulk 15-GLB eager precache on 2GB-3GB low-RAM phones (lazy-loaded 1/frame on demand -> prevents Jetsam OOM!)
	var ram_p: float = WorldPerfProfile.get_physical_ram_gb()
	if Gfx5Tier.current_tier == 0 or (ram_p > 0.1 and ram_p < 3.5):
		return
	# Warm PackedScene cache for all 5 Heroes & 5 Mechs so spawning remote fighters & Mech transforms never stutter!
	for arch_k in ["barbarian", "knight", "vampire", "marksman", "druid", "ninja", "cleric", "tiefling", "rogue", "mage"]:
		var rp: String = str(RigLoader.HERO_ARCHETYPES.get(arch_k, ""))
		if not rp.is_empty():
			RigLoader.load_gltf_packed(rp)
	for mid in MechReg.get_order():
		var mdef: Dictionary = MechReg.get_mech(mid)
		var gp: String = str(mdef.get("glb_path", ""))
		if not gp.is_empty():
			RigLoader.load_gltf_packed(gp)


func _build_hud() -> void:
	_hud_root = Control.new()
	_hud_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(_hud_root)

	# Top-Left Compact Status Box (HP + Appended White Shield + Mech Gauge)
	var tl_box := Panel.new()
	_tl_box = tl_box
	tl_box.position = Vector2(12, 10)
	tl_box.size = Vector2(252, 66)
	tl_box.add_theme_stylebox_override("panel", _sb(Color(0.05, 0.07, 0.12, 0.92), Color(0.86, 0.70, 0.30, 0.90), 2, 10))
	_hud_root.add_child(tl_box)

	var hp_bg := Panel.new()
	hp_bg.position = Vector2(8, 8); hp_bg.size = Vector2(236, 22)
	hp_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_bg.add_theme_stylebox_override("panel", _sb(Color(0.04, 0.06, 0.08, 0.96), Color(0.28, 0.86, 0.50, 0.85), 1, 6))
	tl_box.add_child(hp_bg)

	_hp_fill = ColorRect.new()
	_hp_fill.position = Vector2(2, 2); _hp_fill.size = Vector2(232, 18)
	_hp_fill.color = Color(0.20, 0.86, 0.44)
	_hp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_bg.add_child(_hp_fill)

	_sh_fill = ColorRect.new()
	_sh_fill.position = Vector2(2, 2); _sh_fill.size = Vector2(0, 18)
	_sh_fill.color = Color(0.95, 0.98, 1.0, 0.98)
	_sh_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_bg.add_child(_sh_fill)

	_lbl_hp = Label.new()
	_lbl_hp.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lbl_hp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_hp.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lbl_hp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lbl_hp.add_theme_font_size_override("font_size", 12)
	_lbl_hp.add_theme_color_override("font_color", Color.WHITE)
	_lbl_hp.add_theme_color_override("font_outline_color", Color.BLACK)
	_lbl_hp.add_theme_constant_override("outline_size", 3)
	hp_bg.add_child(_lbl_hp)

	var mech_bg := Panel.new()
	mech_bg.position = Vector2(8, 36); mech_bg.size = Vector2(236, 22)
	mech_bg.add_theme_stylebox_override("panel", _sb(Color(0.06, 0.07, 0.13, 0.94), Color(1.0, 0.74, 0.24, 0.90), 1, 6))
	tl_box.add_child(mech_bg)

	_mech_fill = ColorRect.new()
	_mech_fill.position = Vector2(2, 2); _mech_fill.size = Vector2(0, 18)
	_mech_fill.color = Color(0.24, 0.80, 1.0, 0.88)
	_mech_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mech_bg.add_child(_mech_fill)

	_btn_mech_r = Button.new()
	_btn_mech_r.flat = true
	_btn_mech_r.focus_mode = Control.FOCUS_NONE
	_btn_mech_r.set_anchors_preset(Control.PRESET_FULL_RECT)
	_btn_mech_r.add_theme_font_size_override("font_size", 12)
	_btn_mech_r.add_theme_color_override("font_color", Color.WHITE)
	_btn_mech_r.pressed.connect(_on_trigger_mech_transform)
	mech_bg.add_child(_btn_mech_r)

	# Top-Right Compact Utility Pill + Collapsible Menu Drawer (ZERO overlap with Center GvG Scoreboard on 1280p & Mobile!)
	var tr_bar := HBoxContainer.new()
	_tr_bar = tr_bar
	tr_bar.anchor_left = 1.0; tr_bar.anchor_right = 1.0
	tr_bar.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	tr_bar.offset_left = -360; tr_bar.offset_right = -10
	tr_bar.offset_top = 10; tr_bar.offset_bottom = 42
	tr_bar.alignment = BoxContainer.ALIGNMENT_END
	tr_bar.add_theme_constant_override("separation", 6)
	_hud_root.add_child(tr_bar)

	_lbl_online_hud = Label.new()
	_lbl_online_hud.text = "กำลังเชื่อมต่อ..."
	_lbl_online_hud.add_theme_font_size_override("font_size", 12)
	_lbl_online_hud.add_theme_color_override("font_color", Color(0.86, 0.94, 1.0))
	_lbl_online_hud.add_theme_color_override("font_outline_color", Color.BLACK)
	_lbl_online_hud.add_theme_constant_override("outline_size", 3)
	tr_bar.add_child(_lbl_online_hud)

	_tr_menu_btn = _make_hud_btn("◆ เมนู", Color(0.84, 0.74, 0.42), func():
		_tr_menu_open = not _tr_menu_open
		if _tr_menu_drawer != null:
			_tr_menu_drawer.visible = _tr_menu_open
	)
	tr_bar.add_child(_tr_menu_btn)

	_build_right_buff_strip()

	_tr_menu_drawer = PanelContainer.new()
	_tr_menu_drawer.z_index = 20
	_tr_menu_drawer.anchor_left = 1.0; _tr_menu_drawer.anchor_right = 1.0
	_tr_menu_drawer.offset_left = -168; _tr_menu_drawer.offset_right = -10
	_tr_menu_drawer.offset_top = 48; _tr_menu_drawer.offset_bottom = 264
	var dr_sb := StyleBoxFlat.new()
	dr_sb.bg_color = Color(0.05, 0.06, 0.10, 0.94)
	dr_sb.border_color = Color(0.84, 0.72, 0.38, 0.88)
	dr_sb.set_border_width_all(2); dr_sb.set_corner_radius_all(8)
	dr_sb.content_margin_left = 8; dr_sb.content_margin_right = 8
	dr_sb.content_margin_top = 6; dr_sb.content_margin_bottom = 6
	_tr_menu_drawer.add_theme_stylebox_override("panel", dr_sb)
	_tr_menu_drawer.visible = false
	_hud_root.add_child(_tr_menu_drawer)
	var dr_vb := VBoxContainer.new()
	dr_vb.add_theme_constant_override("separation", 5)
	_tr_menu_drawer.add_child(dr_vb)
	_btn_team = _make_hud_btn("◆ สลับทีม", Color(0.38, 0.80, 1.0), _on_switch_team)
	dr_vb.add_child(_btn_team)
	dr_vb.add_child(_make_hud_btn("« โลกผจญภัย", Color(0.42, 0.96, 0.66), _return_to_open_world))
	dr_vb.add_child(_make_hud_btn("◆ ล็อบบี้", Color(1.0, 0.82, 0.30), func():
		_tr_menu_open = false
		if _tr_menu_drawer != null: _tr_menu_drawer.visible = false
		_request_enter_lobby()
	))
	_btn_mute = _make_hud_btn("◆ เสียง", Color(0.46, 0.96, 0.72), _on_toggle_mute)
	dr_vb.add_child(_btn_mute)
	dr_vb.add_child(_make_hud_btn("⚙ กราฟิก", Color(0.42, 0.86, 1.0), func():
		_tr_menu_open = false
		if _tr_menu_drawer != null: _tr_menu_drawer.visible = false
		_open_gfx_modal()
	))
	dr_vb.add_child(_make_hud_btn("◆ ตั้งค่า", Color(0.78, 0.86, 1.0), func():
		_tr_menu_open = false
		if _tr_menu_drawer != null: _tr_menu_drawer.visible = false
		_on_open_settings()
	))

	# Center-Top Toast Banner (cleanly below GvgKillBanner 60..106!)
	_lbl_toast = Label.new()
	_lbl_toast.anchor_left = 0.14; _lbl_toast.anchor_right = 0.86
	_lbl_toast.offset_top = 114; _lbl_toast.offset_bottom = 146
	_lbl_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lbl_toast.add_theme_font_size_override("font_size", 15)
	_lbl_toast.add_theme_color_override("font_color", Color(1.0, 0.94, 0.54))
	_lbl_toast.add_theme_color_override("font_outline_color", Color.BLACK)
	_lbl_toast.add_theme_constant_override("outline_size", 4)
	ui_layer.add_child(_lbl_toast)

	# Spectator 1-Tap Bottom-Center Exit Pill (gives iPhone/PC spectators an effortless exit back to Lobby!)
	_spec_exit_btn = Button.new()
	_spec_exit_btn.text = "« กลับ Lobby / เข้าร่วมศึก"
	_spec_exit_btn.focus_mode = Control.FOCUS_NONE
	_spec_exit_btn.anchor_left = 0.5; _spec_exit_btn.anchor_right = 0.5
	_spec_exit_btn.anchor_top = 1.0; _spec_exit_btn.anchor_bottom = 1.0
	_spec_exit_btn.offset_left = -120; _spec_exit_btn.offset_right = 120
	_spec_exit_btn.offset_top = -54; _spec_exit_btn.offset_bottom = -16
	_spec_exit_btn.add_theme_font_size_override("font_size", 14)
	_spec_exit_btn.add_theme_color_override("font_color", Color(1.0, 0.94, 0.68))
	var sp_sb := _sb(Color(0.06, 0.08, 0.14, 0.90), Color(0.92, 0.74, 0.30, 0.92), 2, 18)
	_spec_exit_btn.add_theme_stylebox_override("normal", sp_sb)
	_spec_exit_btn.add_theme_stylebox_override("hover", _sb(Color(0.12, 0.15, 0.24, 0.95), Color(1.0, 0.86, 0.42, 1.0), 2, 18))
	_spec_exit_btn.pressed.connect(_request_enter_lobby)
	_spec_exit_btn.visible = false
	ui_layer.add_child(_spec_exit_btn)

	# Cold-Start / Disconnected Server Waking Overlay (prevents empty 0-bot arena confusion during Render 15-40s wake-up!)
	_ws_wait_overlay = PanelContainer.new()
	_ws_wait_overlay.anchor_left = 0.5; _ws_wait_overlay.anchor_right = 0.5
	_ws_wait_overlay.anchor_top = 0.5; _ws_wait_overlay.anchor_bottom = 0.5
	_ws_wait_overlay.offset_left = -210; _ws_wait_overlay.offset_right = 210
	_ws_wait_overlay.offset_top = -78; _ws_wait_overlay.offset_bottom = 78
	_ws_wait_overlay.add_theme_stylebox_override("panel", _sb(Color(0.05, 0.07, 0.12, 0.94), Color(0.95, 0.76, 0.30, 0.95), 2, 14))
	_ws_wait_overlay.visible = false
	var wv := VBoxContainer.new()
	wv.add_theme_constant_override("separation", 10)
	wv.alignment = BoxContainer.ALIGNMENT_CENTER
	_ws_wait_overlay.add_child(wv)
	_ws_wait_lbl = Label.new()
	_ws_wait_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ws_wait_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ws_wait_lbl.add_theme_font_size_override("font_size", 15)
	_ws_wait_lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.48))
	_ws_wait_lbl.text = "กำลังปลุกเซิฟเวอร์สิงคโปร์ (รอ ~15–40 วิ)..."
	wv.add_child(_ws_wait_lbl)
	var whb := HBoxContainer.new()
	whb.alignment = BoxContainer.ALIGNMENT_CENTER
	whb.add_theme_constant_override("separation", 12)
	wv.add_child(whb)
	whb.add_child(_make_hud_btn("◆ กลับหน้า Lobby", Color(1.0, 0.82, 0.30), _request_enter_lobby))
	whb.add_child(_make_hud_btn("« กลับโลกผจญภัย", Color(0.42, 0.96, 0.66), _return_to_open_world))
	ui_layer.add_child(_ws_wait_overlay)

	# Bottom-Center Clean 7-Button PC Action Bar: 6 Slots (`LMB`, `RMB/Q`, `Shift/E`, `E/C เสื้อ`, `Space`, `F/D`) + Mech `[R]`!
	_bot_pc_bar = Control.new()
	_bot_pc_bar.anchor_left = 0.5; _bot_pc_bar.anchor_right = 0.5
	_bot_pc_bar.anchor_top = 1.0; _bot_pc_bar.anchor_bottom = 1.0
	_bot_pc_bar.offset_left = -298; _bot_pc_bar.offset_right = 298
	_bot_pc_bar.offset_top = -94; _bot_pc_bar.offset_bottom = -8
	_bot_pc_bar.visible = not is_mobile_device
	_hud_root.add_child(_bot_pc_bar)

	var slots_panel := Panel.new()
	slots_panel.position = Vector2(0, 0); slots_panel.size = Vector2(596, 84)
	slots_panel.add_theme_stylebox_override("panel", _sb(Color(0.05, 0.06, 0.11, 0.94), Color(0.88, 0.70, 0.28, 0.92), 2, 12))
	_bot_pc_bar.add_child(slots_panel)

	var slot_defs: Array = [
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
		b.position = Vector2(10 + i * 82, 6)
		b.size = Vector2(74, 72)
		b.add_theme_stylebox_override("normal", _sb(Color(0.10, 0.12, 0.20, 0.96), Color(0.86, 0.68, 0.28, 0.90), 2, 10))
		b.add_theme_stylebox_override("hover", _sb(Color(0.18, 0.22, 0.34, 0.98), Color(1.0, 0.88, 0.42), 2, 10))
		var s_idx: int = int(slot_defs[i][0])
		b.pressed.connect(func(): _on_hotbar_slot_clicked(s_idx))
		slots_panel.add_child(b)
		_slot_btns.append(b)

		var ic := TextureRect.new()
		ic.position = Vector2(15, 7); ic.size = Vector2(44, 44)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(ic)
		_slot_icons.append(ic)

		var kl := Label.new()
		kl.text = str(slot_defs[i][1])
		kl.position = Vector2(6, 2)
		kl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		kl.add_theme_font_size_override("font_size", 12)
		kl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.42))
		kl.add_theme_color_override("font_outline_color", Color.BLACK)
		kl.add_theme_constant_override("outline_size", 3)
		b.add_child(kl)
		_slot_keys.append(kl)

		var nl := Label.new()
		nl.text = str(slot_defs[i][2])
		nl.position = Vector2(2, 51); nl.size = Vector2(70, 18)
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		nl.add_theme_font_size_override("font_size", 12)
		nl.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
		nl.add_theme_color_override("font_outline_color", Color.BLACK)
		nl.add_theme_constant_override("outline_size", 3)
		b.add_child(nl)
		_slot_names.append(nl)

		var cd_r := ColorRect.new()
		cd_r.position = Vector2(2, 2); cd_r.size = Vector2(70, 0)
		cd_r.color = Color(0.01, 0.02, 0.05, 0.84)
		cd_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(cd_r)
		_slot_cd_rects.append(cd_r)

		var cd_l := Label.new()
		cd_l.set_anchors_preset(Control.PRESET_FULL_RECT)
		cd_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cd_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cd_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cd_l.add_theme_font_size_override("font_size", 24)
		cd_l.add_theme_color_override("font_color", Color(1.0, 0.94, 0.50))
		cd_l.add_theme_color_override("font_outline_color", Color.BLACK)
		cd_l.add_theme_constant_override("outline_size", 5)
		b.add_child(cd_l)
		_slot_cd_lbls.append(cd_l)

		var fl_r := ColorRect.new()
		fl_r.set_anchors_preset(Control.PRESET_FULL_RECT)
		fl_r.color = Color(1.0, 0.96, 0.58, 0.0)
		fl_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(fl_r)
		_slot_flash_rects.append(fl_r)

	# Dedicated Mech [R] Button right beside the 6 slots!
	_pc_mech_btn = Button.new()
	_pc_mech_btn.focus_mode = Control.FOCUS_NONE
	_pc_mech_btn.position = Vector2(510, 6); _pc_mech_btn.size = Vector2(74, 72)
	_pc_mech_btn.add_theme_stylebox_override("normal", _sb(Color(0.12, 0.10, 0.06, 0.96), Color(1.0, 0.76, 0.24, 0.95), 2, 10))
	_pc_mech_btn.add_theme_stylebox_override("hover", _sb(Color(0.22, 0.18, 0.08, 0.98), Color(1.0, 0.92, 0.46), 3, 10))
	_pc_mech_btn.pressed.connect(_on_trigger_mech_transform)
	slots_panel.add_child(_pc_mech_btn)

	_pc_mech_icon = TextureRect.new()
	_pc_mech_icon.texture = SkillIcons.get_skill_icon("buff_overdrive")
	_pc_mech_icon.position = Vector2(15, 7); _pc_mech_icon.size = Vector2(44, 44)
	_pc_mech_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pc_mech_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_pc_mech_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pc_mech_btn.add_child(_pc_mech_icon)

	var m_kl := Label.new()
	m_kl.text = "R"
	m_kl.position = Vector2(6, 2)
	m_kl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m_kl.add_theme_font_size_override("font_size", 12)
	m_kl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.36))
	m_kl.add_theme_color_override("font_outline_color", Color.BLACK)
	m_kl.add_theme_constant_override("outline_size", 3)
	_pc_mech_btn.add_child(m_kl)

	_pc_mech_name_lbl = Label.new()
	_pc_mech_name_lbl.text = "หุ่น"
	_pc_mech_name_lbl.position = Vector2(2, 51); _pc_mech_name_lbl.size = Vector2(70, 18)
	_pc_mech_name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pc_mech_name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pc_mech_name_lbl.add_theme_font_size_override("font_size", 12)
	_pc_mech_name_lbl.add_theme_color_override("font_color", Color(0.76, 0.82, 0.92))
	_pc_mech_name_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	_pc_mech_name_lbl.add_theme_constant_override("outline_size", 3)
	_pc_mech_btn.add_child(_pc_mech_name_lbl)

	_pc_mech_cd_rect = ColorRect.new()
	_pc_mech_cd_rect.position = Vector2(2, 2); _pc_mech_cd_rect.size = Vector2(70, 68)
	_pc_mech_cd_rect.color = Color(0.01, 0.02, 0.05, 0.72)
	_pc_mech_cd_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pc_mech_btn.add_child(_pc_mech_cd_rect)

	_pc_mech_cd_lbl = Label.new()
	_pc_mech_cd_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pc_mech_cd_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pc_mech_cd_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_pc_mech_cd_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pc_mech_cd_lbl.add_theme_font_size_override("font_size", 18)
	_pc_mech_cd_lbl.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
	_pc_mech_cd_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	_pc_mech_cd_lbl.add_theme_constant_override("outline_size", 4)
	_pc_mech_btn.add_child(_pc_mech_cd_lbl)

	_pc_mech_flash_rect = ColorRect.new()
	_pc_mech_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pc_mech_flash_rect.color = Color(1.0, 0.96, 0.56, 0.0)
	_pc_mech_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pc_mech_btn.add_child(_pc_mech_flash_rect)


func _make_hud_btn(txt: String, col: Color, cb: Callable) -> Button:
	var b := Button.new()
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(76, 32)
	b.add_theme_font_size_override("font_size", 13)
	b.add_theme_color_override("font_color", col)
	b.add_theme_stylebox_override("normal", _sb(Color(0.08, 0.10, 0.18, 0.94), col * Color(0.85, 0.85, 0.85, 0.85), 2, 8))
	b.add_theme_stylebox_override("hover", _sb(Color(0.16, 0.20, 0.30, 0.98), col, 2, 8))
	b.pressed.connect(cb)
	return b


func _build_pc_keys_modal() -> void:
	var ov := ColorRect.new()
	ov.visible = false
	ov.set_anchors_preset(Control.PRESET_FULL_RECT)
	ov.color = Color(0.0, 0.0, 0.0, 0.70)
	ov.mouse_filter = Control.MOUSE_FILTER_STOP
	ui_layer.add_child(ov)
	_pc_keys_modal = ov

	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	ov.add_child(cc)

	var pc := PanelContainer.new()
	pc.custom_minimum_size = Vector2(460, 0)
	pc.add_theme_stylebox_override("panel", _sb(Color(0.06, 0.08, 0.14, 0.98), Color(0.96, 0.78, 0.32), 2, 14))
	cc.add_child(pc)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	pc.add_child(vb)

	var tit := Label.new()
	tit.text = "◆ เลือกผังปุ่มบังคับบน PC (ชุด 7 ปุ่ม + สกิลเสื้อกดใช้)"
	tit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tit.add_theme_font_size_override("font_size", 18)
	tit.add_theme_color_override("font_color", Color(1.0, 0.88, 0.42))
	vb.add_child(tit)

	for opt in [
		["action", "แอ็กชัน (WASD เดิน · LMB ตี · RMB/Shift สกิล · E เสื้อ · Space พุ่ง · F ยา · R หุ่น)"],
		["moba",   "MOBA (RMB เดิน/ตี · Q/W สกิล · E เสื้อ · Space พุ่ง · D ยา · R หุ่น)"],
		["hybrid", "ไฮบริด (WASD/คลิก เดิน · Q/E สกิล · C เสื้อ · Space พุ่ง · F ยา · R หุ่น)"],
	]:
		var btn := _make_hud_btn(str(opt[1]), Color(0.92, 0.96, 1.0), func():
			pc_scheme = str(opt[0])
			_save_pc_controls()
			_refresh_hotbar_labels()
			ov.visible = false
			_show_toast("เปลี่ยนผังปุ่ม PC เป็น: %s" % pc_scheme.to_upper(), 2.4)
		)
		btn.custom_minimum_size = Vector2(420, 40)
		vb.add_child(btn)

	var b_cl := _make_hud_btn("ปิดหน้าต่าง", Color(1.0, 0.56, 0.52), func(): ov.visible = false)
	b_cl.custom_minimum_size = Vector2(180, 36)
	vb.add_child(b_cl)


func _load_pc_controls() -> void:
	if FileAccess.file_exists(PC_CTRL_CFG):
		var f := FileAccess.open(PC_CTRL_CFG, FileAccess.READ)
		if f != null:
			var v: String = f.get_as_text().strip_edges()
			if v in ["action", "moba", "hybrid"]:
				pc_scheme = v


func _save_pc_controls() -> void:
	var f := FileAccess.open(PC_CTRL_CFG, FileAccess.WRITE)
	if f != null:
		f.store_string(pc_scheme)
	SharedProfile.patch_profile({"pc_scheme": pc_scheme})


func _is_valid_pvp_gear(slot: String, item_id: String) -> bool:
	if item_id.is_empty():
		return false
	match slot:
		"weapon": return EquipReg.get_weapons().has(item_id)
		"head": return EquipReg.get_heads().has(item_id)
		"chest": return EquipReg.get_chests().has(item_id)
		"boots": return EquipReg.get_boots().has(item_id)
		"pet": return EquipReg.get_pets().has(item_id)
		_: return false


func _weapon_to_world_class_idx(wid: String) -> int:
	const ORDER := ["cutlass", "brass_hammer", "harpoon", "steam_rifle", "tide_staff"]
	var i: int = ORDER.find(wid)
	return i if i >= 0 else 3


func _exit_tree() -> void:
	## Always clean up engine-global Audio/Physics/WS/static overlay state when leaving PvP 3D Arena!
	_focus_muted_audio = false
	AudioServer.set_bus_mute(0, false)
	PhysicsServer3D.set_active(true)
	PhysicsServer2D.set_active(true)
	RigLoader.reset_xray_strength()
	RigLoader.clear_non_hero_caches(true)
	ShaderBank.clear_static_caches()
	OverlayDraw.reset_static_state()
	if online_ws != null and online_ws.has_method("disconnect_session"):
		online_ws.disconnect_session()


func _sync_back_to_shared_profile(nick_override: String = "") -> void:
	var wid_out: String = str(loadout.get("weapon", "cutlass"))
	var gear_out: Dictionary = {
		"weapon": wid_out,
		"head": str(loadout.get("head", "ghost_hood")),
		"chest": str(loadout.get("chest", "pirate_coat")),
		"boots": str(loadout.get("boots", "captain_boots")),
		"pet": str(loadout.get("pet", "clockwork_parrot")),
	}
	# Store PvP Arena's free-pick loadout under separate `pvp_loadout` key so returning to Open-World NEVER overwrites equipped_gear or grants free crafting unlocks!
	var upd: Dictionary = {
		"pvp_loadout": gear_out,
		"pc_scheme": pc_scheme,
		"audio_muted": bool(settings_state.get("muted", false)),
	}
	var nm_use: String = nick_override.strip_edges() if not nick_override.is_empty() else str(settings_state.get("nick", ""))
	if not nm_use.is_empty():
		upd["hero_name"] = nm_use
	SharedProfile.patch_profile(upd)


func _return_to_open_world() -> void:
	## Saves current PvP loadout/name/controls into SharedHeroProfile and returns seamlessly to Open-World!
	var loader: Node = get_node_or_null("/root/AppSceneLoader")
	if loader != null and bool(loader.get("is_loading")):
		return
	_sync_back_to_shared_profile()
	SharedProfile.skip_next_title_screen = true
	AudioServer.set_bus_mute(0, false)
	PhysicsServer3D.set_active(true)
	PhysicsServer2D.set_active(true)
	RigLoader.reset_xray_strength()
	OverlayDraw.reset_static_state()
	if online_ws != null and online_ws.has_method("disconnect_session"):
		online_ws.disconnect_session()
	if loader != null and loader.has_method("transition_to_scene"):
		loader.call("transition_to_scene", "res://scenes/world_explore_demo.tscn", "กำลังเดินทางกลับสู่หุบเขามรกต...")
	else:
		get_tree().change_scene_to_file("res://scenes/world_explore_demo.tscn")


func _apply_audio_settings() -> void:
	if audio_mgr == null:
		return
	var bgm_v: float = float(settings_state.get("bgm_vol", 0.55))
	var sfx_v: float = float(settings_state.get("sfx_vol", 0.78))
	audio_mgr.set_bgm_volume_01(bgm_v)
	audio_mgr.set_sfx_volume_01(sfx_v)
	var want_muted: bool = bool(settings_state.get("muted", false))
	if audio_mgr.muted != want_muted:
		audio_mgr.toggle_mute()
	AudioServer.set_bus_mute(0, want_muted)
	SharedProfile.patch_profile({"audio_muted": want_muted})
	_sync_mute_ui()


func _sync_mute_ui() -> void:
	var is_m: bool = (audio_mgr != null and audio_mgr.muted)
	var txt: String = "× ปิดเสียง" if is_m else "◆ เสียง"
	var col: Color = Color(1.0, 0.46, 0.44) if is_m else Color(0.46, 0.96, 0.72)
	for b in [_btn_mute, _btn_lobby_mute]:
		if b != null:
			b.text = txt
			b.add_theme_color_override("font_color", col)
			b.add_theme_stylebox_override("normal", _sb(Color(0.14, 0.08, 0.10, 0.94) if is_m else Color(0.08, 0.10, 0.18, 0.94), col * Color(0.85, 0.85, 0.85, 0.85), 2, 8))


func _on_toggle_mute() -> void:
	if audio_mgr == null:
		return
	var now_muted: bool = audio_mgr.toggle_mute()
	AudioServer.set_bus_mute(0, now_muted)
	settings_state["muted"] = now_muted
	SettingsUI.save_settings(settings_state)
	_sync_mute_ui()
	_show_toast("× ปิดเสียงทั้งหมดแล้ว" if now_muted else "◆ เปิดเสียงแล้ว", 1.8)


func _apply_loadout(ld: Dictionary) -> void:
	var prev_pet: String = str(loadout.get("pet", "clockwork_parrot"))
	loadout = ld.duplicate()
	if not loadout.has("pet") or str(loadout.get("pet", "")).is_empty():
		loadout["pet"] = prev_pet
	var wid: String = str(loadout.get("weapon", "cutlass"))
	var hid: String = str(loadout.get("head", "ghost_hood"))
	var cid: String = str(loadout.get("chest", "pirate_coat"))
	var bid: String = str(loadout.get("boots", "captain_boots"))
	var pid: String = str(loadout.get("pet", "clockwork_parrot"))
	var mid: String = MechReg.get_mech_for_weapon(wid)

	sim.craft_sim.equipped["weapon"]["item_id"] = wid
	sim.craft_sim.equipped["head"]["item_id"] = hid
	sim.craft_sim.equipped["chest"]["item_id"] = cid
	sim.craft_sim.equipped["boots"]["item_id"] = bid
	sim.craft_sim.equipped["pet"]["item_id"] = pid
	var gn: String = str(loadout.get("gender", "m"))
	sim.hero["weapon_id"] = wid
	sim.hero["gender"] = gn
	sim.hero["head_id"] = hid
	sim.hero["chest_id"] = cid
	sim.hero["boots_id"] = bid
	sim.hero["pet_id"] = pid
	sim.hero["mech_id"] = mid
	sim.sync_hero_stats_from_gear(true)
	_apply_real_profile_pvp_stats()
	_rebuild_local_hero_3d(wid, hid, cid, bid, mid, gn)
	_refresh_hotbar_labels()


func _apply_real_profile_pvp_stats() -> void:
	## Unified Open-World + Online PvP Power Scale:
	## Uses the player's REAL Level, RO Stats, Forge +Plus & Weapon Mastery while keeping ALL PvP balance guardrails active!
	var wid: String = str(loadout.get("weapon", "cutlass"))
	var hid: String = str(loadout.get("head", "ghost_hood"))
	var cid: String = str(loadout.get("chest", "pirate_coat"))
	var bid: String = str(loadout.get("boots", "captain_boots"))
	var pid: String = str(loadout.get("pet", "clockwork_parrot"))
	var st: Dictionary = EquipReg.compute_loadout_stats(wid, hid, cid, bid, 1, 0, pid)
	var bonus_lvs: int = maxi(0, _prof_lv - 1)
	var rb: Dictionary = sim.get_hero_ro_bonuses()
	var ro_dmg_m: float = float(rb["magic_dmg_mult"]) if wid == "tide_staff" else (float(rb["ranged_dmg_mult"]) if wid == "steam_rifle" else (maxf(float(rb["melee_dmg_mult"]), float(rb["ranged_dmg_mult"])) if wid == "harpoon" else float(rb["melee_dmg_mult"])))
	var ro_hp_m: float = float(rb["hp_mult"])
	var eq_map: Dictionary = {"weapon": wid, "head": hid, "chest": cid, "boots": bid, "pet": pid}
	var m_tot: Dictionary = MasteryData.compute_loadout_totals(_prof_gear_mastery, eq_map)
	var extra_hp_lv: int = int(round(float(bonus_lvs * 26 + _prof_aplus * 55) * EquipReg.GLOBAL_STAT_SCALE * ro_hp_m))
	var base_hp_ro: int = int(round(float(int(st["max_hp"])) * ro_hp_m))
	var real_mhp: int = clampi(int(round(float(base_hp_ro + extra_hp_lv) * (1.0 + float(m_tot["hp_pct"])))), 250, 9500)
	var base_dmg: float = float(st["dmg"]) * ro_dmg_m + float(bonus_lvs) * 2.8 * EquipReg.GLOBAL_STAT_SCALE * ro_dmg_m
	var real_dmg: float = base_dmg * (1.0 + float(_prof_wplus) * 0.10) * (1.0 + float(m_tot["dmg_pct"]))
	var real_arm: float = clampf(float(st["armor"]) + float(rb["armor_add"]) + float(bonus_lvs) * 0.75 + float(_prof_aplus) * 4.0 + float(m_tot["armor_add"]), 10.0, 180.0)
	var aspd_m: float = float(rb["aspd_mult"]) * (1.0 + float(m_tot["aspd_pct"]))
	sim.hero["lv"] = _prof_lv
	sim.hero["pvp_eq_lv"] = _prof_lv
	sim.hero["pvp_equalized"] = false
	sim.hero["gear_tier"] = 1
	sim.hero["gear_plus"] = _prof_wplus
	sim.hero["plus_lv"] = _prof_wplus
	sim.hero["forge_lv"] = _prof_wplus
	sim.hero["tier"] = 1
	sim.hero["max_hp"] = real_mhp
	sim.hero["hp"] = real_mhp
	sim.hero["dmg"] = real_dmg
	sim.hero["armor"] = real_arm
	sim.hero["move_spd"] = float(st.get("move_spd", 5.8)) * float(rb["move_spd_mult"]) * (1.0 + float(m_tot["move_pct"])) * PVP_MOVE_SPD_MULT
	sim.hero["crit_chance"] = float(st.get("crit_chance", 0.12))
	sim.hero["cdr"] = float(st.get("cdr", 0.0))
	sim.hero["aspd_mult"] = aspd_m
	sim.hero["atk_cd_base"] = maxf(0.34, float(st["atk_cd"]) / maxf(0.5, aspd_m))
	sim.hero["atk_range"] = float(st["atk_range"])
	sim.hero["is_ranged"] = bool(st["is_ranged"])
	sim.hero["stand_time"] = float(st["stand_time"]) * float(rb["stand_trim_mult"])
	sim.hero["mastery_crit_add"] = float(m_tot["crit_add"])
	sim.hero["mastery_cdr_add"] = float(m_tot["cdr_add"])
	sim.hero["mastery_mech_gain_pct"] = float(m_tot["mech_gain_pct"])
	sim.hero["mastery_mech_dur_pct"] = float(m_tot["mech_dur_pct"])


func _rebuild_local_hero_3d(wid: String, hid: String, cid: String, bid: String, mid: String, gn: String = "m") -> void:
	var hk: String = "%s|%s|%s|%s|%s" % [wid, gn, hid, cid, bid]
	if hk != _hero_hkey:
		if not hero_human_pack.is_empty() and hero_human_pack.has("root"):
			(hero_human_pack["root"] as Node3D).queue_free()
		var arch: String = RigLoader.get_hero_archetype(wid, gn)
		hero_human_pack = RigLoader.build_hero_rig(arch, wid, 0, hid, cid, bid, true, false)
		if not hero_human_pack.is_empty() and hero_human_pack.has("root"):
			var hr_nd: Node3D = hero_human_pack["root"] as Node3D
			hero_anchor.add_child(hr_nd)
			_hero_xray_mat = RigLoader.apply_hero_xray_silhouette(hr_nd)
			_last_arena_xray_attached = -1
		_hero_hkey = hk
	if mid != _hero_mkey:
		if not hero_mech_pack.is_empty() and hero_mech_pack.has("root"):
			(hero_mech_pack["root"] as Node3D).queue_free()
		hero_mech_pack = RigLoader.build_mech_rig(mid, 0, 0, true)
		if not hero_mech_pack.is_empty() and hero_mech_pack.has("root"):
			var mr: Node3D = hero_mech_pack["root"] as Node3D
			# Micro-scale 3-frame GPU prewarm so GLES3 compiles Mech skinned+outline+X-Ray shaders BEFORE first mid-combat [R]!
			mr.visible = true
			mr.scale = Vector3(0.001, 0.001, 0.001)
			hero_anchor.add_child(mr)
			_hero_xray_mat = RigLoader.apply_hero_xray_silhouette(mr)
			_last_arena_xray_attached = -1
			WorldPerfProfile.apply_outline_budget_to_subtree(mr, WorldPerfProfile.char_outline_enabled)
			_mech_gpu_prewarm_f = 3
			if hero_transform_pillar != null and is_instance_valid(hero_transform_pillar) and _transform_pillar_mat != null:
				_transform_pillar_mat.albedo_color = Color(0.40, 0.92, 1.0, 0.002)
				hero_transform_pillar.visible = true
		_hero_mkey = mid
	var pid: String = str(loadout.get("pet", "clockwork_parrot"))
	if pid != _hero_pkey:
		if pet_node_3d != null and is_instance_valid(pet_node_3d):
			pet_node_3d.queue_free()
		pet_node_3d = RigLoader.build_pet_3d(pid)
		pet_node_3d.scale = Vector3(ENTITY_SCALE_3D, ENTITY_SCALE_3D, ENTITY_SCALE_3D)
		entities_root.add_child(pet_node_3d)
		_hero_pkey = pid


func _sync_spectator_hud() -> void:
	var is_spec: bool = (not in_lobby) and online_ws != null and online_ws.my_spectator
	_prev_spec_hud_on = is_spec
	var mob_active: bool = (mobile_rov != null and mobile_rov.active_mobile_mode)
	if _tl_box != null:
		_tl_box.visible = not is_spec
	if _bot_pc_bar != null:
		_bot_pc_bar.visible = (not is_spec) and (not mob_active)
	if _buff_strip_vbox != null:
		_buff_strip_vbox.visible = not is_spec
	if _spec_exit_btn != null:
		_spec_exit_btn.visible = is_spec
	if mobile_rov != null:
		mobile_rov.set_spectator_mode(is_spec)


func _set_lobby_visible(show: bool) -> void:
	in_lobby = show
	if _lobby_refs.has("root"):
		(_lobby_refs["root"] as Control).visible = show
	if _hud_root != null:
		_hud_root.visible = not show
	if mobile_rov != null:
		mobile_rov.visible = (not show) and mobile_rov.active_mobile_mode
	if _gvg_hud_refs.has("root"):
		(_gvg_hud_refs["root"] as Control).visible = not show
	_sync_spectator_hud()
	_clear_all_held_inputs()


func _release_stuck_movement_keys() -> void:
	## Clears stuck Windows/Godot physical key states after Alt+Tab focus switch!
	const MOVE_KEYS: Array[int] = [KEY_W, KEY_A, KEY_S, KEY_D, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_Q, KEY_E, KEY_C, KEY_SHIFT, KEY_SPACE]
	for k in MOVE_KEYS:
		if Input.is_physical_key_pressed(k) or Input.is_key_pressed(k):
			var ev := InputEventKey.new()
			ev.keycode = k
			ev.physical_keycode = k
			ev.pressed = false
			ev.echo = false
			Input.parse_input_event(ev)
	Input.flush_buffered_events()


func _set_hero_move_target(pos: Vector2) -> void:
	if sim == null or sim.hero.is_empty():
		return
	sim.hero["move_target"] = pos
	sim.hero["has_move_target"] = (pos.x >= 0.0 and pos.y >= 0.0)


func _clear_all_held_inputs() -> void:
	lmb_walk_held = false
	rmb_walk_held = false
	_lmb_atk_held = false
	_mobile_atk_held = false
	_chase_attack_pid = 0
	_last_wasd_dir = Vector2.ZERO
	_last_wasd_t = 0.0
	_cancel_aiming()
	if sim != null:
		sim.auto_attack_uid = -1
		if not sim.hero.is_empty():
			_set_hero_move_target(Vector2(-1.0, -1.0))
	if mobile_rov != null:
		mobile_rov._reset_all_touches()
		mobile_rov.queue_redraw()
	_release_stuck_movement_keys()


func _sync_safe_area_layout() -> void:
	if get_viewport() == null:
		return
	var vp_sz: Vector2 = get_viewport().get_visible_rect().size
	var is_mob_sa: bool = (mobile_rov != null and mobile_rov.active_mobile_mode) or is_mobile_device
	var ins: Dictionary = MobileRovScript.get_web_safe_insets(vp_sz, is_mob_sa)
	var sl: float = float(ins.get("left", 0.0)) if is_mob_sa else 0.0
	var sr: float = float(ins.get("right", 0.0)) if is_mob_sa else 0.0
	var st: float = float(ins.get("top", 0.0)) if is_mob_sa else 0.0
	var sb: float = float(ins.get("bottom", 0.0)) if is_mob_sa else 0.0
	if _tl_box != null:
		_tl_box.position = Vector2(12.0 + sl, 10.0 + st)
	if _tr_bar != null:
		_tr_bar.offset_left = -360.0 - sr
		_tr_bar.offset_right = -10.0 - sr
		_tr_bar.offset_top = 10.0 + st
		_tr_bar.offset_bottom = 42.0 + st
	if _tr_menu_drawer != null:
		_tr_menu_drawer.offset_left = -168.0 - sr
		_tr_menu_drawer.offset_right = -10.0 - sr
		_tr_menu_drawer.offset_top = 48.0 + st
		_tr_menu_drawer.offset_bottom = 264.0 + st
	if _buff_strip_vbox != null:
		if is_mob_sa:
			# Mobile: Horizontal row cleanly below Top-Left HP box -> 100% clear of [X ยกเลิก], Dash & Menu Drawer!
			_buff_strip_vbox.vertical = false
			_buff_strip_vbox.anchor_left = 0.0; _buff_strip_vbox.anchor_right = 0.0
			_buff_strip_vbox.offset_left = 12.0 + sl
			_buff_strip_vbox.offset_right = 340.0 + sl
			_buff_strip_vbox.offset_top = 82.0 + st
			_buff_strip_vbox.offset_bottom = 124.0 + st
			for sl_b in _buff_strip_slots:
				(sl_b["panel"] as Panel).custom_minimum_size = Vector2(38, 38)
				(sl_b["icon"] as TextureRect).position = Vector2(4, 3); (sl_b["icon"] as TextureRect).size = Vector2(30, 30)
				(sl_b["lbl"] as Label).position = Vector2(0, 21); (sl_b["lbl"] as Label).size = Vector2(38, 16)
		else:
			_buff_strip_vbox.vertical = true
			_buff_strip_vbox.anchor_left = 1.0; _buff_strip_vbox.anchor_right = 1.0
			_buff_strip_vbox.offset_right = -10.0 - sr
			_buff_strip_vbox.offset_left = -64.0 - sr
			_buff_strip_vbox.offset_top = 56.0 + st
			_buff_strip_vbox.offset_bottom = 440.0 + st
			for sl_b in _buff_strip_slots:
				(sl_b["panel"] as Panel).custom_minimum_size = Vector2(46, 46)
				(sl_b["icon"] as TextureRect).position = Vector2(5, 4); (sl_b["icon"] as TextureRect).size = Vector2(36, 36)
				(sl_b["lbl"] as Label).position = Vector2(1, 26); (sl_b["lbl"] as Label).size = Vector2(44, 18)
	if _gvg_hud_refs.has("root") and _gvg_hud_refs["root"] != null:
		var gr: Control = _gvg_hud_refs["root"] as Control
		gr.offset_top = 6.0 + st; gr.offset_bottom = 52.0 + st
	if _kill_banner_refs.has("root") and _kill_banner_refs["root"] != null:
		var kr: Control = _kill_banner_refs["root"] as Control
		kr.offset_top = 60.0 + st; kr.offset_bottom = 106.0 + st
	if _lbl_toast != null:
		_lbl_toast.offset_top = 114.0 + st; _lbl_toast.offset_bottom = 146.0 + st
	if _bot_pc_bar != null:
		var pc_sb: float = sb if (OS.has_feature("ios") or OS.has_feature("android")) else 0.0
		_bot_pc_bar.offset_top = -94.0 - pc_sb
		_bot_pc_bar.offset_bottom = -8.0 - pc_sb
	if _spec_exit_btn != null:
		_spec_exit_btn.offset_top = -54.0 - sb
		_spec_exit_btn.offset_bottom = -16.0 - sb
	if _lobby_refs.has("apply_viewport_layout") and (_lobby_refs["apply_viewport_layout"] is Callable):
		(_lobby_refs["apply_viewport_layout"] as Callable).call(vp_sz.x, sl, sr, st, sb)
	if mobile_rov != null:
		mobile_rov.set_safe_insets(ins)
		_sync_mobile_extra_rects()


func _sync_mobile_extra_rects() -> void:
	if mobile_rov == null:
		return
	var ex_r: Array[Rect2] = []
	for ctrl in [_tl_box, _tr_bar, _tr_menu_btn, _tr_menu_drawer, _btn_mech_r, _spec_exit_btn, _ws_wait_overlay]:
		if ctrl != null and ctrl.is_visible_in_tree():
			ex_r.append((ctrl as Control).get_global_rect().grow(6.0))
	mobile_rov.extra_ui_rects = ex_r


func _resolve_locked_sim_proxy_uid() -> int:
	var lk_u: Dictionary = get_locked_target_unit()
	if lk_u.is_empty():
		return -1
	if lk_u.has("peer_id"):
		var pid: int = int(lk_u.get("peer_id", 0))
		return 500000 + absi(pid) * 2 + (1 if pid < 0 else 0)
	return int(lk_u.get("uid", -1))


func _find_nearest_enemy_info(max_r: float) -> Dictionary:
	var hpos: Vector2 = sim.hero["pos"] as Vector2
	var cur_lk: Dictionary = get_locked_target_unit()
	if not cur_lk.is_empty():
		var lp_c: Vector2 = cur_lk["pos"] as Vector2
		if hpos.distance_squared_to(lp_c) <= max_r * max_r:
			return {"found": true, "pos": lp_c, "uid": int(cur_lk.get("uid", -1))}
	var best_d2: float = max_r * max_r
	var best_p: Vector2 = Vector2.ZERO
	var best_uid: int = -1
	if online_ws != null:
		for rp_v in online_ws.remote_players.values():
			var rp: Dictionary = rp_v as Dictionary
			if not bool(rp.get("alive", true)) or float(rp.get("buff_vanish_t", 0.0)) > 0.0 or not online_ws.is_remote_enemy(rp):
				continue
			if online_ws.is_remote_hidden_in_bush(rp, hpos):
				continue
			var pp: Vector2 = rp["pos"] as Vector2
			var d2: float = hpos.distance_squared_to(pp)
			if d2 < best_d2:
				best_d2 = d2; best_p = pp; best_uid = int(rp.get("uid", -1))
	else:
		for px in sim.online_pvp_proxies:
			var pp2: Vector2 = px["pos"] as Vector2
			var d2_2: float = hpos.distance_squared_to(pp2)
			if d2_2 < best_d2:
				best_d2 = d2_2; best_p = pp2
				best_uid = 9000 + int(px.get("net_peer_id", -1)) if px.has("net_peer_id") else int(px.get("uid", -1))
	if best_uid >= 0:
		locked_target_uid = best_uid
		_lock_was_auto = true
		return {"found": true, "pos": best_p, "uid": best_uid}
	return {"found": false, "pos": hpos + Vector2(cos(float(sim.hero["facing"])), sin(float(sim.hero["facing"]))) * 4.0, "uid": -1}


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		_window_focused = false
		_clear_all_held_inputs()
		if not AudioServer.is_bus_mute(0):
			AudioServer.set_bus_mute(0, true)
			_focus_muted_audio = true
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		var foc_p: Control = get_viewport().gui_get_focus_owner() if get_viewport() != null else null
		if foc_p is LineEdit:
			foc_p.release_focus()
			DisplayServer.virtual_keyboard_hide()
			return
		if _settings_refs.has("root") and (_settings_refs["root"] as Control).visible:
			(_settings_refs["root"] as Control).visible = false
			return
		if _pc_keys_modal != null and _pc_keys_modal.visible:
			_pc_keys_modal.visible = false
			return
		if not in_lobby:
			_request_enter_lobby()
		else:
			_return_to_open_world()
		return
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_WM_WINDOW_FOCUS_IN or what == NOTIFICATION_APPLICATION_RESUMED:
		_window_focused = true
		_clear_all_held_inputs()
		if _focus_muted_audio:
			_focus_muted_audio = false
			if not bool(settings_state.get("muted", false)):
				AudioServer.set_bus_mute(0, false)


func _on_lobby_loadout_changed(ld: Dictionary) -> void:
	_apply_loadout(ld)
	_sync_back_to_shared_profile()
	if audio_mgr != null:
		audio_mgr.play_sfx("ui_click")


func _on_lobby_enter_pvp(nick: String, ld: Dictionary = {}) -> void:
	if not ld.is_empty():
		_apply_loadout(ld)
	var clean_nick: String = nick.strip_edges()
	if clean_nick.is_empty():
		clean_nick = str(settings_state.get("nick", "อัศวิน"))
	settings_state["nick"] = clean_nick
	SettingsUI.save_settings(settings_state)
	_sync_back_to_shared_profile(clean_nick)
	sim.hero["name_th"] = clean_nick
	_set_lobby_visible(false)
	target_zoom = CAM_ZOOM_MOB_DEF if is_mobile_device else CAM_ZOOM_PC_DEF
	if audio_mgr != null:
		audio_mgr.play_sfx("portal_warp")
		audio_mgr.play_bgm("custom_battle" if audio_mgr.has_custom_battle_bgm() else "pvp_siege")
	if online_ws != null:
		online_ws.join_playtest_arena(clean_nick, false, sim.hero)
		sim.hero["pos"] = online_ws.get_my_gvg_base()
		sim.hero["iframe_t"] = 2.5
	_sync_spectator_hud()
	_show_toast("» เข้าสู่สนามรบ 3D PvP 10v10 (พลังจริง Lv.%d · กติกาสมดุล PvP เต็มรูปแบบ)!" % _prof_lv, 3.2)


func _on_lobby_watch_bots(nick: String, ld: Dictionary = {}) -> void:
	if not ld.is_empty():
		_apply_loadout(ld)
	var clean_nick: String = nick.strip_edges()
	if clean_nick.is_empty():
		clean_nick = str(settings_state.get("nick", "ผู้ชม"))
	settings_state["nick"] = clean_nick
	SettingsUI.save_settings(settings_state)
	_set_lobby_visible(false)
	target_zoom = CAM_ZOOM_SPEC_MAX
	sim.hero["pos"] = GvgArenaBuilder.FLAG_POS
	if audio_mgr != null:
		audio_mgr.play_sfx("portal_warp")
		audio_mgr.play_bgm("custom_battle" if audio_mgr.has_custom_battle_bgm() else "pvp_siege")
	if online_ws != null:
		online_ws.join_playtest_arena(clean_nick, true)
	_sync_spectator_hud()
	var spec_hint: String = "◆ โหมดชมศึก 10v10 — ใช้จอยซ้ายเลื่อนกล้อง / จีบนิ้วซูมชมอิสระ!" if is_mobile_device else "◆ โหมดชมศึก 10v10 — ใช้ WASD เลื่อนกล้อง / ลูกกลิ้งซูมชมอิสระ!"
	_show_toast(spec_hint, 3.6)


func _on_open_settings() -> void:
	_clear_all_held_inputs()
	if _settings_refs.has("root"):
		(_settings_refs["root"] as Control).visible = true


func _on_open_pc_keys() -> void:
	_clear_all_held_inputs()
	if _pc_keys_modal != null:
		_pc_keys_modal.visible = true


func _on_settings_applied(st: Dictionary) -> void:
	settings_state = st.duplicate()
	SettingsUI.save_settings(settings_state)
	_apply_audio_settings()
	if mobile_rov != null:
		mobile_rov.set_user_scales(float(settings_state.get("btn_scale", 1.0)), float(settings_state.get("joy_scale", 1.0)))


func _on_toggle_mobile_controls(want_mob: Variant = null) -> void:
	if mobile_rov == null:
		return
	var en: bool = (bool(want_mob) if want_mob != null else (not mobile_rov.active_mobile_mode))
	mobile_rov.set_mobile_mode(en)
	SharedProfile.patch_profile({"touch_ui_override": "touch" if en else "pc"})
	if _bot_pc_bar != null:
		_bot_pc_bar.visible = (not en) and (not _prev_spec_hud_on)
	if _lobby_refs.has("btn_pc_keys") and _lobby_refs["btn_pc_keys"] != null:
		(_lobby_refs["btn_pc_keys"] as Control).visible = not en
	mobile_rov.visible = en and (not in_lobby)
	_sync_safe_area_layout()
	_show_toast("เปิดปุ่มมือถือ RoV (7 ปุ่ม)" if en else "สลับเป็นแถบปุ่ม PC (7 ปุ่ม)", 2.2)


func _open_gfx_modal() -> void:
	if _gfx_modal == null:
		return
	if _gfx_modal.visible:
		_gfx_modal.close_modal()
	else:
		_gfx_modal.open_modal(_gfx_cfg)


func _on_gfx_settings_changed(new_cfg: Dictionary) -> void:
	_apply_pvp_gfx_settings(new_cfg, true)


func _apply_pvp_gfx_settings(new_cfg: Dictionary, update_zoom: bool = true) -> void:
	_gfx_cfg = WorldPerfProfile.normalize_gfx_settings(new_cfg)
	var qt: int = clampi(int(_gfx_cfg["quality_tier"]), 0, 4)
	Gfx5Tier.apply_tier(get_tree(), world_env, sun_light, qt, _gfx_cfg)
	settings_state["gfx_hq"] = (qt >= 2)
	var lite_vfx: bool = (qt <= 1) or WorldPerfProfile.vfx_dim_others_enabled
	if skill_vfx_3d != null:
		skill_vfx_3d.force_lite_vfx = lite_vfx
		skill_vfx_3d.mobile_cool_vfx = lite_vfx
	if mobile_rov != null:
		mobile_rov.lite_draw_mode = (qt <= 1)
		var sp_f: Dictionary = SharedProfile.load_profile()
		if sp_f.has("font_large_mode") and mobile_rov.has_method("set_font_scale"):
			mobile_rov.set_font_scale(1.20 if bool(sp_f["font_large_mode"]) else 1.00)
	var show_blobs: bool = (WorldPerfProfile.shadow_mode_active >= WorldPerfProfile.ShadowMode.BLOB)
	if hero_anchor != null:
		if WorldPerfProfile.char_outline_enabled:
			RigLoader.ensure_subtree_char_outlines(hero_anchor)
		WorldPerfProfile.apply_outline_budget_to_subtree(hero_anchor, WorldPerfProfile.char_outline_enabled)
		WorldPerfProfile.apply_blob_shadows_to_subtree(hero_anchor, show_blobs)
	for rn_d in _remote_player_nodes.values():
		var ra: Node = (rn_d as Dictionary).get("anchor", null) as Node
		if ra != null:
			if WorldPerfProfile.char_outline_enabled:
				RigLoader.ensure_subtree_char_outlines(ra)
			WorldPerfProfile.apply_outline_budget_to_subtree(ra, WorldPerfProfile.char_outline_enabled)
			WorldPerfProfile.apply_blob_shadows_to_subtree(ra, show_blobs)
	if update_zoom and not (online_ws != null and online_ws.my_spectator):
		target_zoom = clampf((6.50 if is_mobile_device else 6.80) + (1.25 if bool(_gfx_cfg["camera_high"]) else 0.0), CAM_ZOOM_MIN, CAM_ZOOM_MAX)
	if _fps_hud_pill != null:
		_fps_hud_pill.visible = WorldPerfProfile.show_fps_enabled
	if world_env != null and world_env.environment != null:
		world_env.environment.fog_enabled = false
		world_env.environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
		world_env.environment.tonemap_exposure = 1.00


func _on_cycle_graphics_tier() -> void:
	_open_gfx_modal()


func _on_pinch_zoom(scale_ratio: float) -> void:
	var max_z: float = CAM_ZOOM_SPEC_MAX if (online_ws != null and online_ws.my_spectator) else CAM_ZOOM_MAX
	target_zoom = clampf(target_zoom * scale_ratio, CAM_ZOOM_MIN, max_z)


func _on_trigger_mech_transform() -> void:
	if in_lobby or (online_ws != null and online_ws.my_spectator):
		return
	if sim.trigger_hero_mech_transform():
		_cancel_aiming()


func _show_toast(msg: String, dur: float = 2.8) -> void:
	if _lbl_toast != null:
		_lbl_toast.text = msg
		_lbl_toast.modulate.a = 1.0
	_toast_t = dur


func _mouse_to_sim_ground(screen_pos: Vector2) -> Vector2:
	if cam == null:
		return sim.hero["pos"] as Vector2
	var ro: Vector3 = cam.project_ray_origin(screen_pos)
	var rd: Vector3 = cam.project_ray_normal(screen_pos)
	if absf(rd.y) < 0.0001:
		return sim.hero["pos"] as Vector2
	var t_hit: float = -ro.y / rd.y
	var wp: Vector3 = ro + rd * t_hit
	return OverlayDraw.world_to_sim(wp)


func _read_iso_wasd() -> Vector2:
	if in_lobby or not _window_focused:
		return Vector2.ZERO
	if not OS.has_feature("web") and not DisplayServer.window_is_focused():
		return Vector2.ZERO
	if mobile_rov != null and mobile_rov.active_mobile_mode and mobile_rov.joy_vector.length_squared() > 0.01:
		var jv: Vector2 = mobile_rov.joy_vector
		return _screen_vec_to_sim_dir(jv)
	var sx: float = 0.0
	var sy: float = 0.0
	# In MOBA mode, W/D are Skill 2 / Potion — keep Arrow keys active while RMB steers movement; always allow WASD in Spectator!
	if pc_scheme != "moba" or (online_ws != null and online_ws.my_spectator):
		if Input.is_physical_key_pressed(KEY_A): sx -= 1.0
		if Input.is_physical_key_pressed(KEY_D): sx += 1.0
		if Input.is_physical_key_pressed(KEY_W): sy -= 1.0
		if Input.is_physical_key_pressed(KEY_S): sy += 1.0
	if Input.is_physical_key_pressed(KEY_LEFT): sx -= 1.0
	if Input.is_physical_key_pressed(KEY_RIGHT): sx += 1.0
	if Input.is_physical_key_pressed(KEY_UP): sy -= 1.0
	if Input.is_physical_key_pressed(KEY_DOWN): sy += 1.0
	if absf(sx) < 0.01 and absf(sy) < 0.01:
		return Vector2.ZERO
	return _screen_vec_to_sim_dir(Vector2(sx, sy).normalized())


func _screen_vec_to_sim_dir(sv: Vector2) -> Vector2:
	if sv.length_squared() < 0.002:
		return Vector2.ZERO
	# True Ray-to-Ground Projection (0.000 deg error — matches iron_crypt_main.gd 1:1!)
	if cam != null and sim != null and not sim.hero.is_empty():
		var hpos: Vector2 = sim.hero["pos"] as Vector2
		var hpos3: Vector3 = OverlayDraw.sim_to_3d(hpos, 0.0)
		if not cam.is_position_behind(hpos3):
			var hero_sc: Vector2 = cam.unproject_position(hpos3)
			var tip_sc: Vector2 = hero_sc + sv.normalized() * 140.0
			var hit_sim: Vector2 = _mouse_to_sim_ground(tip_sc)
			var dv: Vector2 = hit_sim - hpos
			if dv.length_squared() > 0.0004:
				return dv.normalized()
	var yaw: float = deg_to_rad(CAM_YAW_DEG)
	var right_w := Vector2(cos(yaw), -sin(yaw))
	var down_w := Vector2(sin(yaw), cos(yaw))
	var v: Vector2 = right_w * sv.x + down_w * sv.y
	return v.normalized() if v.length_squared() > 0.0001 else Vector2.ZERO


func _find_nearest_enemy_pos(max_r: float) -> Vector2:
	var hpos: Vector2 = sim.hero["pos"] as Vector2
	var best_p: Vector2 = hpos + Vector2(cos(float(sim.hero["facing"])), sin(float(sim.hero["facing"]))) * 4.0
	# Preserve valid manual/auto locked enemy within range instead of wiping lock with proxy UID!
	var cur_lk: Dictionary = get_locked_target_unit()
	if not cur_lk.is_empty():
		var lp_c: Vector2 = cur_lk["pos"] as Vector2
		if hpos.distance_squared_to(lp_c) <= max_r * max_r:
			return lp_c
	var best_d2: float = max_r * max_r
	var best_uid: int = -1
	if online_ws != null:
		for rp_v in online_ws.remote_players.values():
			var rp: Dictionary = rp_v as Dictionary
			if not bool(rp.get("alive", true)) or float(rp.get("buff_vanish_t", 0.0)) > 0.0 or not online_ws.is_remote_enemy(rp):
				continue
			if online_ws.is_remote_hidden_in_bush(rp, hpos):
				continue
			var pp: Vector2 = rp["pos"] as Vector2
			var d2: float = hpos.distance_squared_to(pp)
			if d2 < best_d2:
				best_d2 = d2
				best_p = pp
				best_uid = int(rp.get("uid", -1))
	else:
		for px in sim.online_pvp_proxies:
			var pp2: Vector2 = px["pos"] as Vector2
			var d2_2: float = hpos.distance_squared_to(pp2)
			if d2_2 < best_d2:
				best_d2 = d2_2
				best_p = pp2
				best_uid = 9000 + int(px.get("net_peer_id", -1)) if px.has("net_peer_id") else int(px.get("uid", -1))
	if best_uid >= 0:
		locked_target_uid = best_uid
		_lock_was_auto = true
	return best_p


func _on_hotbar_slot_clicked(slot_idx: int) -> void:
	if in_lobby or (online_ws != null and online_ws.my_spectator):
		return
	var aim_p: Vector2 = _find_nearest_enemy_pos(12.0)
	if slot_idx == -1:
		sim.trigger_hero_normal_attack(aim_p)
	elif slot_idx == 5:
		var d_dir: Vector2 = _last_wasd_dir if _last_wasd_t > 0.0 else Vector2(cos(float(sim.hero["facing"])), sin(float(sim.hero["facing"])))
		sim.trigger_hero_skill(5, (sim.hero["pos"] as Vector2) + d_dir * 4.0, 0.0)
	else:
		sim.trigger_hero_skill(slot_idx, aim_p, 0.0)


func _on_mobile_skill_pressed(slot_idx: int) -> void:
	if in_lobby or (online_ws != null and online_ws.my_spectator):
		return
	if slot_idx == 4:
		sim.trigger_hero_skill(4, sim.hero["pos"] as Vector2, 0.0)
		return
	if slot_idx == 6:
		sim.trigger_hero_skill(6, sim.hero["pos"] as Vector2, 0.0)
		return
	if slot_idx == 5:
		var d_dir: Vector2 = _screen_vec_to_sim_dir(mobile_rov.joy_vector) if mobile_rov.joy_vector.length_squared() > 0.04 else (_last_wasd_dir if _last_wasd_t > 0.0 else Vector2(cos(float(sim.hero["facing"])), sin(float(sim.hero["facing"]))))
		sim.trigger_hero_skill(5, (sim.hero["pos"] as Vector2) + d_dir * 4.0, 0.0)
		return
	_start_aiming(slot_idx, -1, -1, true)


func _on_mobile_skill_drag(slot_idx: int, drag_dir: Vector2) -> void:
	if aiming_slot != slot_idx:
		return
	if drag_dir.length_squared() > 0.025:
		_mobile_manual_drag = true
		_mobile_drag_mag = clampf(drag_dir.length(), 0.25, 1.0)
		_mobile_aim_dir = _screen_vec_to_sim_dir(drag_dir)
	else:
		# Thumb returned inside center deadzone -> cleanly reset back to smart auto-aim!
		_mobile_manual_drag = false
		_mobile_drag_mag = 0.0


func _on_mobile_skill_released(slot_idx: int, drag_dir: Vector2, cancelled: bool) -> void:
	if in_lobby or (online_ws != null and online_ws.my_spectator):
		_cancel_aiming()
		return
	if cancelled:
		_cancel_aiming()
		return
	if slot_idx == 4:
		sim.trigger_hero_skill(4, sim.hero["pos"] as Vector2, 0.0)
		return
	if slot_idx == 6:
		sim.trigger_hero_skill(6, sim.hero["pos"] as Vector2, 0.0)
		return
	if aiming_slot == slot_idx:
		if drag_dir.length_squared() > 0.02:
			_mobile_manual_drag = true
			_mobile_drag_mag = clampf(drag_dir.length(), 0.25, 1.0)
			_mobile_aim_dir = _screen_vec_to_sim_dir(drag_dir)
		_release_aiming()


func _start_aiming(slot_idx: int, key_c: int, mouse_b: int, is_mob: bool) -> void:
	if in_lobby or (online_ws != null and online_ws.my_spectator) or not bool(sim.hero.get("alive", true)):
		return
	# Flush previously held skill on fast Q -> E / RMB -> Shift key rollover so combos NEVER eat Skill 1!
	if aiming_slot >= 0 and aiming_slot != slot_idx:
		_release_aiming()
	# Prevent ghost charge ring on deep cooldown, while feeding CombatSim's 0.22s CD / 0.24s Stun Input Buffer!
	var cds: Array = sim.hero.get("skill_cds", [])
	var cd_rem: float = float(cds[slot_idx]) if (slot_idx >= 0 and slot_idx < cds.size()) else 0.0
	var st_rem: float = float(sim.hero.get("stun_t", 0.0))
	if cd_rem > 0.05 or st_rem > 0.02:
		if cd_rem <= 0.22 and st_rem <= 0.24:
			var buf_aim: Vector2 = _find_nearest_enemy_pos(9.5) if is_mob else _mouse_to_sim_ground(get_viewport().get_mouse_position())
			sim.trigger_hero_skill(slot_idx, buf_aim, 0.0)
		if mobile_rov != null and mobile_rov.has_method("clear_skill_touch"):
			mobile_rov.clear_skill_touch()
		return
	aiming_slot = slot_idx
	aiming_charge_t = 0.0
	aiming_hold_total_t = 0.0
	aiming_stage1_chimed = false
	aiming_full_chimed = false
	aiming_key_code = key_c
	aiming_mouse_btn = mouse_b
	_mobile_aim_active = is_mob
	_mobile_manual_drag = false
	_mobile_drag_mag = 0.0
	_mobile_aim_dist = 4.5
	sim.hero["charging_slow"] = (slot_idx <= 1)
	if is_mob:
		var near_p: Vector2 = _find_nearest_enemy_pos(9.5)
		var dv: Vector2 = near_p - (sim.hero["pos"] as Vector2)
		if dv.length_squared() > 0.01:
			_mobile_aim_dir = dv.normalized()
			_mobile_aim_dist = clampf(dv.length(), 0.8, 9.5)
		else:
			_mobile_aim_dir = Vector2(cos(float(sim.hero["facing"])), sin(float(sim.hero["facing"])))
	# Show skill name overhead IMMEDIATELY on press (and hold continuously throughout charge!) + broadcast online cast_bar!
	var sks_a: Array = sim.get_active_skills_for_unit(sim.hero)
	if slot_idx >= 0 and slot_idx < sks_a.size():
		var sk_nm_a: String = str((sks_a[slot_idx] as Dictionary).get("name_th", "")).replace(" (ไม่พุ่ง)", "").strip_edges()
		if not sk_nm_a.is_empty():
			var in_m_a: bool = float(sim.hero.get("mech_active_t", 0.0)) > 0.0
			sim._set_skill_shout(sim.hero, sk_nm_a, Color.WHITE, 1.35)
			sim.hero["_shout_net_sent"] = true
			if online_ws != null and online_ws.is_connected_online:
				var hp_cb: Vector2 = sim.hero["pos"] as Vector2
				online_ws.broadcast_skill_vfx("cast_bar", hp_cb, hp_cb, 0.0, Color.WHITE, in_m_a, sk_nm_a)


func _cancel_aiming(clear_shout: bool = true) -> void:
	aiming_slot = -1
	aiming_charge_t = 0.0
	aiming_hold_total_t = 0.0
	aiming_key_code = -1
	aiming_mouse_btn = -1
	_mobile_aim_active = false
	_mobile_manual_drag = false
	_mobile_drag_mag = 0.0
	if mobile_rov != null and mobile_rov.has_method("clear_skill_touch"):
		mobile_rov.clear_skill_touch()
	if sim != null:
		sim.hero["charging_slow"] = false
		sim.hero["charge_ratio"] = 0.0
		if clear_shout:
			sim.hero["skill_shout_t"] = 0.0
	if _aura_charge_mi != null:
		_aura_charge_mi.visible = false
	if hero_aim_3d != null:
		hero_aim_3d.visible = false


func _release_aiming() -> void:
	if aiming_slot < 0:
		return
	var sl: int = aiming_slot
	var max_c: float = DASH_CHARGE_MAX_SEC if sl == 5 else CHARGE_MAX_SEC
	var ch_r: float = clampf(aiming_charge_t / max_c, 0.0, 1.0)
	if _mobile_aim_active and sl in [0, 1] and not _mobile_manual_drag:
		var near_rel: Vector2 = _find_nearest_enemy_pos(9.5)
		var dv_rel: Vector2 = near_rel - (sim.hero["pos"] as Vector2)
		if dv_rel.length_squared() > 0.01:
			_mobile_aim_dir = dv_rel.normalized()
			_mobile_aim_dist = clampf(dv_rel.length(), 0.8, 9.5)
	var aim_d: Dictionary = _compute_aim_target(sl, ch_r)
	var aim_p: Vector2 = (aim_d["pos"] as Vector2) if bool(aim_d.get("valid", false)) else _mouse_to_sim_ground(get_viewport().get_mouse_position())
	# On PC mouse, ALWAYS respect cursor direction! Only quick-tap snap to locked target in Mobile auto-aim mode.
	if _mobile_aim_active and sl in [0, 1] and not _mobile_manual_drag and ch_r < 0.14:
		var lk_pvp: Dictionary = get_locked_target_unit()
		if not lk_pvp.is_empty():
			var hp_lk: Vector2 = sim.hero["pos"] as Vector2
			var lp_lk: Vector2 = lk_pvp["pos"] as Vector2
			if hp_lk.distance_to(lp_lk) <= float(aim_d.get("range_eff", 5.0)) + 1.8:
				aim_p = lp_lk
	_cancel_aiming(false)
	sim.trigger_hero_skill(sl, aim_p, ch_r)
	sim.hero["_shout_net_sent"] = true # Already broadcast on press via cast_bar -> zero duplicate ping!


func _input(ev: InputEvent) -> void:
	## Forward touch/drag gestures directly to MobileRovControls so iOS/Android players have full responsive joystick & 7-button control in PvP 3D Arena!
	if in_lobby or (_settings_refs.has("root") and (_settings_refs["root"] as Control).visible) or (_pc_keys_modal != null and _pc_keys_modal.visible):
		return
	if mobile_rov != null and mobile_rov.active_mobile_mode and mobile_rov.visible:
		_sync_mobile_extra_rects()
		if mobile_rov.handle_touch_input(ev):
			get_viewport().set_input_as_handled()


func _unhandled_input(ev: InputEvent) -> void:
	# Global Desktop F11 / Alt+Enter Fullscreen & ESC Modal Close ALWAYS work even in Lobby/Settings/PC Keys!
	if ev is InputEventKey:
		var ke_g := ev as InputEventKey
		if ke_g.pressed and not ke_g.echo:
			var kc_g: int = ke_g.physical_keycode
			if kc_g == KEY_F11 or ((kc_g == KEY_ENTER or kc_g == KEY_KP_ENTER) and ke_g.alt_pressed):
				MobileRovScript.toggle_fullscreen()
				get_viewport().set_input_as_handled()
				return
			if kc_g == KEY_ESCAPE:
				if _pc_keys_modal != null and _pc_keys_modal.visible:
					_pc_keys_modal.visible = false
					get_viewport().set_input_as_handled()
					return
				if _settings_refs.has("root") and (_settings_refs["root"] as Control).visible:
					(_settings_refs["root"] as Control).visible = false
					get_viewport().set_input_as_handled()
					return
	if in_lobby or (_settings_refs.has("root") and (_settings_refs["root"] as Control).visible) or (_pc_keys_modal != null and _pc_keys_modal.visible):
		return
	if ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_on_pinch_zoom(0.90)
			return
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_on_pinch_zoom(1.11)
			return
		if mobile_rov != null and mobile_rov.active_mobile_mode:
			return
		var gpos: Vector2 = _mouse_to_sim_ground(mb.position)
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if pc_scheme == "action":
				_lmb_atk_held = mb.pressed and not (online_ws != null and online_ws.my_spectator)
				if mb.pressed and not (online_ws != null and online_ws.my_spectator):
					var picked_e: Dictionary = _pick_enemy_at_screen_pos(mb.position)
					if not picked_e.is_empty():
						set_locked_target(int(picked_e.get("uid", -1)), false)
						sim.trigger_hero_normal_attack(picked_e["pos"] as Vector2, _resolve_locked_sim_proxy_uid())
					else:
						var lk_a: Dictionary = get_locked_target_unit()
						var pref_a: int = _resolve_locked_sim_proxy_uid()
						if auto_lock_enabled and not lk_a.is_empty() and (sim.hero["pos"] as Vector2).distance_to(lk_a["pos"] as Vector2) <= sim.get_unit_eff_atk_range(sim.hero) + 1.4:
							sim.trigger_hero_normal_attack(lk_a["pos"] as Vector2, pref_a)
						else:
							sim.trigger_hero_normal_attack(gpos, pref_a)
			elif pc_scheme == "moba":
				if mb.pressed:
					if aiming_slot >= 0:
						_release_aiming()
					else:
						var picked_m_l: Dictionary = _pick_enemy_at_screen_pos(mb.position)
						if not picked_m_l.is_empty():
							set_locked_target(int(picked_m_l.get("uid", -1)), false)
			elif pc_scheme == "hybrid":
				if mb.pressed:
					var picked_h: Dictionary = _pick_enemy_at_screen_pos(mb.position)
					if not picked_h.is_empty() and not (online_ws != null and online_ws.my_spectator):
						var uid_h: int = int(picked_h.get("uid", -1))
						var pid_h: int = int(picked_h.get("peer_id", 0))
						set_locked_target(uid_h, false)
						_chase_attack_pid = pid_h
						lmb_walk_held = false
						var epos_h: Vector2 = picked_h["pos"] as Vector2
						if (sim.hero["pos"] as Vector2).distance_to(epos_h) <= sim.get_unit_eff_atk_range(sim.hero) + 0.55:
							_set_hero_move_target(Vector2(-1.0, -1.0))
							sim.trigger_hero_normal_attack(epos_h, _resolve_locked_sim_proxy_uid())
						else:
							_set_hero_move_target(epos_h)
					else:
						_chase_attack_pid = 0
						sim.auto_attack_uid = -1
						lmb_walk_held = true
						_set_hero_move_target(gpos)
						if not (online_ws != null and online_ws.my_spectator):
							ground_click_markers.append({"pos": gpos, "life": 0.45, "max_life": 0.45, "col": Color(0.36, 0.96, 0.74)})
				else:
					lmb_walk_held = false
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			if pc_scheme == "action":
				if mb.pressed:
					_start_aiming(0, -1, MOUSE_BUTTON_RIGHT, false)
				elif aiming_slot == 0 and aiming_mouse_btn == MOUSE_BUTTON_RIGHT:
					_release_aiming()
			elif pc_scheme == "moba":
				if mb.pressed:
					var picked_m: Dictionary = _pick_enemy_at_screen_pos(mb.position)
					if not picked_m.is_empty() and not (online_ws != null and online_ws.my_spectator):
						var uid_m: int = int(picked_m.get("uid", -1))
						var pid_m: int = int(picked_m.get("peer_id", 0))
						set_locked_target(uid_m, false)
						_chase_attack_pid = pid_m
						rmb_walk_held = false
						var epos_m: Vector2 = picked_m["pos"] as Vector2
						if (sim.hero["pos"] as Vector2).distance_to(epos_m) <= sim.get_unit_eff_atk_range(sim.hero) + 0.55:
							_set_hero_move_target(Vector2(-1.0, -1.0))
							sim.trigger_hero_normal_attack(epos_m, _resolve_locked_sim_proxy_uid())
						else:
							_set_hero_move_target(epos_m)
					else:
						_chase_attack_pid = 0
						sim.auto_attack_uid = -1
						rmb_walk_held = true
						_set_hero_move_target(gpos)
						if not (online_ws != null and online_ws.my_spectator):
							ground_click_markers.append({"pos": gpos, "life": 0.45, "max_life": 0.45, "col": Color(0.36, 0.96, 0.74)})
				else:
					rmb_walk_held = false
			else:
				rmb_walk_held = mb.pressed
				if mb.pressed:
					_chase_attack_pid = 0
					sim.auto_attack_uid = -1
					_set_hero_move_target(gpos)
					ground_click_markers.append({"pos": gpos, "life": 0.45, "max_life": 0.45, "col": Color(0.36, 0.96, 0.74)})
	elif ev is InputEventMagnifyGesture:
		var mg_ev := ev as InputEventMagnifyGesture
		if mg_ev.factor > 0.01:
			_on_pinch_zoom(pow(1.0 / mg_ev.factor, 1.35))
	elif ev is InputEventKey:
		var ke := ev as InputEventKey
		if ke.echo:
			return
		var kc: int = ke.physical_keycode
		if ke.pressed and (kc == KEY_F11 or (kc == KEY_ENTER and ke.alt_pressed)):
			MobileRovScript.toggle_fullscreen()
			get_viewport().set_input_as_handled()
			return
		# Ignore OS/window shortcut chords (Alt+Tab, Ctrl+R, Cmd+Q) so they never misfire skills or Mech!
		if ke.alt_pressed or ke.ctrl_pressed or ke.meta_pressed:
			return
		if kc == KEY_TAB and ke.pressed:
			cycle_locked_target()
			return
		if kc == KEY_M and ke.pressed:
			_on_toggle_mute()
			return
		if kc == KEY_ESCAPE and ke.pressed:
			if aiming_slot >= 0:
				_cancel_aiming()
				_last_aim_cancel_t = time_acc
			elif (time_acc - _last_aim_cancel_t) >= 0.45:
				_request_enter_lobby()
			return
		if online_ws != null and online_ws.my_spectator:
			return
		if kc == KEY_R and ke.pressed:
			_on_trigger_mech_transform()
			return
		if kc == KEY_SPACE and ke.pressed:
			var live_wasd_sp: Vector2 = _read_iso_wasd()
			# Zero-Cancel Dash-Cast ("พุ่งแล้วปล่อยสกิล") if Space pressed while charging Q/E — 1:1 with PvE!
			if aiming_slot in [0, 1]:
				var sl_dc: int = aiming_slot
				var cr_dc: float = clampf(aiming_charge_t / CHARGE_MAX_SEC, 0.0, 1.0)
				var aim_dc: Dictionary = _compute_aim_target(sl_dc, cr_dc)
				var hpos_dc: Vector2 = sim.hero["pos"] as Vector2
				var m_dc: Vector2 = _mouse_to_sim_ground(get_viewport().get_mouse_position())
				var m_dir_dc: Vector2 = (m_dc - hpos_dc).normalized() if m_dc.distance_squared_to(hpos_dc) > 0.001 else Vector2.RIGHT.rotated(float(sim.hero.get("facing", 0.0)))
				var d_dir_dc: Vector2 = live_wasd_sp.normalized() if live_wasd_sp.length_squared() > 0.01 else (_last_wasd_dir if _last_wasd_t > 0.0 else m_dir_dc)
				var d_aim: Vector2 = hpos_dc + d_dir_dc * 3.6
				var aim_world_dc: Vector2 = aim_dc.get("pos", hpos_dc + m_dir_dc * 3.2) as Vector2
				var s_dist: float = hpos_dc.distance_to(aim_world_dc)
				if sim.trigger_dash_cast_skill(sim.hero, sl_dc, d_aim, aim_dc.get("dir", m_dir_dc) as Vector2, maxf(0.8, s_dist), cr_dc, aim_world_dc):
					_cancel_aiming(false)
				return
			var d_dir: Vector2 = live_wasd_sp.normalized() if live_wasd_sp.length_squared() > 0.01 else (_last_wasd_dir if _last_wasd_t > 0.0 else Vector2(cos(float(sim.hero["facing"])), sin(float(sim.hero["facing"]))))
			sim.trigger_hero_skill(5, (sim.hero["pos"] as Vector2) + d_dir * 4.0, 0.0)
			return
		if (kc == KEY_F or kc == KEY_V or kc == KEY_4 or (pc_scheme == "moba" and kc == KEY_D)) and ke.pressed:
			sim.trigger_hero_skill(6, sim.hero["pos"] as Vector2, 0.0)
			return
		var chest_key: int = KEY_C if pc_scheme == "hybrid" else KEY_E
		if (kc == chest_key or kc == KEY_3) and ke.pressed:
			sim.trigger_hero_skill(4, sim.hero["pos"] as Vector2, 0.0)
			return
		var q_key: int = KEY_Q
		var e_key: int = KEY_SHIFT if pc_scheme == "action" else (KEY_W if pc_scheme == "moba" else KEY_E)
		if kc == q_key:
			if ke.pressed: _start_aiming(0, kc, -1, false)
			elif aiming_slot == 0: _release_aiming()
		elif kc == e_key:
			if ke.pressed: _start_aiming(1, kc, -1, false)
			elif aiming_slot == 1: _release_aiming()


func _process(dt: float) -> void:
	if not _window_focused and (in_lobby or online_ws == null or not online_ws.is_connected_online):
		return
	var eff_dt: float = minf(dt, 0.05)
	time_acc += eff_dt
	_frame_tick += 1

	if _toast_t > 0.0:
		_toast_t = maxf(0.0, _toast_t - eff_dt)
		if _lbl_toast != null:
			_lbl_toast.modulate.a = clampf(_toast_t * 1.5, 0.0, 1.0)
	elif _lbl_toast != null:
		_lbl_toast.modulate.a = 0.0
	if _fps_hud_pill != null and _fps_hud_pill.visible:
		_fps_hud_acc += eff_dt
		if _fps_hud_acc >= 0.50:
			_fps_hud_acc = 0.0
			if _lbl_fps_hud != null:
				var cf_p: int = Engine.get_frames_per_second()
				_lbl_fps_hud.text = "FPS: %d" % cf_p
				_lbl_fps_hud.add_theme_color_override("font_color", Color(0.48, 1.00, 0.70) if cf_p >= 28 else Color(1.00, 0.48, 0.36))

	if online_ws != null:
		if in_lobby:
			LobbyUI.update_online_label(_lobby_refs, online_ws.online_total, online_ws.online_pc, online_ws.online_mob, online_ws.ping_ms, online_ws.is_connected_online, online_ws.is_connecting)
		var cur_spec_now: bool = (not in_lobby) and online_ws.my_spectator
		if cur_spec_now != _prev_spec_hud_on:
			_sync_spectator_hud()
		var show_wait: bool = (not in_lobby) and (not online_ws.is_connected_online)
		if _ws_wait_overlay != null:
			_ws_wait_overlay.visible = show_wait
			if show_wait:
				_ws_wait_sec += eff_dt
				if _ws_wait_lbl != null:
					var w_sec_i: int = int(_ws_wait_sec)
					_ws_wait_lbl.text = "กำลังปลุกเซิฟเวอร์สิงคโปร์ (รอ ~15–40 วิ)...\nผ่านไป %d วินาที" % w_sec_i
			else:
				_ws_wait_sec = 0.0

	if in_lobby:
		if online_ws != null:
			online_ws.step(eff_dt, sim)
		# Gentle showcase camera orbit around the central 3D castle flag while in Lobby!
		_cam_base_pos = Vector3(sin(time_acc * 0.16) * 6.0, 0.0, cos(time_acc * 0.16) * 4.0)
		cam_pivot.position = _cam_base_pos
		cam.size = lerpf(cam.size, 12.5, minf(1.0, eff_dt * 3.0))
		hero_anchor.visible = false
		return

	# Clean decaying ground markers
	var keep_cm: Array[Dictionary] = []
	for cm in ground_click_markers:
		cm["life"] = float(cm["life"]) - eff_dt
		if float(cm["life"]) > 0.0:
			keep_cm.append(cm)
	ground_click_markers = keep_cm

	# Hold-to-walk safety & aiming charge
	if lmb_walk_held and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT): lmb_walk_held = false
	if _lmb_atk_held and (pc_scheme != "action" or not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)): _lmb_atk_held = false
	if rmb_walk_held and not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT): rmb_walk_held = false
	if (pc_scheme == "moba" and rmb_walk_held) or (pc_scheme == "hybrid" and (lmb_walk_held or rmb_walk_held)):
		_set_hero_move_target(_mouse_to_sim_ground(get_viewport().get_mouse_position()))

	if aiming_slot >= 0:
		if not bool(sim.hero.get("alive", true)) or float(sim.hero.get("stun_t", 0.0)) > 0.0 or sim.player_charge_broken:
			sim.player_charge_broken = false
			_cancel_aiming()
		else:
			var k_rel: bool = (aiming_key_code > 0) and (not Input.is_physical_key_pressed(aiming_key_code)) and (not Input.is_key_pressed(aiming_key_code))
			var m_rel: bool = (aiming_mouse_btn > 0) and (not Input.is_mouse_button_pressed(aiming_mouse_btn))
			if k_rel or m_rel:
				_release_aiming()
			else:
				var max_c: float = DASH_CHARGE_MAX_SEC if aiming_slot == 5 else CHARGE_MAX_SEC
				var ch_spd: float = 1.0 if aiming_slot == 5 else sim.get_hero_charge_speed_mult()
				aiming_charge_t = minf(max_c, aiming_charge_t + eff_dt * ch_spd)
				aiming_hold_total_t += eff_dt
				sim.hero["charge_ratio"] = clampf(aiming_charge_t / max_c, 0.0, 1.0)
				# Hold overhead skill name continuously visible throughout charging!
				if not str(sim.hero.get("skill_shout_txt", "")).is_empty():
					sim.hero["skill_shout_t"] = maxf(float(sim.hero.get("skill_shout_t", 0.0)), 0.92)
				if aiming_slot != 5 and not aiming_stage1_chimed and aiming_charge_t >= max_c * 0.48:
					aiming_stage1_chimed = true
					_charge_flash_t = 0.42
					_charge_flash_stage = 1
					audio_mgr.play_sfx("charge_ping_1")
					if online_ws != null: online_ws.broadcast_sfx_ev("charge_ping_1", sim.hero["pos"] as Vector2)
				if not aiming_full_chimed and aiming_charge_t >= max_c * 0.96:
					aiming_full_chimed = true
					_charge_flash_t = 0.54
					_charge_flash_stage = 2
					audio_mgr.play_sfx("charge_ping_2")
					if online_ws != null: online_ws.broadcast_sfx_ev("charge_ping_2", sim.hero["pos"] as Vector2)
				var dv_a: Vector2 = _mobile_aim_dir if _mobile_aim_active else (_mouse_to_sim_ground(get_viewport().get_mouse_position()) - (sim.hero["pos"] as Vector2))
				if dv_a.length_squared() > 0.001:
					sim.hero["facing"] = dv_a.angle()
					sim.hero["visual_facing"] = sim.hero["facing"]
				if aiming_hold_total_t >= CHARGE_HOLD_MAX_SEC:
					_release_aiming()

	# Action Mode Hold-LMB Continuous Auto-Attack (1:1 parity with Open World!)
	if _lmb_atk_held and pc_scheme == "action" and aiming_slot < 0 and bool(sim.hero.get("alive", true)) and not (online_ws != null and online_ws.my_spectator):
		if float(sim.hero.get("atk_cd", 0.0)) <= 0.02:
			var lk_act: Dictionary = get_locked_target_unit()
			var pref_act: int = _resolve_locked_sim_proxy_uid()
			if auto_lock_enabled and not lk_act.is_empty() and (sim.hero["pos"] as Vector2).distance_to(lk_act["pos"] as Vector2) <= sim.get_unit_eff_atk_range(sim.hero) + 1.4:
				sim.trigger_hero_normal_attack(lk_act["pos"] as Vector2, pref_act)
			else:
				sim.trigger_hero_normal_attack(_mouse_to_sim_ground(get_viewport().get_mouse_position()), pref_act)

	# Mobile Hold-Attack Smart Auto-Chase (walks smoothly into weapon range instead of air-swinging & self-rooting!)
	if _mobile_atk_held and bool(sim.hero.get("alive", true)) and not (online_ws != null and online_ws.my_spectator):
		var m_info: Dictionary = _find_nearest_enemy_info(9.5)
		var eff_rng_m: float = sim.get_unit_eff_atk_range(sim.hero)
		var stop_r_m: float = maxf(eff_rng_m * 0.92, 1.55)
		var joy_active_m: bool = (mobile_rov != null and mobile_rov.active_mobile_mode and mobile_rov.joy_vector.length_squared() > 0.04)
		if bool(m_info.get("found", false)):
			var mp_e: Vector2 = m_info["pos"] as Vector2
			var md_e: float = (sim.hero["pos"] as Vector2).distance_to(mp_e)
			if md_e <= stop_r_m + 0.35:
				if not joy_active_m:
					_set_hero_move_target(Vector2(-1.0, -1.0))
				if float(sim.hero.get("atk_cd", 0.0)) <= 0.02:
					sim.trigger_hero_normal_attack(mp_e, _resolve_locked_sim_proxy_uid())
			elif not joy_active_m and aiming_slot < 0:
				_set_hero_move_target(mp_e)
		elif float(sim.hero.get("atk_cd", 0.0)) <= 0.02:
			sim.trigger_hero_normal_attack(m_info["pos"] as Vector2, -1)

	var wasd: Vector2 = _read_iso_wasd()
	if wasd.length_squared() > 0.01:
		_chase_attack_pid = 0
		_last_wasd_dir = wasd
		_last_wasd_t = 0.22
	elif mobile_rov != null and mobile_rov.active_mobile_mode and mobile_rov.joy_vector.length_squared() > 0.04:
		var jw_dir: Vector2 = _screen_vec_to_sim_dir(mobile_rov.joy_vector)
		if jw_dir.length_squared() > 0.01:
			_last_wasd_dir = jw_dir.normalized()
			_last_wasd_t = 0.22
	elif _last_wasd_t > 0.0:
		_last_wasd_t = maxf(0.0, _last_wasd_t - eff_dt)

	# Click-to-Attack Auto-Chase Loop for Hybrid & MOBA PC Schemes (walks into weapon range & attacks clicked enemy smoothly!)
	if _chase_attack_pid != 0 and pc_scheme in ["hybrid", "moba"] and aiming_slot < 0 and bool(sim.hero.get("alive", true)) and not (online_ws != null and online_ws.my_spectator):
		if online_ws != null and online_ws.remote_players.has(_chase_attack_pid):
			var ch_rp: Dictionary = online_ws.remote_players[_chase_attack_pid] as Dictionary
			if bool(ch_rp.get("alive", false)) and online_ws.is_remote_enemy(ch_rp) and float(ch_rp.get("buff_vanish_t", 0.0)) <= 0.0 and not online_ws.is_remote_hidden_in_bush(ch_rp, sim.hero["pos"] as Vector2):
				var ch_ep: Vector2 = ch_rp["pos"] as Vector2
				var ch_d: float = (sim.hero["pos"] as Vector2).distance_to(ch_ep)
				if ch_d <= sim.get_unit_eff_atk_range(sim.hero) + 0.55:
					_set_hero_move_target(Vector2(-1.0, -1.0))
					if float(sim.hero.get("atk_cd", 0.0)) <= 0.02:
						sim.trigger_hero_normal_attack(ch_ep, _resolve_locked_sim_proxy_uid())
				else:
					_set_hero_move_target(ch_ep)
			else:
				_chase_attack_pid = 0
		else:
			_chase_attack_pid = 0

	# Sync remote online enemies into CombatSim proxies + detect injured online teammates for Mage passives BEFORE sim.step()
	sim.online_pvp_proxies.clear()
	sim.online_injured_ally_near = false
	if online_ws != null and online_ws.is_connected_online and not online_ws.my_spectator:
		sim.online_pvp_scale = 0.80
		var hpos_al: Vector2 = sim.hero["pos"] as Vector2
		for pid_px in online_ws.remote_players.keys():
			var ipid_px: int = int(pid_px)
			var rp_px: Dictionary = online_ws.remote_players[ipid_px] as Dictionary
			if not bool(rp_px.get("alive", true)):
				continue
			if not online_ws.is_remote_enemy(rp_px):
				var al_hp: int = int(rp_px.get("hp", 1000))
				var al_mhp: int = maxi(1, int(rp_px.get("max_hp", 1000)))
				if al_hp < int(float(al_mhp) * 0.92) and hpos_al.distance_squared_to(rp_px["pos"] as Vector2) <= 4.4 * 4.4:
					sim.online_injured_ally_near = true
				continue
			if not online_ws.is_remote_targetable_for_hit(rp_px):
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

	sim.step(eff_dt, wasd)
	# If Mech shield was depleted during the 0.75s transform grace, eject cleanly the instant transform completes!
	if float(sim.hero.get("mech_active_t", 0.0)) > 0.0 and float(sim.hero.get("mech_transform_t", 0.0)) <= 0.0 and float(sim.hero.get("mech_shield_max", 0.0)) > 0.0 and float(sim.hero.get("mech_shield", 0.0)) <= 0.01:
		_eject_broken_mech()

	# Clamp hero inside 3-lane battlefield & apply Base Safe Sanctuary healing (+12% HP/s)
	var is_spec: bool = online_ws != null and online_ws.my_spectator
	if is_spec:
		sim.hero["move_spd"] = 10.5
		sim.hero["alive"] = true
		sim.hero["hp"] = int(sim.hero["max_hp"])
		sim.hero["pos"] = (sim.hero["pos"] as Vector2).clamp(GvgArenaBuilder.ARENA_MIN, GvgArenaBuilder.ARENA_MAX)
	else:
		sim.hero["pos"] = GvgArenaBuilder.clamp_pos_against_arena(sim.hero["pos"] as Vector2, float(sim.hero.get("radius", 0.55)), true)
	sim.hero["elev_y"] = GvgArenaBuilder.sample_arena_y(sim.hero["pos"] as Vector2)
	if not is_spec and bool(sim.hero.get("alive", true)) and online_ws != null:
		var my_base: Vector2 = online_ws.get_my_gvg_base()
		if (sim.hero["pos"] as Vector2).distance_to(my_base) <= GvgArenaBuilder.BASE_SAFE_R:
			var mhp_b: int = maxi(1, int(sim.hero.get("max_hp", 1000)))
			var cur_b: int = int(sim.hero.get("hp", mhp_b))
			if cur_b < mhp_b:
				# Fractional accumulator: exact +12% HP/s at 30Hz, 60Hz, 120Hz & 240Hz (zero high-Hz heal exploit!)
				sim._apply_frac_regen(sim.hero, float(mhp_b) * 0.12 * eff_dt)

	# Auto-Revive at Team Base (4.0s)
	if not bool(sim.hero.get("alive", true)):
		_hero_revive_t += eff_dt
		if _hero_revive_t >= 4.0:
			_hero_revive_t = 0.0
			sim.pending_attacks.clear()
			sim.active_channels.clear()
			sim.hero["alive"] = true
			sim.hero["hp"] = int(sim.hero["max_hp"])
			sim.hero["shield"] = 0.0
			sim.hero["mech_shield"] = 0.0
			sim.hero["mech_shield_max"] = 0.0
			sim.hero["pos"] = online_ws.get_my_gvg_base() if online_ws != null else GvgArenaBuilder.BLUE_BASE
			sim.hero["iframe_t"] = 2.5
			sim.hero["perfect_guard_kind"] = "spawn"
			sim.hero["stun_t"] = 0.0; sim.hero["slow_t"] = 0.0; sim.hero["heavy_slow_t"] = 0.0
			sim.hero["anti_heal_t"] = 0.0; sim.hero["anti_heal_pct"] = 0.0; sim.hero["armor_break_t"] = 0.0
			sim.hero["slide_t"] = 0.0; sim.hero["pull_imm_t"] = 0.0; sim.hero["cc_immune_t"] = 0.0
			sim.hero["cc_dr_stack"] = 0; sim.hero["cc_dr_t"] = 0.0
			sim.hero["pvp_burst_win_d"] = 0.0; sim.hero["pvp_in_ref_win_d"] = 0.0; sim.hero["pvp_ref_win_d"] = 0.0
			_pvp_focus_hits.clear()
			audio_mgr.play_sfx("heal")
			_show_toast("◆ คืนชีพ ณ ฐานทีมพร้อมลุยต่อ!", 2.4)
	else:
		_hero_revive_t = 0.0

	# Relay local PvP hits, VFX & step OnlineWsSession
	if online_ws != null:
		if online_ws.is_connected_online and not is_spec:
			_relay_local_vfx_and_pvp()
		online_ws.step(eff_dt, sim)
		if not online_ws.remote_num_events.is_empty():
			var hpos_num: Vector2 = sim.hero["pos"] as Vector2
			var cam_r2: float = pow(clampf(cam.size * 1.35 + 3.0, 12.0, 24.0), 2.0)
			for ev_n in online_ws.remote_num_events:
				var ev_p: Vector2 = ev_n["pos"] as Vector2
				if is_spec or hpos_num.distance_squared_to(ev_p) <= cam_r2:
					var is_h: bool = bool(ev_n["heal"])
					var amt: int = int(ev_n["amt"])
					sim._spawn_dmg_num(ev_p, ("+%d" % amt) if is_h else str(amt), Color(0.24, 1.0, 0.50) if is_h else Color(1.0, 0.18, 0.16), false, false, "heal" if is_h else "pvp_remote")
			online_ws.remote_num_events.clear()

	GvgClassHud.tick_kill_banner(_kill_banner_refs, eff_dt)

	# Audio SFX & Footsteps
	var in_mech: bool = float(sim.hero.get("mech_active_t", 0.0)) > 0.0
	for sfx_ev in sim.drain_sfx_events():
		audio_mgr.play_sfx_with_combo(sfx_ev, sim.combo_hits)
	audio_mgr.tick_footstep(eff_dt, bool(sim.hero.get("is_moving", false)) and not is_spec, in_mech, "stone", str(sim.hero.get("mech_id", "blade_bot")))

	# Sync 3D Hero, Camera, 3D Remote Players/Bots, 3D VFX, HUD & 2D Overlay
	_update_auto_target_lock()
	_sync_local_hero_and_camera(eff_dt, in_mech, is_spec)
	_sync_remote_3d_fighters(eff_dt)
	if skill_vfx_3d != null:
		var rem_list: Array = online_ws.remote_players.values() if online_ws != null else []
		skill_vfx_3d.sync_from_sim(sim, rem_list)
	_sync_hud(eff_dt, in_mech)
	if overlay_ctrl != null:
		overlay_ctrl.queue_redraw()


func _sync_local_hero_and_camera(dt: float, in_mech: bool, is_spec: bool) -> void:
	var h_elev: float = float(sim.hero.get("elev_y", GvgArenaBuilder.sample_arena_y(sim.hero["pos"] as Vector2)))
	var hpos3: Vector3 = OverlayDraw.sim_to_3d(sim.hero["pos"] as Vector2, h_elev)
	hero_anchor.position = hpos3
	hero_anchor.visible = (not is_spec) and bool(sim.hero.get("alive", true))
	var vface: float = float(sim.hero.get("visual_facing", sim.hero.get("facing", 0.0)))
	hero_anchor.rotation.y = -vface + PI * 0.5

	var tr_t: float = float(sim.hero.get("mech_transform_t", 0.0))
	var show_mech: bool = in_mech and (tr_t <= MechReg.MECH_TRANSFORM_SWAP_AT)
	var hero_vis_now: bool = hero_anchor.visible
	if hero_human_pack.has("root"):
		var show_hum_l: bool = hero_vis_now and (not show_mech)
		(hero_human_pack["root"] as Node3D).visible = not show_mech
		RigLoader.set_rig_active(hero_human_pack, show_hum_l)
	if hero_mech_pack.has("root"):
		var mr_vis: Node3D = hero_mech_pack["root"] as Node3D
		if _mech_gpu_prewarm_f > 0 and not show_mech:
			_mech_gpu_prewarm_f -= 1
			mr_vis.visible = true
			mr_vis.scale = Vector3(0.001, 0.001, 0.001)
			if _mech_gpu_prewarm_f == 0:
				mr_vis.visible = false
				mr_vis.scale = Vector3.ONE
				RigLoader.set_rig_active(hero_mech_pack, false)
				if hero_transform_pillar != null and is_instance_valid(hero_transform_pillar):
					hero_transform_pillar.visible = false
		else:
			_mech_gpu_prewarm_f = 0
			mr_vis.scale = Vector3.ONE
			mr_vis.visible = show_mech
			RigLoader.set_rig_active(hero_mech_pack, hero_vis_now and show_mech)
	if _hero_team_ring != null:
		var rp_s: float = (2.05 if show_mech else 1.58)
		_hero_team_ring.scale = Vector3(rp_s, 1.0, rp_s)

	var hero_wep_thrown: bool = false
	var h_uid_wt: int = int(sim.hero.get("uid", 0))
	for pr_wt in sim.projectiles:
		if int(pr_wt.get("owner_uid", -1)) == h_uid_wt and str(pr_wt.get("kind", "")) == "hook":
			hero_wep_thrown = true
			break
	# Mountain-Forest Arena Environment: Ambush Bush Stealth + Out-of-Combat Breeze Trail (+15%) + Stream Ripples!
	var cur_bush_i: int = sim.sync_forest_arena_env((not in_lobby) and (not is_spec))
	if cur_bush_i >= 0 and cur_bush_i != _prev_hero_bush_idx and cur_bush_i < _bush_rustle_t.size():
		_bush_rustle_t[cur_bush_i] = 0.42
	_prev_hero_bush_idx = cur_bush_i
	var b_nodes: Array = _gvg_arena_pack.get("bush_nodes", []) as Array
	for bi_r in range(mini(b_nodes.size(), _bush_rustle_t.size())):
		var bn_r: Node3D = b_nodes[bi_r] as Node3D
		if bn_r == null or not is_instance_valid(bn_r):
			continue
		if _bush_rustle_t[bi_r] > 0.0:
			_bush_rustle_t[bi_r] = maxf(0.0, _bush_rustle_t[bi_r] - dt)
			var u_r: float = _bush_rustle_t[bi_r] / 0.42
			var wob: float = sin(u_r * PI * 3.0) * 0.10 * u_r
			bn_r.scale = Vector3(1.0 + wob, 1.0 - wob * 0.6, 1.0 + wob)
		elif bn_r.scale != Vector3.ONE:
			bn_r.scale = Vector3.ONE

	var active_pack: Dictionary = hero_mech_pack if show_mech else hero_human_pack
	if hero_anchor.visible and not active_pack.is_empty():
		var hst: Dictionary = _hero_anim_st
		hst["weapon_id"] = str(sim.hero.get("weapon_id", "cutlass"))
		hst["in_mech"] = show_mech
		hst["mech_id"] = str(sim.hero.get("mech_id", "blade_bot"))
		hst["mech_transform_t"] = tr_t
		hst["alive"] = bool(sim.hero.get("alive", true))
		hst["weapon_thrown"] = hero_wep_thrown
		hst["dash_t"] = float(sim.hero.get("slide_t", 0.0))
		hst["stun_t"] = float(sim.hero.get("stun_t", 0.0))
		hst["slow_t"] = maxf(float(sim.hero.get("slow_t", 0.0)), float(sim.hero.get("heavy_slow_t", 0.0)))
		hst["broken_t"] = float(sim.hero.get("armor_break_t", 0.0))
		hst["poison_t"] = float(sim.hero.get("anti_heal_t", 0.0))
		hst["vanish_t"] = maxf(float(sim.hero.get("buff_vanish_t", 0.0)), 0.55 if bool(sim.hero.get("in_bush_stealth", false)) else 0.0)
		hst["hurt_t"] = float(sim.hero.get("hurt_flash", 0.0))
		hst["hitstop_t"] = float(sim.hero.get("hitstop_t", 0.0))
		hst["hit_recoil_t"] = float(sim.hero.get("hit_recoil_t", 0.0))
		hst["hit_flash_t"] = float(sim.hero.get("hit_flash_t", 0.0))
		hst["skill_t"] = float(sim.hero.get("skill_anim_t", 0.0))
		hst["skill_dur"] = float(sim.hero.get("skill_anim_dur", 0.42))
		hst["skill_slot"] = int(sim.hero.get("last_skill_slot", 0))
		hst["skill_id"] = str(sim.hero.get("last_skill_id", ""))
		hst["whirlwind_t"] = float(sim.hero.get("whirlwind_t", 0.0))
		hst["whirlwind_dur"] = float(sim.hero.get("whirlwind_dur", 0.85))
		hst["boot_anim_t"] = float(sim.hero.get("boot_anim_t", 0.0))
		hst["boot_anim_kind"] = str(sim.hero.get("boot_anim_kind", ""))
		hst["chest_anim_t"] = float(sim.hero.get("chest_anim_t", 0.0))
		hst["chest_id"] = str(sim.hero.get("chest_id", ""))
		hst["chest_anim_id"] = str(sim.hero.get("chest_anim_id", ""))
		hst["heal_anim_t"] = float(sim.hero.get("heal_anim_t", 0.0))
		hst["heal_glow_t"] = float(sim.hero.get("heal_glow_t", 0.0))
		hst["atk_t"] = float(sim.hero.get("atk_anim_t", 0.0))
		hst["atk_dur"] = float(sim.hero.get("atk_anim_dur", 0.40))
		hst["atk_step"] = int(sim.hero.get("atk_anim_step", 1))
		hst["combo_step"] = int(sim.hero.get("combo_step", 0))
		hst["charge_ratio"] = float(sim.hero.get("charge_ratio", 0.0))
		hst["is_moving"] = bool(sim.hero.get("is_moving", false))
		hst["speed_boost"] = sim.is_unit_speed_boosted(sim.hero)
		hst["aspd_mult"] = float(sim.hero.get("aspd_mult", 1.0))
		RigLoader.animate_unit_rig(active_pack, time_acc, hst)

	# Smooth Locked 2.5D Isometric Camera Follow + Zoom Pulse + 1:1 Main Game Under-Feet Buff Auras, Transform Pillar, Pet, Orbit Orbs, Hover Ring & X-Ray!
	_sync_hero_buff_auras_3d(show_mech, is_spec)
	_sync_pve_hero_extras_3d(dt, hpos3, in_mech, show_mech, tr_t, is_spec)
	_update_weapon_charge_glint(dt, active_pack, show_mech, is_spec)
	_sync_3d_charge_and_aim(show_mech, is_spec)
	_cam_base_pos = _cam_base_pos.lerp(hpos3, 1.0 - exp(-11.0 * dt))
	cam_pivot.position = _cam_base_pos
	var z_pulse: float = 0.0
	if sim.cam_zoom_pulse_t > 0.005:
		var zp_u: float = clampf(sim.cam_zoom_pulse_t / maxf(0.05, sim.cam_zoom_pulse_dur), 0.0, 1.0)
		var bell: float = sin(zp_u * PI)
		z_pulse = sim.cam_zoom_pulse_amp * (bell * bell)
	var mech_zoom_add: float = 0.45 if (in_mech and not is_spec) else 0.0
	var vp_sz_a: Vector2 = get_viewport().get_visible_rect().size if get_viewport() != null else Vector2(1280.0, 720.0)
	var vp_ar_a: float = vp_sz_a.x / maxf(1.0, vp_sz_a.y)
	# Fair PvP Aspect Compensation: boosts narrow iPad 4:3 FOV AND caps 32:9 floor at 0.80 so vertical view never crushes!
	var ar_boost_a: float = clampf(1.62 / maxf(1.0, vp_ar_a), 1.0, 1.48 if vp_ar_a < 1.25 else 1.32)
	var uw_cap_a: float = clampf(2.18 / maxf(1.0, vp_ar_a), 0.80, 1.0)
	var base_cam_a: float = (target_zoom + mech_zoom_add) if is_spec else minf(target_zoom + mech_zoom_add, 8.65)
	var goal_cam_a: float = base_cam_a * ar_boost_a * uw_cap_a + z_pulse
	cam.size = lerpf(cam.size, goal_cam_a, 1.0 - exp(-8.0 * dt))
	if OS.has_feature("ios") or OS.has_feature("android"):
		_safe_area_poll_t += dt
		if _safe_area_poll_t >= 0.25:
			_safe_area_poll_t = 0.0
			var sa_pvp: Rect2i = DisplayServer.get_display_safe_area()
			if sa_pvp != _last_safe_area_rect:
				_last_safe_area_rect = sa_pvp
				_sync_safe_area_layout()


func _sync_remote_3d_fighters(dt: float = 0.016) -> void:
	if online_ws == null:
		return
	var gvg_on: bool = online_ws.gvg_active
	GvgClassHud.sync_3d_central_flag(_gvg_flag_refs, gvg_on, online_ws.gvg_state, time_acc)
	GvgClassHud.sync_gvg_scoreboard(_gvg_hud_refs, gvg_on, online_ws.gvg_state, "" if online_ws.my_spectator else online_ws.my_team)

	var hpos_r: Vector2 = sim.hero["pos"] as Vector2
	var cam_view_r: float = maxf(cam.size, target_zoom) * 1.45 + 6.5
	var cull_rem: float = (cam_view_r + 14.0) if online_ws.my_spectator else (cam_view_r + 4.0)
	var cull_rem_sq: float = cull_rem * cull_rem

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
		if int(a["prio"]) != int(b["prio"]): return int(a["prio"]) < int(b["prio"])
		return float(a["d2"]) < float(b["d2"])
	)

	var built_rem: int = 0
	var vis_idx: int = 0
	var max_build_frame: int = 1 if is_mobile_device else 2
	for item_r in sorted_r:
		var pid: int = int(item_r["pid"])
		var rp: Dictionary = item_r["rp"] as Dictionary
		var d2: float = float(item_r["d2"])
		var alive_r: bool = bool(rp.get("alive", true))
		var is_en_r: bool = online_ws.is_remote_enemy(rp)
		var r_tm: String = str(rp.get("gvg_team", "red")) if online_ws.my_spectator else ("red" if is_en_r else "blue")
		var prev_al: bool = bool(_remote_prev_alive.get(pid, alive_r))
		if prev_al and not alive_r and d2 <= cull_rem_sq:
			var d_pos: Vector2 = rp["pos"] as Vector2
			var d_col: Color = Color(1.0, 0.34, 0.28) if r_tm == "red" else Color(0.28, 0.88, 1.0)
			var k_away: Vector2 = (d_pos - hpos_r).normalized() if d_pos.distance_squared_to(hpos_r) > 0.01 else Vector2.RIGHT.rotated(float(rp.get("facing", 0.0)) + PI)
			# Iconic Rockman 16-Orb Death Burst + Instant 0.09s White-Flash Vanish!
			sim._push_skill_vfx({"kind": "death_shatter", "from": d_pos, "to": d_pos + k_away * 1.6, "radius": 2.45, "col": d_col, "soul_pillar": true, "owner_uid": -999, "life": 0.82, "max_life": 0.82, "_net_sent": true})
			_remote_dying[pid] = {"pos": d_pos, "vel": Vector2.ZERO, "facing": float(rp.get("facing", 0.0)), "life": 0.09, "max_life": 0.09}
		elif alive_r and _remote_dying.has(pid):
			_remote_dying.erase(pid)
		_remote_prev_alive[pid] = alive_r

		var in_range_r: bool = alive_r and (d2 <= cull_rem_sq)
		var is_dying_r: bool = (not alive_r) and _remote_dying.has(pid) and (d2 <= cull_rem_sq)
		if not _remote_player_nodes.has(pid):
			if not in_range_r or built_rem >= max_build_frame:
				continue
			var anc := Node3D.new()
			anc.scale = Vector3(ENTITY_SCALE_3D, ENTITY_SCALE_3D, ENTITY_SCALE_3D)
			var tr_mi: MeshInstance3D = GvgClassHud.create_team_ring_3d(r_tm)
			tr_mi.scale = Vector3(1.38, 1.0, 1.38)
			anc.add_child(tr_mi)
			anc.add_child(_make_blob_shadow_disc())
			entities_root.add_child(anc)
			_remote_player_nodes[pid] = {
				"anchor": anc, "team_ring": tr_mi, "team_ring_kind": r_tm,
				"human_pack": {}, "mech_pack": {}, "hkey": "", "mkey": "",
				"prev_in_m": false, "tr_t": 0.0, "fx": {},
			}

		var entry: Dictionary = _remote_player_nodes[pid] as Dictionary
		var anc_n: Node3D = entry["anchor"] as Node3D
		if is_dying_r:
			# Rockman Freeze-Flash (0.09s) -> Instant Vanish into 16 Radial Energy Orbs!
			var dm_d: Dictionary = _remote_dying[pid] as Dictionary
			dm_d["life"] = float(dm_d["life"]) - dt
			if float(dm_d["life"]) <= 0.0:
				_remote_dying.erase(pid)
				anc_n.visible = false
				RigLoader.set_rig_active(entry.get("human_pack", {}) as Dictionary, false)
				RigLoader.set_rig_active(entry.get("mech_pack", {}) as Dictionary, false)
				continue
			anc_n.visible = true
			var dm_p2: Vector2 = dm_d["pos"] as Vector2
			anc_n.position = OverlayDraw.sim_to_3d(dm_p2, GvgArenaBuilder.sample_arena_y(dm_p2))
			anc_n.rotation = Vector3(0.0, -float(dm_d["facing"]) + PI * 0.5, 0.0)
			anc_n.scale = Vector3(ENTITY_SCALE_3D * 1.12, ENTITY_SCALE_3D * 1.12, ENTITY_SCALE_3D * 1.12)
			var tr_d: MeshInstance3D = entry.get("team_ring") as MeshInstance3D
			if tr_d != null: tr_d.visible = false
			var hp_d: Dictionary = entry.get("human_pack", {}) as Dictionary
			var mp_d: Dictionary = entry.get("mech_pack", {}) as Dictionary
			if hp_d.has("root"): (hp_d["root"] as Node3D).visible = true
			if mp_d.has("root"): (mp_d["root"] as Node3D).visible = false
			RigLoader.set_rig_active(hp_d, true)
			RigLoader.set_rig_active(mp_d, false)
			if not hp_d.is_empty():
				RigLoader.animate_unit_rig(hp_d, time_acc, {
					"weapon_id": str(rp.get("weapon_id", "cutlass")), "in_mech": false, "mech_id": "",
					"alive": true, "hit_flash_t": 0.16,
				})
			continue
		if not in_range_r or online_ws.is_remote_hidden_in_bush(rp, hpos_r):
			if anc_n.visible:
				anc_n.visible = false
				RigLoader.set_rig_active(entry.get("human_pack", {}) as Dictionary, false)
				RigLoader.set_rig_active(entry.get("mech_pack", {}) as Dictionary, false)
			continue

		var tr_node: MeshInstance3D = entry.get("team_ring") as MeshInstance3D
		if tr_node != null:
			tr_node.visible = true
			if str(entry.get("team_ring_kind", "")) != r_tm:
				GvgClassHud.set_team_ring_kind(tr_node, r_tm)
				entry["team_ring_kind"] = r_tm

		var wid: String = str(rp.get("weapon_id", "cutlass"))
		var gn: String = str(rp.get("gender", "m"))
		var hid: String = str(rp.get("head_id", "ghost_hood"))
		var cid: String = str(rp.get("chest_id", "pirate_coat"))
		var bid: String = str(rp.get("boots_id", "captain_boots"))
		var mid: String = str(rp.get("mech_id", MechReg.get_mech_for_weapon(wid)))
		var msk: int = int(rp.get("mech_skin", 0))
		var is_enemy_r: bool = (online_ws != null and online_ws.is_remote_enemy(rp) and not online_ws.my_spectator) or (online_ws != null and online_ws.my_spectator and r_tm == "red")
		var hkey: String = "%s|%s|%s|%s|%s|%d" % [wid, gn, hid, cid, bid, int(is_enemy_r)]
		if str(entry["hkey"]) != hkey:
			if built_rem >= max_build_frame and str(entry["hkey"]).is_empty():
				anc_n.visible = false
				continue
			if built_rem < max_build_frame:
				var old_hp: Dictionary = entry["human_pack"] as Dictionary
				if not old_hp.is_empty() and old_hp.has("root"):
					(old_hp["root"] as Node3D).queue_free()
				var arch: String = RigLoader.get_hero_archetype(wid, gn)
				var new_hp: Dictionary = RigLoader.build_hero_rig(arch, wid, 0, hid, cid, bid, false, is_enemy_r)
				if not new_hp.is_empty() and new_hp.has("root"):
					var r_root_h: Node3D = new_hp["root"] as Node3D
					_optimize_remote_rig_meshes(r_root_h)
					anc_n.add_child(r_root_h)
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
					var r_root_m: Node3D = new_mp["root"] as Node3D
					_optimize_remote_rig_meshes(r_root_m)
					anc_n.add_child(r_root_m)
				entry["mech_pack"] = new_mp
				entry["mkey"] = mkey
				built_rem += 1

		var hp_p: Dictionary = entry["human_pack"] as Dictionary
		var mp_p: Dictionary = entry["mech_pack"] as Dictionary
		var show_m: bool = in_m and not mp_p.is_empty()
		if hp_p.has("root"): (hp_p["root"] as Node3D).visible = not show_m
		if mp_p.has("root"): (mp_p["root"] as Node3D).visible = show_m
		RigLoader.set_rig_active(hp_p, not show_m)
		RigLoader.set_rig_active(mp_p, show_m)

		anc_n.visible = true
		anc_n.scale = Vector3(ENTITY_SCALE_3D, ENTITY_SCALE_3D, ENTITY_SCALE_3D)
		var rp_p2_e: Vector2 = rp["pos"] as Vector2
		var rp_ey: float = GvgArenaBuilder.sample_arena_y(rp_p2_e)
		rp["elev_y"] = rp_ey
		anc_n.position = OverlayDraw.sim_to_3d(rp_p2_e, rp_ey)
		anc_n.rotation = Vector3(0.0, -float(rp.get("visual_facing", rp.get("facing", 0.0))) + PI * 0.5, 0.0)

		# Full PvE 3D Buff Auras (Vampire / Paladin 3 Shields / Rune Overdrive / Fortress / Speed Wind + 0.75s Mech Transform Pillar!) on ALL Remote Characters!
		var was_m_r: bool = bool(entry.get("prev_in_m", false))
		if in_m and not was_m_r:
			entry["tr_t"] = MechReg.MECH_TRANSFORM_SEC
		entry["prev_in_m"] = in_m
		_sync_remote_buff_fx(entry, rp, show_m, dt)

		# Native 3D Crowd LOD (60 FPS smooth transform; ALWAYS force full 60 FPS on actively struck enemies so hit_flash & hit_recoil NEVER skip a frame!)
		vis_idx += 1
		var r_hflash: float = float(rp.get("hit_flash_t", 0.0))
		var r_hrec: float = float(rp.get("hit_recoil_t", 0.0))
		var r_hstop: float = float(rp.get("hitstop_t", 0.0))
		var is_hit_now: bool = (r_hflash > 0.004 or r_hrec > 0.004 or r_hstop > 0.003)
		var anim_mod: int = 1 if (vis_idx <= 6 or is_hit_now) else (2 if vis_idx <= 14 else 4)
		if ((_frame_tick + absi(pid)) % anim_mod) == 0:
			var act_p: Dictionary = mp_p if show_m else hp_p
			if not act_p.is_empty():
				var rst: Dictionary = _rem_anim_st
				rst["weapon_id"] = wid; rst["in_mech"] = show_m; rst["mech_id"] = mid
				rst["alive"] = true
				rst["stun_t"] = float(rp.get("stun_t", 0.0))
				rst["slow_t"] = float(rp.get("slow_t", 0.0))
				rst["broken_t"] = float(rp.get("armor_break_t", 0.0))
				rst["poison_t"] = float(rp.get("anti_heal_t", 0.0))
				rst["vanish_t"] = float(rp.get("buff_vanish_t", 0.0))
				rst["hurt_t"] = float(rp.get("hurt_flash", 0.0))
				rst["heal_glow_t"] = float(rp.get("heal_glow_t", 0.0))
				rst["hitstop_t"] = r_hstop
				rst["hit_recoil_t"] = r_hrec
				rst["hit_flash_t"] = r_hflash
				rst["atk_t"] = float(rp.get("atk_anim_t", 0.0)); rst["atk_dur"] = 0.40; rst["atk_step"] = 1
				rst["skill_t"] = float(rp.get("skill_anim_t", 0.0)); rst["skill_dur"] = 0.45
				rst["whirlwind_t"] = float(rp.get("whirlwind_t", 0.0)); rst["whirlwind_dur"] = 0.85
				rst["is_moving"] = bool(rp.get("is_moving", false))
				RigLoader.animate_unit_rig(act_p, time_acc + float(pid) * 0.37, rst)

	for old_pid in _remote_player_nodes.keys():
		if not active_pids.has(old_pid):
			var anc_old: Node3D = _remote_player_nodes[old_pid]["anchor"] as Node3D
			if anc_old != null and is_instance_valid(anc_old):
				anc_old.queue_free()
			_remote_player_nodes.erase(old_pid)
			_remote_prev_alive.erase(old_pid)
			_remote_dying.erase(old_pid)


func _relay_local_vfx_and_pvp() -> void:
	if bool(sim.hero.get("just_dashed_net", false)):
		sim.hero["just_dashed_net"] = false
		online_ws.force_send_hero_state(sim)

	if not sim.online_pvp_hits_out.is_empty():
		for h_out in sim.online_pvp_hits_out:
			var to_pid: int = int(h_out.get("to", 0))
			if to_pid != 0:
				var p_pull := Vector2(float(h_out.get("px", -999.0)), float(h_out.get("py", -999.0)))
				var hit_dmg_v: float = float(h_out.get("dmg", 0.0))
				var hit_cc_v: String = str(h_out.get("cc", "none"))
				var hit_cs_v: float = float(h_out.get("cs", 0.0))
				var hit_crit_v: bool = bool(h_out.get("crit", false))
				var hit_sid_v: String = str(h_out.get("sid", ""))
				var hit_aoe_v: bool = bool(h_out.get("aoe", false))
				var hit_shb_v: bool = bool(h_out.get("shb", false))
				var hit_ah_v: float = float(h_out.get("ah", 0.0))
				var hit_ap_v: float = float(h_out.get("ap", 0.0))
				var hit_ab_v: float = float(h_out.get("ab", 0.0))
				online_ws.apply_predicted_hit_on_remote(to_pid, hit_dmg_v, hit_cc_v, hit_cs_v, p_pull, hit_crit_v)
				online_ws.send_pvp_hit(to_pid, hit_dmg_v, hit_crit_v, hit_cc_v, hit_cs_v, p_pull, hit_sid_v, hit_aoe_v, hit_shb_v, hit_ah_v, hit_ap_v, hit_ab_v)
		sim.online_pvp_hits_out.clear()

	var hpos_now: Vector2 = sim.hero["pos"] as Vector2
	var in_m: bool = float(sim.hero.get("mech_active_t", 0.0)) > 0.0
	if not sim.online_ally_heals_out.is_empty():
		for ah_out in sim.online_ally_heals_out:
			var ah_p: Vector2 = ah_out.get("pos", hpos_now) as Vector2
			var ah_r: float = float(ah_out.get("r", 4.2))
			var ah_pct: float = float(ah_out.get("pct", 0.06))
			online_ws.send_ally_heal(ah_p, ah_r, ah_pct)
			if bool(ah_out.get("zone", false)):
				online_ws.broadcast_skill_vfx("heal_zone", ah_p, ah_p, ah_r, Color(0.24, 0.96, 0.56), in_m, "Sanctuary Aura")
		sim.online_ally_heals_out.clear()
	if not sim.online_party_auras_out.is_empty():
		for pa_out in sim.online_party_auras_out:
			online_ws.send_party_aura(str(pa_out.get("cid", "")), pa_out.get("pos", hpos_now) as Vector2, float(pa_out.get("r", 5.5)))
		sim.online_party_auras_out.clear()
	var h_uid: int = int(sim.hero.get("uid", 0))
	var cur_sh_t: float = float(sim.hero.get("skill_shout_t", 0.0))
	var fresh_sk_name: String = str(sim.hero.get("skill_shout_txt", "")).trim_suffix("!").strip_edges() if (cur_sh_t > 1.05 and not bool(sim.hero.get("_shout_net_sent", false))) else ""
	var sent_sn: bool = false
	if not fresh_sk_name.is_empty():
		sim.hero["_shout_net_sent"] = true

	# Scan all unsent skill_vfx entries by `_net_sent` flag (100% immune to mid-frame VFX cap evictions/removals!)
	for sv in sim.skill_vfx:
		if bool(sv.get("_net_sent", false)) or bool(sv.get("remote_mirror", false)):
			continue
		sv["_net_sent"] = true
		var sv_kind: String = str(sv.get("kind", ""))
		if sv_kind in ["whirlwind", "earth_shatter", "tomb_seal", "vortex", "lightning_strike", "shockwave", "sonic_shot", "chain_pull", "mech_burst", "bullet_rain", "grenade_lob", "chest_pulse", "party_aura_wave", "smoke_zone", "heal_pulse", "anchor_seal", "dash_burst", "hat_cleanse", "hat_vanish", "hat_medic_beam", "hat_iron_guard", "perfect_dodge", "armor_break", "finisher_burst", "heal_zone", "crescent_q"]:
			var fp: Vector2 = sv.get("from", sv.get("pos", hpos_now)) as Vector2
			var tp: Vector2 = sv.get("to", fp) as Vector2
			var rad: float = float(sv.get("radius", 2.8))
			var col: Color = sv.get("col", Color(1.0, 0.8, 0.3)) as Color
			var sn_send: String = fresh_sk_name if not sent_sn else ""
			if not sn_send.is_empty(): sent_sn = true
			online_ws.broadcast_skill_vfx(sv_kind, fp, tp, rad, col, in_m, sn_send)
	_last_vfx_broadcast_n = sim.skill_vfx.size()
	for sfx_arc in sim.slash_fx:
		if bool(sfx_arc.get("is_skill", false)) and not bool(sfx_arc.get("_net_sent", false)):
			sfx_arc["_net_sent"] = true
			var afp: Vector2 = sfx_arc.get("pos", hpos_now) as Vector2
			var atp: Vector2 = sfx_arc.get("end", hpos_now) as Vector2
			var sn_a: String = fresh_sk_name if not sent_sn else ""
			if not sn_a.is_empty(): sent_sn = true
			online_ws.broadcast_skill_vfx("crescent_q", afp, atp, float(sfx_arc.get("radius", 3.4)), sfx_arc.get("col", Color(1.0, 0.85, 0.35)) as Color, in_m, sn_a)
	for pr_v in sim.projectiles:
		if not bool(pr_v.get("_net_sent", false)) and int(pr_v.get("owner_uid", h_uid)) == h_uid:
			pr_v["_net_sent"] = true
			var pk_v: String = str(pr_v.get("kind", ""))
			var p_from: Vector2 = pr_v.get("pos", hpos_now) as Vector2
			var p_dir: Vector2 = (pr_v.get("dir", Vector2.RIGHT) as Vector2).normalized()
			var p_rng: float = float(pr_v.get("max_dist", 6.0))
			var p_col: Color = pr_v.get("col", Color(0.45, 0.90, 1.0)) as Color
			if pk_v == "hook":
				var sn_hk: String = fresh_sk_name if not sent_sn else "Soul Chain Hook"
				sent_sn = true
				online_ws.broadcast_skill_vfx("chain_pull", p_from, p_from + p_dir * p_rng, 1.6, p_col, in_m, sn_hk)
			elif pk_v in ["bullet", "orb", "laser", "plasma"]:
				online_ws.broadcast_skill_vfx("rifle_shot", p_from, p_from + p_dir * minf(p_rng, 6.8), 1.4, p_col, in_m)
			elif pk_v == "cannonball_proj":
				var cb_to: Vector2 = pr_v.get("target", p_from + p_dir * p_rng) as Vector2
				online_ws.broadcast_skill_vfx("rifle_shot", p_from, cb_to, 2.0, p_col, in_m)
	if not fresh_sk_name.is_empty() and not sent_sn:
		online_ws.broadcast_skill_vfx("cast_bar", hpos_now, hpos_now, 1.0, Color(1.0, 0.85, 0.36), in_m, fresh_sk_name)


func _refresh_hotbar_labels() -> void:
	var wid: String = str(loadout.get("weapon", "cutlass"))
	var cid: String = str(loadout.get("chest", "pirate_coat"))
	var bid: String = str(loadout.get("boots", "captain_boots"))
	var mid: String = str(sim.hero.get("mech_id", MechReg.get_mech_for_weapon(wid)))
	var in_m: bool = float(sim.hero.get("mech_active_t", 0.0)) > 0.0
	var wdef: Dictionary = EquipReg.get_item_def("weapon", wid)
	var cdef: Dictionary = EquipReg.get_item_def("chest", cid)
	var bdef: Dictionary = EquipReg.get_item_def("boots", bid)
	var mdef: Dictionary = MechReg.get_mech(mid)
	var sks: Array = (mdef.get("skills", []) if in_m else wdef.get("skills", [])) as Array
	var q_sk: Dictionary = sks[0] if sks.size() > 0 else {}
	var e_sk: Dictionary = sks[1] if sks.size() > 1 else {}
	var c_sk: Dictionary = cdef.get("skill", {}) as Dictionary

	var base_ic: String = "na_cutlass"
	if in_m:
		match mid:
			"blade_bot": base_ic = "na_mech_blade"
			"clanker": base_ic = "na_mech_clanker"
			"shotgun_bot": base_ic = "na_mech_ranger"
			"plasma_trooper": base_ic = "na_mech_plasma"
			"arcane_orb": base_ic = "na_mech_orb"
	else:
		base_ic = "na_%s" % wid

	var chest_ic: String = str(c_sk.get("id", "chest_lifesteal"))
	var boot_ic: String = str((bdef.get("skill", {}) as Dictionary).get("id", "boot_dash"))
	_hotbar_icon_ids = [
		base_ic,
		str(q_sk.get("id", "cutlass_q")),
		str(e_sk.get("id", "cutlass_e")),
		chest_ic,
		boot_ic,
		"potion_heal",
	]
	var k_lbls: Array = (
		["LMB", "RMB", "Shf", "E", "Spc", "F"] if pc_scheme == "action" else (
		["RMB", "Q",   "W",   "E", "Spc", "D"] if pc_scheme == "moba" else
		["LMB", "Q",   "E",   "C", "Spc", "F"])
	)
	const SKILL_SHORT_TH := {
		"cutlass_q": "ฟันพุ่ง", "cutlass_e": "พายุหมุน",
		"hammer_w": "ทุบค้อน", "hammer_e": "แผ่นดินไหว",
		"harpoon_w": "โซ่ดึง", "harpoon_e": "ผนึกสตั๊น",
		"rifle_w": "เรลกัน", "rifle_e": "ระเบิดรูน",
		"staff_w": "วังวนดูด", "staff_e": "สายฟ้า",
		"clanker_slash_q": "คลื่นแสง", "clanker_storm_e": "พายุดาบแสง",
		"mech_minigun_q": "ค้อนทลาย", "mech_quake_e": "สั่นปฐพี",
		"ranger_pull_q": "ตะขอแสง", "ranger_wing_e": "ผนึกสตั๊น",
		"plasma_fan_q": "เรลกัน", "plasma_cannon_e": "ระเบิดรูน",
		"orb_vortex_q": "หลุมดูด", "orb_emp_e": "ผ่า EMP",
	}
	const CHEST_SHORT_TH := {
		"pirate_coat": "ดูดเลือด", "bastion_cuirass": "โล่ปราการ", "brass_plate": "โล่สะท้อน",
		"talisman_robe": "คลั่งรูน", "herbal_coat": "วงฮีลหมู่",
	}
	const BOOT_SHORT_TH := {
		"captain_boots": "พุ่งเงา", "gear_boots": "พุ่งหมอก", "wave_boots": "พุ่งฮีล",
		"medic_stride_boots": "วิ่งฮีล", "iron_anchor_boots": "ปักหลัก",
	}
	var q_sid: String = str(q_sk.get("id", "cutlass_q"))
	var e_sid: String = str(e_sk.get("id", "cutlass_e"))
	var n_lbls: Array = [
		"หุ่นตี" if in_m else "โจมตี",
		str(SKILL_SHORT_TH.get(q_sid, "สกิล 1")),
		str(SKILL_SHORT_TH.get(e_sid, "สกิล 2")),
		str(CHEST_SHORT_TH.get(str(loadout["chest"]), "เกราะ")),
		str(BOOT_SHORT_TH.get(str(loadout["boots"]), "พุ่ง")),
		"ยาฮีล",
	]
	var tt_arr: Array[String] = [
		"[ร่างหุ่น] %s (+15%% โจมตี/เกราะ · -20%% CC)" % str(MechReg.get_mech(str(sim.hero.get("mech_id", "blade_bot"))).get("name_th", "หุ่นรูน")) if in_m else "%s\n%s" % [str(wdef.get("name_th", "โจมตี")), str(wdef.get("desc_th", ""))],
		"[%s] %s\n%s" % [str(k_lbls[1]), str(q_sk.get("name_th", "สกิล 1")), str(q_sk.get("desc_th", ""))],
		"[%s] %s\n%s" % [str(k_lbls[2]), str(e_sk.get("name_th", "สกิล 2")), str(e_sk.get("desc_th", ""))],
		"[%s] %s\n%s" % [str(k_lbls[3]), str(c_sk.get("name_th", "เกราะ")), str(c_sk.get("desc_th", ""))],
		"[%s] %s\n%s" % [str(k_lbls[4]), str((bdef.get("skill", {}) as Dictionary).get("name_th", "บูท")), str((bdef.get("skill", {}) as Dictionary).get("desc_th", ""))],
		"[%s/V] ยาฟื้นพลังฉุกเฉิน (PvP: ฟื้น 24%% HP + โล่ 8%%)" % str(k_lbls[5]),
	]
	for i in range(mini(6, _slot_icons.size())):
		_slot_icons[i].texture = SkillIcons.get_skill_icon(_hotbar_icon_ids[i])
		_slot_keys[i].text = str(k_lbls[i])
		_slot_names[i].text = str(n_lbls[i])
		if i < _slot_btns.size() and _slot_btns[i] != null:
			_slot_btns[i].tooltip_text = tt_arr[i]
	if _pc_mech_btn != null:
		_pc_mech_btn.tooltip_text = "[R] ระเบิดแกนเหล็กไหล! กดซ้ำหลังแปลง 1.5 วิ เพื่อระเบิดพลาสมากวาดรอบตัวแล้วดีดกลับร่างคน!" if in_m else "[R] ลงหุ่นเหล็กไหลเมื่อเกจ 100%% (ช็อกเวฟรอบตัว + ปลดล็อกสกิลหุ่น + เกราะหุ่น!)"
	if mobile_rov != null and mobile_rov.has_method("sync_action_labels"):
		mobile_rov.sync_action_labels({"q": str(n_lbls[1]), "e": str(n_lbls[2]), "chest": str(n_lbls[3]), "dash": str(n_lbls[4])})


func _sync_hud(dt: float, in_mech: bool) -> void:
	if in_mech != _prev_in_mech:
		_prev_in_mech = in_mech
		_refresh_hotbar_labels()

	_hud_net_acc += dt
	if _lbl_online_hud != null and online_ws != null and _hud_net_acc >= 0.20:
		_hud_net_acc = 0.0
		var fps_i: int = int(Engine.get_frames_per_second())
		var o_txt: String = ""
		var o_col: Color = Color(0.86, 0.94, 1.0)
		if online_ws.is_connected_online:
			var p_s: String = (" · %dms" % online_ws.ping_ms) if online_ws.ping_ms > 0 else ""
			o_txt = "%d คน · %d FPS%s" % [online_ws.online_total, fps_i, p_s]
		else:
			o_txt = "[!] ออฟไลน์ (กำลังเชื่อมเซิร์ฟเวอร์...) · %d FPS" % fps_i
			o_col = Color(1.0, 0.62, 0.28)
		if o_txt != _hud_prev_online_txt:
			_hud_prev_online_txt = o_txt
			_lbl_online_hud.text = o_txt
			_lbl_online_hud.add_theme_color_override("font_color", o_col)

	if online_ws != null and online_ws.my_spectator:
		return

	var hp_now: int = int(sim.hero["hp"])
	var hp_max: int = maxi(1, int(sim.hero["max_hp"]))
	var msh_now: int = int(round(float(sim.hero.get("mech_shield", 0.0))))
	var sh_now: int = int(round(float(sim.hero.get("shield", 0.0)))) + msh_now
	var hp_key: String = "%d|%d|%d|%d" % [hp_now, hp_max, sh_now, 1 if msh_now > 0 else 0]
	if hp_key != _hud_prev_hp_key:
		_hud_prev_hp_key = hp_key
		var denom: float = maxf(float(hp_max), float(hp_now + sh_now))
		var hpw: float = 232.0 * clampf(float(hp_now) / denom, 0.0, 1.0)
		var shw: float = 232.0 * clampf(float(sh_now) / denom, 0.0, maxf(0.0, 1.0 - float(hp_now) / denom))
		_hp_fill.size.x = hpw
		_sh_fill.position.x = 2.0 + hpw
		_sh_fill.size.x = shw
		_sh_fill.color = Color(0.42, 0.96, 1.0, 0.94) if msh_now > 0 else Color(0.92, 0.96, 1.0, 0.88)
		_lbl_hp.text = ("HP %d/%d (+%d)" % [hp_now, hp_max, sh_now]) if sh_now > 0 else ("HP %d / %d" % [hp_now, hp_max])

	var mg: float = float(sim.hero.get("mech_gauge", 0.0))
	var oh_p: float = float(sim.hero.get("mech_overheat_t", 0.0))
	var mech_rdy: bool = (not in_mech) and (oh_p <= 0.05) and (mg >= 100.0)
	if not _prev_mech_ready and mech_rdy:
		_mech_ready_flash_t = 0.55
	_prev_mech_ready = mech_rdy
	_mech_ready_flash_t = maxf(0.0, _mech_ready_flash_t - dt)
	var rdy_p: float = 0.5 + 0.5 * sin(time_acc * 11.5)

	if in_mech:
		var mt: float = float(sim.hero.get("mech_active_t", 0.0))
		var mr: float = clampf(mt / maxf(1.0, float(sim.hero.get("mech_max_t", MechReg.MECH_PVP_DURATION_SEC))), 0.0, 1.0)
		var can_ov_a: bool = sim.can_trigger_mech_overload(sim.hero)
		_mech_fill.size.x = 232.0 * mr
		_mech_fill.color = Color(1.0, 0.42 + 0.30 * rdy_p, 0.16) if can_ov_a else Color(1.0, 0.72, 0.22)
		var m_t: String = ("กด [R] ระเบิดแกน! (%.0f วิ)" % ceil(mt)) if can_ov_a else ("ร่างหุ่นรูน: %.0f วิ" % ceil(mt))
		if _btn_mech_r.text != m_t: _btn_mech_r.text = m_t
		if _hud_prev_mech_mode != (3 if can_ov_a else 2):
			_hud_prev_mech_mode = 3 if can_ov_a else 2
			_pc_mech_cd_rect.size.y = 0.0
			_pc_mech_name_lbl.text = "ระเบิด!" if can_ov_a else "หุ่น!"
			_pc_mech_icon.modulate = Color(1.22, 0.84, 0.56, 1.0) if can_ov_a else Color(1.15, 1.10, 0.95, 1.0)
			_pc_mech_flash_rect.color.a = 0.0
		var mt_s: String = "%.0f" % ceil(mt)
		if _pc_mech_cd_lbl.text != mt_s: _pc_mech_cd_lbl.text = mt_s
	elif mech_rdy:
		_hud_prev_mech_mode = 1
		_mech_fill.size.x = 232.0
		_mech_fill.color = Color(1.0, 0.80 * rdy_p + 0.20, 0.16)
		if _btn_mech_r.text != "READY! กด [R] แปลงหุ่น!": _btn_mech_r.text = "READY! กด [R] แปลงหุ่น!"
		_pc_mech_cd_rect.size.y = 0.0
		if _pc_mech_cd_lbl.text != "": _pc_mech_cd_lbl.text = ""
		if _pc_mech_name_lbl.text != "READY!": _pc_mech_name_lbl.text = "READY!"
		_pc_mech_flash_rect.color = Color(1.0, 0.95, 0.45, maxf(0.18 + 0.34 * rdy_p, (_mech_ready_flash_t / 0.55) * 0.82))
	elif oh_p > 0.05:
		var oh_i: int = int(ceil(oh_p))
		if _hud_prev_mech_mode != 4 or oh_i != _hud_prev_mech_pct:
			_hud_prev_mech_mode = 4
			_hud_prev_mech_pct = oh_i
			_mech_fill.size.x = 232.0 * clampf(oh_p / MechReg.MECH_OVERHEAT_COOLDOWN_SEC, 0.0, 1.0)
			_mech_fill.color = Color(0.92, 0.36, 0.24, 0.90)
			_btn_mech_r.text = "พักแกนหุ่น: %d วิ" % oh_i
			_pc_mech_cd_rect.size.y = 68.0 * clampf(oh_p / MechReg.MECH_OVERHEAT_COOLDOWN_SEC, 0.0, 1.0)
			_pc_mech_cd_lbl.text = "%ds" % oh_i
			_pc_mech_name_lbl.text = "พักแกน"
			_pc_mech_icon.modulate = Color(0.32, 0.26, 0.28, 0.88)
			_pc_mech_flash_rect.color.a = 0.0
	else:
		var mpct: int = int(round(mg))
		var mc: bool = (_hud_prev_mech_mode != 0)
		if mc or mpct != _hud_prev_mech_pct:
			_hud_prev_mech_mode = 0
			_hud_prev_mech_pct = mpct
			_mech_fill.size.x = 232.0 * clampf(mg / 100.0, 0.0, 1.0)
			_mech_fill.color = Color(0.24, 0.80, 1.0, 0.88)
			_btn_mech_r.text = "หุ่นรูน [R]: %d%%" % mpct
			_pc_mech_cd_rect.size.y = 68.0 * clampf(1.0 - mg / 100.0, 0.0, 1.0)
			_pc_mech_cd_lbl.text = "%d%%" % mpct
			if mc:
				_pc_mech_name_lbl.text = "หุ่น"
				_pc_mech_icon.modulate = Color(0.32, 0.34, 0.42, 0.88)
				_pc_mech_flash_rect.color.a = 0.0

	# Update 6 PC Slots (`Normal`, `Q`, `E`, `Chest`, `Dash`, `Potion`)
	var cds: Array = sim.hero.get("skill_cds", [])
	var holds: Array = sim.hero.get("skill_cd_hold", [])
	var mcds: Array = sim.hero.get("skill_max_cds", [4.4, 10.4, 1.0, 1.0, 18.0, 6.5, 14.0])
	var map_idx: Array = [-1, 0, 1, 4, 5, 6]
	for i in range(6):
		var c_idx: int = int(map_idx[i])
		var cd_v: float = float(sim.hero.get("atk_cd", 0.0)) if c_idx == -1 else (float(cds[c_idx]) if c_idx < cds.size() else 0.0)
		var hold_v: float = 0.0 if c_idx == -1 else (float(holds[c_idx]) if c_idx < holds.size() else 0.0)
		var max_v: float = maxf(0.1, float(sim.hero.get("atk_cd_last", 0.86))) if c_idx == -1 else (maxf(0.1, float(mcds[c_idx])) if c_idx < mcds.size() else 1.0)
		if c_idx != -1 and _slot_prev_cd[i] > 0.05 and cd_v <= 0.05:
			_slot_ready_flash[i] = 0.44
		_slot_prev_cd[i] = cd_v
		if _slot_ready_flash[i] > 0.0:
			_slot_ready_flash[i] = maxf(0.0, _slot_ready_flash[i] - dt)
		var fl_r: float = clampf(_slot_ready_flash[i] / 0.44, 0.0, 1.0)
		_slot_flash_rects[i].color = Color(1.0, 0.96, 0.56, fl_r * 0.82)

		if hold_v > 0.02:
			_slot_cd_rects[i].size.y = 0.0
			_slot_cd_lbls[i].text = ""
			_slot_icons[i].modulate = Color(1.18, 1.20, 1.15, 1.0)
		elif cd_v > 0.05 and c_idx != -1:
			_slot_cd_rects[i].size.y = 68.0 * clampf(cd_v / max_v, 0.0, 1.0)
			_slot_cd_lbls[i].text = ("%d" % int(ceil(cd_v))) if cd_v >= 2.0 else ("%.1f" % cd_v)
			_slot_icons[i].modulate = Color(0.24, 0.26, 0.34, 0.88)
		elif cd_v > 0.05 and c_idx == -1:
			_slot_cd_rects[i].size.y = 68.0 * clampf(cd_v / max_v, 0.0, 1.0) * 0.55
			_slot_cd_lbls[i].text = ""
			_slot_icons[i].modulate = Color(0.85, 0.85, 0.90, 1.0)
		else:
			_slot_cd_rects[i].size.y = 0.0
			_slot_cd_lbls[i].text = ""
			_slot_icons[i].modulate = Color(1.0 + 0.35 * fl_r, 1.0 + 0.32 * fl_r, 1.0 + 0.15 * fl_r, 1.0)

	if mobile_rov != null and mobile_rov.active_mobile_mode:
		mobile_rov.sync_from_hotbar(_hotbar_icon_ids, sim)
		_sync_mobile_extra_rects()
	_sync_team_button_and_buff_strip(dt)


# === ONLINE NETWORK SIGNAL HANDLERS ===

func _on_online_status_changed(status_text: String, _online_count: int) -> void:
	if _lbl_online_hud != null and in_lobby:
		_lbl_online_hud.text = status_text
	if online_ws == null or not online_ws.is_connected_online:
		_was_online_toast_shown = false
		return
	if not in_lobby and not _was_online_toast_shown:
		_was_online_toast_shown = true
		_show_toast("◆ เชื่อมต่อเซิร์ฟเวอร์สนามรบ 10v10 สำเร็จ!", 2.2)


func _on_gvg_state_changed(st: Dictionary) -> void:
	var cur_fo: String = str(st.get("fo", "neutral"))
	if cur_fo != _prev_flag_owner:
		if (cur_fo == "blue" or cur_fo == "red") and not in_lobby and audio_mgr != null:
			audio_mgr.play_sfx("level_up", 0.03, -3.5)
		_prev_flag_owner = cur_fo
	var cur_win: String = str(st.get("wn", ""))
	if cur_win.is_empty():
		_match_reward_paid = false
	if cur_win != _prev_winner:
		if not cur_win.is_empty() and not in_lobby:
			if audio_mgr != null:
				audio_mgr.play_sfx("fanfare_win", 0.02, 0.0)
			if not _match_reward_paid:
				_match_reward_paid = true
				_grant_online_pvp_match_reward(cur_win)
		_prev_winner = cur_win


func _grant_online_pvp_match_reward(winner_team: String) -> void:
	## Syncs Online 10v10 PvP Arena match completion rewards (Gold + Regional Crafting Mats) back into SharedHeroProfile!
	## Anti-AFK & Anti-Spectator Gate: spectators and idle 0-damage/0-heal players do NOT farm Gold/Mats!
	if online_ws != null and bool(online_ws.my_spectator):
		return
	var h_dmg_m: float = float(sim.total_hero_dmg) if sim != null else 0.0
	var h_heal_m: float = float(sim.get("total_hero_heal")) if (sim != null and sim.get("total_hero_heal") != null) else 0.0
	if h_dmg_m <= 1.0 and h_heal_m <= 1.0:
		_show_toast("◆ ไม่ได้เข้าร่วมต่อสู้ — ไม่ได้รับรางวัล AFK", 3.0)
		return
	var my_team: String = str(online_ws.my_team) if (online_ws != null and not str(online_ws.my_team).is_empty()) else "blue"
	var won: bool = (winner_team == my_team)
	var add_gold: int = 250 if won else 120
	var mat_cnt: int = 2 if won else 1
	const MAT_POOL := ["emerald_wood", "gold_scale", "moon_talisman", "steam_crystal"]
	var prof: Dictionary = SharedProfile.load_profile()
	var cur_gold: int = maxi(0, int(prof.get("hero_gold", 0))) + add_gold
	var mats_d: Dictionary = (prof.get("materials", {}) as Dictionary).duplicate() if (prof.get("materials", null) is Dictionary) else {}
	var rng_r := RandomNumberGenerator.new()
	rng_r.randomize()
	var pick_m: String = MAT_POOL[rng_r.randi_range(0, MAT_POOL.size() - 1)]
	mats_d[pick_m] = maxi(0, int(mats_d.get(pick_m, 0))) + mat_cnt
	SharedProfile.patch_profile({"hero_gold": cur_gold, "materials": mats_d})
	var m_nm: String = str((EquipReg.MATS.get(pick_m, {}) as Dictionary).get("name_th", pick_m))
	_show_toast("★ จบศึก PvP 3D! ส่งรางวัล +%d G + %s x%d เข้าคลังโลกเปิดแล้ว!" % [add_gold, m_nm, mat_cnt], 4.2)


func _on_lobby_denied(msg: String) -> void:
	if in_lobby:
		_set_lobby_visible(false)
	_show_toast("[!] " + msg, 2.8)


func _eject_broken_mech() -> void:
	sim.hero["mech_shield"] = 0.0
	sim.hero["mech_shield_max"] = 0.0
	sim.hero["mech_active_t"] = 0.0
	sim.hero["mech_transform_t"] = 0.0
	sim.hero["was_mech_active"] = false
	sim.hero["overdrive_active_t"] = 0.0
	sim.hero["mech_overheat_t"] = MechReg.MECH_OVERHEAT_COOLDOWN_SEC
	sim.hero["mech_gauge"] = 0.0
	sim.hero["stun_t"] = maxf(float(sim.hero.get("stun_t", 0.0)), 0.65)
	sim._set_skill_shout(sim.hero, "เกราะหุ่นแตก!", Color(1.0, 0.34, 0.22), 1.55)
	if audio_mgr != null:
		audio_mgr.play_sfx("wall_slam")
		audio_mgr.play_sfx("mech_door_close")


func _on_gvg_warp_requested(sim_pos: Vector2, _team: String, is_spectator: bool) -> void:
	var is_reset: bool = (online_ws != null and online_ws.last_warp_is_reset)
	if online_ws != null:
		online_ws.last_warp_is_reset = false
	if in_lobby:
		return
	if not is_spectator and not is_reset and not bool(sim.hero.get("alive", true)):
		return # Never allow regular team-warp to resurrect a dead player for free!
	sim.hero["pos"] = sim_pos.clamp(GvgArenaBuilder.ARENA_MIN, GvgArenaBuilder.ARENA_MAX)
	if is_reset:
		_hero_revive_t = 0.0
		_cancel_aiming()
		sim.pending_attacks.clear()
		sim.active_channels.clear()
		sim.projectiles.clear()
		sim.hero["alive"] = true
		sim.hero["hp"] = int(sim.hero["max_hp"])
		sim.hero["shield"] = 0.0
		sim.hero["mech_shield"] = 0.0
		sim.hero["mech_shield_max"] = 0.0
		sim.hero["mech_active_t"] = 0.0
		sim.hero["mech_transform_t"] = 0.0
		sim.hero["was_mech_active"] = false
		sim.hero["overdrive_active_t"] = 0.0
		sim.hero["mech_gauge"] = 0.0
		sim.hero["mech_overheat_t"] = 0.0
		sim.hero["mech_pvp_ext_used"] = 0.0
		sim.hero["stun_t"] = 0.0; sim.hero["slow_t"] = 0.0; sim.hero["heavy_slow_t"] = 0.0
		sim.hero["armor_break_t"] = 0.0; sim.hero["anti_heal_t"] = 0.0; sim.hero["anti_heal_pct"] = 0.0
		sim.hero["slide_t"] = 0.0; sim.hero["pull_imm_t"] = 0.0; sim.hero["cc_immune_t"] = 0.0
		sim.hero["cc_dr_stack"] = 0; sim.hero["cc_dr_t"] = 0.0
		sim.hero["pvp_burst_win_d"] = 0.0; sim.hero["pvp_in_ref_win_d"] = 0.0; sim.hero["pvp_ref_win_d"] = 0.0
		sim.hero["iframe_t"] = 2.0
		sim.hero["perfect_guard_kind"] = "spawn"
		var cds_r: Array = sim.hero.get("skill_cds", [])
		for ci in range(cds_r.size()):
			cds_r[ci] = 0.0
		_pvp_focus_hits.clear()
	if is_spectator:
		sim.hero["alive"] = true
		sim.hero["hp"] = int(sim.hero["max_hp"])
		target_zoom = CAM_ZOOM_SPEC_MAX
	elif not is_reset:
		sim.hero["iframe_t"] = maxf(float(sim.hero.get("iframe_t", 0.0)), 1.5)


func _on_remote_vfx_received(peer_id: int, vd: Dictionary) -> void:
	if in_lobby or sim == null:
		return
	var fp := Vector2(float(vd.get("fx", 52.0)), float(vd.get("fy", 52.0)))
	var tp := Vector2(float(vd.get("tx", fp.x)), float(vd.get("ty", fp.y)))
	var dist_sq: float = (sim.hero["pos"] as Vector2).distance_squared_to(tp)
	var is_spec_v: bool = online_ws != null and online_ws.my_spectator
	var cam_vfx_r: float = clampf((cam.size * 1.65 + 7.5) if cam != null else 23.0, 18.0, 26.5)
	var max_d2: float = 1200.0 if is_spec_v else (cam_vfx_r * cam_vfx_r)
	if dist_sq > max_d2:
		return
	var is_human_vfx: bool = (peer_id > 0)
	var raw_kind: String = str(vd.get("k", "slash_arc"))
	# Stamp overhead Skill Bar on ANY remote player or bot whenever they cast a skill + crisp spatial "เสียงติ้ง" (`charge_ping_1`)!
	var sk_nm_in: String = str(vd.get("sn", "")).strip_edges()
	if not sk_nm_in.is_empty() and online_ws != null and online_ws.remote_players.has(peer_id):
		var rp_sk: Dictionary = online_ws.remote_players[peer_id] as Dictionary
		rp_sk["skill_bar_txt"] = sk_nm_in
		rp_sk["skill_bar_t"] = 1.28
		rp_sk["skill_bar_max"] = 1.28
		if audio_mgr != null and dist_sq <= 16.0 * 16.0:
			var now_ms_p: int = Time.get_ticks_msec()
			if now_ms_p - _last_remote_ping_ms >= 340:
				_last_remote_ping_ms = now_ms_p
				var att_p: float = lerpf(-5.0, -18.0, clampf(sqrt(dist_sq) / 16.0, 0.0, 1.0))
				audio_mgr.play_sfx("charge_ping_1", 0.03, att_p, false)
	if raw_kind == "cast_bar" or raw_kind.is_empty():
		return
	# Spatialized remote combat SFX (strictly rate-limited for BOTH humans & bots + distance culled at 16m!)
	if audio_mgr != null and dist_sq <= 256.0:
		var now_ms_sfx: int = Time.get_ticks_msec()
		var min_gap: int = 110 if is_mobile_device else (55 if is_human_vfx else 85)
		if now_ms_sfx - _last_remote_sfx_ms >= min_gap:
			_last_remote_sfx_ms = now_ms_sfx
			var dist_m: float = sqrt(dist_sq)
			var sfx_key: String = "slash"
			match raw_kind:
				"earth_shatter", "hammer_slam": sfx_key = "hammer_e"
				"whirlwind": sfx_key = "sword_e"
				"chain_pull": sfx_key = "scythe_q_throw"
				"rifle_rain", "grenade_lob", "bullet_rain": sfx_key = "explosion"
				"rifle_shot", "sonic_shot", "rail_shot": sfx_key = "rifle_q" if raw_kind in ["rail_shot", "sonic_shot"] else "rifle_na"
				"vortex", "crescent_q": sfx_key = "staff_q"
				"heal_pulse", "heal_zone": sfx_key = "heal"
				"mech_burst": sfx_key = "mech_boom"
				_: sfx_key = "slash"
			audio_mgr.play_sfx_spatial(sfx_key, dist_m, 16.0, -5.0 if is_human_vfx else -7.5)
	var col: Color = Color.from_string(str(vd.get("c", "ffd859")), Color(1.0, 0.85, 0.35))
	var rad: float = maxf(1.2, float(vd.get("r", 2.2)))
	var is_m_v: bool = bool(vd.get("m", false))
	var dir_v: Vector2 = (tp - fp).normalized() if tp.distance_squared_to(fp) > 0.001 else Vector2.RIGHT
	# Remote Healing Sanctuary Zone (`heal_zone`)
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
	# Slash / Crescent 3D Ribbon VFX (`crescent_q` / `slash_arc`)
	if raw_kind == "crescent_q" or raw_kind == "slash_arc":
		var max_sl_cap: int = 16 if is_mobile_device else 28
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
	var max_sv_cap: int = 22 if is_mobile_device else 38
	if sim.skill_vfx.size() >= max_sv_cap:
		if is_human_vfx or raw_kind in ["heal_pulse", "mech_burst"]:
			for bi_ev in range(sim.skill_vfx.size()):
				if bool(sim.skill_vfx[bi_ev].get("remote_bot", false)):
					sim.skill_vfx.remove_at(bi_ev)
					break
		if sim.skill_vfx.size() >= max_sv_cap:
			return
	# Normalize dedicated server VFX aliases to exact AnimeSkillVfx3D kinds!
	# - rifle_shot (Normal Attack bullet/magic bolt) -> single slim tracer beam (arc_deg = 0.0, is_railshot = false)
	# - rail_shot / sonic_shot (Sniper Silver Railshot Q skill!) -> Piercing 10/10 Railgun Beam + 3 Sonic Rings + Muzzle Flash + Ground Scorch!
	# - grenade_lob / rifle_rain -> Full 3D arcing Rune Grenade + Explosion + Slow Field (1.80s)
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


func _on_remote_sfx_received(_from_id: int, sfx_id: String, pos: Vector2) -> void:
	if in_lobby or audio_mgr == null:
		return
	var now_ms: int = Time.get_ticks_msec()
	var min_gap: int = 110 if is_mobile_device else 65
	if now_ms - _last_remote_sfx_ms < min_gap:
		return
	var d: float = (sim.hero["pos"] as Vector2).distance_to(pos)
	if d <= 15.0:
		_last_remote_sfx_ms = now_ms
		audio_mgr.play_sfx_spatial(sfx_id, d, 15.0, -6.0)


func _on_bot_telegraph_received(td: Dictionary) -> void:
	if in_lobby or sim == null or online_ws == null:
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
	var d_tg_sq: float = (sim.hero["pos"] as Vector2).distance_squared_to(tpos)
	if not online_ws.my_spectator and d_tg_sq > 28.0 * 28.0:
		return
	if audio_mgr != null and d_tg_sq <= 16.0 * 16.0:
		var now_ms_tp: int = Time.get_ticks_msec()
		if now_ms_tp - _last_remote_ping_ms >= 340:
			_last_remote_ping_ms = now_ms_tp
			var att_tp: float = lerpf(-4.5, -18.0, clampf(sqrt(d_tg_sq) / 16.0, 0.0, 1.0))
			audio_mgr.play_sfx("charge_ping_1", 0.03, att_tp, false)
	var trad: float = clampf(float(td.get("r", 3.4)), 1.4, 6.5)
	var max_tg_cap: int = 8 if is_mobile_device else 16
	if sim.telegraphs.size() < max_tg_cap:
		sim.telegraphs.append({
			"shape": "circle", "owner_ref": {}, "owner_team": "monster",
			"origin": tpos, "target": tpos, "radius": trad,
			"elapsed": 0.0, "duration": tdur, "grace_left": 0.0, "resolved": false,
			"net_visual_only": true,
		})


func _on_pvp_hit_received(attacker_id: int, dmg: float, is_crit: bool, cc_type: String, cc_sec: float, pull_pos: Vector2) -> void:
	if in_lobby or (online_ws != null and online_ws.my_spectator) or not bool(sim.hero.get("alive", true)):
		return
	# Base Safe Sanctuary protection!
	if online_ws != null and (sim.hero["pos"] as Vector2).distance_to(online_ws.get_my_gvg_base()) <= GvgArenaBuilder.BASE_SAFE_R:
		return
	sim.hero["combat_tag_t"] = 2.5
	sim.hero["on_breeze_trail"] = false
	# Perfect Dodge on Dash i-frames! Non-dash boots (`guard`/`stride`) or spawn grace block cleanly without offensive PvP counter!
	if float(sim.hero.get("iframe_t", 0.0)) > 0.0 and cc_type != "reflect":
		if float(sim.hero.get("perfect_dodge_cd", 0.0)) <= 0.0:
			var pg_k_on: String = str(sim.hero.get("perfect_guard_kind", "spawn"))
			if pg_k_on == "spawn":
				return
			sim.hero["perfect_dodge_cd"] = 1.6
			var dpos_p: Vector2 = sim.hero["pos"] as Vector2
			if pg_k_on in ["guard", "stride"]:
				sim._push_skill_vfx({
					"kind": "perfect_dodge", "from": dpos_p, "to": dpos_p,
					"radius": 2.0, "col": Color(0.76, 0.92, 1.0),
					"owner_uid": int(sim.hero.get("uid", 0)), "life": 0.36, "max_life": 0.36,
				})
				sim._spawn_dmg_num(dpos_p, "» กันพริบตา!" if pg_k_on == "guard" else "» ก้าวหลบ!", Color(0.84, 0.94, 1.0), true, false, "perfect_dodge")
				if audio_mgr != null:
					audio_mgr.play_sfx("shield_hit")
				return
			sim.hero["buff_next_hit_t"] = maxf(float(sim.hero.get("buff_next_hit_t", 0.0)), 3.0)
			var cds: Array = sim.hero.get("skill_cds", [])
			if cds.size() >= 2:
				cds[0] = maxf(0.0, float(cds[0]) - 1.2)
				cds[1] = maxf(0.0, float(cds[1]) - 1.2)
			if float(sim.hero.get("mech_active_t", 0.0)) <= 0.0:
				sim.add_mech_gauge(sim.hero, 6.0, true)
			sim._push_skill_vfx({
				"kind": "perfect_dodge", "from": dpos_p, "to": dpos_p,
				"radius": 2.4, "col": Color(1.0, 0.88, 0.28),
				"owner_uid": int(sim.hero.get("uid", 0)), "life": 0.48, "max_life": 0.48,
			})
			sim._spawn_dmg_num(dpos_p, "» หลบพริบตา! (+25%)", Color(1.0, 0.90, 0.28), true, false, "perfect_dodge")
			if audio_mgr != null:
				audio_mgr.play_sfx("perfect_dodge")
		return

	# Receiver-Side Same-Skill DR (100% -> 65% -> 40% for skills, 100% -> 85% -> 72% for auto_!)
	var in_sid: String = online_ws.last_hit_sid if online_ws != null else ""
	var in_aoe: bool = online_ws.last_hit_aoe if online_ws != null else false
	var in_shb: bool = online_ws.last_hit_shb if online_ws != null else false
	var in_ah: float = online_ws.last_hit_ah if online_ws != null else 0.0
	var in_ap: float = online_ws.last_hit_ap if online_ws != null else 0.0
	var in_ab: float = online_ws.last_hit_ab if online_ws != null else 0.0
	if in_ab > 0.05:
		sim.hero["armor_break_t"] = maxf(float(sim.hero.get("armor_break_t", 0.0)), in_ab)
		if dmg <= 0.01:
			return
	var dmg_in_eff: float = dmg
	if not in_sid.is_empty() and cc_type != "reflect":
		dmg_in_eff *= sim._apply_same_skill_dr(sim.hero, in_sid, {"uid": attacker_id})

	# Reflect retaliation is ALREADY computed from post-mitigation damage: skip double Armor/DR mitigation!
	var is_ranged_me: bool = bool(sim.hero.get("is_ranged", false))
	var eff_d: float = dmg_in_eff
	if cc_type == "reflect":
		# V4 Blood Frenzy (melee) & Ally Blood Pact Aura resist 50% Reflect damage online!
		if (float(sim.hero.get("buff_lifesteal_t", 0.0)) > 0.0 and not is_ranged_me) or float(sim.hero.get("aura_blood_t", 0.0)) > 0.0:
			eff_d *= 0.50
	else:
		# Equalized Armor + Chest/Boots/Whirlwind DR + Unique-Attacker Focus-Fire DR (55% Hard Cap) + 32% Single-Hit & 65%/0.5s Burst Gate!
		var armor_v: float = float(sim.hero.get("armor", 50.0))
		if float(sim.hero.get("mech_active_t", 0.0)) > 0.0:
			armor_v *= MechReg.MECH_ARMOR_MULT
		if float(sim.hero.get("armor_break_t", 0.0)) > 0.0:
			armor_v *= 0.78
		if in_ap > 0.0:
			armor_v *= (1.0 - clampf(in_ap, 0.0, 0.45))
		eff_d = dmg_in_eff * (100.0 / (100.0 + maxf(0.0, armor_v)))
		var active_dr_chest: float = (0.14 if is_ranged_me else 0.22) if float(sim.hero.get("buff_dr_t", 0.0)) > 0.0 else ((0.10 if in_aoe else 0.0) if float(sim.hero.get("aura_aegis_t", 0.0)) > 0.0 else 0.0)
		var pirate_aoe_dr_me: float = 0.30 if (in_aoe and float(sim.hero.get("buff_lifesteal_t", 0.0)) > 0.0 and not is_ranged_me) else 0.0
		var boot_dr_me: float = (0.10 if is_ranged_me else 0.20) if float(sim.hero.get("buff_anchor_t", 0.0)) > 0.0 else 0.0
		var dr_me: float = active_dr_chest + pirate_aoe_dr_me + boot_dr_me + (0.20 if float(sim.hero.get("whirlwind_t", 0.0)) > 0.0 else 0.0)
		# Unique-Attacker Focus-Fire Protection: >= 3 DIFFERENT attackers within 1.8s grants +28% DR (never triggered by 1 enemy's multi-hit!)
		var keep_f: Array[Dictionary] = []
		for fh in _pvp_focus_hits:
			if time_acc - float(fh.get("t", 0.0)) <= 1.8:
				keep_f.append(fh)
		keep_f.append({"t": time_acc, "id": attacker_id})
		_pvp_focus_hits = keep_f
		var uniq_atk: Dictionary = {}
		for fh2 in _pvp_focus_hits:
			uniq_atk[int(fh2.get("id", 0))] = true
		if uniq_atk.size() >= 3:
			dr_me += 0.28
		eff_d *= (1.0 - minf(0.55, dr_me))

	# 32% Single-Hit Cap + 0.5s 65% Max HP Burst Gate + Per-Attacker 14%/s Reflect Cap (1:1 Local CombatSim!)
	var mhp_hat: float = float(maxi(1, int(sim.hero.get("max_hp", 1000))))
	eff_d = minf(eff_d, mhp_hat * 0.32)
	if cc_type == "reflect":
		var irw_t: float = float(sim.hero.get("pvp_in_ref_win_t", -9.0))
		var irw_d: float = float(sim.hero.get("pvp_in_ref_win_d", 0.0))
		if sim.sim_time - irw_t >= 1.0:
			irw_t = sim.sim_time; irw_d = 0.0
		eff_d = minf(eff_d, maxf(0.0, mhp_hat * 0.14 - irw_d))
		sim.hero["pvp_in_ref_win_t"] = irw_t
		sim.hero["pvp_in_ref_win_d"] = irw_d + eff_d
		if eff_d < 0.5:
			return
	else:
		var bw_t_h: float = float(sim.hero.get("pvp_burst_win_t", -9.0))
		var bw_d_h: float = float(sim.hero.get("pvp_burst_win_d", 0.0))
		if sim.sim_time - bw_t_h >= 0.50:
			bw_t_h = sim.sim_time; bw_d_h = 0.0
		eff_d = minf(eff_d, maxf(0.0, mhp_hat * 0.65 - bw_d_h))
		sim.hero["pvp_burst_win_t"] = bw_t_h
		sim.hero["pvp_burst_win_d"] = bw_d_h + eff_d
		if eff_d < 0.5:
			return

	# Active V4 Aegis Reflect Retaliation (Brass Plate: 24% melee / 10% ranged, x0.45 on AoE, capped 14% Max HP/s, zero reflect loop!)
	if float(sim.hero.get("buff_dr_t", 0.0)) > 0.0 and cc_type != "reflect" and attacker_id != 0 and online_ws != null and eff_d >= 4.0:
		var ref_pct_me: float = (0.10 if is_ranged_me else 0.24) * (0.45 if in_aoe else 1.0)
		var ref_d: float = eff_d * ref_pct_me
		var rw_t: float = float(sim.hero.get("pvp_ref_win_t", -9.0))
		var rw_d: float = float(sim.hero.get("pvp_ref_win_d", 0.0))
		if sim.sim_time - rw_t > 1.0:
			rw_t = sim.sim_time
			rw_d = 0.0
		var ref_cap_s: float = mhp_hat * 0.14
		ref_d = minf(ref_d, maxf(0.0, ref_cap_s - rw_d))
		if ref_d >= 2.0:
			sim.hero["pvp_ref_win_t"] = rw_t
			sim.hero["pvp_ref_win_d"] = rw_d + ref_d
			online_ws.send_pvp_hit(attacker_id, ref_d, false, "reflect", 0.0)
			if audio_mgr != null:
				audio_mgr.play_sfx("shield_hit", 0.06, -5.0)

	var dmg_i: int = maxi(1, int(round(eff_d)))
	var hat_id_me: String = str(loadout.get("head", "ghost_hood"))
	var hit_sh_me: bool = (float(sim.hero.get("shield", 0.0)) > 0.0) or (float(sim.hero.get("mech_shield", 0.0)) > 0.0) or (float(sim.hero.get("buff_dr_t", 0.0)) > 0.0)
	# Incoming Shield-Break (`hammer_e` / `mech_quake_e`) shreds regular shield 60% & Mech shield 35% before damage!
	if in_shb and cc_type != "reflect":
		if float(sim.hero.get("shield", 0.0)) > 0.0:
			sim.hero["shield"] = float(sim.hero["shield"]) * 0.40
		if float(sim.hero.get("mech_shield", 0.0)) > 0.0:
			sim.hero["mech_shield"] = float(sim.hero["mech_shield"]) * 0.65
	if float(sim.hero.get("mech_active_t", 0.0)) > 0.0 and float(sim.hero.get("mech_shield", 0.0)) > 0.0 and dmg_i > 0:
		var m_abs_me: float = minf(float(sim.hero["mech_shield"]), float(dmg_i))
		sim.hero["mech_shield"] = maxf(0.0, float(sim.hero["mech_shield"]) - m_abs_me)
		dmg_i = maxi(0, dmg_i - int(round(m_abs_me)))
	if float(sim.hero.get("mech_active_t", 0.0)) > 0.0 and float(sim.hero.get("mech_transform_t", 0.0)) <= 0.0 and float(sim.hero.get("mech_shield_max", 0.0)) > 0.0 and float(sim.hero.get("mech_shield", 0.0)) <= 0.01:
		_eject_broken_mech()
	var sh_v: float = float(sim.hero.get("shield", 0.0))
	if sh_v > 0.0 and dmg_i > 0:
		var abs_v: float = minf(sh_v, float(dmg_i))
		sim.hero["shield"] = sh_v - abs_v
		dmg_i = maxi(0, dmg_i - int(round(abs_v)))
	# Reflect is strictly NON-LETHAL (1:1 with Local CombatSim: leaves victim at >=1 HP!)
	var min_hp_floor: int = 1 if cc_type == "reflect" else 0
	sim.hero["hp"] = maxi(min_hp_floor, int(sim.hero["hp"]) - dmg_i)
	# Ironclad Helm triggers AFTER resolving the triggering hit (uses _grant_shield so shield_t is set cleanly!)
	if hat_id_me == "ironclad_helm" and int(sim.hero["hp"]) > 0 and float(sim.hero.get("hat_passive_cd", 0.0)) <= 0.0 and eff_d >= mhp_hat * 0.12:
		sim.hero["hat_passive_cd"] = 18.0
		sim._grant_shield(sim.hero, mhp_hat * (0.08 if is_ranged_me else 0.14))
		sim._set_skill_shout(sim.hero, "ปราการเหล็กกอธิก!", Color(0.84, 0.92, 1.00), 1.25)
		sim._push_skill_vfx({"kind": "hat_iron_guard", "from": sim.hero["pos"] as Vector2, "to": sim.hero["pos"] as Vector2, "radius": 1.85, "col": Color(0.80, 0.88, 1.00), "owner_uid": int(sim.hero.get("uid", 0)), "life": 0.50, "max_life": 0.50})
		if audio_mgr != null: audio_mgr.play_sfx("shield_hit")
	sim.hero["hurt_flash"] = 0.22
	sim.hero["hit_recoil_t"] = 0.16
	sim.hero["last_combat_t"] = sim.sim_time
	if online_ws != null and online_ws.remote_players.has(attacker_id):
		var atk_rp_d: Dictionary = online_ws.remote_players[attacker_id] as Dictionary
		sim.spawn_hit_light_rays(sim.hero, {"pos": atk_rp_d.get("pos", sim.hero["pos"]), "weapon_id": str(atk_rp_d.get("weapon_id", ""))}, is_crit, hit_sh_me, is_crit)
	else:
		sim.spawn_hit_light_rays(sim.hero, {}, is_crit, hit_sh_me, is_crit)
	if float(sim.hero.get("mech_active_t", 0.0)) <= 0.0:
		sim.add_mech_gauge(sim.hero, 2.2, true)
	sim._spawn_dmg_num(sim.hero["pos"] as Vector2, str(dmg_i), Color(1.0, 0.22, 0.22), is_crit, false, "player_hurt")

	# Physical Scythe/Harpoon/Vortex Pull -> Smooth Ease-Out Slide (ZERO 1-frame teleport!) + 4.0s Anti-Ping-Pong Immunity (1:1 main game!)
	var was_pulled: bool = false
	if pull_pos.x > -500.0 and float(sim.hero.get("cc_immune_t", 0.0)) <= 0.0 and float(sim.hero.get("pull_imm_t", 0.0)) <= 0.0 and int(sim.hero["hp"]) > 0:
		var prev_pp: Vector2 = sim.hero["pos"] as Vector2
		var new_pp: Vector2 = GvgArenaBuilder.clamp_pos_against_arena(pull_pos, float(sim.hero.get("radius", 0.55)), true)
		if sim.start_smooth_pull_to(sim.hero, new_pp, 4.0):
			_set_hero_move_target(Vector2(-1.0, -1.0))
			sim._push_skill_vfx({
				"kind": "chain_pull", "from": prev_pp, "to": new_pp,
				"radius": 1.6, "col": Color(0.84, 0.46, 1.0),
				"owner_uid": -999, "life": 0.42, "max_life": 0.42, "_net_sent": true,
			})
			_cancel_aiming()
			was_pulled = true

	# CC (Stun/Armor-Stun/Slow/Anti-Heal) — Captain Hat auto-cleanse, 3.5s Hard CC Immunity & Armor Break (-22%, 5s) handled inside sim._apply_cc!
	if in_ah > 0.05 and cc_type != "reflect":
		sim.hero["anti_heal_t"] = maxf(float(sim.hero.get("anti_heal_t", 0.0)), in_ah)
		sim.hero["anti_heal_pct"] = maxf(float(sim.hero.get("anti_heal_pct", 0.0)), 0.45)
	if cc_type == "anti_heal" and cc_sec > 0.0:
		sim.hero["anti_heal_t"] = maxf(float(sim.hero.get("anti_heal_t", 0.0)), cc_sec)
		sim.hero["anti_heal_pct"] = maxf(float(sim.hero.get("anti_heal_pct", 0.0)), 0.45)
	elif cc_type != "none" and cc_type != "reflect" and cc_sec > 0.0:
		var cc_eff: String = "slow" if cc_type == "pull" else cc_type
		if was_pulled and cc_eff == "stun":
			# Route Pull Stun through sim._apply_cc so it increments cc_dr_stack & respects 2-stun 3.5s immunity!
			sim._apply_cc(sim.hero, "stun", minf(0.75, cc_sec))
			if float(sim.hero.get("stun_t", 0.0)) > 0.0:
				_cancel_aiming()
		elif cc_eff in ["stun", "armor_stun"] and float(sim.hero.get("cc_immune_t", 0.0)) > 0.0:
			pass
		else:
			sim._apply_cc(sim.hero, cc_eff, cc_sec)
			if cc_eff in ["stun", "armor_stun"] and float(sim.hero.get("stun_t", 0.0)) > 0.0:
				_cancel_aiming()

	# Ghost Hood Automatic Passive: drop below 30% HP -> vanish 2s + 12% shield (via _grant_shield) + CC cleanse + +25% next hit (CD 18s!)
	if hat_id_me == "ghost_hood" and int(sim.hero["hp"]) > 0 and float(sim.hero["hp"]) <= mhp_hat * 0.30 and float(sim.hero.get("hat_passive_cd", 0.0)) <= 0.0:
		sim.hero["hat_passive_cd"] = 18.0
		sim.hero["buff_vanish_t"] = 2.0
		sim.hero["buff_next_hit_t"] = maxf(float(sim.hero.get("buff_next_hit_t", 0.0)), 3.5)
		sim._grant_shield(sim.hero, mhp_hat * 0.12)
		sim.hero["stun_t"] = 0.0; sim.hero["slow_t"] = 0.0; sim.hero["heavy_slow_t"] = 0.0
		sim._set_skill_shout(sim.hero, "ม่านหมอกรัตติกาล!", Color(1.00, 0.56, 0.78), 1.30)
		sim._push_skill_vfx({"kind": "hat_vanish", "from": sim.hero["pos"] as Vector2, "to": sim.hero["pos"] as Vector2, "radius": 2.1, "col": Color(0.86, 0.24, 0.44), "owner_uid": int(sim.hero.get("uid", 0)), "life": 0.68, "max_life": 0.68})
		if audio_mgr != null: audio_mgr.play_sfx("dodge")

	if int(sim.hero["hp"]) <= 0:
		sim.hero["alive"] = false
		sim.hero["mech_active_t"] = 0.0
		sim.hero["mech_shield"] = 0.0
		sim.hero["mech_shield_max"] = 0.0
		sim.hero["mech_gauge"] = float(sim.hero.get("mech_gauge", 0.0)) * 0.80
		_cancel_aiming()
		var h_die_p: Vector2 = sim.hero["pos"] as Vector2
		sim._push_skill_vfx({"kind": "death_shatter", "from": h_die_p, "to": h_die_p, "radius": 2.45, "col": Color(0.98, 0.84, 0.34), "soul_pillar": true, "owner_uid": -999, "life": 0.82, "max_life": 0.82, "_net_sent": true})
		if audio_mgr != null: audio_mgr.play_sfx("execute_finish")
		if online_ws != null:
			online_ws.report_death(attacker_id)
		_show_toast("[!] พ่ายแพ้! กำลังคืนชีพ ณ ฐานทีมใน 4 วินาที...", 3.8)


func _on_kill_event_received(ev: Dictionary) -> void:
	if in_lobby:
		return
	var my_pid: int = online_ws.my_peer_id if online_ws != null else 0
	GvgClassHud.show_kill_banner(_kill_banner_refs, ev, my_pid)
	if int(ev.get("kid", 0)) == my_pid and my_pid > 0:
		var mhp_k: int = maxi(1, int(sim.hero.get("max_hp", 1000)))
		sim.hero["hp"] = mini(mhp_k, int(sim.hero["hp"]) + int(round(float(mhp_k) * 0.12)))
		if float(sim.hero.get("mech_active_t", 0.0)) > 0.0:
			var ext_u_a: float = float(sim.hero.get("mech_pvp_ext_used", 0.0))
			var add_s_a: float = minf(MechReg.MECH_PVP_KILL_EXTEND_SEC, maxf(0.0, MechReg.MECH_PVP_MAX_EXTEND_SEC - ext_u_a))
			if add_s_a > 0.05:
				sim.hero["mech_active_t"] = float(sim.hero["mech_active_t"]) + add_s_a
				sim.hero["mech_pvp_ext_used"] = ext_u_a + add_s_a
				sim.hero["mech_max_t"] = maxf(float(sim.hero.get("mech_max_t", MechReg.MECH_PVP_DURATION_SEC)), float(sim.hero["mech_active_t"]))
				var msh_c_a: float = float(sim.hero.get("mech_shield_max", 0.0))
				if msh_c_a > 0.0:
					sim.hero["mech_shield"] = minf(msh_c_a, float(sim.hero.get("mech_shield", 0.0)) + float(mhp_k) * MechReg.MECH_PVP_KILL_SHIELD_PCT)
				sim._spawn_dmg_num(sim.hero["pos"] as Vector2, "◆ ขยายเวลาหุ่น +%.1f วิ!" % add_s_a, Color(0.32, 0.96, 1.0), true, false, "mech_ext")
		else:
			sim.add_mech_gauge(sim.hero, 15.0, true)
		sim.hero["hitstop_t"] = maxf(float(sim.hero.get("hitstop_t", 0.0)), 0.060)
		sim.cam_zoom_pulse_t = 0.28; sim.cam_zoom_pulse_dur = 0.28; sim.cam_zoom_pulse_amp = -0.58
		audio_mgr.play_sfx("execute_finish")


func _on_ally_heal_received(center: Vector2, radius: float, pct: float) -> void:
	if in_lobby or not bool(sim.hero.get("alive", true)) or (online_ws != null and online_ws.my_spectator):
		return
	var h_from_id: int = online_ws.last_heal_from_id if online_ws != null else 0
	if online_ws != null and h_from_id != 0 and h_from_id == online_ws.my_peer_id:
		return # Never double self-heal or poison own Focus Heal Sickness!
	if (sim.hero["pos"] as Vector2).distance_to(center) <= radius:
		var mhp: int = maxi(1, int(sim.hero.get("max_hp", 1000)))
		# Pass sender peer_id as healer ref so Focus Heal Sickness (100/55/25/10%) works online!
		var healer_ref: Dictionary = {"uid": h_from_id} if h_from_id != 0 else {"uid": -777}
		sim._apply_heal(healer_ref, sim.hero, float(mhp) * pct, true)


func _on_party_aura_received(cid: String, center: Vector2, radius: float) -> void:
	if in_lobby or not bool(sim.hero.get("alive", true)) or (online_ws != null and online_ws.my_spectator):
		return
	var hpos: Vector2 = sim.hero["pos"] as Vector2
	if hpos.distance_to(center) <= radius + 0.35:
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


func _on_remote_peer_left(pid: int) -> void:
	if _remote_player_nodes.has(pid):
		var anc: Node3D = _remote_player_nodes[pid]["anchor"] as Node3D
		if anc != null and is_instance_valid(anc):
			anc.queue_free()
		_remote_player_nodes.erase(pid)
	_remote_prev_alive.erase(pid)
	_remote_dying.erase(pid)


# === 3D DEPTH-TESTED CHARGE RING & SKILL AIMING INDICATORS (1:1 Main Game Parity!) ===

func _build_3d_charge_and_aim_rings() -> void:
	# 1. Shrinking Luminous Floor Charge Ring under Hero boots (Cyan -> Gold Stage 1 -> Orange Stage 2!)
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
	if (r > 1.0 || env_a <= 0.01) { discard; }
	float ang = atan(p.y, p.x);
	float ring_m = smoothstep(0.95, 0.89, r) * smoothstep(0.79, 0.85, r);
	float swirl = pow(0.5 + 0.5 * sin(ang * 3.0 - TIME * 7.5 + r * 6.0), 4.0) * smoothstep(0.92, 0.55, r) * smoothstep(0.35, 0.65, r) * stage_hi;
	float halo = exp(-pow((r - 0.87) * 8.0, 2.0)) * 0.30;
	float al = clamp(ring_m * 0.82 + swirl * 0.45 + halo, 0.0, 1.0) * env_a;
	if (al <= 0.004) { discard; }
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
	_aura_charge_mi.position = Vector3(0.0, 0.16, 0.0)
	_aura_charge_mi.material_override = _aura_charge_mat
	_aura_charge_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_aura_charge_mi.visible = false
	hero_anchor.add_child(_aura_charge_mi)

	# 2. Depth-Tested 3D Floor Aiming Indicators (Cone / Line / Circle / Max-Range)
	hero_aim_3d = Node3D.new()
	hero_aim_3d.name = "HeroAim3D"
	hero_aim_3d.visible = false
	entities_root.add_child(hero_aim_3d)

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
	vec3 rgb = mix(vec3(0.03, 0.05, 0.09), bright_c, clamp(fill * 2.5 + core_rim * 1.15 + wave * 1.4 + center_l * 1.4, 0.0, 1.0));
	ALBEDO = rgb;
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
	vec3 rgb = mix(vec3(0.03, 0.05, 0.09), bright_c, clamp(fill * 2.5 + core_edge * 1.15 + chev * 1.4 + tip_fill * 1.2 + center_l, 0.0, 1.0));
	ALBEDO = rgb;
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
	// Crisp Center Target Crosshair (+) so exact landing center is unmistakable!
	float cx = smoothstep(0.028, 0.008, abs(p.x)) * smoothstep(0.22, 0.16, abs(p.y));
	float cy = smoothstep(0.028, 0.008, abs(p.y)) * smoothstep(0.22, 0.16, abs(p.x));
	float center_cross = max(cx, cy) * show_cross * 0.85;
	float center_dot = smoothstep(0.055, 0.025, r) * show_cross * 0.85;
	float fill = smoothstep(0.94, 0.89, r) * 0.18;
	float al = clamp(max(fill + wave + outer_ticks + center_cross + center_dot, max(dark_halo * 0.62, core_rim * 0.92)), 0.0, 0.92);
	if (al <= 0.005) { discard; }
	vec3 bright_c = mix(col_line.rgb, vec3(1.0, 0.99, 0.92), clamp(core_rim * 0.46 + wave * 0.65 + outer_ticks * 0.6 + center_cross * 0.85 + center_dot, 0.0, 1.0));
	vec3 rgb = mix(vec3(0.03, 0.05, 0.09), bright_c, clamp(fill * 2.5 + core_rim * 1.15 + wave * 1.4 + outer_ticks + center_cross + center_dot, 0.0, 1.0));
	ALBEDO = rgb;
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


func _build_hero_buff_auras_3d() -> void:
	## 1:1 Main-Game Under-Feet 3D Buff Auras (Vampire Cross-Fangs, Paladin Thorns + 3 Orbiting Waist Shields, Fortress Octagon, Mech/Ready Ring, Crimson/Amber Rising Wisps & Boot Speed Wind Ribbons!)
	## Note: Persistent 3D Shield Dome + Ground Shield Ring is rendered universally by AnimeSkillVfx3D for ALL shielded units (Hero, Allies, Enemies, Bots)!
	hero_buff_auras_3d = Node3D.new()
	hero_buff_auras_3d.name = "HeroBuffAuras3D"
	hero_buff_auras_3d.visible = false
	hero_anchor.add_child(hero_buff_auras_3d)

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
	float al = 0.0;
	float hi = 0.0;
	if (mode_id < 0.5) {
		float fang = 0.72 + 0.16 * pow(max(0.0, cos(ang * 4.0)), 6.0);
		float d_f = abs(r - fang);
		float cross_l = pow(max(0.0, cos(ang * 4.0)), 18.0) * smoothstep(0.88, 0.76, r) * smoothstep(0.28, 0.45, r);
		al = clamp(smoothstep(0.065, 0.0, d_f) * 0.74 + cross_l * 0.58 + smoothstep(0.84, 0.15, r) * 0.06, 0.0, 1.0);
		hi = clamp(cross_l + smoothstep(0.025, 0.0, d_f) * 0.5, 0.0, 1.0);
	} else if (mode_id < 1.5) {
		float th = 0.74 + 0.14 * pow(max(0.0, cos(ang * 8.0)), 3.0);
		float d_th = abs(r - th);
		float d_in = abs(r - 0.58);
		al = clamp(smoothstep(0.060, 0.0, d_th) * 0.76 + smoothstep(0.045, 0.0, d_in) * 0.44 + smoothstep(0.82, 0.15, r) * 0.05, 0.0, 1.0);
		hi = clamp(smoothstep(0.76, 0.88, r) + smoothstep(0.020, 0.0, d_in) * 0.5, 0.0, 1.0);
	} else {
		float sec8 = 0.78539816;
		float a8 = mod(ang + 3.14159265, sec8) - sec8 * 0.5;
		float d_oct = r * cos(a8) / 0.9238795;
		float b_out = abs(d_oct - 0.86);
		float b_in  = abs(d_oct - 0.68);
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
	_sh_aura_floor_shared = sh_af
	_aura_floor_mat = ShaderMaterial.new()
	_aura_floor_mat.shader = sh_af
	_aura_floor_mat.set_shader_parameter("env_a", 0.0)
	_aura_floor_mi = MeshInstance3D.new()
	var pm_af := PlaneMesh.new()
	pm_af.size = Vector2(3.35, 3.35)
	_aura_floor_mi.mesh = pm_af
	_aura_floor_mi.position = Vector3(0.0, 0.16, 0.0)
	_aura_floor_mi.material_override = _aura_floor_mat
	_aura_floor_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_aura_floor_mi.visible = false
	hero_buff_auras_3d.add_child(_aura_floor_mi)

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
	_sh_aura_wisp_shared = sh_aw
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
	float soft_fill = smoothstep(0.90, 0.15, d) * 0.045 + exp(-pow((d - 0.88) * 9.0, 2.0)) * 0.15;
	float al = clamp(r_out * 0.72 + r_in * 0.42 + spokes * 0.56 + soft_fill, 0.0, 1.0) * env_a;
	if (al <= 0.004) discard;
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

	# 3 Compact Orbiting Paladin Waist Shields (Brass Plate Active Reflect!)
	_paladin_shields_3d = Node3D.new()
	_paladin_shields_3d.visible = false
	var sh_m := StandardMaterial3D.new()
	sh_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sh_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sh_m.albedo_color = Color(0.32, 0.76, 1.00, 0.84)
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

	# Smooth Tapered 3D Shader Wind Ribbons behind ankles during Speed Boost / Rune Overdrive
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
	_sh_wind_shared = sh_wind
	for rs in [
		{"x": -0.34, "y": 0.20, "z": -0.92, "w": 0.13, "len": 1.15, "rot_z": 0.22, "ph": 0.0},
		{"x":  0.34, "y": 0.24, "z": -0.96, "w": 0.13, "len": 1.18, "rot_z": -0.22, "ph": 2.1},
		{"x":  0.00, "y": 0.14, "z": -1.06, "w": 0.10, "len": 1.02, "rot_z": 0.0, "ph": 4.2},
	]:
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


func _sync_hero_buff_auras_3d(show_mech: bool, is_spec: bool) -> void:
	var hero_alive_a: bool = (not is_spec) and bool(sim.hero.get("alive", true))
	var t_bast: float = float(sim.hero.get("buff_bastion_t", 0.0))
	var t_anch: float = float(sim.hero.get("buff_anchor_t", 0.0))
	var t_dr: float = float(sim.hero.get("buff_dr_t", 0.0))
	var t_ls: float = float(sim.hero.get("buff_lifesteal_t", 0.0))
	var t_fr: float = float(sim.hero.get("buff_frenzy_t", 0.0))
	var mg_val: float = float(sim.hero.get("mech_gauge", 0.0))
	var show_mech_ring: bool = hero_alive_a and (show_mech or mg_val >= 100.0)
	if hero_buff_auras_3d != null:
		var any_buff_a: bool = hero_alive_a and (t_bast > 0.02 or t_anch > 0.02 or t_dr > 0.02 or t_ls > 0.02 or t_fr > 0.02 or show_mech_ring)
		hero_buff_auras_3d.visible = any_buff_a
		if any_buff_a:
			var mech_sc: float = 1.24 if show_mech else 1.0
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
				var fl_env: float = clampf(fl_t / 0.45, 0.0, 1.0) * (0.86 + 0.14 * sin(time_acc * 5.2))
				_aura_floor_mat.set_shader_parameter("col_main", fl_col)
				_aura_floor_mat.set_shader_parameter("col_acc", fl_acc)
				_aura_floor_mat.set_shader_parameter("mode_id", fl_mode)
				_aura_floor_mat.set_shader_parameter("env_a", fl_env * 0.52)
				_aura_floor_mi.rotation.y = time_acc * fl_spd
				_aura_floor_mi.scale = Vector3(mech_sc, 1.0, mech_sc)

			_aura_mech_mi.visible = show_mech_ring and (not _aura_floor_mi.visible)
			if _aura_mech_mi.visible:
				var mdef_a: Dictionary = MechReg.get_mech(str(sim.hero.get("mech_id", "blade_bot")))
				var mc_a: Color = mdef_a.get("aura_col", Color(1.0, 0.76, 0.24)) as Color
				var ma_a: Color = mdef_a.get("accent", Color(1.0, 0.96, 0.72)) as Color
				_aura_mech_mat.set_shader_parameter("col_main", mc_a)
				_aura_mech_mat.set_shader_parameter("col_acc", ma_a)
				_aura_mech_mat.set_shader_parameter("is_hex", 1.0 if show_mech else 0.0)
				_aura_mech_mat.set_shader_parameter("env_a", (0.48 if show_mech else 0.42) * (0.90 + 0.10 * sin(time_acc * 4.8)))
				_aura_mech_mi.rotation.y = time_acc * (0.65 if show_mech else 0.85)
				var m_r_sc: float = 0.98 if show_mech else 0.78
				_aura_mech_mi.scale = Vector3(m_r_sc, 1.0, m_r_sc)

			var w_t: float = maxf(t_ls, t_fr)
			_aura_wisp_mi.visible = w_t > 0.02
			if _aura_wisp_mi.visible:
				var w_env: float = clampf(w_t / 0.45, 0.0, 1.0) * (0.88 + 0.12 * sin(time_acc * 8.0))
				var is_ls: bool = (t_ls >= t_fr)
				_aura_wisp_mat.set_shader_parameter("col_bot", Color(0.92, 0.16, 0.28) if is_ls else Color(1.00, 0.68, 0.12))
				_aura_wisp_mat.set_shader_parameter("col_top", Color(1.00, 0.50, 0.58) if is_ls else Color(1.00, 0.94, 0.52))
				_aura_wisp_mat.set_shader_parameter("env_a", w_env * 0.88)
				_aura_wisp_mi.position.y = 1.62 if show_mech else 1.24
				_aura_wisp_mi.scale = Vector3(mech_sc * 0.88, mech_sc * 0.88, mech_sc * 0.88)

	if _paladin_shields_3d != null:
		var show_psh: bool = hero_alive_a and t_dr > 0.02
		_paladin_shields_3d.visible = show_psh
		if show_psh:
			_paladin_shields_3d.rotation.y = time_acc * 2.4
			var psc: float = 1.18 if show_mech else 0.96
			_paladin_shields_3d.scale = Vector3(psc, psc, psc)

	if _boot_speed_lines_3d != null:
		var show_spd: bool = hero_alive_a and bool(sim.hero.get("is_moving", false)) and sim.is_unit_speed_boosted(sim.hero)
		_boot_speed_lines_3d.visible = show_spd
		if show_spd:
			var pulse_s: float = 0.80 + 0.28 * sin(time_acc * 18.0)
			_boot_speed_lines_3d.scale = Vector3(1.0, 1.0, pulse_s)

	# Auto-hide baseline PvE rune circle under our feet when a dedicated chest floor aura or mech hex is active (1:1 Main Game!)
	if _hero_team_ring != null:
		var has_custom_fl: bool = (hero_buff_auras_3d != null and hero_buff_auras_3d.visible and ((_aura_floor_mi != null and _aura_floor_mi.visible) or (_aura_mech_mi != null and _aura_mech_mi.visible)))
		_hero_team_ring.visible = hero_alive_a and (not has_custom_fl)


func _build_weapon_charge_glint_3d() -> void:
	## 1:1 PvE Diegetic 3D Weapon Charge Glint ("แสงปิ้ง ✦"): Sustained Energy Aura + 4-Point Anime Star Flash + Shockwave Ring + Weapon Light!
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


func _update_weapon_charge_glint(dt: float, active_pack: Dictionary, show_mech_now: bool, is_spec: bool) -> void:
	if _wep_charge_glint_root == null:
		return
	if _charge_flash_t > 0.0:
		_charge_flash_t = maxf(0.0, _charge_flash_t - dt)
	var alive_h: bool = (not is_spec) and bool(sim.hero.get("alive", true))
	var is_charging: bool = alive_h and (aiming_slot >= 0)
	var combo_ember_tier: int = sim.combo_rank_tier if (alive_h and sim.combo_timer > 0.05 and sim.combo_rank_tier >= 4) else 0
	if not is_charging and _charge_flash_t <= 0.005 and combo_ember_tier <= 0:
		_wep_charge_glint_root.visible = false
		return

	_wep_charge_glint_root.visible = true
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
			_wep_charge_light.visible = (not OS.has_feature("web")) and not (is_mobile_device and Gfx5Tier.current_tier == 0)
			if _wep_charge_light.visible:
				_wep_charge_light.light_color = c_emb
				_wep_charge_light.light_energy = 0.42 if combo_ember_tier >= 6 else 0.26
		return

	var is_dash: bool = (aiming_slot == 5)
	var max_c: float = DASH_CHARGE_MAX_SEC if is_dash else CHARGE_MAX_SEC
	var cr: float = clampf(aiming_charge_t / max_c, 0.0, 1.0) if is_charging else 0.0
	var stage: int = (2 if cr >= 0.96 else (1 if cr >= 0.48 else 0)) if not is_dash else (2 if cr >= 0.96 else 0)

	var anchor_w: Vector3 = hero_anchor.position + Vector3(0.0, 1.18 if show_mech_now else 0.80, 0.0)
	var wn: Node3D = active_pack.get("weapon_node", null) as Node3D
	if not is_dash and wn != null and is_instance_valid(wn) and wn.is_inside_tree():
		var w_xf: Transform3D = wn.global_transform
		var w_dir: Vector3 = w_xf.basis.y.normalized()
		var fwd_h := Vector3(cos(float(sim.hero.get("facing", 0.0))), 0.0, sin(float(sim.hero.get("facing", 0.0))))
		anchor_w = w_xf.origin + w_dir * (0.64 if show_mech_now else 0.46) + fwd_h * 0.22
		if stage >= 1 and is_charging:
			var tr_amp: float = 0.020 if stage == 2 else 0.010
			anchor_w += Vector3(sin(time_acc * 58.0), cos(time_acc * 64.0), sin(time_acc * 51.0)) * tr_amp
	elif is_dash:
		anchor_w = hero_anchor.position + Vector3(0.0, 0.42, 0.0)
	_wep_charge_glint_root.global_position = anchor_w

	var c_cyan := Color(0.32, 0.94, 1.00)
	var c_gold := Color(1.00, 0.88, 0.28)
	var c_max  := Color(1.00, 0.56, 0.16)
	var cur_col: Color = c_max if stage == 2 else (c_gold if stage == 1 else c_cyan)
	if is_dash and stage >= 1:
		cur_col = c_gold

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

		_wep_pulse_ring_mi.visible = true
		var r_sc: float = lerpf(0.24, 1.28 if _charge_flash_stage >= 2 else 0.96, pow(u_f, 0.55)) * (1.22 if show_mech_now else 1.0)
		_wep_pulse_ring_mi.scale = Vector3(r_sc, r_sc, 1.0)
		_wep_pulse_ring_mat.set_shader_parameter("col_main", f_col)
		_wep_pulse_ring_mat.set_shader_parameter("env_a", (1.0 - u_f) * 0.88)
	elif is_charging and stage == 2:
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

	if _wep_charge_light != null:
		if OS.has_feature("web") or (is_mobile_device and Gfx5Tier.current_tier == 0):
			_wep_charge_light.visible = false
		else:
			var flash_boost: float = (_charge_flash_t / flash_dur) * (0.75 if _charge_flash_stage >= 2 else 0.45) if _charge_flash_t > 0.0 else 0.0
			var hold_e: float = (0.18 + cr * (0.68 if stage == 2 else 0.42)) if is_charging else 0.0
			_wep_charge_light.light_color = cur_col
			_wep_charge_light.light_energy = hold_e + flash_boost
			_wep_charge_light.visible = (_wep_charge_light.light_energy > 0.05)


func _build_pve_hero_extras_3d() -> void:
	## 1:1 Main-Game PvE Systems in PvP:
	## 1. Dramatic 0.75s Mech Transform 3D Light Pillar (`hero_transform_pillar`)
	## 2. Hover-Only Whisper-Thin White Range Ring (`_atk_range_ring_mi`)
	## 3. Real 3D Depth-Occluded Orbiting Star-Glow Buff Orbs + Comet Ribbons (`hero_orbit_buffs_3d`)
	hero_transform_pillar = MeshInstance3D.new()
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
	hero_transform_pillar.visible = false
	hero_transform_pillar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hero_anchor.add_child(hero_transform_pillar)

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
	_atk_range_ring_mat = ShaderMaterial.new()
	_atk_range_ring_mat.shader = sh_ar
	_atk_range_ring_mi = MeshInstance3D.new()
	var pm_ar := PlaneMesh.new()
	pm_ar.size = Vector2(2.0, 2.0)
	_atk_range_ring_mi.mesh = pm_ar
	_atk_range_ring_mi.material_override = _atk_range_ring_mat
	_atk_range_ring_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_atk_range_ring_mi.visible = false
	entities_root.add_child(_atk_range_ring_mi)

	hero_orbit_buffs_3d = Node3D.new()
	hero_orbit_buffs_3d.name = "HeroOrbitBuffs3D"
	hero_orbit_buffs_3d.visible = false
	entities_root.add_child(hero_orbit_buffs_3d)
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
	var st_rib := SurfaceTool.new()
	st_rib.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tail_arc: float = 0.74
	var half_w_r: float = 0.085
	for ti in range(14):
		var u0: float = float(ti) / 14.0
		var u1: float = float(ti + 1) / 14.0
		var a0: float = -tail_arc * (1.0 - u0)
		var a1: float = -tail_arc * (1.0 - u1)
		var p00 := Vector3(cos(a0), -half_w_r, sin(a0))
		var p01 := Vector3(cos(a0),  half_w_r, sin(a0))
		var p10 := Vector3(cos(a1), -half_w_r, sin(a1))
		var p11 := Vector3(cos(a1),  half_w_r, sin(a1))
		st_rib.set_uv(Vector2(u0, 0.0)); st_rib.add_vertex(p00)
		st_rib.set_uv(Vector2(u0, 1.0)); st_rib.add_vertex(p01)
		st_rib.set_uv(Vector2(u1, 1.0)); st_rib.add_vertex(p11)
		st_rib.set_uv(Vector2(u0, 0.0)); st_rib.add_vertex(p00)
		st_rib.set_uv(Vector2(u1, 1.0)); st_rib.add_vertex(p11)
		st_rib.set_uv(Vector2(u1, 0.0)); st_rib.add_vertex(p10)
	var tail_mesh: ArrayMesh = st_rib.commit()
	var orb_q := QuadMesh.new()
	orb_q.size = Vector2(0.56, 0.56)
	_orbit_buff_slots.clear()
	for _si in range(7):
		var sm_o := ShaderMaterial.new(); sm_o.shader = sh_star
		var omi := MeshInstance3D.new()
		omi.mesh = orb_q; omi.material_override = sm_o; omi.visible = false
		omi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hero_orbit_buffs_3d.add_child(omi)
		var sm_t := ShaderMaterial.new(); sm_t.shader = sh_tail
		var tmi := MeshInstance3D.new()
		tmi.mesh = tail_mesh; tmi.material_override = sm_t; tmi.visible = false
		tmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hero_orbit_buffs_3d.add_child(tmi)
		_orbit_buff_slots.append({"node": omi, "orb_mat": sm_o, "tail_node": tmi, "tail_mat": sm_t})


func _sync_pve_hero_extras_3d(dt: float, hpos3: Vector3, in_mech: bool, show_mech: bool, tr_t: float, is_spec: bool) -> void:
	var alive_h: bool = (not is_spec) and bool(sim.hero.get("alive", true))
	# 1. 0.75s Dramatic Mech Transform 3D Light Pillar
	if hero_transform_pillar != null and _transform_pillar_mat != null:
		if alive_h and tr_t > 0.01:
			var mdef_tr: Dictionary = MechReg.get_mech(str(sim.hero.get("mech_id", "blade_bot")))
			var ac_tr: Color = mdef_tr.get("aura_col", Color(0.42, 0.94, 1.0)) as Color
			hero_transform_pillar.visible = true
			if tr_t > MechReg.MECH_TRANSFORM_SWAP_AT:
				var p1: float = 1.0 - (tr_t - MechReg.MECH_TRANSFORM_SWAP_AT) / maxf(0.05, MechReg.MECH_TRANSFORM_SEC - MechReg.MECH_TRANSFORM_SWAP_AT)
				var rad_s: float = lerpf(1.45, 0.72, p1)
				hero_transform_pillar.scale = Vector3(rad_s, lerpf(0.25, 1.15, p1), rad_s)
				_transform_pillar_mat.albedo_color = Color(ac_tr.r, ac_tr.g, ac_tr.b, lerpf(0.18, 0.72, p1))
			else:
				var p2: float = 1.0 - (tr_t / maxf(0.05, MechReg.MECH_TRANSFORM_SWAP_AT))
				var rad_s2: float = lerpf(0.85, 2.20, p2)
				hero_transform_pillar.scale = Vector3(rad_s2, lerpf(1.25, 0.55, p2), rad_s2)
				_transform_pillar_mat.albedo_color = Color(ac_tr.r, ac_tr.g, ac_tr.b, lerpf(0.82, 0.0, p2))
		else:
			hero_transform_pillar.visible = false

	# 2. 3D Floating Pet beside Hero's shoulder
	if pet_node_3d != null:
		pet_node_3d.visible = alive_h
		if alive_h:
			var ppos2: Vector2 = sim.pet_state.get("pos", sim.hero["pos"]) as Vector2
			var pet_y: float = GvgArenaBuilder.sample_arena_y(ppos2) + (0.86 if in_mech else 0.62) + sin(time_acc * 3.1) * 0.085
			pet_node_3d.position = OverlayDraw.sim_to_3d(ppos2, pet_y)
			var pf: float = float(sim.pet_state.get("facing", 0.65))
			pet_node_3d.rotation = Vector3(float(sim.pet_state.get("pitch", 0.0)), -pf + PI * 0.5, float(sim.pet_state.get("bank", 0.0)))

	# 3. Hover-Only Whisper-Thin White Range Ring on PC skill buttons
	if _atk_range_ring_mi != null and _atk_range_ring_mat != null:
		var is_mob_t: bool = mobile_rov != null and mobile_rov.active_mobile_mode
		var hov_i: int = -1 if is_mob_t else _detect_hovered_hotbar_slot()
		var show_hr: bool = (not is_mob_t) and alive_h and (aiming_slot < 0) and (hov_i >= 0)
		_atk_range_ring_mi.visible = show_hr
		if show_hr:
			var hr: float = _get_hotbar_slot_range(hov_i)
			_atk_range_ring_mi.position = Vector3(hpos3.x, hpos3.y + 0.08, hpos3.z)
			_atk_range_ring_mi.scale = Vector3(hr, 1.0, hr)
			_atk_range_ring_mat.set_shader_parameter("col_line", Color(1.0, 1.0, 1.0))
			_atk_range_ring_mat.set_shader_parameter("env_a", 0.38)
			_atk_range_ring_mat.set_shader_parameter("line_px", clampf(0.044 / maxf(1.5, hr), 0.0075, 0.020))

	# 4. Real 3D Depth-Occluded Orbiting Star-Glow Buff Orbs (for active PvP combat buffs!)
	if hero_orbit_buffs_3d != null:
		hero_orbit_buffs_3d.position = hpos3
		var orb_cols: Array[Color] = []
		if alive_h:
			if float(sim.hero.get("buff_lifesteal_t", 0.0)) > 0.05: orb_cols.append(Color(0.96, 0.22, 0.34))
			if float(sim.hero.get("buff_dr_t", 0.0)) > 0.05: orb_cols.append(Color(0.70, 0.38, 0.96))
			if float(sim.hero.get("buff_frenzy_t", 0.0)) > 0.05: orb_cols.append(Color(0.24, 0.84, 0.96))
			if float(sim.hero.get("buff_bastion_t", 0.0)) > 0.05: orb_cols.append(Color(0.98, 0.80, 0.28))
			if float(sim.hero.get("buff_anchor_t", 0.0)) > 0.05: orb_cols.append(Color(0.68, 0.84, 1.00))
			if float(sim.hero.get("buff_sprint_t", 0.0)) > 0.05 or float(sim.hero.get("buff_swift_t", 0.0)) > 0.05: orb_cols.append(Color(0.36, 0.96, 0.78))
			if float(sim.hero.get("buff_next_hit_t", 0.0)) > 0.05: orb_cols.append(Color(1.00, 0.90, 0.28))
			# V4 5-Channel Chest Party-Buff Aura Orbit Orbs (distinct Royal Jewel colors!)
			if float(sim.hero.get("aura_blood_t", 0.0)) > 0.05 and float(sim.hero.get("buff_lifesteal_t", 0.0)) <= 0.05: orb_cols.append(Color(0.96, 0.26, 0.36))
			if float(sim.hero.get("aura_aegis_t", 0.0)) > 0.05 and float(sim.hero.get("buff_dr_t", 0.0)) <= 0.05: orb_cols.append(Color(0.68, 0.38, 0.96))
			if float(sim.hero.get("aura_haste_t", 0.0)) > 0.05 and float(sim.hero.get("buff_frenzy_t", 0.0)) <= 0.05: orb_cols.append(Color(0.24, 0.84, 0.96))
			if float(sim.hero.get("aura_grace_t", 0.0)) > 0.05: orb_cols.append(Color(0.24, 0.94, 0.56))
			if float(sim.hero.get("aura_bastion_t", 0.0)) > 0.05 and float(sim.hero.get("buff_bastion_t", 0.0)) <= 0.05: orb_cols.append(Color(0.98, 0.80, 0.28))
		var n_orbs: int = mini(orb_cols.size(), _orbit_buff_slots.size())
		hero_orbit_buffs_3d.visible = n_orbs > 0
		if n_orbs > 0:
			var orb_r: float = 0.64 if n_orbs >= 4 else 0.60
			var base_y: float = 0.56 if show_mech else 0.42
			for si in range(_orbit_buff_slots.size()):
				var slot: Dictionary = _orbit_buff_slots[si]
				var nd: Node3D = slot["node"] as Node3D
				var t_nd: Node3D = slot["tail_node"] as Node3D
				if si >= n_orbs:
					nd.visible = false; t_nd.visible = false; continue
				var cur_a: float = time_acc * 2.25 + float(si) * (TAU / float(n_orbs))
				var oy: float = base_y + sin(cur_a * 2.0 + float(si) * 0.85) * 0.012
				nd.visible = true
				nd.position = Vector3(cos(cur_a) * orb_r, oy, sin(cur_a) * orb_r)
				(slot["orb_mat"] as ShaderMaterial).set_shader_parameter("col_main", orb_cols[si])
				(slot["orb_mat"] as ShaderMaterial).set_shader_parameter("alpha_mult", 0.95)
				(slot["orb_mat"] as ShaderMaterial).set_shader_parameter("star_rot", time_acc * 1.4 + float(si) * 0.9)
				t_nd.visible = true
				t_nd.position = Vector3(0.0, oy, 0.0)
				t_nd.rotation.y = -cur_a
				t_nd.scale = Vector3(orb_r, 1.0, orb_r)
				(slot["tail_mat"] as ShaderMaterial).set_shader_parameter("col_main", orb_cols[si])
				(slot["tail_mat"] as ShaderMaterial).set_shader_parameter("alpha_mult", 0.90)

	# 5. X-Ray Silhouette through Towers / Pillars / Trees AND Overlapping Brawl Fighters/Mechs (fixed 30Hz wall-clock!)
	_xray_acc += dt
	if _xray_acc >= 0.033 and _hero_xray_mat != null and cam != null:
		var xray_dt: float = _xray_acc
		_xray_acc = 0.0
		var cam_back: Vector3 = cam.global_transform.basis.z.normalized()
		var occ: bool = false
		for hy in ([0.50, 1.15, 1.85] if show_mech else [0.35, 0.78, 1.25]):
			var pt := Vector3(hpos3.x, float(hy), hpos3.z)
			var r0: Vector3 = pt + cam_back * 45.0
			var r1: Vector3 = pt + cam_back * 0.42
			for ab in _arena_occluder_aabbs:
				if ab.intersects_segment(r0, r1):
					occ = true; break
			if occ: break
		var crowd_occ: bool = false
		if not occ and online_ws != null and bool(sim.hero.get("alive", true)):
			var hp2: Vector2 = sim.hero["pos"] as Vector2
			var cam_fwd_2d := Vector2(cam_back.x, cam_back.z).normalized()
			var close_cnt: int = 0
			for rp_v in online_ws.remote_players.values():
				if rp_v is Dictionary:
					var rp_d: Dictionary = rp_v as Dictionary
					if not bool(rp_d.get("alive", true)):
						continue
					var dv: Vector2 = (rp_d["pos"] as Vector2) - hp2
					var d2: float = dv.length_squared()
					var in_m_r: bool = float(rp_d.get("mech_active_t", 0.0)) > 0.0
					if in_m_r and d2 <= 4.8 and dv.dot(cam_fwd_2d) > -0.15:
						# Giant Mech overlapping near us -> instant Emerald X-Ray!
						crowd_occ = true
						break
					if d2 <= 3.6 and dv.dot(cam_fwd_2d) > -0.18:
						# Instant Emerald X-Ray as soon as EVEN 1 fighter overlaps in front of us!
						crowd_occ = true
						break
		var want_xray: float = 1.0 if occ else (0.94 if crowd_occ else 0.0)
		_hero_xray_alpha = lerpf(_hero_xray_alpha, want_xray, 1.0 - exp(-28.0 * xray_dt))
		if _hero_xray_alpha < 0.01: _hero_xray_alpha = 0.0
		_hero_xray_mat.set_shader_parameter("xray_strength", _hero_xray_alpha)
		# Detach X-Ray next_pass when unoccluded (after startup prewarm) -> eliminates permanent 3rd skinned render pass!
		if _mech_gpu_prewarm_f <= 0:
			var want_xp: bool = (_hero_xray_alpha > 0.01)
			var want_xi: int = 1 if want_xp else 0
			if want_xi != _last_arena_xray_attached:
				_last_arena_xray_attached = want_xi
				if hero_human_pack.has("root"):
					RigLoader.set_hero_xray_attached(hero_human_pack["root"] as Node, want_xp)
				if hero_mech_pack.has("root"):
					RigLoader.set_hero_xray_attached(hero_mech_pack["root"] as Node, want_xp)


func _detect_hovered_hotbar_slot() -> int:
	if _slot_btns.is_empty():
		return -1
	var mpos: Vector2 = get_viewport().get_mouse_position()
	for i in range(_slot_btns.size()):
		var b: Button = _slot_btns[i]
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
		var cid: String = str(sim.hero.get("chest_id", "pirate_coat"))
		return 4.2 if cid in ["herbal_coat", "bastion_cuirass"] else 2.6
	if slot_i == 4:
		var bdef: Dictionary = EquipReg.get_item_def("boots", str(sim.hero.get("boots_id", "captain_boots")))
		var bsk: Dictionary = bdef.get("skill", {}) as Dictionary
		return maxf(2.4, float(bsk.get("dist", 3.1)))
	return 1.85


func _ensure_remote_buff_fx(entry: Dictionary) -> Dictionary:
	var fx: Dictionary = entry.get("fx", {}) as Dictionary
	if not fx.is_empty():
		return fx
	# Share static meshes & immutable materials across ALL remote fighters (eliminates 200+ duplicate meshes & 100+ materials!)
	if _rem_fx_floor_mesh == null:
		_rem_fx_floor_mesh = PlaneMesh.new(); _rem_fx_floor_mesh.size = Vector2(3.15, 3.15)
		_rem_fx_wisp_mesh = CylinderMesh.new()
		_rem_fx_wisp_mesh.top_radius = 1.18; _rem_fx_wisp_mesh.bottom_radius = 0.86; _rem_fx_wisp_mesh.height = 2.20; _rem_fx_wisp_mesh.radial_segments = 16
		_rem_fx_wisp_mesh.cap_top = false; _rem_fx_wisp_mesh.cap_bottom = false
		_rem_fx_plate_mesh = BoxMesh.new(); _rem_fx_plate_mesh.size = Vector3(0.44, 0.54, 0.06)
		_rem_fx_gem_mesh = BoxMesh.new(); _rem_fx_gem_mesh.size = Vector3(0.15, 0.32, 0.08)
		_rem_fx_plate_mat = StandardMaterial3D.new()
		_rem_fx_plate_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_rem_fx_plate_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_rem_fx_plate_mat.albedo_color = Color(0.32, 0.76, 1.00, 0.82)
		_rem_fx_gem_mat = StandardMaterial3D.new()
		_rem_fx_gem_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_rem_fx_gem_mat.albedo_color = Color(1.00, 0.86, 0.36, 0.94)
		_rem_fx_wind_mesh = PlaneMesh.new(); _rem_fx_wind_mesh.size = Vector2(0.12, 1.05)
		_rem_fx_wind_mat_l = ShaderMaterial.new(); _rem_fx_wind_mat_l.shader = _sh_wind_shared; _rem_fx_wind_mat_l.set_shader_parameter("phase_off", 0.0)
		_rem_fx_wind_mat_r = ShaderMaterial.new(); _rem_fx_wind_mat_r.shader = _sh_wind_shared; _rem_fx_wind_mat_r.set_shader_parameter("phase_off", 2.2)
		_rem_fx_pillar_mesh = CylinderMesh.new(); _rem_fx_pillar_mesh.top_radius = 1.1; _rem_fx_pillar_mesh.bottom_radius = 1.4; _rem_fx_pillar_mesh.height = 8.0; _rem_fx_pillar_mesh.radial_segments = 16

	var anc: Node3D = entry["anchor"] as Node3D
	var fl_mat := ShaderMaterial.new()
	fl_mat.shader = _sh_aura_floor_shared
	fl_mat.set_shader_parameter("env_a", 0.0)
	var fl_mi := MeshInstance3D.new()
	fl_mi.mesh = _rem_fx_floor_mesh; fl_mi.position = Vector3(0.0, 0.15, 0.0)
	fl_mi.material_override = fl_mat; fl_mi.visible = false
	fl_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	anc.add_child(fl_mi)

	var ws_mat := ShaderMaterial.new()
	ws_mat.shader = _sh_aura_wisp_shared
	ws_mat.set_shader_parameter("env_a", 0.0)
	var ws_mi := MeshInstance3D.new()
	ws_mi.mesh = _rem_fx_wisp_mesh; ws_mi.position = Vector3(0.0, 1.38, 0.0)
	ws_mi.material_override = ws_mat; ws_mi.visible = false
	ws_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	anc.add_child(ws_mi)

	var pal := Node3D.new(); pal.visible = false
	for psi in range(3):
		var spiv := Node3D.new(); spiv.rotation.y = float(psi) * (TAU / 3.0)
		var plate := MeshInstance3D.new()
		plate.mesh = _rem_fx_plate_mesh; plate.position = Vector3(0.0, 1.08, 1.12); plate.material_override = _rem_fx_plate_mat
		plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		spiv.add_child(plate)
		var gem := MeshInstance3D.new()
		gem.mesh = _rem_fx_gem_mesh; gem.position = Vector3(0.0, 1.08, 1.14); gem.material_override = _rem_fx_gem_mat
		gem.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		spiv.add_child(gem)
		pal.add_child(spiv)
	anc.add_child(pal)

	var wind := Node3D.new(); wind.visible = false
	for wi in [-0.32, 0.32]:
		var wmi := MeshInstance3D.new(); wmi.mesh = _rem_fx_wind_mesh
		wmi.material_override = _rem_fx_wind_mat_l if wi < 0.0 else _rem_fx_wind_mat_r
		wmi.position = Vector3(wi, 0.20, -0.92); wmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wind.add_child(wmi)
	anc.add_child(wind)

	var pil := MeshInstance3D.new()
	pil.mesh = _rem_fx_pillar_mesh; pil.position = Vector3(0.0, 4.0, 0.0); pil.visible = false
	pil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pmat := StandardMaterial3D.new()
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	pmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	pil.material_override = pmat
	anc.add_child(pil)

	fx = {"fl_mi": fl_mi, "fl_mat": fl_mat, "ws_mi": ws_mi, "ws_mat": ws_mat, "pal": pal, "wind": wind, "pil": pil, "pil_mat": pmat}
	entry["fx"] = fx
	return fx


func _sync_remote_buff_fx(entry: Dictionary, rp: Dictionary, show_m: bool, dt: float) -> void:
	var t_ls: float = float(rp.get("buff_lifesteal_t", 0.0))
	var t_dr: float = float(rp.get("buff_dr_t", 0.0))
	var t_fr: float = float(rp.get("buff_frenzy_t", 0.0))
	var t_bs: float = float(rp.get("buff_bastion_t", 0.0))
	var is_spd: bool = bool(rp.get("speed_boost", false)) and bool(rp.get("is_moving", false))
	var tr_t: float = maxf(0.0, float(entry.get("tr_t", 0.0)) - dt)
	entry["tr_t"] = tr_t
	var any_fx: bool = (t_ls > 0.05 or t_dr > 0.05 or t_fr > 0.05 or t_bs > 0.05 or is_spd or tr_t > 0.01)
	var fx: Dictionary = entry.get("fx", {}) as Dictionary
	if not any_fx and fx.is_empty():
		return
	if fx.is_empty():
		fx = _ensure_remote_buff_fx(entry)

	var fl_mi: MeshInstance3D = fx["fl_mi"] as MeshInstance3D
	var fl_mat: ShaderMaterial = fx["fl_mat"] as ShaderMaterial
	var fl_t: float = 0.0
	var fl_mode: float = 2.0
	var fl_col := Color(0.72, 0.86, 1.0)
	var fl_acc := Color(1.0, 1.0, 1.0)
	var fl_spd: float = 0.5
	if t_ls > 0.05:
		fl_t = t_ls; fl_mode = 0.0; fl_col = Color(0.94, 0.20, 0.32); fl_acc = Color(1.0, 0.56, 0.62); fl_spd = -0.95
	elif t_dr > 0.05:
		fl_t = t_dr; fl_mode = 1.0; fl_col = Color(0.24, 0.62, 1.00); fl_acc = Color(1.0, 0.84, 0.36); fl_spd = 0.72
	elif t_bs > 0.05:
		fl_t = t_bs; fl_mode = 2.0; fl_col = Color(0.72, 0.86, 1.00); fl_acc = Color(0.96, 0.99, 1.00); fl_spd = 0.45
	fl_mi.visible = fl_t > 0.05
	if fl_mi.visible:
		fl_mat.set_shader_parameter("col_main", fl_col)
		fl_mat.set_shader_parameter("col_acc", fl_acc)
		fl_mat.set_shader_parameter("mode_id", fl_mode)
		fl_mat.set_shader_parameter("env_a", 0.48)
		fl_mi.rotation.y = time_acc * fl_spd
		var sc_f: float = 1.20 if show_m else 1.0
		fl_mi.scale = Vector3(sc_f, 1.0, sc_f)
	var tr_nd: MeshInstance3D = entry.get("team_ring") as MeshInstance3D
	if tr_nd != null:
		# Enemy Reticle Ground Ring ALWAYS stays visible (even during buff auras!) so opponents are spotted in 0.05s!
		tr_nd.visible = true if str(entry.get("team_ring_kind", "")) == "red" else (not fl_mi.visible)

	var ws_mi: MeshInstance3D = fx["ws_mi"] as MeshInstance3D
	var ws_mat: ShaderMaterial = fx["ws_mat"] as ShaderMaterial
	var w_t: float = maxf(t_ls, t_fr)
	ws_mi.visible = w_t > 0.05
	if ws_mi.visible:
		var is_ls: bool = t_ls >= t_fr
		ws_mat.set_shader_parameter("col_bot", Color(0.92, 0.16, 0.28) if is_ls else Color(1.0, 0.68, 0.12))
		ws_mat.set_shader_parameter("col_top", Color(1.0, 0.50, 0.58) if is_ls else Color(1.0, 0.94, 0.52))
		ws_mat.set_shader_parameter("env_a", 0.82)

	var pal: Node3D = fx["pal"] as Node3D
	pal.visible = t_dr > 0.05
	if pal.visible:
		pal.rotation.y = time_acc * 2.4

	var wind: Node3D = fx["wind"] as Node3D
	wind.visible = is_spd

	var pil: MeshInstance3D = fx["pil"] as MeshInstance3D
	var pmat: StandardMaterial3D = fx["pil_mat"] as StandardMaterial3D
	if tr_t > 0.01:
		var mdef_r: Dictionary = MechReg.get_mech(str(rp.get("mech_id", "blade_bot")))
		var ac_r: Color = mdef_r.get("aura_col", Color(0.42, 0.94, 1.0)) as Color
		var u_p: float = 1.0 - clampf(tr_t / maxf(0.05, MechReg.MECH_TRANSFORM_SEC), 0.0, 1.0)
		pil.visible = true
		var rs_p: float = lerpf(1.4, 2.0, u_p)
		pil.scale = Vector3(rs_p, lerpf(1.2, 0.5, u_p), rs_p)
		pmat.albedo_color = Color(ac_r.r, ac_r.g, ac_r.b, (1.0 - u_p) * 0.78)
	else:
		pil.visible = false


func _compute_aim_target(slot_idx: int, cr: float) -> Dictionary:
	var hpos: Vector2 = sim.hero["pos"] as Vector2
	var mpos_s: Vector2 = (hpos + _mobile_aim_dir * _mobile_aim_dist) if _mobile_aim_active else _mouse_to_sim_ground(get_viewport().get_mouse_position())
	var raw_dir: Vector2 = (mpos_s - hpos)
	var dir2: Vector2 = _mobile_aim_dir.normalized() if (_mobile_aim_active and _mobile_aim_dir.length_squared() > 0.001) else (raw_dir.normalized() if raw_dir.length_squared() > 0.001 else Vector2.RIGHT.rotated(float(sim.hero.get("facing", 0.0))))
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
		"q_lunge": float(sk.get("q_lunge", 0.0)),
		"attach_to_owner": bool(sk.get("attach_to_owner", false)),
		"skill_id": sid_a,
	}


func _sync_3d_charge_and_aim(show_mech: bool, is_spec: bool) -> void:
	var alive_h: bool = (not is_spec) and bool(sim.hero.get("alive", true))
	var show_aim: bool = alive_h and (aiming_slot >= 0)
	if _aura_charge_mi != null:
		var ch_r_v: float = float(sim.hero.get("charge_ratio", 0.0)) if show_aim else 0.0
		var show_ch: bool = show_aim and (ch_r_v > 0.01)
		_aura_charge_mi.visible = show_ch
		if show_ch:
			var is_s2: bool = (ch_r_v >= 0.96)
			var is_s1: bool = (ch_r_v >= 0.48)
			var c_ch: Color = Color(1.00, 0.56, 0.14) if is_s2 else (Color(1.00, 0.86, 0.24) if is_s1 else Color(0.36, 0.94, 1.00))
			_aura_charge_mat.set_shader_parameter("col_main", c_ch)
			_aura_charge_mat.set_shader_parameter("col_core", Color(1.0, 0.98, 0.86))
			_aura_charge_mat.set_shader_parameter("stage_hi", 1.0 if is_s2 else (0.55 if is_s1 else 0.0))
			_aura_charge_mat.set_shader_parameter("env_a", 0.54 if is_s2 else 0.45)
			var ch_sc: float = lerpf(1.06, 0.66, ch_r_v) * (1.16 if show_mech else 1.0)
			_aura_charge_mi.scale = Vector3(ch_sc, 1.0, ch_sc)
			_aura_charge_mi.rotation.y = -time_acc * (3.2 if is_s2 else 1.8)

	if hero_aim_3d != null:
		hero_aim_3d.visible = show_aim
		if show_aim:
			var sl_a: int = aiming_slot
			var max_ch_a: float = DASH_CHARGE_MAX_SEC if sl_a == 5 else CHARGE_MAX_SEC
			var cr_a: float = clampf(aiming_charge_t / max_ch_a, 0.0, 1.0)
			var aim_d: Dictionary = _compute_aim_target(sl_a, cr_a)
			_aim_cone_mi.visible = false
			_aim_line_mi.visible = false
			_aim_circle_mi.visible = false
			_aim_range_mi.visible = false
			if bool(aim_d.get("valid", false)):
				var hpos_a: Vector2 = sim.hero["pos"] as Vector2
				var tpos_a: Vector2 = aim_d["pos"] as Vector2
				var dir_a: Vector2 = (aim_d["dir"] as Vector2).normalized()
				var rng_a: float = float(aim_d["range_eff"])
				var rad_a: float = float(aim_d["rad_eff"])
				var sh_a: String = str(aim_d["shape"])
				var sk_a: String = str(aim_d.get("skill_id", ""))
				var is_att_a: bool = bool(aim_d.get("attach_to_owner", false))
				var ch_st_a: int = 2 if cr_a >= 0.96 else (1 if cr_a >= 0.48 else 0)
				var col_a: Color = Color(1.0, 0.54, 0.16) if ch_st_a == 2 else (Color(1.0, 0.88, 0.28) if ch_st_a == 1 else Color(0.32, 0.94, 1.0))
				var wave_a: float = fposmod(time_acc * (1.5 + cr_a * 1.1), 1.0)
				var helev_a: float = float(sim.hero.get("elev_y", GvgArenaBuilder.sample_arena_y(hpos_a)))
				var telev_a: float = GvgArenaBuilder.sample_arena_y(tpos_a)
				if sh_a in ["line", "pull_line", "dash_line", "dash_arrow"]:
					var is_rck: bool = (sk_a in ["rifle_e", "plasma_cannon_e"])
					var hw_a: float = (0.52 if is_rck else maxf(0.45, rad_a)) * float(aim_d.get("line_hw_scale", 1.0))
					var dist_l: float = maxf(0.6, hpos_a.distance_to(tpos_a))
					var mid_l: Vector2 = hpos_a.lerp(tpos_a, 0.5)
					_aim_line_mi.visible = true
					_aim_line_mi.position = OverlayDraw.sim_to_3d(mid_l, maxf(helev_a, GvgArenaBuilder.sample_arena_y(mid_l)) + 0.085)
					_aim_line_mi.rotation.y = -dir_a.angle() + PI * 0.5
					_aim_line_mi.scale = Vector3(hw_a * 2.0, 1.0, dist_l + 0.35)
					_aim_line_mat.set_shader_parameter("col_line", col_a)
					_aim_line_mat.set_shader_parameter("wave_u", wave_a)
				elif sh_a == "cone":
					var ha_rad: float = deg_to_rad(float(aim_d.get("arc_deg", 85.0)) * 0.5)
					var ql_a: float = float(aim_d.get("q_lunge", 0.0)) * 0.55
					var cone_p: Vector2 = hpos_a + dir_a * ql_a
					_aim_cone_mi.visible = true
					_aim_cone_mi.position = OverlayDraw.sim_to_3d(cone_p, GvgArenaBuilder.sample_arena_y(cone_p) + 0.085)
					_aim_cone_mi.rotation.y = -dir_a.angle() + PI * 0.5
					_aim_cone_mi.scale = Vector3(rad_a, 1.0, rad_a)
					_aim_cone_mat.set_shader_parameter("col_line", col_a)
					_aim_cone_mat.set_shader_parameter("half_arc", ha_rad)
					_aim_cone_mat.set_shader_parameter("wave_u", wave_a)
				elif sh_a == "ring" or is_att_a:
					_aim_circle_mi.visible = true
					_aim_circle_mi.position = OverlayDraw.sim_to_3d(hpos_a, helev_a + 0.085)
					_aim_circle_mi.scale = Vector3(rad_a, 1.0, rad_a)
					_aim_circle_mat.set_shader_parameter("col_line", col_a)
					_aim_circle_mat.set_shader_parameter("wave_u", wave_a)
					_aim_circle_mat.set_shader_parameter("show_cross", 0.0)
				else:
					if rng_a > rad_a + 0.5:
						_aim_range_mi.visible = true
						_aim_range_mi.position = OverlayDraw.sim_to_3d(hpos_a, helev_a + 0.075)
						_aim_range_mi.scale = Vector3(rng_a, 1.0, rng_a)
					_aim_circle_mi.visible = true
					_aim_circle_mi.position = OverlayDraw.sim_to_3d(tpos_a, telev_a + 0.095)
					_aim_circle_mi.scale = Vector3(rad_a, 1.0, rad_a)
					_aim_circle_mat.set_shader_parameter("col_line", col_a)
					_aim_circle_mat.set_shader_parameter("wave_u", wave_a)
					_aim_circle_mat.set_shader_parameter("show_cross", 1.0)


# === TARGET LOCK & AUTO-LOCK (1:1 MAIN GAME PARITY) ===

func get_locked_target_unit() -> Dictionary:
	if locked_target_uid < 0 or online_ws == null:
		return {}
	for rp_v in online_ws.remote_players.values():
		var rp: Dictionary = rp_v as Dictionary
		if int(rp.get("uid", -2)) == locked_target_uid and bool(rp.get("alive", true)) and float(rp.get("buff_vanish_t", 0.0)) <= 0.0 and online_ws.is_remote_enemy(rp) and not online_ws.is_remote_hidden_in_bush(rp, sim.hero["pos"] as Vector2):
			return rp
	return {}


func set_locked_target(uid: int, is_auto: bool = false) -> void:
	locked_target_uid = uid
	_lock_was_auto = is_auto


func cycle_locked_target() -> void:
	if online_ws == null or sim == null or online_ws.my_spectator:
		return
	var hpos: Vector2 = sim.hero["pos"] as Vector2
	var eff_r: float = maxf(1.75, float(sim.get_unit_eff_atk_range(sim.hero)))
	var max_cycle_r: float = clampf(eff_r + 3.2, 5.5, 9.8)
	var cands: Array[Dictionary] = []
	for rp_v in online_ws.remote_players.values():
		var rp: Dictionary = rp_v as Dictionary
		if bool(rp.get("alive", true)) and float(rp.get("buff_vanish_t", 0.0)) <= 0.0 and online_ws.is_remote_enemy(rp) and not online_ws.is_remote_hidden_in_bush(rp, hpos):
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
	if audio_mgr != null:
		audio_mgr.play_sfx("ui_click")


func _update_auto_target_lock() -> void:
	if online_ws == null or sim == null or online_ws.my_spectator or not bool(sim.hero.get("alive", true)):
		locked_target_uid = -1
		_lock_was_auto = false
		return
	var hpos: Vector2 = sim.hero["pos"] as Vector2
	var eff_atk_r: float = maxf(1.75, float(sim.get_unit_eff_atk_range(sim.hero)))
	var acquire_r: float = clampf(eff_atk_r + 1.85, 3.8, 8.0)
	var release_r: float = acquire_r + 0.75
	var cur: Dictionary = get_locked_target_unit()
	var cur_d: float = 999.0
	if not cur.is_empty():
		cur_d = hpos.distance_to(cur["pos"] as Vector2)
		if cur_d > release_r:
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
		for rp_v in online_ws.remote_players.values():
			var rp: Dictionary = rp_v as Dictionary
			if bool(rp.get("alive", true)) and float(rp.get("buff_vanish_t", 0.0)) <= 0.0 and online_ws.is_remote_enemy(rp) and not online_ws.is_remote_hidden_in_bush(rp, hpos):
				var dr: float = hpos.distance_to(rp["pos"] as Vector2)
				if dr < best_d:
					best_d = dr
					best_uid = int(rp.get("uid", -1))
		if best_uid >= 0 and best_uid != locked_target_uid:
			set_locked_target(best_uid, true)


func _pick_enemy_at_screen_pos(mpos: Vector2) -> Dictionary:
	var best: Dictionary = {}
	var best_d: float = 48.0
	if online_ws == null or cam == null or sim == null:
		return best
	var hpos_pk: Vector2 = sim.hero["pos"] as Vector2
	for rp_v in online_ws.remote_players.values():
		var rp: Dictionary = rp_v as Dictionary
		if not bool(rp.get("alive", true)) or float(rp.get("buff_vanish_t", 0.0)) > 0.0 or not online_ws.is_remote_enemy(rp) or online_ws.is_remote_hidden_in_bush(rp, hpos_pk):
			continue
		var p3: Vector3 = OverlayDraw.sim_to_3d(rp["pos"] as Vector2, 0.55)
		if cam.is_position_behind(p3):
			continue
		var d: float = cam.unproject_position(p3).distance_to(mpos)
		if d < best_d:
			best_d = d
			best = rp
	return best


# === CROWD RIG OPTIMIZER + ZERO-FLICKER RIGHT BUFF STRIP + TEAM SWITCH ===

func _optimize_remote_rig_meshes(root_node: Node) -> void:
	## Remote fighters already have shared 3D BlobShadow discs under their boots & Team Rings:
	## Disable directional shadow-map casting on remote 41-bone rigs, AND strip next_pass outlines on Tier 0 (iPhone 8 / budget Android)!
	if root_node == null:
		return
	var st_n: Array[Node] = [root_node]
	while not st_n.is_empty():
		var cur: Node = st_n.pop_back()
		if cur is MeshInstance3D:
			(cur as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for ch in cur.get_children():
			st_n.append(ch)
	if Gfx5Tier.current_tier == 0:
		WorldPerfProfile.apply_outline_budget_to_subtree(root_node, false)


func _can_leave_or_switch_now() -> Dictionary:
	if in_lobby or (online_ws != null and online_ws.my_spectator):
		return {"ok": true, "reason": ""}
	if sim == null or sim.hero.is_empty():
		return {"ok": true, "reason": ""}
	if not bool(sim.hero.get("alive", true)):
		return {"ok": false, "reason": "ต้องรอคืนชีพก่อนจึงจะสลับทีมหรือเข้าล็อบบี้ได้!"}
	var in_base_chk: bool = online_ws != null and (sim.hero["pos"] as Vector2).distance_to(online_ws.get_my_gvg_base()) <= GvgArenaBuilder.BASE_SAFE_R
	if in_base_chk:
		return {"ok": true, "reason": ""}
	var ooc_sec: float = sim.sim_time - float(sim.hero.get("last_combat_t", -99.0))
	if ooc_sec < 5.0:
		var wait_s: int = maxi(1, int(ceil(5.0 - ooc_sec)))
		return {"ok": false, "reason": "ห้ามหนีกลางศึก! รอหลุดต่อสู้ %d วิ (หรือกลับฐาน) ก่อน" % wait_s}
	return {"ok": true, "reason": ""}


func _request_enter_lobby() -> void:
	var chk: Dictionary = _can_leave_or_switch_now()
	if not bool(chk["ok"]):
		_show_toast("[!] " + str(chk["reason"]), 2.6)
		return
	_set_lobby_visible(true)
	if online_ws != null:
		online_ws.enter_playtest_lobby()


func _on_switch_team() -> void:
	if online_ws == null or not online_ws.is_connected_online or online_ws.my_spectator:
		return
	var chk: Dictionary = _can_leave_or_switch_now()
	if not bool(chk["ok"]):
		_show_toast("[!] " + str(chk["reason"]), 2.6)
		return
	online_ws.switch_team()
	if audio_mgr != null:
		audio_mgr.play_sfx("ui_click")


func _build_right_buff_strip() -> void:
	## Pooled Zero-Flicker Buff & Debuff Strip (Vertical Right on PC; Horizontal Top-Left below HP on Mobile -> ZERO overlap with Cancel/Dash!)
	_buff_strip_vbox = BoxContainer.new()
	_buff_strip_vbox.vertical = true
	_buff_strip_vbox.name = "RightBuffStrip"
	_buff_strip_vbox.anchor_left = 1.0; _buff_strip_vbox.anchor_right = 1.0
	_buff_strip_vbox.offset_left = -58; _buff_strip_vbox.offset_right = -10
	_buff_strip_vbox.offset_top = 56; _buff_strip_vbox.offset_bottom = 440
	_buff_strip_vbox.add_theme_constant_override("separation", 6)
	_buff_strip_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(_buff_strip_vbox)

	_buff_strip_slots.clear()
	for i in range(8):
		var pnl := Panel.new()
		pnl.custom_minimum_size = Vector2(46, 46)
		pnl.visible = false
		pnl.mouse_filter = Control.MOUSE_FILTER_PASS
		var sb_norm := _sb(Color(0.06, 0.08, 0.14, 0.92), Color(0.42, 0.88, 1.0, 0.90), 2, 8)
		var sb_deb := _sb(Color(0.18, 0.05, 0.07, 0.94), Color(1.0, 0.28, 0.28, 0.96), 2, 8)
		pnl.add_theme_stylebox_override("panel", sb_norm)
		_buff_strip_vbox.add_child(pnl)

		var ic := TextureRect.new()
		ic.position = Vector2(5, 4); ic.size = Vector2(36, 36)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pnl.add_child(ic)

		var lbl_s := Label.new()
		lbl_s.position = Vector2(1, 26); lbl_s.size = Vector2(44, 18)
		lbl_s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl_s.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl_s.add_theme_font_size_override("font_size", 11)
		lbl_s.add_theme_color_override("font_color", Color.WHITE)
		lbl_s.add_theme_color_override("font_outline_color", Color.BLACK)
		lbl_s.add_theme_constant_override("outline_size", 3)
		pnl.add_child(lbl_s)

		_buff_strip_slots.append({
			"panel": pnl, "icon": ic, "lbl": lbl_s,
			"sb_norm": sb_norm, "sb_deb": sb_deb,
			"prev_ic": "", "prev_deb": false, "prev_txt": "",
		})


func _sync_team_button_and_buff_strip(dt: float = 0.016) -> void:
	if _btn_team != null and online_ws != null:
		var show_tm: bool = (not in_lobby) and (not online_ws.my_spectator)
		if _btn_team.visible != show_tm:
			_btn_team.visible = show_tm
		if show_tm:
			var is_b: bool = (online_ws.my_team == "blue")
			var want_t: String = "◆ น้ำเงิน" if is_b else "◆ แดง"
			if _btn_team.text != want_t:
				_btn_team.text = want_t
				var tc: Color = Color(0.36, 0.80, 1.0) if is_b else Color(1.0, 0.42, 0.40)
				_btn_team.add_theme_color_override("font_color", tc)

	_buff_acc += dt
	if _buff_strip_slots.is_empty() or sim == null or _buff_acc < 0.066:
		return
	_buff_acc = 0.0
	var effs: Array[Dictionary] = sim.get_all_hero_right_strip_effects()
	var n_eff: int = mini(effs.size(), _buff_strip_slots.size())
	for i in range(_buff_strip_slots.size()):
		var sl: Dictionary = _buff_strip_slots[i]
		var pnl: Panel = sl["panel"] as Panel
		if i >= n_eff:
			if pnl.visible:
				pnl.visible = false
			continue
		if not pnl.visible:
			pnl.visible = true
		var ed: Dictionary = effs[i]
		var ic_id: String = str(ed.get("icon", "buff_overdrive"))
		if ic_id != str(sl["prev_ic"]):
			sl["prev_ic"] = ic_id
			(sl["icon"] as TextureRect).texture = SkillIcons.get_skill_icon(ic_id)
		var is_deb: bool = bool(ed.get("debuff", false))
		if is_deb != bool(sl["prev_deb"]):
			sl["prev_deb"] = is_deb
			pnl.add_theme_stylebox_override("panel", (sl["sb_deb"] if is_deb else sl["sb_norm"]) as StyleBoxFlat)
		var sec_v: float = float(ed.get("sec", 0.0))
		var b_txt: String = str(ed.get("badge_txt", ""))
		var txt: String = ("%dวิ" % maxi(1, int(ceil(sec_v)))) if sec_v > 0.05 else b_txt
		if txt != str(sl["prev_txt"]):
			sl["prev_txt"] = txt
			(sl["lbl"] as Label).text = txt
		pnl.tooltip_text = "%s\n%s" % [str(ed.get("title_th", "")), str(ed.get("effect_th", ""))]
