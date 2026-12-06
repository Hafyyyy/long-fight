class_name EnemySystem
extends RefCounted

const MAX_SPORES_ON_FLOOR: int = 36
const MERGE_INTERVAL: float = 0.28
const MERGE_RADIUS_SMALL: float = 1.30
const MERGE_RADIUS_MED: float = 1.55
## Shooters alive at once; extra shooter spawns become swarms (shooter bullets were
## 64% of all damage taken: stacked shooters made late waves a bullet wall).
const MAX_SHOOTERS: int = 4
## Breach damage share by type. A charger that was dodged and ran past should not
## also punish the player at full strength.
const BREACH_MULT: Dictionary = {"swarm": 0.65, "tank": 0.65, "charger": 0.2, "shooter": 0.65}

var ctx: Node = null
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _merge_timer: float = 0.28


func _init(main_ctx: Node) -> void:
	ctx = main_ctx
	rng.randomize()


func spawn_enemy(
	type_id: String,
	lane_x: float = NAN,
	z_pos: float = NAN,
	extra_hp_mult: float = 1.0,
	force_elite: bool = false
) -> void:
	if type_id == "shooter":
		var alive: int = 0
		for oe: CombatState.EnemyEntity in ctx.enemies:
			if oe.id == "shooter" and oe.hp > 0.0:
				alive += 1
		if alive >= MAX_SHOOTERS:
			type_id = "swarm"
	var def: EnemyDef = GameData.get_enemy_def(type_id)
	var room: CombatState.RoomState = ctx.room
	var w: int = room.index
	# Smooth 10-wave HP curve; the quadratic part is gentler so waves 6–9 stop
	# outgrowing a normal build (was 0.045: wave 8 enemies had 5.2x base HP).
	var wf: float = float(w - 1)
	var wave_scale: float = 1.0 + wf * 0.28 + wf * wf * 0.032
	var progress_pct: float = 0.5 if room.is_boss else clampf(room.elapsed / maxf(1.0, room.duration), 0.0, 1.0)
	var time_scale: float = 1.0 + progress_pct * 0.18

	var elite_chance: float = 0.0
	if not room.is_boss and w >= 5:
		elite_chance = 0.04 + float(w - 5) * 0.025 + room.elite_chance_bonus

	var is_elite: bool = force_elite or (type_id != "boss" and rng.randf() < elite_chance)
	var elite_mult: float = 1.85 if is_elite else 1.0

	var hp: float = roundf(def.hp * wave_scale * time_scale * room.hp_mult * extra_hp_mult * elite_mult)
	var lanes: PackedFloat32Array = ctx.arena.lanes
	var x: float = lanes[rng.randi_range(0, lanes.size() - 1)] if is_nan(lane_x) else lane_x
	var z: float = CorridorArena.SPAWN_Z + 1.0 if is_nan(z_pos) else z_pos
	# jitter so a formation arrives as a ragged crowd, not a parade line
	if type_id != "boss":
		x += rng.randf_range(-0.35, 0.35)
		z += rng.randf_range(-1.6, 0.4)

	var mesh: Node3D = null
	if not ctx.sim_mode:
		mesh = ctx.factory.build_enemy_mesh(type_id, is_elite)
		mesh.position = Vector3(x, 0.0, z)
		ctx.dynamic_root.add_child(mesh)

	var e: CombatState.EnemyEntity = CombatState.EnemyEntity.new()
	e.id = type_id
	e.display_name = def.display_name
	e.mesh = mesh
	e.x = x
	e.z = z
	e.radius = def.radius_3d * (1.16 if is_elite else 1.0)
	e.base_scale = 1.22 if is_elite else 1.0
	e.hp = hp
	e.max_hp = hp
	e.speed = def.speed_3d * (1.0 + wf * 0.055) * (1.08 if is_elite else 1.0)
	e.damage = roundf(def.damage * (1.0 + wf * 0.10) * (1.25 if is_elite else 1.0))
	e.knock_resist = minf(0.90, def.knock_resist + wf * 0.03 + (0.14 if is_elite else 0.0))
	e.spore_value = maxi(1, roundi(float(def.gold) * (2.0 if is_elite else 1.0)))
	e.color = Color.html("#facc15") if is_elite else def.color
	e.hop_phase = rng.randf_range(0.0, TAU)
	e.ai_state = "march"
	e.ai_timer = rng.randf_range(0.9, 1.8)
	e.is_elite = is_elite
	e.is_boss = false
	ctx.enemies.append(e)


func spawn_pinata_mushroom() -> void:
	var start_side: float = -1.0 if rng.randf() < 0.5 else 1.0
	var wx: float = ctx.arena.wall_x
	var x: float = start_side * (wx - 1.05)
	var z: float = -16.8
	var mesh: Node3D = null
	if not ctx.sim_mode:
		mesh = ctx.factory.build_pinata_mesh()
		mesh.position = Vector3(x, 0.0, z)
		ctx.dynamic_root.add_child(mesh)

	var wf: float = float(ctx.room.index - 1)
	var hp: float = roundf(95.0 * (1.0 + wf * 0.55 + wf * wf * 0.14))
	var e: CombatState.EnemyEntity = CombatState.EnemyEntity.new()
	e.id = "swarm"
	e.is_pinata = true
	e.is_elite = true
	e.mesh = mesh
	e.x = x
	e.z = z
	e.vx = -start_side * 4.0
	e.radius = 0.68
	e.base_scale = 1.15
	e.hp = hp
	e.max_hp = hp
	e.speed = 2.65
	e.damage = 0.0
	e.knock_resist = 0.55
	e.spore_value = 12 + ctx.room.index * 2
	e.color = Color.html("#ffd700")
	e.ai_state = "pinata"
	e.pinata_dir = -start_side
	ctx.enemies.append(e)
	ctx.show_banner("ЗОЛОТОЙ ГРИБ! УСПЕЙ РАЗБИТЬ!", 1.7, 1)


