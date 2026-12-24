class_name Game
extends Node3D
## Ties everything together: camera, turns, input and screens.

signal _threw
signal _moved(move: Dictionary)
## Something changed that an online game may have been waiting for.
signal _nudge

const MENU_EYE := Vector3(3.1, 3.3, 8.8)
const MENU_LOOK := Vector3(-1.55, 0.75, -1.9)

var settings := Settings.new()
var state: GameState
## Who sits in each seat, as in Settings.seats.
var players: Array[int] = []
## Speeds up waiting, for automated checks.
var hurry := 1.0

var room: Room
var board: BoardView
var shells: Shells
var hud: Hud
var menu: Menu
var sounds: Sounds
var camera: Camera3D

## The room, when playing online. Then the room throws the shells, and the game
## is whatever its list of throws and moves says.
var online: OnlineRoom
## The room itself, when it is on this device for friends on the same Wi-Fi.
var hosting: WifiRoom

var _session := 0
## The lesson, while someone is learning the game.
var _lesson: Lesson
## How much of the room's list has been played out on the board.
var _done := 0
var _rng := RandomNumberGenerator.new()
var _computers := {}
var _in_game := false
var _may_throw := false
var _moves: Array[Dictionary] = []
var _value := 0
var _together := false
var _hover := -1
var _camera_blend := 0.0
var _camera_goal := 0.0
var _menu_pose := Transform3D.IDENTITY
var _play_pose := Transform3D.IDENTITY
var _clock := 0.0
var _edges := []
var _look_in := 0.0


func _ready() -> void:
	_rng.randomize()
	if OS.has_feature("mobile"):
		# Smooth enough for a board game, and kinder to the battery than 120.
		Engine.max_fps = 60
	settings.load_file()
	Words.language = settings.language
	sounds = Sounds.new()
	add_child(sounds)
	sounds.volume = 1.0 if settings.sound else 0.0
	room = Room.new()
	room.place_name = settings.place
	add_child(room)
	board = BoardView.new()
	board.sounds = sounds
	add_child(board)
	shells = Shells.new()
	shells.sounds = sounds
	add_child(shells)
	camera = Camera3D.new()
	camera.near = 0.1
	camera.far = 170.0
	add_child(camera)
	hud = Hud.new()
	add_child(hud)
	menu = Menu.new()
	menu.settings = settings
	add_child(menu)
	menu.start_requested.connect(_start)
	menu.lesson_requested.connect(_learn)
	menu.continue_requested.connect(_continue)
	menu.resume_requested.connect(_resume)
	menu.leave_requested.connect(_leave)
	menu.settings_changed.connect(_settings_changed)
	menu.board_changed.connect(func() -> void:
		if not menu.can_continue:
			_set_out_title())
	menu.room_requested.connect(func() -> void: _open_room().make(settings.rules, settings.online_seats))
	menu.join_requested.connect(func(code: String) -> void: _open_room().join(code))
	menu.rejoin_requested.connect(func(code: String, token: String) -> void: _open_room().rejoin(code, token))
	menu.host_requested.connect(_host_nearby)
	menu.nearby_join_requested.connect(func(code: String) -> void: _open_room().join_nearby(code, settings.wifi_token))
	menu.start_now_requested.connect(func() -> void: online.start_now())
	menu.again_requested.connect(func() -> void: online.ask_again())
	menu.room_left.connect(_leave_room)
	hud.phrase_chosen.connect(func(phrase: int) -> void: online.say(phrase))
	hud.stand_in_pressed.connect(func() -> void: online.stand_in(state.turn))
	hud.menu_pressed.connect(_open_pause)
	hud.value_chosen.connect(_choose_value)
	hud.pair_toggled.connect(func(on: bool) -> void:
		_together = on
		_choose_value(_value))
	get_viewport().size_changed.connect(_resized)
	_resized()
	_show_title()


func _show_title() -> void:
	_in_game = false
	board.view_seat = 0
	board.notes = ["", "", "", ""]
	_camera_goal = 0.0
	hud.visible = false
	_set_out_title()
	menu.open("title")
	sounds.start_drone()


