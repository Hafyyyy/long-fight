class_name StandeeFactory
extends RefCounted

var _tex_cache: Dictionary = {} # String -> Texture2D
var _soft_glow_tex: ImageTexture = null
var _shadow_disc_tex: ImageTexture = null
var _ring_tex: ImageTexture = null

# Shared primitive meshes for low draw-call overhead on Android
var orb_mesh: SphereMesh = null
var pellet_mesh: CylinderMesh = null
var enemy_bullet_mesh: SphereMesh = null
var enemy_outline_mesh: SphereMesh = null
var spark_mesh: BoxMesh = null
var chunk_mesh: SphereMesh = null
var decal_mesh: PlaneMesh = null
var glow_plane_mesh: PlaneMesh = null
var ring_plane_mesh: PlaneMesh = null
var wall_flash_quad: QuadMesh = null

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

	pellet_mesh = CylinderMesh.new()
	pellet_mesh.top_radius = 0.01
	pellet_mesh.bottom_radius = 0.095
	pellet_mesh.height = 0.42
	pellet_mesh.radial_segments = 6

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
		HEAL_SPRITE_PATH,
	])
	for p: String in paths:
		get_sprite_tex(p)
	# bake the gold spore textures up front (drawn pixel by pixel — avoid a hitch on the first kill)
	for v: int in range(4):
		get_spore_tex(1, v)
	get_spore_tex(2, 0)
	get_spore_tex(3, 0)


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
	var sz: float = 0.62
	if tier == 2:
		sz = 0.9
	elif tier >= 3:
		sz = 1.18

	var root: Node3D = Node3D.new()

	# warm gold glow on the floor: loot reads as treasure, not as dirt
	var gmat: StandardMaterial3D = StandardMaterial3D.new()
	gmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gmat.albedo_texture = _soft_glow_tex
	gmat.albedo_color = Color(1.0, 0.78, 0.25, 0.30 + 0.08 * float(tier))
	gmat.disable_fog = true
	gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	gmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var glow: MeshInstance3D = MeshInstance3D.new()
	glow.mesh = glow_plane_mesh
	glow.material_override = gmat
	glow.position = Vector3(0.0, 0.02, 0.0)
	glow.scale = Vector3(sz * 1.7, 1.0, sz * 1.3)
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(glow)

	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(sz, sz)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = get_spore_tex(tier, variant)
	mat.albedo_color = Color.WHITE
	mat.disable_fog = true # fog turned the gold into mud
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.alpha_scissor_threshold = 0.5
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	var card: MeshInstance3D = MeshInstance3D.new()
	card.mesh = quad
	card.material_override = mat
	card.rotation.x = -0.78 # Tilted toward camera, hugs the floor low
	card.position = Vector3(0.0, sz * 0.36, 0.0)
	card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(card)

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
		mat.albedo_color = Color(1.15, 1.12, 1.05, 1.0) if highlighted else Color.WHITE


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


# =========================================================================
# GOLD SPORE TEXTURES — drawn in code in the flat ink style of the UI:
# gold body with a top-light gradient, thick ink rim, speckles, white glint.
# tier 1: one spore (4 speckle variants) · tier 2: cluster of three ·
# tier 3: a big spore with two little ones and a star.
# =========================================================================
const SPORE_LIGHT: Color = Color("#ffe887")
const SPORE_DARK: Color = Color("#f0a21a")
const SPORE_SPECK: Color = Color("#c77d0e")
const SPORE_INK: Color = Color("#15110e")


func get_spore_tex(tier: int, variant: int) -> Texture2D:
	var key: String = "spore_%d_%d" % [tier, variant if tier == 1 else 0]
	if not _tex_cache.has(key):
		_tex_cache[key] = _make_spore_tex(tier, variant)
	return _tex_cache[key] as Texture2D


