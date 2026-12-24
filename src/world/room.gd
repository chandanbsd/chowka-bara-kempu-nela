class_name Room
extends Node3D
## A corner of an old Karnataka house in the late afternoon: polished red
## floor, sun through a barred window, and a few things left lying about.

const SUN_FROM := Vector3(-0.66, 0.70, -0.62)

var board_size := 5
var floor_material: ShaderMaterial
var sun: DirectionalLight3D
var environment: Environment
## True on desktop-class graphics, where the costlier effects are switched on.
var rich := false


func _ready() -> void:
	rich = RenderingServer.get_current_rendering_method() == "forward_plus"
	_build_environment()
	_build_sun()
	_build_floor()
	_build_background()
	_build_props()
	_build_dust()


func _build_environment() -> void:
	environment = Environment.new()
	var e := environment
	e.background_mode = Environment.BG_SKY
	e.sky = Sky.new()
	e.sky.radiance_size = Sky.RADIANCE_SIZE_256
	var sky := ShaderMaterial.new()
	sky.shader = load("res://shaders/room_sky.gdshader")
	sky.set_shader_parameter("window_dir", SUN_FROM)
	e.sky.sky_material = sky
	e.ambient_light_sky_contribution = 1.0
	# Without bounced light, the shade needs lifting.
	e.ambient_light_energy = 0.62 if rich else 3.1
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.tonemap_exposure = 1.12
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		# Godot's simplest graphics, for older devices, get almost no light from
		# this sky. An even, warm one stands in for it.
		e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		e.ambient_light_color = Color(1.0, 0.80, 0.68)
		e.ambient_light_energy = 1.4
		e.tonemap_exposure = 1.9
	e.adjustment_enabled = true
	e.adjustment_contrast = 1.08
	e.adjustment_saturation = 1.08
	e.glow_enabled = true
	e.glow_intensity = 0.22
	e.glow_bloom = 0.04
	e.glow_hdr_threshold = 2.0
	if rich:
		e.ssao_enabled = true
		e.ssao_radius = 0.45
		e.ssao_intensity = 2.4
		e.ssil_enabled = true
		e.ssil_radius = 2.0
		e.ssil_intensity = 0.7
		e.ssr_enabled = true
		e.ssr_max_steps = 48
		e.ssr_fade_in = 0.05
		e.ssr_fade_out = 1.5
		e.volumetric_fog_enabled = true
		e.volumetric_fog_density = 0.0045
		e.volumetric_fog_albedo = Color(1.0, 0.92, 0.80)
		e.volumetric_fog_anisotropy = 0.55
		e.volumetric_fog_length = 26.0
		e.volumetric_fog_ambient_inject = 0.0
		e.volumetric_fog_sky_affect = 0.0
	var world := WorldEnvironment.new()
	world.environment = e
	add_child(world)


func _build_sun() -> void:
	sun = DirectionalLight3D.new()
	add_child(sun)
	sun.look_at_from_position(SUN_FROM * 10.0, Vector3.ZERO)
	sun.light_color = Color(1.0, 0.80, 0.55)
	sun.light_energy = 5.6 if rich else 4.9
	sun.light_specular = 0.45
	sun.light_angular_distance = 0.15
	sun.light_volumetric_fog_energy = 1.6
	sun.shadow_enabled = true
	# Phones cannot soften a shadow with its distance, as the light through a real
	# window does. Blurring them all, with thinner bars, comes close.
	sun.shadow_blur = 1.0 if rich else 4.5
	if not rich:
		# Godot gives phones hard shadows unless told otherwise.
		RenderingServer.directional_shadow_atlas_set_size(2048, true)
		RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM)
	sun.shadow_bias = 0.012
	sun.shadow_normal_bias = 0.25
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 20.0
	sun.directional_shadow_fade_start = 1.0
	# The window itself is never seen, only the light it lets through.
	var frame := Node3D.new()
	add_child(frame)
	frame.look_at_from_position(SUN_FROM.normalized() * 17.0 + Vector3(0.35, 0, 0.1), Vector3(0.35, 0, 0.1))
	var wide := 3.05
	var tall := 2.05
	_blocker(frame, Vector3(0, 30 + tall, 0), Vector3(120, 60, 0.2))
	_blocker(frame, Vector3(0, -30 - tall, 0), Vector3(120, 60, 0.2))
	_blocker(frame, Vector3(30 + wide, 0, 0), Vector3(60, 120, 0.2))
	_blocker(frame, Vector3(-30 - wide, 0, 0), Vector3(60, 120, 0.2))
	for i in 6:
		_blocker(frame, Vector3((i - 2.5) * wide * 2.0 / 6.4, 0, 0), Vector3(0.20 if rich else 0.15, tall * 2.2, 0.16))
	_blocker(frame, Vector3(0, 0.15, 0), Vector3(wide * 2.2, 0.24, 0.16))


