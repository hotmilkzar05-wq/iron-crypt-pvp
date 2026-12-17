extends SceneTree
## IRON CRYPT — Dedicated WebSocket Room Server (`Godot --headless --script res://scripts/net/dedicated_room_server.gd`)
## - Listens on `ws://127.0.0.1:8090` (or `IRON_CRYPT_WS_PORT`), proxied via `/ws` on the same HTTPS URL.
## - Supports BOTH Hub Co-op AND Equalized Lv.20 / +0 Gear 20 vs 20 Single-Flag GvG + Bot-vs-Bot Spectator Mode!
## - 100% Equal Human Rules: Every Bot computes real HP/DMG/Armor/Crit/Range/Speed from EquipmentRegistry (Lv.20, Tier 1 +0),
##   uses real Armor mitigation, 3 Automatic Hat Passives, and identical 0%-start Human Mech [R] charge rules!

const EquipReg := preload("res://scripts/data/equipment_registry.gd")
const MechReg := preload("res://scripts/data/mech_registry.gd")
const ArenaMap := preload("res://scripts/view_3d/gvg_arena_builder.gd")
const SpatialGrid := preload("res://scripts/sim/spatial_grid_2d.gd")
const BinCodec := preload("res://scripts/net/net_binary_codec.gd")

const PORT: int = 8090
const MAX_PER_TEAM: int = 20

# 10/10 Mountain-Forest Ancient Valley Arena ("หุบเขาป่าโบราณ" — 1:1 synced with GvgArenaBuilder!)
const FLAG_POS := Vector2(52.0, 52.0)
const FLAG_RADIUS: float = 6.0
const BLUE_BASE := Vector2(30.8, 52.0)
const RED_BASE := Vector2(73.2, 52.0)
const BASE_SAFE_R: float = 4.5
const ARENA_MIN := Vector2(26.8, 37.4)
const ARENA_MAX := Vector2(77.2, 66.6)

# Equalized Competitive PvP/GvG Constants (Unified x0.35 Scale: Lv.1, ALL RO Stats = 1, Tier 1 +0 Gear -> 100% Fair for ALL Humans & Test Bots!)
const PVP_LEVEL: int = 1
const PVP_LV_HP: int = 0
const PVP_LV_ATK: float = 0.0
const GVG_HP_MULT: float = 1.00
const PVP_DMG_SCALE: float = 0.80

# Fair Equal Human Mech [R] Rules (0% start, ~2.5 transforms/3m match, 12s + 2.5s kill-extend clutch ultimate!)
const MECH_DUR_SEC: float = 12.0
const MECH_SHIELD_PCT: float = 0.22
const MECH_DMG_MULT: float = 1.15
const MECH_SPD_MULT: float = 1.10
const PVP_MOVE_SPD_MULT: float = 1.00 # MUST match pvp_3d_arena_main.gd -> bots walk exactly as fast as human players (main game PvP parity)
const MECH_GAIN_NA: float = 2.30
const MECH_GAIN_SKILL: float = 3.80
const MECH_GAIN_HEAL: float = 3.30
const MECH_GAIN_TAKEN: float = 1.20
const MAX_BOT_MECHS_PER_TEAM: int = 2
const SERVER_AOI_UNIT_R: float = 25.5
const SERVER_AOI_UNIT_R2: float = 25.5 * 25.5
const SERVER_AOI_EVENT_R: float = 24.5
const SERVER_AOI_EVENT_R2: float = 24.5 * 24.5

const WIN_SCORE: float = 150.0
const MATCH_DURATION: float = 180.0
const RESTART_DELAY: float = 8.0
const BOT_RESPAWN_SEC: float = 4.0

# 5 Balanced Roles — ALL stats & signature Mech IDs pulled directly from EquipmentRegistry & MechRegistry!
const ROLE_TEMPLATES: Array[Dictionary] = [
	{"role": "tank",     "w": "brass_hammer", "mid": "clanker",        "col": "ffaa2e"},
	{"role": "assassin", "w": "cutlass",      "mid": "blade_bot",      "col": "ff5442"},
	{"role": "hook",     "w": "harpoon",      "mid": "shotgun_bot",    "col": "b066ff"},
	{"role": "marksman", "w": "steam_rifle",  "mid": "plasma_trooper", "col": "4cd8ff"},
	{"role": "healer",   "w": "tide_staff",   "mid": "arcane_orb",     "col": "4cf088"},
]

const BLUE_NAMES: Array[String] = [
	"กัปตันฟ้า", "อัศวินวายุ", "ดาบแสงเหนือ", "แม่นปืนอ่าวทอง", "นักบวชมรกต",
	"ค้อนพิทักษ์", "เงาสายลม", "โซ่เหล็กกล้า", "สไนเปอร์ไอน้ำ", "หมอพฤกษา",
	"ขุนพลคราม", "พยัคฆ์ฟ้า", "เกราะศิลา", "กระสุนรูน", "วารีพิสุทธิ์",
	"ผู้กล้าสมุทร", "มีดสายฟ้า", "สมอเหล็ก", "ตาเหยี่ยว", "พรแห่งพงไพร"
]
const RED_NAMES: Array[String] = [
	"จอมทัพเพลิง", "ดาบโลหิต", "นักล่าเงา", "ปืนใหญ่แดง", "จอมเวทจันทรา",
	"ค้อนอัคคี", "เขี้ยวรัตติกาล", "โซ่ทมิฬ", "มือสังหารรูน", "หมอโลหิต",
	"ราชสีห์แดง", "อสูรวายุ", "เกราะทมิฬ", "ลูกซองไอน้ำ", "เมจเพลิง",
	"ขุนศึกเหล็ก", "คมดาบมืด", "ผู้พิชิตธง", "แม่นปืนแดง", "ผู้ร่ายคำสาป"
]

var _peer: WebSocketMultiplayerPeer = null
var _players: Dictionary = {} # human peer_id (>0) -> state dict
var _player_teams: Dictionary = {} # peer_id -> "blue" | "red"
var _player_spec: Dictionary = {} # peer_id -> bool (Bot vs Bot Spectator!)
var _player_lobby: Dictionary = {} # peer_id -> bool (true while picking build in Lobby -> no AFK body on field!)
var _player_dev: Dictionary = {} # peer_id -> "pc" | "mobile"
var _player_last_pkt_ms: Dictionary = {} # peer_id -> last packet ticks_msec (2.2s Tab-Out / Mobile Suspend AFK shield!)
var _player_afk_warped: Dictionary = {} # peer_id -> bool (prevents repeated base-warp packets while tab stays backgrounded)
var _peer_hit_rl: Dictionary = {} # peer_id -> {"ms": int, "cnt": int} anti-spam rate limiter
var _peer_vfx_rl: Dictionary = {} # peer_id -> {"ms": int, "cnt": int}
var _peer_sfx_rl: Dictionary = {} # peer_id -> {"ms": int, "cnt": int}
var _peer_ping_rl: Dictionary = {} # peer_id -> {"ms": int, "cnt": int}
var _peer_death_ms: Dictionary = {} # peer_id -> last valid report_death ticks_msec
var _peer_heal_ms: Dictionary = {} # peer_id -> last valid heal_ally ticks_msec
var _peer_aura_ms: Dictionary = {} # peer_id -> last valid party_aura ticks_msec
var _peer_cfg_ms: Dictionary = {} # peer_id -> last gvg_cfg ticks_msec
var _peer_mob_rl: Dictionary = {} # peer_id -> {"ms": int, "cnt": int} mob_dmg rate limiter
var _peer_ifm_state: Dictionary = {} # peer_id -> {"win_end_ms": int, "cd_until_ms": int}
var _peer_spawn_grace_until_ms: Dictionary = {} # peer_id -> spawn/warp protection expiry ticks_msec
var _kill_streaks: Dictionary = {} # unit_id -> int active kill streak
var _bots: Dictionary = {} # bot_id (-101..-220) -> full sim dict
var _test_capture_packets: bool = false
var _test_outbox: Array[Dictionary] = []

var _pvp_enabled: bool = true
var _gvg_active: bool = true
var _gvg_bot_size: int = 10 # Continuous 10 vs 10 living battlefield!
var _blue_score: float = 0.0
var _red_score: float = 0.0
var _blue_kills: int = 0
var _red_kills: int = 0
var _match_time: float = MATCH_DURATION
var _flag_prog: float = 0.0 # -100 (red) .. 0 (neutral) .. +100 (blue)
var _flag_owner: String = "neutral"
var _flag_contested: bool = false
var _winner: String = ""
var _restart_t: float = 0.0

var _rng := RandomNumberGenerator.new()
var _last_bc_ms: int = 0
var _last_lob_bc_ms: int = 0
var _last_tick_ms: int = 0
var _vfx_budget_t: float = 0.0
var _vfx_sent_window: int = 0
var _sfx_sent_window: int = 0
var _bot_tick_flip: bool = false
var _room_bot_scale_t: float = 0.0
var _room_bot_lv: int = 20
var _room_bot_ref_mhp: float = 1250.0
var _room_bot_ref_arm: float = 75.0

# SRV-OPT-1: O(1) Spatial Hashing + Binary Delta Profile Caching (use preloaded `SpatialGrid`, NOT global `SpatialGrid2D` for fresh Docker/Render containers!)
var _sim_grid: SpatialGrid = SpatialGrid.new(6.0)
var _sep_grid: SpatialGrid = SpatialGrid.new(3.0)
var _aoi_grid: SpatialGrid = SpatialGrid.new(16.0)
var _peer_aoi_grid: SpatialGrid = SpatialGrid.new(16.0)
var _spectator_ids: Array[int] = []
var _sep_scratch: Array = []
var _sep_upd_bots: Array = []
var _sep_upd_pos: Array[Vector2] = []
var _static_obs_cache: Array[Dictionary] = []
var _peer_bin_capable: Dictionary = {} # peer_id -> bool
var _unit_prof_ver: Dictionary = {} # uid -> int
var _unit_prof_dict: Dictionary = {} # uid -> compact static profile dict
var _peer_seen_prof_ver: Dictionary = {} # peer_id -> Dictionary[uid -> int]
var _prof_ver_seq: int = 1
var _bin_decode_scratch: Dictionary = {}


func _initialize() -> void:
	_rng.randomize()
	# CRITICAL FOR RENDER FREE TIER (0.1 vCPU): 60 Hz non-blocking socket poll (~16ms pickup latency) while sim stays gated at 30 Hz & broadcast at 20 Hz (~2.8% CPU, zero CFS throttle!)
	Engine.max_fps = 60
	var listen_port: int = int(OS.get_environment("IRON_CRYPT_WS_PORT")) if not OS.get_environment("IRON_CRYPT_WS_PORT").is_empty() else PORT
	_peer = WebSocketMultiplayerPeer.new()
	_peer.inbound_buffer_size = 2097152
	_peer.outbound_buffer_size = 4194304
	_peer.max_queued_packets = 4096
	_static_obs_cache = ArenaMap.get_static_obstacles(true)
	var err: Error = _peer.create_server(listen_port, "127.0.0.1")
	if err != OK:
		printerr("[IRON_CRYPT_SERVER] FAILED to listen on port %d (err=%d)" % [listen_port, err])
		quit(1)
		return
	_peer.peer_connected.connect(_on_peer_connected)
	_peer.peer_disconnected.connect(_on_peer_disconnected)
	_last_tick_ms = Time.get_ticks_msec()
	# Start Continuous 10 vs 10 Bot Battle immediately on server boot!
	_start_or_reset_gvg(10)
	print("[IRON_CRYPT_SERVER] Continuous 10v10 Equalized PvP Playtest Server listening on ws://127.0.0.1:%d" % listen_port)


func _count_active_humans_on_team(tm: String) -> int:
	var c: int = 0
	for pid in _players.keys():
		var ipid: int = int(pid)
		if bool(_player_spec.get(ipid, false)) or bool(_player_lobby.get(ipid, false)):
			continue
		if str(_player_teams.get(ipid, "blue")) == tm:
			c += 1
	return c


func _count_total_active_humans() -> int:
	return _count_active_humans_on_team("blue") + _count_active_humans_on_team("red")


func _pick_balanced_team() -> String:
	var bc: int = _count_active_humans_on_team("blue")
	var rc: int = _count_active_humans_on_team("red")
	return "blue" if bc <= rc else "red"


func _safe_float(v: Variant, fallback: float, lo: float = -1.0e6, hi: float = 1.0e6) -> float:
	if typeof(v) != TYPE_INT and typeof(v) != TYPE_FLOAT:
		return fallback
	var f: float = float(v)
	if not is_finite(f):
		return fallback
	return clampf(f, lo, hi)


func _safe_int(v: Variant, fallback: int, lo: int = -1000000, hi: int = 1000000) -> int:
	if typeof(v) != TYPE_INT and typeof(v) != TYPE_FLOAT:
		return fallback
	var f: float = float(v)
	if not is_finite(f):
		return fallback
	return clampi(int(round(f)), lo, hi)


func _safe_str(v: Variant, fallback: String, max_len: int = 32) -> String:
	if typeof(v) != TYPE_STRING:
		return fallback
	var s: String = str(v)
	return s.substr(0, max_len) if s.length() > max_len else s


func _check_peer_rl(rl_map: Dictionary, pid: int, now_ms: int, max_per_sec: int) -> bool:
	var rl: Dictionary = rl_map.get(pid, {"ms": now_ms, "cnt": 0}) as Dictionary
	if now_ms - int(rl["ms"]) >= 1000:
		rl["ms"] = now_ms
		rl["cnt"] = 0
	rl["cnt"] = int(rl["cnt"]) + 1
	rl_map[pid] = rl
	return int(rl["cnt"]) <= max_per_sec


func _send_pkt_to(pid: int, pkt: PackedByteArray) -> void:
	if _test_capture_packets:
		if BinCodec.is_binary_packet(pkt):
			_test_outbox.append({"pid": pid, "bin_type": int(pkt[1]), "raw": pkt})
		else:
			_test_outbox.append({"pid": pid, "data": bytes_to_var(pkt)})
	if _peer != null:
		_peer.set_target_peer(pid)
		_peer.put_packet(pkt)


func _is_peer_in_combat_lock(pid: int, now_ms: int) -> bool:
	if not _gvg_active or bool(_player_spec.get(pid, false)) or bool(_player_lobby.get(pid, false)):
		return false
	if not _players.has(pid):
		return false
	var pl: Dictionary = _players[pid] as Dictionary
	if not bool(pl.get("al", true)):
		return true
	var p_pos := Vector2(_safe_float(pl.get("x", 52.0), 52.0), _safe_float(pl.get("y", 52.0), 52.0))
	var in_base: bool = p_pos.distance_to(_get_team_base(str(_player_teams.get(pid, "blue")))) <= BASE_SAFE_R
	var recently_hit: bool = (now_ms - int(pl.get("last_hit_ms", -99999))) < 5000
	return recently_hit and not in_base


func _on_peer_connected(id: int) -> void:
	var tm: String = _pick_balanced_team()
	_player_teams[id] = tm
	_player_spec[id] = false
	_player_lobby[id] = true # Starts cleanly in Lobby until clicking Enter Arena!
	_player_dev[id] = "pc"
	_player_last_pkt_ms[id] = Time.get_ticks_msec()
	_player_afk_warped[id] = false
	var sp: Vector2 = _get_team_base(tm)
	_players[id] = {
		"nm": "อัศวิน#%d" % id, "tm": tm, "bot": false, "spec": false, "lob": true, "dev": "pc",
		"x": sp.x, "y": sp.y, "ey": 0.0, "f": 0.0 if tm == "blue" else PI,
		"al": true, "hp": 1200, "mhp": 1200, "sh": 0, "w": "cutlass",
	}
	_peer_bin_capable[id] = false
	_peer_seen_prof_ver[id] = {}
	_sync_player_profile_cache(id)
	print("[IRON_CRYPT_SERVER] + Peer #%d connected (online=%d)" % [id, _players.size()])


func _on_peer_disconnected(id: int) -> void:
	_players.erase(id)
	_player_teams.erase(id)
	_player_spec.erase(id)
	_player_lobby.erase(id)
	_player_dev.erase(id)
	_player_last_pkt_ms.erase(id)
	_player_afk_warped.erase(id)
	_peer_hit_rl.erase(id)
	_peer_vfx_rl.erase(id)
	_peer_sfx_rl.erase(id)
	_peer_ping_rl.erase(id)
	_peer_death_ms.erase(id)
	_peer_heal_ms.erase(id)
	_peer_aura_ms.erase(id)
	_peer_cfg_ms.erase(id)
	_peer_mob_rl.erase(id)
	_peer_ifm_state.erase(id)
	_peer_spawn_grace_until_ms.erase(id)
	_kill_streaks.erase(id)
	_peer_bin_capable.erase(id)
	_peer_seen_prof_ver.erase(id)
	_unit_prof_ver.erase(id)
	_unit_prof_dict.erase(id)
	# FIX-2: Prevent unbounded memory leak in other long-lived peers' seen-version maps!
	for other_pid in _peer_seen_prof_ver.keys():
		(_peer_seen_prof_ver[other_pid] as Dictionary).erase(id)
	print("[IRON_CRYPT_SERVER] - Peer #%d left (online=%d)" % [id, _players.size()])
	if _gvg_active:
		_sync_gvg_bot_roster()


func _clear_bot_profile_caches() -> void:
	for uid_k in _unit_prof_ver.keys():
		var iu: int = int(uid_k)
		if iu < 0:
			_unit_prof_ver.erase(iu)
			_unit_prof_dict.erase(iu)
	for other_pid in _peer_seen_prof_ver.keys():
		var sm: Dictionary = _peer_seen_prof_ver[other_pid] as Dictionary
		for uk in sm.keys():
			if int(uk) < 0:
				sm.erase(uk)


func _world_x_lo() -> float:
	return (ARENA_MIN.x - 12.0) if _gvg_active else -2000.0


func _world_x_hi() -> float:
	return (ARENA_MAX.x + 12.0) if _gvg_active else 2000.0


func _world_y_lo() -> float:
	return (ARENA_MIN.y - 12.0) if _gvg_active else -2000.0


func _world_y_hi() -> float:
	return (ARENA_MAX.y + 12.0) if _gvg_active else 2000.0


func _is_unit_rec_alive(u: Dictionary) -> bool:
	var uid: int = int(u["id"])
	if uid < 0:
		return _bots.has(uid) and bool((_bots[uid] as Dictionary)["al"])
	return _players.has(uid) and bool((_players[uid] as Dictionary).get("al", true))


func _sync_player_profile_cache(uid: int) -> void:
	if not _players.has(uid):
		return
	var pd: Dictionary = _players[uid] as Dictionary
	var prof: Dictionary = {
		"id": uid,
		"nm": str(pd.get("nm", "อัศวิน#%d" % uid)),
		"tm": str(_player_teams.get(uid, pd.get("tm", "blue"))),
		"bot": false,
		"dev": str(_player_dev.get(uid, pd.get("dev", "pc"))),
		"rl": str(pd.get("rl", "")),
		"lv": int(pd.get("lv", PVP_LEVEL)),
		"pl": int(pd.get("pl", 0)),
		"arm": int(pd.get("arm", 55)),
		"w": str(pd.get("w", "cutlass")),
		"gn": str(pd.get("gn", "m")),
		"hd": str(pd.get("hd", "ghost_hood")),
		"ch": str(pd.get("ch", "pirate_coat")),
		"bt": str(pd.get("bt", "captain_boots")),
		"pt": str(pd.get("pt", "clockwork_parrot")),
		"mid": str(pd.get("mid", "blade_bot")),
		"msk": int(pd.get("msk", 0)),
	}
	var prev = _unit_prof_dict.get(uid)
	if prev is Dictionary and (prev as Dictionary) == prof:
		return
	_prof_ver_seq += 1
	_unit_prof_ver[uid] = _prof_ver_seq
	_unit_prof_dict[uid] = prof


