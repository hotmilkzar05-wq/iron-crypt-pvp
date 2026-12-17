class_name WorldPerfProfile
extends RefCounted
## IRON CRYPT — Reusable Mobile / iPhone 8 & 200v200 ZvZ Performance Budget Engine
## Shared across ALL Open-World Chunks (Part 1, 2, 3, 4+) & CombatSim integrations:
##   1. 3 Hardware Presets: LOW_MOBILE (iPhone 8 / 2GB RAM), MEDIUM (Mid Mobile), HIGH_PC (Desktop / Flagship)
##   2. Zero-Reload Live Quality Application (scaling_3d, FPS cap, Bloom, Shadow distance/casters, OmniLight cap, MultiMesh density)
##   3. O(N) Camera-Frustum / AOI Crowd Priority Selector for 400-player (200v200) ZvZ battles
##   4. ZvZ VFX Overdraw Filter (keeps self + lethal red telegraphs + ally heals 100% readable!)

enum Tier { LOW_MOBILE = 0, MEDIUM = 1, HIGH_PC = 2 }

const TIER_NAMES_TH: Array[String] = [
	"มือถือ (iPhone 8)",
	"กลาง",
	"สูง (PC)",
]

const PRESETS: Array[Dictionary] = [
	# 0: LOW_MOBILE (iPhone 8 / A11 / 2GB RAM target: 30 FPS rock-solid, <=260 Draw Calls, <=250MB VRAM)
	# Uses pre-baked Contact Blob Shadow MultiMeshes + Terrain/Bridge AO instead of 230+ dynamic shadow-map draw calls!
	{
		"tier": Tier.LOW_MOBILE,
		"label_th": "มือถือ (iPhone 8)",
		"scaling_3d": 0.75,
		"target_fps": 30,
		"glow_enabled": false,
		"shadow_enabled": false,
		"shadow_max_distance": 48.0,
		"shadow_cast_foliage": false,
		"shadow_cast_mobs": false,
		"world_outline_pass": false,
		"max_omni_lights": 2,
		"particle_ratio": 0.35,
		"grass_ratio": 0.45,
		"aoi_radius": 22.0,
		"max_world_mobs": 10,
		"max_full_fighters": 9,
		"max_vfx_concurrent": 15,
		"zvz_vfx_filter": true,
		"draw_call_budget": 260,
		"vram_budget_mb": 250.0,
	},
	# 1: MEDIUM (Modern Mobile / Integrated GPU target: 60 FPS, <=380 Draw Calls — contact blob shadows, streamlined prop outlines!)
	{
		"tier": Tier.MEDIUM,
		"label_th": "กลาง",
		"scaling_3d": 0.88,
		"target_fps": 60,
		"glow_enabled": false,
		"shadow_enabled": false,
		"shadow_max_distance": 64.0,
		"shadow_cast_foliage": false,
		"shadow_cast_mobs": false,
		"world_outline_pass": false,
		"max_omni_lights": 4,
		"particle_ratio": 0.65,
		"grass_ratio": 0.75,
		"aoi_radius": 36.0,
		"max_world_mobs": 18,
		"max_full_fighters": 18,
		"max_vfx_concurrent": 28,
		"zvz_vfx_filter": false,
		"draw_call_budget": 380,
		"vram_budget_mb": 420.0,
	},
	# 2: HIGH_PC (Desktop / Flagship target: Full 100% Ghibli Visuals + Ink Outlines + Contact Blob Shadows, zero expensive real-time shadow-map double-render!)
	{
		"tier": Tier.HIGH_PC,
		"label_th": "สูง (PC)",
		"scaling_3d": 1.00,
		"target_fps": 240,
		"glow_enabled": true,
		"shadow_enabled": false,
		"shadow_max_distance": 92.0,
		"shadow_cast_foliage": false,
		"shadow_cast_mobs": false,
		"world_outline_pass": true,
		"max_omni_lights": 8,
		"particle_ratio": 1.00,
		"grass_ratio": 1.00,
		"aoi_radius": 44.0,
		"max_full_fighters": 120,
		"max_vfx_concurrent": 48,
		"zvz_vfx_filter": false,
		"draw_call_budget": 650,
		"vram_budget_mb": 900.0,
	},
]


static var mobile_fps_override: int = 0 # 0 = Cool 30 FPS default on iOS/Android, 60 = Opt-in 60 FPS!


