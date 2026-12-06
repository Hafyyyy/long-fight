class_name GateSystem
extends RefCounted

var ctx: Node = null
var rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _init(main_ctx: Node) -> void:
	ctx = main_ctx
	rng.randomize()


func spawn_gate_pair() -> void:
	var pool: Array[GateUpgradeDef] = GameData.gate_upgrades.duplicate()
	pool.shuffle()
	var left_opt: GateUpgradeDef = pool[0]
	var right_opt: GateUpgradeDef = pool[1]
	var neg_side: int = (0 if rng.randf() < 0.5 else 1) if rng.randf() < 0.45 else -1

	var wx: float = ctx.arena.wall_x
	var panel_w: float = wx - 0.16
	var panel_h: float = 2.25

	var group: Node3D = Node3D.new()
	group.position = Vector3(0.0, 0.0, CorridorArena.SPAWN_Z)

	var left: CombatState.GateSide = _make_panel(group, left_opt, -wx * 0.5, panel_w, panel_h, neg_side == 0)
	var right: CombatState.GateSide = _make_panel(group, right_opt, wx * 0.5, panel_w, panel_h, neg_side == 1)

	var div_mesh: BoxMesh = BoxMesh.new()
	div_mesh.size = Vector3(0.16, panel_h + 0.25, 0.16)
	var div_mat: StandardMaterial3D = StandardMaterial3D.new()
	div_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	div_mat.albedo_color = Color.html("#050505")
	div_mat.disable_fog = true
	var divider: MeshInstance3D = MeshInstance3D.new()
	divider.mesh = div_mesh
	divider.material_override = div_mat
	divider.position = Vector3(0.0, (panel_h + 0.25) * 0.5, 0.0)
	group.add_child(divider)

	ctx.dynamic_root.add_child(group)

	var pair: CombatState.GatePair = CombatState.GatePair.new()
	pair.group = group
	pair.left = left
	pair.right = right
	pair.z = CorridorArena.SPAWN_Z
	pair.speed = 2.55
	pair.triggered = false
	ctx.upgrade_gates.append(pair)


func _make_panel(
	group: Node3D,
	opt: GateUpgradeDef,
	cx: float,
	panel_w: float,
	panel_h: float,
	start_negative: bool
) -> CombatState.GateSide:
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(panel_w, panel_h)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.disable_fog = true

	var mesh: MeshInstance3D = MeshInstance3D.new()
	mesh.mesh = quad
	mesh.material_override = mat
	mesh.position = Vector3(cx, panel_h * 0.5 + 0.08, 0.0)
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	group.add_child(mesh)

	var strip_plane: PlaneMesh = PlaneMesh.new()
	strip_plane.size = Vector2(panel_w, 0.42)
	var floor_mat: StandardMaterial3D = StandardMaterial3D.new()
	floor_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	floor_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	floor_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	floor_mat.disable_fog = true
	var floor_strip: MeshInstance3D = MeshInstance3D.new()
	floor_strip.mesh = strip_plane
	floor_strip.material_override = floor_mat
	floor_strip.position = Vector3(cx, 0.05, 0.0)
	floor_strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	group.add_child(floor_strip)

	var main_lbl: Label3D = Label3D.new()
	main_lbl.pixel_size = 0.0085
	main_lbl.font_size = 56
	main_lbl.outline_size = 14
	main_lbl.outline_modulate = Color.html("#050507")
	main_lbl.shaded = false
	main_lbl.double_sided = true
	main_lbl.position = Vector3(0.0, 0.20, 0.04)
	mesh.add_child(main_lbl)

	var sub_lbl: Label3D = Label3D.new()
	sub_lbl.pixel_size = 0.0085
	sub_lbl.font_size = 24
	sub_lbl.outline_size = 8
	sub_lbl.outline_modulate = Color.html("#050507")
	sub_lbl.shaded = false
	sub_lbl.double_sided = true
	sub_lbl.position = Vector3(0.0, -0.45, 0.04)
	mesh.add_child(sub_lbl)

	var side: CombatState.GateSide = CombatState.GateSide.new()
	side.mesh = mesh
	side.mat = mat
	side.floor_strip = floor_strip
	side.floor_mat = floor_mat
	side.label_3d = main_lbl
	side.sub_label_3d = sub_lbl
	side.opt = opt
	side.value = opt.neg_start if start_negative else opt.start_val
	side.pop = 0.0
	_refresh_side_visual(side)
	return side


func _refresh_side_visual(side: CombatState.GateSide) -> void:
	var is_neg: bool = side.value < 0
	var active_col: Color = Color.html("#e11d48") if is_neg else side.opt.color
	side.mat.albedo_color = Color(active_col.r, active_col.g, active_col.b, 0.72)
	side.floor_mat.albedo_color = Color(active_col.r, active_col.g, active_col.b, 0.72)

	var sign_str: String = "+" if side.value > 0 else ""
	side.label_3d.text = "%s%d%s\n%s" % [sign_str, side.value, side.opt.unit, side.opt.title]
	side.label_3d.modulate = Color.html("#ffe4e6") if is_neg else Color.WHITE

	if side.value >= side.opt.max_val:
		side.sub_label_3d.text = "★ МАКСИМУМ! ★"
		side.sub_label_3d.modulate = Color.html("#fef08a")
	elif is_neg:
		side.sub_label_3d.text = "СТРЕЛЯЙ, ЧТОБЫ ПЕРЕВЕРНУТЬ!"
		side.sub_label_3d.modulate = Color.html("#ffe4e6")
	else:
		side.sub_label_3d.text = side.opt.sub
		side.sub_label_3d.modulate = Color.html("#f8fafc")


