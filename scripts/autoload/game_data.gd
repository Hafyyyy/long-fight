extends Node

var characters: Array[CharacterDef] = []
var characters_by_id: Dictionary = {} # String -> CharacterDef
var weapons: Dictionary = {} # String -> WeaponDef
var fusions: Dictionary = {} # Kept in data (hidden/unused until evolution design returns)
var items: Array[ItemDef] = []
var items_by_id: Dictionary = {} # String -> ItemDef
var passives: Array[PassiveDef] = [] # Legacy compatibility
var enemies: Dictionary = {} # String -> EnemyDef
var biomes: Dictionary = {} # int -> BiomeDef
var room_forks: Array[ForkDef] = [] # Kept in data (hidden for now)
var pre_boss_forks: Array[ForkDef] = [] # Kept in data (hidden for now)
var gate_upgrades: Array[GateUpgradeDef] = [] # Kept in data (hidden for now)

const TOTAL_WAVES: int = 10
# Tighter, punchier wave durations in seconds (Wave 10 = Boss until killed)
const WAVE_DURATIONS: Array[float] = [
	0.0, 18.0, 22.0, 25.0, 28.0, 30.0, 32.0, 35.0, 38.0, 42.0, 999.0
]
# Guaranteed spore bonus (ensures at least 1-2 meaningful buys after Wave 1 without flooding late game)
const WAVE_CLEAR_SPORE_BONUS: Array[int] = [
	0, 14, 16, 18, 22, 26, 30, 34, 40, 46, 0
]
# Tier I..IV multipliers for weapons (meaningful growth without trivializing waves)
const WEAPON_TIER_DMG: Array[float] = [1.0, 1.0, 1.32, 1.70, 2.15]
const WEAPON_TIER_CD: Array[float] = [1.0, 1.0, 0.94, 0.88, 0.82]
const WEAPON_TIER_PRICE_MULT: Array[float] = [1.0, 1.0, 1.95, 3.3, 5.2]


func _ready() -> void:
	_init_characters()
	_init_weapons()
	_init_items()
	_init_passives()
	_init_enemies()
	_init_biomes()
	_init_forks()
	_init_gate_upgrades()


func get_character_def(id: String) -> CharacterDef:
	if characters_by_id.has(id):
		return characters_by_id[id] as CharacterDef
	return characters[0]


func get_weapon_def(id: String) -> WeaponDef:
	if weapons.has(id):
		return weapons[id] as WeaponDef
	if fusions.has(id):
		return fusions[id] as WeaponDef
	return null


func get_item_def(id: String) -> ItemDef:
	if items_by_id.has(id):
		return items_by_id[id] as ItemDef
	return null


func get_enemy_def(id: String) -> EnemyDef:
	if enemies.has(id):
		return enemies[id] as EnemyDef
	return enemies["swarm"] as EnemyDef


func get_biome(wave_index: int) -> BiomeDef:
	var idx: int = 1
	if wave_index >= 10:
		idx = 4
	elif wave_index >= 7:
		idx = 3
	elif wave_index >= 4:
		idx = 2
	if biomes.has(idx):
		return biomes[idx] as BiomeDef
	return biomes[1] as BiomeDef


func get_wave_duration(wave_index: int) -> float:
	return WAVE_DURATIONS[clampi(wave_index, 1, TOTAL_WAVES)]


func get_wave_clear_bonus(wave_index: int) -> int:
	return WAVE_CLEAR_SPORE_BONUS[clampi(wave_index, 1, TOTAL_WAVES)]


func get_weapon_buy_price(wdef: WeaponDef, tier: int, wave_index: int) -> int:
	var t_mult: float = WEAPON_TIER_PRICE_MULT[clampi(tier, 1, 4)]
	var w_scale: float = 1.0 + float(maxi(0, wave_index - 1)) * 0.22 + float(maxi(0, wave_index - 3)) * 0.22
	return maxi(14, roundi(float(wdef.base_price) * t_mult * w_scale))


func get_weapon_direct_upgrade_price(wdef: WeaponDef, current_tier: int, wave_index: int) -> int:
	var dup_price: int = get_weapon_buy_price(wdef, current_tier, wave_index)
	return roundi(float(dup_price) * 1.40)


