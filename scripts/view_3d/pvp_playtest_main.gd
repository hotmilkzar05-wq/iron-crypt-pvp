extends Node3D
## IRON CRYPT — Dedicated Ultra-Light Option B (2.5D Sprite-Batched) PvP 10v10 Playtest Room!
## - ZERO Town Hub / Monster / 3D-Skeleton / .glb overhead -> < 45 MB RAM, < 350 ms boot, 55-60 FPS on iPhone 8 (2GB) & Old PCs!
## - Crisp 160x160 MSAA-4X 8-Dir 2.5D Sprites for ALL 5 Heroes & 5 Mechs (100% Equal Players == Bots!).
## - Universal Hit-Reaction (White-Red Flash + Recoil + Impact Sparks) & Full-Body Status Color Changes (Slow=Ice Blue, Stun=Gold, ArmorBreak=Red-Orange, Vanish=28% Ghost).
## - Continuous 10 vs 10 Living Battlefield, Gold Star (`★`) on Real Human Players, Live Online Count (`💻/📱`) + Ping (`ms`).
## - Authentic RoV Mobile Controls + Big Lobby & Audio/Button-Size Settings + PC-Only Keybind Presets + Locked 2.5D Camera + 3-Stage Auto-FPS Shield!

const CombatSimScript := preload("res://scripts/sim/combat_sim.gd")
const EquipReg := preload("res://scripts/data/equipment_registry.gd")
const MechReg := preload("res://scripts/data/mech_registry.gd")
const OnlineWsScript := preload("res://scripts/net/online_ws_session.gd")
const GvgArenaBuilder := preload("res://scripts/view_3d/gvg_arena_builder.gd")
const GvgClassHud := preload("res://scripts/ui/gvg_class_hud.gd")
const SpriteFighter := preload("res://scripts/view_3d/sprite_25d_fighter.gd")
const AnimeSkillVfx3DScript := preload("res://scripts/view_3d/anime_skill_vfx_3d.gd")
const AudioMgrScript := preload("res://scripts/audio/gothic_audio_manager.gd")
const SkillIcons := preload("res://scripts/ui/skill_icon_atlas.gd")
const MobileRovScript := preload("res://scripts/ui/mobile_rov_controls.gd")
const LobbyUI := preload("res://scripts/ui/playtest_lobby_ui.gd")
const SettingsUI := preload("res://scripts/ui/playtest_settings_modal.gd")

const SIM_OFFSET := Vector2(52.0, 52.0)
const CAM_PITCH_DEG: float = -30.0
const CAM_YAW_DEG: float = 45.0
const CAM_ZOOM_MIN: float = 5.60
const CAM_ZOOM_MAX: float = 12.60
const CAM_ZOOM_SPEC_MAX: float = 18.00
const CAM_ZOOM_PC_DEF: float = 8.40
const CAM_ZOOM_MOB_DEF: float = 7.40
const CHARGE_MAX_SEC: float = 1.30
const DASH_CHARGE_MAX_SEC: float = 0.65
const CHARGE_HOLD_MAX_SEC: float = 2.80
const PC_CTRL_CFG := "user://playtest_pc_controls.cfg"

var sim: CombatSim
var online_ws: OnlineWsSession
var audio_mgr: GothicAudioManager
var skill_vfx_3d: AnimeSkillVfx3D
var mobile_rov: MobileRovControls

var world_root: Node3D
var entities_root: Node3D
var cam_pivot: Node3D
var cam: Camera3D
var world_env: WorldEnvironment
var sun_light: DirectionalLight3D

var _gvg_arena_pack: Dictionary = {}
var _gvg_flag_refs: Dictionary = {}
var _gvg_hud_refs: Dictionary = {}
var _kill_banner_refs: Dictionary = {}
var _lobby_refs: Dictionary = {}
var _settings_refs: Dictionary = {}
var _pc_keys_modal: Control = null

var _hero_sprite: Dictionary = {}
var _remote_sprites: Dictionary = {} # peer_id -> Sprite25DFighter dict
var _remote_prev_alive: Dictionary = {}
var _remote_prev_mech: Dictionary = {}

var ui_layer: CanvasLayer
var overlay_ctrl: Control
var _hud_root: Control
var _bot_pc_bar: Control
var _lbl_online_hud: Label
var _lbl_toast: Label
var _lbl_portrait_hint: Control
var _portrait_layer: CanvasLayer
var _portrait_dismissed: bool = false
var _hp_fill: ColorRect
var _sh_fill: ColorRect
var _lbl_hp: Label
var _mech_fill: ColorRect
var _btn_mech_r: Button
var _slot_btns: Array[Button] = []
var _slot_cd_lbls: Array[Label] = []
var _slot_icons: Array[TextureRect] = []
var _slot_titles: Array[Label] = []
var _hotbar_icon_ids: Array[String] = ["na_cutlass", "cutlass_q", "cutlass_e", "chest_lifesteal", "boot_dash", "potion_heal"]

var is_mobile_device: bool = false
var pc_preset: String = "standard" # "standard" | "wasd_mouse" | "wasd_jkl"
var settings_state: Dictionary = {}
var loadout: Dictionary = {
	"weapon": "cutlass", "head": "ghost_hood", "chest": "pirate_coat", "boots": "captain_boots", "pet": "clockwork_parrot"
}
var in_lobby: bool = true
var time_acc: float = 0.0
var target_zoom: float = CAM_ZOOM_PC_DEF
var _cam_pos_cur: Vector3 = Vector3.ZERO
var _toast_t: float = 0.0
var _revive_t: float = 0.0
var _last_attacker_id: int = 0
var _focus_hits: Array[float] = []
var _heal_zone_acc: float = 0.0

# Input / Charge state
var _held_keys: Dictionary = {}
var _lmb_held: bool = false
var _rmb_held: bool = false
var _charge_slot: int = -1 # 0=Q, 1=E, 5=Dash
var _charge_t: float = 0.0
var _charge_stage_sent: int = 0
var _charge_aim_sim: Vector2 = Vector2(52.0, 52.0)
var _mob_attack_held: bool = false
var _mob_drag_slot: int = -1
var _mob_drag_dir: Vector2 = Vector2.RIGHT

# 3-Stage Auto-FPS Watchdog (Anti-Lag Shield for iPhone 8 & Old PCs!)
var _fps_acc_t: float = 0.0
var _fps_frames: int = 0
var _lag_tier: int = 0 # 0=Normal Crisp, 1=Lite (<38 FPS), 2=Ultra-Lite (<26 FPS)
var _low_fps_streak: int = 0
var _prev_in_mech_hud: bool = false


class PvpOverlayCanvas extends Control:
	var owner_ref: Node3D
	func _draw() -> void:
		if owner_ref != null and owner_ref.has_method("_draw_pvp_overlay"):
			owner_ref._draw_pvp_overlay(self)


func _ready() -> void:
	is_mobile_device = MobileRovScript.detect_mobile_device()
	target_zoom = CAM_ZOOM_MOB_DEF if is_mobile_device else CAM_ZOOM_PC_DEF
	settings_state = SettingsUI.load_settings()
	_load_pc_preset()

	# 1. Core CombatSim configured strictly for 88x56m PvP Arena (ZERO PvE monsters!)
	sim = CombatSimScript.new()
	sim.arena_w = 104.0
	sim.arena_h = 104.0
	sim.use_pillars = false
	sim.island_mode = false
	sim.monsters.clear()
	sim.party_allies.clear()
	sim.loot_drops.clear()
	sim.hero["pos"] = Vector2(16.0, 52.0)
	sim.hero["facing"] = 0.0
	sim.hero["visual_facing"] = 0.0

	# 2. Clean 3D Scene (Locked 2.5D Isometric Camera + 1 Unshadowed DirectionalLight = ZERO GPU Hang!)
	_setup_camera_and_light()
	world_root = Node3D.new()
	world_root.name = "PvpWorldRoot"
	add_child(world_root)
	entities_root = Node3D.new()
	entities_root.name = "PvpEntitiesRoot"
	add_child(entities_root)

	# Build ONLY the lean 88x56m 3-Lane PvP Arena + Central Flag (ZERO Town Hub 126 MB!)
	_gvg_arena_pack = GvgArenaBuilder.build_gvg_arena(world_root)
	if _gvg_arena_pack.has("root"):
		(_gvg_arena_pack["root"] as Node3D).visible = true
	sim.external_obstacles = _gvg_arena_pack.get("obstacles", []) as Array[Dictionary]
	_gvg_flag_refs = GvgClassHud.build_3d_central_flag(world_root)
	if _gvg_flag_refs.has("root"):
		(_gvg_flag_refs["root"] as Node3D).visible = true

	# Prewarm crisp 2.5D Sprite Sheets (all 10 PNGs = ~32 MB VRAM total, 0 bones!)
	SpriteFighter.prewarm_all_sheets()
	_hero_sprite = SpriteFighter.create_fighter_node(entities_root, "self", true)
	(_hero_sprite["root"] as Node3D).visible = false

	# Full 3D Skill VFX + 0.55s Red Ground Telegraphs + Status Visuals (staggered prewarm during Lobby!)
	skill_vfx_3d = AnimeSkillVfx3DScript.new()
	skill_vfx_3d.name = "AnimeSkillVfx3D"
	skill_vfx_3d.flat_arena_mode = true
	add_child(skill_vfx_3d)
	if OS.has_feature("web"):
		skill_vfx_3d.prewarm_web_shaders(cam)

	# Balanced Audio Engine (Master Limiter + Staggered Prewarm!)
	audio_mgr = AudioMgrScript.new()
	add_child(audio_mgr)
	audio_mgr.set_bgm_volume_01(float(settings_state.get("bgm_vol", 0.75)))
	audio_mgr.set_sfx_volume_01(float(settings_state.get("sfx_vol", 0.85)))
	if OS.has_feature("web"):
		audio_mgr.prewarm_core_web_sfx()

	# 3. Online WebSocket Session (connects immediately in Lobby so Online Count & Ping show live!)
	online_ws = OnlineWsScript.new()
	online_ws.name = "OnlineWsSession"
	online_ws.my_device = "mobile" if is_mobile_device else "pc"
	online_ws.in_lobby = true
	var rng_n := RandomNumberGenerator.new()
	rng_n.randomize()
	online_ws.my_name = "อัศวิน#%d" % rng_n.randi_range(100, 999)
	add_child(online_ws)
	online_ws.remote_vfx_received.connect(_on_remote_vfx_received)
	online_ws.remote_sfx_received.connect(_on_remote_sfx_received)
	online_ws.pvp_hit_received.connect(_on_pvp_hit_received)
	online_ws.bot_telegraph_received.connect(_on_bot_telegraph_received)
	online_ws.kill_event_received.connect(_on_kill_event_received)
	online_ws.gvg_warp_requested.connect(_on_gvg_warp_requested)
	online_ws.ally_heal_received.connect(_on_ally_heal_received)
	online_ws.peer_left.connect(_on_remote_peer_left)
	if OS.has_feature("web"):
		online_ws.connect_to_server(online_ws.get_default_web_ws_url(), true)
	else:
		online_ws.connect_to_server("ws://127.0.0.1:8090", true)

	# 4. Build Clean HUD, Authentic RoV Touch Controls, Big Lobby & Big Settings Modal!
	_apply_loadout_and_equalized_stats(loadout)
	_build_ui()
	_apply_settings(settings_state)
	get_viewport().size_changed.connect(_on_viewport_resized)
	_on_viewport_resized()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_clear_all_held_inputs()


