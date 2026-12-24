class_name Lesson
extends RefCounted
## Teaches the game by playing it: a short game on the real board, against the
## Buttons, in which every throw is chosen beforehand so that each rule comes up
## in turn. Nothing of it is saved.

const YOU := 0
const THEM := 2
const STEPS := 7

var _game: Game
## The game's session when the lesson began. Another one means it was left.
var _me := -1


func _init(game: Game) -> void:
	_game = game


## The board as the lesson finds it: the usual rules, and two players.
static func first_board() -> GameState:
	return GameState.create(RulesConfig.new(), [YOU, THEM])


func run(me: int) -> void:
	_me = me
	await _game._pause(1.6)
	if await _first_steps() and await _bonus_throws() and await _safe_squares() and await _taking() and await _going_inside():
		await _coming_home()


func _first_steps() -> bool:
	if _left():
		return false
	_game.board.point_out([_game.state.path.homes[YOU]])
	if not await _tell(1, "home"):
		return false
	_say(2, "throw")
	if not await _throw(3):
		return false
	_say(2, "move")
	if not await _move():
		return false
	_say(2, "others")
	return await _throw(2) and await _move()


func _bonus_throws() -> bool:
	_say(3, "your_turn")
	if not await _throw(4):
		return false
	_say(3, "chowka")
	if not await _throw(1):
		return false
	_say(3, "spend")
	while _game.state.phase == GameState.Phase.MOVE:
		if not await _move():
			return false
	return true


func _safe_squares() -> bool:
	_game.hud.hint("")
	_game.hud.show_values([], [], 0)
	_game.board.point_out(_game.state.path.homes + [_game.state.path.centre])
	return await _tell(4, "safe")


## The Buttons have a piece that is nearly round, two squares ahead of one of yours.
func _taking() -> bool:
	if not await _go_on_to([5, 14, 2, 0], [15, 5, 0, 0], false):
		return false
	_say(5, "kadi")
	if not await _throw(2):
		return false
	_say(5, "land_on_it")
	if not await _move(0):
		return false
	_say(5, "took")
	return await _throw(3)


func _going_inside() -> bool:
	_say(6, "inside")
	if not await _move(1):
		return false
	# Time to see where it went, before everything moves on.
	await _game._pause(1.4)
	return not _left()


func _coming_home() -> void:
	if not await _go_on_to([24, 24, 24, 22], [20, 9, 3, 0], true):
		return
	_say(7, "finish")
	if not await _throw(3):
		return
	_say(7, "exact")
	await _game._pause(2.4)
	if _left() or not await _throw(1) or not await _move():
		return
	_say(7, "last")
	if await _throw(2):
		await _move(3)


func _left() -> bool:
	return _me != _game._session


func _say(step: int, key: String) -> void:
	if not _left():
		_game.hud.coach(step, STEPS, "lesson_" + key, false)


## Says something, and waits for Next to be pressed.
func _tell(step: int, key: String) -> bool:
	if _left():
		return false
	_game.hud.coach(step, STEPS, "lesson_" + key, true)
	await _game.hud.coach_next
	if _left():
		return false
	_game.board.clear_marks()
	return true


func _throw(value: int) -> bool:
	if _left():
		return false
	await _game._take_throw(_me, value)
	if _left():
		return false
	await _game._act_out(_game.state.apply_throw(value), _me)
	return not _left()


## Whoever's turn it is moves. With `only`, no other piece can be chosen.
func _move(only := -1) -> bool:
	if _left():
		return false
	var move: Dictionary = await _game._take_move(_me, only)
	if _left():
		return false
	await _game._act_out(_game.state.apply_move(move.piece, move.value, move.pair), _me)
	return not _left()


## Slides the pieces to where they might be some turns later. It is your turn.
func _go_on_to(yours: Array, theirs: Array, inside: bool) -> bool:
	if _left():
		return false
	var state := _game.state
	state.positions[YOU] = yours.duplicate()
	state.positions[THEM] = theirs.duplicate()
	state.kadi[YOU] = inside
	state.kadi[THEM] = inside
	state.pending.clear()
	state.streak = 0
	state.extra_throws = 0
	state.phase = GameState.Phase.THROW
	state.turn = YOU
	_game.hud.hint("")
	_game.hud.show_values([], [], 0)
	_game.board.clear_marks()
	_game.board.refresh_names()
	_game.board.slide()
	await _game._pause(1.1)
	return not _left()
