extends SceneTree
## Plays the real game with real clicks and saves pictures along the way:
##   godot --path . --resolution 1600x1000 --script tests/play_through.gd -- <folder> [kn] [big] [place=hampi] [turns]

var game: Game
var folder := ""
var problems: Array[String] = []
var shot_names := {}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0]
	Settings.folder = "user://check_%d_" % OS.get_process_id()
	for file in ["settings.json", "game.json"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.folder + file))
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await _wait(1.2)
	if "kn" in args:
		await _press(Words.say("other_language"))
	await _wait(0.3)
	await _shot("1_title")
	for arg in args:
		if arg.begins_with("place="):
			await _press(Words.say("place"))
			for i in Place.ALL.size():
				if game.settings.place == arg.trim_prefix("place="):
					break
				await _click(_arrows(game.menu._root)[-1])
				await _wait(0.3)
			if game.room.place_name != arg.trim_prefix("place="):
				problems.append("the arrows did not lead to " + arg)
			await _shot("1_place")
			await _press(Words.say("done"))
	await _press(Words.say("play_alone"))
	if "big" in args:
		await _press(Words.say("board_5"))
		if game.shells._shells.size() != 6 or game.room.board_size != 7:
			problems.append("choosing the 7x7 board did not set it out")
	await _shot("2_players")
	await _press(Words.say("rules"))
	await _shot("3_rules")
	await _press(Words.say("back"))
	await _press(Words.say("start"))
	await _wait(2.2)
	await _shot("4_board")
	var turns := int(args[-1]) if args[-1].is_valid_int() else 3
	var taken := 0
	while taken < turns and game.state.phase != GameState.Phase.OVER:
		await process_frame
		if game._may_throw and game.shells.mode == Shells.Mode.RESTING:
			var c := game.shells.area.get_center()
			var at := game.camera.unproject_position(Vector3(c.x, 0.08, c.y))
			await _mouse(at, true)
			await _wait(0.45)
			if game.shells.mode != Shells.Mode.HELD:
				problems.append("holding the shells did nothing")
			if taken == 0:
				await _shot("5_shaking")
			var sims := [game.state.streak]
			await _mouse(at, false)
			await _wait(0.35)
			if taken == 0:
				await _shot("6_flying")
			while game.shells.mode == Shells.Mode.FLYING:
				await process_frame
			var up := game.shells.mouths_showing()
			await process_frame
			await process_frame
			var said := game.state.config.value_for(up)
			if not game.state.pending.is_empty() and game.state.pending[-1] != said:
				problems.append("shells show %d but the throw was %d" % [said, game.state.pending[-1]])
			await _wait(0.12)
			await _shot("7_throw_%d" % taken)
		elif not game._moves.is_empty():
			var piece: int = game._movable()[0]
			var before := str(game.state.positions)
			var spot := game.camera.unproject_position(game.board.piece_position(game.state.turn, piece))
			var hover := InputEventMouseMotion.new()
			hover.position = _to_window(spot)
			Input.parse_input_event(hover)
			await _wait(0.25)
			if game.board._trail.is_empty():
				problems.append("pointing at a piece shows no path (hover %d, piece %d)" % [game._hover, piece])
			await _shot("8_choose_%d" % taken)
			await _mouse(spot, true)
			await _mouse(spot, false)
			await _wait(0.30)
			if str(game.state.positions) == before:
				problems.append("clicking a movable piece did nothing")
			taken += 1
			await _wait(1.0)
			await _shot("9_after_%d" % taken)
	game._stop_waiting()
	for file in ["settings.json", "game.json"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.folder + file))
	print("moves made: %d, positions %s" % [taken, game.state.positions])
	print("problems: ", problems if problems else "none")
	quit(1 if problems else 0)


func _press(words: String) -> void:
	var button := _find(game.menu._root, words)
	if button == null:
		problems.append("no button called " + words)
		return
	await _click(button)


func _click(button: Button) -> void:
	var at := button.get_global_rect().get_center()
	await _mouse(at, true)
	await _mouse(at, false)
	await _wait(0.25)


## The arrow buttons on screen, which have no words on them.
func _arrows(node: Node) -> Array:
	var found := [node] if node is Button and node.text == "" else []
	for child in node.get_children():
		found += _arrows(child)
	return found


func _find(node: Node, words: String) -> Button:
	if node is Button and node.text == words:
		return node
	for child in node.get_children():
		var found := _find(child, words)
		if found:
			return found
	return null


func _to_window(at: Vector2) -> Vector2:
	return root.get_final_transform() * at


func _mouse(at: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	event.position = _to_window(at)
	event.global_position = event.position
	Input.parse_input_event(event)
	await process_frame
	await process_frame


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join(name + ".png"))