## Pieces wait on the board behind the title: an unfinished game, if there is one.
func _set_out_title() -> void:
	var saved := settings.load_game()
	menu.can_continue = not saved.is_empty()
	var rules := RulesConfig.new()
	rules.board_size = settings.rules.board_size
	_set_out(saved.state if menu.can_continue else GameState.create(rules, [0, 1, 2, 3]))
	board.hide_names()


## Puts a game's board, pieces and shells on the floor.
func _set_out(game: GameState) -> void:
	room.set_board_size(game.config.board_size)
	shells.set_count(game.config.shell_count())
	board.ink = room.place.ink
	board.accent = room.place.accent
	board.goal = room.place.goal
	board.show_game(game)
	_resized()


## The same game somewhere else.
func _change_place() -> void:
	# A phone needs a moment to build the new place. Let the menu answer first.
	for i in 2:
		await get_tree().process_frame
	if settings.place == room.place_name:
		return
	room.set_place(settings.place)
	board.ink = room.place.ink
	board.accent = room.place.accent
	board.goal = room.place.goal
	board.clear_marks()
	if _in_game:
		board.refresh_names()
		if not _moves.is_empty():
			board.mark_choices(_movable())


func _settings_changed() -> void:
	settings.save_file()
	sounds.volume = 1.0 if settings.sound else 0.0
	if settings.place != room.place_name:
		_change_place()
	if _in_game:
		if online:
			_note_seats()
			hud.set_online(true)
			_nudge.emit()
		elif _lesson:
			board.notes[Lesson.YOU] = Words.say("you")
		hud.refresh_coach()
		board.refresh_names()
		_refresh_prompt()


func _start() -> void:
	players = settings.seats.duplicate()
	var rules := RulesConfig.from_dict(settings.rules.to_dict())
	_begin(GameState.create(rules, settings.active_seats()))


func _continue() -> void:
	var saved := settings.load_game()
	if saved.is_empty():
		return
	players = saved.players
	_begin(saved.state)


func _begin(game: GameState) -> void:
	_sit_down(game)
	_show_board()
	_run(_session)


func _learn() -> void:
	players = [0, 4, 2, 4]
	_sit_down(Lesson.first_board())
	board.notes[Lesson.YOU] = Words.say("you")
	_lesson = Lesson.new(self)
	_show_board()
	_lesson.run(_session)


func _sit_down(game: GameState) -> void:
	_stop_waiting()
	state = game
	_computers.clear()
	for seat in state.seats:
		if players[seat] in [1, 2, 3]:
			_computers[seat] = ComputerPlayer.new(players[seat] - 1)
	board.view_seat = 0
	board.notes = ["", "", "", ""]


func _show_board() -> void:
	menu.close()
	hud.visible = true
	hud.set_online(online != null)
	hud.show_values([], [], 0)
	hud.hint("")
	_set_out(state)
	_in_game = true
	_camera_goal = 1.0
	sounds.stop_drone()


func _resume() -> void:
	menu.close()


func _leave() -> void:
	if online and state.phase == GameState.Phase.OVER:
		settings.forget_room(online.token)
		if hosting:
			WifiRoom.forget_saved()
	_close_room()
	_stop_waiting()
	_show_title()


## Ends whatever the last game was waiting for.
func _stop_waiting() -> void:
	_session += 1
	_may_throw = false
	_moves = []
	board.clear_marks()
	_threw.emit()
	_moved.emit({})
	_nudge.emit()
	_lesson = null
	hud.hide_coach()
	if shells.mode == Shells.Mode.HELD:
		shells.lie_down()


## The game itself: throw, move, repeat.
func _run(me: int) -> void:
	await _pause(0.9)
	while me == _session and state.phase != GameState.Phase.OVER:
		settings.save_game(state, players)
		board.refresh_names()
		var events: Array[Dictionary]
		if state.phase == GameState.Phase.THROW:
			var value: int = await _take_throw(me)
			if me != _session:
				return
			events = state.apply_throw(value)
		else:
			var move: Dictionary = await _take_move(me)
			if me != _session:
				return
			events = state.apply_move(move.piece, move.value, move.pair)
			if events.is_empty():
				continue
		await _act_out(events, me)
	if me == _session:
		settings.forget_game()


