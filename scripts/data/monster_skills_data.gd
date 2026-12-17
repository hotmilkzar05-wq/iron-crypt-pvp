class_name MonsterSkillsData
extends RefCounted
## Clean 0 / 1 / 2 Skill Kits for ALL 32 Monsters in MonsterRegistry + 10 Dev Lab Rooms!
## Design Rules (Calm Ragnarok x Albion Readability):
## - Early Lv.1-12: Some mobs have 0 skills (higher HP brawlers); mobs WITH 1 skill have ~25% LOWER HP!
## - Mid Lv.13-34 & Elites Lv.35-46: MAX 1 signature skill each, ZERO annoying player knockback!
## - Sea Bosses Lv.47-55: MAX 2 iconic skills each (Skill 1 + Boss Ultimate), gentle push only!

const MonsterReg := preload("res://scripts/data/monster_registry.gd")

const LAB_ROOMS: Array[Dictionary] = [
	{"id": "gvg_siege", "name_th": "⚔ ห้องพิเศษ GvG ชิงเมือง (5v5 / 8v8 / 12v12!)", "mode": "gvg", "ids": []},
	{"id": "leveling_road", "name_th": "🛣 ทางยาวเก็บเลเวล (Lv.1 → บอส Lv.55 ครบ 32 ตัว!)", "mode": "road", "ids": []},
	{"id": "empty_sandbox", "name_th": "🏝 สนามเปล่าโล่งกว้าง (เสกมอน/ปาร์ตี้อิสระ!)", "mode": "empty", "ids": []},
	{"id": "duel_1v1", "name_th": "⚔ ห้องดวล 1-1 (มุมสูง Dota)", "mode": "1v1", "desc_th": "เลือกมอน 1 ใน 32 ตัวมาดวลเดี่ยว คุมฮีโร่หรือคุมมอนได้!"},
	{"id": "zone_suburbs", "name_th": "🌿 ห้องโซน 1: ค่ายฝึก & ชานเมือง (Lv.1–12)", "mode": "zone", "ids": ["leaf_slime", "marsh_spirit_frog", "tusk_boar", "blade_mantis"]},
	{"id": "zone_north", "name_th": "🌲 ห้องโซน 2: ท่าไม้มรกต เหนือ (Lv.13–34)", "mode": "zone", "ids": ["orchard_monkey_raider", "bamboo_spear_spirit", "emerald_hornet", "moss_shield_bear"]},
	{"id": "zone_east", "name_th": "💎 ห้องโซน 3: ท่าเหมืองผลึก ออก (Lv.13–34)", "mode": "zone", "ids": ["salt_crystal_crab", "glass_scorpion", "steam_salt_golem", "prism_light_wisp"]},
	{"id": "zone_south", "name_th": "⚓ ห้องโซน 4: อ่าวสำเภาทอง ใต้ (Lv.13–34)", "mode": "zone", "ids": ["boxer_mudskipper", "coral_armor_crab", "golden_bay_croc", "coastal_kraken_spawn"]},
	{"id": "zone_west", "name_th": "🌙 ห้องโซน 5: ท่าเรือผีจันทรา ตก (Lv.13–34)", "mode": "zone", "ids": ["lantern_ghoul_wisp", "talisman_marionette", "mist_weretiger", "banyan_root_knight"]},
	{"id": "zone_elites", "name_th": "★ ห้องโซน 6: อีลิทป้อมชายแดน (Lv.35–46)", "mode": "zone", "ids": ["firefly_weretiger", "windmill_garuda", "bone_pirate_captain", "golden_pearl_sovereign"]},
	{"id": "zone_bosses", "name_th": "☠ ห้องโซน 7: บอสทะเล 8 จักรพรรดิ (Lv.47–55)", "mode": "boss_pick", "ids": ["treant_sovereign", "steam_crystal_colossus", "abyssal_mackerel_king", "millennial_takian_matron", "ancient_banyan_overlord", "forbidden_crystal_emperor", "dread_mist_corsair", "sea_naga_leviathan"]},
	{"id": "sandbox_all", "name_th": "🔥 ห้องรวมมอนสเตอร์ (Wave & AoE Stress)", "mode": "sandbox", "ids": ["leaf_slime", "tusk_boar", "salt_crystal_crab", "golden_bay_croc", "mist_weretiger", "prism_light_wisp"]},
]

