class_name OnlineWsSession
extends Node
## IRON CRYPT — Zero-Friction WebSocket Multiplayer Session (Web HTML5 + PC + Mobile Cross-Play!)
## - Uses `WebSocketMultiplayerPeer` in clean Packet mode (ZERO RPC scene-path mismatch between Headless Server & Web/PC clients!).
## - On Web (`OS.has_feature("web")`), auto-discovers `wss://<same-host>/ws` and joins automatically!
## - Syncs Remote 3D Players (pos, elev_y, facing, animations, full equipped gear, Mech [R], HP/shield, skills/VFX) + Co-op Monsters + Friendly PvP!

signal status_changed(status_text: String, online_count: int)
signal remote_vfx_received(peer_id: int, vfx_data: Dictionary)
signal remote_sfx_received(from_id: int, sfx_id: String, pos: Vector2)
signal pvp_hit_received(attacker_id: int, dmg: float, is_crit: bool, cc_type: String, cc_sec: float, pull_pos: Vector2)
signal bot_telegraph_received(td: Dictionary)
signal kill_event_received(ev: Dictionary)
signal pvp_mode_changed(enabled: bool)
signal gvg_state_changed(gvg_data: Dictionary)
signal gvg_warp_requested(sim_pos: Vector2, team: String, is_spectator: bool)
signal ally_heal_received(center: Vector2, radius: float, pct: float)
signal party_aura_received(cid: String, center: Vector2, radius: float)
signal lobby_denied(msg: String)
signal peer_left(peer_id: int)

const ArenaMap := preload("res://scripts/view_3d/gvg_arena_builder.gd")
const BinCodec := preload("res://scripts/net/net_binary_codec.gd")
const SEND_INTERVAL: float = 0.045 # ~22 Hz ultra-responsive state sync

var peer: WebSocketMultiplayerPeer = null
var is_connected_online: bool = false
var is_connecting: bool = false
var my_peer_id: int = 0
var my_name: String = "อัศวินรูน"
var my_team: String = "blue" # "blue" | "red"
var my_spectator: bool = false
var my_device: String = "pc" # "pc" | "mobile"
var in_lobby: bool = false
var last_hit_sid: String = ""
var last_hit_aoe: bool = false
var last_hit_shb: bool = false
var last_hit_ah: float = 0.0
var last_hit_ap: float = 0.0
var last_hit_ab: float = 0.0
var last_warp_is_reset: bool = false
var last_heal_from_id: int = 0
var ping_ms: int = 0
var online_total: int = 1
var online_pc: int = 1
var online_mob: int = 0
var _ping_acc: float = 0.0
var _last_frame_ms: float = 16.0
var server_url: String = ""
var pvp_enabled: bool = false
var gvg_active: bool = false
var gvg_state: Dictionary = {
	"on": false, "bsz": 5, "bs": 0.0, "rs": 0.0, "ws": 150.0, "tl": 180.0,
	"fo": "neutral", "fp": 0.0, "fc": false, "bc": 0, "rc": 0, "bk": 0, "rk": 0,
	"wn": "", "rt": 0.0, "fx": 52.0, "fy": 52.0, "fr": 6.0,
	"bx": 30.8, "by": 52.0, "rx": 73.2, "ry": 52.0, "br": 4.5,
}

# Remote players keyed by peer_id (int) -> Dictionary with interpolated display state
var remote_players: Dictionary = {}
# Battlefield-wide floating combat numbers ({pos: Vector2, amt: int, heal: bool}) drained by iron_crypt_main.gd
var remote_num_events: Array[Dictionary] = []
# Authoritative monster HP/pos overrides from room host/leader
var synced_monsters: Dictionary = {}

var _send_acc: float = 0.0
var _reconnect_t: float = 0.0
var _auto_reconnect: bool = false
var _last_status: String = "ออฟไลน์"
var _server_supports_bin: bool = false
var _remote_profiles: Dictionary = {} # uid -> static profile dict pushed once by server
var _last_sent_prof_sig: String = ""
var _bin_unit_scratch: Dictionary = {}


func get_default_web_ws_url() -> String:
	if OS.has_feature("web"):
		var proto: String = str(JavaScriptBridge.eval("window.location.protocol", true))
		var host: String = str(JavaScriptBridge.eval("window.location.host", true))
		if not host.is_empty():
			var ws_proto: String = "wss" if proto.begins_with("https") else "ws"
			return "%s://%s/ws" % [ws_proto, host]
	return "ws://127.0.0.1:8080/ws"


func auto_connect_if_web() -> void:
	if OS.has_feature("web"):
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		my_name = "อัศวิน#%d" % rng.randi_range(100, 999)
		connect_to_server(get_default_web_ws_url(), true)


func connect_to_server(url: String, auto_retry: bool = true) -> void:
	disconnect_session()
	server_url = url.strip_edges()
	if server_url.is_empty():
		server_url = get_default_web_ws_url()
	_auto_reconnect = auto_retry
	peer = WebSocketMultiplayerPeer.new()
	peer.inbound_buffer_size = 1048576
	peer.outbound_buffer_size = 1048576
	peer.max_queued_packets = 1024
	var err: Error = peer.create_client(server_url)
	if err != OK:
		_set_status("เชื่อมไม่สำเร็จ (%d)" % err)
		peer = null
		_reconnect_t = 3.0 if _auto_reconnect else 0.0
		return
	is_connecting = true
	is_connected_online = false
	_set_status("กำลังเข้าห้อง...")


func _exit_tree() -> void:
	disconnect_session()


func disconnect_session() -> void:
	_auto_reconnect = false
	_reconnect_t = 0.0
	if peer != null:
		peer.close()
		peer = null
	for pid in remote_players.keys():
		peer_left.emit(int(pid))
	remote_players.clear()
	_remote_profiles.clear()
	_last_sent_prof_sig = ""
	_server_supports_bin = false
	synced_monsters.clear()
	is_connected_online = false
	is_connecting = false
	my_peer_id = 0
	ping_ms = 0
	online_total = 0
	online_pc = 0
	online_mob = 0
	_set_status("ออฟไลน์")


func toggle_pvp_mode() -> void:
	if not is_connected_online:
		return
	_send_dict({"t": "toggle_pvp", "v": not pvp_enabled})


func join_playtest_arena(nick: String = "", spectator: bool = false, hero_dict: Dictionary = {}) -> void:
	if not nick.strip_edges().is_empty():
		my_name = nick.strip_edges().substr(0, 16)
	in_lobby = false
	my_spectator = spectator
	if not is_connected_online:
		return
	if not hero_dict.is_empty():
		_send_hero_profile_if_changed(hero_dict)
	_send_dict({"t": "join_arena", "nm": my_name, "spec": spectator})


func enter_playtest_lobby() -> void:
	in_lobby = true
	my_spectator = false
	if not is_connected_online:
		return
	_send_dict({"t": "enter_lobby"})


