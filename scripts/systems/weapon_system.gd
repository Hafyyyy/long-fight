class_name WeaponSystem
extends RefCounted

var ctx: Node = null
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _orbit_meshes: Array[Node3D] = []
var _orbit_sig: String = ""
var _orbit_time: float = 0.0

const ORBIT_OFFSETS: Array[Vector2] = [
	Vector2(-1.05, -0.35),
	Vector2(1.05, -0.35),
	Vector2(-1.12, 0.45),
	Vector2(1.12, 0.45),
]


func _init(main_ctx: Node) -> void:
	ctx = main_ctx
	rng.randomize()


func reset() -> void:
	for m: Node3D in _orbit_meshes:
		if is_instance_valid(m):
			m.queue_free()
	_orbit_meshes.clear()
	_orbit_sig = ""
	_orbit_time = 0.0


func _sync_orbit_weapons(player: CombatState.PlayerState) -> void:
	if ctx.sim_mode:
		return
	var sig: String = ""
	for w: CombatState.WeaponSlot in player.weapons:
		sig += "%s:%d|" % [w.id, w.level]
	if sig == _orbit_sig and _orbit_meshes.size() == player.weapons.size():
		return
	for m: Node3D in _orbit_meshes:
		if is_instance_valid(m):
			m.queue_free()
	_orbit_meshes.clear()
	for w: CombatState.WeaponSlot in player.weapons:
		var m: Node3D = ctx.factory.build_orbit_weapon_mesh(w.id, w.level)
		ctx.dynamic_root.add_child(m)
		_orbit_meshes.append(m)
	_orbit_sig = sig


const SPRING_STIFFNESS: float = 155.0
const SPRING_DAMPING: float = 15.0


func _get_orbit_offset(idx: int, total: int, facing: float) -> Vector2:
	if total <= 1:
		return Vector2(0.98 * facing, -0.32)
	if total == 2:
		return Vector2(-1.05, -0.30) if idx == 0 else Vector2(1.05, -0.30)
	if total == 3:
		match idx:
			0: return Vector2(-1.08, -0.36)
			1: return Vector2(1.08, -0.36)
			_: return Vector2(0.0, -1.02)
	match idx:
		0: return Vector2(-1.08, -0.40)
		1: return Vector2(1.08, -0.40)
		2: return Vector2(-1.14, 0.44)
		_: return Vector2(1.14, 0.44)


func _trigger_weapon_kick(slot: CombatState.WeaponSlot, aim_ang: float) -> void:
	slot.aim_angle = aim_ang
	slot.muzzle_flash = 0.065
	match slot.id:
		"shotgun":
			# Heavy, punchy shotgun kick + muzzle flip + brass shells + micro-shake!
			slot.recoil = 0.42
			slot.muzzle_flip = 0.46
			slot.squash_x = 0.72
			slot.squash_y = 1.32
			slot.muzzle_flash = 0.085
			if not ctx.sim_mode:
				ctx.add_shake(0.08, 0.08)
				ctx.spawn_particles_3d(slot.world_x, 0.92, slot.world_z, 2, Color.html("#fbbf24"), 3.4, false)
		"frost":
			# Crossbow snaps sharply FORWARD on string release!
			slot.recoil = -0.14
			slot.muzzle_flip = -0.14
			slot.squash_x = 1.24
			slot.squash_y = 0.80
			if not ctx.sim_mode:
				ctx.spawn_particles_3d(slot.world_x, 0.88, slot.world_z, 2, Color.html("#bae6fd"), 2.4, false)
		"saw":
			# Chunky buzzsaw launch kick
			slot.recoil = 0.34
			slot.muzzle_flip = 0.28
			slot.squash_x = 0.78
			slot.squash_y = 1.24
		"lightning":
			# Crisp electric snap
			slot.recoil = 0.18
			slot.muzzle_flip = 0.22
			slot.squash_x = 0.86
			slot.squash_y = 1.22
			slot.muzzle_flash = 0.095
		"spore_bomb":
			# Plump mortar "thwomp" exhale + green spore puff!
			slot.recoil = 0.36
			slot.muzzle_flip = 0.34
			slot.squash_x = 0.74
			slot.squash_y = 1.30
			if not ctx.sim_mode:
				ctx.spawn_particles_3d(slot.world_x, 0.92, slot.world_z, 3, Color.html("#a3e635"), 3.0, false)
		_:
			# Snappy spring-loaded ricochet click
			slot.recoil = 0.24
			slot.muzzle_flip = 0.22
			slot.squash_x = 0.80
			slot.squash_y = 1.22


