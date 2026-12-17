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
var sfx_vol_db: float = -7.7 # Matches set_sfx_volume_01(0.85) — prevents +5.2 dB ear-blast in Open World!
var bgm_user_vol: float = 0.75 # 0.0..1.0 user slider
var sfx_user_vol: float = 0.85 # 0.0..1.0 user slider
var _prewarm_queue: Array[String] = []
var _proc_prewarmed: bool = false
var _hero_voice_count: int = 6
var _hero_sfx_cursor: int = 0
var _world_sfx_cursor: int = 0
var _frame_hero_sfx_n: int = 0
var _frame_world_sfx_n: int = 0
var _cur_sfx_hero_prio: bool = true
var _last_sfx_frame: int = -1
var _last_any_world_sfx_ms: int = -9999

var _is_headless: bool = false
var _is_mobile_web: bool = false
static var _stream_cache: Dictionary = {} # Static across World <-> PvP switches for short SFX only!
var _bgm_stream_cache: Dictionary = {} # Instance-local for large looped BGM tracks (freed on scene exit -> saves ~16-20MB RAM on 2GB phones!)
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
static var _audio_path_cache: Dictionary = {} # Static across scene switches (zero 600-path FS re-probe!)
var _sfx_last_ms: Dictionary = {} # eff_id -> last play tick ms (55ms rate-limit prevents Safari WebAudio storm!)
var _step_cd: float = 0.0
var _step_flip: bool = false
var _ping1_wav: AudioStreamWAV = null
var _ping2_wav: AudioStreamWAV = null
var _punch_hit_wav: AudioStreamWAV = null
var _punch_crit_wav: AudioStreamWAV = null
var _punch_gun_wav: AudioStreamWAV = null
var _heal_chime_wav: AudioStreamWAV = null
var _heal_chime_step: int = 0
var _heal_chime_last_ms: int = -9999
var _has_custom_battle_bgm: bool = false


func _ready() -> void:
	_is_headless = (DisplayServer.get_name() == "headless")
	var is_native_mob: bool = OS.has_feature("ios") or OS.has_feature("android")
	if OS.has_feature("web"):
		_is_mobile_web = bool(JavaScriptBridge.eval("Boolean(window.__icIsMob)", true))
	var is_mob_audio: bool = _is_mobile_web or is_native_mob
	_has_custom_battle_bgm = (not OS.has_feature("web")) and (_find_audio_file("res://assets/audio/custom_bgm/battle") != "")
	if _is_headless:
		return
	# Master Bus AudioEffectCompressor + AudioEffectLimiter (prevents ear-splitting clipping in 20v20+ wars on PC & Native Mobile!)
	if not _is_mobile_web:
		var master_idx: int = AudioServer.get_bus_index("Master")
		if master_idx >= 0:
			var has_comp: bool = false
			var has_lim: bool = false
			for ei in range(AudioServer.get_bus_effect_count(master_idx)):
				var eff_b := AudioServer.get_bus_effect(master_idx, ei)
				if eff_b is AudioEffectCompressor:
					has_comp = true
				elif eff_b is AudioEffectLimiter:
					has_lim = true
			if not has_comp:
				var comp := AudioEffectCompressor.new()
				comp.threshold = -14.0
				comp.ratio = 3.5
				comp.attack_us = 250.0
				comp.release_ms = 140.0
				AudioServer.add_bus_effect(master_idx, comp)
			if not has_lim:
				var lim := AudioEffectLimiter.new()
				lim.ceiling_db = -1.5
				lim.threshold_db = -4.5
				lim.soft_clip_db = 2.0
				AudioServer.add_bus_effect(master_idx, lim)
	_bgm_a = AudioStreamPlayer.new()
	_bgm_b = AudioStreamPlayer.new()
	add_child(_bgm_a)
	add_child(_bgm_b)

	# Skip 24/7 procedural wind/fire noise loop on Mobile (Native iOS/Android & Web) or when caller disables ambient synth!
	if not is_mob_audio and not bool(get_meta("skip_ambient_synth", false)):
		_ambient_player = AudioStreamPlayer.new()
		_ambient_player.stream = _build_procedural_wind_fire_ambient()
		_ambient_player.volume_db = ambient_vol_db
		add_child(_ambient_player)
		_ambient_player.play()

	var voice_cnt: int = 8 if is_mob_audio else 20
	_hero_voice_count = 3 if is_mob_audio else 6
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
	if looped:
		if _bgm_stream_cache.has(key):
			return _bgm_stream_cache[key] as AudioStream
	elif _stream_cache.has(key):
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
		if looped:
			_bgm_stream_cache[key] = st
		else:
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


