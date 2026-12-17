class_name WorldPerfProfile
extends RefCounted
## WATER IRON — Unified 5-Tier MLBB-Style Graphics & Mobile Thermal Budget Engine
## Shared 1:1 across BOTH Open-World & PvP 3D Arena (persisted via SharedHeroProfile["gfx_settings"]):
##   1. 5 Clear Graphics Tiers: 0=ต่ำมาก, 1=ต่ำ, 2=กลาง, 3=สูง, 4=สูงสุด (ALL tiers show 100% of players & PvP bots: max_full_fighters = 120!)
##   2. Fully Independent FPS Cap (Mobile: 30 / 60 / 120 | PC: 30 / 60 / 120 / จอสูงสุด) — NEVER overridden by Graphics Tier!
##   3. Live MLBB Switches: Character Outline, Shadow Mode (OFF / Blob / Real Sun), HD Mode, Camera Height, Screen Shake, Damage Text, Bot VFX Dim, Show FPS

enum Tier {
	ULTRA_LOW = 0,
	LOW = 1,
	MEDIUM = 2,
	HIGH = 3,
	ULTRA = 4,
}

enum ShadowMode {
	OFF = 0,       # ปิดทั้งหมด
	BLOB = 1,      # เงาใต้เท้า (แนะนำ · 0% GPU Shadow Pass!)
	REAL_SUN = 2,  # เงาจริง (Directional Shadow Map + เงาใต้เท้า)
}

const TIER_NAMES_TH: Array[String] = [
	"ต่ำมาก",
	"ต่ำ",
	"กลาง",
	"สูง",
	"สูงสุด",
]

const SHADOW_MODE_NAMES_TH: Array[String] = [
	"ปิด",
	"ใต้เท้า",
	"เงาจริง",
]

