class_name ShopScreen
extends Control
## Shop screen, «Одна линия, один свет» / layout «Список» (see shop_mockup.html).
## One theme: deep teal mine, cream paper, black ink; gold = currency, lime = action.
## Offers are full-width rows; tapping a row or an arsenal weapon opens a bottom
## detail sheet. Nothing appears or disappears instantly.

signal buy_pressed(index: int)
signal lock_pressed(index: int)
signal reroll_pressed
signal upgrade_pressed(slot_index: int)
signal merge_pressed(slot_index: int)
signal sell_pressed(slot_index: int)
signal next_pressed

const INK: Color = Color("#15110e")
const BG0: Color = Color("#10201f")
const BG2: Color = Color("#24504b")
const PAPER: Color = Color("#f8f1dd")
const PAPER2: Color = Color("#e9dcb8")
const GOLD: Color = Color("#ffcf3a")
const GO: Color = Color("#a8e05f")
const BLOOD: Color = Color("#b3261e")
const DEEP_SHADOW: Color = Color(0.024, 0.04, 0.04, 0.9)
const COL_W: float = 540.0
const ROW_H: float = 110.0

var safe_top: float = 14.0
var safe_bottom: float = 16.0

var _font_d: Font = null   # Amatic SC Bold — display
var _font_b: Font = null   # Shantell Sans 500 — body
var _font_bb: Font = null  # Shantell Sans 800 — labels / tags

# --- latest data from the game ---
var _p: CombatState.PlayerState = null
var _offers: Array = []
var _wave_done: int = 1
var _next_wave: int = 2
var _reroll_cost: int = 0
var _can_reroll: bool = false

# --- ui state ---
var _detail: Dictionary = {}       # {"type": "offer"|"weapon", "idx": int}
var _stats_open: bool = false
var _stats_item: String = ""
var _busy: bool = false
var _seen: Dictionary = {}          # anim key -> true (keys on screen last build)
var _pending_toast: String = ""
var _last_spores: int = -1
var _last_say: String = ""
var _tex_cache: Dictionary = {}

# --- nodes ---
var _col: Control = null
var _spores_box: InkBox = null
var _spores_lbl: Label = null
var _sub_lbl: Label = null
var _keeper: TextureRect = null
var _keeper_base: Vector2 = Vector2.ZERO
var _say_box: InkBox = null
var _say_lbl: RichTextLabel = null
var _rows: VBoxContainer = null
var _belt_lbl: Label = null
var _slots: HBoxContainer = null
var _reroll_box: InkBox = null
var _reroll_sub: Label = null
var _next_sub: Label = null
var _toast_box: InkBox = null
var _toast_lbl: Label = null
var _toast_tween: Tween = null
var _detail_layer: Control = null
var _detail_box: InkBox = null
var _detail_slider: Control = null
var _stats_layer: Control = null
var _stats_box: InkBox = null


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_font_d = load("res://assets/ui/fonts/AmaticSC-Bold.ttf") as Font
	_font_b = _shantell(500)
	_font_bb = _shantell(800)


## Shopkeeper idle: continuous sine "breathing" (bob + soft squash + slight sway),
## driven by time so it never snaps or reverses abruptly.
func _process(_delta: float) -> void:
	if not visible or _keeper == null:
		return
	var t: float = float(Time.get_ticks_msec()) / 1000.0
	var breath: float = sin(t * 1.9)
	_keeper.position = _keeper_base + Vector2(0.0, -1.2 * (breath + 1.0))
	_keeper.scale = Vector2(1.0 + 0.012 * breath, 1.0 - 0.016 * breath)
	_keeper.rotation_degrees = sin(t * 0.95) * 1.4


func _shantell(weight: int) -> Font:
	var base: FontFile = load("res://assets/ui/fonts/ShantellSans.ttf") as FontFile
	var fv: FontVariation = FontVariation.new()
	fv.base_font = base
	fv.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
	return fv


func build(top: float, bottom: float) -> void:
	safe_top = top
	safe_bottom = bottom
	_build_background()
	_col = Control.new()
	_col.anchor_left = 0.5
	_col.anchor_right = 0.5
	_col.anchor_bottom = 1.0
	_col.offset_left = -COL_W * 0.5
	_col.offset_right = COL_W * 0.5
	_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_col)
	_build_header()
	_build_keeper()
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 12)
	_rows.position = Vector2(18, safe_top + 218)
	_rows.size = Vector2(COL_W - 36, 0)
	_rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_col.add_child(_rows)
	_build_belt()
	_build_bottom()
	_build_toast()
	_build_detail_layer()
	_build_stats_layer()


# =========================================================================
# PUBLIC: refresh from game state (called on every EventBus.shop_updated)
# =========================================================================
func update_shop(wave_completed: int, next_wave: int, p: CombatState.PlayerState, offers: Array, reroll_cost: int, can_reroll: bool) -> void:
	var opening: bool = not visible
	_p = p
	_offers = offers
	_wave_done = wave_completed
	_next_wave = next_wave
	_reroll_cost = reroll_cost
	_can_reroll = can_reroll
	_busy = false
	if opening:
		_seen.clear()
		_detail = {}
		_stats_open = false
		_detail_layer.visible = false
		_stats_layer.visible = false
		_last_spores = -1
		_last_say = ""
		modulate.a = 0.0
		visible = true
		create_tween().tween_property(self, "modulate:a", 1.0, 0.22)

	# spores + header
	_spores_lbl.text = str(p.spores)
	if _last_spores >= 0 and _last_spores != p.spores:
		_bump(_spores_box)
	_last_spores = p.spores
	_sub_lbl.text = "волна %d позади" % wave_completed

	var now: Dictionary = {}
	_rebuild_rows(now)
	_rebuild_slots(now)
	_seen = now

	_reroll_sub.text = "%d спор" % reroll_cost
	_reroll_box.modulate.a = 1.0 if can_reroll else 0.45
	_next_sub.text = "волна %d · босс" % next_wave if next_wave >= GameData.TOTAL_WAVES else "волна %d" % next_wave

	# a detail sheet pointing at something that is gone closes itself
	if not _detail.is_empty() and not _detail_valid():
		_detail = {}
		_detail_layer.visible = false
	if not _detail.is_empty():
		_fill_detail()
	if _stats_open:
		_fill_stats()
	_update_say()

	if not _pending_toast.is_empty():
		show_toast(_pending_toast)
		_pending_toast = ""


func hide_shop() -> void:
	visible = false
	_detail = {}
	_stats_open = false