func play_sfx_spatial(sfx_id: String, dist_m: float, max_dist_m: float = 14.0, base_offset_db: float = -6.5) -> void:
	## Spatial attenuated SFX for remote players & PvP bots (strict distance cull + global anti-pileup window!)
	if _is_headless or muted or sfx_user_vol <= 0.01 or dist_m > max_dist_m:
		return
	var now_ms: int = Time.get_ticks_msec()
	var min_gap: int = 110 if _is_mobile_web else 75
	if now_ms - _last_any_world_sfx_ms < min_gap:
		return
	_last_any_world_sfx_ms = now_ms
	var frac: float = clampf(dist_m / maxf(1.0, max_dist_m), 0.0, 1.0)
	var atten_db: float = lerpf(base_offset_db, base_offset_db - 14.0, frac * frac)
	play_sfx(sfx_id, 0.06, atten_db, 0.0, false)


func prewarm_core_web_sfx() -> void:
	## Queues core + remapped Mech [R] + ALL combat custom_sfx & procedural impact WAVs (ZERO first-hit/transform hitch!)
	if _is_headless:
		return
	_prewarm_queue = [
		"__proc_hit", "__proc_crit", "__proc_gun", "__proc_ping1", "__proc_ping2", "__proc_heal",
		"chest_bastion", "staff_q", "explosion", "equip", "ui_click", "level_up",
		"sword_q", "sword_e", "hammer_q", "hammer_e", "scythe_q_throw", "scythe_q_pull", "scythe_e",
		"rifle_q", "rifle_e_throw", "staff_e_cast", "chest_blood", "chest_paladin", "chest_frenzy",
		"boot_dash", "boot_anchor", "execute_finish", "armor_break", "perfect_dodge", "boss_roar", "loot", "magic_cast",
		"swish-1", "swish-2", "swish-3", "swish-7", "swish-9",
		"sword-unsheathe", "swing", "heavy_slam", "wall_slam",
		"metal-small1", "chainmail1", "spell", "magic1", "shade2", "cure1", "bottle",
		"hit", "crit", "dodge", "heal", "fanfare_win", "gunshot", "slash",
	]


