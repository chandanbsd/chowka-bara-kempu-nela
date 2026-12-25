extends "res://tools/store_pictures.gd"
## The App Store's pictures: the running game filling the whole picture, with a
## few words in its own light. English, or Kannada with `kn`.
##   godot --path . --rendering-method mobile --script tools/app_store_pictures.gd -- <folder> <WxH> <phone|tablet|desktop> [kn] [plain] [only=hero,bidar]
## `plain` leaves the words out. tools/store_assets.py runs this for each device.

## A small line, then the large ones. English, then Kannada.
const WORDS := {
	"hero": [["ಚೌಕಾಬಾರ", "The cowrie-shell game\nof Karnataka"], ["Chowka Bara", "ಕರ್ನಾಟಕದ\nಕವಡೆ ಆಟ"]],
	"throw": [["", "Shake the shells,\nthen let go"], ["", "ಕವಡೆ ಕುಲುಕಿ,\nಬಿಟ್ಟು ಎಸೆಯಿರಿ"]],
	"hampi": [["Hampi", "Carved into\na temple floor"], ["ಹಂಪಿ", "ಗುಡಿಯ ಕಲ್ಲು\nನೆಲದ ಮೇಲೆ"]],
	"mysuru": [["Mysuru", "Under the palace’s\nstained glass"], ["ಮೈಸೂರು", "ಅರಮನೆಯ ಬಣ್ಣದ\nಬೆಳಕಿನಲ್ಲಿ"]],
	"karavali": [["Karavali", "Drawn in the sand\nby the sea"], ["ಕರಾವಳಿ", "ಕಡಲ ತೀರದ\nಮರಳಿನ ಮೇಲೆ"]],
	"bidar": [["Bidar", "Silver by lamplight\nand moonlight"], ["ಬೀದರ್", "ಬೆಳದಿಂಗಳಲ್ಲಿ\nಬಿದ್ರಿ ಬೆಳ್ಳಿ"]],
	"kadi": [["", "Land on a rival,\nsend them home"], ["", "ಎದುರಾಳಿಯ ಕಾಯಿ\nಕಡಿದು ಮನೆಗೆ ಕಳಿಸಿ"]],
	"learn": [["", "New to it?\nLearn by playing"], ["", "ಆಟ ಹೊಸದೇ?\nಆಡುತ್ತಾ ಕಲಿಯಿರಿ"]],
	"friends": [["", "Play with friends,\nnear or far"], ["", "ಹತ್ತಿರವಿರಲಿ, ದೂರವಿರಲಿ,\nಗೆಳೆಯರ ಜೊತೆ ಆಡಿ"]],
	"win": [["", "Bring all four home\nto win"], ["", "ನಾಲ್ಕೂ ಕಾಯಿ ನಡುಮನೆಗೆ,\nಗೆಲುವು ನಿಮ್ಮದು"]],
}
## Where to look from, what at, and how wide: upright (its height), then lying
## down (its width). The last is the colour of the shade behind the words.
const VIEWS := {
	"hero": [[Vector3(0.9, 6.3, 9.0), Vector3(0.12, 0.75, -0.35), 50.0], [Vector3(2.0, 3.3, 8.2), Vector3(0.35, 1.05, 0.0), 58.0], Color(0.11, 0.022, 0.012)],
	"hampi": [[Vector3(-0.5, 4.0, 10.2), Vector3(0.05, 2.0, -1.0), 50.0], [Vector3(1.6, 3.4, 8.8), Vector3(0.55, 1.35, -0.6), 58.0], Color(0.15, 0.055, 0.06)],
	"mysuru": [[Vector3(1.2, 4.1, 10.2), Vector3(0.0, 2.0, -1.0), 50.0], [Vector3(1.9, 3.5, 8.8), Vector3(0.35, 1.45, -0.6), 58.0], Color(0.012, 0.075, 0.085)],
	"karavali": [[Vector3(1.6, 4.1, 10.2), Vector3(0.0, 2.0, -1.0), 50.0], [Vector3(2.2, 3.6, 9.0), Vector3(0.62, 1.35, -0.6), 58.0], Color(0.012, 0.13, 0.20)],
	"bidar": [[Vector3(0.3, 4.1, 10.2), Vector3(0.75, 2.0, -1.0), 50.0], [Vector3(1.9, 3.5, 8.8), Vector3(0.35, 1.45, -0.6), 58.0], Color(0.010, 0.020, 0.075)],
}
## The hero's shells, just let go: where each is and how it is turned.
const FALLING := [
	[Vector3(-0.75, 2.75, -0.6), Vector3(-0.35, -2.05, 0.75)], [Vector3(0.75, 2.60, 0.0), Vector3(0.45, -1.80, -0.55)],
	[Vector3(1.30, 1.35, 1.2), Vector3(-0.2, 0.90, 0.5)], [Vector3(-0.35, 1.45, 2.0), Vector3(0.3, -2.25, -0.25)]]