func update_orbit_weapons(dt: float) -> void:
	var player: CombatState.PlayerState = ctx.player
	if player == null:
		return
	_orbit_time += dt
	_sync_orbit_weapons(player)

	var target: Dictionary = _find_aim_target()
	var total: int = player.weapons.size()

	for i: int in range(total):
		var slot: CombatState.WeaponSlot = player.weapons[i]
		var off: Vector2 = _get_orbit_offset(i, total, player.facing)
		var desired_x: float = player.x + off.x
		var desired_z: float = player.z + off.y

		# Spring-damper follow (gives genuine floating inertia & weight when dodging!)
		if not slot.orbit_ready:
			slot.world_x = desired_x
			slot.world_z = desired_z
			slot.vel_x = 0.0
			slot.vel_z = 0.0
			slot.orbit_ready = true
		else:
			var ax: float = (desired_x - slot.world_x) * SPRING_STIFFNESS - slot.vel_x * SPRING_DAMPING
			var az: float = (desired_z - slot.world_z) * SPRING_STIFFNESS - slot.vel_z * SPRING_DAMPING
			slot.vel_x += ax * dt
			slot.vel_z += az * dt
			slot.world_x += slot.vel_x * dt
			slot.world_z += slot.vel_z * dt

		# Decay shot animation springs cleanly
		slot.recoil = lerpf(slot.recoil, 0.0, clampf(dt * 12.0, 0.0, 1.0))
		slot.muzzle_flip = lerpf(slot.muzzle_flip, 0.0, clampf(dt * 11.0, 0.0, 1.0))
		slot.squash_x = lerpf(slot.squash_x, 1.0, clampf(dt * 14.0, 0.0, 1.0))
		slot.squash_y = lerpf(slot.squash_y, 1.0, clampf(dt * 14.0, 0.0, 1.0))
		if slot.muzzle_flash > 0.0:
			slot.muzzle_flash = maxf(0.0, slot.muzzle_flash - dt)

		# True barrel aiming directly toward target
		if bool(target["found"]):
			var desired_ang: float = atan2(float(target["z"]) - slot.world_z, float(target["x"]) - slot.world_x)
			slot.aim_angle = lerp_angle(slot.aim_angle, desired_ang, clampf(dt * 16.0, 0.0, 1.0))
		else:
			slot.aim_angle = lerp_angle(slot.aim_angle, -PI * 0.5, clampf(dt * 7.0, 0.0, 1.0))

		# Pre-shot anticipation / charge personality per weapon!
		var antic_scale_x: float = 1.0
		var antic_scale_y: float = 1.0
		var jitter_x: float = 0.0
		var jitter_y: float = 0.0
		if slot.cd > 0.0 and slot.cd < 0.22:
			var prog: float = 1.0 - (slot.cd / 0.22)
			if slot.id == "spore_bomb":
				# Plump mortar inhale swell right before firing
				antic_scale_x = 1.0 + prog * 0.14
				antic_scale_y = 1.0 + prog * 0.18
			elif slot.id == "frost":
				# Crossbow tension pull-back
				antic_scale_x = 1.0 - prog * 0.10
				antic_scale_y = 1.0 + prog * 0.08
			elif slot.id == "saw" or slot.id == "lightning":
				# Revving / electric charge micro-vibration!
				var amp: float = 0.045 * prog
				jitter_x = rng.randf_range(-amp, amp)
				jitter_y = rng.randf_range(-amp, amp)

		var bob_y: float = sin(_orbit_time * 4.5 + float(i) * 1.5) * 0.08
		var rx: float = slot.world_x - cos(slot.aim_angle) * slot.recoil + jitter_x
		var rz: float = slot.world_z - sin(slot.aim_angle) * slot.recoil

		if i < _orbit_meshes.size() and is_instance_valid(_orbit_meshes[i]):
			var m: Node3D = _orbit_meshes[i]
			m.position = Vector3(rx, 0.88 + bob_y + jitter_y, rz)

			var aim_pivot: Node3D = m.get_meta("aim_pivot") as Node3D if m.has_meta("aim_pivot") else null
			if aim_pivot != null:
				# Screen-space angle: +X is right, -Z is up (which maps to +Y on the camera-facing quad!)
				var screen_ang: float = atan2(-sin(slot.aim_angle), cos(slot.aim_angle))
				var flip_y: bool = absf(screen_ang) > PI * 0.5
				var flip_dir: float = -1.0 if flip_y else 1.0
				aim_pivot.rotation.z = screen_ang + slot.muzzle_flip * flip_dir
				aim_pivot.scale = Vector3(
					slot.squash_x * antic_scale_x,
					slot.squash_y * antic_scale_y * flip_dir,
					1.0
				)

			var flash: MeshInstance3D = m.get_meta("muzzle_flash") as MeshInstance3D if m.has_meta("muzzle_flash") else null
			if flash != null:
				flash.visible = slot.muzzle_flash > 0.0
				if flash.visible:
					var fs: float = 0.75 + (slot.muzzle_flash / 0.08) * 0.65
					flash.scale = Vector3(fs * 1.25, fs, 1.0)


