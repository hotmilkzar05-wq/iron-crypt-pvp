extends Node
## IRON CRYPT — Persistent Native App Scene Loader (`AppSceneLoader` Autoload)
## Provides a smooth 60 FPS Key-Art Loading Curtain (0% -> 100%) with Thai gameplay tips
## across ALL scene transitions (Boot Cover -> Open-World, Open-World <-> PvP 3D Arena)!

const KEY_ART_PATH := "res://assets/ui/iron_crypt_key_art.png"
const LOGO_PATH := "res://assets/ui/water_iron_logo.png"
const COL_GOLD := Color(0.98, 0.84, 0.36)

const LOADING_TIPS: Array[String] = [
	"เคล็ดลับ: ผู้เล่นใหม่ทุกคนเริ่มต้นด้วยสเตตัส 1 ทั้งหมดและไอเทม +0 เท่าเทียมกัน!",
	"เคล็ดลับ: กด [K] หรือปุ่ม ◆ ตัวละคร เพื่อมิกซ์อาวุธ-หมวก-เกราะ-รองเท้า-สัตว์เลี้ยงได้อิสระ",
	"เคล็ดลับ: สะสมเกจหุ่นรูนครบ 100% แล้วกด [R] เพื่อแปลงร่างหุ่นจักรกลรูนพลิกเกม!",
	"เคล็ดลับ: โหมด PvP เท่าเทียมปรับทุกคนเป็นสเตตัส 1 ทั้งหมดและไอเทม +0 สู้กันด้วยฝีมือล้วนๆ",
	"เคล็ดลับ: กดค้างสกิล [Q] หรือ [E] ครบ 2 ขั้น เพื่อชาร์จแรงขึ้นและขัดจังหวะท่าใหญ่ของบอส!",
	"เคล็ดลับ: ฟาร์มหินหลอมศัสตราและหินหลอมเกราะจากมอนสเตอร์ เพื่อลดค่าตีบวกที่ช่างตีเหล็ก -25%",
	"เคล็ดลับ: นั่งพักริมกองไฟในค่ายปลอดภัยเพื่อฟื้นฟูเลือดไว +14%/วิ ก่อนออกล่าบอสป่าลึก",
]

var _layer: CanvasLayer = null
var _root: Control = null
var _bg_tex: TextureRect = null
var _logo_tex: TextureRect = null
var _lbl_dest: Label = null
var _lbl_stage: Label = null
var _lbl_pct: Label = null
var _lbl_tip: Label = null
var _bar_bg: PanelContainer = null
var _bar_fill: ColorRect = null
var _spinner_lbl: Label = null
var _mote_ctrl: Control = null

var is_loading: bool = false
var current_progress: float = 0.0
var _display_progress: float = 0.0
var _anim_t: float = 0.0
var _tip_idx: int = 0
var _tip_t: float = 0.0
var _key_art_tex: Texture2D = null
var _logo_tex_res: Texture2D = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_overlay()


func _load_tex_path(res_p: String) -> Texture2D:
	if ResourceLoader.exists(res_p):
		var res = load(res_p)
		if res is Texture2D:
			return res as Texture2D
	var abs_p: String = ProjectSettings.globalize_path(res_p)
	if FileAccess.file_exists(abs_p):
		var img := Image.load_from_file(abs_p)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null


func _load_key_art_tex() -> Texture2D:
	if _key_art_tex == null:
		_key_art_tex = _load_tex_path(KEY_ART_PATH)
	return _key_art_tex


func _load_logo_tex() -> Texture2D:
	if _logo_tex_res == null:
		_logo_tex_res = _load_tex_path(LOGO_PATH)
	return _logo_tex_res


