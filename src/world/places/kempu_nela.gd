extends Place
## A corner of an old Karnataka house in the late afternoon: polished red
## floor, sun through a barred window, and a few things left lying about.


func _furnish() -> void:
	_build_background()
	_build_props()


func _build_background() -> void:
	# Seen only in the low opening view: a lime-washed wall with a dark skirting,
	# and one of the carved wooden pillars that hold up the courtyard roof.
	var wall := _part(BoxMesh.new(), Vector3(0, 7, -11.5), Materials.shader("limewash"))
	wall.mesh.size = Vector3(110, 14, 0.4)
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
	_jasmine([Vector3(-4.35, 0.10, 2.95), Vector3(-3.85, 0.10, 3.55), Vector3(-4.10, 0.10, 4.15), Vector3(-4.75, 0.10, 4.25), Vector3(-5.15, 0.10, 3.75), Vector3(-5.05, 0.10, 3.25)], 230)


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
