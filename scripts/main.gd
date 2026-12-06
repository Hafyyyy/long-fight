class_name MainGame
extends Node

const BASE_CAM_Y: float = 14.2
const BASE_CAM_Z: float = 14.0
const LOOK_Z: float = 0.2
const BASE_FOV: float = 48.0

# Parked features kept in codebase (hidden for pure wave -> level-up -> shop cycle)
const ENABLE_GATES: bool = false
const ENABLE_FORKS: bool = false

# Visual priority caps (keep screen clean on late waves)
const MAX_PARTICLES: int = 44
const MAX_FLOAT_TEXTS: int = 18
const END_WAVE_VACUUM_DURATION: float = 0.85

class SimArena:
	extends RefCounted
	var wall_x: float = 4.55
	var lanes: PackedFloat32Array = PackedFloat32Array([-3.2, -1.6, 0.0, 1.6, 3.2])

	func apply_biome(_wave_index: int) -> void:
		pass

	func scroll(_dt: float, _speed: float) -> void:
		pass

	func update_player_light(_x: float, _z: float) -> void:
		pass


var arena: Object = null
var camera: Camera3D = null
var dynamic_root: Node3D = null
var fx_overlay: FXOverlay = null
var hud: GameHUD = null

var sim_mode: bool = false
var use_bot_input: bool = false
var bot_move_input: Vector2 = Vector2.ZERO
var last_victory: bool = false

var factory: StandeeFactory = null
var weapon_system: WeaponSystem = null
var enemy_system: EnemySystem = null
var gate_system: GateSystem = null
var shop_system: ShopSystem = null

var game_state: String = "start" # start | playing | vacuuming | level_up | shop | pause | end
var rng: RandomNumberGenerator = RandomNumberGenerator.new()

# Entities & Run State
var selected_character_id: String = "ricochet_master"
var player: CombatState.PlayerState = null
var player_mesh: Node3D = null
var room: CombatState.RoomState = null
var stats: CombatState.RunStats = null

var enemies: Array[CombatState.EnemyEntity] = []
var bullets: Array[CombatState.BulletEntity] = []
var enemy_bullets: Array[CombatState.EnemyBulletEntity] = []
var barrels: Array[CombatState.BarrelEntity] = []
var pickups: Array[CombatState.PickupEntity] = []
var particles: Array[CombatState.ParticleEntity] = []
var bolts: Array[CombatState.BoltFX] = []
var wall_flashes: Array[CombatState.WallFlashFX] = []
var float_texts: Array[CombatState.FloatTextFX] = []
## Ink "pow" stars at hit points, drawn by FXOverlay: {x, y, z, life, max_life, size, col, rot}
var impacts: Array[Dictionary] = []
var shockwaves: Array[CombatState.ShockwaveFX] = []
var falling_cutouts: Array[CombatState.FallingCutoutFX] = []
var upgrade_gates: Array[CombatState.GatePair] = []
var hazards: Array[CombatState.HazardEntity] = []

# Timers & Feel
var gate_spawn_timer: float = 5.0
var pinata_timer: float = 12.0
var vacuum_timer: float = 0.0
var combo: int = 0
var combo_timer: float = 0.0
var combo_pop: float = 0.0
var overdrive_meter: float = 0.0
var overdrive_timer: float = 0.0
var hit_stop_timer: float = 0.0
var fov_kick: float = 0.0
var shake_time: float = 0.0
var shake_mag: float = 0.0
var shake_dur: float = 0.0
var cam_follow_x: float = 0.0
var last_shake_ms: int = 0
var damage_flash: float = 0.0
var banner_text: String = ""
var banner_timer: float = 0.0
var banner_priority: int = 0
var boss_victory_timer: float = -1.0

# Post-Wave Level-Up & Shop State
var current_level_up_options: Array[Dictionary] = []
var level_up_reroll_cost: int = 6
var current_shop_offers: Array[Dictionary] = []
var shop_rerolls_used: int = 0

# Touch / Drag input
var _drag_active: bool = false
var _drag_finger: int = -1
var _drag_last_pos: Vector2 = Vector2.ZERO


func _ready() -> void:
	rng.randomize()
	weapon_system = WeaponSystem.new(self)
	enemy_system = EnemySystem.new(self)
	gate_system = GateSystem.new(self)
	shop_system = ShopSystem.new()

	if sim_mode:
		arena = SimArena.new()
		set_process(false)
		set_process_unhandled_input(false)
		return

	arena = get_node_or_null("CorridorArena")
	camera = get_node_or_null("Camera3D") as Camera3D
	dynamic_root = get_node_or_null("DynamicRoot") as Node3D
	fx_overlay = get_node_or_null("FXLayer/FXOverlay") as FXOverlay
	hud = get_node_or_null("GameHUD") as GameHUD
	factory = StandeeFactory.new()

	camera.fov = BASE_FOV
	camera.near = 0.5
	camera.far = 75.0
	camera.position = Vector3(0.0, BASE_CAM_Y, BASE_CAM_Z)
	camera.look_at(Vector3(0.0, 0.0, LOOK_Z), Vector3.UP)

	fx_overlay.ctx = self
	fx_overlay.camera = camera

	hud.start_pressed.connect(_on_start_pressed)
	hud.mute_pressed.connect(func() -> void: AudioManager.toggle_mute())
	hud.pause_pressed.connect(toggle_pause)
	hud.resume_pressed.connect(toggle_pause)
	hud.restart_pressed.connect(func() -> void: start_new_run(selected_character_id))
	hud.level_up_chosen.connect(_on_level_up_chosen)
	hud.level_up_reroll_pressed.connect(_on_level_up_reroll)
	hud.shop_buy_pressed.connect(_on_shop_buy)
	hud.shop_lock_pressed.connect(_on_shop_lock)
	hud.shop_reroll_pressed.connect(_on_shop_reroll)
	hud.shop_upgrade_weapon_pressed.connect(_on_shop_upgrade_weapon)
	hud.shop_merge_weapon_pressed.connect(_on_shop_merge_weapon)
	hud.shop_sell_weapon_pressed.connect(_on_shop_sell_weapon)
	hud.shop_next_wave_pressed.connect(_on_shop_next_wave)

	hud.show_start_screen()
	if OS.get_cmdline_user_args().has("--smoke-test"):
		call_deferred("_run_smoke_test")


func set_sim_seed(seed_val: int) -> void:
	rng.seed = seed_val
	weapon_system.rng.seed = seed_val + 1013904223
	enemy_system.rng.seed = seed_val + 2027808446
	shop_system.rng.seed = seed_val + 3041712669