static func _sb(bg: Color, bd: Color, bw: int = 2, rad: int = 10, px: int = 12, py: int = 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = bd
	s.set_border_width_all(bw)
	s.set_corner_radius_all(rad)
	s.content_margin_left = px
	s.content_margin_right = px
	s.content_margin_top = py
	s.content_margin_bottom = py
	return s


func _build_overlay() -> void:
	_layer = CanvasLayer.new()
	_layer.name = "AppSceneLoaderLayer"
	_layer.layer = 100
	add_child(_layer)

	_root = Control.new()
	_root.name = "LoadingCurtainRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.visible = false
	_layer.add_child(_root)

	# Deep fallback gradient plate behind Key Art
	var solid_bg := ColorRect.new()
	solid_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	solid_bg.color = Color(0.03, 0.05, 0.08, 1.0)
	_root.add_child(solid_bg)

	# Full-Bleed Key Art Backdrop
	_bg_tex = TextureRect.new()
	_bg_tex.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bg_tex.modulate = Color(0.82, 0.86, 0.90, 1.0)
	_root.add_child(_bg_tex)

	# Cinematic Dark Vignette Veil for Razor-Sharp Thai Readability
	var veil := ColorRect.new()
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.color = Color(0.02, 0.04, 0.07, 0.56)
	_root.add_child(veil)

	# Subtle Animated Rune Motes Layer
	_mote_ctrl = Control.new()
	_mote_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_mote_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mote_ctrl.draw.connect(_draw_loading_motes)
	_root.add_child(_mote_ctrl)

	# Safe-area clearance for notched phones & iOS Home Indicator (~35px)
	var sa_top_l: float = 0.0
	var sa_bot_l: float = 12.0 if (OS.has_feature("ios") or OS.has_feature("android")) else 0.0
	if OS.has_feature("ios") or OS.has_feature("android"):
		var sa_ld: Rect2i = DisplayServer.get_display_safe_area()
		var ws_ld: Vector2i = DisplayServer.window_get_size()
		if ws_ld.y > 0 and sa_ld.size.y > 0:
			var sy_ld: float = 720.0 / float(ws_ld.y)
			sa_top_l = clampf(float(sa_ld.position.y) * sy_ld, 0.0, 48.0)
			sa_bot_l = maxf(sa_bot_l, clampf(float(ws_ld.y - sa_ld.end.y) * sy_ld, 0.0, 44.0))

	# Top-Center Bespoke WATER IRON Logo + Thai Subtitle
	var top_vb := VBoxContainer.new()
	top_vb.anchor_left = 0.5; top_vb.anchor_right = 0.5
	top_vb.anchor_top = 0.0; top_vb.anchor_bottom = 0.0
	top_vb.offset_left = -280; top_vb.offset_right = 280
	top_vb.offset_top = 14.0 + sa_top_l; top_vb.offset_bottom = 166.0 + sa_top_l
	top_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	top_vb.add_theme_constant_override("separation", 4)
	_root.add_child(top_vb)

	_logo_tex = TextureRect.new()
	_logo_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_logo_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_logo_tex.custom_minimum_size = Vector2(310, 120)
	_logo_tex.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	top_vb.add_child(_logo_tex)

	_lbl_dest = Label.new()
	_lbl_dest.text = "หุ่นเหล็กไหล · กำลังเดินทางสู่หุบเขามรกต..."
	_lbl_dest.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_dest.add_theme_font_size_override("font_size", 17)
	_lbl_dest.add_theme_color_override("font_color", Color(0.86, 0.96, 0.94))
	_lbl_dest.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.05, 0.95))
	_lbl_dest.add_theme_constant_override("outline_size", 4)
	top_vb.add_child(_lbl_dest)

	# Bottom Loading Dock (Safe-Area Friendly on Mobile & Ultrawide!)
	var dock := PanelContainer.new()
	dock.anchor_left = 0.08; dock.anchor_right = 0.92
	dock.anchor_top = 1.0; dock.anchor_bottom = 1.0
	dock.offset_top = -152.0 - sa_bot_l; dock.offset_bottom = -28.0 - sa_bot_l
	dock.add_theme_stylebox_override("panel", _sb(Color(0.04, 0.07, 0.11, 0.90), COL_GOLD, 2, 14, 22, 14))
	_root.add_child(dock)

	var dvb := VBoxContainer.new()
	dvb.add_theme_constant_override("separation", 8)
	dock.add_child(dvb)

	var row_top := HBoxContainer.new()
	row_top.add_theme_constant_override("separation", 8)
	dvb.add_child(row_top)

	_spinner_lbl = Label.new()
	_spinner_lbl.text = "◆"
	_spinner_lbl.add_theme_font_size_override("font_size", 16)
	_spinner_lbl.add_theme_color_override("font_color", COL_GOLD)
	row_top.add_child(_spinner_lbl)

	_lbl_stage = Label.new()
	_lbl_stage.text = "กำลังเตรียมทรัพยากร..."
	_lbl_stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lbl_stage.clip_text = true
	_lbl_stage.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_lbl_stage.add_theme_font_size_override("font_size", 15)
	_lbl_stage.add_theme_color_override("font_color", Color(0.94, 0.97, 1.00))
	row_top.add_child(_lbl_stage)

	_lbl_pct = Label.new()
	_lbl_pct.text = "0%"
	_lbl_pct.add_theme_font_size_override("font_size", 18)
	_lbl_pct.add_theme_color_override("font_color", Color(0.46, 1.00, 0.68))
	row_top.add_child(_lbl_pct)

	# Glowing Progress Track
	_bar_bg = PanelContainer.new()
	_bar_bg.custom_minimum_size = Vector2(0, 18)
	_bar_bg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bar_bg.add_theme_stylebox_override("panel", _sb(Color(0.06, 0.10, 0.14, 0.96), Color(0.36, 0.56, 0.70, 0.85), 1, 9, 2, 2))
	dvb.add_child(_bar_bg)

	var bar_holder := Control.new()
	bar_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bar_holder.clip_contents = true
	_bar_bg.add_child(bar_holder)

	_bar_fill = ColorRect.new()
	_bar_fill.anchor_left = 0.0; _bar_fill.anchor_top = 0.0
	_bar_fill.anchor_bottom = 1.0; _bar_fill.anchor_right = 0.0
	_bar_fill.color = Color(0.28, 0.92, 0.64, 0.98)
	bar_holder.add_child(_bar_fill)

	_lbl_tip = Label.new()
	_lbl_tip.text = LOADING_TIPS[0]
	_lbl_tip.autowrap_mode = TextServer.AUTOWRAP_WORD
	_lbl_tip.add_theme_font_size_override("font_size", 13)
	_lbl_tip.add_theme_color_override("font_color", Color(0.76, 0.88, 0.94))
	dvb.add_child(_lbl_tip)


