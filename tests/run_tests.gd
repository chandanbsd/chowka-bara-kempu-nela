extends SceneTree
## Run with: godot --headless --path . --script tests/run_tests.gd

var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
	for method in get_method_list():
		if method.name.begins_with("test_"):
			call(method.name)
	for failure in failures:
		printerr("FAIL  ", failure)
	print("%d checks, %d failed" % [checks, failures.size()])
	quit(1 if failures else 0)


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures.append(what)


func equal(got: Variant, want: Variant, what: String) -> void:
	check(got == want, "%s: got %s, wanted %s" % [what, got, want])


func game(rules := RulesConfig.new(), seats: Array[int] = [0, 2]) -> GameState:
	return GameState.create(rules, seats)


func types(events: Array[Dictionary]) -> Array:
	return events.map(func(e): return e.type)


func test_route_matches_the_real_board() -> void:
	var p := BoardPath.new(5)
	var want := [
		[2,4],[3,4],[4,4],[4,3],[4,2],[4,1],[4,0],[3,0],[2,0],[1,0],[0,0],[0,1],[0,2],[0,3],[0,4],[1,4],
		[1,3],[0+1,2],[1,1],[2,1],[3,1],[3,2],[3,3],[2,3],[2,2]]
	equal(p.routes[0].map(func(c): return [c.x, c.y]), want, "5x5 route")
	equal(p.homes, [Vector2i(2,4), Vector2i(4,2), Vector2i(2,0), Vector2i(0,2)] as Array[Vector2i], "homes go anticlockwise")


func test_every_route_visits_every_cell_once() -> void:
	for size in [5, 7]:
		var p := BoardPath.new(size)
		for seat in 4:
			var seen := {}
			for i in p.routes[seat].size():
				seen[p.routes[seat][i]] = true
				if i > 0:
					var d: Vector2i = (p.routes[seat][i] - p.routes[seat][i - 1]).abs()
					check(maxi(d.x, d.y) == 1, "size %d seat %d step %d is to a neighbour" % [size, seat, i])
			equal(seen.size(), size * size, "size %d seat %d covers the board" % [size, seat])


func test_throw_values() -> void:
	var r := RulesConfig.new()
	equal([0,1,2,3,4].map(r.value_for), [8,1,2,3,4], "mouths up to value")
	equal([8,1,2,3,4].map(r.mouths_for), [0,1,2,3,4], "value to mouths up")
	equal([1,2,3,4,8].map(r.is_bonus), [false,false,false,true,true], "bonus throws")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var counts := {}
	for i in 80000:
		var v := r.roll(rng)
		counts[v] = counts.get(v, 0) + 1
	for pair in [[1, .25], [2, .375], [3, .25], [4, .0625], [8, .0625]]:
		check(absf(counts[pair[0]] / 80000.0 - pair[1]) < 0.006, "odds of %d" % pair[0])


func test_bonus_throws_pile_up_then_spend_in_any_order() -> void:
	var g := game()
	g.apply_throw(4)
	equal(g.phase, GameState.Phase.THROW, "chowka throws again")
	g.apply_throw(8)
	g.apply_throw(2)
	equal(g.pending, [4, 8, 2] as Array[int], "all throws kept")
	g.apply_move(0, 2)
	g.apply_move(1, 8)
	equal(g.turn, 0, "still their turn with a throw in hand")
	g.apply_move(0, 4)
	equal(g.positions[0], [6, 8, 0, 0], "spent across pieces")
	equal(g.turn, 2, "turn passes")


func test_three_bonus_throws_are_lost() -> void:
	var g := game()
	g.apply_throw(4)
	g.apply_throw(8)
	equal(types(g.apply_throw(4)), ["throw", "forfeit", "turn"], "third bonus")
	equal(g.positions[0], [0, 0, 0, 0], "nothing moved")
	equal([g.turn, g.pending, g.streak], [2, [] as Array[int], 0], "clean next turn")


func test_capture_sends_home_and_throws_again() -> void:
	var g := game()
	# Seat 0 index 3 is (4,3); seat 2 reaches it at index 11.
	g.positions[2][1] = 11
	g.apply_throw(3)
	var events := g.apply_move(0, 3)
	equal(types(events), ["move", "capture", "kadi", "throw_again"], "capture events")
	equal(g.positions[2][1], 0, "captured piece back at its start")
	equal([g.turn, g.phase, g.kadi[0]], [0, GameState.Phase.THROW, true], "same player throws")


func test_no_capture_on_crossed_squares() -> void:
	var g := game()
	g.positions[2][0] = 12
	equal(g.path.cell_at(2, 12), g.path.homes[1], "seat 2 is on the right-hand cross")
	g.apply_throw(4)
	g.apply_throw(1)
	equal(types(g.apply_move(0, 4)), ["move"], "no capture")
	equal(g.positions[2][0], 12, "both stay")


