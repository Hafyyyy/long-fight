class_name HpOrb
extends Control
## Round HP gauge: liquid fills the circle from the bottom (clipped to the circle,
## not to a square), ink rim, hard shadow, number in the middle. The level eases
## toward the target, and the orb jolts and flashes when HP drops.

var ratio: float = 1.0          # target fill 0..1
var hp_text: String = "100"
var _shown: float = 1.0         # eased fill
var _flash: float = 0.0
var _label: Label = null


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(66, 66)
	_label = InkTheme.hud_label("100", InkTheme.display(), 34)
	_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.offset_top = -2
	add_child(_label)


func set_hp(hp: float, max_hp: float) -> void:
	var r: float = clampf(hp / maxf(1.0, max_hp), 0.0, 1.0)
	if r < ratio - 0.001:
		_flash = 1.0
		pivot_offset = size * 0.5
		scale = Vector2(1.14, 1.14)
		create_tween().tween_property(self, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	ratio = r
	hp_text = str(ceili(hp))
	_label.text = hp_text


func _process(delta: float) -> void:
	var moved: bool = absf(_shown - ratio) > 0.001 or _flash > 0.0
	_shown = lerpf(_shown, ratio, 1.0 - exp(-delta * 9.0))
	_flash = maxf(0.0, _flash - delta * 3.0)
	if moved:
		queue_redraw()


func _draw() -> void:
	var c: Vector2 = size * 0.5
	var r: float = minf(size.x, size.y) * 0.5 - 2.0
	draw_circle(c + Vector2(3, 4), r, InkTheme.INK)
	draw_circle(c, r, Color("#3a1418"))
	# liquid: circle points clamped to the fill line → a circle segment
	var top: float = c.y + r - 2.0 * r * _shown
	var pts: PackedVector2Array = PackedVector2Array()
	for i: int in range(48):
		var a: float = TAU * float(i) / 48.0
		var p: Vector2 = c + Vector2(cos(a), sin(a)) * (r - 1.0)
		p.y = maxf(p.y, top)
		pts.append(p)
	if _shown > 0.01:
		draw_colored_polygon(pts, InkTheme.BLOOD.lerp(Color.WHITE, _flash * 0.55))
		# small highlight on the liquid surface
		if _shown < 0.97:
			var half: float = sqrt(maxf(0.0, r * r - pow(top - c.y, 2.0)))
			draw_line(Vector2(c.x - half + 4.0, top + 1.5), Vector2(c.x + half - 4.0, top + 1.5), Color(1, 1, 1, 0.35), 2.0, true)
	draw_arc(c, r, 0.0, TAU, 56, InkTheme.INK, 3.5, true)
