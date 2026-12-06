class_name BotController
extends RefCounted

var skill: String = "average" # novice | average | optimal
var build_policy: String = "synergy" # synergy | random | dps | tank | economy | mono:<weapon_id>
var rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _think_timer: float = 0.0
var _cached_move: Vector2 = Vector2.ZERO
var _mono_weapon: String = ""


func configure(p_skill: String, p_build: String, seed_val: int) -> void:
	skill = p_skill
	build_policy = p_build
	_mono_weapon = ""
	if build_policy.begins_with("mono:"):
		_mono_weapon = build_policy.substr(5)
	rng.seed = seed_val + 4055616892
	_think_timer = 0.0
	_cached_move = Vector2.ZERO


# =========================================================================
# COMBAT MOVEMENT (Potential-Field Dodging + Objectives)
# =========================================================================
func compute_move(game: MainGame, dt: float) -> Vector2:
	var think_interval: float = 0.09
	var lookahead: float = 0.80
	var bullet_w: float = 7.0
	var telegraph_w: float = 8.0
	var enemy_w: float = 5.5
	var heal_w: float = 2.6
	var spore_w: float = 1.0
	var jitter: float = 0.14
	var bullet_skip_chance: float = 0.0

	if skill == "novice":
		think_interval = 0.24
		lookahead = 0.42
		bullet_w = 2.6
		telegraph_w = 2.8
		enemy_w = 2.8
		heal_w = 1.4
		spore_w = 0.8
		jitter = 0.48
		bullet_skip_chance = 0.45
	elif skill == "optimal":
		think_interval = 0.04
		lookahead = 1.20
		bullet_w = 12.0
		telegraph_w = 14.0
		enemy_w = 8.5
		heal_w = 3.6
		spore_w = 1.3
		jitter = 0.0
		bullet_skip_chance = 0.0

	_think_timer -= dt
	if _think_timer > 0.0:
		return _cached_move
	_think_timer = think_interval

	var player: CombatState.PlayerState = game.player
	var wx: float = float(game.arena.wall_x)
	var force: Vector2 = Vector2.ZERO
	var threat_level: float = 0.0

	# 1. Enemy bullet ray sidestepping (true perpendicular dodge out of trajectory!)
	var margin: float = 0.72 if skill == "optimal" else (0.52 if skill == "average" else 0.28)
	for eb: CombatState.EnemyBulletEntity in game.enemy_bullets:
		if bullet_skip_chance > 0.0 and rng.randf() < bullet_skip_chance:
			continue
		var rx: float = player.x - eb.x
		var rz: float = player.z - eb.z
		var v2: float = eb.vx * eb.vx + eb.vz * eb.vz
		if v2 < 0.01:
			continue
		var t_cpa: float = (rx * eb.vx + rz * eb.vz) / v2
		if t_cpa < -0.05 or t_cpa > lookahead:
			continue
		var t_clamped: float = maxf(0.0, t_cpa)
		var cx: float = eb.x + eb.vx * t_clamped
		var cz: float = eb.z + eb.vz * t_clamped
		var dx: float = player.x - cx
		var dz: float = player.z - cz
		var dist: float = sqrt(dx * dx + dz * dz)
		var danger_r: float = eb.radius + player.radius + margin
		if dist < danger_r:
			var urgency: float = (1.0 - t_clamped / (lookahead + 0.1)) * (1.0 - dist / danger_r)
			urgency = clampf(urgency, 0.20, 1.0)
			var vlen: float = sqrt(v2)
			var px: float = -eb.vz / vlen
			var pz: float = eb.vx / vlen
			# Choose perpendicular side: current offset side unless it pushes into a wall
			var signed_perp: float = rx * px + rz * pz
			var side: float = 1.0 if signed_perp >= 0.0 else -1.0
			if absf(signed_perp) < 0.22:
				# Dead-center on trajectory: dodge toward center of corridor (more room!)
				side = 1.0 if ((0.0 - player.x) * px >= 0.0) else -1.0
			else:
				# If dodging toward a tight wall, flip if still enough time
				var test_x: float = player.x + px * side * 1.1
				if absf(test_x) > wx - 0.75 and t_clamped > 0.28:
					side = -side
			var dir: Vector2 = Vector2(px * side, pz * side)
			force += dir * (bullet_w * (0.65 + urgency * 1.6))
			threat_level += urgency * 2.2

	# 2. Charger & Boss telegraph / charge corridor evasion + enemy repulsion
	var nearest_enemy_x: float = 0.0
	var nearest_enemy_d: float = INF
	var pinata_x: float = NAN
	var breach_threat_x: float = NAN
	var breach_max_z: float = 1.5

	for e: CombatState.EnemyEntity in game.enemies:
		if e.hp <= 0.0:
			continue
		if e.is_pinata:
			pinata_x = e.x
			continue

		# Telegraph / Charge ray avoidance
		if e.ai_state == "telegraph" or e.ai_state == "charge":
			var clen: float = maxf(0.01, sqrt(e.charge_dx * e.charge_dx + e.charge_dz * e.charge_dz))
			var cdx: float = e.charge_dx / clen
			var cdz: float = e.charge_dz / clen
			var rel_x: float = player.x - e.x
			var rel_z: float = player.z - e.z
			var proj: float = rel_x * cdx + rel_z * cdz
			if proj > -1.5:
				var perp: float = rel_x * (-cdz) + rel_z * cdx
				var lane_hw: float = (2.15 if e.is_boss else 1.25) + player.radius
				if absf(perp) < lane_hw:
					var side: float = 1.0 if perp >= 0.0 else -1.0
					if absf(perp) < 0.25:
						side = -1.0 if player.x > 0.0 else 1.0
					var urg: float = 1.0 - absf(perp) / lane_hw
					force += Vector2(-cdz * side, cdx * side) * (telegraph_w * (0.7 + urg))
					threat_level += 2.2

		# Direct proximity repulsion
		var ex: float = player.x - e.x
		var ez: float = player.z - e.z
		var ed: float = sqrt(ex * ex + ez * ez)
		var safe_d: float = e.radius + player.radius + (3.6 if e.is_boss else 2.4)
		if ed < safe_d and ed > 0.01:
			var push: float = ((safe_d - ed) / safe_d)
			var mult: float = 1.7 if e.is_boss else (1.35 if e.id == "charger" else 1.0)
			force += Vector2(ex / ed, ez / ed) * (enemy_w * mult * (0.4 + push * push * 2.0))
			threat_level += push * 1.5

		if e.z >= WeaponSystem.VISIBLE_ENGAGE_Z and ed < nearest_enemy_d:
			nearest_enemy_d = ed
			nearest_enemy_x = e.x
		if not e.is_boss and e.z > breach_max_z:
			breach_max_z = e.z
			breach_threat_x = e.x

	# 3. Soft wall & Z-band centering (avoid getting cornered!)
	var wall_pad: float = 1.35
	if player.x < -wx + wall_pad:
		force.x += ((-wx + wall_pad) - player.x) * 3.8
	elif player.x > wx - wall_pad:
		force.x -= (player.x - (wx - wall_pad)) * 3.8

	var pref_z: float = 6.1 if (game.room != null and game.room.is_boss) else 5.2
	force.y += clampf(pref_z - player.z, -2.5, 2.5) * 0.95
	if player.z < CorridorArena.PLAYER_MIN_Z + 1.2:
		force.y += 2.8
	elif player.z > CorridorArena.PLAYER_MAX_Z - 0.65:
		force.y -= 3.2

	# 4. Opportunistic objectives when threat is manageable
	if threat_level < 1.2:
		var need_heal: bool = player.hp < player.max_hp * 0.82 or player.overheal_spores > 0
		var best_heal: CombatState.PickupEntity = null
		var best_heal_d: float = 9.0
		var best_spore: CombatState.PickupEntity = null
		var best_spore_d: float = 6.5

		for pk: CombatState.PickupEntity in game.pickups:
			var pd: float = Vector2(pk.x - player.x, pk.z - player.z).length()
			if pk.type == "heal" and need_heal and pd < best_heal_d:
				best_heal_d = pd
				best_heal = pk
			elif pk.type == "spore" and pk.z > 0.5 and pk.z < 9.5 and pd < best_spore_d:
				best_spore_d = pd
				best_spore = pk

		if best_heal != null and best_heal_d > 0.2:
			force += Vector2(best_heal.x - player.x, best_heal.z - player.z).normalized() * heal_w
		elif best_spore != null and best_spore_d > 0.35:
			force += Vector2(best_spore.x - player.x, best_spore.z - player.z).normalized() * spore_w
		elif not is_nan(pinata_x):
			force.x += clampf(pinata_x - player.x, -1.0, 1.0) * 1.4
		elif not is_nan(breach_threat_x):
			force.x += clampf(breach_threat_x - player.x, -1.0, 1.0) * 1.1
		elif nearest_enemy_d < INF:
			# Gentle centering / alignment
			force.x += clampf((nearest_enemy_x * 0.5) - player.x, -1.0, 1.0) * 0.55

	if jitter > 0.0:
		force.x += rng.randf_range(-jitter, jitter)
		force.y += rng.randf_range(-jitter, jitter)

	if force.length_squared() < 0.04:
		_cached_move = Vector2.ZERO
	else:
		_cached_move = force.normalized()
	return _cached_move


