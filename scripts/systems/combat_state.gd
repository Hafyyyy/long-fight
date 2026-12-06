class_name CombatState
extends RefCounted


class WeaponSlot:
	var id: String = ""
	var level: int = 1 # Tier I..IV (1..4)
	var cd: float = 0.15
	var shot_count: int = 0
	var recoil: float = 0.0
	var muzzle_flip: float = 0.0
	var muzzle_flash: float = 0.0
	var squash_x: float = 1.0
	var squash_y: float = 1.0
	var aim_angle: float = -PI * 0.5
	var world_x: float = 0.0
	var world_z: float = 0.0
	var vel_x: float = 0.0
	var vel_z: float = 0.0
	var orbit_ready: bool = false


class PlayerState:
	var character_id: String = "ricochet_master"
	var x: float = 0.0
	var z: float = 6.2
	var radius: float = 0.56
	var hp: float = 100.0
	var max_hp: float = 100.0
	var armor: float = 0.0
	var regen: float = 0.0
	var regen_accum: float = 0.0
	var base_speed: float = 7.8
	var speed_mult: float = 1.0
	var speed: float = 7.8

	# Unified currency & XP ("Споры")
	var spores: int = 0 # Shop currency (also aliased via gold for compat)
	var xp: float = 0.0
	var xp_to_next: float = 16.0
	var level: int = 1
	var pending_level_ups: int = 0

	# Combat & physics stats
	var dmg_mult: float = 1.0
	var atk_spd_mult: float = 1.0
	var crit_chance: float = 0.08
	var crit_mult: float = 1.75
	var knockback_mult: float = 1.0
	var bonus_bounces: int = 0
	var bonus_pierce: int = 0
	var bonus_projectiles: int = 0
	var area_mult: float = 1.0
	var proj_speed_mult: float = 1.0

	# Pickup & economy stats
	var base_pickup_radius: float = 2.7
	var pickup_radius_mult: float = 1.0
	var pickup_radius: float = 2.7
	var harvest_mult: float = 1.0
	var reroll_discount: float = 0.0
	var luck: float = 0.0
	var overheal_spores: int = 0
	var spore_burst_level: int = 0
	var spore_burst_counter: int = 0

	var invuln: float = 0.0
	var tilt: float = 0.0
	var facing: float = 1.0 # +1.0 facing right (+X), -1.0 facing left (-X)
	var weapons: Array[WeaponSlot] = []
	var max_weapons: int = 4
	var owned_items: Dictionary = {} # item_id -> count
	var build_tags: Dictionary = {} # tag -> weight count

	func recalc_derived() -> void:
		max_hp = maxf(30.0, max_hp)
		hp = clampf(hp, 0.0, max_hp)
		speed = clampf(base_speed * maxf(0.45, speed_mult), 3.6, 15.0)
		dmg_mult = maxf(0.35, dmg_mult)
		atk_spd_mult = clampf(atk_spd_mult, 0.40, 3.8)
		crit_chance = clampf(crit_chance, 0.0, 0.85)
		crit_mult = maxf(1.25, crit_mult)
		knockback_mult = maxf(0.25, knockback_mult)
		area_mult = clampf(area_mult, 0.65, 2.4)
		proj_speed_mult = clampf(proj_speed_mult, 0.65, 2.2)
		pickup_radius = clampf(base_pickup_radius * maxf(0.45, pickup_radius_mult), 1.25, 7.5)
		harvest_mult = maxf(0.40, harvest_mult)
		reroll_discount = clampf(reroll_discount, 0.0, 0.60)
		bonus_bounces = clampi(bonus_bounces, 0, 6)
		bonus_pierce = clampi(bonus_pierce, 0, 6)
		bonus_projectiles = clampi(bonus_projectiles, 0, 3)


class RoomState:
	var index: int = 1 # Wave 1..10
	var is_boss: bool = false
	var elapsed: float = 0.0
	var duration: float = 20.0
	var wave_timer: float = 0.35
	var wave_count: int = 0
	var barrel_timer: float = 3.5
	var clearing: bool = false
	var hp_mult: float = 1.0
	var gold_mult: float = 1.0
	var barrel_rate: float = 1.0
	var bonus_upgrade: bool = false
	var elite_chance_bonus: float = 0.0
	var enemy_speed_mult: float = 1.0
	var label: String = "Волна 1"


class RunStats:
	var kills: int = 0
	var spores_earned: int = 0
	var spores_spent: int = 0
	var items_bought: int = 0
	var waves_cleared: int = 0
	var wave_reached: int = 1
	var time_played: float = 0.0
	var boss_time: float = 0.0
	var boss_hp_pct_left: float = 1.0
	var damage_taken_total: int = 0
	var killed_by: String = ""
	var damage_by_weapon: Dictionary = {} # weapon_id -> float
	var kills_by_weapon: Dictionary = {} # weapon_id -> int
	var damage_taken_by_source: Dictionary = {} # source -> int
	var wave_snapshots: Array[Dictionary] = []
	var current_wave_min_hp_pct: float = 1.0
	var current_wave_dmg_taken: int = 0
	var current_wave_kills: int = 0
	var current_wave_spores: int = 0


