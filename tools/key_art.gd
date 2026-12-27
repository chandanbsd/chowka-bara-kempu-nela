extends SceneTree
## Cover art for the stores, rendered from the game's own room and pieces.
##   godot --path . --script tools/key_art.gd -- <out.png|jpg> <WxH> <wide|tall|square|header|search> [title]
## `header` and `search` are for the App Store, which may crop all but the middle.

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var size := Vector2i(int(args[1].get_slice("x", 0)), int(args[1].get_slice("x", 1)))
	var shape := args[2]
	root.borderless = true
	root.position = Vector2i.ZERO
	root.size = size
	root.content_scale_size = Vector2i.ZERO
	root.msaa_3d = Viewport.MSAA_4X
	process_frame.connect(_draw_unseen)
	await _frames(4)
	root.content_scale_factor = 1.0
	var room := Room.new()
	root.add_child(room)
	room.sun.directional_shadow_max_distance = 16.0
	_pieces()
	_shells(shape)
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.current = true
	match shape:
		"wide":
			camera.fov = 33
			camera.look_at_from_position(Vector3(2.0, 2.55, 6.6), Vector3(0.55, 0.45, 0.4))
		"tall":
			camera.fov = 47
			camera.look_at_from_position(Vector3(1.0, 4.6, 7.2), Vector3(0.35, 1.0, 0.6))
		"square":
			camera.fov = 40
			camera.look_at_from_position(Vector3(1.2, 3.7, 6.8), Vector3(0.45, 0.75, 0.6))
		"header":
			camera.fov = 27
			camera.look_at_from_position(Vector3(0.9, 2.9, 8.3), Vector3(0.0, 0.62, 0.3))
		"search":
			camera.fov = 41
			camera.look_at_from_position(Vector3(1.6, 5.4, 7.5), Vector3(0.52, 0.25, 0.42))
	var soft := CameraAttributesPractical.new()
	soft.dof_blur_far_enabled = true
	soft.dof_blur_far_distance = 9.5
	soft.dof_blur_far_transition = 6.0
	soft.dof_blur_amount = 0.05
	camera.attributes = soft
	if "title" in args:
		_title(size, shape)
	await _frames(45)
	await RenderingServer.frame_post_draw
	var picture := root.get_texture().get_image()
	if picture.get_size() != size:
		push_error("came out as %s, not %s" % [picture.get_size(), size])
	picture.convert(Image.FORMAT_RGB8)
	if args[0].ends_with(".png"):
		picture.save_png(args[0])
	else:
		picture.save_jpg(args[0], 0.94)
	quit()


## Nothing is drawn while other windows cover this one, so draw it here.
func _draw_unseen() -> void:
	if not DisplayServer.window_can_draw():
		RenderingServer.force_draw(false, root.get_process_delta_time())


func _frames(count: int) -> void:
	for i in count:
		await process_frame


## A game under way.
func _pieces() -> void:
	var path := BoardPath.new(5)
	var lift: Array = BoardView.LIFT
	var places := [[0, 5, 10, 19], [0, 3, 21, 9], [0, 13, 6, 22], [0, 2, 18, 15]]
	var taken := {}
	for seat in 4:
		for i in 4:
			# One to a square, so that every piece can be seen.
			var index: int = places[seat][i]
			while taken.has(path.cell_at(seat, index)):
				index = (index + 1) % 24
			taken[path.cell_at(seat, index)] = true
			var cell: Vector2i = path.cell_at(seat, index) - path.centre
			var piece := MeshInstance3D.new()
			piece.mesh = Materials.piece_mesh(seat, i)
			piece.material_override = Materials.piece(seat, i)
			piece.position = Vector3(cell.x, lift[seat], cell.y)
			piece.rotation.y = seat * 1.1 + i * 1.7
			root.add_child(piece)


