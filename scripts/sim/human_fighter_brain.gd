class_name HumanFighterBrain
extends RefCounted
## Unified "Real Human Player" Combat Brain for ALL GvG Fighters (Blue & Red),
## Party AI Teammates, 1v1 PvP Duel Bots, AND the Player's Original Hero when you swap to another unit!
## - 100% Equal Player Rules: real 2-Stage Hold-to-Charge (0.65s / 1.30s), real 4 Skill Deliveries,
##   real 3-Hit Combo + 3 Weapon Stacks, real Boots Dash (i-frame + Perfect Dodge), Chest Active,
##   Heal Potion, 3 Automatic Hat Passives, and Ghost-Hood Vanish target drop!

const CHARGE_MAX_SEC: float = 1.30


static func cancel_charge(u: Dictionary) -> void:
	u["ai_charge_slot"] = -1
	u["ai_charge_t"] = 0.0
	u["ai_charge_goal"] = 0.0
	u["charging_slow"] = false
	u["charge_ratio"] = 0.0


static func tick_fighter(sim, u: Dictionary, dt: float) -> void:
	if not bool(u.get("alive", false)):
		cancel_charge(u)
		return
	if float(u.get("stun_t", 0.0)) > 0.0:
		cancel_charge(u)
		return
	if float(u.get("slide_t", 0.0)) > 0.0:
		return

	var upos: Vector2 = u["pos"]
	var is_blue: bool = (sim.get_unit_side(u) == "blue")
	var cds: Array = u.get("skill_cds", [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0])
	var wid: String = str(u.get("weapon_id", "cutlass"))
	var hp_r: float = float(u["hp"]) / float(maxi(1, int(u["max_hp"])))

	# 0. Strafe direction timer (makes movement organic like a human player, never robotic straight lines!)
	u["ai_strafe_t"] = float(u.get("ai_strafe_t", 0.0)) - dt
	if float(u["ai_strafe_t"]) <= 0.0:
		u["ai_strafe_t"] = sim.rng.randf_range(1.4, 2.8)
		u["ai_strafe_dir"] = -float(u.get("ai_strafe_dir", 1.0))

	# 1. Check Incoming Enemy Red Telegraph Danger (Fast AABB Reject + Realistic Human Reflex ~0.22s delay!)
	var danger_away: Vector2 = Vector2.ZERO
	var urgent_danger: bool = false
	if not sim.telegraphs.is_empty():
		var u_pad_tg: float = float(u["radius"]) + 0.35
		for tg in sim.telegraphs:
			if float(tg["elapsed"]) < 0.22:
				continue
			var rem: float = float(tg["duration"]) - float(tg["elapsed"])
			if rem > 0.44:
				continue
			var tg_t: Vector2 = tg["target"]
			var tg_o: Vector2 = tg["origin"]
			var tg_bound: float = maxf(float(tg["radius"]), float(tg["range"])) + u_pad_tg + 0.5
			if absf(upos.x - tg_t.x) > tg_bound and absf(upos.x - tg_o.x) > tg_bound:
				continue
			if absf(upos.y - tg_t.y) > tg_bound and absf(upos.y - tg_o.y) > tg_bound:
				continue
			var oref: Dictionary = tg.get("owner_ref", {})
			if oref.is_empty() or not sim.are_enemies(u, oref):
				continue
			if sim._is_point_in_telegraph(upos, u_pad_tg, tg):
				var away: Vector2 = upos - tg_t
				if away.length_squared() < 0.04:
					var tdir: Vector2 = tg["dir"] as Vector2
					away = Vector2(-tdir.y, tdir.x) * float(u.get("ai_strafe_dir", 1.0))
				danger_away = away.normalized()
				urgent_danger = (rem <= 0.28)
				break

	# 2. ACTIVE 2-STAGE HOLD-TO-CHARGE STATE MACHINE!
	var ch_slot: int = int(u.get("ai_charge_slot", -1))
	if ch_slot >= 0:
		if not sim.combat_started:
			cancel_charge(u)
			return
		elif urgent_danger and cds.size() > 5 and float(cds[5]) <= 0.0 and danger_away.length_squared() > 0.01:
			# Zero-Cancel Dash-Cast Rule (100% identical to real human player!): Dash out + fire charged skill at landing!
			var cur_cr: float = clampf(float(u.get("ai_charge_t", 0.0)) / CHARGE_MAX_SEC, 0.0, 1.0)
			var cur_aim: Vector2 = u.get("ai_charge_aim", upos + Vector2.RIGHT.rotated(float(u["facing"])) * 3.0) as Vector2
			var aim_dv: Vector2 = cur_aim - upos
			var aim_d: Vector2 = aim_dv.normalized() if aim_dv.length_squared() > 0.01 else Vector2.RIGHT.rotated(float(u["facing"]))
			if sim.trigger_dash_cast_skill(u, ch_slot, upos + danger_away * 3.5, aim_d, clampf(aim_dv.length(), 2.0, 6.0), cur_cr):
				cancel_charge(u)
				return
		else:
			var ch_spd: float = sim.get_unit_charge_speed_mult(u)
			var next_t: float = minf(CHARGE_MAX_SEC, float(u.get("ai_charge_t", 0.0)) + dt * ch_spd)
			u["ai_charge_t"] = next_t
			var cr: float = clampf(next_t / CHARGE_MAX_SEC, 0.0, 1.0)
			u["charge_ratio"] = cr
			u["charging_slow"] = true

			# Live re-aim toward best enemy while charging (just like a human holding Q/E and moving!)
			var live_tgt: Dictionary = _pick_best_enemy(sim, u, 11.5)
			var aim_p: Vector2 = u.get("ai_charge_aim", upos + Vector2.RIGHT.rotated(float(u["facing"])) * 3.0) as Vector2
			if not live_tgt.is_empty():
				aim_p = live_tgt["pos"] as Vector2
				u["ai_charge_aim"] = aim_p
				var dv_c: Vector2 = aim_p - upos
				if dv_c.length_squared() > 0.02:
					u["facing"] = dv_c.angle()

				# Reposition slowly (62% speed) while charging so melee stays in range & ranged kites slightly!
				var dist_c: float = dv_c.length()
				var move_c: Vector2 = Vector2.ZERO
				if sim.is_unit_eff_ranged(u):
					if dist_c < 3.4:
						move_c = -dv_c.normalized()
					else:
						move_c = Vector2(-dv_c.y, dv_c.x).normalized() * float(u.get("ai_strafe_dir", 1.0)) * 0.65
				else:
					if dist_c > 2.2:
						move_c = dv_c.normalized()
				if move_c.length_squared() > 0.01:
					var spd_c: float = sim.get_unit_eff_move_spd(u)
					sim._move_with_collision(u, move_c.normalized() * spd_c * dt)
					u["walk_phase"] = float(u["walk_phase"]) + dt * 5.2
					u["is_moving"] = true

			var goal_t: float = minf(float(u.get("ai_charge_goal", 0.70)), CHARGE_MAX_SEC)
			if next_t >= goal_t - 0.01 or live_tgt.is_empty():
				cancel_charge(u)
				sim.execute_fighter_skill(u, ch_slot, aim_p, cr)
			return

	# 3. EXECUTE TELEGRAPH DODGE (Boots Dash with i-frame & Perfect Dodge OR Fast Sidestep!)
	if danger_away.length_squared() > 0.01:
		if urgent_danger and cds.size() > 5 and float(cds[5]) <= 0.0:
			sim.execute_fighter_skill(u, 5, upos + danger_away * 3.6, 0.0)
			return
		var spd_dg: float = sim.get_unit_eff_move_spd(u) * 1.05
		sim._move_with_collision(u, danger_away * spd_dg * dt)
		u["facing"] = danger_away.angle()
		u["walk_phase"] = float(u["walk_phase"]) + dt * 8.0
		u["is_moving"] = true
		return

	# 4. HUMAN SURVIVAL: HEAL POTION (Slot 6) when HP < 46%
	if sim.combat_started and hp_r < 0.46 and cds.size() > 6 and float(cds[6]) <= 0.0:
		sim.execute_fighter_skill(u, 6, upos, 0.0)

	# 5. HUMAN LOW-HP TACTICAL DISENGAGE (<20% HP when Potion is on CD -> retreat toward Home Base in GvG or away from enemy in 1v1!)
	if sim.combat_started and hp_r < 0.20 and (cds.size() <= 6 or float(cds[6]) > 0.0):
		var near_chaser: Dictionary = _pick_best_enemy(sim, u, 4.5)
		var dv_safe: Vector2 = Vector2.ZERO
		if sim.gvg_sim.active:
			var safe_pt: Vector2 = sim.gvg_sim.BLUE_BASE if is_blue else sim.gvg_sim.RED_BASE
			dv_safe = safe_pt - upos
		elif not near_chaser.is_empty():
			# Symmetric 1v1 / Team Deathmatch retreat away from closest chaser (ZERO Blue vs Red asymmetry!)
			dv_safe = (upos - (near_chaser["pos"] as Vector2)).normalized() * 4.0
		if dv_safe.length() > 2.4:
			if sim.telemetry != null and sim.rng.randf() < 0.04:
				sim.telemetry.record_ai_disengage()
			if not near_chaser.is_empty() and cds.size() > 5 and float(cds[5]) <= 0.0:
				sim.execute_fighter_skill(u, 5, upos + dv_safe.normalized() * 3.6, 0.0)
				return
			var spd_ret: float = sim.get_unit_eff_move_spd(u)
			sim._move_with_collision(u, dv_safe.normalized() * spd_ret * dt)
			u["facing"] = dv_safe.angle()
			u["walk_phase"] = float(u["walk_phase"]) + dt * 7.4
			u["is_moving"] = true
			return

	# 6. TARGET SELECTION & GvG / PARTY OBJECTIVE MARCHING (Human ~6.7 Hz target-switch cadence!)
	var open_world: bool = sim.road_sim.active or sim.island_mode
	var search_r: float = 9.8 if sim.gvg_sim.active else (11.5 if open_world else 999.0)
	var tgt: Dictionary = {}
	if sim.combat_started:
		var t_cd: float = float(u.get("ai_target_t", 0.0)) - dt
		var cached_uid: int = int(u.get("ai_target_uid", -1))
		if t_cd > 0.0 and cached_uid >= 0:
			var ct: Dictionary = sim.get_unit_by_uid(cached_uid)
			if not ct.is_empty() and bool(ct.get("alive", false)) and float(ct.get("buff_vanish_t", 0.0)) <= 0.0:
				if (ct["pos"] as Vector2).distance_squared_to(upos) <= (search_r + 1.5) * (search_r + 1.5):
					tgt = ct
					u["ai_target_t"] = t_cd
		if tgt.is_empty():
			tgt = _pick_best_enemy(sim, u, search_r)
			u["ai_target_uid"] = int(tgt.get("uid", -1)) if not tgt.is_empty() else -1
			u["ai_target_t"] = 0.15 + float(int(u.get("uid", 0)) % 3) * 0.025
	var best_d: float = upos.distance_to(tgt["pos"] as Vector2) if not tgt.is_empty() else 999.0

	if sim.gvg_sim.active and sim.combat_started:
		var obj_p: Vector2 = sim.gvg_sim.pick_objective_for_fighter(u, is_blue)
		var engage_r: float = maxf(5.0, sim.get_unit_eff_atk_range(u) * 0.96) if sim.is_unit_eff_ranged(u) else 5.0
		if tgt.is_empty() or (upos.distance_to(obj_p) > 4.4 and best_d > engage_r):
			var dob: Vector2 = obj_p - upos
			if dob.length() > 1.2:
				var spd_ob: float = sim.get_unit_eff_move_spd(u)
				sim._move_with_collision(u, dob.normalized() * spd_ob * dt)
				u["facing"] = dob.angle()
				u["walk_phase"] = float(u["walk_phase"]) + dt * 7.2
				u["is_moving"] = true
				return

	if tgt.is_empty():
		if not sim.gvg_sim.active and is_blue and sim.party_stance == "follow" and int(u.get("uid", 0)) != 0 and bool(sim.hero["alive"]):
			var idx: int = maxi(0, sim.party_allies.find(u))
			var form_p: Vector2 = (sim.hero["pos"] as Vector2) + Vector2(-1.8 - float(idx % 2), -1.6 + float(idx) * 1.2)
			var df: Vector2 = form_p - upos
			if df.length() > 0.8:
				sim._move_with_collision(u, df.normalized() * sim.get_unit_eff_move_spd(u) * dt)
				u["facing"] = df.angle()
				u["walk_phase"] = float(u["walk_phase"]) + dt * 6.8
				u["is_moving"] = true
		return

	var tpos: Vector2 = tgt["pos"]
	var dv: Vector2 = tpos - upos
	var d: float = dv.length()
	if float(u.get("swing_lock_t", 0.0)) <= 0.0 and d > 0.02:
		u["facing"] = dv.angle()

	# 7. CHEST ARMOR ACTIVE SKILL (Slot 4: Lifesteal / Fortress DR / Frenzy / Herbal Heal Zone / Bastion Taunt)
	if cds.size() > 4 and float(cds[4]) <= 0.0 and d <= 6.2:
		var chest_id: String = str(u.get("chest_id", "pirate_coat"))
		var pop_chest: bool = false
		if chest_id == "brass_plate" or chest_id == "bastion_cuirass":
			pop_chest = (hp_r < 0.74 and d <= 4.4)
		elif chest_id == "herbal_coat":
			pop_chest = (hp_r < 0.72)
			if not pop_chest:
				for al_c in sim.get_ally_targets_in_radius(u, upos, 4.4):
					if (al_c["pos"] as Vector2).distance_squared_to(upos) <= 4.2 * 4.2 and float(al_c["hp"]) < float(al_c["max_hp"]) * 0.72:
						pop_chest = true; break
		elif chest_id == "pirate_coat":
			pop_chest = (hp_r < 0.80 and d <= 3.8)
		else: # talisman_robe (Frenzy)
			pop_chest = (hp_r > 0.35 and d <= 6.2)
		if pop_chest:
			sim.execute_fighter_skill(u, 4, tpos, 0.0)

	# 7B. HEALER BOOTS PROACTIVE TEAM HEAL (`medic_stride_boots` -> real human heals wounded allies on flag!)
	if cds.size() > 5 and float(cds[5]) <= 0.0 and str(u.get("boots_id", "")) == "medic_stride_boots":
		var need_m_heal: bool = (hp_r < 0.62)
		if not need_m_heal:
			for al_mb in sim.get_ally_targets_in_radius(u, upos, 4.3):
				if (al_mb["pos"] as Vector2).distance_squared_to(upos) <= 4.1 * 4.1 and float(al_mb["hp"]) < float(al_mb["max_hp"]) * 0.62:
					need_m_heal = true; break
		if need_m_heal:
			sim.execute_fighter_skill(u, 5, upos, 0.0)

	# 7C. RUNE-MECH TRANSFORMATION [R] (AI triggers 3D Mech form when gauge reaches 100% in active combat!)
	if float(u.get("mech_gauge", 0.0)) >= 100.0 and float(u.get("mech_active_t", 0.0)) <= 0.0 and d <= 7.5:
		if sim.trigger_fighter_mech_transform(u):
			return

	# 8. WEAPON / MECH SKILLS [Q] & [E] WITH REAL 2-STAGE HOLD-TO-CHARGE DECISIONS!
	var w_skills: Array = sim.get_active_skills_for_unit(u)
	var tgt_casting: bool = bool(tgt.get("prev_charging_slow", false)) or float(tgt.get("casting_t", 0.0)) > 0.0
	var tgt_hp_r: float = float(tgt["hp"]) / float(maxi(1, int(tgt["max_hp"])))

	var order: Array = [1, 0] if tgt_hp_r < 0.58 else [0, 1]
	for si in order:
		if si >= w_skills.size() or si >= cds.size():
			continue
		if float(cds[si]) > 0.0:
			continue
		var sk: Dictionary = w_skills[si]
		var base_rng: float = float(sk["range"])
		if d > base_rng * 1.12:
			continue
		var sid: String = str(sk["id"])
		var want_interrupt: bool = bool(sk.get("interrupts", false)) and tgt_casting
		var goal_s: float = _decide_charge_duration(sim, wid, sid, d, base_rng, want_interrupt, hp_r)
		if goal_s <= 0.05:
			sim.execute_fighter_skill(u, si, tpos, 0.0)
			return
		# Begin REAL Hold-to-Charge! (Visible 3D charging stance + slowed walk + golden glint at 100%!)
		u["ai_charge_slot"] = si
		u["ai_charge_t"] = 0.0
		u["ai_charge_goal"] = goal_s
		u["ai_charge_aim"] = tpos
		u["charging_slow"] = true
		u["charge_ratio"] = 0.0
		return

	# 9. NORMAL ATTACK 3-HIT COMBO + HUMAN MOVEMENT (Kite / Strafe / Dash Gap-Close!)
	var atk_r: float = sim.get_unit_eff_atk_range(u)
	var is_ranged_now: bool = sim.is_unit_eff_ranged(u)
	if d <= atk_r + float(tgt["radius"]) * 0.45:
		sim.execute_fighter_normal_attack(u, tpos)
		if is_ranged_now and float(u.get("stand_left", 0.0)) <= 0.0:
			if d < 2.2 and cds.size() > 5 and float(cds[5]) <= 0.0:
				# Human sniper/mage peel: Dash away when diver gets on top of you!
				sim.execute_fighter_skill(u, 5, upos - dv.normalized() * 3.5, 0.0)
				return
			elif d < 4.2:
				var s_dir: float = float(u.get("ai_strafe_dir", 1.0))
				# Real-Human Ranged Kiting: maintain safe 4.2-6.2 tile firing distance behind frontline tanks!
				var back_w: float = 0.65 if sim.gvg_sim.active else 1.0
				var strafe_w: float = 0.76 if sim.gvg_sim.active else 0.50
				var kite_v: Vector2 = (-dv.normalized() * back_w + Vector2(-dv.y, dv.x).normalized() * (strafe_w * s_dir)).normalized()
				sim._move_with_collision(u, kite_v * sim.get_unit_eff_move_spd(u) * 0.90 * dt)
				u["walk_phase"] = float(u["walk_phase"]) + dt * 7.0
				u["is_moving"] = true
	elif float(u.get("stand_left", 0.0)) <= 0.0:
		# Melee Dash Gap-Closer to finish wounded fleeing enemies!
		if (not is_ranged_now) and d >= 3.2 and d <= 5.8 and tgt_hp_r < 0.48 and cds.size() > 5 and float(cds[5]) <= 0.0:
			sim.execute_fighter_skill(u, 5, tpos, 0.0)
			return
		var weave: Vector2 = Vector2(-dv.y, dv.x).normalized() * float(u.get("ai_strafe_dir", 1.0)) * (0.22 if d > 3.0 else 0.0)
		var chase_v: Vector2 = (dv.normalized() + weave).normalized()
		sim._move_with_collision(u, chase_v * sim.get_unit_eff_move_spd(u) * dt)
		u["walk_phase"] = float(u["walk_phase"]) + dt * 7.6
		u["is_moving"] = true


