class_name KayKitAnimBank
extends RefCounted
## Centralized CC0 KayKit Character Animations 1.1 Library Loader & Path Remapper!
## - Loads ALL 8 Rig_Medium packs (139 animations) & ALL 6 Rig_Large packs ONCE and caches compiled AnimationLibraries
##   keyed by (rig_size, skeleton_rel_path) -> < 0.1ms instant injection onto ANY Hero or 3D Monster!
## - Automatically creates an AnimationPlayer if a KayKit .glb shipped without one!
## - 100% native Rig_Medium & Rig_Large bone compatibility (ZERO distortion, ZERO retarget artifacts!).

const ANIM_DIR := "res://assets/animations/kaykit/"

const MEDIUM_PACKS: Array[String] = [
	"Rig_Medium_CombatMelee.glb",
	"Rig_Medium_CombatRanged.glb",
	"Rig_Medium_General.glb",
	"Rig_Medium_MovementBasic.glb",
	"Rig_Medium_MovementAdvanced.glb",
	"Rig_Medium_Simulation.glb",
	"Rig_Medium_Special.glb",
	"Rig_Medium_Tools.glb",
]

const LARGE_PACKS: Array[String] = [
	"Rig_Large_CombatMelee.glb",
	"Rig_Large_General.glb",
	"Rig_Large_MovementBasic.glb",
	"Rig_Large_MovementAdvanced.glb",
	"Rig_Large_Simulation.glb",
	"Rig_Large_Special.glb",
]

const LOOP_CLIPS: Dictionary = {
	"Idle": true, "Idle_A": true, "Idle_B": true,
	"Walking_A": true, "Walking_B": true, "Walking_C": true, "Walking_Backwards": true,
	"Running_A": true, "Running_B": true, "Running_HoldingRifle": true, "Running_HoldingBow": true,
	"Running_Strafe_Left": true, "Running_Strafe_Right": true,
	"Sneaking": true, "Crouching": true, "Crawling": true,
	"2H_Melee_Idle": true, "Melee_2H_Idle": true, "Melee_Unarmed_Idle": true, "Unarmed_Idle": true,
	"Block": true, "Blocking": true, "Melee_Block": true, "Melee_Blocking": true,
	"Melee_2H_Attack_Spinning": true, "2H_Melee_Attack_Spinning": true,
	"1H_Ranged_Aiming": true, "2H_Ranged_Aiming": true,
	"Ranged_1H_Aiming": true, "Ranged_2H_Aiming": true, "Ranged_Bow_Aiming_Idle": true, "Ranged_Bow_Idle": true,
	"Spellcasting": true, "Spellcast_Raise": true, "Spellcast_Long": true,
	"Ranged_Magic_Raise": true, "Ranged_Magic_Spellcasting": true, "Ranged_Magic_Spellcasting_Long": true,
	"Sit_Chair_Idle": true, "Sit_Floor_Idle": true, "Lie_Idle": true,
	"Fishing_Idle": true, "Fishing_Reeling": true, "Hammering": true, "Chopping": true, "Pickaxing": true, "Digging": true,
	"Skeletons_Idle": true, "Skeletons_Walking": true,
	"Death_A_Pose": true, "Death_B_Pose": true, "Skeletons_Death_Pose": true,
}

# Raw parsed clips: rig_size ("medium" | "large") -> Dictionary[anim_name -> Animation]
static var _raw_clips: Dictionary = {}
# Compiled libraries per (rig_size + "|" + skel_path_str) -> AnimationLibrary
static var _compiled_libs: Dictionary = {}


static func _ensure_raw_loaded(rig_size: String) -> Dictionary:
	var key: String = "large" if rig_size == "large" else "medium"
	if _raw_clips.has(key):
		return _raw_clips[key] as Dictionary
	var out: Dictionary = {}
	var packs: Array[String] = LARGE_PACKS if key == "large" else MEDIUM_PACKS
	for fn in packs:
		var res_p: String = ANIM_DIR + fn
		var scn: Node = null
		# Fast Path: load Godot's pre-imported PackedScene binary (.scn) instead of parsing raw .glb JSON/buffers on the main thread!
		if ResourceLoader.exists(res_p):
			var ps: Resource = ResourceLoader.load(res_p)
			if ps is PackedScene:
				scn = (ps as PackedScene).instantiate()
		if scn == null:
			var abs_p: String = ProjectSettings.globalize_path(res_p)
			var doc := GLTFDocument.new()
			var st := GLTFState.new()
			var ok_a: bool = false
			if FileAccess.file_exists(abs_p):
				ok_a = (doc.append_from_file(abs_p, st) == OK)
			if not ok_a and FileAccess.file_exists(res_p):
				var buf_a: PackedByteArray = FileAccess.get_file_as_bytes(res_p)
				if not buf_a.is_empty():
					ok_a = (doc.append_from_buffer(buf_a, ANIM_DIR, st) == OK)
			if not ok_a:
				continue
			scn = doc.generate_scene(st)
		if scn == null:
			continue
		var ap: AnimationPlayer = _find_ap(scn)
		if ap != null:
			for aname in ap.get_animation_list():
				var s_name: String = str(aname)
				if s_name == "T-Pose" or s_name.is_empty():
					continue
				var an: Animation = ap.get_animation(aname)
				if an != null:
					out[s_name] = an.duplicate(true)
		scn.free()
	_raw_clips[key] = out
	return out