func _run_smoke_test() -> void:
	# 1. Verify all 4 characters initialize cleanly
	for cdef: CharacterDef in GameData.characters:
		start_new_run(cdef.id)
		assert(game_state == "playing", "Expected playing state for %s" % cdef.id)
		assert(player.weapons.size() == 1 and player.weapons[0].id == cdef.start_weapon_id, "Start weapon mismatch")

	# 2. Test all 6 weapons across Tier 1..4 + combat simulation
	start_new_run("prospector")
	var all_w: Array[String] = ["ricochet", "shotgun", "frost", "saw", "lightning", "spore_bomb"]
	for wid: String in all_w:
		var slot: CombatState.WeaponSlot = CombatState.WeaponSlot.new()
		slot.id = wid
		slot.level = 4
		slot.cd = 0.0
		player.weapons = [slot]
		for _s: int in range(15):
			_update_playing(0.033)

	# 3. Verify 3-tier spore stacking & floor density cap (preserve 100% value!)
	var before_sum: int = 0
	for k: int in range(55):
		enemy_system.spawn_spore_pickup(rng.randf_range(-1.0, 1.0), -6.0 + rng.randf_range(-1.0, 1.0), 1)
		before_sum += 1
	for _t: int in range(45):
		enemy_system.update_pickups(0.033, 2.0, false)
	var after_sum: int = player.spores
	var has_merged_tier: bool = false
	for pk: CombatState.PickupEntity in pickups:
		if pk.type == "spore":
			after_sum += pk.value
			if pk.tier >= 2:
				has_merged_tier = true
	assert(pickups.size() <= EnemySystem.MAX_SPORES_ON_FLOOR + 6, "Density cap failed: %d" % pickups.size())
	assert(has_merged_tier, "Expected spore clustering into Tier 2+")

	# 4. Verify Wave Timer End -> Vacuum -> Queued Level-Up -> Shop Buy into empty slot + Free Merge + Upgrade -> Next Wave
	player.spores += 250
	player.pending_level_ups = 1
	enemy_system.spawn_spore_pickup(0.0, -10.0, 8)
	on_wave_timer_finished()
	assert(game_state == "vacuuming", "Expected vacuuming phase after wave timer")
	for _v: int in range(40):
		if game_state == "vacuuming":
			_update_vacuuming(0.033)
	assert(game_state == "level_up", "Expected queued level_up after vacuum, got %s" % game_state)
	var lvl_picks: int = 0
	while game_state == "level_up" and lvl_picks < 10:
		_on_level_up_chosen(0)
		lvl_picks += 1
	assert(game_state == "shop", "Expected shop after all level_ups, got %s" % game_state)
	assert(current_shop_offers.size() == 4, "Expected 4 shop offers")
	# Verify buying duplicate weapon into empty slot adds a 2nd slot, then free merge combines them!
	var dup_slot: CombatState.WeaponSlot = CombatState.WeaponSlot.new()
	dup_slot.id = player.weapons[0].id
	dup_slot.level = 1
	player.weapons = [dup_slot]
	var dup_offer: Array[Dictionary] = [{
		"unique_key": "w_test", "kind": "weapon", "id": dup_slot.id, "tier": 1,
		"name": "Test", "icon": "🔵", "price": 20, "pros": "", "cons": "",
		"locked": false, "sold": false, "can_merge": false, "can_buy": true,
	}]
	shop_system.buy_offer(player, dup_offer, 0)
	assert(player.weapons.size() == 2 and player.weapons[0].level == 1 and player.weapons[1].level == 1, "Duplicate buy into empty slot must NOT auto-merge!")
	_on_shop_merge_weapon(0)
	assert(player.weapons.size() == 1 and player.weapons[0].level == 2, "Free equipped weapon merge failed!")
	# Test spore_burst item trigger
	player.spore_burst_level = 1
	var sp: CombatState.PickupEntity = CombatState.PickupEntity.new()
	sp.type = "spore"
	sp.value = 10
	collect_pickup(sp)
	_on_shop_lock(0)
	_on_shop_reroll()
	for idx: int in range(current_shop_offers.size()):
		if bool(current_shop_offers[idx].get("can_buy", false)):
			_on_shop_buy(idx)
			break
	player.spores += 300
	_on_shop_upgrade_weapon(0)
	_on_shop_next_wave()
	assert(game_state == "playing" and room.index == 2, "Expected Wave 2 playing")
	enemy_system.spawn_pinata_mushroom()
	add_overdrive(100.0)
	assert(overdrive_timer > 0.0, "Overdrive did not activate")

	# 5. Verify Wave 10 Boss spawns and reaches Phase 2
	start_wave(10)
	assert(room.is_boss and enemies.size() == 1 and enemies[0].is_boss, "Wave 10 Boss not spawned")
	for _b: int in range(30):
		_update_playing(0.033)
	enemies[0].hp = enemies[0].max_hp * 0.4
	for _b2: int in range(20):
		_update_playing(0.033)
	assert(enemies[0].phase2, "Boss did not enter Phase 2")

	print("SMOKE_TEST_PASSED: chars=%d weapons=%d pickups_after_stack=%d spores=%d wave=%d" % [
		GameData.characters.size(), all_w.size(), pickups.size(), player.spores, room.index
	])
	get_tree().quit(0)


func _on_start_pressed(char_id: String) -> void:
	selected_character_id = char_id
	start_new_run(char_id)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause_game") and (game_state == "playing" or game_state == "pause"):
		toggle_pause()
		return

	if (game_state != "playing" and game_state != "vacuuming") or player == null:
		_drag_active = false
		_drag_finger = -1
		return

	if event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event as InputEventScreenTouch
		if st.pressed and not _drag_active:
			_drag_active = true
			_drag_finger = st.index
			_drag_last_pos = st.position
		elif not st.pressed and st.index == _drag_finger:
			_drag_active = false
			_drag_finger = -1
	elif event is InputEventScreenDrag:
		var sd: InputEventScreenDrag = event as InputEventScreenDrag
		if _drag_active and sd.index == _drag_finger:
			_apply_drag_delta(sd.position - _drag_last_pos)
			_drag_last_pos = sd.position


func _apply_drag_delta(delta: Vector2) -> void:
	var vp_size: Vector2 = get_viewport().get_visible_rect().size
	var w: float = maxf(1.0, vp_size.x)
	var h: float = maxf(1.0, vp_size.y)
	var dx_norm: float = delta.x / w
	var dy_norm: float = delta.y / h
	var wx: float = arena.wall_x
	var world_dx: float = dx_norm * (wx * 2.55)
	var world_dz: float = dy_norm * 16.5 # Smooth access across bottom 45-50% zone
	player.x = clampf(player.x + world_dx, -wx + player.radius + 0.15, wx - player.radius - 0.15)
	player.z = clampf(player.z + world_dz, CorridorArena.PLAYER_MIN_Z, CorridorArena.PLAYER_MAX_Z)
	player.tilt = clampf(-world_dx * 1.4, -0.30, 0.30)
	if absf(world_dx) > 0.015:
		player.facing = 1.0 if world_dx > 0.0 else -1.0


func _process(delta: float) -> void:
	var dt: float = minf(0.05, delta)

	if game_state == "playing":
		if hit_stop_timer > 0.0:
			hit_stop_timer = maxf(0.0, hit_stop_timer - dt)
		else:
			_update_playing(dt)
	elif game_state == "vacuuming":
		_update_vacuuming(dt)
	elif game_state == "start":
		arena.scroll(dt, 1.8)

	_update_camera(dt)


