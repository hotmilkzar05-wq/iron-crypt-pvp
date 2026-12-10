class_name EquipmentRegistry
extends RefCounted
## IRON CRYPT: ศึกปราสาทจักรกลรูน — Complete Gothic & Rune-Mech Equipment Registry!
## - 100% mapped to imported ANI 3D models (`res://assets/models/weapons/` & `res://assets/models/pets/`).
## - 3-Stack Combo REMOVED 100% -> Replaced by Mech Core [R] Transformation Gauge!

const MATS: Dictionary = {
	"emerald_wood": {"id": "emerald_wood", "name_th": "ไม้โอ๊กต้องสาป", "region": "เหนือ", "col": Color(0.32, 0.88, 0.48)},
	"steam_crystal": {"id": "steam_crystal", "name_th": "ผลึกแกนรูน", "region": "ออก", "col": Color(0.38, 0.90, 1.00)},
	"gold_scale": {"id": "gold_scale", "name_th": "โลหะเงินศักดิ์สิทธิ์", "region": "ใต้", "col": Color(1.00, 0.82, 0.30)},
	"moon_talisman": {"id": "moon_talisman", "name_th": "ตรารัตติกาล", "region": "ตก", "col": Color(0.80, 0.42, 1.00)},
	"weapon_stone": {"id": "weapon_stone", "name_th": "หินหลอมศัสตรา", "region": "ออก+ตก", "col": Color(0.98, 0.56, 0.24)},
	"armor_stone": {"id": "armor_stone", "name_th": "หินหลอมเกราะเหล็ก", "region": "เหนือ+ใต้", "col": Color(0.38, 0.92, 0.78)},
}

const TIER_NAMES: Array[String] = ["", "ขั้น 1", "ขั้น 2", "ขั้น 3", "ขั้น 4", "ขั้น 5", "ขั้น 6"]
const CATALOG_JSON_PATH: String = "res://data/items_catalog.json"
const TIER_MULT: Array[float] = [1.0, 1.0, 1.24, 1.52, 1.86, 2.25, 2.72]
const TIER_COLORS: Array[Color] = [
	Color.WHITE,
	Color(0.84, 0.88, 0.92),
	Color(0.42, 0.94, 0.52),
	Color(0.38, 0.82, 1.00),
	Color(0.82, 0.48, 1.00),
	Color(1.00, 0.74, 0.24),
	Color(1.00, 0.36, 0.30),
]

const PLUS_MULT: Array[float] = [1.0, 1.05, 1.10, 1.16, 1.23, 1.31, 1.40, 1.50, 1.62, 1.75, 1.90]
const FORGE_SUCCESS_RATES: Array[float] = [1.0, 1.0, 0.95, 0.85, 0.72, 0.58, 0.45, 0.35, 0.26, 0.18, 0.12]
const FORGE_PITY_GAIN: Array[float] = [1.0, 1.0, 0.50, 0.40, 0.34, 0.28, 0.25, 0.20, 0.17, 0.15, 0.12]

const ROLE_META: Dictionary = {
	"assassin": {"id": "assassin", "name_th": "นักฆ่าเงา", "icon": "🗡", "col": Color(0.96, 0.32, 0.38), "bg": Color(0.28, 0.10, 0.14, 0.84)},
	"bruiser":  {"id": "bruiser",  "name_th": "ยมทูตศึก", "icon": "⚔", "col": Color(0.98, 0.76, 0.26), "bg": Color(0.26, 0.20, 0.09, 0.84)},
	"pierce":   {"id": "pierce",   "name_th": "ล่าปีศาจ", "icon": "🔫", "col": Color(0.76, 0.46, 1.00), "bg": Color(0.20, 0.12, 0.28, 0.84)},
	"healer":   {"id": "healer",   "name_th": "จอมเวทรูน", "icon": "🔮", "col": Color(0.28, 0.94, 0.58), "bg": Color(0.09, 0.24, 0.17, 0.84)},
	"tank":     {"id": "tank",     "name_th": "พาลาดินเกราะ", "icon": "🛡", "col": Color(0.42, 0.78, 1.00), "bg": Color(0.11, 0.20, 0.30, 0.84)},
}

static func get_role_meta(role_id: String) -> Dictionary:
	return ROLE_META.get(role_id, ROLE_META["bruiser"])

static var _weapons: Dictionary = {}
static var _heads: Dictionary = {}
static var _chests: Dictionary = {}
static var _boots: Dictionary = {}
static var _pets: Dictionary = {}


