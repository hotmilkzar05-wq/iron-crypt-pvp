class_name RouletteSlotUI
extends Panel
## COMPACT TOP-RIGHT Steampunk Brass Slot Machine (`274×112 px`) with REAL Vertical Downward-Scrolling Reels!
## - Anchored cleanly at Top-Right beside the Buff Icon column -> ZERO obstruction of Hero, Mobs, Telegraphs, or Top-Center HUD!
## - Hidden during normal gameplay -> Pops up ONLY on Auto-Spin Box pickup (100% click-through `MOUSE_FILTER_IGNORE`).
## - Real vertical strip scrolling downward inside `clip_contents` windows + sequential bounce-lock (`Reel 0 -> 1 -> 2`).

const SkillIcons := preload("res://scripts/ui/skill_icon_atlas.gd")

const CELL_W: float = 76.0
const CELL_H: float = 52.0
const ICON_SZ: float = 28.0

const REEL_SYMS: Array[Dictionary] = [
	{"id": "atk_fury",     "icon": "cutlass_q",       "txt": "โจมตี+",   "col": Color(1.0, 0.56, 0.24)},
	{"id": "wind_haste",   "icon": "buff_haste",      "txt": "วิ่ง/ตีไว", "col": Color(0.36, 0.94, 1.0)},
	{"id": "gear_cdr",     "icon": "head_focus",      "txt": "ลด CD",    "col": Color(0.42, 0.88, 1.0)},
	{"id": "blood_pirate", "icon": "chest_lifesteal", "txt": "ดูดเลือด", "col": Color(1.0, 0.36, 0.40)},
	{"id": "captain_crit", "icon": "buff_stacks",     "txt": "คริพุ่ง",  "col": Color(1.0, 0.88, 0.26)},
	{"id": "iron_steam",   "icon": "chest_fortress",  "txt": "เกราะเหล็ก","col": Color(0.88, 0.76, 0.36)},
	{"id": "naga_jackpot", "icon": "buff_overdrive",  "txt": "แจ็คพอต!", "col": Color(1.0, 0.84, 0.20)},
]

var lbl_header: Label
var lbl_badge: Label
var lbl_footer: Label

var reel_frames: Array[Panel] = []
var reel_strips: Array[Control] = []

var _reel_phase: Array[float] = [0.0, 0.0, 0.0]
var _reel_start_phase: Array[float] = [0.0, 0.0, 0.0]
var _reel_target_phase: Array[float] = [0.0, 0.0, 0.0]
var _reel_dur: Array[float] = [0.58, 0.94, 1.32]
var _reel_locked: Array[bool] = [true, true, true]
var _reel_last_cell: Array[int] = [0, 0, 0]

var _spinning: bool = false
var _spin_elapsed: float = 0.0
var _show_t: float = 0.0
var _tick_sfx_cd: float = 0.0
var _final_idx: int = 0
var _final_busted: bool = false
var _final_mult: int = 1
var _final_msg: String = ""
var _sfx_ref: Node = null


func _sb(bg: Color, border: Color, bw: int = 2, rad: int = 10) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg; s.border_color = border
	s.set_border_width_all(bw); s.set_corner_radius_all(rad)
	return s


func _make_lbl(txt: String, sz: int, col: Color) -> Label:
	var l := Label.new()
	l.text = txt
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.03, 0.02, 0.04, 0.96))
	l.add_theme_constant_override("outline_size", 3)
	return l


