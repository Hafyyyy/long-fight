class_name CorridorArena
extends Node3D

# Parametric corridor dimensions (ready for dynamic corridor expansion from BACKLOG.md!)
var wall_x: float = 4.55
var lanes: PackedFloat32Array = PackedFloat32Array([-3.2, -1.6, 0.0, 1.6, 3.2])

const PLAYER_MIN_Z: float = -3.4
const PLAYER_MAX_Z: float = 7.7
const SPAWN_Z: float = -19.5
const BREACH_Z: float = 8.9
const TOP_BOUNCE_Z: float = -18.5

const SEG_LEN: float = 6.5
const SEG_COUNT: int = 8
const SPORE_COUNT: int = 36

var world_env: WorldEnvironment = null
var env_res: Environment = null
var dir_light: DirectionalLight3D = null
var player_light: OmniLight3D = null
var torch_lights: Array[OmniLight3D] = []

var floor_mesh: MeshInstance3D = null
var floor_mat: StandardMaterial3D = null
var stone_mat: StandardMaterial3D = null
var prop_mat: StandardMaterial3D = null
var prop_mat_mirror: StandardMaterial3D = null # left wall: mirrored via UV, not negative scale
var trim_mat: StandardMaterial3D = null
var spore_teal_mat: StandardMaterial3D = null
var spore_amber_mat: StandardMaterial3D = null

var corridor_segments: Array[Node3D] = []
var flame_meshes: Array[MeshInstance3D] = []
var wall_ao_meshes: Array[MeshInstance3D] = []

var spore_multimesh_inst: MultiMeshInstance3D = null
var spore_multimesh: MultiMesh = null
var spore_positions: PackedVector3Array = PackedVector3Array()

var _elapsed: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_setup_environment_and_lights()
	_setup_materials()
	_build_floor_and_ao()
	_build_segments()
	_build_spores()
	apply_biome(1)


func set_corridor_width(new_wall_x: float) -> void:
	wall_x = new_wall_x
	var span: float = wall_x - 1.35
	lanes = PackedFloat32Array([-span, -span * 0.5, 0.0, span * 0.5, span])
	if floor_mesh != null:
		var pm: PlaneMesh = floor_mesh.mesh as PlaneMesh
		if pm != null:
			pm.size = Vector2(wall_x * 2.0 + 1.4, 56.0)
	if wall_ao_meshes.size() == 2:
		wall_ao_meshes[0].position.x = -(wall_x - 0.95)
		wall_ao_meshes[1].position.x = wall_x - 0.95


func apply_biome(room_index: int) -> void:
	var b: BiomeDef = GameData.get_biome(room_index)
	if env_res != null:
		env_res.background_color = b.bg
		env_res.fog_light_color = b.fog
		env_res.fog_density = b.fog_density
		env_res.ambient_light_color = b.hemi_sky.lerp(b.hemi_ground, 0.35)
	if floor_mat != null:
		floor_mat.albedo_color = b.floor_tint
	if stone_mat != null:
		stone_mat.albedo_color = b.wall_tint
	if prop_mat != null:
		prop_mat.albedo_color = b.prop_tint
		prop_mat_mirror.albedo_color = b.prop_tint
	if player_light != null:
		player_light.light_color = b.player_light
	for i: int in range(torch_lights.size()):
		torch_lights[i].light_color = b.accent_a if i % 2 == 0 else b.accent_b
	if spore_teal_mat != null:
		spore_teal_mat.albedo_color = b.accent_a
	if spore_amber_mat != null:
		spore_amber_mat.albedo_color = b.accent_b


func scroll(dt: float, speed: float) -> void:
	_elapsed += dt
	if floor_mat != null:
		floor_mat.uv1_offset.y -= speed * dt * 0.25

	for seg: Node3D in corridor_segments:
		seg.position.z += speed * dt
		if seg.position.z > 20.0:
			seg.position.z -= SEG_LEN * float(SEG_COUNT)

	var t: float = _elapsed * 15.0
	for i: int in range(flame_meshes.size()):
		var f: MeshInstance3D = flame_meshes[i]
		var s: float = 0.85 + sin(t + float(i) * 1.7) * 0.22
		f.scale = Vector3(s, s * 1.3, s)

	for i: int in range(torch_lights.size()):
		var tl: OmniLight3D = torch_lights[i]
		tl.position.z += speed * dt
		if tl.position.z > 14.0:
			tl.position.z -= 30.0
		tl.light_energy = 1.05 + sin(t * 1.3 + float(i) * 2.1) * 0.2

	if spore_multimesh != null:
		for i: int in range(SPORE_COUNT):
			var p: Vector3 = spore_positions[i]
			p.x += sin(t * 0.25 + float(i) * 1.3) * dt * 0.35
			p.y += cos(t * 0.3 + float(i) * 0.9) * dt * 0.22
			p.z += speed * 0.75 * dt
			if p.z > 12.0:
				p.z = -22.0
				var side: float = -1.0 if i % 2 == 0 else 1.0
				p.x = side * _rng.randf_range(wall_x * 0.55, wall_x - 0.25)
				p.y = _rng.randf_range(2.2, 5.2)
			spore_positions[i] = p
			spore_multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, p))


