extends SceneTree
## Pictures of the menus and the same-Wi-Fi screens. Needs no server.
##   godot --path . --resolution 1600x1000 --script tests/menu_shots.gd -- <folder> [kn] [phone]

var game: Game
var folder := ""


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0]
	Settings.folder = "user://check_%d_" % OS.get_process_id()
	OS.set_environment("KEMPU_NELA_WIFI_PORT", str(29000 + OS.get_process_id() % 900))
	if "phone" in args:
		Look.button_height = 70.0
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	Words.language = "kn" if "kn" in args else "en"
	game.menu.can_continue = true
	game.menu.refresh()
	await create_timer(0.8).timeout
	await _shot("a_title")
	for screen in ["help", "about", "licences", "place", "players", "rules"]:
		game.menu.open(screen)
		await create_timer(0.2).timeout
		await _shot("a_" + screen)
	game.settings.rules.board_size = 7
	for screen in ["players", "rules"]:
		game.menu.open(screen)
		await create_timer(0.2).timeout
		await _shot("a_%s_7" % screen)
	game.settings.rules.board_size = 5
	game.menu.open("wifi")
	await create_timer(0.2).timeout
	await _shot("b_wifi")
	game.settings.online_seats.assign([0, 1, 0, 0])
	game.menu.open("players")
	game.menu.host_requested.emit(false)
	while game.online == null or game.online.seat < 0:
		await process_frame
	game.online.own_codes = [game.online.code, "BCDFGH"]
	game.menu.refresh()
	await create_timer(0.3).timeout
	await _shot("c_lobby")
	game.online.start_now()
	await create_timer(1.6).timeout
	game.hud.fit_fingers()
	await _shot("c_game")
	game.menu.open("pause")
	await create_timer(0.2).timeout
	await _shot("c_pause")
	game._leave()
	game.menu.trouble = "error_wifi_unreachable"
	game.menu.open("wifi")
	await create_timer(0.2).timeout
	await _shot("d_trouble")
	WifiRoom.forget_saved()
	for file in ["settings.json", "game.json"]:
		if FileAccess.file_exists(Settings.folder + file):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.folder + file))
	quit()


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join(name + ".png"))