func broadcast_sfx_ev(sfx_id: String, pos: Vector2) -> void:
	if not is_connected_online:
		return
	_send_dict({"t": "sfx_ev", "s": sfx_id, "x": snappedf(pos.x, 0.1), "y": snappedf(pos.y, 0.1)})


func set_gvg_mode(active: bool, bot_size: int = 5, restart: bool = false, spectator: bool = false) -> void:
	if not is_connected_online:
		return
	in_lobby = false
	my_spectator = spectator if active else false
	_send_dict({"t": "gvg_cfg", "on": active, "bots": clampi(bot_size, 0, 20), "rst": restart, "spec": my_spectator})


func set_spectator(enabled: bool) -> void:
	if not is_connected_online or not gvg_active:
		return
	my_spectator = enabled
	_send_dict({"t": "set_spec", "v": enabled})


func send_ally_heal(center: Vector2, rad: float, pct: float) -> void:
	if not is_connected_online or not gvg_active or my_spectator:
		return
	_send_dict({"t": "heal_ally", "x": snappedf(center.x, 0.05), "y": snappedf(center.y, 0.05), "r": rad, "pct": pct})


func switch_team() -> void:
	if not is_connected_online:
		return
	_send_dict({"t": "switch_team"})


func report_death(killer_id: int) -> void:
	if not is_connected_online or not gvg_active:
		return
	_send_dict({"t": "report_death", "by": killer_id})


func is_remote_enemy(rp: Dictionary) -> bool:
	if gvg_active:
		return str(rp.get("gvg_team", "red")) != my_team
	return pvp_enabled


func get_team_gvg_base(tm: String) -> Vector2:
	if tm == "red":
		return Vector2(float(gvg_state.get("rx", 73.2)), float(gvg_state.get("ry", 52.0)))
	return Vector2(float(gvg_state.get("bx", 30.8)), float(gvg_state.get("by", 52.0)))


func get_my_gvg_base() -> Vector2:
	return get_team_gvg_base(my_team)


func _clamp_arena_pos(pos: Vector2) -> Vector2:
	if not gvg_active:
		return pos
	return ArenaMap.clamp_pos_against_arena(pos, 0.55, true)


func is_remote_hidden_in_bush(rp: Dictionary, viewer_pos: Vector2) -> bool:
	## RoV/LoL Forest Ambush Bush Stealth: hides enemy inside bush unless viewer is in the same bush, within 2.6m, or enemy is attacking/casting!
	if not gvg_active or my_spectator or rp.is_empty() or not bool(rp.get("alive", true)):
		return false
	if not is_remote_enemy(rp):
		return false
	var rpos: Vector2 = rp.get("pos", Vector2(52.0, 52.0)) as Vector2
	var b_idx: int = ArenaMap.get_ambush_bush_index(rpos)
	if b_idx < 0:
		return false
	if float(rp.get("atk_anim_t", 0.0)) > 0.04 or float(rp.get("skill_anim_t", 0.0)) > 0.04 or float(rp.get("whirlwind_t", 0.0)) > 0.04 or float(rp.get("hurt_flash", 0.0)) > 0.04:
		return false
	if ArenaMap.get_ambush_bush_index(viewer_pos) == b_idx:
		return false
	if viewer_pos.distance_squared_to(rpos) <= ArenaMap.AMBUSH_REVEAL_PROX * ArenaMap.AMBUSH_REVEAL_PROX:
		return false
	return true


func is_remote_targetable_for_hit(rp: Dictionary) -> bool:
	## Anti-Ghost-Hit check: skip damage/hit prediction ONLY if dead, in Dash iframe, or resting in Safe Base!
	## NOTE: Ghost Hood `buff_vanish_t` hides visuals/auto-lock ONLY — NEVER grants 2.0s AoE-proof God-Mode!
	if rp.is_empty() or not bool(rp.get("alive", true)):
		return false
	if float(rp.get("iframe_t", 0.0)) > 0.02:
		return false
	if gvg_active:
		var r_tm: String = str(rp.get("gvg_team", "red"))
		var r_base: Vector2 = get_team_gvg_base(r_tm)
		var br: float = float(gvg_state.get("br", 4.6))
		if (rp.get("pos", Vector2(52.0, 52.0)) as Vector2).distance_to(r_base) <= br:
			return false
	return true


func apply_predicted_hit_on_remote(target_peer_id: int, raw_dmg: float, cc_type: String = "none", cc_sec: float = 0.0, pull_pos: Vector2 = Vector2(-999.0, -999.0), is_heavy: bool = false) -> void:
	## 0ms Client-Side Hit, Shield/HP, CC & Hook-Pull Prediction with Anti-Rubber-Band Guards!
	if not remote_players.has(target_peer_id) or raw_dmg <= 0.0:
		return
	var rp: Dictionary = remote_players[target_peer_id] as Dictionary
	if not is_remote_targetable_for_hit(rp):
		return
	var arm: float = maxf(0.0, float(rp.get("armor", 50.0)))
	var rem: float = maxf(1.0, raw_dmg * (100.0 / (100.0 + arm)))
	var msh: float = float(rp.get("mech_shield", 0.0))
	if msh > 0.0:
		var abs_m: float = minf(msh, rem)
		rp["mech_shield"] = msh - abs_m
		rem -= abs_m
	var sh: float = float(rp.get("shield", 0.0))
	if sh > 0.0 and rem > 0.0:
		var abs_s: float = minf(sh, rem)
		rp["shield"] = sh - abs_s
		rem -= abs_s
	if rem > 0.0:
		rp["hp"] = maxi(1, int(rp.get("hp", 100)) - int(round(rem)))
	rp["pred_hp_hold_t"] = 0.22
	rp["pred_floor_hp"] = int(rp.get("hp", 100))
	rp["pred_floor_sh"] = float(rp.get("shield", 0.0)) + float(rp.get("mech_shield", 0.0))
	rp["pred_floor_t"] = 0.48
	rp["hurt_flash"] = 0.22
	rp["hit_flash_t"] = 0.16
	rp["hit_recoil_t"] = 0.17 if is_heavy else 0.14
	rp["hitstop_t"] = 0.044 if is_heavy else 0.032
	rp["just_hit_ev"] = true

	var has_pull: bool = (pull_pos.x > -500.0)
	var pull_imm: float = float(rp.get("pull_imm_t", 0.0))
	if has_pull and pull_imm <= 0.0:
		var dst_p: Vector2 = _clamp_arena_pos(pull_pos)
		var cur_p_r: Vector2 = rp.get("pos", dst_p) as Vector2
		var p_dist: float = cur_p_r.distance_to(dst_p)
		var p_dur: float = clampf(0.28 + p_dist * 0.055, 0.34, 0.48)
		# Smooth Ease-Out Pull Prediction (ZERO 1-frame teleport snapping!)
		rp["pull_from"] = cur_p_r
		rp["pull_to"] = dst_p
		rp["pull_dur"] = p_dur
		rp["pull_t"] = p_dur
		rp["tgt_pos"] = dst_p
		rp["srv_pos"] = dst_p
		rp["vel"] = Vector2.ZERO
		if cc_type in ["stun", "armor_stun"]:
			rp["stun_t"] = maxf(float(rp.get("stun_t", 0.0)), minf(1.0, cc_sec))
		else:
			rp["slow_t"] = maxf(float(rp.get("slow_t", 0.0)), maxf(0.55, cc_sec))
		rp["pull_imm_t"] = 4.0
		rp["pred_pull_hold_t"] = p_dur + 0.08
	elif pull_imm <= 0.0 and cc_sec > 0.05:
		if cc_type == "armor_stun":
			rp["armor_break_t"] = maxf(float(rp.get("armor_break_t", 0.0)), 5.0)
		if (cc_type == "stun" or cc_type == "armor_stun") and str(rp.get("head_id", "")) != "captain_hat":
			rp["stun_t"] = maxf(float(rp.get("stun_t", 0.0)), minf(1.0, cc_sec))
			rp["vel"] = Vector2.ZERO
		elif cc_type == "slow":
			rp["slow_t"] = maxf(float(rp.get("slow_t", 0.0)), minf(1.6, cc_sec))