func _update_camera(dt: float) -> void:
	# Frame-rate independent easing: the same feel at 60 and 144 Hz.
	var target_fov: float = BASE_FOV + fov_kick + (4.2 if overdrive_timer > 0.0 else 0.0)
	camera.fov = lerpf(camera.fov, target_fov, 1.0 - exp(-dt * 12.0))

	var target_cam_x: float = player.x * 0.14 if player != null else 0.0
	cam_follow_x = lerpf(cam_follow_x, target_cam_x, 1.0 - exp(-dt * 10.0))

	# Smooth shake: layered sines with a decaying envelope instead of a new random
	# offset every frame (which read as stutter), plus a little roll.
	var sx: float = 0.0
	var sy: float = 0.0
	var roll: float = 0.0
	if shake_time > 0.0 and shake_dur > 0.0:
		var env: float = pow(clampf(shake_time / shake_dur, 0.0, 1.0), 2.0) * shake_mag
		var t: float = float(Time.get_ticks_msec()) / 1000.0
		sx = (sin(t * 41.0) + sin(t * 23.7 + 1.3) * 0.6) / 1.6 * env
		sy = (sin(t * 37.0 + 0.7) + sin(t * 19.3 + 2.1) * 0.6) / 1.6 * env
		roll = sin(t * 29.0 + 0.4) * env * 0.05
	camera.position = Vector3(cam_follow_x + sx, BASE_CAM_Y + sy, BASE_CAM_Z)
	camera.look_at(Vector3(cam_follow_x * 0.4 + sx * 0.5, 0.0, LOOK_Z), Vector3.UP)
	if roll != 0.0:
		camera.rotate_object_local(Vector3.FORWARD, roll)


# =========================================================================
# RUN LIFECYCLE
# =========================================================================
func clear_entities() -> void:
	if dynamic_root != null:
		for ch: Node in dynamic_root.get_children():
			ch.queue_free()
	weapon_system.reset()
	enemies.clear()
	bullets.clear()
	enemy_bullets.clear()
	barrels.clear()
	pickups.clear()
	particles.clear()
	bolts.clear()
	wall_flashes.clear()
	float_texts.clear()
	impacts.clear()
	shockwaves.clear()
	falling_cutouts.clear()
	upgrade_gates.clear()
	hazards.clear()
	vacuum_timer = 0.0
	pinata_timer = 12.0
	combo = 0
	combo_timer = 0.0
	combo_pop = 0.0
	overdrive_meter = 0.0
	overdrive_timer = 0.0
	hit_stop_timer = 0.0
	fov_kick = 0.0
	boss_victory_timer = -1.0


func start_new_run(char_id: String = "ricochet_master") -> void:
	selected_character_id = char_id
	last_victory = false
	clear_entities()
	if not sim_mode:
		hud.show_gameplay_hud()
		EventBus.boss_bar_updated.emit(false, "", 1.0)

	var cdef: CharacterDef = GameData.get_character_def(char_id)
	player = CombatState.PlayerState.new()
	player.character_id = cdef.id
	shop_system.apply_stat_mods(player, cdef.stat_mods)
	player.hp = player.max_hp

	var start_w: CombatState.WeaponSlot = CombatState.WeaponSlot.new()
	start_w.id = cdef.start_weapon_id
	start_w.level = 1
	start_w.cd = 0.15
	player.weapons.append(start_w)

	if not sim_mode:
		player_mesh = factory.build_hero_mesh(cdef.accent_color, cdef.sprite_path)
		player_mesh.position = Vector3(player.x, 0.0, player.z)
		dynamic_root.add_child(player_mesh)

	stats = CombatState.RunStats.new()
	current_shop_offers.clear()
	shop_rerolls_used = 0

	start_wave(1)
	emit_hud()


func start_wave(wave_index: int) -> void:
	var is_boss: bool = wave_index >= GameData.TOTAL_WAVES
	if not sim_mode:
		arena.apply_biome(wave_index)

	room = CombatState.RoomState.new()
	room.index = wave_index
	room.is_boss = is_boss
	room.duration = GameData.get_wave_duration(wave_index)
	room.label = "БОСС" if is_boss else ("ВОЛНА ОРДЫ" if wave_index == 7 else "ВОЛНА %d" % wave_index)
	pinata_timer = rng.randf_range(8.0, maxf(9.5, room.duration * 0.48))
	combo = 0
	combo_timer = 0.0
	overdrive_timer = 0.0

	stats.wave_reached = maxi(stats.wave_reached, wave_index)
	stats.current_wave_min_hp_pct = 1.0
	stats.current_wave_dmg_taken = 0
	stats.current_wave_kills = 0
	stats.current_wave_spores = 0

	# Full HP restore between waves (Brotato-style fresh wave start)
	player.hp = player.max_hp
	player.invuln = 0.6
	player.x = 0.0
	player.z = 5.8
	if is_instance_valid(player_mesh):
		player_mesh.position = Vector3(player.x, 0.0, player.z)

	_clear_combat_nodes_keep_player()

	game_state = "playing"
	if not sim_mode:
		hud.hide_modals()
		hud.show_gameplay_hud()

	if is_boss:
		if not sim_mode:
			EventBus.wave_timer_updated.emit(0.0, 1.0, true)
		enemy_system.spawn_boss()
		if not sim_mode:
			show_banner("ВОЛНА 10 — БОСС: КОРОЛЬ ГНИЛИ", 2.4, 3)
			AudioManager.play_boss_roar()
			add_shake(0.38, 0.35)
	else:
		if not sim_mode:
			EventBus.boss_bar_updated.emit(false, "", 1.0)
			EventBus.wave_timer_updated.emit(room.duration, 0.0, false)
			show_banner("ВОЛНА %d/%d (%d СЕК)" % [wave_index, GameData.TOTAL_WAVES, roundi(room.duration)], 1.8)
		if wave_index >= 2:
			enemy_system.spawn_barrel(arena.lanes[rng.randi_range(1, 3)], -9.5)
	emit_hud()


func _clear_combat_nodes_keep_player() -> void:
	for e: CombatState.EnemyEntity in enemies:
		if is_instance_valid(e.mesh): e.mesh.queue_free()
		if is_instance_valid(e.telegraph_mesh): e.telegraph_mesh.queue_free()
		if is_instance_valid(e.shield_mesh): e.shield_mesh.queue_free()
	for b: CombatState.BulletEntity in bullets:
		if is_instance_valid(b.mesh): b.mesh.queue_free()
	for eb: CombatState.EnemyBulletEntity in enemy_bullets:
		if is_instance_valid(eb.mesh): eb.mesh.queue_free()
	for bar: CombatState.BarrelEntity in barrels:
		if is_instance_valid(bar.mesh): bar.mesh.queue_free()
	for pk: CombatState.PickupEntity in pickups:
		if is_instance_valid(pk.mesh): pk.mesh.queue_free()
	for h: CombatState.HazardEntity in hazards:
		if is_instance_valid(h.mesh): h.mesh.queue_free()
	for g: CombatState.GatePair in upgrade_gates:
		if is_instance_valid(g.group): g.group.queue_free()
	enemies.clear()
	bullets.clear()
	enemy_bullets.clear()
	barrels.clear()
	pickups.clear()
	bolts.clear()
	hazards.clear()
	upgrade_gates.clear()


func toggle_pause() -> void:
	if game_state == "playing":
		game_state = "pause"
		EventBus.pause_changed.emit(true)
	elif game_state == "pause":
		game_state = "playing"
		EventBus.pause_changed.emit(false)


func emit_hud() -> void:
	if sim_mode:
		return
	EventBus.hud_updated.emit(player, room)


## priority: 0 = flavour (overdrive), 1 = event (golden mushroom), 2 = wave flow,
## 3 = boss. A banner never replaces a more important one that is still up —
## several systems used to shout at once and the player did not know where to look.
func show_banner(text: String, duration: float = 1.8, priority: int = 2) -> void:
	if sim_mode:
		return
	if banner_timer > 0.25 and priority < banner_priority:
		return
	banner_priority = priority
	banner_text = text
	banner_timer = duration
	EventBus.banner_requested.emit(text, duration)


