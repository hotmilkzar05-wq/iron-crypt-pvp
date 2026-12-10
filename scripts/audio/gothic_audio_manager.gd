class_name GothicAudioManager
extends Node
## IRON CRYPT — Real Audio & Layered Sound Design Engine:
## - Universal `.mp3` / `.wav` / `.ogg` Runtime Loader (ZERO Editor re-import required!)
## - Timed Multi-Layer Sound Design (`0ms -> 35ms -> 85ms`) + Round-Robin Variation (100% real CC0 audio samples!)
## - Distinct sonic identity for ALL 5 Weapons (15 moves), 5 Armors, 5 Boots, Potion, Explosion & Lightning!
## - Clean Mech Audio Rule: Mech uses 100% matching Weapon/Human SFX & ZERO engine hum — ONLY heavy Mech walking footsteps!

const BGM_MAP: Dictionary = {
	"hub_sanctuary":   "res://assets/audio/bgm/Retro Mystic.ogg",
	"custom_battle":   "res://assets/audio/bgm/Mission Plausible.ogg",
	"wardrobe_hangar": "res://assets/audio/bgm/Space Cadet.ogg",
	"pvp_siege":       "res://assets/audio/bgm/Mission Plausible.ogg",
	"gauntlet_road":   "res://assets/audio/bgm/Infinite Descent.ogg",
	"world_gothic":    "res://assets/audio/bgm/Flowing Rocks.ogg",
	"mech_overdrive":  "res://assets/audio/bgm/Retro Mystic.ogg",
}

var muted: bool = false
var bgm_vol_db: float = -13.5
var ambient_vol_db: float = -22.0
var sfx_vol_db: float = -6.5
var bgm_user_vol: float = 0.75 # 0.0..1.0 user slider
var sfx_user_vol: float = 0.85 # 0.0..1.0 user slider
var _prewarm_queue: Array[String] = []

var _is_headless: bool = false
var _is_mobile_web: bool = false
var _stream_cache: Dictionary = {}
var _bgm_a: AudioStreamPlayer
var _bgm_b: AudioStreamPlayer
var _bgm_active_a: bool = true
var _current_bgm_key: String = ""
var _fade_t: float = 1.0
var _combo_adrenaline_target: float = 0.0
var _combo_adrenaline_cur: float = 0.0
var _ambient_player: AudioStreamPlayer
var _mech_hum_active: bool = false
var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_cursor: int = 0
var _delayed_layers: Array[Dictionary] = []
var _rr_idx: Dictionary = {}
var _audio_path_cache: Dictionary = {} # base_res -> resolved path or "" (ZERO per-SFX FS checks on Web!)
var _sfx_last_ms: Dictionary = {} # eff_id -> last play tick ms (55ms rate-limit prevents Safari WebAudio storm!)
var _step_cd: float = 0.0
var _step_flip: bool = false
var _ping1_wav: AudioStreamWAV = null
var _ping2_wav: AudioStreamWAV = null
var _has_custom_battle_bgm: bool = false


func _ready() -> void:
	_is_headless = (DisplayServer.get_name() == "headless")
	if OS.has_feature("web"):
		_is_mobile_web = bool(JavaScriptBridge.eval("Boolean(window.__icIsMob)", true))
	_has_custom_battle_bgm = (not OS.has_feature("web")) and (_find_audio_file("res://assets/audio/custom_bgm/battle") != "")
	if _is_headless:
		return
	# Master Bus AudioEffectLimiter on Desktop/PC Web (skipped on Mobile Web to save continuous Safari WebAudio DSP CPU!)
	if not _is_mobile_web:
		var master_idx: int = AudioServer.get_bus_index("Master")
		if master_idx >= 0:
			var has_lim: bool = false
			for ei in range(AudioServer.get_bus_effect_count(master_idx)):
				if AudioServer.get_bus_effect(master_idx, ei) is AudioEffectLimiter:
					has_lim = true
					break
			if not has_lim:
				var lim := AudioEffectLimiter.new()
				lim.ceiling_db = -1.5
				lim.threshold_db = -6.0
				lim.soft_clip_db = 2.0
				AudioServer.add_bus_effect(master_idx, lim)
	_bgm_a = AudioStreamPlayer.new()
	_bgm_b = AudioStreamPlayer.new()
	add_child(_bgm_a)
	add_child(_bgm_b)

	# Skip 24/7 procedural wind/fire noise loop on Mobile Web -> eliminates constant Safari WebAudio resampling heat!
	if not _is_mobile_web:
		_ambient_player = AudioStreamPlayer.new()
		_ambient_player.stream = _build_procedural_wind_fire_ambient()
		_ambient_player.volume_db = ambient_vol_db
		add_child(_ambient_player)
		_ambient_player.play()

	var voice_cnt: int = 8 if _is_mobile_web else 24
	for _i in range(voice_cnt):
		var sp := AudioStreamPlayer.new()
		sp.volume_db = sfx_vol_db
		add_child(sp)
		_sfx_pool.append(sp)


