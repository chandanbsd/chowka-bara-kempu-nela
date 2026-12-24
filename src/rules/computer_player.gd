class_name ComputerPlayer
extends RefCounted
## Chooses moves for a seat nobody is sitting in.
##
## GENTLE often plays at random. STEADY takes the best-looking single move.
## SHARP plans all the throws in hand and keeps out of reach.

enum Level { GENTLE, STEADY, SHARP }

var level: Level
var rng := RandomNumberGenerator.new()


func _init(skill: Level = Level.STEADY, random_seed: int = -1) -> void:
	level = skill
	if random_seed >= 0:
		rng.seed = random_seed
	else:
		rng.randomize()


func choose(state: GameState) -> Dictionary:
	var moves := state.legal_moves()
	if moves.is_empty():
		return {}
	if level == Level.GENTLE and rng.randf() < 0.55:
		return moves[rng.randi() % moves.size()]
	var best := {}
	var best_score := -INF
	var options := _different(moves, state)
	# Looking three moves on takes too long when there are very many.
	var depth := 0 if level != Level.SHARP else 3 if options.size() <= 8 else 2
	for move in options:
		var after := state.clone()
		after.apply_move(move.piece, move.value, move.pair)
		var score := _best_reachable(after, state.turn, depth) + rng.randf() * 0.01
		if score > best_score:
			best_score = score
			best = move
	return best


## Two pieces on one square are as good as each other, so one is enough to try.
func _different(moves: Array[Dictionary], state: GameState) -> Array[Dictionary]:
	var tried := {}
	return moves.filter(func(move: Dictionary) -> bool:
		var key := [state.positions[state.turn][move.piece], move.value, move.pair]
		if tried.has(key):
			return false
		tried[key] = true
		return true)


## Plays out the throws still in hand, so 4-then-2 can beat 2-then-4.
func _best_reachable(state: GameState, seat: int, depth: int) -> float:
	if depth == 0 or state.turn != seat or state.phase != GameState.Phase.MOVE:
		return _score(state, seat)
	var best := -INF
	for move in _different(state.legal_moves(), state):
		var after := state.clone()
		after.apply_move(move.piece, move.value, move.pair)
		best = maxf(best, _best_reachable(after, seat, depth - 1))
	return best


func _score(state: GameState, seat: int) -> float:
	if state.winner >= 0:
		return 1000.0 if state.winner == seat else -1000.0
	var total := 0.0
	for other in state.seats:
		var value := _standing(state, other)
		total += value if other == seat else -value * 0.7 / (state.seats.size() - 1)
	if state.turn == seat and state.phase == GameState.Phase.THROW:
		total += 4.0
	return total


func _standing(state: GameState, seat: int) -> float:
	var total := 9.0 if state.kadi[seat] else 0.0
	for at: int in state.positions[seat]:
		if at == GameState.WAITING:
			total -= 4.0
			continue
		total += at
		if at == state.path.last_index:
			total += 10.0
			continue
		if at >= state.path.outer_length:
			total += 3.0
		var cell := state.path.cell_at(seat, at)
		if state.path.is_safe(cell):
			total += 1.5
		elif level == Level.SHARP:
			total -= (at + 5.0) * _danger(state, seat, cell)
	return total


## Rough chance that an opponent lands on this cell with their next throw.
func _danger(state: GameState, seat: int, cell: Vector2i) -> float:
	var clear := 1.0
	for other in state.seats:
		if other == seat:
			continue
		for value: int in _odds(state.config):
			for piece in state.positions[other].size():
				var to := state.destination(other, piece, value, false)
				if to != GameState.WAITING and state.path.cell_at(other, to) == cell:
					clear *= 1.0 - _odds(state.config)[value]
					break
	return 1.0 - clear


static var _odds_cache := {}


static func _odds(config: RulesConfig) -> Dictionary:
	var n := config.shell_count()
	if not _odds_cache.has(n):
		var odds := {}
		var ways := 1.0
		for up in n + 1:
			odds[config.value_for(up)] = ways / pow(2.0, n)
			ways = ways * (n - up) / (up + 1)
		_odds_cache[n] = odds
	return _odds_cache[n]
