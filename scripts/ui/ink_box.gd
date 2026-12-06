class_name InkBox
extends PanelContainer
## Hand-inked container: paper fill, wobbly ink outline, hard offset shadow,
## optional dashed outline and tier frames (II–IV). Children are laid out like
## a MarginContainer (use `pad`). The text inside stays crisp — only the frame wobbles.

@export var fill: Color = Color.html("#f8f1dd"):
	set(v):
		fill = v
		queue_redraw()
@export var ink: Color = Color.html("#15110e"):
	set(v):
		ink = v
		queue_redraw()
@export var border_w: float = 3.0:
	set(v):
		border_w = v
		queue_redraw()
@export var shadow: Vector2 = Vector2(4, 5):
	set(v):
		shadow = v
		queue_redraw()
@export var shadow_col: Color = Color.html("#15110e"):
	set(v):
		shadow_col = v
		queue_redraw()
@export var dashed: bool = false:
	set(v):
		dashed = v
		queue_redraw()
@export var circle: bool = false:
	set(v):
		circle = v
		queue_redraw()
@export var wobble: float = 1.1:
	set(v):
		wobble = v
		queue_redraw()
## 1 = plain, 2 = inner ink line, 3 = inner line + rivets, 4 = gold inner band + rivets
@export var tier: int = 1:
	set(v):
		tier = v
		queue_redraw()
@export var pad: Vector4 = Vector4(10, 8, 10, 8): # left, top, right, bottom
	set(v):
		pad = v
		_apply_pad()

## Extra invisible tap area around the box (px), for small buttons.
@export var hit_grow: float = 0.0

const GOLD: Color = Color("#ffcf3a")


func _init() -> void:
	_apply_pad()


func _has_point(point: Vector2) -> bool:
	return Rect2(Vector2.ZERO, size).grow(hit_grow).has_point(point)


func _apply_pad() -> void:
	var sb: StyleBoxEmpty = StyleBoxEmpty.new()
	sb.content_margin_left = pad.x
	sb.content_margin_top = pad.y
	sb.content_margin_right = pad.z
	sb.content_margin_bottom = pad.w
	add_theme_stylebox_override("panel", sb)


func _draw() -> void:
	var r: Rect2 = Rect2(Vector2.ZERO, size)
	if r.size.x < 2.0 or r.size.y < 2.0:
		return
	if circle:
		_draw_circle_box(r)
		return
	# seed from the size: the wobble stays the same across rebuilds (no shimmering)
	var poly: PackedVector2Array = _rough_rect(r.grow(-border_w * 0.5), int(size.x) * 7919 + int(size.y))
	if shadow != Vector2.ZERO and shadow_col.a > 0.0 and not dashed:
		var sp: PackedVector2Array = PackedVector2Array()
		for p: Vector2 in poly:
			sp.append(p + shadow)
		draw_colored_polygon(sp, shadow_col)
	if fill.a > 0.0:
		draw_colored_polygon(poly, fill)
	if dashed:
		_draw_dashed_rect(r.grow(-border_w * 0.5))
	else:
		var closed: PackedVector2Array = poly.duplicate()
		closed.append(poly[0])
		draw_polyline(closed, ink, border_w, true)
	_draw_tier(r)


func _draw_circle_box(r: Rect2) -> void:
	var c: Vector2 = r.size * 0.5
	var rad: float = minf(r.size.x, r.size.y) * 0.5 - border_w * 0.5
	if shadow != Vector2.ZERO and not dashed:
		draw_circle(c + shadow, rad, shadow_col)
	if fill.a > 0.0:
		draw_circle(c, rad, fill)
	if dashed:
		var n: int = 16
		for i: int in range(n):
			var a0: float = TAU * float(i) / float(n)
			draw_arc(c, rad, a0, a0 + TAU / float(n) * 0.55, 6, ink, border_w, true)
	else:
		draw_arc(c, rad, 0.0, TAU, 48, ink, border_w, true)


func _draw_tier(r: Rect2) -> void:
	if tier <= 1:
		return
	var inner: Rect2 = r.grow(-(border_w + 5.0))
	if tier == 4:
		draw_rect(inner.grow(-1.0), GOLD, false, 4.0)
		draw_rect(inner.grow(-4.0), ink, false, 2.0)
	else:
		draw_rect(inner, ink, false, 2.0)
	if tier >= 3:
		var rr: float = 3.2
		var inset: float = border_w + 9.0
		for p: Vector2 in [Vector2(inset, inset), Vector2(r.size.x - inset, inset), Vector2(inset, r.size.y - inset), Vector2(r.size.x - inset, r.size.y - inset)]:
			draw_circle(p, rr + 1.4, ink)
			draw_circle(p, rr - 0.6, GOLD if tier == 4 else fill)


func _rough_rect(r: Rect2, seed_val: int) -> PackedVector2Array:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_val
	var pts: PackedVector2Array = PackedVector2Array()
	var corners: Array[Vector2] = [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	for e: int in range(4):
		var a: Vector2 = corners[e]
		var b: Vector2 = corners[(e + 1) % 4]
		var length: float = a.distance_to(b)
		var steps: int = maxi(2, int(length / 9.0))
		var nrm: Vector2 = (b - a).normalized().orthogonal()
		for s: int in range(steps):
			var t: float = float(s) / float(steps)
			var j: float = 0.0 if s == 0 else rng.randf_range(-wobble, wobble)
			pts.append(a.lerp(b, t) + nrm * j)
	return pts


func _draw_dashed_rect(r: Rect2) -> void:
	var corners: Array[Vector2] = [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	for e: int in range(4):
		draw_dashed_line(corners[e], corners[(e + 1) % 4], ink, border_w, 8.0, true, true)