const PRESETS: Array[Dictionary] = [
	# 0: ULTRA_LOW (ต่ำมาก — มือถือรุ่นเก่า / ประหยัดแบตสุด, แต่ยังเห็นตัวละคร+บอทครบทุกตัว!)
	{
		"tier": Tier.ULTRA_LOW,
		"label_th": "ต่ำมาก",
		"scaling_3d_pc": 0.70,
		"scaling_3d_mob": 0.48,
		"scaling_3d": 0.70,
		"target_fps": 30,
		"glow_enabled": false,
		"glow_intensity": 0.0,
		"shadow_enabled": false,
		"shadow_max_distance": 48.0,
		"shadow_cast_foliage": false,
		"shadow_cast_mobs": false,
		"world_outline_pass": false,
		"stochastic_terrain_pc": false,
		"stochastic_terrain_mob": false,
		"msaa_pc": Viewport.MSAA_DISABLED,
		"max_omni_lights_pc": 0,
		"max_omni_lights_mob": 0,
		"max_omni_lights": 0,
		"particle_ratio": 0.15,
		"grass_ratio": 0.20,
		"aoi_radius": 32.0,
		"max_world_mobs": 20,
		"max_world_mobs_mob": 10,
		"max_full_fighters": 120,
		"max_vfx_concurrent": 14,
		"zvz_vfx_filter": true,
		"draw_call_budget": 240,
		"vram_budget_mb": 220.0,
	},
	# 1: LOW (ต่ำ — มือถือทั่วไป เน้นลื่น/เย็น)
	{
		"tier": Tier.LOW,
		"label_th": "ต่ำ",
		"scaling_3d_pc": 0.80,
		"scaling_3d_mob": 0.52,
		"scaling_3d": 0.80,
		"target_fps": 60,
		"glow_enabled": false,
		"glow_intensity": 0.0,
		"shadow_enabled": false,
		"shadow_max_distance": 56.0,
		"shadow_cast_foliage": false,
		"shadow_cast_mobs": false,
		"world_outline_pass": false,
		"stochastic_terrain_pc": false,
		"stochastic_terrain_mob": false,
		"msaa_pc": Viewport.MSAA_DISABLED,
		"max_omni_lights_pc": 2,
		"max_omni_lights_mob": 0,
		"max_omni_lights": 2,
		"particle_ratio": 0.35,
		"grass_ratio": 0.40,
		"aoi_radius": 34.0,
		"max_world_mobs": 24,
		"max_world_mobs_mob": 12,
		"max_full_fighters": 120,
		"max_vfx_concurrent": 20,
		"zvz_vfx_filter": true,
		"draw_call_budget": 300,
		"vram_budget_mb": 300.0,
	},
	# 2: MEDIUM (กลาง — ค่าเริ่มต้น iPhone/มือถือเรือธง คมชัด+สมดุล+ไม่ร้อน)
	{
		"tier": Tier.MEDIUM,
		"label_th": "กลาง",
		"scaling_3d_pc": 0.90,
		"scaling_3d_mob": 0.58,
		"scaling_3d": 0.90,
		"target_fps": 60,
		"glow_enabled": false,
		"glow_intensity": 0.0,
		"shadow_enabled": false,
		"shadow_max_distance": 64.0,
		"shadow_cast_foliage": false,
		"shadow_cast_mobs": false,
		"world_outline_pass": false,
		"stochastic_terrain_pc": false,
		"stochastic_terrain_mob": false,
		"msaa_pc": Viewport.MSAA_DISABLED,
		"max_omni_lights_pc": 4,
		"max_omni_lights_mob": 2,
		"max_omni_lights": 4,
		"particle_ratio": 0.60,
		"grass_ratio": 0.65,
		"aoi_radius": 38.0,
		"max_world_mobs": 28,
		"max_world_mobs_mob": 14,
		"max_full_fighters": 120,
		"max_vfx_concurrent": 28,
		"zvz_vfx_filter": false,
		"draw_call_budget": 380,
		"vram_budget_mb": 420.0,
	},
	# 3: HIGH (สูง — ภาพสวยคมชัด Bloom นุ่ม + หญ้า/พาร์ติเคิล 85% + VFX เต็ม แต่เลี่ยงกับดักความร้อนบนมือถือ!)
	{
		"tier": Tier.HIGH,
		"label_th": "สูง",
		"scaling_3d_pc": 1.00,
		"scaling_3d_mob": 0.64,
		"scaling_3d": 1.00,
		"target_fps": 120,
		"glow_enabled": true,
		"glow_intensity": 0.28,
		"shadow_enabled": false,
		"shadow_max_distance": 84.0,
		"shadow_cast_foliage": false,
		"shadow_cast_mobs": true,
		"world_outline_pass_pc": true,
		"world_outline_pass_mob": false,
		"world_outline_pass": true,
		"stochastic_terrain_pc": true,
		"stochastic_terrain_mob": false,
		"msaa_pc": Viewport.MSAA_2X,
		"max_omni_lights_pc": 6,
		"max_omni_lights_mob": 4,
		"max_omni_lights": 6,
		"particle_ratio": 0.85,
		"grass_ratio": 0.85,
		"aoi_radius": 42.0,
		"max_world_mobs": 34,
		"max_world_mobs_mob": 16,
		"max_full_fighters": 120,
		"max_vfx_concurrent": 40,
		"zvz_vfx_filter": false,
		"draw_call_budget": 520,
		"vram_budget_mb": 720.0,
	},
	# 4: ULTRA (สูงสุด — ปลดล็อกเต็มทุกอย่างไม่กั๊กทั้งมือถือและ PC!)
	{
		"tier": Tier.ULTRA,
		"label_th": "สูงสุด",
		"scaling_3d_pc": 1.00,
		"scaling_3d_mob": 0.72,
		"scaling_3d": 1.00,
		"target_fps": 240,
		"glow_enabled": true,
		"glow_intensity": 0.42,
		"shadow_enabled": false,
		"shadow_max_distance": 96.0,
		"shadow_cast_foliage": true,
		"shadow_cast_mobs": true,
		"world_outline_pass_pc": true,
		"world_outline_pass_mob": true,
		"world_outline_pass": true,
		"stochastic_terrain_pc": true,
		"stochastic_terrain_mob": true,
		"msaa_pc": Viewport.MSAA_4X,
		"max_omni_lights_pc": 8,
		"max_omni_lights_mob": 6,
		"max_omni_lights": 8,
		"particle_ratio": 1.00,
		"grass_ratio": 1.00,
		"aoi_radius": 48.0,
		"max_world_mobs": 40,
		"max_world_mobs_mob": 20,
		"max_full_fighters": 120,
		"max_vfx_concurrent": 48,
		"zvz_vfx_filter": false,
		"draw_call_budget": 700,
		"vram_budget_mb": 950.0,
	},
]

