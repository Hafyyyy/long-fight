class_name StandeeFactory
extends RefCounted

var _tex_cache: Dictionary = {} # String -> Texture2D
var _soft_glow_tex: ImageTexture = null
var _shadow_disc_tex: ImageTexture = null
var _ring_tex: ImageTexture = null

# Shared primitive meshes for low draw-call overhead on Android
var orb_mesh: SphereMesh = null
var ring_mesh: TorusMesh = null
var pellet_mesh: CylinderMesh = null
var frost_mesh: PrismMesh = null
var saw_disk_mesh: CylinderMesh = null
var saw_tooth_mesh: BoxMesh = null
var enemy_bullet_mesh: SphereMesh = null
var enemy_outline_mesh: SphereMesh = null
var spark_mesh: BoxMesh = null
var chunk_mesh: SphereMesh = null
var decal_mesh: PlaneMesh = null
var glow_plane_mesh: PlaneMesh = null
var ring_plane_mesh: PlaneMesh = null
var wall_flash_quad: QuadMesh = null

const SPORE_SMALL_PATHS: Array[String] = [
	"res://assets/sprites/spore_s1.png",
	"res://assets/sprites/spore_s2.png",
	"res://assets/sprites/spore_s3.png",
	"res://assets/sprites/spore_s4.png",
]
const SPORE_MED_PATH: String = "res://assets/sprites/spore_med.png"
const SPORE_BIG_PATH: String = "res://assets/sprites/spore_big.png"
const HEAL_SPRITE_PATH: String = "res://assets/sprites/pickup_heal.png"


func _init() -> void:
	_soft_glow_tex = _create_radial_tex(64, 0.0, 1.0, false)
	_shadow_disc_tex = _create_radial_tex(48, 0.65, 1.0, false)
	_ring_tex = _create_ring_tex(64, 0.72, 0.96)

	orb_mesh = SphereMesh.new()
	orb_mesh.radius = 0.19
	orb_mesh.height = 0.38
	orb_mesh.radial_segments = 10
	orb_mesh.rings = 7

	ring_mesh = TorusMesh.new()
	ring_mesh.inner_radius = 0.23
	ring_mesh.outer_radius = 0.31
	ring_mesh.rings = 12
	ring_mesh.ring_segments = 6

	pellet_mesh = CylinderMesh.new()
	pellet_mesh.top_radius = 0.01
	pellet_mesh.bottom_radius = 0.095
	pellet_mesh.height = 0.42
	pellet_mesh.radial_segments = 6

	frost_mesh = PrismMesh.new()
	frost_mesh.size = Vector3(0.28, 0.58, 0.24)

	saw_disk_mesh = CylinderMesh.new()
	saw_disk_mesh.top_radius = 0.42
	saw_disk_mesh.bottom_radius = 0.42
	saw_disk_mesh.height = 0.09
	saw_disk_mesh.radial_segments = 12

	saw_tooth_mesh = BoxMesh.new()
	saw_tooth_mesh.size = Vector3(0.96, 0.07, 0.15)

	# Priority 1 enemy threat projectile: crisp white core + crimson shell + dark outline
	enemy_bullet_mesh = SphereMesh.new()
	enemy_bullet_mesh.radius = 0.25
	enemy_bullet_mesh.height = 0.50
	enemy_bullet_mesh.radial_segments = 12
	enemy_bullet_mesh.rings = 8

	enemy_outline_mesh = SphereMesh.new()
	enemy_outline_mesh.radius = 0.34
	enemy_outline_mesh.height = 0.68
	enemy_outline_mesh.radial_segments = 12
	enemy_outline_mesh.rings = 8

	spark_mesh = BoxMesh.new()
	spark_mesh.size = Vector3(0.11, 0.11, 0.11)

	chunk_mesh = SphereMesh.new()
	chunk_mesh.radius = 0.13
	chunk_mesh.height = 0.26
	chunk_mesh.radial_segments = 5
	chunk_mesh.rings = 4

	decal_mesh = PlaneMesh.new()
	decal_mesh.size = Vector2(2.0, 2.0)

	glow_plane_mesh = PlaneMesh.new()
	glow_plane_mesh.size = Vector2(1.0, 1.0)

	ring_plane_mesh = PlaneMesh.new()
	ring_plane_mesh.size = Vector2(2.0, 2.0)

	wall_flash_quad = QuadMesh.new()
	wall_flash_quad.size = Vector2(0.85, 1.15)

	var paths: PackedStringArray = PackedStringArray([
		"res://assets/sprites/hero_ricochet.png",
		"res://assets/sprites/hero_bruiser.png",
		"res://assets/sprites/hero_nimble.png",
		"res://assets/sprites/hero_prospector.png",
		"res://assets/sprites/barrel.png",
		"res://assets/sprites/enemy_swarm.png",
		"res://assets/sprites/enemy_tank.png",
		"res://assets/sprites/enemy_charger.png",
		"res://assets/sprites/enemy_shooter.png",
		"res://assets/sprites/enemy_boss.png",
		SPORE_SMALL_PATHS[0],
		SPORE_SMALL_PATHS[1],
		SPORE_SMALL_PATHS[2],
		SPORE_SMALL_PATHS[3],
		SPORE_MED_PATH,
		SPORE_BIG_PATH,
		HEAL_SPRITE_PATH,
	])
	for p: String in paths:
		get_sprite_tex(p)


