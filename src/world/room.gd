class_name Room
extends Node3D
## Where the game is played: one of the places, with a board on its floor.

## How wide one square of the bigger board is. A square of the usual board is 1.
const SMALL_SQUARE := 0.79

var place: Place
## Set this before the room is added to the scene, or call set_place() after.
var place_name: String = Place.ALL[0]
var board_size := 5
var sun: DirectionalLight3D:
	get: return place.sun
var environment: Environment:
	get: return place.environment


static func square_width(size: int) -> float:
	return SMALL_SQUARE if size == 7 else 1.0


func _ready() -> void:
	set_place(place_name)


func set_place(name: String) -> void:
	if place and name == place_name:
		return
	place_name = name
	if place:
		# Two places at once would leave two skies to choose between.
		remove_child(place)
		place.queue_free()
	place = Place.make(name)
	add_child(place)
	set_board_size(board_size)


func set_board_size(size: int) -> void:
	board_size = size
	place.set_board(size, square_width(size))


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
