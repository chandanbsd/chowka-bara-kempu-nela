class_name Place
extends Node3D
## Somewhere in Karnataka to play: a floor with the board on it, the light that
## falls across it, and what stands and lies around. Each place is a script in
## src/world/places that fills in the parts it does its own way.

## In the order they are offered. Words has the names and a line about each.
const ALL := ["kempu_nela", "hampi", "mysuru", "karavali", "bidar"]

var sun: DirectionalLight3D
var sun_from := Vector3(-0.66, 0.70, -0.62)
var environment: Environment
var floor_material: ShaderMaterial
## True on desktop-class graphics, where the costlier effects are switched on.
var rich := false
## Godot's simplest graphics, for older devices.
var plain := false
## What the names on the floor are written in, and the name whose turn it is.
var ink := Color(Look.CHALK, 0.72)
var accent := Look.TURMERIC
## The ring where a piece would land.
var goal := Look.CREAM
## How much shadows are blurred in the opening view, and over the board.
var far_blur := 1.0
var near_blur := 1.0
var _flames: Array[OmniLight3D] = []
var _clock := randf() * 100.0


static func make(name: String) -> Place:
	return load("res://src/world/places/%s.gd" % (name if name in ALL else ALL[0])).new()


func _ready() -> void:
	rich = RenderingServer.get_current_rendering_method() == "forward_plus"
	plain = RenderingServer.get_current_rendering_method() == "gl_compatibility"
	Materials.mark_shade = 0.5 if plain else 1.0
	_build_environment()
	_build_sun()
	_build_floor()
	_furnish()
	_build_dust()


func _process(delta: float) -> void:
	_clock += delta
	for i in _flames.size():
		var light := _flames[i]
		var flicker := 0.5 * sin(_clock * 7.3 + i * 2.0) + 0.3 * sin(_clock * 13.1 + i) + 0.2 * sin(_clock * 23.7)
		light.light_energy = light.get_meta("energy") * (1.0 + 0.09 * flicker)


## Walls or a view behind, and the things left lying about.
func _furnish() -> void:
	pass


## Fits the drawn board to its size: `squares` along a side, each `width` wide.
func set_board(squares: int, width: float) -> void:
	floor_material.set_shader_parameter("squares", float(squares))
	floor_material.set_shader_parameter("square", width)
	floor_material.set_shader_parameter("chalk_mask", load("res://assets/textures/chalk_%d.png" % squares))
	floor_material.set_shader_parameter("chalk_extent", (squares + 3.4) * width)


func _build_environment() -> void:
	environment = Environment.new()
	var e := environment
	e.background_mode = Environment.BG_SKY
	e.sky = Sky.new()
	e.sky.radiance_size = Sky.RADIANCE_SIZE_256
	e.sky.sky_material = _sky_look()
	e.ambient_light_sky_contribution = 1.0
	# Without bounced light, the shade needs lifting.
	e.ambient_light_energy = 0.62 if rich else 3.1
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.tonemap_exposure = 1.12
	if plain:
		# These graphics get almost no light from this sky. An even, warm one stands in for it.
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
	_adjust(e)
	var world := WorldEnvironment.new()
	world.environment = e
	add_child(world)


## What shiny things reflect, and what the shade is lit by.
func _sky_look() -> ShaderMaterial:
	return Materials.shader("room_sky", {"window_dir": sun_from})


## Changes to the air and the shade in this place.
func _adjust(_e: Environment) -> void:
	pass


## Changes to the sun in this place.
func _adjust_sun() -> void:
	pass


func _build_sun() -> void:
	sun = DirectionalLight3D.new()
	add_child(sun)
	sun.look_at_from_position(sun_from * 10.0, Vector3.ZERO)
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
	_adjust_sun()
	near_blur = sun.shadow_blur
	far_blur = near_blur if rich else near_blur * 0.45
	_shade()


## What the sun shines through or past: here a barred window.
func _shade() -> void:
	# The window itself is never seen, only the light it lets through.
	var frame := Node3D.new()
	add_child(frame)
	frame.look_at_from_position(sun_from.normalized() * 17.0 + Vector3(0.35, 0, 0.1), Vector3(0.35, 0, 0.1))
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
	plane.size = _floor_size().size
	ground.mesh = plane
	ground.position = Vector3(_floor_size().get_center().x, 0, _floor_size().get_center().y)
	floor_material = _floor_look()
	ground.material_override = floor_material
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ground)


## The patch of floor to lay, seen from above.
func _floor_size() -> Rect2:
	return Rect2(-60, -30, 120, 60)


func _floor_look() -> ShaderMaterial:
	return Materials.shader("floor")


