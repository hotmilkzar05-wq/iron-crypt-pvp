extends SceneTree
## IRON CRYPT — Dedicated WebSocket Room Server (`Godot --headless --script res://scripts/net/dedicated_room_server.gd`)
## - Listens on `ws://127.0.0.1:8090` (or `IRON_CRYPT_WS_PORT`), proxied via `/ws` on the same HTTPS URL.
## - Supports BOTH Hub Co-op AND Equalized Lv.20 / +0 Gear 20 vs 20 Single-Flag GvG + Bot-vs-Bot Spectator Mode!
## - 100% Equal Human Rules: Every Bot computes real HP/DMG/Armor/Crit/Range/Speed from EquipmentRegistry (Lv.20, Tier 1 +0),
##   uses real Armor mitigation, 3 Automatic Hat Passives, and identical 0%-start Human Mech [R] charge rules!

const EquipReg := preload("res://scripts/data/equipment_registry.gd")
const MechReg := preload("res://scripts/data/mech_registry.gd")

const PORT: int = 8090
const MAX_PER_TEAM: int = 20

# Compact 54m x 36m 3-Lane PvP/GvG Battlefield (Sim coords; SIM_OFFSET = (52,52) = World (0,0,0))
const FLAG_POS := Vector2(52.0, 52.0)
const FLAG_RADIUS: float = 4.8
const BLUE_BASE := Vector2(31.0, 52.0)
const RED_BASE := Vector2(73.0, 52.0)
const BASE_SAFE_R: float = 4.6
const ARENA_MIN := Vector2(25.5, 34.5)
const ARENA_MAX := Vector2(78.5, 69.5)
const COVER_PILLARS: Array[Vector2] = [
	Vector2(44.0, 44.5), Vector2(44.0, 59.5),
	Vector2(60.0, 44.5), Vector2(60.0, 59.5),
]
const COVER_PILLAR_R: float = 1.65

# Equalized Competitive PvP/GvG Constants (Lv.20, Tier 1 +0 Gear -> 100% Fair for ALL Humans & Bots!)
const PVP_LEVEL: int = 20
const PVP_LV_HP: int = (PVP_LEVEL - 1) * 12       # +228 HP
const PVP_LV_ATK: float = float(PVP_LEVEL - 1) * 1.2 # +22.8 DMG
const GVG_HP_MULT: float = 1.12
const PVP_DMG_SCALE: float = 0.80

# Fair Equal Human Mech [R] Rules (0% start, ~2.5 transforms/3m match, 12s + 2.5s kill-extend clutch ultimate!)
const MECH_DUR_SEC: float = 12.0
const MECH_SHIELD_PCT: float = 0.22
const MECH_DMG_MULT: float = 1.15
const MECH_SPD_MULT: float = 1.10
const MECH_GAIN_NA: float = 1.45
const MECH_GAIN_SKILL: float = 2.4
const MECH_GAIN_HEAL: float = 2.1
const MECH_GAIN_TAKEN: float = 0.75
const MAX_BOT_MECHS_PER_TEAM: int = 2
const SERVER_AOI_UNIT_R2: float = 19.5 * 19.5
const SERVER_AOI_EVENT_R2: float = 17.0 * 17.0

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
var _kill_streaks: Dictionary = {} # unit_id -> int active kill streak
var _bots: Dictionary = {} # bot_id (-101..-220) -> full sim dict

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
var _last_tick_ms: int = 0
var _vfx_budget_t: float = 0.0
var _vfx_sent_window: int = 0


func _initialize() -> void:
	_rng.randomize()
	# CRITICAL FOR RENDER FREE TIER (0.1 vCPU): 60 Hz non-blocking socket poll (~16ms pickup latency) while sim stays gated at 30 Hz & broadcast at 20 Hz (~2.8% CPU, zero CFS throttle!)
	Engine.max_fps = 60
	var listen_port: int = int(OS.get_environment("IRON_CRYPT_WS_PORT")) if not OS.get_environment("IRON_CRYPT_WS_PORT").is_empty() else PORT
	_peer = WebSocketMultiplayerPeer.new()
	_peer.inbound_buffer_size = 1048576
	_peer.outbound_buffer_size = 1048576
	_peer.max_queued_packets = 1024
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
	print("[IRON_CRYPT_SERVER] - Peer #%d left (online=%d)" % [id, _players.size()])
	if _gvg_active:
		_sync_gvg_bot_roster()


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


func _broadcast_sfx_ev(from_id: int, sfx_id: String, pos: Vector2) -> void:
	if _players.is_empty():
		return
	if _vfx_sent_window >= 44:
		return
	_vfx_sent_window += 1
	var pkt: PackedByteArray = var_to_bytes({
		"t": "sfx_ev", "id": from_id, "s": sfx_id,
		"x": snappedf(pos.x, 0.1), "y": snappedf(pos.y, 0.1),
	})
	for pid in _players.keys():
		var ipid_v: int = int(pid)
		if ipid_v != from_id and _is_peer_in_event_aoi(ipid_v, pos):
			_peer.set_target_peer(ipid_v)
			_peer.put_packet(pkt)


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
	for pid in _players.keys():
		var ipid_t: int = int(pid)
		if _is_peer_in_event_aoi(ipid_t, pos):
			_peer.set_target_peer(ipid_t)
			_peer.put_packet(pkt)
	# Also emit crisp Charge-Ping warning SFX so nearby players hear the bot winding up!
	_broadcast_sfx_ev(from_id, "charge_ping_1", pos)


func _send_warp_to_base(pid: int, tm: String) -> void:
	var base: Vector2 = _get_team_base(tm)
	if bool(_player_spec.get(pid, false)):
		base = FLAG_POS + Vector2(0.0, 4.5)
	var ang: float = _rng.randf_range(0.0, TAU)
	var p: Vector2 = base + Vector2(cos(ang), sin(ang)) * _rng.randf_range(0.5, 2.0)
	var pkt: PackedByteArray = var_to_bytes({"t": "gvg_warp", "x": snappedf(p.x, 0.05), "y": snappedf(p.y, 0.05), "tm": tm, "spec": bool(_player_spec.get(pid, false))})
	_peer.set_target_peer(pid)
	_peer.put_packet(pkt)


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
	_bots.clear()
	_sync_gvg_bot_roster()
	for pid in _players.keys():
		var ipid: int = int(pid)
		var tm: String = str(_player_teams.get(ipid, "blue"))
		_send_warp_to_base(ipid, tm)
	print("[IRON_CRYPT_SERVER] GvG Lv.20/+0 Match STARTED! target=%dv%d (humans=%d, bots=%d)" % [_gvg_bot_size, _gvg_bot_size, _players.size(), _bots.size()])