# Legacy + Unified Global Runtime Flags (O(1) hot-path reads, zero dict lookup per frame!)
static var mobile_fps_override: int = 0 # Synced with active_cfg["fps_cap"] for backward compatibility
static var active_cfg: Dictionary = {}
static var char_outline_enabled: bool = true
static var shadow_mode_active: int = ShadowMode.BLOB
static var hd_mode_enabled: bool = false
static var camera_high_enabled: bool = false
static var screen_shake_enabled: bool = true
static var damage_text_enabled: bool = true
static var vfx_dim_others_enabled: bool = false
static var show_fps_enabled: bool = false


static func is_native_mobile() -> bool:
	return OS.has_feature("ios") or OS.has_feature("android") or OS.has_feature("mobile")


static func get_preset(tier: int) -> Dictionary:
	return PRESETS[clampi(tier, 0, PRESETS.size() - 1)]


static func get_default_gfx_settings() -> Dictionary:
	var is_mob: bool = is_native_mobile()
	var def_tier: int = detect_default_tier()
	return {
		"gfx_ver": 2,
		"quality_tier": def_tier,
		"fps_cap": 30 if is_mob else 0, # Mobile default 30 FPS (cool), PC default 0 (monitor max)
		"char_outline": not is_mob, # Mobile starts OFF for rock-solid v2.11 boot stability (user can toggle ON live anytime!)
		"shadow_mode": ShadowMode.BLOB, # Recommended grounded blob shadow (0 GPU shadow-map pass!)
		"hd_mode": not is_mob,
		"camera_high": false,
		"screen_shake": true,
		"damage_text": true,
		"vfx_dim_others": is_mob,
		"show_fps": false,
	}


static func normalize_gfx_settings(raw: Dictionary) -> Dictionary:
	var def_c: Dictionary = get_default_gfx_settings()
	var out: Dictionary = def_c.duplicate()
	out["gfx_ver"] = 2
	if raw.has("quality_tier"):
		out["quality_tier"] = clampi(int(raw["quality_tier"]), 0, 4)
	if raw.has("fps_cap"):
		var fc: int = int(raw["fps_cap"])
		if fc in [0, 30, 60, 120]:
			out["fps_cap"] = fc
		else:
			out["fps_cap"] = 60 if fc >= 50 else 30
	if raw.has("char_outline"):
		out["char_outline"] = bool(raw["char_outline"])
	if raw.has("shadow_mode"):
		out["shadow_mode"] = clampi(int(raw["shadow_mode"]), 0, 2)
	if raw.has("hd_mode"):
		out["hd_mode"] = bool(raw["hd_mode"])
	if raw.has("camera_high"):
		out["camera_high"] = bool(raw["camera_high"])
	if raw.has("screen_shake"):
		out["screen_shake"] = bool(raw["screen_shake"])
	if raw.has("damage_text"):
		out["damage_text"] = bool(raw["damage_text"])
	if raw.has("vfx_dim_others"):
		out["vfx_dim_others"] = bool(raw["vfx_dim_others"])
	if raw.has("show_fps"):
		out["show_fps"] = bool(raw["show_fps"])
	return out


static func load_gfx_settings_from_profile(prof: Dictionary) -> Dictionary:
	var raw_sub: Dictionary = prof.get("gfx_settings", {}) as Dictionary if (prof.get("gfx_settings") is Dictionary) else {}
	if not raw_sub.is_empty():
		var norm: Dictionary = normalize_gfx_settings(raw_sub)
		# Rescue any v2.12/v2.13 mobile save that had char_outline=true before mobile-safe shader (v2.14)!
		if is_native_mobile() and int(raw_sub.get("gfx_ver", 1)) < 2:
			norm["char_outline"] = false
			norm["hd_mode"] = false
		sync_runtime_flags(norm)
		return norm
	# Auto-migrate legacy 3-tier keys cleanly (0 -> 0 ULTRA_LOW, 1 -> 2 MEDIUM, 2 -> 3 HIGH)
	var mig: Dictionary = get_default_gfx_settings()
	if prof.has("quality_tier"):
		var old_q: int = int(prof["quality_tier"])
		if old_q <= 0: mig["quality_tier"] = Tier.ULTRA_LOW
		elif old_q == 1: mig["quality_tier"] = Tier.MEDIUM
		elif old_q == 2: mig["quality_tier"] = Tier.HIGH
		else: mig["quality_tier"] = clampi(old_q, 0, 4)
	if prof.has("mobile_fps_60") and is_native_mobile():
		mig["fps_cap"] = 60 if bool(prof["mobile_fps_60"]) else 30
	if prof.has("reduce_motion"):
		mig["screen_shake"] = not bool(prof["reduce_motion"])
	sync_runtime_flags(mig)
	return mig