static func _ensure_loaded() -> void:
	if not _weapons.is_empty():
		return

	_weapons = {
		"cutlass": {
			"id": "cutlass", "slot": "weapon", "name_th": "ดาบทมิฬอัศวินรัตติกาล", "family": "Runeblade",
			"role_id": "assassin", "role_tag_th": "นักฆ่าเงา", "short_stat_th": "ฟันไว·พายุดาบทมิฬ",
			"desc_th": "ดาบอัศวินดำคล่องตัว ก้าวพุ่งผ่าเสี้ยวเงา + พายุดาบล้างสโลว์ ไล่สับเร่งเกจหุ่นรูนไว!",
			"base_dmg": 91, "atk_cd": 0.86, "atk_range": 1.75, "is_ranged": false, "stand_time": 0.11,
			"bonus_hp": 240, "bonus_armor": 20, "move_bonus": 0.35,
			"color": Color(0.88, 0.26, 0.38), "accent": Color(1.0, 0.44, 0.56),
			"passive_th": "คอมโบฮิตที่ 3 วิ่งไว +18% และชาร์จเกจหุ่นรูน [R] เพิ่มพิเศษ!",
			"craft_mats": {"emerald_wood": 3, "steam_crystal": 3, "gold_scale": 2},
			"specialty_city": "south",
			"model_path": "res://assets/models/weapons/AvianSwordsman_Sword.gltf",
			"skills": [
				{"key": "Q", "id": "cutlass_q", "name_th": "Crimson Crescent", "delivery": "instant_wave", "q_lunge": 1.35, "cd": 4.4, "range": 3.85, "dmg_mult": 2.05, "shape": "cone", "radius": 3.85, "arc_deg": 128.0, "windup": 0.10, "cc": "slow", "cc_sec": 1.4, "kb": 0.0, "desc_th": "ก้าวพุ่งหยุดพอดีหน้าศัตรู + ฟันคลื่นดาบกว้าง 128° สโลว์ศัตรู (เดินไล่ขณะชาร์จ 2 ขั้นได้ลื่นๆ!)"},
				{"key": "E", "id": "cutlass_e", "name_th": "Bloodstorm Cyclone", "delivery": "attached_channel", "attach_to_owner": true, "anti_slow": true, "ticks": 3, "channel_dur": 0.85, "cd": 10.4, "range": 2.75, "dmg_mult": 2.88, "shape": "circle", "radius": 2.75, "windup": 0.20, "cc": "slow", "cc_sec": 1.2, "kb": 0.0, "desc_th": "ล้างสโลว์ 100% + ปั่นพายุดาบทมิฬติดตัว 3 ฮิต เดินไล่ฟันทะลวงฝูง!"},
			],
		},
		"harpoon": {
			"id": "harpoon", "slot": "weapon", "name_th": "เคียวโซ่วิญญาณยมทูต", "family": "Reaper Scythe",
			"role_id": "bruiser", "role_tag_th": "ยมทูตศึก", "short_stat_th": "โซ่ดึง·เคียวสตั๊น",
			"desc_th": "เคียวโซ่ยมทูตระยะกลาง ยิงโซ่ตรวนเกี่ยวดึงศัตรูเข้าหาตัว + ฟาดตราผนึกสตั๊นหมู่!",
			"base_dmg": 86, "atk_cd": 0.94, "atk_range": 2.25, "is_ranged": false, "stand_time": 0.13,
			"bonus_hp": 232, "bonus_armor": 21, "move_bonus": 0.14,
			"color": Color(0.66, 0.36, 0.98), "accent": Color(0.42, 0.94, 0.88),
			"passive_th": "ฟันปลายระยะเคียวแรง +20% | คอมโบ Q ดึงเข้าตัว+แตกเกราะ → E ฟาดผนึกสตั๊นทันที!",
			"craft_mats": {"gold_scale": 4, "steam_crystal": 2, "emerald_wood": 2},
			"specialty_city": "south",
			"model_path": "res://assets/models/weapons/scythe.gltf",
			"skills": [
				{"key": "Q", "id": "harpoon_w", "name_th": "Soul Chain Hook", "delivery": "skillshot", "proj_speed": 17.0, "interrupts": true, "cd": 5.0, "range": 5.6, "dmg_mult": 1.75, "shape": "pull_line", "radius": 0.95, "windup": 0.18, "cc": "pull", "cc_sec": 0.7, "kb": -3.6, "desc_th": "ยิงโซ่ยมทูตเกี่ยวดึงศัตรูตัวแรก + แตกเกราะ -22% + ขัดสกิลทันที! (ชาร์จ 2 ขั้นโซ่ยาว+แรงขึ้น!)"},
				{"key": "E", "id": "harpoon_e", "name_th": "Tomb Seal", "delivery": "ground_zone", "interrupts": true, "cd": 11.0, "range": 4.2, "dmg_mult": 2.95, "shape": "circle", "radius": 2.5, "windup": 0.36, "cc": "stun", "cc_sec": 1.25, "kb": 0.0, "desc_th": "ฟาดเคียวปักตราผนึกสุสาน สตั๊นหมู่ + ขัดสกิลบอส!"},
			],
		},
		"steam_rifle": {
			"id": "steam_rifle", "slot": "weapon", "name_th": "ปืนเงินล่าแวมไพร์", "family": "Demon Rifle",
			"role_id": "pierce", "role_tag_th": "ล่าปีศาจ", "short_stat_th": "ยิงไกล·กระสุนเงินระเบิด",
			"desc_th": "ปืนยาวนักล่าปีศาจ สาดกระสุนเงินมุมกว้างสโลว์ + ยิงหัวรบรูนระเบิดวงกว้าง!",
			"base_dmg": 82, "atk_cd": 0.96, "atk_range": 6.40, "is_ranged": true, "stand_time": 0.11,
			"bonus_hp": 185, "bonus_armor": 14, "move_bonus": 0.24,
			"color": Color(0.76, 0.84, 0.96), "accent": Color(0.38, 0.92, 1.00),
			"passive_th": "นัดที่ 3 ยิงคริติคอล +35% และเติมเกจหุ่นรูน [R] จากระยะไกล!",
			"craft_mats": {"steam_crystal": 4, "emerald_wood": 3, "moon_talisman": 2},
			"specialty_city": "east",
			"model_path": "res://assets/models/weapons/Marksman_Rifle.gltf",
			"skills": [
				{"key": "Q", "id": "rifle_w", "name_th": "Silver Scatter", "delivery": "instant_wave", "cd": 4.4, "range": 5.0, "dmg_mult": 2.18, "shape": "cone", "radius": 5.0, "arc_deg": 92.0, "windup": 0.16, "cc": "slow", "cc_sec": 1.7, "kb": 0.0, "self_backstep": 0.45, "desc_th": "สาดกระสุนเงิน 92° สโลว์ -38% พร้อมดีดตัวถอยหลัง 0.45 ช่อง!"},
				{"key": "E", "id": "rifle_e", "name_th": "Rune Grenade", "delivery": "grenade_lob", "flight_dur": 0.34, "zone_dur": 3.20, "cd": 10.4, "range": 7.0, "dmg_mult": 3.20, "shape": "circle", "radius": 2.90, "windup": 0.16, "cc": "stun", "cc_sec": 0.45, "kb": 0.0, "desc_th": "โยนระเบิดรูนลอยโค้ง ระเบิดวงกว้าง 2.9 ชะงักศัตรู + ทิ้งวงหน่วงเวลา 3.2 วิ สโลว์ -45%!"},
			],
		},
		"brass_hammer": {
			"id": "brass_hammer", "slot": "weapon", "name_th": "ค้อนศักดิ์สิทธิ์พาลาดิน", "family": "Paladin Maul",
			"role_id": "tank", "role_tag_th": "พาลาดินเกราะ", "short_stat_th": "เกราะ+26 ทุบแตกเกราะ",
			"desc_th": "ค้อนศึกพาลาดินหนักหน่วง ทุบแตกเกราะ -22% ให้ทั้งปาร์ตี้ + พิพากษาแผ่นดินไหว 2 คลื่น!",
			"base_dmg": 88, "atk_cd": 1.04, "atk_range": 1.85, "is_ranged": false, "stand_time": 0.15,
			"bonus_hp": 245, "bonus_armor": 26, "move_bonus": 0.08,
			"color": Color(1.00, 0.80, 0.28), "accent": Color(1.0, 0.92, 0.48),
			"passive_th": "ทุบทำลายเกราะศัตรู -22% (5 วิ) ให้เพื่อนทั้งทีมตีแรงขึ้น!",
			"craft_mats": {"steam_crystal": 4, "emerald_wood": 3, "gold_scale": 2},
			"specialty_city": "east",
			"model_path": "res://assets/models/weapons/Cleric_Mace.gltf",
			"skills": [
				{"key": "Q", "id": "hammer_w", "name_th": "Judgment Smash", "delivery": "instant_wave", "q_lunge": 0.95, "interrupts": true, "cd": 5.0, "range": 3.0, "dmg_mult": 1.95, "shape": "cone", "radius": 3.0, "arc_deg": 96.0, "windup": 0.22, "cc": "armor_stun", "cc_sec": 0.95, "kb": 0.0, "desc_th": "ก้าวทุบค้อนศักดิ์สิทธิ์ สตั๊น + ขัดสกิล + แตกเกราะ -22% (5 วิ)!"},
				{"key": "E", "id": "hammer_e", "name_th": "Cataclysm Quake", "delivery": "attached_channel", "attach_to_owner": true, "ticks": 1, "channel_dur": 0.56, "interrupts": true, "cd": 11.4, "range": 3.5, "dmg_mult": 2.72, "shape": "ring", "radius": 3.5, "windup": 0.30, "cc": "armor_stun", "cc_sec": 1.15, "kb": 0.0, "desc_th": "ทุบพื้นระเบิดคลื่นแสงศักดิ์สิทธิ์ ทลายโล่ + สตั๊นหมู่รอบตัว!"},
			],
		},
		"tide_staff": {
			"id": "tide_staff", "slot": "weapon", "name_th": "คทารูนรัตติกาล", "family": "Nocturne Staff",
			"role_id": "healer", "role_tag_th": "จอมเวทรูน", "short_stat_th": "วังวนดูดฝูง·ฟ้าผ่ารูน",
			"desc_th": "คทาจอมเวทโบราณ เปิดวังวนมืดดูดฝูงมอนรวมจุดกลาง + ฟาดสายฟ้าจันทราสีเลือด!",
			"base_dmg": 78, "atk_cd": 0.94, "atk_range": 6.00, "is_ranged": true, "stand_time": 0.12,
			"bonus_hp": 190, "bonus_armor": 14, "move_bonus": 0.16,
			"color": Color(0.72, 0.40, 1.00), "accent": Color(0.36, 0.94, 0.96),
			"passive_th": "เร่งชาร์จเกจแปลงร่างหุ่นรูน [R] ไวขึ้น +30% จากการร่ายเวท!",
			"craft_mats": {"moon_talisman": 4, "gold_scale": 3, "emerald_wood": 2},
			"specialty_city": "west",
			"model_path": "res://assets/models/weapons/Lorekeeper_Staff.gltf",
			"skills": [
				{"key": "Q", "id": "staff_w", "name_th": "Void Vortex", "delivery": "ground_zone", "interrupts": true, "cd": 4.2, "range": 6.0, "dmg_mult": 1.75, "shape": "vortex", "radius": 2.95, "windup": 0.20, "cc": "pull", "cc_sec": 0.75, "kb": -2.7, "desc_th": "เปิดวังวนมืดกว้าง 2.95 ดูดรวบฝูงมอนเข้าจุดกลาง + ขัดสกิล!"},
				{"key": "E", "id": "staff_e", "name_th": "Crimson Thunder", "delivery": "ground_zone", "ticks": 1, "channel_dur": 0.32, "cd": 10.8, "range": 6.4, "dmg_mult": 3.00, "shape": "circle", "radius": 3.0, "windup": 0.34, "cc": "stun", "cc_sec": 0.95, "kb": 0.0, "desc_th": "เรียกทัณฑ์สายฟ้ารูนผ่าลงพื้นที่ ระเบิดดาเมจ 3 ฮิต + สตั๊นหมู่!"},
			],
		},
	}

	_heads = {
		"captain_hat": {
			"id": "captain_hat", "slot": "head", "name_th": "มงกุฎอัศวิน·ล้างสตั๊น",
			"role_id": "bruiser", "role_tag_th": "ยมทูตศึก", "short_stat_th": "ล้างสตั๊น+โล่16%",
			"desc_th": "Passive ออโต้: ทุก 20 วิ ล้างสตั๊นทันที + กางโล่ศักดิ์สิทธิ์ 16% HP!",
			"bonus_hp": 110, "bonus_armor": 13, "color": Color(0.18, 0.44, 0.96), "trim": Color(0.42, 0.76, 1.00), "dye_col": Color(0.18, 0.44, 0.96),
			"craft_mats": {"emerald_wood": 3, "gold_scale": 2}, "specialty_city": "north",
			"skill": {"key": "Passive", "id": "head_shield", "name_th": "Knight Aegis", "cd": 20.0, "dur": 3.0, "effect": "passive_cleanse_shield", "desc_th": "ทุก 20 วิ เมื่อโดนสตั๊นจะล้างสตั๊นอัตโนมัติ + กางโล่ 16% HP"},
		},
		"steam_goggles": {
			"id": "steam_goggles", "slot": "head", "name_th": "หน้ากากรูน·คริ+ลดCD",
			"role_id": "pierce", "role_tag_th": "ล่าปีศาจ", "short_stat_th": "คริ+14% ลดCD-14%",
			"desc_th": "Passive ออโต้: คริ +14% + ลด CD สกิล Q/E -14% + ชาร์จสกิลไว +12%!",
			"bonus_hp": 108, "bonus_armor": 12, "color": Color(1.00, 0.82, 0.20), "trim": Color(1.00, 0.92, 0.48), "dye_col": Color(1.00, 0.82, 0.20),
			"craft_mats": {"steam_crystal": 3, "emerald_wood": 2}, "specialty_city": "east",
			"skill": {"key": "Passive", "id": "head_focus", "name_th": "Rune Optics", "cd": 0.0, "dur": 0.0, "effect": "passive_crit_cdr", "desc_th": "ติดตัวตลอด: คริ +14% + ลด CD สกิล -14% + ชาร์จไว +12%"},
		},
		"ghost_hood": {
			"id": "ghost_hood", "slot": "head", "name_th": "ฮู้ดเงาแวมไพร์·พรางตัว",
			"role_id": "assassin", "role_tag_th": "นักฆ่าเงา", "short_stat_th": "พรางตัว+ตีแรง25%",
			"desc_th": "Passive ออโต้: เลือด <30% พรางตัวในเงามืด 2 วิ + โล่ 14% + วิ่งไว +40%!",
			"bonus_hp": 100, "bonus_armor": 11, "color": Color(0.94, 0.20, 0.26), "trim": Color(1.00, 0.48, 0.42), "dye_col": Color(0.94, 0.20, 0.26),
			"craft_mats": {"moon_talisman": 3, "emerald_wood": 2}, "specialty_city": "west",
			"skill": {"key": "Passive", "id": "head_vanish", "name_th": "Shadow Veil", "cd": 22.0, "dur": 2.0, "effect": "passive_lowhp_vanish", "desc_th": "ทุก 22 วิ เมื่อเลือด <30% พรางตัว+โล่หมอก 14% + วิ่งไว +40% + ฮิตหน้าแรง +25%"},
		},
		"medic_tricorne": {
			"id": "medic_tricorne", "slot": "head", "name_th": "หมวกนักบวช·ฮีลออโต้",
			"role_id": "healer", "role_tag_th": "จอมเวทรูน", "short_stat_th": "ฮีล+15% ฮีลออโต้",
			"desc_th": "Passive ออโต้: พลังฮีล +15% + ทุก 20 วิ ฮีลตัวเอง/เพื่อนเลือด <55% ทันที 9% HP!",
			"bonus_hp": 115, "bonus_armor": 12, "heal_bonus": 0.15, "color": Color(0.18, 0.88, 0.48), "trim": Color(0.46, 0.98, 0.70), "dye_col": Color(0.18, 0.88, 0.48),
			"craft_mats": {"emerald_wood": 3, "moon_talisman": 2}, "specialty_city": "north",
			"skill": {"key": "Passive", "id": "head_medic", "name_th": "Sacred Blessing", "cd": 20.0, "dur": 0.0, "effect": "passive_medic_pulse", "desc_th": "พลังฮีล +15% + ทุก 20 วิ ฮีลตัวเองหรือเพื่อนใกล้ตัวที่เลือด <55% ทันที 9% HP"},
		},
		"ironclad_helm": {
			"id": "ironclad_helm", "slot": "head", "name_th": "หมวกเกราะปราสาทเหล็ก",
			"role_id": "tank", "role_tag_th": "พาลาดินเกราะ", "short_stat_th": "เกราะ+22 โล่14%",
			"desc_th": "Passive ออโต้: เกราะ +22 + ทุก 18 วิ โดนตีหนัก >12% กางโล่เหล็ก 14% HP!",
			"bonus_hp": 125, "bonus_armor": 22, "color": Color(0.58, 0.62, 0.68), "trim": Color(0.80, 0.84, 0.90), "dye_col": Color(0.58, 0.62, 0.68),
			"craft_mats": {"steam_crystal": 3, "gold_scale": 2}, "specialty_city": "east",
			"skill": {"key": "Passive", "id": "head_ironclad", "name_th": "Iron Fortress", "cd": 18.0, "dur": 4.0, "effect": "passive_heavy_shield", "desc_th": "ทุก 18 วิ เมื่อโดนตีหนัก >12% HP จะกางโล่เหล็ก 14% HP อัตโนมัติ"},
		},
	}

	_chests = {
		"pirate_coat": {
			"id": "pirate_coat", "slot": "chest", "name_th": "เสื้อคลุมแวมไพร์·ดูดเลือด",
			"role_id": "assassin", "role_tag_th": "นักฆ่าเงา", "short_stat_th": "DMG+7% ดูดเลือด·ตัดฮีล",
			"desc_th": "สายล้วง (+7% DMG): สโลว์ + ตีดูดเลือด 22% + ตัดฮีลศัตรู -50%!",
			"bonus_hp": 220, "bonus_armor": 17, "dmg_mult_mod": 1.07, "color": Color(0.94, 0.20, 0.26), "trim": Color(0.96, 0.78, 0.28), "dye_col": Color(0.94, 0.20, 0.26),
			"craft_mats": {"gold_scale": 4, "emerald_wood": 3}, "specialty_city": "south",
			"skill": {"key": "5", "id": "chest_lifesteal", "name_th": "Blood Curse", "cd": 18.5, "dur": 5.0, "effect": "lifesteal_push", "desc_th": "สโลว์+ตัดฮีลศัตรูรอบตัว -50% + ตีดูดเลือด 22% (5 วิ)"},
		},
		"brass_plate": {
			"id": "brass_plate", "slot": "chest", "name_th": "เกราะพาลาดิน·สะท้อนหนาม",
			"role_id": "bruiser", "role_tag_th": "ยมทูตศึก", "short_stat_th": "ลดDMG29% สะท้อน",
			"desc_th": "กึ่งแทงค์: ลดดาเมจที่ได้รับ 29% + สะท้อนดาเมจระยะประชิด 15%!",
			"bonus_hp": 285, "bonus_armor": 26, "dmg_mult_mod": 0.93, "color": Color(0.18, 0.44, 0.96), "trim": Color(0.46, 0.78, 1.00), "dye_col": Color(0.18, 0.44, 0.96),
			"craft_mats": {"emerald_wood": 4, "gold_scale": 4}, "specialty_city": "north",
			"skill": {"key": "5", "id": "chest_fortress", "name_th": "Thorn Aegis", "cd": 22.0, "dur": 4.0, "effect": "damage_reduce", "desc_th": "ลดดาเมจที่โดน 29% + สะท้อนระยะประชิด 15% (4 วิ)"},
		},
		"talisman_robe": {
			"id": "talisman_robe", "slot": "chest", "name_th": "อาภรณ์รูนมืด·คลั่งเจาะเกราะ",
			"role_id": "pierce", "role_tag_th": "ล่าปีศาจ", "short_stat_th": "ตีไว35% เจาะ28%",
			"desc_th": "สายทำลายล้าง (+10% DMG): เร่งตีไว +35% + เจาะเกราะ +28%!",
			"bonus_hp": 195, "bonus_armor": 15, "dmg_mult_mod": 1.10, "color": Color(1.00, 0.82, 0.20), "trim": Color(1.00, 0.94, 0.56), "dye_col": Color(1.00, 0.82, 0.20),
			"craft_mats": {"moon_talisman": 4, "steam_crystal": 3}, "specialty_city": "west",
			"skill": {"key": "5", "id": "chest_frenzy", "name_th": "Rune Frenzy", "cd": 19.0, "dur": 5.0, "effect": "atk_frenzy", "desc_th": "ตีไว +35% + ดาเมจ +18% + เจาะเกราะ 28% (5 วิ)"},
		},
		"herbal_coat": {
			"id": "herbal_coat", "slot": "chest", "name_th": "เสื้อนักบวช·วงเวทฟื้นฟู",
			"role_id": "healer", "role_tag_th": "จอมเวทรูน", "short_stat_th": "วงฮีลหมู่ 26%HP",
			"desc_th": "สายซัพพอร์ต: กางวงเวทมรกต 4 วิ ฮีลทั้งปาร์ตี้ 26% HP + ล้างสโลว์!",
			"bonus_hp": 238, "bonus_armor": 17, "dmg_mult_mod": 1.00, "heal_bonus": 0.10, "color": Color(0.18, 0.88, 0.48), "trim": Color(0.46, 1.00, 0.68), "dye_col": Color(0.18, 0.88, 0.48),
			"craft_mats": {"emerald_wood": 4, "moon_talisman": 3}, "specialty_city": "north",
			"skill": {"key": "5", "id": "chest_heal_zone", "name_th": "Sanctuary Circle", "cd": 21.0, "dur": 4.0, "effect": "heal_zone", "desc_th": "กางวงเวทฮีล 4 วิ ฟื้นเลือดตัวเองและเพื่อนสูงสุด 5 คน (26% HP)"},
		},
		"bastion_cuirass": {
			"id": "bastion_cuirass", "slot": "chest", "name_th": "เกราะป้อมปราสาท·โล่หมู่",
			"role_id": "tank", "role_tag_th": "พาลาดินเกราะ", "short_stat_th": "เกราะ+34 โล่หมู่",
			"desc_th": "แทงค์ปราสาท (+34 เกราะ): โล่ 18% + ลดดาเมจ 36% + แจกโล่เพื่อน + ยั่วยุ!",
			"bonus_hp": 315, "bonus_armor": 34, "dmg_mult_mod": 0.88, "color": Color(0.58, 0.62, 0.68), "trim": Color(0.82, 0.86, 0.92), "dye_col": Color(0.58, 0.62, 0.68),
			"craft_mats": {"steam_crystal": 4, "gold_scale": 4}, "specialty_city": "east",
			"skill": {"key": "5", "id": "chest_bastion", "name_th": "Bastion Taunt", "cd": 22.0, "dur": 4.0, "effect": "bastion_taunt", "desc_th": "โล่ 18% + ลดดาเมจ 36% + แจกโล่เพื่อนรอบตัว 10% + ยั่วยุศัตรู (4 วิ)"},
		},
	}

	_boots = {
		"captain_boots": {
			"id": "captain_boots", "slot": "boots", "name_th": "บูทเงารัตติกาล·พุ่งไว",
			"role_id": "assassin", "role_tag_th": "นักฆ่าเงา", "short_stat_th": "พุ่งหลบ+วิ่ง30%",
			"desc_th": "พุ่งหลบอมตะ + วิ่งไว +30% (2 วิ) + โจมตีครั้งถัดไปแรง +25%!",
			"bonus_hp": 85, "bonus_armor": 9, "move_bonus": 0.48, "is_dash": true, "color": Color(0.94, 0.20, 0.26), "dye_col": Color(0.94, 0.20, 0.26),
			"craft_mats": {"emerald_wood": 2, "gold_scale": 2}, "specialty_city": "north",
			"skill": {"key": "Space", "id": "boot_dash", "name_th": "Shadow Step", "cd": 6.5, "dist": 3.1, "iframe": 0.36, "effect": "dash_sprint", "desc_th": "ก้าวหลบอมตะ + วิ่งไว +30% (2 วิ) + โจมตีครั้งถัดไปแรง +25%!"},
		},
		"gear_boots": {
			"id": "gear_boots", "slot": "boots", "name_th": "บูทจักรกล·พุ่งหมอกทมิฬ",
			"role_id": "pierce", "role_tag_th": "ล่าปีศาจ", "short_stat_th": "พุ่ง+หมอกสโลว์",
			"desc_th": "พุ่งหลบ + ทิ้งหมอกทมิฬสโลว์ศัตรู + ยิงสวนแรง +25%!",
			"bonus_hp": 95, "bonus_armor": 10, "move_bonus": 0.55, "is_dash": true, "color": Color(1.00, 0.82, 0.20), "dye_col": Color(1.00, 0.82, 0.20),
			"craft_mats": {"steam_crystal": 2, "gold_scale": 2}, "specialty_city": "east",
			"skill": {"key": "Space", "id": "boot_smoke", "name_th": "Smoke Dash", "cd": 6.4, "dist": 3.2, "iframe": 0.34, "effect": "dash_smoke", "desc_th": "พุ่งหลบ + ทิ้งหมอกทมิฬสโลว์ศัตรู 2.2 วิ + ฮิตหน้าแรง +25%!"},
		},
		"wave_boots": {
			"id": "wave_boots", "slot": "boots", "name_th": "บูทเลือดศักดิ์สิทธิ์·พุ่งฮีล",
			"role_id": "bruiser", "role_tag_th": "ยมทูตศึก", "short_stat_th": "พุ่ง+เด้งเลือด7%",
			"desc_th": "พุ่งหลบอมตะ + ฟื้นฟูเลือด 7% HP ทันที!",
			"bonus_hp": 90, "bonus_armor": 9, "move_bonus": 0.48, "is_dash": true, "color": Color(0.18, 0.44, 0.96), "dye_col": Color(0.18, 0.44, 0.96),
			"craft_mats": {"gold_scale": 3, "moon_talisman": 2}, "specialty_city": "south",
			"skill": {"key": "Space", "id": "boot_heal", "name_th": "Blood Surge", "cd": 7.5, "dist": 3.0, "iframe": 0.34, "effect": "dash_heal", "desc_th": "พุ่งหลบอมตะ + ฟื้นเลือด 7% ทันที"},
		},
		"medic_stride_boots": {
			"id": "medic_stride_boots", "slot": "boots", "name_th": "บูทนักบุญ·วิ่งฮีลหมู่",
			"role_id": "healer", "role_tag_th": "จอมเวทรูน", "short_stat_th": "วิ่ง45%+ฮีล11%",
			"desc_th": "ไม่พุ่ง! ล้างสโลว์ + วิ่งไว +45% (3.2 วิ) + ฮีลเพื่อนรอบตัว 11% HP!",
			"bonus_hp": 95, "bonus_armor": 10, "move_bonus": 0.50, "is_dash": false, "color": Color(0.18, 0.88, 0.48), "dye_col": Color(0.18, 0.88, 0.48),
			"craft_mats": {"emerald_wood": 2, "moon_talisman": 2}, "specialty_city": "north",
			"skill": {"key": "Space", "id": "boot_medic_stride", "name_th": "Saint Stride", "cd": 9.5, "dist": 0.0, "iframe": 0.0, "effect": "medic_stride", "desc_th": "ล้างสโลว์ + วิ่งไว +45% นาน 3.2 วิ + ฮีลตัวเองและเพื่อนรอบตัว 11% HP"},
		},
		"iron_anchor_boots": {
			"id": "iron_anchor_boots", "slot": "boots", "name_th": "บูทปราการเหล็ก·กันสตั๊น",
			"role_id": "tank", "role_tag_th": "พาลาดินเกราะ", "short_stat_th": "โล่11%+กันCC",
			"desc_th": "ไม่พุ่ง! ปักหลักกางโล่ 11% + ลดดาเมจ 20% + ต้านทานสตั๊น/ดึง 3.0 วิ!",
			"bonus_hp": 105, "bonus_armor": 14, "move_bonus": 0.28, "is_dash": false, "color": Color(0.58, 0.62, 0.68), "dye_col": Color(0.58, 0.62, 0.68),
			"craft_mats": {"steam_crystal": 2, "gold_scale": 2}, "specialty_city": "east",
			"skill": {"key": "Space", "id": "boot_iron_anchor", "name_th": "Iron Anchor", "cd": 15.0, "dist": 0.0, "iframe": 0.0, "effect": "iron_anchor", "desc_th": "กางโล่ 11% HP + ลดดาเมจ 20% + อมตะสตั๊น/ดึง/สโลว์ 3.0 วิ"},
		},
	}

	_pets = {
		"clockwork_parrot": {
			"id": "clockwork_parrot", "slot": "pet", "name_th": "แมวดำรูน·ลดคูลดาวน์",
			"role_id": "pierce", "role_tag_th": "ล่าปีศาจ", "short_stat_th": "ลดCD-5% คริ+4%",
			"desc_th": "ภูตแมวดำกอธิก บินเก็บหีบบัฟอัตโนมัติ + ลด CD สกิล -5% + คริ +4%",
			"glb_path": "res://assets/models/pets/animal-cat.glb",
			"color": Color(0.36, 0.28, 0.56), "wing": Color(0.76, 0.42, 1.00), "bonus_crit": 0.04, "bonus_od": 1.08, "bonus_cdr": 0.05,
		},
		"gold_firefly": {
			"id": "gold_firefly", "slot": "pet", "name_th": "จิ้งจอกโลหิต·คริสูง",
			"role_id": "assassin", "role_tag_th": "นักฆ่าเงา", "short_stat_th": "คริ +6%",
			"desc_th": "ภูตจิ้งจอกแดง เพิ่มโอกาสคริติคอล +6% พร้อมบินเก็บหีบรูนอัตโนมัติ",
			"glb_path": "res://assets/models/pets/animal-fox.glb",
			"color": Color(0.96, 0.36, 0.26), "wing": Color(1.00, 0.78, 0.28), "bonus_crit": 0.06, "bonus_od": 1.08,
		},
		"mini_naga": {
			"id": "mini_naga", "slot": "pet", "name_th": "ราชสีห์ทองคำ·เร่งหุ่นรูน",
			"role_id": "bruiser", "role_tag_th": "ยมทูตศึก", "short_stat_th": "คริ+5% เกจหุ่น+18%",
			"desc_th": "ภูตราชสีห์ผู้พิทักษ์ปราสาท คริ +5% + เร่งเกจแปลงร่างหุ่นรูน [R] ไว +18%",
			"glb_path": "res://assets/models/pets/animal-lion.glb",
			"color": Color(1.00, 0.80, 0.26), "wing": Color(0.42, 0.92, 1.00), "bonus_crit": 0.05, "bonus_od": 1.18,
		},
		"ghost_lantern": {
			"id": "ghost_lantern", "slot": "pet", "name_th": "นกฮูกรัตติกาล·เกจหุ่นไวสุด",
			"role_id": "healer", "role_tag_th": "จอมเวทรูน", "short_stat_th": "เกจหุ่น [R] +25%",
			"desc_th": "นกฮูกเวทมนตร์โบราณ ชาร์จเกจแปลงร่างหุ่นรูน [R] ไวขึ้น +25%",
			"glb_path": "res://assets/models/pets/animal-parrot.glb",
			"color": Color(0.76, 0.40, 1.00), "wing": Color(0.38, 0.92, 1.00), "bonus_crit": 0.03, "bonus_od": 1.25,
		},
	}

	_apply_json_catalog_overrides()