func update_player_light(px: float, pz: float) -> void:
	if player_light != null:
		player_light.position = Vector3(px, 2.5, pz)


func _setup_environment_and_lights() -> void:
	env_res = Environment.new()
	env_res.background_mode = Environment.BG_COLOR
	env_res.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env_res.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env_res.ambient_light_energy = 0.62
	env_res.fog_enabled = true
	env_res.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env_res.fog_density = 0.036
	env_res.fog_light_energy = 1.0

	world_env = WorldEnvironment.new()
	world_env.environment = env_res
	add_child(world_env)

	dir_light = DirectionalLight3D.new()
	dir_light.light_color = Color.WHITE
	dir_light.light_energy = 0.78
	dir_light.shadow_enabled = true
	dir_light.shadow_bias = 0.03
	dir_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	dir_light.directional_shadow_max_distance = 44.0
	dir_light.position = Vector3(4.5, 16.0, 8.5)
	dir_light.look_at_from_position(Vector3(4.5, 16.0, 8.5), Vector3(0.0, 0.0, -2.0), Vector3.UP)
	add_child(dir_light)

	player_light = OmniLight3D.new()
	player_light.light_energy = 1.35
	player_light.omni_range = 14.0
	player_light.omni_attenuation = 1.6
	player_light.position = Vector3(0.0, 3.0, 6.4)
	add_child(player_light)

	for i: int in range(3):
		var tl: OmniLight3D = OmniLight3D.new()
		tl.light_energy = 1.05
		tl.omni_range = 11.0
		tl.omni_attenuation = 1.8
		tl.position = Vector3(-3.4 if i % 2 == 0 else 3.4, 2.8, -14.0 + float(i) * 10.0)
		add_child(tl)
		torch_lights.append(tl)


func _setup_materials() -> void:
	var floor_tex: ImageTexture = _create_shroom_floor_texture()
	floor_mat = StandardMaterial3D.new()
	floor_mat.albedo_texture = floor_tex
	floor_mat.uv1_scale = Vector3(2.2, 11.5, 1.0)
	floor_mat.roughness = 0.95
	floor_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	var wall_tex: ImageTexture = _create_shroom_wall_texture()
	stone_mat = StandardMaterial3D.new()
	stone_mat.albedo_texture = wall_tex
	stone_mat.uv1_scale = Vector3(1.2, 1.3, 1.0)
	stone_mat.roughness = 0.95
	stone_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	var prop_tex: Texture2D = load("res://assets/sprites/prop_mushrooms.png") as Texture2D
	prop_mat = StandardMaterial3D.new()
	prop_mat.albedo_texture = prop_tex
	prop_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	prop_mat.alpha_scissor_threshold = 0.42
	prop_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	prop_mat.roughness = 0.9
	# A negative scale flips the quad's normal and the left-wall mushrooms came out
	# darker than the right ones; mirror the texture instead.
	prop_mat_mirror = prop_mat.duplicate() as StandardMaterial3D
	prop_mat_mirror.uv1_scale = Vector3(-1.0, 1.0, 1.0)
	prop_mat_mirror.uv1_offset = Vector3(1.0, 0.0, 0.0)

	trim_mat = StandardMaterial3D.new()
	trim_mat.albedo_color = Color.html("#16121c")
	trim_mat.roughness = 0.9

	# Wall lamps are soft glows, not flat discs: a hard-edged disc half hidden
	# behind a mushroom sprite (or the screen edge) read as a cut-off coin.
	var glow_tex: ImageTexture = _create_glow_tex()
	spore_teal_mat = _glow_mat(glow_tex)
	spore_amber_mat = _glow_mat(glow_tex)