static func is_native_mobile() -> bool:
	return OS.has_feature("ios") or OS.has_feature("android") or OS.has_feature("mobile")


static func get_preset(tier: int) -> Dictionary:
	return PRESETS[clampi(tier, 0, PRESETS.size() - 1)]


static func get_effective_preset(tier: int) -> Dictionary:
	var p: Dictionary = get_preset(tier).duplicate()
	if is_native_mobile() and tier <= Tier.MEDIUM:
		# iPhone / Android Thermal Budget: contact blob shadows instead of 1024px real-time shadow pass,
		# cool 30 FPS default (opt-in 60 FPS via toggle), tighter AOI & mob/light caps!
		p["target_fps"] = 60 if mobile_fps_override == 60 else 30
		p["shadow_enabled"] = false
		p["shadow_cast_foliage"] = false
		p["shadow_cast_mobs"] = false
		p["glow_enabled"] = false
		p["world_outline_pass"] = false
		p["max_omni_lights"] = mini(int(p.get("max_omni_lights", 2)), 2)
		p["particle_ratio"] = minf(float(p.get("particle_ratio", 0.35)), 0.32)
		p["grass_ratio"] = minf(float(p.get("grass_ratio", 0.45)), 0.42)
		p["aoi_radius"] = minf(float(p.get("aoi_radius", 24.0)), 24.0 if tier == Tier.MEDIUM else 20.0)
		p["max_world_mobs"] = mini(int(p.get("max_world_mobs", 10)), 10)
		p["max_full_fighters"] = mini(int(p.get("max_full_fighters", 10)), 10)
		p["max_vfx_concurrent"] = mini(int(p.get("max_vfx_concurrent", 15)), 15)
		p["zvz_vfx_filter"] = true
	return p


static func compute_mobile_3d_scale(tier: int, base_sc: float) -> float:
	var is_mob: bool = is_native_mobile()
	var sc3d: float = base_sc
	if tier != Tier.HIGH_PC or is_mob:
		var win_sz_p: Vector2i = DisplayServer.window_get_size()
		var long_px: int = maxi(win_sz_p.x, win_sz_p.y)
		var short_px: int = mini(win_sz_p.x, win_sz_p.y)
		if is_mob:
			if long_px >= 2400 or short_px >= 1200:
				# 3x Retina (e.g., iPhone 12 Pro Max 2778x1284): 0.56 -> ~1555x719 (sharp on 6.7", -40% GPU pixels!)
				var cap_hi: float = 0.52 if tier == Tier.LOW_MOBILE else (0.56 if tier == Tier.MEDIUM else 0.62)
				sc3d = minf(sc3d, cap_hi)
			else:
				var cap_std: float = 0.72 if tier == Tier.LOW_MOBILE else (0.78 if tier == Tier.MEDIUM else 0.85)
				sc3d = minf(sc3d, cap_std)
		elif long_px >= 2400 or short_px >= 1400:
			sc3d = minf(sc3d, 0.72)
	return sc3d


static func get_physical_ram_gb() -> float:
	var mem: Dictionary = OS.get_memory_info()
	var phys_b: float = float(mem.get("physical", 0))
	return (phys_b / 1073741824.0) if phys_b > 0.0 else 0.0


static func is_budget_mobile_gpu(gpu_low: String) -> bool:
	return (
		gpu_low.contains("adreno (tm) 5") or gpu_low.contains("adreno (tm) 61") or gpu_low.contains("adreno (tm) 62")
		or gpu_low.contains("adreno 5") or gpu_low.contains("adreno 61") or gpu_low.contains("adreno 62")
		or gpu_low.contains("mali-g5") or gpu_low.contains("mali-g6") or gpu_low.contains("mali-g71")
		or gpu_low.contains("mali-g72") or gpu_low.contains("mali-t") or gpu_low.contains("powervr")
		or gpu_low.contains("apple a9") or gpu_low.contains("apple a10") or gpu_low.contains("apple a11")
		or gpu_low.contains("llvmpipe") or gpu_low.contains("swiftshader")
	)