# =========================================================================
# POST-WAVE LEVEL-UP & SHOP DECISIONS
# =========================================================================
func handle_post_wave(game: MainGame) -> void:
	var guard: int = 0
	while game.game_state == "level_up" and guard < 30:
		guard += 1
		_pick_level_up(game)

	if game.game_state == "shop":
		_run_shop(game)


func _pick_level_up(game: MainGame) -> void:
	var opts: Array[Dictionary] = game.current_level_up_options
	if opts.is_empty():
		game._on_level_up_chosen(0)
		return

	if build_policy == "random":
		game._on_level_up_chosen(rng.randi_range(0, opts.size() - 1))
		return

	var best_idx: int = 0
	var best_score: float = -9999.0
	for i: int in range(opts.size()):
		var sc: float = _score_level_up_option(game, opts[i])
		if sc > best_score:
			best_score = sc
			best_idx = i

	# Optional 1 reroll if all options look weak and we have comfortable spores
	if best_score < 2.2 and game.room.index >= 3 and game.player.spores >= game.level_up_reroll_cost * 4:
		game._on_level_up_reroll()
		opts = game.current_level_up_options
		best_idx = 0
		best_score = -9999.0
		for i: int in range(opts.size()):
			var sc: float = _score_level_up_option(game, opts[i])
			if sc > best_score:
				best_score = sc
				best_idx = i

	game._on_level_up_chosen(best_idx)