func get_sprite_tex(path: String) -> Texture2D:
	if not _tex_cache.has(path):
		var t: Texture2D = load(path) as Texture2D
		_tex_cache[path] = t
	return _tex_cache[path] as Texture2D


func create_cardboard_standee(
	tex_path: String,
	width: float,
	height: float,
	shadow_scale: float,
	tilt_x: float = -0.26,
	glow_color: Color = Color(0, 0, 0, 0)
) -> Node3D:
	var root: Node3D = Node3D.new()
	var tex: Texture2D = get_sprite_tex(tex_path)

	var card_pivot: Node3D = Node3D.new()
	card_pivot.rotation.x = tilt_x
	root.add_child(card_pivot)

	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(width, height)

	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.albedo_color = Color.WHITE
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.alpha_scissor_threshold = 0.42
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.92
	mat.emission_enabled = true
	mat.emission_texture = tex
	mat.emission = Color.WHITE
	mat.emission_energy_multiplier = 0.20
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	var card: MeshInstance3D = MeshInstance3D.new()
	card.mesh = quad
	card.material_override = mat
	card.position = Vector3(0.0, height * 0.5, 0.0)
	card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	card_pivot.add_child(card)

	var glow_disc: MeshInstance3D = null
	if glow_color.a > 0.01:
		var gmat: StandardMaterial3D = StandardMaterial3D.new()
		gmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		gmat.albedo_texture = _soft_glow_tex
		gmat.albedo_color = Color(glow_color.r, glow_color.g, glow_color.b, 0.28)
		gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		gmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		gmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		glow_disc = MeshInstance3D.new()
		glow_disc.mesh = glow_plane_mesh
		glow_disc.material_override = gmat
		glow_disc.position = Vector3(0.0, 0.03, 0.0)
		glow_disc.scale = Vector3(shadow_scale * 2.3, 1.0, shadow_scale * 1.8)
		glow_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(glow_disc)

	var smat: StandardMaterial3D = StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.albedo_texture = _shadow_disc_tex
	smat.albedo_color = Color(0.016, 0.027, 0.031, 0.58)
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var shadow_disc: MeshInstance3D = MeshInstance3D.new()
	shadow_disc.mesh = glow_plane_mesh
	shadow_disc.material_override = smat
	shadow_disc.position = Vector3(0.0, 0.022, 0.0)
	shadow_disc.scale = Vector3(shadow_scale * 1.75, 1.0, shadow_scale * 1.15)
	shadow_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(shadow_disc)

	root.set_meta("card_pivot", card_pivot)
	root.set_meta("card_mat", mat)
	root.set_meta("base_tilt_x", tilt_x)
	root.set_meta("shadow_disc", shadow_disc)
	root.set_meta("glow_disc", glow_disc)
	return root


func set_standee_flash(standee: Node3D, mode: String) -> void:
	if standee == null or not standee.has_meta("card_mat"):
		return
	var mat: StandardMaterial3D = standee.get_meta("card_mat") as StandardMaterial3D
	if mat == null:
		return
	if mode == "hit":
		mat.emission = Color.WHITE
		mat.emission_energy_multiplier = 1.05
	elif mode == "slow":
		mat.emission = Color.html("#38bdf8")
		mat.emission_energy_multiplier = 0.65
	else:
		mat.emission = Color.WHITE
		mat.emission_energy_multiplier = 0.20