func spawn_corridor_formation() -> void:
	var room: CombatState.RoomState = ctx.room
	room.wave_count += 1
	var w: int = room.index
	var roll: float = rng.randf()
	var lanes: Array[float] = []
	for lx: float in ctx.arena.lanes:
		lanes.append(lx)
	var sz: float = CorridorArena.SPAWN_Z

	match w:
		1:
			# Wave 1 (20s): Swarms only — crisp warm-up
			var picks: Array[float] = _shuffled_lanes(lanes)
			var cnt: int = rng.randi_range(2, 4)
			for i: int in range(cnt):
				spawn_enemy("swarm", picks[i] + rng.randf_range(-0.15, 0.15), sz + rng.randf_range(-0.5, 0.5))
		2:
			# Wave 2 (25s): Denser Swarms
			var picks: Array[float] = _shuffled_lanes(lanes)
			var cnt: int = rng.randi_range(3, 5)
			for i: int in range(cnt):
				spawn_enemy("swarm", picks[i] + rng.randf_range(-0.18, 0.18), sz + rng.randf_range(-0.9, 0.6))
		3:
			# Wave 3 (30s): Swarms + first Cultist Shooters
			if roll < 0.55:
				var picks: Array[float] = _shuffled_lanes(lanes)
				for i: int in range(4):
					spawn_enemy("swarm", picks[i], sz + rng.randf_range(-0.7, 0.5))
			else:
				spawn_enemy("shooter", lanes[1], sz - 1.4)
				spawn_enemy("shooter", lanes[3], sz - 1.4)
				spawn_enemy("swarm", lanes[0], sz)
				spawn_enemy("swarm", lanes[2], sz)
				spawn_enemy("swarm", lanes[4], sz)
		4:
			# Wave 4 (35s): Swarms + Shooters + first Chargers
			if roll < 0.42:
				var picks: Array[float] = _shuffled_lanes(lanes)
				spawn_enemy("charger", picks[0], sz)
				spawn_enemy("swarm", picks[1], sz - 0.8)
				spawn_enemy("swarm", picks[2], sz - 0.8)
				spawn_enemy("swarm", picks[3], sz - 1.4)
			elif roll < 0.72:
				spawn_enemy("shooter", lanes[0], sz - 1.6)
				spawn_enemy("shooter", lanes[4], sz - 1.6)
				spawn_enemy("swarm", lanes[1], sz)
				spawn_enemy("swarm", lanes[2], sz)
				spawn_enemy("swarm", lanes[3], sz)
			else:
				for lx: float in lanes:
					spawn_enemy("swarm", lx, sz + rng.randf_range(-0.6, 0.6))
		5:
			# Wave 5 (40s -> 30s): Smooth Tank introduction — 1 Tank at a time + escorts (no double-Tank wall!)
			if roll < 0.42:
				spawn_enemy("tank", lanes[rng.randi_range(1, 3)], sz)
				spawn_enemy("swarm", lanes[0], sz - 1.2)
				spawn_enemy("swarm", lanes[4], sz - 1.2)
				spawn_enemy("swarm", lanes[2], sz - 2.0)
			elif roll < 0.72:
				spawn_enemy("tank", lanes[2], sz)
				spawn_enemy("shooter", lanes[0], sz - 2.2)
				spawn_enemy("shooter", lanes[4], sz - 2.2)
			else:
				var picks: Array[float] = _shuffled_lanes(lanes)
				spawn_enemy("charger", picks[0], sz)
				spawn_enemy("swarm", picks[1], sz - 1.0)
				spawn_enemy("swarm", picks[2], sz - 1.0)
				spawn_enemy("shooter", picks[3], sz - 2.2)
		6:
			# Wave 6 (45s): Full mix of all 4 archetypes
			if roll < 0.35:
				spawn_enemy("tank", lanes[1], sz)
				spawn_enemy("tank", lanes[3], sz)
				spawn_enemy("shooter", lanes[0], sz - 2.0)
				spawn_enemy("shooter", lanes[4], sz - 2.0)
			elif roll < 0.68:
				var picks: Array[float] = _shuffled_lanes(lanes)
				spawn_enemy("charger", picks[0], sz)
				spawn_enemy("charger", picks[1], sz)
				spawn_enemy("swarm", picks[2], sz - 0.8)
				spawn_enemy("swarm", picks[3], sz - 0.8)
				spawn_enemy("shooter", picks[4], sz - 2.0)
			else:
				for idx: int in range(lanes.size()):
					spawn_enemy("swarm", lanes[idx], sz if idx % 2 == 0 else sz - 1.5)
				spawn_enemy("tank", lanes[2], sz - 2.4)
		7:
			# Wave 7 (50s): HORDE WAVE — tons of Swarms + Shooters (juicy spore farm!)
			if roll < 0.68:
				for idx: int in range(lanes.size()):
					spawn_enemy("swarm", lanes[idx] + rng.randf_range(-0.18, 0.18), sz + rng.randf_range(-0.5, 0.5))
				var picks: Array[float] = _shuffled_lanes(lanes)
				for i: int in range(3):
					spawn_enemy("swarm", picks[i], sz - 2.0 + rng.randf_range(-0.4, 0.4))
			else:
				spawn_enemy("shooter", lanes[0], sz - 1.8)
				spawn_enemy("shooter", lanes[2], sz - 1.8)
				spawn_enemy("shooter", lanes[4], sz - 1.8)
				for lx: float in lanes:
					spawn_enemy("swarm", lx, sz)
		8:
			# Wave 8 (55s): Heavy wave — Tanks + Chargers + Shooters
			# (was 3 tanks + 2 shooters / 3 chargers + tank: 46% of runs died here)
			if roll < 0.42:
				spawn_enemy("tank", lanes[1], sz)
				spawn_enemy("tank", lanes[3], sz)
				spawn_enemy("swarm", lanes[2], sz - 1.0)
				spawn_enemy("shooter", lanes[0], sz - 2.3)
				spawn_enemy("shooter", lanes[4], sz - 2.3)
			elif roll < 0.74:
				var picks: Array[float] = _shuffled_lanes(lanes)
				spawn_enemy("charger", picks[0], sz)
				spawn_enemy("charger", picks[1], sz - 1.2)
				spawn_enemy("tank", picks[2], sz - 1.8)
				spawn_enemy("swarm", picks[3], sz - 0.8)
			else:
				spawn_enemy("tank", lanes[2], sz)
				for lx: float in lanes:
					spawn_enemy("swarm", lx, sz - 1.8)
		_:
			# Wave 9 (60s): Maximum pre-boss onslaught
			if roll < 0.36:
				for lx: float in lanes:
					spawn_enemy("swarm", lx, sz + rng.randf_range(-0.4, 0.4))
				spawn_enemy("shooter", lanes[1], sz - 2.2)
				spawn_enemy("shooter", lanes[3], sz - 2.2)
				spawn_enemy("tank", lanes[2], sz - 1.4)
			elif roll < 0.68:
				spawn_enemy("tank", lanes[1], sz)
				spawn_enemy("tank", lanes[3], sz)
				spawn_enemy("charger", lanes[0], sz - 1.6)
				spawn_enemy("charger", lanes[4], sz - 1.6)
			else:
				var picks: Array[float] = _shuffled_lanes(lanes)
				spawn_enemy("charger", picks[0], sz)
				spawn_enemy("swarm", picks[1], sz)
				spawn_enemy("shooter", lanes[0], sz - 2.2)
				spawn_enemy("shooter", lanes[4], sz - 2.2)