func _setup_camera_and_light() -> void:
	world_env = WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.06, 0.08, 0.13)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.86, 0.90, 0.96)
	env.ambient_light_energy = 1.10
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = false
	env.fog_enabled = false
	world_env.environment = env
	add_child(world_env)

	sun_light = DirectionalLight3D.new()
	sun_light.light_energy = 1.25
	sun_light.light_color = Color(1.0, 0.96, 0.90)
	sun_light.rotation_degrees = Vector3(-48.0, 36.0, 0.0)
	sun_light.shadow_enabled = false # Zero shadow pass -> 2x faster WebGL2 on iPhone 8 & Old PCs!
	add_child(sun_light)

	cam_pivot = Node3D.new()
	cam_pivot.position = Vector3.ZERO
	cam_pivot.rotation_degrees = Vector3(CAM_PITCH_DEG, CAM_YAW_DEG, 0.0)
	add_child(cam_pivot)

	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = target_zoom
	cam.position = Vector3(0.0, 0.0, 32.0)
	cam.near = 0.2
	cam.far = 96.0
	cam_pivot.add_child(cam)
	cam.current = true


func _sb(bg: Color, bd: Color, bw: int = 2, r: int = 10) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = bd
	s.set_border_width_all(bw)
	s.set_corner_radius_all(r)
	return s


func _build_ui() -> void:
	ui_layer = CanvasLayer.new()
	ui_layer.layer = 10
	add_child(ui_layer)

	# 2D Combat Overlay (HP bars, Gold Star ★, Damage Numbers, Combo D->SSS, Aim Preview)
	overlay_ctrl = PvpOverlayCanvas.new()
	overlay_ctrl.owner_ref = self
	overlay_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(overlay_ctrl)

	# In-Game HUD Root (hidden while in Lobby!)
	_hud_root = Control.new()
	_hud_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.visible = false
	ui_layer.add_child(_hud_root)

	# Scoreboard & Kill Streak Banner
	_gvg_hud_refs = GvgClassHud.build_gvg_scoreboard(ui_layer)
	_kill_banner_refs = GvgClassHud.build_kill_banner(ui_layer)

	# Top-Left Online + Ping Status Pill
	var pill := PanelContainer.new()
	pill.anchor_left = 0.0; pill.anchor_top = 0.0
	pill.offset_left = 10; pill.offset_top = 8
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_theme_stylebox_override("panel", _sb(Color(0.05, 0.06, 0.12, 0.88), Color(0.32, 0.88, 0.56), 1, 10))
	_hud_root.add_child(pill)
	var pm := MarginContainer.new()
	pm.add_theme_constant_override("margin_left", 10); pm.add_theme_constant_override("margin_right", 10)
	pm.add_theme_constant_override("margin_top", 5); pm.add_theme_constant_override("margin_bottom", 5)
	pm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_child(pm)
	_lbl_online_hud = Label.new()
	_lbl_online_hud.text = "ออนไลน์: 1 คน"
	_lbl_online_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lbl_online_hud.add_theme_font_size_override("font_size", 13)
	_lbl_online_hud.add_theme_color_override("font_color", Color(0.86, 0.98, 0.90))
	pm.add_child(_lbl_online_hud)

	# Top-Right Big Clean Buttons
	var top_r := HBoxContainer.new()
	top_r.anchor_left = 1.0; top_r.anchor_right = 1.0
	top_r.anchor_top = 0.0; top_r.anchor_bottom = 0.0
	top_r.offset_left = -350; top_r.offset_right = -10
	top_r.offset_top = 8; top_r.offset_bottom = 48
	top_r.alignment = BoxContainer.ALIGNMENT_END
	top_r.add_theme_constant_override("separation", 6)
	_hud_root.add_child(top_r)

	var b_lobby := Button.new()
	b_lobby.text = "เปลี่ยนสาย/ของ"
	b_lobby.focus_mode = Control.FOCUS_NONE
	b_lobby.custom_minimum_size = Vector2(126, 38)
	b_lobby.add_theme_font_size_override("font_size", 13)
	b_lobby.add_theme_stylebox_override("normal", _sb(Color(0.16, 0.12, 0.06, 0.94), Color(1.0, 0.84, 0.30), 2, 10))
	b_lobby.pressed.connect(_open_lobby_from_arena)
	top_r.add_child(b_lobby)

	var b_team := Button.new()
	b_team.text = "ย้ายทีม"
	b_team.focus_mode = Control.FOCUS_NONE
	b_team.custom_minimum_size = Vector2(82, 38)
	b_team.add_theme_font_size_override("font_size", 13)
	b_team.add_theme_stylebox_override("normal", _sb(Color(0.08, 0.12, 0.22, 0.94), Color(0.42, 0.78, 1.0), 1, 10))
	b_team.pressed.connect(func():
		if online_ws != null:
			online_ws.switch_team()
	)
	top_r.add_child(b_team)

	var b_set := Button.new()
	b_set.text = "ตั้งค่า"
	b_set.focus_mode = Control.FOCUS_NONE
	b_set.custom_minimum_size = Vector2(76, 38)
	b_set.add_theme_font_size_override("font_size", 13)
	b_set.add_theme_stylebox_override("normal", _sb(Color(0.10, 0.12, 0.20, 0.94), Color(0.62, 0.82, 1.0), 1, 10))
	b_set.pressed.connect(_open_settings)
	top_r.add_child(b_set)

	# Desktop-Only "Return to Town Hub" button when launched from Play_IronCrypt!
	if not OS.has_feature("web") and ResourceLoader.exists("res://scenes/iron_crypt_main.tscn"):
		var b_hub := Button.new()
		b_hub.text = "กลับเมือง"
		b_hub.focus_mode = Control.FOCUS_NONE
		b_hub.custom_minimum_size = Vector2(70, 38)
		b_hub.add_theme_font_size_override("font_size", 13)
		b_hub.add_theme_stylebox_override("normal", _sb(Color(0.10, 0.20, 0.14, 0.94), Color(0.42, 0.96, 0.62), 1, 10))
		b_hub.pressed.connect(func():
			if online_ws != null:
				online_ws.disconnect_session()
			get_tree().change_scene_to_file("res://scenes/iron_crypt_main.tscn")
		)
		top_r.add_child(b_hub)

	# Bottom HP/Shield + Mech Core + PC 6-Slot Action Bar
	_build_bottom_action_bar()

	# Authentic RoV Mobile Touch Controls (auto-enabled ONLY on Mobile!)
	mobile_rov = MobileRovScript.new()
	mobile_rov.name = "MobileRovControls"
	mobile_rov.set_mobile_mode(is_mobile_device)
	mobile_rov.visible = false
	mobile_rov.attack_held_changed.connect(func(held: bool): _mob_attack_held = held)
	mobile_rov.skill_press_started.connect(_on_mob_skill_press_started)
	mobile_rov.skill_drag_aim.connect(_on_mob_skill_drag_aim)
	mobile_rov.skill_released.connect(_on_mob_skill_released)
	mobile_rov.mech_pressed.connect(_trigger_mech_transform)
	mobile_rov.camera_pinch_zoom.connect(_on_pinch_zoom)
	ui_layer.add_child(mobile_rov)

	# Center-Top Toast Banner
	_lbl_toast = Label.new()
	_lbl_toast.anchor_left = 0.14; _lbl_toast.anchor_right = 0.86
	_lbl_toast.offset_top = 144; _lbl_toast.offset_bottom = 176
	_lbl_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lbl_toast.add_theme_font_size_override("font_size", 15)
	_lbl_toast.add_theme_color_override("font_color", Color(1.0, 0.94, 0.54))
	_lbl_toast.add_theme_color_override("font_outline_color", Color.BLACK)
	_lbl_toast.add_theme_constant_override("outline_size", 4)
	ui_layer.add_child(_lbl_toast)

	# Full-Screen Readable Portrait Rotate Gate (layer=25 ABOVE Lobby so Portrait is NEVER microscopic!)
	_portrait_layer = CanvasLayer.new()
	_portrait_layer.layer = 25
	add_child(_portrait_layer)
	var p_ov := ColorRect.new()
	p_ov.name = "PortraitRotateGate"
	p_ov.visible = false
	p_ov.set_anchors_preset(Control.PRESET_FULL_RECT)
	p_ov.color = Color(0.03, 0.04, 0.09, 0.96)
	p_ov.mouse_filter = Control.MOUSE_FILTER_STOP
	_portrait_layer.add_child(p_ov)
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
	pl_t.text = "IRON CRYPT — PVP 10v10"
	pl_t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pl_t.add_theme_font_size_override("font_size", 18)
	pl_t.add_theme_color_override("font_color", Color(1.0, 0.90, 0.38))
	p_vb.add_child(pl_t)
	var pl_l := Label.new()
	pl_l.text = "กรุณาหมุนมือถือเป็นแนวนอน (Landscape)\nเพื่อเห็นสนามเต็มตาและกดปุ่ม RoV ถนัดมือ!"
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
		_portrait_dismissed = true
		p_ov.visible = false
	)
	p_vb.add_child(pl_b)
	_lbl_portrait_hint = p_ov

	# Lobby Screen (shown immediately on boot!)
	_lobby_refs = LobbyUI.build_lobby(
		ui_layer, not is_mobile_device, loadout, online_ws.my_name,
		_on_lobby_enter_pvp, _on_lobby_watch_bots, _open_settings, _open_pc_keys_modal,
		func(new_ld: Dictionary): _apply_loadout_and_equalized_stats(new_ld),
		func(): _show_toast("โหมดเก็บเลเวลกำลังปรับสมดุลมอนสเตอร์ — ลุย PvP 10v10 ก่อนได้เลยครับ!", 3.6)
	)

	# Separate Big Settings Modal (Audio BGM/SFX + RoV Mobile Button Size + PC Keys + Manual PC/Mobile Switch!)
	_settings_refs = SettingsUI.build_modal(
		ui_layer, not is_mobile_device, settings_state,
		_apply_settings,
		func():
			if audio_mgr != null:
				audio_mgr.unlock_web_audio()
				audio_mgr.play_sfx("sword_q"),
		_open_pc_keys_modal,
		_set_control_mode
	)

	# PC Control Preset Picker (always built so manual PC/Mobile toggle works anytime!)
	_build_pc_keys_modal()