func build_hero_mesh(accent: Color = Color.html("#52fff0"), sprite_path: String = "res://assets/sprites/hero_ricochet.png") -> Node3D:
	var g: Node3D = create_cardboard_standee(
		sprite_path, 1.85, 1.95, 0.70, -0.32, accent
	)
	var ring: MeshInstance3D = make_floor_ring(0.74, accent, 0.62)
	ring.position.y = 0.038
	g.add_child(ring)
	return g


func build_enemy_mesh(type_id: String, is_elite: bool = false) -> Node3D:
	var def: EnemyDef = GameData.get_enemy_def(type_id)
	# Priority 2: crisp enemy silhouette, restrained ground glow (no blinding aura)
	var g: Node3D = create_cardboard_standee(
		def.sprite_path,
		def.standee_width,
		def.standee_height,
		def.shadow_scale,
		def.tilt_x,
		Color(def.glow_color.r, def.glow_color.g, def.glow_color.b, 0.45) if is_elite else Color(0, 0, 0, 0)
	)
	if is_elite:
		var ring: MeshInstance3D = make_floor_ring(0.90, Color.html("#facc15"), 0.72)
		ring.position.y = 0.048
		g.add_child(ring)
	return g


func build_pinata_mesh() -> Node3D:
	var g: Node3D = create_cardboard_standee(
		"res://assets/sprites/enemy_swarm.png", 1.65, 1.75, 0.72, -0.26, Color.html("#ffd700")
	)
	var mat: StandardMaterial3D = g.get_meta("card_mat") as StandardMaterial3D
	if mat != null:
		mat.albedo_color = Color.html("#ffe66d")
		mat.emission = Color.html("#ffb703")
		mat.emission_energy_multiplier = 0.40
	return g


func build_barrel_mesh() -> Node3D:
	var g: Node3D = create_cardboard_standee(
		"res://assets/sprites/barrel.png", 1.38, 1.58, 0.58, -0.26, Color.html("#ff9b38")
	)
	var ring: MeshInstance3D = make_floor_ring(0.68, Color.html("#ffb347"), 0.48)
	ring.position.y = 0.038
	g.add_child(ring)
	return g


# Stylized volumetric toon-lit 3D material helper (gives real 3D form, specular & rim instead of flat 2D ellipses!)
func _toon_3d_mesh(mesh: Mesh, base_col: Color, emit_col: Color, emit_energy: float = 0.35, opacity: float = 1.0) -> MeshInstance3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	mat.specular_mode = BaseMaterial3D.SPECULAR_TOON
	mat.albedo_color = Color(base_col.r, base_col.g, base_col.b, opacity)
	mat.roughness = 0.24
	mat.metallic = 0.10
	mat.rim_enabled = true
	mat.rim = 0.72
	mat.rim_tint = 0.25
	mat.emission_enabled = emit_energy > 0.01
	mat.emission = emit_col
	mat.emission_energy_multiplier = emit_energy
	if opacity < 0.99:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