func handle_bullet_pass(b: CombatState.BulletEntity) -> void:
	for gate: CombatState.GatePair in ctx.upgrade_gates:
		if gate.triggered or b.hit_ids.has(gate):
			continue
		if absf(b.z - gate.z) < 0.55:
			b.hit_ids[gate] = true
			var side: CombatState.GateSide = gate.left if b.x < 0.0 else gate.right
			if side.value < side.opt.max_val:
				side.value = mini(side.opt.max_val, side.value + side.opt.step)
				side.pop = 1.0
				_refresh_side_visual(side)
				AudioManager.play_gate_charge(side.value >= 0)
				var col: Color = Color.html("#e11d48") if side.value < 0 else side.opt.color
				ctx.spawn_particles_3d(b.x, 1.1, gate.z, 4, col, 4.5, false)


func update_gates(dt: float) -> void:
	var player: CombatState.PlayerState = ctx.player
	var room: CombatState.RoomState = ctx.room
	var wx: float = ctx.arena.wall_x

	if not room.is_boss and not room.clearing and room.elapsed < room.duration - 2.0:
		ctx.gate_spawn_timer -= dt
		if ctx.gate_spawn_timer <= 0.0 and ctx.upgrade_gates.is_empty():
			spawn_gate_pair()
			ctx.gate_spawn_timer = 11.5

	for i: int in range(ctx.upgrade_gates.size() - 1, -1, -1):
		var gate: CombatState.GatePair = ctx.upgrade_gates[i]
		gate.z += gate.speed * dt
		if is_instance_valid(gate.group):
			gate.group.position.z = gate.z

		if gate.left.pop > 0.0:
			gate.left.pop = maxf(0.0, gate.left.pop - dt * 5.5)
		if gate.right.pop > 0.0:
			gate.right.pop = maxf(0.0, gate.right.pop - dt * 5.5)

		var on_left: bool = player.x < 0.0
		gate.left.mat.albedo_color.a = 0.80 if on_left else 0.45
		gate.right.mat.albedo_color.a = 0.80 if not on_left else 0.45
		gate.left.mesh.scale = Vector3.ONE * ((1.03 if on_left else 0.98) + gate.left.pop * 0.08)
		gate.right.mesh.scale = Vector3.ONE * ((1.03 if not on_left else 0.98) + gate.right.pop * 0.08)

		if not gate.triggered and gate.z >= player.z - 0.35:
			gate.triggered = true
			var chosen: CombatState.GateSide = gate.left if on_left else gate.right
			var val: int = chosen.value
			_apply_gate_upgrade(chosen.opt.id, val)
			ctx.fov_kick = maxf(ctx.fov_kick, 4.5)
			AudioManager.play_level_up()
			ctx.add_shake(0.18, 0.14)
			var is_neg: bool = val < 0
			var sign_str: String = "+" if val > 0 else ""
			var col: Color = Color.html("#ff4d6d") if is_neg else chosen.opt.color
			ctx.spawn_particles_3d(-wx * 0.5 if on_left else wx * 0.5, 1.2, player.z, 22, col, 7.5, false)
			ctx.spawn_float_text(player.x, 2.35, player.z, "%s%d%s %s!" % [sign_str, val, chosen.opt.unit, chosen.opt.title], col, 24, 2.1, 1.05)
			ctx.emit_hud()
			if is_instance_valid(gate.group):
				gate.group.queue_free()
			ctx.upgrade_gates.remove_at(i)
			continue

		if gate.z > 12.0:
			if is_instance_valid(gate.group):
				gate.group.queue_free()
			ctx.upgrade_gates.remove_at(i)


func _apply_gate_upgrade(id: String, v: int) -> void:
	var p: CombatState.PlayerState = ctx.player
	match id:
		"dmg":
			p.dmg_mult = maxf(0.5, p.dmg_mult + float(v) / 100.0)
		"spd":
			p.atk_spd_mult = maxf(0.6, p.atk_spd_mult + float(v) / 100.0)
		"heal":
			if v >= 0:
				p.hp = minf(p.max_hp, p.hp + float(v))
			else:
				p.hp = maxf(10.0, p.hp + float(v))
		"maxhp":
			p.max_hp = maxf(50.0, p.max_hp + float(v))
			if v > 0:
				p.hp = minf(p.max_hp, p.hp + float(v))
			else:
				p.hp = minf(p.hp, p.max_hp)
		"crit":
			p.crit_chance = clampf(p.crit_chance + float(v) / 100.0, 0.05, 0.85)
		"gold":
			var gain: int = maxi(0, v)
			p.gold += gain
			ctx.stats.gold_earned += gain
		"kb":
			p.knockback_mult = maxf(0.5, p.knockback_mult + float(v) / 100.0)
		"od":
			ctx.add_overdrive(float(maxi(0, v)))