func test_kadi_opens_the_inner_ring() -> void:
	var g := game()
	g.positions[0] = [14, 0, 0, 0]
	equal(g.destination(0, 0, 3, false), 1, "without kadi it circles again")
	g.kadi[0] = true
	equal(g.destination(0, 0, 3, false), 17, "with kadi it turns inward")
	g.kadi[0] = false
	g.apply_throw(3)
	var route: Array = g.apply_move(0, 3)[0].route
	equal(route, [Vector2i(1,4), Vector2i(2,4), Vector2i(3,4)] as Array[Vector2i], "walks past home")


func test_exact_finish_and_win() -> void:
	var g := game()
	g.kadi[0] = true
	g.positions[0] = [24, 24, 24, 22]
	equal(types(g.apply_throw(3)), ["throw", "stuck", "turn"], "too far, turn passes")
	g.apply_throw(1)
	g.apply_move(0, 1)
	g.apply_throw(2)
	equal(types(g.apply_move(3, 2)), ["move", "home", "win"], "exact throw wins")
	equal([g.winner, g.phase], [0, GameState.Phase.OVER], "game over")
	equal(g.apply_throw(1).size(), 0, "nothing after the end")


func test_house_rule_loose_finish() -> void:
	var r := RulesConfig.new()
	r.exact_finish = false
	var g := game(r)
	g.kadi[0] = true
	g.positions[0][0] = 22
	equal(g.destination(0, 0, 8, false), 24, "any high throw finishes")


func test_house_rule_entry() -> void:
	var r := RulesConfig.new()
	r.entry_needs_bonus = true
	var g := game(r)
	equal(types(g.apply_throw(3)), ["throw", "stuck", "turn"], "cannot enter on 3")
	g.apply_throw(4)
	g.apply_throw(1)
	equal(g.legal_moves().map(func(m): return m.value), [4, 4, 4, 4], "chowka brings a piece in")
	g.apply_move(0, 4)
	g.apply_move(0, 1)
	equal(g.positions[2], [1, -1, -1, -1], "in, then one step")


func test_house_rule_pairs() -> void:
	var r := RulesConfig.new()
	r.pairs = true
	var g := game(r)
	g.positions[2] = [11, 11, 0, 0]
	equal(g.destination(0, 0, 3, false), GameState.WAITING, "a single cannot land on a gatti")
	g.positions[0] = [1, 1, 0, 0]
	equal(g.destination(0, 0, 4, true), 3, "a gatti moves half")
	equal(g.destination(0, 0, 3, true), GameState.WAITING, "never on an odd throw")
	g.apply_throw(4)
	g.apply_throw(1)
	var events := g.apply_move(0, 4, true)
	equal(types(events), ["move", "capture", "capture", "kadi"], "a gatti takes a gatti")
	equal(g.positions[0], [3, 3, 0, 0], "both moved")


func test_bad_input_changes_nothing() -> void:
	var g := game()
	var before := str(g.to_dict())
	for value in [0, 5, 6, 7, 9, -1]:
		g.apply_throw(value)
	g.apply_move(0, 1)
	equal(str(g.to_dict()), before, "ignored")
	g.apply_throw(1)
	before = str(g.to_dict())
	g.apply_move(9, 1)
	g.apply_move(-1, 1)
	g.apply_move(0, 4)
	equal(str(g.to_dict()), before, "illegal moves ignored")


func test_save_round_trip_through_json() -> void:
	var g := game(RulesConfig.new(), [0, 1, 2, 3])
	g.apply_throw(4)
	g.apply_throw(2)
	g.apply_move(0, 4)
	var back := GameState.from_dict(JSON.parse_string(JSON.stringify(g.to_dict())))
	equal(str(back.to_dict()), str(g.to_dict()), "same after saving")
	equal(back.legal_moves(), g.legal_moves(), "same moves after saving")


func big() -> RulesConfig:
	var r := RulesConfig.new()
	r.board_size = 7
	return r


func test_big_board_throws() -> void:
	var r := big()
	equal([r.shell_count(), r.pieces_per_player()], [6, 6], "six shells, six pieces")
	equal(range(7).map(r.value_for), [12, 1, 2, 3, 4, 5, 6], "mouths up to value")
	equal([1, 2, 3, 4, 5, 6, 12].map(r.is_bonus), [false, false, false, false, false, true, true], "only six and twelve throw again")
	equal([7, 8, 11, 13].map(r.is_possible_throw), [false, false, false, false], "throws six shells cannot make")
	equal(RulesConfig.from_dict(JSON.parse_string(JSON.stringify(r.to_dict()))).board_size, 7, "size is saved")