func _shuffled_lanes(lanes: Array[float]) -> Array[float]:
	var copy: Array[float] = lanes.duplicate()
	for i: int in range(copy.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: float = copy[i]
		copy[i] = copy[j]
		copy[j] = tmp
	return copy


func spawn_boss() -> void:
	var def: EnemyDef = GameData.get_enemy_def("boss")
	var mesh: Node3D = null
	if not ctx.sim_mode:
		mesh = ctx.factory.build_enemy_mesh("boss", false)
		mesh.position = Vector3(0.0, 0.0, CorridorArena.SPAWN_Z - 1.0)
		ctx.dynamic_root.add_child(mesh)

	var boss_hp: float = roundf(def.hp + float(ctx.player.level) * 380.0)
	var e: CombatState.EnemyEntity = CombatState.EnemyEntity.new()
	e.id = "boss"
	e.display_name = def.display_name
	e.mesh = mesh
	e.x = 0.0
	e.z = CorridorArena.SPAWN_Z - 1.0
	e.radius = 1.45
	e.base_scale = 1.0
	e.hp = boss_hp
	e.max_hp = boss_hp
	e.speed = 2.35
	e.damage = def.damage
	e.knock_resist = def.knock_resist
	e.spore_value = def.gold
	e.color = def.color
	e.is_boss = true
	e.ai_state = "enter"
	e.ai_timer = 1.0
	ctx.enemies.append(e)
	if not ctx.sim_mode:
		EventBus.boss_bar_updated.emit(true, def.display_name, 1.0)


func spawn_barrel(x: float = NAN, z: float = NAN) -> void:
	var lanes: PackedFloat32Array = ctx.arena.lanes
	var bx: float = lanes[rng.randi_range(0, lanes.size() - 1)] if is_nan(x) else x
	var bz: float = CorridorArena.SPAWN_Z + 1.0 if is_nan(z) else z
	var mesh: Node3D = null
	if not ctx.sim_mode:
		mesh = ctx.factory.build_barrel_mesh()
		mesh.position = Vector3(bx, 0.0, bz)
		ctx.dynamic_root.add_child(mesh)

	var b: CombatState.BarrelEntity = CombatState.BarrelEntity.new()
	b.mesh = mesh
	b.x = bx
	b.z = bz
	b.radius = 0.56
	b.hp = 26.0
	ctx.barrels.append(b)


func explode_barrel(b: CombatState.BarrelEntity) -> void:
	if not ctx.sim_mode:
		AudioManager.play_explosion()
		ctx.hit_stop_timer = maxf(ctx.hit_stop_timer, 0.025)
		ctx.add_shake(0.28, 0.18)
	var radius: float = 3.2
	var dmg: float = roundf((52.0 + float(ctx.room.index) * 18.0) * (1.0 + (ctx.player.dmg_mult - 1.0) * 0.55))

	ctx.spawn_particles_3d(b.x, 0.5, b.z, 10, Color.html("#ff9b38"), 6.8, false)
	ctx.spawn_shockwave(b.x, 0.12, b.z, Color.html("#ff7b3b"), radius * 1.65, 0.26, false)

	for i: int in range(ctx.enemies.size() - 1, -1, -1):
		var e: CombatState.EnemyEntity = ctx.enemies[i]
		if Vector2(e.x - b.x, e.z - b.z).length() <= radius + e.radius:
			var ang: float = atan2(e.z - b.z, e.x - b.x)
			ctx.damage_enemy(e, dmg, true, cos(ang) * 8.5, sin(ang) * 8.5 - 3.5, Color.html("#ff9248"), {"weapon_id": "barrel"})

	for other: CombatState.BarrelEntity in ctx.barrels:
		if other != b and other.hp > 0.0 and Vector2(other.x - b.x, other.z - b.z).length() < radius + 0.5:
			other.hp = 0.0


func spawn_enemy_bullet(x: float, z: float, vx: float, vz: float, damage: float, color: Color, bounces: int = 0, source: String = "enemy_bullet") -> void:
	var mesh: Node3D = null
	if not ctx.sim_mode:
		mesh = ctx.factory.build_enemy_bullet_mesh(color)
		mesh.position = Vector3(x, 0.88, z) # Priority 1: higher Y than player bullets & floor loot
		ctx.dynamic_root.add_child(mesh)

	var eb: CombatState.EnemyBulletEntity = CombatState.EnemyBulletEntity.new()
	eb.mesh = mesh
	eb.x = x
	eb.z = z
	eb.vx = vx
	eb.vz = vz
	eb.damage = damage
	eb.bounces = bounces
	eb.life = 4.5
	eb.source = source
	ctx.enemy_bullets.append(eb)


# =========================================================================
# UNIFIED SPORE & HEAL PICKUPS (3 tiers: 1..4 / 5..24 / 25+ with stacking)
# =========================================================================
static func tier_for_spore_value(val: int) -> int:
	if val >= 25:
		return 3
	if val >= 5:
		return 2
	return 1


func spawn_spore_pickup(x: float, z: float, value: int) -> void:
	var val: int = maxi(1, value)
	var tier: int = tier_for_spore_value(val)
	var variant: int = rng.randi_range(0, 3)
	var mesh: Node3D = null
	if not ctx.sim_mode:
		mesh = ctx.factory.build_spore_pickup_mesh(tier, variant)
		mesh.position = Vector3(x, 0.12, z)
		ctx.dynamic_root.add_child(mesh)

	var p: CombatState.PickupEntity = CombatState.PickupEntity.new()
	p.type = "spore"
	p.tier = tier
	p.variant = variant
	p.mesh = mesh
	p.x = x
	p.z = z
	p.vx = rng.randf_range(-1.9, 1.9)
	p.vz = rng.randf_range(-1.5, 1.1)
	p.pop_timer = 0.22
	p.value = val
	p.radius = 0.30 if tier == 1 else (0.38 if tier == 2 else 0.46)
	p.bob_phase = rng.randf_range(0.0, TAU)
	ctx.pickups.append(p)


func spawn_heal_pickup(x: float, z: float, heal_amount: int) -> void:
	var mesh: Node3D = null
	if not ctx.sim_mode:
		mesh = ctx.factory.build_heal_pickup_mesh()
		mesh.position = Vector3(x, 0.14, z)
		ctx.dynamic_root.add_child(mesh)

	var p: CombatState.PickupEntity = CombatState.PickupEntity.new()
	p.type = "heal"
	p.tier = 2
	p.mesh = mesh
	p.x = x
	p.z = z
	p.vx = rng.randf_range(-1.4, 1.4)
	p.vz = rng.randf_range(-1.0, 0.8)
	p.pop_timer = 0.24
	p.value = maxi(10, heal_amount)
	p.radius = 0.40
	p.bob_phase = rng.randf_range(0.0, TAU)
	ctx.pickups.append(p)


func _rebuild_pickup_mesh_if_tier_changed(p: CombatState.PickupEntity) -> void:
	var new_tier: int = tier_for_spore_value(p.value)
	if new_tier == p.tier:
		return
	p.tier = new_tier
	p.radius = 0.30 if new_tier == 1 else (0.38 if new_tier == 2 else 0.46)
	if ctx.sim_mode:
		return
	if is_instance_valid(p.mesh):
		p.mesh.queue_free()
	p.mesh = ctx.factory.build_spore_pickup_mesh(p.tier, p.variant)
	p.mesh.position = Vector3(p.x, 0.12, p.z)
	p.mesh.scale = Vector3.ONE * 1.25 # Quick pop feedback on upgrade!
	ctx.dynamic_root.add_child(p.mesh)


func _cluster_spores() -> void:
	# 1) Local clustering: >=5 small spores (or value sum >=5) -> Tier 2; >=5 med (or sum >=25) -> Tier 3
	var candidates: Array[CombatState.PickupEntity] = []
	for p: CombatState.PickupEntity in ctx.pickups:
		if p.type == "spore" and not p.magnetized and not p.merging and p.pop_timer <= 0.0:
			candidates.append(p)

	if candidates.size() >= 5:
		var visited: Dictionary = {}
		for anchor: CombatState.PickupEntity in candidates:
			if visited.has(anchor) or anchor.tier >= 3:
				continue
			var rad: float = MERGE_RADIUS_SMALL if anchor.tier == 1 else MERGE_RADIUS_MED
			var group: Array[CombatState.PickupEntity] = [anchor]
			var sum_val: int = anchor.value
			for other: CombatState.PickupEntity in candidates:
				if other == anchor or visited.has(other) or other.tier != anchor.tier:
					continue
				if Vector2(other.x - anchor.x, other.z - anchor.z).length() <= rad:
					group.append(other)
					sum_val += other.value
			var need_val: int = 5 if anchor.tier == 1 else 25
			if group.size() >= 3 and sum_val >= need_val:
				visited[anchor] = true
				for m_idx: int in range(1, group.size()):
					var m: CombatState.PickupEntity = group[m_idx]
					visited[m] = true
					m.merging = true
					m.merge_target = anchor
					m.merge_timer = 0.14

	# 2) Hard floor density cap (~36 spores max) — merge nearest upper-corridor spores preserving 100% value
	var spore_list: Array[CombatState.PickupEntity] = []
	for p: CombatState.PickupEntity in ctx.pickups:
		if p.type == "spore" and not p.magnetized and not p.merging:
			spore_list.append(p)
	if spore_list.size() > MAX_SPORES_ON_FLOOR:
		# Sort farthest (lowest z, highest up corridor) first so merges happen cleanly away from player
		spore_list.sort_custom(func(a: CombatState.PickupEntity, b: CombatState.PickupEntity) -> bool: return a.z < b.z)
		var excess: int = spore_list.size() - MAX_SPORES_ON_FLOOR
		var used: Dictionary = {}
		for k: int in range(spore_list.size()):
			if excess <= 0:
				break
			var src: CombatState.PickupEntity = spore_list[k]
			if used.has(src):
				continue
			var best_dst: CombatState.PickupEntity = null
			var best_d: float = 4.0
			for j: int in range(k + 1, mini(k + 14, spore_list.size())):
				var cand: CombatState.PickupEntity = spore_list[j]
				if used.has(cand):
					continue
				var d: float = Vector2(cand.x - src.x, cand.z - src.z).length()
				if d < best_d:
					best_d = d
					best_dst = cand
			if best_dst != null:
				used[src] = true
				src.merging = true
				src.merge_target = best_dst
				src.merge_timer = 0.12
				excess -= 1


func _create_telegraph_beam(e: CombatState.EnemyEntity, width: float) -> void:
	if ctx.sim_mode:
		return
	if is_instance_valid(e.telegraph_mesh):
		e.telegraph_mesh.queue_free()
	var length: float = 24.0
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(width, length)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.14, 0.30, 0.52)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.disable_fog = true

	var beam: MeshInstance3D = MeshInstance3D.new()
	beam.mesh = plane
	beam.material_override = mat
	beam.rotation.y = atan2(e.charge_dx, e.charge_dz)
	beam.position = Vector3(e.x + e.charge_dx * (length * 0.5), 0.06, e.z + e.charge_dz * (length * 0.5))
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ctx.dynamic_root.add_child(beam)
	e.telegraph_mesh = beam