## The same four for a wide picture, clear of the words.
const FALLING_WIDE := [Vector3(1.75, 2.75, -0.5), Vector3(2.75, 2.15, 0.2), Vector3(2.70, 1.10, 1.3), Vector3(1.05, 1.00, 1.7)]
## These have their words in one line along the top of a wide picture. The others
## have them in the corner.
const ALONG := ["throw", "win", "learn", "friends"]

const SHADE := Color(0.11, 0.022, 0.012)

var layer: CanvasLayer


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0]
	size = Vector2i(int(args[1].get_slice("x", 0)), int(args[1].get_slice("x", 1)))
	kind = args[2]
	var only := WORDS.keys()
	for arg in args:
		if arg.begins_with("only="):
			only = Array(arg.trim_prefix("only=").split(","))
	await _open()
	Words.language = "kn" if "kn" in args else "en"
	stage.scaling_3d_scale = 1.5
	for name: String in WORDS:
		number += 1
		if name not in only:
			continue
		if name in VIEWS:
			await _scene(name)
		else:
			await call("_" + name)
		if "plain" not in args:
			_write(name, WORDS[name][1 if "kn" in args else 0], VIEWS[name][2] if name in VIEWS else SHADE)
		await _frames(3)
		if not await _save("%02d-%s" % [number, name], false):
			return
		if layer:
			layer.queue_free()
			layer = null
		game.camera.keep_aspect = Camera3D.KEEP_HEIGHT
		game.set_process(true)
		game.hud.visible = true
		game.camera.v_offset = 0.0
		game.shells.position = Vector3.ZERO
	_close()


## A game under way, seen from low down with the place around it, as the title
## shows an unfinished one.
func _scene(name: String) -> void:
	await _go_to("kempu_nela" if name == "hero" else name)
	var big := name == "karavali"
	if big:
		await _table([[5, 13, 22, 0, 31, 40], [7, 2, 0, 18, 28, 44], [3, 17, 30, 9, 48, 0], [0, 9, 2, 25, 35, 13]], [true, true, true, true], 0, [], 7)
	else:
		await _table([[14, 19, 5, 2], [7, 0, 12, 17], [3, 11, 24, 6], [1, 9, 4, 21]], [true, true, true, false], 0, [])
	game.board.hide_names()
	game.hud.visible = false
	game.set_process(false)
	var tall := size.y > size.x
	var view: Array = VIEWS[name][0 if tall else 1]
	var look: Vector3 = view[1]
	if not tall and size.x < size.y * 1.5:
		look.y += 0.30  # an iPad has more height to fill
	game.room.sun.directional_shadow_max_distance = 60.0 if game.room.place.rich else 34.0
	game.room.sun.shadow_blur = game.room.place.far_blur
	game.camera.keep_aspect = Camera3D.KEEP_HEIGHT if tall else Camera3D.KEEP_WIDTH
	game.camera.fov = view[2]
	game.camera.look_at_from_position(view[0], look)
	# Upright, the shells lie in front of the board, in the middle of the picture.
	var eye: Vector3 = view[0]
	var along := lerpf(eye.x, look.x, (eye.z - 4.0) / (eye.z - look.z))
	game.shells.set_area(Rect2(along - 1.5, 3.2, 3.0, 1.6) if tall else Rect2(2.9, -0.4, 2.4, 2.6))
	game.shells.lie_down()
	if name == "hero":
		for i in 4:
			var turn: Vector3 = FALLING[i][1]
			game.shells._place(i, Transform3D(Basis(Vector3.UP, turn.x) * Basis(Vector3.RIGHT, turn.y) * Basis(Vector3.UP, turn.z), FALLING[i][0] if tall else FALLING_WIDE[i]))
	await _frames(24)


