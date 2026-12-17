class_name MechRegistry
extends RefCounted
## IRON CRYPT — User-Approved 5 Weapons <-> 5 Signature 3D Rune-Mechs (Class-Locked 1:1)
## 1. cutlass (Barbarian 🔴)     <-> blade_bot     (Robot_Two Yellow + SpaceRanger_Blade)
## 2. brass_hammer (Knight ⚪)    <-> clanker       (Clanker Steel Rig_Large + hammer_A)
## 3. harpoon (Rogue 🔵)          <-> shotgun_bot   (Robot_Two Blue + Skeleton_Scythe #W18)
## 4. steam_rifle (Marksman 🟡)   <-> plasma_trooper(Robot_One White + sniper.glb #W51)
## 5. tide_staff (Mage 🟢)        <-> arcane_orb    (Robot_Two Yellow + staff_D)

const MECH_DURATION_SEC: float = 12.0
const MECH_PVP_DURATION_SEC: float = 10.0
const MECH_PVP_KILL_EXTEND_SEC: float = 1.5
const MECH_PVP_MAX_EXTEND_SEC: float = 3.0
const MECH_PVP_KILL_SHIELD_PCT: float = 0.08
const MECH_PVE_KILL_EXTEND_SEC: float = 1.0
const MECH_PVE_MAX_CAP_SEC: float = 16.0
const MECH_OVERHEAT_COOLDOWN_SEC: float = 20.0
const MECH_CORE_OVERLOAD_MIN_ELAPSED: float = 1.5
const MECH_TRANSFORM_SEC: float = 0.45
const MECH_TRANSFORM_SWAP_AT: float = 0.22
const MECH_DMG_MULT: float = 1.15
const MECH_ARMOR_MULT: float = 1.15
const MECH_SHIELD_PCT: float = 0.24
const MECH_CC_REDUCE: float = 0.20
const MECH_MOVE_MULT: float = 1.10

const WEAPON_TO_MECH: Dictionary = {
	"cutlass":      "blade_bot",
	"brass_hammer": "clanker",
	"harpoon":      "shotgun_bot",
	"steam_rifle":  "plasma_trooper",
	"tide_staff":   "arcane_orb",
}