func drain_prewarm_step(max_items: int = 3) -> bool:
	if _is_headless or _prewarm_queue.is_empty():
		_prewarm_queue.clear()
		return true
	var n: int = mini(max_items, _prewarm_queue.size())
	for _i in range(n):
		var s_nm: String = str(_prewarm_queue.pop_front())
		if s_nm == "__proc_hit":
			_get_punch_impact_wav("hit")
		elif s_nm == "__proc_crit":
			_get_punch_impact_wav("crit")
		elif s_nm == "__proc_gun":
			_get_punch_impact_wav("gun")
		elif s_nm == "__proc_ping1":
			_get_charge_ping_wav(1)
		elif s_nm == "__proc_ping2":
			_get_charge_ping_wav(2)
		elif s_nm == "__proc_heal":
			_get_heal_harp_chime_wav()
		elif not s_nm.is_empty():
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
	var hp_now: bool = _cur_sfx_hero_prio
	if delay_sec <= 0.002:
		_play_stream_direct(_load_sfx_stream(sample_name), p_eff, vol_db, hp_now)
	else:
		if _delayed_layers.size() < 32:
			_delayed_layers.append({
				"sample": sample_name, "delay": delay_sec,
				"pitch": p_eff, "vol": vol_db, "hero_prio": hp_now,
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


func _get_punch_impact_wav(kind: String) -> AudioStreamWAV:
	## Heavy, Meaty Action-RPG Impact Thump ("ปัก! / ตุ้บ! / ฉับ!") — replaces thin hollow pok-pok audio in BOTH PvE & PvP!
	if kind == "hit" and _punch_hit_wav != null:
		return _punch_hit_wav
	if kind == "crit" and _punch_crit_wav != null:
		return _punch_crit_wav
	if kind == "gun" and _punch_gun_wav != null:
		return _punch_gun_wav
	var rate: int = 22050
	var dur: float = 0.24 if kind == "crit" else (0.16 if kind == "hit" else 0.15)
	var samples: int = int(float(rate) * dur)
	var bytes := PackedByteArray()
	bytes.resize(samples * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4091 if kind == "hit" else (7723 if kind == "crit" else 9187)
	var lp_n: float = 0.0
	var ph_sub: float = 0.0
	var ph_mid: float = 0.0
	var ph_sub2: float = 0.0
	for i in range(samples):
		var t: float = float(i) / float(rate)
		var atk: float = clampf(t / 0.0022, 0.0, 1.0)
		var raw_n: float = rng.randf_range(-1.0, 1.0)
		lp_n = lp_n * 0.42 + raw_n * 0.58
		var s: float = 0.0
		if kind == "hit":
			# Fat chest-punch sub drop (185Hz -> 44Hz) + tight meaty crack transient (14ms)!
			var f_sub: float = 44.0 + 141.0 * exp(-t * 46.0)
			var f_mid: float = 115.0 + 295.0 * exp(-t * 62.0)
			ph_sub += TAU * f_sub / float(rate)
			ph_mid += TAU * f_mid / float(rate)
			var body: float = sin(ph_sub) * 0.72 * exp(-t * 20.0) + sin(ph_mid) * 0.36 * exp(-t * 34.0)
			var crack: float = lp_n * 0.74 * exp(-t * 95.0) + raw_n * 0.34 * exp(-t * 175.0)
			s = (body + crack) * atk
		elif kind == "crit":
			# Visceral double-body slam (215Hz -> 36Hz + 26ms sub-rebound) + sharp metallic steel bite!
			var f_sub: float = 36.0 + 179.0 * exp(-t * 38.0)
			var f_mid: float = 130.0 + 360.0 * exp(-t * 52.0)
			ph_sub += TAU * f_sub / float(rate)
			ph_mid += TAU * f_mid / float(rate)
			var t2: float = maxf(0.0, t - 0.026)
			var f_sub2: float = 40.0 + 110.0 * exp(-t2 * 40.0)
			if t >= 0.026:
				ph_sub2 += TAU * f_sub2 / float(rate)
			var body1: float = sin(ph_sub) * 0.78 * exp(-t * 15.0) + sin(ph_mid) * 0.40 * exp(-t * 28.0)
			var body2: float = (sin(ph_sub2) * 0.46 * exp(-t2 * 22.0)) if t >= 0.026 else 0.0
			var crack: float = lp_n * 0.80 * exp(-t * 82.0) + raw_n * 0.44 * exp(-t * 150.0)
			var steel: float = (sin(TAU * 1420.0 * t) * 0.20 + sin(TAU * 2180.0 * t) * 0.14) * exp(-t * 26.0)
			s = (body1 + body2 + crack + steel) * atk
		else:
			# Tight heavy sniper/rifle punch kick (165Hz -> 42Hz) + crisp gunpowder crack!
			var f_sub: float = 42.0 + 123.0 * exp(-t * 52.0)
			ph_sub += TAU * f_sub / float(rate)
			var kick: float = sin(ph_sub) * 0.68 * exp(-t * 24.0)
			var snap: float = raw_n * 0.72 * exp(-t * 78.0) + lp_n * 0.56 * exp(-t * 42.0)
			s = (kick + snap) * atk
		# Warm soft-clip saturation for punchy "ปัก!" loudness without harsh digital clipping
		var sat: float = tanh(s * 1.65) * 0.94
		var s16: int = clampi(int(clampf(sat, -0.98, 0.98) * 32767.0), -32767, 32767)
		bytes[i * 2] = s16 & 0xFF
		bytes[i * 2 + 1] = (s16 >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
	wav.data = bytes
	if kind == "hit":
		_punch_hit_wav = wav
	elif kind == "crit":
		_punch_crit_wav = wav
	else:
		_punch_gun_wav = wav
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
	next_p.play()
	next_p.stream_paused = muted # Godot 4 resets stream_paused on play(), so apply AFTER play()!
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


func _next_heal_chime_pitch() -> float:
	## Ascending pentatonic chime scale (C5 -> D5 -> E5 -> G5 -> A5 -> C6) on consecutive heal ticks within 2.6s!
	const SCALE: Array[float] = [1.000, 1.122, 1.260, 1.498, 1.600]
	var now_ms: int = Time.get_ticks_msec()
	if now_ms - _heal_chime_last_ms > 2600:
		_heal_chime_step = 0
	else:
		_heal_chime_step = mini(_heal_chime_step + 1, SCALE.size() - 1)
	_heal_chime_last_ms = now_ms
	return SCALE[_heal_chime_step] + randf_range(-0.012, 0.012)


func _get_heal_harp_chime_wav() -> AudioStreamWAV:
	## Synthesizes a silky warm crystalline harp-bell + harmonic shimmer (523Hz C5 + 659Hz E5 + 1046Hz C6 arpeggio bloom!)
	if _heal_chime_wav != null:
		return _heal_chime_wav
	var rate: int = 22050
	var dur: float = 0.44
	var samples: int = int(float(rate) * dur)
	var data := PackedByteArray()
	data.resize(samples * 2)
	for i in range(samples):
		var t: float = float(i) / float(rate)
		var env1: float = minf(1.0, t / 0.012) * exp(-t * 6.8)
		var t2: float = maxf(0.0, t - 0.042)
		var env2: float = (minf(1.0, t2 / 0.010) * exp(-t2 * 7.4)) if t >= 0.042 else 0.0
		var t3: float = maxf(0.0, t - 0.082)
		var env3: float = (minf(1.0, t3 / 0.010) * exp(-t3 * 8.2)) if t >= 0.082 else 0.0
		var s: float = (
			sin(TAU * 523.25 * t) * 0.42 * env1
			+ sin(TAU * 1046.5 * t) * 0.16 * env1 * exp(-t * 4.0)
			+ sin(TAU * 659.25 * t2) * 0.34 * env2
			+ sin(TAU * 783.99 * t3) * 0.30 * env3
			+ sin(TAU * 1567.98 * t3) * 0.14 * env3
		)
		var iv: int = clampi(int(round(s * 24500.0)), -32767, 32767)
		data[i * 2] = iv & 0xFF
		data[i * 2 + 1] = (iv >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = data
	_heal_chime_wav = wav
	return wav


func _count_active_sfx_voices() -> int:
	var c: int = 0
	for sp in _sfx_pool:
		if sp.playing:
			c += 1
	return c


func _play_stream_direct(st: AudioStream, pitch_scale_v: float, vol_offset_db: float, hero_priority: Variant = null) -> void:
	if st == null or _is_headless or muted or sfx_user_vol <= 0.01 or _sfx_pool.is_empty():
		return
	var eff_hero_prio: bool = bool(hero_priority) if (hero_priority is bool) else _cur_sfx_hero_prio
	var active_v: int = _count_active_sfx_voices()
	var max_active: int = 5 if _is_mobile_web else 10
	if not eff_hero_prio and active_v >= max_active:
		return
	var pool_n: int = _sfx_pool.size()
	var hc: int = clampi(_hero_voice_count, 1, pool_n)
	var p: AudioStreamPlayer
	if eff_hero_prio or hc >= pool_n:
		p = _sfx_pool[_hero_sfx_cursor % hc]
		_hero_sfx_cursor = (_hero_sfx_cursor + 1) % hc
	else:
		var world_n: int = maxi(1, pool_n - hc)
		p = _sfx_pool[hc + (_world_sfx_cursor % world_n)]
		_world_sfx_cursor = (_world_sfx_cursor + 1) % world_n
	p.stream = st
	# Dynamic polyphony gain ducking (-1.6 dB per active voice over 3) prevents Master bus clipping in 20v20 wars!
	var poly_duck_db: float = -1.6 * float(maxi(0, active_v - 3))
	p.volume_db = clampf(sfx_vol_db + clampf(vol_offset_db, -20.0, 1.0) + poly_duck_db, -44.0, -4.5)
	p.pitch_scale = clampf(pitch_scale_v, 0.58, 1.60)
	p.play()


func play_sfx_with_combo(sfx_id: String, combo_hits: int = 0) -> void:
	var pitch_add: float = 0.0
	if sfx_id in ["hit", "crit", "slash", "gunshot", "magic_cast", "sword_na", "sword_na3", "hammer_na", "scythe_na", "rifle_na", "rifle_na3", "staff_na", "finisher_hit"]:
		pitch_add = clampf(float(maxi(0, combo_hits - 1)) * 0.0055, 0.0, 0.13)
	play_sfx(sfx_id, 0.045, 0.0, pitch_add, true)


func play_sfx(sfx_id: String, pitch_jitter: float = 0.05, vol_offset_db: float = 0.0, pitch_bias: float = 0.0, hero_priority: bool = true) -> void:
	if _is_headless or muted or _sfx_pool.is_empty():
		return
	if sfx_id == "crit_layer":
		return
	# Per-frame voice budget: max 3 Hero triggers & max 2 world/bot triggers per single frame!
	var cur_f: int = Engine.get_process_frames()
	if cur_f != _last_sfx_frame:
		_last_sfx_frame = cur_f
		_frame_hero_sfx_n = 0
		_frame_world_sfx_n = 0
	var is_spatial_quiet: bool = (not hero_priority) or (vol_offset_db < -5.5)
	_cur_sfx_hero_prio = not is_spatial_quiet
	if is_spatial_quiet:
		if _frame_world_sfx_n >= 2:
			return
		_frame_world_sfx_n += 1
	else:
		if _frame_hero_sfx_n >= 3:
			return
		_frame_hero_sfx_n += 1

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
		"dash": eff_id = "boot_dash"
		"chest_lifesteal": eff_id = "chest_blood"
		"chest_fortress": eff_id = "chest_paladin"

	# Per-SFX rate-limit: prevents 12-mob/20v20 AoE hits from flooding voices!
	var now_ms: int = Time.get_ticks_msec()
	var prev_ms: int = int(_sfx_last_ms.get(eff_id, -9999))
	var min_cd_ms: int = (120 if _is_mobile_web else 85) if is_spatial_quiet else (100 if _is_mobile_web else (65 if OS.has_feature("web") else 45))
	if now_ms - prev_ms < min_cd_ms:
		return
	_sfx_last_ms[eff_id] = now_ms

	# 1. Charge Pings (normalized balanced gain)
	if eff_id == "charge_ping_1" or eff_id == "charge_ping_2":
		var custom_p: AudioStream = _load_sfx_stream(eff_id)
		var st_p: AudioStream = custom_p if custom_p != null else _get_charge_ping_wav(1 if eff_id == "charge_ping_1" else 2)
		_play_stream_direct(st_p, 1.0 + randf_range(-0.015, 0.015), clampf(vol_offset_db + (0.0 if eff_id == "charge_ping_1" else 1.0), -22.0, 1.5), not is_spatial_quiet)
		return

	# 2. Dedicated User Drop-In Override in `custom_sfx/<eff_id>.(mp3|wav|ogg)` ALWAYS wins!
	var direct_custom: String = _find_audio_file("res://assets/audio/custom_sfx/" + eff_id)
	if not direct_custom.is_empty():
		var st_c: AudioStream = _load_audio_file(direct_custom, false)
		if st_c != null:
			_play_stream_direct(st_c, 1.0 + pitch_bias + randf_range(-pitch_jitter, pitch_jitter), vol_offset_db, not is_spatial_quiet)
			return

	# 3. === LAYERED SOUND DESIGN RECIPES (All 5 Weapons x 3 Moves + 5 Armors + 5 Boots + Punchy Impacts!) ===
	var pb: float = pitch_bias
	var vb: float = vol_offset_db
	match eff_id:
		# --- MEATY HIT & CRIT IMPACTS ---
		"hit":
			_play_stream_direct(_get_punch_impact_wav("hit"), 0.98 + pb + randf_range(-0.07, 0.07), vb + 1.0, not is_spatial_quiet)
			if not is_spatial_quiet:
				_queue_layer("heavy_slam", 0.0, 1.24 + pb * 0.5, vb - 6.0, 0.06)
			return
		"crit":
			_play_stream_direct(_get_punch_impact_wav("crit"), 0.98 + pb + randf_range(-0.05, 0.05), vb + 1.5, not is_spatial_quiet)
			if not is_spatial_quiet:
				_queue_layer("heavy_slam", 0.0, 1.02 + pb * 0.5, vb - 2.5, 0.05)
				_queue_layer("metal-small1", 0.014, 1.18 + pb, vb - 4.0, 0.05)
			return

		# --- ⚔ CUTLASS / BLADE BOT ---
		"sword_na", "slash":
			var sw_s: String = _pick_rr("sword_na", ["swish-1", "swish-2", "swish-3"])
			_queue_layer(sw_s, 0.0, 1.02 + pb, vb + 1.0)
			_play_stream_direct(_get_punch_impact_wav("hit"), 1.10 + pb + randf_range(-0.06, 0.06), vb - 1.2)
			return
		"sword_na3":
			_queue_layer("swish-7", 0.0, 0.98 + pb, vb + 1.8)
			_play_stream_direct(_get_punch_impact_wav("crit"), 1.04 + pb, vb + 1.2)
			_queue_layer("sword-unsheathe2", 0.022, 1.12 + pb, vb - 1.5)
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
			_queue_layer(h_sw, 0.0, 0.78 + pb * 0.5, vb + 1.2)
			_play_stream_direct(_get_punch_impact_wav("hit"), 0.80 + pb * 0.4 + randf_range(-0.05, 0.05), vb + 2.4)
			_queue_layer("heavy_slam", 0.025, 0.88 + pb * 0.5, vb + 1.6)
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
			_queue_layer(sc_sw, 0.0, 0.96 + pb, vb + 1.0)
			_play_stream_direct(_get_punch_impact_wav("hit"), 0.96 + pb + randf_range(-0.06, 0.06), vb + 0.6)
			_queue_layer("metal-small2", 0.022, 1.20 + pb, vb - 3.2)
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
			_play_stream_direct(_get_punch_impact_wav("gun"), 0.98 + pb + randf_range(-0.05, 0.05), vb + 2.4)
			_queue_layer("gunshot", 0.0, 0.94 + pb, vb + 0.4, 0.05)
			return
		"rifle_na3":
			_play_stream_direct(_get_punch_impact_wav("crit"), 0.92 + pb, vb + 2.6)
			_queue_layer("gunshot", 0.0, 0.86 + pb, vb + 1.4)
			_queue_layer("metal-small3", 0.044, 1.24, vb - 3.0)
			return
		"rifle_q":
			# Thunderous Sniper Railgun Piercing Crack ("ปัก!! เปี๊ยะ!")
			_play_stream_direct(_get_punch_impact_wav("crit"), 0.94, vb + 3.2)
			_queue_layer("gunshot", 0.0, 0.80, vb + 2.2, 0.02)
			_queue_layer("metal-ringing", 0.018, 1.26, vb - 2.4, 0.02)
			return
		"rifle_e_throw":
			_queue_layer("swish-12", 0.0, 1.08, vb + 1.5)
			_queue_layer("metal-small3", 0.030, 1.22, vb - 3.0)
			return

		# --- 🔮 TIDE STAFF / ARCANE ORB ---
		"staff_na":
			_play_stream_direct(_get_punch_impact_wav("hit"), 1.18 + pb + randf_range(-0.06, 0.06), vb - 0.8)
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
		"chest_blood", "chest_lifesteal":
			_queue_layer("shade3", 0.0, 0.96, vb + 1.5)
			_queue_layer("bubble2", 0.055, 0.86, vb + 0.5)
			return
		"chest_paladin", "chest_fortress":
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
		"heal":
			var h_pitch: float = _next_heal_chime_pitch()
			_play_stream_direct(_get_heal_harp_chime_wav(), h_pitch, vb + 2.2)
			_queue_layer("cure1", 0.0, clampf(0.94 + (h_pitch - 1.0) * 0.45, 0.90, 1.38), vb + 0.5, 0.02)
			return
		"chest_heal_zone":
			var hz_pitch: float = _next_heal_chime_pitch()
			_play_stream_direct(_get_heal_harp_chime_wav(), hz_pitch, vb + 2.4)
			_queue_layer("cure1", 0.0, clampf(0.96 + (hz_pitch - 1.0) * 0.45, 0.92, 1.38), vb + 1.8, 0.02)
			return

		# --- 👢 BOOTS & 🧪 POTION ---
		"boot_medic":
			var bm_pitch: float = _next_heal_chime_pitch()
			_play_stream_direct(_get_heal_harp_chime_wav(), bm_pitch, vb + 2.2)
			_queue_layer("cure2", 0.0, clampf(1.02 + (bm_pitch - 1.0) * 0.35, 0.96, 1.40), vb + 1.6, 0.02)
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
			var pot_pitch: float = _next_heal_chime_pitch()
			_queue_layer("bottle", 0.0, 1.04, vb + 1.0)
			_play_stream_direct(_get_heal_harp_chime_wav(), pot_pitch, vb + 2.4)
			_queue_layer("cure5", 0.085, clampf(1.02 + (pot_pitch - 1.0) * 0.35, 0.96, 1.38), vb + 1.8, 0.02)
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
		"finisher_hit":
			_queue_layer("heavy_slam", 0.0, 0.88 + pb * 0.5, vb + 2.2)
			_queue_layer("crit", 0.018, 1.04 + pb, vb + 1.2)
			return
		"execute_finish":
			# Visceral 2-layer Kill Execution: Punchy sub-bass boom + crystalline soul-shatter chime!
			_play_stream_direct(_get_punch_impact_wav("crit"), 0.78 + randf_range(-0.04, 0.04), vb + 3.2)
			_queue_layer("heavy_slam", 0.0, 0.82 + pb * 0.4, vb + 2.0)
			_queue_layer("metal-ringing", 0.028, 1.38 + pb, vb - 1.2)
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
			_ambient_player.volume_db = -80.0 if (muted or bgm_user_vol <= 0.01) else ambient_vol_db
		for bp in [_bgm_a, _bgm_b]:
			if bp != null:
				bp.stream_paused = muted
				if muted or bgm_user_vol <= 0.01:
					bp.volume_db = -80.0
		var cur_p: AudioStreamPlayer = _bgm_a if _bgm_active_a else _bgm_b
		if cur_p != null and not muted and bgm_user_vol > 0.01:
			cur_p.volume_db = bgm_vol_db
	return muted


func _process(dt: float) -> void:
	if _is_headless:
		return
	# Staggered non-blocking SFX + Procedural WAV prewarm (2 samples/frame while player picks build in Lobby!)
	if not _prewarm_queue.is_empty():
		drain_prewarm_step(2)
	# Tick millisecond-staggered Layered Sound Design queue!
	for li in range(_delayed_layers.size() - 1, -1, -1):
		var lay: Dictionary = _delayed_layers[li]
		lay["delay"] = float(lay["delay"]) - dt
		if float(lay["delay"]) <= 0.0:
			_play_stream_direct(_load_sfx_stream(str(lay["sample"])), float(lay["pitch"]), float(lay["vol"]), bool(lay.get("hero_prio", true)))
			_delayed_layers.remove_at(li)

	var ad_rate: float = 3.0 if _combo_adrenaline_target > _combo_adrenaline_cur else 1.2
	_combo_adrenaline_cur = lerpf(_combo_adrenaline_cur, _combo_adrenaline_target, minf(1.0, dt * ad_rate))
	var cur_p: AudioStreamPlayer = _bgm_a if _bgm_active_a else _bgm_b
	var old_p: AudioStreamPlayer = _bgm_b if _bgm_active_a else _bgm_a
	var bgm_silent: bool = muted or (bgm_user_vol <= 0.01)
	var ad_db: float = _combo_adrenaline_cur * 2.5
	var ad_pitch: float = 1.0 + _combo_adrenaline_cur * 0.06
	if _fade_t < 1.0:
		_fade_t = minf(1.0, _fade_t + dt * 0.85)
		if cur_p != null:
			cur_p.volume_db = -80.0 if bgm_silent else lerpf(-34.0, bgm_vol_db + ad_db, _fade_t)
			cur_p.pitch_scale = ad_pitch
		if old_p != null and old_p.playing:
			old_p.volume_db = -80.0 if bgm_silent else lerpf(bgm_vol_db, -45.0, _fade_t)
			if _fade_t >= 1.0:
				old_p.stop()
	elif cur_p != null and cur_p.playing:
		var want_db: float = -80.0 if bgm_silent else (bgm_vol_db + ad_db)
		if absf(cur_p.volume_db - want_db) > 0.02:
			cur_p.volume_db = want_db
		if absf(cur_p.pitch_scale - ad_pitch) > 0.002:
			cur_p.pitch_scale = ad_pitch
