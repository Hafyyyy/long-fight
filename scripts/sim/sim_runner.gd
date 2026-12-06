extends Node

const BotControllerScript: GDScript = preload("res://scripts/sim/bot_controller.gd")
const DEFAULT_DT: float = 0.05
const MAX_BOSS_TIME: float = 240.0
const MAX_TICKS_PER_RUN: int = 20000

var game: MainGame = null
var bot: Variant = null


func _ready() -> void:
	AudioManager.muted = true
	game = MainGame.new()
	game.sim_mode = true
	game.use_bot_input = true
	add_child(game)
	bot = BotControllerScript.new()
	call_deferred("_run_cli")


func _parse_args() -> Dictionary:
	var out: Dictionary = {}
	for raw: String in OS.get_cmdline_user_args():
		if raw.begins_with("--"):
			var body: String = raw.substr(2)
			var eq: int = body.find("=")
			if eq >= 0:
				out[body.substr(0, eq)] = body.substr(eq + 1)
			else:
				out[body] = "true"
	return out


func _run_cli() -> void:
	var args: Dictionary = _parse_args()
	var out_path: String = String(args.get("out", ""))
	var jobs: Array[Dictionary] = []

	if args.has("jobs-file"):
		var jf_path: String = String(args["jobs-file"])
		var f: FileAccess = FileAccess.open(jf_path, FileAccess.READ)
		if f == null:
			push_error("SIM_ERROR: Cannot open jobs-file: %s" % jf_path)
			get_tree().quit(2)
			return
		var parsed: Variant = JSON.parse_string(f.get_as_text())
		f.close()
		if parsed is Array:
			for item: Variant in parsed:
				if item is Dictionary:
					jobs.append(item as Dictionary)
	else:
		var runs: int = int(args.get("runs", "10"))
		var seed_start: int = int(args.get("seed-start", "1"))
		var char_id: String = String(args.get("character", "ricochet_master"))
		var skill: String = String(args.get("skill", "average"))
		var build: String = String(args.get("build", "synergy"))
		var dt: float = float(args.get("dt", str(DEFAULT_DT)))
		for i: int in range(runs):
			jobs.append({
				"seed": seed_start + i,
				"character": char_id,
				"skill": skill,
				"build": build,
				"dt": dt,
				"tag": String(args.get("tag", "cli")),
			})

	var out_file: FileAccess = null
	if out_path != "":
		DirAccess.make_dir_recursive_absolute(out_path.get_base_dir())
		out_file = FileAccess.open(out_path, FileAccess.WRITE)
		if out_file == null:
			push_error("SIM_ERROR: Cannot open output file: %s" % out_path)
			get_tree().quit(3)
			return

	var t0: int = Time.get_ticks_msec()
	var wins: int = 0
	for job: Dictionary in jobs:
		var rec: Dictionary = _execute_run(job)
		if bool(rec.get("victory", false)):
			wins += 1
		var line: String = JSON.stringify(rec)
		if out_file != null:
			out_file.store_line(line)
		else:
			print(line)

	if out_file != null:
		out_file.flush()
		out_file.close()

	var elapsed_ms: int = Time.get_ticks_msec() - t0
	print("SIM_DONE runs=%d wins=%d elapsed_ms=%d" % [jobs.size(), wins, elapsed_ms])
	get_tree().quit(0)


func _execute_run(job: Dictionary) -> Dictionary:
	var seed_val: int = int(job.get("seed", 1))
	var char_id: String = String(job.get("character", "ricochet_master"))
	var skill: String = String(job.get("skill", "average"))
	var build: String = String(job.get("build", "synergy"))
	var dt: float = float(job.get("dt", DEFAULT_DT))
	var tag: String = String(job.get("tag", "default"))

	game.set_sim_seed(seed_val)
	bot.configure(skill, build, seed_val)
	game.start_new_run(char_id)

	var ticks: int = 0
	while game.game_state != "end" and ticks < MAX_TICKS_PER_RUN:
		if game.game_state == "playing":
			game.bot_move_input = bot.compute_move(game, dt)
			game._update_playing(dt)
			ticks += 1
			if game.room != null and game.room.is_boss and game.stats.boss_time >= MAX_BOSS_TIME:
				game.stats.killed_by = "boss_timeout"
				game.end_run(false)
				break
		elif game.game_state == "level_up" or game.game_state == "shop":
			bot.handle_post_wave(game)
		elif game.game_state == "vacuuming":
			game._update_vacuuming(dt)
			ticks += 1
		else:
			break

	var final_weapons: Array[Dictionary] = []
	for w: CombatState.WeaponSlot in game.player.weapons:
		final_weapons.append({"id": w.id, "tier": w.level})

	var dmg_by_w: Dictionary = {}
	for k: Variant in game.stats.damage_by_weapon.keys():
		dmg_by_w[String(k)] = roundi(float(game.stats.damage_by_weapon[k]))

	return {
		"seed": seed_val,
		"tag": tag,
		"character": char_id,
		"skill": skill,
		"build": build,
		"victory": game.last_victory,
		"reached_boss": game.stats.wave_reached >= GameData.TOTAL_WAVES,
		"wave_reached": game.stats.wave_reached,
		"waves_cleared": game.stats.waves_cleared,
		"killed_by": game.stats.killed_by,
		"time_played": snappedf(game.stats.time_played, 0.1),
		"boss_time": snappedf(game.stats.boss_time, 0.1),
		"boss_hp_pct_left": snappedf(game.stats.boss_hp_pct_left, 0.01),
		"kills": game.stats.kills,
		"level": game.player.level,
		"spores_earned": game.stats.spores_earned,
		"spores_spent": game.stats.spores_spent,
		"spores_left": game.player.spores,
		"items_bought": game.stats.items_bought,
		"damage_taken": game.stats.damage_taken_total,
		"damage_taken_by_source": game.stats.damage_taken_by_source,
		"damage_by_weapon": dmg_by_w,
		"kills_by_weapon": game.stats.kills_by_weapon,
		"final_weapons": final_weapons,
		"owned_items": game.player.owned_items,
		"final_stats": {
			"max_hp": roundi(game.player.max_hp),
			"armor": snappedf(game.player.armor, 0.1),
			"regen": snappedf(game.player.regen, 0.1),
			"dmg_mult": snappedf(game.player.dmg_mult, 0.01),
			"atk_spd_mult": snappedf(game.player.atk_spd_mult, 0.01),
			"crit_chance": snappedf(game.player.crit_chance, 0.01),
			"speed": snappedf(game.player.speed, 0.1),
			"harvest_mult": snappedf(game.player.harvest_mult, 0.01),
			"luck": roundi(game.player.luck),
		},
		"waves": game.stats.wave_snapshots,
	}
