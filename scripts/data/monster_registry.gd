class_name MonsterRegistry
extends RefCounted
## IRON CRYPT: ศึกปราสาทจักรกลรูน — Complete Gothic Monster & Boss Roster!
## Every monster maps 100% to a real rigged 3D KayKit `.glb` in `res://assets/models/monsters/`.
## Includes Werewolf Phase-2 Wolf Transformation (`Werewolf_Man.glb` -> `Werewolf_Wolf.glb`) & Final Boss `Vampire.glb`!

const ENCHANTED_TIERS: Array[Dictionary] = [
	{"tier": 0, "name_th": "ปกติ", "aura_col": Color(0, 0, 0, 0), "hp_mult": 1.0, "dmg_mult": 1.0, "reward_mult": 1.0, "weight": 82.0},
	{"tier": 1, "name_th": "วิญญาณมรกต", "aura_col": Color(0.28, 0.96, 0.44, 0.78), "hp_mult": 1.55, "dmg_mult": 1.20, "reward_mult": 2.0, "weight": 11.0},
	{"tier": 2, "name_th": "รูนอาร์เคน", "aura_col": Color(0.32, 0.84, 1.00, 0.84), "hp_mult": 2.10, "dmg_mult": 1.35, "reward_mult": 2.6, "weight": 4.5},
	{"tier": 3, "name_th": "เงารัตติกาล", "aura_col": Color(0.76, 0.36, 1.00, 0.88), "hp_mult": 2.75, "dmg_mult": 1.50, "reward_mult": 3.2, "weight": 1.8},
	{"tier": 4, "name_th": "สายเลือดราชัน", "aura_col": Color(1.00, 0.24, 0.28, 0.94), "hp_mult": 3.50, "dmg_mult": 1.65, "reward_mult": 4.0, "weight": 0.7},
]

const WEEKLY_BOSS_AFFIXES: Array[Dictionary] = [
	{"id": "lightning_tide", "name_th": "ทัณฑ์สายฟ้ารัตติกาล", "desc_th": "ฟาดเสาสายฟ้าสีเลือดสุ่มทุก 9 วิ"},
	{"id": "vortex_pull", "name_th": "วังวนสุสานดูดวิญญาณ", "desc_th": "ดูดผู้เล่นเข้าจุดศูนย์กลางก่อนฟาดวงแดง"},
	{"id": "steam_overheat", "name_th": "เปลวเพลิงอเวจี", "desc_th": "ทิ้งบ่อไฟคำสาปหลังสกิลใหญ่"},
	{"id": "cursed_echo", "name_th": "เงาสะท้อนแวมไพร์", "desc_th": "วงแดงใหญ่ระเบิดซ้ำ 2 จังหวะ"},
]

static var _cache: Dictionary = {}


