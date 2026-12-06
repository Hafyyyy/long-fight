class_name GameHUD
extends CanvasLayer

signal start_pressed(character_id: String)
signal mute_pressed
signal pause_pressed
signal resume_pressed
signal restart_pressed
signal level_up_chosen(index: int)
signal level_up_reroll_pressed
signal shop_buy_pressed(index: int)
signal shop_lock_pressed(index: int)
signal shop_reroll_pressed
signal shop_upgrade_weapon_pressed(slot_index: int)
signal shop_merge_weapon_pressed(slot_index: int)
signal shop_sell_weapon_pressed(slot_index: int)
signal shop_next_wave_pressed

var _root: Control = null
var _tex_cache: Dictionary = {} # String -> Texture2D

func _get_icon_tex(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if not _tex_cache.has(path):
		_tex_cache[path] = load(path) as Texture2D
	return _tex_cache[path] as Texture2D

# Gameplay HUD containers
var _hud_top: Control = null
var _hud_bottom: Control = null
var _boss_bar_wrap: Control = null

# Gameplay HUD widgets — same ink & paper look as the shop
var _spores_box: InkBox = null
var _lbl_spores: Label = null
var _lbl_wave: Label = null
var _timer_box: InkBox = null
var _lbl_timer: Label = null
var _last_secs: int = -1
var _weapons_box: HBoxContainer = null
var _weapons_sig: String = ""
var _btn_mute: InkBox = null
var _lbl_boss_name: Label = null
var _boss_fill: ColorRect = null
var _hp_orb: HpOrb = null
var _lbl_lvl: Label = null
var _xp_fill: ColorRect = null
var _last_spores: int = -1

# --- Start Screen ---
var _screen_start: Control = null
var _selected_char_id: String = "ricochet_master"
var _char_buttons: Dictionary = {} # char_id -> InkBox
var _hero_holder: Control = null
var _hero_sprite: TextureRect = null
var _char_name: Label = null
var _char_sub: Label = null
var _char_weapon_art: TextureRect = null
var _char_weapon_name: Label = null
var _char_pros: Label = null
var _char_cons: Label = null
var _char_card: InkBox = null

# --- Level Up Screen ---
var _screen_level_up: Control = null
var _lvl_title: Label = null
var _lvl_sub: Label = null
var _lvl_list: VBoxContainer = null
var _lvl_reroll: InkBox = null
var _lvl_reroll_ok: bool = false
var _lvl_was_open: bool = false

# Shop screen («Список» layout — see scripts/ui/shop_screen.gd)
var _screen_shop: ShopScreen = null
var _safe_top: float = 14.0
var _safe_bottom: float = 16.0

# --- Pause & End Screens ---
var _screen_pause: Control = null
var _screen_end: Control = null
var _end_stamp: InkBox = null
var _end_stamp_lbl: Label = null
var _end_title: Label = null
var _end_hero: TextureRect = null
var _end_rows: VBoxContainer = null
var _end_arsenal: HBoxContainer = null
var _end_anim: Array[Control] = []
var _last_player: CombatState.PlayerState = null


func _ready() -> void:
	layer = 10
	_build_ui()
	_connect_bus()
	show_start_screen()


func _connect_bus() -> void:
	EventBus.hud_updated.connect(_on_hud_updated)
	EventBus.wave_timer_updated.connect(_on_wave_timer_updated)
	EventBus.boss_bar_updated.connect(_on_boss_bar)
	EventBus.level_up_modal_requested.connect(_on_level_up_modal)
	EventBus.shop_updated.connect(_on_shop_updated)
	EventBus.pause_changed.connect(_on_pause_changed)
	EventBus.run_ended.connect(_on_run_ended)
	EventBus.mute_changed.connect(_on_mute_changed)


func show_start_screen() -> void:
	_set_hud_visible(false)
	_screen_level_up.visible = false
	_screen_shop.visible = false
	_hide_screen(_screen_pause)
	_hide_screen(_screen_end)
	_boss_bar_wrap.visible = false
	_select_character(_selected_char_id)
	if not _screen_start.visible:
		_show_screen(_screen_start)
		var i: int = 0
		for cid: String in _char_buttons.keys():
			InkTheme.anim_in(_char_buttons[cid] as Control, 0.12 + 0.05 * float(i))
			i += 1
		InkTheme.anim_in(_char_card, 0.08, "fade")


func show_gameplay_hud() -> void:
	_hide_screen(_screen_start)
	_hide_screen(_screen_level_up)
	_screen_shop.visible = false
	_hide_screen(_screen_pause)
	_hide_screen(_screen_end)
	_lvl_was_open = false
	_set_hud_visible(true)


func hide_modals() -> void:
	_hide_screen(_screen_level_up)
	_lvl_was_open = false
	_screen_shop.visible = false
	_hide_screen(_screen_pause)


## Screens fade in/out instead of popping. A screen that is fading out
## no longer catches taps, so the next one is usable right away.
func _show_screen(s: Control) -> void:
	_kill_fade(s)
	_set_tree_input(s, true)
	if s.visible and s.modulate.a >= 0.99:
		return
	if not s.visible:
		s.modulate.a = 0.0
		s.visible = true
	var tw: Tween = s.create_tween()
	tw.tween_property(s, "modulate:a", 1.0, 0.18)
	s.set_meta("fade_tw", tw)


func _hide_screen(s: Control) -> void:
	_kill_fade(s)
	if not s.visible:
		return
	_set_tree_input(s, false)
	var tw: Tween = s.create_tween()
	tw.tween_property(s, "modulate:a", 0.0, 0.14)
	tw.tween_callback(func() -> void:
		s.visible = false
		s.modulate.a = 1.0
	)
	s.set_meta("fade_tw", tw)


func _kill_fade(s: Control) -> void:
	if s.has_meta("fade_tw"):
		var tw: Tween = s.get_meta("fade_tw") as Tween
		if tw != null and tw.is_valid():
			tw.kill()
		s.remove_meta("fade_tw")


## While a screen fades out its backdrop lets taps through to what is under it.
func _set_tree_input(s: Control, on: bool) -> void:
	for ch: Node in s.get_children():
		var c: ColorRect = ch as ColorRect
		if c != null:
			c.mouse_filter = Control.MOUSE_FILTER_STOP if on else Control.MOUSE_FILTER_IGNORE


func _set_hud_visible(v: bool) -> void:
	_hud_top.visible = v
	_hud_bottom.visible = v


func _on_hud_updated(player_state: Variant, room_state: Variant) -> void:
	var p: CombatState.PlayerState = player_state as CombatState.PlayerState
	var r: CombatState.RoomState = room_state as CombatState.RoomState
	if p == null:
		return
	_last_player = p
	_lbl_spores.text = str(p.spores)
	if _last_spores >= 0 and p.spores != _last_spores:
		_bump(_spores_box, 1.12)
	_last_spores = p.spores
	if r != null:
		_lbl_wave.text = "БОСС" if r.is_boss else "ВОЛНА %d/%d" % [r.index, GameData.TOTAL_WAVES]
	_hp_orb.set_hp(p.hp, p.max_hp)
	_lbl_lvl.text = ("УР. %d +%d" % [p.level, p.pending_level_ups]) if p.pending_level_ups > 0 else ("УР. %d" % p.level)
	_xp_fill.anchor_right = clampf(p.xp / maxf(1.0, p.xp_to_next), 0.0, 1.0)

	# weapon chips: rebuild only when the loadout actually changes
	var sig: String = ""
	for w: CombatState.WeaponSlot in p.weapons:
		sig += "%s%d," % [w.id, w.level]
	if sig == _weapons_sig:
		return
	_weapons_sig = sig
	for ch: Node in _weapons_box.get_children():
		_weapons_box.remove_child(ch)
		ch.queue_free()
	for w: CombatState.WeaponSlot in p.weapons:
		var def: WeaponDef = GameData.get_weapon_def(w.id)
		if def == null:
			continue
		var chip: InkBox = InkBox.new()
		chip.fill = InkTheme.PAPER2
		chip.tier = w.level
		chip.border_w = 2.5
		chip.shadow = Vector2(2, 3)
		chip.pad = Vector4.ZERO
		chip.custom_minimum_size = Vector2(46, 46)
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var holder: Control = Control.new()
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.add_child(holder)
		var tex_r: TextureRect = TextureRect.new()
		tex_r.texture = _get_icon_tex(def.icon_path)
		tex_r.set_anchors_preset(Control.PRESET_FULL_RECT)
		tex_r.offset_left = 5.0
		tex_r.offset_top = 4.0
		tex_r.offset_right = -5.0
		tex_r.offset_bottom = -9.0
		tex_r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex_r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex_r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		tex_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(tex_r)
		var badge: PanelContainer = _ink_tag(GameData.get_tier_name(w.level), InkTheme.GOLD if w.level >= 4 else InkTheme.INK, InkTheme.INK if w.level >= 4 else InkTheme.PAPER, 10)
		badge.anchor_left = 1.0
		badge.anchor_right = 1.0
		badge.anchor_top = 1.0
		badge.anchor_bottom = 1.0
		badge.offset_left = -24.0
		badge.offset_right = -3.0
		badge.offset_top = -17.0
		badge.offset_bottom = -2.0
		holder.add_child(badge)
		_weapons_box.add_child(chip)


func _on_wave_timer_updated(time_left: float, _pct: float, is_boss: bool) -> void:
	if is_boss:
		_set_timer_look("БОСС", true)
		_last_secs = -1
		return
	var secs: int = maxi(0, ceili(time_left))
	var hurry: bool = secs <= 5
	_set_timer_look("0:%02d" % secs, hurry)
	# last seconds: the timer turns red and kicks on every tick
	if hurry and secs != _last_secs and secs > 0:
		_bump(_timer_box, 1.22)
	_last_secs = secs


func _set_timer_look(text: String, alarm: bool) -> void:
	_lbl_timer.text = text
	var fg: Color = InkTheme.PAPER if alarm else InkTheme.INK
	_timer_box.fill = InkTheme.BLOOD if alarm else InkTheme.PAPER
	_lbl_timer.add_theme_color_override("font_color", fg)
	_lbl_timer.add_theme_color_override("font_outline_color", fg)


func _on_boss_bar(vis: bool, boss_name: String, hp_ratio: float) -> void:
	_boss_bar_wrap.visible = vis
	_lbl_boss_name.text = boss_name.to_upper()
	_boss_fill.anchor_right = clampf(hp_ratio, 0.0, 1.0)


func _bump(n: Control, amount: float) -> void:
	n.pivot_offset = n.size * 0.5
	n.scale = Vector2(amount, amount)
	n.create_tween().tween_property(n, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _ink_tag(text: String, bg: Color, fg: Color, font_size: int) -> PanelContainer:
	var pc: PanelContainer = PanelContainer.new()
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = InkTheme.INK
	sb.set_border_width_all(2 if bg == InkTheme.GOLD else 0)
	sb.set_corner_radius_all(3)
	sb.content_margin_left = 4
	sb.content_margin_right = 4
	pc.add_theme_stylebox_override("panel", sb)
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l: Label = InkTheme.label(text, InkTheme.bold(), font_size, fg)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pc.add_child(l)
	return pc


func _on_shop_updated(wave_completed: int, next_wave: int, player_state: Variant, offers: Array, reroll_cost: int, can_reroll: bool) -> void:
	_screen_level_up.visible = false
	var p: CombatState.PlayerState = player_state as CombatState.PlayerState
	if p == null:
		return
	_screen_shop.update_shop(wave_completed, next_wave, p, offers, reroll_cost, can_reroll)


const STAT_COLORS: Dictionary = {
	"max_hp": Color("#ff8a8a"),
	"armor": Color("#9fc6e8"),
	"regen": Color("#a8e05f"),
	"move_speed": Color("#7fd4f5"),
	"damage": Color("#ff9a4d"),
	"attack_speed": Color("#ffcf3a"),
	"crit": Color("#ff7fb0"),
	"harvest": Color("#e8c26a"),
	"luck": Color("#b9e87a"),
}


func _on_level_up_modal(title: String, subtitle: String, options: Array, reroll_cost: int, can_reroll: bool) -> void:
	_screen_shop.visible = false
	_lvl_title.text = title
	_lvl_sub.text = subtitle
	_lvl_reroll_ok = can_reroll
	(_lvl_reroll.get_meta("sub") as Label).text = "%d спор" % reroll_cost
	_lvl_reroll.modulate.a = 1.0 if can_reroll else 0.45

	for ch: Node in _lvl_list.get_children():
		ch.queue_free()

	for i: int in range(options.size()):
		var opt: Dictionary = options[i] as Dictionary
		var card: InkBox = _level_card(opt)
		var captured_i: int = i
		InkTheme.tappable(card, func() -> void: level_up_chosen.emit(captured_i))
		_lvl_list.add_child(card)
		InkTheme.anim_in(card, 0.06 + 0.07 * float(i))

	if not _lvl_was_open:
		_show_screen(_screen_level_up)
		InkTheme.anim_in(_lvl_title, 0.0)
	_lvl_was_open = true


func _level_card(opt: Dictionary) -> InkBox:
	var tier: int = int(opt.get("tier", 1))
	var card: InkBox = InkTheme.box(InkTheme.PAPER, Vector2(0, 112))
	card.tier = tier
	card.pad = Vector4(18, 12, 18, 12) if tier <= 1 else Vector4(22, 16, 22, 16)
	var row: HBoxContainer = InkTheme.hbox(16)
	card.add_child(row)

	# the number is the icon: "+16", "+13%" in a coloured ink coin
	var desc: String = String(opt.get("desc", ""))
	var value: String = ""
	var rx: RegEx = RegEx.create_from_string("^[+\\-]?[0-9]+([.,][0-9]+)?%?")
	var m: RegExMatch = rx.search(desc)
	if m != null:
		value = m.get_string()
		desc = desc.substr(value.length()).strip_edges()
	var coin: InkBox = InkTheme.box(STAT_COLORS.get(String(opt.get("stat", "")), InkTheme.GOLD) as Color, Vector2(74, 74))
	coin.circle = true
	coin.shadow = Vector2(3, 3)
	coin.pad = Vector4.ZERO
	coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var vl: Label = InkTheme.label(value, InkTheme.display(), 34 if value.length() <= 3 else 28, InkTheme.INK, true)
	vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	coin.add_child(vl)
	row.add_child(coin)

	var body: VBoxContainer = InkTheme.vbox(0)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(body)
	var name_txt: String = String(opt.get("name", ""))
	var roman: String = GameData.get_tier_name(tier)
	if name_txt.ends_with(" " + roman):
		name_txt = name_txt.substr(0, name_txt.length() - roman.length() - 1)
	var top: HBoxContainer = InkTheme.hbox(8)
	body.add_child(top)
	var nl: Label = InkTheme.label(name_txt.to_upper(), InkTheme.display(), 40, InkTheme.INK, true)
	nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(nl)
	if tier > 1:
		var tag: Control = _ink_tag(roman, InkTheme.GOLD if tier >= 4 else InkTheme.INK, InkTheme.INK if tier >= 4 else InkTheme.PAPER, 13)
		tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top.add_child(tag)
	var dl: Label = InkTheme.label(desc, InkTheme.body(), 16, Color(InkTheme.INK, 0.82))
	dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dl.custom_minimum_size = Vector2(300, 0)
	body.add_child(dl)
	return card


func _on_pause_changed(is_paused: bool) -> void:
	if is_paused:
		_show_screen(_screen_pause)
	else:
		_hide_screen(_screen_pause)


func _on_run_ended(victory: bool, summary_lines: PackedStringArray) -> void:
	_hide_screen(_screen_level_up)
	_lvl_was_open = false
	_screen_shop.visible = false
	_end_stamp_lbl.text = "ПОБЕДА" if victory else "ПОРАЖЕНИЕ"
	_end_stamp.fill = InkTheme.GO if victory else InkTheme.BLOOD
	_end_stamp_lbl.add_theme_color_override("font_color", InkTheme.INK if victory else InkTheme.PAPER)
	_end_stamp_lbl.add_theme_color_override("font_outline_color", InkTheme.INK if victory else InkTheme.PAPER)
	_end_title.text = "КОРИДОР ЗАЧИЩЕН!" if victory else "ТЫ ПАЛ В КОРИДОРЕ"
	var cdef: CharacterDef = GameData.get_character_def(_selected_char_id)
	_end_hero.texture = InkTheme.tex(cdef.sprite_path)
	_end_hero.modulate = Color.WHITE if victory else Color(0.62, 0.62, 0.66)

	# summary lines look like "🌊 Волн пройдено: 3/10" — keep label + value,
	# drop the emoji; hero and arsenal are drawn as pictures instead.
	for ch: Node in _end_rows.get_children():
		ch.queue_free()
	for line: String in summary_lines:
		var parts: PackedStringArray = line.split(": ", false, 1)
		if parts.size() < 2:
			continue
		var key: String = parts[0]
		var sp: int = key.find(" ")
		if sp >= 0:
			key = key.substr(sp + 1)
		if key.begins_with("Герой") or key.begins_with("Арсенал"):
			continue
		_end_rows.add_child(_receipt_row(key, parts[1]))

	for ch: Node in _end_arsenal.get_children():
		ch.queue_free()
	if _last_player != null:
		for w: CombatState.WeaponSlot in _last_player.weapons:
			var def: WeaponDef = GameData.get_weapon_def(w.id)
			if def == null:
				continue
			var chip: InkBox = InkTheme.box(InkTheme.PAPER2, Vector2(56, 56))
			chip.tier = 1
			chip.border_w = 2.5
			chip.shadow = Vector2(2, 3)
			chip.pad = Vector4(5, 5, 5, 5)
			chip.add_child(InkTheme.sprite(def.icon_path, 40))
			var holder: Control = Control.new()
			holder.custom_minimum_size = Vector2(56, 56)
			holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
			holder.add_child(chip)
			chip.size = Vector2(56, 56)
			var tl: Label = InkTheme.hud_label(GameData.get_tier_name(w.level), InkTheme.display(), 24, InkTheme.GOLD)
			tl.position = Vector2(36, 30)
			holder.add_child(tl)
			_end_arsenal.add_child(holder)

	_show_screen(_screen_end)
	for i: int in range(_end_anim.size()):
		InkTheme.anim_in(_end_anim[i], 0.05 + 0.07 * float(i))
	# the stamp slams in last
	_end_stamp.scale = Vector2(2.2, 2.2)
	_end_stamp.modulate.a = 0.0
	var tw: Tween = _end_stamp.create_tween().set_parallel()
	tw.tween_property(_end_stamp, "scale", Vector2.ONE, 0.32).set_delay(0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_end_stamp, "modulate:a", 1.0, 0.12).set_delay(0.45)


func _receipt_row(key: String, value: String) -> Control:
	var row: HBoxContainer = InkTheme.hbox(8)
	var kl: Label = InkTheme.label(key, InkTheme.body(), 17, Color(InkTheme.INK, 0.78))
	kl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(kl)
	var vl: Label = InkTheme.label(value, InkTheme.display(), 34, InkTheme.INK, true)
	vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(vl)
	return row


func _on_mute_changed(is_muted: bool) -> void:
	if _btn_mute != null:
		(_btn_mute.get_meta("label") as Label).text = "ЗВУК: ВЫКЛ" if is_muted else "ЗВУК: ВКЛ"


func _select_character(char_id: String) -> void:
	var changed: bool = char_id != _selected_char_id
	_selected_char_id = char_id
	var cdef: CharacterDef = GameData.get_character_def(char_id)
	var wdef: WeaponDef = GameData.get_weapon_def(cdef.start_weapon_id)
	_hero_sprite.texture = InkTheme.tex(cdef.sprite_path)
	_char_name.text = cdef.display_name.to_upper()
	_char_sub.text = cdef.subtitle
	_char_weapon_art.texture = InkTheme.tex(wdef.icon_path) if wdef != null else null
	_char_weapon_name.text = wdef.display_name.to_upper() if wdef != null else ""
	_char_pros.text = cdef.pros_text
	_char_cons.text = cdef.cons_text

	for cid: String in _char_buttons.keys():
		var b: InkBox = _char_buttons[cid] as InkBox
		var is_sel: bool = cid == char_id
		b.fill = InkTheme.GOLD if is_sel else InkTheme.PAPER2
		b.shadow = Vector2(5, 6) if is_sel else Vector2(2, 3)
		b.border_w = 4.0 if is_sel else 2.5
		(b.get_meta("label") as Label).add_theme_color_override("font_color", InkTheme.INK if is_sel else Color(InkTheme.INK, 0.6))

	if changed:
		_hero_holder.pivot_offset = _hero_holder.size * Vector2(0.5, 1.0)
		_hero_holder.scale = Vector2(0.82, 1.12)
		_hero_holder.create_tween().tween_property(_hero_holder, "scale", Vector2.ONE, 0.42).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		_bump(_char_buttons[char_id] as Control, 1.1)
		_char_card.modulate.a = 0.0
		_char_card.create_tween().tween_property(_char_card, "modulate:a", 1.0, 0.2)


func _process(_delta: float) -> void:
	if _screen_start != null and _screen_start.visible and _hero_sprite != null:
		var t: float = float(Time.get_ticks_msec()) / 1000.0
		var breath: float = sin(t * 2.0)
		_hero_sprite.pivot_offset = _hero_sprite.size * Vector2(0.5, 1.0)
		_hero_sprite.position = Vector2(0.0, -3.0 * (breath + 1.0))
		_hero_sprite.rotation_degrees = sin(t * 1.0) * 2.0


# =========================================================================
# UI TREE CONSTRUCTION (Vertical Portrait 540x960 + Safe Area)
# =========================================================================
func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	var safe_top: float = 14.0
	var safe_bottom: float = 16.0
	var safe_rect: Rect2i = DisplayServer.get_display_safe_area()
	var win_size: Vector2i = DisplayServer.window_get_size()
	if win_size.y > 0 and safe_rect.size.y > 0:
		var scale_y: float = 960.0 / float(win_size.y)
		safe_top = maxf(safe_top, float(safe_rect.position.y) * scale_y)
		safe_bottom = maxf(safe_bottom, float(win_size.y - (safe_rect.position.y + safe_rect.size.y)) * scale_y)

	_safe_top = safe_top
	_safe_bottom = safe_bottom
	_build_top_hud(safe_top)
	_build_boss_bar(safe_top)
	_build_bottom_hud(safe_bottom)
	_build_start_screen()
	_build_level_up_modal()
	_build_shop_modal()
	_build_pause_modal()
	_build_end_modal()


func _build_top_hud(safe_top: float) -> void:
	# Top: spores + wave on the left, the wave timer in the middle, pause on the right.
	# Weapons moved to the bottom bar; sound moved into the pause menu.
	_hud_top = Control.new()
	_hud_top.anchor_right = 1.0
	_hud_top.offset_top = safe_top
	_hud_top.offset_bottom = safe_top + 70.0
	_hud_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_hud_top)

	_spores_box = InkBox.new()
	_spores_box.fill = InkTheme.GOLD
	_spores_box.circle = true
	_spores_box.border_w = 3.5
	_spores_box.shadow = Vector2(3, 4)
	_spores_box.pad = Vector4.ZERO
	_spores_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_spores_box.position = Vector2(12, 0)
	_spores_box.size = Vector2(60, 60)
	_spores_box.custom_minimum_size = Vector2(60, 60)
	_hud_top.add_child(_spores_box)
	var sv: VBoxContainer = VBoxContainer.new()
	sv.alignment = BoxContainer.ALIGNMENT_CENTER
	sv.add_theme_constant_override("separation", -7)
	sv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_spores_box.add_child(sv)
	_lbl_spores = InkTheme.label("0", InkTheme.display(), 32, InkTheme.INK, true)
	_lbl_spores.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sv.add_child(_lbl_spores)
	var sl: Label = InkTheme.label("СПОР", InkTheme.bold(), 9, InkTheme.INK)
	sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sv.add_child(sl)

	var wave_tag: InkBox = InkBox.new()
	wave_tag.fill = InkTheme.PAPER
	wave_tag.border_w = 2.5
	wave_tag.shadow = Vector2(2, 3)
	wave_tag.pad = Vector4(8, 2, 8, 3)
	wave_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wave_tag.position = Vector2(80, 16)
	wave_tag.rotation_degrees = -2.0
	_hud_top.add_child(wave_tag)
	_lbl_wave = InkTheme.label("ВОЛНА 1/10", InkTheme.bold(), 13, InkTheme.INK)
	wave_tag.add_child(_lbl_wave)

	_timer_box = InkBox.new()
	_timer_box.fill = InkTheme.PAPER
	_timer_box.border_w = 3.0
	_timer_box.shadow = Vector2(3, 4)
	_timer_box.pad = Vector4(14, -2, 14, 0)
	_timer_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_timer_box.anchor_left = 0.5
	_timer_box.anchor_right = 0.5
	_timer_box.offset_left = -52.0
	_timer_box.offset_right = 52.0
	_timer_box.offset_top = 2.0
	_timer_box.offset_bottom = 54.0
	_hud_top.add_child(_timer_box)
	_lbl_timer = InkTheme.label("0:20", InkTheme.display(), 46, InkTheme.INK, true)
	_lbl_timer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_timer.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_timer_box.add_child(_lbl_timer)

	var pause: InkBox = InkBox.new()
	pause.fill = InkTheme.PAPER
	pause.circle = true
	pause.border_w = 3.0
	pause.shadow = Vector2(2, 3)
	pause.hit_grow = 10.0
	pause.pad = Vector4.ZERO
	pause.anchor_left = 1.0
	pause.anchor_right = 1.0
	pause.offset_left = -12.0 - 46.0
	pause.offset_right = -12.0
	pause.offset_top = 6.0
	pause.offset_bottom = 52.0
	pause.mouse_filter = Control.MOUSE_FILTER_STOP
	_hud_top.add_child(pause)
	var bars: Control = Control.new()
	bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pause.add_child(bars)
	for bx: float in [16.0, 25.0]:
		var bar: ColorRect = ColorRect.new()
		bar.color = InkTheme.INK
		bar.position = Vector2(bx, 14.0)
		bar.size = Vector2(5.0, 18.0)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bars.add_child(bar)
	pause.gui_input.connect(func(ev: InputEvent) -> void:
		var mb: InputEventMouseButton = ev as InputEventMouseButton
		if mb != null and mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed:
			pause_pressed.emit()
	)


func _build_boss_bar(safe_top: float) -> void:
	_boss_bar_wrap = VBoxContainer.new()
	_boss_bar_wrap.anchor_left = 0.0
	_boss_bar_wrap.anchor_right = 1.0
	_boss_bar_wrap.offset_left = 48.0
	_boss_bar_wrap.offset_right = -48.0
	_boss_bar_wrap.offset_top = safe_top + 72.0
	_boss_bar_wrap.offset_bottom = safe_top + 118.0
	_boss_bar_wrap.add_theme_constant_override("separation", -4)
	_boss_bar_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_bar_wrap.visible = false
	_root.add_child(_boss_bar_wrap)

	_lbl_boss_name = InkTheme.hud_label("КОРОЛЬ ГНИЛИ", InkTheme.display(), 30)
	_lbl_boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_bar_wrap.add_child(_lbl_boss_name)

	var track: InkBox = InkBox.new()
	track.fill = InkTheme.PAPER2
	track.border_w = 3.0
	track.shadow = Vector2(3, 4)
	track.pad = Vector4(4, 4, 4, 4)
	track.custom_minimum_size = Vector2(0, 22)
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_bar_wrap.add_child(track)
	var holder: Control = Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track.add_child(holder)
	_boss_fill = ColorRect.new()
	_boss_fill.color = InkTheme.BLOOD
	_boss_fill.anchor_bottom = 1.0
	_boss_fill.anchor_right = 1.0
	_boss_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(_boss_fill)


func _build_bottom_hud(safe_bottom: float) -> void:
	# Bottom: round HP gauge, then weapons above the XP bar. Detailed stats live in «Статы».
	_hud_bottom = HBoxContainer.new()
	_hud_bottom.anchor_left = 0.0
	_hud_bottom.anchor_right = 1.0
	_hud_bottom.anchor_top = 1.0
	_hud_bottom.anchor_bottom = 1.0
	_hud_bottom.offset_left = 12.0
	_hud_bottom.offset_right = -12.0
	_hud_bottom.offset_top = -(safe_bottom + 78.0)
	_hud_bottom.offset_bottom = -safe_bottom
	_hud_bottom.add_theme_constant_override("separation", 12)
	_hud_bottom.alignment = BoxContainer.ALIGNMENT_END
	_hud_bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_hud_bottom)

	_hp_orb = HpOrb.new()
	_hp_orb.custom_minimum_size = Vector2(74, 74)
	_hp_orb.size_flags_vertical = Control.SIZE_SHRINK_END
	_hud_bottom.add_child(_hp_orb)

	var right_col: VBoxContainer = VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.size_flags_vertical = Control.SIZE_SHRINK_END
	right_col.add_theme_constant_override("separation", 8)
	right_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_bottom.add_child(right_col)

	_weapons_box = HBoxContainer.new()
	_weapons_box.add_theme_constant_override("separation", 8)
	_weapons_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_col.add_child(_weapons_box)

	var xp_row: HBoxContainer = HBoxContainer.new()
	xp_row.add_theme_constant_override("separation", 8)
	xp_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_col.add_child(xp_row)
	_lbl_lvl = InkTheme.hud_label("УР. 1", InkTheme.bold(), 13, InkTheme.GOLD)
	_lbl_lvl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	xp_row.add_child(_lbl_lvl)
	var xp_track: InkBox = InkBox.new()
	xp_track.fill = InkTheme.PAPER2
	xp_track.border_w = 2.5
	xp_track.shadow = Vector2(2, 3)
	xp_track.pad = Vector4(3, 3, 3, 3)
	xp_track.custom_minimum_size = Vector2(0, 16)
	xp_track.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	xp_track.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	xp_track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	xp_row.add_child(xp_track)
	var xp_holder: Control = Control.new()
	xp_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	xp_track.add_child(xp_holder)
	_xp_fill = ColorRect.new()
	_xp_fill.color = InkTheme.GOLD
	_xp_fill.anchor_bottom = 1.0
	_xp_fill.anchor_right = 0.0
	_xp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	xp_holder.add_child(_xp_fill)