func _sync_bot_profile_cache(b: Dictionary) -> void:
	var uid: int = int(b["id"])
	var prof: Dictionary = {
		"id": uid,
		"nm": str(b["nm"]),
		"tm": str(b["tm"]),
		"bot": true,
		"dev": "pc",
		"rl": str(b["role"]),
		"lv": int(b.get("lv", _room_bot_lv)),
		"pl": 0,
		"arm": int(round(float(b["armor"]))),
		"w": str(b["w"]),
		"gn": str(b.get("gn", "m")),
		"hd": str(b["hd"]),
		"ch": str(b["ch"]),
		"bt": str(b["bt"]),
		"pt": "clockwork_parrot",
		"mid": str(b["mid"]),
		"msk": int(b["msk"]),
	}
	var prev = _unit_prof_dict.get(uid)
	if prev is Dictionary and (prev as Dictionary) == prof:
		return
	_prof_ver_seq += 1
	_unit_prof_ver[uid] = _prof_ver_seq
	_unit_prof_dict[uid] = prof


func _get_team_base(tm: String) -> Vector2:
	## Compact 32m Duel/Skirmish bases for 1v1 & 3v3 so players jump straight into skill duels; full 72m Grand Battlefield for 5v5–20v20!
	if _gvg_bot_size in [1, 3]:
		return Vector2(36.0, 52.0) if tm == "blue" else Vector2(68.0, 52.0)
	return BLUE_BASE if tm == "blue" else RED_BASE


func _is_peer_tab_stalled(pid: int, now_ms_chk: int) -> bool:
	if bool(_player_lobby.get(pid, false)) or bool(_player_spec.get(pid, false)):
		return false
	var last_ms: int = int(_player_last_pkt_ms.get(pid, now_ms_chk))
	return (now_ms_chk - last_ms) > 2200


func _get_unit_name(uid: int) -> String:
	if uid < 0 and _bots.has(uid):
		return str(_bots[uid].get("nm", "นักรบ"))
	if _players.has(uid):
		return str((_players[uid] as Dictionary).get("nm", "อัศวิน#%d" % uid))
	return "นักรบ"


func _is_peer_in_event_aoi(pid: int, ev_pos: Vector2) -> bool:
	if bool(_player_lobby.get(pid, false)):
		return false
	if bool(_player_spec.get(pid, false)):
		return true
	var pd: Dictionary = _players.get(pid, {}) as Dictionary
	var pp := Vector2(float(pd.get("x", 52.0)), float(pd.get("y", 52.0)))
	return pp.distance_squared_to(ev_pos) <= SERVER_AOI_EVENT_R2


func _broadcast_event_aoi(pkt: PackedByteArray, ev_pos: Vector2, exclude_id: int = 0) -> void:
	## O(local peers) spatial fan-out for VFX/SFX/Telegraphs using `_peer_aoi_grid` + `_spectator_ids`!
	if _players.is_empty():
		return
	if _peer_aoi_grid.alive_all.is_empty() and _spectator_ids.is_empty():
		for pid in _players.keys():
			var ipid_f: int = int(pid)
			if ipid_f != exclude_id and _is_peer_in_event_aoi(ipid_f, ev_pos):
				_send_pkt_to(ipid_f, pkt)
		return
	for rec in _peer_aoi_grid.query_aoi_radius(ev_pos, SERVER_AOI_EVENT_R):
		var ipid_e: int = int(rec["uid"])
		if ipid_e != exclude_id:
			_send_pkt_to(ipid_e, pkt)
	for sp_id in _spectator_ids:
		if sp_id != exclude_id:
			_send_pkt_to(sp_id, pkt)


func _broadcast_sfx_ev(from_id: int, sfx_id: String, pos: Vector2, consume_server_budget: bool = true) -> void:
	if _players.is_empty():
		return
	if consume_server_budget:
		if _sfx_sent_window >= 54:
			return
		_sfx_sent_window += 1
	var pkt: PackedByteArray = var_to_bytes({
		"t": "sfx_ev", "id": from_id, "s": sfx_id,
		"x": snappedf(pos.x, 0.1), "y": snappedf(pos.y, 0.1),
	})
	_broadcast_event_aoi(pkt, pos, from_id)


func _bot_role_skill_name(kind: String) -> String:
	match kind:
		"tank":     return "Cataclysm Quake"
		"assassin": return "Bloodstorm Cyclone"
		"hook":     return "Soul Chain Hook"
		"marksman": return "Rune Grenade"
		"healer":   return "Void Vortex"
		_:          return "Rune Strike"


func _broadcast_telegraph(from_id: int, tm: String, kind: String, pos: Vector2, rad: float, dur: float) -> void:
	if _players.is_empty():
		return
	var pkt: PackedByteArray = var_to_bytes({
		"t": "tele", "id": from_id, "tm": tm, "k": kind,
		"sn": _bot_role_skill_name(kind),
		"x": snappedf(pos.x, 0.05), "y": snappedf(pos.y, 0.05),
		"r": snappedf(rad, 0.05), "dur": snappedf(dur, 0.05),
	})
	_broadcast_event_aoi(pkt, pos, 0)
	# Also emit crisp Charge-Ping warning SFX so nearby players hear the bot winding up!
	_broadcast_sfx_ev(from_id, "charge_ping_1", pos)


func _send_warp_to_base(pid: int, tm: String, is_reset: bool = false) -> void:
	var base: Vector2 = _get_team_base(tm)
	if bool(_player_spec.get(pid, false)):
		base = FLAG_POS + Vector2(0.0, 4.5)
	var ang: float = _rng.randf_range(0.0, TAU)
	var p: Vector2 = base + Vector2(cos(ang), sin(ang)) * _rng.randf_range(0.5, 2.0)
	# FIX-2: Sync server-side position immediately + grant 2.2s server spawn-grace (separate from dash CD!)
	if _players.has(pid) and _players[pid] is Dictionary:
		(_players[pid] as Dictionary)["x"] = snappedf(p.x, 0.05)
		(_players[pid] as Dictionary)["y"] = snappedf(p.y, 0.05)
	_peer_spawn_grace_until_ms[pid] = Time.get_ticks_msec() + 2200
	var warp_d: Dictionary = {"t": "gvg_warp", "x": snappedf(p.x, 0.05), "y": snappedf(p.y, 0.05), "tm": tm, "spec": bool(_player_spec.get(pid, false))}
	if is_reset:
		warp_d["rst"] = true
	var pkt: PackedByteArray = var_to_bytes(warp_d)
	_send_pkt_to(pid, pkt)


func _start_or_reset_gvg(bot_size: int) -> void:
	_gvg_active = true
	_pvp_enabled = true
	_gvg_bot_size = clampi(bot_size, 0, MAX_PER_TEAM)
	_blue_score = 0.0
	_red_score = 0.0
	_blue_kills = 0
	_red_kills = 0
	_match_time = MATCH_DURATION
	_flag_prog = 0.0
	_flag_owner = "neutral"
	_flag_contested = false
	_winner = ""
	_restart_t = 0.0
	_kill_streaks.clear()
	_peer_death_ms.clear()
	_bots.clear()
	_clear_bot_profile_caches()
	_sync_gvg_bot_roster()
	for pid in _players.keys():
		var ipid: int = int(pid)
		var tm: String = str(_player_teams.get(ipid, "blue"))
		if _players[ipid] is Dictionary:
			(_players[ipid] as Dictionary)["al"] = true
			(_players[ipid] as Dictionary)["last_hit_ms"] = -99999
		_send_warp_to_base(ipid, tm, true)
	print("[IRON_CRYPT_SERVER] GvG Lv.20/+0 Match STARTED! target=%dv%d (humans=%d, bots=%d)" % [_gvg_bot_size, _gvg_bot_size, _players.size(), _bots.size()])


func _stop_gvg() -> void:
	_gvg_active = false
	_bots.clear()
	_clear_bot_profile_caches()
	_kill_streaks.clear()
	_winner = ""
	_flag_prog = 0.0
	_flag_owner = "neutral"
	_flag_contested = false
	for pid in _player_spec.keys():
		_player_spec[pid] = false
	print("[IRON_CRYPT_SERVER] GvG Mode STOPPED -> Returned to Hub Co-op")


func _sync_gvg_bot_roster() -> void:
	if not _gvg_active:
		_bots.clear()
		_clear_bot_profile_caches()
		return
	for tm in ["blue", "red"]:
		var hum_cnt: int = _count_active_humans_on_team(tm)
		var want_bots: int = maxi(0, mini(MAX_PER_TEAM, _gvg_bot_size) - hum_cnt)
		var base_id: int = -101 if tm == "blue" else -201
		var cur_ids: Array[int] = []
		for bid_v in _bots.keys():
			var bid: int = int(bid_v)
			if str(_bots[bid]["tm"]) == tm:
				cur_ids.append(bid)
		cur_ids.sort()
		while cur_ids.size() > want_bots:
			var rm_id: int = cur_ids.pop_front()
			_bots.erase(rm_id)
			_unit_prof_ver.erase(rm_id)
			_unit_prof_dict.erase(rm_id)
		var slot_idx: int = 0
		while cur_ids.size() < want_bots and slot_idx < MAX_PER_TEAM:
			var cand_id: int = base_id - slot_idx
			slot_idx += 1
			if _bots.has(cand_id):
				continue
			var b: Dictionary = _make_bot(cand_id, tm, slot_idx - 1)
			_bots[cand_id] = b
			_sync_bot_profile_cache(b)
			cur_ids.append(cand_id)
	_rescale_gvg_bots_to_room(true)


func _compute_room_human_power_target() -> Dictionary:
	## Computes the average active human's real Open-World power (Lv, MaxHP, Armor) so server bots
	## dynamically scale 1:1 to the room's players (defaulting to a crisp Lv.20 Mid-Game baseline when 0 humans are fighting!).
	var cnt: int = 0
	var sum_lv: float = 0.0
	var sum_mhp: float = 0.0
	var sum_arm: float = 0.0
	for pid_k in _players.keys():
		var ipid: int = int(pid_k)
		if bool(_player_spec.get(ipid, false)) or bool(_player_lobby.get(ipid, false)):
			continue
		var pd: Dictionary = _players[ipid] as Dictionary
		var mhp_p: float = float(pd.get("mhp", 0))
		if mhp_p < 200.0:
			continue
		cnt += 1
		sum_lv += float(clampi(int(pd.get("lv", 20)), 1, 55))
		sum_mhp += clampf(mhp_p, 320.0, 7500.0)
		sum_arm += clampf(float(pd.get("arm", 65)), 25.0, 150.0)
	if cnt <= 0:
		return {"lv": 20, "mhp": 1250.0, "arm": 75.0}
	return {
		"lv": clampi(int(round(sum_lv / float(cnt))), 1, 55),
		"mhp": clampf(sum_mhp / float(cnt), 320.0, 7500.0),
		"arm": clampf(sum_arm / float(cnt), 25.0, 145.0),
	}


func _rescale_gvg_bots_to_room(force: bool = false) -> void:
	if _bots.is_empty():
		return
	var tgt: Dictionary = _compute_room_human_power_target()
	var want_lv: int = int(tgt["lv"])
	var want_mhp: float = float(tgt["mhp"])
	var want_arm: float = float(tgt["arm"])
	if not force and want_lv == _room_bot_lv and absf(want_mhp - _room_bot_ref_mhp) / maxf(1.0, _room_bot_ref_mhp) < 0.10:
		return
	_room_bot_lv = want_lv
	_room_bot_ref_mhp = want_mhp
	_room_bot_ref_arm = want_arm
	var ref_base: Dictionary = EquipReg.compute_loadout_stats("cutlass", "ghost_hood", "pirate_coat", "captain_boots", 1, 0, "clockwork_parrot")
	var ref_hp0: float = maxf(1.0, float(ref_base["max_hp"]))
	var ref_dmg0: float = maxf(1.0, float(ref_base["dmg"]))
	var ref_arm0: float = maxf(1.0, float(ref_base["armor"]))
	# Balanced PvP DMG target proportional to room HP (~0.095 * room_mhp -> ~118 at Lv.20 / ~285 at Lv.50, ~8-12 skills TTK!)
	var target_dmg: float = clampf(want_mhp * 0.095, 32.0, 520.0)
	for bid_v in _bots.keys():
		var b: Dictionary = _bots[int(bid_v)] as Dictionary
		var hp_r_keep: float = clampf(float(b["hp"]) / float(maxi(1, int(b["mhp"]))), 0.0, 1.0)
		var b_base: Dictionary = EquipReg.compute_loadout_stats(str(b["w"]), str(b["hd"]), str(b["ch"]), str(b["bt"]), 1, 0, str(b.get("pt", "clockwork_parrot")))
		var hp_ratio: float = clampf(float(b_base["max_hp"]) / ref_hp0, 0.80, 1.28)
		var dmg_ratio: float = clampf(float(b_base["dmg"]) / ref_dmg0, 0.80, 1.24)
		var arm_ratio: float = clampf(float(b_base["armor"]) / ref_arm0, 0.78, 1.28)
		var new_mhp: int = clampi(int(round(want_mhp * hp_ratio)), 280, 9500)
		b["lv"] = want_lv
		b["mhp"] = new_mhp
		b["hp"] = clampi(int(round(float(new_mhp) * hp_r_keep)), 1 if bool(b["al"]) else 0, new_mhp)
		b["dmg"] = target_dmg * dmg_ratio
		b["armor"] = clampf(want_arm * arm_ratio, 20.0, 150.0)
		_sync_bot_profile_cache(b)


func _make_bot(bid: int, tm: String, slot_idx: int) -> Dictionary:
	var tpl: Dictionary = ROLE_TEMPLATES[slot_idx % ROLE_TEMPLATES.size()]
	var wid: String = str(tpl["w"])
	var ld: Dictionary = EquipReg.get_class_starter_loadout(wid)
	var hid: String = str(ld["head"])
	var cid: String = str(ld["chest"])
	var btid: String = str(ld["boots"])
	var pet_id: String = str(ld["pet"])
	# Compute 100% REAL Equipment + Lv.20 + Tier 1 (+0) stats — 1:1 EQUAL to Real Human Players!
	var st: Dictionary = EquipReg.compute_loadout_stats(wid, hid, cid, btid, 1, 0, pet_id)
	var eq_mhp: int = int(round(float(int(st["max_hp"]) + PVP_LV_HP) * GVG_HP_MULT))
	var eq_dmg: float = float(st["dmg"]) + PVP_LV_ATK
	var eq_armor: float = float(st["armor"])
	var eq_spd: float = float(st["move_spd"]) * PVP_MOVE_SPD_MULT
	var eq_atk_cd: float = maxf(0.65, float(st["atk_cd"]) / (1.14 if cid == "talisman_robe" else 1.0)) # Talisman Robe passive: +14% ASPD
	var eq_stand: float = float(st.get("stand_time", 0.12))
	var bdef: Dictionary = EquipReg.get_item_def("boots", btid)
	var bsk: Dictionary = bdef.get("skill", {}) as Dictionary
	var eq_rng: float = maxf(1.85, float(st["atk_range"]))
	var eq_crit: float = 0.20 + (0.10 if hid == "steam_goggles" else 0.0)
	var cd_mult: float = 0.90 if hid == "steam_goggles" else 1.0

	var base: Vector2 = _get_team_base(tm)
	var row: int = slot_idx / 4
	var col_i: int = slot_idx % 4
	var off := Vector2((-1.3 if tm == "blue" else 1.3) * float(row), (float(col_i) - 1.5) * 1.9)
	var sp: Vector2 = (base + off).clamp(ARENA_MIN, ARENA_MAX)
	var nlist: Array[String] = BLUE_NAMES if tm == "blue" else RED_NAMES
	var nm: String = nlist[slot_idx % nlist.size()]
	var real_mid: String = MechReg.get_mech_for_weapon(wid)
	# Spread 20 fighters organically across Mid Boulevard + North & South Flanking Lanes!
	var lane_mod: int = slot_idx % 3
	var lane_y: float = 0.0 if (str(tpl["role"]) in ["tank", "healer"] or lane_mod == 0 or _gvg_bot_size <= 3) else (-13.5 if lane_mod == 1 else 13.5)
	var flank_v := Vector2(_rng.randf_range(-5.5, 5.5), lane_y + _rng.randf_range(-4.0, 4.0))
	return {
		"id": bid, "nm": nm, "tm": tm, "bot": true, "lv": PVP_LEVEL, "plus": 0,
		"role": str(tpl["role"]),
		"w": wid, "gn": ("f" if (slot_idx % 2 == 1) else "m"), "hd": hid, "ch": cid, "bt": btid, "pt": pet_id,
		"mid": real_mid, "msk": slot_idx % 2, "col": str(tpl["col"]),
		"pos": sp, "f": 0.0 if tm == "blue" else PI, "mv": false,
		"al": true, "hp": eq_mhp, "mhp": eq_mhp, "sh": 0.0, "mech_sh": 0.0, "mech_sh_max": 0.0,
		"dmg": eq_dmg, "armor": eq_armor, "spd": eq_spd, "rng": eq_rng,
		"atk_cd_base": eq_atk_cd, "crit": eq_crit, "cd_mult": cd_mult,
		"atk_cd": _rng.randf_range(0.15, 0.75), "q_cd": _rng.randf_range(0.7, 2.6), "sk_cd": _rng.randf_range(1.6, 4.2),
		"dash_cd": _rng.randf_range(0.8, 3.2), "pot_cd": 0.0, "heal_cd": _rng.randf_range(2.0, 5.0),
		"hat_cd": 0.0, "vanish_t": 0.0, "fortress_t": 0.0, "cc_dr_stack": 0, "cc_dr_t": 0.0,
		"mech_g": 0.0, "mt": 0.0, "mech_think_t": _rng.randf_range(0.2, 2.2),
		"cast_t": 0.0, "cast_pos": sp, "cast_rad": 3.0, "cast_tgt_id": 0, "cast_dmg": 0.0,
		"aa": 0.0, "sa": 0.0, "ww": 0.0, "st": 0.0, "sl": 0.0, "ab": 0.0, "respawn_t": 0.0, "iframe_t": 2.2,
		"strafe_dir": 1.0 if (slot_idx % 2 == 0) else -1.0,
		"strafe_t": _rng.randf_range(1.2, 2.5),
		"flank_off": flank_v,
		# 1:1 Human Rules: stand-still after normal attack, boots-based dash/stride/anchor, chest passives
		"stand_time": eq_stand, "stand_left": 0.0,
		"boot_dash": bool(bdef.get("is_dash", false)), "boot_eff": str(bsk.get("effect", "")),
		"boot_dist": float(bsk.get("dist", 3.0)), "boot_ifr": float(bsk.get("iframe", 0.34)),
		"dash_t": 0.0, "dash_v": Vector2.ZERO, "sprint_t": 0.0, "sprint_add": 0.0, "anchor_t": 0.0, "cc_imm_t": 0.0,
		"chest_cd": _rng.randf_range(2.0, 6.0), "ls_sec": 0.0, "last_hit_ms": -99999,
	}


func _relay_vfx_limited(from_id: int, vfx_kind: String, fp: Vector2, tp: Vector2, rad: float, col_hex: String, is_mech: bool, sk_name: String = "") -> void:
	if _players.is_empty():
		return
	var is_priority_vfx: bool = (from_id > 0) or (vfx_kind in ["earth_shatter", "whirlwind", "chain_pull", "rifle_rain", "vortex", "lightning_strike", "tomb_seal", "sonic_shot", "heal_zone", "heal_pulse", "mech_burst"])
	if not is_priority_vfx and _vfx_sent_window >= 56:
		return
	if not is_priority_vfx:
		_vfx_sent_window += 1
	var mid_p: Vector2 = (fp + tp) * 0.5
	var d_v: Dictionary = {
		"t": "vfx", "from_id": from_id, "k": vfx_kind,
		"fx": snappedf(fp.x, 0.05), "fy": snappedf(fp.y, 0.05),
		"tx": snappedf(tp.x, 0.05), "ty": snappedf(tp.y, 0.05),
		"r": snappedf(rad, 0.05), "c": col_hex, "m": is_mech,
	}
	if not sk_name.is_empty():
		d_v["sn"] = sk_name
	var pkt: PackedByteArray = var_to_bytes(d_v)
	_broadcast_event_aoi(pkt, mid_p, from_id)