func force_send_hero_state(sim) -> void:
	## Immediately transmits & flushes Hero state (e.g. when pressing Space Dash so Server gets +80ms Favor-the-Dodger iframe immediately!)
	if not is_connected_online or peer == null or sim == null or sim.hero.is_empty():
		return
	_send_acc = 0.0
	_send_hero_state_packet(sim.hero)
	peer.poll()


func broadcast_skill_vfx(vfx_kind: String, from_p: Vector2, to_p: Vector2, rad: float, col: Color, is_mech: bool, skill_name: String = "") -> void:
	if not is_connected_online:
		return
	var pkt_v: Dictionary = {
		"t": "vfx", "k": vfx_kind,
		"fx": snappedf(from_p.x, 0.02), "fy": snappedf(from_p.y, 0.02),
		"tx": snappedf(to_p.x, 0.02), "ty": snappedf(to_p.y, 0.02),
		"r": snappedf(rad, 0.05), "c": col.to_html(false), "m": is_mech,
	}
	if not skill_name.is_empty():
		pkt_v["sn"] = skill_name
	_send_dict(pkt_v)


func send_pvp_hit(target_peer_id: int, dmg: float, is_crit: bool, cc_type: String = "none", cc_sec: float = 0.0, pull_pos: Vector2 = Vector2(-999.0, -999.0), skill_id: String = "", is_aoe: bool = false, shield_break: bool = false, anti_heal_sec: float = 0.0, armor_pen: float = 0.0, armor_break_sec: float = 0.0) -> void:
	if not is_connected_online or (not pvp_enabled and not gvg_active):
		return
	var pkt: Dictionary = {
		"t": "pvp_hit", "to": target_peer_id, "d": snappedf(dmg, 0.1),
		"cr": is_crit, "cc": cc_type, "cs": snappedf(cc_sec, 0.05),
	}
	if not skill_id.is_empty():
		pkt["sid"] = skill_id
	if is_aoe:
		pkt["aoe"] = true
	if shield_break:
		pkt["shb"] = true
	if anti_heal_sec > 0.05:
		pkt["ah"] = snappedf(anti_heal_sec, 0.1)
	if armor_pen > 0.01:
		pkt["ap"] = snappedf(clampf(armor_pen, 0.0, 0.45), 0.02)
	if armor_break_sec > 0.05:
		pkt["ab"] = snappedf(clampf(armor_break_sec, 0.5, 6.0), 0.1)
	if pull_pos.x > -500.0:
		pkt["px"] = snappedf(pull_pos.x, 0.02)
		pkt["py"] = snappedf(pull_pos.y, 0.02)
	_send_dict(pkt)
	if peer != null:
		peer.poll() # Immediate same-frame WebSocket flush for 0-wait hit delivery!


func send_mob_damage(mob_idx: int, dmg: float) -> void:
	if not is_connected_online or dmg <= 0.0:
		return
	_send_dict({"t": "mob_dmg", "i": mob_idx, "d": snappedf(dmg, 0.1)})


func send_party_aura(cid: String, center: Vector2, radius: float = 5.5) -> void:
	if not is_connected_online or cid.is_empty():
		return
	_send_dict({"t": "party_aura", "cid": cid, "x": snappedf(center.x, 0.05), "y": snappedf(center.y, 0.05), "r": snappedf(radius, 0.1)})


