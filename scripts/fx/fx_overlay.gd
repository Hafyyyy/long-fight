class_name FXOverlay
extends Control

var ctx: Node = null
var camera: Camera3D = null
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _banner_seen: String = ""
var _banner_start_ms: int = 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_rng.randomize()


func _process(delta: float) -> void:
	_update_flyers(delta)
	queue_redraw()


func _project(pos: Vector3) -> Dictionary:
	if camera == null or camera.is_position_behind(pos):
		return {"visible": false, "pos": Vector2.ZERO}
	return {"visible": true, "pos": camera.unproject_position(pos)}


func _draw() -> void:
	if ctx == null or camera == null:
		return

	var sz: Vector2 = size
	var w: float = sz.x
	var h: float = sz.y
	var font: Font = InkTheme.bold() # damage numbers in the same hand-lettered family as the UI

	# 1. Player projectiles (ink drawings) and spore glints / pickup flyers
	_draw_bullets()
	_draw_spore_fx()

	# 1b. Subtle glowing pull thread when spores are actively magnetized / end-of-wave vacuumed
	if ctx.player != null:
		var p_hero: Dictionary = _project(Vector3(ctx.player.x, 0.45, ctx.player.z))
		if bool(p_hero["visible"]):
			var hv: Vector2 = p_hero["pos"] as Vector2
			var drawn_threads: int = 0
			for pk: CombatState.PickupEntity in ctx.pickups:
				if not pk.magnetized or drawn_threads >= 18:
					continue
				var pp: Dictionary = _project(Vector3(pk.x, 0.25, pk.z))
				if not bool(pp["visible"]):
					continue
				var tcol: Color = Color.html("#4ade80") if pk.type == "heal" else Color.html("#f6e29f")
				tcol.a = 0.32
				draw_line(pp["pos"] as Vector2, hv, tcol, 1.6, true)
				drawn_threads += 1

	# 2. Chain Lightning Bolts (clean, restrained glow)
	for bolt: CombatState.BoltFX in ctx.bolts:
		var p1: Dictionary = _project(Vector3(bolt.x1, 0.78, bolt.z1))
		var p2: Dictionary = _project(Vector3(bolt.x2, 0.78, bolt.z2))
		if not bool(p1["visible"]) or not bool(p2["visible"]):
			continue
		var a: float = clampf(bolt.life / maxf(0.01, bolt.max_life), 0.0, 1.0)
		var pts: PackedVector2Array = PackedVector2Array()
		var v1: Vector2 = p1["pos"] as Vector2
		var v2: Vector2 = p2["pos"] as Vector2
		pts.append(v1)
		const SEGS: int = 4
		for s: int in range(1, SEGS):
			var t: float = float(s) / float(SEGS)
			var mid: Vector2 = v1.lerp(v2, t) + Vector2(_rng.randf_range(-8.0, 8.0), _rng.randf_range(-8.0, 8.0))
			pts.append(mid)
		pts.append(v2)
		var glow_col: Color = bolt.color
		glow_col.a = a * 0.22
		draw_polyline(pts, glow_col, 5.5, true)
		var core_col: Color = bolt.color
		core_col.a = a * 0.85
		draw_polyline(pts, core_col, 2.2, true)

	# 3. Mini HP Bars above damaged enemies
	for e: CombatState.EnemyEntity in ctx.enemies:
		if e.hp <= 0.0:
			continue
		var show_bar: bool = not e.is_boss and (e.hp < e.max_hp or e.is_elite)
		if not show_bar:
			continue
		var y_off: float = (1.95 if e.id == "tank" else 1.4) * e.base_scale
		var p: Dictionary = _project(Vector3(e.x, y_off, e.z))
		if not bool(p["visible"]):
			continue
		var sp: Vector2 = p["pos"] as Vector2
		var bw: float = 46.0 if e.is_elite else 34.0
		var bh: float = 5.5 if e.is_elite else 4.0
		draw_rect(Rect2(sp.x - bw * 0.5, sp.y, bw, bh), Color(0.0, 0.0, 0.0, 0.78))
		var ratio: float = clampf(e.hp / maxf(1.0, e.max_hp), 0.0, 1.0)
		var fill_col: Color = Color.html("#facc15") if e.is_elite else Color.html("#ff4d6d")
		draw_rect(Rect2(sp.x - bw * 0.5, sp.y, bw * ratio, bh), fill_col)

	# 3b. Hit stars: an ink-outlined "pow" burst that pops big and shrinks away
	for im: Dictionary in ctx.impacts:
		var ip: Dictionary = _project(Vector3(float(im["x"]), float(im["y"]), float(im["z"])))
		if not bool(ip["visible"]):
			continue
		var prog: float = 1.0 - float(im["life"]) / maxf(0.001, float(im["max_life"]))
		var k: float = lerpf(0.55, 1.15, prog / 0.3) if prog < 0.3 else lerpf(1.15, 0.5, (prog - 0.3) / 0.7)
		_draw_star(ip["pos"] as Vector2, float(im["size"]) * k, float(im["rot"]) + prog * 0.6, im["col"] as Color, clampf(1.6 - prog * 1.6, 0.0, 1.0))

	# 4. Floating Damage Numbers (dimmed normal hits, crisp crits & callouts)
	for ft: CombatState.FloatTextFX in ctx.float_texts:
		var p: Dictionary = _project(Vector3(ft.x, ft.y, ft.z))
		if not bool(p["visible"]):
			continue
		var sp: Vector2 = p["pos"] as Vector2
		var a: float = clampf(ft.life / maxf(0.01, ft.max_life), 0.0, 1.0)
		var base_a: float = 0.95 if ft.is_important else 0.62
		var col: Color = ft.color
		col.a = a * base_a
		var out_col: Color = Color(0.0, 0.0, 0.0, a * base_a * 0.9)
		var pos_txt: Vector2 = Vector2(sp.x - 110.0, sp.y)
		draw_string_outline(font, pos_txt, ft.text, HORIZONTAL_ALIGNMENT_CENTER, 220.0, ft.size, 3 if ft.is_important else 2, out_col)
		draw_string(font, pos_txt, ft.text, HORIZONTAL_ALIGNMENT_CENTER, 220.0, ft.size, col)

	# 5. Wave / Event Banner — gold paper strip in the empty middle of the corridor
	#    (not over the enemy spawn line), pops in and fades out.
	var banner: String = String(ctx.banner_text)
	if ctx.banner_timer > 0.0 and not banner.is_empty():
		if banner != _banner_seen:
			_banner_seen = banner
			_banner_start_ms = Time.get_ticks_msec()
		var age: float = float(Time.get_ticks_msec() - _banner_start_ms) / 1000.0
		var a: float = minf(1.0, ctx.banner_timer * 3.0)
		var pop: float = 1.0 + 0.35 * maxf(0.0, 1.0 - age / 0.18)
		var dfont: Font = InkTheme.display()
		var fs: int = 38
		var tw: float = dfont.get_string_size(banner, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var bw: float = minf(w - 36.0, tw + 44.0)
		var bh: float = 50.0
		var center: Vector2 = Vector2(w * 0.5, h * 0.40)
		draw_set_transform(center, deg_to_rad(-2.0), Vector2(pop, pop))
		var r: Rect2 = Rect2(-bw * 0.5, -bh * 0.5, bw, bh)
		draw_rect(Rect2(r.position + Vector2(4, 5), r.size), Color(InkTheme.INK, a))
		draw_rect(r, Color(InkTheme.GOLD, a))
		draw_rect(r, Color(InkTheme.INK, a), false, 3.0)
		draw_string_outline(dfont, Vector2(r.position.x, 13.0), banner, HORIZONTAL_ALIGNMENT_CENTER, bw, fs, 2, Color(InkTheme.INK, a))
		draw_string(dfont, Vector2(r.position.x, 13.0), banner, HORIZONTAL_ALIGNMENT_CENTER, bw, fs, Color(InkTheme.INK, a))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 6. Combo Counter & Overdrive bar (under the pause button, top-right)
	if ctx.game_state == "playing" and (ctx.combo >= 3 or ctx.overdrive_meter > 0.0 or ctx.overdrive_timer > 0.0):
		var rx: float = w - 12.0
		var ry: float = 108.0 + (70.0 if ctx.room != null and ctx.room.is_boss else 0.0) # stay below the boss bar
		var dfont2: Font = InkTheme.display()
		if ctx.combo >= 3:
			var sc: float = 1.0 + ctx.combo_pop * 0.25
			var txt: String = "×%d" % ctx.combo
			var fsize: int = roundi(40.0 * sc)
			var c_col: Color = InkTheme.GOLD if ctx.overdrive_timer > 0.0 or ctx.combo >= 12 else InkTheme.GO
			draw_string_outline(dfont2, Vector2(rx - 160.0, ry), txt, HORIZONTAL_ALIGNMENT_RIGHT, 160.0, fsize, 9, InkTheme.INK)
			draw_string(dfont2, Vector2(rx - 160.0, ry), txt, HORIZONTAL_ALIGNMENT_RIGHT, 160.0, fsize, c_col)

		var bar_w: float = 100.0
		var bar_h: float = 12.0
		var bx: float = rx - bar_w
		var by: float = ry + 10.0
		var od_on: bool = ctx.overdrive_timer > 0.0
		var pct: float = clampf(ctx.overdrive_timer / 4.2, 0.0, 1.0) if od_on else clampf(ctx.overdrive_meter / 100.0, 0.0, 1.0)
		draw_rect(Rect2(bx + 2.0, by + 3.0, bar_w, bar_h), InkTheme.INK)
		draw_rect(Rect2(bx, by, bar_w, bar_h), InkTheme.PAPER2)
		draw_rect(Rect2(bx + 2.0, by + 2.0, (bar_w - 4.0) * pct, bar_h - 4.0), Color("#ff9e22") if od_on else InkTheme.SKY)
		draw_rect(Rect2(bx, by, bar_w, bar_h), InkTheme.INK, false, 2.5)
		var od_lbl: String = "ОВЕРДРАЙВ!" if od_on else "ОВЕРДРАЙВ"
		var bfont: Font = InkTheme.bold()
		draw_string_outline(bfont, Vector2(rx - 140.0, by + bar_h + 13.0), od_lbl, HORIZONTAL_ALIGNMENT_RIGHT, 140.0, 11, 5, InkTheme.INK)
		draw_string(bfont, Vector2(rx - 140.0, by + bar_h + 13.0), od_lbl, HORIZONTAL_ALIGNMENT_RIGHT, 140.0, 11, InkTheme.GOLD if od_on else InkTheme.PAPER)

	# 7. Subtle Overdrive warm border pulse
	if ctx.overdrive_timer > 0.0:
		var pulse: float = 0.16 + sin(float(Time.get_ticks_msec()) * 0.014) * 0.06
		draw_rect(Rect2(0.0, 0.0, w, h), Color(1.0, 0.52, 0.12, pulse), false, 10.0)

	# 8. Red Hit Vignette
	if ctx.damage_flash > 0.0:
		draw_rect(Rect2(0.0, 0.0, w, h), Color(0.86, 0.08, 0.16, ctx.damage_flash * 0.52))


## 8-point ink star: hard shadow, coloured fill, ink rim.
func _draw_star(c: Vector2, r: float, rot: float, col: Color, a: float) -> void:
	var pts: PackedVector2Array = PackedVector2Array()
	for i: int in range(16):
		var ang: float = rot + TAU * float(i) / 16.0
		var rr: float = r if i % 2 == 0 else r * 0.46
		pts.append(c + Vector2(cos(ang), sin(ang)) * rr)
	var sh: PackedVector2Array = PackedVector2Array()
	for p: Vector2 in pts:
		sh.append(p + Vector2(2.0, 3.0))
	draw_colored_polygon(sh, Color(InkTheme.INK, a))
	draw_colored_polygon(pts, Color(col, a))
	pts.append(pts[0])
	draw_polyline(pts, Color(InkTheme.INK, a), 2.5, true)


# =========================================================================
# PLAYER PROJECTILES — flat ink drawings (same language as heroes and UI):
# bright fill, thick ink rim, white glint, tapered comet tail in the weapon
# colour. Drawn here instead of as 3D meshes so they stay crisp at any size.
# =========================================================================
const BULLET_FILL: Dictionary = {
	"ricochet": Color("#5fd4ff"),
	"shotgun": Color("#ffab2e"),
	"frost": Color("#c4f1ff"),
	"saw": Color("#e3e8ee"),
	"spore_bomb": Color("#9be15d"),
}
const BULLET_TAIL: Dictionary = {
	"ricochet": Color("#2fa8e0"),
	"shotgun": Color("#ff7a1a"),
	"frost": Color("#5cc8f0"),
	"saw": Color("#9aa6b4"),
	"spore_bomb": Color("#6cbf2e"),
}


func _draw_bullets() -> void:
	var n: int = ctx.bullets.size()
	var dim: float = 1.0 if n <= 24 else clampf(1.0 - float(n - 24) * 0.02, 0.55, 1.0)
	var t: float = float(Time.get_ticks_msec()) / 1000.0
	for b: CombatState.BulletEntity in ctx.bullets:
		var head3: Vector3 = Vector3(b.x, 0.62, b.z)
		var ph: Dictionary = _project(head3)
		if not bool(ph["visible"]):
			continue
		var c: Vector2 = ph["pos"] as Vector2
		var px: Dictionary = _project(head3 + Vector3(1.0, 0.0, 0.0))
		var k: float = ((px["pos"] as Vector2) - c).length() * b.scale_mult # px per world unit
		var spd: float = Vector2(b.vx, b.vz).length()
		var dir: Vector2 = Vector2(0, -1)
		if spd > 0.01:
			var pt: Dictionary = _project(head3 + Vector3(b.vx, 0.0, b.vz) / spd * 0.5)
			var d: Vector2 = (pt["pos"] as Vector2) - c
			if d.length() > 0.01:
				dir = d.normalized()
		var wid: String = b.weapon_id
		if b.is_saw:
			wid = "saw"
		var fill: Color = BULLET_FILL.get(wid, b.color) as Color
		var tail_col: Color = BULLET_TAIL.get(wid, b.color.darkened(0.2)) as Color
		# bounce squash: flatten along the flight direction for a moment
		var sq: float = b.bounce_squash * 0.3

		match wid:
			"ricochet":
				var r: float = 0.21 * k
				_tail(c, dir, r * 0.95, r * 4.2, tail_col, dim)
				_blob(c, r, dir, sq, fill, dim)
			"shotgun":
				var r: float = 0.13 * k
				_tail(c, dir, r * 0.9, r * 4.6, tail_col, dim)
				_blob(c, r, dir, sq, fill, dim)
			"frost":
				_tail(c, dir, 0.08 * k, 0.75 * k, tail_col, dim * 0.8)
				_shard(c, dir, k, fill, dim)
			"saw":
				_saw(c, 0.42 * k, t * 14.0, fill, dim)
			"spore_bomb":
				var r: float = 0.25 * k
				_tail(c, dir, r * 0.7, r * 2.6, tail_col, dim * 0.8)
				_bomb(c, r, t, fill, dim)
			_:
				var r: float = 0.19 * k
				_tail(c, dir, r * 0.9, r * 3.6, tail_col, dim)
				_blob(c, r, dir, sq, fill, dim)


## Comet tail behind the head: narrows and fades out to nothing (no rim — keeps it light).
func _tail(c: Vector2, dir: Vector2, half_w: float, length: float, col: Color, a: float) -> void:
	if half_w < 0.6 or length < 2.0:
		return
	var perp: Vector2 = dir.orthogonal()
	var pts: PackedVector2Array = PackedVector2Array([
		c + perp * half_w,
		c - dir * length * 0.45 + perp * half_w * 0.55,
		c - dir * length,
		c - dir * length * 0.45 - perp * half_w * 0.55,
		c - perp * half_w,
	])
	var head: Color = Color(col, 0.6 * a)
	var mid: Color = Color(col, 0.3 * a)
	var tip: Color = Color(col, 0.0)
	draw_polygon(pts, PackedColorArray([head, mid, tip, mid, head]))


## Round ink ball: hard shadow, fill, rim, glint. `sq` squashes it along `dir`.
func _blob(c: Vector2, r: float, dir: Vector2, sq: float, fill: Color, a: float) -> void:
	if r < 1.0:
		return
	var pts: PackedVector2Array = PackedVector2Array()
	var perp: Vector2 = dir.orthogonal()
	for i: int in range(20):
		var ang: float = TAU * float(i) / 20.0
		pts.append(c + dir * cos(ang) * r * (1.0 - sq) + perp * sin(ang) * r * (1.0 + sq * 0.6))
	var sh: PackedVector2Array = PackedVector2Array()
	for p: Vector2 in pts:
		sh.append(p + Vector2(1.5, 2.5))
	draw_colored_polygon(sh, Color(InkTheme.INK, 0.8 * a))
	draw_colored_polygon(pts, Color(fill, a))
	pts.append(pts[0])
	draw_polyline(pts, Color(InkTheme.INK, a), maxf(1.8, r * 0.24), true)
	draw_circle(c + Vector2(-r * 0.34, -r * 0.36), r * 0.26, Color(1, 1, 1, 0.9 * a))


## Ice shard: long diamond pointing along the flight, light inner facet.
func _shard(c: Vector2, dir: Vector2, k: float, fill: Color, a: float) -> void:
	if k < 4.0:
		return
	var perp: Vector2 = dir.orthogonal()
	var tip: Vector2 = c + dir * 0.42 * k
	var back: Vector2 = c - dir * 0.26 * k
	var wing: float = 0.12 * k
	var pts: PackedVector2Array = PackedVector2Array([tip, c + perp * wing, back, c - perp * wing])
	var sh: PackedVector2Array = PackedVector2Array()
	for p: Vector2 in pts:
		sh.append(p + Vector2(1.5, 2.5))
	draw_colored_polygon(sh, Color(InkTheme.INK, 0.8 * a))
	draw_colored_polygon(pts, Color(fill, a))
	draw_colored_polygon(PackedVector2Array([tip, c + perp * wing * 0.15, c - perp * wing * 0.7]), Color(1, 1, 1, 0.85 * a))
	pts.append(pts[0])
	draw_polyline(pts, Color(InkTheme.INK, a), maxf(1.8, k * 0.05), true)


## Cartoon sawblade: toothed disc spinning, red hub.
func _saw(c: Vector2, r: float, rot: float, fill: Color, a: float) -> void:
	if r < 2.0:
		return
	var pts: PackedVector2Array = PackedVector2Array()
	var teeth: int = 10
	for i: int in range(teeth * 2):
		var ang: float = rot + TAU * float(i) / float(teeth * 2)
		pts.append(c + Vector2(cos(ang), sin(ang)) * (r if i % 2 == 0 else r * 0.78))
	var sh: PackedVector2Array = PackedVector2Array()
	for p: Vector2 in pts:
		sh.append(p + Vector2(2.0, 3.0))
	draw_colored_polygon(sh, Color(InkTheme.INK, 0.8 * a))
	draw_colored_polygon(pts, Color(fill, a))
	pts.append(pts[0])
	draw_polyline(pts, Color(InkTheme.INK, a), maxf(2.0, r * 0.1), true)
	draw_arc(c, r * 0.55, rot, rot + PI * 0.7, 10, Color(1, 1, 1, 0.8 * a), maxf(1.5, r * 0.08), true)
	draw_circle(c, r * 0.26, Color(InkTheme.INK, a))
	draw_circle(c, r * 0.18, Color(InkTheme.BLOOD, a))


## Spore bomb: lumpy green pod with darker spots and a flickering fuse spark.
func _bomb(c: Vector2, r: float, t: float, fill: Color, a: float) -> void:
	draw_circle(c + Vector2(1.5, 2.5), r, Color(InkTheme.INK, 0.8 * a))
	draw_circle(c, r, Color(fill, a))
	var spot: Color = Color(fill.darkened(0.3), a)
	draw_circle(c + Vector2(r * 0.35, r * 0.25), r * 0.2, spot)
	draw_circle(c + Vector2(-r * 0.3, r * 0.4), r * 0.14, spot)
	draw_circle(c + Vector2(r * 0.05, -r * 0.05), r * 0.1, spot)
	draw_arc(c, r, 0.0, TAU, 20, Color(InkTheme.INK, a), maxf(1.8, r * 0.2), true)
	draw_circle(c + Vector2(-r * 0.34, -r * 0.36), r * 0.22, Color(1, 1, 1, 0.85 * a))
	var fuse: Vector2 = c + Vector2(r * 0.55, -r * 0.95)
	draw_line(c + Vector2(r * 0.3, -r * 0.8), fuse, Color(InkTheme.INK, a), maxf(1.5, r * 0.14), true)
	var flick: float = 0.75 + 0.35 * sin(t * 40.0)
	_spark(fuse, r * 0.42 * flick, t * 6.0, InkTheme.GOLD, a)


## Small 4-point sparkle (fuse spark, spore glints).
func _spark(c: Vector2, r: float, rot: float, col: Color, a: float) -> void:
	if r < 1.0:
		return
	var pts: PackedVector2Array = PackedVector2Array()
	for i: int in range(8):
		var ang: float = rot + TAU * float(i) / 8.0
		pts.append(c + Vector2(cos(ang), sin(ang)) * (r if i % 2 == 0 else r * 0.3))
	draw_colored_polygon(pts, Color(col, a))
	pts.append(pts[0])
	draw_polyline(pts, Color(InkTheme.INK, a), 1.5, true)


# =========================================================================
# SPORES — glints on the floor and the "fly into the counter" on pickup
# =========================================================================
var _flyers: Array[Dictionary] = [] # {from: Vector2, age: float, dur: float, r: float, ctrl: Vector2}


## Called by main when a spore is collected: a little gold spore leaves the
## pickup spot and arcs into the spore badge in the top-left corner.
func add_spore_flyer(world_pos: Vector3, tier: int) -> void:
	var p: Dictionary = _project(world_pos)
	if not bool(p["visible"]):
		return
	if _flyers.size() >= 24:
		_flyers.remove_at(0)
	var from: Vector2 = p["pos"] as Vector2
	_flyers.append({
		"from": from,
		"ctrl": from + Vector2(_rng.randf_range(-90.0, 90.0), -_rng.randf_range(60.0, 160.0)),
		"age": 0.0,
		"dur": _rng.randf_range(0.38, 0.5),
		"r": 7.0 + 2.5 * float(tier),
	})


func _spore_target() -> Vector2:
	var hud: Node = ctx.get("hud")
	if hud != null:
		var box: Control = hud.get("_spores_box") as Control
		if box != null and box.is_visible_in_tree():
			return box.get_global_rect().get_center()
	return Vector2(54, 54)


func _update_flyers(dt: float) -> void:
	for i: int in range(_flyers.size() - 1, -1, -1):
		var f: Dictionary = _flyers[i]
		f["age"] = float(f["age"]) + dt
		if float(f["age"]) >= float(f["dur"]):
			_flyers.remove_at(i)


func _draw_spore_fx() -> void:
	var t: float = float(Time.get_ticks_msec()) / 1000.0
	# glints: every spore flashes a tiny sparkle now and then, out of sync
	for pk: CombatState.PickupEntity in ctx.pickups:
		if pk.type != "spore":
			continue
		var cyc: float = fmod(t * 0.55 + pk.bob_phase / TAU, 1.0)
		if cyc > 0.16:
			continue
		var p: Dictionary = _project(Vector3(pk.x, 0.45 + 0.1 * float(pk.tier), pk.z))
		if not bool(p["visible"]):
			continue
		var s: float = sin(cyc / 0.16 * PI)
		var off: Vector2 = Vector2(6.0 + 3.0 * float(pk.tier), -4.0 - 3.0 * float(pk.tier))
		_spark((p["pos"] as Vector2) + off, (5.0 + 2.0 * float(pk.tier)) * s, t * 2.0, Color.WHITE, 1.0)

	if _flyers.is_empty():
		return
	var target: Vector2 = _spore_target()
	for f: Dictionary in _flyers:
		var k: float = clampf(float(f["age"]) / float(f["dur"]), 0.0, 1.0)
		var e: float = k * k * (3.0 - 2.0 * k) # smoothstep: quick start, soft landing
		var a: Vector2 = f["from"] as Vector2
		var b: Vector2 = f["ctrl"] as Vector2
		var pos: Vector2 = a.lerp(b, e).lerp(b.lerp(target, e), e)
		var pop: float = 1.0 + 0.5 * maxf(0.0, 1.0 - k / 0.18) # pops on pickup
		var r: float = float(f["r"]) * pop * lerpf(1.0, 0.6, k)
		_blob(pos, r, Vector2(0, -1), 0.0, InkTheme.GOLD, 1.0)
