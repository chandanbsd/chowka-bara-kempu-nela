extends SceneTree
## Takes the lesson from start to end, and leaves it at every step.
##   godot --headless --fixed-fps 12 --path . --script tests/lesson_test.gd
## With a window and a folder, saves a picture of each step instead:
##   godot --path . --resolution 1600x1000 --script tests/lesson_test.gd -- <folder> [kn] [phone] [place=hampi]

const WANT := ["home", "throw", "move", "others", "your_turn", "chowka", "spend", "safe", "kadi", "land_on_it", "took", "inside", "finish", "exact", "last"]

var game: Game
var folder := ""
var problems := {}
var seen: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	Settings.folder = "user://check_%d_" % OS.get_process_id()
	if "phone" in args:
		Look.button_height = 70.0
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	Words.language = "kn" if "kn" in args else "en"
	for arg in args:
		if arg.begins_with("place="):
			game.settings.place = arg.trim_prefix("place=")
			game._settings_changed()
	if not args.is_empty() and not args[0].contains("="):
		folder = args[0]
		game.hud.fit_fingers()
		game.menu.open("help")
		await create_timer(0.4).timeout
		await _shot("00_help")
	# A game someone is in the middle of must survive the lesson.
	var state := GameState.create(RulesConfig.new(), [0, 2])
	state.positions[0] = [3, 7, 0, 0]
	game.settings.save_game(state, [0, 4, 2, 4])
	var before := FileAccess.get_file_as_string(Settings.folder + "game.json")
	await _take_it("")
	if seen != WANT:
		_note("the steps came as %s" % [seen])
	if game.state.winner != 0 or not game.state.kadi[0]:
		_note("the lesson did not end with a win")
	await _until(func(): return game.menu.is_open() and game.menu._screen == "learnt", "the end of the lesson")
	if folder != "":
		await create_timer(0.3).timeout
		await _shot("99_learnt")
	else:
		game.menu.lesson_requested.emit()
		await _until(func(): return game._lesson != null and game.hud._coach.visible, "the lesson once more")
		for step in WANT:
			game._leave()
			await process_frame
			if game._lesson != null or game.hud._coach.visible or game._in_game or game.menu._screen != "title":
				_note("leaving did not go back to the title")
			await _take_it(step)
		game._leave()
	if FileAccess.get_file_as_string(Settings.folder + "game.json") != before:
		_note("the lesson touched a saved game")
	# And an ordinary game still works afterwards.
	game._start()
	await _until(func(): return game._may_throw, "an ordinary game")
	if game.hud._coach.visible or game._lesson != null:
		_note("the guide stayed on in an ordinary game")
	game._leave()
	for file in ["settings.json", "game.json"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.folder + file))
	print("lesson: %d steps, left at each of them, problems: %s" % [seen.size(), problems if problems else "none"])
	quit(1 if problems else 0)


## Does what the guide says, up to `last` or to the end.
func _take_it(last: String) -> void:
	seen = []
	game.menu.lesson_requested.emit()
	var began := Time.get_ticks_msec()
	while game.state.phase != GameState.Phase.OVER:
		await process_frame
		if Time.get_ticks_msec() - began > (60000 if folder == "" else 180000):
			_note("stuck after %s" % [seen])
			return
		if game._lesson == null:
			_note("the lesson stopped after %s" % [seen])
			return
		if game.hud._coach_said.is_empty():
			continue
		var said: String = game.hud._coach_said.key.trim_prefix("lesson_")
		if seen.is_empty() or seen[-1] != said:
			seen.append(said)
			if folder != "":
				await create_timer(0.9).timeout
				if not game._moves.is_empty():
					game._point_at(game.board.piece_position(0, game._movable()[0]))
					await create_timer(0.2).timeout
				await _shot("%02d_%s" % [seen.size(), said])
			if said == last:
				return
			if folder == "" and last == "":
				await _unsettle(seen.size())
		if game.hud._coach_said.wait:
			await _press_next()
		elif game._may_throw and game.shells.mode == Shells.Mode.RESTING:
			game.shells.grab()
			await create_timer(0.3).timeout
			if game._may_throw:
				game._let_go()
		elif not game._moves.is_empty():
			var choices := game._moves.map(func(m): return m.piece)
			if said in ["land_on_it", "inside"] and choices.any(func(p): return p != choices[0]):
				_note("more than one piece could move at " + said)
			var move: Dictionary = game._moves[0]
			game._pick({"piece": move.piece, "value": move.value, "pair": false})
			await process_frame


## A real click on Next.
func _press_next() -> void:
	await process_frame
	var button: Button = game.hud._coach_column.get_child(-1)
	for down in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		click.position = root.get_final_transform() * button.get_global_rect().get_center()
		click.global_position = click.position
		Input.parse_input_event(click)
		await process_frame
	await process_frame
	if not game.hud._coach_said.is_empty() and game.hud._coach_said.wait and seen[-1] == game.hud._coach_said.key.trim_prefix("lesson_"):
		_note("clicking Next did nothing at " + seen[-1])
		game.hud.coach_next.emit()


## Things people do in the middle of a lesson: other words, another place, the
## pause menu, and turning the phone.
func _unsettle(step: int) -> void:
	Words.language = "kn" if step % 2 else "en"
	game.settings.language = Words.language
	game.settings.place = Place.ALL[step % Place.ALL.size()]
	game._settings_changed()
	game._open_pause()
	root.size = Vector2i(540, 1100) if step % 2 else Vector2i(1500, 940)
	await process_frame
	game.menu.resume_requested.emit()
	await create_timer(0.3).timeout
	var text: String = game.hud._coach_column.get_child(1).text
	if text != Words.say(game.hud._coach_said.key):
		_note("the guide kept the old language")
	var guide: Rect2 = game.hud._coach.get_global_rect()
	if not Rect2(Vector2.ZERO, game.hud._root.size).grow(1).encloses(guide) or guide.size.y > 260:
		_note("the guide does not fit: %s in %s" % [guide, game.hud._root.size])


func _until(ready: Callable, what: String) -> void:
	var began := Time.get_ticks_msec()
	while not ready.call():
		await process_frame
		if Time.get_ticks_msec() - began > 15000:
			_note("gave up waiting for " + what)
			return


func _note(what: String) -> void:
	problems[what] = problems.get(what, 0) + 1


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join(name + ".png"))
