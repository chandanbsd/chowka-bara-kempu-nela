extends SceneTree
## Store pictures: the real game, set up at its best moments, at any size.
##   godot --path . --rendering-method mobile --script tools/store_pictures.gd -- <folder> <WxH> <phone|tablet|desktop> [caption] [png] [without=rules,win] [only=board,win]
## `caption` adds a line of text above a smaller picture. Leave it out for the
## stores that ask for plain ones. `without` is for the stores that take fewer
## pictures; `only` makes some of them again under the same numbers.
## tools/store_assets.py runs this for every store.

const CAPTIONS := {
	"board": "The cowrie-shell game
of Karnataka",
	"throw": "Shake the shells,
then let go",
	"kadi": "Land on a rival
to send them home",
	"big": "Five squares wide,
or seven",
	"places": "Five places to play,
from Hampi to the sea",
	"learn": "New to it?
Learn by playing",
	"friends": "Play with friends,
near or far away",
	"rules": "Every house has
its own rules",
	"kannada": "In English
and ಕನ್ನಡ",
	"win": "Bring all four home
to win",
}

var game: Game
var stage: Window
var folder := ""
var size := Vector2i.ZERO
var kind := ""
var number := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0]
	size = Vector2i(int(args[1].get_slice("x", 0)), int(args[1].get_slice("x", 1)))
	kind = args[2]
	var captioned := "caption" in args
	var wanted := CAPTIONS.keys()
	var only := wanted
	for arg in args:
		if arg.begins_with("without="):
			var left_out := arg.trim_prefix("without=").split(",")
			wanted = wanted.filter(func(name: String) -> bool: return name not in left_out)
		if arg.begins_with("only="):
			only = Array(arg.trim_prefix("only=").split(","))
	await _open()
	for name in wanted:
		number += 1
		if name not in only:
			continue
		await call("_" + name)
		if not await _save("%02d-%s" % [number, name], "png" in args, CAPTIONS[name] if captioned else ""):
			return
	_close()


## The game, in a window of the size that is asked for.
func _open() -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	Settings.folder = "user://check_%d_" % OS.get_process_id()
	# Without a border, a window may be larger than the screen.
	stage = root
	stage.borderless = true
	stage.size = size
	stage.position = Vector2i.ZERO
	stage.msaa_3d = Viewport.MSAA_4X
	process_frame.connect(_draw_unseen)
	await _frames(4)
	game = load("res://main.tscn").instantiate()
	stage.add_child(game)
	game.sounds.volume = 0.0
	game.set_process_unhandled_input(false)  # the real mouse stays out of it
	stage.gui_disable_input = true
	Words.language = "en"
	await _frames(5)
	_as_on_device()


## Saves what the game shows. False, and the end of it all, if it cannot.
func _save(name: String, png: bool, caption := "") -> bool:
	await RenderingServer.frame_post_draw
	var picture := stage.get_texture().get_image()
	if picture.get_size() != size:
		push_error("%s came out as %s, not %s" % [name, picture.get_size(), size])
		quit(1)
		return false
	if caption != "":
		picture = await _with_caption(picture, caption)
	picture.convert(Image.FORMAT_RGB8)
	var path := folder.path_join(name)
	if png:
		picture.save_png(path + ".png")
	else:
		picture.save_jpg(path + ".jpg", 0.93)
	return true


func _close() -> void:
	for file in ["settings.json", "game.json"]:
		if FileAccess.file_exists(Settings.folder + file):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.folder + file))
	quit()


## Finger-sized buttons, and room for the camera and the rounded corners.
func _as_on_device() -> void:
	if kind == "desktop":
		return
	var tall := size.y > size.x
	var unit := 1.0 / stage.content_scale_factor
	if kind == "phone":
		Look.button_height = 70.0
		game.hud.fit_fingers()
		var edge := (size.y if tall else size.x) * 0.055 * unit
		var margins := Vector4(0, edge, 0, edge * 0.5) if tall else Vector4(edge, 0, edge, 0)
		game.hud.set_safe_margins(margins)
		game.menu.set_safe_margins(margins)


## Nothing is drawn while other windows cover this one, so draw it here.
func _draw_unseen() -> void:
	if not DisplayServer.window_can_draw():
		RenderingServer.force_draw(false, root.get_process_delta_time())


func _frames(count: int) -> void:
	for i in count:
		await process_frame


