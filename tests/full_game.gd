extends SceneTree
## Lets computer players finish whole games in the real scene, and checks after
## every step that what is shown matches the rules engine. Fast without a window:
##   godot --headless --fixed-fps 30 --path . --script tests/full_game.gd -- <seats 2-4> <pairs|entry|plain|big> <seed>
## `big` plays on the 7x7 board, moving from place to place on the way.

var problems := {}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	seed(int(args[2]))
	Settings.folder = "user://check_%d_" % OS.get_process_id()
	var game: Game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.settings.seats.assign([[2, 4, 3, 4], [1, 2, 3, 4], [1, 2, 3, 2]][int(args[0]) - 2])
	game.settings.rules.pairs = args[1] == "pairs"
	game.settings.rules.entry_needs_bonus = args[1] == "entry"
	game.settings.rules.board_size = 7 if args[1] == "big" else 5
	game._start()
	var throws := 0
	var captures := 0
	var flying := false
	var frames := 0
	var last := ""
	while game.state.phase != GameState.Phase.OVER and frames < 400000:
		await process_frame
		frames += 1
		if flying and game.shells.mode == Shells.Mode.RESTING:
			throws += 1
			if args[1] == "big" and throws % 11 == 0:
				game.settings.place = Place.ALL[throws / 11 % Place.ALL.size()]
				game._settings_changed()
			var said := game.state.config.value_for(game.shells.mouths_showing())
			if game.state.pending.is_empty() and game.state.streak == 0 and game.hud._chips.get_child_count() == 0:
				pass
			elif not game.state.pending.is_empty() and game.state.pending[-1] != said:
				_note("shells showed %d, throw was %d" % [said, game.state.pending[-1]])
		flying = game.shells.mode == Shells.Mode.FLYING
		if game.shells.mode == Shells.Mode.HELD and game.shells._time < 0.05:
			var now := str(game.state.positions)
			if now != last:
				last = now
				await create_timer(0.3).timeout
				_compare(game)
	if game.state.winner < 0:
		_note("the game never finished")
	await create_timer(5.0).timeout
	_compare(game)
	if not game.menu.is_open() or game.menu._screen != "winner":
		_note("no winner screen")
	if FileAccess.file_exists(Settings.folder + "game.json"):
		_note("a finished game was left to continue")
	game._leave()
	for file in ["settings.json", "game.json"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.folder + file))
	print("%s: seat %d won after %d throws, %.0f min of play, problems: %s" % [" ".join(args), game.state.winner, throws, frames / 30.0 / 60.0, problems if problems else "none"])
	quit(1 if problems else 0)


func _note(what: String) -> void:
	problems[what] = problems.get(what, 0) + 1


## Every piece should be drawn on the square the rules say it is on.
func _compare(game: Game) -> void:
	for seat in game.state.seats:
		for piece in game.state.positions[seat].size():
			var index: int = game.state.positions[seat][piece]
			var cell := game.state.path.cell_at(seat, maxi(index, 0))
			var want := game.board.to_global(game.board.at(cell))
			var got := game.board.piece_position(seat, piece)
			var reach := 0.75 if index == GameState.WAITING else 0.5
			if absf(want.x - got.x) > reach or absf(want.z - got.z) > reach:
				_note("a piece is drawn on the wrong square")