func _open_room() -> OnlineRoom:
	_close_room()
	online = OnlineRoom.new()
	add_child(online)
	online.joined.connect(_room_joined)
	online.started.connect(_room_started)
	online.seats_changed.connect(_room_changed)
	online.line_changed.connect(_room_changed)
	online.entries_changed.connect(_nudge.emit)
	online.failed.connect(_room_failed)
	online.said.connect(func(seat: int, phrase: int) -> void:
		if _in_game:
			hud.bubble(Words.say("phrase_%d" % clampi(phrase, 0, 5)), camera.unproject_position(board.name_spot(seat))))
	menu.room = online
	return online


## Opens a room on this device and takes a seat in it.
func _host_nearby(old_one: bool) -> void:
	var joining := _open_room()
	var codes := WifiCode.own_codes()
	if codes.is_empty():
		joining.nearby = true
		_room_failed("no_wifi")
		return
	hosting = WifiRoom.new()
	add_child(hosting)
	if not (hosting.reopen() if old_one else hosting.open(settings.rules, settings.online_seats)):
		joining.nearby = true
		_room_failed("wifi_busy")
		return
	joining.join_own(hosting, codes)


func _close_room(for_good := false) -> void:
	if online == null:
		return
	online.hang_up(for_good)
	online = null
	menu.room = null
	if hosting:
		hosting.shut()
		hosting = null


## Gives up the seat while still waiting for the game to start.
func _leave_room() -> void:
	if online:
		settings.forget_room(online.token)
	_close_room(true)
	_stop_waiting()
	_show_title()


func _room_joined() -> void:
	if not online.nearby:
		settings.remember_room(online.code, online.token)
	if online.is_started and not _in_game:
		_room_started()
	elif not online.is_started:
		menu.open("lobby")


## Sets the board out, and plays quietly through anything already done.
func _room_started() -> void:
	_stop_waiting()
	var seats: Array[int] = []
	_computers.clear()
	for seat in 4:
		if online.seats[seat].kind != 4:
			seats.append(seat)
	state = GameState.create(online.rules, seats)
	_done = 0
	board.view_seat = online.seat
	_catch_up()
	_note_seats()
	_show_board()
	_run_online(_session)


func _room_changed() -> void:
	if _in_game:
		_note_seats()
		board.refresh_names()
		if menu.is_open():
			menu.refresh()
		_nudge.emit()
	elif menu.is_open():
		menu.refresh()


func _room_failed(reason: String) -> void:
	if reason in ["no_room", "not_yours"]:
		settings.forget_room(online.token)
	var screen := "wifi" if online.nearby else "online"
	_close_room()
	_stop_waiting()
	_show_title()
	menu.trouble = "error_" + (reason if Words.TEXT.has("error_" + reason) else "unreachable")
	menu.open(screen)


func _note_seats() -> void:
	for seat in 4:
		var who: Dictionary = online.seats[seat]
		board.notes[seat] = ""
		if seat == online.seat:
			board.notes[seat] = Words.say("you")
		elif who.kind == 0 and not who.here:
			board.notes[seat] = Words.say("away")


func _catch_up() -> void:
	while _done < online.entries.size():
		_apply(online.entries[_done])
		_done += 1


## Anything the rules do not allow is skipped, on every device alike.
func _apply(entry: Dictionary) -> Array[Dictionary]:
	if entry.seat != state.turn:
		return []
	if entry.t == "throw":
		return state.apply_throw(entry.value)
	return state.apply_move(entry.piece, entry.value, entry.pair)


## The same game, with the room's list in place of local throws and moves.
func _run_online(me: int) -> void:
	if state.phase == GameState.Phase.OVER:
		# Came back to a game that finished without this device.
		menu.open("winner", state.winner)
		return
	await _pause(0.9)
	while me == _session and state.phase != GameState.Phase.OVER:
		if online.entries.size() - _done > 6:
			# Too far behind to act it all out.
			_catch_up()
			shells.lie_down()
			board.show_game(state)
			if state.phase == GameState.Phase.OVER:
				_celebrate(state.winner)
			continue
		if _done < online.entries.size():
			_may_throw = false
			_moves = []
			hud.offer_stand_in(false)
			var entry := online.entries[_done]
			_done += 1
			if not await _show_entry(entry, me):
				return
			continue
		board.refresh_names()
		if online.is_computer(state.turn) and online.driver == online.seat and not online.is_asking() and online.on_line:
			hud.hint(Words.say("thinking", Words.say("seat_%d" % state.turn)))
			await _pause(0.5)
			if me != _session:
				return
			if _done == online.entries.size() and not online.is_asking():
				_play_for_computer()
			if _done < online.entries.size():
				continue
		else:
			_prompt_online()
		await _nudge