func update_spawner(dt: float) -> void:
	var room: CombatState.RoomState = ctx.room
	if room.is_boss:
		return

	room.elapsed += dt
	var pct: float = clampf(room.elapsed / maxf(1.0, room.duration), 0.0, 1.0)
	var time_left: float = maxf(0.0, room.duration - room.elapsed)
	if not ctx.sim_mode:
		EventBus.wave_timer_updated.emit(time_left, pct, false)

	room.barrel_timer -= dt * room.barrel_rate
	if room.barrel_timer <= 0.0 and room.elapsed < room.duration - 3.0:
		room.barrel_timer = rng.randf_range(6.0, 9.0)
		if ctx.barrels.size() < 2:
			spawn_barrel()

	if not room.clearing and room.index >= 2 and room.elapsed < room.duration - 6.0:
		ctx.pinata_timer -= dt
		if ctx.pinata_timer <= 0.0:
			spawn_pinata_mushroom()
			ctx.pinata_timer = 999.0 # At most 1 Golden Piñata per wave

	if room.elapsed < room.duration:
		room.wave_timer -= dt
		if room.wave_timer <= 0.0:
			spawn_corridor_formation()
			var base_cadence: float = 2.38 - float(room.index - 1) * 0.16 - pct * 0.30
			if room.index == 7: # Horde wave spawns fast & furious!
				base_cadence *= 0.70
			elif room.index >= 8: # heavy formations need a beat to be cleared
				base_cadence *= 1.12
			room.wave_timer = maxf(0.80, base_cadence)
	else:
		# Strict Brotato-style wave timer end: immediately clear wave & trigger vacuum!
		ctx.on_wave_timer_finished()