class EnemyEntity:
	var id: String = "swarm"
	var display_name: String = ""
	var mesh: Node3D = null
	var telegraph_mesh: MeshInstance3D = null
	var shield_mesh: MeshInstance3D = null
	var x: float = 0.0
	var z: float = -19.5
	var vx: float = 0.0
	var vz: float = 0.0
	var radius: float = 0.48
	var base_scale: float = 1.0
	var hp: float = 32.0
	var max_hp: float = 32.0
	var speed: float = 2.40
	var damage: float = 10.0
	var knock_resist: float = 0.08
	var spore_value: int = 2
	var color: Color = Color.RED
	var hit_flash: float = 0.0
	var slow_timer: float = 0.0
	var slow_factor: float = 1.0
	var shock_timer: float = 0.0
	var brittle_timer: float = 0.0
	var burn_timer: float = 0.0
	var burn_dps: float = 0.0
	var burn_tick: float = 0.0
	var bleed_timer: float = 0.0
	var bleed_pct: float = 0.0
	var bleed_tick: float = 0.0
	var stun_timer: float = 0.0
	var stun_immune: float = 0.0
	var shield_timer: float = 0.0
	var squash: float = 0.0
	var hit_tilt_x: float = 0.0
	var hit_tilt_z: float = 0.0
	var hop_phase: float = 0.0
	var ai_state: String = "march"
	var ai_timer: float = 1.0
	var charge_dx: float = 0.0
	var charge_dz: float = 1.0
	var is_elite: bool = false
	var is_boss: bool = false
	var is_pinata: bool = false
	var pinata_dir: float = 1.0
	var phase2: bool = false
	var pattern_idx: int = 0


class BulletEntity:
	var weapon_id: String = ""
	var weapon_level: int = 1
	var mesh: Node3D = null
	var x: float = 0.0
	var z: float = 0.0
	var vx: float = 0.0
	var vz: float = 0.0
	var radius: float = 0.24
	var scale_mult: float = 1.0
	var damage: float = 15.0
	var color: Color = Color.CYAN
	var bounces: int = 0
	var pierce: int = 0
	var knockback: float = 2.5
	var slow: float = 0.0
	var slow_duration: float = 0.0
	var life: float = 2.6
	var max_life: float = 2.6
	var hit_ids: Dictionary = {} # Object -> true
	var enemies_hit: int = 0
	var is_saw: bool = false
	var bounce_squash: float = 0.0
	var explode_on_hit: bool = false
	var explode_on_end: bool = false
	var explode_radius: float = 2.6


class EnemyBulletEntity:
	var mesh: Node3D = null
	var x: float = 0.0
	var z: float = 0.0
	var vx: float = 0.0
	var vz: float = 0.0
	var radius: float = 0.25
	var damage: float = 15.0
	var bounces: int = 0
	var life: float = 4.5
	var source: String = "enemy_bullet"


class BarrelEntity:
	var mesh: Node3D = null
	var x: float = 0.0
	var z: float = 0.0
	var radius: float = 0.56
	var hp: float = 26.0
	var hit_flash: float = 0.0


class PickupEntity:
	var type: String = "spore" # spore | heal
	var tier: int = 1 # 1 (1..4), 2 (5..24), 3 (25+)
	var variant: int = 0 # 0..3 visual variant for tier 1
	var mesh: Node3D = null
	var x: float = 0.0
	var z: float = 0.0
	var vx: float = 0.0
	var vz: float = 0.0
	var pop_timer: float = 0.22 # Short initial hop after spawn
	var value: int = 1
	var radius: float = 0.30
	var magnetized: bool = false
	var merging: bool = false
	var merge_target: PickupEntity = null
	var merge_timer: float = 0.0
	var bob_phase: float = 0.0


class ParticleEntity:
	var mesh: MeshInstance3D = null
	var vx: float = 0.0
	var vy: float = 0.0
	var vz: float = 0.0
	var life: float = 0.4
	var max_life: float = 0.4
	var gravity: float = 12.0


class BoltFX:
	var x1: float = 0.0
	var z1: float = 0.0
	var x2: float = 0.0
	var z2: float = 0.0
	var color: Color = Color.YELLOW
	var life: float = 0.16
	var max_life: float = 0.16


class WallFlashFX:
	var mesh: MeshInstance3D = null
	var mat: StandardMaterial3D = null
	var life: float = 0.14
	var max_life: float = 0.14


class FloatTextFX:
	var x: float = 0.0
	var y: float = 1.5
	var z: float = 0.0
	var text: String = ""
	var color: Color = Color.WHITE
	var size: int = 15
	var vy: float = 1.6
	var life: float = 0.4
	var max_life: float = 0.4
	var is_important: bool = false


class ShockwaveFX:
	var mesh: MeshInstance3D = null
	var mat: StandardMaterial3D = null
	var max_scale: float = 2.6
	var life: float = 0.26
	var max_life: float = 0.26


class FallingCutoutFX:
	var mesh: Node3D = null
	var rot_x: float = -0.26
	var vel_rot: float = -4.2
	var vy: float = 1.6
	var vz: float = -2.2
	var life: float = 0.56
	var max_life: float = 0.56


class HazardEntity:
	var type: String = ""
	var mesh: Node3D = null
	var mat: StandardMaterial3D = null
	var x: float = 0.0
	var z: float = 0.0
	var radius: float = 2.0
	var damage: float = 10.0
	var life: float = 2.0
	var max_life: float = 2.0
	var tick: float = 0.2


class DelayedShot:
	var slot: WeaponSlot = null
	var delay: float = 0.15


class GateSide:
	var mesh: MeshInstance3D = null
	var mat: StandardMaterial3D = null
	var floor_strip: MeshInstance3D = null
	var floor_mat: StandardMaterial3D = null
	var label_3d: Label3D = null
	var sub_label_3d: Label3D = null
	var opt: GateUpgradeDef = null
	var value: int = 0
	var pop: float = 0.0


class GatePair:
	var group: Node3D = null
	var left: GateSide = null
	var right: GateSide = null
	var z: float = -19.5
	var speed: float = 2.55
	var triggered: bool = false
