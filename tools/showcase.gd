extends SceneTree
## A short film of the real game, for the store pages. Run by tools/film.sh:
##   godot --write-movie <folder>/f.png --fixed-fps 30 --script tools/showcase.gd -- <WxH> <phone|tablet|desktop>

var game: Game
var shade := ColorRect.new()
var said := Label.new()
var kind := ""
var unseen := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	kind = args[1]
	root.borderless = true
	process_frame.connect(_draw_unseen)
	root.position = Vector2i.ZERO
	root.size = Vector2i(int(args[0].get_slice("x", 0)), int(args[0].get_slice("x", 1)))
	root.msaa_3d = Viewport.MSAA_4X
	Settings.folder = "user://check_%d_" % OS.get_process_id()
	await _frames(4)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_process_unhandled_input(false)  # the real mouse stays out of it
	root.gui_disable_input = true
	Words.language = "en"
	game.menu.refresh()
	if kind == "phone":
		Look.button_height = 70.0
		game.hud.fit_fingers()
		var edge := root.size.y * 0.055 / root.content_scale_factor
		game.hud.set_safe_margins(Vector4(0, edge, 0, edge * 0.5))
		game.menu.set_safe_margins(Vector4(0, edge, 0, edge * 0.5))
	var layer := CanvasLayer.new()
	layer.layer = 50
	shade.color = Color(0.10, 0.03, 0.02, 0.0)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	said.add_theme_font_override("font", Look.title_font())
	said.add_theme_color_override("font_color", Look.CREAM)
	said.add_theme_color_override("font_shadow_color", Color(0.04, 0.01, 0, 0.6))
	said.add_theme_constant_override("shadow_offset_x", 0)
	said.add_theme_constant_override("shadow_offset_y", 3)
	said.add_theme_constant_override("shadow_outline_size", 14)
	said.modulate.a = 0.0
	layer.add_child(said)
	layer.add_child(shade)
	root.add_child(layer)
	await _frames(50)  # until everything is drawn once
	print("START %d" % Engine.get_process_frames())
	var missed := Engine.get_process_frames() - Engine.get_frames_drawn() - unseen

	# Each place is seen from low down first, and then the camera comes over the
	# board, as it does when a game starts.
	_table([[3, 0, 0, 0], [0, 12, 0, 0], [0, 6, 0, 0], [0, 0, 5, 0]], [false, false, false, false], [])
	_say("The cowrie-shell game\nof Karnataka", 2.0)
	await _come_in(0.5)

	game.shells.rng.seed = 5  # the same throws each time
	await _throw(4, 0.6)
	game.hud.hint(Words.say("again"))
	await _throw(2, 0.45)
	# Two throws in hand. Four squares on stands somebody else.
	var target: Vector2i = game.state.path.cell_at(0, 7)
	for index in 16:
		if game.state.path.cell_at(1, index) == target:
			game.state.positions[1][1] = index
	game.board.show_game(game.state)
	game.state.phase = GameState.Phase.MOVE
	game.state.pending.assign([4, 2])
	game._moves = game.state.legal_moves()
	game._choose_value(4)
	game._refresh_prompt()
	await _wait(0.2)
	game._point_at(game.board.piece_position(0, 0))
	await _wait(0.6)
	game._moves = []
	game.hud.hint("")
	game.hud.show_values([2], [], 0)
	await game._act_out(game.state.apply_move(0, 4), game._session)

	await _visit("hampi", [[14, 19, 5, 2], [7, 0, 12, 17], [3, 11, 24, 6], [1, 9, 4, 21]], 2, 3)
	await _visit("mysuru", [[13, 18, 5, 2], [7, 0, 12, 17], [3, 11, 24, 6], [1, 9, 4, 21]], 2, 2)
	await _visit("karavali", [[5, 13, 22, 2, 31, 40], [7, 0, 3, 18, 28, 44], [3, 17, 30, 9, 48, 0], [0, 9, 2, 25, 35, 13]], 3, 3, 7)

	await _dark(true)
	await _go_to("bidar")
	_table([[24, 24, 24, 22], [20, 9, 14, 0], [24, 18, 6, 11], [24, 12, 21, 3]], [true, true, true, true], [2])
	_say(Words.say("place_bidar"), 1.7)
	game._camera_blend = 0.0
	game._camera_goal = 0.0
	await _dark(false)
	await _come_in(0.2)
	game._session += 1  # keeps the winner's menu from opening
	var events := game.state.apply_move(3, 2)
	for event in events:
		if event.type == "move":
			await game.board.walk(event)
	game.hud.show_values([], [], 0)
	game.sounds.play("win", 1.0)
	game.hud.shout(Words.say("win", Words.say("seat_0")), 84, Look.TURMERIC, 2.3, not game._tall())
	game.room.shower_petals()
	await _wait(2.4)
	await _dark(true)
	await _go_to("kempu_nela")
	game.settings.rules.board_size = 5
	game._show_title()
	game._camera_blend = 0.0
	game.menu.can_continue = false
	game.menu.open("title")
	await _dark(false)
	await _wait(1.3)
	print("END %d" % Engine.get_process_frames())
	missed = Engine.get_process_frames() - Engine.get_frames_drawn() - unseen - missed
	if missed > 2:  # one may slip by as the window is covered or shown
		push_error("%d frames were not drawn" % missed)
	for file in ["settings.json", "game.json"]:
		if FileAccess.file_exists(Settings.folder + file):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.folder + file))
	game.queue_free()  # with its sounds, or Godot complains as it closes
	await _frames(10)
	quit()


