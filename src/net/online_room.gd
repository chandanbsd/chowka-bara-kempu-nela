class_name OnlineRoom
extends Node
## This device's line to a room: makes or joins one, keeps the shared list of
## throws and moves up to date, and reconnects by itself when the line drops.
## The room is on the server, or for `nearby` games on a player's own device.

signal joined
signal seats_changed
signal started
signal entries_changed
signal said(seat: int, phrase: int)
signal line_changed
## The room cannot be used any more. `reason` is a key in Words ("error_...").
signal failed(reason: String)

const PING_EVERY := 15.0
const SILENCE := 40.0
const FINAL := ["no_room", "not_yours", "started", "full", "bad_request", "host_left", "host_ended"]

var code := ""
var token := ""
var seat := -1
var owner_seat := -1
var rules := RulesConfig.new()
## Four of {kind, taken, here, stand_in}.
var seats: Array = []
var driver := -1
var again: Array = []
var is_started := false
var entries: Array[Dictionary] = []
var on_line := false
var nearby := false
## Every code that leads to this device, when the room is on it. Friends may be
## on any one of its networks.
var own_codes: Array[String] = []

var _base := server()
var _trying_for := 0.0
var _look_again_in := 3.0
var _socket: WebSocketPeer
var _returning := false
var _seated := false
var _finished := false
var _retry_in := -1.0
var _tries := 0
var _since_ping := 0.0
var _since_heard := 0.0
var _closing_for := 0.0
## Something this device has asked for and not yet seen in the list.
var _request := {}
## Has asked for another game, and not yet seen that the room knows.
var _wants_again := false


static func server() -> String:
	var custom := OS.get_environment("KEMPU_NELA_SERVER")
	return custom if custom != "" else String(ProjectSettings.get_setting("kempu_nela/online/server", ""))


