class_name Graphics5TierManager
extends RefCounted
## IRON CRYPT — Unlocked 5-Tier Adaptive Graphics Engine!
## Tier 0 (ระดับ 1): ต่ำสุด — iPhone X (A11 3GB) / Intel HD 5500 (30 FPS)
## Tier 1 (ระดับ 2): ต่ำ — Snapdragon 778G / GTX 1050 (60 FPS)
## Tier 2 (ระดับ 3): กลาง — มือถือเรือธง / GTX 1660 / RTX 2060 (60 FPS)
## Tier 3 (ระดับ 4): สูง — RTX 3060 / RX 6700 XT (60-120 FPS)
## Tier 4 (ระดับ 5): สูงสุด (Max Godot) — RTX 4070+ / RX 7800 XT+ (สุดเท่าที่ Godot 4.7.2 ทำได้!)

const SAVE_PATH := "user://iron_crypt_graphics.cfg"

const TIERS: Array[Dictionary] = [
	{
		"idx": 0,
		"short_th": "ระดับ 1: ต่ำสุด (iPhone X)",
		"hw_th": "iPhone X (A11 3GB) · Intel HD 5500 / UHD 620",
		"fps_cap": 30,
		"render_scale": 0.75,
		"msaa": Viewport.MSAA_DISABLED,
		"screen_aa": Viewport.SCREEN_SPACE_AA_DISABLED,
		"taa": false,
		"dir_shadow": false,
		"shadow_size": 1024,
		"torch_primary": false,
		"torch_secondary": false,
		"glow": false,
		"glow_intensity": 0.0,
		"fog": true,
		"volumetric_fog": false,
		"ssao": false,
		"ssil": false,
		"sdfgi": false,
		"moonbeams": false,
		"mist": false,
		"particle_ratio": 0.25,
		"wind_strength": 0.65,
		"wind_flutter": 0.0,
	},
	{
		"idx": 1,
		"short_th": "ระดับ 2: ต่ำ (GTX 1050)",
		"hw_th": "Snapdragon 778G · GTX 1050 / RX 560",
		"fps_cap": 60,
		"render_scale": 0.90,
		"msaa": Viewport.MSAA_DISABLED,
		"screen_aa": Viewport.SCREEN_SPACE_AA_DISABLED,
		"taa": false,
		"dir_shadow": true,
		"shadow_size": 1024,
		"torch_primary": true,
		"torch_secondary": false,
		"glow": false,
		"glow_intensity": 0.0,
		"fog": true,
		"volumetric_fog": false,
		"ssao": false,
		"ssil": false,
		"sdfgi": false,
		"moonbeams": true,
		"mist": false,
		"particle_ratio": 0.50,
		"wind_strength": 0.88,
		"wind_flutter": 0.018,
	},
	{
		"idx": 2,
		"short_th": "ระดับ 3: กลาง (RTX 2060)",
		"hw_th": "มือถือเรือธง · GTX 1660 / RTX 2060",
		"fps_cap": 60,
		"render_scale": 1.00,
		"msaa": Viewport.MSAA_2X,
		"screen_aa": Viewport.SCREEN_SPACE_AA_DISABLED,
		"taa": false,
		"dir_shadow": true,
		"shadow_size": 2048,
		"torch_primary": true,
		"torch_secondary": true,
		"glow": true,
		"glow_intensity": 0.24,
		"fog": true,
		"volumetric_fog": false,
		"ssao": false,
		"ssil": false,
		"sdfgi": false,
		"moonbeams": true,
		"mist": true,
		"particle_ratio": 0.75,
		"wind_strength": 1.00,
		"wind_flutter": 0.032,
	},
	{
		"idx": 3,
		"short_th": "ระดับ 4: สูง (RTX 3060)",
		"hw_th": "Gaming PC · RTX 3060 / RX 6700 XT",
		"fps_cap": 120,
		"render_scale": 1.00,
		"msaa": Viewport.MSAA_4X,
		"screen_aa": Viewport.SCREEN_SPACE_AA_FXAA,
		"taa": false,
		"dir_shadow": true,
		"shadow_size": 4096,
		"torch_primary": true,
		"torch_secondary": true,
		"glow": true,
		"glow_intensity": 0.34,
		"fog": true,
		"volumetric_fog": true,
		"ssao": true,
		"ssil": false,
		"sdfgi": false,
		"moonbeams": true,
		"mist": true,
		"particle_ratio": 1.00,
		"wind_strength": 1.12,
		"wind_flutter": 0.042,
	},
	{
		"idx": 4,
		"short_th": "ระดับ 5: สูงสุด (Max Godot)",
		"hw_th": "RTX 4070+ / RX 7800 XT+ · สุดเท่าที่ Godot 4.7 ทำได้!",
		"fps_cap": 240,
		"render_scale": 1.00,
		"msaa": Viewport.MSAA_4X,
		"screen_aa": Viewport.SCREEN_SPACE_AA_FXAA,
		"taa": true,
		"dir_shadow": true,
		"shadow_size": 4096,
		"torch_primary": true,
		"torch_secondary": true,
		"glow": true,
		"glow_intensity": 0.95,
		"fog": true,
		"volumetric_fog": true,
		"ssao": true,
		"ssil": true,
		"sdfgi": true,
		"moonbeams": true,
		"mist": true,
		"particle_ratio": 1.35,
		"wind_strength": 1.22,
		"wind_flutter": 0.052,
	},
]