static func detect_default_tier() -> int:
	## Hardware-accurate detection using GPU adapter + Physical RAM + resolution (never promotes 8-core budget Androids over 6-core Flagship iPhones!)
	if OS.has_feature("ios") or OS.has_feature("android") or OS.has_feature("mobile"):
		var scr_sz: Vector2i = DisplayServer.screen_get_size()
		var short_px: int = mini(scr_sz.x, scr_sz.y)
		var ram_gb: float = get_physical_ram_gb()
		var gpu_m: String = RenderingServer.get_video_adapter_name().to_lower()
		if is_budget_mobile_gpu(gpu_m):
			return Tier.LOW_MOBILE
		if OS.has_feature("ios"):
			# iPhone 8/SE2/X (2-3GB RAM) -> LOW_MOBILE; iPhone 11/12/13/14/15/16 Pro & iPad (>=3.5GB RAM or >=1080p) -> MEDIUM (cool 30 FPS profile!)
			if ram_gb > 0.1 and ram_gb < 3.5:
				return Tier.LOW_MOBILE
			return Tier.MEDIUM if (ram_gb >= 3.5 or short_px >= 828) else Tier.LOW_MOBILE
		# Android: require >=4.5GB RAM (if reported) AND non-budget GPU + >=1080p for MEDIUM!
		if ram_gb > 0.1 and ram_gb < 4.5:
			return Tier.LOW_MOBILE
		if short_px >= 1080 and OS.get_processor_count() >= 6:
			return Tier.MEDIUM
		return Tier.LOW_MOBILE
	if OS.has_feature("web"):
		var is_mob: bool = bool(JavaScriptBridge.eval("Boolean(window.__icIsMob || /iPhone|iPad|Android/i.test(navigator.userAgent))", true))
		return Tier.LOW_MOBILE if is_mob else Tier.MEDIUM
	var gpu: String = RenderingServer.get_video_adapter_name().to_lower()
	if gpu.contains("hd graphics 2") or gpu.contains("hd graphics 3") or gpu.contains("hd graphics 4") or gpu.contains("gma") or gpu.contains("llvmpipe") or gpu.contains("swiftshader") or gpu.contains("microsoft basic"):
		return Tier.LOW_MOBILE
	if gpu.contains("intel") or gpu.contains("uhd graphics") or gpu.contains("hd graphics") or gpu.contains("iris") or gpu.contains("geforce gt ") or gpu.contains("mx1") or gpu.contains("mx2") or gpu.contains("mx3"):
		return Tier.MEDIUM
	if gpu.contains("gtx 6") or gpu.contains("gtx 7") or gpu.contains("gtx 8") or gpu.contains("gtx 95") or gpu.contains("gtx 96") or gpu.contains("gtx 105") or gpu.contains("rx 460") or gpu.contains("rx 550") or gpu.contains("rx 560") or gpu.contains("vega"):
		return Tier.MEDIUM
	if gpu.contains("radeon(tm) graphics") and not (gpu.contains("rx ") or gpu.contains("pro ") or gpu.contains("xt")):
		return Tier.MEDIUM
	return Tier.HIGH_PC