func _blocker(parent: Node3D, at: Vector3, box: Vector3) -> void:
	var part := MeshInstance3D.new()
	part.mesh = BoxMesh.new()
	part.mesh.size = box
	part.position = at
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	parent.add_child(part)


func _build_floor() -> void:
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(60, 60)
	ground.mesh = plane
	floor_material = Materials.shader("floor")
	ground.material_override = floor_material
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ground)
	set_board_size(board_size)


func set_board_size(size: int) -> void:
	board_size = size
	floor_material.set_shader_parameter("chalk_mask", load("res://assets/textures/chalk_%d.png" % size))
	floor_material.set_shader_parameter("chalk_extent", size + 3.4)


func _build_background() -> void:
	# Seen only in the low opening view: a lime-washed wall with a dark skirting,
	# and one of the carved wooden pillars that hold up the courtyard roof.
	var wall := _part(BoxMesh.new(), Vector3(0, 7, -11.5), Materials.shader("limewash"))
	wall.mesh.size = Vector3(50, 14, 0.4)
	wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var wood := Materials.shader("wood")
	for x in [-6.6, 7.6]:
		var foot := _part(MeshLab.lathe(PackedVector2Array([
			Vector2(0.98, 0), Vector2(0.98, 0.34), Vector2(0.90, 0.42), Vector2(0.70, 0.52), Vector2(0.78, 0.74),
			Vector2(0.80, 0.86), Vector2(0.62, 0.98), Vector2(0.50, 1.02)]), 72), Vector3(x, 0, -8.2), Materials.shader("pebble", {"scale": 0.35, "shade": 0.45}))
		foot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var post := _part(MeshLab.lathe(PackedVector2Array([
			Vector2(0.44, 1.0), Vector2(0.50, 1.2), Vector2(0.44, 1.42), Vector2(0.56, 1.75), Vector2(0.56, 1.95), Vector2(0.40, 2.15),
			Vector2(0.42, 2.4), Vector2(0.38, 6.5), Vector2(0.36, 12.0)]), 72), Vector3(x, 0, -8.2), wood)
		post.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_props() -> void:
	var brass := Materials.shader("brass")
	var chombu := _part(MeshLab.lathe(PackedVector2Array([
		Vector2(0.0, 0.02), Vector2(0.30, 0.0), Vector2(0.36, 0.03), Vector2(0.40, 0.10), Vector2(0.60, 0.30), Vector2(0.72, 0.58),
		Vector2(0.66, 0.86), Vector2(0.46, 1.06), Vector2(0.38, 1.16), Vector2(0.40, 1.24), Vector2(0.56, 1.34), Vector2(0.58, 1.36),
		Vector2(0.54, 1.36), Vector2(0.36, 1.23), Vector2(0.34, 1.14), Vector2(0.42, 1.02), Vector2(0.60, 0.80), Vector2(0.0, 0.62)]), 120),
		Vector3(-4.75, 0, -3.35), brass)
	chombu.name = "Chombu"
	_build_coffee(Vector3(6.35, 0, -3.05), brass)
	_build_chalk()
	_build_mat()
	_build_jasmine()


