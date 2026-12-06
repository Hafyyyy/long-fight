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