func _score_level_up_option(game: MainGame, opt: Dictionary) -> float:
	var stat: String = String(opt.get("stat", ""))
	var tier: int = int(opt.get("tier", 1))
	var wave: int = game.room.index
	var player: CombatState.PlayerState = game.player
	var low_surv: bool = player.max_hp < 85.0 or game.stats.current_wave_min_hp_pct < 0.45

	var w: float = 1.0
	match stat:
		"damage":
			w = 2.4 if build_policy == "dps" else (1.5 if build_policy == "tank" else 2.0)
		"attack_speed":
			w = 2.4 if build_policy == "dps" else (1.6 if build_policy == "tank" else 2.1)
		"crit":
			w = 2.0 if build_policy == "dps" else 1.5
		"max_hp":
			w = 2.6 if (build_policy == "tank" or low_surv) else 1.35
		"armor":
			w = 2.5 if (build_policy == "tank" or (low_surv and wave >= 4)) else 1.45
		"regen":
			w = 2.2 if (build_policy == "tank" or low_surv) else 1.25
		"move_speed":
			w = 1.5 if player.speed_mult < 1.05 else 0.9
		"harvest":
			w = (2.6 if build_policy == "economy" else 1.8) if wave <= 4 else (0.9 if wave <= 6 else 0.3)
		"luck":
			w = (2.2 if build_policy == "economy" else 1.35) if wave <= 5 else 0.4

	return float(tier) * 1.15 + w


