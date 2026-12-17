class_name QuestRegistry
extends RefCounted
## หุ่นเหล็กไหล (WATER IRON) — Story Arc A: "แกนเหล็กไหลตื่นขึ้น"
## Balanced 6-Chapter Main Story Questline (Lv.1 -> Lv.20) + Post-Story Repeatable Bounties!

const ChunkData := preload("res://scripts/world_explore/world_chunk_data.gd")
const EquipReg := preload("res://scripts/data/equipment_registry.gd")

const NPC_POS: Dictionary = {
	"somchai": Vector2(-2.7, 7.1),
	"blacksmith": Vector2(2.8, 5.8),
	"tamaen": Vector2(8.0, 6.3),
	"kinn": Vector2(59.4, -17.6), # Safe 8m Summit western crest — clear of ALL Summit mob aggro!
}

const NPC_SHORT: Dictionary = {
	"somchai": "ลุงสมชาย",
	"blacksmith": "ช่างเหล็กทมิฬ",
	"tamaen": "ตาแม้น",
	"kinn": "อาจารย์คิน",
}

const NPC_WARP_POS: Dictionary = {
	"somchai": Vector2(-1.2, 8.2),
	"blacksmith": Vector2(1.4, 7.6),
	"tamaen": Vector2(6.8, 7.4),
	"kinn": Vector2(60.2, -16.8), # Safe Stair C top landing beside Master Kinn (6.5m+ from every mob!)
}


static func adapt_text_for_platform(txt: String, is_mobile: bool) -> String:
	## Removes PC keyboard key hints ([R], [C], [Space], [K], [F], [Tab]) cleanly on Touch/Mobile UI!
	if not is_mobile:
		return txt
	var s: String = txt
	s = s.replace("กด [R] อัญเชิญหุ่นเหล็กไหล", "แตะปุ่ม [แปลงหุ่น] อัญเชิญหุ่นเหล็กไหล")
	s = s.replace("กดแปลงร่างหุ่น [R]", "แตะปุ่ม [แปลงหุ่น]")
	s = s.replace("กด [R] แปลงร่าง", "แตะปุ่ม [แปลงหุ่น] แปลงร่าง")
	s = s.replace(" [R]", "")
	s = s.replace("[R]", "ปุ่มแปลงหุ่น")
	s = s.replace(" [C]", "")
	s = s.replace("[C]", "ปุ่มเกราะ")
	s = s.replace(" [Space]", "")
	s = s.replace("[Space]", "ปุ่มพุ่ง")
	s = s.replace(" [Tab]", "")
	s = s.replace("[Tab]", "")
	s = s.replace(" [K]", "")
	s = s.replace("[F / ESC]", "")
	s = s.replace("คลิกเลือก", "แตะเลือก")
	return s.strip_edges()