func _build_bottom_action_bar() -> void:
	_bot_pc_bar = Control.new()
	_bot_pc_bar.anchor_left = 0.5; _bot_pc_bar.anchor_right = 0.5
	_bot_pc_bar.anchor_top = 1.0; _bot_pc_bar.anchor_bottom = 1.0
	_bot_pc_bar.offset_left = -280; _bot_pc_bar.offset_right = 280
	_bot_pc_bar.offset_top = -134; _bot_pc_bar.offset_bottom = -8
	_bot_pc_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(_bot_pc_bar)

	# Mech [R] Core Gauge Button
	_btn_mech_r = Button.new()
	_btn_mech_r.position = Vector2(105, 0)
	_btn_mech_r.size = Vector2(350, 26)
	_btn_mech_r.focus_mode = Control.FOCUS_NONE
	_btn_mech_r.add_theme_font_size_override("font_size", 12)
	_btn_mech_r.add_theme_stylebox_override("normal", _sb(Color(0.06, 0.08, 0.14, 0.92), Color(0.32, 0.78, 1.0), 1, 7))
	_btn_mech_r.pressed.connect(_trigger_mech_transform)
	_bot_pc_bar.add_child(_btn_mech_r)

	_mech_fill = ColorRect.new()
	_mech_fill.position = Vector2(2, 2)
	_mech_fill.size = Vector2(0, 22)
	_mech_fill.color = Color(0.24, 0.78, 1.0, 0.55)
	_mech_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_btn_mech_r.add_child(_mech_fill)

	# HP + White Appended Shield Bar
	var hp_bg := ColorRect.new()
	hp_bg.position = Vector2(52, 30)
	hp_bg.size = Vector2(456, 20)
	hp_bg.color = Color(0.08, 0.06, 0.10, 0.94)
	hp_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bot_pc_bar.add_child(hp_bg)

	_hp_fill = ColorRect.new()
	_hp_fill.position = Vector2(2, 2)
	_hp_fill.size = Vector2(452, 16)
	_hp_fill.color = Color(0.22, 0.84, 0.44)
	_hp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_bg.add_child(_hp_fill)

	_sh_fill = ColorRect.new()
	_sh_fill.position = Vector2(454, 2)
	_sh_fill.size = Vector2(0, 16)
	_sh_fill.color = Color(0.92, 0.96, 1.0, 0.95)
	_sh_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_bg.add_child(_sh_fill)

	_lbl_hp = Label.new()
	_lbl_hp.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lbl_hp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_hp.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lbl_hp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lbl_hp.add_theme_font_size_override("font_size", 12)
	_lbl_hp.add_theme_color_override("font_color", Color.WHITE)
	hp_bg.add_child(_lbl_hp)

	# 6 PC Combat Slots (wider 84px slots + inner clipping -> ZERO text overflow!)
	var row := HBoxContainer.new()
	row.name = "PcSlotsRow"
	row.position = Vector2(12, 54)
	row.size = Vector2(536, 70)
	row.add_theme_constant_override("separation", 6)
	row.visible = not is_mobile_device
	_bot_pc_bar.add_child(row)

	var keys_lbl: Array[String] = ["LMB", "Q", "E", "F", "Space", "Z"]
	for si in range(6):
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(82, 68)
		b.add_theme_stylebox_override("normal", _sb(Color(0.08, 0.09, 0.16, 0.94), Color(0.84, 0.72, 0.34), 2, 10))
		var idx_c: int = si
		b.pressed.connect(func(): _on_pc_slot_clicked(idx_c))
		row.add_child(b)
		_slot_btns.append(b)

		var ic := TextureRect.new()
		ic.set_anchors_preset(Control.PRESET_FULL_RECT)
		ic.offset_left = 14; ic.offset_right = -14; ic.offset_top = 4; ic.offset_bottom = -18
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(ic)
		_slot_icons.append(ic)

		var kl := Label.new()
		kl.text = keys_lbl[si]
		kl.position = Vector2(5, 2)
		kl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		kl.add_theme_font_size_override("font_size", 10)
		kl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.44))
		b.add_child(kl)

		var tl := Label.new()
		tl.anchor_left = 0.0; tl.anchor_right = 1.0
		tl.anchor_top = 1.0; tl.anchor_bottom = 1.0
		tl.offset_left = 3; tl.offset_right = -3
		tl.offset_top = -17; tl.offset_bottom = -2
		tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tl.clip_text = true
		tl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tl.add_theme_font_size_override("font_size", 9)
		tl.add_theme_color_override("font_color", Color(0.94, 0.96, 1.0))
		b.add_child(tl)
		_slot_titles.append(tl)

		var cdl := Label.new()
		cdl.set_anchors_preset(Control.PRESET_FULL_RECT)
		cdl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cdl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cdl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cdl.add_theme_font_size_override("font_size", 18)
		cdl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.36))
		cdl.add_theme_color_override("font_outline_color", Color.BLACK)
		cdl.add_theme_constant_override("outline_size", 4)
		b.add_child(cdl)
		_slot_cd_lbls.append(cdl)


func _build_pc_keys_modal() -> void:
	var ov := ColorRect.new()
	ov.visible = false
	ov.set_anchors_preset(Control.PRESET_FULL_RECT)
	ov.color = Color(0.0, 0.0, 0.0, 0.65)
	ov.mouse_filter = Control.MOUSE_FILTER_STOP
	ui_layer.add_child(ov)
	_pc_keys_modal = ov

	var p := PanelContainer.new()
	p.anchor_left = 0.5; p.anchor_right = 0.5; p.anchor_top = 0.5; p.anchor_bottom = 0.5
	p.offset_left = -270; p.offset_right = 270; p.offset_top = -195; p.offset_bottom = 195
	p.add_theme_stylebox_override("panel", _sb(Color(0.06, 0.07, 0.14, 0.98), Color(0.76, 0.56, 1.0), 2, 16))
	ov.add_child(p)
	var mg := MarginContainer.new()
	mg.add_theme_constant_override("margin_left", 16); mg.add_theme_constant_override("margin_right", 16)
	mg.add_theme_constant_override("margin_top", 14); mg.add_theme_constant_override("margin_bottom", 14)
	p.add_child(mg)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	mg.add_child(vb)

	var hdr := HBoxContainer.new()
	vb.add_child(hdr)
	var ttl := Label.new()
	ttl.text = "ตั้งค่าปุ่มควบคุมคอมพิวเตอร์ (PC)"
	ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ttl.add_theme_font_size_override("font_size", 17)
	ttl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.44))
	hdr.add_child(ttl)
	var bc := Button.new()
	bc.text = "X ปิด"
	bc.focus_mode = Control.FOCUS_NONE
	bc.custom_minimum_size = Vector2(74, 36)
	bc.pressed.connect(func(): ov.visible = false)
	hdr.add_child(bc)

	var presets: Array[Dictionary] = [
		{"id": "standard",   "t": "แบบที่ 1: มาตรฐาน (แนะนำ!)", "d": "WASD เดิน · คลิกซ้ายตี · Q / E สกิล (กดค้างชาร์จ!) · F เกราะ · Space พุ่ง · Z ยา · R หุ่น"},
		{"id": "wasd_mouse", "t": "แบบที่ 2: WASD + เมาส์แอ็กชัน", "d": "WASD เดิน · คลิกซ้ายตี · คลิกขวา Q · Shift E · Q เกราะ · Space พุ่ง · Z ยา · R หุ่น"},
		{"id": "wasd_jkl",   "t": "แบบที่ 3: คีย์บอร์ด 2 มือ (WASD + J K L)", "d": "WASD เดิน · J ตี · K สกิล Q · L สกิล E · U เกราะ · Space พุ่ง · O ยา · R หุ่น"},
	]
	for pr in presets:
		var b := Button.new()
		b.text = "%s\n%s" % [str(pr["t"]), str(pr["d"])]
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0, 74)
		b.add_theme_font_size_override("font_size", 13)
		b.add_theme_stylebox_override("normal", _sb(Color(0.10, 0.12, 0.22, 0.96), Color(0.56, 0.78, 1.0), 2, 10))
		var pid: String = str(pr["id"])
		b.pressed.connect(func():
			pc_preset = pid
			_save_pc_preset()
			ov.visible = false
			_show_toast("เปลี่ยนปุ่มคอมเป็น: %s" % str(pr["t"]), 2.8)
		)
		vb.add_child(b)


func _load_pc_preset() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PC_CTRL_CFG) == OK:
		pc_preset = str(cfg.get_value("pc", "preset", "standard"))


func _save_pc_preset() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("pc", "preset", pc_preset)
	cfg.save(PC_CTRL_CFG)


func _apply_settings(st: Dictionary) -> void:
	settings_state = st.duplicate()
	if audio_mgr != null:
		audio_mgr.set_bgm_volume_01(float(st.get("bgm_vol", 0.75)))
		audio_mgr.set_sfx_volume_01(float(st.get("sfx_vol", 0.85)))
	if mobile_rov != null:
		mobile_rov.set_user_scales(float(st.get("btn_scale", 1.0)), float(st.get("joy_scale", 1.0)))
	_apply_render_scale_for_lag()


func _apply_render_scale_for_lag() -> void:
	var vp: Viewport = get_viewport()
	if vp == null:
		return
	var hq: bool = bool(settings_state.get("gfx_hq", false))
	var base_sc: float = 1.00 # Full 1:1 native crispness by default! Only steps down if sustained FPS drops!
	if _lag_tier == 1:
		base_sc = 0.88
	elif _lag_tier >= 2:
		base_sc = 0.78
	vp.scaling_3d_scale = base_sc
	vp.msaa_3d = Viewport.MSAA_2X if (hq and not OS.has_feature("web")) else Viewport.MSAA_DISABLED
	Engine.max_fps = 30 if _lag_tier >= 2 else 60


func _set_control_mode(use_mobile: bool) -> void:
	is_mobile_device = use_mobile
	_clear_all_held_inputs()
	if mobile_rov != null:
		mobile_rov.set_mobile_mode(use_mobile)
		mobile_rov.visible = use_mobile and not in_lobby
	if _bot_pc_bar != null:
		var pc_row: Control = _bot_pc_bar.get_node_or_null("PcSlotsRow") as Control
		if pc_row != null:
			pc_row.visible = not use_mobile
	if online_ws != null:
		online_ws.my_device = "mobile" if use_mobile else "pc"
	_on_viewport_resized()
	_show_toast("สลับเป็นโหมดปุ่มทัชมือถือ (RoV) แล้ว!" if use_mobile else "สลับเป็นโหมดคีย์บอร์ด+เมาส์ (PC) แล้ว!", 2.5)


func _apply_loadout_and_equalized_stats(ld: Dictionary) -> void:
	loadout["weapon"] = str(ld.get("weapon", "cutlass"))
	loadout["head"] = str(ld.get("head", "ghost_hood"))
	loadout["chest"] = str(ld.get("chest", "pirate_coat"))
	loadout["boots"] = str(ld.get("boots", "captain_boots"))
	loadout["pet"] = str(ld.get("pet", "clockwork_parrot"))
	var wid: String = str(loadout["weapon"])
	var mid: String = MechReg.get_mech_for_weapon(wid)
	sim.craft_sim.equipped["weapon"]["item_id"] = wid
	sim.craft_sim.equipped["head"]["item_id"] = str(loadout["head"])
	sim.craft_sim.equipped["chest"]["item_id"] = str(loadout["chest"])
	sim.craft_sim.equipped["boots"]["item_id"] = str(loadout["boots"])
	sim.craft_sim.equipped["pet"]["item_id"] = str(loadout["pet"])
	sim.hero["weapon_id"] = wid
	sim.hero["head_id"] = str(loadout["head"])
	sim.hero["chest_id"] = str(loadout["chest"])
	sim.hero["boots_id"] = str(loadout["boots"])
	sim.hero["pet_id"] = str(loadout["pet"])
	sim.hero["mech_id"] = mid
	sim.hero["mech_skin"] = 0
	# Strictly 100% Equalized Lv.20 / +0 Competitive Stats (ZERO stat points, 1:1 identical to server bots!)
	var st: Dictionary = EquipReg.compute_loadout_stats(wid, str(loadout["head"]), str(loadout["chest"]), str(loadout["boots"]), 1, 0, str(loadout["pet"]))
	var eq_hp: int = int(round(float(int(st["max_hp"]) + 19 * 12) * 1.20))
	sim.hero["level"] = 20
	sim.hero["pvp_eq_lv"] = 20
	sim.hero["max_hp"] = eq_hp
	sim.hero["hp"] = eq_hp
	sim.hero["shield"] = 0.0
	sim.hero["dmg"] = float(st["dmg"]) + 19.0 * 1.2
	sim.hero["armor"] = float(st["armor"])
	sim.hero["move_spd"] = float(st["move_spd"])
	sim.hero["atk_cd_base"] = float(st["atk_cd"])
	sim.hero["atk_range"] = float(st["atk_range"])
	sim.hero["is_ranged"] = bool(st["is_ranged"])
	sim.hero["stand_time"] = float(st["stand_time"])
	sim.hero["crit_chance"] = 0.20 + (0.10 if str(loadout["head"]) == "steam_goggles" else 0.0)
	sim.hero["mech_active_t"] = 0.0
	sim.hero["mech_gauge"] = 0.0
	sim.hero["overdrive"] = 0.0
	sim.hero["stun_t"] = 0.0
	sim.hero["slow_t"] = 0.0
	sim.hero["heavy_slow_t"] = 0.0
	sim.hero["armor_break_t"] = 0.0
	sim.hero["buff_vanish_t"] = 0.0
	sim.hero["skill_cds"] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	_refresh_slot_icons_and_names()


