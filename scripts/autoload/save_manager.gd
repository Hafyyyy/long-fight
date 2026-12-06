extends Node

const SAVE_PATH: String = "user://save.cfg"

var is_muted: bool = false
var runs_played: int = 0
var victories: int = 0
var best_rooms: int = 0
var total_kills: int = 0


func _ready() -> void:
	load_data()


func load_data() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	is_muted = bool(cfg.get_value("settings", "muted", false))
	runs_played = int(cfg.get_value("stats", "runs_played", 0))
	victories = int(cfg.get_value("stats", "victories", 0))
	best_rooms = int(cfg.get_value("stats", "best_rooms", 0))
	total_kills = int(cfg.get_value("stats", "total_kills", 0))


func save_data() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	cfg.set_value("settings", "muted", is_muted)
	cfg.set_value("stats", "runs_played", runs_played)
	cfg.set_value("stats", "victories", victories)
	cfg.set_value("stats", "best_rooms", best_rooms)
	cfg.set_value("stats", "total_kills", total_kills)
	cfg.save(SAVE_PATH)


func set_muted(value: bool) -> void:
	is_muted = value
	save_data()


func record_run(victory: bool, rooms_cleared: int, kills: int) -> void:
	runs_played += 1
	if victory:
		victories += 1
	best_rooms = maxi(best_rooms, rooms_cleared)
	total_kills += kills
	save_data()