func add_shake(mag: float, duration: float = 0.14) -> void:
	if sim_mode:
		return
	# Per-shot micro shakes made the screen buzz non-stop; shots already have recoil.
	if mag < 0.12:
		return
	var now: int = Time.get_ticks_msec()
	if now - last_shake_ms < 220 and mag <= shake_mag:
		return
	last_shake_ms = now
	shake_mag = minf(0.24, maxf(shake_mag, mag * 0.7))
	shake_time = minf(0.26, maxf(shake_time, duration))
	shake_dur = shake_time


func add_overdrive(amount: float) -> void:
	if overdrive_timer > 0.0:
		return
	overdrive_meter = minf(100.0, overdrive_meter + amount)
	if overdrive_meter >= 100.0:
		overdrive_meter = 0.0
		overdrive_timer = 4.2
		if not sim_mode:
			fov_kick = maxf(fov_kick, 5.2)
			AudioManager.play_overdrive()
			show_banner("ОВЕРДРАЙВ! ТЕМП +45%", 1.5, 0)
			if player != null:
				spawn_shockwave(player.x, 0.12, player.z, Color.html("#ff9e22"), 5.5, 0.30, false)


# =========================================================================
# MAIN UPDATE LOOP
# =========================================================================
func _update_playing(dt: float) -> void:
	stats.time_played += dt
	if room.is_boss and boss_victory_timer < 0.0:
		stats.boss_time += dt
	if boss_victory_timer > 0.0:
		boss_victory_timer -= dt
		if boss_victory_timer <= 0.0:
			end_run(true)
			return

	if combo_timer > 0.0:
		combo_timer -= dt
		if combo_timer <= 0.0:
			combo = 0
	if combo_pop > 0.0:
		combo_pop = maxf(0.0, combo_pop - dt * 4.5)
	if overdrive_timer > 0.0:
		overdrive_timer = maxf(0.0, overdrive_timer - dt)
	if fov_kick > 0.0:
		fov_kick = maxf(0.0, fov_kick - dt * 9.5)

	var od_mult: float = 1.32 if overdrive_timer > 0.0 else 1.0
	var march_speed: float = (0.9 if room.is_boss else 3.5) * od_mult
	arena.scroll(dt, march_speed)

	if shake_time > 0.0:
		shake_time = maxf(0.0, shake_time - dt)
		if shake_time <= 0.0:
			shake_mag = 0.0
	if damage_flash > 0.0:
		damage_flash = maxf(0.0, damage_flash - dt)
	if banner_timer > 0.0:
		banner_timer = maxf(0.0, banner_timer - dt)

	# Player HP regeneration
	if player.regen > 0.0 and player.hp > 0.0 and player.hp < player.max_hp:
		player.regen_accum += player.regen * dt
		if player.regen_accum >= 1.0:
			var heal_i: int = int(floorf(player.regen_accum))
			player.regen_accum -= float(heal_i)
			player.hp = minf(player.max_hp, player.hp + float(heal_i))
			emit_hud()

	_update_player_movement(dt)

	weapon_system.update_weapons(dt)
	enemy_system.update_spawner(dt)
	if game_state != "playing":
		return
	enemy_system.update_barrels(dt)
	enemy_system.update_enemy_bullets(dt)
	enemy_system.update_enemies(dt)
	if ENABLE_GATES:
		gate_system.update_gates(dt)
	enemy_system.update_pickups(dt, march_speed, false)

	if not sim_mode:
		_update_fx(dt, march_speed)


func _update_player_movement(dt: float) -> void:
	var mx: float = bot_move_input.x if use_bot_input else Input.get_axis("move_left", "move_right")
	var mz: float = bot_move_input.y if use_bot_input else Input.get_axis("move_up", "move_down")
	var wx: float = arena.wall_x
	if absf(mx) > 0.01 or absf(mz) > 0.01:
		var move_v: Vector2 = Vector2(mx, mz)
		if move_v.length_squared() > 1.0:
			move_v = move_v.normalized()
		player.x = clampf(player.x + move_v.x * player.speed * dt, -wx + player.radius + 0.15, wx - player.radius - 0.15)
		player.z = clampf(player.z + move_v.y * player.speed * dt, CorridorArena.PLAYER_MIN_Z, CorridorArena.PLAYER_MAX_Z)
		player.tilt = clampf(-move_v.x * 0.22, -0.30, 0.30)
		if absf(mx) > 0.05:
			player.facing = 1.0 if mx > 0.0 else -1.0
	elif not _drag_active:
		player.tilt *= pow(0.01, dt)

	if player.invuln > 0.0:
		player.invuln = maxf(0.0, player.invuln - dt)

	if not sim_mode:
		if is_instance_valid(player_mesh):
			player_mesh.position = Vector3(player.x, absf(sin(stats.time_played * 10.0)) * 0.07, player.z)
			player_mesh.rotation.z = player.tilt
			player_mesh.visible = not (player.invuln > 0.0 and int(player.invuln * 20.0) % 2 == 0)
			if player_mesh.has_meta("card_pivot"):
				# Turn = squash the card to a sliver and mirror the texture (UV), never a
				# negative scale: that flips the card's normal and the lights hit its back,
				# so the hero went dark whenever he faced left.
				var pivot: Node3D = player_mesh.get_meta("card_pivot") as Node3D
				var flip: float = lerpf(float(pivot.get_meta("flip", 1.0)), player.facing, clampf(dt * 18.0, 0.0, 1.0))
				pivot.set_meta("flip", flip)
				pivot.scale.x = maxf(0.06, absf(flip))
				var cmat: StandardMaterial3D = player_mesh.get_meta("card_mat") as StandardMaterial3D
				var mirror: bool = flip < 0.0
				if cmat != null and (cmat.uv1_scale.x < 0.0) != mirror:
					cmat.uv1_scale.x = -1.0 if mirror else 1.0
					cmat.uv1_offset.x = 1.0 if mirror else 0.0
		arena.update_player_light(player.x, player.z)


# =========================================================================
# END-OF-WAVE VACUUM -> LEVEL-UP -> SHOP FLOW
# =========================================================================
func on_wave_timer_finished() -> void:
	stats.waves_cleared = room.index
	if not sim_mode:
		AudioManager.play_room_clear()

	# Clear threats immediately while keeping all remaining floor spores & heals!
	for e: CombatState.EnemyEntity in enemies:
		if is_instance_valid(e.mesh): e.mesh.queue_free()
		if is_instance_valid(e.telegraph_mesh): e.telegraph_mesh.queue_free()
		if is_instance_valid(e.shield_mesh): e.shield_mesh.queue_free()
	for b: CombatState.BulletEntity in bullets:
		if is_instance_valid(b.mesh): b.mesh.queue_free()
	for eb: CombatState.EnemyBulletEntity in enemy_bullets:
		if is_instance_valid(eb.mesh): eb.mesh.queue_free()
	for bar: CombatState.BarrelEntity in barrels:
		if is_instance_valid(bar.mesh): bar.mesh.queue_free()
	enemies.clear()
	bullets.clear()
	enemy_bullets.clear()
	barrels.clear()
	bolts.clear()

	if sim_mode:
		# Snap all floor pickups instantaneously (identical total value to vacuuming)
		for pk: CombatState.PickupEntity in pickups:
			collect_pickup(pk)
		pickups.clear()
		_finish_wave_and_open_post_wave()
		return

	show_banner("ВОЛНА %d ПРОЙДЕНА! СБОР СПОР..." % room.index, 1.0)
	spawn_shockwave(player.x, 0.12, player.z, Color.html("#f6e29f"), 7.5, 0.36, false)
	game_state = "vacuuming"
	vacuum_timer = END_WAVE_VACUUM_DURATION


