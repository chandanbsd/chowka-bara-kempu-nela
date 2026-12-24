class_name GameState
extends RefCounted
## The whole game, with no graphics and no randomness of its own.
##
## Two things change it: apply_throw() and apply_move(). Both return a list of
## events for the screen to act out. Throws are handed in from outside, so the
## same code serves local play, computer players, saved games and online rooms.

enum Phase { THROW, MOVE, OVER }

const WAITING := -1

var config: RulesConfig
var path: BoardPath
var seats: Array[int] = []
## positions[seat][piece] is an index on that seat's route, or WAITING.
var positions: Array = [[], [], [], []]
var kadi: Array[bool] = [false, false, false, false]
var turn := 0
var phase := Phase.THROW
var pending: Array[int] = []
var streak := 0
var extra_throws := 0
var winner := -1


static func create(rules: RulesConfig, active_seats: Array[int]) -> GameState:
	assert(active_seats.size() >= 2)
	var state := GameState.new()
	state.config = rules
	state.path = BoardPath.new(rules.board_size)
	state.seats = active_seats.duplicate()
	state.turn = active_seats[0]
	for seat in active_seats:
		for i in rules.pieces_per_player():
			state.positions[seat].append(state._start_index())
	return state


func clone() -> GameState:
	var copy := GameState.new()
	copy.config = config
	copy.path = path
	copy.seats = seats
	copy.positions = positions.duplicate(true)
	copy.kadi = kadi.duplicate()
	copy.turn = turn
	copy.phase = phase
	copy.pending = pending.duplicate()
	copy.streak = streak
	copy.extra_throws = extra_throws
	copy.winner = winner
	return copy


func is_home(seat: int, piece: int) -> bool:
	return positions[seat][piece] == path.last_index


func pieces_home(seat: int) -> int:
	return positions[seat].count(path.last_index)


func apply_throw(value: int) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	if phase != Phase.THROW or not config.is_possible_throw(value):
		return events
	events.append({"type": "throw", "seat": turn, "value": value, "bonus": config.is_bonus(value)})
	pending.append(value)
	if config.is_bonus(value):
		streak += 1
		if config.three_bonus_forfeit and streak >= 3:
			events.append({"type": "forfeit", "seat": turn})
			_end_turn(events)
		return events
	streak = 0
	phase = Phase.MOVE
	_settle(events)
	return events


## Every move open to the player whose turn it is.
func legal_moves() -> Array[Dictionary]:
	var moves: Array[Dictionary] = []
	if phase != Phase.MOVE:
		return moves
	var seen: Array[int] = []
	for value in pending:
		if value in seen:
			continue
		seen.append(value)
		for piece in positions[turn].size():
			if destination(turn, piece, value, false) != WAITING:
				moves.append({"piece": piece, "value": value, "pair": false})
			if destination(turn, piece, value, true) != WAITING:
				moves.append({"piece": piece, "value": value, "pair": true})
	return moves


## Where a piece would land, or WAITING if the move is not allowed.
func destination(seat: int, piece: int, value: int, as_pair: bool) -> int:
	var from: int = positions[seat][piece]
	if from == path.last_index:
		return WAITING
	if from == WAITING:
		return 0 if config.is_bonus(value) and not as_pair else WAITING
	var steps := value
	if as_pair:
		if not config.pairs or value % 2 != 0 or partner_of(seat, piece) < 0:
			return WAITING
		steps = value / 2
	var to := from + steps
	if from < path.outer_length and to >= path.outer_length and config.kadi_required and not kadi[seat]:
		# No kadi yet: keep circling the outer ring.
		to %= path.outer_length
	if to > path.last_index:
		if config.exact_finish:
			return WAITING
		to = path.last_index
	if config.pairs and not as_pair and _enemy_pair_on(seat, path.cell_at(seat, to)):
		return WAITING
	return to