func update_barrels(dt: float) -> void:
	for i: int in range(ctx.barrels.size() - 1, -1, -1):
		var b: CombatState.BarrelEntity = ctx.barrels[i]
		b.z += (0.5 if ctx.room.is_boss else 1.35) * dt
		if is_instance_valid(b.mesh):
			b.mesh.position = Vector3(b.x, 0.0, b.z)
		if b.hit_flash > 0.0:
			b.hit_flash -= dt
			if not ctx.sim_mode:
				ctx.factory.set_standee_flash(b.mesh, "hit" if b.hit_flash > 0.0 else "normal")
		if b.hp <= 0.0:
			if is_instance_valid(b.mesh):
				b.mesh.queue_free()
			explode_barrel(b)
			ctx.barrels.remove_at(i)
		elif b.z > CorridorArena.BREACH_Z + 1.5:
			if is_instance_valid(b.mesh):
				b.mesh.queue_free()
			ctx.barrels.remove_at(i)


func update_enemy_bullets(dt: float) -> void:
	var player: CombatState.PlayerState = ctx.player
	var wx: float = ctx.arena.wall_x
	for i: int in range(ctx.enemy_bullets.size() - 1, -1, -1):
		var eb: CombatState.EnemyBulletEntity = ctx.enemy_bullets[i]
		eb.x += eb.vx * dt
		eb.z += eb.vz * dt
		eb.life -= dt

		if eb.bounces > 0:
			if eb.x - eb.radius < -wx:
				eb.x = -wx + eb.radius
				eb.vx = absf(eb.vx)
				eb.bounces -= 1
				if not ctx.sim_mode:
					AudioManager.play_bounce()
			elif eb.x + eb.radius > wx:
				eb.x = wx - eb.radius
				eb.vx = -absf(eb.vx)
				eb.bounces -= 1
				if not ctx.sim_mode:
					AudioManager.play_bounce()

		if is_instance_valid(eb.mesh):
			eb.mesh.position = Vector3(eb.x, 0.88, eb.z)
			eb.mesh.rotation.y += dt * 7.5
			eb.mesh.rotation.x += dt * 4.5

		if Vector2(eb.x - player.x, eb.z - player.z).length() < eb.radius + player.radius - 0.08:
			ctx.hurt_player(roundi(eb.damage), eb.source)
			if is_instance_valid(eb.mesh):
				eb.mesh.queue_free()
			ctx.enemy_bullets.remove_at(i)
			continue

		if eb.life <= 0.0 or eb.z > 12.0 or eb.z < -25.0:
			if is_instance_valid(eb.mesh):
				eb.mesh.queue_free()
			ctx.enemy_bullets.remove_at(i)