func get_weapon_sell_price(wdef: WeaponDef, current_tier: int, wave_index: int) -> int:
	return maxi(8, roundi(float(get_weapon_buy_price(wdef, current_tier, wave_index)) * 0.5))


func get_item_buy_price(idef: ItemDef, wave_index: int) -> int:
	# Noticeable progressive scaling on Waves 4..9 so items stay meaningful choices!
	var wf: float = float(maxi(0, wave_index - 1))
	var w_scale: float = 1.0 + wf * 0.26 + wf * wf * 0.055
	return maxi(14, roundi(float(idef.base_price) * w_scale))


func get_tier_name(tier: int) -> String:
	match tier:
		1: return "I"
		2: return "II"
		3: return "III"
		_: return "IV"


func get_tier_color(tier: int) -> Color:
	match tier:
		1: return Color.html("#d6d3d1")
		2: return Color.html("#60a5fa")
		3: return Color.html("#c084fc")
		_: return Color.html("#fbbf24")


func _init_characters() -> void:
	var raw: Array[Dictionary] = [
		{
			"id": "ricochet_master",
			"name": "Рикошетчик",
			"icon": "🔵",
			"sprite": "res://assets/sprites/hero_ricochet.png",
			"subtitle": "Мастер углов и отскоков",
			"color": "#38bdf8",
			"weapon": "ricochet",
			"tags": ["bounce", "projectile", "attack_speed"],
			"pros": "+1 отскок всем снарядам, +15% скорость снарядов",
			"cons": "-15 макс. ХП",
			"mods": {"bonus_bounces": 1, "proj_speed_mult": 0.15, "max_hp": -15.0},
		},
		{
			"id": "bruiser",
			"name": "Штурмовик",
			"icon": "🛡️",
			"sprite": "res://assets/sprites/hero_bruiser.png",
			"subtitle": "Жир, броня и мощный отброс",
			"color": "#fb923c",
			"weapon": "shotgun",
			"tags": ["tank", "knockback", "damage", "aoe"],
			"pros": "+30 макс. ХП, +3 брони, +25% отбрасывание",
			"cons": "-15% скорость движения",
			"mods": {"max_hp": 30.0, "armor": 3.0, "knockback_mult": 0.25, "speed_mult": -0.15},
		},
		{
			"id": "nimble",
			"name": "Ловкач",
			"icon": "❄️",
			"sprite": "res://assets/sprites/hero_nimble.png",
			"subtitle": "Высокий темп и криты",
			"color": "#7dd3fc",
			"weapon": "frost",
			"tags": ["crit", "pierce", "speed", "attack_speed"],
			"pros": "+20% скорость, +12% шанс крита, +15% темп атаки",
			"cons": "-15% базовый урон",
			"mods": {"speed_mult": 0.20, "crit_chance": 0.12, "atk_spd_mult": 0.15, "dmg_mult": -0.15},
		},
		{
			"id": "prospector",
			"name": "Старатель",
			"icon": "🍄",
			"sprite": "res://assets/sprites/hero_prospector.png",
			"subtitle": "Пылесос спор и экономика",
			"color": "#facc15",
			"weapon": "lightning",
			"tags": ["economy", "pickup", "luck", "crit"],
			"pros": "+60% радиус магнита, +20% Спор, -20% цена реролла",
			"cons": "-15% урона, -10 макс. ХП",
			"mods": {"pickup_radius_mult": 0.60, "harvest_mult": 0.20, "reroll_discount": 0.20, "dmg_mult": -0.15, "max_hp": -10.0},
		},
	]
	for cfg: Dictionary in raw:
		var c: CharacterDef = CharacterDef.new()
		c.id = String(cfg["id"])
		c.display_name = String(cfg["name"])
		c.icon = String(cfg["icon"])
		c.sprite_path = String(cfg["sprite"])
		c.subtitle = String(cfg["subtitle"])
		c.accent_color = Color.html(String(cfg["color"]))
		c.start_weapon_id = String(cfg["weapon"])
		c.tags = PackedStringArray(cfg["tags"])
		c.pros_text = String(cfg["pros"])
		c.cons_text = String(cfg["cons"])
		c.stat_mods = cfg["mods"] as Dictionary
		characters.append(c)
		characters_by_id[c.id] = c