# =========================================================================
# BUILD: static parts
# =========================================================================
func _build_background() -> void:
	var bg: ColorRect = ColorRect.new()
	bg.color = BG0
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var tex: TextureRect = TextureRect.new()
	tex.texture = _tex("res://assets/textures/wall_fungal.jpg")
	tex.set_anchors_preset(Control.PRESET_FULL_RECT)
	tex.stretch_mode = TextureRect.STRETCH_TILE
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.modulate = Color(1, 1, 1, 0.09)
	tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tex)

	# soft light behind the shopkeeper
	var light: TextureRect = TextureRect.new()
	var g: Gradient = Gradient.new()
	g.set_color(0, Color(BG2, 0.95))
	g.set_color(1, Color(BG2, 0.0))
	var gt: GradientTexture2D = GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 256
	gt.height = 256
	light.texture = gt
	light.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	light.anchor_left = 0.5
	light.anchor_right = 0.5
	light.offset_left = -380
	light.offset_right = 380
	light.offset_top = safe_top - 260
	light.offset_bottom = safe_top + 480
	light.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(light)

	# dark mushroom silhouettes at the edges
	for side: int in [0, 1]:
		var sil: TextureRect = TextureRect.new()
		sil.texture = _tex("res://assets/sprites/prop_mushrooms.png")
		sil.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sil.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
		sil.modulate = Color(0, 0, 0, 0.38)
		sil.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if side == 0:
			sil.anchor_top = 1.0
			sil.anchor_bottom = 1.0
			sil.offset_left = -70
			sil.offset_right = 160
			sil.offset_top = -170 - 230
			sil.offset_bottom = -170
			sil.rotation_degrees = -8
		else:
			sil.anchor_left = 1.0
			sil.anchor_right = 1.0
			sil.anchor_top = 1.0
			sil.anchor_bottom = 1.0
			sil.offset_left = -180
			sil.offset_right = 80
			sil.offset_top = -300 - 260
			sil.offset_bottom = -300
			sil.flip_h = true
			sil.rotation_degrees = 6
		add_child(sil)

	var floor_rect: TextureRect = TextureRect.new()
	var fg: Gradient = Gradient.new()
	fg.set_color(0, Color(0.024, 0.047, 0.047, 0.0))
	fg.set_color(1, Color(0.024, 0.047, 0.047, 0.55))
	var ft: GradientTexture2D = GradientTexture2D.new()
	ft.gradient = fg
	ft.fill_from = Vector2(0, 0)
	ft.fill_to = Vector2(0, 1)
	ft.width = 4
	ft.height = 64
	floor_rect.texture = ft
	floor_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	floor_rect.anchor_top = 1.0
	floor_rect.anchor_right = 1.0
	floor_rect.anchor_bottom = 1.0
	floor_rect.offset_top = -330
	floor_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(floor_rect)


func _build_header() -> void:
	var t: float = safe_top
	_spores_box = _ink(GOLD, Vector2(78, 78))
	_spores_box.circle = true
	_spores_box.border_w = 4.0
	_spores_box.pad = Vector4.ZERO
	_spores_box.position = Vector2(16, t)
	_spores_box.size = Vector2(78, 78)
	_spores_box.pivot_offset = Vector2(39, 39)
	_col.add_child(_spores_box)
	var sv: VBoxContainer = _vbox(-6)
	sv.alignment = BoxContainer.ALIGNMENT_CENTER
	_spores_box.add_child(sv)
	_spores_lbl = _label("0", _font_d, 40, INK, true)
	_spores_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sv.add_child(_spores_lbl)
	var sl: Label = _label("СПОР", _font_bb, 11, INK)
	sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sv.add_child(sl)

	var title: Label = _label("ЛАВКА", _font_d, 66, PAPER, true)
	title.add_theme_color_override("font_shadow_color", INK)
	title.add_theme_constant_override("shadow_offset_x", 3)
	title.add_theme_constant_override("shadow_offset_y", 3)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.position = Vector2(120, t - 8)
	title.size = Vector2(COL_W - 240, 70)
	_col.add_child(title)
	_sub_lbl = _label("волна 1 позади", _font_bb, 14, Color(PAPER, 0.75))
	_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub_lbl.position = Vector2(120, t + 60)
	_sub_lbl.size = Vector2(COL_W - 240, 20)
	_col.add_child(_sub_lbl)

	var stats_btn: InkBox = _ink(PAPER, Vector2(0, 0))
	stats_btn.shadow = Vector2(3, 4)
	stats_btn.pad = Vector4(12, 4, 12, 4)
	stats_btn.add_child(_label("СТАТЫ", _font_bb, 15, INK))
	stats_btn.position = Vector2(COL_W - 16 - 92, t + 16)
	stats_btn.rotation_degrees = 2
	_col.add_child(stats_btn)
	_tappable(stats_btn, _open_stats)


func _build_keeper() -> void:
	var t: float = safe_top
	_keeper = TextureRect.new()
	_keeper.texture = _tex("res://assets/sprites/enemy_shooter_alt.png")
	_keeper.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_keeper.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_keeper.position = Vector2(10, t + 84)
	_keeper.size = Vector2(124, 124)
	_keeper.pivot_offset = Vector2(62, 124)
	_keeper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_col.add_child(_keeper)
	_keeper_base = _keeper.position

	_say_box = _ink(PAPER, Vector2(COL_W - 138 - 18, 0))
	_say_box.pad = Vector4(14, 8, 14, 8)
	_say_box.position = Vector2(138, t + 110)
	_say_box.pivot_offset = Vector2(0, 30)
	_col.add_child(_say_box)
	_say_lbl = RichTextLabel.new()
	_say_lbl.bbcode_enabled = true
	_say_lbl.fit_content = true
	_say_lbl.scroll_active = false
	_say_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_say_lbl.add_theme_font_override("normal_font", _font_b)
	_say_lbl.add_theme_font_override("bold_font", _font_bb)
	_say_lbl.add_theme_font_size_override("normal_font_size", 17)
	_say_lbl.add_theme_font_size_override("bold_font_size", 17)
	_say_lbl.add_theme_color_override("default_color", INK)
	_say_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# a wrapping label needs a known width, or it measures itself one word per line
	_say_lbl.custom_minimum_size = Vector2(COL_W - 138 - 18 - 28, 0)
	_say_box.add_child(_say_lbl)
	var tail: Polygon2D = Polygon2D.new()
	tail.polygon = PackedVector2Array([Vector2(0, 14), Vector2(-15, 22), Vector2(0, 30)])
	tail.color = INK
	_say_box.add_child(tail)


func _build_belt() -> void:
	_belt_lbl = _label("АРСЕНАЛ 0/4", _font_bb, 13, Color(PAPER, 0.8))
	_belt_lbl.anchor_top = 1.0
	_belt_lbl.anchor_bottom = 1.0
	_belt_lbl.offset_left = 20
	_belt_lbl.offset_top = -safe_bottom - 186
	_belt_lbl.offset_bottom = -safe_bottom - 168
	_col.add_child(_belt_lbl)
	_slots = HBoxContainer.new()
	_slots.add_theme_constant_override("separation", 10)
	_slots.anchor_top = 1.0
	_slots.anchor_right = 1.0
	_slots.anchor_bottom = 1.0
	_slots.offset_left = 18
	_slots.offset_right = -18
	_slots.offset_top = -safe_bottom - 164
	_slots.offset_bottom = -safe_bottom - 90
	_slots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_col.add_child(_slots)