const VISIBLE_ENGAGE_Z: float = -16.2


func update_weapons(dt: float) -> void:
	update_orbit_weapons(dt)
	var player: CombatState.PlayerState = ctx.player
	var fire_rate_mult: float = player.atk_spd_mult * (1.45 if ctx.overdrive_timer > 0.0 else 1.0)

	for w_slot: CombatState.WeaponSlot in player.weapons:
		w_slot.cd -= dt * fire_rate_mult
		if w_slot.cd <= 0.0:
			var def: WeaponDef = GameData.get_weapon_def(w_slot.id)
			if def == null:
				w_slot.cd = 0.5
				continue
			var fired: bool = fire_weapon(w_slot)
			if fired:
				var tier_cd: float = GameData.WEAPON_TIER_CD[clampi(w_slot.level, 1, 4)]
				w_slot.cd = def.cooldown * tier_cd
			else:
				w_slot.cd = 0.14

	_update_bullets(dt)


func _find_aim_target() -> Dictionary:
	var player: CombatState.PlayerState = ctx.player
	var best_found: bool = false
	var best_x: float = 0.0
	var best_z: float = 0.0
	var best_d: float = INF

	for e: CombatState.EnemyEntity in ctx.enemies:
		if e.hp <= 0.0 or e.z < VISIBLE_ENGAGE_Z:
			continue
		var d: float = Vector2(e.x - player.x, e.z - player.z).length()
		if d < best_d:
			best_d = d
			best_x = e.x
			best_z = e.z
			best_found = true

	if not best_found:
		for bar: CombatState.BarrelEntity in ctx.barrels:
			if bar.hp <= 0.0:
				continue
			var d: float = Vector2(bar.x - player.x, bar.z - player.z).length()
			if d < best_d:
				best_d = d
				best_x = bar.x
				best_z = bar.z
				best_found = true

	return {"found": best_found, "x": best_x, "z": best_z}