func step(dt: float, sim) -> void:
	_last_frame_ms = lerpf(_last_frame_ms, clampf(dt * 1000.0, 8.0, 140.0), 0.35)
	if peer == null:
		if _auto_reconnect and _reconnect_t > 0.0:
			_reconnect_t -= dt
			if _reconnect_t <= 0.0:
				connect_to_server(server_url, true)
		return

	peer.poll()
	var st: MultiplayerPeer.ConnectionStatus = peer.get_connection_status()
	if st == MultiplayerPeer.CONNECTION_DISCONNECTED:
		var was_conn: bool = is_connected_online or is_connecting
		peer = null
		is_connected_online = false
		is_connecting = false
		my_peer_id = 0
		ping_ms = 0
		online_total = 0
		online_pc = 0
		online_mob = 0
		for pid in remote_players.keys():
			peer_left.emit(int(pid))
		remote_players.clear()
		_remote_profiles.clear()
		_last_sent_prof_sig = ""
		_server_supports_bin = false
		synced_monsters.clear()
		remote_num_events.clear()
		if was_conn:
			_set_status("หลุดจากห้อง (กำลังเชื่อมใหม่...)" if _auto_reconnect else "ออฟไลน์")
		_reconnect_t = 2.5 if _auto_reconnect else 0.0
		return

	if st == MultiplayerPeer.CONNECTION_CONNECTED and not is_connected_online:
		is_connected_online = true
		is_connecting = false
		my_peer_id = peer.get_unique_id()
		online_total = maxi(1, online_total)
		_remote_profiles.clear()
		_last_sent_prof_sig = ""
		_server_supports_bin = false
		_set_status("ออนไลน์ (%d คน)" % online_total)
		_send_dict({"t": "hello", "nm": my_name, "dev": my_device, "bin": true})
		_send_dict({"t": "ping", "ts": Time.get_ticks_msec()})
		if not in_lobby:
			if sim != null and not sim.hero.is_empty():
				_send_hero_profile_if_changed(sim.hero)
			_send_dict({"t": "join_arena", "nm": my_name, "spec": my_spectator})

	# Receive incoming packets from Dedicated Room Server:
	# SRV-OPT-1: Coalesce queued binary `PKT_WORLD` snapshots in O(1) WITHOUT parsing discarded frames!
	var latest_bin_world: PackedByteArray = PackedByteArray()
	var latest_world_pkt: Dictionary = {}
	var got_warp_this_frame: bool = false
	while peer != null and peer.get_available_packet_count() > 0:
		var raw: PackedByteArray = peer.get_packet()
		if BinCodec.is_binary_packet(raw):
			_server_supports_bin = true
			if raw[1] == BinCodec.PKT_WORLD:
				latest_bin_world = raw
			continue
		var parsed: Variant = bytes_to_var(raw)
		if typeof(parsed) == TYPE_DICTIONARY:
			var pd_in: Dictionary = parsed as Dictionary
			var pk_t: String = str(pd_in.get("t", ""))
			if pk_t == "world":
				latest_world_pkt = pd_in
			else:
				if pk_t == "gvg_warp":
					got_warp_this_frame = true
				_handle_packet(pd_in, sim)
	if not latest_bin_world.is_empty():
		_handle_binary_world_packet(latest_bin_world, got_warp_this_frame)
	elif not latest_world_pkt.is_empty():
		_handle_packet(latest_world_pkt, sim, got_warp_this_frame)

	# Smoothly interpolate + 0.06s Pillar-Clamped Dead-Reckoning on remote fighters (60-144 FPS silk-smooth, zero pillar overshoot!)
	for pid in remote_players.keys():
		var rp: Dictionary = remote_players[pid] as Dictionary
		rp["pred_hp_hold_t"] = maxf(0.0, float(rp.get("pred_hp_hold_t", 0.0)) - dt)
		rp["pred_floor_t"] = maxf(0.0, float(rp.get("pred_floor_t", 0.0)) - dt)
		rp["pred_pull_hold_t"] = maxf(0.0, float(rp.get("pred_pull_hold_t", 0.0)) - dt)
		rp["iframe_t"] = maxf(0.0, float(rp.get("iframe_t", 0.0)) - dt)
		rp["pull_imm_t"] = maxf(0.0, float(rp.get("pull_imm_t", 0.0)) - dt)
		rp["skill_bar_t"] = maxf(0.0, float(rp.get("skill_bar_t", 0.0)) - dt)
		if int(rp.get("heal_acc", 0)) > 0:
			var ht_n: float = float(rp.get("heal_acc_t", 0.0)) + dt
			rp["heal_acc_t"] = ht_n
			if ht_n >= 0.34:
				var h_amt_f: int = int(rp.get("heal_acc", 0))
				rp["heal_acc"] = 0
				rp["heal_acc_t"] = 0.0
				if h_amt_f >= 12 and bool(rp.get("alive", true)) and remote_num_events.size() < 32:
					remote_num_events.append({"pos": rp.get("pos", Vector2(52.0, 52.0)) as Vector2, "amt": h_amt_f, "heal": true})

		# Smoothly glide HP bar back if a predicted hit expired higher on server (zero jarring HP rubber-band!)
		if float(rp.get("pred_hp_hold_t", 0.0)) <= 0.0 and rp.has("srv_hp"):
			var cur_hp_v: int = int(rp.get("hp", 100))
			var srv_hp_v: int = int(rp.get("srv_hp", cur_hp_v))
			if cur_hp_v != srv_hp_v:
				var step_hp: int = maxi(1, int(round(2600.0 * dt)))
				rp["hp"] = mini(srv_hp_v, cur_hp_v + step_hp) if cur_hp_v < srv_hp_v else srv_hp_v

		var cur_p: Vector2 = rp.get("pos", Vector2(52.0, 52.0)) as Vector2
		var tgt_p: Vector2 = rp.get("tgt_pos", cur_p) as Vector2
		if float(rp.get("pull_t", 0.0)) > 0.0:
			var next_pt: float = maxf(0.0, float(rp["pull_t"]) - dt)
			rp["pull_t"] = next_pt
			var p_dur_r: float = maxf(0.08, float(rp.get("pull_dur", 0.38)))
			var prog_r: float = clampf(1.0 - next_pt / p_dur_r, 0.0, 1.0)
			var ease_r: float = 1.0 - (1.0 - prog_r) * (1.0 - prog_r)
			rp["pos"] = _clamp_arena_pos((rp.get("pull_from", cur_p) as Vector2).lerp(rp.get("pull_to", tgt_p) as Vector2, ease_r))
		else:
			if float(rp.get("pred_pull_hold_t", 0.0)) <= 0.0:
				var vel_r: Vector2 = rp.get("vel", Vector2.ZERO) as Vector2
				if bool(rp.get("is_moving", false)) and float(rp.get("stun_t", 0.0)) <= 0.0 and vel_r.length_squared() > 0.01:
					var age_n: float = minf(0.06, float(rp.get("snap_age", 0.0)) + dt)
					rp["snap_age"] = age_n
					var srv_p: Vector2 = rp.get("srv_pos", tgt_p) as Vector2
					tgt_p = _clamp_arena_pos(srv_p + vel_r * age_n)
					rp["tgt_pos"] = tgt_p
			rp["pos"] = _clamp_arena_pos(cur_p.lerp(tgt_p, minf(1.0, dt * 18.0)))
		rp["elev_y"] = lerpf(float(rp.get("elev_y", 0.0)), float(rp.get("tgt_elev_y", 0.0)), minf(1.0, dt * 18.0))
		rp["visual_facing"] = lerp_angle(float(rp.get("visual_facing", 0.0)), float(rp.get("tgt_facing", 0.0)), minf(1.0, dt * 20.0))
		rp["atk_anim_t"] = maxf(0.0, float(rp.get("atk_anim_t", 0.0)) - dt)
		rp["skill_anim_t"] = maxf(0.0, float(rp.get("skill_anim_t", 0.0)) - dt)
		rp["whirlwind_t"] = maxf(0.0, float(rp.get("whirlwind_t", 0.0)) - dt)
		rp["stun_t"] = maxf(0.0, float(rp.get("stun_t", 0.0)) - dt)
		rp["slow_t"] = maxf(0.0, float(rp.get("slow_t", 0.0)) - dt)
		rp["armor_break_t"] = maxf(0.0, float(rp.get("armor_break_t", 0.0)) - dt)
		rp["buff_vanish_t"] = maxf(0.0, float(rp.get("buff_vanish_t", 0.0)) - dt)
		rp["hurt_flash"] = maxf(0.0, float(rp.get("hurt_flash", 0.0)) - dt)
		rp["hit_flash_t"] = maxf(0.0, float(rp.get("hit_flash_t", 0.0)) - dt)
		rp["hit_recoil_t"] = maxf(0.0, float(rp.get("hit_recoil_t", 0.0)) - dt)
		rp["hitstop_t"] = maxf(0.0, float(rp.get("hitstop_t", 0.0)) - dt)
		if bool(rp.get("is_moving", false)):
			rp["walk_phase"] = float(rp.get("walk_phase", 0.0)) + dt * 9.5

	# Periodic lightweight Ping measurement (every 1.5s) for live Ping HUD!
	var flushed_any: bool = false
	if is_connected_online:
		_ping_acc += dt
		if _ping_acc >= 1.5:
			_ping_acc = 0.0
			_send_dict({"t": "ping", "ts": Time.get_ticks_msec()})
			flushed_any = true

	# Send local Hero state at ~22 Hz (44-byte Binary Packet + on-change Profile!) -> skip while in Lobby!
	if is_connected_online and not in_lobby and sim != null and not sim.hero.is_empty():
		_send_acc += dt
		if _send_acc >= SEND_INTERVAL:
			_send_acc = 0.0
			_send_hero_state_packet(sim.hero)
			flushed_any = true
	if flushed_any and peer != null:
		peer.poll()