const MECHS: Dictionary = {
	"blade_bot": {
		"id": "blade_bot",
		"bound_weapon": "cutlass",
		"name_th": "หุ่นจักรกลดาบแสงรูน",
		"sub_th": "Blade Automaton · Robot_Two เหลือง + ดาบแสงคู่",
		"role_th": "นักฆ่าจักรกล / สับพายุใบมีดแสงคู่",
		"desc_th": "หุ่นรบประจำสายดาบคู่ ควงดาบพลังงานแสงฟ้าสองมือ ก้าวพุ่งผ่าจันทร์กว้าง + ปั่นพายุดาบแสง 3 ฮิต!",
		"glb_path": "res://assets/models/mechs/Robot_Two.glb",
		"glb_alt_model": "",
		"tex_default": "res://assets/models/mechs/robot_texture.png",
		"tex_alt": "res://assets/models/mechs/robot_texture_alt.png",
		"skin_names_th": ["เหลืองสุริยัน (Solar Yellow)", "ฟ้าอาร์เคน (Arcane Blue)"],
		"weapon_r_gltf": "res://assets/models/mechs/SpaceRanger_Blade.gltf",
		"weapon_l_gltf": "res://assets/models/mechs/SpaceRanger_Blade.gltf",
		"scale_mult": 1.28,
		"shield_pct": 0.22,
		"dmg_mult": 1.15,
		"armor_mult": 1.15,
		"armor_add": 0.0,
		"cc_reduce": 0.20,
		"move_mult": 1.10,
		"atk_range": 2.20,
		"atk_cd": 0.74,
		"is_ranged": false,
		"aura_col": Color(0.96, 0.28, 0.34),
		"accent": Color(0.36, 0.96, 1.00),
		"locomotion": "automaton_walk",
		"step_sfx": "medium",
		"step_interval": 0.38,
		"sfx_atk": "mech_laser_retro",
		"sfx_q": "mech_laser_retro",
		"sfx_e": "mech_boom",
		"skills": [
			{
				"key": "Q", "id": "clanker_slash_q", "name_th": "Plasma Cleave",
				"delivery": "instant_wave", "q_lunge": 1.85, "anti_slow": true, "cd": 3.8, "range": 4.4, "dmg_mult": 2.68,
				"shape": "cone", "radius": 4.4, "arc_deg": 132.0, "windup": 0.10,
				"cc": "slow", "cc_sec": 1.5, "kb": 0.0,
				"desc_th": "ล้างสโลว์ + ก้าวพุ่ง 1.85 ฟันคลื่นดาบแสงกว้าง 132° ระยะ 4.4 แรงจัดพร้อมสโลว์!"
			},
			{
				"key": "E", "id": "clanker_storm_e", "name_th": "Overdrive Cyclone",
				"delivery": "attached_channel", "attach_to_owner": true, "anti_slow": true, "ticks": 3, "channel_dur": 0.84,
				"cd": 8.6, "range": 3.4, "dmg_mult": 3.98,
				"shape": "circle", "radius": 3.4, "windup": 0.16,
				"cc": "slow", "cc_sec": 1.4, "kb": 0.0,
				"desc_th": "ล้างสโลว์ 100% + ปั่นพายุดาบแสงวงกว้าง 3.4 สามฮิต เดินไล่สับทั้งฝูง!"
			},
		],
	},
	"clanker": {
		"id": "clanker",
		"bound_weapon": "brass_hammer",
		"name_th": "อัศวินโครงเหล็กทลายป้อม",
		"sub_th": "Clanker Titan · ค้อนยักษ์เหล็กกล้า",
		"role_th": "แทงก์หนัก / ทุบแตกเกราะ",
		"desc_th": "หุ่นโครงเหล็กยักษ์ประจำสายค้อน กางโล่เกราะ +28% HP เหวี่ยงค้อนยักษ์ทุบแตกเกราะและระเบิดแผ่นดินไหว 2 คลื่นซ้อน!",
		"glb_path": "res://assets/models/mechs/Clanker.glb",
		"glb_alt_model": "",
		"tex_default": "res://assets/models/mechs/clanker_texture.png",
		"tex_alt": "res://assets/models/mechs/clanker_texture_alt.png",
		"skin_names_th": ["เหล็กวิญญาณเทา (Steel Iron)", "เขียวมะกอกศึก (War Olive)"],
		"weapon_r_gltf": "res://assets/models/weapons/hammer_A.gltf",
		"weapon_l_gltf": "",
		"scale_mult": 1.62,
		"shield_pct": 0.28,
		"dmg_mult": 1.15,
		"armor_mult": 1.15,
		"armor_add": 0.0,
		"cc_reduce": 0.22,
		"move_mult": 1.10,
		"atk_range": 2.35,
		"atk_cd": 0.90,
		"is_ranged": false,
		"aura_col": Color(0.76, 0.82, 0.92),
		"accent": Color(0.96, 0.84, 0.36),
		"locomotion": "large_stride",
		"step_sfx": "heavy",
		"step_interval": 0.42,
		"sfx_atk": "mech_quake_boom",
		"sfx_q": "mech_quake_boom",
		"sfx_e": "mech_quake_boom",
		"skills": [
			{
				"key": "Q", "id": "mech_minigun_q", "name_th": "Titan Smash",
				"delivery": "instant_wave", "q_lunge": 1.55, "interrupts": true, "cd": 4.0, "range": 4.4, "dmg_mult": 2.52,
				"shape": "cone", "radius": 4.4, "arc_deg": 102.0, "windup": 0.18,
				"cc": "armor_stun", "cc_sec": 1.05, "kb": 0.0,
				"desc_th": "ก้าวหวดค้อนยักษ์คลื่นกระแทก 102° ระยะ 4.4 แตกเกราะ -22% + สตั๊น + ขัดสกิล!"
			},
			{
				"key": "E", "id": "mech_quake_e", "name_th": "Seismic Slam",
				"delivery": "attached_channel", "attach_to_owner": true, "ticks": 2, "channel_dur": 0.54,
				"interrupts": true, "cd": 9.2, "range": 4.2, "dmg_mult": 3.72,
				"shape": "ring", "radius": 4.2, "windup": 0.20,
				"cc": "armor_stun", "cc_sec": 1.25, "kb": 0.0,
				"desc_th": "ทุบค้อนยักษ์ระเบิดช็อกเวฟ 360° วงกว้าง 4.2 สองคลื่นซ้อน แตกเกราะ + สตั๊นหมู่!"
			},
		],
	},
	"shotgun_bot": {
		"id": "shotgun_bot",
		"bound_weapon": "harpoon",
		"name_th": "หุ่นยมทูตเคียวสีน้ำเงิน",
		"sub_th": "Reaper Bot · Robot_Two ฟ้า + เคียว #W18",
		"role_th": "จู่โจมระยะกลาง / เกี่ยวดึง+ฟาดเคียว",
		"desc_th": "หุ่นรบยมทูตสีน้ำเงินประจำสายเคียว ควงเคียวโครงกระดูก #W18 ยิงตะขอเลเซอร์กระชากเหยื่อเข้ามาฟาดเคียว + ผนึกโซนสตั๊นหมู่!",
		"glb_path": "res://assets/models/mechs/Robot_Two.glb",
		"glb_alt_model": "",
		"tex_default": "res://assets/models/mechs/robot_texture_alt.png",
		"tex_alt": "res://assets/models/mechs/robot_texture.png",
		"skin_names_th": ["น้ำเงินจู่โจม (Tactical Blue)", "เหลืองสุริยัน (Solar Yellow)"],
		"weapon_r_gltf": "res://assets/models/weapons/Skeleton_Scythe.gltf",
		"weapon_l_gltf": "",
		"scale_mult": 1.28,
		"shield_pct": 0.22,
		"dmg_mult": 1.15,
		"armor_mult": 1.15,
		"armor_add": 0.0,
		"cc_reduce": 0.20,
		"move_mult": 1.10,
		"atk_range": 2.25,
		"atk_cd": 0.80,
		"is_ranged": false,
		"aura_col": Color(0.20, 0.52, 1.00),
		"accent": Color(0.42, 0.86, 1.00),
		"locomotion": "automaton_walk",
		"step_sfx": "medium",
		"step_interval": 0.38,
		"sfx_atk": "mech_laser_retro",
		"sfx_q": "mech_thruster_a",
		"sfx_e": "mech_forcefield",
		"skills": [
			{
				"key": "Q", "id": "ranger_pull_q", "name_th": "Grapple Chain",
				"delivery": "skillshot", "proj_speed": 19.0, "interrupts": true, "cd": 4.2, "range": 6.8, "dmg_mult": 2.62,
				"shape": "pull_line", "radius": 1.15, "windup": 0.16,
				"cc": "pull", "cc_sec": 0.85, "kb": -4.4,
				"desc_th": "ยิงตะขอเลเซอร์ระยะ 6.8 กระชากศัตรูเข้ามาฟาดเคียว + แตกเกราะ + ขัดสกิล!"
			},
			{
				"key": "E", "id": "ranger_wing_e", "name_th": "Gravity Seal",
				"delivery": "ground_zone", "interrupts": true, "cd": 9.0, "range": 5.4, "dmg_mult": 3.55,
				"shape": "circle", "radius": 3.2, "windup": 0.20,
				"cc": "stun", "cc_sec": 1.35, "kb": 0.0,
				"desc_th": "ฟาดเคียวปลดปล่อยสนามแรงโน้มถ่วงวงกว้าง 3.2 ออกไว + สตั๊นหมู่ + ขัดสกิล!"
			},
		],
	},
	"plasma_trooper": {
		"id": "plasma_trooper",
		"bound_weapon": "steam_rifle",
		"name_th": "หุ่นพลซุ่มยิงสไนเปอร์รูน",
		"sub_th": "Sniper Trooper · Robot_One + ปืนสไนเปอร์ W51",
		"role_th": "สไนเปอร์ระยะไกล / ระเบิดวงกว้าง",
		"desc_th": "หุ่นจักรกลพลซุ่มยิงประจำสายปืน ยิงลำแสงเรลกันพลาสมาทะลุเส้นตรง + ปาแคปซูลพลาสมาระเบิดวงกว้าง!",
		"glb_path": "res://assets/models/mechs/Robot_One.glb",
		"glb_alt_model": "",
		"tex_default": "res://assets/models/mechs/robot_texture.png",
		"tex_alt": "res://assets/models/mechs/robot_texture_alt.png",
		"skin_names_th": ["ขาวสไนเปอร์ (Arctic White)", "ฟ้าไซเบอร์ (Cyber Cyan)"],
		"weapon_r_gltf": "res://assets/models/weapons/sniper.glb",
		"weapon_l_gltf": "",
		"scale_mult": 1.28,
		"shield_pct": 0.24,
		"dmg_mult": 1.15,
		"armor_mult": 1.15,
		"armor_add": 0.0,
		"cc_reduce": 0.20,
		"move_mult": 1.10,
		"atk_range": 6.80,
		"atk_cd": 0.82,
		"is_ranged": true,
		"aura_col": Color(1.00, 0.82, 0.20),
		"accent": Color(1.00, 0.92, 0.48),
		"locomotion": "rifle_march",
		"step_sfx": "medium",
		"step_interval": 0.38,
		"sfx_atk": "mech_laser_heavy",
		"sfx_q": "mech_laser_heavy",
		"sfx_e": "mech_boom",
		"skills": [
			{
				"key": "Q", "id": "plasma_fan_q", "name_th": "Plasma Railgun",
				"delivery": "instant_wave", "cd": 4.6, "range": 8.6, "dmg_mult": 2.55,
				"shape": "line", "radius": 0.80, "arc_deg": 0.0, "windup": 0.14,
				"cc": "heavy_slow", "cc_sec": 1.4, "kb": 0.0, "self_backstep": 0.45,
				"desc_th": "ยิงลำแสงพลาสมาเรลกันเจาะเกราะ 16% ทะลุเส้นตรง 8.6 ช่อง สโลว์หนัก -45% พร้อมไอพ่นดีดถอย!"
			},
			{
				"key": "E", "id": "plasma_cannon_e", "name_th": "Plasma Bomb",
				"delivery": "grenade_lob", "flight_dur": 0.26, "zone_dur": 2.80,
				"interrupts": true, "cd": 8.8, "range": 8.0, "dmg_mult": 3.20,
				"shape": "circle", "radius": 3.30, "windup": 0.15,
				"cc": "stun", "cc_sec": 0.60, "kb": 0.0,
				"desc_th": "ปาแคปซูลพลาสมาลอยโค้ง ระเบิดวงกว้าง 3.3 ขัดสกิล + ทิ้งสนามแรงโน้มถ่วง 2.8 วิ สโลว์หนัก!"
			},
		],
	},
	"arcane_orb": {
		"id": "arcane_orb",
		"bound_weapon": "tide_staff",
		"name_th": "จักรกลจอมเวทรูนอาร์เคน",
		"sub_th": "Arcane Automaton · Robot_Two มรกตอาร์เคน + คทาผลึก",
		"role_th": "จอมเวทจักรกล / ดูดฝูง + EMP",
		"desc_th": "หุ่นเวทจักรกลมรกตโบราณประจำสายคทา ก้าวเดินแบบออโตมาตอน เปิดหลุมแรงโน้มถ่วงดูดฝูง + ผ่าสนาม EMP 2 จังหวะ!",
		"glb_path": "res://assets/models/mechs/Robot_Two.glb",
		"glb_alt_model": "",
		"tex_default": "res://assets/models/mechs/robot_texture.png",
		"tex_alt": "res://assets/models/mechs/robot_texture_alt.png",
		"body_tint": Color(0.36, 0.94, 0.76),
		"skin_names_th": ["มรกตอาร์เคน (Arcane Jade)", "ครามเวทมนตร์ (Mystic Cyan)"],
		"weapon_r_gltf": "res://assets/models/weapons/staff_D.gltf",
		"weapon_l_gltf": "",
		"scale_mult": 1.28,
		"shield_pct": 0.22,
		"dmg_mult": 1.15,
		"armor_mult": 1.15,
		"armor_add": 0.0,
		"cc_reduce": 0.20,
		"move_mult": 1.10,
		"atk_range": 5.60,
		"atk_cd": 0.83,
		"is_ranged": true,
		"aura_col": Color(0.20, 0.90, 0.52),
		"accent": Color(0.46, 1.00, 0.72),
		"locomotion": "automaton_walk",
		"step_sfx": "medium",
		"step_interval": 0.42,
		"sfx_atk": "mech_computer",
		"sfx_q": "mech_forcefield",
		"sfx_e": "mech_forcefield",
		"skills": [
			{
				"key": "Q", "id": "orb_vortex_q", "name_th": "Astral Vortex",
				"delivery": "ground_zone", "interrupts": true, "cd": 4.0, "range": 6.8, "dmg_mult": 2.46,
				"shape": "vortex", "radius": 3.6, "windup": 0.18,
				"cc": "pull", "cc_sec": 0.90, "kb": -3.2,
				"desc_th": "เปิดหลุมแรงโน้มถ่วงวงกว้าง 3.6 ดูดรวบศัตรู + ขัดสกิล + ฮีลเพื่อนรอบตัว 6% HP!"
			},
			{
				"key": "E", "id": "orb_emp_e", "name_th": "Orbital Storm",
				"delivery": "ground_zone", "ticks": 2, "channel_dur": 0.36, "interrupts": true,
				"cd": 9.0, "range": 7.2, "dmg_mult": 3.85,
				"shape": "circle", "radius": 3.6, "windup": 0.18,
				"cc": "stun", "cc_sec": 1.15, "kb": 0.0,
				"desc_th": "ผ่าคลื่น EMP รูน 2 จังหวะวงกว้าง 3.6 จังหวะแรกสตั๊นหมู่ + จังหวะสองหน่วงช้า + ฮีลเพื่อนรอบตัว 8% HP!"
			},
		],
	},
}

const ORDER: Array[String] = ["blade_bot", "clanker", "shotgun_bot", "plasma_trooper", "arcane_orb"]


static func get_mech(mech_id: String) -> Dictionary:
	match mech_id:
		"combat_mech": return MECHS["clanker"]
		"valkyrie_jet": return MECHS["shotgun_bot"]
		"pulse_robot": return MECHS["plasma_trooper"]
	return MECHS.get(mech_id, MECHS["blade_bot"])


static func get_mech_for_weapon(weapon_id: String) -> String:
	return str(WEAPON_TO_MECH.get(weapon_id, "blade_bot"))


static func get_weapon_for_mech(mech_id: String) -> String:
	var m: Dictionary = get_mech(mech_id)
	return str(m.get("bound_weapon", "cutlass"))


static func get_order() -> Array[String]:
	return ORDER
