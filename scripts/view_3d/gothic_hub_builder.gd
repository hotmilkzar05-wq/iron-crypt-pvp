class_name GothicHubBuilder
extends RefCounted
## IRON CRYPT — Concept-Art-Matched Sunlit Sanctuary Island ("เกาะวิหารจักรกลรูน")!
## Matches `concept_03_full_world_panorama`, `concept_02_buildings_and_ruins`, and `concept_01_trees_and_mountains`:
## - Seamless Hand-Painted Cobblestone Town Plaza + Winding Stone Roads feathering organically into Velvet Emerald Meadow!
## - Medieval Stone-and-Timber Village (Townhouses, Guild Hall Tavern, Artisan Blacksmith, Striped Market Stalls, Spinning Runic Windmill on Grassy Hill!)
## - Central Ancient Carved Stone Rune-Mech Awakening Plinth + 5 Live Breathing 3D Showcase Mechs!
## - Mossy Cliff Mountain Backdrop (North/NW) + NE Twilight Rift Forest with 3 Glowing Rune Fissures (Gold, Cyan, Violet)!
## - 4 Grand Functional Warp Portals framed by Mossy Stone Archways, Tilted Obelisks, Banners & Warm Lanterns!
## - 100% Open South/Foreground Sightline & Crystal-Clear Combat Readability at 60 FPS!

const RigLoader := preload("res://scripts/systems/gothic_rig_loader.gd")
const ShaderBank := preload("res://scripts/systems/gothic_shader_bank.gd")
const Foliage := preload("res://scripts/systems/gothic_foliage_builder.gd")
const Landmarks := preload("res://scripts/view_3d/gothic_hub_landmarks.gd")
const Overlay := preload("res://scripts/view_3d/gothic_combat_overlay.gd")
const MechReg := preload("res://scripts/data/mech_registry.gd")


static func _make_toon_mat(col: Color, rough: float = 0.88) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = maxf(0.78, rough)
	m.metallic_specular = 0.12
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	m.rim_enabled = true
	m.rim = 0.06
	return m


static func _build_spinning_windmill_sails(parent: Node3D, pos: Vector3) -> Node3D:
	## Clean rotating 4-blade warm-linen & dark-wood lattice windmill sails (zero blinding white blowout!)
	var pivot := Node3D.new()
	pivot.position = pos
	parent.add_child(pivot)
	var wood_m := _make_toon_mat(Color(0.46, 0.29, 0.16), 0.88)
	var sail_m := _make_toon_mat(Color(0.72, 0.64, 0.49), 0.94)
	var brass_m := _make_toon_mat(Color(0.76, 0.58, 0.22), 0.68)

	var hub_c := MeshInstance3D.new()
	var hc := CylinderMesh.new()
	hc.top_radius = 0.28; hc.bottom_radius = 0.28; hc.height = 0.36; hc.radial_segments = 14
	hub_c.mesh = hc
	hub_c.rotation_degrees.x = 90.0
	hub_c.material_override = brass_m
	pivot.add_child(hub_c)

	var ring_m := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.86; tm.outer_radius = 0.98; tm.rings = 24; tm.ring_segments = 8
	ring_m.mesh = tm
	ring_m.rotation_degrees.x = 90.0
	ring_m.material_override = brass_m
	pivot.add_child(ring_m)

	for bi in range(4):
		var arm := Node3D.new()
		arm.rotation_degrees.z = float(bi) * 90.0 + 22.0
		pivot.add_child(arm)
		var spar := MeshInstance3D.new()
		var sb := BoxMesh.new()
		sb.size = Vector3(0.14, 2.55, 0.10)
		spar.mesh = sb
		spar.position = Vector3(0.0, 1.32, 0.0)
		spar.material_override = wood_m
		arm.add_child(spar)
		var cloth := MeshInstance3D.new()
		var cb := BoxMesh.new()
		cb.size = Vector3(0.54, 1.85, 0.05)
		cloth.mesh = cb
		cloth.position = Vector3(0.28, 1.56, 0.02)
		cloth.material_override = sail_m
		arm.add_child(cloth)
		# Crisp dark-wood lattice cross-ribs over the linen sail so every blade reads with storybook craft!
		for ri in range(4):
			var rib := MeshInstance3D.new()
			var rb := BoxMesh.new()
			rb.size = Vector3(0.58, 0.06, 0.08)
			rib.mesh = rb
			rib.position = Vector3(0.27, 0.82 + float(ri) * 0.48, 0.03)
			rib.material_override = wood_m
			arm.add_child(rib)
	return pivot