## Filter coffee, in a tumbler standing in its davara.
func _build_coffee(at: Vector3, brass: Material) -> void:
	_part(MeshLab.lathe(PackedVector2Array([
		Vector2(0.0, 0.03), Vector2(0.42, 0.03), Vector2(0.50, 0.06), Vector2(0.60, 0.20), Vector2(0.64, 0.42), Vector2(0.74, 0.46),
		Vector2(0.75, 0.475), Vector2(0.73, 0.49), Vector2(0.62, 0.45), Vector2(0.57, 0.22), Vector2(0.46, 0.09), Vector2(0.0, 0.07)]), 110), at, brass)
	_part(MeshLab.lathe(PackedVector2Array([
		Vector2(0.0, 0.08), Vector2(0.30, 0.08), Vector2(0.31, 0.10), Vector2(0.34, 0.50), Vector2(0.38, 0.95), Vector2(0.45, 1.00),
		Vector2(0.455, 1.012), Vector2(0.44, 1.02), Vector2(0.36, 0.96), Vector2(0.33, 0.80), Vector2(0.32, 0.70)]), 110), at, brass)
	var coffee := _part(MeshLab.lathe(PackedVector2Array([Vector2(0.0, 0.84), Vector2(0.20, 0.842), Vector2(0.345, 0.86)]), 72), at, Materials.shader("coffee"))
	coffee.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_chalk() -> void:
	var white := StandardMaterial3D.new()
	white.albedo_color = Color(0.90, 0.88, 0.83)
	white.roughness = 0.95
	var stick := PackedVector2Array([Vector2(0, -0.34), Vector2(0.062, -0.335), Vector2(0.070, -0.32), Vector2(0.074, 0.0), Vector2(0.076, 0.27), Vector2(0.060, 0.315), Vector2(0.030, 0.34), Vector2(0, 0.345)])
	var chalk := _part(MeshLab.lathe(stick, 40, 5), Vector3(3.15, 0.074, 2.35), white)
	chalk.rotation = Vector3(PI / 2, 0.75, 0)
	var stub := _part(MeshLab.lathe(stick, 40, 5), Vector3(3.55, 0.072, 1.95), white)
	stub.rotation = Vector3(PI / 2, -0.35, 0)
	stub.scale = Vector3(0.95, 0.45, 0.95)


## The edge of a woven chaape, with its dyed border.
func _build_mat() -> void:
	var mat := _part(BoxMesh.new(), Vector3(-8.35, 0.022, 0.9), Materials.shader("mat"))
	mat.mesh.size = Vector3(6.0, 0.044, 10.5)
	mat.rotation.y = 0.12


## A strand of jasmine, dropped where someone sat down.
func _build_jasmine() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var path := Curve3D.new()
	for p in [Vector3(-4.35, 0.10, 2.95), Vector3(-3.85, 0.10, 3.55), Vector3(-4.10, 0.10, 4.15), Vector3(-4.75, 0.10, 4.25), Vector3(-5.15, 0.10, 3.75), Vector3(-5.05, 0.10, 3.25)]:
		path.add_point(p, Vector3.ZERO, Vector3.ZERO)
	for i in path.point_count:
		var before := path.get_point_position(maxi(i - 1, 0))
		var after := path.get_point_position(mini(i + 1, path.point_count - 1))
		path.set_point_in(i, (before - after) * 0.2)
		path.set_point_out(i, (after - before) * 0.2)
	var bud := MeshLab.lathe(PackedVector2Array([
		Vector2(0, 0), Vector2(0.012, 0.004), Vector2(0.015, 0.05), Vector2(0.018, 0.085), Vector2(0.036, 0.13),
		Vector2(0.038, 0.17), Vector2(0.020, 0.215), Vector2(0, 0.23)]), 12, 3)
	var swarm := MultiMesh.new()
	swarm.transform_format = MultiMesh.TRANSFORM_3D
	swarm.mesh = bud
	swarm.instance_count = 230
	var length := path.get_baked_length()
	for i in swarm.instance_count:
		var along := length * (i + rng.randf()) / swarm.instance_count
		var here := path.sample_baked(along)
		var ahead := (path.sample_baked(minf(along + 0.05, length)) - path.sample_baked(maxf(along - 0.05, 0.0))).normalized()
		var side := ahead.cross(Vector3.UP).normalized()
		var spin := rng.randf_range(-0.55, PI + 0.55)
		var out := (side * cos(spin) + Vector3.UP * sin(spin) + ahead * rng.randf_range(-0.5, 0.5)).normalized()
		var x := out.cross(ahead).normalized()
		var basis := Basis(x, out, x.cross(out)).scaled(Vector3.ONE * rng.randf_range(0.75, 1.0))
		here.y = maxf(here.y, 0.02 - minf(out.y * 0.2, 0.0))
		swarm.set_instance_transform(i, Transform3D(basis, here))
	var strand := MultiMeshInstance3D.new()
	strand.multimesh = swarm
	strand.material_override = Materials.shader("jasmine")
	add_child(strand)