func _draw_loading_motes() -> void:
	if _mote_ctrl == null or not _root.visible:
		return
	var sz: Vector2 = _mote_ctrl.size
	if sz.x <= 10.0 or sz.y <= 10.0:
		return
	const ORB_COLS: Array[Color] = [
		Color(1.00, 0.30, 0.34), Color(1.00, 0.62, 0.18), Color(1.00, 0.88, 0.24),
		Color(0.30, 0.96, 0.56), Color(0.28, 0.86, 1.00), Color(0.76, 0.44, 1.00), Color(1.00, 0.46, 0.78),
	]
	for i in range(21):
		var fi: float = float(i)
		var x_n: float = fmod(0.07 * fi + 0.19 * sin(fi * 2.1) + _anim_t * (0.012 + fmod(fi, 4.0) * 0.004), 1.0)
		var y_n: float = fmod(1.0 - fmod(0.11 * fi + _anim_t * (0.032 + fmod(fi, 3.0) * 0.012), 1.0), 1.0)
		var pulse: float = 0.45 + 0.55 * sin(_anim_t * 3.0 + fi * 1.4)
		var r: float = 2.1 + fmod(fi, 3.0) * 1.2
		var bc: Color = ORB_COLS[i % ORB_COLS.size()]
		_mote_ctrl.draw_circle(Vector2(x_n * sz.x, y_n * sz.y), r * 1.8, Color(bc.r, bc.g, bc.b, 0.18 * pulse))
		_mote_ctrl.draw_circle(Vector2(x_n * sz.x, y_n * sz.y), r, Color(bc.r, bc.g, bc.b, 0.56 * pulse))