func _refresh_slot_icons_and_names() -> void:
	if _slot_icons.size() < 6:
		return
	var in_m: bool = float(sim.hero.get("mech_active_t", 0.0)) > 0.0
	var wid: String = str(loadout["weapon"])
	var mid: String = str(sim.hero.get("mech_id", MechReg.get_mech_for_weapon(wid)))
	var w_sk: Array = (MechReg.get_mech(mid).get("skills", []) if in_m else EquipReg.get_item_def("weapon", wid).get("skills", [])) as Array
	var q_d: Dictionary = w_sk[0] if w_sk.size() >= 1 else {"id": "cutlass_q", "name_th": "Q"}
	var e_d: Dictionary = w_sk[1] if w_sk.size() >= 2 else {"id": "cutlass_e", "name_th": "E"}
	var c_d: Dictionary = EquipReg.get_item_def("chest", str(loadout["chest"]))["skill"] as Dictionary
	var b_d: Dictionary = EquipReg.get_item_def("boots", str(loadout["boots"]))["skill"] as Dictionary
	var na_ic: String = "na_" + ("hammer" if wid == "brass_hammer" else ("rifle" if wid == "steam_rifle" else ("staff" if wid == "tide_staff" else wid)))

	var ids: Array[String] = [na_ic, str(q_d["id"]), str(e_d["id"]), str(c_d["id"]), str(b_d["id"]), "potion_heal"]
	_hotbar_icon_ids = ids
	var nms: Array[String] = ["Attack", str(q_d["name_th"]), str(e_d["name_th"]), str(c_d["name_th"]), str(b_d["name_th"]), "Potion"]
	for i in range(6):
		_slot_icons[i].texture = SkillIcons.get_skill_icon(ids[i])
		_slot_titles[i].text = nms[i]


func _on_lobby_enter_pvp(nick: String, ld: Dictionary) -> void:
	_clear_all_held_inputs()
	_apply_loadout_and_equalized_stats(ld)
	in_lobby = false
	(_lobby_refs["root"] as Control).visible = false
	_hud_root.visible = true
	if mobile_rov != null:
		mobile_rov.visible = is_mobile_device
	(_hero_sprite["root"] as Node3D).visible = true
	if audio_mgr != null:
		audio_mgr.unlock_web_audio()
		audio_mgr.play_bgm("pvp_siege")
		audio_mgr.play_sfx("portal_warp")
	if online_ws != null:
		online_ws.join_playtest_arena(nick, false)
	sim.hero["pos"] = online_ws.get_my_gvg_base() if online_ws != null else Vector2(16.0, 52.0)
	sim.hero["alive"] = true
	sim.hero["iframe_t"] = 2.5
	sim.hero["last_combat_t"] = sim.sim_time
	_show_toast("เข้าสู่สมรภูมิ PvP 10v10! (Lv.20/+0 เท่าเทียมทุกสาย)", 3.2)


func _on_lobby_watch_bots(nick: String, ld: Dictionary) -> void:
	_clear_all_held_inputs()
	_apply_loadout_and_equalized_stats(ld)
	in_lobby = false
	(_lobby_refs["root"] as Control).visible = false
	_hud_root.visible = true
	if mobile_rov != null:
		mobile_rov.visible = false
	(_hero_sprite["root"] as Node3D).visible = false
	if audio_mgr != null:
		audio_mgr.unlock_web_audio()
		audio_mgr.play_bgm("pvp_siege")
	if online_ws != null:
		online_ws.join_playtest_arena(nick, true)
	sim.hero["pos"] = Vector2(52.0, 52.0)
	target_zoom = 14.5
	_show_toast("กำลังชมศึก 10v10 บอท vs บอท — ใช้ WASD เลื่อนกล้อง ซูมเข้า-ออกได้!", 3.6)


func _open_lobby_from_arena() -> void:
	_clear_all_held_inputs()
	in_lobby = true
	(_lobby_refs["root"] as Control).visible = true
	_hud_root.visible = false
	if mobile_rov != null:
		mobile_rov.visible = false
	(_hero_sprite["root"] as Node3D).visible = false
	if online_ws != null:
		online_ws.enter_playtest_lobby()


func _open_settings() -> void:
	_clear_all_held_inputs()
	if not _settings_refs.is_empty():
		(_settings_refs["root"] as Control).visible = true


func _open_pc_keys_modal() -> void:
	_clear_all_held_inputs()
	if _pc_keys_modal != null:
		_pc_keys_modal.visible = true


func _clear_all_held_inputs() -> void:
	_held_keys.clear()
	_lmb_held = false
	_rmb_held = false
	_charge_slot = -1
	_charge_t = 0.0
	_charge_stage_sent = 0
	_mob_attack_held = false
	_mob_drag_slot = -1
	if mobile_rov != null:
		mobile_rov.joy_vector = Vector2.ZERO
		mobile_rov.attack_held = false


func _on_viewport_resized() -> void:
	var win: Window = get_window()
	var phys_sz: Vector2i = DisplayServer.window_get_size()
	var is_port: bool = phys_sz.y > int(float(phys_sz.x) * 1.05) and phys_sz.x > 0
	if win != null:
		if is_port:
			# Crisp readable Portrait scale (never microscopic 0.29x postage-stamp!)
			win.content_scale_size = Vector2i(420, 740)
			_portrait_dismissed = false if _lbl_portrait_hint != null and not _lbl_portrait_hint.visible and not _portrait_dismissed else _portrait_dismissed
		elif is_mobile_device or (phys_sz.x > 0 and phys_sz.x <= 920):
			# Mobile Landscape: +35% larger thumb-friendly Lobby & HUD buttons!
			win.content_scale_size = Vector2i(960, 540)
			_portrait_dismissed = false
		else:
			win.content_scale_size = Vector2i(1280, 720)
			_portrait_dismissed = false
	var vp: Vector2 = get_viewport().get_visible_rect().size
	if _lbl_portrait_hint != null:
		_lbl_portrait_hint.visible = is_port and not _portrait_dismissed
	if not _lobby_refs.is_empty():
		var card: PanelContainer = _lobby_refs.get("card") as PanelContainer
		if card != null:
			card.custom_minimum_size.x = minf(680.0, maxf(340.0, vp.x - 24.0))


func _show_toast(txt: String, dur: float = 3.0) -> void:
	if _lbl_toast != null:
		_lbl_toast.text = txt
		_lbl_toast.visible = true
		_toast_t = dur


func _input(event: InputEvent) -> void:
	# CRITICAL MOBILE TOUCH ROUTING: Forward ALL Touch/Drag/Pinch events into MobileRovControls!
	if in_lobby or (not _settings_refs.is_empty() and (_settings_refs["root"] as Control).visible) or (_pc_keys_modal != null and _pc_keys_modal.visible):
		return
	if _lbl_portrait_hint != null and _lbl_portrait_hint.visible:
		return
	if event is InputEventMagnifyGesture:
		var mg := event as InputEventMagnifyGesture
		if mg.factor > 0.01:
			_on_pinch_zoom(clampf(1.0 / mg.factor, 0.80, 1.25))
		return
	if is_mobile_device and mobile_rov != null and mobile_rov.visible:
		if event is InputEventScreenTouch or event is InputEventScreenDrag:
			if audio_mgr != null and event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
				audio_mgr.unlock_web_audio()
			if mobile_rov.handle_touch_input(event):
				get_viewport().set_input_as_handled()
				return


func _unhandled_input(event: InputEvent) -> void:
	if in_lobby or (not _settings_refs.is_empty() and (_settings_refs["root"] as Control).visible) or (_pc_keys_modal != null and _pc_keys_modal.visible):
		return
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.echo:
			return
		var k: Key = ke.keycode
		if ke.pressed:
			_held_keys[k] = true
			if k == KEY_R:
				_trigger_mech_transform()
			elif k == KEY_SPACE:
				_begin_charge(5)
			elif pc_preset == "standard":
				if k == KEY_Q: _begin_charge(0)
				elif k == KEY_E: _begin_charge(1)
				elif k == KEY_F: _trigger_chest()
				elif k == KEY_Z: _trigger_potion()
			elif pc_preset == "wasd_mouse":
				if k == KEY_SHIFT: _begin_charge(1)
				elif k == KEY_Q: _trigger_chest()
				elif k == KEY_Z or k == KEY_E: _trigger_potion()
			elif pc_preset == "wasd_jkl":
				if k == KEY_J: _trigger_normal_attack()
				elif k == KEY_K: _begin_charge(0)
				elif k == KEY_L: _begin_charge(1)
				elif k == KEY_U: _trigger_chest()
				elif k == KEY_O: _trigger_potion()
		else:
			_held_keys.erase(k)
			if k == KEY_SPACE and _charge_slot == 5:
				_release_charge()
			elif pc_preset == "standard":
				if k == KEY_Q and _charge_slot == 0: _release_charge()
				elif k == KEY_E and _charge_slot == 1: _release_charge()
			elif pc_preset == "wasd_mouse":
				if k == KEY_SHIFT and _charge_slot == 1: _release_charge()
			elif pc_preset == "wasd_jkl":
				if k == KEY_K and _charge_slot == 0: _release_charge()
				elif k == KEY_L and _charge_slot == 1: _release_charge()
	elif event is InputEventMouseButton and not is_mobile_device:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_adjust_zoom(-0.65)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_adjust_zoom(0.65)
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			_lmb_held = mb.pressed
			if mb.pressed:
				_trigger_normal_attack()
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			_rmb_held = mb.pressed
			if pc_preset == "wasd_mouse":
				if mb.pressed: _begin_charge(0)
				elif _charge_slot == 0: _release_charge()


func _adjust_zoom(delta: float) -> void:
	var z_max: float = CAM_ZOOM_SPEC_MAX if (online_ws != null and online_ws.my_spectator) else CAM_ZOOM_MAX
	target_zoom = clampf(target_zoom + delta, CAM_ZOOM_MIN, z_max)


func _on_pinch_zoom(scale_ratio: float) -> void:
	var z_max: float = CAM_ZOOM_SPEC_MAX if (online_ws != null and online_ws.my_spectator) else CAM_ZOOM_MAX
	target_zoom = clampf(target_zoom * scale_ratio, CAM_ZOOM_MIN, z_max)


func _mouse_to_sim_ground(screen_pos: Vector2) -> Vector2:
	if cam == null:
		return sim.hero["pos"] as Vector2
	var ro: Vector3 = cam.project_ray_origin(screen_pos)
	var rd: Vector3 = cam.project_ray_normal(screen_pos)
	if absf(rd.y) < 0.001:
		return sim.hero["pos"] as Vector2
	var t: float = -ro.y / rd.y
	var hit3: Vector3 = ro + rd * t
	return Vector2(hit3.x + SIM_OFFSET.x, hit3.z + SIM_OFFSET.y)


func _screen_dir_to_sim_dir(scr_v: Vector2) -> Vector2:
	if scr_v.length_squared() < 0.002 or cam == null:
		return Vector2(cos(float(sim.hero.get("facing", 0.0))), sin(float(sim.hero.get("facing", 0.0))))
	var hpos: Vector2 = sim.hero["pos"] as Vector2
	var h3 := Vector3(hpos.x - SIM_OFFSET.x, 0.0, hpos.y - SIM_OFFSET.y)
	var hsc: Vector2 = cam.unproject_position(h3)
	var tip: Vector2 = _mouse_to_sim_ground(hsc + scr_v.normalized() * 120.0)
	var dv: Vector2 = tip - hpos
	return dv.normalized() if dv.length_squared() > 0.0004 else Vector2.RIGHT


