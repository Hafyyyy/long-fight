class_name ShopSystem
extends RefCounted

var rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _init() -> void:
	rng.randomize()


func _shuffle_array(arr: Array) -> void:
	for i: int in range(arr.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: Variant = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp


func apply_stat_mods(player: CombatState.PlayerState, mods: Dictionary) -> void:
	if mods.has("max_hp"):
		var delta_hp: float = float(mods["max_hp"])
		player.max_hp += delta_hp
		if delta_hp > 0.0:
			player.hp += delta_hp
	if mods.has("heal_now"):
		player.hp += float(mods["heal_now"])
	if mods.has("armor"):
		player.armor += float(mods["armor"])
	if mods.has("regen"):
		player.regen += float(mods["regen"])
	if mods.has("speed_mult"):
		player.speed_mult += float(mods["speed_mult"])
	if mods.has("dmg_mult"):
		player.dmg_mult += float(mods["dmg_mult"])
	if mods.has("atk_spd_mult"):
		player.atk_spd_mult += float(mods["atk_spd_mult"])
	if mods.has("crit_chance"):
		player.crit_chance += float(mods["crit_chance"])
	if mods.has("crit_mult"):
		player.crit_mult += float(mods["crit_mult"])
	if mods.has("knockback_mult"):
		player.knockback_mult += float(mods["knockback_mult"])
	if mods.has("bonus_bounces"):
		player.bonus_bounces += int(mods["bonus_bounces"])
	if mods.has("bonus_pierce"):
		player.bonus_pierce += int(mods["bonus_pierce"])
	if mods.has("bonus_projectiles"):
		player.bonus_projectiles += int(mods["bonus_projectiles"])
	if mods.has("area_mult"):
		player.area_mult += float(mods["area_mult"])
	if mods.has("proj_speed_mult"):
		player.proj_speed_mult += float(mods["proj_speed_mult"])
	if mods.has("pickup_radius_mult"):
		player.pickup_radius_mult += float(mods["pickup_radius_mult"])
	if mods.has("harvest_mult"):
		player.harvest_mult += float(mods["harvest_mult"])
	if mods.has("reroll_discount"):
		player.reroll_discount += float(mods["reroll_discount"])
	if mods.has("luck"):
		player.luck += float(mods["luck"])
	if mods.has("overheal_spores"):
		player.overheal_spores += int(mods["overheal_spores"])
	if mods.has("spore_burst_level"):
		player.spore_burst_level += int(mods["spore_burst_level"])
	player.recalc_derived()


func _add_build_tags(player: CombatState.PlayerState, tags: PackedStringArray) -> void:
	for t: String in tags:
		player.build_tags[t] = int(player.build_tags.get(t, 0)) + 1


# =========================================================================
# LEVEL-UP (HERO STATS ONLY — 9 core stats, Tier I..IV)
# =========================================================================
func roll_tier(wave_index: int, luck: float) -> int:
	var l_bonus: float = clampf(luck * 0.005, 0.0, 0.35)
	var t4_chance: float = maxf(0.0, float(wave_index - 5) * 0.03 + l_bonus * 0.25)
	var t3_chance: float = maxf(0.0, float(wave_index - 3) * 0.06 + l_bonus * 0.45)
	var t2_chance: float = clampf(0.14 + float(wave_index - 1) * 0.07 + l_bonus * 0.60, 0.10, 0.55)
	var r: float = rng.randf()
	if r < t4_chance:
		return 4
	if r < t4_chance + t3_chance:
		return 3
	if r < t4_chance + t3_chance + t2_chance:
		return 2
	return 1


func generate_level_up_choices(player: CombatState.PlayerState, wave_index: int) -> Array[Dictionary]:
	var pool: Array[Dictionary] = [
		{"stat": "max_hp", "name": "Макс. ХП", "icon": "❤️", "vals": [10.0, 16.0, 24.0, 35.0]},
		{"stat": "armor", "name": "Броня", "icon": "🛡️", "vals": [1.0, 2.0, 3.0, 5.0]},
		{"stat": "regen", "name": "Регенерация", "icon": "💚", "vals": [1.0, 1.8, 2.8, 4.2]},
		{"stat": "move_speed", "name": "Скорость", "icon": "👟", "vals": [0.07, 0.11, 0.16, 0.22]},
		{"stat": "damage", "name": "Урон", "icon": "⚔️", "vals": [0.08, 0.13, 0.20, 0.28]},
		{"stat": "attack_speed", "name": "Темп атаки", "icon": "⚡", "vals": [0.08, 0.13, 0.20, 0.28]},
		{"stat": "crit", "name": "Крит", "icon": "🎯", "vals": [0.05, 0.08, 0.12, 0.18]},
		{"stat": "harvest", "name": "Добыча", "icon": "🍄", "vals": [0.10, 0.16, 0.24, 0.35]},
		{"stat": "luck", "name": "Удача", "icon": "🍀", "vals": [10.0, 18.0, 28.0, 42.0]},
	]
	_shuffle_array(pool)

	var choices: Array[Dictionary] = []
	for i: int in range(3):
		var entry: Dictionary = pool[i]
		var tier: int = roll_tier(wave_index, player.luck)
		var idx: int = clampi(tier - 1, 0, 3)
		var val: float = float((entry["vals"] as Array)[idx])
		var stat_id: String = String(entry["stat"])
		var desc: String = ""
		var mods: Dictionary = {}
		match stat_id:
			"max_hp":
				desc = "+%d к макс. ХП (и лечение на %d)" % [roundi(val), roundi(val)]
				mods = {"max_hp": val}
			"armor":
				desc = "+%d к броне (снижает входящий урон)" % roundi(val)
				mods = {"armor": val}
			"regen":
				desc = "+%.1f ХП/сек регенерации в бою" % val
				mods = {"regen": val}
			"move_speed":
				desc = "+%d%% к скорости движения в коридоре" % roundi(val * 100.0)
				mods = {"speed_mult": val}
			"damage":
				desc = "+%d%% ко всему урону оружия" % roundi(val * 100.0)
				mods = {"dmg_mult": val}
			"attack_speed":
				desc = "+%d%% к скорости стрельбы всего оружия" % roundi(val * 100.0)
				mods = {"atk_spd_mult": val}
			"crit":
				if tier >= 3:
					desc = "+%d%% шанс крита и +15%% крит-урон" % roundi(val * 100.0)
					mods = {"crit_chance": val, "crit_mult": 0.15}
				else:
					desc = "+%d%% к шансу критического удара" % roundi(val * 100.0)
					mods = {"crit_chance": val}
			"harvest":
				var mag_bonus: float = val * 1.4
				desc = "+%d%% Спор и +%d%% радиус магнита" % [roundi(val * 100.0), roundi(mag_bonus * 100.0)]
				mods = {"harvest_mult": val, "pickup_radius_mult": mag_bonus}
			"luck":
				desc = "+%d к Удаче (чаще высокие тиры в магазине)" % roundi(val)
				mods = {"luck": val}

		choices.append({
			"kind": "stat_upgrade",
			"stat": stat_id,
			"tier": tier,
			"name": "%s %s" % [String(entry["name"]), GameData.get_tier_name(tier)],
			"icon": String(entry["icon"]),
			"tag": "ТИР %s" % GameData.get_tier_name(tier),
			"desc": desc,
			"mods": mods,
		})
	return choices


func apply_level_up_choice(player: CombatState.PlayerState, opt: Dictionary) -> void:
	var mods: Dictionary = opt.get("mods", {}) as Dictionary
	apply_stat_mods(player, mods)


# =========================================================================
# SHOP (4 OFFERS, 60% / 25% / 15% TAG WEIGHTING, LOCK, REROLL, MERGE, SELL)
# =========================================================================
func get_reroll_cost(player: CombatState.PlayerState, wave_index: int, rerolls_used: int) -> int:
	var wf: float = float(maxi(0, wave_index - 1))
	var base: float = 5.0 + wf * 3.5 + wf * wf * 0.45
	var step: float = float(rerolls_used) * (4.0 + wf * 1.6)
	return maxi(3, roundi((base + step) * (1.0 - player.reroll_discount)))


func generate_shop_offers(player: CombatState.PlayerState, wave_index: int, existing_offers: Array[Dictionary]) -> Array[Dictionary]:
	var offers: Array[Dictionary] = []
	var used_keys: Dictionary = {}

	# Keep locked unsold offers first
	for old: Dictionary in existing_offers:
		if bool(old.get("locked", false)) and not bool(old.get("sold", false)):
			var kept: Dictionary = old.duplicate(true)
			offers.append(kept)
			used_keys[String(kept.get("unique_key", ""))] = true

	var char_def: CharacterDef = GameData.get_character_def(player.character_id)
	var weapons_in_shop: int = 0
	for o: Dictionary in offers:
		if String(o.get("kind", "")) == "weapon":
			weapons_in_shop += 1

	# Early waves guarantee at least 2 weapon choices so player fills 4 slots comfortably
	var want_min_weapons: int = 2 if (wave_index <= 3 and player.weapons.size() < player.max_weapons) else 1

	while offers.size() < 4:
		var force_weapon: bool = weapons_in_shop < want_min_weapons
		var pick_weapon: bool = force_weapon or (rng.randf() < (0.45 if player.weapons.size() < player.max_weapons else 0.34))
		var offer: Dictionary = {}
		if pick_weapon:
			offer = _roll_weapon_offer(player, char_def, wave_index, used_keys)
			if not offer.is_empty():
				weapons_in_shop += 1
		if offer.is_empty():
			offer = _roll_item_offer(player, char_def, wave_index, used_keys)
		if offer.is_empty():
			# Fallback to any weapon if items exhausted
			offer = _roll_weapon_offer(player, char_def, wave_index, {})
		if offer.is_empty():
			break
		used_keys[String(offer.get("unique_key", ""))] = true
		offers.append(offer)

	refresh_offer_affordability(player, offers)
	return offers


func _pick_pool_category() -> String:
	var r: float = rng.randf()
	if r < 0.60:
		return "general"
	if r < 0.85:
		return "character"
	return "build"


func _has_any_tag(tags: PackedStringArray, tag_dict: Dictionary) -> bool:
	for t: String in tags:
		if tag_dict.has(t):
			return true
	return false


func _roll_weapon_offer(player: CombatState.PlayerState, char_def: CharacterDef, wave_index: int, used_keys: Dictionary) -> Dictionary:
	var all_w: Array[WeaponDef] = []
	for wid: String in GameData.weapons.keys():
		var wdef: WeaponDef = GameData.weapons[wid] as WeaponDef
		if not wdef.is_fusion:
			all_w.append(wdef)

	var pool_mode: String = _pick_pool_category()
	var char_tags: Dictionary = {}
	for t: String in char_def.tags:
		char_tags[t] = true

	var filtered: Array[WeaponDef] = []
	if pool_mode == "character":
		for w: WeaponDef in all_w:
			if _has_any_tag(w.tags, char_tags):
				filtered.append(w)
	elif pool_mode == "build" and not player.build_tags.is_empty():
		for w: WeaponDef in all_w:
			if _has_any_tag(w.tags, player.build_tags):
				filtered.append(w)
	if filtered.is_empty():
		filtered = all_w

	_shuffle_array(filtered)
	var chosen: WeaponDef = null
	for w: WeaponDef in filtered:
		if not used_keys.has("w_" + w.id):
			chosen = w
			break
	if chosen == null:
		chosen = all_w[rng.randi_range(0, all_w.size() - 1)]

	# Wave 1 shop always shows affordable Tier I weapons; higher tiers unlock smoothly from Wave 2+
	var max_w_tier: int = 1 if wave_index <= 1 else (2 if wave_index <= 3 else (3 if wave_index <= 6 else 4))
	var tier: int = mini(roll_tier(wave_index, player.luck), max_w_tier)
	var price: int = GameData.get_weapon_buy_price(chosen, tier, wave_index)
	return {
		"unique_key": "w_" + chosen.id + "_" + str(tier),
		"kind": "weapon",
		"id": chosen.id,
		"tier": tier,
		"name": "%s %s" % [chosen.display_name, GameData.get_tier_name(tier)],
		"icon": chosen.icon,
		"icon_path": chosen.icon_path,
		"price": price,
		"pros": chosen.desc,
		"cons": "",
		"locked": false,
		"sold": false,
		"can_merge": false,
		"can_buy": true,
	}


func _roll_item_offer(player: CombatState.PlayerState, char_def: CharacterDef, wave_index: int, used_keys: Dictionary) -> Dictionary:
	var eligible: Array[ItemDef] = []
	for it: ItemDef in GameData.items:
		var owned_cnt: int = int(player.owned_items.get(it.id, 0))
		if owned_cnt >= it.stack_limit:
			continue
		if used_keys.has("i_" + it.id):
			continue
		# Rare items appear slightly less on wave 1 unless lucky
		if it.rarity == "rare" and wave_index == 1 and rng.randf() > 0.35 + player.luck * 0.005:
			continue
		eligible.append(it)

	if eligible.is_empty():
		return {}

	var pool_mode: String = _pick_pool_category()
	var char_tags: Dictionary = {}
	for t: String in char_def.tags:
		char_tags[t] = true

	var filtered: Array[ItemDef] = []
	if pool_mode == "character":
		for it: ItemDef in eligible:
			if _has_any_tag(it.tags, char_tags):
				filtered.append(it)
	elif pool_mode == "build" and not player.build_tags.is_empty():
		for it: ItemDef in eligible:
			if _has_any_tag(it.tags, player.build_tags):
				filtered.append(it)
	if filtered.is_empty():
		filtered = eligible

	var chosen: ItemDef = filtered[rng.randi_range(0, filtered.size() - 1)]
	var price: int = GameData.get_item_buy_price(chosen, wave_index)
	var tier_map: int = 1 if chosen.rarity == "common" else (2 if chosen.rarity == "uncommon" else 3)
	return {
		"unique_key": "i_" + chosen.id,
		"kind": "item",
		"id": chosen.id,
		"tier": tier_map,
		"rarity": chosen.rarity,
		"name": chosen.display_name,
		"icon": chosen.icon,
		"icon_path": chosen.icon_path,
		"price": price,
		"pros": chosen.pros_text,
		"cons": chosen.cons_text,
		"locked": false,
		"sold": false,
		"can_merge": false,
		"can_buy": true,
	}


func find_mergeable_weapon_index(player: CombatState.PlayerState, weapon_id: String, tier: int, exclude_idx: int = -1) -> int:
	if tier >= 4:
		return -1
	for i: int in range(player.weapons.size()):
		if i == exclude_idx:
			continue
		var w: CombatState.WeaponSlot = player.weapons[i]
		if w.id == weapon_id and w.level == tier:
			return i
	return -1


func find_equipped_merge_partner(player: CombatState.PlayerState, slot_idx: int) -> int:
	if slot_idx < 0 or slot_idx >= player.weapons.size():
		return -1
	var slot: CombatState.WeaponSlot = player.weapons[slot_idx]
	return find_mergeable_weapon_index(player, slot.id, slot.level, slot_idx)


func merge_equipped_weapons(player: CombatState.PlayerState, slot_idx: int) -> bool:
	var partner_idx: int = find_equipped_merge_partner(player, slot_idx)
	if partner_idx < 0:
		return false
	var keep_idx: int = mini(slot_idx, partner_idx)
	var drop_idx: int = maxi(slot_idx, partner_idx)
	player.weapons[keep_idx].level = mini(4, player.weapons[keep_idx].level + 1)
	player.weapons.remove_at(drop_idx)
	return true


func refresh_offer_affordability(player: CombatState.PlayerState, offers: Array[Dictionary]) -> void:
	for o: Dictionary in offers:
		if bool(o.get("sold", false)):
			o["can_buy"] = false
			o["can_merge"] = false
			o["slots_full"] = false
			continue
		var price: int = int(o.get("price", 0))
		var enough: bool = player.spores >= price
		if String(o.get("kind", "")) == "weapon":
			var has_space: bool = player.weapons.size() < player.max_weapons
			var merge_idx: int = find_mergeable_weapon_index(player, String(o["id"]), int(o["tier"]))
			# Only auto-merge on buy when ALL 4 slots are full! If a slot is free, buy normally into empty slot!
			var will_merge_on_buy: bool = (not has_space) and (merge_idx >= 0)
			o["can_merge"] = will_merge_on_buy
			o["slots_full"] = (not has_space) and (merge_idx < 0)
			o["can_buy"] = enough and (has_space or merge_idx >= 0)
		else:
			o["can_merge"] = false
			o["slots_full"] = false
			o["can_buy"] = enough


func buy_offer(player: CombatState.PlayerState, offers: Array[Dictionary], idx: int) -> Dictionary:
	if idx < 0 or idx >= offers.size():
		return {"ok": false}
	var o: Dictionary = offers[idx]
	refresh_offer_affordability(player, offers)
	if bool(o.get("sold", false)) or not bool(o.get("can_buy", false)):
		return {"ok": false}

	var price: int = int(o["price"])
	player.spores -= price
	o["sold"] = true
	o["locked"] = false

	var action_label: String = "bought"
	if String(o["kind"]) == "weapon":
		var wid: String = String(o["id"])
		var tier: int = int(o["tier"])
		if player.weapons.size() < player.max_weapons:
			# Always equip into empty slot first (Brotato-style: you can hold multiple copies and merge them yourself!)
			var slot: CombatState.WeaponSlot = CombatState.WeaponSlot.new()
			slot.id = wid
			slot.level = tier
			slot.cd = 0.15
			player.weapons.append(slot)
		else:
			# All 4 slots full -> merge with matching tier copy
			var merge_idx: int = find_mergeable_weapon_index(player, wid, tier)
			if merge_idx >= 0:
				player.weapons[merge_idx].level = mini(4, tier + 1)
				action_label = "merged"
		var wdef: WeaponDef = GameData.get_weapon_def(wid)
		if wdef != null:
			_add_build_tags(player, wdef.tags)
	else:
		var idef: ItemDef = GameData.get_item_def(String(o["id"]))
		if idef != null:
			apply_stat_mods(player, idef.mods)
			player.owned_items[idef.id] = int(player.owned_items.get(idef.id, 0)) + 1
			_add_build_tags(player, idef.tags)

	refresh_offer_affordability(player, offers)
	return {"ok": true, "action": action_label}


func direct_upgrade_weapon(player: CombatState.PlayerState, slot_idx: int, wave_index: int) -> bool:
	if slot_idx < 0 or slot_idx >= player.weapons.size():
		return false
	var slot: CombatState.WeaponSlot = player.weapons[slot_idx]
	if slot.level >= 4:
		return false
	var wdef: WeaponDef = GameData.get_weapon_def(slot.id)
	if wdef == null:
		return false
	var cost: int = GameData.get_weapon_direct_upgrade_price(wdef, slot.level, wave_index)
	if player.spores < cost:
		return false
	player.spores -= cost
	slot.level += 1
	return true


func sell_weapon(player: CombatState.PlayerState, slot_idx: int, wave_index: int) -> int:
	if player.weapons.size() <= 1 or slot_idx < 0 or slot_idx >= player.weapons.size():
		return 0
	var slot: CombatState.WeaponSlot = player.weapons[slot_idx]
	var wdef: WeaponDef = GameData.get_weapon_def(slot.id)
	if wdef == null:
		return 0
	var refund: int = GameData.get_weapon_sell_price(wdef, slot.level, wave_index)
	player.spores += refund
	player.weapons.remove_at(slot_idx)
	return refund