func _play_for_computer() -> void:
	if state.phase == GameState.Phase.THROW:
		online.ask({"t": "throw", "seat": state.turn})
		return
	var pick := ComputerPlayer.new(online.computer_level(state.turn)).choose(state)
	online.ask({"t": "move", "seat": state.turn, "piece": pick.piece, "value": pick.value, "pair": pick.pair})


## Says whose turn it is, and lets this player act if it is theirs.
func _prompt_online() -> void:
	var name := Words.say("seat_%d" % state.turn)
	var who: Dictionary = online.seats[state.turn]
	var gone: bool = who.kind == 0 and not who.here and not who.stand_in
	hud.offer_stand_in(gone and online.on_line and state.turn != online.seat)
	if not online.on_line:
		hud.hint(Words.say("reconnecting"))
		return
	if online.is_asking():
		return
	if state.turn != online.seat:
		_may_throw = false
		_moves = []
		board.clear_marks()
		hud.show_values(state.pending, [], 0)
		if gone:
			hud.hint(Words.say("waiting_for_away", name))
		else:
			hud.hint(Words.say("thinking" if online.is_computer(state.turn) else "waiting_for", name))
	elif state.phase == GameState.Phase.THROW:
		if not _may_throw:
			hud.show_values(state.pending, [], 0)
		_may_throw = true
		_refresh_prompt()
	elif _moves.is_empty():
		_moves = state.legal_moves()
		_together = false
		_choose_value(_value if _value in _values_of(_moves) else _values_of(_moves)[0])
		_refresh_prompt()


## Acts out one line of the room's list. False if the game was left meanwhile.
func _show_entry(entry: Dictionary, me: int) -> bool:
	var trial := state.clone()
	var allowed: bool = entry.seat == state.turn and (trial.phase == GameState.Phase.THROW) == (entry.t == "throw")
	if not allowed:
		return true
	board.clear_marks()
	if entry.t == "throw":
		hud.show_values(state.pending, [], 0)
		while shells.mode == Shells.Mode.FLYING:
			await shells.landed
		if shells.mode == Shells.Mode.RESTING:
			shells.grab()
			await _pause(0.45)
		if me != _session:
			return false
		hud.hint("")
		shells.let_go(state.config.mouths_for(entry.value))
		await shells.landed
	elif entry.seat != online.seat:
		if trial.apply_move(entry.piece, entry.value, entry.pair).is_empty():
			return true
		hud.show_values(state.pending, _values_of(state.legal_moves()), entry.value)
		board.mark_choices([entry.piece])
		await _pause(0.40)
	if me != _session:
		return false
	hud.hint("")
	var events := _apply(entry)
	await _act_out(events, me)
	return me == _session


## The player let go of the shells.
func _let_go() -> void:
	if online == null:
		_threw.emit()
	elif not online.is_asking():
		_may_throw = false
		online.ask({"t": "throw", "seat": online.seat})
		_nudge.emit()


## The player chose a piece.
func _pick(move: Dictionary) -> void:
	if online == null:
		_moved.emit(move)
	elif not online.is_asking():
		_moves = []
		board.clear_marks()
		hud.hint("")
		online.ask({"t": "move", "seat": online.seat, "piece": move.piece, "value": move.value, "pair": move.pair})
		_nudge.emit()


## Waits for a throw and lets the shells fall. A lesson says how they land.
func _take_throw(me: int, chosen := 0) -> int:
	while shells.mode == Shells.Mode.FLYING:
		await shells.landed
	if me != _session:
		return 0
	hud.show_values(state.pending, [], 0)
	if _computers.has(state.turn):
		hud.hint(Words.say("thinking", Words.say("seat_%d" % state.turn)))
		await _pause(0.45)
		if me != _session:
			return 0
		shells.grab()
		await _pause(0.55)
		if me != _session:
			return 0
	else:
		_may_throw = true
		_refresh_prompt()
		await _threw
		_may_throw = false
		if me != _session:
			return 0
		hud.hint("")
	var value := chosen if chosen > 0 else state.config.roll(_rng)
	shells.let_go(state.config.mouths_for(value))
	await shells.landed
	return value