func _part(mesh: Mesh, at: Vector3, material: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	part.material_override = material
	add_child(part)
	return part


## A painted view, standing far behind the board. `at` is the middle of its foot.
func _backdrop(shader: String, at: Vector3, size: Vector2, params := {}) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = size
	params["size"] = size
	var view := _part(quad, at + Vector3(0, size.y / 2, 0), Materials.shader(shader, params))
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	return view


## Flowers threaded on a string and dropped along `points`. `mesh` is one of
## them, pointing up from its stalk.
func _strand(points: Array, mesh: Mesh, material: Material, count: int, stalk := 0.02, sizes := Vector2(0.75, 1.0)) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var path := Curve3D.new()
	for p in points:
		path.add_point(p, Vector3.ZERO, Vector3.ZERO)
	for i in path.point_count:
		var before := path.get_point_position(maxi(i - 1, 0))
		var after := path.get_point_position(mini(i + 1, path.point_count - 1))
		path.set_point_in(i, (before - after) * 0.2)
		path.set_point_out(i, (after - before) * 0.2)
	var swarm := MultiMesh.new()
	swarm.transform_format = MultiMesh.TRANSFORM_3D
	swarm.use_custom_data = true
	swarm.mesh = mesh
	swarm.instance_count = count
	var length := path.get_baked_length()
	for i in swarm.instance_count:
		var along := length * (i + rng.randf()) / swarm.instance_count
		var here := path.sample_baked(along)
		var ahead := (path.sample_baked(minf(along + 0.05, length)) - path.sample_baked(maxf(along - 0.05, 0.0))).normalized()
		var side := ahead.cross(Vector3.UP).normalized()
		var spin := rng.randf_range(-0.55, PI + 0.55)
		var out := (side * cos(spin) + Vector3.UP * sin(spin) + ahead * rng.randf_range(-0.5, 0.5)).normalized()
		var x := out.cross(ahead).normalized()
		var basis := Basis(x, out, x.cross(out)).scaled(Vector3.ONE * rng.randf_range(sizes.x, sizes.y))
		here.y = maxf(here.y, stalk - minf(out.y * 0.2, 0.0))
		swarm.set_instance_transform(i, Transform3D(basis, here))
		swarm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), 0, 0))
	var strand := MultiMeshInstance3D.new()
	strand.multimesh = swarm
	strand.material_override = material
	add_child(strand)


## A strand of jasmine, dropped where someone sat down.
func _jasmine(points: Array, count: int) -> void:
	var bud := MeshLab.lathe(PackedVector2Array([
		Vector2(0, 0), Vector2(0.012, 0.004), Vector2(0.015, 0.05), Vector2(0.018, 0.085), Vector2(0.036, 0.13),
		Vector2(0.038, 0.17), Vector2(0.020, 0.215), Vector2(0, 0.23)]), 12, 3)
	_strand(points, bud, Materials.shader("jasmine"), count)


## A string of marigolds.
func _marigolds(points: Array, count: int) -> void:
	var flower := MeshLab.surface(14, 40, func(u: float, v: float) -> Vector3:
		var around := TAU * v
		var up := PI * u
		var frill := 1.0 + (0.16 * sin(around * 9.0 + up * 5.0) + 0.10 * sin(around * 14.0 - up * 9.0)) * sin(up)
		return Vector3(cos(around) * sin(up) * 0.135 * frill, 0.075 - cos(up) * 0.085 * frill, -sin(around) * sin(up) * 0.135 * frill), true, false)
	_strand(points, flower, Materials.shader("marigold"), count, 0.10, Vector2(0.85, 1.15))


## A lamp or window that throws a picture on the floor around `target`, `wide`
## across. Godot's simplest graphics cannot, and get plain light instead.
func _picture_light(picture: String, target: Vector3, wide: float, color: Color, energy: float) -> SpotLight3D:
	var light := SpotLight3D.new()
	var away := 20.0
	add_child(light)
	light.look_at_from_position(target + sun_from.normalized() * away, target, Vector3.FORWARD)
	light.spot_range = away * 3.0
	light.spot_attenuation = 0.0
	light.spot_angle = rad_to_deg(atan(wide / 2.0 / away))
	light.spot_angle_attenuation = 0.05
	light.light_color = color
	light.light_energy = energy
	# So far off, it would shine back as one hard spot.
	light.light_specular = 0.0
	light.light_volumetric_fog_energy = 1.4
	light.shadow_enabled = true
	light.shadow_bias = 0.02
	light.shadow_normal_bias = 0.4
	light.shadow_blur = 1.4 if rich else 2.5
	if not plain:
		light.light_projector = load("res://assets/textures/%s.png" % picture)
	return light


## A flame standing on a wick at `at`, and the light it gives.
func _flame(at: Vector3, tall: float, energy: float, reach: float, shadows := false) -> OmniLight3D:
	var drop := MeshLab.lathe(PackedVector2Array([
		Vector2(0, 0), Vector2(0.15, 0.10), Vector2(0.20, 0.26), Vector2(0.15, 0.50), Vector2(0.07, 0.78), Vector2(0, 1.0)]), 20, 4)
	var flame := _part(drop, at, Materials.shader("flame"))
	flame.scale = Vector3(0.8, 1.15, 0.8) * tall
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var light := OmniLight3D.new()
	light.position = at + Vector3(0, tall * 1.1, 0)
	light.light_color = Color(1.0, 0.56, 0.22)
	light.light_energy = energy
	light.light_size = 0.08
	light.omni_range = reach
	light.shadow_enabled = shadows
	light.set_meta("energy", energy)
	add_child(light)
	_flames.append(light)
	return light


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