func _make_weapon(cfg: Dictionary) -> WeaponDef:
	var w: WeaponDef = WeaponDef.new()
	w.id = String(cfg.get("id", ""))
	w.display_name = String(cfg.get("name", ""))
	w.icon = String(cfg.get("icon", ""))
	w.icon_path = "res://assets/weapons/weapon_%s.png" % w.id
	w.color = Color.html(String(cfg.get("color", "#ffffff")))
	w.desc = String(cfg.get("desc", ""))
	w.upgrade_desc = String(cfg.get("upgrade_desc", ""))
	w.is_fusion = bool(cfg.get("is_fusion", false))
	w.requires = PackedStringArray(cfg.get("requires", []))
	w.tags = PackedStringArray(cfg.get("tags", []))
	w.base_price = int(cfg.get("base_price", 24))
	w.max_level = int(cfg.get("max_level", 4))
	w.cooldown = float(cfg.get("cooldown", 0.6))
	w.damage = float(cfg.get("damage", 15.0))
	w.speed = float(cfg.get("speed", 440.0))
	w.radius = float(cfg.get("radius", 6.0))
	w.bounces = int(cfg.get("bounces", 0))
	w.pierce = int(cfg.get("pierce", 0))
	w.knockback = float(cfg.get("knockback", 95.0))
	w.count = int(cfg.get("count", 1))
	w.spread = float(cfg.get("spread", 0.16))
	w.life = float(cfg.get("life", 2.6))
	w.range_dist = float(cfg.get("range_dist", 270.0))
	w.chains = int(cfg.get("chains", 0))
	w.chain_range = float(cfg.get("chain_range", 115.0))
	w.chain_damage = float(cfg.get("chain_damage", 0.0))
	w.slow = float(cfg.get("slow", 0.0))
	w.slow_duration = float(cfg.get("slow_duration", 0.0))
	w.explode_on_hit = bool(cfg.get("explode_on_hit", false))
	w.explode_on_end = bool(cfg.get("explode_on_end", false))
	w.explode_radius = float(cfg.get("explode_radius", 64.0))
	return w