func _apply_damage_to_unit(attacker_id: int, attacker_tm: String, target_id: int, raw_dmg: float, is_crit: bool, cc_type: String, cc_sec: float, pull_pos: Vector2 = Vector2(-999.0, -999.0), armor_pen: float = 0.0, skill_id: String = "", is_aoe: bool = false, shield_break: bool = false, anti_heal_sec: float = 0.0, armor_break_sec: float = 0.0) -> void:
	if target_id == attacker_id or raw_dmg <= 0.0 or not _winner.is_empty():
		return
	# Server-side sanity clamp: supports real Lv.1..55 Open-World builds while blocking 99999+ hack injections!
	# Every target still enforces 32% Single-Hit Cap & 65%/0.5s Burst Gate -> zero 1-shots!
	var eff_raw_dmg: float = clampf(raw_dmg, 0.0, 2200.0)
	var has_pull: bool = (pull_pos.x > -500.0)
	if target_id < 0:
		if not _bots.has(target_id):
			return
		var b: Dictionary = _bots[target_id]
		if not bool(b["al"]) or float(b["iframe_t"]) > 0.0:
			return
		if _gvg_active and str(b["tm"]) == attacker_tm:
			return # Zero Friendly Fire!
		if armor_break_sec > 0.05:
			b["ab"] = maxf(float(b.get("ab", 0.0)), clampf(armor_break_sec, 0.0, 6.0))
		# Server-side Same-Skill DR (100% -> 65% -> 40% for skills; 100% -> 85% -> 72% for auto_!)
		var now_fh_ms: int = Time.get_ticks_msec()
		if not skill_id.is_empty():
			var base_sid_b: String = skill_id.replace("_2", "")
			var rsk: Dictionary = b.get("recent_skills", {}) as Dictionary
			if rsk.size() > 10:
				for rk_old in rsk.keys():
					var arr_old: Array = rsk[rk_old] as Array
					var any_live: bool = false
					for eo in arr_old:
						if now_fh_ms - int((eo as Dictionary).get("ms", 0)) <= 3000:
							any_live = true
							break
					if not any_live:
						rsk.erase(rk_old)
			var s_arr: Array = rsk.get(base_sid_b, []) as Array
			var fresh_s: Array = []
			var seen_u: Dictionary = {}
			var oth_s: int = 0
			for se in s_arr:
				if now_fh_ms - int((se as Dictionary).get("ms", 0)) <= 3000:
					fresh_s.append(se)
					var suid: int = int((se as Dictionary).get("id", 0))
					if suid != attacker_id and not seen_u.has(suid):
						seen_u[suid] = true
						oth_s += 1
			fresh_s.append({"id": attacker_id, "ms": now_fh_ms})
			rsk[base_sid_b] = fresh_s
			b["recent_skills"] = rsk
			if oth_s >= 1:
				if base_sid_b.begins_with("auto_"):
					eff_raw_dmg *= (0.85 if oth_s == 1 else 0.72)
				else:
					eff_raw_dmg *= (0.65 if oth_s == 1 else 0.40)
		# Real Armor Mitigation (100 / (100 + armor)) + Fortress Buff + Unique-Attacker Focus-Fire DR (55% Hard Cap) + 32% Single-Hit & 65%/0.5s Burst Gate!
		var arm: float = float(b.get("armor", 40.0))
		if float(b.get("ab", 0.0)) > 0.0:
			arm *= 0.78 # Armor Break (-22%, 1:1 with human players & PvE monsters!)
		if armor_pen > 0.0:
			arm *= (1.0 - clampf(armor_pen, 0.0, 0.50))
		var mit_dmg: float = eff_raw_dmg * (100.0 / (100.0 + maxf(0.0, arm)))
		var tot_dr: float = 0.34 if float(b.get("fortress_t", 0.0)) > 0.0 else 0.0
		# V4 Active Chest/Boots DR 1:1 with humans: Active Brass Plate -22%/-14%, Pirate AoE -30% melee, Iron Anchor -20%/-10%
		var b_is_ranged: bool = str(b.get("w", "")) in ["steam_rifle", "tide_staff"]
		if float(b.get("buff_ref_t", 0.0)) > 0.0:
			tot_dr += (0.14 if b_is_ranged else 0.22)
		if is_aoe and float(b.get("buff_ls_t", 0.0)) > 0.0 and not b_is_ranged:
			tot_dr += 0.30
		if float(b.get("anchor_t", 0.0)) > 0.0:
			tot_dr += (0.10 if b_is_ranged else 0.20)
		if float(b.get("ww", 0.0)) > 0.0:
			tot_dr += 0.20 # Cutlass Bloodstorm Cyclone -20% DR while diving!
		b["last_hit_ms"] = now_fh_ms
		var fh_list: Array = b.get("focus_hits", []) as Array
		for fi_b in range(fh_list.size() - 1, -1, -1):
			if now_fh_ms - int((fh_list[fi_b] as Dictionary).get("ms", 0)) > 1800:
				fh_list.remove_at(fi_b)
		fh_list.append({"ms": now_fh_ms, "id": attacker_id})
		b["focus_hits"] = fh_list
		var uniq_atks: Dictionary = {}
		for fh_it in fh_list:
			uniq_atks[int((fh_it as Dictionary).get("id", 0))] = true
		if uniq_atks.size() >= 3:
			tot_dr += 0.28
		mit_dmg *= (1.0 - minf(0.55, tot_dr))
		var mhp_f: float = float(maxi(1, int(b["mhp"])))
		mit_dmg = minf(mit_dmg, mhp_f * 0.32)
		# 0.5s 65% Max HP Burst Gate (matches Local CombatSim — zero 5x simultaneous wipe!)
		var bw_ms: int = int(b.get("burst_win_ms", 0))
		var bw_d: float = float(b.get("burst_win_d", 0.0))
		if now_fh_ms - bw_ms >= 500:
			bw_ms = now_fh_ms
			bw_d = 0.0
		var rem_bw: float = maxf(0.0, mhp_f * 0.65 - bw_d)
		mit_dmg = minf(mit_dmg, rem_bw)
		b["burst_win_ms"] = bw_ms
		b["burst_win_d"] = bw_d + mit_dmg
		var rem: float = mit_dmg
		# Dedicated Bot Mech Shield + Mech Broken Ejection (1:1 parity with Human Players!)
		var msh_b: float = float(b.get("mech_sh", 0.0))
		if float(b["mt"]) > 0.0 and msh_b > 0.0 and rem > 0.0:
			if shield_break:
				msh_b *= 0.65
				b["mech_sh"] = msh_b
			var abs_ms: float = minf(msh_b, rem)
			b["mech_sh"] = maxf(0.0, msh_b - abs_ms)
			rem -= abs_ms
			if float(b["mech_sh"]) <= 0.01:
				b["mech_sh"] = 0.0
				b["mech_sh_max"] = 0.0
				b["mt"] = 0.0
				b["st"] = maxf(float(b["st"]), 0.65)
				_relay_vfx_limited(target_id, "mech_burst", b["pos"] as Vector2, b["pos"] as Vector2, 3.2, "ff5c2e", false, "เกราะหุ่นแตก!")
		var sh: float = float(b["sh"])
		if shield_break and sh > 0.0:
			sh *= 0.40
			b["sh"] = sh
		if sh > 0.0 and rem > 0.0:
			var abs_s: float = minf(sh, rem)
			b["sh"] = sh - abs_s
			rem -= abs_s
		if rem > 0.0:
			b["hp"] = maxi(1 if cc_type == "reflect" else 0, int(b["hp"]) - int(round(rem)))
		# Ironclad Helm triggers AFTER resolving the triggering hit (ranged reduced 14% -> 8%!)
		var hid: String = str(b.get("hd", ""))
		if hid == "ironclad_helm" and int(b["hp"]) > 0 and float(b.get("hat_cd", 0.0)) <= 0.0 and mit_dmg > mhp_f * 0.12:
			b["hat_cd"] = 18.0
			b["sh"] = minf(mhp_f * 0.35, float(b["sh"]) + mhp_f * (0.08 if b_is_ranged else 0.14))
		# Fair Human Mech Gauge gain on taking damage
		if float(b["mt"]) <= 0.0:
			b["mech_g"] = minf(100.0, float(b["mech_g"]) + MECH_GAIN_TAKEN)
		# Physical Hook / Vortex Pull on Server Bots — Smooth Ease-Out Slide + Slow (matches Local PvP, NOT hard stun!) + 4.0s Pull Immunity!
		if has_pull and float(b.get("pull_imm_t", 0.0)) <= 0.0 and float(b.get("cc_imm_t", 0.0)) <= 0.0:
			var cur_bp: Vector2 = b["pos"] as Vector2
			var dst_bp: Vector2 = _clamp_outside_enemy_base(pull_pos, str(b["tm"]))
			var p_dist_b: float = cur_bp.distance_to(dst_bp)
			var p_dur_b: float = clampf(0.28 + p_dist_b * 0.055, 0.34, 0.48)
			b["pull_from"] = cur_bp
			b["pull_to"] = dst_bp
			b["pull_dur"] = p_dur_b
			b["pull_t"] = p_dur_b
			b["cast_t"] = 0.0
			b["dash_t"] = 0.0
			b["sl"] = maxf(float(b["sl"]), 0.55 * (0.65 if float(b.get("aura_aegis_t", 0.0)) > 0.0 else 1.0))
			b["pull_imm_t"] = 4.0
		# Automatic Hat Passives + Armor Break (-22%, 5s) + Anti-Heal (-45%) 1:1 with PvE & Humans!
		if cc_type == "anti_heal":
			b["ah"] = maxf(float(b.get("ah", 0.0)), clampf(cc_sec, 1.5, 4.0))
		if anti_heal_sec > 0.05:
			b["ah"] = maxf(float(b.get("ah", 0.0)), clampf(anti_heal_sec, 1.0, 4.0))
		if cc_type == "armor_stun" and float(b.get("cc_imm_t", 0.0)) <= 0.0:
			b["ab"] = maxf(float(b.get("ab", 0.0)), 5.0)
		if (cc_type == "stun" or cc_type == "armor_stun" or cc_type == "slow") and cc_sec > 0.05 and float(b.get("cc_imm_t", 0.0)) <= 0.0:
			if hid == "captain_hat" and float(b.get("hat_cd", 0.0)) <= 0.0 and not has_pull:
				b["hat_cd"] = 20.0
				b["sh"] = minf(mhp_f * 0.35, float(b["sh"]) + mhp_f * 0.16)
			elif cc_type == "stun" or cc_type == "armor_stun":
				# 1:1 Human Hard CC DR: Stun #1 100%, Stun #2 50%, Stun #3 0% + 3.5s Hard CC Immunity!
				var dr_st: int = int(b.get("cc_dr_stack", 0))
				b["cc_dr_t"] = 6.5
				if dr_st >= 2:
					b["cc_dr_stack"] = 0
					b["cc_imm_t"] = maxf(float(b.get("cc_imm_t", 0.0)), 3.5)
				else:
					var dr_mul: float = 1.0 if dr_st == 0 else 0.50
					var cc_m_b: float = (0.65 if float(b.get("aura_aegis_t", 0.0)) > 0.0 else 1.0) * dr_mul
					b["st"] = maxf(float(b["st"]), minf(1.0, cc_sec * cc_m_b))
					b["cc_dr_stack"] = dr_st + 1
					b["cast_t"] = 0.0 # Stun INTERRUPTS bot's red telegraph windup!
			else:
				if not (float(b.get("buff_ls_t", 0.0)) > 0.0 and not b_is_ranged):
					var sl_m_b: float = 0.65 if float(b.get("aura_aegis_t", 0.0)) > 0.0 else 1.0
					b["sl"] = maxf(float(b["sl"]), minf(1.6, cc_sec * sl_m_b))
		# V4 Active Brass Plate Aegis Reflect Retaliation (24% melee / 10% ranged, x0.45 on AoE, cc="reflect" -> zero reflect ping-pong!)
		if float(b.get("buff_ref_t", 0.0)) > 0.0 and cc_type != "reflect" and attacker_id > 0 and mit_dmg > 1.0:
			var ref_pct_b: float = (0.10 if b_is_ranged else 0.24) * (0.45 if is_aoe else 1.0)
			var ref_out_b: float = minf(mit_dmg * ref_pct_b, mhp_f * 0.14)
			if ref_out_b >= 2.0 and _players.has(attacker_id) and not bool(_player_spec.get(attacker_id, false)):
				var ref_pkt: PackedByteArray = var_to_bytes({"t": "pvp_hit", "from_id": target_id, "d": snappedf(ref_out_b, 0.1), "cr": false, "cc": "reflect", "cs": 0.0})
				_send_pkt_to(attacker_id, ref_pkt)
		if hid == "medic_tricorne" and float(b.get("hat_cd", 0.0)) <= 0.0 and int(b["hp"]) > 0 and float(b["hp"]) < mhp_f * 0.55:
			b["hat_cd"] = 20.0
			b["hp"] = mini(int(b["mhp"]), int(b["hp"]) + int(round(mhp_f * 0.09)))
		if hid == "ghost_hood" and float(b.get("hat_cd", 0.0)) <= 0.0 and int(b["hp"]) > 0 and float(b["hp"]) < mhp_f * 0.30:
			b["hat_cd"] = 18.0
			b["vanish_t"] = 2.0
			b["st"] = 0.0; b["sl"] = 0.0
			b["sh"] = minf(mhp_f * 0.35, float(b["sh"]) + mhp_f * 0.12)
		if int(b["hp"]) <= 0:
			b["al"] = false
			b["cast_t"] = 0.0
			b["respawn_t"] = BOT_RESPAWN_SEC
			b["mt"] = 0.0
			b["mech_sh"] = 0.0
			b["mech_sh_max"] = 0.0
			b["cc_dr_stack"] = 0
			b["cc_dr_t"] = 0.0
			b["mech_g"] = float(b["mech_g"]) * 0.80 # Retain 80% gauge on death (fair for frontline roles!)
			_record_kill(attacker_id, attacker_tm, target_id, str(b["nm"]))
	else:
		if not _players.has(target_id) or bool(_player_spec.get(target_id, false)) or bool(_player_lobby.get(target_id, false)):
			return
		var now_hit_ms: int = Time.get_ticks_msec()
		# 2.2s Browser Tab-Out / Mobile Call Interrupt Protection: don't let stalled backgrounded tabs get farmed!
		if _is_peer_tab_stalled(target_id, now_hit_ms):
			return
		var t_tm: String = str(_player_teams.get(target_id, "blue"))
		if _gvg_active and t_tm == attacker_tm:
			return # Zero Friendly Fire!
		# Base Safe Sanctuary + Server-Clock-Enforced Dash Iframe protection (blocks permanent ifm godmode!)
		var tp_d: Dictionary = _players[target_id] as Dictionary
		if not bool(tp_d.get("al", true)):
			return
		if _is_peer_iframe_active(target_id, now_hit_ms):
			return
		var t_pos := Vector2(float(tp_d.get("x", 52.0)), float(tp_d.get("y", 52.0)))
		var own_base: Vector2 = _get_team_base(t_tm)
		if _gvg_active and t_pos.distance_to(own_base) <= BASE_SAFE_R:
			return
		tp_d["last_hit_ms"] = now_hit_ms
		var hit_d: Dictionary = {
			"t": "pvp_hit", "from_id": attacker_id, "d": snappedf(eff_raw_dmg, 0.1),
			"cr": is_crit, "cc": cc_type, "cs": snappedf(cc_sec, 0.05),
		}
		if not skill_id.is_empty():
			hit_d["sid"] = skill_id
		if is_aoe:
			hit_d["aoe"] = true
		if shield_break:
			hit_d["shb"] = true
		if anti_heal_sec > 0.05:
			hit_d["ah"] = snappedf(clampf(anti_heal_sec, 1.0, 4.0), 0.1)
		if armor_pen > 0.01:
			hit_d["ap"] = snappedf(clampf(armor_pen, 0.0, 0.45), 0.02)
		if armor_break_sec > 0.05:
			hit_d["ab"] = snappedf(clampf(armor_break_sec, 0.0, 6.0), 0.1)
		if has_pull:
			var clamped_pull_h: Vector2 = _clamp_outside_enemy_base(pull_pos, t_tm)
			hit_d["px"] = snappedf(clamped_pull_h.x, 0.05)
			hit_d["py"] = snappedf(clamped_pull_h.y, 0.05)
		var pkt: PackedByteArray = var_to_bytes(hit_d)
		_send_pkt_to(target_id, pkt)


func _record_kill(killer_id: int, killer_tm: String, victim_id: int, victim_name: String) -> void:
	_kill_streaks[victim_id] = 0
	var streak: int = int(_kill_streaks.get(killer_id, 0)) + 1
	_kill_streaks[killer_id] = streak
	_award_kill(killer_tm)
	# Kill Recovery for Bot killers (+10% HP & +6% Mech Gauge — rare & rewarding!)
	if killer_id < 0 and _bots.has(killer_id):
		var kb: Dictionary = _bots[killer_id] as Dictionary
		if bool(kb["al"]):
			kb["hp"] = mini(int(kb["mhp"]), int(kb["hp"]) + int(round(float(kb["mhp"]) * 0.10)))
			if float(kb["mt"]) <= 0.0:
				kb["mech_g"] = minf(100.0, float(kb["mech_g"]) + 6.0)
			else:
				kb["mt"] = minf(MECH_DUR_SEC + 5.0, float(kb["mt"]) + 2.5)
	if not _players.is_empty():
		var pkt_k: PackedByteArray = var_to_bytes({
			"t": "kill_ev", "kid": killer_id, "vid": victim_id, "knm": _get_unit_name(killer_id),
			"vnm": victim_name, "ktm": killer_tm, "str": streak,
		})
		for pid in _players.keys():
			_send_pkt_to(int(pid), pkt_k)


func _award_kill(killer_tm: String) -> void:
	if not _gvg_active or not _winner.is_empty():
		return
	if killer_tm == "blue":
		_blue_kills += 1
		_blue_score = minf(WIN_SCORE, _blue_score + 3.0)
	elif killer_tm == "red":
		_red_kills += 1
		_red_score = minf(WIN_SCORE, _red_score + 3.0)


func _clamp_outside_enemy_base(pos: Vector2, tm: String) -> Vector2:
	var p: Vector2 = pos.clamp(ARENA_MIN, ARENA_MAX)
	var en_base: Vector2 = _get_team_base("red" if tm == "blue" else "blue")
	var dv: Vector2 = p - en_base
	var min_d: float = BASE_SAFE_R + 0.6
	if dv.length_squared() < min_d * min_d:
		var nrm: Vector2 = dv.normalized() if dv.length_squared() > 0.001 else Vector2(-1.0 if tm == "blue" else 1.0, 0.0)
		p = (en_base + nrm * min_d).clamp(ARENA_MIN, ARENA_MAX)
	# Enforce 100% solid collision against ALL 3D buildings, towers, pillars, lantern pedestals, boulders & trees!
	return ArenaMap.clamp_pos_against_arena(p, 0.52, true)


func _steer_around_obstacles(pos: Vector2, move_dir: Vector2, prefer_sign: float = 1.0) -> Vector2:
	if move_dir.length_squared() < 0.001:
		return Vector2.ZERO
	if _static_obs_cache.is_empty():
		_static_obs_cache = ArenaMap.get_static_obstacles(true)
	var probe: Vector2 = pos + move_dir * 1.15
	var px: float = probe.x
	var py: float = probe.y
	for ob in _static_obs_cache:
		var op: Vector2 = ob["pos"] as Vector2
		var clear_r: float = float(ob["r"]) + 0.78
		if absf(px - op.x) > clear_r or absf(py - op.y) > clear_r:
			continue
		if probe.distance_squared_to(op) < clear_r * clear_r:
			var rad_out: Vector2 = (pos - op).normalized()
			var tang := Vector2(-rad_out.y, rad_out.x) * prefer_sign
			if tang.dot(move_dir) < 0.0:
				tang = -tang
			return (move_dir * 0.42 + tang * 0.85 + rad_out * 0.35).normalized()
	return move_dir


func _count_active_team_bot_mechs(tm: String) -> int:
	var c: int = 0
	for bid_v in _bots.keys():
		var bb: Dictionary = _bots[int(bid_v)] as Dictionary
		if bool(bb["al"]) and str(bb["tm"]) == tm and float(bb["mt"]) > 0.0:
			c += 1
	return c