func _build_bottom() -> void:
	var bar: HBoxContainer = HBoxContainer.new()
	bar.add_theme_constant_override("separation", 14)
	bar.anchor_top = 1.0
	bar.anchor_right = 1.0
	bar.anchor_bottom = 1.0
	bar.offset_left = 18
	bar.offset_right = -18
	bar.offset_top = -safe_bottom - 66
	bar.offset_bottom = -safe_bottom
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_col.add_child(bar)

	_reroll_box = _ink(PAPER, Vector2(150, 66))
	_reroll_box.pad = Vector4(6, 2, 6, 4)
	bar.add_child(_reroll_box)
	var rv: VBoxContainer = _vbox(-4)
	rv.alignment = BoxContainer.ALIGNMENT_CENTER
	_reroll_box.add_child(rv)
	var rl: Label = _label("ПЕРЕТАСОВАТЬ", _font_d, 29, INK, true)
	rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rv.add_child(rl)
	_reroll_sub = _label("0 спор", _font_bb, 13, INK)
	_reroll_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rv.add_child(_reroll_sub)
	_tappable(_reroll_box, _on_reroll)

	var next: InkBox = _ink(GO, Vector2(0, 66))
	next.shadow = Vector2(5, 6)
	next.pad = Vector4(6, 0, 6, 4)
	next.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(next)
	var nv: VBoxContainer = _vbox(-10)
	nv.alignment = BoxContainer.ALIGNMENT_CENTER
	next.add_child(nv)
	var nl: Label = _label("ВНИЗ", _font_d, 52, INK, true)
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nv.add_child(nl)
	_next_sub = _label("волна 2", _font_bb, 13, INK)
	_next_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nv.add_child(_next_sub)
	_tappable(next, func() -> void:
		if not _busy:
			next_pressed.emit()
	)


func _build_toast() -> void:
	_toast_box = _ink(GOLD, Vector2.ZERO)
	_toast_box.shadow = Vector2(3, 4)
	_toast_box.pad = Vector4(14, 5, 14, 6)
	_toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_box.visible = false
	_toast_box.rotation_degrees = -2
	_toast_lbl = _label("", _font_bb, 15, INK)
	_toast_box.add_child(_toast_lbl)
	_col.add_child(_toast_box)


func _build_detail_layer() -> void:
	_detail_layer = Control.new()
	_detail_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_detail_layer.visible = false
	add_child(_detail_layer)
	var dim: ColorRect = ColorRect.new()
	dim.color = Color(0.024, 0.04, 0.04, 0.62)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_detail_layer.add_child(dim)
	_tappable(dim, func() -> void: _close_detail(), false)
	# the sheet sits in a plain slider so it can animate while its own height changes
	_detail_slider = Control.new()
	_detail_slider.set_anchors_preset(Control.PRESET_FULL_RECT)
	_detail_slider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_detail_layer.add_child(_detail_slider)
	_detail_box = _ink(PAPER, Vector2.ZERO)
	_detail_box.mouse_filter = Control.MOUSE_FILTER_STOP
	_detail_box.shadow = Vector2(6, 8)
	_detail_box.pad = Vector4(18, 18, 18, 16)
	_detail_box.anchor_left = 0.5
	_detail_box.anchor_right = 0.5
	_detail_box.anchor_top = 1.0
	_detail_box.anchor_bottom = 1.0
	_detail_box.offset_left = -COL_W * 0.5 + 14
	_detail_box.offset_right = COL_W * 0.5 - 14
	_detail_box.offset_bottom = -safe_bottom
	_detail_box.offset_top = -safe_bottom - 10
	_detail_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_detail_slider.add_child(_detail_box)


func _build_stats_layer() -> void:
	_stats_layer = Control.new()
	_stats_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_stats_layer.visible = false
	add_child(_stats_layer)
	var dim: ColorRect = ColorRect.new()
	dim.color = Color(0.024, 0.04, 0.04, 0.7)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_stats_layer.add_child(dim)
	_tappable(dim, _close_stats, false)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stats_layer.add_child(center)
	_stats_box = _ink(PAPER, Vector2(420, 0))
	_stats_box.shadow = Vector2(8, 10)
	_stats_box.pad = Vector4(20, 14, 20, 18)
	_stats_box.mouse_filter = Control.MOUSE_FILTER_STOP
	_stats_box.resized.connect(func() -> void: _stats_box.pivot_offset = _stats_box.size * 0.5)
	center.add_child(_stats_box)


# =========================================================================
# BUILD: dynamic parts
# =========================================================================
func _rebuild_rows(now: Dictionary) -> void:
	for ch: Node in _rows.get_children():
		_rows.remove_child(ch)
		ch.queue_free()
	var stagger: int = 0
	for i: int in range(_offers.size()):
		var o: Dictionary = _offers[i] as Dictionary
		var key: String = "row:" + _okey(o)
		var row: Control
		if bool(o.get("sold", false)):
			key += ":sold"
			row = _build_sold_row()
		else:
			row = _build_row(o, i, now)
		row.set_meta("idx", i)
		row.set_meta("locked", bool(o.get("locked", false)))
		_rows.add_child(row)
		now[key] = true
		if not _seen.has(key):
			_anim_in(row, "fade" if key.ends_with(":sold") else "slide", stagger * 0.055)
			stagger += 1