func _init_weapons() -> void:
	weapons["ricochet"] = _make_weapon({
		"id": "ricochet",
		"name": "Рикошет-Шар",
		"icon": "🔵",
		"color": "#67d5f0",
		"desc": "Быстрый шар, многократно отскакивает от стен и врагов. На Т3/Т4: +1 отскок.",
		"upgrade_desc": "+урон, выше темп; на Т3 и Т4 +1 отскок.",
		"tags": ["bounce", "projectile", "attack_speed"],
		"base_price": 22,
		"max_level": 4,
		"cooldown": 0.58,
		"damage": 15.0,
		"speed": 440.0,
		"radius": 5.5,
		"bounces": 3,
		"pierce": 0,
		"knockback": 90.0,
		"count": 1,
		"spread": 0.14,
	})

	weapons["shotgun"] = _make_weapon({
		"id": "shotgun",
		"name": "Дробовик",
		"icon": "💥",
		"color": "#e5a066",
		"desc": "Широкий веер дроби с сильным отбрасыванием и 1 отскоком. На Т3/Т4: +1 дробь.",
		"upgrade_desc": "+урон, выше темп; на Т3 и Т4 +1 дробина.",
		"tags": ["knockback", "damage", "projectile"],
		"base_price": 24,
		"max_level": 4,
		"cooldown": 1.04,
		"damage": 10.0,
		"speed": 460.0,
		"radius": 4.2,
		"bounces": 1,
		"pierce": 0,
		"knockback": 190.0,
		"count": 4,
		"spread": 0.44,
		"life": 0.62,
	})

	weapons["frost"] = _make_weapon({
		"id": "frost",
		"name": "Крио-Шип",
		"icon": "❄️",
		"color": "#7dd3fc",
		"desc": "Пробивает врагов насквозь и замедляет их на 40%. На Т3/Т4: +1 пробитие.",
		"upgrade_desc": "+урон, выше темп; на Т3 и Т4 +1 пробитие.",
		"tags": ["pierce", "crit", "speed"],
		"base_price": 24,
		"max_level": 4,
		"cooldown": 0.86,
		"damage": 17.0,
		"speed": 510.0,
		"radius": 5.0,
		"bounces": 0,
		"pierce": 2,
		"knockback": 65.0,
		"slow": 0.40,
		"slow_duration": 2.2,
		"count": 1,
		"spread": 0.10,
	})

	weapons["saw"] = _make_weapon({
		"id": "saw",
		"name": "Пиломёт",
		"icon": "🪚",
		"color": "#cbd5e1",
		"desc": "Тяжёлый диск пробивает толпу и рикошетит от стен. На Т3: +1 пробитие, Т4: +1 отскок.",
		"upgrade_desc": "+урон, выше темп; на Т3 +1 пробитие, Т4 +1 отскок.",
		"tags": ["pierce", "bounce", "damage", "aoe"],
		"base_price": 26,
		"max_level": 4,
		"cooldown": 1.24,
		"damage": 22.0,
		"speed": 315.0,
		"radius": 9.2,
		"bounces": 2,
		"pierce": 2,
		"knockback": 105.0,
		"count": 1,
		"spread": 0.14,
	})

	weapons["lightning"] = _make_weapon({
		"id": "lightning",
		"name": "Разрядник",
		"icon": "⚡",
		"color": "#e5cf7b",
		"desc": "Цепная молния бьёт по ближайшим врагам, доставая стрелков. На Т3/Т4: +1 цель.",
		"upgrade_desc": "+урон, выше темп; на Т3 и Т4 +1 цель в цепи.",
		"tags": ["crit", "attack_speed", "economy"],
		"base_price": 26,
		"max_level": 4,
		"cooldown": 1.05,
		"damage": 19.0,
		"range_dist": 270.0,
		"chains": 3,
		"chain_range": 120.0,
		"knockback": 45.0,
	})

	weapons["spore_bomb"] = _make_weapon({
		"id": "spore_bomb",
		"name": "Споровая Бомба",
		"icon": "🍄",
		"color": "#a3d977",
		"desc": "Отскакивает от стен и взрывается при ударе по врагу. Т3: +20% радиус, Т4: +1 отскок от стен.",
		"upgrade_desc": "+урон, выше темп; Т3 +20% радиус, Т4 +1 отскок от стен.",
		"tags": ["aoe", "damage", "bounce"],
		"base_price": 28,
		"max_level": 4,
		"cooldown": 1.42,
		"damage": 22.0,
		"speed": 360.0,
		"radius": 6.4,
		"bounces": 1,
		"pierce": 0,
		"knockback": 100.0,
		"count": 1,
		"spread": 0.16,
		"life": 1.5,
		"explode_on_hit": true,
		"explode_on_end": true,
		"explode_radius": 52.0,
	})


