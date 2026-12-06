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

# Gameplay HUD widgets
var _lbl_spores: Label = null
var _lbl_wave: Label = null
var _lbl_timer: Label = null
var _weapons_box: HBoxContainer = null
var _btn_mute: Button = null
var _lbl_boss_name: Label = null
var _boss_fill: ColorRect = null
var _hp_orb_fill: ColorRect = null
var _lbl_hp: Label = null
var _lbl_lvl: Label = null
var _xp_fill: ColorRect = null
var _lbl_dmg: Label = null
var _lbl_spd: Label = null
var _lbl_crit: Label = null
var _lbl_armor: Label = null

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

# Shop modal (vertical mobile portrait layout)
var _screen_shop: Control = null
var _shop_title: Label = null
var _shop_spores_lbl: Label = null
var _shop_stats_lbl: Label = null
var _shop_offers_grid: GridContainer = null
var _shop_weapons_row: HBoxContainer = null
var _shop_weapon_actions: HBoxContainer = null
var _btn_shop_merge_w: Button = null
var _btn_shop_upgrade_w: Button = null
var _btn_shop_sell_w: Button = null
var _btn_shop_reroll: Button = null
var _btn_shop_next: Button = null
var _selected_weapon_slot: int = 0
var _last_shop_player: CombatState.PlayerState = null
var _last_shop_wave: int = 1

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
	_lbl_spores.text = "🍄 %d" % p.spores
	if r != null:
		_lbl_wave.text = "БОСС" if r.is_boss else "Волна %d/%d" % [r.index, GameData.TOTAL_WAVES]
	_lbl_hp.text = "%d" % ceili(p.hp)
	var hp_ratio: float = clampf(p.hp / maxf(1.0, p.max_hp), 0.0, 1.0)
	_hp_orb_fill.anchor_top = 1.0 - hp_ratio
	_lbl_lvl.text = ("LVL %d (+%d)" % [p.level, p.pending_level_ups]) if p.pending_level_ups > 0 else ("LVL %d" % p.level)
	var xp_ratio: float = clampf(p.xp / maxf(1.0, p.xp_to_next), 0.0, 1.0)
	_xp_fill.anchor_right = xp_ratio
	_lbl_dmg.text = "⚔️ %d%%" % roundi(p.dmg_mult * 100.0)
	_lbl_spd.text = "⚡ %d%%" % roundi(p.atk_spd_mult * 100.0)
	_lbl_crit.text = "🎯 %d%%" % roundi(p.crit_chance * 100.0)
	_lbl_armor.text = "🛡️ %d" % roundi(p.armor)

	for ch: Node in _weapons_box.get_children():
		ch.queue_free()
	for w: CombatState.WeaponSlot in p.weapons:
		var def: WeaponDef = GameData.get_weapon_def(w.id)
		if def == null:
			continue
		var chip: PanelContainer = PanelContainer.new()
		chip.custom_minimum_size = Vector2(38, 38)
		var border_col: Color = GameData.get_tier_color(w.level)
		chip.add_theme_stylebox_override("panel", _make_box(Color(0.08, 0.06, 0.09, 0.90), border_col, 7, 2))
		var holder: Control = Control.new()
		holder.set_anchors_preset(Control.PRESET_FULL_RECT)
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.add_child(holder)

		var tex_r: TextureRect = TextureRect.new()
		tex_r.texture = _get_icon_tex(def.icon_path)
		tex_r.set_anchors_preset(Control.PRESET_FULL_RECT)
		tex_r.offset_left = 2.0
		tex_r.offset_top = 2.0
		tex_r.offset_right = -2.0
		tex_r.offset_bottom = -8.0
		tex_r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex_r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(tex_r)

		var lbl: Label = Label.new()
		lbl.text = GameData.get_tier_name(w.level)
		lbl.anchor_left = 0.0
		lbl.anchor_right = 1.0
		lbl.anchor_top = 1.0
		lbl.anchor_bottom = 1.0
		lbl.offset_top = -13.0
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 9)
		lbl.add_theme_color_override("font_color", border_col)
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(lbl)
		_weapons_box.add_child(chip)