## Nothing is drawn while other windows cover this one, so draw it here.
func _draw_unseen() -> void:
	if not DisplayServer.window_can_draw():
		unseen += 1
		RenderingServer.force_draw(false, 1.0 / 30.0)


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _dark(on: bool) -> void:
	var tween := create_tween()
	tween.tween_property(shade, "color:a", 1.0 if on else 0.0, 0.16)
	await tween.finished


## Somewhere else, while the picture is dark.
func _go_to(place: String) -> void:
	game.settings.place = place
	game._settings_changed()
	await _wait(0.12)


## A moment of the view from low down, then down to the board.
func _come_in(hold: float) -> void:
	game._camera_blend = 0.0
	game._camera_goal = 0.0
	await _wait(hold)
	game._camera_goal = 1.0
	await _wait(1.55)


## Somewhere else, where a piece walks as the camera arrives.
func _visit(place: String, places: Array, piece: int, steps: int, size := 5) -> void:
	await _dark(true)
	await _go_to(place)
	_table(places, [true, true, true, true], [steps], size)
	game.board.hide_names()
	game._camera_blend = 0.0
	game._camera_goal = 0.0
	_say(Words.say("place_" + place), 1.6)
	await _dark(false)
	await _come_in(0.2)
	game.board.refresh_names()
	await game._act_out(game.state.apply_move(piece, steps), game._session)


## A few words over the picture.
func _say(words: String, seconds: float) -> void:
	var tall := root.size.y > root.size.x
	var room := root.get_visible_rect().size
	said.text = words
	said.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	said.add_theme_font_size_override("font_size", int(room.x * 0.086 if tall else room.y * 0.088))
	said.reset_size()
	said.position = Vector2((room.x - said.size.x) / 2, room.y * (0.135 if tall else 0.07))
	said.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(said, "modulate:a", 1.0, 0.35)
	tween.tween_interval(maxf(seconds - 0.7, 0.1))
	tween.tween_property(said, "modulate:a", 0.0, 0.35)


func _table(places: Array, kadi: Array, thrown: Array, size := 5) -> void:
	game._stop_waiting()
	var seats: Array[int] = [0, 1, 2, 3]
	var rules := RulesConfig.new()
	rules.board_size = size
	game.state = GameState.create(rules, seats)
	game.players = [0, 2, 2, 2]
	for seat in 4:
		game.state.positions[seat] = places[seat].duplicate()
		game.state.kadi[seat] = kadi[seat]
	if not thrown.is_empty():
		game.state.phase = GameState.Phase.MOVE
		game.state.pending.assign(thrown)
	game._show_board()
	game._camera_blend = 1.0
	game.shells.lie_down()


func _throw(value: int, shake: float) -> void:
	game.shells.grab()
	await _wait(shake)
	game.hud.hint("")
	game.shells.let_go(game.state.config.mouths_for(value))
	await game.shells.landed
	game.hud.show_values([4] if value == 4 else [4, value], [], 0)
	game.sounds.play("chowka" if value == 4 else "turn", 0.8)
	game.hud.shout(Words.throw_name(value, game.state.config), 120 if value == 4 else 84, Look.TURMERIC if value == 4 else Look.CREAM, 0.5)
	await _wait(0.75 if value == 4 else 0.35)