## Waits for a move. A lesson may allow one piece only.
func _take_move(me: int, only := -1) -> Dictionary:
	var open := state.legal_moves()
	if only >= 0:
		open = open.filter(func(m): return m.piece == only)
	if _computers.has(state.turn):
		hud.hint(Words.say("thinking", Words.say("seat_%d" % state.turn)))
		hud.show_values(state.pending, _values_of(open), 0)
		await _pause(0.45)
		if me != _session:
			return {}
		var pick: Dictionary = _computers[state.turn].choose(state)
		hud.show_values(state.pending, _values_of(open), pick.value)
		board.mark_choices([pick.piece])
		await _pause(0.40)
		return pick
	_moves = open
	_together = false
	_choose_value(_value if _value in _values_of(open) else _values_of(open)[0])
	_refresh_prompt()
	var move: Dictionary = await _moved
	_moves = []
	hud.hint("")
	return move


func _act_out(events: Array[Dictionary], me: int) -> void:
	for event in events:
		match event.type:
			"throw":
				hud.show_values(state.pending if not state.pending.is_empty() else [event.value], [], 0)
				if event.bonus:
					sounds.play("chowka" if event.value == state.config.shell_count() else "bara", 0.8)
					hud.shout(Words.throw_name(event.value, state.config), 120, Look.TURMERIC, 0.7)
					await _pause(0.85)
				else:
					hud.shout(Words.throw_name(event.value, state.config), 84, Look.CREAM, 0.35)
					await _pause(0.45)
			"forfeit":
				sounds.play("lost", 0.8)
				hud.show_values([], [], 0)
				hud.hint(Words.say("forfeit"))
				await _pause(1.7)
			"stuck":
				hud.hint(Words.say("stuck"))
				await _pause(1.2)
			"move":
				await board.walk(event)
			"capture":
				hud.shout(Words.say("kadi"), 120, Look.TURMERIC, 0.6)
				sounds.play("kadi", 0.8)
				await board.send_home(event.seat, event.piece)
			"kadi":
				board.refresh_names()
				if state.config.kadi_required:
					hud.hint(Words.say("inner_open"))
					await _pause(1.1)
			"home":
				sounds.play("home", 0.8)
				await _pause(0.4)
			"win":
				_celebrate(event.seat)
				return
		if me != _session:
			return


func _celebrate(seat: int) -> void:
	hud.hint("")
	hud.show_values([], [], 0)
	if online == null and _lesson == null:
		settings.forget_game()
	sounds.play("win", 1.0)
	hud.hide_coach()
	hud.shout(Words.say("win", Words.say("seat_%d" % seat)), 84, Look.TURMERIC, 1.6, not _tall())
	room.shower_petals()
	var me := _session
	await _pause(2.4)
	if me == _session and state.phase == GameState.Phase.OVER:
		menu.open("winner" if _lesson == null else "learnt", seat)


func _refresh_prompt() -> void:
	if _may_throw:
		if state.pending.is_empty() and state.streak == 0:
			hud.hint(Words.say("shake"))
		else:
			hud.hint(Words.say("again"))
	elif not _moves.is_empty():
		hud.hint(Words.say("choose_value" if _values_of(_moves).size() > 1 else "choose"))
		_choose_value(_value)


func _choose_value(value: int) -> void:
	if _moves.is_empty():
		return
	_value = value
	_hover = -1
	var pair_possible := _moves.any(func(m): return m.value == value and m.pair)
	if not pair_possible:
		_together = false
	elif not _moves.any(func(m): return m.value == value and not m.pair):
		_together = true
	hud.show_values(state.pending, _values_of(_moves), value, pair_possible, _together)
	board.mark_choices(_movable())


func _movable() -> Array:
	return _moves.filter(func(m): return m.value == _value and m.pair == _together).map(func(m): return m.piece)


func _values_of(moves: Array[Dictionary]) -> Array:
	var values := []
	for move in moves:
		if move.value not in values:
			values.append(move.value)
	return values


