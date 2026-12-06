class_name ItemDef
extends Resource

@export var id: String = ""
@export var display_name: String = ""
@export var icon: String = ""
@export var icon_path: String = ""
@export var rarity: String = "common" # common | uncommon | rare
@export var base_price: int = 20
@export var tags: PackedStringArray = PackedStringArray()
@export var pros_text: String = ""
@export var cons_text: String = ""
@export var stack_limit: int = 99
@export var mods: Dictionary = {}
