extends Node3D
## Close-up of every object, for judging shapes and materials.

func _ready() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	e.sky = Sky.new()
	var sky := ShaderMaterial.new()
	sky.shader = load("res://shaders/room_sky.gdshader")
	e.sky.sky_material = sky
	e.ambient_light_sky_contribution = 1.0
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.ssao_enabled = true
	e.ssao_radius = 0.3
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.look_at_from_position(Vector3(-0.62, 0.6, -0.6), Vector3.ZERO)
	sun.light_energy = 2.6
	sun.light_color = Color(1.0, 0.86, 0.66)
	sun.shadow_enabled = true
	sun.light_angular_distance = 0.8
	add_child(sun)
	var ground := MeshInstance3D.new()
	ground.mesh = PlaneMesh.new()
	ground.mesh.size = Vector2(20, 20)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.40, 0.10, 0.06)
	gm.roughness = 0.35
	ground.material_override = gm
	add_child(ground)
	for i in 4:
		var shell := MeshInstance3D.new()
		shell.mesh = Materials.mesh("cowrie")
		shell.material_override = Materials.cowrie(i)
		shell.position = Vector3(-1.35 + i * 0.9, 0.225 * 0.8, -0.45)
		shell.scale = Vector3.ONE * 0.8
		shell.rotation = Vector3(PI if i % 2 == 1 else 0.0, 0.5 - i * 0.5, 0)
		add_child(shell)
	for seat in 4:
		for k in 2:
			var piece := MeshInstance3D.new()
			piece.mesh = Materials.piece_mesh(seat, k)
			piece.material_override = Materials.piece(seat, k)
			piece.position = Vector3(-1.45 + seat * 0.92 + k * 0.42, [0.085, 0.05, 0.036, 0.11][seat], 0.42 + k * 0.12)
			piece.rotation.y = k * 1.3 + seat
			add_child(piece)
	var cam := Camera3D.new()
	add_child(cam)
	cam.look_at_from_position(Vector3(0, 2.5, 2.2), Vector3(0, 0, 0.0))
	cam.fov = 42