## Somewhere else to play, until the next call.
func _go_to(place: String) -> void:
	game.settings.place = place
	game._settings_changed()
	await _frames(6)


## Sets the board out as if a game had been going on for a while.
func _table(places: Array, kadi: Array, turn: int, thrown: Array, size := 5, seats: Array[int] = [0, 1, 2, 3]) -> void:
	game._stop_waiting()
	var rules := RulesConfig.new()
	rules.board_size = size
	game.state = GameState.create(rules, seats)
	game.players = [0, 2, 2, 2]
	for seat in seats:
		game.state.positions[seat] = places[seat].duplicate()
		game.state.kadi[seat] = kadi[seat]
	game.state.turn = turn
	if not thrown.is_empty():
		game.state.phase = GameState.Phase.MOVE
		game.state.pending.assign(thrown)
	game._show_board()
	game._camera_blend = 1.0
	game.shells.lie_down()
	# Nothing called out in the picture before may still be fading.
	if game.hud._shout_tween:
		game.hud._shout_tween.kill()
	game.hud._shout.modulate.a = 0.0
	await _frames(20)


func _board() -> void:
	await _table([[14, 19, 5, 0], [7, 0, 0, 17], [3, 11, 24, 0], [0, 9, 2, 21]], [true, true, true, false], 0, [4, 2])
	game._moves = game.state.legal_moves()
	game._choose_value(4)
	game._refresh_prompt()
	game._point_at(game.board.piece_position(0, 2))
	await _frames(20)


func _throw() -> void:
	await _go_to("mysuru")
	await _table([[6, 12, 0, 0], [3, 0, 10, 0], [9, 0, 0, 5], [0, 2, 13, 0]], [false, true, false, false], 0, [])
	game.shells.grab()
	await _frames(40)
	game.shells.let_go(4)
	await game.shells.landed
	game.hud.hint(Words.say("again"))
	game.hud.show_values([4], [], 0)
	game.hud.shout(Words.say("chowka"), 120, Look.TURMERIC, 3.0)
	await create_timer(0.6).timeout


func _kadi() -> void:
	await _go_to("hampi")
	await _table([[5, 13, 18, 0], [6, 3, 0, 14], [1, 10, 0, 17], [12, 0, 4, 20]], [false, true, true, true], 0, [2])
	# The tamarind lands on whoever stands two squares on.
	var target: Vector2i = game.state.path.cell_at(0, 7)
	for seat in range(1, 4):
		for index in 16:
			if game.state.path.cell_at(seat, index) == target:
				game.state.positions[seat][0] = index
				game.board.show_game(game.state)
				await _frames(3)
				var events := game.state.apply_move(0, 2)
				await game.board.walk(events[0])
				game.hud.hint(Words.say("inner_open"))
				game.hud.shout(Words.say("kadi"), 120, Look.TURMERIC, 3.0)
				for event in events:
					if event.type == "capture":
						game.board.send_home(event.seat, event.piece)
				await create_timer(0.20).timeout
				return


func _big() -> void:
	await _go_to("karavali")
	await _table([[5, 13, 22, 0, 0, 31], [7, 0, 0, 0, 28, 44], [3, 17, 30, 0, 48, 0], [0, 9, 2, 0, 35, 0]], [true, true, true, false], 0, [6, 3], 7)
	game._moves = game.state.legal_moves()
	game._choose_value(6)
	game._refresh_prompt()
	game._point_at(game.board.piece_position(0, 1))
	await _frames(20)


func _places() -> void:
	await _go_to("bidar")
	game._stop_waiting()
	game._moves = []
	game.settings.rules.board_size = 5
	game._show_title()
	game._camera_blend = 0.0
	game.menu.open("place")
	await _frames(20)


## The moment in the lesson when your seed can land on a button.
func _learn() -> void:
	await _go_to("kempu_nela")
	await _table([[5, 14, 2, 0], [], [15, 5, 0, 0], []], [false, false, false, false], 0, [2], 5, [0, 2])
	game._lesson = Lesson.new(game)  # the board leaves room for the guide
	game._resized()
	game.board.notes[Lesson.YOU] = Words.say("you")
	game.board.refresh_names()
	game._moves = game.state.legal_moves().filter(func(move: Dictionary) -> bool: return move.piece == 0)
	game._choose_value(2)
	game._refresh_prompt()
	game.hud.coach(5, Lesson.STEPS, "lesson_land_on_it", false)
	game._point_at(game.board.piece_position(0, 0))
	await _frames(40)