static func build_sanctuary_hub(world_root: Node3D, light_mobile: bool = false) -> Dictionary:
	var hub := Node3D.new()
	hub.name = "GothicSanctuaryHub"
	world_root.add_child(hub)

	var obstacles: Array[Dictionary] = []
	var portals: Array[Dictionary] = []
	var showcase_mechs: Array[Dictionary] = []
	var spin_nodes: Array[Dictionary] = []

	# 1. SEAMLESS 4x4 CHUNKED ISLAND GROUND (16x 36x36m tiles -> unlocks 8 real 3D OmniLights per zone in GLES3 with ZERO seams!)
	var ground_mat: ShaderMaterial = ShaderBank.make_sanctuary_island_ground_material()
	var pm_tile := PlaneMesh.new()
	pm_tile.size = Vector2(36.0, 36.0)
	for gx_i in range(4):
		for gz_i in range(4):
			var tile_mi := MeshInstance3D.new()
			tile_mi.mesh = pm_tile
			tile_mi.material_override = ground_mat
			tile_mi.position = Vector3(-54.0 + float(gx_i) * 36.0, 0.0, -54.0 + float(gz_i) * 36.0)
			hub.add_child(tile_mi)

	# 2. CENTERPIECE: Ancient Carved Stone Rune-Mech Awakening Plinth (`0, 0, -2.2`) — Textured with Hand-Painted Carved Stone!
	var altar_pos := Vector3(0.0, 0.0, -2.2)
	var cob_tex_p: Texture2D = ShaderBank._load_image_tex_safe("res://assets/textures/ground_cobble_plaza.jpg")
	var plinth_stone_m := _make_toon_mat(Color(0.68, 0.65, 0.58), 0.94)
	var plinth_trim_m := _make_toon_mat(Color(0.50, 0.48, 0.42), 0.96)
	plinth_stone_m.rim_enabled = false
	plinth_trim_m.rim_enabled = false
	if cob_tex_p != null:
		plinth_stone_m.albedo_texture = cob_tex_p
		plinth_stone_m.uv1_scale = Vector3(2.4, 2.4, 2.4)
		plinth_trim_m.albedo_texture = cob_tex_p
		plinth_trim_m.uv1_scale = Vector3(3.0, 3.0, 3.0)
	for tier_cfg in [
		[3.15, 3.38, 0.10, 0.05, plinth_trim_m],
		[2.50, 2.66, 0.14, 0.08, plinth_stone_m],
	]:
		var tm_p := MeshInstance3D.new()
		var cp := CylinderMesh.new()
		cp.top_radius = float(tier_cfg[0]); cp.bottom_radius = float(tier_cfg[1])
		cp.height = float(tier_cfg[2]); cp.radial_segments = 36
		tm_p.mesh = cp
		tm_p.position = altar_pos + Vector3(0.0, float(tier_cfg[3]), 0.0)
		tm_p.material_override = tier_cfg[4] as Material
		hub.add_child(tm_p)

	# Delicate warm brass-gold & sky-cyan rune engravings inset into the stone plinth (soft & tasteful!)
	var disc_outer := ShaderBank.make_rune_circle_disc(5.4, Color(0.94, 0.76, 0.26, 0.52), 0.30, 0.16)
	disc_outer.position = Vector3(altar_pos.x, 0.16, altar_pos.z)
	hub.add_child(disc_outer)
	var disc_inner := ShaderBank.make_rune_circle_disc(3.4, Color(0.24, 0.82, 0.96, 0.48), -0.48, 0.17)
	disc_inner.position = Vector3(altar_pos.x, 0.17, altar_pos.z)
	hub.add_child(disc_inner)

	var st_station: Node3D = RigLoader.instantiate_prop("res://assets/models/mechs/Robot_ChargingStation.gltf")
	if st_station != null:
		st_station.position = altar_pos + Vector3(0.0, 0.14, -1.25)
		st_station.scale = Vector3(0.68, 0.68, 0.68)
		hub.add_child(st_station)
		_add_obs(obstacles, altar_pos + Vector3(0.0, 0.0, -1.25), 0.90)

	# Subtle warm golden sunbeam slanting over the Central Awakening Plinth (skipped on Mobile Web to save overdraw!)
	if not light_mobile:
		var main_beam: MeshInstance3D = ShaderBank.make_moonbeam_shaft(4.2, 11.5, Color(1.00, 0.94, 0.72, 0.09))
		main_beam.position = altar_pos + Vector3(-1.4, 5.0, 0.0)
		main_beam.rotation_degrees = Vector3(0.0, 28.0, -16.0)
		hub.add_child(main_beam)

	# 5 Live Breathing 3D User-Approved Showcase Mechs flanking the Central Plinth (skipped on Mobile Web -> saves 5 full rigged skeletons!)
	var mech_plinths: Array = [
		["blade_bot",      0, Vector3(-4.6, 0.0, -3.2),  0.42, Color(0.94, 0.24, 0.30, 0.56)],
		["clanker",        0, Vector3(-2.3, 0.0, -4.9),  0.20, Color(0.76, 0.82, 0.92, 0.54)],
		["shotgun_bot",    0, Vector3( 0.0, 0.0, -5.6),  0.00, Color(0.24, 0.56, 0.98, 0.56)],
		["plasma_trooper", 0, Vector3( 2.3, 0.0, -4.9), -0.20, Color(0.98, 0.80, 0.22, 0.56)],
		["arcane_orb",     0, Vector3( 4.6, 0.0, -3.2), -0.42, Color(0.22, 0.90, 0.52, 0.56)],
	]
	if not light_mobile:
		for mp in mech_plinths:
			var ppos: Vector3 = mp[2] as Vector3
			var plinth: Node3D = RigLoader.instantiate_prop("res://assets/models/graveyard/altar-stone.glb")
			if plinth != null:
				plinth.position = ppos
				plinth.scale = Vector3(1.08, 0.42, 1.08)
				hub.add_child(plinth)
			var disc := ShaderBank.make_rune_circle_disc(1.95, mp[4] as Color, 0.72, 0.20)
			disc.position = Vector3(ppos.x, 0.20, ppos.z)
			hub.add_child(disc)
			var mpack: Dictionary = RigLoader.build_mech_rig(str(mp[0]), int(mp[1]))
			if not mpack.is_empty():
				var mroot: Node3D = mpack["root"] as Node3D
				mroot.position = ppos + Vector3(0.0, 0.20, 0.0)
				mroot.rotation.y = float(mp[3])
				mroot.scale = Vector3(0.45, 0.45, 0.45)
				hub.add_child(mroot)
				showcase_mechs.append(mpack)
			_add_obs(obstacles, ppos, 0.92)

	# 3. CONCEPT ART MEDIEVAL VILLAGE (Terracotta Townhouses, Guild Hall, Blacksmith, Striped Stalls, Spinning Windmill!)
	# Placed along NW / N / W rims so Screen-TOP & Screen-LEFT are lush storybook architecture & Screen-BOTTOM stays 100% open!
	# 3A. Runic Windmill perched on a lush grassy hillock (Trimmed base radius 3.45 so it never overlaps adjacent cottage!)
	var wm_pos := Vector3(-9.6, 0.0, -9.8)
	var wm_hill := MeshInstance3D.new()
	var wh_m := CylinderMesh.new()
	wh_m.top_radius = 2.4; wh_m.bottom_radius = 3.45; wh_m.height = 0.92; wh_m.radial_segments = 24
	wm_hill.mesh = wh_m
	wm_hill.position = wm_pos + Vector3(0.0, 0.38, 0.0)
	var wm_grass_mat := StandardMaterial3D.new()
	wm_grass_mat.albedo_texture = ShaderBank._load_image_tex_safe("res://assets/textures/ground_velvet_grass.jpg")
	wm_grass_mat.albedo_color = Color(0.56, 0.78, 0.42)
	wm_grass_mat.uv1_scale = Vector3(2.8, 2.8, 2.8)
	wm_grass_mat.roughness = 0.95
	wm_hill.material_override = wm_grass_mat
	hub.add_child(wm_hill)
	var wm_bld: Node3D = RigLoader.instantiate_prop("res://assets/models/town/building_windmill_red.gltf")
	if wm_bld != null:
		wm_bld.position = wm_pos + Vector3(0.0, 0.82, 0.0)
		wm_bld.rotation.y = 0.78
		wm_bld.scale = Vector3(3.35, 3.35, 3.35)
		hub.add_child(wm_bld)
		var sails := _build_spinning_windmill_sails(wm_bld, Vector3(0.0, 1.38, 0.56))
		sails.scale = Vector3(0.56, 0.56, 0.56)
		RigLoader.apply_storybook_building_detail(wm_bld, 0.044, Color(0.11, 0.08, 0.08, 1.0))
		spin_nodes.append({"node": sails, "axis": "z", "speed": 0.65})
		_add_obs(obstacles, wm_pos, 2.85)

	# 3B. Real Storybook-Scale Stone-and-Timber Townhouses, Guild Hall Tavern & Blacksmith Forge
	# Audited 100% overlap-free spacing against ALL 4 Portals, Windmill Hillock & Twin Gatehouse Towers!
	var town_buildings: Array = [
		["res://assets/models/town/building_tavern_red.gltf",     Vector3(-16.2, 0.0,  0.8),  1.15, 3.65, 2.55],
		["res://assets/models/town/building_home_A_red.gltf",     Vector3( -4.8, 0.0, -13.4), 0.30, 3.55, 2.25],
		["res://assets/models/town/building_home_B_red.gltf",     Vector3(  6.4, 0.0, -12.6),-0.42, 3.55, 2.25],
		["res://assets/models/town/building_blacksmith_red.gltf", Vector3(-12.4, 0.0,  7.6),  1.62, 3.45, 2.35],
		["res://assets/models/town/building_home_A_red.gltf",     Vector3( 14.6, 0.0,  1.6), -1.25, 3.35, 2.15],
		["res://assets/models/town/building_market_red.gltf",     Vector3(-17.8, 0.0, -10.6), 0.78, 3.35, 2.25],
		# Stone Gatehouse Towers framing the NE Road out toward the 3 Rune Rifts (exact Concept Art match!)
		["res://assets/models/town/building_tower_A_red.gltf",    Vector3(  8.6, 0.0, -7.8), -0.55, 2.85, 1.40],
		["res://assets/models/town/building_tower_A_red.gltf",    Vector3( 11.4, 0.0, -2.4), -0.55, 2.85, 1.40],
	]
	for tb in town_buildings:
		var b_nd: Node3D = RigLoader.instantiate_prop(str(tb[0]))
		if b_nd != null:
			b_nd.position = tb[1] as Vector3
			b_nd.rotation.y = float(tb[2])
			var bsc: float = float(tb[3])
			b_nd.scale = Vector3(bsc, bsc, bsc)
			RigLoader.apply_storybook_building_detail(b_nd, 0.044, Color(0.11, 0.08, 0.08, 1.0))
			hub.add_child(b_nd)
			_add_obs(obstacles, tb[1] as Vector3, float(tb[4]))
	# Warm Forge Fire beside the Blacksmith + Cozy Rising Chimney Smoke Wisps (skipped on Mobile Web!)
	if not light_mobile:
		ShaderBank.spawn_living_torch_flame(hub, Vector3(-10.4, 0.72, 6.4), Color(1.00, 0.56, 0.16), 7.5, true)
		_spawn_chimney_smoke(hub, Vector3(-12.2, 4.85, 7.2), 14, 0.42) # Blacksmith Forge Chimney
		_spawn_chimney_smoke(hub, Vector3(-4.6,  4.40,-13.3), 10, 0.30) # NW Red-Roofed Cottage Chimney
		_spawn_chimney_smoke(hub, Vector3(-16.1, 5.10, 0.8), 10, 0.32) # Guild Tavern Chimney

	# 3C. Lively Artisan Market Stalls (Striped Red & Green Awnings), Carts & Warm Village Lanterns
	var village_props: Array = [
		["res://assets/models/town/stall-red.glb",   Vector3(-9.6, 0.0, -3.2), 1.05, 1.38, 0.90],
		["res://assets/models/town/stall-green.glb", Vector3(-9.8, 0.0,  0.2), 1.32, 1.38, 0.90],
		["res://assets/models/town/cart.glb",        Vector3(-8.4, 0.0,  4.8), 0.52, 1.25, 0.85],
		["res://assets/models/town/stall-red.glb",   Vector3( 8.6, 0.0,  2.8),-1.10, 1.35, 0.90],
		["res://assets/models/town/lantern.glb",     Vector3(-6.2, 0.0, -6.4), 0.00, 1.35, 0.35],
		["res://assets/models/town/lantern.glb",     Vector3( 6.4, 0.0, -6.2), 0.00, 1.35, 0.35],
		["res://assets/models/town/lantern.glb",     Vector3(-7.4, 0.0,  3.2), 0.00, 1.35, 0.35],
		["res://assets/models/town/lantern.glb",     Vector3( 7.6, 0.0,  0.2), 0.00, 1.35, 0.35],
	]
	for vp in village_props:
		var p_nd: Node3D = RigLoader.instantiate_prop(str(vp[0]))
		if p_nd != null:
			p_nd.position = vp[1] as Vector3
			p_nd.rotation.y = float(vp[2])
			var psc: float = float(vp[3])
			p_nd.scale = Vector3(psc, psc, psc)
			RigLoader.apply_storybook_building_detail(p_nd, 0.032, Color(0.11, 0.08, 0.08, 1.0))
			hub.add_child(p_nd)
			_add_obs(obstacles, vp[1] as Vector3, float(vp[4]))
			if str(vp[0]).find("lantern") >= 0:
				ShaderBank.spawn_living_torch_flame(hub, (vp[1] as Vector3) + Vector3(0.0, 1.48, 0.0), Color(1.00, 0.74, 0.28), 12.5, true, 1.48, 6.2)

	# 3D. Blazing Gothic Wrought-Iron Torch Brazier Stands illuminating the Dark Town Plaza, Cottages & Roads!
	var town_torches: Array[Vector3] = [
		Vector3(-5.8, 0.0,  2.8), # SW Central Plaza
		Vector3( 5.8, 0.0,  3.2), # SE Central Plaza
		Vector3(-12.6, 0.0, 0.6), # Tavern Entrance
		Vector3( -3.6, 0.0,-9.8), # North Cottage / Windmill Fork
		Vector3(  5.2, 0.0,-9.2), # NE Gatehouse Approach
		Vector3(-10.2, 0.0, 9.6), # Blacksmith Yard
		Vector3( 11.2, 0.0, 1.8), # East Cottage Entry
		Vector3(  0.0, 0.0, 7.6), # South Plaza Archway
	]
	for tt in town_torches:
		ShaderBank.spawn_torch_stand(hub, tt, Color(1.00, 0.62, 0.20), 12.5, true)
		_add_obs(obstacles, tt, 0.36)

	# 4. 3 GLOWING RUNE FISSURES IN THE NE TWILIGHT RIFT ZONE (Gold, Cyan, Violet — Exact Panorama Top-Right!)
	var rift_defs: Array = [
		[Vector3(14.5, 0.0, -13.2), Color(1.00, 0.84, 0.24), 2.7, 6.8],
		[Vector3(18.6, 0.0, -9.6),  Color(0.28, 0.96, 1.00), 2.6, 6.5],
		[Vector3(19.8, 0.0, -4.2),  Color(0.76, 0.36, 1.00), 2.8, 7.0],
	]
	for rd in rift_defs:
		var rf: Node3D = ShaderBank.make_rune_rift_fissure(rd[1] as Color, float(rd[2]), float(rd[3]))
		rf.position = rd[0] as Vector3
		hub.add_child(rf)

	# 5. 4 MASSIVE GLOWING WARP PORTALS (Preserved 100% Functional with Mossy Arches, Banners & Soft Rune Pads!)
	var portal_defs: Array[Dictionary] = [
		{
			"id": "wardrobe_hangar",
			"title_th": "🚪 1. ห้องลองชุด & หุ่นยนต์ 3D",
			"sub_th": "ซูมชัดเต็มตา · หุ่น 5 รุ่น 5 อาวุธ · ท่าครบทุกท่า",
			"world_pos": Vector3(-13.8, 0.0, -5.6),
			"rot_y": 0.62,
			"col": Color(0.28, 0.92, 1.00),
			"core_col": Color(1.00, 0.88, 0.42),
			"banner": "res://assets/models/dungeon/banner_patternA_blue.gltf",
		},
		{
			"id": "pvp_siege",
			"title_th": "🚪 2. ศึกชิงธง PvP / GvG",
			"sub_th": "วาปย่อย: ชิงธง 1 ธง / 1 ธง + กำแพงปราสาท",
			"world_pos": Vector3(13.6, 0.0, -6.8),
			"rot_y": -0.58,
			"col": Color(1.00, 0.32, 0.28),
			"core_col": Color(1.00, 0.78, 0.24),
			"banner": "res://assets/models/dungeon/banner_patternA_red.gltf",
		},
		{
			"id": "gauntlet_road",
			"title_th": "🚪 3. ทางยาวล่ามอนสเตอร์",
			"sub_th": "มอนครบทุกตัว · ปาร์ตี้ช่วย · เซฟโซนแค่จุดเกิด",
			"world_pos": Vector3(12.8, 0.0, 7.6),
			"rot_y": -2.35,
			"col": Color(0.78, 0.38, 1.00),
			"core_col": Color(0.36, 0.98, 0.68),
			"banner": "res://assets/models/dungeon/banner_patternA_green.gltf",
		},
		{
			"id": "world_gothic",
			"title_th": "🚪 4. สำรวจโลกเปิด GOTHIC + GM",
			"sub_th": "เดินสำรวจครบทุกโซน · แผนที่ใหญ่ · โหมด GM",
			"world_pos": Vector3(0.0, 0.0, -15.6),
			"rot_y": 0.0,
			"col": Color(1.00, 0.80, 0.26),
			"core_col": Color(0.56, 0.92, 1.00),
			"banner": "res://assets/models/dungeon/banner_patternA_yellow.gltf",
		},
	]

	for pd in portal_defs:
		var p_node := Node3D.new()
		p_node.position = pd["world_pos"] as Vector3
		p_node.rotation.y = float(pd["rot_y"])
		hub.add_child(p_node)

		var arch: Node3D = RigLoader.instantiate_prop("res://assets/models/dungeon/wall_arched.gltf")
		if arch == null:
			arch = RigLoader.instantiate_prop("res://assets/models/halloween/arch_gate.gltf")
		if arch != null:
			arch.scale = Vector3(1.16, 1.16, 1.16)
			RigLoader.apply_storybook_building_detail(arch, 0.042, Color(0.11, 0.08, 0.08, 1.0))
			p_node.add_child(arch)

		for sx in [-2.05, 2.05]:
			var pil: Node3D = RigLoader.instantiate_prop("res://assets/models/dungeon/pillar_decorated.gltf")
			if pil != null:
				pil.position = Vector3(sx, 0.0, 0.15)
				pil.scale = Vector3(0.80, 0.90, 0.80)
				RigLoader.apply_storybook_building_detail(pil, 0.036, Color(0.11, 0.08, 0.08, 1.0))
				p_node.add_child(pil)
				var pil_world: Vector3 = (pd["world_pos"] as Vector3) + Vector3(sx, 0.0, 0.15).rotated(Vector3.UP, float(pd["rot_y"]))
				_add_obs(obstacles, pil_world, 0.76)
			var bnr: Node3D = RigLoader.instantiate_prop(str(pd["banner"]))
			if bnr != null:
				bnr.position = Vector3(sx, 1.80, 0.52)
				bnr.scale = Vector3(0.76, 0.76, 0.76)
				ShaderBank.apply_wind_to_node_tree(bnr, 0.14, 2.2, true)
				p_node.add_child(bnr)
			ShaderBank.spawn_living_torch_flame(p_node, Vector3(sx, 2.20, 0.65), pd["col"] as Color, 7.2, true)

		var vortex: MeshInstance3D = ShaderBank.make_portal_vortex(2.45, 3.00, pd["col"] as Color, pd["core_col"] as Color)
		vortex.position = Vector3(0.0, 1.56, 0.05)
		p_node.add_child(vortex)

		var pc: Color = pd["col"] as Color
		var pad_disc: MeshInstance3D = ShaderBank.make_rune_circle_disc(3.4, Color(pc.r, pc.g, pc.b, 0.48), 0.95, 0.05)
		pad_disc.position = Vector3(0.0, 0.05, 0.85)
		p_node.add_child(pad_disc)

		var beam_p: MeshInstance3D = ShaderBank.make_moonbeam_shaft(2.5, 8.8, Color(pc.r, pc.g, pc.b, 0.09))
		beam_p.position = Vector3(0.0, 4.2, 0.2)
		p_node.add_child(beam_p)

		portals.append(pd)

	# 6. ANCIENT MOSSY RUINS & TILTED OBELISKS (Audited 100% clear of all Portals & South-East foreground sightline!)
	for ob_cfg in [
		[Vector3(-13.2, 0.0, -15.4), Vector3(0.08, 0.4, -0.14), 1.05],
		[Vector3(  9.8, 0.0,  11.6), Vector3(-0.06, -0.5, 0.14), 0.92],
		[Vector3( -7.8, 0.0,  14.2), Vector3(0.04, 0.8, 0.12), 0.88],
		[Vector3(  6.2, 0.0,  14.8), Vector3(-0.08, 0.2, -0.10), 0.85],
	]:
		var ob: Node3D = RigLoader.instantiate_prop("res://assets/models/dungeon/pillar_decorated.gltf")
		if ob != null:
			ob.position = ob_cfg[0] as Vector3
			ob.rotation = ob_cfg[1] as Vector3
			var osc: float = float(ob_cfg[2])
			ob.scale = Vector3(osc * 0.72, osc * 1.18, osc * 0.72)
			RigLoader.apply_storybook_building_detail(ob, 0.036, Color(0.11, 0.08, 0.08, 1.0))
			hub.add_child(ob)
			_add_obs(obstacles, ob_cfg[0] as Vector3, 0.72)

	# Crumbling Ancient Stone Archway on the low sunlit East-South meadow edge (does NOT block player sightline!)
	var ruin_arch: Node3D = RigLoader.instantiate_prop("res://assets/models/dungeon/wall_arched.gltf")
	if ruin_arch != null:
		ruin_arch.position = Vector3(14.8, 0.0, 11.4)
		ruin_arch.rotation.y = -0.82
		ruin_arch.scale = Vector3(0.95, 0.95, 0.95)
		RigLoader.apply_storybook_building_detail(ruin_arch, 0.038, Color(0.11, 0.08, 0.08, 1.0))
		hub.add_child(ruin_arch)
		_add_obs(obstacles, Vector3(14.8, 0.0, 11.4), 1.10)

	# 7. EXPANDED LANDMARKS: Walkable North City Wall + Crystal Lagoon & High Arch Bridge + Abyssal Chasm & Grand Bridge + Road Lanterns!
	var lm_pack: Dictionary = Landmarks.build_all_landmarks(hub, obstacles)

	# 7B. MOSSY MOUNTAIN CLIFF BACKDROP (Shifted cleanly behind North City Wall & Outer Vehicle Road — ZERO Overlap!)
	var cliff_rocks: Array[String] = [
		"res://assets/models/nature_emerald/Rock_1_A_Color1.gltf",
		"res://assets/models/nature_emerald/Rock_2_A_Color1.gltf",
		"res://assets/models/nature_emerald/Rock_3_A_Color1.gltf",
		"res://assets/models/castle/rocks-large.glb",
	]
	var moss_cap_m := _make_toon_mat(Color(0.28, 0.42, 0.20), 0.95)
	moss_cap_m.rim_enabled = false
	var cliff_spots: Array = [
		[Vector3(-32.5, 0.0, -35.5), 5.6, 7.2],
		[Vector3(-23.5, 0.0, -38.5), 6.0, 7.8],
		[Vector3(-14.0, 0.0, -39.5), 5.4, 6.8],
		[Vector3(  9.5, 0.0, -39.2), 5.6, 7.0],
		[Vector3( 19.0, 0.0, -37.2), 5.8, 7.4],
		[Vector3(-34.5, 0.0, -24.5), 5.0, 6.2],
		[Vector3(-35.2, 0.0, -13.0), 4.8, 5.6],
		[Vector3(-34.8, 0.0,   0.0), 4.6, 5.2],
	]
	for ci in range(cliff_spots.size()):
		var cs: Array = cliff_spots[ci]
		var cpos: Vector3 = cs[0] as Vector3
		var cw: float = float(cs[1])
		var ch: float = float(cs[2])
		var rk: Node3D = RigLoader.instantiate_prop(cliff_rocks[ci % cliff_rocks.size()])
		if rk != null:
			rk.position = cpos
			rk.rotation.y = float(ci) * 1.15
			rk.scale = Vector3(cw * 0.72, ch * 0.76, cw * 0.72)
			hub.add_child(rk)
			# Soft mossy grass cap resting atop each cliff plateau (Concept Art signature!)
			var cap := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = cw * 0.56; cm.bottom_radius = cw * 0.68; cm.height = 0.55; cm.radial_segments = 12
			cap.mesh = cm
			cap.position = cpos + Vector3(0.0, ch * 0.58, 0.0)
			cap.material_override = moss_cap_m
			hub.add_child(cap)
			_add_obs(obstacles, cpos, cw * 0.68)

	# 8. LUSH TRUE-3D SCULPTED ANIME FORESTS, FLOWERING BUSHES & ECOLOGICAL MULTIMESH MEADOW!
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261207
	var placed_trees_info: Array[Dictionary] = []

	# 8A. Hero Landmark Sculpted 3D Oaks & Pines framing the Village, Windmill & Rift Edge
	var hero_trees: Array = [
		["oak_emerald",  Vector3(-13.8, 0.0, -12.6), 1.32], # Lush oak behind windmill hill
		["pine_emerald", Vector3( -7.8, 0.0, -15.4), 1.28], # Tall pine beside NW cottage
		["pine_emerald", Vector3( -4.2, 0.0, -16.2), 1.18], # Twin pine behind plaza
		["oak_deep",     Vector3(  9.4, 0.0, -14.8), 1.26], # Deep emerald oak near NE gate
		["oak_emerald",  Vector3(-17.8, 0.0,   4.4), 1.30], # Sunlit oak behind tavern & forge
		["oak_emerald",  Vector3( 17.8, 0.0,   4.6), 1.24], # Sunlit oak on east meadow edge (clear of East house!)
		["oak_autumn",   Vector3( 16.4, 0.0, -14.8), 1.26], # Warm autumn maple flanking Gold Rift
		["pine_rift",    Vector3( 21.0, 0.0, -11.4), 1.32], # Twilight pine flanking Cyan Rift
		["oak_autumn",   Vector3( 22.2, 0.0,  -6.2), 1.22], # Fiery autumn maple flanking Violet Rift
	]
	for hi in range(hero_trees.size()):
		var ht: Array = hero_trees[hi]
		var pal_h: String = str(ht[0])
		var tr_h: Node3D = Foliage.build_ghibli_pine(pal_h, hi) if pal_h.begins_with("pine_") else Foliage.build_ghibli_oak(pal_h, hi)
		tr_h.position = ht[1] as Vector3
		tr_h.rotation.y = rng.randf() * TAU
		var hsc: float = float(ht[2])
		tr_h.scale = Vector3(hsc, hsc, hsc)
		hub.add_child(tr_h)
		_add_obs(obstacles, ht[1] as Vector3, 0.72 * hsc)
		placed_trees_info.append({"pos": ht[1] as Vector3, "palette": pal_h, "scale": hsc})

	# 8B. Perimeter Sculpted 3D Forest Ring (Expanded 104x104 island, audited clear of roads, water, chasm, wall & bridges!)
	for i in range(88):
		var a_t: float = float(i) / 88.0 * TAU + rng.randf_range(-0.04, 0.04)
		var r_t: float = rng.randf_range(19.5, 43.0)
		var tpos := Vector3(cos(a_t) * r_t, 0.0, sin(a_t) * r_t)
		# Keep South-East foreground sightline & central combat yard wide open!
		if (tpos.x + tpos.z) > 15.5 and r_t < 24.5:
			continue
		if Landmarks.is_in_water_or_chasm_or_road(tpos, 1.4):
			continue
		if _near_any_portal(tpos, portals, 4.4) or _near_any_obstacle(tpos, obstacles, 1.55):
			continue
		tpos.y = Landmarks.sample_surface_y_world(Vector2(tpos.x, tpos.z), 0.0)
		var is_rift_side: bool = (tpos.x * 0.78 - tpos.z * 0.62) > 11.0
		var tr: Node3D = null
		var t_pal: String = "oak_emerald"
		if is_rift_side:
			if i % 3 == 0:
				t_pal = "oak_autumn"; tr = Foliage.build_ghibli_oak(t_pal, i)
			elif i % 3 == 1:
				t_pal = "pine_rift"; tr = Foliage.build_ghibli_pine(t_pal, i)
			else:
				t_pal = "dead"
				tr = RigLoader.instantiate_prop("res://assets/models/halloween/tree_dead_large.gltf")
				if tr != null:
					ShaderBank.apply_wind_to_node_tree(tr, 0.10, 2.8, false, Color(0.55, 0.56, 0.64))
		else:
			if i % 3 == 0:
				t_pal = "pine_emerald"; tr = Foliage.build_ghibli_pine(t_pal, i)
			elif i % 3 == 1:
				t_pal = "oak_emerald"; tr = Foliage.build_ghibli_oak(t_pal, i)
			else:
				t_pal = "oak_deep"; tr = Foliage.build_ghibli_oak(t_pal, i)
		if tr != null:
			tr.position = tpos
			tr.rotation.y = rng.randf() * TAU
			var tsc: float = rng.randf_range(0.95, 1.42)
			tr.scale = Vector3(tsc, tsc, tsc)
			hub.add_child(tr)
			if r_t < 42.5:
				_add_obs(obstacles, tpos, 0.65 * tsc)
			if t_pal != "dead":
				placed_trees_info.append({"pos": tpos, "palette": t_pal, "scale": tsc})

	# 8C. Fluffy Flowering 3D Bushes + 8D. MultiMesh Meadow + 9. Ambient Particles (skipped on Mobile Web -> massive GPU savings!)
	if not light_mobile:
		for i in range(64):
			var a_b: float = rng.randf() * TAU
			var r_b: float = rng.randf_range(13.6, 39.5)
			var bpos := Vector3(cos(a_b) * r_b, 0.0, sin(a_b) * r_b)
			if Landmarks.is_in_water_or_chasm_or_road(bpos, 1.0):
				continue
			if _near_any_portal(bpos, portals, 4.2) or _near_any_obstacle(bpos, obstacles, 1.05):
				continue
			bpos.y = Landmarks.sample_surface_y_world(Vector2(bpos.x, bpos.z), 0.0)
			var bu: Node3D = Foliage.build_ghibli_bush(i)
			bu.position = bpos
			bu.rotation.y = rng.randf() * TAU
			var bsc: float = rng.randf_range(0.88, 1.32)
			bu.scale = Vector3(bsc, bsc, bsc)
			hub.add_child(bu)

		var bld_info: Array[Dictionary] = []
		for tb_i in town_buildings:
			bld_info.append({"pos": tb_i[1] as Vector3, "r": float(tb_i[4])})
		var rift_positions: Array[Vector3] = []
		for rd_i in rift_defs:
			rift_positions.append(rd_i[0] as Vector3)
		Foliage.build_ecological_meadow(hub, {
			"buildings": bld_info,
			"trees": placed_trees_info,
			"portals": portals,
			"rifts": rift_positions,
			"windmill_pos": wm_pos,
			"exclude_fn": Callable(Landmarks, "is_in_water_or_chasm_or_road"),
		})

		_spawn_ambient_particles(hub, Vector3(-2.0, 2.4, 0.0), Color(1.00, 0.94, 0.58, 0.72), 48, Vector3(26.0, 4.0, 26.0), Vector3(0.22, 0.34, 0.10))
		_spawn_ambient_particles(hub, Vector3(16.5, 2.0, -9.5), Color(0.46, 0.94, 1.00, 0.76), 36, Vector3(8.5, 3.8, 8.5), Vector3(-0.14, 0.42, 0.12))

	return {
		"root": hub,
		"obstacles": obstacles,
		"portals": portals,
		"showcase_mechs": showcase_mechs,
		"spin_nodes": spin_nodes,
		"ground_mat": ground_mat,
		"water_mat": lm_pack.get("water_mat", null),
	}


