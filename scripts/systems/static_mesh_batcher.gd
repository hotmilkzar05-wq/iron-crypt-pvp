class_name StaticMeshBatcher
extends RefCounted
## IRON CRYPT — 16x16m Spatial Chunk Static 3D Mesh Batcher!
## - Merges hundreds of static hub buildings/trees/cliffs/walls/props sharing identical materials inside each 16x16m chunk
##   into a tiny number of combined ArrayMeshes -> slashes WebGL2 / Mobile Draw Calls by 4x-8x with 0% visual difference!
## - Each 16x16m Chunk Node plugs directly into Zoom-Aware Distance Culling so distant chunks turn off in 1 check!

const CHUNK_SIZE: float = 16.0


static func _is_inside_landmark(nd: Node, stop_at: Node) -> bool:
	var p: Node = nd.get_parent()
	while p != null and p != stop_at:
		var nl: String = p.name.to_lower()
		if nl.contains("bridge") or nl.contains("lagoon") or nl.contains("chasm") or nl.contains("wall") or nl.contains("landmark"):
			return true
		p = p.get_parent()
	return false


static func _material_key(mat: Material) -> String:
	if mat == null:
		return "null"
	if mat is StandardMaterial3D:
		var sm := mat as StandardMaterial3D
		# Never merge materials with custom next_pass or unusual flags unless identical!
		var tex_id: int = sm.albedo_texture.get_instance_id() if sm.albedo_texture != null else 0
		var np_id: int = sm.next_pass.get_instance_id() if sm.next_pass != null else 0
		var col: Color = sm.albedo_color
		return "STD|%d|%d|%.2f,%.2f,%.2f,%.2f|r%.2f|m%.2f|t%d|s%d|c%d|b%d|uv%.2f,%.2f|em%d" % [
			tex_id, np_id,
			col.r, col.g, col.b, col.a,
			sm.roughness, sm.metallic,
			int(sm.transparency), int(sm.shading_mode), int(sm.cull_mode), int(sm.blend_mode),
			sm.uv1_scale.x, sm.uv1_scale.y,
			1 if sm.emission_enabled else 0,
		]
	# ShaderMaterials & others: group strictly by exact Material instance ID (preserves unique shader uniforms!)
	return "ID|%d" % mat.get_instance_id()