func _build_start_screen() -> void:
	_screen_start = _make_screen(1.0)
	var col: VBoxContainer = _screen_column(_screen_start, 10)

	var title: Label = InkTheme.title("CORRIDOR PIT", 84, InkTheme.GOLD)
	col.add_child(title)
	var tagline: Label = InkTheme.label("10 волн · рикошеты · лавка и билды", InkTheme.bold(), 15, Color(InkTheme.PAPER, 0.7))
	tagline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(tagline)

	# hero on stage: a shadow puddle and the sprite breathing above it
	_hero_holder = Control.new()
	_hero_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_hero_holder.custom_minimum_size = Vector2(0, 170)
	_hero_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(_hero_holder)
	var puddle: Panel = Panel.new()
	var ps: StyleBoxFlat = StyleBoxFlat.new()
	ps.bg_color = Color(0, 0, 0, 0.45)
	ps.set_corner_radius_all(999)
	puddle.add_theme_stylebox_override("panel", ps)
	puddle.anchor_left = 0.5
	puddle.anchor_right = 0.5
	puddle.anchor_top = 1.0
	puddle.anchor_bottom = 1.0
	puddle.offset_left = -92
	puddle.offset_right = 92
	puddle.offset_top = -26
	puddle.offset_bottom = -2
	puddle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hero_holder.add_child(puddle)
	_hero_sprite = InkTheme.sprite("", 0)
	_hero_sprite.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hero_sprite.offset_bottom = -12
	_hero_holder.add_child(_hero_sprite)

	_char_name = InkTheme.title("", 64)
	col.add_child(_char_name)
	_char_sub = InkTheme.label("", InkTheme.bold(), 15, Color(InkTheme.PAPER, 0.75))
	_char_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_char_sub)

	# what the hero brings: start weapon + pros / cons
	_char_card = InkTheme.box(InkTheme.PAPER)
	_char_card.pad = Vector4(14, 12, 16, 12)
	col.add_child(_char_card)
	var cr: HBoxContainer = InkTheme.hbox(14)
	_char_card.add_child(cr)
	var art: InkBox = InkTheme.box(InkTheme.PAPER2, Vector2(84, 84))
	art.border_w = 2.5
	art.shadow = Vector2.ZERO
	art.wobble = 0.6
	art.pad = Vector4(6, 6, 6, 6)
	art.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_char_weapon_art = InkTheme.sprite("", 0)
	art.add_child(_char_weapon_art)
	cr.add_child(art)
	var cv: VBoxContainer = InkTheme.vbox(2)
	cv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cr.add_child(cv)
	var wh: HBoxContainer = InkTheme.hbox(8)
	cv.add_child(wh)
	var wtag: Control = _ink_tag("ОРУЖИЕ", InkTheme.INK, InkTheme.PAPER, 11)
	wtag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	wh.add_child(wtag)
	_char_weapon_name = InkTheme.label("", InkTheme.display(), 34, InkTheme.INK, true)
	wh.add_child(_char_weapon_name)
	_char_pros = _effect_line(cv, "+", Color("#3d7a12"))
	_char_cons = _effect_line(cv, "−", InkTheme.BLOOD)

	# hero picker
	var picker: HBoxContainer = InkTheme.hbox(10)
	picker.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(picker)
	for cdef: CharacterDef in GameData.characters:
		var b: InkBox = InkTheme.box(InkTheme.PAPER2, Vector2(112, 112))
		b.pad = Vector4(4, 6, 4, 4)
		var bv: VBoxContainer = InkTheme.vbox(-4)
		bv.alignment = BoxContainer.ALIGNMENT_CENTER
		b.add_child(bv)
		var spr: TextureRect = InkTheme.sprite(cdef.sprite_path, 72)
		bv.add_child(spr)
		var nl: Label = InkTheme.label(cdef.display_name.to_upper(), InkTheme.display(), 26, InkTheme.INK, true)
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bv.add_child(nl)
		b.set_meta("label", nl)
		var cid: String = cdef.id
		InkTheme.tappable(b, func() -> void: _select_character(cid))
		picker.add_child(b)
		_char_buttons[cid] = b

	var go: InkBox = InkTheme.button("В БОЙ!", InkTheme.GO, 78, 60, func() -> void: start_pressed.emit(_selected_char_id))
	col.add_child(go)
	var hint: Label = InkTheme.label("Веди пальцем в нижней половине экрана · WASD или мышь", InkTheme.bold(), 12, Color(InkTheme.PAPER, 0.5))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(hint)