func _build_row(o: Dictionary, idx: int, now: Dictionary) -> Control:
	var tier: int = int(o.get("tier", 1))
	var locked: bool = bool(o.get("locked", false))
	var can_buy: bool = bool(o.get("can_buy", false))
	var slots_full: bool = bool(o.get("slots_full", false))
	var row: InkBox = _ink(PAPER, Vector2(0, ROW_H))
	row.tier = tier
	row.pad = Vector4(12, 5, 12, 5)
	_tappable(row, func() -> void: _open_detail("offer", idx), false)

	var h: HBoxContainer = HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(h)

	h.add_child(_art_box(String(o.get("icon_path", "")), 82.0))

	var mid: VBoxContainer = _vbox(1)
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(mid)

	var head: HBoxContainer = HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.add_child(head)
	var name_txt: String = _short_name(o)
	var nm: Label = _label(name_txt.to_upper(), _font_d, 29, INK, true)
	nm.clip_text = true
	nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var w: float = _font_d.get_string_size(nm.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 29).x + 4.0
	nm.custom_minimum_size = Vector2(minf(w, 224.0), 0)
	head.add_child(nm)

	var pin: InkBox = _ink(GOLD if locked else PAPER, Vector2(38, 38))
	pin.circle = true
	pin.border_w = 2.5
	pin.dashed = not locked
	pin.shadow = Vector2(2, 3) if locked else Vector2.ZERO
	pin.hit_grow = 9.0
	pin.pad = Vector4.ZERO
	pin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pin.pivot_offset = Vector2(19, 19)
	var icon: Control = _pin_icon(locked)
	pin.add_child(icon)
	head.add_child(pin)
	_tappable(pin, func() -> void: _on_lock(idx))
	var pkey: String = "pin:%s:%d" % [_okey(o), 1 if locked else 0]
	now[pkey] = true
	if not _seen.has(pkey) and _seen.has("row:" + _okey(o)):
		_anim_in(pin, "pop", 0.0)

	var tags: HBoxContainer = HBoxContainer.new()
	tags.add_theme_constant_override("separation", 5)
	tags.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.add_child(tags)
	tags.add_child(_type_tag("ОРУЖИЕ" if String(o.get("kind", "")) == "weapon" else "ПРЕДМЕТ"))
	tags.add_child(_tier_badge(tier))

	# rows show only the first sentence; the full text is in the detail sheet
	mid.add_child(_effect_text(_first_sentence(String(o.get("pros", ""))), String(o.get("cons", "")), 13, 36.0))

	# Buy owns the whole right column
	var buy: InkBox = _ink(GO if can_buy else PAPER2, Vector2(96, 84))
	buy.shadow = Vector2(4, 5) if can_buy else Vector2.ZERO
	buy.pad = Vector4(4, 6, 4, 6)
	buy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(buy)
	var bv: VBoxContainer = _vbox(4)
	bv.alignment = BoxContainer.ALIGNMENT_CENTER
	buy.add_child(bv)
	bv.add_child(_price_pill(int(o.get("price", 0)), not can_buy and not slots_full))
	var btxt: String = "ВЗЯТЬ"
	if slots_full:
		btxt = "Нет места"
	elif bool(o.get("can_merge", false)) and can_buy:
		btxt = "СПЛАВИТЬ"
	elif not can_buy:
		btxt = "Мало спор"
	var bl: Label
	if can_buy:
		bl = _label(btxt, _font_d, 29, INK, true)
	else:
		bl = _label(btxt, _font_bb, 13, INK)
	bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bv.add_child(bl)
	_tappable(buy, func() -> void: _on_buy(idx))
	return row


func _build_sold_row() -> Control:
	var row: InkBox = _ink(Color(0, 0, 0, 0), Vector2(0, ROW_H))
	row.dashed = true
	row.ink = Color(PAPER, 0.35)
	row.shadow = Vector2.ZERO
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var c: CenterContainer = CenterContainer.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(c)
	var stamp: InkBox = _ink(Color(0, 0, 0, 0), Vector2.ZERO)
	stamp.ink = Color(PAPER, 0.45)
	stamp.border_w = 2.0
	stamp.shadow = Vector2.ZERO
	stamp.pad = Vector4(12, 2, 12, 3)
	stamp.rotation_degrees = -12
	stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stamp.add_child(_label("Забрано", _font_bb, 18, Color(PAPER, 0.55)))
	# containers reset rotation, so the tilted stamp lives in a plain holder
	var holder: Control = Control.new()
	holder.custom_minimum_size = Vector2(130, 40)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(stamp)
	stamp.resized.connect(func() -> void:
		stamp.pivot_offset = stamp.size * 0.5
		stamp.position = (holder.custom_minimum_size - stamp.size) * 0.5
	)
	c.add_child(holder)
	return row


func _rebuild_slots(now: Dictionary) -> void:
	for ch: Node in _slots.get_children():
		_slots.remove_child(ch)
		ch.queue_free()
	var p: CombatState.PlayerState = _p
	_belt_lbl.text = "АРСЕНАЛ %d/%d" % [p.weapons.size(), p.max_weapons]
	var shop_pairs: Dictionary = {}
	for o: Variant in _offers:
		var od: Dictionary = o as Dictionary
		if not bool(od.get("sold", false)) and String(od.get("kind", "")) == "weapon":
			var m: int = _merge_partner_for_offer(od)
			if m >= 0:
				shop_pairs[m] = true
	var stagger: int = 0
	for i: int in range(p.max_weapons):
		var key: String
		var slot: Control
		if i < p.weapons.size():
			var ws: CombatState.WeaponSlot = p.weapons[i]
			key = "slot:%d:%s:%d" % [i, ws.id, ws.level]
			slot = _build_slot(ws, i, shop_pairs.has(i) or _equipped_partner(i) >= 0)
		else:
			key = "empty:%d" % i
			slot = _ink(Color(0, 0, 0, 0), Vector2(0, 74))
			var sb: InkBox = slot as InkBox
			sb.dashed = true
			sb.ink = Color(PAPER, 0.35)
			sb.shadow = Vector2.ZERO
			sb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var el: Label = _label("пусто", _font_b, 14, Color(PAPER, 0.5))
			el.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			el.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			sb.add_child(el)
		slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slot.set_meta("slot", i)
		_slots.add_child(slot)
		now[key] = true
		if not _seen.has(key):
			_anim_in(slot, "pop", stagger * 0.055)
			stagger += 1


func _build_slot(ws: CombatState.WeaponSlot, i: int, pair: bool) -> Control:
	var wdef: WeaponDef = GameData.get_weapon_def(ws.id)
	var box: InkBox = _ink(PAPER2, Vector2(0, 74))
	box.tier = ws.level
	box.shadow = Vector2(3, 4)
	box.shadow_col = DEEP_SHADOW
	box.pad = Vector4.ZERO
	box.pivot_offset = Vector2(56, 37)
	_tappable(box, func() -> void: _open_detail("weapon", i))
	var layer: Control = Control.new()
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(layer)
	var tr: TextureRect = TextureRect.new()
	tr.texture = _tex(wdef.icon_path if wdef != null else "")
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.set_anchors_preset(Control.PRESET_FULL_RECT)
	tr.offset_left = 14
	tr.offset_right = -14
	tr.offset_top = 8
	tr.offset_bottom = -8
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(tr)
	var badge: Control = _tier_badge(ws.level)
	badge.anchor_left = 1.0
	badge.anchor_right = 1.0
	badge.anchor_top = 1.0
	badge.anchor_bottom = 1.0
	badge.offset_left = -30
	badge.offset_right = -6
	badge.offset_top = -24
	badge.offset_bottom = -5
	layer.add_child(badge)
	if pair:
		var tag: PanelContainer = _flat_tag("ПАРА", GOLD, INK, 12, 2)
		tag.anchor_left = 1.0
		tag.anchor_right = 1.0
		tag.offset_left = -48
		tag.offset_right = 4
		tag.offset_top = -12
		tag.offset_bottom = 8
		tag.rotation_degrees = 8
		layer.add_child(tag)
	return box


