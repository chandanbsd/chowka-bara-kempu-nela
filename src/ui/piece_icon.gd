class_name PieceIcon
extends SubViewportContainer
## A small live picture of one player's piece.


func _init(seat: int, side := 58) -> void:
	custom_minimum_size = Vector2(side, side)
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var view := SubViewport.new()
	view.own_world_3d = true
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(view)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color(0, 0, 0, 0)
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	world.environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	world.environment.sky = Sky.new()
	var sky := ShaderMaterial.new()
	sky.shader = load("res://shaders/room_sky.gdshader")
	world.environment.sky.sky_material = sky
	world.environment.ambient_light_energy = 1.4
	view.add_child(world)
	var light := DirectionalLight3D.new()
	light.rotation = Vector3(-0.9, -0.7, 0)
	light.light_energy = 2.2
	light.light_color = Color(1.0, 0.92, 0.80)
	view.add_child(light)
	var piece := MeshInstance3D.new()
	piece.mesh = Materials.piece_mesh(seat, 0)
	piece.material_override = Materials.piece(seat, 0)
	piece.rotation.y = 0.5
	view.add_child(piece)
	var eye := Camera3D.new()
	eye.fov = 26
	view.add_child(eye)
	eye.look_at_from_position(Vector3(0, 0.92, 0.62), Vector3.ZERO)