static func get_main_chapter(idx: int) -> Dictionary:
	match idx:
		0:
			return {
				"id": "ch1_camp_call",
				"chapter": 1,
				"title": "บทที่ 1/6 · เสียงเรียกแห่งแคมป์มรกต",
				"short_title": "บท 1/6 · ทุ่งตะวันออก",
				"giver_npc": "somchai",
				"turnin_npc": "somchai",
				"accept_dialog": "“ตื่นแล้วเรอะเจ้าหนุ่ม! รอยแยกมิติใต้หุบเขามรกตเพิ่งปะทุ สัตว์ป่าเลยเริ่มคลั่งกันหมด...\nแต่แปลกมาก ข้าเห็นประกาย ‘แกนเหล็กไหล’ โบราณสะท้อนออกมาจากตัวเจ้า!\nลองออกไปปราบมอนที่ ลานทุ่งหญ้าตะวันออก 3 ตัว ดูก่อน แล้วค่อยกลับมาหาข้า!”",
				"progress_dialog": "“มอนทุ่งตะวันออกอยู่เหนือแคมป์ขึ้นบันไดหินไปนิดเดียว ปราบครบ 3 ตัวแล้วรีบกลับมาหาลุงนะ!”",
				"turnin_dialog": "“ฝีมือไม่ธรรมดาเลยเจ้าหนุ่ม! แสงเหล็กไหลในตัวเจ้าเริ่มตอบสนองชัดขึ้นแล้ว\nรับทองกับหินหลอมศัสตรานี่ไป แล้วลองแวะไปคุยกับ ช่างเหล็กทมิฬ ข้างทั่งเหล็กดูสิ เขาช่วยปลุกพลังอาวุธเจ้าได้!”",
				"objectives": [
					{"key": "east_kills", "label": "ปราบมอนทุ่งตะวันออก", "target": 3},
				],
				"target_pos": Vector2(14.5, -14.5),
				"warp_pos": Vector2(9.4, -10.0),
				"rewards": {"exp": 260, "gold": 160, "mats": {"weapon_stone": 2}},
			}
		1:
			return {
				"id": "ch2_forge_core",
				"chapter": 2,
				"title": "บทที่ 2/6 · ปลุกคมศัสตราเหล็กไหล",
				"short_title": "บท 2/6 · ตีบวก & สเตตัส",
				"giver_npc": "blacksmith",
				"turnin_npc": "blacksmith",
				"accept_dialog": "“โฮ่! ลุงสมชายพูดไม่ผิดจริงๆ อาวุธในมือเจ้ามีรอยสลักแกนเหล็กไหลโบราณซ่อนอยู่!\nลองใช้ทองกับหินหลอมตีบวกอาวุธหรือชุดเกราะที่ทั่งเหล็กของข้าสัก 1 ครั้ง\nแล้วเปิดหน้าต่าง [◆ ตัวละคร] ลองอัพแต้มพลังตัวละครสัก 1 แต้ม ดูพลังที่เปลี่ยนไปสิ!”",
				"progress_dialog": "“ตีบวกอาวุธหรือเกราะที่โรงตีเหล็กข้า 1 ครั้ง และอัพแต้มพลังใน [◆ ตัวละคร] อย่างน้อย 1 แต้ม เสร็จแล้วมาคุยกับข้าเลย!”",
				"turnin_dialog": "“เยี่ยมมาก! คมอาวุธกับพลังกายเจ้าผสานกันเป็นหนึ่งเดียวแล้ว\nนี่คือ หินหลอมเกราะเหล็ก แถมให้! กลับไปหา ลุงสมชาย เถอะ แกมีเรื่องตำนาน ‘หุ่นเหล็กไหล’ จะบอกเจ้า!”",
				"objectives": [
					{"key": "forge_done", "label": "ตีบวกอาวุธ/เกราะที่โรงตีเหล็ก", "target": 1},
					{"key": "stat_done", "label": "อัพแต้มพลังใน ◆ ตัวละคร", "target": 1},
				],
				"target_pos": Vector2(2.8, 5.8),
				"warp_pos": Vector2(1.4, 7.6),
				"rewards": {"exp": 550, "gold": 220, "mats": {"armor_stone": 2}},
			}
		2:
			return {
				"id": "ch3_mech_awaken",
				"chapter": 3,
				"title": "บทที่ 3/6 · หุ่นเหล็กไหลตื่นขึ้น!",
				"short_title": "บท 3/6 · ปลุกหุ่น [R]",
				"giver_npc": "somchai",
				"turnin_npc": "somchai",
				"accept_dialog": "“ถึงเวลาที่เจ้าควรรู้ความจริงแล้ว... ใต้หุบเขามรกตนี้เคยเป็นฐานทัพ ‘หุ่นจักรกลรูนโบราณ’\nสะสมเกจรูนจากการสู้จนเต็มแล้วกด [R] อัญเชิญหุ่นเหล็กไหลออกมาได้!\nแถมถ้าอยากมีเพื่อนช่วยตี ลองคุยกับ เจ๊มิ้น ในแคมป์เพื่อชวน ‘คู่หูร่วมรบ’ (เจ๊มิ้น ฮีล / ลุงสมชาย แทงก์ / อ.คิน ดาบคู่) ออกลุยด้วยกันได้นะ!\nลองบุก ป่าไผ่เหนือ ปราบมอน 4 ตัว แล้วกดแปลงร่างหุ่น [R] ให้ลุงเห็นกับตาสักครั้ง!”",
				"progress_dialog": "“ลุยป่าไผ่ทางเหนือ ปราบมอนให้ครบ 4 ตัว และชาร์จเกจหุ่นรูนเต็มแล้วกด [R] แปลงร่างอย่างน้อย 1 ครั้ง! (ชวนคู่หูร่วมรบที่เจ๊มิ้นได้ตลอดนะ)”",
				"turnin_dialog": "“เหลือเชื่อ!! หุ่นเหล็กไหลตื่นขึ้นมาตอบรับเจ้าจริงๆ ด้วย!\nรับผลึกแกนรูนนี่ไว้เสริมพลัง อย่าลืมแวะชวนคู่หูร่วมรบกับเจ๊มิ้นก่อนออกทะเลนะ จากนี้ไปลองเดินไปหา ตาแม้น ที่ท่าเรือดูสิ แกกำลังเดือดร้อนเรื่องมอนบุกชายฝั่ง!”",
				"objectives": [
					{"key": "bamboo_kills", "label": "ปราบมอนโซนป่าไผ่เหนือ", "target": 4},
					{"key": "mech_used", "label": "แปลงร่างหุ่นเหล็กไหล [R]", "target": 1},
				],
				"target_pos": Vector2(-1.5, -15.2),
				"warp_pos": Vector2(-0.5, -10.8),
				"rewards": {"exp": 1450, "gold": 320, "mats": {"steam_crystal": 3}},
			}
		3:
			return {
				"id": "ch4_lagoon_tide",
				"chapter": 4,
				"title": "บทที่ 4/6 · คลื่นต้องสาปอ่าวมรกต",
				"short_title": "บท 4/6 · อ่าวมรกต",
				"giver_npc": "tamaen",
				"turnin_npc": "tamaen",
				"accept_dialog": "“โอ้ เจ้าหนุ่มหุ่นเหล็กไหลมาพอดีเลย! ตั้งแต่ประตูมิติป่าลึกเปิด ฝูงมอนคลั่งก็ยึดหาดหินอ่าวมรกตหมด\nลุงเอาเรือพายออกไปสำรวจเกาะข้างหน้าไม่ได้เลย แถมชิ้นส่วนโลหะเงินศักดิ์สิทธิ์ก็ตกกระจายเต็มหาด\nช่วยลงไปกวาดล้างมอน ลานหาดหินอ่าวมรกต 5 ตัว ให้ลุงทีเถอะ!”",
				"progress_dialog": "“ลานหาดหินอ่าวมรกตอยู่ทางทิศใต้ของแคมป์ ปราบมอนชายฝั่งครบ 5 ตัวแล้วกลับมาบอกตาแม้นนะ!”",
				"turnin_dialog": "“ขอบคุณมากเจ้าหนุ่ม! ชายฝั่งโล่งขึ้นเยอะเลย เดี๋ยวลุงซ่อมเรือเสร็จเมื่อไหร่จะพาแล่นข้ามเกาะใหม่แน่นอน!\nแต่ต้นตอคำสาปยังไม่หายไป... รีบไปคุยกับ ช่างเหล็กทมิฬ เถอะ เขาจับคลื่นพลังมืดจากซากวิหารป่าลึกได้แล้ว!”",
				"objectives": [
					{"key": "lagoon_kills", "label": "ปราบมอนหาดหินอ่าวมรกต", "target": 5},
				],
				"target_pos": Vector2(-11.8, 16.5),
				"warp_pos": Vector2(-5.8, 12.2), # Safe signpost entrance — outside all Lagoon mob aggro!
				"rewards": {"exp": 3600, "gold": 450, "mats": {"gold_scale": 3, "weapon_stone": 2}},
			}
		4:
			return {
				"id": "ch5_seal_rift",
				"chapter": 5,
				"title": "บทที่ 5/6 · ปิดรอยแยกป่าลึก",
				"short_title": "บท 5/6 · บอสป่าลึก",
				"giver_npc": "blacksmith",
				"turnin_npc": "blacksmith",
				"accept_dialog": "“คลื่นพลังมืดทั้งหมดพุ่งออกมาจาก ประตูมิติซากวิหารป่าลึก ฝั่งตะวันตกเฉียงเหนือ!\nถ้าปล่อยไว้ หุบเขามรกตจะถูกวิญญาณกลืนกินแน่ เตรียมตีบวกอาวุธกับยาฮีลให้พร้อม\nบุกไปล้างมอนหน้าซากวิหาร 4 ตัว แล้วอัญเชิญโค่นบอส มหาเนโครแมนเซอร์สุสานหลวง ซะ!”",
				"progress_dialog": "“ปราบมอนลานซากวิหารป่าลึก 4 ตัว แล้วแตะประตูมิติอัญเชิญปราบบอส มหาเนโครแมนเซอร์สุสานหลวง ให้จงได้!”",
				"turnin_dialog": "“สะใจจริงๆ! เจ้าระเบิดผนึกเนโครแมนเซอร์จนหมอกคำสาปจางลงแล้ว!\nแต่พลังเหล็กไหลสายหลักยังชี้ขึ้นไปบน ยอดผาโบราณ ทางตะวันออก... รีบข้ามสะพานน้ำตกขึ้นผาไปพบ อาจารย์คิน เถอะ!”",
				"objectives": [
					{"key": "jungle_kills", "label": "ปราบมอนซากวิหารป่าลึก", "target": 4},
					{"key": "rift_boss", "label": "ปราบบอสประตูมิติป่าลึก", "target": 1},
				],
				"target_pos": ChunkData.RIFT_PORTAL_POS,
				"warp_pos": Vector2(-7.6, -2.0), # Safe Dark Jungle signpost — outside Lv.8 spear spirit aggro!
				"rewards": {"exp": 7400, "gold": 700, "mats": {"moon_talisman": 4, "weapon_stone": 3}},
			}
		5:
			return {
				"id": "ch6_summit_heir",
				"chapter": 6,
				"title": "บทที่ 6/6 · ผู้สืบทอดแห่งยอดผาโบราณ",
				"short_title": "บท 6/6 · บอสปากถ้ำ",
				"giver_npc": "kinn",
				"turnin_npc": "kinn",
				"accept_dialog": "“ในที่สุดเจ้าก็ไต่ผาขึ้นมาถึงจนได้! ข้าคืออาจารย์คิน... และซุ้มหินตรงหน้าคือ ‘คลังแกนเหล็กไหล’ โบราณ\nแต่ จอมดาบวิญญาณไร้พ่าย ผนึกปากถ้ำไว้เพื่อทดสอบผู้ที่จะสืบทอดพลังหุ่นเหล็กไหลรุ่นใหม่\nจงปราบมอนที่เฝ้าลานยอดผาหน้าถ้ำตรงหน้านี้ 3 ตัว แล้วแตะปากถ้ำอัญเชิญโค่นจอมดาบวิญญาณ พิสูจน์ตัวเจ้าซะ!”",
				"progress_dialog": "“ปราบมอนบนลานยอดผาหน้าถ้ำโบราณตรงหน้านี้ให้ครบ 3 ตัว แล้วแตะปากถ้ำภูเขาโบราณอัญเชิญเอาชนะ จอมดาบวิญญาณไร้พ่าย!”",
				"turnin_dialog": "“ยอดเยี่ยมไร้ที่ติ!! บัดนี้เจ้าคือ ‘ผู้สืบทอดหุ่นเหล็กไหล’ แห่งหุบเขามรกตอย่างเต็มภาคภูมิ!\nรับคลังหินหลอมศัสตราและเกราะระดับตำนานนี่ไป จากนี้กลับไปรับ ‘ป้ายล่าค่าหัว’ กับ ลุงสมชาย เพื่อเตรียมพร้อมสู่เกาะถัดไปได้เลย!”",
				"objectives": [
					{"key": "summit_kills", "label": "ปราบมอนยอดผาหน้าถ้ำโบราณ", "target": 3},
					{"key": "cavern_boss", "label": "ปราบบอสปากถ้ำโบราณ", "target": 1},
				],
				"target_pos": ChunkData.CAVERN_PORTAL_POS,
				"warp_pos": Vector2(60.2, -16.8), # Safe Stair C top landing beside Master Kinn!
				"rewards": {"exp": 11000, "gold": 1200, "mats": {"weapon_stone": 5, "armor_stone": 5}},
			}
		_:
			return {}