static func _apply_json_catalog_overrides() -> void:
	if not FileAccess.file_exists(CATALOG_JSON_PATH):
		return
	var f: FileAccess = FileAccess.open(CATALOG_JSON_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var data: Dictionary = parsed as Dictionary
	var pairs: Array = [
		["weapons", _weapons], ["heads", _heads], ["chests", _chests], ["boots", _boots], ["pets", _pets]
	]
	for pair in pairs:
		var k_sec: String = str(pair[0])
		var target_d: Dictionary = pair[1]
		if not data.has(k_sec) or typeof(data[k_sec]) != TYPE_DICTIONARY:
			continue
		var src_sec: Dictionary = data[k_sec]
		for iid in src_sec.keys():
			if target_d.has(iid) and typeof(src_sec[iid]) == TYPE_DICTIONARY:
				var ov: Dictionary = src_sec[iid]
				for fk in ov.keys():
					if fk == "summary_th":
						target_d[iid]["desc_th"] = str(ov[fk])
					else:
						target_d[iid][fk] = ov[fk]


static func get_weapons() -> Dictionary:
	_ensure_loaded()
	return _weapons

static func get_heads() -> Dictionary:
	_ensure_loaded()
	return _heads

static func get_chests() -> Dictionary:
	_ensure_loaded()
	return _chests

static func get_boots() -> Dictionary:
	_ensure_loaded()
	return _boots

static func get_pets() -> Dictionary:
	_ensure_loaded()
	return _pets


static func get_item_def(slot: String, item_id: String) -> Dictionary:
	_ensure_loaded()
	match slot:
		"weapon": return _weapons.get(item_id, _weapons["cutlass"])
		"head": return _heads.get(item_id, _heads["captain_hat"])
		"chest": return _chests.get(item_id, _chests["pirate_coat"])
		"boots": return _boots.get(item_id, _boots["captain_boots"])
		"pet": return _pets.get(item_id, _pets["clockwork_parrot"])
	return {}


static func format_item_name(item: Dictionary) -> String:
	var slot: String = str(item.get("slot", "weapon"))
	var def: Dictionary = get_item_def(slot, str(item.get("item_id", "")))
	var base_n: String = str(def.get("name_th", "ไอเทม"))
	if slot == "pet":
		return base_n
	var tier: int = clampi(int(item.get("tier", 1)), 1, 6)
	var plus: int = clampi(int(item.get("plus", 0)), 0, 10)
	var fav: String = "★ " if bool(item.get("locked", false)) else ""
	if plus > 0:
		return "%sขั้น %d %s +%d" % [fav, tier, base_n, plus]
	return "%sขั้น %d %s" % [fav, tier, base_n]


static func calc_item_ip(item: Dictionary) -> int:
	var tier: int = clampi(int(item.get("tier", 1)), 1, 6)
	var plus: int = clampi(int(item.get("plus", 0)), 0, 10)
	return 600 + (tier - 1) * 140 + plus * 35


static func calc_stat_mult(tier: int, plus: int) -> float:
	var t_i: int = clampi(tier, 1, 6)
	var p_i: int = clampi(plus, 0, 10)
	return TIER_MULT[t_i] * PLUS_MULT[p_i]


static func get_craft_cost(slot: String, item_id: String, tier: int) -> Dictionary:
	var def: Dictionary = get_item_def(slot, item_id)
	var base_mats: Dictionary = def.get("craft_mats", {"emerald_wood": 3})
	var t_scale: int = clampi(tier, 1, 6)
	var out_mats: Dictionary = {}
	for mk in base_mats.keys():
		out_mats[mk] = int(base_mats[mk]) * t_scale
	var silver: int = 120 * t_scale * t_scale
	return {"mats": out_mats, "silver": silver, "specialty_city": str(def.get("specialty_city", "north"))}


const CLASS_STARTER_LOADOUTS: Dictionary = {
	"cutlass":      {"weapon": "cutlass",      "head": "ghost_hood",     "chest": "pirate_coat",     "boots": "captain_boots",      "pet": "clockwork_parrot"},
	"brass_hammer": {"weapon": "brass_hammer", "head": "ironclad_helm",  "chest": "bastion_cuirass", "boots": "iron_anchor_boots",  "pet": "mini_naga"},
	"harpoon":      {"weapon": "harpoon",      "head": "captain_hat",    "chest": "brass_plate",     "boots": "wave_boots",         "pet": "clockwork_parrot"},
	"steam_rifle":  {"weapon": "steam_rifle",  "head": "steam_goggles",  "chest": "talisman_robe",   "boots": "gear_boots",         "pet": "clockwork_parrot"},
	"tide_staff":   {"weapon": "tide_staff",   "head": "medic_tricorne", "chest": "herbal_coat",     "boots": "medic_stride_boots", "pet": "ghost_lantern"},
}


static func get_class_starter_loadout(weapon_id: String) -> Dictionary:
	return CLASS_STARTER_LOADOUTS.get(weapon_id, CLASS_STARTER_LOADOUTS["cutlass"]).duplicate()


static func calc_armor_mult(tier: int, plus: int) -> float:
	var m: float = calc_stat_mult(tier, plus)
	return 1.0 + (m - 1.0) * 0.18


static func compute_loadout_stats(
	weapon_id: String,
	head_id: String,
	chest_id: String,
	boots_id: String,
	tier: int = 1,
	plus: int = 0,
	pet_id: String = "clockwork_parrot"
) -> Dictionary:
	var w_def: Dictionary = get_item_def("weapon", weapon_id)
	var h_def: Dictionary = get_item_def("head", head_id)
	var c_def: Dictionary = get_item_def("chest", chest_id)
	var b_def: Dictionary = get_item_def("boots", boots_id)
	var p_def: Dictionary = get_item_def("pet", pet_id)
	var m: float = calc_stat_mult(tier, plus)
	var am: float = calc_armor_mult(tier, plus)
	var max_hp: int = int(round(
		520.0
		+ float(w_def.get("bonus_hp", 100)) * m
		+ float(h_def.get("bonus_hp", 90)) * m
		+ float(c_def.get("bonus_hp", 180)) * m
		+ float(b_def.get("bonus_hp", 65)) * m
	))
	# Anti-Ranged-Tank Exploit: Ranged weapons wearing heavy Paladin/Bastion plate trade -8%..-14% weapon damage for survivability!
	var ranged_tank_pen: float = 1.0
	if bool(w_def.get("is_ranged", false)):
		if chest_id == "bastion_cuirass":
			ranged_tank_pen = 0.86
		elif chest_id == "brass_plate":
			ranged_tank_pen = 0.92
	var dmg: float = float(w_def.get("base_dmg", 34)) * m * float(c_def.get("dmg_mult_mod", 1.0)) * ranged_tank_pen
	var armor: float = (
		float(w_def.get("bonus_armor", 10)) * am
		+ float(h_def.get("bonus_armor", 10)) * am
		+ float(c_def.get("bonus_armor", 18)) * am
		+ float(b_def.get("bonus_armor", 8)) * am
	)
	var move_spd: float = 1.62 + float(w_def.get("move_bonus", 0.0)) * 0.65 + float(b_def.get("move_bonus", 0.28)) * 0.65
	var crit_chance: float = 0.12 + float(p_def.get("bonus_crit", 0.04))
	var ip_v: int = 600 + (clampi(tier, 1, 6) - 1) * 140 + clampi(plus, 0, 10) * 35
	return {
		"max_hp": max_hp, "dmg": dmg, "armor": armor, "move_spd": move_spd,
		"atk_cd": float(w_def.get("atk_cd", 0.95)), "atk_range": float(w_def.get("atk_range", 2.0)),
		"is_ranged": bool(w_def.get("is_ranged", false)), "stand_time": float(w_def.get("stand_time", 0.12)),
		"crit_chance": crit_chance, "od_mult": float(p_def.get("bonus_od", 1.0)),
		"ip": ip_v, "weapon_tier": clampi(tier, 1, 6), "weapon_plus": clampi(plus, 0, 10),
		"weapon_def": w_def, "head_def": h_def, "chest_def": c_def, "boots_def": b_def, "pet_def": p_def,
	}
