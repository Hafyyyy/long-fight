class_name WeaponDef
extends Resource

@export var id: String = ""
@export var display_name: String = ""
@export var icon: String = ""
@export var icon_path: String = ""
@export var color: Color = Color.WHITE
@export var desc: String = ""
@export var upgrade_desc: String = ""
@export var is_fusion: bool = false
@export var requires: PackedStringArray = PackedStringArray()
@export var level_mods: Dictionary = {} # Kept for backward compatibility; unused in Tier I-IV mode
@export var tags: PackedStringArray = PackedStringArray()
@export var base_price: int = 24

@export var max_level: int = 4 # Tier I..IV
@export var cooldown: float = 0.6
@export var damage: float = 15.0
@export var speed: float = 440.0
@export var radius: float = 6.0
@export var bounces: int = 0
@export var pierce: int = 0
@export var knockback: float = 95.0
@export var count: int = 1
@export var spread: float = 0.16
@export var life: float = 2.6

# Special weapon properties
@export var range_dist: float = 270.0
@export var chains: int = 0
@export var chain_range: float = 115.0
@export var chain_damage: float = 0.0
@export var slow: float = 0.0
@export var slow_duration: float = 0.0
@export var shatter_on_kill: bool = false
@export var explode_on_hit: bool = false
@export var explode_on_end: bool = false
@export var explode_radius: float = 64.0
@export var shock_aura_radius: float = 0.0
@export var shock_damage: float = 0.0