func _on_wave_timer_updated(time_left: float, _pct: float, is_boss: bool) -> void:
	if is_boss:
		_lbl_timer.text = "💀 БОСС"
		_lbl_timer.add_theme_color_override("font_color", Color.html("#ff6b8b"))
	else:
		var secs: int = maxi(0, ceili(time_left))
		_lbl_timer.text = "0:%02d" % secs
		_lbl_timer.add_theme_color_override("font_color", Color.html("#ff6b6b") if secs <= 5 else Color.WHITE)


func _on_boss_bar(vis: bool, boss_name: String, hp_ratio: float) -> void:
	_boss_bar_wrap.visible = vis
	_lbl_boss_name.text = boss_name
	_boss_fill.anchor_right = clampf(hp_ratio, 0.0, 1.0)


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
	_last_shop_player = p
	_last_shop_wave = wave_completed

	_shop_title.text = "МАГАЗИН — ВОЛНА %d ПРОЙДЕНА" % wave_completed
	_shop_spores_lbl.text = "🍄 %d" % p.spores
	_shop_stats_lbl.text = "❤️%d  🛡️%d  ⚔️%d%%  ⚡%d%%  🎯%d%%  🔵+%d  🧲%.1f" % [
		roundi(p.max_hp), roundi(p.armor), roundi(p.dmg_mult * 100.0),
		roundi(p.atk_spd_mult * 100.0), roundi(p.crit_chance * 100.0),
		p.bonus_bounces, p.pickup_radius
	]

	# Rebuild 2x2 offer grid
	for ch: Node in _shop_offers_grid.get_children():
		ch.queue_free()

	for i: int in range(offers.size()):
		var o: Dictionary = offers[i] as Dictionary
		_shop_offers_grid.add_child(_build_shop_offer_card(o, i))

	# Rebuild equipped weapons row (4 slots)
	_selected_weapon_slot = clampi(_selected_weapon_slot, 0, maxi(0, p.weapons.size() - 1))
	_rebuild_shop_weapons_bar(p, wave_completed)

	_btn_shop_reroll.text = "🎲 Реролл (%d 🍄)" % reroll_cost
	_btn_shop_reroll.disabled = not can_reroll
	_btn_shop_next.text = "💀 К БОССУ (ВОЛНА 10) →" if next_wave >= GameData.TOTAL_WAVES else "ВОЛНА %d →" % next_wave
	_screen_shop.visible = true