func _send_hero_profile_if_changed(h: Dictionary) -> void:
	var lv_v: int = int(h.get("lv", 20))
	var pl_v: int = int(h.get("plus_lv", 0))
	var arm_v: int = int(round(float(h.get("armor", 50.0))))
	var w_v: String = str(h.get("weapon_id", "cutlass"))
	var gn_v: String = str(h.get("gender", "m"))
	var hd_v: String = str(h.get("head_id", "ghost_hood"))
	var ch_v: String = str(h.get("chest_id", "pirate_coat"))
	var bt_v: String = str(h.get("boots_id", "captain_boots"))
	var pt_v: String = str(h.get("pet_id", "clockwork_parrot"))
	var mid_v: String = str(h.get("mech_id", "blade_bot"))
	var msk_v: int = int(h.get("mech_skin", 0))
	var prof_sig: String = "%s|%s|%d|%d|%d|%s|%s|%s|%s|%s|%s|%s|%d" % [
		my_name, my_device, lv_v, pl_v, arm_v, w_v, gn_v, hd_v, ch_v, bt_v, pt_v, mid_v, msk_v
	]
	if prof_sig != _last_sent_prof_sig:
		_last_sent_prof_sig = prof_sig
		_send_dict({
			"t": "profile", "nm": my_name, "dev": my_device,
			"lv": lv_v, "pl": pl_v, "arm": arm_v,
			"w": w_v, "gn": gn_v, "hd": hd_v, "ch": ch_v, "bt": bt_v,
			"pt": pt_v, "mid": mid_v, "msk": msk_v,
		})


func _send_hero_state_packet(h: Dictionary) -> void:
	if peer == null or not is_connected_online:
		return
	if not _server_supports_bin:
		# Legacy fallback until server acknowledges binary protocol (`hello_ack bin:true` or first `0xAF` packet)!
		var hp_pos: Vector2 = h["pos"] as Vector2
		_send_dict({
			"t": "state",
			"nm": my_name, "spec": my_spectator, "lob": in_lobby, "dev": my_device,
			"x": snappedf(hp_pos.x, 0.01), "y": snappedf(hp_pos.y, 0.01),
			"ey": snappedf(float(h.get("elev_y", 0.0)), 0.02),
			"f": snappedf(float(h.get("visual_facing", h.get("facing", 0.0))), 0.02),
			"mv": bool(h.get("is_moving", false)), "al": bool(h.get("alive", true)),
			"hp": int(h.get("hp", 100)), "mhp": int(h.get("max_hp", 100)),
			"sh": int(round(float(h.get("shield", 0.0)))),
			"msh": int(round(float(h.get("mech_shield", 0.0)))),
			"mshm": int(round(float(h.get("mech_shield_max", 0.0)))),
			"arm": int(round(float(h.get("armor", 50.0)))),
			"lv": int(h.get("lv", 20)), "pl": int(h.get("plus_lv", 0)),
			"w": str(h.get("weapon_id", "cutlass")), "gn": str(h.get("gender", "m")),
			"hd": str(h.get("head_id", "ghost_hood")), "ch": str(h.get("chest_id", "pirate_coat")),
			"bt": str(h.get("boots_id", "captain_boots")), "pt": str(h.get("pet_id", "clockwork_parrot")),
			"mid": str(h.get("mech_id", "blade_bot")), "msk": int(h.get("mech_skin", 0)),
			"mt": snappedf(float(h.get("mech_active_t", 0.0)), 0.05),
			"aa": snappedf(float(h.get("atk_anim_t", 0.0)), 0.02),
			"sa": snappedf(float(h.get("skill_anim_t", 0.0)), 0.02),
			"ww": snappedf(float(h.get("whirlwind_t", 0.0)), 0.02),
			"st": snappedf(float(h.get("stun_t", 0.0)), 0.05),
			"sl": snappedf(maxf(float(h.get("slow_t", 0.0)), float(h.get("heavy_slow_t", 0.0))), 0.05),
			"ab": snappedf(float(h.get("armor_break_t", 0.0)), 0.05),
			"ah": snappedf(float(h.get("anti_heal_t", 0.0)), 0.05),
			"bls": snappedf(float(h.get("buff_lifesteal_t", 0.0)), 0.1),
			"bref": snappedf(float(h.get("buff_dr_t", 0.0)), 0.1),
			"bfr": snappedf(float(h.get("buff_frenzy_t", 0.0)), 0.1),
			"bbst": snappedf(maxf(float(h.get("buff_bastion_t", 0.0)), float(h.get("buff_anchor_t", 0.0))), 0.1),
			"spb": (float(h.get("buff_dash_sprint_t", 0.0)) > 0.0 or float(h.get("buff_medic_sprint_t", 0.0)) > 0.0 or float(h.get("buff_frenzy_t", 0.0)) > 0.0 or float(h.get("buff_vanish_t", 0.0)) > 0.0 or float(h.get("buff_swift_t", 0.0)) > 0.0),
			"van": snappedf(float(h.get("buff_vanish_t", 0.0)), 0.05),
			"ifm": snappedf(float(h.get("iframe_t", 0.0)), 0.05),
			"pim": snappedf(maxf(float(h.get("pull_imm_t", 0.0)), float(h.get("cc_immune_t", 0.0))), 0.05),
		})
		return
	_send_hero_profile_if_changed(h)
	var bin_pkt: PackedByteArray = BinCodec.encode_client_state_pkt(h, my_peer_id, my_team, my_spectator, in_lobby)
	peer.set_target_peer(1)
	peer.put_packet(bin_pkt)


func _apply_profile_to_rp(rp: Dictionary, prof: Dictionary, pid: int) -> void:
	rp["name_th"] = str(prof.get("nm", rp.get("name_th", "เพื่อน#%d" % pid)))
	rp["lv"] = int(prof.get("lv", rp.get("lv", 20)))
	rp["armor"] = float(prof.get("arm", rp.get("armor", 50.0)))
	rp["role"] = str(prof.get("rl", rp.get("role", "")))
	rp["dev"] = str(prof.get("dev", rp.get("dev", "pc")))
	rp["weapon_id"] = str(prof.get("w", rp.get("weapon_id", "cutlass")))
	rp["head_id"] = str(prof.get("hd", rp.get("head_id", "ghost_hood")))
	rp["gender"] = str(prof.get("gn", rp.get("gender", "m")))
	rp["chest_id"] = str(prof.get("ch", rp.get("chest_id", "pirate_coat")))
	rp["boots_id"] = str(prof.get("bt", rp.get("boots_id", "captain_boots")))
	rp["pet_id"] = str(prof.get("pt", rp.get("pet_id", "clockwork_parrot")))
	rp["mech_id"] = str(prof.get("mid", rp.get("mech_id", "blade_bot")))
	rp["mech_skin"] = int(prof.get("msk", rp.get("mech_skin", 0)))