func setup(sfx_node: Node) -> void:
	_sfx_ref = sfx_node
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_TOP_RIGHT)
	offset_left = -336.0; offset_right = -62.0
	offset_top = 72.0; offset_bottom = 184.0
	add_theme_stylebox_override("panel", _sb(Color(0.08, 0.07, 0.06, 0.90), Color(0.98, 0.80, 0.28), 2, 10))
	visible = false

	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	vb.offset_left = 8; vb.offset_right = -8; vb.offset_top = 5; vb.offset_bottom = -5
	vb.add_theme_constant_override("separation", 3)
	add_child(vb)

	# 1. Compact Brass Header Row
	var hdr := HBoxContainer.new()
	hdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hdr.alignment = BoxContainer.ALIGNMENT_CENTER
	hdr.add_theme_constant_override("separation", 6)
	vb.add_child(hdr)

	lbl_header = _make_lbl("สุ่มบัพออโต้", 13, Color(1.0, 0.90, 0.42))
	hdr.add_child(lbl_header)

	lbl_badge = _make_lbl("Lv.1", 13, Color(1.0, 0.72, 0.26))
	hdr.add_child(lbl_badge)

	# 2. 3 COMPACT VERTICAL DOWNWARD-SCROLLING SLOT REELS!
	var reels_h := HBoxContainer.new()
	reels_h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	reels_h.alignment = BoxContainer.ALIGNMENT_CENTER
	reels_h.add_theme_constant_override("separation", 6)
	vb.add_child(reels_h)

	var num_syms: int = REEL_SYMS.size()
	var period: float = float(num_syms) * CELL_H

	for i in range(3):
		var frame := Panel.new()
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.custom_minimum_size = Vector2(CELL_W + 4.0, CELL_H + 4.0)
		frame.add_theme_stylebox_override("panel", _sb(Color(0.04, 0.06, 0.11, 0.98), Color(0.86, 0.68, 0.26), 2, 8))
		reels_h.add_child(frame)
		reel_frames.append(frame)

		# Clipped Drum Window (exact CELL_W x CELL_H inside 2px brass border)
		var clip_win := Control.new()
		clip_win.mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip_win.clip_contents = true
		clip_win.position = Vector2(2.0, 2.0)
		clip_win.size = Vector2(CELL_W, CELL_H)
		frame.add_child(clip_win)

		# Vertical Strip (`NUM_SYMS + 2` cells for seamless downward wrap + mechanical bounce!)
		var strip := Control.new()
		strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		strip.position = Vector2(0.0, -period)
		strip.size = Vector2(CELL_W, float(num_syms + 2) * CELL_H)
		clip_win.add_child(strip)
		reel_strips.append(strip)

		for ci in range(num_syms + 2):
			var sym: Dictionary = REEL_SYMS[ci % num_syms]
			var cell := Control.new()
			cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cell.position = Vector2(0.0, float(ci) * CELL_H)
			cell.size = Vector2(CELL_W, CELL_H)
			strip.add_child(cell)

			# Subtle horizontal brass divider between symbols
			var sep := ColorRect.new()
			sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
			sep.color = Color(0.94, 0.78, 0.34, 0.22)
			sep.position = Vector2(6.0, 0.0)
			sep.size = Vector2(CELL_W - 12.0, 1.0)
			cell.add_child(sep)

			# CRITICAL FIX: set expand_mode & stretch_mode BEFORE assigning texture & size -> 100% Centered!
			var ic := TextureRect.new()
			ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
			ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ic.texture = SkillIcons.get_skill_icon(str(sym["icon"]))
			ic.custom_minimum_size = Vector2(ICON_SZ, ICON_SZ)
			ic.position = Vector2((CELL_W - ICON_SZ) * 0.5, 4.0)
			ic.size = Vector2(ICON_SZ, ICON_SZ)
			cell.add_child(ic)

			var tl := _make_lbl(str(sym["txt"]), 11, sym["col"] as Color)
			tl.position = Vector2(0.0, 32.0)
			tl.size = Vector2(CELL_W, 18.0)
			cell.add_child(tl)

		# Subtle Cylindrical Drum Shading Top & Bottom
		var shade_top := ColorRect.new()
		shade_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		shade_top.color = Color(0.01, 0.01, 0.03, 0.52)
		shade_top.position = Vector2(0.0, 0.0)
		shade_top.size = Vector2(CELL_W, 8.0)
		clip_win.add_child(shade_top)

		var shade_bot := ColorRect.new()
		shade_bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		shade_bot.color = Color(0.01, 0.01, 0.03, 0.52)
		shade_bot.position = Vector2(0.0, CELL_H - 8.0)
		shade_bot.size = Vector2(CELL_W, 8.0)
		clip_win.add_child(shade_bot)

		# Crisp Golden Payline Notches on Left/Right Edges
		var pl_l := ColorRect.new()
		pl_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pl_l.color = Color(1.0, 0.86, 0.24, 0.88)
		pl_l.position = Vector2(0.0, CELL_H * 0.5 - 2.0)
		pl_l.size = Vector2(5.0, 4.0)
		clip_win.add_child(pl_l)
		var pl_r := ColorRect.new()
		pl_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pl_r.color = Color(1.0, 0.86, 0.24, 0.88)
		pl_r.position = Vector2(CELL_W - 5.0, CELL_H * 0.5 - 2.0)
		pl_r.size = Vector2(5.0, 4.0)
		clip_win.add_child(pl_r)

		var init_k: int = [0, 1, 4][i]
		_reel_phase[i] = fposmod(period - float(init_k) * CELL_H, period)
		_apply_strip_pos(i, _reel_phase[i])

	# 3. Compact Result Footer
	lbl_footer = _make_lbl("กำลังสุ่มบัพ...", 11, Color(1.0, 0.94, 0.60))
	vb.add_child(lbl_footer)