func _build_shop_offer_card(o: Dictionary, idx: int) -> Control:
	var tier: int = int(o.get("tier", 1))
	var sold: bool = bool(o.get("sold", false))
	var locked: bool = bool(o.get("locked", false))
	var can_buy: bool = bool(o.get("can_buy", false))
	var can_merge: bool = bool(o.get("can_merge", false))
	var slots_full: bool = bool(o.get("slots_full", false))
	var is_weapon: bool = String(o.get("kind", "")) == "weapon"
	var border: Color = Color(0.35, 0.35, 0.38, 0.45) if sold else (Color.html("#facc15") if locked else GameData.get_tier_color(tier))
	var bg: Color = Color(0.07, 0.06, 0.08, 0.65) if sold else (Color(0.13, 0.09, 0.11, 0.97) if is_weapon else Color(0.09, 0.11, 0.12, 0.97))

	var panel: PanelContainer = PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.custom_minimum_size = Vector2(218, 206)
	panel.add_theme_stylebox_override("panel", _make_box(bg, border, 12, 2))

	var pad: MarginContainer = MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 9)
	pad.add_theme_constant_override("margin_right", 9)
	pad.add_theme_constant_override("margin_top", 8)
	pad.add_theme_constant_override("margin_bottom", 8)
	panel.add_child(pad)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	pad.add_child(vbox)

	# Visual Header: Framed 50x50 Sprite Icon + Name + Kind Badge + Lock button
	var top: HBoxContainer = HBoxContainer.new()
	top.add_theme_constant_override("separation", 7)
	vbox.add_child(top)

	var icon_frame: PanelContainer = PanelContainer.new()
	icon_frame.custom_minimum_size = Vector2(50, 50)
	icon_frame.add_theme_stylebox_override("panel", _make_box(Color(0.16, 0.21, 0.12, 0.78), border, 9, 2))
	top.add_child(icon_frame)

	var icon_tr: TextureRect = TextureRect.new()
	icon_tr.texture = _get_icon_tex(String(o.get("icon_path", "")))
	icon_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_tr.modulate = Color(0.45, 0.45, 0.45, 0.65) if sold else Color.WHITE
	icon_frame.add_child(icon_tr)

	var title_col: VBoxContainer = VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title_col.add_theme_constant_override("separation", 2)
	top.add_child(title_col)

	var name_l: Label = Label.new()
	name_l.text = String(o.get("name", ""))
	name_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_l.add_theme_font_size_override("font_size", 12)
	name_l.add_theme_color_override("font_color", Color(0.55, 0.55, 0.60) if sold else Color.WHITE)
	title_col.add_child(name_l)

	var kind_l: Label = Label.new()
	kind_l.text = ("ОРУЖИЕ • Т%s" % GameData.get_tier_name(tier)) if is_weapon else "ПРЕДМЕТ"
	kind_l.add_theme_font_size_override("font_size", 9)
	kind_l.add_theme_color_override("font_color", Color.html("#fbbf24") if is_weapon else Color.html("#7dd3fc"))
	title_col.add_child(kind_l)

	var btn_lock: Button = Button.new()
	btn_lock.text = "🔒" if locked else "🔓"
	btn_lock.custom_minimum_size = Vector2(28, 28)
	btn_lock.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	btn_lock.disabled = sold
	btn_lock.add_theme_font_size_override("font_size", 12)
	btn_lock.add_theme_stylebox_override("normal", _make_box(Color(0.22, 0.17, 0.07, 0.95) if locked else Color(0.10, 0.08, 0.12, 0.8), border, 6, 1))
	btn_lock.pressed.connect(func() -> void: shop_lock_pressed.emit(idx))
	top.add_child(btn_lock)

	# Pros & Cons body
	var pros_l: Label = Label.new()
	pros_l.text = String(o.get("pros", ""))
	pros_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pros_l.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pros_l.add_theme_font_size_override("font_size", 11)
	pros_l.add_theme_color_override("font_color", Color(0.5, 0.5, 0.52) if sold else Color.html("#86efac"))
	vbox.add_child(pros_l)

	var cons_txt: String = String(o.get("cons", ""))
	if not cons_txt.is_empty():
		var cons_l: Label = Label.new()
		cons_l.text = cons_txt
		cons_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cons_l.add_theme_font_size_override("font_size", 11)
		cons_l.add_theme_color_override("font_color", Color.html("#fca5a5"))
		vbox.add_child(cons_l)

	# Buy button
	var btn_buy: Button = Button.new()
	btn_buy.custom_minimum_size = Vector2(0, 34)
	btn_buy.add_theme_font_size_override("font_size", 12)
	var price: int = int(o.get("price", 0))
	if sold:
		btn_buy.text = "КУПЛЕНО"
		btn_buy.disabled = true
	elif slots_full:
		btn_buy.text = "СЛОТЫ ЗАНЯТЫ"
		btn_buy.disabled = true
	elif can_merge:
		btn_buy.text = "⬆ СЛИТЬ (%d 🍄)" % price
		btn_buy.disabled = not can_buy
	else:
		btn_buy.text = "КУПИТЬ (%d 🍄)" % price
		btn_buy.disabled = not can_buy

	var buy_bg: Color = Color.html("#2563eb") if can_merge else Color.html("#2f7d47")
	if btn_buy.disabled:
		buy_bg = Color(0.16, 0.14, 0.18, 0.85)
	btn_buy.add_theme_stylebox_override("normal", _make_box(buy_bg, border if can_buy else Color(1, 1, 1, 0.15), 8, 1))
	btn_buy.add_theme_stylebox_override("hover", _make_box(buy_bg.lightened(0.12), Color.WHITE, 8, 1))
	btn_buy.add_theme_stylebox_override("disabled", _make_box(Color(0.14, 0.12, 0.16, 0.8), Color(1, 1, 1, 0.12), 8, 1))
	btn_buy.pressed.connect(func() -> void: shop_buy_pressed.emit(idx))
	vbox.add_child(btn_buy)
	return panel


