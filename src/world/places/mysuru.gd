extends Place
## A hall in the Mysuru palace: a board inlaid in rosewood, under a ceiling of
## stained glass, with silk, jasmine and a plate of Mysore pak to hand.


func _init() -> void:
	sun_from = Vector3(-0.46, 0.86, -0.34)
	ink = Color(0.80, 0.72, 0.58, 0.88)
	accent = Color(1.0, 0.68, 0.06)


func _sky_look() -> ShaderMaterial:
	return Materials.shader("room_sky", {"window_dir": sun_from, "window_light": 0.12})


func _adjust(e: Environment) -> void:
	e.ambient_light_energy = 0.85 if rich else 3.6
	e.glow_intensity = 0.30
	if plain:
		e.ambient_light_color = Color(1.0, 0.80, 0.60)
	e.volumetric_fog_density = 0.008


## A little light from the garden. The ceiling does the rest.
func _adjust_sun() -> void:
	sun.light_color = Color(1.0, 0.86, 0.68)
	sun.light_energy = 0.55
	sun.light_volumetric_fog_energy = 0.3
	sun.light_specular = 0.0
	_picture_light("light_mysuru", Vector3(0.0, 0, 0.0), 12.4, Color(1.0, 0.88, 0.70), 6.0)


func _shade() -> void:
	pass


func _floor_look() -> ShaderMaterial:
	return Materials.shader("rosewood")


func _furnish() -> void:
	_backdrop("palace_view", Vector3(0, 0, -11.5), Vector2(110, 15))
	for x in [-6.6, 7.6]:
		var pillar := _part(MeshLab.lathe(PackedVector2Array([
			Vector2(0.92, 0), Vector2(0.92, 0.30), Vector2(0.80, 0.40), Vector2(0.62, 0.52), Vector2(0.70, 0.80), Vector2(0.56, 1.08),
			Vector2(0.44, 1.22), Vector2(0.54, 1.40), Vector2(0.42, 1.52), Vector2(0.41, 2.40), Vector2(0.52, 2.55), Vector2(0.38, 2.70),
			Vector2(0.35, 5.40), Vector2(0.48, 5.60), Vector2(0.38, 5.80), Vector2(0.50, 6.40), Vector2(0.85, 7.0), Vector2(0.95, 7.3),
			Vector2(0.95, 9.0)]), 108), Vector3(x, 0, -8.2), Materials.shader("palace_pillar"))
		pillar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lamp(Vector3(-4.9, 0, -3.6))
	_sweets(Vector3(6.35, 0, -3.05))
	_silk()
	_jasmine([Vector3(-4.6, 0.10, 3.15), Vector3(-4.15, 0.10, 3.75), Vector3(-4.40, 0.10, 4.35), Vector3(-5.05, 0.10, 4.45), Vector3(-5.45, 0.10, 3.95)], 200)


## A tall brass lamp with five wicks.
func _lamp(at: Vector3) -> void:
	var brass := Materials.shader("brass")
	_part(MeshLab.lathe(PackedVector2Array([
		Vector2(0, 0.0), Vector2(0.66, 0.0), Vector2(0.70, 0.06), Vector2(0.62, 0.14), Vector2(0.30, 0.24), Vector2(0.15, 0.36),
		Vector2(0.24, 0.48), Vector2(0.12, 0.60), Vector2(0.10, 0.92), Vector2(0.20, 1.02), Vector2(0.10, 1.12), Vector2(0.09, 1.52),
		Vector2(0.18, 1.62), Vector2(0.12, 1.70), Vector2(0.30, 1.76), Vector2(0.52, 1.88), Vector2(0.55, 1.93), Vector2(0.48, 1.90),
		Vector2(0.30, 1.83), Vector2(0.10, 1.84), Vector2(0.08, 1.98), Vector2(0.14, 2.10), Vector2(0.06, 2.24), Vector2(0.09, 2.34),
		Vector2(0.0, 2.52)]), 96), at, brass)
	for i in 5:
		var turn := TAU * i / 5.0 + 0.3
		var spot := at + Vector3(cos(turn) * 0.47, 1.93, sin(turn) * 0.47)
		if i == 0:
			_flame(spot, 0.26, 1.6, 4.5)
		else:
			_flame(spot, 0.26, 0.0, 0.1).visible = false


func _sweets(at: Vector3) -> void:
	_part(MeshLab.lathe(PackedVector2Array([
		Vector2(0, 0.05), Vector2(0.70, 0.05), Vector2(0.88, 0.09), Vector2(1.02, 0.20), Vector2(1.05, 0.21), Vector2(1.03, 0.17),
		Vector2(0.90, 0.04), Vector2(0.72, 0.0), Vector2(0, 0.0)]), 120), at, Materials.shader("brass"))
	var look := Materials.shader("mysore_pak")
	var spots := [Vector3(-0.36, 0, 0.20), Vector3(0.10, 0, 0.36), Vector3(0.42, 0, -0.02), Vector3(-0.10, 0, -0.26), Vector3(-0.50, 0, -0.18), Vector3(0.02, 1, 0.06), Vector3(0.34, 0, -0.44)]
	for i in spots.size():
		var piece := _part(BoxMesh.new(), at + Vector3(spots[i].x, 0.17 + spots[i].y * 0.235, spots[i].z), look)
		piece.mesh.size = Vector3(0.42, 0.23, 0.30)
		piece.rotation.y = 0.3 + i * 0.9


## The end of a sari, laid down in soft folds.
func _silk() -> void:
	var cloth := MeshLab.surface(90, 60, func(u: float, v: float) -> Vector3:
		var x := (v - 0.5) * 3.4
		var z := (u - 0.5) * 11.0
		var fold := 0.10 * pow(absf(sin(x * 2.7 + sin(z * 0.45) * 0.9)), 1.6) + 0.03 * sin(z * 1.3 + x)
		return Vector3(x + 0.25 * sin(z * 0.4), 0.04 + maxf(fold, 0.0), z), false, false)
	var silk := _part(cloth, Vector3(-8.0, 0, 0.8), Materials.shader("silk"))
	silk.rotation.y = 0.16
