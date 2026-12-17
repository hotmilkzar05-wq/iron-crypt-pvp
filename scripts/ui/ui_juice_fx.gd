class_name UIJuiceFX
extends RefCounted
## หุ่นเหล็กไหล — WATER IRON: Shared Tactile Micro-Motion, Sheen Sweeps & Custom Combat SFX Helper!

const RuneTheme := preload("res://scripts/ui/rune_ui_theme.gd")

static var _sfx_cache: Dictionary = {}
static var _sfx_player: AudioStreamPlayer = null

const SLOT_SFX_MAP: Dictionary = {
	"cutlass": "res://assets/audio/custom_sfx/sword_q.wav",
	"brass_hammer": "res://assets/audio/custom_sfx/hammer_q.wav",
	"harpoon": "res://assets/audio/custom_sfx/scythe_q_throw.wav",
	"steam_rifle": "res://assets/audio/custom_sfx/rifle_q.wav",
	"tide_staff": "res://assets/audio/custom_sfx/staff_q.wav",
	"pirate_coat": "res://assets/audio/custom_sfx/chest_blood.wav",
	"bastion_cuirass": "res://assets/audio/custom_sfx/chest_bastion.wav",
	"brass_plate": "res://assets/audio/custom_sfx/chest_paladin.wav",
	"talisman_robe": "res://assets/audio/custom_sfx/chest_frenzy.wav",
	"herbal_coat": "res://assets/audio/custom_sfx/magic_cast.wav",
	"captain_boots": "res://assets/audio/custom_sfx/boot_dash.wav",
	"gear_boots": "res://assets/audio/custom_sfx/dodge.wav",
	"wave_boots": "res://assets/audio/custom_sfx/boot_dash.wav",
	"medic_stride_boots": "res://assets/audio/custom_sfx/magic_cast.wav",
	"iron_anchor_boots": "res://assets/audio/custom_sfx/boot_anchor.wav",
	"head": "res://assets/audio/custom_sfx/perfect_dodge.wav",
	"pet": "res://assets/audio/custom_sfx/loot.wav",
	"confirm": "res://assets/audio/custom_sfx/loot.wav",
}


static func pop_open_modal(ctrl: Control, dur: float = 0.20) -> void:
	if ctrl == null or not is_instance_valid(ctrl) or ctrl.get_tree() == null:
		return
	ctrl.pivot_offset = ctrl.size * 0.5
	ctrl.scale = Vector2(0.94, 0.94)
	ctrl.modulate.a = 0.0
	var tw: Tween = ctrl.create_tween().set_parallel(true)
	tw.tween_property(ctrl, "scale", Vector2.ONE, dur).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(ctrl, "modulate:a", 1.0, dur * 0.85).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


static func pop_tray_up(ctrl: Control, dur: float = 0.20) -> void:
	if ctrl == null or not is_instance_valid(ctrl) or ctrl.get_tree() == null:
		return
	ctrl.pivot_offset = Vector2(ctrl.size.x * 0.5, 0.0)
	ctrl.scale = Vector2(0.90, 0.72)
	ctrl.modulate.a = 0.0
	var tw: Tween = ctrl.create_tween().set_parallel(true)
	tw.tween_property(ctrl, "scale", Vector2.ONE, dur).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(ctrl, "modulate:a", 1.0, dur * 0.80).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


static func spring_tap(ctrl: Control) -> void:
	if ctrl == null or not is_instance_valid(ctrl) or ctrl.get_tree() == null:
		return
	ctrl.pivot_offset = ctrl.size * 0.5
	var tw: Tween = ctrl.create_tween()
	tw.tween_property(ctrl, "scale", Vector2(0.95, 0.95), 0.05)
	tw.tween_property(ctrl, "scale", Vector2(1.03, 1.03), 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(ctrl, "scale", Vector2.ONE, 0.07)


static func attach_sheen_overlay(host: Control, col: Color = Color(1.0, 0.90, 0.56, 0.45)) -> ColorRect:
	var cr := ColorRect.new()
	cr.name = "RuneSheenOverlay"
	cr.set_anchors_preset(Control.PRESET_FULL_RECT)
	cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cr.color = Color.WHITE
	var sh: Shader = RuneTheme.get_plate_shader()
	if sh != null:
		var mat := ShaderMaterial.new()
		mat.shader = sh
		mat.set_shader_parameter("sheen_color", col)
		mat.set_shader_parameter("sweep_pos", -0.6)
		mat.set_shader_parameter("sweep_width", 0.22)
		cr.material = mat
	host.add_child(cr)
	return cr


static func flash_sheen(sheen_cr: ColorRect, col: Color = Color(1.0, 0.92, 0.58, 0.48), dur: float = 0.48) -> void:
	if sheen_cr == null or not is_instance_valid(sheen_cr) or sheen_cr.get_tree() == null:
		return
	var mat: ShaderMaterial = sheen_cr.material as ShaderMaterial
	if mat == null:
		return
	mat.set_shader_parameter("sheen_color", col)
	mat.set_shader_parameter("sweep_pos", -0.5)
	var tw: Tween = sheen_cr.create_tween()
	tw.tween_method(func(v: float) -> void:
		if is_instance_valid(mat):
			mat.set_shader_parameter("sweep_pos", v)
	, -0.5, 1.55, dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


static func play_item_sfx(anchor_node: Node, item_id: String, fallback_slot: String = "head", muted: bool = false) -> void:
	if muted or anchor_node == null or not is_instance_valid(anchor_node) or anchor_node.get_tree() == null:
		return
	var path: String = str(SLOT_SFX_MAP.get(item_id, SLOT_SFX_MAP.get(fallback_slot, "")))
	if path.is_empty():
		return
	var strm: AudioStream = null
	if _sfx_cache.has(path):
		strm = _sfx_cache[path] as AudioStream
	elif ResourceLoader.exists(path):
		strm = load(path) as AudioStream
		if strm != null:
			_sfx_cache[path] = strm
	if strm == null:
		return
	if _sfx_player == null or not is_instance_valid(_sfx_player):
		_sfx_player = AudioStreamPlayer.new()
		_sfx_player.name = "UIJuiceSFXPlayer"
		_sfx_player.volume_db = -4.5
		anchor_node.get_tree().root.add_child(_sfx_player)
	_sfx_player.stream = strm
	_sfx_player.pitch_scale = randf_range(0.96, 1.05)
	_sfx_player.play()