static func _ensure_loaded() -> void:
	if not _cache.is_empty():
		return
	var rows: Array[Dictionary] = [
		# --- 1. EAST SUNLIT GLADE & BEGINNER ZONE (Biome 0, Lv.1-12) ---
		_m("leaf_slime", "สไลม์ใบไม้มรกต", "normal", 0, 1, 3, "melee", 195, 24, 2.2, "circle", 0.95, ["rookie_gel"], "res://assets/models/monsters_cc0/ultimate_monsters/Blob/GreenBlob.gltf", Color(0.32, 0.92, 0.44), "", 1.65),
		_m("forest_mushnub", "เห็ดน้อยป่าตะวันออก", "normal", 0, 2, 4, "melee", 285, 32, 2.3, "circle", 1.05, ["emerald_herb_t1"], "res://assets/models/monsters_cc0/ultimate_monsters/Blob/Mushnub.gltf", Color(0.94, 0.44, 0.34), "", 1.85),
		_m("marsh_spirit_frog", "กบอสูรบึงมรกต", "normal", 0, 4, 6, "charger", 355, 38, 2.6, "circle", 1.05, ["emerald_herb_t1"], "res://assets/models/monsters_cc0/ultimate_monsters/Big/Frog.gltf", Color(0.42, 0.86, 0.48), "", 2.05),
		_m("tusk_boar", "กระทิงป่าเขี้ยวเหล็ก", "normal", 0, 4, 7, "charger", 440, 44, 3.0, "line", 1.10, ["tough_hide_t2"], "res://assets/models/monsters_cc0/ultimate_animals/Bull.gltf", Color(0.66, 0.46, 0.32), "", 2.35),
		_m("blade_mantis", "ต่อเกราะเหล็กป่าไผ่", "normal", 0, 6, 9, "charger", 520, 50, 3.1, "cone", 0.95, ["emerald_timber_t2"], "res://assets/models/monsters_cc0/ultimate_monsters/Flying/Armabee_Evolved.gltf", Color(0.96, 0.78, 0.24), "", 1.95),

		# --- 2. CURSED THORNWOOD & EMERALD VALLEY (Biome 1, Lv.7-15) ---
		_m("orchard_monkey_raider", "ออร์คนักรบป่าลึก", "normal", 1, 7, 12, "melee", 580, 52, 3.0, "circle", 1.15, ["emerald_herb_t3"], "res://assets/models/monsters_cc0/ultimate_monsters/Big/Orc.gltf", Color(0.42, 0.72, 0.34), "", 2.28),
		_m("bamboo_spear_spirit", "ภูตพฤกษาหนามทมิฬ", "normal", 1, 8, 13, "melee", 680, 58, 3.0, "line", 1.00, ["emerald_timber_t3"], "PlantWarrior.glb", Color(0.28, 0.76, 0.38)),
		_m("emerald_hornet", "แตนมรกตเหล็กไนพิษ", "normal", 1, 10, 15, "ranged", 760, 64, 3.2, "line", 1.00, ["emerald_herb_t4"], "res://assets/models/monsters_cc0/ultimate_monsters/Flying/Armabee.gltf", Color(0.36, 0.88, 0.46), "", 1.85),
		_m("moss_shield_bear", "เยติภูผาเกราะมอส", "normal", 1, 13, 18, "tank", 1220, 76, 2.5, "ring", 1.30, ["armor_forge_stone"], "res://assets/models/monsters_cc0/ultimate_monsters/Big/Yeti.gltf", Color(0.76, 0.90, 0.96), "", 2.65),

		# --- 3. FROSTBIRE PEAKS (Biome 2, Lv.13-34) ---
		_m("salt_crystal_crab", "โครงกระดูกน้ำแข็ง", "normal", 2, 13, 22, "tank", 410, 32, 2.6, "cone", 1.05, ["steam_crystal_t3"], "Skeleton_Warrior.glb", Color(0.66, 0.90, 1.0)),
		_m("glass_scorpion", "ผีซามูไรดาบน้ำแข็ง", "normal", 2, 16, 26, "charger", 440, 44, 3.3, "line", 1.00, ["steam_crystal_t4"], "4GTN.glb", Color(0.54, 0.86, 0.98)),
		_m("steam_salt_golem", "โกเลมศิลาเยือกแข็ง", "normal", 2, 20, 30, "tank", 660, 50, 2.3, "ring", 1.35, ["weapon_forge_stone"], "Skeleton_Golem.glb", Color(0.68, 0.90, 1.0)),
		_m("prism_light_wisp", "เนโครแมนเซอร์เหมันต์", "normal", 2, 24, 34, "healer", 430, 38, 3.0, "circle", 1.25, ["prism_core_t4"], "Necromancer.glb", Color(0.74, 0.92, 1.0)),

		# --- 4. IRON DUNGEON HALLS (Biome 3, Lv.13-34) ---
		_m("boxer_mudskipper", "โครงกระดูกมือสังหาร", "normal", 3, 13, 22, "melee", 360, 36, 3.3, "cone", 0.85, ["golden_scale_t3"], "Skeleton_Rogue.glb", Color(0.88, 0.64, 0.34)),
		_m("coral_armor_crab", "โกเลมกระดูกคุมคุก", "normal", 3, 16, 26, "tank", 520, 40, 2.5, "cone", 1.15, ["armor_forge_stone"], "Skeleton_Golem.glb", Color(0.88, 0.42, 0.32)),
		_m("golden_bay_croc", "มนุษย์หมาป่าล่าเนื้อ", "normal", 3, 20, 30, "charger", 580, 48, 3.1, "pull_line", 1.15, ["golden_scale_t4"], "Werewolf_Wolf.glb", Color(0.56, 0.42, 0.34)),
		_m("coastal_kraken_spawn", "จอมขมังเวทสุสาน", "normal", 3, 24, 34, "ranged", 540, 52, 2.7, "circle", 1.20, ["ink_elixir_t4"], "Necromancer.glb", Color(0.68, 0.34, 0.92)),

		# --- 5. BLOODMOON SANCTUM (Biome 5, Lv.13-34) ---
		_m("lantern_ghoul_wisp", "วิญญาณกะโหลกเพลิง", "normal", 5, 13, 22, "ranged", 1360, 88, 3.0, "circle", 1.10, ["moon_talisman_t3"], "res://assets/models/monsters_cc0/ultimate_monsters/Flying/Ghost_Skull.gltf", Color(0.84, 0.36, 0.96), "", 2.15),
		_m("talisman_marionette", "วิญญาณดาบต้องสาป", "normal", 5, 16, 26, "assassin", 430, 46, 3.4, "line", 0.90, ["moon_talisman_t4"], "4GTN_Forgotten.glb", Color(0.62, 0.36, 0.94)),
		_m("mist_weretiger", "มนุษย์หมาป่าจันทรา", "normal", 5, 17, 25, "assassin", 1540, 96, 3.5, "cone", 0.95, ["spirit_essence_t4"], "Werewolf_Man.glb", Color(0.54, 0.36, 0.76)),
		_m("banyan_root_knight", "อัศวินทมิฬพิทักษ์โบราณ", "normal", 5, 12, 22, "tank", 1380, 86, 2.5, "ring", 1.25, ["weapon_forge_stone"], "BlackKnight.glb", Color(0.38, 0.30, 0.56)),

		# --- 6. 4 GOTHIC ELITE CHAMPIONS (Lv.20-46) ---
		_m("firefly_weretiger", "จ่าฝูงมนุษย์หมาป่าคลั่ง", "elite", 1, 35, 46, "assassin", 2600, 88, 3.5, "cone", 1.00, ["relic_core_t5"], "Werewolf_Man.glb", Color(0.96, 0.44, 0.28), "Werewolf_Wolf.glb"),
		_m("windmill_garuda", "มหาแม่มดหม้อต้มอเวจี", "elite", 2, 35, 46, "ranged", 2450, 92, 3.4, "ring", 1.15, ["relic_core_t5"], "Witch.glb", Color(0.76, 0.38, 1.0)),
		_m("bone_pirate_captain", "มังกรเพลิงสุสานโบราณ", "elite", 5, 20, 40, "melee", 2550, 124, 3.1, "circle", 1.15, ["relic_core_t5"], "res://assets/models/monsters_cc0/ultimate_monsters/Flying/Dragon_Evolved.gltf", Color(0.96, 0.36, 0.26), "", 2.85),
		_m("golden_pearl_sovereign", "อสุรกายแฟรงเกนสไตน์", "elite", 3, 35, 46, "tank", 3100, 86, 2.6, "circle", 1.25, ["relic_core_t5"], "Monstrosity.glb", Color(0.46, 0.74, 0.42)),

		# --- 7. 8 DREAD LORDS & CASTLE BOSSES (Lv.47-55, Final: Vampire Lord!) ---
		_m("treant_sovereign", "ราชันพฤกษาต้องสาป", "boss", 1, 47, 52, "boss", 14500, 145, 2.6, "ring", 1.40, ["boss_core_t6"], "PlantWarrior.glb", Color(0.26, 0.82, 0.38)),
		_m("steam_crystal_colossus", "ยักษ์น้ำแข็งเหมันต์นิรันดร์", "boss", 2, 47, 52, "boss", 15500, 150, 2.4, "circle", 1.45, ["boss_core_t6"], "FrostGolem.glb", Color(0.44, 0.88, 1.0)),
		_m("abyssal_mackerel_king", "จอมทัพออร์คทลายปราสาท", "boss", 3, 47, 52, "boss", 14800, 155, 3.0, "line", 1.25, ["boss_core_t6"], "OrcBrute.glb", Color(0.88, 0.46, 0.24)),
		_m("millennial_takian_matron", "มหาเนโครแมนเซอร์สุสานหลวง", "boss", 5, 47, 52, "boss", 14200, 160, 2.8, "ring", 1.30, ["boss_core_t6"], "Necromancer.glb", Color(0.76, 0.30, 1.0)),
		_m("ancient_banyan_overlord", "ราชันหมาป่าโลหิต (แปลงร่าง 2 ร่าง)", "boss", 6, 48, 55, "boss", 24000, 175, 2.9, "ring", 1.35, ["world_boss_core_t6"], "Werewolf_Man.glb", Color(0.92, 0.28, 0.32), "Werewolf_Wolf.glb"),
		_m("forbidden_crystal_emperor", "อสุรกายยักษ์วิหารมืด", "boss", 2, 48, 55, "boss", 25000, 180, 2.7, "circle", 1.35, ["world_boss_core_t6"], "Monstrosity.glb", Color(0.42, 0.86, 0.54)),
		_m("dread_mist_corsair", "จอมดาบวิญญาณไร้พ่าย", "boss", 7, 48, 55, "boss", 24500, 185, 3.2, "pull_line", 1.20, ["world_boss_core_t6"], "4GTN_Forgotten.glb", Color(0.46, 0.78, 1.0)),
		_m("sea_naga_leviathan", "จอมราชันแวมไพร์รัตติกาล", "boss", 8, 52, 55, "boss", 32000, 210, 3.2, "ring", 1.30, ["vampire_heart_t6"], "Vampire.glb", Color(0.98, 0.16, 0.28)),
	]
	for r in rows:
		_cache[str(r["id"])] = r