func fire_weapon(w_slot: CombatState.WeaponSlot) -> bool:
	var player: CombatState.PlayerState = ctx.player
	var def: WeaponDef = GameData.get_weapon_def(w_slot.id)
	if def == null:
		return false

	var tier: int = clampi(w_slot.level, 1, 4)
	var dmg_scale: float = GameData.WEAPON_TIER_DMG[tier] * player.dmg_mult
	w_slot.shot_count += 1

	# Chain Lightning (Разрядник)
	if w_slot.id == "lightning":
		var nearest: CombatState.EnemyEntity = null
		var best_d: float = 16.5 * maxf(0.85, sqrt(player.area_mult))
		for e: CombatState.EnemyEntity in ctx.enemies:
			if e.hp <= 0.0 or e.z < VISIBLE_ENGAGE_Z:
				continue
			var d: float = Vector2(e.x - player.x, e.z - player.z).length()
			if d < best_d:
				best_d = d
				nearest = e
		if nearest == null:
			return false
		if not ctx.sim_mode:
			AudioManager.play_shoot("lightning")
		var ox: float = w_slot.world_x if w_slot.orbit_ready else player.x
		var oz: float = w_slot.world_z if w_slot.orbit_ready else (player.z - 0.5)
		var aim_l: float = atan2(nearest.z - oz, nearest.x - ox)
		_trigger_weapon_kick(w_slot, aim_l)
		var bonus_chains: int = (1 if tier >= 3 else 0) + (1 if tier >= 4 else 0) + player.bonus_projectiles
		trigger_chain_lightning(
			ox + cos(aim_l) * 0.45,
			oz + sin(aim_l) * 0.45,
			nearest,
			def.damage * dmg_scale,
			def.chains + bonus_chains,
			4.8 * sqrt(player.area_mult),
			def.color
		)
		return true

	var origin_x: float = w_slot.world_x if w_slot.orbit_ready else player.x
	var origin_z: float = w_slot.world_z if w_slot.orbit_ready else player.z
	var target: Dictionary = _find_aim_target()
	var base_angle: float = -PI * 0.5
	if bool(target["found"]):
		base_angle = atan2(float(target["z"]) - origin_z, float(target["x"]) - origin_x)
	else:
		base_angle = -PI * 0.5 + rng.randf_range(-0.20, 0.20)
	_trigger_weapon_kick(w_slot, base_angle)

	if not ctx.sim_mode:
		AudioManager.play_shoot(w_slot.id)

	var count: int = maxi(1, def.count) + player.bonus_projectiles
	if w_slot.id == "shotgun":
		count += (1 if tier >= 3 else 0) + (1 if tier >= 4 else 0)

	var extra_bounces: int = 0
	var extra_pierce: int = 0
	var area_scale: float = player.area_mult
	if w_slot.id == "ricochet":
		extra_bounces = (1 if tier >= 3 else 0) + (1 if tier >= 4 else 0)
	elif w_slot.id == "frost":
		extra_pierce = (1 if tier >= 3 else 0) + (1 if tier >= 4 else 0)
	elif w_slot.id == "saw":
		extra_pierce = 1 if tier >= 3 else 0
		extra_bounces = 1 if tier >= 4 else 0
	elif w_slot.id == "spore_bomb":
		if tier >= 3:
			area_scale *= 1.20
		if tier >= 4:
			extra_bounces = 1

	var spread: float = def.spread
	if count > def.count:
		spread = minf(0.95, spread + float(count - def.count) * 0.08)
	var speed_3d: float = def.speed * 0.04 * player.proj_speed_mult

	for i: int in range(count):
		var offset: float = 0.0 if count == 1 else (float(i) / float(count - 1) - 0.5) * spread
		var ang: float = base_angle + offset + rng.randf_range(-0.02, 0.02)

		var b: CombatState.BulletEntity = CombatState.BulletEntity.new()
		b.weapon_id = w_slot.id
		b.weapon_level = tier
		b.x = origin_x + cos(ang) * 0.42
		b.z = origin_z + sin(ang) * 0.42
		b.vx = cos(ang) * speed_3d
		b.vz = sin(ang) * speed_3d
		b.scale_mult = clampf(sqrt(area_scale), 0.85, 1.65)
		b.radius = def.radius * 0.042 * b.scale_mult
		b.damage = def.damage * dmg_scale
		b.color = def.color
		b.bounces = def.bounces + player.bonus_bounces + extra_bounces
		b.pierce = def.pierce + player.bonus_pierce + extra_pierce
		b.knockback = def.knockback * 0.026
		b.slow = def.slow
		b.slow_duration = def.slow_duration
		b.life = def.life
		b.max_life = def.life
		b.is_saw = w_slot.id == "saw"
		b.explode_on_hit = def.explode_on_hit
		b.explode_on_end = def.explode_on_end
		b.explode_radius = (def.explode_radius * 0.04) * area_scale

		spawn_bullet(b)

	return true