func _step_gvg_simulation(dt: float) -> void:
	if not _gvg_active:
		return
	_vfx_budget_t += dt
	if _vfx_budget_t >= 1.0:
		_vfx_budget_t = 0.0
		_vfx_sent_window = 0
		_sfx_sent_window = 0
	_room_bot_scale_t += dt
	if _room_bot_scale_t >= 1.8:
		_room_bot_scale_t = 0.0
		_rescale_gvg_bots_to_room(false)

	if not _winner.is_empty():
		_restart_t -= dt
		if _restart_t <= 0.0:
			_start_or_reset_gvg(_gvg_bot_size)
		return

	# 1. Build O(1) SpatialGrid2D (Active non-spectator Humans + Server Bots — zero dead all_units array!)
	var _unused_units: Array[Dictionary] = []
	_sim_grid.clear()
	_sep_grid.clear()
	var blue_in_flag: int = 0
	var red_in_flag: int = 0
	var f_r2: float = FLAG_RADIUS * FLAG_RADIUS

	var now_sim_ms: int = Time.get_ticks_msec()
	for pid_v in _players.keys():
		var pid: int = int(pid_v)
		if bool(_player_spec.get(pid, false)) or bool(_player_lobby.get(pid, false)):
			continue # Spectators & Lobby players never contest flag & bots never target them!
		var pd: Dictionary = _players[pid] as Dictionary
		if float(pd.get("ifm", 0.0)) > 0.0:
			_is_peer_iframe_active(pid, now_sim_ms) # Auto-expire server-side ifm past 450ms window!
		var tm: String = str(_player_teams.get(pid, "blue"))
		var pos := Vector2(float(pd.get("x", 52.0)), float(pd.get("y", 52.0)))
		var al: bool = bool(pd.get("al", true))
		var stalled: bool = _is_peer_tab_stalled(pid, now_sim_ms)
		if stalled:
			# If mobile browser tab stays suspended > 3.8s, retreat character safely to own team base!
			if (now_sim_ms - int(_player_last_pkt_ms.get(pid, now_sim_ms))) > 3800 and not bool(_player_afk_warped.get(pid, false)):
				_player_afk_warped[pid] = true
				var safe_b: Vector2 = _get_team_base(tm)
				pd["x"] = safe_b.x; pd["y"] = safe_b.y
				_send_warp_to_base(pid, tm)
			continue
		if al:
			var own_b: Vector2 = _get_team_base(tm)
			var in_safe: bool = pos.distance_squared_to(own_b) <= BASE_SAFE_R * BASE_SAFE_R
			var h_rev: bool = (float(pd.get("aa", 0.0)) > 0.04 or float(pd.get("sa", 0.0)) > 0.04 or float(pd.get("ww", 0.0)) > 0.04)
			var hu_rec: Dictionary = {"uid": pid, "id": pid, "tm": tm, "pos": pos, "hp": int(pd.get("hp", 1000)), "mhp": maxi(1, int(pd.get("mhp", 1000))), "bot": false, "safe": in_safe, "van": float(pd.get("van", 0.0)) > 0.02, "bush_rev": h_rev}
			_sim_grid.insert_unit(hu_rec, tm)
			if pos.distance_squared_to(FLAG_POS) <= f_r2:
				if tm == "blue": blue_in_flag += 1
				else: red_in_flag += 1

	for bid_v in _bots.keys():
		var b: Dictionary = _bots[int(bid_v)] as Dictionary
		if bool(b["al"]):
			var bp: Vector2 = b["pos"] as Vector2
			var b_tm: String = str(b["tm"])
			var own_bb: Vector2 = _get_team_base(b_tm)
			var bu_rec: Dictionary = {
				"uid": int(b["id"]), "id": int(b["id"]), "tm": b_tm, "pos": bp,
				"hp": int(b["hp"]), "mhp": int(b["mhp"]), "bot": true,
				"safe": bp.distance_squared_to(own_bb) <= BASE_SAFE_R * BASE_SAFE_R,
				"van": float(b.get("vanish_t", 0.0)) > 0.0,
				"bush_rev": (float(b.get("aa", 0.0)) > 0.04 or float(b.get("sa", 0.0)) > 0.04 or float(b.get("ww", 0.0)) > 0.04),
			}
			_sim_grid.insert_unit(bu_rec, b_tm)
			if bp.distance_squared_to(FLAG_POS) <= f_r2:
				if b_tm == "blue": blue_in_flag += 1
				else: red_in_flag += 1

	# 2. Single Central Flag Capture + Score Tick
	_flag_contested = (blue_in_flag > 0 and red_in_flag > 0)
	if not _flag_contested:
		if blue_in_flag > 0:
			var rate_b: float = minf(34.0, 15.0 + float(blue_in_flag - 1) * 4.0)
			_flag_prog = minf(100.0, _flag_prog + rate_b * dt)
			if _flag_owner == "red" and _flag_prog >= 0.0:
				_flag_owner = "neutral"
			if _flag_prog >= 100.0:
				_flag_owner = "blue"
		elif red_in_flag > 0:
			var rate_r: float = minf(34.0, 15.0 + float(red_in_flag - 1) * 4.0)
			_flag_prog = maxf(-100.0, _flag_prog - rate_r * dt)
			if _flag_owner == "blue" and _flag_prog <= 0.0:
				_flag_owner = "neutral"
			if _flag_prog <= -100.0:
				_flag_owner = "red"

	if _flag_owner == "blue":
		_blue_score = minf(WIN_SCORE, _blue_score + 2.0 * dt)
	elif _flag_owner == "red":
		_red_score = minf(WIN_SCORE, _red_score + 2.0 * dt)

	_match_time = maxf(0.0, _match_time - dt)
	if _blue_score >= WIN_SCORE:
		_winner = "blue"; _restart_t = RESTART_DELAY; return
	elif _red_score >= WIN_SCORE:
		_winner = "red"; _restart_t = RESTART_DELAY; return
	elif _match_time <= 0.0:
		_winner = "blue" if _blue_score > _red_score else ("red" if _red_score > _blue_score else "draw")
		_restart_t = RESTART_DELAY
		return

	# 3. Tick All 5-Role Equalized Lv.20/+0 Server Bots (Alternate Blue/Red order every tick -> 100% fair VFX & combat priority!)
	var bkeys: Array = _bots.keys()
	_bot_tick_flip = not _bot_tick_flip
	if _bot_tick_flip:
		bkeys.reverse()
	for bid_v in bkeys:
		var b: Dictionary = _bots[int(bid_v)] as Dictionary
		_tick_single_bot(b, _unused_units, dt)

	# 4. O(N) Symmetric SpatialGrid2D Soft Separation (zero per-bot Dict allocs!)
	var sep_bots: Array[Dictionary] = []
	for bid_s in _bots.keys():
		var bs: Dictionary = _bots[int(bid_s)] as Dictionary
		if bool(bs["al"]):
			bs["uid"] = int(bs["id"])
			_sep_grid.insert_unit(bs, str(bs["tm"]))
			sep_bots.append(bs)
	var sep_push_scale: float = minf(0.4, dt * 5.0)
	_sep_upd_bots.clear()
	_sep_upd_pos.clear()
	for ba in sep_bots:
		var id_a: int = int(ba["id"])
		var pa: Vector2 = ba["pos"] as Vector2
		var push_acc := Vector2.ZERO
		var moved_a: bool = false
		_sep_grid.query_separation_neighbors(pa, 1.45, _sep_scratch)
		for bb_v in _sep_scratch:
			var bb: Dictionary = bb_v as Dictionary
			var id_b: int = int(bb["id"])
			if id_b == id_a:
				continue
			var pb: Vector2 = bb["pos"] as Vector2
			var dv: Vector2 = pb - pa
			if absf(dv.x) > 1.35 or absf(dv.y) > 1.35:
				continue
			var d2: float = dv.length_squared()
			if d2 < 1.35 * 1.35:
				var d: float = sqrt(d2)
				var nrm: Vector2 = (dv / d) if d2 > 0.0001 else Vector2(1.0 if id_a < id_b else -1.0, 0.0)
				push_acc -= nrm * ((1.35 - d) * sep_push_scale)
				moved_a = true
		if moved_a:
			_sep_upd_bots.append(ba)
			_sep_upd_pos.append(_clamp_outside_enemy_base(pa + push_acc.limit_length(0.65), str(ba["tm"])))
	for si in range(_sep_upd_bots.size()):
		(_sep_upd_bots[si] as Dictionary)["pos"] = _sep_upd_pos[si]


