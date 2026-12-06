class_name InkTheme
extends RefCounted
## Shared look for the hand-inked UI (shop, battle HUD, FX text):
## one palette and two font families, loaded once.

const INK: Color = Color("#15110e")
const BG0: Color = Color("#10201f")
const PAPER: Color = Color("#f8f1dd")
const PAPER2: Color = Color("#e9dcb8")
const GOLD: Color = Color("#ffcf3a")
const GO: Color = Color("#a8e05f")
const BLOOD: Color = Color("#d92638")
const SKY: Color = Color("#7fd4f5")

static var _display: Font = null
static var _body: Font = null
static var _bold: Font = null


## Amatic SC Bold — titles, big numbers, button labels.
static func display() -> Font:
	if _display == null:
		_display = load("res://assets/ui/fonts/AmaticSC-Bold.ttf") as Font
	return _display


## Shantell Sans 500 — readable body text.
static func body() -> Font:
	if _body == null:
		_body = _shantell(500)
	return _body


## Shantell Sans 800 — small labels, tags, damage numbers.
static func bold() -> Font:
	if _bold == null:
		_bold = _shantell(800)
	return _bold


static func _shantell(weight: int) -> Font:
	var fv: FontVariation = FontVariation.new()
	fv.base_font = load("res://assets/ui/fonts/ShantellSans.ttf") as FontFile
	fv.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
	return fv


static func label(text: String, font: Font, font_size: int, col: Color, stroke: bool = false) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", col)
	if stroke:
		l.add_theme_color_override("font_outline_color", col)
		l.add_theme_constant_override("outline_size", 2)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Label readable on top of the busy 3D scene: paper text with a thick ink outline.
static func hud_label(text: String, font: Font, font_size: int, col: Color = PAPER) -> Label:
	var l: Label = label(text, font, font_size, col)
	l.add_theme_color_override("font_outline_color", INK)
	l.add_theme_constant_override("outline_size", 6)
	return l


# ------------------------------------------------------------------------
# Shared builders for the menu screens (start, level-up, pause, run end).
# ------------------------------------------------------------------------
static var _tex_cache: Dictionary = {}


## Mipmapped copy of a sprite, cached: big sprites drawn small stay clean.
static func tex(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if not _tex_cache.has(path):
		var src: Texture2D = load(path) as Texture2D
		var out: Texture2D = src
		if src != null:
			var img: Image = src.get_image()
			if img != null:
				if img.is_compressed():
					img.decompress()
				img.generate_mipmaps()
				out = ImageTexture.create_from_image(img)
		_tex_cache[path] = out
	return _tex_cache[path] as Texture2D


static func sprite(path: String, side: float) -> TextureRect:
	var tr: TextureRect = TextureRect.new()
	tr.texture = tex(path)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	tr.custom_minimum_size = Vector2(side, side)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr


static func box(fill_col: Color, min_size: Vector2 = Vector2.ZERO) -> InkBox:
	var b: InkBox = InkBox.new()
	b.fill = fill_col
	b.custom_minimum_size = min_size
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


static func vbox(sep: int) -> VBoxContainer:
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return v


static func hbox(sep: int) -> HBoxContainer:
	var h: HBoxContainer = HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return h


## Big title: paper display text with a hard ink shadow.
static func title(text: String, font_size: int, col: Color = PAPER) -> Label:
	var l: Label = label(text, display(), font_size, col, true)
	l.add_theme_color_override("font_outline_color", col)
	l.add_theme_color_override("font_shadow_color", INK)
	l.add_theme_constant_override("shadow_offset_x", 3)
	l.add_theme_constant_override("shadow_offset_y", 3)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


## Taps: press squashes the control a little; release inside fires `cb`.
static func tappable(c: Control, cb: Callable) -> void:
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	c.gui_input.connect(func(ev: InputEvent) -> void:
		var mb: InputEventMouseButton = ev as InputEventMouseButton
		if mb == null or mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if mb.pressed:
			c.pivot_offset = c.size * 0.5
			c.scale = Vector2(0.96, 0.96)
		else:
			c.create_tween().tween_property(c, "scale", Vector2.ONE, 0.12)
			if c.get_global_rect().grow(12.0).has_point(c.get_global_transform() * mb.position):
				cb.call()
		c.accept_event()
	)


## Hand-inked button: display-font label, optional small caption under it.
## Returns the InkBox; the main label is child 0 of its VBox ("label" meta).
static func button(text: String, fill_col: Color, height: float, font_size: int, cb: Callable, sub: String = "") -> InkBox:
	var b: InkBox = box(fill_col, Vector2(0, height))
	b.pad = Vector4(10, 0, 10, 4)
	b.shadow = Vector2(5, 6) if height >= 64.0 else Vector2(3, 4)
	var v: VBoxContainer = vbox(-8)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	b.add_child(v)
	var l: Label = label(text, display(), font_size, INK, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	b.set_meta("label", l)
	if not sub.is_empty():
		var s: Label = label(sub, bold(), 13, INK)
		s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(s)
		b.set_meta("sub", s)
	tappable(b, cb)
	return b


## Dark mossy backdrop shared by full-screen menus (same mood as the shop).
static func backdrop(parent: Control, dim_alpha: float) -> void:
	var bg: ColorRect = ColorRect.new()
	bg.color = Color(BG0, dim_alpha)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	parent.add_child(bg)
	var wall: TextureRect = TextureRect.new()
	wall.texture = tex("res://assets/textures/wall_fungal.jpg")
	wall.set_anchors_preset(Control.PRESET_FULL_RECT)
	wall.stretch_mode = TextureRect.STRETCH_TILE
	wall.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	wall.modulate = Color(1, 1, 1, 0.07 * dim_alpha)
	wall.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(wall)
	var light: TextureRect = TextureRect.new()
	var g: Gradient = Gradient.new()
	g.set_color(0, Color("#1f3a33", 0.9))
	g.set_color(1, Color("#1f3a33", 0.0))
	var gt: GradientTexture2D = GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	light.texture = gt
	light.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	light.anchor_left = 0.5
	light.anchor_right = 0.5
	light.anchor_top = 0.35
	light.anchor_bottom = 0.35
	light.offset_left = -400
	light.offset_right = 400
	light.offset_top = -400
	light.offset_bottom = 400
	light.modulate.a = dim_alpha
	light.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(light)


## Staggered entrance: fade + pop (or slide up). Containers re-lay children,
## so the animation goes through modulate/scale only — safe inside boxes.
static func anim_in(n: Control, delay: float, kind: String = "pop") -> void:
	n.modulate.a = 0.0
	var tree: SceneTree = n.get_tree()
	if tree == null:
		n.modulate.a = 1.0
		return
	await tree.process_frame
	if not is_instance_valid(n):
		return
	n.pivot_offset = n.size * 0.5
	var tw: Tween = n.create_tween().set_parallel()
	if kind == "pop":
		n.scale = Vector2(0.82, 0.82)
		tw.tween_property(n, "scale", Vector2.ONE, 0.34).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(n, "modulate:a", 1.0, 0.22).set_delay(delay)