# =========================================================================
# DETAIL SHEET
# =========================================================================
func _open_detail(kind: String, idx: int) -> void:
	if _busy:
		return
	_detail = {"type": kind, "idx": idx}
	_fill_detail()
	_update_say()
	_detail_layer.visible = true
	_detail_layer.modulate.a = 0.0
	_detail_slider.position.y = 70.0
	var tw: Tween = create_tween().set_parallel()
	tw.tween_property(_detail_layer, "modulate:a", 1.0, 0.2)
	tw.tween_property(_detail_slider, "position:y", 0.0, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _close_detail(then: Callable = Callable()) -> void:
	if _detail.is_empty() or not _detail_layer.visible:
		if then.is_valid():
			then.call()
		return
	_busy = true
	var tw: Tween = create_tween().set_parallel()
	tw.tween_property(_detail_layer, "modulate:a", 0.0, 0.22)
	tw.tween_property(_detail_slider, "position:y", 70.0, 0.22).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(func() -> void:
		_detail_layer.visible = false
		_detail_slider.position.y = 0.0
		_detail = {}
		_busy = false
		_update_say()
		if then.is_valid():
			then.call()
	)


func _detail_valid() -> bool:
	var i: int = int(_detail.get("idx", -1))
	if String(_detail.get("type", "")) == "offer":
		return i >= 0 and i < _offers.size() and not bool((_offers[i] as Dictionary).get("sold", false))
	return i >= 0 and i < _p.weapons.size()


func _fill_detail() -> void:
	for ch: Node in _detail_box.get_children():
		_detail_box.remove_child(ch)
		ch.queue_free()
	var i: int = int(_detail.get("idx", -1))
	var is_offer: bool = String(_detail.get("type", "")) == "offer"
	var title: String
	var icon_path: String
	var tier: int
	var type_txt: String
	var desc: String
	var cons: String = ""
	var deltas: String = ""
	var actions: HBoxContainer = HBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	actions.custom_minimum_size = Vector2(0, 54)
	actions.mouse_filter = Control.MOUSE_FILTER_IGNORE

	if is_offer:
		var o: Dictionary = _offers[i] as Dictionary
		tier = int(o.get("tier", 1))
		title = _short_name(o) + (" " + GameData.get_tier_name(tier) if String(o.get("kind", "")) == "weapon" else "")
		icon_path = String(o.get("icon_path", ""))
		type_txt = "ОРУЖИЕ" if String(o.get("kind", "")) == "weapon" else "ПРЕДМЕТ"
		desc = String(o.get("pros", ""))
		cons = String(o.get("cons", ""))
		if String(o.get("kind", "")) == "weapon":
			deltas = "Тир %s: урон ×%.2f" % [GameData.get_tier_name(tier), GameData.WEAPON_TIER_DMG[tier]]
			var m: int = _merge_partner_for_offer(o)
			if m >= 0:
				deltas += "     Пара: слот %d → %s" % [m + 1, GameData.get_tier_name(tier + 1)]
		var can_buy: bool = bool(o.get("can_buy", false))
		var main_txt: String = "СПЛАВИТЬ" if bool(o.get("can_merge", false)) else "ВЗЯТЬ"
		if bool(o.get("slots_full", false)):
			main_txt = "НЕТ МЕСТА"
		elif not can_buy:
			main_txt = "МАЛО СПОР"
		actions.add_child(_action_btn(main_txt, int(o.get("price", 0)), true, can_buy, func() -> void: _on_buy(i), 1.5))
		var locked: bool = bool(o.get("locked", false))
		actions.add_child(_action_btn("ОТКРЕПИТЬ" if locked else "ОТЛОЖИТЬ", -1, false, true, func() -> void: _on_lock(i), 1.0))
	else:
		var ws: CombatState.WeaponSlot = _p.weapons[i]
		var wdef: WeaponDef = GameData.get_weapon_def(ws.id)
		tier = ws.level
		title = "%s %s" % [wdef.display_name, GameData.get_tier_name(tier)]
		icon_path = wdef.icon_path
		type_txt = "ТВОЁ ОРУЖИЕ"
		var partner: int = _equipped_partner(i)
		desc = "Две одинаковые пушки — сплавлю бесплатно, выйдет %s." % GameData.get_tier_name(tier + 1) if partner >= 0 else wdef.desc
		deltas = "Тир %s: урон ×%.2f" % [GameData.get_tier_name(tier), GameData.WEAPON_TIER_DMG[tier]]
		if partner >= 0:
			actions.add_child(_action_btn("СПЛАВИТЬ", -1, true, true, func() -> void: _on_merge(i), 1.5))
		elif tier < 4:
			var upg: int = GameData.get_weapon_direct_upgrade_price(wdef, tier, _wave_done)
			actions.add_child(_action_btn("КОВАТЬ", upg, true, _p.spores >= upg, func() -> void: upgrade_pressed.emit(i), 1.5))
		var sell: int = GameData.get_weapon_sell_price(wdef, tier, _wave_done)
		actions.add_child(_action_btn("ПРОДАТЬ +%d" % sell, -1, false, _p.weapons.size() > 1, func() -> void: _on_sell(i, sell), 1.0))

	_detail_box.tier = tier
	var v: VBoxContainer = _vbox(0)
	_detail_box.add_child(v)

	var head: HBoxContainer = HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(head)
	head.add_child(_art_box(icon_path, 96.0))
	var hv: VBoxContainer = _vbox(6)
	hv.alignment = BoxContainer.ALIGNMENT_CENTER
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(hv)
	var nm: Label = _label(title.to_upper(), _font_d, 40, INK, true)
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hv.add_child(nm)
	var tags: HBoxContainer = HBoxContainer.new()
	tags.add_theme_constant_override("separation", 5)
	tags.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tags.add_child(_type_tag(type_txt))
	tags.add_child(_tier_badge(tier))
	hv.add_child(tags)
	var close: InkBox = _ink(PAPER, Vector2(36, 36))
	close.circle = true
	close.shadow = Vector2.ZERO
	close.hit_grow = 8.0
	close.pad = Vector4.ZERO
	close.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var x: Label = _label("×", _font_bb, 22, INK)
	x.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	x.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	close.add_child(x)
	head.add_child(close)
	_tappable(close, func() -> void: _close_detail())

	var gap: Control = Control.new()
	gap.custom_minimum_size = Vector2(0, 12)
	v.add_child(gap)
	var line: ColorRect = ColorRect.new()
	line.color = INK
	line.custom_minimum_size = Vector2(0, 2)
	v.add_child(line)
	var gap2: Control = Control.new()
	gap2.custom_minimum_size = Vector2(0, 10)
	v.add_child(gap2)

	var d: RichTextLabel = _effect_text(desc, cons, 16, 0.0)
	d.fit_content = true
	d.custom_minimum_size = Vector2(COL_W - 28 - 36, 0)
	v.add_child(d)
	if not deltas.is_empty():
		var dl: Label = _label(deltas, _font_bb, 14, INK)
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var gap3: Control = Control.new()
		gap3.custom_minimum_size = Vector2(0, 8)
		v.add_child(gap3)
		v.add_child(dl)
	var gap4: Control = Control.new()
	gap4.custom_minimum_size = Vector2(0, 16)
	v.add_child(gap4)
	v.add_child(actions)
	# collapse to zero height: the minimum size regrows it upward, glued to the bottom
	_detail_box.offset_top = _detail_box.offset_bottom


func _action_btn(txt: String, price: int, main: bool, enabled: bool, cb: Callable, stretch: float) -> Control:
	var b: InkBox = _ink(GO if main else PAPER, Vector2(0, 54))
	b.shadow = Vector2(4, 5) if main else Vector2(3, 4)
	b.pad = Vector4(8, 2, 8, 4)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_stretch_ratio = stretch
	b.modulate.a = 1.0 if enabled else 0.45
	var h: HBoxContainer = HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 8)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	h.add_child(_label(txt, _font_d, 32 if main else 28, INK, true))
	if price >= 0:
		h.add_child(_price_pill(price, false))
	if enabled:
		_tappable(b, cb)
	else:
		b.mouse_filter = Control.MOUSE_FILTER_STOP
	return b


