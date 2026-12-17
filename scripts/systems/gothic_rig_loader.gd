class_name GothicRigLoader
extends RefCounted
## IRON CRYPT — Universal 3D Character, 5-Mech, Gothic Monster, Weapon & Prop Loader!
## - 100% powered by imported ANI `.glb` & `.gltf` models + `KayKitAnimBank` (`0.0°` root-leak sanitized!).
## - Native +Z forward alignment (`pivot.rotation.y = 0.0` -> 0.0° error vs sim facing!).
## - Supports all 5 User-Approved Signature 3D Mechs (Blade Bot, Clanker, Shotgun Bot, Sniper Trooper, Arcane Orb)
##   with 100% robotic walk/aim animations, Rig_Large 0.58x normalization, Selective Per-Part Gear Dye, and exact weapon grips!
## - Persistent `_mat_cache` + metallic clamp + glass/glow protection eliminates black armor & null material errors!

const AnimBank := preload("res://scripts/systems/kaykit_anim_bank.gd")
const EquipReg := preload("res://scripts/data/equipment_registry.gd")
const MechReg := preload("res://scripts/data/mech_registry.gd")
const MonsterReg := preload("res://scripts/data/monster_registry.gd")
const PerfProfile := preload("res://scripts/world_explore/world_perf_profile.gd")

const HERO_ARCHETYPES: Dictionary = {
	"knight":     "res://assets/models/characters/Knight.glb",
	"paladin":    "res://assets/models/characters/Paladin_with_Helmet.glb",
	"rogue":      "res://assets/models/characters/Rogue_Hooded.glb",
	"mage":       "res://assets/models/characters/Mage.glb",
	"lorekeeper": "res://assets/models/characters/Lorekeeper.glb",
	"marksman":   "res://assets/models/characters/Marksman.glb",
	"barbarian":  "res://assets/models/characters/Barbarian.glb",
	"ninja":      "res://assets/models/characters/Ninja.glb",
	"cleric":     "res://assets/models/characters/Cleric.glb",
	"tiefling":   "res://assets/models/characters/Tiefling.glb",
	"vampire":    "res://assets/models/dungeon/Vampire.glb",
	"druid":      "res://assets/models/characters/Druid.glb",
}

const WEAPON_TO_HERO_MALE: Dictionary = {
	"cutlass":      "barbarian",
	"brass_hammer": "knight",
	"harpoon":      "vampire",
	"steam_rifle":  "marksman",
	"tide_staff":   "druid",
}

const WEAPON_TO_HERO_FEMALE: Dictionary = {
	"cutlass":      "ninja",
	"brass_hammer": "cleric",
	"harpoon":      "tiefling",
	"steam_rifle":  "rogue",
	"tide_staff":   "mage",
}

static var _cached_knight_cape_mesh: Mesh
static var _cached_knight_cape_mat: Material
static var _c3_mat_shared: StandardMaterial3D = null
static var _c3_arm_a_shared: BoxMesh = null
static var _c3_arm_b_shared: BoxMesh = null
static var _c3_arm_c_shared: BoxMesh = null
static var _forge_dot_mesh_shared: BoxMesh = null


static func get_hero_archetype(weapon_id: String, gender: String = "m") -> String:
	if gender == "f":
		return str(WEAPON_TO_HERO_FEMALE.get(weapon_id, "ninja"))
	return str(WEAPON_TO_HERO_MALE.get(weapon_id, "barbarian"))

const HIDE_BUNDLED_PROPS: Array[String] = [
	"knife", "crossbow", "sword", "shield", "staff", "spellbook",
	"mug", "axe", "throwable", "quiver", "arrow", "dagger", "wand",
	"pitchfork", "shovel", "basket", "rifle", "hammer", "mace", "tome", "katana"
]

static var _scene_cache: Dictionary = {}
static var _tex_cache: Dictionary = {}
static var _mat_cache: Dictionary = {}
static var _smooth_mesh_cache: Dictionary = {}
static var _selective_dye_shader: Shader
static var _outline_shader_lite: Shader = null


static func _is_lite_platform() -> bool:
	return OS.has_feature("web") or OS.has_feature("ios") or OS.has_feature("android")


static func clear_non_hero_caches(evict_all_rigs: bool = false) -> void:
	## Reclaims transient instance-ID material caches, smooth-normal meshes & non-hero PackedScenes on scene switch
	## (prevents unbounded RAM/VRAM leaks across Boot <-> Open World <-> PvP Arena on 2GB phones & 8GB PCs!).
	_smooth_mesh_cache.clear()
	_mat_cache.clear()
	if evict_all_rigs:
		_scene_cache.clear()
		_tex_cache.clear()
		return
	var drop_keys: Array[String] = []
	for k in _scene_cache.keys():
		var ks: String = str(k)
		if ks.find("/monsters") >= 0 or ks.find("/props") >= 0:
			drop_keys.append(ks)
	for dk in drop_keys:
		_scene_cache.erase(dk)
	var drop_tk: Array[String] = []
	for tk in _tex_cache.keys():
		var tks: String = str(tk)
		if tks.find("/monsters") >= 0 or tks.find("/props") >= 0:
			drop_tk.append(tks)
	for dtk in drop_tk:
		_tex_cache.erase(dtk)
static var _selective_dye_shader_2s: Shader
static var _outline_shader: Shader
static var _building_outline_shader: Shader
static var _building_detail_shader: Shader
static var _xray_silhouette_shader: Shader
static var _hero_xray_mat: ShaderMaterial

const OUTLINE_WIDTH_BODY: float = 0.030
const OUTLINE_WIDTH_FACE: float = 0.022
const OUTLINE_WIDTH_LARGE: float = 0.044


class HeadLookModifier extends SkeletonModifier3D:
	## Runs AFTER AnimationPlayer every frame: blends Living Head Language AND Distinct Male vs Female Idle Stance + Walk/Run Gait!
	var head_idx: int = -1
	var hips_idx: int = -1
	var spine_idx: int = -1
	var chest_idx: int = -1
	var uarm_l_idx: int = -1
	var uarm_r_idx: int = -1
	var uleg_l_idx: int = -1
	var uleg_r_idx: int = -1
	var lleg_l_idx: int = -1
	var lleg_r_idx: int = -1
	var pitch_rad: float = 0.0
	var roll_rad: float = 0.0
	var yaw_rad: float = 0.0
	var use_gender_posture: bool = false
	var is_female: bool = false
	var posture_blend: float = 1.0 # 1.0 in idle/run -> smoothly drops to 0.15 during attacks/skills
	var move_blend: float = 0.0    # 0.0 = idle stance, 1.0 = walk/run gait
	var sit_blend: float = 0.0     # Procedural seated legs fallback when no native Sit_* clip exists
	var phase_t: float = 0.0

	func _add_rot(skel: Skeleton3D, idx: int, euler_deg: Vector3) -> void:
		if idx < 0 or idx >= skel.get_bone_count():
			return
		if euler_deg.length_squared() < 0.0001:
			return
		var bq: Quaternion = skel.get_bone_pose_rotation(idx)
		var aq: Quaternion = Quaternion.from_euler(Vector3(deg_to_rad(euler_deg.x), deg_to_rad(euler_deg.y), deg_to_rad(euler_deg.z)))
		skel.set_bone_pose_rotation(idx, (bq * aq).normalized())

	func _process_modification() -> void:
		var skel: Skeleton3D = get_skeleton()
		if skel == null:
			return
		var bcnt: int = skel.get_bone_count()
		# 1. Distinct Male vs Female Idle Stance + Walk/Run Gait (runs cleanly post-AnimationPlayer!)
		if use_gender_posture and posture_blend > 0.01:
			var pb: float = posture_blend
			var mb: float = move_blend
			var ib: float = 1.0 - mb
			if is_female:
				# FEMALE: Graceful S-Curve Contraposto Idle + Poised Upright Catwalk Hip-Sway Stride!
				var br_f: float = sin(phase_t * 3.1) * 1.4
				var step_s: float = sin(phase_t * 9.8)
				var step_c: float = cos(phase_t * 9.8)
				_add_rot(skel, hips_idx, Vector3(
					(ib * 2.5 - mb * 2.0) * pb,
					(ib * -8.5 + mb * step_s * 10.5) * pb,
					(ib * 7.5 + mb * step_c * 9.5) * pb
				))
				_add_rot(skel, spine_idx, Vector3(
					(ib * -2.0 + mb * 2.0) * pb,
					(ib * 4.0 - mb * step_s * 4.5) * pb,
					(ib * -3.5 - mb * step_c * 4.5) * pb
				))
				_add_rot(skel, chest_idx, Vector3(
					(ib * (-3.5 + br_f) + mb * 2.5) * pb,
					(ib * 6.5 - mb * step_s * 6.0) * pb,
					(ib * -4.0 - mb * step_c * 4.0) * pb
				))
				# Slender poised limbs: tucked elbows/arms + narrow feminine stance
				_add_rot(skel, uarm_l_idx, Vector3((ib * 4.0) * pb, 0.0, (ib * 7.5 + mb * 5.0) * pb))
				_add_rot(skel, uarm_r_idx, Vector3((ib * 4.0) * pb, 0.0, (ib * -7.5 - mb * 5.0) * pb))
				_add_rot(skel, uleg_l_idx, Vector3(0.0, 0.0, (ib * 4.8 + mb * 2.5) * pb))
				_add_rot(skel, uleg_r_idx, Vector3(0.0, 0.0, (ib * -4.8 - mb * 2.5) * pb))
				_add_rot(skel, head_idx, Vector3((ib * -3.0) * pb, (ib * -3.0) * pb, (ib * 4.5) * pb))
			else:
				# MALE: Broad-Shouldered Heroic Wide Idle + Heavy Warrior Forward-Lean Stride!
				var br_m: float = sin(phase_t * 2.2) * 1.6
				var step_m: float = sin(phase_t * 8.6)
				_add_rot(skel, hips_idx, Vector3(
					(mb * 3.5) * pb,
					(mb * step_m * 3.0) * pb,
					(mb * step_m * 2.0) * pb
				))
				_add_rot(skel, spine_idx, Vector3((ib * -1.5 + mb * 6.5) * pb, 0.0, 0.0))
				_add_rot(skel, chest_idx, Vector3(
					(ib * (-4.0 + br_m) + mb * 6.5) * pb,
					(mb * -step_m * 9.5) * pb,
					0.0
				))
				# Wide heroic shoulders & planted warrior stance
				_add_rot(skel, uarm_l_idx, Vector3(0.0, 0.0, (ib * -10.5 - mb * 7.5) * pb))
				_add_rot(skel, uarm_r_idx, Vector3(0.0, 0.0, (ib * 10.5 + mb * 7.5) * pb))
				_add_rot(skel, uleg_l_idx, Vector3(0.0, 0.0, (ib * -6.8 - mb * 3.5) * pb))
				_add_rot(skel, uleg_r_idx, Vector3(0.0, 0.0, (ib * 6.8 + mb * 3.5) * pb))

		# 1B. Cozy Procedural Seated Pose Fallback (dangling bent legs + relaxed arms when no native Sit_* clip plays!)
		if sit_blend > 0.01:
			var sb: float = sit_blend
			var sw_l: float = sin(phase_t * 2.1) * 5.0
			var sw_r: float = sin(phase_t * 2.1 + 1.6) * 5.0
			_add_rot(skel, uleg_l_idx, Vector3(-84.0 * sb, -6.0 * sb, 4.0 * sb))
			_add_rot(skel, uleg_r_idx, Vector3(-84.0 * sb,  6.0 * sb, -4.0 * sb))
			_add_rot(skel, lleg_l_idx, Vector3((82.0 + sw_l) * sb, 0.0, 0.0))
			_add_rot(skel, lleg_r_idx, Vector3((82.0 + sw_r) * sb, 0.0, 0.0))
			_add_rot(skel, spine_idx, Vector3(6.0 * sb, 0.0, 0.0))
			_add_rot(skel, uarm_l_idx, Vector3(-24.0 * sb, 0.0, 14.0 * sb))
			_add_rot(skel, uarm_r_idx, Vector3(-24.0 * sb, 0.0, -14.0 * sb))

		# 2. Living Head Language (Idle Look-Up / Stun Wobble / Poison Droop / Mech Radar)
		if head_idx >= 0 and head_idx < bcnt:
			if absf(pitch_rad) >= 0.0005 or absf(roll_rad) >= 0.0005 or absf(yaw_rad) >= 0.0005:
				var base_q: Quaternion = skel.get_bone_pose_rotation(head_idx)
				var add_q: Quaternion = Quaternion.from_euler(Vector3(pitch_rad, yaw_rad, roll_rad))
				skel.set_bone_pose_rotation(head_idx, (base_q * add_q).normalized())


static func _bake_smooth_normals_cached(src: Mesh) -> ArrayMesh:
	## Computes position-averaged smooth normals ONCE per unique ArrayMesh and packs into ARRAY_COLOR -> 100% watertight outlines with ZERO gaps or floating shards!
	if src == null or not (src is ArrayMesh):
		return null
	var sid: int = src.get_instance_id()
	if _smooth_mesh_cache.has(sid):
		return _smooth_mesh_cache[sid] as ArrayMesh
	var am_src := src as ArrayMesh
	var out_m := ArrayMesh.new()
	for si in range(am_src.get_surface_count()):
		var arrays := am_src.surface_get_arrays(si)
		if arrays.is_empty():
			continue
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		if verts.is_empty() or norms.is_empty():
			continue
		var acc: Dictionary = {}
		for i in range(verts.size()):
			var v := verts[i]
			var k := Vector3i(int(round(v.x * 2000.0)), int(round(v.y * 2000.0)), int(round(v.z * 2000.0)))
			acc[k] = (acc.get(k, Vector3.ZERO) as Vector3) + norms[i]
		var cols := PackedColorArray()
		cols.resize(verts.size())
		for i in range(verts.size()):
			var v := verts[i]
			var k := Vector3i(int(round(v.x * 2000.0)), int(round(v.y * 2000.0)), int(round(v.z * 2000.0)))
			var sn: Vector3 = (acc[k] as Vector3).normalized()
			if sn.length_squared() < 0.01:
				sn = norms[i].normalized()
			cols[i] = Color(sn.x * 0.5 + 0.5, sn.y * 0.5 + 0.5, sn.z * 0.5 + 0.5, 1.0)
		arrays[Mesh.ARRAY_COLOR] = cols
		var blend_shapes: Array[Array] = []
		var lods: Dictionary = {}
		out_m.add_surface_from_arrays(am_src.surface_get_primitive_type(si), arrays, blend_shapes, lods)
		var orig_mat: Material = am_src.surface_get_material(si)
		if orig_mat != null:
			out_m.surface_set_material(si, orig_mat)
	_smooth_mesh_cache[sid] = out_m
	return out_m


static func _get_outline_shader() -> Shader:
	## Watertight Smooth-Normal Toon Outline (reads averaged smooth normal from COLOR.rgb — ZERO split gaps or floating shards even at close zoom!).
	if _outline_shader == null:
		_outline_shader = Shader.new()
		_outline_shader.code = """
shader_type spatial;
render_mode cull_front, unshaded, depth_draw_opaque, shadows_disabled;

uniform float outline_width = 0.030;
uniform vec4 outline_color : source_color = vec4(0.05, 0.06, 0.10, 1.0);

void vertex() {
	vec3 sn = COLOR.rgb * 2.0 - 1.0;
	float sl = length(sn);
	vec3 dir = (sl > 0.12 && sl < 1.35) ? (sn / sl) : normalize(NORMAL);
	VERTEX += dir * outline_width;
}

void fragment() {
	ALBEDO = outline_color.rgb;
}
"""
	return _outline_shader


static func _get_outline_shader_lite() -> Shader:
	## iOS / Android Metal & GLES3-safe Toon Outline (pure NORMAL extrusion — ZERO COLOR vertex attribute reads!).
	if _outline_shader_lite == null:
		_outline_shader_lite = Shader.new()
		_outline_shader_lite.code = """
shader_type spatial;
render_mode cull_front, unshaded, depth_draw_opaque, shadows_disabled;

uniform float outline_width = 0.026;
uniform vec4 outline_color : source_color = vec4(0.05, 0.06, 0.10, 1.0);

void vertex() {
	VERTEX += normalize(NORMAL) * outline_width;
}

void fragment() {
	ALBEDO = outline_color.rgb;
}
"""
	return _outline_shader_lite


static func _get_outline_pass(width: float, outline_col: Color = Color(0.05, 0.06, 0.10, 1.0)) -> ShaderMaterial:
	var lite_p: bool = _is_lite_platform()
	var key: String = "outline_pass|%d|%.3f|%s" % [1 if lite_p else 0, width, outline_col.to_html(false)]
	if _mat_cache.has(key):
		return _mat_cache[key] as ShaderMaterial
	var om := ShaderMaterial.new()
	om.shader = _get_outline_shader_lite() if lite_p else _get_outline_shader()
	om.set_shader_parameter("outline_width", width)
	om.set_shader_parameter("outline_color", outline_col)
	_mat_cache[key] = om
	return om