func _run_shop(game: MainGame) -> void:
	var player: CombatState.PlayerState = game.player
	var wave: int = game.room.index
	var cdef: CharacterDef = GameData.get_character_def(player.character_id)

	if build_policy == "random":
		_run_random_shop(game)
		return

	# Mono-weapon mode: once we own the target weapon, sell non-matching weapons to open slots
	if _mono_weapon != "":
		var has_target: bool = false
		for w: CombatState.WeaponSlot in player.weapons:
			if w.id == _mono_weapon:
				has_target = true
				break
		if has_target:
			for si: int in range(player.weapons.size() - 1, -1, -1):
				if player.weapons.size() > 1 and player.weapons[si].id != _mono_weapon:
					game._on_shop_sell_weapon(si)

	var max_rerolls: int = 4 if _mono_weapon != "" else (3 if build_policy == "economy" else 2)
	var actions: int = 0

	while game.game_state == "shop" and actions < 28:
		actions += 1

		# 1. Evaluate best affordable offer in current shop
		var best_offer_idx: int = -1
		var best_offer_score: float = 0.35
		for i: int in range(game.current_shop_offers.size()):
			var o: Dictionary = game.current_shop_offers[i]
			if bool(o.get("sold", false)) or not bool(o.get("can_buy", false)):
				continue
			var sc: float = _score_shop_offer(game, cdef, o)
			if sc > best_offer_score:
				best_offer_score = sc
				best_offer_idx = i

		# 2. Check if freeing a slot via merge lets us buy a great weapon offer we couldn't fit
		if best_offer_idx < 0 and player.weapons.size() >= player.max_weapons:
			var want_weapon_idx: int = -1
			var want_weapon_score: float = 2.0
			for i: int in range(game.current_shop_offers.size()):
				var o: Dictionary = game.current_shop_offers[i]
				if bool(o.get("sold", false)) or String(o.get("kind", "")) != "weapon":
					continue
				if player.spores < int(o.get("price", 9999)):
					continue
				var sc: float = _score_shop_offer(game, cdef, o)
				if sc > want_weapon_score:
					want_weapon_score = sc
					want_weapon_idx = i
			if want_weapon_idx >= 0:
				var merge_slot: int = _find_lowest_mergeable_slot(game)
				if merge_slot >= 0:
					game._on_shop_merge_weapon(merge_slot)
					continue

		# 3. Check direct weapon upgrade vs shop offer
		var best_upg_slot: int = -1
		var best_upg_score: float = 0.0
		if player.weapons.size() >= player.max_weapons or (_mono_weapon != "" and wave >= 4):
			for si: int in range(player.weapons.size()):
				var slot: CombatState.WeaponSlot = player.weapons[si]
				if slot.level >= 4:
					continue
				if _mono_weapon != "" and slot.id != _mono_weapon:
					continue
				var wdef: WeaponDef = GameData.get_weapon_def(slot.id)
				if wdef == null:
					continue
				var cost: int = GameData.get_weapon_direct_upgrade_price(wdef, slot.level, wave)
				if player.spores >= cost:
					var val: float = (4.2 if slot.level == 1 else (3.6 if slot.level == 2 else 3.2)) * (35.0 / maxf(18.0, float(cost)))
					if val > best_upg_score:
						best_upg_score = val
						best_upg_slot = si

		# Execute best action
		if best_offer_idx >= 0 and best_offer_score >= best_upg_score:
			game._on_shop_buy(best_offer_idx)
			# If mono-weapon and we just bought our first target weapon, sell the starter non-target
			if _mono_weapon != "" and player.weapons.size() >= 2:
				for si: int in range(player.weapons.size() - 1, -1, -1):
					if player.weapons.size() > 1 and player.weapons[si].id != _mono_weapon:
						game._on_shop_sell_weapon(si)
			continue

		if best_upg_slot >= 0 and best_upg_score > 1.0:
			game._on_shop_upgrade_weapon(best_upg_slot)
			continue

		# 4. Consider rerolling if we still have meaningful spores
		var r_cost: int = game.shop_system.get_reroll_cost(player, wave, game.shop_rerolls_used)
		var min_after_reroll: int = 16 if wave <= 3 else (28 if wave <= 6 else 40)
		if game.shop_rerolls_used < max_rerolls and player.spores >= r_cost + min_after_reroll:
			game._on_shop_reroll()
			continue

		# 5. Before leaving shop, lock the best unaffordable offer if it's great
		var best_lock_idx: int = -1
		var best_lock_score: float = 3.2
		for i: int in range(game.current_shop_offers.size()):
			var o: Dictionary = game.current_shop_offers[i]
			if bool(o.get("sold", false)) or bool(o.get("locked", false)):
				continue
			if player.spores >= int(o.get("price", 0)):
				continue
			var sc: float = _score_shop_offer(game, cdef, o)
			if sc > best_lock_score:
				best_lock_score = sc
				best_lock_idx = i
		if best_lock_idx >= 0:
			game._on_shop_lock(best_lock_idx)

		break

	game._on_shop_next_wave()