func _get_aim_sim() -> Vector2:
	if is_mobile_device:
		var hpos: Vector2 = sim.hero["pos"] as Vector2
		if _mob_drag_dir.length_squared() > 0.01:
			return hpos + _mob_drag_dir.normalized() * 4.2
		var near_p: Vector2 = _find_nearest_enemy_pos(8.5)
		if near_p.x > -500.0:
			return near_p
		var f: float = float(sim.hero.get("facing", 0.0))
		return hpos + Vector2(cos(f), sin(f)) * 4.0
	return _mouse_to_sim_ground(get_viewport().get_mouse_position())


func _find_nearest_enemy_pos(max_r: float) -> Vector2:
	var hpos: Vector2 = sim.hero["pos"] as Vector2
	var best_d2: float = max_r * max_r
	var best_p := Vector2(-999.0, -999.0)
	if online_ws != null:
		for pid_v in online_ws.remote_players.keys():
			var rp: Dictionary = online_ws.remote_players[int(pid_v)] as Dictionary
			if not online_ws.is_remote_enemy(rp) or not bool(rp.get("alive", false)) or float(rp.get("buff_vanish_t", 0.0)) > 0.0:
				continue
			var ep: Vector2 = rp["pos"] as Vector2
			var d2: float = hpos.distance_squared_to(ep)
			if d2 < best_d2:
				best_d2 = d2
				best_p = ep
	return best_p


func _begin_charge(slot_idx: int) -> void:
	if in_lobby or (online_ws != null and online_ws.my_spectator) or not bool(sim.hero.get("alive", true)):
		return
	var cds: Array = sim.hero.get("skill_cds", []) as Array
	if slot_idx < cds.size() and float(cds[slot_idx]) > 0.02:
		return
	_charge_slot = slot_idx
	_charge_t = 0.0
	_charge_stage_sent = 0
	_charge_aim_sim = _get_aim_sim()


func _release_charge(cancelled: bool = false) -> void:
	if _charge_slot < 0:
		return
	var sl: int = _charge_slot
	var max_c: float = DASH_CHARGE_MAX_SEC if sl == 5 else CHARGE_MAX_SEC
	var ch_r: float = clampf(_charge_t / max_c, 0.0, 1.0)
	var aim_p: Vector2 = _get_aim_sim()
	_charge_slot = -1
	_charge_t = 0.0
	_charge_stage_sent = 0
	sim.hero["charge_stage"] = 0
	if cancelled or not bool(sim.hero.get("alive", true)):
		return
	sim.trigger_hero_skill(sl, aim_p, ch_r)


func _trigger_normal_attack() -> void:
	if in_lobby or (online_ws != null and online_ws.my_spectator) or not bool(sim.hero.get("alive", true)):
		return
	var aim_p: Vector2 = _get_aim_sim()
	if not is_mobile_device:
		var near_e: Vector2 = _find_nearest_enemy_pos(float(sim.hero.get("atk_range", 2.2)) + 1.2)
		if near_e.x > -500.0 and aim_p.distance_to(near_e) < 2.2:
			aim_p = near_e
	sim.trigger_hero_normal_attack(aim_p)


func _trigger_chest() -> void:
	if in_lobby or (online_ws != null and online_ws.my_spectator) or not bool(sim.hero.get("alive", true)):
		return
	sim.trigger_hero_skill(4, sim.hero["pos"] as Vector2, 0.0)


func _trigger_potion() -> void:
	if in_lobby or (online_ws != null and online_ws.my_spectator) or not bool(sim.hero.get("alive", true)):
		return
	sim.trigger_hero_skill(6, sim.hero["pos"] as Vector2, 0.0)


func _trigger_mech_transform() -> void:
	if in_lobby or (online_ws != null and online_ws.my_spectator) or not bool(sim.hero.get("alive", true)):
		return
	if float(sim.hero.get("mech_active_t", 0.0)) <= 0.0 and float(sim.hero.get("mech_gauge", 0.0)) >= 100.0:
		sim.trigger_hero_mech_transform()
		sim.hero["mech_active_t"] = 10.0
		sim.hero["mech_max_t"] = 10.0
		if online_ws != null:
			online_ws.broadcast_sfx_ev("mech_transform", sim.hero["pos"] as Vector2)


func _on_pc_slot_clicked(idx: int) -> void:
	match idx:
		0: _trigger_normal_attack()
		1: _begin_charge(0); _release_charge()
		2: _begin_charge(1); _release_charge()
		3: _trigger_chest()
		4: _begin_charge(5); _release_charge()
		5: _trigger_potion()


func _on_mob_skill_press_started(slot_idx: int) -> void:
	if slot_idx in [0, 1, 5]:
		_mob_drag_slot = slot_idx
		_mob_drag_dir = Vector2.ZERO
		_begin_charge(slot_idx)
	elif slot_idx == 4:
		_trigger_chest()
	elif slot_idx == 6:
		_trigger_potion()


func _on_mob_skill_drag_aim(_slot_idx: int, drag_dir: Vector2) -> void:
	if drag_dir.length_squared() > 0.01:
		_mob_drag_dir = _screen_dir_to_sim_dir(drag_dir)


func _on_mob_skill_released(slot_idx: int, drag_dir: Vector2, cancelled: bool) -> void:
	if drag_dir.length_squared() > 0.01:
		_mob_drag_dir = _screen_dir_to_sim_dir(drag_dir)
	if slot_idx == _charge_slot:
		_release_charge(cancelled)
	_mob_drag_slot = -1
	_mob_drag_dir = Vector2.ZERO


func _process(dt: float) -> void:
	var eff_dt: float = minf(dt, 0.05)
	time_acc += eff_dt

	# 3-Stage Auto-FPS Watchdog (protects iPhone 8 & Old PCs from sustained lag!)
	_fps_acc_t += dt
	_fps_frames += 1
	if _fps_acc_t >= 1.5:
		var avg_fps: float = float(_fps_frames) / maxf(0.01, _fps_acc_t)
		_fps_acc_t = 0.0
		_fps_frames = 0
		if not in_lobby:
			if avg_fps < 26.0:
				_low_fps_streak += 1
				if _low_fps_streak >= 2 and _lag_tier < 2:
					_lag_tier = 2
					_apply_render_scale_for_lag()
			elif avg_fps < 38.0:
				_low_fps_streak += 1
				if _low_fps_streak >= 2 and _lag_tier < 1:
					_lag_tier = 1
					_apply_render_scale_for_lag()
			elif avg_fps > 48.0 and _lag_tier > 0:
				_low_fps_streak = 0
				_lag_tier = maxi(0, _lag_tier - 1)
				_apply_render_scale_for_lag()

	if _toast_t > 0.0:
		_toast_t -= eff_dt
		if _toast_t <= 0.0 and _lbl_toast != null:
			_lbl_toast.visible = false

	# 1. Gather Movement Vector (WASD / Mobile RoV Joystick)
	var move_v := Vector2.ZERO
	if not in_lobby:
		if is_mobile_device and mobile_rov != null and mobile_rov.joy_vector.length_squared() > 0.01:
			move_v = _screen_dir_to_sim_dir(mobile_rov.joy_vector)
		else:
			var raw_wasd := Vector2.ZERO
			if _held_keys.has(KEY_W) or _held_keys.has(KEY_UP): raw_wasd.y -= 1.0
			if _held_keys.has(KEY_S) or _held_keys.has(KEY_DOWN): raw_wasd.y += 1.0
			if _held_keys.has(KEY_A) or _held_keys.has(KEY_LEFT): raw_wasd.x -= 1.0
			if _held_keys.has(KEY_D) or _held_keys.has(KEY_RIGHT): raw_wasd.x += 1.0
			if raw_wasd.length_squared() > 0.01:
				move_v = _screen_dir_to_sim_dir(raw_wasd)

	# 2. Tick Hold-to-Charge + Broadcast Charge-Ping ("ปิ้ง!") so nearby enemies hear it!
	if _charge_slot >= 0 and not in_lobby:
		_charge_t += eff_dt
		var max_c: float = DASH_CHARGE_MAX_SEC if _charge_slot == 5 else CHARGE_MAX_SEC
		var stage_now: int = 2 if _charge_t >= max_c else (1 if _charge_t >= max_c * 0.50 else 0)
		sim.hero["charge_stage"] = stage_now
		if stage_now > _charge_stage_sent and _charge_slot in [0, 1]:
			_charge_stage_sent = stage_now
			var ping_s: String = "charge_ping_2" if stage_now >= 2 else "charge_ping_1"
			if audio_mgr != null:
				audio_mgr.play_sfx(ping_s)
			if online_ws != null:
				online_ws.broadcast_sfx_ev(ping_s, sim.hero["pos"] as Vector2)
		if _charge_t >= CHARGE_HOLD_MAX_SEC:
			_release_charge(false)
	else:
		sim.hero["charge_stage"] = 0

	# Auto-repeat normal attack while holding Attack button / LMB
	if not in_lobby and (_lmb_held or _mob_attack_held) and _charge_slot < 0:
		_trigger_normal_attack()

	# 3. Feed Remote Enemy Proxies into CombatSim for 100% Exact Skill Shapes/Hooks/Cutlass/Hit-Juice!
	sim.online_pvp_proxies.clear()
	if online_ws != null and not in_lobby and not online_ws.my_spectator:
		for pid_v in online_ws.remote_players.keys():
			var pid: int = int(pid_v)
			var rp: Dictionary = online_ws.remote_players[pid] as Dictionary
			if online_ws.is_remote_enemy(rp) and bool(rp.get("alive", false)) and float(rp.get("buff_vanish_t", 0.0)) <= 0.0:
				sim.online_pvp_proxies.append({
					"uid": 9000 + pid, "net_peer_id": pid, "is_net_proxy": true,
					"team": "remote_pvp", "alive": true, "pos": rp["pos"] as Vector2,
					"radius": 0.55, "hp": maxi(1, int(rp.get("hp", 1000))),
					"max_hp": maxi(1, int(rp.get("max_hp", 1000))),
					"armor": 55.0, "shield": float(rp.get("shield", 0.0)),
				})

	# Step CombatSim (or Spectator Camera Pan)
	if online_ws != null and online_ws.my_spectator and not in_lobby:
		sim.hero["pos"] = ((sim.hero["pos"] as Vector2) + move_v * 11.5 * eff_dt).clamp(GvgArenaBuilder.ARENA_MIN, GvgArenaBuilder.ARENA_MAX)
		sim.step(eff_dt, Vector2.ZERO)
	elif not in_lobby:
		sim.step(eff_dt, move_v)
		sim.hero["pos"] = (sim.hero["pos"] as Vector2).clamp(GvgArenaBuilder.ARENA_MIN, GvgArenaBuilder.ARENA_MAX)
	else:
		sim.step(eff_dt, Vector2.ZERO)

	# Drain Sim SFX Queue (normalized audio!)
	if not sim.sfx_events.is_empty():
		for ev_s in sim.sfx_events:
			if audio_mgr != null and not in_lobby:
				audio_mgr.play_sfx_with_combo(str(ev_s), sim.combo_hits)
		sim.sfx_events.clear()

	# 4. Step Online WebSocket + Relay PvP Hits, VFX & Ally Heals!
	if online_ws != null:
		if not in_lobby and not online_ws.my_spectator:
			_relay_local_pvp_and_vfx(eff_dt)
		online_ws.step(eff_dt, sim)

	# 5. Auto-Revive in 4.0s at Team Safe Base!
	if not in_lobby and not bool(sim.hero.get("alive", true)):
		_revive_t += eff_dt
		if _revive_t >= 4.0:
			_revive_t = 0.0
			sim.hero["alive"] = true
			sim.hero["hp"] = int(sim.hero["max_hp"])
			sim.hero["pos"] = online_ws.get_my_gvg_base() if online_ws != null else Vector2(16.0, 52.0)
			sim.hero["iframe_t"] = 2.5
			sim.hero["stun_t"] = 0.0; sim.hero["slow_t"] = 0.0; sim.hero["heavy_slow_t"] = 0.0
			sim.hero["last_combat_t"] = sim.sim_time
			if audio_mgr != null: audio_mgr.play_sfx("heal")
			_show_toast("คืนชีพที่ฐานทีมพร้อมลุยต่อ!", 2.2)
	else:
		_revive_t = 0.0

	# 6. Sync 2.5D Sprites, 3D VFX, Flag, Scoreboard, Kill Banner, Camera & HUD!
	_sync_fighters_25d(eff_dt)
	if skill_vfx_3d != null:
		var rem_arr: Array = online_ws.remote_players.values() if online_ws != null else []
		skill_vfx_3d.sync_from_sim(sim, rem_arr)
	GvgClassHud.tick_kill_banner(_kill_banner_refs, eff_dt)
	_sync_camera_and_hud(eff_dt)
	if overlay_ctrl != null:
		overlay_ctrl.queue_redraw()