static func ensure_subtree_char_outlines(root_node: Node, body_width: float = OUTLINE_WIDTH_BODY, outline_col: Color = Color(0.05, 0.06, 0.10, 1.0)) -> void:
	## Lazily attaches mobile-safe outlines to already-spawned character meshes when user flips 'เส้นขอบตัวละคร: เปิด' on iOS/Android!
	if root_node == null or not is_instance_valid(root_node) or not PerfProfile.char_outline_enabled:
		return
	var meshes: Array = []
	var stack: Array[Node] = [root_node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			var ln: String = mi.name.to_lower()
			if mi.visible and mi.mesh != null and ln.find("shadow") < 0 and ln.find("ring") < 0 and ln.find("cape") < 0 and ln.find("ghillie") < 0 and ln.find("facenet") < 0 and ln.find("glint") < 0 and ln.find("sparkle") < 0:
				var needs_att: bool = false
				for si in range(mi.mesh.get_surface_count()):
					var am: Material = mi.get_active_material(si)
					if am != null and not am.has_meta("_base_np"):
						needs_att = true
						break
				if needs_att:
					meshes.append(mi)
		for ch in cur.get_children():
			stack.append(ch)
	if not meshes.is_empty():
		_apply_outline_to_meshes(meshes, body_width, outline_col)


static func _apply_outline_to_meshes(meshes: Array, body_width: float = OUTLINE_WIDTH_BODY, outline_col: Color = Color(0.05, 0.06, 0.10, 1.0)) -> void:
	## Attaches lossless toggleable ink-outline next_pass.
	## On iOS/Android when char_outline is OFF (default), returns immediately (0 material dups, 0 extra passes -> 100% v2.11 boot stability!).
	var lite_m: bool = _is_lite_platform()
	var want_out_now: bool = PerfProfile.char_outline_enabled
	if body_width <= 0.001 or (lite_m and not want_out_now):
		return
	var col_hex: String = outline_col.to_html(false)
	var width_scale: float = clampf(body_width / maxf(0.001, OUTLINE_WIDTH_BODY), 0.85, 1.45)
	for m_obj in meshes:
		var mi := m_obj as MeshInstance3D
		if mi == null or not mi.visible or mi.mesh == null:
			continue
		var ln: String = mi.name.to_lower()
		var orig_surf_mats: Array[Material] = []
		for si_r in range(mi.mesh.get_surface_count()):
			orig_surf_mats.append(mi.get_active_material(si_r))
		if (not lite_m) and (mi.mesh is ArrayMesh):
			var sm_baked: ArrayMesh = _bake_smooth_normals_cached(mi.mesh)
			if sm_baked != null:
				mi.mesh = sm_baked
		var use_w: float = (OUTLINE_WIDTH_FACE * width_scale) if ln.ends_with("_head") else body_width
		var out_pass: ShaderMaterial = _get_outline_pass(use_w, outline_col)
		for si in range(mi.mesh.get_surface_count()):
			var active_m: Material = orig_surf_mats[si] if si < orig_surf_mats.size() else mi.get_active_material(si)
			if active_m == null:
				continue
			if active_m is StandardMaterial3D:
				var sm_chk := active_m as StandardMaterial3D
				var mn: String = sm_chk.resource_name.to_lower()
				if mn.find("glass") >= 0 or mn.find("eye") >= 0 or sm_chk.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
					mi.set_surface_override_material(si, active_m)
					continue
			var okey: String = "with_out|%d|%.3f|%s" % [active_m.get_instance_id(), use_w, col_hex]
			if _mat_cache.has(okey):
				var cached_m: Material = _mat_cache[okey] as Material
				PerfProfile._toggle_mat_outline(cached_m, want_out_now, {})
				mi.set_surface_override_material(si, cached_m)
				continue
			var prev_xr: Material = PerfProfile._find_xray_in_chain(active_m.next_pass)
			var dup_m: Material = active_m.duplicate() as Material
			dup_m.set_meta("_base_np", out_pass)
			if prev_xr != null:
				var ox: Material = out_pass.duplicate() as Material
				ox.next_pass = prev_xr
				dup_m.set_meta("_base_np_xray", ox)
				dup_m.next_pass = ox if want_out_now else prev_xr
			else:
				dup_m.next_pass = out_pass if want_out_now else null
				_mat_cache[okey] = dup_m
			mi.set_surface_override_material(si, dup_m)


static func _get_building_outline_shader() -> Shader:
	## Scale-Invariant Storybook Architectural Ink Outline (auto-divides by MODEL_MATRIX scale so 3.5x houses & 1.3x stalls get identical crisp lineweight!).
	if _building_outline_shader == null:
		_building_outline_shader = Shader.new()
		_building_outline_shader.code = """
shader_type spatial;
render_mode cull_front, unshaded, depth_draw_opaque, shadows_disabled;

uniform float world_width = 0.042;
uniform vec4 outline_color : source_color = vec4(0.11, 0.08, 0.08, 1.0);

void vertex() {
	vec3 sc = vec3(
		max(length(MODEL_MATRIX[0].xyz), 0.001),
		max(length(MODEL_MATRIX[1].xyz), 0.001),
		max(length(MODEL_MATRIX[2].xyz), 0.001)
	);
	vec3 n_dir = normalize(NORMAL);
	VERTEX += (n_dir * world_width) / sc;
}

void fragment() {
	ALBEDO = outline_color.rgb;
}
"""
	return _building_outline_shader


static func _get_building_outline_pass(world_width: float, outline_col: Color) -> ShaderMaterial:
	var key: String = "bld_out|%.3f|%s" % [world_width, outline_col.to_html(false)]
	if _mat_cache.has(key):
		return _mat_cache[key] as ShaderMaterial
	var om := ShaderMaterial.new()
	om.shader = _get_building_outline_shader()
	om.set_shader_parameter("world_width", world_width)
	om.set_shader_parameter("outline_color", outline_col)
	_mat_cache[key] = om
	return om


static func apply_building_outline(root_node: Node, world_width: float = 0.042, outline_col: Color = Color(0.11, 0.08, 0.08, 1.0)) -> void:
	## Applies crisp warm storybook ink outlines to every opaque MeshInstance3D inside a building, tower, stall, or archway!
	## On WebGL2 & Native Mobile (iOS/Android), skip double-pass building outlines -> cuts building draw calls in HALF!
	if _is_lite_platform() or root_node == null or world_width <= 0.001:
		return
	var out_pass: ShaderMaterial = _get_building_outline_pass(world_width, outline_col)
	var local_cache: Dictionary = {} # Scoped per-call so throwaway duplicated building materials NEVER leak into static _mat_cache!
	var stack: Array[Node] = [root_node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.visible and mi.mesh != null:
				if mi.material_override != null:
					var mo: Material = mi.material_override
					var mkey: int = mo.get_instance_id()
					if local_cache.has(mkey):
						mi.material_override = local_cache[mkey] as Material
					else:
						var dup_mo: Material = mo.duplicate() as Material
						dup_mo.next_pass = out_pass
						local_cache[mkey] = dup_mo
						mi.material_override = dup_mo
				else:
					for si in range(mi.mesh.get_surface_count()):
						var active_m: Material = mi.get_active_material(si)
						if active_m == null:
							continue
						if active_m is StandardMaterial3D:
							var sm_chk := active_m as StandardMaterial3D
							if sm_chk.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
								continue
						var okey: int = active_m.get_instance_id()
						if local_cache.has(okey):
							mi.set_surface_override_material(si, local_cache[okey] as Material)
						else:
							var dup_m: Material = active_m.duplicate() as Material
							dup_m.next_pass = out_pass
							local_cache[okey] = dup_m
							mi.set_surface_override_material(si, dup_m)
		for ch in cur.get_children():
			stack.append(ch)


static func get_hero_xray_material() -> ShaderMaterial:
	## Albion / Hades / Diablo Type-1 X-Ray Silhouette (GLES3 depth_test_inverted — glows ONLY on pixels hidden behind buildings/trees OR overlapping fighters/mechs in chaotic brawls!).
	if _hero_xray_mat != null:
		return _hero_xray_mat
	if _xray_silhouette_shader == null:
		_xray_silhouette_shader = Shader.new()
		_xray_silhouette_shader.code = """
shader_type spatial;
render_mode depth_test_inverted, depth_draw_never, blend_mix, unshaded, cull_back, shadows_disabled;

uniform vec4 col_core : source_color = vec4(0.10, 0.96, 0.42, 1.0);
uniform vec4 col_rim  : source_color = vec4(0.76, 1.00, 0.84, 1.0);
uniform float xray_strength = 0.0;

void fragment() {
	if (xray_strength <= 0.01) {
		discard;
	}
	float ndv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float fres = pow(1.0 - ndv, 1.25);
	float pulse = 0.94 + 0.06 * sin(TIME * 5.2);
	ALBEDO = mix(col_core.rgb, col_rim.rgb, clamp(fres * 0.90, 0.0, 1.0)) * pulse;
	ALPHA = clamp((0.62 + fres * 0.36) * xray_strength, 0.0, 0.94);
}
"""
	_hero_xray_mat = ShaderMaterial.new()
	_hero_xray_mat.shader = _xray_silhouette_shader
	_hero_xray_mat.render_priority = 6
	_hero_xray_mat.set_meta("_is_hero_xray", true)
	_hero_xray_mat.set_shader_parameter("xray_strength", 0.0)
	return _hero_xray_mat


static func reset_xray_strength() -> void:
	if _hero_xray_mat != null:
		_hero_xray_mat.set_shader_parameter("xray_strength", 0.0)


static func restore_cached_outlines() -> void:
	## Restores any Type-C ink outline next_pass stripped by Open-World LOW_MOBILE/MEDIUM before entering PvP 3D Arena!
	for mk in _mat_cache.keys():
		var m: Material = _mat_cache[mk] as Material
		if m != null and m.has_meta("_base_np"):
			m.next_pass = m.get_meta("_base_np") as Material


static func apply_hero_xray_silhouette(root_node: Node) -> ShaderMaterial:
	## Appends the local Hero X-Ray Silhouette pass safely onto every opaque mesh in Hero/Mech WITHOUT mutating shared monster/NPC outline passes!
	## Tracks BASE materials in `_xray_base_mats` so dynamic attach/detach stays 100% consistent across WorldPerfProfile outline toggles!
	var xray_m: ShaderMaterial = get_hero_xray_material()
	if root_node == null:
		return xray_m
	var base_mats: Array[Material] = []
	var stack: Array[Node] = [root_node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.mesh != null:
				if mi.material_override != null:
					var dup_mo: Material = mi.material_override.duplicate() as Material
					_append_xray_to_mat_chain(dup_mo, xray_m)
					dup_mo.set_meta("_has_hero_xray", true)
					base_mats.append(dup_mo)
					mi.material_override = dup_mo
				else:
					for si in range(mi.mesh.get_surface_count()):
						var active_m: Material = mi.get_active_material(si)
						if active_m == null:
							continue
						if active_m is StandardMaterial3D and (active_m as StandardMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
							continue
						var dup_m: Material = active_m.duplicate() as Material
						_append_xray_to_mat_chain(dup_m, xray_m)
						dup_m.set_meta("_has_hero_xray", true)
						base_mats.append(dup_m)
						mi.set_surface_override_material(si, dup_m)
		for ch in cur.get_children():
			stack.append(ch)
	root_node.set_meta("_xray_base_mats", base_mats)
	root_node.set_meta("_xray_attached", true)
	return xray_m


static func set_hero_xray_attached(root_node: Node, attached: bool) -> void:
	## Dynamically attaches/detaches Hero X-Ray on each live material chain tail (safe with WorldPerfProfile Tier 0/1/2 outline toggles!).
	if root_node == null or not is_instance_valid(root_node) or not root_node.has_meta("_xray_base_mats"):
		return
	if bool(root_node.get_meta("_xray_attached", true)) == attached:
		return
	root_node.set_meta("_xray_attached", attached)
	var xray_m: ShaderMaterial = get_hero_xray_material()
	var base_mats: Array = root_node.get_meta("_xray_base_mats") as Array
	for bm_v in base_mats:
		var bm: Material = bm_v as Material
		if bm == null:
			continue
		if attached:
			# Walk live chain (e.g. bm -> outline OR bm alone in Tier 0/1) and append xray_m at tail if absent!
			var cur: Material = bm
			var already: bool = false
			for _d in range(4):
				if cur.next_pass == xray_m:
					already = true
					break
				if cur.next_pass == null:
					break
				cur = cur.next_pass
			if not already and cur != xray_m:
				cur.next_pass = xray_m
		else:
			# Walk live chain (and cached _base_np outline if bypassed) to unlink xray_m cleanly!
			var cur2: Material = bm
			for _d2 in range(4):
				if cur2 == null:
					break
				if cur2.next_pass == xray_m:
					cur2.next_pass = null
					break
				cur2 = cur2.next_pass
			if bm.has_meta("_base_np"):
				var bnp: Material = bm.get_meta("_base_np") as Material
				if bnp != null and bnp != xray_m and bnp.next_pass == xray_m:
					bnp.next_pass = null


static func _append_xray_to_mat_chain(mat: Material, xray_m: ShaderMaterial) -> void:
	## Safely duplicates any existing next_pass (e.g. shared Type-C Outline) before chaining X-Ray so other units stay untouched!
	if mat == null:
		return
	if mat.next_pass == null:
		mat.next_pass = xray_m
		return
	if mat.next_pass == xray_m:
		return
	var dup_np: Material = mat.next_pass.duplicate() as Material
	dup_np.next_pass = xray_m
	mat.next_pass = dup_np


static func _get_building_detail_shader() -> Shader:
	## Smart Material-Aware 3D Storybook Building Detail Shader (Ni no Kuni / Studio Ghibli style):
	## Automatically enriches flat solid-color medieval models with 3D Triplanar Terracotta Roof Shingles,
	## Carved Stone Masonry Bricks + Base Moss, Artisanal Stucco Plaster, Wood Grain, Ground Contact AO,
	## and Anti-Glare 2-Step Warm/Cool Anime Cel-Lighting (ZERO blinding white blowout!).
	if _building_detail_shader == null:
		_building_detail_shader = Shader.new()
		_building_detail_shader.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform sampler2D albedo_tex : source_color, hint_default_white, filter_linear_mipmap;
uniform vec4 albedo_col : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float use_tex = 1.0;

varying vec3 v_wpos;
varying vec3 v_wnorm;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void vertex() {
	v_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 raw_c = (use_tex > 0.5) ? (texture(albedo_tex, UV).rgb * albedo_col.rgb) : albedo_col.rgb;
	float luma = dot(raw_c, vec3(0.299, 0.587, 0.114));
	float max_c = max(raw_c.r, max(raw_c.g, raw_c.b));
	float min_c = min(raw_c.r, min(raw_c.g, raw_c.b));
	float sat = (max_c > 0.001) ? ((max_c - min_c) / max_c) : 0.0;

	// Classify material organically from original palette color (sloped red = roof shingles; vertical red = smooth cloth banner!)
	float is_roof  = smoothstep(0.14, 0.30, raw_c.r - max(raw_c.g, raw_c.b)) * smoothstep(0.32, 0.50, sat) * smoothstep(0.18, 0.42, v_wnorm.y);
	float is_stone = (1.0 - smoothstep(0.08, 0.22, sat)) * smoothstep(0.22, 0.42, luma);
	float is_wood  = smoothstep(0.05, 0.18, raw_c.r - raw_c.b) * smoothstep(0.22, 0.40, sat) * (1.0 - is_roof) * (1.0 - smoothstep(0.55, 0.72, luma));
	float is_plaster = clamp(1.0 - is_roof - is_stone - is_wood, 0.0, 1.0);

	// Triplanar world-space coordinates (exact consistent brick/shingle size regardless of building scale!)
	vec3 an = pow(abs(v_wnorm), vec3(4.0));
	an /= max(an.x + an.y + an.z, 0.001);
	vec2 uv_side = (an.x > an.z) ? v_wpos.zy : v_wpos.xy;
	vec2 uv_roof = vec2(v_wpos.x + v_wpos.z * 0.6, v_wpos.y * 1.45);

	// 1. Overlapping Curved Terracotta Roof Shingles
	vec2 sg = uv_roof * vec2(2.6, 3.2);
	float s_row = floor(sg.y);
	vec2 sg_s = vec2(sg.x + mod(s_row, 2.0) * 0.5, sg.y);
	vec2 sf = fract(sg_s);
	float s_id = hash21(floor(sg_s));
	float s_seam_y = smoothstep(0.0, 0.16, sf.y) * smoothstep(1.0, 0.88, sf.y);
	float s_seam_x = smoothstep(0.0, 0.10, sf.x) * smoothstep(1.0, 0.90, sf.x);
	float shingle_f = mix(0.76, 1.08, s_seam_y * s_seam_x * (0.86 + 0.24 * s_id));

	// 2. Carved Alternating Stone Masonry Bricks + Mortar Grooves
	vec2 bg = uv_side * vec2(1.55, 2.45);
	float b_row = floor(bg.y);
	vec2 bg_s = vec2(bg.x + mod(b_row, 2.0) * 0.5, bg.y);
	vec2 bf = fract(bg_s);
	float b_id = hash21(floor(bg_s));
	float b_edge = smoothstep(0.0, 0.10, bf.x) * smoothstep(1.0, 0.90, bf.x) * smoothstep(0.0, 0.14, bf.y) * smoothstep(1.0, 0.86, bf.y);
	float stone_f = mix(0.70, 1.04, b_edge * (0.88 + 0.20 * b_id));

	// 3. Carved Wood Grain & Plank Seams
	float wood_grain = 0.88 + 0.12 * sin(uv_side.x * 16.0 + sin(uv_side.y * 4.5) * 1.6);
	float plank_seam = smoothstep(0.0, 0.08, fract(uv_side.y * 2.8));
	float wood_f = wood_grain * mix(0.80, 1.0, plank_seam);

	// 4. Artisanal Stucco Plaster Grain
	float stucco_n = 0.94 + 0.06 * sin(v_wpos.x * 11.0 + v_wpos.y * 9.0) * cos(v_wpos.z * 10.5 - v_wpos.y * 7.5);

	float detail_m = is_roof * shingle_f + is_stone * stone_f + is_wood * wood_f + is_plaster * stucco_n;
	// Gently clamp pure white surfaces (like forge stone) down to rich warm alabaster/stone so sunlight NEVER blows out to #FFFFFF!
	vec3 safe_base = min(raw_c, vec3(0.82, 0.80, 0.77));
	vec3 col = safe_base * clamp(detail_m, 0.65, 1.12);

	// Ground Contact AO + Subtle Base Moss creeping up the lowest 0.75m of stone/plaster walls!
	float ground_ao = smoothstep(-0.05, 0.95, v_wpos.y);
	float moss_h = (1.0 - smoothstep(0.05, 0.80, v_wpos.y)) * (is_stone * 0.75 + is_plaster * 0.35);
	float moss_n = smoothstep(0.35, 0.78, 0.5 + 0.5 * sin(v_wpos.x * 2.8 + v_wpos.z * 3.1));
	col = mix(col * vec3(0.76, 0.78, 0.74), col, clamp(ground_ao * 0.82 + 0.18, 0.0, 1.0));
	col = mix(col, vec3(0.20, 0.38, 0.18), moss_h * moss_n * 0.42);

	ALBEDO = col;
	ROUGHNESS = 0.90;
	SPECULAR = 0.06;
}

void light() {
	// Crisp Anti-Glare 2-Step Storybook Anime Cel-Lighting (warm golden sun vs cool atmospheric shadow!)
	float ndl = dot(NORMAL, LIGHT);
	float att = clamp(ATTENUATION, 0.0, 1.0);
	float cel = smoothstep(0.05, 0.32, ndl * att);
	vec3 tint = mix(vec3(0.46, 0.50, 0.60), vec3(0.96, 0.93, 0.86), cel);
	DIFFUSE_LIGHT += ALBEDO * tint * LIGHT_COLOR * 0.82;
}
"""
	return _building_detail_shader


static func apply_storybook_building_detail(root_node: Node, world_width: float = 0.042, outline_col: Color = Color(0.11, 0.08, 0.08, 1.0)) -> void:
	## Upgrades any building/tower/windmill/stall/archway with Smart 3D Tile/Brick/Wood detail + Anti-Glare Cel + 3D Ink Outline!
	if root_node == null:
		return
	var out_pass: ShaderMaterial = _get_building_outline_pass(world_width, outline_col) if (not _is_lite_platform() and world_width > 0.001) else null
	var sh: Shader = _get_building_detail_shader()
	var stack: Array[Node] = [root_node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.visible and mi.mesh != null:
				if mi.material_override != null:
					var mo: Material = mi.material_override
					if mo is StandardMaterial3D and (mo as StandardMaterial3D).transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
						var sm_orig := mo as StandardMaterial3D
						var mkey: String = "bld_det_mo|%d|%.3f" % [mo.get_instance_id(), world_width]
						if _mat_cache.has(mkey):
							mi.material_override = _mat_cache[mkey] as Material
						else:
							var sm := ShaderMaterial.new()
							sm.shader = sh
							if sm_orig.albedo_texture != null:
								sm.set_shader_parameter("albedo_tex", sm_orig.albedo_texture)
								sm.set_shader_parameter("use_tex", 1.0)
							else:
								sm.set_shader_parameter("use_tex", 0.0)
							sm.set_shader_parameter("albedo_col", sm_orig.albedo_color)
							sm.next_pass = out_pass
							sm.set_meta("batch_safe_world_shader", true)
							_mat_cache[mkey] = sm
							mi.material_override = sm
				else:
					for si in range(mi.mesh.get_surface_count()):
						var active_m: Material = mi.get_active_material(si)
						if active_m == null:
							continue
						if active_m is StandardMaterial3D:
							var sm_chk := active_m as StandardMaterial3D
							if sm_chk.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
								continue
							var okey: String = "bld_det_so|%d|%.3f" % [active_m.get_instance_id(), world_width]
							if _mat_cache.has(okey):
								mi.set_surface_override_material(si, _mat_cache[okey] as Material)
							else:
								var sm := ShaderMaterial.new()
								sm.shader = sh
								if sm_chk.albedo_texture != null:
									sm.set_shader_parameter("albedo_tex", sm_chk.albedo_texture)
									sm.set_shader_parameter("use_tex", 1.0)
								else:
									sm.set_shader_parameter("use_tex", 0.0)
								sm.set_shader_parameter("albedo_col", sm_chk.albedo_color)
								sm.next_pass = out_pass
								sm.set_meta("batch_safe_world_shader", true)
								_mat_cache[okey] = sm
								mi.set_surface_override_material(si, sm)
		for ch in cur.get_children():
			stack.append(ch)


static func _get_selective_dye_shader(two_sided: bool = false) -> Shader:
	## Smart Garment-Specific Accent Dye Shader + Crisp Anti-Glare Matte-Toon Lighting!
	## Preserves 100% crisp character faces, skin, hair, and base outfits while dyeing ONLY exact gear accent zones!
	if two_sided:
		if _selective_dye_shader_2s != null:
			return _selective_dye_shader_2s
	else:
		if _selective_dye_shader != null:
			return _selective_dye_shader
	var cull_str: String = "cull_disabled" if two_sided else "cull_back"
	var lite_sh: bool = _is_lite_platform()
	# Only two-sided alpha-cutout capes/ghillie need `discard`; opaque armor/bodies omit `discard` to preserve Apple A14/Mali/Adreno TBDR Early-Z & HSR!
	var cutout_snip: String = "\tif (tx.a < 0.45) {\n\t\tdiscard;\n\t}\n" if two_sided else ""
	var fw_snip: String = "" if lite_sh else "\t// Precompute screen-space derivatives BEFORE optional alpha cutout so 2x2 pixel quads stay 100% uniform!\n\tfloat fw_tx = length(fwidth(tx.rgb));\n\tfloat fw_nrm = length(fwidth(NORMAL));\n"
	var ink_snip: String = """	float ndv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float rim_ink = smoothstep(0.24, 0.08, ndv) * 0.70;
	float cloth_mask = 1.0 - face_protect * 0.82;
	float ink_w = clamp(rim_ink * cloth_mask, 0.0, 0.78);""" if lite_sh else """	// Crisp Interior Clothing Seam & 3D Armor Crease Ink (protects cute faces 100%!)
	float tex_edge = smoothstep(0.08, 0.24, fw_tx);
	float geo_crease = smoothstep(0.20, 0.48, fw_nrm);
	float ndv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float rim_ink = smoothstep(0.22, 0.08, ndv) * 0.72;
	float cloth_mask = 1.0 - face_protect * 0.82;
	float ink_w = clamp(max(max(tex_edge * 0.82, geo_crease * 0.76), rim_ink) * cloth_mask, 0.0, 0.88);"""
	var rim_snip: String = "" if lite_sh else "\tRIM = mix(0.06, 0.16, steel_eff);\n\tRIM_TINT = 0.35;\n"
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, """ + cull_str + """, diffuse_toon;

uniform sampler2D albedo_tex : source_color, hint_default_white, filter_linear_mipmap;
uniform vec4 dye_col : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float dye_strength = 0.0;
uniform int mask_mode = 0;
uniform float y_min = -10.0;
uniform float y_max = 10.0;
uniform float emit_boost = 0.0;

varying vec3 v_lpos;

void vertex() {
	v_lpos = VERTEX;
}

void fragment() {
	vec4 tx = texture(albedo_tex, UV);
""" + fw_snip + cutout_snip + """	vec3 base_c = tx.rgb;
	float luma = dot(base_c, vec3(0.299, 0.587, 0.114));
	float max_c = max(base_c.r, max(base_c.g, base_c.b));
	float min_c = min(base_c.r, min(base_c.g, base_c.b));
	float sat = (max_c > 0.001) ? ((max_c - min_c) / max_c) : 0.0;

	// Protect smooth peach faces so crisp clothing ink never muddies character faces!
	float face_protect = smoothstep(0.66, 0.80, base_c.r) * smoothstep(0.46, 0.62, base_c.g) * smoothstep(0.08, 0.22, base_c.r - base_c.b);
	float is_steel_px = (1.0 - smoothstep(0.10, 0.22, sat)) * smoothstep(0.24, 0.36, luma) * (1.0 - smoothstep(0.74, 0.86, luma));

	float m = 0.0;
	if (mask_mode == 0) {
		m = 1.0;
	} else if (mask_mode == 1) {
		m = smoothstep(y_min - 0.03, y_min + 0.03, v_lpos.y) * (1.0 - smoothstep(y_max - 0.03, y_max + 0.03, v_lpos.y));
	} else if (mask_mode == 2) {
		float is_warm = smoothstep(0.08, 0.22, base_c.r - base_c.b) * smoothstep(0.32, 0.52, sat);
		float not_skin = 1.0 - smoothstep(0.55, 0.72, base_c.g);
		m = is_warm * not_skin;
	} else if (mask_mode == 3) {
		m = smoothstep(0.08, 0.20, base_c.g - max(base_c.r, base_c.b));
	} else if (mask_mode == 4 || mask_mode == 6) {
		// Rogue #17: Sleek gunmetal hood + Soft Pastel-Tinted Chest Tunic ("เปลี่ยนสีอ่อนๆ") + crisp class accent!
		float is_green_cloth = smoothstep(0.03, 0.12, base_c.g - base_c.r) * smoothstep(0.16, 0.34, sat);
		vec3 steel_slate = vec3(0.30, 0.34, 0.40) * clamp(luma * 1.45 + 0.14, 0.26, 1.10);
		vec3 soft_tunic = vec3(0.62, 0.66, 0.72) * clamp(luma * 1.32 + 0.28, 0.44, 1.02);
		if (mask_mode == 6) {
			base_c = mix(base_c, soft_tunic, is_green_cloth);
			is_steel_px = max(is_steel_px, is_green_cloth * 0.22);
			float is_xtie = smoothstep(0.12, 0.26, base_c.r - base_c.b) * smoothstep(0.38, 0.56, sat) * smoothstep(0.75, 0.90, v_lpos.y);
			m = max(is_xtie, is_green_cloth * 0.50);
		} else {
			base_c = mix(base_c, mix(steel_slate, soft_tunic, 0.55), is_green_cloth);
			is_steel_px = max(is_steel_px, is_green_cloth * 0.45);
			m = is_green_cloth * 0.44;
		}
	} else if (mask_mode == 5) {
		// Barbarian: Forged iron-grey mail tunic + Crimson Ruby belt/bracers!
		float is_cream = (1.0 - smoothstep(0.18, 0.34, sat)) * smoothstep(0.54, 0.72, luma) * (1.0 - smoothstep(0.10, 0.22, base_c.r - base_c.b));
		vec3 iron_mail = vec3(0.42, 0.45, 0.50) * clamp(luma * 1.12, 0.38, 0.96);
		base_c = mix(base_c, iron_mail, is_cream * 0.88);
		is_steel_px = max(is_steel_px, is_cream * 0.90);
		float in_y = smoothstep(y_min - 0.03, y_min + 0.03, v_lpos.y) * (1.0 - smoothstep(y_max - 0.03, y_max + 0.03, v_lpos.y));
		float is_brown = smoothstep(0.05, 0.14, base_c.r - base_c.b) * smoothstep(0.24, 0.42, sat) * (1.0 - smoothstep(0.45, 0.62, luma));
		m = in_y * is_brown;
	} else if (mask_mode == 7) {
		float is_grey_trim = (1.0 - smoothstep(0.10, 0.20, sat)) * smoothstep(0.42, 0.54, luma) * (1.0 - smoothstep(0.78, 0.90, luma));
		m = is_grey_trim;
	} else if (mask_mode == 8) {
		// Druid Forest-Green / Olive Cloth ONLY (white antlers & face 100% untouched!)
		m = smoothstep(0.05, 0.14, base_c.g - base_c.b) * smoothstep(-0.08, 0.02, base_c.g - base_c.r) * (1.0 - smoothstep(0.56, 0.72, base_c.r));
	} else if (mask_mode == 9) {
		// Cleric: ONLY dark blue-slate cloth hood & tabard dyed; silver steel plates gleam as forged steel!
		float is_cloth = smoothstep(0.05, 0.13, base_c.b - base_c.r) * (1.0 - smoothstep(0.38, 0.50, base_c.r));
		float is_plate = (1.0 - is_cloth) * (1.0 - smoothstep(0.14, 0.26, sat)) * smoothstep(0.35, 0.50, luma);
		base_c = mix(base_c, vec3(0.54, 0.58, 0.64) * clamp(luma * 1.22, 0.38, 1.04), is_plate * 0.55);
		is_steel_px = max(is_steel_px, is_plate);
		m = is_cloth;
	} else if (mask_mode == 11) {
		// Marksman: Forged gunmetal-steel tactical plates + Steel-Teal cloak trim!
		float not_skin_m = 1.0 - smoothstep(0.58, 0.74, base_c.r) * smoothstep(0.10, 0.24, base_c.r - base_c.b);
		float is_olive = smoothstep(0.01, 0.11, base_c.g - base_c.b) * (1.0 - smoothstep(0.56, 0.70, luma)) * not_skin_m;
		vec3 gunmetal = vec3(0.34, 0.38, 0.44) * clamp(luma * 1.48 + 0.14, 0.28, 1.06);
		base_c = mix(base_c, gunmetal, is_olive);
		is_steel_px = max(is_steel_px, is_olive * 0.70);
		m = is_olive;
	} else if (mask_mode == 12) {
		// Mage (Female): Replace ALL purple hat & robe cloth with Forest Jade / equipped class color + warm gold hat band!
		float is_purple_cloth = smoothstep(0.05, 0.14, base_c.b - base_c.g) * smoothstep(0.14, 0.28, sat);
		float is_hat_band = smoothstep(0.08, 0.22, base_c.r - base_c.b) * smoothstep(0.32, 0.52, sat) * (1.0 - smoothstep(0.55, 0.72, base_c.g));
		base_c = mix(base_c, vec3(0.84, 0.68, 0.26) * clamp(luma * 1.2 + 0.15, 0.3, 1.05), is_hat_band * 0.85);
		m = is_purple_cloth;
	} else if (mask_mode == 13) {
		// Tiefling Body/Arms: Bright Lavender Skin + Forged Steel Plates + Royal Amethyst Leather Vest!
		float is_red_skin = smoothstep(0.28, 0.44, base_c.r - base_c.g) * smoothstep(0.22, 0.38, base_c.r - base_c.b) * smoothstep(0.55, 0.72, base_c.r);
		face_protect = max(face_protect, is_red_skin);
		vec3 lav_skin = vec3(0.84, 0.72, 0.98) * clamp(luma * 1.25 + 0.30, 0.45, 1.02);
		base_c = mix(base_c, lav_skin, is_red_skin);
		float is_armor_grey = (1.0 - is_red_skin) * (1.0 - smoothstep(0.14, 0.26, sat)) * smoothstep(0.26, 0.40, luma) * (1.0 - smoothstep(0.68, 0.80, luma));
		base_c = mix(base_c, vec3(0.50, 0.54, 0.60) * clamp(luma * 1.25, 0.36, 1.02), is_armor_grey * 0.72);
		is_steel_px = max(is_steel_px, is_armor_grey);
		float not_white = 1.0 - (1.0 - smoothstep(0.10, 0.22, sat)) * smoothstep(0.68, 0.82, luma);
		float is_vest = (1.0 - is_red_skin) * (1.0 - is_armor_grey) * not_white * (1.0 - smoothstep(0.62, 0.78, luma));
		m = is_vest;
	} else if (mask_mode == 14) {
		// Tiefling Head: Luminous Lavender Skin + Dark Amethyst Horns + Midnight Plum Hair!
		float is_red_skin = smoothstep(0.28, 0.44, base_c.r - base_c.g) * smoothstep(0.22, 0.38, base_c.r - base_c.b) * smoothstep(0.55, 0.72, base_c.r);
		float is_horn_y = smoothstep(1.88, 2.02, v_lpos.y);
		face_protect = max(face_protect, is_red_skin * (1.0 - is_horn_y));
		vec3 lav_skin = vec3(0.84, 0.72, 0.98) * clamp(luma * 1.25 + 0.30, 0.45, 1.02);
		vec3 horn_col = vec3(0.46, 0.22, 0.68) * clamp(luma * 1.35 + 0.12, 0.22, 0.95);
		base_c = mix(base_c, mix(lav_skin, horn_col, is_horn_y), is_red_skin);
		float is_teal_hair = smoothstep(0.06, 0.16, base_c.b - base_c.r) * (1.0 - smoothstep(0.38, 0.50, base_c.r));
		vec3 dark_plum_hair = vec3(0.20, 0.13, 0.32) * clamp(luma * 1.55 + 0.10, 0.18, 0.88);
		base_c = mix(base_c, dark_plum_hair, is_teal_hair);
		m = is_teal_hair * 0.45;
	} else if (mask_mode == 15) {
		// Tiefling Legs/Tail: Lavender Skin + Dyed Boots
		float is_red_skin = smoothstep(0.28, 0.44, base_c.r - base_c.g) * smoothstep(0.22, 0.38, base_c.r - base_c.b) * smoothstep(0.55, 0.72, base_c.r);
		face_protect = max(face_protect, is_red_skin);
		vec3 lav_skin = vec3(0.84, 0.72, 0.98) * clamp(luma * 1.25 + 0.30, 0.45, 1.02);
		base_c = mix(base_c, lav_skin, is_red_skin);
		float in_boot = smoothstep(y_min - 0.03, y_min + 0.03, v_lpos.y) * (1.0 - smoothstep(y_max - 0.03, y_max + 0.03, v_lpos.y));
		m = in_boot * (1.0 - is_red_skin);
	} else if (mask_mode == 16) {
		// Brushed Forged-Steel Knight Helmet & Plate Armor!
		vec3 forged_steel = vec3(0.56, 0.60, 0.67) * clamp(luma * 1.30 + 0.06, 0.34, 1.05);
		base_c = mix(base_c, forged_steel, 0.82);
		is_steel_px = 1.0;
		m = 1.0;
	} else if (mask_mode == 17) {
		// Vampire Head: Dye ONLY swept-back dark hair to Helmet color while keeping pale face & eyes 100% crisp!
		float is_pale_face = smoothstep(0.36, 0.54, luma);
		face_protect = max(face_protect, is_pale_face);
		float is_dark_hair = (1.0 - smoothstep(0.24, 0.38, luma));
		// Protect front eyes/eyebrows/mouth (lower-front face zone) while dyeing crown, bangs & back hair cleanly!
		float in_eye_zone = smoothstep(0.18, 0.28, v_lpos.z) * (1.0 - smoothstep(1.66, 1.76, v_lpos.y)) * smoothstep(1.18, 1.30, v_lpos.y);
		float hair_m = is_dark_hair * (1.0 - in_eye_zone);
		luma = mix(luma, clamp(luma * 1.65 + 0.44, 0.44, 0.78), hair_m);
		m = hair_m;
	}

	float shade = clamp(pow(max(luma, 0.04), 0.76) * 1.22 + 0.08, 0.16, 1.06);
	vec3 eff_dye_col = (mask_mode == 6) ? mix(dye_col.rgb, vec3(0.92, 0.94, 0.98), 0.38) : dye_col.rgb;
	vec3 dyed = eff_dye_col * shade;
	vec3 out_col = mix(base_c, dyed, clamp(m * dye_strength, 0.0, 1.0));

""" + ink_snip + """
	out_col = mix(out_col, vec3(0.04, 0.05, 0.08), ink_w);

	ALBEDO = min(out_col, vec3(0.90, 0.90, 0.91));
	float steel_eff = clamp(is_steel_px * (1.0 - m * dye_strength * 0.65) * (1.0 - ink_w), 0.0, 1.0);
	METALLIC = mix(0.05, 0.42, steel_eff);
	ROUGHNESS = mix(0.86, 0.46, steel_eff);
	SPECULAR = mix(0.10, 0.48, steel_eff);
""" + rim_snip + """	if (emit_boost > 0.01 && m > 0.25) {
		EMISSION = dye_col.rgb * emit_boost * m;
	}
}
"""
	if two_sided:
		_selective_dye_shader_2s = sh
	else:
		_selective_dye_shader = sh
	return sh


static func _detect_arch_from_tree(root_n: Node) -> String:
	var stack: Array[Node] = [root_n]
	while not stack.is_empty():
		var c: Node = stack.pop_back()
		if c is MeshInstance3D:
			var ln: String = (c as MeshInstance3D).name.to_lower()
			if ln.begins_with("mage_"): return "mage"
			if ln.begins_with("knight_"): return "knight"
			if ln.begins_with("rogue"): return "rogue"
			if ln.begins_with("barbarian_"): return "barbarian"
			if ln.begins_with("marksman_"): return "marksman"
		for ch in c.get_children():
			stack.append(ch)
	return "generic"


static func apply_selective_gear_dye(root_n: Node, head_id: String, chest_id: String, boots_id: String, arch_hint: String = "") -> void:
	var h_def: Dictionary = EquipReg.get_item_def("head", head_id)
	var c_def: Dictionary = EquipReg.get_item_def("chest", chest_id)
	var b_def: Dictionary = EquipReg.get_item_def("boots", boots_id)
	var h_col: Color = h_def.get("dye_col", h_def.get("color", Color(0.90, 0.20, 0.26))) as Color
	var c_col: Color = c_def.get("dye_col", c_def.get("color", Color(0.90, 0.20, 0.26))) as Color
	var b_col: Color = b_def.get("dye_col", b_def.get("color", Color(0.90, 0.20, 0.26))) as Color
	var arch: String = arch_hint if not arch_hint.is_empty() else _detect_arch_from_tree(root_n)
	_apply_selective_gear_rec(root_n, arch, h_col, c_col, b_col)


static func _apply_selective_gear_rec(node: Node, arch: String, h_col: Color, c_col: Color, b_col: Color) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.visible and mi.mesh != null:
			var ln: String = mi.name.to_lower()
			var is_cape: bool = ln.find("cape") >= 0
			var is_ghillie: bool = ln.find("ghillie") >= 0 or ln.find("facenet") >= 0
			var target_c := Color.WHITE
			var strength: float = 0.0
			var mask_mode: int = 0
			var y_min: float = -10.0
			var y_max: float = 10.0
			var emit_boost: float = 0.0
			var matched: bool = true

			if arch == "tiefling":
				# Tiefling V4: Bright Lavender Skin + Dark Amethyst Horns + Forged Steel Plates + Royal Amethyst Vest/Boots!
				if ln.ends_with("_head"):
					target_c = h_col; strength = 0.85; mask_mode = 14
				elif ln.find("body") >= 0 or ln.find("arm") >= 0:
					target_c = c_col; strength = 0.88; mask_mode = 13
				elif ln.find("leg") >= 0 or ln.find("foot") >= 0:
					target_c = b_col; strength = 0.84; mask_mode = 15; y_min = -0.20; y_max = 0.24
				elif ln.find("tail") >= 0:
					target_c = b_col; strength = 0.0; mask_mode = 15; y_min = -10.0; y_max = -9.0
				else:
					matched = false
			elif arch == "mage":
				# Mage (Female) V4: Full Forest Jade Witch Hat + Robe + Cape (ZERO purple!) + Warm Gold Hat Band + Ink Detail!
				if ln.find("leg") >= 0 or ln.find("foot") >= 0:
					target_c = b_col; strength = 0.84; mask_mode = 1; y_min = -0.20; y_max = 0.23
				elif is_cape:
					target_c = c_col; strength = 0.90; mask_mode = 0
				elif ln.find("hat") >= 0:
					target_c = h_col; strength = 0.92; mask_mode = 12
				elif ln.find("body") >= 0 or ln.find("arm") >= 0:
					target_c = c_col; strength = 0.92; mask_mode = 12
				elif ln.ends_with("_head"):
					target_c = Color.WHITE; strength = 0.0; mask_mode = 0 # Crisp ink outline/detail while keeping face & black hair 100% natural!
				else:
					matched = false
			elif ln.find("leg") >= 0 or ln.find("foot") >= 0:
				target_c = b_col; strength = 0.82; mask_mode = 1; y_min = -0.20; y_max = 0.23
			elif is_cape:
				target_c = c_col; strength = 0.90; mask_mode = 0
			elif arch == "knight":
				# Forged Brushed-Steel Knight Armor + Subtle Gold Visor Specular + Blazing Royal Gold Cape & Chest Wax Crest!
				if ln.find("visor") >= 0:
					target_c = h_col; strength = 0.26; mask_mode = 16
				elif ln.find("helmet") >= 0:
					target_c = h_col; strength = 0.10; mask_mode = 16
				elif ln.find("body") >= 0:
					target_c = c_col; strength = 0.92; mask_mode = 2
				elif ln.find("arm") >= 0:
					target_c = c_col; strength = 0.0; mask_mode = 16
				else:
					target_c = Color.WHITE; strength = 0.0; mask_mode = 0
			elif arch == "rogue":
				if ln.find("mask") >= 0:
					target_c = h_col; strength = 0.88; mask_mode = 0
				elif ln.find("body") >= 0:
					target_c = c_col; strength = 0.90; mask_mode = 6
				elif ln.find("head") >= 0 or ln.find("arm") >= 0:
					target_c = h_col if ln.find("head") >= 0 else c_col; strength = 0.86; mask_mode = 4
				else:
					matched = false
			elif arch == "barbarian":
				if ln.find("bearhat") >= 0:
					target_c = h_col; strength = 0.92; mask_mode = 2
				elif ln.find("body") >= 0:
					target_c = c_col; strength = 0.92; mask_mode = 5; y_min = 0.42; y_max = 0.82
				elif ln.find("arm") >= 0:
					target_c = c_col; strength = 0.90; mask_mode = 5; y_min = 0.85; y_max = 1.30
				else:
					target_c = Color.WHITE; strength = 0.0; mask_mode = 0
			elif arch == "marksman":
				if ln.find("goggle") >= 0:
					target_c = h_col; strength = 0.98; mask_mode = 3; emit_boost = 0.85
				elif is_ghillie:
					target_c = h_col if ln.find("head") >= 0 else c_col; strength = 0.44; mask_mode = 11
				elif ln.find("head") >= 0:
					target_c = h_col; strength = 0.36; mask_mode = 11
				elif ln.find("body") >= 0 or ln.find("arm") >= 0:
					target_c = c_col; strength = 0.40; mask_mode = 11
				else:
					matched = false
			elif arch == "ninja":
				if ln.find("headband") >= 0:
					target_c = h_col; strength = 0.90; mask_mode = 2
				elif ln.find("mask") >= 0:
					target_c = h_col; strength = 0.68; mask_mode = 0
				elif ln.find("chest") >= 0 or ln.find("arm") >= 0:
					target_c = c_col; strength = 0.90; mask_mode = 2
				else:
					target_c = Color.WHITE; strength = 0.0; mask_mode = 0
			elif arch == "cleric":
				if ln.ends_with("_head"):
					target_c = h_col; strength = 0.82; mask_mode = 9
				elif ln.find("body") >= 0:
					target_c = c_col; strength = 0.80; mask_mode = 9
				elif ln.find("arm") >= 0:
					target_c = c_col; strength = 0.0; mask_mode = 16
				else:
					matched = false
			elif arch == "vampire":
				if ln.find("wing") >= 0:
					target_c = c_col; strength = 0.88; mask_mode = 0
				elif ln.find("head") >= 0:
					target_c = h_col; strength = 0.90; mask_mode = 17
				elif ln.find("body") >= 0 or ln.find("arm") >= 0:
					target_c = c_col; strength = 0.90; mask_mode = 2
				else:
					target_c = Color.WHITE; strength = 0.0; mask_mode = 0
			elif arch == "druid":
				if ln.ends_with("_head"):
					target_c = h_col; strength = 0.84; mask_mode = 8
				elif ln.find("body") >= 0 or ln.find("arm") >= 0 or ln.find("backpack") >= 0:
					target_c = c_col; strength = 0.84; mask_mode = 8
				else:
					matched = false
			else:
				if ln.ends_with("_head"):
					matched = false
				elif ln.find("hat") >= 0 or ln.find("helmet") >= 0 or ln.find("visor") >= 0:
					target_c = h_col; strength = 0.42; mask_mode = 0
				elif ln.find("body") >= 0:
					target_c = c_col; strength = 0.65; mask_mode = 2
				else:
					matched = false

			if matched:
				var two_s: bool = is_cape or is_ghillie
				for si in range(mi.mesh.get_surface_count()):
					var bm: Material = mi.get_active_material(si)
					var tex: Texture2D = null
					if bm is StandardMaterial3D:
						var orig := bm as StandardMaterial3D
						var mn: String = orig.resource_name.to_lower()
						if mn.find("glass") >= 0 or mn.find("eye") >= 0:
							continue
						if (not two_s) and orig.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
							continue
						tex = orig.albedo_texture
					elif bm is ShaderMaterial:
						tex = (bm as ShaderMaterial).get_shader_parameter("albedo_tex") as Texture2D
					var tid: int = tex.get_instance_id() if tex != null else 0
					var dkey: String = "sdye2|%d|%s|%d|%d|%.2f|%.2f|%.2f|%.2f" % [tid, target_c.to_html(), mask_mode, int(two_s), strength, y_min, y_max, emit_boost]
					if _mat_cache.has(dkey):
						mi.set_surface_override_material(si, _mat_cache[dkey] as Material)
						continue
					var sm := ShaderMaterial.new()
					sm.shader = _get_selective_dye_shader(two_s)
					if tex != null:
						sm.set_shader_parameter("albedo_tex", tex)
					sm.set_shader_parameter("dye_col", target_c)
					sm.set_shader_parameter("dye_strength", strength)
					sm.set_shader_parameter("mask_mode", mask_mode)
					sm.set_shader_parameter("y_min", y_min)
					sm.set_shader_parameter("y_max", y_max)
					sm.set_shader_parameter("emit_boost", emit_boost)
					_mat_cache[dkey] = sm
					mi.set_surface_override_material(si, sm)
	for c in node.get_children():
		_apply_selective_gear_rec(c, arch, h_col, c_col, b_col)


static func _dedup_node_textures(n: Node, base_dir: String) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		if mi.mesh != null:
			for si in range(mi.mesh.get_surface_count()):
				var mat: Material = mi.get_active_material(si)
				if mat is StandardMaterial3D:
					var sm := mat as StandardMaterial3D
					if sm.albedo_texture != null:
						var t_key: String = "%s|%s|%dx%d" % [base_dir, sm.albedo_texture.resource_name, sm.albedo_texture.get_width(), sm.albedo_texture.get_height()]
						if _tex_cache.has(t_key):
							sm.albedo_texture = _tex_cache[t_key] as Texture2D
						else:
							_tex_cache[t_key] = sm.albedo_texture
	for ch in n.get_children():
		_dedup_node_textures(ch, base_dir)


static func load_gltf_packed(res_path: String) -> PackedScene:
	if res_path.is_empty():
		return null
	if _scene_cache.has(res_path):
		return _scene_cache[res_path] as PackedScene
	if ResourceLoader.exists(res_path):
		var res_ps = ResourceLoader.load(res_path)
		if res_ps is PackedScene:
			_scene_cache[res_path] = res_ps
			return res_ps as PackedScene
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	var loaded_ok: bool = false
	var abs_p: String = ProjectSettings.globalize_path(res_path)
	var base_dir_used: String = abs_p.get_base_dir()
	if FileAccess.file_exists(abs_p):
		st.base_path = base_dir_used
		loaded_ok = (doc.append_from_file(abs_p, st, 0, base_dir_used) == OK)
	if not loaded_ok and FileAccess.file_exists(res_path):
		var buf: PackedByteArray = FileAccess.get_file_as_bytes(res_path)
		if not buf.is_empty():
			base_dir_used = res_path.get_base_dir() + "/"
			st.base_path = base_dir_used
			loaded_ok = (doc.append_from_buffer(buf, base_dir_used, st) == OK)
	if not loaded_ok:
		return null
	var scn: Node = doc.generate_scene(st)
	if scn == null:
		return null
	_dedup_node_textures(scn, base_dir_used)
	_set_owner_rec(scn, scn)
	var ps := PackedScene.new()
	if ps.pack(scn) == OK:
		_scene_cache[res_path] = ps
	scn.free()
	return _scene_cache.get(res_path, null) as PackedScene


static func instantiate_prop(res_path: String) -> Node3D:
	var ps: PackedScene = load_gltf_packed(res_path)
	if ps == null:
		return null
	return ps.instantiate() as Node3D


static func load_png_texture(res_path: String) -> Texture2D:
	if res_path.is_empty():
		return null
	if _tex_cache.has(res_path):
		return _tex_cache[res_path] as Texture2D
	if ResourceLoader.exists(res_path):
		var res_tx = ResourceLoader.load(res_path)
		if res_tx is Texture2D:
			_tex_cache[res_path] = res_tx
			return res_tx as Texture2D
	var img: Image = null
	if FileAccess.file_exists(res_path):
		var buf: PackedByteArray = FileAccess.get_file_as_bytes(res_path)
		if not buf.is_empty():
			var tmp := Image.new()
			var ok_i: int = tmp.load_png_from_buffer(buf) if res_path.to_lower().ends_with(".png") else tmp.load_jpg_from_buffer(buf)
			if ok_i == OK:
				img = tmp
	if img == null or img.is_empty():
		var abs_p: String = ProjectSettings.globalize_path(res_path)
		if not FileAccess.file_exists(abs_p):
			return null
		img = Image.load_from_file(abs_p)
	if img == null or img.is_empty():
		return null
	var tx := ImageTexture.create_from_image(img)
	_tex_cache[res_path] = tx
	return tx


static func _set_owner_rec(n: Node, owner_n: Node) -> void:
	for c in n.get_children():
		c.owner = owner_n
		_set_owner_rec(c, owner_n)


static func _scan_rig_nodes(node: Node, out: Dictionary, hide_props: bool = true) -> void:
	if node is AnimationPlayer and out["anim_player"] == null:
		out["anim_player"] = node
	elif node is Skeleton3D and out["skeleton"] == null:
		out["skeleton"] = node
	elif node is MeshInstance3D:
		var mi := node as MeshInstance3D
		var ln: String = mi.name.to_lower()
		var hide_it: bool = false
		if hide_props:
			for kw in HIDE_BUNDLED_PROPS:
				if ln.find(kw) >= 0:
					hide_it = true
					break
		if hide_it:
			mi.visible = false
		else:
			(out["meshes"] as Array).append(mi)
	for c in node.get_children():
		_scan_rig_nodes(c, out, hide_props)


static func _apply_toon_rim_and_optional_tex(meshes: Array, override_tex: Texture2D = null, tint: Color = Color.WHITE, emissive_boost: Color = Color(0, 0, 0, 0)) -> void:
	var tex_id: int = override_tex.get_instance_id() if override_tex != null else 0
	for m_obj in meshes:
		var mi := m_obj as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		for si in range(mi.mesh.get_surface_count()):
			var base_m: Material = mi.get_active_material(si)
			var base_id: int = base_m.get_instance_id() if base_m != null else 0
			var m_key: String = "%d|%d|%s|%s" % [base_id, tex_id, tint.to_html(), emissive_boost.to_html()]
			if _mat_cache.has(m_key):
				mi.set_surface_override_material(si, _mat_cache[m_key] as Material)
				continue

			var sm := StandardMaterial3D.new()
			var is_glass: bool = false
			var is_glow: bool = false
			if base_m is StandardMaterial3D:
				var orig_sm := base_m as StandardMaterial3D
				var mname: String = orig_sm.resource_name.to_lower()
				is_glass = (mname.find("glass") >= 0 or mname.find("visor") >= 0 or orig_sm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED)
				is_glow = (mname.find("glow") >= 0 or mname.find("eye") >= 0 or orig_sm.emission_enabled)
				sm = orig_sm.duplicate() as StandardMaterial3D

			if override_tex != null and not is_glass and not is_glow:
				sm.albedo_texture = override_tex
			if not is_glass:
				# Gently cap bright white surfaces (skeleton skulls, white armor, pale faces) to 0.88 so details NEVER blow out under sunlight!
				var r_c: float = minf(0.88, sm.albedo_color.r * tint.r)
				var g_c: float = minf(0.87, sm.albedo_color.g * tint.g)
				var b_c: float = minf(0.86, sm.albedo_color.b * tint.b)
				sm.albedo_color = Color(r_c, g_c, b_c, sm.albedo_color.a)
			# Crisp Anti-Glare Matte-Toon for ALL Heroes, Monsters, Skeletons, Mechs & Weapons (ZERO blinding SPECULAR_TOON white blobs!)
			if not is_glass:
				sm.metallic = minf(0.14, sm.metallic)
				sm.roughness = maxf(0.78, sm.roughness)
				sm.metallic_specular = 0.14
			sm.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
			sm.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
			sm.rim_enabled = true
			sm.rim = 0.06
			sm.rim_tint = 0.45
			if emissive_boost.a > 0.01 and not is_glow and not is_glass:
				sm.emission_enabled = true
				sm.emission = Color(emissive_boost.r, emissive_boost.g, emissive_boost.b)
				sm.emission_energy_multiplier = emissive_boost.a
			_mat_cache[m_key] = sm
			mi.set_surface_override_material(si, sm)


static func _attach_gltf_weapon(skel: Skeleton3D, bone_name: String, gltf_path: String, rot_deg: Vector3, pos_off: Vector3, sc: float = 1.05, glow_col: Color = Color(0, 0, 0, 0), sparkle_count: int = 0) -> Node3D:
	if skel == null or gltf_path.is_empty():
		return null
	if skel.find_bone(bone_name) < 0:
		return null
	var w_inst: Node3D = instantiate_prop(gltf_path)
	if w_inst == null:
		return null
	var ba := BoneAttachment3D.new()
	ba.bone_name = bone_name
	skel.add_child(ba)
	var holder := Node3D.new()
	holder.rotation_degrees = rot_deg
	holder.position = pos_off
	holder.scale = Vector3(sc, sc, sc)
	holder.set_meta("base_scale", sc)
	holder.set_meta("base_rot_deg", rot_deg)
	holder.set_meta("base_pos", pos_off)
	var found_w := {"anim_player": null, "skeleton": null, "meshes": []}
	_scan_rig_nodes(w_inst, found_w, false)
	_apply_toon_rim_and_optional_tex(found_w["meshes"], null, Color.WHITE, glow_col)
	_apply_outline_to_meshes(found_w["meshes"], OUTLINE_WIDTH_BODY)
	holder.add_child(w_inst)
	# 3rd-Hit Combo Ready Golden Anime Star Glint (`✦`) using shared static meshes & material (zero per-weapon alloc!)
	if _c3_mat_shared == null:
		_c3_mat_shared = StandardMaterial3D.new()
		_c3_mat_shared.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_c3_mat_shared.albedo_color = Color(1.0, 0.94, 0.36, 0.98)
		_c3_mat_shared.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_c3_arm_a_shared = BoxMesh.new(); _c3_arm_a_shared.size = Vector3(0.46, 0.065, 0.065)
		_c3_arm_b_shared = BoxMesh.new(); _c3_arm_b_shared.size = Vector3(0.065, 0.46, 0.065)
		_c3_arm_c_shared = BoxMesh.new(); _c3_arm_c_shared.size = Vector3(0.065, 0.065, 0.46)
	var c3_pivot := Node3D.new()
	c3_pivot.name = "Combo3Glint"
	c3_pivot.position = Vector3(0.0, 0.72, 0.0)
	c3_pivot.visible = false
	for bm in [_c3_arm_a_shared, _c3_arm_b_shared, _c3_arm_c_shared]:
		var mi3 := MeshInstance3D.new()
		mi3.mesh = bm
		mi3.material_override = _c3_mat_shared
		mi3.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		c3_pivot.add_child(mi3)
	holder.add_child(c3_pivot)
	# Layer-1 +8..+10 Forge Sparkles: crisp orbiting diamond motes using shared static BoxMesh!
	if sparkle_count > 0 and glow_col.a > 0.01:
		if _forge_dot_mesh_shared == null:
			_forge_dot_mesh_shared = BoxMesh.new()
			_forge_dot_mesh_shared.size = Vector3(0.085, 0.085, 0.085)
		var sp_pivot := Node3D.new()
		sp_pivot.name = "ForgeSparkles"
		sp_pivot.position = Vector3(0.0, 0.55, 0.0)
		var sp_mat := StandardMaterial3D.new()
		sp_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sp_mat.albedo_color = Color(minf(1.0, glow_col.r * 1.25 + 0.25), minf(1.0, glow_col.g * 1.25 + 0.25), minf(1.0, glow_col.b * 1.25 + 0.25), 0.96)
		sp_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		for si in range(sparkle_count):
			var ang: float = float(si) / float(sparkle_count) * TAU
			var mi := MeshInstance3D.new()
			mi.mesh = _forge_dot_mesh_shared
			mi.material_override = sp_mat
			mi.position = Vector3(cos(ang) * 0.24, (float(si) - 1.0) * 0.22, sin(ang) * 0.24)
			mi.rotation_degrees = Vector3(45.0, 45.0, 45.0)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			sp_pivot.add_child(mi)
		holder.add_child(sp_pivot)
	ba.add_child(holder)
	return holder


static func build_thrown_scythe_model(is_mech: bool) -> Node3D:
	## Builds a standalone 3D clone of the character's REAL Scythe (`harpoon` Human or `shotgun_bot` Mech)
	## to be tied to the Soul Chain and hurled outward during Scythe Q (`harpoon_w` / `ranger_pull_q`)!
	var root := Node3D.new()
	var spin_pivot := Node3D.new()
	spin_pivot.name = "SpinPivot"
	root.add_child(spin_pivot)
	var w_path: String = ""
	var ac: Color = Color(0.32, 0.96, 1.00) if is_mech else Color(0.68, 0.44, 1.00)
	var sc_v: float = 0.72 if is_mech else 0.56
	if is_mech:
		var mdef: Dictionary = MechReg.get_mech("shotgun_bot")
		w_path = str(mdef.get("weapon_r_gltf", ""))
	else:
		var wdef: Dictionary = EquipReg.get_item_def("weapon", "harpoon")
		w_path = str(wdef.get("model_path", ""))
	var ps: PackedScene = load_gltf_packed(w_path) if not w_path.is_empty() else null
	if ps != null:
		var w_inst: Node3D = ps.instantiate() as Node3D
		var found := {"anim_player": null, "skeleton": null, "meshes": []}
		_scan_rig_nodes(w_inst, found, false)
		_apply_toon_rim_and_optional_tex(found["meshes"], null, Color.WHITE, Color(ac.r, ac.g, ac.b, 0.46))
		_apply_outline_to_meshes(found["meshes"], OUTLINE_WIDTH_BODY)
		# Lay the scythe horizontally with handle near pivot (chain anchor) & curved blade sweeping out forward!
		w_inst.rotation_degrees = Vector3(84.0, 0.0, 12.0) if is_mech else Vector3(84.0, 180.0, -8.0)
		w_inst.position = Vector3(0.0, 0.0, 0.14)
		w_inst.scale = Vector3(sc_v, sc_v, sc_v)
		spin_pivot.add_child(w_inst)
	return root


static func _attach_head_life(skel: Skeleton3D, arch_id: String = "") -> Dictionary:
	## Attaches HeadLookModifier + Distinct Male/Female Posture & Gait bones (NO eye-blinking -> 100% original KayKit face art!).
	var out := {"head_mod": null}
	if skel == null:
		return out
	var hi: int = skel.find_bone("head")
	if hi >= 0:
		var hmod := HeadLookModifier.new()
		hmod.name = "HeadLookModifier"
		hmod.head_idx = hi
		if not arch_id.is_empty():
			hmod.use_gender_posture = true
			hmod.is_female = (arch_id in ["ninja", "cleric", "tiefling", "rogue", "mage"])
			hmod.hips_idx = skel.find_bone("hips")
			hmod.spine_idx = skel.find_bone("spine")
			hmod.chest_idx = skel.find_bone("chest")
			hmod.uarm_l_idx = skel.find_bone("upperarm.l")
			hmod.uarm_r_idx = skel.find_bone("upperarm.r")
			hmod.uleg_l_idx = skel.find_bone("upperleg.l")
			hmod.uleg_r_idx = skel.find_bone("upperleg.r")
			hmod.lleg_l_idx = skel.find_bone("lowerleg.l")
			hmod.lleg_r_idx = skel.find_bone("lowerleg.r")
		skel.add_child(hmod)
		out["head_mod"] = hmod
	return out


static func _get_status_tint_overlay(mode: String) -> StandardMaterial3D:
	if mode == "none" or mode.is_empty():
		return null
	var k: String = "status_ov|" + mode
	if _mat_cache.has(k):
		return _mat_cache[k] as StandardMaterial3D
	var sm := StandardMaterial3D.new()
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	sm.specular_mode = BaseMaterial3D.SPECULAR_TOON
	sm.rim_enabled = true
	sm.rim = 0.55
	if mode == "poison":
		# Sickly toxic purple-green sheen for Poison / Anti-Heal!
		sm.albedo_color = Color(0.56, 0.22, 0.78, 0.40)
		sm.emission_enabled = true
		sm.emission = Color(0.42, 0.86, 0.26)
		sm.emission_energy_multiplier = 0.32
	elif mode == "slow":
		# Cold frost-blue sheen for Slow!
		sm.albedo_color = Color(0.28, 0.68, 1.00, 0.34)
		sm.emission_enabled = true
		sm.emission = Color(0.38, 0.84, 1.00)
		sm.emission_energy_multiplier = 0.28
	elif mode == "hit_flash":
		# Blazing 1-2 frame White-Gold Anime Impact Flash (every hit visibly POPS!)
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.albedo_color = Color(1.00, 0.96, 0.84, 0.68)
		sm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	elif mode == "broken":
		# Unmistakable Armor-Broken Fiery Orange-Red Vulnerability Glow (replaces tiny unreadable shoulder icon!)
		sm.albedo_color = Color(1.00, 0.26, 0.06, 0.62)
		sm.rim = 0.92
		sm.rim_tint = 0.85
		sm.emission_enabled = true
		sm.emission = Color(1.00, 0.34, 0.06)
		sm.emission_energy_multiplier = 0.96
	elif mode == "heal_glow":
		# Warm Jade-Gold Revitalizing Body Aura (brief 0.28s life surge whenever healed!)
		sm.albedo_color = Color(0.28, 0.96, 0.62, 0.34)
		sm.rim = 0.90
		sm.rim_tint = 0.85
		sm.emission_enabled = true
		sm.emission = Color(0.36, 1.00, 0.72)
		sm.emission_energy_multiplier = 0.58
	elif mode == "vanish":
		# Ghost Hood Stealth: silky translucent violet-crimson phantom shader (100% works in GLES3!)
		sm.albedo_color = Color(0.62, 0.26, 0.58, 0.36)
		sm.cull_mode = BaseMaterial3D.CULL_BACK
		sm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		sm.rim = 0.85
		sm.rim_tint = 0.80
		sm.emission_enabled = true
		sm.emission = Color(0.76, 0.28, 0.64)
		sm.emission_energy_multiplier = 0.45
	_mat_cache[k] = sm
	return sm


static func _sync_status_tint(pack: Dictionary, want_mode: String) -> void:
	if str(pack.get("status_mode", "none")) == want_mode:
		return
	pack["status_mode"] = want_mode
	var ov: StandardMaterial3D = _get_status_tint_overlay(want_mode)
	var is_vanish: bool = (want_mode == "vanish")
	var meshes: Array = pack.get("meshes", []) as Array
	for m_obj in meshes:
		var mi := m_obj as MeshInstance3D
		if mi != null and is_instance_valid(mi):
			if is_vanish:
				mi.material_overlay = null
				mi.material_override = ov
			else:
				mi.material_override = null
				mi.material_overlay = ov


static func _attach_knight_cape_to_cleric(skel: Skeleton3D, meshes_out: Array) -> void:
	if skel == null:
		return
	if _cached_knight_cape_mesh == null:
		var k_ps: PackedScene = load_gltf_packed(HERO_ARCHETYPES["knight"])
		if k_ps != null:
			var k_inst: Node3D = k_ps.instantiate() as Node3D
			var stack: Array[Node] = [k_inst]
			while not stack.is_empty():
				var cur: Node = stack.pop_back()
				if cur is MeshInstance3D and cur.name.to_lower().find("cape") >= 0:
					var mi_k := cur as MeshInstance3D
					_cached_knight_cape_mesh = mi_k.mesh
					if _cached_knight_cape_mesh != null and _cached_knight_cape_mesh.get_surface_count() > 0:
						_cached_knight_cape_mat = mi_k.get_active_material(0)
					break
				for ch in cur.get_children():
					stack.append(ch)
			k_inst.free()
	if _cached_knight_cape_mesh == null:
		return
	var chest_idx: int = skel.find_bone("chest")
	if chest_idx < 0:
		return
	var ba := BoneAttachment3D.new()
	ba.name = "ClericCapeAttach"
	ba.bone_name = "chest"
	skel.add_child(ba)
	var cape_mi := MeshInstance3D.new()
	cape_mi.name = "Cleric_KnightCape"
	cape_mi.mesh = _cached_knight_cape_mesh
	if _cached_knight_cape_mat != null:
		cape_mi.set_surface_override_material(0, _cached_knight_cape_mat)
	cape_mi.transform = skel.get_bone_global_rest(chest_idx).affine_inverse()
	cape_mi.position += Vector3(0.0, 0.02, -0.04)
	ba.add_child(cape_mi)
	meshes_out.append(cape_mi)


static func build_hero_rig(archetype_id: String, weapon_id: String, gear_plus: int = 0, head_id: String = "", chest_id: String = "", boots_id: String = "", is_local_hero: bool = true, is_enemy_outline: bool = false) -> Dictionary:
	var res_p: String = str(HERO_ARCHETYPES.get(archetype_id, HERO_ARCHETYPES["barbarian"]))
	var ps: PackedScene = load_gltf_packed(res_p)
	if ps == null:
		ps = load_gltf_packed(HERO_ARCHETYPES["knight"])
	if ps == null:
		return {}
	var inst: Node3D = ps.instantiate() as Node3D
	var root := Node3D.new()
	var pivot := Node3D.new()
	pivot.rotation.y = 0.0 # Native +Z facing aligns 100% (0.0 deg error!) with hero_anchor.rotation.y = -vface + PI*0.5!
	pivot.scale = Vector3(0.92, 0.92, 0.92)
	pivot.add_child(inst)
	root.add_child(pivot)

	var found := {"anim_player": null, "skeleton": null, "meshes": []}
	_scan_rig_nodes(inst, found, true)
	if archetype_id == "cleric":
		_attach_knight_cape_to_cleric(found["skeleton"] as Skeleton3D, found["meshes"] as Array)
	_apply_toon_rim_and_optional_tex(found["meshes"])

	# Selective Per-Part Gear Dye (keeps original KayKit base colors + dyes Head/Chest/Boots accents!)
	var ld_def: Dictionary = EquipReg.get_class_starter_loadout(weapon_id)
	var eff_h: String = head_id if not head_id.is_empty() else str(ld_def.get("head", "ghost_hood"))
	var eff_c: String = chest_id if not chest_id.is_empty() else str(ld_def.get("chest", "pirate_coat"))
	var eff_b: String = boots_id if not boots_id.is_empty() else str(ld_def.get("boots", "captain_boots"))
	apply_selective_gear_dye(inst, eff_h, eff_c, eff_b, archetype_id)
	# Skip outline on two-sided capes & alpha-cutout ghillie leaves so silk capes shine cleanly from front AND back!
	var out_meshes: Array = []
	for m_o in (found["meshes"] as Array):
		var mi_o := m_o as MeshInstance3D
		if mi_o != null:
			var ln_o: String = mi_o.name.to_lower()
			if ln_o.find("cape") >= 0 or ln_o.find("ghillie") >= 0 or ln_o.find("facenet") >= 0:
				continue
			out_meshes.append(mi_o)
	# Painterly Ink Outline: Local Hero = Deep Warm-Ink (blends naturally into Ghibli world!), Enemy = Deep Scarlet, Ally = Midnight Ink!
	var is_self_out: bool = is_local_hero and not is_enemy_outline
	var out_col: Color = Color(0.78, 0.12, 0.18, 1.0) if is_enemy_outline else (Color(0.08, 0.07, 0.10, 1.0) if is_self_out else Color(0.05, 0.06, 0.10, 1.0))
	var out_w: float = (OUTLINE_WIDTH_BODY * 1.08) if is_self_out else ((OUTLINE_WIDTH_BODY * 1.16) if is_enemy_outline else OUTLINE_WIDTH_BODY)
	_apply_outline_to_meshes(out_meshes, out_w, out_col)

	var skel: Skeleton3D = found["skeleton"] as Skeleton3D
	var w_def: Dictionary = EquipReg.get_item_def("weapon", weapon_id)
	var w_path: String = str(w_def.get("model_path", "res://assets/models/weapons/AvianSwordsman_Sword.gltf"))
	var w_rot := Vector3(-8.0, 180.0, -10.0)
	var w_pos := Vector3(0.0, 0.02, 0.04)
	var w_sc: float = 1.05
	match weapon_id:
		"cutlass":
			w_rot = Vector3(-8.0, 180.0, -10.0); w_pos = Vector3(0.0, 0.02, 0.04); w_sc = 1.05
		"brass_hammer":
			w_rot = Vector3(-8.0, 180.0, -10.0); w_pos = Vector3(0.0, 0.02, 0.04); w_sc = 1.12
		"harpoon":
			w_rot = Vector3(-16.0, 180.0, -8.0); w_pos = Vector3(0.0, 0.02, -0.10); w_sc = 1.14
		"steam_rifle":
			w_rot = Vector3(0.0, 90.0, 0.0); w_pos = Vector3(0.0, 0.04, 0.06); w_sc = 1.08
		"tide_staff":
			# Mage + Lorekeeper_Staff (#W29) — clear of hat brim & face!
			w_rot = Vector3(-12.0, 180.0, -22.0); w_pos = Vector3(0.04, 0.04, 0.06); w_sc = 1.08
	var glow_c := Color(0, 0, 0, 0)
	var sp_cnt: int = 0
	if gear_plus >= 5:
		var ac: Color = w_def.get("accent", Color(1.0, 0.78, 0.28)) as Color
		glow_c = Color(ac.r, ac.g, ac.b, 0.36 + float(gear_plus - 5) * 0.11)
		if gear_plus >= 8:
			sp_cnt = 3
	var w_node: Node3D = _attach_gltf_weapon(skel, "handslot.r", w_path, w_rot, w_pos, w_sc, glow_c, sp_cnt)
	# True Dual Blades ("ดาบคู่") — mount matching off-hand Runeblade in handslot.l for Cutlass heroes!
	if weapon_id == "cutlass":
		_attach_gltf_weapon(skel, "handslot.l", w_path, Vector3(-8.0, 180.0, 10.0), Vector3(0.0, 0.02, 0.04), w_sc * 0.96, glow_c, 0)
	# Attach procedural HeadLookModifier ONLY on local Hero (saves 390+ GDScript bone rotations/frame across 20v20 PvP bots!)
	var life_d: Dictionary = _attach_head_life(skel, archetype_id) if is_local_hero else {"head_mod": null}

	var ap: AnimationPlayer = AnimBank.ensure_player_and_inject(inst, skel, found["anim_player"] as AnimationPlayer)
	if ap != null:
		ap.play(AnimBank.pick_clip(ap, ["Idle_A", "Idle"]))

	return {
		"kind": "hero",
		"arch": archetype_id,
		"weapon_id": weapon_id,
		"head_id": eff_h,
		"chest_id": eff_c,
		"boots_id": eff_b,
		"root": root,
		"model_pivot": pivot,
		"anim_player": ap,
		"skeleton": skel,
		"meshes": found["meshes"],
		"status_mode": "none",
		"weapon_node": w_node,
		"head_mod": life_d["head_mod"],
		"idle_sec": 0.0,
		"look_blend": 0.0,
		"last_t": -1.0,
		"base_scale": 0.92,
		"last_clip": "Idle_A",
	}


static func build_mech_rig(mech_id: String, skin_idx: int = 0, gear_plus: int = 0, is_local_hero: bool = true) -> Dictionary:
	var mdef: Dictionary = MechReg.get_mech(mech_id)
	var eff_id: String = str(mdef.get("id", "blade_bot"))
	var glb_p: String = str(mdef.get("glb_path", "res://assets/models/mechs/Robot_Two.glb"))
	var alt_glb: String = str(mdef.get("glb_alt_model", ""))
	if skin_idx == 1 and not alt_glb.is_empty():
		glb_p = alt_glb
	var ps: PackedScene = load_gltf_packed(glb_p)
	if ps == null:
		return {}
	var inst: Node3D = ps.instantiate() as Node3D
	var root := Node3D.new()
	var pivot := Node3D.new()
	var sc: float = 0.92 * float(mdef.get("scale_mult", 1.28))
	pivot.rotation.y = 0.0 # Native +Z facing aligns 100% with sim facing!
	pivot.add_child(inst)
	root.add_child(pivot)

	var found := {"anim_player": null, "skeleton": null, "meshes": []}
	_scan_rig_nodes(inst, found, false)

	var skel: Skeleton3D = found["skeleton"] as Skeleton3D
	var is_large_rig: bool = (skel != null and AnimBank.detect_rig_size(skel) == "large")
	# Normalize Rig_Large skeletons (e.g., Clanker) by 0.58x so height matches all other Mechs cleanly!
	if is_large_rig:
		sc *= 0.58
	pivot.scale = Vector3(sc, sc, sc)

	var tex_path: String = str(mdef.get("tex_alt" if skin_idx == 1 else "tex_default", ""))
	var ov_tex: Texture2D = load_png_texture(tex_path)
	var ac: Color = mdef.get("aura_col", Color(1.0, 0.68, 0.20)) as Color
	var body_tint: Color = (mdef.get("body_tint", Color.WHITE) as Color) if skin_idx == 0 else Color.WHITE
	_apply_toon_rim_and_optional_tex(found["meshes"], ov_tex, body_tint, Color(ac.r, ac.g, ac.b, 0.14))
	var m_out_col: Color = Color(0.14, 1.00, 0.42, 1.0) if is_local_hero else Color(0.05, 0.06, 0.10, 1.0)
	var m_out_w: float = (OUTLINE_WIDTH_LARGE if is_large_rig else OUTLINE_WIDTH_BODY) * (1.36 if is_local_hero else 1.0)
	_apply_outline_to_meshes(found["meshes"], m_out_w, m_out_col)

	var wr_p: String = str(mdef.get("weapon_r_gltf", ""))
	var wl_p: String = str(mdef.get("weapon_l_gltf", ""))
	var m_glow_a: float = 0.22 + (0.20 + float(gear_plus - 5) * 0.09 if gear_plus >= 5 else 0.0)
	var m_sp_cnt: int = 3 if gear_plus >= 8 else 0
	var w_glow := Color(ac.r, ac.g, ac.b, m_glow_a)
	var wr_rot := Vector3(0.0, 90.0, 0.0)
	var wr_pos := Vector3(0.0, 0.04, 0.04)
	var wr_sc: float = 1.05
	var wl_rot := Vector3(0.0, 90.0, 0.0)
	var wl_pos := Vector3(0.0, 0.04, 0.04)
	var wl_sc: float = 1.05

	match eff_id:
		"blade_bot":
			# Robot_Two + Twin SpaceRanger_Blade (#W43)
			wr_rot = Vector3(-10.0, 180.0, -8.0); wr_pos = Vector3(0.0, 0.04, 0.05); wr_sc = 1.12
			wl_rot = Vector3(-10.0, 180.0, 8.0);  wl_pos = Vector3(0.0, 0.04, 0.05); wl_sc = 1.08
		"clanker":
			# Clanker (Rig_Large normalized 0.58x) + hammer_A (#W10) — sweet-spot 1.95x chunky Titan Warhammer angled clearly OUTWARD from body!
			wr_rot = Vector3(68.0, 180.0, 34.0); wr_pos = Vector3(0.08, 0.04, 0.12); wr_sc = 1.95
		"shotgun_bot":
			# Robot_Two Blue + Skeleton_Scythe (#W18) — firmly gripped right inside fist, curved blade rising cleanly above floor (min_y >= +0.34m)!
			wr_rot = Vector3(-10.0, 85.0, -34.0); wr_pos = Vector3(0.0, 0.05, 0.04); wr_sc = 1.06
		"plasma_trooper":
			# Robot_One White + sniper.glb (#W51) — pistol grip in right hand & handguard resting on left hand!
			wr_rot = Vector3(0.0, 90.0, 0.0);     wr_pos = Vector3(0.32, -0.25, -0.06); wr_sc = 2.15
		"arcane_orb":
			# Robot_Two Yellow + staff_D (#W31) — firmly gripped right inside fist, golden crystal rising cleanly!
			wr_rot = Vector3(-16.0, 180.0, -24.0); wr_pos = Vector3(0.0, 0.06, 0.04); wr_sc = 1.04

	var w_node: Node3D = _attach_gltf_weapon(skel, "handslot.r", wr_p, wr_rot, wr_pos, wr_sc, w_glow, m_sp_cnt)
	if not wl_p.is_empty():
		_attach_gltf_weapon(skel, "handslot.l", wl_p, wl_rot, wl_pos, wl_sc, w_glow, 0)
	var m_life: Dictionary = _attach_head_life(skel) if is_local_hero else {"head_mod": null}

	var ap: AnimationPlayer = AnimBank.ensure_player_and_inject(inst, skel, found["anim_player"] as AnimationPlayer)
	var prof: Dictionary = get_weapon_or_mech_anim_profile("cutlass", true, eff_id)
	var init_clip: String = "Idle_A"
	if ap != null:
		init_clip = AnimBank.pick_clip(ap, prof["idle"] as Array[String], "Idle_A")
		ap.play(init_clip)

	return {
		"kind": "mech",
		"mech_id": eff_id,
		"mech_skin": skin_idx,
		"root": root,
		"model_pivot": pivot,
		"anim_player": ap,
		"skeleton": skel,
		"meshes": found["meshes"],
		"status_mode": "none",
		"weapon_node": w_node,
		"head_mod": m_life["head_mod"],
		"idle_sec": 0.0,
		"look_blend": 0.0,
		"last_t": -1.0,
		"base_scale": sc,
		"last_clip": init_clip,
	}


static func build_monster_rig(mob_id: String, is_phase2: bool = false) -> Dictionary:
	var mdef: Dictionary = MonsterReg.get_monster(mob_id)
	var glb_p: String = str(mdef.get("kaykit_glb", "res://assets/models/monsters/Skeleton_Warrior.glb"))
	if is_phase2 and not str(mdef.get("phase2_glb", "")).is_empty():
		glb_p = str(mdef["phase2_glb"])
	var ps: PackedScene = load_gltf_packed(glb_p)
	if ps == null:
		ps = load_gltf_packed("res://assets/models/monsters/Skeleton_Warrior.glb")
	if ps == null:
		return {}
	var inst: Node3D = ps.instantiate() as Node3D
	var cat: String = str(mdef.get("category", "normal"))
	var sc: float = 1.56 if cat == "boss" else (1.22 if cat == "elite" else 0.92)
	if is_phase2:
		sc *= 1.14
	var root := Node3D.new()
	var pivot := Node3D.new()
	pivot.rotation.y = 0.0 # Native +Z facing!
	pivot.add_child(inst)
	root.add_child(pivot)

	var found := {"anim_player": null, "skeleton": null, "meshes": []}
	_scan_rig_nodes(inst, found, false)

	var skel: Skeleton3D = found["skeleton"] as Skeleton3D
	var is_cc0_native: bool = (glb_p.find("monsters_cc0/") >= 0)
	var is_large_m: bool = (not is_cc0_native) and (skel != null and AnimBank.detect_rig_size(skel) == "large")
	if is_cc0_native:
		# Auto-normalize CC0 Quaternius monster visual height to match Chibi Heroes & KayKit Monsters cleanly!
		var min_y: float = 999.0
		var max_y: float = -999.0
		for mi_c in found["meshes"]:
			if mi_c is MeshInstance3D and (mi_c as MeshInstance3D).mesh != null:
				var ab: AABB = (mi_c as MeshInstance3D).mesh.get_aabb()
				min_y = minf(min_y, ab.position.y)
				max_y = maxf(max_y, ab.position.y + ab.size.y)
		var raw_h: float = maxf(0.6, max_y - min_y) if max_y > min_y else 2.2
		var want_h: float = float(mdef.get("target_h", 0.0))
		if want_h <= 0.05:
			want_h = 2.85 if cat == "boss" else (2.45 if cat == "elite" else 1.95)
		sc = want_h / raw_h
		if is_phase2:
			sc *= 1.14
		if min_y < -0.02 and min_y > -2.0:
			inst.position.y = -min_y
	elif is_large_m:
		sc *= 0.58
	pivot.scale = Vector3(sc, sc, sc)

	var ov_tex: Texture2D = null
	if glb_p.find("OrcRaider") >= 0:
		ov_tex = load_png_texture("res://assets/models/monsters/orc_texture_A.png")
	var em := Color(0, 0, 0, 0)
	if cat == "boss":
		var pc: Color = mdef.get("placeholder_color", Color(1.0, 0.25, 0.30)) as Color
		em = Color(pc.r, pc.g, pc.b, 0.16)
	_apply_toon_rim_and_optional_tex(found["meshes"], ov_tex, Color.WHITE, em)
	# On WebGL2 & Native Mobile, skip double-pass inverted-hull outline on monsters (cuts skinned passes by 50% while Hero/Mech stay crisp!).
	if not _is_lite_platform():
		_apply_outline_to_meshes(found["meshes"], OUTLINE_WIDTH_LARGE if is_large_m else OUTLINE_WIDTH_BODY)

	var m_hlife: Dictionary = {"head_mod": null}
	var ap: AnimationPlayer = found["anim_player"] as AnimationPlayer
	var init_clip: String = "Idle_A"
	if is_cc0_native:
		# Preserve native CC0 Quaternius animations (Idle/Walk/Run/Flying/Bite/Headbutt/Punch/Death) without KayKit bone injection!
		if ap != null:
			for anm_n in ap.get_animation_list():
				var anm_s: String = str(anm_n)
				var low_a: String = anm_s.to_lower()
				if low_a.find("idle") >= 0 or low_a.find("walk") >= 0 or low_a.find("run") >= 0 or low_a.find("flying") >= 0 or low_a.find("gallop") >= 0:
					var a_res: Animation = ap.get_animation(anm_n)
					if a_res != null:
						a_res.loop_mode = Animation.LOOP_LINEAR
			init_clip = AnimBank.pick_clip(ap, ["Flying_Idle", "Flying", "Idle", "Idle_2"], "Idle")
			if not init_clip.is_empty():
				ap.play(init_clip)
	else:
		if cat == "boss":
			m_hlife = _attach_head_life(skel)
		ap = AnimBank.ensure_player_and_inject(inst, skel, ap)
		if ap != null:
			init_clip = AnimBank.pick_clip(ap, ["Skeletons_Idle", "Idle_B", "Idle_A", "Idle"])
			ap.play(init_clip)

	return {
		"kind": "monster",
		"mob_id": mob_id,
		"is_native_cc0": is_cc0_native,
		"phase2": is_phase2,
		"root": root,
		"model_pivot": pivot,
		"anim_player": ap,
		"skeleton": skel,
		"meshes": found["meshes"],
		"status_mode": "none",
		"head_mod": m_hlife["head_mod"],
		"idle_sec": 0.0,
		"last_t": -1.0,
		"base_scale": sc,
		"last_clip": init_clip,
	}


static func build_pet_3d(pet_id: String) -> Node3D:
	var pdef: Dictionary = EquipReg.get_item_def("pet", pet_id)
	var glb_p: String = str(pdef.get("glb_path", "res://assets/models/pets/animal-cat.glb"))
	var inst: Node3D = instantiate_prop(glb_p)
	var root := Node3D.new()
	if inst != null:
		inst.rotation.y = 0.0 # Native +Z facing!
		inst.scale = Vector3(0.56, 0.56, 0.56)
		var found := {"anim_player": null, "skeleton": null, "meshes": []}
		_scan_rig_nodes(inst, found, false)
		_apply_toon_rim_and_optional_tex(found["meshes"])
		_apply_outline_to_meshes(found["meshes"], OUTLINE_WIDTH_BODY)
		root.add_child(inst)
	return root


const _ANIM_PROF_MECH_BLADE_BOT: Dictionary = {
	"idle": ["Melee_Blocking", "Idle_B", "Idle_A"] as Array[String],
	"run": ["Walking_B", "Walking_A", "Running_A"] as Array[String],
	"run_speed": 1.18,
	"charge": ["Melee_Blocking", "Melee_Block", "Idle_B"] as Array[String],
	"combo1": ["Melee_1H_Attack_Slice_Diagonal", "Melee_1H_Attack_Stab"] as Array[String],
	"combo2": ["Melee_1H_Attack_Slice_Horizontal", "Melee_1H_Attack_Chop"] as Array[String],
	"combo3": ["Melee_1H_Attack_Jump_Chop", "Melee_2H_Attack_Spin"] as Array[String],
	"skill_q": ["Melee_1H_Attack_Slice_Horizontal", "Melee_2H_Attack_Slice"] as Array[String],
	"skill_e": ["Melee_1H_Attack_Slice_Horizontal", "Melee_2H_Attack_Slice"] as Array[String],
}
const _ANIM_PROF_MECH_CLANKER: Dictionary = {
	"idle": ["Melee_2H_Idle", "Idle_B", "Idle_A"] as Array[String],
	"run": ["Walking_A", "Running_A"] as Array[String],
	"run_speed": 1.10,
	"charge": ["Melee_Block", "Melee_2H_Idle", "Idle_B"] as Array[String],
	"combo1": ["Melee_2H_Attack", "Melee_1H_Slash", "Melee_2H_Attack_Chop"] as Array[String],
	"combo2": ["Melee_2H_Slam", "Melee_1H_Slash", "Melee_2H_Attack_Slice"] as Array[String],
	"combo3": ["Melee_2H_Slam", "Melee_2H_Attack", "Melee_1H_Attack_Jump_Chop"] as Array[String],
	"skill_q": ["Melee_2H_Attack", "Melee_2H_Slam", "Melee_1H_Slash"] as Array[String],
	"skill_e": ["Melee_2H_Slam", "Melee_2H_Attack", "Melee_1H_Attack_Jump_Chop"] as Array[String],
}
const _ANIM_PROF_MECH_SHOTGUN: Dictionary = {
	"idle": ["Melee_2H_Idle", "Idle_B", "Idle_A"] as Array[String],
	"run": ["Walking_B", "Walking_A", "Running_A"] as Array[String],
	"run_speed": 1.16,
	"charge": ["Melee_Blocking", "Melee_Block", "Idle_B"] as Array[String],
	"combo1": ["Melee_2H_Attack_Stab", "Melee_1H_Attack_Stab"] as Array[String],
	"combo2": ["Melee_2H_Attack_Slice", "Melee_1H_Attack_Slice_Horizontal"] as Array[String],
	"combo3": ["Melee_2H_Attack_Chop", "Melee_1H_Attack_Jump_Chop"] as Array[String],
	"skill_q": ["Throw", "Melee_2H_Attack_Stab"] as Array[String],
	"skill_e": ["Melee_2H_Attack_Chop", "Melee_1H_Attack_Jump_Chop"] as Array[String],
}
const _ANIM_PROF_MECH_ARCANE: Dictionary = {
	"idle": ["Idle_B", "Ranged_Magic_Raise", "Idle_A"] as Array[String],
	"run": ["Skeletons_Walking", "Walking_C", "Walking_A"] as Array[String],
	"run_speed": 1.08,
	"charge": ["Ranged_Magic_Spellcasting_Long", "Ranged_Magic_Raise"] as Array[String],
	"combo1": ["Ranged_Magic_Shoot", "Spellcast_Shoot"] as Array[String],
	"combo2": ["Ranged_Magic_Shoot", "Spellcast_Shoot"] as Array[String],
	"combo3": ["Ranged_Magic_Summon", "Ranged_Magic_Shoot"] as Array[String],
	"skill_q": ["Ranged_Magic_Shoot", "Ranged_Magic_Raise"] as Array[String],
	"skill_e": ["Ranged_Magic_Summon", "Ranged_Magic_Spellcasting_Long"] as Array[String],
}
const _ANIM_PROF_MECH_PLASMA: Dictionary = {
	"idle": ["Ranged_2H_Aiming", "Idle_B", "Idle_A"] as Array[String],
	"run": ["Running_HoldingRifle", "Walking_C", "Running_A"] as Array[String],
	"run_speed": 1.12,
	"charge": ["Ranged_2H_Aiming", "Ranged_1H_Aiming"] as Array[String],
	"combo1": ["Ranged_2H_Shoot", "Ranged_1H_Shoot"] as Array[String],
	"combo2": ["Ranged_2H_Shoot", "Ranged_1H_Shoot"] as Array[String],
	"combo3": ["Ranged_2H_Shooting", "Ranged_2H_Shoot"] as Array[String],
	"skill_q": ["Ranged_2H_Shooting", "Ranged_2H_Shoot"] as Array[String],
	"skill_e": ["Ranged_2H_Shooting", "Ranged_Magic_Summon", "Ranged_2H_Shoot"] as Array[String],
}
const _ANIM_PROF_HAMMER: Dictionary = {
	"idle": ["Melee_2H_Idle", "Idle_B", "Idle_A"] as Array[String],
	"run": ["Walking_B", "Running_B", "Running_A"] as Array[String],
	"run_speed": 1.48,
	"charge": ["Melee_Blocking", "Melee_Block", "Block"] as Array[String],
	"combo1": ["Melee_2H_Attack_Chop", "Melee_2H_Attack", "Melee_1H_Slash"] as Array[String],
	"combo2": ["Melee_2H_Attack_Slice", "Melee_2H_Slam", "Melee_1H_Slash"] as Array[String],
	"combo3": ["Melee_1H_Attack_Jump_Chop", "Melee_2H_Slam", "Melee_2H_Attack_Chop"] as Array[String],
	"skill_q": ["Melee_2H_Attack_Chop", "Melee_2H_Attack"] as Array[String],
	"skill_e": ["Melee_1H_Attack_Jump_Chop", "Melee_2H_Slam", "Melee_2H_Attack_Spin"] as Array[String],
}
const _ANIM_PROF_HARPOON: Dictionary = {
	"idle": ["Idle_B", "Melee_2H_Idle", "Idle_A"] as Array[String],
	"run": ["Running_B", "Running_A"] as Array[String],
	"run_speed": 1.30,
	"charge": ["Melee_Blocking", "Melee_Block", "Block"] as Array[String],
	"combo1": ["Melee_2H_Attack_Stab", "Melee_1H_Attack_Stab", "Melee_1H_Stab"] as Array[String],
	"combo2": ["Melee_2H_Attack_Slice", "Melee_2H_Attack", "Melee_1H_Slash"] as Array[String],
	"combo3": ["Melee_2H_Attack_Chop", "Melee_2H_Slam"] as Array[String],
	"skill_q": ["Throw", "Melee_2H_Attack_Stab", "Melee_1H_Stab"] as Array[String],
	"skill_e": ["Melee_2H_Attack_Chop", "Melee_1H_Attack_Jump_Chop", "Melee_2H_Slam"] as Array[String],
}
const _ANIM_PROF_RIFLE: Dictionary = {
	"idle": ["Ranged_2H_Aiming", "Idle_B", "Idle_A"] as Array[String],
	"run": ["Running_HoldingRifle", "Running_A"] as Array[String],
	"run_speed": 1.26,
	"charge": ["Ranged_2H_Aiming", "2H_Ranged_Aiming"] as Array[String],
	"combo1": ["Ranged_2H_Shoot", "Ranged_1H_Shoot"] as Array[String],
	"combo2": ["Ranged_2H_Shoot", "Ranged_1H_Shoot"] as Array[String],
	"combo3": ["Ranged_2H_Shooting", "Ranged_2H_Shoot"] as Array[String],
	"skill_q": ["Ranged_2H_Shoot", "2H_Ranged_Shoot"] as Array[String],
	"skill_e": ["Ranged_2H_Shooting", "Ranged_2H_Shoot"] as Array[String],
}
const _ANIM_PROF_STAFF: Dictionary = {
	"idle": ["Idle_B", "Idle_A", "Idle"] as Array[String],
	"run": ["Running_A", "Walking_C", "Running_HoldingBow"] as Array[String],
	"run_speed": 1.44,
	"charge": ["Ranged_Magic_Spellcasting_Long", "Spellcast_Raise"] as Array[String],
	"combo1": ["Ranged_Magic_Shoot", "Spellcast_Shoot"] as Array[String],
	"combo2": ["Ranged_Magic_Shoot", "Spellcast_Shoot"] as Array[String],
	"combo3": ["Ranged_Magic_Summon", "Ranged_Magic_Shoot"] as Array[String],
	"skill_q": ["Ranged_Magic_Shoot", "Spellcast_Shoot"] as Array[String],
	"skill_e": ["Ranged_Magic_Summon", "Spellcast_Long"] as Array[String],
}
const _ANIM_PROF_CUTLASS: Dictionary = {
	"idle": ["Idle_A", "Idle_B", "Idle"] as Array[String],
	"run": ["Running_A", "Running_B", "Walking_A"] as Array[String],
	"run_speed": 1.32,
	"charge": ["Melee_Blocking", "Melee_Block", "Block"] as Array[String],
	"combo1": ["Melee_1H_Attack_Slice_Diagonal", "Melee_1H_Slash", "Melee_Dualwield_Slash"] as Array[String],
	"combo2": ["Melee_1H_Attack_Slice_Horizontal", "Melee_2H_Attack", "Melee_1H_Stab"] as Array[String],
	"combo3": ["Melee_1H_Attack_Chop", "Melee_2H_Slam", "Melee_Dualwield_SlashCombo"] as Array[String],
	"skill_q": ["Melee_1H_Attack_Slice_Horizontal", "Melee_2H_Attack_Slice", "Melee_1H_Slash"] as Array[String],
	"skill_e": ["Melee_1H_Attack_Slice_Horizontal", "Melee_2H_Attack_Slice", "Melee_2H_Attack_Spin"] as Array[String],
}


static func get_weapon_or_mech_anim_profile(wid: String, in_mech: bool, mech_id: String) -> Dictionary:
	## Zero-allocation const lookup (eliminates ~10,000 Array/Dictionary heap allocations/sec in 20v20!).
	if in_mech:
		var eff_mid: String = str(MechReg.get_mech(mech_id).get("id", "blade_bot"))
		match eff_mid:
			"blade_bot": return _ANIM_PROF_MECH_BLADE_BOT
			"clanker": return _ANIM_PROF_MECH_CLANKER
			"shotgun_bot": return _ANIM_PROF_MECH_SHOTGUN
			"arcane_orb": return _ANIM_PROF_MECH_ARCANE
			_: return _ANIM_PROF_MECH_PLASMA
	match wid:
		"brass_hammer": return _ANIM_PROF_HAMMER
		"harpoon": return _ANIM_PROF_HARPOON
		"steam_rifle": return _ANIM_PROF_RIFLE
		"tide_staff": return _ANIM_PROF_STAFF
		_: return _ANIM_PROF_CUTLASS


static func _animate_native_cc0_monster_rig(pack: Dictionary, ap: AnimationPlayer, st: Dictionary) -> void:
	## Drives native CC0 Quaternius monster skeletons (Blob/Big/Flying/Animals) with their built-in clips + hit squash-pop!
	var alive: bool = bool(st.get("alive", true))
	var stun_t: float = float(st.get("stun_t", 0.0))
	var hurt_t: float = float(st.get("hurt_t", 0.0))
	var atk_t: float = float(st.get("atk_t", 0.0))
	var is_moving: bool = bool(st.get("is_moving", false))
	var slow_t: float = float(st.get("slow_t", 0.0))
	var hitstop_t: float = float(st.get("hitstop_t", 0.0))
	var hit_flash_t: float = float(st.get("hit_flash_t", 0.0))
	var broken_t: float = float(st.get("broken_t", 0.0))
	var poison_t: float = float(st.get("poison_t", 0.0))

	var candidates: Array[String] = ["Flying_Idle", "Flying", "Idle", "Idle_2"]
	var speed_sc: float = 1.0
	var blend: float = 0.09
	if not alive:
		candidates = ["Death", "HitReact", "HitRecieve"]
		speed_sc = 1.15; blend = 0.05
	elif stun_t > 0.02 or hurt_t > 0.02:
		candidates = ["HitReact", "HitRecieve", "Idle_HitReact1", "Idle"]
		speed_sc = 1.35 if hurt_t > 0.02 else 0.75; blend = 0.04
	elif atk_t > 0.01:
		candidates = ["Attack_Headbutt", "Headbutt", "Bite_Front", "Punch", "Weapon", "Attack_Kick", "Jump"]
		speed_sc = 1.45; blend = 0.04
	elif is_moving:
		candidates = ["Fast_Flying", "Flying", "Gallop", "Run", "Walk"]
		speed_sc = 1.12 * (0.48 if slow_t > 0.02 else 1.0); blend = 0.08
	else:
		candidates = ["Flying_Idle", "Flying", "Idle", "Idle_2"]
		speed_sc = 0.92 * (0.50 if slow_t > 0.02 else 1.0); blend = 0.12

	var target_clip: String = AnimBank.pick_clip(ap, candidates, "Idle")
	if not target_clip.is_empty():
		var prev_clip: String = str(pack.get("last_clip", ""))
		if target_clip != prev_clip or (not ap.is_playing() and alive):
			ap.speed_scale = 0.0 if (hitstop_t > 0.004) else speed_sc
			ap.play(target_clip, blend, 1.0)
			pack["last_clip"] = target_clip
		else:
			ap.speed_scale = 0.0 if (hitstop_t > 0.004) else speed_sc

	var mp: Node3D = pack.get("model_pivot", null) as Node3D
	if mp != null:
		var bs: float = float(pack.get("base_scale", 0.92))
		if hit_flash_t > 0.005:
			var hfk: float = clampf(hit_flash_t / 0.16, 0.0, 1.0)
			mp.scale = Vector3(bs * (1.0 + 0.15 * hfk), bs * (1.0 - 0.12 * hfk), bs * (1.0 + 0.15 * hfk))
		else:
			mp.scale = Vector3(bs, bs, bs)
		mp.position = Vector3.ZERO
		mp.rotation = Vector3.ZERO

	var want_sm: String = "hit_flash" if hit_flash_t > 0.01 else ("broken" if broken_t > 0.02 else ("stun" if stun_t > 0.02 else ("slow" if slow_t > 0.02 else ("poison" if poison_t > 0.02 else "none"))))
	_sync_status_tint(pack, want_sm)


static func set_rig_active(pack: Dictionary, active: bool) -> void:
	## Halts AnimationPlayer + SkeletonModifier3D bone-skinning on hidden/offscreen rigs (0.00ms CPU when culled!)
	if pack.is_empty():
		return
	var prev_st: Variant = pack.get("_rig_active_state", null)
	if prev_st != null and bool(prev_st) == active:
		return
	pack["_rig_active_state"] = active
	var ap: AnimationPlayer = pack.get("anim_player", null) as AnimationPlayer
	if ap != null and is_instance_valid(ap):
		ap.active = active
		ap.process_mode = Node.PROCESS_MODE_INHERIT if active else Node.PROCESS_MODE_DISABLED
	var hmod: Object = pack.get("head_mod", null)
	if hmod != null and is_instance_valid(hmod) and hmod is SkeletonModifier3D:
		(hmod as SkeletonModifier3D).active = active


static func animate_unit_rig(pack: Dictionary, time_acc: float, st: Dictionary) -> void:
	var ap: AnimationPlayer = pack.get("anim_player", null) as AnimationPlayer
	if ap == null:
		return
	if bool(pack.get("is_native_cc0", false)):
		_animate_native_cc0_monster_rig(pack, ap, st)
		return
	var forced_clip: String = str(st.get("forced_clip", ""))
	var candidates: Array[String] = ["Idle_A", "Idle"]
	var speed_sc: float = 1.0
	var blend: float = 0.09

	var wid: String = str(st.get("weapon_id", "cutlass"))
	var in_mech: bool = bool(st.get("in_mech", false))
	var mech_id: String = str(st.get("mech_id", "blade_bot"))
	var alive: bool = bool(st.get("alive", true))
	var dash_t: float = float(st.get("dash_t", 0.0))
	var stun_t: float = float(st.get("stun_t", 0.0))
	var slow_t: float = float(st.get("slow_t", 0.0))
	var poison_t: float = float(st.get("poison_t", 0.0))
	var hurt_t: float = float(st.get("hurt_t", 0.0))
	var skill_t: float = float(st.get("skill_t", 0.0))
	var skill_dur: float = maxf(0.10, float(st.get("skill_dur", 0.42)))
	var skill_slot: int = int(st.get("skill_slot", 0))
	var skill_id: String = str(st.get("skill_id", ""))
	var ww_t: float = float(st.get("whirlwind_t", 0.0))
	var ww_dur: float = maxf(0.15, float(st.get("whirlwind_dur", 0.85)))
	var boot_t: float = float(st.get("boot_anim_t", 0.0))
	var boot_kind: String = str(st.get("boot_anim_kind", ""))
	var chest_t: float = float(st.get("chest_anim_t", 0.0))
	var chest_id: String = str(st.get("chest_id", ""))
	var chest_anim_id: String = str(st.get("chest_anim_id", chest_id))
	var heal_t: float = float(st.get("heal_anim_t", 0.0))
	var atk_t: float = float(st.get("atk_t", 0.0))
	var atk_dur: float = maxf(0.12, float(st.get("atk_dur", 0.40)))
	var atk_step: int = int(st.get("atk_step", 1))
	var combo_step: int = int(st.get("combo_step", 0))
	var charge_r: float = float(st.get("charge_ratio", 0.0))
	var is_moving: bool = bool(st.get("is_moving", false))
	var is_sitting: bool = bool(st.get("is_sitting", false))
	var speed_boost: bool = bool(st.get("speed_boost", false))
	var mech_tr_t: float = float(st.get("mech_transform_t", 0.0))
	var aspd_m: float = clampf(float(st.get("aspd_mult", 1.0)), 0.75, 1.55)
	var prof: Dictionary = get_weapon_or_mech_anim_profile(wid, in_mech, mech_id)
	var sk_prog: float = clampf(1.0 - skill_t / skill_dur, 0.0, 1.0) if skill_t > 0.001 else 0.0
	var charge_scrub: bool = false
	var charge_windup_t: float = 0.26

	if not forced_clip.is_empty():
		candidates = [forced_clip, "Cheering", "Idle_A"]
		speed_sc = 1.0
	elif not alive:
		candidates = ["Death_A", "Skeletons_Death", "Death_B"]
		speed_sc = 1.20; blend = 0.05
	elif is_sitting and not in_mech:
		candidates = ["Sit_Chair_Idle", "Sit_Floor_Idle", "Idle_A", "Idle"]
		speed_sc = 0.85; blend = 0.14
	elif mech_tr_t > 0.01:
		# Dramatic 0.75s Mech Transformation Emote!
		if mech_tr_t > MechReg.MECH_TRANSFORM_SWAP_AT:
			# Phase 1 (0.00-0.35s): Hero channels energy & raises weapon!
			candidates = ["Cheering", "Ranged_Magic_Summon", "Idle_B"]
			speed_sc = 1.65; blend = 0.04
		else:
			# Phase 2 (0.35-0.75s): Mech awakens / Clanker flexes!
			candidates = ["Flexing", "Skeletons_Awaken_Standing", "Cheering", "Idle_B"]
			speed_sc = 1.85; blend = 0.03
	elif ww_t > 0.01:
		# Cutlass / Blade Bot E: Mobile 3-Rotation Whirlwind (exact 360 x 3 synced to 3 hits!)
		candidates = prof["skill_e"] as Array[String]
		speed_sc = 1.45; blend = 0.03
	elif dash_t > 0.02:
		candidates = ["Dodge_Forward", "Jump_Start", "Running_B"]
		speed_sc = 2.10; blend = 0.03
	elif boot_t > 0.01 and not is_moving:
		# Non-Dash Boots (Medic Stride & Iron Anchor): heroic Skyward Weapon Raise (`Cheering` thrusts arms high overhead!)
		candidates = ["Cheering", "Ranged_Magic_Raise", "Ranged_Magic_Summon"]
		speed_sc = 1.45; blend = 0.03
	elif stun_t > 0.02:
		candidates = ["Hit_A", "Hit_B"]
		speed_sc = 0.85; blend = 0.04
	elif hurt_t > 0.02:
		if int(time_acc * 10.0) % 2 == 0:
			candidates = ["Hit_A", "Hit_B"]
		else:
			candidates = ["Hit_B", "Hit_A"]
		speed_sc = 1.70; blend = 0.03
	elif skill_t > 0.001 and not (is_moving and skill_t > 0.55 and not (skill_id in ["hammer_e", "mech_quake_e", "harpoon_e", "ranger_wing_e", "staff_e", "orb_emp_e", "rifle_e", "plasma_cannon_e"])):
		# Class-Synced Skill Timing & Two-Phase Detonation Poses!
		if skill_id in ["harpoon_e", "ranger_wing_e"] and sk_prog < 0.56:
			# Harpoon E Phase 1: Raise scythe high charging tomb seal before slamming RIGHT on detonation!
			candidates = ["Ranged_Magic_Raise", "Melee_2H_Idle", "Melee_Blocking"]
			speed_sc = 1.15; blend = 0.04
		elif skill_id in ["rifle_e", "plasma_cannon_e"]:
			# Rifle E / Mech E Lobbed Grenade: snappy overhead throw clip!
			candidates = ["Throw", "Melee_1H_Attack_Chop", "Ranged_1H_Shoot", "Ranged_2H_Shoot"]
			speed_sc = 1.65; blend = 0.04
		elif skill_id in ["hammer_w", "mech_minigun_q"]:
			candidates = prof["skill_q"] as Array[String]
			speed_sc = 1.38; blend = 0.04
		elif skill_id in ["hammer_e", "mech_quake_e"]:
			candidates = prof["skill_e"] as Array[String]
			speed_sc = 1.25; blend = 0.03
		elif skill_id in ["staff_e", "orb_emp_e"]:
			candidates = prof["skill_e"] as Array[String]
			speed_sc = 1.10; blend = 0.04
		else:
			candidates = (prof["skill_e"] if skill_slot == 1 else prof["skill_q"]) as Array[String]
			speed_sc = 1.65 * clampf(aspd_m, 1.0, 1.25); blend = 0.04
	elif (chest_t > 0.01 or heal_t > 0.01) and not is_moving:
		# All Non-Attack Buff / Armor / Heal Potion Skills: Heroic Skyward Weapon Raise (`Cheering` thrusts weapon arm straight up!)
		candidates = ["Cheering", "Ranged_Magic_Raise", "Ranged_Magic_Summon"]
		speed_sc = 1.45; blend = 0.03
	elif atk_t > 0.001 and not (is_moving and atk_t > 0.58):
		var ckey: String = "combo1" if atk_step == 1 else ("combo2" if atk_step == 2 else "combo3")
		candidates = prof[ckey] as Array[String]
		speed_sc = 1.85 * aspd_m; blend = 0.04
	elif charge_r > 0.01:
		if in_mech and is_moving:
			candidates = prof["run"] as Array[String]
			speed_sc = 0.90
		elif is_moving:
			candidates = ["Walking_A", "Walking_C"]
			speed_sc = 0.90
		else:
			# Progressive Weapon Wind-Up: scrub the opening wind-up frames of the real weapon swing/raise clip by `charge_r` (0% -> 100%)!
			charge_scrub = true
			var w_key_c: String = mech_id if in_mech else wid
			if w_key_c in ["brass_hammer", "clanker"]:
				candidates = ["Melee_2H_Attack_Chop", "Melee_2H_Slam", "Melee_1H_Attack_Chop"]
				charge_windup_t = 0.30
			elif w_key_c in ["steam_rifle", "plasma_trooper"]:
				candidates = ["Ranged_2H_Aiming", "Ranged_2H_Shoot", "Ranged_1H_Aiming"]
				charge_windup_t = 0.14
			elif w_key_c in ["tide_staff", "arcane_orb"]:
				candidates = ["Ranged_Magic_Raise", "Ranged_Magic_Spellcasting", "Ranged_Magic_Shoot"]
				charge_windup_t = 0.34
			else:
				# Cutlass / Blade Bot & Harpoon / Scythe Bot: progressive shoulder draw-back!
				candidates = ["Melee_2H_Attack_Slice", "Melee_1H_Attack_Slice_Horizontal", "Melee_2H_Attack_Chop"]
				charge_windup_t = 0.25
			speed_sc = 0.0
	elif is_moving:
		candidates = prof["run"] as Array[String]
		var is_fem_run: bool = str(pack.get("arch", "")) in ["ninja", "cleric", "tiefling", "rogue", "mage"]
		speed_sc = float(prof["run_speed"]) * (1.08 if is_fem_run else 0.98)
		# Realistic Slow-Motion Trudge when Slowed (0.42x) / Brisk Foot Cadence when Speed-Boosted (1.38x, same walk pose!)
		if slow_t > 0.02:
			speed_sc *= 0.42
		elif speed_boost:
			speed_sc *= 1.38
	else:
		candidates = prof["idle"] as Array[String]
		if slow_t > 0.02:
			speed_sc *= 0.45

	var hitstop_t: float = float(st.get("hitstop_t", 0.0))
	var hit_recoil_t: float = float(st.get("hit_recoil_t", 0.0))
	var hit_flash_t: float = float(st.get("hit_flash_t", 0.0))
	var broken_t: float = float(st.get("broken_t", 0.0))
	var target_clip: String = AnimBank.pick_clip(ap, candidates, "Idle_A")
	if target_clip.is_empty():
		return
	var prev_clip: String = str(pack.get("last_clip", ""))
	if target_clip != prev_clip or (not ap.is_playing() and alive):
		var use_blend: float = blend
		if AnimBank._is_intentional_spin_clip(prev_clip) and not AnimBank._is_intentional_spin_clip(target_clip):
			use_blend = 0.0 # Instant 0.0 deg :root snap when leaving spin clips!
			var sk_g: Skeleton3D = pack.get("skeleton", null) as Skeleton3D
			if sk_g != null:
				var r_idx: int = sk_g.find_bone("root")
				if r_idx >= 0:
					sk_g.set_bone_pose_rotation(r_idx, Quaternion.IDENTITY)
					sk_g.set_bone_pose_position(r_idx, Vector3.ZERO)
		ap.speed_scale = 0.0 if (hitstop_t > 0.004) else speed_sc
		ap.play(target_clip, use_blend, 1.0)
		pack["last_clip"] = target_clip
	else:
		ap.speed_scale = 0.0 if (hitstop_t > 0.004) else speed_sc
	if charge_scrub and ap.has_animation(target_clip):
		var anim_res: Animation = ap.get_animation(target_clip)
		var max_seek: float = minf(anim_res.length * 0.44, charge_windup_t) if anim_res != null else charge_windup_t
		ap.seek(max_seek * clampf(charge_r, 0.0, 1.0), true)

	var mp: Node3D = pack.get("model_pivot", null) as Node3D
	if mp != null:
		var bs: float = float(pack.get("base_scale", 0.92))
		if mech_tr_t > 0.01:
			if mech_tr_t > MechReg.MECH_TRANSFORM_SWAP_AT:
				var p1: float = 1.0 - (mech_tr_t - MechReg.MECH_TRANSFORM_SWAP_AT) / maxf(0.05, MechReg.MECH_TRANSFORM_SEC - MechReg.MECH_TRANSFORM_SWAP_AT)
				var pulse_s: float = 1.0 + sin(p1 * PI * 3.0) * 0.06
				mp.scale = Vector3(bs * pulse_s, bs * (1.0 + p1 * 0.08), bs * pulse_s)
			else:
				# Impactful pop-in burst 0.72x -> 1.10x -> 1.00x when Mech appears!
				var p2: float = 1.0 - (mech_tr_t / maxf(0.05, MechReg.MECH_TRANSFORM_SWAP_AT))
				var pop_s: float = lerpf(0.72, 1.10, minf(1.0, p2 * 2.2)) if p2 < 0.45 else lerpf(1.10, 1.00, (p2 - 0.45) / 0.55)
				mp.scale = Vector3(bs * pop_s, bs * pop_s, bs * pop_s)
		elif charge_r > 0.01:
			mp.scale = Vector3(bs * (1.0 + charge_r * 0.06), bs * (1.0 - charge_r * 0.08), bs * (1.0 + charge_r * 0.06))
		elif chest_t > 0.01:
			var cp: float = sin(clampf(chest_t / 0.30, 0.0, 1.0) * PI) * 0.06
			mp.scale = Vector3(bs * (1.0 + cp), bs * (1.0 + cp), bs * (1.0 + cp))
		elif boot_t > 0.01 and boot_kind == "iron_anchor":
			mp.scale = Vector3(bs * 1.07, bs * 0.92, bs * 1.07)
		elif hit_flash_t > 0.005:
			# Universal Physical Hit-Reaction Squash-Pop on EVERY 3D Player & Bot taking damage!
			var hfk: float = clampf(hit_flash_t / 0.16, 0.0, 1.0)
			mp.scale = Vector3(bs * (1.0 + 0.13 * hfk), bs * (1.0 - 0.11 * hfk), bs * (1.0 + 0.13 * hfk))
		else:
			mp.scale = Vector3(bs, bs, bs)
		mp.position = Vector3.ZERO
		mp.rotation = Vector3.ZERO
		# Signature Expressive 3-Phase Anime 3D Skill Body-Motion + Weapon Impact Pop (Synced 1:1 to Human & Mech!)
		var wep_pop: float = 1.0
		var wep_rot_off := Vector3.ZERO
		var wep_pos_off := Vector3.ZERO
		var wep_hide: bool = false
		if alive and mech_tr_t <= 0.01:
			if ww_t > 0.01:
				# Cutlass / Blade Bot E: Aggressive low 18-deg lean + 3 Full 360-deg Rotations + 1.38x Blade Pop!
				var ww_p: float = clampf(1.0 - ww_t / ww_dur, 0.0, 1.0)
				mp.rotation.y = ww_p * TAU * 3.0
				mp.rotation.x = deg_to_rad(18.0)
				wep_pop = 1.38
			elif dash_t > 0.01:
				# High-Impact Anime Lunge Dash: deep forward dive (+34 deg) + airborne leap (+0.32m) + aerodynamic thrust stretch -> crisp braking squat!
				var dash_u: float = clampf(1.0 - dash_t / 0.34, 0.0, 1.0)
				var is_rf_d: bool = (wid == "steam_rifle" or (in_mech and mech_id == "plasma_trooper"))
				if dash_u < 0.72:
					var l_u: float = dash_u / 0.72
					mp.rotation.x = deg_to_rad(lerpf(36.0, 26.0, l_u))
					mp.position.y = sin(l_u * PI) * 0.32
					mp.scale = Vector3(bs * 0.88, bs * 0.90, bs * 1.26)
					wep_rot_off = Vector3(0.0, 0.0, -24.0) if is_rf_d else Vector3(30.0, 0.0, 0.0)
				else:
					var b_u: float = clampf((dash_u - 0.72) / 0.28, 0.0, 1.0)
					var sq_d: float = 1.0 - b_u
					mp.scale = Vector3(bs * (1.0 + 0.08 * sq_d), bs * (1.0 - 0.14 * sq_d), bs * (1.0 + 0.08 * sq_d))
					mp.rotation.x = deg_to_rad(10.0 * sq_d)
			elif skill_t > 0.001:
				if skill_id in ["cutlass_q", "clanker_slash_q"]:
					# Cutlass Q: Deep shoulder coil (-36 deg) -> explosive crescent slash twist (+46 deg) + 1.42x Blade Pop!
					if sk_prog < 0.34:
						var u_c: float = sk_prog / 0.34
						mp.rotation.y = deg_to_rad(-36.0 * u_c)
						mp.rotation.x = deg_to_rad(12.0 * u_c)
					else:
						var u_s: float = clampf((sk_prog - 0.34) / 0.66, 0.0, 1.0)
						mp.rotation.y = deg_to_rad(lerpf(-36.0, 46.0, minf(1.0, u_s * 2.1))) * (1.0 - maxf(0.0, (u_s - 0.55) / 0.45))
						mp.rotation.x = deg_to_rad(16.0 * (1.0 - u_s))
						wep_pop = lerpf(1.42, 1.0, u_s)
				elif skill_id in ["hammer_w", "mech_minigun_q"]:
					# Hammer Q: Tall overhead windup (+0.24m, -20 deg) -> crushing slam (+26 deg + squash + 1.46x Pop!)
					if sk_prog < 0.36:
						var u_hw: float = sk_prog / 0.36
						mp.position.y = u_hw * 0.24
						mp.rotation.x = deg_to_rad(-20.0 * u_hw)
						mp.scale = Vector3(bs * (1.0 - 0.04 * u_hw), bs * (1.0 + 0.08 * u_hw), bs * (1.0 - 0.04 * u_hw))
					else:
						var u_hs: float = clampf((sk_prog - 0.36) / 0.64, 0.0, 1.0)
						var sq_h: float = maxf(0.0, 1.0 - u_hs * 2.2)
						mp.rotation.x = deg_to_rad(26.0 * (1.0 - u_hs))
						mp.scale = Vector3(bs * (1.0 + 0.12 * sq_h), bs * (1.0 - 0.14 * sq_h), bs * (1.0 + 0.12 * sq_h))
						wep_pop = lerpf(1.46, 1.0, u_hs)
				elif skill_id in ["hammer_e", "mech_quake_e"]:
					# Hammer E: Soaring +0.92m Heroic Leap -> Earth-Shattering Impact Squash -> Twin-Wave Tremor!
					if sk_prog < 0.38:
						var leap_u: float = sin((sk_prog / 0.38) * PI)
						mp.position.y = leap_u * 0.92
						mp.rotation.x = deg_to_rad(-22.0 * leap_u)
						wep_pop = 1.0 + 0.30 * leap_u
					else:
						var slam_u: float = clampf((sk_prog - 0.38) / 0.62, 0.0, 1.0)
						var sq_e: float = maxf(0.0, 1.0 - slam_u * 2.0)
						mp.rotation.x = deg_to_rad(24.0 * (1.0 - slam_u))
						mp.scale = Vector3(bs * (1.0 + 0.16 * sq_e), bs * (1.0 - 0.18 * sq_e), bs * (1.0 + 0.16 * sq_e))
						mp.position.x = sin(time_acc * 54.0) * 0.045 * (1.0 - slam_u)
						wep_pop = lerpf(1.48, 1.0, slam_u)
				elif skill_id in ["harpoon_w", "ranger_pull_q"]:
					# Harpoon Q / Scythe Bot Q: Deep back-coil (-44 deg) -> explosive forward whip-throw (weapon launched on chain!) -> hard lean-back YANK!
					if sk_prog < 0.24:
						var u_w: float = sk_prog / 0.24
						mp.rotation.y = deg_to_rad(-44.0 * u_w)
						mp.rotation.x = deg_to_rad(8.0 * u_w)
						wep_rot_off = Vector3(-28.0 * u_w, 0.0, -20.0 * u_w)
					elif sk_prog < 0.68:
						var u_ht: float = (sk_prog - 0.24) / 0.44
						mp.rotation.y = deg_to_rad(lerpf(-44.0, 48.0, minf(1.0, u_ht * 1.9)))
						mp.rotation.x = deg_to_rad(14.0 * sin(u_ht * PI))
						# Scythe is visibly hurled out on the soul chain during flight!
						wep_hide = (u_ht >= 0.14)
					else:
						var u_hp: float = (sk_prog - 0.68) / 0.32
						mp.rotation.x = deg_to_rad(-22.0 * (1.0 - u_hp))
						mp.rotation.y = deg_to_rad(lerpf(48.0, -18.0, minf(1.0, u_hp * 1.8)) * (1.0 - u_hp))
						wep_pop = lerpf(1.34, 1.0, u_hp)
				elif skill_id in ["harpoon_e", "ranger_wing_e"]:
					# Harpoon E: Floating scythe raise (+0.34m, 1.36x charge glow) -> razor plunge slam right on seal detonation!
					if sk_prog < 0.56:
						var raise_u: float = sk_prog / 0.56
						mp.position.y = raise_u * 0.34
						mp.rotation.x = deg_to_rad(-18.0 * raise_u)
						wep_pop = 1.0 + 0.36 * raise_u
					else:
						var slam_h: float = clampf((sk_prog - 0.56) / 0.44, 0.0, 1.0)
						var sq_hp: float = maxf(0.0, 1.0 - slam_h * 2.2)
						mp.rotation.x = deg_to_rad(24.0 * (1.0 - slam_h))
						mp.scale = Vector3(bs * (1.0 + 0.11 * sq_hp), bs * (1.0 - 0.13 * sq_hp), bs * (1.0 + 0.11 * sq_hp))
						wep_pop = lerpf(1.44, 1.0, slam_h)
				elif skill_id in ["rifle_w", "plasma_fan_q"]:
					# Silver Railshot / Plasma Railgun: Crisp sniper brace -> sharp straight-back railgun recoil kick!
					var kick_u: float = clampf(1.0 - sk_prog * 1.45, 0.0, 1.0)
					mp.position.z = -0.16 * kick_u
					mp.position.y = 0.05 * sin(minf(1.0, sk_prog * 2.2) * PI)
					mp.rotation.x = deg_to_rad(-16.0 * kick_u)
					mp.scale = Vector3(bs * (1.0 + 0.05 * kick_u), bs * (1.0 - 0.06 * kick_u), bs * (1.0 + 0.05 * kick_u))
					wep_pos_off = Vector3(0.0, 0.02 * kick_u, -0.10 * kick_u)
					wep_pop = lerpf(1.24, 1.0, sk_prog)
				elif skill_id in ["rifle_e", "plasma_cannon_e"]:
					# Rifle E (Shift): Overhead Rune Grenade / Plasma Bomb Throw — back-coil -> explosive overhead whip-throw -> balanced follow-through!
					if sk_prog < 0.28:
						var w_g: float = sk_prog / 0.28
						mp.rotation.y = deg_to_rad(-38.0 * w_g)
						mp.rotation.x = deg_to_rad(-14.0 * w_g)
						mp.scale = Vector3(bs * (1.0 + 0.04 * w_g), bs * (1.0 - 0.06 * w_g), bs * (1.0 + 0.04 * w_g))
					elif sk_prog < 0.64:
						var t_g: float = (sk_prog - 0.28) / 0.36
						mp.rotation.y = deg_to_rad(lerpf(-38.0, 42.0, minf(1.0, t_g * 1.45)))
						mp.rotation.x = deg_to_rad(lerpf(-14.0, 20.0, minf(1.0, t_g * 1.35)))
						mp.position.y = sin(t_g * PI) * 0.12
					else:
						var r_g: float = clampf((sk_prog - 0.64) / 0.36, 0.0, 1.0)
						mp.rotation.y = deg_to_rad(42.0 * (1.0 - r_g))
						mp.rotation.x = deg_to_rad(20.0 * (1.0 - r_g))
				elif skill_id in ["staff_w", "orb_vortex_q"]:
					# Staff Q: Graceful anime half-twirl (180 deg) pointing staff into the vortex!
					var tw_u: float = minf(1.0, sk_prog * 1.55)
					mp.rotation.y = sin(tw_u * PI) * PI * 0.85
					mp.position.y = sin(sk_prog * PI) * 0.12
					wep_pop = 1.0 + 0.28 * sin(sk_prog * PI)
				elif skill_id in ["staff_e", "orb_emp_e"]:
					# Staff E: Soaring levitation (+0.42m) + 2 distinct downward cast snaps synced to Bolt 1 & Bolt 2!
					mp.position.y = 0.42 * sin(sk_prog * PI)
					var bolt_snap: float = sin(sk_prog * PI * 2.0)
					mp.rotation.x = deg_to_rad(-14.0 + 16.0 * maxf(0.0, -bolt_snap))
					wep_pop = 1.24 + 0.18 * absf(bolt_snap)
			elif atk_t > 0.001:
				# Crisp 3-Hit Anime Combo Choreography (Coil -> Fast Snap -> Clean Follow-Through, easy on the eyes!)
				var a_prog: float = clampf(1.0 - atk_t / atk_dur, 0.0, 1.0)
				var is_rf_na: bool = (wid == "steam_rifle" or (in_mech and mech_id == "plasma_trooper"))
				var is_st_na: bool = (wid == "tide_staff" or (in_mech and mech_id == "arcane_orb"))
				if is_rf_na:
					if atk_step == 3:
						# Sniper 3rd-Hit Overcharge Finisher: crisp hop-shot recoil!
						mp.position.y = sin(a_prog * PI) * 0.24
						mp.position.z = -0.12 * (1.0 - a_prog)
						mp.rotation.x = deg_to_rad(-20.0 * (1.0 - a_prog))
						wep_pop = lerpf(1.26, 1.0, a_prog)
					else:
						var rk_n: float = clampf(1.0 - a_prog * 1.6, 0.0, 1.0)
						mp.position.z = -0.08 * rk_n
						mp.rotation.x = deg_to_rad(-9.0 * rk_n)
						wep_pop = lerpf(1.12, 1.0, a_prog)
				elif is_st_na:
					# Staff 3-Hit Cast Flourish (graceful alternating wrist-twirl -> 3rd-hit arcane lift!)
					var st_dir: float = -1.0 if (atk_step == 2) else 1.0
					var st_sw: float = sin(minf(1.0, a_prog * 1.45) * PI)
					mp.rotation.y = deg_to_rad(22.0 * st_dir * st_sw)
					mp.rotation.x = deg_to_rad((-12.0 if atk_step == 3 else 6.0) * st_sw)
					if atk_step == 3:
						mp.position.y = st_sw * 0.12
						wep_pop = lerpf(1.24, 1.0, a_prog)
					else:
						wep_pop = lerpf(1.12, 1.0, a_prog)
				else:
					# Melee 3-Hit Combo (Cutlass / Hammer / Harpoon Scythe): distinct coil -> snap -> follow-through!
					var wind_end: float = 0.26 if wid == "brass_hammer" else 0.20
					if atk_step == 3:
						if a_prog < wind_end:
							var wu3: float = a_prog / wind_end
							mp.position.y = wu3 * (0.28 if wid == "brass_hammer" else 0.16)
							mp.rotation.x = deg_to_rad((-20.0 if wid == "brass_hammer" else -12.0) * wu3)
							mp.rotation.y = deg_to_rad(-34.0 * wu3)
							wep_pop = 1.0 + 0.24 * wu3
						else:
							var su3: float = clampf((a_prog - wind_end) / (1.0 - wind_end), 0.0, 1.0)
							var snap3: float = minf(1.0, su3 * 2.4)
							var decay3: float = 1.0 - maxf(0.0, (su3 - 0.45) / 0.55)
							var sq3: float = maxf(0.0, 1.0 - su3 * 2.2)
							if wid == "brass_hammer":
								mp.position.y = maxf(0.0, (1.0 - snap3) * 0.28)
								mp.rotation.x = deg_to_rad(22.0 * decay3)
								mp.scale = Vector3(bs * (1.0 + 0.11 * sq3), bs * (1.0 - 0.12 * sq3), bs * (1.0 + 0.11 * sq3))
								wep_pop = lerpf(1.36, 1.0, su3)
							elif wid == "harpoon":
								mp.rotation.y = deg_to_rad(lerpf(-40.0, 50.0, snap3) * decay3)
								mp.rotation.x = deg_to_rad(14.0 * decay3)
								mp.position.z = 0.10 * sin(su3 * PI)
								wep_pop = lerpf(1.32, 1.0, su3)
							else:
								mp.position.y = sin(su3 * PI) * 0.14
								mp.rotation.y = deg_to_rad(lerpf(-34.0, 42.0, snap3) * decay3)
								mp.rotation.x = deg_to_rad(15.0 * decay3)
								mp.position.z = 0.12 * sin(su3 * PI)
								wep_pop = lerpf(1.34, 1.0, su3)
					else:
						# Hit 1 (Right->Left diagonal) & Hit 2 (Reverse Backhand Left->Right)!
						var sgn_c: float = 1.0 if atk_step == 1 else -1.0
						if a_prog < wind_end:
							var wu: float = a_prog / wind_end
							mp.rotation.y = deg_to_rad(-24.0 * sgn_c * wu)
							mp.rotation.x = deg_to_rad(-6.0 * wu)
							wep_pop = 1.0 + 0.10 * wu
						else:
							var su: float = clampf((a_prog - wind_end) / (1.0 - wind_end), 0.0, 1.0)
							var snap_c: float = minf(1.0, su * 2.5)
							var dec_c: float = 1.0 - maxf(0.0, (su - 0.45) / 0.55)
							mp.rotation.y = deg_to_rad(lerpf(-24.0, 30.0, snap_c) * sgn_c * dec_c)
							mp.rotation.x = deg_to_rad(11.0 * dec_c)
							mp.position.z = 0.08 * sin(su * PI)
							wep_pop = lerpf(1.20 if atk_step == 2 else 1.18, 1.0, su)
			elif charge_r > 0.01:
				# Progressive Hold-to-Charge Weapon Wind-Up (0% -> 100%) + subtle Stage-2 power tremor!
				var cr_e: float = clampf(charge_r, 0.0, 1.0)
				var s2_tr: float = sin(time_acc * 48.0) * 0.022 if cr_e >= 0.88 else 0.0
				var w_key_p: String = mech_id if in_mech else wid
				if w_key_p in ["brass_hammer", "clanker"]:
					mp.rotation.x = deg_to_rad(-18.0 * cr_e)
					mp.rotation.y = deg_to_rad(-22.0 * cr_e)
					mp.position.x = s2_tr
					wep_rot_off = Vector3(-42.0 * cr_e, 0.0, 0.0)
					wep_pos_off = Vector3(0.0, 0.12 * cr_e, -0.06 * cr_e)
					wep_pop = 1.0 + 0.20 * cr_e
				elif w_key_p in ["steam_rifle", "plasma_trooper"]:
					mp.rotation.x = deg_to_rad(9.0 * cr_e)
					mp.position.y = -0.05 * cr_e
					mp.position.x = s2_tr * 0.6
					wep_pos_off = Vector3(0.0, 0.02 * cr_e, -0.05 * cr_e)
					wep_pop = 1.0 + 0.10 * cr_e
				elif w_key_p in ["tide_staff", "arcane_orb"]:
					mp.position.y = 0.16 * cr_e + sin(time_acc * 5.0) * 0.025 * cr_e
					mp.rotation.x = deg_to_rad(-11.0 * cr_e)
					mp.position.x = s2_tr * 0.6
					wep_rot_off = Vector3(-22.0 * cr_e, 0.0, 0.0)
					wep_pop = 1.0 + 0.16 * cr_e
				elif w_key_p in ["harpoon", "shotgun_bot"]:
					mp.rotation.y = deg_to_rad(-44.0 * cr_e)
					mp.rotation.x = deg_to_rad(10.0 * cr_e)
					mp.position.x = s2_tr
					wep_rot_off = Vector3(-34.0 * cr_e, 0.0, -24.0 * cr_e)
					wep_pop = 1.0 + 0.16 * cr_e
				else:
					# Cutlass / Blade Bot: classic samurai/anime draw-back coil!
					mp.rotation.y = deg_to_rad(-38.0 * cr_e)
					mp.rotation.x = deg_to_rad(8.0 * cr_e)
					mp.position.x = s2_tr
					wep_rot_off = Vector3(-28.0 * cr_e, 0.0, -18.0 * cr_e)
					wep_pop = 1.0 + 0.16 * cr_e
			elif chest_t > 0.01 or boot_t > 0.01 or heal_t > 0.01:
				# ALL Non-Attack Skills (5 Armors, 2 Non-Dash Boots, Heal Potion): Heroic Skyward Weapon Raise (crisp hold at peak!)
				var r_prog: float = clampf(1.0 - chest_t / 0.55, 0.0, 1.0) if chest_t > 0.01 else (clampf(1.0 - boot_t / 0.36, 0.0, 1.0) if boot_t > 0.01 else clampf(1.0 - heal_t / 0.42, 0.0, 1.0))
				var r_env: float = clampf(r_prog / 0.22, 0.0, 1.0) if r_prog < 0.22 else (1.0 if r_prog < 0.72 else clampf(1.0 - (r_prog - 0.72) / 0.28, 0.0, 1.0))
				var is_rf_r: bool = (wid == "steam_rifle" or (in_mech and mech_id == "plasma_trooper"))
				mp.position.y = r_env * 0.14
				mp.rotation.x = deg_to_rad(-20.0 * r_env)
				wep_pos_off = Vector3(0.0, 0.42 * r_env, 0.0)
				wep_rot_off = Vector3(0.0, 0.0, 72.0 * r_env) if is_rf_r else Vector3(-68.0 * r_env, 0.0, 0.0)
				wep_pop = 1.0 + 0.26 * r_env
			# Pure Diegetic Status Body-Language (ZERO floating icons!)
			if stun_t > 0.02:
				# Visibly dazed / staggered dizzy sway!
				mp.rotation.z = sin(time_acc * 9.5) * deg_to_rad(13.5)
				mp.rotation.x = deg_to_rad(13.0) + cos(time_acc * 6.5) * deg_to_rad(4.0)
			elif poison_t > 0.02:
				# Sickly toxic hunch + periodic shivering spasms!
				var shiver_pulse: float = maxf(0.0, sin(time_acc * 3.8))
				mp.rotation.x = deg_to_rad(17.0) + sin(time_acc * 4.5) * deg_to_rad(4.0)
				mp.rotation.z = sin(time_acc * 32.0) * deg_to_rad(4.5) * shiver_pulse
				mp.position.x = sin(time_acc * 36.0) * 0.035 * shiver_pulse
			elif slow_t > 0.02 and is_moving and ww_t <= 0.01:
				# Heavy trudging forward lean as if wading through thick frost/mud!
				mp.rotation.x = deg_to_rad(11.0)
			# Visceral Hit-Recoil Pop + Micro-Tremor on Struck Units (ZERO dizzy camera shake!)
			if hit_recoil_t > 0.005:
				var ru: float = clampf(hit_recoil_t / 0.17, 0.0, 1.0)
				var sq_r: float = sin(ru * PI)
				mp.scale = Vector3(bs * (1.0 + 0.11 * sq_r), bs * (1.0 - 0.11 * sq_r), bs * (1.0 + 0.11 * sq_r))
				mp.rotation.x -= deg_to_rad(16.0 * ru)
				mp.position.z -= 0.16 * ru
				if hitstop_t > 0.004:
					mp.position.x += sin(time_acc * 92.0) * 0.065

		# Apply Weapon Impact Pop + Progressive Wind-Up Offset + Scythe Throw Visibility + Forge Sparkles + Combo3 Glint (cached refs -> 0 get_node_or_null/get_meta per frame!)
		if bool(st.get("weapon_thrown", false)) or is_sitting:
			wep_hide = true
		var wn_f: Node3D = pack.get("weapon_node", null) as Node3D
		if wn_f != null and is_instance_valid(wn_f):
			if not bool(pack.get("_wep_cache_ready", false)):
				pack["_wep_cache_ready"] = true
				pack["_wep_base_scale"] = float(wn_f.get_meta("base_scale", 1.05))
				pack["_wep_base_rot"] = wn_f.get_meta("base_rot_deg", wn_f.rotation_degrees) as Vector3
				pack["_wep_base_pos"] = wn_f.get_meta("base_pos", wn_f.position) as Vector3
				pack["_wep_sp_node"] = wn_f.get_node_or_null("ForgeSparkles")
				pack["_wep_c3_node"] = wn_f.get_node_or_null("Combo3Glint")
			var want_wvis: bool = not wep_hide
			if wn_f.visible != want_wvis:
				wn_f.visible = want_wvis
			var w_base: float = float(pack["_wep_base_scale"])
			var w_eff: float = w_base * wep_pop
			var w_sc_v := Vector3(w_eff, w_eff, w_eff)
			if wn_f.scale != w_sc_v:
				wn_f.scale = w_sc_v
			var w_rot_v: Vector3 = (pack["_wep_base_rot"] as Vector3) + wep_rot_off
			if wn_f.rotation_degrees != w_rot_v:
				wn_f.rotation_degrees = w_rot_v
			var w_pos_v: Vector3 = (pack["_wep_base_pos"] as Vector3) + wep_pos_off
			if wn_f.position != w_pos_v:
				wn_f.position = w_pos_v
			var sp_n: Node3D = pack.get("_wep_sp_node", null) as Node3D
			if sp_n != null and is_instance_valid(sp_n):
				sp_n.rotation.y = time_acc * 3.2
				sp_n.position.y = 0.55 + sin(time_acc * 4.5) * 0.06
			var c3_n: Node3D = pack.get("_wep_c3_node", null) as Node3D
			if c3_n != null and is_instance_valid(c3_n):
				var ready3: bool = alive and (combo_step == 2)
				if c3_n.visible != ready3:
					c3_n.visible = ready3
				if ready3:
					var g3_s: float = 0.95 + 0.28 * sin(time_acc * 14.0)
					c3_n.scale = Vector3(g3_s, g3_s, g3_s)
					c3_n.rotation.y = time_acc * 4.8
					c3_n.rotation.z = time_acc * 3.1

	# Diegetic Status Body Color Tint (Hit Flash = bright white-gold impact pop, Vanish, Broken, Poison, Slow — NO green body wash on heals!)
	var vanish_t: float = float(st.get("vanish_t", 0.0))
	var want_tint: String = "none"
	if alive:
		if hit_flash_t > 0.005:
			want_tint = "hit_flash"
		elif vanish_t > 0.02:
			want_tint = "vanish"
		elif broken_t > 0.02:
			want_tint = "broken"
		elif poison_t > 0.02:
			want_tint = "poison"
		elif slow_t > 0.02:
			want_tint = "slow"
	_sync_status_tint(pack, want_tint)

	# Living Head Language + Male/Female Distinct Idle & Walk/Run Posture Modifier!
	_update_idle_life(pack, time_acc, st)


static func _update_idle_life(pack: Dictionary, time_acc: float, st: Dictionary) -> void:
	var hmod: HeadLookModifier = pack.get("head_mod", null) as HeadLookModifier
	if hmod == null:
		return

	var prev_t: float = float(pack.get("last_t", -1.0))
	var dt: float = clampf(time_acc - prev_t, 0.0, 0.08) if prev_t >= 0.0 else 0.016
	pack["last_t"] = time_acc

	var alive: bool = bool(st.get("alive", true))
	var is_sitting: bool = bool(st.get("is_sitting", false))
	var stun_t: float = float(st.get("stun_t", 0.0))
	var poison_t: float = float(st.get("poison_t", 0.0))
	var kind_s: String = str(pack.get("kind", ""))
	var ap_s: AnimationPlayer = pack.get("anim_player", null) as AnimationPlayer
	var playing_native_sit: bool = (ap_s != null and str(ap_s.current_animation).begins_with("Sit_"))
	var want_proc_sit: float = 1.0 if (is_sitting and not playing_native_sit) else 0.0
	hmod.sit_blend = lerpf(hmod.sit_blend, want_proc_sit, minf(1.0, dt * 10.0))

	# Update Male vs Female Posture & Walk Gait continuously!
	if hmod.use_gender_posture:
		var combat_act: bool = (not alive) or stun_t > 0.02 or float(st.get("atk_t", 0.0)) > 0.01 or float(st.get("skill_t", 0.0)) > 0.01 or float(st.get("dash_t", 0.0)) > 0.01 or float(st.get("charge_ratio", 0.0)) > 0.01
		var want_pb: float = 0.14 if combat_act else 1.0
		var want_mb: float = 1.0 if bool(st.get("is_moving", false)) else 0.0
		var force_snap: bool = bool(st.get("force_posture_snap", false))
		hmod.posture_blend = want_pb if force_snap else lerpf(hmod.posture_blend, want_pb, minf(1.0, dt * 12.0))
		hmod.move_blend = want_mb if force_snap else lerpf(hmod.move_blend, want_mb, minf(1.0, dt * 10.0))
		hmod.phase_t = time_acc

	# Diegetic Status Head Pose takes top priority (Stun = dizzy head wobble, Poison = sickly drooped head!)
	if alive and stun_t > 0.02:
		hmod.pitch_rad = deg_to_rad(18.0) + sin(time_acc * 7.5) * deg_to_rad(8.0)
		hmod.yaw_rad = sin(time_acc * 10.5) * deg_to_rad(28.0)
		hmod.roll_rad = cos(time_acc * 9.0) * deg_to_rad(24.0)
		pack["idle_sec"] = 0.0
		return
	if alive and poison_t > 0.02:
		hmod.pitch_rad = lerpf(hmod.pitch_rad, deg_to_rad(22.0), minf(1.0, dt * 8.0))
		hmod.roll_rad = sin(time_acc * 4.2) * deg_to_rad(10.0)
		hmod.yaw_rad = lerpf(hmod.yaw_rad, 0.0, minf(1.0, dt * 8.0))
		pack["idle_sec"] = 0.0
		return

	if kind_s == "monster":
		hmod.pitch_rad = lerpf(hmod.pitch_rad, 0.0, minf(1.0, dt * 10.0))
		hmod.yaw_rad = lerpf(hmod.yaw_rad, 0.0, minf(1.0, dt * 10.0))
		hmod.roll_rad = lerpf(hmod.roll_rad, 0.0, minf(1.0, dt * 10.0))
		return

	var busy: bool = (
		(not alive)
		or bool(st.get("is_moving", false))
		or float(st.get("atk_t", 0.0)) > 0.01
		or float(st.get("skill_t", 0.0)) > 0.01
		or float(st.get("dash_t", 0.0)) > 0.01
		or float(st.get("hurt_t", 0.0)) > 0.01
		or float(st.get("charge_ratio", 0.0)) > 0.01
		or float(st.get("mech_transform_t", 0.0)) > 0.01
	)
	var force_look: float = float(st.get("force_lookup", -1.0))

	var idle_sec: float = 0.0 if busy else (float(pack.get("idle_sec", 0.0)) + dt)
	pack["idle_sec"] = idle_sec

	# Style-1 Heavy Battle-Mech: Mechanical Left-Right Radar Head Scan while idle!
	if kind_s == "mech":
		var scan_target_yaw: float = 0.0
		if not busy and idle_sec > 1.2:
			var sc_cyc: float = fmod(idle_sec - 1.2, 5.2)
			if sc_cyc < 1.3:
				scan_target_yaw = deg_to_rad(22.0)
			elif sc_cyc < 2.2:
				scan_target_yaw = 0.0
			elif sc_cyc < 3.5:
				scan_target_yaw = deg_to_rad(-22.0)
			else:
				scan_target_yaw = 0.0
		hmod.pitch_rad = lerpf(hmod.pitch_rad, 0.0, minf(1.0, dt * 10.0))
		hmod.roll_rad = lerpf(hmod.roll_rad, 0.0, minf(1.0, dt * 10.0))
		hmod.yaw_rad = lerpf(hmod.yaw_rad, scan_target_yaw, minf(1.0, dt * (14.0 if busy else 6.5)))
		return

	# Hero: Periodic Look-Up Toward Isometric Camera (100% original face, ZERO blinking!)
	var target_look: float = 0.0
	if force_look >= 0.0:
		target_look = clampf(force_look, 0.0, 1.0)
	elif not busy and idle_sec > 2.2:
		var cyc: float = fmod(idle_sec - 2.2, 6.8)
		if cyc < 0.50:
			target_look = cyc / 0.50
		elif cyc < 2.85:
			target_look = 1.0
		elif cyc < 3.45:
			target_look = 1.0 - (cyc - 2.85) / 0.60
		else:
			target_look = 0.0

	var cur_look: float = float(pack.get("look_blend", 0.0))
	var lerp_rate: float = 14.0 if busy else (100.0 if force_look >= 0.0 else 5.5)
	cur_look = lerpf(cur_look, target_look, minf(1.0, dt * lerp_rate))
	pack["look_blend"] = cur_look

	var e: float = cur_look * cur_look * (3.0 - 2.0 * cur_look)
	hmod.pitch_rad = deg_to_rad(-26.0) * e
	hmod.roll_rad = deg_to_rad(6.5) * sin(time_acc * 1.15) * e
	hmod.yaw_rad = deg_to_rad(5.0) * sin(time_acc * 0.72) * e