func _stop_gvg() -> void:
	_gvg_active = false
	_bots.clear()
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
		var slot_idx: int = 0
		while cur_ids.size() < want_bots and slot_idx < MAX_PER_TEAM:
			var cand_id: int = base_id - slot_idx
			slot_idx += 1
			if _bots.has(cand_id):
				continue
			var b: Dictionary = _make_bot(cand_id, tm, slot_idx - 1)
			_bots[cand_id] = b
			cur_ids.append(cand_id)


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
	var eq_spd: float = float(st["move_spd"])
	var eq_atk_cd: float = maxf(0.65, float(st["atk_cd"]))
	var eq_rng: float = maxf(1.85, float(st["atk_range"]))
	var eq_crit: float = 0.20 + (0.14 if hid == "steam_goggles" else 0.0)
	var cd_mult: float = 0.86 if hid == "steam_goggles" else 1.0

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
		"w": wid, "hd": hid, "ch": cid, "bt": btid, "pt": pet_id,
		"mid": real_mid, "msk": slot_idx % 2, "col": str(tpl["col"]),
		"pos": sp, "f": 0.0 if tm == "blue" else PI, "mv": false,
		"al": true, "hp": eq_mhp, "mhp": eq_mhp, "sh": 0.0,
		"dmg": eq_dmg, "armor": eq_armor, "spd": eq_spd, "rng": eq_rng,
		"atk_cd_base": eq_atk_cd, "crit": eq_crit, "cd_mult": cd_mult,
		"atk_cd": _rng.randf_range(0.15, 0.75), "sk_cd": _rng.randf_range(1.6, 4.2),
		"dash_cd": _rng.randf_range(0.8, 3.2), "pot_cd": 0.0, "heal_cd": _rng.randf_range(2.0, 5.0),
		"hat_cd": 0.0, "vanish_t": 0.0, "fortress_t": 0.0,
		"mech_g": 0.0, "mt": 0.0, "mech_think_t": _rng.randf_range(0.2, 2.2),
		"cast_t": 0.0, "cast_pos": sp, "cast_rad": 3.0, "cast_tgt_id": 0, "cast_dmg": 0.0,
		"aa": 0.0, "sa": 0.0, "ww": 0.0, "st": 0.0, "sl": 0.0, "respawn_t": 0.0, "iframe_t": 2.2,
		"strafe_dir": 1.0 if (slot_idx % 2 == 0) else -1.0,
		"strafe_t": _rng.randf_range(1.2, 2.5),
		"flank_off": flank_v,
	}


func _relay_vfx_limited(from_id: int, vfx_kind: String, fp: Vector2, tp: Vector2, rad: float, col_hex: String, is_mech: bool, sk_name: String = "") -> void:
	if _players.is_empty():
		return
	var is_priority_vfx: bool = (from_id > 0) or (vfx_kind in ["heal_zone", "heal_pulse", "mech_burst"])
	if not is_priority_vfx and _vfx_sent_window >= 18:
		return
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
	for pid in _players.keys():
		var ipid_v: int = int(pid)
		if ipid_v != from_id and _is_peer_in_event_aoi(ipid_v, mid_p):
			_peer.set_target_peer(ipid_v)
			_peer.put_packet(pkt)