# =========================================================================
# STATS SHEET
# =========================================================================
func _open_stats() -> void:
	if _busy:
		return
	_stats_open = true
	_stats_item = ""
	_fill_stats()
	_stats_layer.visible = true
	_stats_layer.modulate.a = 0.0
	_stats_box.scale = Vector2(0.85, 0.85)
	var tw: Tween = create_tween().set_parallel()
	tw.tween_property(_stats_layer, "modulate:a", 1.0, 0.2)
	tw.tween_property(_stats_box, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _close_stats() -> void:
	var tw: Tween = create_tween().set_parallel()
	tw.tween_property(_stats_layer, "modulate:a", 0.0, 0.2)
	tw.tween_property(_stats_box, "scale", Vector2(0.9, 0.9), 0.2)
	tw.chain().tween_callback(func() -> void:
		_stats_layer.visible = false
		_stats_open = false
	)


func _fill_stats() -> void:
	for ch: Node in _stats_box.get_children():
		_stats_box.remove_child(ch)
		ch.queue_free()
	var p: CombatState.PlayerState = _p
	var v: VBoxContainer = _vbox(4)
	_stats_box.add_child(v)
	v.add_child(_label("СТАТЫ", _font_d, 44, INK, true))
	var rows: Array = [
		["Макс. ХП", str(roundi(p.max_hp))],
		["Броня", str(roundi(p.armor))],
		["Регенерация", "%.1f" % p.regen],
		["Урон", "%d%%" % roundi(p.dmg_mult * 100.0)],
		["Темп атаки", "%d%%" % roundi(p.atk_spd_mult * 100.0)],
		["Шанс крита", "%d%%" % roundi(p.crit_chance * 100.0)],
		["Скорость", "%d%%" % roundi(p.speed_mult * 100.0)],
		["Доп. отскоки", "+%d" % p.bonus_bounces],
	]
	for r: Variant in rows:
		var pair: Array = r as Array
		var h: HBoxContainer = HBoxContainer.new()
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var k: Label = _label(String(pair[0]), _font_b, 17, INK)
		k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(k)
		h.add_child(_label(String(pair[1]), _font_bb, 17, INK))
		v.add_child(h)
		var sep: ColorRect = ColorRect.new()
		sep.color = Color(INK, 0.25)
		sep.custom_minimum_size = Vector2(0, 2)
		v.add_child(sep)

	var flow: HFlowContainer = HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 8)
	flow.add_theme_constant_override("v_separation", 8)
	flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gap: Control = Control.new()
	gap.custom_minimum_size = Vector2(0, 8)
	v.add_child(gap)
	v.add_child(flow)
	var sel_def: ItemDef = null
	for id: Variant in p.owned_items.keys():
		var idef: ItemDef = GameData.get_item_def(String(id))
		if idef == null:
			continue
		var on: bool = String(id) == _stats_item
		if on:
			sel_def = idef
		var it: InkBox = _ink(GOLD if on else PAPER2, Vector2(50, 50))
		it.border_w = 2.5
		it.shadow = Vector2.ZERO
		it.pad = Vector4(4, 4, 4, 4)
		var tr: TextureRect = TextureRect.new()
		tr.texture = _tex(idef.icon_path)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		it.add_child(tr)
		var cnt: int = int(p.owned_items[id])
		if cnt > 1:
			var c: Label = _label("×%d" % cnt, _font_bb, 11, PAPER)
			c.add_theme_color_override("font_outline_color", INK)
			c.add_theme_constant_override("outline_size", 5)
			c.size_flags_horizontal = Control.SIZE_SHRINK_END
			c.size_flags_vertical = Control.SIZE_SHRINK_END
			it.add_child(c)
		var item_id: String = String(id)
		_tappable(it, func() -> void:
			_stats_item = item_id
			_fill_stats()
		)
		flow.add_child(it)

	var desc: InkBox = _ink(PAPER2, Vector2(0, 64))
	desc.shadow = Vector2.ZERO
	desc.border_w = 2.5
	desc.pad = Vector4(12, 8, 12, 8)
	desc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gap2: Control = Control.new()
	gap2.custom_minimum_size = Vector2(0, 8)
	v.add_child(gap2)
	v.add_child(desc)
	if sel_def != null:
		var dv: VBoxContainer = _vbox(2)
		desc.add_child(dv)
		dv.add_child(_label(sel_def.display_name.to_upper(), _font_d, 28, INK, true))
		var t: RichTextLabel = _effect_text(sel_def.pros_text, sel_def.cons_text, 14, 0.0)
		t.fit_content = true
		t.custom_minimum_size = Vector2(420 - 40 - 24, 0)
		dv.add_child(t)
		_anim_in(dv, "fade", 0.0)
	else:
		var hint: Label = _label("Тапни предмет, чтобы прочитать, что он даёт." if not p.owned_items.is_empty() else "Предметов пока нет.", _font_b, 14, Color(INK, 0.65))
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.add_child(hint)


# =========================================================================
# ACTIONS (animate out first, then tell the game)
# =========================================================================
func _on_buy(idx: int) -> void:
	if _busy or idx < 0 or idx >= _offers.size():
		return
	var o: Dictionary = _offers[idx] as Dictionary
	if bool(o.get("sold", false)) or not bool(o.get("can_buy", false)):
		return
	_pending_toast = ("Сплавлено: %s" if bool(o.get("can_merge", false)) else "Куплено: %s") % _short_name(o)
	var row: Control = _row_node(idx)
	_close_detail(func() -> void:
		_busy = true
		_anim_out([row] if row != null else [], "slide", func() -> void: buy_pressed.emit(idx))
	)


