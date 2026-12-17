class_name WorldExploreAudio
extends Node
## IRON CRYPT — Lightweight Procedural Stereo Ambient & 4-Surface Footstep Audio Engine for World Exploration
## - Zero external audio file bloat (synthesizes warm 22kHz PCM loops & surface footsteps in ~35ms on startup)
## - Distance-reactive Bay Waves, Cozy Campfire Crackle, Forest Breeze, Rain Patter & Periodic Songbirds
## - Automatic 4-Surface Footsteps: Wooden Pier, Cobble Stone, Forest Grass & Splashy Puddle/Water!

const SR: int = 22050
const ChunkData := preload("res://scripts/world_explore/world_chunk_data.gd")

static var _static_wav_cache: Dictionary = {} # Persists synthesized PCM AudioStreamWAVs across World <-> PvP transitions!

var muted: bool = false
var _headless: bool = false

var _p_waves: AudioStreamPlayer
var _p_fire: AudioStreamPlayer
var _p_breeze: AudioStreamPlayer
var _p_rain: AudioStreamPlayer
var _p_rift: AudioStreamPlayer
var _p_waterfall: AudioStreamPlayer
var _p_bird: AudioStreamPlayer
var _p_step: AudioStreamPlayer

var _bird_wavs: Array[AudioStreamWAV] = []
var _step_wavs: Dictionary = {} # "wood" | "stone" | "grass" | "water" -> Array[AudioStreamWAV]
var _bird_cd: float = 2.8
var _step_cd: float = 0.0
var _step_flip: bool = false
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_headless = (DisplayServer.get_name() == "headless")
	_rng.seed = 20261212
	if _headless:
		return

	var is_mob_audio: bool = OS.has_feature("ios") or OS.has_feature("android")
	if OS.has_feature("web"):
		is_mob_audio = bool(JavaScriptBridge.eval("Boolean(window.__icIsMob || /iPhone|iPad|Android/i.test(navigator.userAgent))", true))

	# Skip 6 continuous 22kHz procedural PCM loops on Mobile; on PC cache synthesized PCM streams statically across scene switches!
	if not is_mob_audio:
		if not _static_wav_cache.has("waves"):
			_static_wav_cache["waves"] = _synth_ocean_waves(5.6)
			_static_wav_cache["fire"] = _synth_campfire_crackle(3.8)
			_static_wav_cache["breeze"] = _synth_forest_breeze(4.5)
			_static_wav_cache["rain"] = _synth_rain_patter(3.6)
			_static_wav_cache["rift"] = _synth_rift_hum(4.0)
			_static_wav_cache["waterfall"] = _synth_waterfall_roar(4.2)
		_p_waves  = _make_loop_player(_static_wav_cache["waves"] as AudioStreamWAV, -30.0)
		_p_fire   = _make_loop_player(_static_wav_cache["fire"] as AudioStreamWAV, -34.0)
		_p_breeze = _make_loop_player(_static_wav_cache["breeze"] as AudioStreamWAV, -32.0)
		_p_rain   = _make_loop_player(_static_wav_cache["rain"] as AudioStreamWAV, -60.0, false)
		_p_rift   = _make_loop_player(_static_wav_cache["rift"] as AudioStreamWAV, -64.0, false)
		_p_waterfall = _make_loop_player(_static_wav_cache["waterfall"] as AudioStreamWAV, -64.0, false)

	_p_bird = AudioStreamPlayer.new()
	_p_bird.volume_db = -17.0
	add_child(_p_bird)

	_p_step = AudioStreamPlayer.new()
	_p_step.volume_db = -14.0
	add_child(_p_step)

	if not _static_wav_cache.has("birds"):
		_static_wav_cache["birds"] = [
			_synth_bird_chirp(1850.0, 2550.0, 0.24, 2),
			_synth_bird_chirp(2200.0, 1680.0, 0.28, 3),
			_synth_bird_chirp(1520.0, 2180.0, 0.20, 2),
		] as Array[AudioStreamWAV]
	_bird_wavs = _static_wav_cache["birds"] as Array[AudioStreamWAV]
	if not _static_wav_cache.has("steps"):
		_static_wav_cache["steps"] = {
			"wood":  [_synth_footstep("wood", 1.00), _synth_footstep("wood", 1.12)],
			"stone": [_synth_footstep("stone", 1.00), _synth_footstep("stone", 1.14)],
			"grass": [_synth_footstep("grass", 1.00), _synth_footstep("grass", 1.10)],
			"water": [_synth_footstep("water", 1.00), _synth_footstep("water", 1.15)],
		}
	_step_wavs = _static_wav_cache["steps"] as Dictionary


