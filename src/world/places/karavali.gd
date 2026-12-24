extends Place
## Karavali, the coast: a board drawn in the sand on a bright morning, in the
## shade of the coconut palms, with the Arabian Sea behind.

const SHORE := -8.6


func _init() -> void:
	sun_from = Vector3(-0.52, 0.80, -0.38)
	# Written in the sand, so darker than it.
	ink = Color(0.115, 0.060, 0.030, 0.90)
	accent = Color(0.62, 0.015, 0.045)
	goal = Color(0.97, 0.96, 0.92)


func _sky_look() -> ShaderMaterial:
	return Materials.shader("day_sky", {"sun_dir": sun_from})


func _adjust(e: Environment) -> void:
	e.ambient_light_energy = 0.55 if rich else 0.75
	e.tonemap_exposure = 1.0
	e.adjustment_saturation = 1.14
	if plain:
		e.ambient_light_color = Color(0.72, 0.84, 1.0)
		e.ambient_light_energy = 0.9
		e.tonemap_exposure = 1.3
	e.volumetric_fog_enabled = false


func _adjust_sun() -> void:
	sun.light_color = Color(1.0, 0.92, 0.78)
	sun.light_energy = 3.3 if rich else 3.0
	sun.light_specular = 0.7
	sun.shadow_blur = 1.6 if rich else 3.0


func _floor_look() -> ShaderMaterial:
	return Materials.shader("sand", {"shore": SHORE})


## Palms out of sight on the left, whose leaves move over the sand.
func _shade() -> void:
	for crown in [[Vector3(-8.6, 9.6, -7.4), 0.3], [Vector3(-3.4, 10.4, -9.4), 1.1], [Vector3(-8.8, 8.6, 0.6), 2.0]]:
		_crown(crown[0], crown[1], true)


func _furnish() -> void:
	var sea := PlaneMesh.new()
	sea.size = Vector2(260, 150)
	var water := _part(sea, Vector3(0, 0.03, SHORE - 74.0), Materials.shader("sea", {"shore": SHORE}))
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_palm(Vector3(-6.9, 0, -7.6), Vector3(-0.8, 8.6, -1.4))
	_palm(Vector3(7.9, 0, -8.0), Vector3(1.8, 7.4, -0.6))
	_coconut(Vector3(-4.75, 0, -3.25))
	_shells_washed_up()
	_fallen_leaf()


## A trunk that leans by `lean` from its foot to its crown.
func _palm(foot: Vector3, lean: Vector3) -> void:
	var trunk := MeshLab.surface(60, 28, func(u: float, v: float) -> Vector3:
		var around := TAU * v
		var thick := 0.24 + 0.22 * exp(-u * 9.0) - 0.05 * u
		return Vector3(lean.x * u * u + cos(around) * thick, lean.y * u, lean.z * u * u - sin(around) * thick))
	_part(trunk, foot, Materials.shader("bark")).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_crown(foot + lean, foot.x, false)


func _crown(at: Vector3, turned: float, only_shadow: bool) -> void:
	var leaf := MeshLab.surface(28, 8, func(u: float, v: float) -> Vector3:
		var side := (v - 0.5) * 2.0
		# Up and out, then bowed down by its own weight.
		return Vector3(u * 4.3 * (1.0 - 0.16 * u), 1.5 * u - 3.1 * u * u - 0.42 * absf(side) * sin(PI * pow(u, 0.6)), side * 0.92), false, false)
	var look := Materials.shader("palm")
	for i in 11:
		var part := _part(leaf, at, look)
		part.rotation = Vector3(0, turned + TAU * i / 11.0, 0.25 * sin(i * 2.4))
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if only_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _coconut(at: Vector3) -> void:
	var husk := MeshLab.surface(80, 90, func(u: float, v: float) -> Vector3:
		var line := PackedVector2Array([Vector2(0, 0.0), Vector2(0.34, 0.02), Vector2(0.62, 0.22), Vector2(0.70, 0.52), Vector2(0.60, 0.80), Vector2(0.44, 0.975), Vector2(0.26, 0.98), Vector2(0.235, 0.95), Vector2(0.22, 0.74), Vector2(0.0, 0.70)])
		var k := u * (line.size() - 1)
		var i := mini(int(k), line.size() - 2)
		var p := line[i].cubic_interpolate(line[i + 1], line[maxi(i - 1, 0)], line[mini(i + 2, line.size() - 1)], k - i)
		var around := TAU * v
		var three := 1.0 + 0.045 * cos(around * 3.0)
		return Vector3(cos(around) * p.x * three, p.y, -sin(around) * p.x * three))
	var nut := _part(husk, at, Materials.shader("coconut"))
	nut.rotation = Vector3(0.05, 0.4, 0.06)
	var straw := StandardMaterial3D.new()
	straw.albedo_color = Color(0.72, 0.06, 0.07)
	straw.roughness = 0.4
	var tube := _part(MeshLab.lathe(PackedVector2Array([Vector2(0.036, 0.0), Vector2(0.036, 0.9)]), 18, 2), at + Vector3(0.05, 0.72, 0.02), straw)
	tube.rotation = Vector3(0.22, 0, -0.34)


