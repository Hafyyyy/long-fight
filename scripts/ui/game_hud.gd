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
var _btn_mute: Button = null
var _lbl_boss_name: Label = null
var _boss_fill: ColorRect = null
var _hp_orb: HpOrb = null
var _lbl_lvl: Label = null
var _xp_fill: ColorRect = null
var _last_spores: int = -1

# Start / Character Select screen
var _screen_start: Control = null
var _selected_char_id: String = "ricochet_master"
var _char_buttons: Dictionary = {} # char_id -> Button
var _char_preview_tex: TextureRect = null
var _char_detail_title: Label = null
var _char_detail_weapon: Label = null
var _char_detail_pros: Label = null
var _char_detail_cons: Label = null

# Level-Up modal (hero stats only)
var _screen_level_up: Control = null
var _lvl_title: Label = null
var _lvl_sub: Label = null
var _lvl_list: VBoxContainer = null
var _btn_lvl_reroll: Button = null

# Shop screen («Список» layout — see scripts/ui/shop_screen.gd)
var _screen_shop: ShopScreen = null
var _safe_top: float = 14.0
var _safe_bottom: float = 16.0

# Pause & End modals
var _screen_pause: Control = null
var _screen_end: Control = null
var _end_badge: Label = null
var _end_title: Label = null
var _end_summary: Label = null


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
	_screen_start.visible = true
	_screen_level_up.visible = false
	_screen_shop.visible = false
	_screen_pause.visible = false
	_screen_end.visible = false
	_boss_bar_wrap.visible = false
	_select_character(_selected_char_id)


func show_gameplay_hud() -> void:
	_screen_start.visible = false
	_screen_level_up.visible = false
	_screen_shop.visible = false
	_screen_pause.visible = false
	_screen_end.visible = false
	_set_hud_visible(true)


func hide_modals() -> void:
	_screen_level_up.visible = false
	_screen_shop.visible = false
	_screen_pause.visible = false


func _set_hud_visible(v: bool) -> void:
	_hud_top.visible = v
	_hud_bottom.visible = v


func _on_hud_updated(player_state: Variant, room_state: Variant) -> void:
	var p: CombatState.PlayerState = player_state as CombatState.PlayerState
	var r: CombatState.RoomState = room_state as CombatState.RoomState
	if p == null:
		return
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


func _on_level_up_modal(title: String, subtitle: String, options: Array, reroll_cost: int, can_reroll: bool) -> void:
	_screen_shop.visible = false
	_lvl_title.text = title
	_lvl_sub.text = subtitle
	_btn_lvl_reroll.text = "🎲 Реролл (%d 🍄)" % reroll_cost
	_btn_lvl_reroll.disabled = not can_reroll

	for ch: Node in _lvl_list.get_children():
		ch.queue_free()

	for i: int in range(options.size()):
		var opt: Dictionary = options[i] as Dictionary
		var tier: int = int(opt.get("tier", 1))
		var border: Color = GameData.get_tier_color(tier)
		var bg: Color = Color(0.11, 0.08, 0.11, 0.96)
		if tier == 2:
			bg = Color(0.08, 0.11, 0.17, 0.96)
		elif tier == 3:
			bg = Color(0.15, 0.08, 0.20, 0.96)
		elif tier >= 4:
			bg = Color(0.18, 0.13, 0.06, 0.96)

		var btn: Button = Button.new()
		btn.custom_minimum_size = Vector2(0, 82)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.add_theme_stylebox_override("normal", _make_box(bg, border, 12, 2))
		btn.add_theme_stylebox_override("hover", _make_box(bg.lightened(0.08), border.lightened(0.15), 12, 2))
		btn.add_theme_stylebox_override("pressed", _make_box(bg.darkened(0.1), border, 12, 2))

		var pad: MarginContainer = MarginContainer.new()
		pad.set_anchors_preset(Control.PRESET_FULL_RECT)
		pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pad.add_theme_constant_override("margin_left", 12)
		pad.add_theme_constant_override("margin_right", 12)
		pad.add_theme_constant_override("margin_top", 8)
		pad.add_theme_constant_override("margin_bottom", 8)
		btn.add_child(pad)

		var hbox: HBoxContainer = HBoxContainer.new()
		hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hbox.add_theme_constant_override("separation", 10)
		pad.add_child(hbox)

		var icon_lbl: Label = Label.new()
		icon_lbl.text = String(opt.get("icon", "⭐"))
		icon_lbl.custom_minimum_size = Vector2(36, 0)
		icon_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		icon_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		icon_lbl.add_theme_font_size_override("font_size", 24)
		icon_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hbox.add_child(icon_lbl)

		var body: VBoxContainer = VBoxContainer.new()
		body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		body.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		body.mouse_filter = Control.MOUSE_FILTER_IGNORE
		body.add_theme_constant_override("separation", 3)
		hbox.add_child(body)

		var top_row: HBoxContainer = HBoxContainer.new()
		top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		body.add_child(top_row)

		var name_lbl: Label = Label.new()
		name_lbl.text = String(opt.get("name", ""))
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.add_theme_font_size_override("font_size", 15)
		name_lbl.add_theme_color_override("font_color", Color.WHITE)
		name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_row.add_child(name_lbl)

		var tag_lbl: Label = Label.new()
		tag_lbl.text = String(opt.get("tag", ""))
		tag_lbl.add_theme_font_size_override("font_size", 11)
		tag_lbl.add_theme_color_override("font_color", border)
		tag_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_row.add_child(tag_lbl)

		var desc_lbl: Label = Label.new()
		desc_lbl.text = String(opt.get("desc", ""))
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.add_theme_font_size_override("font_size", 12)
		desc_lbl.add_theme_color_override("font_color", Color(0.86, 0.86, 0.90))
		desc_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		body.add_child(desc_lbl)

		var captured_i: int = i
		btn.pressed.connect(func() -> void: level_up_chosen.emit(captured_i))
		_lvl_list.add_child(btn)

	_screen_level_up.visible = true