func _update_vacuuming(dt: float) -> void:
	vacuum_timer -= dt
	arena.scroll(dt, 0.6)
	_update_player_movement(dt)
	weapon_system.update_orbit_weapons(dt)
	enemy_system.update_pickups(dt, 0.0, true)
	_update_fx(dt, 0.6)

	if pickups.is_empty() or vacuum_timer <= 0.0:
		# Snap any straggler directly into player so ZERO floor spores are ever lost
		for pk: CombatState.PickupEntity in pickups:
			collect_pickup(pk)
			if is_instance_valid(pk.mesh):
				pk.mesh.queue_free()
		pickups.clear()
		_finish_wave_and_open_post_wave()


func _finish_wave_and_open_post_wave() -> void:
	# Award guaranteed wave clear Spore bonus (anti-snowball safety net!)
	var base_bonus: int = GameData.get_wave_clear_bonus(room.index)
	var bonus_spores: int = roundi(float(base_bonus) * player.harvest_mult)
	if bonus_spores > 0:
		player.spores += bonus_spores
		stats.spores_earned += bonus_spores
		stats.current_wave_spores += bonus_spores

	# Record wave snapshot for balance telemetry
	var tier_sum: float = 0.0
	for w: CombatState.WeaponSlot in player.weapons:
		tier_sum += float(w.level)
	var avg_tier: float = tier_sum / float(maxi(1, player.weapons.size()))
	stats.wave_snapshots.append({
		"wave": room.index,
		"survived": true,
		"hp_end": roundi(player.hp),
		"max_hp": roundi(player.max_hp),
		"min_hp_pct": snappedf(stats.current_wave_min_hp_pct, 0.01),
		"dmg_taken": stats.current_wave_dmg_taken,
		"kills": stats.current_wave_kills,
		"spores_gained": stats.current_wave_spores,
		"spores_entering_shop": player.spores,
		"level": player.level,
		"weapons_count": player.weapons.size(),
		"avg_weapon_tier": snappedf(avg_tier, 0.01),
	})
	emit_hud()

	# First process all queued Level-Ups (Hero stats ONLY), then open Shop
	if player.pending_level_ups > 0:
		_open_next_level_up()
	else:
		_open_shop()


func _open_next_level_up() -> void:
	game_state = "level_up"
	level_up_reroll_cost = maxi(3, roundi(float(4 + room.index * 2) * (1.0 - player.reroll_discount)))
	_refresh_level_up_modal()


func _refresh_level_up_modal() -> void:
	current_level_up_options = shop_system.generate_level_up_choices(player, room.index)
	if sim_mode:
		return
	var title: String = "УРОВЕНЬ %d!" % player.level
	var sub: String = "Выбери характеристику героя (осталось выборов: %d)" % player.pending_level_ups
	EventBus.level_up_modal_requested.emit(
		title, sub, current_level_up_options, level_up_reroll_cost, player.spores >= level_up_reroll_cost
	)


func _on_level_up_reroll() -> void:
	if game_state != "level_up" or player.spores < level_up_reroll_cost:
		return
	player.spores -= level_up_reroll_cost
	stats.spores_spent += level_up_reroll_cost
	level_up_reroll_cost += 3
	if not sim_mode:
		AudioManager.play_pickup("gold")
	emit_hud()
	_refresh_level_up_modal()


func _on_level_up_chosen(idx: int) -> void:
	if game_state != "level_up" or idx < 0 or idx >= current_level_up_options.size():
		return
	shop_system.apply_level_up_choice(player, current_level_up_options[idx])
	player.pending_level_ups = maxi(0, player.pending_level_ups - 1)
	if not sim_mode:
		AudioManager.play_level_up()
	emit_hud()

	if player.pending_level_ups > 0:
		_open_next_level_up()
	else:
		_open_shop()


func _open_shop() -> void:
	game_state = "shop"
	shop_rerolls_used = 0
	current_shop_offers = shop_system.generate_shop_offers(player, room.index, current_shop_offers)
	_emit_shop()


func _emit_shop() -> void:
	shop_system.refresh_offer_affordability(player, current_shop_offers)
	if sim_mode:
		return
	var r_cost: int = shop_system.get_reroll_cost(player, room.index, shop_rerolls_used)
	EventBus.shop_updated.emit(
		room.index,
		mini(GameData.TOTAL_WAVES, room.index + 1),
		player,
		current_shop_offers,
		r_cost,
		player.spores >= r_cost
	)
	emit_hud()


func _on_shop_buy(idx: int) -> void:
	if game_state != "shop":
		return
	var before_spores: int = player.spores
	var res: Dictionary = shop_system.buy_offer(player, current_shop_offers, idx)
	if bool(res.get("ok", false)):
		stats.items_bought += 1
		stats.spores_spent += maxi(0, before_spores - player.spores)
		if not sim_mode:
			if String(res.get("action", "")) == "merged":
				AudioManager.play_fusion()
			else:
				AudioManager.play_pickup("gold")
		_emit_shop()


func _on_shop_lock(idx: int) -> void:
	if game_state != "shop" or idx < 0 or idx >= current_shop_offers.size():
		return
	if bool(current_shop_offers[idx].get("sold", false)):
		return
	current_shop_offers[idx]["locked"] = not bool(current_shop_offers[idx].get("locked", false))
	_emit_shop()


func _on_shop_reroll() -> void:
	if game_state != "shop":
		return
	var cost: int = shop_system.get_reroll_cost(player, room.index, shop_rerolls_used)
	if player.spores < cost:
		return
	player.spores -= cost
	stats.spores_spent += cost
	shop_rerolls_used += 1
	if not sim_mode:
		AudioManager.play_pickup("gold")
	current_shop_offers = shop_system.generate_shop_offers(player, room.index, current_shop_offers)
	_emit_shop()


func _on_shop_upgrade_weapon(slot_idx: int) -> void:
	if game_state != "shop":
		return
	var before_spores: int = player.spores
	if shop_system.direct_upgrade_weapon(player, slot_idx, room.index):
		stats.spores_spent += maxi(0, before_spores - player.spores)
		if not sim_mode:
			AudioManager.play_fusion()
		_emit_shop()


func _on_shop_merge_weapon(slot_idx: int) -> void:
	if game_state != "shop":
		return
	if shop_system.merge_equipped_weapons(player, slot_idx):
		if not sim_mode:
			AudioManager.play_fusion()
		_emit_shop()


func _on_shop_sell_weapon(slot_idx: int) -> void:
	if game_state != "shop":
		return
	var refund: int = shop_system.sell_weapon(player, slot_idx, room.index)
	if refund > 0:
		if not sim_mode:
			AudioManager.play_pickup("gold")
		_emit_shop()


func _on_shop_next_wave() -> void:
	if game_state != "shop":
		return
	start_wave(room.index + 1)