func _build_floor_and_ao() -> void:
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(wall_x * 2.0 + 1.4, 56.0)
	floor_mesh = MeshInstance3D.new()
	floor_mesh.mesh = plane
	floor_mesh.material_override = floor_mat
	floor_mesh.position = Vector3(0.0, 0.0, -8.0)
	add_child(floor_mesh)

	for side_idx: int in range(2):
		var side: float = -1.0 if side_idx == 0 else 1.0
		var ao_plane: PlaneMesh = PlaneMesh.new()
		ao_plane.size = Vector2(2.3, 56.0)
		var ao_mat: StandardMaterial3D = StandardMaterial3D.new()
		ao_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ao_mat.albedo_texture = _create_wall_ao_tex(side < 0.0)
		# clamp, not repeat: with repeat the filter pulls the dark wall edge onto the
		# transparent inner edge and draws a thin black line down the corridor
		ao_mat.texture_repeat = false
		ao_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ao_mat.no_depth_test = false
		ao_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		var ao_inst: MeshInstance3D = MeshInstance3D.new()
		ao_inst.mesh = ao_plane
		ao_inst.material_override = ao_mat
		ao_inst.position = Vector3(side * (wall_x - 0.95), 0.015, -8.0)
		add_child(ao_inst)
		wall_ao_meshes.append(ao_inst)


func _build_segments() -> void:
	var wall_box: BoxMesh = BoxMesh.new()
	wall_box.size = Vector3(1.3, 8.2, SEG_LEN)
	var trim_box: BoxMesh = BoxMesh.new()
	trim_box.size = Vector3(0.24, 0.36, SEG_LEN)
	var prop_quad: QuadMesh = QuadMesh.new()
	prop_quad.size = Vector2(3.2, 3.6)
	var bulb_sphere: QuadMesh = QuadMesh.new()
	bulb_sphere.size = Vector2(1.15, 1.15)

	var z_offsets: PackedFloat32Array = PackedFloat32Array([-2.2, 0.4, 2.5])

	for i: int in range(SEG_COUNT):
		var z_pos: float = -30.0 + float(i) * SEG_LEN
		var group: Node3D = Node3D.new()
		group.position = Vector3(0.0, 0.0, z_pos)

		for idx: int in range(2):
			var side: float = -1.0 if idx == 0 else 1.0
			var wx: float = side * (wall_x + 0.65)

			var wall: MeshInstance3D = MeshInstance3D.new()
			wall.mesh = wall_box
			wall.material_override = stone_mat
			wall.position = Vector3(wx, 4.1, 0.0)
			wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			group.add_child(wall)

			var trim: MeshInstance3D = MeshInstance3D.new()
			trim.mesh = trim_box
			trim.material_override = trim_mat
			trim.position = Vector3(side * (wall_x + 0.04), 0.18, 0.0)
			trim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			group.add_child(trim)

			for k: int in range(z_offsets.size()):
				var zo: float = z_offsets[k]
				var pivot: Node3D = Node3D.new()
				var s: float = 0.72 + float((absi(roundi(z_pos)) + k * 3 + idx) % 4) * 0.14
				pivot.position = Vector3(side * (wall_x - 0.05 + float(k % 2) * 0.25), -0.05, zo)
				pivot.rotation = Vector3(-0.15, side * (0.28 + float(k % 2) * 0.14), 0.0)
				pivot.scale = Vector3(s, s, 1.0)
				var shroom: MeshInstance3D = MeshInstance3D.new()
				shroom.mesh = prop_quad
				shroom.material_override = prop_mat_mirror if side < 0.0 else prop_mat
				shroom.position = Vector3(0.0, 1.8, 0.0)
				shroom.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				pivot.add_child(shroom)
				group.add_child(pivot)

			var is_a: bool = (roundi(z_pos) + idx) % 2 == 0
			var cap: MeshInstance3D = MeshInstance3D.new()
			cap.mesh = bulb_sphere
			cap.material_override = spore_teal_mat if is_a else spore_amber_mat
			cap.position = Vector3(side * (wall_x - 0.35), 2.5, -1.0)
			cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			group.add_child(cap)
			flame_meshes.append(cap)

		add_child(group)
		corridor_segments.append(group)