func _tick_single_bot(b: Dictionary, all_units: Array[Dictionary], dt: float) -> void:
	if not bool(b["al"]):
		b["respawn_t"] = float(b["respawn_t"]) - dt
		if float(b["respawn_t"]) <= 0.0:
			var base: Vector2 = _get_team_base(str(b["tm"]))
			var a: float = _rng.randf_range(0.0, TAU)
			b["pos"] = (base + Vector2(cos(a), sin(a)) * _rng.randf_range(0.8, 2.5)).clamp(ARENA_MIN, ARENA_MAX)
			b["hp"] = int(b["mhp"])
			b["sh"] = 0.0
			b["al"] = true
			b["cast_t"] = 0.0
			b["st"] = 0.0; b["sl"] = 0.0; b["ab"] = 0.0; b["ah"] = 0.0; b["vanish_t"] = 0.0; b["fortress_t"] = 0.0
			b["dash_t"] = 0.0; b["stand_left"] = 0.0; b["sprint_t"] = 0.0; b["anchor_t"] = 0.0; b["cc_imm_t"] = 0.0
			b["pull_t"] = 0.0; b["pull_imm_t"] = 0.0; b["burst_win_d"] = 0.0
			b["recent_skills"] = {}; b["focus_hits"] = []; b["recent_healers"] = {}
			b["iframe_t"] = 2.5
		return

	b["iframe_t"] = maxf(0.0, float(b["iframe_t"]) - dt)
	b["atk_cd"] = maxf(0.0, float(b["atk_cd"]) - dt)
	var qe_b_m: float = 1.10 if float(b.get("aura_grace_t", 0.0)) > 0.0 else 1.0
	b["q_cd"] = maxf(0.0, float(b.get("q_cd", 0.0)) - dt * qe_b_m)
	b["sk_cd"] = maxf(0.0, float(b["sk_cd"]) - dt * qe_b_m)
	b["dash_cd"] = maxf(0.0, float(b["dash_cd"]) - dt)
	b["pot_cd"] = maxf(0.0, float(b["pot_cd"]) - dt)
	b["heal_cd"] = maxf(0.0, float(b["heal_cd"]) - dt)
	b["hat_cd"] = maxf(0.0, float(b["hat_cd"]) - dt)
	b["pull_imm_t"] = maxf(0.0, float(b.get("pull_imm_t", 0.0)) - dt)
	b["vanish_t"] = maxf(0.0, float(b["vanish_t"]) - dt)
	b["fortress_t"] = maxf(0.0, float(b["fortress_t"]) - dt)
	b["aa"] = maxf(0.0, float(b["aa"]) - dt)
	b["sa"] = maxf(0.0, float(b["sa"]) - dt)
	b["ww"] = maxf(0.0, float(b["ww"]) - dt)
	b["st"] = maxf(0.0, float(b["st"]) - dt)
	b["sl"] = maxf(0.0, float(b["sl"]) - dt)
	b["ab"] = maxf(0.0, float(b.get("ab", 0.0)) - dt)
	b["ah"] = maxf(0.0, float(b.get("ah", 0.0)) - dt)
	b["buff_ls_t"] = maxf(0.0, float(b.get("buff_ls_t", 0.0)) - dt)
	b["buff_ref_t"] = maxf(0.0, float(b.get("buff_ref_t", 0.0)) - dt)
	b["buff_fr_t"] = maxf(0.0, float(b.get("buff_fr_t", 0.0)) - dt)
	b["buff_bst_t"] = maxf(0.0, float(b.get("buff_bst_t", 0.0)) - dt)
	b["aura_blood_t"] = maxf(0.0, float(b.get("aura_blood_t", 0.0)) - dt)
	b["aura_aegis_t"] = maxf(0.0, float(b.get("aura_aegis_t", 0.0)) - dt)
	b["aura_haste_t"] = maxf(0.0, float(b.get("aura_haste_t", 0.0)) - dt)
	b["aura_grace_t"] = maxf(0.0, float(b.get("aura_grace_t", 0.0)) - dt)
	b["aura_bastion_t"] = maxf(0.0, float(b.get("aura_bastion_t", 0.0)) - dt)
	# Smooth Ease-Out Pull Slide on Server Bots (every human sees bots dragged smoothly, ZERO 1-frame warp!)
	if float(b.get("pull_t", 0.0)) > 0.0:
		var next_pt_b: float = maxf(0.0, float(b["pull_t"]) - dt)
		b["pull_t"] = next_pt_b
		var p_dur_b2: float = maxf(0.08, float(b.get("pull_dur", 0.38)))
		var prog_b: float = clampf(1.0 - next_pt_b / p_dur_b2, 0.0, 1.0)
		var ease_b: float = 1.0 - (1.0 - prog_b) * (1.0 - prog_b)
		b["pos"] = _clamp_outside_enemy_base((b.get("pull_from", b["pos"]) as Vector2).lerp(b.get("pull_to", b["pos"]) as Vector2, ease_b), str(b["tm"]))
	b["stand_left"] = maxf(0.0, float(b.get("stand_left", 0.0)) - dt)
	b["sprint_t"] = maxf(0.0, float(b.get("sprint_t", 0.0)) - dt)
	b["anchor_t"] = maxf(0.0, float(b.get("anchor_t", 0.0)) - dt)
	b["cc_imm_t"] = maxf(0.0, float(b.get("cc_imm_t", 0.0)) - dt)
	if float(b.get("cc_dr_t", 0.0)) > 0.0:
		b["cc_dr_t"] = maxf(0.0, float(b["cc_dr_t"]) - dt)
		if float(b["cc_dr_t"]) <= 0.0:
			b["cc_dr_stack"] = 0
	b["chest_cd"] = maxf(0.0, float(b.get("chest_cd", 0.0)) - dt)
	b["combat_t"] = maxf(0.0, float(b.get("combat_t", 0.0)) - dt)
	if float(b["aa"]) > 0.02 or float(b["sa"]) > 0.02 or float(b["ww"]) > 0.02:
		b["combat_t"] = maxf(float(b["combat_t"]), 2.5)
	b["ls_sec"] = maxf(0.0, float(b.get("ls_sec", 0.0)) - float(b["mhp"]) * 0.08 * dt)
	if float(b.get("hz_ticks", 0)) > 0:
		b["hz_t"] = float(b.get("hz_t", 0.0)) - dt
		if float(b["hz_t"]) <= 0.0:
			b["hz_ticks"] = int(b["hz_ticks"]) - 1
			b["hz_t"] = 1.05
			var hz_p: Vector2 = b.get("hz_pos", b["pos"]) as Vector2
			_apply_ally_heal_at(str(b["tm"]), hz_p, 4.2, 0.075, int(b["id"]))
	_try_bot_cast_chest_skill(b, all_units)
	if float(b["mt"]) > 0.0:
		b["mt"] = maxf(0.0, float(b["mt"]) - dt)
		if float(b["mt"]) <= 0.0:
			b["mech_sh"] = 0.0
			b["mech_sh_max"] = 0.0
	# NOTE: ZERO free passive mech_g tick! Bots earn Mech [R] ONLY by fighting, 100% equal to real players!

	var pos: Vector2 = b["pos"] as Vector2
	var tm: String = str(b["tm"])
	var own_base: Vector2 = _get_team_base(tm)
	if pos.distance_to(own_base) <= BASE_SAFE_R and int(b["hp"]) < int(b["mhp"]):
		b["hp"] = mini(int(b["mhp"]), int(b["hp"]) + int(round(float(b["mhp"]) * 0.12 * dt)))

	b["mv"] = false
	if float(b["st"]) > 0.0 or float(b.get("pull_t", 0.0)) > 0.0:
		return

	var role: String = str(b["role"])
	var hp_r: float = float(b["hp"]) / float(maxi(1, int(b["mhp"])))
	var in_mech: bool = float(b["mt"]) > 0.0
	var cd_m: float = float(b.get("cd_mult", 1.0))

	# Human-like Heal Potion when < 40% HP (+24% HP, PvP CD 20s equal to humans!)
	if hp_r < 0.40 and float(b["pot_cd"]) <= 0.0:
		b["pot_cd"] = 20.0
		b["hp"] = mini(int(b["mhp"]), int(b["hp"]) + int(round(float(b["mhp"]) * 0.24)))
		_relay_vfx_limited(int(b["id"]), "heal_pulse", pos, pos, 1.6, "4cf088", in_mech, "Vitality Potion")

	# NOTE: Healer bots cast Sanctuary Circle via `_try_bot_cast_chest_skill` (`herbal_coat` 18s CD) + `medic_stride` boots — NO duplicate free `heal_cd` circle!

	# Find best visible enemy target via SpatialGrid2D (skip vanished, base-safe & enemies hidden in Ambush Bushes!)
	var my_bush_b: int = ArenaMap.get_ambush_bush_index(pos)
	var best_e: Dictionary = {}
	var best_score: float = 9999.0
	var near_enemies: Array[Dictionary] = _sim_grid.query_enemies_in_box(pos, 24.0, tm)
	var flag_r_bonus2: float = (FLAG_RADIUS + 2.0) * (FLAG_RADIUS + 2.0)
	for u in near_enemies:
		if bool(u.get("safe", false)) or bool(u.get("van", false)) or not _is_unit_rec_alive(u):
			continue
		var up: Vector2 = u["pos"] as Vector2
		var d2_e: float = pos.distance_squared_to(up)
		if d2_e > 576.0:
			continue
		var d: float = sqrt(d2_e)
		var u_bush: int = ArenaMap.get_ambush_bush_index(up)
		if u_bush >= 0 and not bool(u.get("bush_rev", false)) and u_bush != my_bush_b and d > ArenaMap.AMBUSH_REVEAL_PROX:
			continue
		var sc: float = d
		if float(u["hp"]) / float(u["mhp"]) < 0.40:
			sc -= 3.2
		if up.distance_squared_to(FLAG_POS) <= flag_r_bonus2:
			sc -= 2.4
		if sc < best_score:
			best_score = sc
			best_e = u

	# Human-like Mech [R] Transform: triggers in active combat/near flag & caps active team Mechs to <= 5 so Mechs pace naturally!
	b["mech_think_t"] = maxf(0.0, float(b.get("mech_think_t", 0.0)) - dt)
	if not in_mech and float(b["mech_g"]) >= 100.0 and float(b["mech_think_t"]) <= 0.0:
		var near_fight: bool = (not best_e.is_empty() and pos.distance_to(best_e["pos"] as Vector2) <= 12.5) or (pos.distance_to(FLAG_POS) <= FLAG_RADIUS + 4.5)
		if near_fight and _count_active_team_bot_mechs(tm) < MAX_BOT_MECHS_PER_TEAM:
			b["mech_g"] = 0.0
			b["mt"] = MECH_DUR_SEC
			var msh_pct_b: float = float(MechReg.get_mech(str(b["mid"])).get("shield_pct", MECH_SHIELD_PCT))
			var msh_val_b: float = float(b["mhp"]) * msh_pct_b
			b["mech_sh"] = msh_val_b
			b["mech_sh_max"] = msh_val_b
			in_mech = true
			_relay_vfx_limited(int(b["id"]), "mech_burst", pos, pos, 3.2, str(b["col"]), true, "MECH OVERDRIVE")
			_broadcast_sfx_ev(int(b["id"]), "mech_transform", pos)
		else:
			b["mech_think_t"] = _rng.randf_range(0.6, 1.8)

	b["strafe_t"] = float(b["strafe_t"]) - dt
	if float(b["strafe_t"]) <= 0.0:
		b["strafe_t"] = _rng.randf_range(1.1, 2.4)
		b["strafe_dir"] = -float(b["strafe_dir"])

	var out_of_fight_march: float = 1.0 # Removed hidden +22% bot march speed -> fair 1:1 with players
	var is_talisman_on: bool = float(b.get("buff_fr_t", 0.0)) > 0.0
	var has_haste_aura: bool = (not is_talisman_on) and float(b.get("aura_haste_t", 0.0)) > 0.0
	var is_pirate_on: bool = float(b.get("buff_ls_t", 0.0)) > 0.0
	var has_blood_aura: bool = (not is_pirate_on) and float(b.get("aura_blood_t", 0.0)) > 0.0
	var spd_aura_add: float = 0.10 if is_talisman_on else (0.08 if has_haste_aura else 0.0)
	var breeze_add: float = 0.15 if (float(b.get("combat_t", 0.0)) <= 0.0 and ArenaMap.is_on_breeze_trail(pos)) else 0.0
	var eff_spd: float = float(b["spd"]) * out_of_fight_march * (MECH_SPD_MULT if in_mech else 1.0) * (1.0 + (float(b.get("sprint_add", 0.0)) if float(b.get("sprint_t", 0.0)) > 0.0 else 0.0) + (0.40 if float(b["vanish_t"]) > 0.0 else 0.0) + spd_aura_add + breeze_add) * (0.62 if float(b["sl"]) > 0.0 else 1.0)
	var bot_apen_b: float = 0.32 if is_talisman_on else (0.14 if has_haste_aura else 0.0)
	var atk_rng: float = float(b["rng"]) * (1.10 if in_mech else 1.0)
	var eff_dmg: float = float(b["dmg"]) * (MECH_DMG_MULT if in_mech else 1.0) * (1.08 if is_pirate_on else 1.0) * PVP_DMG_SCALE

	# Resolve Pending Bot 0.55s Red Telegraph Windup! (Players can Dash out -> Perfect Dodge, or Stun/Hook bot to INTERRUPT!)
	if float(b.get("cast_t", 0.0)) > 0.0:
		b["cast_t"] = float(b["cast_t"]) - dt
		if float(b["cast_t"]) <= 0.0:
			var c_pos: Vector2 = b.get("cast_pos", pos) as Vector2
			var c_rad: float = float(b.get("cast_rad", 3.2))
			var c_dmg: float = float(b.get("cast_dmg", eff_dmg))
			b["sa"] = 0.48
			var hit_cnt_b: int = 0
			var e_ah_on: bool = is_pirate_on or has_blood_aura
			var e_ah_sec: float = (3.5 if is_pirate_on else 2.6) if e_ah_on else 0.0
			if role == "tank":
				_relay_vfx_limited(int(b["id"]), "earth_shatter", pos, pos, c_rad, str(b["col"]), in_mech, "Cataclysm Quake")
				var aoe_r2_t: float = (c_rad + 0.35) * (c_rad + 0.35)
				for u2 in _sim_grid.query_enemies_in_box(pos, c_rad + 0.4, tm):
					if not bool(u2.get("safe", false)) and pos.distance_squared_to(u2["pos"] as Vector2) <= aoe_r2_t:
						_apply_damage_to_unit(int(b["id"]), tm, int(u2["id"]), c_dmg * 1.25, false, "stun", 0.65, Vector2(-999.0, -999.0), bot_apen_b, "hammer_e", true, true, e_ah_sec)
						hit_cnt_b += 1
						if hit_cnt_b >= 6: break
			elif role == "assassin":
				b["ww"] = 0.72
				_relay_vfx_limited(int(b["id"]), "whirlwind", pos, pos, c_rad, str(b["col"]), in_mech, "Bloodstorm Cyclone")
				var aoe_r2_a: float = (c_rad + 0.35) * (c_rad + 0.35)
				for u2 in _sim_grid.query_enemies_in_box(pos, c_rad + 0.4, tm):
					if not bool(u2.get("safe", false)) and pos.distance_squared_to(u2["pos"] as Vector2) <= aoe_r2_a:
						var cr_a: bool = _rng.randf() < float(b["crit"])
						_apply_damage_to_unit(int(b["id"]), tm, int(u2["id"]), c_dmg * (1.32 if cr_a else 1.0) * 1.25, cr_a, "anti_heal" if e_ah_on else "none", e_ah_sec, Vector2(-999.0, -999.0), bot_apen_b, "cutlass_e", true, false, e_ah_sec)
						hit_cnt_b += 1
						if hit_cnt_b >= 6: break
			elif role == "hook":
				var hook_los_c: Dictionary = ArenaMap.raycast_obstacles(pos, c_pos, 0.14, true)
				if bool(hook_los_c["hit"]):
					# Hook clanged into a solid Cover Pillar or 3D Tree!
					_relay_vfx_limited(int(b["id"]), "chain_pull", pos, hook_los_c["pos"] as Vector2, 1.4, "b8c2d8", in_mech, "Soul Chain Hook")
				else:
					_relay_vfx_limited(int(b["id"]), "chain_pull", pos, c_pos, 2.1, str(b["col"]), in_mech, "Soul Chain Hook")
					var hk_r2: float = (c_rad + 0.45) * (c_rad + 0.45)
					for u2 in _sim_grid.query_enemies_in_box(c_pos, c_rad + 0.5, tm):
						if not bool(u2.get("safe", false)) and _is_unit_rec_alive(u2) and c_pos.distance_squared_to(u2["pos"] as Vector2) <= hk_r2:
							if bool(ArenaMap.raycast_obstacles(pos, u2["pos"] as Vector2, 0.14, true)["hit"]):
								continue
							var pull_dst_b: Vector2 = pos + ((u2["pos"] as Vector2) - pos).normalized() * 1.55
							_apply_damage_to_unit(int(b["id"]), tm, int(u2["id"]), c_dmg * 1.18, false, "slow", 0.65, pull_dst_b, bot_apen_b, "harpoon_e", false, false, e_ah_sec, 5.0)
							hit_cnt_b += 1
							break
			elif role == "marksman":
				_relay_vfx_limited(int(b["id"]), "grenade_lob", pos, c_pos, c_rad, str(b["col"]), in_mech, "Rune Grenade")
				var gr_r2: float = (c_rad + 0.35) * (c_rad + 0.35)
				for u2 in _sim_grid.query_enemies_in_box(c_pos, c_rad + 0.4, tm):
					if not bool(u2.get("safe", false)) and c_pos.distance_squared_to(u2["pos"] as Vector2) <= gr_r2:
						var cr_m: bool = _rng.randf() < float(b["crit"])
						_apply_damage_to_unit(int(b["id"]), tm, int(u2["id"]), c_dmg * (1.32 if cr_m else 1.0) * 1.22, cr_m, "slow", 1.1, Vector2(-999.0, -999.0), bot_apen_b, "rifle_e", true, false, e_ah_sec)
						hit_cnt_b += 1
						if hit_cnt_b >= 6: break
			else:
				_relay_vfx_limited(int(b["id"]), "vortex", pos, c_pos, c_rad, str(b["col"]), in_mech, "Void Vortex")
				var vx_r2: float = (c_rad + 0.35) * (c_rad + 0.35)
				for u2 in _sim_grid.query_enemies_in_box(c_pos, c_rad + 0.4, tm):
					if not bool(u2.get("safe", false)) and c_pos.distance_squared_to(u2["pos"] as Vector2) <= vx_r2:
						_apply_damage_to_unit(int(b["id"]), tm, int(u2["id"]), c_dmg * 1.12, false, "slow", 1.2, Vector2(-999.0, -999.0), bot_apen_b, "staff_e", true, false, e_ah_sec)
						hit_cnt_b += 1
						if hit_cnt_b >= 6: break
			if hit_cnt_b > 0:
				_bot_chest_lifesteal(b, c_dmg * 1.2)
		return

	var move_dir := Vector2.ZERO
	if hp_r < 0.26 and role != "tank":
		move_dir = (own_base - pos).normalized()
		if float(b["dash_cd"]) <= 0.0:
			_bot_use_boots(b, move_dir, 3.0, cd_m, all_units)
	elif not best_e.is_empty():
		var epos: Vector2 = best_e["pos"] as Vector2
		var dv: Vector2 = epos - pos
		var dist: float = dv.length()
		var dir_e: Vector2 = (dv / maxf(0.001, dist))
		b["f"] = dir_e.angle()
		var perp := Vector2(-dir_e.y, dir_e.x) * float(b["strafe_dir"])
		var los_clear: bool = true
		if role in ["marksman", "healer", "hook"]:
			los_clear = not bool(ArenaMap.raycast_obstacles(pos, epos, 0.14, true)["hit"])

		if role in ["marksman", "healer"]:
			if not los_clear:
				# Solid pillar/tree blocks Line of Sight -> strafe sideways around cover to get a clean shot!
				move_dir = (perp * 0.85 + dir_e * 0.45).normalized()
			elif dist < atk_rng * 0.58:
				move_dir = (-dir_e * 0.75 + perp * 0.65).normalized()
			elif dist > atk_rng * 0.92:
				move_dir = (dir_e * 0.80 + perp * 0.35).normalized()
			else:
				move_dir = perp * 0.75
		else:
			if dist > atk_rng * 0.85:
				move_dir = (dir_e * 0.85 + perp * 0.25).normalized()
				if dist > 4.2 and dist < 8.2 and float(b["dash_cd"]) <= 0.0 and bool(b.get("boot_dash", false)):
					_bot_use_boots(b, dir_e, 2.8, cd_m, all_units)
			else:
				move_dir = perp * 0.45
				# Iron Anchor Boots (non-dash Tank): plant anchor in melee when pressured, exactly like humans
				if str(b.get("boot_eff", "")) == "iron_anchor" and float(b["dash_cd"]) <= 0.0 and hp_r < 0.75:
					_bot_use_boots(b, dir_e, 0.0, cd_m, all_units)

		# 1) Cast Role Signature E Ultimate with 0.55s Readable Red Ground Telegraph (~8.2..11.2s CD)
		if float(b["sk_cd"]) <= 0.0 and dist <= maxf(atk_rng + 1.5, 4.8) and (role != "hook" or los_clear):
			b["sk_cd"] = _rng.randf_range(8.2, 11.2) * cd_m
			if not in_mech:
				b["mech_g"] = minf(100.0, float(b["mech_g"]) + MECH_GAIN_SKILL)
			var c_center: Vector2 = pos if role in ["tank", "assassin"] else epos
			var c_rad_s: float = 3.4 if role == "tank" else (2.9 if role == "assassin" else (2.0 if role == "hook" else (3.2 if role == "marksman" else 3.1)))
			b["cast_t"] = 0.55
			b["cast_pos"] = c_center
			b["cast_rad"] = c_rad_s
			b["cast_dmg"] = eff_dmg * (1.18 if is_talisman_on else 1.0)
			_broadcast_telegraph(int(b["id"]), tm, role, c_center, c_rad_s, 0.55)
		# 2) Cast Fast Role Q Skill (~4.8..6.2s CD) so BOTH Blue & Red fighters visibly unleash real 3D skills!
		elif float(b.get("q_cd", 0.0)) <= 0.0 and dist <= maxf(atk_rng + 1.1, 3.8) and (role != "marksman" or los_clear):
			b["q_cd"] = _rng.randf_range(4.8, 6.2) * cd_m
			b["sa"] = 0.42
			if not in_mech:
				b["mech_g"] = minf(100.0, float(b["mech_g"]) + MECH_GAIN_SKILL * 0.75)
			var q_dmg: float = eff_dmg * 1.16 * (1.18 if is_talisman_on else 1.0)
			_bot_chest_lifesteal(b, q_dmg)
			if role == "tank":
				_relay_vfx_limited(int(b["id"]), "crescent_q", pos, pos + dir_e * 2.8, 2.9, str(b["col"]), in_mech, "Judgment Smash")
				_apply_damage_to_unit(int(b["id"]), tm, int(best_e["id"]), q_dmg, false, "slow", 0.75, Vector2(-999.0, -999.0), bot_apen_b, "hammer_q", true)
			elif role == "assassin":
				var lunge_d: float = minf(1.55, maxf(0.0, dist - 1.15))
				var dst_lg: Vector2 = _clamp_outside_enemy_base(ArenaMap.clamp_pos_against_arena(pos + dir_e * lunge_d, 0.52, true), tm)
				if lunge_d > 0.1:
					# Smooth 0.14s lunge slide instead of 1-frame teleport!
					b["pull_from"] = pos; b["pull_to"] = dst_lg; b["pull_dur"] = 0.14; b["pull_t"] = 0.14
				_relay_vfx_limited(int(b["id"]), "crescent_q", dst_lg, dst_lg + dir_e * 2.9, 3.0, str(b["col"]), in_mech, "Crimson Crescent")
				var cr_q: bool = _rng.randf() < float(b["crit"])
				_apply_damage_to_unit(int(b["id"]), tm, int(best_e["id"]), q_dmg * (1.28 if cr_q else 1.0), cr_q, "anti_heal" if (is_pirate_on or has_blood_aura) else "none", 3.5 if is_pirate_on else (2.6 if has_blood_aura else 0.0), Vector2(-999.0, -999.0), bot_apen_b, "cutlass_q", false)
			elif role == "hook":
				_relay_vfx_limited(int(b["id"]), "tomb_seal", epos, epos, 2.4, str(b["col"]), in_mech, "Tomb Seal")
				_apply_damage_to_unit(int(b["id"]), tm, int(best_e["id"]), q_dmg, false, "slow", 0.85, Vector2(-999.0, -999.0), bot_apen_b, "harpoon_q", true)
			elif role == "marksman":
				var rail_end: Vector2 = pos + dir_e * 7.8
				var rail_rc: Dictionary = ArenaMap.raycast_obstacles(pos, rail_end, 0.12, true)
				if bool(rail_rc["hit"]):
					rail_end = rail_rc["pos"] as Vector2
				_relay_vfx_limited(int(b["id"]), "rail_shot", pos, rail_end, 1.15, str(b["col"]), in_mech, "Silver Railshot")
				# Type A Piercing Sniper Railshot: cap 5 targets, 100/90/85/80/80% falloff + 20% Armor Pen!
				var rail_cands: Array[Dictionary] = []
				var rail_seg: Vector2 = rail_end - pos
				var rail_l2: float = maxf(0.01, rail_seg.length_squared())
				var rail_mid: Vector2 = (pos + rail_end) * 0.5
				for u_r in _sim_grid.query_enemies_in_box(rail_mid, 5.2, tm):
					if not bool(u_r.get("safe", false)):
						var up_r: Vector2 = u_r["pos"] as Vector2
						var t_pr: float = clampf((up_r - pos).dot(rail_seg) / rail_l2, 0.0, 1.0)
						var closest_r: Vector2 = pos + rail_seg * t_pr
						if up_r.distance_squared_to(closest_r) <= 1.05 * 1.05:
							rail_cands.append({"u": u_r, "d2": pos.distance_squared_to(up_r)})
				rail_cands.sort_custom(func(a: Dictionary, bb: Dictionary) -> bool: return float(a["d2"]) < float(bb["d2"]))
				var rail_falloff_b: Array[float] = [1.0, 0.82, 0.72, 0.60]
				for ri_b in range(mini(4, rail_cands.size())):
					var u_hit: Dictionary = rail_cands[ri_b]["u"] as Dictionary
					var rail_ap_tot: float = minf(0.45, bot_apen_b + (0.16 if ri_b <= 1 else 0.08))
					_apply_damage_to_unit(int(b["id"]), tm, int(u_hit["id"]), q_dmg * rail_falloff_b[ri_b], false, "slow", 0.90, Vector2(-999.0, -999.0), rail_ap_tot, "rifle_q", true)
			else:
				_relay_vfx_limited(int(b["id"]), "lightning_strike", epos, epos, 2.7, str(b["col"]), in_mech, "Crimson Thunder")
				_apply_damage_to_unit(int(b["id"]), tm, int(best_e["id"]), q_dmg, false, "slow", 0.80, Vector2(-999.0, -999.0), bot_apen_b, "staff_q", true)
		# 3) Normal Attack with Visible Slash / Shot VFX for ALL 5 Roles! (Ranged shots respect solid cover LOS!)
		elif float(b["atk_cd"]) <= 0.0 and dist <= atk_rng + 0.45 and (not (role in ["marksman", "healer"]) or los_clear):
			var aspd_b_m: float = 1.28 if is_talisman_on else (1.12 if has_haste_aura else 1.0)
			b["atk_cd"] = float(b["atk_cd_base"]) / aspd_b_m
			b["aa"] = 0.36
			b["stand_left"] = float(b.get("stand_time", 0.12)) # Same post-attack stand-still as human players!
			if not in_mech:
				var mg_na_m: float = 1.20 if float(b.get("aura_grace_t", 0.0)) > 0.0 else 1.0
				b["mech_g"] = minf(100.0, float(b["mech_g"]) + MECH_GAIN_NA * mg_na_m)
			var is_cr: bool = _rng.randf() < float(b["crit"])
			var dmg_na: float = eff_dmg * (1.35 if is_cr else 1.0)
			var na_ah_on: bool = is_pirate_on or has_blood_aura
			_apply_damage_to_unit(int(b["id"]), tm, int(best_e["id"]), dmg_na, is_cr, "anti_heal" if na_ah_on else "none", (3.5 if is_pirate_on else 2.6) if na_ah_on else 0.0, Vector2(-999.0, -999.0), bot_apen_b, "auto_" + str(b.get("w", "cutlass")), false)
			var na_sfx: String = "sword_na" if role == "assassin" else ("hammer_na" if role == "tank" else ("scythe_na" if role == "hook" else ("rifle_na" if role == "marksman" else "staff_na")))
			_broadcast_sfx_ev(int(b["id"]), na_sfx, pos)
			if na_ah_on:
				_bot_chest_lifesteal(b, dmg_na) # V4 Blood Frenzy OR Ally Blood Pact lifesteal!
			if role == "marksman":
				_relay_vfx_limited(int(b["id"]), "rifle_shot", pos, epos, 1.4, str(b["col"]), in_mech)
			elif role == "healer":
				_relay_vfx_limited(int(b["id"]), "rifle_shot", pos, epos, 1.35, str(b["col"]), in_mech)
			else:
				_relay_vfx_limited(int(b["id"]), "slash_arc", pos, pos + dir_e * 1.8, 1.85, str(b["col"]), in_mech)
	else:
		var goal: Vector2 = FLAG_POS + (b["flank_off"] as Vector2) * (0.45 if role == "tank" else 0.95)
		var dv_g: Vector2 = goal - pos
		if dv_g.length() > 1.2:
			move_dir = dv_g.normalized()
			b["f"] = move_dir.angle()

	if float(b.get("dash_t", 0.0)) > 0.0:
		# Smooth 0.30s dash slide (ZERO 1-frame teleport), wall-slides against towers/trees like humans
		var d_dt: float = minf(dt, float(b["dash_t"]))
		b["dash_t"] = maxf(0.0, float(b["dash_t"]) - dt)
		b["pos"] = _clamp_outside_enemy_base((b["pos"] as Vector2) + (b["dash_v"] as Vector2) * d_dt, tm)
		b["mv"] = true
	elif move_dir.length_squared() > 0.01 and float(b.get("stand_left", 0.0)) <= 0.0:
		var steered_dir: Vector2 = _steer_around_obstacles(pos, move_dir, float(b.get("strafe_dir", 1.0)))
		b["pos"] = _clamp_outside_enemy_base(pos + steered_dir * eff_spd * dt, tm)
		b["mv"] = true