static func get_bounty(idx: int) -> Dictionary:
	match idx % 3:
		0:
			return {
				"id": "bounty_bamboo",
				"title": "ล่าค่าหัว · กวาดล้างป่าไผ่เหนือ",
				"short_title": "ค่าหัว · ป่าไผ่",
				"giver_npc": "somchai",
				"turnin_npc": "somchai",
				"accept_dialog": "“ป้ายล่าค่าหัวรอบใหม่มาแล้ว! ฝูงกระทิงป่าเขี้ยวเหล็กกับต่อเกราะเหล็กใน ป่าไผ่เหนือ กำลังชุม\nไปจัดการให้ลุง 6 ตัว แล้วมารับทองกับหินหลอมศัสตราไปตีบวกต่อเลย!”",
				"progress_dialog": "“ปราบมอนในโซนป่าไผ่เหนือครบ 6 ตัวแล้วกลับมารับค่าหัวกับลุงสมชายนะ!”",
				"turnin_dialog": "“มือขึ้นจริงๆ เจ้าหนุ่ม! รับค่าหัวไปเลย พร้อมออกล่าป้ายรอบต่อไปเมื่อไหร่ก็คุยกับลุงได้ตลอด!”",
				"key": "bamboo_kills",
				"label": "ปราบมอนโซนป่าไผ่เหนือ",
				"target": 6,
				"target_pos": Vector2(-1.5, -15.2),
				"warp_pos": Vector2(-0.5, -10.8),
				"rewards": {"exp": 1400, "gold": 280, "mats": {"weapon_stone": 1, "emerald_wood": 2}},
			}
		1:
			return {
				"id": "bounty_cascade",
				"title": "ล่าค่าหัว · คุ้มกันหุบเขาน้ำตก",
				"short_title": "ค่าหัว · น้ำตก",
				"giver_npc": "somchai",
				"turnin_npc": "somchai",
				"accept_dialog": "“เส้นทางข้ามสะพาน หุบเขาลำธารน้ำตก ไปถึงผาชั้น 1 มีฝูงมอนดักซุ่มอยู่!\nไปช่วยเคลียร์ให้ 6 ตัว ลุงเตรียมหินหลอมเกราะเหล็กกับผลึกแกนรูนไว้ให้แล้ว!”",
				"progress_dialog": "“เคลียร์มอนโซนหุบเขาน้ำตกหรือลานผาชั้น 1 ให้ครบ 6 ตัวแล้วกลับมารับรางวัลนะ!”",
				"turnin_dialog": "“เส้นทางขึ้นเขาปลอดภัยขึ้นเยอะเลย! รับทองกับหินหลอมเกราะไปเสริมแกร่งเลยเจ้าหนุ่ม!”",
				"key": "cascade_kills",
				"label": "ปราบมอนหุบเขาน้ำตก/ผาชั้น 1",
				"target": 6,
				"target_pos": Vector2(44.5, -7.2),
				"warp_pos": Vector2(30.4, -7.8),
				"rewards": {"exp": 2200, "gold": 380, "mats": {"armor_stone": 1, "steam_crystal": 2}},
			}
		_:
			return {
				"id": "bounty_summit",
				"title": "ล่าค่าหัว · ล้างบางยอดผาโบราณ",
				"short_title": "ค่าหัว · ยอดผา",
				"giver_npc": "somchai",
				"turnin_npc": "somchai",
				"accept_dialog": "“งานเดือดระดับยอดฝีมือ! ฝูงวิญญาณกะโหลกเพลิงกับมนุษย์หมาป่าจันทราบน ยอดผาหน้าถ้ำโบราณ กำลังรวมตัว\nขึ้นไปปราบ 4 ตัว แล้วกลับมารับรางวัลหินตีบวกชุดใหญ่ได้เลย!”",
				"progress_dialog": "“ปราบมอนบนยอดผาหน้าถ้ำโบราณ ให้ครบ 4 ตัวแล้วกลับมารับค่าหัวชุดใหญ่กับลุงนะ!”",
				"turnin_dialog": "“สมศักดิ์ศรีผู้สืบทอดหุ่นเหล็กไหลจริงๆ! รับทองกับหินตีบวกไปเสริมแกร่งให้สุดเลย!”",
				"key": "summit_kills",
				"label": "ปราบมอนยอดผาหน้าถ้ำโบราณ",
				"target": 4,
				"target_pos": Vector2(67.5, -20.5),
				"warp_pos": Vector2(60.2, -16.8), # Safe Stair C top landing!
				"rewards": {"exp": 3200, "gold": 520, "mats": {"weapon_stone": 2, "armor_stone": 1}},
			}