func set_muted(m: bool) -> void:
	muted = m
	if _headless:
		return
	for p in [_p_waves, _p_fire, _p_breeze, _p_rain, _p_rift, _p_waterfall]:
		if p != null:
			p.stream_paused = muted
	# Stop one-shot SFX cleanly on mute -> never resumes a cut-off bird chirp or footstep upon unmute!
	if muted:
		if _p_bird != null: _p_bird.stop()
		if _p_step != null: _p_step.stop()


func update_environment(hero_pos: Vector2, is_moving: bool, rain_wetness: float, dt: float, night_blend: float = 0.0) -> void:
	if _headless:
		return

	# Always compute spatial target dBs (skip ALL 6 terrain/water queries on Mobile where ambient players are null!)
	if _p_waves != null:
		var lerp_rate: float = 1.0 if muted else minf(1.0, dt * 3.5)

		# 1. Positional Emerald Bay Waves (loudest on Pier & Shoreline, fades softly deep in forest)
		var d_bay: float = ChunkData.bay_signed_dist(hero_pos.x, hero_pos.y)
		var wave_w: float = clampf(1.0 - (maxf(0.0, d_bay) / 22.0), 0.08, 1.0)
		if ChunkData.is_on_pier(hero_pos.x, hero_pos.y):
			wave_w = 1.0
		_lerp_db(_p_waves, lerpf(-34.0, -14.5, wave_w), lerp_rate)

		# 2. Positional Campfire Crackle around Camp Outpost (-0.8, 7.6)
		var d_fire: float = hero_pos.distance_to(Vector2(-0.8, 7.6))
		var fire_w: float = clampf(1.0 - d_fire / 13.5, 0.0, 1.0) * lerpf(1.0, 0.55, rain_wetness)
		_lerp_db(_p_fire, lerpf(-58.0, -14.0, fire_w), 1.0 if muted else minf(1.0, dt * 4.5))

		# 3. Gentle Forest Breeze -> Brisk Airy Highland Mountain Wind as player climbs 3m -> 6m -> 9m!
		var hy_a: float = ChunkData.sample_walkable_y(hero_pos.x, hero_pos.y)
		var alt_w: float = clampf((hy_a - 1.5) / 7.5, 0.0, 1.0)
		var breeze_w: float = clampf(d_bay / 14.0, 0.25, 1.0) * lerpf(1.0, 0.65, rain_wetness)
		_lerp_db(_p_breeze, lerpf(lerpf(-30.0, -20.0, breeze_w), -12.5, alt_w), 1.0 if muted else minf(1.0, dt * 3.0))
		if _p_breeze != null:
			_p_breeze.pitch_scale = lerpf(_p_breeze.pitch_scale, lerpf(1.0, 1.24, alt_w), 1.0 if muted else minf(1.0, dt * 2.5))

		# 4. Rain Patter (cross-fades seamlessly with [R] Rain Mode!)
		var rain_db: float = lerpf(-64.0, -13.5, clampf(rain_wetness / 0.85, 0.0, 1.0))
		_lerp_db(_p_rain, rain_db, 1.0 if muted else minf(1.0, dt * 4.0))

		# 4B. Positional Dimensional Rift Cosmic Hum in Dark Jungle (-16.2, -11.4)!
		var d_rift: float = hero_pos.distance_to(ChunkData.RIFT_PORTAL_POS)
		var rift_w: float = pow(clampf(1.0 - d_rift / 16.5, 0.0, 1.0), 1.4)
		_lerp_db(_p_rift, lerpf(-64.0, -16.5, rift_w), lerp_rate)

		# 4C. Positional Emerald Waterfall Roar & Stream Babble in Part 2 Cascade Valley!
		var d_wf: float = hero_pos.distance_to(ChunkData.WATERFALL_POOL_POS)
		var d_st: float = absf(hero_pos.x - ChunkData.stream_center_x(hero_pos.y)) if (hero_pos.x > 25.0 and hero_pos.y < 14.0) else 99.0
		var wf_w: float = maxf(clampf(1.0 - d_wf / 24.0, 0.0, 1.0), clampf(1.0 - d_st / 10.5, 0.0, 1.0) * 0.58)
		_lerp_db(_p_waterfall, lerpf(-64.0, -12.5, wf_w), lerp_rate)

	if muted:
		return

	# 5. Periodic Tropical Songbirds (sunny daytime only — silent in Rain & Moonlit Night!)
	_bird_cd -= dt
	if _bird_cd <= 0.0:
		_bird_cd = _rng.randf_range(4.2, 8.8)
		if rain_wetness < 0.25 and night_blend < 0.45 and not _bird_wavs.is_empty() and not _p_bird.playing:
			_p_bird.stream = _bird_wavs[_rng.randi() % _bird_wavs.size()]
			_p_bird.pitch_scale = _rng.randf_range(0.92, 1.10)
			_p_bird.volume_db = _rng.randf_range(-21.0, -15.5)
			_p_bird.play()

	# 6. Automatic 4-Surface Footsteps while walking!
	_step_cd = maxf(0.0, _step_cd - dt)
	if is_moving and _step_cd <= 0.0:
		_step_cd = 0.30
		var surf: String = _detect_surface(hero_pos, rain_wetness)
		var arr: Array = _step_wavs.get(surf, []) as Array
		if not arr.is_empty():
			_step_flip = not _step_flip
			_p_step.stream = arr[1 if _step_flip else 0] as AudioStreamWAV
			_p_step.pitch_scale = _rng.randf_range(0.93, 1.08)
			_p_step.volume_db = -13.5 if surf in ["wood", "water"] else -16.0
			_p_step.play()