func test_big_board_route() -> void:
	var p := BoardPath.new(7)
	equal(p.homes, [Vector2i(3,6), Vector2i(6,3), Vector2i(3,0), Vector2i(0,3)] as Array[Vector2i], "homes")
	equal([p.outer_length, p.last_index], [24, 48], "lengths")
	var route: Array = p.routes[0]
	equal(route.slice(0, 2), [Vector2i(3,6), Vector2i(4,6)], "outer ring anticlockwise")
	equal(route.slice(23, 26), [Vector2i(2,6), Vector2i(2,5), Vector2i(1,5)], "second ring clockwise")
	equal(route.slice(39, 42), [Vector2i(3,5), Vector2i(3,4), Vector2i(4,4)], "third ring anticlockwise")
	equal(route.slice(47), [Vector2i(2,4), Vector2i(3,3)], "then the centre")


func test_big_board_kadi_and_win() -> void:
	var g := game(big())
	equal(g.positions[0], [0, 0, 0, 0, 0, 0], "six pieces at home")
	g.positions[0][0] = 22
	equal(g.destination(0, 0, 5, false), 3, "without kadi it circles again")
	g.kadi[0] = true
	equal(g.destination(0, 0, 5, false), 27, "with kadi it turns inward")
	g.positions[0] = [48, 48, 48, 48, 48, 36]
	g.apply_throw(12)
	g.apply_throw(1)
	equal(types(g.apply_move(5, 12)), ["move", "home", "win"], "twelve brings the last one in")


func test_big_games_finish() -> void:
	for bits in 32:
		var r := big()
		r.entry_needs_bonus = bits & 1
		r.kadi_required = not (bits & 2)
		r.pairs = bits & 4
		r.three_bonus_forfeit = not (bits & 8)
		r.exact_finish = not (bits & 16)
		for n in 3:
			check(_random_game(r, _seats(n), bits * 1000 + n) > 0, "7x7, rules %d game %d finishes" % [bits, n])


func test_thousands_of_games_finish() -> void:
	var longest := 0
	var total := 0
	var games := 0
	for bits in 32:
		var r := RulesConfig.new()
		r.entry_needs_bonus = bits & 1
		r.kadi_required = not (bits & 2)
		r.pairs = bits & 4
		r.three_bonus_forfeit = not (bits & 8)
		r.exact_finish = not (bits & 16)
		for n in 30:
			var seats: Array[int] = _seats(n % 3)
			var turns := _random_game(r, seats, bits * 1000 + n)
			check(turns > 0, "rules %d game %d finishes" % [bits, n])
			longest = maxi(longest, turns)
			total += turns
			games += 1
	print("random games: %d, average %d throws, longest %d" % [games, total / games, longest])


func _seats(which: int) -> Array[int]:
	match which:
		0: return [0, 2]
		1: return [0, 1, 2]
	return [0, 1, 2, 3]


func _random_game(r: RulesConfig, seats: Array[int], s: int) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = s
	var g := game(r, seats)
	var throws := 0
	while g.phase != GameState.Phase.OVER and throws < 20000:
		if g.phase == GameState.Phase.THROW:
			g.apply_throw(r.roll(rng))
			throws += 1
		else:
			var moves := g.legal_moves()
			if moves.is_empty():
				return -1
			var m: Dictionary = moves[rng.randi() % moves.size()]
			if g.apply_move(m.piece, m.value, m.pair).is_empty():
				return -1
		if not _sound(g):
			return -1
	return throws if g.winner >= 0 else -1


## No two players may ever share an unsafe square.
func _sound(g: GameState) -> bool:
	var owner := {}
	for seat in g.seats:
		for at: int in g.positions[seat]:
			if at == GameState.WAITING:
				continue
			if at >= g.path.outer_length and g.config.kadi_required and not g.kadi[seat]:
				return false
			var cell := g.path.cell_at(seat, at)
			if g.path.is_safe(cell):
				continue
			if owner.get(cell, seat) != seat:
				return false
			owner[cell] = seat
	return true


func test_sharper_computers_win_more() -> void:
	var L := ComputerPlayer.Level
	for match_up in [[L.STEADY, L.GENTLE], [L.SHARP, L.GENTLE], [L.SHARP, L.STEADY]]:
		var wins := 0
		var throws := 0
		var rounds := 400
		var rng := RandomNumberGenerator.new()
		rng.seed = 99
		for n in rounds:
			var strong_seat: int = [0, 2][n % 2]
			var g := game()
			var players := {strong_seat: ComputerPlayer.new(match_up[0], n), 2 - strong_seat: ComputerPlayer.new(match_up[1], n + 5000)}
			while g.phase != GameState.Phase.OVER:
				if g.phase == GameState.Phase.THROW:
					g.apply_throw(g.config.roll(rng))
					throws += 1
				else:
					var m: Dictionary = players[g.turn].choose(g)
					g.apply_move(m.piece, m.value, m.pair)
			wins += int(g.winner == strong_seat)
		print("level %d beats level %d in %d of %d, about %d throws a game" % [match_up[0], match_up[1], wins, rounds, throws / rounds])
		check(wins > rounds * 0.55, "level %d should beat level %d" % match_up)