func _init_items() -> void:
	var raw: Array[Dictionary] = [
		# --- Pickup & Economy ---
		{
			"id": "magnetic_spore", "name": "Магнитный Спорник", "icon": "🧲",
			"rarity": "common", "price": 18, "tags": ["pickup", "economy", "speed"],
			"pros": "+35% радиус магнита, +5% скорость", "cons": "",
			"limit": 4, "mods": {"pickup_radius_mult": 0.35, "speed_mult": 0.05},
		},
		{
			"id": "leaky_pouch", "name": "Дырявый Мешок", "icon": "🎒",
			"rarity": "uncommon", "price": 26, "tags": ["economy", "luck"],
			"pros": "+25% Спор с врагов", "cons": "-25% радиус магнита",
			"limit": 3, "mods": {"harvest_mult": 0.25, "pickup_radius_mult": -0.25},
		},
		{
			"id": "plump_shroom", "name": "Сытый Гриб", "icon": "🍄",
			"rarity": "common", "price": 20, "tags": ["economy", "pickup", "tank"],
			"pros": "Хилка при полном ХП даёт +10 Спор", "cons": "",
			"limit": 2, "mods": {"overheal_spores": 10},
		},
		{
			"id": "spore_burst", "name": "Споровый Выброс", "icon": "💥",
			"rarity": "rare", "price": 52, "tags": ["pickup", "economy", "bounce"],
			"pros": "Каждые 8 собранных Спор выпускают 3 рикошетящих заряда во врагов", "cons": "-8 макс. ХП",
			"limit": 2, "mods": {"spore_burst_level": 1, "max_hp": -8.0},
		},
		{
			"id": "lucky_cap", "name": "Удачная Шляпка", "icon": "🍀",
			"rarity": "common", "price": 20, "tags": ["luck", "economy"],
			"pros": "+15 Удачи, +8% Спор", "cons": "-5 макс. ХП",
			"limit": 5, "mods": {"luck": 15.0, "harvest_mult": 0.08, "max_hp": -5.0},
		},
		{
			"id": "bargain_mycelium", "name": "Торговый Мицелий", "icon": "🏷️",
			"rarity": "uncommon", "price": 28, "tags": ["economy", "luck"],
			"pros": "-15% цена реролла, +12% Спор", "cons": "-6% урона",
			"limit": 2, "mods": {"reroll_discount": 0.15, "harvest_mult": 0.12, "dmg_mult": -0.06},
		},

		# --- Projectile Physics ---
		{
			"id": "rubber_rind", "name": "Упругая Корка", "icon": "🔵",
			"rarity": "uncommon", "price": 30, "tags": ["bounce", "projectile"],
			"pros": "+1 отскок всем снарядам, +10% скорость снарядов", "cons": "-5% урона",
			"limit": 3, "mods": {"bonus_bounces": 1, "proj_speed_mult": 0.10, "dmg_mult": -0.05},
		},
		{
			"id": "sharp_chitin", "name": "Острый Хитин", "icon": "🗡️",
			"rarity": "uncommon", "price": 30, "tags": ["pierce", "crit"],
			"pros": "+1 пробитие всем снарядам", "cons": "-7% темп атаки",
			"limit": 3, "mods": {"bonus_pierce": 1, "atk_spd_mult": -0.07},
		},
		{
			"id": "heavy_mycelium", "name": "Тяжёлый Мицелий", "icon": "💨",
			"rarity": "common", "price": 22, "tags": ["knockback", "damage", "tank"],
			"pros": "+25% отбрасывание, +10% урона", "cons": "-6% скорость движения",
			"limit": 4, "mods": {"knockback_mult": 0.25, "dmg_mult": 0.10, "speed_mult": -0.06},
		},
		{
			"id": "spore_bloat", "name": "Раздутая Спора", "icon": "🫧",
			"rarity": "uncommon", "price": 28, "tags": ["aoe", "damage", "bounce"],
			"pros": "+22% область и размер снарядов", "cons": "-5% скорость снарядов",
			"limit": 4, "mods": {"area_mult": 0.22, "proj_speed_mult": -0.05},
		},
		{
			"id": "twin_cap", "name": "Двойная Шляпка", "icon": "✨",
			"rarity": "rare", "price": 54, "tags": ["projectile", "bounce", "aoe"],
			"pros": "+1 доп. снаряд ко всем залпам", "cons": "-14% урона",
			"limit": 2, "mods": {"bonus_projectiles": 1, "dmg_mult": -0.14},
		},

		# --- Offense / Crit / Speed ---
		{
			"id": "adrenaline_gland", "name": "Железа Ярости", "icon": "⚡",
			"rarity": "common", "price": 20, "tags": ["attack_speed", "speed"],
			"pros": "+14% темп атаки", "cons": "-6 макс. ХП",
			"limit": 6, "mods": {"atk_spd_mult": 0.14, "max_hp": -6.0},
		},
		{
			"id": "toxic_sap", "name": "Едкий Сок", "icon": "🧪",
			"rarity": "common", "price": 22, "tags": ["damage", "aoe"],
			"pros": "+16% урона", "cons": "-5% скорость движения",
			"limit": 6, "mods": {"dmg_mult": 0.16, "speed_mult": -0.05},
		},
		{
			"id": "three_eyes", "name": "Третий Глаз", "icon": "👁️",
			"rarity": "common", "price": 22, "tags": ["crit", "pierce"],
			"pros": "+10% шанс крита, +15% крит-урон", "cons": "-1 броня",
			"limit": 5, "mods": {"crit_chance": 0.10, "crit_mult": 0.15, "armor": -1.0},
		},
		{
			"id": "glass_fang", "name": "Хрупкий Клык", "icon": "🦷",
			"rarity": "rare", "price": 42, "tags": ["damage", "crit"],
			"pros": "+28% урона, +10% шанс крита", "cons": "-20 макс. ХП",
			"limit": 3, "mods": {"dmg_mult": 0.28, "crit_chance": 0.10, "max_hp": -20.0},
		},
		{
			"id": "trigger_tendril", "name": "Нервный Усик", "icon": "〰️",
			"rarity": "uncommon", "price": 32, "tags": ["attack_speed", "speed"],
			"pros": "+22% темп атаки, +10% скорость", "cons": "-10% урона",
			"limit": 4, "mods": {"atk_spd_mult": 0.22, "speed_mult": 0.10, "dmg_mult": -0.10},
		},

		# --- Defense & Survival ---
		{
			"id": "bark_plates", "name": "Пластины Коры", "icon": "🪵",
			"rarity": "common", "price": 22, "tags": ["tank", "knockback"],
			"pros": "+3 брони, +12 макс. ХП", "cons": "-5% скорость движения",
			"limit": 5, "mods": {"armor": 3.0, "max_hp": 12.0, "speed_mult": -0.05},
		},
		{
			"id": "moss_heart", "name": "Сердце Мха", "icon": "💚",
			"rarity": "common", "price": 20, "tags": ["tank"],
			"pros": "+25 макс. ХП и +25 лечения", "cons": "-6% темп атаки",
			"limit": 5, "mods": {"max_hp": 25.0, "heal_now": 25.0, "atk_spd_mult": -0.06},
		},
		{
			"id": "healing_hyphae", "name": "Живые Гифы", "icon": "🌿",
			"rarity": "common", "price": 22, "tags": ["tank", "pickup"],
			"pros": "+2.5 регенерации ХП/сек", "cons": "-6% урона",
			"limit": 5, "mods": {"regen": 2.5, "dmg_mult": -0.06},
		},
		{
			"id": "iron_cap", "name": "Железная Шляпка", "icon": "🛡️",
			"rarity": "uncommon", "price": 34, "tags": ["tank"],
			"pros": "+5 брони, +20 макс. ХП", "cons": "-10% темп атаки",
			"limit": 3, "mods": {"armor": 5.0, "max_hp": 20.0, "atk_spd_mult": -0.10},
		},
		{
			"id": "nimble_spores", "name": "Лёгкие Ноги", "icon": "👟",
			"rarity": "common", "price": 18, "tags": ["speed", "crit"],
			"pros": "+15% скорость движения, +5% шанс крита", "cons": "-1 броня",
			"limit": 4, "mods": {"speed_mult": 0.15, "crit_chance": 0.05, "armor": -1.0},
		},
		{
			"id": "vampire_moss", "name": "Кровавый Мох", "icon": "🩸",
			"rarity": "rare", "price": 44, "tags": ["tank", "damage"],
			"pros": "+3 регенерации ХП/сек, +15 макс. ХП, +12% урона", "cons": "-15% Спор",
			"limit": 2, "mods": {"regen": 3.0, "max_hp": 15.0, "dmg_mult": 0.12, "harvest_mult": -0.15},
		},
	]
	for cfg: Dictionary in raw:
		var it: ItemDef = ItemDef.new()
		it.id = String(cfg["id"])
		it.display_name = String(cfg["name"])
		it.icon = String(cfg["icon"])
		it.icon_path = "res://assets/items/item_%s.png" % it.id
		it.rarity = String(cfg["rarity"])
		it.base_price = int(cfg["price"])
		it.tags = PackedStringArray(cfg["tags"])
		it.pros_text = String(cfg["pros"])
		it.cons_text = String(cfg["cons"])
		it.stack_limit = int(cfg["limit"])
		it.mods = cfg["mods"] as Dictionary
		items.append(it)
		items_by_id[it.id] = it