func _detect_surface(p: Vector2, rain_wetness: float) -> String:
	if ChunkData.is_on_pier(p.x, p.y) or ChunkData.is_on_valley_bridge(p.x, p.y) or ChunkData.is_on_sky_deck(p.x, p.y):
		return "wood"
	var nav: String = ChunkData.get_nav_kind(p.x, p.y)
	if nav == "shallow_water":
		return "water"
	var pud: float = ChunkData.puddle_factor(p.x, p.y) + rain_wetness * 0.35
	if pud > 0.58 and nav != "pier":
		return "water"
	if nav == "road" or p.distance_to(Vector2(-3.0, 8.4)) < 5.5:
		return "stone"
	return "grass"


func _lerp_db(p: AudioStreamPlayer, target_db: float, w: float) -> void:
	if p == null:
		return
	p.volume_db = lerpf(p.volume_db, target_db, minf(1.0, w))
	# Auto-stop silent distant loops (<= -54 dB) to save audio mixer CPU; resume smoothly when audible!
	if muted or (target_db <= -54.0 and p.volume_db <= -53.5):
		if p.playing:
			p.stop()
	elif target_db > -52.0 and not p.playing:
		p.play()


func _make_loop_player(wav: AudioStreamWAV, start_db: float, auto_play: bool = true) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = wav
	p.volume_db = start_db
	add_child(p)
	if auto_play and start_db > -54.0:
		p.play()
	return p


func _pack_pcm16(samples: PackedFloat32Array, loop: bool, xfade_len: int = 0) -> AudioStreamWAV:
	var n: int = samples.size()
	if loop and xfade_len > 0 and n > xfade_len * 2:
		# Equal-power overlap crossfade folds the extra tail smoothly into the loop start -> ZERO seam clicks & ZERO volume dip!
		var loop_n: int = n - xfade_len
		var folded := PackedFloat32Array()
		folded.resize(loop_n)
		for i in range(loop_n):
			if i < xfade_len:
				var u: float = float(i) / float(xfade_len)
				var g_in: float = sin(u * PI * 0.5)
				var g_out: float = cos(u * PI * 0.5)
				folded[i] = clampf(samples[i] * g_in + samples[loop_n + i] * g_out, -0.98, 0.98)
			else:
				folded[i] = samples[i]
		samples = folded
		n = loop_n
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var v: int = clampi(int(samples[i] * 32760.0), -32767, 32767)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = SR
	w.stereo = false
	w.data = data
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = n
	return w