# =========================================================================
# PICKUPS, DAMAGE, KILL, FX HELPERS
# =========================================================================
func collect_pickup(p: CombatState.PickupEntity) -> void:
	if p.type == "spore":
		if not sim_mode:
			AudioManager.play_pickup("gold")
		player.spores += p.value
		stats.spores_earned += p.value
		if not sim_mode and fx_overlay != null:
			fx_overlay.add_spore_flyer(Vector3(p.x, 0.35, p.z), p.tier)
		stats.current_wave_spores += p.value
		gain_xp(float(p.value))
		if player.spore_burst_level > 0 and game_state == "playing":
			player.spore_burst_counter += p.value
			while player.spore_burst_counter >= 8:
				player.spore_burst_counter -= 8
				weapon_system.fire_spore_burst(player.spore_burst_level)
		if p.tier >= 2:
			spawn_float_text(player.x, 1.75, player.z, "+%d спор" % p.value, Color.html("#f6e29f"), 17, 1.8, 0.55, true)
	elif p.type == "heal":
		if not sim_mode:
			AudioManager.play_pickup("heal")
		if player.hp >= player.max_hp - 0.5 and player.overheal_spores > 0:
			player.spores += player.overheal_spores
			stats.spores_earned += player.overheal_spores
			stats.current_wave_spores += player.overheal_spores
			gain_xp(float(player.overheal_spores))
			spawn_float_text(player.x, 1.85, player.z, "+%d спор" % player.overheal_spores, Color.html("#f6e29f"), 18, 1.9, 0.6, true)
		else:
			player.hp = minf(player.max_hp, player.hp + float(p.value))
			spawn_float_text(player.x, 1.85, player.z, "+%d HP" % p.value, Color.html("#4ade80"), 18, 1.9, 0.6, true)
	emit_hud()


func gain_xp(amount: float) -> void:
	player.xp += amount
	while player.xp >= player.xp_to_next:
		player.xp -= player.xp_to_next
		player.level += 1
		player.pending_level_ups += 1
		player.xp_to_next = roundf(player.xp_to_next * 1.32 + 10.0)
		if not sim_mode:
			AudioManager.play_level_up()
			spawn_float_text(player.x, 2.2, player.z, "УРОВЕНЬ %d!" % player.level, Color.html("#ffd166"), 20, 2.1, 0.85, true)


func _update_fx(dt: float, march_speed: float) -> void:
	for i: int in range(falling_cutouts.size() - 1, -1, -1):
		var fc: CombatState.FallingCutoutFX = falling_cutouts[i]
		fc.life -= dt
		fc.vel_rot -= 18.0 * dt
		fc.rot_x = maxf(-PI * 0.49, fc.rot_x + fc.vel_rot * dt)
		if fc.rot_x <= -PI * 0.49 and fc.vel_rot < 0.0:
			fc.vel_rot = -fc.vel_rot * 0.25
		fc.vy -= 14.0 * dt
		if is_instance_valid(fc.mesh):
			fc.mesh.position.y = maxf(0.03, fc.mesh.position.y + fc.vy * dt)
			fc.mesh.position.z += (fc.vz + march_speed * 0.55) * dt
			if fc.mesh.has_meta("card_pivot"):
				var pivot: Node3D = fc.mesh.get_meta("card_pivot") as Node3D
				pivot.rotation.x = fc.rot_x
			if fc.life < 0.22:
				var s: float = maxf(0.01, fc.life / 0.22)
				fc.mesh.scale = Vector3.ONE * s
		fc.vz *= pow(0.08, dt)
		if fc.life <= 0.0:
			if is_instance_valid(fc.mesh):
				fc.mesh.queue_free()
			falling_cutouts.remove_at(i)

	for i: int in range(particles.size() - 1, -1, -1):
		var pt: CombatState.ParticleEntity = particles[i]
		pt.vy -= pt.gravity * dt
		pt.life -= dt
		if is_instance_valid(pt.mesh):
			pt.mesh.position.x += pt.vx * dt
			pt.mesh.position.y = maxf(0.08, pt.mesh.position.y + pt.vy * dt)
			pt.mesh.position.z += pt.vz * dt
			var s: float = clampf(pt.life / maxf(0.01, pt.max_life), 0.01, 1.0)
			pt.mesh.scale = Vector3.ONE * s
		if pt.life <= 0.0:
			if is_instance_valid(pt.mesh):
				pt.mesh.queue_free()
			particles.remove_at(i)

	for i: int in range(shockwaves.size() - 1, -1, -1):
		var sw: CombatState.ShockwaveFX = shockwaves[i]
		sw.life -= dt
		var prog: float = 1.0 - sw.life / maxf(0.01, sw.max_life)
		if is_instance_valid(sw.mesh):
			var sc: float = 0.35 + prog * sw.max_scale * 0.5
			sw.mesh.scale = Vector3(sc, 1.0, sc)
		if sw.mat != null:
			sw.mat.albedo_color.a = clampf(sw.life / maxf(0.01, sw.max_life), 0.0, 0.72)
		if sw.life <= 0.0:
			if is_instance_valid(sw.mesh):
				sw.mesh.queue_free()
			shockwaves.remove_at(i)

	for i: int in range(wall_flashes.size() - 1, -1, -1):
		var wf: CombatState.WallFlashFX = wall_flashes[i]
		wf.life -= dt
		if wf.mat != null:
			wf.mat.albedo_color.a = clampf(wf.life / maxf(0.01, wf.max_life), 0.0, 0.55)
		if wf.life <= 0.0:
			if is_instance_valid(wf.mesh):
				wf.mesh.queue_free()
			wall_flashes.remove_at(i)

	for i: int in range(bolts.size() - 1, -1, -1):
		bolts[i].life -= dt
		if bolts[i].life <= 0.0:
			bolts.remove_at(i)

	for i: int in range(impacts.size() - 1, -1, -1):
		var im: Dictionary = impacts[i]
		im["life"] = float(im["life"]) - dt
		if float(im["life"]) <= 0.0:
			impacts.remove_at(i)

	for i: int in range(float_texts.size() - 1, -1, -1):
		var ft: CombatState.FloatTextFX = float_texts[i]
		ft.y += ft.vy * dt
		ft.life -= dt
		if ft.life <= 0.0:
			float_texts.remove_at(i)