func _shells_washed_up() -> void:
	# A spire wound round itself, and a fan.
	var spire := MeshLab.surface(150, 22, func(u: float, v: float) -> Vector3:
		var wind := TAU * 5.0 * u
		var big := pow(u, 1.25)
		var tube := 0.13 * big
		var around := TAU * v
		var out := 0.125 * big + cos(around) * tube
		return Vector3(cos(wind) * out, 0.62 * (1.0 - u) + sin(around) * tube * 1.15, -sin(wind) * out), true, true)
	var fan := MeshLab.surface(26, 88, func(u: float, v: float) -> Vector3:
		var a := (v - 0.5) * 2.35
		var rib := 1.0 + 0.045 * cos(v * TAU * 11.0) * u
		var r := 0.42 * u * rib
		return Vector3(sin(a) * r, 0.13 * sin(PI * minf(u * 0.96, 1.0)) * rib + 0.012, cos(a) * r), false, true)
	var looks: Array[ShaderMaterial] = [
		Materials.shader("shell"),
		Materials.shader("shell", {"pale": Color(0.90, 0.70, 0.62), "mark": Color(0.70, 0.32, 0.30)}),
		Materials.shader("shell", {"pale": Color(0.88, 0.84, 0.76), "mark": Color(0.42, 0.30, 0.24)})]
	for spot in [
		[0, Vector3(6.3, 0.10, -3.1), Vector3(1.45, 0.5, 0.2), 1.35, 0], [1, Vector3(6.95, 0, -2.55), Vector3(0.05, 0.6, 0), 1.1, 1],
		[1, Vector3(5.75, 0, -3.75), Vector3(0.05, 2.4, 0), 0.9, 2], [0, Vector3(-4.75, 0.09, 3.75), Vector3(1.5, 2.2, 0.1), 1.05, 2],
		[1, Vector3(-4.15, 0, 4.15), Vector3(0, -0.7, 0), 1.15, 1], [1, Vector3(3.55, 0, 2.65), Vector3(0, 0.9, 0), 0.7, 0],
		[1, Vector3(4.05, 0, 2.35), Vector3(0, -1.4, 0), 0.5, 2], [1, Vector3(1.8, 0, -7.0), Vector3(0, 0.3, 0), 0.9, 1], [1, Vector3(-2.6, 0, -6.7), Vector3(0, 1.8, 0), 0.8, 2]]:
		var part := _part(spire if spot[0] == 0 else fan, spot[1], looks[spot[4]])
		part.rotation = spot[2]
		part.scale = Vector3.ONE * float(spot[3])


func _fallen_leaf() -> void:
	var leaf := MeshLab.surface(40, 10, func(u: float, v: float) -> Vector3:
		var side := (v - 0.5) * 2.0
		return Vector3(u * 6.0, 0.05 + 0.10 * absf(side) + 0.05 * sin(u * 9.0), side * 0.95 + 0.5 * u * u), false, false)
	var part := _part(leaf, Vector3(-10.4, 0, 3.4), Materials.shader("palm", {"dry": 1.0}))
	part.rotation.y = 0.35


func _build_dust() -> void:
	pass  # nothing hangs in the sea air