static func _m(
	id: String, name_th: String, cat: String, biome_id: int, lv_min: int, lv_max: int,
	role: String, hp: int, dmg: int, spd: float, t_shape: String, t_sec: float,
	drops: Array, kaykit_glb: String, p_col: Color, phase2_glb: String = "", target_h: float = 0.0
) -> Dictionary:
	var full_glb: String = kaykit_glb if kaykit_glb.begins_with("res://") else ("res://assets/models/monsters/" + kaykit_glb)
	var full_p2: String = ""
	if not phase2_glb.is_empty():
		full_p2 = phase2_glb if phase2_glb.begins_with("res://") else ("res://assets/models/monsters/" + phase2_glb)
	return {
		"id": id,
		"name_th": name_th,
		"category": cat,
		"biome_id": biome_id,
		"lv_min": lv_min,
		"lv_max": lv_max,
		"role": role,
		"base_hp": hp,
		"base_dmg": dmg,
		"move_spd": spd,
		"telegraph_shape": t_shape,
		"telegraph_sec": t_sec,
		"drops": drops,
		"codex_pet_id": "clockwork_parrot",
		"codex_milestones": [50, 200, 500],
		"enrage_phases": [0.50, 0.25] if cat == "boss" else [],
		"kaykit_glb": full_glb,
		"phase2_glb": full_p2,
		"model_path": full_glb,
		"target_h": target_h,
		"placeholder_shape": "horn_beast",
		"placeholder_color": p_col,
	}


