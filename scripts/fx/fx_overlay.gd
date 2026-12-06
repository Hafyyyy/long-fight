class_name FXOverlay
extends Control

var ctx: Node = null
var camera: Camera3D = null
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_rng.randomize()


func _process(_delta: float) -> void:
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
	var font: Font = ThemeDB.fallback_font

	# 1. Softened Player Projectile Trails (Priority 3 — dynamically dimmed when >24 bullets)
	var b_count: int = ctx.bullets.size()
	var trail_dim: float = 1.0 if b_count <= 24 else clampf(1.0 - float(b_count - 24) * 0.025, 0.32, 1.0)
	var trail_len: float = 0.030 * (0.65 if b_count > 24 else 1.0)
	for b: CombatState.BulletEntity in ctx.bullets:
		var p_head: Dictionary = _project(Vector3(b.x, 0.62, b.z))
		var p_tail: Dictionary = _project(Vector3(b.x - b.vx * trail_len, 0.62, b.z - b.vz * trail_len))
		if not bool(p_head["visible"]) or not bool(p_tail["visible"]):
			continue
		var col: Color = b.color
		col.a = 0.34 * trail_dim
		draw_line(p_head["pos"] as Vector2, p_tail["pos"] as Vector2, col, (4.5 if b.is_saw else 2.6) * trail_dim, true)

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

	# 5. Wave / Event Banner
	if ctx.banner_timer > 0.0 and not String(ctx.banner_text).is_empty():
		var a: float = minf(1.0, ctx.banner_timer * 1.5)
		var bw: float = minf(w - 36.0, 380.0)
		var bh: float = 36.0
		var bx: float = (w - bw) * 0.5
		var by: float = 108.0
		draw_rect(Rect2(bx, by, bw, bh), Color(0.055, 0.031, 0.047, 0.82 * a))
		draw_rect(Rect2(bx, by, bw, bh), Color(1.0, 0.65, 0.35, 0.62 * a), false, 1.6)
		draw_string(font, Vector2(bx, by + 23.0), ctx.banner_text, HORIZONTAL_ALIGNMENT_CENTER, bw, 13, Color(1.0, 1.0, 1.0, a))

	# 6. Clean Combo Counter & OVERDRIVE Bar
	if ctx.game_state == "playing" and (ctx.combo >= 3 or ctx.overdrive_meter > 0.0 or ctx.overdrive_timer > 0.0):
		var rx: float = w - 14.0
		var ry: float = 84.0
		if ctx.combo >= 3:
			var sc: float = 1.0 + ctx.combo_pop * 0.22
			var txt: String = "x%d" % ctx.combo
			var fsize: int = roundi(17.0 * sc)
			var c_col: Color = Color.html("#ffd166") if ctx.overdrive_timer > 0.0 else (Color.html("#ff7b36") if ctx.combo >= 12 else Color.html("#a6ff4d"))
			draw_string_outline(font, Vector2(rx - 140.0, ry), txt, HORIZONTAL_ALIGNMENT_RIGHT, 140.0, fsize, 3, Color.html("#050507"))
			draw_string(font, Vector2(rx - 140.0, ry), txt, HORIZONTAL_ALIGNMENT_RIGHT, 140.0, fsize, c_col)

		var bar_w: float = 96.0
		var bar_h: float = 8.0
		var bx: float = rx - bar_w
		var by: float = ry + 8.0
		var pct: float = clampf(ctx.overdrive_timer / 4.2, 0.0, 1.0) if ctx.overdrive_timer > 0.0 else clampf(ctx.overdrive_meter / 100.0, 0.0, 1.0)
		draw_rect(Rect2(bx - 1.5, by - 1.5, bar_w + 3.0, bar_h + 3.0), Color(0.02, 0.02, 0.04, 0.82))
		draw_rect(Rect2(bx, by, bar_w * pct, bar_h), Color.html("#ff9e22") if ctx.overdrive_timer > 0.0 else Color.html("#38bdf8"))
		var od_lbl: String = "🔥 OVERDRIVE!" if ctx.overdrive_timer > 0.0 else "OVERDRIVE"
		draw_string_outline(font, Vector2(rx - 130.0, by + bar_h + 11.0), od_lbl, HORIZONTAL_ALIGNMENT_RIGHT, 130.0, 9, 2, Color.html("#050507"))
		draw_string(font, Vector2(rx - 130.0, by + bar_h + 11.0), od_lbl, HORIZONTAL_ALIGNMENT_RIGHT, 130.0, 9, Color.html("#fef08a") if ctx.overdrive_timer > 0.0 else Color.html("#cbd5e1"))

	# 7. Subtle Overdrive warm border pulse
	if ctx.overdrive_timer > 0.0:
		var pulse: float = 0.16 + sin(float(Time.get_ticks_msec()) * 0.014) * 0.06
		draw_rect(Rect2(0.0, 0.0, w, h), Color(1.0, 0.52, 0.12, pulse), false, 10.0)

	# 8. Red Hit Vignette
	if ctx.damage_flash > 0.0:
		draw_rect(Rect2(0.0, 0.0, w, h), Color(0.86, 0.08, 0.16, ctx.damage_flash * 0.52))