static func sync_runtime_flags(cfg: Dictionary) -> void:
	active_cfg = normalize_gfx_settings(cfg)
	char_outline_enabled = bool(active_cfg["char_outline"])
	shadow_mode_active = int(active_cfg["shadow_mode"])
	hd_mode_enabled = bool(active_cfg["hd_mode"])
	camera_high_enabled = bool(active_cfg["camera_high"])
	screen_shake_enabled = bool(active_cfg["screen_shake"])
	damage_text_enabled = bool(active_cfg["damage_text"])
	vfx_dim_others_enabled = bool(active_cfg["vfx_dim_others"])
	show_fps_enabled = bool(active_cfg["show_fps"])
	var fc: int = int(active_cfg["fps_cap"])
	mobile_fps_override = fc


static func apply_fps_cap(fps_cap: int) -> int:
	## 100% independent FPS limiter — NEVER overridden by Graphics Tier!
	var is_mob: bool = is_native_mobile()
	var eff: int = fps_cap
	if is_mob:
		if eff <= 0:
			eff = 60
		eff = clampi(eff, 30, 120)
	else:
		if eff <= 0:
			# 0 = Match monitor refresh rate on PC (up to 240 Hz)
			eff = 240
			if DisplayServer.get_name() != "headless":
				var hz: float = DisplayServer.screen_get_refresh_rate()
				if hz >= 30.0 and hz <= 500.0:
					eff = int(ceil(hz))
	Engine.max_fps = eff
	return eff


static func get_effective_preset(tier: int, gfx_cfg: Dictionary = {}) -> Dictionary:
	var eff_t: int = clampi(tier, 0, PRESETS.size() - 1)
	var p: Dictionary = get_preset(eff_t).duplicate()
	var cfg: Dictionary = active_cfg if gfx_cfg.is_empty() else normalize_gfx_settings(gfx_cfg)
	if cfg.is_empty():
		cfg = get_default_gfx_settings()
	var is_mob: bool = is_native_mobile()
	var sh_mode: int = int(cfg.get("shadow_mode", ShadowMode.BLOB))
	var hd_on: bool = bool(cfg.get("hd_mode", not is_mob))
	var dim_vfx: bool = bool(cfg.get("vfx_dim_others", is_mob))

	p["scaling_3d"] = float(p["scaling_3d_mob"] if is_mob else p["scaling_3d_pc"])
	if hd_on:
		p["scaling_3d"] = minf(0.78 if is_mob else 1.00, float(p["scaling_3d"]) + 0.06)
	# Avoid HDR RGBA16F Bloom VRAM spike on iOS/Android Tiers 0..3 (reserve mobile Bloom strictly for Tier 4 Ultra!)
	if is_mob and eff_t < Tier.ULTRA:
		p["glow_enabled"] = false
	p["max_omni_lights"] = int(p["max_omni_lights_mob"] if is_mob else p["max_omni_lights_pc"])
	if is_mob and p.has("max_world_mobs_mob"):
		p["max_world_mobs"] = int(p["max_world_mobs_mob"])
	if p.has("world_outline_pass_mob"):
		p["world_outline_pass"] = bool(p["world_outline_pass_mob"] if is_mob else p["world_outline_pass_pc"])
	p["stochastic_terrain"] = bool(p["stochastic_terrain_mob"] if is_mob else p["stochastic_terrain_pc"])
	p["shadow_enabled"] = (sh_mode == ShadowMode.REAL_SUN)
	p["blob_shadows_enabled"] = (sh_mode >= ShadowMode.BLOB)
	p["shadow_cast_mobs"] = (sh_mode == ShadowMode.REAL_SUN) and (eff_t >= Tier.HIGH)
	p["shadow_cast_foliage"] = (sh_mode == ShadowMode.REAL_SUN) and (eff_t >= Tier.ULTRA)
	p["zvz_vfx_filter"] = dim_vfx or (eff_t <= Tier.LOW)
	p["target_fps"] = int(cfg.get("fps_cap", 30 if is_mob else 0))
	return p