func _apply_damage_to_unit(attacker_id: int, attacker_tm: String, target_id: int, raw_dmg: float, is_crit: bool, cc_type: String, cc_sec: float, pull_pos: Vector2 = Vector2(-999.0, -999.0)) -> void:
	if target_id == attacker_id or raw_dmg <= 0.0:
		return
	var has_pull: bool = (pull_pos.x > -500.0)
	if target_id < 0:
		if not _bots.has(target_id):
			return
		var b: Dictionary = _bots[target_id]
		if not bool(b["al"]) or float(b["iframe_t"]) > 0.0:
			return
		if _gvg_active and str(b["tm"]) == attacker_tm:
			return # Zero Friendly Fire!
		# Real Armor Mitigation (100 / (100 + armor)) + Fortress Buff + Unique-Attacker Focus-Fire DR (55% Hard Cap) + 32% Single-Hit Burst Cap — 1:1 identical to Humans!
		var arm: float = float(b.get("armor", 40.0))
		var mit_dmg: float = raw_dmg * (100.0 / (100.0 + maxf(0.0, arm)))
		var tot_dr: float = 0.34 if float(b.get("fortress_t", 0.0)) > 0.0 else 0.0
		var now_fh_ms: int = Time.get_ticks_msec()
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
		var hid: String = str(b.get("hd", ""))
		if hid == "ironclad_helm" and float(b.get("hat_cd", 0.0)) <= 0.0 and mit_dmg > mhp_f * 0.12:
			b["hat_cd"] = 18.0
			b["sh"] = minf(mhp_f * 0.35, float(b["sh"]) + mhp_f * 0.14)
		var rem: float = maxf(1.0, mit_dmg)
		var sh: float = float(b["sh"])
		if sh > 0.0:
			var abs_s: float = minf(sh, rem)
			b["sh"] = sh - abs_s
			rem -= abs_s
		if rem > 0.0:
			b["hp"] = maxi(0, int(b["hp"]) - int(round(rem)))
		# Fair Human Mech Gauge gain on taking damage
		if float(b["mt"]) <= 0.0:
			b["mech_g"] = minf(100.0, float(b["mech_g"]) + MECH_GAIN_TAKEN)
		# Physical Hook Pull on Server Bots! Yanks enemy bot right in front of the Scythe + Interrupts pending cast (2.5s Anti-Chain-Hook Immunity)!
		if has_pull and float(b.get("pull_imm_t", 0.0)) <= 0.0:
			b["pos"] = _clamp_outside_enemy_base(pull_pos, str(b["tm"]))
			b["cast_t"] = 0.0
			b["st"] = maxf(float(b["st"]), 0.75)
			b["pull_imm_t"] = 2.5
		# Automatic Hat Passives (ALL 5 Hats: Captain Cleanse+Shield / Ghost Vanish / Ironclad Shield / Medic Auto-Heal!)
		if (cc_type == "stun" or cc_type == "slow") and cc_sec > 0.05:
			if hid == "captain_hat" and float(b.get("hat_cd", 0.0)) <= 0.0 and not has_pull:
				b["hat_cd"] = 20.0
				b["sh"] = minf(mhp_f * 0.35, float(b["sh"]) + mhp_f * 0.16)
			elif cc_type == "stun":
				b["st"] = maxf(float(b["st"]), minf(1.0, cc_sec))
				b["cast_t"] = 0.0 # Stun INTERRUPTS bot's red telegraph windup!
			else:
				b["sl"] = maxf(float(b["sl"]), minf(1.6, cc_sec))
		if hid == "medic_tricorne" and float(b.get("hat_cd", 0.0)) <= 0.0 and int(b["hp"]) > 0 and float(b["hp"]) < mhp_f * 0.55:
			b["hat_cd"] = 20.0
			b["hp"] = mini(int(b["mhp"]), int(b["hp"]) + int(round(mhp_f * 0.09)))
		if hid == "ghost_hood" and float(b.get("hat_cd", 0.0)) <= 0.0 and int(b["hp"]) > 0 and float(b["hp"]) < mhp_f * 0.30:
			b["hat_cd"] = 22.0
			b["vanish_t"] = 2.0
			b["sh"] = minf(mhp_f * 0.35, float(b["sh"]) + mhp_f * 0.14)
		if int(b["hp"]) <= 0:
			b["al"] = false
			b["cast_t"] = 0.0
			b["respawn_t"] = BOT_RESPAWN_SEC
			b["mt"] = 0.0
			b["mech_g"] = float(b["mech_g"]) * 0.80 # Retain 80% gauge on death (fair for frontline roles!)
			_record_kill(attacker_id, attacker_tm, target_id, str(b["nm"]))
	else:
		if not _players.has(target_id) or bool(_player_spec.get(target_id, false)) or bool(_player_lobby.get(target_id, false)):
			return
		# 2.2s Browser Tab-Out / Mobile Call Interrupt Protection: don't let stalled backgrounded tabs get farmed!
		if _is_peer_tab_stalled(target_id, Time.get_ticks_msec()):
			return
		var t_tm: String = str(_player_teams.get(target_id, "blue"))
		if _gvg_active and t_tm == attacker_tm:
			return # Zero Friendly Fire!
		# Base Safe Sanctuary + Synced Dash Iframe (+80ms Favor-the-Dodger) protection!
		var tp_d: Dictionary = _players[target_id] as Dictionary
		if float(tp_d.get("ifm", 0.0)) > 0.0:
			return
		var t_pos := Vector2(float(tp_d.get("x", 52.0)), float(tp_d.get("y", 52.0)))
		var own_base: Vector2 = _get_team_base(t_tm)
		if _gvg_active and t_pos.distance_to(own_base) <= BASE_SAFE_R:
			return
		var hit_d: Dictionary = {
			"t": "pvp_hit", "from_id": attacker_id, "d": snappedf(raw_dmg, 0.1),
			"cr": is_crit, "cc": cc_type, "cs": snappedf(cc_sec, 0.05),
		}
		if has_pull:
			hit_d["px"] = snappedf(pull_pos.x, 0.05)
			hit_d["py"] = snappedf(pull_pos.y, 0.05)
		var pkt: PackedByteArray = var_to_bytes(hit_d)
		_peer.set_target_peer(target_id)
		_peer.put_packet(pkt)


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
			_peer.set_target_peer(int(pid))
			_peer.put_packet(pkt_k)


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
	# Smooth circle-push around Central Flagpole & the 4 symmetric Mid Cover Pillars!
	var fp_dv: Vector2 = p - FLAG_POS
	if fp_dv.length_squared() < 0.72 * 0.72:
		var fp_n: Vector2 = fp_dv.normalized() if fp_dv.length_squared() > 0.001 else Vector2.RIGHT
		p = (FLAG_POS + fp_n * 0.72).clamp(ARENA_MIN, ARENA_MAX)
	for pil in COVER_PILLARS:
		var pdv: Vector2 = p - pil
		if pdv.length_squared() < COVER_PILLAR_R * COVER_PILLAR_R:
			var pn: Vector2 = pdv.normalized() if pdv.length_squared() > 0.001 else Vector2.RIGHT
			p = (pil + pn * COVER_PILLAR_R).clamp(ARENA_MIN, ARENA_MAX)
	return p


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

	if not _winner.is_empty():
		_restart_t -= dt
		if _restart_t <= 0.0:
			_start_or_reset_gvg(_gvg_bot_size)
		return

	# 1. Build unified combatant list (Active non-spectator Humans + Server Bots)
	var all_units: Array[Dictionary] = []
	var blue_in_flag: int = 0
	var red_in_flag: int = 0
	var f_r2: float = FLAG_RADIUS * FLAG_RADIUS

	var now_sim_ms: int = Time.get_ticks_msec()
	for pid_v in _players.keys():
		var pid: int = int(pid_v)
		if bool(_player_spec.get(pid, false)) or bool(_player_lobby.get(pid, false)):
			continue # Spectators & Lobby players never contest flag & bots never target them!
		var pd: Dictionary = _players[pid] as Dictionary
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
			var in_safe: bool = pos.distance_to(own_b) <= BASE_SAFE_R
			all_units.append({"id": pid, "tm": tm, "pos": pos, "hp": int(pd.get("hp", 1000)), "mhp": maxi(1, int(pd.get("mhp", 1000))), "bot": false, "safe": in_safe, "van": false})
			if pos.distance_squared_to(FLAG_POS) <= f_r2:
				if tm == "blue": blue_in_flag += 1
				else: red_in_flag += 1

	for bid_v in _bots.keys():
		var b: Dictionary = _bots[int(bid_v)] as Dictionary
		if bool(b["al"]):
			var bp: Vector2 = b["pos"] as Vector2
			var own_bb: Vector2 = _get_team_base(str(b["tm"]))
			all_units.append({
				"id": int(b["id"]), "tm": str(b["tm"]), "pos": bp,
				"hp": int(b["hp"]), "mhp": int(b["mhp"]), "bot": true,
				"safe": bp.distance_to(own_bb) <= BASE_SAFE_R,
				"van": float(b.get("vanish_t", 0.0)) > 0.0,
			})
			if bp.distance_squared_to(FLAG_POS) <= f_r2:
				if str(b["tm"]) == "blue": blue_in_flag += 1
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

	# 3. Tick All 5-Role Equalized Lv.20/+0 Server Bots!
	for bid_v in _bots.keys():
		var b: Dictionary = _bots[int(bid_v)] as Dictionary
		_tick_single_bot(b, all_units, dt)

	# 4. Soft Separation between Bots so 40 fighters spread naturally
	var bot_list: Array = _bots.values()
	var bn: int = bot_list.size()
	for i in range(bn):
		var ba: Dictionary = bot_list[i] as Dictionary
		if not bool(ba["al"]): continue
		var pa: Vector2 = ba["pos"] as Vector2
		for j in range(i + 1, bn):
			var bb: Dictionary = bot_list[j] as Dictionary
			if not bool(bb["al"]): continue
			var pb: Vector2 = bb["pos"] as Vector2
			var dv: Vector2 = pb - pa
			if absf(dv.x) > 1.45 or absf(dv.y) > 1.45:
				continue
			var d2: float = dv.length_squared()
			if d2 < 1.35 * 1.35:
				var d: float = sqrt(maxf(0.001, d2))
				var nrm: Vector2 = (dv / d) if d > 0.01 else Vector2(1.0, 0.0)
				var push: float = (1.35 - d) * minf(0.4, dt * 5.0)
				pa = _clamp_outside_enemy_base(pa - nrm * push, str(ba["tm"]))
				ba["pos"] = pa
				bb["pos"] = _clamp_outside_enemy_base(pb + nrm * push, str(bb["tm"]))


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
			b["st"] = 0.0; b["sl"] = 0.0; b["vanish_t"] = 0.0; b["fortress_t"] = 0.0
			b["iframe_t"] = 2.5
		return

	b["iframe_t"] = maxf(0.0, float(b["iframe_t"]) - dt)
	b["atk_cd"] = maxf(0.0, float(b["atk_cd"]) - dt)
	b["sk_cd"] = maxf(0.0, float(b["sk_cd"]) - dt)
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
	if float(b["mt"]) > 0.0:
		b["mt"] = maxf(0.0, float(b["mt"]) - dt)
	# NOTE: ZERO free passive mech_g tick! Bots earn Mech [R] ONLY by fighting, 100% equal to real players!

	var pos: Vector2 = b["pos"] as Vector2
	var tm: String = str(b["tm"])
	var own_base: Vector2 = _get_team_base(tm)
	if pos.distance_to(own_base) <= BASE_SAFE_R and int(b["hp"]) < int(b["mhp"]):
		b["hp"] = mini(int(b["mhp"]), int(b["hp"]) + int(round(float(b["mhp"]) * 0.12 * dt)))

	b["mv"] = false
	if float(b["st"]) > 0.0:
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

	# Healer Role: Balanced AoE Emerald Heal (+8% Max HP, PvP CD 13.5s, Cap 5 allies!)
	if role == "healer" and float(b["heal_cd"]) <= 0.0:
		var need_heal: bool = false
		for u in all_units:
			if str(u["tm"]) == tm and float(u["hp"]) / float(u["mhp"]) < 0.78 and pos.distance_to(u["pos"] as Vector2) < 7.2:
				need_heal = true
				break
		if need_heal:
			b["heal_cd"] = 13.5 * cd_m
			b["sa"] = 0.46
			if not in_mech:
				b["mech_g"] = minf(100.0, float(b["mech_g"]) + MECH_GAIN_HEAL)
			_relay_vfx_limited(int(b["id"]), "heal_zone", pos, pos, 4.4, "4cf088", in_mech, "Sanctuary Circle")
			_apply_ally_heal_at(tm, pos, 5.4, 0.08)

	# Find best visible enemy target across the grand 88m x 56m 3-lane battlefield (skip vanished & base-safe!)
	var best_e: Dictionary = {}
	var best_score: float = 9999.0
	for u in all_units:
		if str(u["tm"]) == tm or bool(u.get("safe", false)) or bool(u.get("van", false)):
			continue
		var up: Vector2 = u["pos"] as Vector2
		var d: float = pos.distance_to(up)
		if d > 24.0:
			continue
		var sc: float = d
		if float(u["hp"]) / float(u["mhp"]) < 0.40:
			sc -= 3.2
		if up.distance_to(FLAG_POS) <= FLAG_RADIUS + 2.0:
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
			b["sh"] = minf(float(b["mhp"]) * 0.35, float(b["sh"]) + float(b["mhp"]) * MECH_SHIELD_PCT)
			in_mech = true
			_relay_vfx_limited(int(b["id"]), "mech_burst", pos, pos, 3.2, str(b["col"]), true, "MECH OVERDRIVE")
			_broadcast_sfx_ev(int(b["id"]), "mech_transform", pos)
		else:
			b["mech_think_t"] = _rng.randf_range(0.6, 1.8)

	b["strafe_t"] = float(b["strafe_t"]) - dt
	if float(b["strafe_t"]) <= 0.0:
		b["strafe_t"] = _rng.randf_range(1.1, 2.4)
		b["strafe_dir"] = -float(b["strafe_dir"])

	var out_of_fight_march: float = 1.22 if (best_e.is_empty() or pos.distance_to(best_e["pos"] as Vector2) > 13.0) else 1.0
	var eff_spd: float = float(b["spd"]) * out_of_fight_march * (MECH_SPD_MULT if in_mech else 1.0) * (1.30 if float(b["vanish_t"]) > 0.0 else 1.0) * (0.62 if float(b["sl"]) > 0.0 else 1.0)
	var atk_rng: float = float(b["rng"]) * (1.10 if in_mech else 1.0)
	var eff_dmg: float = float(b["dmg"]) * (MECH_DMG_MULT if in_mech else 1.0) * PVP_DMG_SCALE

	# Resolve Pending Bot 0.55s Red Telegraph Windup! (Players can Dash out -> Perfect Dodge, or Stun/Hook bot to INTERRUPT!)
	if float(b.get("cast_t", 0.0)) > 0.0:
		b["cast_t"] = float(b["cast_t"]) - dt
		if float(b["cast_t"]) <= 0.0:
			var c_pos: Vector2 = b.get("cast_pos", pos) as Vector2
			var c_rad: float = float(b.get("cast_rad", 3.2))
			var c_dmg: float = float(b.get("cast_dmg", eff_dmg))
			b["sa"] = 0.48
			var hit_cnt_b: int = 0
			if role == "tank":
				b["fortress_t"] = 3.2
				b["sh"] = minf(float(b["mhp"]) * 0.35, float(b["sh"]) + float(b["mhp"]) * 0.12)
				_relay_vfx_limited(int(b["id"]), "earth_shatter", pos, pos, c_rad, str(b["col"]), in_mech, "Cataclysm Quake")
				for u2 in all_units:
					if str(u2["tm"]) != tm and not bool(u2.get("safe", false)) and pos.distance_to(u2["pos"] as Vector2) <= c_rad + 0.35:
						_apply_damage_to_unit(int(b["id"]), tm, int(u2["id"]), c_dmg * 1.25, false, "stun", 0.65)
						hit_cnt_b += 1
						if hit_cnt_b >= 6: break
			elif role == "assassin":
				b["ww"] = 0.72
				_relay_vfx_limited(int(b["id"]), "whirlwind", pos, pos, c_rad, str(b["col"]), in_mech, "Bloodstorm Cyclone")
				for u2 in all_units:
					if str(u2["tm"]) != tm and not bool(u2.get("safe", false)) and pos.distance_to(u2["pos"] as Vector2) <= c_rad + 0.35:
						var cr_a: bool = _rng.randf() < float(b["crit"])
						_apply_damage_to_unit(int(b["id"]), tm, int(u2["id"]), c_dmg * (1.32 if cr_a else 1.0) * 1.25, cr_a, "none", 0.0)
						hit_cnt_b += 1
						if hit_cnt_b >= 6: break
			elif role == "hook":
				_relay_vfx_limited(int(b["id"]), "chain_pull", pos, c_pos, 2.1, str(b["col"]), in_mech, "Soul Chain Hook")
				for u2 in all_units:
					if str(u2["tm"]) != tm and not bool(u2.get("safe", false)) and c_pos.distance_to(u2["pos"] as Vector2) <= c_rad + 0.45:
						var pull_dst_b: Vector2 = pos + ((u2["pos"] as Vector2) - pos).normalized() * 1.55
						_apply_damage_to_unit(int(b["id"]), tm, int(u2["id"]), c_dmg * 1.18, false, "stun", 0.65, pull_dst_b)
						break
			elif role == "marksman":
				_relay_vfx_limited(int(b["id"]), "rifle_rain", pos, c_pos, c_rad, str(b["col"]), in_mech, "Rune Grenade")
				for u2 in all_units:
					if str(u2["tm"]) != tm and not bool(u2.get("safe", false)) and c_pos.distance_to(u2["pos"] as Vector2) <= c_rad + 0.35:
						var cr_m: bool = _rng.randf() < float(b["crit"])
						_apply_damage_to_unit(int(b["id"]), tm, int(u2["id"]), c_dmg * (1.32 if cr_m else 1.0) * 1.22, cr_m, "slow", 1.1)
						hit_cnt_b += 1
						if hit_cnt_b >= 6: break
			else:
				_relay_vfx_limited(int(b["id"]), "vortex", pos, c_pos, c_rad, str(b["col"]), in_mech, "Void Vortex")
				for u2 in all_units:
					if str(u2["tm"]) != tm and not bool(u2.get("safe", false)) and c_pos.distance_to(u2["pos"] as Vector2) <= c_rad + 0.35:
						_apply_damage_to_unit(int(b["id"]), tm, int(u2["id"]), c_dmg * 1.12, false, "slow", 1.2)
						hit_cnt_b += 1
						if hit_cnt_b >= 6: break
		return

	var move_dir := Vector2.ZERO
	if hp_r < 0.26 and role != "tank":
		move_dir = (own_base - pos).normalized()
		if float(b["dash_cd"]) <= 0.0:
			b["dash_cd"] = 10.2 * cd_m
			b["pos"] = _clamp_outside_enemy_base(pos + move_dir * 3.0, tm)
			pos = b["pos"] as Vector2
	elif not best_e.is_empty():
		var epos: Vector2 = best_e["pos"] as Vector2
		var dv: Vector2 = epos - pos
		var dist: float = dv.length()
		var dir_e: Vector2 = (dv / maxf(0.001, dist))
		b["f"] = dir_e.angle()
		var perp := Vector2(-dir_e.y, dir_e.x) * float(b["strafe_dir"])

		if role in ["marksman", "healer"]:
			if dist < atk_rng * 0.58:
				move_dir = (-dir_e * 0.75 + perp * 0.65).normalized()
			elif dist > atk_rng * 0.92:
				move_dir = (dir_e * 0.80 + perp * 0.35).normalized()
			else:
				move_dir = perp * 0.75
		else:
			if dist > atk_rng * 0.85:
				move_dir = (dir_e * 0.85 + perp * 0.25).normalized()
				if dist > 4.2 and dist < 8.2 and float(b["dash_cd"]) <= 0.0:
					b["dash_cd"] = 10.2 * cd_m
					b["pos"] = _clamp_outside_enemy_base(pos + dir_e * 2.8, tm)
					pos = b["pos"] as Vector2
			else:
				move_dir = perp * 0.45

		# Cast Role Signature Skill with 0.55s Readable Red Ground Telegraph (PvP paced CD ~8.2..11.2s, matching human x1.55 CDs!)
		if float(b["sk_cd"]) <= 0.0 and dist <= maxf(atk_rng + 1.5, 4.8):
			b["sk_cd"] = _rng.randf_range(8.2, 11.2) * cd_m
			if not in_mech:
				b["mech_g"] = minf(100.0, float(b["mech_g"]) + MECH_GAIN_SKILL)
			var c_center: Vector2 = pos if role in ["tank", "assassin"] else epos
			var c_rad_s: float = 3.4 if role == "tank" else (2.9 if role == "assassin" else (2.0 if role == "hook" else (3.2 if role == "marksman" else 3.1)))
			b["cast_t"] = 0.55
			b["cast_pos"] = c_center
			b["cast_rad"] = c_rad_s
			b["cast_dmg"] = eff_dmg
			_broadcast_telegraph(int(b["id"]), tm, role, c_center, c_rad_s, 0.55)
		elif float(b["atk_cd"]) <= 0.0 and dist <= atk_rng + 0.45:
			b["atk_cd"] = float(b["atk_cd_base"])
			b["aa"] = 0.36
			if not in_mech:
				b["mech_g"] = minf(100.0, float(b["mech_g"]) + MECH_GAIN_NA)
			var is_cr: bool = _rng.randf() < float(b["crit"])
			var dmg_na: float = eff_dmg * (1.35 if is_cr else 1.0)
			_apply_damage_to_unit(int(b["id"]), tm, int(best_e["id"]), dmg_na, is_cr, "none", 0.0)
			var na_sfx: String = "sword_na" if role == "assassin" else ("hammer_na" if role == "tank" else ("scythe_na" if role == "hook" else ("rifle_na" if role == "marksman" else "staff_na")))
			_broadcast_sfx_ev(int(b["id"]), na_sfx, pos)
			if role == "assassin":
				b["hp"] = mini(int(b["mhp"]), int(b["hp"]) + int(round(dmg_na * 0.16))) # Pirate coat lifesteal!
			if role in ["marksman", "healer"]:
				_relay_vfx_limited(int(b["id"]), "crescent_q" if role == "healer" else "rifle_shot", pos, epos, 1.4, str(b["col"]), in_mech)
	else:
		var goal: Vector2 = FLAG_POS + (b["flank_off"] as Vector2) * (0.45 if role == "tank" else 0.95)
		var dv_g: Vector2 = goal - pos
		if dv_g.length() > 1.2:
			move_dir = dv_g.normalized()
			b["f"] = move_dir.angle()

	if move_dir.length_squared() > 0.01:
		b["pos"] = _clamp_outside_enemy_base(pos + move_dir * eff_spd * dt, tm)
		b["mv"] = true