static func get_count() -> int:
	_ensure_loaded()
	return _cache.size()


static func get_monster(id: String) -> Dictionary:
	_ensure_loaded()
	return _cache.get(id, {})


static func get_all() -> Array[Dictionary]:
	_ensure_loaded()
	var out: Array[Dictionary] = []
	for k in _cache.keys():
		out.append(_cache[k])
	return out


static func get_by_biome(biome_id: int, category: String = "normal") -> Array[Dictionary]:
	_ensure_loaded()
	var out: Array[Dictionary] = []
	for k in _cache.keys():
		var m: Dictionary = _cache[k]
		if int(m["biome_id"]) == biome_id and str(m["category"]) == category:
			out.append(m)
	return out


static func pick_for_spawn(biome_id: int, lv: int, seed_idx: int) -> Dictionary:
	var pool: Array[Dictionary] = get_by_biome(biome_id, "normal")
	if pool.is_empty():
		pool = get_by_biome(0, "normal")
	var best: Array[Dictionary] = []
	for m in pool:
		if lv >= int(m["lv_min"]) - 3 and lv <= int(m["lv_max"]) + 4:
			best.append(m)
	if best.is_empty():
		best = pool
	return best[absi(seed_idx) % best.size()]


static func roll_enchanted_tier(rng: RandomNumberGenerator, night_or_storm_bonus: float = 1.0) -> Dictionary:
	var roll: float = rng.randf() * 100.0
	var ench_chance: float = clampf(18.0 * night_or_storm_bonus, 0.0, 42.0)
	if roll > ench_chance:
		return ENCHANTED_TIERS[0]
	var sub: float = rng.randf() * 18.0
	if sub < 11.0: return ENCHANTED_TIERS[1]
	elif sub < 15.5: return ENCHANTED_TIERS[2]
	elif sub < 17.3: return ENCHANTED_TIERS[3]
	return ENCHANTED_TIERS[4]
