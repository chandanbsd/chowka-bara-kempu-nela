extends SceneTree
## Rooms on the same Wi-Fi: the codes, the room's own rules, and what players
## are told when something is wrong. Needs no server.

var bad := 0
var room: WifiRoom


## A bare line to the room, to say things the game itself never would.
class Raw:
	var socket := WebSocketPeer.new()
	var inbox: Array[Dictionary] = []
	var token := WifiRoom.new_token()

	func poll() -> void:
		socket.poll()
		while socket.get_available_packet_count() > 0:
			var data: Variant = JSON.parse_string(socket.get_packet().get_string_from_utf8())
			if data is Dictionary:
				inbox.append(data)

	func send(message: Variant) -> void:
		socket.send_text(message if message is String else JSON.stringify(message))


var raws: Array[Raw] = []


func _initialize() -> void:
	_run.call_deferred()


func _process(_delta: float) -> bool:
	for raw in raws:
		raw.poll()
	return false


func _run() -> void:
	Settings.folder = "user://check_%d_" % OS.get_process_id()
	OS.set_environment("KEMPU_NELA_WIFI_PORT", str(29000 + OS.get_process_id() % 900))
	_codes()
	_kept_secret()
	await _rules_of_the_room()
	await _long_game()
	await _again_without_someone()
	await _again_while_cut_off()
	await _explained()
	WifiRoom.forget_saved()
	for file in ["settings.json", "game.json"]:
		if FileAccess.file_exists(Settings.folder + file):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.folder + file))
	print("all fine" if bad == 0 else "%d wrong" % bad)
	quit(1 if bad else 0)


func _codes() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var wrong := 0
	var seen := {}
	for span in WifiCode.RANGES:
		for i in 4000:
			var number: int = span[0] + (rng.randi_range(0, span[1] - 1) if i > 1 else i * (span[1] - 1))
			var address := "%d.%d.%d.%d" % [number >> 24, (number >> 16) & 255, (number >> 8) & 255, number & 255]
			var code := WifiCode.from_address(address)
			wrong += int(code.length() != 6 or WifiCode.to_address(code) != address)
			seen[code] = address
	_check(wrong == 0, "20,000 addresses survive the trip through a code")
	var caught := 0
	var tried := 0
	for code: String in seen.keys().slice(0, 4000):
		var typo := code
		var at := rng.randi_range(0, 5)
		while typo == code:
			typo[at] = WifiCode.LETTERS[rng.randi_range(0, 25)]
		tried += 1
		caught += int(WifiCode.to_address(typo) == "")
	_check(caught > tried * 0.88, "most slips of one letter are caught (%d of %d)" % [caught, tried])
	_check(["", "BBBBB", "AAAAAA", "bbbbbb", "BBBBBBB", "ಕಕಕಕಕಕ"].all(func(c: String) -> bool: return WifiCode.to_address(c) == ""), "nonsense is no code")
	_check(["8.8.8.8", "127.0.0.1", "172.32.0.1", "fe80::1", "192.168.1", "192.168.1.256", ""].all(func(a: String) -> bool: return WifiCode.from_address(a) == ""), "addresses outside the house get no code")
	var picked := WifiCode.pick_addresses([
		{"name": "lo0", "friendly": "lo0", "addresses": ["127.0.0.1", "::1"]},
		{"name": "utun3", "friendly": "utun3", "addresses": ["100.90.1.2"]},
		{"name": "pdp_ip0", "friendly": "pdp_ip0", "addresses": ["10.44.0.9"]},
		{"name": "docker0", "friendly": "docker0", "addresses": ["172.17.0.1"]},
		{"name": "bridge100", "friendly": "bridge100", "addresses": ["172.20.10.1"]},
		{"name": "en0", "friendly": "en0", "addresses": ["fe80::1", "192.168.1.20"]}])
	_check(picked.slice(0, 2) == ["192.168.1.20", "172.20.10.1"] and "10.44.0.9" not in picked, "Wi-Fi first, then a hotspot, never mobile data (%s)" % [picked])


## A phone may close the game at any moment, so the secret that gives a seat
## back has to be on disk before it is first used.
func _kept_secret() -> void:
	var first := Settings.new()
	first.load_file()
	var second := Settings.new()
	second.load_file()
	_check(first.wifi_token.length() == 40 and first.wifi_token == second.wifi_token, "this device's secret survives a restart")