func _effect_line(parent: Control, sign_txt: String, col: Color) -> Label:
	var h: HBoxContainer = InkTheme.hbox(6)
	parent.add_child(h)
	var s: Label = InkTheme.label(sign_txt, InkTheme.display(), 30, col, true)
	s.custom_minimum_size = Vector2(16, 0)
	s.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	s.offset_top = -6
	h.add_child(s)
	var l: Label = InkTheme.label("", InkTheme.body(), 15, Color(InkTheme.INK, 0.85))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(300, 0)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(l)
	return l


func _build_level_up_modal() -> void:
	_screen_level_up = _make_screen(0.9)
	var col: VBoxContainer = _screen_column(_screen_level_up, 14)
	col.alignment = BoxContainer.ALIGNMENT_CENTER

	_lvl_title = InkTheme.title("УРОВЕНЬ 2!", 92, InkTheme.GOLD)
	col.add_child(_lvl_title)
	_lvl_sub = InkTheme.label("Выбери характеристику героя", InkTheme.bold(), 15, Color(InkTheme.PAPER, 0.75))
	_lvl_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lvl_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lvl_sub.custom_minimum_size = Vector2(440, 0)
	col.add_child(_lvl_sub)

	var gap: Control = Control.new()
	gap.custom_minimum_size = Vector2(0, 8)
	col.add_child(gap)
	_lvl_list = InkTheme.vbox(16)
	col.add_child(_lvl_list)
	var gap2: Control = Control.new()
	gap2.custom_minimum_size = Vector2(0, 8)
	col.add_child(gap2)

	_lvl_reroll = InkTheme.button("ПЕРЕТАСОВАТЬ", InkTheme.PAPER, 66, 34, func() -> void:
		if _lvl_reroll_ok:
			level_up_reroll_pressed.emit()
	, "0 спор")
	_lvl_reroll.custom_minimum_size.x = 240
	_lvl_reroll.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(_lvl_reroll)


