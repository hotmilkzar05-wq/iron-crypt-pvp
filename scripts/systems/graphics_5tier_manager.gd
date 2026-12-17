class_name Graphics5TierManager
extends RefCounted
## WATER IRON — Unified 5-Tier Graphics Adapter for PvP 3D Arena
## Delegates 1:1 to WorldPerfProfile + SharedHeroProfile["gfx_settings"] so Open-World & PvP 3D share
## the EXACT SAME 5 tiers (ต่ำมาก / ต่ำ / กลาง / สูง / สูงสุด), independent FPS cap, HD mode, Shadow mode & Outline toggle!

const PerfProfile := preload("res://scripts/world_explore/world_perf_profile.gd")
const SharedProfile := preload("res://scripts/data/shared_hero_profile.gd")
const ShaderBank := preload("res://scripts/systems/gothic_shader_bank.gd")

const TIERS: Array[Dictionary] = [
	{"idx": 0, "short_th": "ระดับ 1: ต่ำมาก", "hw_th": "มือถือเก่า · ประหยัดแบตสุด", "fps_cap": 30, "render_scale": 0.70, "glow": false, "glow_intensity": 0.0, "torch_primary": false, "torch_secondary": false, "moonbeams": false, "mist": false, "particle_ratio": 0.15, "wind_strength": 0.60, "wind_flutter": 0.0},
	{"idx": 1, "short_th": "ระดับ 2: ต่ำ", "hw_th": "มือถือทั่วไป · เน้นลื่น/เย็น", "fps_cap": 60, "render_scale": 0.80, "glow": false, "glow_intensity": 0.0, "torch_primary": false, "torch_secondary": false, "moonbeams": false, "mist": false, "particle_ratio": 0.35, "wind_strength": 0.78, "wind_flutter": 0.014},
	{"idx": 2, "short_th": "ระดับ 3: กลาง", "hw_th": "มือถือเรือธง · สมดุลคม+ลื่น", "fps_cap": 60, "render_scale": 0.90, "glow": false, "glow_intensity": 0.0, "torch_primary": true, "torch_secondary": false, "moonbeams": true, "mist": false, "particle_ratio": 0.60, "wind_strength": 0.95, "wind_flutter": 0.024},
	{"idx": 3, "short_th": "ระดับ 4: สูง", "hw_th": "ภาพสวยคมชัด · Bloom นุ่ม", "fps_cap": 120, "render_scale": 1.00, "glow": true, "glow_intensity": 0.28, "torch_primary": true, "torch_secondary": true, "moonbeams": true, "mist": true, "particle_ratio": 0.85, "wind_strength": 1.10, "wind_flutter": 0.036},
	{"idx": 4, "short_th": "ระดับ 5: สูงสุด", "hw_th": "จัดเต็มสุดทุกอย่าง!", "fps_cap": 240, "render_scale": 1.00, "glow": true, "glow_intensity": 0.42, "torch_primary": true, "torch_secondary": true, "moonbeams": true, "mist": true, "particle_ratio": 1.00, "wind_strength": 1.20, "wind_flutter": 0.048},
]

static var current_tier: int = 2


static func detect_default_tier() -> int:
	return PerfProfile.detect_default_tier()


static func load_saved_tier() -> int:
	var prof: Dictionary = SharedProfile.load_profile()
	var cfg: Dictionary = PerfProfile.load_gfx_settings_from_profile(prof)
	current_tier = clampi(int(cfg.get("quality_tier", 2)), 0, 4)
	return current_tier


static func save_tier(tier_idx: int) -> void:
	current_tier = clampi(tier_idx, 0, 4)
	var cfg: Dictionary = PerfProfile.active_cfg.duplicate() if not PerfProfile.active_cfg.is_empty() else PerfProfile.get_default_gfx_settings()
	cfg["quality_tier"] = current_tier
	PerfProfile.sync_runtime_flags(cfg)
	SharedProfile.patch_profile({"gfx_settings": cfg, "quality_tier": current_tier})


static func get_tier_info(tier_idx: int = -1) -> Dictionary:
	var idx: int = current_tier if tier_idx < 0 else clampi(tier_idx, 0, 4)
	return TIERS[idx]