func _apply_ally_heal_at(tm: String, center: Vector2, rad: float, pct: float) -> void:
	for bid_v in _bots.keys():
		var ab: Dictionary = _bots[int(bid_v)] as Dictionary
		if bool(ab["al"]) and str(ab["tm"]) == tm and center.distance_to(ab["pos"] as Vector2) <= rad:
			ab["hp"] = mini(int(ab["mhp"]), int(ab["hp"]) + int(round(float(ab["mhp"]) * pct)))
	var pkt_h: PackedByteArray = var_to_bytes({"t": "ally_heal", "x": snappedf(center.x, 0.05), "y": snappedf(center.y, 0.05), "r": rad, "pct": pct})
	for pid_v in _players.keys():
		var ipid: int = int(pid_v)
		if not bool(_player_spec.get(ipid, false)) and str(_player_teams.get(ipid, "blue")) == tm:
			_peer.set_target_peer(ipid)
			_peer.put_packet(pkt_h)


func _build_bot_wire_dict(b: Dictionary) -> Dictionary:
	var p: Vector2 = b["pos"] as Vector2
	return {
		"nm": b["nm"], "tm": b["tm"], "bot": true, "spec": false, "rl": b["role"],
		"lv": PVP_LEVEL, "pl": 0, "arm": int(round(float(b["armor"]))),
		"x": snappedf(p.x, 0.05), "y": snappedf(p.y, 0.05), "ey": 0.0,
		"f": snappedf(float(b["f"]), 0.05), "mv": bool(b["mv"]),
		"al": bool(b["al"]), "hp": int(b["hp"]), "mhp": int(b["mhp"]),
		"sh": int(round(float(b["sh"]))),
		"w": b["w"], "hd": b["hd"], "ch": b["ch"], "bt": b["bt"],
		"mid": b["mid"], "msk": int(b["msk"]), "mt": snappedf(float(b["mt"]), 0.1),
		"aa": snappedf(float(b["aa"]), 0.05), "sa": snappedf(float(b["sa"]), 0.05),
		"ww": snappedf(float(b["ww"]), 0.05), "st": snappedf(float(b["st"]), 0.05),
		"sl": snappedf(float(b["sl"]), 0.05), "van": snappedf(float(b.get("vanish_t", 0.0)), 0.05),
		"ifm": snappedf(float(b.get("iframe_t", 0.0)), 0.05),
		"pim": snappedf(float(b.get("pull_imm_t", 0.0)), 0.05),
	}