func _bot_use_boots(b: Dictionary, dir: Vector2, dist: float, cd_m: float, _all_units: Array[Dictionary]) -> void:
	## 1:1 Human Boots Rules for Bots: ONLY dash boots can dash (smooth 0.30s slide + i-frame), non-dash boots use their real effect!
	var eff: String = str(b.get("boot_eff", ""))
	var pos: Vector2 = b["pos"] as Vector2
	var tm: String = str(b["tm"])
	var bid: int = int(b["id"])
	var mhp_f: float = float(maxi(1, int(b["mhp"])))
	var in_m: bool = float(b["mt"]) > 0.0
	if eff == "medic_stride":
		# Saint Stride: cleanse slow + 45% sprint 3.2s + heal self & nearby allies 11% + 0.22s PvP guard iframe
		b["dash_cd"] = 10.2 * cd_m
		b["iframe_t"] = maxf(float(b.get("iframe_t", 0.0)), 0.22)
		b["sprint_t"] = 3.2
		b["sprint_add"] = 0.45
		b["sl"] = 0.0
		_apply_ally_heal_at(tm, pos, 4.2, 0.11, bid)
		_relay_vfx_limited(bid, "heal_pulse", pos, pos, 4.2, "48fa94", in_m, "Saint Stride")
		return
	if eff == "iron_anchor":
		# Iron Anchor: 11% shield + 20% DR 2.5s + 3.0s CC/Pull immunity (halved for ranged!) + 0.22s PvP guard iframe
		var is_rng_ab: bool = str(b.get("w", "")) in ["steam_rifle", "tide_staff"]
		b["dash_cd"] = 11.5 * cd_m
		b["iframe_t"] = maxf(float(b.get("iframe_t", 0.0)), 0.22)
		b["sh"] = minf(mhp_f * 0.35, float(b["sh"]) + mhp_f * (0.055 if is_rng_ab else 0.11))
		b["anchor_t"] = 2.5
		b["cc_imm_t"] = 1.5 if is_rng_ab else 3.0
		b["pull_imm_t"] = maxf(float(b.get("pull_imm_t", 0.0)), 1.5 if is_rng_ab else 3.0)
		b["st"] = 0.0
		b["sl"] = 0.0
		_relay_vfx_limited(bid, "anchor_seal", pos, pos, 2.35, "dbebff", in_m, "Iron Anchor")
		return
	if not bool(b.get("boot_dash", false)) or dist <= 0.0 or dir.length_squared() < 0.001:
		return
	b["dash_cd"] = 10.2 * cd_m
	var d_len: float = minf(dist, float(b.get("boot_dist", dist)))
	var dn: Vector2 = dir.normalized()
	b["dash_t"] = 0.30
	b["dash_v"] = dn * (d_len / 0.30)
	b["iframe_t"] = maxf(float(b["iframe_t"]), float(b.get("boot_ifr", 0.34)) + 0.08)
	b["stand_left"] = 0.0
	if eff == "dash_sprint":
		b["sprint_t"] = 2.0
		b["sprint_add"] = 0.30
		_relay_vfx_limited(bid, "dash_burst", pos, pos + dn * d_len, 1.65, "70f2ff", in_m)
	elif eff == "dash_heal":
		b["sl"] = 0.0
		b["hp"] = mini(int(b["mhp"]), int(b["hp"]) + int(round(mhp_f * 0.10)))
		_relay_vfx_limited(bid, "heal_pulse", pos, pos, 2.1, "52f5b8", in_m)


func _bot_chest_lifesteal(b: Dictionary, dmg_raw: float) -> void:
	## V4 Active Pirate Coat Blood Frenzy (18%/9%) OR Ally Blood Pact Aura (8%/5%) — 1:1 humans, zero double-dip!
	var has_self_ls: bool = float(b.get("buff_ls_t", 0.0)) > 0.0
	var has_aura_ls: bool = (not has_self_ls) and float(b.get("aura_blood_t", 0.0)) > 0.0
	if (not has_self_ls and not has_aura_ls) or not bool(b.get("al", false)) or dmg_raw <= 0.0:
		return
	var is_r_b: bool = str(b.get("w", "")) in ["steam_rifle", "tide_staff"]
	var mhp_f: float = float(maxi(1, int(b["mhp"])))
	var cap_pct: float = (0.04 if is_r_b else 0.08) if has_self_ls else (0.025 if is_r_b else 0.045)
	var cap_left: float = mhp_f * cap_pct - float(b.get("ls_sec", 0.0))
	if cap_left <= 0.0:
		return
	var ah_m: float = 0.55 if float(b.get("ah", 0.0)) > 0.0 else 1.0
	var ls_p: float = (0.09 if is_r_b else 0.18) if has_self_ls else (0.05 if is_r_b else 0.08)
	var heal: float = minf(dmg_raw * ls_p * 0.65 * ah_m, cap_left)
	b["ls_sec"] = float(b.get("ls_sec", 0.0)) + heal
	b["hp"] = mini(int(b["mhp"]), int(b["hp"]) + int(round(heal)))


func _try_bot_cast_chest_skill(b: Dictionary, all_units: Array[Dictionary]) -> void:
	## V3 Active Press-to-Cast Chest Skills for Server Bots (CD 18s — 100% matches Human Players!)
	if not bool(b.get("al", false)) or float(b.get("chest_cd", 0.0)) > 0.0 or float(b.get("st", 0.0)) > 0.0:
		return
	var ch: String = str(b.get("ch", ""))
	var pos: Vector2 = b["pos"] as Vector2
	var tm: String = str(b["tm"])
	var bid: int = int(b["id"])
	var mhp_f: float = float(maxi(1, int(b["mhp"])))
	var hp_r: float = float(b["hp"]) / mhp_f
	var in_m: bool = float(b["mt"]) > 0.0
	var cd_m: float = float(b.get("cd_mult", 1.0))
	var near_en_d2: float = 9999.0
	for u in _sim_grid.query_enemies_in_box(pos, 7.5, tm):
		if not bool(u.get("safe", false)):
			var d2_u: float = pos.distance_squared_to(u["pos"] as Vector2)
			if d2_u < near_en_d2: near_en_d2 = d2_u
	if near_en_d2 > 7.2 * 7.2:
		return
	var near_en_d: float = sqrt(near_en_d2)
	if ch == "pirate_coat" and (near_en_d <= 3.8 or hp_r < 0.78):
		b["chest_cd"] = 18.0 * cd_m
		b["buff_ls_t"] = 5.0
		if not (str(b.get("w", "")) in ["steam_rifle", "tide_staff"]):
			b["sl"] = 0.0
		_relay_vfx_limited(bid, "chest_pulse", pos, pos, 2.4, "f53856", in_m, "Blood Frenzy")
		_apply_party_aura_at(tm, ch, pos, 5.5, bid)
	elif ch == "brass_plate" and ((near_en_d <= 4.8 and hp_r < 0.90) or hp_r < 0.68):
		b["chest_cd"] = 18.0 * cd_m
		b["buff_ref_t"] = 4.5
		_relay_vfx_limited(bid, "chest_pulse", pos, pos, 2.5, "b260f5", in_m, "Aegis Reflect")
		_apply_party_aura_at(tm, ch, pos, 5.5, bid)
	elif ch == "talisman_robe" and near_en_d <= 6.8 and hp_r > 0.35:
		b["chest_cd"] = 18.0 * cd_m
		b["buff_fr_t"] = 5.0
		_relay_vfx_limited(bid, "chest_pulse", pos, pos, 2.5, "3dd6f5", in_m, "Rune Overdrive")
		_apply_party_aura_at(tm, ch, pos, 5.5, bid)
	elif ch == "herbal_coat":
		var need_h: bool = hp_r < 0.78
		if not need_h:
			for u in _sim_grid.query_allies_in_box(pos, 4.5, tm):
				if int(u["id"]) != bid and _is_unit_rec_alive(u) and pos.distance_squared_to(u["pos"] as Vector2) <= 4.2 * 4.2:
					if float(u["hp"]) < float(u["mhp"]) * 0.75:
						need_h = true; break
		if need_h:
			b["chest_cd"] = 18.0 * cd_m
			# 3-pulse Sanctuary Circle (0.075 x 3 over 2.1s = 22.5% total — avoids single-pulse 9.5%/s cap truncation!)
			_apply_ally_heal_at(tm, pos, 4.2, 0.075, bid)
			b["hz_pos"] = pos
			b["hz_ticks"] = 2
			b["hz_t"] = 1.05
			_relay_vfx_limited(bid, "heal_zone", pos, pos, 4.2, "3df58f", in_m, "Sanctuary Circle")
			_apply_party_aura_at(tm, ch, pos, 5.5, bid)
	elif ch == "bastion_cuirass" and ((near_en_d <= 4.6 and hp_r < 0.90) or hp_r < 0.70):
		b["chest_cd"] = 18.0 * cd_m
		b["buff_bst_t"] = 6.0
		var is_r_bs: bool = str(b.get("w", "")) in ["steam_rifle", "tide_staff"]
		b["sh"] = minf(mhp_f * 0.35, float(b["sh"]) + mhp_f * (0.12 if is_r_bs else 0.18))
		_relay_vfx_limited(bid, "chest_pulse", pos, pos, 4.2, "fad048", in_m, "Bastion Fortress")
		_apply_party_aura_at(tm, ch, pos, 5.5, bid)


func _apply_party_aura_at(tm: String, cid: String, center: Vector2, rad: float, exclude_id: int = 0) -> void:
	## V4 5-Channel Non-Overlapping Chest Party-Buff Aura Relay (5.5m, nearest 5 teammate bots + nearby teammate humans!)
	if cid.is_empty():
		return
	var r2: float = rad * rad
	var bot_cands: Array[Dictionary] = []
	for u_a in _sim_grid.query_allies_in_box(center, rad, tm):
		var ib: int = int(u_a["id"])
		if ib >= 0 or ib == exclude_id or not _bots.has(ib):
			continue
		var ab: Dictionary = _bots[ib] as Dictionary
		if bool(ab["al"]):
			var d2: float = center.distance_squared_to(ab["pos"] as Vector2)
			if d2 <= r2:
				bot_cands.append({"b": ab, "d2": d2})
	if bot_cands.size() > 5:
		bot_cands.sort_custom(func(a, b): return float(a["d2"]) < float(b["d2"]))
	for i in range(mini(5, bot_cands.size())):
		var ab2: Dictionary = bot_cands[i]["b"] as Dictionary
		if cid == "pirate_coat":
			ab2["aura_blood_t"] = maxf(float(ab2.get("aura_blood_t", 0.0)), 5.0)
		elif cid == "brass_plate":
			ab2["aura_aegis_t"] = maxf(float(ab2.get("aura_aegis_t", 0.0)), 5.0)
		elif cid == "talisman_robe":
			ab2["aura_haste_t"] = maxf(float(ab2.get("aura_haste_t", 0.0)), 5.0)
		elif cid == "herbal_coat":
			ab2["aura_grace_t"] = maxf(float(ab2.get("aura_grace_t", 0.0)), 5.5)
			ab2["sl"] = 0.0
		elif cid == "bastion_cuirass":
			var was_on_b: bool = float(ab2.get("aura_bastion_t", 0.0)) > 0.5
			ab2["aura_bastion_t"] = maxf(float(ab2.get("aura_bastion_t", 0.0)), 5.5)
			if not was_on_b:
				var mhp_ab: float = float(maxi(1, int(ab2["mhp"])))
				ab2["sh"] = minf(mhp_ab * 0.35, float(ab2["sh"]) + mhp_ab * 0.065)
			ab2["pull_imm_t"] = maxf(float(ab2.get("pull_imm_t", 0.0)), 3.0)
	var pkt_a: PackedByteArray = var_to_bytes({"t": "party_aura", "cid": cid, "x": snappedf(center.x, 0.05), "y": snappedf(center.y, 0.05), "r": snappedf(rad, 0.1)})
	for pid_v in _players.keys():
		var ipid: int = int(pid_v)
		if ipid != exclude_id and not bool(_player_spec.get(ipid, false)) and not bool(_player_lobby.get(ipid, false)) and str(_player_teams.get(ipid, "blue")) == tm and _is_peer_in_event_aoi(ipid, center):
			_send_pkt_to(ipid, pkt_a)


func _apply_ally_heal_at(tm: String, center: Vector2, rad: float, pct: float, from_id: int = 0) -> void:
	## Enforces Focus Heal Sickness (100/55/25/10%) + 9.5% Max HP/s cap on Wounded Server Bots AND relays to nearby humans!
	var now_h_ms: int = Time.get_ticks_msec()
	var r2: float = rad * rad
	var healed_b: int = 0
	for u_h in _sim_grid.query_allies_in_box(center, rad, tm):
		var ib: int = int(u_h["id"])
		if ib >= 0 or not _bots.has(ib):
			continue
		var ab: Dictionary = _bots[ib] as Dictionary
		if bool(ab["al"]) and int(ab["hp"]) < int(ab["mhp"]) and center.distance_squared_to(ab["pos"] as Vector2) <= r2:
			var mhp_b: float = float(maxi(1, int(ab["mhp"])))
			var ah_m: float = 0.55 if float(ab.get("ah", 0.0)) > 0.0 else 1.0
			var fr_m: float = 0.65 if float(ab.get("buff_fr_t", 0.0)) > 0.0 else 1.0
			var sick_m: float = 1.0
			if from_id != 0:
				var rh: Dictionary = ab.get("recent_healers", {}) as Dictionary
				var oth_h: int = 0
				for hk in rh.keys():
					if now_h_ms - int(rh[hk]) > 4000:
						rh.erase(hk)
					elif int(hk) != from_id:
						oth_h += 1
				rh[from_id] = now_h_ms
				ab["recent_healers"] = rh
				if oth_h == 1: sick_m = 0.55
				elif oth_h == 2: sick_m = 0.25
				elif oth_h >= 3: sick_m = 0.10
			var raw_h_b: float = mhp_b * pct * ah_m * fr_m * sick_m
			var hw_ms: int = int(ab.get("heal_win_ms", 0))
			var hw_amt: float = float(ab.get("heal_win_amt", 0.0))
			if now_h_ms - hw_ms >= 1000:
				hw_ms = now_h_ms
				hw_amt = 0.0
			var eff_h_b: float = minf(raw_h_b, maxf(0.0, mhp_b * 0.095 * ah_m - hw_amt))
			ab["heal_win_ms"] = hw_ms
			ab["heal_win_amt"] = hw_amt + eff_h_b
			if eff_h_b >= 1.0:
				ab["hp"] = mini(int(ab["mhp"]), int(ab["hp"]) + int(round(eff_h_b)))
			ab["sl"] = 0.0
			healed_b += 1
			if healed_b >= 5: break
	var pkt_h: PackedByteArray = var_to_bytes({"t": "ally_heal", "from_id": from_id, "x": snappedf(center.x, 0.05), "y": snappedf(center.y, 0.05), "r": rad, "pct": pct})
	for pid_v in _players.keys():
		var ipid: int = int(pid_v)
		if ipid != from_id and not bool(_player_spec.get(ipid, false)) and not bool(_player_lobby.get(ipid, false)) and str(_player_teams.get(ipid, "blue")) == tm and _is_peer_in_event_aoi(ipid, center):
			_send_pkt_to(ipid, pkt_h)


func _build_bot_wire_dict(b: Dictionary) -> Dictionary:
	var p: Vector2 = b["pos"] as Vector2
	return {
		"nm": b["nm"], "tm": b["tm"], "bot": true, "spec": false, "rl": b["role"],
		"lv": int(b.get("lv", _room_bot_lv)), "pl": 0, "arm": int(round(float(b["armor"]))),
		"x": snappedf(p.x, 0.05), "y": snappedf(p.y, 0.05), "ey": 0.0,
		"f": snappedf(float(b["f"]), 0.05), "mv": bool(b["mv"]),
		"al": bool(b["al"]), "hp": int(b["hp"]), "mhp": int(b["mhp"]),
		"sh": int(round(float(b["sh"]))), "msh": int(round(float(b.get("mech_sh", 0.0)))), "mshm": int(round(float(b.get("mech_sh_max", 0.0)))),
		"w": b["w"], "gn": str(b.get("gn", "m")), "hd": b["hd"], "ch": b["ch"], "bt": b["bt"],
		"mid": b["mid"], "msk": int(b["msk"]), "mt": snappedf(float(b["mt"]), 0.1),
		"aa": snappedf(float(b["aa"]), 0.05), "sa": snappedf(float(b["sa"]), 0.05),
		"ww": snappedf(float(b["ww"]), 0.05), "st": snappedf(float(b["st"]), 0.05),
		"sl": snappedf(float(b["sl"]), 0.05), "ab": snappedf(float(b.get("ab", 0.0)), 0.05), "ah": snappedf(float(b.get("ah", 0.0)), 0.05), "van": snappedf(float(b.get("vanish_t", 0.0)), 0.05),
		"bls": snappedf(float(b.get("buff_ls_t", 0.0)), 0.1),
		"bref": snappedf(float(b.get("buff_ref_t", 0.0)), 0.1),
		"bfr": snappedf(float(b.get("buff_fr_t", 0.0)), 0.1),
		"bbst": snappedf(maxf(float(b.get("buff_bst_t", 0.0)), float(b.get("anchor_t", 0.0))), 0.1),
		"spb": (float(b.get("sprint_t", 0.0)) > 0.0 or float(b.get("buff_fr_t", 0.0)) > 0.0 or float(b.get("vanish_t", 0.0)) > 0.0),
		"ifm": snappedf(float(b.get("iframe_t", 0.0)), 0.05),
		"pim": snappedf(float(b.get("pull_imm_t", 0.0)), 0.05),
	}


func _is_peer_iframe_active(pid: int, now_ms: int) -> bool:
	if not _players.has(pid):
		return false
	if now_ms <= int(_peer_spawn_grace_until_ms.get(pid, 0)):
		return true
	var pd: Dictionary = _players[pid] as Dictionary
	if float(pd.get("ifm", 0.0)) <= 0.0:
		return false
	var ist = _peer_ifm_state.get(pid)
	if not (ist is Dictionary) or now_ms > int((ist as Dictionary).get("win_end_ms", 0)):
		pd["ifm"] = 0.0
		return false
	return true


func _apply_ifm_anticheat(sender_id: int, req_ifm_raw: float, pkt_now_ms: int) -> float:
	# Server-enforced Dash I-Frame anti-cheat: max 0.45s window with >= 3.8s cooldown (prevents permanent ifm:99 godmode!)
	# Spawn grace & Safe Base do NOT burn the player's first dash cooldown!
	var req_ifm: float = clampf(req_ifm_raw if is_finite(req_ifm_raw) else 0.0, 0.0, 0.45)
	if req_ifm <= 0.01:
		return 0.0
	if pkt_now_ms <= int(_peer_spawn_grace_until_ms.get(sender_id, 0)):
		return req_ifm
	if _gvg_active and _players.has(sender_id):
		var pd_if: Dictionary = _players[sender_id] as Dictionary
		var p_if := Vector2(float(pd_if.get("x", 52.0)), float(pd_if.get("y", 52.0)))
		if p_if.distance_squared_to(_get_team_base(str(_player_teams.get(sender_id, "blue")))) <= BASE_SAFE_R * BASE_SAFE_R:
			return 0.0
	var ist: Dictionary = _peer_ifm_state.get(sender_id, {"win_end_ms": 0, "cd_until_ms": 0}) as Dictionary
	var win_end: int = int(ist.get("win_end_ms", 0))
	var cd_until: int = int(ist.get("cd_until_ms", 0))
	if pkt_now_ms <= win_end:
		return minf(req_ifm, maxf(0.0, float(win_end - pkt_now_ms) / 1000.0))
	if pkt_now_ms >= cd_until:
		_peer_ifm_state[sender_id] = {"win_end_ms": pkt_now_ms + 450, "cd_until_ms": pkt_now_ms + 3800}
		return req_ifm
	return 0.0