func _has_same_tier_partner(p: CombatState.PlayerState, slot_idx: int) -> bool:
	if slot_idx < 0 or slot_idx >= p.weapons.size():
		return false
	var cur: CombatState.WeaponSlot = p.weapons[slot_idx]
	if cur.level >= 4:
		return false
	for j: int in range(p.weapons.size()):
		if j != slot_idx and p.weapons[j].id == cur.id and p.weapons[j].level == cur.level:
			return true
	return false


func _rebuild_shop_weapons_bar(p: CombatState.PlayerState, wave_completed: int) -> void:
	for ch: Node in _shop_weapons_row.get_children():
		ch.queue_free()

	for i: int in range(p.max_weapons):
		var btn: Button = Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 58)
		if i < p.weapons.size():
			var slot: CombatState.WeaponSlot = p.weapons[i]
			var wdef: WeaponDef = GameData.get_weapon_def(slot.id)
			var t_col: Color = GameData.get_tier_color(slot.level)
			var is_sel: bool = i == _selected_weapon_slot
			var can_m: bool = _has_same_tier_partner(p, i)
			btn.add_theme_stylebox_override(
				"normal",
				_make_box(Color(0.20, 0.14, 0.22, 0.98) if is_sel else Color(0.11, 0.09, 0.13, 0.94), Color.WHITE if is_sel else (Color.html("#38bdf8") if can_m else t_col), 9, 2 if is_sel or can_m else 1)
			)
			var vb: VBoxContainer = VBoxContainer.new()
			vb.set_anchors_preset(Control.PRESET_FULL_RECT)
			vb.alignment = BoxContainer.ALIGNMENT_CENTER
			vb.add_theme_constant_override("separation", 1)
			vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			btn.add_child(vb)

			var tr: TextureRect = TextureRect.new()
			tr.texture = _get_icon_tex(wdef.icon_path if wdef != null else "")
			tr.custom_minimum_size = Vector2(36, 32)
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			vb.add_child(tr)

			var tl: Label = Label.new()
			tl.text = "Т%s%s" % [GameData.get_tier_name(slot.level), " 🔀" if can_m else ""]
			tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			tl.add_theme_font_size_override("font_size", 10)
			tl.add_theme_color_override("font_color", t_col)
			tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			vb.add_child(tl)

			var captured: int = i
			btn.pressed.connect(func() -> void:
				_selected_weapon_slot = captured
				_rebuild_shop_weapons_bar(_last_shop_player, _last_shop_wave)
			)
		else:
			btn.text = "Пусто"
			btn.disabled = true
			btn.add_theme_font_size_override("font_size", 11)
			btn.add_theme_color_override("font_color", Color(0.45, 0.45, 0.50))
			btn.add_theme_stylebox_override("disabled", _make_box(Color(0.07, 0.05, 0.08, 0.65), Color(1, 1, 1, 0.12), 9, 1))
		_shop_weapons_row.add_child(btn)

	# Selected weapon actions: FREE merge (if duplicate equipped), direct upgrade, or sell
	if _selected_weapon_slot < p.weapons.size():
		var sel: CombatState.WeaponSlot = p.weapons[_selected_weapon_slot]
		var wdef: WeaponDef = GameData.get_weapon_def(sel.id)
		if wdef != null:
			var can_merge_pair: bool = _has_same_tier_partner(p, _selected_weapon_slot)
			_btn_shop_merge_w.visible = can_merge_pair
			if can_merge_pair:
				_btn_shop_merge_w.text = "🔀 СЛИТЬ 2× → Т%s (БЕСПЛАТНО!)" % GameData.get_tier_name(sel.level + 1)

			if sel.level >= 4:
				_btn_shop_upgrade_w.text = "%s МАКС (ТИР IV)" % wdef.display_name
				_btn_shop_upgrade_w.disabled = true
			else:
				var upg_cost: int = GameData.get_weapon_direct_upgrade_price(wdef, sel.level, wave_completed)
				_btn_shop_upgrade_w.text = "⬆ Апгрейд → Т%s (%d 🍄)" % [GameData.get_tier_name(sel.level + 1), upg_cost]
				_btn_shop_upgrade_w.disabled = p.spores < upg_cost

			var sell_val: int = GameData.get_weapon_sell_price(wdef, sel.level, wave_completed)
			_btn_shop_sell_w.text = "💰 Продать (+%d)" % sell_val
			_btn_shop_sell_w.disabled = p.weapons.size() <= 1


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
		_btn_mute.text = "🔇" if is_muted else "🔊"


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

	_build_top_hud(safe_top)
	_build_boss_bar(safe_top)
	_build_bottom_hud(safe_bottom)
	_build_start_screen()
	_build_level_up_modal()
	_build_shop_modal()
	_build_pause_modal()
	_build_end_modal()


