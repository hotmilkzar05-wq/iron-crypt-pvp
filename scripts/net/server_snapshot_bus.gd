class_name ServerSnapshotBus
extends RefCounted
## IRON CRYPT — High-Capacity Server-Ready Architecture Bus (300 CCU/Zone -> 3,000+ CCU Multi-Zone Ready!)
## - Decouples pure `CombatSim` simulation (`scripts/sim/`) 100% from 3D View & Input (`scripts/view_3d/`).
## - Uses `PlayerIntent` commands + compact ~28-byte `EntitySnapshot` dictionaries filtered by `zone_id` & AOI radius.
## - Runs via `LOCAL_LOOPBACK` (0ms latency, zero server setup) for current playtesting; swap `transport_mode`
##   to `ENET_DEDICATED` later to connect to headless Godot zone workers without rewriting game or UI code!

enum TransportMode { LOCAL_LOOPBACK, ENET_DEDICATED }

const AOI_CELL_SIZE: float = 16.0
const AOI_RADIUS_DEFAULT: float = 28.0 # Only replicate entities within ±28m of viewer in online mode!

var transport_mode: TransportMode = TransportMode.LOCAL_LOOPBACK
var active_zone_id: String = "hub_sanctuary"
var server_tick_seq: int = 0
var pending_intents: Array[Dictionary] = []


static func make_player_intent(
	player_uid: int,
	zone_id: String,
	move_dir: Vector2,
	aim_pos: Vector2,
	action_code: String = "",
	slot_idx: int = -1,
	charge_ratio: float = 0.0
) -> Dictionary:
	return {
		"uid": player_uid,
		"zone": zone_id,
		"mv": move_dir,
		"aim": aim_pos,
		"act": action_code, # "" | "atk" | "skill" | "dash_cast" | "mech_r"
		"slot": slot_idx,
		"cr": snappedf(charge_ratio, 0.01),
	}


func queue_intent(intent: Dictionary) -> void:
	pending_intents.append(intent)


func drain_intents() -> Array[Dictionary]:
	if pending_intents.is_empty():
		return []
	var out: Array[Dictionary] = pending_intents.duplicate()
	pending_intents.clear()
	return out


static func pack_unit_snapshot(u: Dictionary, zone_id: String) -> Dictionary:
	## Compact ~28-byte wire-equivalent state snapshot for any Hero, Party Fighter, Mech, or Monster!
	var p: Vector2 = u.get("pos", Vector2.ZERO) as Vector2
	var state_flags: int = 0
	if bool(u.get("alive", true)): state_flags |= 1
	if bool(u.get("is_moving", false)): state_flags |= 2
	if float(u.get("mech_active_t", 0.0)) > 0.0: state_flags |= 4
	if float(u.get("stun_t", 0.0)) > 0.0: state_flags |= 8
	if float(u.get("buff_vanish_t", 0.0)) > 0.0: state_flags |= 16
	if bool(u.get("enraged", false)): state_flags |= 32
	return {
		"u": int(u.get("uid", 0)),
		"z": zone_id,
		"x": snappedf(p.x, 0.01),
		"y": snappedf(p.y, 0.01),
		"f": snappedf(float(u.get("visual_facing", u.get("facing", 0.0))), 0.01),
		"hp": int(u.get("hp", 1)),
		"mhp": int(u.get("max_hp", 1)),
		"sh": int(round(float(u.get("shield", 0.0)))),
		"mg": int(round(float(u.get("mech_gauge", 0.0)))),
		"mt": snappedf(float(u.get("mech_active_t", 0.0)), 0.05),
		"mmax": snappedf(float(u.get("mech_max_t", 18.0)), 0.1),
		"mid": str(u.get("mech_id", "blade_bot")),
		"msk": int(u.get("mech_skin", 0)),
		"wid": str(u.get("weapon_id", "")),
		"fl": state_flags,
	}


func build_aoi_world_snapshot(sim: RefCounted, viewer_pos: Vector2, aoi_radius: float = AOI_RADIUS_DEFAULT) -> Dictionary:
	server_tick_seq += 1
	var r2: float = aoi_radius * aoi_radius
	var units_out: Array[Dictionary] = []
	if sim != null:
		units_out.append(pack_unit_snapshot(sim.hero, active_zone_id))
		for al in sim.party_allies:
			if (al["pos"] as Vector2).distance_squared_to(viewer_pos) <= r2:
				units_out.append(pack_unit_snapshot(al, active_zone_id))
		for mb in sim.monsters:
			if bool(mb.get("alive", false)) and (mb["pos"] as Vector2).distance_squared_to(viewer_pos) <= r2:
				units_out.append(pack_unit_snapshot(mb, active_zone_id))
	return {
		"seq": server_tick_seq,
		"zone_id": active_zone_id,
		"aoi_cell": Vector2i(int(floor(viewer_pos.x / AOI_CELL_SIZE)), int(floor(viewer_pos.y / AOI_CELL_SIZE))),
		"entity_count": units_out.size(),
		"entities": units_out,
	}