## Coming back to the longest game a room allows.
func _long_game() -> void:
	var kinds: Array[int] = [0, 4, 0, 4]
	room = WifiRoom.new()
	root.add_child(room)
	room.open(RulesConfig.new(), kinds)
	for n in 5990:
		room._table.log.append({"n": float(n), "t": "move", "seat": 2.0, "piece": 3.0, "value": 4.0, "pair": false})
	var host := OnlineRoom.new()
	root.add_child(host)
	host.join_own(room, ["BBBBBB"])
	var until := Time.get_ticks_msec() + 4000
	while host.seat < 0 and Time.get_ticks_msec() < until:
		await process_frame
	_check(host.entries.size() == 5990, "a very long game can be joined again (%d of 5990)" % host.entries.size())
	host.hang_up()
	await room.shut()
	WifiRoom.forget_saved()


## A friend who has left must not stop the others from playing on.
func _again_without_someone() -> void:
	var kinds: Array[int] = [0, 0, 0, 4]
	room = WifiRoom.new()
	root.add_child(room)
	room.open(RulesConfig.new(), kinds)
	var host := await _raw(room.token(), true)
	var friend := await _raw()
	var gone := await _raw()
	await _next(host, "start")
	host.send({"t": "throw", "n": 0, "seat": 0})
	await _next(friend, "act")
	host.inbox.clear()
	friend.inbox.clear()
	gone.socket.close()
	await _next(host, "seats", 2.0, func(m): return not m.seats[2].here)
	host.send({"t": "again"})
	host.send({"t": "again"})
	_check((await _next(friend, "start", 0.3)).is_empty(), "not before everyone present has asked")
	friend.send({"t": "again"})
	_check((await _next(host, "start", 0.3)).is_empty(), "and the one away gets a moment to return")
	friend.send({"t": "again"})
	_check(not (await _next(host, "start")).is_empty(), "asking once more starts without them")
	host.inbox.clear()
	var back := await _raw(gone.token)
	_check(not (await _next(back, "welcome")).seats[2].stand_in, "and they can still come back")
	raws.clear()
	await room.shut()
	WifiRoom.forget_saved()


## Pressing "Play again" just as the line drops must still count.
func _again_while_cut_off() -> void:
	var kinds: Array[int] = [0, 4, 0, 4]
	room = WifiRoom.new()
	root.add_child(room)
	room.open(RulesConfig.new(), kinds)
	var host := OnlineRoom.new()
	root.add_child(host)
	host.join_own(room, ["BBBBBB"])
	var friend := await _raw()
	await _next(friend, "start")
	friend.send({"t": "throw", "n": 0, "seat": 2})
	host.ask({"t": "throw", "seat": 0})
	await _next(friend, "act")
	for how in ["cut", "dying"]:
		await create_timer(0.4).timeout  # anything still on its way
		room._table.again = []
		if how == "cut":
			host._dropped()
		else:
			# The other end has gone, and this one does not know it yet.
			room._lines.filter(func(line): return line.seat == 0)[0].closing = true
		host.ask_again()
		if how == "dying":
			await create_timer(0.2).timeout
			host._dropped()
		var until := Time.get_ticks_msec() + 4000
		while 0 not in room._table.again and Time.get_ticks_msec() < until:
			await process_frame
		_check(0 in room._table.again, "play again counts when the line is " + how)
	friend.send({"t": "again"})
	_check(not (await _next(friend, "start")).is_empty() and not host._wants_again, "and is forgotten once the game has begun")
	host.hang_up()
	raws.clear()
	await room.shut()
	WifiRoom.forget_saved()