func _apply_remote_unit_snapshot(pid: int, pd: Dictionary, prof: Dictionary, snap_now_ms: int) -> void:
	var p_vec := Vector2(float(pd.get("x", 52.0)), float(pd.get("y", 52.0)))
	var r_tm: String = str(pd.get("tm", prof.get("tm", "red")))
	var is_enemy_r: bool = (r_tm != my_team) if gvg_active else pvp_enabled
	var is_new: bool = not remote_players.has(pid)
	if is_new:
		remote_players[pid] = {
			"uid": 9000 + pid, "peer_id": pid, "pos": p_vec, "tgt_pos": p_vec, "srv_pos": p_vec,
			"vel": Vector2.ZERO, "snap_ms": snap_now_ms, "snap_age": 0.0,
			"elev_y": float(pd.get("ey", 0.0)), "tgt_elev_y": float(pd.get("ey", 0.0)),
			"visual_facing": float(pd.get("f", 0.0)), "tgt_facing": float(pd.get("f", 0.0)),
			"facing": float(pd.get("f", 0.0)), "walk_phase": 0.0, "radius": 0.55,
			"lv": 20, "is_player_fighter": true, "gvg_team": r_tm, "is_bot": bool(pd.get("bot", false)),
			"team": "remote_pvp" if is_enemy_r else "ally",
		}
	var rp: Dictionary = remote_players[pid] as Dictionary
	rp["gvg_team"] = r_tm
	rp["is_bot"] = bool(pd.get("bot", false))
	if not prof.is_empty():
		_apply_profile_to_rp(rp, prof, pid)
	elif pd.has("nm") or pd.has("w"):
		_apply_profile_to_rp(rp, pd, pid)
	elif is_new:
		_apply_profile_to_rp(rp, {}, pid)

	# Compute instantaneous velocity for 0.06s Pillar-Clamped Dead-Reckoning (zero overshoot!)
	var mv_now: bool = bool(pd.get("mv", false))
	var st_srv: float = float(pd.get("st", 0.0))
	var prev_srv_p: Vector2 = rp.get("srv_pos", p_vec) as Vector2
	var dt_s: float = clampf(float(snap_now_ms - int(rp.get("snap_ms", snap_now_ms))) / 1000.0, 0.03, 0.25)
	if not is_new and mv_now and st_srv <= 0.02 and p_vec.distance_to(prev_srv_p) < 4.5:
		rp["vel"] = ((p_vec - prev_srv_p) / dt_s).limit_length(6.2)
	else:
		rp["vel"] = Vector2.ZERO
	rp["srv_pos"] = p_vec
	rp["snap_ms"] = snap_now_ms
	rp["snap_age"] = 0.0
	if float(rp.get("pred_pull_hold_t", 0.0)) <= 0.0:
		rp["tgt_pos"] = p_vec
		if (rp["pos"] as Vector2).distance_to(p_vec) > 9.0:
			rp["pos"] = p_vec
	rp["tgt_elev_y"] = float(pd.get("ey", 0.0))
	rp["tgt_facing"] = float(pd.get("f", 0.0))
	rp["facing"] = float(pd.get("f", 0.0))
	rp["is_moving"] = mv_now

	var prev_srv_hp: int = int(rp.get("srv_hp", rp.get("hp", -1)))
	var prev_sh_r: float = float(rp.get("srv_sh", rp.get("shield", -1.0)))
	var prev_al_r: bool = bool(rp.get("was_alive", false))
	var new_hp_r: int = int(pd.get("hp", 100))
	var new_sh_r: float = float(pd.get("sh", 0))
	var new_msh_r: float = float(pd.get("msh", 0))
	var new_mshm_r: float = float(pd.get("mshm", 0))
	var new_tot_sh_r: float = new_sh_r + new_msh_r
	var new_al_r: bool = bool(pd.get("al", true))
	rp["was_alive"] = new_al_r
	rp["alive"] = new_al_r
	rp["max_hp"] = maxi(1, int(pd.get("mhp", 100)))
	rp["mech_shield_max"] = new_mshm_r if new_mshm_r > 0.5 else (maxf(float(rp.get("mech_shield_max", 0.0)), new_msh_r) if new_msh_r > 0.5 else 0.0)
	rp["srv_hp"] = new_hp_r
	rp["srv_sh"] = new_tot_sh_r
	if not new_al_r or is_new:
		rp["hp"] = new_hp_r
		rp["shield"] = new_sh_r
		rp["mech_shield"] = new_msh_r
		rp["pred_hp_hold_t"] = 0.0
		rp["pred_floor_t"] = 0.0
		rp["heal_acc"] = 0
	elif float(rp.get("pred_hp_hold_t", 0.0)) > 0.0:
		if new_hp_r <= int(rp.get("hp", new_hp_r)):
			rp["hp"] = new_hp_r
		if new_sh_r <= float(rp.get("shield", new_sh_r)):
			rp["shield"] = new_sh_r
		if new_msh_r <= float(rp.get("mech_shield", new_msh_r)):
			rp["mech_shield"] = new_msh_r
	else:
		if new_hp_r <= int(rp.get("hp", new_hp_r)):
			rp["hp"] = new_hp_r
		rp["shield"] = new_sh_r
		rp["mech_shield"] = new_msh_r
	# Universal Hit-Reaction + Battlefield-Wide Damage & Heal Numbers on EVERY remote human & bot!
	if not is_new and prev_al_r and prev_srv_hp > 0:
		var use_floor: bool = float(rp.get("pred_floor_t", 0.0)) > 0.0
		var ref_hp_d: int = mini(prev_srv_hp, int(rp.get("pred_floor_hp", prev_srv_hp))) if use_floor else prev_srv_hp
		var ref_sh_d: float = minf(prev_sh_r, float(rp.get("pred_floor_sh", prev_sh_r))) if use_floor else prev_sh_r
		var hp_loss_r: int = maxi(0, ref_hp_d - (new_hp_r if new_al_r else 0))
		var sh_loss_r: int = maxi(0, int(round(ref_sh_d - new_tot_sh_r))) if ref_sh_d > 0.0 else 0
		var tot_loss_r: int = hp_loss_r + sh_loss_r
		if tot_loss_r >= 3 and tot_loss_r <= 4500:
			if use_floor:
				rp["pred_floor_hp"] = mini(int(rp.get("pred_floor_hp", new_hp_r)), new_hp_r)
				rp["pred_floor_sh"] = minf(float(rp.get("pred_floor_sh", new_tot_sh_r)), new_tot_sh_r)
			rp["hurt_flash"] = 0.22
			rp["hit_flash_t"] = 0.16
			rp["hit_recoil_t"] = maxf(float(rp.get("hit_recoil_t", 0.0)), 0.13)
			rp["hitstop_t"] = maxf(float(rp.get("hitstop_t", 0.0)), 0.026)
			rp["just_hit_ev"] = true
			if remote_num_events.size() < 32:
				remote_num_events.append({"pos": p_vec, "amt": tot_loss_r, "heal": false})
		elif new_al_r and new_hp_r > prev_srv_hp:
			var h_gain_r: int = new_hp_r - prev_srv_hp
			if h_gain_r >= 45:
				if remote_num_events.size() < 32:
					remote_num_events.append({"pos": p_vec, "amt": h_gain_r + int(rp.get("heal_acc", 0)), "heal": true})
				rp["heal_acc"] = 0
				rp["heal_acc_t"] = 0.0
			else:
				var acc_h: int = int(rp.get("heal_acc", 0)) + h_gain_r
				if acc_h >= 36:
					if remote_num_events.size() < 32:
						remote_num_events.append({"pos": p_vec, "amt": acc_h, "heal": true})
					rp["heal_acc"] = 0
					rp["heal_acc_t"] = 0.0
				else:
					rp["heal_acc"] = acc_h
	rp["mech_active_t"] = float(pd.get("mt", 0.0))
	if float(pd.get("aa", 0.0)) > float(rp.get("atk_anim_t", 0.0)) + 0.05:
		rp["atk_anim_t"] = float(pd.get("aa", 0.0))
		rp["atk_anim_dur"] = 0.42
	if float(pd.get("sa", 0.0)) > float(rp.get("skill_anim_t", 0.0)) + 0.05:
		rp["skill_anim_t"] = float(pd.get("sa", 0.0))
		rp["skill_anim_dur"] = 0.48
	if float(pd.get("ww", 0.0)) > float(rp.get("whirlwind_t", 0.0)):
		rp["whirlwind_t"] = float(pd.get("ww", 0.0))
	if float(rp.get("pred_hp_hold_t", 0.0)) <= 0.0 or st_srv > float(rp.get("stun_t", 0.0)):
		rp["stun_t"] = st_srv
	var sl_srv: float = float(pd.get("sl", 0.0))
	if float(rp.get("pred_hp_hold_t", 0.0)) <= 0.0 or sl_srv > float(rp.get("slow_t", 0.0)):
		rp["slow_t"] = sl_srv
	rp["buff_vanish_t"] = float(pd.get("van", 0.0))
	var ab_srv: float = float(pd.get("ab", 0.0))
	if float(rp.get("pred_hp_hold_t", 0.0)) <= 0.0 or ab_srv > float(rp.get("armor_break_t", 0.0)):
		rp["armor_break_t"] = ab_srv
	rp["anti_heal_t"] = maxf(float(rp.get("anti_heal_t", 0.0)) - 0.05, float(pd.get("ah", 0.0)))
	rp["buff_lifesteal_t"] = float(pd.get("bls", 0.0))
	rp["buff_dr_t"] = float(pd.get("bref", 0.0))
	rp["buff_frenzy_t"] = float(pd.get("bfr", 0.0))
	rp["buff_bastion_t"] = float(pd.get("bbst", 0.0))
	rp["speed_boost"] = bool(pd.get("spb", false))
	rp["iframe_t"] = float(pd.get("ifm", 0.0))
	rp["pull_imm_t"] = maxf(float(rp.get("pull_imm_t", 0.0)), float(pd.get("pim", 0.0)))
	rp["team"] = "remote_pvp" if is_enemy_r else "ally"