func _process(_delta: float) -> bool:
	if _peer == null:
		return true
	_peer.poll()
	var pkt_now_ms: int = Time.get_ticks_msec()
	while _peer.get_available_packet_count() > 0:
		var sender_id: int = _peer.get_packet_peer()
		_player_last_pkt_ms[sender_id] = pkt_now_ms
		_player_afk_warped[sender_id] = false
		var raw: PackedByteArray = _peer.get_packet()
		var parsed: Variant = bytes_to_var(raw)
		if typeof(parsed) != TYPE_DICTIONARY:
			continue
		var d: Dictionary = parsed as Dictionary
		var kind: String = str(d.get("t", ""))
		if kind == "hello":
			if not _players.has(sender_id):
				_players[sender_id] = {}
			var dev_s: String = "mobile" if str(d.get("dev", "pc")) == "mobile" else "pc"
			_player_dev[sender_id] = dev_s
			_players[sender_id]["nm"] = str(d.get("nm", "อัศวิน#%d" % sender_id))
			_players[sender_id]["tm"] = str(_player_teams.get(sender_id, "blue"))
			_players[sender_id]["spec"] = bool(_player_spec.get(sender_id, false))
			_players[sender_id]["lob"] = bool(_player_lobby.get(sender_id, true))
			_players[sender_id]["dev"] = dev_s
			print("[IRON_CRYPT_SERVER] * Hello #%d '%s' [%s] (online=%d)" % [sender_id, str(_players[sender_id]["nm"]), dev_s.to_upper(), _players.size()])
		elif kind == "ping":
			var pong_pkt: PackedByteArray = var_to_bytes({"t": "pong", "ts": int(d.get("ts", 0))})
			_peer.set_target_peer(sender_id)
			_peer.put_packet(pong_pkt)
		elif kind == "join_arena":
			_player_lobby[sender_id] = false
			var want_sp_j: bool = bool(d.get("spec", false))
			_player_spec[sender_id] = want_sp_j
			var new_tm: String = _pick_balanced_team()
			_player_teams[sender_id] = new_tm
			if _players.has(sender_id):
				if d.has("nm"):
					_players[sender_id]["nm"] = str(d["nm"])
				_players[sender_id]["tm"] = new_tm
				_players[sender_id]["spec"] = want_sp_j
				_players[sender_id]["lob"] = false
			if not _gvg_active:
				_start_or_reset_gvg(10)
			else:
				_sync_gvg_bot_roster()
				_send_warp_to_base(sender_id, new_tm)
		elif kind == "enter_lobby":
			_player_lobby[sender_id] = true
			_player_spec[sender_id] = false
			if _players.has(sender_id):
				_players[sender_id]["lob"] = true
				_players[sender_id]["spec"] = false
			if _gvg_active:
				_sync_gvg_bot_roster()
		elif kind == "sfx_ev":
			_broadcast_sfx_ev(sender_id, str(d.get("s", "charge_ping_1")), Vector2(float(d.get("x", 52.0)), float(d.get("y", 52.0))))
		elif kind == "state":
			d.erase("t")
			d["tm"] = str(_player_teams.get(sender_id, "blue"))
			d["bot"] = false
			d["spec"] = bool(_player_spec.get(sender_id, false))
			d["lob"] = bool(_player_lobby.get(sender_id, false))
			d["dev"] = str(_player_dev.get(sender_id, "pc"))
			_players[sender_id] = d
		elif kind == "toggle_pvp":
			if not _gvg_active:
				_pvp_enabled = bool(d.get("v", not _pvp_enabled))
		elif kind == "gvg_cfg":
			var want_on: bool = bool(d.get("on", false))
			var want_bots: int = clampi(int(d.get("bots", _gvg_bot_size)), 0, MAX_PER_TEAM)
			var want_restart: bool = bool(d.get("rst", false))
			_player_lobby[sender_id] = false
			if d.has("spec"):
				_player_spec[sender_id] = bool(d["spec"])
				if _players.has(sender_id):
					_players[sender_id]["spec"] = bool(d["spec"])
					_players[sender_id]["lob"] = false
			if want_on:
				# Protect live multi-player 10v10 matches from random resets! Only allow mode resize/reset if <= 1 active human is playing!
				var can_reset_room: bool = (_count_total_active_humans() <= 1)
				if (not _gvg_active) or (want_restart and can_reset_room):
					_start_or_reset_gvg(want_bots)
				else:
					if can_reset_room:
						_gvg_bot_size = want_bots
					_sync_gvg_bot_roster()
					_send_warp_to_base(sender_id, str(_player_teams.get(sender_id, "blue")))
			else:
				if _count_total_active_humans() <= 1:
					_stop_gvg()
		elif kind == "set_spec":
			var want_sp: bool = bool(d.get("v", not bool(_player_spec.get(sender_id, false))))
			_player_spec[sender_id] = want_sp
			if _players.has(sender_id):
				_players[sender_id]["spec"] = want_sp
			if _gvg_active:
				_sync_gvg_bot_roster()
				_send_warp_to_base(sender_id, str(_player_teams.get(sender_id, "blue")))
		elif kind == "switch_team":
			var cur_tm: String = str(_player_teams.get(sender_id, "blue"))
			var dst_tm: String = "red" if cur_tm == "blue" else "blue"
			if _count_active_humans_on_team(dst_tm) < MAX_PER_TEAM:
				_player_teams[sender_id] = dst_tm
				if _players.has(sender_id):
					_players[sender_id]["tm"] = dst_tm
				if _gvg_active:
					_sync_gvg_bot_roster()
					_send_warp_to_base(sender_id, dst_tm)
		elif kind == "report_death":
			var killer_id: int = int(d.get("by", 0))
			var victim_tm: String = str(_player_teams.get(sender_id, "blue"))
			var killer_tm: String = "red" if victim_tm == "blue" else "blue"
			if killer_id > 0 and _player_teams.has(killer_id):
				killer_tm = str(_player_teams[killer_id])
			elif killer_id < 0 and _bots.has(killer_id):
				killer_tm = str(_bots[killer_id]["tm"])
			if killer_tm != victim_tm:
				_record_kill(killer_id, killer_tm, sender_id, _get_unit_name(sender_id))
		elif kind == "heal_ally":
			if _gvg_active and not bool(_player_spec.get(sender_id, false)):
				var h_tm: String = str(_player_teams.get(sender_id, "blue"))
				_apply_ally_heal_at(h_tm, Vector2(float(d.get("x", 52.0)), float(d.get("y", 52.0))), clampf(float(d.get("r", 4.5)), 1.0, 6.5), clampf(float(d.get("pct", 0.08)), 0.02, 0.20))
		elif kind == "vfx":
			d["from_id"] = sender_id
			var vfx_p := Vector2(float(d.get("fx", 52.0)), float(d.get("fy", 52.0)))
			var pkt_v: PackedByteArray = var_to_bytes(d)
			for pid in _players.keys():
				var ipid_vx: int = int(pid)
				if ipid_vx != sender_id and _is_peer_in_event_aoi(ipid_vx, vfx_p):
					_peer.set_target_peer(ipid_vx)
					_peer.put_packet(pkt_v)
		elif kind == "pvp_hit":
			if (_pvp_enabled or _gvg_active) and not bool(_player_spec.get(sender_id, false)) and not bool(_player_lobby.get(sender_id, false)):
				# Per-peer anti-spam rate limiter (max 30 hits/sec)
				var r_ms: int = Time.get_ticks_msec()
				var rl: Dictionary = _peer_hit_rl.get(sender_id, {"ms": r_ms, "cnt": 0}) as Dictionary
				if r_ms - int(rl["ms"]) >= 1000:
					rl["ms"] = r_ms
					rl["cnt"] = 0
				rl["cnt"] = int(rl["cnt"]) + 1
				_peer_hit_rl[sender_id] = rl
				if int(rl["cnt"]) <= 30:
					var to_id: int = int(d.get("to", 0))
					var atk_tm: String = str(_player_teams.get(sender_id, "blue"))
					var p_pull := Vector2(float(d.get("px", -999.0)), float(d.get("py", -999.0)))
					_apply_damage_to_unit(sender_id, atk_tm, to_id, float(d.get("d", 0.0)), bool(d.get("cr", false)), str(d.get("cc", "none")), float(d.get("cs", 0.0)), p_pull)
		elif kind == "mob_dmg":
			if not _gvg_active:
				var pkt_m: PackedByteArray = var_to_bytes(d)
				for pid in _players.keys():
					if int(pid) != sender_id:
						_peer.set_target_peer(int(pid))
						_peer.put_packet(pkt_m)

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
			var all_wire: Dictionary = {}
			var blue_tot: int = 0
			var red_tot: int = 0
			var on_pc: int = 0
			var on_mob: int = 0
			for pid_k in _players.keys():
				var ipid: int = int(pid_k)
				var pd_w: Dictionary = _players[ipid] as Dictionary
				if str(_player_dev.get(ipid, "pc")) == "mobile":
					on_mob += 1
				else:
					on_pc += 1
				all_wire[ipid] = pd_w
				if not bool(_player_spec.get(ipid, false)) and not bool(_player_lobby.get(ipid, false)):
					if str(pd_w.get("tm", "blue")) == "blue": blue_tot += 1
					else: red_tot += 1
			for bid_k in _bots.keys():
				var b_w: Dictionary = _bots[int(bid_k)] as Dictionary
				all_wire[int(bid_k)] = _build_bot_wire_dict(b_w)
				if str(b_w["tm"]) == "blue": blue_tot += 1
				else: red_tot += 1
			var gvg_d: Dictionary = {
				"on": _gvg_active, "bsz": _gvg_bot_size,
				"bs": snappedf(_blue_score, 0.1), "rs": snappedf(_red_score, 0.1),
				"ws": WIN_SCORE, "tl": snappedf(_match_time, 0.2),
				"fo": _flag_owner, "fp": snappedf(_flag_prog, 0.5), "fc": _flag_contested,
				"bc": blue_tot, "rc": red_tot, "bk": _blue_kills, "rk": _red_kills,
				"wn": _winner, "rt": snappedf(_restart_t, 0.2),
				"fx": FLAG_POS.x, "fy": FLAG_POS.y, "fr": FLAG_RADIUS,
				"bx": _get_team_base("blue").x, "by": _get_team_base("blue").y, "rx": _get_team_base("red").x, "ry": _get_team_base("red").y,
				"br": BASE_SAFE_R,
				"on_tot": _players.size(), "on_pc": on_pc, "on_mob": on_mob,
			}
			var spec_snap: PackedByteArray = PackedByteArray()
			var lob_snap: PackedByteArray = var_to_bytes({"t": "world", "pvp": _pvp_enabled, "gvg": gvg_d, "p": {}})
			var send_lob_now: bool = ((now_ms / 500) != ((now_ms - int(1000.0 / bc_hz)) / 500))
			for pid in _players.keys():
				var ipid2: int = int(pid)
				if bool(_player_lobby.get(ipid2, false)):
					# Lobby peers get a tiny ~120-byte heartbeat at 2 Hz (eliminates Buffer payload full & -95% Lobby CPU/traffic!)
					if send_lob_now:
						_peer.set_target_peer(ipid2)
						_peer.put_packet(lob_snap)
				elif bool(_player_spec.get(ipid2, false)):
					if spec_snap.is_empty():
						spec_snap = var_to_bytes({"t": "world", "pvp": _pvp_enabled, "gvg": gvg_d, "p": all_wire})
					_peer.set_target_peer(ipid2)
					_peer.put_packet(spec_snap)
				else:
					# Camera-View AOI World Snapshot: send ONLY self + combatants within 19.5m of this player's camera!
					var me_d2: Dictionary = _players.get(ipid2, {}) as Dictionary
					var me_p2 := Vector2(float(me_d2.get("x", 52.0)), float(me_d2.get("y", 52.0)))
					var aoi_wire: Dictionary = {}
					for uk in all_wire.keys():
						var iuk: int = int(uk)
						var ud: Dictionary = all_wire[uk] as Dictionary
						if iuk == ipid2:
							aoi_wire[iuk] = ud
						else:
							var up2 := Vector2(float(ud.get("x", 52.0)), float(ud.get("y", 52.0)))
							if me_p2.distance_squared_to(up2) <= SERVER_AOI_UNIT_R2:
								aoi_wire[iuk] = ud
					var aoi_snap: PackedByteArray = var_to_bytes({"t": "world", "pvp": _pvp_enabled, "gvg": gvg_d, "p": aoi_wire})
					_peer.set_target_peer(ipid2)
					_peer.put_packet(aoi_snap)
	# Flush all outbound pong / hit / vfx / world packets immediately in the SAME server tick (shaves ~33-44ms off Ping!)
	# Engine.max_fps = 30 already paces the main loop cleanly at ~2.5% CPU without double-sleeping in OS.delay_msec!
	_peer.poll()
	return false
