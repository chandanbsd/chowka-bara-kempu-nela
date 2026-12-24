extends SceneTree
## Pictures of the online screens, with a second player joining from inside the
## same program. The room server must be running.
##   godot --path . --resolution 1600x1000 --script tests/online_shots.gd -- <folder> [kn]

var game: Game
var folder := ""


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0]
	Settings.folder = "user://check_%d_" % OS.get_process_id()
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	if "kn" in args:
		Words.language = "kn"
	game.menu.refresh()
	await create_timer(0.8).timeout
	await _shot("a_title")
	game.menu.open("online")
	await create_timer(0.2).timeout
	await _shot("b_online")
	game.settings.online_seats.assign([0, 1, 0, 0])
	game.menu._mode = "online"
	game.menu.open("players")
	await create_timer(0.2).timeout
	await _shot("c_players")
	game.menu.room_requested.emit()
	while game.online == null or game.online.seat < 0:
		await process_frame
	var buttons := await _friend(game.online.code)
	await create_timer(0.4).timeout
	await _shot("d_lobby")
	var pebbles := await _friend(game.online.code)
	while not game._in_game:
		await process_frame
	await create_timer(2.4).timeout
	buttons.say(2)
	pebbles.say(4)
	await create_timer(0.7).timeout
	game.hud._phrases.visible = true
	await _shot("e_game")
	game.hud._phrases.visible = false
	pebbles.hang_up()
	await create_timer(0.5).timeout
	game.state.turn = 3
	game._nudge.emit()
	await create_timer(0.4).timeout
	await _shot("f_away")
	game.menu.open("pause")
	await create_timer(0.2).timeout
	await _shot("g_pause")
	game._leave()
	game.menu.join_requested.emit("BBBBBB")
	await create_timer(1.0).timeout
	await _shot("h_no_room")
	for file in ["settings.json", "game.json"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.folder + file))
	quit()


func _friend(code: String) -> OnlineRoom:
	var friend := OnlineRoom.new()
	root.add_child(friend)
	friend.join(code)
	while friend.seat < 0:
		await process_frame
	return friend


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join(name + ".png"))