static func _near_any_portal(p: Vector3, portals: Array[Dictionary], min_d: float) -> bool:
	for pt in portals:
		if p.distance_to(pt["world_pos"] as Vector3) < min_d:
			return true
	return false


static func _near_any_obstacle(wpos: Vector3, obstacles: Array[Dictionary], pad: float) -> bool:
	var sp: Vector2 = Overlay.world_to_sim(wpos)
	for ob in obstacles:
		var op: Vector2 = ob["pos"] as Vector2
		var rr: float = float(ob.get("r", 1.0)) + pad
		if sp.distance_to(op) < rr:
			return true
	return false


static func _add_obs(arr: Array[Dictionary], wpos: Vector3, radius: float) -> void:
	arr.append({"pos": Overlay.world_to_sim(wpos), "r": radius})


static func _spawn_ambient_particles(parent: Node3D, center: Vector3, col: Color, count: int, box_extents: Vector3, vel: Vector3) -> void:
	var gp := GPUParticles3D.new()
	gp.position = center
	gp.amount = count
	gp.lifetime = 5.5
	gp.preprocess = 2.0
	gp.visibility_aabb = AABB(-box_extents, box_extents * 2.0)

	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = box_extents
	pm.direction = vel.normalized()
	pm.spread = 35.0
	pm.initial_velocity_min = vel.length() * 0.65
	pm.initial_velocity_max = vel.length() * 1.45
	pm.gravity = Vector3(0.08, 0.04, 0.04)
	pm.scale_min = 0.55
	pm.scale_max = 1.15
	pm.color = col
	gp.process_material = pm

	var qm := QuadMesh.new()
	qm.size = Vector2(0.09, 0.09)
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	sm.albedo_color = col
	qm.material = sm
	gp.draw_pass_1 = qm
	gp.add_to_group("tier_particles")
	parent.add_child(gp)