static var _kits: Dictionary = {}


static func _sk(key: String, name_th: String, cd: float, rng: float, dmg_m: float, shape: String, rad: float, windup: float, cc: String = "none", cc_s: float = 0.0, kb: float = 0.0, extra: Dictionary = {}) -> Dictionary:
	var d: Dictionary = {
		"key": key, "name_th": name_th, "cd": cd, "range": rng, "dmg_mult": dmg_m,
		"shape": shape, "radius": rad, "windup": windup, "cc": cc, "cc_sec": cc_s, "kb": kb,
	}
	for k in extra.keys():
		d[k] = extra[k]
	return d


static func _ensure_loaded() -> void:
	if not _kits.is_empty():
		return

	# === 1. SUBURBS & ROOKIE CAMP (Lv.1-7: Matched 1:1 to real CC0 3D models & dodgeable telegraphs!) ===
	_kits["leaf_slime"] = []
	_kits["forest_mushnub"] = [
		_sk("1", "พ่นสปอร์ง่วง", 10.5, 3.2, 1.35, "circle", 1.55, 1.25, "slow", 1.2, 0.0),
	]
	_kits["marsh_spirit_frog"] = [
		_sk("1", "กระโดดทุบบึง", 10.0, 3.6, 1.45, "circle", 1.65, 1.25, "slow", 1.2, 0.0),
	]
	_kits["tusk_boar"] = [
		_sk("1", "ขวิดกระทิงคลั่ง", 10.5, 4.0, 1.50, "line", 0.90, 1.20, "slow", 1.0, 0.0),
	]
	_kits["blade_mantis"] = [
		_sk("1", "พุ่งเสียบเหล็กไนคู่", 10.0, 2.5, 1.55, "cone", 2.3, 1.20, "none", 0.0, 0.0, {"arc_deg": 82.0}),
	]

	# === 2. EMERALD TIMBER & DARK JUNGLE (Lv.7-15: Matched 1:1 to Orc / PlantWarrior / Armabee / Yeti!) ===
	_kits["orchard_monkey_raider"] = [
		_sk("1", "ขวานออร์คผ่าดิน", 10.5, 3.6, 1.55, "circle", 1.85, 1.25, "slow", 1.2, 0.0),
	]
	_kits["bamboo_spear_spirit"] = [
		_sk("1", "แทงหนามพฤกษา", 10.5, 3.8, 1.55, "line", 0.85, 1.22, "none", 0.0, 0.0),
	]
	_kits["emerald_hornet"] = [
		_sk("1", "ยิงเหล็กไนพิษ", 10.5, 5.6, 1.50, "line", 0.78, 1.22, "slow", 1.4, 0.0),
	]
	_kits["moss_shield_bear"] = [
		_sk("1", "คำรามเกราะมอสฟื้นพลัง", 14.0, 2.4, 0.0, "self_heal", 2.0, 1.05, "none", 0.0, 0.0, {"heal_pct": 0.16}),
	]

	# === 3. EAST: STEAM-CRYSTAL PORT (Lv.13-34) ===
	_kits["salt_crystal_crab"] = [
		_sk("1", "ก้ามเกลือบดขยี้", 12.0, 2.4, 1.50, "cone", 2.3, 1.30, "stun", 0.8, 0.0, {"arc_deg": 82.0}),
	]
	_kits["glass_scorpion"] = [
		_sk("1", "หางแก้วแทงทะลุ", 11.8, 4.4, 1.55, "line", 0.80, 1.25, "slow", 1.3, 0.0),
	]
	_kits["steam_salt_golem"] = [
		_sk("1", "ทุบผลึกไอน้ำ", 13.5, 2.3, 1.75, "ring", 2.2, 1.40, "stun", 0.9, 0.0),
	]
	_kits["prism_light_wisp"] = [
		_sk("1", "แสงผลึกฟื้นฟู", 14.5, 5.0, 0.0, "ally_heal", 3.2, 1.05, "none", 0.0, 0.0, {"heal_pct": 0.18}),
	]

	# === 4. SOUTH: GOLDEN JUNK BAY (Lv.13-34) ===
	_kits["boxer_mudskipper"] = [
		_sk("1", "หมัดชุดอ่าวทอง", 11.0, 2.3, 1.50, "cone", 2.2, 1.20, "none", 0.0, 0.0, {"arc_deg": 80.0}),
	]
	_kits["coral_armor_crab"] = [
		_sk("1", "หนีบปะการังยักษ์", 12.5, 2.4, 1.60, "cone", 2.3, 1.30, "stun", 0.9, 0.0, {"arc_deg": 85.0}),
	]
	_kits["golden_bay_croc"] = [
		_sk("1", "หมุนตัวเดธโรล", 12.5, 2.4, 1.75, "circle", 2.0, 1.30, "slow", 1.4, 0.0),
	]
	_kits["coastal_kraken_spawn"] = [
		_sk("1", "พ่นหมึกดำคลุมตา", 12.0, 5.4, 1.45, "circle", 1.9, 1.30, "slow", 1.6, 0.0),
	]

	# === 5. ANCIENT CAVERN & BLOODMOON SANCTUM (Matched 1:1 to Ghost Skull / Werewolf / BlackKnight!) ===
	_kits["lantern_ghoul_wisp"] = [
		_sk("1", "เพลิงกะโหลกหลอกหลอน", 10.8, 5.4, 1.55, "circle", 1.85, 1.25, "slow", 1.4, 0.0),
	]
	_kits["talisman_marionette"] = [
		_sk("1", "ยันต์ตรึงวิญญาณ", 12.5, 4.8, 1.55, "circle", 1.85, 1.28, "stun", 0.9, 0.0),
	]
	_kits["mist_weretiger"] = [
		_sk("1", "กรงเล็บหมาป่าจันทรา", 10.5, 2.6, 1.65, "cone", 2.4, 1.20, "slow", 1.3, 0.0, {"arc_deg": 86.0}),
	]
	_kits["banyan_root_knight"] = [
		_sk("1", "ดาบทมิฬสะบั้นวง", 11.8, 2.6, 1.75, "ring", 2.3, 1.30, "stun", 0.95, 0.0),
	]

	# === 6. 4 ELITE CHAMPIONS (Matched 1:1 to Dragon Evolved & Gothic Elites!) ===
	_kits["firefly_weretiger"] = [
		_sk("1", "พายุกรงเล็บคลั่ง", 13.0, 3.0, 2.15, "circle", 2.4, 1.40, "stun", 1.0, 0.0),
	]
	_kits["windmill_garuda"] = [
		_sk("1", "คำสาปหม้อต้มอเวจี", 12.5, 6.2, 1.95, "line", 0.95, 1.35, "slow", 1.5, 0.0),
	]
	_kits["bone_pirate_captain"] = [
		_sk("1", "ลมหายใจมังกรเพลิง", 11.5, 5.8, 2.15, "circle", 2.45, 1.35, "stun", 1.0, 0.0),
	]
	_kits["golden_pearl_sovereign"] = [
		_sk("1", "ระเบิดแสงมุกจักรพรรดิ", 14.0, 2.7, 2.25, "ring", 2.6, 1.45, "stun", 1.1, 0.0),
	]

	# === 7. 8 NAMED SEA BOSSES (MAX 2 Iconic Skills — Calm CDs 10.5s / 20-22s & 100% Walk-Dodgeable Radii <= 3.4!) ===
	_kits["treant_sovereign"] = [
		_sk("1", "หนามรากไม้ปะทุ", 10.5, 6.0, 1.75, "circle", 2.2, 1.40, "slow", 1.5, 0.0),
		_sk("2", "อาณาเขตพญาพฤกษา", 20.5, 3.1, 2.55, "ring", 3.1, 1.70, "stun", 1.2, 0.0),
	]
	_kits["steam_crystal_colossus"] = [
		_sk("1", "เลเซอร์ผลึกไอน้ำ", 10.8, 6.8, 1.85, "line", 1.05, 1.42, "slow", 1.6, 0.0),
		_sk("2", "เตาปฏิกรณ์ระเบิด", 21.0, 3.2, 2.65, "ring", 3.2, 1.75, "stun", 1.2, 0.0),
	]
	_kits["abyssal_mackerel_king"] = [
		_sk("1", "ฟาดหางสึนามิ", 10.5, 3.4, 1.80, "cone", 3.4, 1.38, "slow", 1.5, 0.0, {"arc_deg": 95.0}),
		_sk("2", "คลื่นอสูรกลืนสมุทร", 20.5, 5.4, 2.55, "circle", 2.8, 1.65, "stun", 1.1, 0.0),
	]
	_kits["millennial_takian_matron"] = [
		_sk("1", "โคมอาคมพันปี", 10.5, 6.0, 1.65, "circle", 2.2, 1.38, "slow", 1.5, 0.0),
		_sk("2", "คำสาปตะเคียนพันปี", 21.0, 3.2, 2.60, "ring", 3.2, 1.70, "stun", 1.2, 0.0),
	]
	_kits["ancient_banyan_overlord"] = [
		_sk("1", "ฟาดรากจอมมาร", 10.8, 4.8, 1.75, "line", 1.05, 1.40, "slow", 1.5, 0.0),
		_sk("2", "ธรณีสูบไทรโบราณ", 21.0, 3.3, 2.70, "ring", 3.3, 1.75, "stun", 1.3, 0.0),
	]
	_kits["forbidden_crystal_emperor"] = [
		_sk("1", "คุกผลึกจักรพรรดิ", 11.0, 6.0, 1.85, "circle", 2.4, 1.42, "stun", 1.0, 0.0),
		_sk("2", "มหาพายุผลึกแตกดับ", 21.5, 3.4, 2.75, "ring", 3.4, 1.78, "slow", 1.6, 0.0),
	]
	_kits["dread_mist_corsair"] = [
		_sk("1", "ฟันคลื่นสำเภาหมอก", 10.8, 3.5, 1.85, "cone", 3.5, 1.38, "slow", 1.5, 0.0, {"arc_deg": 95.0}),
		_sk("2", "ปืนใหญ่เรือผีถล่มอ่าว", 21.0, 6.2, 2.70, "circle", 2.8, 1.68, "stun", 1.2, 0.0),
	]
	_kits["sea_naga_leviathan"] = [
		_sk("1", "พ่นคลื่นเพลิงนาคา", 10.8, 5.4, 1.80, "cone", 4.0, 1.45, "slow", 1.5, 0.0, {"arc_deg": 78.0}),
		_sk("2", "พิโรธเจ้าสมุทรอ่าวทอง", 22.0, 3.4, 2.95, "ring", 3.4, 1.80, "stun", 1.3, 0.0),
	]


static func get_skills_for(monster_id: String) -> Array[Dictionary]:
	_ensure_loaded()
	if not _kits.has(monster_id):
		return []
	var arr: Array = _kits[monster_id]
	var out: Array[Dictionary] = []
	for item in arr:
		out.append(item)
	return out


static func get_all_monster_ids_ordered() -> Array[String]:
	var out: Array[String] = []
	for rm in LAB_ROOMS:
		if str(rm.get("mode", "")) in ["zone", "boss_pick"]:
			for mid in rm.get("ids", []):
				var s: String = str(mid)
				if not out.has(s):
					out.append(s)
	return out