func update_enemies(dt: float) -> void:
	var player: CombatState.PlayerState = ctx.player
	var wx: float = ctx.arena.wall_x

	for i: int in range(ctx.enemies.size() - 1, -1, -1):
		var e: CombatState.EnemyEntity = ctx.enemies[i]
		if e.hp <= 0.0:
			_cleanup_enemy_meshes(e)
			ctx.enemies.remove_at(i)
			continue

		if e.hit_flash > 0.0:
			e.hit_flash -= dt
			if e.hit_flash <= 0.0 and not ctx.sim_mode:
				ctx.factory.set_standee_flash(e.mesh, "slow" if e.slow_timer > 0.0 else "normal")
		if e.squash > 0.0:
			e.squash = maxf(0.0, e.squash - dt * 2.4)
		if absf(e.hit_tilt_x) > 0.002:
			e.hit_tilt_x = lerpf(e.hit_tilt_x, 0.0, clampf(dt * 10.0, 0.0, 1.0))
		if absf(e.hit_tilt_z) > 0.002:
			e.hit_tilt_z = lerpf(e.hit_tilt_z, 0.0, clampf(dt * 10.0, 0.0, 1.0))
		if e.slow_timer > 0.0:
			e.slow_timer -= dt
			if e.slow_timer <= 0.0:
				e.slow_factor = 1.0
				if e.hit_flash <= 0.0 and not ctx.sim_mode:
					ctx.factory.set_standee_flash(e.mesh, "normal")
		if e.stun_immune > 0.0:
			e.stun_immune = maxf(0.0, e.stun_immune - dt)

		# Knockback decay
		e.x += e.vx * dt
		e.z += e.vz * dt
		var decay: float = pow(0.01, dt)
		e.vx *= decay
		e.vz *= decay

		var is_stunned: bool = e.stun_timer > 0.0
		if is_stunned:
			e.stun_timer = maxf(0.0, e.stun_timer - dt)

		# Enter fast, cross the empty upper half briskly, then normal pace near the hero:
		# the fight happens in the middle of the screen instead of at the top edge.
		var entry_boost: float = 1.0
		if not e.is_boss and not e.is_pinata:
			if e.z < -15.2:
				entry_boost = 2.35
			elif e.z < -8.0 and e.id != "shooter":
				entry_boost = 1.3
		var move_mult: float = 0.0 if is_stunned else (e.slow_factor * ctx.room.enemy_speed_mult * entry_boost)
		e.hop_phase += dt * (11.0 if e.id == "swarm" else 6.5) * move_mult

		if e.is_boss:
			_update_boss(e, dt * move_mult)
		elif e.is_pinata:
			e.z += e.speed * move_mult * dt
			e.x += e.pinata_dir * 4.8 * (1.0 if is_stunned else e.slow_factor) * dt
			if e.x < -wx + 0.85:
				e.x = -wx + 0.85
				e.pinata_dir = 1.0
			if e.x > wx - 0.85:
				e.x = wx - 0.85
				e.pinata_dir = -1.0
		elif e.id == "charger":
			if e.ai_state == "march":
				e.z += e.speed * move_mult * dt
				if e.z > -11.5 and e.z < -2.0:
					e.ai_state = "telegraph"
					e.ai_timer = 0.75
					e.charge_dx = 0.0
					e.charge_dz = 1.0
					_create_telegraph_beam(e, 1.25)
					if not ctx.sim_mode:
						AudioManager.play_dash_telegraph()
			elif e.ai_state == "telegraph":
				e.ai_timer -= dt
				if is_instance_valid(e.telegraph_mesh):
					var tmat: StandardMaterial3D = e.telegraph_mesh.material_override as StandardMaterial3D
					if tmat != null:
						tmat.albedo_color.a = 0.38 + sin(float(Time.get_ticks_msec()) * 0.03) * 0.25
				if e.ai_timer <= 0.0:
					if is_instance_valid(e.telegraph_mesh):
						e.telegraph_mesh.queue_free()
					e.telegraph_mesh = null
					e.ai_state = "charge"
					e.ai_timer = 1.25
			elif e.ai_state == "charge":
				e.z += 14.5 * move_mult * dt
				e.ai_timer -= dt
				if e.ai_timer <= 0.0:
					e.ai_state = "march"
		elif e.id == "shooter":
			var advance: float = e.speed if e.z < -6.0 else e.speed * 0.35
			e.z += advance * move_mult * dt
			e.ai_timer -= dt * (0.0 if is_stunned else e.slow_factor)
			if e.ai_timer <= 0.0 and e.z > -15.8:
				e.ai_timer = maxf(1.9, 2.7 - float(ctx.room.index) * 0.08)
				var ang: float = atan2(player.z - e.z, player.x - e.x)
				var bspd: float = 6.6 + float(ctx.room.index) * 0.14
				spawn_enemy_bullet(e.x, e.z + 0.5, cos(ang) * bspd, sin(ang) * bspd, e.damage * 0.75, Color.html("#ff1e63"), 0, "shooter_bullet")
		else:
			e.z += e.speed * move_mult * dt
			# swarms steer toward the hero from mid-screen, tanks lean in late:
			# staying in one spot is no longer safe
			if e.id == "swarm" and e.z > -11.0:
				e.x += clampf(player.x - e.x, -1.5, 1.5) * dt * move_mult
			elif e.id == "tank" and e.z > -6.0:
				e.x += clampf(player.x - e.x, -0.6, 0.6) * dt * move_mult

		e.x = clampf(e.x, -wx + e.radius, wx - e.radius)

		# Soft separation
		for j: int in range(i - 1, -1, -1):
			var o: CombatState.EnemyEntity = ctx.enemies[j]
			var dx: float = e.x - o.x
			var dz: float = e.z - o.z
			var d: float = Vector2(dx, dz).length()
			var min_d: float = e.radius + o.radius - 0.08
			if d > 0.01 and d < min_d:
				var push: float = (min_d - d) * 0.35
				e.x += (dx / d) * push
				e.z += (dz / d) * push
				o.x -= (dx / d) * push
				o.z -= (dz / d) * push

		if is_instance_valid(e.mesh):
			var hop_y: float = absf(sin(e.hop_phase * 0.5)) * 0.08 if e.is_boss else absf(sin(e.hop_phase)) * 0.14
			e.mesh.position = Vector3(e.x, hop_y, e.z)
			e.mesh.rotation.z = sin(e.hop_phase) * (0.05 if e.is_boss else 0.13) + e.hit_tilt_z
			if e.mesh.has_meta("card_pivot"):
				var pivot: Node3D = e.mesh.get_meta("card_pivot") as Node3D
				var base_tilt: float = float(e.mesh.get_meta("base_tilt_x"))
				pivot.rotation.x = base_tilt - e.squash * 0.42 + e.hit_tilt_x
			var bs: float = e.base_scale
			e.mesh.scale = Vector3((1.0 + e.squash * 0.28) * bs, (1.0 - e.squash * 0.20) * bs, bs)

		if e.is_pinata:
			if e.z > CorridorArena.BREACH_Z:
				_cleanup_enemy_meshes(e)
				ctx.enemies.remove_at(i)
		elif Vector2(e.x - player.x, e.z - player.z).length() < e.radius + player.radius - 0.08:
			var hit_src: String = e.id + ("_charge" if e.ai_state == "charge" else "_contact")
			ctx.hurt_player(roundi(e.damage), hit_src)
		elif not e.is_boss and e.z > CorridorArena.BREACH_Z:
			ctx.hurt_player(maxi(4, roundi(e.damage * float(BREACH_MULT.get(e.id, 0.65)))), e.id + "_breach")
			_cleanup_enemy_meshes(e)
			ctx.enemies.remove_at(i)