func _build_shop_modal() -> void:
	_screen_shop = ShopScreen.new()
	_screen_shop.visible = false
	_root.add_child(_screen_shop)
	_screen_shop.build(_safe_top, _safe_bottom)
	_screen_shop.buy_pressed.connect(func(i: int) -> void: shop_buy_pressed.emit(i))
	_screen_shop.lock_pressed.connect(func(i: int) -> void: shop_lock_pressed.emit(i))
	_screen_shop.reroll_pressed.connect(func() -> void: shop_reroll_pressed.emit())
	_screen_shop.upgrade_pressed.connect(func(i: int) -> void: shop_upgrade_weapon_pressed.emit(i))
	_screen_shop.merge_pressed.connect(func(i: int) -> void: shop_merge_weapon_pressed.emit(i))
	_screen_shop.sell_pressed.connect(func(i: int) -> void: shop_sell_weapon_pressed.emit(i))
	_screen_shop.next_pressed.connect(func() -> void: shop_next_wave_pressed.emit())


func _build_pause_modal() -> void:
	_screen_pause = _make_screen(0.88)
	var col: VBoxContainer = _screen_column(_screen_pause, 14)
	col.alignment = BoxContainer.ALIGNMENT_CENTER

	col.add_child(InkTheme.title("ПАУЗА", 110))
	var gap: Control = Control.new()
	gap.custom_minimum_size = Vector2(0, 10)
	col.add_child(gap)

	var btns: VBoxContainer = InkTheme.vbox(14)
	btns.custom_minimum_size = Vector2(330, 0)
	btns.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(btns)
	btns.add_child(InkTheme.button("ДАЛЬШЕ", InkTheme.GO, 78, 60, func() -> void: resume_pressed.emit()))
	btns.add_child(InkTheme.button("ЗАНОВО", InkTheme.PAPER, 60, 38, func() -> void: restart_pressed.emit()))
	_btn_mute = InkTheme.button("ЗВУК: ВЫКЛ" if AudioManager.muted else "ЗВУК: ВКЛ", InkTheme.PAPER, 60, 38, func() -> void: mute_pressed.emit())
	btns.add_child(_btn_mute)
	btns.add_child(InkTheme.button("ВЫБОР ГЕРОЯ", InkTheme.PAPER, 60, 38, func() -> void: show_start_screen()))