func spawn_bullet(b: CombatState.BulletEntity) -> void:
	if not ctx.sim_mode:
		# Dynamic dimming if many player bullets are already on screen (Priority 3)
		var dim: float = 1.0 if ctx.bullets.size() <= 24 else clampf(1.0 - float(ctx.bullets.size() - 24) * 0.02, 0.55, 1.0)
		b.mesh = ctx.factory.build_bullet_mesh(b, dim)
		b.mesh.position = Vector3(b.x, 0.62, b.z)
		b.mesh.rotation.y = atan2(b.vx, b.vz)
		ctx.dynamic_root.add_child(b.mesh)
	ctx.bullets.append(b)


func fire_spore_burst(level_stacks: int) -> void:
	var player: CombatState.PlayerState = ctx.player
	var target: Dictionary = _find_aim_target()
	var base_ang: float = -PI * 0.5
	if bool(target["found"]):
		base_ang = atan2(float(target["z"]) - player.z, float(target["x"]) - player.x)
	var count: int = 3 + (level_stacks - 1) * 2
	for i: int in range(count):
		var offset: float = (float(i) / float(maxi(1, count - 1)) - 0.5) * 0.65
		var ang: float = base_ang + offset
		var b: CombatState.BulletEntity = CombatState.BulletEntity.new()
		b.weapon_id = "ricochet"
		b.weapon_level = 2
		b.x = player.x + cos(ang) * 0.5
		b.z = player.z + sin(ang) * 0.5
		b.vx = cos(ang) * 18.0 * player.proj_speed_mult
		b.vz = sin(ang) * 18.0 * player.proj_speed_mult
		b.radius = 0.24
		b.scale_mult = 0.95
		b.damage = (14.0 + float(ctx.room.index) * 3.0) * player.dmg_mult
		b.color = Color.html("#f6e29f")
		b.bounces = 3 + player.bonus_bounces
		b.pierce = player.bonus_pierce
		b.knockback = 2.4
		b.life = 1.9
		b.max_life = 1.9
		spawn_bullet(b)
	if not ctx.sim_mode:
		AudioManager.play_shoot("ricochet")