func _rules_of_the_room() -> void:
	var kinds: Array[int] = [0, 1, 0, 0]
	room = WifiRoom.new()
	root.add_child(room)
	_check(room.open(RulesConfig.new(), kinds), "a room opens")
	_check(WifiRoom.load_saved().is_empty(), "an unstarted room is not kept")
	var host := await _raw(room.token(), true)
	var friend := await _raw()
	var other := await _raw()
	_check((await _next(friend, "welcome")).seat == 2.0 and (await _next(other, "welcome")).seat == 3.0, "friends get the free seats")
	_check(not (await _next(host, "start")).is_empty() and not WifiRoom.load_saved().is_empty(), "the game starts when everyone is in, and is kept")
	_check(await _refusal(await _raw()) == "started", "a stranger cannot join a started game")
	_check(not JSON.stringify(host.inbox + friend.inbox).contains(other.token), "secrets stay secret")

	friend.send({"t": "throw", "n": 0, "seat": 0})
	friend.send({"t": "throw", "n": 0, "seat": 1})
	other.send({"t": "throw", "n": 0, "seat": 2})
	_check((await _next(host, "act", 0.25)).is_empty(), "nobody throws for someone else")
	host.send({"t": "throw", "n": 0, "seat": 0, "value": 8})
	host.send({"t": "throw", "n": 0, "seat": 0})
	host.send({"t": "throw", "n": 7, "seat": 0})
	_check((await _next(friend, "act")).entry.n == 0.0 and (await _next(friend, "act", 0.25)).is_empty(), "one throw for one turn")
	var values := {}
	for n in range(1, 61):
		host.send({"t": "throw", "n": n, "seat": 1, "value": 8})
		var value: float = (await _next(friend, "act")).entry.value
		values[value] = values.get(value, 0) + 1
	_check(values.keys().all(func(v: float) -> bool: return v in [1.0, 2.0, 3.0, 4.0, 8.0]) and values.size() >= 3 and values.get(8.0, 0) < 25, "the room throws, whatever a device claims (%s)" % [values])
	host.send({"t": "move", "n": 61, "seat": 0, "piece": 1e9, "value": "4", "pair": {}})
	host.send({"t": "move", "n": 61.5, "seat": 0, "piece": 0, "value": 4})
	host.send({"t": "say", "phrase": 99})
	_check((await _next(friend, "act", 0.25)).is_empty() and (await _next(friend, "said", 0.05)).is_empty(), "odd values are ignored")
	host.send({"t": "stand_in", "seat": 2})
	_check((await _next(friend, "seats", 0.2, func(m): return m.seats[2].stand_in)).is_empty(), "nobody stands in for someone present")

	host.inbox.clear()
	friend.socket.close()
	await _next(host, "seats", 2.0, func(m): return not m.seats[2].here)
	host.send({"t": "stand_in", "seat": 2})
	_check(not (await _next(host, "seats", 2.0, func(m): return m.seats[2].stand_in)).is_empty(), "a computer stands in for someone away")
	var back := await _raw(friend.token)
	var welcome := await _next(back, "welcome")
	_check(welcome.seat == 2.0 and welcome.started and welcome.log.size() == 61 and not welcome.seats[2].stand_in, "they get their seat and the whole game back")
	var twin := await _raw(friend.token)
	await _next(twin, "welcome")
	await create_timer(0.3).timeout
	back.socket.poll()
	_check(back.socket.get_close_code() == 4001, "the same seat opened twice: the newer one wins")

	for nonsense in ["{", "null", "[]", "x".repeat(900), {"t": "throw", "n": 61, "seat": 0}, {"t": "join", "token": "zz"}]:
		var vandal := await _raw("", false, false)
		vandal.send(nonsense)
		_check(await _refusal(vandal) == "bad_request", "refused: " + str(nonsense).left(30))
	for i in 120:
		other.send({"t": "say", "phrase": 0})
	_check(await _refusal(other) == "busy", "a flood is cut off")

	host.send({"t": "again"})
	_check((await _next(twin, "start", 0.3)).is_empty(), "another game needs everyone")
	twin.send({"t": "again"})
	host.send({"t": "stand_in", "seat": 3})
	host.send({"t": "again"})
	_check(not (await _next(twin, "start")).is_empty() and WifiRoom.load_saved().log.is_empty(), "then it starts clean")
	host.send({"t": "throw", "n": 0, "seat": 0})
	await _next(twin, "act")

	await room.shut()
	await create_timer(0.2).timeout
	twin.socket.poll()
	_check(twin.socket.get_close_code() == 4000 and twin.socket.get_close_reason() == "host_left", "closing tells everyone")
	room = WifiRoom.new()
	root.add_child(room)
	_check(room.reopen(), "the room opens again")
	var again := await _raw(friend.token)
	_check((await _next(again, "welcome")).log.size() == 1, "with the game as it was")
	raws.clear()
	await room.shut()
	WifiRoom.forget_saved()