# Priority 3 (MEDIUM — volumetric toon-lit 3D projectiles, intentionally calmer than Priority 1 threats)
func build_bullet_mesh(b: CombatState.BulletEntity, dim_alpha: float = 1.0) -> Node3D:
	var group: Node3D = Node3D.new()
	var wid: String = b.weapon_id
	var a_body: float = clampf(0.88 * dim_alpha, 0.45, 0.92)
	var a_accent: float = clampf(0.68 * dim_alpha, 0.32, 0.75)

	if b.is_saw or wid == "saw":
		# Volumetric 3D beveled spinning sawblade with raised red bolt hub
		var disk: MeshInstance3D = _toon_3d_mesh(saw_disk_mesh, Color.html("#cbd5e1"), Color.html("#94a3b8"), 0.22, a_body)
		group.add_child(disk)
		for t: int in range(3):
			var tooth: MeshInstance3D = _toon_3d_mesh(saw_tooth_mesh, Color.html("#64748b"), Color.html("#94a3b8"), 0.18, a_body)
			tooth.rotation.y = (PI / 3.0) * float(t)
			group.add_child(tooth)
		var hub: MeshInstance3D = _toon_3d_mesh(orb_mesh, Color.html("#ef4444"), Color.html("#f87171"), 0.40, a_body)
		hub.scale = Vector3(0.60, 0.45, 0.60)
		hub.position.y = 0.05
		group.add_child(hub)
	elif wid == "shotgun":
		# Volumetric 3D brass-amber slug dart with glowing tip
		var dart: MeshInstance3D = _toon_3d_mesh(pellet_mesh, Color.html("#f59e0b"), Color.html("#fbbf24"), 0.35, a_body)
		dart.rotation.x = PI * 0.5
		dart.scale = Vector3(1.15, 1.15, 1.15)
		group.add_child(dart)
		var tip: MeshInstance3D = _toon_3d_mesh(orb_mesh, Color.html("#fef3c7"), Color.html("#fde68a"), 0.45, a_accent)
		tip.scale = Vector3(0.55, 0.55, 0.75)
		tip.position.z = 0.14
		group.add_child(tip)
	elif wid == "frost" or b.slow > 0.0:
		# Volumetric 3D faceted ice crystal spear (double-ended)
		var shard: MeshInstance3D = _toon_3d_mesh(frost_mesh, Color.html("#38bdf8"), Color.html("#7dd3fc"), 0.42, a_body)
		shard.rotation.x = PI * 0.5
		shard.scale = Vector3(1.05, 1.20, 1.05)
		group.add_child(shard)
		var core: MeshInstance3D = _toon_3d_mesh(frost_mesh, Color.html("#e0f2fe"), Color.html("#bae6fd"), 0.50, a_accent)
		core.rotation.x = -PI * 0.5
		core.scale = Vector3(0.70, 0.65, 0.70)
		core.position.z = -0.18
		group.add_child(core)
	elif wid == "spore_bomb":
		# Volumetric 3D bumpy fungal spore grenade (plump orb + 4 bulbous spore pods!)
		var body: MeshInstance3D = _toon_3d_mesh(orb_mesh, Color.html("#65a30d"), Color.html("#a3e635"), 0.35, a_body)
		body.scale = Vector3.ONE * 1.28
		group.add_child(body)
		var offsets: Array[Vector3] = [
			Vector3(0.18, 0.10, 0.0), Vector3(-0.18, 0.08, 0.0),
			Vector3(0.0, 0.10, 0.18), Vector3(0.0, 0.18, -0.12)
		]
		for off: Vector3 in offsets:
			var pod: MeshInstance3D = _toon_3d_mesh(orb_mesh, Color.html("#bef264"), Color.html("#d9f99d"), 0.45, a_body)
			pod.scale = Vector3.ONE * 0.52
			pod.position = off
			group.add_child(pod)
	elif wid == "ricochet":
		# Volumetric 3D glossy cyan pinball sphere + tilted 3D gyro band
		var core: MeshInstance3D = _toon_3d_mesh(orb_mesh, Color.html("#38bdf8"), Color.html("#7dd3fc"), 0.42, a_body)
		core.scale = Vector3.ONE * 1.12
		group.add_child(core)
		var band: MeshInstance3D = _toon_3d_mesh(ring_mesh, Color.html("#e0f2fe"), Color.html("#38bdf8"), 0.32, a_accent)
		band.rotation.x = 0.65
		band.scale = Vector3.ONE * 0.96
		group.add_child(band)
	else:
		var bolt: MeshInstance3D = _toon_3d_mesh(orb_mesh, b.color, b.color, 0.38, a_body)
		group.add_child(bolt)

	if b.scale_mult != 1.0:
		group.scale = Vector3.ONE * b.scale_mult
	return group


# Priority 1 (MAXIMUM — menacing volumetric 3D spiked crimson plasma-spore orb, rotating in 3D!)
func build_enemy_bullet_mesh(color: Color) -> Node3D:
	var g: Node3D = Node3D.new()
	var main_col: Color = Color.html("#ff1e63") if color.a < 0.01 else color

	# Glossy volumetric crimson-magenta 3D core sphere
	var body: MeshInstance3D = _toon_3d_mesh(enemy_bullet_mesh, main_col, main_col, 0.85, 1.0)
	body.scale = Vector3.ONE * 1.08
	g.add_child(body)

	# 4 protruding volumetric 3D glowing spikes (reads as a real spinning 3D fungal hazard!)
	for k: int in range(4):
		var ang: float = (PI * 0.5) * float(k)
		var spike: MeshInstance3D = _toon_3d_mesh(pellet_mesh, Color.html("#ff85a2"), Color.html("#ff1e63"), 0.75, 1.0)
		spike.scale = Vector3(0.95, 0.75, 0.95)
		spike.position = Vector3(cos(ang) * 0.24, 0.02, sin(ang) * 0.24)
		spike.rotation.z = -PI * 0.5
		spike.rotation.y = -ang
		g.add_child(spike)

	# Bright hot white top specular bead
	var core: MeshInstance3D = _unshaded_mesh(orb_mesh, Color.WHITE, 1.0)
	core.scale = Vector3.ONE * 0.50
	core.position = Vector3(0.0, 0.14, 0.06)
	g.add_child(core)
	return g