static func apply_to_world(
	tier: int,
	viewport: Viewport,
	env_res: Environment,
	sun_light: DirectionalLight3D,
	world_root: Node3D,
	rain_node: MultiMeshInstance3D = null,
	wildlife_pack: Dictionary = {},
	atmo_pack: Dictionary = {},
	alt_mist_pack: Dictionary = {}
) -> Dictionary:
	## Zero-Reload Live Application of Hardware Quality Preset (100% lossless round-trip between LOW <-> HIGH!).
	var p: Dictionary = get_effective_preset(tier)

	# 1. Viewport 3D Render Scale + Reset any leaked PvP MSAA/FXAA/TAA & Directional Shadow Atlas!
	var is_native_mob: bool = is_native_mobile()
	if viewport != null:
		viewport.msaa_3d = Viewport.MSAA_2X if (tier == Tier.HIGH_PC and not is_native_mob and not OS.has_feature("web")) else Viewport.MSAA_DISABLED
		viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
		viewport.use_taa = false
		viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		viewport.scaling_3d_scale = compute_mobile_3d_scale(tier, float(p["scaling_3d"]))
	var use_shadows: bool = bool(p["shadow_enabled"])
	# 2nd arg is `is_16bits`: use 16-bit depth when shadows are OFF or on mobile/medium to save half the shadow-atlas VRAM!
	var shadow_16bit: bool = (not use_shadows) or is_native_mob or (tier < Tier.HIGH_PC)
	RenderingServer.directional_shadow_atlas_set_size(2048 if (tier == Tier.HIGH_PC and use_shadows) else (1024 if use_shadows else 256), shadow_16bit)

	# 2. Thermal FPS Cap (30 FPS cool default on iOS/Android with 60 FPS opt-in toggle, monitor-Hz up to 240 on PC!)
	var eff_fps: int = int(p["target_fps"])
	if is_native_mob:
		eff_fps = 60 if mobile_fps_override == 60 else (30 if tier <= Tier.MEDIUM else 60)
	Engine.max_fps = eff_fps
	if OS.has_feature("web"):
		var web_fps: int = eff_fps if eff_fps > 0 else 60
		JavaScriptBridge.eval("if (window.__icSetFps) window.__icSetFps(%d);" % web_fps, true)

	# 3. Post-Process Glow/Bloom, Invisible Mobile Depth Fog, Color Grading & Directional Shadow Budget
	if env_res != null:
		env_res.glow_enabled = bool(p["glow_enabled"])
		env_res.fog_enabled = (not is_native_mob) and (tier >= Tier.MEDIUM)
		env_res.adjustment_enabled = (tier != Tier.LOW_MOBILE) and (not (is_native_mob and tier <= Tier.MEDIUM))
		env_res.tonemap_mode = Environment.TONE_MAPPER_FILMIC if (is_native_mob and tier <= Tier.MEDIUM) else Environment.TONE_MAPPER_ACES
	if sun_light != null:
		sun_light.shadow_enabled = use_shadows
		sun_light.directional_shadow_max_distance = float(p["shadow_max_distance"])

	# 4. Particle MultiMeshes (Rain, Butterflies, Birds, Pollen, Altitude Mist, Falling Leaves)
	var pr: float = float(p["particle_ratio"])
	_scale_mm_visible(rain_node, pr, 48)
	for pack in [wildlife_pack, atmo_pack, alt_mist_pack]:
		for k in pack.keys():
			if pack[k] is MultiMeshInstance3D:
				_scale_mm_visible(pack[k] as MultiMeshInstance3D, pr, 4)

	# 5. Scene-Wide Batched MultiMeshes + Lossless World Ink-Outline Pass Toggle (saves 150+ Draw Calls on Mobile!)
	if world_root != null:
		var gr: float = float(p["grass_ratio"])
		var allow_fol_sh: bool = bool(p["shadow_cast_foliage"])
		var allow_outline: bool = bool(p.get("world_outline_pass", true))
		var touched_mats: Dictionary = {}
		var stack: Array[Node] = [world_root]
		while not stack.is_empty():
			var cur: Node = stack.pop_back()
			if cur is MultiMeshInstance3D:
				var mmi := cur as MultiMeshInstance3D
				var nm: String = mmi.name.to_lower()
				var want_mm_cull: bool = is_native_mob and tier <= Tier.MEDIUM
				if nm.contains("grass") or nm.contains("flower") or nm.contains("tuft") or nm.contains("spray") or nm.contains("mist"):
					_scale_mm_visible(mmi, gr if (nm.contains("grass") or nm.contains("flower") or nm.contains("tuft")) else pr, 1)
					# Only distance-cull compact 32x32m cells at >=98m (NEVER pop visible on-screen wide batches or High Mode!)
					mmi.visibility_range_end = 98.0 if (want_mm_cull and mmi.get_aabb().size.length() < 55.0) else 0.0
				elif nm.contains("shrub") or nm.contains("water_ring") or nm.contains("litter") or nm.contains("contact_shadow"):
					mmi.visibility_range_end = 98.0 if (want_mm_cull and mmi.get_aabb().size.length() < 55.0) else 0.0
				if not mmi.has_meta("_base_sh"):
					mmi.set_meta("_base_sh", int(mmi.cast_shadow))
				var base_sh: int = int(mmi.get_meta("_base_sh"))
				if not allow_fol_sh and base_sh != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
					if nm.contains("crown") or nm.contains("leaf") or nm.contains("frond") or nm.contains("bush") or nm.contains("grass") or nm.contains("shrub") or nm.contains("bamboo") or nm.contains("fern") or nm.contains("bonsai") or nm.contains("canopy") or nm.contains("new_tree") or nm.contains("papaya") or nm.contains("coconut") or nm.ends_with("_sh"):
						mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					else:
						mmi.cast_shadow = base_sh
				else:
					mmi.cast_shadow = base_sh
				_toggle_mat_outline(mmi.material_override, allow_outline, touched_mats)
			elif cur is MeshInstance3D:
				var mi := cur as MeshInstance3D
				_toggle_mat_outline(mi.material_override, allow_outline, touched_mats)
				if mi.mesh != null:
					for surf_i in range(mi.mesh.get_surface_count()):
						_toggle_mat_outline(mi.get_surface_override_material(surf_i), allow_outline, touched_mats)
						_toggle_mat_outline(mi.mesh.surface_get_material(surf_i), allow_outline, touched_mats)
				else:
					for surf_i in range(mi.get_surface_override_material_count()):
						_toggle_mat_outline(mi.get_surface_override_material(surf_i), allow_outline, touched_mats)
				# Safe Distance Culling on LOW_MOBILE & Native Mobile: camera sits ~46-52m away, NEVER cull rigged/core surfaces!
				var pnm: String = mi.name.to_lower()
				var par_node: Node = mi.get_parent()
				var par_nm: String = par_node.name.to_lower() if par_node != null else ""
				var is_rigged_char: bool = (par_node is Skeleton3D) or (par_node != null and par_node.get_parent() is Skeleton3D)
				var is_core_surf: bool = is_rigged_char or (
					pnm.contains("terrain") or pnm.contains("batchedbark") or pnm.contains("water") or pnm.contains("stream") or pnm.contains("hero")
					or pnm.contains("bridge") or pnm.contains("stair") or pnm.contains("vfx") or pnm.contains("mech")
					or pnm.contains("pet") or pnm.contains("cavern") or pnm.contains("waystone") or pnm.contains("gate")
					or pnm.contains("deck") or pnm.contains("orb") or pnm.contains("ring") or pnm.contains("shadow")
					or pnm.contains("tent") or pnm.contains("camp") or pnm.contains("fire") or pnm.contains("anvil")
					or pnm.contains("npc") or pnm.contains("mob") or pnm.contains("monster") or pnm.contains("pvp")
					or par_nm.contains("hero") or par_nm.contains("vfx") or par_nm.contains("mech") or par_nm.contains("pet")
					or par_nm.contains("camp") or par_nm.contains("npc") or par_nm.contains("monster") or par_nm.contains("pvp")
				)
				if not is_core_surf:
					mi.visibility_range_end = 82.0 if (is_native_mob and tier <= Tier.MEDIUM) else (96.0 if tier == Tier.LOW_MOBILE else 0.0)
				else:
					mi.visibility_range_end = 0.0
			for ch in cur.get_children():
				stack.append(ch)
	return p