## Four shells tumbling out of the sunlight towards the viewer.
func _shells(shape: String) -> void:
	var places := {
		"wide": [Vector3(2.42, 1.02, 3.0), Vector3(2.05, 1.95, 1.7), Vector3(3.0, 1.62, 1.9), Vector3(1.22, 0.62, 3.75)],
		"tall": [Vector3(1.05, 1.00, 4.0), Vector3(-0.30, 1.85, 2.9), Vector3(1.45, 2.25, 2.3), Vector3(-0.35, 0.60, 4.3)],
		"square": [Vector3(1.70, 0.95, 3.6), Vector3(0.30, 1.55, 2.7), Vector3(2.05, 1.95, 2.1), Vector3(0.25, 0.55, 4.1)],
		"header": [Vector3(-1.00, 0.92, 1.8), Vector3(-0.28, 1.27, 1.5), Vector3(1.20, 1.17, 1.6), Vector3(0.47, 0.84, 2.0)],
		"search": [Vector3(2.58, 0.80, 1.95), Vector3(2.42, 0.95, -0.52), Vector3(2.68, 1.00, 0.70), Vector3(1.02, 0.80, 2.22)],
	}[shape] as Array
	# Which way each looks, how far it is tipped, and how it lies. Tipped by
	# about -2, a shell shows its mouth; by 0.9, its back.
	var turns := [Vector3(-0.35, -2.05, 0.75), Vector3(0.45, -1.80, -0.55), Vector3(-0.2, 0.90, 0.5), Vector3(0.3, -2.25, -0.25)]
	for i in 4:
		var shell := MeshInstance3D.new()
		shell.mesh = Materials.mesh("cowrie")
		shell.material_override = Materials.cowrie(i)
		shell.position = places[i]
		if shape in ["header", "search"]:
			# Seen from this far, the shadow a shell throws on itself shows as rings.
			shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var turn: Vector3 = turns[i]
		shell.basis = (Basis(Vector3.UP, turn.x) * Basis(Vector3.RIGHT, turn.y) * Basis(Vector3.UP, turn.z)).scaled(Vector3.ONE * 0.80)
		root.add_child(shell)


func _title(size: Vector2i, shape: String) -> void:
	var layer := CanvasLayer.new()
	root.add_child(layer)
	var fade := Gradient.new()
	fade.colors = [Color(0.07, 0.015, 0.008, 0.80), Color(0.07, 0.015, 0.008, 0.45), Color(0.07, 0.015, 0.008, 0.0)]
	fade.offsets = [0.0, 0.4, 1.0]
	var shade := TextureRect.new()
	shade.texture = GradientTexture2D.new()
	shade.texture.gradient = fade
	shade.texture.fill_to = Vector2(0.72, 0) if shape == "wide" else Vector2(0, 0.55)
	shade.size = size
	layer.add_child(shade)
	var words := [[Words.TEXT.title[0], 1.0, Look.CREAM], [Words.TEXT.title[1], 0.60, Look.CREAM], [Words.TEXT.subtitle[0], 0.36, Look.TURMERIC]]
	var font := Look.title_font()
	var big: float = {"wide": size.x * 0.095, "tall": size.x * 0.158, "square": size.x * 0.145}[shape]
	var y: float = size.y * {"wide": 0.24, "tall": 0.055, "square": 0.05}[shape]
	for line in words:
		var label := Label.new()
		label.text = line[0]
		label.add_theme_font_override("font", font)
		label.add_theme_font_size_override("font_size", int(big * line[1]))
		label.add_theme_color_override("font_color", line[2])
		label.add_theme_color_override("font_shadow_color", Color(0.05, 0.01, 0, 0.5))
		label.add_theme_constant_override("shadow_offset_x", 0)
		label.add_theme_constant_override("shadow_offset_y", int(big * 0.04))
		layer.add_child(label)
		label.reset_size()
		label.position = Vector2(size.x * 0.065 if shape == "wide" else (size.x - label.size.x) / 2, y)
		y += label.size.y * 0.92