func _process(dt: float) -> void:
	if _root == null or not _root.visible:
		return
	_anim_t += dt
	_tip_t += dt
	if _tip_t >= 4.2:
		_tip_t = 0.0
		_tip_idx = (_tip_idx + 1) % LOADING_TIPS.size()
		if _lbl_tip != null:
			_lbl_tip.text = LOADING_TIPS[_tip_idx]
	_display_progress = lerpf(_display_progress, current_progress, minf(1.0, dt * 14.0))
	if absf(current_progress - _display_progress) < 0.004:
		_display_progress = current_progress
	_sync_progress_visual()
	if _spinner_lbl != null:
		const FRAMES := ["◆", "◊", "»", "◆"]
		_spinner_lbl.text = FRAMES[int(_anim_t * 4.0) % FRAMES.size()]
	if _mote_ctrl != null:
		_mote_ctrl.queue_redraw()


func _sync_progress_visual() -> void:
	var p: float = clampf(_display_progress, 0.0, 1.0)
	if _bar_fill != null:
		_bar_fill.anchor_right = p
		_bar_fill.color = Color(0.28, 0.92, 0.64).lerp(COL_GOLD, p * 0.45)
	if _lbl_pct != null:
		_lbl_pct.text = "%d%%" % int(round(p * 100.0))


func set_progress(pct: float, stage_th: String) -> void:
	current_progress = clampf(pct, 0.0, 1.0)
	_display_progress = maxf(_display_progress, current_progress * 0.92)
	if _lbl_stage != null and not stage_th.is_empty():
		_lbl_stage.text = stage_th
	_sync_progress_visual()


func show_curtain(dest_th: String, init_stage: String = "กำลังเตรียมข้อมูลฉาก...") -> void:
	var tex: Texture2D = _load_key_art_tex()
	if _bg_tex != null and tex != null:
		_bg_tex.texture = tex
	var ltex: Texture2D = _load_logo_tex()
	if _logo_tex != null and ltex != null:
		_logo_tex.texture = ltex
	_tip_idx = randi() % LOADING_TIPS.size()
	_tip_t = 0.0
	if _lbl_tip != null:
		_lbl_tip.text = LOADING_TIPS[_tip_idx]
	if _lbl_dest != null:
		_lbl_dest.text = "หุ่นเหล็กไหล · " + dest_th
	current_progress = 0.02
	_display_progress = 0.02
	set_progress(0.04, init_stage)
	_root.modulate = Color(1, 1, 1, 1)
	_root.visible = true


func hide_curtain(immediate: bool = false) -> void:
	if _root == null:
		return
	if immediate or not _root.visible:
		_root.visible = false
		_root.modulate = Color(1, 1, 1, 1)
		return
	var tw := create_tween()
	tw.tween_property(_root, "modulate:a", 0.0, 0.22)
	await tw.finished
	_root.visible = false
	_root.modulate = Color(1, 1, 1, 1)


func _input(_event: InputEvent) -> void:
	## Swallow ALL keyboard, mouse & touch events while loading curtain is active so old_scene never receives stray input!
	if is_loading:
		var vp: Viewport = get_viewport()
		if vp != null:
			vp.set_input_as_handled()