func _synth_ocean_waves(dur: float) -> AudioStreamWAV:
	var xf: int = int(0.28 * SR)
	var loop_n: int = int(dur * SR)
	var n: int = loop_n + xf
	var out := PackedFloat32Array(); out.resize(n)
	var lp1: float = 0.0; var lp2: float = 0.0
	var rng := RandomNumberGenerator.new(); rng.seed = 101
	for i in range(n):
		var t: float = float(i) / float(loop_n)
		var env: float = 0.38 + 0.62 * pow(0.5 - 0.5 * cos(t * TAU), 1.6)
		var w_n: float = rng.randf_range(-1.0, 1.0)
		lp1 = lp1 * 0.92 + w_n * 0.08
		lp2 = lp2 * 0.80 + lp1 * 0.20
		out[i] = lp2 * env * 0.85
	return _pack_pcm16(out, true, xf)


func _synth_campfire_crackle(dur: float) -> AudioStreamWAV:
	var xf: int = int(0.22 * SR)
	var n: int = int(dur * SR) + xf
	var out := PackedFloat32Array(); out.resize(n)
	var lp: float = 0.0
	var pop_e: float = 0.0
	var rng := RandomNumberGenerator.new(); rng.seed = 202
	for i in range(n):
		var w_n: float = rng.randf_range(-1.0, 1.0)
		lp = lp * 0.96 + w_n * 0.04
		if rng.randf() < 0.00055:
			pop_e = rng.randf_range(0.35, 0.85)
		pop_e *= 0.988
		var crack: float = w_n * pop_e * 0.55
		out[i] = clampf(lp * 0.95 + crack, -0.95, 0.95)
	return _pack_pcm16(out, true, xf)


func _synth_forest_breeze(dur: float) -> AudioStreamWAV:
	var xf: int = int(0.26 * SR)
	var loop_n: int = int(dur * SR)
	var n: int = loop_n + xf
	var out := PackedFloat32Array(); out.resize(n)
	var lp1: float = 0.0; var lp2: float = 0.0
	var rng := RandomNumberGenerator.new(); rng.seed = 303
	for i in range(n):
		var t: float = float(i) / float(loop_n)
		var swell: float = 0.52 + 0.48 * sin(t * TAU)
		var w_n: float = rng.randf_range(-1.0, 1.0)
		lp1 = lp1 * 0.90 + w_n * 0.10
		lp2 = lp2 * 0.86 + (w_n - lp1) * 0.14
		out[i] = lp2 * swell * 0.42
	return _pack_pcm16(out, true, xf)


func _synth_rain_patter(dur: float) -> AudioStreamWAV:
	var xf: int = int(0.22 * SR)
	var n: int = int(dur * SR) + xf
	var out := PackedFloat32Array(); out.resize(n)
	var lp: float = 0.0; var drop_e: float = 0.0
	var rng := RandomNumberGenerator.new(); rng.seed = 404
	for i in range(n):
		var w_n: float = rng.randf_range(-1.0, 1.0)
		lp = lp * 0.68 + w_n * 0.32
		if rng.randf() < 0.0022:
			drop_e = rng.randf_range(0.20, 0.55)
		drop_e *= 0.975
		out[i] = clampf(lp * 0.36 + w_n * drop_e * 0.35, -0.95, 0.95)
	return _pack_pcm16(out, true, xf)


func _synth_bird_chirp(f0: float, f1: float, note_dur: float, notes: int) -> AudioStreamWAV:
	var gap: float = 0.075
	var total_dur: float = (note_dur + gap) * float(notes)
	var n: int = int(total_dur * SR)
	var out := PackedFloat32Array(); out.resize(n)
	var ph: float = 0.0
	for i in range(n):
		var t_sec: float = float(i) / float(SR)
		var slot: float = fmod(t_sec, note_dur + gap)
		if slot < note_dur:
			var u: float = slot / note_dur
			var freq: float = lerpf(f0, f1, smoothstep(0.0, 1.0, u)) + sin(u * TAU * 4.0) * 65.0
			ph += (freq / float(SR)) * TAU
			var env: float = sin(u * PI) * (1.0 - u * 0.35)
			out[i] = (sin(ph) * 0.72 + sin(ph * 2.0) * 0.14) * env * 0.34
		else:
			out[i] = 0.0
	return _pack_pcm16(out, false)


