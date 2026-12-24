extends SceneTree
## Every way of not getting into a room should be explained on screen.
## The room server must be running.

var bad := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	Settings.folder = "user://check_%d_" % OS.get_process_id()
	var game: Game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame

	game.menu.join_requested.emit("BBBBBB")
	await _expect(game, "error_no_room", "a wrong code")

	var full := await _host([0, 4, 0, 4])
	var friend := await _join(full.code)
	game.menu.join_requested.emit(full.code)
	await _expect(game, "error_started", "a game already begun")

	game.menu.rejoin_requested.emit(full.code, "ab".repeat(20))
	await _expect(game, "error_not_yours", "a seat that is not yours")

	var lobby := await _host([0, 4, 0, 0])
	game.menu.join_requested.emit(lobby.code)
	await _screen(game, "lobby")
	var mine: Dictionary = game.settings.rooms[0]
	var twin := OnlineRoom.new()
	root.add_child(twin)
	twin.rejoin(mine.code, mine.token)
	await _expect(game, "error_elsewhere", "the same seat opened twice")
	twin.hang_up(true)

	var closing := await _host([0, 4, 0, 0])
	game.menu.join_requested.emit(closing.code)
	await _screen(game, "lobby")
	closing.hang_up(true)
	await _expect(game, "error_no_room", "the maker closing the room")
	_check(game.settings.rooms.all(func(r): return r.code != closing.code), "a closed room is forgotten")

	OS.set_environment("KEMPU_NELA_SERVER", "http://127.0.0.1:9")
	game.menu.join_requested.emit("BBBBBB")
	await _expect(game, "error_unreachable", "joining with no server")
	game.menu.room_requested.emit()
	await _expect(game, "error_unreachable", "making a room with no server")

	friend.hang_up()
	for file in ["settings.json", "game.json"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.folder + file))
	print("%s" % ("all explained" if bad == 0 else "%d wrong" % bad))
	quit(1 if bad else 0)


func _host(kinds: Array) -> OnlineRoom:
	var made := OnlineRoom.new()
	root.add_child(made)
	var seats: Array[int] = []
	seats.assign(kinds)
	made.make(RulesConfig.new(), seats)
	while made.seat < 0:
		await process_frame
	return made


func _join(code: String) -> OnlineRoom:
	var made := OnlineRoom.new()
	root.add_child(made)
	made.join(code)
	while made.seat < 0:
		await process_frame
	return made


func _screen(game: Game, name: String) -> void:
	var until := Time.get_ticks_msec() + 5000
	while game.menu._screen != name and Time.get_ticks_msec() < until:
		await process_frame
	_check(game.menu._screen == name, "reached the %s screen (at %s, %s)" % [name, game.menu._screen, game.menu.trouble])


func _expect(game: Game, trouble: String, what: String) -> void:
	var until := Time.get_ticks_msec() + 6000
	while game.menu.trouble != trouble and Time.get_ticks_msec() < until:
		await process_frame
	_check(game.menu.trouble == trouble and game.menu._screen == "online", "%s says %s (got '%s' on %s)" % [what, trouble, game.menu.trouble, game.menu._screen])
	game.menu.open("title")


func _check(ok: bool, what: String) -> void:
	print("%s  %s" % ["ok   " if ok else "FAIL ", what])
	bad += int(not ok)