## Escape, or the Back button on Android.
func _go_back() -> void:
	if menu.is_open():
		menu.go_back()
	elif _in_game:
		_open_pause()


func _open_pause() -> void:
	if shells.mode == Shells.Mode.HELD and _may_throw:
		# Letting go would go unnoticed behind the menu.
		shells.lie_down()
	menu.open("pause")


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and menu:
		if menu.is_open() and menu.is_first_screen():
			# As Android does it: step aside, and be there when called back.
			if Engine.has_singleton("AndroidRuntime"):
				Engine.get_singleton("AndroidRuntime").getActivity().moveTaskToBack(true)
			else:
				get_tree().quit()
		else:
			_go_back()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_go_back()
		return
	if not _in_game or menu.is_open():
		return
	if event is InputEventKey and event.keycode == KEY_SPACE and not event.echo:
		if event.pressed and _may_throw:
			shells.grab()
		elif not event.pressed and shells.mode == Shells.Mode.HELD and _may_throw:
			_let_go()
		return
	if event is InputEventMouseMotion:
		_point_at(_floor_point(event.position))
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var point := _floor_point(event.position)
		if event.pressed:
			if _may_throw and shells.covers(point):
				shells.grab()
			else:
				_point_at(point)
		elif _may_throw and shells.mode == Shells.Mode.HELD:
			_let_go()
		elif not _moves.is_empty():
			_point_at(point)
			if _hover >= 0:
				var picked := _hover
				_hover = -1
				_pick({"piece": picked, "value": _value, "pair": _together})


## Shows where the piece under the finger or cursor would go.
func _point_at(point: Vector3) -> void:
	if _moves.is_empty():
		return
	var piece := board.piece_near(point, _movable())
	if piece == _hover:
		return
	_hover = piece
	if piece < 0:
		board.clear_trail()
		return
	var trial := state.clone()
	var events := trial.apply_move(piece, _value, _together)
	board.show_trail(events[0].route, state.turn, piece)


func _floor_point(screen: Vector2) -> Vector3:
	var from := camera.project_ray_origin(screen)
	var ray := camera.project_ray_normal(screen)
	if ray.y > -0.01:
		return Vector3(999, 0, 999)
	return from + ray * ((0.08 - from.y) / ray.y)


func _pause(seconds: float) -> void:
	await get_tree().create_timer(seconds * hurry).timeout


func _process(delta: float) -> void:
	_clock += delta
	_watch_edges(delta)
	_camera_blend = move_toward(_camera_blend, _camera_goal, delta / 1.7)
	var t := smoothstep(0.0, 1.0, _camera_blend)
	var sway := Vector3(sin(_clock * 0.17) * 0.35, sin(_clock * 0.13) * 0.10, 0) * (1.0 - t)
	var from := _menu_pose
	from.origin += sway
	from = from.looking_at(MENU_LOOK + _menu_shift(), Vector3.UP)
	camera.transform = from.interpolate_with(_play_pose, t)
	camera.fov = lerpf(_menu_fov(), 34.0, t)
	var beside := shells.area.get_center()
	hud.shout_at = camera.unproject_position(Vector3(beside.x, 0, shells.area.end.y + (-0.35 if _tall() else 0.45)))
	# Beyond this range nothing casts a shadow, and the back wall needs one.
	# Phones have less detail to spread over it, so theirs reaches only that far.
	room.sun.directional_shadow_max_distance = lerpf(60.0 if room.place.rich else 34.0, camera.position.length() + 5.0, t)
	room.sun.shadow_blur = lerpf(room.place.far_blur, room.place.near_blur, t)


## A phone reports the space around its camera a little after it has been
## turned, and says nothing at all if it was turned while the game was away.
func _watch_edges(delta: float) -> void:
	_look_in -= delta
	if _look_in > 0.0 or not OS.has_feature("mobile"):
		return
	_look_in = 0.4
	var now := [DisplayServer.get_display_safe_area(), get_window().size]
	if now != _edges:
		_edges = now
		_resized()


func _tall() -> bool:
	var size := get_viewport().get_visible_rect().size
	return size.y > size.x


func _menu_shift() -> Vector3:
	return Vector3(1.0, -1.1, 1.2) if _tall() else Vector3.ZERO


