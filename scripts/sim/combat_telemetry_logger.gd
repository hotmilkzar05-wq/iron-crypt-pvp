class_name CombatTelemetryLogger
extends RefCounted
## Persistent Combat Telemetry Recorder for Realistic Human-Like AI Training & Balance Audits!
## Saves structured combat session records to `res://data/telemetry/combat_telemetry.jsonl`
## so every duel, leveling run, and GvG match informs AI positioning, kiting, skill timing & balance!

const LOG_DIR_RES: String = "res://data/telemetry"
const LOG_PATH_RES: String = "res://data/telemetry/combat_telemetry.jsonl"

var _session_start_t: float = 0.0
var _skill_uses: Dictionary = {}
var _range_sum: float = 0.0
var _range_samples: int = 0
var _interrupts: int = 0
var _disengages: int = 0
var _finisher_3stack_uses: int = 0
var _flushed_match_sig: String = ""


func reset_session(sim_t: float = 0.0) -> void:
	_session_start_t = sim_t
	_skill_uses.clear()
	_range_sum = 0.0
	_range_samples = 0
	_interrupts = 0
	_disengages = 0
	_finisher_3stack_uses = 0


func record_skill(skill_id: String, used_3stack: bool = false) -> void:
	_skill_uses[skill_id] = int(_skill_uses.get(skill_id, 0)) + 1
	if used_3stack:
		_finisher_3stack_uses += 1


func record_engagement_dist(dist_tiles: float) -> void:
	_range_sum += dist_tiles
	_range_samples += 1


func record_interrupt() -> void:
	_interrupts += 1


func record_ai_disengage() -> void:
	_disengages += 1


func flush_record(entry: Dictionary) -> void:
	if (not OS.is_debug_build()) or OS.has_feature("ios") or OS.has_feature("android") or OS.has_feature("web"):
		return
	var abs_dir: String = ProjectSettings.globalize_path(LOG_DIR_RES)
	DirAccess.make_dir_recursive_absolute(abs_dir)
	var abs_path: String = ProjectSettings.globalize_path(LOG_PATH_RES)
	var f: FileAccess = FileAccess.open(abs_path, FileAccess.READ_WRITE)
	if f == null:
		f = FileAccess.open(abs_path, FileAccess.WRITE)
	if f == null:
		return
	f.seek_end()
	var payload: Dictionary = entry.duplicate(true)
	payload["ts_unix"] = int(Time.get_unix_time_from_system())
	if not payload.has("avg_engage_dist"):
		payload["avg_engage_dist"] = snappedf(_range_sum / float(maxi(1, _range_samples)), 0.01) if _range_samples > 0 else 0.0
	if not payload.has("interrupts"):
		payload["interrupts"] = _interrupts
	if not payload.has("ai_disengages"):
		payload["ai_disengages"] = _disengages
	if not payload.has("finisher_3stack_uses"):
		payload["finisher_3stack_uses"] = _finisher_3stack_uses
	if not payload.has("skill_uses"):
		payload["skill_uses"] = _skill_uses.duplicate()
	f.store_line(JSON.stringify(payload))
	f.close()


func maybe_flush_gvg_match(sim) -> void:
	if not sim.gvg_sim.active or sim.gvg_sim.winner == "":
		return
	var sig: String = "%d|%s|%.1f|%.1f" % [sim.gvg_sim.team_size, sim.gvg_sim.winner, sim.gvg_sim.blue_score, sim.gvg_sim.red_score]
	if sig == _flushed_match_sig:
		return
	_flushed_match_sig = sig
	flush_record({
		"mode": "gvg_siege",
		"team_size": sim.gvg_sim.team_size,
		"weapon_id": str(sim.craft_sim.equipped["weapon"].get("item_id", "cutlass")),
		"winner": sim.gvg_sim.winner,
		"blue_score": snappedf(sim.gvg_sim.blue_score, 0.1),
		"red_score": snappedf(sim.gvg_sim.red_score, 0.1),
		"blue_kills": sim.gvg_sim.blue_kills,
		"red_kills": sim.gvg_sim.red_kills,
		"hero_deaths": sim.gvg_sim.hero_deaths,
		"hero_dps": snappedf(sim.total_hero_dmg / maxf(1.0, sim.fight_elapsed), 0.1),
		"hero_dodges": sim.total_dodges,
		"duration_s": snappedf(sim.gvg_sim.MATCH_DURATION - sim.gvg_sim.match_time_left, 0.1),
	})