static func compute_mobile_3d_scale(tier: int, base_sc: float) -> float:
	var is_mob: bool = is_native_mobile()
	var sc3d: float = clampf(base_sc, 0.45, 1.00)
	if is_mob:
		var win_sz_p: Vector2i = DisplayServer.window_get_size()
		var long_px: int = maxi(win_sz_p.x, win_sz_p.y)
		var short_px: int = mini(win_sz_p.x, win_sz_p.y)
		if long_px >= 2400 or short_px >= 1200:
			# 3x Retina (iPhone 12 Pro Max 2778x1284): proven safe VRAM envelope (0.48 .. 0.78)
			return clampf(sc3d, 0.48, 0.78)
		# Lower-res phones (720p-1080p) get a slight clarity boost so UI+3D stays crisp
		return clampf(sc3d + 0.10, 0.58, 0.95)
	elif DisplayServer.get_name() != "headless":
		var win_sz_d: Vector2i = DisplayServer.window_get_size()
		if (maxi(win_sz_d.x, win_sz_d.y) >= 2400 or mini(win_sz_d.x, win_sz_d.y) >= 1400) and tier <= Tier.MEDIUM:
			sc3d = minf(sc3d, 0.80)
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
	## Hardware-accurate 5-tier auto-detection (0=ULTRA_LOW .. 4=ULTRA)
	if is_native_mobile():
		var scr_sz: Vector2i = DisplayServer.screen_get_size()
		var short_px: int = mini(scr_sz.x, scr_sz.y)
		var ram_gb: float = get_physical_ram_gb()
		var gpu_m: String = RenderingServer.get_video_adapter_name().to_lower()
		if is_budget_mobile_gpu(gpu_m):
			return Tier.LOW
		if OS.has_feature("ios"):
			if ram_gb > 0.1 and ram_gb < 3.5:
				return Tier.LOW
			return Tier.MEDIUM if (ram_gb >= 3.5 or short_px >= 828) else Tier.LOW
		if ram_gb > 0.1 and ram_gb < 4.5:
			return Tier.LOW
		if short_px >= 1080 and OS.get_processor_count() >= 6:
			return Tier.MEDIUM
		return Tier.LOW
	var gpu: String = RenderingServer.get_video_adapter_name().to_lower()
	if gpu.contains("hd graphics 2") or gpu.contains("hd graphics 3") or gpu.contains("hd graphics 4") or gpu.contains("gma") or gpu.contains("llvmpipe") or gpu.contains("swiftshader") or gpu.contains("microsoft basic"):
		return Tier.ULTRA_LOW
	if gpu.contains("intel") or gpu.contains("uhd graphics") or gpu.contains("hd graphics") or gpu.contains("iris") or gpu.contains("geforce gt ") or gpu.contains("mx1") or gpu.contains("mx2") or gpu.contains("mx3"):
		return Tier.MEDIUM
	if gpu.contains("gtx 6") or gpu.contains("gtx 7") or gpu.contains("gtx 8") or gpu.contains("gtx 95") or gpu.contains("gtx 96") or gpu.contains("gtx 105") or gpu.contains("rx 460") or gpu.contains("rx 550") or gpu.contains("rx 560") or gpu.contains("vega"):
		return Tier.MEDIUM
	if gpu.contains("rtx 40") or gpu.contains("rtx 50") or gpu.contains("rtx 308") or gpu.contains("rtx 309") or gpu.contains("rx 78") or gpu.contains("rx 79"):
		return Tier.ULTRA
	return Tier.HIGH