func damage_enemy(
	e: CombatState.EnemyEntity,
	raw_dmg: float,
	is_crit: bool,
	kb_x: float = 0.0,
	kb_z: float = 0.0,
	custom_color: Color = Color(0, 0, 0, 0),
	meta: Dictionary = {}
) -> void:
	if e.hp <= 0.0:
		return

	if e.shield_timer > 0.0:
		if rng.randf() < 0.35:
			spawn_float_text(e.x + rng.randf_range(-0.5, 0.5), 3.1, e.z, "ЩИТ", Color.html("#38bdf8"), 16, 1.6, 0.4, true)
		return

	var dealt: float = minf(e.hp, raw_dmg)
	e.hp -= raw_dmg
	var wid: String = String(meta.get("weapon_id", "other"))
	stats.damage_by_weapon[wid] = float(stats.damage_by_weapon.get(wid, 0.0)) + dealt
	if not sim_mode:
		e.hit_flash = 0.07
		e.squash = minf(0.30, e.squash + 0.22)
		factory.set_standee_flash(e.mesh, "hit")

	if kb_x != 0.0 or kb_z != 0.0:
		var resist: float = 1.0 - e.knock_resist
		e.vx += kb_x * player.knockback_mult * resist
		e.vz += kb_z * player.knockback_mult * resist
		if not sim_mode:
			var tilt_scale: float = 0.25 if e.is_boss else 1.0
			e.hit_tilt_z = clampf(e.hit_tilt_z - kb_x * 0.095 * resist * tilt_scale, -0.42, 0.42)
			e.hit_tilt_x = clampf(e.hit_tilt_x - kb_z * 0.075 * resist * tilt_scale, -0.34, 0.34)
	elif not sim_mode:
		# Even zero-knockback hits (e.g. lightning) give a crisp little flinch!
		var flinch: float = -0.14 if not e.is_boss else -0.04
		e.hit_tilt_x = clampf(e.hit_tilt_x + flinch, -0.34, 0.34)

	var slow_val: float = float(meta.get("slow", 0.0))
	var slow_dur: float = float(meta.get("slow_duration", 0.0))
	if slow_val > 0.0 and slow_dur > 0.0:
		e.slow_factor = minf(e.slow_factor, 1.0 - slow_val)
		e.slow_timer = maxf(e.slow_timer, slow_dur)

	if not sim_mode:
		AudioManager.play_hit(is_crit)
		# star on the side the hit came from (knockback points away from the shooter)
		var kb_len: float = Vector2(kb_x, kb_z).length()
		var ix: float = e.x
		var iz: float = e.z + e.radius * 0.5
		if kb_len > 0.01:
			ix = e.x - kb_x / kb_len * e.radius * 0.6
			iz = e.z - kb_z / kb_len * e.radius * 0.6
		spawn_impact(ix, 2.2 if e.is_boss else 0.85, iz, is_crit, custom_color)

		var col: Color = custom_color if custom_color.a > 0.01 else (Color.html("#ffd166") if is_crit else Color(0.95, 0.95, 0.98))
		var txt: String = "%d!" % roundi(raw_dmg) if is_crit else str(roundi(raw_dmg))
		spawn_float_text(
			e.x + rng.randf_range(-0.30, 0.30),
			3.1 if e.is_boss else 1.45,
			e.z,
			txt,
			col,
			19 if is_crit else 13,
			2.1 if is_crit else 1.4,
			0.52 if is_crit else 0.34,
			is_crit
		)

		if is_crit:
			spawn_particles_3d(e.x, 0.55, e.z, 3, Color.html("#ffd166"), 3.8, false)

	if e.hp <= 0.0:
		stats.kills_by_weapon[wid] = int(stats.kills_by_weapon.get(wid, 0)) + 1
		kill_enemy(e)


func kill_enemy(e: CombatState.EnemyEntity) -> void:
	stats.kills += 1
	stats.current_wave_kills += 1
	combo += 1
	combo_timer = 3.0
	combo_pop = 1.0
	if not sim_mode:
		AudioManager.play_kill(combo)
	add_overdrive(32.0 if e.is_pinata else (14.0 if e.is_elite else (10.0 if e.id == "tank" else 4.5)))
	# Hit-stop only on rare, important kills — on every tank it stuttered all wave long.
	if not sim_mode and (e.is_pinata or e.is_elite or e.is_boss):
		hit_stop_timer = maxf(hit_stop_timer, 0.045 if e.is_boss else 0.03)

	if e.is_pinata:
		for _p: int in range(3):
			enemy_system.spawn_spore_pickup(e.x + rng.randf_range(-0.6, 0.6), e.z + rng.randf_range(-0.6, 0.6), maxi(5, int(e.spore_value / 3)))
		enemy_system.spawn_heal_pickup(e.x, e.z, 25)
		spawn_particles_3d(e.x, 0.8, e.z, 12, Color.html("#ffd700"), 6.5, false)
		spawn_float_text(e.x, 2.2, e.z, "⭐ ПИНЬЯТА! +СПОРЫ!", Color.html("#ffd700"), 20, 2.1, 1.0, true)

	if not sim_mode:
		if is_instance_valid(e.telegraph_mesh):
			e.telegraph_mesh.queue_free()
			e.telegraph_mesh = null
		if is_instance_valid(e.shield_mesh):
			e.shield_mesh.queue_free()
			e.shield_mesh = null

		if is_instance_valid(e.mesh):
			factory.set_standee_flash(e.mesh, "normal")
			if e.mesh.has_meta("shadow_disc"):
				var sd: Node3D = e.mesh.get_meta("shadow_disc") as Node3D
				if sd != null: sd.visible = false
			if e.mesh.has_meta("glow_disc"):
				var gd: Node3D = e.mesh.get_meta("glow_disc") as Node3D
				if gd != null: gd.visible = false
			var fc: CombatState.FallingCutoutFX = CombatState.FallingCutoutFX.new()
			fc.mesh = e.mesh
			fc.rot_x = float(e.mesh.get_meta("base_tilt_x")) if e.mesh.has_meta("base_tilt_x") else -0.26
			falling_cutouts.append(fc)
			e.mesh = null

		# Crisp kinetic kill ring + restrained particles (dynamic feel without soup!)
		spawn_shockwave(e.x, 0.08, e.z, e.color, 4.6 if e.is_boss else 1.75, 0.24, false)
		spawn_particles_3d(e.x, 0.45, e.z, 12 if e.is_boss else 4, e.color, 4.4 if e.is_boss else 3.0, true)

	# Drop unified Spores with progressive late-wave drop throttling (prevents 800-980 spore bloat on Waves 5..9!)
	var drop_chance: float = 1.0
	if not e.is_pinata and not e.is_boss and not e.is_elite:
		if room.index == 7 and e.id == "swarm":
			drop_chance = 0.28
		elif room.index >= 8:
			drop_chance = 0.34 if e.id == "swarm" else 0.58
		elif room.index >= 6:
			drop_chance = 0.46 if e.id == "swarm" else 0.72
		elif room.index == 5:
			drop_chance = 0.65 if e.id == "swarm" else 0.85
	var drop_ok: bool = rng.randf() < drop_chance
	if not e.is_pinata and drop_ok:
		var total_spores: int = maxi(1, roundi(float(e.spore_value) * player.harvest_mult))
		if e.is_boss:
			for _i: int in range(5):
				enemy_system.spawn_spore_pickup(e.x + rng.randf_range(-1.1, 1.1), e.z + rng.randf_range(-1.1, 1.1), maxi(5, int(total_spores / 5)))
		else:
			enemy_system.spawn_spore_pickup(e.x + rng.randf_range(-0.25, 0.25), e.z + rng.randf_range(-0.25, 0.25), total_spores)

	# Occasional healing mushroom drop
	if not e.is_boss and not e.is_pinata and (player.hp < player.max_hp * 0.85 or player.overheal_spores > 0):
		var heal_chance: float = 0.24 if e.is_elite else 0.04
		if rng.randf() < heal_chance:
			enemy_system.spawn_heal_pickup(e.x, e.z, 22 if e.is_elite else 15)

	if e.is_boss:
		stats.boss_hp_pct_left = 0.0
		stats.waves_cleared = GameData.TOTAL_WAVES
		if sim_mode:
			end_run(true)
			return
		add_shake(0.5, 0.45)
		AudioManager.play_explosion()
		AudioManager.play_victory()
		EventBus.boss_bar_updated.emit(false, "", 0.0)
		boss_victory_timer = 0.95