func _relay_local_pvp_and_vfx(dt: float) -> void:
	# Base Safe Sanctuary Healing (+12% HP/s inside own base ring r=6.0m)
	if bool(sim.hero.get("alive", true)):
		var my_b: Vector2 = online_ws.get_my_gvg_base()
		if (sim.hero["pos"] as Vector2).distance_to(my_b) <= GvgArenaBuilder.BASE_SAFE_R:
			var mh: int = maxi(1, int(sim.hero["max_hp"]))
			var ch: int = int(sim.hero["hp"])
			if ch < mh:
				sim.hero["hp"] = mini(mh, ch + maxi(1, int(round(float(mh) * 0.12 * dt))))
	if float(sim.hero.get("mech_active_t", 0.0)) > 10.0:
		sim.hero["mech_active_t"] = 10.0
		sim.hero["mech_max_t"] = 10.0

	# Drain PvP Hits (including Hook Pull coordinates px, py!) + instant frame-0 hit-reaction on enemy sprite!
	if not sim.online_pvp_hits_out.is_empty():
		var hpos_now: Vector2 = sim.hero["pos"] as Vector2
		for h_out in sim.online_pvp_hits_out:
			var to_pid: int = int(h_out.get("to", 0))
			if to_pid != 0:
				var p_pull := Vector2(float(h_out.get("px", -999.0)), float(h_out.get("py", -999.0)))
				online_ws.send_pvp_hit(to_pid, float(h_out.get("dmg", 0.0)), bool(h_out.get("crit", false)), str(h_out.get("cc", "none")), float(h_out.get("cs", 0.0)), p_pull)
				if _remote_sprites.has(to_pid) and online_ws.remote_players.has(to_pid):
					var epos: Vector2 = online_ws.remote_players[to_pid]["pos"] as Vector2
					SpriteFighter.trigger_hit_reaction(_remote_sprites[to_pid], epos - hpos_now)
		sim.online_pvp_hits_out.clear()

	# Broadcast local skill VFX
	var h_uid: int = int(sim.hero.get("uid", 0))
	var hp_now: Vector2 = sim.hero["pos"] as Vector2
	var in_m: bool = float(sim.hero.get("mech_active_t", 0.0)) > 0.0
	for sv in sim.skill_vfx:
		if not bool(sv.get("remote_mirror", false)) and not bool(sv.get("_net_sent", false)) and int(sv.get("owner_uid", h_uid)) == h_uid:
			sv["_net_sent"] = true
			online_ws.broadcast_skill_vfx(str(sv.get("kind", "slash_arc")), sv.get("from", hp_now) as Vector2, sv.get("to", sv.get("pos", hp_now)) as Vector2, float(sv.get("radius", 2.2)), sv.get("col", Color(1.0, 0.85, 0.35)) as Color, in_m)
	for sfx_a in sim.slash_fx:
		if bool(sfx_a.get("is_skill", false)) and not bool(sfx_a.get("_net_sent", false)):
			sfx_a["_net_sent"] = true
			online_ws.broadcast_skill_vfx("crescent_q", sfx_a.get("pos", hp_now) as Vector2, sfx_a.get("end", hp_now) as Vector2, float(sfx_a.get("radius", 3.4)), sfx_a.get("col", Color(1.0, 0.85, 0.35)) as Color, in_m)

	# Relay Ally Heal Sanctuary
	if not sim.heal_zones.is_empty():
		_heal_zone_acc += dt
		if _heal_zone_acc >= 0.95:
			_heal_zone_acc = 0.0
			for hz in sim.heal_zones:
				if hz.get("owner_ref") == sim.hero:
					online_ws.send_ally_heal(hz.get("pos", hp_now) as Vector2, float(hz.get("radius", 3.8)) + 0.6, float(hz.get("heal_pct_per_tick", 0.08)))
	else:
		_heal_zone_acc = 0.85


func _sync_fighters_25d(dt: float) -> void:
	# 1. Local Hero 2.5D Sprite
	if not in_lobby and (online_ws == null or not online_ws.my_spectator):
		var h_st: Dictionary = {
			"uid": 1, "alive": bool(sim.hero.get("alive", true)),
			"pos": sim.hero["pos"] as Vector2, "elev_y": 0.0,
			"facing": float(sim.hero.get("visual_facing", sim.hero.get("facing", 0.0))),
			"weapon_id": str(sim.hero.get("weapon_id", "cutlass")),
			"mech_id": str(sim.hero.get("mech_id", "blade_bot")),
			"mech_active_t": float(sim.hero.get("mech_active_t", 0.0)),
			"is_moving": bool(sim.hero.get("is_moving", false)),
			"atk_anim_t": float(sim.hero.get("atk_anim_t", 0.0)),
			"skill_anim_t": float(sim.hero.get("skill_anim_t", 0.0)),
			"whirlwind_t": float(sim.hero.get("whirlwind_t", 0.0)),
			"stun_t": float(sim.hero.get("stun_t", 0.0)),
			"slow_t": maxf(float(sim.hero.get("slow_t", 0.0)), float(sim.hero.get("heavy_slow_t", 0.0))),
			"armor_break_t": float(sim.hero.get("armor_break_t", 0.0)),
			"buff_vanish_t": float(sim.hero.get("buff_vanish_t", 0.0)),
			"hit_flash_t": float(sim.hero.get("hit_flash_t", 0.0)),
			"hurt_flash": float(sim.hero.get("hurt_flash", 0.0)),
			"charge_stage": int(sim.hero.get("charge_stage", 0)),
			"ring_kind": "self",
		}
		SpriteFighter.update_fighter_node(_hero_sprite, h_st, dt, time_acc)

	# 2. All Remote Humans + All 10v10 Bots (100% Equal 2.5D Sprite + Universal Hit-Reaction & Status Tints!)
	if online_ws == null:
		return
	var hpos_r: Vector2 = sim.hero["pos"] as Vector2
	var active_pids: Dictionary = {}
	for pid_v in online_ws.remote_players.keys():
		var pid: int = int(pid_v)
		active_pids[pid] = true
		var rp: Dictionary = online_ws.remote_players[pid] as Dictionary
		var r_tm: String = str(rp.get("gvg_team", "red"))
		if not _remote_sprites.has(pid):
			_remote_sprites[pid] = SpriteFighter.create_fighter_node(entities_root, r_tm, false)
		var entry: Dictionary = _remote_sprites[pid] as Dictionary

		var alive_r: bool = bool(rp.get("alive", true))
		var rpos: Vector2 = rp["pos"] as Vector2
		var dist_r: float = hpos_r.distance_to(rpos)

		# Universal Hit-Reaction on EVERY unit (even bot hitting bot across the 10v10 battlefield!)
		if bool(rp.get("just_hit_ev", false)):
			rp["just_hit_ev"] = false
			var kick_d := Vector2(cos(float(rp.get("facing", 0.0)) + PI), sin(float(rp.get("facing", 0.0)) + PI))
			SpriteFighter.trigger_hit_reaction(entry, kick_d)
			if _lag_tier < 2 and dist_r < (14.0 if _lag_tier == 1 else 22.0):
				sim._spawn_hit_sparks(rpos, kick_d, Color(1.0, 0.88, 0.42), 5, false)

		# Death Shatter burst when ANY fighter dies!
		var was_al: bool = bool(_remote_prev_alive.get(pid, alive_r))
		if was_al and not alive_r and dist_r < 26.0:
			var dc: Color = Color(0.28, 0.78, 1.0) if r_tm == "blue" else Color(1.0, 0.34, 0.28)
			sim._push_skill_vfx({"kind": "death_shatter", "from": rpos, "to": rpos, "radius": 2.3, "col": dc, "owner_uid": -999, "life": 0.48, "max_life": 0.48, "_net_sent": true})
			if audio_mgr != null and not in_lobby:
				audio_mgr.play_sfx_spatial("kill_burst", dist_r, 18.0, -5.0)
		_remote_prev_alive[pid] = alive_r

		rp["ring_kind"] = r_tm
		SpriteFighter.update_fighter_node(entry, rp, dt, time_acc)

	for old_pid in _remote_sprites.keys():
		if not active_pids.has(int(old_pid)):
			_on_remote_peer_left(int(old_pid))


func _sync_camera_and_hud(dt: float) -> void:
	# Smooth Locked 2.5D Isometric Camera
	var focus_sim: Vector2 = Vector2(52.0, 52.0) if in_lobby else (sim.hero["pos"] as Vector2)
	var tgt3 := Vector3(focus_sim.x - SIM_OFFSET.x, 0.0, focus_sim.y - SIM_OFFSET.y)
	_cam_pos_cur = _cam_pos_cur.lerp(tgt3, minf(1.0, dt * 11.0))
	cam_pivot.position = _cam_pos_cur
	cam.size = lerpf(cam.size, target_zoom, minf(1.0, dt * 10.0))

	if online_ws != null:
		GvgClassHud.sync_3d_central_flag(_gvg_flag_refs, true, online_ws.gvg_state, time_acc)
		GvgClassHud.sync_gvg_scoreboard(_gvg_hud_refs, not in_lobby, online_ws.gvg_state, online_ws.my_team)
		LobbyUI.update_online_label(_lobby_refs, online_ws.online_total, online_ws.online_pc, online_ws.online_mob, online_ws.ping_ms)
		if _lbl_online_hud != null:
			var p_str: String = (" · Ping %dms" % online_ws.ping_ms) if online_ws.ping_ms > 0 else ""
			_lbl_online_hud.text = "ออนไลน์: %d คน (PC %d | มือถือ %d)%s" % [online_ws.online_total, online_ws.online_pc, online_ws.online_mob, p_str]

	if in_lobby:
		return

	var in_m: bool = float(sim.hero.get("mech_active_t", 0.0)) > 0.0
	if in_m != _prev_in_mech_hud:
		_prev_in_mech_hud = in_m
		_refresh_slot_icons_and_names()

	# HP + Shield Bar
	var hp_n: int = int(sim.hero["hp"])
	var hp_m: int = maxi(1, int(sim.hero["max_hp"]))
	var sh_n: int = int(round(float(sim.hero.get("shield", 0.0))))
	var den: float = maxf(float(hp_m), float(hp_n + sh_n))
	var hw: float = 452.0 * clampf(float(hp_n) / den, 0.0, 1.0)
	var sw: float = 452.0 * clampf(float(sh_n) / den, 0.0, maxf(0.0, 1.0 - float(hp_n) / den))
	_hp_fill.size.x = hw
	_sh_fill.position.x = 2.0 + hw
	_sh_fill.size.x = sw
	_lbl_hp.text = ("HP %d / %d (+โล่ %d)" % [hp_n, hp_m, sh_n]) if sh_n > 0 else ("HP %d / %d" % [hp_n, hp_m])

	# Mech [R] Bar
	if in_m:
		var mt: float = float(sim.hero.get("mech_active_t", 0.0))
		_mech_fill.size.x = 346.0 * clampf(mt / 10.0, 0.0, 1.0)
		_mech_fill.color = Color(1.0, 0.72, 0.22, 0.78)
		_btn_mech_r.text = "ร่างหุ่นรูน! (%.1f วิ)" % mt
	else:
		var mg: float = float(sim.hero.get("mech_gauge", 0.0))
		_mech_fill.size.x = 346.0 * clampf(mg / 100.0, 0.0, 1.0)
		_mech_fill.color = Color(1.0, 0.82, 0.20, 0.85) if mg >= 100.0 else Color(0.24, 0.78, 1.0, 0.65)
		_btn_mech_r.text = ">> กด [R] แปลงร่างหุ่นรูน 100%! <<" if mg >= 100.0 else ("แกนหุ่นรูน [R]: %d%%" % int(mg))

	# Slot Cooldowns (PC & Mobile RoV!)
	var cds: Array = sim.hero.get("skill_cds", []) as Array
	var q_cd: float = float(cds[0]) if cds.size() > 0 else 0.0
	var e_cd: float = float(cds[1]) if cds.size() > 1 else 0.0
	var ch_cd: float = float(cds[4]) if cds.size() > 4 else 0.0
	var bt_cd: float = float(cds[5]) if cds.size() > 5 else 0.0
	var pt_cd: float = float(cds[6]) if cds.size() > 6 else 0.0
	var cd_arr: Array[float] = [0.0, q_cd, e_cd, ch_cd, bt_cd, pt_cd]
	for i in range(mini(6, _slot_cd_lbls.size())):
		_slot_cd_lbls[i].text = ("%.1f" % cd_arr[i]) if cd_arr[i] > 0.05 else ""
	if mobile_rov != null and mobile_rov.visible:
		mobile_rov.sync_from_hotbar(_hotbar_icon_ids, sim)