func _build_spores() -> void:
	spore_multimesh = MultiMesh.new()
	spore_multimesh.transform_format = MultiMesh.TRANSFORM_3D
	spore_multimesh.use_colors = true
	spore_multimesh.instance_count = SPORE_COUNT

	var mote_mesh: SphereMesh = SphereMesh.new()
	mote_mesh.radius = 0.042
	mote_mesh.height = 0.084
	mote_mesh.radial_segments = 5
	mote_mesh.rings = 3
	spore_multimesh.mesh = mote_mesh

	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 1.0, 1.0, 0.24)
	mat.disable_fog = false

	var c_teal: Color = Color.html("#7ab8a8")
	var c_amber: Color = Color.html("#b5986e")
	spore_positions.resize(SPORE_COUNT)
	for i: int in range(SPORE_COUNT):
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var pos: Vector3 = Vector3(
			side * _rng.randf_range(wall_x * 0.55, wall_x - 0.25),
			_rng.randf_range(2.2, 5.2),
			_rng.randf_range(-22.0, 10.0)
		)
		spore_positions[i] = pos
		spore_multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, pos))
		spore_multimesh.set_instance_color(i, c_amber if i % 3 == 0 else c_teal)

	spore_multimesh_inst = MultiMeshInstance3D.new()
	spore_multimesh_inst.multimesh = spore_multimesh
	spore_multimesh_inst.material_override = mat
	spore_multimesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(spore_multimesh_inst)


# =========================================================================
# PROCEDURAL SHROOM & GLOOM TEXTURES (Fast 256x256 stylized marker style)
# =========================================================================
func _create_shroom_floor_texture() -> ImageTexture:
	const S: int = 256
	var img: Image = Image.create(S, S, false, Image.FORMAT_RGBA8)
	img.fill(Color.html("#eef5e4"))

	var srng: RandomNumberGenerator = RandomNumberGenerator.new()
	srng.seed = 1337

	# Soft organic moss patches
	for i: int in range(32):
		var cx: float = srng.randf() * float(S)
		var cy: float = srng.randf() * float(S)
		var rx: float = 14.0 + srng.randf() * 26.0
		var ry: float = 7.0 + srng.randf() * 14.0
		var col: Color = Color(1.0, 1.0, 1.0, 0.28) if i % 2 == 0 else Color(0.35, 0.45, 0.27, 0.14)
		_draw_ellipse(img, cx, cy, rx, ry, col)

	# Playful marker ridges & tufts (padded cleanly away from tile borders so zero seams!)
	# A muted moss shade, not black: the floor is backdrop and must not compete
	# with enemies, pickups and bullets for the eye.
	var ink: Color = Color.html("#8a9a78")
	for i: int in range(34):
		var x: float = srng.randf_range(16.0, float(S) - 40.0)
		var y: float = srng.randf_range(16.0, float(S) - 16.0)
		var seg_len: float = srng.randf_range(10.0, 22.0)
		_draw_line_thick(img, Vector2(x, y), Vector2(x + seg_len * 0.5, y - 3.0), ink, 1)
		_draw_line_thick(img, Vector2(x + seg_len * 0.5, y - 3.0), Vector2(x + seg_len, y), ink, 1)
		if i % 3 == 0:
			_draw_line_thick(img, Vector2(x + seg_len * 0.4, y - 1.0), Vector2(x + seg_len * 0.32, y - 6.0), ink, 1)
			_draw_line_thick(img, Vector2(x + seg_len * 0.55, y - 1.0), Vector2(x + seg_len * 0.65, y - 5.5), ink, 1)

	# Cartoon pebbles (safely wrapped)
	var pebble_col: Color = Color.html("#e4ebd9")
	for i: int in range(14):
		var x: float = srng.randf_range(14.0, float(S) - 14.0)
		var y: float = srng.randf_range(14.0, float(S) - 14.0)
		var r: float = srng.randf_range(2.5, 4.5)
		_draw_ellipse(img, x, y, r * 1.3 + 1.2, r * 0.8 + 1.2, ink)
		_draw_ellipse(img, x, y, r * 1.25, r * 0.75, pebble_col)

	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _glow_mat(tex: Texture2D) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.albedo_texture = tex
	m.disable_fog = true
	return m