## The real screens, moved down a little to leave room for the words.
func _screen(place: String) -> void:
	await _go_to(place)
	game.hud._menu.visible = false
	game._resized()
	if size.y > size.x:
		game.camera.v_offset = 1.15
	else:
		game._play_pose.origin += game._play_pose.basis.z * 1.7
		game.camera.v_offset = 0.62


func _throw() -> void:
	await _screen("kempu_nela")
	await _table([[6, 12, 0, 0], [3, 0, 10, 0], [9, 0, 0, 5], [0, 2, 13, 0]], [false, true, false, false], 0, [])
	var near := 0.0
	var far := 99.0
	# Upright, all four have to fit between the board and the word.
	while far - near > (1.15 if size.y > size.x else 99.0) or far == 99.0:
		game.shells.grab()
		await _frames(30)
		game.shells.let_go(4)
		await game.shells.landed
		near = game.shells._shells.map(func(shell: Node3D) -> float: return shell.position.z).min()
		far = game.shells._shells.map(func(shell: Node3D) -> float: return shell.position.z).max()
	game.set_process(false)
	if size.y > size.x:
		game.hud.shout_at.y = stage.get_visible_rect().size.y * 0.915
		game.shells.position.z = 5.0 - far
	game.hud.shout(Words.say("chowka"), 120, Look.TURMERIC, 3.0)
	await create_timer(0.6).timeout


## Down among the pieces, as a seed lands on a button and sends it flying home.
func _kadi() -> void:
	await _screen("mysuru")
	game.camera.v_offset = 0.0
	await _table([[0, 13, 18, 4], [6, 3, 21, 14], [1, 10, 23, 17], [12, 2, 4, 20]], [false, true, true, true], 0, [1])
	var target: Vector2i = game.state.path.cell_at(0, 1)
	for index in 16:
		if game.state.path.cell_at(2, index) == target:
			game.state.positions[2][0] = index
	game.board.show_game(game.state)
	game.board.hide_names()
	game.shells.set_area(Rect2(-40, 0, 1, 1))
	game.shells.lie_down()
	game.set_process(false)
	var tall := size.y > size.x
	game.room.sun.directional_shadow_max_distance = 60.0 if game.room.place.rich else 34.0
	game.room.sun.shadow_blur = game.room.place.far_blur
	game.camera.keep_aspect = Camera3D.KEEP_HEIGHT if tall else Camera3D.KEEP_WIDTH
	game.camera.fov = 52.0 if tall else 58.0
	if tall:
		game.camera.look_at_from_position(Vector3(1.65, 1.85, 5.4), Vector3(0.78, 1.02, 0.5))
	else:
		game.camera.look_at_from_position(Vector3(1.9, 1.85, 5.6), Vector3(0.35, 0.72, 0.5))
	await _frames(3)
	var events := game.state.apply_move(0, 1)
	await game.board.walk(events[0])
	await create_timer(0.3).timeout  # until every piece lies still
	# A moment into its way home, turning over, as BoardView.send_home() moves it.
	var button: MeshInstance3D = game.board._pieces[2][0]
	var home := game.board.at(game.state.path.homes[2])
	button.position = game.board.at(target).lerp(home, 0.20) + Vector3(0, 1.7 * 4.0 * 0.20 * 0.80, 0)
	button.rotation = Vector3(1.05, 0.25, 0)
	button.scale = Vector3.ONE
	await _frames(8)