func _build_top_hud(safe_top: float) -> void:
	_hud_top = HBoxContainer.new()
	_hud_top.anchor_left = 0.0
	_hud_top.anchor_right = 1.0
	_hud_top.offset_left = 12.0
	_hud_top.offset_right = -12.0
	_hud_top.offset_top = safe_top
	_hud_top.offset_bottom = safe_top + 66.0
	_hud_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_hud_top)

	var left_col: VBoxContainer = VBoxContainer.new()
	left_col.add_theme_constant_override("separation", 4)
	left_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_top.add_child(left_col)

	_lbl_spores = _make_pill(left_col, "🍄 0", Color.html("#f6e29f"), Color(0.96, 0.88, 0.62, 0.40))
	_lbl_wave = _make_pill(left_col, "Волна 1/10", Color.html("#e2d4c8"), Color(1.0, 1.0, 1.0, 0.18))

	# Center Wave Countdown Timer (clear, Brotato-style)
	var center_box: CenterContainer = CenterContainer.new()
	center_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_top.add_child(center_box)

	var timer_panel: PanelContainer = PanelContainer.new()
	timer_panel.add_theme_stylebox_override("panel", _make_box(Color(0.06, 0.04, 0.06, 0.85), Color(1, 1, 1, 0.22), 12, 1))
	timer_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center_box.add_child(timer_panel)
	var tm: MarginContainer = MarginContainer.new()
	tm.add_theme_constant_override("margin_left", 14)
	tm.add_theme_constant_override("margin_right", 14)
	tm.add_theme_constant_override("margin_top", 5)
	tm.add_theme_constant_override("margin_bottom", 5)
	tm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	timer_panel.add_child(tm)
	_lbl_timer = Label.new()
	_lbl_timer.text = "0:20"
	_lbl_timer.add_theme_font_size_override("font_size", 22)
	_lbl_timer.add_theme_color_override("font_color", Color.WHITE)
	_lbl_timer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tm.add_child(_lbl_timer)

	var right_row: HBoxContainer = HBoxContainer.new()
	right_row.add_theme_constant_override("separation", 5)
	right_row.alignment = BoxContainer.ALIGNMENT_END
	right_row.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_hud_top.add_child(right_row)

	_weapons_box = HBoxContainer.new()
	_weapons_box.add_theme_constant_override("separation", 3)
	_weapons_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_row.add_child(_weapons_box)

	_btn_mute = _make_icon_btn("🔇" if AudioManager.muted else "🔊")
	_btn_mute.pressed.connect(func() -> void: mute_pressed.emit())
	right_row.add_child(_btn_mute)

	var btn_pause: Button = _make_icon_btn("⏸")
	btn_pause.pressed.connect(func() -> void: pause_pressed.emit())
	right_row.add_child(btn_pause)


func _build_boss_bar(safe_top: float) -> void:
	_boss_bar_wrap = VBoxContainer.new()
	_boss_bar_wrap.anchor_left = 0.0
	_boss_bar_wrap.anchor_right = 1.0
	_boss_bar_wrap.offset_left = 44.0
	_boss_bar_wrap.offset_right = -44.0
	_boss_bar_wrap.offset_top = safe_top + 68.0
	_boss_bar_wrap.offset_bottom = safe_top + 104.0
	_boss_bar_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_bar_wrap.visible = false
	_root.add_child(_boss_bar_wrap)

	_lbl_boss_name = Label.new()
	_lbl_boss_name.text = "КОСТЯНОЙ ДЖАГГЕРНАУТ"
	_lbl_boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_boss_name.add_theme_font_size_override("font_size", 12)
	_lbl_boss_name.add_theme_color_override("font_color", Color.html("#ff9c9c"))
	_boss_bar_wrap.add_child(_lbl_boss_name)

	var boss_track: Panel = Panel.new()
	boss_track.custom_minimum_size = Vector2(0, 12)
	boss_track.add_theme_stylebox_override("panel", _make_box(Color(0.05, 0.02, 0.03, 0.9), Color(1.0, 0.3, 0.3, 0.65), 6, 1))
	boss_track.clip_contents = true
	_boss_bar_wrap.add_child(boss_track)

	_boss_fill = ColorRect.new()
	_boss_fill.color = Color.html("#e11d48")
	_boss_fill.set_anchors_preset(Control.PRESET_FULL_RECT)
	boss_track.add_child(_boss_fill)