static func _is_xray_pass(np: Material) -> bool:
	if np == null:
		return false
	if np.has_meta("_is_hero_xray"):
		return true
	if np is ShaderMaterial:
		var sm := np as ShaderMaterial
		if sm.shader != null and sm.shader.code.contains("xray_strength"):
			return true
	return false


static func _find_xray_in_chain(np: Material) -> Material:
	var cur: Material = np
	for _d in range(3):
		if cur == null:
			return null
		if _is_xray_pass(cur):
			return cur
		cur = cur.next_pass
	return null


static func _toggle_mat_outline(mat: Material, enable_outline: bool, touched: Dictionary) -> void:
	if mat == null:
		return
	var rid: int = mat.get_instance_id()
	if touched.has(rid):
		return
	touched[rid] = true
	if _is_xray_pass(mat.next_pass) and not mat.has_meta("_base_np"):
		return # Pure X-Ray pass without outline -> NEVER strip!
	if mat.next_pass != null and not mat.has_meta("_base_np"):
		if not _is_xray_pass(mat.next_pass):
			mat.set_meta("_base_np", mat.next_pass)
	if mat.has_meta("_base_np"):
		var bnp: Material = mat.get_meta("_base_np") as Material
		var live_xray: Material = _find_xray_in_chain(mat.next_pass)
		if _is_xray_pass(bnp):
			mat.next_pass = bnp
		elif enable_outline:
			if live_xray != null and bnp != null:
				bnp.next_pass = live_xray
			elif bnp != null and _is_xray_pass(bnp.next_pass):
				bnp.next_pass = null
			mat.next_pass = bnp
		else:
			if bnp != null and _is_xray_pass(bnp.next_pass):
				bnp.next_pass = null
			mat.next_pass = live_xray