static func _decide_charge_duration(sim, wid: String, sid: String, d: float, base_rng: float, want_interrupt: bool, hp_r: float) -> float:
	## Realistic human charge decisions:
	## - Emergency interrupt or low HP or close brawl -> Instant Tap (0.0s)
	## - Ranged/Hook/Storm/Earthquake setup -> Mix of Stage 1 (0.72s) & Stage 2 Full (1.32s)!
	if want_interrupt or hp_r < 0.36:
		return 0.0
	if sid in ["cutlass_q", "clanker_slash_q"] and d <= 2.8:
		return 0.0 if sim.rng.randf() < 0.65 else 0.72
	if sid in ["rifle_w", "plasma_fan_q"] and d <= 3.0:
		return 0.0 # Instant shotgun peel when melee dives!
	if d > base_rng * 0.94:
		# Need extra range from charging!
		return 1.28 if d > base_rng * 1.04 else 0.70
	var roll: float = sim.rng.randf()
	if sid in ["rifle_e", "plasma_cannon_e", "staff_e", "orb_emp_e", "harpoon_w", "ranger_pull_q", "hammer_e", "mech_quake_e"]:
		if roll < 0.35:
			return 1.28 # Full Stage 2 Charge (+25% PvP / +35% PvE dmg + golden weapon glint!)
		elif roll < 0.75:
			return 0.70 # Crisp Stage 1 Charge (+15% dmg / +10% range!)
		return 0.0
	if roll < 0.22:
		return 1.28
	elif roll < 0.58:
		return 0.70
	return 0.0