func _part(mesh: Mesh, at: Vector3, material: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	part.material_override = material
	add_child(part)
	return part


func _soft_dot() -> Texture2D:
	var fade := Gradient.new()
	fade.offsets = [0.0, 0.35, 1.0]
	fade.colors = [Color.WHITE, Color(1, 1, 1, 0.55), Color(1, 1, 1, 0)]
	var dot := GradientTexture2D.new()
	dot.gradient = fade
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(0.5, 0.5)
	dot.fill_to = Vector2(1.0, 0.5)
	dot.width = 32
	dot.height = 32
	return dot


func _build_dust() -> void:
	var dust := GPUParticles3D.new()
	dust.amount = 260 if rich else 90
	dust.lifetime = 14.0
	dust.preprocess = 14.0
	dust.visibility_aabb = AABB(Vector3(-7, 0, -6), Vector3(14, 6, 12))
	var motion := ParticleProcessMaterial.new()
	motion.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	motion.emission_box_extents = Vector3(5.5, 1.8, 4.5)
	motion.emission_shape_offset = Vector3(0, 2.0, 0)
	motion.gravity = Vector3(0, -0.006, 0)
	motion.initial_velocity_min = 0.02
	motion.initial_velocity_max = 0.10
	motion.spread = 180.0
	motion.turbulence_enabled = true
	motion.turbulence_noise_strength = 0.12
	motion.turbulence_noise_scale = 3.0
	motion.scale_min = 0.4
	motion.scale_max = 1.0
	var fade := Gradient.new()
	fade.offsets = [0.0, 0.2, 0.8, 1.0]
	fade.colors = [Color(1, 1, 1, 0), Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)]
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	motion.color_ramp = ramp
	dust.process_material = motion
	var mote := QuadMesh.new()
	mote.size = Vector2(0.022, 0.022)
	var look := StandardMaterial3D.new()
	look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.vertex_color_use_as_albedo = true
	look.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	look.albedo_color = Color(1.0, 0.90, 0.72, 0.22)
	look.albedo_texture = _soft_dot()
	look.disable_ambient_light = true
	look.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	look.roughness = 1.0
	look.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mote.material = look
	dust.draw_pass_1 = mote
	add_child(dust)


## Marigold petals for the winner.
func shower_petals() -> void:
	var petals := GPUParticles3D.new()
	petals.amount = 260
	petals.lifetime = 7.0
	petals.one_shot = true
	petals.explosiveness = 0.25
	petals.visibility_aabb = AABB(Vector3(-9, -1, -9), Vector3(18, 12, 18))
	var motion := ParticleProcessMaterial.new()
	motion.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	motion.emission_box_extents = Vector3(4.5, 0.4, 3.8)
	motion.emission_shape_offset = Vector3(0.8, 6.5, 0.4)
	motion.gravity = Vector3(0, -1.5, 0)
	motion.damping_min = 0.4
	motion.damping_max = 0.9
	motion.turbulence_enabled = true
	motion.turbulence_noise_strength = 0.9
	motion.turbulence_noise_scale = 4.0
	motion.angle_min = -180.0
	motion.angle_max = 180.0
	motion.angular_velocity_min = -160.0
	motion.angular_velocity_max = 160.0
	motion.particle_flag_rotate_y = true
	motion.scale_min = 0.7
	motion.scale_max = 1.3
	motion.collision_mode = ParticleProcessMaterial.COLLISION_DISABLED
	var hues := Gradient.new()
	hues.offsets = [0.0, 0.45, 1.0]
	hues.colors = [Color(0.95, 0.30, 0.02), Color(1.0, 0.55, 0.03), Color(0.92, 0.90, 0.82)]
	var ramp := GradientTexture1D.new()
	ramp.gradient = hues
	motion.color_initial_ramp = ramp
	petals.process_material = motion
	var petal := MeshLab.surface(8, 8, func(u: float, v: float) -> Vector3:
		var across := (v - 0.5) * 2.0
		var width := 0.055 * sin(PI * pow(u, 0.7)) + 0.004
		return Vector3(across * width, 0.035 * (across * across - 0.4) * sin(PI * u) + 0.03 * sin(u * 2.6), (u - 0.5) * 0.17), false)
	var look := StandardMaterial3D.new()
	look.vertex_color_use_as_albedo = true
	look.cull_mode = BaseMaterial3D.CULL_DISABLED
	look.roughness = 0.7
	look.backlight_enabled = true
	look.backlight = Color(0.5, 0.25, 0.05)
	petal.surface_set_material(0, look)
	petals.draw_pass_1 = petal
	add_child(petals)
	petals.emitting = true
	petals.finished.connect(petals.queue_free)