func _build_bottom_hud(safe_bottom: float) -> void:
	_hud_bottom = HBoxContainer.new()
	_hud_bottom.anchor_left = 0.0
	_hud_bottom.anchor_right = 1.0
	_hud_bottom.anchor_top = 1.0
	_hud_bottom.anchor_bottom = 1.0
	_hud_bottom.offset_left = 14.0
	_hud_bottom.offset_right = -14.0
	_hud_bottom.offset_top = -(safe_bottom + 82.0)
	_hud_bottom.offset_bottom = -safe_bottom
	_hud_bottom.add_theme_constant_override("separation", 12)
	_hud_bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_hud_bottom)

	var orb_col: VBoxContainer = VBoxContainer.new()
	orb_col.alignment = BoxContainer.ALIGNMENT_CENTER
	orb_col.add_theme_constant_override("separation", 3)
	orb_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_bottom.add_child(orb_col)

	var orb_panel: Panel = Panel.new()
	orb_panel.custom_minimum_size = Vector2(60, 60)
	orb_panel.clip_contents = true
	orb_panel.add_theme_stylebox_override("panel", _make_box(Color.html("#1c0b0e"), Color.html("#7a686c"), 30, 3))
	orb_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	orb_col.add_child(orb_panel)

	_hp_orb_fill = ColorRect.new()
	_hp_orb_fill.color = Color.html("#d92638")
	_hp_orb_fill.set_anchors_preset(Control.PRESET_FULL_RECT)
	orb_panel.add_child(_hp_orb_fill)

	_lbl_hp = Label.new()
	_lbl_hp.text = "100"
	_lbl_hp.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lbl_hp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_hp.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lbl_hp.add_theme_font_size_override("font_size", 17)
	_lbl_hp.add_theme_color_override("font_color", Color.WHITE)
	orb_panel.add_child(_lbl_hp)

	_lbl_lvl = Label.new()
	_lbl_lvl.text = "LVL 1"
	_lbl_lvl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_lvl.add_theme_font_size_override("font_size", 11)
	_lbl_lvl.add_theme_color_override("font_color", Color.html("#ffd166"))
	orb_col.add_child(_lbl_lvl)

	var right_col: VBoxContainer = VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.size_flags_vertical = Control.SIZE_SHRINK_END
	right_col.add_theme_constant_override("separation", 6)
	right_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_bottom.add_child(right_col)

	var xp_track: Panel = Panel.new()
	xp_track.custom_minimum_size = Vector2(0, 11)
	xp_track.clip_contents = true
	xp_track.add_theme_stylebox_override("panel", _make_box(Color(0.06, 0.04, 0.08, 0.88), Color(0.96, 0.88, 0.62, 0.45), 6, 1))
	right_col.add_child(xp_track)

	_xp_fill = ColorRect.new()
	_xp_fill.color = Color.html("#e8c472")
	_xp_fill.anchor_left = 0.0
	_xp_fill.anchor_top = 0.0
	_xp_fill.anchor_bottom = 1.0
	_xp_fill.anchor_right = 0.0
	xp_track.add_child(_xp_fill)

	var stats_row: HBoxContainer = HBoxContainer.new()
	stats_row.add_theme_constant_override("separation", 12)
	right_col.add_child(stats_row)

	_lbl_dmg = _make_stat_lbl("⚔️ 100%")
	_lbl_spd = _make_stat_lbl("⚡ 100%")
	_lbl_crit = _make_stat_lbl("🎯 8%")
	_lbl_armor = _make_stat_lbl("🛡️ 0")
	stats_row.add_child(_lbl_dmg)
	stats_row.add_child(_lbl_spd)
	stats_row.add_child(_lbl_crit)
	stats_row.add_child(_lbl_armor)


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
	_screen_shop = _make_overlay()
	var card: VBoxContainer = _make_modal_card(_screen_shop, 500.0)
	card.add_theme_constant_override("separation", 9)

	# Shop header + spore balance
	var hdr: HBoxContainer = HBoxContainer.new()
	card.add_child(hdr)

	_shop_title = _make_left_label("МАГАЗИН", 15, Color.WHITE)
	_shop_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(_shop_title)

	_shop_spores_lbl = _make_pill(hdr, "🍄 0", Color.html("#f6e29f"), Color(0.96, 0.88, 0.62, 0.55))

	_shop_stats_lbl = _make_centered_label("", 11, Color.html("#cbd5e1"))
	card.add_child(_shop_stats_lbl)

	# 2x2 Grid of 4 Shop Offers
	_shop_offers_grid = GridContainer.new()
	_shop_offers_grid.columns = 2
	_shop_offers_grid.add_theme_constant_override("h_separation", 8)
	_shop_offers_grid.add_theme_constant_override("v_separation", 8)
	card.add_child(_shop_offers_grid)

	# Equipped weapons bar (4 slots)
	card.add_child(_make_left_label("ТВОЁ ОРУЖИЕ (нажми для слияния 2×, апгрейда или продажи):", 11, Color(0.78, 0.76, 0.82)))
	_shop_weapons_row = HBoxContainer.new()
	_shop_weapons_row.add_theme_constant_override("separation", 6)
	card.add_child(_shop_weapons_row)

	_btn_shop_merge_w = Button.new()
	_btn_shop_merge_w.text = "🔀 СЛИТЬ 2× → ТII (БЕСПЛАТНО!)"
	_btn_shop_merge_w.custom_minimum_size = Vector2(0, 38)
	_btn_shop_merge_w.visible = false
	_btn_shop_merge_w.add_theme_font_size_override("font_size", 13)
	_btn_shop_merge_w.add_theme_color_override("font_color", Color.WHITE)
	_btn_shop_merge_w.add_theme_stylebox_override("normal", _make_box(Color.html("#2563eb"), Color.html("#7dd3fc"), 10, 2))
	_btn_shop_merge_w.add_theme_stylebox_override("hover", _make_box(Color.html("#3b82f6"), Color.WHITE, 10, 2))
	_btn_shop_merge_w.pressed.connect(func() -> void: shop_merge_weapon_pressed.emit(_selected_weapon_slot))
	card.add_child(_btn_shop_merge_w)

	_shop_weapon_actions = HBoxContainer.new()
	_shop_weapon_actions.add_theme_constant_override("separation", 8)
	card.add_child(_shop_weapon_actions)

	_btn_shop_upgrade_w = _make_secondary_btn("⬆ Улучшить")
	_btn_shop_upgrade_w.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_shop_upgrade_w.custom_minimum_size = Vector2(0, 38)
	_btn_shop_upgrade_w.pressed.connect(func() -> void: shop_upgrade_weapon_pressed.emit(_selected_weapon_slot))
	_shop_weapon_actions.add_child(_btn_shop_upgrade_w)

	_btn_shop_sell_w = _make_secondary_btn("💰 Продать")
	_btn_shop_sell_w.custom_minimum_size = Vector2(125, 38)
	_btn_shop_sell_w.pressed.connect(func() -> void: shop_sell_weapon_pressed.emit(_selected_weapon_slot))
	_shop_weapon_actions.add_child(_btn_shop_sell_w)

	# Bottom Row: Reroll + Next Wave
	var bot: HBoxContainer = HBoxContainer.new()
	bot.add_theme_constant_override("separation", 8)
	card.add_child(bot)

	_btn_shop_reroll = _make_secondary_btn("🎲 Реролл")
	_btn_shop_reroll.custom_minimum_size = Vector2(165, 48)
	_btn_shop_reroll.pressed.connect(func() -> void: shop_reroll_pressed.emit())
	bot.add_child(_btn_shop_reroll)

	_btn_shop_next = _make_primary_btn("ВОЛНА 2 →")
	_btn_shop_next.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_shop_next.custom_minimum_size = Vector2(0, 48)
	_btn_shop_next.pressed.connect(func() -> void: shop_next_wave_pressed.emit())
	bot.add_child(_btn_shop_next)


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