static func format_rewards_text(rew: Dictionary) -> String:
	var parts: PackedStringArray = []
	var ex: int = int(rew.get("exp", 0))
	var gd: int = int(rew.get("gold", 0))
	if ex > 0:
		parts.append("+%d EXP" % ex)
	if gd > 0:
		parts.append("+%d G" % gd)
	var mats: Dictionary = rew.get("mats", {}) as Dictionary
	for mk in mats.keys():
		var qty: int = int(mats[mk])
		if qty <= 0:
			continue
		var mdef: Dictionary = EquipReg.MATS.get(str(mk), {}) as Dictionary
		var mnm: String = str(mdef.get("name_th", str(mk)))
		parts.append("%s x%d" % [mnm, qty])
	return " · ".join(parts)


static func classify_kill_zones(home_pos: Vector2) -> Array[String]:
	## Returns matching quest zone keys for a defeated monster's home spawn position (100% disjoint zones)!
	var keys: Array[String] = []
	# 1. East Sunlit Glade (Lv.1-5)
	if home_pos.x >= 7.0 and home_pos.x <= 24.0 and home_pos.y <= -6.0:
		keys.append("east_kills")
	# 2. North Bonsai Bamboo Glade (Lv.4-7)
	if home_pos.x >= -7.5 and home_pos.x <= 7.0 and home_pos.y <= -10.0:
		keys.append("bamboo_kills")
	# 3. SW Emerald Lagoon Cove (Lv.5-8)
	if home_pos.x <= -4.0 and home_pos.y >= 9.0:
		keys.append("lagoon_kills")
	# 4. Dark Jungle Temple Courtyard (Lv.8-12) — strictly < -7.5 so Spawn #20 jitter NEVER double-counts as Bamboo!
	if home_pos.x < -7.5 and home_pos.y >= -14.5 and home_pos.y <= -2.0:
		keys.append("jungle_kills")
	# 5. Cascade Valley & Tier 1 Mountain Plaza (Lv.9-15)
	if home_pos.x >= 24.0 and home_pos.y >= -14.5:
		keys.append("cascade_kills")
	# 6. Tier 2 Ancient Cavern Forecourt (Lv.16-20, 8m Summit)
	if home_pos.x >= 55.0 and home_pos.y <= -14.5:
		keys.append("summit_kills")
	return keys