func _make_spore_tex(tier: int, variant: int) -> Texture2D:
	const S: int = 128
	var img: Image = Image.create(S, S, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 900 + tier * 17 + variant
	if tier <= 1:
		_paint_spore(img, Vector2(64, 66), 38.0, rng)
	elif tier == 2:
		_paint_spore(img, Vector2(64, 40), 27.0, rng)
		_paint_spore(img, Vector2(38, 82), 28.0, rng)
		_paint_spore(img, Vector2(90, 84), 27.0, rng)
	else:
		# little ones on a diagonal behind the big one (side by side on top read as ears)
		_paint_spore(img, Vector2(104, 36), 16.0, rng)
		_paint_spore(img, Vector2(24, 100), 15.0, rng)
		_paint_spore(img, Vector2(62, 66), 42.0, rng)
		_paint_star(img, Vector2(24, 26), 14.0)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _paint_spore(img: Image, c: Vector2, r: float, rng: RandomNumberGenerator) -> void:
	var ow: float = maxf(4.0, r * 0.19)
	# hard ink shadow, then rim, then the gold body
	_paint_disc(img, c + Vector2(r * 0.08, r * 0.14), r + ow, SPORE_INK)
	_paint_disc(img, c, r + ow, SPORE_INK)
	var x0: int = int(c.x - r - 1.0)
	var x1: int = int(c.x + r + 1.0)
	var y0: int = int(c.y - r - 1.0)
	var y1: int = int(c.y + r + 1.0)
	for y: int in range(maxi(0, y0), mini(img.get_height(), y1 + 1)):
		var g: float = clampf((float(y) - (c.y - r)) / (2.0 * r), 0.0, 1.0)
		var col: Color = SPORE_LIGHT.lerp(SPORE_DARK, g * g * 0.9 + g * 0.1)
		for x: int in range(maxi(0, x0), mini(img.get_width(), x1 + 1)):
			var d: float = Vector2(float(x) + 0.5, float(y) + 0.5).distance_to(c)
			var cov: float = clampf(r - d + 0.5, 0.0, 1.0)
			if cov > 0.0:
				_blend_px(img, x, y, col, cov)
	# speckles on the lower half
	for i: int in range(3):
		var ang: float = rng.randf_range(0.2, PI - 0.2)
		var dist: float = rng.randf_range(0.3, 0.62) * r
		_paint_disc(img, c + Vector2(cos(ang), sin(ang)) * dist, r * rng.randf_range(0.08, 0.13), SPORE_SPECK)
	# glint
	_paint_ellipse(img, c + Vector2(-r * 0.36, -r * 0.4), Vector2(r * 0.26, r * 0.17), Color(1, 1, 1, 0.95))


func _paint_star(img: Image, c: Vector2, r: float) -> void:
	var pts: PackedVector2Array = PackedVector2Array()
	for i: int in range(8):
		var ang: float = -PI * 0.5 + TAU * float(i) / 8.0
		pts.append(c + Vector2(cos(ang), sin(ang)) * (r if i % 2 == 0 else r * 0.34))
	var outer: PackedVector2Array = PackedVector2Array()
	for p: Vector2 in pts:
		outer.append(c + (p - c) * 1.35)
	_paint_poly(img, outer, SPORE_INK)
	_paint_poly(img, pts, Color.WHITE)


func _paint_disc(img: Image, c: Vector2, r: float, col: Color) -> void:
	for y: int in range(maxi(0, int(c.y - r - 1.0)), mini(img.get_height(), int(c.y + r + 2.0))):
		for x: int in range(maxi(0, int(c.x - r - 1.0)), mini(img.get_width(), int(c.x + r + 2.0))):
			var d: float = Vector2(float(x) + 0.5, float(y) + 0.5).distance_to(c)
			var cov: float = clampf(r - d + 0.5, 0.0, 1.0)
			if cov > 0.0:
				_blend_px(img, x, y, col, cov)


func _paint_ellipse(img: Image, c: Vector2, rad: Vector2, col: Color) -> void:
	for y: int in range(maxi(0, int(c.y - rad.y - 1.0)), mini(img.get_height(), int(c.y + rad.y + 2.0))):
		for x: int in range(maxi(0, int(c.x - rad.x - 1.0)), mini(img.get_width(), int(c.x + rad.x + 2.0))):
			var q: Vector2 = Vector2((float(x) + 0.5 - c.x) / rad.x, (float(y) + 0.5 - c.y) / rad.y)
			var cov: float = clampf((1.0 - q.length()) * minf(rad.x, rad.y) + 0.5, 0.0, 1.0)
			if cov > 0.0:
				_blend_px(img, x, y, col, cov)


func _paint_poly(img: Image, pts: PackedVector2Array, col: Color) -> void:
	var rect: Rect2 = Rect2(pts[0], Vector2.ZERO)
	for p: Vector2 in pts:
		rect = rect.expand(p)
	for y: int in range(maxi(0, int(rect.position.y)), mini(img.get_height(), int(rect.end.y) + 1)):
		for x: int in range(maxi(0, int(rect.position.x)), mini(img.get_width(), int(rect.end.x) + 1)):
			# 2x2 supersampling for a soft edge
			var hits: int = 0
			for s: Vector2 in [Vector2(0.25, 0.25), Vector2(0.75, 0.25), Vector2(0.25, 0.75), Vector2(0.75, 0.75)]:
				if Geometry2D.is_point_in_polygon(Vector2(float(x), float(y)) + s, pts):
					hits += 1
			if hits > 0:
				_blend_px(img, x, y, col, float(hits) / 4.0)


func _blend_px(img: Image, x: int, y: int, col: Color, cov: float) -> void:
	var src: Color = Color(col.r, col.g, col.b, col.a * cov)
	img.set_pixel(x, y, img.get_pixel(x, y).blend(src))