const ShaderBank := preload("res://scripts/systems/gothic_shader_bank.gd")

static var current_tier: int = 2


static func detect_default_tier() -> int:
	if OS.has_feature("ios") or OS.has_feature("android") or OS.has_feature("mobile"):
		var scr_sz: Vector2i = DisplayServer.screen_get_size()
		var short_px: int = mini(scr_sz.x, scr_sz.y)
		var ram_gb: float = WorldPerfProfile.get_physical_ram_gb()
		var gpu_m: String = RenderingServer.get_video_adapter_name().to_lower()
		if WorldPerfProfile.is_budget_mobile_gpu(gpu_m):
			return 0
		if OS.has_feature("ios"):
			if ram_gb > 0.1 and ram_gb < 3.5:
				return 0
			return 1 if (ram_gb >= 3.5 or short_px >= 1080) else 0
		if ram_gb > 0.1 and ram_gb < 4.5:
			return 0
		return 1 if (short_px >= 1080 and OS.get_processor_count() >= 6) else 0
	var gpu: String = RenderingServer.get_video_adapter_name().to_lower()
	if gpu.contains("hd graphics 2") or gpu.contains("hd graphics 3") or gpu.contains("hd graphics 4") or gpu.contains("gma") or gpu.contains("llvmpipe") or gpu.contains("swiftshader"):
		return 0
	if gpu.contains("intel") or gpu.contains("uhd graphics") or gpu.contains("hd graphics") or gpu.contains("iris") or gpu.contains("geforce gt ") or gpu.contains("mx1") or gpu.contains("mx2") or gpu.contains("mx3") or gpu.contains("vega") or gpu.contains("gtx 6") or gpu.contains("gtx 7") or gpu.contains("gtx 95") or gpu.contains("gtx 105") or gpu.contains("rx 460") or gpu.contains("rx 560"):
		return 1
	if gpu.contains("rtx 40") or gpu.contains("rtx 50") or gpu.contains("rtx 308") or gpu.contains("rtx 309") or gpu.contains("rx 78") or gpu.contains("rx 79"):
		return 4
	if gpu.contains("rtx") or gpu.contains("rx 6") or gpu.contains("rx 7") or gpu.contains("gtx 16") or gpu.contains("gtx 107") or gpu.contains("gtx 108"):
		return 3
	return 2