## Every way of not getting in is explained on screen.
func _explained() -> void:
	var game: Game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.menu.nearby_join_requested.emit("BBBBBC" if WifiCode.to_address("BBBBBC") == "" else "BBBBBD")
	await _expect(game, "error_no_room", "a mistyped code")
	var here := WifiCode.own_addresses()
	if here.is_empty():
		print("skipped: this computer is on no network, so nothing more can be joined")
		return
	var code := WifiCode.from_address(here[0])
	game.menu.nearby_join_requested.emit(code)
	await _expect(game, "error_wifi_unreachable", "nobody hosting", 20.0)
	var kinds: Array[int] = [0, 4, 0, 0]
	room = WifiRoom.new()
	root.add_child(room)
	room.open(RulesConfig.new(), kinds)
	game.menu.host_requested.emit(false)
	await _expect(game, "error_wifi_busy", "hosting twice on one device")
	game.menu.nearby_join_requested.emit(code)
	var until := Time.get_ticks_msec() + 5000
	while game.menu._screen != "lobby" and Time.get_ticks_msec() < until:
		await process_frame
	_check(game.menu._screen == "lobby" and game.settings.rooms.is_empty(), "joining by code leads to the waiting room")
	room.shut()
	await _expect(game, "error_host_ended", "the host closing the room")
	var host := OnlineRoom.new()
	room = WifiRoom.new()
	root.add_child(room)
	kinds = [0, 4, 0, 4]
	room.open(RulesConfig.new(), kinds)
	root.add_child(host)
	host.join_own(room, [code])
	game.menu.nearby_join_requested.emit(code)
	until = Time.get_ticks_msec() + 5000
	while not game._in_game and Time.get_ticks_msec() < until:
		await process_frame
	_check(game._in_game and game.online.seat == 2, "the game starts for both")
	room.shut()
	await _expect(game, "error_host_left", "the host leaving a running game")


func _raw(token := "", returning := false, join := true) -> Raw:
	var raw := Raw.new()
	if token != "":
		raw.token = token
	raw.socket.connect_to_url("ws://127.0.0.1:%d/" % room.port)
	raws.append(raw)
	var until := Time.get_ticks_msec() + 3000
	while raw.socket.get_ready_state() == WebSocketPeer.STATE_CONNECTING and Time.get_ticks_msec() < until:
		await process_frame
	if join:
		raw.send({"t": "join", "token": raw.token, "returning": returning})
	return raw


## Why the room hung up. Words that arrive together with the goodbye are lost,
## so the reason is in the goodbye itself.
func _refusal(raw: Raw) -> String:
	var until := Time.get_ticks_msec() + 3000
	while raw.socket.get_ready_state() != WebSocketPeer.STATE_CLOSED and raw.socket.get_close_code() != 4000 and Time.get_ticks_msec() < until:
		await process_frame
	return raw.socket.get_close_reason() if raw.socket.get_close_code() == 4000 else ""


## The next message of one kind, or an empty dictionary if none comes in time.
func _next(raw: Raw, type: String, seconds := 2.0, fits := Callable()) -> Dictionary:
	var until := Time.get_ticks_msec() + seconds * 1000
	while true:
		for i in raw.inbox.size():
			if raw.inbox[i].t == type and (not fits.is_valid() or fits.call(raw.inbox[i])):
				return raw.inbox.pop_at(i)
		if Time.get_ticks_msec() > until:
			return {}
		await process_frame
	return {}


func _expect(game: Game, trouble: String, what: String, seconds := 6.0) -> void:
	var until := Time.get_ticks_msec() + seconds * 1000
	while game.menu.trouble != trouble and Time.get_ticks_msec() < until:
		await process_frame
	_check(game.menu.trouble == trouble and game.menu._screen == "wifi", "%s says %s (got '%s' on %s)" % [what, trouble, game.menu.trouble, game.menu._screen])
	game.menu.open("title")


func _check(ok: bool, what: String) -> void:
	print("%s  %s" % ["ok   " if ok else "FAIL ", what])
	bad += int(not ok)