func trigger_chain_lightning(
	start_x: float,
	start_z: float,
	first_target: CombatState.EnemyEntity,
	dmg: float,
	max_chains: int,
	chain_range: float,
	color: Color
) -> void:
	var player: CombatState.PlayerState = ctx.player
	var hit_set: Dictionary = {}
	var cx: float = start_x
	var cz: float = start_z
	var target: CombatState.EnemyEntity = first_target

	for _step: int in range(max_chains):
		if target == null:
			var best: CombatState.EnemyEntity = null
			var best_d: float = chain_range
			for e: CombatState.EnemyEntity in ctx.enemies:
				if e.hp <= 0.0 or hit_set.has(e) or e.z < VISIBLE_ENGAGE_Z:
					continue
				var d: float = Vector2(e.x - cx, e.z - cz).length()
				if d < best_d:
					best_d = d
					best = e
			target = best

		if target == null or target.hp <= 0.0:
			break
		hit_set[target] = true

		if not ctx.sim_mode:
			var bolt: CombatState.BoltFX = CombatState.BoltFX.new()
			bolt.x1 = cx
			bolt.z1 = cz
			bolt.x2 = target.x
			bolt.z2 = target.z
			bolt.life = 0.15
			bolt.max_life = 0.15
			bolt.color = color
			ctx.bolts.append(bolt)

		var is_crit: bool = rng.randf() < player.crit_chance
		var final_dmg: float = dmg * (player.crit_mult if is_crit else 1.0)
		ctx.damage_enemy(target, final_dmg, is_crit, 0.0, -0.6, color, {"weapon_id": "lightning"})

		cx = target.x
		cz = target.z
		target = null


func trigger_spore_explosion(x: float, z: float, radius: float, dmg: float, kb: float) -> void:
	var player: CombatState.PlayerState = ctx.player
	ctx.spawn_shockwave(x, 0.10, z, Color.html("#a3d977"), radius * 1.45, 0.24, false)
	ctx.spawn_particles_3d(x, 0.45, z, 6, Color.html("#a3d977"), 4.2, false)
	for i: int in range(ctx.enemies.size() - 1, -1, -1):
		var e: CombatState.EnemyEntity = ctx.enemies[i]
		if e.hp <= 0.0 or e.z < VISIBLE_ENGAGE_Z:
			continue
		var dist: float = Vector2(e.x - x, e.z - z).length()
		if dist <= radius + e.radius:
			var ang: float = atan2(e.z - z, e.x - x)
			var is_crit: bool = rng.randf() < player.crit_chance
			var final_dmg: float = dmg * (player.crit_mult if is_crit else 1.0)
			ctx.damage_enemy(e, final_dmg, is_crit, cos(ang) * kb, sin(ang) * kb - 1.2, Color.html("#bef264"), {"weapon_id": "spore_bomb"})