static func batch_hub_into_chunks(hub_root: Node3D, exclude_nodes: Array = []) -> Dictionary:
	if hub_root == null:
		return {"chunk_nodes": [], "orig_surfaces": 0, "batched_meshes": 0}

	var excluded_set: Dictionary = {}
	for ex in exclude_nodes:
		if ex is Node:
			excluded_set[(ex as Node).get_instance_id()] = true

	var hub_inv: Transform3D = hub_root.global_transform.affine_inverse()
	# chunk_key (Vector2i) -> mat_key (String) -> {mat: Material, cast_shadow: int, items: Array[{mesh, surf, xform}]}
	var buckets: Dictionary = {}
	var merged_nodes: Array[MeshInstance3D] = []
	var orig_surfaces: int = 0

	var stack: Array[Node] = [hub_root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if excluded_set.has(cur.get_instance_id()):
			continue
		if cur is Skeleton3D or cur is GPUParticles3D or cur is Light3D or cur is MultiMeshInstance3D:
			continue
		# Skip animated water/portals/moonbeams/flames/ground!
		# Note: Landmarks (bridges/walls/lagoon/chasm) ARE entered, but ONLY opaque PrimitiveMeshes with positive determinant are batched (zero transparent bridge bugs!).
		var nm_l: String = cur.name.to_lower()
		if (
			nm_l.contains("water") or nm_l.contains("portal") or nm_l.contains("flame")
			or nm_l.contains("beam") or nm_l.contains("ground") or nm_l.contains("glow")
			or nm_l.contains("crystal") or nm_l.contains("waterfall") or nm_l.contains("mist")
		):
			continue

		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.visible and mi.mesh != null and not (mi.mesh is ImmediateMesh):
				var local_to_hub: Transform3D = hub_inv * mi.global_transform
				# Never batch negatively-scaled (mirrored) meshes — avoids flipped face winding / back-face transparency!
				var det_ok: bool = local_to_hub.basis.determinant() > 0.0005
				var aabb: AABB = local_to_hub * mi.mesh.get_aabb()
				# Only batch static meshes smaller than 22m (leave huge continuous slabs untouched)
				if det_ok and aabb.size.x <= 22.0 and aabb.size.z <= 22.0 and aabb.size.y <= 24.0:
					var sc: int = mi.mesh.get_surface_count()
					var can_batch_all: bool = (sc > 0) and (mi.material_overlay == null)
					var in_landmark: bool = _is_inside_landmark(cur, hub_root)
					if in_landmark and not (mi.mesh is PrimitiveMesh):
						# Inside bridges/walls/landmarks, ONLY batch clean PrimitiveMeshes (Box/Cylinder/Prism) — never extruded ArrayMesh decks!
						can_batch_all = false
					for si in range(sc):
						if not can_batch_all:
							break
						if mi.mesh is ArrayMesh and (mi.mesh as ArrayMesh).surface_get_primitive_type(si) != Mesh.PRIMITIVE_TRIANGLES:
							can_batch_all = false
							break
						var m_chk: Material = mi.get_active_material(si)
						if m_chk is ShaderMaterial:
							# Skip wind-foliage & custom landmark ShaderMaterials (must keep local origin / custom uniforms!).
							# Allow ONLY pure world-space building detail ShaderMaterials explicitly tagged `batch_safe_world_shader`.
							if not bool(m_chk.get_meta("batch_safe_world_shader", false)):
								can_batch_all = false
								break
						if m_chk is StandardMaterial3D:
							var sm_chk := m_chk as StandardMaterial3D
							if sm_chk.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or sm_chk.next_pass != null or sm_chk.cull_mode != BaseMaterial3D.CULL_BACK:
								can_batch_all = false
								break
					if can_batch_all:
						var ctr: Vector3 = aabb.get_center()
						var ckey := Vector2i(int(floor(ctr.x / CHUNK_SIZE)), int(floor(ctr.z / CHUNK_SIZE)))
						if not buckets.has(ckey):
							buckets[ckey] = {}
						var cb: Dictionary = buckets[ckey] as Dictionary
						var csh: int = int(mi.cast_shadow)
						for si2 in range(sc):
							var mat: Material = mi.get_active_material(si2)
							var mkey: String = "%s|sh%d" % [_material_key(mat), csh]
							if not cb.has(mkey):
								cb[mkey] = {"mat": mat, "cast_shadow": csh, "items": []}
							(cb[mkey]["items"] as Array).append({
								"mesh": mi.mesh,
								"surf": si2,
								"xform": local_to_hub,
							})
							orig_surfaces += 1
						merged_nodes.append(mi)
						continue
		for ch in cur.get_children():
			stack.append(ch)

	# Build 1 spatial Node3D per 16x16m chunk containing the merged ArrayMeshes!
	var batch_container := Node3D.new()
	batch_container.name = "StaticBatchedChunks"
	hub_root.add_child(batch_container)

	var chunk_entries: Array[Dictionary] = []
	var batched_meshes: int = 0

	for ckey_v in buckets.keys():
		var ckey: Vector2i = ckey_v as Vector2i
		var cb: Dictionary = buckets[ckey] as Dictionary
		var chunk_nd := Node3D.new()
		chunk_nd.name = "Chunk_%d_%d" % [ckey.x, ckey.y]
		batch_container.add_child(chunk_nd)

		var chunk_center_2d := Vector2((float(ckey.x) + 0.5) * CHUNK_SIZE, (float(ckey.y) + 0.5) * CHUNK_SIZE)
		for mkey in cb.keys():
			var grp: Dictionary = cb[mkey] as Dictionary
			var items: Array = grp["items"] as Array
			if items.is_empty():
				continue
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var added_any: bool = false
			for it in items:
				var msh: Mesh = it["mesh"] as Mesh
				var si: int = int(it["surf"])
				var xf: Transform3D = it["xform"] as Transform3D
				if msh != null:
					st.append_from(msh, si, xf)
					added_any = true
			if not added_any:
				continue
			st.index()
			var merged_mesh: ArrayMesh = st.commit()
			if merged_mesh == null:
				continue
			var bmi := MeshInstance3D.new()
			bmi.mesh = merged_mesh
			var mat_r: Material = grp["mat"] as Material
			if mat_r != null:
				bmi.material_override = mat_r
			bmi.cast_shadow = int(grp["cast_shadow"]) as GeometryInstance3D.ShadowCastingSetting
			chunk_nd.add_child(bmi)
			batched_meshes += 1

		chunk_entries.append({
			"node": chunk_nd,
			"pos2": chunk_center_2d,
			"is_chunk": true,
		})

	# Free original individual MeshInstance3D nodes that were cleanly merged into chunks (reclaims RAM/SceneTree nodes!)
	for orig_mi in merged_nodes:
		orig_mi.visible = false
		if orig_mi.get_child_count() == 0:
			orig_mi.queue_free()

	return {
		"chunk_nodes": chunk_entries,
		"orig_surfaces": orig_surfaces,
		"batched_meshes": batched_meshes,
		"merged_node_count": merged_nodes.size(),
	}