func _update_boss(e: CombatState.EnemyEntity, dt: float) -> void:
	var player: CombatState.PlayerState = ctx.player
	var wx: float = ctx.arena.wall_x
	var lanes: PackedFloat32Array = ctx.arena.lanes
	if not ctx.sim_mode:
		EventBus.boss_bar_updated.emit(true, e.display_name, clampf(e.hp / maxf(1.0, e.max_hp), 0.0, 1.0))

	if e.shield_timer > 0.0:
		e.shield_timer = maxf(0.0, e.shield_timer - dt)
		if is_instance_valid(e.shield_mesh):
			e.shield_mesh.position = Vector3(e.x, 0.25, e.z)
			e.shield_mesh.rotation.y += dt * 4.0
		if e.shield_timer <= 0.0 and is_instance_valid(e.shield_mesh):
			e.shield_mesh.queue_free()
			e.shield_mesh = null

	if not e.phase2 and e.hp < e.max_hp * 0.5:
		e.phase2 = true
		e.shield_timer = 1.2
		if not ctx.sim_mode:
			AudioManager.play_boss_roar()
			ctx.add_shake(0.45, 0.40)
			ctx.show_banner("КОРОЛЬ ГНИЛИ В ЯРОСТИ! ФАЗА 2!", 2.0, 3)

			var s_ring: MeshInstance3D = ctx.factory.make_floor_ring(2.05, Color.html("#38bdf8"), 0.80)
			s_ring.position = Vector3(e.x, 0.25, e.z)
			ctx.dynamic_root.add_child(s_ring)
			e.shield_mesh = s_ring
			ctx.spawn_shockwave(e.x, 0.16, e.z, Color.html("#ff1e63"), 6.5, 0.34, false)

		spawn_enemy("charger", lanes[0], e.z + 1.5, 0.7)
		spawn_enemy("charger", lanes[4], e.z + 1.5, 0.7)
		spawn_enemy("shooter", lanes[2], e.z + 2.2, 0.7)

	var spd_mult: float = 1.35 if e.phase2 else 1.0

	if e.ai_state == "enter":
		e.z += 5.8 * dt
		if e.z >= -8.8:
			e.z = -8.8
			e.ai_state = "idle"
			e.ai_timer = 0.85
		return

	if e.ai_state == "idle":
		e.x += clampf(player.x - e.x, -3.5, 3.5) * dt * spd_mult
		e.z += (-8.8 - e.z) * 2.5 * dt
		e.ai_timer -= dt * spd_mult

		if e.ai_timer <= 0.0:
			var pat: int = e.pattern_idx % 3
			e.pattern_idx += 1
			if pat == 0:
				var count: int = 7 if e.phase2 else 5
				var aim: float = atan2(player.z - e.z, player.x - e.x)
				for k: int in range(count):
					var ang: float = aim + (float(k) / float(count - 1) - 0.5) * 1.18
					var spd: float = 9.6 if e.phase2 else 8.0
					var bounce_cnt: int = 2 if (k <= 1 or k >= count - 2) else 0
					spawn_enemy_bullet(e.x, e.z + 1.0, cos(ang) * spd, sin(ang) * spd, 22.0, Color.html("#ff1e63"), bounce_cnt, "boss_bullet")
				if not ctx.sim_mode:
					AudioManager.play_shoot("shotgun")
				e.ai_timer = 1.40 if e.phase2 else 1.60
			elif pat == 1:
				e.ai_state = "telegraph"
				e.ai_timer = 0.65 if e.phase2 else 0.85
				var ang: float = atan2(player.z - e.z, player.x - e.x)
				e.charge_dx = cos(ang)
				e.charge_dz = sin(ang)
				_create_telegraph_beam(e, 2.4)
				if not ctx.sim_mode:
					AudioManager.play_dash_telegraph()
			else:
				if e.phase2:
					spawn_enemy("charger", lanes[0], e.z + 1.8, 0.65)
					spawn_enemy("shooter", lanes[2], e.z + 1.8, 0.65)
					spawn_enemy("charger", lanes[4], e.z + 1.8, 0.65)
				else:
					spawn_enemy("swarm", lanes[0], e.z + 1.8, 0.75)
					spawn_enemy("shooter", lanes[2], e.z + 1.8, 0.70)
					spawn_enemy("swarm", lanes[4], e.z + 1.8, 0.75)
				if not ctx.sim_mode:
					AudioManager.play_boss_roar()
				e.ai_timer = 1.60 if e.phase2 else 1.85
	elif e.ai_state == "telegraph":
		e.ai_timer -= dt
		if e.ai_timer <= 0.0:
			if is_instance_valid(e.telegraph_mesh):
				e.telegraph_mesh.queue_free()
			e.telegraph_mesh = null
			e.ai_state = "charge"
			e.ai_timer = 0.88
			if not ctx.sim_mode:
				AudioManager.play_explosion()
	elif e.ai_state == "charge":
		var c_spd: float = 16.5 * spd_mult
		e.x += e.charge_dx * c_spd * dt
		e.z += e.charge_dz * c_spd * dt
		e.ai_timer -= dt

		if e.x < -wx + e.radius:
			e.x = -wx + e.radius
			e.charge_dx = absf(e.charge_dx)
			ctx.add_shake(0.22, 0.14)
		elif e.x > wx - e.radius:
			e.x = wx - e.radius
			e.charge_dx = -absf(e.charge_dx)
			ctx.add_shake(0.22, 0.14)

		if e.z > 5.8 or e.ai_timer <= 0.0:
			ctx.add_shake(0.32, 0.22)
			var ring_cnt: int = 10 if e.phase2 else 8
			for k: int in range(ring_cnt):
				var ang: float = (TAU * float(k)) / float(ring_cnt)
				spawn_enemy_bullet(e.x, e.z, cos(ang) * 7.4, sin(ang) * 7.4, 20.0, Color.html("#ff1e63"), 0, "boss_ring")
			e.ai_state = "recover"
			e.ai_timer = 0.90 if e.phase2 else 1.05
	elif e.ai_state == "recover":
		e.x += (0.0 - e.x) * 2.4 * dt
		e.z += (-8.8 - e.z) * 2.6 * dt
		e.ai_timer -= dt
		if e.ai_timer <= 0.0:
			e.ai_state = "idle"
			e.ai_timer = 0.75 if e.phase2 else 0.90