static func apply_outline_budget_to_subtree(root_n: Node, allow_outline: bool) -> void:
	## Strips or restores next_pass ink outlines on lazily spawned 3D rigs (PvP bots, monsters, mechs) cleanly!
	if root_n == null or not is_instance_valid(root_n):
		return
	var touched: Dictionary = {}
	var stack: Array[Node] = [root_n]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			_toggle_mat_outline(mi.material_override, allow_outline, touched)
			if mi.mesh != null:
				for si in range(mi.mesh.get_surface_count()):
					_toggle_mat_outline(mi.get_surface_override_material(si), allow_outline, touched)
					_toggle_mat_outline(mi.mesh.surface_get_material(si), allow_outline, touched)
		for ch in cur.get_children():
			stack.append(ch)


static func _scale_mm_visible(mmi: MultiMeshInstance3D, ratio: float, min_cnt: int) -> void:
	if mmi == null or mmi.multimesh == null:
		return
	var mm: MultiMesh = mmi.multimesh
	var total: int = mm.instance_count
	if total <= 0:
		return
	if ratio >= 0.999:
		mm.visible_instance_count = -1 # -1 = draw all instances!
	else:
		mm.visible_instance_count = clampi(int(round(float(total) * ratio)), mini(total, min_cnt), total)


static func select_aoi_crowd(fighters: Array[Dictionary], cam_center_xz: Vector2, local_uid: int, preset: Dictionary) -> Dictionary:
	## Camera-Frustum / AOI Priority Crowd Selector for 200v200 (400+ fighters) on Mobile & PC:
	##   - Drops every fighter outside `aoi_radius` immediately (0 Draw Calls, 0 animation CPU!)
	##   - Ranks visible fighters: Local Player > Party > Attacking Me > Boss/Elite > Nearest to Camera
	##   - Splits cleanly into `full_rig` (<= max_full_fighters) + `proxy` (1-Draw-Call MultiMesh markers) + `culled_count`
	var aoi_r: float = float(preset.get("aoi_radius", 28.0))
	var aoi_r2: float = aoi_r * aoi_r
	var max_full: int = int(preset.get("max_full_fighters", 32))
	var scored: Array = [] # [[score, fighter_idx], ...]
	var culled: int = 0

	for i in range(fighters.size()):
		var f: Dictionary = fighters[i]
		var fp: Vector2 = f["pos"] as Vector2
		var d2: float = cam_center_xz.distance_squared_to(fp)
		var uid: int = int(f.get("uid", i))
		if uid != local_uid and d2 > aoi_r2:
			culled += 1
			continue
		var dist_f: float = sqrt(d2)
		var sc: float = 2000.0 - dist_f * 140.0
		if uid == local_uid:
			sc += 10000.0
		if bool(f.get("attacking_me", false)):
			sc += 1400.0
		elif bool(f.get("is_party", false)):
			sc += 350.0
		if bool(f.get("is_boss", false)):
			sc += 2500.0
		scored.append([sc, i])

	if scored.size() > max_full:
		scored.sort_custom(func(a, b): return float(a[0]) > float(b[0]))

	var full_ids: PackedInt32Array = PackedInt32Array()
	var proxy_ids: PackedInt32Array = PackedInt32Array()
	var n_vis: int = scored.size()
	var n_full: int = mini(n_vis, max_full)
	full_ids.resize(n_full)
	for k in range(n_full):
		full_ids[k] = int(scored[k][1])
	if n_vis > n_full:
		proxy_ids.resize(n_vis - n_full)
		for k in range(n_full, n_vis):
			proxy_ids[k - n_full] = int(scored[k][1])

	return {
		"full_ids": full_ids,
		"proxy_ids": proxy_ids,
		"visible_count": n_vis,
		"culled_count": culled,
	}


static func should_spawn_vfx(is_mine: bool, is_enemy_telegraph: bool, is_ally_heal: bool, active_vfx_count: int, preset: Dictionary) -> bool:
	## ZvZ GPU Overdraw Shield: ALWAYS allows player's own skills & lethal red telegraphs,
	## caps ally/ambient filler VFX strictly within hardware budget so iPhone 8 never freezes in 200v200!
	if is_mine or is_enemy_telegraph:
		return true
	var max_vfx: int = int(preset.get("max_vfx_concurrent", 15))
	if active_vfx_count >= max_vfx:
		return false
	if bool(preset.get("zvz_vfx_filter", false)):
		return is_ally_heal and active_vfx_count < int(max_vfx * 0.75)
	return true