func _on_shop_updated(wave_completed: int, next_wave: int, player_state: Variant, offers: Array, reroll_cost: int, can_reroll: bool) -> void:
	_screen_level_up.visible = false
	var p: CombatState.PlayerState = player_state as CombatState.PlayerState
	if p == null:
		return
	_screen_shop.update_shop(wave_completed, next_wave, p, offers, reroll_cost, can_reroll)


func _on_pause_changed(is_paused: bool) -> void:
	_screen_pause.visible = is_paused


func _on_run_ended(victory: bool, summary_lines: PackedStringArray) -> void:
	_screen_level_up.visible = false
	_screen_shop.visible = false
	_end_badge.text = "ПОБЕДА" if victory else "ПОРАЖЕНИЕ"
	_end_badge.add_theme_color_override("font_color", Color.html("#86efac") if victory else Color.html("#ff9c7a"))
	_end_title.text = "КОРИДОР ЗАЧИЩЕН!" if victory else "ТЫ ПАЛ В КОРИДОРЕ"
	_end_summary.text = "\n".join(summary_lines)
	_screen_end.visible = true


func _on_mute_changed(is_muted: bool) -> void:
	if _btn_mute != null:
		_btn_mute.text = "ЗВУК: ВЫКЛ" if is_muted else "ЗВУК: ВКЛ"