func _apply_strip_pos(reel_idx: int, phase_px: float, bounce_px: float = 0.0) -> void:
	var period: float = float(REEL_SYMS.size()) * CELL_H
	var w: float = fposmod(phase_px, period)
	reel_strips[reel_idx].position.y = (w - period) + bounce_px


func trigger_spin(res: Dictionary, roulette_ref: RefCounted) -> void:
	visible = true
	modulate = Color.WHITE
	_spinning = true
	_spin_elapsed = 0.0
	_show_t = 3.2
	_final_msg = str(res.get("msg", ""))
	_final_busted = false
	_final_mult = maxi(1, int(res.get("stack", roulette_ref.stack_level if (roulette_ref != null and "stack_level" in roulette_ref) else 1)))
	var bid: String = str(res.get("buff_id", ""))
	if bid.is_empty() and roulette_ref != null and "active_buff" in roulette_ref:
		bid = str((roulette_ref.active_buff as Dictionary).get("id", ""))
	_final_idx = 0
	for si in range(REEL_SYMS.size()):
		if str(REEL_SYMS[si]["id"]) == bid:
			_final_idx = si
			break

	var period: float = float(REEL_SYMS.size()) * CELL_H
	var w_target: float = fposmod(period - float(_final_idx) * CELL_H, period)

	for i in range(3):
		var cur_p: float = fposmod(_reel_phase[i], period)
		_reel_phase[i] = cur_p
		_reel_start_phase[i] = cur_p
		var extra_loops: int = 3 + i * 2
		var delta_to_target: float = fposmod(w_target - cur_p, period)
		if delta_to_target < CELL_H * 1.5:
			delta_to_target += period
		_reel_target_phase[i] = cur_p + float(extra_loops) * period + delta_to_target
		_reel_dur[i] = 0.52 + float(i) * 0.34
		_reel_locked[i] = false
		_reel_last_cell[i] = int(floor(cur_p / CELL_H))
		reel_frames[i].add_theme_stylebox_override("panel", _sb(Color(0.04, 0.06, 0.11, 0.98), Color(0.44, 0.86, 1.0), 2, 8))

	add_theme_stylebox_override("panel", _sb(Color(0.10, 0.08, 0.06, 0.94), Color(1.0, 0.86, 0.30), 3, 12))
	var is_jp: bool = (bid == "naga_jackpot")
	lbl_badge.text = "🌟 JACKPOT!" if is_jp else ("★ Lv.%d!" % _final_mult if _final_mult >= 2 else "Lv.1")
	lbl_badge.add_theme_color_override("font_color", Color(1.0, 0.90, 0.24))
	lbl_footer.text = "⏳ เก็บกล่องบัพแล้ว! กำลังหมุนสุ่มออโต้..."
	lbl_footer.add_theme_color_override("font_color", Color(1.0, 0.94, 0.60))
	if _sfx_ref != null and _sfx_ref.has_method("play"):
		_sfx_ref.play("magic_cast")