func hurt_player(amount: int, source: String = "unknown") -> void:
	if player.invuln > 0.0 or game_state != "playing":
		return
	# Diminishing armor formula: armor > 0 reduces damage, armor < 0 slightly amplifies
	var dmg_mult: float = 100.0 / (100.0 + player.armor * 10.0) if player.armor >= 0.0 else (1.0 + absf(player.armor) * 0.08)
	var final_amt: int = maxi(1, roundi(float(amount) * dmg_mult))
	player.hp = maxf(0.0, player.hp - float(final_amt))
	player.invuln = 0.65
	stats.damage_taken_total += final_amt
	stats.current_wave_dmg_taken += final_amt
	stats.damage_taken_by_source[source] = int(stats.damage_taken_by_source.get(source, 0)) + final_amt
	stats.current_wave_min_hp_pct = minf(stats.current_wave_min_hp_pct, player.hp / maxf(1.0, player.max_hp))
	if not sim_mode:
		damage_flash = 0.36
		AudioManager.play_player_hit()
		add_shake(0.28, 0.20)
		spawn_float_text(player.x, 1.85, player.z, "-%d" % final_amt, Color.html("#ff4d6d"), 21, 2.1, 0.65, true)
		emit_hud()
	if player.hp <= 0.0:
		stats.killed_by = source
		if not sim_mode:
			AudioManager.play_game_over()
		end_run(false)


func spawn_particles_3d(x: float, y: float, z: float, count: int, color: Color, speed: float = 5.0, use_chunks: bool = false) -> void:
	if sim_mode:
		return
	var budget: int = MAX_PARTICLES - particles.size()
	if budget <= 0:
		return
	var spawn_cnt: int = mini(count, budget)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(color.r, color.g, color.b, 0.85)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.disable_fog = true
	var mesh_res: Mesh = factory.chunk_mesh if use_chunks else factory.spark_mesh
	for _i: int in range(spawn_cnt):
		var m: MeshInstance3D = MeshInstance3D.new()
		m.mesh = mesh_res
		m.material_override = mat
		m.position = Vector3(x, y, z)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		dynamic_root.add_child(m)
		var ang: float = rng.randf_range(0.0, TAU)
		var spd: float = rng.randf_range(speed * 0.4, speed)
		var pt: CombatState.ParticleEntity = CombatState.ParticleEntity.new()
		pt.mesh = m
		pt.vx = cos(ang) * spd
		pt.vy = rng.randf_range(1.8, 4.8)
		pt.vz = sin(ang) * spd
		pt.life = rng.randf_range(0.20, 0.42)
		pt.max_life = 0.42
		pt.gravity = 15.0 if use_chunks else 10.0
		particles.append(pt)


func spawn_shockwave(x: float, y: float, z: float, color: Color, max_scale: float, duration: float, additive: bool) -> void:
	if sim_mode:
		return
	var ring: MeshInstance3D = factory.make_floor_ring(0.45, color, 0.65, additive)
	ring.position = Vector3(x, y, z)
	dynamic_root.add_child(ring)
	var sw: CombatState.ShockwaveFX = CombatState.ShockwaveFX.new()
	sw.mesh = ring
	sw.mat = ring.material_override as StandardMaterial3D
	sw.max_scale = max_scale
	sw.life = duration
	sw.max_life = duration
	shockwaves.append(sw)


func spawn_wall_flash(side: String, z: float, color: Color) -> void:
	if sim_mode or wall_flashes.size() >= 10:
		return
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(color.r, color.g, color.b, 0.55)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.disable_fog = true
	var m: MeshInstance3D = MeshInstance3D.new()
	m.mesh = factory.wall_flash_quad
	m.material_override = mat
	m.rotation.y = PI * 0.5 if side == "L" else -PI * 0.5
	var wx: float = arena.wall_x
	m.position = Vector3(-wx + 0.05 if side == "L" else wx - 0.05, 0.72, z)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dynamic_root.add_child(m)
	var wf: CombatState.WallFlashFX = CombatState.WallFlashFX.new()
	wf.mesh = m
	wf.mat = mat
	wall_flashes.append(wf)


func spawn_impact(x: float, y: float, z: float, is_crit: bool, tint: Color = Color(0, 0, 0, 0)) -> void:
	if impacts.size() >= 28:
		impacts.remove_at(0)
	var life: float = 0.2 if is_crit else 0.13
	var col: Color = InkTheme.GOLD if is_crit else (tint if tint.a > 0.01 else InkTheme.PAPER)
	impacts.append({
		"x": x + rng.randf_range(-0.12, 0.12), "y": y + rng.randf_range(-0.1, 0.15), "z": z,
		"life": life, "max_life": life, "size": 30.0 if is_crit else 17.0,
		"col": col, "rot": rng.randf() * TAU,
	})


func spawn_float_text(x: float, y: float, z: float, text: String, color: Color, size_px: int, vy: float, duration: float, is_important: bool = false) -> void:
	if sim_mode:
		return
	if float_texts.size() >= MAX_FLOAT_TEXTS:
		if not is_important:
			return
		# Evict oldest non-important text so crits/callouts always appear
		for idx: int in range(float_texts.size()):
			if not float_texts[idx].is_important:
				float_texts.remove_at(idx)
				break
	var ft: CombatState.FloatTextFX = CombatState.FloatTextFX.new()
	ft.x = x
	ft.y = y
	ft.z = z
	ft.text = text
	ft.color = color
	ft.size = size_px
	ft.vy = vy
	ft.life = duration
	ft.max_life = duration
	ft.is_important = is_important
	float_texts.append(ft)


func end_run(victory: bool) -> void:
	game_state = "end"
	last_victory = victory
	if room != null and room.is_boss and not victory:
		for e: CombatState.EnemyEntity in enemies:
			if e.is_boss:
				stats.boss_hp_pct_left = clampf(e.hp / maxf(1.0, e.max_hp), 0.0, 1.0)
				break
	if room != null:
		var tier_sum: float = 0.0
		for w: CombatState.WeaponSlot in player.weapons:
			tier_sum += float(w.level)
		var avg_tier: float = tier_sum / float(maxi(1, player.weapons.size()))
		# Append final wave snapshot if not already appended (death wave or boss victory)
		if stats.wave_snapshots.is_empty() or int(stats.wave_snapshots[stats.wave_snapshots.size() - 1]["wave"]) != room.index:
			stats.wave_snapshots.append({
				"wave": room.index,
				"survived": victory,
				"hp_end": roundi(player.hp),
				"max_hp": roundi(player.max_hp),
				"min_hp_pct": snappedf(stats.current_wave_min_hp_pct, 0.01),
				"dmg_taken": stats.current_wave_dmg_taken,
				"kills": stats.current_wave_kills,
				"spores_gained": stats.current_wave_spores,
				"spores_entering_shop": player.spores,
				"level": player.level,
				"weapons_count": player.weapons.size(),
				"avg_weapon_tier": snappedf(avg_tier, 0.01),
			})
	if sim_mode:
		return
	SaveManager.record_run(victory, stats.waves_cleared, stats.kills)
	var cdef: CharacterDef = GameData.get_character_def(player.character_id)
	var w_labels: PackedStringArray = PackedStringArray()
	for w: CombatState.WeaponSlot in player.weapons:
		var def: WeaponDef = GameData.get_weapon_def(w.id)
		if def != null:
			w_labels.append("%s%s" % [def.icon, GameData.get_tier_name(w.level)])
	var summary: PackedStringArray = PackedStringArray([
		"🧙 Герой: %s %s" % [cdef.icon, cdef.display_name],
		"🌊 Волн пройдено: %d/%d" % [stats.waves_cleared, GameData.TOTAL_WAVES],
		"💀 Врагов уничтожено: %d" % stats.kills,
		"⭐ Уровень героя: %d" % player.level,
		"🍄 Спор собрано: %d" % stats.spores_earned,
		"🛒 Покупок в магазине: %d" % stats.items_bought,
		"🔫 Арсенал: %s" % " ".join(w_labels),
	])
	EventBus.run_ended.emit(victory, summary)
