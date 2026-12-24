extends Place
## The pillared hall of a temple at Hampi, late in the evening. People really
## did cut game boards into these floors, and they can still be seen there.

const EDGE := -9.6


func _init() -> void:
	sun_from = Vector3(-0.78, 0.50, -0.42)
	ink = Color(0.84, 0.78, 0.70, 0.76)
	accent = Color(1.0, 0.62, 0.04)


func _sky_look() -> ShaderMaterial:
	return Materials.shader("dusk_sky", {"sun_dir": sun_from})


func _adjust(e: Environment) -> void:
	e.ambient_light_energy = 0.75 if rich else 1.0
	if plain:
		e.ambient_light_color = Color(0.95, 0.72, 0.66)
	e.volumetric_fog_albedo = Color(1.0, 0.82, 0.62)
	e.volumetric_fog_density = 0.006


func _adjust_sun() -> void:
	sun.light_color = Color(1.0, 0.70, 0.42)
	sun.light_energy = 5.4 if rich else 4.6
	sun.shadow_blur = 1.6 if rich else 3.5


func _floor_size() -> Rect2:
	return Rect2(-60, EDGE, 120, 30)


func _floor_look() -> ShaderMaterial:
	return Materials.shader("granite")


## The sun comes in low between the pillars.
func _shade() -> void:
	for z in [-15.0, -1.2, 7.0]:
		_blocker(self, Vector3(-11.0, 5, z), Vector3(1.5, 14, 1.5))


func _furnish() -> void:
	_backdrop("hampi_view", Vector3(-4, -8.0, -34), Vector2(190, 30))
	for x in [-14.2, -6.4, 7.8, 15.6]:
		# The one furthest out would shade the board.
		_pillar(Vector3(x, 0, -8.3), x > -10.0)
	var step_ := _part(BoxMesh.new(), Vector3(0, -0.35, EDGE), Materials.shader("stone"))
	step_.mesh.size = Vector3(120, 0.7, 0.5)
	_lamp(Vector3(-4.7, 0, -3.2))
	_lamp(Vector3(6.6, 0, -3.6), 0.86)
	_marigolds([Vector3(-4.3, 0.10, 2.9), Vector3(-3.95, 0.10, 3.6), Vector3(-4.35, 0.10, 4.2), Vector3(-5.1, 0.10, 4.1), Vector3(-5.35, 0.10, 3.4)], 17)
	_marigolds([Vector3(3.3, 0.10, 3.0), Vector3(3.7, 0.10, 2.75), Vector3(4.1, 0.10, 2.95)], 4)


## Square blocks carved with lotuses, and sixteen-sided shafts between them.
func _pillar(at: Vector3, shading: bool) -> void:
	var y := 0.0
	var before := get_child_count()
	for tier in [[2.1, 0.45, 0], [1.75, 0.35, 0], [1.42, 1.55, 1], [1.12, 1.0, 2], [1.34, 1.25, 1], [1.05, 1.5, 2], [1.34, 1.2, 1], [1.12, 1.3, 2], [1.42, 1.2, 1]]:
		var wide: float = tier[0]
		var tall: float = tier[1]
		var look := Materials.shader("stone", {"block": Vector2(wide, tall) * 0.5 if tier[2] == 1 else Vector2.ZERO})
		for turn in ([0.0, PI / 8, PI / 4, PI * 3 / 8] if tier[2] == 2 else [0.0]):
			var part := _part(BoxMesh.new(), at + Vector3(0, y + tall / 2, 0), look)
			part.mesh.size = Vector3(wide, tall, wide)
			part.rotation.y = turn
		y += tall
	for wing in 2:
		var bracket := _part(BoxMesh.new(), at + Vector3(0, y + 0.3, 0), Materials.shader("stone"))
		bracket.mesh.size = Vector3(4.2, 0.6, 1.2) if wing == 0 else Vector3(1.2, 0.6, 4.2)
	var beam := _part(BoxMesh.new(), Vector3(at.x, y + 1.2, at.z), Materials.shader("stone"))
	beam.mesh.size = Vector3(9, 1.2, 1.6)
	if not shading:
		for part in get_children().slice(before):
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## A small clay lamp, lit for the evening.
func _lamp(at: Vector3, size := 1.0) -> void:
	var clay := StandardMaterial3D.new()
	clay.albedo_color = Color(0.36, 0.13, 0.055)
	clay.roughness = 0.85
	var bowl := MeshLab.surface(40, 64, func(u: float, v: float) -> Vector3:
		var around := TAU * v
		var line := [Vector2(0, 0.02), Vector2(0.26, 0.0), Vector2(0.42, 0.10), Vector2(0.50, 0.24), Vector2(0.47, 0.26), Vector2(0.38, 0.15), Vector2(0.0, 0.11)]
		var k := u * (line.size() - 1)
		var i := mini(int(k), line.size() - 2)
		var p: Vector2 = line[i].cubic_interpolate(line[i + 1], line[maxi(i - 1, 0)], line[mini(i + 2, line.size() - 1)], k - i)
		# Pinched into a lip where the wick lies.
		var lip := pow(maxf(cos(around - 0.6), 0.0), 7.0) * smoothstep(0.1, 0.5, p.x)
		return Vector3(cos(around) * p.x * (1.0 + 0.34 * lip), p.y + 0.03 * lip, -sin(around) * p.x * (1.0 + 0.34 * lip)))
	var lamp := _part(bowl, at, clay)
	lamp.scale = Vector3.ONE * size
	var oil := StandardMaterial3D.new()
	oil.albedo_color = Color(0.30, 0.16, 0.02)
	oil.roughness = 0.05
	var pool := _part(MeshLab.lathe(PackedVector2Array([Vector2(0, 0.17), Vector2(0.38, 0.17)]), 40, 1), at, oil)
	pool.scale = lamp.scale
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tip := Vector3(cos(0.6), 0, -sin(0.6)) * 0.58
	_flame(at + (tip + Vector3(0, 0.27, 0)) * size, 0.42 * size, 1.1, 3.2)