func transition_to_scene(scene_path: String, dest_th: String = "กำลังเข้าสู่โลกผจญภัย...") -> void:
	## Smooth native 0% -> 100% loading transition supporting time-sliced `build_world_async` scenes!
	if is_loading:
		return
	is_loading = true
	var tree: SceneTree = get_tree()
	var old_scene: Node = tree.current_scene
	var old_proc_mode: Node.ProcessMode = Node.PROCESS_MODE_INHERIT
	if old_scene != null and is_instance_valid(old_scene):
		# Freeze old_scene immediately so combat/mobs/hotkeys cannot keep ticking behind the loading curtain!
		old_proc_mode = old_scene.process_mode
		old_scene.process_mode = Node.PROCESS_MODE_DISABLED
	var prev_max_fps: int = Engine.max_fps
	var bumped_fps: bool = false
	# Temporarily uncap 30 FPS thermal limit during loading so async frame-sliced boot runs 2x faster on mobile!
	if Engine.max_fps > 0 and Engine.max_fps < 60:
		Engine.max_fps = 60
		bumped_fps = true
	show_curtain(dest_th, "กำลังเปิดเส้นทางสู่ฉากใหม่...")
	await tree.process_frame
	await tree.process_frame

	set_progress(0.10, "กำลังโหลดไฟล์ฉากหลัก...")
	var req_err: Error = ResourceLoader.load_threaded_request(scene_path)
	var packed: PackedScene = null
	if req_err == OK:
		var prog_arr: Array = []
		while true:
			var st: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(scene_path, prog_arr)
			if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				var p_val: float = float(prog_arr[0]) if not prog_arr.is_empty() else 0.3
				set_progress(0.10 + p_val * 0.25, "กำลังโหลดทรัพยากรฉาก...")
				await tree.process_frame
			elif st == ResourceLoader.THREAD_LOAD_LOADED:
				packed = ResourceLoader.load_threaded_get(scene_path) as PackedScene
				break
			else:
				packed = load(scene_path) as PackedScene
				break
	else:
		packed = load(scene_path) as PackedScene

	if packed == null:
		if old_scene != null and is_instance_valid(old_scene):
			old_scene.process_mode = old_proc_mode
		if prev_max_fps > 0:
			Engine.max_fps = prev_max_fps
		is_loading = false
		await hide_curtain(true)
		return

	set_progress(0.36, "กำลังสลับเข้าสู่ฉาก...")
	await tree.process_frame

	# Free old scene BEFORE instantiating next scene -> prevents 2-scene RAM doubling & 2GB iPhone/Android Jetsam OOM!
	if old_scene != null and is_instance_valid(old_scene):
		old_scene.queue_free()
		await tree.process_frame
		await tree.process_frame

	var next_inst: Node = packed.instantiate()
	if next_inst == null:
		if prev_max_fps > 0:
			Engine.max_fps = prev_max_fps
		is_loading = false
		await hide_curtain(true)
		return
	var uses_async_world: bool = next_inst.has_method("build_world_async")
	if uses_async_world:
		next_inst.set("defer_async_build", true)

	tree.root.add_child(next_inst)
	tree.current_scene = next_inst

	if uses_async_world:
		await next_inst.call("build_world_async", Callable(self, "_on_world_async_progress"))
	else:
		set_progress(0.76, "กำลังเตรียมโมเดล 3D และสนามประลอง...")
		await tree.process_frame
		set_progress(0.92, "กำลังปรับแต่งแสงและเสียง...")
		await tree.process_frame

	set_progress(1.0, "พร้อมออกผจญภัย!")
	_display_progress = 1.0
	_sync_progress_visual()
	await tree.process_frame
	await tree.process_frame
	await hide_curtain(false)
	# If target scene did not configure its own FPS cap, restore previous cap so mobile/low-end never leaks 60 FPS!
	if bumped_fps and Engine.max_fps == 60 and prev_max_fps > 0:
		Engine.max_fps = prev_max_fps
	is_loading = false


func _on_world_async_progress(frac: float, label_th: String) -> void:
	set_progress(0.36 + clampf(frac, 0.0, 1.0) * 0.62, label_th)