func _learn() -> void:
	await _screen("kempu_nela")
	await super()
	# The guide goes under the words.
	if size.y > size.x:
		game.camera.v_offset = 1.86
		game.shells.position.z -= 0.85
		game.hud._coach.position.y = stage.get_visible_rect().size.y * 0.198
	else:
		game._play_pose.origin += game._play_pose.basis.z * 1.7
		game.camera.v_offset = 0.62
		game.hud._coach.position.y = stage.get_visible_rect().size.y * 0.150
	await _frames(3)


func _friends() -> void:
	await super()
	game.hud._menu.visible = true
	game.camera.v_offset = 0.0


func _win() -> void:
	await _screen("bidar")
	await _table([[24, 24, 24, 24], [20, 9, 14, 0], [24, 18, 6, 11], [24, 12, 21, 3]], [true, true, true, true], 0, [])
	game.state.phase = GameState.Phase.OVER
	game.state.winner = 0
	game.board.refresh_names()
	game.hud.hint("")
	game.room.shower_petals()
	game.hud.shout(Words.say("win", Words.say("seat_0")), 84, Look.TURMERIC, 5.0, not game._tall())
	await create_timer(2.6).timeout


## A few words in the light of the place, over a shade that lets them be read.
func _write(name: String, words: Array, tint: Color) -> void:
	layer = CanvasLayer.new()
	layer.layer = 40
	root.add_child(layer)
	var full := Vector2(size) / stage.content_scale_factor
	var tall := size.y > size.x
	var along := tall or name in ALONG
	var large := full.x * 0.086 if tall else full.y * (0.066 if along else 0.080)
	var column: VBoxContainer
	# A soft glow of the shade's colour behind the letters: the words themselves,
	# drawn ever wider and very faintly, and then the words.
	for spread in [0.62, 0.50, 0.39, 0.29, 0.20, 0.12, 0.05, 0.0]:
		column = VBoxContainer.new()
		column.add_theme_constant_override("separation", int(large * 0.10))
		for i in 2:
			if words[i] == "":
				continue
			var label := Label.new()
			label.text = words[i] if tall or not along else words[i].replace("\n", " ")
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if along else HORIZONTAL_ALIGNMENT_LEFT
			label.add_theme_font_override("font", Look.title_font())
			label.add_theme_font_size_override("font_size", int(large * (0.58 if i == 0 else 1.0)))
			label.add_theme_constant_override("line_spacing", int(large * (0.04 if Words.language == "kn" else -0.06)))
			label.add_theme_color_override("font_color", Look.TURMERIC if i == 0 else Look.CREAM)
			if spread > 0.0:
				label.add_theme_color_override("font_color", Color(tint * 0.55, 0.0))
				label.add_theme_color_override("font_outline_color", Color(tint * 0.55, 0.13))
				label.add_theme_constant_override("outline_size", int(large * spread))
			column.add_child(label)
		layer.add_child(column)
		column.reset_size()
		column.position = Vector2((full.x - column.size.x) / 2, full.y * (0.060 if tall else 0.036)) if along else Vector2(full.y * 0.065, full.y * 0.052)
	# Darker at the top, or in the corner where the words are.
	var fade := Gradient.new()
	fade.colors = [Color(tint, 0.88), Color(tint, 0.62), Color(tint, 0.0)]
	fade.offsets = [0.0, 0.45, 1.0]
	var shade := TextureRect.new()
	shade.texture = GradientTexture2D.new()
	shade.texture.gradient = fade
	if not along:
		shade.texture.fill = GradientTexture2D.FILL_RADIAL
		shade.texture.width = 256
		shade.texture.height = 256
		shade.texture.fill_to = Vector2(1, 0)
		shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		shade.size = Vector2(column.size.x * 1.75, column.size.y * 2.4)
	else:
		shade.texture.fill_to = Vector2(0, 1)
		shade.size = Vector2(full.x, full.y * (0.36 if tall else 0.22))
	layer.add_child(shade)
	layer.move_child(shade, 0)
