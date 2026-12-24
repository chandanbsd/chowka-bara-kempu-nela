extends SceneTree
## Pictures of a crowded late game, a capture and a win:
##   godot --path . --resolution 1600x1000 --script tests/ending.gd -- <folder>

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	Settings.folder = "user://check_%d_" % OS.get_process_id()
	var game: Game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.settings.seats.assign([0, 1, 1, 1])
	game.players = game.settings.seats.duplicate()
	var state := GameState.create(RulesConfig.new(), [0, 1, 2, 3])
	state.positions = [[24, 24, 24, 21], [24, 18, 4, 0], [6, 17, 0, 0], [24, 12, 13, 24]]
	state.kadi.assign([true, true, true, true])
	state.phase = GameState.Phase.MOVE
	state.pending.assign([3])
	game._begin(state)
	await create_timer(3.2).timeout
	await _shot(folder, "late_game")
	game._moved.emit({"piece": 3, "value": 3, "pair": false})
	await create_timer(2.6).timeout
	await _shot(folder, "win")
	await create_timer(2.2).timeout
	await _shot(folder, "winner_screen")
	game._leave()
	for file in ["settings.json", "game.json"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.folder + file))
	quit()


func _shot(folder: String, name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join(name + ".png"))