func _update_bullets(dt: float) -> void:
	var player: CombatState.PlayerState = ctx.player
	var wx: float = ctx.arena.wall_x

	for i: int in range(ctx.bullets.size() - 1, -1, -1):
		var b: CombatState.BulletEntity = ctx.bullets[i]
		b.x += b.vx * dt
		b.z += b.vz * dt
		b.life -= dt

		var dead: bool = false

		# Side wall ricochets (with bouncy squash impulse!)
		if b.x - b.radius < -wx:
			if b.bounces > 0:
				b.x = -wx + b.radius
				b.vx = absf(b.vx)
				b.bounces -= 1
				b.bounce_squash = 1.0
				if not ctx.sim_mode:
					AudioManager.play_bounce()
					ctx.spawn_wall_flash("L", b.z, b.color)
			else:
				dead = true
		elif b.x + b.radius > wx:
			if b.bounces > 0:
				b.x = wx - b.radius
				b.vx = -absf(b.vx)
				b.bounces -= 1
				b.bounce_squash = 1.0
				if not ctx.sim_mode:
					AudioManager.play_bounce()
					ctx.spawn_wall_flash("R", b.z, b.color)
			else:
				dead = true

		# Top boundary ricochet (keeps fights visible on screen!)
		if not dead and b.z < CorridorArena.TOP_BOUNCE_Z:
			if b.bounces > 0:
				b.z = CorridorArena.TOP_BOUNCE_Z
				b.vz = absf(b.vz)
				b.bounces -= 1
				b.bounce_squash = 1.0
				if not ctx.sim_mode:
					AudioManager.play_bounce()
			else:
				dead = true

		if not dead and b.z > 10.2:
			dead = true

		# Barrel collision
		if not dead:
			for bar: CombatState.BarrelEntity in ctx.barrels:
				if bar.hp <= 0.0:
					continue
				if Vector2(b.x - bar.x, b.z - bar.z).length() < b.radius + bar.radius:
					bar.hp -= b.damage
					bar.hit_flash = 0.1
					if not ctx.sim_mode:
						ctx.factory.set_standee_flash(bar.mesh, "hit")
					if b.explode_on_hit:
						trigger_spore_explosion(b.x, b.z, b.explode_radius, b.damage * 0.85, b.knockback)
						dead = true
					elif b.bounces > 0:
						b.bounces -= 1
						b.vz = -b.vz
						b.vx += rng.randf_range(-3.0, 3.0)
					elif b.pierce > 0:
						b.pierce -= 1
					else:
						dead = true
					break

		# Enemy collision (only once enemy visibly enters corridor: z >= VISIBLE_ENGAGE_Z)
		if not dead:
			for ei: int in range(ctx.enemies.size() - 1, -1, -1):
				var e: CombatState.EnemyEntity = ctx.enemies[ei]
				if e.hp <= 0.0 or b.hit_ids.has(e) or e.z < VISIBLE_ENGAGE_Z:
					continue
				if Vector2(b.x - e.x, b.z - e.z).length() < b.radius + e.radius:
					b.hit_ids[e] = true
					b.enemies_hit += 1

					if b.explode_on_hit:
						# Detonates cleanly ONCE on enemy impact (bounces off walls on the way!)
						trigger_spore_explosion(b.x, b.z, b.explode_radius, b.damage, b.knockback)
						dead = true
						break
					else:
						var is_crit: bool = rng.randf() < player.crit_chance
						var dmg: float = b.damage * (player.crit_mult if is_crit else 1.0)
						var spd_len: float = maxf(0.1, Vector2(b.vx, b.vz).length())
						var kb_x: float = (b.vx / spd_len) * b.knockback
						var kb_z: float = (b.vz / spd_len) * b.knockback
						var meta: Dictionary = {"weapon_id": b.weapon_id}
						if b.slow > 0.0:
							meta["slow"] = b.slow
							meta["slow_duration"] = b.slow_duration
						ctx.damage_enemy(e, dmg, is_crit, kb_x, kb_z, Color(0, 0, 0, 0), meta)

						if b.pierce > 0:
							b.pierce -= 1
						elif b.bounces > 0:
							b.bounces -= 1
							var ang: float = atan2(b.z - e.z, b.x - e.x) + rng.randf_range(-0.32, 0.32)
							b.vx = cos(ang) * spd_len
							b.vz = sin(ang) * spd_len
							if not ctx.sim_mode:
								AudioManager.play_bounce()
						else:
							dead = true
							break

		if b.life <= 0.0:
			dead = true

		if dead:
			if b.explode_on_end and not b.explode_on_hit:
				trigger_spore_explosion(b.x, b.z, b.explode_radius, b.damage, b.knockback)
			if is_instance_valid(b.mesh):
				b.mesh.queue_free()
			ctx.bullets.remove_at(i)
		elif is_instance_valid(b.mesh):
			b.mesh.position = Vector3(b.x, 0.62, b.z)
			if b.bounce_squash > 0.0:
				b.bounce_squash = maxf(0.0, b.bounce_squash - dt * 9.0)
				var sq: float = b.bounce_squash * 0.34
				b.mesh.scale = Vector3((1.0 - sq) * b.scale_mult, (1.0 + sq * 0.8) * b.scale_mult, (1.0 + sq * 0.8) * b.scale_mult)
			else:
				b.mesh.scale = Vector3.ONE * b.scale_mult
			if b.is_saw:
				b.mesh.rotation.y += dt * 16.0
			elif b.weapon_id == "ricochet" or b.weapon_id == "spore_bomb":
				b.mesh.rotation.y += dt * 8.5
				b.mesh.rotation.x += dt * 6.5
			else:
				b.mesh.rotation.y = atan2(b.vx, b.vz)
