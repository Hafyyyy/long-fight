extends Node

signal hud_updated(player_state: Variant, room_state: Variant)
signal wave_timer_updated(time_left: float, progress_pct: float, is_boss: bool)
signal boss_bar_updated(visible: bool, boss_name: String, hp_ratio: float)
signal banner_requested(text: String, duration: float)
signal level_up_modal_requested(title: String, subtitle: String, options: Array, reroll_cost: int, can_reroll: bool)
signal shop_updated(wave_completed: int, next_wave: int, player_state: Variant, offers: Array, reroll_cost: int, can_reroll: bool)
signal pause_changed(is_paused: bool)
signal run_ended(victory: bool, summary_lines: PackedStringArray)
signal mute_changed(is_muted: bool)
