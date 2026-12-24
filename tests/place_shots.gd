extends SceneTree
## Pictures of every place and board size, at the title and in play.
##   godot --path . --resolution 1600x1000 --script tests/place_shots.gd -- <folder> [places=hampi,bidar] [sizes=5,7] [views=title,play,scene] [phone]
## `scene` is a view with no words or buttons, for showing the places off.

var game: Game


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var places := ["kempu_nela"]
	var sizes := ["5", "7"]
	var views := ["title", "play"]
	for arg in args:
		if arg.begins_with("places="):
			places = Array(arg.trim_prefix("places=").split(","))
		elif arg.begins_with("sizes="):
			sizes = Array(arg.trim_prefix("sizes=").split(","))
		elif arg.begins_with("views="):
			views = Array(arg.trim_prefix("views=").split(","))
	Settings.folder = "user://check_%d_" % OS.get_process_id()
	if "phone" in args:
		Look.button_height = 70.0
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.sounds.volume = 0.0
	Words.language = "en"
	for place in places:
		for size in sizes:
			await _show(place, int(size), views, args[0])
	for file in ["settings.json", "game.json"]:
		if FileAccess.file_exists(Settings.folder + file):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.folder + file))
	quit()


func _show(place: String, size: int, views: Array, folder: String) -> void:
	game._stop_waiting()
	game.settings.rules.board_size = size
	if "place" in game.settings:
		game.settings.place = place
		game._settings_changed()
	if "title" in views:
		game._show_title()
		game._camera_blend = 0.0
		await _shot(folder, "%s_%d_title" % [place, size])
	if "play" in views:
		var seats: Array[int] = [0, 1, 2, 3]
		var rules := RulesConfig.new()
		rules.board_size = size
		game.state = GameState.create(rules, seats)
		game.players = [0, 2, 2, 2]
		var places := [[14, 19, 5, 0], [7, 0, 0, 17], [3, 11, 24, 0], [0, 9, 2, 21]] if size == 5 else [[5, 13, 22, 0, 0, 31], [7, 0, 0, 0, 28, 44], [3, 17, 30, 0, 48, 0], [0, 9, 2, 0, 35, 0]]
		for seat in 4:
			game.state.positions[seat] = places[seat].duplicate()
			game.state.kadi[seat] = seat != 3
		game.state.phase = GameState.Phase.MOVE
		game.state.pending.assign([4, 2])
		game._show_board()
		game._camera_blend = 1.0
		game.shells.lie_down()
		game._moves = game.state.legal_moves()
		game._choose_value(4)
		game._refresh_prompt()
		await process_frame
		game._point_at(game.board.piece_position(0, 1 if size == 7 else 2))
		await _shot(folder, "%s_%d_play" % [place, size])
		game._moves = []


	if "scene" in views:
		game._stop_waiting()
		game._show_title()
		game.menu.visible = false
		game.set_process(false)
		game.room.sun.directional_shadow_max_distance = 36.0
		game.camera.fov = 40.0
		game.camera.look_at_from_position(Vector3(2.7, 3.7, 9.0), Vector3(0.75, 1.15, -0.4))
		await _shot(folder, "%s_%d_scene" % [place, size])
		game.set_process(true)
		game.menu.visible = true


func _shot(folder: String, name: String) -> void:
	for i in 24:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join(name + ".png"))