func _run_random_shop(game: MainGame) -> void:
	var guard: int = 0
	while game.game_state == "shop" and guard < 12:
		guard += 1
		var buyable: Array[int] = []
		for i: int in range(game.current_shop_offers.size()):
			var o: Dictionary = game.current_shop_offers[i]
			if not bool(o.get("sold", false)) and bool(o.get("can_buy", false)):
				buyable.append(i)
		if not buyable.is_empty():
			game._on_shop_buy(buyable[rng.randi_range(0, buyable.size() - 1)])
			continue
		var r_cost: int = game.shop_system.get_reroll_cost(game.player, game.room.index, game.shop_rerolls_used)
		if game.shop_rerolls_used < 1 and game.player.spores >= r_cost + 24:
			game._on_shop_reroll()
			continue
		break
	game._on_shop_next_wave()


func _find_lowest_mergeable_slot(game: MainGame) -> int:
	var best_slot: int = -1
	var best_tier: int = 99
	for si: int in range(game.player.weapons.size()):
		if game.shop_system.find_equipped_merge_partner(game.player, si) >= 0:
			var t: int = game.player.weapons[si].level
			if t < best_tier:
				best_tier = t
				best_slot = si
	return best_slot


func _score_shop_offer(game: MainGame, cdef: CharacterDef, o: Dictionary) -> float:
	var player: CombatState.PlayerState = game.player
	var wave: int = game.room.index
	var price: float = maxf(10.0, float(o.get("price", 20)))
	var kind: String = String(o.get("kind", ""))

	if kind == "weapon":
		var wid: String = String(o.get("id", ""))
		var tier: int = int(o.get("tier", 1))
		var wdef: WeaponDef = GameData.get_weapon_def(wid)
		if wdef == null:
			return -1.0

		if _mono_weapon != "":
			if wid != _mono_weapon:
				return -10.0
			var mono_bonus: float = 14.0 if player.weapons.size() < player.max_weapons else 9.0
			return (mono_bonus + float(tier) * 2.5) * (35.0 / price)

		var tag_hits: float = _tag_synergy(wdef.tags, cdef.tags, player.build_tags)
		var base_val: float = 2.0 + float(tier) * 1.45 + tag_hits * 0.75
		if player.weapons.size() < player.max_weapons:
			# Filling all 4 weapon slots early is huge DPS!
			base_val += 5.5 if wave <= 4 else 3.5
		elif bool(o.get("can_merge", false)):
			base_val += 3.2
		if build_policy == "tank" and (wid == "shotgun" or wid == "frost"):
			base_val += 1.4
		elif build_policy == "dps" and (wid == "lightning" or wid == "ricochet" or wid == "saw"):
			base_val += 1.0
		return base_val * (32.0 / price)

	# Item scoring
	var idef: ItemDef = GameData.get_item_def(String(o.get("id", "")))
	if idef == null:
		return -1.0
	var mods: Dictionary = idef.mods
	var low_hp: bool = player.max_hp < 75.0 or game.stats.current_wave_min_hp_pct < 0.45

	var val: float = 0.0
	val += float(mods.get("dmg_mult", 0.0)) * (18.0 if build_policy == "dps" else 13.0)
	val += float(mods.get("atk_spd_mult", 0.0)) * (18.0 if build_policy == "dps" else 13.5)
	val += float(mods.get("crit_chance", 0.0)) * 12.0
	val += float(mods.get("crit_mult", 0.0)) * 5.0
	val += float(mods.get("bonus_projectiles", 0)) * 6.5
	val += float(mods.get("bonus_bounces", 0)) * (3.4 if _has_tag(player, "bounce") else 1.5)
	val += float(mods.get("bonus_pierce", 0)) * (3.2 if _has_tag(player, "pierce") else 1.6)
	val += float(mods.get("area_mult", 0.0)) * 7.5
	val += float(mods.get("knockback_mult", 0.0)) * 4.5
	val += float(mods.get("proj_speed_mult", 0.0)) * 3.0

	var hp_mod: float = float(mods.get("max_hp", 0.0))
	if hp_mod < 0.0 and player.max_hp <= 60.0:
		val += hp_mod * 0.35 # Strong penalty to avoid glass-cannon suicide
	else:
		val += hp_mod * (0.14 if (build_policy == "tank" or low_hp) else 0.08)

	val += float(mods.get("armor", 0.0)) * (0.95 if (build_policy == "tank" or low_hp) else 0.55)
	val += float(mods.get("regen", 0.0)) * (1.25 if (build_policy == "tank" or low_hp) else 0.70)
	val += float(mods.get("speed_mult", 0.0)) * (7.5 if player.speed_mult < 0.95 else 4.0)

	var econ_mult: float = (1.6 if build_policy == "economy" else 1.0) * (1.25 if wave <= 4 else (0.55 if wave <= 6 else 0.12))
	val += float(mods.get("harvest_mult", 0.0)) * 11.0 * econ_mult
	val += float(mods.get("luck", 0.0)) * 0.12 * econ_mult
	val += float(mods.get("pickup_radius_mult", 0.0)) * 3.8 * econ_mult
	val += float(mods.get("reroll_discount", 0.0)) * 10.0 * econ_mult
	val += float(mods.get("overheal_spores", 0)) * 0.15 * econ_mult
	val += float(mods.get("spore_burst_level", 0)) * (5.2 if wave <= 7 else 2.5)

	val += _tag_synergy(idef.tags, cdef.tags, player.build_tags) * 0.45

	# Slightly defer items in Wave 1-2 if we still need to fill weapon slots
	if wave <= 2 and player.weapons.size() < 3:
		val *= 0.65

	return val * (28.0 / price)


func _tag_synergy(tags: PackedStringArray, char_tags: PackedStringArray, build_tags: Dictionary) -> float:
	var score: float = 0.0
	for t: String in tags:
		if char_tags.has(t):
			score += 1.0
		if build_tags.has(t):
			score += minf(1.5, float(build_tags[t]) * 0.35)
	return score


func _has_tag(player: CombatState.PlayerState, tag: String) -> bool:
	for w: CombatState.WeaponSlot in player.weapons:
		var def: WeaponDef = GameData.get_weapon_def(w.id)
		if def != null and def.tags.has(tag):
			return true
	return false