static func load_saved_tier() -> int:
	if FileAccess.file_exists(SAVE_PATH):
		var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
		if f != null:
			current_tier = clampi(int(f.get_as_text().strip_edges()), 0, 4)
			return current_tier
	current_tier = detect_default_tier()
	return current_tier


static func save_tier(tier_idx: int) -> void:
	current_tier = clampi(tier_idx, 0, 4)
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(str(current_tier))


static func get_tier_info(tier_idx: int = -1) -> Dictionary:
	var idx: int = current_tier if tier_idx < 0 else clampi(tier_idx, 0, 4)
	return TIERS[idx]


static func apply_tier(tree: SceneTree, world_env: WorldEnvironment, dir_light: DirectionalLight3D, tier_idx: int) -> Dictionary:
	current_tier = clampi(tier_idx, 0, 4)
	save_tier(current_tier)
	var cfg: Dictionary = TIERS[current_tier]

	var is_web: bool = OS.has_feature("web")
	var is_native_mob: bool = OS.has_feature("ios") or OS.has_feature("android") or OS.has_feature("mobile")
	var rmethod: String = RenderingServer.get_current_rendering_method()
	var is_gl_compat: bool = (rmethod == "gl_compatibility")
	var target_fps: int = 60 if is_web else int(cfg["fps_cap"])
	if is_native_mob:
		target_fps = 60 if WorldPerfProfile.mobile_fps_override == 60 else (30 if current_tier <= 1 else 60)
	if not is_web and not is_native_mob and DisplayServer.get_name() != "headless":
		var hz: float = DisplayServer.screen_get_refresh_rate()
		if hz >= 30.0 and hz <= 500.0:
			target_fps = mini(target_fps, int(ceil(hz)))
	Engine.max_fps = target_fps
	var vp: Viewport = tree.root if tree != null else null
	if vp != null:
		var r_sc: float = 1.0 if is_web else float(cfg["render_scale"])
		if is_native_mob:
			var win_sz_g: Vector2i = DisplayServer.window_get_size()
			var long_g: int = maxi(win_sz_g.x, win_sz_g.y)
			var short_g: int = mini(win_sz_g.x, win_sz_g.y)
			if long_g >= 2400 or short_g >= 1200 or (win_sz_g.x * win_sz_g.y) >= 2500000:
				r_sc = minf(r_sc, 0.52 if current_tier == 0 else (0.56 if current_tier == 1 else 0.62))
			else:
				r_sc = minf(r_sc, 0.72 if current_tier == 0 else 0.78)
		vp.scaling_3d_scale = r_sc
		vp.msaa_3d = Viewport.MSAA_DISABLED if ((is_web or is_native_mob or is_gl_compat) and current_tier <= 2) else (cfg["msaa"] as Viewport.MSAA)
		if not is_gl_compat:
			vp.screen_space_aa = cfg["screen_aa"] as Viewport.ScreenSpaceAA
		if rmethod == "forward_plus":
			vp.use_taa = bool(cfg["taa"])

	if dir_light != null:
		# On Web & Native Mobile Tier 0-1, disable directional shadow map pass (cuts GPU draw calls in HALF!)
		dir_light.shadow_enabled = false if ((is_web or is_native_mob) and current_tier <= 1) else bool(cfg["dir_shadow"])
		# In OpenGL gl_compatibility, 4-Split 4096 shadows quadruple CPU draw-call submission; keep 2-Split 2048 on OpenGL and reserve 4-Split 4096 for Forward+!
		dir_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if (current_tier >= 3 and not is_web and not is_gl_compat) else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		if DisplayServer.get_name() != "headless":
			if not dir_light.shadow_enabled:
				RenderingServer.directional_shadow_atlas_set_size(256, false)
			else:
				var sh_sz: int = mini(1024, int(cfg["shadow_size"])) if is_web else (mini(2048, int(cfg["shadow_size"])) if is_gl_compat else int(cfg["shadow_size"]))
				RenderingServer.directional_shadow_atlas_set_size(sh_sz, true)

	if world_env != null and world_env.environment != null:
		var env: Environment = world_env.environment
		env.tonemap_mode = Environment.TONE_MAPPER_LINEAR if (is_web and current_tier <= 1) else (Environment.TONE_MAPPER_ACES if (current_tier >= 3 and not is_web) else Environment.TONE_MAPPER_FILMIC)
		if is_web and current_tier <= 1:
			env.tonemap_exposure = 0.96
		env.glow_enabled = false if (is_web and current_tier <= 2) else bool(cfg["glow"])
		env.glow_intensity = minf(0.42, float(cfg["glow_intensity"]))
		env.glow_hdr_threshold = 1.72
		env.glow_bloom = 0.05 if current_tier >= 4 else 0.02
		env.fog_enabled = false if (is_web and current_tier <= 1) else bool(cfg["fog"])
		var is_fp: bool = (RenderingServer.get_current_rendering_method() == "forward_plus")
		if is_fp:
			env.ssao_enabled = bool(cfg["ssao"])
			env.ssil_enabled = bool(cfg["ssil"])
			env.sdfgi_enabled = bool(cfg["sdfgi"])
			env.volumetric_fog_enabled = bool(cfg["volumetric_fog"])
			env.volumetric_fog_density = 0.022

	if tree != null:
		# On WebGL2 (Web), disable ALL OmniLight3D & SpotLight3D across the entire scene (49 -> 0 dynamic lights!)
		# Also disable ALL world GPUParticles3D / CPUParticles3D on Web Tier 0-1 (Ultra-Light!) for massive GPU savings!
		if tree.root != null:
			var hide_all_parts: bool = (is_web and current_tier <= 1) or (current_tier == 0)
			var l_stack: Array[Node] = [tree.root]
			while not l_stack.is_empty():
				var ln: Node = l_stack.pop_back()
				if (is_web or (is_native_mob and current_tier <= 1)) and (ln is OmniLight3D or ln is SpotLight3D):
					(ln as Light3D).visible = false
				elif ln is GPUParticles3D:
					var gp_all := ln as GPUParticles3D
					gp_all.visible = not hide_all_parts
					gp_all.emitting = not hide_all_parts
					if not hide_all_parts:
						gp_all.amount_ratio = clampf(float(cfg["particle_ratio"]), 0.15, 1.0)
				elif ln is CPUParticles3D:
					var cp_all := ln as CPUParticles3D
					cp_all.visible = not hide_all_parts
					cp_all.emitting = not hide_all_parts
				for lch in ln.get_children():
					l_stack.append(lch)
		var allow_t1: bool = (not is_web) and (not (is_native_mob and current_tier <= 1)) and bool(cfg["torch_primary"])
		var allow_t2: bool = (not is_web) and (not is_native_mob) and bool(cfg["torch_secondary"])
		for n in tree.get_nodes_in_group("tier_torch_primary"):
			if n is Light3D:
				(n as Light3D).visible = allow_t1
		for n in tree.get_nodes_in_group("tier_torch_secondary"):
			if n is Light3D:
				(n as Light3D).visible = allow_t2
		for n in tree.get_nodes_in_group("tier_moonbeam"):
			if n is Node3D:
				(n as Node3D).visible = (not (is_web and current_tier == 0)) and bool(cfg["moonbeams"])
		for n in tree.get_nodes_in_group("tier_mist"):
			if n is Node3D:
				(n as Node3D).visible = (not is_web) and bool(cfg["mist"])
		for n in tree.get_nodes_in_group("tier_particles"):
			if n is GPUParticles3D:
				var gp := n as GPUParticles3D
				var hide_gp: bool = (is_web and current_tier <= 1) or current_tier == 0
				gp.visible = not hide_gp
				gp.emitting = not hide_gp
				if not hide_gp:
					gp.amount_ratio = clampf(float(cfg["particle_ratio"]), 0.15, 1.0)

	ShaderBank.set_global_wind_detail(float(cfg["wind_strength"]), float(cfg["wind_flutter"]))
	return cfg