func make(house_rules: RulesConfig, kinds: Array[int]) -> void:
	var request := HTTPRequest.new()
	request.timeout = 12.0
	add_child(request)
	request.request_completed.connect(func(result: int, status: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
		request.queue_free()
		var reply: Variant = JSON.parse_string(body.get_string_from_utf8()) if not body.is_empty() else null
		if result != HTTPRequest.RESULT_SUCCESS or not reply is Dictionary:
			_give_up("unreachable")
		elif status != 200:
			_give_up(str(reply.get("error", "unreachable")))
		else:
			rejoin(reply.code, reply.token))
	var body := JSON.stringify({"seats": kinds, "rules": house_rules.to_dict()})
	if request.request(_base + "/rooms", ["Content-Type: application/json"], HTTPClient.METHOD_POST, body) != OK:
		_give_up.call_deferred("unreachable")


func join(room_code: String) -> void:
	rejoin(room_code, Crypto.new().generate_random_bytes(20).hex_encode())
	_returning = false


## Joins a room on another device on the same Wi-Fi.
func join_nearby(room_code: String, secret: String) -> void:
	nearby = true
	code = room_code
	token = secret
	var address := WifiCode.to_address(room_code)
	if address == "":
		_give_up.call_deferred("no_room")
		return
	_base = "http://%s:%d" % [address, _wifi_port()]
	_connect()


## Joins the room that this same device is hosting.
func join_own(room: WifiRoom, codes: Array[String]) -> void:
	nearby = true
	own_codes = codes
	code = codes[0]
	token = room.token()
	_returning = true
	_base = "http://127.0.0.1:%d" % room.port
	_connect()


## This device may have moved to another network since the room opened.
func _refresh_codes(now: Array[String]) -> void:
	if now.is_empty() or now == own_codes:
		return
	own_codes = now
	if code not in now:
		code = now[0]
	seats_changed.emit()


static func _wifi_port() -> int:
	var custom := OS.get_environment("KEMPU_NELA_WIFI_PORT")
	return custom.to_int() if custom.is_valid_int() else WifiCode.PORT


func rejoin(room_code: String, secret: String) -> void:
	code = room_code
	token = secret
	_returning = true
	_connect()


## Asks the room for a throw or a move. Asked again after a dropped line,
## and dropped as soon as anything new appears in the list.
func ask(what: Dictionary) -> void:
	_request = what
	_request["n"] = entries.size()
	_send(_request)


func is_asking() -> bool:
	return not _request.is_empty()


func start_now() -> void:
	_send({"t": "start"})


func stand_in(for_seat: int) -> void:
	_send({"t": "stand_in", "seat": for_seat})


func ask_again() -> void:
	_wants_again = true
	_send({"t": "again"})


func say(phrase: int) -> void:
	_send({"t": "say", "phrase": phrase})


## Hangs up. The seat is kept unless the game has not started and `for_good`.
func hang_up(for_good := false) -> void:
	_finished = true
	if for_good:
		_send({"t": "leave"})
	if _socket:
		# Let the goodbye go out before the line closes.
		_socket.poll()
		_socket.close()
	if is_inside_tree():
		await get_tree().create_timer(0.5).timeout
	queue_free()


func is_computer(at: int) -> bool:
	return seats[at].kind in [1, 2, 3] or seats[at].stand_in


func computer_level(at: int) -> ComputerPlayer.Level:
	return (seats[at].kind - 1 if seats[at].kind in [1, 2, 3] else ComputerPlayer.Level.STEADY) as ComputerPlayer.Level


func _connect() -> void:
	_socket = WebSocketPeer.new()
	_socket.handshake_headers = []
	# The whole list of a long game comes in one message.
	_socket.inbound_buffer_size = 1 << 20
	_since_heard = 0.0
	_since_ping = 0.0
	_closing_for = 0.0
	_seated = false
	var address := _base.replace("https://", "wss://").replace("http://", "ws://")
	if _socket.connect_to_url("%s/rooms/%s/ws" % [address, code]) != OK:
		_dropped()


## A phone may have cut the line while the game was out of sight, without
## telling anyone. Ask at once, and give up on the line soon if nobody answers.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED and on_line:
		_since_ping = PING_EVERY
		_since_heard = SILENCE - 5.0


func _process(delta: float) -> void:
	if _finished:
		if _socket:
			_socket.poll()
		return
	_trying_for = 0.0 if on_line else _trying_for + delta
	if not own_codes.is_empty():
		_look_again_in -= delta
		if _look_again_in < 0.0:
			_look_again_in = 3.0
			_refresh_codes(WifiCode.own_codes())
	if _retry_in >= 0.0:
		_retry_in -= delta
		if _retry_in < 0.0:
			_connect()
		return
	if _socket == null:
		return
	_socket.poll()
	_since_heard += delta
	match _socket.get_ready_state():
		WebSocketPeer.STATE_OPEN:
			if not _seated:
				_seated = true
				_socket.send_text(JSON.stringify({"t": "join", "token": token, "returning": _returning}))
			while _socket != null and _socket.get_available_packet_count() > 0:
				_since_heard = 0.0
				_hear(_socket.get_packet().get_string_from_utf8())
				if _finished:
					return
			_since_ping += delta
			if _since_ping > PING_EVERY:
				_since_ping = 0.0
				_socket.send_text("ping")
			if _since_heard > SILENCE:
				_dropped()
		WebSocketPeer.STATE_CONNECTING:
			if _since_heard > (4.0 if nearby else 12.0):
				_dropped()
		WebSocketPeer.STATE_CLOSING, WebSocketPeer.STATE_CLOSED:
			# Messages that arrive together with the close are lost, so the room
			# gives its reason for closing in the close itself.
			_closing_for += delta
			var why := _socket.get_close_reason()
			match _socket.get_close_code():
				4001: _give_up("elsewhere")
				4004: _give_up("no_room")
				4000 when why in FINAL: _give_up(why)
				_:
					# The other end may never finish the goodbye. Do not wait long.
					if _socket.get_ready_state() == WebSocketPeer.STATE_CLOSED or _closing_for > 1.5:
						_dropped()


func _dropped() -> void:
	_socket = null
	if on_line:
		on_line = false
		line_changed.emit()
	_tries += 1
	# The first try on a Wi-Fi can fail while the phone still asks its owner
	# whether the game may use the local network.
	if seat < 0 and _tries >= 3 and _trying_for > (12.0 if nearby else 0.0):
		_give_up("wifi_unreachable" if nearby else "unreachable")
		return
	_retry_in = minf(pow(2.0, _tries - 1) * 0.6, 2.0 if nearby else 12.0) * randf_range(0.8, 1.2)


func _give_up(reason: String) -> void:
	if _finished:
		return
	_finished = true
	on_line = false
	if _socket:
		_socket.close()
	failed.emit(reason)


func _hear(text: String) -> void:
	if text == "pong":
		return
	var message: Variant = JSON.parse_string(text)
	if not message is Dictionary:
		return
	match message.get("t"):
		"welcome":
			seat = int(message.seat)
			owner_seat = int(message.owner)
			rules = RulesConfig.from_dict(message.rules)
			_returning = true
			_tries = 0
			on_line = true
			_take_seating(message)
			var fresh: bool = is_started and message.log.size() < entries.size()
			is_started = bool(message.started)
			entries.clear()
			for entry in message.log:
				entries.append(_clean(entry))
			joined.emit()
			line_changed.emit()
			if fresh:
				# Everyone else began another game while this line was down.
				_request = {}
				_wants_again = false
				started.emit()
			if _wants_again:
				# Asked while the line was down. Only once: asking twice means more.
				_send({"t": "again"})
			if is_asking():
				if entries.size() == _request.n:
					_send(_request)
				else:
					_request = {}
			entries_changed.emit()
		"seats":
			_take_seating(message)
			if is_asking():
				# It may have been refused because of who was here before.
				_send(_request)
			seats_changed.emit()
		"start":
			is_started = true
			entries.clear()
			_request = {}
			_wants_again = false
			started.emit()
		"act":
			var entry := _clean(message.entry)
			if entry.n != entries.size():
				if entry.n > entries.size():
					# Something was missed. Fetch the whole list again.
					_dropped()
				return
			entries.append(entry)
			_request = {}
			entries_changed.emit()
		"said":
			said.emit(int(message.seat), int(message.phrase))
		"error":
			var reason := str(message.error)
			if reason in FINAL:
				_give_up(reason)


func _take_seating(message: Dictionary) -> void:
	seats = message.seats.map(func(s): return {"kind": int(s.kind), "taken": bool(s.taken), "here": bool(s.here), "stand_in": bool(s.stand_in)})
	driver = int(message.driver)
	again = message.again.map(func(v): return int(v))
	if seat in again:
		_wants_again = false


func _clean(entry: Dictionary) -> Dictionary:
	return {
		"n": int(entry.n), "t": str(entry.t), "seat": int(entry.seat), "value": int(entry.value),
		"piece": int(entry.get("piece", -1)), "pair": bool(entry.get("pair", false)),
	}


func _send(message: Dictionary) -> void:
	if on_line and _socket and _socket.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_socket.send_text(JSON.stringify(message))