static func _pick_best_enemy(sim, u: Dictionary, max_r: float) -> Dictionary:
	var upos: Vector2 = u["pos"]
	var wid: String = str(u.get("weapon_id", "cutlass"))
	var enemies: Array[Dictionary] = sim.get_enemy_targets_in_radius(u, upos, max_r) if max_r < 60.0 else sim.get_enemy_targets(u)
	var best: Dictionary = {}
	var best_sc: float = max_r
	for en in enemies:
		if not bool(en.get("alive", false)):
			continue
		# Real Ghost-Hood Vanish invisibility drops AI targeting just like a real player!
		if float(en.get("buff_vanish_t", 0.0)) > 0.0:
			continue
		if sim.road_sim.active and sim._is_in_road_safe_campfire(en["pos"] as Vector2):
			continue
		var dm: float = upos.distance_to(en["pos"] as Vector2)
		if dm > max_r:
			continue
		if (sim.road_sim.active or sim.island_mode) and sim.get_unit_side(u) == "blue" and bool(sim.hero["alive"]):
			if (en["pos"] as Vector2).distance_to(sim.hero["pos"] as Vector2) > 12.5:
				continue
		var sc: float = dm
		var e_hp_r: float = float(en["hp"]) / float(maxi(1, int(en["max_hp"])))
		if wid in ["cutlass", "harpoon"] and e_hp_r < 0.50:
			sc -= 3.2 # Assassin/Lancer finishes low-HP targets!
		elif wid == "brass_hammer" and (bool(en.get("prev_charging_slow", false)) or float(en.get("casting_t", 0.0)) > 0.0):
			sc -= 4.0 # Vanguard Tank interrupts enemy casters/chargers!
		elif wid in ["steam_rifle", "tide_staff"] and dm < 3.0:
			sc -= 2.2 # Backline peels closest diver!
		if sc < best_sc:
			best_sc = sc
			best = en
	return best