func _init_passives() -> void:
	# Kept minimal for legacy compatibility; Level-Up now uses ShopSystem.generate_level_up_choices()
	pass


func _init_enemies() -> void:
	var raw: Array[Dictionary] = [
		{
			"id": "swarm", "name": "Бегун", "sprite": "res://assets/sprites/enemy_swarm.png",
			"radius_3d": 0.48, "speed_3d": 2.32, "hp": 26.0, "damage": 10.0, "knock_resist": 0.08,
			"xp": 2, "gold": 2, "color": "#a6ff66", "glow": "#82cc50",
			"w": 1.34, "h": 1.42, "shadow": 0.54, "tilt": -0.26,
		},
		{
			"id": "tank", "name": "Щитоносец", "sprite": "res://assets/sprites/enemy_tank.png",
			"radius_3d": 0.78, "speed_3d": 1.40, "hp": 125.0, "damage": 16.0, "knock_resist": 0.58,
			"xp": 5, "gold": 5, "color": "#84cc16", "glow": "#65a30d",
			"w": 2.15, "h": 2.20, "shadow": 0.92, "tilt": -0.26,
		},
		{
			"id": "charger", "name": "Таран", "sprite": "res://assets/sprites/enemy_charger.png",
			"radius_3d": 0.62, "speed_3d": 1.98, "hp": 92.0, "damage": 20.0, "knock_resist": 0.45,
			"xp": 3, "gold": 3, "color": "#f97316", "glow": "#d97706",
			"w": 1.82, "h": 1.88, "shadow": 0.74, "tilt": -0.26,
		},
		{
			"id": "shooter", "name": "Культист", "sprite": "res://assets/sprites/enemy_shooter.png",
			"radius_3d": 0.56, "speed_3d": 1.75, "hp": 68.0, "damage": 14.0, "knock_resist": 0.30,
			"xp": 3, "gold": 3, "color": "#ec4899", "glow": "#c026d3",
			"w": 1.66, "h": 2.08, "shadow": 0.65, "tilt": -0.26,
		},
		{
			"id": "boss", "name": "КОРОЛЬ ГНИЛИ", "sprite": "res://assets/sprites/enemy_boss.png",
			"radius_3d": 1.45, "speed_3d": 2.40, "hp": 5400.0, "damage": 26.0, "knock_resist": 0.94,
			"xp": 40, "gold": 40, "color": "#be123c", "glow": "#e11d48",
			"w": 3.95, "h": 4.20, "shadow": 1.85, "tilt": -0.22,
		},
	]
	for item: Dictionary in raw:
		var e: EnemyDef = EnemyDef.new()
		e.id = String(item["id"])
		e.display_name = String(item["name"])
		e.sprite_path = String(item["sprite"])
		e.radius_3d = float(item["radius_3d"])
		e.speed_3d = float(item["speed_3d"])
		e.hp = float(item["hp"])
		e.damage = float(item["damage"])
		e.knock_resist = float(item["knock_resist"])
		e.xp = int(item["xp"])
		e.gold = int(item["gold"])
		e.color = Color.html(String(item["color"]))
		e.glow_color = Color.html(String(item["glow"]))
		e.standee_width = float(item["w"])
		e.standee_height = float(item["h"])
		e.shadow_scale = float(item["shadow"])
		e.tilt_x = float(item["tilt"])
		enemies[e.id] = e