func tick_ui(dt: float) -> void:
	if _tick_sfx_cd > 0.0:
		_tick_sfx_cd = maxf(0.0, _tick_sfx_cd - dt)
	if not visible:
		return

	if _spinning:
		_spin_elapsed += dt
		var all_locked: bool = true
		for i in range(3):
			if _reel_locked[i]:
				continue
			var dur: float = _reel_dur[i]
			var u: float = clampf(_spin_elapsed / dur, 0.0, 1.0)
			var ease_u: float = 1.0 - pow(1.0 - u, 3.2)
			var ph: float = lerpf(_reel_start_phase[i], _reel_target_phase[i], ease_u)
			var bounce_px: float = 0.0
			if u >= 0.86 and u < 1.0:
				var bu: float = (u - 0.86) / 0.14
				bounce_px = sin(bu * PI) * 6.5
			_reel_phase[i] = ph
			_apply_strip_pos(i, ph, bounce_px)

			var cell_now: int = int(floor(ph / CELL_H))
			if cell_now != _reel_last_cell[i]:
				_reel_last_cell[i] = cell_now
				if _tick_sfx_cd <= 0.0 and _sfx_ref != null and _sfx_ref.has_method("play"):
					_tick_sfx_cd = 0.055
					_sfx_ref.play("equip", 0.14, -8.5)

			if u >= 1.0:
				_reel_locked[i] = true
				_reel_phase[i] = _reel_target_phase[i]
				_apply_strip_pos(i, _reel_phase[i], 0.0)
				if _final_busted:
					reel_frames[i].add_theme_stylebox_override("panel", _sb(Color(0.18, 0.06, 0.07, 0.98), Color(1.0, 0.34, 0.28), 3, 8))
				else:
					reel_frames[i].add_theme_stylebox_override("panel", _sb(Color(0.06, 0.13, 0.10, 0.98), Color(1.0, 0.88, 0.30), 3, 8))
				if _sfx_ref != null and _sfx_ref.has_method("play"):
					_sfx_ref.play("equip", 0.22, -4.0)
			else:
				all_locked = false

		if all_locked:
			_spinning = false
			_show_t = 3.2
			if _final_busted:
				add_theme_stylebox_override("panel", _sb(Color(0.18, 0.06, 0.07, 0.95), Color(1.0, 0.34, 0.28), 3, 12))
				lbl_footer.text = "💥 วงล้อแตก! รอคูลดาวน์แล้วค่อยลุ้นใหม่ครับ"
				lbl_footer.add_theme_color_override("font_color", Color(1.0, 0.42, 0.36))
				if _sfx_ref != null and _sfx_ref.has_method("play"):
					_sfx_ref.play("forge_fail")
			else:
				add_theme_stylebox_override("panel", _sb(Color(0.08, 0.14, 0.10, 0.95), Color(1.0, 0.90, 0.34), 3, 12))
				var sym_txt: String = str(REEL_SYMS[_final_idx % REEL_SYMS.size()]["txt"])
				if _final_mult >= 3:
					lbl_footer.text = "★ เต็มขั้น Lv.3 (%s)!" % sym_txt
					lbl_footer.add_theme_color_override("font_color", Color(1.0, 0.92, 0.30))
				else:
					lbl_footer.text = "ได้ %s Lv.%d! (เก็บกล่องอัปขั้นได้)" % [sym_txt, _final_mult]
					lbl_footer.add_theme_color_override("font_color", Color(0.46, 1.0, 0.58))
				if _sfx_ref != null and _sfx_ref.has_method("play"):
					_sfx_ref.play("forge_ok")
	else:
		_show_t = maxf(0.0, _show_t - dt)
		if _show_t <= 0.55:
			modulate.a = clampf(_show_t / 0.55, 0.0, 1.0)
		if _show_t <= 0.0:
			visible = false
			modulate = Color.WHITE


func sync_layout(_has_top_hud: bool, popup_open: bool) -> void:
	## Always docked cleanly at Top-Right (beside right-side buff column) -> NEVER blocks center screen!
	offset_left = -336.0
	offset_right = -62.0
	offset_top = 72.0
	offset_bottom = 184.0
	if popup_open and visible:
		visible = false
		_spinning = false
		_show_t = 0.0