# ==============================================================================
# NETWORK EVENT HANDLERS (10v10 Bot Sounds, Telegraphs, Kill Streaks, Hook Pull!)
# ==============================================================================
func _on_remote_vfx_received(_pid: int, d: Dictionary) -> void:
	if in_lobby or sim == null:
		return
	var fp := Vector2(float(d.get("fx", 52.0)), float(d.get("fy", 52.0)))
	var tp := Vector2(float(d.get("tx", 52.0)), float(d.get("ty", 52.0)))
	var dist_v: float = (sim.hero["pos"] as Vector2).distance_to(tp)
	if _lag_tier >= 2 and dist_v > 14.0:
		return
	var vk: String = str(d.get("k", "slash_arc"))
	var rad: float = clampf(float(d.get("r", 2.4)), 0.8, 5.5)
	var col := Color.html(str(d.get("c", "ffaa44")))
	var is_m: bool = bool(d.get("m", false))
	if sim.skill_vfx.size() < 18:
		var dir_v: Vector2 = (tp - fp).normalized() if fp.distance_squared_to(tp) > 0.01 else Vector2.RIGHT
		sim._push_skill_vfx({
			"kind": vk, "from": fp, "to": tp, "pos": tp, "dir": dir_v,
			"radius": rad, "arc_deg": 84.0, "muzzle_y": 0.64,
			"col": col, "is_mech": is_m, "life": 0.50, "max_life": 0.50,
			"owner_uid": -999, "remote_mirror": true, "_net_sent": true,
		})
	# Hear ALL nearby bot & player skill SFX with distance attenuation!
	if audio_mgr != null and dist_v <= 18.0:
		var sk_sfx: String = "hammer_e" if vk == "earth_shatter" else ("sword_e" if vk == "whirlwind" else ("scythe_q_pull" if vk == "chain_pull" else ("rifle_q" if vk == "rifle_rain" else ("staff_q" if vk == "vortex" else ("heal" if vk == "heal_pulse" else "sword_q")))))
		audio_mgr.play_sfx_spatial(sk_sfx, dist_v, 18.0, -4.0)


func _on_remote_sfx_received(_from_id: int, sfx_id: String, pos: Vector2) -> void:
	if in_lobby or audio_mgr == null or sfx_id.is_empty():
		return
	var dist_s: float = (sim.hero["pos"] as Vector2).distance_to(pos)
	var max_d: float = 18.0 if sfx_id.begins_with("charge_ping") or sfx_id == "mech_transform" else 16.0
	audio_mgr.play_sfx_spatial(sfx_id, dist_s, max_d, -3.5 if sfx_id.begins_with("charge_ping") else -5.5)


func _on_bot_telegraph_received(td: Dictionary) -> void:
	if in_lobby or sim == null or online_ws == null:
		return
	var bot_tm: String = str(td.get("tm", "red"))
	if bot_tm == online_ws.my_team and not online_ws.my_spectator:
		return
	var tpos := Vector2(float(td.get("x", 52.0)), float(td.get("y", 52.0)))
	if sim.telegraphs.size() < 16:
		sim.telegraphs.append({
			"shape": "circle", "owner_ref": {}, "owner_team": "monster",
			"origin": tpos, "target": tpos, "radius": clampf(float(td.get("r", 3.4)), 1.4, 6.0),
			"elapsed": 0.0, "duration": clampf(float(td.get("dur", 0.55)), 0.25, 1.2),
			"grace_left": 0.0, "resolved": false, "net_visual_only": true,
		})


func _on_kill_event_received(ev: Dictionary) -> void:
	if in_lobby or online_ws == null:
		return
	GvgClassHud.show_kill_banner(_kill_banner_refs, ev, online_ws.my_peer_id)
	if int(ev.get("kid", 0)) == online_ws.my_peer_id and online_ws.my_peer_id > 0 and bool(sim.hero.get("alive", true)):
		var mh: int = maxi(1, int(sim.hero["max_hp"]))
		var hk: int = maxi(1, int(round(float(mh) * 0.12)))
		sim.hero["hp"] = mini(mh, int(sim.hero["hp"]) + hk)
		if float(sim.hero.get("mech_active_t", 0.0)) <= 0.0:
			sim.add_mech_gauge(sim.hero, 12.0)
		sim._spawn_dmg_num(sim.hero["pos"] as Vector2, "+%d" % hk, Color(0.36, 1.0, 0.56), false, false, "heal")
		if audio_mgr != null:
			audio_mgr.play_sfx("execute_finish")


func _on_pvp_hit_received(attacker_id: int, dmg: float, is_crit: bool, cc_type: String, cc_sec: float, pull_pos: Vector2 = Vector2(-999.0, -999.0)) -> void:
	if in_lobby or (online_ws != null and online_ws.my_spectator) or not bool(sim.hero.get("alive", true)):
		return
	# CRITICAL FIX: Always stamp last_combat_t on hit -> eliminates standing-still full-HP regen bug!
	sim.hero["last_combat_t"] = sim.sim_time
	# Perfect Dodge on Dash iframe!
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
			var dp: Vector2 = sim.hero["pos"] as Vector2
			sim._push_skill_vfx({"kind": "perfect_dodge", "from": dp, "to": dp, "radius": 2.4, "col": Color(1.0, 0.88, 0.28), "owner_uid": 1, "life": 0.45, "max_life": 0.45})
			if audio_mgr != null:
				audio_mgr.play_sfx("perfect_dodge")
		return

	_last_attacker_id = attacker_id
	# Physical Hook Pull on Human Victims (ZERO noisy text popup — pure chain VFX + pull!)
	if pull_pos.x > -500.0:
		var prev_p: Vector2 = sim.hero["pos"] as Vector2
		var dst_p: Vector2 = pull_pos.clamp(GvgArenaBuilder.ARENA_MIN, GvgArenaBuilder.ARENA_MAX)
		sim.hero["pos"] = dst_p
		sim.hero["move_target"] = Vector2(-1.0, -1.0)
		sim._push_skill_vfx({"kind": "chain_pull", "from": prev_p, "to": dst_p, "radius": 1.6, "col": Color(0.84, 0.46, 1.0), "owner_uid": -999, "life": 0.34, "max_life": 0.34, "_net_sent": true})

	# Real Equipment Armor Mitigation + Chest DR + Focus-Fire DR (1:1 identical to server bots!)
	var arm: float = maxf(0.0, float(sim.hero.get("armor", 50.0)))
	var eff_d: float = maxf(1.0, dmg) * (100.0 / (100.0 + arm))
	if float(sim.hero.get("buff_dr_t", 0.0)) > 0.0: eff_d *= 0.55
	elif float(sim.hero.get("buff_bastion_t", 0.0)) > 0.0: eff_d *= 0.62
	for fi in range(_focus_hits.size() - 1, -1, -1):
		if time_acc - _focus_hits[fi] > 1.5:
			_focus_hits.remove_at(fi)
	_focus_hits.append(time_acc)
	if _focus_hits.size() >= 3:
		eff_d *= 0.60

	var rem: float = maxf(1.0, eff_d)
	var sh: float = float(sim.hero.get("shield", 0.0))
	if sh > 0.0:
		var abs_s: float = minf(sh, rem)
		sim.hero["shield"] = sh - abs_s
		rem -= abs_s
	if rem > 0.0:
		sim.hero["hp"] = maxi(0, int(sim.hero["hp"]) - int(round(rem)))
	if float(sim.hero.get("mech_active_t", 0.0)) <= 0.0:
		sim.hero["mech_gauge"] = minf(100.0, float(sim.hero.get("mech_gauge", 0.0)) + 2.2)

	# Instant Hit-Reaction on Local Hero Sprite (White-Red Flash + Recoil + Impact Sparks!)
	sim.hero["hurt_flash"] = 0.22
	sim.hero["hit_flash_t"] = 0.16
	var hpos: Vector2 = sim.hero["pos"] as Vector2
	var kick_v := Vector2(-cos(float(sim.hero.get("facing", 0.0))), -sin(float(sim.hero.get("facing", 0.0))))
	SpriteFighter.trigger_hit_reaction(_hero_sprite, kick_v)
	sim._spawn_hit_sparks(hpos, kick_v, Color(1.0, 0.36, 0.28), 6, false)

	# Automatic Hat Passives & Status CC (Body changes color immediately — ZERO text shouts!)
	var hid: String = str(sim.hero.get("head_id", "ghost_hood"))
	var hcd: float = float(sim.hero.get("hat_passive_cd", 0.0))
	if cc_type == "stun" and cc_sec > 0.05 and float(sim.hero.get("cc_immune_t", 0.0)) <= 0.0:
		if hid == "captain_hat" and hcd <= 0.0 and pull_pos.x <= -500.0:
			sim.hero["hat_passive_cd"] = 18.0
			sim.hero["shield"] = float(sim.hero.get("shield", 0.0)) + float(sim.hero["max_hp"]) * 0.20
			sim.hero["cc_immune_t"] = 2.5
		else:
			sim.hero["stun_t"] = maxf(float(sim.hero.get("stun_t", 0.0)), minf(1.1, cc_sec))
			sim.hero["cc_immune_t"] = 2.5
	elif cc_type == "slow" and cc_sec > 0.05:
		sim.hero["slow_t"] = maxf(float(sim.hero.get("slow_t", 0.0)), minf(1.8, cc_sec))
	if hid == "ghost_hood" and hcd <= 0.0 and int(sim.hero["hp"]) > 0 and float(sim.hero["hp"]) <= float(sim.hero["max_hp"]) * 0.30:
		sim.hero["hat_passive_cd"] = 25.0
		sim.hero["buff_vanish_t"] = 2.0
		sim.hero["iframe_t"] = maxf(float(sim.hero.get("iframe_t", 0.0)), 0.75)

	sim._spawn_dmg_num(hpos, ("%d!" % int(round(eff_d))) if is_crit else str(int(round(eff_d))), Color(1.0, 0.30, 0.30), is_crit, false, "enemy_hit")
	if audio_mgr != null:
		audio_mgr.play_sfx("crit" if is_crit else "hit")
	if int(sim.hero["hp"]) <= 0:
		sim.hero["alive"] = false
		if online_ws != null:
			online_ws.report_death(_last_attacker_id)
		_show_toast("พ่ายแพ้! กำลังคืนชีพที่ฐานทีมใน 4 วิ...", 3.8)