func _menu_fov() -> float:
	return 52.0 if _tall() else 40.0


func _resized() -> void:
	var window := get_window()
	if window == null:
		return  # closing
	var tall := window.size.y > window.size.x
	var base := Vector2(640, 1000) if tall else Vector2(1060, 680)
	window.content_scale_size = Vector2i.ZERO
	window.content_scale_factor = minf(window.size.x / base.x, window.size.y / base.y)
	if OS.has_feature("mobile"):
		# Pixels in one point, the size that fingers are measured in.
		var density := DisplayServer.screen_get_dpi() / 160.0 if OS.has_feature("android") else DisplayServer.screen_get_scale()
		var points := window.content_scale_factor / density
		Look.button_height = clampf(44.0 / points, 54.0, 70.0)
		hud.fit_fingers()
	var edge := room.board_size * Room.square_width(room.board_size) / 2.0
	var extent := edge + 0.50
	if tall:
		shells.set_area(Rect2(-2.2, edge + 1.10, 4.4, 3.2))
	else:
		# Six shells need a little more room to come to rest in.
		shells.set_area(Rect2(edge + 0.85, -1.55, 3.2, 3.3) if room.board_size == 5 else Rect2(edge + 0.80, -1.75, 3.6, 3.7))
	_play_pose = _frame([Rect2(-extent, -extent - 0.1, extent * 2.0, extent * 2.0 + 0.1), shells.area.grow(0.1)], 74.0 if tall else 59.0)
	_menu_pose = Transform3D(Basis.IDENTITY, MENU_EYE + (Vector3(-1.2, 2.6, 2.4) if tall else Vector3.ZERO))
	var scale_ui := Vector2(get_viewport().get_visible_rect().size) / Vector2(window.size)
	var safe := DisplayServer.get_display_safe_area()
	if OS.has_feature("mobile") and safe.size.x > 0:
		var screen := DisplayServer.screen_get_size()
		var margins := Vector4(safe.position.x, safe.position.y, screen.x - safe.end.x, screen.y - safe.end.y) * scale_ui.x
		hud.set_safe_margins(margins)
		menu.set_safe_margins(margins)


## Finds the closest camera, tilted by `pitch` degrees, that shows all of
## `areas` with room at the bottom for the prompts.
func _frame(areas: Array[Rect2], pitch: float) -> Transform3D:
	var size := get_viewport().get_visible_rect().size
	var tan_y := tan(deg_to_rad(34.0) / 2.0)
	var tan_x := tan_y * size.x / size.y
	var low := -1.0 + 2.0 * (0.150 if size.y > size.x else 0.195)
	# In a lesson, a phone held upright has the guide above the board.
	var high := 1.0 - 2.0 * ((0.190 if _lesson else 0.085) if size.y > size.x else 0.030)
	var wide := 1.0 - 0.02
	var angle := deg_to_rad(pitch)
	var back := Vector3(0, sin(angle), cos(angle))
	var middle := areas[0].merge(areas[1]).get_center()
	var target := Vector3(middle.x, 0, middle.y)
	var corners := []
	for area in areas:
		for corner in [area.position, area.end, Vector2(area.position.x, area.end.y), Vector2(area.end.x, area.position.y)]:
			corners.append(Vector3(corner.x, 0, corner.y))
	var pose := Transform3D.IDENTITY
	var distance := 14.0
	for i in 60:
		pose = Transform3D(Basis.IDENTITY, target + back * distance).looking_at(target, Vector3.UP)
		var bottom := INF
		var top := -INF
		var left := INF
		var right := -INF
		for corner in corners:
			var p: Vector3 = pose.affine_inverse() * corner
			bottom = minf(bottom, p.y / -p.z / tan_y)
			top = maxf(top, p.y / -p.z / tan_y)
			left = minf(left, p.x / -p.z / tan_x)
			right = maxf(right, p.x / -p.z / tan_x)
		var fill := maxf((right - left) * 0.5 / wide, (top - bottom) / (high - low))
		distance *= lerpf(1.0, fill, 0.6)
		target.x += (left + right) * 0.5 * tan_x * distance * 0.6
		target.z += ((bottom + top) * 0.5 - (low + high) * 0.5) * -tan_y * distance / sin(angle) * 0.6
	return pose