func _on_lock(idx: int) -> void:
	if _busy:
		return
	var o: Dictionary = _offers[idx] as Dictionary
	_pending_toast = ("Снято: %s" if bool(o.get("locked", false)) else "Отложено: %s") % _short_name(o)
	lock_pressed.emit(idx)


func _on_reroll() -> void:
	if _busy or not _can_reroll:
		return
	_busy = true
	var going: Array = []
	for row: Node in _rows.get_children():
		if not bool(row.get_meta("locked", false)):
			going.append(row)
	_pending_toast = "Лоток обновлён"
	_anim_out(going, "slide", func() -> void: reroll_pressed.emit(), 0.24)


func _on_sell(i: int, refund: int) -> void:
	if _busy or _p.weapons.size() <= 1:
		return
	_pending_toast = "Продано +%d спор" % refund
	var slot: Control = _slot_node(i)
	_close_detail(func() -> void:
		_busy = true
		_anim_out([slot] if slot != null else [], "pop", func() -> void: sell_pressed.emit(i))
	)


func _on_merge(i: int) -> void:
	if _busy:
		return
	var j: int = _equipped_partner(i)
	if j < 0:
		return
	var keep: int = mini(i, j)
	var ws: CombatState.WeaponSlot = _p.weapons[i]
	var wdef: WeaponDef = GameData.get_weapon_def(ws.id)
	_pending_toast = "Сплавлено! %s %s" % [wdef.display_name, GameData.get_tier_name(ws.level + 1)]
	var drop: Control = _slot_node(maxi(i, j))
	_busy = true
	_anim_out([drop] if drop != null else [], "pop", func() -> void:
		_detail = {"type": "weapon", "idx": keep}
		merge_pressed.emit(i)
	)


# =========================================================================
# MOTION
# =========================================================================
func _anim_in(n: Control, kind: String, delay: float) -> void:
	n.modulate.a = 0.0
	await get_tree().process_frame
	if not is_instance_valid(n):
		return
	n.pivot_offset = n.size * 0.5
	var tw: Tween = n.create_tween().set_parallel()
	match kind:
		"slide":
			var x0: float = n.position.x
			n.position.x = x0 + 46.0
			tw.tween_property(n, "position:x", x0, 0.38).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_property(n, "modulate:a", 1.0, 0.25).set_delay(delay)
		"pop":
			n.scale = Vector2(0.8, 0.8)
			tw.tween_property(n, "scale", Vector2.ONE, 0.3).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_property(n, "modulate:a", 1.0, 0.2).set_delay(delay)
		_:
			tw.tween_property(n, "modulate:a", 1.0, 0.22).set_delay(delay)


func _anim_out(nodes: Array, kind: String, then: Callable, dur: float = 0.22) -> void:
	if nodes.is_empty():
		then.call()
		return
	var tw: Tween = create_tween().set_parallel()
	for v: Variant in nodes:
		var n: Control = v as Control
		if n == null:
			continue
		n.pivot_offset = n.size * 0.5
		tw.tween_property(n, "modulate:a", 0.0, dur).set_ease(Tween.EASE_IN)
		if kind == "slide":
			tw.tween_property(n, "position:x", n.position.x - 46.0, dur).set_ease(Tween.EASE_IN)
		else:
			tw.tween_property(n, "scale", Vector2(0.8, 0.8), dur).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(then)