static func _spawn_chimney_smoke(parent: Node3D, pos: Vector3, count: int = 12, puff_size: float = 0.36) -> void:
	## Cozy rising anime chimney smoke puffs (lightweight GPUParticles3D drifting with the island breeze!)
	var gp := GPUParticles3D.new()
	gp.position = pos
	gp.amount = count
	gp.lifetime = 3.8
	gp.preprocess = 2.0
	gp.visibility_aabb = AABB(Vector3(-3.0, -0.5, -3.0), Vector3(6.0, 7.0, 6.0))

	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.16
	pm.direction = Vector3(0.35, 1.0, 0.24).normalized()
	pm.spread = 14.0
	pm.initial_velocity_min = 0.72
	pm.initial_velocity_max = 1.10
	pm.gravity = Vector3(0.18, 0.12, 0.10)
	pm.scale_min = 0.55
	pm.scale_max = 1.45
	pm.color = Color(0.92, 0.90, 0.86, 0.36)
	gp.process_material = pm

	var sm_sph := SphereMesh.new()
	sm_sph.radius = puff_size
	sm_sph.height = puff_size * 1.7
	sm_sph.radial_segments = 8
	sm_sph.rings = 5
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.albedo_color = Color(0.92, 0.90, 0.86, 0.34)
	sm_sph.material = mat
	gp.draw_pass_1 = sm_sph
	gp.add_to_group("tier_particles")
	parent.add_child(gp)