func build_orbit_weapon_mesh(weapon_id: String, tier: int) -> Node3D:
	var wdef: WeaponDef = GameData.get_weapon_def(weapon_id)
	var tex_path: String = wdef.icon_path if wdef != null else "res://assets/weapons/weapon_ricochet.png"
	var flash_col: Color = wdef.color if wdef != null else Color.html("#fef08a")
	var tex: Texture2D = get_sprite_tex(tex_path)

	var root: Node3D = Node3D.new()
	# Tilt holder faces the camera; aim_pivot rotates around local Z to point barrel directly at target!
	var tilt_holder: Node3D = Node3D.new()
	tilt_holder.rotation.x = -0.58
	root.add_child(tilt_holder)

	var aim_pivot: Node3D = Node3D.new()
	tilt_holder.add_child(aim_pivot)

	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(0.96, 0.96)

	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = tex
	mat.albedo_color = Color.WHITE
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.alpha_scissor_threshold = 0.35
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	var card: MeshInstance3D = MeshInstance3D.new()
	card.mesh = quad
	card.material_override = mat
	card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	aim_pivot.add_child(card)

	# Crisp muzzle flash right at barrel tip (+X) — hidden until shot!
	var fmat: StandardMaterial3D = StandardMaterial3D.new()
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fmat.albedo_texture = _soft_glow_tex
	fmat.albedo_color = Color(flash_col.r, flash_col.g, flash_col.b, 0.92)
	fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var flash_quad: QuadMesh = QuadMesh.new()
	flash_quad.size = Vector2(0.68, 0.52)
	var flash: MeshInstance3D = MeshInstance3D.new()
	flash.mesh = flash_quad
	flash.material_override = fmat
	flash.position = Vector3(0.46, 0.04, 0.04)
	flash.visible = false
	flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	aim_pivot.add_child(flash)

	# Subtle Tier-colored glow behind Tier II..IV weapons
	if tier >= 2:
		var tcol: Color = GameData.get_tier_color(tier)
		var gmat: StandardMaterial3D = StandardMaterial3D.new()
		gmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		gmat.albedo_texture = _soft_glow_tex
		gmat.albedo_color = Color(tcol.r, tcol.g, tcol.b, 0.30)
		gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		gmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		gmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		var glow: MeshInstance3D = MeshInstance3D.new()
		glow.mesh = quad
		glow.material_override = gmat
		glow.position.z = -0.04
		glow.scale = Vector3.ONE * 1.15
		glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		aim_pivot.add_child(glow)

	root.set_meta("aim_pivot", aim_pivot)
	root.set_meta("weapon_card", card)
	root.set_meta("muzzle_flash", flash)
	return root