func _init_biomes() -> void:
	# Slightly calmer, darker floor tints for stronger visual priority of threats & enemies
	var raw: Array[Dictionary] = [
		{
			"idx": 1, "bg": "#150708", "fog": "#1e090a", "fog_d": 0.036,
			"floor": "#3d5928", "wall": "#8c412b", "prop": "#557a34",
			"sky": "#cbe0ba", "ground": "#1c0d11", "pl": "#ffe4a8", "a": "#84cc3b", "b": "#d96a2b",
		},
		{
			"idx": 2, "bg": "#060b20", "fog": "#0a1230", "fog_d": 0.036,
			"floor": "#213f7d", "wall": "#1d3575", "prop": "#2d7bb3",
			"sky": "#8dd6e6", "ground": "#0b112e", "pl": "#80fff2", "a": "#24cccc", "b": "#6a75d9",
		},
		{
			"idx": 3, "bg": "#11081c", "fog": "#190d29", "fog_d": 0.036,
			"floor": "#6b4f3b", "wall": "#573c6b", "prop": "#6e5087",
			"sky": "#e6cda3", "ground": "#180d26", "pl": "#ffe082", "a": "#d9bb36", "b": "#a16bd6",
		},
		{
			"idx": 4, "bg": "#160410", "fog": "#210619", "fog_d": 0.034,
			"floor": "#63244a", "wall": "#801e45", "prop": "#9c4283",
			"sky": "#e6afd4", "ground": "#1c0515", "pl": "#ff94d6", "a": "#d9458e", "b": "#c462d4",
		},
	]
	for item: Dictionary in raw:
		var b: BiomeDef = BiomeDef.new()
		b.room_index = int(item["idx"])
		b.bg = Color.html(String(item["bg"]))
		b.fog = Color.html(String(item["fog"]))
		b.fog_density = float(item["fog_d"])
		b.floor_tint = Color.html(String(item["floor"]))
		b.wall_tint = Color.html(String(item["wall"]))
		b.prop_tint = Color.html(String(item["prop"]))
		b.hemi_sky = Color.html(String(item["sky"]))
		b.hemi_ground = Color.html(String(item["ground"]))
		b.player_light = Color.html(String(item["pl"]))
		b.accent_a = Color.html(String(item["a"]))
		b.accent_b = Color.html(String(item["b"]))
		biomes[b.room_index] = b