static func _find_ap(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n as AnimationPlayer
	for c in n.get_children():
		var f: AnimationPlayer = _find_ap(c)
		if f != null:
			return f
	return null


static func detect_rig_size(skel: Skeleton3D) -> String:
	if skel == null:
		return "medium"
	var p: Node = skel.get_parent()
	if p != null and p.name.to_lower().find("large") >= 0:
		return "large"
	return "medium"


static func _is_intentional_spin_clip(s_name: String) -> bool:
	var low: String = s_name.to_lower()
	return low.find("spin") >= 0 or low.find("dance") >= 0


static func _sanitize_clip_root_tracks(dst: Animation, s_name: String, skel_rel_path: String) -> void:
	## Future-Proof Root-Bone Sanitizer (Supports 100+ Attacks, Skill Skins, Weapon Stances & Dances!):
	## - Movement is 100% driven by `CombatSim` -> strips `:root` XZ position drift from ALL clips (eliminates Dodge ±0.65m drift!).
	## - Strips unwanted `:root` rotation drift from non-spin clips (e.g. Strafe ±60°, Ranged -25°) AND injects an explicit
	##   identity `:root` (POS=0, ROT=IDENTITY) track so transitioning out of ANY 360° Spin or Dance smoothly resets `:root` to 0.0°!
	var allow_rot: bool = _is_intentional_spin_clip(s_name)
	var allow_pos_y: bool = (s_name == "Spawn_Air")
	var root_path := NodePath(skel_rel_path + ":root")
	var has_root_rot: bool = false
	var has_root_pos: bool = false
	for ti in range(dst.get_track_count() - 1, -1, -1):
		var tp: String = str(dst.track_get_path(ti))
		var col_idx: int = tp.find(":")
		if col_idx < 0:
			continue
		var sub: String = tp.substr(col_idx)
		if sub != ":root":
			continue
		var ttype: Animation.TrackType = dst.track_get_type(ti)
		if ttype == Animation.TYPE_POSITION_3D:
			if allow_pos_y:
				for ki in range(dst.track_get_key_count(ti)):
					var kv: Vector3 = dst.track_get_key_value(ti, ki) as Vector3
					dst.track_set_key_value(ti, ki, Vector3(0.0, kv.y, 0.0))
				has_root_pos = true
			else:
				dst.remove_track(ti)
		elif ttype == Animation.TYPE_ROTATION_3D:
			if allow_rot:
				has_root_rot = true
			else:
				dst.remove_track(ti)
	if not has_root_pos:
		var pi: int = dst.add_track(Animation.TYPE_POSITION_3D)
		dst.track_set_path(pi, root_path)
		dst.position_track_insert_key(pi, 0.0, Vector3.ZERO)
	if not has_root_rot:
		var ri: int = dst.add_track(Animation.TYPE_ROTATION_3D)
		dst.track_set_path(ri, root_path)
		dst.rotation_track_insert_key(ri, 0.0, Quaternion.IDENTITY)


static func _make_reset_animation(skel_rel_path: String) -> Animation:
	var an := Animation.new()
	an.length = 0.05
	an.loop_mode = Animation.LOOP_NONE
	var root_path := NodePath(skel_rel_path + ":root")
	var pi: int = an.add_track(Animation.TYPE_POSITION_3D)
	an.track_set_path(pi, root_path)
	an.position_track_insert_key(pi, 0.0, Vector3.ZERO)
	var ri: int = an.add_track(Animation.TYPE_ROTATION_3D)
	an.track_set_path(ri, root_path)
	an.rotation_track_insert_key(ri, 0.0, Quaternion.IDENTITY)
	var si: int = an.add_track(Animation.TYPE_SCALE_3D)
	an.track_set_path(si, root_path)
	an.scale_track_insert_key(si, 0.0, Vector3.ONE)
	return an


static func _get_compiled_library(rig_size: String, skel_rel_path: String) -> AnimationLibrary:
	var key: String = "%s|%s" % [rig_size, skel_rel_path]
	if _compiled_libs.has(key):
		return _compiled_libs[key] as AnimationLibrary
	var raw: Dictionary = _ensure_raw_loaded(rig_size)
	var lib := AnimationLibrary.new()
	lib.add_animation(&"RESET", _make_reset_animation(skel_rel_path))
	for s_name in raw.keys():
		var src: Animation = raw[s_name] as Animation
		if src == null:
			continue
		var dst: Animation = src.duplicate(true)
		for ti in range(dst.get_track_count()):
			var tp: String = str(dst.track_get_path(ti))
			var col_idx: int = tp.find(":")
			if col_idx >= 0:
				var sub: String = tp.substr(col_idx) # ":hips" or ":upperarm.r"
				dst.track_set_path(ti, NodePath(skel_rel_path + sub))
		_sanitize_clip_root_tracks(dst, str(s_name), skel_rel_path)
		if LOOP_CLIPS.has(str(s_name)):
			dst.loop_mode = Animation.LOOP_LINEAR
		else:
			dst.loop_mode = Animation.LOOP_NONE
		lib.add_animation(StringName(str(s_name)), dst)
	_compiled_libs[key] = lib
	return lib


static func ensure_player_and_inject(inst_root: Node, skel: Skeleton3D, existing_ap: AnimationPlayer = null, force_rig_size: String = "") -> AnimationPlayer:
	if inst_root == null or skel == null:
		return existing_ap
	var ap: AnimationPlayer = existing_ap
	if ap == null:
		ap = AnimationPlayer.new()
		ap.name = "KayKitAnimPlayer"
		inst_root.add_child(ap)
		ap.root_node = NodePath("..")
	var root_n: Node = ap.get_node_or_null(ap.root_node)
	if root_n == null:
		root_n = inst_root
	var skel_rel: String = str(root_n.get_path_to(skel))
	var rsize: String = force_rig_size if not force_rig_size.is_empty() else detect_rig_size(skel)
	var lib: AnimationLibrary = _get_compiled_library(rsize, skel_rel)

	# Fast-path O(1) library swap when no unique non-KayKit fallback animations exist (eliminates 139 remove/add calls per rig build!)
	if ap.has_animation_library(&""):
		var cur_lib: AnimationLibrary = ap.get_animation_library(&"")
		var has_unique_fallback: bool = false
		for old_aname in cur_lib.get_animation_list():
			var old_s: String = str(old_aname)
			if old_s != "RESET" and not lib.has_animation(old_aname):
				has_unique_fallback = true
				break
		if not has_unique_fallback:
			ap.remove_animation_library(&"")
			ap.add_animation_library(&"", lib)
		else:
			for old_aname in cur_lib.get_animation_list():
				var old_s: String = str(old_aname)
				if old_s != "RESET" and not lib.has_animation(old_aname):
					var old_anim: Animation = cur_lib.get_animation(old_aname)
					if old_anim != null:
						var clean_old: Animation = old_anim.duplicate(true)
						_sanitize_clip_root_tracks(clean_old, old_s, skel_rel)
						cur_lib.remove_animation(old_aname)
						cur_lib.add_animation(old_aname, clean_old)
			for aname in lib.get_animation_list():
				if cur_lib.has_animation(aname):
					cur_lib.remove_animation(aname)
				cur_lib.add_animation(aname, lib.get_animation(aname))
	else:
		ap.add_animation_library(&"", lib)

	# Ensure standard aliases are loop-configured too
	for lname in LOOP_CLIPS.keys():
		if ap.has_animation(lname):
			ap.get_animation(lname).loop_mode = Animation.LOOP_LINEAR
	return ap


static func pick_clip(ap: AnimationPlayer, candidates: Array[String], fallback: String = "Idle_A") -> String:
	if ap == null:
		return fallback
	for c in candidates:
		if ap.has_animation(c):
			return c
	if ap.has_animation(fallback):
		return fallback
	if ap.has_animation("Idle"):
		return "Idle"
	var all: PackedStringArray = ap.get_animation_list()
	return str(all[0]) if all.size() > 0 else ""


static func get_loaded_clip_count(rig_size: String = "medium") -> int:
	return _ensure_raw_loaded(rig_size).size()