func _select_character(char_id: String) -> void:
	_selected_char_id = char_id
	var cdef: CharacterDef = GameData.get_character_def(char_id)
	var wdef: WeaponDef = GameData.get_weapon_def(cdef.start_weapon_id)
	if _char_preview_tex != null:
		_char_preview_tex.texture = load(cdef.sprite_path) as Texture2D
	_char_detail_title.text = "%s — %s" % [cdef.display_name, cdef.subtitle]
	_char_detail_weapon.text = "Старт: %s %s" % [wdef.icon if wdef != null else "", wdef.display_name if wdef != null else ""]
	_char_detail_pros.text = "✅ " + cdef.pros_text
	_char_detail_cons.text = "⚠️ " + cdef.cons_text

	for cid: String in _char_buttons.keys():
		var b: Button = _char_buttons[cid] as Button
		var cd: CharacterDef = GameData.get_character_def(cid)
		var is_sel: bool = cid == char_id
		b.add_theme_stylebox_override(
			"normal",
			_make_box(Color(0.18, 0.12, 0.20, 0.98) if is_sel else Color(0.10, 0.07, 0.11, 0.90), cd.accent_color if is_sel else Color(1, 1, 1, 0.20), 10, 2 if is_sel else 1)
		)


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
	_screen_start = _make_overlay()
	var card: VBoxContainer = _make_modal_card(_screen_start, 470.0)

	card.add_child(_make_centered_label("CORRIDOR PIT", 34, Color.WHITE))
	card.add_child(_make_centered_label("10 волн • Рикошеты • Магазин и билды", 12, Color.html("#f6e29f")))

	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	card.add_child(grid)

	for cdef: CharacterDef in GameData.characters:
		var btn: Button = Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 56)
		btn.text = "%s %s" % [cdef.icon, cdef.display_name]
		btn.add_theme_font_size_override("font_size", 14)
		btn.add_theme_color_override("font_color", Color.WHITE)
		var cid: String = cdef.id
		btn.pressed.connect(func() -> void: _select_character(cid))
		grid.add_child(btn)
		_char_buttons[cid] = btn

	var info_panel: PanelContainer = PanelContainer.new()
	info_panel.add_theme_stylebox_override("panel", _make_box(Color(0.06, 0.04, 0.07, 0.90), Color(1, 1, 1, 0.16), 10, 1))
	card.add_child(info_panel)

	var ip_pad: MarginContainer = MarginContainer.new()
	ip_pad.add_theme_constant_override("margin_left", 12)
	ip_pad.add_theme_constant_override("margin_right", 12)
	ip_pad.add_theme_constant_override("margin_top", 10)
	ip_pad.add_theme_constant_override("margin_bottom", 10)
	info_panel.add_child(ip_pad)

	var ip_row: HBoxContainer = HBoxContainer.new()
	ip_row.add_theme_constant_override("separation", 12)
	ip_pad.add_child(ip_row)

	_char_preview_tex = TextureRect.new()
	_char_preview_tex.custom_minimum_size = Vector2(84, 84)
	_char_preview_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_char_preview_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ip_row.add_child(_char_preview_tex)

	var iv: VBoxContainer = VBoxContainer.new()
	iv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	iv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	iv.add_theme_constant_override("separation", 4)
	ip_row.add_child(iv)

	_char_detail_title = _make_left_label("", 14, Color.WHITE)
	_char_detail_weapon = _make_left_label("", 12, Color.html("#f6e29f"))
	_char_detail_pros = _make_left_label("", 12, Color.html("#86efac"))
	_char_detail_cons = _make_left_label("", 12, Color.html("#fca5a5"))
	iv.add_child(_char_detail_title)
	iv.add_child(_char_detail_weapon)
	iv.add_child(_char_detail_pros)
	iv.add_child(_char_detail_cons)

	var hints: Label = _make_centered_label("📱 Свайп / Мышь или WASD — движение в нижней половине коридора", 11, Color.html("#cbd5e1"))
	hints.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card.add_child(hints)

	var btn_go: Button = _make_primary_btn("В БОЙ!")
	btn_go.pressed.connect(func() -> void: start_pressed.emit(_selected_char_id))
	card.add_child(btn_go)


func _build_level_up_modal() -> void:
	_screen_level_up = _make_overlay()
	var card: VBoxContainer = _make_modal_card(_screen_level_up, 470.0)

	_lvl_title = _make_centered_label("УРОВЕНЬ 2!", 22, Color.html("#ffd166"))
	card.add_child(_lvl_title)

	_lvl_sub = _make_centered_label("Выбери характеристику героя", 12, Color(0.84, 0.82, 0.88))
	card.add_child(_lvl_sub)

	_lvl_list = VBoxContainer.new()
	_lvl_list.add_theme_constant_override("separation", 9)
	card.add_child(_lvl_list)

	_btn_lvl_reroll = _make_secondary_btn("🎲 Реролл (6 🍄)")
	_btn_lvl_reroll.pressed.connect(func() -> void: level_up_reroll_pressed.emit())
	card.add_child(_btn_lvl_reroll)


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
	_screen_pause = _make_overlay()
	var card: VBoxContainer = _make_modal_card(_screen_pause, 340.0)

	card.add_child(_make_centered_label("ПАУЗА", 26, Color.WHITE))
	var btn_resume: Button = _make_primary_btn("ПРОДОЛЖИТЬ")
	btn_resume.pressed.connect(func() -> void: resume_pressed.emit())
	card.add_child(btn_resume)

	var btn_restart: Button = _make_secondary_btn("ЗАНОВО")
	btn_restart.pressed.connect(func() -> void: restart_pressed.emit())
	card.add_child(btn_restart)

	_btn_mute = _make_secondary_btn("ЗВУК: ВЫКЛ" if AudioManager.muted else "ЗВУК: ВКЛ")
	_btn_mute.pressed.connect(func() -> void: mute_pressed.emit())
	card.add_child(_btn_mute)

	var btn_menu: Button = _make_secondary_btn("ВЫБОР ГЕРОЯ")
	btn_menu.pressed.connect(func() -> void: show_start_screen())
	card.add_child(btn_menu)


