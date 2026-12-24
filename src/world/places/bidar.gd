extends Place
## Bidar by night: a board of black Bidri metal inlaid with silver, lamplight,
## and the moon through a stone screen, in a hall of the old fort.


func _init() -> void:
	sun_from = Vector3(0.52, 0.80, -0.46)
	ink = Color(0.80, 0.82, 0.86, 0.88)
	accent = Color(1.0, 0.70, 0.18)


func _sky_look() -> ShaderMaterial:
	return Materials.shader("room_sky", {"window_dir": Vector3(-0.5, 0.75, -0.5), "window_light": 0.35})


func _adjust(e: Environment) -> void:
	e.ambient_light_energy = 0.42 if rich else 2.0
	e.tonemap_exposure = 1.2
	e.glow_intensity = 0.42
	if plain:
		e.ambient_light_color = Color(0.70, 0.66, 0.85)
		e.ambient_light_energy = 0.9
	e.volumetric_fog_albedo = Color(0.80, 0.86, 1.0)
	e.volumetric_fog_density = 0.0035


## The moon itself, very faint. The screen lets the rest of it through.
func _adjust_sun() -> void:
	sun.light_color = Color(0.62, 0.74, 1.0)
	sun.light_energy = 0.25
	sun.light_specular = 0.0
	sun.light_volumetric_fog_energy = 0.0
	var moon := _picture_light("light_bidar", Vector3(1.6, 0, 0.4), 13.5, Color(0.52, 0.68, 1.0), 6.5)
	moon.light_volumetric_fog_energy = 2.0
	moon.shadow_blur = 0.8


func _shade() -> void:
	pass


func _floor_look() -> ShaderMaterial:
	return Materials.shader("bidri")


func _furnish() -> void:
	_backdrop("bidar_view", Vector3(0, 0, -11.5), Vector2(110, 15))
	var wood := Materials.shader("wood")
	for x in [-6.6, 7.6]:
		var post := _part(MeshLab.lathe(PackedVector2Array([
			Vector2(0.80, 0), Vector2(0.80, 0.42), Vector2(0.60, 0.55), Vector2(0.44, 0.80), Vector2(0.62, 1.15), Vector2(0.42, 1.50),
			Vector2(0.50, 1.72), Vector2(0.36, 1.95), Vector2(0.33, 5.2), Vector2(0.48, 5.5), Vector2(0.34, 5.8), Vector2(0.60, 6.6), Vector2(0.70, 9.0)]), 72),
			Vector3(x, 0, -8.2), wood)
		post.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# A big lamp hangs above, out of sight. Most of the light comes from it.
	var hanging := OmniLight3D.new()
	hanging.position = Vector3(-2.2, 6.4, -1.8)
	hanging.light_color = Color(1.0, 0.66, 0.34)
	hanging.light_energy = 9.5
	hanging.light_size = 0.25 if rich else 0.0
	hanging.light_specular = 0.35
	hanging.omni_range = 17.0
	hanging.omni_attenuation = 1.0
	hanging.shadow_enabled = true
	hanging.shadow_bias = 0.03
	hanging.shadow_blur = 1.5
	hanging.set_meta("energy", hanging.light_energy)
	add_child(hanging)
	_flames.append(hanging)
	_surahi(Vector3(-4.75, 0, -3.35))
	_lamp(Vector3(6.35, 0, -3.15))
	_carpet()
	_petals()


## A slender water jar.
func _surahi(at: Vector3) -> void:
	_part(MeshLab.lathe(PackedVector2Array([
		Vector2(0, 0.0), Vector2(0.36, 0.0), Vector2(0.38, 0.05), Vector2(0.26, 0.14), Vector2(0.40, 0.26), Vector2(0.60, 0.48),
		Vector2(0.62, 0.72), Vector2(0.46, 0.98), Vector2(0.22, 1.14), Vector2(0.13, 1.28), Vector2(0.11, 1.60), Vector2(0.13, 1.90),
		Vector2(0.24, 2.05), Vector2(0.17, 2.20), Vector2(0.22, 2.34), Vector2(0.27, 2.40), Vector2(0.24, 2.41), Vector2(0.14, 2.26), Vector2(0.0, 2.20)]), 120),
		at, Materials.shader("bidri_ware"))


## A low brass lamp with a cotton wick.
func _lamp(at: Vector3) -> void:
	_part(MeshLab.lathe(PackedVector2Array([
		Vector2(0, 0.0), Vector2(0.52, 0.0), Vector2(0.56, 0.05), Vector2(0.44, 0.13), Vector2(0.17, 0.24), Vector2(0.13, 0.42),
		Vector2(0.22, 0.52), Vector2(0.15, 0.60), Vector2(0.36, 0.68), Vector2(0.55, 0.84), Vector2(0.57, 0.90), Vector2(0.52, 0.87),
		Vector2(0.34, 0.76), Vector2(0.0, 0.75)]), 100), at, Materials.shader("brass"))
	_flame(at + Vector3(-0.42, 0.86, 0.22), 0.44, 3.4, 6.5)


func _carpet() -> void:
	var rug := _part(BoxMesh.new(), Vector3(-8.35, 0.03, 0.9), Materials.shader("carpet"))
	rug.mesh.size = Vector3(6.0, 0.06, 10.5)
	rug.rotation.y = 0.10


## Rose petals, blown in from the garden.
func _petals() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var petal := MeshLab.surface(10, 10, func(u: float, v: float) -> Vector3:
		var across := (v - 0.5) * 2.0
		var width := 0.115 * sin(PI * pow(u, 0.62)) + 0.006
		return Vector3(across * width, 0.055 * across * across + 0.045 * u * u + 0.012, (u - 0.5) * 0.24), false)
	var look := StandardMaterial3D.new()
	look.albedo_color = Color(0.46, 0.012, 0.045)
	look.cull_mode = BaseMaterial3D.CULL_DISABLED
	look.roughness = 0.6
	look.backlight_enabled = true
	look.backlight = Color(0.30, 0.01, 0.03)
	var swarm := MultiMesh.new()
	swarm.transform_format = MultiMesh.TRANSFORM_3D
	swarm.mesh = petal
	swarm.instance_count = 34
	for i in swarm.instance_count:
		var middle: Vector2 = [Vector2(-4.7, 3.7), Vector2(3.75, 2.85), Vector2(6.1, -1.9)][i % 3]
		var spread := 0.85 if i % 3 == 0 else 0.55
		var spot := middle + Vector2.from_angle(rng.randf() * TAU) * spread * sqrt(rng.randf())
		var turn := Basis.from_euler(Vector3(rng.randf_range(-0.25, 0.25), rng.randf() * TAU, rng.randf_range(-0.25, 0.25)))
		swarm.set_instance_transform(i, Transform3D(turn.scaled(Vector3.ONE * rng.randf_range(0.8, 1.2)), Vector3(spot.x, 0.02, spot.y)))
	var fallen := MultiMeshInstance3D.new()
	fallen.multimesh = swarm
	fallen.material_override = look
	add_child(fallen)
