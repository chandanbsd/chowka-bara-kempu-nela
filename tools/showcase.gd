extends SceneTree
## A short film of the real game, for the store pages. Run by tools/film.sh:
##   godot --write-movie <folder>/f.png --fixed-fps 30 --script tools/showcase.gd -- <WxH> <phone|tablet|desktop>

var game: Game
var shade := ColorRect.new()
var kind := ""


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	kind = args[1]
	root.borderless = true
	root.position = Vector2i.ZERO
	root.size = Vector2i(int(args[0].get_slice("x", 0)), int(args[0].get_slice("x", 1)))
	root.msaa_3d = Viewport.MSAA_4X
	Settings.folder = "user://check_%d_" % OS.get_process_id()
	await _frames(4)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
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
	layer.add_child(shade)
	root.add_child(layer)
	await _frames(50)  # until everything is drawn once
	print("START %d" % Engine.get_process_frames())

	await _wait(2.0)
	await _press(Words.say("play_alone"))
	await _wait(0.9)
	await _dark(true)
	_table([[3, 0, 0, 0], [0, 12, 0, 0], [0, 6, 0, 0], [0, 0, 5, 0]], [false, false, false, false], [])
	game._camera_blend = 0.0
	await _dark(false)
	await _wait(1.3)

	await _throw(4, 0.75)
	game.hud.hint(Words.say("again"))
	await _throw(2, 0.6)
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
	await _wait(0.5)
	game._point_at(game.board.piece_position(0, 0))
	await _wait(0.8)
	game._moves = []
	game.hud.hint("")
	game.hud.show_values([2], [], 0)
	await game._act_out(game.state.apply_move(0, 4), game._session)
	await _wait(0.3)

	await _dark(true)
	_lobby()
	await _dark(false)
	await _wait(1.9)
	await _dark(true)
	game.menu.room = null
	_table([[24, 24, 24, 21], [20, 9, 14, 0], [24, 18, 6, 11], [24, 12, 21, 3]], [true, true, true, true], [3])
	game.hud.show_values([3], [3], 3)
	await _dark(false)
	await _wait(0.4)
	game._session += 1  # keeps the winner's menu from opening
	game.state.pending.assign([3])
	var events := game.state.apply_move(3, 3)
	for event in events:
		if event.type == "move":
			await game.board.walk(event)
	game.hud.show_values([], [], 0)
	game.sounds.play("win", 1.0)
	game.hud.shout(Words.say("win", Words.say("seat_0")), 84, Look.TURMERIC, 2.6, not game._tall())
	game.room.shower_petals()
	await _wait(3.6)
	await _dark(true)
	game._show_title()
	Words.language = "kn"
	game.menu.can_continue = false
	game.menu.open("title")
	await _dark(false)
	await _wait(1.8)
	print("END %d" % Engine.get_process_frames())
	for file in ["settings.json", "game.json"]:
		if FileAccess.file_exists(Settings.folder + file):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.folder + file))
	quit()


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _dark(on: bool) -> void:
	var tween := create_tween()
	tween.tween_property(shade, "color:a", 1.0 if on else 0.0, 0.22)
	await tween.finished


func _press(words: String) -> void:
	for node in game.menu.find_children("*", "Button", true, false):
		if node.text == words:
			node.pressed.emit()
			return


func _table(places: Array, kadi: Array, thrown: Array) -> void:
	game._stop_waiting()
	var seats: Array[int] = [0, 1, 2, 3]
	game.state = GameState.create(RulesConfig.new(), seats)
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
	game.hud.shout(Words.say("value_%d" % value), 120 if value == 4 else 84, Look.TURMERIC if value == 4 else Look.CREAM, 0.5)
	await _wait(0.8 if value == 4 else 0.5)


func _lobby() -> void:
	game._show_title()
	game._camera_blend = 0.0
	var room := OnlineRoom.new()
	root.add_child(room)
	room.code = "KMT7Q4"
	room.seat = 0
	room.owner_seat = 0
	for seat in 4:
		room.seats.append({"kind": 0, "taken": seat < 3, "here": seat < 3, "stand_in": false})
	game.menu.room = room
	game.menu.open("lobby")