func _build_end_modal() -> void:
	_screen_end = _make_overlay()
	var card: VBoxContainer = _make_modal_card(_screen_end, 410.0)

	_end_badge = _make_centered_label("ПОРАЖЕНИЕ", 13, Color.html("#ff9c7a"))
	card.add_child(_end_badge)

	_end_title = _make_centered_label("ТЫ ПАЛ В КОРИДОРЕ", 24, Color.WHITE)
	card.add_child(_end_title)

	_end_summary = _make_centered_label("", 13, Color(0.92, 0.90, 0.94))
	card.add_child(_end_summary)

	var btn_again: Button = _make_primary_btn("ЕЩЁ РАЗ")
	btn_again.pressed.connect(func() -> void: restart_pressed.emit())
	card.add_child(btn_again)

	var btn_chars: Button = _make_secondary_btn("ВЫБРАТЬ ГЕРОЯ")
	btn_chars.pressed.connect(func() -> void: show_start_screen())
	card.add_child(btn_chars)


# =========================================================================
# STYLING HELPERS
# =========================================================================
func _make_overlay() -> Control:
	var bg: ColorRect = ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.04, 0.02, 0.04, 0.80)
	bg.visible = false
	_root.add_child(bg)
	return bg


func _make_modal_card(parent: Control, max_w: float) -> VBoxContainer:
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	parent.add_child(center)

	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(minf(max_w, 512.0), 0.0)
	panel.add_theme_stylebox_override("panel", _make_box(Color(0.085, 0.055, 0.085, 0.97), Color(1.0, 0.62, 0.35, 0.45), 16, 2))
	center.add_child(panel)

	var margin: MarginContainer = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	panel.add_child(margin)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	margin.add_child(vbox)
	return vbox


func _make_pill(parent: Control, text: String, text_col: Color, border_col: Color) -> Label:
	var panel: PanelContainer = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _make_box(Color(0.06, 0.04, 0.055, 0.86), border_col, 999, 1))
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(panel)
	var m: MarginContainer = MarginContainer.new()
	m.add_theme_constant_override("margin_left", 10)
	m.add_theme_constant_override("margin_right", 10)
	m.add_theme_constant_override("margin_top", 3)
	m.add_theme_constant_override("margin_bottom", 3)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(m)
	var lbl: Label = Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", text_col)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(lbl)
	return lbl


func _make_icon_btn(text: String) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(34, 34)
	b.add_theme_font_size_override("font_size", 15)
	b.add_theme_stylebox_override("normal", _make_box(Color(0.07, 0.05, 0.06, 0.85), Color(1, 1, 1, 0.22), 8, 1))
	b.add_theme_stylebox_override("hover", _make_box(Color(0.14, 0.09, 0.12, 0.92), Color(1, 1, 1, 0.4), 8, 1))
	return b


func _make_stat_lbl(text: String) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 11)
	l.add_theme_color_override("font_color", Color.html("#f4efe6"))
	return l


func _make_centered_label(text: String, font_size: int, color: Color) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	return l


func _make_left_label(text: String, font_size: int, color: Color) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	return l


func _make_primary_btn(text: String) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 50)
	b.add_theme_font_size_override("font_size", 16)
	b.add_theme_color_override("font_color", Color.WHITE)
	b.add_theme_stylebox_override("normal", _make_box(Color.html("#e85d2a"), Color.html("#ffb870"), 12, 2))
	b.add_theme_stylebox_override("hover", _make_box(Color.html("#ff7038"), Color.WHITE, 12, 2))
	b.add_theme_stylebox_override("pressed", _make_box(Color.html("#c44618"), Color.html("#ffb870"), 12, 2))
	return b


func _make_secondary_btn(text: String) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 42)
	b.add_theme_font_size_override("font_size", 13)
	b.add_theme_color_override("font_color", Color.WHITE)
	b.add_theme_stylebox_override("normal", _make_box(Color(0.14, 0.10, 0.14, 0.92), Color(1, 1, 1, 0.25), 10, 1))
	b.add_theme_stylebox_override("hover", _make_box(Color(0.20, 0.14, 0.20, 0.95), Color(1, 1, 1, 0.45), 10, 1))
	b.add_theme_stylebox_override("disabled", _make_box(Color(0.10, 0.08, 0.11, 0.72), Color(1, 1, 1, 0.12), 10, 1))
	return b


func _make_box(bg: Color, border: Color, radius: int, border_w: int) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = border_w
	sb.border_width_right = border_w
	sb.border_width_top = border_w
	sb.border_width_bottom = border_w
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = radius
	sb.corner_radius_bottom_right = radius
	return sb