static func apply_tier(tree: SceneTree, world_env: WorldEnvironment, dir_light: DirectionalLight3D, tier_idx: int, gfx_cfg: Dictionary = {}) -> Dictionary:
	var cfg_all: Dictionary = gfx_cfg.duplicate() if not gfx_cfg.is_empty() else (PerfProfile.active_cfg.duplicate() if not PerfProfile.active_cfg.is_empty() else PerfProfile.load_gfx_settings_from_profile(SharedProfile.load_profile()))
	current_tier = clampi(tier_idx, 0, 4)
	cfg_all["quality_tier"] = current_tier
	PerfProfile.sync_runtime_flags(cfg_all)
	var p: Dictionary = PerfProfile.get_effective_preset(current_tier, cfg_all)
	var ti: Dictionary = TIERS[current_tier]
	var is_native_mob: bool = PerfProfile.is_native_mobile()
	var hd_on: bool = bool(cfg_all.get("hd_mode", not is_native_mob))
	var sh_mode: int = int(cfg_all.get("shadow_mode", PerfProfile.ShadowMode.BLOB))
	var use_sun_sh: bool = (sh_mode == PerfProfile.ShadowMode.REAL_SUN)
	var show_blobs: bool = (sh_mode >= PerfProfile.ShadowMode.BLOB)

	# 1. Independent FPS Cap (NEVER overridden by Graphics Tier!)
	PerfProfile.apply_fps_cap(int(cfg_all.get("fps_cap", 30 if is_native_mob else 0)))

	# 2. Viewport 3D Scale + PC MSAA
	var vp: Viewport = tree.root if tree != null else null
	if vp != null:
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		vp.scaling_3d_scale = PerfProfile.compute_mobile_3d_scale(current_tier, float(p["scaling_3d"]))
		vp.msaa_3d = Viewport.MSAA_DISABLED if is_native_mob else (p["msaa_pc"] as Viewport.MSAA)
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
		vp.use_taa = false

	# 3. Real Sun Shadow Mode vs Blob Shadow Mode vs OFF
	if dir_light != null:
		dir_light.shadow_enabled = use_sun_sh
		if use_sun_sh:
			dir_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
			dir_light.directional_shadow_max_distance = float(p["shadow_max_distance"])
		if DisplayServer.get_name() != "headless":
			var atlas_sz: int = (2048 if current_tier >= 3 else 1024) if use_sun_sh else 256
			RenderingServer.directional_shadow_atlas_set_size(atlas_sz, (not use_sun_sh) or is_native_mob or current_tier < 4)

	# 4. WorldEnvironment (Bloom, Tonemap, Adjustment)
	if world_env != null and world_env.environment != null:
		var env: Environment = world_env.environment
		env.tonemap_mode = Environment.TONE_MAPPER_ACES if (hd_on or current_tier >= 3) else Environment.TONE_MAPPER_FILMIC
		env.glow_enabled = bool(p["glow_enabled"])
		if env.glow_enabled:
			env.glow_intensity = float(p.get("glow_intensity", 0.28))
		env.glow_hdr_threshold = 1.72
		env.glow_bloom = 0.04 if current_tier >= 4 else 0.02
		env.fog_enabled = false
		env.adjustment_enabled = hd_on or (current_tier >= 3)

	# 5. Scene-wide Torch Lights, Moonbeams, Mist, Particles, Blob Shadows & Character Outlines
	if tree != null and tree.current_scene != null:
		_apply_scene_group(tree.current_scene, ti, p, show_blobs)

	ShaderBank.set_global_wind_detail(float(ti["wind_strength"]), float(ti["wind_flutter"]))
	return ti


static func _apply_scene_group(node: Node, ti: Dictionary, p: Dictionary, show_blobs: bool) -> void:
	var max_l: int = int(p.get("max_omni_lights", 0))
	var omni_seen: int = 0
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is OmniLight3D:
			var ol := cur as OmniLight3D
			var is_prim: bool = cur.is_in_group("gfx_torch_primary")
			var is_sec: bool = cur.is_in_group("gfx_torch_secondary")
			if is_prim or is_sec:
				var want_l: bool = (bool(ti["torch_primary"]) if is_prim else bool(ti["torch_secondary"])) and (omni_seen < max_l)
				ol.visible = want_l
				if want_l:
					omni_seen += 1
		elif cur.is_in_group("gfx_moonbeam"):
			if cur is Node3D:
				(cur as Node3D).visible = bool(ti["moonbeams"])
		elif cur.is_in_group("gfx_mist"):
			if cur is Node3D:
				(cur as Node3D).visible = bool(ti["mist"])
		elif cur is GPUParticles3D:
			var gp := cur as GPUParticles3D
			if not gp.has_meta("base_amount"):
				gp.set_meta("base_amount", gp.amount)
			var base_a: int = int(gp.get_meta("base_amount"))
			gp.amount_ratio = clampf(float(ti["particle_ratio"]), 0.15, 1.0)
			if base_a > 0:
				gp.visible = true
		elif cur is Node3D:
			var nm: String = cur.name.to_lower()
			if nm.contains("blobshadow") or nm.contains("blob_shadow") or nm.contains("contact_shadow") or nm.contains("root_ao"):
				(cur as Node3D).visible = show_blobs
		for ch in cur.get_children():
			stack.append(ch)
	PerfProfile.apply_outline_budget_to_subtree(node, PerfProfile.char_outline_enabled)