func apply_move(piece: int, value: int, as_pair := false) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	if phase != Phase.MOVE or value not in pending:
		return events
	if piece < 0 or piece >= positions[turn].size():
		return events
	var to := destination(turn, piece, value, as_pair)
	if to == WAITING:
		return events
	var moving: Array[int] = [piece]
	if as_pair:
		moving.append(partner_of(turn, piece))
	var from: int = positions[turn][piece]
	var route: Array[Vector2i] = []
	if from == WAITING:
		route.append(path.cell_at(turn, 0))
	else:
		var index := from
		while index != to:
			index += 1
			if index == path.outer_length and to <= from:
				index = 0
			route.append(path.cell_at(turn, index))
	for mover in moving:
		positions[turn][mover] = to
	pending.erase(value)
	events.append({"type": "move", "seat": turn, "pieces": moving, "from": from, "to": to, "route": route})
	_capture_at(path.cell_at(turn, to), events)
	if to == path.last_index:
		events.append({"type": "home", "seat": turn, "pieces": moving})
		if pieces_home(turn) == positions[turn].size():
			winner = turn
			phase = Phase.OVER
			pending.clear()
			events.append({"type": "win", "seat": turn})
			return events
	_settle(events)
	return events


func partner_of(seat: int, piece: int) -> int:
	var at: int = positions[seat][piece]
	if at == WAITING or at == path.last_index or path.is_safe(path.cell_at(seat, at)):
		return -1
	for other in positions[seat].size():
		if other != piece and positions[seat][other] == at:
			return other
	return -1


func to_dict() -> Dictionary:
	return {
		"config": config.to_dict(), "seats": seats, "positions": positions, "kadi": kadi,
		"turn": turn, "phase": phase, "pending": pending, "streak": streak,
		"extra_throws": extra_throws, "winner": winner,
	}


static func from_dict(data: Dictionary) -> GameState:
	var state := GameState.new()
	state.config = RulesConfig.from_dict(data["config"])
	state.path = BoardPath.new(state.config.board_size)
	state.seats.assign(data["seats"].map(func(v): return int(v)))
	state.positions = data["positions"].map(func(row): return row.map(func(v): return int(v)))
	state.kadi.assign(data["kadi"])
	state.turn = int(data["turn"])
	state.phase = int(data["phase"]) as Phase
	state.pending.assign(data["pending"].map(func(v): return int(v)))
	state.streak = int(data["streak"])
	state.extra_throws = int(data["extra_throws"])
	state.winner = int(data["winner"])
	return state


func _start_index() -> int:
	return WAITING if config.entry_needs_bonus else 0


func _capture_at(cell: Vector2i, events: Array[Dictionary]) -> void:
	if path.is_safe(cell):
		return
	var took := false
	for seat in seats:
		if seat == turn:
			continue
		for piece in positions[seat].size():
			var at: int = positions[seat][piece]
			if at != WAITING and path.cell_at(seat, at) == cell:
				positions[seat][piece] = _start_index()
				events.append({"type": "capture", "seat": seat, "piece": piece, "by": turn, "cell": cell})
				took = true
	if took:
		if not kadi[turn]:
			kadi[turn] = true
			events.append({"type": "kadi", "seat": turn})
		extra_throws += 1


func _enemy_pair_on(seat: int, cell: Vector2i) -> bool:
	if path.is_safe(cell):
		return false
	for other in seats:
		if other == seat:
			continue
		var count := 0
		for at: int in positions[other]:
			if at != WAITING and path.cell_at(other, at) == cell:
				count += 1
		if count >= 2:
			return true
	return false


## Moves on when nothing in hand can be played.
func _settle(events: Array[Dictionary]) -> void:
	if not pending.is_empty():
		if not legal_moves().is_empty():
			return
		events.append({"type": "stuck", "seat": turn, "values": pending.duplicate()})
		pending.clear()
	if extra_throws > 0:
		extra_throws -= 1
		streak = 0
		phase = Phase.THROW
		events.append({"type": "throw_again", "seat": turn})
		return
	_end_turn(events)


func _end_turn(events: Array[Dictionary]) -> void:
	pending.clear()
	streak = 0
	extra_throws = 0
	phase = Phase.THROW
	turn = seats[(seats.find(turn) + 1) % seats.size()]
	events.append({"type": "turn", "seat": turn})