func update_pickups(dt: float, march_speed: float, vacuum_all: bool = false) -> void:
	var player: CombatState.PlayerState = ctx.player
	var wx: float = ctx.arena.wall_x
	var decay: float = pow(0.03, dt)

	# Periodic spore clustering (only during active combat, not during final vacuum)
	if not vacuum_all:
		_merge_timer -= dt
		if _merge_timer <= 0.0:
			_merge_timer = MERGE_INTERVAL
			_cluster_spores()

	for i: int in range(ctx.pickups.size() - 1, -1, -1):
		var p: CombatState.PickupEntity = ctx.pickups[i]

		# Handle in-progress merge animation into another spore
		if p.merging:
			if vacuum_all or p.merge_target == null or not ctx.pickups.has(p.merge_target):
				p.merging = false
				p.merge_target = null
			else:
				p.merge_timer -= dt
				p.x = lerpf(p.x, p.merge_target.x, clampf(dt * 16.0, 0.0, 1.0))
				p.z = lerpf(p.z, p.merge_target.z, clampf(dt * 16.0, 0.0, 1.0))
				if is_instance_valid(p.mesh):
					p.mesh.position = Vector3(p.x, 0.16, p.z)
					p.mesh.scale = Vector3.ONE * clampf(p.merge_timer / 0.14, 0.25, 1.0)
				if p.merge_timer <= 0.0:
					p.merge_target.value += p.value
					_rebuild_pickup_mesh_if_tier_changed(p.merge_target)
					if is_instance_valid(p.mesh):
						p.mesh.queue_free()
					ctx.pickups.remove_at(i)
				continue

		# Standard corridor scroll & initial pop decay
		if p.pop_timer > 0.0:
			p.pop_timer = maxf(0.0, p.pop_timer - dt)

		p.x += p.vx * dt
		p.z += p.vz * dt + (0.0 if vacuum_all else march_speed * 0.35 * dt)
		p.vx *= decay
		p.vz *= decay
		p.x = clampf(p.x, -wx + 0.35, wx - 0.35)

		var d: float = Vector2(player.x - p.x, player.z - p.z).length()
		if vacuum_all or d < player.pickup_radius:
			if not p.magnetized:
				p.magnetized = true
				if not ctx.sim_mode:
					ctx.factory.set_pickup_highlight(p.mesh, true)
			var ang: float = atan2(player.z - p.z, player.x - p.x)
			var pull: float = (26.0 + d * 2.4) if vacuum_all else (13.0 + (player.pickup_radius - d) * 3.0)
			p.x += cos(ang) * pull * dt
			p.z += sin(ang) * pull * dt

		if is_instance_valid(p.mesh):
			var hop_y: float = sin((p.pop_timer / 0.22) * PI) * 0.42 if p.pop_timer > 0.0 else 0.0
			var pulse: float = 1.0 + (sin(ctx.stats.time_played * 4.5 + p.bob_phase) * 0.05 if p.tier >= 3 else 0.0)
			# idle spores bob gently so loot on the floor reads as alive, not litter
			var bob: float = 0.0 if p.magnetized else (sin(ctx.stats.time_played * 3.2 + p.bob_phase) + 1.0) * 0.05
			p.mesh.position = Vector3(p.x, 0.08 + hop_y + bob, p.z)
			p.mesh.scale = p.mesh.scale.lerp(Vector3.ONE * pulse, clampf(dt * 10.0, 0.0, 1.0))

		if d < player.radius + p.radius + (0.45 if vacuum_all else 0.24):
			ctx.collect_pickup(p)
			if is_instance_valid(p.mesh):
				p.mesh.queue_free()
			ctx.pickups.remove_at(i)
			continue

		# Missed past bottom edge during active wave
		if not vacuum_all and p.z > 11.2:
			if is_instance_valid(p.mesh):
				p.mesh.queue_free()
			ctx.pickups.remove_at(i)


func _cleanup_enemy_meshes(e: CombatState.EnemyEntity) -> void:
	if is_instance_valid(e.mesh):
		e.mesh.queue_free()
	if is_instance_valid(e.telegraph_mesh):
		e.telegraph_mesh.queue_free()
	if is_instance_valid(e.shield_mesh):
		e.shield_mesh.queue_free()