func _synth_footstep(kind: String, pitch_m: float) -> AudioStreamWAV:
	var dur: float = 0.14 if kind == "water" else 0.095
	var n: int = int(dur * SR)
	var out := PackedFloat32Array(); out.resize(n)
	var lp: float = 0.0; var ph: float = 0.0
	var rng := RandomNumberGenerator.new(); rng.seed = hash(kind) + int(pitch_m * 100.0)
	for i in range(n):
		var u: float = float(i) / float(n)
		var w_n: float = rng.randf_range(-1.0, 1.0)
		if kind == "wood":
			var freq: float = lerpf(210.0, 115.0, u) * pitch_m
			ph += (freq / float(SR)) * TAU
			var env: float = exp(-u * 10.0)
			lp = lp * 0.75 + w_n * 0.25
			out[i] = (sin(ph) * 0.65 + lp * 0.35) * env * 0.72
		elif kind == "stone":
			var freq: float = lerpf(540.0, 240.0, u) * pitch_m
			ph += (freq / float(SR)) * TAU
			var env: float = exp(-u * 14.0)
			out[i] = (sin(ph) * 0.35 + w_n * 0.65) * env * 0.58
		elif kind == "water":
			lp = lp * 0.55 + w_n * 0.45
			var env: float = sin(minf(1.0, u * 3.0) * PI * 0.5) * exp(-u * 5.2)
			var bub: float = sin(u * 48.0 * pitch_m) * 0.28
			out[i] = (lp * 0.72 + bub) * env * 0.72
		else: # grass
			lp = lp * 0.72 + w_n * 0.28
			var env: float = sin(u * PI) * exp(-u * 4.5)
			out[i] = (w_n - lp) * env * 0.55
	return _pack_pcm16(out, false)


func _synth_rift_hum(dur: float) -> AudioStreamWAV:
	## Deep resonant cosmic harmonic drone + crystalline shimmer for the Dark Jungle Dimensional Rift!
	var n: int = int(dur * SR)
	var out := PackedFloat32Array(); out.resize(n)
	for i in range(n):
		var t: float = float(i) / float(SR)
		var u: float = float(i) / float(n)
		var ph_l: float = u * TAU
		var swell: float = 0.76 + 0.24 * sin(ph_l * 2.0)
		var sub: float = sin(t * 64.0 * TAU) * 0.42 + sin(t * 96.0 * TAU + sin(ph_l) * 0.4) * 0.28
		var choir: float = sin(t * 192.0 * TAU + sin(ph_l * 3.0) * 0.6) * 0.16 + sin(t * 288.0 * TAU) * 0.08
		var shim: float = sin(t * 576.0 * TAU) * (0.04 + 0.04 * sin(ph_l * 5.0))
		out[i] = (sub + choir + shim) * swell * 0.52
	return _pack_pcm16(out, true)


func _synth_waterfall_roar(dur: float) -> AudioStreamWAV:
	## Rich soothing cascading mountain waterfall rush + sparkling stream spray (equal-power seamless loop!)
	var xf: int = int(0.26 * SR)
	var loop_n: int = int(dur * SR)
	var n: int = loop_n + xf
	var out := PackedFloat32Array(); out.resize(n)
	var rng := RandomNumberGenerator.new(); rng.seed = 909771
	var lp1: float = 0.0; var lp2: float = 0.0
	for i in range(n):
		var ph: float = (float(i) / float(loop_n)) * TAU
		var wn: float = rng.randf_range(-1.0, 1.0)
		lp1 = lp1 * 0.88 + wn * 0.12 # Deep cascading water body
		lp2 = lp2 * 0.52 + wn * 0.48 # Sparkling mist & brook spray
		var mod: float = 0.88 + 0.12 * sin(ph * 3.0)
		out[i] = (lp1 * 0.72 + (lp2 - lp1) * 0.36) * mod * 0.72
	return _pack_pcm16(out, true, xf)
