extends SceneTree
## One player in a whole online game, played by itself. Start one copy per
## person, with the room server running. All copies should print the same end.
##   godot --headless --fixed-fps 30 --path . --script tests/online_game.gd -- <make|join> <code file> <seats, e.g. 0204> [drops] [vanish] [wifi] [hostaway] [big]
## `big` (for the maker) plays on the 7x7 board, without the need for a kadi, which
## would make it a very long game.
## `wifi` plays without a server: the maker's own game holds the room.
## `hostaway` (for the maker, with `wifi`) closes the room mid-game and opens it again.
## `drops` cuts the line now and then. `vanish` leaves mid-game, stays away while
## a computer stands in, and comes back.

const SPEED_UP_MS := 2

var game: Game
var problems := {}
var _next_drop := 0
var _vanished := false
var _stood_in := false
var _phrases := 0
var _wifi := false
var _host_away := false
var _code_file := ""


func _initialize() -> void:
	_run.call_deferred()


func _process(_delta: float) -> bool:
	OS.delay_msec(SPEED_UP_MS)
	return false


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var making := args[0] == "make"
	_wifi = "wifi" in args
	_host_away = "hostaway" in args
	_code_file = args[1]
	Settings.folder = "user://check_%d_" % OS.get_process_id()
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.hurry = 0.25
	await process_frame
	if making:
		for i in 4:
			game.settings.online_seats[i] = args[2][i].to_int()
		if "big" in args:
			game.settings.rules.board_size = 7
			game.settings.rules.kadi_required = false
		await _keep_trying(func():
			if _wifi:
				game.menu.host_requested.emit(false)
			else:
				game.menu.room_requested.emit(), "making a room")
		var file := FileAccess.open(args[1], FileAccess.WRITE)
		file.store_string(game.online.code)
		file.close()
	else:
		await _until(func(): return FileAccess.file_exists(args[1]) and FileAccess.get_file_as_string(args[1]).length() == 6, "a code to join")
		await _keep_trying(_join, "joining")
	await _until(func(): return game._in_game, "the game to start")
	if game.shells._shells.size() != game.state.config.shell_count() or game.room.board_size != game.state.config.board_size:
		_note("the board or the shells are the wrong size")
	game.online.said.connect(func(_seat, _phrase): _phrases += 1)
	await _play_to_the_end("drops" in args, "vanish" in args)
	var first := _digest()
	await _until(func(): return game.menu.is_open() and game.menu._screen == "winner", "the winner screen")
	var room := game.online.code
	game.menu.again_requested.emit()
	await _until(func(): return game._in_game and game.state.phase != GameState.Phase.OVER, "another game")
	for seat in game.state.seats:
		if game.state.positions[seat].max() > 8:
			_note("the second game did not start clean")
	if game.online.code != room:
		_note("the second game changed rooms")
	# On Wi-Fi the room goes when its host does, which may be before this is done.
	var seat := game.online.seat
	await create_timer(20.0).timeout
	print("%s seat %d | %s | phrases heard %d%s | problems: %s" % [args[0], seat, first, _phrases, " | was away" if _vanished else "", problems if problems else "none"])
	game._leave()
	await create_timer(1.0).timeout
	for file in ["settings.json", "game.json", "wifi.json"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.folder + file))
	quit(1 if problems else 0)


## This check runs the game's clock many times too fast, so that a whole game
## takes seconds. The 12 seconds the game waits for a server then pass in less
## than half a real one, which a busy computer can miss. A person would press
## the button again, and so does this.
func _keep_trying(press: Callable, what: String) -> void:
	press.call()
	await _until(func():
		if game.online == null and game.menu.trouble in ["error_unreachable", "error_wifi_unreachable"]:
			game.menu.trouble = ""
			press.call()
		return game.online != null and game.online.seat >= 0, what)


func _join() -> void:
	var code := FileAccess.get_file_as_string(_code_file)
	if _wifi:
		game.menu.nearby_join_requested.emit(code)
	else:
		game.menu.join_requested.emit(code)


## The host closes the room, waits, and opens the same game again.
func _close_and_reopen() -> void:
	_host_away = false
	_vanished = true
	var before := game.online.entries.size()
	game._leave()
	await create_timer(8.0).timeout
	game.menu.host_requested.emit(true)
	await _until(func(): return game._in_game, "the room to open again")
	if game.online.entries.size() < before:
		_note("throws were lost while the room was closed")


