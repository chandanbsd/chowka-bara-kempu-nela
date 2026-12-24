class_name OnlineRoom
extends Node
## This device's line to a room: makes or joins one, keeps the shared list of
## throws and moves up to date, and reconnects by itself when the line drops.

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
const FINAL := ["no_room", "not_yours", "started", "full", "bad_request"]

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
	if request.request(server() + "/rooms", ["Content-Type: application/json"], HTTPClient.METHOD_POST, body) != OK:
		_give_up.call_deferred("unreachable")


func join(room_code: String) -> void:
	rejoin(room_code, Crypto.new().generate_random_bytes(20).hex_encode())
	_returning = false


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
	_since_heard = 0.0
	_since_ping = 0.0
	_closing_for = 0.0
	_seated = false
	var address := server().replace("https://", "wss://").replace("http://", "ws://")
	if _socket.connect_to_url("%s/rooms/%s/ws" % [address, code]) != OK:
		_dropped()


func _process(delta: float) -> void:
	if _finished:
		if _socket:
			_socket.poll()
		return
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
			if _since_heard > 12.0:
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
	if seat < 0 and _tries >= 3:
		_give_up("unreachable")
		return
	_retry_in = minf(pow(2.0, _tries - 1) * 0.6, 12.0) * randf_range(0.8, 1.2)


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
				started.emit()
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


func _clean(entry: Dictionary) -> Dictionary:
	return {
		"n": int(entry.n), "t": str(entry.t), "seat": int(entry.seat), "value": int(entry.value),
		"piece": int(entry.get("piece", -1)), "pair": bool(entry.get("pair", false)),
	}


func _send(message: Dictionary) -> void:
	if on_line and _socket and _socket.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_socket.send_text(JSON.stringify(message))