static func apply_to_world(
	tier: int,
	viewport: Viewport,
	env_res: Environment,
	sun_light: DirectionalLight3D,
	world_root: Node3D,
	rain_node: MultiMeshInstance3D = null,
	wildlife_pack: Dictionary = {},
	atmo_pack: Dictionary = {},
	alt_mist_pack: Dictionary = {},
	gfx_cfg: Dictionary = {}
) -> Dictionary:
	## Zero-Reload Live Application of 5-Tier MLBB Graphics Settings (100% lossless round-trip!)
	var cfg: Dictionary = active_cfg.duplicate() if gfx_cfg.is_empty() else normalize_gfx_settings(gfx_cfg)
	if cfg.is_empty():
		cfg = get_default_gfx_settings()
	cfg["quality_tier"] = clampi(tier, 0, 4)
	sync_runtime_flags(cfg)

	var p: Dictionary = get_effective_preset(tier, cfg)
	var is_native_mob: bool = is_native_mobile()
	var use_shadows: bool = bool(p["shadow_enabled"])
	var show_blobs: bool = bool(p["blob_shadows_enabled"])
	var hd_on: bool = bool(cfg["hd_mode"])

	# 1. Viewport 3D Render Scale + PC MSAA + Shadow Atlas Size
	if viewport != null:
		viewport.msaa_3d = Viewport.MSAA_DISABLED if is_native_mob else (p["msaa_pc"] as Viewport.MSAA)
		viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
		viewport.use_taa = false
		viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		viewport.scaling_3d_scale = compute_mobile_3d_scale(tier, float(p["scaling_3d"]))
	if DisplayServer.get_name() != "headless":
		var shadow_16bit: bool = (not use_shadows) or is_native_mob or (tier < Tier.ULTRA)
		var atlas_sz: int = (2048 if tier >= Tier.HIGH else 1024) if use_shadows else 256
		RenderingServer.directional_shadow_atlas_set_size(atlas_sz, shadow_16bit)

	# 2. Independent FPS Cap (NEVER overridden by Graphics Tier!)
	apply_fps_cap(int(cfg["fps_cap"]))

	# 3. Post-Process Glow/Bloom, Fog, Color Grading & Real Sun Shadow Toggle
	if env_res != null:
		env_res.glow_enabled = bool(p["glow_enabled"])
		if env_res.glow_enabled:
			env_res.glow_intensity = float(p.get("glow_intensity", 0.28))
		env_res.fog_enabled = (not is_native_mob) and (tier >= Tier.MEDIUM)
		env_res.adjustment_enabled = hd_on or (tier >= Tier.HIGH)
		env_res.tonemap_mode = Environment.TONE_MAPPER_ACES if (hd_on or tier >= Tier.HIGH) else Environment.TONE_MAPPER_FILMIC
	if sun_light != null:
		sun_light.shadow_enabled = use_shadows
		if use_shadows:
			sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
			sun_light.directional_shadow_max_distance = float(p["shadow_max_distance"])
			sun_light.shadow_bias = 0.05
			sun_light.shadow_normal_bias = 1.6

	# 4. Particle MultiMeshes (Rain, Butterflies, Birds, Pollen, Altitude Mist, Falling Leaves)
	var pr: float = float(p["particle_ratio"])
	_scale_mm_visible(rain_node, pr, 24)
	for pack in [wildlife_pack, atmo_pack, alt_mist_pack]:
		for k in pack.keys():
			if pack[k] is MultiMeshInstance3D:
				_scale_mm_visible(pack[k] as MultiMeshInstance3D, pr, 2)

	# 5. Scene-Wide Batched MultiMeshes, World Outlines, Blob Shadow Toggle & Safe Distance Culling
	if world_root != null:
		var gr: float = float(p["grass_ratio"])
		var allow_fol_sh: bool = bool(p["shadow_cast_foliage"])
		var allow_world_out: bool = bool(p.get("world_outline_pass", false))
		var touched_mats: Dictionary = {}
		var stack: Array[Node] = [world_root]
		while not stack.is_empty():
			var cur: Node = stack.pop_back()
			if cur is MultiMeshInstance3D:
				var mmi := cur as MultiMeshInstance3D
				var nm: String = mmi.name.to_lower()
				var want_mm_cull: bool = is_native_mob and tier <= Tier.MEDIUM
				if nm.contains("contact_shadow") or nm.contains("root_ao"):
					mmi.visible = show_blobs
				if nm.contains("grass") or nm.contains("flower") or nm.contains("tuft") or nm.contains("spray") or nm.contains("mist"):
					_scale_mm_visible(mmi, gr if (nm.contains("grass") or nm.contains("flower") or nm.contains("tuft")) else pr, 1)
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
				_toggle_mat_outline(mmi.material_override, allow_world_out, touched_mats)
			elif cur is MeshInstance3D:
				var mi := cur as MeshInstance3D
				var pnm: String = mi.name.to_lower()
				var par_node: Node = mi.get_parent()
				var par_nm: String = par_node.name.to_lower() if par_node != null else ""
				if pnm.contains("blobshadow") or pnm.contains("blob_shadow"):
					mi.visible = show_blobs
				var is_rigged_char: bool = (par_node is Skeleton3D) or (par_node != null and par_node.get_parent() is Skeleton3D)
				var is_char_node: bool = is_rigged_char or pnm.contains("hero") or pnm.contains("mech") or pnm.contains("npc") or pnm.contains("mob") or pnm.contains("monster") or pnm.contains("pvp") or par_nm.contains("hero") or par_nm.contains("mech") or par_nm.contains("npc") or par_nm.contains("monster") or par_nm.contains("pvp")
				var use_out: bool = char_outline_enabled if is_char_node else allow_world_out
				_toggle_mat_outline(mi.material_override, use_out, touched_mats)
				if mi.mesh != null:
					for surf_i in range(mi.mesh.get_surface_count()):
						_toggle_mat_outline(mi.get_surface_override_material(surf_i), use_out, touched_mats)
						_toggle_mat_outline(mi.mesh.surface_get_material(surf_i), use_out, touched_mats)
				else:
					for surf_i in range(mi.get_surface_override_material_count()):
						_toggle_mat_outline(mi.get_surface_override_material(surf_i), use_out, touched_mats)
				var is_core_surf: bool = is_char_node or (
					pnm.contains("terrain") or pnm.contains("batchedbark") or pnm.contains("water") or pnm.contains("stream")
					or pnm.contains("bridge") or pnm.contains("stair") or pnm.contains("vfx")
					or pnm.contains("pet") or pnm.contains("cavern") or pnm.contains("waystone") or pnm.contains("gate")
					or pnm.contains("deck") or pnm.contains("orb") or pnm.contains("ring") or pnm.contains("shadow")
					or pnm.contains("tent") or pnm.contains("camp") or pnm.contains("fire") or pnm.contains("anvil")
					or par_nm.contains("vfx") or par_nm.contains("pet") or par_nm.contains("camp")
				)
				if not is_core_surf:
					mi.visibility_range_end = 82.0 if (is_native_mob and tier <= Tier.MEDIUM) else (96.0 if tier <= Tier.LOW else 0.0)
				else:
					mi.visibility_range_end = 0.0
			for ch in cur.get_children():
				stack.append(ch)
	return p