func _play_to_the_end(drops: bool, vanish: bool) -> void:
	var idle := 0
	var seen := -1
	_next_drop = 25 + randi() % 20
	while game.state.phase != GameState.Phase.OVER or game._done < game.online.entries.size():
		await process_frame
		if game.online == null and _wifi and game.menu.trouble in ["error_host_left", "error_wifi_unreachable"]:
			_vanished = true
			await create_timer(4.0).timeout
			_join()
			await _until(func(): return game._in_game or game.online == null, "the host to come back")
			continue
		if game.online == null:
			_note("thrown out of the room: " + game.menu.trouble)
			return
		var length := game.online.entries.size()
		idle = 0 if length != seen else idle + 1
		seen = length
		if idle > 3000:
			print("stuck: " + _where() + ", may throw %s, moves %d, shells %d" % [game._may_throw, game._moves.size(), game.shells.mode])
			_note("stuck")
			return
		if drops and length >= _next_drop:
			_next_drop = length + 40 + randi() % 30
			if randf() < 0.5:
				game.online._socket.close()
			else:
				game.online._dropped()
		if vanish and not _vanished and length >= 30:
			_vanished = true
			await _go_away()
			continue
		if _host_away and length >= 30:
			await _close_and_reopen()
			continue
		if game.hud._stand_in.visible:
			_stood_in = true
			game.hud.stand_in_pressed.emit()
			await create_timer(1.0).timeout
			continue
		if game._may_throw and game.shells.mode == Shells.Mode.RESTING:
			game.shells.grab()
			await create_timer(0.3).timeout
			if game.online and game._may_throw:
				if randf() < 0.04:
					game.hud.phrase_chosen.emit(randi() % 6)
				game._let_go()
		elif not game._moves.is_empty():
			var pick := ComputerPlayer.new(ComputerPlayer.Level.SHARP).choose(game.state)
			game._pick(pick)
		if game.board._pieces[game.online.seat][0].position.z < -game.state.config.board_size / 2.0 - 0.1:
			_note("own pieces are off the board")


## Quits to the title mid-game, waits, then comes back from the list of rooms.
func _go_away() -> void:
	var length := game.online.entries.size()
	game._leave()
	await create_timer(60.0).timeout
	if _wifi:
		_join()
	elif game.settings.rooms.is_empty():
		_note("the room was forgotten")
		return
	else:
		var mine: Dictionary = game.settings.rooms[0]
		game.menu.rejoin_requested.emit(mine.code, mine.token)
	await _until(func(): return game._in_game, "the game to come back")
	if game.online.entries.size() <= length:
		_note("nobody stood in while this player was away")


func _until(ready: Callable, what: String) -> void:
	# In real time: a busy computer can take a while over any of these.
	var began := Time.get_ticks_msec()
	var patience := 15000.0 * maxf(1.0, OS.get_environment("PATIENCE").to_float())
	while not ready.call():
		await process_frame
		if Time.get_ticks_msec() - began > patience:
			print("gave up waiting for %s: %s" % [what, _where()])
			quit(1)
			await create_timer(9.0).timeout
	var took := (Time.get_ticks_msec() - began) / 1000.0
	if took > 5.0 and what in ["making a room", "a code to join"]:
		print("slow: %s took %.1f s" % [what, took])


func _where() -> String:
	var o := game.online
	if game.state == null:
		return "no game yet, screen %s, trouble '%s', room %s, seat %d, on line %s" % [game.menu._screen, game.menu.trouble, "none" if o == null else o.code, -1 if o == null else o.seat, o != null and o.on_line]
	return "screen %s open %s, in game %s, session %d, phase %d, turn %d, winner %d, done %d%s, trouble '%s'" % [
		game.menu._screen, game.menu.is_open(), game._in_game, game._session, game.state.phase, game.state.turn, game.state.winner, game._done,
		"" if o == null else ", entries %d, seat %d, on line %s, asking %s, driver %d, again %s, seats %s" % [o.entries.size(), o.seat, o.on_line, o._request, o.driver, o.again, o.seats.map(func(s): return [s.kind, s.here, s.stand_in])],
		game.menu.trouble]


func _digest() -> String:
	return "winner %d after %d entries, end %s" % [game.state.winner, game.online.entries.size(), str(game.state.to_dict()).md5_text().left(10)]


func _note(what: String) -> void:
	problems[what] = problems.get(what, 0) + 1