func has_custom_battle_bgm() -> bool:
	return _has_custom_battle_bgm


func _find_audio_file(base_res_no_ext: String) -> String:
	if _audio_path_cache.has(base_res_no_ext):
		return str(_audio_path_cache[base_res_no_ext])
	for ext in [".ogg", ".mp3", ".wav"]:
		var rp: String = base_res_no_ext + ext
		if ResourceLoader.exists(rp) or FileAccess.file_exists(rp) or FileAccess.file_exists(ProjectSettings.globalize_path(rp)):
			_audio_path_cache[base_res_no_ext] = rp
			return rp
	_audio_path_cache[base_res_no_ext] = ""
	return ""


func _load_audio_file(res_path: String, looped: bool = false) -> AudioStream:
	var key: String = res_path + ("|L" if looped else "")
	if _stream_cache.has(key):
		return _stream_cache[key] as AudioStream
	var st: AudioStream = null
	# 1. Packed/Imported ResourceLoader path (WORKS 100% inside Web HTML5 .pck AND Desktop!)
	if ResourceLoader.exists(res_path):
		var res: Resource = ResourceLoader.load(res_path)
		if res is AudioStream:
			st = (res as AudioStream).duplicate() if looped else (res as AudioStream)
			if st is AudioStreamOggVorbis:
				(st as AudioStreamOggVorbis).loop = looped
			elif st is AudioStreamMP3:
				(st as AudioStreamMP3).loop = looped
			elif st is AudioStreamWAV:
				(st as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD if looped else AudioStreamWAV.LOOP_DISABLED
	# 2. Direct Runtime File/Buffer Fallback (for raw unimported drop-in files on Desktop OR Web .pck!)
	if st == null:
		var read_p: String = res_path if FileAccess.file_exists(res_path) else ProjectSettings.globalize_path(res_path)
		if not FileAccess.file_exists(read_p):
			return null
		var low: String = res_path.to_lower()
		var bytes: PackedByteArray = FileAccess.get_file_as_bytes(read_p)
		if bytes.is_empty():
			return null
		if low.ends_with(".ogg"):
			if ClassDB.class_has_method(&"AudioStreamOggVorbis", &"load_from_buffer"):
				var ogg: AudioStreamOggVorbis = AudioStreamOggVorbis.load_from_buffer(bytes)
				if ogg != null:
					ogg.loop = looped
					st = ogg
			else:
				var ogg2: AudioStreamOggVorbis = AudioStreamOggVorbis.load_from_file(read_p)
				if ogg2 != null:
					ogg2.loop = looped
					st = ogg2
		elif low.ends_with(".mp3"):
			var mp3 := AudioStreamMP3.new()
			mp3.data = bytes
			mp3.loop = looped
			st = mp3
		elif low.ends_with(".wav"):
			if ClassDB.class_has_method(&"AudioStreamWAV", &"load_from_buffer"):
				var wav: AudioStreamWAV = AudioStreamWAV.load_from_buffer(bytes)
				if wav != null:
					wav.loop_mode = AudioStreamWAV.LOOP_FORWARD if looped else AudioStreamWAV.LOOP_DISABLED
					st = wav
			elif ClassDB.class_has_method(&"AudioStreamWAV", &"load_from_file"):
				var wav2: AudioStreamWAV = AudioStreamWAV.load_from_file(read_p)
				if wav2 != null:
					wav2.loop_mode = AudioStreamWAV.LOOP_FORWARD if looped else AudioStreamWAV.LOOP_DISABLED
					st = wav2
	if st != null:
		_stream_cache[key] = st
	return st


func unlock_web_audio() -> void:
	## Called on first user click/touch so Chrome/Safari/Edge unlock Web Audio Context & resume BGM cleanly!
	if _is_headless or muted:
		return
	var cur_p: AudioStreamPlayer = _bgm_a if _bgm_active_a else _bgm_b
	if cur_p != null and cur_p.stream != null and not cur_p.playing:
		cur_p.stream_paused = false
		cur_p.play()
	if _ambient_player != null and _ambient_player.stream != null and not _ambient_player.playing:
		_ambient_player.stream_paused = false
		_ambient_player.play()


func set_bgm_volume_01(v: float) -> void:
	bgm_user_vol = clampf(v, 0.0, 1.0)
	bgm_vol_db = -80.0 if bgm_user_vol <= 0.01 else lerpf(-30.0, -10.5, bgm_user_vol)
	ambient_vol_db = -80.0 if bgm_user_vol <= 0.01 else lerpf(-36.0, -19.5, bgm_user_vol)
	if not _is_headless:
		var cur_p: AudioStreamPlayer = _bgm_a if _bgm_active_a else _bgm_b
		if cur_p != null:
			cur_p.volume_db = -80.0 if (muted or bgm_user_vol <= 0.01) else bgm_vol_db
		if _ambient_player != null:
			_ambient_player.volume_db = -80.0 if (muted or bgm_user_vol <= 0.01) else ambient_vol_db


func set_sfx_volume_01(v: float) -> void:
	sfx_user_vol = clampf(v, 0.0, 1.0)
	sfx_vol_db = -80.0 if sfx_user_vol <= 0.01 else lerpf(-26.0, -4.5, sfx_user_vol)


func play_sfx_spatial(sfx_id: String, dist_m: float, max_dist_m: float = 18.0, base_offset_db: float = -4.5) -> void:
	## Spatial attenuated SFX for remote players & 10v10 bots (hears ALL nearby bot/player actions cleanly without drowning self!)
	if _is_headless or muted or sfx_user_vol <= 0.01 or dist_m > max_dist_m:
		return
	var frac: float = clampf(dist_m / maxf(1.0, max_dist_m), 0.0, 1.0)
	var atten_db: float = lerpf(base_offset_db, base_offset_db - 13.5, frac * frac)
	play_sfx(sfx_id, 0.06, atten_db)


func prewarm_core_web_sfx() -> void:
	## Queues core + ALL Mech [R] SFX for smooth staggered loading (ZERO boot or Mech transform freeze!)
	if _is_headless:
		return
	_prewarm_queue = [
		"swish-1", "swish-2", "swish-3", "swish-7", "swish-9",
		"sword-unsheathe", "swing", "heavy_slam", "wall_slam",
		"metal-small1", "chainmail1", "explosion",
		"spell", "magic1", "shade2", "cure1", "bottle",
		"hit", "crit", "ui_click", "dodge", "heal", "equip", "level_up", "fanfare_win", "gunshot", "slash",
		"mech_computer", "mech_door_open", "mech_door_close", "mech_transform", "mech_boom",
		"mech_laser_retro", "mech_laser_heavy", "mech_quake_boom", "mech_thruster_a", "mech_forcefield",
	]


func drain_prewarm_step(max_items: int = 3) -> bool:
	if _is_headless or _prewarm_queue.is_empty():
		_prewarm_queue.clear()
		return true
	var n: int = mini(max_items, _prewarm_queue.size())
	for _i in range(n):
		var s_nm: String = str(_prewarm_queue.pop_front())
		if not s_nm.is_empty():
			_load_sfx_stream(s_nm)
	return _prewarm_queue.is_empty()


func get_prewarm_remaining() -> int:
	return _prewarm_queue.size()


func _load_sfx_stream(sfx_name: String) -> AudioStream:
	var p_custom: String = _find_audio_file("res://assets/audio/custom_sfx/" + sfx_name)
	if not p_custom.is_empty():
		return _load_audio_file(p_custom, false)
	var p_layer: String = _find_audio_file("res://assets/audio/custom_sfx/layers/" + sfx_name)
	if not p_layer.is_empty():
		return _load_audio_file(p_layer, false)
	var p_custom2: String = _find_audio_file("res://assets/audio/sfx/custom/" + sfx_name)
	if not p_custom2.is_empty():
		return _load_audio_file(p_custom2, false)
	var p_base: String = _find_audio_file("res://assets/audio/sfx/" + sfx_name)
	if not p_base.is_empty():
		return _load_audio_file(p_base, false)
	return null


func _pick_rr(pool_key: String, choices: Array[String]) -> String:
	if choices.is_empty():
		return ""
	var idx: int = int(_rr_idx.get(pool_key, 0)) % choices.size()
	_rr_idx[pool_key] = idx + 1
	return choices[idx]


func _queue_layer(sample_name: String, delay_sec: float, pitch_v: float, vol_db: float, jitter: float = 0.04) -> void:
	if _is_mobile_web and delay_sec > 0.002:
		return # Single clean primary attack voice on Mobile Web -> 3x fewer WebAudio BufferSourceNodes!
	var p_eff: float = pitch_v + randf_range(-jitter, jitter)
	if delay_sec <= 0.002:
		_play_stream_direct(_load_sfx_stream(sample_name), p_eff, vol_db)
	else:
		if _delayed_layers.size() < 32:
			_delayed_layers.append({
				"sample": sample_name, "delay": delay_sec,
				"pitch": p_eff, "vol": vol_db,
			})


func _build_procedural_wind_fire_ambient() -> AudioStreamWAV:
	var rate: int = 16000
	var samples: int = rate * 4
	var bytes := PackedByteArray()
	bytes.resize(samples * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	var lp: float = 0.0
	var lp2: float = 0.0
	for i in range(samples):
		var t: float = float(i) / float(rate)
		var swell: float = 0.55 + 0.45 * sin(t * TAU * 0.25)
		var white: float = rng.randf_range(-1.0, 1.0)
		lp = lp * 0.965 + white * 0.035
		lp2 = lp2 * 0.92 + lp * 0.08
		var crackle: float = rng.randf_range(-0.35, 0.35) if rng.randf() < 0.0016 else 0.0
		var v: float = clampf((lp2 * 2.4 * swell + crackle * 0.35) * 0.35, -0.95, 0.95)
		var s16: int = int(round(v * 32767.0))
		if s16 < 0:
			s16 += 65536
		bytes[i * 2] = s16 & 0xFF
		bytes[i * 2 + 1] = (s16 >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = samples
	wav.data = bytes
	return wav


func _get_charge_ping_wav(stage: int) -> AudioStreamWAV:
	## Crisp Crystal-Steel Anime Charge "PING!" Chime (Stage 1 & Stage 2 MAX)
	if stage == 1 and _ping1_wav != null:
		return _ping1_wav
	if stage >= 2 and _ping2_wav != null:
		return _ping2_wav
	var rate: int = 22050
	var dur: float = 0.34 if stage == 1 else 0.48
	var samples: int = int(float(rate) * dur)
	var bytes := PackedByteArray()
	bytes.resize(samples * 2)
	for i in range(samples):
		var t: float = float(i) / float(rate)
		var atk: float = clampf(t / 0.0035, 0.0, 1.0)
		var s: float = 0.0
		if stage == 1:
			var e1: float = exp(-t * 10.5)
			var e2: float = exp(-t * 16.0)
			var e3: float = exp(-t * 26.0)
			s = (sin(TAU * 880.0 * t) * 0.42 * e1
				+ sin(TAU * 1318.5 * t) * 0.34 * e1
				+ sin(TAU * 1760.0 * t) * 0.24 * e2
				+ sin(TAU * 2637.0 * t) * 0.18 * e3) * atk
		else:
			var e1: float = exp(-t * 7.2)
			var t2: float = maxf(0.0, t - 0.032)
			var atk2: float = clampf(t2 / 0.004, 0.0, 1.0) if t >= 0.032 else 0.0
			var e2: float = exp(-t2 * 6.4) * atk2
			var e3: float = exp(-t2 * 13.0) * atk2
			s = (sin(TAU * 1174.7 * t) * 0.32 * e1
				+ sin(TAU * 1760.0 * t) * 0.36 * e2
				+ sin(TAU * 2349.3 * t) * 0.28 * e2
				+ sin(TAU * 3520.0 * t) * 0.16 * e3) * atk
		var s16: int = clampi(int(clampf(s * 0.85, -0.98, 0.98) * 32767.0), -32767, 32767)
		bytes[i * 2] = s16 & 0xFF
		bytes[i * 2 + 1] = (s16 >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
	wav.data = bytes
	if stage == 1:
		_ping1_wav = wav
	else:
		_ping2_wav = wav
	return wav


func play_bgm(bgm_key: String) -> void:
	if _is_headless or bgm_key == _current_bgm_key:
		return
	var path: String = ""
	if not OS.has_feature("web"):
		if bgm_key == "hub_sanctuary":
			path = _find_audio_file("res://assets/audio/custom_bgm/town")
		elif bgm_key == "custom_battle":
			path = _find_audio_file("res://assets/audio/custom_bgm/battle")
	if path.is_empty():
		path = str(BGM_MAP.get(bgm_key, BGM_MAP["hub_sanctuary"]))
	var st: AudioStream = _load_audio_file(path, true)
	if st == null:
		return
	_current_bgm_key = bgm_key
	var next_p: AudioStreamPlayer = _bgm_b if _bgm_active_a else _bgm_a
	_bgm_active_a = not _bgm_active_a
	next_p.stream = st
	next_p.volume_db = -38.0 if not muted else -80.0
	next_p.stream_paused = muted
	next_p.play()
	_fade_t = 0.0


func set_combo_adrenaline(rank_tier: int) -> void:
	if rank_tier >= 6:
		_combo_adrenaline_target = 1.00
	elif rank_tier == 5:
		_combo_adrenaline_target = 0.72
	elif rank_tier == 4:
		_combo_adrenaline_target = 0.45
	elif rank_tier == 3:
		_combo_adrenaline_target = 0.22
	else:
		_combo_adrenaline_target = 0.0


func play(sfx_id: String, pitch_jitter: float = 0.06, vol_offset_db: float = 0.0) -> void:
	play_sfx(sfx_id, pitch_jitter, vol_offset_db)


func _play_stream_direct(st: AudioStream, pitch_scale_v: float, vol_offset_db: float) -> void:
	if st == null or _is_headless or muted or sfx_user_vol <= 0.01 or _sfx_pool.is_empty():
		return
	var p: AudioStreamPlayer = _sfx_pool[_sfx_cursor]
	_sfx_cursor = (_sfx_cursor + 1) % _sfx_pool.size()
	p.stream = st
	# Balanced dynamic ceiling: never blasts ears and never whispers inaudibly!
	p.volume_db = clampf(sfx_vol_db + clampf(vol_offset_db, -18.0, 2.0), -42.0, -2.0)
	p.pitch_scale = clampf(pitch_scale_v, 0.58, 1.60)
	p.play()


func play_sfx_with_combo(sfx_id: String, combo_hits: int = 0) -> void:
	var pitch_add: float = 0.0
	if sfx_id in ["hit", "crit", "slash", "gunshot", "magic_cast", "sword_na", "sword_na3", "hammer_na", "scythe_na", "rifle_na", "rifle_na3", "staff_na", "finisher_hit"]:
		pitch_add = clampf(float(maxi(0, combo_hits - 1)) * 0.0055, 0.0, 0.13)
	play_sfx(sfx_id, 0.045, 0.0, pitch_add)


func play_sfx(sfx_id: String, pitch_jitter: float = 0.05, vol_offset_db: float = 0.0, pitch_bias: float = 0.0) -> void:
	if _is_headless or muted or _sfx_pool.is_empty():
		return
	if sfx_id == "crit_layer":
		return

	# Clean Human-Audio Mech Rule: remap any legacy sci-fi Mech combat/transform SFX onto Human equivalents
	var eff_id: String = sfx_id
	match sfx_id:
		"mech_laser_heavy", "mech_laser_retro", "mech_minigun": eff_id = "rifle_na"
		"mech_thruster_a", "mech_thruster_b": eff_id = "scythe_q_throw"
		"mech_boom", "mech_drop_boom": eff_id = "explosion"
		"mech_quake", "mech_quake_boom": eff_id = "hammer_e"
		"mech_transform", "mech_forcefield": eff_id = "staff_q"
		"mech_door_open": eff_id = "chest_bastion"
		"mech_door_close", "mech_end": eff_id = "equip"
		"mech_computer", "roulette_tick": eff_id = "ui_click"
		"roulette_win": eff_id = "level_up"

	# Per-SFX rate-limit: prevents 12-mob/10v10 AoE hits from flooding Safari's single-thread WebAudio AudioWorklet!
	var now_ms: int = Time.get_ticks_msec()
	var prev_ms: int = int(_sfx_last_ms.get(eff_id, -9999))
	if now_ms - prev_ms < (110 if _is_mobile_web else (65 if OS.has_feature("web") else 40)):
		return
	_sfx_last_ms[eff_id] = now_ms

	# 1. Charge Pings (normalized balanced gain)
	if eff_id == "charge_ping_1" or eff_id == "charge_ping_2":
		var custom_p: AudioStream = _load_sfx_stream(eff_id)
		var st_p: AudioStream = custom_p if custom_p != null else _get_charge_ping_wav(1 if eff_id == "charge_ping_1" else 2)
		_play_stream_direct(st_p, 1.0 + randf_range(-0.015, 0.015), clampf(vol_offset_db + (0.0 if eff_id == "charge_ping_1" else 1.2), -22.0, 2.5))
		return

	# 2. Dedicated User Drop-In Override in `custom_sfx/<eff_id>.(mp3|wav|ogg)` ALWAYS wins!
	var direct_custom: String = _find_audio_file("res://assets/audio/custom_sfx/" + eff_id)
	if not direct_custom.is_empty():
		var st_c: AudioStream = _load_audio_file(direct_custom, false)
		if st_c != null:
			_play_stream_direct(st_c, 1.0 + pitch_bias + randf_range(-pitch_jitter, pitch_jitter), vol_offset_db + 1.5)
			return

	# 3. === LAYERED SOUND DESIGN RECIPES (All 5 Weapons x 3 Moves + 5 Armors + 5 Boots + Potion!) ===
	var pb: float = pitch_bias
	var vb: float = vol_offset_db
	match eff_id:
		# --- ⚔ CUTLASS / BLADE BOT ---
		"sword_na", "slash":
			var sw_s: String = _pick_rr("sword_na", ["swish-1", "swish-2", "swish-3"])
			_queue_layer(sw_s, 0.0, 1.04 + pb, vb + 1.2)
			return
		"sword_na3":
			_queue_layer("swish-7", 0.0, 1.00 + pb, vb + 2.0)
			_queue_layer("sword-unsheathe2", 0.025, 1.12 + pb, vb - 1.5)
			return
		"sword_q":
			_queue_layer("swish-7", 0.0, 0.94 + pb, vb + 2.2)
			_queue_layer("sword-unsheathe", 0.028, 1.04 + pb, vb + 0.5)
			return
		"sword_e":
			var sw_e: String = _pick_rr("sword_e", ["swish-9", "swish-10", "swish-11"])
			_queue_layer(sw_e, 0.0, 1.02 + pb, vb + 2.0)
			_queue_layer("sword-unsheathe3", 0.032, 1.16 + pb, vb - 2.0)
			return

		# --- 🔨 BRASS HAMMER / CLANKER ---
		"hammer_na":
			var h_sw: String = _pick_rr("hammer_na", ["swing", "swing2", "swing3"])
			_queue_layer(h_sw, 0.0, 0.78 + pb * 0.5, vb + 1.5)
			_queue_layer("heavy_slam", 0.035, 0.92 + pb * 0.5, vb + 1.0)
			return
		"hammer_q":
			_queue_layer("swing2", 0.0, 0.72, vb + 2.0)
			_queue_layer("wall_slam", 0.035, 0.90, vb + 2.5)
			_queue_layer("metal-small1", 0.055, 0.88, vb - 1.0)
			return
		"hammer_e":
			_queue_layer("explosion", 0.0, 0.76, vb + 1.5)
			_queue_layer("heavy_slam", 0.042, 0.80, vb + 2.5)
			_queue_layer("metal-ringing", 0.088, 0.78, vb - 2.5)
			return

		# --- 🔱 HARPOON / SCYTHE BOT ---
		"scythe_na":
			var sc_sw: String = _pick_rr("scythe_na", ["swish-4", "swish-5", "swish-6"])
			_queue_layer(sc_sw, 0.0, 0.96 + pb, vb + 1.2)
			_queue_layer("metal-small2", 0.024, 1.22 + pb, vb - 4.0)
			return
		"scythe_q_throw":
			_queue_layer("swish-8", 0.0, 1.02, vb + 1.8)
			_queue_layer("chainmail1", 0.020, 1.18, vb + 0.5)
			return
		"scythe_q_pull":
			_queue_layer("metal-ringing", 0.0, 1.15, vb + 1.5)
			_queue_layer("chainmail2", 0.032, 1.06, vb + 0.5)
			return
		"scythe_e":
			_queue_layer("spell", 0.0, 0.82, vb + 1.2)
			_queue_layer("shade2", 0.050, 0.92, vb - 1.0)
			_queue_layer("explosion", 0.090, 0.88, vb + 1.5)
			return

		# --- 🔫 STEAM RIFLE / PLASMA TROOPER ---
		"rifle_na", "gunshot":
			_queue_layer("gunshot", 0.0, 1.00 + pb, vb + 1.2, 0.06)
			return
		"rifle_na3":
			_queue_layer("gunshot", 0.0, 0.92 + pb, vb + 2.2)
			_queue_layer("metal-small3", 0.048, 1.28, vb - 3.5)
			return
		"rifle_q":
			# Punchy 3-round staggered shotgun/fan burst!
			_queue_layer("gunshot", 0.0, 0.86, vb + 2.2, 0.03)
			_queue_layer("gunshot", 0.038, 1.00, vb + 1.5, 0.03)
			_queue_layer("gunshot", 0.076, 1.14, vb + 1.0, 0.03)
			return
		"rifle_e_throw":
			_queue_layer("swish-12", 0.0, 1.08, vb + 1.5)
			_queue_layer("metal-small3", 0.030, 1.22, vb - 3.0)
			return

		# --- 🔮 TIDE STAFF / ARCANE ORB ---
		"staff_na":
			_queue_layer("magic_cast", 0.0, 1.06 + pb, vb + 0.8, 0.07)
			_queue_layer("swish-13", 0.015, 1.24, vb - 4.5)
			return
		"staff_q":
			_queue_layer("spell", 0.0, 1.05, vb + 1.2)
			_queue_layer("swish-9", 0.040, 0.68, vb + 1.5)
			_queue_layer("shade1", 0.080, 1.12, vb - 2.5)
			return
		"staff_e_cast":
			_queue_layer("magic1", 0.0, 1.14, vb + 1.5)
			return

		# --- 🛡 5 DISTINCT CHEST ARMORS ---
		"chest_blood":
			_queue_layer("shade3", 0.0, 0.96, vb + 1.5)
			_queue_layer("bubble2", 0.055, 0.86, vb + 0.5)
			return
		"chest_paladin":
			_queue_layer("chainmail1", 0.0, 0.95, vb + 1.5)
			_queue_layer("metal-ringing", 0.035, 1.08, vb + 1.8)
			return
		"chest_frenzy":
			_queue_layer("magic1", 0.0, 1.22, vb + 1.5)
			_queue_layer("sword-unsheathe4", 0.040, 1.12, vb + 0.5)
			return
		"chest_bastion":
			_queue_layer("chainmail2", 0.0, 0.78, vb + 2.0)
			_queue_layer("wall_slam", 0.035, 0.86, vb + 2.0)
			return
		"chest_heal_zone":
			_queue_layer("cure1", 0.0, 1.00, vb + 2.2, 0.02)
			return

		# --- 👢 BOOTS & 🧪 POTION ---
		"boot_medic":
			_queue_layer("cure2", 0.0, 1.06, vb + 2.0, 0.02)
			_queue_layer("swish-12", 0.020, 1.14, vb - 2.5)
			return
		"boot_anchor":
			_queue_layer("chainmail2", 0.0, 0.74, vb + 1.8)
			_queue_layer("heavy_slam", 0.030, 0.82, vb + 2.0)
			return
		"boot_dash", "dash":
			var d_sw: String = _pick_rr("dash_sw", ["swish-11", "swish-12", "swish-13"])
			_queue_layer(d_sw, 0.0, 1.10, vb + 0.8)
			_queue_layer("cloth", 0.015, 1.15, vb - 2.5)
			return
		"potion_heal":
			_queue_layer("bottle", 0.0, 1.04, vb + 1.0)
			_queue_layer("cure5", 0.085, 1.05, vb + 2.2, 0.02)
			return

		# --- 💥 CORE ACTION EVENTS ---
		"explosion":
			_queue_layer("explosion", 0.0, 0.96, vb + 3.0)
			_queue_layer("wall_slam", 0.055, 0.78, vb + 1.5)
			return
		"lightning":
			_queue_layer("lightning", 0.0, 1.04, vb + 2.8)
			_queue_layer("crit", 0.020, 1.15, vb + 1.0)
			return
		"finisher_hit", "execute_finish":
			_queue_layer("heavy_slam", 0.0, 0.88 + pb * 0.5, vb + 2.2)
			_queue_layer("crit", 0.018, 1.04 + pb, vb + 1.2)
			return
		"armor_break":
			_queue_layer("wall_slam", 0.0, 0.90, vb + 2.5)
			_queue_layer("metal-ringing", 0.025, 1.05, vb + 2.0)
			return
		"shield_hit":
			_queue_layer("metal-small1", 0.0, 1.08 + randf_range(-0.05, 0.06), vb + 0.4)
			_queue_layer("metal-ringing", 0.015, 1.24, vb - 3.0)
			return
		"perfect_dodge":
			_queue_layer("sword-unsheathe", 0.0, 1.18, vb + 2.0)
			_queue_layer("dodge", 0.015, 1.12, vb + 1.0)
			return
		"soul_orb":
			_queue_layer("loot", 0.0, 1.24 + randf_range(-0.04, 0.08), vb - 4.8)
			return
		"kill_burst":
			_queue_layer("forge_ok", 0.0, 1.08, vb + 1.2)
			return

	if eff_id.begins_with("rank_up_"):
		var r_lv: int = int(eff_id.substr(8))
		var r_name: String = "level_up" if r_lv >= 6 else "forge_ok"
		_queue_layer(r_name, 0.0, 0.94 + float(clampi(r_lv - 2, 0, 4)) * 0.07, vb + 1.0, 0.015)
		return

	# 4. Standard Real Audio Sample Lookup
	var st: AudioStream = _load_sfx_stream(eff_id)
	if st == null:
		st = _load_sfx_stream("hit")
	_play_stream_direct(st, 1.0 + pitch_bias + randf_range(-pitch_jitter, pitch_jitter), vol_offset_db)


func set_mech_hum_active(_active: bool) -> void:
	_mech_hum_active = false


func tick_footstep(dt: float, is_moving: bool, in_mech: bool, surface: String = "stone", mech_id: String = "blade_bot") -> void:
	if _is_headless or muted:
		return
	if _step_cd > 0.0:
		_step_cd = maxf(0.0, _step_cd - dt)
	if not is_moving or _step_cd > 0.0:
		return
	_step_flip = not _step_flip
	if in_mech:
		match mech_id:
			"clanker":
				_step_cd = 0.42
				play_sfx("footstep_mech_heavy_a" if _step_flip else "footstep_mech_heavy_b", 0.05)
			_:
				_step_cd = 0.39
				play_sfx("footstep_mech_med_a" if _step_flip else "footstep_mech_med_b", 0.05)
	elif surface == "grass":
		_step_cd = 0.31
		play_sfx("footstep_grass_a" if _step_flip else "footstep_grass_b", 0.08)
	elif surface == "snow":
		_step_cd = 0.33
		play_sfx("footstep_snow_a", 0.08)
	else:
		_step_cd = 0.30
		play_sfx("footstep_stone_a" if _step_flip else "footstep_stone_b", 0.08)


func toggle_mute() -> bool:
	muted = not muted
	if not _is_headless:
		if _ambient_player != null:
			_ambient_player.stream_paused = muted
			_ambient_player.volume_db = -80.0 if muted else ambient_vol_db
		var cur_p: AudioStreamPlayer = _bgm_a if _bgm_active_a else _bgm_b
		if cur_p != null:
			cur_p.stream_paused = muted
			cur_p.volume_db = -80.0 if muted else bgm_vol_db
	return muted


func _process(dt: float) -> void:
	if _is_headless:
		return
	# Staggered non-blocking SFX prewarm (2 samples/frame while player picks build in Lobby!)
	if not _prewarm_queue.is_empty():
		for _pw in range(mini(2, _prewarm_queue.size())):
			var s_pw: String = str(_prewarm_queue.pop_front())
			_load_sfx_stream(s_pw)
	# Tick millisecond-staggered Layered Sound Design queue!
	for li in range(_delayed_layers.size() - 1, -1, -1):
		var lay: Dictionary = _delayed_layers[li]
		lay["delay"] = float(lay["delay"]) - dt
		if float(lay["delay"]) <= 0.0:
			_play_stream_direct(_load_sfx_stream(str(lay["sample"])), float(lay["pitch"]), float(lay["vol"]))
			_delayed_layers.remove_at(li)

	var ad_rate: float = 3.0 if _combo_adrenaline_target > _combo_adrenaline_cur else 1.2
	_combo_adrenaline_cur = lerpf(_combo_adrenaline_cur, _combo_adrenaline_target, minf(1.0, dt * ad_rate))
	var cur_p: AudioStreamPlayer = _bgm_a if _bgm_active_a else _bgm_b
	var old_p: AudioStreamPlayer = _bgm_b if _bgm_active_a else _bgm_a
	var ad_db: float = _combo_adrenaline_cur * 2.5
	var ad_pitch: float = 1.0 + _combo_adrenaline_cur * 0.06
	if _fade_t < 1.0:
		_fade_t = minf(1.0, _fade_t + dt * 0.85)
		if cur_p != null:
			cur_p.volume_db = -80.0 if muted else lerpf(-34.0, bgm_vol_db + ad_db, _fade_t)
			cur_p.pitch_scale = ad_pitch
		if old_p != null and old_p.playing:
			old_p.volume_db = lerpf(bgm_vol_db, -45.0, _fade_t)
			if _fade_t >= 1.0:
				old_p.stop()
	elif cur_p != null and cur_p.playing and not muted:
		cur_p.volume_db = bgm_vol_db + ad_db
		cur_p.pitch_scale = ad_pitch