func _init_forks() -> void:
	# Kept intact in data for future revisit (hidden during pure wave -> shop cycle)
	var raw_room: Array[Dictionary] = [
		{
			"id": "elite", "name": "Элитная Засада", "icon": "💀", "rarity": "rare", "tag": "РИСК / ЛУТ",
			"desc": "Враги сильнее (+35% ХП, больше элит), но +65% Спор.",
			"mod": {"hp_mult": 1.35, "gold_mult": 1.65, "barrel_rate": 1.1, "label": "Элитный коридор"},
		},
		{
			"id": "barrels", "name": "Пороховой Склад", "icon": "🧨", "rarity": "common", "tag": "СОБЫТИЕ",
			"desc": "Вдвое больше взрывных бочек в коридоре и +25% Спор.",
			"mod": {"hp_mult": 1.0, "gold_mult": 1.25, "barrel_rate": 2.2, "label": "Пороховой склад"},
		},
	]
	for item: Dictionary in raw_room:
		room_forks.append(_make_fork(item))


func _make_fork(item: Dictionary) -> ForkDef:
	var f: ForkDef = ForkDef.new()
	f.id = String(item["id"])
	f.display_name = String(item["name"])
	f.icon = String(item["icon"])
	f.rarity = String(item["rarity"])
	f.tag = String(item["tag"])
	f.desc = String(item["desc"])
	f.mod = item["mod"] as Dictionary
	return f


func _init_gate_upgrades() -> void:
	# Kept intact for future revisit (currently hidden)
	var raw: Array[Dictionary] = [
		{"id": "dmg", "title": "УРОН", "sub": "СТРЕЛЯЙ ДЛЯ ПРОКАЧКИ", "unit": "%", "start": 6, "neg": -8, "step": 2, "max": 36, "color": "#ff6b2b"},
		{"id": "spd", "title": "ТЕМП", "sub": "СТРЕЛЯЙ ДЛЯ ПРОКАЧКИ", "unit": "%", "start": 6, "neg": -6, "step": 2, "max": 34, "color": "#00f5d4"},
		{"id": "heal", "title": "ЛЕЧЕНИЕ", "sub": "ВОССТАНОВЛЕНИЕ ХП", "unit": " ХП", "start": 14, "neg": -10, "step": 3, "max": 55, "color": "#39ff14"},
	]
	for item: Dictionary in raw:
		var g: GateUpgradeDef = GateUpgradeDef.new()
		g.id = String(item["id"])
		g.title = String(item["title"])
		g.sub = String(item["sub"])
		g.unit = String(item["unit"])
		g.start_val = int(item["start"])
		g.neg_start = int(item["neg"])
		g.step = int(item["step"])
		g.max_val = int(item["max"])
		g.color = Color.html(String(item["color"]))
		gate_upgrades.append(g)
