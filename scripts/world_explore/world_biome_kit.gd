class_name WorldBiomeKit
extends RefCounted
## IRON CRYPT — Flagship Reusable 2.5D/3D Painted Biome Kit (v2: Stochastic Anti-Tiling + 3-Ground Blend + 4 Sculpted 3D Bonsai Trees!)
##   1. Macro-Micro 3-Ground Height-Blend Terrain with 2x2 Stochastic Voronoi Anti-Tiling (ZERO repeating ground or road!)
##   2. True 3D S-Curve Sculpted Bonsai Trees (All 4 Types: Karst Pine, Banyan-Bonsai, Golden-Amber, Blossoming)
##      with 2 Real Hand-Painted Tree Barks + Exposed Nebari Roots + Sculpted Bonsai Cloud-Pad Alpha Cards!
##   3. Real Weathered Hand-Painted Wood Planks for Pier, Rowboat, Crates & Zone Signposts!
##   4. Camera-Aligned 2.5D Multi-Layer Tropical Ferns, Monstera, Bamboo, Lotus & Moss-Topped Triplanar Boulders!

const ChunkData := preload("res://scripts/world_explore/world_chunk_data.gd")
const RigLoader := preload("res://scripts/systems/gothic_rig_loader.gd")

const TEX_ROOT := "res://assets/textures/rainforest_flagship/"

static var _tex_cache: Dictionary = {}
static var _tex_arr_cache: Dictionary = {}
static var _water_noise_tex: ImageTexture = null
static var max_runtime_tex_dim: int = 1024 # Set to 512 on Mobile/Web/LOW_MOBILE to cut texture VRAM by 4x!
static var _foliage_mat_cache: Dictionary = {}
static var _foliage_shared_shader: Shader = null
static var _mat_moss_rock: ShaderMaterial = null
static var _mat_sandstone: ShaderMaterial = null
static var _mat_wood_plank: StandardMaterial3D = null
static var _mat_wood_dark: StandardMaterial3D = null
static var _mat_iron_forged: StandardMaterial3D = null
static var _mat_rope_hemp: StandardMaterial3D = null
static var _mat_charred_wood: StandardMaterial3D = null
static var _bark_style_cache: Dictionary = {}
static var _bark_shared_shader: Shader = null
static var _mat_burlap_sack: Material = null
static var _mat_canvas_tent: ShaderMaterial = null
static var _mat_heartwood_cap: StandardMaterial3D = null
static var _mat_rain_streak: ShaderMaterial = null
static var _mat_water_ring: ShaderMaterial = null
static var _mat_bay_fish: ShaderMaterial = null
static var _mat_wet_collar: StandardMaterial3D = null
static var _grass_tuft_mesh: ArrayMesh = null
static var _mat_grass_tuft: ShaderMaterial = null
static var _mat_root_mound: ShaderMaterial = null
static var _mat_root_ao: ShaderMaterial = null
static var _mat_campfire_flame: ShaderMaterial = null
static var _mat_campfire_smoke: ShaderMaterial = null
static var _bush_quad_cache: Dictionary = {}
static var _bonsai_pad_cache: Dictionary = {}
static var _prop_quad_cache: Dictionary = {}
static var _rock_mesh_cache: Dictionary = {}
static var _fruit_oval_mesh: Mesh = null
static var _mat_fruit_green: StandardMaterial3D = null
static var _mat_fruit_orange: StandardMaterial3D = null
static var _lotus_quad_cache: ArrayMesh = null
static var _bamboo_quad_cache: ArrayMesh = null
static var _shadow_quad_cache: PlaneMesh = null
static var _batch_active: bool = false
static var _batch_queues: Dictionary = {}
static var tight_occluders: Array[AABB] = []


static func begin_world_batch() -> void:
	## Start GPU MultiMesh batching for foliage cards, forest/river props, lotus & contact shadows (massive 60 FPS boost!)
	_batch_active = true
	_batch_queues.clear()
	tight_occluders.clear()


static func clear_static_caches() -> void:
	## Evicts Open-World biome textures/materials/meshes when transitioning to PvP 3D Arena so mobile 2GB RAM never OOMs!
	_tex_cache.clear()
	_tex_arr_cache.clear()
	_foliage_mat_cache.clear()
	_bark_style_cache.clear()
	_bush_quad_cache.clear()
	_bonsai_pad_cache.clear()
	_prop_quad_cache.clear()
	_rock_mesh_cache.clear()
	_batch_queues.clear()
	tight_occluders.clear()
	_batch_active = false
	_mat_moss_rock = null
	_mat_sandstone = null
	_mat_wood_plank = null
	_mat_wood_dark = null
	_mat_iron_forged = null
	_mat_rope_hemp = null
	_mat_charred_wood = null
	_mat_burlap_sack = null
	_mat_canvas_tent = null
	_mat_heartwood_cap = null
	_mat_rain_streak = null
	_mat_water_ring = null
	_mat_bay_fish = null
	_mat_wet_collar = null
	_grass_tuft_mesh = null
	_mat_grass_tuft = null
	_mat_root_mound = null
	_mat_root_ao = null
	_mat_campfire_flame = null
	_mat_campfire_smoke = null
	_fruit_oval_mesh = null
	_mat_fruit_green = null
	_mat_fruit_orange = null
	_lotus_quad_cache = null
	_bamboo_quad_cache = null
	_shadow_quad_cache = null


static func _add_tight_occluder(center: Vector3, half_ext: Vector3) -> void:
	tight_occluders.append(AABB(center - half_ext, half_ext * 2.0))


static func _to_world_pos(parent: Node3D, local_pos: Vector3) -> Vector3:
	if parent != null and parent.name != "ExploreWorldRoot":
		return parent.position + local_pos
	return local_pos


static func _queue_mm(key: String, mesh: Mesh, mat: Material, xf: Transform3D, cast_sh: int = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF) -> void:
	if not _batch_queues.has(key):
		_batch_queues[key] = {"mesh": mesh, "mat": mat, "cast_sh": cast_sh, "xfs": [] as Array[Transform3D]}
	var bucket: Dictionary = _batch_queues[key]
	(bucket["xfs"] as Array).append(xf)


static func _queue_shadow(world_pos: Vector3, diam: float) -> void:
	if _shadow_quad_cache == null:
		_shadow_quad_cache = PlaneMesh.new()
		_shadow_quad_cache.size = Vector2(1.0, 1.0)
	var xf := Transform3D(Basis.IDENTITY.scaled(Vector3(diam, 1.0, diam)), world_pos + Vector3(0.0, 0.035, 0.0))
	_queue_mm("contact_shadow", _shadow_quad_cache, _get_root_ao_mat(), xf, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)


static func _get_water_ring_mat() -> ShaderMaterial:
	if _mat_water_ring != null:
		return _mat_water_ring
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, unshaded;
uniform float u_night_amount = 0.0;
varying vec3 v_wp;
void vertex() {
	v_wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	vec3 hp3 = fract(vec3(floor(v_wp.xz).xyx) * 0.1031);
	hp3 += dot(hp3, hp3.yzx + 33.33);
	float ph = fract(TIME * 0.42 + fract((hp3.x + hp3.y) * hp3.z));
	float di_r = (r - 0.36) * 9.0;
	float dw_r = (r - (0.35 + ph * 0.62)) * 12.0;
	float r_inner = exp(-(di_r * di_r)) * 0.55;
	float r_wave = exp(-(dw_r * dw_r)) * (1.0 - ph) * 0.52;
	float a = clamp((r_inner + r_wave) * (1.0 - smoothstep(0.86, 1.0, r)), 0.0, 0.72);
	ALBEDO = mix(vec3(0.84, 0.96, 0.94), vec3(0.46, 0.64, 0.84), u_night_amount * 0.72);
	ALPHA = a * mix(1.0, 0.68, u_night_amount);
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	sm.render_priority = 2 # Always draws cleanly ABOVE Bay Water (0) and Stream Water (1)!
	_mat_water_ring = sm
	return sm


static func _queue_water_ring(wx: float, wz: float, diam: float) -> void:
	if _shadow_quad_cache == null:
		_shadow_quad_cache = PlaneMesh.new()
		_shadow_quad_cache.size = Vector2(1.0, 1.0)
	var xf := Transform3D(Basis.IDENTITY.scaled(Vector3(diam, 1.0, diam)), Vector3(wx, ChunkData.WATER_LEVEL_Y + 0.022, wz))
	_queue_mm("water_rings", _shadow_quad_cache, _get_water_ring_mat(), xf, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)


static func _get_wet_collar_mat() -> StandardMaterial3D:
	if _mat_wet_collar != null:
		return _mat_wet_collar
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.14, 0.22, 0.14)
	m.roughness = 0.28
	_mat_wet_collar = m
	return m


static func commit_world_batches(parent: Node3D) -> void:
	## Spatial-Cell MultiMesh Splitting (32m x 32m tiles): enables Godot C++ BVH Frustum Culling on world-spanning
	## grass/foliage/canopy/shadow batches instead of rendering 100% of the 188m x 132m map every frame!
	_batch_active = false
	for k in _batch_queues.keys():
		var bucket: Dictionary = _batch_queues[k]
		var xfs: Array = bucket["xfs"]
		if xfs.is_empty():
			continue
		var min_x: float = 1e9; var max_x: float = -1e9
		var min_z: float = 1e9; var max_z: float = -1e9
		for xf_b in xfs:
			var o_b: Vector3 = (xf_b as Transform3D).origin
			if o_b.x < min_x: min_x = o_b.x
			if o_b.x > max_x: max_x = o_b.x
			if o_b.z < min_z: min_z = o_b.z
			if o_b.z > max_z: max_z = o_b.z
		var split_cells: bool = (xfs.size() >= 6) and ((max_x - min_x) > 36.0 or (max_z - min_z) > 36.0)
		if not split_cells:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = bucket["mesh"] as Mesh
			mm.instance_count = xfs.size()
			for i in range(xfs.size()):
				mm.set_instance_transform(i, xfs[i] as Transform3D)
			var mmi := MultiMeshInstance3D.new()
			mmi.name = "BatchMM_" + str(k)
			mmi.multimesh = mm
			mmi.material_override = bucket["mat"] as Material
			mmi.cast_shadow = int(bucket["cast_sh"])
			parent.add_child(mmi)
		else:
			var cells: Dictionary = {}
			for xf_c in xfs:
				var o_c: Vector3 = (xf_c as Transform3D).origin
				var ck := Vector2i(int(floor(o_c.x / 32.0)), int(floor(o_c.z / 32.0)))
				if not cells.has(ck):
					cells[ck] = [] as Array[Transform3D]
				(cells[ck] as Array).append(xf_c)
			var cell_idx: int = 0
			for ck in cells:
				var cxfs: Array = cells[ck]
				var mm_c := MultiMesh.new()
				mm_c.transform_format = MultiMesh.TRANSFORM_3D
				mm_c.mesh = bucket["mesh"] as Mesh
				mm_c.instance_count = cxfs.size()
				for i_c in range(cxfs.size()):
					mm_c.set_instance_transform(i_c, cxfs[i_c] as Transform3D)
				var mmi_c := MultiMeshInstance3D.new()
				mmi_c.name = "BatchMM_c%d_%s" % [cell_idx, str(k)]
				mmi_c.multimesh = mm_c
				mmi_c.material_override = bucket["mat"] as Material
				mmi_c.cast_shadow = int(bucket["cast_sh"])
				parent.add_child(mmi_c)
				cell_idx += 1
	_batch_queues.clear()
	_batch_static_bark_trunks(parent)


static func _batch_static_bark_trunks(parent: Node3D) -> void:
	## Merges all ~101 unindexed sculpted tree trunks & static logs (sharing 4 bark materials) into indexed 32x32m frustum-culled chunks!
	## Preserves exact local trunk height in UV2.x so highland/mountain root moss blending stays 100% pixel-identical!
	if parent == null or _bark_style_cache.is_empty():
		return
	var bark_mat_ids: Dictionary = {}
	for bm in _bark_style_cache.values():
		if bm != null:
			bark_mat_ids[(bm as Material).get_instance_id()] = true
	var buckets: Dictionary = {} # "cx_cz_mid_sh" -> {mat, cast_sh, items: [{mesh, xf}]}
	var to_free: Array[MeshInstance3D] = []
	var stack: Array = [[parent, Transform3D.IDENTITY]]
	while not stack.is_empty():
		var item: Array = stack.pop_back() as Array
		var nd: Node = item[0] as Node
		var p_xf: Transform3D = item[1] as Transform3D
		var cur_xf: Transform3D = p_xf
		if nd != parent and nd is Node3D:
			cur_xf = p_xf * (nd as Node3D).transform
		if nd is MeshInstance3D:
			var mi := nd as MeshInstance3D
			var mo: Material = mi.material_override
			if mi.visible and mo != null and bark_mat_ids.has(mo.get_instance_id()) and mi.mesh != null and mi.mesh.get_surface_count() == 1 and mi.get_child_count() == 0 and cur_xf.basis.determinant() > 0.0005:
				var org: Vector3 = cur_xf.origin
				var cx: int = int(floor(org.x / 32.0))
				var cz: int = int(floor(org.z / 32.0))
				var csh: int = int(mi.cast_shadow)
				var bkey: String = "%d_%d_%d_%d" % [cx, cz, mo.get_instance_id(), csh]
				if not buckets.has(bkey):
					buckets[bkey] = {"mat": mo, "cast_sh": csh, "items": []}
				(buckets[bkey]["items"] as Array).append({"mesh": mi.mesh, "xf": cur_xf})
				to_free.append(mi)
				continue
		for ch in nd.get_children():
			stack.append([ch, cur_xf])
	if to_free.size() < 4:
		return
	var batch_root := Node3D.new()
	batch_root.name = "BatchedBarkTrunksRoot"
	parent.add_child(batch_root)
	var b_idx: int = 0
	for bk in buckets.keys():
		var grp: Dictionary = buckets[bk] as Dictionary
		var items: Array = grp["items"] as Array
		if items.is_empty():
			continue
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var added: bool = false
		for it in items:
			var msh: Mesh = it["mesh"] as Mesh
			var xf: Transform3D = it["xf"] as Transform3D
			var arrays: Array = msh.surface_get_arrays(0)
			if arrays.is_empty():
				continue
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
			if verts.is_empty():
				continue
			var nrms = arrays[Mesh.ARRAY_NORMAL]
			var uvs = arrays[Mesh.ARRAY_TEX_UV]
			var idxs = arrays[Mesh.ARRAY_INDEX]
			var has_n: bool = (nrms is PackedVector3Array and (nrms as PackedVector3Array).size() == verts.size())
			var has_uv: bool = (uvs is PackedVector2Array and (uvs as PackedVector2Array).size() == verts.size())
			var nrm_basis: Basis = xf.basis.inverse().transposed()
			if idxs is PackedInt32Array and not (idxs as PackedInt32Array).is_empty():
				for vi in (idxs as PackedInt32Array):
					var lv: Vector3 = verts[vi]
					if has_n: st.set_normal((nrm_basis * (nrms as PackedVector3Array)[vi]).normalized())
					if has_uv: st.set_uv((uvs as PackedVector2Array)[vi])
					st.set_uv2(Vector2(lv.y, 1.0))
					st.add_vertex(xf * lv)
			else:
				for vi in range(verts.size()):
					var lv: Vector3 = verts[vi]
					if has_n: st.set_normal((nrm_basis * (nrms as PackedVector3Array)[vi]).normalized())
					if has_uv: st.set_uv((uvs as PackedVector2Array)[vi])
					st.set_uv2(Vector2(lv.y, 1.0))
					st.add_vertex(xf * lv)
			added = true
		if not added:
			continue
		st.index()
		var merged_m: ArrayMesh = st.commit()
		if merged_m != null:
			var bmi := MeshInstance3D.new()
			bmi.name = "BatchedBark_%d" % b_idx
			bmi.mesh = merged_m
			bmi.material_override = grp["mat"] as Material
			bmi.cast_shadow = int(grp["cast_sh"]) as GeometryInstance3D.ShadowCastingSetting
			batch_root.add_child(bmi)
			b_idx += 1
	for old_mi in to_free:
		old_mi.visible = false
		old_mi.queue_free()


static func _get_iron_mat() -> StandardMaterial3D:
	if _mat_iron_forged != null:
		return _mat_iron_forged
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.16, 0.18, 0.20)
	m.metallic = 0.72
	m.roughness = 0.44
	_mat_iron_forged = m
	return m


static func _get_rope_mat() -> StandardMaterial3D:
	if _mat_rope_hemp != null:
		return _mat_rope_hemp
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.76, 0.66, 0.48)
	m.roughness = 0.94
	_mat_rope_hemp = m
	return m


static func _get_charred_wood_mat() -> StandardMaterial3D:
	if _mat_charred_wood != null:
		return _mat_charred_wood
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.24, 0.17, 0.13)
	m.albedo_texture = _load_tex("tree_bark_warm_soft.png")
	m.roughness = 0.96
	_mat_charred_wood = m
	return m


static func _get_campfire_flame_mat() -> ShaderMaterial:
	if _mat_campfire_flame != null:
		return _mat_campfire_flame
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;
uniform float u_night_amount = 0.0;
uniform float u_sunset_amount = 0.0;
void vertex() {
	float h = clamp(VERTEX.y * 1.15, 0.0, 1.0);
	float sway = sin(TIME * 7.5 + VERTEX.y * 5.0 + VERTEX.x * 3.0) * 0.09 * h;
	VERTEX.x += sway;
	VERTEX.z += cos(TIME * 6.2 + VERTEX.y * 4.5) * 0.06 * h;
}
void fragment() {
	vec2 uv = UV;
	float y = 1.0 - uv.y; // 0 at base, 1 at flame tip
	float x = (uv.x - 0.5) * 2.0;
	float w1 = sin(y * 7.0 - TIME * 9.5) * 0.16 * y;
	float w2 = cos(y * 11.0 - TIME * 12.2 + 1.4) * 0.10 * y;
	// Three organic flickering flame tongues!
	float d_main = abs(x + w1) / max(0.08, (1.0 - pow(y, 0.78)) * 0.78);
	float d_left = abs(x + 0.36 + w2) / max(0.08, (0.82 - y) * 0.44);
	float d_right = abs(x - 0.34 - w2) / max(0.08, (0.76 - y) * 0.42);
	float shape = max(max(1.0 - d_main, (1.0 - d_left) * step(y, 0.80)), (1.0 - d_right) * step(y, 0.74));
	float mask = smoothstep(0.08, 0.42, shape) * smoothstep(0.0, 0.14, y) * (1.0 - smoothstep(0.76, 1.0, y));
	if (mask < 0.05) discard;
	vec3 col_core = vec3(1.0, 0.96, 0.68);
	vec3 col_mid  = vec3(1.0, 0.56, 0.12);
	vec3 col_tip  = vec3(0.92, 0.22, 0.05);
	vec3 col = mix(col_core, col_mid, smoothstep(0.10, 0.52, y));
	col = mix(col, col_tip, smoothstep(0.55, 0.95, y));
	ALBEDO = col * 1.95;
	ALPHA = clamp(mask * 0.94, 0.0, 1.0);
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	_mat_campfire_flame = sm
	return sm


static func _get_campfire_smoke_mat() -> ShaderMaterial:
	if _mat_campfire_smoke != null:
		return _mat_campfire_smoke
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;
uniform float u_night_amount = 0.0;
uniform float u_sunset_amount = 0.0;
void vertex() {
	float h = clamp(VERTEX.y * 0.55, 0.0, 1.0);
	VERTEX.x += sin(TIME * 1.6 + h * 4.2) * 0.24 * h;
	VERTEX.z += cos(TIME * 1.3 + h * 3.5) * 0.18 * h;
}
void fragment() {
	float y = 1.0 - UV.y;
	float x = (UV.x - 0.5) * 2.0;
	float drift = sin(y * 5.2 - TIME * 1.8) * 0.22 * y;
	float sp_x = (x - drift) / (0.28 + y * 0.45);
	float p1 = exp(-(sp_x * sp_x) * 2.8);
	float puffs = 0.55 + 0.45 * sin(y * 9.5 - TIME * 2.4 + x * 2.2);
	float fade = smoothstep(0.02, 0.25, y) * (1.0 - smoothstep(0.55, 1.0, y));
	float a = p1 * puffs * fade * 0.34;
	if (a < 0.02) discard;
	vec3 sm_c = mix(vec3(0.74, 0.72, 0.68), vec3(0.88, 0.90, 0.88), y);
	sm_c = mix(sm_c, vec3(0.92, 0.68, 0.56), u_sunset_amount * 0.52);
	sm_c = mix(sm_c, vec3(0.24, 0.30, 0.44), u_night_amount * 0.78);
	ALBEDO = sm_c;
	ALPHA = a * mix(1.0, 0.65, u_night_amount);
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	sm.render_priority = 6
	_mat_campfire_smoke = sm
	return sm


static func _append_box_to_st(st: SurfaceTool, center: Vector3, sz: Vector3, rot_z: float = 0.0) -> void:
	var hx: float = sz.x * 0.5
	var hy: float = sz.y * 0.5
	var hz: float = sz.z * 0.5
	var b := Basis(Vector3.BACK, rot_z)
	var corners: Array[Vector3] = [
		center + b * Vector3(-hx, -hy, -hz), center + b * Vector3( hx, -hy, -hz),
		center + b * Vector3( hx,  hy, -hz), center + b * Vector3(-hx,  hy, -hz),
		center + b * Vector3(-hx, -hy,  hz), center + b * Vector3( hx, -hy,  hz),
		center + b * Vector3( hx,  hy,  hz), center + b * Vector3(-hx,  hy,  hz),
	]
	var faces: Array = [
		[3, 2, 6, 7], # +Y top
		[4, 5, 1, 0], # -Y bottom
		[4, 7, 6, 5], # +Z
		[1, 2, 3, 0], # -Z
		[5, 6, 2, 1], # +X
		[0, 3, 7, 4], # -X
	]
	for f in faces:
		var v0: Vector3 = corners[int(f[0])]
		var v1: Vector3 = corners[int(f[1])]
		var v2: Vector3 = corners[int(f[2])]
		var v3: Vector3 = corners[int(f[3])]
		st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(v0)
		st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(v1)
		st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(v2)
		st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(v0)
		st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(v2)
		st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(v3)


static func _append_cyl_to_st(st: SurfaceTool, center: Vector3, top_r: float, bot_r: float, height: float, sides: int = 8, rot_b: Basis = Basis.IDENTITY) -> void:
	## Fast static cylinder merger (eliminates redundant single-cylinder Draw Calls on pier pilings, lanterns, barrels & tent poles!)
	var hy: float = height * 0.5
	var top_c: Vector3 = center + rot_b * Vector3(0.0, hy, 0.0)
	var bot_c: Vector3 = center + rot_b * Vector3(0.0, -hy, 0.0)
	for i in range(sides):
		var a0: float = (float(i) / float(sides)) * TAU
		var a1: float = (float(i + 1) / float(sides)) * TAU
		var c0: float = cos(a0); var s0: float = sin(a0)
		var c1: float = cos(a1); var s1: float = sin(a1)
		var t0: Vector3 = center + rot_b * Vector3(c0 * top_r, hy, s0 * top_r)
		var t1: Vector3 = center + rot_b * Vector3(c1 * top_r, hy, s1 * top_r)
		var b0: Vector3 = center + rot_b * Vector3(c0 * bot_r, -hy, s0 * bot_r)
		var b1: Vector3 = center + rot_b * Vector3(c1 * bot_r, -hy, s1 * bot_r)
		var u0: float = float(i) / float(sides); var u1: float = float(i + 1) / float(sides)
		# Outward-facing CCW side quad (normals point radially OUTWARD!)
		st.set_uv(Vector2(u0, 0.0)); st.add_vertex(t0)
		st.set_uv(Vector2(u1, 1.0)); st.add_vertex(b1)
		st.set_uv(Vector2(u1, 0.0)); st.add_vertex(t1)
		st.set_uv(Vector2(u0, 0.0)); st.add_vertex(t0)
		st.set_uv(Vector2(u0, 1.0)); st.add_vertex(b0)
		st.set_uv(Vector2(u1, 1.0)); st.add_vertex(b1)
		# Top cap (+Y outward normal)
		if top_r > 0.005:
			st.set_uv(Vector2(0.5, 0.5)); st.add_vertex(top_c)
			st.set_uv(Vector2(0.5 + c0 * 0.5, 0.5 + s0 * 0.5)); st.add_vertex(t0)
			st.set_uv(Vector2(0.5 + c1 * 0.5, 0.5 + s1 * 0.5)); st.add_vertex(t1)
		# Bottom cap (-Y outward normal)
		if bot_r > 0.005:
			st.set_uv(Vector2(0.5, 0.5)); st.add_vertex(bot_c)
			st.set_uv(Vector2(0.5 + c1 * 0.5, 0.5 + s1 * 0.5)); st.add_vertex(b1)
			st.set_uv(Vector2(0.5 + c0 * 0.5, 0.5 + s0 * 0.5)); st.add_vertex(b0)


static func _append_ellipsoid_to_st(st: SurfaceTool, center: Vector3, rx: float, ry: float, rz: float, segs: int = 7, rings: int = 4, rot_b: Basis = Basis.IDENTITY) -> void:
	## Fast static ellipsoid merger for campfire stones & glowing ember coals!
	var grid: Array = []
	for ir in range(rings + 1):
		var phi: float = (float(ir) / float(rings)) * PI
		var row: Array[Vector3] = []
		for isg in range(segs + 1):
			var th: float = (float(isg) / float(segs)) * TAU
			var p := Vector3(sin(phi) * cos(th) * rx, cos(phi) * ry, sin(phi) * sin(th) * rz)
			row.append(center + rot_b * p)
		grid.append(row)
	for ir in range(rings):
		for isg in range(segs):
			var p00: Vector3 = grid[ir][isg]; var p10: Vector3 = grid[ir][isg + 1]
			var p01: Vector3 = grid[ir + 1][isg]; var p11: Vector3 = grid[ir + 1][isg + 1]
			st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(p00)
			st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(p11)
			st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(p10)
			st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(p00)
			st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(p01)
			st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(p11)


static func _load_img_pck_safe(fname: String, max_dim: int = 0) -> Image:
	## Loads PNG image safely on Desktop, Mobile (APK/IPA), AND Web (.pck/WebFS) with optional mobile VRAM downscaling!
	var full_p: String = TEX_ROOT + fname
	var im: Image = null
	if ResourceLoader.exists(full_p):
		var res: Resource = ResourceLoader.load(full_p)
		if res is Texture2D:
			im = (res as Texture2D).get_image()
			if im != null:
				im = im.duplicate()
	if im == null or im.is_empty():
		if FileAccess.file_exists(full_p):
			var buf: PackedByteArray = FileAccess.get_file_as_bytes(full_p)
			if not buf.is_empty():
				var tmp := Image.new()
				var err: int = tmp.load_png_from_buffer(buf) if full_p.to_lower().ends_with(".png") else tmp.load_jpg_from_buffer(buf)
				if err == OK:
					im = tmp
		if im == null or im.is_empty():
			var abs_p: String = ProjectSettings.globalize_path(full_p)
			if FileAccess.file_exists(abs_p):
				var tmp2 := Image.new()
				if tmp2.load(abs_p) == OK:
					im = tmp2
	if im == null or im.is_empty():
		return null
	var eff_max: int = max_dim if max_dim > 0 else max_runtime_tex_dim
	if eff_max > 0 and (im.get_width() > eff_max or im.get_height() > eff_max):
		if im.is_compressed():
			im.decompress()
		var scale_f: float = float(eff_max) / float(maxi(im.get_width(), im.get_height()))
		var nw: int = maxi(16, int(round(float(im.get_width()) * scale_f)))
		var nh: int = maxi(16, int(round(float(im.get_height()) * scale_f)))
		im.resize(nw, nh, Image.INTERPOLATE_BILINEAR)
	return im


static func _is_mobile_lite_env() -> bool:
	return OS.has_feature("web") or OS.has_feature("ios") or OS.has_feature("android") or OS.has_feature("mobile")


static func _load_tex(fname: String) -> Texture2D:
	var ck: String = "%s@%d" % [fname, max_runtime_tex_dim]
	if _tex_cache.has(ck):
		return _tex_cache[ck] as Texture2D
	var full_p: String = TEX_ROOT + fname
	var tex: Texture2D = null
	# On Native PC/iOS/Android, always load Godot's hardware-compressed (ETC2/ASTC/S3TC) Texture2D directly
	# instead of decompressing into uncompressed RGBA8 (which doubles VRAM & stalls mobile boot!).
	if ResourceLoader.exists(full_p) and (max_runtime_tex_dim >= 1024 or not OS.has_feature("web")):
		tex = ResourceLoader.load(full_p) as Texture2D
	if tex == null:
		var im: Image = _load_img_pck_safe(fname, max_runtime_tex_dim)
		if im != null and not im.is_empty():
			if not im.has_mipmaps():
				im.generate_mipmaps()
			tex = ImageTexture.create_from_image(im)
	_tex_cache[ck] = tex
	return tex


static func _get_water_noise_tex() -> ImageTexture:
	## Pre-baked 128x128 seamless tileable smooth noise (R = octave 1, G = octave 2) -> replaces 56 sin() hashes/pixel on mobile water!
	if _water_noise_tex != null:
		return _water_noise_tex
	const N: int = 128
	var im := Image.create(N, N, false, Image.FORMAT_RG8)
	# Periodic grid lattice (period 16 for R, period 32 for G) for 100% seamless UV wrapping!
	var g16 := PackedFloat32Array(); g16.resize(16 * 16)
	var g32 := PackedFloat32Array(); g32.resize(32 * 32)
	for i in range(16 * 16):
		g16[i] = fposmod(sin(float(i) * 127.1 + 311.7) * 43758.5453, 1.0)
	for i in range(32 * 32):
		g32[i] = fposmod(sin(float(i) * 269.5 + 183.3) * 43758.5453, 1.0)
	for y in range(N):
		for x in range(N):
			var fx1: float = float(x) * (16.0 / float(N))
			var fy1: float = float(y) * (16.0 / float(N))
			var ix1: int = int(floor(fx1)) & 15
			var iy1: int = int(floor(fy1)) & 15
			var tx1: float = fx1 - floor(fx1)
			var ty1: float = fy1 - floor(fy1)
			var ux1: float = tx1 * tx1 * (3.0 - 2.0 * tx1)
			var uy1: float = ty1 * ty1 * (3.0 - 2.0 * ty1)
			var r_v: float = lerpf(
				lerpf(g16[iy1 * 16 + ix1], g16[iy1 * 16 + ((ix1 + 1) & 15)], ux1),
				lerpf(g16[((iy1 + 1) & 15) * 16 + ix1], g16[((iy1 + 1) & 15) * 16 + ((ix1 + 1) & 15)], ux1),
				uy1
			)
			var fx2: float = float(x) * (32.0 / float(N))
			var fy2: float = float(y) * (32.0 / float(N))
			var ix2: int = int(floor(fx2)) & 31
			var iy2: int = int(floor(fy2)) & 31
			var tx2: float = fx2 - floor(fx2)
			var ty2: float = fy2 - floor(fy2)
			var ux2: float = tx2 * tx2 * (3.0 - 2.0 * tx2)
			var uy2: float = ty2 * ty2 * (3.0 - 2.0 * ty2)
			var g_v: float = lerpf(
				lerpf(g32[iy2 * 32 + ix2], g32[iy2 * 32 + ((ix2 + 1) & 31)], ux2),
				lerpf(g32[((iy2 + 1) & 31) * 32 + ix2], g32[((iy2 + 1) & 31) * 32 + ((ix2 + 1) & 31)], ux2),
				uy2
			)
			im.set_pixel(x, y, Color(r_v, g_v, 0.0, 1.0))
	im.generate_mipmaps()
	_water_noise_tex = ImageTexture.create_from_image(im)
	return _water_noise_tex


static func _build_tex_array(cache_key: String, fnames: Array[String], target_dim: int, fallback_col: Color) -> Texture2DArray:
	## Packs 6 terrain textures into ONE sampler2DArray -> drops terrain fragment samplers from 14 -> 4 (100% WebGL2/GLES3/Intel HD 4000 safe!)
	var ck: String = "%s@%d" % [cache_key, target_dim]
	if _tex_arr_cache.has(ck):
		return _tex_arr_cache[ck] as Texture2DArray
	var imgs: Array[Image] = []
	for fn in fnames:
		var im: Image = _load_img_pck_safe(fn, target_dim)
		if im == null or im.is_empty():
			im = Image.create(target_dim, target_dim, false, Image.FORMAT_RGBA8)
			im.fill(fallback_col)
		else:
			if im.is_compressed():
				im.decompress()
			if im.get_format() != Image.FORMAT_RGBA8:
				im.convert(Image.FORMAT_RGBA8)
			if im.get_width() != target_dim or im.get_height() != target_dim:
				im.resize(target_dim, target_dim, Image.INTERPOLATE_BILINEAR)
		im.generate_mipmaps()
		imgs.append(im)
	var ta := Texture2DArray.new()
	ta.create_from_images(imgs)
	_tex_arr_cache[ck] = ta
	return ta


static func _make_quad_uv(w: float, h: float, uv_rect: Rect2, y_pivot_bottom: bool = true) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw: float = w * 0.5
	var y0: float = 0.0 if y_pivot_bottom else -h * 0.5
	var y1: float = h if y_pivot_bottom else h * 0.5
	var u0: float = uv_rect.position.x
	var v0: float = uv_rect.position.y
	var u1: float = uv_rect.end.x
	var v1: float = uv_rect.end.y
	# Normal points straight UP so cards catch full warm Ghibli sunlight & never turn black from back-facing!
	var n := Vector3.UP
	st.set_normal(n); st.set_uv(Vector2(u0, v1)); st.add_vertex(Vector3(-hw, y0, 0.0))
	st.set_normal(n); st.set_uv(Vector2(u1, v1)); st.add_vertex(Vector3( hw, y0, 0.0))
	st.set_normal(n); st.set_uv(Vector2(u1, v0)); st.add_vertex(Vector3( hw, y1, 0.0))
	st.set_normal(n); st.set_uv(Vector2(u0, v1)); st.add_vertex(Vector3(-hw, y0, 0.0))
	st.set_normal(n); st.set_uv(Vector2(u1, v0)); st.add_vertex(Vector3( hw, y1, 0.0))
	st.set_normal(n); st.set_uv(Vector2(u0, v0)); st.add_vertex(Vector3(-hw, y1, 0.0))
	return st.commit()


static func _get_foliage_card_mat(sheet_name: String, sway_amp: float = 0.10) -> ShaderMaterial:
	## Key cache by (sheet_name + sway_amp) so solid fallen logs / stumps / mooring posts NEVER inherit wind sway from leafy shrubs!
	var cache_k: String = "%s_%.3f" % [sheet_name, sway_amp]
	if _foliage_mat_cache.has(cache_k):
		return _foliage_mat_cache[cache_k] as ShaderMaterial

	if _foliage_shared_shader == null:
		var sh := Shader.new()
		sh.code = """
shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, specular_disabled;

uniform sampler2D tex_alb : source_color, filter_linear_mipmap, repeat_disable;
uniform float sway_amp = 0.10;
uniform float sway_spd = 1.9;
uniform float bright_boost = 1.18;
uniform float suppress_purple = 1.0;
uniform float u_night_amount = 0.0;
uniform float u_sunset_amount = 0.0;

varying vec3 v_wp;
varying float v_local_y;

void vertex() {
	v_wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_local_y = clamp(VERTEX.y * 0.45 + 0.35, 0.0, 1.0);
	// Deterministic per-tree wind personality from base position (MODEL_MATRIX[3].xz):
	// ~35% calm/still, ~40% slow gentle drift, ~25% soft gust-reactive breeze!
	vec3 inst_p = MODEL_MATRIX[3].xyz;
	vec2 id_cell = floor(inst_p.xz * 1.35);
	vec3 c3a = fract(vec3(id_cell.xyx) * 0.1031); c3a += dot(c3a, c3a.yzx + 33.33);
	float r_id = fract((c3a.x + c3a.y) * c3a.z);
	vec3 c3b = fract(vec3((id_cell + vec2(17.3, 9.7)).xyx) * 0.1031); c3b += dot(c3b, c3b.yzx + 33.33);
	float r_sp = fract((c3b.x + c3b.y) * c3b.z);
	float gust = smoothstep(0.12, 0.92, sin(TIME * 0.42 + inst_p.x * 0.065 + inst_p.z * 0.052) * 0.5 + 0.5);
	float mode_amp = (r_id < 0.35) ? 0.0 : ((r_id < 0.75) ? (0.34 + r_sp * 0.24) : (0.16 + gust * 0.80));
	float spd_i = mix(0.52, 1.12, r_sp);
	float ph = TIME * spd_i + r_id * 6.28318 + inst_p.x * 0.21;
	// Pin ground-based quads strictly motionless at VERTEX.y == 0; allow gentle drift on floating aquatic quads (y~0) and smooth canopy/vine sway on center-pivoted cards!
	float is_flat_float = step(abs(VERTEX.y), 0.008) * step(0.05, abs(VERTEX.x) + abs(VERTEX.z));
	float h_pin = (VERTEX.y < -0.02) ? pow(smoothstep(-0.02, -1.85, VERTEX.y), 1.35) * 0.72 : pow(smoothstep(0.02, 1.85, VERTEX.y), 1.55);
	h_pin = max(h_pin, is_flat_float * 0.55);
	VERTEX.x += sin(ph) * sway_amp * mode_amp * h_pin;
}

void fragment() {
	vec4 tx = texture(tex_alb, UV);
	if (tx.a < 0.42) discard;
	// Subtle magenta/purple chroma-halo suppressor on magenta-keyed sheets (OFF on lotus_hyacinth so lavender & pink petals stay vivid!)
	float purp = max(0.0, min(tx.r, tx.b) - tx.g * 0.92) * suppress_purple;
	tx.rgb = mix(tx.rgb, vec3(tx.g * 0.78, tx.g * 1.06, tx.g * 0.68), clamp(purp * 4.5, 0.0, 0.88));
	float root_ao = mix(0.86, 1.10, clamp(v_local_y * 1.1, 0.0, 1.0));
	float d_nw = length(v_wp.xz + vec2(19.0, 15.0));
	float dj = 1.0 - smoothstep(9.5, 24.5, d_nw);
	vec3 env_tint = mix(vec3(1.01, 1.00, 0.96), vec3(0.78, 0.92, 0.90), dj * 0.56);
	// Subtle organic per-tree foliage hue/warmth variation so neighboring canopies never look like identical clones!
	float tree_var = sin(v_wp.x * 0.21 + v_wp.z * 0.17) * 0.5 + 0.5;
	vec3 var_tint = mix(vec3(0.92, 1.01, 1.01), vec3(1.04, 1.00, 0.89), tree_var);
	// Subtle 1px hand-painted ink silhouette edge crispness so leaves, lotus & water-hyacinth match 2.5D hero/pier linework!
	float ink_edge = 1.0 - smoothstep(0.42, 0.74, tx.a);
	vec3 lit_col = tx.rgb * root_ao * env_tint * var_tint * mix(1.0, 0.48, ink_edge * 0.80);
	ALBEDO = lit_col * bright_boost;
	// Energy-conserving Studio Ghibli backlit leaf softness — fades cleanly at Night so trees NEVER glow neon in the dark!
	float day_lit = clamp(1.0 - u_night_amount * 0.88, 0.08, 1.0);
	EMISSION = lit_col * mix(0.10, 0.06, dj) * day_lit * (1.0 - u_sunset_amount * 0.25);
	ROUGHNESS = 0.88;
}
"""
		_foliage_shared_shader = sh
	var sm := ShaderMaterial.new()
	sm.shader = _foliage_shared_shader
	var fn_a: String = "foliage_tropical_cards.png"
	if sheet_name == "canopy":
		fn_a = "foliage_canopy_bamboo.png"
	elif sheet_name == "bonsai":
		fn_a = "foliage_bonsai_pads.png"
	elif sheet_name == "understory":
		fn_a = "foliage_forest_understory.png"
	elif sheet_name == "river":
		fn_a = "foliage_riverbank_life.png"
	elif sheet_name == "aquatic":
		fn_a = "foliage_aquatic_life.png"
	elif sheet_name == "lotus_hyacinth":
		fn_a = "foliage_lotus_hyacinth.png"
	elif sheet_name == "thai_tropical":
		fn_a = "foliage_thai_tropical_trees.png"
	elif sheet_name == "part2_valley":
		fn_a = "foliage_part2_valley_trees.png"
	elif sheet_name == "grass_variety":
		fn_a = "foliage_grass_variety_9x.png"
	elif sheet_name == "shrub_variety":
		fn_a = "foliage_shrub_variety_6x.png"
	elif sheet_name == "new_trees":
		fn_a = "foliage_new_trees_4x.png"
	sm.set_shader_parameter("tex_alb", _load_tex(fn_a))
	sm.set_shader_parameter("sway_amp", sway_amp)
	sm.set_shader_parameter("bright_boost", 0.96 if sheet_name in ["aquatic", "lotus_hyacinth", "thai_tropical", "part2_valley", "grass_variety", "shrub_variety", "new_trees"] else (1.00 if sheet_name in ["bonsai", "understory", "river"] else 0.96))
	sm.set_shader_parameter("suppress_purple", 0.0 if sheet_name in ["lotus_hyacinth", "part2_valley", "grass_variety", "shrub_variety", "new_trees", "river", "aquatic", "understory"] else 1.0)
	_foliage_mat_cache[cache_k] = sm
	return sm


static func _get_moss_rock_mat() -> ShaderMaterial:
	if _mat_moss_rock != null:
		return _mat_moss_rock
	var is_mob_mr: bool = _is_mobile_lite_env()
	var mr_nrm_u: String = "" if is_mob_mr else "uniform sampler2D tex_rock_n : hint_normal, filter_linear_mipmap, repeat_enable;\nuniform sampler2D tex_moss_n : hint_normal, filter_linear_mipmap, repeat_enable;\n"
	var mr_nrm_f: String = "" if is_mob_mr else "\tvec3 n_r = texture(tex_rock_n, v_wp.xz * sc).rgb;\n\tvec3 n_m = texture(tex_moss_n, v_wp.xz * 0.28).rgb;\n\tNORMAL_MAP = mix(n_r, n_m, moss_mask);\n\tNORMAL_MAP_DEPTH = 0.95;\n"
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode specular_disabled;

uniform sampler2D tex_rock : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_moss : source_color, filter_linear_mipmap, repeat_enable;
""" + mr_nrm_u + """
varying vec3 v_wp;
varying vec3 v_wn;

void vertex() {
	v_wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 an = abs(v_wn);
	vec3 w_tri = pow(an, vec3(4.0));
	w_tri /= max(0.0001, w_tri.x + w_tri.y + w_tri.z);
	float sc = 0.34;
	vec3 rx = texture(tex_rock, v_wp.zy * sc).rgb;
	vec3 ry = texture(tex_rock, v_wp.xz * sc).rgb;
	vec3 rz = texture(tex_rock, v_wp.xy * sc).rgb;
	vec3 rock_c = rx * w_tri.x + ry * w_tri.y + rz * w_tri.z;

	vec3 moss_c = texture(tex_moss, v_wp.xz * 0.28).rgb * vec3(1.06, 1.12, 0.94);
	float noise_m = sin(v_wp.x * 1.9 + cos(v_wp.z * 2.1)) * 0.10;
	float moss_mask = smoothstep(0.46, 0.76, v_wn.y + noise_m);
	float base_ao = smoothstep(-0.25, 0.45, v_wp.y);
	vec3 col = mix(rock_c, moss_c, moss_mask * 0.88) * mix(0.76, 1.0, base_ao);

	float d_nw = length(v_wp.xz + vec2(19.0, 15.0));
	float dj = 1.0 - smoothstep(9.5, 24.5, d_nw);
	col *= mix(vec3(1.0), vec3(0.66, 0.78, 0.76), dj * 0.68);

	ALBEDO = col;
""" + mr_nrm_f + """	ROUGHNESS = 0.90;
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	sm.set_shader_parameter("tex_rock", _load_tex("rock_mossy_cliff.png"))
	sm.set_shader_parameter("tex_moss", _load_tex("ground_jungle_moss.png"))
	if not is_mob_mr:
		sm.set_shader_parameter("tex_rock_n", _load_tex("rock_mossy_cliff_normal.png"))
		sm.set_shader_parameter("tex_moss_n", _load_tex("ground_jungle_moss_normal.png"))
	_mat_moss_rock = sm
	return sm


static func _get_sandstone_mat() -> ShaderMaterial:
	if _mat_sandstone != null:
		return _mat_sandstone
	var is_mob_ss: bool = _is_mobile_lite_env()
	var ss_nrm_u: String = "" if is_mob_ss else "uniform sampler2D tex_stone_n : hint_normal, filter_linear_mipmap, repeat_enable;\n"
	var ss_nrm_f: String = "" if is_mob_ss else "\tvec3 nrm = texture(tex_stone_n, ux).rgb * blend.x + texture(tex_stone_n, uy).rgb * blend.y + texture(tex_stone_n, uz).rgb * blend.z;\n\tNORMAL_MAP = nrm;\n\tNORMAL_MAP_DEPTH = 0.82;\n"
	var ss_rm: String = "render_mode specular_disabled;\n" if is_mob_ss else ""
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
""" + ss_rm + """uniform sampler2D tex_stone : source_color, filter_linear_mipmap, repeat_enable;
""" + ss_nrm_u + """varying vec3 v_wp;
varying vec3 v_wn;
void vertex() {
	v_wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec3 blend = pow(abs(v_wn), vec3(4.0));
	blend /= max(0.0001, blend.x + blend.y + blend.z);
	vec2 ux = v_wp.zy * 0.32;
	vec2 uy = v_wp.xz * 0.32;
	vec2 uz = v_wp.xy * 0.32;
	vec3 alb = texture(tex_stone, ux).rgb * blend.x + texture(tex_stone, uy).rgb * blend.y + texture(tex_stone, uz).rgb * blend.z;
	// Automatic Dark-Jungle cool-olive harmonization so Dark Jungle arena pillars match the Rift Temple Gate!
	float d_nw = length(v_wp.xz + vec2(19.0, 15.0));
	float dj = 1.0 - smoothstep(9.5, 24.5, d_nw);
	vec3 tint = mix(vec3(0.84, 0.83, 0.78), vec3(0.68, 0.75, 0.74), dj * 0.82);
	ALBEDO = alb * tint;
""" + ss_nrm_f + """	ROUGHNESS = 0.90;
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	sm.set_shader_parameter("tex_stone", _load_tex("stone_temple_sandstone.png"))
	if not is_mob_ss:
		sm.set_shader_parameter("tex_stone_n", _load_tex("stone_temple_sandstone_normal.png"))
		sm.next_pass = RigLoader._get_building_outline_pass(0.008, Color(0.12, 0.11, 0.10, 1.0))
	_mat_sandstone = sm
	return sm


static func _get_wood_mat(dark: bool = false) -> StandardMaterial3D:
	## Authentic Hand-Painted Weathered Harbor Wood Planks (1-tap UV on Mobile instead of 6-tap triplanar+normal!)
	if not dark and _mat_wood_plank != null:
		return _mat_wood_plank
	if dark and _mat_wood_dark != null:
		return _mat_wood_dark
	var is_mob_w: bool = _is_mobile_lite_env()
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.60, 0.54, 0.46) if dark else Color(0.84, 0.78, 0.70)
	m.albedo_texture = _load_tex("wood_pier_planks.png")
	if not is_mob_w:
		m.normal_enabled = true
		m.normal_texture = _load_tex("wood_pier_planks_normal.png")
		m.normal_scale = 0.85
		m.uv1_triplanar = true
		m.uv1_scale = Vector3(0.28, 0.28, 0.28)
		m.next_pass = RigLoader._get_building_outline_pass(0.008, Color(0.14, 0.10, 0.07, 1.0))
	else:
		m.uv1_scale = Vector3(0.55, 0.55, 0.55)
	m.roughness = 0.86
	if dark:
		_mat_wood_dark = m
	else:
		_mat_wood_plank = m
	return m


static func _get_bark_style_mat(style: int = 0) -> ShaderMaterial:
	## 4 Distinct Seamless Studio Ghibli Tree Bark Styles (zero copy-paste trunks!):
	##   0 = Warm Soft Rainforest Bark (regular canopy trees, golden highland, log bench)
	##   1 = Pale Silver-Birch / Karst Bark (silver karst pine bonsai, blossoming bonsai, jade canopy)
	##   2 = Ringed Coconut & Palm Bark (3D curved coconut palms & tropical tree-fern palms)
	##   3 = Deep Mossy Ancient & Mangrove Bark (stilt-root mangroves, ancient banyan-bonsai & giant jungle trees)
	var sk: int = clampi(style, 0, 3)
	if _bark_style_cache.has(sk):
		return _bark_style_cache[sk] as ShaderMaterial
	if _bark_shared_shader == null:
		var sh := Shader.new()
		sh.code = """
shader_type spatial;
render_mode specular_disabled;

uniform sampler2D tex_bark : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_bark_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec3 tint_col = vec3(0.92, 0.86, 0.78);
uniform vec2 uv_scale = vec2(1.0, 1.0);
uniform float nrm_depth = 0.45;

varying vec3 v_wp;
varying vec3 v_wn;
varying float v_ly;

void vertex() {
	v_wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_ly = (UV2.y > 0.5) ? UV2.x : VERTEX.y;
}

void fragment() {
	vec2 buv = UV * uv_scale;
	vec3 bk = texture(tex_bark, buv).rgb * tint_col;
	// Ground-base root mossy blend so roots & lower trunks merge organically into dark forest earth!
	float base_m = 1.0 - smoothstep(-0.1, 1.35, v_ly);
	float up_moss = smoothstep(0.45, 0.85, v_wn.y) * (1.0 - smoothstep(0.0, 2.0, v_ly));
	bk = mix(bk, bk * vec3(0.70, 0.76, 0.64), base_m * 0.44);
	bk = mix(bk, vec3(0.24, 0.38, 0.20), up_moss * 0.36);
	// Dark-jungle cool emerald-teal ambient harmonization (never glowing bright orange in dark woods!)
	float d_nw = length(v_wp.xz + vec2(19.0, 15.0));
	float dj = 1.0 - smoothstep(9.5, 24.5, d_nw);
	bk *= mix(vec3(1.0), vec3(0.70, 0.82, 0.80), dj * 0.72);
	ALBEDO = bk;
	NORMAL_MAP = texture(tex_bark_n, buv).rgb;
	NORMAL_MAP_DEPTH = nrm_depth;
	ROUGHNESS = 0.93;
}
"""
		_bark_shared_shader = sh
	var sm := ShaderMaterial.new()
	sm.shader = _bark_shared_shader
	if sk == 1:
		sm.set_shader_parameter("tex_bark", _load_tex("tree_bark_silver_birch.png"))
		sm.set_shader_parameter("tex_bark_n", _load_tex("tree_bark_silver_birch_normal.png"))
		sm.set_shader_parameter("tint_col", Vector3(0.76, 0.78, 0.80))
		sm.set_shader_parameter("uv_scale", Vector2(1.0, 1.35))
		sm.set_shader_parameter("nrm_depth", 0.52)
	elif sk == 2:
		sm.set_shader_parameter("tex_bark", _load_tex("tree_bark_palm_ringed.png"))
		sm.set_shader_parameter("tex_bark_n", _load_tex("tree_bark_palm_ringed_normal.png"))
		sm.set_shader_parameter("tint_col", Vector3(0.96, 0.90, 0.80))
		sm.set_shader_parameter("uv_scale", Vector2(1.0, 1.45))
		sm.set_shader_parameter("nrm_depth", 0.52)
	elif sk == 3:
		sm.set_shader_parameter("tex_bark", _load_tex("tree_bark_mossy_ancient.png"))
		sm.set_shader_parameter("tex_bark_n", _load_tex("tree_bark_mossy_ancient_normal.png"))
		sm.set_shader_parameter("tint_col", Vector3(0.96, 0.92, 0.86))
		sm.set_shader_parameter("uv_scale", Vector2(1.0, 1.15))
		sm.set_shader_parameter("nrm_depth", 0.56)
	else:
		sm.set_shader_parameter("tex_bark", _load_tex("tree_bark_warm_soft.png"))
		sm.set_shader_parameter("tex_bark_n", _load_tex("tree_bark_warm_soft_normal.png"))
		sm.set_shader_parameter("tint_col", Vector3(0.90, 0.84, 0.76))
		sm.set_shader_parameter("uv_scale", Vector2(1.0, 1.0))
		sm.set_shader_parameter("nrm_depth", 0.42)
	if not _is_mobile_lite_env():
		sm.next_pass = RigLoader._get_building_outline_pass(0.007, Color(0.12, 0.10, 0.08, 1.0))
	_bark_style_cache[sk] = sm
	return sm


static func _get_bark_mat(is_silver: bool = false) -> ShaderMaterial:
	return _get_bark_style_mat(1 if is_silver else 0)


static func _get_burlap_mat() -> Material:
	if _mat_burlap_sack != null:
		return _mat_burlap_sack
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode specular_disabled;
varying vec3 v_wn;
void vertex() { v_wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz); }
void fragment() {
	float weave = sin(UV.x * 95.0) * 0.045 + sin(UV.y * 95.0) * 0.045;
	float fold = sin(UV.y * 18.0 + sin(UV.x * 12.0) * 1.4) * 0.05;
	vec3 col = vec3(0.64, 0.52, 0.36) + vec3(weave + fold);
	col *= mix(0.76, 1.04, clamp(v_wn.y * 0.5 + 0.5, 0.0, 1.0));
	ALBEDO = col;
	ROUGHNESS = 0.96;
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	if not _is_mobile_lite_env():
		sm.next_pass = RigLoader._get_building_outline_pass(0.007, Color(0.16, 0.12, 0.08, 1.0))
	_mat_burlap_sack = sm
	return sm


static func _get_canvas_mat() -> ShaderMaterial:
	## Warm Painterly Woven Explorer Canvas Shader (woven cloth grain + soft subsurface sunlight -> ZERO jagged flat-white shadow teeth!)
	if _mat_canvas_tent != null:
		return _mat_canvas_tent
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_disabled, specular_disabled;

varying vec3 v_wp;
varying vec3 v_wn;

void vertex() {
	v_wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

uniform float u_night_amount = 0.0;

void fragment() {
	// Subtle hand-painted woven linen/canvas grain + warm stitched seam stripes!
	float weave = sin(UV.x * 110.0) * 0.018 + sin(UV.y * 110.0) * 0.018;
	float stripe = smoothstep(0.45, 0.50, abs(fract(UV.x * 4.0) - 0.5)) * 0.06;
	float edge_hem = smoothstep(0.44, 0.49, abs(UV.y - 0.5)) * 0.10;
	vec3 base_c = vec3(0.84, 0.77, 0.63) + vec3(weave) - vec3(stripe + edge_hem);
	// Soft warm ochre shading across roof slope
	float top_l = clamp(v_wn.y * 0.5 + 0.5, 0.0, 1.0);
	vec3 col = base_c * mix(vec3(0.80, 0.78, 0.74), vec3(1.00, 0.97, 0.91), top_l);
	ALBEDO = col;
	// Gentle Studio Ghibli sunlight translucency through canvas — dims at Night so tent never glows in the dark!
	EMISSION = col * 0.13 * (1.0 - u_night_amount * 0.88);
	ROUGHNESS = 0.94;
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	if not _is_mobile_lite_env():
		sm.next_pass = RigLoader._get_building_outline_pass(0.007, Color(0.18, 0.14, 0.10, 1.0))
	_mat_canvas_tent = sm
	return sm


static func _get_heartwood_cap_mat() -> StandardMaterial3D:
	if _mat_heartwood_cap != null:
		return _mat_heartwood_cap
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.78, 0.62, 0.42)
	m.albedo_texture = _load_tex("wood_pier_planks.png")
	m.emission_enabled = true
	m.emission = Color(0.24, 0.18, 0.12)
	m.emission_energy_multiplier = 0.12
	m.roughness = 0.90
	_mat_heartwood_cap = m
	return m


static func sync_time_weather_materials(sunset_w: float, night_w: float, rain_w: float) -> void:
	## Synchronizes smooth Sunset/Night/Rain lighting across ALL cached foliage, canvas tent & heartwood materials!
	for k in _foliage_mat_cache.keys():
		var fm := _foliage_mat_cache[k] as ShaderMaterial
		if fm != null:
			fm.set_shader_parameter("u_night_amount", night_w)
			fm.set_shader_parameter("u_sunset_amount", sunset_w)
	if _mat_canvas_tent != null:
		_mat_canvas_tent.set_shader_parameter("u_night_amount", night_w)
	if _mat_heartwood_cap != null:
		_mat_heartwood_cap.emission_energy_multiplier = lerpf(0.12, 0.02, night_w)
	if _mat_rain_streak != null:
		_mat_rain_streak.set_shader_parameter("u_night_amount", night_w)
	if _mat_water_ring != null:
		_mat_water_ring.set_shader_parameter("u_night_amount", night_w)
	if _mat_campfire_smoke != null:
		_mat_campfire_smoke.set_shader_parameter("u_night_amount", night_w)
		_mat_campfire_smoke.set_shader_parameter("u_sunset_amount", sunset_w)
	var _unused: float = rain_w


static func _get_root_mound_mat() -> ShaderMaterial:
	## Real Organic Mossy Forest Soil Mound nestled beneath flared trunks & exposed roots (blends seamlessly into ground!)
	if _mat_root_mound != null:
		return _mat_root_mound
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode specular_disabled;

uniform sampler2D tex_litter : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_litter_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_moss : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_moss_n : hint_normal, filter_linear_mipmap, repeat_enable;

varying vec3 v_wp;
varying vec3 v_wn;

void vertex() {
	v_wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 w = v_wp.xz;
	vec3 c_lit = texture(tex_litter, w * 0.32).rgb;
	vec3 c_mos = texture(tex_moss, w * 0.28).rgb;
	float top_m = smoothstep(0.55, 0.90, v_wn.y);
	float d_nw = length(w + vec2(19.0, 15.0));
	float dj = 1.0 - smoothstep(9.5, 24.5, d_nw);
	vec3 col = mix(c_lit * 0.88, c_mos * 0.96, top_m * (1.0 - dj * 0.55));
	col *= mix(vec3(0.95, 0.98, 0.90), vec3(0.66, 0.78, 0.76), dj * 0.65);
	ALBEDO = col;
	NORMAL_MAP = mix(texture(tex_litter_n, w * 0.32).rgb, texture(tex_moss_n, w * 0.28).rgb, top_m);
	NORMAL_MAP_DEPTH = 0.85;
	ROUGHNESS = 0.95;
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	sm.set_shader_parameter("tex_litter", _load_tex("ground_dark_jungle_litter.png"))
	sm.set_shader_parameter("tex_litter_n", _load_tex("ground_dark_jungle_litter_normal.png"))
	sm.set_shader_parameter("tex_moss", _load_tex("ground_jungle_moss.png"))
	sm.set_shader_parameter("tex_moss_n", _load_tex("ground_jungle_moss_normal.png"))
	_mat_root_mound = sm
	return sm


static func _get_root_ao_mat() -> ShaderMaterial:
	if _mat_root_ao != null:
		return _mat_root_ao
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, unshaded;
void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float t = 1.0 - smoothstep(0.08, 1.0, r);
	float al = t * t * 0.44;
	ALBEDO = vec3(0.04, 0.06, 0.04);
	ALPHA = al;
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	_mat_root_ao = sm
	return sm


static func _add_tree_earth_mound_and_ferns(holder: Node3D, world_pos: Vector3, mound_r: float, mound_h: float, rng: RandomNumberGenerator, add_ferns: bool = true) -> void:
	## Soft Ground-Contact AO Collar + Cozy Side-Trunk Ferns & Berry Shrubs (NO chunky 3D pillow mound -> exposes natural sculpted roots cleanly!)
	# 1. Soft dark ground-contact AO shadow collar hugging the real terrain right under the flared roots (batched into 1 GPU MultiMesh!)
	if _batch_active:
		_queue_shadow(world_pos, mound_r * 2.25)
	else:
		var ao_mi := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(mound_r * 2.25, mound_r * 2.25)
		ao_mi.mesh = pm
		ao_mi.position.y = 0.04
		ao_mi.material_override = _get_root_ao_mat()
		ao_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(ao_mi)

	# 2. Cozy Lush Side-Trunk Berry/Blossom Shrub & Painted Ferns hugging the tree base naturally (respecting highway clearance!)
	if add_ferns:
		var side_sgn: float = 1.0 if (rng.randf() < 0.5) else -1.0
		var sx: float = side_sgn * mound_r * 0.72
		var sz: float = -side_sgn * mound_r * 0.48
		if ChunkData.dist_to_highway(world_pos.x + sx, world_pos.z + sz) >= 4.2:
			var sy: float = ChunkData.sample_terrain_y(world_pos.x + sx, world_pos.z + sz) - world_pos.y
			build_forest_prop(holder, Vector3(sx, sy - 0.02, sz), 1, clampf(mound_r * 0.60, 0.65, 1.00))
		var fa: float = rng.randf_range(0.3, 2.4)
		var fr: float = mound_r * 0.64
		var fx: float = cos(fa) * fr
		var fz: float = sin(fa) * fr
		if ChunkData.dist_to_highway(world_pos.x + fx, world_pos.z + fz) >= 4.2:
			var fy: float = ChunkData.sample_terrain_y(world_pos.x + fx, world_pos.z + fz) - world_pos.y + mound_h * 0.08
			build_painted_foliage_bush(holder, Vector3(fx, fy, fz), 2, rng.randf_range(0.48, 0.66), 1)


static func build_chunk_terrain(parent: Node3D, chunk_maps: Dictionary) -> Dictionary:
	## 24-TILE FRUSTUM-CULLABLE MACRO-MICRO TERRAIN (6x4 grid of 28x30 indexed tiles = ZERO seams + ~88% vertex culling!)
	var grid_x: int = 168
	var grid_z: int = 120
	var span_x: float = ChunkData.CHUNK_SIZE_X
	var span_z: float = ChunkData.CHUNK_SIZE
	var cx: float = ChunkData.CHUNK_CENTER_X

	var pts: Array = []
	for iz in range(grid_z + 1):
		var row: Array[Vector3] = []
		var wz: float = (float(iz) / float(grid_z) - 0.5) * span_z
		for ix in range(grid_x + 1):
			var wx: float = cx + (float(ix) / float(grid_x) - 0.5) * span_x
			row.append(Vector3(wx, ChunkData.sample_terrain_y(wx, wz), wz))
		pts.append(row)
	# Share the EXACT rendered vertex heights with ChunkData so hero/NPC feet sit precisely on the visible triangles!
	var gm_h := PackedFloat32Array()
	gm_h.resize((grid_x + 1) * (grid_z + 1))
	for iz2 in range(grid_z + 1):
		for ix2 in range(grid_x + 1):
			gm_h[iz2 * (grid_x + 1) + ix2] = (pts[iz2][ix2] as Vector3).y
	ChunkData.set_ground_mesh_cache(gm_h, grid_x, grid_z, cx - span_x * 0.5, -span_z * 0.5, span_x / float(grid_x), span_z / float(grid_z))

	# Precompute seamless analytical central-difference normals across full grid so all 24 tile borders have ZERO lighting seams!
	var nrms: Array = []
	for iz_n in range(grid_z + 1):
		var nrow: Array[Vector3] = []
		var iz0: int = maxi(0, iz_n - 1)
		var iz1: int = mini(grid_z, iz_n + 1)
		for ix_n in range(grid_x + 1):
			var ix0: int = maxi(0, ix_n - 1)
			var ix1: int = mini(grid_x, ix_n + 1)
			var dx_v: Vector3 = (pts[iz_n][ix1] as Vector3) - (pts[iz_n][ix0] as Vector3)
			var dz_v: Vector3 = (pts[iz1][ix_n] as Vector3) - (pts[iz0][ix_n] as Vector3)
			var n_v: Vector3 = dz_v.cross(dx_v)
			if n_v.y < 0.0:
				n_v = -n_v
			nrow.append(n_v.normalized() if n_v.length_squared() > 0.000001 else Vector3.UP)
		nrms.append(nrow)

	var is_mob_ter_sh: bool = _is_mobile_lite_env()
	var ter_rm_snip: String = "render_mode specular_disabled;\n" if is_mob_ter_sh else ""
	var sample_alb_fn: String = """
vec3 sample_layer_alb(float layer_idx, vec2 uv, float cell_scale, vec2 d_ux, vec2 d_uy) {
	return textureGrad(tex_albedo_arr, vec3(uv, layer_idx), d_ux, d_uy).rgb;
}
""" if is_mob_ter_sh else """
// Fast 2x2 Stochastic Voronoi Texture Bombing with explicit textureGrad (or 1-fetch fast path on LOW_MOBILE!)
vec3 sample_layer_alb(float layer_idx, vec2 uv, float cell_scale, vec2 d_ux, vec2 d_uy) {
	if (u_stochastic_enabled < 0.5) {
		return textureGrad(tex_albedo_arr, vec3(uv, layer_idx), d_ux, d_uy).rgb;
	}
	vec2 p = uv * cell_scale;
	vec2 ip = floor(p);
	vec2 fp = fract(p);
	vec3 acc = vec3(0.0);
	float wt = 0.0;
	for (int j = 0; j <= 1; j++) {
		for (int i = 0; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec4 h = hash4(ip + g);
			vec2 d = g - fp + (h.xy - 0.5) * 0.48;
			float w = exp(-4.6 * dot(d, d));
			float ang = h.z * 6.2831853;
			float ca = cos(ang); float sa = sin(ang);
			mat2 rot = mat2(vec2(ca, -sa), vec2(sa, ca));
			vec2 ruv = rot * (uv - (ip + g) / cell_scale) + h.zw;
			acc += w * textureGrad(tex_albedo_arr, vec3(ruv, layer_idx), rot * d_ux, rot * d_uy).rgb;
			wt += w;
		}
	}
	return acc / max(0.0001, wt);
}
"""
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
""" + ter_rm_snip + """
// 4-Sampler WebGL2/GLES3/Intel-HD-4000 Safe Terrain Architecture (was 14 samplers > 16 hardware limit with Godot shadows!)
// Layer order: 0=meadow, 1=moss, 2=litter, 3=road, 4=stone, 5=cliff
uniform sampler2D tex_splat : filter_linear, repeat_disable;
uniform sampler2D tex_macro : filter_linear, repeat_disable;
uniform sampler2DArray tex_albedo_arr : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2DArray tex_normal_arr : hint_normal, filter_linear_mipmap, repeat_enable;

uniform vec3 u_hero_pos = vec3(0.0, 0.0, 0.0);
uniform float u_rain_amount = 0.0;
uniform float u_sunset_amount = 0.0;
uniform float u_night_amount = 0.0;
uniform float u_stochastic_enabled = 1.0;

varying vec3 v_wp;
varying vec3 v_wn;

vec4 hash4(vec2 p) {
	return fract(sin(vec4(
		1.0 + dot(p, vec2(37.0, 17.0)),
		2.0 + dot(p, vec2(11.0, 47.0)),
		3.0 + dot(p, vec2(41.0, 29.0)),
		4.0 + dot(p, vec2(23.0, 31.0))
	)) * 103.7);
}
""" + sample_alb_fn + """
vec3 sample_layer_nrm(float layer_idx, vec2 uv, vec2 d_ux, vec2 d_uy) {
	return textureGrad(tex_normal_arr, vec3(uv, layer_idx), d_ux, d_uy).rgb;
}

void vertex() {
	v_wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 w = v_wp.xz;
	float slope = clamp(1.0 - v_wn.y, 0.0, 1.0);
	// Compute screen-space derivatives ONCE outside branches so textureGrad has ZERO mipmap seam lines on Adreno/Mali/Apple!
	vec2 dx_w = dFdx(w);
	vec2 dy_w = dFdy(w);
	vec2 w_xy = v_wp.xy;
	vec2 w_zy = v_wp.zy;
	vec2 dx_xy = dFdx(w_xy);
	vec2 dy_xy = dFdy(w_xy);
	vec2 dx_zy = dFdx(w_zy);
	vec2 dy_zy = dFdy(w_zy);

	vec4 sp = texture(tex_splat, UV);
	vec4 mc = texture(tex_macro, UV);
	float canopy_light = mc.r;
	float puddle_m = clamp(mc.g + u_rain_amount * 0.46, 0.0, 1.0);
	float baked_ao = mc.b;
	float warmth = mc.a;

	// Large-scale organic biome patch mask mixing 3 COMPLETELY DIFFERENT hand-painted ground patterns!
	float patch_n1 = sin(w.x * 0.14 + cos(w.y * 0.17) * 1.4) * 0.5 + 0.5;
	float patch_n2 = cos(w.x * 0.26 - w.y * 0.21 + 1.2) * 0.5 + 0.5;
	float meadow_w = smoothstep(0.26, 0.74, patch_n1 * 0.65 + patch_n2 * 0.35 + warmth * 0.28) * smoothstep(0.55, 0.88, canopy_light);
	float litter_w = clamp((1.0 - smoothstep(0.58, 0.90, canopy_light)) * 0.88 + (1.0 - patch_n1) * 0.14, 0.0, 1.0);

	// Branch-Gated textureGrad Stochastic Voronoi Anti-Tiling (60 FPS + ZERO dotted seam artifacts!)
	vec3 c_grass = vec3(0.26, 0.42, 0.20);
	if (sp.r > 0.02) {
		vec3 c_moss = (meadow_w < 0.98 && litter_w < 0.98) ? sample_layer_alb(1.0, w * 0.17, 1.05, dx_w * 0.17, dy_w * 0.17) : vec3(0.24, 0.42, 0.18);
		vec3 c_meadow = (meadow_w > 0.02 && litter_w < 0.98) ? sample_layer_alb(0.0, w * 0.16, 0.95, dx_w * 0.16, dy_w * 0.16) : c_moss;
		c_grass = mix(c_moss, c_meadow, meadow_w);
		if (litter_w > 0.02) {
			vec3 c_litter = sample_layer_alb(2.0, w * 0.18, 1.00, dx_w * 0.18, dy_w * 0.18);
			// Lift dark leaf-litter brightness slightly so rich moss/leaves remain clearly visible in Dark Jungle!
			c_grass = mix(c_grass, c_litter * vec3(1.16, 1.22, 1.14), litter_w * 0.80);
		}
		c_grass *= mix(vec3(0.86, 0.96, 0.92), vec3(0.95, 0.95, 0.85), warmth * 0.7 + patch_n2 * 0.3);
	}

	vec3 c_road  = (sp.g > 0.02) ? (sample_layer_alb(3.0, w * 0.20, 0.85, dx_w * 0.20, dy_w * 0.20) * vec3(0.82, 0.80, 0.74)) : vec3(0.50);
	vec3 c_stone = (sp.b > 0.02) ? (textureGrad(tex_albedo_arr, vec3(w * 0.23, 4.0), dx_w * 0.23, dy_w * 0.23).rgb * vec3(0.80, 0.79, 0.76)) : vec3(0.55);
	// Triplanar Cliff Projection (eliminates vertical UV smearing on steep 8m cliffs with ZERO extra cost on flat grass!)
	vec3 c_cliff = vec3(0.45);
	vec3 tri_w = vec3(0.0, 1.0, 0.0);
	if (sp.a > 0.02 || slope > 0.08) {
		if (slope > 0.10) {
			vec3 aw = pow(abs(v_wn), vec3(3.0));
			tri_w = aw / max(aw.x + aw.y + aw.z, 0.0001);
			vec3 cf_top = (tri_w.y > 0.02) ? sample_layer_alb(5.0, w * 0.17, 0.90, dx_w * 0.17, dy_w * 0.17) : vec3(0.45);
			vec3 cf_xy  = (tri_w.z > 0.02) ? textureGrad(tex_albedo_arr, vec3(w_xy * 0.19, 5.0), dx_xy * 0.19, dy_xy * 0.19).rgb : cf_top;
			vec3 cf_zy  = (tri_w.x > 0.02) ? textureGrad(tex_albedo_arr, vec3(w_zy * 0.19, 5.0), dx_zy * 0.19, dy_zy * 0.19).rgb : cf_top;
			c_cliff = (cf_zy * tri_w.x + cf_top * tri_w.y + cf_xy * tri_w.z) * vec3(0.84, 0.86, 0.88);
		} else {
			c_cliff = sample_layer_alb(5.0, w * 0.17, 0.90, dx_w * 0.17, dy_w * 0.17) * vec3(0.84, 0.86, 0.88);
		}
	}

	// Height-Blend Splatting: stepping stones & plaza tiles punch cleanly through grass crevices!
	float h_g = dot(c_grass, vec3(0.3, 0.6, 0.1)) + sp.r * 1.15;
	float h_r = dot(c_road,  vec3(0.4, 0.4, 0.2)) + sp.g * 1.25;
	float h_s = dot(c_stone, vec3(0.4, 0.4, 0.2)) + sp.b * 1.28;
	float h_a = dot(c_cliff, vec3(0.35, 0.40, 0.25)) + sp.a * 1.10;
	float ma = max(max(h_g, h_r), max(h_s, h_a)) - 0.16;
	float bg = max(h_g - ma, 0.0) * sp.r;
	float br = max(h_r - ma, 0.0) * sp.g;
	float bs = max(h_s - ma, 0.0) * sp.b;
	float ba = max(h_a - ma, 0.0) * sp.a;
	float bsum = max(0.0001, bg + br + bs + ba);
	bg /= bsum; br /= bsum; bs /= bsum; ba /= bsum;

	vec3 shore_col = mix(c_cliff * vec3(0.72, 0.75, 0.66), vec3(0.28, 0.30, 0.22), 0.35);
	vec3 alb = c_grass * bg + c_road * br + c_stone * bs + shore_col * ba;

	// Branch-gated explicit-gradient normal map sampling (ZERO divergent mipmap seam artifacts on Adreno/Mali/Apple!)
	float rock_sl = smoothstep(0.08, 0.21, slope);
	vec3 n_g = vec3(0.5, 0.5, 1.0);
	if (bg > 0.02) {
		vec3 nm_m = (meadow_w < 0.98 && litter_w < 0.98) ? sample_layer_nrm(1.0, w * 0.17, dx_w * 0.17, dy_w * 0.17) : vec3(0.5, 0.5, 1.0);
		vec3 nm_md = (meadow_w > 0.02 && litter_w < 0.98) ? sample_layer_nrm(0.0, w * 0.16, dx_w * 0.16, dy_w * 0.16) : nm_m;
		n_g = mix(nm_m, nm_md, meadow_w);
		if (litter_w > 0.02) {
			n_g = mix(n_g, sample_layer_nrm(2.0, w * 0.18, dx_w * 0.18, dy_w * 0.18), litter_w * 0.80);
		}
	}
	vec3 n_r = (br > 0.02) ? sample_layer_nrm(3.0, w * 0.20, dx_w * 0.20, dy_w * 0.20) : vec3(0.5, 0.5, 1.0);
	vec3 n_s = (bs > 0.02) ? sample_layer_nrm(4.0, w * 0.23, dx_w * 0.23, dy_w * 0.23) : vec3(0.5, 0.5, 1.0);
	vec3 n_c = vec3(0.5, 0.5, 1.0);
	if (ba > 0.02 || rock_sl > 0.02) {
		if (slope > 0.10) {
			vec3 nc_top = (tri_w.y > 0.02) ? sample_layer_nrm(5.0, w * 0.17, dx_w * 0.17, dy_w * 0.17) : vec3(0.5, 0.5, 1.0);
			vec3 nc_xy  = (tri_w.z > 0.02) ? sample_layer_nrm(5.0, w_xy * 0.19, dx_xy * 0.19, dy_xy * 0.19) : nc_top;
			vec3 nc_zy  = (tri_w.x > 0.02) ? sample_layer_nrm(5.0, w_zy * 0.19, dx_zy * 0.19, dy_zy * 0.19) : nc_top;
			n_c = normalize((nc_zy * 2.0 - 1.0) * tri_w.x + (nc_top * 2.0 - 1.0) * tri_w.y + (nc_xy * 2.0 - 1.0) * tri_w.z) * 0.5 + 0.5;
		} else {
			n_c = sample_layer_nrm(5.0, w * 0.17, dx_w * 0.17, dy_w * 0.17);
		}
	}
	vec3 n_ts = normalize((n_g * 2.0 - 1.0) * bg + (n_r * 2.0 - 1.0) * br + (n_s * 2.0 - 1.0) * bs + (n_c * 2.0 - 1.0) * ba);
	vec3 nrm = n_ts * 0.5 + 0.5;

	// Steep slope automatically reveals high-contrast dark slate-moss mountain cliff rock (0.1s walkable vs cliff readability!)
	float steep_dark = smoothstep(0.24, 0.55, slope);
	vec3 cliff_tint = mix(vec3(0.82, 0.86, 0.82), vec3(0.46, 0.50, 0.55), steep_dark);
	alb = mix(alb, c_cliff * cliff_tint, rock_sl * 0.96);
	nrm = mix(nrm, n_c, rock_sl * 0.94);

	// Natural Wet-Pebble Shoreline Band & Rich Emerald Submerged Riverbed (NEVER pitch-black crush!)
	float wet_shore = 1.0 - smoothstep(-0.34, 0.22, v_wp.y);
	float submerge_bed = 1.0 - smoothstep(-0.95, -0.04, v_wp.y);
	alb *= mix(1.0, 0.68, wet_shore * 0.72);
	alb = mix(alb, mix(alb * vec3(0.70, 0.92, 0.88), vec3(0.08, 0.26, 0.30), 0.42), submerge_bed * 0.70);

	// Animated Dappled Canopy Leaf Shadows drifting gently across the sunlit forest!
	float dap1 = sin(w.x * 0.36 + TIME * 0.24 + cos(w.y * 0.31)) * 0.5 + 0.5;
	float dap2 = sin(w.x * 0.72 - w.y * 0.66 - TIME * 0.18) * 0.5 + 0.5;
	float dapple_sh = mix(0.88, 1.09, dap1 * 0.65 + dap2 * 0.35);

	// Macro Deep-Jungle Cool Ghibli Emerald-Teal Twilight (richly legible — NEVER pitch-black crush!)
	vec3 shade_col = mix(vec3(0.68, 0.88, 0.88), vec3(1.04, 1.01, 0.95), canopy_light);
	alb *= shade_col * mix(0.84, 1.0, canopy_light) * dapple_sh * baked_ao;
	// Subtle emerald-blue forest floor ambient bounce in Deep Jungle — dims cleanly at Night so floor never glows!
	float dark_j_fac = 1.0 - smoothstep(0.55, 0.92, canopy_light);
	float night_dim = clamp(1.0 - u_night_amount * 0.84, 0.12, 1.0);
	vec3 dj_bounce = alb * vec3(0.16, 0.30, 0.32) * dark_j_fac * night_dim;

	// Translucent Glossy Rainforest Rain Puddles + Concentric Raindrop Splash Rings + Live Hero Footstep Ripples!
	float in_pud = smoothstep(0.30, 0.76, puddle_m) * (1.0 - rock_sl) * (1.0 - wet_shore);
	float damp_ring = smoothstep(0.10, 0.52, puddle_m) * (1.0 - in_pud * 0.75) * (1.0 - rock_sl);
	alb *= mix(1.0, 0.66, damp_ring);
	float step_rip = 0.0;
	float drop_ring = 0.0;
	if (in_pud > 0.01) {
		float d_hero = length(w - u_hero_pos.xz);
		if (d_hero < 2.3) {
			step_rip = pow(max(0.0, sin(d_hero * 13.0 - TIME * 8.5)), 3.0) * exp(-d_hero * 1.35) * 0.65;
		}
		// Concentric Raindrop Splash Ripples across puddles ONLY when Rain Mode is ON!
		if (u_rain_amount > 0.01) {
			vec2 rp_cell = floor(w * 0.95);
			vec2 rp_frac = fract(w * 0.95) - 0.5;
			vec4 rh = hash4(rp_cell);
			float r_age = fract(TIME * 1.35 + rh.x);
			float r_dist = length(rp_frac - (rh.yz - 0.5) * 0.45);
			float dr_p = (r_dist - r_age * 0.42) * 26.0;
			drop_ring = exp(-(dr_p * dr_p)) * (1.0 - r_age) * u_rain_amount;
		}
	}
	// Keep puddles subtle damp stone on sunny days; turn glossy sky-mirror with raindrop rings when [R] Rain Mode is ON!
	float pud_vis = mix(0.32, 0.90, u_rain_amount);
	vec3 sky_refl = mix(vec3(0.18, 0.30, 0.36), vec3(0.38, 0.54, 0.64), u_rain_amount);
	sky_refl = mix(sky_refl, vec3(0.56, 0.38, 0.32), u_sunset_amount * 0.55);
	sky_refl = mix(sky_refl, vec3(0.08, 0.14, 0.26), u_night_amount * 0.82);
	vec3 pud_col = mix(alb * 0.52, sky_refl, mix(0.28, 0.68, u_rain_amount)) + vec3(0.38, 0.56, 0.60) * night_dim * (step_rip * 0.85 + drop_ring * 0.90);
	alb = mix(alb, pud_col, in_pud * pud_vis);
	nrm = mix(nrm, vec3(0.5 + drop_ring * 0.14, 0.5 + step_rip * 0.14, 1.0), in_pud * 0.90);

	ALBEDO = alb;
	EMISSION = dj_bounce + sky_refl * in_pud * (0.03 + u_rain_amount * 0.18) * night_dim + vec3(0.42, 0.62, 0.72) * drop_ring * in_pud * 0.30 * night_dim;
	NORMAL_MAP = nrm;
	NORMAL_MAP_DEPTH = mix(0.60, 0.10, in_pud);
	ROUGHNESS = mix(mix(0.92, 0.22, wet_shore * 0.75), 0.04, in_pud);
	SPECULAR = mix(mix(0.08, 0.54, wet_shore * 0.65), 0.95, in_pud);
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	sm.set_shader_parameter("tex_splat", chunk_maps["splat_tex"])
	sm.set_shader_parameter("tex_macro", chunk_maps["macro_tex"])
	var is_mob_ter: bool = OS.has_feature("ios") or OS.has_feature("android") or OS.has_feature("mobile")
	# Strictly Power-of-Two (POT) dims & NEVER upscale above 512px source .import size_limit (cuts PC RGBA8 VRAM 40MB -> 10MB!)
	var low_ram_ter: bool = is_mob_ter and (max_runtime_tex_dim <= 512) and (OS.get_memory_info().get("physical", 6442450944) < 4831838208)
	var t_dim: int = (256 if low_ram_ter else 512) if is_mob_ter else mini(512, max_runtime_tex_dim)
	var t_nrm_dim: int = 256 if is_mob_ter else mini(512, t_dim)
	var alb_arr: Texture2DArray = _build_tex_array("terrain_alb", [
		"ground_sunlit_clover_meadow.png",
		"ground_jungle_moss.png",
		"ground_dark_jungle_litter.png",
		"ground_stepping_path.png",
		"stone_temple_sandstone.png",
		"rock_mossy_cliff.png",
	], t_dim, Color(0.34, 0.46, 0.28))
	var nrm_arr: Texture2DArray = _build_tex_array("terrain_nrm", [
		"ground_sunlit_clover_meadow_normal.png",
		"ground_jungle_moss_normal.png",
		"ground_dark_jungle_litter_normal.png",
		"ground_stepping_path_normal.png",
		"stone_temple_sandstone_normal.png",
		"rock_mossy_cliff_normal.png",
	], t_nrm_dim, Color(0.5, 0.5, 1.0))
	sm.set_shader_parameter("tex_albedo_arr", alb_arr)
	sm.set_shader_parameter("tex_normal_arr", nrm_arr)

	# Build 6x4 = 24 frustum-cullable indexed terrain tiles (28x30 quads = 1,680 tris/tile) with exact seamless borders!
	var ter_root := Node3D.new()
	ter_root.name = "PaintedMacroMicroTerrain"
	parent.add_child(ter_root)
	const TILES_X: int = 6
	const TILES_Z: int = 4
	var tw_q: int = grid_x / TILES_X # 28
	var th_q: int = grid_z / TILES_Z # 30
	var tile_stride: int = tw_q + 1
	for tz in range(TILES_Z):
		var z0: int = tz * th_q
		for tx in range(TILES_X):
			var x0: int = tx * tw_q
			var st_t := SurfaceTool.new()
			st_t.begin(Mesh.PRIMITIVE_TRIANGLES)
			for lz in range(th_q + 1):
				var gz: int = z0 + lz
				var v_uv: float = float(gz) / float(grid_z)
				for lx in range(tw_q + 1):
					var gx: int = x0 + lx
					var u_uv: float = float(gx) / float(grid_x)
					st_t.set_normal(nrms[gz][gx] as Vector3)
					st_t.set_uv(Vector2(u_uv, v_uv))
					st_t.add_vertex(pts[gz][gx] as Vector3)
			for lz in range(th_q):
				var r0: int = lz * tile_stride
				var r1: int = (lz + 1) * tile_stride
				for lx in range(tw_q):
					var i00: int = r0 + lx
					var i10: int = r0 + lx + 1
					var i01: int = r1 + lx
					var i11: int = r1 + lx + 1
					st_t.add_index(i00); st_t.add_index(i10); st_t.add_index(i11)
					st_t.add_index(i00); st_t.add_index(i11); st_t.add_index(i01)
			st_t.generate_tangents()
			var tmi := MeshInstance3D.new()
			tmi.name = "TerrainTile_%d_%d" % [tx, tz]
			tmi.mesh = st_t.commit()
			tmi.material_override = sm
			tmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			ter_root.add_child(tmi)
	return {"mesh": ter_root, "mat": sm}


static func build_emerald_bay_water(parent: Node3D) -> Dictionary:
	## Bay-Aligned Water Plane (covers SE bay only -> eliminates >55% dry-land fragment overdraw)
	## + Studio Ghibli / Genshin Pure Smooth-Curved Liquid Caustics & Flowing Wave Ribbons (0% Voronoi polygons, 0% grid, ~3x lighter GPU!)
	var is_lite_water: bool = OS.has_feature("ios") or OS.has_feature("android") or OS.has_feature("mobile") or OS.has_feature("web")
	var pm := PlaneMesh.new()
	pm.size = Vector2(168.0, 224.0)
	pm.subdivide_width = 14 if is_lite_water else 24
	pm.subdivide_depth = 18 if is_lite_water else 30

	var sh := Shader.new()
	if is_lite_water:
		# Mobile / iPhone Cool Water Shader: uses 2-tap pre-baked seamless noise texture instead of 56 sin() hashes/pixel (~8-10x cooler GPU!)
		sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, unshaded;

uniform sampler2D tex_noise : repeat_enable, filter_linear_mipmap;
uniform vec3 u_hero_pos = vec3(0.0, 0.0, 0.0);
uniform float u_rain_amount = 0.0;
uniform float u_sunset_amount = 0.0;
uniform float u_night_amount = 0.0;

varying vec3 v_wp;

float water_fbm(vec2 p) {
	vec2 n = texture(tex_noise, p * 0.0625).rg;
	return n.r * 0.62 + n.g * 0.38;
}

float lantern_ref(vec2 w, vec2 lp, vec2 q, float t) {
	vec2 d = w - (lp + vec2(0.75, 0.75));
	float d2 = dot(d, d);
	if (d2 > 22.0) return 0.0;
	float along = (d.x + d.y) * 0.7071;
	float across = (d.x - d.y) * 0.7071;
	float wob = (q.x - 0.5) * 0.62 + sin(along * 4.2 - t * 3.8 + q.y * 5.2) * 0.16;
	float cr_a = (across + wob) * 1.388;
	float cr_l = along * 0.408;
	float core = exp(-(cr_a * cr_a + cr_l * cr_l));
	float bands = 0.48 + 0.52 * sin(along * 6.6 - t * 4.5 + q.y * 6.4);
	float halo = exp(-d2 * 0.13) * 0.32;
	return clamp(core * bands + halo, 0.0, 1.0);
}

void vertex() {
	v_wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += sin(TIME * 1.7 + v_wp.x * 0.44 + v_wp.z * 0.38) * 0.018;
}

void fragment() {
	vec2 w = v_wp.xz;
	float shore_c = 14.5 - sin(w.x * 0.11 + 0.4) * 3.2 - cos(w.y * 0.09) * 2.4;
	float east_shift = smoothstep(18.0, 28.0, w.x) * ((w.x - 18.0) * 0.68 + 8.6);
	float pinch_rel = smoothstep(10.5, 16.5, w.x) * (1.0 - smoothstep(20.5, 27.0, w.x)) * (1.0 - smoothstep(-1.2, 3.8, w.y)) * 4.2;
	float d_bay = shore_c - (w.x * 0.68 + w.y * 0.73) + east_shift + pinch_rel;
	if (d_bay > 3.4) discard;

	float depth_t = clamp((1.5 - d_bay) / 7.5, 0.0, 1.0);
	float t = TIME * 0.42;
	vec2 bay_uv = vec2(w.x * 0.73 - w.y * 0.68, w.x * 0.68 + w.y * 0.73);
	vec2 q = texture(tex_noise, bay_uv * 0.012 + vec2(t * 0.022, -t * 0.016)).rg;
	vec2 p_warp = bay_uv + (q - 0.5) * 3.0;

	float f1 = water_fbm(p_warp * 0.34 + vec2(t * 0.42, -t * 0.26));
	float f2 = water_fbm(p_warp * 0.41 + vec2(-t * 0.30 + 9.4, t * 0.36 + 4.1));
	float rs_d = (f1 - f2) * 6.2;
	float caust = clamp(exp(-(rs_d * rs_d)) * 0.85, 0.0, 1.0);
	float swell = f1 * 0.55 + q.r * 0.45;
	float glint = smoothstep(0.65, 0.85, f2) * (0.30 + 0.55 * swell);

	float shore_wob = (q.x - 0.5) * 0.65 + sin(bay_uv.x * 0.85 + TIME * 1.2) * 0.16;
	float shore_foam = smoothstep(0.58, 1.55, d_bay + shore_wob) * (1.0 - smoothstep(1.55, 2.25, d_bay));
	float lap_s = 0.5 + 0.5 * sin(d_bay * 4.4 - TIME * 1.9 + q.y * 4.2);
	float lap = (lap_s * lap_s * lap_s * lap_s) * smoothstep(-1.1, 1.45, d_bay) * (1.0 - smoothstep(1.4, 2.15, d_bay));

	float hero_in_water = 1.0 - smoothstep(-0.22, 0.08, u_hero_pos.y);
	float h_rip = 0.0;
	if (hero_in_water > 0.02) {
		float dh = length(w - u_hero_pos.xz);
		if (dh < 2.6) {
			float hs = max(0.0, sin(dh * 11.0 - TIME * 8.0));
			h_rip = hero_in_water * (hs * hs * hs * hs) * exp(-dh * 1.1) * 0.55;
		}
	}

	vec3 shal_c = vec3(0.19, 0.58, 0.52);
	vec3 mid_c  = vec3(0.09, 0.40, 0.45);
	vec3 deep_c = vec3(0.045, 0.23, 0.34);
	vec3 col = mix(shal_c, mid_c, smoothstep(0.0, 0.45, depth_t));
	col = mix(col, deep_c, smoothstep(0.38, 0.92, depth_t));
	col += vec3(0.03, 0.08, 0.07) * (swell - 0.5);

	float shallow_c = (1.0 - depth_t) * (1.0 - depth_t * 0.3);
	col += vec3(0.10, 0.25, 0.23) * caust * (0.20 + 0.80 * shallow_c);
	col += vec3(0.26, 0.44, 0.42) * glint * (0.45 + 0.55 * shallow_c);

	float pier_sh = (1.0 - smoothstep(6.2, 7.6, abs(w.x - 12.6))) * (1.0 - smoothstep(2.0, 3.1, abs(w.y - 8.0)));
	col *= mix(1.0, 0.62, pier_sh * 0.74);

	if (u_rain_amount > 0.01) {
		float lum_b = dot(col, vec3(0.299, 0.587, 0.114));
		vec3 rain_b = mix(col, vec3(lum_b * 0.76, lum_b * 0.88, lum_b * 0.96), 0.52) * 0.74;
		col = mix(col, rain_b, u_rain_amount);
	}
	if (u_sunset_amount > 0.01) {
		vec3 sun_bay = mix(col * vec3(0.82, 0.72, 0.78), vec3(0.88, 0.52, 0.36), clamp(swell * 0.55 + glint * 0.38, 0.0, 0.66));
		col = mix(col, sun_bay, u_sunset_amount * 0.68);
	}
	if (u_night_amount > 0.01) {
		col = mix(col, col * vec3(0.36, 0.48, 0.76), u_night_amount * 0.76);
	}

	float l_ref = 0.0;
	if (u_night_amount > 0.04 || u_rain_amount > 0.04 || u_sunset_amount > 0.04) {
		l_ref += lantern_ref(w, vec2( 6.40,  5.67), q, TIME);
		l_ref += lantern_ref(w, vec2( 6.40, 10.33), q, TIME);
		l_ref += lantern_ref(w, vec2(19.25,  5.67), q, TIME);
		l_ref += lantern_ref(w, vec2(19.25, 10.33), q, TIME);
		float l_boost = max(u_rain_amount, max(u_night_amount * 1.15, u_sunset_amount * 0.72));
		col += vec3(1.00, 0.76, 0.32) * clamp(l_ref, 0.0, 1.35) * mix(0.46, 1.12, clamp(l_boost, 0.0, 1.0));
	}

	vec3 foam_col = mix(vec3(0.88, 0.96, 0.94), vec3(0.96, 0.78, 0.66), u_sunset_amount * 0.52);
	foam_col = mix(foam_col, vec3(0.70, 0.78, 0.84), u_rain_amount * 0.45);
	foam_col = mix(foam_col, vec3(0.50, 0.66, 0.84), u_night_amount * 0.68);
	col = mix(col, foam_col, clamp(shore_foam * 0.32 + lap * 0.24 + h_rip, 0.0, 0.76));

	float edge_fade = 1.0 - smoothstep(1.35, 3.20, d_bay);
	float alpha = edge_fade * mix(0.30, 0.90, smoothstep(0.0, 0.80, depth_t));
	alpha = clamp(alpha + clamp(l_ref, 0.0, 1.0) * 0.28 * edge_fade, 0.0, 0.95);
	if (alpha <= 0.01) discard;
	ALBEDO = col;
	ALPHA = alpha;
}
"""
	else:
		sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, unshaded;

uniform vec3 u_hero_pos = vec3(0.0, 0.0, 0.0);
uniform float u_rain_amount = 0.0;
uniform float u_sunset_amount = 0.0;
uniform float u_night_amount = 0.0;

varying vec3 v_wp;

float w_hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

// C2-continuous Quintic Smooth Value Noise -> 100% round liquid curves, ZERO straight polygon edges!
float smooth_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	float a = w_hash(i);
	float b = w_hash(i + vec2(1.0, 0.0));
	float c = w_hash(i + vec2(0.0, 1.0));
	float d = w_hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float water_fbm(vec2 p) {
	float v = smooth_noise(p) * 0.62;
	mat2 r = mat2(vec2(0.80, -0.60), vec2(0.60, 0.80));
	v += smooth_noise(r * p * 1.92 + vec2(13.7, 7.3)) * 0.38;
	return v;
}

// Trembling golden lantern water reflection stretched softly along the 45-deg view axis!
float lantern_ref(vec2 w, vec2 lp, vec2 q, float t) {
	vec2 d = w - (lp + vec2(0.75, 0.75));
	vec2 c_dir = vec2(0.7071, 0.7071);
	vec2 c_rgt = vec2(0.7071, -0.7071);
	float along = dot(d, c_dir);
	float across = dot(d, c_rgt);
	float wob = (q.x - 0.5) * 0.62 + sin(along * 4.2 - t * 3.8 + q.y * 5.2) * 0.16;
	float cr_a = (across + wob) / 0.72;
	float cr_l = along / 2.45;
	float core = exp(-(cr_a * cr_a)) * exp(-(cr_l * cr_l));
	float bands = 0.48 + 0.52 * sin(along * 6.6 - t * 4.5 + q.y * 6.4);
	float halo = exp(-dot(d, d) * 0.13) * 0.32;
	return clamp(core * bands + halo, 0.0, 1.0);
}

void vertex() {
	v_wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += sin(TIME * 1.7 + v_wp.x * 0.44 + v_wp.z * 0.38) * 0.018;
}

void fragment() {
	vec2 w = v_wp.xz;
	float shore_c = 14.5 - sin(w.x * 0.11 + 0.4) * 3.2 - cos(w.y * 0.09) * 2.4;
	float east_shift = smoothstep(18.0, 28.0, w.x) * ((w.x - 18.0) * 0.68 + 8.6);
	float pinch_rel = smoothstep(10.5, 16.5, w.x) * (1.0 - smoothstep(20.5, 27.0, w.x)) * (1.0 - smoothstep(-1.2, 3.8, w.y)) * 4.2;
	float d_bay = shore_c - (w.x * 0.68 + w.y * 0.73) + east_shift + pinch_rel;
	if (d_bay > 3.4) discard;

	float depth_t = clamp((1.5 - d_bay) / 7.5, 0.0, 1.0);
	float t = TIME * 0.42;

	// Rotate into coastline-aligned coordinates (along-shore & out-to-sea) so swells flow gracefully like a real tropical bay!
	vec2 bay_uv = vec2(w.x * 0.73 - w.y * 0.68, w.x * 0.68 + w.y * 0.73);

	// 1. Soft Domain-Warped C2 Smooth Noise Fields (ZERO Voronoi corners, ZERO straight segments!)
	vec2 q = vec2(
		water_fbm(bay_uv * 0.16 + vec2(t * 0.32, -t * 0.22)),
		water_fbm(bay_uv * 0.16 + vec2(-t * 0.25 + 5.2, t * 0.28 + 1.3))
	);
	vec2 p_warp = bay_uv + (q - 0.5) * 3.4;

	// 2. Smooth Flowing Liquid Caustic Filaments (contour intersection of 2 smooth C2 noise fields -> always curved & organic!)
	float f1 = water_fbm(p_warp * 0.34 + vec2(t * 0.42, -t * 0.26));
	float f2 = water_fbm(p_warp * 0.41 + vec2(-t * 0.30 + 9.4, t * 0.36 + 4.1));
	float rs_d = (f1 - f2) * 6.5;
	float rf_d = (f1 + f2 - 1.02) * 7.8;
	float ridge_soft = exp(-(rs_d * rs_d));
	float ridge_fine = exp(-(rf_d * rf_d)) * 0.65;
	float caust = clamp(ridge_soft * 0.72 + ridge_fine * 0.48, 0.0, 1.0);

	// 3. Broad Silky Studio Ghibli Bay Swell + Delicate Elongated Curved Sunlight Ripple Highlights
	float swell = water_fbm(vec2(p_warp.x * 0.09, p_warp.y * 0.18 - t * 0.45));
	float rip_wave = water_fbm(vec2(p_warp.x * 0.22 + t * 0.24, p_warp.y * 0.68 - t * 0.62));
	float glint = smoothstep(0.66, 0.84, rip_wave) * (0.28 + 0.55 * smoothstep(0.35, 0.85, swell));

	// 4. Organic Curving Shoreline Foam & Soft Lapping Waves
	float shore_wob = (q.x - 0.5) * 0.65 + sin(bay_uv.x * 0.85 + TIME * 1.2) * 0.16;
	float shore_foam = smoothstep(0.58, 1.55, d_bay + shore_wob) * (1.0 - smoothstep(1.55, 2.25, d_bay));
	float lap = pow(0.5 + 0.5 * sin(d_bay * 4.4 - TIME * 1.9 + q.y * 4.2), 5.0) * smoothstep(-1.1, 1.45, d_bay) * (1.0 - smoothstep(1.4, 2.15, d_bay));

	// Gate hero water ripples on actual water contact (u_hero_pos.y near water!) -> ZERO ghost ripples on dry pier!
	float hero_in_water = 1.0 - smoothstep(-0.22, 0.08, u_hero_pos.y);
	float dh = length(w - u_hero_pos.xz);
	float h_rip = hero_in_water * pow(max(0.0, sin(dh * 11.0 - TIME * 8.0)), 4.0) * exp(-dh * 1.1) * step(dh, 2.6) * 0.55;

	// Rich Studio Ghibli Crystal Emerald Shallows -> Serene Deep Turquoise-Cerulean Bay
	vec3 shal_c = vec3(0.19, 0.58, 0.52);
	vec3 mid_c  = vec3(0.09, 0.40, 0.45);
	vec3 deep_c = vec3(0.045, 0.23, 0.34);
	vec3 col = mix(shal_c, mid_c, smoothstep(0.0, 0.45, depth_t));
	col = mix(col, deep_c, smoothstep(0.38, 0.92, depth_t));
	col += vec3(0.03, 0.08, 0.07) * (swell - 0.5);

	// Soft luminous curved caustic ribbons strongest in crystal shallows & velvety smooth in deep water!
	float shallow_c = pow(1.0 - depth_t, 1.30);
	col += vec3(0.10, 0.25, 0.23) * caust * (0.18 + 0.82 * shallow_c);
	col += vec3(0.26, 0.44, 0.42) * glint * (0.45 + 0.55 * shallow_c);

	// 5. Golden Afternoon Sun-Sparkle Glints + True Sunset/Rain/Night Color-Science Grading + Harbor Pier Water Shadow!
	float spark_n = water_fbm(vec2(p_warp.x * 0.78 + t * 0.55, p_warp.y * 1.48 - t * 0.85));
	float sun_spark = pow(smoothstep(0.66, 0.85, spark_n), 2.1) * (0.42 + 0.58 * smoothstep(0.38, 0.84, swell));
	// Soft contact shadow directly beneath the 15m Harbor Wooden Pier (grounding!)
	float pier_sh = (1.0 - smoothstep(6.2, 7.6, abs(w.x - 12.6))) * (1.0 - smoothstep(2.0, 3.1, abs(w.y - 8.0)));
	col *= mix(1.0, 0.62, pier_sh * 0.74);
	// Overcast Rain desaturation & darkening
	float lum_b = dot(col, vec3(0.299, 0.587, 0.114));
	vec3 rain_b = mix(col, vec3(lum_b * 0.76, lum_b * 0.88, lum_b * 0.96), 0.52) * 0.74;
	col = mix(col, rain_b, u_rain_amount);
	// Warm Golden-Coral Sunset reflection across the bay swells (NEVER cold blue during Sunset!)
	vec3 sun_bay = mix(col * vec3(0.82, 0.72, 0.78), vec3(0.88, 0.52, 0.36), clamp(swell * 0.55 + glint * 0.38, 0.0, 0.66));
	col = mix(col, sun_bay, u_sunset_amount * 0.68);
	// Cool Moonlit Night grading
	vec3 spark_col = mix(mix(vec3(1.00, 0.94, 0.74), vec3(1.00, 0.74, 0.48), u_sunset_amount), vec3(0.68, 0.84, 1.00), u_night_amount);
	col = mix(col, col * vec3(0.36, 0.48, 0.76), u_night_amount * 0.76);
	col += spark_col * sun_spark * mix(0.52, 0.44, u_night_amount) * (1.0 - u_rain_amount * 0.88);

	// 6. Trembling Warm Golden Water Reflections beneath all 4 Harbor Pier Lanterns (blazes in Sunset, Rain [R] & Night [T]!)
	float l_ref = 0.0;
	l_ref += lantern_ref(w, vec2( 6.40,  5.67), q, TIME);
	l_ref += lantern_ref(w, vec2( 6.40, 10.33), q, TIME);
	l_ref += lantern_ref(w, vec2(19.25,  5.67), q, TIME);
	l_ref += lantern_ref(w, vec2(19.25, 10.33), q, TIME);
	float l_boost = max(u_rain_amount, max(u_night_amount * 1.15, u_sunset_amount * 0.72));
	col += vec3(1.00, 0.76, 0.32) * clamp(l_ref, 0.0, 1.35) * mix(0.46, 1.12, clamp(l_boost, 0.0, 1.0));

	vec3 foam_col = mix(vec3(0.88, 0.96, 0.94), vec3(0.96, 0.78, 0.66), u_sunset_amount * 0.52);
	foam_col = mix(foam_col, vec3(0.70, 0.78, 0.84), u_rain_amount * 0.45);
	foam_col = mix(foam_col, vec3(0.50, 0.66, 0.84), u_night_amount * 0.68);
	col = mix(col, foam_col, clamp(shore_foam * 0.32 + lap * 0.24 + h_rip, 0.0, 0.76));

	float edge_fade = 1.0 - smoothstep(1.35, 3.20, d_bay);
	float alpha = edge_fade * mix(0.30, 0.90, smoothstep(0.0, 0.80, depth_t));
	alpha = clamp(alpha + clamp(l_ref, 0.0, 1.0) * 0.28 * edge_fade, 0.0, 0.95);
	if (alpha <= 0.01) discard;
	ALBEDO = col;
	ALPHA = alpha;
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	if is_lite_water:
		sm.set_shader_parameter("tex_noise", _get_water_noise_tex())
	sm.render_priority = 0 # Base water layer (Stream=1, WaterRings=2, Waterfall=4, Foam=5, Spray=6, Mist=7, Rainbow=8!)
	var mi := MeshInstance3D.new()
	mi.name = "EmeraldHarborBayWater"
	mi.mesh = pm
	mi.position = Vector3(48.0, ChunkData.WATER_LEVEL_Y, 22.0)
	mi.rotation_degrees.y = -45.0
	mi.material_override = sm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return {"mesh": mi, "mat": sm}


static func _append_curved_branch(st: SurfaceTool, pts: Array[Vector3], radii: Array[float], sides: int = 8, uv_v_scale: float = 0.55) -> void:
	## Extrudes a smooth tapering 3D organic curved tube along `pts` with continuous bark-grain UVs!
	var n: int = pts.size()
	if n < 2:
		return
	var rings: Array = []
	var v_acc: float = 0.0
	var v_coords: Array[float] = [0.0]
	var prev_right := Vector3.ZERO
	for i in range(n):
		if i > 0:
			v_acc += pts[i].distance_to(pts[i - 1]) * uv_v_scale
			v_coords.append(v_acc)
		var tang: Vector3
		if i == 0:
			tang = (pts[1] - pts[0]).normalized()
		elif i == n - 1:
			tang = (pts[n - 1] - pts[n - 2]).normalized()
		else:
			tang = (pts[i + 1] - pts[i - 1]).normalized()
		if tang.length_squared() < 0.0001:
			tang = Vector3.UP
		# Continuous Parallel-Transport Frame -> ZERO 90-deg gimbal flip or pinched trunk!
		var right: Vector3
		if i == 0 or prev_right.length_squared() < 0.001:
			var ref_v: Vector3 = Vector3.FORWARD if absf(tang.dot(Vector3.UP)) > 0.85 else Vector3.UP
			right = tang.cross(ref_v).normalized()
		else:
			var proj: Vector3 = prev_right - tang * prev_right.dot(tang)
			right = proj.normalized() if proj.length_squared() > 0.0001 else prev_right
		prev_right = right
		var fwd: Vector3 = right.cross(tang).normalized()
		var rad: float = radii[i]
		var ring: Array[Vector3] = []
		for s in range(sides + 1):
			var a: float = (float(s) / float(sides)) * TAU
			var dir_r: Vector3 = right * cos(a) + fwd * sin(a)
			var flute: float = 1.0 + (sin(a * 5.0) * 0.09 if i <= 1 else 0.0)
			ring.append(pts[i] + dir_r * (rad * flute))
		rings.append(ring)

	for i in range(n - 1):
		var r0: Array = rings[i]
		var r1: Array = rings[i + 1]
		var v0: float = v_coords[i]
		var v1: float = v_coords[i + 1]
		for s in range(sides):
			var u0: float = float(s) / float(sides)
			var u1: float = float(s + 1) / float(sides)
			var p00: Vector3 = r0[s]; var p10: Vector3 = r0[s + 1]
			var p01: Vector3 = r1[s]; var p11: Vector3 = r1[s + 1]
			st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
			st.set_uv(Vector2(u1, v0)); st.add_vertex(p10)
			st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)
			st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
			st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)
			st.set_uv(Vector2(u0, v1)); st.add_vertex(p01)


static func _get_bonsai_pad_mesh(pad_kind: int) -> ArrayMesh:
	var pk: int = clampi(pad_kind, 0, 3)
	if _bonsai_pad_cache.has(pk):
		return _bonsai_pad_cache[pk] as ArrayMesh
	var uv_pads: Array[Rect2] = [
		Rect2(0.01, 0.08, 0.48, 0.34), # TL: Sculpted Jade Bonsai Pine Cloud Pad
		Rect2(0.51, 0.08, 0.48, 0.34), # TR: Sculpted Emerald Broadleaf Bonsai Pad
		Rect2(0.01, 0.56, 0.48, 0.34), # BL: Sunlit Golden-Amber Bonsai Pad
		Rect2(0.51, 0.56, 0.48, 0.38), # BR: Emerald & Cascading Golden-Blossom Bonsai Pad
	]
	var q: ArrayMesh = _make_quad_uv(3.45, 2.05, uv_pads[pk], false)
	_bonsai_pad_cache[pk] = q
	return q


static func build_bonsai_tree(parent: Node3D, pos: Vector3, bonsai_kind: int = 0, sc: float = 1.0, yaw_deg: float = 0.0) -> Node3D:
	## TRUE 3D SCULPTED S-CURVE BONSAI TREE (All 4 Master Types from concept_bonsai_trees_4types!)
	## bonsai_kind:
	##   0 = Windswept Silver-Bark Karst Pine Bonsai
	##   1 = Ancient Chestnut Banyan-Bonsai (with exposed Nebari roots & hanging moss vines)
	##   2 = Sunlit Golden-Amber Highland Bonsai
	##   3 = Blossoming Golden-Shower Rainforest Bonsai
	var holder := Node3D.new()
	holder.position = pos
	parent.add_child(holder)
	ChunkData.add_collider(pos.x, pos.z, 0.72 * sc)
	# Tight real trunk + upper leaf-crown occluders (ZERO giant empty-air bounding boxes!)
	_add_tight_occluder(pos + Vector3(0.0, 2.35 * sc, 0.0), Vector3(0.58 * sc, 2.25 * sc, 0.58 * sc))
	_add_tight_occluder(pos + Vector3(0.0, 5.25 * sc, 0.0), Vector3(1.45 * sc, 1.45 * sc, 1.45 * sc))

	var wood_root := Node3D.new()
	wood_root.rotation_degrees.y = yaw_deg
	holder.add_child(wood_root)

	var bark_style: int = 1 if (bonsai_kind == 0 or bonsai_kind == 3) else (3 if bonsai_kind == 1 else 0)
	var bark_m: Material = _get_bark_style_mat(bark_style)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# 1. Natural Cozy S-Curve Bonsai Trunk (~5.8-7.4m tall, 40% warm trunk / 60% lush foliage — ZERO bare skeleton!)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(absf(pos.x * 73.0 + pos.z * 131.0)) + bonsai_kind * 997
	var dir_s: float = 1.0 if (bonsai_kind % 2 == 0) else -1.0
	var trunk_pts: Array[Vector3] = [
		Vector3( 0.00, -1.05,  0.00) * sc,
		Vector3( 0.12 * dir_s,  1.15, -0.08 * dir_s) * sc,
		Vector3(-0.36 * dir_s,  2.55,  0.24 * dir_s) * sc,
		Vector3(-0.18 * dir_s,  3.85,  0.12 * dir_s) * sc,
		Vector3( 0.28 * dir_s,  5.05, -0.20 * dir_s) * sc,
		Vector3( 0.10 * dir_s,  5.85, -0.06 * dir_s) * sc,
	]
	var trunk_r: Array[float] = [
		0.84 * sc, 0.50 * sc, 0.38 * sc, 0.29 * sc, 0.20 * sc, 0.11 * sc
	]
	_append_curved_branch(st, trunk_pts, trunk_r, 9, 0.36)

	# 2. Natural Ground-Hugging Sculpted Bonsai Roots curving cleanly into real terrain (NO blocky pillow mound!)
	var yaw_rad_r: float = deg_to_rad(yaw_deg)
	var n_roots: int = rng.randi_range(5, 6)
	var mound_h: float = 0.30 * sc
	var mound_r: float = 1.38 * sc
	for ri in range(n_roots):
		var base_a: float = (float(ri) / float(n_roots)) * TAU + rng.randf_range(-0.32, 0.32)
		var rdir := Vector3(cos(base_a), 0.0, sin(base_a))
		var rperp := Vector3(-sin(base_a), 0.0, cos(base_a))
		var r_len: float = rng.randf_range(0.92, 1.38) * sc
		var r_thick: float = rng.randf_range(0.20, 0.27) * sc
		var r_start_y: float = rng.randf_range(0.48, 0.78) * sc
		var w_s1: float = rng.randf_range(-0.18, 0.18) * sc
		var w_s2: float = rng.randf_range(-0.15, 0.15) * sc
		var loc1: Vector3 = rdir * (r_len * 0.45) + rperp * w_s1
		var loc2: Vector3 = rdir * (r_len * 0.84) + rperp * w_s2
		var loc3: Vector3 = rdir * (r_len * 1.06) + rperp * (w_s2 * 0.4)
		var w1: Vector3 = loc1.rotated(Vector3.UP, yaw_rad_r)
		var w2: Vector3 = loc2.rotated(Vector3.UP, yaw_rad_r)
		var w3: Vector3 = loc3.rotated(Vector3.UP, yaw_rad_r)
		var dy1: float = ChunkData.sample_terrain_y(pos.x + w1.x, pos.z + w1.z) - pos.y
		var dy2: float = ChunkData.sample_terrain_y(pos.x + w2.x, pos.z + w2.z) - pos.y
		var dy3: float = ChunkData.sample_terrain_y(pos.x + w3.x, pos.z + w3.z) - pos.y
		var r_pts: Array[Vector3] = [
			Vector3(0.0, r_start_y, 0.0) + rdir * (0.28 * sc),
			Vector3(loc1.x, dy1 + 0.14 * sc, loc1.z),
			Vector3(loc2.x, dy2 - 0.04 * sc, loc2.z),
			Vector3(loc3.x, dy3 - 0.58 * sc, loc3.z),
		]
		_append_curved_branch(st, r_pts, [r_thick, r_thick * 0.72, r_thick * 0.36, 0.04 * sc], 6, 0.58)

	_add_tree_earth_mound_and_ferns(holder, pos, mound_r, mound_h, rng, true)

	# 3. 5 Graceful Bonsai Branches (tucked cleanly INSIDE lush cloud pads — ZERO cut-off stumps poking out!)
	var limb_specs: Array = [
		[trunk_pts[2], trunk_pts[2] + Vector3(-1.05 * dir_s, 0.26,  0.58 * dir_s) * sc, trunk_pts[2] + Vector3(-1.82 * dir_s, 0.42,  0.96 * dir_s) * sc, 0.19 * sc, 1.36],
		[trunk_pts[3], trunk_pts[3] + Vector3( 1.12 * dir_s, 0.26, -0.58 * dir_s) * sc, trunk_pts[3] + Vector3( 1.92 * dir_s, 0.40, -1.00 * dir_s) * sc, 0.18 * sc, 1.40],
		[trunk_pts[4], trunk_pts[4] + Vector3(-0.85 * dir_s, 0.28, -0.36 * dir_s) * sc, trunk_pts[4] + Vector3(-1.48 * dir_s, 0.42, -0.60 * dir_s) * sc, 0.15 * sc, 1.28],
		[trunk_pts[4], trunk_pts[4] + Vector3( 0.82 * dir_s, 0.26,  0.40 * dir_s) * sc, trunk_pts[4] + Vector3( 1.44 * dir_s, 0.40,  0.70 * dir_s) * sc, 0.14 * sc, 1.26],
		[trunk_pts[5], trunk_pts[5] + Vector3( 0.02 * dir_s, 0.08,  0.00) * sc, trunk_pts[5] + Vector3( 0.04 * dir_s, 0.14,  0.00) * sc, 0.11 * sc, 1.64],
	]
	var pad_tips_world: Array = []
	var yaw_rad: float = deg_to_rad(yaw_deg)
	for ls in limb_specs:
		var p0: Vector3 = ls[0] as Vector3
		var p1: Vector3 = ls[1] as Vector3
		var p2: Vector3 = ls[2] as Vector3
		var br: float = float(ls[3])
		_append_curved_branch(st, [p0, p1, p2], [br, br * 0.60, br * 0.16], 6, 0.72)
		pad_tips_world.append([p2.rotated(Vector3.UP, yaw_rad), float(ls[4])])

	st.generate_normals()
	var trunk_mi := MeshInstance3D.new()
	trunk_mi.mesh = st.commit()
	trunk_mi.material_override = bark_m
	trunk_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	wood_root.add_child(trunk_mi)

	# 4. ZERO-SEAM STRICTLY PARALLEL STAGGERED Bonsai Cloud Pads hugging branch tips seamlessly!
	var pad_mesh: ArrayMesh = _get_bonsai_pad_mesh(bonsai_kind)
	var pad_mat: ShaderMaterial = _get_foliage_card_mat("bonsai", 0.08)
	var cam_fwd := Vector3(0.707, 0.0, 0.707) # exact depth axis toward 45° camera!
	var pad_rot := Basis.from_euler(Vector3(deg_to_rad(-8.0), deg_to_rad(45.0), 0.0))
	for ti in range(pad_tips_world.size()):
		var tip_p: Vector3 = pad_tips_world[ti][0] as Vector3
		var psc: float = float(pad_tips_world[ti][1]) * sc
		var depth_bias: float = 0.42 * psc + float(ti) * 0.12
		var loc_p: Vector3 = tip_p + cam_fwd * depth_bias + Vector3(0.0, 0.18 * psc, 0.0)
		var scl_v := Vector3(psc * 1.28, psc * 1.26, 1.0)
		if _batch_active:
			var xf := Transform3D(pad_rot.scaled_local(scl_v), pos + loc_p)
			var sh_b: int = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if ti == 4 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_queue_mm("bonsai_pad_%d_%d" % [clampi(bonsai_kind, 0, 3), 1 if ti == 4 else 0], pad_mesh, pad_mat, xf, sh_b)
		else:
			var cmi := MeshInstance3D.new()
			cmi.mesh = pad_mesh
			cmi.material_override = pad_mat
			cmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			cmi.position = loc_p
			cmi.rotation_degrees = Vector3(-8.0, 45.0, 0.0)
			cmi.scale = scl_v
			holder.add_child(cmi)
	# Plus 1 lush mid-trunk overlapping cloud pad wrapping warmly in front of upper trunk!
	var mid_loc: Vector3 = trunk_pts[3].rotated(Vector3.UP, yaw_rad) + cam_fwd * (0.95 * sc) + Vector3(0.0, 0.35 * sc, 0.0)
	var mid_scl := Vector3(1.18 * sc, 1.18 * sc, 1.0)
	if _batch_active:
		_queue_mm("bonsai_pad_%d_0" % clampi(bonsai_kind, 0, 3), pad_mesh, pad_mat, Transform3D(pad_rot.scaled_local(mid_scl), pos + mid_loc), GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	else:
		var mid_pad := MeshInstance3D.new()
		mid_pad.mesh = pad_mesh
		mid_pad.material_override = pad_mat
		mid_pad.position = mid_loc
		mid_pad.rotation_degrees = Vector3(-8.0, 45.0, 0.0)
		mid_pad.scale = mid_scl
		holder.add_child(mid_pad)

	# 5. Delicate Hanging Moss/Ivy Strands on Ancient Banyan-Bonsai (kind==1)!
	if bonsai_kind == 1:
		var q_ivy := _make_quad_uv(1.9 * sc, 2.0 * sc, Rect2(0.52, 0.52, 0.46, 0.46), false)
		var mat_iv: ShaderMaterial = _get_foliage_card_mat("tropical", 0.14)
		for ti_v in [0, 1]:
			var tp_v: Vector3 = pad_tips_world[ti_v][0] as Vector3
			var imi := MeshInstance3D.new()
			imi.mesh = q_ivy
			imi.position = tp_v + Vector3(0.0, -0.55 * sc, 0.0)
			imi.rotation_degrees = Vector3(-16.0, 45.0, 0.0)
			imi.material_override = mat_iv
			imi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			holder.add_child(imi)
	return holder


static func build_rainforest_canopy_tree(parent: Node3D, pos: Vector3, is_golden: bool = false, sc: float = 1.0, is_giant: bool = false, canopy_variant: int = 0) -> Node3D:
	## Towering Straight Rainforest Canopy Tree (8-11m tall sturdy organic bark trunk + mid-trunk leafy boughs + full lush canopy!)
	## Balances the forest alongside Hero Bonsai Landmarks so NOT every tree is a Bonsai!
	var holder := Node3D.new()
	holder.position = pos
	parent.add_child(holder)
	ChunkData.add_collider(pos.x, pos.z, (0.95 if is_giant else 0.68) * sc)

	var c_bark_style: int = 3 if is_giant else (1 if canopy_variant >= 1 else 0)
	var bark_m := _get_bark_style_mat(c_bark_style)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var rng := RandomNumberGenerator.new()
	rng.seed = int(absf(pos.x * 91.0 + pos.z * 53.0)) + (777 if is_giant else 333)
	var h_m: float = (8.8 if is_giant else 6.8) * sc
	var lat_s: float = sin(pos.x * 0.7 + pos.z * 0.4) * 0.24 * sc
	var t_pts: Array[Vector3] = [
		Vector3(0.0, -1.15 * sc, 0.0),
		Vector3(lat_s * 0.25, h_m * 0.28, -lat_s * 0.25),
		Vector3(lat_s * 0.65, h_m * 0.56, -lat_s * 0.65),
		Vector3(lat_s, h_m * 0.76, -lat_s),
	]
	var r0: float = (0.86 if is_giant else 0.56) * sc
	_append_curved_branch(st, t_pts, [r0 * 1.12, r0 * 0.64, r0 * 0.46, r0 * 0.30], 8, 0.34)
	_add_tight_occluder(pos + Vector3(0.0, h_m * 0.36, 0.0), Vector3(r0 * 0.90, h_m * 0.35, r0 * 0.90))
	_add_tight_occluder(pos + Vector3(0.0, h_m * 0.74, 0.0), Vector3(1.85 * sc * (1.28 if is_giant else 1.0), 1.75 * sc, 1.85 * sc * (1.28 if is_giant else 1.0)))

	var n_r: int = rng.randi_range(5, 7) if is_giant else rng.randi_range(4, 5)
	var m_rad: float = (1.75 if is_giant else 1.25) * sc
	var m_h: float = (0.52 if is_giant else 0.36) * sc
	for ri in range(n_r):
		var a: float = (float(ri) / float(n_r)) * TAU + rng.randf_range(-0.36, 0.36)
		var d := Vector3(cos(a), 0.0, sin(a))
		var perp := Vector3(-sin(a), 0.0, cos(a))
		var r_len: float = (rng.randf_range(1.35, 2.05) if is_giant else rng.randf_range(0.90, 1.45)) * sc
		var rt: float = r0 * rng.randf_range(0.28, 0.38)
		var p1_xz: Vector3 = d * (r_len * 0.48) + perp * rng.randf_range(-0.20, 0.20) * sc
		var p2_xz: Vector3 = d * (r_len * 0.88) + perp * rng.randf_range(-0.18, 0.18) * sc
		var p3_xz: Vector3 = d * (r_len * 1.14)
		var dy1: float = ChunkData.sample_terrain_y(pos.x + p1_xz.x, pos.z + p1_xz.z) - pos.y
		var dy2: float = ChunkData.sample_terrain_y(pos.x + p2_xz.x, pos.z + p2_xz.z) - pos.y
		var dy3: float = ChunkData.sample_terrain_y(pos.x + p3_xz.x, pos.z + p3_xz.z) - pos.y
		_append_curved_branch(st, [
			Vector3(0.0, rng.randf_range(0.58, 0.96) * sc, 0.0) + d * (r0 * 0.36),
			Vector3(p1_xz.x, dy1 + m_h * 0.56, p1_xz.z),
			Vector3(p2_xz.x, dy2 + rng.randf_range(-0.04, 0.06) * sc, p2_xz.z),
			Vector3(p3_xz.x, dy3 - 0.78 * sc, p3_xz.z),
		], [rt, rt * 0.70, rt * 0.42, 0.05 * sc], 5, 0.55)
	_add_tree_earth_mound_and_ferns(holder, pos, m_rad, m_h, rng, true)

	# Mid-Trunk Organic Side Boughs tucked smoothly INSIDE rich leafy canopy (ZERO chopped-off wooden stumps!)
	var cam_fwd_c := Vector3(0.707, 0.0, 0.707)
	var cam_rt_c := Vector3(0.707, 0.0, -0.707)
	var bough_side: float = 1.0 if (rng.randf() < 0.5) else -1.0
	var b1_base := Vector3(lat_s * 0.45, h_m * 0.40, -lat_s * 0.45)
	var b1_mid: Vector3 = b1_base + cam_rt_c * (0.78 * bough_side * sc) + Vector3(0.0, 0.34 * sc, 0.0)
	var b1_tip: Vector3 = b1_base + cam_rt_c * (1.38 * bough_side * sc) + Vector3(0.0, 0.56 * sc, 0.0)
	_append_curved_branch(st, [b1_base, b1_mid, b1_tip], [r0 * 0.24, r0 * 0.14, r0 * 0.04], 5, 0.65)
	var b2_base := Vector3(lat_s * 0.58, h_m * 0.49, -lat_s * 0.58)
	var b2_mid: Vector3 = b2_base - cam_rt_c * (0.72 * bough_side * sc) + Vector3(0.0, 0.30 * sc, 0.0)
	var b2_tip: Vector3 = b2_base - cam_rt_c * (1.28 * bough_side * sc) + Vector3(0.0, 0.50 * sc, 0.0)
	_append_curved_branch(st, [b2_base, b2_mid, b2_tip], [r0 * 0.20, r0 * 0.12, r0 * 0.04], 5, 0.65)

	st.generate_normals()
	var tmi := MeshInstance3D.new()
	tmi.mesh = st.commit()
	tmi.material_override = bark_m
	tmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	holder.add_child(tmi)

	# ZERO-SEAM STRICTLY PARALLEL STAGGERED Lush Canopy Layers (supports 4 species silhouettes to eliminate copy-paste look!)
	var mat_c: ShaderMaterial = _get_foliage_card_mat("canopy", 0.12)
	var can_key: String = "canopy_gold" if is_golden else "canopy_green"
	var uv_can := Rect2(0.52, 0.02, 0.46, 0.46) if is_golden else Rect2(0.02, 0.02, 0.46, 0.46)
	var q_can: ArrayMesh
	if canopy_variant == 1 or canopy_variant == 2:
		# Mix Jade Pine or Golden-Blossom Bonsai foliage clusters onto tall rainforest trunks for rich forest diversity!
		mat_c = _get_foliage_card_mat("bonsai", 0.10)
		var b_idx: int = 0 if canopy_variant == 1 else 3
		can_key = "canopy_var_%d" % b_idx
		if not _prop_quad_cache.has(can_key):
			var uv_v: Rect2 = Rect2(0.01, 0.08, 0.48, 0.34) if b_idx == 0 else Rect2(0.51, 0.56, 0.48, 0.38)
			_prop_quad_cache[can_key] = _make_quad_uv(6.2, 4.4, uv_v, false)
		q_can = _prop_quad_cache[can_key] as ArrayMesh
	else:
		if not _prop_quad_cache.has(can_key):
			_prop_quad_cache[can_key] = _make_quad_uv(6.6, 5.0, uv_can, false)
		q_can = _prop_quad_cache[can_key] as ArrayMesh
	var base_sc: float = (1.33 if is_giant else 1.0) * sc
	var top_c := Vector3(lat_s, h_m * 0.66, -lat_s)
	var can_rot := Basis.from_euler(Vector3(deg_to_rad(-8.0), deg_to_rad(45.0), 0.0))
	var cw: float = 6.6 * base_sc
	var can_specs: Array = [
		[top_c - cam_fwd_c * (0.95 * sc) + Vector3(0.0, 1.35 * sc, 0.0), 0.96 * base_sc, false],
		[top_c - cam_fwd_c * (0.30 * sc) - cam_rt_c * (cw * 0.24) + Vector3(0.0, 0.10 * sc, 0.0), 0.88 * base_sc, false],
		[top_c + cam_fwd_c * (0.35 * sc) + cam_rt_c * (cw * 0.24) + Vector3(0.0, 0.18 * sc, 0.0), 0.88 * base_sc, false],
		[top_c + cam_fwd_c * (1.05 * sc) + Vector3(0.0, 0.55 * sc, 0.0), 1.06 * base_sc, true],
		# Lush Mid-Trunk Side Bough Foliage Cards hugging tips flush (ZERO protruding wooden sticks!)
		[b1_mid.lerp(b1_tip, 0.72) + cam_fwd_c * (0.42 * sc) + Vector3(0.0, 0.14 * sc, 0.0), 0.68 * base_sc, false],
		[b2_mid.lerp(b2_tip, 0.72) + cam_fwd_c * (0.38 * sc) + Vector3(0.0, 0.14 * sc, 0.0), 0.64 * base_sc, false],
	]
	for cp in can_specs:
		var lp_c: Vector3 = cp[0] as Vector3
		var csc: float = float(cp[1])
		var sh_c: int = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if bool(cp[2]) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if _batch_active:
			_queue_mm(can_key + ("_sh" if bool(cp[2]) else ""), q_can, mat_c, Transform3D(can_rot.scaled_local(Vector3(csc, csc, 1.0)), pos + lp_c), sh_c)
		else:
			var cmi := MeshInstance3D.new()
			cmi.mesh = q_can
			cmi.position = lp_c
			cmi.scale = Vector3(csc, csc, 1.0)
			cmi.rotation_degrees = Vector3(-8.0, 45.0, 0.0)
			cmi.material_override = mat_c
			cmi.cast_shadow = sh_c
			holder.add_child(cmi)

	# Hanging Mossy Liana Vines draping from mid-trunk bough (on giants & dark-jungle trees!)
	if is_giant or ChunkData.dark_jungle_factor(pos.x, pos.z) > 0.25:
		if not _prop_quad_cache.has("hanging_ivy"):
			_prop_quad_cache["hanging_ivy"] = _make_quad_uv(2.4, 2.6, Rect2(0.52, 0.52, 0.46, 0.46), false)
		var q_iv: ArrayMesh = _prop_quad_cache["hanging_ivy"] as ArrayMesh
		var mat_iv: ShaderMaterial = _get_foliage_card_mat("tropical", 0.14)
		var ivy_rot := Basis.from_euler(Vector3(deg_to_rad(-14.0), deg_to_rad(45.0), 0.0))
		var ivy_p: Vector3 = b1_tip + cam_fwd_c * (0.25 * sc) + Vector3(0.0, -0.95 * sc, 0.0)
		var ivy_sc: float = (1.05 if is_giant else 0.78) * sc
		if _batch_active:
			_queue_mm("hanging_ivy", q_iv, mat_iv, Transform3D(ivy_rot.scaled_local(Vector3(ivy_sc, ivy_sc, 1.0)), pos + ivy_p))
		else:
			var imi := MeshInstance3D.new()
			imi.mesh = q_iv
			imi.position = ivy_p
			imi.scale = Vector3(ivy_sc, ivy_sc, 1.0)
			imi.rotation_degrees = Vector3(-14.0, 45.0, 0.0)
			imi.material_override = mat_iv
			holder.add_child(imi)
	return holder


static func build_tree_fern_palm(parent: Node3D, pos: Vector3, sc: float = 1.0, yaw_deg: float = 0.0) -> Node3D:
	## Slender Curved Tropical Jungle Palm / Giant Tree-Fern (5.5-7.2m tall) — breaks up round canopy skyline!
	var holder := Node3D.new()
	holder.position = pos
	parent.add_child(holder)
	ChunkData.add_collider(pos.x, pos.z, 0.46 * sc)

	var bark_m := _get_bark_style_mat(2) # Authentic ringed palm bark!
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng_p := RandomNumberGenerator.new()
	rng_p.seed = int(absf(pos.x * 41.0 + pos.z * 83.0))
	var h: float = 7.4 * sc
	var sgn: float = 1.0 if sin(deg_to_rad(yaw_deg)) >= 0.0 else -1.0
	var dir_p := Vector3(0.707 * sgn, 0.0, -0.707 * sgn)
	var p_pts: Array[Vector3] = [
		Vector3(0.0, -0.85 * sc, 0.0),
		Vector3(0.0,  0.35 * sc, 0.0),
		dir_p * (0.25 * sc) + Vector3(0.0, h * 0.36, 0.0),
		dir_p * (0.58 * sc) + Vector3(0.0, h * 0.72, 0.0),
		dir_p * (0.82 * sc) + Vector3(0.0, h, 0.0),
	]
	# Wide flared fibrous palm root collar so trunk merges organically into mossy soil!
	_append_curved_branch(st, p_pts, [0.64 * sc, 0.38 * sc, 0.23 * sc, 0.17 * sc, 0.12 * sc], 8, 0.55)
	_add_tree_earth_mound_and_ferns(holder, pos, 1.08 * sc, 0.34 * sc, rng_p, true)
	_add_tight_occluder(pos + Vector3(0.0, h * 0.55, 0.0), Vector3(1.15 * sc, h * 0.45, 1.15 * sc))
	st.generate_normals()
	st.generate_tangents()
	var tmi := MeshInstance3D.new()
	tmi.mesh = st.commit()
	tmi.material_override = bark_m
	tmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	holder.add_child(tmi)

	# ZERO-SEAM Parallel Staggered Giant-Fern / Palm Umbrella Crown!
	var mat_t: ShaderMaterial = _get_foliage_card_mat("tropical", 0.13)
	var q_fr := _make_quad_uv(4.6 * sc, 3.6 * sc, Rect2(0.02, 0.02, 0.46, 0.46), false)
	var top_p: Vector3 = p_pts[4]
	var cam_fwd := Vector3(0.707, 0.0, 0.707)
	for i in range(2):
		var fmi := MeshInstance3D.new()
		fmi.mesh = q_fr
		fmi.position = top_p + cam_fwd * (0.45 * sc if i == 0 else -0.30 * sc) + Vector3(0.0, (0.35 if i == 0 else 0.72) * sc, 0.0)
		fmi.rotation_degrees = Vector3(-8.0, 45.0, 0.0) # STRICTLY PARALLEL!
		var fsc: float = 1.04 if i == 0 else 0.90
		fmi.scale = Vector3(fsc, fsc, 1.0)
		fmi.material_override = mat_t
		fmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(fmi)
	return holder


static func build_forest_prop(parent: Node3D, pos: Vector3, kind: int, sc: float = 1.0) -> MeshInstance3D:
	## Hand-Painted Real Forest Floor & Side-Trunk Life Props (GPU MultiMesh Batched + Ground Contact Shadow!)
	##   0 = Mossy Hollow Fallen Log w/ Shelf-Mushrooms & Ferns
	##   1 = Lush Leafy Berry & Blossom Side-Trunk Forest Shrub
	##   2 = Ancient Mossy Forest Tree Stump w/ Amber Mushrooms & Clover
	##   3 = Wild Tropical Banana & Red-Orange Heliconia / Bird-of-Paradise Clump
	var uv_map: Array[Rect2] = [
		Rect2(0.02, 0.04, 0.46, 0.44),
		Rect2(0.52, 0.04, 0.46, 0.44),
		Rect2(0.02, 0.52, 0.46, 0.44),
		Rect2(0.52, 0.52, 0.46, 0.46),
	]
	var sizes: Array[Vector2] = [
		Vector2(2.65, 1.85), # Fallen Log
		Vector2(2.15, 1.85), # Berry/Blossom Side-Trunk Bush
		Vector2(1.75, 1.55), # Mossy Mushroom Stump
		Vector2(2.55, 2.75), # Tall Wild Banana & Heliconia Clump!
	]
	var ck: int = clampi(kind, 0, 3)
	var key: String = "f_%d" % ck
	if not _prop_quad_cache.has(key):
		var sz: Vector2 = sizes[ck]
		_prop_quad_cache[key] = _make_quad_uv(sz.x, sz.y, uv_map[ck], true)
	var mesh_q: ArrayMesh = _prop_quad_cache[key] as ArrayMesh
	var mat_u: ShaderMaterial = _get_foliage_card_mat("understory", 0.07 if (ck == 1 or ck == 3) else 0.0)
	if _batch_active:
		var wp: Vector3 = _to_world_pos(parent, pos)
		wp.y = ChunkData.sample_terrain_y(wp.x, wp.z)
		# 3-Point Capsule Colliders along full 2.65m Fallen Logs (0), solid center for Stumps (2) & Tall Wild Banana Clumps (3) -> ZERO walk-through!
		if ck == 0:
			var log_ax := Vector2(0.707, -0.707)
			for lo in [-0.82, 0.0, 0.82]:
				ChunkData.add_collider(wp.x + log_ax.x * lo * sc, wp.z + log_ax.y * lo * sc, 0.56 * sc)
		elif ck == 2:
			ChunkData.add_collider(wp.x, wp.z, 0.62 * sc)
		elif ck == 3:
			ChunkData.add_collider(wp.x, wp.z, 0.62 * sc)
		var b_rot := Basis.from_euler(Vector3(deg_to_rad(-12.0), deg_to_rad(45.0), 0.0))
		_queue_mm(key, mesh_q, mat_u, Transform3D(b_rot.scaled_local(Vector3(sc, sc, 1.0)), wp + Vector3(0.0, -0.05, 0.0)))
		var sh_d: float = (2.35 if ck == 0 else (1.95 if ck == 3 else 1.75)) * sc
		_queue_shadow(wp, sh_d)
		return null
	var mi := MeshInstance3D.new()
	mi.mesh = mesh_q
	mi.position = pos + Vector3(0.0, -0.05, 0.0)
	mi.rotation_degrees = Vector3(-12.0, 45.0, 0.0)
	mi.scale = Vector3(sc, sc, 1.0)
	mi.material_override = mat_u
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func build_riverbank_prop(parent: Node3D, pos: Vector3, kind: int, sc: float = 1.0) -> MeshInstance3D:
	## Hand-Painted Real Tropical Riverbank & Shoreline Life Props (GPU MultiMesh Batched + Water-Edge Shadow!)
	var uv_map: Array[Rect2] = [
		Rect2(0.03, 0.02, 0.44, 0.46),
		Rect2(0.51, 0.06, 0.47, 0.42),
		Rect2(0.02, 0.52, 0.46, 0.46),
		Rect2(0.52, 0.52, 0.46, 0.46),
	]
	var sizes: Array[Vector2] = [
		Vector2(1.95, 2.35), # Cattails
		Vector2(2.65, 1.65), # Driftwood & Wet Pebbles
		Vector2(2.25, 1.85), # Marsh Grass & Water-Hyacinth
		Vector2(1.95, 1.85), # Rope Post & Bamboo Fish-Trap
	]
	var ck: int = clampi(kind, 0, 3)
	var key: String = "r_%d" % ck
	if not _prop_quad_cache.has(key):
		var sz: Vector2 = sizes[ck]
		_prop_quad_cache[key] = _make_quad_uv(sz.x, sz.y, uv_map[ck], true)
	var mesh_q: ArrayMesh = _prop_quad_cache[key] as ArrayMesh
	var mat_r: ShaderMaterial = _get_foliage_card_mat("river", 0.09 if (ck == 0 or ck == 2) else 0.0)
	if _batch_active:
		var wp: Vector3 = _to_world_pos(parent, pos)
		# 3-Point Capsule Colliders along full 2.65m Shoreline Driftwood (1) & solid Mooring Post + Fish-Trap (3) -> ZERO walk-through!
		if ck == 1:
			var dw_ax := Vector2(0.707, -0.707)
			for lo in [-0.78, 0.0, 0.78]:
				ChunkData.add_collider(wp.x + dw_ax.x * lo * sc, wp.z + dw_ax.y * lo * sc, 0.52 * sc)
		elif ck == 3:
			ChunkData.add_collider(wp.x, wp.z, 0.58 * sc)
		var b_rot := Basis.from_euler(Vector3(deg_to_rad(-12.0), deg_to_rad(45.0), 0.0))
		_queue_mm(key, mesh_q, mat_r, Transform3D(b_rot.scaled_local(Vector3(sc, sc, 1.0)), wp + Vector3(0.0, -0.05, 0.0)))
		var sh_d: float = (2.10 if ck == 1 else 1.65) * sc
		_queue_shadow(Vector3(wp.x, maxf(wp.y, ChunkData.WATER_LEVEL_Y), wp.z), sh_d)
		return null
	var mi := MeshInstance3D.new()
	mi.mesh = mesh_q
	mi.position = pos + Vector3(0.0, -0.05, 0.0)
	mi.rotation_degrees = Vector3(-12.0, 45.0, 0.0)
	mi.scale = Vector3(sc, sc, 1.0)
	mi.material_override = mat_r
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func build_painted_foliage_bush(parent: Node3D, pos: Vector3, kind: int, sc: float = 1.0, layers: int = 3) -> Node3D:
	var uv_map: Array[Rect2] = [
		Rect2(0.02, 0.02, 0.46, 0.46), # TL: Giant Fern + Monstera
		Rect2(0.52, 0.02, 0.46, 0.46), # TR: Elephant-Ear + Golden Reeds
		Rect2(0.02, 0.52, 0.46, 0.46), # BL: Woodland Fern + Wildflowers
		Rect2(0.52, 0.52, 0.46, 0.46), # BR: Cascading Stone Ivy
	]
	var mat: ShaderMaterial = _get_foliage_card_mat("tropical", 0.11 if kind != 3 else 0.07)
	var ck: int = clampi(kind, 0, 3)
	if not _bush_quad_cache.has(ck):
		var bw_u: float = 2.35 if ck <= 1 else 1.85
		var bh_u: float = 1.95 if ck <= 1 else 1.55
		_bush_quad_cache[ck] = _make_quad_uv(bw_u, bh_u, uv_map[ck], true)
	var quad: ArrayMesh = _bush_quad_cache[ck] as ArrayMesh
	var cam_fwd_b := Vector3(0.707, 0.0, 0.707)
	var cam_rt_b := Vector3(0.707, 0.0, -0.707)
	var b_rot := Basis.from_euler(Vector3(deg_to_rad(-14.0), deg_to_rad(45.0), 0.0))

	if _batch_active:
		var wp: Vector3 = _to_world_pos(parent, pos)
		wp.y = ChunkData.sample_terrain_y(wp.x, wp.z)
		var nl: int = maxi(1, layers)
		for i in range(nl):
			var frac: float = float(i) / float(maxi(1, nl - 1)) if nl > 1 else 0.5
			var depth_s: float = (frac - 0.5) * 0.65 * sc
			var side_s: float = (0.32 if (i % 2 == 1) else -0.26) * sc if nl > 1 else 0.0
			var lsc: float = (0.88 + (1.0 - absf(frac - 0.5)) * 0.20) * sc
			var lp: Vector3 = wp + cam_fwd_b * depth_s + cam_rt_b * side_s
			lp.y = ChunkData.sample_terrain_y(lp.x, lp.z) - 0.05
			_queue_mm("bush_%d" % ck, quad, mat, Transform3D(b_rot.scaled_local(Vector3(lsc, lsc, 1.0)), lp))
		_queue_shadow(wp, (2.15 if ck <= 1 else 1.65) * sc)
		return null

	var holder := Node3D.new()
	holder.position = pos
	parent.add_child(holder)
	for i in range(maxi(1, layers)):
		var mi := MeshInstance3D.new()
		mi.mesh = quad
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var frac: float = float(i) / float(maxi(1, layers - 1)) if layers > 1 else 0.5
		mi.rotation_degrees = Vector3(-14.0, 45.0, 0.0) # STRICTLY PARALLEL!
		var depth_s: float = (frac - 0.5) * 0.65 * sc
		var side_s: float = (0.32 if (i % 2 == 1) else -0.26) * sc if layers > 1 else 0.0
		mi.position = cam_fwd_b * depth_s + cam_rt_b * side_s + Vector3(0.0, -0.05, 0.0)
		var lsc: float = (0.88 + (1.0 - absf(frac - 0.5)) * 0.20) * sc
		mi.scale = Vector3(lsc, lsc, 1.0)
		holder.add_child(mi)
	return holder


static func build_bamboo_grove(parent: Node3D, pos: Vector3, sc: float = 1.0) -> Node3D:
	ChunkData.add_collider(pos.x, pos.z, 0.72 * sc)
	_add_tight_occluder(_to_world_pos(parent, pos) + Vector3(0.0, 2.1 * sc, 0.0), Vector3(1.35 * sc, 2.0 * sc, 1.35 * sc))
	var mat_c: ShaderMaterial = _get_foliage_card_mat("canopy", 0.16)
	if _bamboo_quad_cache == null:
		_bamboo_quad_cache = _make_quad_uv(3.4, 4.6, Rect2(0.02, 0.52, 0.46, 0.46), true)
	var cam_fwd_bm := Vector3(0.707, 0.0, 0.707)
	var cam_rt_bm := Vector3(0.707, 0.0, -0.707)
	var bm_rot := Basis.from_euler(Vector3(deg_to_rad(-10.0), deg_to_rad(45.0), 0.0))
	if _batch_active:
		var wp: Vector3 = _to_world_pos(parent, pos)
		for i in range(3):
			var depth_s: float = (float(i) - 1.0) * 0.42 * sc
			var side_s: float = (0.48 if i == 1 else (-0.42 if i == 2 else 0.0)) * sc
			var bsc: float = (0.88 + float(i % 2) * 0.16) * sc
			var lp: Vector3 = wp + cam_fwd_bm * depth_s + cam_rt_bm * side_s + Vector3(0.0, -0.08, 0.0)
			_queue_mm("bamboo_grove", _bamboo_quad_cache, mat_c, Transform3D(bm_rot.scaled_local(Vector3(bsc, bsc, 1.0)), lp), GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		_queue_shadow(wp, 2.85 * sc)
		return null
	var holder := Node3D.new()
	holder.position = pos
	parent.add_child(holder)
	for i in range(3):
		var mi := MeshInstance3D.new()
		mi.mesh = _bamboo_quad_cache
		mi.material_override = mat_c
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if i == 0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var depth_s: float = (float(i) - 1.0) * 0.42 * sc
		var side_s: float = (0.48 if i == 1 else (-0.42 if i == 2 else 0.0)) * sc
		mi.position = cam_fwd_bm * depth_s + cam_rt_bm * side_s + Vector3(0.0, -0.08, 0.0)
		mi.rotation_degrees = Vector3(-10.0, 45.0, 0.0)
		var bsc: float = (0.88 + float(i % 2) * 0.16) * sc
		mi.scale = Vector3(bsc, bsc, 1.0)
		holder.add_child(mi)
	return holder


static func build_lotus_patch(parent: Node3D, pos: Vector3, sc: float = 1.0) -> MeshInstance3D:
	var mat_c: ShaderMaterial = _get_foliage_card_mat("canopy", 0.022)
	if _lotus_quad_cache == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var hs: float = 1.08
		var r := Rect2(0.54, 0.54, 0.43, 0.43)
		st.set_normal(Vector3.UP); st.set_uv(Vector2(r.position.x, r.position.y)); st.add_vertex(Vector3(-hs, 0.0, -hs))
		st.set_normal(Vector3.UP); st.set_uv(Vector2(r.end.x, r.position.y));      st.add_vertex(Vector3( hs, 0.0, -hs))
		st.set_normal(Vector3.UP); st.set_uv(Vector2(r.end.x, r.end.y));           st.add_vertex(Vector3( hs, 0.0,  hs))
		st.set_normal(Vector3.UP); st.set_uv(Vector2(r.position.x, r.position.y)); st.add_vertex(Vector3(-hs, 0.0, -hs))
		st.set_normal(Vector3.UP); st.set_uv(Vector2(r.end.x, r.end.y));           st.add_vertex(Vector3( hs, 0.0,  hs))
		st.set_normal(Vector3.UP); st.set_uv(Vector2(r.position.x, r.end.y));      st.add_vertex(Vector3(-hs, 0.0,  hs))
		_lotus_quad_cache = st.commit()
	# Lock 3/4-shaded lotus pads upright toward the 45-deg camera (+-10 deg gentle jitter only -> NEVER upside down!)
	var jitter_deg: float = sin(pos.x * 1.9 + pos.z * 2.3) * 10.0
	var yaw_r: float = deg_to_rad(45.0 + jitter_deg)
	var flip_x: float = -1.0 if int(absf(pos.x * 13.0 + pos.z * 7.0)) % 2 == 1 else 1.0
	if _batch_active:
		var wp: Vector3 = _to_world_pos(parent, pos)
		var lb := Basis(Vector3.UP, yaw_r).scaled_local(Vector3(sc * flip_x, 1.0, sc))
		_queue_mm("lotus_patch", _lotus_quad_cache, mat_c, Transform3D(lb, wp))
		_queue_shadow(Vector3(wp.x, ChunkData.WATER_LEVEL_Y - 0.01, wp.z), 2.20 * sc)
		_queue_water_ring(wp.x, wp.z, 2.55 * sc)
		return null
	var mi := MeshInstance3D.new()
	mi.mesh = _lotus_quad_cache
	mi.position = pos
	mi.rotation.y = yaw_r
	mi.scale = Vector3(sc, 1.0, sc)
	mi.material_override = mat_c
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func _get_cached_organic_rock(key: String, seed_val: float, rx: float, ry: float, rz: float) -> Mesh:
	if _rock_mesh_cache.has(key):
		return _rock_mesh_cache[key] as Mesh
	var m: ArrayMesh = _make_organic_boulder_mesh(seed_val, rx, ry, rz)
	_rock_mesh_cache[key] = m
	return m


static func build_mossy_boulder_cluster(parent: Node3D, pos: Vector3, sc: float = 1.0, with_ferns: bool = true) -> Node3D:
	## Smooth Organic Moss-Topped Forest Boulders (GPU MultiMesh Batched -> ZERO boxy square concrete blocks!)
	ChunkData.add_collider(pos.x, pos.z, 1.38 * sc)
	var rock_m := _get_moss_rock_mat()
	var rock_defs: Array = [
		["org_rock_0", 17.3, Vector3(1.18, 0.78, 1.04), Vector3(0.0, 0.10 * sc, 0.0), 18.0, true],
		["org_rock_1", 41.9, Vector3(0.84, 0.56, 0.76), Vector3(1.05 * sc, 0.04 * sc, 0.32 * sc), 74.0, false],
		["org_rock_2", 73.1, Vector3(0.68, 0.44, 0.62), Vector3(-0.92 * sc, 0.02 * sc, -0.42 * sc), 152.0, false],
	]
	if _batch_active:
		var wp: Vector3 = _to_world_pos(parent, pos)
		_queue_shadow(wp, 3.15 * sc)
		if sc >= 1.12:
			_add_tight_occluder(Vector3(wp.x, wp.y + 0.65 * sc, wp.z), Vector3(1.10 * sc, 0.72 * sc, 1.00 * sc))
		for rd in rock_defs:
			var rsz: Vector3 = rd[2] as Vector3
			var rm: Mesh = _get_cached_organic_rock(str(rd[0]), float(rd[1]), rsz.x, rsz.y, rsz.z)
			var loc_p: Vector3 = rd[3] as Vector3
			var yaw_r: float = deg_to_rad(float(rd[4]) + fposmod(pos.x * 19.0, 120.0))
			var b := Basis(Vector3.UP, yaw_r).scaled_local(Vector3(sc, sc, sc))
			var sh_mode: int = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if bool(rd[5]) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_queue_mm(str(rd[0]), rm, rock_m, Transform3D(b, wp + loc_p), sh_mode)
		if with_ferns:
			if ChunkData.dist_to_highway(wp.x - 0.95 * sc, wp.z + 0.82 * sc) >= 4.0:
				build_painted_foliage_bush(parent, wp + Vector3(-0.95 * sc, 0.0, 0.82 * sc), 2, 0.64 * sc, 2)
			if ChunkData.dist_to_highway(wp.x + 0.72 * sc, wp.z - 0.78 * sc) >= 4.0:
				build_painted_foliage_bush(parent, wp + Vector3(0.72 * sc, 0.0, -0.78 * sc), 0, 0.58 * sc, 2)
		return null

	var holder := Node3D.new()
	holder.position = pos
	parent.add_child(holder)
	if sc >= 1.12:
		var wp_nb: Vector3 = _to_world_pos(parent, pos)
		_add_tight_occluder(Vector3(wp_nb.x, wp_nb.y + 0.65 * sc, wp_nb.z), Vector3(1.10 * sc, 0.72 * sc, 1.00 * sc))
	for rd in rock_defs:
		var rsz: Vector3 = rd[2] as Vector3
		var mi := MeshInstance3D.new()
		mi.mesh = _get_cached_organic_rock(str(rd[0]), float(rd[1]), rsz.x, rsz.y, rsz.z)
		mi.position = rd[3] as Vector3
		mi.rotation_degrees.y = float(rd[4]) + fposmod(pos.x * 19.0, 120.0)
		mi.scale = Vector3(sc, sc, sc)
		mi.material_override = rock_m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if bool(rd[5]) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(mi)

	if with_ferns:
		if ChunkData.dist_to_highway(pos.x - 0.95 * sc, pos.z + 0.82 * sc) >= 4.0:
			build_painted_foliage_bush(holder, Vector3(-0.95 * sc, 0.0, 0.82 * sc), 2, 0.64 * sc, 2)
		if ChunkData.dist_to_highway(pos.x + 0.72 * sc, pos.z - 0.78 * sc) >= 4.0:
			build_painted_foliage_bush(holder, Vector3(0.72 * sc, 0.0, -0.78 * sc), 0, 0.58 * sc, 2)
	return holder


static func _make_organic_boulder_mesh(seed_val: float, rx: float, ry: float, rz: float) -> ArrayMesh:
	## Smooth high-subdivision organically displaced mossy shoreline/plinth boulder (ZERO blocky low-poly facets!)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lat_n: int = 9
	var lon_n: int = 14
	var grid: Array = []
	for il in range(lat_n + 1):
		var v: float = float(il) / float(lat_n)
		var phi: float = v * PI
		var row: Array[Vector3] = []
		for io in range(lon_n + 1):
			var u: float = float(io) / float(lon_n)
			var th: float = u * TAU
			var nx: float = sin(phi) * cos(th)
			var ny: float = cos(phi)
			var nz: float = sin(phi) * sin(th)
			var wob: float = 1.0 + sin(th * 3.0 + seed_val) * 0.13 + cos(phi * 2.5 - seed_val * 1.3) * 0.10 + sin((nx + nz) * 4.5 + seed_val) * 0.06
			var flat_bot: float = 0.55 if ny < 0.0 else 1.0
			row.append(Vector3(nx * rx * wob, ny * ry * wob * flat_bot, nz * rz * wob))
		grid.append(row)
	for il in range(lat_n):
		for io in range(lon_n):
			var p00: Vector3 = grid[il][io]; var p10: Vector3 = grid[il][io + 1]
			var p01: Vector3 = grid[il + 1][io]; var p11: Vector3 = grid[il + 1][io + 1]
			# Outward-facing CCW winding so boulder dome & mossy top render solid (never inside-out!)
			st.set_uv(Vector2(float(io) / float(lon_n), float(il) / float(lat_n))); st.add_vertex(p00)
			st.set_uv(Vector2(float(io + 1) / float(lon_n), float(il + 1) / float(lat_n))); st.add_vertex(p11)
			st.set_uv(Vector2(float(io + 1) / float(lon_n), float(il) / float(lat_n))); st.add_vertex(p10)
			st.set_uv(Vector2(float(io) / float(lon_n), float(il) / float(lat_n))); st.add_vertex(p00)
			st.set_uv(Vector2(float(io) / float(lon_n), float(il + 1) / float(lat_n))); st.add_vertex(p01)
			st.set_uv(Vector2(float(io + 1) / float(lon_n), float(il + 1) / float(lat_n))); st.add_vertex(p11)
	st.generate_normals()
	st.generate_tangents()
	return st.commit()


static func build_wooden_harbor_pier(parent: Node3D) -> Node3D:
	var holder := Node3D.new()
	holder.name = "EmeraldHarborPier"
	parent.add_child(holder)

	var plank_m := _get_wood_mat(false)
	var dark_m := _get_wood_mat(true)
	var stone_m := _get_sandstone_mat()
	var iron_m := _get_iron_mat()
	var rope_m := _get_rope_mat()

	var x_ramp0: float = ChunkData.PIER_RAMP_START_X
	var x0: float = ChunkData.PIER_MIN_X
	var x1: float = ChunkData.PIER_MAX_X
	var zc: float = (ChunkData.PIER_MIN_Z + ChunkData.PIER_MAX_Z) * 0.5
	var pw: float = ChunkData.PIER_MAX_Z - ChunkData.PIER_MIN_Z
	var deck_y: float = ChunkData.PIER_DECK_Y

	# 1. Grounded Stone Quay Apron positioned flush at flat pier entry (x = 5.5..7.0) so sloped timber ramp x=3.2..5.6 NEVER buries hero boots!
	var quay := MeshInstance3D.new()
	var qbm := BoxMesh.new()
	qbm.size = Vector3(1.5, 1.38, pw + 0.45)
	quay.mesh = qbm
	quay.position = Vector3(6.25, deck_y - 0.72, zc)
	quay.material_override = stone_m
	quay.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	holder.add_child(quay)

	# Tuck smooth organic sculpted mossy shoreline boulders against north & south quay corners (ZERO blocky low-poly facets!)
	var rock_q_m := _get_moss_rock_mat()
	for qb in [
		[Vector2(5.1, ChunkData.PIER_MIN_Z - 0.72), Vector3(0.85, 0.55, 0.78), 11.3],
		[Vector2(5.4, ChunkData.PIER_MAX_Z + 0.72), Vector3(0.92, 0.58, 0.82), 27.9],
		[Vector2(6.3, ChunkData.PIER_MAX_Z + 0.55), Vector3(0.58, 0.40, 0.54), 43.1],
	]:
		var qp2: Vector2 = qb[0] as Vector2
		var qsz: Vector3 = qb[1] as Vector3
		var qy: float = ChunkData.sample_terrain_y(qp2.x, qp2.y)
		var b_mi := MeshInstance3D.new()
		b_mi.name = "QuayBoulder"
		b_mi.mesh = _make_organic_boulder_mesh(float(qb[2]), qsz.x, qsz.y, qsz.z)
		b_mi.position = Vector3(qp2.x, qy + qsz.y * 0.15, qp2.y)
		b_mi.material_override = rock_q_m
		b_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		holder.add_child(b_mi)
		ChunkData.add_collider(qp2.x, qp2.y, maxf(qsz.x, qsz.z) * 0.78)

	# 2. Merged Wooden Pier Deck + Exact-Elevation Sloped Approach Ramp (x=3.2..5.6 matches sample_walkable_y to 1mm!)
	var st_light := SurfaceTool.new(); st_light.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_dark := SurfaceTool.new(); st_dark.begin(Mesh.PRIMITIVE_TRIANGLES)

	var ramp_start_y: float = ChunkData.sample_terrain_y(x_ramp0, zc)
	var n_ramp: int = 8
	for ri in range(n_ramp):
		var u: float = (float(ri) + 0.5) / float(n_ramp)
		var rx: float = lerpf(x_ramp0, 5.65, u)
		var ry: float = lerpf(ramp_start_y, deck_y, u)
		var slope_a: float = atan2(deck_y - ramp_start_y, 5.65 - x_ramp0)
		var st_r: SurfaceTool = st_light if (ri % 3 != 0) else st_dark
		# Non-overlapping plank width (0.28m < 0.306m pitch) -> ZERO coplanar Z-fighting on pier approach ramp!
		_append_box_to_st(st_r, Vector3(rx, ry - 0.055, zc), Vector3(0.28, 0.11, pw - 0.25), slope_a)
	# Under-ramp stone/timber side cheeks so ramp looks solidly supported on the shore bank!
	for sz_r in [-1.0, 1.0]:
		_append_box_to_st(st_dark, Vector3(4.45, (ramp_start_y + deck_y) * 0.5 - 0.22, zc + sz_r * (pw * 0.5 - 0.22)), Vector3(2.45, 0.34, 0.22), atan2(deck_y - ramp_start_y, 5.65 - x_ramp0))

	var n_planks: int = 24
	for pi in range(n_planks):
		var px: float = lerpf(6.0, x1 - 0.20, float(pi) / float(n_planks - 1))
		var p_sz := Vector3(0.50, 0.11, pw - 0.18 + (0.14 if (pi % 3 == 0) else 0.0))
		var p_pos := Vector3(px, deck_y - 0.055, zc + (0.04 if (pi % 2 == 0) else -0.04))
		var st_p: SurfaceTool = st_light if (pi % 4 != 0) else st_dark
		_append_box_to_st(st_p, p_pos, p_sz, 0.0)

	# Longitudinal structural support stringers & quay fender timbers (merged into st_dark!)
	var gate_x0: float = x1 - 5.2
	var gate_x1: float = x1 - 2.6
	for sz in [-1.0, 1.0]:
		_append_box_to_st(st_dark, Vector3((x0 + 1.2 + x1) * 0.5, deck_y - 0.20, zc + sz * (pw * 0.5 - 0.35)), Vector3(x1 - x0 - 1.2, 0.22, 0.24), 0.0)
		# Protective side curb rails (leave a real Boat-Boarding Gate Opening on south side at x = gate_x0..gate_x1!)
		if sz < 0.0:
			_append_box_to_st(st_dark, Vector3((5.9 + x1) * 0.5, deck_y + 0.07, zc + sz * (pw * 0.5 - 0.08)), Vector3(x1 - 5.9, 0.12, 0.14), 0.0)
		else:
			_append_box_to_st(st_dark, Vector3((5.9 + gate_x0) * 0.5, deck_y + 0.07, zc + sz * (pw * 0.5 - 0.08)), Vector3(gate_x0 - 5.9, 0.12, 0.14), 0.0)
			_append_box_to_st(st_dark, Vector3((gate_x1 + x1) * 0.5, deck_y + 0.07, zc + sz * (pw * 0.5 - 0.08)), Vector3(x1 - gate_x1, 0.12, 0.14), 0.0)

	# 3-Step Low Wooden Boat-Boarding Landing descending cleanly from Pier Deck (+0.36) -> Boat Gunwale Level (+0.02)!
	var step_xc: float = (gate_x0 + gate_x1) * 0.5
	var step_w: float = gate_x1 - gate_x0 - 0.20
	for sti in range(3):
		var sy: float = deck_y - 0.11 * float(sti + 1)
		var sz_p: float = ChunkData.PIER_MAX_Z + 0.18 + float(sti) * 0.30
		_append_box_to_st(st_light, Vector3(step_xc, sy, sz_p), Vector3(step_w, 0.09, 0.32), 0.0)
		_append_box_to_st(st_dark, Vector3(step_xc - step_w * 0.44, sy - 0.32, sz_p), Vector3(0.14, 0.65, 0.14), 0.0)
		_append_box_to_st(st_dark, Vector3(step_xc + step_w * 0.44, sy - 0.32, sz_p), Vector3(0.14, 0.65, 0.14), 0.0)

	# 3. Merged Mooring Pilings + Wet Collars + Lantern Iron/Glow + Cargo Barrels (cuts Pier from 43 -> ~9 Draw Calls!)
	var glow_m := StandardMaterial3D.new()
	glow_m.albedo_color = Color(1.0, 0.90, 0.58)
	glow_m.emission_enabled = true
	glow_m.emission = Color(1.0, 0.76, 0.30)
	glow_m.emission_energy_multiplier = 2.4
	var st_wet := SurfaceTool.new(); st_wet.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_iron := SurfaceTool.new(); st_iron.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_glow := SurfaceTool.new(); st_glow.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rope_anchor_piling := Vector3(x1 - 0.35, deck_y + 0.30, zc + (pw * 0.5 - 0.15))
	var piling_xs: Array[float] = [x0 + 2.0, x0 + 6.0, x0 + 10.0, x1 - 0.35]
	var lantern_lights: Array[OmniLight3D] = []
	for px_p in piling_xs:
		for sz in [-1.0, 1.0]:
			var pz_p: float = zc + sz * (pw * 0.5 - 0.15)
			ChunkData.add_collider(px_p, pz_p, 0.30)
			# Symmetric Harbor Lanterns on BOTH entrance posts & BOTH far pier-tip posts!
			var is_lamp_post: bool = (px_p > x1 - 1.0) or (px_p < x0 + 2.5)
			var post_h: float = 4.3 if is_lamp_post else 3.2
			var post_c := Vector3(px_p, deck_y - 0.65 + (post_h - 3.2) * 0.5, pz_p)
			_append_cyl_to_st(st_dark, post_c, 0.16, 0.21, post_h, 8)
			# Dark wet mossy waterline collar + gentle animated water-contact foam ring around every submerged pier piling!
			_append_cyl_to_st(st_wet, Vector3(px_p, ChunkData.WATER_LEVEL_Y - 0.05, pz_p), 0.21, 0.22, 0.42, 8)
			if _batch_active:
				_queue_water_ring(px_p, pz_p, 1.25)
			if px_p > x1 - 1.0 and sz > 0.0:
				rope_anchor_piling = Vector3(px_p, deck_y + 0.30, pz_p)

			if is_lamp_post:
				var top_y: float = deck_y + 2.02
				var inward_z: float = -sz * 0.52
				var arm_pts: Array[Vector3] = [
					Vector3(px_p, top_y - 0.20, pz_p),
					Vector3(px_p, top_y + 0.16, pz_p + inward_z * 0.45),
					Vector3(px_p, top_y + 0.12, pz_p + inward_z * 0.92),
					Vector3(px_p, top_y - 0.12, pz_p + inward_z),
				]
				_append_curved_branch(st_iron, arm_pts, [0.045, 0.036, 0.032, 0.026], 6, 1.0)
				var lx: float = px_p
				var lz: float = pz_p + inward_z
				_append_cyl_to_st(st_iron, Vector3(lx, top_y - 0.16, lz), 0.04, 0.24, 0.14, 6)
				_append_cyl_to_st(st_glow, Vector3(lx, top_y - 0.35, lz), 0.16, 0.13, 0.28, 6)
				_append_cyl_to_st(st_iron, Vector3(lx, top_y - 0.51, lz), 0.16, 0.09, 0.07, 6)
				if (px_p > x1 - 1.0 and sz < 0.0) or (px_p < x0 + 2.5 and sz < 0.0):
					var pl_l := OmniLight3D.new()
					pl_l.position = Vector3(lx, top_y - 0.30, lz)
					pl_l.light_color = Color(1.0, 0.78, 0.38)
					pl_l.light_energy = 1.65
					pl_l.omni_range = 9.5
					holder.add_child(pl_l)
					lantern_lights.append(pl_l)

	# Harbor Cargo Barrels (merged into st_light + st_iron, with Solid Colliders!)
	for br in [[Vector3(5.6, deck_y + 0.36, ChunkData.PIER_MIN_Z + 0.62), 0.30, 0.74], [Vector3(6.25, deck_y + 0.32, ChunkData.PIER_MIN_Z + 0.52), 0.26, 0.64]]:
		var b_pos: Vector3 = br[0] as Vector3
		var br_r: float = float(br[1])
		var br_h: float = float(br[2])
		ChunkData.add_collider(b_pos.x, b_pos.z, br_r + 0.14)
		_append_cyl_to_st(st_light, b_pos, br_r * 0.88, br_r * 0.92, br_h, 10)
		for hy_b in [-br_h * 0.26, br_h * 0.26]:
			_append_cyl_to_st(st_iron, b_pos + Vector3(0.0, hy_b, 0.0), br_r * 0.96, br_r * 0.96, 0.06, 10)

	# Pier Storytelling Props: Open Slatted Wooden Fish Crate (w/ 4 fresh silver-blue harbor fish!) + Rolled Sailcloth Bundle!
	var crate_p := Vector3(7.12, deck_y, ChunkData.PIER_MIN_Z + 0.56)
	ChunkData.add_collider(crate_p.x, crate_p.z, 0.42)
	_append_box_to_st(st_light, crate_p + Vector3(0.0, 0.04, 0.0), Vector3(0.76, 0.06, 0.52), 0.0) # Crate bottom
	for c_sy in [0.14, 0.28]:
		# Slats inset 0.015m inside corner posts -> ZERO coplanar Z-fighting on fish crate corners!
		_append_box_to_st(st_light, crate_p + Vector3(0.0, c_sy, -0.228), Vector3(0.74, 0.09, 0.044), 0.0)
		_append_box_to_st(st_light, crate_p + Vector3(0.0, c_sy,  0.228), Vector3(0.74, 0.09, 0.044), 0.0)
		_append_box_to_st(st_light, crate_p + Vector3(-0.358, c_sy, 0.0), Vector3(0.044, 0.09, 0.46), 0.0)
		_append_box_to_st(st_light, crate_p + Vector3( 0.358, c_sy, 0.0), Vector3(0.044, 0.09, 0.46), 0.0)
	for cx_c in [-0.36, 0.36]:
		for cz_c in [-0.23, 0.23]:
			_append_box_to_st(st_dark, crate_p + Vector3(cx_c, 0.18, cz_c), Vector3(0.07, 0.34, 0.07), 0.0)
	var st_fish := SurfaceTool.new(); st_fish.begin(Mesh.PRIMITIVE_TRIANGLES)
	for f_cfg in [
		[Vector3(-0.14, 0.24, -0.06), 0.25, 0.16],
		[Vector3( 0.08, 0.26,  0.04), -0.35, 0.17],
		[Vector3( 0.18, 0.22, -0.08), 0.62, 0.15],
		[Vector3(-0.04, 0.28,  0.09), -0.18, 0.15],
	]:
		var fp_c: Vector3 = crate_p + (f_cfg[0] as Vector3)
		var fyaw: float = float(f_cfg[1])
		var flen: float = float(f_cfg[2])
		var fb := Basis.from_euler(Vector3(0.18, fyaw, 0.0))
		_append_ellipsoid_to_st(st_fish, fp_c, flen, 0.055, 0.068, 8, 4, fb)
		_append_ellipsoid_to_st(st_fish, fp_c + fb * Vector3(flen * 0.92, 0.0, 0.0), 0.055, 0.025, 0.065, 6, 3, fb)
	st_fish.generate_normals()
	var fish_mat := StandardMaterial3D.new()
	fish_mat.albedo_color = Color(0.56, 0.72, 0.80)
	fish_mat.metallic = 0.22
	fish_mat.roughness = 0.28
	var fish_mi := MeshInstance3D.new()
	fish_mi.name = "PierCrateFishMerged"
	fish_mi.mesh = st_fish.commit()
	fish_mi.material_override = fish_mat
	fish_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(fish_mi)

	# Rolled Cream-Ochre Sailcloth Bundle resting beside the cargo barrels!
	var st_sail := SurfaceTool.new(); st_sail.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sail_p := Vector3(5.22, deck_y + 0.13, ChunkData.PIER_MIN_Z + 1.06)
	ChunkData.add_collider(sail_p.x, sail_p.z, 0.36)
	var sail_b := Basis.from_euler(Vector3(0.0, 0.28, PI * 0.5))
	_append_cyl_to_st(st_sail, sail_p, 0.125, 0.132, 1.05, 10, sail_b)
	st_sail.generate_normals()
	var sail_mat := StandardMaterial3D.new()
	sail_mat.albedo_color = Color(0.84, 0.78, 0.64)
	sail_mat.roughness = 0.92
	var sail_mi := MeshInstance3D.new()
	sail_mi.name = "PierRolledSailcloth"
	sail_mi.mesh = st_sail.commit()
	sail_mi.material_override = sail_mat
	sail_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(sail_mi)

	st_light.generate_normals()
	var mi_pl := MeshInstance3D.new()
	mi_pl.name = "PierLightWoodMerged"
	mi_pl.mesh = st_light.commit()
	mi_pl.material_override = plank_m
	mi_pl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(mi_pl)

	st_dark.generate_normals()
	var mi_dk := MeshInstance3D.new()
	mi_dk.name = "PierDarkWoodMerged"
	mi_dk.mesh = st_dark.commit()
	mi_dk.material_override = dark_m
	mi_dk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	holder.add_child(mi_dk)

	st_wet.generate_normals()
	var mi_wet := MeshInstance3D.new()
	mi_wet.name = "PierWetCollarsMerged"
	mi_wet.mesh = st_wet.commit()
	mi_wet.material_override = _get_wet_collar_mat()
	mi_wet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(mi_wet)

	st_iron.generate_normals()
	var mi_ir := MeshInstance3D.new()
	mi_ir.name = "PierIronMerged"
	mi_ir.mesh = st_iron.commit()
	mi_ir.material_override = iron_m
	mi_ir.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(mi_ir)

	st_glow.generate_normals()
	var mi_gl := MeshInstance3D.new()
	mi_gl.name = "PierLanternGlassMerged"
	mi_gl.mesh = st_glow.commit()
	mi_gl.material_override = glow_m
	mi_gl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(mi_gl)

	# Draped Catenary Hemp Rope Safety Handrails between pier pilings (leaving the Boat-Boarding Gate open on south bay!)
	var st_rail := SurfaceTool.new(); st_rail.begin(Mesh.PRIMITIVE_TRIANGLES)
	for sz in [-1.0, 1.0]:
		var pz_r: float = zc + sz * (pw * 0.5 - 0.15)
		for pi_r in range(piling_xs.size() - 1):
			# Leave last bay on South side open for the Boat-Boarding Steps!
			if sz > 0.0 and pi_r == piling_xs.size() - 2:
				continue
			var p_a := Vector3(piling_xs[pi_r], deck_y + 0.80, pz_r)
			var p_b := Vector3(piling_xs[pi_r + 1], deck_y + 0.80, pz_r)
			var pts_r: Array[Vector3] = []
			var rads_r: Array[float] = []
			for ki in range(7):
				var t: float = float(ki) / 6.0
				pts_r.append(p_a.lerp(p_b, t) + Vector3(0.0, -sin(t * PI) * 0.20, 0.0))
				rads_r.append(0.036)
			_append_curved_branch(st_rail, pts_r, rads_r, 5, 1.0)
	st_rail.generate_normals()
	var rail_mi := MeshInstance3D.new()
	rail_mi.name = "PierRopeHandrails"
	rail_mi.mesh = st_rail.commit()
	rail_mi.material_override = rope_m
	rail_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(rail_mi)

	var coil := MeshInstance3D.new()
	var tm_c := TorusMesh.new(); tm_c.inner_radius = 0.14; tm_c.outer_radius = 0.34; tm_c.rings = 10; tm_c.ring_segments = 8
	coil.mesh = tm_c; coil.position = Vector3(6.05, deck_y + 0.07, ChunkData.PIER_MAX_Z - 0.62); coil.material_override = rope_m
	coil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(coil)
	holder.set_meta("lantern_lights", lantern_lights)

	# 4. Lofted Curved Handcrafted Wooden Explorer Rowboat (CW front-facing outer+inner hull + dry interior floor above water!)
	var boat := Node3D.new()
	# Float height +0.23m keeps inner bilge floor strictly above WATER_LEVEL_Y -> ZERO bay water bleed into bow/stern!
	var boat_wpos := Vector3(x1 - 3.65, ChunkData.WATER_LEVEL_Y + 0.23, ChunkData.PIER_MAX_Z + 2.02)
	boat.position = boat_wpos
	boat.rotation_degrees.y = -11.0
	boat.set_meta("base_y", boat_wpos.y)
	holder.add_child(boat)
	holder.set_meta("boat_node", boat)
	if _batch_active:
		_queue_shadow(Vector3(boat_wpos.x, ChunkData.WATER_LEVEL_Y - 0.01, boat_wpos.z), 4.3)
		_queue_water_ring(boat_wpos.x, boat_wpos.z, 4.4)

	# Lofted Thick-Walled Curved Wooden Clinker Hull (5.5cm real gunwale thickness, proper Godot CW winding -> ZERO holes, ZERO Z-fighting!)
	var st_hull := SurfaceTool.new(); st_hull.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hull_xs: Array[float] = [-1.85, -1.55, -1.10, -0.55, 0.0, 0.55, 1.10, 1.60, 2.05, 2.38]
	var hull_hw: Array[float] = [ 0.38,  0.58,  0.74,  0.82, 0.84, 0.80, 0.68, 0.48, 0.22, 0.02]
	var hull_sheer: Array[float] = [0.42, 0.38, 0.34, 0.31, 0.30, 0.31, 0.35, 0.42, 0.52, 0.60]
	var hull_keel: Array[float]  = [-0.14, -0.20, -0.24, -0.26, -0.26, -0.25, -0.22, -0.15, -0.02, 0.28]
	var prof_out: Array = []
	var prof_in: Array = []
	for si in range(hull_xs.size()):
		var hx: float = hull_xs[si]
		var hw: float = hull_hw[si]
		var sh_y: float = hull_sheer[si]
		var kl_y: float = hull_keel[si]
		var ring_o: Array[Vector3] = [
			Vector3(hx, sh_y, -hw),
			Vector3(hx, lerpf(kl_y, sh_y, 0.45), -hw * 0.86),
			Vector3(hx, kl_y + 0.04, -hw * 0.45),
			Vector3(hx, kl_y, 0.0),
			Vector3(hx, kl_y + 0.04,  hw * 0.45),
			Vector3(hx, lerpf(kl_y, sh_y, 0.45),  hw * 0.86),
			Vector3(hx, sh_y,  hw),
		]
		var hwi: float = maxf(0.008, hw - 0.055)
		var kl_i: float = kl_y + 0.055
		var ring_i: Array[Vector3] = [
			Vector3(hx, sh_y, -hwi),
			Vector3(hx, lerpf(kl_i, sh_y, 0.45), -hwi * 0.86),
			Vector3(hx, kl_i + 0.03, -hwi * 0.45),
			Vector3(hx, kl_i, 0.0),
			Vector3(hx, kl_i + 0.03,  hwi * 0.45),
			Vector3(hx, lerpf(kl_i, sh_y, 0.45),  hwi * 0.86),
			Vector3(hx, sh_y,  hwi),
		]
		prof_out.append(ring_o)
		prof_in.append(ring_i)
	for si in range(prof_out.size() - 1):
		var ro0: Array = prof_out[si]; var ro1: Array = prof_out[si + 1]
		var ri0: Array = prof_in[si];  var ri1: Array = prof_in[si + 1]
		for pi_h in range(6):
			# Outer hull skin (Godot CW front-facing -> outward normal catching warm sunlight!)
			var a0: Vector3 = ro0[pi_h]; var a1: Vector3 = ro0[pi_h + 1]
			var b0: Vector3 = ro1[pi_h]; var b1: Vector3 = ro1[pi_h + 1]
			st_hull.set_uv(Vector2(float(si) * 0.2, float(pi_h) * 0.2)); st_hull.add_vertex(a0)
			st_hull.set_uv(Vector2(float(si + 1) * 0.2, float(pi_h + 1) * 0.2)); st_hull.add_vertex(b1)
			st_hull.set_uv(Vector2(float(si + 1) * 0.2, float(pi_h) * 0.2)); st_hull.add_vertex(b0)
			st_hull.set_uv(Vector2(float(si) * 0.2, float(pi_h) * 0.2)); st_hull.add_vertex(a0)
			st_hull.set_uv(Vector2(float(si) * 0.2, float(pi_h + 1) * 0.2)); st_hull.add_vertex(a1)
			st_hull.set_uv(Vector2(float(si + 1) * 0.2, float(pi_h + 1) * 0.2)); st_hull.add_vertex(b1)
			# Inner hull skin (Godot CW inward-facing -> 100% solid interior walls & bottom, ZERO see-through!)
			var ia0: Vector3 = ri0[pi_h]; var ia1: Vector3 = ri0[pi_h + 1]
			var ib0: Vector3 = ri1[pi_h]; var ib1: Vector3 = ri1[pi_h + 1]
			st_hull.set_uv(Vector2(float(si) * 0.2, float(pi_h) * 0.2)); st_hull.add_vertex(ia0)
			st_hull.set_uv(Vector2(float(si + 1) * 0.2, float(pi_h) * 0.2)); st_hull.add_vertex(ib0)
			st_hull.set_uv(Vector2(float(si + 1) * 0.2, float(pi_h + 1) * 0.2)); st_hull.add_vertex(ib1)
			st_hull.set_uv(Vector2(float(si) * 0.2, float(pi_h) * 0.2)); st_hull.add_vertex(ia0)
			st_hull.set_uv(Vector2(float(si + 1) * 0.2, float(pi_h + 1) * 0.2)); st_hull.add_vertex(ib1)
			st_hull.set_uv(Vector2(float(si) * 0.2, float(pi_h + 1) * 0.2)); st_hull.add_vertex(ia1)
		# Solid top gunwale rail caps (+Y upward normal!) on port (idx 0) & starboard (idx 6) edges!
		for gi in [0, 6]:
			var go0: Vector3 = ro0[gi]; var go1: Vector3 = ro1[gi]
			var gi0: Vector3 = ri0[gi]; var gi1: Vector3 = ri1[gi]
			if gi == 0:
				st_hull.set_uv(Vector2(0.0, 0.0)); st_hull.add_vertex(go0)
				st_hull.set_uv(Vector2(1.0, 0.0)); st_hull.add_vertex(go1)
				st_hull.set_uv(Vector2(1.0, 1.0)); st_hull.add_vertex(gi1)
				st_hull.set_uv(Vector2(0.0, 0.0)); st_hull.add_vertex(go0)
				st_hull.set_uv(Vector2(1.0, 1.0)); st_hull.add_vertex(gi1)
				st_hull.set_uv(Vector2(0.0, 1.0)); st_hull.add_vertex(gi0)
			else:
				st_hull.set_uv(Vector2(0.0, 0.0)); st_hull.add_vertex(gi0)
				st_hull.set_uv(Vector2(1.0, 0.0)); st_hull.add_vertex(gi1)
				st_hull.set_uv(Vector2(1.0, 1.0)); st_hull.add_vertex(go1)
				st_hull.set_uv(Vector2(0.0, 0.0)); st_hull.add_vertex(gi0)
				st_hull.set_uv(Vector2(1.0, 1.0)); st_hull.add_vertex(go1)
				st_hull.set_uv(Vector2(0.0, 1.0)); st_hull.add_vertex(go0)
	# Stern transom solid outer (-X) & inner (+X) closing caps!
	var sr: Array = prof_out[0]
	var sri: Array = prof_in[0]
	for pi_s in range(1, 6):
		st_hull.set_uv(Vector2(0.0, 0.0)); st_hull.add_vertex(sr[0])
		st_hull.set_uv(Vector2(1.0, 1.0)); st_hull.add_vertex(sr[pi_s + 1])
		st_hull.set_uv(Vector2(0.5, 0.5)); st_hull.add_vertex(sr[pi_s])
		st_hull.set_uv(Vector2(0.0, 0.0)); st_hull.add_vertex(sri[0])
		st_hull.set_uv(Vector2(0.5, 0.5)); st_hull.add_vertex(sri[pi_s])
		st_hull.set_uv(Vector2(1.0, 1.0)); st_hull.add_vertex(sri[pi_s + 1])
	st_hull.generate_normals()
	var hull_mi := MeshInstance3D.new()
	hull_mi.mesh = st_hull.commit()
	hull_mi.material_override = plank_m
	hull_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	boat.add_child(hull_mi)

	# Interior dry floorboards (tucked snugly INSIDE hull & ABOVE WATER_LEVEL_Y -> ZERO water bleed & ZERO bow poke-through!)
	var st_in := SurfaceTool.new(); st_in.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_box_to_st(st_in, Vector3(-0.18, -0.05, 0.0), Vector3(2.15, 0.06, 0.68), 0.0)
	_append_box_to_st(st_in, Vector3(-0.72, 0.19, 0.0), Vector3(0.36, 0.07, 1.34), 0.0)
	_append_box_to_st(st_in, Vector3( 0.48, 0.19, 0.0), Vector3(0.36, 0.07, 1.30), 0.0)
	_append_box_to_st(st_in, Vector3(-1.42, 0.22, 0.0), Vector3(0.42, 0.07, 0.88), 0.0)
	st_in.generate_normals()
	var in_mi := MeshInstance3D.new()
	in_mi.mesh = st_in.commit()
	in_mi.material_override = dark_m
	boat.add_child(in_mi)

	# 2 Handcrafted Wooden Oars tucked cleanly inside boat gunwales (ZERO step-clipping!)
	for oi in [-1.0, 1.0]:
		var oar := Node3D.new()
		oar.position = Vector3(-0.08, 0.25, oi * 0.28)
		oar.rotation_degrees = Vector3(0.0, oi * 6.5, -3.5)
		boat.add_child(oar)
		var sh_m := MeshInstance3D.new()
		var scm := CylinderMesh.new(); scm.top_radius = 0.030; scm.bottom_radius = 0.034; scm.height = 2.02; scm.radial_segments = 6
		sh_m.mesh = scm; sh_m.rotation_degrees.z = 90.0; sh_m.material_override = plank_m
		oar.add_child(sh_m)
		var bld := MeshInstance3D.new()
		var blm := BoxMesh.new(); blm.size = Vector3(0.56, 0.025, 0.15)
		bld.mesh = blm; bld.position = Vector3(-0.92, 0.0, 0.0); bld.material_override = dark_m
		oar.add_child(bld)

	# Catenary Hemp Mooring Rope draped cleanly FORWARD from Rowboat Bow Tip to Front Pier Piling (never crosses boat/oars!)
	var bow_world: Vector3 = boat_wpos + Vector3(2.30, 0.56, 0.0).rotated(Vector3.UP, deg_to_rad(-11.0))
	var st_rope := SurfaceTool.new(); st_rope.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r_pts: Array[Vector3] = []
	var r_rads: Array[float] = []
	for ri_c in range(9):
		var t: float = float(ri_c) / 8.0
		var sag: float = sin(t * PI) * 0.34
		r_pts.append(rope_anchor_piling.lerp(bow_world, t) + Vector3(0.0, -sag, 0.0))
		r_rads.append(0.030)
	_append_curved_branch(st_rope, r_pts, r_rads, 5, 1.0)
	st_rope.generate_normals()
	var rope_mi := MeshInstance3D.new()
	rope_mi.name = "MooringRope"
	rope_mi.mesh = st_rope.commit()
	rope_mi.material_override = rope_m
	holder.add_child(rope_mi)
	return holder


static func build_camp_outpost(parent: Node3D) -> Node3D:
	## Handcrafted Emerald Harbor Camp Rest Bay — set cleanly SOUTH of the 6.5m Car Highway (ZERO road obstruction!)
	## Features: Pitched Explorer Canvas Canopy Tent sheltering Crates & Sack, Rain-Reactive Campfire, Heartwood Log Bench & Weathered Waystone!
	var holder := Node3D.new()
	holder.name = "EmeraldCampOutpost"
	var cx: float = -3.0
	var cz: float = 8.4
	var cy: float = ChunkData.sample_terrain_y(cx, cz)
	holder.position = Vector3(cx, cy, cz)
	parent.add_child(holder)

	var st_m := _get_sandstone_mat()
	var rock_m := _get_moss_rock_mat()
	var wd_m := _get_wood_mat(false)
	var dk_m := _get_wood_mat(true)
	var bark_m := _get_bark_mat(false)
	var char_m := _get_charred_wood_mat()
	var ir_m := _get_iron_mat()
	var bur_m := _get_burlap_mat()
	var can_m := _get_canvas_mat()
	var rope_m := _get_rope_mat()

	# Solid Colliders for Camp Landmarks — ALL 4 Tent Corners, Burlap Sack, 3-point Log Bench, Campfire & Waystone!
	ChunkData.add_collider(cx - 3.0, cz - 1.4, 1.05) # Waystone
	_add_tight_occluder(Vector3(cx - 3.0, cy + 1.50, cz - 1.4), Vector3(0.44, 1.40, 0.44))
	_add_tight_occluder(Vector3(cx - 1.4, cy + 1.25, cz + 1.6), Vector3(1.12, 0.85, 0.92))
	ChunkData.add_collider(cx + 2.2, cz - 0.8, 0.78) # Campfire (clean wide walking gap between fire & bench!)
	ChunkData.add_collider(cx - 1.4, cz + 1.6, 1.30) # Tent Crates Center
	# 4 Tent Corner Posts + Burlap Sack (rotated 22 deg around (-1.4, 1.6))
	var t_ang: float = deg_to_rad(22.0)
	for tc in [Vector2(-1.32, -1.08), Vector2(1.32, -1.08), Vector2(-1.32, 1.08), Vector2(1.32, 1.08), Vector2(-0.98, 0.25)]:
		var rt: Vector2 = (tc as Vector2).rotated(-t_ang)
		ChunkData.add_collider(cx - 1.4 + rt.x, cz + 1.6 + rt.y, 0.42)
	# 3-Point Capsule Colliders along full 2.2m Log Bench (rotated 12 deg at (2.0, 1.6)) -> solid yet zero fire-pinch!
	var b_ang: float = deg_to_rad(12.0)
	for bx_o in [-0.90, 0.0, 0.90]:
		var rb: Vector2 = Vector2(bx_o, 0.0).rotated(-b_ang)
		ChunkData.add_collider(cx + 2.0 + rb.x, cz + 1.6 + rb.y, 0.34)

	# 1. Weathered Ancient Carved Waystone (organic mossy boulder-plinth + tilted monolith + recessed vertical rune slits!)
	var w_loc := Vector3(-3.0, 0.0, -1.4)
	if _batch_active:
		_queue_shadow(Vector3(cx - 3.0, cy, cz - 1.4), 2.85)
	var base := MeshInstance3D.new()
	base.name = "WaystonePlinth"
	base.mesh = _make_organic_boulder_mesh(77.5, 1.28, 0.38, 1.20)
	base.position = w_loc + Vector3(0.0, 0.14, 0.0)
	base.material_override = rock_m
	holder.add_child(base)

	var way_nd := Node3D.new()
	way_nd.position = w_loc + Vector3(0.0, 0.28, 0.0)
	way_nd.rotation_degrees = Vector3(2.8, 24.0, -3.4)
	holder.add_child(way_nd)
	var obel := MeshInstance3D.new()
	var obm := CylinderMesh.new()
	obm.top_radius = 0.38; obm.bottom_radius = 0.56; obm.height = 2.65; obm.radial_segments = 8
	obel.mesh = obm; obel.position.y = 1.28; obel.material_override = st_m
	obel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	way_nd.add_child(obel)
	var cap_s := MeshInstance3D.new()
	var csm := CylinderMesh.new()
	csm.top_radius = 0.08; csm.bottom_radius = 0.42; csm.height = 0.48; csm.radial_segments = 8
	cap_s.mesh = csm; cap_s.position.y = 2.82; cap_s.material_override = rock_m
	way_nd.add_child(cap_s)
	var collar := MeshInstance3D.new()
	var clm := CylinderMesh.new()
	clm.top_radius = 0.46; clm.bottom_radius = 0.49; clm.height = 0.48; clm.radial_segments = 8
	collar.mesh = clm; collar.position.y = 1.76; collar.material_override = rock_m
	way_nd.add_child(collar)
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.22, 0.94, 0.74)
	rmat.emission_enabled = true
	rmat.emission = Color(0.18, 0.88, 0.70)
	rmat.emission_energy_multiplier = 2.2
	var st_runes := SurfaceTool.new(); st_runes.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ri_g in range(6):
		var ga: float = (float(ri_g) / 6.0) * TAU
		var r_pos := Vector3(cos(ga) * 0.47, 1.76, sin(ga) * 0.47)
		var r_sz := Vector3(0.065, 0.34 if (ri_g % 2 == 0) else 0.24, 0.065)
		_append_box_to_st(st_runes, r_pos, r_sz, 0.0)
	st_runes.generate_normals()
	var slit := MeshInstance3D.new()
	slit.name = "WaystoneRunesMerged"
	slit.mesh = st_runes.commit()
	slit.material_override = rmat
	slit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	way_nd.add_child(slit)
	build_painted_foliage_bush(holder, Vector3(-3.6, 0.0, -0.7), 3, 0.70, 2)
	build_painted_foliage_bush(holder, Vector3(-2.4, 0.0, -2.0), 2, 0.50, 1)

	# 2. Merged Handcrafted Rain-Reactive Explorer Campfire (cuts 19 tiny MeshInstances -> 4 merged meshes, ZERO wasted shadows!)
	var fire_pos := Vector3(2.2, 0.0, -0.8)
	if _batch_active:
		_queue_shadow(Vector3(cx + 2.2, cy, cz - 0.8), 2.35)
	var rng_f := RandomNumberGenerator.new()
	rng_f.seed = 40499
	var st_fstones := SurfaceTool.new(); st_fstones.begin(Mesh.PRIMITIVE_TRIANGLES)
	for si in range(9):
		var a: float = (float(si) / 9.0) * TAU + rng_f.randf_range(-0.14, 0.14)
		var rad_s: float = rng_f.randf_range(0.18, 0.27)
		var h_s: float = rng_f.randf_range(0.11, 0.17)
		var sp_p := fire_pos + Vector3(cos(a) * rng_f.randf_range(0.64, 0.78), 0.08, sin(a) * rng_f.randf_range(0.64, 0.78))
		var rb_s := Basis.from_euler(Vector3(deg_to_rad(rng_f.randf_range(-18, 18)), deg_to_rad(rng_f.randf_range(0, 360)), deg_to_rad(rng_f.randf_range(-18, 18))))
		_append_ellipsoid_to_st(st_fstones, sp_p, rad_s, h_s, rad_s, 7, 4, rb_s)
	st_fstones.generate_normals()
	var rmi := MeshInstance3D.new()
	rmi.name = "CampfireStonesMerged"
	rmi.mesh = st_fstones.commit()
	rmi.material_override = rock_m
	rmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(rmi)

	var ash := MeshInstance3D.new()
	var acm := CylinderMesh.new(); acm.top_radius = 0.44; acm.bottom_radius = 0.58; acm.height = 0.10; acm.radial_segments = 10
	ash.mesh = acm; ash.position = fire_pos + Vector3(0.0, 0.04, 0.0)
	var ash_m := StandardMaterial3D.new()
	ash_m.albedo_color = Color(0.11, 0.08, 0.07)
	ash_m.roughness = 0.98
	ash.material_override = ash_m
	ash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(ash)

	var coal_m := StandardMaterial3D.new()
	coal_m.albedo_color = Color(0.28, 0.08, 0.04)
	coal_m.emission_enabled = true
	coal_m.emission = Color(1.0, 0.30, 0.05)
	coal_m.emission_energy_multiplier = 1.35
	var st_coals := SurfaceTool.new(); st_coals.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ci_f in range(5):
		var ca_f: float = (float(ci_f) / 5.0) * TAU + 0.5
		_append_ellipsoid_to_st(st_coals, fire_pos + Vector3(cos(ca_f) * 0.20, 0.08, sin(ca_f) * 0.20), 0.085, 0.045, 0.085, 6, 3)
	st_coals.generate_normals()
	var coal := MeshInstance3D.new()
	coal.name = "CampfireCoalsMerged"
	coal.mesh = st_coals.commit()
	coal.material_override = coal_m
	coal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(coal)

	var st_flogs := SurfaceTool.new(); st_flogs.begin(Mesh.PRIMITIVE_TRIANGLES)
	for li in range(4):
		var la: float = (float(li) / 4.0) * TAU + 0.35
		var lg_p := fire_pos + Vector3(cos(la) * 0.16, 0.19, sin(la) * 0.16)
		var lg_b := Basis.from_euler(Vector3(deg_to_rad(68.0), la, 0.0))
		_append_cyl_to_st(st_flogs, lg_p, 0.07, 0.095, 1.05, 6, lg_b)
	st_flogs.generate_normals()
	var lg := MeshInstance3D.new()
	lg.name = "CampfireLogsMerged"
	lg.mesh = st_flogs.commit()
	lg.material_override = char_m
	lg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(lg)

	# Forged Iron Tripod + Hanging Cast-Iron Hunter Stew Pot simmering over the Campfire!
	var st_tripod := SurfaceTool.new(); st_tripod.begin(Mesh.PRIMITIVE_TRIANGLES)
	var apex_p := fire_pos + Vector3(0.0, 1.48, 0.0)
	for ti in range(3):
		var ta: float = 0.42 + (float(ti) / 3.0) * TAU
		var foot_p := fire_pos + Vector3(cos(ta) * 0.72, 0.02, sin(ta) * 0.72)
		var mid_p := foot_p.lerp(apex_p, 0.52) + Vector3(cos(ta) * 0.04, 0.04, sin(ta) * 0.04)
		var top_tip := apex_p + Vector3(-cos(ta) * 0.08, 0.14, -sin(ta) * 0.08)
		_append_curved_branch(st_tripod, [foot_p, mid_p, apex_p, top_tip], [0.028, 0.024, 0.022, 0.016], 6, 1.0)
	# Iron apex collar, hanging chain rod, bail arch & cast-iron cauldron belly!
	_append_cyl_to_st(st_tripod, apex_p, 0.048, 0.048, 0.09, 8)
	_append_cyl_to_st(st_tripod, fire_pos + Vector3(0.0, 1.24, 0.0), 0.014, 0.014, 0.48, 6)
	var pot_c := fire_pos + Vector3(0.0, 0.80, 0.0)
	_append_ellipsoid_to_st(st_tripod, pot_c, 0.25, 0.19, 0.25, 10, 6)
	_append_cyl_to_st(st_tripod, pot_c + Vector3(0.0, 0.14, 0.0), 0.24, 0.22, 0.055, 10)
	_append_curved_branch(st_tripod, [
		pot_c + Vector3(-0.23, 0.14, 0.0),
		pot_c + Vector3(-0.14, 0.30, 0.0),
		pot_c + Vector3( 0.00, 0.34, 0.0),
		pot_c + Vector3( 0.14, 0.30, 0.0),
		pot_c + Vector3( 0.23, 0.14, 0.0),
	], [0.014, 0.014, 0.016, 0.014, 0.014], 5, 1.0)
	st_tripod.generate_normals()
	var iron_pot_m := StandardMaterial3D.new()
	iron_pot_m.albedo_color = Color(0.14, 0.13, 0.14)
	iron_pot_m.metallic = 0.55
	iron_pot_m.roughness = 0.58
	var tripod_mi := MeshInstance3D.new()
	tripod_mi.name = "CampfireTripodPotMerged"
	tripod_mi.mesh = st_tripod.commit()
	tripod_mi.material_override = iron_pot_m
	tripod_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(tripod_mi)

	# Warm golden-saffron simmering broth inside the hanging cast-iron pot!
	var stew_mi := MeshInstance3D.new()
	stew_mi.name = "CampfireStewBroth"
	var stew_cm := CylinderMesh.new(); stew_cm.top_radius = 0.205; stew_cm.bottom_radius = 0.19; stew_cm.height = 0.04; stew_cm.radial_segments = 10
	stew_mi.mesh = stew_cm
	stew_mi.position = pot_c + Vector3(0.0, 0.155, 0.0)
	var stew_m := StandardMaterial3D.new()
	stew_m.albedo_color = Color(0.88, 0.48, 0.14)
	stew_m.roughness = 0.25
	stew_m.emission_enabled = true
	stew_m.emission = Color(0.95, 0.52, 0.12)
	stew_m.emission_energy_multiplier = 0.42
	stew_mi.material_override = stew_m
	stew_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(stew_mi)

	var q_fl := _make_quad_uv(0.86, 0.92, Rect2(0.0, 0.0, 1.0, 1.0), true)
	var f_mat := _get_campfire_flame_mat()
	var fire_flames: Array[MeshInstance3D] = []
	for fy_deg in [45.0, 10.0]:
		var fl_mi := MeshInstance3D.new()
		fl_mi.name = "CampfireFlame"
		fl_mi.mesh = q_fl
		fl_mi.position = fire_pos + Vector3(0.0, 0.13, 0.0)
		fl_mi.rotation_degrees = Vector3(-8.0, fy_deg, 0.0)
		fl_mi.material_override = f_mat
		fl_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(fl_mi)
		fire_flames.append(fl_mi)

	var q_sm := _make_quad_uv(1.35, 2.55, Rect2(0.0, 0.0, 1.0, 1.0), true)
	var sm_mi := MeshInstance3D.new()
	sm_mi.name = "CampfireSmoke"
	sm_mi.mesh = q_sm
	sm_mi.position = fire_pos + Vector3(0.0, 0.85, 0.0)
	sm_mi.rotation_degrees = Vector3(-8.0, 45.0, 0.0)
	sm_mi.material_override = _get_campfire_smoke_mat()
	sm_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(sm_mi)

	var f_light := OmniLight3D.new()
	f_light.position = fire_pos + Vector3(0.0, 1.15, 0.0)
	f_light.light_color = Color(1.0, 0.62, 0.22)
	f_light.light_energy = 1.45
	f_light.omni_range = 9.5
	holder.add_child(f_light)
	holder.set_meta("fire_flames", fire_flames)
	holder.set_meta("fire_smoke", sm_mi)
	holder.set_meta("fire_light", f_light)

	# 3. Handcrafted Explorer Canvas Canopy Tent Shelter (keeps Crates, Burlap Sack & Explorers dry in Rain Mode [R]!)
	var tent := Node3D.new()
	tent.name = "ExplorerCanvasTent"
	tent.position = Vector3(-1.4, 0.0, 1.6)
	tent.rotation_degrees.y = 22.0
	holder.add_child(tent)
	if _batch_active:
		_queue_shadow(Vector3(cx - 1.4, cy, cz + 1.6), 4.1)

	# Merged 4 Wooden Support Posts + Ridgepole (5 -> 1 Draw Call!)
	var tw: float = 2.65
	var td: float = 2.15
	var st_tpoles := SurfaceTool.new(); st_tpoles.begin(Mesh.PRIMITIVE_TRIANGLES)
	for px_t in [-tw * 0.5, tw * 0.5]:
		for pz_t in [-td * 0.5, td * 0.5]:
			# Sit flush underneath canvas eaves (back roof=1.64m, front roof=1.50m) -> ZERO dark pole poke-through!
			var post_h: float = 1.59 if pz_t < 0.0 else 1.44
			_append_cyl_to_st(st_tpoles, Vector3(px_t, post_h * 0.5, pz_t), 0.06, 0.08, post_h, 6)
	_append_cyl_to_st(st_tpoles, Vector3(0.0, 2.28, -0.05), 0.055, 0.055, tw + 0.45, 6, Basis(Vector3.BACK, deg_to_rad(90.0)))
	st_tpoles.generate_normals()
	var tpoles_mi := MeshInstance3D.new()
	tpoles_mi.name = "TentPolesMerged"
	tpoles_mi.mesh = st_tpoles.commit()
	tpoles_mi.material_override = dk_m
	tpoles_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tent.add_child(tpoles_mi)

	# Gently Sagging Pitched Cream-Ochre Canvas Roof (lofted quad grid so fabric looks genuinely soft!)
	var st_cv := SurfaceTool.new(); st_cv.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cv_nx: int = 6; var cv_nz: int = 6
	var cv_grid: Array = []
	for iz in range(cv_nz + 1):
		var vz: float = float(iz) / float(cv_nz) - 0.5 # -0.5 back -> +0.5 front
		var row: Array[Vector3] = []
		for ix in range(cv_nx + 1):
			var vx: float = float(ix) / float(cv_nx) - 0.5
			var x_p: float = vx * (tw + 0.48)
			var z_p: float = vz * (td + 0.52)
			var peak_y: float = 2.30 - absf(vz) * 1.32 - (0.14 if vz > 0.0 else 0.0)
			var sag: float = sin(absf(vz) * PI) * 0.09 + (1.0 - absf(vx) * 2.0) * 0.04 * sin(absf(vz) * PI)
			row.append(Vector3(x_p, peak_y - sag, z_p))
		cv_grid.append(row)
	for iz in range(cv_nz):
		for ix in range(cv_nx):
			var p00: Vector3 = cv_grid[iz][ix]; var p10: Vector3 = cv_grid[iz][ix + 1]
			var p01: Vector3 = cv_grid[iz + 1][ix]; var p11: Vector3 = cv_grid[iz + 1][ix + 1]
			st_cv.set_uv(Vector2(float(ix) / float(cv_nx), float(iz) / float(cv_nz))); st_cv.add_vertex(p00)
			st_cv.set_uv(Vector2(float(ix + 1) / float(cv_nx), float(iz) / float(cv_nz))); st_cv.add_vertex(p10)
			st_cv.set_uv(Vector2(float(ix + 1) / float(cv_nx), float(iz + 1) / float(cv_nz))); st_cv.add_vertex(p11)
			st_cv.set_uv(Vector2(float(ix) / float(cv_nx), float(iz) / float(cv_nz))); st_cv.add_vertex(p00)
			st_cv.set_uv(Vector2(float(ix + 1) / float(cv_nx), float(iz + 1) / float(cv_nz))); st_cv.add_vertex(p11)
			st_cv.set_uv(Vector2(float(ix) / float(cv_nx), float(iz + 1) / float(cv_nz))); st_cv.add_vertex(p01)
	st_cv.generate_normals()
	var cv_mi := MeshInstance3D.new()
	cv_mi.name = "CampfireCanvasRoof"
	cv_mi.mesh = st_cv.commit()
	cv_mi.material_override = can_m
	cv_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	tent.add_child(cv_mi)

	# Taut corner rope guy-lines anchoring cleanly from exact canvas eave corners to ground stakes!
	var st_guy := SurfaceTool.new(); st_guy.begin(Mesh.PRIMITIVE_TRIANGLES)
	for gx_t in [-1.0, 1.0]:
		for gz_t in [-1.0, 1.0]:
			var top_g := Vector3(gx_t * (tw * 0.5 + 0.18), 1.56 if gz_t < 0.0 else 1.44, gz_t * (td * 0.5 + 0.18))
			var bot_g := Vector3(gx_t * (tw * 0.5 + 0.68), 0.02, gz_t * (td * 0.5 + 0.60))
			_append_curved_branch(st_guy, [top_g, top_g.lerp(bot_g, 0.5), bot_g], [0.018, 0.016, 0.014], 4, 1.0)
	st_guy.generate_normals()
	var guy_mi := MeshInstance3D.new()
	guy_mi.name = "CampfireGuyLines"
	guy_mi.mesh = st_guy.commit()
	guy_mi.material_override = rope_m
	tent.add_child(guy_mi)

	# Supply Crates & Burlap Sack sheltered DRY underneath the Canvas Tent!
	for cr in [[Vector3(-0.55, 0.36, -0.15), Vector3(0.75, 0.72, 0.75), 10.0], [Vector3(0.28, 0.28, 0.12), Vector3(0.58, 0.56, 0.58), -18.0]]:
		var c_root := Node3D.new()
		c_root.position = cr[0] as Vector3
		c_root.rotation_degrees.y = float(cr[2])
		tent.add_child(c_root)
		var csz: Vector3 = cr[1] as Vector3
		var cmi := MeshInstance3D.new()
		var cbm := BoxMesh.new(); cbm.size = csz
		cmi.mesh = cbm; cmi.material_override = wd_m
		cmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		c_root.add_child(cmi)
		var st_fr := SurfaceTool.new(); st_fr.begin(Mesh.PRIMITIVE_TRIANGLES)
		for ey in [-0.5, 0.5]:
			_append_box_to_st(st_fr, Vector3(0.0, ey * (csz.y - 0.06), 0.0), Vector3(csz.x + 0.04, 0.07, csz.z + 0.04), 0.0)
		for ex in [-0.5, 0.5]:
			for ez in [-0.5, 0.5]:
				_append_box_to_st(st_fr, Vector3(ex * (csz.x - 0.04), 0.0, ez * (csz.z - 0.04)), Vector3(0.07, csz.y + 0.02, 0.07), 0.0)
		st_fr.generate_normals()
		var fr_mi := MeshInstance3D.new(); fr_mi.mesh = st_fr.commit(); fr_mi.material_override = dk_m
		fr_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		c_root.add_child(fr_mi)
		var band := MeshInstance3D.new()
		var bnd_m := BoxMesh.new(); bnd_m.size = Vector3(csz.x + 0.055, 0.055, csz.z + 0.055)
		band.mesh = bnd_m; band.material_override = ir_m
		band.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		c_root.add_child(band)

	var sack := MeshInstance3D.new()
	sack.mesh = _make_organic_boulder_mesh(33.4, 0.24, 0.29, 0.21)
	sack.position = Vector3(-0.96, 0.21, 0.24); sack.rotation_degrees = Vector3(12.0, 22.0, -16.0)
	sack.material_override = bur_m; sack.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tent.add_child(sack)
	var sack_tie := MeshInstance3D.new()
	var stm := CylinderMesh.new(); stm.top_radius = 0.12; stm.bottom_radius = 0.08; stm.height = 0.14; stm.radial_segments = 8
	sack_tie.mesh = stm; sack_tie.position = Vector3(-1.01, 0.45, 0.25); sack_tie.rotation_degrees = Vector3(12.0, 22.0, -16.0)
	sack_tie.material_override = rope_m; sack_tie.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tent.add_child(sack_tie)

	# 4. Proportional Knee-Height Heartwood-Capped Log Bench facing warmly toward the Campfire!
	if _batch_active:
		_queue_shadow(Vector3(cx + 2.0, cy, cz + 1.6), 2.15)
	var log_nd := Node3D.new()
	log_nd.position = Vector3(2.0, 0.18, 1.6)
	log_nd.rotation_degrees = Vector3(0.0, 12.0, 0.0)
	holder.add_child(log_nd)
	var log_b := MeshInstance3D.new()
	var lcm := CylinderMesh.new()
	lcm.top_radius = 0.19; lcm.bottom_radius = 0.21; lcm.height = 2.12; lcm.radial_segments = 10
	log_b.mesh = lcm; log_b.rotation_degrees.z = 90.0
	log_b.material_override = bark_m
	log_b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	log_nd.add_child(log_b)
	var hw_m := _get_heartwood_cap_mat()
	for ex_l in [-1.06, 1.06]:
		var cap_l := MeshInstance3D.new()
		var clm_l := CylinderMesh.new()
		clm_l.top_radius = 0.185; clm_l.bottom_radius = 0.185; clm_l.height = 0.04; clm_l.radial_segments = 10
		cap_l.mesh = clm_l; cap_l.position.x = ex_l; cap_l.rotation_degrees.z = 90.0
		cap_l.material_override = hw_m
		log_nd.add_child(cap_l)
	return holder


static func build_zone_marker_post(parent: Node3D, pos: Vector3, accent_col: Color, target_xz: Vector2 = Vector2(9999.0, 9999.0)) -> Node3D:
	## Directional Handcrafted Wooden Explorer Signpost — arrow board genuinely aims straight into its destination zone!
	var holder := Node3D.new()
	holder.position = pos
	parent.add_child(holder)
	ChunkData.add_collider(pos.x, pos.z, 0.28)
	if _batch_active:
		_queue_shadow(pos, 1.35)
	var dk_m := _get_wood_mat(true)
	var wd_m := _get_wood_mat(false)
	var post := MeshInstance3D.new()
	var pcm := CylinderMesh.new()
	pcm.top_radius = 0.08; pcm.bottom_radius = 0.11; pcm.height = 1.95; pcm.radial_segments = 7
	post.mesh = pcm
	post.position = Vector3(0.0, 0.92, 0.0)
	post.material_override = dk_m
	post.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	holder.add_child(post)

	var aim_yaw: float = deg_to_rad(45.0)
	if target_xz.x < 9000.0:
		aim_yaw = atan2(-(target_xz.y - pos.z), target_xz.x - pos.x)
	var arrow_nd := Node3D.new()
	arrow_nd.position = Vector3(0.0, 1.46, 0.0)
	arrow_nd.rotation.y = aim_yaw
	holder.add_child(arrow_nd)

	var board := MeshInstance3D.new()
	var bbm := BoxMesh.new(); bbm.size = Vector3(0.92, 0.34, 0.08)
	board.mesh = bbm; board.position = Vector3(0.24, 0.0, 0.0); board.material_override = wd_m
	arrow_nd.add_child(board)
	# Pointed arrow tip showing exact travel direction!
	var tip := MeshInstance3D.new()
	var tpm := PrismMesh.new(); tpm.size = Vector3(0.34, 0.28, 0.08)
	tip.mesh = tpm; tip.position = Vector3(0.82, 0.0, 0.0); tip.rotation_degrees.z = -90.0; tip.material_override = wd_m
	arrow_nd.add_child(tip)

	# Mini wooden gable roof cap over signpost top!
	for sr_a in [-28.0, 28.0]:
		var rf := MeshInstance3D.new()
		var rbm := BoxMesh.new(); rbm.size = Vector3(0.46, 0.05, 0.32)
		rf.mesh = rbm
		rf.position = Vector3(0.0, 1.92, 0.0) + Vector3(0.12 if sr_a < 0.0 else -0.12, 0.04, 0.0).rotated(Vector3.UP, deg_to_rad(45.0))
		rf.rotation_degrees = Vector3(0.0, 45.0, sr_a)
		rf.material_override = dk_m
		holder.add_child(rf)
	# Soft colored cloth ribbon pennant hanging beneath the signboard!
	var pen := MeshInstance3D.new()
	var pbm := BoxMesh.new(); pbm.size = Vector3(0.18, 0.36, 0.03)
	pen.mesh = pbm
	pen.position = Vector3(0.45, -0.32, 0.0)
	pen.rotation_degrees.z = 5.0
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = accent_col.darkened(0.08)
	pmat.roughness = 0.90
	pen.material_override = pmat
	arrow_nd.add_child(pen)
	return holder


static func build_meadow_grass_tuft(world_pos: Vector3, sc: float = 1.0, _yaw_deg: float = 0.0, kind: int = -1) -> void:
	## Batched GPU MultiMesh Diverse Hand-Painted Grass & Wildflower Tufts (9 distinct small/medium/large species!)
	##   0=Emerald Blades (S), 1=Clover+White Daisies (S), 2=Moss+Red Mushrooms (S),
	##   3=Golden Foxtail (M), 4=Purple Lavender+Bluebells (M), 5=Buttercup Meadow (M),
	##   6=Broad Feathered Fern (L), 7=Pastel Hydrangea Bush (L), 8=Tall Cream Pampas Reeds (L)
	const UV9: Array[Rect2] = [
		Rect2(0.0723, 0.1025, 0.1924, 0.1533),
		Rect2(0.3984, 0.1279, 0.2041, 0.1299),
		Rect2(0.7344, 0.1104, 0.1924, 0.1465),
		Rect2(0.0566, 0.3877, 0.2236, 0.2188),
		Rect2(0.3867, 0.3926, 0.2207, 0.2139),
		Rect2(0.7080, 0.4150, 0.2451, 0.1914),
		Rect2(0.0342, 0.7061, 0.2676, 0.2451),
		Rect2(0.3623, 0.7227, 0.2764, 0.2285),
		Rect2(0.7090, 0.6895, 0.2402, 0.2617),
	]
	const SZ9: Array[Vector2] = [
		Vector2(0.92, 0.74), # 0: Small crisp emerald grass
		Vector2(1.06, 0.68), # 1: Small clover & white daisies
		Vector2(0.98, 0.74), # 2: Small mossy grass & red mushrooms
		Vector2(1.18, 1.15), # 3: Medium golden foxtail
		Vector2(1.18, 1.14), # 4: Medium wild lavender & bluebells
		Vector2(1.24, 0.96), # 5: Medium buttercup grass
		Vector2(1.56, 1.42), # 6: Large broad tropical fern
		Vector2(1.62, 1.32), # 7: Large pastel blue-pink hydrangea
		Vector2(1.42, 1.54), # 8: Large tall cream pampas reeds
	]
	var h_val: float = fract_f(sin(world_pos.x * 12.9898 + world_pos.z * 78.233) * 43758.5453)
	var h_var: float = fract_f(sin(world_pos.x * 39.346 + world_pos.z * 11.135) * 24634.6345)
	var ck: int = kind
	if ck < 0:
		var dj: float = ChunkData.dark_jungle_factor(world_pos.x, world_pos.z)
		if dj > 0.45:
			# Dark jungle prefers mossy mushrooms, broad ferns, emerald blades & occasional bluebells
			var dj_pool: Array[int] = [2, 2, 6, 0, 4, 6]
			ck = dj_pool[int(floor(h_val * float(dj_pool.size()))) % dj_pool.size()]
		elif world_pos.x > 46.5:
			# Highland mountain prefers lavender, hydrangea, pampas, emerald, daisies, buttercups
			var mt_pool: Array[int] = [0, 1, 4, 4, 5, 7, 8, 3]
			ck = mt_pool[int(floor(h_val * float(mt_pool.size()))) % mt_pool.size()]
		elif world_pos.x > 24.0:
			# Cascade valley mixes golden foxtail, buttercups, ferns, daisies, emerald, pampas & lavender
			var v_pool: Array[int] = [0, 1, 3, 4, 5, 6, 8, 2]
			ck = v_pool[int(floor(h_val * float(v_pool.size()))) % v_pool.size()]
		else:
			# Sunlit Part 1 meadow: daisies, emerald blades, buttercups, golden foxtail, ferns, mushrooms & lavender
			var m_pool: Array[int] = [0, 1, 1, 3, 5, 5, 2, 4, 6, 8]
			ck = m_pool[int(floor(h_val * float(m_pool.size()))) % m_pool.size()]
	ck = clampi(ck, 0, 8)
	var qk: String = "grass9_%d" % ck
	if not _prop_quad_cache.has(qk):
		var s2: Vector2 = SZ9[ck]
		_prop_quad_cache[qk] = _make_quad_uv(s2.x, s2.y, UV9[ck], true)
	var quad: ArrayMesh = _prop_quad_cache[qk] as ArrayMesh
	var mat: ShaderMaterial = _get_foliage_card_mat("grass_variety", 0.085 if ck >= 3 else 0.055)
	var b_rot := Basis.from_euler(Vector3(deg_to_rad(-11.0), deg_to_rad(45.0), 0.0))
	var flp: float = -1.0 if h_var > 0.5 else 1.0
	var size_jit: float = lerpf(0.76, 1.24, fract_f(h_val * 7.31 + h_var * 3.17))
	var msc: float = clampf(sc * size_jit, 0.58, 1.42)
	_queue_mm(qk, quad, mat, Transform3D(b_rot.scaled_local(Vector3(msc * flp, msc, 1.0)), world_pos + Vector3(0.0, -0.05, 0.0)))


static func build_rain_system(parent: Node3D) -> MultiMeshInstance3D:
	## Lightweight GPU-Batched Falling Diagonal Ghibli Rain Streaks (1 draw call, toggled cleanly with [R]!)
	var q_drop := _make_quad_uv(0.032, 0.95, Rect2(0.0, 0.0, 1.0, 1.0), false)
	if _mat_rain_streak == null:
		var sh := Shader.new()
		sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;
uniform float u_rain_alpha = 0.0;
uniform float u_night_amount = 0.0;
varying float v_y;
void vertex() {
	// Per-instance stable seed in INSTANCE_CUSTOM.x -> ZERO strobing/teleporting when rain_node follows moving camera!
	float ph = fract(TIME * 2.15 + INSTANCE_CUSTOM.x);
	float fall_y = (1.0 - ph) * 14.0 - 1.0;
	VERTEX.y += fall_y;
	VERTEX.x -= fall_y * 0.18;
	v_y = UV.y;
}
void fragment() {
	if (u_rain_alpha < 0.02) discard;
	float taper = sin(v_y * 3.14159);
	ALBEDO = mix(vec3(0.76, 0.88, 0.94), vec3(0.42, 0.56, 0.78), u_night_amount * 0.72);
	ALPHA = taper * u_rain_alpha * mix(0.42, 0.30, u_night_amount);
}
"""
		var sm := ShaderMaterial.new()
		sm.shader = sh
		sm.render_priority = 10
		_mat_rain_streak = sm

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = q_drop
	var n_drops: int = 320
	mm.instance_count = n_drops
	var rng := RandomNumberGenerator.new()
	rng.seed = 909123
	var rot_r := Basis.from_euler(Vector3(0.0, deg_to_rad(45.0), deg_to_rad(10.0)))
	for i in range(n_drops):
		var rx: float = rng.randf_range(-28.0, 28.0)
		var rz: float = rng.randf_range(-28.0, 28.0)
		var ry: float = rng.randf_range(0.0, 6.0)
		mm.set_instance_transform(i, Transform3D(rot_r, Vector3(rx, ry, rz)))
		mm.set_instance_custom_data(i, Color(rng.randf(), 0.0, 0.0, 0.0))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "GhibliRainStreaksMM"
	mmi.multimesh = mm
	mmi.custom_aabb = AABB(Vector3(-34.0, -4.0, -34.0), Vector3(68.0, 22.0, 68.0))
	mmi.material_override = _mat_rain_streak
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visible = false
	parent.add_child(mmi)
	return mmi


static func build_mangrove_water_tree(parent: Node3D, pos_xz: Vector2, sc: float = 1.0, yaw_deg: float = 0.0) -> Node3D:
	## Authentic Tropical Stilt-Root Mangrove Tree growing right out of Shallow Emerald Bay Water!
	## Features 7 arched aerial prop-roots plunging cleanly into crystal water + waterline foam ring + lush emerald canopy!
	var holder := Node3D.new()
	var wy: float = ChunkData.WATER_LEVEL_Y
	holder.position = Vector3(pos_xz.x, wy, pos_xz.y)
	_add_tight_occluder(Vector3(pos_xz.x, wy + 2.4 * sc, pos_xz.y), Vector3(1.65 * sc, 2.1 * sc, 1.65 * sc))
	parent.add_child(holder)
	ChunkData.add_collider(pos_xz.x, pos_xz.y, 1.35 * sc)
	if _batch_active:
		_queue_water_ring(pos_xz.x, pos_xz.y, 3.65 * sc)
		_queue_shadow(Vector3(pos_xz.x, wy - 0.01, pos_xz.y), 4.2 * sc)

	var wood_root := Node3D.new()
	wood_root.rotation_degrees.y = yaw_deg
	holder.add_child(wood_root)

	var bark_m := _get_bark_style_mat(3) # Deep mossy mangrove & ancient bark!
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(absf(pos_xz.x * 67.0 + pos_xz.y * 109.0)) + 551

	# 1. Curved gnarled coastal mangrove trunk rising cleanly above water from stilt-root crown
	var lean_s: float = 1.0 if (rng.randf() < 0.5) else -1.0
	var t_pts: Array[Vector3] = [
		Vector3(0.0, 0.55, 0.0) * sc,
		Vector3(0.28 * lean_s, 1.75, -0.18 * lean_s) * sc,
		Vector3(-0.18 * lean_s, 3.10, 0.22 * lean_s) * sc,
		Vector3(0.15 * lean_s, 4.35, -0.12 * lean_s) * sc,
	]
	_append_curved_branch(st, t_pts, [0.42 * sc, 0.34 * sc, 0.25 * sc, 0.14 * sc], 8, 0.45)

	# 2. 7 Arched Aerial Stilt-Prop Roots curving gracefully out of trunk & plunging deep into bay seabed!
	var n_stilt: int = 7
	for si in range(n_stilt):
		var a: float = (float(si) / float(n_stilt)) * TAU + rng.randf_range(-0.22, 0.22)
		var rdir := Vector3(cos(a), 0.0, sin(a))
		var rperp := Vector3(-sin(a), 0.0, cos(a))
		var spread: float = rng.randf_range(1.15, 1.75) * sc
		var start_y: float = rng.randf_range(0.75, 1.45) * sc
		var bend_w: float = rng.randf_range(-0.18, 0.18) * sc
		var s_pts: Array[Vector3] = [
			Vector3(0.0, start_y, 0.0) + rdir * (0.14 * sc),
			rdir * (spread * 0.46) + rperp * bend_w + Vector3(0.0, start_y * 0.72, 0.0),
			rdir * (spread * 0.84) + rperp * (bend_w * 0.5) + Vector3(0.0, 0.16 * sc, 0.0),
			rdir * (spread * 1.04) + Vector3(0.0, -1.35 * sc, 0.0),
		]
		var rt: float = rng.randf_range(0.10, 0.14) * sc
		_append_curved_branch(st, s_pts, [rt, rt * 0.85, rt * 0.72, rt * 0.55], 6, 0.75)

	st.generate_normals()
	var tmi := MeshInstance3D.new()
	tmi.mesh = st.commit()
	tmi.material_override = bark_m
	tmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	wood_root.add_child(tmi)

	# 3. Lush Strictly-Parallel Emerald Mangrove Canopy Cards (batched into GPU MultiMesh!)
	var mat_c: ShaderMaterial = _get_foliage_card_mat("canopy", 0.11)
	if not _prop_quad_cache.has("canopy_green"):
		_prop_quad_cache["canopy_green"] = _make_quad_uv(6.6, 5.0, Rect2(0.02, 0.02, 0.46, 0.46), false)
	var q_can: ArrayMesh = _prop_quad_cache["canopy_green"] as ArrayMesh
	var cam_fwd := Vector3(0.707, 0.0, 0.707)
	var cam_rt := Vector3(0.707, 0.0, -0.707)
	var can_rot := Basis.from_euler(Vector3(deg_to_rad(-8.0), deg_to_rad(45.0), 0.0))
	var top_w: Vector3 = holder.position + t_pts[3].rotated(Vector3.UP, deg_to_rad(yaw_deg))
	for mc in [
		[Vector3(0.0, 0.45 * sc, 0.0) - cam_fwd * (0.45 * sc), 0.82 * sc, false],
		[cam_rt * (1.25 * sc) + Vector3(0.0, -0.15 * sc, 0.0), 0.68 * sc, false],
		[-cam_rt * (1.20 * sc) + Vector3(0.0, -0.10 * sc, 0.0) + cam_fwd * (0.35 * sc), 0.66 * sc, false],
		[Vector3(0.0, 0.25 * sc, 0.0) + cam_fwd * (0.72 * sc), 0.86 * sc, true],
	]:
		var lp: Vector3 = top_w + (mc[0] as Vector3)
		var csc: float = float(mc[1])
		var sh_c: int = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if bool(mc[2]) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if _batch_active:
			_queue_mm("canopy_green" + ("_sh" if bool(mc[2]) else ""), q_can, mat_c, Transform3D(can_rot.scaled_local(Vector3(csc, csc, 1.0)), lp), sh_c)
	return holder


static func build_aquatic_prop(parent: Node3D, pos: Vector3, kind: int, sc: float = 1.0) -> void:
	## Hand-Painted AAA Aquatic Flora Sheet (foliage_aquatic_life.png — GPU MultiMesh Batched!):
	##   0 = Giant Victoria Water-Lily Pads (horizontal floating pads w/ raised rims + water-ring!)
	##   1 = Tall Papyrus Umbrella Reeds & Blooming Blue/Gold Water Iris (upright swaying clump!)
	##   2 = Submerged Flowing Dark-Emerald Underwater Seagrass (swaying softly beneath water!)
	##   3 = Floating Duckweed, Water-Lettuce & Golden Water-Poppy Mat (horizontal floating mat!)
	var ck: int = clampi(kind, 0, 3)
	var key: String = "aq_%d" % ck
	if ck == 0 or ck == 3:
		# Horizontal floating water surface quad!
		if not _prop_quad_cache.has(key):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var hs: float = 1.26 if ck == 0 else 1.04
			var r: Rect2 = Rect2(0.02, 0.04, 0.46, 0.44) if ck == 0 else Rect2(0.52, 0.54, 0.44, 0.42)
			st.set_normal(Vector3.UP); st.set_uv(Vector2(r.position.x, r.position.y)); st.add_vertex(Vector3(-hs, 0.0, -hs))
			st.set_normal(Vector3.UP); st.set_uv(Vector2(r.end.x, r.position.y));      st.add_vertex(Vector3( hs, 0.0, -hs))
			st.set_normal(Vector3.UP); st.set_uv(Vector2(r.end.x, r.end.y));           st.add_vertex(Vector3( hs, 0.0,  hs))
			st.set_normal(Vector3.UP); st.set_uv(Vector2(r.position.x, r.position.y)); st.add_vertex(Vector3(-hs, 0.0, -hs))
			st.set_normal(Vector3.UP); st.set_uv(Vector2(r.end.x, r.end.y));           st.add_vertex(Vector3( hs, 0.0,  hs))
			st.set_normal(Vector3.UP); st.set_uv(Vector2(r.position.x, r.end.y));      st.add_vertex(Vector3(-hs, 0.0,  hs))
			_prop_quad_cache[key] = st.commit()
		var mesh_h: ArrayMesh = _prop_quad_cache[key] as ArrayMesh
		var mat_h: ShaderMaterial = _get_foliage_card_mat("aquatic", 0.018)
		# Lock 3/4-perspective Giant Victoria Lily Pads upright toward the 45-deg camera (+-9 deg ONLY -> NEVER upside down!)
		var yaw_h: float = deg_to_rad(45.0 + sin(pos.x * 2.1 + pos.z * 1.7) * 9.0) if ck == 0 else deg_to_rad(fposmod(pos.x * 43.0 + pos.z * 61.0, 360.0))
		var flip_h: float = -1.0 if int(absf(pos.x * 11.0 + pos.z * 17.0)) % 2 == 1 else 1.0
		var wp_h: Vector3 = _to_world_pos(parent, pos)
		wp_h.y = ChunkData.WATER_LEVEL_Y + (0.032 if ck == 0 else 0.026)
		var hb := Basis(Vector3.UP, yaw_h).scaled_local(Vector3(sc * flip_h, 1.0, sc))
		_queue_mm(key, mesh_h, mat_h, Transform3D(hb, wp_h))
		if ck == 0:
			_queue_shadow(Vector3(wp_h.x, ChunkData.WATER_LEVEL_Y - 0.01, wp_h.z), 2.85 * sc)
			_queue_water_ring(wp_h.x, wp_h.z, 3.15 * sc)
	else:
		# Upright swaying quad (1 = Papyrus + Water Iris; 2 = Submerged Swaying Seagrass!)
		if not _prop_quad_cache.has(key):
			var uv_r: Rect2 = Rect2(0.52, 0.02, 0.45, 0.46) if ck == 1 else Rect2(0.04, 0.52, 0.42, 0.46)
			var sz_u: Vector2 = Vector2(2.05, 2.55) if ck == 1 else Vector2(1.45, 1.25)
			_prop_quad_cache[key] = _make_quad_uv(sz_u.x, sz_u.y, uv_r, true)
		var mesh_u: ArrayMesh = _prop_quad_cache[key] as ArrayMesh
		var mat_u: ShaderMaterial = _get_foliage_card_mat("aquatic", 0.095 if ck == 1 else 0.13)
		var wp_u: Vector3 = _to_world_pos(parent, pos)
		var b_rot := Basis.from_euler(Vector3(deg_to_rad(-12.0 if ck == 1 else -24.0), deg_to_rad(45.0), 0.0))
		_queue_mm(key, mesh_u, mat_u, Transform3D(b_rot.scaled_local(Vector3(sc, sc, 1.0)), wp_u + Vector3(0.0, -0.05, 0.0)))
		if ck == 1:
			_queue_water_ring(wp_u.x, wp_u.z, 1.75 * sc)


static func build_underwater_seabed_rocks(parent: Node3D) -> void:
	## Smooth Organic Submerged Riverbed Stones visible through crystal Emerald Bay shallows!
	var rock_m := _get_moss_rock_mat()
	var spots: Array = [
		[Vector2( 8.2, 12.2), Vector3(0.95, 0.46, 0.82), 14.1],
		[Vector2(11.8, 10.6), Vector3(0.78, 0.38, 0.72), 29.4],
		[Vector2(13.5,  5.2), Vector3(0.88, 0.44, 0.76), 51.7],
		[Vector2( 4.2, 16.0), Vector3(0.92, 0.42, 0.85), 68.2],
		[Vector2(16.8,  3.8), Vector3(0.75, 0.36, 0.68), 83.5],
		[Vector2( 9.4, 15.8), Vector3(1.10, 0.48, 0.94), 97.3],
		[Vector2(19.2, 11.4), Vector3(0.84, 0.42, 0.74), 112.0],
	]
	for sp in spots:
		var p2: Vector2 = sp[0] as Vector2
		var sz: Vector3 = sp[1] as Vector3
		var ty: float = ChunkData.sample_terrain_y(p2.x, p2.y)
		var mi := MeshInstance3D.new()
		mi.name = "UnderwaterSeabedRock"
		mi.mesh = _make_organic_boulder_mesh(float(sp[2]), sz.x, sz.y, sz.z)
		mi.position = Vector3(p2.x, minf(ty + sz.y * 0.28, ChunkData.WATER_LEVEL_Y - 0.28), p2.y)
		mi.material_override = rock_m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)


static func build_swimming_fish_school(parent: Node3D) -> MultiMeshInstance3D:
	## 18 Sleek Silver-Emerald Bay Fish swimming lazily in organic orbits beneath the pier & around lotus pads (1 GPU draw call!)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Streamlined diamond-tailed fish silhouette lying horizontally (nose at +X, tail at -X)
	var p_nose := Vector3( 0.24, 0.0,  0.00)
	var p_l    := Vector3( 0.04, 0.0, -0.075)
	var p_r    := Vector3( 0.04, 0.0,  0.075)
	var p_tmid := Vector3(-0.14, 0.0,  0.00)
	var p_tl   := Vector3(-0.26, 0.0, -0.068)
	var p_tr   := Vector3(-0.26, 0.0,  0.068)
	for tri in [[p_nose, p_r, p_l], [p_l, p_r, p_tmid], [p_tmid, p_tr, p_tl]]:
		st.set_normal(Vector3.UP); st.set_uv(Vector2(0.5, 0.5)); st.add_vertex(tri[0] as Vector3)
		st.set_normal(Vector3.UP); st.set_uv(Vector2(1.0, 0.5)); st.add_vertex(tri[1] as Vector3)
		st.set_normal(Vector3.UP); st.set_uv(Vector2(0.0, 0.5)); st.add_vertex(tri[2] as Vector3)
	var fish_mesh: ArrayMesh = st.commit()

	if _mat_bay_fish == null:
		var sh := Shader.new()
		sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;
uniform float u_night_amount = 0.0;
uniform float u_sunset_amount = 0.0;
void vertex() {
	vec3 orig = MODEL_MATRIX[3].xyz;
	float seed = fract(sin(dot(orig.xz, vec2(12.9898, 78.233))) * 43758.5453);
	float spd = 0.55 + seed * 0.45;
	float rad = 1.05 + seed * 1.15;
	float ang = TIME * spd + seed * 6.28318;
	// Circular lazy swimming orbit + lively tail wiggle!
	float ox = cos(ang) * rad;
	float oz = sin(ang) * rad;
	float tx = -sin(ang);
	float tz =  cos(ang);
	float tail_w = sin(TIME * 11.0 + seed * 12.0) * 0.045 * clamp(-VERTEX.x * 4.0, 0.0, 1.0);
	vec3 loc = VERTEX;
	loc.z += tail_w;
	VERTEX = vec3(loc.x * tx - loc.z * tz + ox, loc.y, loc.x * tz + loc.z * tx + oz);
}
void fragment() {
	ALBEDO = vec3(0.06, 0.22, 0.24);
	ALPHA = 0.72;
}
"""
		var sm := ShaderMaterial.new()
		sm.shader = sh
		_mat_bay_fish = sm

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = fish_mesh
	var fish_centers: Array[Vector2] = [
		Vector2( 9.5, 11.8), Vector2(10.2, 12.6), Vector2( 9.0, 12.9),
		Vector2(13.8, 13.6), Vector2(14.5, 14.2), Vector2(13.2, 14.5),
		Vector2(16.8, 12.2), Vector2(17.5, 11.6), Vector2(18.2, 12.8),
		Vector2(14.0,  5.0), Vector2(15.2,  4.4), Vector2(16.4,  4.8),
		Vector2( 6.8, 15.2), Vector2( 7.6, 15.8), Vector2( 6.2, 16.2),
		Vector2(20.5,  8.5), Vector2(21.2,  9.2), Vector2(19.8,  9.5),
	]
	mm.instance_count = fish_centers.size()
	var rng_fi := RandomNumberGenerator.new()
	rng_fi.seed = 773311
	for fi in range(fish_centers.size()):
		var fc: Vector2 = fish_centers[fi]
		var fsc: float = rng_fi.randf_range(0.75, 1.25)
		mm.set_instance_transform(fi, Transform3D(Basis.IDENTITY.scaled(Vector3(fsc, 1.0, fsc)), Vector3(fc.x, ChunkData.WATER_LEVEL_Y - 0.26, fc.y)))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "EmeraldBayFishSchoolMM"
	mmi.multimesh = mm
	mmi.custom_aabb = AABB(Vector3(-25.0, -3.0, -5.0), Vector3(100.0, 4.0, 45.0))
	mmi.material_override = _mat_bay_fish
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)
	return mmi


static func build_lotus_hyacinth_prop(parent: Node3D, pos: Vector3, kind: int, sc: float = 1.0) -> void:
	## Hand-Painted Thai Floating Water-Hyacinth Mats & Blooming Pink / White-Gold Sacred Lotus Clusters (always upright toward 45-deg camera!)
	##   0 = Large Lush Thai Water-Hyacinth Mat w/ Lavender Flower Spikes (ผักตบชวากอใหญ่)
	##   1 = Drifting Smaller Water-Hyacinth Cluster (แพผักตบชวากระจาย)
	##   2 = Blooming Pink Sacred Lotus & Rising Buds (กอบัวชมพูบานสะพรั่ง)
	##   3 = Blooming White-Gold Sacred Lotus & Bud (กอบัวขาวเกสรทอง)
	var ck: int = clampi(kind, 0, 3)
	var key: String = "lh_%d" % ck
	var uv_map: Array[Rect2] = [
		Rect2(0.02, 0.02, 0.46, 0.46),
		Rect2(0.52, 0.02, 0.46, 0.46),
		Rect2(0.02, 0.52, 0.46, 0.46),
		Rect2(0.52, 0.52, 0.46, 0.46),
	]
	var sizes: Array[Vector2] = [
		Vector2(2.00, 1.54), # Large Floating Water-Hyacinth Mat (proportional to hero & rowboat!)
		Vector2(1.58, 1.24), # Smaller Drifting Water-Hyacinth Cluster
		Vector2(1.76, 1.42), # Blooming Pink Lotus & Buds
		Vector2(1.68, 1.38), # Blooming White-Gold Lotus & Bud
	]
	if not _prop_quad_cache.has(key):
		var sz: Vector2 = sizes[ck]
		_prop_quad_cache[key] = _make_quad_uv(sz.x, sz.y, uv_map[ck], true)
	var mesh_q: ArrayMesh = _prop_quad_cache[key] as ArrayMesh
	var mat_q: ShaderMaterial = _get_foliage_card_mat("lotus_hyacinth", 0.032 if ck <= 1 else 0.025)
	var wp: Vector3 = _to_world_pos(parent, pos)
	wp.y = ChunkData.WATER_LEVEL_Y - 0.04
	var flip_x: float = -1.0 if int(absf(wp.x * 17.0 + wp.z * 23.0)) % 2 == 1 else 1.0
	# Soft angled water-surface card (-34 deg pitch, locked 45 deg camera yaw -> upright flowers + zero upside-down flipping!)
	var b_rot := Basis.from_euler(Vector3(deg_to_rad(-34.0), deg_to_rad(45.0), 0.0))
	_queue_mm(key, mesh_q, mat_q, Transform3D(b_rot.scaled_local(Vector3(sc * flip_x, sc, 1.0)), wp))
	_queue_shadow(Vector3(wp.x, ChunkData.WATER_LEVEL_Y - 0.01, wp.z), (1.95 if ck == 0 else 1.60) * sc)
	_queue_water_ring(wp.x, wp.z, (2.10 if ck == 0 else 1.72) * sc)


static func _get_fruit_mesh() -> Mesh:
	if _fruit_oval_mesh == null:
		var sm := SphereMesh.new()
		sm.radius = 0.14; sm.height = 0.36; sm.radial_segments = 8; sm.rings = 5
		_fruit_oval_mesh = sm
	return _fruit_oval_mesh


static func _get_fruit_mat(is_ripe: bool) -> StandardMaterial3D:
	if is_ripe and _mat_fruit_orange != null: return _mat_fruit_orange
	if not is_ripe and _mat_fruit_green != null: return _mat_fruit_green
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.95, 0.58, 0.16) if is_ripe else Color(0.36, 0.64, 0.22)
	m.roughness = 0.68
	if not _is_mobile_lite_env():
		m.next_pass = RigLoader._get_building_outline_pass(0.008, Color(0.14, 0.10, 0.06, 1.0))
	if is_ripe: _mat_fruit_orange = m
	else: _mat_fruit_green = m
	return m


static func build_papaya_tree(parent: Node3D, pos: Vector3, is_mature: bool = true, sc: float = 1.0) -> Node3D:
	## True 3D Sculpted Thai Papaya Tree (BOTH Mature & Mid-Growth!):
	## Real 3D ringed cylindrical trunk + 3D hanging green/orange-gold papaya cluster (GPU MultiMesh) + 2-Layer deep lobed leaf umbrella!
	var wp: Vector3 = _to_world_pos(parent, pos)
	wp.y = ChunkData.sample_terrain_y(wp.x, wp.z)
	var holder := Node3D.new()
	holder.position = wp
	parent.add_child(holder)
	ChunkData.add_collider(wp.x, wp.z, (0.42 if is_mature else 0.35) * sc)
	_queue_shadow(wp, (2.20 if is_mature else 1.70) * sc)

	var h: float = (2.75 if is_mature else 1.48) * sc
	var lean_s: float = 1.0 if int(absf(wp.x * 13.0 + wp.z * 19.0)) % 2 == 1 else -1.0
	var ldir := Vector3(0.707 * lean_s, 0.0, -0.707 * lean_s)
	var pts: Array[Vector3] = [
		Vector3(0.0, -0.55 * sc, 0.0),
		ldir * (0.04 * sc) + Vector3(0.0, h * 0.35, 0.0),
		ldir * (0.12 * sc) + Vector3(0.0, h * 0.72, 0.0),
		ldir * (0.18 * sc) + Vector3(0.0, h, 0.0),
	]
	var r_base: float = (0.24 if is_mature else 0.17) * sc
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_curved_branch(st, pts, [r_base * 1.25, r_base * 0.85, r_base * 0.68, r_base * 0.56], 8, 1.35)
	st.generate_normals()
	var tmi := MeshInstance3D.new()
	tmi.mesh = st.commit()
	tmi.material_override = _get_bark_style_mat(2) # Authentic ringed papaya/palm stem!
	tmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if is_mature else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(tmi)

	if is_mature:
		_add_tight_occluder(wp + Vector3(0.0, 1.85 * sc, 0.0), Vector3(0.55 * sc, 1.70 * sc, 0.55 * sc))

	# True 3D Hanging Whole Papaya Fruit Cluster (2 rings: upper green + lower plump ripe orange-gold, 100% unobstructed 360-deg!)
	var f_mesh: Mesh = _get_fruit_mesh()
	var neck_w: Vector3 = wp + pts[3]
	if is_mature:
		# Upper ring: 4 fresh green papayas right under the leaf stems
		for gi in range(4):
			var ga: float = (float(gi) / 4.0) * TAU + wp.x * 0.5 + 0.35
			var gpos: Vector3 = neck_w + Vector3(cos(ga) * 0.25 * sc, -0.15 * sc, sin(ga) * 0.25 * sc)
			var gb := Basis(Vector3.UP, -ga).rotated(Vector3.BACK, 0.18).scaled_local(Vector3(0.86 * sc, 1.02 * sc, 0.86 * sc))
			_queue_mm("fruit_green", f_mesh, _get_fruit_mat(false), Transform3D(gb, gpos))
		# Lower ring: 6 plump ripe warm orange-gold papayas hanging cleanly below!
		for ri_p in range(6):
			var ra: float = (float(ri_p) / 6.0) * TAU + wp.x * 0.5
			var rpos: Vector3 = neck_w + Vector3(cos(ra) * 0.27 * sc, -0.40 * sc, sin(ra) * 0.27 * sc)
			var rb := Basis(Vector3.UP, -ra).rotated(Vector3.BACK, 0.22).scaled_local(Vector3(1.02 * sc, 1.22 * sc, 1.02 * sc))
			_queue_mm("fruit_orange", f_mesh, _get_fruit_mat(true), Transform3D(rb, rpos))
	else:
		# Mid-growth young papaya: 4 small fresh green baby papayas
		for yi in range(4):
			var ya: float = (float(yi) / 4.0) * TAU + wp.x * 0.6
			var ypos: Vector3 = neck_w + Vector3(cos(ya) * 0.16 * sc, -0.16 * sc, sin(ya) * 0.16 * sc)
			var yb := Basis(Vector3.UP, -ya).rotated(Vector3.BACK, 0.20).scaled_local(Vector3(0.56 * sc, 0.68 * sc, 0.56 * sc))
			_queue_mm("fruit_green", f_mesh, _get_fruit_mat(false), Transform3D(yb, ypos))

	# 2-Layer Depth-Staggered PURE Lobed Papaya Leaf Umbrella (100% uncut drooping leaf tips — 2D fruit/trunk cleanly alpha-erased in texture!)
	var key: String = "papaya_crown_m" if is_mature else "papaya_crown_y"
	if not _prop_quad_cache.has(key):
		if is_mature:
			_prop_quad_cache[key] = _make_quad_uv(3.10, 2.10, Rect2(0.062, 0.040, 0.376, 0.255), false)
		else:
			_prop_quad_cache[key] = _make_quad_uv(2.38, 1.86, Rect2(0.585, 0.152, 0.323, 0.253), false)
	var q_leaf: ArrayMesh = _prop_quad_cache[key] as ArrayMesh
	var mat_p: ShaderMaterial = _get_foliage_card_mat("thai_tropical", 0.080 if is_mature else 0.065)
	var cam_fwd := Vector3(0.707, 0.0, 0.707)
	var b_rot := Basis.from_euler(Vector3(deg_to_rad(-18.0), deg_to_rad(45.0), 0.0))
	for li in range(2):
		var flp: float = 1.0 if li == 0 else -1.0
		var lsc: float = (1.02 if li == 0 else 0.88) * sc
		var lp: Vector3 = neck_w + cam_fwd * ((0.14 if li == 0 else -0.24) * sc) + Vector3(0.0, (0.34 if li == 0 else 0.58) * sc, 0.0)
		var sh_l: int = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if (is_mature and li == 0) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_queue_mm(key + ("_sh" if (is_mature and li == 0) else ""), q_leaf, mat_p, Transform3D(b_rot.scaled_local(Vector3(lsc * flp, lsc, 1.0)), lp), sh_l)
	return holder


static func build_coconut_palm(parent: Node3D, pos: Vector3, is_mature: bool = true, sc: float = 1.0, lean_yaw_deg: float = 0.0) -> Node3D:
	## True 3D Coastal Coconut Palm Tree (BOTH Mature & Mid-Growth!):
	##   - Mid-Growth (`is_mature == false`): True 3D stout ringed trunk + 5 3D green coconuts + 2-Layer arching frond crown!
	##   - Mature (`is_mature == true`): True 3D sweeping curved ringed trunk (7.4m) + 6 3D coconuts + 2-Layer lush deep crown!
	var wp: Vector3 = _to_world_pos(parent, pos)
	wp.y = ChunkData.sample_terrain_y(wp.x, wp.z)
	var mat_t: ShaderMaterial = _get_foliage_card_mat("thai_tropical", 0.110 if is_mature else 0.080)
	var cam_fwd := Vector3(0.707, 0.0, 0.707)

	var holder := Node3D.new()
	holder.position = wp
	parent.add_child(holder)
	ChunkData.add_collider(wp.x, wp.z, 0.56 * sc)
	_queue_shadow(wp, (2.85 if is_mature else 3.15) * sc)

	var lean_rad: float = deg_to_rad(lean_yaw_deg)
	var lean_dir := Vector3(cos(lean_rad), 0.0, sin(lean_rad))
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top_loc: Vector3

	if not is_mature:
		var hy: float = 1.65 * sc
		var y_pts: Array[Vector3] = [
			Vector3(0.0, -0.55 * sc, 0.0),
			Vector3(0.05 * sc, hy * 0.45, -0.04 * sc),
			Vector3(0.12 * sc, hy, -0.08 * sc),
		]
		_append_curved_branch(st, y_pts, [0.46 * sc, 0.34 * sc, 0.24 * sc], 8, 1.10)
		top_loc = y_pts[2]
		_add_tight_occluder(wp + Vector3(0.0, 1.75 * sc, 0.0), Vector3(0.85 * sc, 1.55 * sc, 0.85 * sc))
	else:
		var h: float = 7.4 * sc
		var c_pts: Array[Vector3] = [
			Vector3(0.0, -0.95 * sc, 0.0),
			lean_dir * (0.25 * sc) + Vector3(0.0, h * 0.16, 0.0),
			lean_dir * (0.85 * sc) + Vector3(0.0, h * 0.44, 0.0),
			lean_dir * (1.65 * sc) + Vector3(0.0, h * 0.74, 0.0),
			lean_dir * (2.25 * sc) + Vector3(0.0, h, 0.0),
		]
		_append_curved_branch(st, c_pts, [0.58 * sc, 0.34 * sc, 0.25 * sc, 0.19 * sc, 0.14 * sc], 8, 0.62)
		top_loc = c_pts[4]
		_add_tight_occluder(wp + lean_dir * (0.85 * sc) + Vector3(0.0, h * 0.40, 0.0), Vector3(0.45 * sc, h * 0.38, 0.45 * sc))
		_add_tight_occluder(wp + top_loc, Vector3(1.55 * sc, 1.35 * sc, 1.55 * sc))

	st.generate_normals()
	var tmi := MeshInstance3D.new()
	tmi.mesh = st.commit()
	tmi.material_override = _get_bark_style_mat(2) # Authentic ringed coconut palm bark!
	tmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	holder.add_child(tmi)

	# True 3D Hanging Coconut Cluster right beneath the crown neck!
	var f_mesh: Mesh = _get_fruit_mesh()
	var n_coc: int = 6 if is_mature else 5
	var neck_w: Vector3 = wp + top_loc
	for ci in range(n_coc):
		var a: float = (float(ci) / float(n_coc)) * TAU + wp.z * 0.5
		var crad: float = (0.28 if is_mature else 0.32) * sc
		var cpos: Vector3 = neck_w + Vector3(cos(a) * crad, (-0.18 if (ci % 2 == 0) else -0.34) * sc, sin(a) * crad)
		var csc: float = (1.28 if is_mature else 1.02) * sc
		var is_gold: bool = is_mature and (ci % 3 == 0)
		var cb := Basis(Vector3.UP, -a).scaled_local(Vector3(csc, csc * 0.92, csc))
		_queue_mm("fruit_orange" if is_gold else "fruit_green", f_mesh, _get_fruit_mat(is_gold), Transform3D(cb, cpos))

	# 2-Layer Depth-Staggered Volumetric Arching Coconut Frond Crown (-20 deg tilt toward 30 deg camera -> NEVER flat cardboard!)
	var c_key: String = "coconut_crown_m" if is_mature else "coconut_crown_y"
	if not _prop_quad_cache.has(c_key):
		if is_mature:
			_prop_quad_cache[c_key] = _make_quad_uv(4.95, 3.85, Rect2(0.522, 0.542, 0.452, 0.345), false)
		else:
			_prop_quad_cache[c_key] = _make_quad_uv(4.25, 2.85, Rect2(0.042, 0.580, 0.413, 0.258), false)
	var q_cc: ArrayMesh = _prop_quad_cache[c_key] as ArrayMesh
	var b_rot_c := Basis.from_euler(Vector3(deg_to_rad(-20.0 if is_mature else -18.0), deg_to_rad(45.0), 0.0))
	for li in range(2):
		var flp: float = 1.0 if li == 0 else -1.0
		var lsc: float = (1.02 if li == 0 else 0.88) * sc
		var lp: Vector3 = neck_w + cam_fwd * ((0.42 if li == 0 else -0.34) * sc) + Vector3(0.0, (0.55 if li == 0 else 0.88) * sc, 0.0)
		var sh_c: int = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if li == 0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_queue_mm(c_key + ("_sh" if li == 0 else ""), q_cc, mat_t, Transform3D(b_rot_c.scaled_local(Vector3(lsc * flp, lsc, 1.0)), lp), sh_c)
	return holder


static func build_living_wildlife(parent: Node3D) -> Dictionary:
	## 3 Ultra-Light GPU MultiMesh Living Micro-Wildlife Systems (0 MB VRAM, +3 Draw Calls total!):
	##   1. 14 Flapping Tropical Butterflies orbiting lotus blooms, water-hyacinth & sunlit meadow (hides in Rain [R]!)
	##   2. 24 Drifting Glowing Emerald-Gold Fireflies in Dark Jungle & around the Ancient Waystone!
	##   3. 3 Soaring Coastal White Seabirds gliding lazily high above Emerald Bay!
	var res := {}

	# --- 1. 14 FLAPPING TROPICAL BUTTERFLIES ---
	var st_bf := SurfaceTool.new(); st_bf.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Two delicate wings hinged along X=0 (left wing X<0, right wing X>0; UV.x = wing distance from spine)
	for sgn in [-1.0, 1.0]:
		var w0 := Vector3(0.0, 0.0,  0.07)
		var w1 := Vector3(sgn * 0.16, 0.0,  0.12)
		var w2 := Vector3(sgn * 0.14, 0.0, -0.02)
		var w3 := Vector3(0.0, 0.0, -0.09)
		var w4 := Vector3(sgn * 0.11, 0.0, -0.10)
		st_bf.set_normal(Vector3.UP); st_bf.set_uv(Vector2(0.0, 1.0)); st_bf.add_vertex(w0)
		st_bf.set_normal(Vector3.UP); st_bf.set_uv(Vector2(1.0, 1.0)); st_bf.add_vertex(w1)
		st_bf.set_normal(Vector3.UP); st_bf.set_uv(Vector2(1.0, 0.4)); st_bf.add_vertex(w2)
		st_bf.set_normal(Vector3.UP); st_bf.set_uv(Vector2(0.0, 1.0)); st_bf.add_vertex(w0)
		st_bf.set_normal(Vector3.UP); st_bf.set_uv(Vector2(1.0, 0.4)); st_bf.add_vertex(w2)
		st_bf.set_normal(Vector3.UP); st_bf.set_uv(Vector2(0.0, 0.0)); st_bf.add_vertex(w3)
		st_bf.set_normal(Vector3.UP); st_bf.set_uv(Vector2(0.0, 0.0)); st_bf.add_vertex(w3)
		st_bf.set_normal(Vector3.UP); st_bf.set_uv(Vector2(1.0, 0.4)); st_bf.add_vertex(w2)
		st_bf.set_normal(Vector3.UP); st_bf.set_uv(Vector2(0.8, 0.0)); st_bf.add_vertex(w4)
	var bf_mesh: ArrayMesh = st_bf.commit()

	var sh_bf := Shader.new()
	sh_bf.code = """
shader_type spatial;
render_mode cull_disabled, unshaded;
varying vec3 v_col;
void vertex() {
	vec3 orig = MODEL_MATRIX[3].xyz;
	float sd = fract(sin(dot(orig.xz, vec2(12.9898, 78.233))) * 43758.5453);
	float spd = 0.72 + sd * 0.45;
	float t = TIME * spd + sd * 6.28318;
	float ox = sin(t) * 1.45;
	float oz = sin(t * 2.0) * 0.85;
	float oy = sin(t * 2.7 + sd * 4.0) * 0.28;
	// Forward tangent along figure-8 flight path
	vec2 vel = normalize(vec2(cos(t) * 1.45, cos(t * 2.0) * 1.70) + vec2(0.001));
	float flap = sin(TIME * (14.0 + sd * 5.0) + sd * 9.0) * 0.92;
	vec3 p = VERTEX;
	float wing_d = abs(p.x);
	p.y += sin(flap) * wing_d * 0.95;
	p.x = sign(p.x) * cos(flap * 0.55) * wing_d;
	VERTEX = vec3(p.x * vel.y + p.z * vel.x + ox, p.y + oy, -p.x * vel.x + p.z * vel.y + oz);
	v_col = COLOR.rgb;
}
void fragment() {
	// Crisp painted butterfly wing pattern: dark ink body spine + rich golden/azure wing tips!
	float body = 1.0 - smoothstep(0.0, 0.16, UV.x);
	float border = smoothstep(0.76, 1.0, UV.x);
	vec3 wing_c = mix(v_col * 0.92, v_col * 0.24, max(body * 0.85, border * 0.80));
	ALBEDO = wing_c;
}
"""
	var mat_bf := ShaderMaterial.new(); mat_bf.shader = sh_bf
	var bf_spots: Array = [
		[Vector2(11.6, 15.2), Color(1.00, 0.86, 0.24)], # Over Pink Lotus!
		[Vector2(17.2, 16.0), Color(0.54, 0.88, 1.00)], # Over White-Gold Lotus!
		[Vector2( 6.0, 14.0), Color(1.00, 0.94, 0.78)], # Over Water-Hyacinth!
		[Vector2(13.8,  3.2), Color(1.00, 0.76, 0.26)],
		[Vector2( 7.0, 18.0), Color(0.62, 0.92, 1.00)],
		[Vector2(-7.8,  9.6), Color(1.00, 0.84, 0.22)], # Camp Papaya Garden!
		[Vector2(-5.4, 13.8), Color(1.00, 0.92, 0.82)],
		[Vector2( 2.4, -10.4), Color(1.00, 0.82, 0.28)], # North Trail Papayas!
		[Vector2(10.8, -13.2), Color(0.58, 0.88, 1.00)], # East Meadow Glade!
		[Vector2(15.2, -10.8), Color(1.00, 0.72, 0.30)],
		[Vector2(19.4, -13.4), Color(1.00, 0.90, 0.32)],
		[Vector2( 5.4,  -6.8), Color(1.00, 0.86, 0.36)], # Blossoming Bonsai!
		[Vector2(-2.2,  -5.5), Color(0.64, 0.92, 1.00)],
		[Vector2( 1.5,   4.8), Color(1.00, 0.94, 0.80)],
	]
	var mm_bf := MultiMesh.new()
	mm_bf.transform_format = MultiMesh.TRANSFORM_3D
	mm_bf.use_colors = true
	mm_bf.mesh = bf_mesh
	mm_bf.instance_count = bf_spots.size()
	for i in range(bf_spots.size()):
		var p2: Vector2 = bf_spots[i][0] as Vector2
		var by: float = maxf(ChunkData.WATER_LEVEL_Y + 0.65, ChunkData.sample_terrain_y(p2.x, p2.y) + 1.05)
		mm_bf.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(p2.x, by, p2.y)))
		mm_bf.set_instance_color(i, bf_spots[i][1] as Color)
	var mmi_bf := MultiMeshInstance3D.new()
	mmi_bf.name = "ExploreButterfliesMM"
	mmi_bf.multimesh = mm_bf
	mmi_bf.custom_aabb = AABB(Vector3(-30.0, -2.0, -30.0), Vector3(115.0, 14.0, 62.0))
	mmi_bf.material_override = mat_bf
	mmi_bf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi_bf)
	res["butterflies"] = mmi_bf

	# --- 2. 24 DRIFTING LUMINOUS FIREFLIES (Dark Jungle + Waystone!) ---
	var q_ff := _make_quad_uv(0.28, 0.28, Rect2(0.0, 0.0, 1.0, 1.0), false)
	var sh_ff := Shader.new()
	sh_ff.code = """
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;
varying float v_pulse;
varying vec3 v_col;
void vertex() {
	vec3 orig = MODEL_MATRIX[3].xyz;
	float sd = fract(sin(dot(orig.xz, vec2(41.1, 97.3))) * 43758.5453);
	float t = TIME * (0.55 + sd * 0.45) + sd * 6.28318;
	vec3 drift = vec3(sin(t) * 1.15, sin(t * 1.6 + 1.2) * 0.42, cos(t * 0.85) * 1.15);
	// Face 45-deg camera cleanly (no billboard distortion)
	VERTEX += drift;
	v_pulse = pow(0.5 + 0.5 * sin(TIME * (1.8 + sd * 1.4) + sd * 12.0), 2.2);
	v_col = COLOR.rgb;
}
void fragment() {
	float r = length(UV * 2.0 - 1.0);
	if (r > 1.0) discard;
	float glow = exp(-r * r * 5.5) * (0.28 + 0.72 * v_pulse);
	ALBEDO = v_col * 1.35;
	ALPHA = glow;
}
"""
	var mat_ff := ShaderMaterial.new(); mat_ff.shader = sh_ff
	var mm_ff := MultiMesh.new()
	mm_ff.transform_format = MultiMesh.TRANSFORM_3D
	mm_ff.use_colors = true
	mm_ff.mesh = q_ff
	mm_ff.instance_count = 24
	var rng_ff := RandomNumberGenerator.new(); rng_ff.seed = 994411
	var ff_rot := Basis.from_euler(Vector3(deg_to_rad(-28.0), deg_to_rad(45.0), 0.0))
	for i in range(24):
		var fx: float; var fz: float; var fc: Color
		if i < 4:
			# 4 emerald-cyan spirit fireflies orbiting the Ancient Waystone (-6.0, 7.0)!
			fx = -6.0 + rng_ff.randf_range(-1.8, 1.8)
			fz =  7.0 + rng_ff.randf_range(-1.8, 1.8)
			fc = Color(0.32, 1.00, 0.78)
		else:
			# 20 warm golden-emerald fireflies drifting deep inside the Dark Jungle Edge!
			fx = rng_ff.randf_range(-21.0, -4.5)
			fz = rng_ff.randf_range(-20.0, -4.0)
			fc = Color(0.86, 1.00, 0.36) if (i % 2 == 0) else Color(0.45, 0.98, 0.68)
		var fy: float = ChunkData.sample_terrain_y(fx, fz) + rng_ff.randf_range(0.85, 2.35)
		mm_ff.set_instance_transform(i, Transform3D(ff_rot, Vector3(fx, fy, fz)))
		mm_ff.set_instance_color(i, fc)
	var mmi_ff := MultiMeshInstance3D.new()
	mmi_ff.name = "ExploreFirefliesMM"
	mmi_ff.multimesh = mm_ff
	mmi_ff.material_override = mat_ff
	mmi_ff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi_ff)
	res["fireflies"] = mmi_ff

	# --- 3. 3 GRACEFUL COASTAL SEABIRDS GLIDING OVER OPEN EMERALD BAY ---
	var st_bd := SurfaceTool.new(); st_bd.begin(Mesh.PRIMITIVE_TRIANGLES)
	for sgn in [-1.0, 1.0]:
		var b0 := Vector3(0.0, 0.0,  0.10)
		var b1 := Vector3(sgn * 0.24, 0.03, 0.03)
		var b2 := Vector3(sgn * 0.44, -0.02, -0.09)
		var b3 := Vector3(0.0, 0.0, -0.09)
		st_bd.set_normal(Vector3.UP); st_bd.set_uv(Vector2(0.0, 1.0)); st_bd.add_vertex(b0)
		st_bd.set_normal(Vector3.UP); st_bd.set_uv(Vector2(0.5, 0.5)); st_bd.add_vertex(b1)
		st_bd.set_normal(Vector3.UP); st_bd.set_uv(Vector2(0.0, 0.0)); st_bd.add_vertex(b3)
		st_bd.set_normal(Vector3.UP); st_bd.set_uv(Vector2(0.5, 0.5)); st_bd.add_vertex(b1)
		st_bd.set_normal(Vector3.UP); st_bd.set_uv(Vector2(1.0, 0.0)); st_bd.add_vertex(b2)
		st_bd.set_normal(Vector3.UP); st_bd.set_uv(Vector2(0.0, 0.0)); st_bd.add_vertex(b3)
	var bd_mesh: ArrayMesh = st_bd.commit()
	var sh_bd := Shader.new()
	sh_bd.code = """
shader_type spatial;
render_mode cull_disabled, unshaded;
void vertex() {
	vec3 orig = MODEL_MATRIX[3].xyz;
	float sd = fract(sin(dot(orig.xz, vec2(17.1, 61.7))) * 43758.5453);
	float ang = TIME * (0.24 + sd * 0.08) + sd * 6.28318;
	float rad = 3.8 + sd * 2.0;
	float ox = cos(ang) * rad;
	float oz = sin(ang) * rad;
	float tx = -sin(ang);
	float tz =  cos(ang);
	float flap = sin(TIME * (4.2 + sd * 1.1) + sd * 5.0) * 0.34;
	vec3 p = VERTEX;
	p.y += sin(flap) * abs(p.x) * 0.85;
	VERTEX = vec3(p.x * tz + p.z * tx + ox, p.y + sin(ang * 2.0) * 0.25, -p.x * tx + p.z * tz + oz);
}
void fragment() {
	float tip = smoothstep(0.46, 1.0, UV.x);
	ALBEDO = mix(vec3(0.76, 0.82, 0.86), vec3(0.24, 0.28, 0.34), tip * 0.85);
}
"""
	var mat_bd := ShaderMaterial.new(); mat_bd.shader = sh_bd
	var mm_bd := MultiMesh.new()
	mm_bd.transform_format = MultiMesh.TRANSFORM_3D
	mm_bd.mesh = bd_mesh
	mm_bd.instance_count = 3
	var bd_centers: Array[Vector3] = [Vector3(24.5, 5.2, 23.0), Vector3(27.0, 5.6, 19.5), Vector3(21.5, 5.0, 25.5)]
	for i in range(3):
		mm_bd.set_instance_transform(i, Transform3D(Basis.IDENTITY, bd_centers[i]))
	var mmi_bd := MultiMeshInstance3D.new()
	mmi_bd.name = "ExploreBayBirdsMM"
	mmi_bd.multimesh = mm_bd
	mmi_bd.custom_aabb = AABB(Vector3(-30.0, 0.0, -30.0), Vector3(120.0, 22.0, 70.0))
	mmi_bd.material_override = mat_bd
	mmi_bd.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi_bd)
	res["birds"] = mmi_bd
	return res


static func build_ghibli_atmosphere(parent: Node3D) -> Dictionary:
	## 3 Ultra-Light Studio Ghibli AAA Atmospheric GPU MultiMeshes (0 MB VRAM, +3 Draw Calls!):
	##   1. 7 Diagonal Volumetric Sunbeam Shafts (God-Rays) piercing through Dark Jungle, Camp & Blossoming Bonsai (fades in Rain!)
	##   2. 38 Drifting Sunlit Golden Pollen Motes & Tumbling Blossom Petals (hides cleanly in Rain!)
	##   3. 18 Rising Glowing Orange-Gold Campfire Spark Embers spiraling upward above the stew pot!
	var res := {}

	# --- 1. VOLUMETRIC GOLDEN SUNBEAMS (GOD-RAYS) ---
	var q_ray := _make_quad_uv(3.4, 13.5, Rect2(0.0, 0.0, 1.0, 1.0), true)
	var sh_ray := Shader.new()
	sh_ray.code = """
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;
uniform float u_sun_alpha = 1.0;
varying float v_sd;
void vertex() {
	vec3 orig = MODEL_MATRIX[3].xyz;
	v_sd = fract(sin(dot(orig.xz, vec2(12.9898, 78.233))) * 43758.5453) * 6.28318;
}
void fragment() {
	float x = (UV.x - 0.5) * 2.0;
	float h_prof = exp(-x * x * 4.2);
	float v_fade = smoothstep(0.0, 0.30, UV.y) * smoothstep(1.0, 0.22, UV.y);
	// Soft sub-shaft streaks gliding subtly with afternoon dust!
	float streak = 0.72 + 0.28 * sin(UV.x * 15.0 + TIME * 0.45 + v_sd) * sin(UV.y * 5.0 - TIME * 0.30 + v_sd);
	float pulse = 0.86 + 0.14 * sin(TIME * 0.65 + v_sd);
	float a = h_prof * v_fade * streak * pulse * 0.095 * u_sun_alpha;
	if (a < 0.002) discard;
	ALBEDO = vec3(1.00, 0.90, 0.62);
	ALPHA = a;
}
"""
	var mat_ray := ShaderMaterial.new(); mat_ray.shader = sh_ray
	var ray_spots: Array = [
		[Vector2(-12.2, -10.4), 1.15], # Piercing into Dark Jungle Clearing!
		[Vector2(-16.2,  -4.8), 1.05], # Dark Jungle Edge
		[Vector2( -3.6,   6.4), 0.95], # Warm beam touching Explorer Camp!
		[Vector2(  2.0, -21.8), 1.18], # Illuminating relocated Grand Blossoming Bonsai behind North Battlefield!
		[Vector2( 13.6, -12.4), 1.05], # Sunlit East Meadow
		[Vector2( 23.8, -18.0), 1.10], # Illuminating relocated Golden Highland Bonsai!
		[Vector2(  4.0,   8.6), 0.92], # Harbor Stone Quay Approach!
	]
	var mm_ray := MultiMesh.new()
	mm_ray.transform_format = MultiMesh.TRANSFORM_3D
	mm_ray.mesh = q_ray
	mm_ray.instance_count = ray_spots.size()
	# Slant cleanly along golden afternoon sun direction (upper-left -> lower-right across 45-deg iso view!)
	var ray_rot := Basis.from_euler(Vector3(deg_to_rad(-16.0), deg_to_rad(45.0), deg_to_rad(-34.0)))
	for i in range(ray_spots.size()):
		var rp2: Vector2 = ray_spots[i][0] as Vector2
		var rsc: float = float(ray_spots[i][1])
		var ry: float = ChunkData.sample_terrain_y(rp2.x, rp2.y) - 0.35
		mm_ray.set_instance_transform(i, Transform3D(ray_rot.scaled_local(Vector3(rsc, rsc, 1.0)), Vector3(rp2.x, ry, rp2.y)))
	var mmi_ray := MultiMeshInstance3D.new()
	mmi_ray.name = "ExploreSunbeamsMM"
	mmi_ray.multimesh = mm_ray
	mmi_ray.material_override = mat_ray
	mmi_ray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi_ray)
	res["sunbeams"] = mmi_ray
	res["sunbeams_mat"] = mat_ray

	# --- 2. FALLING GOLDEN BLOSSOM PETALS & DRIFTING SUNLIT POLLEN MOTES ---
	var q_pet := _make_quad_uv(0.20, 0.13, Rect2(0.0, 0.0, 1.0, 1.0), false)
	var sh_pet := Shader.new()
	sh_pet.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;
varying vec3 v_col;
varying float v_alpha;
void vertex() {
	vec3 orig = MODEL_MATRIX[3].xyz;
	float sd = fract(sin(dot(orig.xz, vec2(27.3, 83.7))) * 43758.5453);
	float sd2 = fract(sin(dot(orig.xz, vec2(91.1, 19.4))) * 43758.5453);
	float fall = fract(sd - TIME * (0.068 + sd2 * 0.042));
	float y_off = fall * 5.4;
	float t = TIME * (1.25 + sd * 0.9) + sd * 6.28318;
	vec3 drift = vec3(
		sin(t) * (0.85 + sd2 * 0.55) + (1.0 - fall) * 0.85,
		y_off,
		cos(t * 0.82 + 1.1) * (0.75 + sd * 0.45) + (1.0 - fall) * 0.55
	);
	// Gentle petal flutter spin
	float spin = TIME * (2.6 + sd2 * 2.2) + sd * 6.28318;
	float cs = cos(spin); float sn = sin(spin);
	vec3 p = VERTEX;
	p = vec3(p.x * cs - p.y * sn, p.x * sn + p.y * cs, p.z);
	VERTEX = p + drift;
	v_col = COLOR.rgb;
	v_alpha = smoothstep(0.0, 0.14, fall) * smoothstep(1.0, 0.82, fall);
}
void fragment() {
	vec2 d = UV * 2.0 - 1.0;
	float r = dot(d, d);
	if (r > 1.0) discard;
	float a = (1.0 - smoothstep(0.45, 1.0, r)) * v_alpha * 0.88;
	ALBEDO = v_col;
	ALPHA = a;
}
"""
	var mat_pet := ShaderMaterial.new(); mat_pet.shader = sh_pet
	var mm_pet := MultiMesh.new()
	mm_pet.transform_format = MultiMesh.TRANSFORM_3D
	mm_pet.use_colors = true
	mm_pet.mesh = q_pet
	mm_pet.instance_count = 38
	var rng_p := RandomNumberGenerator.new(); rng_p.seed = 773319
	var pet_rot := Basis.from_euler(Vector3(deg_to_rad(-28.0), deg_to_rad(45.0), 0.0))
	for i in range(38):
		var px: float; var pz: float; var pc: Color; var psc: float
		if i < 16:
			# Golden-Shower Blossom Petals drifting gracefully around relocated Blossoming Bonsais (2.0, -22.2) & (-5.2, -22.4)!
			var ctr := Vector2(2.0, -22.2) if (i < 10) else Vector2(-5.2, -22.4)
			px = ctr.x + rng_p.randf_range(-3.6, 3.6)
			pz = ctr.y + rng_p.randf_range(-3.2, 3.2)
			pc = Color(1.00, 0.88, 0.34) if (i % 2 == 0) else Color(1.00, 0.95, 0.62)
			psc = rng_p.randf_range(0.95, 1.35)
		elif i < 26:
			# Warm Amber Leaves falling around relocated Golden Highland Bonsais (24.4, -18.4) & (16.4, -22.6)!
			var gctr := Vector2(24.4, -18.4) if (i < 21) else Vector2(16.4, -22.6)
			px = gctr.x + rng_p.randf_range(-3.8, 3.8)
			pz = gctr.y + rng_p.randf_range(-3.4, 3.4)
			pc = Color(0.98, 0.74, 0.26)
			psc = rng_p.randf_range(0.90, 1.28)
		else:
			# Sunlit Floating Golden Pollen Motes across Camp & Meadow!
			px = rng_p.randf_range(-10.0, 12.0)
			pz = rng_p.randf_range(-6.0, 12.0)
			pc = Color(1.00, 0.96, 0.74)
			psc = rng_p.randf_range(0.55, 0.80)
		var py: float = ChunkData.sample_terrain_y(px, pz) + 0.25
		mm_pet.set_instance_transform(i, Transform3D(pet_rot.scaled_local(Vector3(psc, psc, 1.0)), Vector3(px, py, pz)))
		mm_pet.set_instance_color(i, pc)
	var mmi_pet := MultiMeshInstance3D.new()
	mmi_pet.name = "ExplorePollenPetalsMM"
	mmi_pet.multimesh = mm_pet
	mmi_pet.material_override = mat_pet
	mmi_pet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi_pet)
	res["pollen_petals"] = mmi_pet

	# --- 3. RISING LUMINOUS CAMPFIRE SPARK EMBERS (-0.8, 7.6) ---
	var q_em := _make_quad_uv(0.14, 0.14, Rect2(0.0, 0.0, 1.0, 1.0), false)
	var sh_em := Shader.new()
	sh_em.code = """
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;
varying float v_life;
void vertex() {
	vec3 orig = MODEL_MATRIX[3].xyz;
	float sd = fract(sin(dot(orig.xz, vec2(53.7, 31.9))) * 43758.5453);
	float sd2 = fract(sin(dot(orig.xz, vec2(17.9, 91.3))) * 43758.5453);
	float life = fract(TIME * (0.28 + sd2 * 0.18) + sd);
	float ang = life * 6.28318 * (1.2 + sd * 0.6) + sd * 6.28318;
	float rad = 0.08 + life * (0.42 + sd2 * 0.30);
	vec3 drift = vec3(cos(ang) * rad, life * 3.15, sin(ang) * rad);
	float sc = mix(1.05, 0.35, life);
	VERTEX = VERTEX * sc + drift;
	v_life = life;
}
void fragment() {
	float r = length(UV * 2.0 - 1.0);
	if (r > 1.0) discard;
	float glow = exp(-r * r * 5.2);
	float fade = smoothstep(0.0, 0.10, v_life) * smoothstep(1.0, 0.42, v_life);
	vec3 col = mix(vec3(1.00, 0.88, 0.34), vec3(1.00, 0.36, 0.06), v_life);
	ALBEDO = col * 1.65;
	ALPHA = glow * fade;
}
"""
	var mat_em := ShaderMaterial.new(); mat_em.shader = sh_em
	var mm_em := MultiMesh.new()
	mm_em.transform_format = MultiMesh.TRANSFORM_3D
	mm_em.mesh = q_em
	mm_em.instance_count = 18
	var rng_e := RandomNumberGenerator.new(); rng_e.seed = 661188
	var fire_w_y: float = ChunkData.sample_terrain_y(-0.8, 7.6) + 0.48
	for i in range(18):
		var ex: float = -0.8 + rng_e.randf_range(-0.24, 0.24)
		var ez: float =  7.6 + rng_e.randf_range(-0.24, 0.24)
		mm_em.set_instance_transform(i, Transform3D(pet_rot, Vector3(ex, fire_w_y, ez)))
	var mmi_em := MultiMeshInstance3D.new()
	mmi_em.name = "ExploreCampEmbersMM"
	mmi_em.multimesh = mm_em
	mmi_em.custom_aabb = AABB(Vector3(-6.0, -1.0, 4.0), Vector3(10.0, 8.0, 10.0))
	mmi_em.material_override = mat_em
	mmi_em.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi_em)
	res["fire_embers"] = mmi_em
	return res


static func _append_oriented_box_to_st(st: SurfaceTool, center: Vector3, sz: Vector3, b: Basis, uv_scale: float = 0.52) -> void:
	## Appends a crisp 3D oriented masonry block with guaranteed Godot CW outward face winding
	## AND true metric per-face UVs (so hand-painted stone bricks & 3D normal maps NEVER stretch or skew!)
	var hx: float = sz.x * 0.5
	var hy: float = sz.y * 0.5
	var hz: float = sz.z * 0.5
	var uo: float = fract_f(center.x * 0.37 + center.z * 0.53)
	var vo: float = fract_f(center.y * 0.41 + center.x * 0.19)
	# Each entry: [v0, v1, v2, v3, face_width_m, face_height_m]
	var faces: Array = [
		[Vector3(-hx,  hy, -hz), Vector3( hx,  hy, -hz), Vector3( hx,  hy,  hz), Vector3(-hx,  hy,  hz), sz.x, sz.z], # +Y top
		[Vector3(-hx, -hy,  hz), Vector3( hx, -hy,  hz), Vector3( hx, -hy, -hz), Vector3(-hx, -hy, -hz), sz.x, sz.z], # -Y bot
		[Vector3(-hx,  hy,  hz), Vector3( hx,  hy,  hz), Vector3( hx, -hy,  hz), Vector3(-hx, -hy,  hz), sz.x, sz.y], # +Z front
		[Vector3( hx,  hy, -hz), Vector3(-hx,  hy, -hz), Vector3(-hx, -hy, -hz), Vector3( hx, -hy, -hz), sz.x, sz.y], # -Z back
		[Vector3( hx,  hy,  hz), Vector3( hx,  hy, -hz), Vector3( hx, -hy, -hz), Vector3( hx, -hy,  hz), sz.z, sz.y], # +X right
		[Vector3(-hx,  hy, -hz), Vector3(-hx,  hy,  hz), Vector3(-hx, -hy,  hz), Vector3(-hx, -hy, -hz), sz.z, sz.y], # -X left
	]
	for f in faces:
		var v0: Vector3 = center + b * (f[0] as Vector3)
		var v1: Vector3 = center + b * (f[1] as Vector3)
		var v2: Vector3 = center + b * (f[2] as Vector3)
		var v3: Vector3 = center + b * (f[3] as Vector3)
		var fu: float = float(f[4]) * uv_scale
		var fv: float = float(f[5]) * uv_scale
		st.set_uv(Vector2(uo,      vo     )); st.add_vertex(v0)
		st.set_uv(Vector2(uo + fu, vo     )); st.add_vertex(v1)
		st.set_uv(Vector2(uo + fu, vo + fv)); st.add_vertex(v2)
		st.set_uv(Vector2(uo,      vo     )); st.add_vertex(v0)
		st.set_uv(Vector2(uo + fu, vo + fv)); st.add_vertex(v2)
		st.set_uv(Vector2(uo,      vo + fv)); st.add_vertex(v3)


static func fract_f(v: float) -> float:
	return v - floorf(v)


static func build_dimensional_rift(parent: Node3D, pos_xz: Vector2) -> Dictionary:
	## Deep Jungle Dungeon Portal (Ancient Mossy Temple Ruin Gate + Rotating Runic Ring + Shattered Floating Arch + Sky Light Pillar!)
	##   1. 2-Tier Weathered Stepped Temple Stone Dais + Twin Carved Square Stone Pillars (with moss & fine glowing rune grooves)
	##   2. 3 Shattered Floating Archway Keystone/Lintel Blocks levitating softly over the broken gate!
	##   3. Rotating Forged Dark-Iron & Ancient Bronze Runic Ring framing the dimensional tear
	##   4. Natural Mossy Rainforest Boulders hugging the ruins (ZERO smooth purple ovals!)
	##   5. Preserved Cosmic Rift Aura: Torn Starry Void Core + Crisp Arcane Floor Seal + 24m Sky-Piercing Light Pillar + Floating Shards & Sparks!
	var wy: float = ChunkData.sample_terrain_y(pos_xz.x, pos_xz.y)
	var wp := Vector3(pos_xz.x, wy, pos_xz.y)
	var holder := Node3D.new()
	holder.name = "DarkJungleDungeonPortal"
	holder.position = wp
	parent.add_child(holder)

	# Solid center & twin pillar colliders so player can walk cleanly up to the temple entrance steps without clipping!
	ChunkData.add_collider(pos_xz.x, pos_xz.y, 1.38)
	var gate_b := Basis(Vector3.UP, deg_to_rad(45.0)) # +X = gate width (right), +Z = faces hero/camera!
	var pil_l_w: Vector3 = wp + gate_b * Vector3(-1.82, 0.0, 0.0)
	var pil_r_w: Vector3 = wp + gate_b * Vector3( 1.82, 0.0, 0.0)
	ChunkData.add_collider(pil_l_w.x, pil_l_w.z, 0.62)
	ChunkData.add_collider(pil_r_w.x, pil_r_w.z, 0.62)
	# Register X-Ray occluders on BOTH solid temple pillars + upper portal arch so hero behind either pillar shows crisp X-Ray!
	_add_tight_occluder(pil_l_w + Vector3(0.0, 2.2, 0.0), Vector3(0.65, 2.2, 0.65))
	_add_tight_occluder(pil_r_w + Vector3(0.0, 2.2, 0.0), Vector3(0.65, 2.2, 0.65))
	_add_tight_occluder(wp + Vector3(0.0, 2.3, 0.0), Vector3(1.15, 2.1, 1.15))

	# --- 1. ORNATE FLUTED ANCIENT TEMPLE GATE + MULTI-TIER STAIRS + TWIN BRAZIER PEDESTALS ---
	var st_stone := SurfaceTool.new(); st_stone.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_metal := SurfaceTool.new(); st_metal.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_vines := SurfaceTool.new(); st_vines.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new(); rng.seed = 909117

	# 2-Tier Stepped Ancient Temple Dais + 3-Step Grand Entrance Threshold + Edge Trim Coping Blocks
	_append_oriented_box_to_st(st_stone, Vector3(0.0, 0.08, 0.0), Vector3(4.55, 0.24, 3.15), gate_b)
	_append_oriented_box_to_st(st_stone, Vector3(0.0, 0.25, 0.0), Vector3(3.55, 0.18, 2.30), gate_b)
	_append_oriented_box_to_st(st_stone, gate_b * Vector3(0.0, 0.14, 1.48), Vector3(2.45, 0.16, 0.56), gate_b)
	_append_oriented_box_to_st(st_stone, gate_b * Vector3(0.0, 0.05, 1.98), Vector3(2.85, 0.14, 0.54), gate_b)
	for cs in [-1.0, 1.0]:
		var b_sl := gate_b.rotated(Vector3.UP, cs * 0.16)
		_append_oriented_box_to_st(st_stone, gate_b * Vector3(cs * 2.02, 0.04, 1.50), Vector3(0.76, 0.14, 0.64), b_sl)
		# Low carved stair cheek walls framing the front entrance steps
		_append_oriented_box_to_st(st_stone, gate_b * Vector3(cs * 1.42, 0.20, 1.42), Vector3(0.32, 0.28, 0.92), gate_b)

	# Twin Ornate Fluted Ancient Temple Pillars (multi-tier plinth + 4 sculpted corner pilasters + relief medallion + 3-tier cornice + iron clamps & chains!)
	for sgn in [-1.0, 1.0]:
		var px: float = sgn * 1.86
		# Multi-tier stepped pedestal base
		_append_oriented_box_to_st(st_stone, gate_b * Vector3(px, 0.30, 0.0), Vector3(1.06, 0.24, 1.06), gate_b)
		_append_oriented_box_to_st(st_stone, gate_b * Vector3(px, 0.49, 0.0), Vector3(0.88, 0.18, 0.88), gate_b)
		_append_oriented_box_to_st(st_stone, gate_b * Vector3(px, 0.65, 0.0), Vector3(0.76, 0.14, 0.76), gate_b)

		# Recessed central masonry shaft (3 slightly settled ancient stone drums!)
		var b_t1 := gate_b * Basis.from_euler(Vector3(0.012 * sgn, 0.02 * sgn, -0.018 * sgn))
		var b_t2 := gate_b * Basis.from_euler(Vector3(-0.015, -0.03 * sgn, 0.022 * sgn))
		var b_t3 := gate_b * Basis.from_euler(Vector3(0.018, 0.015 * sgn, -0.028 * sgn))
		_append_oriented_box_to_st(st_stone, gate_b * Vector3(px, 1.15, 0.0), Vector3(0.54, 0.88, 0.54), b_t1)
		_append_oriented_box_to_st(st_stone, gate_b * Vector3(px - sgn * 0.015, 2.00, 0.01), Vector3(0.52, 0.86, 0.52), b_t2)
		_append_oriented_box_to_st(st_stone, gate_b * Vector3(px - sgn * 0.025, 2.80, -0.01), Vector3(0.50, 0.78, 0.50), b_t3)

		# 4 Sculpted Corner Pilaster Ribs (creates crisp vertical architectural fluting & shadowed relief channels!)
		for cx_p in [-0.25, 0.25]:
			for cz_p in [-0.25, 0.25]:
				_append_oriented_box_to_st(st_stone, gate_b * Vector3(px + cx_p, 1.94, cz_p), Vector3(0.15, 2.40, 0.15), b_t1)

		# Mid-column carved relief stone band + front sculpted temple crest medallion!
		_append_oriented_box_to_st(st_stone, gate_b * Vector3(px - sgn * 0.01, 1.62, 0.0), Vector3(0.72, 0.12, 0.72), b_t2)
		_append_oriented_box_to_st(st_stone, gate_b * Vector3(px - sgn * 0.02, 2.38, 0.0), Vector3(0.70, 0.11, 0.70), b_t2)
		_append_oriented_box_to_st(st_stone, gate_b * Vector3(px - sgn * 0.02, 2.00, 0.30), Vector3(0.32, 0.42, 0.10), b_t2)

		# 3-Tier Ornate Stepped Cornice Capital + Jagged Broken Crown!
		_append_oriented_box_to_st(st_stone, gate_b * Vector3(px - sgn * 0.03, 3.20, 0.0), Vector3(0.74, 0.13, 0.74), b_t3)
		_append_oriented_box_to_st(st_stone, gate_b * Vector3(px - sgn * 0.04, 3.34, 0.0), Vector3(0.92, 0.16, 0.92), b_t3)
		_append_oriented_box_to_st(st_stone, gate_b * Vector3(px - sgn * 0.04, 3.49, 0.0), Vector3(1.02, 0.14, 1.02), b_t3)
		_append_oriented_box_to_st(st_stone, gate_b * Vector3(px + sgn * 0.12, 3.66, 0.04), Vector3(0.50, 0.24, 0.56), gate_b * Basis.from_euler(Vector3(0.08, 0.14 * sgn, -0.18 * sgn)))

		# Forged Dark-Iron & Ancient Bronze Clamps + Corner Rivet Brackets + Broken Hanging Chains (IRON CRYPT signature!)
		for cy_m in [0.76, 2.98]:
			_append_oriented_box_to_st(st_metal, gate_b * Vector3(px - sgn * 0.015, cy_m, 0.0), Vector3(0.74, 0.09, 0.74), b_t1)
		# Bronze corner brackets gripping the upper capital!
		_append_oriented_box_to_st(st_metal, gate_b * Vector3(px - sgn * 0.04, 3.34, 0.47), Vector3(0.38, 0.22, 0.08), b_t3)
		_append_oriented_box_to_st(st_metal, gate_b * Vector3(px + sgn * 0.46, 3.34, 0.0), Vector3(0.08, 0.22, 0.38), b_t3)
		# 2 Broken Iron Chains dangling organically from each pillar capital!
		var ch1_pts: Array[Vector3] = [
			gate_b * Vector3(px + sgn * 0.45, 3.24, 0.28),
			gate_b * Vector3(px + sgn * 0.56, 2.74, 0.32),
			gate_b * Vector3(px + sgn * 0.52, 2.22, 0.36),
			gate_b * Vector3(px + sgn * 0.44, 1.78, 0.30),
		]
		_append_curved_branch(st_metal, ch1_pts, [0.036, 0.030, 0.028, 0.024], 5, 1.0)
		for ci_l in range(5):
			var lt: float = float(ci_l) / 4.0
			var lp_c: Vector3 = ch1_pts[0].lerp(ch1_pts[3], lt) + gate_b * Vector3(sgn * sin(lt * PI) * 0.10, 0.0, 0.0)
			var lb_c := gate_b * Basis.from_euler(Vector3(0.0, (PI * 0.5) if (ci_l % 2 == 0) else 0.0, 0.12 * sgn))
			_append_oriented_box_to_st(st_metal, lp_c, Vector3(0.09, 0.16, 0.04), lb_c)

		# --- TWIN ANCIENT STONE BRAZIER TORCH PEDESTALS FLANKING FRONT ENTRANCE STEPS! ---
		var bz_l := Vector3(sgn * 1.56, 0.0, 1.92)
		var bz_w: Vector3 = wp + gate_b * bz_l
		ChunkData.add_collider(bz_w.x, bz_w.z, 0.34)
		_append_oriented_box_to_st(st_stone, gate_b * (bz_l + Vector3(0.0, 0.12, 0.0)), Vector3(0.58, 0.24, 0.58), gate_b)
		_append_oriented_box_to_st(st_stone, gate_b * (bz_l + Vector3(0.0, 0.46, 0.0)), Vector3(0.36, 0.48, 0.36), gate_b)
		_append_oriented_box_to_st(st_stone, gate_b * (bz_l + Vector3(0.0, 0.76, 0.0)), Vector3(0.62, 0.16, 0.62), gate_b)
		# Forged iron fire-bowl collar & decorative legs inside each brazier!
		_append_oriented_box_to_st(st_metal, gate_b * (bz_l + Vector3(0.0, 0.85, 0.0)), Vector3(0.54, 0.12, 0.54), gate_b)
		_append_cyl_to_st(st_metal, gate_b * (bz_l + Vector3(0.0, 0.88, 0.0)), 0.24, 0.18, 0.10, 8)

		# Small fallen carved rubble beside pillar
		_append_oriented_box_to_st(st_stone, gate_b * Vector3(px + sgn * 0.66, 0.16, 0.52), Vector3(0.42, 0.26, 0.36), gate_b * Basis.from_euler(Vector3(0.16, 0.55 * sgn, 0.12)))

		# --- 3D WINDING RAINFOREST VINES SPIRALING UP BOTH PILLARS! ---
		var v_pts: Array[Vector3] = []
		var v_rads: Array[float] = []
		for vi in range(10):
			var vt: float = float(vi) / 9.0
			var va: float = vt * TAU * 1.15 + (0.6 if sgn > 0.0 else 3.4)
			var vr: float = 0.42 - vt * 0.04
			v_pts.append(gate_b * Vector3(px + cos(va) * vr, 0.18 + vt * 3.18, sin(va) * vr))
			v_rads.append(lerpf(0.055, 0.022, vt))
		_append_curved_branch(st_vines, v_pts, v_rads, 5, 1.4)

	# 2 Hanging Vine Tendrils draping down from the Floating Broken Archway Lintels!
	for hv_x in [-0.95, 0.88]:
		var hv_pts: Array[Vector3] = [
			gate_b * Vector3(hv_x, 3.88, 0.22),
			gate_b * Vector3(hv_x + 0.06, 3.42, 0.26),
			gate_b * Vector3(hv_x - 0.04, 2.96, 0.24),
			gate_b * Vector3(hv_x + 0.03, 2.58, 0.22),
		]
		_append_curved_branch(st_vines, hv_pts, [0.032, 0.026, 0.020, 0.012], 5, 1.2)

	st_stone.generate_normals()
	st_stone.generate_tangents()
	var sh_stone := Shader.new()
	sh_stone.code = """
shader_type spatial;
render_mode cull_back;
uniform sampler2D u_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D u_nrm : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D u_moss : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 v_wp;
varying vec3 v_wn;
varying vec3 v_lp;
void vertex() {
	v_lp = VERTEX;
	v_wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	// Real Hand-Painted Carved Ancient Temple Bricks + Full 3D Tangent-Space Normal Map!
	vec3 brick_col = texture(u_tex, UV).rgb;
	vec3 brick_nrm = texture(u_nrm, UV).rgb;
	// Weathered cool-olive ancient rainforest temple patina (keeps 100% of carved reliefs, cracks & mortar moss!)
	vec3 stone_c = brick_col * vec3(0.68, 0.72, 0.70);
	// Lush Studio Ghibli rainforest moss carpeting horizontal ledges, cornice capitals & damp stair bases!
	vec3 moss_t = texture(u_moss, v_wp.xz * 0.45).rgb * vec3(0.72, 0.88, 0.65);
	float top_moss = smoothstep(0.50, 0.86, v_wn.y);
	float base_moss = smoothstep(0.95, 0.05, v_lp.y) * smoothstep(0.35, 0.70, brick_col.g - brick_col.r * 0.4);
	float moss_mask = clamp(top_moss * 0.72 + base_moss * 0.55, 0.0, 0.84);
	vec3 base_c = mix(stone_c, moss_t, moss_mask);
	// Delicate broken VERTICAL arcane violet rune strokes etched inside recessed pillar faces!
	float rune_col = smoothstep(0.90, 0.99, sin(v_wp.x * 11.0 + v_wp.z * 11.0))
	               * smoothstep(0.40, 0.78, sin(v_lp.y * 14.0))
	               * smoothstep(0.85, 1.25, v_lp.y) * smoothstep(3.15, 2.75, v_lp.y) * (1.0 - top_moss);
	float pulse = 0.65 + 0.35 * sin(TIME * 2.6 - v_lp.y * 1.8);
	ALBEDO = base_c;
	NORMAL_MAP = brick_nrm;
	NORMAL_MAP_DEPTH = 1.15;
	EMISSION = vec3(0.66, 0.38, 1.00) * rune_col * 1.10 * pulse;
	ROUGHNESS = 0.88;
}
"""
	var stone_m := ShaderMaterial.new()
	stone_m.shader = sh_stone
	stone_m.set_shader_parameter("u_tex", _load_tex("stone_temple_sandstone.png"))
	stone_m.set_shader_parameter("u_nrm", _load_tex("stone_temple_sandstone_normal.png"))
	stone_m.set_shader_parameter("u_moss", _load_tex("ground_jungle_moss.png"))
	if not _is_mobile_lite_env():
		stone_m.next_pass = RigLoader._get_building_outline_pass(0.010, Color(0.09, 0.08, 0.11, 1.0))
	var stone_mi := MeshInstance3D.new()
	stone_mi.name = "RiftTempleGateRuinsMerged"
	stone_mi.mesh = st_stone.commit()
	stone_mi.material_override = stone_m
	stone_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	holder.add_child(stone_mi)

	# Commit Forged Dark-Iron & Weathered-Bronze Clamps, Brackets, Chains & Brazier Bowls!
	st_metal.generate_normals()
	var metal_m := StandardMaterial3D.new()
	metal_m.albedo_color = Color(0.24, 0.20, 0.16)
	metal_m.metallic = 0.68
	metal_m.roughness = 0.42
	var metal_mi := MeshInstance3D.new()
	metal_mi.name = "RiftGateIronBronzeMerged"
	metal_mi.mesh = st_metal.commit()
	metal_mi.material_override = metal_m
	metal_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(metal_mi)

	# Commit 3D Woody Rainforest Vines spiraling up the ancient temple pillars!
	st_vines.generate_normals()
	var vine_m := StandardMaterial3D.new()
	vine_m.albedo_color = Color(0.14, 0.28, 0.12)
	vine_m.roughness = 0.90
	var vine_mi := MeshInstance3D.new()
	vine_mi.name = "RiftGateVinesMerged"
	vine_mi.mesh = st_vines.commit()
	vine_mi.material_override = vine_m
	vine_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(vine_mi)

	# --- 1E. HAND-PAINTED CASCADING STONE IVY DRAPING PILLAR CAPITALS & FLOATING ARCH (0 MB VRAM!) ---
	if _batch_active:
		var ivy_spots: Array = [
			[Vector3(-1.82, 3.04, 0.34), 0.54],
			[Vector3( 1.84, 3.00, 0.34), 0.52],
			[Vector3(-1.08, 3.66, 0.28), 0.42],
			[Vector3( 0.98, 3.62, 0.28), 0.42],
			[Vector3(-2.08, 0.36, 0.58), 0.48],
			[Vector3( 2.08, 0.34, 0.56), 0.48],
		]
		for iv in ivy_spots:
			var iv_l: Vector3 = iv[0] as Vector3
			var iv_sc: float = float(iv[1])
			var iv_w: Vector3 = wp + gate_b * iv_l
			if not _bush_quad_cache.has(3):
				_bush_quad_cache[3] = _make_quad_uv(1.85, 1.55, Rect2(0.52, 0.52, 0.46, 0.46), true)
			var q_iv: ArrayMesh = _bush_quad_cache[3] as ArrayMesh
			var mat_iv: ShaderMaterial = _get_foliage_card_mat("tropical", 0.06)
			var ib_r := Basis.from_euler(Vector3(deg_to_rad(-14.0), deg_to_rad(45.0), 0.0)).scaled_local(Vector3(iv_sc, iv_sc, 1.0))
			_queue_mm("bush_3", q_iv, mat_iv, Transform3D(ib_r, iv_w), GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)

	# --- 1F. TWIN ANIMATED VIOLET-CYAN SOUL-FLAME BRAZIER TORCHES FLANKING THE STAIRS! ---
	var q_bf := _make_quad_uv(0.68, 0.96, Rect2(0.0, 0.0, 1.0, 1.0), true)
	var sh_bf := Shader.new()
	sh_bf.code = """
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;
void fragment() {
	float x = (UV.x - 0.5) * 2.0;
	float h = 1.0 - UV.y; // 0 = base, 1 = flame tip
	float sway = sin(TIME * 6.2 + h * 5.0) * 0.22 * h + sin(TIME * 11.4 - h * 8.0) * 0.08 * h;
	float width = mix(0.65, 0.06, pow(h, 0.85));
	float dx = abs(x + sway) / max(0.04, width);
	float shape = (1.0 - smoothstep(0.35, 1.05, dx)) * smoothstep(0.0, 0.14, h) * smoothstep(1.0, 0.18, h);
	float flicker = 0.82 + 0.18 * sin(TIME * 9.5 + h * 7.0);
	float core = (1.0 - smoothstep(0.0, 0.52, dx)) * smoothstep(0.82, 0.12, h);
	vec3 col = mix(vec3(0.56, 0.18, 1.00), vec3(0.54, 0.94, 1.00), clamp(core * 1.15, 0.0, 1.0));
	col = mix(col, vec3(1.00, 0.96, 1.00), pow(core, 2.4));
	float a = shape * flicker * 0.92;
	if (a < 0.02) discard;
	ALBEDO = col * 1.45;
	ALPHA = a;
}
"""
	var mat_bf := ShaderMaterial.new(); mat_bf.shader = sh_bf
	for sgn in [-1.0, 1.0]:
		var bf_p: Vector3 = gate_b * Vector3(sgn * 1.56, 0.88, 1.92)
		ChunkData.add_collider(wp.x + bf_p.x, wp.z + bf_p.z, 0.42) # Solid collider for both soul-flame braziers!
		for yaw_f in [45.0, -45.0]:
			var bf_mi := MeshInstance3D.new()
			bf_mi.name = "RiftBrazierSoulFlame"
			bf_mi.mesh = q_bf
			bf_mi.position = bf_p
			bf_mi.rotation_degrees = Vector3(-8.0, yaw_f, 0.0)
			bf_mi.material_override = mat_bf
			bf_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			holder.add_child(bf_mi)

	# --- 1G. GLOWING VIOLET-CYAN FAIRY MUSHROOMS SPROUTING FROM CRACKED TEMPLE STEPS & PILLAR ROOTS! ---
	var st_mstem := SurfaceTool.new(); st_mstem.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_mcap := SurfaceTool.new(); st_mcap.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mush_clusters: Array = [
		Vector3(-1.38, 0.10, 2.28),
		Vector3( 1.36, 0.10, 2.24),
		Vector3(-2.34, 0.10, 0.42),
		Vector3( 2.34, 0.10, 0.48),
	]
	for mc in mush_clusters:
		for mi_c in range(3):
			var ma: float = float(mi_c) * 2.1 + mc.x
			var mr: float = 0.08 + float(mi_c) * 0.055
			var mh: float = 0.14 + float((mi_c + 1) % 3) * 0.06
			var mp: Vector3 = gate_b * (mc + Vector3(cos(ma) * mr, 0.0, sin(ma) * mr))
			_append_cyl_to_st(st_mstem, mp + Vector3(0.0, mh * 0.5, 0.0), 0.022, 0.032, mh, 6)
			_append_ellipsoid_to_st(st_mcap, mp + Vector3(0.0, mh, 0.0), 0.075 + float(mi_c % 2) * 0.028, 0.052, 0.075 + float(mi_c % 2) * 0.028, 7, 4)
	st_mstem.generate_normals()
	var mstem_m := StandardMaterial3D.new(); mstem_m.albedo_color = Color(0.76, 0.72, 0.84); mstem_m.roughness = 0.8
	var mstem_mi := MeshInstance3D.new(); mstem_mi.name = "RiftMushStems"; mstem_mi.mesh = st_mstem.commit()
	mstem_mi.material_override = mstem_m; mstem_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(mstem_mi)
	st_mcap.generate_normals()
	var mcap_m := StandardMaterial3D.new()
	mcap_m.albedo_color = Color(0.42, 0.28, 0.88)
	mcap_m.emission_enabled = true
	mcap_m.emission = Color(0.42, 0.70, 0.98)
	mcap_m.emission_energy_multiplier = 0.85
	var mcap_mi := MeshInstance3D.new(); mcap_mi.name = "RiftGlowMushrooms"; mcap_mi.mesh = st_mcap.commit()
	mcap_mi.material_override = mcap_m; mcap_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(mcap_mi)

	# --- 1B. 3 SHATTERED FLOATING ARCHWAY LINTEL / KEYSTONE BLOCKS LEVITATING ABOVE THE BROKEN GATE! ---
	var st_arch := SurfaceTool.new(); st_arch.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_oriented_box_to_st(st_arch, Vector3(0.0, 0.0, 0.0), Vector3(0.86, 0.44, 0.62), Basis.IDENTITY, 0.58)
	_append_oriented_box_to_st(st_arch, Vector3(0.0, 0.24, 0.0), Vector3(0.56, 0.16, 0.48), Basis.IDENTITY, 0.58)
	st_arch.generate_normals()
	st_arch.generate_tangents()
	var arch_mesh: ArrayMesh = st_arch.commit()
	var sh_arch := Shader.new()
	sh_arch.code = """
shader_type spatial;
render_mode cull_back;
uniform sampler2D u_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D u_nrm : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D u_moss : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 v_wp;
varying vec3 v_wn;
void vertex() {
	vec3 loc = MODEL_MATRIX[3].xyz;
	float sd = fract(sin(dot(loc.xz, vec2(17.3, 63.1))) * 43758.5453);
	VERTEX.y += sin(TIME * 1.65 + sd * 6.28318) * 0.11;
	v_wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec3 brick_col = texture(u_tex, UV).rgb * vec3(0.70, 0.74, 0.72);
	vec3 moss_t = texture(u_moss, v_wp.xz * 0.45).rgb * vec3(0.72, 0.88, 0.65);
	float top_moss = smoothstep(0.50, 0.86, v_wn.y);
	ALBEDO = mix(brick_col, moss_t, top_moss * 0.74);
	NORMAL_MAP = texture(u_nrm, UV).rgb;
	NORMAL_MAP_DEPTH = 1.15;
	float under = smoothstep(-0.2, -0.85, v_wn.y);
	EMISSION = vec3(0.64, 0.30, 1.00) * under * 0.60;
	ROUGHNESS = 0.88;
}
"""
	var mat_arch := ShaderMaterial.new()
	mat_arch.shader = sh_arch
	mat_arch.set_shader_parameter("u_tex", _load_tex("stone_temple_sandstone.png"))
	mat_arch.set_shader_parameter("u_nrm", _load_tex("stone_temple_sandstone_normal.png"))
	mat_arch.set_shader_parameter("u_moss", _load_tex("ground_jungle_moss.png"))
	# Synchronized bobbing ink outline shader -> moves in 100% lockstep with floating arch blocks (ZERO black ghost!)
	if not _is_mobile_lite_env():
		var sh_arch_out := Shader.new()
		sh_arch_out.code = """
shader_type spatial;
render_mode cull_front, unshaded, shadows_disabled;
void vertex() {
	vec3 loc = MODEL_MATRIX[3].xyz;
	float sd = fract(sin(dot(loc.xz, vec2(17.3, 63.1))) * 43758.5453);
	VERTEX.y += sin(TIME * 1.65 + sd * 6.28318) * 0.11;
	VERTEX += NORMAL * 0.011;
}
void fragment() {
	ALBEDO = vec3(0.09, 0.08, 0.11);
}
"""
		var mat_arch_out := ShaderMaterial.new()
		mat_arch_out.shader = sh_arch_out
		mat_arch.next_pass = mat_arch_out
	var mm_arch := MultiMesh.new()
	mm_arch.transform_format = MultiMesh.TRANSFORM_3D
	mm_arch.mesh = arch_mesh
	mm_arch.instance_count = 3
	var arch_defs: Array = [
		[Vector3(-1.14, 4.10, 0.0), Vector3(0.08, 0.04, 0.34), 0.92],
		[Vector3( 0.00, 4.54, 0.0), Vector3(-0.06, 0.02, -0.05), 1.08], # Floating Broken Keystone!
		[Vector3( 1.16, 4.06, 0.0), Vector3(0.06, -0.05, -0.36), 0.90],
	]
	for ai in range(3):
		var ap_l: Vector3 = arch_defs[ai][0] as Vector3
		var ae_l: Vector3 = arch_defs[ai][1] as Vector3
		var asc: float = float(arch_defs[ai][2])
		var ab := (gate_b * Basis.from_euler(ae_l)).scaled_local(Vector3(asc, asc, asc))
		mm_arch.set_instance_transform(ai, Transform3D(ab, gate_b * ap_l))
	var mmi_arch := MultiMeshInstance3D.new()
	mmi_arch.name = "RiftFloatingArchBlocksMM"
	mmi_arch.multimesh = mm_arch
	mmi_arch.material_override = mat_arch
	mmi_arch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(mmi_arch)

	# --- 1C. NATURAL ORGANIC MOSSY RAINFOREST BOULDERS HUGGING THE TEMPLE RUINS (uses real mossy jungle rocks!) ---
	var moss_rock_m := _get_moss_rock_mat()
	var ruin_rocks: Array = [
		["org_rock_1", 41.9, Vector3(0.84, 0.56, 0.76), gate_b * Vector3(-2.45, 0.08, -0.68), 0.92, 22.0],
		["org_rock_2", 73.1, Vector3(0.68, 0.44, 0.62), gate_b * Vector3( 2.48, 0.06, -0.62), 0.96, 118.0],
		["org_rock_2", 73.1, Vector3(0.68, 0.44, 0.62), gate_b * Vector3(-1.45, 0.04, -1.65), 0.84, 65.0],
		["org_rock_1", 41.9, Vector3(0.84, 0.56, 0.76), gate_b * Vector3( 1.50, 0.05, -1.60), 0.78, 195.0],
	]
	for rr in ruin_rocks:
		var rsz: Vector3 = rr[2] as Vector3
		var rm: Mesh = _get_cached_organic_rock(str(rr[0]), float(rr[1]), rsz.x, rsz.y, rsz.z)
		var rsc: float = float(rr[4])
		var rb := Basis(Vector3.UP, deg_to_rad(float(rr[5]))).scaled_local(Vector3(rsc, rsc, rsc))
		if _batch_active:
			_queue_mm(str(rr[0]), rm, moss_rock_m, Transform3D(rb, wp + (rr[3] as Vector3)), GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)

	# --- 1D. DUAL COUNTER-ROTATING FORGED IRON-BRONZE & GLOWING ARCANE ASTROLABE RINGS! ---
	var st_ring := SurfaceTool.new(); st_ring.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n_seg: int = 24
	var r_mid: float = 1.72
	for si in range(n_seg):
		var a0: float = (float(si) / float(n_seg)) * TAU
		var a1: float = (float(si + 1) / float(n_seg)) * TAU
		var am: float = (a0 + a1) * 0.5
		var seg_len: float = r_mid * (a1 - a0) * 1.06
		var seg_p := Vector3(cos(am) * r_mid, sin(am) * r_mid, 0.0)
		var seg_b := Basis(Vector3.BACK, am)
		_append_oriented_box_to_st(st_ring, seg_p, Vector3(0.14, seg_len, 0.12), seg_b)
		if si % 3 == 0:
			var tooth_p := Vector3(cos(am) * (r_mid + 0.14), sin(am) * (r_mid + 0.14), 0.0)
			_append_oriented_box_to_st(st_ring, tooth_p, Vector3(0.18, 0.14, 0.15), seg_b)
	st_ring.generate_normals()
	var sh_ring := Shader.new()
	sh_ring.code = """
shader_type spatial;
render_mode cull_back;
varying vec3 v_lp;
void vertex() {
	float ang = TIME * 0.30;
	float cs = cos(ang); float sn = sin(ang);
	vec3 p = VERTEX;
	VERTEX = vec3(p.x * cs - p.y * sn, p.x * sn + p.y * cs, p.z);
	v_lp = p;
}
void fragment() {
	float a = atan(v_lp.y, v_lp.x);
	float rune_inlay = smoothstep(0.68, 0.92, sin(a * 16.0)) * smoothstep(1.64, 1.76, length(v_lp.xy));
	float pulse = 0.70 + 0.30 * sin(TIME * 3.0 + a * 4.0);
	ALBEDO = mix(vec3(0.14, 0.13, 0.16), vec3(0.50, 0.38, 0.22), 0.38);
	METALLIC = 0.72;
	ROUGHNESS = 0.36;
	EMISSION = vec3(0.76, 0.36, 1.00) * rune_inlay * 1.40 * pulse;
}
"""
	var mat_ring := ShaderMaterial.new(); mat_ring.shader = sh_ring
	var ring_mi := MeshInstance3D.new()
	ring_mi.name = "RiftRunicIronRing"
	ring_mi.mesh = st_ring.commit()
	ring_mi.position = gate_b * Vector3(0.0, 2.38, -0.18)
	ring_mi.rotation_degrees = Vector3(-14.0, 45.0, 0.0)
	ring_mi.material_override = mat_ring
	ring_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(ring_mi)

	# Inner Counter-Rotating Luminous Silver-Violet Arcane Glyph Ring!
	var q_iring := _make_quad_uv(3.15, 3.15, Rect2(0.0, 0.0, 1.0, 1.0), false)
	var sh_iring := Shader.new()
	sh_iring.code = """
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0 || r < 0.62) discard;
	float a = atan(p.y, p.x) - TIME * 0.58; // Counter-clockwise against outer forged iron ring!
	float bd_r = (r - 0.85) * 24.0;
	float bo1 = (r - 0.91) * 46.0;
	float bo2 = (r - 0.79) * 46.0;
	float bt_r = (r - 0.85) * 16.0;
	float band = exp(-(bd_r * bd_r));
	float border = exp(-(bo1 * bo1)) + exp(-(bo2 * bo2));
	float glyphs = smoothstep(0.25, 0.82, sin(a * 24.0) * sin(a * 6.0 + r * 28.0));
	float ticks = pow(max(0.0, sin(a * 12.0)), 8.0) * exp(-(bt_r * bt_r));
	float pulse = 0.78 + 0.22 * sin(TIME * 3.4);
	float alpha = clamp((band * glyphs * 0.85 + border * 0.55 + ticks * 0.75) * pulse, 0.0, 0.88);
	if (alpha < 0.02) discard;
	ALBEDO = mix(vec3(0.68, 0.36, 1.00), vec3(0.76, 0.94, 1.00), ticks * 0.65) * 1.25;
	ALPHA = alpha;
}
"""
	var mat_iring := ShaderMaterial.new(); mat_iring.shader = sh_iring
	var iring_mi := MeshInstance3D.new()
	iring_mi.name = "RiftInnerArcaneRing"
	iring_mi.mesh = q_iring
	iring_mi.position = gate_b * Vector3(0.0, 2.38, -0.06)
	iring_mi.rotation_degrees = Vector3(-14.0, 45.0, 0.0)
	iring_mi.material_override = mat_iring
	iring_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(iring_mi)

	# --- 2. CRISP GLOWING ROTATING ARCANE RUNIC GROUND SEAL (resting cleanly on upper temple dais!) ---
	var pm_seal := PlaneMesh.new()
	pm_seal.size = Vector2(6.8, 6.8)
	var sh_seal := Shader.new()
	sh_seal.code = """
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) discard;
	float a = atan(p.y, p.x);
	float pulse = 0.84 + 0.16 * sin(TIME * 2.8);
	// Crisp razor-sharp concentric arcane rings + rotating rune glyphs + floor cracks
	float ro_d = (r - 0.78) * 28.0;
	float rm_d = (r - 0.52) * 24.0;
	float ri_d = (r - 0.26) * 22.0;
	float rw_d = (r - fract(TIME * 0.34)) * 16.0;
	float ring_out = exp(-(ro_d * ro_d)) * (0.55 + 0.45 * sin(a * 16.0 + TIME * 1.4));
	float ring_mid = exp(-(rm_d * rm_d)) * (0.45 + 0.55 * sin(a * 10.0 - TIME * 2.1));
	float ring_in  = exp(-(ri_d * ri_d));
	float cracks = pow(max(0.0, sin(a * 6.0 + sin(r * 11.0) * 0.55)), 12.0) * smoothstep(0.92, 0.18, r) * 0.52;
	float wave = exp(-(rw_d * rw_d)) * (1.0 - r) * 0.48;
	float core_glow = exp(-r * r * 7.5) * 0.22;
	float intensity = (ring_out * 0.68 + ring_mid * 0.60 + ring_in * 0.62 + cracks * 0.85 + wave * 0.82 + core_glow) * pulse;
	float edge_fade = 1.0 - smoothstep(0.84, 1.0, r);
	vec3 col = mix(vec3(0.46, 0.14, 0.94), vec3(0.86, 0.56, 1.00), clamp(ring_in * 0.55 + ring_out * 0.40, 0.0, 1.0));
	ALBEDO = col * 0.74;
	ALPHA = clamp(intensity * edge_fade, 0.0, 0.56);
}
"""
	var mat_seal := ShaderMaterial.new(); mat_seal.shader = sh_seal
	var seal_mi := MeshInstance3D.new()
	seal_mi.name = "RiftGroundSeal"
	seal_mi.mesh = pm_seal
	# Flush on courtyard floor (+0.05m) so outer 6.8m magic circle NEVER floats 36cm in mid-air!
	seal_mi.position = Vector3(0.0, 0.05, 0.0)
	mat_seal.render_priority = 4
	seal_mi.material_override = mat_seal
	seal_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(seal_mi)

	# --- 3. 6 ORBITING 3D FLOATING OBSIDIAN-CRYSTAL SHARDS ---
	var st_sh := SurfaceTool.new(); st_sh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var s_top := Vector3(0.0, 0.36, 0.0)
	var s_bot := Vector3(0.0, -0.28, 0.0)
	var s_ring: Array[Vector3] = []
	for k in range(5):
		var ka: float = (float(k) / 5.0) * TAU
		var rr: float = 0.15 if (k % 2 == 0) else 0.12
		s_ring.append(Vector3(cos(ka) * rr, 0.03, sin(ka) * rr))
	for k in range(5):
		var p0: Vector3 = s_ring[k]
		var p1: Vector3 = s_ring[(k + 1) % 5]
		# True Godot CW outward-facing winding (fixes inside-out culled obsidian shards!)
		st_sh.set_uv(Vector2(0.5, 1.0)); st_sh.add_vertex(s_top)
		st_sh.set_uv(Vector2(0.0, 0.5)); st_sh.add_vertex(p0)
		st_sh.set_uv(Vector2(1.0, 0.5)); st_sh.add_vertex(p1)
		st_sh.set_uv(Vector2(0.5, 0.0)); st_sh.add_vertex(s_bot)
		st_sh.set_uv(Vector2(1.0, 0.5)); st_sh.add_vertex(p1)
		st_sh.set_uv(Vector2(0.0, 0.5)); st_sh.add_vertex(p0)
	st_sh.generate_normals()
	var shard_mesh: ArrayMesh = st_sh.commit()

	var sh_shard := Shader.new()
	sh_shard.code = """
shader_type spatial;
render_mode cull_back;
varying float v_sd;
varying float v_h;
void vertex() {
	vec3 loc = MODEL_MATRIX[3].xyz;
	float sd = fract(sin(dot(loc.xz, vec2(37.1, 71.3))) * 43758.5453);
	v_sd = sd;
	float ang = TIME * (0.65 + sd * 0.25) + sd * 6.28318;
	float spin = TIME * (1.8 + sd * 1.2);
	float cs = cos(spin); float sn = sin(spin);
	vec3 p = vec3(VERTEX.x * cs - VERTEX.z * sn, VERTEX.y, VERTEX.x * sn + VERTEX.z * cs);
	float rad = 1.50 + sd * 0.65;
	vec3 orb = vec3(cos(ang) * rad, sin(TIME * 1.9 + sd * 6.28) * 0.24, sin(ang) * rad);
	VERTEX = p + orb;
	v_h = UV.y;
}
void fragment() {
	float pulse = 0.65 + 0.35 * sin(TIME * 3.2 + v_sd * 6.28);
	float vein = smoothstep(0.32, 0.70, abs(v_h - 0.5) * 2.0);
	ALBEDO = mix(vec3(0.14, 0.10, 0.24), vec3(0.76, 0.38, 1.00), vein * 0.55);
	EMISSION = vec3(0.72, 0.28, 1.00) * (0.55 + vein * 1.15) * pulse;
	ROUGHNESS = 0.28;
}
"""
	var mat_shard := ShaderMaterial.new(); mat_shard.shader = sh_shard
	var mm_sh := MultiMesh.new()
	mm_sh.transform_format = MultiMesh.TRANSFORM_3D
	mm_sh.mesh = shard_mesh
	mm_sh.instance_count = 6
	for i in range(6):
		var sy: float = 0.95 + float(i) * 0.36
		var s_sc: float = 0.85 + float(i % 3) * 0.22
		mm_sh.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3(s_sc, s_sc, s_sc)), Vector3(float(i) * 0.03, sy, -float(i) * 0.03)))
	var mmi_sh := MultiMeshInstance3D.new()
	mmi_sh.name = "RiftFloatingShardsMM"
	mmi_sh.multimesh = mm_sh
	mmi_sh.custom_aabb = AABB(Vector3(-3.0, 0.0, -3.0), Vector3(6.0, 4.2, 6.0))
	mmi_sh.material_override = mat_shard
	mmi_sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(mmi_sh)

	# --- 4. TORN COSMIC SPACE-TIME DIMENSIONAL RIFT CORE (Deep Starry Void Abyss + Blazing Violet Lightning Rim!) ---
	var q_rift := _make_quad_uv(3.2, 4.7, Rect2(0.0, 0.0, 1.0, 1.0), false)
	var sh_rift := Shader.new()
	sh_rift.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

float r_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
float r_noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(r_hash(i), r_hash(i + vec2(1.0, 0.0)), u.x),
	           mix(r_hash(i + vec2(0.0, 1.0)), r_hash(i + vec2(1.0, 1.0)), u.x), u.y);
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0; // x in [-1,1], y in [-1,1]
	// Living vertical jagged space-time tear displacement!
	float zig = (r_noise(vec2(p.y * 5.2, TIME * 1.8)) - 0.5) * 0.22
	          + (r_noise(vec2(p.y * 13.0, -TIME * 3.2)) - 0.5) * 0.07;
	float dx = abs(p.x + zig);
	// Tapered diamond-slit tear envelope (widest at heart, razor-sharp jagged points top & bottom!)
	float env = pow(max(0.0, 1.0 - p.y * p.y), 1.32);
	float slit_w = 0.36 * env + 0.028 * env * sin(TIME * 4.5 + p.y * 8.0);
	float edge_d = dx - slit_w;

	// 1. DEEP CHILLING COSMIC VOID INTERIOR (dark obsidian-indigo abyss + swirling galaxy nebula + twinkling stars!)
	float in_void = 1.0 - smoothstep(-0.045, 0.015, edge_d);
	float swirl_a = atan(p.y * 0.72, (p.x + zig) * 1.85) + length(p) * 5.6 - TIME * 2.2;
	float neb1 = r_noise(vec2(cos(swirl_a) * 2.4 + TIME * 0.45, sin(swirl_a) * 2.4 - TIME * 0.35));
	float neb2 = r_noise(p * 4.5 + vec2(TIME * 0.3, -TIME * 0.6));
	float stars = pow(r_noise(p * 24.0 + vec2(0.0, -TIME * 0.9)), 11.0) * 3.4;
	vec3 void_col = mix(vec3(0.02, 0.005, 0.06), vec3(0.26, 0.05, 0.52), neb1 * neb2 * 1.15)
	              + vec3(0.95, 0.85, 1.00) * stars;

	// 2. BLAZING JAGGED EVENT-HORIZON RIM (strictly along tear edge & outside — NEVER washes out the dark abyss!)
	float out_mask = 1.0 - in_void * 0.94;
	float crackle = 0.68 + 0.32 * r_noise(vec2(p.y * 16.0 - TIME * 5.5, p.x * 12.0));
	float ed22 = edge_d * 22.0;
	float rim_hot = exp(-(ed22 * ed22)) * env * crackle;
	float rim_wide = exp(-abs(edge_d) * 6.8) * env * out_mask * 0.82;
	float hx_d = dx * 2.4;
	float hy_d = p.y * 1.25;
	float halo = exp(-(hx_d * hx_d) - (hy_d * hy_d)) * out_mask * 0.42;

	vec3 col = void_col * in_void;
	col += vec3(0.58, 0.18, 1.00) * (rim_wide * 1.25 + halo);
	col += vec3(0.96, 0.48, 1.00) * rim_hot * 1.45;
	col += vec3(1.00, 0.96, 1.00) * pow(rim_hot, 2.5) * 1.20;

	float alpha = clamp(in_void * 0.97 + rim_hot * 0.95 + rim_wide * 0.72 + halo * 0.45, 0.0, 1.0);
	alpha *= smoothstep(1.0, 0.84, abs(p.y)) * smoothstep(1.0, 0.80, abs(p.x));
	if (alpha < 0.015) discard;
	ALBEDO = col;
	ALPHA = alpha;
}
"""
	var mat_rift := ShaderMaterial.new(); mat_rift.shader = sh_rift
	var rift_mi := MeshInstance3D.new()
	rift_mi.name = "RiftCoreTear"
	rift_mi.mesh = q_rift
	rift_mi.position = Vector3(0.0, 2.48, 0.0)
	rift_mi.rotation_degrees = Vector3(-14.0, 45.0, 0.0)
	rift_mi.material_override = mat_rift
	rift_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(rift_mi)

	# --- 5. SKY-PIERCING VERTICAL HEAVENLY LIGHT PILLAR (True 3D Volumetric Fresnel Sky Shaft from Heaven -> Clearing!) ---
	var sh_pillar := Shader.new()
	sh_pillar.code = """
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;
uniform float u_rain_boost = 0.0;
void fragment() {
	// Soft volumetric cylinder Fresnel falloff -> silky glowing beam from ANY angle, ZERO hard cylinder edges!
	float ndv = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float fres = pow(ndv, 1.55);
	float core_f = pow(ndv, 4.2);
	// CylinderMesh UV.y = 0 at TOP (sky), 1 at BOTTOM (ground)!
	float h_from_ground = 1.0 - UV.y;
	float g_fade = smoothstep(0.0, 0.06, h_from_ground);
	float sky_fade = smoothstep(1.0, 0.48, h_from_ground);
	float ground_bloom = exp(-h_from_ground * 5.2) * 0.24;
	// Descending shimmering heavenly light curtains!
	float curtain = 0.72 + 0.28 * sin(UV.x * 37.699 + TIME * 0.85) * sin(h_from_ground * 12.0 + TIME * 2.2);
	float pulse = 0.90 + 0.10 * sin(TIME * 2.3);
	float boost = 1.0 + u_rain_boost * 0.32;
	vec3 col = mix(vec3(0.58, 0.30, 1.00), vec3(0.90, 0.84, 1.00), clamp(core_f * 0.75 + ground_bloom * 0.35, 0.0, 1.0));
	float a = (fres * 0.22 + core_f * 0.19 + ground_bloom * fres * 0.22) * g_fade * (0.44 + 0.56 * sky_fade) * curtain * pulse * boost;
	if (a < 0.003) discard;
	ALBEDO = col * 1.02;
	ALPHA = clamp(a, 0.0, 0.52);
}
"""
	var mat_pillar := ShaderMaterial.new(); mat_pillar.shader = sh_pillar

	# Outer Wide Radiant Sky Shaft (pierces straight down from the heavens through the dark jungle canopy!)
	var cm_out := CylinderMesh.new()
	cm_out.top_radius = 1.85; cm_out.bottom_radius = 2.45; cm_out.height = 24.0
	cm_out.radial_segments = 16; cm_out.rings = 1; cm_out.cap_top = false; cm_out.cap_bottom = false
	var pillar_mi := MeshInstance3D.new()
	pillar_mi.name = "RiftSkyLightPillar"
	pillar_mi.mesh = cm_out
	pillar_mi.position = Vector3(0.0, 12.0, 0.0)
	pillar_mi.material_override = mat_pillar
	pillar_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(pillar_mi)

	# Inner Bright Silver-Lavender Heaven Core Beam
	var cm_in := CylinderMesh.new()
	cm_in.top_radius = 0.52; cm_in.bottom_radius = 0.86; cm_in.height = 24.0
	cm_in.radial_segments = 12; cm_in.rings = 1; cm_in.cap_top = false; cm_in.cap_bottom = false
	var pillar_mi2 := MeshInstance3D.new()
	pillar_mi2.name = "RiftSkyLightPillarCore"
	pillar_mi2.mesh = cm_in
	pillar_mi2.position = Vector3(0.0, 12.0, 0.0)
	pillar_mi2.material_override = mat_pillar
	pillar_mi2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(pillar_mi2)

	# Real 3D Lights bathing the Dark Jungle clearing, fallen logs & surrounding giant banyans in radiant cosmic light!
	var rift_light := OmniLight3D.new()
	rift_light.name = "RiftCoreLight"
	rift_light.position = Vector3(0.0, 2.5, 0.0)
	rift_light.light_color = Color(0.74, 0.48, 1.00)
	rift_light.light_energy = 2.0
	rift_light.omni_range = 14.0
	rift_light.shadow_enabled = false
	holder.add_child(rift_light)

	var sky_light := OmniLight3D.new()
	sky_light.name = "RiftSkyBounceLight"
	sky_light.position = Vector3(0.0, 6.2, 0.0)
	sky_light.light_color = Color(0.84, 0.76, 1.00)
	sky_light.light_energy = 1.65
	sky_light.omni_range = 16.0
	sky_light.shadow_enabled = false
	holder.add_child(sky_light)

	# --- 6. 32 SPIRALING RISING RIFT ENERGY SPARKS SHOOTING UP THE SKY PILLAR ---
	var q_sp := _make_quad_uv(0.20, 0.34, Rect2(0.0, 0.0, 1.0, 1.0), false)
	var sh_sp := Shader.new()
	sh_sp.code = """
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;
varying float v_life;
varying vec3 v_col;
void vertex() {
	vec3 orig = MODEL_MATRIX[3].xyz;
	float sd = fract(sin(dot(orig.xz, vec2(43.1, 89.7))) * 43758.5453);
	float sd2 = fract(sin(dot(orig.xz, vec2(19.3, 61.7))) * 43758.5453);
	float life = fract(TIME * (0.20 + sd2 * 0.16) + sd);
	float ang = life * 6.28318 * (1.8 + sd) + sd * 6.28318;
	float rad = mix(1.45, 0.35 + sd2 * 0.55, life);
	vec3 drift = vec3(cos(ang) * rad, life * 10.5, sin(ang) * rad);
	float sc = mix(1.15, 0.45, life);
	VERTEX = VERTEX * sc + drift;
	v_life = life;
	v_col = COLOR.rgb;
}
void fragment() {
	vec2 d = UV * 2.0 - 1.0;
	float r = length(d);
	if (r > 1.0) discard;
	float glow = exp(-r * r * 5.0);
	float fade = smoothstep(0.0, 0.10, v_life) * smoothstep(1.0, 0.55, v_life);
	ALBEDO = v_col * 1.75;
	ALPHA = glow * fade;
}
"""
	var mat_sp := ShaderMaterial.new(); mat_sp.shader = sh_sp
	mat_sp.render_priority = 6 # Spray droplets ABOVE BoilingFoam(5)!
	var mm_sp := MultiMesh.new()
	mm_sp.transform_format = MultiMesh.TRANSFORM_3D
	mm_sp.use_colors = true
	mm_sp.mesh = q_sp
	mm_sp.instance_count = 32
	var sp_rot := Basis.from_euler(Vector3(deg_to_rad(-22.0), deg_to_rad(45.0), 0.0))
	for i in range(32):
		var sx: float = rng.randf_range(-0.35, 0.35)
		var sz: float = rng.randf_range(-0.35, 0.35)
		mm_sp.set_instance_transform(i, Transform3D(sp_rot, Vector3(sx, 0.30, sz)))
		var sc_col: Color = Color(0.98, 0.72, 1.00) if (i % 3 == 0) else (Color(0.68, 0.36, 1.00) if (i % 3 == 1) else Color(0.86, 0.92, 1.00))
		mm_sp.set_instance_color(i, sc_col)
	var mmi_sp := MultiMeshInstance3D.new()
	mmi_sp.name = "RiftRisingSparksMM"
	mmi_sp.multimesh = mm_sp
	mmi_sp.custom_aabb = AABB(Vector3(-3.0, 0.0, -3.0), Vector3(6.0, 13.5, 6.0))
	mmi_sp.material_override = mat_sp
	mmi_sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(mmi_sp)

	return {
		"root": holder,
		"light": rift_light,
		"sky_light": sky_light,
		"pillar_mat": mat_pillar,
	}


static func build_sittable_forest_log(parent: Node3D, pos_xz: Vector2, yaw_deg: float = 20.0, sc: float = 1.0, look_at_xz: Vector2 = Vector2.ZERO) -> Dictionary:
	## Handcrafted 3D Mossy Fallen Rainforest Log Bench (replaces flat 2.5D hollow logs — players can sit & chill with [E]!):
	##   - Slightly curved 3D trunk with mossy ancient bark + warm heartwood end-grain caps + broken side branch stub + tiny 3D mushrooms!
	##   - 3-point solid capsule colliders along full length -> ZERO walk-through!
	##   - Returns exact sit metadata (seat_pos, seat_y_off, stand_pos, face_yaw) for effortless [E] chilling!
	var wy: float = ChunkData.sample_terrain_y(pos_xz.x, pos_xz.y)
	var wp := Vector3(pos_xz.x, wy, pos_xz.y)
	var holder := Node3D.new()
	holder.name = "SittableForestLog3D"
	holder.position = wp
	holder.rotation_degrees.y = yaw_deg
	parent.add_child(holder)

	var yr: float = deg_to_rad(yaw_deg)
	var log_ax := Vector2(cos(yr), -sin(yr)) # World XZ direction of local +X!
	for lo in [-0.82, 0.0, 0.82]:
		ChunkData.add_collider(pos_xz.x + log_ax.x * lo * sc, pos_xz.y + log_ax.y * lo * sc, 0.38 * sc)
	if _batch_active:
		_queue_shadow(wp, 2.55 * sc)

	# 1. Organic 3D Slightly Curved Mossy Log Body + Short Broken Side Branch Stub (center seat left smooth & comfy!)
	var st_log := SurfaceTool.new(); st_log.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts: Array[Vector3] = [
		Vector3(-1.22 * sc, 0.25 * sc, -0.05 * sc),
		Vector3(-0.60 * sc, 0.27 * sc,  0.02 * sc),
		Vector3( 0.00 * sc, 0.26 * sc,  0.03 * sc),
		Vector3( 0.62 * sc, 0.25 * sc,  0.00 * sc),
		Vector3( 1.22 * sc, 0.24 * sc, -0.06 * sc),
	]
	_append_curved_branch(st_log, pts, [0.34 * sc, 0.29 * sc, 0.27 * sc, 0.26 * sc, 0.23 * sc], 10, 0.85)
	# Short rustic broken branch stub near right end (away from hero's seat!)
	var stub_pts: Array[Vector3] = [
		Vector3(0.84 * sc, 0.26 * sc, -0.04 * sc),
		Vector3(1.06 * sc, 0.44 * sc, -0.22 * sc),
		Vector3(1.18 * sc, 0.56 * sc, -0.30 * sc),
	]
	_append_curved_branch(st_log, stub_pts, [0.13 * sc, 0.09 * sc, 0.05 * sc], 6, 1.0)
	st_log.generate_normals()
	var log_mi := MeshInstance3D.new()
	log_mi.name = "ForestLogBarkMesh"
	log_mi.mesh = st_log.commit()
	log_mi.material_override = _get_bark_style_mat(3) # Deep mossy ancient rainforest bark + ink outline!
	log_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	holder.add_child(log_mi)

	# 2. Warm Heartwood Cut/Broken End Caps (so the log looks solid hardwood inside, never hollow!)
	var st_cap := SurfaceTool.new(); st_cap.begin(Mesh.PRIMITIVE_TRIANGLES)
	var b_end := Basis(Vector3.FORWARD, PI * 0.5)
	_append_cyl_to_st(st_cap, Vector3(-1.21 * sc, 0.25 * sc, -0.05 * sc), 0.31 * sc, 0.31 * sc, 0.04 * sc, 10, b_end)
	_append_cyl_to_st(st_cap, Vector3( 1.21 * sc, 0.24 * sc, -0.06 * sc), 0.21 * sc, 0.21 * sc, 0.04 * sc, 10, b_end)
	st_cap.generate_normals()
	var cap_m := StandardMaterial3D.new()
	cap_m.albedo_color = Color(0.58, 0.42, 0.24)
	cap_m.roughness = 0.88
	var cap_mi := MeshInstance3D.new()
	cap_mi.name = "ForestLogEndGrain"
	cap_mi.mesh = st_cap.commit()
	cap_mi.material_override = cap_m
	cap_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(cap_mi)

	# 3. Cute Tiny Forest Bracket Mushrooms tucked on the far-left mossy end (zero interference with sitting!)
	var st_mu := SurfaceTool.new(); st_mu.begin(Mesh.PRIMITIVE_TRIANGLES)
	for mf in [
		[Vector3(-0.88 * sc, 0.34 * sc, 0.22 * sc), 0.095 * sc],
		[Vector3(-0.74 * sc, 0.28 * sc, 0.26 * sc), 0.072 * sc],
		[Vector3(-0.96 * sc, 0.22 * sc, 0.25 * sc), 0.062 * sc],
	]:
		var mp: Vector3 = mf[0] as Vector3
		var mr: float = float(mf[1])
		_append_ellipsoid_to_st(st_mu, mp, mr, mr * 0.36, mr * 0.85, 7, 4)
	st_mu.generate_normals()
	var mu_m := StandardMaterial3D.new()
	mu_m.albedo_color = Color(0.76, 0.58, 0.30)
	mu_m.roughness = 0.78
	var mu_mi := MeshInstance3D.new()
	mu_mi.name = "ForestLogShelfMushrooms"
	mu_mi.mesh = st_mu.commit()
	mu_mi.material_override = mu_m
	mu_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(mu_mi)

	# Compute scenic facing & safe dismount position perpendicular to the log!
	var face_v: Vector2 = (look_at_xz - pos_xz) if (look_at_xz != Vector2.ZERO) else Vector2(-log_ax.y, log_ax.x)
	if face_v.length_squared() < 0.01:
		face_v = Vector2(0.0, 1.0)
	var face_dir: Vector2 = face_v.normalized()
	var perp_a := Vector2(-log_ax.y, log_ax.x)
	var front_n: Vector2 = perp_a if (perp_a.dot(face_dir) >= 0.0) else -perp_a
	return {
		"pos": pos_xz,
		"stand_pos": pos_xz + front_n * (1.24 * sc),
		"face_yaw": face_dir.angle(),
		"seat_y_off": 0.42 * sc,
		"prompt": "[E] นั่งพักบนขอนไม้",
		"sitting_prompt": "กำลังนั่งพักบนขอนไม้ · กด [E] หรือเดินเพื่อลุก",
	}


static func build_roadblock_barricade(parent: Node3D, pos_xz: Vector2, yaw_deg: float = 0.0) -> Node3D:
	## Handcrafted Explorer Wooden Roadblock Barricade + Hanging Warm Warning Lantern (marks future Part-2 road exits cleanly — ZERO mysterious invisible walls!)
	var wy: float = ChunkData.sample_terrain_y(pos_xz.x, pos_xz.y)
	var wp := Vector3(pos_xz.x, wy, pos_xz.y)
	var holder := Node3D.new()
	holder.name = "ExplorerRoadblockBarricade"
	holder.position = wp
	holder.rotation_degrees.y = yaw_deg
	parent.add_child(holder)

	var yr: float = deg_to_rad(yaw_deg)
	var ax := Vector2(cos(yr), -sin(yr))
	for bo in [-1.5, -0.5, 0.5, 1.5]:
		ChunkData.add_collider(pos_xz.x + ax.x * bo, pos_xz.y + ax.y * bo, 0.46)

	var st_w := SurfaceTool.new(); st_w.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_d := SurfaceTool.new(); st_d.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Twin sawhorse A-frame legs + 2 wide horizontal timber rails across road edge
	for lx in [-1.45, 0.0, 1.45]:
		_append_oriented_box_to_st(st_d, Vector3(lx, 0.52, -0.18), Vector3(0.14, 1.10, 0.14), Basis(Vector3.RIGHT, deg_to_rad(14.0)))
		_append_oriented_box_to_st(st_d, Vector3(lx, 0.52,  0.18), Vector3(0.14, 1.10, 0.14), Basis(Vector3.RIGHT, deg_to_rad(-14.0)))
	_append_oriented_box_to_st(st_w, Vector3(0.0, 0.82, 0.0), Vector3(3.85, 0.16, 0.12), Basis.IDENTITY)
	_append_oriented_box_to_st(st_w, Vector3(0.0, 0.44, 0.0), Vector3(3.65, 0.13, 0.10), Basis.IDENTITY)
	# Center diamond wooden warning placard
	_append_oriented_box_to_st(st_w, Vector3(0.0, 0.86, 0.09), Vector3(0.62, 0.42, 0.06), Basis.IDENTITY)
	st_w.generate_normals()
	var mi_w := MeshInstance3D.new()
	mi_w.mesh = st_w.commit()
	mi_w.material_override = _get_wood_mat(false)
	mi_w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	holder.add_child(mi_w)
	st_d.generate_normals()
	var mi_d := MeshInstance3D.new()
	mi_d.mesh = st_d.commit()
	mi_d.material_override = _get_wood_mat(true)
	mi_d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	holder.add_child(mi_d)

	# Warm glowing iron road lantern hanging on the center post!
	var lan := MeshInstance3D.new()
	var lcm := CylinderMesh.new(); lcm.top_radius = 0.11; lcm.bottom_radius = 0.09; lcm.height = 0.22; lcm.radial_segments = 6
	lan.mesh = lcm
	lan.position = Vector3(1.45, 0.96, 0.16)
	var lm := StandardMaterial3D.new()
	lm.albedo_color = Color(1.0, 0.88, 0.52)
	lm.emission_enabled = true
	lm.emission = Color(1.0, 0.72, 0.24)
	lm.emission_energy_multiplier = 2.2
	lan.material_override = lm
	lan.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(lan)
	return holder


static func build_click_target_marker(parent: Node3D) -> MeshInstance3D:
	## Animated Emerald-Gold Ground Click-to-Move Destination Ring (gives crisp instant click feedback!)
	var pm := PlaneMesh.new()
	pm.size = Vector2(1.18, 1.18)
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) discard;
	float a = atan(p.y, p.x);
	float pulse_r = 0.54 + 0.18 * sin(TIME * 5.2);
	float co_d = (r - pulse_r) * 18.0;
	float ci_d = (r - 0.20) * 20.0;
	float outer = exp(-(co_d * co_d));
	float inner = exp(-(ci_d * ci_d));
	float ticks = pow(max(0.0, cos(a * 4.0 + TIME * 2.4)), 14.0) * smoothstep(0.82, 0.22, r) * smoothstep(0.16, 0.28, r);
	float alpha = clamp((outer * 0.90 + inner * 0.85 + ticks * 0.75) * (1.0 - smoothstep(0.86, 1.0, r)), 0.0, 0.95);
	if (alpha < 0.02) discard;
	ALBEDO = mix(vec3(1.00, 0.82, 0.34), vec3(1.00, 0.98, 0.88), inner * 0.75 + ticks * 0.5) * 1.18;
	ALPHA = alpha;
}
"""
	var sm := ShaderMaterial.new(); sm.shader = sh
	var mi := MeshInstance3D.new()
	mi.name = "ClickTargetMarker"
	mi.mesh = pm
	mi.material_override = sm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	parent.add_child(mi)
	return mi


# ==============================================================================
# PART 2 — EMERALD CASCADE VALLEY & MOUNTAIN SWITCHBACK CAVERN BUILDERS
# ==============================================================================

static func build_valley_arched_bridge(parent: Node3D) -> Dictionary:
	## Continuous Extruded Arched Wooden Bridge across the Crystal Stream (x = 33.4..44.6, z = -7.9..-2.5, width = 5.4m):
	##   - Single continuous extruded arch deck & curved under-beams (100% ZERO Z-Fighting per Section 12!)
	##   - Carved mossy sandstone bank abutments (metric UVs + 3D Normal Map + ink outline!)
	##   - Curved timber side railings + 4 glowing warm Bridge Post Lanterns!
	var holder := Node3D.new()
	holder.name = "ValleyArchedWoodenBridge"
	parent.add_child(holder)

	var x0: float = ChunkData.BRIDGE_MIN_X
	var x1: float = ChunkData.BRIDGE_MAX_X
	var zc: float = (ChunkData.BRIDGE_MIN_Z + ChunkData.BRIDGE_MAX_Z) * 0.5
	var hw: float = (ChunkData.BRIDGE_MAX_Z - ChunkData.BRIDGE_MIN_Z) * 0.5 # 2.7m -> 5.4m drivable width!

	# 1. Twin Carved Mossy Sandstone Bank Abutments + Wing Aprons (firmly grounded & seamless bridge entry/exit!)
	var st_abut := SurfaceTool.new(); st_abut.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_oriented_box_to_st(st_abut, Vector3(x0 + 0.45, -0.36, zc), Vector3(1.85, 1.04, hw * 2.0 + 0.75), Basis.IDENTITY, 0.52)
	_append_oriented_box_to_st(st_abut, Vector3(x1 - 0.45, -0.36, zc), Vector3(1.85, 1.04, hw * 2.0 + 0.75), Basis.IDENTITY, 0.52)
	st_abut.generate_normals()
	st_abut.generate_tangents()
	var abut_mi := MeshInstance3D.new()
	abut_mi.name = "BridgeStoneAbutments"
	abut_mi.mesh = st_abut.commit()
	abut_mi.material_override = _get_sandstone_mat()
	abut_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	holder.add_child(abut_mi)

	# 2. Continuous Extruded Smooth Arch Deck + Side Stringers + Curved Railings (ZERO overlapping boxes!)
	var st_deck := SurfaceTool.new(); st_deck.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_dark := SurfaceTool.new(); st_dark.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs: int = 18
	for si in range(segs):
		var u0: float = float(si) / float(segs)
		var u1: float = float(si + 1) / float(segs)
		var xa: float = lerpf(x0, x1, u0)
		var xb: float = lerpf(x0, x1, u1)
		var ya: float = ChunkData.sample_valley_bridge_y(xa)
		var yb: float = ChunkData.sample_valley_bridge_y(xb)
		var th: float = 0.14
		# Top walking deck surface (Godot CW outward +Y winding!)
		var t0 := Vector3(xa, ya, zc - hw); var t1 := Vector3(xb, yb, zc - hw)
		var t2 := Vector3(xb, yb, zc + hw); var t3 := Vector3(xa, ya, zc + hw)
		st_deck.set_uv(Vector2(u0 * 6.0, 0.0)); st_deck.add_vertex(t0)
		st_deck.set_uv(Vector2(u1 * 6.0, 0.0)); st_deck.add_vertex(t1)
		st_deck.set_uv(Vector2(u1 * 6.0, 2.4)); st_deck.add_vertex(t2)
		st_deck.set_uv(Vector2(u0 * 6.0, 0.0)); st_deck.add_vertex(t0)
		st_deck.set_uv(Vector2(u1 * 6.0, 2.4)); st_deck.add_vertex(t2)
		st_deck.set_uv(Vector2(u0 * 6.0, 2.4)); st_deck.add_vertex(t3)
		# Curved thick dark-timber side arch fascias on North & South faces!
		for sz in [-1.0, 1.0]:
			var zs: float = zc + sz * hw
			var a0 := Vector3(xa, ya + 0.04, zs); var a1 := Vector3(xb, yb + 0.04, zs)
			var a2 := Vector3(xb, yb - 0.34, zs); var a3 := Vector3(xa, ya - 0.34, zs)
			if sz > 0.0:
				st_dark.set_uv(Vector2(u0 * 4.0, 0.0)); st_dark.add_vertex(a0)
				st_dark.set_uv(Vector2(u1 * 4.0, 0.0)); st_dark.add_vertex(a1)
				st_dark.set_uv(Vector2(u1 * 4.0, 0.4)); st_dark.add_vertex(a2)
				st_dark.set_uv(Vector2(u0 * 4.0, 0.0)); st_dark.add_vertex(a0)
				st_dark.set_uv(Vector2(u1 * 4.0, 0.4)); st_dark.add_vertex(a2)
				st_dark.set_uv(Vector2(u0 * 4.0, 0.4)); st_dark.add_vertex(a3)
			else:
				st_dark.set_uv(Vector2(u1 * 4.0, 0.0)); st_dark.add_vertex(a1)
				st_dark.set_uv(Vector2(u0 * 4.0, 0.0)); st_dark.add_vertex(a0)
				st_dark.set_uv(Vector2(u0 * 4.0, 0.4)); st_dark.add_vertex(a3)
				st_dark.set_uv(Vector2(u1 * 4.0, 0.0)); st_dark.add_vertex(a1)
				st_dark.set_uv(Vector2(u0 * 4.0, 0.4)); st_dark.add_vertex(a3)
				st_dark.set_uv(Vector2(u1 * 4.0, 0.4)); st_dark.add_vertex(a2)

	# Curved continuous handrails + upright balustrade posts on both sides!
	var st_glow := SurfaceTool.new(); st_glow.begin(Mesh.PRIMITIVE_TRIANGLES)
	var br_lights: Array[OmniLight3D] = []
	for sz in [-1.0, 1.0]:
		var zr: float = zc + sz * (hw - 0.12)
		var rail_top_pts: Array[Vector3] = []
		var rail_mid_pts: Array[Vector3] = []
		var rail_rads: Array[float] = []
		for pi in range(9):
			var u: float = float(pi) / 8.0
			var px: float = lerpf(x0 + 0.15, x1 - 0.15, u)
			var py: float = ChunkData.sample_valley_bridge_y(px)
			rail_top_pts.append(Vector3(px, py + 0.92, zr))
			rail_mid_pts.append(Vector3(px, py + 0.48, zr))
			rail_rads.append(0.062)
			var is_end: bool = (pi == 0 or pi == 8)
			var ph: float = 1.62 if is_end else 0.96
			_append_oriented_box_to_st(st_dark, Vector3(px, py + ph * 0.5 - 0.05, zr), Vector3(0.18 if is_end else 0.12, ph, 0.18 if is_end else 0.12), Basis.IDENTITY)
			if is_end:
				# Sleek solid collider on all 4 Bridge End Lantern Posts (0.24m -> zero corner-snagging during 20v20 rushes!)
				ChunkData.add_collider(px, zr, 0.24)
				# Warm glowing wooden bridge post lantern cap!
				_append_cyl_to_st(st_glow, Vector3(px, py + 1.68, zr), 0.13, 0.11, 0.24, 6)
				_append_oriented_box_to_st(st_dark, Vector3(px, py + 1.84, zr), Vector3(0.30, 0.08, 0.30), Basis.IDENTITY)
				if sz > 0.0:
					var bl := OmniLight3D.new()
					bl.position = Vector3(px, py + 1.72, zr)
					bl.light_color = Color(1.0, 0.78, 0.36)
					bl.light_energy = 1.55
					bl.omni_range = 10.5
					bl.shadow_enabled = false
					holder.add_child(bl)
					br_lights.append(bl)
		_append_curved_branch(st_dark, rail_top_pts, rail_rads, 6, 1.0)
		_append_curved_branch(st_dark, rail_mid_pts, rail_rads, 5, 1.0)

	st_deck.generate_normals()
	var deck_mi := MeshInstance3D.new()
	deck_mi.name = "BridgeArchedDeck"
	deck_mi.mesh = st_deck.commit()
	deck_mi.material_override = _get_wood_mat(false)
	deck_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	holder.add_child(deck_mi)

	st_dark.generate_normals()
	var dark_mi := MeshInstance3D.new()
	dark_mi.name = "BridgeArchedTimber"
	dark_mi.mesh = st_dark.commit()
	dark_mi.material_override = _get_wood_mat(true)
	dark_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	holder.add_child(dark_mi)

	st_glow.generate_normals()
	var glow_m := StandardMaterial3D.new()
	glow_m.albedo_color = Color(1.0, 0.90, 0.56)
	glow_m.emission_enabled = true
	glow_m.emission = Color(1.0, 0.76, 0.28)
	glow_m.emission_energy_multiplier = 2.4
	var glow_mi := MeshInstance3D.new()
	glow_mi.name = "BridgeLanternsGlow"
	glow_mi.mesh = st_glow.commit()
	glow_mi.material_override = glow_m
	glow_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(glow_mi)
	return {"root": holder, "lights": br_lights}


static func _build_parabolic_waterfall_mesh(w_top: float, w_bot: float, drop_h: float, reach_z: float, bulge: float = 0.24, seg_u: int = 12, seg_v: int = 14) -> ArrayMesh:
	## True 3D Gravity-Arch Parabolic Waterfall Ribbon Mesh (rolls smoothly out of cliff lip, curves forward & plunges vertically with cylindrical volume!)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows: Array = []
	for iv in range(seg_v + 1):
		var v: float = float(iv) / float(seg_v)
		var y_v: float = -pow(v, 1.48) * drop_h
		var z_v: float = sin(v * PI * 0.5) * reach_z
		var w_v: float = lerpf(w_top, w_bot, smoothstep(0.0, 1.0, v))
		var row: Array[Vector3] = []
		for iu in range(seg_u + 1):
			var u: float = float(iu) / float(seg_u)
			var x_u: float = (u - 0.5) * w_v
			var b_z: float = cos((u - 0.5) * PI) * bulge * (0.35 + 0.65 * sin(v * PI * 0.85))
			# Slight organic ripple along crest lip
			var lip_y: float = sin(u * PI * 3.0) * 0.04 * (1.0 - v)
			row.append(Vector3(x_u, y_v + lip_y, z_v + b_z))
		rows.append(row)
	for iv in range(seg_v):
		var v0: float = float(iv) / float(seg_v)
		var v1: float = float(iv + 1) / float(seg_v)
		for iu in range(seg_u):
			var u0: float = float(iu) / float(seg_u)
			var u1: float = float(iu + 1) / float(seg_u)
			var p00: Vector3 = rows[iv][iu]; var p10: Vector3 = rows[iv][iu + 1]
			var p01: Vector3 = rows[iv + 1][iu]; var p11: Vector3 = rows[iv + 1][iu + 1]
			st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
			st.set_uv(Vector2(u1, v0)); st.add_vertex(p10)
			st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)
			st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
			st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)
			st.set_uv(Vector2(u0, v1)); st.add_vertex(p01)
	st.generate_normals()
	return st.commit()


static func _get_wet_cliff_rock_mat() -> ShaderMaterial:
	## Glistening Dark-Wet Mossy Slate Rock behind & around the Waterfall (real dark-wet contrast so translucent emerald water pops!)
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
uniform sampler2D tex_rock : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_rock_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_moss : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 v_wp;
varying vec3 v_wn;
void vertex() {
	v_wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec2 uv = (abs(v_wn.y) > 0.65) ? v_wp.xz * 0.24 : vec2((v_wp.x + v_wp.z) * 0.22, v_wp.y * 0.26);
	vec3 rk = texture(tex_rock, uv).rgb * vec3(0.42, 0.50, 0.52);
	vec3 ms = texture(tex_moss, v_wp.xz * 0.24).rgb * vec3(0.54, 0.72, 0.50);
	float up_m = smoothstep(0.48, 0.82, v_wn.y);
	// Painterly dark-wet mossy slate cliff (soft Ghibli matte-damp sheen, ZERO shiny plastic highlights!)
	float wet = 1.0 - smoothstep(0.2, 4.4, v_wp.y);
	vec3 col = mix(rk, ms, up_m * 0.78) * mix(0.84, 0.66, wet);
	ALBEDO = col;
	NORMAL_MAP = texture(tex_rock_n, uv).rgb;
	NORMAL_MAP_DEPTH = 0.90;
	ROUGHNESS = mix(0.86, 0.64, wet * (1.0 - up_m * 0.6));
	SPECULAR = 0.16;
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	sm.set_shader_parameter("tex_rock", _load_tex("rock_mossy_cliff.png"))
	sm.set_shader_parameter("tex_rock_n", _load_tex("rock_mossy_cliff_normal.png"))
	sm.set_shader_parameter("tex_moss", _load_tex("ground_jungle_moss.png"))
	if not _is_mobile_lite_env():
		sm.next_pass = RigLoader._get_building_outline_pass(0.010, Color(0.10, 0.14, 0.12, 1.0))
	return sm


static func build_valley_stream_and_waterfall(parent: Node3D) -> Dictionary:
	## Crystal Flowing Mountain Stream + Flagship 2-Tier 3D Parabolic Studio Ghibli Waterfall + Wet Cliff Rocks + 3D Boiling Foam + Splash + Mist Rainbow!
	var holder := Node3D.new()
	holder.name = "EmeraldCascadeStreamAndWaterfall"
	parent.add_child(holder)

	# 1. Flowing Crystal Stream Water Surface (x in [30, 50], z in [-22, +20], seamless cross-fade into Emerald Bay + Bridge Shadow + Sunset/Rain/Night Color Sync!)
	var is_lite_stream: bool = OS.has_feature("ios") or OS.has_feature("android") or OS.has_feature("mobile") or OS.has_feature("web")
	var pm_st := PlaneMesh.new()
	pm_st.size = Vector2(22.0, 44.0)
	pm_st.subdivide_width = 8 if is_lite_stream else 12
	pm_st.subdivide_depth = 14 if is_lite_stream else 22
	var sh_st := Shader.new()
	if is_lite_stream:
		sh_st.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, unshaded;
uniform sampler2D tex_noise : repeat_enable, filter_linear_mipmap;
uniform vec3 u_hero_pos = vec3(0.0, 0.0, 0.0);
uniform float u_rain_amount = 0.0;
uniform float u_sunset_amount = 0.0;
uniform float u_night_amount = 0.0;
varying vec3 v_wp;

float s_fbm(vec2 p) {
	vec2 n = texture(tex_noise, p * 0.0625).rg;
	return n.r * 0.62 + n.g * 0.38;
}
void vertex() {
	v_wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += sin(TIME * 2.6 - v_wp.z * 0.9 + v_wp.x * 0.5) * 0.015;
}
void fragment() {
	vec2 w = v_wp.xz;
	float scx = 39.0 + sin(w.y * 0.14 + 0.5) * 1.35 + smoothstep(2.0, 14.0, w.y) * 1.4;
	float hw = 3.25 + smoothstep(1.0, 12.0, w.y) * 1.45;
	float d_chan = abs(w.x - scx) - hw;
	float d_pool = length(w - vec2(39.0, -17.0)) - 4.85;
	float d_st = (w.y < -18.5) ? d_pool : min(d_pool, d_chan);
	float shore_c = 14.5 - sin(w.x * 0.11 + 0.4) * 3.2 - cos(w.y * 0.09) * 2.4;
	float east_shift = smoothstep(18.0, 28.0, w.x) * ((w.x - 18.0) * 0.68 + 8.6);
	float pinch_rel = smoothstep(10.5, 16.5, w.x) * (1.0 - smoothstep(20.5, 27.0, w.x)) * (1.0 - smoothstep(-1.2, 3.8, w.y)) * 4.2;
	float d_bay = shore_c - (w.x * 0.68 + w.y * 0.73) + east_shift + pinch_rel;
	float bay_fade = smoothstep(-2.4, 1.8, d_bay);
	if (d_st > 0.85 || bay_fade < 0.01) discard;

	float t = TIME * 1.15;
	vec2 flow_uv = vec2((w.x - scx) * 0.42, w.y * 0.32 - t);
	vec2 q_w = texture(tex_noise, flow_uv * 0.075).rg;
	vec2 p_w = flow_uv + (q_w - 0.5) * 1.35;
	float n1 = s_fbm(p_w * 1.65);
	float n2 = s_fbm(p_w * 2.15 + vec2(6.2, -t * 0.45));
	float cn_d = (n1 - n2) * 5.4;
	float caust = exp(-(cn_d * cn_d));
	float rapids = smoothstep(0.62, 0.84, n2);

	vec2 imp_p = (w - vec2(38.8, -16.85)) * vec2(0.72, 1.15);
	float d_imp = length(imp_p);
	float wf_foam = 0.0;
	if (d_imp < 6.0) {
		float f1r = fract(TIME * 0.42);
		float f2r = fract(TIME * 0.42 + 0.5);
		float wfr1 = (d_imp - (0.9 + f1r * 3.1)) * 3.8;
		float wfr2 = (d_imp - (0.9 + f2r * 3.1)) * 3.8;
		wf_foam = exp(-d_imp * 0.62) * (0.76 + 0.24 * sin(d_imp * 6.0 - TIME * 6.2 + n1 * 4.5))
		        + (exp(-(wfr1 * wfr1)) * (1.0 - f1r) + exp(-(wfr2 * wfr2)) * (1.0 - f2r)) * 0.52;
	}
	float bank_f = smoothstep(-0.55, 0.35, d_st) * (1.0 - smoothstep(0.35, 0.82, d_st));
	float ford_w = smoothstep(0.0, 1.5, w.y) * (1.0 - smoothstep(5.8, 7.6, w.y));

	float in_w = 1.0 - smoothstep(-0.08, 0.16, u_hero_pos.y);
	float h_rip = 0.0;
	if (in_w > 0.02) {
		float dh = length(w - u_hero_pos.xz);
		if (dh < 2.4) {
			float hs = max(0.0, sin(dh * 12.0 - TIME * 9.0));
			h_rip = in_w * (hs * hs * hs * hs) * exp(-dh * 1.2) * 0.65;
		}
	}

	vec3 shal_c = vec3(0.18, 0.58, 0.54);
	vec3 deep_c = vec3(0.07, 0.38, 0.43);
	float d_in = clamp(-d_st / 2.6, 0.0, 1.0);
	vec3 col = mix(shal_c, deep_c, d_in * (1.0 - ford_w * 0.55));
	col += vec3(0.11, 0.25, 0.23) * caust * 0.68 * (1.0 - u_rain_amount * 0.55);

	float br_sh = (1.0 - smoothstep(4.6, 5.8, abs(w.x - 39.0))) * (1.0 - smoothstep(2.2, 3.3, abs(w.y - (-5.2))));
	col *= mix(1.0, 0.64, br_sh * 0.72);

	if (u_rain_amount > 0.01) {
		float luma_c = dot(col, vec3(0.299, 0.587, 0.114));
		vec3 rain_col = mix(col, vec3(luma_c * 0.78, luma_c * 0.90, luma_c * 0.96), 0.52) * 0.74;
		col = mix(col, rain_col, u_rain_amount);
	}
	if (u_sunset_amount > 0.01) {
		vec3 sun_ref = mix(col * vec3(0.84, 0.72, 0.76), vec3(0.86, 0.50, 0.34), clamp(caust * 0.45 + 0.22, 0.0, 0.62));
		col = mix(col, sun_ref, u_sunset_amount * 0.68);
	}
	if (u_night_amount > 0.01) {
		col = mix(col, col * vec3(0.38, 0.50, 0.76), u_night_amount * 0.76);
	}

	vec3 f_day = vec3(0.90, 0.96, 0.95);
	vec3 f_col = mix(f_day, vec3(0.96, 0.80, 0.68), u_sunset_amount * 0.55);
	f_col = mix(f_col, vec3(0.72, 0.80, 0.84), u_rain_amount * 0.45);
	f_col = mix(f_col, vec3(0.56, 0.72, 0.88), u_night_amount * 0.62);
	float foam_t = clamp(wf_foam * 0.84 + bank_f * 0.32 + rapids * (0.18 + ford_w * 0.26) + h_rip, 0.0, 0.90);
	col = mix(col, f_col, foam_t);

	float edge_a = (1.0 - smoothstep(0.18, 0.85, d_st)) * bay_fade;
	float alpha = edge_a * mix(0.42, 0.84, d_in);
	alpha = clamp(alpha + foam_t * 0.36 * edge_a, 0.0, 0.94);
	if (alpha < 0.015) discard;
	ALBEDO = col;
	ALPHA = alpha;
}
"""
	else:
		sh_st.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, unshaded;
uniform vec3 u_hero_pos = vec3(0.0, 0.0, 0.0);
uniform float u_rain_amount = 0.0;
uniform float u_sunset_amount = 0.0;
uniform float u_night_amount = 0.0;
varying vec3 v_wp;

float s_hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
float s_noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	return mix(mix(s_hash(i), s_hash(i + vec2(1.0, 0.0)), u.x),
	           mix(s_hash(i + vec2(0.0, 1.0)), s_hash(i + vec2(1.0, 1.0)), u.x), u.y);
}
float s_fbm(vec2 p) {
	float v = s_noise(p) * 0.62;
	mat2 r = mat2(vec2(0.80, -0.60), vec2(0.60, 0.80));
	v += s_noise(r * p * 1.94 + vec2(11.3, 5.7)) * 0.38;
	return v;
}
void vertex() {
	v_wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += sin(TIME * 2.6 - v_wp.z * 0.9 + v_wp.x * 0.5) * 0.015;
}
void fragment() {
	vec2 w = v_wp.xz;
	float scx = 39.0 + sin(w.y * 0.14 + 0.5) * 1.35 + smoothstep(2.0, 14.0, w.y) * 1.4;
	float hw = 3.25 + smoothstep(1.0, 12.0, w.y) * 1.45;
	float d_chan = abs(w.x - scx) - hw;
	float d_pool = length(w - vec2(39.0, -17.0)) - 4.85;
	float d_st = (w.y < -18.5) ? d_pool : min(d_pool, d_chan);
	float shore_c = 14.5 - sin(w.x * 0.11 + 0.4) * 3.2 - cos(w.y * 0.09) * 2.4;
	float east_shift = smoothstep(18.0, 28.0, w.x) * ((w.x - 18.0) * 0.68 + 8.6);
	float pinch_rel = smoothstep(10.5, 16.5, w.x) * (1.0 - smoothstep(20.5, 27.0, w.x)) * (1.0 - smoothstep(-1.2, 3.8, w.y)) * 4.2;
	float d_bay = shore_c - (w.x * 0.68 + w.y * 0.73) + east_shift + pinch_rel;
	float bay_fade = smoothstep(-2.4, 1.8, d_bay);
	if (d_st > 0.85 || bay_fade < 0.01) discard;

	float t = TIME * 1.15;
	vec2 flow_uv = vec2((w.x - scx) * 0.42, w.y * 0.32 - t);
	vec2 q_w = vec2(s_fbm(flow_uv * 1.15), s_fbm(flow_uv * 1.15 + vec2(4.7, 2.3)));
	vec2 p_w = flow_uv + (q_w - 0.5) * 1.45;
	float n1 = s_fbm(p_w * 1.65);
	float n2 = s_fbm(p_w * 2.15 + vec2(6.2, -t * 0.45));
	float cn_d = (n1 - n2) * 5.6;
	float caust = exp(-(cn_d * cn_d));
	float rapids = smoothstep(0.62, 0.84, s_fbm(vec2(p_w.x * 1.8, p_w.y * 1.25 - t * 0.65)));

	// Churning multi-ring foam radiating outward from the 3D Parabolic Waterfall plunge line (38.8, -16.8)!
	vec2 imp_p = (w - vec2(38.8, -16.85)) * vec2(0.72, 1.15);
	float d_imp = length(imp_p);
	float wfr1 = (d_imp - (0.9 + fract(TIME * 0.42) * 3.1)) * 3.8;
	float wfr2 = (d_imp - (0.9 + fract(TIME * 0.42 + 0.5) * 3.1)) * 3.8;
	float ring1 = exp(-(wfr1 * wfr1)) * (1.0 - fract(TIME * 0.42));
	float ring2 = exp(-(wfr2 * wfr2)) * (1.0 - fract(TIME * 0.42 + 0.5));
	float wf_foam = exp(-d_imp * 0.62) * (0.76 + 0.24 * sin(d_imp * 6.0 - TIME * 6.2 + n1 * 4.5)) + (ring1 + ring2) * 0.52;
	float bank_f = smoothstep(-0.55, 0.35, d_st) * (1.0 - smoothstep(0.35, 0.82, d_st));
	float ford_w = smoothstep(0.0, 1.5, w.y) * (1.0 - smoothstep(5.8, 7.6, w.y));

	// Live hero wading ripples!
	float in_w = 1.0 - smoothstep(-0.08, 0.16, u_hero_pos.y);
	float dh = length(w - u_hero_pos.xz);
	float h_rip = in_w * pow(max(0.0, sin(dh * 12.0 - TIME * 9.0)), 4.0) * exp(-dh * 1.2) * step(dh, 2.4) * 0.65;

	// Harmonized Emerald-Teal Palette (matches Bay smoothly -> ZERO luminance jump across bay_fade!)
	vec3 shal_c = vec3(0.18, 0.58, 0.54);
	vec3 deep_c = vec3(0.07, 0.38, 0.43);
	float d_in = clamp(-d_st / 2.6, 0.0, 1.0);
	vec3 col = mix(shal_c, deep_c, d_in * (1.0 - ford_w * 0.55));
	col += vec3(0.11, 0.25, 0.23) * caust * 0.68 * (1.0 - u_rain_amount * 0.55);

	// Soft contact shadow directly beneath the Arched Wooden Bridge (grounding!)
	float br_sh = (1.0 - smoothstep(4.6, 5.8, abs(w.x - 39.0))) * (1.0 - smoothstep(2.2, 3.3, abs(w.y - (-5.2))));
	col *= mix(1.0, 0.64, br_sh * 0.72);

	// True Color-Science Mood Grading: Warm Coral-Gold Sunset / Overcast Desaturated Rain / Cool Moonlit Night!
	float luma_c = dot(col, vec3(0.299, 0.587, 0.114));
	vec3 rain_col = mix(col, vec3(luma_c * 0.78, luma_c * 0.90, luma_c * 0.96), 0.52) * 0.74;
	col = mix(col, rain_col, u_rain_amount);
	vec3 sun_ref = mix(col * vec3(0.84, 0.72, 0.76), vec3(0.86, 0.50, 0.34), clamp(caust * 0.45 + 0.22, 0.0, 0.62));
	col = mix(col, sun_ref, u_sunset_amount * 0.68);
	col = mix(col, col * vec3(0.38, 0.50, 0.76), u_night_amount * 0.76);

	// Warm golden bridge lantern reflections beneath the 4 arched bridge end posts!
	float l_glow = exp(-dot(w - vec2(33.8, -2.6), w - vec2(33.8, -2.6)) * 0.18)
	             + exp(-dot(w - vec2(44.2, -2.6), w - vec2(44.2, -2.6)) * 0.18);
	col += vec3(1.00, 0.78, 0.34) * clamp(l_glow, 0.0, 1.0) * mix(0.28, 0.92, max(u_rain_amount, max(u_night_amount, u_sunset_amount * 0.6)));

	vec3 f_day = vec3(0.90, 0.96, 0.95);
	vec3 f_col = mix(f_day, vec3(0.96, 0.80, 0.68), u_sunset_amount * 0.55);
	f_col = mix(f_col, vec3(0.72, 0.80, 0.84), u_rain_amount * 0.45);
	f_col = mix(f_col, vec3(0.56, 0.72, 0.88), u_night_amount * 0.62);
	float foam_t = clamp(wf_foam * 0.84 + bank_f * 0.32 + rapids * (0.18 + ford_w * 0.26) + h_rip, 0.0, 0.90);
	col = mix(col, f_col, foam_t);

	float edge_a = (1.0 - smoothstep(0.18, 0.85, d_st)) * bay_fade;
	float alpha = edge_a * mix(0.42, 0.84, d_in);
	alpha = clamp(alpha + foam_t * 0.36 * edge_a, 0.0, 0.94);
	if (alpha < 0.015) discard;
	ALBEDO = col;
	ALPHA = alpha;
}
"""
	var mat_st := ShaderMaterial.new(); mat_st.shader = sh_st
	if is_lite_stream:
		mat_st.set_shader_parameter("tex_noise", _get_water_noise_tex())
	mat_st.render_priority = 1 # Draws cleanly ABOVE BayWater(0), strictly BELOW WaterRings(2) & Waterfall(4)!
	var st_mi := MeshInstance3D.new()
	st_mi.name = "ValleyCrystalStreamWater"
	st_mi.mesh = pm_st
	st_mi.position = Vector3(39.8, ChunkData.WATER_LEVEL_Y + 0.04, -1.0)
	st_mi.material_override = mat_st
	st_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(st_mi)

	# 2. SCULPTED WET DARK-SLATE CLIFF LEDGES & SPLITTING BOULDERS STRICTLY BEHIND THE CASCADES (Unobstructed 2-Tier Flow + Real 3D Depth!)
	var wet_rock_m := _get_wet_cliff_rock_mat()
	var cm_b: Mesh = _get_cached_organic_rock("org_rock_0", 17.3, 1.18, 0.78, 1.04)
	# Unique cache key "org_rock_wf1" prevents silent 25% shrink from Part 1's smaller "org_rock_1"!
	var cm_b2: Mesh = _get_cached_organic_rock("org_rock_wf1", 41.7, 1.05, 0.72, 0.96)
	# Recessed back cliff wall + Mid-ledge mossy shelf + Flanking shoulder boulders + Subtle center splitter rock!
	for wrc in [
		[Vector3(38.9, 1.05, -19.65), Vector3(4.5, 2.25, 1.05), 4.0, cm_b],    # Recessed lower wet cliff wall (sits cleanly BEHIND curtains!)
		[Vector3(38.8, 3.35, -21.45), Vector3(5.0, 2.55, 1.15), 182.0, cm_b],  # Upper wet cliff spillway backing wall
		[Vector3(38.8, 1.82, -18.85), Vector3(3.1, 0.52, 0.85), 12.0, cm_b],   # Flat stepped mid-ledge rock shelf catching Upper Cascade!
		[Vector3(38.75, 1.12, -17.95), Vector3(0.76, 0.82, 0.68), 42.0, cm_b2], # Sculpted Center Mossy Boulder splitting lower streams!
		[Vector3(34.75, 1.45, -18.35), Vector3(1.45, 1.55, 1.18), 115.0, cm_b2], # West cliff cheek framing cascade
		[Vector3(43.15, 1.50, -18.25), Vector3(1.50, 1.60, 1.18), 248.0, cm_b2], # East cliff cheek framing cascade
		[Vector3(35.65, 0.02, -17.25), Vector3(0.88, 0.58, 0.80), 28.0, cm_b2],  # West mossy plunge boulder
		[Vector3(42.20, 0.06, -17.20), Vector3(0.96, 0.64, 0.84), 160.0, cm_b2], # East mossy plunge boulder
		[Vector3(38.75, -0.06, -17.10), Vector3(0.72, 0.46, 0.66), 75.0, cm_b2], # Center base rock peeking out of boiling foam!
	]:
		var wrmi := MeshInstance3D.new()
		wrmi.mesh = wrc[3] as Mesh
		wrmi.position = wrc[0] as Vector3
		wrmi.rotation_degrees.y = float(wrc[2])
		wrmi.scale = wrc[1] as Vector3
		wrmi.material_override = wet_rock_m
		wrmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		holder.add_child(wrmi)

	# 3. 3-LAYER STUDIO GHIBLI 3D PARABOLIC WATERFALL CURTAINS (Mobile Lite: 2 noise LUT fetches + cull_back; PC: full procedural fbm!)
	var sh_wf := Shader.new()
	if is_lite_stream:
		sh_wf.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, unshaded;
uniform sampler2D tex_noise : filter_linear, repeat_enable;
uniform float u_sunset_amount = 0.0;
uniform float u_night_amount = 0.0;
uniform float u_rain_amount = 0.0;
void vertex() {
	float rush = sin(UV.y * 12.0 - TIME * 10.5 + UV.x * 6.0) * 0.04 * sin(UV.y * 3.14159);
	VERTEX.z += rush;
}
void fragment() {
	float x = (UV.x - 0.5) * 2.0;
	vec2 n1 = texture(tex_noise, vec2(UV.x * 1.15, UV.y * 0.42 - TIME * 0.36)).rg;
	vec2 n2 = texture(tex_noise, vec2(UV.x * 2.60 + 0.37, UV.y * 0.78 - TIME * 0.62)).rg;
	float s_slow = n1.r * 0.65 + n1.g * 0.35;
	float s_fast = n2.r;
	float side_mask = 1.0 - smoothstep(0.56, 0.98, abs(x) + (s_slow - 0.5) * 0.30);
	float ribbon_main = smoothstep(0.50, 0.74, s_slow * 0.60 + s_fast * 0.40);
	float ribbon_fine = smoothstep(0.64, 0.84, n2.g) * 0.55;
	float crest_foam = exp(-UV.y * 7.2) * (0.78 + 0.22 * s_fast);
	float plunge_foam = smoothstep(0.72, 0.98, UV.y) * (0.68 + 0.32 * s_fast);
	float foam_amt = clamp(ribbon_main * 0.68 + ribbon_fine * 0.34 + crest_foam * 0.85 + plunge_foam * 0.88, 0.0, 1.0);
	vec3 col = mix(vec3(0.07, 0.34, 0.42), vec3(0.18, 0.62, 0.60), smoothstep(0.24, 0.52, s_slow));
	col = mix(col, vec3(0.92, 0.98, 0.97), foam_amt);
	vec3 sun_col = mix(col * vec3(0.88, 0.76, 0.78), vec3(0.98, 0.74, 0.56), foam_amt * 0.58 + 0.14);
	col = mix(col, sun_col, u_sunset_amount * 0.68);
	float lm = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(col, mix(col, vec3(lm * 0.86, lm * 0.94, lm * 0.98), 0.45) * 0.82, u_rain_amount);
	col = mix(col, col * vec3(0.46, 0.62, 0.88), u_night_amount * 0.72);
	float alpha = side_mask * mix(0.58, 0.95, foam_amt) * smoothstep(0.0, 0.09, UV.y) * (1.0 - smoothstep(0.90, 1.0, UV.y));
	ALBEDO = col;
	ALPHA = alpha;
}
"""
	else:
		sh_wf.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;
uniform float u_sunset_amount = 0.0;
uniform float u_night_amount = 0.0;
uniform float u_rain_amount = 0.0;
varying float v_vy;
varying float v_edge_fade;

float w_h(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
float w_n(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	return mix(mix(w_h(i), w_h(i + vec2(1.0, 0.0)), u.x), mix(w_h(i + vec2(0.0, 1.0)), w_h(i + vec2(1.0, 1.0)), u.x), u.y);
}
float w_fbm(vec2 p) {
	return w_n(p) * 0.64 + w_n(p * 2.15 + vec2(5.3, 1.7)) * 0.36;
}
void vertex() {
	// Subtle live rushing water surface bulge along falling parabola!
	float rush = sin(UV.y * 14.0 - TIME * 11.5 + UV.x * 7.5) * 0.045 * sin(UV.y * 3.14159);
	VERTEX.z += rush;
	v_vy = UV.y;
	v_edge_fade = 1.0 - smoothstep(0.62, 1.0, abs(UV.x * 2.0 - 1.0));
}
void fragment() {
	float x = (UV.x - 0.5) * 2.0;
	// Dual-speed stylized Studio Ghibli vertical water ribbons (crisp filaments, NOT blurry white fog!)
	float warp = (w_n(vec2(UV.x * 6.0, UV.y * 3.0 - TIME * 2.2)) - 0.5) * 0.22;
	float s_slow = w_fbm(vec2((UV.x + warp * 0.4) * 9.5, UV.y * 3.2 - TIME * 2.65));
	float s_fast = w_n(vec2((UV.x - warp * 0.3) * 22.0 + 4.1, UV.y * 5.8 - TIME * 4.55));
	float s_fine = w_n(vec2(UV.x * 38.0 + 9.2, UV.y * 8.0 - TIME * 6.10));

	// Organic feathered curtain sides with dancing water strands
	float side_wob = (s_slow - 0.5) * 0.34;
	float side_mask = 1.0 - smoothstep(0.56, 0.98, abs(x) + side_wob);

	// Crisp stylized anime/Ghibli foam ribbons vs translucent emerald-jade water troughs!
	float ribbon_main = smoothstep(0.54, 0.74, s_slow * 0.62 + s_fast * 0.38);
	float ribbon_fine = smoothstep(0.66, 0.84, s_fine) * 0.65;
	float groove_sh = smoothstep(0.24, 0.52, s_slow);

	// Bright aerated white-foam curl at top rounded crest + heavy frothing plunge entry at bottom!
	float crest_foam = exp(-UV.y * 7.2) * (0.78 + 0.22 * s_fast);
	float plunge_foam = smoothstep(0.72, 0.98, UV.y) * (0.68 + 0.32 * s_fast);
	float foam_amt = clamp(ribbon_main * 0.68 + ribbon_fine * 0.34 + crest_foam * 0.85 + plunge_foam * 0.88, 0.0, 1.0);

	// Deep Cool Jade-Teal water troughs -> Luminous Aqua Midtones -> Crisp Mint-Ivory Foam (HIGH 3D VALUE CONTRAST!)
	vec3 deep_jade = vec3(0.07, 0.34, 0.42);
	vec3 mid_aqua  = vec3(0.18, 0.62, 0.60);
	vec3 foam_wht  = vec3(0.92, 0.98, 0.97);
	vec3 col = mix(deep_jade, mid_aqua, groove_sh);
	col = mix(col, foam_wht, foam_amt);

	// Synchronized Sunset (warm peach-gold highlights), Rain (muted storm slate-jade), & Moonlit Night (silvery-cyan)!
	vec3 sun_col = mix(col * vec3(0.88, 0.76, 0.78), vec3(0.98, 0.74, 0.56), foam_amt * 0.58 + 0.14);
	col = mix(col, sun_col, u_sunset_amount * 0.68);
	float lm = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(col, mix(col, vec3(lm * 0.86, lm * 0.94, lm * 0.98), 0.45) * 0.82, u_rain_amount);
	col = mix(col, col * vec3(0.46, 0.62, 0.88), u_night_amount * 0.72);

	// Translucent troughs (~0.62) reveal the gleaming wet dark cliff behind; dense white foam (~0.94) pops forward!
	float alpha = side_mask * mix(0.58, 0.95, foam_amt);
	alpha *= smoothstep(0.0, 0.09, UV.y) * smoothstep(1.0, 0.90, UV.y);
	if (alpha < 0.025) discard;
	ALBEDO = col;
	ALPHA = alpha;
}
"""
	var mat_wf := ShaderMaterial.new(); mat_wf.shader = sh_wf
	if is_lite_stream:
		mat_wf.set_shader_parameter("tex_noise", _get_water_noise_tex())
	mat_wf.render_priority = 4 # Strictly ABOVE StreamWater(1) & WaterRings(2)!
	# Upper Spillway Cascade (100% unobstructed, arcing forward onto mid-ledge!) + 2 Split Tall Main Parabolic Cascades + 2 Side Ribbons!
	for wf_cfg in [
		# [top_pos, w_top, w_bot, drop_h, reach_z, bulge, yaw_deg]
		[Vector3(38.85, 4.45, -19.95), 3.30, 4.25, 2.38, 1.65, 0.30,  2.0], # Upper Spillway Cascade -> Mid-Ledge Catch Basin!
		[Vector3(37.25, 2.32, -18.25), 2.15, 2.75, 2.72, 1.62, 0.30, -5.0], # Lower Main Left Parabolic Curtain!
		[Vector3(40.35, 2.38, -18.20), 2.35, 2.95, 2.78, 1.68, 0.32,  6.0], # Lower Main Right Parabolic Curtain!
		[Vector3(35.30, 1.72, -18.10), 0.88, 1.28, 2.10, 1.15, 0.20, -14.0], # West Side Ribbon Trickle!
		[Vector3(42.35, 1.78, -18.05), 0.92, 1.32, 2.16, 1.18, 0.20,  16.0], # East Side Ribbon Trickle!
	]:
		var wmi := MeshInstance3D.new()
		wmi.name = "WaterfallCurtain"
		wmi.mesh = _build_parabolic_waterfall_mesh(
			float(wf_cfg[1]), float(wf_cfg[2]), float(wf_cfg[3]), float(wf_cfg[4]), float(wf_cfg[5])
		)
		wmi.position = wf_cfg[0] as Vector3
		wmi.rotation_degrees.y = float(wf_cfg[6])
		wmi.material_override = mat_wf
		wmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(wmi)

	# 4. 3D BOILING FOAM CROWN AT PLUNGE BASE & MID-LEDGE (100% eliminates hard flat-plane seam with real sculpted churning volume!)
	var sh_foam := Shader.new()
	sh_foam.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, unshaded;
uniform float u_sunset_amount = 0.0;
uniform float u_night_amount = 0.0;
uniform float u_rain_amount = 0.0;
varying float v_top;
varying float v_seed;
varying vec3 v_wp;
void vertex() {
	vec3 op = MODEL_MATRIX[3].xyz;
	v_wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float sd = fract(sin(dot(op.xz, vec2(41.7, 93.3))) * 43758.5453);
	v_seed = sd;
	float boil = sin(TIME * (5.2 + sd * 2.4) + VERTEX.x * 5.2 + VERTEX.z * 4.8 + sd * 6.28);
	float pulse = 1.0 + 0.14 * sin(TIME * (3.6 + sd * 1.8) + sd * 6.28);
	VERTEX.x *= pulse;
	VERTEX.z *= pulse;
	VERTEX.y = max(0.0, VERTEX.y * (0.94 + 0.22 * boil));
	v_top = clamp(NORMAL.y * 0.55 + 0.45, 0.0, 1.0);
}
void fragment() {
	// Soft Fresnel + painterly frothy cloud breakup -> ZERO hard sphere silhouettes!
	float ndv = pow(clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 1.75);
	float f1 = sin(v_wp.x * 7.8 + TIME * 3.8 + sin(v_wp.z * 6.4)) * 0.5 + 0.5;
	float f2 = cos(v_wp.z * 11.2 - TIME * 4.6 + v_wp.x * 5.5) * 0.5 + 0.5;
	float froth = f1 * 0.6 + f2 * 0.4;
	vec3 shade_c = vec3(0.42, 0.78, 0.78);
	vec3 top_c   = vec3(0.96, 0.99, 0.98);
	vec3 col = mix(shade_c, top_c, clamp(smoothstep(0.15, 0.78, v_top) + froth * 0.24, 0.0, 1.0));
	col = mix(col, col * vec3(1.04, 0.84, 0.72), u_sunset_amount * 0.58);
	col = mix(col, col * vec3(0.80, 0.86, 0.90), u_rain_amount * 0.42);
	col = mix(col, col * vec3(0.50, 0.66, 0.90), u_night_amount * 0.72);
	float a = ndv * smoothstep(0.06, 0.44, v_top) * mix(0.42, 0.88, froth);
	if (a < 0.02) discard;
	ALBEDO = col;
	ALPHA = a;
}
"""
	var mat_foam := ShaderMaterial.new(); mat_foam.shader = sh_foam
	mat_foam.render_priority = 5 # Strictly ABOVE WaterfallCurtain(4)!
	var sm_foam := SphereMesh.new()
	sm_foam.radius = 0.56; sm_foam.height = 0.76; sm_foam.radial_segments = 10; sm_foam.rings = 6
	var mm_foam := MultiMesh.new()
	mm_foam.transform_format = MultiMesh.TRANSFORM_3D
	mm_foam.mesh = sm_foam
	var foam_spots: Array = [
		# Plunge Pool Boiling Crown (completely wraps base of all 4 lower curtains!)
		[Vector3(35.3, -0.32, -17.05), Vector3(1.15, 0.72, 1.05)],
		[Vector3(36.3, -0.28, -16.82), Vector3(1.45, 0.96, 1.25)],
		[Vector3(37.3, -0.24, -16.72), Vector3(1.65, 1.12, 1.38)],
		[Vector3(38.2, -0.28, -16.82), Vector3(1.38, 0.92, 1.22)],
		[Vector3(39.3, -0.24, -16.72), Vector3(1.68, 1.15, 1.38)],
		[Vector3(40.4, -0.24, -16.68), Vector3(1.72, 1.18, 1.42)],
		[Vector3(41.4, -0.28, -16.78), Vector3(1.42, 0.94, 1.24)],
		[Vector3(42.4, -0.32, -16.95), Vector3(1.18, 0.74, 1.05)],
		# Mid-Ledge Soft Splash Cushions (delicate frothy breakup where Upper Spillway meets mid-shelf!)
		[Vector3(37.6,  2.10, -18.45), Vector3(0.88, 0.42, 0.75)],
		[Vector3(38.9,  2.14, -18.38), Vector3(1.02, 0.46, 0.82)],
		[Vector3(40.2,  2.12, -18.40), Vector3(0.92, 0.44, 0.76)],
		# Forward turbulent foam pillows
		[Vector3(37.8, -0.34, -16.15), Vector3(1.20, 0.50, 1.08)],
		[Vector3(39.8, -0.34, -16.10), Vector3(1.28, 0.52, 1.12)],
		[Vector3(38.8, -0.35, -15.75), Vector3(1.10, 0.42, 0.95)],
	]
	mm_foam.instance_count = foam_spots.size()
	for fi in range(foam_spots.size()):
		var fp: Vector3 = foam_spots[fi][0] as Vector3
		var fsc: Vector3 = foam_spots[fi][1] as Vector3
		mm_foam.set_instance_transform(fi, Transform3D(Basis.IDENTITY.scaled(fsc), fp))
	var mmi_foam := MultiMeshInstance3D.new()
	mmi_foam.name = "WaterfallBoilingFoamMM"
	mmi_foam.multimesh = mm_foam
	mmi_foam.material_override = mat_foam
	mmi_foam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(mmi_foam)

	# 5. GPU MultiMesh RISING SPRAY DROPLETS (36 lively sparkling droplets arcing upward from the boiling plunge!)
	var q_sp := _make_quad_uv(0.24, 0.24, Rect2(0.0, 0.0, 1.0, 1.0), false)
	var sh_sp := Shader.new()
	sh_sp.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;
uniform float u_sunset_amount = 0.0;
uniform float u_night_amount = 0.0;
varying float v_l;
void vertex() {
	vec3 op = MODEL_MATRIX[3].xyz;
	float sd = fract(sin(dot(op.xz, vec2(17.3, 89.1))) * 43758.5453);
	float sd2 = fract(sd * 13.7 + 0.31);
	float life = fract(TIME * (0.85 + sd * 0.55) + sd2);
	float vy = (1.85 + sd * 1.10) * life - 2.35 * life * life;
	float vx = (sd - 0.5) * 2.2 * life;
	float vz = (0.45 + sd2 * 1.35) * life;
	float sc = mix(0.6, 1.15, sin(life * 3.14159));
	VERTEX = VERTEX * sc + vec3(vx, max(-0.15, vy), vz);
	v_l = life;
}
void fragment() {
	float r = length(UV * 2.0 - 1.0);
	if (r > 1.0) discard;
	float a = exp(-r * r * 5.0) * smoothstep(0.0, 0.15, v_l) * smoothstep(1.0, 0.45, v_l) * 0.85;
	vec3 col = mix(vec3(0.94, 0.99, 0.98), vec3(1.00, 0.84, 0.68), u_sunset_amount * 0.55);
	col = mix(col, vec3(0.62, 0.80, 0.96), u_night_amount * 0.68);
	ALBEDO = col;
	ALPHA = a;
}
"""
	var mat_sp := ShaderMaterial.new(); mat_sp.shader = sh_sp
	mat_sp.render_priority = 6 # Spray droplets ABOVE BoilingFoam(5)!
	var mm_sp := MultiMesh.new()
	mm_sp.transform_format = MultiMesh.TRANSFORM_3D
	mm_sp.mesh = q_sp
	mm_sp.instance_count = 36
	var sp_rot := Basis.from_euler(Vector3(deg_to_rad(-32.0), deg_to_rad(45.0), 0.0))
	var rng_sp := RandomNumberGenerator.new(); rng_sp.seed = 883321
	for i in range(36):
		var sx: float = 38.8 + rng_sp.randf_range(-3.2, 3.2)
		var sz: float = -16.8 + rng_sp.randf_range(-0.6, 0.6)
		mm_sp.set_instance_transform(i, Transform3D(sp_rot, Vector3(sx, ChunkData.WATER_LEVEL_Y + 0.18, sz)))
	var mmi_sp := MultiMeshInstance3D.new()
	mmi_sp.name = "WaterfallSprayMM"
	mmi_sp.multimesh = mm_sp
	mmi_sp.material_override = mat_sp
	mmi_sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(mmi_sp)

	# 6. GPU MultiMesh Rising Waterfall Mist Puffs (20 lush billowing mist clouds at plunge pool base!)
	var q_mist := _make_quad_uv(2.8, 2.3, Rect2(0.0, 0.0, 1.0, 1.0), false)
	var sh_mist := Shader.new()
	sh_mist.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;
uniform float u_sunset_amount = 0.0;
uniform float u_night_amount = 0.0;
varying float v_life;
void vertex() {
	vec3 orig = MODEL_MATRIX[3].xyz;
	float sd = fract(sin(dot(orig.xz, vec2(23.1, 71.9))) * 43758.5453);
	float life = fract(TIME * (0.20 + sd * 0.14) + sd);
	float sc = mix(0.68, 1.52, life);
	vec3 drift = vec3(sin(TIME * 0.85 + sd * 6.28) * 0.72, life * 1.85, life * 1.35);
	VERTEX = VERTEX * sc + drift;
	v_life = life;
}
void fragment() {
	vec2 d = UV * 2.0 - 1.0;
	float r = length(d);
	if (r > 1.0) discard;
	float puff = exp(-r * r * 3.1);
	float fade = smoothstep(0.0, 0.25, v_life) * smoothstep(1.0, 0.25, v_life);
	vec3 col = mix(vec3(0.90, 0.98, 0.96), vec3(0.98, 0.78, 0.66), u_sunset_amount * 0.58);
	col = mix(col, vec3(0.46, 0.62, 0.84), u_night_amount * 0.74);
	ALBEDO = col;
	ALPHA = puff * fade * 0.30;
}
"""
	var mat_mist := ShaderMaterial.new(); mat_mist.shader = sh_mist
	mat_mist.render_priority = 7 # Soft billowing mist ABOVE Spray(6)!
	var mm_mist := MultiMesh.new()
	mm_mist.transform_format = MultiMesh.TRANSFORM_3D
	mm_mist.mesh = q_mist
	mm_mist.instance_count = 20
	var mist_rot := Basis.from_euler(Vector3(deg_to_rad(-24.0), deg_to_rad(45.0), 0.0))
	var rng_m := RandomNumberGenerator.new(); rng_m.seed = 447711
	for i in range(20):
		var mx: float = 38.8 + rng_m.randf_range(-3.4, 3.4)
		var mz: float = -16.8 + rng_m.randf_range(-0.8, 1.1)
		mm_mist.set_instance_transform(i, Transform3D(mist_rot, Vector3(mx, ChunkData.WATER_LEVEL_Y + 0.32, mz)))
	var mmi_mist := MultiMeshInstance3D.new()
	mmi_mist.name = "WaterfallMistMM"
	mmi_mist.multimesh = mm_mist
	mmi_mist.material_override = mat_mist
	mmi_mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(mmi_mist)

	# 7. Subtle Studio Ghibli Afternoon Mist Rainbow Arc (fades out automatically during Rain & Night!)
	var sh_rb := Shader.new()
	sh_rb.code = """
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;
uniform float u_rb_alpha = 1.0;
void fragment() {
	vec2 p = vec2((UV.x - 0.5) * 2.0, 1.0 - UV.y);
	float r = length(p);
	float band = (r - 0.62) / 0.24;
	if (band < 0.0 || band > 1.0) discard;
	float arc_mask = smoothstep(0.0, 0.28, p.y) * sin(band * 3.14159);
	// Soft pastel 6-band sunlit mist rainbow
	vec3 c_r = vec3(1.00, 0.48, 0.42);
	vec3 c_y = vec3(1.00, 0.88, 0.44);
	vec3 c_g = vec3(0.46, 0.92, 0.62);
	vec3 c_b = vec3(0.42, 0.76, 1.00);
	vec3 c_v = vec3(0.72, 0.50, 0.98);
	vec3 col = mix(c_v, c_b, smoothstep(0.0, 0.28, band));
	col = mix(col, c_g, smoothstep(0.26, 0.54, band));
	col = mix(col, c_y, smoothstep(0.52, 0.78, band));
	col = mix(col, c_r, smoothstep(0.76, 1.00, band));
	float shim = 0.86 + 0.14 * sin(TIME * 1.4 + p.x * 3.0);
	ALBEDO = col;
	ALPHA = arc_mask * 0.34 * shim * u_rb_alpha;
}
"""
	var mat_rb := ShaderMaterial.new(); mat_rb.shader = sh_rb
	mat_rb.render_priority = 8 # Sunlit mist rainbow cleanly layered on top!
	var rb_mi := MeshInstance3D.new()
	rb_mi.name = "WaterfallMistRainbow"
	rb_mi.mesh = _make_quad_uv(4.6, 2.2, Rect2(0.0, 0.0, 1.0, 1.0), true)
	rb_mi.position = Vector3(38.1, ChunkData.WATER_LEVEL_Y + 0.18, -15.6)
	rb_mi.rotation_degrees = Vector3(-12.0, 38.0, 0.0)
	rb_mi.material_override = mat_rb
	rb_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(rb_mi)

	# 8. Wide 5.5m Walkable Raised Flat Stepping-Stone Ford across Shallow Stream (3 staggered rows spanning z = 1.1..6.1 for 20v20-200 ZvZ flanking!)
	var rock_m := _get_moss_rock_mat()
	var ford_stones: Array = [
		# North lane (z ~ 1.55..2.05)
		[Vector2(35.5, 1.85), Vector3(1.06, 0.26, 0.92),  18.0, true],
		[Vector2(37.0, 1.65), Vector3(1.02, 0.25, 0.88),  62.0, false],
		[Vector2(38.5, 1.95), Vector3(1.04, 0.26, 0.90), 124.0, true],
		[Vector2(40.0, 1.70), Vector3(1.08, 0.27, 0.92),  38.0, false],
		[Vector2(41.5, 1.95), Vector3(1.02, 0.25, 0.88), 152.0, true],
		[Vector2(43.2, 1.85), Vector3(1.06, 0.26, 0.92),  86.0, true],
		# Center main causeway (z ~ 3.40..3.85)
		[Vector2(35.4, 3.60), Vector3(1.12, 0.27, 0.96),  10.0, true],
		[Vector2(36.9, 3.45), Vector3(1.08, 0.26, 0.92),  24.0, false],
		[Vector2(38.3, 3.75), Vector3(1.06, 0.26, 0.92),  65.0, false],
		[Vector2(39.7, 3.50), Vector3(1.14, 0.27, 0.98), 112.0, true],
		[Vector2(41.1, 3.75), Vector3(1.08, 0.26, 0.94),  42.0, false],
		[Vector2(42.3, 3.55), Vector3(1.06, 0.26, 0.92), 145.0, false],
		[Vector2(43.5, 3.65), Vector3(1.12, 0.27, 0.96),  82.0, true],
		# South lane (z ~ 5.20..5.75)
		[Vector2(35.6, 5.45), Vector3(1.04, 0.26, 0.90),  44.0, true],
		[Vector2(37.1, 5.60), Vector3(1.00, 0.25, 0.88),  96.0, false],
		[Vector2(38.6, 5.30), Vector3(1.06, 0.26, 0.92),  14.0, true],
		[Vector2(40.1, 5.55), Vector3(1.04, 0.26, 0.90), 132.0, false],
		[Vector2(41.6, 5.35), Vector3(1.02, 0.25, 0.88),  72.0, true],
		[Vector2(43.3, 5.45), Vector3(1.06, 0.26, 0.92), 118.0, true],
		# Staggered bridge-fill stepping pebbles between lanes so every footstep lands on solid flat basalt!
		[Vector2(36.3, 2.65), Vector3(0.86, 0.24, 0.80),  55.0, false],
		[Vector2(39.1, 2.75), Vector3(0.90, 0.24, 0.82), 140.0, false],
		[Vector2(42.2, 2.68), Vector3(0.88, 0.24, 0.80),  28.0, false],
		[Vector2(36.4, 4.55), Vector3(0.88, 0.24, 0.80), 110.0, false],
		[Vector2(39.2, 4.55), Vector3(0.92, 0.25, 0.82),  32.0, false],
		[Vector2(42.1, 4.58), Vector3(0.88, 0.24, 0.80),  88.0, false],
	]
	for fs in ford_stones:
		var fp2: Vector2 = fs[0] as Vector2
		var fsz: Vector3 = fs[1] as Vector3
		var sm_f: Mesh = _get_cached_organic_rock("org_rock_2", 73.1, 0.68, 0.44, 0.62)
		var fb := Basis(Vector3.UP, deg_to_rad(float(fs[2]))).scaled_local(Vector3(fsz.x / 0.68, fsz.y / 0.44, fsz.z / 0.62))
		if _batch_active:
			_queue_mm("org_rock_2", sm_f, rock_m, Transform3D(fb, Vector3(fp2.x, ChunkData.WATER_LEVEL_Y + 0.03, fp2.y)), GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
			if bool(fs[3]):
				_queue_water_ring(fp2.x, fp2.y, 1.95)

	# Massive mossy cliff boulders framing both sides of the 2-Tier Waterfall Drop (wide open center view + SOLID colliders!)
	for cb in [
		[Vector3(33.4, 1.2, -19.2), 2.15, 25.0],
		[Vector3(44.8, 1.3, -19.0), 2.25, 110.0],
		[Vector3(33.8, 3.2, -21.6), 2.35, 62.0],
		[Vector3(44.4, 3.3, -21.4), 2.30, 148.0],
	]:
		var cp: Vector3 = cb[0] as Vector3
		var csc: float = float(cb[1])
		ChunkData.add_collider(cp.x, cp.z, csc * 0.78)
		var cm: Mesh = _get_cached_organic_rock("org_rock_0", 17.3, 1.18, 0.78, 1.04)
		var cbb := Basis(Vector3.UP, deg_to_rad(float(cb[2]))).scaled_local(Vector3(csc, csc * 1.15, csc))
		if _batch_active:
			_queue_mm("org_rock_0", cm, rock_m, Transform3D(cbb, cp), GeometryInstance3D.SHADOW_CASTING_SETTING_ON)

	return {
		"root": holder, "stream_mat": mat_st, "wf_mat": mat_wf,
		"mist_mat": mat_mist, "foam_mat": mat_foam, "spray_mat": mat_sp, "rainbow_mat": mat_rb
	}


static func build_standalone_waystone(parent: Node3D, pos_xz: Vector2) -> Node3D:
	## Handcrafted 3D Ancient Rune Waystone (matching Camp Waystone — plinth + tilted obelisk + glowing emerald runes + collider + X-Ray!)
	var wy: float = ChunkData.sample_terrain_y(pos_xz.x, pos_xz.y)
	var holder := Node3D.new()
	holder.name = "MountainReturnWaystone"
	holder.position = Vector3(pos_xz.x, wy, pos_xz.y)
	parent.add_child(holder)
	ChunkData.add_collider(pos_xz.x, pos_xz.y, 0.95)
	_add_tight_occluder(Vector3(pos_xz.x, wy + 1.55, pos_xz.y), Vector3(0.70, 1.55, 0.70))
	if _batch_active:
		_queue_shadow(Vector3(pos_xz.x, wy, pos_xz.y), 2.70)
	var rock_m := _get_moss_rock_mat()
	var st_m := _get_sandstone_mat()
	var base := MeshInstance3D.new()
	base.name = "WaystonePlinth"
	base.mesh = _make_organic_boulder_mesh(77.5, 1.22, 0.36, 1.14)
	base.position = Vector3(0.0, 0.14, 0.0)
	base.material_override = rock_m
	holder.add_child(base)
	var way_nd := Node3D.new()
	way_nd.position = Vector3(0.0, 0.28, 0.0)
	way_nd.rotation_degrees = Vector3(2.4, -18.0, 3.0)
	holder.add_child(way_nd)
	var obel := MeshInstance3D.new()
	var obm := CylinderMesh.new()
	obm.top_radius = 0.36; obm.bottom_radius = 0.54; obm.height = 2.60; obm.radial_segments = 8
	obel.mesh = obm; obel.position.y = 1.25; obel.material_override = st_m
	obel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	way_nd.add_child(obel)
	var cap_s := MeshInstance3D.new()
	var csm := CylinderMesh.new()
	csm.top_radius = 0.08; csm.bottom_radius = 0.40; csm.height = 0.46; csm.radial_segments = 8
	cap_s.mesh = csm; cap_s.position.y = 2.76; cap_s.material_override = rock_m
	way_nd.add_child(cap_s)
	var collar := MeshInstance3D.new()
	var clm := CylinderMesh.new()
	clm.top_radius = 0.44; clm.bottom_radius = 0.47; clm.height = 0.46; clm.radial_segments = 8
	collar.mesh = clm; collar.position.y = 1.72; collar.material_override = rock_m
	way_nd.add_child(collar)
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.22, 0.94, 0.74)
	rmat.emission_enabled = true
	rmat.emission = Color(0.18, 0.88, 0.70)
	rmat.emission_energy_multiplier = 2.2
	var st_runes := SurfaceTool.new(); st_runes.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ri_g in range(6):
		var ga: float = (float(ri_g) / 6.0) * TAU
		var r_pos := Vector3(cos(ga) * 0.45, 1.72, sin(ga) * 0.45)
		var r_sz := Vector3(0.065, 0.34 if (ri_g % 2 == 0) else 0.24, 0.065)
		_append_box_to_st(st_runes, r_pos, r_sz, 0.0)
	st_runes.generate_normals()
	var slit := MeshInstance3D.new()
	slit.name = "WaystoneRunesMerged"
	slit.mesh = st_runes.commit()
	slit.material_override = rmat
	slit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	way_nd.add_child(slit)
	return holder


static func build_mountain_cavern_entrance(parent: Node3D, pos_xz: Vector2) -> Dictionary:
	## Grand Ancient Mossy Mountain Cavern Entrance (Carved Sandstone Arch + Dark Recessed Tunnel + Twin Rune Stones + Flickering Torches!)
	var wy: float = ChunkData.sample_terrain_y(pos_xz.x, pos_xz.y)
	var wp := Vector3(pos_xz.x, wy, pos_xz.y)
	var holder := Node3D.new()
	holder.name = "AncientMountainCavernEntrance"
	holder.position = wp
	holder.rotation_degrees.y = 40.0 # Faces directly South-East toward 45-deg Isometric Camera & Upper Cavern Forecourt!
	parent.add_child(holder)

	ChunkData.add_collider(pos_xz.x, pos_xz.y, 1.85)
	var cav_b := Basis(Vector3.UP, deg_to_rad(40.0))
	for sgn_c in [-1.0, 1.0]:
		# Exact rotated colliders for Arch Pillars, Twin Torches & Twin Carved Rune Standing Stones!
		var p_pil: Vector3 = cav_b * Vector3(sgn_c * 1.65, 0.0, 0.25)
		var p_tor: Vector3 = cav_b * Vector3(sgn_c * 1.98, 0.0, 1.05)
		var p_run: Vector3 = cav_b * Vector3(sgn_c * 2.65, 0.0, 0.85)
		ChunkData.add_collider(pos_xz.x + p_pil.x, pos_xz.y + p_pil.z, 0.85)
		ChunkData.add_collider(pos_xz.x + p_tor.x, pos_xz.y + p_tor.z, 0.36)
		ChunkData.add_collider(pos_xz.x + p_run.x, pos_xz.y + p_run.z, 0.46)
		_add_tight_occluder(Vector3(pos_xz.x + p_pil.x, wy + 1.5, pos_xz.y + p_pil.z), Vector3(0.85, 1.5, 0.85))
	# Cover the 3.8m sandstone arch keystone/lintel so walking NW behind the arch triggers X-Ray cleanly!
	var p_lintel: Vector3 = cav_b * Vector3(0.0, 0.0, 0.28)
	_add_tight_occluder(Vector3(pos_xz.x + p_lintel.x, wy + 3.05, pos_xz.y + p_lintel.z), Vector3(1.95, 1.05, 1.20))

	# 1. Carved Sandstone Cavern Archway & Voussoir Keystone (metric UVs + 3D Normal Map + ink outline!)
	var st_arch := SurfaceTool.new(); st_arch.begin(Mesh.PRIMITIVE_TRIANGLES)
	for sgn in [-1.0, 1.0]:
		_append_oriented_box_to_st(st_arch, Vector3(sgn * 1.65, 0.45, 0.25), Vector3(0.95, 0.90, 1.15), Basis.IDENTITY, 0.50)
		_append_oriented_box_to_st(st_arch, Vector3(sgn * 1.62, 1.55, 0.25), Vector3(0.78, 1.40, 1.05), Basis.IDENTITY, 0.50)
		_append_oriented_box_to_st(st_arch, Vector3(sgn * 1.64, 2.38, 0.28), Vector3(0.96, 0.28, 1.18), Basis.IDENTITY, 0.50)
	# Curved stone arch voussoirs spanning across the cave mouth!
	var n_v: int = 7
	for vi in range(n_v):
		var a: float = lerpf(0.18, PI - 0.18, float(vi) / float(n_v - 1))
		var vx: float = cos(a) * 1.56
		var vy: float = 2.32 + sin(a) * 1.46
		var vb := Basis(Vector3.BACK, a - PI * 0.5)
		var is_key: bool = (vi == 3)
		_append_oriented_box_to_st(st_arch, Vector3(vx, vy, 0.28), Vector3(0.68 if is_key else 0.58, 0.62 if is_key else 0.48, 1.24 if is_key else 1.12), vb, 0.52)
	# Twin Carved Rune Standing Stones flanking the cavern mouth cleanly without blocking the Forecourt Plaza approach!
	for sgn in [-1.0, 1.0]:
		var rs_b := Basis.from_euler(Vector3(0.05, sgn * 0.22, -sgn * 0.08))
		_append_oriented_box_to_st(st_arch, Vector3(sgn * 2.65, 0.85, 0.85), Vector3(0.58, 1.85, 0.34), rs_b, 0.52)
	st_arch.generate_normals()
	st_arch.generate_tangents()
	var arch_mi := MeshInstance3D.new()
	arch_mi.name = "CavernCarvedArch"
	arch_mi.mesh = st_arch.commit()
	arch_mi.material_override = _get_sandstone_mat()
	arch_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	holder.add_child(arch_mi)

	# 2. Atmospheric Warm-Threshold Recessed Cave Tunnel Interior (soft torchlight rim fading into deep cool cave mystery!)
	var sh_tun := Shader.new()
	sh_tun.code = """
shader_type spatial;
render_mode unshaded;
varying vec3 v_lp;
void vertex() { v_lp = VERTEX; }
void fragment() {
	float mouth = smoothstep(-1.85, -0.05, v_lp.z);
	float rim = smoothstep(0.55, 1.24, abs(v_lp.x)) * 0.6 + smoothstep(2.1, 2.9, v_lp.y) * 0.4;
	float glow = mouth * (0.28 + rim * 0.55) * (0.94 + 0.06 * sin(TIME * 7.8));
	vec3 deep_c = vec3(0.035, 0.042, 0.065);
	vec3 warm_c = vec3(0.32, 0.19, 0.09);
	ALBEDO = mix(deep_c, warm_c, clamp(glow, 0.0, 0.85));
}
"""
	var tunnel_m := ShaderMaterial.new(); tunnel_m.shader = sh_tun
	var st_tun := SurfaceTool.new(); st_tun.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_oriented_box_to_st(st_tun, Vector3(0.0, 1.48, -1.25), Vector3(2.48, 2.92, 2.45), Basis.IDENTITY)
	st_tun.generate_normals()
	var tun_mi := MeshInstance3D.new()
	tun_mi.name = "CavernDarkDepth"
	tun_mi.mesh = st_tun.commit()
	tun_mi.material_override = tunnel_m
	tun_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(tun_mi)

	# Organic mossy cliff rock shell wrapping cleanly BEHIND & ABOVE the cavern arch (0% poke-through into dark tunnel mouth!)
	var rock_m := _get_moss_rock_mat()
	var cm_b: Mesh = _get_cached_organic_rock("org_rock_0", 17.3, 1.18, 0.78, 1.04)
	for rc in [
		[Vector3( 0.0, 4.72, -1.75), Vector3(2.80, 1.85, 2.35), 15.0],
		[Vector3(-3.18, 1.75, -1.25), Vector3(1.85, 2.65, 2.15), 58.0],
		[Vector3( 3.18, 1.75, -1.25), Vector3(1.85, 2.65, 2.15), 132.0],
		[Vector3( 0.0, 2.85, -3.95), Vector3(3.25, 3.15, 2.00), 90.0],
	]:
		var rmi := MeshInstance3D.new()
		rmi.mesh = cm_b
		rmi.position = rc[0] as Vector3
		rmi.rotation_degrees.y = float(rc[2])
		rmi.scale = rc[1] as Vector3
		rmi.material_override = rock_m
		rmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		holder.add_child(rmi)

	# 3. Twin Iron Cavern Entrance Torches + Animated Warm Flames + Warm OmniLight3D!
	var st_t := SurfaceTool.new(); st_t.begin(Mesh.PRIMITIVE_TRIANGLES)
	var f_mat := _get_campfire_flame_mat()
	var q_fl := _make_quad_uv(0.56, 0.78, Rect2(0.0, 0.0, 1.0, 1.0), true)
	for sgn in [-1.0, 1.0]:
		var tp := Vector3(sgn * 1.98, 0.0, 1.05)
		_append_cyl_to_st(st_t, tp + Vector3(0.0, 0.92, 0.0), 0.055, 0.075, 1.84, 6)
		_append_cyl_to_st(st_t, tp + Vector3(0.0, 1.86, 0.0), 0.22, 0.11, 0.24, 8)
		for fy in [45.0, -45.0]:
			var fl := MeshInstance3D.new()
			fl.mesh = q_fl
			fl.position = tp + Vector3(0.0, 1.92, 0.0)
			fl.rotation_degrees = Vector3(-8.0, fy, 0.0)
			fl.material_override = f_mat
			fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			holder.add_child(fl)
	st_t.generate_normals()
	var t_mi := MeshInstance3D.new()
	t_mi.name = "CavernIronTorches"
	t_mi.mesh = st_t.commit()
	t_mi.material_override = _get_iron_mat()
	t_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(t_mi)

	var cav_light := OmniLight3D.new()
	cav_light.name = "CavernTorchLight"
	cav_light.position = Vector3(0.0, 2.25, 1.45)
	cav_light.light_color = Color(1.0, 0.72, 0.32)
	cav_light.light_energy = 1.85
	cav_light.omni_range = 11.5
	cav_light.shadow_enabled = false
	holder.add_child(cav_light)
	return {"root": holder, "light": cav_light}


static func build_mountain_rope_rail(parent: Node3D, pts_xz: Array) -> Node3D:
	## Handcrafted Wooden Trail Posts + Draped Hemp Rope Guardrails lining the 3-Tier Mountain Switchback!
	if pts_xz.size() < 2:
		return null
	var holder := Node3D.new()
	holder.name = "MountainSwitchbackRopeRail"
	parent.add_child(holder)
	var st_p := SurfaceTool.new(); st_p.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_r := SurfaceTool.new(); st_r.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top_pts: Array[Vector3] = []
	for p_v in pts_xz:
		var p2: Vector2 = p_v as Vector2
		var py: float = ChunkData.sample_terrain_y(p2.x, p2.y)
		_append_cyl_to_st(st_p, Vector3(p2.x, py + 0.42, p2.y), 0.065, 0.080, 0.96, 6)
		ChunkData.add_collider(p2.x, p2.y, 0.28) # Solid guardrail post collider!
		top_pts.append(Vector3(p2.x, py + 0.78, p2.y))
	for i in range(top_pts.size() - 1):
		var a: Vector3 = top_pts[i]
		var b: Vector3 = top_pts[i + 1]
		# Solid intermediate rope-span colliders every ~1.2m so hero NEVER walks through mountain rope guardrails!
		var span_len: float = Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z))
		var n_mid: int = maxi(1, int(floor(span_len / 1.15)))
		for mi in range(1, n_mid):
			var mu: float = float(mi) / float(n_mid)
			ChunkData.add_collider(lerpf(a.x, b.x, mu), lerpf(a.z, b.z, mu), 0.26)
		var seg_p: Array[Vector3] = []
		var seg_r: Array[float] = []
		for k in range(6):
			var u: float = float(k) / 5.0
			seg_p.append(a.lerp(b, u) + Vector3(0.0, -sin(u * PI) * 0.14, 0.0))
			seg_r.append(0.028)
		_append_curved_branch(st_r, seg_p, seg_r, 5, 1.0)
	st_p.generate_normals()
	var mp := MeshInstance3D.new(); mp.mesh = st_p.commit(); mp.material_override = _get_wood_mat(true)
	mp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; holder.add_child(mp)
	st_r.generate_normals()
	var mr := MeshInstance3D.new(); mr.mesh = st_r.commit(); mr.material_override = _get_rope_mat()
	mr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; holder.add_child(mr)
	return holder


# --- 4 NEW PART-2 2-AGE 3D TREE SPECIES (True 3D Trunks + .scaled_local() 2-Layer Crowns + Tight X-Ray Occluders!) ---

static func build_willow_tree(parent: Node3D, pos: Vector3, is_mature: bool = true, sc: float = 1.0, yaw_deg: float = 0.0) -> Node3D:
	## 1. Weeping Emerald Stream Willow (Mature + Mid-Growth) — cascading jade-gold curtains beside stream & waterfall!
	var wp: Vector3 = _to_world_pos(parent, pos)
	wp.y = ChunkData.sample_terrain_y(wp.x, wp.z)
	var eff_sc: float = sc * (1.0 if is_mature else 0.66)
	var holder := Node3D.new(); holder.position = wp; parent.add_child(holder)
	ChunkData.add_collider(wp.x, wp.z, 0.55 * eff_sc)
	_queue_shadow(wp, 3.85 * eff_sc)

	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var yr: float = deg_to_rad(yaw_deg)
	var lean := Vector3(cos(yr), 0.0, sin(yr))
	var h: float = 4.65 * eff_sc
	var pts: Array[Vector3] = [
		Vector3(0.0, -0.55 * eff_sc, 0.0),
		lean * (0.28 * eff_sc) + Vector3(0.0, h * 0.34, 0.0),
		lean * (0.68 * eff_sc) + Vector3(0.0, h * 0.72, 0.0),
		lean * (0.95 * eff_sc) + Vector3(0.0, h, 0.0),
	]
	_append_curved_branch(st, pts, [0.46 * eff_sc, 0.31 * eff_sc, 0.22 * eff_sc, 0.12 * eff_sc], 8, 0.85)
	_append_curved_branch(st, [pts[2], pts[2] - lean * (0.95 * eff_sc) + Vector3(0.0, 1.05 * eff_sc, 0.2 * eff_sc)], [0.18 * eff_sc, 0.08 * eff_sc], 6, 0.9)
	st.generate_normals()
	var tmi := MeshInstance3D.new(); tmi.mesh = st.commit(); tmi.material_override = _get_bark_style_mat(3)
	tmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON; holder.add_child(tmi)

	var top_w: Vector3 = wp + pts[3]
	_add_tight_occluder(wp + Vector3(0.0, h * 0.45, 0.0), Vector3(0.45 * eff_sc, h * 0.42, 0.45 * eff_sc))
	_add_tight_occluder(top_w + Vector3(0.0, 0.4 * eff_sc, 0.0), Vector3(1.85 * eff_sc, 1.65 * eff_sc, 1.85 * eff_sc))

	var key := "p2_willow_crown"
	if not _prop_quad_cache.has(key):
		_prop_quad_cache[key] = _make_quad_uv(5.35, 4.95, Rect2(0.025, 0.045, 0.455, 0.425), false)
	var q_c: ArrayMesh = _prop_quad_cache[key] as ArrayMesh
	var mat_v: ShaderMaterial = _get_foliage_card_mat("part2_valley", 0.135)
	var cam_fwd := Vector3(0.707, 0.0, 0.707)
	var b_rot := Basis.from_euler(Vector3(deg_to_rad(-18.0), deg_to_rad(45.0), 0.0))
	for li in range(2):
		var flp: float = 1.0 if li == 0 else -1.0
		var lsc: float = (1.04 if li == 0 else 0.88) * eff_sc
		var lp: Vector3 = top_w + cam_fwd * ((0.38 if li == 0 else -0.35) * eff_sc) + Vector3(0.0, (0.35 if li == 0 else 0.78) * eff_sc, 0.0)
		var sh_m: int = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if (is_mature and li == 0) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_queue_mm(key + ("_sh" if (is_mature and li == 0) else ""), q_c, mat_v, Transform3D(b_rot.scaled_local(Vector3(lsc * flp, lsc, 1.0)), lp), sh_m)
	return holder



static func build_mountain_cedar(parent: Node3D, pos: Vector3, is_mature: bool = true, sc: float = 1.0, yaw_deg: float = 0.0) -> Node3D:
	## 2. Ancient Highland Mountain Cedar (Mature + Mid-Growth) — tall tiered evergreen mountain pine!
	var wp: Vector3 = _to_world_pos(parent, pos)
	wp.y = ChunkData.sample_terrain_y(wp.x, wp.z)
	var eff_sc: float = sc * (1.0 if is_mature else 0.62)
	var holder := Node3D.new(); holder.position = wp; parent.add_child(holder)
	ChunkData.add_collider(wp.x, wp.z, 0.56 * eff_sc)
	_queue_shadow(wp, 3.60 * eff_sc)

	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h: float = 7.40 * eff_sc
	var pts: Array[Vector3] = [
		Vector3(0.0, -0.65 * eff_sc, 0.0),
		Vector3(0.08 * eff_sc, h * 0.30, -0.05 * eff_sc),
		Vector3(-0.04 * eff_sc, h * 0.58, 0.04 * eff_sc),
		Vector3(0.0, h * 0.78, 0.0),
	]
	_append_curved_branch(st, pts, [0.48 * eff_sc, 0.32 * eff_sc, 0.20 * eff_sc, 0.08 * eff_sc], 8, 0.72)
	st.generate_normals()
	var tmi := MeshInstance3D.new(); tmi.mesh = st.commit(); tmi.material_override = _get_bark_style_mat(0)
	tmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON; holder.add_child(tmi)

	_add_tight_occluder(wp + Vector3(0.0, h * 0.42, 0.0), Vector3(0.45 * eff_sc, h * 0.40, 0.45 * eff_sc))
	_add_tight_occluder(wp + Vector3(0.0, h * 0.76, 0.0), Vector3(1.65 * eff_sc, 2.25 * eff_sc, 1.65 * eff_sc))

	var key := "p2_cedar_crown"
	if not _prop_quad_cache.has(key):
		_prop_quad_cache[key] = _make_quad_uv(5.40, 4.35, Rect2(0.510, 0.045, 0.470, 0.365), false)
	var q_c: ArrayMesh = _prop_quad_cache[key] as ArrayMesh
	var mat_v: ShaderMaterial = _get_foliage_card_mat("part2_valley", 0.075)
	var cam_fwd := Vector3(0.707, 0.0, 0.707)
	var b_rot := Basis.from_euler(Vector3(deg_to_rad(-18.0), deg_to_rad(45.0), 0.0))
	# 2 Stacked Terraced Pine Tiers pushed cleanly camera-forward so evergreen pine needles ALWAYS wrap gracefully in front of the trunk!
	for li in range(2):
		var flp: float = 1.0 if li == 0 else -1.0
		var lsc: float = (1.14 if li == 0 else 0.88) * eff_sc
		var lp: Vector3 = wp + Vector3(0.0, h * (0.56 if li == 0 else 0.86), 0.0) + cam_fwd * ((0.52 if li == 0 else 0.24) * eff_sc)
		var sh_m: int = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if (is_mature and li == 0) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_queue_mm(key + ("_sh" if (is_mature and li == 0) else ""), q_c, mat_v, Transform3D(b_rot.scaled_local(Vector3(lsc * flp, lsc, 1.0)), lp), sh_m)
	return holder



static func build_crimson_maple(parent: Node3D, pos: Vector3, is_mature: bool = true, sc: float = 1.0, yaw_deg: float = 0.0) -> Node3D:
	## 3. Crimson-Amber Highland Maple (Mature + Mid-Growth) — vivid autumn vermilion & gold canopy!
	var wp: Vector3 = _to_world_pos(parent, pos)
	wp.y = ChunkData.sample_terrain_y(wp.x, wp.z)
	var eff_sc: float = sc * (1.0 if is_mature else 0.64)
	var holder := Node3D.new(); holder.position = wp; parent.add_child(holder)
	ChunkData.add_collider(wp.x, wp.z, 0.50 * eff_sc)
	_queue_shadow(wp, 3.45 * eff_sc)

	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var yr: float = deg_to_rad(yaw_deg)
	var lean := Vector3(cos(yr), 0.0, sin(yr))
	var h: float = 3.85 * eff_sc
	var pts: Array[Vector3] = [
		Vector3(0.0, -0.50 * eff_sc, 0.0),
		lean * (0.22 * eff_sc) + Vector3(0.0, h * 0.42, 0.0),
		lean * (0.52 * eff_sc) + Vector3(0.0, h, 0.0),
	]
	_append_curved_branch(st, pts, [0.38 * eff_sc, 0.25 * eff_sc, 0.14 * eff_sc], 8, 0.90)
	_append_curved_branch(st, [pts[1], pts[1] - lean * (0.78 * eff_sc) + Vector3(0.0, 1.35 * eff_sc, 0.15 * eff_sc)], [0.18 * eff_sc, 0.09 * eff_sc], 6, 0.95)
	st.generate_normals()
	var tmi := MeshInstance3D.new(); tmi.mesh = st.commit(); tmi.material_override = _get_bark_style_mat(0)
	tmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON; holder.add_child(tmi)

	var top_w: Vector3 = wp + pts[2]
	_add_tight_occluder(wp + Vector3(0.0, h * 0.45, 0.0), Vector3(0.40 * eff_sc, h * 0.40, 0.40 * eff_sc))
	_add_tight_occluder(top_w + Vector3(0.0, 0.65 * eff_sc, 0.0), Vector3(1.65 * eff_sc, 1.45 * eff_sc, 1.65 * eff_sc))

	var key := "p2_maple_crown"
	if not _prop_quad_cache.has(key):
		_prop_quad_cache[key] = _make_quad_uv(4.65, 3.85, Rect2(0.025, 0.555, 0.455, 0.360), false)
	var q_c: ArrayMesh = _prop_quad_cache[key] as ArrayMesh
	var mat_v: ShaderMaterial = _get_foliage_card_mat("part2_valley", 0.105)
	var cam_fwd := Vector3(0.707, 0.0, 0.707)
	var b_rot := Basis.from_euler(Vector3(deg_to_rad(-18.0), deg_to_rad(45.0), 0.0))
	for li in range(2):
		var flp: float = 1.0 if li == 0 else -1.0
		var lsc: float = (1.02 if li == 0 else 0.84) * eff_sc
		var lp: Vector3 = top_w + cam_fwd * ((0.30 if li == 0 else -0.28) * eff_sc) + Vector3(0.0, (0.55 if li == 0 else 0.95) * eff_sc, 0.0)
		var sh_m: int = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if (is_mature and li == 0) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_queue_mm(key + ("_sh" if (is_mature and li == 0) else ""), q_c, mat_v, Transform3D(b_rot.scaled_local(Vector3(lsc * flp, lsc, 1.0)), lp), sh_m)
	return holder



static func build_waterfall_tree_fern(parent: Node3D, pos: Vector3, is_mature: bool = true, sc: float = 1.0, yaw_deg: float = 0.0) -> Node3D:
	## 4. Giant Waterfall Tree-Fern (Mature w/ blooming tiny white-violet cliff orchids + Mid-Growth!)
	var wp: Vector3 = _to_world_pos(parent, pos)
	wp.y = ChunkData.sample_terrain_y(wp.x, wp.z)
	var eff_sc: float = sc * (1.0 if is_mature else 0.62)
	var holder := Node3D.new(); holder.position = wp; parent.add_child(holder)
	ChunkData.add_collider(wp.x, wp.z, 0.44 * eff_sc)
	_queue_shadow(wp, 2.75 * eff_sc)

	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var yr: float = deg_to_rad(yaw_deg)
	var lean := Vector3(cos(yr), 0.0, sin(yr))
	var h: float = 3.15 * eff_sc
	var pts: Array[Vector3] = [
		Vector3(0.0, -0.40 * eff_sc, 0.0),
		lean * (0.20 * eff_sc) + Vector3(0.0, h * 0.48, 0.0),
		lean * (0.48 * eff_sc) + Vector3(0.0, h, 0.0),
	]
	_append_curved_branch(st, pts, [0.32 * eff_sc, 0.23 * eff_sc, 0.16 * eff_sc], 8, 1.15)
	st.generate_normals()
	var tmi := MeshInstance3D.new(); tmi.mesh = st.commit(); tmi.material_override = _get_bark_style_mat(3)
	tmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON; holder.add_child(tmi)

	var top_w: Vector3 = wp + pts[2]
	_add_tight_occluder(top_w + Vector3(0.0, 0.35 * eff_sc, 0.0), Vector3(1.25 * eff_sc, 1.10 * eff_sc, 1.25 * eff_sc))

	var key := "p2_treefern_crown"
	if not _prop_quad_cache.has(key):
		_prop_quad_cache[key] = _make_quad_uv(3.95, 3.10, Rect2(0.505, 0.565, 0.480, 0.345), false)
	var q_c: ArrayMesh = _prop_quad_cache[key] as ArrayMesh
	var mat_v: ShaderMaterial = _get_foliage_card_mat("part2_valley", 0.115)
	var cam_fwd := Vector3(0.707, 0.0, 0.707)
	var b_rot := Basis.from_euler(Vector3(deg_to_rad(-20.0), deg_to_rad(45.0), 0.0))
	for li in range(2):
		var flp: float = 1.0 if li == 0 else -1.0
		var lsc: float = (1.02 if li == 0 else 0.84) * eff_sc
		var lp: Vector3 = top_w + cam_fwd * ((0.22 if li == 0 else -0.22) * eff_sc) + Vector3(0.0, (0.38 if li == 0 else 0.65) * eff_sc, 0.0)
		var sh_m: int = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if (is_mature and li == 0) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_queue_mm(key + ("_sh" if (is_mature and li == 0) else ""), q_c, mat_v, Transform3D(b_rot.scaled_local(Vector3(lsc * flp, lsc, 1.0)), lp), sh_m)
	return holder


static func build_mountain_stone_arch_gate(parent: Node3D, pos_xz: Vector2) -> Dictionary:
	## Grand Carved Sandstone Mountain Ascent Gateway at (49.8, -4.4) where East Bridge & East Ford Spur converge!
	## Announces unmistakable entrance to the 9-Meter 3-Tier Amphitheater Mountain Climb!
	var wy: float = ChunkData.sample_terrain_y(pos_xz.x, pos_xz.y)
	var holder := Node3D.new()
	holder.name = "MountainAscentStoneGate"
	holder.position = Vector3(pos_xz.x, wy, pos_xz.y)
	# Trail now runs due EAST from the Bridge -> Gate -> Stair A, so the gate cross-axis is exactly perpendicular (-90 deg)!
	var gate_yaw: float = -90.0
	holder.rotation_degrees.y = gate_yaw
	parent.add_child(holder)

	var gb := Basis(Vector3.UP, deg_to_rad(gate_yaw))
	var st_st := SurfaceTool.new(); st_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_gl := SurfaceTool.new(); st_gl.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_ir := SurfaceTool.new(); st_ir.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lights: Array[OmniLight3D] = []

	for sgn in [-1.0, 1.0]:
		var px_l: float = sgn * 2.25
		_append_oriented_box_to_st(st_st, Vector3(px_l, 0.35, 0.0), Vector3(0.92, 0.72, 0.92), Basis.IDENTITY, 0.50)
		_append_oriented_box_to_st(st_st, Vector3(px_l, 1.70, 0.0), Vector3(0.68, 2.05, 0.72), Basis.IDENTITY, 0.50)
		_append_oriented_box_to_st(st_st, Vector3(px_l, 2.82, 0.0), Vector3(0.88, 0.28, 0.88), Basis.IDENTITY, 0.50)
		# Hanging Warm Iron Lantern on both gate pillars!
		_append_oriented_box_to_st(st_ir, Vector3(px_l - sgn * 0.42, 2.55, 0.0), Vector3(0.55, 0.08, 0.08), Basis.IDENTITY)
		_append_cyl_to_st(st_gl, Vector3(px_l - sgn * 0.62, 2.30, 0.0), 0.12, 0.10, 0.24, 6)
		_append_cyl_to_st(st_ir, Vector3(px_l - sgn * 0.62, 2.45, 0.0), 0.04, 0.18, 0.10, 6)
		var pw: Vector3 = gb * Vector3(px_l, 0.0, 0.0)
		ChunkData.add_collider(pos_xz.x + pw.x, pos_xz.y + pw.z, 0.52)
		_add_tight_occluder(Vector3(pos_xz.x + pw.x, wy + 1.65, pos_xz.y + pw.z), Vector3(0.55, 1.65, 0.55))
		if sgn > 0.0:
			var gl := OmniLight3D.new()
			gl.position = Vector3(0.0, 2.55, 0.0)
			gl.light_color = Color(1.0, 0.80, 0.38)
			gl.light_energy = 1.65
			gl.omni_range = 10.5
			gl.shadow_enabled = false
			holder.add_child(gl)
			lights.append(gl)

	# Carved Cross-Lintel Beam & Mossy Capstone Spanning 4.5m Wide Clear Walkable Arch!
	_add_tight_occluder(Vector3(pos_xz.x, wy + 3.25, pos_xz.y), Vector3(0.65, 0.45, 3.05))
	_append_oriented_box_to_st(st_st, Vector3(0.0, 3.12, 0.0), Vector3(5.60, 0.46, 0.86), Basis.IDENTITY, 0.52)
	_append_oriented_box_to_st(st_st, Vector3(0.0, 3.52, 0.0), Vector3(6.10, 0.24, 1.04), Basis.IDENTITY, 0.52)
	st_st.generate_normals(); st_st.generate_tangents()
	var mi_s := MeshInstance3D.new(); mi_s.name = "MountainGateStone"
	mi_s.mesh = st_st.commit(); mi_s.material_override = _get_sandstone_mat()
	mi_s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON; holder.add_child(mi_s)

	st_ir.generate_normals()
	var mi_i := MeshInstance3D.new(); mi_i.mesh = st_ir.commit(); mi_i.material_override = _get_iron_mat()
	mi_i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; holder.add_child(mi_i)

	st_gl.generate_normals()
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(1.0, 0.90, 0.56); gm.emission_enabled = true
	gm.emission = Color(1.0, 0.78, 0.30); gm.emission_energy_multiplier = 2.4
	var mi_g := MeshInstance3D.new(); mi_g.mesh = st_gl.commit(); mi_g.material_override = gm
	mi_g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; holder.add_child(mi_g)
	return {"root": holder, "lights": lights}


static func build_mountain_stone_staircases(parent: Node3D) -> Dictionary:
	## Wide 4.0m SOLID carved sandstone staircases read straight from ChunkData.MOUNTAIN_STAIRS (single source of truth):
	##   - Each tread top sits EXACTLY on the walk ramp (hero feet never sink), body is solid stone down to the ground.
	##   - Stepped stone parapets + cap stones on both sides (solid in NavGrid), newel posts + glowing lanterns at each end.
	var holder := Node3D.new()
	holder.name = "MountainCarvedStoneStairsAndLanterns"
	parent.add_child(holder)
	var st_steps := SurfaceTool.new(); st_steps.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_wall := SurfaceTool.new(); st_wall.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_glow := SurfaceTool.new(); st_glow.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lights: Array[OmniLight3D] = []
	var hw: float = ChunkData.STAIR_HALF_W
	var pw: float = ChunkData.STAIR_PARAPET_W

	for si in range(ChunkData.MOUNTAIN_STAIRS.size()):
		var sd: Dictionary = ChunkData.MOUNTAIN_STAIRS[si]
		var a: Vector2 = sd["a"] as Vector2
		var b: Vector2 = sd["b"] as Vector2
		var ya: float = float(sd["ya"])
		var yb: float = float(sd["yb"])
		var ab: Vector2 = b - a
		var L: float = ab.length()
		var fwd: Vector2 = ab / L
		var right := Vector2(fwd.y, -fwd.x) # matches ChunkData.stair_local() lateral sign
		var sb := Basis(Vector3.UP, atan2(fwd.x, fwd.y))
		var n_steps: int = maxi(8, int(ceil(L / 0.40)))
		var depth: float = L / float(n_steps)

		# 1. Solid treads (top = ramp + 0.04 at tread centre), body reaching down below the surrounding ground.
		for k in range(n_steps):
			var uc: float = (float(k) + 0.5) / float(n_steps)
			var c2: Vector2 = a + ab * uc
			var top_y: float = lerpf(ya, yb, uc) + 0.04
			var low_y: float = top_y - 0.45
			for lo in [-hw, 0.0, hw]:
				for du in [-0.5, 0.5]:
					var gp: Vector2 = c2 + right * float(lo) + fwd * (float(du) * depth)
					low_y = minf(low_y, ChunkData.sample_terrain_y(gp.x, gp.y) - 0.25)
			var hgt: float = top_y - low_y
			_append_oriented_box_to_st(st_steps, Vector3(c2.x, low_y + hgt * 0.5, c2.y), Vector3(hw * 2.0, hgt, depth + 0.03), sb, 0.55)
			# Slight darker nosing lip on every tread edge for crisp readable steps
			var nose: Vector2 = c2 - fwd * (depth * 0.5 - 0.04)
			_append_oriented_box_to_st(st_steps, Vector3(nose.x, top_y - 0.02, nose.y), Vector3(hw * 2.0 - 0.06, 0.07, 0.10), sb, 0.55)

		# 2. Low solid stone parapets (body per tread, buried into the ground) + ONE continuous sloped coping beam per side
		#    (only 0.40m above the treads -> heroes on the stairs stay fully visible from the isometric camera).
		for side in [-1.0, 1.0]:
			var off: Vector2 = right * (float(side) * (hw + pw * 0.5))
			for k2 in range(n_steps):
				var u0: float = float(k2) / float(n_steps)
				var u1: float = float(k2 + 1) / float(n_steps)
				var c3: Vector2 = a + ab * ((u0 + u1) * 0.5) + off
				var top_w: float = lerpf(ya, yb, u1) + 0.12
				var low_w: float = top_w - 0.6
				for du2 in [u0, u1]:
					var gq: Vector2 = a + ab * float(du2) + off
					low_w = minf(low_w, ChunkData.sample_terrain_y(gq.x, gq.y) - 0.25)
				# Exact non-overlapping parapet block depth -> ZERO coplanar Z-fighting at step joints!
				_append_oriented_box_to_st(st_wall, Vector3(c3.x, (top_w + low_w) * 0.5, c3.y), Vector3(pw, top_w - low_w, depth - 0.004), sb, 0.52)
			var ca3 := Vector3(a.x + off.x, ya + 0.27, a.y + off.y)
			var cb3 := Vector3(b.x + off.x, yb + 0.27, b.y + off.y)
			var cbas: Basis = _oriented_span_basis(ca3, cb3)
			# Coping beam: local X along the slope, Y up, Z across (width = parapet + overhang)
			_append_oriented_box_to_st(st_wall, (ca3 + cb3) * 0.5, Vector3(ca3.distance_to(cb3) + 0.08, 0.28, pw + 0.10), cbas, 0.52)

		# 3. Flat carved landing slab past the stair top (covers the plateau rim seamlessly, feet stay flush).
		var land_c: Vector2 = b + fwd * (ChunkData.STAIR_LANDING * 0.5 - 0.05)
		_append_oriented_box_to_st(st_steps, Vector3(land_c.x, yb + 0.04 - 0.6, land_c.y), Vector3((hw + pw) * 2.0, 1.2, ChunkData.STAIR_LANDING + 0.1), sb, 0.55)

		# 4. Newel posts at all 4 ends (solid colliders) + glowing lanterns on top.
		for end_u in [0.0, 1.0]:
			for side2 in [-1.0, 1.0]:
				var np2: Vector2 = a + ab * float(end_u) + right * (float(side2) * (hw + pw * 0.5)) + fwd * (-0.18 if end_u < 0.5 else 0.18)
				var ny: float = lerpf(ya, yb, float(end_u))
				var gyn: float = minf(ny, ChunkData.sample_terrain_y(np2.x, np2.y)) - 0.3
				var top_n: float = ny + 1.05
				_append_oriented_box_to_st(st_wall, Vector3(np2.x, (top_n + gyn) * 0.5, np2.y), Vector3(0.66, top_n - gyn, 0.66), sb, 0.52)
				_append_oriented_box_to_st(st_wall, Vector3(np2.x, top_n + 0.06, np2.y), Vector3(0.80, 0.12, 0.80), sb, 0.52)
				_append_cyl_to_st(st_glow, Vector3(np2.x, top_n + 0.28, np2.y), 0.17, 0.15, 0.30, 6)
				_append_oriented_box_to_st(st_wall, Vector3(np2.x, top_n + 0.50, np2.y), Vector3(0.50, 0.12, 0.50), sb, 0.52)
				ChunkData.add_collider(np2.x, np2.y, 0.40)
				if end_u > 0.5 and side2 > 0.0:
					var tl := OmniLight3D.new()
					tl.position = Vector3(np2.x, top_n + 0.4, np2.y)
					tl.light_color = Color(1.0, 0.78, 0.36)
					tl.light_energy = 1.45
					tl.omni_range = 9.0
					tl.shadow_enabled = false
					holder.add_child(tl)
					lights.append(tl)

	st_steps.generate_normals(); st_steps.generate_tangents()
	var mi_st := MeshInstance3D.new(); mi_st.name = "MountainCarvedStairsMerged"
	mi_st.mesh = st_steps.commit(); mi_st.material_override = _get_sandstone_mat()
	mi_st.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON; holder.add_child(mi_st)

	st_wall.generate_normals(); st_wall.generate_tangents()
	var mi_w := MeshInstance3D.new(); mi_w.name = "MountainStairParapetsMerged"
	mi_w.mesh = st_wall.commit(); mi_w.material_override = _get_sandstone_mat()
	mi_w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON; holder.add_child(mi_w)

	st_glow.generate_normals()
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(1.0, 0.92, 0.62); gm.emission_enabled = true
	gm.emission = Color(1.0, 0.78, 0.32); gm.emission_energy_multiplier = 2.5
	var mi_gl := MeshInstance3D.new(); mi_gl.name = "MountainTrailLanternsGlow"
	mi_gl.mesh = st_glow.commit(); mi_gl.material_override = gm
	mi_gl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; holder.add_child(mi_gl)
	return {"root": holder, "lights": lights}


static func _oriented_span_basis(a3: Vector3, b3: Vector3) -> Basis:
	var x_ax: Vector3 = (b3 - a3).normalized()
	var y_ax: Vector3 = (Vector3.UP - x_ax * x_ax.dot(Vector3.UP)).normalized()
	var z_ax: Vector3 = x_ax.cross(y_ax)
	return Basis(x_ax, y_ax, z_ax)


static func build_wooden_cliff_fence(parent: Node3D, pts_in: Array, register_solid: bool = true) -> Node3D:
	## Sturdy hand-built wooden cliff fence: square posts (<= 1.5m apart) + double timber rails + post caps.
	## Every span is registered as a SOLID NavGrid line (0.44m thick) -> zero walk-through, zero dash tunneling.
	if pts_in.size() < 2:
		return null
	# Simplify near-collinear samples into clean straight spans
	var pts: Array[Vector2] = [pts_in[0] as Vector2]
	for i in range(1, pts_in.size() - 1):
		var pv: Vector2 = pts[pts.size() - 1]
		var cv: Vector2 = pts_in[i] as Vector2
		var nv: Vector2 = pts_in[i + 1] as Vector2
		if (cv - pv).length() < 0.05:
			continue
		if absf((cv - pv).normalized().angle_to((nv - cv).normalized())) > deg_to_rad(7.0):
			pts.append(cv)
	pts.append(pts_in[pts_in.size() - 1] as Vector2)

	var holder := Node3D.new()
	holder.name = "WoodenCliffFence"
	parent.add_child(holder)
	var st_p := SurfaceTool.new(); st_p.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_r := SurfaceTool.new(); st_r.begin(Mesh.PRIMITIVE_TRIANGLES)
	var posts: Array[Vector3] = []
	for i in range(pts.size() - 1):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		if register_solid:
			ChunkData.add_fence_segment(a, b)
		var n: int = maxi(1, int(ceil(a.distance_to(b) / 1.5)))
		for k in range(n):
			var q: Vector2 = a.lerp(b, float(k) / float(n))
			posts.append(Vector3(q.x, ChunkData.sample_walkable_y(q.x, q.y), q.y))
	var last: Vector2 = pts[pts.size() - 1]
	posts.append(Vector3(last.x, ChunkData.sample_walkable_y(last.x, last.y), last.y))

	for pp in posts:
		_append_oriented_box_to_st(st_p, pp + Vector3(0.0, 0.31, 0.0), Vector3(0.16, 1.44, 0.16), Basis(Vector3.UP, 0.35), 0.5)
		_append_oriented_box_to_st(st_p, pp + Vector3(0.0, 1.06, 0.0), Vector3(0.22, 0.07, 0.22), Basis(Vector3.UP, 0.35), 0.5)
	for i in range(posts.size() - 1):
		var a3: Vector3 = posts[i]
		var b3: Vector3 = posts[i + 1]
		var span: float = a3.distance_to(b3)
		if span < 0.05:
			continue
		var bas: Basis = _oriented_span_basis(a3, b3)
		var mid: Vector3 = (a3 + b3) * 0.5
		# Trim rails strictly between post centers (span - 0.04) -> ZERO coplanar Z-fighting at fence posts!
		_append_oriented_box_to_st(st_r, mid + Vector3(0.0, 0.93, 0.0), Vector3(maxf(0.06, span - 0.04), 0.11, 0.09), bas, 0.5)
		_append_oriented_box_to_st(st_r, mid + Vector3(0.0, 0.50, 0.0), Vector3(maxf(0.06, span - 0.04), 0.09, 0.07), bas, 0.5)

	st_p.generate_normals()
	var mp := MeshInstance3D.new(); mp.name = "FencePosts"; mp.mesh = st_p.commit(); mp.material_override = _get_wood_mat(true)
	mp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON; holder.add_child(mp)
	st_r.generate_normals()
	var mr := MeshInstance3D.new(); mr.name = "FenceRails"; mr.mesh = st_r.commit(); mr.material_override = _get_wood_mat(false)
	mr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON; holder.add_child(mr)
	return holder


static func build_sky_viewing_deck(parent: Node3D) -> Dictionary:
	## Cantilevered Wooden Sky Viewing Deck jutting 2.6m PAST the 4m cliff rim of Tier 1 (flush with the plateau top).
	## Individual planks, timber joists, pilings down to the meadow, knee braces & solid railings on all 3 open sides.
	var cen: Vector2 = ChunkData.SKY_DECK_POS
	var hx: float = ChunkData.SKY_DECK_HALF.x
	var hz: float = ChunkData.SKY_DECK_HALF.y
	var deck_y: float = ChunkData.SKY_DECK_Y
	var holder := Node3D.new()
	holder.name = "SkyCliffViewingDeck"
	holder.position = Vector3(cen.x, deck_y, cen.y)
	parent.add_child(holder)

	var st_lt := SurfaceTool.new(); st_lt.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_dk := SurfaceTool.new(); st_dk.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_gl := SurfaceTool.new(); st_gl.begin(Mesh.PRIMITIVE_TRIANGLES)

	# 1. Individual planks (running N-S) with tiny gaps -> reads as a real hand-built deck, no flat slab.
	var n_pl: int = 9
	var pl_w: float = (hx * 2.0) / float(n_pl)
	for i in range(n_pl):
		var px: float = -hx + pl_w * (float(i) + 0.5)
		var jitter: float = (fract_f(float(i) * 0.618) - 0.5) * 0.012
		_append_oriented_box_to_st(st_lt, Vector3(px, -0.07 + jitter, 0.0), Vector3(pl_w - 0.035, 0.14, hz * 2.0), Basis.IDENTITY, 0.6)
	# Timber joists under the planks
	for jx in [-hx + 0.22, 0.0, hx - 0.22]:
		_append_oriented_box_to_st(st_dk, Vector3(jx, -0.24, 0.0), Vector3(0.22, 0.22, hz * 2.0 + 0.1), Basis.IDENTITY)
	_append_oriented_box_to_st(st_dk, Vector3(0.0, -0.24, hz - 0.12), Vector3(hx * 2.0 + 0.1, 0.22, 0.22), Basis.IDENTITY)

	# 2. Pilings from the deck down to the real ground beneath (meadow below the cliff) + diagonal knee braces into the cliff.
	for px2 in [-hx + 0.25, 0.0, hx - 0.25]:
		for pz2 in [hz - 0.25, hz - 1.25]:
			var wx: float = cen.x + px2
			var wz: float = cen.y + pz2
			var gy: float = ChunkData.sample_terrain_y(wx, wz)
			var top_l: float = -0.30
			var bot_l: float = gy - deck_y - 0.25
			if bot_l < top_l - 0.2:
				_append_oriented_box_to_st(st_dk, Vector3(px2, (top_l + bot_l) * 0.5, pz2), Vector3(0.24, top_l - bot_l, 0.24), Basis.IDENTITY)
		var brace_b := Basis.from_euler(Vector3(deg_to_rad(-38.0), 0.0, 0.0))
		_append_oriented_box_to_st(st_dk, Vector3(px2, -1.15, hz - 0.95), Vector3(0.16, 2.0, 0.16), brace_b)

	# 3. Solid railings on West, South (front) & East sides, flowing straight into the Tier 1 wooden cliff fence.
	var w_z0: float = -1.75 - cen.y # starts on the plateau (world z = -1.75) where the cliff fence ends
	var rail_pts_local: Array = [
		Vector3(-hx + 0.1, 0.0, w_z0), Vector3(-hx + 0.1, 0.0, hz - 0.1),
		Vector3(hx - 0.1, 0.0, hz - 0.1), Vector3(hx - 0.1, 0.0, w_z0),
	]
	for ri in range(rail_pts_local.size() - 1):
		var a: Vector3 = rail_pts_local[ri]
		var b: Vector3 = rail_pts_local[ri + 1]
		ChunkData.add_fence_segment(Vector2(cen.x + a.x, cen.y + a.z), Vector2(cen.x + b.x, cen.y + b.z))
		var seg_len: float = a.distance_to(b)
		var n_p: int = maxi(2, int(ceil(seg_len / 1.2)))
		for ki in range(n_p + 1):
			# Skip shared start corner on segments ri > 0 -> ZERO duplicate corner posts/lanterns Z-fighting!
			if ri > 0 and ki == 0:
				continue
			var pp: Vector3 = a.lerp(b, float(ki) / float(n_p))
			var is_corner: bool = (ki == n_p and ri < rail_pts_local.size() - 2)
			var ph: float = 1.48 if is_corner else 1.02
			_append_oriented_box_to_st(st_dk, pp + Vector3(0.0, ph * 0.5 - 0.05, 0.0), Vector3(0.15, ph, 0.15), Basis.IDENTITY)
			if is_corner:
				_append_cyl_to_st(st_gl, pp + Vector3(0.0, 1.56, 0.0), 0.12, 0.10, 0.22, 6)
				_append_oriented_box_to_st(st_dk, pp + Vector3(0.0, 1.72, 0.0), Vector3(0.28, 0.08, 0.28), Basis.IDENTITY)
		var bas: Basis = _oriented_span_basis(a, b)
		_append_oriented_box_to_st(st_dk, (a + b) * 0.5 + Vector3(0.0, 0.92, 0.0), Vector3(maxf(0.1, seg_len - 0.04), 0.11, 0.10), bas)
		_append_oriented_box_to_st(st_dk, (a + b) * 0.5 + Vector3(0.0, 0.50, 0.0), Vector3(maxf(0.1, seg_len - 0.04), 0.09, 0.08), bas)

	st_lt.generate_normals(); st_lt.generate_tangents()
	var mi_lt := MeshInstance3D.new(); mi_lt.name = "SkyDeckPlanks"
	mi_lt.mesh = st_lt.commit(); mi_lt.material_override = _get_wood_mat(false)
	mi_lt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON; holder.add_child(mi_lt)

	st_dk.generate_normals(); st_dk.generate_tangents()
	var mi_dk := MeshInstance3D.new(); mi_dk.name = "SkyDeckTimber"
	mi_dk.mesh = st_dk.commit(); mi_dk.material_override = _get_wood_mat(true)
	mi_dk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON; holder.add_child(mi_dk)

	st_gl.generate_normals()
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(1.0, 0.90, 0.56); gm.emission_enabled = true
	gm.emission = Color(1.0, 0.78, 0.32); gm.emission_energy_multiplier = 2.4
	var mi_gl := MeshInstance3D.new(); mi_gl.mesh = st_gl.commit(); mi_gl.material_override = gm
	mi_gl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; holder.add_child(mi_gl)

	var dl := OmniLight3D.new()
	dl.position = Vector3(0.0, 1.85, hz - 0.4)
	dl.light_color = Color(1.0, 0.80, 0.38)
	dl.light_energy = 1.55
	dl.omni_range = 10.5
	dl.shadow_enabled = false
	holder.add_child(dl)
	return {"root": holder, "lights": [dl]}


static func build_valley_altitude_mist_and_leaves(parent: Node3D) -> Dictionary:
	## 1. Drifting Low-Lying Valley Cloud/Mist Band at y = 2.4m..4.6m (BELOW Terrace 2 6.0m & Summit 9.0m -> instant altitude feel!)
	## 2. Fluttering Crimson Maple Leaves drifting down off the 6m-9m mountain cliffs into the valley below!
	var holder := Node3D.new()
	holder.name = "MountainAltitudeMistAndLeaves"
	parent.add_child(holder)

	# --- 1. Low Valley Cloud/Mist Ribbons (24 GPU-animated translucent cloud puffs hovering below the 6m & 9m cliffs!) ---
	var q_cl := _make_quad_uv(9.5, 4.2, Rect2(0.0, 0.0, 1.0, 1.0), false)
	var sh_cl := Shader.new()
	sh_cl.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;
uniform float u_night_amount = 0.0;
uniform float u_sunset_amount = 0.0;
varying float v_sd;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float sd = fract(sin(dot(o.xz, vec2(19.7, 83.3))) * 43758.5453);
	v_sd = sd;
	VERTEX.x += sin(TIME * (0.18 + sd * 0.12) + sd * 6.28) * 1.85;
	VERTEX.y += cos(TIME * 0.24 + sd * 9.1) * 0.22;
}
void fragment() {
	vec2 d = UV * 2.0 - 1.0;
	float wisp = exp(-(d.x * d.x * 1.9 + d.y * d.y * 3.6));
	float n = 0.65 + 0.35 * sin(UV.x * 9.0 + TIME * 0.35 + v_sd * 12.0) * cos(UV.y * 5.0 - TIME * 0.2);
	float a = wisp * n * 0.19;
	if (a < 0.015) discard;
	vec3 mc_c = mix(vec3(0.92, 0.97, 1.00), vec3(0.98, 0.78, 0.66), u_sunset_amount * 0.55);
	ALBEDO = mix(mc_c, vec3(0.42, 0.56, 0.78), u_night_amount * 0.80);
	ALPHA = a;
}
"""
	var mat_cl := ShaderMaterial.new(); mat_cl.shader = sh_cl
	mat_cl.render_priority = 7
	var mm_cl := MultiMesh.new()
	mm_cl.transform_format = MultiMesh.TRANSFORM_3D
	mm_cl.mesh = q_cl
	mm_cl.instance_count = 24
	var cl_rot := Basis.from_euler(Vector3(deg_to_rad(-28.0), deg_to_rad(45.0), 0.0))
	var rng_c := RandomNumberGenerator.new(); rng_c.seed = 909102
	for i in range(24):
		# Low band hugs the foot of the 4m Tier 1 cliffs; high band drifts below the 8m Tier 2 rim (never on the plateaus' walk height).
		var hi_band: bool = (i % 3 == 0)
		var cx_m: float = rng_c.randf_range(60.0, 76.0) if hi_band else rng_c.randf_range(46.0, 76.0)
		var cz_m: float = rng_c.randf_range(-15.5, -12.0) if hi_band else rng_c.randf_range(-1.0, 6.0)
		var cy_m: float = rng_c.randf_range(5.6, 6.9) if hi_band else rng_c.randf_range(1.6, 3.2)
		var csc: float = rng_c.randf_range(0.82, 1.35)
		mm_cl.set_instance_transform(i, Transform3D(cl_rot.scaled_local(Vector3(csc, csc, 1.0)), Vector3(cx_m, cy_m, cz_m)))
	var mmi_cl := MultiMeshInstance3D.new()
	mmi_cl.name = "ValleyAltitudeMistMM"
	mmi_cl.multimesh = mm_cl
	mmi_cl.material_override = mat_cl
	mmi_cl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(mmi_cl)

	# --- 2. Drifting Crimson-Gold Maple Leaves falling off the 6m-9m mountain cliffs into the valley! ---
	var q_lf := _make_quad_uv(0.28, 0.24, Rect2(0.0, 0.0, 1.0, 1.0), false)
	var sh_lf := Shader.new()
	sh_lf.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;
uniform float u_night_amount = 0.0;
uniform float u_sunset_amount = 0.0;
varying float v_sd;
varying float v_life;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float sd = fract(sin(dot(o.xz, vec2(41.3, 67.1))) * 43758.5453);
	v_sd = sd;
	float life = fract(TIME * (0.09 + sd * 0.06) + sd);
	v_life = life;
	float rot = TIME * (2.6 + sd * 2.0) + sd * 6.28;
	float cr = cos(rot); float sr = sin(rot);
	vec3 p = VERTEX;
	p = vec3(p.x * cr - p.y * sr, p.x * sr + p.y * cr, p.z);
	vec3 drift = vec3(sin(life * 8.0 + sd * 6.28) * 1.4 - life * 2.2, -life * 5.2, life * 2.6 + cos(life * 6.0 + sd * 9.0) * 1.1);
	VERTEX = p + drift;
}
void fragment() {
	vec2 d = UV * 2.0 - 1.0;
	float r = length(d * vec2(1.0, 1.25));
	if (r > 0.92) discard;
	float fade = smoothstep(0.0, 0.14, v_life) * smoothstep(1.0, 0.82, v_life);
	vec3 col = mix(vec3(0.95, 0.30, 0.14), vec3(0.98, 0.68, 0.20), v_sd);
	col = mix(col, col * vec3(1.08, 0.84, 0.72), u_sunset_amount * 0.45);
	col = mix(col, col * vec3(0.38, 0.45, 0.68), u_night_amount * 0.75);
	ALBEDO = col;
	ALPHA = smoothstep(0.92, 0.42, r) * fade * 0.90;
}
"""
	var mat_lf := ShaderMaterial.new(); mat_lf.shader = sh_lf
	mat_lf.render_priority = 8
	var mm_lf := MultiMesh.new()
	mm_lf.transform_format = MultiMesh.TRANSFORM_3D
	mm_lf.mesh = q_lf
	mm_lf.instance_count = 36
	var lf_rot := Basis.from_euler(Vector3(deg_to_rad(-22.0), deg_to_rad(45.0), 0.0))
	for i in range(36):
		var lx: float = rng_c.randf_range(50.0, 74.0)
		var lz: float = rng_c.randf_range(-24.0, -1.0)
		var ly: float = ChunkData.sample_terrain_y(lx, lz) + rng_c.randf_range(2.2, 4.5)
		mm_lf.set_instance_transform(i, Transform3D(lf_rot, Vector3(lx, ly, lz)))
	var mmi_lf := MultiMeshInstance3D.new()
	mmi_lf.name = "MountainMapleLeavesMM"
	mmi_lf.multimesh = mm_lf
	mmi_lf.custom_aabb = AABB(Vector3(44.0, -4.0, -28.0), Vector3(38.0, 18.0, 34.0))
	mmi_lf.material_override = mat_lf
	mmi_lf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(mmi_lf)
	return {"root": holder, "mist_mat": mat_cl, "leaves_mat": mat_lf}


# --- 6 NEW VARIETY SHRUBS & CLIFF VINES + 4 NEW 2-AGE 3D TREE SPECIES + PHASE 2 POLISH LANDMARKS ---

static func build_variety_shrub(parent: Node3D, pos: Vector3, kind: int, sc: float = 1.0, add_col: bool = false) -> void:
	## 6 Lush Hand-Painted Forest Shrubs & Cliff Plants (GPU MultiMesh Batched!):
	##   0=Hibiscus, 1=Alpine Berry Bush, 2=Bird's-Nest Fern, 3=Hanging Yellow Cliff Vine,
	##   4=Dwarf Mountain Bamboo, 5=Pink Mountain Azalea
	const UV6: Array[Rect2] = [
		Rect2(0.0352, 0.0571, 0.2686, 0.3982),
		Rect2(0.3584, 0.0776, 0.2822, 0.3777),
		Rect2(0.6816, 0.0761, 0.2959, 0.3792),
		Rect2(0.0381, 0.5505, 0.2617, 0.4041),
		Rect2(0.3623, 0.5432, 0.2715, 0.4129),
		Rect2(0.6895, 0.5637, 0.2822, 0.3924),
	]
	const SZ6: Array[Vector2] = [
		Vector2(1.78, 1.76), # 0: Tropical Hibiscus
		Vector2(1.84, 1.64), # 1: Alpine Berry Bush
		Vector2(1.72, 1.46), # 2: Bird's-Nest Fern
		Vector2(1.65, 1.70), # 3: Hanging Cliff Vine
		Vector2(1.76, 1.80), # 4: Dwarf Mountain Bamboo
		Vector2(1.88, 1.72), # 5: Pink Mountain Azalea
	]
	var ck: int = clampi(kind, 0, 5)
	var key: String = "shrub6_%d" % ck
	if not _prop_quad_cache.has(key):
		var s2: Vector2 = SZ6[ck]
		_prop_quad_cache[key] = _make_quad_uv(s2.x, s2.y, UV6[ck], true)
	var q: ArrayMesh = _prop_quad_cache[key] as ArrayMesh
	var mat: ShaderMaterial = _get_foliage_card_mat("shrub_variety", 0.075)
	var wp: Vector3 = _to_world_pos(parent, pos)
	if ck != 3:
		wp.y = ChunkData.sample_terrain_y(wp.x, wp.z)
	if add_col:
		ChunkData.add_collider(wp.x, wp.z, 0.46 * sc)
	var h_flp: float = -1.0 if fract_f(sin(wp.x * 19.3 + wp.z * 43.1) * 9123.7) > 0.5 else 1.0
	var b_rot := Basis.from_euler(Vector3(deg_to_rad(-12.0), deg_to_rad(45.0), 0.0))
	_queue_mm(key, q, mat, Transform3D(b_rot.scaled_local(Vector3(sc * h_flp, sc, 1.0)), wp + Vector3(0.0, -0.05, 0.0)))
	if ck != 3:
		_queue_shadow(wp, 1.65 * sc)


static func build_cliff_vine_drape(pos3: Vector3, sc: float = 1.0, flip_x: bool = false) -> void:
	## Cascading Yellow-Blossom Vine draped cleanly against vertical stair walls & mountain rock cliffs (0% Z-fight!).
	var key := "shrub6_3_hang"
	if not _prop_quad_cache.has(key):
		# Non-grounded quad (y centered) so the vine hangs cleanly DOWNWARD from its anchor along cliff rims & stair sides!
		_prop_quad_cache[key] = _make_quad_uv(1.75, 1.82, Rect2(0.0381, 0.5505, 0.2617, 0.4041), false)
	var q: ArrayMesh = _prop_quad_cache[key] as ArrayMesh
	var mat: ShaderMaterial = _get_foliage_card_mat("shrub_variety", 0.045)
	var b_rot := Basis.from_euler(Vector3(deg_to_rad(-8.0), deg_to_rad(45.0), 0.0))
	var flp: float = -1.0 if flip_x else 1.0
	var cam_off := Vector3(0.707, 0.0, 0.707) * 0.22
	_queue_mm(key, q, mat, Transform3D(b_rot.scaled_local(Vector3(sc * flp, sc, 1.0)), pos3 + cam_off))


static func build_pink_tabebuia_tree(parent: Node3D, pos: Vector3, is_mature: bool = true, sc: float = 1.0, yaw_deg: float = 0.0) -> Node3D:
	## New Species 1: Pink Tabebuia / Mountain Sakura (Mature + Mid-Growth) — silver-birch 3D trunk + billowing pink crown!
	var wp: Vector3 = _to_world_pos(parent, pos)
	wp.y = ChunkData.sample_terrain_y(wp.x, wp.z)
	var eff_sc: float = sc * (1.0 if is_mature else 0.64)
	var holder := Node3D.new(); holder.position = wp; parent.add_child(holder)
	ChunkData.add_collider(wp.x, wp.z, 0.48 * eff_sc)
	_queue_shadow(wp, 3.55 * eff_sc)

	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var yr: float = deg_to_rad(yaw_deg)
	var lean := Vector3(cos(yr), 0.0, sin(yr))
	var h: float = 3.95 * eff_sc
	var pts: Array[Vector3] = [
		Vector3(0.0, -0.50 * eff_sc, 0.0),
		lean * (0.20 * eff_sc) + Vector3(0.0, h * 0.45, 0.0),
		lean * (0.48 * eff_sc) + Vector3(0.0, h, 0.0),
	]
	_append_curved_branch(st, pts, [0.36 * eff_sc, 0.24 * eff_sc, 0.13 * eff_sc], 8, 0.88)
	_append_curved_branch(st, [pts[1], pts[1] - lean * (0.82 * eff_sc) + Vector3(0.0, 1.45 * eff_sc, 0.18 * eff_sc)], [0.18 * eff_sc, 0.09 * eff_sc], 6, 0.92)
	st.generate_normals()
	var tmi := MeshInstance3D.new(); tmi.mesh = st.commit(); tmi.material_override = _get_bark_style_mat(1) # Silver Birch bark!
	tmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON; holder.add_child(tmi)

	var top_w: Vector3 = wp + pts[2]
	_add_tight_occluder(wp + Vector3(0.0, h * 0.45, 0.0), Vector3(0.38 * eff_sc, h * 0.42, 0.38 * eff_sc))
	_add_tight_occluder(top_w + Vector3(0.0, 0.65 * eff_sc, 0.0), Vector3(1.75 * eff_sc, 1.35 * eff_sc, 1.75 * eff_sc))

	var key := "new_tree_sakura"
	if not _prop_quad_cache.has(key):
		_prop_quad_cache[key] = _make_quad_uv(5.10, 3.68, Rect2(0.0498, 0.0977, 0.4238, 0.3066), false)
	var q_c: ArrayMesh = _prop_quad_cache[key] as ArrayMesh
	var mat_v: ShaderMaterial = _get_foliage_card_mat("new_trees", 0.095)
	var cam_fwd := Vector3(0.707, 0.0, 0.707)
	var b_rot := Basis.from_euler(Vector3(deg_to_rad(-18.0), deg_to_rad(45.0), 0.0))
	for li in range(2):
		var flp: float = 1.0 if li == 0 else -1.0
		var lsc: float = (1.02 if li == 0 else 0.82) * eff_sc
		var lp: Vector3 = top_w + cam_fwd * ((0.30 if li == 0 else -0.26) * eff_sc) + Vector3(0.0, (0.58 if li == 0 else 0.98) * eff_sc, 0.0)
		var sh_m: int = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if (is_mature and li == 0) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_queue_mm(key + ("_sh" if (is_mature and li == 0) else ""), q_c, mat_v, Transform3D(b_rot.scaled_local(Vector3(lsc * flp, lsc, 1.0)), lp), sh_m)
	return holder


static func build_golden_shower_tree(parent: Node3D, pos: Vector3, is_mature: bool = true, sc: float = 1.0, yaw_deg: float = 0.0) -> Node3D:
	## New Species 2: Golden Shower / Ratchaphruek (ต้นราชพฤกษ์ดอกคูนทอง — Mature + Mid-Growth)!
	var wp: Vector3 = _to_world_pos(parent, pos)
	wp.y = ChunkData.sample_terrain_y(wp.x, wp.z)
	var eff_sc: float = sc * (1.0 if is_mature else 0.64)
	var holder := Node3D.new(); holder.position = wp; parent.add_child(holder)
	ChunkData.add_collider(wp.x, wp.z, 0.48 * eff_sc)
	_queue_shadow(wp, 3.55 * eff_sc)

	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var yr: float = deg_to_rad(yaw_deg)
	var lean := Vector3(cos(yr), 0.0, sin(yr))
	var h: float = 3.85 * eff_sc
	var pts: Array[Vector3] = [
		Vector3(0.0, -0.50 * eff_sc, 0.0),
		lean * (0.24 * eff_sc) + Vector3(0.0, h * 0.44, 0.0),
		lean * (0.50 * eff_sc) + Vector3(0.0, h, 0.0),
	]
	_append_curved_branch(st, pts, [0.38 * eff_sc, 0.25 * eff_sc, 0.14 * eff_sc], 8, 0.85)
	_append_curved_branch(st, [pts[1], pts[1] - lean * (0.85 * eff_sc) + Vector3(0.0, 1.40 * eff_sc, -0.15 * eff_sc)], [0.18 * eff_sc, 0.09 * eff_sc], 6, 0.90)
	st.generate_normals()
	var tmi := MeshInstance3D.new(); tmi.mesh = st.commit(); tmi.material_override = _get_bark_style_mat(0) # Warm Soft bark!
	tmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON; holder.add_child(tmi)

	var top_w: Vector3 = wp + pts[2]
	_add_tight_occluder(wp + Vector3(0.0, h * 0.45, 0.0), Vector3(0.38 * eff_sc, h * 0.42, 0.38 * eff_sc))
	_add_tight_occluder(top_w + Vector3(0.0, 0.55 * eff_sc, 0.0), Vector3(1.70 * eff_sc, 1.45 * eff_sc, 1.70 * eff_sc))

	var key := "new_tree_ratchaphruek"
	if not _prop_quad_cache.has(key):
		_prop_quad_cache[key] = _make_quad_uv(5.05, 4.02, Rect2(0.5264, 0.0986, 0.4189, 0.3350), false)
	var q_c: ArrayMesh = _prop_quad_cache[key] as ArrayMesh
	var mat_v: ShaderMaterial = _get_foliage_card_mat("new_trees", 0.105)
	var cam_fwd := Vector3(0.707, 0.0, 0.707)
	var b_rot := Basis.from_euler(Vector3(deg_to_rad(-18.0), deg_to_rad(45.0), 0.0))
	for li in range(2):
		var flp: float = 1.0 if li == 0 else -1.0
		var lsc: float = (1.02 if li == 0 else 0.82) * eff_sc
		var lp: Vector3 = top_w + cam_fwd * ((0.30 if li == 0 else -0.26) * eff_sc) + Vector3(0.0, (0.48 if li == 0 else 0.92) * eff_sc, 0.0)
		var sh_m: int = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if (is_mature and li == 0) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_queue_mm(key + ("_sh" if (is_mature and li == 0) else ""), q_c, mat_v, Transform3D(b_rot.scaled_local(Vector3(lsc * flp, lsc, 1.0)), lp), sh_m)
	return holder


static func build_rain_tree_umbrella(parent: Node3D, pos: Vector3, is_mature: bool = true, sc: float = 1.0, yaw_deg: float = 0.0) -> Node3D:
	## New Species 3: Broad Umbrella Rain Tree (ต้นจามจุรีทรงร่มแผ่กว้าง — Mature + Mid-Growth)!
	var wp: Vector3 = _to_world_pos(parent, pos)
	wp.y = ChunkData.sample_terrain_y(wp.x, wp.z)
	var eff_sc: float = sc * (1.0 if is_mature else 0.62)
	var holder := Node3D.new(); holder.position = wp; parent.add_child(holder)
	ChunkData.add_collider(wp.x, wp.z, 0.56 * eff_sc)
	_queue_shadow(wp, 4.35 * eff_sc)

	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var yr: float = deg_to_rad(yaw_deg)
	var lean := Vector3(cos(yr), 0.0, sin(yr))
	var perp := Vector3(-sin(yr), 0.0, cos(yr))
	var h: float = 3.80 * eff_sc
	var pts: Array[Vector3] = [
		Vector3(0.0, -0.55 * eff_sc, 0.0),
		lean * (0.14 * eff_sc) + Vector3(0.0, h * 0.45, 0.0),
		lean * (0.28 * eff_sc) + Vector3(0.0, h * 0.92, 0.0),
	]
	_append_curved_branch(st, pts, [0.46 * eff_sc, 0.32 * eff_sc, 0.18 * eff_sc], 8, 0.80)
	_append_curved_branch(st, [pts[1], pts[1] + perp * (1.15 * eff_sc) + Vector3(0.0, 1.55 * eff_sc, 0.0)], [0.22 * eff_sc, 0.10 * eff_sc], 6, 0.85)
	_append_curved_branch(st, [pts[1], pts[1] - perp * (1.05 * eff_sc) + Vector3(0.0, 1.48 * eff_sc, 0.0)], [0.22 * eff_sc, 0.10 * eff_sc], 6, 0.85)
	st.generate_normals()
	var tmi := MeshInstance3D.new(); tmi.mesh = st.commit(); tmi.material_override = _get_bark_style_mat(3) # Ancient Mossy Bark!
	tmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON; holder.add_child(tmi)

	var top_w: Vector3 = wp + pts[2]
	_add_tight_occluder(wp + Vector3(0.0, h * 0.42, 0.0), Vector3(0.46 * eff_sc, h * 0.40, 0.46 * eff_sc))
	_add_tight_occluder(top_w + Vector3(0.0, 0.65 * eff_sc, 0.0), Vector3(2.10 * eff_sc, 1.25 * eff_sc, 2.10 * eff_sc))

	var key := "new_tree_raintree"
	if not _prop_quad_cache.has(key):
		_prop_quad_cache[key] = _make_quad_uv(6.10, 3.55, Rect2(0.0410, 0.5977, 0.4453, 0.2578), false)
	var q_c: ArrayMesh = _prop_quad_cache[key] as ArrayMesh
	var mat_v: ShaderMaterial = _get_foliage_card_mat("new_trees", 0.085)
	var cam_fwd := Vector3(0.707, 0.0, 0.707)
	var b_rot := Basis.from_euler(Vector3(deg_to_rad(-18.0), deg_to_rad(45.0), 0.0))
	for li in range(2):
		var flp: float = 1.0 if li == 0 else -1.0
		var lsc: float = (1.04 if li == 0 else 0.84) * eff_sc
		var lp: Vector3 = top_w + cam_fwd * ((0.32 if li == 0 else -0.28) * eff_sc) + Vector3(0.0, (0.52 if li == 0 else 0.96) * eff_sc, 0.0)
		var sh_m: int = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if (is_mature and li == 0) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_queue_mm(key + ("_sh" if (is_mature and li == 0) else ""), q_c, mat_v, Transform3D(b_rot.scaled_local(Vector3(lsc * flp, lsc, 1.0)), lp), sh_m)
	return holder


static func build_highland_cypress_tree(parent: Node3D, pos: Vector3, is_mature: bool = true, sc: float = 1.0, yaw_deg: float = 0.0) -> Node3D:
	## New Species 4: Slender Highland Cypress Spire (ต้นสนไซเปรสยอดแหลม — Mature + Mid-Growth)!
	var wp: Vector3 = _to_world_pos(parent, pos)
	wp.y = ChunkData.sample_terrain_y(wp.x, wp.z)
	var eff_sc: float = sc * (1.0 if is_mature else 0.64)
	var holder := Node3D.new(); holder.position = wp; parent.add_child(holder)
	ChunkData.add_collider(wp.x, wp.z, 0.46 * eff_sc)
	_queue_shadow(wp, 2.55 * eff_sc)

	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h: float = 6.20 * eff_sc
	var pts: Array[Vector3] = [
		Vector3(0.0, -0.60 * eff_sc, 0.0),
		Vector3(0.03 * eff_sc, h * 0.24, -0.02 * eff_sc),
		Vector3(0.0, h * 0.46, 0.0),
	]
	_append_curved_branch(st, pts, [0.34 * eff_sc, 0.22 * eff_sc, 0.10 * eff_sc], 7, 0.72)
	st.generate_normals()
	var tmi := MeshInstance3D.new(); tmi.mesh = st.commit(); tmi.material_override = _get_bark_style_mat(0)
	tmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON; holder.add_child(tmi)

	_add_tight_occluder(wp + Vector3(0.0, h * 0.48, 0.0), Vector3(0.85 * eff_sc, h * 0.45, 0.85 * eff_sc))

	var key := "new_tree_cypress"
	if not _prop_quad_cache.has(key):
		_prop_quad_cache[key] = _make_quad_uv(3.15, 5.65, Rect2(0.6367, 0.5303, 0.2031, 0.3594), false)
	var q_c: ArrayMesh = _prop_quad_cache[key] as ArrayMesh
	var mat_v: ShaderMaterial = _get_foliage_card_mat("new_trees", 0.065)
	var cam_fwd := Vector3(0.707, 0.0, 0.707)
	var b_rot := Basis.from_euler(Vector3(deg_to_rad(-18.0), deg_to_rad(45.0), 0.0))
	var flp: float = -1.0 if yaw_deg < 0.0 else 1.0
	var lp: Vector3 = wp + Vector3(0.0, h * 0.54, 0.0) + cam_fwd * (0.34 * eff_sc)
	var sh_m: int = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if is_mature else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_queue_mm(key + ("_sh" if is_mature else ""), q_c, mat_v, Transform3D(b_rot.scaled_local(Vector3(eff_sc * flp, eff_sc, 1.0)), lp), sh_m)
	return holder


static func build_sky_deck_spyglass(parent: Node3D) -> Node3D:
	## Brass Scenic Explorer Spyglass mounted cleanly at the Sky Viewing Deck front rail -> press [E] for Panorama View!
	var cen: Vector2 = ChunkData.SKY_DECK_POS
	var pos := Vector3(cen.x + 1.15, ChunkData.SKY_DECK_Y, cen.y + ChunkData.SKY_DECK_HALF.y - 0.38)
	var holder := Node3D.new()
	holder.name = "SkyDeckBrassSpyglass"
	holder.position = pos
	parent.add_child(holder)

	var st_ir := SurfaceTool.new(); st_ir.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_br := SurfaceTool.new(); st_br.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Sturdy cast-iron pedestal base + upright stand
	_append_cyl_to_st(st_ir, Vector3(0.0, 0.06, 0.0), 0.20, 0.24, 0.12, 8)
	_append_cyl_to_st(st_ir, Vector3(0.0, 0.62, 0.0), 0.06, 0.08, 1.08, 8)
	_append_oriented_box_to_st(st_ir, Vector3(0.0, 1.18, 0.0), Vector3(0.14, 0.12, 0.14), Basis.IDENTITY)
	# Gleaming brass telescope barrel aimed SW-South across the Waterfall, Arched Bridge & Emerald Bay!
	var aim_b := Basis.from_euler(Vector3(deg_to_rad(14.0), deg_to_rad(-32.0), 0.0))
	var b_cyl := aim_b * Basis(Vector3.RIGHT, PI * 0.5)
	_append_cyl_to_st(st_br, Vector3(0.0, 1.24, 0.0) + aim_b * Vector3(0.0, 0.0, 0.12), 0.095, 0.065, 0.72, 10, b_cyl)
	_append_cyl_to_st(st_br, Vector3(0.0, 1.24, 0.0) + aim_b * Vector3(0.0, 0.0, 0.46), 0.115, 0.105, 0.14, 10, b_cyl)
	_append_cyl_to_st(st_br, Vector3(0.0, 1.24, 0.0) + aim_b * Vector3(0.0, 0.0, -0.28), 0.048, 0.056, 0.18, 8, b_cyl)

	st_ir.generate_normals()
	var mi_ir := MeshInstance3D.new(); mi_ir.mesh = st_ir.commit(); mi_ir.material_override = _get_iron_mat()
	mi_ir.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON; holder.add_child(mi_ir)

	st_br.generate_normals()
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(0.92, 0.72, 0.28)
	bm.metallic = 0.78
	bm.roughness = 0.26
	var mi_br := MeshInstance3D.new(); mi_br.mesh = st_br.commit(); mi_br.material_override = bm
	mi_br.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON; holder.add_child(mi_br)
	ChunkData.add_collider(pos.x, pos.z, 0.28)
	return holder


static func build_mountain_polish_landmarks(parent: Node3D) -> Dictionary:
	## Phase 2 AAA Architectural & Storytelling Dressing (100% outside combat lanes, ZERO NavGrid/walk interference!):
	##   1. Carved Stone Pilaster Buttresses & Hanging Yellow Cliff Vines breaking up the tall vertical Stair A & B masonry!
	##   2. Twin Wind-Fluttering Explorer Banners flanking Stair B entry!
	##   3. Tier 2 Ancient Cavern Forecourt: Carved Rune Floor Ring + Explorer Supply Crates + Glowing Rune Crystals!
	var holder := Node3D.new()
	holder.name = "MountainPolishLandmarks"
	parent.add_child(holder)

	var st_st := SurfaceTool.new(); st_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_wd := SurfaceTool.new(); st_wd.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_cr := SurfaceTool.new(); st_cr.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_rn := SurfaceTool.new(); st_rn.begin(Mesh.PRIMITIVE_TRIANGLES)

	# 1. Carved Stone Pilaster Buttresses along exposed South face of Stair A (z = -1.95) & East face of Stair B (x = 74.05)
	for bx in [53.2, 55.4, 57.5]:
		var ry: float = lerpf(0.0, ChunkData.TIER1_Y, clampf((bx - 51.4) / 7.3, 0.0, 1.0)) + 0.18
		var gy: float = ChunkData.sample_terrain_y(bx, -1.70) - 0.35
		var bh: float = maxf(0.8, ry - gy)
		_append_oriented_box_to_st(st_st, Vector3(bx, gy + bh * 0.5, -1.80), Vector3(0.58, bh, 0.42), Basis.IDENTITY, 0.52)
		_append_oriented_box_to_st(st_st, Vector3(bx, gy + 0.42, -1.56), Vector3(0.76, 0.84, 0.50), Basis.IDENTITY, 0.52)
		ChunkData.add_collider(bx, -1.62, 0.42)
	for bz in [-11.2, -13.3, -15.4]:
		var ry2: float = lerpf(ChunkData.TIER1_Y, ChunkData.TIER2_Y, clampf((-9.4 - bz) / 7.4, 0.0, 1.0)) + 0.18
		var gy2: float = ChunkData.sample_terrain_y(74.20, bz) - 0.35
		var bh2: float = maxf(0.8, ry2 - gy2)
		_append_oriented_box_to_st(st_st, Vector3(74.12, gy2 + bh2 * 0.5, bz), Vector3(0.42, bh2, 0.58), Basis.IDENTITY, 0.52)
		_append_oriented_box_to_st(st_st, Vector3(74.34, gy2 + 0.42, bz), Vector3(0.50, 0.84, 0.76), Basis.IDENTITY, 0.52)

	# 2. Hanging Yellow-Blossom Cliff Vines draped naturally over Stair A/B sides & the 4m/8m rock cliffs!
	for vd in [
		[Vector3(54.2, 1.65, -1.58), 0.92, false],
		[Vector3(56.6, 2.75, -1.58), 1.04, true],
		[Vector3(74.38, 5.10, -11.9), 0.96, false],
		[Vector3(74.38, 6.45, -14.4), 1.05, true],
		[Vector3(60.8, 3.10, -1.05), 0.98, false],
		[Vector3(70.5, 3.15, -1.10), 1.02, true],
		[Vector3(73.8, 3.05, -5.20), 0.94, false],
		[Vector3(65.0, 7.15, -16.00), 1.06, false], # Center Tier 2 cliff rim between Twin Stairs C & B!
		[Vector3(67.6, 7.15, -16.05), 0.96, true],
		[Vector3(59.0, 3.35, -1.55), 0.98, false], # Anchored cleanly to Tier 1 SW cliff rim (0% floating mid-cliff!)
		[Vector3(58.4, 7.20, -16.10), 0.96, true], # Anchored cleanly to expanded Tier 2 SW cliff rim west of Stair C!
	]:
		build_cliff_vine_drape(vd[0] as Vector3, float(vd[1]), bool(vd[2]))

	# 3. Tier 2 Ancient Cavern Forecourt Carved Stone Rune Ring (subtle inlaid gold-sandstone segments -> blends naturally!)
	var rc := ChunkData.SUMMIT_PLAZA_POS + Vector2(0.0, 0.4)
	var ry_p: float = ChunkData.TIER2_Y + 0.018
	var n_seg: int = 16
	for i in range(n_seg):
		var a0: float = float(i) / float(n_seg) * TAU
		var a1: float = float(i + 1) / float(n_seg) * TAU
		var am: float = (a0 + a1) * 0.5
		var p_m := Vector3(rc.x + cos(am) * 2.45, ry_p, rc.y + sin(am) * 2.45)
		var rb := Basis(Vector3.UP, -am)
		_append_oriented_box_to_st(st_rn, p_m, Vector3(0.20, 0.022, 0.62), rb)

	# 4. Glowing Amber-Cyan Rune Crystals embedded cleanly into cliff edges flanking the Ancient Cavern!
	for cr_cfg in [
		[Vector3(66.1, ChunkData.TIER2_Y + 0.0, -26.3), 1.05, 18.0],
		[Vector3(65.6, ChunkData.TIER2_Y + 0.0, -25.9), 0.68, -28.0],
		[Vector3(74.2, ChunkData.TIER2_Y + 0.0, -25.8), 1.00, -15.0],
		[Vector3(74.6, ChunkData.TIER2_Y + 0.0, -25.0), 0.66, 22.0],
		[Vector3(58.6, ChunkData.TIER2_Y + 0.0, -17.4), 0.84, 12.0],
	]:
		var cp3: Vector3 = cr_cfg[0] as Vector3
		var csc: float = float(cr_cfg[1])
		var cyaw: float = deg_to_rad(float(cr_cfg[2]))
		var cb1 := Basis.from_euler(Vector3(deg_to_rad(10.0), cyaw, deg_to_rad(-8.0)))
		var cb2 := Basis.from_euler(Vector3(deg_to_rad(-14.0), cyaw + 1.1, deg_to_rad(14.0)))
		_append_cyl_to_st(st_cr, cp3 + Vector3(0.0, 0.62 * csc, 0.0), 0.02, 0.24 * csc, 1.32 * csc, 6, cb1)
		_append_cyl_to_st(st_cr, cp3 + Vector3(0.24 * csc, 0.42 * csc, 0.14 * csc), 0.02, 0.17 * csc, 0.88 * csc, 6, cb2)
		ChunkData.add_collider(cp3.x, cp3.z, 0.42 * csc)

	# 5. Master Kin's Explorer Supply Crates & Lantern Box tucked neatly beside the NW cavern rock (zero path blocking!)
	var cr_p := Vector2(64.6, -24.8)
	var cr_y: float = ChunkData.TIER2_Y
	_append_oriented_box_to_st(st_wd, Vector3(cr_p.x, cr_y + 0.36, cr_p.y), Vector3(0.76, 0.72, 0.76), Basis(Vector3.UP, deg_to_rad(18.0)), 0.55)
	_append_oriented_box_to_st(st_wd, Vector3(cr_p.x + 0.72, cr_y + 0.28, cr_p.y - 0.18), Vector3(0.58, 0.56, 0.58), Basis(Vector3.UP, deg_to_rad(-12.0)), 0.55)
	_append_oriented_box_to_st(st_wd, Vector3(cr_p.x + 0.10, cr_y + 0.94, cr_p.y - 0.04), Vector3(0.48, 0.46, 0.48), Basis(Vector3.UP, deg_to_rad(32.0)), 0.55)
	ChunkData.add_collider(cr_p.x + 0.28, cr_p.y - 0.06, 0.78)

	# 6. Twin Wind-Fluttering Crimson-Gold Explorer Pennant Banners beside Stair B entry (anchored outside the stairs!)
	var sh_bn := Shader.new()
	sh_bn.code = """
shader_type spatial;
render_mode cull_disabled, specular_disabled;
void vertex() {
	float w = smoothstep(0.05, 1.0, UV.x);
	VERTEX.z += sin(TIME * 3.8 + UV.x * 5.2 + MODEL_MATRIX[3].x) * 0.14 * w;
	VERTEX.y += cos(TIME * 2.9 + UV.x * 4.0) * 0.04 * w;
}
void fragment() {
	vec3 red = vec3(0.82, 0.18, 0.14);
	vec3 gold = vec3(0.96, 0.78, 0.26);
	float border = step(UV.y, 0.14) + step(0.86, UV.y);
	float stripe = step(abs(UV.y - 0.5), 0.10) * step(0.18, UV.x) * step(UV.x, 0.72);
	float tail = smoothstep(0.76, 1.0, UV.x) * (1.0 - abs(UV.y - 0.5) * 2.0);
	if (tail > 0.48) discard;
	ALBEDO = mix(red, gold, clamp(border + stripe, 0.0, 1.0));
	ROUGHNESS = 0.85;
}
"""
	var mat_bn := ShaderMaterial.new(); mat_bn.shader = sh_bn
	var q_bn := _make_quad_uv(1.15, 0.58, Rect2(0.0, 0.0, 1.0, 1.0), false)
	# Twin Banners cleanly framing West Stair C (64.4, -9.2) & East Stair B (73.6, -8.2) inside TIER1_POLY!
	for bp2 in [Vector2(64.4, -9.2), Vector2(73.6, -8.2)]:
		var bpy: float = ChunkData.TIER1_Y
		_append_cyl_to_st(st_wd, Vector3(bp2.x, bpy + 1.48, bp2.y), 0.055, 0.075, 2.96, 6)
		_append_cyl_to_st(st_st, Vector3(bp2.x, bpy + 0.18, bp2.y), 0.22, 0.26, 0.36, 6)
		var bmi := MeshInstance3D.new()
		bmi.mesh = q_bn
		bmi.position = Vector3(bp2.x + 0.56, bpy + 2.52, bp2.y)
		bmi.rotation_degrees.y = -20.0
		bmi.material_override = mat_bn
		bmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(bmi)
		ChunkData.add_collider(bp2.x, bp2.y, 0.30)

	st_st.generate_normals(); st_st.generate_tangents()
	var mi_st := MeshInstance3D.new(); mi_st.mesh = st_st.commit(); mi_st.material_override = _get_sandstone_mat()
	mi_st.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON; holder.add_child(mi_st)

	st_wd.generate_normals(); st_wd.generate_tangents()
	var mi_wd := MeshInstance3D.new(); mi_wd.mesh = st_wd.commit(); mi_wd.material_override = _get_wood_mat(true)
	mi_wd.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON; holder.add_child(mi_wd)

	st_cr.generate_normals()
	var cm := StandardMaterial3D.new()
	# Unified 60-30-10 Ancient Cavern Accent: Warm Molten Amber-Topaz (harmonizes with Cavern torches, gold runes & UI!)
	cm.albedo_color = Color(1.00, 0.74, 0.32)
	cm.emission_enabled = true
	cm.emission = Color(1.00, 0.62, 0.18)
	cm.emission_energy_multiplier = 1.65
	cm.roughness = 0.24
	var mi_cr := MeshInstance3D.new(); mi_cr.mesh = st_cr.commit(); mi_cr.material_override = cm
	mi_cr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; holder.add_child(mi_cr)

	st_rn.generate_normals()
	var rm := StandardMaterial3D.new()
	rm.albedo_color = Color(0.84, 0.72, 0.46)
	rm.emission_enabled = true
	rm.emission = Color(0.88, 0.68, 0.28)
	rm.emission_energy_multiplier = 0.42
	rm.roughness = 0.72
	var mi_rn := MeshInstance3D.new(); mi_rn.mesh = st_rn.commit(); mi_rn.material_override = rm
	mi_rn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; holder.add_child(mi_rn)
	return {"root": holder}


static func build_part1_battle_arenas(parent: Node3D) -> Dictionary:
	## 10-Player Ranged-Friendly Open Battleground Architecture for Part 1 (Phase-2 Polish, ZERO cramped pens!):
	##   1. Continuous 38m x 16m Northern Battlefield (Dark Jungle <-> North Bonsai Glade <-> East Sunlit Glade):
	##      - Back-edge Wooden Fence ONLY along the north backdrop (z = -20.6) -> wide open 30m+ kiting lanes!
	##      - 3 Tactical Cover / Wall-Slam Pillars spaced 10-17m apart + Warm Stone Lanterns & Fluttering Banners!
	##   2. Dark Jungle Temple Sanctuary: segmented violet rune ring + mossy rock-based purple crystals (balanced glow!)
	##   3. Emerald Lagoon Coastal Battle Cove: clean wooden shoreline balustrade sealing the SW dead corner + harbor lanterns!
	##   4. Rustic Trail Guardrail beside East Ford Spur marking the scenic meadow edge below Sky Deck!
	var holder := Node3D.new()
	holder.name = "Part1PvPBattleArenas"
	parent.add_child(holder)

	var st_st := SurfaceTool.new(); st_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_wd := SurfaceTool.new(); st_wd.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_gl := SurfaceTool.new(); st_gl.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_pr := SurfaceTool.new(); st_pr.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_rn := SurfaceTool.new(); st_rn.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lights: Array[OmniLight3D] = []

	# === 1. GRAND 38m NORTHERN BATTLEFIELD BACKDROP (North Fence + 3 Lantern Piers + Banners + 1 Tactical Cover Pillar) ===
	var my: float = ChunkData.MEADOW_ARENA_Y
	# Back-edge wooden fence ONLY along the far north rim (z = -20.55) + short east corner return (0% side boxing!)
	build_wooden_cliff_fence(holder, [Vector2(-8.2, -20.55), Vector2(1.0, -20.55), Vector2(10.5, -20.55), Vector2(21.2, -20.55), Vector2(21.2, -17.0)])
	for lx in [-3.2, 6.2, 16.8]:
		var pz: float = -20.15
		_append_oriented_box_to_st(st_st, Vector3(lx, my + 0.25, pz), Vector3(0.68, 0.78, 0.68), Basis.IDENTITY, 0.52)
		_append_oriented_box_to_st(st_st, Vector3(lx, my + 0.72, pz), Vector3(0.80, 0.12, 0.80), Basis.IDENTITY, 0.52)
		_append_cyl_to_st(st_gl, Vector3(lx, my + 0.94, pz), 0.16, 0.14, 0.28, 6)
		_append_oriented_box_to_st(st_st, Vector3(lx, my + 1.14, pz), Vector3(0.50, 0.12, 0.50), Basis.IDENTITY, 0.52)
		ChunkData.add_collider(lx, pz, 0.40)
		var tl := OmniLight3D.new()
		tl.position = Vector3(lx, my + 1.08, pz)
		tl.light_color = Color(1.0, 0.82, 0.42)
		tl.light_energy = 1.30
		tl.omni_range = 10.0
		tl.shadow_enabled = false
		holder.add_child(tl)
		lights.append(tl)

	# 1 Sculptural Ancient Ruin Cover Pillar between North Glade & East Glade (tactical PvP cover & Wall Slam, wide 15m lanes!)
	var cp_m := Vector2(7.8, -14.8)
	var pb_m := Basis(Vector3.UP, deg_to_rad(18.0))
	_append_oriented_box_to_st(st_st, Vector3(cp_m.x, my + 0.22, cp_m.y), Vector3(1.14, 0.44, 1.14), pb_m, 0.50)
	_append_cyl_to_st(st_st, Vector3(cp_m.x, my + 1.44, cp_m.y), 0.36, 0.42, 2.00, 8)
	_append_oriented_box_to_st(st_st, Vector3(cp_m.x + 0.12, my + 2.48, cp_m.y - 0.08), Vector3(0.70, 0.22, 0.58), pb_m * Basis(Vector3.RIGHT, 0.20), 0.50)
	ChunkData.add_collider(cp_m.x, cp_m.y, 0.66)
	_add_tight_occluder(Vector3(cp_m.x, my + 1.25, cp_m.y), Vector3(0.55, 1.15, 0.55))

	# Twin Wind-Fluttering Emerald-Gold Banners along the Northern Battlefield Backdrop!
	var sh_bn1 := Shader.new()
	sh_bn1.code = """
shader_type spatial;
render_mode cull_disabled, specular_disabled;
void vertex() {
	float w = smoothstep(0.05, 1.0, UV.x);
	VERTEX.z += sin(TIME * 3.5 + UV.x * 5.0 + MODEL_MATRIX[3].x) * 0.14 * w;
	VERTEX.y += cos(TIME * 2.6 + UV.x * 3.8) * 0.04 * w;
}
void fragment() {
	vec3 emr = vec3(0.14, 0.54, 0.36);
	vec3 gld = vec3(0.96, 0.80, 0.30);
	float border = step(UV.y, 0.14) + step(0.86, UV.y);
	float stripe = step(abs(UV.y - 0.5), 0.10) * step(0.16, UV.x) * step(UV.x, 0.72);
	float tail = smoothstep(0.76, 1.0, UV.x) * (1.0 - abs(UV.y - 0.5) * 2.0);
	if (tail > 0.48) discard;
	ALBEDO = mix(emr, gld, clamp(border + stripe, 0.0, 1.0));
	ROUGHNESS = 0.85;
}
"""
	var mat_bn1 := ShaderMaterial.new(); mat_bn1.shader = sh_bn1
	var q_bn1 := _make_quad_uv(1.12, 0.58, Rect2(0.0, 0.0, 1.0, 1.0), false)
	for bp_m in [Vector2(1.2, -19.9), Vector2(19.8, -19.9)]:
		_append_cyl_to_st(st_wd, Vector3(bp_m.x, my + 1.48, bp_m.y), 0.055, 0.075, 2.96, 6)
		_append_cyl_to_st(st_st, Vector3(bp_m.x, my + 0.18, bp_m.y), 0.22, 0.26, 0.36, 6)
		var bmi := MeshInstance3D.new()
		bmi.mesh = q_bn1
		bmi.position = Vector3(bp_m.x + 0.55, my + 2.52, bp_m.y)
		bmi.rotation_degrees.y = -20.0
		bmi.material_override = mat_bn1
		bmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(bmi)
		ChunkData.add_collider(bp_m.x, bp_m.y, 0.30)

	# === 2. DARK JUNGLE TEMPLE SANCTUARY ARENA (-13.4, -9.2, y = +0.26m) ===
	var jc: Vector2 = ChunkData.JUNGLE_ARENA_POS
	var jy: float = ChunkData.JUNGLE_ARENA_Y
	for i in range(16):
		var am: float = (float(i) + 0.5) / 16.0 * TAU
		var pm := Vector3(jc.x + cos(am) * 3.35, jy + 0.018, jc.y + sin(am) * 3.35)
		_append_oriented_box_to_st(st_rn, pm, Vector3(0.20, 0.022, 0.74), Basis(Vector3.UP, -am))
	# 2 Symmetrical Broken Temple Cover Pillars (REAL PvP Cover & Wall-Slam pillars!)
	for pil in [[Vector2(-9.4, -12.0), 2.15, 14.0], [Vector2(-16.4, -5.2), 1.85, -24.0]]:
		var pp2: Vector2 = pil[0] as Vector2
		var ph: float = float(pil[1])
		var pb := Basis(Vector3.UP, deg_to_rad(float(pil[2])))
		_append_oriented_box_to_st(st_st, Vector3(pp2.x, jy + 0.22, pp2.y), Vector3(1.12, 0.44, 1.12), pb, 0.50)
		_append_cyl_to_st(st_st, Vector3(pp2.x, jy + 0.44 + ph * 0.5, pp2.y), 0.36, 0.42, ph, 8)
		_append_oriented_box_to_st(st_st, Vector3(pp2.x + 0.14, jy + 0.44 + ph + 0.06, pp2.y - 0.10), Vector3(0.68, 0.22, 0.56), pb * Basis(Vector3.RIGHT, 0.24), 0.50)
		ChunkData.add_collider(pp2.x, pp2.y, 0.66)
		_add_tight_occluder(Vector3(pp2.x, jy + ph * 0.55, pp2.y), Vector3(0.55, ph * 0.52, 0.55))
	# Grounded Amethyst Shadow-Rune Crystals with Carved Stone Base Pedestals (0% floating on bare grass, rich mystical glow!)
	for vc in [
		[Vector2(-8.6, -13.0), 0.92, 15.0],
		[Vector2(-17.4, -5.8), 0.98, -20.0],
		[Vector2(-19.2, -10.8), 0.88, 28.0],
		[Vector2(-11.8, -15.2), 0.86, -12.0],
	]:
		var vp2: Vector2 = vc[0] as Vector2
		var vsc: float = float(vc[1])
		var vy: float = ChunkData.sample_terrain_y(vp2.x, vp2.y)
		# Natural stone socket base so crystals grow organically out of mossy rock!
		_append_oriented_box_to_st(st_st, Vector3(vp2.x + 0.06, vy + 0.14 * vsc, vp2.y + 0.04), Vector3(0.82 * vsc, 0.34 * vsc, 0.74 * vsc), Basis(Vector3.UP, deg_to_rad(float(vc[2]))), 0.55)
		var cb1 := Basis.from_euler(Vector3(deg_to_rad(10.0), deg_to_rad(float(vc[2])), deg_to_rad(-8.0)))
		var cb2 := Basis.from_euler(Vector3(deg_to_rad(-14.0), deg_to_rad(float(vc[2]) + 55.0), deg_to_rad(14.0)))
		_append_cyl_to_st(st_pr, Vector3(vp2.x, vy + 0.60 * vsc, vp2.y), 0.02, 0.21 * vsc, 1.12 * vsc, 6, cb1)
		_append_cyl_to_st(st_pr, Vector3(vp2.x + 0.20 * vsc, vy + 0.40 * vsc, vp2.y + 0.10 * vsc), 0.02, 0.14 * vsc, 0.74 * vsc, 6, cb2)
		ChunkData.add_collider(vp2.x, vp2.y, 0.48 * vsc)

	# === 3. EMERALD LAGOON COASTAL BATTLE COVE (-11.2, 16.8, ~15m x 10m open cove!) ===
	# Clean curved coastal wooden balustrade sealing the SW dead corner (0% tree/boulder clipping!)
	build_wooden_cliff_fence(holder, [Vector2(-5.8, 19.6), Vector2(-9.6, 21.6), Vector2(-14.0, 21.2), Vector2(-17.4, 18.4), Vector2(-18.0, 14.4)])
	for lp_c in [Vector2(-5.6, 19.4), Vector2(-18.0, 14.2)]:
		var ly_c: float = ChunkData.sample_terrain_y(lp_c.x, lp_c.y)
		_append_oriented_box_to_st(st_wd, Vector3(lp_c.x, ly_c + 0.82, lp_c.y), Vector3(0.20, 1.64, 0.20), Basis.IDENTITY)
		_append_cyl_to_st(st_gl, Vector3(lp_c.x, ly_c + 1.72, lp_c.y), 0.14, 0.12, 0.24, 6)
		_append_oriented_box_to_st(st_wd, Vector3(lp_c.x, ly_c + 1.90, lp_c.y), Vector3(0.36, 0.08, 0.36), Basis.IDENTITY)
		ChunkData.add_collider(lp_c.x, lp_c.y, 0.32)
		var cl := OmniLight3D.new()
		cl.position = Vector3(lp_c.x, ly_c + 1.85, lp_c.y)
		cl.light_color = Color(1.0, 0.80, 0.38)
		cl.light_energy = 1.25
		cl.omni_range = 9.0
		cl.shadow_enabled = false
		holder.add_child(cl)
		lights.append(cl)

	# === 4. RUSTIC TRAIL GUARDRAIL BESIDE EAST FORD SPUR (visibly bounds the scenic SE meadow below Sky Deck!) ===
	build_wooden_cliff_fence(holder, [Vector2(48.8, 1.6), Vector2(48.8, 6.2)])

	st_st.generate_normals(); st_st.generate_tangents()
	var mi_st := MeshInstance3D.new(); mi_st.mesh = st_st.commit(); mi_st.material_override = _get_sandstone_mat()
	mi_st.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON; holder.add_child(mi_st)

	st_wd.generate_normals(); st_wd.generate_tangents()
	var mi_wd := MeshInstance3D.new(); mi_wd.mesh = st_wd.commit(); mi_wd.material_override = _get_wood_mat(true)
	mi_wd.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON; holder.add_child(mi_wd)

	st_gl.generate_normals()
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(1.0, 0.92, 0.62); gm.emission_enabled = true
	gm.emission = Color(1.0, 0.78, 0.32); gm.emission_energy_multiplier = 2.4
	var mi_gl := MeshInstance3D.new(); mi_gl.mesh = st_gl.commit(); mi_gl.material_override = gm
	mi_gl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; holder.add_child(mi_gl)

	st_pr.generate_normals()
	var pm := StandardMaterial3D.new()
	pm.albedo_color = Color(0.58, 0.28, 0.88); pm.emission_enabled = true
	pm.emission = Color(0.52, 0.22, 0.86); pm.emission_energy_multiplier = 1.05
	pm.roughness = 0.28
	var mi_pr := MeshInstance3D.new(); mi_pr.mesh = st_pr.commit(); mi_pr.material_override = pm
	mi_pr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; holder.add_child(mi_pr)

	st_rn.generate_normals()
	var rm2 := StandardMaterial3D.new()
	rm2.albedo_color = Color(0.74, 0.62, 0.90); rm2.emission_enabled = true
	rm2.emission = Color(0.62, 0.40, 0.92); rm2.emission_energy_multiplier = 0.45
	rm2.roughness = 0.72
	var mi_rn2 := MeshInstance3D.new(); mi_rn2.mesh = st_rn.commit(); mi_rn2.material_override = rm2
	mi_rn2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; holder.add_child(mi_rn2)
	return {"root": holder, "lights": lights}
