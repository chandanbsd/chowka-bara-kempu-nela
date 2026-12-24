extends SceneTree
## Makes the meshes and textures the game loads. Needs a window for the GPU:
##   godot --path . --script tools/bake.gd [-- light]
## With `light`, only the pictures that windows throw on the floor.

const CHALK_SIZE := 2048


func _initialize() -> void:
	_bake.call_deferred()


func _bake() -> void:
	var t := Time.get_ticks_msec()
	if "light" in OS.get_cmdline_user_args():
		await _bake_light("glass_bake", "light_mysuru")
		await _bake_light("jali_bake", "light_bidar", 512)
		quit()
		return
	_save("cowrie", MeshLab.cowrie())
	_save("button", MeshLab.button())
	for i in 4:
		_save("tamarind_%d" % i, MeshLab.tamarind(i))
		_save("pebble_%d" % i, MeshLab.pebble(i))
		_save("bangle_%d" % i, MeshLab.bangle(i))
	print("meshes ", Time.get_ticks_msec() - t, " ms")
	_bake_noise()
	for board_size in [5, 7]:
		await _bake_chalk(board_size)
	await _bake_light("glass_bake", "light_mysuru")
	await _bake_light("jali_bake", "light_bidar", 512)
	print("done ", Time.get_ticks_msec() - t, " ms")
	quit()


func _save(name: String, mesh: ArrayMesh) -> void:
	ResourceSaver.save(mesh, "res://assets/meshes/%s.res" % name, ResourceSaver.FLAG_COMPRESS)


## One tiling texture: r = soft mottling, g = fine grain, b = crack edges, a = streaks.
func _bake_noise() -> void:
	var size := 1024
	var layers: Array[PackedByteArray] = []
	for spec in [[1, 0.006, 5], [2, 0.32, 2], [3, 0.008, 1], [4, 0.03, 4]]:
		var n := FastNoiseLite.new()
		n.seed = spec[0]
		n.frequency = spec[1]
		n.fractal_octaves = spec[2]
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		if spec[0] == 3:
			n.noise_type = FastNoiseLite.TYPE_CELLULAR
			n.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
			n.fractal_type = FastNoiseLite.FRACTAL_NONE
			n.domain_warp_enabled = true
			n.domain_warp_amplitude = 40.0
			n.domain_warp_frequency = 0.012
		var image := n.get_seamless_image(size, size, false, false, 0.12, true)
		image.convert(Image.FORMAT_L8)
		layers.append(image.get_data())
	var out := PackedByteArray()
	out.resize(size * size * 4)
	for i in size * size:
		for c in 4:
			out[i * 4 + c] = layers[c][i]
	Image.create_from_data(size, size, false, Image.FORMAT_RGBA8, out).save_png("res://assets/textures/noise_pack.png")


func _bake_chalk(board_size: int) -> void:
	var half := board_size / 2.0
	var strokes: Array[Vector4] = []
	for i in board_size + 1:
		var at := i - half
		var rng := hash(i * 7 + board_size)
		var over := 0.05 + 0.10 * (rng % 100) / 100.0
		strokes.append(Vector4(-half - over, at, half + over * 0.6, at))
		strokes.append(Vector4(at, -half - over * 0.7, at, half + over))
	# The frame is gone over twice, the way you do to make it stand out.
	for e in [-half, half]:
		strokes.append(Vector4(half + 0.06, e + 0.025, -half - 0.04, e - 0.02))
		strokes.append(Vector4(e - 0.02, half + 0.05, e + 0.025, -half - 0.06))
	var path := BoardPath.new(board_size)
	for cell in path.homes + [path.centre]:
		var c := Vector2(cell.x - half + 0.5, cell.y - half + 0.5)
		strokes.append(Vector4(c.x - 0.42, c.y - 0.42, c.x + 0.43, c.y + 0.41))
		strokes.append(Vector4(c.x + 0.42, c.y - 0.43, c.x - 0.41, c.y + 0.42))
	var padded := PackedVector4Array(strokes)
	padded.resize(80)
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/chalk_bake.gdshader")
	material.set_shader_parameter("extent", board_size + 3.4)
	material.set_shader_parameter("count", strokes.size())
	material.set_shader_parameter("strokes", padded)
	material.set_shader_parameter("corner_at", half + 0.85)
	var image := await _paint(material, CHALK_SIZE)
	image.save_png("res://assets/textures/chalk_%d.png" % board_size)


## What a window throws on the floor: the picture a light shines through.
func _bake_light(shader: String, name: String, size := 320) -> void:
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/%s.gdshader" % shader)
	var image := await _paint(material, 1024)
	# Light from far away is never sharp by the time it reaches the floor.
	image.resize(size, size, Image.INTERPOLATE_LANCZOS)
	image.save_png("res://assets/textures/%s.png" % name)


func _paint(material: ShaderMaterial, size: int) -> Image:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(size, size)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var rect := ColorRect.new()
	rect.size = Vector2(size, size)
	rect.material = material
	viewport.add_child(rect)
	root.add_child(viewport)
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	viewport.queue_free()
	return image