func _build_end_modal() -> void:
	_screen_end = _make_screen(0.94)
	var col: VBoxContainer = _screen_column(_screen_end, 12)
	col.alignment = BoxContainer.ALIGNMENT_CENTER

	# hero + the stamp slapped across it (plain holder: containers reset rotation)
	var stage: Control = Control.new()
	stage.custom_minimum_size = Vector2(0, 190)
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(stage)
	_end_hero = InkTheme.sprite("", 0)
	_end_hero.set_anchors_preset(Control.PRESET_FULL_RECT)
	_end_hero.offset_bottom = -20
	stage.add_child(_end_hero)
	_end_stamp = InkTheme.box(InkTheme.BLOOD)
	_end_stamp.border_w = 4.0
	_end_stamp.pad = Vector4(22, 0, 22, 4)
	_end_stamp_lbl = InkTheme.label("ПОРАЖЕНИЕ", InkTheme.display(), 56, InkTheme.PAPER, true)
	_end_stamp.add_child(_end_stamp_lbl)
	stage.add_child(_end_stamp)
	_end_stamp.anchor_left = 0.5
	_end_stamp.anchor_right = 0.5
	_end_stamp.anchor_top = 1.0
	_end_stamp.anchor_bottom = 1.0
	_end_stamp.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_end_stamp.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_end_stamp.offset_bottom = 10
	_end_stamp.rotation_degrees = -6
	_end_stamp.resized.connect(func() -> void: _end_stamp.pivot_offset = _end_stamp.size * 0.5)

	_end_title = InkTheme.title("ТЫ ПАЛ В КОРИДОРЕ", 58)
	_end_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_end_title.custom_minimum_size = Vector2(460, 0)
	col.add_child(_end_title)

	# receipt of the run
	var sheet: InkBox = InkTheme.box(InkTheme.PAPER)
	sheet.pad = Vector4(20, 12, 20, 14)
	sheet.custom_minimum_size = Vector2(440, 0)
	sheet.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(sheet)
	var sv: VBoxContainer = InkTheme.vbox(6)
	sheet.add_child(sv)
	_end_rows = InkTheme.vbox(-6)
	sv.add_child(_end_rows)
	var line: ColorRect = ColorRect.new()
	line.color = Color(InkTheme.INK, 0.25)
	line.custom_minimum_size = Vector2(0, 2)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sv.add_child(line)
	var ah: HBoxContainer = InkTheme.hbox(10)
	sv.add_child(ah)
	var al: Label = InkTheme.label("Арсенал", InkTheme.body(), 17, Color(InkTheme.INK, 0.78))
	al.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	al.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ah.add_child(al)
	_end_arsenal = InkTheme.hbox(8)
	ah.add_child(_end_arsenal)

	var btns: HBoxContainer = InkTheme.hbox(14)
	btns.custom_minimum_size = Vector2(440, 0)
	btns.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(btns)
	var heroes: InkBox = InkTheme.button("ГЕРОИ", InkTheme.PAPER, 78, 40, func() -> void: show_start_screen())
	heroes.custom_minimum_size.x = 150
	btns.add_child(heroes)
	var again: InkBox = InkTheme.button("ЕЩЁ РАЗ", InkTheme.GO, 78, 60, func() -> void: restart_pressed.emit())
	again.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btns.add_child(again)
	_end_anim = [stage, _end_title, sheet, btns]


# =========================================================================
# SCREEN HELPERS
# =========================================================================
## Full-screen layer: mossy backdrop that eats taps, hidden by default.
func _make_screen(dim_alpha: float) -> Control:
	var s: Control = Control.new()
	s.set_anchors_preset(Control.PRESET_FULL_RECT)
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s.visible = false
	_root.add_child(s)
	InkTheme.backdrop(s, dim_alpha)
	return s


## Centered content column inside the safe area.
func _screen_column(parent: Control, sep: int) -> VBoxContainer:
	var col: VBoxContainer = InkTheme.vbox(sep)
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.offset_left = 22
	col.offset_right = -22
	col.offset_top = _safe_top + 6
	col.offset_bottom = -_safe_bottom - 10
	parent.add_child(col)
	return col