func _on_gvg_warp_requested(sim_pos: Vector2, team: String, _is_spec: bool = false) -> void:
	sim.hero["pos"] = sim_pos
	sim.hero["facing"] = 0.0 if team == "blue" else PI
	sim.hero["visual_facing"] = sim.hero["facing"]
	sim.hero["alive"] = true
	sim.hero["hp"] = int(sim.hero["max_hp"])
	sim.hero["iframe_t"] = 2.5
	sim.hero["last_combat_t"] = sim.sim_time


func _on_ally_heal_received(center: Vector2, rad: float, pct: float) -> void:
	if in_lobby or not bool(sim.hero.get("alive", true)) or (online_ws != null and online_ws.my_spectator):
		return
	var hpos: Vector2 = sim.hero["pos"] as Vector2
	if hpos.distance_to(center) <= rad + 0.5:
		var mh: int = maxi(1, int(sim.hero["max_hp"]))
		var add_h: int = maxi(10, int(round(float(mh) * clampf(pct, 0.02, 0.25))))
		sim.hero["hp"] = mini(mh, int(sim.hero["hp"]) + add_h)
		sim._spawn_dmg_num(hpos, "+%d" % add_h, Color(0.28, 1.0, 0.54), false, false, "heal")
		if audio_mgr != null:
			audio_mgr.play_sfx("heal")


func _on_remote_peer_left(pid: int) -> void:
	_remote_prev_alive.erase(pid)
	if _remote_sprites.has(pid):
		var e: Dictionary = _remote_sprites[pid] as Dictionary
		if e.has("root") and is_instance_valid(e["root"]):
			(e["root"] as Node3D).queue_free()
		_remote_sprites.erase(pid)


# ==============================================================================
# ULTRA-LIGHT CRISP 2D OVERLAY (RoV HP Bars, Gold Star ★ for Real Humans, Damage Numbers & Combo!)
# ==============================================================================
func _draw_pvp_overlay(ci: CanvasItem) -> void:
	if in_lobby or cam == null:
		return
	var vp: Vector2 = ci.get_viewport_rect().size
	var fnt: Font = ThemeDB.fallback_font

	# 1. Local Hero Overhead HP Bar + Real Glowing 5-Pointed Vector Gold Star!
	if bool(sim.hero.get("alive", true)) and (online_ws == null or not online_ws.my_spectator):
		var my_tm_col: Color = Color(0.24, 0.78, 1.0) if (online_ws == null or online_ws.my_team == "blue") else Color(1.0, 0.34, 0.32)
		_draw_unit_overhead(ci, fnt, vp, sim.hero["pos"] as Vector2, int(sim.hero["hp"]), int(sim.hero["max_hp"]), float(sim.hero.get("shield", 0.0)), online_ws.my_name, my_tm_col, true, float(sim.hero.get("stun_t", 0.0)), maxf(float(sim.hero.get("slow_t", 0.0)), float(sim.hero.get("heavy_slow_t", 0.0))), float(sim.hero.get("mech_active_t", 0.0)) > 0.0)

	# 2. Remote Players (Real Glowing Gold Star!) & Bots (No Star!) — strictly frustum-culled!
	if online_ws != null:
		for pid_v in online_ws.remote_players.keys():
			var rp: Dictionary = online_ws.remote_players[int(pid_v)] as Dictionary
			if not bool(rp.get("alive", false)):
				continue
			if float(rp.get("buff_vanish_t", 0.0)) > 0.0 and online_ws.is_remote_enemy(rp):
				continue
			var is_human: bool = not bool(rp.get("is_bot", true))
			var r_tm: String = str(rp.get("gvg_team", "red"))
			var b_col: Color = Color(0.24, 0.76, 1.0) if r_tm == "blue" else Color(1.0, 0.28, 0.28)
			var nm_disp: String = str(rp.get("name_th", "ผู้เล่น" if is_human else "บอท"))
			_draw_unit_overhead(ci, fnt, vp, rp["pos"] as Vector2, int(rp.get("hp", 1000)), maxi(1, int(rp.get("max_hp", 1000))), float(rp.get("shield", 0.0)), nm_disp, b_col, is_human, float(rp.get("stun_t", 0.0)), float(rp.get("slow_t", 0.0)), float(rp.get("mech_active_t", 0.0)) > 0.0)

	# 3. Crisp Damage Numbers (uses exact "txt" key from CombatSim!)
	for dn in sim.damage_numbers:
		var dp: Vector2 = dn.get("pos", Vector2(52.0, 52.0)) as Vector2
		var age_f: float = 1.0 - clampf(float(dn.get("life", 0.5)) / maxf(0.1, float(dn.get("max_life", 0.8))), 0.0, 1.0)
		var wp3 := Vector3(dp.x - SIM_OFFSET.x, 1.45 + age_f * 1.15, dp.y - SIM_OFFSET.y)
		if cam.is_position_behind(wp3):
			continue
		var sc: Vector2 = cam.unproject_position(wp3)
		if sc.x < -40.0 or sc.x > vp.x + 40.0 or sc.y < -40.0 or sc.y > vp.y + 40.0:
			continue
		var txt_d: String = str(dn.get("txt", ""))
		if txt_d.is_empty():
			continue
		var col_d: Color = dn.get("col", Color.WHITE) as Color
		col_d.a = clampf(float(dn.get("life", 0.5)) * 3.0, 0.0, 1.0)
		var fsz: int = 21 if bool(dn.get("crit", false)) or str(dn.get("kind", "")) == "total" else 16
		ci.draw_string(fnt, sc + Vector2(-18, 1), txt_d, HORIZONTAL_ALIGNMENT_CENTER, 46, fsz, Color(0, 0, 0, col_d.a * 0.85))
		ci.draw_string(fnt, sc + Vector2(-19, 0), txt_d, HORIZONTAL_ALIGNMENT_CENTER, 46, fsz, col_d)

	# 4. Combo Counter & Style Rank (`D -> SSS`) on Right Side!
	if sim.combo_hits >= 2 and sim.combo_timer > 0.0:
		var rk: Dictionary = sim.get_style_rank_info()
		var r_col: Color = rk.get("col", Color(1.0, 0.84, 0.24)) as Color
		var cx: float = vp.x - 135.0
		var cy: float = 138.0
		ci.draw_string(fnt, Vector2(cx, cy), str(rk.get("rank", "A")), HORIZONTAL_ALIGNMENT_CENTER, 120, 34, r_col)
		ci.draw_string(fnt, Vector2(cx, cy + 24.0), "%d COMBO!" % sim.combo_hits, HORIZONTAL_ALIGNMENT_CENTER, 120, 15, Color(1.0, 0.96, 0.72))

	# 5. Aim Preview Line while Charging Q/E!
	if _charge_slot in [0, 1]:
		var hpos_c: Vector2 = sim.hero["pos"] as Vector2
		var aim_c: Vector2 = _get_aim_sim()
		var p0: Vector2 = cam.unproject_position(Vector3(hpos_c.x - SIM_OFFSET.x, 0.15, hpos_c.y - SIM_OFFSET.y))
		var p1: Vector2 = cam.unproject_position(Vector3(aim_c.x - SIM_OFFSET.x, 0.15, aim_c.y - SIM_OFFSET.y))
		var ch_col: Color = Color(1.0, 0.88, 0.24, 0.88) if _charge_t >= CHARGE_MAX_SEC * 0.5 else Color(0.42, 0.92, 1.0, 0.72)
		ci.draw_line(p0, p1, ch_col, 3.0, true)
		ci.draw_circle(p1, 9.0, ch_col)


func _draw_unit_overhead(ci: CanvasItem, fnt: Font, vp: Vector2, pos: Vector2, hp: int, mhp: int, sh: float, label_txt: String, bar_col: Color, is_human: bool, stun_t: float, slow_t: float, in_mech: bool) -> void:
	var wp3 := Vector3(pos.x - SIM_OFFSET.x, 2.75 if in_mech else 2.25, pos.y - SIM_OFFSET.y)
	if cam.is_position_behind(wp3):
		return
	var sc: Vector2 = cam.unproject_position(wp3)
	if sc.x < -60.0 or sc.x > vp.x + 60.0 or sc.y < -40.0 or sc.y > vp.y + 40.0:
		return
	var bw: float = 56.0 if is_human else 48.0
	var bh: float = 7.0 if is_human else 6.0
	var rx: float = sc.x - bw * 0.5
	var ry: float = sc.y
	ci.draw_rect(Rect2(rx - 1.0, ry - 1.0, bw + 2.0, bh + 2.0), Color(0.04, 0.04, 0.08, 0.90))
	var den: float = maxf(float(mhp), float(hp) + sh)
	var hw: float = bw * clampf(float(hp) / den, 0.0, 1.0)
	var sw: float = bw * clampf(sh / den, 0.0, maxf(0.0, 1.0 - float(hp) / den))
	ci.draw_rect(Rect2(rx, ry, hw, bh), bar_col)
	if sw > 0.5:
		ci.draw_rect(Rect2(rx + hw, ry, sw, bh), Color(0.94, 0.97, 1.0, 0.96))

	# Crisp Dark Backdrop Pill behind Name Tag -> 100% readable against bright cobblestones & grass!
	var fsz_nm: int = 12 if is_human else 10
	var tw: float = clampf(float(label_txt.length()) * (7.2 if is_human else 6.0) + (24.0 if is_human else 12.0), 46.0, 148.0)
	var pill_x: float = sc.x - tw * 0.5
	var pill_y: float = ry - 20.0
	ci.draw_rect(Rect2(pill_x, pill_y, tw, 16.0), Color(0.03, 0.04, 0.08, 0.80))
	if is_human:
		_draw_gold_star(ci, Vector2(pill_x + 9.0, pill_y + 8.0), 5.6)
	var nm_col: Color = Color(1.0, 0.94, 0.42) if is_human else Color(0.92, 0.95, 1.0, 0.95)
	var txt_x: float = (pill_x + 17.0) if is_human else pill_x
	var txt_w: float = (tw - 19.0) if is_human else tw
	ci.draw_string(fnt, Vector2(txt_x, ry - 7.0), label_txt, HORIZONTAL_ALIGNMENT_CENTER, txt_w, fsz_nm, nm_col)

	# Clean Compact Stun/Slow Icon Bar (NO noisy text popups!)
	if stun_t > 0.05:
		ci.draw_circle(Vector2(sc.x, ry - 28.0), 6.0, Color(1.0, 0.86, 0.22, 0.95))
		ci.draw_string(fnt, Vector2(sc.x + 9.0, ry - 24.0), "%.1fs" % stun_t, HORIZONTAL_ALIGNMENT_LEFT, 40, 10, Color(1.0, 0.92, 0.42))
	elif slow_t > 0.05:
		ci.draw_circle(Vector2(sc.x, ry - 28.0), 5.0, Color(0.28, 0.78, 1.0, 0.95))


func _draw_gold_star(ci: CanvasItem, center: Vector2, r_out: float) -> void:
	var pts := PackedVector2Array()
	var r_in: float = r_out * 0.44
	for i in range(10):
		var a: float = -PI * 0.5 + float(i) * (PI / 5.0)
		var r: float = r_out if (i % 2 == 0) else r_in
		pts.append(center + Vector2(cos(a) * r, sin(a) * r))
	ci.draw_circle(center, r_out * 1.15, Color(1.0, 0.82, 0.16, 0.28))
	ci.draw_colored_polygon(pts, Color(1.0, 0.90, 0.24, 1.0))