func _handle_binary_state_packet(sender_id: int, raw: PackedByteArray, pkt_now_ms: int) -> void:
	if raw.size() != BinCodec.STATE_PKT_BYTES:
		return
	_peer_bin_capable[sender_id] = true
	if not _peer_seen_prof_ver.has(sender_id):
		_peer_seen_prof_ver[sender_id] = {}
	BinCodec.decode_unit_at(raw, 2, _bin_decode_scratch)
	var dst: Dictionary
	if _players.has(sender_id) and _players[sender_id] is Dictionary:
		dst = _players[sender_id] as Dictionary
	else:
		dst = {
			"nm": "อัศวิน#%d" % sender_id, "bot": false, "dev": str(_player_dev.get(sender_id, "pc")),
			"lv": PVP_LEVEL, "pl": 0, "arm": 55, "w": "cutlass", "gn": "m",
			"hd": "ghost_hood", "ch": "pirate_coat", "bt": "captain_boots",
			"pt": "clockwork_parrot", "mid": "blade_bot", "msk": 0, "last_hit_ms": -99999,
		}
		_players[sender_id] = dst
	var prev_x: float = float(dst.get("x", 52.0))
	var prev_y: float = float(dst.get("y", 52.0))
	var rx: float = float(_bin_decode_scratch["x"])
	var ry: float = float(_bin_decode_scratch["y"])
	dst["tm"] = str(_player_teams.get(sender_id, "blue"))
	dst["bot"] = false
	dst["spec"] = bool(_player_spec.get(sender_id, false))
	dst["lob"] = bool(_player_lobby.get(sender_id, false))
	dst["dev"] = str(_player_dev.get(sender_id, "pc"))
	dst["x"] = clampf(rx, _world_x_lo(), _world_x_hi()) if is_finite(rx) else prev_x
	dst["y"] = clampf(ry, _world_y_lo(), _world_y_hi()) if is_finite(ry) else prev_y
	dst["ey"] = clampf(float(_bin_decode_scratch["ey"]), -8.0, 24.0)
	dst["f"] = clampf(float(_bin_decode_scratch["f"]), -10.0, 10.0)
	dst["mv"] = bool(_bin_decode_scratch["mv"])
	dst["al"] = bool(_bin_decode_scratch["al"])
	var raw_mhp: int = int(_bin_decode_scratch["mhp"])
	var mhp_v: int = clampi(raw_mhp, 250, 9500) if _gvg_active else clampi(raw_mhp, 100, 65535)
	dst["mhp"] = mhp_v
	dst["hp"] = clampi(int(_bin_decode_scratch["hp"]), 0, mhp_v)
	dst["sh"] = clampi(int(_bin_decode_scratch["sh"]), 0, int(round(float(mhp_v) * (0.35 if _gvg_active else 1.0))))
	dst["msh"] = clampi(int(_bin_decode_scratch["msh"]), 0, int(round(float(mhp_v) * 0.50)))
	dst["mshm"] = clampi(int(_bin_decode_scratch["mshm"]), 0, int(round(float(mhp_v) * 0.50)))
	dst["mt"] = clampf(float(_bin_decode_scratch["mt"]), 0.0, 25.0)
	dst["aa"] = clampf(float(_bin_decode_scratch["aa"]), 0.0, 2.0)
	dst["sa"] = clampf(float(_bin_decode_scratch["sa"]), 0.0, 2.0)
	dst["ww"] = clampf(float(_bin_decode_scratch["ww"]), 0.0, 3.0)
	dst["st"] = clampf(float(_bin_decode_scratch["st"]), 0.0, 3.0)
	dst["sl"] = clampf(float(_bin_decode_scratch["sl"]), 0.0, 4.0)
	dst["ab"] = clampf(float(_bin_decode_scratch["ab"]), 0.0, 6.0)
	dst["ah"] = clampf(float(_bin_decode_scratch["ah"]), 0.0, 5.0)
	dst["van"] = clampf(float(_bin_decode_scratch["van"]), 0.0, 4.0)
	dst["bls"] = clampf(float(_bin_decode_scratch["bls"]), 0.0, 8.0)
	dst["bref"] = clampf(float(_bin_decode_scratch["bref"]), 0.0, 8.0)
	dst["bfr"] = clampf(float(_bin_decode_scratch["bfr"]), 0.0, 8.0)
	dst["bbst"] = clampf(float(_bin_decode_scratch["bbst"]), 0.0, 8.0)
	dst["spb"] = bool(_bin_decode_scratch["spb"])
	dst["pim"] = clampf(float(_bin_decode_scratch["pim"]), 0.0, 6.0)
	dst["ifm"] = snappedf(_apply_ifm_anticheat(sender_id, float(_bin_decode_scratch["ifm"]), pkt_now_ms), 0.01)


func _handle_client_packet(sender_id: int, raw: PackedByteArray, pkt_now_ms: int) -> void:
	# Hard payload cap: rejects oversized/malicious packets before deserialization!
	if raw.is_empty() or raw.size() > 2048:
		return
	# SRV-OPT-1 Fast-Path: 44-byte Binary State Packet (zero bytes_to_var, zero Dict alloc!)
	if BinCodec.is_binary_packet(raw):
		if raw[1] == BinCodec.PKT_STATE:
			_handle_binary_state_packet(sender_id, raw, pkt_now_ms)
		return
	var parsed: Variant = bytes_to_var(raw)
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var d: Dictionary = parsed as Dictionary
	var kind: String = _safe_str(d.get("t", ""), "", 24)
	if kind.is_empty():
		return
	if kind == "hello":
		if not _players.has(sender_id):
			_players[sender_id] = {}
		var dev_s: String = "mobile" if _safe_str(d.get("dev", "pc"), "pc", 12) == "mobile" else "pc"
		_player_dev[sender_id] = dev_s
		if bool(d.get("bin", false)):
			_peer_bin_capable[sender_id] = true
			if not _peer_seen_prof_ver.has(sender_id):
				_peer_seen_prof_ver[sender_id] = {}
			_send_pkt_to(sender_id, var_to_bytes({"t": "hello_ack", "bin": true}))
		_players[sender_id]["nm"] = _safe_str(d.get("nm", "อัศวิน#%d" % sender_id), "อัศวิน#%d" % sender_id, 24)
		_players[sender_id]["tm"] = str(_player_teams.get(sender_id, "blue"))
		_players[sender_id]["spec"] = bool(_player_spec.get(sender_id, false))
		_players[sender_id]["lob"] = bool(_player_lobby.get(sender_id, true))
		_players[sender_id]["dev"] = dev_s
		_sync_player_profile_cache(sender_id)
		print("[IRON_CRYPT_SERVER] * Hello #%d '%s' [%s%s] (online=%d)" % [sender_id, str(_players[sender_id]["nm"]), dev_s.to_upper(), " BIN" if bool(_peer_bin_capable.get(sender_id, false)) else "", _players.size()])
	elif kind == "profile":
		# Static / Slow-changing appearance & gear profile (sent ONLY on join or gear swap!)
		if not _players.has(sender_id):
			_players[sender_id] = {}
		var pd_p: Dictionary = _players[sender_id] as Dictionary
		var prev_nm_p: String = str(pd_p.get("nm", "อัศวิน#%d" % sender_id))
		pd_p["nm"] = _safe_str(d.get("nm", prev_nm_p), prev_nm_p, 24)
		var dev_p: String = "mobile" if _safe_str(d.get("dev", str(_player_dev.get(sender_id, "pc"))), "pc", 12) == "mobile" else "pc"
		_player_dev[sender_id] = dev_p
		pd_p["dev"] = dev_p
		pd_p["lv"] = _safe_int(d.get("lv", PVP_LEVEL), PVP_LEVEL, 1, 99)
		pd_p["pl"] = _safe_int(d.get("pl", 0), 0, 0, 15)
		pd_p["arm"] = _safe_int(d.get("arm", 55), 55, 0, 220 if _gvg_active else 999)
		pd_p["w"] = _safe_str(d.get("w", "cutlass"), "cutlass", 24)
		pd_p["gn"] = "f" if _safe_str(d.get("gn", "m"), "m", 4) == "f" else "m"
		pd_p["hd"] = _safe_str(d.get("hd", "ghost_hood"), "ghost_hood", 24)
		pd_p["ch"] = _safe_str(d.get("ch", "pirate_coat"), "pirate_coat", 24)
		pd_p["bt"] = _safe_str(d.get("bt", "captain_boots"), "captain_boots", 24)
		pd_p["pt"] = _safe_str(d.get("pt", "clockwork_parrot"), "clockwork_parrot", 24)
		pd_p["mid"] = _safe_str(d.get("mid", "blade_bot"), "blade_bot", 24)
		pd_p["msk"] = _safe_int(d.get("msk", 0), 0, 0, 5)
		_sync_player_profile_cache(sender_id)
	elif kind == "ping":
		if not _check_peer_rl(_peer_ping_rl, sender_id, pkt_now_ms, 5):
			return
		var pong_pkt: PackedByteArray = var_to_bytes({"t": "pong", "ts": _safe_int(d.get("ts", 0), 0, 0, 2147483647)})
		_send_pkt_to(sender_id, pong_pkt)
	elif kind == "join_arena":
		# If peer is already actively fighting (not in lobby/spec), enforce combat-escape guard before re-warping!
		if _is_peer_in_combat_lock(sender_id, pkt_now_ms):
			return
		var want_sp_j: bool = bool(d.get("spec", false))
		# Compute balanced team BEFORE clearing _player_lobby[sender_id] so we NEVER self-count our own old team!
		var new_tm: String = _pick_balanced_team()
		_player_lobby[sender_id] = false
		_player_spec[sender_id] = want_sp_j
		_player_teams[sender_id] = new_tm
		if _players.has(sender_id):
			if d.has("nm"):
				_players[sender_id]["nm"] = _safe_str(d["nm"], str(_players[sender_id].get("nm", "อัศวิน#%d" % sender_id)), 24)
			_players[sender_id]["tm"] = new_tm
			_players[sender_id]["spec"] = want_sp_j
			_players[sender_id]["lob"] = false
			_players[sender_id]["al"] = true
			_sync_player_profile_cache(sender_id)
		if not _gvg_active:
			_start_or_reset_gvg(10)
		else:
			_sync_gvg_bot_roster()
			_send_warp_to_base(sender_id, new_tm)
	elif kind == "enter_lobby":
		# Anti-Mid-Combat-Escape Guard: block Lobby escape while dead or hit within 5.0s unless inside own Safe Base!
		var allow_lob: bool = not _is_peer_in_combat_lock(sender_id, pkt_now_ms)
		if allow_lob:
			_player_lobby[sender_id] = true
			_player_spec[sender_id] = false
			if _players.has(sender_id):
				_players[sender_id]["lob"] = true
				_players[sender_id]["spec"] = false
			if _gvg_active:
				_sync_gvg_bot_roster()
		var ack_msg: String = "" if allow_lob else "ติดสถานะต่อสู้ (รอ 5 วิ หรือกลับฐานก่อนเข้า Lobby!)"
		_send_pkt_to(sender_id, var_to_bytes({"t": "lobby_ack", "ok": allow_lob, "msg": ack_msg}))
	elif kind == "sfx_ev":
		# Separate per-peer SFX rate limit so a spamming client can NEVER starve bot combat SFX!
		if not _check_peer_rl(_peer_sfx_rl, sender_id, pkt_now_ms, 12):
			return
		var sfx_s: String = _safe_str(d.get("s", "charge_ping_1"), "charge_ping_1", 32)
		var sx: float = _safe_float(d.get("x", 52.0), 52.0, _world_x_lo(), _world_x_hi())
		var sy: float = _safe_float(d.get("y", 52.0), 52.0, _world_y_lo(), _world_y_hi())
		_broadcast_sfx_ev(sender_id, sfx_s, Vector2(sx, sy), false)
	elif kind == "state":
		# Strict whitelist & finite numeric sanitization: malformed Array/Dictionary/NaN/Inf fields can NEVER crash server sim or amplify 20 Hz traffic!
		var prev_d: Dictionary = (_players[sender_id] as Dictionary) if _players.has(sender_id) else {}
		var prev_hit_ms: int = int(prev_d.get("last_hit_ms", -99999))
		var prev_nm: String = str(prev_d.get("nm", "อัศวิน#%d" % sender_id))
		var prev_x: float = _safe_float(prev_d.get("x", 52.0), 52.0, _world_x_lo(), _world_x_hi())
		var prev_y: float = _safe_float(prev_d.get("y", 52.0), 52.0, _world_y_lo(), _world_y_hi())
		var clean: Dictionary = {}
		clean["nm"] = _safe_str(d.get("nm", prev_nm), prev_nm, 24)
		clean["tm"] = str(_player_teams.get(sender_id, "blue"))
		clean["bot"] = false
		clean["spec"] = bool(_player_spec.get(sender_id, false))
		clean["lob"] = bool(_player_lobby.get(sender_id, false))
		clean["dev"] = str(_player_dev.get(sender_id, "pc"))
		clean["last_hit_ms"] = prev_hit_ms
		clean["x"] = _safe_float(d.get("x", prev_x), prev_x, _world_x_lo(), _world_x_hi())
		clean["y"] = _safe_float(d.get("y", prev_y), prev_y, _world_y_lo(), _world_y_hi())
		clean["ey"] = _safe_float(d.get("ey", 0.0), 0.0, -8.0, 24.0)
		clean["f"] = _safe_float(d.get("f", 0.0), 0.0, -10.0, 10.0)
		clean["mv"] = bool(d.get("mv", false))
		clean["al"] = bool(d.get("al", true))
		clean["lv"] = _safe_int(d.get("lv", PVP_LEVEL), PVP_LEVEL, 1, 99)
		clean["pl"] = _safe_int(d.get("pl", 0), 0, 0, 15)
		var mhp_v: int = _safe_int(d.get("mhp", 420), 420, 250, 9500) if _gvg_active else _safe_int(d.get("mhp", 420), 420, 100, 99999)
		clean["mhp"] = mhp_v
		clean["hp"] = _safe_int(d.get("hp", mhp_v), mhp_v, 0, mhp_v)
		clean["arm"] = _safe_int(d.get("arm", 55), 55, 0, 220 if _gvg_active else 999)
		clean["sh"] = _safe_int(d.get("sh", 0), 0, 0, int(round(float(mhp_v) * (0.35 if _gvg_active else 1.0))))
		clean["msh"] = _safe_int(d.get("msh", 0), 0, 0, int(round(float(mhp_v) * 0.50)))
		clean["mshm"] = _safe_int(d.get("mshm", 0), 0, 0, int(round(float(mhp_v) * 0.50)))
		clean["w"] = _safe_str(d.get("w", "cutlass"), "cutlass", 24)
		clean["gn"] = "f" if _safe_str(d.get("gn", "m"), "m", 4) == "f" else "m"
		clean["hd"] = _safe_str(d.get("hd", ""), "", 24)
		clean["ch"] = _safe_str(d.get("ch", ""), "", 24)
		clean["bt"] = _safe_str(d.get("bt", ""), "", 24)
		clean["pt"] = _safe_str(d.get("pt", "clockwork_parrot"), "clockwork_parrot", 24)
		clean["mid"] = _safe_str(d.get("mid", ""), "", 24)
		clean["msk"] = _safe_int(d.get("msk", 0), 0, 0, 5)
		clean["mt"] = _safe_float(d.get("mt", 0.0), 0.0, 0.0, 25.0)
		clean["aa"] = _safe_float(d.get("aa", 0.0), 0.0, 0.0, 2.0)
		clean["sa"] = _safe_float(d.get("sa", 0.0), 0.0, 0.0, 2.0)
		clean["ww"] = _safe_float(d.get("ww", 0.0), 0.0, 0.0, 3.0)
		clean["st"] = _safe_float(d.get("st", 0.0), 0.0, 0.0, 3.0)
		clean["sl"] = _safe_float(d.get("sl", 0.0), 0.0, 0.0, 4.0)
		clean["ab"] = _safe_float(d.get("ab", 0.0), 0.0, 0.0, 6.0)
		clean["ah"] = _safe_float(d.get("ah", 0.0), 0.0, 0.0, 5.0)
		clean["van"] = _safe_float(d.get("van", 0.0), 0.0, 0.0, 4.0)
		clean["bls"] = _safe_float(d.get("bls", 0.0), 0.0, 0.0, 8.0)
		clean["bref"] = _safe_float(d.get("bref", 0.0), 0.0, 0.0, 8.0)
		clean["bfr"] = _safe_float(d.get("bfr", 0.0), 0.0, 0.0, 8.0)
		clean["bbst"] = _safe_float(d.get("bbst", 0.0), 0.0, 0.0, 8.0)
		clean["spb"] = bool(d.get("spb", false))
		clean["pim"] = _safe_float(d.get("pim", 0.0), 0.0, 0.0, 6.0)
		clean["ifm"] = snappedf(_apply_ifm_anticheat(sender_id, _safe_float(d.get("ifm", 0.0), 0.0, 0.0, 0.45), pkt_now_ms), 0.01)
		_players[sender_id] = clean
		_sync_player_profile_cache(sender_id)
	elif kind == "toggle_pvp":
		if not _gvg_active and _players.size() <= 1:
			_pvp_enabled = bool(d.get("v", not _pvp_enabled))
	elif kind == "gvg_cfg":
		# FIX-2: Enforce combat-lock so players cannot exploit gvg_cfg for mid-combat spectator escape or base teleport!
		if _is_peer_in_combat_lock(sender_id, pkt_now_ms):
			return
		var last_cfg: int = int(_peer_cfg_ms.get(sender_id, -99999))
		if pkt_now_ms - last_cfg < 2000:
			return
		_peer_cfg_ms[sender_id] = pkt_now_ms
		var want_on: bool = bool(d.get("on", false))
		var want_bots: int = _safe_int(d.get("bots", _gvg_bot_size), _gvg_bot_size, 0, MAX_PER_TEAM)
		var want_restart: bool = bool(d.get("rst", false))
		var can_reset_room: bool = (_count_total_active_humans() <= 1 and _players.size() <= 1)
		if not want_on:
			if can_reset_room:
				_stop_gvg()
			return
		_player_lobby[sender_id] = false
		if d.has("spec"):
			_player_spec[sender_id] = bool(d["spec"])
			if _players.has(sender_id):
				_players[sender_id]["spec"] = bool(d["spec"])
				_players[sender_id]["lob"] = false
		if (not _gvg_active) or (want_restart and can_reset_room):
			_start_or_reset_gvg(want_bots)
		else:
			if can_reset_room:
				_gvg_bot_size = want_bots
			_sync_gvg_bot_roster()
			_send_warp_to_base(sender_id, str(_player_teams.get(sender_id, "blue")))
	elif kind == "set_spec":
		var want_sp: bool = bool(d.get("v", not bool(_player_spec.get(sender_id, false))))
		# Block escaping combat by toggling spectator while hurt/dead outside base!
		if want_sp and _is_peer_in_combat_lock(sender_id, pkt_now_ms):
			return
		_player_spec[sender_id] = want_sp
		if _players.has(sender_id):
			_players[sender_id]["spec"] = want_sp
		if _gvg_active:
			_sync_gvg_bot_roster()
			_send_warp_to_base(sender_id, str(_player_teams.get(sender_id, "blue")))
	elif kind == "switch_team":
		# Anti-Team-Switch-Resurrect Guard: block switching while dead or in combat (<5s) unless in own Safe Base!
		var allow_sw: bool = not _is_peer_in_combat_lock(sender_id, pkt_now_ms)
		var cur_tm: String = str(_player_teams.get(sender_id, "blue"))
		var dst_tm: String = "red" if cur_tm == "blue" else "blue"
		if allow_sw and _count_active_humans_on_team(dst_tm) < MAX_PER_TEAM:
			_player_teams[sender_id] = dst_tm
			if _players.has(sender_id):
				_players[sender_id]["tm"] = dst_tm
				_sync_player_profile_cache(sender_id)
			if _gvg_active:
				_sync_gvg_bot_roster()
				_send_warp_to_base(sender_id, dst_tm)
	elif kind == "report_death":
		# Anti-Feed / Post-Victory / Duplicate Death Guard: requires live match, active non-lobby non-spec player, >= 3.0s CD!
		if not _winner.is_empty() or bool(_player_spec.get(sender_id, false)) or bool(_player_lobby.get(sender_id, false)):
			return
		if not _players.has(sender_id):
			return
		var last_d_ms: int = int(_peer_death_ms.get(sender_id, -99999))
		if pkt_now_ms - last_d_ms < 3000:
			return
		_peer_death_ms[sender_id] = pkt_now_ms
		(_players[sender_id] as Dictionary)["al"] = false
		var killer_id: int = _safe_int(d.get("by", 0), 0, -10000, 1000000)
		var victim_tm: String = str(_player_teams.get(sender_id, "blue"))
		var killer_tm: String = "red" if victim_tm == "blue" else "blue"
		if killer_id > 0 and _player_teams.has(killer_id):
			killer_tm = str(_player_teams[killer_id])
		elif killer_id < 0 and _bots.has(killer_id):
			killer_tm = str(_bots[killer_id]["tm"])
		if killer_tm != victim_tm:
			_record_kill(killer_id, killer_tm, sender_id, _get_unit_name(sender_id))
	elif kind == "heal_ally":
		if _gvg_active and _winner.is_empty() and not bool(_player_spec.get(sender_id, false)) and not bool(_player_lobby.get(sender_id, false)) and _players.has(sender_id):
			var pl_h: Dictionary = _players[sender_id] as Dictionary
			if not bool(pl_h.get("al", true)):
				return
			if pkt_now_ms - int(_peer_heal_ms.get(sender_id, -99999)) < 800:
				return
			_peer_heal_ms[sender_id] = pkt_now_ms
			var h_tm: String = str(_player_teams.get(sender_id, "blue"))
			var my_hp2 := Vector2(_safe_float(pl_h.get("x", 52.0), 52.0), _safe_float(pl_h.get("y", 52.0), 52.0))
			var req_hc := Vector2(_safe_float(d.get("x", my_hp2.x), my_hp2.x, ARENA_MIN.x, ARENA_MAX.x), _safe_float(d.get("y", my_hp2.y), my_hp2.y, ARENA_MIN.y, ARENA_MAX.y))
			if req_hc.distance_to(my_hp2) > 9.0:
				req_hc = my_hp2 + (req_hc - my_hp2).normalized() * 9.0
			_apply_ally_heal_at(h_tm, req_hc, _safe_float(d.get("r", 4.5), 4.5, 1.0, 6.5), _safe_float(d.get("pct", 0.08), 0.08, 0.02, 0.20), sender_id)
	elif kind == "party_aura":
		if (_gvg_active or _pvp_enabled) and _winner.is_empty() and not bool(_player_spec.get(sender_id, false)) and not bool(_player_lobby.get(sender_id, false)) and _players.has(sender_id):
			var pl_a: Dictionary = _players[sender_id] as Dictionary
			if not bool(pl_a.get("al", true)):
				return
			if pkt_now_ms - int(_peer_aura_ms.get(sender_id, -99999)) < 8000:
				return
			var a_cid: String = _safe_str(d.get("cid", ""), "", 24)
			if not (a_cid in ["pirate_coat", "brass_plate", "talisman_robe", "herbal_coat", "bastion_cuirass"]):
				return
			var eq_ch: String = str(pl_a.get("ch", ""))
			if not eq_ch.is_empty() and eq_ch != a_cid:
				return
			_peer_aura_ms[sender_id] = pkt_now_ms
			var a_tm: String = str(_player_teams.get(sender_id, "blue"))
			var my_ap2 := Vector2(_safe_float(pl_a.get("x", 52.0), 52.0), _safe_float(pl_a.get("y", 52.0), 52.0))
			var req_ac := Vector2(_safe_float(d.get("x", my_ap2.x), my_ap2.x, _world_x_lo(), _world_x_hi()), _safe_float(d.get("y", my_ap2.y), my_ap2.y, _world_y_lo(), _world_y_hi()))
			if req_ac.distance_to(my_ap2) > 4.0:
				req_ac = my_ap2
			_apply_party_aura_at(a_tm, a_cid, req_ac, _safe_float(d.get("r", 5.5), 5.5, 2.0, 6.5), sender_id)
	elif kind == "vfx":
		if not _check_peer_rl(_peer_vfx_rl, sender_id, pkt_now_ms, 16):
			return
		var fx: float = _safe_float(d.get("fx", 52.0), 52.0, _world_x_lo(), _world_x_hi())
		var fy: float = _safe_float(d.get("fy", 52.0), 52.0, _world_y_lo(), _world_y_hi())
		var tx: float = _safe_float(d.get("tx", fx), fx, _world_x_lo(), _world_x_hi())
		var ty: float = _safe_float(d.get("ty", fy), fy, _world_y_lo(), _world_y_hi())
		var clean_vfx: Dictionary = {
			"t": "vfx", "from_id": sender_id,
			"k": _safe_str(d.get("k", "slash_arc"), "slash_arc", 24),
			"fx": snappedf(fx, 0.05), "fy": snappedf(fy, 0.05),
			"tx": snappedf(tx, 0.05), "ty": snappedf(ty, 0.05),
			"r": snappedf(_safe_float(d.get("r", 2.0), 2.0, 0.2, 9.0), 0.05),
			"c": _safe_str(d.get("c", "ffffff"), "ffffff", 8),
			"m": bool(d.get("m", false)),
		}
		if d.has("sn"):
			clean_vfx["sn"] = _safe_str(d["sn"], "", 28)
		var vfx_p := Vector2(fx, fy)
		var pkt_v: PackedByteArray = var_to_bytes(clean_vfx)
		_broadcast_event_aoi(pkt_v, vfx_p, sender_id)
	elif kind == "pvp_hit":
		if (_pvp_enabled or _gvg_active) and _winner.is_empty() and not bool(_player_spec.get(sender_id, false)) and not bool(_player_lobby.get(sender_id, false)) and _players.has(sender_id):
			var atk_d: Dictionary = _players[sender_id] as Dictionary
			if not bool(atk_d.get("al", true)):
				return
			var atk_tm: String = str(_player_teams.get(sender_id, "blue"))
			var atk_pos := Vector2(_safe_float(atk_d.get("x", 52.0), 52.0), _safe_float(atk_d.get("y", 52.0), 52.0))
			# Block attacking from inside own invincible Safe Base!
			if _gvg_active and atk_pos.distance_to(_get_team_base(atk_tm)) <= BASE_SAFE_R - 0.15:
				return
			if _check_peer_rl(_peer_hit_rl, sender_id, pkt_now_ms, 30):
				var to_id: int = _safe_int(d.get("to", 0), 0, -10000, 1000000)
				# Target range sanity check (prevents cross-map hit injection!)
				var tgt_pos := Vector2(-999.0, -999.0)
				if to_id < 0 and _bots.has(to_id):
					tgt_pos = _bots[to_id]["pos"] as Vector2
				elif to_id > 0 and _players.has(to_id):
					var td_r: Dictionary = _players[to_id] as Dictionary
					tgt_pos = Vector2(_safe_float(td_r.get("x", 52.0), 52.0), _safe_float(td_r.get("y", 52.0), 52.0))
				else:
					return
				if atk_pos.distance_to(tgt_pos) > 15.5:
					return
				var p_pull := Vector2(_safe_float(d.get("px", -999.0), -999.0, -2000.0, _world_x_hi()), _safe_float(d.get("py", -999.0), -999.0, -2000.0, _world_y_hi()))
				var hit_dmg: float = _safe_float(d.get("d", 0.0), 0.0, 0.0, 2200.0)
				var hit_cc: String = _safe_str(d.get("cc", "none"), "none", 20)
				var hit_cs: float = _safe_float(d.get("cs", 0.0), 0.0, 0.0, 4.0)
				var hit_sid: String = _safe_str(d.get("sid", ""), "", 28)
				var hit_aoe: bool = bool(d.get("aoe", false))
				var hit_shb: bool = bool(d.get("shb", false))
				var hit_ah: float = _safe_float(d.get("ah", 0.0), 0.0, 0.0, 4.0)
				var hit_ap: float = _safe_float(d.get("ap", 0.0), 0.0, 0.0, 0.45)
				var hit_ab: float = _safe_float(d.get("ab", 0.0), 0.0, 0.0, 6.0)
				_apply_damage_to_unit(sender_id, atk_tm, to_id, hit_dmg, bool(d.get("cr", false)), hit_cc, hit_cs, p_pull, hit_ap, hit_sid, hit_aoe, hit_shb, hit_ah, hit_ab)
	elif kind == "mob_dmg":
		if not _gvg_active and _check_peer_rl(_peer_mob_rl, sender_id, pkt_now_ms, 25):
			var mob_idx: int = _safe_int(d.get("i", d.get("id", -1)), -1, -10000, 1000000)
			var mob_d: float = _safe_float(d.get("d", 0.0), 0.0, 0.0, 99999.0)
			if mob_idx < 0 or mob_d <= 0.0:
				return
			var clean_md: Dictionary = {
				"t": "mob_dmg", "i": mob_idx, "id": mob_idx,
				"d": mob_d, "cr": bool(d.get("cr", false)),
			}
			var pkt_m: PackedByteArray = var_to_bytes(clean_md)
			for pid in _players.keys():
				var ipid_m: int = int(pid)
				if ipid_m != sender_id and not bool(_player_lobby.get(ipid_m, false)):
					_send_pkt_to(ipid_m, pkt_m)