## Radial falloff: bright small core, long soft tail, fully transparent edge.
func _create_glow_tex() -> ImageTexture:
	const S: int = 64
	var img: Image = Image.create(S, S, false, Image.FORMAT_RGBA8)
	for y: int in range(S):
		for x: int in range(S):
			var d: float = Vector2(float(x) + 0.5 - S * 0.5, float(y) + 0.5 - S * 0.5).length() / (S * 0.5)
			var a: float = clampf(1.0 - d, 0.0, 1.0)
			a = a * a * 0.75 + (0.35 if d < 0.16 else 0.0) * (1.0 - d / 0.16)
			img.set_pixel(x, y, Color(1, 1, 1, clampf(a, 0.0, 1.0)))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _create_shroom_wall_texture() -> ImageTexture:
	const S: int = 256
	var img: Image = Image.create(S, S, false, Image.FORMAT_RGBA8)
	img.fill(Color.html("#ebdfd8"))

	var srng: RandomNumberGenerator = RandomNumberGenerator.new()
	srng.seed = 4242

	var ink: Color = Color.html("#111116")
	var light_stone: Color = Color.html("#f5ede8")
	var mid_stone: Color = Color.html("#d6c5bc")

	for row: int in range(6):
		var y0: int = row * 43
		var x_off: int = (row % 2) * 29
		for col_idx: int in range(-1, 5):
			var x0: int = col_idx * 58 + x_off
			var w: int = int(54.0 + srng.randf_range(-3.0, 3.0))
			var h: int = int(38.0 + srng.randf_range(-2.0, 2.0))
			var fill: Color = light_stone if srng.randf() > 0.5 else mid_stone
			_fill_rect_wrapped(img, x0 + 2, y0 + 2, w, h, ink)
			_fill_rect_wrapped(img, x0 + 4, y0 + 4, w - 4, h - 4, fill)
			_draw_line_thick(img, Vector2(float(x0 + 9), float(y0 + 11)), Vector2(float(x0 + 19), float(y0 + 9)), ink, 1)

	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _create_wall_ao_tex(from_left: bool) -> ImageTexture:
	const W: int = 64
	const H: int = 4
	var img: Image = Image.create(W, H, false, Image.FORMAT_RGBA8)
	for x: int in range(W):
		var t: float = float(x) / float(W - 1)
		if not from_left:
			t = 1.0 - t
		var alpha: float = 0.0
		if t < 0.45:
			alpha = lerpf(0.78, 0.32, t / 0.45)
		else:
			alpha = lerpf(0.32, 0.0, (t - 0.45) / 0.55)
		var c: Color = Color(0.024, 0.016, 0.039, alpha)
		for y: int in range(H):
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


func _draw_ellipse(img: Image, cx: float, cy: float, rx: float, ry: float, col: Color) -> void:
	# Toroidal wrapping so the procedural floor texture tiles with ZERO visible seams!
	var w: int = img.get_width()
	var h: int = img.get_height()
	var min_x: int = int(floorf(cx - rx))
	var max_x: int = int(ceilf(cx + rx))
	var min_y: int = int(floorf(cy - ry))
	var max_y: int = int(ceilf(cy + ry))
	for py: int in range(min_y, max_y + 1):
		var dy: float = (float(py) - cy) / maxf(ry, 0.001)
		var dy2: float = dy * dy
		var wy: int = posmod(py, h)
		for px: int in range(min_x, max_x + 1):
			var dx: float = (float(px) - cx) / maxf(rx, 0.001)
			if dx * dx + dy2 <= 1.0:
				var wx: int = posmod(px, w)
				var dst: Color = img.get_pixel(wx, wy)
				img.set_pixel(wx, wy, dst.blend(col))


func _draw_line_thick(img: Image, a: Vector2, b: Vector2, col: Color, radius: int) -> void:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var steps: int = maxi(1, int(a.distance_to(b) * 1.5))
	for i: int in range(steps + 1):
		var p: Vector2 = a.lerp(b, float(i) / float(steps))
		var ix: int = int(p.x)
		var iy: int = int(p.y)
		for oy: int in range(-radius, radius + 1):
			for ox: int in range(-radius, radius + 1):
				var px: int = ix + ox
				var py: int = iy + oy
				if px >= 0 and px < w and py >= 0 and py < h:
					img.set_pixel(px, py, col)


func _fill_rect_wrapped(img: Image, x0: int, y0: int, rw: int, rh: int, col: Color) -> void:
	var w: int = img.get_width()
	var h: int = img.get_height()
	for dy: int in range(rh):
		var py: int = posmod(y0 + dy, h)
		for dx: int in range(rw):
			var px: int = posmod(x0 + dx, w)
			img.set_pixel(px, py, col)