static func apply_blob_shadows_to_subtree(root_n: Node, show_blobs: bool) -> void:
	if root_n == null or not is_instance_valid(root_n):
		return
	var stack: Array[Node] = [root_n]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is Node3D:
			var nm: String = cur.name.to_lower()
			if nm.contains("blobshadow") or nm.contains("blob_shadow") or nm.contains("contact_shadow") or nm.contains("root_ao"):
				(cur as Node3D).visible = show_blobs
		for ch in cur.get_children():
			stack.append(ch)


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
				# Never mutate a shared cached outline ShaderMaterial's next_pass in-place; cache a per-material X-Ray wrapper!
				var bnp_x: Material = mat.get_meta("_base_np_xray") as Material if mat.has_meta("_base_np_xray") else null
				if bnp_x == null:
					bnp_x = bnp.duplicate() as Material
					mat.set_meta("_base_np_xray", bnp_x)
				bnp_x.next_pass = live_xray
				mat.next_pass = bnp_x
			else:
				if bnp != null and _is_xray_pass(bnp.next_pass):
					bnp.next_pass = null
				mat.next_pass = bnp
		else:
			if bnp != null and _is_xray_pass(bnp.next_pass):
				bnp.next_pass = null
			mat.next_pass = live_xray


static func apply_outline_budget_to_subtree(root_n: Node, allow_outline: bool) -> void:
	## Strips or restores next_pass ink outlines on 3D rigs (Hero, PvP bots, monsters, mechs, weapons) cleanly!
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
	var aoi_r: float = float(preset.get("aoi_radius", 32.0))
	var aoi_r2: float = aoi_r * aoi_r
	var max_full: int = int(preset.get("max_full_fighters", 120))
	var scored: Array = []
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
	if is_mine or is_enemy_telegraph:
		return true
	var max_vfx: int = int(preset.get("max_vfx_concurrent", 20))
	if active_vfx_count >= max_vfx:
		return false
	if bool(preset.get("zvz_vfx_filter", false)):
		return is_ally_heal and active_vfx_count < int(max_vfx * 0.75)
	return true