func _broadcast_world_snapshot(now_ms: int, bc_hz: float) -> Dictionary:
	## SRV-OPT-1: Pre-packs every unit ONCE into a 42-byte binary blob + SpatialGrid2D AOI!
	## - Binary peers receive 42B/unit (~28x faster CPU & -96% bandwidth vs legacy 44-key Dict).
	## - Missing/updated static profiles are pushed ONCE via `{"t":"profiles","list":[...]}`.
	## - Non-binary legacy peers seamlessly receive the fallback Dictionary snapshot.
	if _players.is_empty():
		return {"total_bytes": 0, "avg_bytes": 0.0, "avg_vis": 0.0, "bin_peers": 0, "legacy_peers": 0}

	_aoi_grid.clear()
	_peer_aoi_grid.clear()
	_spectator_ids.clear()
	var blue_tot: int = 0
	var red_tot: int = 0
	var on_pc: int = 0
	var on_mob: int = 0
	var any_bin: bool = false
	var any_legacy: bool = false
	var unit_blobs: Dictionary = {} # uid -> PackedByteArray (42B)
	var active_vis_uids: Array[int] = []
	var all_blob_order: Array[PackedByteArray] = []

	for pid_k in _players.keys():
		var ipid: int = int(pid_k)
		var pd_w: Dictionary = _players[ipid] as Dictionary
		if str(_player_dev.get(ipid, "pc")) == "mobile":
			on_mob += 1
		else:
			on_pc += 1
		if bool(_peer_bin_capable.get(ipid, false)):
			any_bin = true
		else:
			any_legacy = true
		var p_spec: bool = bool(_player_spec.get(ipid, false))
		var p_lob: bool = bool(_player_lobby.get(ipid, false))
		var p_tm: String = str(_player_teams.get(ipid, pd_w.get("tm", "blue")))
		if p_lob:
			continue # Skip encoding 42B blob for hidden Lobby peers!
		var p_blob: PackedByteArray = BinCodec.encode_player_dict_blob(ipid, pd_w, p_tm, p_spec, false)
		unit_blobs[ipid] = p_blob
		if p_spec:
			_spectator_ids.append(ipid)
		else:
			if p_tm == "blue": blue_tot += 1
			else: red_tot += 1
			active_vis_uids.append(ipid)
			all_blob_order.append(p_blob)
			var p_pos := Vector2(float(pd_w.get("x", 52.0)), float(pd_w.get("y", 52.0)))
			var aoi_rec: Dictionary = {"uid": ipid, "pos": p_pos, "blob": p_blob}
			_aoi_grid.insert_unit(aoi_rec, p_tm)
			_peer_aoi_grid.insert_unit(aoi_rec, p_tm)

	for bid_k in _bots.keys():
		var ibid: int = int(bid_k)
		var b_w: Dictionary = _bots[ibid] as Dictionary
		var b_tm: String = str(b_w["tm"])
		if b_tm == "blue": blue_tot += 1
		else: red_tot += 1
		var b_blob: PackedByteArray = BinCodec.encode_bot_dict_blob(b_w)
		unit_blobs[ibid] = b_blob
		active_vis_uids.append(ibid)
		all_blob_order.append(b_blob)
		_aoi_grid.insert_unit({"uid": ibid, "pos": b_w["pos"] as Vector2, "blob": b_blob}, b_tm)

	var b_base: Vector2 = _get_team_base("blue")
	var r_base: Vector2 = _get_team_base("red")
	var bin_hdr: PackedByteArray = PackedByteArray()
	var spec_bin_snap: PackedByteArray = PackedByteArray()
	if any_bin:
		bin_hdr = BinCodec.encode_world_header(
			_pvp_enabled, _gvg_active, _gvg_bot_size,
			_blue_score, _red_score, WIN_SCORE, _match_time,
			_flag_owner, _flag_prog, _flag_contested,
			blue_tot, red_tot, _blue_kills, _red_kills,
			_winner, _restart_t,
			FLAG_POS, FLAG_RADIUS, b_base, r_base, BASE_SAFE_R,
			_players.size(), on_pc, on_mob
		)

	# Lazily construct legacy Dictionaries ONLY if a non-binary client is connected!
	var all_wire: Dictionary = {}
	var gvg_d: Dictionary = {}
	var spec_snap: PackedByteArray = PackedByteArray()
	var lob_snap: PackedByteArray = PackedByteArray()
	if any_legacy:
		for pid_l in _players.keys():
			all_wire[int(pid_l)] = _players[int(pid_l)]
		for bid_l in _bots.keys():
			all_wire[int(bid_l)] = _build_bot_wire_dict(_bots[int(bid_l)] as Dictionary)
		gvg_d = {
			"on": _gvg_active, "bsz": _gvg_bot_size,
			"bs": snappedf(_blue_score, 0.1), "rs": snappedf(_red_score, 0.1),
			"ws": WIN_SCORE, "tl": snappedf(_match_time, 0.2),
			"fo": _flag_owner, "fp": snappedf(_flag_prog, 0.5), "fc": _flag_contested,
			"bc": blue_tot, "rc": red_tot, "bk": _blue_kills, "rk": _red_kills,
			"wn": _winner, "rt": snappedf(_restart_t, 0.2),
			"fx": FLAG_POS.x, "fy": FLAG_POS.y, "fr": FLAG_RADIUS,
			"bx": b_base.x, "by": b_base.y, "rx": r_base.x, "ry": r_base.y,
			"br": BASE_SAFE_R,
			"on_tot": _players.size(), "on_pc": on_pc, "on_mob": on_mob,
		}
		lob_snap = var_to_bytes({"t": "world", "pvp": _pvp_enabled, "gvg": gvg_d, "p": {}})

	var send_lob_now: bool = (now_ms - _last_lob_bc_ms) >= 500
	if send_lob_now:
		_last_lob_bc_ms = now_ms
	var total_bytes: int = 0
	var total_vis: int = 0
	var bin_cnt: int = 0
	var leg_cnt: int = 0

	for pid in _players.keys():
		var ipid2: int = int(pid)
		var is_bin: bool = bool(_peer_bin_capable.get(ipid2, false))
		var is_lob: bool = bool(_player_lobby.get(ipid2, false))
		var is_spec: bool = bool(_player_spec.get(ipid2, false))

		if is_bin:
			bin_cnt += 1
			if is_lob:
				if send_lob_now:
					_send_pkt_to(ipid2, bin_hdr)
					total_bytes += bin_hdr.size()
			elif is_spec:
				var seen_sp: Dictionary = _peer_seen_prof_ver.get(ipid2, {}) as Dictionary
				var miss_sp: Array[Dictionary] = []
				for iu_sp in active_vis_uids:
					var cur_v_sp: int = int(_unit_prof_ver.get(iu_sp, 0))
					if cur_v_sp > 0 and int(seen_sp.get(iu_sp, 0)) != cur_v_sp:
						seen_sp[iu_sp] = cur_v_sp
						var pr_sp = _unit_prof_dict.get(iu_sp)
						if pr_sp is Dictionary:
							miss_sp.append(pr_sp as Dictionary)
				if not miss_sp.is_empty():
					_peer_seen_prof_ver[ipid2] = seen_sp
					var prof_pkt_sp: PackedByteArray = var_to_bytes({"t": "profiles", "list": miss_sp})
					_send_pkt_to(ipid2, prof_pkt_sp)
					total_bytes += prof_pkt_sp.size()
				if spec_bin_snap.is_empty():
					spec_bin_snap = bin_hdr.duplicate()
					spec_bin_snap.encode_u16(50, all_blob_order.size())
					for bl_s in all_blob_order:
						spec_bin_snap.append_array(bl_s)
				var sp_pkt_out: PackedByteArray = spec_bin_snap
				if unit_blobs.has(ipid2):
					# Append self blob so spectator's `my_spectator` / `my_team` always self-corrects!
					sp_pkt_out = spec_bin_snap.duplicate()
					sp_pkt_out.append_array(unit_blobs[ipid2] as PackedByteArray)
					sp_pkt_out.encode_u16(50, all_blob_order.size() + 1)
				_send_pkt_to(ipid2, sp_pkt_out)
				total_bytes += sp_pkt_out.size()
				total_vis += all_blob_order.size()
			else:
				var me_d2: Dictionary = _players.get(ipid2, {}) as Dictionary
				var me_p2 := Vector2(float(me_d2.get("x", 52.0)), float(me_d2.get("y", 52.0)))
				var aoi_hits: Array[Dictionary] = _aoi_grid.query_aoi_radius(me_p2, SERVER_AOI_UNIT_R)
				var seen_p: Dictionary = _peer_seen_prof_ver.get(ipid2, {}) as Dictionary
				var miss_profs: Array[Dictionary] = []
				var pkt_b := bin_hdr.duplicate()
				var vis_cnt: int = 0
				var has_self: bool = false
				for rec in aoi_hits:
					var u_id: int = int(rec["uid"])
					if u_id == ipid2:
						has_self = true
					pkt_b.append_array(rec["blob"] as PackedByteArray)
					vis_cnt += 1
					if u_id != ipid2:
						var cur_v: int = int(_unit_prof_ver.get(u_id, 0))
						if cur_v > 0 and int(seen_p.get(u_id, 0)) != cur_v:
							seen_p[u_id] = cur_v
							var pr_d = _unit_prof_dict.get(u_id)
							if pr_d is Dictionary:
								miss_profs.append(pr_d as Dictionary)
				if not has_self and unit_blobs.has(ipid2):
					pkt_b.append_array(unit_blobs[ipid2] as PackedByteArray)
					vis_cnt += 1
				pkt_b.encode_u16(50, vis_cnt)
				if not miss_profs.is_empty():
					_peer_seen_prof_ver[ipid2] = seen_p
					var prof_pkt: PackedByteArray = var_to_bytes({"t": "profiles", "list": miss_profs})
					_send_pkt_to(ipid2, prof_pkt)
					total_bytes += prof_pkt.size()
				_send_pkt_to(ipid2, pkt_b)
				total_bytes += pkt_b.size()
				total_vis += vis_cnt
		else:
			leg_cnt += 1
			if is_lob:
				if send_lob_now:
					_send_pkt_to(ipid2, lob_snap)
					total_bytes += lob_snap.size()
			elif is_spec:
				if spec_snap.is_empty():
					spec_snap = var_to_bytes({"t": "world", "pvp": _pvp_enabled, "gvg": gvg_d, "p": all_wire})
				_send_pkt_to(ipid2, spec_snap)
				total_bytes += spec_snap.size()
				total_vis += all_wire.size()
			else:
				var me_d_l: Dictionary = _players.get(ipid2, {}) as Dictionary
				var me_p_l := Vector2(float(me_d_l.get("x", 52.0)), float(me_d_l.get("y", 52.0)))
				var aoi_wire: Dictionary = {}
				if all_wire.has(ipid2):
					aoi_wire[ipid2] = all_wire[ipid2]
				for rec_l in _aoi_grid.query_aoi_radius(me_p_l, SERVER_AOI_UNIT_R):
					var iuk_l: int = int(rec_l["uid"])
					if all_wire.has(iuk_l):
						aoi_wire[iuk_l] = all_wire[iuk_l]
				var aoi_snap: PackedByteArray = var_to_bytes({"t": "world", "pvp": _pvp_enabled, "gvg": gvg_d, "p": aoi_wire})
				_send_pkt_to(ipid2, aoi_snap)
				total_bytes += aoi_snap.size()
				total_vis += aoi_wire.size()

	return {
		"total_bytes": total_bytes,
		"avg_bytes": float(total_bytes) / float(maxi(1, _players.size())),
		"avg_vis": float(total_vis) / float(maxi(1, _players.size())),
		"bin_peers": bin_cnt,
		"legacy_peers": leg_cnt,
	}


func _process(_delta: float) -> bool:
	if _peer == null:
		return true
	_peer.poll()
	var pkt_now_ms: int = Time.get_ticks_msec()
	var pkts_read: int = 0
	# SRV-OPT-1: Raised cap from 64 -> 512 pkts/frame (handles 30,720 pkts/s = 1,000+ players without queue stall!)
	while _peer.get_available_packet_count() > 0 and pkts_read < 512:
		pkts_read += 1
		var sender_id: int = _peer.get_packet_peer()
		_player_last_pkt_ms[sender_id] = pkt_now_ms
		_player_afk_warped[sender_id] = false
		var raw: PackedByteArray = _peer.get_packet()
		_handle_client_packet(sender_id, raw, pkt_now_ms)

	var now_ms: int = Time.get_ticks_msec()
	var sim_dt: float = clampf(float(now_ms - _last_tick_ms) / 1000.0, 0.0, 0.08)
	if sim_dt >= 0.030:
		_last_tick_ms = now_ms
		_step_gvg_simulation(sim_dt)

	var total_units: int = _players.size() + _bots.size()
	var bc_hz: float = 15.0 if total_units > 28 else 20.0
	if now_ms - _last_bc_ms >= int(1000.0 / bc_hz):
		_last_bc_ms = now_ms
		if not _players.is_empty():
			_broadcast_world_snapshot(now_ms, bc_hz)
	_peer.poll()
	return false