func _apply_world_header(new_pvp: bool, new_gvg: Dictionary) -> void:
	if new_pvp != pvp_enabled:
		pvp_enabled = new_pvp
		pvp_mode_changed.emit(pvp_enabled)
	if not new_gvg.is_empty():
		var prev_fo: String = str(gvg_state.get("fo", "neutral"))
		var prev_wn: String = str(gvg_state.get("wn", ""))
		gvg_state = new_gvg
		online_total = maxi(1, int(gvg_state.get("on_tot", 1)))
		online_pc = int(gvg_state.get("on_pc", 0))
		online_mob = int(gvg_state.get("on_mob", 0))
		var was_gvg: bool = gvg_active
		gvg_active = bool(gvg_state.get("on", false))
		if gvg_active != was_gvg or str(gvg_state.get("fo", "neutral")) != prev_fo or str(gvg_state.get("wn", "")) != prev_wn:
			gvg_state_changed.emit(gvg_state)


func _handle_binary_world_packet(raw: PackedByteArray, skip_self_team_sync: bool = false) -> void:
	var hdr: Dictionary = BinCodec.decode_world_header(raw)
	if hdr.is_empty():
		return
	_apply_world_header(bool(hdr["pvp"]), hdr["gvg"] as Dictionary)
	var unit_count: int = int(hdr["unit_count"])
	var expected_sz: int = BinCodec.WORLD_HDR_BYTES + unit_count * BinCodec.UNIT_BYTES
	if raw.size() < expected_sz:
		return
	var snap_now_ms: int = Time.get_ticks_msec()
	var seen: Dictionary = {}
	var off: int = BinCodec.WORLD_HDR_BYTES
	for _i in range(unit_count):
		var pid: int = BinCodec.decode_unit_at(raw, off, _bin_unit_scratch)
		off += BinCodec.UNIT_BYTES
		if pid == 0:
			continue
		if pid == my_peer_id:
			if not skip_self_team_sync:
				my_team = str(_bin_unit_scratch["tm"])
				my_spectator = bool(_bin_unit_scratch["spec"])
			continue
		if bool(_bin_unit_scratch["spec"]) or bool(_bin_unit_scratch["lob"]):
			continue
		seen[pid] = true
		var prof: Dictionary = _remote_profiles.get(pid, {}) as Dictionary
		_apply_remote_unit_snapshot(pid, _bin_unit_scratch, prof, snap_now_ms)
	for old_pid in remote_players.keys():
		if not seen.has(int(old_pid)):
			remote_players.erase(old_pid)
			peer_left.emit(int(old_pid))
	if _remote_profiles.size() > 128:
		for pk in _remote_profiles.keys():
			if not remote_players.has(int(pk)):
				_remote_profiles.erase(pk)
	var shown_humans: int = maxi(1, online_total)
	if gvg_active:
		_set_status("GvG %dv%d (%d คน)" % [int(gvg_state.get("bc", 0)), int(gvg_state.get("rc", 0)), shown_humans])
	else:
		_set_status("ออนไลน์ (%d คน)" % shown_humans)