# Priority 4 (LOW — organic cartoon spore/mycelium stickers on the floor, calm until magnetized)
func build_spore_pickup_mesh(tier: int, variant: int) -> Node3D:
	var tex_path: String = SPORE_SMALL_PATHS[clampi(variant, 0, SPORE_SMALL_PATHS.size() - 1)]
	var sz: float = 0.58
	if tier == 2:
		tex_path = SPORE_MED_PATH
		sz = 0.84
	elif tier >= 3:
		tex_path = SPORE_BIG_PATH
		sz = 1.12

	var root: Node3D = Node3D.new()
	var tex: Texture2D = get_sprite_tex(tex_path)

	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(sz, sz)

	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = tex
	# Slightly muted while lying on the floor so loot doesn't scream louder than threats
	mat.albedo_color = Color(0.90, 0.88, 0.84, 0.92) if tier == 1 else (Color(0.96, 0.94, 0.90, 0.96) if tier == 2 else Color.WHITE)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.alpha_scissor_threshold = 0.35
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	var card: MeshInstance3D = MeshInstance3D.new()
	card.mesh = quad
	card.material_override = mat
	card.rotation.x = -0.78 # Tilted toward camera, hugs the floor low
	card.position = Vector3(0.0, sz * 0.32, 0.0)
	card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(card)

	# Subtle dark contact shadow under medium/large clusters
	if tier >= 2:
		var smat: StandardMaterial3D = StandardMaterial3D.new()
		smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		smat.albedo_texture = _shadow_disc_tex
		smat.albedo_color = Color(0.02, 0.02, 0.03, 0.36)
		smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		smat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		var sh: MeshInstance3D = MeshInstance3D.new()
		sh.mesh = glow_plane_mesh
		sh.material_override = smat
		sh.position = Vector3(0.0, 0.02, 0.0)
		sh.scale = Vector3(sz * 0.9, 1.0, sz * 0.7)
		sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(sh)

	root.set_meta("pickup_mat", mat)
	root.set_meta("pickup_card", card)
	return root


func build_heal_pickup_mesh() -> Node3D:
	var root: Node3D = Node3D.new()
	var tex: Texture2D = get_sprite_tex(HEAL_SPRITE_PATH)

	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(0.86, 0.86)

	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = tex
	mat.albedo_color = Color.WHITE
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.alpha_scissor_threshold = 0.35
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	var card: MeshInstance3D = MeshInstance3D.new()
	card.mesh = quad
	card.material_override = mat
	card.rotation.x = -0.68
	card.position = Vector3(0.0, 0.36, 0.0)
	card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(card)

	var ring: MeshInstance3D = make_floor_ring(0.46, Color.html("#4ade80"), 0.50)
	ring.position.y = 0.03
	root.add_child(ring)

	root.set_meta("pickup_mat", mat)
	root.set_meta("pickup_card", card)
	return root


func set_pickup_highlight(pickup_mesh: Node3D, highlighted: bool) -> void:
	if pickup_mesh == null or not pickup_mesh.has_meta("pickup_mat"):
		return
	var mat: StandardMaterial3D = pickup_mesh.get_meta("pickup_mat") as StandardMaterial3D
	if mat != null:
		mat.albedo_color = Color(1.18, 1.15, 1.05, 1.0) if highlighted else Color(0.92, 0.90, 0.86, 0.94)


func make_floor_ring(radius: float, color: Color, opacity: float = 0.8, additive: bool = false) -> MeshInstance3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = _ring_tex
	mat.albedo_color = Color(color.r, color.g, color.b, opacity)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.disable_fog = true
	if additive:
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var m: MeshInstance3D = MeshInstance3D.new()
	m.mesh = ring_plane_mesh
	m.material_override = mat
	m.scale = Vector3(radius, 1.0, radius)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m


func _unshaded_mesh(mesh: Mesh, color: Color, opacity: float = 1.0) -> MeshInstance3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(color.r, color.g, color.b, opacity)
	mat.disable_fog = true
	if opacity < 0.99:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _create_radial_tex(size: int, inner: float, outer: float, sharp: bool) -> ImageTexture:
	var img: Image = Image.create(size, size, false, Image.FORMAT_RGBA8)
	var half: float = float(size - 1) * 0.5
	for y: int in range(size):
		for x: int in range(size):
			var d: float = Vector2(float(x) - half, float(y) - half).length() / half
			var a: float = 0.0
			if d <= inner:
				a = 1.0
			elif d < outer:
				var t: float = (d - inner) / maxf(0.001, outer - inner)
				a = (1.0 - t) if sharp else pow(1.0 - t, 1.8)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, clampf(a, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)


func _create_ring_tex(size: int, inner_r: float, outer_r: float) -> ImageTexture:
	var img: Image = Image.create(size, size, false, Image.FORMAT_RGBA8)
	var half: float = float(size - 1) * 0.5
	for y: int in range(size):
		for x: int in range(size):
			var d: float = Vector2(float(x) - half, float(y) - half).length() / half
			var a: float = 0.0
			if d >= inner_r and d <= outer_r:
				var mid: float = (inner_r + outer_r) * 0.5
				var hw: float = (outer_r - inner_r) * 0.5
				a = clampf(1.0 - absf(d - mid) / maxf(0.001, hw) * 0.45, 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	return ImageTexture.create_from_image(img)