func _friends() -> void:
	await _go_to("karavali")
	game.hud.hide_coach()
	game._moves = []
	game._stop_waiting()
	game._show_title()
	game._camera_blend = 0.0
	var room := OnlineRoom.new()
	room.code = "KMT7Q4"
	room.seat = 0
	room.owner_seat = 0
	for seat in 4:
		room.seats.append({"kind": 0, "taken": seat < 3, "here": seat < 3, "stand_in": false})
	game.menu.room = room
	game.menu.open("lobby")
	await _frames(20)
	game.menu.room = null
	room.free()


func _rules() -> void:
	await _go_to("kempu_nela")
	game._show_title()
	game._camera_blend = 0.0
	game.menu.open("rules")
	await _frames(20)


func _kannada() -> void:
	await _go_to("hampi")
	Words.language = "kn"
	game.menu.can_continue = false
	game._show_title()
	game._camera_blend = 0.0
	await _frames(20)
	Words.language = "en"


func _win() -> void:
	await _go_to("kempu_nela")
	await _table([[24, 24, 24, 24], [20, 9, 14, 0], [24, 18, 6, 11], [24, 12, 21, 3]], [true, true, true, true], 0, [])
	game.state.phase = GameState.Phase.OVER
	game.state.winner = 0
	game.board.refresh_names()
	game.hud.hint("")
	game.room.shower_petals()
	game.hud.shout(Words.say("win", Words.say("seat_0")), 84, Look.TURMERIC, 5.0, not game._tall())
	await create_timer(2.6).timeout


## The picture, a little smaller, on the colour of the floor, under a few words.
func _with_caption(picture: Image, words: String) -> Image:
	var view := SubViewport.new()
	view.size = size
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var tall := size.y > size.x
	var back := TextureRect.new()
	var fade := Gradient.new()
	fade.colors = [Color(0.50, 0.125, 0.07), Color(0.17, 0.045, 0.03)]
	back.texture = GradientTexture2D.new()
	back.texture.gradient = fade
	back.texture.fill = GradientTexture2D.FILL_RADIAL
	back.texture.fill_from = Vector2(0.5, 0.12)
	back.texture.fill_to = Vector2(0.5, 1.15)
	back.size = size
	view.add_child(back)
	var share := 0.80 if tall else 0.79
	var inner := Vector2(size) * share
	var corner := inner.x * (0.055 if tall else 0.016)
	var at := Vector2((size.x - inner.x) / 2, size.y - inner.y - size.y * 0.030)
	var frame := Panel.new()
	var look := Look.box(Color(0.1, 0.03, 0.02), int(corner) + 4, Color(Look.CREAM, 0.55), Vector2.ZERO)
	look.set_border_width_all(int(size.x * 0.003))
	look.set_expand_margin_all(size.x * 0.003)
	look.shadow_color = Color(0, 0, 0, 0.45)
	look.shadow_size = int(size.x * 0.03)
	look.shadow_offset = Vector2(0, size.x * 0.012)
	frame.add_theme_stylebox_override("panel", look)
	frame.position = at
	frame.size = inner
	view.add_child(frame)
	var shown := TextureRect.new()
	picture.generate_mipmaps()
	shown.texture = ImageTexture.create_from_image(picture)
	shown.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	shown.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shown.position = at
	shown.size = inner
	var rounding := ShaderMaterial.new()
	rounding.shader = Shader.new()
	rounding.shader.code = "shader_type canvas_item; uniform vec2 size; uniform float r; void fragment() { vec2 d = abs(UV * size - size * 0.5) - size * 0.5 + r; COLOR.a *= clamp(0.5 - (length(max(d, 0.0)) - r), 0.0, 1.0); }"
	rounding.set_shader_parameter("size", inner)
	rounding.set_shader_parameter("r", corner)
	shown.material = rounding
	view.add_child(shown)
	var label := Label.new()
	label.text = words if tall else words.replace("\n", " ")
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", Look.title_font())
	label.add_theme_font_size_override("font_size", int(size.x * 0.074) if tall else int(size.y * 0.066))
	label.add_theme_constant_override("line_spacing", int(size.x * 0.004) if tall else 0)
	label.add_theme_color_override("font_color", Look.CREAM)
	label.size = Vector2(size.x, at.y)
	view.add_child(label)
	await _frames(4)
	await RenderingServer.frame_post_draw
	var out := view.get_texture().get_image()
	view.queue_free()
	return out