func _handle_packet(d: Dictionary, sim, skip_self_team_sync: bool = false) -> void:
	var kind: String = str(d.get("t", ""))
	if kind == "hello_ack":
		if bool(d.get("bin", false)):
			_server_supports_bin = true
		return
	if kind == "profiles":
		var plist_pr: Array = d.get("list", []) as Array
		for pr_v in plist_pr:
			if pr_v is Dictionary:
				var pr: Dictionary = pr_v as Dictionary
				var uid_pr: int = int(pr.get("id", 0))
				if uid_pr != 0:
					_remote_profiles[uid_pr] = pr
					if remote_players.has(uid_pr):
						_apply_profile_to_rp(remote_players[uid_pr] as Dictionary, pr, uid_pr)
		return
	if kind == "world":
		var gvg_in: Dictionary = (d["gvg"] as Dictionary).duplicate() if (d.has("gvg") and d["gvg"] is Dictionary) else {}
		_apply_world_header(bool(d.get("pvp", false)), gvg_in)
		var plist: Dictionary = d.get("p", {}) as Dictionary
		if plist.has(my_peer_id) and not skip_self_team_sync:
			var me_d: Dictionary = plist[my_peer_id] as Dictionary
			if me_d.has("tm"):
				my_team = str(me_d["tm"])
			if me_d.has("spec"):
				my_spectator = bool(me_d["spec"])
		var snap_now_ms: int = Time.get_ticks_msec()
		var seen: Dictionary = {}
		for k_pid in plist.keys():
			var pid: int = int(k_pid)
			if pid == my_peer_id or pid == 0:
				continue
			var pd: Dictionary = plist[k_pid] as Dictionary
			if bool(pd.get("spec", false)) or bool(pd.get("lob", false)):
				continue # Don't render spectator or lobby ghosts on battlefield!
			seen[pid] = true
			_apply_remote_unit_snapshot(pid, pd, {}, snap_now_ms)
		for old_pid in remote_players.keys():
			if not seen.has(int(old_pid)):
				remote_players.erase(old_pid)
				peer_left.emit(int(old_pid))
		# Sync shared co-op monster HP updates from server
		var m_hp: Dictionary = d.get("mhp", {}) as Dictionary
		if sim != null and not m_hp.is_empty():
			for mk in m_hp.keys():
				var mi: int = int(mk)
				if mi >= 0 and mi < sim.monsters.size():
					var mb: Dictionary = sim.monsters[mi]
					var srv_hp: int = int(m_hp[mk])
					if bool(mb.get("alive", false)) and srv_hp < int(mb["hp"]):
						mb["hp"] = maxi(0, srv_hp)
						if int(mb["hp"]) <= 0:
							mb["alive"] = false
		var shown_humans_l: int = maxi(1, online_total)
		if gvg_active:
			_set_status("GvG %dv%d (%d คน)" % [int(gvg_state.get("bc", 0)), int(gvg_state.get("rc", 0)), shown_humans_l])
		else:
			_set_status("ออนไลน์ (%d คน)" % shown_humans_l)
	elif kind == "gvg_warp":
		my_team = str(d.get("tm", my_team))
		my_spectator = bool(d.get("spec", my_spectator))
		last_warp_is_reset = bool(d.get("rst", false))
		gvg_warp_requested.emit(Vector2(float(d.get("x", 30.8)), float(d.get("y", 52.0))), my_team, my_spectator)
	elif kind == "lobby_ack":
		if not bool(d.get("ok", true)):
			in_lobby = false
			lobby_denied.emit(str(d.get("msg", "ติดสถานะต่อสู้ — รอ 5 วิ หรือกลับฐานก่อนเข้า Lobby")))
	elif kind == "ally_heal":
		last_heal_from_id = int(d.get("from_id", 0))
		ally_heal_received.emit(Vector2(float(d.get("x", 52.0)), float(d.get("y", 52.0))), float(d.get("r", 4.8)), float(d.get("pct", 0.08)))
	elif kind == "party_aura":
		party_aura_received.emit(str(d.get("cid", "")), Vector2(float(d.get("x", 52.0)), float(d.get("y", 52.0))), float(d.get("r", 5.5)))
	elif kind == "vfx":
		var from_id: int = int(d.get("from_id", 0))
		if from_id != my_peer_id:
			remote_vfx_received.emit(from_id, d)
	elif kind == "pvp_hit":
		if pvp_enabled or gvg_active:
			var ppos := Vector2(float(d.get("px", -999.0)), float(d.get("py", -999.0)))
			last_hit_sid = str(d.get("sid", ""))
			last_hit_aoe = bool(d.get("aoe", false))
			last_hit_shb = bool(d.get("shb", false))
			last_hit_ah = float(d.get("ah", 0.0))
			last_hit_ap = clampf(float(d.get("ap", 0.0)), 0.0, 0.45)
			last_hit_ab = clampf(float(d.get("ab", 0.0)), 0.0, 6.0)
			pvp_hit_received.emit(int(d.get("from_id", 0)), float(d.get("d", 0.0)), bool(d.get("cr", false)), str(d.get("cc", "none")), float(d.get("cs", 0.0)), ppos)
	elif kind == "tele":
		bot_telegraph_received.emit(d)
	elif kind == "kill_ev":
		if gvg_active or pvp_enabled:
			kill_event_received.emit(d)
	elif kind == "pong":
		var sent_ts: int = int(d.get("ts", 0))
		if sent_ts > 0:
			var raw_rtt: int = clampi(Time.get_ticks_msec() - sent_ts, 1, 999)
			# Decouple true network RTT from slow HTML5 WebGL frame stalls so HUD shows genuine network Ping!
			if OS.has_feature("web") and _last_frame_ms > 22.0:
				var stall_sub: int = int(round((_last_frame_ms - 16.0) * 0.65))
				raw_rtt = maxi(28, raw_rtt - stall_sub)
			ping_ms = raw_rtt if ping_ms <= 0 else int(round(lerpf(float(ping_ms), float(raw_rtt), 0.55)))
	elif kind == "sfx_ev":
		var sid_from: int = int(d.get("id", 0))
		if sid_from != my_peer_id:
			remote_sfx_received.emit(sid_from, str(d.get("s", "")), Vector2(float(d.get("x", 52.0)), float(d.get("y", 52.0))))
	elif kind == "mob_dmg":
		var mi2: int = int(d.get("i", d.get("id", -1)))
		var mdmg: float = float(d.get("d", 0.0))
		if sim != null and mi2 >= 0 and mi2 < sim.monsters.size() and mdmg > 0.0:
			var mb2: Dictionary = sim.monsters[mi2]
			if bool(mb2.get("alive", false)):
				mb2["hp"] = maxi(0, int(mb2["hp"]) - int(round(mdmg)))
				mb2["hurt_flash"] = 0.16
				if int(mb2["hp"]) <= 0:
					mb2["alive"] = false


func _send_dict(d: Dictionary) -> void:
	if peer == null or not is_connected_online:
		return
	peer.set_target_peer(1)
	peer.put_packet(var_to_bytes(d))


func _set_status(s: String) -> void:
	if s != _last_status:
		_last_status = s
		status_changed.emit(s, remote_players.size() + (1 if is_connected_online else 0))