func _bump(n: Control) -> void:
	n.scale = Vector2(1.18, 1.18)
	n.create_tween().tween_property(n, "scale", Vector2.ONE, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func show_toast(text: String) -> void:
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast_lbl.text = text
	_toast_box.reset_size()
	_toast_box.visible = true
	await get_tree().process_frame
	_toast_box.reset_size()
	var sz: Vector2 = _toast_box.size
	_toast_box.position = Vector2((COL_W - sz.x) * 0.5, safe_top + 186)
	_toast_box.pivot_offset = sz * 0.5
	_toast_box.modulate.a = 0.0
	_toast_box.scale = Vector2(0.5, 0.5)
	var y0: float = _toast_box.position.y
	_toast_tween = create_tween()
	_toast_tween.set_parallel()
	_toast_tween.tween_property(_toast_box, "modulate:a", 1.0, 0.18)
	_toast_tween.tween_property(_toast_box, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_toast_tween.chain().tween_interval(1.5)
	_toast_tween.chain().tween_property(_toast_box, "modulate:a", 0.0, 0.2)
	_toast_tween.parallel().tween_property(_toast_box, "position:y", y0 - 14.0, 0.2)
	_toast_tween.chain().tween_callback(func() -> void: _toast_box.visible = false)


func _update_say() -> void:
	var txt: String = "Живой? Тогда торгуем."
	var any_pair: bool = false
	for i: int in range(_p.weapons.size()):
		if _equipped_partner(i) >= 0:
			any_pair = true
	if any_pair:
		txt = "Живой? Тогда торгуем. Вижу у тебя [bgcolor=#ffcf3a][b]пару[/b][/bgcolor]."
	if not _detail.is_empty():
		var i: int = int(_detail.get("idx", -1))
		if String(_detail.get("type", "")) == "offer" and i < _offers.size():
			var o: Dictionary = _offers[i] as Dictionary
			if bool(o.get("slots_full", false)):
				txt = "Руки заняты. Продай что-нибудь."
			elif not bool(o.get("can_buy", false)):
				txt = "Без спор не отдам."
			else:
				txt = "%s? Хороший выбор." % _short_name(o)
		elif i < _p.weapons.size():
			txt = "Двойняшки! Сплавлю [bgcolor=#ffcf3a][b]даром[/b][/bgcolor]." if _equipped_partner(i) >= 0 else "Перекую или куплю. Решай."
	if txt == _last_say:
		return
	_last_say = txt
	_say_lbl.text = txt
	_say_box.reset_size()
	_say_box.size.x = COL_W - 138 - 18
	if visible:
		_say_box.scale = Vector2(0.88, 0.88)
		_say_box.modulate.a = 0.0
		var tw: Tween = create_tween().set_parallel()
		tw.tween_property(_say_box, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(_say_box, "modulate:a", 1.0, 0.2)


# =========================================================================
# HELPERS
# =========================================================================
func _okey(o: Dictionary) -> String:
	return "%s:%s" % [String(o.get("unique_key", "")), str(o.get("id", ""))]


func _short_name(o: Dictionary) -> String:
	var n: String = String(o.get("name", ""))
	if String(o.get("kind", "")) == "weapon":
		var suffix: String = " " + GameData.get_tier_name(int(o.get("tier", 1)))
		if n.ends_with(suffix):
			n = n.substr(0, n.length() - suffix.length())
	return n


func _first_sentence(s: String) -> String:
	var cut: int = s.find(". ")
	return s.substr(0, cut + 1) if cut > 0 else s


func _equipped_partner(i: int) -> int:
	if i < 0 or i >= _p.weapons.size():
		return -1
	var cur: CombatState.WeaponSlot = _p.weapons[i]
	if cur.level >= 4:
		return -1
	for j: int in range(_p.weapons.size()):
		if j != i and _p.weapons[j].id == cur.id and _p.weapons[j].level == cur.level:
			return j
	return -1


func _merge_partner_for_offer(o: Dictionary) -> int:
	var tier: int = int(o.get("tier", 1))
	if tier >= 4:
		return -1
	for j: int in range(_p.weapons.size()):
		if _p.weapons[j].id == String(o.get("id", "")) and _p.weapons[j].level == tier:
			return j
	return -1


func _row_node(idx: int) -> Control:
	for n: Node in _rows.get_children():
		if int(n.get_meta("idx", -1)) == idx:
			return n as Control
	return null


func _slot_node(i: int) -> Control:
	for n: Node in _slots.get_children():
		if int(n.get_meta("slot", -1)) == i:
			return n as Control
	return null


func _tex(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if not _tex_cache.has(path):
		_tex_cache[path] = _mipmapped(load(path) as Texture2D)
	return _tex_cache[path] as Texture2D


## Sprites are 256–512px but drawn at 60–124px. Without mipmaps the ink outlines
## flicker as soon as anything scales or slides — so build a mipmapped copy.
func _mipmapped(src: Texture2D) -> Texture2D:
	if src == null:
		return null
	var img: Image = src.get_image()
	if img == null:
		return src
	if img.is_compressed():
		img.decompress()
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Taps: press squashes the control a little; release inside fires `cb`.
func _tappable(c: Control, cb: Callable, squash: bool = true) -> void:
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	c.gui_input.connect(func(ev: InputEvent) -> void:
		var mb: InputEventMouseButton = ev as InputEventMouseButton
		if mb == null or mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if mb.pressed:
			if squash:
				c.pivot_offset = c.size * 0.5
				c.scale = Vector2(0.96, 0.96)
		else:
			if squash:
				c.create_tween().tween_property(c, "scale", Vector2.ONE, 0.12)
			if c.get_global_rect().grow(12.0).has_point(c.get_global_transform() * mb.position):
				cb.call()
		c.accept_event()
	)


func _ink(fill_col: Color, min_size: Vector2) -> InkBox:
	var b: InkBox = InkBox.new()
	b.fill = fill_col
	b.custom_minimum_size = min_size
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


func _vbox(sep: int) -> VBoxContainer:
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return v


func _label(text: String, font: Font, font_size: int, col: Color, stroke: bool = false) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", col)
	if stroke:
		# thickens the thin hand-lettered strokes, like -webkit-text-stroke in the mockup
		l.add_theme_color_override("font_outline_color", col)
		l.add_theme_constant_override("outline_size", 2)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _effect_text(pros: String, cons: String, font_size: int, max_h: float) -> RichTextLabel:
	var r: RichTextLabel = RichTextLabel.new()
	r.bbcode_enabled = true
	r.scroll_active = false
	r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r.add_theme_font_override("normal_font", _font_b)
	r.add_theme_font_size_override("normal_font_size", font_size)
	r.add_theme_color_override("default_color", INK)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var txt: String = pros
	if not cons.is_empty():
		txt += "  [color=#b3261e]%s[/color]" % cons
	r.text = txt
	if max_h > 0.0:
		r.custom_minimum_size = Vector2(0, max_h)
		r.clip_contents = true
		r.fit_content = false
	return r


func _art_box(icon_path: String, side: float) -> Control:
	var art: InkBox = _ink(PAPER2, Vector2(side, side))
	art.border_w = 2.5
	art.shadow = Vector2.ZERO
	art.wobble = 0.6
	art.pad = Vector4(6, 6, 6, 6)
	art.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var tr: TextureRect = TextureRect.new()
	tr.texture = _tex(icon_path)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.add_child(tr)
	return art


func _flat_tag(text: String, bg: Color, fg: Color, font_size: int, border: int) -> PanelContainer:
	var pc: PanelContainer = PanelContainer.new()
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = INK
	sb.set_border_width_all(border)
	sb.set_corner_radius_all(3)
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	sb.content_margin_top = 0
	sb.content_margin_bottom = 1
	pc.add_theme_stylebox_override("panel", sb)
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l: Label = _label(text, _font_bb, font_size, fg)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pc.add_child(l)
	return pc


func _type_tag(text: String) -> Control:
	return _flat_tag(text, INK, PAPER, 10, 0)


func _tier_badge(tier: int) -> Control:
	var t: PanelContainer = _flat_tag(GameData.get_tier_name(tier), GOLD if tier >= 4 else INK, INK if tier >= 4 else PAPER, 11, 2 if tier >= 4 else 0)
	t.custom_minimum_size = Vector2(24, 18)
	return t


func _price_pill(price: int, poor: bool) -> Control:
	var pc: PanelContainer = PanelContainer.new()
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = PAPER if poor else GOLD
	sb.border_color = INK
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = -1
	sb.content_margin_bottom = 0
	pc.add_theme_stylebox_override("panel", sb)
	pc.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l: Label = _label(str(price), _font_bb, 18, BLOOD if poor else INK)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pc.add_child(l)
	return pc


func _pin_icon(on: bool) -> Control:
	var c: Control = Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var line: Line2D = Line2D.new()
	line.width = 2.6
	line.default_color = INK
	line.joint_mode = Line2D.LINE_JOINT_ROUND
	line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	line.end_cap_mode = Line2D.LINE_CAP_ROUND
	line.antialiased = true
	# pushpin: head, body, needle (24x24 design space, scaled to ~19px)
	line.points = PackedVector2Array([Vector2(9, 3), Vector2(15, 3), Vector2(14, 9), Vector2(18, 13), Vector2(6, 13), Vector2(10, 9), Vector2(9, 3)])
	var needle: Line2D = Line2D.new()
	needle.width = 2.6
	needle.default_color = INK
	needle.begin_cap_mode = Line2D.LINE_CAP_ROUND
	needle.end_cap_mode = Line2D.LINE_CAP_ROUND
	needle.antialiased = true
	needle.points = PackedVector2Array([Vector2(12, 13), Vector2(12, 21)])
	var holder: Node2D = Node2D.new()
	holder.scale = Vector2(0.8, 0.8)
	holder.position = Vector2(19, 19) - Vector2(12, 12) * 0.8
	if on:
		holder.rotation_degrees = -30
		holder.position = Vector2(19, 19) + Vector2(-12, -12).rotated(deg_to_rad(-30)) * 0.8
	holder.add_child(line)
	holder.add_child(needle)
	c.add_child(holder)
	return c
